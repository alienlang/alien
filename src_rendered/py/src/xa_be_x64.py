# [Alien pure view (python) | 369 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b): return a is b or (isinstance(a, int) and isinstance(b, int) and a == b)  # eq: identity (numbers by value)
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Check whether a signed integer fits in Alien's 61-bit tagged fixnum range
# ([-2^60, 2^60 - 1]) so immediate constants can avoid heap bigint boxing.
def xa_be_x64_fixnum_fits(n):
    return ((n >= -1152921504606846976) and (n <= 1152921504606846975))

# Check whether a signed integer fits in x86-64's sign-extended imm32/disp32
# encoding window ([-2^31, 2^31 - 1]) for compact ALU and memory forms.
def xa_be_x64_i32_fits(n):
    return ((n >= -2147483648) and (n <= 2147483647))

# Round a non-negative byte size up to the next multiple of the alignment
# boundary for stack frames, SIMD spill slots, and static data objects.
def xa_be_x64_align_up(n, align):
    if ((align <= 1) or (n <= 0)):
        if (n < 0):
            return 0
        else:
            return n
    else:
        rem = (n % align)
        if (rem == 0):
            return n
        else:
            return al_wrap((n + al_wrap((align - rem))))

# Return the larger of two fixnums; used when sizing per-function staging slots.
def xa_be_x64_max2(a, b):
    if (a >= b):
        return a
    else:
        return b

# Structural membership predicate over a list; used to avoid forbidden scratch
# registers when picking temporary GPRs or XMM registers.
def xa_be_x64_in_list_p(x, xs):
    if (xs is None):
        return None
    elif (x == head(xs)):
        return True
    else:
        return xa_be_x64_in_list_p(x, tail(xs))

# Tail-recursive accumulator that joins diagnostic items with "; " separators.
def xa_be_x64_join_errs_loop(errs, acc):
    if (errs is None):
        return acc
    elif pairp(errs):
        s = (head(errs) if stringp(head(errs)) else format_sexp(head(errs)))
        return xa_be_x64_join_errs_loop(tail(errs), (s if (acc == "") else xa_cat3(acc, "; ", s)))
    else:
        if stringp(errs):
            return errs
        else:
            return format_sexp(errs)

# Format a list of verification or checker error objects into one diagnostic string.
def xa_be_x64_join_errs(errs):
    return xa_be_x64_join_errs_loop(errs, "")

# Convert an ASCII code point for '0'-'9', 'a'-'f', or 'A'-'F' to 0..15, or -1.
def xa_be_x64_hex_digit(cc):
    if ((cc >= 48) and (cc <= 57)):
        return al_wrap((cc - 48))
    elif ((cc >= 97) and (cc <= 102)):
        return al_wrap((10 + al_wrap((cc - 97))))
    elif ((cc >= 65) and (cc <= 70)):
        return al_wrap((10 + al_wrap((cc - 65))))
    else:
        return -1

# Tail-recursively parse hexadecimal digits into an unsigned integer accumulator.
def xa_be_x64_parse_hex_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        d = xa_be_x64_hex_digit(al_at(s, i))
        if (d < 0):
            return acc
        else:
            return xa_be_x64_parse_hex_loop(s, al_wrap((i + 1)), n, ((acc * 16) + d))

# Reinterpret an unsigned 64-bit integer above INT64_MAX as a signed two's-complement i64.
def xa_be_x64_u64_to_i64(u):
    if (u > 9223372036854775807):
        return (u - 18446744073709551616)
    else:
        return u

# Parse a "0x..." hex float bit-pattern literal into a signed 64-bit bit pattern.
def xa_be_x64_parse_hex_i64(s):
    return xa_be_x64_u64_to_i64(xa_be_x64_parse_hex_loop(s, 2, al_len(s), 0))

# Map symbolic IEEE-754 special float literals (+inf, -inf, nan) to their
# signed 64-bit bit patterns for static f64 boxing and immediate loads.
def xa_be_x64_float_special_bits(s):
    low = string_downcase(s)
    if ((low == "inf") or (low == "+inf")):
        return 9218868437227405312
    elif (low == "-inf"):
        return -4503599627370496
    elif (low == "nan"):
        return 9221120237041090560
    else:
        return None

# Push vector elements in reverse index order onto the quote-normalizer work stack.
def xa_be_x64_norm_qval_push_vec(v, i, n, stk):
    if (i < 0):
        return stk
    else:
        return xa_be_x64_norm_qval_push_vec(v, al_wrap((i - 1)), n, cons([sym("eval"), al_vec_ref(v, i)], stk))

# Convert a compile-time map literal into an association list for quote serialization.
def xa_be_x64_norm_qval_map_alist(ks, m, acc):
    if (ks is None):
        return reverse(acc)
    else:
        k = head(ks)
        return xa_be_x64_norm_qval_map_alist(tail(ks), m, cons(cons(k, m.get(k)), acc))

# Iterative stack machine that rewrites maps and vectors inside quoted AIR data
# into tagged __xa_map_lit / __xa_vec_lit lists consumable by xa-cmod-add-quote.
def xa_be_x64_norm_qval_loop(stk, valstk):
    if (stk is None):
        if pairp(valstk):
            return head(valstk)
        else:
            return None
    else:
        cmd = head(stk)
        rem = tail(stk)
        tag = head(cmd)
        if al_eq(tag, sym("eval")):
            x = nth(1, cmd)
            if mapp(x):
                alist = xa_be_x64_norm_qval_map_alist(map_keys(x), x, None)
                return xa_be_x64_norm_qval_loop(cons([sym("eval"), alist], cons([sym("mkmap")], rem)), valstk)
            elif vecp(x):
                n = al_len(x)
                return xa_be_x64_norm_qval_loop(xa_be_x64_norm_qval_push_vec(x, al_wrap((n - 1)), n, cons([sym("mkvec"), n], rem)), valstk)
            elif pairp(x):
                return xa_be_x64_norm_qval_loop(cons([sym("eval"), head(x)], cons([sym("eval"), tail(x)], cons([sym("mkcons")], rem))), valstk)
            else:
                return xa_be_x64_norm_qval_loop(rem, cons(x, valstk))
        elif al_eq(tag, sym("mkcons")):
            d = head(valstk)
            a = head(tail(valstk))
            return xa_be_x64_norm_qval_loop(rem, cons(cons(a, d), tail(tail(valstk))))
        elif al_eq(tag, sym("mkmap")):
            return xa_be_x64_norm_qval_loop(rem, cons(cons(sym("__xa_map_lit"), head(valstk)), tail(valstk)))
        elif al_eq(tag, sym("mkvec")):
            return xa_be_x64_norm_qval_take(nth(1, cmd), rem, valstk, None)
        else:
            return xa_be_x64_norm_qval_loop(rem, valstk)

# Pop k normalized elements off the value stack and wrap them in a __xa_vec_lit form.
def xa_be_x64_norm_qval_take(k, rem, valstk, acc):
    if (k <= 0):
        return xa_be_x64_norm_qval_loop(rem, cons(cons(sym("__xa_vec_lit"), acc), valstk))
    else:
        return xa_be_x64_norm_qval_take(al_wrap((k - 1)), rem, tail(valstk), cons(head(valstk), acc))

# Normalize a quoted constant datum (pairs, vectors, maps) for module quote interning.
def xa_be_x64_norm_qval(x):
    return xa_be_x64_norm_qval_loop([[sym("eval"), x]], None)

# Resolve an AIR function name to its x86-64 code label, defaulting to "xfn_<name>".
def xa_be_x64_fn_lbl(fname, fn_lbl_map):
    h = xa_sb_get_val(fname, fn_lbl_map)
    if (h is None):
        return ("xfn_" + fname)
    else:
        return nth(0, h)

# Resolve a function or __xa_b_ builtin name to its static closure label, keeping
# builtin closure lookup immune to user-function label map hijacking.
def xa_be_x64_clo_lbl(fname, fn_lbl_map):
    if ((al_len(fname) >= 7) and (al_sub(fname, 0, 7) == "__xa_b_")):
        bi = xa_builtin_info(al_sub(fname, 7, al_len(fname)))
        if (not (bi is None)):
            return nth(2, bi)
        else:
            return None
    else:
        h = xa_sb_get_val(fname, fn_lbl_map)
        if (not (h is None)):
            return nth(1, h)
        else:
            bi = xa_builtin_info(fname)
            if (not (bi is None)):
                return nth(2, bi)
            else:
                return ("xclo_" + fname)

# Look up a compiled function's declared fixed arity in the function label table, or -1.
def xa_be_x64_fn_arity(fname, fn_lbl_map):
    h = xa_sb_get_val(fname, fn_lbl_map)
    if (h is None):
        return -1
    else:
        return nth(2, h)

# Return all 25 caller-saved x86-64 registers (9 GPRs + 16 XMMs) clobbered
# across C/runtime ABI calls.
def xa_be_x64_c_clobbers():
    return ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10", "r11", "xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7", "xmm8", "xmm9", "xmm10", "xmm11", "xmm12", "xmm13", "xmm14", "xmm15"]

# Identify runtime entry points that use the variadic (argc, argv_ptr) ABI
# instead of fixed SysV argument registers.
def xa_be_x64_rt_variadic_p(rt_name):
    return ((rt_name == "rt_b_vec") or ((rt_name == "rt_b_list") or ((rt_name == "rt_b_append") or ((rt_name == "rt_b_string_append") or ((rt_name == "rt_b_print") or ((rt_name == "rt_b_print_err") or ((rt_name == "rt_b_funcall") or ((rt_name == "rt_b_apply") or ((rt_name == "rt_b_error") or ((rt_name == "rt_b_add") or ((rt_name == "rt_b_sub") or ((rt_name == "rt_b_mul") or ((rt_name == "rt_b_fx_sub_v") or ((rt_name == "rt_b_xa_jit_sandbox") or ((rt_name == "rt_b_xa_jit_sandbox_stats") or (rt_name == "rt_b_xa_jit_sandbox_isolated"))))))))))))))))

# Whitelist runtime routines proven not to trigger GC so call.rt sites can omit
# safepoint flags and avoid forcing a counted GC frame.
def xa_be_x64_rt_nogc_p(rt_name):
    return ((rt_name == "rt_b_fx_add") or ((rt_name == "rt_b_fx_sub") or ((rt_name == "rt_b_fx_mul") or ((rt_name == "rt_b_fx_div") or ((rt_name == "rt_b_fx_mod") or ((rt_name == "rt_b_fx_lt") or ((rt_name == "rt_b_fx_gt") or ((rt_name == "rt_b_fx_le") or ((rt_name == "rt_b_fx_ge") or ((rt_name == "rt_b_fx_eq") or ((rt_name == "rt_b_fxand") or ((rt_name == "rt_b_fxor") or ((rt_name == "rt_b_fxxor") or ((rt_name == "rt_b_fxshl") or ((rt_name == "rt_b_fxshr") or ((rt_name == "rt_b_fx_sub_v") or ((rt_name == "rt_b_null") or ((rt_name == "rt_b_not") or ((rt_name == "rt_b_pairp") or ((rt_name == "rt_b_symbolp") or ((rt_name == "rt_b_stringp") or ((rt_name == "rt_b_numberp") or ((rt_name == "rt_b_functionp") or ((rt_name == "rt_b_vecp") or ((rt_name == "rt_b_mapp") or ((rt_name == "rt_b_pidp") or ((rt_name == "rt_b_slicep") or ((rt_name == "rt_b_futurep") or ((rt_name == "rt_b_f64p") or ((rt_name == "rt_b_f64_vecp") or ((rt_name == "rt_b_i64_vecp") or ((rt_name == "rt_b_f32_vecp") or ((rt_name == "rt_b_i32_vecp") or ((rt_name == "rt_b_u8_vecp") or ((rt_name == "rt_b_eq") or ((rt_name == "rt_b_equal") or ((rt_name == "rt_equal_bool") or ((rt_name == "rt_cmp") or ((rt_name == "rt_cmp_i") or ((rt_name == "rt_b_len") or ((rt_name == "rt_b_length") or ((rt_name == "rt_b_vec_len") or ((rt_name == "rt_b_string_length") or ((rt_name == "rt_b_slice_len") or ((rt_name == "rt_b_map_len") or ((rt_name == "rt_b_f64_vec_len") or ((rt_name == "rt_b_i64_vec_len") or ((rt_name == "rt_b_f32_vec_len") or ((rt_name == "rt_b_i32_vec_len") or ((rt_name == "rt_b_u8_vec_len") or ((rt_name == "rt_b_char_code") or ((rt_name == "rt_b_char_code_at") or ((rt_name == "rt_b_string_eq_at") or ((rt_name == "rt_b_string_find") or ((rt_name == "rt_b_f64_lt") or ((rt_name == "rt_b_f64_gt") or ((rt_name == "rt_b_f64_eq") or ((rt_name == "rt_b_i32_vec_ref") or ((rt_name == "rt_b_u8_vec_ref") or ((rt_name == "rt_b_u8_vec_find") or ((rt_name == "rt_b_u8_vec_sum") or ((rt_name == "rt_b_slice_ref") or ((rt_name == "rt_b_slice_eq") or ((rt_name == "rt_slice_chk") or ((rt_name == "rt_map_get_str_range") or ((rt_name == "rt_str_range_eq") or ((rt_name == "rt_b_map_has") or ((rt_name == "rt_b_map_get") or ((rt_name == "rt_b_map_get_raw") or ((rt_name == "rt_b_map_has_raw") or ((rt_name == "rt_b_map_get_sym_raw") or ((rt_name == "rt_b_map_has_sym_raw") or ((rt_name == "rt_b_bytes_byte") or ((rt_name == "rt_b_bytes_u32_at") or ((rt_name == "rt_b_bytes_find_byte") or ((rt_name == "rt_b_bytes_skip_ws") or ((rt_name == "rt_b_unix_close") or ((rt_name == "rt_rem_slot") or ((rt_name == "rt_arena_enter") or ((rt_name == "rt_arena_exit_mv") or ((rt_name == "rt_arena_unwind_to") or ((rt_name == "rt_arena_unwind_to_depth") or ((rt_name == "rt_f64_unbox") or ((rt_name == "rt_val_to_i64") or ((rt_name == "rt_b_recv_stash_take") or ((rt_name == "rt_b_recv_stash_put") or ((rt_name == "rt_b_recv_deadline") or ((rt_name == "rt_b_lt") or ((rt_name == "rt_b_gt") or ((rt_name == "rt_b_le") or ((rt_name == "rt_b_ge") or ((rt_name == "rt_b_num_eq") or ((rt_name == "rt_b_nth") or ((rt_name == "rt_f64_both") or ((rt_name == "rt_big_cmp_abs") or ((rt_name == "rt_el_core") or (rt_name == "rt_ryu_ent_mv")))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))

# Lookup table for 0- and 1-argument fixed-arity runtime helpers (delegates >=2 to -2).
def xa_be_x64_rt_fixed_arity_1(rt_name):
    if ((rt_name == "rt_b_make_map") or (rt_name == "rt_b_read_line") or (rt_name == "rt_b_cli_args") or (rt_name == "rt_b_sys_argv") or (rt_name == "rt_b_sys_time_ns") or (rt_name == "rt_b_sys_getcwd") or (rt_name == "rt_b_self") or (rt_name == "rt_b_recv") or (rt_name == "rt_b_recv_stash_take") or (rt_name == "rt_arena_enter") or (rt_name == "rt_arena_exit_mv")):
        return 0
    elif ((rt_name == "rt_b_car") or (rt_name == "rt_b_cdr") or (rt_name == "rt_b_cadr") or (rt_name == "rt_b_cddr") or (rt_name == "rt_b_caar") or (rt_name == "rt_b_cdar") or (rt_name == "rt_b_null") or (rt_name == "rt_b_not") or (rt_name == "rt_b_pairp") or (rt_name == "rt_b_symbolp") or (rt_name == "rt_b_stringp") or (rt_name == "rt_b_numberp") or (rt_name == "rt_b_functionp") or (rt_name == "rt_b_vecp") or (rt_name == "rt_b_mapp") or (rt_name == "rt_b_pidp") or (rt_name == "rt_b_slicep") or (rt_name == "rt_b_futurep") or (rt_name == "rt_b_f64p") or (rt_name == "rt_b_f64_vecp") or (rt_name == "rt_b_i64_vecp") or (rt_name == "rt_b_f32_vecp") or (rt_name == "rt_b_i32_vecp") or (rt_name == "rt_b_u8_vecp") or (rt_name == "rt_b_len") or (rt_name == "rt_b_length") or (rt_name == "rt_b_vec_len") or (rt_name == "rt_b_string_length") or (rt_name == "rt_b_slice_len") or (rt_name == "rt_b_map_len") or (rt_name == "rt_b_map_keys") or (rt_name == "rt_b_map_from_pairs") or (rt_name == "rt_b_reverse") or (rt_name == "rt_b_str") or (rt_name == "rt_b_sym") or (rt_name == "rt_b_int") or (rt_name == "rt_b_char_code") or (rt_name == "rt_b_string_downcase") or (rt_name == "rt_b_string_to_symbol") or (rt_name == "rt_b_symbol_to_string") or (rt_name == "rt_b_string_to_number") or (rt_name == "rt_b_number_to_string") or (rt_name == "rt_b_f64") or (rt_name == "rt_b_f64_to_int") or (rt_name == "rt_b_f64_to_str") or (rt_name == "rt_f64_to_str_raw") or (rt_name == "rt_b_f64_sqrt") or (rt_name == "rt_b_format_sexp") or (rt_name == "rt_b_format_program") or (rt_name == "rt_b_parse_lisp") or (rt_name == "rt_b_sha256") or (rt_name == "rt_b_read_file") or (rt_name == "rt_b_mmap_file") or (rt_name == "rt_b_sys_stat") or (rt_name == "rt_b_sys_lstat") or (rt_name == "rt_b_sys_readlink") or (rt_name == "rt_b_sys_mkdir") or (rt_name == "rt_b_sys_unlink") or (rt_name == "rt_b_sys_readdir") or (rt_name == "rt_b_xa_try") or (rt_name == "rt_b_force") or (rt_name == "rt_b_future") or (rt_name == "rt_b_par_run") or (rt_name == "rt_b_monitor") or (rt_name == "rt_b_recv_timeout") or (rt_name == "rt_b_recv_deadline") or (rt_name == "rt_b_recv_mbox_raw") or (rt_name == "rt_b_recv_stash_put") or (rt_name == "rt_b_unix_listen") or (rt_name == "rt_b_unix_accept") or (rt_name == "rt_b_unix_connect") or (rt_name == "rt_b_unix_read_line") or (rt_name == "rt_b_unix_close") or (rt_name == "rt_b_bytes_byte") or (rt_name == "rt_b_bytes_u32") or (rt_name == "rt_b_bytes_u64") or (rt_name == "rt_b_bytes_concat") or (rt_name == "rt_b_slice_to_string") or (rt_name == "rt_b_slice_to_symbol") or (rt_name == "rt_b_f64_vec_from_list") or (rt_name == "rt_b_f64_vec_len") or (rt_name == "rt_b_f64_vec_sum") or (rt_name == "rt_b_i64_vec_from_list") or (rt_name == "rt_b_i64_vec_len") or (rt_name == "rt_b_i64_vec_sum") or (rt_name == "rt_b_f32_vec_from_list") or (rt_name == "rt_b_f32_vec_len") or (rt_name == "rt_b_f32_vec_sum") or (rt_name == "rt_b_i32_vec_from_list") or (rt_name == "rt_b_i32_vec_len") or (rt_name == "rt_b_i32_vec_sum") or (rt_name == "rt_b_u8_vec_from_list") or (rt_name == "rt_b_u8_vec_len") or (rt_name == "rt_b_u8_vec_sum") or (rt_name == "rt_alloc") or (rt_name == "rt_neg") or (rt_name == "rt_arena_exit") or (rt_name == "rt_f64_unbox") or (rt_name == "rt_f64_box") or (rt_name == "rt_f64_box_slow") or (rt_name == "rt_val_to_i64") or (rt_name == "rt_i64_to_val") or (rt_name == "rt_unwind_return") or (rt_name == "rt_fbip_reverse") or (rt_name == "rt_sb_longjmp") or (rt_name == "rt_u64_to_val")):
        return 1
    else:
        return xa_be_x64_rt_fixed_arity_2(rt_name)

# Lookup table for 2-, 3-, 4-, and 7-argument fixed-arity runtime helpers, or -1 if unknown.
def xa_be_x64_rt_fixed_arity_2(rt_name):
    if ((rt_name == "rt_b_cons") or (rt_name == "rt_b_eq") or (rt_name == "rt_b_equal") or (rt_name == "rt_b_at") or (rt_name == "rt_b_nth") or (rt_name == "rt_b_elt") or (rt_name == "rt_b_assoc") or (rt_name == "rt_b_member") or (rt_name == "rt_b_vec_ref") or (rt_name == "rt_b_map_get") or (rt_name == "rt_b_map_has") or (rt_name == "rt_b_map_del") or (rt_name == "rt_b_map_get_raw") or (rt_name == "rt_b_map_has_raw") or (rt_name == "rt_b_map_get_sym_raw") or (rt_name == "rt_b_map_has_sym_raw") or (rt_name == "rt_b_map_merge") or (rt_name == "rt_b_char_code_at") or (rt_name == "rt_b_string_ref") or (rt_name == "rt_b_string_join") or (rt_name == "rt_b_write_file") or (rt_name == "rt_b_append_file") or (rt_name == "rt_b_write_elf_raw") or (rt_name == "rt_b_make_pid") or (rt_name == "rt_b_spawn") or (rt_name == "rt_b_send") or (rt_name == "rt_b_node_listen") or (rt_name == "rt_b_pmap") or (rt_name == "rt_b_pmap_vec") or (rt_name == "rt_b_sys_rename") or (rt_name == "rt_b_sys_exec") or (rt_name == "rt_b_unix_write") or (rt_name == "rt_b_slice_ref") or (rt_name == "rt_b_slice_eq") or (rt_name == "rt_b_hmac_sha256") or (rt_name == "rt_b_bytes_u32_at") or (rt_name == "rt_b_bytes_u64_at") or (rt_name == "rt_b_bytes_i64_at") or (rt_name == "rt_b_bytes_skip_ws") or (rt_name == "rt_b_bytes_scan_atom") or (rt_name == "rt_b_fx_add") or (rt_name == "rt_b_fx_sub") or (rt_name == "rt_b_fx_mul") or (rt_name == "rt_b_fx_div") or (rt_name == "rt_b_fx_mod") or (rt_name == "rt_b_fx_lt") or (rt_name == "rt_b_fx_gt") or (rt_name == "rt_b_fx_le") or (rt_name == "rt_b_fx_ge") or (rt_name == "rt_b_fx_eq") or (rt_name == "rt_b_fxand") or (rt_name == "rt_b_fxor") or (rt_name == "rt_b_fxxor") or (rt_name == "rt_b_fxshl") or (rt_name == "rt_b_fxshr") or (rt_name == "rt_b_lt") or (rt_name == "rt_b_gt") or (rt_name == "rt_b_le") or (rt_name == "rt_b_ge") or (rt_name == "rt_b_num_eq") or (rt_name == "rt_b_f64_add") or (rt_name == "rt_b_f64_sub") or (rt_name == "rt_b_f64_mul") or (rt_name == "rt_b_f64_div") or (rt_name == "rt_b_f64_lt") or (rt_name == "rt_b_f64_gt") or (rt_name == "rt_b_f64_eq") or (rt_name == "rt_b_f64_vec_ref") or (rt_name == "rt_b_f64_vec_dot") or (rt_name == "rt_b_f64_vec_add") or (rt_name == "rt_b_f64_vec_mul") or (rt_name == "rt_b_f64_vec_scale") or (rt_name == "rt_b_i64_vec_make") or (rt_name == "rt_b_i64_vec_ref") or (rt_name == "rt_b_f32_vec_make") or (rt_name == "rt_b_f32_vec_ref") or (rt_name == "rt_b_f32_vec_dot") or (rt_name == "rt_b_f32_vec_add") or (rt_name == "rt_b_f32_vec_scale") or (rt_name == "rt_b_i32_vec_make") or (rt_name == "rt_b_i32_vec_ref") or (rt_name == "rt_b_i32_vec_add") or (rt_name == "rt_b_i32_vec_dot") or (rt_name == "rt_b_u8_vec_make") or (rt_name == "rt_b_u8_vec_ref") or (rt_name == "rt_add2") or (rt_name == "rt_sub2") or (rt_name == "rt_mul2") or (rt_name == "rt_div2") or (rt_name == "rt_mod2") or (rt_name == "rt_cmp") or (rt_name == "rt_cmp_i") or (rt_name == "rt_equal_bool") or (rt_name == "rt_str_append2") or (rt_name == "rt_rem_slot") or (rt_name == "rt_arena_unwind_to") or (rt_name == "rt_arena_unwind_to_depth") or (rt_name == "rt_vref_f64s") or (rt_name == "rt_vref_i64s") or (rt_name == "rt_cstr_to_num") or (rt_name == "rt_call_clo_vec")):
        return 2
    elif ((rt_name == "rt_b_vec_set") or (rt_name == "rt_b_map_put") or (rt_name == "rt_b_put") or (rt_name == "rt_b_substring") or (rt_name == "rt_b_string_eq_at") or (rt_name == "rt_b_string_find") or (rt_name == "rt_b_slice") or (rt_name == "rt_b_node_connect") or (rt_name == "rt_b_xa_jit_call") or (rt_name == "rt_b_bytes_patch_u32") or (rt_name == "rt_b_bytes_write_file") or (rt_name == "rt_b_bytes_find_byte") or (rt_name == "rt_b_unix_read_line_bounded") or (rt_name == "rt_b_unix_write_bounded") or (rt_name == "rt_b_f64_vec_axpy") or (rt_name == "rt_b_f64_vec_set") or (rt_name == "rt_b_i64_vec_set") or (rt_name == "rt_b_f32_vec_set") or (rt_name == "rt_b_i32_vec_set") or (rt_name == "rt_b_u8_vec_set") or (rt_name == "rt_b_u8_vec_find") or (rt_name == "rt_call_clo") or (rt_name == "rt_fbip_vec_set") or (rt_name == "rt_fbip_map_put") or (rt_name == "rt_slice_chk") or (rt_name == "rt_str_range_to_str") or (rt_name == "rt_str_range_to_sym")):
        return 3
    elif ((rt_name == "rt_b_pfold") or (rt_name == "rt_alloc_clo") or (rt_name == "rt_map_get_str_range") or (rt_name == "rt_str_range_eq") or (rt_name == "rt_clone_thread")):
        return 4
    elif (rt_name == "rt_jit_invoke_tramp"):
        return 7
    else:
        return -1

# Build the runtime ABI descriptor (name, arity, variadic-p, gc-p, clobbers, kind)
# driving MIR safepoint flags and call.rt / tailcall.rt lowering.
def xa_be_x64_rt_abi(rt_name):
    var_p = xa_be_x64_rt_variadic_p(rt_name)
    arity = (-1 if al_truthy(var_p) else xa_be_x64_rt_fixed_arity_1(rt_name))
    gc_p = (not al_truthy(xa_be_x64_rt_nogc_p(rt_name)))
    clobs = xa_be_x64_c_clobbers()
    kind = (sym("variadic") if al_truthy(var_p) else sym("fixed"))
    return [rt_name, arity, var_p, gc_p, clobs, kind]

# Map an x86-64 GPR name ("rax".."r15") to its hardware encoding index 0..15, or -1.
def xa_be_x64_gpr_id(rname):
    if (not stringp(rname)):
        return -1
    else:
        n = al_len(rname)
        if (n == 3):
            if (not (al_at(rname, 0) == 114)):
                return -1
            else:
                match al_at(rname, 1):
                    case 97:
                        if (al_at(rname, 2) == 120):
                            return 0
                        else:
                            return -1
                    case 99:
                        if (al_at(rname, 2) == 120):
                            return 1
                        else:
                            return -1
                    case 100:
                        match al_at(rname, 2):
                            case 120:
                                return 2
                            case 105:
                                return 7
                            case _:
                                return -1
                    case 98:
                        match al_at(rname, 2):
                            case 120:
                                return 3
                            case 112:
                                return 5
                            case _:
                                return -1
                    case 115:
                        match al_at(rname, 2):
                            case 112:
                                return 4
                            case 105:
                                return 6
                            case _:
                                return -1
                    case 49:
                        c2 = al_at(rname, 2)
                        if ((c2 >= 48) and (c2 <= 53)):
                            return al_wrap((10 + al_wrap((c2 - 48))))
                        else:
                            return -1
                    case _:
                        return -1
        elif (n == 2):
            if (not (al_at(rname, 0) == 114)):
                return -1
            else:
                match al_at(rname, 1):
                    case 56:
                        return 8
                    case 57:
                        return 9
                    case _:
                        return -1
        else:
            return -1

# Map an x86-64 XMM register name ("xmm0".."xmm15") to its index 0..15, or -1.
def xa_be_x64_xmm_id(rname):
    if (not stringp(rname)):
        return -1
    else:
        n = al_len(rname)
        if ((n == 4) and (al_at(rname, 0) == 120) and (al_at(rname, 1) == 109) and (al_at(rname, 2) == 109)):
            c3 = al_at(rname, 3)
            if ((c3 >= 48) and (c3 <= 57)):
                return al_wrap((c3 - 48))
            else:
                return -1
        elif ((n == 5) and (al_at(rname, 0) == 120) and (al_at(rname, 1) == 109) and (al_at(rname, 2) == 109) and (al_at(rname, 3) == 49)):
            c4 = al_at(rname, 4)
            if ((c4 >= 48) and (c4 <= 53)):
                return al_wrap((10 + al_wrap((c4 - 48))))
            else:
                return -1
        else:
            return -1

# Frame descriptor:
# (list 'x64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
#       stage-start saved-roots-regs saved-raw-offs raw-off-map
#       tmp0-off tmp1-off tmp2-off tmp3-off raw-sub total-frame-bytes vrep-m has-simd live-m
#       prof-fid prof-off alloca-base alloca-map
#       [pos-after-prof top-used])
#       prof-fid prof-off alloca-base alloca-map)
# Frame accessor: whether the prologue emits a GC-scanned counted slot header.
def xa_be_x64_fr_counted_p(fr):
    return nth(1, fr)

# Frame accessor: whether the function omits push rbp / mov rbp, rsp completely.
def xa_be_x64_fr_frameless_p(fr):
    return nth(2, fr)

# Frame accessor: count of RA-assigned GC spill slots plus saved callee-root slots.
def xa_be_x64_fr_n_gc_ra(fr):
    return nth(3, fr)

# Frame accessor: peak GC-rooted call/closure/arena staging slots needed in this function.
def xa_be_x64_fr_max_stage(fr):
    return nth(4, fr)

# Frame accessor: total GC-scanned qwords pushed below rbp (RA GC slots + staging slots).
def xa_be_x64_fr_n_tot(fr):
    return nth(5, fr)

# Frame accessor: starting GC-slot index of the reusable call/closure staging area.
def xa_be_x64_fr_stage_start(fr):
    return nth(6, fr)

# Frame accessor: ordered list of callee-saved root GPR names preserved across the call.
def xa_be_x64_fr_saved_roots(fr):
    return nth(7, fr)

# Frame accessor: (reg . rbp-disp) pairs for saving callee-saved roots in uncounted frames.
def xa_be_x64_fr_saved_raw_offs(fr):
    return nth(8, fr)

# Frame accessor: map from RA raw/SIMD spill slot index to negative rbp byte displacement.
def xa_be_x64_fr_raw_map(fr):
    return nth(9, fr)

# Frame accessor: rbp offset of 16B-aligned backend scratch region tmp0.
def xa_be_x64_fr_tmp0(fr):
    return nth(10, fr)

# Frame accessor: rbp offset of 16B-aligned backend scratch region tmp1.
def xa_be_x64_fr_tmp1(fr):
    return nth(11, fr)

# Frame accessor: rbp offset of 16B-aligned backend scratch region tmp2.
def xa_be_x64_fr_tmp2(fr):
    return nth(12, fr)

# Frame accessor: rbp offset of 16B-aligned backend scratch region tmp3.
def xa_be_x64_fr_tmp3(fr):
    return nth(13, fr)

# Frame accessor: bytes to subtract from rsp below the pushed GC header+slots.
def xa_be_x64_fr_raw_sub(fr):
    return nth(14, fr)

# Frame accessor: total 16B-aligned frame bytes allocated below saved rbp.
def xa_be_x64_fr_tot_bytes(fr):
    return nth(15, fr)

# Frame accessor: map from vreg id to normalized representation (e.g. "simd", "f64", "val").
def xa_be_x64_fr_vrep_m(fr):
    return nth(16, fr)

# Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte XMM save/restore.
def xa_be_x64_fr_has_simd(fr):
    return nth(17, fr)

# Frame accessor: set of vreg ids with non-negative live intervals (filters dead defs/params).
def xa_be_x64_fr_live_m(fr):
    return nth(18, fr)

# Frame accessor: numeric profiler function id from (prof-fid N), or nil when unprofiled.
def xa_be_x64_fr_prof_fid(fr):
    return nth(19, fr)

# Frame accessor: rbp offset of the 8-byte RDTSC entry timestamp slot when profiling is enabled.
def xa_be_x64_fr_prof_off(fr):
    return nth(20, fr)

# Frame accessor: lowest negative rbp displacement anchoring l.alloca raw stack buffers.
def xa_be_x64_fr_alloca_base(fr):
    return nth(21, fr)

# Frame accessor: map from l.alloca destination vreg name to byte offset from alloca-base.
def xa_be_x64_fr_alloca_map(fr):
    return nth(22, fr)

def xa_be_x64_fr_pos_after_prof(fr):
    return nth(23, fr)

def xa_be_x64_fr_top_used(fr):
    return nth(24, fr)

# Test whether an AIR attribute list carries a truthy boolean flag (bare or (key val)).
def xa_be_x64_attr_flag_p(attrs, key):
    h = xa_air_v_get_attr(attrs, key)
    if (h is None):
        return xa_air_v_has_attr_p(attrs, key)
    else:
        return (not (tail(h) is None))

# Verify all switch arm keys are fixnum-sized integers and find their [min, max] bounds.
def xa_be_x64_switch_jtbl_scan(arms, scrut_val_p, mn, mx, n):
    if (arms is None):
        return [n, mn, mx]
    else:
        key = xa_air_v_op_arg1(head(arms))
        if ((not numberp(key)) or f64p(key) or (not al_truthy(xa_be_x64_fixnum_fits(key)))):
            return None
        else:
            nmn = (key if ((mn is None) or (key < mn)) else mn)
            nmx = (key if ((mx is None) or (key > mx)) else mx)
            return xa_be_x64_switch_jtbl_scan(tail(arms), scrut_val_p, nmn, nmx, al_wrap((n + 1)))

# Decide whether a switch terminator qualifies for dense jump-table lowering
# (>=4 integer arms, span <= 256, density <= 2*n + 8) and extract its dispatch descriptor.
def xa_be_x64_switch_jtbl_info(args, valtbl):
    if (not pairp(args)):
        return None
    else:
        op_scrut = head(args)
        sty = xa_air_v_op_type(op_scrut, valtbl)
        scrut_val_p = xa_air_v_type_is_p(sty, "val")
        rev_rest = reverse(tail(args))
        def_bref = head(rev_rest)
        arms = reverse(tail(rev_rest))
        sc = xa_be_x64_switch_jtbl_scan(arms, scrut_val_p, None, None, 0)
        if (sc is None):
            return None
        else:
            n = nth(0, sc)
            mn = nth(1, sc)
            mx = nth(2, sc)
            span = ((mx - mn) + 1)
            if ((n >= 4) and (span > 0) and (span <= 256) and (span <= (al_wrap((2 * n)) + 8))):
                return [op_scrut, scrut_val_p, mn, span, arms, def_bref]
            else:
                return None

# Scan allocated vregs to find the highest raw-slot index and mark which slots hold 16B SIMD values.
def xa_be_x64_scan_raw_slots(vregs, i, n, loc_map, simd_m, max_idx):
    if (i >= n):
        return cons(simd_m, max_idx)
    else:
        vr = al_vec_ref(vregs, i)
        vid = xa_air_ra_vreg_id(vr)
        rep = xa_air_ra_vreg_rep(vr)
        loc = xa_sb_get_val(vid, loc_map)
        if ((not (loc is None)) and al_truthy(xa_air_ra_raw_slot_p(loc))):
            sidx = nth(1, loc)
            nmax = (sidx if (sidx > max_idx) else max_idx)
            nsm = (xa_sb_put(sidx, True, simd_m) if (rep == "simd") else simd_m)
            return xa_be_x64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, nsm, nmax)
        else:
            return xa_be_x64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, simd_m, max_idx)

# Detect whether any MIR vreg has "simd" representation so XMM helpers preserve full 128-bit lanes.
def xa_be_x64_vregs_has_simd_p(vregs, i, n):
    if (i >= n):
        return None
    elif (xa_air_ra_vreg_rep(al_vec_ref(vregs, i)) == "simd"):
        return True
    else:
        return xa_be_x64_vregs_has_simd_p(vregs, al_wrap((i + 1)), n)

# Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots.
def xa_be_x64_split_raw_slots(i, max_idx, simd_m, s16_acc, s8_acc):
    if (i > max_idx):
        return cons(reverse(s16_acc), reverse(s8_acc))
    elif al_truthy(xa_sb_has_p(i, simd_m)):
        return xa_be_x64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, cons(i, s16_acc), s8_acc)
    else:
        return xa_be_x64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, s16_acc, cons(i, s8_acc))

# Assign 16-byte-aligned negative rbp offsets to each SIMD raw spill slot.
def xa_be_x64_map_16b_slots(slots, base_pos, m):
    if (slots is None):
        return m
    else:
        npos = al_wrap((base_pos + 16))
        return xa_be_x64_map_16b_slots(tail(slots), npos, xa_sb_put(head(slots), al_wrap((0 - npos)), m))

# Assign 8-byte negative rbp offsets to each scalar raw spill slot.
def xa_be_x64_map_8b_slots(slots, base_pos, m):
    if (slots is None):
        return m
    else:
        npos = al_wrap((base_pos + 8))
        return xa_be_x64_map_8b_slots(tail(slots), npos, xa_sb_put(head(slots), al_wrap((0 - npos)), m))

# Unwrap RA saved-root entries into a plain list of callee-saved GPR names.
def xa_be_x64_extract_root_regs(saved_roots, acc):
    if (saved_roots is None):
        return reverse(acc)
    else:
        it = head(saved_roots)
        r = (tail(it) if pairp(it) else it)
        return xa_be_x64_extract_root_regs(tail(saved_roots), cons(r, acc))

# Assign 8-byte negative rbp save offsets for callee-saved roots in uncounted frames.
def xa_be_x64_map_saved_regs(regs, base_pos, acc):
    if (regs is None):
        return reverse(acc)
    else:
        npos = al_wrap((base_pos + 8))
        return xa_be_x64_map_saved_regs(tail(regs), npos, cons(cons(head(regs), al_wrap((0 - npos))), acc))

# Count GPR versus FP/SIMD function parameters to detect SysV register overflow (>6 GPR or >8 XMM).
def xa_be_x64_count_params_kinds(params, gcnt, fcnt):
    if (params is None):
        return cons(gcnt, fcnt)
    else:
        pty = xa_air_v_param_type(head(params))
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (pty is None) else pty)))
        if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            return xa_be_x64_count_params_kinds(tail(params), gcnt, al_wrap((fcnt + 1)))
        else:
            return xa_be_x64_count_params_kinds(tail(params), al_wrap((gcnt + 1)), fcnt)

# Count GPR versus FP/SIMD call arguments to detect extra-arg staging needs.
def xa_be_x64_count_args_kinds(args, gcnt, fcnt, valtbl):
    if (args is None):
        return cons(gcnt, fcnt)
    else:
        oty = xa_air_v_op_type(head(args), valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (oty is None) else oty)))
        if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            return xa_be_x64_count_args_kinds(tail(args), gcnt, al_wrap((fcnt + 1)), valtbl)
        else:
            return xa_be_x64_count_args_kinds(tail(args), al_wrap((gcnt + 1)), fcnt, valtbl)

# Return true if a call's arguments exceed x86-64's 6 GPR or 8 XMM argument registers.
def xa_be_x64_extra_args_need_p(args, valtbl):
    kc = xa_be_x64_count_args_kinds(args, 0, 0, valtbl)
    return ((head(kc) > 6) or (tail(kc) > 8))

# Check whether a resolved parallel-copy sequence touches frame-relative scratch slots.
def xa_be_x64_movs_need_tmp_p(movs):
    if (movs is None):
        return None
    elif al_truthy((lambda d, s: ((pairp(d) and (al_eq(head(d), sym("scratch-slot")) or (al_eq(head(d), sym("fp-tmp")) or (al_eq(head(d), sym("fp-tmp2")) or (al_eq(head(d), sym("simd-tmp")) or al_eq(head(d), sym("simd-tmp2"))))))) or (pairp(s) and (al_eq(head(s), sym("scratch-slot")) or (al_eq(head(s), sym("fp-tmp")) or (al_eq(head(s), sym("fp-tmp2")) or (al_eq(head(s), sym("simd-tmp")) or al_eq(head(s), sym("simd-tmp2")))))))))(nth(1, head(movs)), nth(2, head(movs)))):
        return True
    else:
        return xa_be_x64_movs_need_tmp_p(tail(movs))

# Check whether any RA-generated parallel copy in the function requires frame scratch slots.
def xa_be_x64_parcopies_need_tmp_p(pcs):
    if (pcs is None):
        return None
    elif al_truthy(xa_be_x64_movs_need_tmp_p(nth(2, head(pcs)))):
        return True
    else:
        return xa_be_x64_parcopies_need_tmp_p(tail(pcs))

# Scan all blocks to determine if any instruction or terminator can invoke a runtime/callee
# (disqualifying frameless leaf emission).
def xa_be_x64_fn_has_any_call_p(blks, i, n):
    if (i >= n):
        return None
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        ni = xa_air_v_ninsts(insts)
        term = xa_air_blk_term(blk)
        tm_op = ("" if (term is None) else str(xa_air_term_op(term)))
        if (al_truthy(xa_be_x64_insts_have_call_p(insts, 0, ni)) or (tm_op == "tailcall.clo") or (tm_op == "tailcall.rt") or (tm_op == "h.catch-ret") or ((tm_op == "trap") and pairp(xa_air_term_args(term)) and (str(xa_air_v_op_arg1(head(xa_air_term_args(term)))) == "user"))):
            return True
        else:
            return xa_be_x64_fn_has_any_call_p(blks, al_wrap((i + 1)), n)

# Check whether a block's instruction vector contains any call, allocation, WB, arena, catch, or memset op.
def xa_be_x64_insts_have_call_p(insts, i, n):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        if ((op == "call") or (op == "call.u") or (op == "call.clo") or (op == "call.rt") or (op == "h.mv.call") or (op == "l.alloc") or (op == "l.alloc.fill") or (op == "l.store.wb") or (op == "h.arena.enter") or (op == "h.arena.exit") or (op == "h.catch.enter") or (op == "l.memset") or ((op == "h.clo.new") and (xa_list_len(args) > 1))):
            return True
        else:
            return xa_be_x64_insts_have_call_p(insts, al_wrap((i + 1)), n)

# Compute how many GC-rooted staging qwords one instruction needs across a safepoint
# (closure/variadic argv, multi-value arena exit, closure env capture, or alloc.fill).
def xa_be_x64_inst_stage_need(ins):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    if ((op == "call.clo") or (op == "h.mv.call")):
        return xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
    elif (op == "call.rt"):
        rt_name = xa_air_v_callee_name(args)
        if (stringp(rt_name) and al_truthy(xa_be_x64_rt_variadic_p(rt_name))):
            return xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
        else:
            return 0
    elif (op == "h.arena.exit"):
        if (xa_list_len(dsts) > 1):
            return xa_list_len(args)
        else:
            return 0
    elif ((op == "h.clo.new") and (xa_list_len(args) > 1)):
        return xa_list_len(args)
    elif (op == "l.alloc.fill"):
        return 1
    else:
        return 0

# Compute GC-rooted staging qwords required by tailcall.clo, variadic tailcall.rt, or user trap.
def xa_be_x64_term_stage_need(term):
    if (term is None):
        return 0
    else:
        op = str(xa_air_term_op(term))
        args = xa_air_term_args(term)
        if (op == "tailcall.clo"):
            return xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
        elif (op == "tailcall.rt"):
            rt_name = xa_air_v_callee_name(args)
            if (stringp(rt_name) and al_truthy(xa_be_x64_rt_variadic_p(rt_name))):
                return xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
            else:
                return 0
        elif (op == "trap"):
            if (pairp(args) and (str(xa_air_v_op_arg1(head(args))) == "user")):
                return xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
            else:
                return 0
        else:
            return 0

# Compute the maximum staging slot requirement across a single block's instructions.
def xa_be_x64_blk_max_stage(insts, i, n, mx):
    if (i >= n):
        return mx
    else:
        need = xa_be_x64_inst_stage_need(xa_air_v_inst_at(insts, i))
        return xa_be_x64_blk_max_stage(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need))

# Conservatively detect instructions whose lowering may spill a register to [rbp+tmp0..tmp3].
def xa_be_x64_inst_may_use_tmp_p(ins):
    op = str(xa_air_inst_op(ins))
    return ((op == "l.bswap") or ((op == "l.rotr32") or ((op == "l.cpu.has") or ((op == "l.fence") or ((op == "l.sys") or ((op == "l.xchg") or ((op == "l.xadd") or ((op == "l.cas") or ((op == "l.fma") or ((op == "l.fsqrt") or ((op == "l.fadd") or ((op == "l.fsub") or ((op == "l.fmul") or ((op == "l.fdiv") or ((op == "l.fcmp") or ((op == "l.cvt.i64.f64") or ((op == "l.cvt.f64.i64") or ((op == "l.cvt.f32.f64") or ((op == "l.cvt.f64.f32") or ((op == "l.shl") or ((op == "l.shr") or ((op == "l.sar") or ((op == "l.add.ovf") or ((op == "l.sub.ovf") or ((op == "l.mul.ovf") or ((op == "l.add.c") or ((op == "l.sub.c") or ((op == "l.load") or ((op == "l.load.imm") or ((op == "l.load.vol") or ((op == "l.load.acq") or ((op == "l.load.sc") or ((op == "l.loadx") or ((op == "l.store") or ((op == "l.store.rel") or ((op == "l.store.sc") or ((op == "l.storex") or ((op == "l.tc.load") or ((op == "l.tc.store") or ((op == "v.load") or ((op == "v.store") or ((op == "v.add") or ((op == "v.mul") or ((op == "v.fma") or ((op == "v.cmpeq") or ((op == "v.movemask") or ((op == "v.broadcast") or ((op == "v.reduce") or ((op == "l.eq") or ((op == "l.ne") or ((op == "l.lt") or ((op == "l.le") or ((op == "l.gt") or ((op == "l.ge") or ((op == "l.ult") or ((op == "l.ule") or ((op == "l.ugt") or (op == "l.uge"))))))))))))))))))))))))))))))))))))))))))))))))))))))))))

# Conservatively detect terminators (multi-arg tailcalls, jump-table switches, MV ret)
# that may require rbp-relative scratch slots.
def xa_be_x64_term_may_use_tmp_p(tm, valtbl):
    if (tm is None):
        return None
    else:
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        return al_or((((lambda kc: ((head(kc) > 6) or (tail(kc) >= 2)))(xa_be_x64_count_args_kinds(tail(args), 0, 0, valtbl)) if pairp(args) else None) if ((op == "tailcall") or ((op == "tailcall.u") or (op == "tailcall.rt"))) else None), lambda: (((op == "switch") and (pairp(args) and ((not al_eq(xa_air_v_op_tag(head(args)), sym("var"))) or (not (xa_be_x64_switch_jtbl_info(args, valtbl) is None))))) or ((op == "ret") and (xa_list_len(args) > 1))))

# Check whether any instruction in a block may use frame scratch slots.
def xa_be_x64_blk_uses_tmp_p(insts, i, n):
    if (i >= n):
        return None
    elif al_truthy(xa_be_x64_inst_may_use_tmp_p(xa_air_v_inst_at(insts, i))):
        return True
    else:
        return xa_be_x64_blk_uses_tmp_p(insts, al_wrap((i + 1)), n)

# Check whether any block or terminator in a function may require rbp-relative scratch slots.
def xa_be_x64_fn_uses_tmp_p(blks, i, n, valtbl):
    if (i >= n):
        return None
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        if (al_truthy(xa_be_x64_blk_uses_tmp_p(insts, 0, xa_air_v_ninsts(insts))) or al_truthy(xa_be_x64_term_may_use_tmp_p(xa_air_blk_term(blk), valtbl))):
            return True
        else:
            return xa_be_x64_fn_uses_tmp_p(blks, al_wrap((i + 1)), n, valtbl)

# Compute the peak GC-rooted staging slot count across all blocks and terminators of a function.
def xa_be_x64_fn_max_stage(blks, i, n, mx):
    if (i >= n):
        return mx
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        m1 = xa_be_x64_blk_max_stage(insts, 0, xa_air_v_ninsts(insts), mx)
        m2 = xa_be_x64_term_stage_need(xa_air_blk_term(blk))
        return xa_be_x64_fn_max_stage(blks, al_wrap((i + 1)), n, xa_be_x64_max2(m1, m2))

# Single-pass scan for (cons max-stage has-call) over all blocks/instructions
def xa_be_x64_scan_blk_frame(insts, i, n, mx, hc):
    if (i >= n):
        return cons(mx, hc)
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        c0 = (al_at(op, 0) if (al_len(op) > 0) else 0)
        if (c0 == 99):
            need = (xa_be_x64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1))) if (op == "call.clo") else ((lambda args: (lambda rt_name: (xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1))) if (stringp(rt_name) and al_truthy(xa_be_x64_rt_variadic_p(rt_name))) else 0))(xa_air_v_callee_name(args)))(xa_air_inst_args(ins)) if (op == "call.rt") else 0))
            return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need), True)
        elif (c0 == 104):
            if (op == "h.mv.call"):
                need = xa_be_x64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1)))
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need), True)
            elif (op == "h.arena.exit"):
                need = (xa_list_len(xa_air_inst_args(ins)) if (xa_list_len(xa_air_inst_dsts(ins)) > 1) else 0)
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need), True)
            elif (op == "h.clo.new"):
                na = xa_list_len(xa_air_inst_args(ins))
                if (na > 1):
                    return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, na), True)
                else:
                    return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
            elif ((op == "h.arena.enter") or (op == "h.catch.enter")):
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
            else:
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
        elif (c0 == 108):
            c2 = (al_at(op, 2) if (al_len(op) > 2) else 0)
            if (c2 == 97):
                if (op == "l.alloc.fill"):
                    return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, 1), True)
                elif (op == "l.alloc"):
                    return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
                else:
                    return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
            elif ((c2 == 115) and (op == "l.store.wb")):
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
            elif ((c2 == 109) and (op == "l.memset")):
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
            else:
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
        else:
            return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)

def xa_be_x64_scan_fn_frame(blks, i, n, mx, hc):
    if (i >= n):
        return cons(mx, hc)
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        r1 = xa_be_x64_scan_blk_frame(insts, 0, xa_air_v_ninsts(insts), mx, hc)
        mx1 = head(r1)
        hc1 = tail(r1)
        term = xa_air_blk_term(blk)
        if (term is None):
            return xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1)
        else:
            tm_op = str(xa_air_term_op(term))
            c0 = (al_at(tm_op, 0) if (al_len(tm_op) > 0) else 0)
            if (c0 == 116):
                targs = xa_air_term_args(term)
                tneed = xa_be_x64_term_stage_need(term)
                thc = (hc1 if al_truthy(hc1) else ((tm_op == "tailcall.clo") or ((tm_op == "tailcall.rt") or ((tm_op == "trap") and (pairp(targs) and (str(xa_air_v_op_arg1(head(targs))) == "user"))))))
                return xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, xa_be_x64_max2(mx1, tneed), thc)
            elif ((c0 == 104) and (tm_op == "h.catch-ret")):
                return xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, True)
            else:
                return xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1)

# Compute the complete x86-64 stack frame layout (counted vs uncounted vs frameless,
# GC header/slots, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area).
def xa_be_x64_build_frame_opts(air_fn, mfn, ra_res, vrep_m, frameless_mode):
    blks = xa_air_fn_blocks(air_fn)
    nb = xa_air_v_nblks(blks)
    valtbl = xa_air_fn_valtbl(air_fn)
    vregs = xa_air_ra_mfn_vregs(mfn)
    nv = al_len(vregs)
    loc_map = xa_air_ra_res_loc_map(ra_res)
    ra_counted = xa_air_ra_res_counted_p(ra_res)
    ra_ngc = xa_air_ra_res_n_gc_slots(ra_res)
    fscan = xa_be_x64_scan_fn_frame(blks, 0, nb, 0, None)
    max_stage = head(fscan)
    has_call = tail(fscan)
    has_simd = xa_be_x64_vregs_has_simd_p(vregs, 0, nv)
    live_m = xa_be_x64_live_vids_map(xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(ra_res)), {})
    pc_tmp = xa_be_x64_parcopies_need_tmp_p(xa_air_ra_res_parcopies(ra_res))
    saved_roots = xa_be_x64_extract_root_regs(xa_air_ra_res_saved_roots(ra_res), None)
    k_roots = xa_list_len(saved_roots)
    eff_counted = (ra_counted if al_truthy(ra_counted) else (max_stage > 0))
    eff_ngc_ra = ((ra_ngc if al_truthy(ra_counted) else k_roots) if al_truthy(eff_counted) else 0)
    n_tot = (al_wrap((eff_ngc_ra + max_stage)) if al_truthy(eff_counted) else 0)
    stage_start = eff_ngc_ra
    rscan = xa_be_x64_scan_raw_slots(vregs, 0, nv, loc_map, {}, -1)
    simd_m = head(rscan)
    max_raw_idx = tail(rscan)
    has_raw = (max_raw_idx >= 0)
    prof_h = xa_air_v_get_attr(xa_air_fn_attrs(air_fn), "prof-fid")
    prof_fid = (tail(prof_h) if ((not (prof_h is None)) and numberp(tail(prof_h))) else None)
    alloca_scan = xa_air_ra_scan_allocas(air_fn)
    total_alloca_bytes = head(alloca_scan)
    alloca_offs_map = tail(alloca_scan)
    has_alloca = (total_alloca_bytes > 0)
    has_mv_extras = (xa_list_len(xa_air_fn_rets(air_fn)) > 4)
    can_frameless_base = ((not al_truthy(eff_counted)) and ((not al_truthy(has_call)) and ((saved_roots is None) and ((not al_truthy(has_raw)) and ((prof_fid is None) and ((not al_truthy(has_alloca)) and (not al_truthy(has_mv_extras))))))))
    frameless_p = (None if al_eq(frameless_mode, sym("force-frame")) else (((not al_truthy(pc_tmp)) if al_truthy(can_frameless_base) else None) if al_eq(frameless_mode, sym("try-frameless")) else (((((not al_truthy(xa_be_x64_fn_uses_tmp_p(blks, 0, nb, valtbl))) if al_truthy((lambda pk: ((head(pk) <= 6) and (tail(pk) < 2)))(xa_be_x64_count_params_kinds(xa_air_fn_params(air_fn), 0, 0))) else None) if (not al_truthy(has_simd)) else None) if (not al_truthy(pc_tmp)) else None) if al_truthy(can_frameless_base) else None)))
    rsplit = (xa_be_x64_split_raw_slots(0, max_raw_idx, simd_m, None, None) if al_truthy(has_raw) else cons(None, None))
    s16 = head(rsplit)
    s8 = tail(rsplit)
    n16 = xa_list_len(s16)
    n8 = xa_list_len(s8)
    top_used = al_wrap((8 * al_wrap((1 + n_tot))))
    saved_raw_regs = (None if al_truthy(eff_counted) else saved_roots)
    n_saved_raw = xa_list_len(saved_raw_regs)
    pos_after_16 = ((lambda first16: al_wrap((first16 + al_wrap((16 * n16)))))(xa_be_x64_align_up(top_used, 16)) if (n16 > 0) else top_used)
    rmap0 = (xa_be_x64_map_16b_slots(s16, xa_be_x64_align_up(top_used, 16), {}) if (n16 > 0) else {})
    saved_raw_offs = xa_be_x64_map_saved_regs(saved_raw_regs, pos_after_16, None)
    pos_after_saved = al_wrap((pos_after_16 + al_wrap((8 * n_saved_raw))))
    rmap1 = xa_be_x64_map_8b_slots(s8, pos_after_saved, rmap0)
    pos_after_8 = al_wrap((pos_after_saved + al_wrap((8 * n8))))
    prof_off = (0 if (prof_fid is None) else al_wrap((0 - al_wrap((pos_after_8 + 8)))))
    pos_after_prof = (pos_after_8 if (prof_fid is None) else al_wrap((pos_after_8 + 8)))
    tmp_base = xa_be_x64_align_up(pos_after_prof, 16)
    tmp0_off = al_wrap((0 - al_wrap((tmp_base + 16))))
    tmp1_off = al_wrap((0 - al_wrap((tmp_base + 32))))
    tmp2_off = al_wrap((0 - al_wrap((tmp_base + 48))))
    tmp3_off = al_wrap((0 - al_wrap((tmp_base + 64))))
    alloca_start_pos = xa_be_x64_align_up(al_wrap((tmp_base + 64)), 16)
    alloca_end_pos = xa_be_x64_align_up(al_wrap((alloca_start_pos + total_alloca_bytes)), 16)
    alloca_base_rbp_off = (al_wrap((0 - alloca_end_pos)) if al_truthy(has_alloca) else 0)
    total_below = (0 if al_truthy(frameless_p) else (alloca_end_pos if al_truthy(has_alloca) else xa_be_x64_align_up(al_wrap((tmp_base + 64)), 16)))
    raw_sub = (0 if al_truthy(frameless_p) else al_wrap((total_below - top_used)))
    return [sym("x64-frame"), eff_counted, frameless_p, eff_ngc_ra, max_stage, n_tot, stage_start, saved_roots, saved_raw_offs, rmap1, tmp0_off, tmp1_off, tmp2_off, tmp3_off, raw_sub, total_below, vrep_m, has_simd, live_m, prof_fid, prof_off, alloca_base_rbp_off, alloca_offs_map, pos_after_prof, top_used]

# Build the default x86-64 frame descriptor using conservative frameless eligibility.
def xa_be_x64_build_frame(air_fn, mfn, ra_res, vrep_m):
    return xa_be_x64_build_frame_opts(air_fn, mfn, ra_res, vrep_m, None)

# Convert RA loc -> concrete x64 operand:
# (cons 'gpr id) | (cons 'xmm id) | (cons 'mem off) | (cons 'mem-simd off) | (cons 'mem-16tmp off)
def xa_be_x64_resolve_loc_typed(loc, simd_p, fr):
    if stringp(loc):
        gid = xa_be_x64_gpr_id(loc)
        if (gid >= 0):
            return cons(sym("gpr"), gid)
        else:
            xid = xa_be_x64_xmm_id(loc)
            if (xid >= 0):
                return cons(sym("xmm"), xid)
            else:
                raise RuntimeError(("Unknown x64 register: " + loc))
    elif pairp(loc):
        tag = head(loc)
        if al_eq(tag, sym("gc-slot")):
            return cons(sym("mem"), al_wrap((-16 - al_wrap((8 * nth(1, loc))))))
        elif al_eq(tag, sym("raw-slot")):
            off = xa_sb_get_val(nth(1, loc), xa_be_x64_fr_raw_map(fr))
            if (off is None):
                raise RuntimeError(("Missing raw-slot offset: " + str(nth(1, loc))))
            else:
                return cons((sym("mem-simd") if al_truthy(simd_p) else sym("mem")), off)
        elif al_eq(tag, sym("simd-slot")):
            off = xa_sb_get_val(nth(1, loc), xa_be_x64_fr_raw_map(fr))
            if (off is None):
                raise RuntimeError(("Missing simd-slot offset: " + str(nth(1, loc))))
            else:
                return cons(sym("mem-simd"), off)
        elif al_eq(tag, sym("scratch-slot")):
            return cons(sym("mem"), xa_be_x64_fr_tmp0(fr))
        elif al_eq(tag, sym("fp-tmp")):
            return cons(sym("mem-16tmp"), xa_be_x64_fr_tmp0(fr))
        elif al_eq(tag, sym("fp-tmp2")):
            return cons(sym("mem-16tmp"), xa_be_x64_fr_tmp1(fr))
        elif al_eq(tag, sym("simd-tmp")):
            return cons(sym("mem-simd"), xa_be_x64_fr_tmp0(fr))
        elif al_eq(tag, sym("simd-tmp2")):
            return cons(sym("mem-simd"), xa_be_x64_fr_tmp1(fr))
        else:
            raise RuntimeError(("Unsupported loc: " + format_sexp(loc)))
    else:
        raise RuntimeError(("Invalid loc: " + format_sexp(loc)))

# Resolve an RA location to a non-SIMD concrete x86-64 operand (gpr, xmm, or rbp-relative mem).
def xa_be_x64_resolve_loc(loc, fr):
    return xa_be_x64_resolve_loc_typed(loc, None, fr)

# Compute the rbp displacement for counted GC slot s: -16 - 8*s (below saved rbp and slot-count header).
def xa_be_x64_gc_slot_off(s):
    return al_wrap((-16 - al_wrap((8 * s))))

# Compute the rbp displacement for reusable GC staging slot idx.
def xa_be_x64_stage_slot_off(fr, idx):
    return xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(fr) + idx)))

# Return the lowest rbp displacement of a reversed-order staged argv array so [argv + 8*j] ascends.
def xa_be_x64_stage_argv_off(fr, argc):
    return xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(fr) + al_wrap((argc - 1)))))

# State threaded through codegen:
# (list acc cold-acc cmod)
# Prepend one x86-64 IR instruction onto the hot code accumulator in codegen state.
def xa_be_x64_emit(ins, st):
    return [cons(ins, nth(0, st)), nth(1, st), nth(2, st)]

# Prepend one x86-64 IR instruction onto the out-of-line cold code accumulator.
def xa_be_x64_emit_cold(ins, st):
    return [nth(0, st), cons(ins, nth(1, st)), nth(2, st)]

# Allocate a fresh local code label from the module state while preserving accumulators.
def xa_be_x64_new_lbl(pfx, st):
    lp = xa_cmod_label(pfx, nth(2, st))
    return cons(head(lp), [nth(0, st), nth(1, st), tail(lp)])

# Extract the hardware GPR id (0..15) from a resolved operand, or -1 if memory/XMM.
def xa_be_x64_op_gpr_id(xloc):
    if (pairp(xloc) and al_eq(head(xloc), sym("gpr"))):
        return tail(xloc)
    else:
        return -1

# Extract the hardware XMM id (0..15) from a resolved operand, or -1 if memory/GPR.
def xa_be_x64_op_xmm_id(xloc):
    if (pairp(xloc) and al_eq(head(xloc), sym("xmm"))):
        return tail(xloc)
    else:
        return -1

# Return the first candidate register id not present in the forbidden set.
def xa_be_x64_pick_temp_loop(cands, forbid):
    if (cands is None):
        return 0
    elif al_truthy(xa_be_x64_in_list_p(head(cands), forbid)):
        return xa_be_x64_pick_temp_loop(tail(cands), forbid)
    else:
        return head(cands)

# Pick a temporary GPR outside the forbidden list (preferring caller-saved regs) for save/restore use.
def xa_be_x64_pick_gpr_temp(forbid):
    return xa_be_x64_pick_temp_loop([0, 1, 2, 6, 7, 8, 9, 10], forbid)

# Pick a temporary XMM register outside the forbidden list (preferring xmm15/xmm14 first).
def xa_be_x64_pick_xmm_temp(forbid):
    return xa_be_x64_pick_temp_loop([15, 14, 0, 1, 2, 3], forbid)

# Emit a move loading a resolved GPR, rbp-relative slot, or XMM operand into a target GPR.
def xa_be_x64_load_gpr(xloc, reg, st):
    tag = head(xloc)
    val = tail(xloc)
    if al_eq(tag, sym("gpr")):
        if (val == reg):
            return st
        else:
            return xa_be_x64_emit([1, reg, val], st)
    elif al_eq(tag, sym("mem")):
        return xa_be_x64_emit([2, reg, 5, val], st)
    elif al_eq(tag, sym("xmm")):
        return xa_be_x64_emit([80, reg, val], st)
    else:
        return st

# Emit a move storing a GPR value into a resolved GPR, rbp-relative slot, or XMM operand.
def xa_be_x64_store_gpr(xloc, reg, st):
    tag = head(xloc)
    val = tail(xloc)
    if al_eq(tag, sym("gpr")):
        if (val == reg):
            return st
        else:
            return xa_be_x64_emit([1, val, reg], st)
    elif al_eq(tag, sym("mem")):
        return xa_be_x64_emit([3, 5, val, reg], st)
    elif al_eq(tag, sym("xmm")):
        return xa_be_x64_emit([79, val, reg], st)
    else:
        return st

# Load a resolved operand into an XMM register, preserving full 128-bit lanes via tmp3
# when the function uses SIMD (since movsd only copies the low 64 bits).
def xa_be_x64_load_xmm(xloc, xreg, fr, st):
    tag = head(xloc)
    val = tail(xloc)
    if al_eq(tag, sym("xmm")):
        if (val == xreg):
            return st
        elif al_truthy(xa_be_x64_fr_has_simd(fr)):
            tmp3 = xa_be_x64_fr_tmp3(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([98, 5, tmp3, val], __th_1)
            return xa_be_x64_emit([97, xreg, 5, tmp3], __th_2)
        else:
            return xa_be_x64_emit([94, xreg, val], st)
    elif al_eq(tag, sym("mem")):
        return xa_be_x64_emit([95, xreg, 5, val], st)
    elif (al_eq(tag, sym("mem-simd")) or al_eq(tag, sym("mem-16tmp"))):
        return xa_be_x64_emit([97, xreg, 5, val], st)
    elif al_eq(tag, sym("gpr")):
        return xa_be_x64_emit([79, xreg, val], st)
    else:
        return st

# Construct a width-appropriate XMM save instruction (movups if SIMD is active, else movsd).
def xa_be_x64_xmm_save_ins(fr, base, disp, xreg):
    return [(98 if al_truthy(xa_be_x64_fr_has_simd(fr)) else 96), base, disp, xreg]

# Construct a width-appropriate XMM restore instruction (movups if SIMD is active, else movsd).
def xa_be_x64_xmm_rest_ins(fr, xreg, base, disp):
    return [(97 if al_truthy(xa_be_x64_fr_has_simd(fr)) else 95), xreg, base, disp]

# Store an XMM register into a resolved destination, preserving 128-bit SIMD lanes when active.
def xa_be_x64_store_xmm(xloc, xreg, fr, st):
    tag = head(xloc)
    val = tail(xloc)
    if al_eq(tag, sym("xmm")):
        if (val == xreg):
            return st
        elif al_truthy(xa_be_x64_fr_has_simd(fr)):
            tmp3 = xa_be_x64_fr_tmp3(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([98, 5, tmp3, xreg], __th_1)
            return xa_be_x64_emit([97, val, 5, tmp3], __th_2)
        else:
            return xa_be_x64_emit([94, val, xreg], st)
    elif al_eq(tag, sym("mem")):
        return xa_be_x64_emit([96, 5, val, xreg], st)
    elif (al_eq(tag, sym("mem-simd")) or al_eq(tag, sym("mem-16tmp"))):
        return xa_be_x64_emit([98, 5, val, xreg], st)
    elif al_eq(tag, sym("gpr")):
        return xa_be_x64_emit([80, val, xreg], st)
    else:
        return st

# Emit a move between any two resolved x86-64 locations, routing mem-to-mem copies through
# unallocated scratch r11 (two 8-byte moves for 16-byte SIMD slots).
def xa_be_x64_mov_xloc(dst_xloc, src_xloc, fr, st):
    if (dst_xloc == src_xloc):
        return st
    else:
        dt = head(dst_xloc)
        dv = tail(dst_xloc)
        s_t = head(src_xloc)
        sv = tail(src_xloc)
        if al_eq(dt, sym("gpr")):
            return xa_be_x64_load_gpr(src_xloc, dv, st)
        elif al_eq(s_t, sym("gpr")):
            return xa_be_x64_store_gpr(dst_xloc, sv, st)
        elif al_eq(dt, sym("xmm")):
            return xa_be_x64_load_xmm(src_xloc, dv, fr, st)
        elif al_eq(s_t, sym("xmm")):
            return xa_be_x64_store_xmm(dst_xloc, sv, fr, st)
        elif ((al_eq(dt, sym("mem-simd")) or al_eq(dt, sym("mem-16tmp"))) and (al_eq(s_t, sym("mem-simd")) or al_eq(s_t, sym("mem-16tmp")))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([2, 11, 5, sv], __th_1)
            __th_3 = xa_be_x64_emit([3, 5, dv, 11], __th_2)
            __th_4 = xa_be_x64_emit([2, 11, 5, al_wrap((sv + 8))], __th_3)
            return xa_be_x64_emit([3, 5, al_wrap((dv + 8)), 11], __th_4)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([2, 11, 5, sv], __th_1)
            return xa_be_x64_emit([3, 5, dv, 11], __th_2)

# Lower a cycle-free sequence of RA parallel-copy moves into concrete x86-64 instructions.
def xa_be_x64_emit_parcopy_movs(movs, fr, st):
    if (movs is None):
        return st
    else:
        m = head(movs)
        dloc = xa_be_x64_resolve_loc(nth(1, m), fr)
        sloc = xa_be_x64_resolve_loc(nth(2, m), fr)
        return xa_be_x64_emit_parcopy_movs(tail(movs), fr, xa_be_x64_mov_xloc(dloc, sloc, fr, st))

# Allocate a parallel-safe, unique static data label prefixed with the module's object prefix.
def xa_be_x64_new_data_lbl(pfx, st):
    lp = xa_cmod_next_id(nth(2, st))
    cm1 = tail(lp)
    return cons(xa_obj_sym(pfx, head(lp), cm1), [nth(0, st), nth(1, st), cm1])

# Emit an 8B-aligned immutable static f64 heap box (header 4312 + raw bits) in .data
# and load its tag-5 pointer into reg.
def xa_be_x64_emit_static_f64_box(bits, reg, st):
    lp = xa_be_x64_new_data_lbl("xbx_df64_", st)
    lbl = head(lp)
    st1 = tail(lp)
    __th_1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_cmod_emit_data([46, bits], __th_4))(xa_cmod_emit_data([46, 4312], __th_3)))(xa_cmod_emit_data([0, lbl], __th_2)))(xa_cmod_emit_data([50], __th_1)))(nth(2, st1))
    __th_2 = [nth(0, st1), nth(1, st1), __th_1]
    __th_3 = xa_be_x64_emit([15, reg, lbl], __th_2)
    return xa_be_x64_emit([11, reg, 5], __th_3)

# Pack a list of byte values little-endian into 64-bit data words in the module data section.
def xa_be_x64_emit_byte_list_data(xs, cm):
    if (xs is None):
        return cm
    else:
        b0 = (head(xs) & 255)
        r1 = tail(xs)
        b1 = ((head(r1) & 255) if pairp(r1) else 0)
        r2 = (tail(r1) if pairp(r1) else None)
        b2 = ((head(r2) & 255) if pairp(r2) else 0)
        r3 = (tail(r2) if pairp(r2) else None)
        b3 = ((head(r3) & 255) if pairp(r3) else 0)
        r4 = (tail(r3) if pairp(r3) else None)
        b4 = ((head(r4) & 255) if pairp(r4) else 0)
        r5 = (tail(r4) if pairp(r4) else None)
        b5 = ((head(r5) & 255) if pairp(r5) else 0)
        r6 = (tail(r5) if pairp(r5) else None)
        b6 = ((head(r6) & 255) if pairp(r6) else 0)
        r7 = (tail(r6) if pairp(r6) else None)
        b7 = ((head(r7) & 255) if pairp(r7) else 0)
        rest = (tail(r7) if pairp(r7) else None)
        lo32 = (b0 + ((b1 * 256) + ((b2 * 65536) + (b3 * 16777216))))
        hi32 = (b4 + ((b5 * 256) + ((b6 * 65536) + (b7 * 16777216))))
        qw = xa_be_x64_u64_to_i64((lo32 + (hi32 * 4294967296)))
        return xa_be_x64_emit_byte_list_data(rest, xa_cmod_emit_data([46, qw], cm))

# Emit a sequence of 64-bit integer words into the module data section.
def xa_be_x64_emit_i64_list_data(xs, cm):
    if (xs is None):
        return cm
    else:
        return xa_be_x64_emit_i64_list_data(tail(xs), xa_cmod_emit_data([46, head(xs)], cm))

# Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section.
def xa_be_x64_emit_i32_list_data(xs, cm):
    if (xs is None):
        return cm
    else:
        w0 = ((head(xs) + 4294967296) % 4294967296)
        w1 = (((head(tail(xs)) + 4294967296) % 4294967296) if pairp(tail(xs)) else 0)
        rest = (tail(tail(xs)) if pairp(tail(xs)) else None)
        qw = xa_be_x64_u64_to_i64((w0 + (w1 * 4294967296)))
        return xa_be_x64_emit_i32_list_data(rest, xa_cmod_emit_data([46, qw], cm))

# Tail-recursively convert a vector slice to a list.
def xa_be_x64_vec_to_list_loop(v, i, n, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_be_x64_vec_to_list_loop(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))

# Normalize a compile-time vector or list datum into a plain list for static data emission.
def xa_be_x64_vec_to_list(v):
    if vecp(v):
        return xa_be_x64_vec_to_list_loop(v, 0, al_len(v), None)
    else:
        return v

# Load constant operand into GPR `reg`, updating `cmod` in `st`
def xa_be_x64_load_const_reg(op, reg, box_int_p, data_map, st):
    tag = xa_air_v_op_tag(op)
    a1 = xa_air_v_op_arg1(op)
    if al_eq(tag, sym("imm-nil")):
        return xa_be_x64_emit([4, reg, 7], st)
    elif al_eq(tag, sym("imm-t")):
        return xa_be_x64_emit([16, reg, "rt_val_t"], st)
    elif al_eq(tag, sym("imm-i")):
        if al_truthy(box_int_p):
            if al_truthy(xa_be_x64_fixnum_fits(a1)):
                return xa_be_x64_emit([4, reg, (a1 * 8)], st)
            else:
                pair = xa_cmod_intern_big(number_to_string(a1), nth(2, st))
                lbl = xa_obj_sym("xbig_", head(pair), tail(pair))
                st1 = [nth(0, st), nth(1, st), tail(pair)]
                return xa_be_x64_emit([16, reg, lbl], st1)
        else:
            return xa_be_x64_emit([4, reg, a1], st)
    elif al_eq(tag, sym("imm-sym")):
        low = string_downcase(a1)
        if (low == "t"):
            return xa_be_x64_emit([16, reg, "rt_val_t"], st)
        else:
            pair = xa_cmod_intern_sym(low, nth(2, st))
            lbl = xa_obj_sym("xsym_", head(pair), tail(pair))
            st1 = [nth(0, st), nth(1, st), tail(pair)]
            return xa_be_x64_emit([16, reg, lbl], st1)
    elif al_eq(tag, sym("imm-str")):
        if (al_len(a1) == 0):
            return xa_be_x64_emit([16, reg, "rt_val_empty_str"], st)
        else:
            pair = xa_cmod_intern_str(a1, nth(2, st))
            lbl = xa_obj_sym("xstr_", head(pair), tail(pair))
            st1 = [nth(0, st), nth(1, st), tail(pair)]
            __th_1 = st1
            __th_2 = xa_be_x64_emit([15, reg, lbl], __th_1)
            return xa_be_x64_emit([11, reg, 2], __th_2)
    elif al_eq(tag, sym("imm-f")):
        spbits = xa_be_x64_float_special_bits(a1)
        if (not (spbits is None)):
            if al_truthy(box_int_p):
                return xa_be_x64_emit_static_f64_box(spbits, reg, st)
            else:
                return xa_be_x64_emit([4, reg, spbits], st)
        elif al_truthy(xa_air_hex_imm_p(a1)):
            hbits = xa_be_x64_parse_hex_i64(a1)
            if al_truthy(box_int_p):
                return xa_be_x64_emit_static_f64_box(hbits, reg, st)
            else:
                return xa_be_x64_emit([4, reg, hbits], st)
        else:
            fv = f64(a1)
            pair = xa_cmod_add_quote(fv, nth(2, st))
            lbl = xa_obj_sym("xq_", head(pair), tail(pair))
            st1 = [nth(0, st), nth(1, st), tail(pair)]
            if al_truthy(box_int_p):
                return xa_be_x64_emit([16, reg, lbl], st1)
            else:
                __th_1 = st1
                __th_2 = xa_be_x64_emit([16, reg, lbl], __th_1)
                return xa_be_x64_emit([2, reg, reg, 3], __th_2)
    elif al_eq(tag, sym("imm-data")):
        entry = xa_sb_get_val(a1, data_map)
        if (entry is None):
            return xa_be_x64_emit([4, reg, 7], st)
        else:
            kind = nth(0, entry)
            payload = nth(1, entry)
            if (kind == "string"):
                return xa_be_x64_load_const_reg([sym("imm-str"), payload], reg, box_int_p, data_map, st)
            elif (kind == "bytes"):
                if stringp(payload):
                    return xa_be_x64_load_const_reg([sym("imm-str"), payload], reg, box_int_p, data_map, st)
                else:
                    lp = xa_be_x64_new_data_lbl("xbx_db_", st)
                    lbl = head(lp)
                    st1 = tail(lp)
                    bs = xa_be_x64_vec_to_list(payload)
                    n = xa_list_len(bs)
                    aligned = xa_be_x64_align_up((17 + n), 8)
                    hdr = (16 + (aligned * 256))
                    cm0 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_x64_emit_byte_list_data(bs, __th_5))(xa_cmod_emit_data([46, n], __th_4)))(xa_cmod_emit_data([46, hdr], __th_3)))(xa_cmod_emit_data([0, lbl], __th_2)))(xa_cmod_emit_data([50], __th_1)))(nth(2, st1))
                    cm1 = (xa_cmod_emit_data([46, 0], cm0) if ((n % 8) == 0) else cm0)
                    __th_1 = [nth(0, st1), nth(1, st1), cm1]
                    __th_2 = xa_be_x64_emit([15, reg, lbl], __th_1)
                    return xa_be_x64_emit([11, reg, 2], __th_2)
            elif (kind == "raw"):
                if numberp(payload):
                    return xa_be_x64_emit([4, reg, payload], st)
                elif stringp(payload):
                    lp = xa_be_x64_new_data_lbl("xbx_dr_", st)
                    lbl = head(lp)
                    st1 = tail(lp)
                    pad = al_wrap((xa_be_x64_align_up(al_len(payload), 8) - al_len(payload)))
                    cm1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_cmod_emit_data([49, (pad if (pad > 0) else 1)], __th_4))(xa_cmod_emit_data([48, payload], __th_3)))(xa_cmod_emit_data([0, lbl], __th_2)))(xa_cmod_emit_data([50], __th_1)))(nth(2, st1))
                    return xa_be_x64_emit([15, reg, lbl], [nth(0, st1), nth(1, st1), cm1])
                elif (pairp(payload) or vecp(payload)):
                    lp = xa_be_x64_new_data_lbl("xbx_dr_", st)
                    lbl = head(lp)
                    st1 = tail(lp)
                    bs = xa_be_x64_vec_to_list(payload)
                    cm1 = xa_be_x64_emit_byte_list_data(bs, xa_cmod_emit_data([0, lbl], xa_cmod_emit_data([50], nth(2, st1))))
                    return xa_be_x64_emit([15, reg, lbl], [nth(0, st1), nth(1, st1), cm1])
                else:
                    return xa_be_x64_emit([4, reg, 0], st)
            elif (kind == "symbol"):
                return xa_be_x64_load_const_reg([sym("imm-sym"), str(payload)], reg, box_int_p, data_map, st)
            elif (kind == "bigint"):
                dec = (payload if stringp(payload) else number_to_string(payload))
                pair = xa_cmod_intern_big(dec, nth(2, st))
                lbl = xa_obj_sym("xbig_", head(pair), tail(pair))
                st1 = [nth(0, st), nth(1, st), tail(pair)]
                return xa_be_x64_emit([16, reg, lbl], st1)
            elif (kind == "f64"):
                s = (f64_to_str(payload) if f64p(payload) else str(payload))
                return xa_be_x64_load_const_reg([sym("imm-f"), s], reg, box_int_p, data_map, st)
            elif ((kind == "u8-vec") or (kind == "i32-vec") or (kind == "i64-vec")):
                lp = xa_be_x64_new_data_lbl("xbx_dtv_", st)
                lbl = head(lp)
                st1 = tail(lp)
                xs = (None if (payload is None) else xa_be_x64_vec_to_list(payload))
                n = xa_list_len(xs)
                knum = (248 if (kind == "u8-vec") else (184 if (kind == "i32-vec") else 136))
                eb = (1 if (kind == "u8-vec") else (4 if (kind == "i32-vec") else 8))
                aligned = xa_be_x64_align_up((16 + (n * eb)), 8)
                hdr = (knum + (aligned * 256))
                cm1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_cmod_emit_data([46, n], __th_4))(xa_cmod_emit_data([46, hdr], __th_3)))(xa_cmod_emit_data([0, lbl], __th_2)))(xa_cmod_emit_data([50], __th_1)))(nth(2, st1))
                __th_1 = (xa_be_x64_emit_byte_list_data(xs, cm1) if (kind == "u8-vec") else (xa_be_x64_emit_i32_list_data(xs, cm1) if (kind == "i32-vec") else xa_be_x64_emit_i64_list_data(xs, cm1)))
                __th_2 = [nth(0, st1), nth(1, st1), __th_1]
                __th_3 = xa_be_x64_emit([15, reg, lbl], __th_2)
                return xa_be_x64_emit([11, reg, 5], __th_3)
            elif ((kind == "pair") or (kind == "vec") or (kind == "map")):
                qv = xa_be_x64_norm_qval(payload)
                pair = xa_cmod_add_quote(qv, nth(2, st))
                lbl = xa_obj_sym("xq_", head(pair), tail(pair))
                st1 = [nth(0, st), nth(1, st), tail(pair)]
                return xa_be_x64_emit([16, reg, lbl], st1)
            else:
                return xa_be_x64_emit([4, reg, 7], st)
    else:
        return xa_be_x64_emit([4, reg, 7], st)

# Look up an AIR vreg's allocated location and resolve it to a concrete x86-64 operand.
def xa_be_x64_vreg_loc(vname, loc_map, vmap, fr):
    vid = xa_sb_get_val(vname, vmap)
    if (vid is None):
        raise RuntimeError(("Unknown AIR vreg: " + vname))
    else:
        loc = xa_sb_get_val(vid, loc_map)
        if (loc is None):
            raise RuntimeError(("Unallocated AIR vreg: " + vname))
        elif stringp(loc):
            gid = xa_be_x64_gpr_id(loc)
            if (gid >= 0):
                return cons(sym("gpr"), gid)
            else:
                xid = xa_be_x64_xmm_id(loc)
                if (xid >= 0):
                    return cons(sym("xmm"), xid)
                else:
                    raise RuntimeError(("Unknown x64 register: " + loc))
        else:
            rep = xa_sb_get_val(vid, xa_be_x64_fr_vrep_m(fr))
            simd_p = ((not (rep is None)) and (rep == "simd"))
            return xa_be_x64_resolve_loc_typed(loc, simd_p, fr)

# Load either a vreg or a constant AIR operand into a target GPR.
def xa_be_x64_load_op_gpr(op, reg, loc_map, vmap, fr, box_int_p, data_map, st):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_be_x64_load_gpr(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), reg, st)
    else:
        return xa_be_x64_load_const_reg(op, reg, box_int_p, data_map, st)

# Load a vreg or constant AIR operand into an XMM register (routing immediates via r11 + movq).
def xa_be_x64_load_op_xmm(op, xreg, loc_map, vmap, fr, data_map, st):
    tag = xa_air_v_op_tag(op)
    if al_eq(tag, sym("var")):
        return xa_be_x64_load_xmm(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), xreg, fr, st)
    else:
        __th_1 = st
        __th_2 = xa_be_x64_load_const_reg(op, 11, None, data_map, __th_1)
        return xa_be_x64_emit([79, xreg, 11], __th_2)

# Extract a sign-extended imm32 value for direct mov qword [mem], imm32 stores, or nil if unencodable.
def xa_be_x64_const_i32_if_ok(op, box_int_p, data_map):
    tag = xa_air_v_op_tag(op)
    a1 = xa_air_v_op_arg1(op)
    if al_eq(tag, sym("imm-nil")):
        return 7
    elif al_eq(tag, sym("imm-i")):
        if al_truthy(box_int_p):
            if al_truthy(xa_be_x64_fixnum_fits(a1)):
                v = (a1 * 8)
                if al_truthy(xa_be_x64_i32_fits(v)):
                    return v
                else:
                    return None
            else:
                return None
        elif al_truthy(xa_be_x64_i32_fits(a1)):
            return a1
        else:
            return None
    elif al_eq(tag, sym("imm-data")):
        entry = xa_sb_get_val(a1, data_map)
        if ((not (entry is None)) and (nth(0, entry) == "raw") and numberp(nth(1, entry)) and al_truthy(xa_be_x64_i32_fits(nth(1, entry)))):
            return nth(1, entry)
        else:
            return None
    else:
        return None

# Materialize a constant AIR operand directly into a GPR or memory slot (using mov-mi64 when imm32 fits).
def xa_be_x64_store_const_xloc(dst_xloc, op, box_int_p, data_map, st):
    if al_eq(head(dst_xloc), sym("gpr")):
        return xa_be_x64_load_const_reg(op, tail(dst_xloc), box_int_p, data_map, st)
    else:
        imm32 = (xa_be_x64_const_i32_if_ok(op, box_int_p, data_map) if al_eq(head(dst_xloc), sym("mem")) else None)
        if (not (imm32 is None)):
            return xa_be_x64_emit([142, 5, tail(dst_xloc), imm32], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_const_reg(op, 11, box_int_p, data_map, __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)

# Move any AIR operand (vreg or constant) into any resolved destination (GPR, XMM, or memory).
def xa_be_x64_move_op_to_xloc(dst_xloc, op, loc_map, vmap, fr, box_int_p, data_map, st):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        sloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr)
        return xa_be_x64_mov_xloc(dst_xloc, sloc, fr, st)
    elif al_eq(head(dst_xloc), sym("xmm")):
        return xa_be_x64_load_op_xmm(op, tail(dst_xloc), loc_map, vmap, fr, data_map, st)
    else:
        return xa_be_x64_store_const_xloc(dst_xloc, op, box_int_p, data_map, st)

def xa_be_x64_mir_use_kind(opstr):
    n = al_len(opstr)
    if ((n < 4) or (not (al_at(opstr, 0) == 108))):
        return 0
    else:
        match al_at(opstr, 2):
            case 115:
                if ((opstr == "l.sdiv") or (opstr == "l.srem")):
                    return 1
                elif ((opstr == "l.shl") or (opstr == "l.shr") or (opstr == "l.sar")):
                    return 2
                elif (opstr == "l.sys"):
                    return 5
                else:
                    return 0
            case 117:
                if ((opstr == "l.udiv") or (opstr == "l.urem") or (opstr == "l.umulh")):
                    return 1
                else:
                    return 0
            case 109:
                if (opstr == "l.mulh"):
                    return 1
                elif (opstr == "l.memcpy"):
                    return 4
                else:
                    return 0
            case 99:
                if (opstr == "l.cas"):
                    return 3
                else:
                    return 0
            case _:
                return 0

# Pack per-instruction register-constraint configuration (op name, arg/ret regs, CAS index)
# for MIR use-list construction.
def xa_be_x64_mir_mk_use_cfg(opstr, raw_args, target, fixed_call_p, ret_p):
    ukind = (0 if al_truthy(fixed_call_p) else xa_be_x64_mir_use_kind(opstr))
    arg_regs = ((xa_air_ra_tgt_rets(target) if al_truthy(ret_p) else xa_air_ra_tgt_args(target)) if al_truthy(fixed_call_p) else None)
    n_targs = (0 if (arg_regs is None) else xa_list_len(arg_regs))
    tfp = (xa_air_ra_tgt_fp(target) if al_truthy(fixed_call_p) else None)
    cas_old_idx = (3 if ((ukind == 3) and pairp(raw_args) and al_eq(xa_air_v_op_tag(head(raw_args)), sym("imm-type"))) else 2)
    return [ukind, arg_regs, tfp, fixed_call_p, cas_old_idx, n_targs]

# Fast path when an instruction has NO fixed-register operand constraints (90%+ of MIR instructions)
def xa_be_x64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, acc):
    if (raw_args is None):
        return reverse(acc)
    else:
        a = head(raw_args)
        if (not al_eq(xa_air_v_op_tag(a), sym("var"))):
            return xa_be_x64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
        else:
            vid = xa_sb_get_val(xa_air_v_op_arg1(a), vmap)
            if (vid is None):
                return xa_be_x64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
            else:
                rep0 = xa_sb_get_val(vid, vrep_m)
                con = (sym("fp") if ((not (rep0 is None)) and ((rep0 == "f64") or (rep0 == "f32") or (rep0 == "simd"))) else sym("any"))
                return xa_be_x64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, cons(xa_air_ra_mk_use(vid, con), acc))

# Translate AIR operand uses into MIR RA use constraints (SysV call/ret regs, rax for div/mulh/cas,
# rcx for shifts, rdi/rsi/rdx for memcpy, Linux syscall regs), relaxing duplicate fixed uses of one vreg.
def xa_be_x64_mir_add_uses_raw(raw_args, raw_idx, vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc):
    if (raw_args is None):
        return reverse(acc)
    else:
        a = head(raw_args)
        if (not al_eq(xa_air_v_op_tag(a), sym("var"))):
            return xa_be_x64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
        else:
            vid = xa_sb_get_val(xa_air_v_op_arg1(a), vmap)
            if (vid is None):
                return xa_be_x64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
            else:
                rep0 = xa_sb_get_val(vid, vrep_m)
                fp_or_simd = ((not (rep0 is None)) and ((rep0 == "f64") or ((rep0 == "f32") or (rep0 == "simd"))))
                ukind = nth(0, ucfg)
                targs = nth(1, ucfg)
                tfp = nth(2, ucfg)
                fixed_call_p = nth(3, ucfg)
                cas_old_idx = nth(4, ucfg)
                n_targs = nth(5, ucfg)
                con_raw = ((([sym("fixed"), nth(fidx, tfp)] if (fidx < 8) else sym("fp")) if al_truthy(fp_or_simd) else ([sym("fixed"), nth(gidx, targs)] if (gidx < n_targs) else sym("any"))) if al_truthy(fixed_call_p) else ([sym("fixed"), "rax"] if ((ukind == 1) and (raw_idx == 0)) else ([sym("fixed"), "rcx"] if ((ukind == 2) and (raw_idx == 1)) else ([sym("fixed"), "rax"] if ((ukind == 3) and (raw_idx == cas_old_idx)) else ([sym("fixed"), "rdi"] if ((ukind == 4) and (raw_idx == 0)) else ([sym("fixed"), "rsi"] if ((ukind == 4) and (raw_idx == 1)) else ([sym("fixed"), "rdx"] if ((ukind == 4) and (raw_idx == 2)) else ([sym("fixed"), nth(raw_idx, ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"])] if ((ukind == 5) and (raw_idx < 7)) else (sym("fp") if al_truthy(fp_or_simd) else sym("any"))))))))))
                is_fixed = (pairp(con_raw) and al_eq(head(con_raw), sym("fixed")))
                dup_fixed = ((xa_sb_has_p(vid, fixed_seen) if (not (fixed_seen is None)) else None) if al_truthy(is_fixed) else None)
                con = ((sym("fp") if al_truthy(fp_or_simd) else sym("any")) if al_truthy(dup_fixed) else con_raw)
                fseen1 = (xa_sb_put(vid, True, ({} if (fixed_seen is None) else fixed_seen)) if (al_truthy(is_fixed) and (not al_truthy(dup_fixed))) else fixed_seen)
                gidx1 = (al_wrap((gidx + 1)) if (al_truthy(fixed_call_p) and (not al_truthy(fp_or_simd))) else gidx)
                fidx1 = (al_wrap((fidx + 1)) if (al_truthy(fixed_call_p) and al_truthy(fp_or_simd)) else fidx)
                return xa_be_x64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx1, fidx1, fseen1, cons(xa_air_ra_mk_use(vid, con), acc))

# Identify x86-64 two-address ALU/FP ops whose destination prefers tying to operand 0 in RA.
def xa_be_x64_mir_2addr_p(opstr):
    if ((al_len(opstr) < 4) or (not (al_at(opstr, 0) == 108))):
        return None
    else:
        match al_at(opstr, 2):
            case 97:
                return ((opstr == "l.add") or ((opstr == "l.and") or (opstr == "l.add.ovf")))
            case 115:
                return ((opstr == "l.sub") or ((opstr == "l.shl") or ((opstr == "l.shr") or ((opstr == "l.sar") or (opstr == "l.sub.ovf")))))
            case 111:
                return (opstr == "l.or")
            case 120:
                return (opstr == "l.xor")
            case 102:
                return ((opstr == "l.fadd") or ((opstr == "l.fsub") or ((opstr == "l.fmul") or (opstr == "l.fdiv"))))
            case _:
                return None

# Attach x86-64 RA definition constraints (fixed rax/rdx for div/rem/mulh/cas/cycles/sys,
# tied-0 for 2-address ops, ABI return registers for calls) to an instruction's defs.
def xa_be_x64_mir_def_fixed0(opstr):
    if ((al_len(opstr) < 4) or (not (al_at(opstr, 0) == 108))):
        return None
    else:
        match al_at(opstr, 2):
            case 115:
                if (opstr == "l.sdiv"):
                    return "rax"
                elif (opstr == "l.srem"):
                    return "rdx"
                elif (opstr == "l.sys"):
                    return "rax"
                else:
                    return None
            case 117:
                if (opstr == "l.udiv"):
                    return "rax"
                elif ((opstr == "l.urem") or (opstr == "l.umulh")):
                    return "rdx"
                else:
                    return None
            case 99:
                if ((opstr == "l.cas") or (opstr == "l.cycles")):
                    return "rax"
                else:
                    return None
            case 109:
                if (opstr == "l.mulh"):
                    return "rdx"
                else:
                    return None
            case _:
                return None

def xa_be_x64_mir_build_defs_loop(dvids, idx, vrep_m, fixed0, trets, n_trets, tfp, call_or_ret, tied0_ok, gidx, fidx, acc):
    if (dvids is None):
        return reverse(acc)
    else:
        vid = head(dvids)
        rep0 = xa_sb_get_val(vid, vrep_m)
        fp_or_simd = ((not (rep0 is None)) and ((rep0 == "f64") or ((rep0 == "f32") or (rep0 == "simd"))))
        con = ([sym("fixed"), fixed0] if ((idx == 0) and (not (fixed0 is None))) else ([sym("tied"), 0] if ((idx == 0) and al_truthy(tied0_ok)) else ((([sym("fixed"), nth(fidx, tfp)] if (fidx < 8) else sym("fp")) if al_truthy(fp_or_simd) else ([sym("fixed"), nth(gidx, trets)] if (gidx < n_trets) else sym("any"))) if al_truthy(call_or_ret) else (sym("fp") if al_truthy(fp_or_simd) else sym("any")))))
        gidx1 = (al_wrap((gidx + 1)) if (al_truthy(call_or_ret) and (not al_truthy(fp_or_simd))) else gidx)
        fidx1 = (al_wrap((fidx + 1)) if (al_truthy(call_or_ret) and al_truthy(fp_or_simd)) else fidx)
        return xa_be_x64_mir_build_defs_loop(tail(dvids), al_wrap((idx + 1)), vrep_m, fixed0, trets, n_trets, tfp, call_or_ret, tied0_ok, gidx1, fidx1, cons(xa_air_ra_mk_def(vid, con), acc))

def xa_be_x64_mir_build_defs(dvids, idx, vrep_m, opstr, target, call_p, ret_p, tied0_ok, gidx, fidx, acc):
    call_or_ret = (call_p if al_truthy(call_p) else ret_p)
    fixed0 = (None if al_truthy(call_or_ret) else xa_be_x64_mir_def_fixed0(opstr))
    trets = (xa_air_ra_tgt_rets(target) if al_truthy(call_or_ret) else None)
    n_trets = (xa_list_len(trets) if al_truthy(call_or_ret) else 0)
    tfp = (xa_air_ra_tgt_fp(target) if al_truthy(call_or_ret) else None)
    return xa_be_x64_mir_build_defs_loop(dvids, idx, vrep_m, fixed0, trets, n_trets, tfp, call_or_ret, tied0_ok, gidx, fidx, acc)

# Lower one AIR instruction to an RA MIR instruction with exact safepoint/call/arena/catch
# flags, hardware clobber sets, and fixed/tied operand constraints.
def xa_be_x64_mir_inst(ins, vmap, vrep_m, target, all_caller_clobs):
    opstr = str(xa_air_inst_op(ins))
    c0 = (al_at(opstr, 0) if (al_len(opstr) > 0) else 0)
    raw_args = xa_air_inst_args(ins)
    def_vids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None)
    if (c0 == 108):
        c2 = (al_at(opstr, 2) if (al_len(opstr) > 2) else 0)
        alloc_p = ((c2 == 97) and ((opstr == "l.alloc") or (opstr == "l.alloc.fill")))
        wb_p = ((c2 == 115) and (opstr == "l.store.wb"))
        memset_p = ((c2 == 109) and (opstr == "l.memset"))
        flags = (1 if al_truthy(alloc_p) else 0)
        clobbers = (all_caller_clobs if (al_truthy(alloc_p) or al_truthy(wb_p) or al_truthy(memset_p)) else ((["rax", "rcx", "r11", "rdi", "rsi", "rdx", "r10", "r8", "r9"] if (opstr == "l.sys") else (["rax", "rdx"] if ((opstr == "l.sdiv") or (opstr == "l.srem")) else None)) if (c2 == 115) else ((["rax", "rdx"] if ((opstr == "l.udiv") or (opstr == "l.urem") or (opstr == "l.umulh")) else None) if (c2 == 117) else ((["rax"] if (opstr == "l.cas") else (["rax", "rcx", "rdx"] if (opstr == "l.cpu.has") else (["rax", "rdx"] if (opstr == "l.cycles") else None))) if (c2 == 99) else ((["rdi", "rsi", "rdx", "rcx"] if (opstr == "l.memcpy") else (["rax", "rdx"] if (opstr == "l.mulh") else None)) if (c2 == 109) else None)))))
        ukind = xa_be_x64_mir_use_kind(opstr)
        uses = (xa_be_x64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None) if (ukind == 0) else (lambda cas_old_idx: xa_be_x64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, [ukind, None, None, None, cas_old_idx, 0], 0, 0, None, None))((3 if ((ukind == 3) and pairp(raw_args) and al_eq(xa_air_v_op_tag(head(raw_args)), sym("imm-type"))) else 2)))
        tied0_ok = (((pairp(uses) and pairp(def_vids)) if al_truthy(xa_air_ra_bridge_raw_arg0_var_p(raw_args)) else None) if al_truthy(xa_be_x64_mir_2addr_p(opstr)) else None)
        defs = (None if ((c2 == 99) and (opstr == "l.clo.self")) else (None if (def_vids is None) else (lambda fixed0: xa_be_x64_mir_build_defs_loop(def_vids, 0, vrep_m, fixed0, None, 0, None, None, tied0_ok, 0, 0, None))(xa_be_x64_mir_def_fixed0(opstr))))
        return xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)
    elif (c0 == 118):
        uses = xa_be_x64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None)
        defs = (None if (def_vids is None) else xa_be_x64_mir_build_defs_loop(def_vids, 0, vrep_m, None, None, 0, None, None, None, 0, 0, None))
        return xa_air_ra_mk_minst(opstr, uses, defs, None, 0)
    else:
        attrs = xa_air_inst_attrs(ins)
        call_p = (((opstr == "call") or ((opstr == "call.u") or ((opstr == "call.clo") or (opstr == "call.rt")))) if (c0 == 99) else (opstr == "h.mv.call"))
        clo_call_p = ((opstr == "call.clo") or (opstr == "h.mv.call"))
        rt_call_p = ((c0 == 99) and (opstr == "call.rt"))
        rt_callee = (xa_air_v_callee_name(raw_args) if (al_truthy(rt_call_p) and pairp(raw_args)) else None)
        rt_gc_p = (True if (rt_callee is None) else (not al_truthy(xa_be_x64_rt_nogc_p(rt_callee))))
        nogc_call_p = ((((attrs is None) or (xa_air_v_has_attr_p(attrs, "safepoint") is None)) if al_truthy((True if (not al_truthy(rt_gc_p)) else ((lambda ng_attr: ((not (ng_attr is None)) and ((not (tail(ng_attr) is None)) and ((tail(xa_air_v_attr_eff_mask(attrs, 0, None)) & 28) == 0))))(xa_air_v_get_attr(attrs, "nogc")) if pairp(attrs) else None))) else None) if al_truthy(rt_call_p) else None)
        arena_enter_p = ((c0 == 104) and (opstr == "h.arena.enter"))
        arena_exit_p = ((c0 == 104) and (opstr == "h.arena.exit"))
        catch_enter_p = ((c0 == 104) and (opstr == "h.catch.enter"))
        catch_exit_p = ((c0 == 104) and (opstr == "h.catch.exit"))
        clo_new_sp_p = ((c0 == 104) and ((opstr == "h.clo.new") and (xa_list_len(raw_args) > 1)))
        safepoint_p = al_or(((not al_truthy(nogc_call_p)) if al_truthy(call_p) else None), lambda: (arena_exit_p if al_truthy(arena_exit_p) else (catch_enter_p if al_truthy(catch_enter_p) else (clo_new_sp_p if al_truthy(clo_new_sp_p) else (xa_air_ra_bridge_is_h_gc_op_p(opstr) if (c0 == 104) else None)))))
        f0 = (1 if al_truthy(safepoint_p) else 0)
        f1 = ((f0 | 2) if al_truthy(call_p) else f0)
        f4 = ((f1 | 16) if al_truthy(arena_enter_p) else f1)
        f5 = ((f4 | 32) if al_truthy(arena_exit_p) else f4)
        f6 = ((f5 | 64) if al_truthy(catch_enter_p) else f5)
        flags = ((f6 | 128) if al_truthy(catch_exit_p) else f6)
        clobbers = (all_caller_clobs if (al_truthy(call_p) or al_truthy(arena_exit_p) or al_truthy(safepoint_p) or al_truthy(arena_enter_p)) else None)
        var_rt_p = ((xa_be_x64_rt_variadic_p(rt_callee) if (not (rt_callee is None)) else None) if al_truthy(rt_call_p) else None)
        fixed_call_p = (((not al_truthy(clo_call_p)) and (not al_truthy(var_rt_p))) if al_truthy(call_p) else None)
        uses = ((lambda ucfg: xa_be_x64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, ucfg, 0, 0, None, None))(xa_be_x64_mir_mk_use_cfg(opstr, raw_args, target, True, None)) if al_truthy(fixed_call_p) else xa_be_x64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None))
        defs = (None if (def_vids is None) else xa_be_x64_mir_build_defs(def_vids, 0, vrep_m, opstr, target, call_p, None, None, 0, 0, None))
        return xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)

# Collect vreg ids defined by l.clo.self in a block so they are captured from r10 at function entry.
def xa_be_x64_collect_clo_self_insts(insts, i, n, vmap, acc):
    if (i >= n):
        return acc
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(ins)
        if (al_eq(op, sym("l.clo.self")) or (op == "l.clo.self")):
            dvids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None)
            return xa_be_x64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, xa_rev_prepend(dvids, acc))
        else:
            return xa_be_x64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, acc)

# Scan all blocks for l.clo.self destinations so entry block parameters keep closure-self live.
def xa_be_x64_collect_clo_self_blks(blocks, i, n, vmap, acc):
    if (i >= n):
        return reverse(acc)
    else:
        blk = xa_air_v_blk_at(blocks, i)
        insts = xa_air_blk_insts(blk)
        acc1 = xa_be_x64_collect_clo_self_insts(insts, 0, xa_air_v_ninsts(insts), vmap, acc)
        return xa_be_x64_collect_clo_self_blks(blocks, al_wrap((i + 1)), n, vmap, acc1)

# Convert a block's AIR instructions into a list of RA MIR instructions.
def xa_be_x64_mir_insts_loop(insts, i, n, vmap, vrep_m, target, all_caller_clobs, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_be_x64_mir_insts_loop(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(xa_be_x64_mir_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target, all_caller_clobs), acc))

def xa_be_x64_mir_insts_rev(insts, i, n, vmap, vrep_m, target, all_caller_clobs, acc, fmask):
    if (i >= n):
        return cons(acc, fmask)
    else:
        mi = xa_be_x64_mir_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target, all_caller_clobs)
        return xa_be_x64_mir_insts_rev(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(mi, acc), (fmask | xa_air_ra_minst_flags(mi)))

# Lower every AIR block and terminator into RA MIR blocks, marking frame-retaining
# tailcalls (tailcall.clo, variadic tailcall.rt) as safepoint calls and wiring abnormal catch edges.
def xa_be_x64_mir_blocks_loop(blocks, i, n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, blk_acc, sp_p, catch_p):
    if (i >= n):
        return [xa_air_list_to_vec(reverse(blk_acc)), sp_p, catch_p]
    else:
        blk = xa_air_v_blk_at(blocks, i)
        bname = xa_air_blk_name(blk)
        battrs = xa_air_blk_attrs(blk)
        cold_p = (xa_air_v_has_attr_p(battrs, "cold") if pairp(battrs) else None)
        handler_p = (xa_air_v_has_attr_p(battrs, "handler") if pairp(battrs) else None)
        params0 = al_vec_ref(bpvids, i)
        params = (xa_append_fast(params0, clo_self_vids) if ((i == 0) and pairp(clo_self_vids)) else params0)
        insts = xa_air_blk_insts(blk)
        ni = xa_air_v_ninsts(insts)
        mi_res = xa_be_x64_mir_insts_rev(insts, 0, ni, vmap, vrep_m, target, all_caller_clobs, None, 0)
        minsts_rev = head(mi_res)
        body_fmask = tail(mi_res)
        tm = xa_air_blk_term(blk)
        tm_op = str(xa_air_term_op(tm))
        tm_args = xa_air_term_args(tm)
        tcall_p = xa_air_v_tailcall_op_p(tm_op)
        clo_tcall_p = (tm_op == "tailcall.clo")
        ret_p = (tm_op == "ret")
        cret_p = (tm_op == "h.catch-ret")
        user_trap_p = ((tm_op == "trap") and (pairp(tm_args) and (str(xa_air_v_op_arg1(head(tm_args))) == "user")))
        var_trt_p = ((xa_be_x64_rt_variadic_p(xa_air_v_callee_name(tm_args)) if pairp(tm_args) else None) if (tm_op == "tailcall.rt") else None)
        tm_fixed_call_p = (((not al_truthy(clo_tcall_p)) and (not al_truthy(var_trt_p))) if al_truthy((ret_p if al_truthy(ret_p) else tcall_p)) else None)
        tm_uses = ((lambda tm_ucfg: xa_be_x64_mir_add_uses_raw(tm_args, 0, vmap, vrep_m, tm_ucfg, 0, 0, None, None))(xa_be_x64_mir_mk_use_cfg(tm_op, tm_args, target, True, ret_p)) if al_truthy(tm_fixed_call_p) else xa_be_x64_mir_add_uses_nofixed(tm_args, vmap, vrep_m, None))
        retaining_call_p = (clo_tcall_p if al_truthy(clo_tcall_p) else var_trt_p)
        tm_flags = ((2 if al_truthy(retaining_call_p) else 0) | (1 if (al_truthy(retaining_call_p) or al_truthy(cret_p) or al_truthy(user_trap_p)) else 0))
        tm_minst = xa_air_ra_mk_minst(tm_op, tm_uses, None, None, tm_flags)
        minsts = reverse(cons(tm_minst, minsts_rev))
        all_fmask = (body_fmask | tm_flags)
        hcase_refs = xa_air_ra_bridge_hcase_refs_insts(insts, 0, ni, bmap, bpvids, vmap, None, None)
        trefs = xa_air_ra_bridge_blk_refs_loop(tm_args, bmap, bpvids, vmap, None, None)
        abn_succs = xa_sb_get_val(i, abn_edges_m)
        succs = xa_air_ra_iset_from_list(xa_append_fast(abn_succs, xa_append_fast(head(hcase_refs), head(trefs))))
        ecs = xa_append_fast(tail(hcase_refs), tail(trefs))
        blk_catch = (handler_p if al_truthy(handler_p) else (True if (not ((all_fmask & 192) == 0)) else cret_p))
        blk_sp = (blk_catch if al_truthy(blk_catch) else (not ((all_fmask & 1) == 0)))
        mblk = xa_air_ra_mk_mblk_h(i, bname, cold_p, handler_p, params, minsts, succs, ecs)
        return xa_be_x64_mir_blocks_loop(blocks, al_wrap((i + 1)), n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, cons(mblk, blk_acc), (sp_p if al_truthy(sp_p) else blk_sp), (catch_p if al_truthy(catch_p) else blk_catch))

# Build the x86-64 MIR function, vreg/block maps, representation map, and closure-self
# vreg list needed to drive register allocation.
def xa_be_x64_build_mir(air_fn, target):
    blocks = xa_air_fn_blocks(air_fn)
    nblks = xa_air_v_nblks(blocks)
    valtbl = xa_air_fn_valtbl(air_fn)
    vars = xa_air_v_ordered_vars(air_fn)
    vr = xa_air_ra_bridge_vregs_loop(vars, valtbl, 0, {}, {}, None)
    vmap = nth(0, vr)
    vrep_m = nth(1, vr)
    vregs = nth(2, vr)
    bmap = xa_air_ra_bridge_blk_map_loop(blocks, 0, nblks, {})
    bpvids = xa_air_ra_bridge_blk_param_vids_loop(blocks, 0, nblks, vmap, None)
    clo_self_vids = xa_be_x64_collect_clo_self_blks(blocks, 0, nblks, vmap, None)
    all_caller_clobs = xa_append_fast(xa_air_ra_tgt_scratch(target), xa_air_ra_tgt_fp(target))
    abn_edges_m = ({} if ((nblks == 0) or (not al_truthy(xa_air_ra_blocks_have_handler_p(blocks, 0, nblks)))) else xa_air_ra_bridge_catch_wl(xa_air_ra_q_push(0, cons(None, None)), xa_sb_put(0, True, {}), blocks, bmap, xa_sb_put(0, None, {}), {}))
    bres = xa_be_x64_mir_blocks_loop(blocks, 0, nblks, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, None, None, None)
    return [xa_air_ra_mk_mfn(xa_air_fn_name(air_fn), vregs, nth(0, bres), nth(1, bres), nth(2, bres), xa_air_fn_attrs(air_fn)), vmap, vrep_m, bmap, clo_self_vids]

# Emit prologue + entry parameter setup
# Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
def xa_be_x64_push_nil_slots(cnt, st):
    if (cnt <= 0):
        return st
    else:
        return xa_be_x64_push_nil_slots(al_wrap((cnt - 1)), xa_be_x64_emit([20, 7], st))

# Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them.
def xa_be_x64_push_roots(regs, st):
    if (regs is None):
        return st
    else:
        return xa_be_x64_push_roots(tail(regs), xa_be_x64_emit([18, xa_be_x64_gpr_id(head(regs))], st))

# Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames.
def xa_be_x64_save_raw_roots(pairs, st):
    if (pairs is None):
        return st
    else:
        p = head(pairs)
        rid = xa_be_x64_gpr_id(head(p))
        off = tail(p)
        return xa_be_x64_save_raw_roots(tail(pairs), xa_be_x64_emit([3, 5, off, rid], st))

# Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry.
def xa_be_x64_restore_roots_counted(regs, idx, st):
    if (regs is None):
        return st
    else:
        rid = xa_be_x64_gpr_id(head(regs))
        off = xa_be_x64_gc_slot_off(idx)
        return xa_be_x64_restore_roots_counted(tail(regs), al_wrap((idx + 1)), xa_be_x64_emit([2, rid, 5, off], st))

# Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues.
def xa_be_x64_restore_roots_raw(pairs, st):
    if (pairs is None):
        return st
    else:
        p = head(pairs)
        rid = xa_be_x64_gpr_id(head(p))
        off = tail(p)
        return xa_be_x64_restore_roots_raw(tail(pairs), xa_be_x64_emit([2, rid, 5, off], st))

# When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame.
def xa_be_x64_emit_prof_entry(fr, st):
    fid = xa_be_x64_fr_prof_fid(fr)
    if (fid is None):
        return st
    else:
        clbl = ("xpc_" + str(fid) + "_c")
        poff = xa_be_x64_fr_prof_off(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([16, 11, clbl], __th_1)
        __th_3 = xa_be_x64_emit([11, 11, 1], __th_2)
        __th_4 = xa_be_x64_emit([17, clbl, 11], __th_3)
        __th_5 = xa_be_x64_emit([18, 2], __th_4)
        __th_6 = xa_be_x64_emit([18, 0], __th_5)
        __th_7 = xa_be_x64_emit([68], __th_6)
        __th_8 = xa_be_x64_emit([34, 2, 32], __th_7)
        __th_9 = xa_be_x64_emit([25, 0, 2], __th_8)
        __th_10 = xa_be_x64_emit([3, 5, poff, 0], __th_9)
        __th_11 = xa_be_x64_emit([19, 0], __th_10)
        return xa_be_x64_emit([19, 2], __th_11)

# When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t.
def xa_be_x64_emit_prof_exit(fr, st):
    fid = xa_be_x64_fr_prof_fid(fr)
    if (fid is None):
        return st
    else:
        tlbl = ("xpc_" + str(fid) + "_t")
        poff = xa_be_x64_fr_prof_off(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([18, 2], __th_1)
        __th_3 = xa_be_x64_emit([18, 0], __th_2)
        __th_4 = xa_be_x64_emit([68], __th_3)
        __th_5 = xa_be_x64_emit([34, 2, 32], __th_4)
        __th_6 = xa_be_x64_emit([25, 0, 2], __th_5)
        __th_7 = xa_be_x64_emit([2, 11, 5, poff], __th_6)
        __th_8 = xa_be_x64_emit([24, 0, 11], __th_7)
        __th_9 = xa_be_x64_emit([16, 11, tlbl], __th_8)
        __th_10 = xa_be_x64_emit([23, 11, 0], __th_9)
        __th_11 = xa_be_x64_emit([17, tlbl, 11], __th_10)
        __th_12 = xa_be_x64_emit([19, 0], __th_11)
        return xa_be_x64_emit([19, 2], __th_12)

# Flatten string/symbol/list entry alias specifications into a list of assembly label names.
def xa_be_x64_collect_entry_names(xs, acc):
    if (xs is None):
        return acc
    else:
        x = head(xs)
        if stringp(x):
            return xa_be_x64_collect_entry_names(tail(xs), cons(x, acc))
        elif symbolp(x):
            return xa_be_x64_collect_entry_names(tail(xs), cons(symbol_to_string(x), acc))
        elif pairp(x):
            if al_truthy(xa_air_proper_list_p(x)):
                return xa_be_x64_collect_entry_names(xa_append_fast(x, tail(xs)), acc)
            else:
                return xa_be_x64_collect_entry_names(tail(xs), acc)
        else:
            return xa_be_x64_collect_entry_names(tail(xs), acc)

# Extract additional public entry labels declared via (entry ...) function attributes.
def xa_be_x64_fn_entry_aliases(attrs, acc):
    if (attrs is None):
        return reverse(acc)
    else:
        it = head(attrs)
        if (pairp(it) and (str(head(it)) == "entry") and pairp(tail(it))):
            return xa_be_x64_fn_entry_aliases(tail(attrs), xa_be_x64_collect_entry_names(tail(it), acc))
        else:
            return xa_be_x64_fn_entry_aliases(tail(attrs), acc)

# Emit label definitions for all extra function entry aliases at the function's start address.
def xa_be_x64_emit_entry_aliases(aliases, st):
    if (aliases is None):
        return st
    else:
        return xa_be_x64_emit_entry_aliases(tail(aliases), xa_be_x64_emit([0, head(aliases)], st))

# Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard),
# counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
def xa_be_x64_emit_prologue_opts(fn_lbl, aliases, noguard_p, fr, st):
    counted_p = xa_be_x64_fr_counted_p(fr)
    frameless_p = xa_be_x64_fr_frameless_p(fr)
    n_tot = xa_be_x64_fr_n_tot(fr)
    saved_roots = xa_be_x64_fr_saved_roots(fr)
    k_roots = xa_list_len(saved_roots)
    raw_sub = xa_be_x64_fr_raw_sub(fr)
    st0 = xa_be_x64_emit_entry_aliases(aliases, xa_be_x64_emit([0, fn_lbl], st))
    st1 = (st0 if al_truthy(noguard_p) else (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([5, "be", "rt_sb_stack_err"], __th_3))(xa_be_x64_emit([22, 4, 11], __th_2)))(xa_be_x64_emit([70, 11, 504], __th_1)))(st0))
    if al_truthy(frameless_p):
        return st1
    elif al_truthy(counted_p):
        st2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([20, n_tot], __th_3))(xa_be_x64_emit([1, 5, 4], __th_2)))(xa_be_x64_emit([18, 5], __th_1)))(st1)
        st3 = xa_be_x64_push_roots(saved_roots, st2)
        st4 = xa_be_x64_push_nil_slots(al_wrap((n_tot - k_roots)), st3)
        st5 = (xa_be_x64_emit([12, 4, raw_sub], st4) if (raw_sub > 0) else st4)
        return xa_be_x64_emit_prof_entry(fr, st5)
    else:
        st2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([20, 0], __th_3))(xa_be_x64_emit([1, 5, 4], __th_2)))(xa_be_x64_emit([18, 5], __th_1)))(st1)
        __th_1 = (xa_be_x64_emit([12, 4, raw_sub], st2) if (raw_sub > 0) else st2)
        __th_2 = xa_be_x64_save_raw_roots(xa_be_x64_fr_saved_raw_offs(fr), __th_1)
        return xa_be_x64_emit_prof_entry(fr, __th_2)

# Emit the standard guarded prologue with no extra entry aliases.
def xa_be_x64_emit_prologue(fn_lbl, fr, st):
    return xa_be_x64_emit_prologue_opts(fn_lbl, None, None, fr, st)

# Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves).
def xa_be_x64_emit_epilogue(fr, st):
    if al_truthy(xa_be_x64_fr_frameless_p(fr)):
        return st
    elif al_truthy(xa_be_x64_fr_counted_p(fr)):
        __th_1 = st
        __th_2 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(fr), 0, __th_1)
        __th_3 = xa_be_x64_emit([1, 4, 5], __th_2)
        return xa_be_x64_emit([19, 5], __th_3)
    else:
        __th_1 = st
        __th_2 = xa_be_x64_restore_roots_raw(xa_be_x64_fr_saved_raw_offs(fr), __th_1)
        __th_3 = xa_be_x64_emit([1, 4, 5], __th_2)
        return xa_be_x64_emit([19, 5], __th_3)

# Build a fast lookup set of vreg ids whose RA live interval has a valid start position.
def xa_be_x64_live_vids_map(ivs, m):
    if (ivs is None):
        return m
    else:
        iv = head(ivs)
        s = xa_air_ra_iv_start(iv)
        return xa_be_x64_live_vids_map(tail(ivs), (xa_sb_put(xa_air_ra_iv_vid(iv), True, m) if (s >= 0) else m))

# Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer.
def xa_be_x64_extra_arg_slot_ok_p(eidx, rk):
    nq = (2 if al_eq(rk, sym("simd")) else 1)
    return (al_wrap((eidx + nq)) <= 1024)

# Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM) and gs:[512..]
# overflow loads, skipping dead parameters.
def xa_be_x64_entry_param_split(params, gidx, fidx, eidx, loc_map, vmap, live_m, target, reg_pairs, extras):
    if (params is None):
        if (eidx > 1024):
            raise RuntimeError(("x64 entry extra-args overflow: max 1024 qwords, got " + str(eidx)))
        else:
            return [reverse(reg_pairs), reverse(extras)]
    else:
        p = head(params)
        pname = xa_air_v_param_name(p)
        pty = xa_air_v_param_type(p)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(pty))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        simd_p = al_eq(rk, sym("simd"))
        vid0 = xa_sb_get_val(pname, vmap)
        vid = (-1 if (vid0 is None) else vid0)
        live_p = (xa_sb_has_p(vid, live_m) if (vid >= 0) else None)
        loc_raw = (None if (not al_truthy(live_p)) else xa_sb_get_val(vid, loc_map))
        loc = ([sym("simd-slot"), nth(1, loc_raw)] if ((not (loc_raw is None)) and al_truthy(simd_p) and al_truthy(xa_air_ra_raw_slot_p(loc_raw))) else loc_raw)
        targs = xa_air_ra_tgt_args(target)
        tfp = xa_air_ra_tgt_fp(target)
        if al_truthy(fp_or_simd):
            if (fidx < 8):
                return xa_be_x64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), eidx, loc_map, vmap, live_m, target, (reg_pairs if (loc is None) else cons(cons(loc, nth(fidx, tfp)), reg_pairs)), extras)
            else:
                next_eidx = al_wrap((eidx + (2 if al_truthy(simd_p) else 1)))
                if (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))):
                    raise RuntimeError(("x64 entry extra-args overflow at slot " + str(eidx)))
                else:
                    return xa_be_x64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), next_eidx, loc_map, vmap, live_m, target, reg_pairs, (extras if (loc is None) else cons([eidx, rk, loc], extras)))
        elif (gidx < 6):
            return xa_be_x64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, eidx, loc_map, vmap, live_m, target, (reg_pairs if (loc is None) else cons(cons(loc, nth(gidx, targs)), reg_pairs)), extras)
        else:
            if (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, sym("gpr")))):
                raise RuntimeError(("x64 entry extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_x64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), loc_map, vmap, live_m, target, reg_pairs, (extras if (loc is None) else cons([eidx, rk, loc], extras)))

# Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc.
def xa_be_x64_load_extra_params(extras, fr, st):
    if (extras is None):
        return st
    else:
        __th_1 = st
        __th_2 = xa_be_x64_load_extra_params_loop(extras, fr, __th_1)
        return xa_be_x64_emit([150, 200, 0], __th_2)

# Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations.
def xa_be_x64_load_extra_params_loop(extras, fr, st):
    if (extras is None):
        return st
    else:
        it = head(extras)
        eidx = nth(0, it)
        rk = nth(1, it)
        _chk = (None if al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk)) else raise_err(("x64 callee extra-args overflow at slot " + str(eidx))))
        xloc = xa_be_x64_resolve_loc_typed(nth(2, it), al_eq(rk, sym("simd")), fr)
        off = al_wrap((512 + al_wrap((8 * eidx))))
        st1 = (((lambda __th_1: (lambda __th_2: xa_be_x64_emit([97, tail(xloc), 11, off], __th_2))(xa_be_x64_emit([70, 11, 0], __th_1)))(st) if al_eq(head(xloc), sym("xmm")) else (lambda tx, tmp0: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_x64_emit([97, tx, 5, tmp0], __th_5))(xa_be_x64_store_xmm(xloc, tx, fr, __th_4)))(xa_be_x64_emit([97, tx, 11, off], __th_3)))(xa_be_x64_emit([70, 11, 0], __th_2)))(xa_be_x64_emit([98, 5, tmp0, tx], __th_1)))(st))(xa_be_x64_pick_xmm_temp(None), xa_be_x64_fr_tmp0(fr))) if al_eq(rk, sym("simd")) else (((lambda __th_1: (lambda __th_2: xa_be_x64_emit([79, tail(xloc), 11], __th_2))(xa_be_x64_emit([70, 11, off], __th_1)))(st) if al_eq(head(xloc), sym("xmm")) else (lambda __th_1: (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([70, 11, off], __th_1)))(st)) if al_eq(rk, sym("fp")) else (xa_be_x64_emit([70, tail(xloc), off], st) if al_eq(head(xloc), sym("gpr")) else (lambda __th_1: (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([70, 11, off], __th_1)))(st))))
        return xa_be_x64_load_extra_params_loop(tail(extras), fr, st1)

# Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs.
def xa_be_x64_clo_self_pairs(vids, loc_map, live_m, acc):
    if (vids is None):
        return reverse(acc)
    else:
        vid = head(vids)
        live_p = xa_sb_has_p(vid, live_m)
        loc = (xa_sb_get_val(vid, loc_map) if al_truthy(live_p) else None)
        return xa_be_x64_clo_self_pairs(tail(vids), loc_map, live_m, (acc if (loc is None) else cons(cons(loc, "r10"), acc)))

# Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads.
def xa_be_x64_emit_entry_params(air_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st):
    params = xa_air_fn_params(air_fn)
    live_m = xa_be_x64_fr_live_m(fr)
    sp = xa_be_x64_entry_param_split(params, 0, 0, 0, loc_map, vmap, live_m, target, None, None)
    clo_pairs = xa_be_x64_clo_self_pairs(clo_self_vids, loc_map, live_m, None)
    reg_pairs = xa_append_fast(nth(0, sp), clo_pairs)
    extras = nth(1, sp)
    movs = (None if (reg_pairs is None) else xa_air_ra_resolve_parcopy(reg_pairs, "r11"))
    if (pairp(movs) and al_eq(head(movs), sym("err"))):
        raise RuntimeError(("Entry parcopy error: " + nth(1, movs)))
    else:
        st1 = xa_be_x64_emit_parcopy_movs(movs, fr, st)
        return xa_be_x64_load_extra_params(extras, fr, st1)

# Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply.
def xa_be_x64_mul_lea_sc(imm):
    if (imm == 3):
        return 1
    elif (imm == 5):
        return 2
    elif (imm == 9):
        return 3
    else:
        return 0

def xa_be_x64_pow2_shift_loop(n, sh):
    if (n == 1):
        return sh
    elif ((n & 1) == 1):
        return -1
    else:
        return xa_be_x64_pow2_shift_loop((n >> 1), al_wrap((sh + 1)))

def xa_be_x64_pow2_shift(imm):
    if ((imm >= 2) and ((imm & al_wrap((imm - 1))) == 0)):
        return xa_be_x64_pow2_shift_loop(imm, 0)
    else:
        return -1

def xa_be_x64_w64_p(dty):
    return ((dty == "i64") or ((dty == "val") or (dty == "ptr")))

# Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm)
def xa_be_x64_emit_alu_gpr(rr_op, ri_op, dst_xloc, op_a0, op_b0, dty, loc_map, vmap, fr, data_map, st):
    comm_p = ((rr_op == 23) or ((rr_op == 37) or ((rr_op == 26) or ((rr_op == 25) or (rr_op == 27)))))
    swap_ab = ((al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) and (not al_eq(xa_air_v_op_tag(op_b0), sym("imm-i")))) if al_truthy(comm_p) else None)
    op_a = (op_b0 if al_truthy(swap_ab) else op_a0)
    op_b = (op_a0 if al_truthy(swap_ab) else op_b0)
    a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    b_imm_ok = ((xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b)) if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) else None) if (not (ri_op is None)) else None)
    if al_truthy(b_imm_ok):
        r_d = (dg if (dg >= 0) else 11)
        imm = xa_air_v_op_arg1(op_b)
        w64_p = xa_be_x64_w64_p(dty)
        mul_sc = (xa_be_x64_mul_lea_sc(imm) if ((ri_op == 77) and (ag >= 0) and (not ((ag & 7) == 4))) else 0)
        mul_sh = (xa_be_x64_pow2_shift(imm) if (ri_op == 77) else -1)
        st1 = (xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st) if (al_truthy(w64_p) and (imm == 0) and ((ri_op == 11) or (ri_op == 12) or (ri_op == 32) or (ri_op == 33))) else (xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st) if (al_truthy(w64_p) and (((ri_op == 31) and (imm == -1)) or ((ri_op == 77) and (imm == 1)))) else (xa_be_x64_emit([4, r_d, 0], st) if ((imm == 0) and ((ri_op == 77) or (ri_op == 31))) else (xa_be_x64_emit([148, r_d, ag, ag, 0, 0], st) if ((ri_op == 77) and (imm == 2) and (ag >= 0) and (not (r_d == ag)) and (not ((ag & 7) == 4))) else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([34, r_d, mul_sh], __th_2))(xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1)))(st) if ((ri_op == 77) and (mul_sh > 0) and (mul_sh < 64)) else (xa_be_x64_emit([148, r_d, ag, ag, mul_sc, 0], st) if (mul_sc > 0) else (xa_be_x64_emit([14, r_d, ag, imm], st) if ((ri_op == 11) and (ag >= 0) and (not (r_d == ag))) else (xa_be_x64_emit([14, r_d, ag, (0 - imm)], st) if ((ri_op == 12) and (ag >= 0) and (not (r_d == ag)) and al_truthy(xa_be_x64_i32_fits((0 - imm)))) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit(([77, r_d, r_d, imm] if (ri_op == 77) else [ri_op, r_d, imm]), __th_2))(xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1)))(st)))))))))
        __th_1 = st1
        __th_2 = xa_be_x64_wrap_reg_width(r_d, dty, True, __th_1)
        return xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
    elif (dg >= 0):
        add_swap = ((bg & 7) == 4)
        add_base = (bg if al_truthy(add_swap) else ag)
        add_idx = (ag if al_truthy(add_swap) else bg)
        can_lea3 = ((rr_op == 23) and ((ag >= 0) and ((bg >= 0) and ((not (dg == ag)) and (not ((add_idx & 7) == 4))))))
        if al_truthy(can_lea3):
            __th_1 = st
            __th_2 = xa_be_x64_emit([148, dg, add_base, add_idx, 0, 0], __th_1)
            return xa_be_x64_wrap_reg_width(dg, dty, True, __th_2)
        elif ((bg == dg) and (not (a_xloc == b_xloc))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([1, 11, bg], __th_1)
            __th_3 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_x64_emit([rr_op, dg, 11], __th_3)
            return xa_be_x64_wrap_reg_width(dg, dty, True, __th_4)
        else:
            st1 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, st)
            if (bg >= 0):
                __th_1 = st1
                __th_2 = xa_be_x64_emit([rr_op, dg, bg], __th_1)
                return xa_be_x64_wrap_reg_width(dg, dty, True, __th_2)
            else:
                __th_1 = st1
                __th_2 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1)
                __th_3 = xa_be_x64_emit([rr_op, dg, 11], __th_2)
                return xa_be_x64_wrap_reg_width(dg, dty, True, __th_3)
    elif (bg >= 0):
        add_swap = ((bg & 7) == 4)
        add_base = (bg if al_truthy(add_swap) else ag)
        add_idx = (ag if al_truthy(add_swap) else bg)
        can_lea3 = ((rr_op == 23) and ((ag >= 0) and (not ((add_idx & 7) == 4))))
        st1 = (xa_be_x64_emit([148, 11, add_base, add_idx, 0, 0], st) if al_truthy(can_lea3) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([rr_op, 11, bg], __th_2))(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st))
        __th_1 = st1
        __th_2 = xa_be_x64_wrap_reg_width(11, dty, True, __th_1)
        return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    else:
        t0 = xa_be_x64_pick_gpr_temp(([ag] if (ag >= 0) else None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp0, t0], __th_1)
        __th_3 = xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2)
        __th_4 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_3)
        __th_5 = xa_be_x64_emit([rr_op, t0, 11], __th_4)
        __th_6 = xa_be_x64_wrap_reg_width(t0, dty, True, __th_5)
        __th_7 = xa_be_x64_store_gpr(dst_xloc, t0, __th_6)
        return xa_be_x64_emit([2, t0, 5, tmp0], __th_7)

# Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst
def xa_be_x64_emit_alu_ovf_core(rr_op, cc, d_res, d_flag, mat_flag_p, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(d_res)
    fg = (xa_be_x64_op_gpr_id(d_flag) if al_truthy(mat_flag_p) else 0)
    a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    need_t0 = (True if (dg < 0) else ((fg < 0) if al_truthy(mat_flag_p) else None))
    forb = (lambda f1: (lambda f2: (lambda f3: (cons(bg, f3) if (bg >= 0) else f3))((cons(ag, f2) if (ag >= 0) else f2)))((cons(fg, f1) if (al_truthy(mat_flag_p) and (fg >= 0)) else f1)))(([dg] if (dg >= 0) else None))
    t0 = (xa_be_x64_pick_gpr_temp(forb) if al_truthy(need_t0) else -1)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    r_res = (dg if (dg >= 0) else t0)
    r_flg = (fg if (al_truthy(mat_flag_p) and (fg >= 0)) else t0)
    st0 = (xa_be_x64_emit([3, 5, tmp0, t0], st) if al_truthy(need_t0) else st)
    st1 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([rr_op, r_res, 11], __th_3))(xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit([1, 11, bg], __th_1)))(st0) if ((bg == r_res) and (not (a_xloc == b_xloc))) else (lambda s1: (xa_be_x64_emit([rr_op, r_res, bg], s1) if (bg >= 0) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([rr_op, r_res, 11], __th_2))(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1)))(s1)))(xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, st0)))
    st2 = (xa_be_x64_store_gpr(d_res, r_res, st1) if (dg < 0) else st1)
    st4 = (st2 if (not al_truthy(mat_flag_p)) else (lambda st3: (xa_be_x64_store_gpr(d_flag, r_flg, st3) if (fg < 0) else st3))((lambda __th_1: (lambda __th_2: xa_be_x64_emit([141, r_flg], __th_2))(xa_be_x64_emit([140, cc, r_flg], __th_1)))(st2)))
    if al_truthy(need_t0):
        return xa_be_x64_emit([2, t0, 5, tmp0], st4)
    else:
        return st4

# Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag.
def xa_be_x64_emit_alu_ovf(rr_op, cc, d_res, d_flag, op_a, op_b, loc_map, vmap, fr, data_map, st):
    return xa_be_x64_emit_alu_ovf_core(rr_op, cc, d_res, d_flag, True, op_a, op_b, loc_map, vmap, fr, data_map, st)

# Map zero-comparison condition codes (e/ne/l/ge) to flag predicates valid after `test r, r`.
def xa_be_x64_test0_cc(cc):
    if ((cc == "e") or (cc == "ne")):
        return cc
    elif (cc == "l"):
        return "s"
    elif (cc == "ge"):
        return "ns"
    else:
        return None

def xa_be_x64_swap_cc(cc):
    if (cc == "e"):
        return "e"
    elif (cc == "ne"):
        return "ne"
    elif (cc == "l"):
        return "g"
    elif (cc == "g"):
        return "l"
    elif (cc == "le"):
        return "ge"
    elif (cc == "ge"):
        return "le"
    elif (cc == "b"):
        return "a"
    elif (cc == "a"):
        return "b"
    elif (cc == "be"):
        return "ae"
    elif (cc == "ae"):
        return "be"
    else:
        return None

# Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1)
def xa_be_x64_emit_cmp_flags_cc(cc0, forbid, op_a0, op_b0, loc_map, vmap, fr, data_map, st):
    swap_cc = (xa_be_x64_swap_cc(cc0) if ((not (cc0 is None)) and al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) and al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_a0))) and al_eq(xa_air_v_op_tag(op_b0), sym("var"))) else None)
    cc = (cc0 if (swap_cc is None) else swap_cc)
    op_a = (op_a0 if (swap_cc is None) else op_b0)
    op_b = (op_b0 if (swap_cc is None) else op_a0)
    a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    b_imm_ok = (xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b)) if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) else None)
    t0cc = (xa_be_x64_test0_cc(cc) if (al_truthy(b_imm_ok) and (xa_air_v_op_arg1(op_b) == 0)) else None)
    if ((ag >= 0) and (not (t0cc is None))):
        return cons(t0cc, xa_be_x64_emit([28, ag, ag], st))
    elif ((ag >= 0) and al_truthy(b_imm_ok)):
        return cons(cc, xa_be_x64_emit([10, ag, xa_air_v_op_arg1(op_b)], st))
    elif ((ag >= 0) and (bg >= 0)):
        return cons(cc, xa_be_x64_emit([22, ag, bg], st))
    elif (ag >= 0):
        return cons(cc, (lambda __th_1: (lambda __th_2: xa_be_x64_emit([22, ag, 11], __th_2))(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st))
    elif (not (t0cc is None)):
        return cons(t0cc, (lambda __th_1: (lambda __th_2: xa_be_x64_emit([28, 11, 11], __th_2))(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st))
    elif al_truthy(b_imm_ok):
        return cons(cc, (lambda __th_1: (lambda __th_2: xa_be_x64_emit([10, 11, xa_air_v_op_arg1(op_b)], __th_2))(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st))
    elif (bg >= 0):
        return cons(cc, (lambda __th_1: (lambda __th_2: xa_be_x64_emit([22, 11, bg], __th_2))(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st))
    else:
        t0 = xa_be_x64_pick_gpr_temp(forbid)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        return cons(cc, (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_x64_emit([2, t0, 5, tmp0], __th_5))(xa_be_x64_emit([22, t0, 11], __th_4)))(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_3)))(xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp0, t0], __th_1)))(st))

# Emit an integer comparison into RFLAGS discarding any `test r, r` condition-code remapping.
def xa_be_x64_emit_cmp_flags(forbid, op_a, op_b, loc_map, vmap, fr, data_map, st):
    return tail(xa_be_x64_emit_cmp_flags_cc(None, forbid, op_a, op_b, loc_map, vmap, fr, data_map, st))

# Emit integer comparison -> 0/1 in d-xloc
def xa_be_x64_emit_cmp_b1(cc, d_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(d_xloc)
    cres = xa_be_x64_emit_cmp_flags_cc(cc, ([dg] if (dg >= 0) else None), op_a, op_b, loc_map, vmap, fr, data_map, st)
    eff_cc = head(cres)
    st1 = tail(cres)
    if (dg >= 0):
        __th_1 = st1
        __th_2 = xa_be_x64_emit([140, eff_cc, dg], __th_1)
        return xa_be_x64_emit([141, dg], __th_2)
    else:
        __th_1 = st1
        __th_2 = xa_be_x64_emit([140, eff_cc, 11], __th_1)
        __th_3 = xa_be_x64_emit([141, 11], __th_2)
        return xa_be_x64_store_gpr(d_xloc, 11, __th_3)

# Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67)
def xa_be_x64_emit_shift(ri_op, rcl_op, skind, dty, dst_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    is_shr = (skind == "shr")
    is_sar = (skind == "sar")
    if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")):
        cnt = (xa_air_v_op_arg1(op_b) % 64)
        r_d = (dg if (dg >= 0) else 11)
        w64_p = xa_be_x64_w64_p(dty)
        ag = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_a), sym("var")) else -1)
        if (al_truthy(w64_p) and (cnt == 0)):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        elif (al_truthy(w64_p) and (ri_op == 34) and (cnt == 1) and (ag >= 0) and (not (r_d == ag)) and (not ((ag & 7) == 4))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([148, r_d, ag, ag, 0, 0], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        else:
            s0 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st)
            s1 = (xa_be_x64_wrap_reg_width(r_d, dty, None, s0) if al_truthy(is_shr) else (xa_be_x64_wrap_reg_width(r_d, dty, True, s0) if al_truthy(is_sar) else s0))
            __th_1 = s1
            __th_2 = xa_be_x64_emit([ri_op, r_d, cnt], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(r_d, dty, True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
    else:
        a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
        a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
        b_xloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
        ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
        bg = xa_be_x64_op_gpr_id(b_xloc)
        need_save_rcx = (not ((bg == 1) or (dg == 1)))
        if ((dg >= 0) and (not (dg == 1))):
            tmp0 = xa_be_x64_fr_tmp0(fr)
            st0 = (xa_be_x64_emit([3, 5, tmp0, 1], st) if al_truthy(need_save_rcx) else st)
            st1 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([1, 1, 11], __th_3))(xa_be_x64_emit([1, dg, 1], __th_2)))(xa_be_x64_emit([1, 11, dg], __th_1)))(st0) if ((ag == 1) and (bg == dg)) else ((lambda __th_1: (lambda __th_2: xa_be_x64_load_gpr(b_xloc, 1, __th_2))(xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_1)))(st0) if (ag == 1) else (lambda __th_1: (lambda __th_2: xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_2))(xa_be_x64_load_gpr(b_xloc, 1, __th_1)))(st0)))
            st1b = (xa_be_x64_wrap_reg_width(dg, dty, None, st1) if al_truthy(is_shr) else (xa_be_x64_wrap_reg_width(dg, dty, True, st1) if al_truthy(is_sar) else st1))
            st2 = (lambda __th_1: (lambda __th_2: xa_be_x64_wrap_reg_width(dg, dty, True, __th_2))(xa_be_x64_emit([rcl_op, dg], __th_1)))(st1b)
            if al_truthy(need_save_rcx):
                return xa_be_x64_emit([2, 1, 5, tmp0], st2)
            else:
                return st2
        else:
            tmp0 = xa_be_x64_fr_tmp0(fr)
            st0 = (xa_be_x64_emit([3, 5, tmp0, 1], st) if al_truthy(need_save_rcx) else st)
            st1 = ((lambda __th_1: (lambda __th_2: xa_be_x64_load_gpr(b_xloc, 1, __th_2))(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st0) if (ag == 1) else (lambda __th_1: (lambda __th_2: xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_2))(xa_be_x64_load_gpr(b_xloc, 1, __th_1)))(st0))
            st1b = (xa_be_x64_wrap_reg_width(11, dty, None, st1) if al_truthy(is_shr) else (xa_be_x64_wrap_reg_width(11, dty, True, st1) if al_truthy(is_sar) else st1))
            st2 = (lambda __th_1: (lambda __th_2: xa_be_x64_wrap_reg_width(11, dty, True, __th_2))(xa_be_x64_emit([rcl_op, 11], __th_1)))(st1b)
            st3 = (xa_be_x64_emit([2, 1, 5, tmp0], st2) if al_truthy(need_save_rcx) else st2)
            return xa_be_x64_store_gpr(dst_xloc, 11, st3)

# Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
# Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
def xa_be_x64_wrap_reg_width(reg, wty, signed_p, st):
    if (wty == "i8"):
        if al_truthy(signed_p):
            return xa_be_x64_emit([145, 8, reg, reg], st)
        else:
            return xa_be_x64_emit([31, reg, 255], st)
    elif (wty == "i16"):
        if al_truthy(signed_p):
            return xa_be_x64_emit([145, 16, reg, reg], st)
        else:
            return xa_be_x64_emit([31, reg, 65535], st)
    elif (wty == "i32"):
        if al_truthy(signed_p):
            return xa_be_x64_emit([145, 32, reg, reg], st)
        else:
            return xa_be_x64_emit([56, reg, reg], st)
    else:
        return st

# Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
# and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
def xa_be_x64_emit_divrem(opstr, d0_ty, dst_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    signed_p = ((opstr == "l.sdiv") or (opstr == "l.srem"))
    rem_p = ((opstr == "l.srem") or (opstr == "l.urem"))
    wty = str(d0_ty)
    lz_r = xa_be_x64_new_lbl(".Ldivz_", st)
    ldivz = head(lz_r)
    st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: xa_be_x64_emit_trap_call_cold("rt_div_zero", fr, __th_8))(xa_be_x64_emit_cold([0, ldivz], __th_7)))(xa_be_x64_emit([5, "e", ldivz], __th_6)))(xa_be_x64_emit([28, 11, 11], __th_5)))(xa_be_x64_wrap_reg_width(0, wty, signed_p, __th_4)))(xa_be_x64_wrap_reg_width(11, wty, signed_p, __th_3)))(xa_be_x64_load_op_gpr(op_a, 0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1)))(tail(lz_r))
    if al_truthy(signed_p):
        l1 = xa_be_x64_new_lbl(".Ldivok_", st1)
        lok = head(l1)
        l2 = xa_be_x64_new_lbl(".Ldivdn_", tail(l1))
        ldn = head(l2)
        res_r = (2 if al_truthy(rem_p) else 0)
        st2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: (lambda __th_12: xa_be_x64_wrap_reg_width(res_r, wty, signed_p, __th_12))(xa_be_x64_emit([0, ldn], __th_11)))(xa_be_x64_emit([66, 11], __th_10)))(xa_be_x64_emit([52], __th_9)))(xa_be_x64_emit([0, lok], __th_8)))(xa_be_x64_emit([7, ldn], __th_7)))(xa_be_x64_emit([4, res_r, (0 if al_truthy(rem_p) else -9223372036854775808)], __th_6)))(xa_be_x64_emit([5, "ne", lok], __th_5)))(xa_be_x64_emit([22, 0, 2], __th_4)))(xa_be_x64_emit([4, 2, -9223372036854775808], __th_3)))(xa_be_x64_emit([5, "ne", lok], __th_2)))(xa_be_x64_emit([10, 11, -1], __th_1)))(tail(l2))
        return xa_be_x64_store_gpr(dst_xloc, res_r, st2)
    else:
        res_r = (2 if al_truthy(rem_p) else 0)
        st2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_wrap_reg_width(res_r, wty, True, __th_3))(xa_be_x64_emit([65, 11], __th_2)))(xa_be_x64_emit([27, 2, 2], __th_1)))(st1)
        return xa_be_x64_store_gpr(dst_xloc, res_r, st2)

# Compute byte address (base + off) into `addr-reg`
def xa_be_x64_emit_addr_add(addr_reg, op_base, op_off, loc_map, vmap, fr, data_map, st):
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = (xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off)) if al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) else None)
    if ((bg >= 0) and al_truthy(off_imm_p)):
        imm = xa_air_v_op_arg1(op_off)
        if (imm == 0):
            if (addr_reg == bg):
                return st
            else:
                return xa_be_x64_emit([1, addr_reg, bg], st)
        else:
            return xa_be_x64_emit([14, addr_reg, bg, imm], st)
    elif al_truthy(off_imm_p):
        imm = xa_air_v_op_arg1(op_off)
        if (imm == 0):
            return xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([11, addr_reg, imm], __th_2)
    else:
        o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
        o_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr) if al_truthy(o_var_p) else None)
        og = (xa_be_x64_op_gpr_id(o_xloc) if al_truthy(o_var_p) else -1)
        if ((bg >= 0) and (og >= 0) and ((not ((og & 7) == 4)) or (not ((bg & 7) == 4)))):
            swap_bo = ((og & 7) == 4)
            lb = (og if al_truthy(swap_bo) else bg)
            li = (bg if al_truthy(swap_bo) else og)
            return xa_be_x64_emit([148, addr_reg, lb, li, 0, 0], st)
        elif (al_truthy(o_var_p) and (og >= 0) and (not (og == addr_reg))):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([23, addr_reg, og], __th_2)
        else:
            t0 = xa_be_x64_pick_gpr_temp(([addr_reg, bg] if (bg >= 0) else [addr_reg]))
            tmp2 = xa_be_x64_fr_tmp2(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([3, 5, tmp2, t0], __th_1)
            __th_3 = xa_be_x64_load_op_gpr(op_off, t0, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_3)
            __th_5 = xa_be_x64_emit([23, addr_reg, t0], __th_4)
            return xa_be_x64_emit([2, t0, 5, tmp2], __th_5)

# Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed)
def xa_be_x64_load_from_mem(dst_xloc, ty, base_reg, disp, fr, st):
    if (ty == "f64"):
        dx = xa_be_x64_op_xmm_id(dst_xloc)
        if (dx >= 0):
            return xa_be_x64_emit([95, dx, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([2, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    elif (ty == "f32"):
        dx = xa_be_x64_op_xmm_id(dst_xloc)
        if (dx >= 0):
            return xa_be_x64_emit([114, dx, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    elif (ty == "b1"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, dg, base_reg, disp], __th_1)
            __th_3 = xa_be_x64_emit([28, dg, dg], __th_2)
            __th_4 = xa_be_x64_emit([140, "ne", dg], __th_3)
            return xa_be_x64_emit([141, dg], __th_4)
        else:
            t0 = xa_be_x64_pick_gpr_temp(None)
            tmp1 = xa_be_x64_fr_tmp1(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([3, 5, tmp1, t0], __th_1)
            __th_3 = xa_be_x64_emit([38, t0, base_reg, disp], __th_2)
            __th_4 = xa_be_x64_emit([28, t0, t0], __th_3)
            __th_5 = xa_be_x64_emit([140, "ne", t0], __th_4)
            __th_6 = xa_be_x64_emit([141, t0], __th_5)
            __th_7 = xa_be_x64_store_gpr(dst_xloc, t0, __th_6)
            return xa_be_x64_emit([2, t0, 5, tmp1], __th_7)
    elif (ty == "i8"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, dg, base_reg, disp], __th_1)
            return xa_be_x64_wrap_reg_width(dg, "i8", True, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, 11, base_reg, disp], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(11, "i8", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_3)
    elif (ty == "i16"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            return xa_be_x64_emit([143, dg, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([143, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    elif (ty == "i32"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, dg, base_reg, disp], __th_1)
            return xa_be_x64_wrap_reg_width(dg, "i32", True, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, 11, base_reg, disp], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(11, "i32", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_3)
    else:
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            return xa_be_x64_emit([2, dg, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([2, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)

# Clean 16-bit load via movsx r64, word ptr [base+disp] (Op 143)
def xa_be_x64_load_i16_safe(dst_xloc, base_reg, disp, fr, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    if (dg >= 0):
        return xa_be_x64_emit([143, dg, base_reg, disp], st)
    elif (not (base_reg == 11)):
        __th_1 = st
        __th_2 = xa_be_x64_emit([143, 11, base_reg, disp], __th_1)
        return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    else:
        t0 = xa_be_x64_pick_gpr_temp([base_reg])
        tmp1 = xa_be_x64_fr_tmp1(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp1, t0], __th_1)
        __th_3 = xa_be_x64_emit([143, t0, base_reg, disp], __th_2)
        __th_4 = xa_be_x64_store_gpr(dst_xloc, t0, __th_3)
        return xa_be_x64_emit([2, t0, 5, tmp1], __th_4)

# Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc / l.load.vol)
def xa_be_x64_load_i16_atomic(dst_xloc, op_base, op_off, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    need_save_rcx = (not (dg == 1))
    t0 = (dg if ((dg >= 0) and (not (dg == 1))) else xa_be_x64_pick_gpr_temp([1]))
    need_save_t0 = (not (dg == t0))
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tmp3 = xa_be_x64_fr_tmp3(fr)
    s0 = (xa_be_x64_emit([3, 5, tmp1, 1], st) if al_truthy(need_save_rcx) else st)
    s1 = (xa_be_x64_emit([3, 5, tmp3, t0], s0) if al_truthy(need_save_t0) else s0)
    s2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: xa_be_x64_wrap_reg_width(t0, "i16", True, __th_9))(xa_be_x64_emit([31, t0, 65535], __th_8)))(xa_be_x64_emit([58, t0], __th_7)))(xa_be_x64_emit([2, t0, 11, 0], __th_6)))(xa_be_x64_emit([31, 11, -8], __th_5)))(xa_be_x64_emit([34, 1, 3], __th_4)))(xa_be_x64_emit([31, 1, 7], __th_3)))(xa_be_x64_emit([1, 1, 11], __th_2)))(xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1)))(s1)
    s3 = (xa_be_x64_emit([2, 1, 5, tmp1], s2) if al_truthy(need_save_rcx) else s2)
    s4 = xa_be_x64_store_gpr(dst_xloc, t0, s3)
    if al_truthy(need_save_t0):
        return xa_be_x64_emit([2, t0, 5, tmp3], s4)
    else:
        return s4

# Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
# direct loads, computed addresses, and single-copy atomic 16-bit loads.
def xa_be_x64_emit_load_ex(dst_xloc, args, dty, atom_p, zext_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else dty))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = (xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off)) if al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) else None)
    o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
    og = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)) if al_truthy(o_var_p) else -1)
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    if (al_truthy(atom_p) and (mty == "i16")):
        return xa_be_x64_load_i16_atomic(dst_xloc, op_base, op_off, loc_map, vmap, fr, data_map, st)
    elif ((bg >= 0) and al_truthy(off_imm_p)):
        disp = xa_air_v_op_arg1(op_off)
        if (al_truthy(zext_p) and (mty == "i8")):
            rd = (dg if (dg >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, rd, bg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        elif (al_truthy(zext_p) and (mty == "i32")):
            rd = (dg if (dg >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, rd, bg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        elif (mty == "i16"):
            return xa_be_x64_load_i16_safe(dst_xloc, bg, disp, fr, st)
        else:
            return xa_be_x64_load_from_mem(dst_xloc, mty, bg, disp, fr, st)
    elif (((mty == "i8") or (mty == "b1")) and (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) or al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))):
        swap_bo = (not al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)))
        sb = (og if al_truthy(swap_bo) else bg)
        si = (bg if al_truthy(swap_bo) else og)
        rd = (dg if (dg >= 0) else 11)
        if (mty == "b1"):
            __th_1 = st
            __th_2 = xa_be_x64_emit([40, rd, sb, si], __th_1)
            __th_3 = xa_be_x64_emit([28, rd, rd], __th_2)
            __th_4 = xa_be_x64_emit([140, "ne", rd], __th_3)
            __th_5 = xa_be_x64_emit([141, rd], __th_4)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_5)
        elif al_truthy(zext_p):
            __th_1 = st
            __th_2 = xa_be_x64_emit([40, rd, sb, si], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([40, rd, sb, si], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(rd, "i8", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_3)
    else:
        use_t0 = ((dg < 0) and ((not (mty == "f64")) and (not (mty == "f32"))))
        areg = (xa_be_x64_pick_gpr_temp(None) if al_truthy(use_t0) else 11)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        st0 = (xa_be_x64_emit([3, 5, tmp0, areg], st) if al_truthy(use_t0) else st)
        st1 = xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, st0)
        st2 = ((lambda rd: (lambda __th_1: (lambda __th_2: xa_be_x64_store_gpr(dst_xloc, rd, __th_2))(xa_be_x64_emit([38, rd, areg, 0], __th_1)))(st1))((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and (mty == "i8")) else ((lambda rd: (lambda __th_1: (lambda __th_2: xa_be_x64_store_gpr(dst_xloc, rd, __th_2))(xa_be_x64_emit([135, rd, areg, 0], __th_1)))(st1))((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and (mty == "i32")) else (xa_be_x64_load_i16_safe(dst_xloc, areg, 0, fr, st1) if (mty == "i16") else xa_be_x64_load_from_mem(dst_xloc, mty, areg, 0, fr, st1))))
        if al_truthy(use_t0):
            return xa_be_x64_emit([2, areg, 5, tmp0], st2)
        else:
            return st2

def xa_be_x64_emit_load(dst_xloc, args, dty, atom_p, loc_map, vmap, fr, data_map, st):
    return xa_be_x64_emit_load_ex(dst_xloc, args, dty, atom_p, None, loc_map, vmap, fr, data_map, st)

# Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`.
def xa_be_x64_emit_sc_fence(fr, st):
    __th_1 = st
    __th_2 = xa_be_x64_emit([4, 11, 0], __th_1)
    return xa_be_x64_emit([73, 5, xa_be_x64_fr_tmp2(fr), 11], __th_2)

# Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
# trailing SC fence when sequential consistency is required.
def xa_be_x64_store_to_mem(ty, base_reg, disp, op_val, sc_p, loc_map, vmap, fr, data_map, st):
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    v_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr) if al_truthy(v_var_p) else None)
    vg = (xa_be_x64_op_gpr_id(v_xloc) if al_truthy(v_var_p) else -1)
    vx = (xa_be_x64_op_xmm_id(v_xloc) if al_truthy(v_var_p) else -1)
    st1 = ((xa_be_x64_emit([96, base_reg, disp, vx], st) if (vx >= 0) else (lambda t0, tmp1: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t0, 5, tmp1), __th_4))(xa_be_x64_emit([96, base_reg, disp, t0], __th_3)))(xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, __th_2)))(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, t0), __th_1)))(st))(xa_be_x64_pick_xmm_temp(None), xa_be_x64_fr_tmp1(fr))) if (ty == "f64") else ((lambda need_cvt: (xa_be_x64_emit([115, base_reg, disp, vx], st) if ((vx >= 0) and (not al_truthy(need_cvt))) else (lambda t0: (lambda tmp1: (lambda s0: (lambda s1: (lambda s2: (lambda __th_1: (lambda __th_2: xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t0, 5, tmp1), __th_2))(xa_be_x64_emit([115, base_reg, disp, t0], __th_1)))(s2))((xa_be_x64_emit([117, t0, t0], s1) if al_truthy(need_cvt) else s1)))(xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, s0)))(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, t0), st)))(xa_be_x64_fr_tmp1(fr)))(xa_be_x64_pick_xmm_temp(None))))(((not al_truthy(v_var_p)) and (not al_eq(xa_air_v_op_tag(op_val), sym("imm-i"))))) if (ty == "f32") else (((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_x64_emit([39, base_reg, disp, 11], __th_5))(xa_be_x64_emit([141, 11], __th_4)))(xa_be_x64_emit([140, "ne", 11], __th_3)))(xa_be_x64_emit([28, 11, 11], __th_2)))(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st) if (not (base_reg == 11)) else (lambda t0, tmp1: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: xa_be_x64_emit([2, t0, 5, tmp1], __th_7))(xa_be_x64_emit([39, base_reg, disp, t0], __th_6)))(xa_be_x64_emit([141, t0], __th_5)))(xa_be_x64_emit([140, "ne", t0], __th_4)))(xa_be_x64_emit([28, t0, t0], __th_3)))(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp1, t0], __th_1)))(st))(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr))) if (ty == "b1") else ((xa_be_x64_emit([39, base_reg, disp, vg], st) if (vg >= 0) else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([39, base_reg, disp, 11], __th_2))(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st) if (not (base_reg == 11)) else (lambda t0, tmp1: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([2, t0, 5, tmp1], __th_4))(xa_be_x64_emit([39, base_reg, disp, t0], __th_3)))(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp1, t0], __th_1)))(st))(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr)))) if (ty == "i8") else ((xa_be_x64_emit([144, base_reg, disp, vg], st) if (vg >= 0) else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([144, base_reg, disp, 11], __th_2))(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st) if (not (base_reg == 11)) else (lambda t0, tmp1: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([2, t0, 5, tmp1], __th_4))(xa_be_x64_emit([144, base_reg, disp, t0], __th_3)))(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp1, t0], __th_1)))(st))(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr)))) if (ty == "i16") else ((xa_be_x64_emit([136, base_reg, disp, vg], st) if (vg >= 0) else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([136, base_reg, disp, 11], __th_2))(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st) if (not (base_reg == 11)) else (lambda t0, tmp1: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([2, t0, 5, tmp1], __th_4))(xa_be_x64_emit([136, base_reg, disp, t0], __th_3)))(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp1, t0], __th_1)))(st))(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr)))) if (ty == "i32") else (((lambda __th_1: (lambda __th_2: xa_be_x64_emit([73, base_reg, disp, 11], __th_2))(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st) if (not (base_reg == 11)) else (lambda t0, tmp1: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([2, t0, 5, tmp1], __th_4))(xa_be_x64_emit([73, base_reg, disp, t0], __th_3)))(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp1, t0], __th_1)))(st))(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr))) if al_truthy(sc_p) else (xa_be_x64_emit([3, base_reg, disp, vg], st) if (vg >= 0) else (lambda imm32: (xa_be_x64_emit([142, base_reg, disp, imm32], st) if (not (imm32 is None)) else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([3, base_reg, disp, 11], __th_2))(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st) if (not (base_reg == 11)) else (lambda t0, tmp1: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([2, t0, 5, tmp1], __th_4))(xa_be_x64_emit([3, base_reg, disp, t0], __th_3)))(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp1, t0], __th_1)))(st))(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr)))))(xa_be_x64_const_i32_if_ok(op_val, None, data_map))))))))))
    if (al_truthy(sc_p) and ((ty == "b1") or (ty == "i8") or (ty == "i16") or (ty == "i32") or (ty == "f32") or (ty == "f64"))):
        return xa_be_x64_emit_sc_fence(fr, st1)
    else:
        return st1

# Lower l.store / l.store.rel / l.store.sc using direct [base+disp32] or an address temp.
def xa_be_x64_emit_store(args, sc_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    op_val = nth(2, rem)
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else (("i64" if (xa_sb_get_val(xa_air_v_op_arg1(op_val), vmap) is None) else "val") if al_eq(xa_air_v_op_tag(op_val), sym("var")) else "i64")))
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = (xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off)) if al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) else None)
    o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
    og = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)) if al_truthy(o_var_p) else -1)
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    v_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr) if al_truthy(v_var_p) else None)
    vg = (xa_be_x64_op_gpr_id(v_xloc) if al_truthy(v_var_p) else -1)
    if ((bg >= 0) and al_truthy(off_imm_p)):
        return xa_be_x64_store_to_mem(mty, bg, xa_air_v_op_arg1(op_off), op_val, sc_p, loc_map, vmap, fr, data_map, st)
    elif ((not al_truthy(sc_p)) and (mty == "i8") and (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) or al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))):
        swap_bo = (not al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)))
        sb = (og if al_truthy(swap_bo) else bg)
        si = (bg if al_truthy(swap_bo) else og)
        if (vg >= 0):
            return xa_be_x64_emit([41, sb, si, vg], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([41, sb, si, 11], __th_2)
    elif ((not al_truthy(sc_p)) and (not (mty == "b1")) and ((vg >= 0) or (al_truthy(xa_be_x64_w64_p(mty)) and (not (xa_be_x64_const_i32_if_ok(op_val, None, data_map) is None))))):
        __th_1 = st
        __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1)
        return xa_be_x64_store_to_mem(mty, 11, 0, op_val, None, loc_map, vmap, fr, data_map, __th_2)
    else:
        areg = xa_be_x64_pick_gpr_temp(([vg] if (vg >= 0) else None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp0, areg], __th_1)
        __th_3 = xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, __th_2)
        __th_4 = xa_be_x64_store_to_mem(mty, areg, 0, op_val, sc_p, loc_map, vmap, fr, data_map, __th_3)
        return xa_be_x64_emit([2, areg, 5, tmp0], __th_4)

# Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs.
def xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, st):
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    bg = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)) if al_truthy(b_var_p) else -1)
    sc_var_p = ((not (op_sc is None)) and al_eq(xa_air_v_op_tag(op_sc), sym("var")))
    sg = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_sc), loc_map, vmap, fr)) if al_truthy(sc_var_p) else -1)
    disp_var_p = ((not (op_disp is None)) and al_eq(xa_air_v_op_tag(op_disp), sym("var")))
    dg = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_disp), loc_map, vmap, fr)) if al_truthy(disp_var_p) else -1)
    sc_imm_p = ((not (op_sc is None)) and al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")))
    sc_val = (8 if (op_sc is None) else (xa_air_v_op_arg1(op_sc) if al_truthy(sc_imm_p) else -1))
    disp_imm_ok = (True if (op_disp is None) else (xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp)) if al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) else None))
    disp_val = (0 if (op_disp is None) else (xa_air_v_op_arg1(op_disp) if al_truthy(disp_imm_ok) else 0))
    forb0 = ([areg, bg] if (bg >= 0) else [areg])
    forb1 = (cons(sg, forb0) if (sg >= 0) else forb0)
    forb = (cons(dg, forb1) if (dg >= 0) else forb1)
    t0 = xa_be_x64_pick_gpr_temp(forb)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    st0 = xa_be_x64_emit([3, 5, tmp1, t0], st)
    st1 = xa_be_x64_load_op_gpr(op_idx, t0, loc_map, vmap, fr, None, data_map, st0)
    st2 = (st1 if (sc_val == 1) else (xa_be_x64_emit([34, t0, 1], st1) if (sc_val == 2) else (xa_be_x64_emit([34, t0, 2], st1) if (sc_val == 4) else (xa_be_x64_emit([34, t0, 3], st1) if (sc_val == 8) else (xa_be_x64_emit([77, t0, t0, sc_val], st1) if ((sc_val >= 0) and al_truthy(xa_be_x64_i32_fits(sc_val))) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([37, t0, 11], __th_2))(xa_be_x64_load_op_gpr(op_sc, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st1))))))
    st3 = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([23, t0, 11], __th_2))(xa_be_x64_load_op_gpr(op_disp, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st2) if ((not (op_disp is None)) and (not al_truthy(disp_imm_ok))) else st2)
    st4 = (lambda __th_1: (lambda __th_2: xa_be_x64_emit([23, areg, t0], __th_2))(xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, None, data_map, __th_1)))(st3)
    st5 = (xa_be_x64_emit([11, areg, disp_val], st4) if (al_truthy(disp_imm_ok) and (not (disp_val == 0))) else st4)
    return xa_be_x64_emit([2, t0, 5, tmp1], st5)

# Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range.
def xa_be_x64_sib_disp_val(op_disp):
    if (op_disp is None):
        return 0
    elif (al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) and al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp)))):
        return xa_air_v_op_arg1(op_disp)
    else:
        return None

# Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic.
def xa_be_x64_imm_scale(op_sc):
    if (op_sc is None):
        return 8
    elif al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")):
        return xa_air_v_op_arg1(op_sc)
    else:
        return -1

# Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and rsp/r12 index).
def xa_be_x64_sib_regs_ok_p(bg, ig):
    return ((bg >= 0) and ((not (bg == 11)) and ((ig >= 0) and ((not (ig == 11)) and (not ((ig & 7) == 4))))))

# Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc.
def xa_be_x64_emit_loadx_ex(dst_xloc, args, dty, zext_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else dty))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_idx = nth(1, rem)
    nrem = xa_list_len(rem)
    op_sc = (nth(2, rem) if (nrem >= 3) else None)
    op_disp = (nth(3, rem) if (nrem >= 4) else None)
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    bg = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_base), sym("var")) else -1)
    ig = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_idx), sym("var")) else -1)
    sc_val = xa_be_x64_imm_scale(op_sc)
    disp_val = xa_be_x64_sib_disp_val(op_disp)
    sib_ok = ((not (disp_val is None)) if al_truthy(xa_be_x64_sib_regs_ok_p(bg, ig)) else None)
    if (al_truthy(sib_ok) and (sc_val == 8) and ((mty == "i64") or (mty == "val") or (mty == "ptr"))):
        rd = (dg if (dg >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_emit(([44, rd, bg, ig] if (disp_val == 0) else [44, rd, bg, ig, disp_val]), __th_1)
        return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    elif (al_truthy(sib_ok) and (sc_val == 4) and (mty == "i32")):
        rd = (dg if (dg >= 0) else 11)
        opc = (42 if al_truthy(zext_p) else 120)
        __th_1 = st
        __th_2 = xa_be_x64_emit(([opc, rd, bg, ig] if (disp_val == 0) else [opc, rd, bg, ig, disp_val]), __th_1)
        return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    elif (al_truthy(sib_ok) and (sc_val == 1) and (mty == "i8")):
        rd = (dg if (dg >= 0) else 11)
        if al_truthy(zext_p):
            __th_1 = st
            __th_2 = xa_be_x64_emit(([40, rd, bg, ig] if (disp_val == 0) else [40, rd, bg, ig, disp_val]), __th_1)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit(([40, rd, bg, ig] if (disp_val == 0) else [40, rd, bg, ig, disp_val]), __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(rd, "i8", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_3)
    elif (al_truthy(sib_ok) and (sc_val == 1) and (mty == "b1") and (dg >= 0)):
        __th_1 = st
        __th_2 = xa_be_x64_emit(([40, dg, bg, ig] if (disp_val == 0) else [40, dg, bg, ig, disp_val]), __th_1)
        __th_3 = xa_be_x64_emit([28, dg, dg], __th_2)
        __th_4 = xa_be_x64_emit([140, "ne", dg], __th_3)
        return xa_be_x64_emit([141, dg], __th_4)
    else:
        use_t0 = ((dg < 0) and ((not (mty == "f64")) and (not (mty == "f32"))))
        areg = (xa_be_x64_pick_gpr_temp(None) if al_truthy(use_t0) else 11)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        st0 = (xa_be_x64_emit([3, 5, tmp0, areg], st) if al_truthy(use_t0) else st)
        st1 = xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, st0)
        st2 = ((lambda rd: (lambda __th_1: (lambda __th_2: xa_be_x64_store_gpr(dst_xloc, rd, __th_2))(xa_be_x64_emit([38, rd, areg, 0], __th_1)))(st1))((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and (mty == "i8")) else ((lambda rd: (lambda __th_1: (lambda __th_2: xa_be_x64_store_gpr(dst_xloc, rd, __th_2))(xa_be_x64_emit([135, rd, areg, 0], __th_1)))(st1))((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and (mty == "i32")) else (xa_be_x64_load_i16_safe(dst_xloc, areg, 0, fr, st1) if (mty == "i16") else xa_be_x64_load_from_mem(dst_xloc, mty, areg, 0, fr, st1))))
        if al_truthy(use_t0):
            return xa_be_x64_emit([2, areg, 5, tmp0], st2)
        else:
            return st2

def xa_be_x64_emit_loadx(dst_xloc, args, dty, loc_map, vmap, fr, data_map, st):
    return xa_be_x64_emit_loadx_ex(dst_xloc, args, dty, None, loc_map, vmap, fr, data_map, st)

# Lower indexed l.storex using direct x86-64 SIB stores (scales 1/4/8) when legal, else clean address calc.
def xa_be_x64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_idx = nth(1, rem)
    nrem = xa_list_len(rem)
    op_val = head(reverse(rem))
    vty = xa_air_v_op_type(op_val, valtbl)
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else (vty if (not (vty is None)) else "i64")))
    op_sc = (nth(2, rem) if (nrem >= 4) else None)
    op_disp = (nth(3, rem) if (nrem >= 5) else None)
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    v_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr) if al_truthy(v_var_p) else None)
    vg = (xa_be_x64_op_gpr_id(v_xloc) if al_truthy(v_var_p) else -1)
    bg = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_base), sym("var")) else -1)
    ig = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_idx), sym("var")) else -1)
    sc_val = xa_be_x64_imm_scale(op_sc)
    disp_val = xa_be_x64_sib_disp_val(op_disp)
    sib_ok = ((not (disp_val is None)) if al_truthy(xa_be_x64_sib_regs_ok_p(bg, ig)) else None)
    sib_op = (45 if (al_truthy(sib_ok) and (sc_val == 8) and ((mty == "i64") or (mty == "val") or (mty == "ptr"))) else (43 if (al_truthy(sib_ok) and (sc_val == 4) and (mty == "i32")) else (41 if (al_truthy(sib_ok) and (sc_val == 1) and (mty == "i8")) else 0)))
    if (sib_op > 0):
        if (vg >= 0):
            return xa_be_x64_emit(([sib_op, bg, ig, vg] if (disp_val == 0) else [sib_op, bg, ig, vg, disp_val]), st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit(([sib_op, bg, ig, 11] if (disp_val == 0) else [sib_op, bg, ig, 11, disp_val]), __th_2)
    else:
        areg = xa_be_x64_pick_gpr_temp(([vg] if (vg >= 0) else None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp0, areg], __th_1)
        __th_3 = xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, __th_2)
        __th_4 = xa_be_x64_store_to_mem(mty, areg, 0, op_val, None, loc_map, vmap, fr, data_map, __th_3)
        return xa_be_x64_emit([2, areg, 5, tmp0], __th_4)

# Lower l.store.wb: store the value, fast-skip fixnums/nil and nursery-only writes with no
# active arena, and call rt_rem_slot only for old-gen or arena-active heap pointer writes.
def xa_be_x64_emit_store_wb(args, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    op_val = nth(2, rem)
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    vg = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)) if al_truthy(v_var_p) else -1)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    lskip_r = xa_be_x64_new_lbl(".Lwbs_", st)
    lskip = head(lskip_r)
    lcall_r = xa_be_x64_new_lbl(".Lwbc_", tail(lskip_r))
    lcall = head(lcall_r)
    st0 = tail(lcall_r)
    st1 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([2, 6, 5, tmp0], __th_3))(xa_be_x64_emit_addr_add(7, op_base, op_off, loc_map, vmap, fr, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp0, 7], __th_1)))(st0) if (vg == 7) else (lambda __th_1: (lambda __th_2: xa_be_x64_load_op_gpr(op_val, 6, loc_map, vmap, fr, None, data_map, __th_2))(xa_be_x64_emit_addr_add(7, op_base, op_off, loc_map, vmap, fr, data_map, __th_1)))(st0))
    __th_1 = st1
    __th_2 = xa_be_x64_emit([3, 7, 0, 6], __th_1)
    __th_3 = xa_be_x64_emit([1, 0, 6], __th_2)
    __th_4 = xa_be_x64_emit([31, 0, 7], __th_3)
    __th_5 = xa_be_x64_emit([5, "e", lskip], __th_4)
    __th_6 = xa_be_x64_emit([10, 0, 7], __th_5)
    __th_7 = xa_be_x64_emit([5, "e", lskip], __th_6)
    __th_8 = xa_be_x64_emit([70, 10, 16], __th_7)
    __th_9 = xa_be_x64_emit([1, 11, 7], __th_8)
    __th_10 = xa_be_x64_emit([24, 11, 10], __th_9)
    __th_11 = xa_be_x64_emit([70, 10, 32], __th_10)
    __th_12 = xa_be_x64_emit([22, 11, 10], __th_11)
    __th_13 = xa_be_x64_emit([5, "ae", lcall], __th_12)
    __th_14 = xa_be_x64_emit([70, 10, 65496], __th_13)
    __th_15 = xa_be_x64_emit([28, 10, 10], __th_14)
    __th_16 = xa_be_x64_emit([5, "ne", lcall], __th_15)
    __th_17 = xa_be_x64_emit([0, lskip], __th_16)
    __th_18 = xa_be_x64_emit_cold([0, lcall], __th_17)
    __th_19 = xa_be_x64_emit_cold([9, "rt_rem_slot"], __th_18)
    return xa_be_x64_emit_cold([7, lskip], __th_19)

def xa_be_x64_emit_alloc_hdr(r_dst, hdr, st):
    if al_truthy(xa_be_x64_i32_fits(hdr)):
        return xa_be_x64_emit([142, r_dst, 0, hdr], st)
    else:
        __th_1 = st
        __th_2 = xa_be_x64_emit([4, 11, hdr], __th_1)
        return xa_be_x64_emit([3, r_dst, 0, 11], __th_2)

# Emit fast bump-pointer allocation (r12/r13) for constant 8B-aligned sizes, supporting
# batched nursery checks (alloc-batch-total / alloc-batch-member) and cold rt_alloc fallback.
def xa_be_x64_emit_alloc_const_fast(dst_xloc, n, ntot, hdr, batch_member_p, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    r_dst = (dg if (dg >= 0) else 0)
    if al_truthy(batch_member_p):
        __th_1 = st
        __th_2 = xa_be_x64_emit([1, r_dst, 12], __th_1)
        __th_3 = xa_be_x64_emit([11, 12, n], __th_2)
        __th_4 = xa_be_x64_emit_alloc_hdr(r_dst, hdr, __th_3)
        return xa_be_x64_store_gpr(dst_xloc, r_dst, __th_4)
    else:
        lslow_r = xa_be_x64_new_lbl(".Lalslow_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_x64_new_lbl(".Laldon_", tail(lslow_r))
        ldone = head(ldone_r)
        st0 = tail(ldone_r)
        st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_x64_emit(([1, 12, 11] if (ntot == n) else [11, 12, n]), __th_5))(xa_be_x64_emit([1, r_dst, 12], __th_4)))(xa_be_x64_emit([5, "a", lslow], __th_3)))(xa_be_x64_emit([22, 11, 13], __th_2)))(xa_be_x64_emit([14, 11, 12, ntot], __th_1)))(st0)
        st2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit_cold([9, "rt_alloc"], __th_3))(xa_be_x64_emit_cold([4, 7, ntot], __th_2)))(xa_be_x64_emit_cold([0, lslow], __th_1)))(st1)
        st3 = (xa_be_x64_emit_cold([14, 12, 0, n], st2) if (ntot > n) else st2)
        st4 = (st3 if (r_dst == 0) else xa_be_x64_emit_cold([1, r_dst, 0], st3))
        st5 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit_alloc_hdr(r_dst, hdr, __th_3))(xa_be_x64_emit([0, ldone], __th_2)))(xa_be_x64_emit_cold([7, ldone], __th_1)))(st4)
        return xa_be_x64_store_gpr(dst_xloc, r_dst, st5)

# Lower l.alloc and l.alloc.fill: fast const bump path or dynamic size validation/alignment,
# cold rt_alloc slow path, fill loop, and conditional old-gen/arena write-barrier recording.
def xa_be_x64_emit_alloc(dst_xloc, args, attrs, fill_p, valtbl, loc_map, vmap, fr, data_map, st):
    op_sz = nth(0, args)
    op_hdr = nth(1, args)
    sz_imm_p = (xa_be_x64_i32_fits(xa_air_v_op_arg1(op_sz)) if al_eq(xa_air_v_op_tag(op_sz), sym("imm-i")) else None)
    imm_raw_sz = (xa_air_v_op_arg1(op_sz) if al_truthy(sz_imm_p) else 0)
    imm_oob = (((imm_raw_sz < 0) or (imm_raw_sz > 536870912)) if al_truthy(sz_imm_p) else None)
    imm_eff_sz = ((lambda a: (8 if (a < 8) else a))(xa_be_x64_align_up(imm_raw_sz, 8)) if (al_truthy(sz_imm_p) and (not al_truthy(imm_oob))) else 0)
    const_fast_p = ((((not al_truthy(imm_oob)) and ((imm_raw_sz > 0) and (((imm_raw_sz % 8) == 0) and al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i"))))) if al_truthy(sz_imm_p) else None) if (not al_truthy(fill_p)) else None)
    if al_truthy(const_fast_p):
        batch_member_p = xa_be_x64_attr_flag_p(attrs, "alloc-batch-member")
        bt_h = xa_air_v_get_attr(attrs, "alloc-batch-total")
        ntot = (tail(bt_h) if ((not (bt_h is None)) and numberp(tail(bt_h)) and (tail(bt_h) >= imm_eff_sz) and (tail(bt_h) <= 32768)) else imm_eff_sz)
        return xa_be_x64_emit_alloc_const_fast(dst_xloc, imm_eff_sz, ntot, xa_air_v_op_arg1(op_hdr), batch_member_p, st)
    else:
        op_fill = (nth(2, args) if al_truthy(fill_p) else None)
        val_fill_p = ((lambda ft: ((lambda fty: ((fty is None) or (str(fty) == "val")))(xa_air_v_op_type(op_fill, valtbl)) if al_eq(ft, sym("var")) else (al_eq(ft, sym("imm-nil")) or (al_eq(ft, sym("imm-t")) or (al_eq(ft, sym("imm-sym")) or (al_eq(ft, sym("imm-str")) or (al_eq(ft, sym("imm-data")) or al_eq(ft, sym("imm-quote")))))))))(xa_air_v_op_tag(op_fill)) if al_truthy(fill_p) else None)
        lslow_r = xa_be_x64_new_lbl(".Lalslow_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_x64_new_lbl(".Laldon_", tail(lslow_r))
        ldone = head(ldone_r)
        st0 = tail(ldone_r)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        tmp1 = xa_be_x64_fr_tmp1(fr)
        tmp2 = xa_be_x64_fr_tmp2(fr)
        tmp3 = xa_be_x64_fr_tmp3(fr)
        fill_stage_off = xa_be_x64_stage_slot_off(fr, 0)
        fill_slot = (fill_stage_off if al_truthy(val_fill_p) else tmp2)
        st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([3, 5, tmp1, 11], __th_4))(xa_be_x64_load_op_gpr(op_hdr, 11, loc_map, vmap, fr, None, data_map, __th_3)))(xa_be_x64_emit([3, 5, tmp0, 11], __th_2)))(xa_be_x64_load_op_gpr(op_sz, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st0)
        st2a = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([3, 5, fill_slot, 11], __th_2))(xa_be_x64_load_op_gpr(op_fill, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st1) if al_truthy(fill_p) else st1)
        st2 = (lambda __th_1: (lambda __th_2: xa_be_x64_emit([2, 1, 5, tmp1], __th_2))(xa_be_x64_emit([2, 0, 5, tmp0], __th_1)))(st2a)
        st3 = (xa_be_x64_emit([7, lslow], st2) if al_truthy(imm_oob) else ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([14, 11, 12, imm_eff_sz], __th_3))(xa_be_x64_emit([3, 5, tmp0, 11], __th_2)))(xa_be_x64_emit([4, 11, imm_eff_sz], __th_1)))(st2) if al_truthy(sz_imm_p) else (lambda lnz_r: (lambda lnz: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: xa_be_x64_emit([23, 11, 0], __th_11))(xa_be_x64_emit([1, 11, 12], __th_10)))(xa_be_x64_emit([3, 5, tmp0, 0], __th_9)))(xa_be_x64_emit([31, 0, -8], __th_8)))(xa_be_x64_emit([11, 0, 7], __th_7)))(xa_be_x64_emit([0, lnz], __th_6)))(xa_be_x64_emit([4, 0, 8], __th_5)))(xa_be_x64_emit([5, "g", lnz], __th_4)))(xa_be_x64_emit([10, 0, 0], __th_3)))(xa_be_x64_emit([5, "a", lslow], __th_2)))(xa_be_x64_emit([10, 0, 536870912], __th_1)))(tail(lnz_r)))(head(lnz_r)))(xa_be_x64_new_lbl(".Laln0_", st2))))
        st4 = (st3 if al_truthy(imm_oob) else (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_x64_emit([3, 0, 0, 1], __th_5))(xa_be_x64_emit([1, 12, 11], __th_4)))(xa_be_x64_emit([1, 0, 12], __th_3)))(xa_be_x64_emit([5, "a", lslow], __th_2)))(xa_be_x64_emit([22, 11, 13], __th_1)))(st3))
        st5 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_x64_emit_cold([7, ldone], __th_6))(xa_be_x64_emit_cold([3, 0, 0, 1], __th_5)))(xa_be_x64_emit_cold([2, 1, 5, tmp1], __th_4)))(xa_be_x64_emit_cold([9, "rt_alloc"], __th_3)))(xa_be_x64_emit_cold([2, 7, 5, tmp0], __th_2)))(xa_be_x64_emit_cold([0, lslow], __th_1)))(st4)
        st6 = xa_be_x64_emit([0, ldone], st5)
        if (not al_truthy(fill_p)):
            return xa_be_x64_store_gpr(dst_xloc, 0, st6)
        else:
            lloop_r = xa_be_x64_new_lbl(".Lalfill_", st6)
            lloop = head(lloop_r)
            lfend_r = xa_be_x64_new_lbl(".Lalfdn_", tail(lloop_r))
            lfend = head(lfend_r)
            st7 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: (lambda __th_12: xa_be_x64_emit([0, lfend], __th_12))(xa_be_x64_emit([7, lloop], __th_11)))(xa_be_x64_emit([11, 8, 8], __th_10)))(xa_be_x64_emit([3, 8, 0, 2], __th_9)))(xa_be_x64_emit([5, "ae", lfend], __th_8)))(xa_be_x64_emit([22, 8, 9], __th_7)))(xa_be_x64_emit([0, lloop], __th_6)))(xa_be_x64_emit([23, 9, 1], __th_5)))(xa_be_x64_emit([1, 9, 0], __th_4)))(xa_be_x64_emit([14, 8, 0, 8], __th_3)))(xa_be_x64_emit([2, 2, 5, fill_slot], __th_2)))(xa_be_x64_emit([2, 1, 5, tmp0], __th_1)))(tail(lfend_r))
            if (not al_truthy(val_fill_p)):
                return xa_be_x64_store_gpr(dst_xloc, 0, st7)
            else:
                lwb_r = xa_be_x64_new_lbl(".Lalwb_", st7)
                lwb = head(lwb_r)
                lwbn_r = xa_be_x64_new_lbl(".Lalwbn_", tail(lwb_r))
                lwbn = head(lwbn_r)
                lwbdn_r = xa_be_x64_new_lbl(".Lalwbdn_", tail(lwbn_r))
                lwbdn = head(lwbdn_r)
                lskip_r = xa_be_x64_new_lbl(".Lalwbsk_", tail(lwbdn_r))
                lskip = head(lskip_r)
                st8 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: (lambda __th_12: (lambda __th_13: (lambda __th_14: (lambda __th_15: (lambda __th_16: (lambda __th_17: (lambda __th_18: (lambda __th_19: (lambda __th_20: (lambda __th_21: (lambda __th_22: (lambda __th_23: (lambda __th_24: (lambda __th_25: (lambda __th_26: (lambda __th_27: (lambda __th_28: (lambda __th_29: (lambda __th_30: (lambda __th_31: (lambda __th_32: (lambda __th_33: (lambda __th_34: (lambda __th_35: (lambda __th_36: (lambda __th_37: xa_be_x64_emit([3, 5, fill_stage_off, 11], __th_37))(xa_be_x64_emit([4, 11, 7], __th_36)))(xa_be_x64_emit([0, lskip], __th_35)))(xa_be_x64_emit([2, 0, 5, tmp1], __th_34)))(xa_be_x64_emit([0, lwbdn], __th_33)))(xa_be_x64_emit([7, lwbn], __th_32)))(xa_be_x64_emit([3, 5, tmp2, 8], __th_31)))(xa_be_x64_emit([11, 8, 8], __th_30)))(xa_be_x64_emit([2, 8, 5, tmp2], __th_29)))(xa_be_x64_emit([9, "rt_rem_slot"], __th_28)))(xa_be_x64_emit([2, 6, 5, fill_stage_off], __th_27)))(xa_be_x64_emit([1, 7, 8], __th_26)))(xa_be_x64_emit([5, "ae", lwbdn], __th_25)))(xa_be_x64_emit([22, 8, 9], __th_24)))(xa_be_x64_emit([2, 9, 5, tmp3], __th_23)))(xa_be_x64_emit([2, 8, 5, tmp2], __th_22)))(xa_be_x64_emit([0, lwbn], __th_21)))(xa_be_x64_emit([3, 5, tmp3, 9], __th_20)))(xa_be_x64_emit([3, 5, tmp2, 8], __th_19)))(xa_be_x64_emit([14, 8, 0, 8], __th_18)))(xa_be_x64_emit([3, 5, tmp1, 0], __th_17)))(xa_be_x64_emit([0, lwb], __th_16)))(xa_be_x64_emit([7, lskip], __th_15)))(xa_be_x64_emit([5, "ne", lwb], __th_14)))(xa_be_x64_emit([28, 11, 11], __th_13)))(xa_be_x64_emit([70, 11, 65496], __th_12)))(xa_be_x64_emit([5, "ae", lwb], __th_11)))(xa_be_x64_emit([22, 11, 8], __th_10)))(xa_be_x64_emit([70, 8, 32], __th_9)))(xa_be_x64_emit([24, 11, 8], __th_8)))(xa_be_x64_emit([1, 11, 0], __th_7)))(xa_be_x64_emit([70, 8, 16], __th_6)))(xa_be_x64_emit([5, "e", lskip], __th_5)))(xa_be_x64_emit([10, 11, 7], __th_4)))(xa_be_x64_emit([5, "e", lskip], __th_3)))(xa_be_x64_emit([31, 11, 7], __th_2)))(xa_be_x64_emit([1, 11, 2], __th_1)))(tail(lskip_r))
                return xa_be_x64_store_gpr(dst_xloc, 0, st8)

# Populate a newly allocated closure's captured environment slots via rt_rem_slot write barriers.
def xa_be_x64_emit_fill_clo_env(envs, idx, fr, st):
    if (envs is None):
        return st
    else:
        clo_off = xa_be_x64_stage_slot_off(fr, 0)
        env_off = xa_be_x64_stage_slot_off(fr, al_wrap((idx + 1)))
        slot_off = al_wrap((36 + al_wrap((8 * idx))))
        return xa_be_x64_emit_fill_clo_env(tail(envs), al_wrap((idx + 1)), fr, (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([9, "rt_rem_slot"], __th_4))(xa_be_x64_emit([2, 6, 5, env_off], __th_3)))(xa_be_x64_emit([14, 7, 7, slot_off], __th_2)))(xa_be_x64_emit([2, 7, 5, clo_off], __th_1)))(st))

# Store argument operands sequentially into GC-rooted staging slots before a safepoint call.
def xa_be_x64_stage_args_loop(args, idx, base_slot, loc_map, vmap, fr, data_map, st):
    if (args is None):
        return st
    else:
        off = xa_be_x64_gc_slot_off(al_wrap((base_slot + idx)))
        return xa_be_x64_stage_args_loop(tail(args), al_wrap((idx + 1)), base_slot, loc_map, vmap, fr, data_map, xa_be_x64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))

# Stage arguments `a0..a{k-1}` in reverse GC-slot order so [argv_ptr + 8*j] is ascending!
def xa_be_x64_stage_argv_loop(args, j, argc, fr, loc_map, vmap, data_map, st):
    if (args is None):
        return st
    else:
        off = xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(fr) + al_wrap((al_wrap((argc - 1)) - j)))))
        return xa_be_x64_stage_argv_loop(tail(args), al_wrap((j + 1)), argc, fr, loc_map, vmap, data_map, xa_be_x64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))

# Overwrite used GC staging slots with tagged nil (7) after a call so dead pointers are not retained.
def xa_be_x64_scrub_stage_slots(cnt, fr, st):
    if (cnt <= 0):
        return st
    elif (cnt == 1):
        return xa_be_x64_emit([142, 5, xa_be_x64_stage_slot_off(fr, 0), 7], st)
    else:
        st1 = xa_be_x64_emit([4, 11, 7], st)
        return xa_be_x64_scrub_stage_slots_loop(0, cnt, fr, st1)

# Tail-recursive loop storing tagged nil (r11=7) into each staged GC slot.
def xa_be_x64_scrub_stage_slots_loop(idx, cnt, fr, st):
    if (idx >= cnt):
        return st
    else:
        off = xa_be_x64_stage_slot_off(fr, idx)
        return xa_be_x64_scrub_stage_slots_loop(al_wrap((idx + 1)), cnt, fr, xa_be_x64_emit([3, 5, off, 11], st))

# Lower h.clo.new: load static closure pointer (tag 4) when 0 captures, else stage captures,
# allocate via rt_alloc_clo, fill env slots with write barriers, and scrub staging slots.
def xa_be_x64_emit_clo_new(dst_xloc, args, fn_lbl_map, loc_map, vmap, fr, data_map, st):
    fname = xa_air_v_callee_name(args)
    envs = tail(args)
    nenv = xa_list_len(envs)
    if (nenv == 0):
        clbl = xa_be_x64_clo_lbl(fname, fn_lbl_map)
        if (clbl is None):
            raise RuntimeError(("Unknown builtin closure: " + fname))
        else:
            r_d = (xa_be_x64_op_gpr_id(dst_xloc) if (xa_be_x64_op_gpr_id(dst_xloc) >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_emit([15, r_d, clbl], __th_1)
            __th_3 = xa_be_x64_emit([11, r_d, 4], __th_2)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
    else:
        flbl = xa_be_x64_fn_lbl(fname, fn_lbl_map)
        fh = xa_sb_get_val(fname, fn_lbl_map)
        arity = (0 if (fh is None) else nth(2, fh))
        clo_off = xa_be_x64_stage_slot_off(fr, 0)
        st1 = xa_be_x64_stage_args_loop(envs, 1, xa_be_x64_fr_stage_start(fr), loc_map, vmap, fr, data_map, st)
        __th_1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_x64_emit([3, 5, clo_off, 0], __th_6))(xa_be_x64_emit([9, "rt_alloc_clo"], __th_5)))(xa_be_x64_emit([4, 1, 7], __th_4)))(xa_be_x64_emit([4, 2, nenv], __th_3)))(xa_be_x64_emit([4, 6, arity], __th_2)))(xa_be_x64_emit([15, 7, flbl], __th_1)))(st1)
        __th_2 = xa_be_x64_emit_fill_clo_env(envs, 0, fr, __th_1)
        __th_3 = xa_be_x64_load_gpr(cons(sym("mem"), clo_off), 0, __th_2)
        __th_4 = xa_be_x64_scrub_stage_slots(al_wrap((1 + nenv)), fr, __th_3)
        return xa_be_x64_store_gpr(dst_xloc, 0, __th_4)

# Direct fixed-arg call setup (a0..a5 -> rdi..r9, xmm0..xmm7, overflow -> gs:[512..])
def xa_be_x64_split_call_args(args, gidx, fidx, eidx, vmap, valtbl, loc_map, reg_pairs, imm_regs, extras):
    if (args is None):
        if (eidx > 1024):
            raise RuntimeError(("x64 call extra-args overflow: max 1024 qwords, got " + str(eidx)))
        else:
            return [reverse(reg_pairs), reverse(imm_regs), reverse(extras), eidx]
    else:
        op = head(args)
        tag = xa_air_v_op_tag(op)
        oty = xa_air_v_op_type(op, valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (oty is None) else oty)))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        simd_p = al_eq(rk, sym("simd"))
        targs = ["rdi", "rsi", "rdx", "rcx", "r8", "r9"]
        tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"]
        if al_truthy(fp_or_simd):
            if (fidx < 8):
                dst_reg = nth(fidx, tfp)
                if al_eq(tag, sym("var")):
                    loc0 = xa_sb_get_val(xa_sb_get_val(xa_air_v_op_arg1(op), vmap), loc_map)
                    loc = ([sym("simd-slot"), nth(1, loc0)] if (al_truthy(simd_p) and al_truthy(xa_air_ra_raw_slot_p(loc0))) else loc0)
                    return xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
                else:
                    return xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
            elif (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))):
                raise RuntimeError(("x64 call extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), al_wrap((eidx + (2 if al_truthy(simd_p) else 1))), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons([eidx, rk, op], extras))
        elif (gidx < 6):
            dst_reg = nth(gidx, targs)
            if al_eq(tag, sym("var")):
                loc = xa_sb_get_val(xa_sb_get_val(xa_air_v_op_arg1(op), vmap), loc_map)
                return xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
            else:
                return xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
        else:
            if (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, sym("gpr")))):
                raise RuntimeError(("x64 call extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons([eidx, sym("gpr"), op], extras))

# Spill >6 GPR / >8 XMM call arguments into gs:[512..] and publish the qword count in gs:[200].
def xa_be_x64_store_extra_call_args(extras, n_qwords, loc_map, vmap, fr, data_map, st):
    if (extras is None):
        return st
    else:
        __th_1 = st
        __th_2 = xa_be_x64_store_extra_call_args_loop(extras, 0, 0, loc_map, vmap, fr, data_map, __th_1)
        return xa_be_x64_emit([150, 200, n_qwords], __th_2)

# Store each overflow call argument into its gs:[512 + 8*idx] slot without clobbering saved t0.
def xa_be_x64_store_extra_call_args_loop(extras, t0, tmp0, loc_map, vmap, fr, data_map, st):
    if (extras is None):
        return st
    else:
        it = head(extras)
        eidx = nth(0, it)
        rk = nth(1, it)
        _chk = (None if al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk)) else raise_err(("x64 call extra-args overflow at slot " + str(eidx))))
        op = nth(2, it)
        off = al_wrap((512 + al_wrap((8 * eidx))))
        st1 = ((lambda tx, tmp1: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_x64_emit([97, tx, 5, tmp1], __th_5))(xa_be_x64_emit([98, 11, off, tx], __th_4)))(xa_be_x64_emit([70, 11, 0], __th_3)))(xa_be_x64_load_op_xmm(op, tx, loc_map, vmap, fr, data_map, __th_2)))(xa_be_x64_emit([98, 5, tmp1, tx], __th_1)))(st))(xa_be_x64_pick_xmm_temp(None), xa_be_x64_fr_tmp1(fr)) if al_eq(rk, sym("simd")) else ((lambda v_var_p: (lambda vxloc: (lambda vx: ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([71, off, 11], __th_2))(xa_be_x64_emit([80, 11, vx], __th_1)))(st) if (vx >= 0) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([71, off, 11], __th_2))(xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st)))((xa_be_x64_op_xmm_id(vxloc) if al_truthy(v_var_p) else -1)))((xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr) if al_truthy(v_var_p) else None)))(al_eq(xa_air_v_op_tag(op), sym("var"))) if al_eq(rk, sym("fp")) else (lambda v_var_p: (lambda vg: (xa_be_x64_emit([71, off, vg], st) if (vg >= 0) else (lambda imm32: (xa_be_x64_emit([150, off, imm32], st) if (not (imm32 is None)) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([71, off, 11], __th_2))(xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st)))(xa_be_x64_const_i32_if_ok(op, None, data_map))))((xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr)) if al_truthy(v_var_p) else -1)))(al_eq(xa_air_v_op_tag(op), sym("var")))))
        return xa_be_x64_store_extra_call_args_loop(tail(extras), t0, tmp0, loc_map, vmap, fr, data_map, st1)

# Materialize immediate GPR and XMM call arguments after register-to-register parcopies complete.
def xa_be_x64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, st):
    if (imm_regs is None):
        return st
    else:
        it = head(imm_regs)
        rname = head(it)
        op = tail(it)
        gid = xa_be_x64_gpr_id(rname)
        if (gid >= 0):
            return xa_be_x64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_x64_load_const_reg(op, gid, None, data_map, st))
        else:
            xid = xa_be_x64_xmm_id(rname)
            return xa_be_x64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_x64_load_op_xmm(op, xid, loc_map, vmap, fr, data_map, st))

# Set up all arguments for a fixed-arity direct call: overflow args to gs:[512..],
# cycle-free register parcopy into rdi..r9 / xmm0..xmm7, then immediate loads.
def xa_be_x64_emit_fixed_args_setup(args, extra_pairs, valtbl, loc_map, vmap, fr, data_map, st):
    sp = xa_be_x64_split_call_args(args, 0, 0, 0, vmap, valtbl, loc_map, None, None, None)
    reg_pairs = xa_append_fast(nth(0, sp), extra_pairs)
    imm_regs = nth(1, sp)
    extras = nth(2, sp)
    n_qwords = nth(3, sp)
    st1 = xa_be_x64_store_extra_call_args(extras, n_qwords, loc_map, vmap, fr, data_map, st)
    movs = (None if (reg_pairs is None) else xa_air_ra_resolve_parcopy(reg_pairs, "r11"))
    if (pairp(movs) and al_eq(head(movs), sym("err"))):
        raise RuntimeError(("Call parcopy error: " + nth(1, movs)))
    else:
        __th_1 = st1
        __th_2 = xa_be_x64_emit_parcopy_movs(movs, fr, __th_1)
        return xa_be_x64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, __th_2)

# Receive 1 or multiple return values into dsts
# Map multi-value return index 0..3 to its x86-64 return GPR (rax, rdx, rcx, r8).
def xa_be_x64_mv_reg_for_idx(i):
    match i:
        case 0:
            return "rax"
        case 1:
            return "rdx"
        case 2:
            return "rcx"
        case 3:
            return "r8"
        case _:
            return None

# Fill live excess multi-value destination slots with tagged nil when a callee returned a single value.
def xa_be_x64_emit_recv_fill_nil_xlocs(xlocs, lives, st):
    if ((xlocs is None) or (lives is None)):
        return st
    else:
        return xa_be_x64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(lives), (xa_be_x64_store_const_xloc(head(xlocs), [sym("imm-nil")], None, None, st) if al_truthy(head(lives)) else st))

# Build parallel-copy pairs moving secondary return values (rdx, rcx, r8) into live destinations.
def xa_be_x64_mv_build_parcopy_123(raw_locs, lives, idx, acc):
    if ((raw_locs is None) or (lives is None) or (idx >= 4)):
        return reverse(acc)
    elif al_truthy(head(lives)):
        return xa_be_x64_mv_build_parcopy_123(tail(raw_locs), tail(lives), al_wrap((idx + 1)), cons(cons(head(raw_locs), xa_be_x64_mv_reg_for_idx(idx)), acc))
    else:
        return xa_be_x64_mv_build_parcopy_123(tail(raw_locs), tail(lives), al_wrap((idx + 1)), acc)

# Bounds-check multi-value return index >=4 against the 4-qword thread-context mv-roots area (TC 232..263).
def xa_be_x64_mv_off_ok_p(idx):
    return (al_wrap((232 + al_wrap((8 * al_wrap((idx - 4)))))) < 264)

# Verify FP/SIMD return count fits within the 8 XMM return registers (xmm0..xmm7).
def xa_be_x64_fp_ret_count_ok_p(n):
    return (n <= 8)

# Receive multi-value return slots 4..7 from gs:[232..256], clamping missing values to nil via mv-count.
def xa_be_x64_emit_recv_mv_extra_4plus(xlocs, lives, idx, fr, st):
    if ((xlocs is None) or (lives is None)):
        return st
    elif (not al_truthy(xa_be_x64_mv_off_ok_p(idx))):
        raise RuntimeError(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    elif (not al_truthy(head(lives))):
        return xa_be_x64_emit_recv_mv_extra_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st)
    else:
        xloc = head(xlocs)
        tmp1 = xa_be_x64_fr_tmp1(fr)
        gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))))
        lnil_r = xa_be_x64_new_lbl(".Lmv4n_", st)
        lnil = head(lnil_r)
        ldone_r = xa_be_x64_new_lbl(".Lmv4d_", tail(lnil_r))
        ldone = head(ldone_r)
        st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([5, "le", lnil], __th_3))(xa_be_x64_emit([10, 11, idx], __th_2)))(xa_be_x64_emit([2, 11, 5, tmp1], __th_1)))(tail(ldone_r))
        st2 = (xa_be_x64_emit([70, tail(xloc), gs_off], st1) if al_eq(head(xloc), sym("gpr")) else (lambda __th_1: (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([70, 11, gs_off], __th_1)))(st1))
        st3 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([0, ldone], __th_4))(xa_be_x64_store_const_xloc(xloc, [sym("imm-nil")], None, None, __th_3)))(xa_be_x64_emit([0, lnil], __th_2)))(xa_be_x64_emit([7, ldone], __th_1)))(st2)
        return xa_be_x64_emit_recv_mv_extra_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st3)

# Advance past the first n elements of a list (used to slice return destinations 4+).
def xa_be_x64_drop_first_n(xs, n):
    if ((xs is None) or (n <= 0)):
        return xs
    else:
        return xa_be_x64_drop_first_n(tail(xs), al_wrap((n - 1)))

# Cycle-free multi-value GPR receiver (shared by call return & catch handler entry!):
# Expects raw RA locations (`ra-locs`), resolved x64 locations (`xlocs`), and `live-flags` (len >= 2).
def xa_be_x64_emit_mv_gpr_recv_core(ra_locs, xlocs, live_flags, fr, skip_clear_marker_p, st):
    n = xa_list_len(xlocs)
    lsng_r = xa_be_x64_new_lbl(".Lmvsng_", st)
    lsng = head(lsng_r)
    ldone_r = xa_be_x64_new_lbl(".Lmvdon_", tail(lsng_r))
    ldone = head(ldone_r)
    xloc0 = head(xlocs)
    live0 = head(live_flags)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    pairs123 = xa_be_x64_mv_build_parcopy_123(tail(ra_locs), tail(live_flags), 1, None)
    movs123 = (None if (pairs123 is None) else xa_air_ra_resolve_parcopy(pairs123, "r11"))
    st0 = tail(ldone_r)
    st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: xa_be_x64_emit([76, "le", 2, 0], __th_9))(xa_be_x64_emit([10, 11, 1], __th_8)))(xa_be_x64_emit([4, 0, 7], __th_7)))(xa_be_x64_emit([3, 5, tmp1, 11], __th_6)))(xa_be_x64_emit([70, 11, 216], __th_5)))(xa_be_x64_emit([3, 5, tmp0, 0], __th_4)))(xa_be_x64_emit([5, "ne", lsng], __th_3)))(xa_be_x64_emit([22, 11, 4], __th_2)))(xa_be_x64_emit([70, 11, 224], __th_1)))(st0)
    st2 = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([76, "le", 1, 0], __th_2))(xa_be_x64_emit([10, 11, 2], __th_1)))(st1) if (n >= 3) else st1)
    st3 = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([76, "le", 8, 0], __th_2))(xa_be_x64_emit([10, 11, 3], __th_1)))(st2) if (n >= 4) else st2)
    st4 = (raise_err(("MV recv parcopy error: " + nth(1, movs123))) if (pairp(movs123) and al_eq(head(movs123), sym("err"))) else xa_be_x64_emit_parcopy_movs(movs123, fr, st3))
    rest4 = xa_be_x64_drop_first_n(xlocs, 4)
    rest4_l = xa_be_x64_drop_first_n(live_flags, 4)
    st4b = xa_be_x64_emit_recv_mv_extra_4plus(rest4, rest4_l, 4, fr, st4)
    st4c = ((lambda __th_1: (lambda __th_2: xa_be_x64_store_gpr(xloc0, 11, __th_2))(xa_be_x64_emit([2, 11, 5, tmp0], __th_1)))(st4b) if al_truthy(live0) else st4b)
    st4d = (lambda __th_1: (lambda __th_2: xa_be_x64_emit([0, lsng], __th_2))(xa_be_x64_emit([7, ldone], __th_1)))(st4c)
    st4e = (xa_be_x64_store_gpr(xloc0, 0, st4d) if al_truthy(live0) else st4d)
    st5 = (lambda __th_1: (lambda __th_2: xa_be_x64_emit([0, ldone], __th_2))(xa_be_x64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(live_flags), __th_1)))(st4e)
    if al_truthy(skip_clear_marker_p):
        return st5
    else:
        __th_1 = st5
        __th_2 = xa_be_x64_emit([4, 11, 0], __th_1)
        return xa_be_x64_emit([71, 224, 11], __th_2)

# Check whether a named AIR vreg has a live RA interval (used to skip storing dead results).
def xa_be_x64_vname_live_p(vname, vmap, live_m):
    vid = xa_sb_get_val(vname, vmap)
    return (xa_sb_has_p(vid, live_m) if (not (vid is None)) else None)

# Partition call return destinations into GPR return lanes and xmm0..xmm7 FP/SIMD parcopy pairs.
def xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, fidx, gpr_ra, gpr_xl, gpr_live, fp_pairs):
    if (dsts is None):
        return [reverse(gpr_ra), reverse(gpr_xl), reverse(gpr_live), reverse(fp_pairs)]
    else:
        d = head(dsts)
        dname = xa_air_v_dst_name(d)
        dty = xa_air_v_dst_type(d)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(dty))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        vid = xa_sb_get_val(dname, vmap)
        live_p = xa_sb_has_p(vid, xa_be_x64_fr_live_m(fr))
        loc0 = xa_sb_get_val(vid, loc_map)
        loc = ([sym("simd-slot"), nth(1, loc0)] if (al_eq(rk, sym("simd")) and al_truthy(xa_air_ra_raw_slot_p(loc0))) else loc0)
        tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"]
        if al_truthy(fp_or_simd):
            if (not al_truthy(xa_be_x64_fp_ret_count_ok_p(al_wrap((fidx + 1))))):
                raise RuntimeError(("x64 recv FP overflow: max 8 FP/SIMD return regs, got idx " + str(fidx)))
            else:
                np = (cons(cons(loc, nth(fidx, tfp)), fp_pairs) if al_truthy(live_p) else fp_pairs)
                return xa_be_x64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, al_wrap((fidx + 1)), gpr_ra, gpr_xl, gpr_live, np)
        else:
            return xa_be_x64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, fidx, cons(loc, gpr_ra), cons(xa_be_x64_resolve_loc(loc, fr), gpr_xl), cons(live_p, gpr_live), fp_pairs)

# Lower single- or multi-value call return reception across both XMM and GPR/TC return lanes.
def xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st):
    if (dsts is None):
        return st
    else:
        sp = xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, 0, None, None, None, None)
        gpr_ra = nth(0, sp)
        gpr_xl = nth(1, sp)
        gpr_live = nth(2, sp)
        fp_pairs = nth(3, sp)
        fp_movs = (None if (fp_pairs is None) else xa_air_ra_resolve_parcopy(fp_pairs, "r11"))
        st1 = (raise_err(("Recv FP parcopy error: " + nth(1, fp_movs))) if (pairp(fp_movs) and al_eq(head(fp_movs), sym("err"))) else xa_be_x64_emit_parcopy_movs(fp_movs, fr, st))
        ng = xa_list_len(gpr_xl)
        if (ng == 0):
            return st1
        elif (ng == 1):
            if al_truthy(head(gpr_live)):
                return xa_be_x64_store_gpr(head(gpr_xl), 0, st1)
            else:
                return st1
        else:
            return xa_be_x64_emit_mv_gpr_recv_core(gpr_ra, gpr_xl, gpr_live, fr, None, st1)

# Return true when all closure-call arguments are GPR/val (eligible for the inline direct-call fast path).
def xa_be_x64_args_all_gpr_p(args, valtbl):
    if (args is None):
        return True
    else:
        oty = xa_air_v_op_type(head(args), valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (oty is None) else oty)))
        if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            return None
        else:
            return xa_be_x64_args_all_gpr_p(tail(args), valtbl)

# Lower call.clo / h.mv.call: inline tag-4 + arity check with direct indirect call for <=6 GPR args,
# falling back to GC-staged argv + rt_call_clo for variadic, mismatched, or multi-value calls.
def xa_be_x64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st):
    op_clo = head(args)
    cargs = tail(args)
    argc = xa_list_len(cargs)
    if ((argc <= 6) and (xa_list_len(dsts) <= 1) and al_truthy(xa_be_x64_args_all_gpr_p(cargs, valtbl))):
        lslow_r = xa_be_x64_new_lbl(".Lccslw_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_x64_new_lbl(".Lccdn_", tail(lslow_r))
        ldone = head(ldone_r)
        st0 = tail(ldone_r)
        st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: xa_be_x64_emit([5, "ne", lslow], __th_8))(xa_be_x64_emit([10, 11, argc], __th_7)))(xa_be_x64_emit([2, 11, 11, 12], __th_6)))(xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_5)))(xa_be_x64_emit([5, "ne", lslow], __th_4)))(xa_be_x64_emit([10, 11, 4], __th_3)))(xa_be_x64_emit([31, 11, 7], __th_2)))(xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st0)
        clo_pair = ([cons("r10", xa_sb_get_val(xa_sb_get_val(xa_air_v_op_arg1(op_clo), vmap), loc_map))] if al_eq(xa_air_v_op_tag(op_clo), sym("var")) else None)
        st2 = xa_be_x64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1)
        st3 = (st2 if al_eq(xa_air_v_op_tag(op_clo), sym("var")) else xa_be_x64_load_op_gpr(op_clo, 10, loc_map, vmap, fr, None, data_map, st2))
        st4 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([0, ldone], __th_3))(xa_be_x64_emit([59, 11], __th_2)))(xa_be_x64_emit([2, 11, 10, 4], __th_1)))(st3)
        st5a = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, [cons([0, lslow], nth(1, st4)), nth(0, st4), nth(2, st4)])
        st5b = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_x64_emit([7, ldone], __th_6))(xa_be_x64_scrub_stage_slots(argc, fr, __th_5)))(xa_be_x64_emit([9, "rt_call_clo"], __th_4)))(xa_be_x64_emit(([4, 2, 0] if (argc == 0) else [14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_3)))(xa_be_x64_emit([4, 6, argc], __th_2)))(xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, __th_1)))(st5a)
        st5 = [nth(1, st5b), nth(0, st5b), nth(2, st5b)]
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st5)
    else:
        st0 = (xa_be_x64_emit([150, 224, 0], st) if (xa_list_len(dsts) > 1) else st)
        st1 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0)
        st2 = xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, st1)
        __th_1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([9, "rt_call_clo"], __th_3))(xa_be_x64_emit(([4, 2, 0] if (argc == 0) else [14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_2)))(xa_be_x64_emit([4, 6, argc], __th_1)))(st2)
        __th_2 = xa_be_x64_scrub_stage_slots(argc, fr, __th_1)
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)

# Lower call.rt using either GC-staged (argc, argv) for variadic runtime entries or fixed SysV setup.
def xa_be_x64_emit_call_rt(dsts, args, loc_map, vmap, fr, valtbl, data_map, st):
    rt_name = xa_air_v_callee_name(args)
    cargs = tail(args)
    var_p = xa_be_x64_rt_variadic_p(rt_name)
    st0 = (xa_be_x64_emit([150, 224, 0], st) if (xa_list_len(dsts) > 1) else st)
    if al_truthy(var_p):
        argc = xa_list_len(cargs)
        st1 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0)
        __th_1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([9, rt_name], __th_3))(xa_be_x64_emit(([4, 6, 0] if (argc == 0) else [14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_2)))(xa_be_x64_emit([4, 7, argc], __th_1)))(st1)
        __th_2 = xa_be_x64_scrub_stage_slots(argc, fr, __th_1)
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)
    else:
        st1 = (lambda __th_1: (lambda __th_2: xa_be_x64_emit([9, rt_name], __th_2))(xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1)))(st0)
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st1)

# Write tagged nil into RA-scheduled dead GC slots before arena exit so stale arena pointers are not evacuated.
def xa_be_x64_emit_scrub_list(locs, fr, st):
    if (locs is None):
        return st
    else:
        xloc = xa_be_x64_resolve_loc(head(locs), fr)
        return xa_be_x64_emit_scrub_list(tail(locs), fr, xa_be_x64_store_const_xloc(xloc, [sym("imm-nil")], None, None, st))

# Look up the list of GC locations to scrub at a given arena-exit instruction position.
def xa_be_x64_find_scrub_locs(ae_pos, plan):
    if (plan is None):
        return None
    elif (nth(0, head(plan)) == ae_pos):
        return nth(1, head(plan))
    else:
        return xa_be_x64_find_scrub_locs(ae_pos, tail(plan))

# Copy evacuated multi-value results out of GC staging slots into h.arena.exit destinations.
def xa_be_x64_move_stage_to_dsts(dsts, idx, argc, fr, loc_map, vmap, st):
    if (dsts is None):
        return st
    else:
        d = head(dsts)
        xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(d), loc_map, vmap, fr)
        st1 = (xa_be_x64_mov_xloc(xloc, cons(sym("mem"), xa_be_x64_stage_slot_off(fr, idx)), fr, st) if (idx < argc) else xa_be_x64_store_const_xloc(xloc, [sym("imm-nil")], None, None, st))
        return xa_be_x64_move_stage_to_dsts(tail(dsts), al_wrap((idx + 1)), argc, fr, loc_map, vmap, st1)

# Lower h.arena.exit: scrub dead arena refs and call rt_arena_exit (single) or stage + rt_arena_exit_mv (multi).
def xa_be_x64_emit_arena_exit(dsts, args, ipos, ra_res, loc_map, vmap, fr, data_map, st):
    nd = xa_list_len(dsts)
    slocs = xa_be_x64_find_scrub_locs(ipos, xa_air_ra_res_scrub_plan(ra_res))
    if (nd <= 1):
        st1 = (xa_be_x64_load_op_gpr(head(args), 7, loc_map, vmap, fr, None, data_map, st) if pairp(args) else xa_be_x64_emit([4, 7, 7], st))
        st2 = xa_be_x64_emit_scrub_list(slocs, fr, st1)
        st3 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([9, "rt_arena_exit"], __th_3))(xa_be_x64_emit([71, 224, 11], __th_2)))(xa_be_x64_emit([4, 11, 0], __th_1)))(st2)
        if (nd == 1):
            return xa_be_x64_store_gpr(xa_be_x64_vreg_loc(xa_air_v_dst_name(head(dsts)), loc_map, vmap, fr), 0, st3)
        else:
            return st3
    else:
        argc = xa_list_len(args)
        __th_1 = st
        __th_2 = xa_be_x64_stage_args_loop(args, 0, xa_be_x64_fr_stage_start(fr), loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_x64_emit_scrub_list(slocs, fr, __th_2)
        __th_4 = xa_be_x64_emit([9, "rt_arena_exit_mv"], __th_3)
        __th_5 = xa_be_x64_move_stage_to_dsts(dsts, 0, argc, fr, loc_map, vmap, __th_4)
        return xa_be_x64_scrub_stage_slots(argc, fr, __th_5)

# Lower h.catch.enter: push a 32-byte catch frame (prev, rbp, rsp, handler-rip) onto the
# thread-context catch stack (gs:[208]) with overflow trap to rt_err_catch_depth.
def xa_be_x64_emit_catch_enter(args, blk_lbl_map, bmap, st):
    bref = head(args)
    hbid = xa_sb_get_val(xa_air_v_op_arg1(bref), bmap)
    hlbl = xa_sb_get_val(hbid, blk_lbl_map)
    lz_r = xa_be_x64_new_lbl(".Lctz_", st)
    lzer = head(lz_r)
    lp_r = xa_be_x64_new_lbl(".Lctp_", tail(lz_r))
    lpush = head(lp_r)
    le_r = xa_be_x64_new_lbl(".Lcte_", tail(lp_r))
    lerr = head(le_r)
    __th_1 = tail(le_r)
    __th_2 = xa_be_x64_emit([70, 1, 208], __th_1)
    __th_3 = xa_be_x64_emit([10, 1, 0], __th_2)
    __th_4 = xa_be_x64_emit([5, "e", lzer], __th_3)
    __th_5 = xa_be_x64_emit([14, 2, 1, 32], __th_4)
    __th_6 = xa_be_x64_emit([70, 0, 0], __th_5)
    __th_7 = xa_be_x64_emit([11, 0, 63392], __th_6)
    __th_8 = xa_be_x64_emit([22, 2, 0], __th_7)
    __th_9 = xa_be_x64_emit([5, "ae", lerr], __th_8)
    __th_10 = xa_be_x64_emit_cold([0, lerr], __th_9)
    __th_11 = xa_be_x64_emit_cold([9, "rt_err_catch_depth"], __th_10)
    __th_12 = xa_be_x64_emit_cold([75], __th_11)
    __th_13 = xa_be_x64_emit([7, lpush], __th_12)
    __th_14 = xa_be_x64_emit([0, lzer], __th_13)
    __th_15 = xa_be_x64_emit([70, 2, 0], __th_14)
    __th_16 = xa_be_x64_emit([11, 2, 8704], __th_15)
    __th_17 = xa_be_x64_emit([0, lpush], __th_16)
    __th_18 = xa_be_x64_emit([3, 2, 0, 1], __th_17)
    __th_19 = xa_be_x64_emit([3, 2, 8, 5], __th_18)
    __th_20 = xa_be_x64_emit([3, 2, 16, 4], __th_19)
    __th_21 = xa_be_x64_emit([15, 0, hlbl], __th_20)
    __th_22 = xa_be_x64_emit([3, 2, 24, 0], __th_21)
    return xa_be_x64_emit([71, 208, 2], __th_22)

# Lower l.clz via `bsr` + `xor 63` with an explicit zero branch returning 64 (baseline x86-64, no LZCNT required).
def xa_be_x64_emit_clz_clean(dst_xloc, op_a, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    r_d = (dg if (dg >= 0) else 11)
    lzero_r = xa_be_x64_new_lbl(".Lclz0_", st)
    lzero = head(lzero_r)
    ldn_r = xa_be_x64_new_lbl(".Lclzd_", tail(lzero_r))
    ldn = head(ldn_r)
    __th_1 = tail(ldn_r)
    __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1)
    __th_3 = xa_be_x64_emit([28, 11, 11], __th_2)
    __th_4 = xa_be_x64_emit([5, "e", lzero], __th_3)
    __th_5 = xa_be_x64_emit([139, r_d, 11], __th_4)
    __th_6 = xa_be_x64_emit([33, r_d, 63], __th_5)
    __th_7 = xa_be_x64_emit([7, ldn], __th_6)
    __th_8 = xa_be_x64_emit([0, lzero], __th_7)
    __th_9 = xa_be_x64_emit([4, r_d, 64], __th_8)
    __th_10 = xa_be_x64_emit([0, ldn], __th_9)
    return xa_be_x64_store_gpr(dst_xloc, r_d, __th_10)

# Load an operand into an XMM register, narrowing f64 immediates to f32 via cvtsd2ss when ety is "f32".
def xa_be_x64_load_op_xmm_typed(op, ety, xreg, loc_map, vmap, fr, data_map, st):
    st1 = xa_be_x64_load_op_xmm(op, xreg, loc_map, vmap, fr, data_map, st)
    if ((ety == "f32") and (not al_eq(xa_air_v_op_tag(op), sym("var")))):
        return xa_be_x64_emit([117, xreg, xreg], st1)
    else:
        return st1

# Float/SIMD binary op helper on XMM (dst = a op b; `f32-cvt-p` promotes f32->f64->op->f32; `simd16-p` uses 128b save/restore)
def xa_be_x64_emit_xmm_binop_ex(xx_op, dst_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, ety, f32_cvt_p, simd16_p):
    dx = xa_be_x64_op_xmm_id(dst_xloc)
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_eq(xa_air_v_op_tag(op_a), sym("var")) else None)
    bx = (xa_be_x64_op_xmm_id(b_xloc) if al_truthy(b_var_p) else -1)
    ax = (-1 if (a_xloc is None) else xa_be_x64_op_xmm_id(a_xloc))
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    ld_op = (97 if (al_truthy(simd16_p) or al_truthy(xa_be_x64_fr_has_simd(fr))) else 95)
    st_op = (98 if (al_truthy(simd16_p) or al_truthy(xa_be_x64_fr_has_simd(fr))) else 96)
    imm_b_f32 = ((ety == "f32") and (not al_truthy(b_var_p)))
    r_d = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(([bx] if (bx >= 0) else None)))
    st0 = (xa_be_x64_emit([st_op, 5, tmp0, r_d], st) if (dx < 0) else st)
    if (al_truthy(f32_cvt_p) or al_truthy(imm_b_f32) or ((bx >= 0) and (bx == r_d) and (not (a_xloc == b_xloc)))):
        t1 = xa_be_x64_pick_xmm_temp([r_d, (ax if (ax >= 0) else -1), (bx if (bx >= 0) else -1)])
        s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_load_op_xmm_typed(op_a, ety, r_d, loc_map, vmap, fr, data_map, __th_3))(xa_be_x64_load_op_xmm_typed(op_b, ety, t1, loc_map, vmap, fr, data_map, __th_2)))(xa_be_x64_emit([st_op, 5, tmp1, t1], __th_1)))(st0)
        s2 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([117, r_d, r_d], __th_4))(xa_be_x64_emit([xx_op, r_d, t1], __th_3)))(xa_be_x64_emit([116, t1, t1], __th_2)))(xa_be_x64_emit([116, r_d, r_d], __th_1)))(s1) if al_truthy(f32_cvt_p) else xa_be_x64_emit([xx_op, r_d, t1], s1))
        s3 = (lambda __th_1: (lambda __th_2: xa_be_x64_store_xmm(dst_xloc, r_d, fr, __th_2))(xa_be_x64_emit([ld_op, t1, 5, tmp1], __th_1)))(s2)
        if (dx < 0):
            return xa_be_x64_emit([ld_op, r_d, 5, tmp0], s3)
        else:
            return s3
    else:
        st1 = xa_be_x64_load_op_xmm_typed(op_a, ety, r_d, loc_map, vmap, fr, data_map, st0)
        st2 = (xa_be_x64_emit([xx_op, r_d, bx], st1) if (bx >= 0) else (lambda t1: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([ld_op, t1, 5, tmp1], __th_4))(xa_be_x64_emit([xx_op, r_d, t1], __th_3)))(xa_be_x64_load_op_xmm_typed(op_b, ety, t1, loc_map, vmap, fr, data_map, __th_2)))(xa_be_x64_emit([st_op, 5, tmp1, t1], __th_1)))(st1))(xa_be_x64_pick_xmm_temp([r_d])))
        st3 = xa_be_x64_store_xmm(dst_xloc, r_d, fr, st2)
        if (dx < 0):
            return xa_be_x64_emit([ld_op, r_d, 5, tmp0], st3)
        else:
            return st3

# Emit `ucomisd` (promoting f32 operands via cvtss2sd and swapping operands for lt/le/ugt/uge)
# without clobbering live XMM vregs, returning the normalized predicate.
def xa_be_x64_emit_fcmp_flags(args, valtbl, loc_map, vmap, fr, data_map, st):
    has_pred = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
    pred0 = (string_downcase(xa_air_v_op_arg1(head(args))) if al_truthy(has_pred) else "eq")
    pred = ("eq" if (pred0 == "==") else ("une" if (pred0 == "!=") else ("olt" if (pred0 == "<") else ("ole" if (pred0 == "<=") else ("ogt" if (pred0 == ">") else ("oge" if (pred0 == ">=") else pred0))))))
    rem = (tail(args) if al_truthy(has_pred) else args)
    op_a = nth(0, rem)
    op_b = nth(1, rem)
    f32_p = al_or(xa_air_v_type_is_p(xa_air_v_op_type(op_a, valtbl), "f32"), lambda: xa_air_v_type_is_p(xa_air_v_op_type(op_b, valtbl), "f32"))
    swap_p = ((pred == "olt") or ((pred == "lt") or ((pred == "ole") or ((pred == "le") or ((pred == "ugt") or (pred == "uge"))))))
    lhs = (op_b if al_truthy(swap_p) else op_a)
    rhs = (op_a if al_truthy(swap_p) else op_b)
    lx = (xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(lhs), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(lhs), sym("var")) else -1)
    rx = (xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(rhs), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(rhs), sym("var")) else -1)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    need_tl = (f32_p if al_truthy(f32_p) else (lx < 0))
    need_tr = (f32_p if al_truthy(f32_p) else (rx < 0))
    tl = (lx if (not al_truthy(need_tl)) else xa_be_x64_pick_xmm_temp(([rx] if (rx >= 0) else None)))
    tr = (rx if (not al_truthy(need_tr)) else xa_be_x64_pick_xmm_temp([tl, (lx if (lx >= 0) else -1)]))
    s0 = ((lambda __th_1: (lambda __th_2: xa_be_x64_load_op_xmm_typed(lhs, ("f32" if al_truthy(f32_p) else "f64"), tl, loc_map, vmap, fr, data_map, __th_2))(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tl), __th_1)))(st) if al_truthy(need_tl) else st)
    s0b = (xa_be_x64_emit([116, tl, tl], s0) if al_truthy(f32_p) else s0)
    s1 = ((lambda __th_1: (lambda __th_2: xa_be_x64_load_op_xmm_typed(rhs, ("f32" if al_truthy(f32_p) else "f64"), tr, loc_map, vmap, fr, data_map, __th_2))(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, tr), __th_1)))(s0b) if al_truthy(need_tr) else s0b)
    s1b = (xa_be_x64_emit([116, tr, tr], s1) if al_truthy(f32_p) else s1)
    s2 = xa_be_x64_emit([91, tl, tr], s1b)
    s3 = (xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tr, 5, tmp1), s2) if al_truthy(need_tr) else s2)
    s4 = (xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tl, 5, tmp0), s3) if al_truthy(need_tl) else s3)
    return cons(pred, s4)

# Materialize an IEEE-754 floating-point comparison (ordered/unordered NaN semantics) to 0/1 in a GPR.
def xa_be_x64_emit_fcmp(dst_xloc, args, valtbl, loc_map, vmap, fr, data_map, st):
    res = xa_be_x64_emit_fcmp_flags(args, valtbl, loc_map, vmap, fr, data_map, st)
    pred = head(res)
    s4 = tail(res)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    t0 = (xa_be_x64_pick_gpr_temp(None) if (dg < 0) else -1)
    rd2 = (dg if (dg >= 0) else t0)
    s5 = (xa_be_x64_emit([3, 5, tmp0, rd2], s4) if (dg < 0) else s4)
    s6 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([76, "b", rd2, 11], __th_4))(xa_be_x64_emit([4, 11, 0], __th_3)))(xa_be_x64_emit([141, rd2], __th_2)))(xa_be_x64_emit([140, "e", rd2], __th_1)))(s5) if ((pred == "oeq") or (pred == "eq")) else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([141, rd2], __th_2))(xa_be_x64_emit([140, "e", rd2], __th_1)))(s5) if (pred == "ueq") else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([141, rd2], __th_2))(xa_be_x64_emit([140, "ne", rd2], __th_1)))(s5) if (pred == "one") else ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([76, "b", rd2, 11], __th_4))(xa_be_x64_emit([4, 11, 1], __th_3)))(xa_be_x64_emit([141, rd2], __th_2)))(xa_be_x64_emit([140, "ne", rd2], __th_1)))(s5) if ((pred == "une") or (pred == "ne")) else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([141, rd2], __th_2))(xa_be_x64_emit([140, "b", rd2], __th_1)))(s5) if ((pred == "ult") or (pred == "ugt")) else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([141, rd2], __th_2))(xa_be_x64_emit([140, "be", rd2], __th_1)))(s5) if ((pred == "ule") or (pred == "uge")) else ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([76, "ne", rd2, 11], __th_4))(xa_be_x64_emit([4, 11, 1], __th_3)))(xa_be_x64_emit([141, rd2], __th_2)))(xa_be_x64_emit([140, "ae", rd2], __th_1)))(s5) if (pred == "ord") else ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([76, "ne", rd2, 11], __th_4))(xa_be_x64_emit([4, 11, 0], __th_3)))(xa_be_x64_emit([141, rd2], __th_2)))(xa_be_x64_emit([140, "b", rd2], __th_1)))(s5) if (pred == "uno") else (lambda cc: (lambda __th_1: (lambda __th_2: xa_be_x64_emit([141, rd2], __th_2))(xa_be_x64_emit([140, cc, rd2], __th_1)))(s5))(("ae" if ((pred == "ole") or (pred == "le") or (pred == "oge") or (pred == "ge")) else "a"))))))))))
    if (dg >= 0):
        return s6
    else:
        __th_1 = s6
        __th_2 = xa_be_x64_store_gpr(dst_xloc, rd2, __th_1)
        return xa_be_x64_emit([2, rd2, 5, tmp0], __th_2)

# Emit a runtime CPUID feature-bit probe (preserving rbx, checking max leaf and optional
# OSXSAVE/XGETBV YMM state) returning 0/1.
def xa_be_x64_emit_cpuid_bit(leaf, subleaf, reg_id, mask, need_xgetbv, d0_xloc, fr, st):
    tmp0 = xa_be_x64_fr_tmp0(fr)
    lfail_r = xa_be_x64_new_lbl(".Lcpf_", st)
    lfail = head(lfail_r)
    ldone_r = xa_be_x64_new_lbl(".Lcpd_", tail(lfail_r))
    ldone = head(ldone_r)
    is_ext = (leaf >= 2147483648)
    st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_x64_emit([5, "b", lfail], __th_6))(xa_be_x64_emit([22, 0, 11], __th_5)))(xa_be_x64_emit([4, 11, leaf], __th_4)))(xa_be_x64_emit([103], __th_3)))(xa_be_x64_emit([4, 0, (2147483648 if al_truthy(is_ext) else 0)], __th_2)))(xa_be_x64_emit([3, 5, tmp0, 3], __th_1)))(tail(ldone_r))
    st2 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: xa_be_x64_emit([5, "ne", lfail], __th_10))(xa_be_x64_emit([10, 0, 6], __th_9)))(xa_be_x64_emit([31, 0, 6], __th_8)))(xa_be_x64_emit([104], __th_7)))(xa_be_x64_emit([27, 1, 1], __th_6)))(xa_be_x64_emit([5, "ne", lfail], __th_5)))(xa_be_x64_emit([10, 1, 402653184], __th_4)))(xa_be_x64_emit([31, 1, 402653184], __th_3)))(xa_be_x64_emit([103], __th_2)))(xa_be_x64_emit([4, 0, 1], __th_1)))(st1) if al_truthy(need_xgetbv) else st1)
    st3 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: (lambda __th_12: xa_be_x64_emit([2, 3, 5, tmp0], __th_12))(xa_be_x64_emit([0, ldone], __th_11)))(xa_be_x64_emit([4, 11, 0], __th_10)))(xa_be_x64_emit([0, lfail], __th_9)))(xa_be_x64_emit([7, ldone], __th_8)))(xa_be_x64_emit([4, 11, 1], __th_7)))(xa_be_x64_emit([5, "e", lfail], __th_6)))(xa_be_x64_emit([28, reg_id, 11], __th_5)))(xa_be_x64_emit([4, 11, mask], __th_4)))(xa_be_x64_emit([103], __th_3)))(xa_be_x64_emit([4, 1, subleaf], __th_2)))(xa_be_x64_emit([4, 0, leaf], __th_1)))(st2)
    return xa_be_x64_store_gpr(d0_xloc, 11, st3)

# Lower l.cpu.has for named x86-64 ISA features (sse2, sse4.2, popcnt, fma, avx2, bmi1/tzcnt, bmi2, lzcnt).
def xa_be_x64_emit_cpu_has(d0_xloc, args, fr, st):
    a0 = (head(args) if pairp(args) else None)
    raw = (string_downcase(xa_air_v_op_arg1(a0)) if ((not (a0 is None)) and stringp(xa_air_v_op_arg1(a0))) else "")
    dg = xa_be_x64_op_gpr_id(d0_xloc)
    if (raw == "sse2"):
        return xa_be_x64_emit_cpuid_bit(1, 0, 2, 67108864, None, d0_xloc, fr, st)
    elif (raw == "sse4.2"):
        return xa_be_x64_emit_cpuid_bit(1, 0, 1, 1048576, None, d0_xloc, fr, st)
    elif (raw == "popcnt"):
        return xa_be_x64_emit_cpuid_bit(1, 0, 1, 8388608, None, d0_xloc, fr, st)
    elif (raw == "fma"):
        return xa_be_x64_emit_cpuid_bit(1, 0, 1, 4096, True, d0_xloc, fr, st)
    elif (raw == "avx2"):
        return xa_be_x64_emit_cpuid_bit(7, 0, 3, 32, True, d0_xloc, fr, st)
    elif ((raw == "bmi1") or (raw == "tzcnt")):
        return xa_be_x64_emit_cpuid_bit(7, 0, 3, 8, None, d0_xloc, fr, st)
    elif (raw == "bmi2"):
        return xa_be_x64_emit_cpuid_bit(7, 0, 3, 256, None, d0_xloc, fr, st)
    elif (raw == "lzcnt"):
        return xa_be_x64_emit_cpuid_bit(2147483649, 0, 1, 32, None, d0_xloc, fr, st)
    else:
        return xa_be_x64_store_const_xloc(d0_xloc, [sym("imm-i"), 0], None, None, st)

# Lower l.tc.load from a named thread-context `gs:` slot (direct displacement or indexed off `gs:[0]`).
def xa_be_x64_emit_tc_load(dst_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    sname = xa_air_v_tc_slot_name(head(rem))
    sinfo = xa_air_tc_slot_info(sname)
    off = nth(0, sinfo)
    has_idx = (xa_list_len(rem) >= 2)
    op_idx = (nth(1, rem) if al_truthy(has_idx) else None)
    idx_imm = ((xa_be_x64_i32_fits((off + (8 * xa_air_v_op_arg1(op_idx)))) if al_eq(xa_air_v_op_tag(op_idx), sym("imm-i")) else None) if al_truthy(has_idx) else None)
    eff_off = ((off + (8 * xa_air_v_op_arg1(op_idx))) if al_truthy(idx_imm) else off)
    if ((not al_truthy(has_idx)) or al_truthy(idx_imm)):
        if al_truthy(xa_air_v_float_type_p(d0_ty)):
            dx = xa_be_x64_op_xmm_id(dst_xloc)
            if (dx >= 0):
                __th_1 = st
                __th_2 = xa_be_x64_emit([70, 11, eff_off], __th_1)
                return xa_be_x64_emit([79, dx, 11], __th_2)
            else:
                __th_1 = st
                __th_2 = xa_be_x64_emit([70, 11, eff_off], __th_1)
                return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
        else:
            dg = xa_be_x64_op_gpr_id(dst_xloc)
            if (dg >= 0):
                return xa_be_x64_emit([70, dg, eff_off], st)
            else:
                __th_1 = st
                __th_2 = xa_be_x64_emit([70, 11, eff_off], __th_1)
                return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    else:
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        areg = xa_be_x64_pick_gpr_temp(([dg] if (dg >= 0) else None))
        t0 = xa_be_x64_pick_gpr_temp(([dg, areg] if (dg >= 0) else [areg]))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        tmp1 = xa_be_x64_fr_tmp1(fr)
        mty = ("f64" if al_truthy(xa_air_v_float_type_p(d0_ty)) else "i64")
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp0, areg], __th_1)
        __th_3 = xa_be_x64_emit([3, 5, tmp1, t0], __th_2)
        __th_4 = xa_be_x64_load_op_gpr(op_idx, areg, loc_map, vmap, fr, None, data_map, __th_3)
        __th_5 = xa_be_x64_emit([34, areg, 3], __th_4)
        __th_6 = xa_be_x64_emit([70, t0, 0], __th_5)
        __th_7 = xa_be_x64_emit([23, areg, t0], __th_6)
        __th_8 = xa_be_x64_emit([2, t0, 5, tmp1], __th_7)
        __th_9 = xa_be_x64_load_from_mem(dst_xloc, mty, areg, off, fr, __th_8)
        return xa_be_x64_emit([2, areg, 5, tmp0], __th_9)

def xa_be_x64_emit_tc_store_direct(off, op_v, loc_map, vmap, fr, data_map, st):
    v_var_p = al_eq(xa_air_v_op_tag(op_v), sym("var"))
    vxloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_v), loc_map, vmap, fr) if al_truthy(v_var_p) else None)
    vg = (xa_be_x64_op_gpr_id(vxloc) if al_truthy(v_var_p) else -1)
    vx = (xa_be_x64_op_xmm_id(vxloc) if al_truthy(v_var_p) else -1)
    if (vg >= 0):
        return xa_be_x64_emit([71, off, vg], st)
    elif (vx >= 0):
        __th_1 = st
        __th_2 = xa_be_x64_emit([80, 11, vx], __th_1)
        return xa_be_x64_emit([71, off, 11], __th_2)
    else:
        imm32 = xa_be_x64_const_i32_if_ok(op_v, None, data_map)
        if (not (imm32 is None)):
            return xa_be_x64_emit([150, off, imm32], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_v, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([71, off, 11], __th_2)

# Lower l.tc.store into a named thread-context `gs:` slot (2-arg direct or 3-arg indexed).
def xa_be_x64_emit_tc_store(args, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    sname = xa_air_v_tc_slot_name(head(rem))
    sinfo = xa_air_tc_slot_info(sname)
    off = nth(0, sinfo)
    nrem = xa_list_len(rem)
    if (nrem == 2):
        return xa_be_x64_emit_tc_store_direct(off, nth(1, rem), loc_map, vmap, fr, data_map, st)
    else:
        op_idx = nth(1, rem)
        op_v = nth(2, rem)
        idx_imm = (xa_be_x64_i32_fits((off + (8 * xa_air_v_op_arg1(op_idx)))) if al_eq(xa_air_v_op_tag(op_idx), sym("imm-i")) else None)
        vg = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_v), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_v), sym("var")) else -1)
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else "i64")
        if al_truthy(idx_imm):
            return xa_be_x64_emit_tc_store_direct((off + (8 * xa_air_v_op_arg1(op_idx))), op_v, loc_map, vmap, fr, data_map, st)
        else:
            areg = xa_be_x64_pick_gpr_temp(([vg] if (vg >= 0) else None))
            tmp0 = xa_be_x64_fr_tmp0(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([3, 5, tmp0, areg], __th_1)
            __th_3 = xa_be_x64_load_op_gpr(op_idx, areg, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_x64_emit([34, areg, 3], __th_3)
            __th_5 = xa_be_x64_emit([70, 11, 0], __th_4)
            __th_6 = xa_be_x64_emit([23, areg, 11], __th_5)
            __th_7 = xa_be_x64_store_to_mem(mty, areg, off, op_v, None, loc_map, vmap, fr, data_map, __th_6)
            return xa_be_x64_emit([2, areg, 5, tmp0], __th_7)

# Return the lane bitmask (0xff, 0xffff, or 0xffffffff) for sub-64-bit atomic emulation.
def xa_be_x64_sub64_mask(mty):
    if ((mty == "b1") or (mty == "i8")):
        return 255
    elif (mty == "i16"):
        return 65535
    else:
        return 4294967295

# Atomic CAS retry loop for <64b widths (i8, i16, i32, f32) mapped onto aligned 64-bit qword
def xa_be_x64_emit_sub64_atomic(kind, mty, dsts, args, loc_map, vmap, fr, data_map, st):
    op_base = nth(0, args)
    op_off = nth(1, args)
    is_cas = (kind == "cas")
    is_xadd = (kind == "xadd")
    is_store = (kind == "store")
    op_old = (nth(2, args) if al_truthy(is_cas) else None)
    op_val = (nth(3, args) if al_truthy(is_cas) else nth(2, args))
    mask = xa_be_x64_sub64_mask(mty)
    d0_xloc = (xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(0, dsts)), loc_map, vmap, fr) if pairp(dsts) else None)
    d1_xloc = (xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr) if (al_truthy(is_cas) and (xa_list_len(dsts) >= 2)) else None)
    d0g = (-1 if (d0_xloc is None) else xa_be_x64_op_gpr_id(d0_xloc))
    d1g = (-1 if (d1_xloc is None) else xa_be_x64_op_gpr_id(d1_xloc))
    save_rax = ((not (d0g == 0)) and (not (d1g == 0)))
    t0 = xa_be_x64_pick_gpr_temp([0, 1])
    t1 = xa_be_x64_pick_gpr_temp([0, 1, t0])
    t2 = xa_be_x64_pick_gpr_temp([0, 1, t0, t1])
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tmp2 = xa_be_x64_fr_tmp2(fr)
    tmp3 = xa_be_x64_fr_tmp3(fr)
    lloop_r = xa_be_x64_new_lbl(".Ls64lp_", st)
    lloop = head(lloop_r)
    lfail_r = xa_be_x64_new_lbl(".Ls64fl_", tail(lloop_r))
    lfail = head(lfail_r)
    ldone_r = xa_be_x64_new_lbl(".Ls64dn_", tail(lfail_r))
    ldone = head(ldone_r)
    s0 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([18, t2], __th_4))(xa_be_x64_emit([18, t1], __th_3)))(xa_be_x64_emit([18, t0], __th_2)))(xa_be_x64_emit([18, 1], __th_1)))(tail(ldone_r))
    s0b = (xa_be_x64_emit([18, 0], s0) if al_truthy(save_rax) else s0)
    s1 = (lambda __th_1: (lambda __th_2: xa_be_x64_emit([3, 5, tmp1, 11], __th_2))(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)))(s0b)
    s1b = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([3, 5, tmp3, 11], __th_2))(xa_be_x64_load_op_gpr(op_old, 11, loc_map, vmap, fr, None, data_map, __th_1)))(s1) if al_truthy(is_cas) else s1)
    s2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: xa_be_x64_emit([2, t1, 5, tmp1], __th_11))(xa_be_x64_emit([3, 5, tmp0, 11], __th_10)))(xa_be_x64_emit([62, 11], __th_9)))(xa_be_x64_emit([57, 11], __th_8)))(xa_be_x64_emit([4, 11, mask], __th_7)))(xa_be_x64_emit([31, t0, -8], __th_6)))(xa_be_x64_emit([1, t0, 11], __th_5)))(xa_be_x64_emit([34, 1, 3], __th_4)))(xa_be_x64_emit([31, 1, 7], __th_3)))(xa_be_x64_emit([1, 1, 11], __th_2)))(xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1)))(s1b)
    s2b = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([141, t1], __th_3))(xa_be_x64_emit([140, "ne", t1], __th_2)))(xa_be_x64_emit([28, t1, t1], __th_1)))(s2) if (mty == "b1") else (xa_be_x64_emit([31, t1, 255], s2) if (mty == "i8") else (xa_be_x64_emit([31, t1, 65535], s2) if (mty == "i16") else xa_be_x64_emit([56, t1, t1], s2))))
    s3 = ((lambda st_o: ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([141, t2], __th_3))(xa_be_x64_emit([140, "ne", t2], __th_2)))(xa_be_x64_emit([28, t2, t2], __th_1)))(st_o) if (mty == "b1") else (xa_be_x64_emit([31, t2, 255], st_o) if (mty == "i8") else (xa_be_x64_emit([31, t2, 65535], st_o) if (mty == "i16") else xa_be_x64_emit([56, t2, t2], st_o)))))(xa_be_x64_emit([2, t2, 5, tmp3], s2b)) if al_truthy(is_cas) else s2b)
    s4 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([58, 0], __th_4))(xa_be_x64_emit([3, 5, tmp1, 0], __th_3)))(xa_be_x64_emit([0, lloop], __th_2)))(xa_be_x64_emit([2, 0, t0, 0], __th_1)))(s3)
    s4b = ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([141, 0], __th_4))(xa_be_x64_emit([140, "ne", 0], __th_3)))(xa_be_x64_emit([28, 0, 0], __th_2)))(xa_be_x64_emit([31, 0, 255], __th_1)))(s4) if (mty == "b1") else (xa_be_x64_emit([31, 0, 255], s4) if (mty == "i8") else (xa_be_x64_emit([31, 0, 65535], s4) if (mty == "i16") else xa_be_x64_emit([56, 0, 0], s4))))
    s4c = xa_be_x64_emit([3, 5, tmp2, 0], s4b)
    s5 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([1, 0, t1], __th_3))(xa_be_x64_emit([5, "ne", lfail], __th_2)))(xa_be_x64_emit([22, 0, t2], __th_1)))(s4c) if al_truthy(is_cas) else ((lambda __th_1: xa_be_x64_emit([23, 0, t1], __th_1))(s4c) if al_truthy(is_xadd) else (lambda __th_1: xa_be_x64_emit([1, 0, t1], __th_1))(s4c)))
    s5b = (xa_be_x64_emit([31, 0, 1], s5) if (mty == "b1") else (xa_be_x64_emit([31, 0, 255], s5) if (mty == "i8") else (xa_be_x64_emit([31, 0, 65535], s5) if (mty == "i16") else xa_be_x64_emit([56, 0, 0], s5))))
    s6 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: (lambda __th_12: (lambda __th_13: (lambda __th_14: (lambda __th_15: (lambda __th_16: (lambda __th_17: xa_be_x64_emit([0, ldone], __th_17))(xa_be_x64_emit([3, 5, tmp3, 11], __th_16)))(xa_be_x64_emit([4, 11, 0], __th_15)))(xa_be_x64_emit([0, lfail], __th_14)))(xa_be_x64_emit([7, ldone], __th_13)))(xa_be_x64_emit([3, 5, tmp3, 11], __th_12)))(xa_be_x64_emit([4, 11, 1], __th_11)))(xa_be_x64_emit([5, "ne", lloop], __th_10)))(xa_be_x64_emit([74, t0, 0, 11], __th_9)))(xa_be_x64_emit([2, 0, 5, tmp1], __th_8)))(xa_be_x64_emit([25, 11, 0], __th_7)))(xa_be_x64_emit([19, 0], __th_6)))(xa_be_x64_emit([26, 11, 0], __th_5)))(xa_be_x64_emit([2, 0, 5, tmp0], __th_4)))(xa_be_x64_emit([18, 0], __th_3)))(xa_be_x64_emit([2, 11, 5, tmp1], __th_2)))(xa_be_x64_emit([57, 0], __th_1)))(s5b)
    s9 = (xa_be_x64_emit([19, 0], s6) if al_truthy(save_rax) else s6)
    s10 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([19, 1], __th_4))(xa_be_x64_emit([19, t0], __th_3)))(xa_be_x64_emit([19, t1], __th_2)))(xa_be_x64_emit([19, t2], __th_1)))(s9)
    s11 = (s10 if (d0_xloc is None) else (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_store_gpr(d0_xloc, 11, __th_3))(xa_be_x64_wrap_reg_width(11, mty, True, __th_2)))(xa_be_x64_emit([2, 11, 5, tmp2], __th_1)))(s10))
    if (not (d1_xloc is None)):
        __th_1 = s11
        __th_2 = xa_be_x64_emit([2, 11, 5, tmp3], __th_1)
        return xa_be_x64_store_gpr(d1_xloc, 11, __th_2)
    else:
        return s11

# SIMD type helper: (list ety lanes eb tot-bytes)
def xa_be_x64_vec_info(vty):
    if (pairp(vty) and al_eq(head(vty), sym("vec"))):
        ety = str(nth(1, vty))
        lanes = nth(2, vty)
        eb = xa_air_scalar_type_bytes(ety)
        return [ety, lanes, eb, al_wrap((lanes * eb))]
    else:
        return ["f64", 2, 8, 16]

# Lower 128-bit (or sub-128-bit 4B/8B) vector memory loads into an XMM register or SIMD spill slot.
def xa_be_x64_emit_v_load(d0_xloc, d0_ty, rem, loc_map, vmap, fr, data_map, st):
    vi = xa_be_x64_vec_info(d0_ty)
    tb = nth(3, vi)
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
    areg = xa_be_x64_pick_gpr_temp(None)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    s0 = (xa_be_x64_emit([98, 5, tmp0, tx], st) if (dx < 0) else st)
    s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_5))(xa_be_x64_emit([2, areg, 5, tmp1], __th_4)))(xa_be_x64_emit(([114, tx, areg, 0] if (tb <= 4) else ([95, tx, areg, 0] if (tb <= 8) else [97, tx, areg, 0])), __th_3)))(xa_be_x64_emit_addr_add(areg, nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp1, areg], __th_1)))(s0)
    if (dx < 0):
        return xa_be_x64_emit([97, tx, 5, tmp0], s1)
    else:
        return s1

# Lower 128-bit (or sub-128-bit 4B/8B) vector memory stores from an XMM operand.
def xa_be_x64_emit_v_store(vty, rem, loc_map, vmap, fr, data_map, st):
    vi = xa_be_x64_vec_info(vty)
    tb = nth(3, vi)
    tx = xa_be_x64_pick_xmm_temp(None)
    areg = xa_be_x64_pick_gpr_temp(None)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    __th_1 = st
    __th_2 = xa_be_x64_emit([98, 5, tmp0, tx], __th_1)
    __th_3 = xa_be_x64_emit([3, 5, tmp1, areg], __th_2)
    __th_4 = xa_be_x64_emit_addr_add(areg, nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, __th_3)
    __th_5 = xa_be_x64_load_op_xmm(nth(2, rem), tx, loc_map, vmap, fr, data_map, __th_4)
    __th_6 = xa_be_x64_emit(([115, areg, 0, tx] if (tb <= 4) else ([96, areg, 0, tx] if (tb <= 8) else [98, areg, 0, tx])), __th_5)
    __th_7 = xa_be_x64_emit([2, areg, 5, tmp1], __th_6)
    return xa_be_x64_emit([97, tx, 5, tmp0], __th_7)

# Lower v.broadcast by replicating a scalar across all 128-bit XMM lanes (movddup, shifts+punpcklqdq, or byte-splat multiply).
def xa_be_x64_emit_v_broadcast(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st):
    vi = xa_be_x64_vec_info(d0_ty)
    ety = nth(0, vi)
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    s0 = (xa_be_x64_emit([98, 5, tmp0, tx], st) if (dx < 0) else st)
    s1 = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([101, tx, tx], __th_2))(xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_1)))(s0) if (ety == "f64") else ((lambda t0: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: xa_be_x64_emit([2, t0, 5, tmp1], __th_10))(xa_be_x64_emit([85, tx, tx], __th_9)))(xa_be_x64_emit([79, tx, 11], __th_8)))(xa_be_x64_emit([25, 11, t0], __th_7)))(xa_be_x64_emit([34, t0, 32], __th_6)))(xa_be_x64_emit([1, t0, 11], __th_5)))(xa_be_x64_emit([56, 11, 11], __th_4)))(xa_be_x64_emit([80, 11, tx], __th_3)))(xa_be_x64_load_op_xmm_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp1, t0], __th_1)))(s0))(xa_be_x64_pick_gpr_temp(None)) if (ety == "f32") else ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([85, tx, tx], __th_3))(xa_be_x64_emit([79, tx, 11], __th_2)))(xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_1)))(s0) if (ety == "i64") else ((lambda t0: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: xa_be_x64_emit([2, t0, 5, tmp1], __th_9))(xa_be_x64_emit([85, tx, tx], __th_8)))(xa_be_x64_emit([79, tx, 11], __th_7)))(xa_be_x64_emit([25, 11, t0], __th_6)))(xa_be_x64_emit([34, t0, 32], __th_5)))(xa_be_x64_emit([1, t0, 11], __th_4)))(xa_be_x64_emit([56, 11, 11], __th_3)))(xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp1, t0], __th_1)))(s0))(xa_be_x64_pick_gpr_temp(None)) if (ety == "i32") else (lambda t0, mask, mul_k: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: xa_be_x64_emit([2, t0, 5, tmp1], __th_8))(xa_be_x64_emit([85, tx, tx], __th_7)))(xa_be_x64_emit([79, tx, 11], __th_6)))(xa_be_x64_emit([37, 11, t0], __th_5)))(xa_be_x64_emit([4, t0, mul_k], __th_4)))(xa_be_x64_emit([31, 11, mask], __th_3)))(xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp1, t0], __th_1)))(s0))(xa_be_x64_pick_gpr_temp(None), (65535 if (ety == "i16") else 255), (281479271743489 if (ety == "i16") else 72340172838076673))))))
    s2 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s1)
    if (dx < 0):
        return xa_be_x64_emit([97, tx, 5, tmp0], s2)
    else:
        return s2

# Emit scalar emulation for one SIMD lane (f32 or integer i8/i16/i32/i64) operating in tmp0/tmp1/tmp2.
def xa_be_x64_simd_lane_step(opstr, ety, off, tmp0, tmp1, tmp2, tx, t2, st):
    d_a = al_wrap((tmp0 + off))
    d_b = al_wrap((tmp1 + off))
    d_c = al_wrap((tmp2 + off))
    if (ety == "f64"):
        return st
    elif (ety == "f32"):
        if (opstr == "v.add"):
            __th_1 = st
            __th_2 = xa_be_x64_emit([114, tx, 5, d_a], __th_1)
            __th_3 = xa_be_x64_emit([114, t2, 5, d_b], __th_2)
            __th_4 = xa_be_x64_emit([118, tx, t2], __th_3)
            return xa_be_x64_emit([115, 5, d_a, tx], __th_4)
        elif (opstr == "v.mul"):
            __th_1 = st
            __th_2 = xa_be_x64_emit([114, tx, 5, d_a], __th_1)
            __th_3 = xa_be_x64_emit([114, t2, 5, d_b], __th_2)
            __th_4 = xa_be_x64_emit([119, tx, t2], __th_3)
            return xa_be_x64_emit([115, 5, d_a, tx], __th_4)
        elif (opstr == "v.fma"):
            __th_1 = st
            __th_2 = xa_be_x64_emit([114, tx, 5, d_a], __th_1)
            __th_3 = xa_be_x64_emit([114, t2, 5, d_b], __th_2)
            __th_4 = xa_be_x64_emit([116, tx, tx], __th_3)
            __th_5 = xa_be_x64_emit([116, t2, t2], __th_4)
            __th_6 = xa_be_x64_emit([88, tx, t2], __th_5)
            __th_7 = xa_be_x64_emit([114, t2, 5, d_c], __th_6)
            __th_8 = xa_be_x64_emit([116, t2, t2], __th_7)
            __th_9 = xa_be_x64_emit([86, tx, t2], __th_8)
            __th_10 = xa_be_x64_emit([117, tx, tx], __th_9)
            return xa_be_x64_emit([115, 5, d_a, tx], __th_10)
        else:
            lf_r = xa_be_x64_new_lbl(".Lvf32cf_", st)
            lf = head(lf_r)
            ldn_r = xa_be_x64_new_lbl(".Lvf32cd_", tail(lf_r))
            ldn = head(ldn_r)
            __th_1 = tail(ldn_r)
            __th_2 = xa_be_x64_emit([114, tx, 5, d_a], __th_1)
            __th_3 = xa_be_x64_emit([114, t2, 5, d_b], __th_2)
            __th_4 = xa_be_x64_emit([116, tx, tx], __th_3)
            __th_5 = xa_be_x64_emit([116, t2, t2], __th_4)
            __th_6 = xa_be_x64_emit([91, tx, t2], __th_5)
            __th_7 = xa_be_x64_emit([5, "b", lf], __th_6)
            __th_8 = xa_be_x64_emit([5, "ne", lf], __th_7)
            __th_9 = xa_be_x64_emit([4, 11, -1], __th_8)
            __th_10 = xa_be_x64_emit([7, ldn], __th_9)
            __th_11 = xa_be_x64_emit([0, lf], __th_10)
            __th_12 = xa_be_x64_emit([4, 11, 0], __th_11)
            __th_13 = xa_be_x64_emit([0, ldn], __th_12)
            return xa_be_x64_emit([136, 5, d_a, 11], __th_13)
    else:
        ld_ins = (38 if (ety == "i8") else (135 if (ety == "i32") else 2))
        s1 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([25, 0, 11], __th_4))(xa_be_x64_emit([34, 11, 8], __th_3)))(xa_be_x64_emit([38, 11, 5, al_wrap((d_a + 1))], __th_2)))(xa_be_x64_emit([38, 0, 5, d_a], __th_1)))(st) if (ety == "i16") else xa_be_x64_emit([ld_ins, 0, 5, d_a], st))
        s2 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_x64_emit([19, 0], __th_6))(xa_be_x64_emit([25, 11, 0], __th_5)))(xa_be_x64_emit([34, 0, 8], __th_4)))(xa_be_x64_emit([38, 0, 5, al_wrap((d_b + 1))], __th_3)))(xa_be_x64_emit([18, 0], __th_2)))(xa_be_x64_emit([38, 11, 5, d_b], __th_1)))(s1) if (ety == "i16") else xa_be_x64_emit([ld_ins, 11, 5, d_b], s1))
        s3 = (xa_be_x64_emit([23, 0, 11], s2) if (opstr == "v.add") else (xa_be_x64_emit([37, 0, 11], s2) if (opstr == "v.mul") else ((lambda s3a: ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_x64_emit([23, 0, 11], __th_5))(xa_be_x64_emit([34, 11, 8], __th_4)))(xa_be_x64_emit([38, 11, 5, al_wrap((d_c + 1))], __th_3)))(xa_be_x64_emit([23, 0, 11], __th_2)))(xa_be_x64_emit([38, 11, 5, d_c], __th_1)))(s3a) if (ety == "i16") else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([23, 0, 11], __th_2))(xa_be_x64_emit([ld_ins, 11, 5, d_c], __th_1)))(s3a)))(xa_be_x64_emit([37, 0, 11], s2)) if (opstr == "v.fma") else (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([76, "e", 0, 11], __th_4))(xa_be_x64_emit([4, 11, -1], __th_3)))(xa_be_x64_emit([4, 0, 0], __th_2)))(xa_be_x64_emit([22, 0, 11], __th_1)))(s2))))
        if (ety == "i8"):
            return xa_be_x64_emit([39, 5, d_a, 0], s3)
        elif (ety == "i16"):
            __th_1 = s3
            __th_2 = xa_be_x64_emit([39, 5, d_a, 0], __th_1)
            __th_3 = xa_be_x64_emit([35, 0, 8], __th_2)
            return xa_be_x64_emit([39, 5, al_wrap((d_a + 1)), 0], __th_3)
        elif (ety == "i32"):
            return xa_be_x64_emit([136, 5, d_a, 0], s3)
        else:
            return xa_be_x64_emit([3, 5, d_a, 0], s3)

# Unroll scalar lane-by-lane emulation for SIMD ops without a baseline SSE2 instruction (e.g. v.cmpeq f64, i32/f32 ops).
def xa_be_x64_simd_lane_loop(opstr, ety, idx, lanes, eb, tmp0, tmp1, tmp2, tx, t2, st):
    if (idx >= lanes):
        return st
    else:
        off = al_wrap((idx * eb))
        st1 = ((lambda lf_r: (lambda lf: (lambda ldn_r: (lambda ldn: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: xa_be_x64_emit([3, 5, al_wrap((tmp0 + off)), 11], __th_11))(xa_be_x64_emit([0, ldn], __th_10)))(xa_be_x64_emit([4, 11, 0], __th_9)))(xa_be_x64_emit([0, lf], __th_8)))(xa_be_x64_emit([7, ldn], __th_7)))(xa_be_x64_emit([4, 11, -1], __th_6)))(xa_be_x64_emit([5, "ne", lf], __th_5)))(xa_be_x64_emit([5, "b", lf], __th_4)))(xa_be_x64_emit([91, tx, t2], __th_3)))(xa_be_x64_emit([95, t2, 5, al_wrap((tmp1 + off))], __th_2)))(xa_be_x64_emit([95, tx, 5, al_wrap((tmp0 + off))], __th_1)))(tail(ldn_r)))(head(ldn_r)))(xa_be_x64_new_lbl(".Lvf64cd_", tail(lf_r))))(head(lf_r)))(xa_be_x64_new_lbl(".Lvf64cf_", st)) if ((ety == "f64") and (opstr == "v.cmpeq")) else xa_be_x64_simd_lane_step(opstr, ety, off, tmp0, tmp1, tmp2, tx, t2, st))
        return xa_be_x64_simd_lane_loop(opstr, ety, al_wrap((idx + 1)), lanes, eb, tmp0, tmp1, tmp2, tx, t2, st1)

# Spill vector inputs into tmp0..tmp2, run scalar lane-by-lane emulation, and reload the 128-bit result.
def xa_be_x64_emit_v_lane_op(opstr, d0_xloc, vty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st):
    vi = xa_be_x64_vec_info(vty)
    ety = nth(0, vi)
    lanes = nth(1, vi)
    eb = nth(2, vi)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tmp2 = xa_be_x64_fr_tmp2(fr)
    bx = (xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)) if ((not (op_b is None)) and al_eq(xa_air_v_op_tag(op_b), sym("var"))) else -1)
    cx = (xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr)) if ((not (op_c is None)) and al_eq(xa_air_v_op_tag(op_c), sym("var"))) else -1)
    tx = xa_be_x64_pick_xmm_temp([bx, cx])
    t2 = xa_be_x64_pick_xmm_temp([tx, bx, cx])
    is_fl = ((ety == "f64") or (ety == "f32"))
    s0 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([98, 4, 16, t2], __th_3))(xa_be_x64_emit([98, 4, 0, tx], __th_2)))(xa_be_x64_emit([12, 4, 32], __th_1)))(st)
    s1 = (s0 if al_truthy(is_fl) else xa_be_x64_emit([18, 0], s0))
    s2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([98, 5, tmp1, tx], __th_4))(xa_be_x64_load_op_xmm(op_b, tx, loc_map, vmap, fr, data_map, __th_3)))(xa_be_x64_emit([98, 5, tmp0, tx], __th_2)))(xa_be_x64_load_op_xmm(op_a, tx, loc_map, vmap, fr, data_map, __th_1)))(s1)
    s3 = (s2 if (op_c is None) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([98, 5, tmp2, tx], __th_2))(xa_be_x64_load_op_xmm(op_c, tx, loc_map, vmap, fr, data_map, __th_1)))(s2))
    s4 = xa_be_x64_simd_lane_loop(opstr, ety, 0, lanes, eb, tmp0, tmp1, tmp2, tx, t2, s3)
    s5 = (s4 if al_truthy(is_fl) else xa_be_x64_emit([19, 0], s4))
    s6 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([12, 4, -32], __th_3))(xa_be_x64_emit([97, tx, 4, 0], __th_2)))(xa_be_x64_emit([97, t2, 4, 16], __th_1)))(s5)
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    if (dx >= 0):
        return xa_be_x64_emit([97, dx, 5, tmp0], s6)
    else:
        return xa_be_x64_mov_xloc(d0_xloc, cons(sym("mem-simd"), tmp0), fr, s6)

# Lower v.add, v.mul, and v.cmpeq using native SSE2 (addpd, mulpd, pcmpeqb) when available, else lane emulation.
def xa_be_x64_emit_v_binop(opstr, d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st):
    op_a = nth(0, args)
    op_b = nth(1, args)
    vty = xa_air_v_op_type(op_a, valtbl)
    vi = xa_be_x64_vec_info(vty)
    ety = nth(0, vi)
    lanes = nth(1, vi)
    if ((opstr == "v.add") and (ety == "f64") and (lanes == 2)):
        return xa_be_x64_emit_xmm_binop_ex(99, d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, "f64", None, True)
    elif ((opstr == "v.mul") and (ety == "f64") and (lanes == 2)):
        return xa_be_x64_emit_xmm_binop_ex(100, d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, "f64", None, True)
    elif ((opstr == "v.cmpeq") and (ety == "i8") and (lanes == 16)):
        return xa_be_x64_emit_xmm_binop_ex(82, d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, "i64", None, True)
    else:
        return xa_be_x64_emit_v_lane_op(opstr, d0_xloc, vty, op_a, op_b, None, loc_map, vmap, fr, data_map, st)

# Emit runtime-dispatched FMA3 (vfmadd231 + vzeroupper when rt_has_avx2_fma != 0) with SSE2 mul+add fallback.
def xa_be_x64_emit_hw_fma_core(opstr_simd_p, ety, d0_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st):
    f32_p = (ety == "f32")
    simd16_p = opstr_simd_p
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    r_d = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
    bx = (xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_b), sym("var")) else -1)
    cx = (xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_c), sym("var")) else -1)
    t1 = xa_be_x64_pick_xmm_temp([r_d, cx, bx])
    t2 = xa_be_x64_pick_xmm_temp([r_d, t1, cx])
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tmp2 = xa_be_x64_fr_tmp2(fr)
    lsoft_r = xa_be_x64_new_lbl(".Lfmasf_", st)
    lsoft = head(lsoft_r)
    ldn_r = xa_be_x64_new_lbl(".Lfmadn_", tail(lsoft_r))
    ldn = head(ldn_r)
    s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, r_d), tail(ldn_r)) if (dx < 0) else tail(ldn_r))
    s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: (lambda __th_12: (lambda __th_13: xa_be_x64_emit([0, lsoft], __th_13))(xa_be_x64_emit([7, ldn], __th_12)))(xa_be_x64_emit([105], __th_11)))(xa_be_x64_emit([(125 if al_truthy(f32_p) else 110), r_d, t1, t2], __th_10)))(xa_be_x64_emit([105], __th_9)))(xa_be_x64_emit([5, "e", lsoft], __th_8)))(xa_be_x64_emit([28, 11, 11], __th_7)))(xa_be_x64_emit([16, 11, "rt_has_avx2_fma"], __th_6)))(xa_be_x64_load_op_xmm_typed(op_c, ety, r_d, loc_map, vmap, fr, data_map, __th_5)))(xa_be_x64_load_op_xmm_typed(op_b, ety, t2, loc_map, vmap, fr, data_map, __th_4)))(xa_be_x64_load_op_xmm_typed(op_a, ety, t1, loc_map, vmap, fr, data_map, __th_3)))(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp2, t2), __th_2)))(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, t1), __th_1)))(s0)
    s2 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_x64_emit([117, r_d, r_d], __th_6))(xa_be_x64_emit([86, r_d, t1], __th_5)))(xa_be_x64_emit([88, t1, t2], __th_4)))(xa_be_x64_emit([116, r_d, r_d], __th_3)))(xa_be_x64_emit([116, t2, t2], __th_2)))(xa_be_x64_emit([116, t1, t1], __th_1)))(s1) if ((not al_truthy(simd16_p)) and al_truthy(f32_p)) else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([86, r_d, t1], __th_2))(xa_be_x64_emit([88, t1, t2], __th_1)))(s1) if (not al_truthy(simd16_p)) else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([99, r_d, t1], __th_2))(xa_be_x64_emit([100, t1, t2], __th_1)))(s1) if (not al_truthy(f32_p)) else s1)))
    s3 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_store_xmm(d0_xloc, r_d, fr, __th_4))(xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t1, 5, tmp1), __th_3)))(xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t2, 5, tmp2), __th_2)))(xa_be_x64_emit([0, ldn], __th_1)))(s2)
    if (dx < 0):
        return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, r_d, 5, tmp0), s3)
    else:
        return s3

# Lower v.fma using runtime-checked FMA3 for (vec f64 2) and (vec f32 4), or lane emulation for other vector types.
def xa_be_x64_emit_v_fma(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st):
    op_a = nth(0, args)
    op_b = nth(1, args)
    op_c = nth(2, args)
    vty = xa_air_v_op_type(op_a, valtbl)
    vi = xa_be_x64_vec_info(vty)
    ety = nth(0, vi)
    lanes = nth(1, vi)
    if (((ety == "f64") and (lanes == 2)) or ((ety == "f32") and (lanes == 4))):
        if (ety == "f64"):
            return xa_be_x64_emit_hw_fma_core(True, "f64", d0_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)
        else:
            lsoft_r = xa_be_x64_new_lbl(".Lvf32s_", st)
            lsoft = head(lsoft_r)
            ldn_r = xa_be_x64_new_lbl(".Lvf32d_", tail(lsoft_r))
            ldn = head(ldn_r)
            s0 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: xa_be_x64_emit_v_lane_op("v.fma", d0_xloc, vty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, __th_7))(xa_be_x64_emit([0, lsoft], __th_6)))(xa_be_x64_emit([7, ldn], __th_5)))(xa_be_x64_emit_hw_fma_core(True, "f32", d0_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, __th_4)))(xa_be_x64_emit([5, "e", lsoft], __th_3)))(xa_be_x64_emit([28, 11, 11], __th_2)))(xa_be_x64_emit([16, 11, "rt_has_avx2_fma"], __th_1)))(tail(ldn_r))
            return xa_be_x64_emit([0, ldn], s0)
    else:
        return xa_be_x64_emit_v_lane_op("v.fma", d0_xloc, vty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)

# Extract the high-byte sign bit of each multi-byte lane from a pmovmskb result into consecutive low bits.
def xa_be_x64_pack_movemask_loop(idx, lanes, eb, rd, tmp0, st):
    if (idx >= lanes):
        return st
    else:
        st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([31, 11, 1], __th_3))(xa_be_x64_emit([35, 11, al_wrap((al_wrap((idx * eb)) + al_wrap((eb - 1))))], __th_2)))(xa_be_x64_emit([2, 11, 5, tmp0], __th_1)))(st)
        return xa_be_x64_pack_movemask_loop(al_wrap((idx + 1)), lanes, eb, rd, tmp0, (xa_be_x64_emit([25, rd, 11], st1) if (idx == 0) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([25, rd, 11], __th_2))(xa_be_x64_emit([34, 11, idx], __th_1)))(st1)))

# Lower v.movemask via SSE2 `pmovmskb`, masking for sub-16-byte vectors or packing wider-lane sign bits.
def xa_be_x64_emit_v_movemask(d0_xloc, src_op, valtbl, loc_map, vmap, fr, data_map, st):
    vty = xa_air_v_op_type(src_op, valtbl)
    vi = xa_be_x64_vec_info(vty)
    lanes = nth(1, vi)
    eb = nth(2, vi)
    dg = xa_be_x64_op_gpr_id(d0_xloc)
    t0 = (dg if (dg >= 0) else xa_be_x64_pick_gpr_temp(None))
    tx = xa_be_x64_pick_xmm_temp(None)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    s0 = (xa_be_x64_emit([3, 5, tmp1, t0], st) if (dg < 0) else st)
    s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([97, tx, 5, tmp0], __th_4))(xa_be_x64_emit([84, t0, tx], __th_3)))(xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_2)))(xa_be_x64_emit([98, 5, tmp0, tx], __th_1)))(s0)
    s2 = ((lambda lmask: (xa_be_x64_emit([31, t0, lmask], s1) if (lanes < 16) else s1))(al_wrap((al_wrap((1 << lanes)) - 1))) if (eb == 1) else (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_pack_movemask_loop(0, lanes, eb, t0, tmp0, __th_3))(xa_be_x64_emit([4, t0, 0], __th_2)))(xa_be_x64_emit([3, 5, tmp0, t0], __th_1)))(s1))
    s3 = xa_be_x64_store_gpr(d0_xloc, t0, s2)
    if (dg < 0):
        return xa_be_x64_emit([2, t0, 5, tmp1], s3)
    else:
        return s3

# Emit one horizontal floating-point reduction step (add, mul, or NaN-propagating min/max) on XMM accumulators.
def xa_be_x64_simd_red_float_step(rop, ety, d_x, tx, t2, st):
    s0 = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([116, t2, t2], __th_2))(xa_be_x64_emit([114, t2, 5, d_x], __th_1)))(st) if (ety == "f32") else xa_be_x64_emit([95, t2, 5, d_x], st))
    if (rop == "mul"):
        return xa_be_x64_emit([88, tx, t2], s0)
    elif ((rop == "min") or (rop == "max")):
        lsk_r = xa_be_x64_new_lbl(".Lvrfs_", s0)
        lsk = head(lsk_r)
        lcp_r = xa_be_x64_new_lbl(".Lvrfc_", tail(lsk_r))
        lcp = head(lcp_r)
        cc = ("ae" if (rop == "min") else "be")
        __th_1 = tail(lcp_r)
        __th_2 = xa_be_x64_emit([91, tx, tx], __th_1)
        __th_3 = xa_be_x64_emit([5, "b", lsk], __th_2)
        __th_4 = xa_be_x64_emit([91, t2, t2], __th_3)
        __th_5 = xa_be_x64_emit([5, "b", lcp], __th_4)
        __th_6 = xa_be_x64_emit([91, t2, tx], __th_5)
        __th_7 = xa_be_x64_emit([5, cc, lsk], __th_6)
        __th_8 = xa_be_x64_emit([0, lcp], __th_7)
        __th_9 = xa_be_x64_emit([94, tx, t2], __th_8)
        return xa_be_x64_emit([0, lsk], __th_9)
    else:
        return xa_be_x64_emit([86, tx, t2], s0)

# Unroll horizontal floating-point vector reduction across lanes 1..N-1.
def xa_be_x64_simd_red_float_loop(rop, ety, idx, lanes, eb, tmp0, tx, t2, st):
    if (idx >= lanes):
        return st
    else:
        return xa_be_x64_simd_red_float_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, tx, t2, xa_be_x64_simd_red_float_step(rop, ety, al_wrap((tmp0 + al_wrap((idx * eb)))), tx, t2, st))

# Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes 1..N-1.
def xa_be_x64_simd_red_int_loop(rop, ety, idx, lanes, eb, tmp0, r_acc, st):
    if (idx >= lanes):
        return st
    else:
        d_x = al_wrap((tmp0 + al_wrap((idx * eb))))
        s1 = (xa_be_x64_emit([38, 11, 5, d_x], st) if (ety == "i8") else ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_x64_emit([19, r_acc], __th_6))(xa_be_x64_emit([25, 11, r_acc], __th_5)))(xa_be_x64_emit([34, r_acc, 8], __th_4)))(xa_be_x64_emit([38, r_acc, 5, al_wrap((d_x + 1))], __th_3)))(xa_be_x64_emit([18, r_acc], __th_2)))(xa_be_x64_emit([38, 11, 5, d_x], __th_1)))(st) if (ety == "i16") else (xa_be_x64_emit([135, 11, 5, d_x], st) if (ety == "i32") else xa_be_x64_emit([2, 11, 5, d_x], st))))
        sh = (56 if (ety == "i8") else (48 if (ety == "i16") else (32 if (ety == "i32") else 0)))
        s2 = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([36, 11, sh], __th_2))(xa_be_x64_emit([34, 11, sh], __th_1)))(s1) if (((rop == "min") or (rop == "max")) and (sh > 0)) else s1)
        s3 = (xa_be_x64_emit([37, r_acc, 11], s2) if (rop == "mul") else (xa_be_x64_emit([26, r_acc, 11], s2) if (rop == "and") else (xa_be_x64_emit([25, r_acc, 11], s2) if (rop == "or") else (xa_be_x64_emit([27, r_acc, 11], s2) if (rop == "xor") else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([76, "l", r_acc, 11], __th_2))(xa_be_x64_emit([22, 11, r_acc], __th_1)))(s2) if (rop == "min") else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([76, "g", r_acc, 11], __th_2))(xa_be_x64_emit([22, 11, r_acc], __th_1)))(s2) if (rop == "max") else xa_be_x64_emit([23, r_acc, 11], s2)))))))
        return xa_be_x64_simd_red_int_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, r_acc, s3)

# Lower v.reduce by spilling the vector to tmp0 and folding all lanes into a scalar GPR or XMM result.
def xa_be_x64_emit_v_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st):
    a0 = head(args)
    has_rop = (pairp(args) and al_eq(xa_air_v_op_tag(a0), sym("imm-sym")))
    rop = (string_downcase(xa_air_v_op_arg1(a0)) if al_truthy(has_rop) else "add")
    rem = (tail(args) if al_truthy(has_rop) else args)
    has_ty = (pairp(rem) and al_eq(xa_air_v_op_tag(head(rem)), sym("imm-type")))
    src_op = (nth(1, rem) if al_truthy(has_ty) else head(rem))
    vty = xa_air_v_op_type(src_op, valtbl)
    vi = xa_be_x64_vec_info(vty)
    ety = nth(0, vi)
    lanes = nth(1, vi)
    eb = nth(2, vi)
    is_fl = ((ety == "f64") or (ety == "f32"))
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tx = (xa_be_x64_op_xmm_id(d0_xloc) if (xa_be_x64_op_xmm_id(d0_xloc) >= 0) else xa_be_x64_pick_xmm_temp(None))
    if al_truthy(is_fl):
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        t2 = xa_be_x64_pick_xmm_temp([tx])
        s0 = (xa_be_x64_emit([98, 5, tmp1, tx], st) if (dx < 0) else st)
        s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([98, 5, tmp0, tx], __th_4))(xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3)))(xa_be_x64_emit([98, 4, 0, t2], __th_2)))(xa_be_x64_emit([12, 4, 16], __th_1)))(s0)
        s2 = ((lambda __th_1: xa_be_x64_emit([116, tx, tx], __th_1))(s1) if (ety == "f32") else s1)
        s3 = xa_be_x64_simd_red_float_loop(rop, ety, 1, lanes, eb, tmp0, tx, t2, s2)
        s4 = (xa_be_x64_emit([117, tx, tx], s3) if (ety == "f32") else s3)
        s5 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3))(xa_be_x64_emit([12, 4, -16], __th_2)))(xa_be_x64_emit([97, t2, 4, 0], __th_1)))(s4)
        if (dx < 0):
            return xa_be_x64_emit([97, tx, 5, tmp1], s5)
        else:
            return s5
    else:
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        rd = (dg if (dg >= 0) else xa_be_x64_pick_gpr_temp(None))
        s0 = (xa_be_x64_emit([3, 5, tmp1, rd], st) if (dg < 0) else st)
        s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_x64_emit([12, 4, -16], __th_6))(xa_be_x64_emit([97, tx, 4, 0], __th_5)))(xa_be_x64_emit([98, 5, tmp0, tx], __th_4)))(xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3)))(xa_be_x64_emit([98, 4, 0, tx], __th_2)))(xa_be_x64_emit([12, 4, 16], __th_1)))(s0)
        s2 = (xa_be_x64_emit([38, rd, 5, tmp0], s1) if (ety == "i8") else ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([25, rd, 11], __th_4))(xa_be_x64_emit([34, 11, 8], __th_3)))(xa_be_x64_emit([38, 11, 5, al_wrap((tmp0 + 1))], __th_2)))(xa_be_x64_emit([38, rd, 5, tmp0], __th_1)))(s1) if (ety == "i16") else (xa_be_x64_emit([135, rd, 5, tmp0], s1) if (ety == "i32") else xa_be_x64_emit([2, rd, 5, tmp0], s1))))
        sh = (56 if (ety == "i8") else (48 if (ety == "i16") else (32 if (ety == "i32") else 0)))
        s2b = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([36, rd, sh], __th_2))(xa_be_x64_emit([34, rd, sh], __th_1)))(s2) if (((rop == "min") or (rop == "max")) and (sh > 0)) else s2)
        s3 = xa_be_x64_simd_red_int_loop(rop, ety, 1, lanes, eb, tmp0, rd, s2b)
        s4 = xa_be_x64_wrap_reg_width(rd, ety, True, s3)
        s5 = xa_be_x64_store_gpr(d0_xloc, rd, s4)
        if (dg < 0):
            return xa_be_x64_emit([2, rd, 5, tmp1], s5)
        else:
            return s5

# Test whether an AIR opcode name is one of the 10 integer comparison ops (l.eq..l.uge).
def xa_be_x64_cmp_op_p(opstr):
    n = al_len(opstr)
    if ((n < 4) or (n > 5) or (not (al_at(opstr, 0) == 108))):
        return None
    else:
        match al_at(opstr, 2):
            case 101:
                return (opstr == "l.eq")
            case 110:
                return (opstr == "l.ne")
            case 108:
                return ((opstr == "l.lt") or (opstr == "l.le"))
            case 103:
                return ((opstr == "l.gt") or (opstr == "l.ge"))
            case 117:
                return ((opstr == "l.ult") or ((opstr == "l.ule") or ((opstr == "l.ugt") or (opstr == "l.uge"))))
            case _:
                return None

# Map an AIR integer comparison opcode to its x86-64 condition code string (e, ne, l, le, g, ge, b, be, a, ae).
def xa_be_x64_cmp_op_cc(opstr):
    if (opstr == "l.eq"):
        return "e"
    elif (opstr == "l.ne"):
        return "ne"
    elif (opstr == "l.lt"):
        return "l"
    elif (opstr == "l.le"):
        return "le"
    elif (opstr == "l.gt"):
        return "g"
    elif (opstr == "l.ge"):
        return "ge"
    elif (opstr == "l.ult"):
        return "b"
    elif (opstr == "l.ule"):
        return "be"
    elif (opstr == "l.ugt"):
        return "a"
    else:
        return "ae"

# Return an operand's allocated GPR id if it is a GPR-resident vreg, or -1.
def xa_be_x64_sel_op_gpr(op, loc_map, vmap, fr):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    else:
        return -1

# Check whether a select arm can feed branchless cmovcc (either a constant or a GPR-resident vreg).
def xa_be_x64_sel_arm_ok_p(op, loc_map, vmap, fr):
    return ((not al_eq(xa_air_v_op_tag(op), sym("var"))) or (xa_be_x64_sel_op_gpr(op, loc_map, vmap, fr) >= 0))

# Check whether materializing a constant operand leaves RFLAGS untouched (avoiding `add` on string tags).
def xa_be_x64_const_flags_safe_p(op):
    tag = xa_air_v_op_tag(op)
    return (al_eq(tag, sym("imm-nil")) or (al_eq(tag, sym("imm-t")) or (al_eq(tag, sym("imm-i")) or (al_eq(tag, sym("imm-sym")) or (al_eq(tag, sym("imm-str")) and (al_len(xa_air_v_op_arg1(op)) == 0))))))

# Load a select arm (already in a GPR or constant) into a target GPR for branchless cmov setup.
def xa_be_x64_emit_sel_load_gpr(op, reg, gpr_id, data_map, st):
    if (gpr_id >= 0):
        if (reg == gpr_id):
            return st
        else:
            return xa_be_x64_emit([1, reg, gpr_id], st)
    else:
        return xa_be_x64_load_const_reg(op, reg, None, data_map, st)

# Emit the minimal branchless `cmovcc` sequence given RFLAGS set from the select condition and aliasing info.
def xa_be_x64_emit_sel_cmov(dg, op_t, tg, op_f, fg, data_map, st):
    if ((dg == tg) and (dg == fg)):
        return st
    elif (dg == tg):
        st1 = (st if (fg >= 0) else xa_be_x64_load_const_reg(op_f, 11, None, data_map, st))
        return xa_be_x64_emit([76, "e", dg, (fg if (fg >= 0) else 11)], st1)
    elif (dg == fg):
        st1 = (st if (tg >= 0) else xa_be_x64_load_const_reg(op_t, 11, None, data_map, st))
        return xa_be_x64_emit([76, "ne", dg, (tg if (tg >= 0) else 11)], st1)
    else:
        st1 = xa_be_x64_emit_sel_load_gpr(op_f, dg, fg, data_map, st)
        st2 = (st1 if (tg >= 0) else xa_be_x64_load_const_reg(op_t, 11, None, data_map, st1))
        return xa_be_x64_emit([76, "ne", dg, (tg if (tg >= 0) else 11)], st2)

# Fallback lowering for l.select using a conditional branch when operands are spilled, XMM, or flag-clobbering.
def xa_be_x64_emit_sel_branch(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st):
    lf_r = xa_be_x64_new_lbl(".Lself_", st)
    lf = head(lf_r)
    ldn_r = xa_be_x64_new_lbl(".Lseldn_", tail(lf_r))
    ldn = head(ldn_r)
    __th_1 = tail(ldn_r)
    __th_2 = xa_be_x64_load_op_gpr(op_c, 11, loc_map, vmap, fr, None, data_map, __th_1)
    __th_3 = xa_be_x64_emit([28, 11, 11], __th_2)
    __th_4 = xa_be_x64_emit([5, "e", lf], __th_3)
    __th_5 = xa_be_x64_move_op_to_xloc(d0_xloc, op_t, loc_map, vmap, fr, None, data_map, __th_4)
    __th_6 = xa_be_x64_emit([7, ldn], __th_5)
    __th_7 = xa_be_x64_emit([0, lf], __th_6)
    __th_8 = xa_be_x64_move_op_to_xloc(d0_xloc, op_f, loc_map, vmap, fr, None, data_map, __th_7)
    return xa_be_x64_emit([0, ldn], __th_8)

# Lower l.select: use branchless `test` + `cmovcc` when safe (handling dst==cond/true/false aliases), else branch.
def xa_be_x64_emit_select(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(d0_xloc)
    if (not ((dg >= 0) and al_truthy(xa_be_x64_sel_arm_ok_p(op_t, loc_map, vmap, fr)) and al_truthy(xa_be_x64_sel_arm_ok_p(op_f, loc_map, vmap, fr)))):
        return xa_be_x64_emit_sel_branch(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st)
    else:
        tg = xa_be_x64_sel_op_gpr(op_t, loc_map, vmap, fr)
        fg = xa_be_x64_sel_op_gpr(op_f, loc_map, vmap, fr)
        cg = xa_be_x64_sel_op_gpr(op_c, loc_map, vmap, fr)
        safe_t = (True if (tg >= 0) else xa_be_x64_const_flags_safe_p(op_t))
        safe_f = (True if (fg >= 0) else xa_be_x64_const_flags_safe_p(op_f))
        if (al_truthy(safe_t) and al_truthy(safe_f)):
            st1 = (xa_be_x64_emit([28, cg, cg], st) if (cg >= 0) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([28, 11, 11], __th_2))(xa_be_x64_load_op_gpr(op_c, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st))
            return xa_be_x64_emit_sel_cmov(dg, op_t, tg, op_f, fg, data_map, st1)
        elif ((cg >= 0) and (not (cg == dg))):
            if ((dg == tg) and (dg == fg)):
                return st
            elif (dg == tg):
                st1 = (st if (fg >= 0) else xa_be_x64_load_const_reg(op_f, 11, None, data_map, st))
                __th_1 = st1
                __th_2 = xa_be_x64_emit([28, cg, cg], __th_1)
                return xa_be_x64_emit([76, "e", dg, (fg if (fg >= 0) else 11)], __th_2)
            elif (dg == fg):
                st1 = (st if (tg >= 0) else xa_be_x64_load_const_reg(op_t, 11, None, data_map, st))
                __th_1 = st1
                __th_2 = xa_be_x64_emit([28, cg, cg], __th_1)
                return xa_be_x64_emit([76, "ne", dg, (tg if (tg >= 0) else 11)], __th_2)
            else:
                st1 = xa_be_x64_emit_sel_load_gpr(op_f, dg, fg, data_map, st)
                st2 = (st1 if (tg >= 0) else xa_be_x64_load_const_reg(op_t, 11, None, data_map, st1))
                __th_1 = st2
                __th_2 = xa_be_x64_emit([28, cg, cg], __th_1)
                return xa_be_x64_emit([76, "ne", dg, (tg if (tg >= 0) else 11)], __th_2)
        else:
            return xa_be_x64_emit_sel_branch(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st)

# Emit unrolled 8-byte load/store pairs (rsi -> rdi via r11) for small constant-length l.memcpy.
def xa_be_x64_emit_memcpy_imm_qwords(off, rem, st):
    if (rem < 8):
        return cons(off, st)
    else:
        return xa_be_x64_emit_memcpy_imm_qwords(al_wrap((off + 8)), al_wrap((rem - 8)), (lambda __th_1: (lambda __th_2: xa_be_x64_emit([3, 7, off, 11], __th_2))(xa_be_x64_emit([2, 11, 6, off], __th_1)))(st))

# Emit unrolled 1-byte load/store pairs for trailing bytes (<4) of a constant-length l.memcpy.
def xa_be_x64_emit_memcpy_imm_bytes(off, rem, st):
    if (rem <= 0):
        return st
    else:
        return xa_be_x64_emit_memcpy_imm_bytes(al_wrap((off + 1)), al_wrap((rem - 1)), (lambda __th_1: (lambda __th_2: xa_be_x64_emit([39, 7, off, 11], __th_2))(xa_be_x64_emit([38, 11, 6, off], __th_1)))(st))

# Emit a fully unrolled 8B/4B/1B copy sequence for constant l.memcpy lengths <= 64 bytes.
def xa_be_x64_emit_memcpy_imm(off, rem, st):
    qr = xa_be_x64_emit_memcpy_imm_qwords(off, rem, st)
    off1 = head(qr)
    st1 = tail(qr)
    rem1 = (rem & 7)
    has4 = (rem1 >= 4)
    st2 = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([136, 7, off1, 11], __th_2))(xa_be_x64_emit([135, 11, 6, off1], __th_1)))(st1) if al_truthy(has4) else st1)
    off2 = (al_wrap((off1 + 4)) if al_truthy(has4) else off1)
    rem2 = (al_wrap((rem1 - 4)) if al_truthy(has4) else rem1)
    return xa_be_x64_emit_memcpy_imm_bytes(off2, rem2, st2)

# Fast first-char dispatch in main per-instruction lowering dispatcher
def xa_be_x64_lower_inst(ins, ipos, air_fn, ctx, st):
    opstr = str(xa_air_inst_op(ins))
    c0 = (al_at(opstr, 0) if (al_len(opstr) > 0) else 0)
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    fn_lbl_map = nth(0, ctx)
    data_map = nth(1, ctx)
    loc_map = nth(2, ctx)
    vmap = nth(3, ctx)
    fr = nth(4, ctx)
    ra_res = nth(5, ctx)
    blk_lbl_map = nth(6, ctx)
    bmap = nth(7, ctx)
    valtbl = xa_air_fn_valtbl(air_fn)
    has_d0 = pairp(dsts)
    d0 = (head(dsts) if al_truthy(has_d0) else None)
    d0_ty = (xa_air_v_dst_type(d0) if al_truthy(has_d0) else "val")
    d0_xloc = (xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr) if al_truthy(has_d0) else None)
    if (c0 == 99):
        if ((opstr == "call") or (opstr == "call.u")):
            cname = xa_air_v_callee_name(args)
            flbl = xa_be_x64_fn_lbl(cname, fn_lbl_map)
            st0 = (xa_be_x64_emit([150, 224, 0], st) if (xa_list_len(dsts) > 1) else st)
            st1 = (lambda __th_1: (lambda __th_2: xa_be_x64_emit([9, flbl], __th_2))(xa_be_x64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1)))(st0)
            return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st1)
        elif (opstr == "call.rt"):
            return xa_be_x64_emit_call_rt(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        elif (opstr == "call.clo"):
            return xa_be_x64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        else:
            raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
    elif (c0 == 104):
        if (opstr == "h.const"):
            return xa_be_x64_store_const_xloc(d0_xloc, head(args), True, data_map, st)
        elif (opstr == "h.refine"):
            return xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        elif (opstr == "h.clo.new"):
            return xa_be_x64_emit_clo_new(d0_xloc, args, fn_lbl_map, loc_map, vmap, fr, data_map, st)
        elif (opstr == "h.mv.call"):
            return xa_be_x64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        elif (opstr == "h.arena.enter"):
            return xa_be_x64_emit([9, "rt_arena_enter"], st)
        elif (opstr == "h.arena.exit"):
            return xa_be_x64_emit_arena_exit(dsts, args, ipos, ra_res, loc_map, vmap, fr, data_map, st)
        elif (opstr == "h.catch.enter"):
            return xa_be_x64_emit_catch_enter(args, blk_lbl_map, bmap, st)
        elif (opstr == "h.catch.exit"):
            __th_1 = st
            __th_2 = xa_be_x64_emit([70, 11, 208], __th_1)
            __th_3 = xa_be_x64_emit([2, 11, 11, 0], __th_2)
            return xa_be_x64_emit([71, 208, 11], __th_3)
        else:
            raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
    elif (c0 == 118):
        if (opstr == "v.load"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            rem = (tail(args) if al_truthy(has_ty) else args)
            return xa_be_x64_emit_v_load(d0_xloc, d0_ty, rem, loc_map, vmap, fr, data_map, st)
        elif (opstr == "v.store"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            rem = (tail(args) if al_truthy(has_ty) else args)
            vty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else xa_air_v_op_type(nth(2, rem), valtbl))
            return xa_be_x64_emit_v_store(vty, rem, loc_map, vmap, fr, data_map, st)
        elif ((opstr == "v.add") or (opstr == "v.mul") or (opstr == "v.cmpeq")):
            return xa_be_x64_emit_v_binop(opstr, d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
        elif (opstr == "v.fma"):
            return xa_be_x64_emit_v_fma(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
        elif (opstr == "v.movemask"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
            return xa_be_x64_emit_v_movemask(d0_xloc, src_op, valtbl, loc_map, vmap, fr, data_map, st)
        elif (opstr == "v.broadcast"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
            return xa_be_x64_emit_v_broadcast(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st)
        elif (opstr == "v.reduce"):
            return xa_be_x64_emit_v_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
        else:
            raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
    elif ((opstr == "l.load") or (opstr == "l.load.imm")):
        return xa_be_x64_emit_load(d0_xloc, args, d0_ty, None, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.store"):
        return xa_be_x64_emit_store(args, None, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.add"):
        return xa_be_x64_emit_alu_gpr(23, 11, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.sub"):
        return xa_be_x64_emit_alu_gpr(24, 12, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.and"):
        return xa_be_x64_emit_alu_gpr(26, 31, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif al_truthy(xa_be_x64_cmp_op_p(opstr)):
        return xa_be_x64_emit_cmp_b1(xa_be_x64_cmp_op_cc(opstr), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.alloc"):
        return xa_be_x64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), None, valtbl, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.tag"):
        op_a = nth(0, args)
        tg = xa_air_v_op_arg1(nth(1, args))
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 11)
        ag = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_a), sym("var")) else -1)
        if (tg == 0):
            return xa_be_x64_move_op_to_xloc(d0_xloc, op_a, loc_map, vmap, fr, None, data_map, st)
        elif ((ag >= 0) and (not (r_d == ag)) and al_truthy(xa_be_x64_i32_fits(tg))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([14, r_d, ag, tg], __th_1)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([11, r_d, tg], __th_2)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    elif ((opstr == "l.val.bits") or (opstr == "l.ptr.to.i64") or (opstr == "l.i64.to.ptr") or (opstr == "l.val.from.i64")):
        return xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
    elif (opstr == "l.ptr.add"):
        return xa_be_x64_emit_alu_gpr(23, 11, d0_xloc, nth(0, args), nth(1, args), "i64", loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.clo.self"):
        return st
    elif (opstr == "l.tc.load"):
        return xa_be_x64_emit_tc_load(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.tc.store"):
        return xa_be_x64_emit_tc_store(args, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.hp.get"):
        return xa_be_x64_store_gpr(d0_xloc, 12, st)
    elif (opstr == "l.hp.set"):
        return xa_be_x64_load_op_gpr(head(args), 12, loc_map, vmap, fr, None, data_map, st)
    elif (opstr == "l.hl.get"):
        return xa_be_x64_store_gpr(d0_xloc, 13, st)
    elif (opstr == "l.hl.set"):
        return xa_be_x64_load_op_gpr(head(args), 13, loc_map, vmap, fr, None, data_map, st)
    elif (opstr == "l.fp.get"):
        return xa_be_x64_store_gpr(d0_xloc, 5, st)
    elif (opstr == "l.alloca"):
        dname = str(xa_air_v_dst_name(d0))
        aoff = xa_sb_get_val(dname, xa_be_x64_fr_alloca_map(fr))
        if (aoff is None):
            raise RuntimeError(("Missing alloca frame slot for: " + dname))
        else:
            eff_off = (xa_be_x64_fr_alloca_base(fr) + aoff)
            dg = xa_be_x64_op_gpr_id(d0_xloc)
            r_d = (dg if (dg >= 0) else 11)
            st1 = (xa_be_x64_emit([14, r_d, 5, eff_off], st) if al_truthy(xa_be_x64_i32_fits(eff_off)) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([23, r_d, 5], __th_2))(xa_be_x64_emit([4, r_d, eff_off], __th_1)))(st))
            return xa_be_x64_store_gpr(d0_xloc, r_d, st1)
    elif (opstr == "l.icache.flush"):
        return st
    elif (opstr == "l.sym.addr"):
        lbl = str(xa_air_v_op_arg1(nth(0, args)))
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_emit([15, r_d, lbl], __th_1)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    elif (opstr == "l.fix.word"):
        if al_truthy(xa_be_x64_attr_flag_p(xa_air_inst_attrs(ins), "tag0")):
            return xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        else:
            r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([31, r_d, -8], __th_2)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    elif (opstr == "l.bitcast"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        dty = str(d0_ty)
        if ((dty == "f32") and al_eq(xa_air_v_op_tag(src_op), sym("imm-f"))):
            dx = xa_be_x64_op_xmm_id(d0_xloc)
            tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
            tmp0 = xa_be_x64_fr_tmp0(fr)
            s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) if (dx < 0) else st)
            s1 = (lambda __th_1: (lambda __th_2: xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_2))(xa_be_x64_load_op_xmm_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_1)))(s0)
            if (dx < 0):
                return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
            else:
                return s1
        elif (dty == "i32"):
            s1 = xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
            dg = xa_be_x64_op_gpr_id(d0_xloc)
            if (dg >= 0):
                return xa_be_x64_wrap_reg_width(dg, "i32", True, s1)
            else:
                __th_1 = s1
                __th_2 = xa_be_x64_load_gpr(d0_xloc, 11, __th_1)
                __th_3 = xa_be_x64_wrap_reg_width(11, "i32", True, __th_2)
                return xa_be_x64_store_gpr(d0_xloc, 11, __th_3)
        else:
            return xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
    elif (opstr == "l.zext"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        sty = str(xa_air_v_op_type(src_op, valtbl))
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        st1 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, st)
        __th_1 = (xa_be_x64_emit([31, r_d, 1], st1) if (sty == "b1") else xa_be_x64_wrap_reg_width(r_d, sty, None, st1))
        __th_2 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_1)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    elif (opstr == "l.sext"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        sty = str(xa_air_v_op_type(src_op, valtbl))
        w = (8 if (sty == "i8") else (16 if (sty == "i16") else (32 if (sty == "i32") else 0)))
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 11)
        sg = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(src_op), sym("var")) else -1)
        if (w > 0):
            if (sg >= 0):
                __th_1 = st
                __th_2 = xa_be_x64_emit([145, w, r_d, sg], __th_1)
                return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
            else:
                __th_1 = st
                __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1)
                __th_3 = xa_be_x64_emit([145, w, r_d, r_d], __th_2)
                return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        else:
            return xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
    elif (opstr == "l.trunc"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_2)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    elif (opstr == "l.mul"):
        return xa_be_x64_emit_alu_gpr(37, 77, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.or"):
        return xa_be_x64_emit_alu_gpr(25, 32, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.xor"):
        return xa_be_x64_emit_alu_gpr(27, 33, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.not"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([62, r_d], __th_2)
        __th_4 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_3)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    elif (opstr == "l.neg"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([61, r_d], __th_2)
        __th_4 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_3)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    elif ((opstr == "l.add.ovf") or (opstr == "l.sub.ovf") or (opstr == "l.mul.ovf") or (opstr == "l.add.c") or (opstr == "l.sub.c")):
        d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
        rr_op = (23 if ((opstr == "l.add.ovf") or (opstr == "l.add.c")) else (24 if ((opstr == "l.sub.ovf") or (opstr == "l.sub.c")) else 37))
        cc = ("b" if ((opstr == "l.add.c") or (opstr == "l.sub.c")) else "o")
        return xa_be_x64_emit_alu_ovf(rr_op, cc, d0_xloc, d1_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.shl"):
        return xa_be_x64_emit_shift(34, 57, "shl", str(d0_ty), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.shr"):
        return xa_be_x64_emit_shift(35, 58, "shr", str(d0_ty), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.sar"):
        return xa_be_x64_emit_shift(36, 67, "sar", str(d0_ty), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif ((opstr == "l.sdiv") or (opstr == "l.udiv") or (opstr == "l.srem") or (opstr == "l.urem")):
        return xa_be_x64_emit_divrem(opstr, d0_ty, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif ((opstr == "l.mulh") or (opstr == "l.umulh")):
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(nth(1, args), 11, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_load_op_gpr(nth(0, args), 0, loc_map, vmap, fr, None, data_map, __th_2)
        __th_4 = xa_be_x64_emit([(64 if (opstr == "l.mulh") else 63), 11], __th_3)
        return xa_be_x64_store_gpr(d0_xloc, 2, __th_4)
    elif (opstr == "l.select"):
        return xa_be_x64_emit_select(d0_xloc, nth(0, args), nth(1, args), nth(2, args), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.alloc"):
        return xa_be_x64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), None, valtbl, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.alloc.fill"):
        return xa_be_x64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), True, valtbl, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.addr"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([31, r_d, -8], __th_2)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    elif ((opstr == "l.load.imm") or (opstr == "l.load.vol") or (opstr == "l.load.acq") or (opstr == "l.load.sc")):
        return xa_be_x64_emit_load(d0_xloc, args, d0_ty, ((opstr == "l.load.acq") or (opstr == "l.load.sc")), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.loadx"):
        return xa_be_x64_emit_loadx(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    elif ((opstr == "l.store.rel") or (opstr == "l.store.sc")):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else "i64")
        rem = (tail(args) if al_truthy(has_ty) else args)
        if ((mty == "i16") and ((opstr == "l.store.rel") or (opstr == "l.store.sc"))):
            return xa_be_x64_emit_sub64_atomic("store", "i16", None, rem, loc_map, vmap, fr, data_map, st)
        else:
            return xa_be_x64_emit_store(args, (opstr == "l.store.sc"), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.storex"):
        return xa_be_x64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.store.wb"):
        return xa_be_x64_emit_store_wb(args, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.tc.load"):
        return xa_be_x64_emit_tc_load(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.tc.store"):
        return xa_be_x64_emit_tc_store(args, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.memcpy"):
        len_op = nth(2, args)
        imm_len_p = al_eq(xa_air_v_op_tag(len_op), sym("imm-i"))
        imm_n = (xa_air_v_op_arg1(len_op) if al_truthy(imm_len_p) else 0)
        if (al_truthy(imm_len_p) and (imm_n <= 0)):
            return st
        elif (al_truthy(imm_len_p) and (imm_n <= 64)):
            __th_1 = st
            __th_2 = xa_be_x64_emit_fixed_args_setup([nth(0, args), nth(1, args)], None, valtbl, loc_map, vmap, fr, data_map, __th_1)
            return xa_be_x64_emit_memcpy_imm(0, imm_n, __th_2)
        else:
            lq_r = xa_be_x64_new_lbl(".Lmcpq_", st)
            lq = head(lq_r)
            lb_r = xa_be_x64_new_lbl(".Lmcpb_", tail(lq_r))
            lb = head(lb_r)
            lbt_r = xa_be_x64_new_lbl(".Lmcpt_", tail(lb_r))
            lbt = head(lbt_r)
            lrep_r = xa_be_x64_new_lbl(".Lmcpr_", tail(lbt_r))
            lrep = head(lrep_r)
            ldn_r = xa_be_x64_new_lbl(".Lmcdn_", tail(lrep_r))
            ldn = head(ldn_r)
            __th_1 = tail(ldn_r)
            __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1)
            __th_3 = xa_be_x64_emit([28, 2, 2], __th_2)
            __th_4 = xa_be_x64_emit([5, "le", ldn], __th_3)
            __th_5 = xa_be_x64_emit([1, 1, 2], __th_4)
            __th_6 = xa_be_x64_emit([10, 1, 64], __th_5)
            __th_7 = xa_be_x64_emit([5, "ae", lrep], __th_6)
            __th_8 = xa_be_x64_emit([35, 1, 3], __th_7)
            __th_9 = xa_be_x64_emit([5, "e", lbt], __th_8)
            __th_10 = xa_be_x64_emit([0, lq], __th_9)
            __th_11 = xa_be_x64_emit([2, 11, 6, 0], __th_10)
            __th_12 = xa_be_x64_emit([3, 7, 0, 11], __th_11)
            __th_13 = xa_be_x64_emit([11, 6, 8], __th_12)
            __th_14 = xa_be_x64_emit([11, 7, 8], __th_13)
            __th_15 = xa_be_x64_emit([12, 1, 1], __th_14)
            __th_16 = xa_be_x64_emit([5, "ne", lq], __th_15)
            __th_17 = xa_be_x64_emit([0, lbt], __th_16)
            __th_18 = xa_be_x64_emit([31, 2, 7], __th_17)
            __th_19 = xa_be_x64_emit([5, "e", ldn], __th_18)
            __th_20 = xa_be_x64_emit([0, lb], __th_19)
            __th_21 = xa_be_x64_emit([38, 11, 6, 0], __th_20)
            __th_22 = xa_be_x64_emit([39, 7, 0, 11], __th_21)
            __th_23 = xa_be_x64_emit([11, 6, 1], __th_22)
            __th_24 = xa_be_x64_emit([11, 7, 1], __th_23)
            __th_25 = xa_be_x64_emit([12, 2, 1], __th_24)
            __th_26 = xa_be_x64_emit([5, "ne", lb], __th_25)
            __th_27 = xa_be_x64_emit([7, ldn], __th_26)
            __th_28 = xa_be_x64_emit([0, lrep], __th_27)
            __th_29 = xa_be_x64_emit([35, 1, 3], __th_28)
            __th_30 = xa_be_x64_emit([55], __th_29)
            __th_31 = xa_be_x64_emit([31, 2, 7], __th_30)
            __th_32 = xa_be_x64_emit([5, "e", ldn], __th_31)
            __th_33 = xa_be_x64_emit([1, 1, 2], __th_32)
            __th_34 = xa_be_x64_emit([54], __th_33)
            return xa_be_x64_emit([0, ldn], __th_34)
    elif (opstr == "l.memset"):
        lqw_r = xa_be_x64_new_lbl(".Lmsqw_", st)
        lqw = head(lqw_r)
        ltl_r = xa_be_x64_new_lbl(".Lmstl_", tail(lqw_r))
        ltl = head(ltl_r)
        lb_r = xa_be_x64_new_lbl(".Lmset_", tail(ltl_r))
        lb = head(lb_r)
        ldn_r = xa_be_x64_new_lbl(".Lmsdn_", tail(lb_r))
        ldn = head(ldn_r)
        __th_1 = tail(ldn_r)
        __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_x64_emit([28, 2, 2], __th_2)
        __th_4 = xa_be_x64_emit([5, "le", ldn], __th_3)
        __th_5 = xa_be_x64_emit([10, 2, 8], __th_4)
        __th_6 = xa_be_x64_emit([5, "l", ltl], __th_5)
        __th_7 = xa_be_x64_emit([31, 6, 255], __th_6)
        __th_8 = xa_be_x64_emit([4, 0, 72340172838076673], __th_7)
        __th_9 = xa_be_x64_emit([37, 0, 6], __th_8)
        __th_10 = xa_be_x64_emit([0, lqw], __th_9)
        __th_11 = xa_be_x64_emit([3, 7, 0, 0], __th_10)
        __th_12 = xa_be_x64_emit([11, 7, 8], __th_11)
        __th_13 = xa_be_x64_emit([12, 2, 8], __th_12)
        __th_14 = xa_be_x64_emit([10, 2, 8], __th_13)
        __th_15 = xa_be_x64_emit([5, "ge", lqw], __th_14)
        __th_16 = xa_be_x64_emit([0, ltl], __th_15)
        __th_17 = xa_be_x64_emit([28, 2, 2], __th_16)
        __th_18 = xa_be_x64_emit([5, "e", ldn], __th_17)
        __th_19 = xa_be_x64_emit([0, lb], __th_18)
        __th_20 = xa_be_x64_emit([39, 7, 0, 6], __th_19)
        __th_21 = xa_be_x64_emit([11, 7, 1], __th_20)
        __th_22 = xa_be_x64_emit([12, 2, 1], __th_21)
        __th_23 = xa_be_x64_emit([5, "ne", lb], __th_22)
        return xa_be_x64_emit([0, ldn], __th_23)
    elif (opstr == "l.fadd"):
        f32_p = (str(d0_ty) == "f32")
        return xa_be_x64_emit_xmm_binop_ex((118 if al_truthy(f32_p) else 86), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, ("f32" if al_truthy(f32_p) else "f64"), None, None)
    elif (opstr == "l.fsub"):
        f32_p = (str(d0_ty) == "f32")
        return xa_be_x64_emit_xmm_binop_ex(87, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, ("f32" if al_truthy(f32_p) else "f64"), f32_p, None)
    elif (opstr == "l.fmul"):
        f32_p = (str(d0_ty) == "f32")
        return xa_be_x64_emit_xmm_binop_ex((119 if al_truthy(f32_p) else 88), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, ("f32" if al_truthy(f32_p) else "f64"), None, None)
    elif (opstr == "l.fdiv"):
        f32_p = (str(d0_ty) == "f32")
        return xa_be_x64_emit_xmm_binop_ex(89, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, ("f32" if al_truthy(f32_p) else "f64"), f32_p, None)
    elif (opstr == "l.fsqrt"):
        f32_p = (str(d0_ty) == "f32")
        ety = ("f32" if al_truthy(f32_p) else "f64")
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) if (dx < 0) else st)
        s1 = xa_be_x64_load_op_xmm_typed(head(args), ety, tx, loc_map, vmap, fr, data_map, s0)
        s2 = (xa_be_x64_emit([116, tx, tx], s1) if al_truthy(f32_p) else s1)
        s3 = xa_be_x64_emit([90, tx, tx], s2)
        s4 = (xa_be_x64_emit([117, tx, tx], s3) if al_truthy(f32_p) else s3)
        s5 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s4)
        if (dx < 0):
            return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s5)
        else:
            return s5
    elif (opstr == "l.fma"):
        return xa_be_x64_emit_fma(d0_xloc, d0_ty, nth(0, args), nth(1, args), nth(2, args), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.fcmp"):
        return xa_be_x64_emit_fcmp(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.cvt.i64.f64"):
        dx = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dx if (dx >= 0) else 11)
        tx = xa_be_x64_pick_xmm_temp(None)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), __th_4))(xa_be_x64_emit([93, r_d, tx], __th_3)))(xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_2)))(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), __th_1)))(st)
        return xa_be_x64_store_gpr(d0_xloc, r_d, s0)
    elif (opstr == "l.cvt.f64.i64"):
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) if (dx < 0) else st)
        s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3))(xa_be_x64_emit([92, tx, 11], __th_2)))(xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, __th_1)))(s0)
        if (dx < 0):
            return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
        else:
            return s1
    elif (opstr == "l.cvt.f32.f64"):
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) if (dx < 0) else st)
        s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3))(xa_be_x64_emit([117, tx, tx], __th_2)))(xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1)))(s0)
        if (dx < 0):
            return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
        else:
            return s1
    elif (opstr == "l.cvt.f64.f32"):
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) if (dx < 0) else st)
        s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3))(xa_be_x64_emit([116, tx, tx], __th_2)))(xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1)))(s0)
        if (dx < 0):
            return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
        else:
            return s1
    elif (opstr == "l.popcnt"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        dty = str(d0_ty)
        s0 = xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, st)
        s1 = (xa_be_x64_emit([31, 11, 255], s0) if (dty == "i8") else (xa_be_x64_emit([31, 11, 65535], s0) if (dty == "i16") else (xa_be_x64_emit([56, 11, 11], s0) if (dty == "i32") else s0)))
        __th_1 = s1
        __th_2 = xa_be_x64_emit([69, r_d, 11], __th_1)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    elif (opstr == "l.ctz"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        lzero_r = xa_be_x64_new_lbl(".Lctz0_", st)
        lzero = head(lzero_r)
        ldn_r = xa_be_x64_new_lbl(".Lctzd_", tail(lzero_r))
        ldn = head(ldn_r)
        __th_1 = tail(ldn_r)
        __th_2 = xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([28, 11, 11], __th_2)
        __th_4 = xa_be_x64_emit([5, "e", lzero], __th_3)
        __th_5 = xa_be_x64_emit([78, r_d, 11], __th_4)
        __th_6 = xa_be_x64_emit([7, ldn], __th_5)
        __th_7 = xa_be_x64_emit([0, lzero], __th_6)
        __th_8 = xa_be_x64_emit([4, r_d, 64], __th_7)
        __th_9 = xa_be_x64_emit([0, ldn], __th_8)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_9)
    elif (opstr == "l.clz"):
        return xa_be_x64_emit_clz_clean(d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    elif (opstr == "l.bswap"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        t0 = xa_be_x64_pick_gpr_temp([r_d])
        tmp0 = xa_be_x64_fr_tmp0(fr)
        dty = str(d0_ty)
        if (dty == "i8"):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(r_d, "i8", True, __th_2)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        elif (dty == "i16"):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([138, r_d], __th_2)
            __th_4 = xa_be_x64_emit([35, r_d, 16], __th_3)
            __th_5 = xa_be_x64_wrap_reg_width(r_d, "i16", True, __th_4)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_5)
        elif (dty == "i32"):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([138, r_d], __th_2)
            __th_4 = xa_be_x64_wrap_reg_width(r_d, "i32", True, __th_3)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([3, 5, tmp0, t0], __th_1)
            __th_3 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_x64_emit([1, t0, r_d], __th_3)
            __th_5 = xa_be_x64_emit([138, t0], __th_4)
            __th_6 = xa_be_x64_emit([34, t0, 32], __th_5)
            __th_7 = xa_be_x64_emit([35, r_d, 32], __th_6)
            __th_8 = xa_be_x64_emit([138, r_d], __th_7)
            __th_9 = xa_be_x64_emit([25, r_d, t0], __th_8)
            __th_10 = xa_be_x64_emit([2, t0, 5, tmp0], __th_9)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_10)
    elif (opstr == "l.rotr32"):
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if ((dg >= 0) and (not (dg == 1))) else 11)
        dty = str(d0_ty)
        wrap_ty = ("i32" if (dty == "i32") else "i64")
        if al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")):
            ri = (dg if (dg >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(nth(0, args), ri, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([137, ri, (xa_air_v_op_arg1(nth(1, args)) % 32)], __th_2)
            __th_4 = xa_be_x64_wrap_reg_width(ri, wrap_ty, True, __th_3)
            return xa_be_x64_store_gpr(d0_xloc, ri, __th_4)
        else:
            a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(0, args)), loc_map, vmap, fr) if al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) else None)
            b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(1, args)), loc_map, vmap, fr) if al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) else None)
            ag = (-1 if (a_xloc is None) else xa_be_x64_op_gpr_id(a_xloc))
            bg = (-1 if (b_xloc is None) else xa_be_x64_op_gpr_id(b_xloc))
            f0 = ([r_d, 1, bg] if (bg >= 0) else [r_d, 1])
            forb = (cons(ag, f0) if (ag >= 0) else f0)
            t0 = xa_be_x64_pick_gpr_temp(forb)
            tmp0 = xa_be_x64_fr_tmp0(fr)
            tmp1 = xa_be_x64_fr_tmp1(fr)
            need_save_rcx = (not (dg == 1))
            s0 = xa_be_x64_emit([3, 5, tmp0, t0], st)
            s1 = (xa_be_x64_emit([3, 5, tmp1, 1], s0) if al_truthy(need_save_rcx) else s0)
            s2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: (lambda __th_12: (lambda __th_13: xa_be_x64_wrap_reg_width(r_d, wrap_ty, True, __th_13))(xa_be_x64_emit([25, r_d, t0], __th_12)))(xa_be_x64_emit([56, t0, t0], __th_11)))(xa_be_x64_emit([57, t0], __th_10)))(xa_be_x64_emit([31, 1, 31], __th_9)))(xa_be_x64_emit([11, 1, 32], __th_8)))(xa_be_x64_emit([61, 1], __th_7)))(xa_be_x64_emit([58, r_d], __th_6)))(xa_be_x64_emit([1, r_d, t0], __th_5)))(xa_be_x64_emit([31, 1, 31], __th_4)))(xa_be_x64_load_op_gpr(nth(1, args), 1, loc_map, vmap, fr, None, data_map, __th_3)))(xa_be_x64_emit([56, t0, t0], __th_2)))(xa_be_x64_load_op_gpr(nth(0, args), t0, loc_map, vmap, fr, None, data_map, __th_1)))(s1)
            s3 = (xa_be_x64_emit([2, 1, 5, tmp1], s2) if al_truthy(need_save_rcx) else s2)
            __th_1 = s3
            __th_2 = xa_be_x64_emit([2, t0, 5, tmp0], __th_1)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    elif (opstr == "l.cycles"):
        __th_1 = st
        __th_2 = xa_be_x64_emit([68], __th_1)
        __th_3 = xa_be_x64_emit([34, 2, 32], __th_2)
        __th_4 = xa_be_x64_emit([25, 0, 2], __th_3)
        return xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    elif (opstr == "l.cpu.has"):
        return xa_be_x64_emit_cpu_has(d0_xloc, args, fr, st)
    elif (opstr == "l.sys"):
        sys_regs = ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"]
        a0 = head(args)
        sys_args = ((lambda sname: (lambda snum: (raise_err(("Unknown Linux x86-64 syscall name in l.sys: " + sname)) if (snum is None) else cons([sym("imm-i"), snum], tail(args))))(xa_be_x64_sys_num(sname)))(string_downcase(xa_air_v_op_arg1(a0))) if al_eq(xa_air_v_op_tag(a0), sym("imm-sym")) else args)
        sp = xa_be_x64_mv_reg_pairs_typed(sys_args, sys_regs, None, loc_map, vmap, None, None)
        movs = (None if (head(sp) is None) else xa_air_ra_resolve_parcopy(head(sp), "r11"))
        __th_1 = (raise_err(("Syscall parcopy error: " + nth(1, movs))) if (pairp(movs) and al_eq(head(movs), sym("err"))) else xa_be_x64_emit_parcopy_movs(movs, fr, st))
        __th_2 = xa_be_x64_load_imm_typed_args(tail(sp), loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_x64_emit([53], __th_2)
        return xa_be_x64_store_gpr(d0_xloc, 0, __th_3)
    elif (opstr == "l.fence"):
        ord = (lambda h: ("sc" if (h is None) else str(tail(h))))(xa_air_v_get_attr(xa_air_inst_attrs(ins), "ord"))
        if ((ord == "sc") or (ord == "acqrel")):
            __th_1 = st
            __th_2 = xa_be_x64_emit([4, 11, 0], __th_1)
            return xa_be_x64_emit([73, 5, xa_be_x64_fr_tmp2(fr), 11], __th_2)
        else:
            return st
    elif (opstr == "l.spin-hint"):
        return xa_be_x64_emit([75], st)
    elif ((opstr == "l.xchg") or (opstr == "l.xadd")):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else str(d0_ty))
        rem = (tail(args) if al_truthy(has_ty) else args)
        if ((mty == "b1") or (mty == "i8") or (mty == "i16") or (mty == "i32") or (mty == "f32")):
            return xa_be_x64_emit_sub64_atomic(("xchg" if (opstr == "l.xchg") else "xadd"), mty, dsts, rem, loc_map, vmap, fr, data_map, st)
        else:
            op_base = nth(0, rem)
            op_off = nth(1, rem)
            op_val = nth(2, rem)
            dg = xa_be_x64_op_gpr_id(d0_xloc)
            t0 = (dg if (dg >= 0) else xa_be_x64_pick_gpr_temp(None))
            tmp0 = xa_be_x64_fr_tmp0(fr)
            lck_op = (73 if (opstr == "l.xchg") else 72)
            s0 = (xa_be_x64_emit([3, 5, tmp0, t0], st) if (dg < 0) else st)
            s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_store_gpr(d0_xloc, t0, __th_4))(xa_be_x64_emit([lck_op, 11, 0, t0], __th_3)))(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1)))(s0)
            if (dg < 0):
                return xa_be_x64_emit([2, t0, 5, tmp0], s1)
            else:
                return s1
    elif (opstr == "l.cas"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else str(d0_ty))
        rem = (tail(args) if al_truthy(has_ty) else args)
        if ((mty == "b1") or (mty == "i8") or (mty == "i16") or (mty == "i32") or (mty == "f32")):
            return xa_be_x64_emit_sub64_atomic("cas", mty, dsts, rem, loc_map, vmap, fr, data_map, st)
        else:
            op_base = nth(0, rem)
            op_off = nth(1, rem)
            op_old = nth(2, rem)
            op_new = nth(3, rem)
            og = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_old), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_old), sym("var")) else -1)
            t0 = xa_be_x64_pick_gpr_temp(([0, og] if (og >= 0) else [0]))
            tmp0 = xa_be_x64_fr_tmp0(fr)
            s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: xa_be_x64_store_gpr(d0_xloc, 0, __th_7))(xa_be_x64_emit([2, t0, 5, tmp0], __th_6)))(xa_be_x64_emit([74, 11, 0, t0], __th_5)))(xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_4)))(xa_be_x64_load_op_gpr(op_new, t0, loc_map, vmap, fr, None, data_map, __th_3)))(xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp0, t0], __th_1)))(st)
            if (xa_list_len(dsts) >= 2):
                d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
                d1g = xa_be_x64_op_gpr_id(d1_xloc)
                if (d1g >= 0):
                    __th_1 = s1
                    __th_2 = xa_be_x64_emit([140, "e", d1g], __th_1)
                    return xa_be_x64_emit([141, d1g], __th_2)
                else:
                    __th_1 = s1
                    __th_2 = xa_be_x64_emit([3, 5, tmp0, t0], __th_1)
                    __th_3 = xa_be_x64_emit([140, "e", t0], __th_2)
                    __th_4 = xa_be_x64_emit([141, t0], __th_3)
                    __th_5 = xa_be_x64_store_gpr(d1_xloc, t0, __th_4)
                    return xa_be_x64_emit([2, t0, 5, tmp0], __th_5)
            else:
                return s1
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number.
def xa_be_x64_sys_num(sname):
    if (sname == "read"):
        return 0
    elif (sname == "write"):
        return 1
    elif (sname == "open"):
        return 2
    elif (sname == "close"):
        return 3
    elif (sname == "stat"):
        return 4
    elif (sname == "fstat"):
        return 5
    elif (sname == "lstat"):
        return 6
    elif (sname == "poll"):
        return 7
    elif (sname == "lseek"):
        return 8
    elif (sname == "mmap"):
        return 9
    elif (sname == "mprotect"):
        return 10
    elif (sname == "munmap"):
        return 11
    elif (sname == "brk"):
        return 12
    elif (sname == "rt_sigaction"):
        return 13
    elif (sname == "ioctl"):
        return 16
    elif (sname == "pread64"):
        return 17
    elif (sname == "pwrite64"):
        return 18
    elif (sname == "pipe"):
        return 22
    elif (sname == "sched_yield"):
        return 24
    elif (sname == "dup"):
        return 32
    elif (sname == "dup2"):
        return 33
    elif (sname == "nanosleep"):
        return 35
    elif (sname == "getpid"):
        return 39
    elif (sname == "socket"):
        return 41
    elif (sname == "connect"):
        return 42
    elif (sname == "accept"):
        return 43
    elif (sname == "sendto"):
        return 44
    elif (sname == "recvfrom"):
        return 45
    elif (sname == "shutdown"):
        return 48
    elif (sname == "bind"):
        return 49
    elif (sname == "listen"):
        return 50
    elif (sname == "setsockopt"):
        return 54
    elif (sname == "getsockopt"):
        return 55
    elif (sname == "clone"):
        return 56
    elif (sname == "fork"):
        return 57
    elif (sname == "execve"):
        return 59
    elif (sname == "exit"):
        return 60
    elif (sname == "wait4"):
        return 61
    elif (sname == "kill"):
        return 62
    elif (sname == "fcntl"):
        return 72
    elif (sname == "flock"):
        return 73
    elif (sname == "fsync"):
        return 74
    elif (sname == "fdatasync"):
        return 75
    elif (sname == "ftruncate"):
        return 77
    elif (sname == "getcwd"):
        return 79
    elif (sname == "chdir"):
        return 80
    elif (sname == "rename"):
        return 82
    elif (sname == "mkdir"):
        return 83
    elif (sname == "rmdir"):
        return 84
    elif (sname == "unlink"):
        return 87
    elif (sname == "readlink"):
        return 89
    elif (sname == "chmod"):
        return 90
    elif (sname == "fchmod"):
        return 91
    elif (sname == "umask"):
        return 95
    elif (sname == "getrlimit"):
        return 97
    elif (sname == "getuid"):
        return 102
    elif (sname == "getgid"):
        return 104
    elif (sname == "geteuid"):
        return 107
    elif (sname == "getegid"):
        return 108
    elif (sname == "getppid"):
        return 110
    elif (sname == "prctl"):
        return 157
    elif (sname == "arch_prctl"):
        return 158
    elif (sname == "gettid"):
        return 186
    elif (sname == "futex"):
        return 202
    elif (sname == "getdents64"):
        return 217
    elif (sname == "clock_gettime"):
        return 228
    elif (sname == "exit_group"):
        return 231
    elif (sname == "openat"):
        return 257
    elif (sname == "mkdirat"):
        return 258
    elif (sname == "newfstatat"):
        return 262
    elif (sname == "unlinkat"):
        return 263
    elif (sname == "renameat"):
        return 264
    elif (sname == "readlinkat"):
        return 267
    elif (sname == "fchmodat"):
        return 268
    elif (sname == "ppoll"):
        return 271
    elif (sname == "accept4"):
        return 288
    elif (sname == "dup3"):
        return 292
    elif (sname == "pipe2"):
        return 293
    elif (sname == "prlimit64"):
        return 302
    elif (sname == "renameat2"):
        return 316
    elif (sname == "seccomp"):
        return 317
    elif (sname == "getrandom"):
        return 318
    elif (sname == "statx"):
        return 332
    elif (sname == "close_range"):
        return 436
    else:
        return None

# Exact hardware FMA (via rt_has_avx2_fma) + clean scalar fallback
def xa_be_x64_emit_fma(dst_xloc, d0_ty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st):
    ety = ("f32" if (str(d0_ty) == "f32") else "f64")
    return xa_be_x64_emit_hw_fma_core(None, ety, dst_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)

# Collect (dst-param-loc . src-arg-loc) parallel-copy pairs for variable arguments on a block edge.
def xa_be_x64_bref_var_pairs(bparams, arg_ops, vmap, loc_map, vrep_m, acc):
    if ((bparams is None) or (arg_ops is None)):
        return reverse(acc)
    else:
        p = head(bparams)
        aop = head(arg_ops)
        if (not al_eq(xa_air_v_op_tag(aop), sym("var"))):
            return xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
        else:
            dvid = xa_sb_get_val(xa_air_v_param_name(p), vmap)
            svid = xa_sb_get_val(xa_air_v_op_arg1(aop), vmap)
            if ((dvid is None) or (svid is None)):
                return xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
            else:
                dloc = xa_sb_get_val(dvid, loc_map)
                sloc = xa_sb_get_val(svid, loc_map)
                if ((dloc is None) or (sloc is None)):
                    return xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
                else:
                    return xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, cons(cons(xa_air_ra_parcopy_tag_loc(dvid, dloc, vrep_m), xa_air_ra_parcopy_tag_loc(svid, sloc, vrep_m)), acc))

# Resolve SSA block-argument variable transfers on an outgoing edge into a cycle-free move list.
def xa_be_x64_bref_edge_movs(bref, air_fn, ctx):
    bname = xa_air_v_op_arg1(bref)
    bargs = xa_air_v_op_arg2(bref)
    if (bargs is None):
        return None
    else:
        dst_bid = xa_sb_get_val(bname, nth(7, ctx))
        dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid)
        loc_map = nth(2, ctx)
        vmap = nth(3, ctx)
        vrep_m = xa_be_x64_fr_vrep_m(nth(4, ctx))
        pairs = xa_be_x64_bref_var_pairs(xa_air_blk_params(dblk), bargs, vmap, loc_map, vrep_m, None)
        if (pairs is None):
            return None
        else:
            movs = xa_air_ra_resolve_parcopy(pairs, "r11")
            if (pairp(movs) and al_eq(head(movs), sym("err"))):
                raise RuntimeError(("Edge parcopy error: " + nth(1, movs)))
            else:
                return movs

# Materialize constant block arguments into their target block-parameter locations on an outgoing edge.
def xa_be_x64_const_edge_args(bparams, arg_ops, loc_map, vmap, fr, data_map, st):
    if ((bparams is None) or (arg_ops is None)):
        return st
    else:
        p = head(bparams)
        aop = head(arg_ops)
        if al_eq(xa_air_v_op_tag(aop), sym("var")):
            return xa_be_x64_const_edge_args(tail(bparams), tail(arg_ops), loc_map, vmap, fr, data_map, st)
        else:
            ploc = xa_be_x64_vreg_loc(xa_air_v_param_name(p), loc_map, vmap, fr)
            box_p = xa_air_v_type_is_p(xa_air_v_param_type(p), "val")
            return xa_be_x64_const_edge_args(tail(bparams), tail(arg_ops), loc_map, vmap, fr, data_map, xa_be_x64_move_op_to_xloc(ploc, aop, loc_map, vmap, fr, box_p, data_map, st))

# Return true if a block reference passes any non-variable (constant) edge argument.
def xa_be_x64_edge_has_const_p(arg_ops):
    if (arg_ops is None):
        return None
    elif (not al_eq(xa_air_v_op_tag(head(arg_ops)), sym("var"))):
        return True
    else:
        return xa_be_x64_edge_has_const_p(tail(arg_ops))

# Check whether branching to a block reference requires emitting any variable or constant edge copies.
def xa_be_x64_bref_has_copies_p(bref, air_fn, ctx):
    bargs = xa_air_v_op_arg2(bref)
    if (bargs is None):
        return None
    else:
        return al_or(xa_be_x64_edge_has_const_p(bargs), lambda: pairp(xa_be_x64_bref_edge_movs(bref, air_fn, ctx)))

# Emit pre-resolved variable parcopy moves followed by constant argument materializations for an edge.
def xa_be_x64_emit_edge_copies_movs(movs, bref, air_fn, ctx, st):
    bname = xa_air_v_op_arg1(bref)
    bargs = xa_air_v_op_arg2(bref)
    bmap = nth(7, ctx)
    dst_bid = xa_sb_get_val(bname, bmap)
    fr = nth(4, ctx)
    st1 = xa_be_x64_emit_parcopy_movs(movs, fr, st)
    dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid)
    return xa_be_x64_const_edge_args(xa_air_blk_params(dblk), bargs, nth(2, ctx), nth(3, ctx), fr, nth(1, ctx), st1)

# Resolve and emit all variable and constant SSA block-argument transfers for one CFG edge.
def xa_be_x64_emit_edge_copies(src_bid, bref, air_fn, ctx, st):
    return xa_be_x64_emit_edge_copies_movs(xa_be_x64_bref_edge_movs(bref, air_fn, ctx), bref, air_fn, ctx, st)

# Emit edge copies for a block reference and jump to its label unless it falls through to next-bid.
def xa_be_x64_emit_jump_to_bref(src_bid, bref0, next_bid, air_fn, ctx, st):
    bjoin_m = nth(9, ctx)
    bref = (bref0 if (bjoin_m is None) else xa_be_x64_resolve_bref(bref0, bjoin_m, 6))
    bname = xa_air_v_op_arg1(bref)
    dst_bid = xa_sb_get_val(bname, nth(7, ctx))
    dst_lbl = xa_sb_get_val(dst_bid, nth(6, ctx))
    st1 = xa_be_x64_emit_edge_copies(src_bid, bref, air_fn, ctx, st)
    if ((not (next_bid is None)) and (dst_bid == next_bid)):
        return st1
    else:
        return xa_be_x64_emit([7, dst_lbl], st1)

# Materialize immediate arguments (with per-item boxing and f32/f64 typing) into target GPR/XMM regs.
def xa_be_x64_load_imm_typed_args(items, loc_map, vmap, fr, data_map, st):
    if (items is None):
        return st
    else:
        it = head(items)
        rname = nth(0, it)
        op = nth(1, it)
        box_p = nth(2, it)
        ety = nth(3, it)
        gid = xa_be_x64_gpr_id(rname)
        if (gid >= 0):
            return xa_be_x64_load_imm_typed_args(tail(items), loc_map, vmap, fr, data_map, xa_be_x64_load_const_reg(op, gid, box_p, data_map, st))
        else:
            xid = xa_be_x64_xmm_id(rname)
            return xa_be_x64_load_imm_typed_args(tail(items), loc_map, vmap, fr, data_map, xa_be_x64_load_op_xmm_typed(op, ety, xid, loc_map, vmap, fr, data_map, st))

# Split `ret` operands into GPR return items and FP/SIMD return items while preserving vector types.
def xa_be_x64_partition_ret_args(args, rets, valtbl, gacc, facc):
    if (args is None):
        return cons(reverse(gacc), reverse(facc))
    else:
        op = head(args)
        rty0 = (head(rets) if pairp(rets) else xa_air_v_op_type(op, valtbl))
        rty = (None if (rty0 is None) else (rty0 if pairp(rty0) else str(rty0)))
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (rty is None) else rty)))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        item = cons(op, rty)
        nrets = (tail(rets) if pairp(rets) else None)
        if al_truthy(fp_or_simd):
            return xa_be_x64_partition_ret_args(tail(args), nrets, valtbl, gacc, cons(item, facc))
        else:
            return xa_be_x64_partition_ret_args(tail(args), nrets, valtbl, cons(item, gacc), facc)

# Separate typed operands into register parcopy pairs (for vregs) and immediate load descriptors.
def xa_be_x64_typed_reg_pairs(items, regs, rk_simd_p, vmap, loc_map, reg_acc, imm_acc):
    if ((items is None) or (regs is None)):
        return cons(reverse(reg_acc), reverse(imm_acc))
    else:
        it = head(items)
        op = head(it)
        rty = tail(it)
        rname = head(regs)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (rty is None) else rty)))
        simd_p = (al_eq(rk, sym("simd")) if al_truthy(rk_simd_p) else None)
        box_p = (str(rty) == "val")
        if al_eq(xa_air_v_op_tag(op), sym("var")):
            loc0 = xa_sb_get_val(xa_sb_get_val(xa_air_v_op_arg1(op), vmap), loc_map)
            loc = ([sym("simd-slot"), nth(1, loc0)] if (al_truthy(simd_p) and al_truthy(xa_air_ra_raw_slot_p(loc0))) else loc0)
            return xa_be_x64_typed_reg_pairs(tail(items), tail(regs), rk_simd_p, vmap, loc_map, cons(cons(rname, loc), reg_acc), imm_acc)
        else:
            return xa_be_x64_typed_reg_pairs(tail(items), tail(regs), rk_simd_p, vmap, loc_map, reg_acc, cons([rname, op, box_p, rty], imm_acc))

# Store multi-value GPR return values at indices 4..7 into thread-context mv-roots (gs:[232..256]).
def xa_be_x64_store_mv_extra_typed(items, idx, loc_map, vmap, fr, data_map, st):
    if (items is None):
        return st
    elif (idx < 4):
        return xa_be_x64_store_mv_extra_typed(tail(items), al_wrap((idx + 1)), loc_map, vmap, fr, data_map, st)
    elif (not al_truthy(xa_be_x64_mv_off_ok_p(idx))):
        raise RuntimeError(("x64 MV return overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    else:
        it = head(items)
        op = head(it)
        box_p = (str(tail(it)) == "val")
        gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))))
        return xa_be_x64_store_mv_extra_typed(tail(items), al_wrap((idx + 1)), loc_map, vmap, fr, data_map, (lambda __th_1: (lambda __th_2: xa_be_x64_emit([71, gs_off, 11], __th_2))(xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, box_p, data_map, __th_1)))(st))

# Lower `ret`: populate xmm0..xmm7 and GPR return lanes (setting gs:[216]/gs:[224] for MV returns
# or clearing gs:[224] for single returns), run profiler exit + epilogue, and emit `ret`.
def xa_be_x64_emit_ret(args, air_fn, ctx, st):
    fr = nth(4, ctx)
    loc_map = nth(2, ctx)
    vmap = nth(3, ctx)
    data_map = nth(1, ctx)
    valtbl = xa_air_fn_valtbl(air_fn)
    part = xa_be_x64_partition_ret_args(args, xa_air_fn_rets(air_fn), valtbl, None, None)
    gpr_items = head(part)
    fp_items = tail(part)
    _fp_chk = (None if al_truthy(xa_be_x64_fp_ret_count_ok_p(xa_list_len(fp_items))) else raise_err(("x64 ret FP overflow: max 8 FP/SIMD return regs, got " + str(xa_list_len(fp_items)))))
    tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"]
    fp_sp = (cons(None, None) if (fp_items is None) else xa_be_x64_typed_reg_pairs(fp_items, tfp, True, vmap, loc_map, None, None))
    fp_movs = (None if (head(fp_sp) is None) else xa_air_ra_resolve_parcopy(head(fp_sp), "r11"))
    st_fp = (raise_err(("Ret FP parcopy error: " + nth(1, fp_movs))) if (pairp(fp_movs) and al_eq(head(fp_movs), sym("err"))) else (lambda __th_1: (lambda __th_2: xa_be_x64_load_imm_typed_args(tail(fp_sp), loc_map, vmap, fr, data_map, __th_2))(xa_be_x64_emit_parcopy_movs(fp_movs, fr, __th_1)))(st))
    ng = xa_list_len(gpr_items)
    if (ng == 0):
        __th_1 = st_fp
        __th_2 = xa_be_x64_emit([4, 0, 7], __th_1)
        __th_3 = xa_be_x64_emit([150, 224, 0], __th_2)
        __th_4 = xa_be_x64_emit_prof_exit(fr, __th_3)
        __th_5 = xa_be_x64_emit_epilogue(fr, __th_4)
        return xa_be_x64_emit([21], __th_5)
    elif (ng == 1):
        it0 = head(gpr_items)
        a0 = head(it0)
        box0 = (str(tail(it0)) == "val")
        __th_1 = st_fp
        __th_2 = xa_be_x64_load_op_gpr(a0, 0, loc_map, vmap, fr, box0, data_map, __th_1)
        __th_3 = xa_be_x64_emit([150, 224, 0], __th_2)
        __th_4 = xa_be_x64_emit_prof_exit(fr, __th_3)
        __th_5 = xa_be_x64_emit_epilogue(fr, __th_4)
        return xa_be_x64_emit([21], __th_5)
    else:
        st1 = xa_be_x64_store_mv_extra_typed(gpr_items, 0, loc_map, vmap, fr, data_map, st_fp)
        mv_pairs = xa_be_x64_typed_reg_pairs(gpr_items, ["rax", "rdx", "rcx", "r8"], None, vmap, loc_map, None, None)
        reg_pairs = head(mv_pairs)
        imm_items = tail(mv_pairs)
        movs = (None if (reg_pairs is None) else xa_air_ra_resolve_parcopy(reg_pairs, "r11"))
        st2 = (raise_err(("Ret MV parcopy error: " + nth(1, movs))) if (pairp(movs) and al_eq(head(movs), sym("err"))) else xa_be_x64_emit_parcopy_movs(movs, fr, st1))
        st3 = xa_be_x64_load_imm_typed_args(imm_items, loc_map, vmap, fr, data_map, st2)
        frameless_p = xa_be_x64_fr_frameless_p(fr)
        st4 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([71, 224, 11], __th_4))(xa_be_x64_emit(([14, 11, 4, 8] if al_truthy(frameless_p) else [14, 11, 5, 16]), __th_3)))(xa_be_x64_emit([71, 216, 11], __th_2)))(xa_be_x64_emit([4, 11, ng], __th_1)))(st3)
        __th_1 = st4
        __th_2 = xa_be_x64_emit_prof_exit(fr, __th_1)
        __th_3 = xa_be_x64_emit_epilogue(fr, __th_2)
        return xa_be_x64_emit([21], __th_3)

# Store extra multi-value catch-ret operands (index >= 4) into thread-context mv-roots (gs:[232..256]).
def xa_be_x64_store_mv_extra(args, idx, box_p, loc_map, vmap, fr, data_map, st):
    if (args is None):
        return st
    elif (idx < 4):
        return xa_be_x64_store_mv_extra(tail(args), al_wrap((idx + 1)), box_p, loc_map, vmap, fr, data_map, st)
    elif (not al_truthy(xa_be_x64_mv_off_ok_p(idx))):
        raise RuntimeError(("x64 MV catch-ret overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    else:
        gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))))
        return xa_be_x64_store_mv_extra(tail(args), al_wrap((idx + 1)), box_p, loc_map, vmap, fr, data_map, (lambda __th_1: (lambda __th_2: xa_be_x64_emit([71, gs_off, 11], __th_2))(xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, box_p, data_map, __th_1)))(st))

# Partition operands for MV catch-ret or l.sys into fixed-register parcopy pairs and immediate items.
def xa_be_x64_mv_reg_pairs_typed(args, regs, box_p, loc_map, vmap, reg_acc, imm_acc):
    if ((args is None) or (regs is None)):
        return cons(reverse(reg_acc), reverse(imm_acc))
    else:
        op = head(args)
        rname = head(regs)
        if al_eq(xa_air_v_op_tag(op), sym("var")):
            loc = xa_sb_get_val(xa_sb_get_val(xa_air_v_op_arg1(op), vmap), loc_map)
            return xa_be_x64_mv_reg_pairs_typed(tail(args), tail(regs), box_p, loc_map, vmap, cons(cons(rname, loc), reg_acc), imm_acc)
        else:
            return xa_be_x64_mv_reg_pairs_typed(tail(args), tail(regs), box_p, loc_map, vmap, reg_acc, cons([rname, op, box_p, "val"], imm_acc))

# Forward an active multi-value return across a frame-retaining tailcall by re-stamping
# gs:[224] with the caller's expected rsp before running epilogue and `ret`.
def xa_be_x64_emit_mv_fwd_epilogue(fr, st):
    lskip_r = xa_be_x64_new_lbl(".Lmvfw_", st)
    lskip = head(lskip_r)
    __th_1 = tail(lskip_r)
    __th_2 = xa_be_x64_emit([70, 9, 224], __th_1)
    __th_3 = xa_be_x64_emit([22, 9, 4], __th_2)
    __th_4 = xa_be_x64_emit([5, "ne", lskip], __th_3)
    __th_5 = xa_be_x64_emit([14, 9, 5, 16], __th_4)
    __th_6 = xa_be_x64_emit([71, 224, 9], __th_5)
    __th_7 = xa_be_x64_emit([0, lskip], __th_6)
    __th_8 = xa_be_x64_emit_prof_exit(fr, __th_7)
    __th_9 = xa_be_x64_emit_epilogue(fr, __th_8)
    return xa_be_x64_emit([21], __th_9)

# Lower tailcall.clo: inline tag-4/arity check + true tail jump for matching closures,
# falling back to GC-staged rt_call_clo + MV-forwarding epilogue for variadic or mismatched calls.
def xa_be_x64_emit_tailcall_clo(args, air_fn, ctx, st):
    op_clo = head(args)
    cargs = tail(args)
    argc = xa_list_len(cargs)
    fr = nth(4, ctx)
    loc_map = nth(2, ctx)
    vmap = nth(3, ctx)
    data_map = nth(1, ctx)
    valtbl = xa_air_fn_valtbl(air_fn)
    lslow_r = xa_be_x64_new_lbl(".Ltcslw_", st)
    lslow = head(lslow_r)
    st0 = tail(lslow_r)
    st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: xa_be_x64_emit([5, "ne", lslow], __th_8))(xa_be_x64_emit([10, 11, argc], __th_7)))(xa_be_x64_emit([2, 11, 11, 12], __th_6)))(xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_5)))(xa_be_x64_emit([5, "ne", lslow], __th_4)))(xa_be_x64_emit([10, 11, 4], __th_3)))(xa_be_x64_emit([31, 11, 7], __th_2)))(xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st0)
    clo_pair = ([cons("r10", xa_sb_get_val(xa_sb_get_val(xa_air_v_op_arg1(op_clo), vmap), loc_map))] if al_eq(xa_air_v_op_tag(op_clo), sym("var")) else None)
    st2 = xa_be_x64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1)
    st3 = (st2 if al_eq(xa_air_v_op_tag(op_clo), sym("var")) else xa_be_x64_load_op_gpr(op_clo, 10, loc_map, vmap, fr, None, data_map, st2))
    st4 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([60, 11], __th_4))(xa_be_x64_emit([2, 11, 10, 4], __th_3)))(xa_be_x64_emit_epilogue(fr, __th_2)))(xa_be_x64_emit_prof_exit(fr, __th_1)))(st3)
    st5 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: xa_be_x64_scrub_stage_slots(argc, fr, __th_9))(xa_be_x64_emit([9, "rt_call_clo"], __th_8)))(xa_be_x64_emit([71, 224, 11], __th_7)))(xa_be_x64_emit([4, 11, 0], __th_6)))(xa_be_x64_emit(([4, 2, 0] if (argc == 0) else [14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_5)))(xa_be_x64_emit([4, 6, argc], __th_4)))(xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, __th_3)))(xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, __th_2)))(xa_be_x64_emit([0, lslow], __th_1)))(st4)
    return xa_be_x64_emit_mv_fwd_epilogue(fr, st5)

# Lower a sparse `switch` terminator as a linear chain of compare-and-branch arm checks.
def xa_be_x64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, arms, def_bref, next_bid, air_fn, ctx, st):
    if (arms is None):
        return xa_be_x64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, st)
    else:
        arm = head(arms)
        key = xa_air_v_op_arg1(arm)
        bref = xa_air_v_op_arg2(arm)
        bname = xa_air_v_op_arg1(bref)
        dst_bid = xa_sb_get_val(bname, nth(7, ctx))
        dst_lbl = xa_sb_get_val(dst_bid, nth(6, ctx))
        fr = nth(4, ctx)
        loc_map = nth(2, ctx)
        vmap = nth(3, ctx)
        data_map = nth(1, ctx)
        key_op = ([sym("imm-sym"), key] if stringp(key) else ([sym("imm-i"), key] if al_truthy(scrut_val_p) else [sym("imm-i"), key]))
        sg = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_scrut), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_scrut), sym("var")) else -1)
        movs = xa_be_x64_bref_edge_movs(bref, air_fn, ctx)
        has_ec = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(bref)), lambda: pairp(movs))
        st_cmp = ((lambda kval: xa_be_x64_emit([10, sg, kval], st))(((key * 8) if al_truthy(scrut_val_p) else key)) if ((sg >= 0) and numberp(key) and al_truthy((lambda kval: (xa_be_x64_i32_fits(kval) if (not (kval is None)) else None))((((key * 8) if al_truthy(xa_be_x64_fixnum_fits(key)) else None) if al_truthy(scrut_val_p) else key)))) else ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([22, sg, 11], __th_2))(xa_be_x64_load_const_reg(key_op, 11, scrut_val_p, data_map, __th_1)))(st) if (sg >= 0) else (lambda t0, tmp0: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_x64_emit([2, t0, 5, tmp0], __th_5))(xa_be_x64_emit([22, t0, 11], __th_4)))(xa_be_x64_load_const_reg(key_op, 11, scrut_val_p, data_map, __th_3)))(xa_be_x64_load_op_gpr(op_scrut, t0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_x64_emit([3, 5, tmp0, t0], __th_1)))(st))(xa_be_x64_pick_gpr_temp(None), xa_be_x64_fr_tmp0(fr))))
        if (not al_truthy(has_ec)):
            return xa_be_x64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, tail(arms), def_bref, next_bid, air_fn, ctx, xa_be_x64_emit([5, "e", dst_lbl], st_cmp))
        else:
            lnxt_r = xa_be_x64_new_lbl(".Lswn_", st_cmp)
            lnxt = head(lnxt_r)
            st2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_x64_emit([0, lnxt], __th_4))(xa_be_x64_emit([7, dst_lbl], __th_3)))(xa_be_x64_emit_edge_copies_movs(movs, bref, air_fn, ctx, __th_2)))(xa_be_x64_emit([5, "ne", lnxt], __th_1)))(tail(lnxt_r))
            return xa_be_x64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, tail(arms), def_bref, next_bid, air_fn, ctx, st2)

# Assign unique jump-table trampoline labels for each distinct switch key (keeping first arm on duplicates).
def xa_be_x64_jtbl_prep_arms(src_bid, arms, kmap, tramps, ctx, st):
    if (arms is None):
        return [kmap, reverse(tramps), st]
    else:
        arm = head(arms)
        key = xa_air_v_op_arg1(arm)
        bref = xa_air_v_op_arg2(arm)
        if al_truthy(xa_sb_has_p(key, kmap)):
            return xa_be_x64_jtbl_prep_arms(src_bid, tail(arms), kmap, tramps, ctx, st)
        else:
            bname = xa_air_v_op_arg1(bref)
            dst_bid = xa_sb_get_val(bname, nth(7, ctx))
            dst_lbl = xa_sb_get_val(dst_bid, nth(6, ctx))
            lp = xa_be_x64_new_data_lbl("xjta_", st)
            tlbl = head(lp)
            return xa_be_x64_jtbl_prep_arms(src_bid, tail(arms), xa_sb_put(key, tlbl, kmap), cons([tlbl, bref, dst_lbl], tramps), ctx, tail(lp))

# Emit contiguous 8-byte label relocation entries in .data for a dense switch jump table.
def xa_be_x64_emit_jtbl_data(cur, lim, kmap, def_target, cm):
    if (cur >= lim):
        return cm
    else:
        hit = xa_sb_get_val(cur, kmap)
        return xa_be_x64_emit_jtbl_data((cur + 1), lim, kmap, def_target, xa_cmod_emit_data([47, (def_target if (hit is None) else hit)], cm))

# Emit per-arm jump-table landing pads that execute SSA edge copies before jumping to the target block.
def xa_be_x64_emit_jtbl_tramps(src_bid, tramps, air_fn, ctx, st):
    if (tramps is None):
        return st
    else:
        tr = head(tramps)
        tlbl = nth(0, tr)
        bref = nth(1, tr)
        dst_lbl = nth(2, tr)
        st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([7, dst_lbl], __th_3))(xa_be_x64_emit_edge_copies(src_bid, bref, air_fn, ctx, __th_2)))(xa_be_x64_emit([0, tlbl], __th_1)))(st)
        return xa_be_x64_emit_jtbl_tramps(src_bid, tail(tramps), air_fn, ctx, st1)

# Lower a dense integer `switch` into an O(1) bounds-checked jump table (handling fixnum tag check/untag
# for val scrutinees, indirect `jmp r11`, and safe temp restoration on both arm and default paths).
def xa_be_x64_emit_switch_jtbl(src_bid, info, next_bid, air_fn, ctx, st):
    op_scrut = nth(0, info)
    scrut_val_p = nth(1, info)
    mn = nth(2, info)
    span = nth(3, info)
    arms = nth(4, info)
    def_bref = nth(5, info)
    fr = nth(4, ctx)
    loc_map = nth(2, ctx)
    vmap = nth(3, ctx)
    data_map = nth(1, ctx)
    bmap = nth(7, ctx)
    blk_lbl_map = nth(6, ctx)
    dl_r = xa_be_x64_new_lbl(".Lswdr_", st)
    def_entry = head(dl_r)
    dt_r = xa_be_x64_new_data_lbl("xjtd_", tail(dl_r))
    def_target = head(dt_r)
    pr = xa_be_x64_jtbl_prep_arms(src_bid, arms, {}, None, ctx, tail(dt_r))
    kmap = nth(0, pr)
    tramps = nth(1, pr)
    st1 = nth(2, pr)
    jlp = xa_be_x64_new_data_lbl("xjtbl_", st1)
    jtbl_lbl = head(jlp)
    st2 = tail(jlp)
    cm1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit_jtbl_data(mn, (mn + span), kmap, def_target, __th_3))(xa_cmod_emit_data([0, jtbl_lbl], __th_2)))(xa_cmod_emit_data([50], __th_1)))(nth(2, st2))
    st3 = [nth(0, st2), nth(1, st2), cm1]
    t0 = xa_be_x64_pick_gpr_temp(None)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    st4 = (lambda __th_1: (lambda __th_2: xa_be_x64_load_op_gpr(op_scrut, t0, loc_map, vmap, fr, None, data_map, __th_2))(xa_be_x64_emit([3, 5, tmp0, t0], __th_1)))(st3)
    st5 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([36, t0, 3], __th_3))(xa_be_x64_emit([5, "ne", def_entry], __th_2)))(xa_be_x64_emit([13, t0, 7], __th_1)))(st4) if al_truthy(scrut_val_p) else st4)
    st6 = (st5 if (mn == 0) else (xa_be_x64_emit([12, t0, mn], st5) if al_truthy(xa_be_x64_i32_fits(mn)) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([24, t0, 11], __th_2))(xa_be_x64_emit([4, 11, mn], __th_1)))(st5)))
    st7 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: xa_be_x64_emit([0, def_target], __th_10))(xa_be_x64_emit([2, t0, 5, tmp0], __th_9)))(xa_be_x64_emit([0, def_entry], __th_8)))(xa_be_x64_emit_jtbl_tramps(src_bid, tramps, air_fn, ctx, __th_7)))(xa_be_x64_emit([60, 11], __th_6)))(xa_be_x64_emit([2, t0, 5, tmp0], __th_5)))(xa_be_x64_emit([44, 11, 11, t0], __th_4)))(xa_be_x64_emit([15, 11, jtbl_lbl], __th_3)))(xa_be_x64_emit([5, "ae", def_entry], __th_2)))(xa_be_x64_emit([10, t0, span], __th_1)))(st6)
    return xa_be_x64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, st7)

# Return the logical inverse of an x86-64 condition code (e.g. "e" <-> "ne", "l" <-> "ge").
def xa_be_x64_invert_cc(cc):
    if (cc == "e"):
        return "ne"
    elif (cc == "ne"):
        return "e"
    elif (cc == "l"):
        return "ge"
    elif (cc == "ge"):
        return "l"
    elif (cc == "le"):
        return "g"
    elif (cc == "g"):
        return "le"
    elif (cc == "b"):
        return "ae"
    elif (cc == "ae"):
        return "b"
    elif (cc == "be"):
        return "a"
    elif (cc == "a"):
        return "be"
    elif (cc == "o"):
        return "no"
    elif (cc == "no"):
        return "o"
    elif (cc == "s"):
        return "ns"
    elif (cc == "ns"):
        return "s"
    else:
        return "ne"

# Emit a conditional branch from live RFLAGS with fallthrough optimization and minimal edge-copy blocks.
def xa_be_x64_emit_cc_br(cc, bid, tbref0, fbref0, next_bid, air_fn, ctx, st):
    blk_lbl_map = nth(6, ctx)
    bmap = nth(7, ctx)
    bjoin_m = nth(9, ctx)
    tbref = (tbref0 if (bjoin_m is None) else xa_be_x64_resolve_bref(tbref0, bjoin_m, 6))
    fbref = (fbref0 if (bjoin_m is None) else xa_be_x64_resolve_bref(fbref0, bjoin_m, 6))
    tbid = xa_sb_get_val(xa_air_v_op_arg1(tbref), bmap)
    fbid = xa_sb_get_val(xa_air_v_op_arg1(fbref), bmap)
    tlbl = xa_sb_get_val(tbid, blk_lbl_map)
    flbl = xa_sb_get_val(fbid, blk_lbl_map)
    tmovs = xa_be_x64_bref_edge_movs(tbref, air_fn, ctx)
    fmovs = xa_be_x64_bref_edge_movs(fbref, air_fn, ctx)
    tec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(tbref)), lambda: pairp(tmovs))
    fec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(fbref)), lambda: pairp(fmovs))
    inv_cc = xa_be_x64_invert_cc(cc)
    if ((not al_truthy(tec_p)) and (not al_truthy(fec_p))):
        if ((not (next_bid is None)) and (fbid == next_bid)):
            return xa_be_x64_emit([5, cc, tlbl], st)
        elif ((not (next_bid is None)) and (tbid == next_bid)):
            return xa_be_x64_emit([5, inv_cc, flbl], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([5, cc, tlbl], __th_1)
            return xa_be_x64_emit([7, flbl], __th_2)
    elif (al_truthy(tec_p) and (not al_truthy(fec_p))):
        st1 = (lambda __th_1: (lambda __th_2: xa_be_x64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2))(xa_be_x64_emit([5, inv_cc, flbl], __th_1)))(st)
        if ((not (next_bid is None)) and (tbid == next_bid)):
            return st1
        else:
            return xa_be_x64_emit([7, tlbl], st1)
    elif ((not al_truthy(tec_p)) and al_truthy(fec_p)):
        st1 = (lambda __th_1: (lambda __th_2: xa_be_x64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_2))(xa_be_x64_emit([5, cc, tlbl], __th_1)))(st)
        if ((not (next_bid is None)) and (fbid == next_bid)):
            return st1
        else:
            return xa_be_x64_emit([7, flbl], st1)
    else:
        lf_r = xa_be_x64_new_lbl(".Lbrf_", st)
        lf = head(lf_r)
        st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_x64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_5))(xa_be_x64_emit([0, lf], __th_4)))(xa_be_x64_emit([7, tlbl], __th_3)))(xa_be_x64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2)))(xa_be_x64_emit([5, inv_cc, lf], __th_1)))(tail(lf_r))
        if ((not (next_bid is None)) and (fbid == next_bid)):
            return st1
        else:
            return xa_be_x64_emit([7, flbl], st1)

# Emit the 2-branch RFLAGS sequence required for compound IEEE-754 predicates (oeq, une, ord, uno) after ucomisd.
def xa_be_x64_emit_fcmp2_br(pred, bid, tbref0, fbref0, next_bid, air_fn, ctx, st):
    blk_lbl_map = nth(6, ctx)
    bmap = nth(7, ctx)
    bjoin_m = nth(9, ctx)
    tbref = (tbref0 if (bjoin_m is None) else xa_be_x64_resolve_bref(tbref0, bjoin_m, 6))
    fbref = (fbref0 if (bjoin_m is None) else xa_be_x64_resolve_bref(fbref0, bjoin_m, 6))
    tbid = xa_sb_get_val(xa_air_v_op_arg1(tbref), bmap)
    fbid = xa_sb_get_val(xa_air_v_op_arg1(fbref), bmap)
    tlbl = xa_sb_get_val(tbid, blk_lbl_map)
    flbl = xa_sb_get_val(fbid, blk_lbl_map)
    tmovs = xa_be_x64_bref_edge_movs(tbref, air_fn, ctx)
    fmovs = xa_be_x64_bref_edge_movs(fbref, air_fn, ctx)
    tec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(tbref)), lambda: pairp(tmovs))
    fec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(fbref)), lambda: pairp(fmovs))
    tr_r = (xa_be_x64_new_lbl(".Lft_", st) if al_truthy(tec_p) else cons(tlbl, st))
    t_edge = head(tr_r)
    fr_r = (xa_be_x64_new_lbl(".Lff_", tail(tr_r)) if al_truthy(fec_p) else cons(flbl, tail(tr_r)))
    f_edge = head(fr_r)
    s0 = tail(fr_r)
    s1 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([7, f_edge], __th_3))(xa_be_x64_emit([5, "e", t_edge], __th_2)))(xa_be_x64_emit([5, "b", f_edge], __th_1)))(s0) if ((pred == "oeq") or (pred == "eq")) else ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([7, f_edge], __th_3))(xa_be_x64_emit([5, "b", t_edge], __th_2)))(xa_be_x64_emit([5, "ne", t_edge], __th_1)))(s0) if ((pred == "une") or (pred == "ne")) else ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([7, f_edge], __th_3))(xa_be_x64_emit([5, "ae", t_edge], __th_2)))(xa_be_x64_emit([5, "ne", t_edge], __th_1)))(s0) if (pred == "ord") else (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_x64_emit([7, f_edge], __th_3))(xa_be_x64_emit([5, "b", t_edge], __th_2)))(xa_be_x64_emit([5, "ne", f_edge], __th_1)))(s0))))
    s2 = ((lambda st1: (st1 if ((not (next_bid is None)) and (tbid == next_bid) and (not al_truthy(fec_p))) else xa_be_x64_emit([7, tlbl], st1)))((lambda __th_1: (lambda __th_2: xa_be_x64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2))(xa_be_x64_emit([0, t_edge], __th_1)))(s1)) if al_truthy(tec_p) else s1)
    if al_truthy(fec_p):
        st2 = (lambda __th_1: (lambda __th_2: xa_be_x64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_2))(xa_be_x64_emit([0, f_edge], __th_1)))(s2)
        if ((not (next_bid is None)) and (fbid == next_bid)):
            return st2
        else:
            return xa_be_x64_emit([7, flbl], st2)
    else:
        return s2

# Worklist-based traversal counting vreg occurrences across operands, block refs, and switch arms.
def xa_be_x64_count_ops_wl(wl, m):
    if (wl is None):
        return m
    else:
        op = head(wl)
        rest = tail(wl)
        tag = xa_air_v_op_tag(op)
        if al_eq(tag, sym("var")):
            vn = xa_air_v_op_arg1(op)
            c = xa_sb_get_val(vn, m)
            return xa_be_x64_count_ops_wl(rest, xa_sb_put(vn, (1 if (c is None) else al_wrap((c + 1))), m))
        elif al_eq(tag, sym("blk-ref")):
            return xa_be_x64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(op), rest), m)
        elif al_eq(tag, sym("sw-arm")):
            bref = xa_air_v_op_arg2(op)
            return xa_be_x64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(bref), rest), m)
        else:
            return xa_be_x64_count_ops_wl(rest, m)

# Accumulate vreg use counts across all instructions in a block.
def xa_be_x64_count_insts_uses(insts, i, n, m):
    if (i >= n):
        return m
    else:
        ins = xa_air_v_inst_at(insts, i)
        return xa_be_x64_count_insts_uses(insts, al_wrap((i + 1)), n, xa_be_x64_count_ops_wl(xa_air_inst_args(ins), m))

# Compute per-vreg use counts across a whole function to identify single-use compare/ovf flags for branch fusion.
def xa_be_x64_count_fn_uses_blks(blks, i, n, m):
    if (i >= n):
        return m
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        m1 = xa_be_x64_count_insts_uses(insts, 0, xa_air_v_ninsts(insts), m)
        tm = xa_air_blk_term(blk)
        m2 = (m1 if (tm is None) else xa_be_x64_count_ops_wl(xa_air_term_args(tm), m1))
        return xa_be_x64_count_fn_uses_blks(blks, al_wrap((i + 1)), n, m2)

def xa_be_x64_bref_var_count_loop(cname, ops, acc):
    if (ops is None):
        return acc
    else:
        op = head(ops)
        return xa_be_x64_bref_var_count_loop(cname, tail(ops), (al_wrap((acc + 1)) if (al_eq(xa_air_v_op_tag(op), sym("var")) and (xa_air_v_op_arg1(op) == cname)) else acc))

def xa_be_x64_bref_subst_safe_loop(cname, bparams, ops):
    if ((bparams is None) or (ops is None)):
        return True
    elif (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) and (xa_air_v_op_arg1(head(ops)) == cname) and al_truthy(xa_air_v_type_is_p(xa_air_v_param_type(head(bparams)), "val"))):
        return None
    else:
        return xa_be_x64_bref_subst_safe_loop(cname, tail(bparams), tail(ops))

def xa_be_x64_bref_subst_safe_p(cname, bref, air_fn, bmap):
    bname = xa_air_v_op_arg1(bref)
    bargs = xa_air_v_op_arg2(bref)
    if (bargs is None):
        return True
    else:
        dst_bid = xa_sb_get_val(bname, bmap)
        dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid)
        return xa_be_x64_bref_subst_safe_loop(cname, xa_air_blk_params(dblk), bargs)

def xa_be_x64_bref_subst_args(cname, imm_val, ops, acc):
    if (ops is None):
        return reverse(acc)
    else:
        op = head(ops)
        return xa_be_x64_bref_subst_args(cname, imm_val, tail(ops), cons(([sym("imm-i"), imm_val] if (al_eq(xa_air_v_op_tag(op), sym("var")) and (xa_air_v_op_arg1(op) == cname)) else op), acc))

def xa_be_x64_bref_subst(cname, imm_val, bref):
    bargs = xa_air_v_op_arg2(bref)
    if (bargs is None):
        return bref
    else:
        return [sym("blk-ref"), xa_air_v_op_arg1(bref), xa_be_x64_bref_subst_args(cname, imm_val, bargs, None)]

# Check if (l.and ...) + (l.eq/l.ne t 0) can fuse into a single x86 test + jcc
def xa_be_x64_and_test_info(prev_ins, last_ins, use_cnt_m, loc_map, vmap, fr):
    lop = str(xa_air_inst_op(last_ins))
    if (not ((lop == "l.eq") or (lop == "l.ne"))):
        return None
    else:
        largs = xa_air_inst_args(last_ins)
        la0 = nth(0, largs)
        la1 = nth(1, largs)
        tname = (xa_air_v_op_arg1(la0) if (al_eq(xa_air_v_op_tag(la0), sym("var")) and al_eq(xa_air_v_op_tag(la1), sym("imm-i")) and (xa_air_v_op_arg1(la1) == 0)) else (xa_air_v_op_arg1(la1) if (al_eq(xa_air_v_op_tag(la1), sym("var")) and al_eq(xa_air_v_op_tag(la0), sym("imm-i")) and (xa_air_v_op_arg1(la0) == 0)) else None))
        if ((tname is None) or (not (xa_sb_get_val(tname, use_cnt_m) == 1)) or (not (str(xa_air_inst_op(prev_ins)) == "l.and"))):
            return None
        else:
            pdsts = xa_air_inst_dsts(prev_ins)
            if (not (pairp(pdsts) and (tail(pdsts) is None) and (xa_air_v_dst_name(head(pdsts)) == tname) and al_truthy(xa_be_x64_w64_p(str(xa_air_v_dst_type(head(pdsts))))))):
                return None
            else:
                pargs = xa_air_inst_args(prev_ins)
                p0 = nth(0, pargs)
                p1 = nth(1, pargs)
                cc = ("e" if (lop == "l.eq") else "ne")
                if (al_eq(xa_air_v_op_tag(p1), sym("imm-i")) and al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(p1)))):
                    return [sym("imm"), cc, p0, xa_air_v_op_arg1(p1)]
                elif (al_eq(xa_air_v_op_tag(p0), sym("imm-i")) and al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(p0)))):
                    return [sym("imm"), cc, p1, xa_air_v_op_arg1(p0)]
                elif (al_eq(xa_air_v_op_tag(p0), sym("var")) and al_eq(xa_air_v_op_tag(p1), sym("var"))):
                    g0 = xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(p0), loc_map, vmap, fr))
                    g1 = xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(p1), loc_map, vmap, fr))
                    if ((g0 >= 0) and (g1 >= 0)):
                        return [sym("rr"), cc, g0, g1]
                    else:
                        return None
                else:
                    return None

# Returns 0 (not fusible), 1 (1-insn cmp/fcmp/ovf+br), or 2 (2-insn l.and + l.eq/ne 0 + br)
# When from-bjoin-p is true, tbref/fbref came from a bool-join block J (not exclusively this block),
# so edge-arg substitution is disallowed and uc == 1 is required strictly.
def xa_be_x64_fusible_br_kind(insts, ni, term, use_cnt_m, air_fn, ctx, from_bjoin_p):
    if ((ni <= 0) or (term is None) or (not (str(xa_air_term_op(term)) == "br"))):
        return 0
    else:
        targs = xa_air_term_args(term)
        if ((targs is None) or (not al_eq(xa_air_v_op_tag(head(targs)), sym("var")))):
            return 0
        else:
            cname = xa_air_v_op_arg1(head(targs))
            uc = xa_sb_get_val(cname, use_cnt_m)
            tbref = nth(1, targs)
            fbref = nth(2, targs)
            nt_uses = (0 if al_truthy(from_bjoin_p) else xa_be_x64_bref_var_count_loop(cname, xa_air_v_op_arg2(tbref), 0))
            nf_uses = (0 if al_truthy(from_bjoin_p) else xa_be_x64_bref_var_count_loop(cname, xa_air_v_op_arg2(fbref), 0))
            n_edge = al_wrap((nt_uses + nf_uses))
            if ((uc is None) or (not (uc == al_wrap((1 + n_edge))))):
                return 0
            elif ((n_edge > 0) and ((not al_truthy(xa_be_x64_bref_subst_safe_p(cname, tbref, air_fn, nth(7, ctx)))) or (not al_truthy(xa_be_x64_bref_subst_safe_p(cname, fbref, air_fn, nth(7, ctx)))))):
                return 0
            else:
                last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)))
                lop = str(xa_air_inst_op(last_ins))
                ldsts = xa_air_inst_dsts(last_ins)
                if (al_truthy(xa_be_x64_cmp_op_p(lop)) or (lop == "l.fcmp")):
                    if (pairp(ldsts) and (tail(ldsts) is None) and (xa_air_v_dst_name(head(ldsts)) == cname)):
                        if ((ni >= 2) and (not (xa_be_x64_and_test_info(xa_air_v_inst_at(insts, al_wrap((ni - 2))), last_ins, use_cnt_m, nth(2, ctx), nth(3, ctx), nth(4, ctx)) is None))):
                            return 2
                        else:
                            return 1
                    else:
                        return 0
                elif ((lop == "l.add.ovf") or (lop == "l.sub.ovf") or (lop == "l.mul.ovf") or (lop == "l.add.c") or (lop == "l.sub.c")):
                    if (pairp(ldsts) and pairp(tail(ldsts)) and (xa_air_v_dst_name(nth(1, ldsts)) == cname)):
                        return 1
                    else:
                        return 0
                else:
                    return 0

# Check if a block's `br` consumes a single-use flag produced by the immediately preceding cmp/fcmp/ovf op.
def xa_be_x64_fusible_br_p(insts, ni, term, use_cnt_m):
    if ((ni <= 0) or (term is None) or (not (str(xa_air_term_op(term)) == "br"))):
        return None
    else:
        targs = xa_air_term_args(term)
        if ((targs is None) or (not al_eq(xa_air_v_op_tag(head(targs)), sym("var")))):
            return None
        else:
            cname = xa_air_v_op_arg1(head(targs))
            uc = xa_sb_get_val(cname, use_cnt_m)
            if ((uc is None) or (not (uc == 1))):
                return None
            else:
                last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)))
                lop = str(xa_air_inst_op(last_ins))
                ldsts = xa_air_inst_dsts(last_ins)
                if (al_truthy(xa_be_x64_cmp_op_p(lop)) or (lop == "l.fcmp")):
                    return (pairp(ldsts) and ((tail(ldsts) is None) and (xa_air_v_dst_name(head(ldsts)) == cname)))
                elif ((lop == "l.add.ovf") or (lop == "l.sub.ovf") or (lop == "l.mul.ovf") or (lop == "l.add.c") or (lop == "l.sub.c")):
                    return (pairp(ldsts) and (pairp(tail(ldsts)) and (xa_air_v_dst_name(nth(1, ldsts)) == cname)))
                else:
                    return None

def xa_be_x64_lower_fused_and_br(bid, prev_ins, last_ins, term, next_bid, air_fn, ctx, st):
    targs = xa_air_term_args(term)
    cname = xa_air_v_op_arg1(head(targs))
    tbref = xa_be_x64_bref_subst(cname, 1, nth(1, targs))
    fbref = xa_be_x64_bref_subst(cname, 0, nth(2, targs))
    data_map = nth(1, ctx)
    loc_map = nth(2, ctx)
    vmap = nth(3, ctx)
    fr = nth(4, ctx)
    tinfo = xa_be_x64_and_test_info(prev_ins, last_ins, nth(8, ctx), loc_map, vmap, fr)
    kind = nth(0, tinfo)
    cc = nth(1, tinfo)
    st1 = ((lambda op_x: (lambda mask: (lambda xg: (xa_be_x64_emit([13, xg, mask], st) if (xg >= 0) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([13, 11, mask], __th_2))(xa_be_x64_load_op_gpr(op_x, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st)))((xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_x), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_x), sym("var")) else -1)))(nth(3, tinfo)))(nth(2, tinfo)) if al_eq(kind, sym("imm")) else xa_be_x64_emit([28, nth(2, tinfo), nth(3, tinfo)], st))
    return xa_be_x64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, st1)

# Lower a fused compare/fcmp/ovf + `br` pair directly from RFLAGS without materializing a b1 boolean.
def xa_be_x64_lower_fused_br(bid, last_ins, term, next_bid, air_fn, ctx, st):
    lop = str(xa_air_inst_op(last_ins))
    largs = xa_air_inst_args(last_ins)
    ldsts = xa_air_inst_dsts(last_ins)
    targs = xa_air_term_args(term)
    cname = xa_air_v_op_arg1(head(targs))
    tbref = xa_be_x64_bref_subst(cname, 1, nth(1, targs))
    fbref = xa_be_x64_bref_subst(cname, 0, nth(2, targs))
    data_map = nth(1, ctx)
    loc_map = nth(2, ctx)
    vmap = nth(3, ctx)
    fr = nth(4, ctx)
    valtbl = xa_air_fn_valtbl(air_fn)
    if al_truthy(xa_be_x64_cmp_op_p(lop)):
        cc0 = xa_be_x64_cmp_op_cc(lop)
        cres = xa_be_x64_emit_cmp_flags_cc(cc0, None, nth(0, largs), nth(1, largs), loc_map, vmap, fr, data_map, st)
        return xa_be_x64_emit_cc_br(head(cres), bid, tbref, fbref, next_bid, air_fn, ctx, tail(cres))
    elif (lop == "l.fcmp"):
        fres = xa_be_x64_emit_fcmp_flags(largs, valtbl, loc_map, vmap, fr, data_map, st)
        pred = head(fres)
        st1 = tail(fres)
        if ((pred == "oeq") or (pred == "eq") or (pred == "une") or (pred == "ne") or (pred == "ord") or (pred == "uno")):
            return xa_be_x64_emit_fcmp2_br(pred, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        elif (pred == "ueq"):
            return xa_be_x64_emit_cc_br("e", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        elif (pred == "one"):
            return xa_be_x64_emit_cc_br("ne", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        elif ((pred == "ult") or (pred == "ugt")):
            return xa_be_x64_emit_cc_br("b", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        elif ((pred == "ule") or (pred == "uge")):
            return xa_be_x64_emit_cc_br("be", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        elif ((pred == "ole") or (pred == "le") or (pred == "oge") or (pred == "ge")):
            return xa_be_x64_emit_cc_br("ae", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        else:
            return xa_be_x64_emit_cc_br("a", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
    else:
        d0_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(head(ldsts)), loc_map, vmap, fr)
        rr_op = (23 if ((lop == "l.add.ovf") or (lop == "l.add.c")) else (24 if ((lop == "l.sub.ovf") or (lop == "l.sub.c")) else 37))
        cc = ("b" if ((lop == "l.add.c") or (lop == "l.sub.c")) else "o")
        st1 = xa_be_x64_emit_alu_ovf_core(rr_op, cc, d0_xloc, None, None, nth(0, largs), nth(1, largs), loc_map, vmap, fr, data_map, st)
        return xa_be_x64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, st1)

# Emit an x86-64 inline trap call, establishing an rbp frame first when frameless so backtraces include the leaf.
def xa_be_x64_emit_trap_call(lbl, fr, st):
    st1 = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit([1, 5, 4], __th_2))(xa_be_x64_emit([18, 5], __th_1)))(st) if al_truthy(xa_be_x64_fr_frameless_p(fr)) else st)
    __th_1 = st1
    __th_2 = xa_be_x64_emit([9, lbl], __th_1)
    return xa_be_x64_emit([75], __th_2)

# Emit a cold-path x86-64 trap call with a minimal rbp frame when frameless so backtraces preserve the trapping leaf.
def xa_be_x64_emit_trap_call_cold(lbl, fr, st):
    st1 = ((lambda __th_1: (lambda __th_2: xa_be_x64_emit_cold([1, 5, 4], __th_2))(xa_be_x64_emit_cold([18, 5], __th_1)))(st) if al_truthy(xa_be_x64_fr_frameless_p(fr)) else st)
    __th_1 = st1
    __th_2 = xa_be_x64_emit_cold([9, lbl], __th_1)
    return xa_be_x64_emit_cold([75], __th_2)

# Map an AIR trap kind (type, bounds, div0, arity, overflow, cap, stack, fuel, oom, etc.) to its runtime trap symbol.
def xa_be_x64_trap_label(kind):
    if (kind == "type"):
        return "rt_err_type"
    elif (kind == "pair"):
        return "rt_err_pair"
    elif (kind == "int"):
        return "rt_err_not_num"
    elif (kind == "i64"):
        return "rt_err_i64_val"
    elif (kind == "bounds"):
        return "rt_prim_oob"
    elif (kind == "div0"):
        return "rt_div_zero"
    elif (kind == "arity"):
        return "rt_err_arity"
    elif (kind == "overflow"):
        return "rt_err_i64raw_ovf"
    elif (kind == "cap"):
        return "rt_sb_cap_err"
    elif (kind == "stack"):
        return "rt_sb_stack_err"
    elif (kind == "fuel"):
        return "rt_sandbox_fuel_err"
    elif (kind == "oom"):
        return "rt_gc_oom"
    else:
        return "rt_err_type"

# Lower all AIR block terminators (jump, br, switch, ret, tailcall/*, h.catch-ret with arena unwind, trap, unreachable).
def xa_be_x64_lower_term(bid, term, next_bid, air_fn, ctx, st):
    if (term is None):
        return st
    else:
        opstr = str(xa_air_term_op(term))
        args = xa_air_term_args(term)
        fn_lbl_map = nth(0, ctx)
        data_map = nth(1, ctx)
        loc_map = nth(2, ctx)
        vmap = nth(3, ctx)
        fr = nth(4, ctx)
        ra_res = nth(5, ctx)
        blk_lbl_map = nth(6, ctx)
        bmap = nth(7, ctx)
        valtbl = xa_air_fn_valtbl(air_fn)
        pcs = xa_air_ra_res_parcopies(ra_res)
        if (opstr == "jump"):
            return xa_be_x64_emit_jump_to_bref(bid, head(args), next_bid, air_fn, ctx, st)
        elif (opstr == "br"):
            op_c = nth(0, args)
            tbref = nth(1, args)
            fbref = nth(2, args)
            cg = (xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_c), sym("var")) else -1)
            st_tst = (xa_be_x64_emit([28, cg, cg], st) if (cg >= 0) else (lambda __th_1: (lambda __th_2: xa_be_x64_emit([28, 11, 11], __th_2))(xa_be_x64_load_op_gpr(op_c, 11, loc_map, vmap, fr, None, data_map, __th_1)))(st))
            return xa_be_x64_emit_cc_br("ne", bid, tbref, fbref, next_bid, air_fn, ctx, st_tst)
        elif (opstr == "switch"):
            jinfo = xa_be_x64_switch_jtbl_info(args, valtbl)
            if (not (jinfo is None)):
                return xa_be_x64_emit_switch_jtbl(bid, jinfo, next_bid, air_fn, ctx, st)
            else:
                op_scrut = head(args)
                sty = xa_air_v_op_type(op_scrut, valtbl)
                scrut_val_p = xa_air_v_type_is_p(sty, "val")
                rev_rest = reverse(tail(args))
                def_bref = head(rev_rest)
                arms = reverse(tail(rev_rest))
                return xa_be_x64_emit_switch_arms(bid, op_scrut, scrut_val_p, arms, def_bref, next_bid, air_fn, ctx, st)
        elif (opstr == "ret"):
            return xa_be_x64_emit_ret(args, air_fn, ctx, st)
        elif ((opstr == "tailcall") or (opstr == "tailcall.u")):
            cname = xa_air_v_callee_name(args)
            flbl = xa_be_x64_fn_lbl(cname, fn_lbl_map)
            __th_1 = st
            __th_2 = xa_be_x64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1)
            __th_3 = xa_be_x64_emit_prof_exit(fr, __th_2)
            __th_4 = xa_be_x64_emit_epilogue(fr, __th_3)
            return xa_be_x64_emit([7, flbl], __th_4)
        elif (opstr == "tailcall.clo"):
            return xa_be_x64_emit_tailcall_clo(args, air_fn, ctx, st)
        elif (opstr == "tailcall.rt"):
            rt_name = xa_air_v_callee_name(args)
            cargs = tail(args)
            var_p = xa_be_x64_rt_variadic_p(rt_name)
            if al_truthy(var_p):
                argc = xa_list_len(cargs)
                __th_1 = st
                __th_2 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, __th_1)
                __th_3 = xa_be_x64_emit([4, 7, argc], __th_2)
                __th_4 = xa_be_x64_emit(([4, 6, 0] if (argc == 0) else [14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_3)
                __th_5 = xa_be_x64_emit([150, 224, 0], __th_4)
                __th_6 = xa_be_x64_emit([9, rt_name], __th_5)
                __th_7 = xa_be_x64_scrub_stage_slots(argc, fr, __th_6)
                return xa_be_x64_emit_mv_fwd_epilogue(fr, __th_7)
            else:
                __th_1 = st
                __th_2 = xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1)
                __th_3 = xa_be_x64_emit_prof_exit(fr, __th_2)
                __th_4 = xa_be_x64_emit_epilogue(fr, __th_3)
                return xa_be_x64_emit([7, rt_name], __th_4)
        elif (opstr == "h.catch-ret"):
            m = xa_list_len(args)
            if (m == 0):
                __th_1 = st
                __th_2 = xa_be_x64_emit([150, 224, 0], __th_1)
                __th_3 = xa_be_x64_emit([4, 7, 7], __th_2)
                return xa_be_x64_emit([7, "rt_unwind_return"], __th_3)
            elif (m == 1):
                __th_1 = st
                __th_2 = xa_be_x64_emit([150, 224, 0], __th_1)
                __th_3 = xa_be_x64_load_op_gpr(head(args), 7, loc_map, vmap, fr, True, data_map, __th_2)
                return xa_be_x64_emit([7, "rt_unwind_return"], __th_3)
            else:
                lnoa_r = xa_be_x64_new_lbl(".Lcrna_", st)
                lnoa = head(lnoa_r)
                st1 = xa_be_x64_store_mv_extra(args, 0, True, loc_map, vmap, fr, data_map, tail(lnoa_r))
                mv_pairs = xa_be_x64_mv_reg_pairs_typed(args, ["rdi", "rdx", "rcx", "r8"], True, loc_map, vmap, None, None)
                movs = (None if (head(mv_pairs) is None) else xa_air_ra_resolve_parcopy(head(mv_pairs), "r11"))
                __th_1 = (raise_err(("catch-ret parcopy err: " + nth(1, movs))) if (pairp(movs) and al_eq(head(movs), sym("err"))) else xa_be_x64_emit_parcopy_movs(movs, fr, st1))
                __th_2 = xa_be_x64_load_imm_typed_args(tail(mv_pairs), loc_map, vmap, fr, data_map, __th_1)
                __th_3 = xa_be_x64_emit([70, 9, 208], __th_2)
                __th_4 = xa_be_x64_emit([10, 9, 0], __th_3)
                __th_5 = xa_be_x64_emit([5, "e", "rt_unwind_return"], __th_4)
                __th_6 = xa_be_x64_emit([4, 11, m], __th_5)
                __th_7 = xa_be_x64_emit([71, 216, 11], __th_6)
                __th_8 = xa_be_x64_emit([2, 10, 9, 16], __th_7)
                __th_9 = xa_be_x64_emit([71, 224, 10], __th_8)
                __th_10 = xa_be_x64_emit([70, 0, 65496], __th_9)
                __th_11 = xa_be_x64_emit([10, 0, 0], __th_10)
                __th_12 = xa_be_x64_emit([5, "e", lnoa], __th_11)
                __th_13 = xa_be_x64_emit([18, 7], __th_12)
                __th_14 = xa_be_x64_emit([18, 2], __th_13)
                __th_15 = xa_be_x64_emit([18, 1], __th_14)
                __th_16 = xa_be_x64_emit([18, 8], __th_15)
                __th_17 = xa_be_x64_emit([18, 9], __th_16)
                __th_18 = xa_be_x64_emit([1, 10, 4], __th_17)
                __th_19 = xa_be_x64_emit([31, 4, -16], __th_18)
                __th_20 = xa_be_x64_emit([18, 10], __th_19)
                __th_21 = xa_be_x64_emit([12, 4, 8], __th_20)
                __th_22 = xa_be_x64_emit([2, 7, 9, 8], __th_21)
                __th_23 = xa_be_x64_emit([1, 6, 9], __th_22)
                __th_24 = xa_be_x64_emit([9, "rt_arena_unwind_to"], __th_23)
                __th_25 = xa_be_x64_emit([11, 4, 8], __th_24)
                __th_26 = xa_be_x64_emit([19, 10], __th_25)
                __th_27 = xa_be_x64_emit([1, 4, 10], __th_26)
                __th_28 = xa_be_x64_emit([19, 9], __th_27)
                __th_29 = xa_be_x64_emit([19, 8], __th_28)
                __th_30 = xa_be_x64_emit([19, 1], __th_29)
                __th_31 = xa_be_x64_emit([19, 2], __th_30)
                __th_32 = xa_be_x64_emit([19, 7], __th_31)
                __th_33 = xa_be_x64_emit([0, lnoa], __th_32)
                __th_34 = xa_be_x64_emit([2, 10, 9, 0], __th_33)
                __th_35 = xa_be_x64_emit([71, 208, 10], __th_34)
                __th_36 = xa_be_x64_emit([2, 5, 9, 8], __th_35)
                __th_37 = xa_be_x64_emit([2, 4, 9, 16], __th_36)
                __th_38 = xa_be_x64_emit([2, 11, 9, 24], __th_37)
                __th_39 = xa_be_x64_emit([1, 0, 7], __th_38)
                return xa_be_x64_emit([60, 11], __th_39)
        elif (opstr == "trap"):
            kind = str(xa_air_v_op_arg1(head(args)))
            if (kind == "user"):
                targs = tail(args)
                argc = xa_list_len(targs)
                __th_1 = st
                __th_2 = xa_be_x64_stage_argv_loop(targs, 0, argc, fr, loc_map, vmap, data_map, __th_1)
                __th_3 = xa_be_x64_emit([4, 7, argc], __th_2)
                __th_4 = xa_be_x64_emit(([4, 6, 0] if (argc == 0) else [14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_3)
                __th_5 = xa_be_x64_emit([9, "rt_b_error"], __th_4)
                __th_6 = xa_be_x64_scrub_stage_slots(argc, fr, __th_5)
                return xa_be_x64_emit_mv_fwd_epilogue(fr, __th_6)
            elif ((kind == "i64") and pairp(tail(args))):
                __th_1 = st
                __th_2 = xa_be_x64_load_op_gpr(nth(1, args), 7, loc_map, vmap, fr, None, data_map, __th_1)
                __th_3 = xa_be_x64_emit([1, 6, 7], __th_2)
                return xa_be_x64_emit_trap_call(xa_be_x64_trap_label(kind), fr, __th_3)
            else:
                return xa_be_x64_emit_trap_call(xa_be_x64_trap_label(kind), fr, st)
        elif (opstr == "unreachable"):
            return xa_be_x64_emit_trap_call("rt_err_type", fr, st)
        else:
            raise RuntimeError(("Unknown AIR terminator: " + opstr))

# Gather RA locations, resolved x64 operands, and liveness flags for a catch handler block's parameters.
def xa_be_x64_collect_handler_params(params, loc_map, vmap, fr, ra_acc, xl_acc, live_acc):
    if (params is None):
        return [reverse(ra_acc), reverse(xl_acc), reverse(live_acc)]
    else:
        pname = xa_air_v_param_name(head(params))
        vid = xa_sb_get_val(pname, vmap)
        live_p = xa_sb_has_p(vid, xa_be_x64_fr_live_m(fr))
        raloc = xa_sb_get_val(vid, loc_map)
        xloc = xa_be_x64_resolve_loc(raloc, fr)
        return xa_be_x64_collect_handler_params(tail(params), loc_map, vmap, fr, cons(raloc, ra_acc), cons(xloc, xl_acc), cons(live_p, live_acc))

# Emit catch-handler landing-pad prologue: restore callee-saved roots from the counted frame
# and receive single- or multi-value caught payloads while clearing the MV marker.
def xa_be_x64_emit_handler_entry(blk, ctx, st):
    fr = nth(4, ctx)
    loc_map = nth(2, ctx)
    vmap = nth(3, ctx)
    params = xa_air_blk_params(blk)
    np = xa_list_len(params)
    st1 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(fr), 0, st)
    if (np == 0):
        return xa_be_x64_emit([150, 224, 0], st1)
    elif (np == 1):
        p0 = head(params)
        pname = xa_air_v_param_name(p0)
        live0 = xa_be_x64_vname_live_p(pname, vmap, xa_be_x64_fr_live_m(fr))
        st2 = (xa_be_x64_store_gpr(xa_be_x64_vreg_loc(pname, loc_map, vmap, fr), 0, st1) if al_truthy(live0) else st1)
        return xa_be_x64_emit([150, 224, 0], st2)
    else:
        hp = xa_be_x64_collect_handler_params(params, loc_map, vmap, fr, None, None, None)
        return xa_be_x64_emit_mv_gpr_recv_core(nth(0, hp), nth(1, hp), nth(2, hp), fr, None, st1)

# Check if ins0 (l.load*/l.loadx of i8/i32) + ins1 (l.zext to i64/i32) can fuse directly
def xa_be_x64_fusible_load_zext_p(ins0, ins1, use_cnt_m):
    op1 = str(xa_air_inst_op(ins1))
    if (not (op1 == "l.zext")):
        return None
    else:
        op0 = str(xa_air_inst_op(ins0))
        if (not ((op0 == "l.load") or (op0 == "l.load.imm") or (op0 == "l.load.vol") or (op0 == "l.load.acq") or (op0 == "l.load.sc") or (op0 == "l.loadx"))):
            return None
        else:
            d0s = xa_air_inst_dsts(ins0)
            d1s = xa_air_inst_dsts(ins1)
            if (not (pairp(d0s) and (tail(d0s) is None) and pairp(d1s) and (tail(d1s) is None))):
                return None
            else:
                ld0 = head(d0s)
                vname = xa_air_v_dst_name(ld0)
                dty0 = str(xa_air_v_dst_type(ld0))
                args0 = xa_air_inst_args(ins0)
                has_ty0 = (pairp(args0) and al_eq(xa_air_v_op_tag(head(args0)), sym("imm-type")))
                mty0 = (str(xa_air_v_op_arg1(head(args0))) if al_truthy(has_ty0) else dty0)
                args1 = xa_air_inst_args(ins1)
                has_ty1 = (pairp(args1) and al_eq(xa_air_v_op_tag(head(args1)), sym("imm-type")))
                src1 = (nth(1, args1) if al_truthy(has_ty1) else head(args1))
                dty1 = str(xa_air_v_dst_type(head(d1s)))
                return ((xa_sb_get_val(vname, use_cnt_m) == 1) and (al_eq(xa_air_v_op_tag(src1), sym("var")) and ((xa_air_v_op_arg1(src1) == vname) and (((mty0 == "i8") and ((dty0 == "i8") and ((dty1 == "i64") or (dty1 == "i32")))) or ((mty0 == "i32") and ((dty0 == "i32") and (dty1 == "i64")))))))

# Sequentially lower a block's non-fused instructions, threading RA instruction positions for arena scrubbing.
def xa_be_x64_lower_blk_insts(insts, i, n, bstart, air_fn, ctx, st):
    if (i >= n):
        return st
    else:
        ins = xa_air_v_inst_at(insts, i)
        if ((al_wrap((i + 1)) < n) and al_truthy(xa_be_x64_fusible_load_zext_p(ins, xa_air_v_inst_at(insts, al_wrap((i + 1))), nth(8, ctx)))):
            ins1 = xa_air_v_inst_at(insts, al_wrap((i + 1)))
            op0 = str(xa_air_inst_op(ins))
            zd0 = head(xa_air_inst_dsts(ins1))
            zd0_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(zd0), nth(2, ctx), nth(3, ctx), nth(4, ctx))
            dty0 = xa_air_v_dst_type(head(xa_air_inst_dsts(ins)))
            st1 = (xa_be_x64_emit_loadx_ex(zd0_xloc, xa_air_inst_args(ins), dty0, True, nth(2, ctx), nth(3, ctx), nth(4, ctx), nth(1, ctx), st) if (op0 == "l.loadx") else xa_be_x64_emit_load_ex(zd0_xloc, xa_air_inst_args(ins), dty0, ((op0 == "l.load.acq") or (op0 == "l.load.sc")), True, nth(2, ctx), nth(3, ctx), nth(4, ctx), nth(1, ctx), st))
            return xa_be_x64_lower_blk_insts(insts, al_wrap((i + 2)), n, bstart, air_fn, ctx, st1)
        else:
            ipos = al_wrap((bstart + al_wrap((2 * al_wrap((i + 1))))))
            opstr = str(xa_air_inst_op(ins))
            st1 = ((lambda args: (lambda d0: (lambda d0_xloc: xa_be_x64_emit_fma(d0_xloc, xa_air_v_dst_type(d0), nth(0, args), nth(1, args), nth(2, args), nth(2, ctx), nth(3, ctx), nth(4, ctx), nth(1, ctx), st))(xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), nth(2, ctx), nth(3, ctx), nth(4, ctx))))(head(xa_air_inst_dsts(ins))))(xa_air_inst_args(ins)) if (opstr == "l.fma") else xa_be_x64_lower_inst(ins, ipos, air_fn, ctx, st))
            return xa_be_x64_lower_blk_insts(insts, al_wrap((i + 1)), n, bstart, air_fn, ctx, st1)

# Detect pure boolean-join trampoline blocks J(p) -> (br p T F) [with optional 1-insn b1-normalize/eq0/ne0]
# Soundness: p (and optional q) have total function use-cnt == 1, so neither T nor F nor any block reads p/q.
def xa_be_x64_bool_join_info(blk, bid, use_cnt_m):
    if (bid == 0):
        return None
    else:
        battrs = xa_air_blk_attrs(blk)
        if (pairp(battrs) and (al_truthy(xa_air_v_has_attr_p(battrs, "handler")) or al_truthy(xa_air_v_has_attr_p(battrs, "loop-header")))):
            return None
        else:
            params = xa_air_blk_params(blk)
            tm = xa_air_blk_term(blk)
            if ((params is None) or pairp(tail(params)) or (tm is None) or (not (str(xa_air_term_op(tm)) == "br"))):
                return None
            else:
                p0 = head(params)
                pname = xa_air_v_param_name(p0)
                pty = xa_air_v_param_type(p0)
                bname = xa_air_blk_name(blk)
                targs = xa_air_term_args(tm)
                tc = head(targs)
                tbref = nth(1, targs)
                fbref = nth(2, targs)
                insts = xa_air_blk_insts(blk)
                ni = xa_air_v_ninsts(insts)
                if (al_truthy(xa_air_v_type_is_p(pty, "val")) or (not al_eq(xa_air_v_op_tag(tc), sym("var"))) or (not (xa_sb_get_val(pname, use_cnt_m) == 1)) or (xa_air_v_op_arg1(tbref) == bname) or (xa_air_v_op_arg1(fbref) == bname)):
                    return None
                else:
                    cname = xa_air_v_op_arg1(tc)
                    if ((ni == 0) and (cname == pname)):
                        return [tbref, fbref]
                    elif (ni == 1):
                        ins0 = xa_air_v_inst_at(insts, 0)
                        op0 = str(xa_air_inst_op(ins0))
                        d0s = xa_air_inst_dsts(ins0)
                        a0s = xa_air_inst_args(ins0)
                        if (not (pairp(d0s) and (tail(d0s) is None) and (xa_air_v_dst_name(head(d0s)) == cname) and (xa_sb_get_val(cname, use_cnt_m) == 1))):
                            return None
                        else:
                            if (((op0 == "l.ne") or (op0 == "l.eq")) and al_truthy((lambda x0, x1: ((al_eq(xa_air_v_op_tag(x0), sym("var")) and ((xa_air_v_op_arg1(x0) == pname) and (al_eq(xa_air_v_op_tag(x1), sym("imm-i")) and (xa_air_v_op_arg1(x1) == 0)))) or (al_eq(xa_air_v_op_tag(x1), sym("var")) and ((xa_air_v_op_arg1(x1) == pname) and (al_eq(xa_air_v_op_tag(x0), sym("imm-i")) and (xa_air_v_op_arg1(x0) == 0))))))(nth(0, a0s), nth(1, a0s)))):
                                if (op0 == "l.eq"):
                                    return [fbref, tbref]
                                else:
                                    return [tbref, fbref]
                            elif (al_truthy(xa_air_v_type_is_p(pty, "b1")) and (op0 == "l.and") and al_truthy((lambda x0, x1: ((al_eq(xa_air_v_op_tag(x0), sym("var")) and ((xa_air_v_op_arg1(x0) == pname) and (al_eq(xa_air_v_op_tag(x1), sym("imm-i")) and (xa_air_v_op_arg1(x1) == 1)))) or (al_eq(xa_air_v_op_tag(x1), sym("var")) and ((xa_air_v_op_arg1(x1) == pname) and (al_eq(xa_air_v_op_tag(x0), sym("imm-i")) and (xa_air_v_op_arg1(x0) == 1))))))(nth(0, a0s), nth(1, a0s)))):
                                return [tbref, fbref]
                            elif (al_truthy(xa_air_v_type_is_p(pty, "b1")) and (op0 == "l.zext")):
                                has_ty = (pairp(a0s) and al_eq(xa_air_v_op_tag(head(a0s)), sym("imm-type")))
                                s0 = (nth(1, a0s) if al_truthy(has_ty) else head(a0s))
                                if (al_eq(xa_air_v_op_tag(s0), sym("var")) and (xa_air_v_op_arg1(s0) == pname)):
                                    return [tbref, fbref]
                                else:
                                    return None
                            else:
                                return None
                    else:
                        return None

def xa_be_x64_build_bool_joins(blks, i, n, use_cnt_m, m):
    if (i >= n):
        return m
    else:
        blk = xa_air_v_blk_at(blks, i)
        info = xa_be_x64_bool_join_info(blk, i, use_cnt_m)
        return xa_be_x64_build_bool_joins(blks, al_wrap((i + 1)), n, use_cnt_m, (m if (info is None) else xa_sb_put(xa_air_blk_name(blk), info, m)))

def xa_be_x64_resolve_bref(bref, bjoin_m, hops):
    if ((hops <= 0) or (bjoin_m is None)):
        return bref
    else:
        bname = xa_air_v_op_arg1(bref)
        bargs = xa_air_v_op_arg2(bref)
        ent = (xa_sb_get_val(bname, bjoin_m) if (pairp(bargs) and (tail(bargs) is None)) else None)
        if ((not (ent is None)) and al_eq(xa_air_v_op_tag(head(bargs)), sym("imm-i"))):
            nxt = (nth(1, ent) if (xa_air_v_op_arg1(head(bargs)) == 0) else nth(0, ent))
            return xa_be_x64_resolve_bref(nxt, bjoin_m, al_wrap((hops - 1)))
        else:
            return bref

def xa_be_x64_norm_term_bjoin(term, bjoin_m):
    if ((term is None) or (bjoin_m is None) or (not (str(xa_air_term_op(term)) == "jump"))):
        return term
    else:
        bref = head(xa_air_term_args(term))
        bname = xa_air_v_op_arg1(bref)
        bargs = xa_air_v_op_arg2(bref)
        ent = (xa_sb_get_val(bname, bjoin_m) if (pairp(bargs) and (tail(bargs) is None)) else None)
        if (ent is None):
            return term
        else:
            a0 = head(bargs)
            if al_eq(xa_air_v_op_tag(a0), sym("var")):
                return xa_air_mk_term(sym("br"), [a0, xa_be_x64_resolve_bref(nth(0, ent), bjoin_m, 5), xa_be_x64_resolve_bref(nth(1, ent), bjoin_m, 5)], None, None)
            elif al_eq(xa_air_v_op_tag(a0), sym("imm-i")):
                return xa_air_mk_term(sym("jump"), [xa_be_x64_resolve_bref(bref, bjoin_m, 6)], None, None)
            else:
                return term

# Emit all blocks in hot-before-cold order with 16B loop-header alignment, handler entries, and cmp+br fusion.
def xa_be_x64_lower_blks_loop(ord, air_fn, ctx, st):
    if (ord is None):
        return st
    else:
        bid = head(ord)
        next_bid = (head(tail(ord)) if pairp(tail(ord)) else None)
        blk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), bid)
        blbl = xa_sb_get_val(bid, nth(6, ctx))
        ivinfo = xa_air_ra_res_ivinfo(nth(5, ctx))
        bsh = xa_sb_get_val(bid, xa_air_ra_ivinfo_blk_spans(ivinfo))
        bstart = (0 if (bsh is None) else head(bsh))
        battrs = xa_air_blk_attrs(blk)
        lh_align_p = ((xa_air_v_has_attr_p(battrs, "loop-header") if pairp(battrs) else None) if (not (bid == 0)) else None)
        st_al = (xa_be_x64_emit([51], st) if al_truthy(lh_align_p) else st)
        st0 = xa_be_x64_emit([0, blbl], st_al)
        handler_p = (xa_air_v_has_attr_p(battrs, "handler") if pairp(battrs) else None)
        st1 = (xa_be_x64_emit_handler_entry(blk, ctx, st0) if al_truthy(handler_p) else st0)
        insts = xa_air_blk_insts(blk)
        ni = xa_air_v_ninsts(insts)
        orig_term = xa_air_blk_term(blk)
        term = xa_be_x64_norm_term_bjoin(orig_term, nth(9, ctx))
        from_bjoin_p = (not al_eq(term, orig_term))
        fkind = xa_be_x64_fusible_br_kind(insts, ni, term, nth(8, ctx), air_fn, ctx, from_bjoin_p)
        emit_n = (al_wrap((ni - 2)) if (fkind == 2) else (al_wrap((ni - 1)) if (fkind == 1) else ni))
        st2 = xa_be_x64_lower_blk_insts(insts, 0, emit_n, bstart, air_fn, ctx, st1)
        st3 = (xa_be_x64_lower_fused_and_br(bid, xa_air_v_inst_at(insts, al_wrap((ni - 2))), xa_air_v_inst_at(insts, al_wrap((ni - 1))), term, next_bid, air_fn, ctx, st2) if (fkind == 2) else (xa_be_x64_lower_fused_br(bid, xa_air_v_inst_at(insts, al_wrap((ni - 1))), term, next_bid, air_fn, ctx, st2) if (fkind == 1) else xa_be_x64_lower_term(bid, term, next_bid, air_fn, ctx, st2)))
        return xa_be_x64_lower_blks_loop(tail(ord), air_fn, ctx, st3)

# Partition the RA block order so non-entry `cold` blocks are deferred after hot blocks to improve I-cache locality.
def xa_be_x64_partition_cold_order_ex(ord, blks, bjoin_m, hot_acc, cold_acc):
    if (ord is None):
        return xa_append_fast(reverse(hot_acc), reverse(cold_acc))
    else:
        bid = head(ord)
        blk = xa_air_v_blk_at(blks, bid)
        cold_p = (al_or((xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold") if pairp(xa_air_blk_attrs(blk)) else None), lambda: (xa_sb_has_p(xa_air_blk_name(blk), bjoin_m) if (not (bjoin_m is None)) else None)) if (not (bid == 0)) else None)
        if al_truthy(cold_p):
            return xa_be_x64_partition_cold_order_ex(tail(ord), blks, bjoin_m, hot_acc, cons(bid, cold_acc))
        else:
            return xa_be_x64_partition_cold_order_ex(tail(ord), blks, bjoin_m, cons(bid, hot_acc), cold_acc)

def xa_be_x64_partition_cold_order(ord, blks, hot_acc, cold_acc):
    return xa_be_x64_partition_cold_order_ex(ord, blks, None, hot_acc, cold_acc)

# Pre-allocate a unique `.Lb_*` code label for every block id in the function.
def xa_be_x64_alloc_blk_lbls(i, n, lbl_map, cmod):
    if (i >= n):
        return cons(lbl_map, cmod)
    else:
        lp = xa_cmod_label(".Lb_", cmod)
        return xa_be_x64_alloc_blk_lbls(al_wrap((i + 1)), n, xa_sb_put(i, head(lp), lbl_map), tail(lp))

# Validate that an IR register operand is an integer hardware register index in 0..15.
def xa_be_x64_chk_reg_p(r):
    return (numberp(r) and ((r >= 0) and (r <= 15)))

# Validate that a condition code string is a legal x86-64 jcc/setcc/cmovcc mnemonic.
def xa_be_x64_chk_cc_p(cc):
    return (stringp(cc) and ((cc == "o") or ((cc == "no") or ((cc == "b") or ((cc == "ae") or ((cc == "e") or ((cc == "ne") or ((cc == "be") or ((cc == "a") or ((cc == "s") or ((cc == "ns") or ((cc == "l") or ((cc == "ge") or ((cc == "le") or (cc == "g")))))))))))))))

# Validate one emitted x86-64 IR instruction's opcode range, register indices, imm32 bounds,
# shift counts, and SIB index legality (rejecting rsp as SIB index).
def xa_be_x64_chk_one_inst(ins, idx, errs):
    if (not pairp(ins)):
        return cons(("non-pair IR instruction at #" + str(idx)), errs)
    else:
        op = head(ins)
        if (not numberp(op)):
            return cons(("non-integer opcode at #" + str(idx)), errs)
        elif ((op < 0) or (op > 150) or (op == 146) or (op == 147) or (op == 149)):
            return cons(("opcode out of range 0..150 at #" + str(idx)), errs)
        elif (op == 0):
            if (nth(1, ins) is None):
                return cons(("missing label name at #" + str(idx)), errs)
            else:
                return errs
        elif ((op == 7) or (op == 8) or (op == 9)):
            if (nth(1, ins) is None):
                return cons(("missing jump/call target at #" + str(idx)), errs)
            else:
                return errs
        elif ((op == 5) or (op == 6)):
            if (al_truthy(xa_be_x64_chk_cc_p(nth(1, ins))) and (not (nth(2, ins) is None))):
                return errs
            else:
                return cons(("invalid jcc operand at #" + str(idx)), errs)
        elif (op == 4):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and numberp(nth(2, ins))):
                return errs
            else:
                return cons(("invalid mov-ri operand at #" + str(idx)), errs)
        elif ((op == 10) or (op == 11) or (op == 12) or (op == 13) or (op == 31) or (op == 32) or (op == 33)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and numberp(nth(2, ins)) and al_truthy(xa_be_x64_i32_fits(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid reg-imm32 operand at #" + str(idx)), errs)
        elif ((op == 34) or (op == 35) or (op == 36) or (op == 137)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and numberp(nth(2, ins)) and (nth(2, ins) >= 0) and (nth(2, ins) <= 63)):
                return errs
            else:
                return cons(("invalid shift/rot imm operand at #" + str(idx)), errs)
        elif ((op == 15) or (op == 16)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and (not (nth(2, ins) is None))):
                return errs
            else:
                return cons(("invalid rip load operand at #" + str(idx)), errs)
        elif (op == 17):
            if ((not (nth(1, ins) is None)) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid rip store operand at #" + str(idx)), errs)
        elif ((op == 18) or (op == 19) or (op == 57) or (op == 58) or (op == 59) or (op == 60) or (op == 61) or (op == 62) or (op == 63) or (op == 64) or (op == 65) or (op == 66) or (op == 67) or (op == 138)):
            if al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))):
                return errs
            else:
                return cons(("invalid unary/shift reg operand at #" + str(idx)), errs)
        elif (op == 20):
            if (numberp(nth(1, ins)) and al_truthy(xa_be_x64_i32_fits(nth(1, ins)))):
                return errs
            else:
                return cons(("invalid push-i operand at #" + str(idx)), errs)
        elif (op == 70):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and numberp(nth(2, ins)) and al_truthy(xa_be_x64_i32_fits(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid mov-rgs operand at #" + str(idx)), errs)
        elif (op == 71):
            if (numberp(nth(1, ins)) and al_truthy(xa_be_x64_i32_fits(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid mov-gsr operand at #" + str(idx)), errs)
        elif (op == 77):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and numberp(nth(3, ins)) and al_truthy(xa_be_x64_i32_fits(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid imul-rri operand at #" + str(idx)), errs)
        elif ((op == 1) or (op == 22) or (op == 23) or (op == 24) or (op == 25) or (op == 26) or (op == 27) or (op == 28) or (op == 29) or (op == 30) or (op == 37) or (op == 56) or (op == 69) or (op == 78) or (op == 79) or (op == 80) or (op == 82) or (op == 83) or (op == 84) or (op == 85) or (op == 86) or (op == 87) or (op == 88) or (op == 89) or (op == 90) or (op == 91) or (op == 92) or (op == 93) or (op == 94) or (op == 99) or (op == 100) or (op == 101) or (op == 102) or (op == 116) or (op == 117) or (op == 118) or (op == 119) or (op == 132) or (op == 133) or (op == 139)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid reg operand at #" + str(idx)), errs)
        elif ((op == 2) or (op == 14) or (op == 38) or (op == 81) or (op == 95) or (op == 97) or (op == 114) or (op == 135) or (op == 143) or (op == 106) or (op == 111) or (op == 121) or (op == 126) or (op == 127) or (op == 134)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and numberp(nth(3, ins))):
                return errs
            else:
                return cons(("invalid mem load operand at #" + str(idx)), errs)
        elif ((op == 3) or (op == 39) or (op == 72) or (op == 73) or (op == 74) or (op == 96) or (op == 98) or (op == 115) or (op == 136) or (op == 144) or (op == 107) or (op == 122) or (op == 128)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and numberp(nth(2, ins)) and al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid mem store operand at #" + str(idx)), errs)
        elif (op == 140):
            if (al_truthy(xa_be_x64_chk_cc_p(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid setcc operand at #" + str(idx)), errs)
        elif (op == 141):
            if al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))):
                return errs
            else:
                return cons(("invalid movzx-rb operand at #" + str(idx)), errs)
        elif (op == 142):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and numberp(nth(2, ins)) and al_truthy(xa_be_x64_i32_fits(nth(2, ins))) and numberp(nth(3, ins)) and al_truthy(xa_be_x64_i32_fits(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid mov-mi64 operand at #" + str(idx)), errs)
        elif (op == 145):
            wty = nth(1, ins)
            if (numberp(wty) and ((wty == 8) or (wty == 16) or (wty == 32)) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid movsx-rr operand at #" + str(idx)), errs)
        elif (op == 148):
            sc = nth(4, ins)
            dp = nth(5, ins)
            if (not (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(3, ins))))):
                return cons(("invalid lea-sib reg at #" + str(idx)), errs)
            elif (nth(3, ins) == 4):
                return cons(("illegal rsp lea-sib index at #" + str(idx)), errs)
            elif (not (numberp(sc) and (sc >= 0) and (sc <= 3) and numberp(dp) and al_truthy(xa_be_x64_i32_fits(dp)))):
                return cons(("invalid lea-sib scale/disp at #" + str(idx)), errs)
            else:
                return errs
        elif (op == 150):
            if (numberp(nth(1, ins)) and al_truthy(xa_be_x64_i32_fits(nth(1, ins))) and numberp(nth(2, ins)) and al_truthy(xa_be_x64_i32_fits(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid mov-gsi64 operand at #" + str(idx)), errs)
        elif ((op == 40) or (op == 41) or (op == 42) or (op == 43) or (op == 44) or (op == 45) or (op == 120)):
            idx_r = (nth(2, ins) if ((op == 41) or (op == 43) or (op == 45)) else nth(3, ins))
            t4 = tail(tail(tail(tail(ins))))
            if (not (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(3, ins))))):
                return cons(("invalid SIB reg at #" + str(idx)), errs)
            elif (idx_r == 4):
                return cons(("illegal rsp SIB index at #" + str(idx)), errs)
            elif (pairp(t4) and (not (numberp(head(t4)) and al_truthy(xa_be_x64_i32_fits(head(t4)))))):
                return cons(("invalid SIB disp at #" + str(idx)), errs)
            else:
                return errs
        elif ((op == 108) or (op == 109) or (op == 110) or (op == 113) or (op == 123) or (op == 124) or (op == 125) or (op == 129) or (op == 130) or (op == 131)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid 3-reg AVX operand at #" + str(idx)), errs)
        elif (op == 112):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and numberp(nth(3, ins))):
                return errs
            else:
                return cons(("invalid vextractf128 operand at #" + str(idx)), errs)
        elif (op == 76):
            if (al_truthy(xa_be_x64_chk_cc_p(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid cmovcc at #" + str(idx)), errs)
        else:
            return errs

# Detect whether an IR instruction dereferences a negative `[rbp - k]` offset (illegal in frameless leaves).
def xa_be_x64_chk_neg_rbp_p(ins):
    if (not pairp(ins)):
        return None
    else:
        op = head(ins)
        if ((op == 2) or (op == 14) or (op == 38) or (op == 81) or (op == 95) or (op == 97) or (op == 114) or (op == 135) or (op == 143) or (op == 106) or (op == 111) or (op == 121) or (op == 126) or (op == 127) or (op == 134)):
            return ((nth(2, ins) == 5) and (numberp(nth(3, ins)) and (nth(3, ins) < 0)))
        elif ((op == 3) or (op == 39) or (op == 72) or (op == 73) or (op == 74) or (op == 96) or (op == 98) or (op == 115) or (op == 136) or (op == 142) or (op == 144) or (op == 107) or (op == 122) or (op == 128)):
            return ((nth(1, ins) == 5) and (numberp(nth(2, ins)) and (nth(2, ins) < 0)))
        elif (op == 148):
            return ((nth(2, ins) == 5) and (numberp(nth(5, ins)) and (nth(5, ins) < 0)))
        elif ((op == 40) or (op == 42) or (op == 44) or (op == 120)):
            t4 = tail(tail(tail(tail(ins))))
            return ((nth(2, ins) == 5) and (pairp(t4) and (numberp(head(t4)) and (head(t4) < 0))))
        elif ((op == 41) or (op == 43) or (op == 45)):
            t4 = tail(tail(tail(tail(ins))))
            return ((nth(1, ins) == 5) and (pairp(t4) and (numberp(head(t4)) and (head(t4) < 0))))
        else:
            return None

# Scan an emitted IR list for any negative `[rbp - k]` access to trigger 2-pass frameless fallback.
def xa_be_x64_ir_uses_neg_rbp_p(ir):
    if (ir is None):
        return None
    elif al_truthy(xa_be_x64_chk_neg_rbp_p(head(ir))):
        return True
    else:
        return xa_be_x64_ir_uses_neg_rbp_p(tail(ir))

# Single-pass IR scanner verifying per-instruction syntax, stack guard presence, frame prologue,
# push-i GC header, negative rbp usage, and local label definitions/references.
def xa_be_x64_chk_scan_loop(xs, idx, has_guard, has_push_rbp, has_mov_rbp, push_i_val, uses_neg_rbp, defined_lbls, ref_lbls, errs):
    if (xs is None):
        return [has_guard, has_push_rbp, has_mov_rbp, push_i_val, defined_lbls, ref_lbls, errs, uses_neg_rbp]
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else -1)
        e1 = xa_be_x64_chk_one_inst(ins, idx, errs)
        hg1 = (has_guard if al_truthy(has_guard) else (pairp(tail(xs)) and (pairp(tail(tail(xs))) and ((ins == [70, 11, 504]) and ((head(tail(xs)) == [22, 4, 11]) and (head(tail(tail(xs))) == [5, "be", "rt_sb_stack_err"]))))))
        hpr = (has_push_rbp if al_truthy(has_push_rbp) else (ins == [18, 5]))
        hmr = (has_mov_rbp if al_truthy(has_mov_rbp) else (ins == [1, 5, 4]))
        unr = (uses_neg_rbp if al_truthy(uses_neg_rbp) else xa_be_x64_chk_neg_rbp_p(ins))
        piv = (nth(1, ins) if ((push_i_val is None) and (op == 20) and pairp(tail(ins))) else push_i_val)
        dl1 = (xa_sb_put(nth(1, ins), True, defined_lbls) if (op == 0) else defined_lbls)
        rl1 = (cons(nth(1, ins), ref_lbls) if ((op == 7) or (op == 8)) else (cons(nth(2, ins), ref_lbls) if ((op == 5) or (op == 6)) else ref_lbls))
        return xa_be_x64_chk_scan_loop(tail(xs), al_wrap((idx + 1)), hg1, hpr, hmr, piv, unr, dl1, rl1, e1)

# Verify that every numeric local branch target referenced in the IR has a matching label definition.
def xa_be_x64_chk_local_refs(refs, defined_lbls, errs):
    if (refs is None):
        return errs
    else:
        lbl = head(refs)
        if (numberp(lbl) and (not al_truthy(xa_sb_has_p(lbl, defined_lbls)))):
            return xa_be_x64_chk_local_refs(tail(refs), defined_lbls, cons(("undefined local numeric label: " + str(lbl)), errs))
        else:
            return xa_be_x64_chk_local_refs(tail(refs), defined_lbls, errs)

# Run post-emission structural verification on a compiled x86-64 IR function (entry label,
# stack guard, frameless safety, counted frame header >= n-gc-slots, and resolved local labels).
def xa_be_x64_check_ir_opts(x86_ir_list, counted_p, n_gc_slots, noguard_p):
    if ((x86_ir_list is None) or (not pairp(head(x86_ir_list))) or (not (head(head(x86_ir_list)) == 0))):
        return cons(None, ["x86-ir-list must start with (0 fn-lbl)"])
    else:
        sr = xa_be_x64_chk_scan_loop(x86_ir_list, 0, None, None, None, None, None, {}, None, None)
        has_guard = nth(0, sr)
        has_push = nth(1, sr)
        has_mov = nth(2, sr)
        push_i_val = nth(3, sr)
        def_lbls = nth(4, sr)
        ref_lbls = nth(5, sr)
        e0 = nth(6, sr)
        uses_neg_rbp = nth(7, sr)
        e1 = (e0 if (al_truthy(noguard_p) or al_truthy(has_guard)) else cons("missing entry stack guard (gs:[504])", e0))
        e1b = (cons("frameless function accesses negative [rbp-k] frame offset", e1) if (al_truthy(uses_neg_rbp) and (not (al_truthy(has_push) and al_truthy(has_mov)))) else e1)
        e2 = ((cons("counted frame missing push rbp; mov rbp, rsp", e1b) if (not (al_truthy(has_push) and al_truthy(has_mov))) else (cons("counted frame push-i header smaller than n-gc-slots", e1b) if ((push_i_val is None) or (push_i_val < n_gc_slots)) else e1b)) if al_truthy(counted_p) else e1b)
        e3 = xa_be_x64_chk_local_refs(ref_lbls, def_lbls, e2)
        final_errs = reverse(e3)
        return cons((final_errs is None), final_errs)

# Run post-emission x86-64 IR verification with stack guard enforcement enabled.
def xa_be_x64_check_ir(x86_ir_list, counted_p, n_gc_slots):
    return xa_be_x64_check_ir_opts(x86_ir_list, counted_p, n_gc_slots, None)

# Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list.
def xa_be_x64_peep_al_get(k, al):
    if (al is None):
        return None
    elif (head(head(al)) == k):
        return tail(head(al))
    else:
        return xa_be_x64_peep_al_get(k, tail(al))

def xa_be_x64_peep_al_del_copy(r, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        if ((head(p) == r) or (tail(p) == r)):
            return xa_be_x64_peep_al_del_copy(r, tail(al), acc)
        else:
            return xa_be_x64_peep_al_del_copy(r, tail(al), cons(p, acc))

def xa_be_x64_peep_al_del_and(r, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        if ((head(p) == r) or (head(tail(p)) == r)):
            return xa_be_x64_peep_al_del_and(r, tail(al), acc)
        else:
            return xa_be_x64_peep_al_del_and(r, tail(al), cons(p, acc))

def xa_be_x64_peep_al_del_slot_reg(r, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        if (tail(p) == r):
            return xa_be_x64_peep_al_del_slot_reg(r, tail(al), acc)
        else:
            return xa_be_x64_peep_al_del_slot_reg(r, tail(al), cons(p, acc))

def xa_be_x64_peep_al_del_slot_off(off, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        if (head(p) == off):
            return xa_be_x64_peep_al_del_slot_off(off, tail(al), acc)
        else:
            return xa_be_x64_peep_al_del_slot_off(off, tail(al), cons(p, acc))

def xa_be_x64_peep_local_lbl_p(lbl):
    return (numberp(lbl) or (stringp(lbl) and ((al_len(lbl) >= 2) and ((al_at(lbl, 0) == 46) and (al_at(lbl, 1) == 76)))))

def xa_be_x64_peep_count_refs(xs, ref_m):
    if (xs is None):
        return ref_m
    else:
        ins = head(xs)
        op = head(ins)
        match op:
            case 5 | 6 | 15 | 16:
                l = nth(2, ins)
                return xa_be_x64_peep_count_refs(tail(xs), (ref_m if al_truthy(xa_sb_has_p(l, ref_m)) else xa_sb_put(l, True, ref_m)))
            case 7 | 8 | 17 | 47:
                l = nth(1, ins)
                return xa_be_x64_peep_count_refs(tail(xs), (ref_m if al_truthy(xa_sb_has_p(l, ref_m)) else xa_sb_put(l, True, ref_m)))
            case _:
                return xa_be_x64_peep_count_refs(tail(xs), ref_m)

def xa_be_x64_peep_flag_sink_p(op):
    return ((op == 7) or ((op == 9) or ((op == 10) or ((op == 11) or ((op == 12) or ((op == 13) or ((op == 21) or ((op == 22) or ((op == 23) or ((op == 24) or ((op == 25) or ((op == 26) or ((op == 27) or ((op == 28) or ((op == 31) or ((op == 32) or (op == 33)))))))))))))))))

def xa_be_x64_peep_flag_transp_p(op):
    return ((op == 1) or ((op == 2) or ((op == 3) or ((op == 4) or ((op == 14) or ((op == 15) or ((op == 16) or ((op == 17) or ((op == 38) or ((op == 39) or ((op == 70) or ((op == 71) or ((op == 135) or ((op == 136) or ((op == 142) or ((op == 143) or ((op == 144) or ((op == 148) or (op == 150)))))))))))))))))))

def xa_be_x64_peep_flags_dead_next_p(rest):
    if (rest is None):
        return None
    else:
        op1 = head(head(rest))
        if al_truthy(xa_be_x64_peep_flag_sink_p(op1)):
            return True
        elif (al_truthy(xa_be_x64_peep_flag_transp_p(op1)) and pairp(tail(rest))):
            return xa_be_x64_peep_flag_sink_p(head(head(tail(rest))))
        else:
            return None

def xa_be_x64_peep_single_gpr_def_p(op):
    return ((op == 1) or ((op == 2) or ((op == 4) or ((op == 11) or ((op == 12) or ((op == 14) or ((op == 15) or ((op == 16) or ((op == 23) or ((op == 24) or ((op == 25) or ((op == 26) or ((op == 27) or ((op == 29) or ((op == 30) or ((op == 31) or ((op == 32) or ((op == 33) or ((op == 34) or ((op == 35) or ((op == 36) or ((op == 37) or ((op == 38) or ((op == 40) or ((op == 42) or ((op == 44) or ((op == 56) or ((op == 57) or ((op == 58) or ((op == 61) or ((op == 62) or ((op == 67) or ((op == 69) or ((op == 70) or ((op == 77) or ((op == 78) or ((op == 80) or ((op == 84) or ((op == 93) or ((op == 120) or ((op == 132) or ((op == 135) or ((op == 137) or ((op == 138) or ((op == 139) or ((op == 141) or ((op == 143) or (op == 148))))))))))))))))))))))))))))))))))))))))))))))))

def xa_be_x64_peep_logic_op_p(op):
    return ((op == 25) or ((op == 26) or ((op == 27) or ((op == 31) or ((op == 32) or (op == 33))))))

def xa_be_x64_peep_addsub_op_p(op):
    return ((op == 11) or ((op == 12) or ((op == 23) or (op == 24))))

def xa_be_x64_peep_zf_sf_cc_p(cc):
    return ((cc == "e") or ((cc == "ne") or ((cc == "s") or (cc == "ns"))))

def xa_be_x64_peep_fold_lea_load(ins, ins1):
    r = nth(1, ins)
    base = nth(2, ins)
    disp = nth(3, ins)
    op1 = head(ins1)
    if (((op1 == 40) or (op1 == 42) or (op1 == 44) or (op1 == 120)) and (tail(tail(tail(tail(ins1)))) is None) and (nth(1, ins1) == r) and (nth(2, ins1) == r) and (not (nth(3, ins1) == r)) and al_truthy(xa_be_x64_sib_regs_ok_p(base, nth(3, ins1))) and (not ((base == 5) and (disp < 0)))):
        if (disp == 0):
            return [op1, r, base, nth(3, ins1)]
        else:
            return [op1, r, base, nth(3, ins1), disp]
    elif (((op1 == 2) or (op1 == 38) or (op1 == 135) or (op1 == 143)) and (nth(1, ins1) == r) and (nth(2, ins1) == r)):
        sum_2 = (disp + nth(3, ins1))
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) and (not ((base == 5) and (sum_2 < 0)))):
            return [op1, r, base, sum_2]
        else:
            return None
    else:
        return None

def xa_be_x64_peep_run(xs, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        r1 = tail(xs)
        op = head(ins)
        match op:
            case 0:
                lbl = nth(1, ins)
                if ((not al_truthy(has_jtbl_p)) and al_truthy(xa_be_x64_peep_local_lbl_p(lbl)) and (not al_truthy(xa_sb_has_p(lbl, ref_m)))):
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
                else:
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, cons(ins, acc))
            case 1:
                d = nth(1, ins)
                s = nth(2, ins)
                if (d == s):
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
                elif (pairp(r1) and (head(head(r1)) == 31) and (nth(1, head(r1)) == d)):
                    ins1 = head(r1)
                    imm = nth(2, ins1)
                    r2 = tail(r1)
                    cur_and = (None if (and_m is None) else xa_be_x64_peep_al_get(d, and_m))
                    next_cmp_p = (((((lambda op2: (((op2 == 10) and (nth(1, head(r2)) == d)) or ((op2 == 22) and ((nth(1, head(r2)) == d) or (nth(2, head(r2)) == d)))))(head(head(r2))) if pairp(r2) else None) if (tail(cur_and) == imm) else None) if (head(cur_and) == s) else None) if (not (cur_and is None)) else None)
                    if al_truthy(next_cmp_p):
                        return xa_be_x64_peep_run(r2, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                    else:
                        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
                        am1 = cons(cons(d, cons(s, imm)), (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None)))
                        sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
                        return xa_be_x64_peep_run(r2, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(sym("logic"), d), cons(ins1, cons(ins, acc)))
                elif ((not (copy_m is None)) and al_truthy((lambda c1, c2: (((not (c1 is None)) and (c1 == s)) or ((not (c2 is None)) and (c2 == d))))(xa_be_x64_peep_al_get(d, copy_m), xa_be_x64_peep_al_get(s, copy_m)))):
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                else:
                    cm1 = cons(cons(d, s), (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None)))
                    am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                    sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
            case 2:
                r = nth(1, ins)
                base = nth(2, ins)
                off = nth(3, ins)
                if ((base == 5) and (off < 0) and (off >= safe_slot_min)):
                    cached = (None if (slot_m is None) else xa_be_x64_peep_al_get(off, slot_m))
                    if ((not (cached is None)) and (cached == r)):
                        return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                    elif (not (cached is None)):
                        cm1 = cons(cons(r, cached), (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None)))
                        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
                        sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(r, slot_m, None))
                        return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons([1, r, cached], acc))
                    else:
                        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
                        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
                        sm0 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(r, xa_be_x64_peep_al_del_slot_off(off, slot_m, None), None))
                        sm1 = (sm0 if (r == 5) else cons(cons(off, r), sm0))
                        return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
                else:
                    cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
                    am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
                    sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(r, slot_m, None))
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
            case 3:
                base = nth(1, ins)
                off = nth(2, ins)
                r = nth(3, ins)
                if (not (base == 5)):
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
                elif ((off < 0) and (off >= safe_slot_min)):
                    cached = (None if (slot_m is None) else xa_be_x64_peep_al_get(off, slot_m))
                    if ((not (cached is None)) and (cached == r)):
                        return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
                    else:
                        sm0 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_off(off, slot_m, None))
                        sm1 = (sm0 if (r == 5) else cons(cons(off, r), sm0))
                        return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, sm1, last_flags, cons(ins, acc))
                else:
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, None, cons(ins, acc))
            case 4:
                r = nth(1, ins)
                cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
                am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(r, slot_m, None))
                if ((nth(2, ins) == 0) and al_truthy(xa_be_x64_peep_flags_dead_next_p(r1))):
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(sym("logic"), r), cons([27, r, r], acc))
                else:
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
            case 5:
                if (pairp(r1) and (head(head(r1)) == 7) and pairp(tail(r1)) and (head(head(tail(r1))) == 0) and (nth(2, ins) == nth(1, head(tail(r1))))):
                    inv = [5, xa_be_x64_invert_cc(nth(1, ins)), nth(1, head(r1))]
                    return xa_be_x64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(inv, acc))
                else:
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
            case 7:
                if (pairp(r1) and (head(head(r1)) == 0) and (nth(1, ins) == nth(1, head(r1)))):
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                else:
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, cons(ins, acc))
            case 6 | 10 | 13 | 22:
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
            case 28:
                if ((not (last_flags is None)) and (nth(1, ins) == nth(2, ins)) and (tail(last_flags) == nth(1, ins)) and (al_eq(head(last_flags), sym("logic")) or (al_eq(head(last_flags), sym("addsub")) and pairp(r1) and (head(head(r1)) == 5) and al_truthy(xa_be_x64_peep_zf_sf_cc_p(nth(1, head(r1)))) and al_truthy(xa_be_x64_peep_flags_dead_next_p(tail(r1)))))):
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                else:
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
            case 14:
                folded = (xa_be_x64_peep_fold_lea_load(ins, head(r1)) if pairp(r1) else None)
                if (not (folded is None)):
                    r = nth(1, folded)
                    cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
                    am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
                    sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(r, slot_m, None))
                    return xa_be_x64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(folded, acc))
                else:
                    d = nth(1, ins)
                    cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
                    am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                    sm1 = (None if ((nth(2, ins) == 5) and (nth(3, ins) < 0)) else (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None)))
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
            case 145:
                if ((nth(1, ins) == 8) and (nth(2, ins) == nth(3, ins)) and pairp(r1) and (head(head(r1)) == 31) and (nth(1, head(r1)) == nth(2, ins)) and (nth(2, head(r1)) == 255)):
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                else:
                    d = nth(2, ins)
                    cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
                    am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                    sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
            case 76 | 140:
                d = nth(2, ins)
                cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
                am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
            case 41 | 43 | 45 | 71 | 150 | 79 | 94 | 95 | 97 | 114:
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
            case 39 | 136 | 142 | 144 | 96 | 98 | 115:
                if (not (nth(1, ins) == 5)):
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
                else:
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, None, cons(ins, acc))
            case 25 | 26 | 27 | 31 | 32 | 33:
                d = nth(1, ins)
                cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
                am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(sym("logic"), d), cons(ins, acc))
            case 11 | 12 | 23 | 24:
                d = nth(1, ins)
                cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
                am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(sym("addsub"), d), cons(ins, acc))
            case 15 | 16 | 29 | 30 | 34 | 35 | 36 | 37 | 38 | 40 | 42 | 44 | 56 | 57 | 58 | 61 | 62 | 67 | 69 | 70 | 77 | 78 | 80 | 84 | 93 | 120 | 132 | 135 | 137 | 138 | 139 | 141 | 143 | 148:
                d = nth(1, ins)
                cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
                am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
            case _:
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, cons(ins, acc))

def xa_be_x64_fn_has_jtbl_or_fp_p(blks, i, n, has_sw, has_fp):
    if (i >= n):
        return cons(has_sw, has_fp)
    else:
        blk = xa_air_v_blk_at(blks, i)
        tm = xa_air_blk_term(blk)
        sw1 = (has_sw if al_truthy(has_sw) else ((not (tm is None)) and (str(xa_air_term_op(tm)) == "switch")))
        fp1 = (has_fp if al_truthy(has_fp) else xa_be_x64_blk_has_fp_get_p(xa_air_blk_insts(blk), 0, xa_air_v_ninsts(xa_air_blk_insts(blk))))
        return xa_be_x64_fn_has_jtbl_or_fp_p(blks, al_wrap((i + 1)), n, sw1, fp1)

def xa_be_x64_blk_has_fp_get_p(insts, i, n):
    if (i >= n):
        return None
    elif al_truthy((lambda op: (al_eq(op, sym("l.fp.get")) or (op == "l.fp.get")))(xa_air_inst_op(xa_air_v_inst_at(insts, i)))):
        return True
    else:
        return xa_be_x64_blk_has_fp_get_p(insts, al_wrap((i + 1)), n)

def xa_be_x64_peephole(ir_list, fr, has_jtbl_p, has_fp_get_p):
    if (ir_list is None):
        return ir_list
    else:
        ref_m = xa_be_x64_peep_count_refs(ir_list, {})
        safe_slot_min = (0 if al_truthy(has_fp_get_p) else (xa_be_x64_fr_tmp3(fr) if (xa_be_x64_fr_alloca_base(fr) < 0) else -1000000000))
        return xa_be_x64_peep_run(ir_list, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None)

# Check whether any instruction in `ir` addresses [rbp + disp] with disp < limit
def xa_be_x64_ins_rbp_below_p(ins, limit):
    if (not pairp(ins)):
        return None
    else:
        op = head(ins)
        if ((op == 2) or (op == 14) or (op == 38) or (op == 81) or (op == 95) or (op == 97) or (op == 114) or (op == 135) or (op == 143) or (op == 106) or (op == 111) or (op == 121) or (op == 126) or (op == 127) or (op == 134)):
            return ((nth(2, ins) == 5) and (numberp(nth(3, ins)) and (nth(3, ins) < limit)))
        elif ((op == 3) or (op == 39) or (op == 72) or (op == 73) or (op == 74) or (op == 96) or (op == 98) or (op == 115) or (op == 136) or (op == 142) or (op == 144) or (op == 107) or (op == 122) or (op == 128)):
            return ((nth(1, ins) == 5) and (numberp(nth(2, ins)) and (nth(2, ins) < limit)))
        elif (op == 148):
            return ((nth(2, ins) == 5) and (numberp(nth(5, ins)) and (nth(5, ins) < limit)))
        elif ((op == 40) or (op == 42) or (op == 44) or (op == 120)):
            t4 = tail(tail(tail(tail(ins))))
            return ((nth(2, ins) == 5) and (pairp(t4) and (numberp(head(t4)) and (head(t4) < limit))))
        elif ((op == 41) or (op == 43) or (op == 45)):
            t4 = tail(tail(tail(tail(ins))))
            return ((nth(1, ins) == 5) and (pairp(t4) and (numberp(head(t4)) and (head(t4) < limit))))
        else:
            return None

def xa_be_x64_ir_uses_rbp_below_p(ir, limit):
    if (ir is None):
        return None
    elif al_truthy(xa_be_x64_ins_rbp_below_p(head(ir), limit)):
        return True
    else:
        return xa_be_x64_ir_uses_rbp_below_p(tail(ir), limit)

def xa_be_x64_patch_prologue_sub(xs, old_sub, new_sub, seen_pro, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        if (al_truthy(seen_pro) and (op == 12) and (nth(1, ins) == 4) and (nth(2, ins) == old_sub)):
            if (new_sub > 0):
                return xa_rev_prepend(acc, cons([12, 4, new_sub], tail(xs)))
            else:
                return xa_rev_prepend(acc, tail(xs))
        elif (al_truthy(seen_pro) and (op == 0)):
            return xa_rev_prepend(acc, xs)
        else:
            return xa_be_x64_patch_prologue_sub(tail(xs), old_sub, new_sub, (seen_pro if al_truthy(seen_pro) else ((op == 1) and ((nth(1, ins) == 5) and (nth(2, ins) == 4)))), cons(ins, acc))

def xa_be_x64_trim_frame(ir_list, fr):
    pos_prof = xa_be_x64_fr_pos_after_prof(fr)
    top_used = xa_be_x64_fr_top_used(fr)
    if (al_truthy(xa_be_x64_fr_frameless_p(fr)) or (xa_be_x64_fr_alloca_base(fr) < 0) or (pos_prof is None) or (top_used is None)):
        return ir_list
    else:
        old_raw_sub = xa_be_x64_fr_raw_sub(fr)
        new_tot = xa_be_x64_align_up(pos_prof, 16)
        new_raw_sub = al_wrap((new_tot - top_used))
        if ((new_raw_sub >= 0) and (new_raw_sub < old_raw_sub) and (not al_truthy(xa_be_x64_ir_uses_rbp_below_p(ir_list, al_wrap((0 - pos_prof)))))):
            return xa_be_x64_patch_prologue_sub(ir_list, old_raw_sub, new_raw_sub, None, None)
        else:
            return ir_list

def xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1):
    ctx = [fn_lbl_map, data_map, loc_map, vmap, fr, ra_res, blk_lbl_map, bmap, use_cnt_m, bjoin_m]
    st0 = [None, None, cmod1]
    st1 = xa_be_x64_emit_prologue_opts(fn_lbl, entry_aliases, noguard_p, fr, st0)
    st2 = xa_be_x64_emit_entry_params(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st1)
    st3 = xa_be_x64_lower_blks_loop(emit_ord, air_l_fn, ctx, st2)
    ir_raw = xa_append_fast(reverse(nth(0, st3)), reverse(nth(1, st3)))
    blks = xa_air_fn_blocks(air_l_fn)
    sf = xa_be_x64_fn_has_jtbl_or_fp_p(blks, 0, xa_air_v_nblks(blks), None, None)
    ir_peep = xa_be_x64_peephole(ir_raw, fr, head(sf), tail(sf))
    ir_list = xa_be_x64_trim_frame(ir_peep, fr)
    return cons(ir_list, nth(2, st3))

def xa_be_x64_emit_fn_body(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, emit_ord, target, clo_self_vids, cmod1):
    return xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, None, emit_ord, target, clo_self_vids, cmod1)

# Compile one AIR-L function to x86-64 IR: MIR build, full or fast RA, optional post-RA check,
# optimistic frameless emission with automatic framed retry on negative-rbp access, and IR check.
def xa_be_x64_compile_fn_with_tgt(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target):
    mir_res = xa_be_x64_build_mir(air_l_fn, target)
    mfn = nth(0, mir_res)
    vmap = nth(1, mir_res)
    vrep_m = nth(2, mir_res)
    bmap = nth(3, mir_res)
    clo_self_vids = nth(4, mir_res)
    ra_res = (xa_air_ra_allocate_fast_opts(mfn, target, check_p) if al_truthy(fast_ra_p) else xa_air_ra_allocate_opts(mfn, target, check_p))
    ra_chk = (xa_air_ra_check_result(mfn, target, ra_res) if al_truthy(check_p) else [True, None])
    if (nth(0, ra_chk) is None):
        return xa_air_err(("Post-RA check failed in " + (xa_air_fn_name(air_l_fn) + (": " + xa_be_x64_join_errs(nth(1, ra_chk))))))
    else:
        fname = xa_air_fn_name(air_l_fn)
        fn_lbl = xa_be_x64_fn_lbl(fname, fn_lbl_map)
        fattrs = xa_air_fn_attrs(air_l_fn)
        noguard_p = xa_air_v_has_attr_p(fattrs, "noguard")
        entry_aliases = xa_be_x64_fn_entry_aliases(fattrs, None)
        blks = xa_air_fn_blocks(air_l_fn)
        nblks = xa_air_v_nblks(blks)
        bl_res = xa_be_x64_alloc_blk_lbls(0, nblks, {}, cmod)
        blk_lbl_map = head(bl_res)
        cmod1 = tail(bl_res)
        loc_map = xa_air_ra_res_loc_map(ra_res)
        use_cnt_m = xa_be_x64_count_fn_uses_blks(blks, 0, nblks, {})
        bjoin_m = xa_be_x64_build_bool_joins(blks, 0, nblks, use_cnt_m, {})
        emit_ord = xa_be_x64_partition_cold_order_ex(xa_air_ra_res_order(ra_res), blks, bjoin_m, None, None)
        fr0 = xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, sym("try-frameless"))
        res0 = xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr0, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1)
        need_retry = (xa_be_x64_ir_uses_neg_rbp_p(head(res0)) if al_truthy(xa_be_x64_fr_frameless_p(fr0)) else None)
        fr = (xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, sym("force-frame")) if al_truthy(need_retry) else fr0)
        res1 = (xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1) if al_truthy(need_retry) else res0)
        ir_list = head(res1)
        new_cmod = tail(res1)
        n_vregs = al_len(xa_air_ra_mfn_vregs(mfn))
        n_gc_slots = xa_be_x64_fr_n_tot(fr)
        tot_bytes = xa_be_x64_fr_tot_bytes(fr)
        chk = (xa_be_x64_check_ir_opts(ir_list, xa_be_x64_fr_counted_p(fr), n_gc_slots, noguard_p) if al_truthy(check_p) else cons(True, None))
        if (head(chk) is None):
            return xa_air_err(("Post-emission IR check failed in " + (fname + (": " + xa_be_x64_join_errs(tail(chk))))))
        else:
            return xa_air_ok([ir_list, new_cmod, [n_vregs, n_gc_slots, tot_bytes, xa_air_ra_res_mode(ra_res)]])

def xa_be_x64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p):
    return xa_be_x64_compile_fn_with_tgt(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_x64())

# Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled.
def xa_be_x64_compile_fn(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p):
    return xa_be_x64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, True)

# Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering.
def xa_be_x64_build_data_map_loop(entries, dm):
    if (entries is None):
        return dm
    else:
        d = head(entries)
        return xa_be_x64_build_data_map_loop(tail(entries), xa_sb_put(str(nth(0, d)), [str(nth(1, d)), nth(2, d)], dm))

# Compile every function in an AIR-L module sequentially while threading updated cmod intern tables.
def xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, acc):
    if (funcs is None):
        return xa_air_ok([reverse(acc), cmod])
    else:
        res = xa_be_x64_compile_fn_opts(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p)
        if al_truthy(xa_air_err_p(res)):
            return res
        else:
            payload = tail(res)
            fn_ir = nth(0, payload)
            cmod1 = nth(1, payload)
            return xa_be_x64_compile_mod_loop_opts(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, cons(fn_ir, acc))

# Compile a module's function list with post-RA and post-emission checks enabled.
def xa_be_x64_compile_mod_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, acc):
    return xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, True, acc)

# Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags.
def xa_be_x64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, verify_p, check_p):
    vres = (xa_air_verify_mod_opts(air_l_mod, allow_priv_p) if al_truthy(verify_p) else [True, None])
    if (nth(0, vres) is None):
        return xa_air_err(("AIR module verification failed: " + xa_be_x64_join_errs(nth(1, vres))))
    else:
        dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(air_l_mod), {})
        return xa_be_x64_compile_mod_loop_opts(xa_air_mod_funcs(air_l_mod), fn_lbl_map, dm, cmod, fast_ra_p, check_p, None)

# Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
def xa_be_x64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p):
    return xa_be_x64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, True, True)

# Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR.
def xa_be_x64_compile_mod(air_l_mod, fn_lbl_map, cmod, fast_ra_p):
    return xa_be_x64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, None)

# Re-run the post-emission IR checker across every compiled function in a selftest module.
def xa_be_x64_check_all_fns_ir(fn_irs, fns):
    if (fn_irs is None):
        return True
    else:
        f = head(fns)
        counted = (None if (not (xa_air_fn_attrs(f) is None)) else None)
        noguard_p = xa_air_v_has_attr_p(xa_air_fn_attrs(f), "noguard")
        ir = head(fn_irs)
        has_push_i = xa_be_x64_ir_has_pushi_p(ir)
        c = xa_be_x64_check_ir_opts(ir, has_push_i, 0, noguard_p)
        if al_truthy(head(c)):
            return xa_be_x64_check_all_fns_ir(tail(fn_irs), tail(fns))
        else:
            return None

# Selftest helper: check whether an IR list emits a counted-frame `push imm` (opcode 20).
def xa_be_x64_ir_has_pushi_p(ir):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and (head(head(ir)) == 20)):
        return True
    else:
        return xa_be_x64_ir_has_pushi_p(tail(ir))

# Selftest helper: check whether an IR list contains any instruction with the given opcode number.
def xa_be_x64_ir_has_op_p(ir, op):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and (head(head(ir)) == op)):
        return True
    else:
        return xa_be_x64_ir_has_op_p(tail(ir), op)

# Selftest helper: check whether an IR list contains an instruction matching an exact tuple.
def xa_be_x64_ir_has_exact_op_p(ir, pat):
    if (ir is None):
        return None
    elif (head(ir) == pat):
        return True
    else:
        return xa_be_x64_ir_has_exact_op_p(tail(ir), pat)

# Selftest helper: verify that an IR list copies closure-self out of entry register r10 (id 10).
def xa_be_x64_ir_has_r10_copy_p(ir):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_truthy((lambda ins: (((head(ins) == 1) and (nth(2, ins) == 10)) or ((head(ins) == 3) and (nth(3, ins) == 10))))(head(ir)))):
        return True
    else:
        return xa_be_x64_ir_has_r10_copy_p(tail(ir))

# Selftest helper: check whether an IR list references a given RIP-relative symbol label.
def xa_be_x64_ir_has_lbl_ref_p(ir, lbl):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_truthy((lambda ins: ((((head(ins) == 16) or (head(ins) == 15)) and (nth(2, ins) == lbl)) or ((head(ins) == 17) and (nth(1, ins) == lbl))))(head(ir)))):
        return True
    else:
        return xa_be_x64_ir_has_lbl_ref_p(tail(ir), lbl)

# Selftest helper: check whether an IR list defines a given assembly label (opcode 0).
def xa_be_x64_ir_has_lbl_def_p(ir, lbl):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and (head(head(ir)) == 0) and (nth(1, head(ir)) == lbl)):
        return True
    else:
        return xa_be_x64_ir_has_lbl_def_p(tail(ir), lbl)

# Selftest helper: check whether an IR list moves from or into a specific GPR id (e.g. hp=r12, hl=r13).
def xa_be_x64_ir_has_mov_reg_p(ir, reg):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_truthy((lambda ins: (lambda op: (((op == 1) and ((nth(1, ins) == reg) or (nth(2, ins) == reg))) or (((op == 2) and (nth(1, ins) == reg)) or ((op == 3) and (nth(3, ins) == reg)))))(head(ins)))(head(ir)))):
        return True
    else:
        return xa_be_x64_ir_has_mov_reg_p(tail(ir), reg)

# Selftest helper: check whether an IR list reads a specific GPR id as a move/store source.
def xa_be_x64_ir_has_src_reg_p(ir, reg):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_truthy((lambda ins: (lambda op: (((op == 1) and (nth(2, ins) == reg)) or ((op == 3) and (nth(3, ins) == reg))))(head(ins)))(head(ir)))):
        return True
    else:
        return xa_be_x64_ir_has_src_reg_p(tail(ir), reg)

# Selftest helper: count occurrences of a specific numeric opcode in an IR list.
def xa_be_x64_ir_count_op(ir, op, acc):
    if (ir is None):
        return acc
    elif (pairp(head(ir)) and (head(head(ir)) == op)):
        return xa_be_x64_ir_count_op(tail(ir), op, al_wrap((acc + 1)))
    else:
        return xa_be_x64_ir_count_op(tail(ir), op, acc)

# Verify tailcall frame-retention and safepoint invariants across fixture functions for x64 or a64.
def xa_be_x64_tail_frame_test_loop(fns, target, a64_p, fast_p):
    if (fns is None):
        return True
    else:
        f = head(fns)
        name = xa_air_fn_name(f)
        retains = ((name == "closure_zero") or ((name == "variadic_zero") or (name == "variadic_one")))
        counted = (retains if al_truthy(retains) else (name == "normal_call"))
        pr = (xa_be_a64_build_mir(f, target) if al_truthy(a64_p) else xa_be_x64_build_mir(f, target))
        mfn = nth(0, pr)
        minsts = xa_air_ra_mblk_minsts(xa_air_ra_mfn_blks(mfn)[0])
        flags = xa_air_ra_minst_flags(al_vec_ref(minsts, al_wrap((al_len(minsts) - 1))))
        ra = (xa_air_ra_allocate_fast(mfn, target) if al_truthy(fast_p) else xa_air_ra_allocate(mfn, target))
        fr = (xa_be_a64_build_frame(f, mfn, ra, nth(2, pr)) if al_truthy(a64_p) else xa_be_x64_build_frame(f, mfn, ra, nth(2, pr)))
        fr_counted = (xa_be_a64_fr_counted_p(fr) if al_truthy(a64_p) else xa_be_x64_fr_counted_p(fr))
        stage = (xa_be_a64_fr_max_stage(fr) if al_truthy(a64_p) else xa_be_x64_fr_max_stage(fr))
        raw_roots = (xa_be_a64_fr_saved_raw_offs(fr) if al_truthy(a64_p) else xa_be_x64_fr_saved_raw_offs(fr))
        if (((not (xa_air_ra_mfn_has_safepoint(mfn) is None)) == counted) and ((not (xa_air_ra_res_counted_p(ra) is None)) == counted) and ((not (fr_counted is None)) == counted) and al_truthy((((flags & 3) == 3) if al_truthy(retains) else ((flags & 1) == 0))) and (stage == (1 if (name == "variadic_one") else 0)) and ((not al_truthy(counted)) or (raw_roots is None)) and al_truthy(head(xa_air_ra_check_result(mfn, target, ra)))):
            return xa_be_x64_tail_frame_test_loop(tail(fns), target, a64_p, fast_p)
        else:
            raise RuntimeError(("tail frame layout mismatch in " + xa_air_ra_tgt_name(target) + " " + name))

# Run tailcall frame-layout regression checks under both full and fast RA on x64 or a64.
def xa_be_x64_tail_frame_selftest(a64_p):
    src = "(air-module tail_frame\n             (func closure_zero ((c val)) -> (val)\n               (block entry ((c val)) (tailcall.clo c)))\n             (func variadic_zero () -> (val)\n               (block entry () (tailcall.rt (sym rt_b_vec))))\n             (func variadic_one ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_vec) v)))\n             (func normal_call () -> (val)\n               (block entry ()\n                 (= (v val) (call.rt (sym rt_b_vec)))\n                 (ret v)))\n             (func fixed_jump ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_car) v)))\n             (func user_jump () -> (val)\n               (block entry () (tailcall variadic_zero))))"
    parsed = xa_air_parse_str(src)
    fns = (xa_air_mod_funcs(tail(parsed)) if al_truthy(head(parsed)) else raise_err(("tail frame fixture: " + tail(parsed))))
    target = (xa_air_ra_target_a64() if al_truthy(a64_p) else xa_air_ra_target_x64())
    return (xa_be_x64_tail_frame_test_loop(fns, target, a64_p, True) if al_truthy(xa_be_x64_tail_frame_test_loop(fns, target, a64_p, None)) else None)

# Comprehensive built-in self-test covering runtime ABIs, full/fast RA codegen, SIMD/FP/atomics,
# arenas/catches, privileged ops, SIB addressing, branch fusion, jump tables, and frameless retry.
def xa_be_x64_selftest():
    _tail_frame_check = xa_be_x64_tail_frame_selftest(None)
    abi_vec = xa_be_x64_rt_abi("rt_b_vec")
    abi_cons = xa_be_x64_rt_abi("rt_b_cons")
    abi_fxadd = xa_be_x64_rt_abi("rt_b_fx_add")
    abi_vsum = xa_be_x64_rt_abi("rt_b_i64_vec_sum")
    abi_auw = xa_be_x64_rt_abi("rt_arena_unwind_to")
    abi_self = xa_be_x64_rt_abi("rt_b_self")
    abi_unk = xa_be_x64_rt_abi("rt_b_custom_unknown")
    abi_schk = xa_be_x64_rt_abi("rt_slice_chk")
    abi_srstr = xa_be_x64_rt_abi("rt_str_range_to_str")
    abi_srsym = xa_be_x64_rt_abi("rt_str_range_to_sym")
    abi_mgsr = xa_be_x64_rt_abi("rt_map_get_str_range")
    abi_sreq = xa_be_x64_rt_abi("rt_str_range_eq")
    abi_nump = xa_be_x64_rt_abi("rt_b_numberp")
    abi_v2i = xa_be_x64_rt_abi("rt_val_to_i64")
    abi_i2v = xa_be_x64_rt_abi("rt_i64_to_val")
    abi_fbox = xa_be_x64_rt_abi("rt_f64_box_slow")
    abi_rst = xa_be_x64_rt_abi("rt_b_recv_stash_take")
    abi_rsp = xa_be_x64_rt_abi("rt_b_recv_stash_put")
    abi_rdl = xa_be_x64_rt_abi("rt_b_recv_deadline")
    abi_rmb = xa_be_x64_rt_abi("rt_b_recv_mbox_raw")
    abi_par = xa_be_x64_rt_abi("rt_b_par_run")
    abi_fut = xa_be_x64_rt_abi("rt_b_future")
    abi_frc = xa_be_x64_rt_abi("rt_b_force")
    abi_spw = xa_be_x64_rt_abi("rt_b_spawn")
    abi_snd = xa_be_x64_rt_abi("rt_b_send")
    abi_rcv = xa_be_x64_rt_abi("rt_b_recv")
    abi_rtm = xa_be_x64_rt_abi("rt_b_recv_timeout")
    abi_mon = xa_be_x64_rt_abi("rt_b_monitor")
    abi_pmp = xa_be_x64_rt_abi("rt_b_pmap")
    abi_pmv = xa_be_x64_rt_abi("rt_b_pmap_vec")
    abi_pfd = xa_be_x64_rt_abi("rt_b_pfold")
    abi_hmc = xa_be_x64_rt_abi("rt_b_hmac_sha256")
    hijack_fm = xa_sb_put("__xa_b_car", ["xfn_evil", "xclo_evil", 1], xa_sb_put("__xa_b_bogus", ["xfn_evil2", "xclo_evil2", 1], {}))
    abi_ok = ((nth(2, abi_vec) == True) and (al_eq(nth(5, abi_vec), sym("variadic")) and ((nth(3, abi_vec) == True) and ((nth(2, abi_cons) is None) and (al_eq(nth(5, abi_cons), sym("fixed")) and ((nth(1, abi_cons) == 2) and ((nth(2, abi_fxadd) is None) and ((nth(3, abi_fxadd) is None) and ((nth(3, abi_vsum) == True) and ((nth(3, abi_self) == True) and ((nth(3, abi_auw) is None) and ((nth(2, abi_unk) is None) and ((nth(3, abi_unk) == True) and ((xa_list_len(nth(4, abi_unk)) == 25) and ((nth(1, abi_schk) == 3) and ((nth(2, abi_schk) is None) and ((nth(3, abi_schk) is None) and ((nth(1, abi_srstr) == 3) and ((nth(2, abi_srstr) is None) and ((nth(3, abi_srstr) == True) and ((nth(1, abi_srsym) == 3) and ((nth(2, abi_srsym) is None) and ((nth(3, abi_srsym) == True) and ((nth(1, abi_mgsr) == 4) and ((nth(2, abi_mgsr) is None) and ((nth(3, abi_mgsr) is None) and ((nth(1, abi_sreq) == 4) and ((nth(2, abi_sreq) is None) and ((nth(3, abi_sreq) is None) and ((nth(1, abi_nump) == 1) and ((nth(2, abi_nump) is None) and ((nth(3, abi_nump) is None) and ((nth(1, abi_v2i) == 1) and ((nth(2, abi_v2i) is None) and ((nth(3, abi_v2i) is None) and ((nth(1, abi_i2v) == 1) and ((nth(2, abi_i2v) is None) and ((nth(3, abi_i2v) == True) and ((nth(1, abi_fbox) == 1) and ((nth(2, abi_fbox) is None) and ((nth(3, abi_fbox) == True) and ((nth(1, abi_rst) == 0) and ((nth(2, abi_rst) is None) and ((nth(3, abi_rst) is None) and ((nth(1, abi_rsp) == 1) and ((nth(2, abi_rsp) is None) and ((nth(3, abi_rsp) is None) and ((nth(1, abi_rdl) == 1) and ((nth(2, abi_rdl) is None) and ((nth(3, abi_rdl) is None) and ((nth(1, abi_rmb) == 1) and ((nth(2, abi_rmb) is None) and ((nth(3, abi_rmb) == True) and ((nth(1, abi_par) == 1) and ((nth(2, abi_par) is None) and ((nth(3, abi_par) == True) and ((nth(1, abi_fut) == 1) and ((nth(2, abi_fut) is None) and ((nth(3, abi_fut) == True) and ((nth(1, abi_frc) == 1) and ((nth(2, abi_frc) is None) and ((nth(3, abi_frc) == True) and ((nth(1, abi_spw) == 2) and ((nth(2, abi_spw) is None) and ((nth(3, abi_spw) == True) and ((nth(1, abi_snd) == 2) and ((nth(2, abi_snd) is None) and ((nth(3, abi_snd) == True) and ((nth(1, abi_rcv) == 0) and ((nth(2, abi_rcv) is None) and ((nth(3, abi_rcv) == True) and ((nth(1, abi_rtm) == 1) and ((nth(2, abi_rtm) is None) and ((nth(3, abi_rtm) == True) and ((nth(1, abi_mon) == 1) and ((nth(2, abi_mon) is None) and ((nth(3, abi_mon) == True) and ((nth(1, abi_pmp) == 2) and ((nth(2, abi_pmp) is None) and ((nth(3, abi_pmp) == True) and ((nth(1, abi_pmv) == 2) and ((nth(2, abi_pmv) is None) and ((nth(3, abi_pmv) == True) and ((nth(1, abi_pfd) == 4) and ((nth(2, abi_pfd) is None) and ((nth(3, abi_pfd) == True) and ((nth(1, abi_hmc) == 2) and ((nth(2, abi_hmc) is None) and ((nth(3, abi_hmc) == True) and ((xa_be_x64_clo_lbl("__xa_b_car", hijack_fm) == "rt_clo_car") and (xa_be_x64_clo_lbl("__xa_b_bogus", hijack_fm) is None)))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))
    air_src = "(air-module be_x64_test\n              (data d_str string \"hello\")\n              (data d_big bigint 123456789012345678901234567890)\n              (data d_f64 f64 3.5)\n              (data d_pair pair (1 . 2))\n              (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) a)\n                  (l.store (type val) p (i 16) g)\n                  (= (pv val) (l.tag p (i 1)))\n                  (l.store.wb (type val) pv (i 7) b)\n                  (ret pv g)))\n              (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n                (attrs (effects div trap) (caps))\n                (block entry ((x i64) (y i64) (fx f64) (fy f64))\n                  (= ((s i64) (ovf b1)) (l.add.ovf x y))\n                  (= (q i64) (l.sdiv s y))\n                  (= (r i64) (l.srem x y))\n                  (= (sh i64) (l.shl q r))\n                  (= (rt i32) (l.trunc q))\n                  (= (r32 i32) (l.trunc r))\n                  (= (rr i32) (l.rotr32 rt r32))\n                  (= (pc i64) (l.popcnt sh))\n                  (= (lz i64) (l.clz pc))\n                  (= (tz i64) (l.ctz lz))\n                  (= (has_sse2 b1) (l.cpu.has (sym sse2)))\n                  (= (fz f64) (l.fadd fx fy))\n                  (= (fm f64) (l.fma fx fy fz))\n                  (= (fs f64) (l.fsqrt fm))\n                  (= (fc b1) (l.fcmp (sym ult) fx fs))\n                  (= (f32a f32) (l.cvt.f32.f64 fx))\n                  (= (f32b f32) (l.cvt.f32.f64 fy))\n                  (= (f32m f32) (l.fma f32a f32b f32a))\n                  (= (f32s f32) (l.fsqrt f32m))\n                  (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n                  (= (fc64 i64) (l.zext fc))\n                  (= (f32c64 i64) (l.zext f32c))\n                  (= (cboth i64) (l.or fc64 f32c64))\n                  (= (tzc i64) (l.add tz cboth))\n                  (= (rri i64) (l.zext rr))\n                  (= (tzi i64) (l.add tzc rri))\n                  (= (fi i64) (l.cvt.i64.f64 fm))\n                  (= (sel i64) (l.select ovf fi tzi))\n                  (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n                (block b0 ((v0 i64))\n                  (= (b0v i64) (l.add v0 (i 10)))\n                  (ret b0v))\n                (block b1 ((v1 i64))\n                  (= (b1v i64) (l.sub v1 (i 1)))\n                  (ret b1v))\n                (block bdef ((vd i64))\n                  (ret vd)))\n              (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n                (attrs (effects) (caps))\n                (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n                  (= (s89 f64) (l.fadd a8 a9))\n                  (= (s f64) (l.fadd a0 s89))\n                  (= (cinf val) (h.const (f inf)))\n                  (ret cinf s)))\n              (func simd_mem ((p ptr) (n i64)) -> (i64)\n                (attrs (effects read write alloc move hp sync) (caps))\n                (block entry ((p ptr) (n i64))\n                  (l.storex (type i64) p n (i 8) (i 0) (i 42))\n                  (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n                  (= (c1 i32) (l.trunc (i 1)))\n                  (= (c2 i32) (l.trunc (i 2)))\n                  (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n                  (= (cnil val) (h.const nil))\n                  (= (dynp ptr) (l.alloc.fill n (i 6152) cnil))\n                  (= (dynt val) (l.tag dynp (i 1)))\n                  (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n                  (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n                  (= (vc (vec f64 2)) (v.fma va vb va))\n                  (v.store (type (vec f64 2)) dynp (i 0) vc)\n                  (= (rsum f64) (v.reduce vc))\n                  (= (c7 i32) (l.trunc (i 7)))\n                  (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n                  (= (vj (vec i32 4)) (v.add vi vi))\n                  (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n                  (= (msk i64) (v.movemask vceq))\n                  (= (ri i64) (l.cvt.i64.f64 rsum))\n                  (= (s1 i64) (l.add msk ri))\n                  (= (s2 i64) (l.add lv s1))\n                  (ret s2)))\n              (func arena_catch_mv ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps dyn))\n                (block entry ((x val) (n i64))\n                  (= cnil (h.const nil))\n                  (= ct (h.const t))\n                  (= csym (h.const (sym foo)))\n                  (= cstr (h.const \"hi\"))\n                  (= cs (h.const (data d_str)))\n                  (= cb (h.const (data d_big)))\n                  (= cf (h.const (data d_f64)))\n                  (= cp (h.const (data d_pair)))\n                  (= clo0 (h.clo.new (sym helper)))\n                  (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n                  (h.arena.enter)\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) r0)\n                  (l.store (type val) p (i 16) r1)\n                  (= (av val) (l.tag p (i 1)))\n                  (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n                  (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n                  (h.catch.enter (blk hblk))\n                  (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n                  (h.catch.exit)\n                  (ret cv))\n                (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n                  (ret hv0)))\n              (func tc_catch ((c val) (a0 val) (a1 val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync noreturn) (caps dyn))\n                (block entry ((c val) (a0 val) (a1 val))\n                  (= (x0 i64) (l.tc.load (type i64) (sym extra-argc)))\n                  (l.tc.store (sym mv-roots) (i 1) a0)\n                  (l.tc.store (type i64) (sym mv-count) x0)\n                  (h.catch.enter (blk hblk))\n                  (h.catch-ret a0 a1))\n                (block hblk ((hv0 val) (hv1 val)) (attrs handler)\n                  (tailcall.clo c hv0 hv1 c c c c c)))\n              (func tail_fp_target ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (= (s f64) (l.fadd a b))\n                  (ret s)))\n              (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (tailcall tail_fp_target b a)))\n              (func tail_leaf ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c b1) (l.lt x y))\n                  (br c tblk fblk))\n                (block tblk ()\n                  (ret x))\n                (block fblk ()\n                  (ret y)))\n              (func self_gc ((x val)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((x val))\n                  (= (me val) (call.rt (sym rt_b_self)))\n                  (l.store.wb (type val) x (i 7) me)\n                  (ret x)))\n              (func m3_features ((x val) (y i64) (fx f64) (fy f64)) -> (val)\n                (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n                (block entry ((x val) (y i64) (fx f64) (fy f64))\n                  (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n                  (l.store (type val) p1 (i 8) x)\n                  (l.store (type val) p1 (i 16) x)\n                  (= (t1 val) (l.tag p1 (i 1)))\n                  (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n                  (l.store (type val) p2 (i 8) t1)\n                  (l.store (type val) p2 (i 16) t1)\n                  (= (t2 val) (l.tag p2 (i 1)))\n                  (= (clo1 val) (h.clo.new (sym tail_leaf) t1 t2))\n                  (= (w1 i64) (l.shl y (i 3)))\n                  (= (v1 val) (l.fix.word w1) (attr tag0 t))\n                  (= ((s i64) (ovf b1)) (l.add.ovf y (i 1)))\n                  (br ovf (bovf s) (bfcmp s)))\n                (block bovf ((sv i64))\n                  (= (fv val) (l.fix.word sv))\n                  (ret fv))\n                (block bfcmp ((sv2 i64))\n                  (= (fc2 b1) (l.fcmp (sym oeq) fx fy))\n                  (br fc2 (bsw x) (bdef x)))\n                (block bsw ((k val))\n                  (switch k\n                    ((i 10) (barm0 k))\n                    ((i 11) (barm1 k))\n                    ((i 12) (barm0 k))\n                    ((i 13) (barm1 k))\n                    ((i 14) (barm0 k))\n                    (default (bdef k))))\n                (block barm0 ((a0 val))\n                  (ret a0))\n                (block barm1 ((a1 val))\n                  (ret a1))\n                (block bdef ((ad val))\n                  (ret ad))))"
    pr = xa_air_parse_str(air_src)
    parsed_ok = head(pr)
    mod_ir = (tail(pr) if al_truthy(parsed_ok) else None)
    fn_lbl_map = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: xa_sb_put("m3_features", ["xfn_m3_features", "xclo_m3_features", 4], __th_11))(xa_sb_put("self_gc", ["xfn_self_gc", "xclo_self_gc", 1], __th_10)))(xa_sb_put("tail_leaf", ["xfn_tail_leaf", "xclo_tail_leaf", 2], __th_9)))(xa_sb_put("tail_fp_swap", ["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2], __th_8)))(xa_sb_put("tail_fp_target", ["xfn_tail_fp_target", "xclo_tail_fp_target", 2], __th_7)))(xa_sb_put("tc_catch", ["xfn_tc_catch", "xclo_tc_catch", 3], __th_6)))(xa_sb_put("arena_catch_mv", ["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2], __th_5)))(xa_sb_put("simd_mem", ["xfn_simd_mem", "xclo_simd_mem", 2], __th_4)))(xa_sb_put("fp10_mix", ["xfn_fp10_mix", "xclo_fp10_mix", 11], __th_3)))(xa_sb_put("arith_ops", ["xfn_arith_ops", "xclo_arith_ops", 4], __th_2)))(xa_sb_put("helper", ["xfn_helper", "xclo_helper", 7], __th_1)))({})
    cmod0 = xa_cmod_new()
    res_full = (xa_be_x64_compile_mod(mod_ir, fn_lbl_map, cmod0, None) if al_truthy(parsed_ok) else xa_air_err("parse failed"))
    res_fast = (xa_be_x64_compile_mod(mod_ir, fn_lbl_map, cmod0, True) if al_truthy(parsed_ok) else xa_air_err("parse failed"))
    full_ok = (xa_be_x64_check_all_fns_ir(nth(0, tail(res_full)), xa_air_mod_funcs(mod_ir)) if (not al_truthy(xa_air_err_p(res_full))) else None)
    fast_ok = (xa_be_x64_check_all_fns_ir(nth(0, tail(res_fast)), xa_air_mod_funcs(mod_ir)) if (not al_truthy(xa_air_err_p(res_fast))) else None)
    m3_ir = (head(reverse(nth(0, tail(res_full)))) if al_truthy(full_ok) else None)
    leaf_ir = (nth(8, nth(0, tail(res_full))) if al_truthy(full_ok) else None)
    self_gc_ir = (nth(9, nth(0, tail(res_full))) if al_truthy(full_ok) else None)
    m3_checks = (((((((xa_be_x64_ir_has_lbl_ref_p(m3_ir, "xpc_42_t") if al_truthy(xa_be_x64_ir_has_lbl_ref_p(m3_ir, "xpc_42_c")) else None) if al_truthy(xa_be_x64_ir_has_op_p(m3_ir, 68)) else None) if al_truthy(xa_be_x64_ir_has_op_p(m3_ir, 60)) else None) if al_truthy(xa_be_x64_ir_has_op_p(m3_ir, 44)) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(leaf_ir, 28))) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(leaf_ir, 76))) else None) if al_truthy(full_ok) else None)
    peep_ok = ((lambda p0: (pairp(p0) and (head(p0) == [0, "xfn_helper"])))(xa_peephole_for_mod(head(nth(0, tail(res_full))), nth(1, tail(res_full)))) if al_truthy(full_ok) else None)
    vb_src = "(air-module vb_mod\n              (func vb_test ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (w i64) (l.val.bits x))\n                  (= (y val) (l.fix.word w) (attr tag0 t))\n                  (ret y))))"
    vb_pr = xa_air_parse_str(vb_src)
    vb_res = (xa_be_x64_compile_fn(head(xa_air_mod_funcs(tail(vb_pr))), fn_lbl_map, {}, cmod0, None) if al_truthy(head(vb_pr)) else xa_air_err("vb parse failed"))
    vb_ok = (((not al_truthy(xa_be_x64_ir_has_op_p(nth(0, tail(vb_res)), 31))) if al_truthy(head(xa_be_x64_check_ir(nth(0, tail(vb_res)), None, 0))) else None) if (not al_truthy(xa_air_err_p(vb_res))) else None)
    cs_src = "(air-module cs_mod\n              (func cs_fn ((x val)) -> (val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (me val) (h.const nil))\n                  (= (p val) (call.rt (sym rt_b_cons) me x))\n                  (= (r val) (call.rt (sym rt_b_cons) p me))\n                  (ret r))))"
    cs_pr = xa_air_parse_str(cs_src)
    cs_fn0 = (head(xa_air_mod_funcs(tail(cs_pr))) if al_truthy(head(cs_pr)) else None)
    cs_blk0 = (None if (cs_fn0 is None) else xa_air_v_blk_at(xa_air_fn_blocks(cs_fn0), 0))
    cs_insts = (None if (cs_blk0 is None) else xa_air_list_to_vec([xa_air_mk_inst([["me", "val"]], "l.clo.self", None, None, None, None), xa_air_v_inst_at(xa_air_blk_insts(cs_blk0), 1), xa_air_v_inst_at(xa_air_blk_insts(cs_blk0), 2)]))
    cs_fn1 = (None if (cs_fn0 is None) else xa_air_mk_fn(xa_air_fn_name(cs_fn0), xa_air_fn_params(cs_fn0), xa_air_fn_rets(cs_fn0), xa_air_fn_effects(cs_fn0), xa_air_fn_caps(cs_fn0), xa_air_list_to_vec([xa_air_mk_blk(0, "entry", xa_air_blk_params(cs_blk0), cs_insts, xa_air_blk_term(cs_blk0), xa_air_blk_attrs(cs_blk0))]), xa_air_fn_valtbl(cs_fn0), xa_air_fn_valord(cs_fn0), xa_air_fn_blkidx(cs_fn0), xa_air_fn_attrs(cs_fn0)))
    cs_res_full = (xa_air_err("cs parse") if (cs_fn1 is None) else xa_be_x64_compile_fn(cs_fn1, fn_lbl_map, {}, cmod0, None))
    cs_res_fast = (xa_air_err("cs parse") if (cs_fn1 is None) else xa_be_x64_compile_fn(cs_fn1, fn_lbl_map, {}, cmod0, True))
    cs_ok = (((((xa_be_x64_ir_has_r10_copy_p(nth(0, tail(cs_res_fast))) if al_truthy(xa_be_x64_ir_has_r10_copy_p(nth(0, tail(cs_res_full)))) else None) if al_truthy(xa_be_x64_ir_has_pushi_p(nth(0, tail(cs_res_fast)))) else None) if al_truthy(xa_be_x64_ir_has_pushi_p(nth(0, tail(cs_res_full)))) else None) if (not al_truthy(xa_air_err_p(cs_res_fast))) else None) if (not al_truthy(xa_air_err_p(cs_res_full))) else None)
    par_cmod = make_xa_cmod(xa_cmod_xcmcode(cmod0), xa_cmod_xcmcold(cmod0), xa_cmod_xcmid(cmod0), xa_cmod_xcmfuns(cmod0), xa_cmod_xcmfunord(cmod0), xa_cmod_xcmglobs(cmod0), xa_cmod_xcmglobord(cmod0), xa_cmod_xcmtops(cmod0), xa_cmod_xcmlams(cmod0), xa_cmod_xcmsyms(cmod0), xa_cmod_xcmsymord(cmod0), xa_cmod_xcmstrs(cmod0), xa_cmod_xcmstrord(cmod0), xa_cmod_xcmbigs(cmod0), xa_cmod_xcmbigord(cmod0), xa_cmod_xcmquos(cmod0), xa_cmod_xcmdata(cmod0), xa_cmod_xcminline(cmod0), xa_cmod_xcmlocals(cmod0), xa_cmod_xcmexports(cmod0), xa_cmod_xcmfixparams(cmod0), xa_cmod_xcmprof(cmod0), "_p2_", xa_cmod_xcmpure(cmod0), xa_cmod_xcmo2(cmod0))
    par_lbl_ok = (head(xa_be_x64_new_data_lbl("xjtbl_", [None, None, par_cmod])) == "_p2_xjtbl_1")
    neg_chk = xa_be_x64_check_ir([[0, "xfn_bad"], [21]], True, 2)
    neg_ok = (head(neg_chk) is None)
    h2_src = "(air-module h2_mod\n              (func h2_fn ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.const 576460752303423488))\n                  (= (w i64) (l.val.bits c))\n                  (= (s i64) (l.shl (i 1) w))\n                  (= (r i64) (l.rotr32 (i 305419896) w))\n                  (= (sm i64) (l.add s r))\n                  (= (sh i64) (l.shl sm (i 3)))\n                  (= (out val) (l.fix.word sh) (attr tag0 t))\n                  (ret out))))"
    h2_pr = xa_air_parse_str(h2_src)
    h2_opt = (xa_air_opt_l_fn(head(xa_air_mod_funcs(tail(h2_pr)))) if al_truthy(head(h2_pr)) else None)
    h2_res = (xa_air_err("h2 parse failed") if (h2_opt is None) else xa_be_x64_compile_fn(h2_opt, fn_lbl_map, {}, cmod0, None))
    h2_ok = (head(xa_be_x64_check_ir(nth(0, tail(h2_res)), None, 0)) if (not al_truthy(xa_air_err_p(h2_res))) else None)
    self_counted_ok = (xa_be_x64_ir_has_pushi_p(self_gc_ir) if al_truthy(full_ok) else None)
    priv_src = "(air-module priv_mod\n              (attrs privileged)\n              (func rt_priv_test ((x i64)) -> (val)\n                (attrs (effects read hp) noguard (entry \"rt_alias_test\"))\n                (block entry ((x i64))\n                  (= (hp i64) (l.hp.get))\n                  (= (hl i64) (l.hl.get))\n                  (= (fp i64) (l.fp.get))\n                  (= (p0 ptr) (l.i64.to.ptr hp))\n                  (= (p1 ptr) (l.ptr.add p0 (i 16)))\n                  (= (p2 ptr) (l.ptr.add p1 x))\n                  (= (a0 i64) (l.ptr.to.i64 p2))\n                  (= (sa i64) (l.sym.addr (sym rt_val_t)))\n                  (= (sum0 i64) (l.add a0 hl))\n                  (= (sum1 i64) (l.add sum0 fp))\n                  (= (sum2 i64) (l.add sum1 sa))\n                  (l.hp.set hp)\n                  (l.hl.set hl)\n                  (= (out val) (l.val.from.i64 sum2))\n                  (ret out))))"
    priv_pr = xa_air_parse_str(priv_src)
    priv_mod = (tail(priv_pr) if al_truthy(head(priv_pr)) else None)
    priv_nopriv_err = (None if (priv_mod is None) else xa_air_err_p(xa_be_x64_compile_mod(priv_mod, fn_lbl_map, cmod0, None)))
    priv_res_full = (xa_air_err("priv parse") if (priv_mod is None) else xa_be_x64_compile_mod_opts(priv_mod, fn_lbl_map, cmod0, None, True))
    priv_res_fast = (xa_air_err("priv parse") if (priv_mod is None) else xa_be_x64_compile_mod_opts(priv_mod, fn_lbl_map, cmod0, True, True))
    priv_ir_full = (None if al_truthy(xa_air_err_p(priv_res_full)) else head(nth(0, tail(priv_res_full))))
    priv_ir_fast = (None if al_truthy(xa_air_err_p(priv_res_fast)) else head(nth(0, tail(priv_res_fast))))
    priv_ok = (((((((((((((((((((((((head(xa_be_x64_check_ir_opts(priv_ir_fast, None, 0, True)) if al_truthy(head(xa_be_x64_check_ir_opts(priv_ir_full, None, 0, True))) else None) if al_truthy(xa_be_x64_ir_has_src_reg_p(priv_ir_fast, 5)) else None) if al_truthy(xa_be_x64_ir_has_src_reg_p(priv_ir_full, 5)) else None) if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_fast, 13)) else None) if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_full, 13)) else None) if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_fast, 12)) else None) if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_full, 12)) else None) if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_fast, 23), lambda: xa_be_x64_ir_has_op_p(priv_ir_fast, 148))) else None) if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_full, 23), lambda: xa_be_x64_ir_has_op_p(priv_ir_full, 148))) else None) if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_fast, 11), lambda: xa_be_x64_ir_has_op_p(priv_ir_fast, 14))) else None) if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_full, 11), lambda: xa_be_x64_ir_has_op_p(priv_ir_full, 14))) else None) if al_truthy(xa_be_x64_ir_has_lbl_ref_p(priv_ir_fast, "rt_val_t")) else None) if al_truthy(xa_be_x64_ir_has_lbl_ref_p(priv_ir_full, "rt_val_t")) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(priv_ir_fast, 70))) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(priv_ir_full, 70))) else None) if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_fast, "rt_alias_test")) else None) if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_fast, "xfn_rt_priv_test")) else None) if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_full, "rt_alias_test")) else None) if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_full, "xfn_rt_priv_test")) else None) if (not al_truthy(xa_air_err_p(priv_res_fast))) else None) if (not al_truthy(xa_air_err_p(priv_res_full))) else None) if al_truthy(priv_nopriv_err) else None) if (not (priv_mod is None)) else None)
    m4b_sys_ok = ((xa_be_x64_sys_num("fchmod") == 91) and ((xa_be_x64_sys_num("prctl") == 157) and ((xa_be_x64_sys_num("accept4") == 288) and ((xa_be_x64_sys_num("prlimit64") == 302) and ((xa_be_x64_sys_num("seccomp") == 317) and ((xa_be_x64_sys_num("statx") == 332) and (xa_be_x64_sys_num("close_range") == 436)))))))
    m4b_src = "(air-module m4b_x64_mod (attrs privileged)\n              (func m4b_alloca_only ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 7))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_only ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))"
    m4b_pr = xa_air_parse_str(m4b_src)
    m4b_mod = (tail(m4b_pr) if al_truthy(head(m4b_pr)) else None)
    m4b_res = (xa_air_err("m4b parse") if (m4b_mod is None) else xa_be_x64_compile_mod_opts(m4b_mod, fn_lbl_map, cmod0, None, True))
    m4b_irs = (None if al_truthy(xa_air_err_p(m4b_res)) else nth(0, tail(m4b_res)))
    m4b_al_ir = (None if (m4b_irs is None) else nth(0, m4b_irs))
    m4b_fl_ir = (None if (m4b_irs is None) else nth(1, m4b_irs))
    m4b_sy_ir = (None if (m4b_irs is None) else nth(2, m4b_irs))
    m4b_ok = (((((((((head(xa_be_x64_check_ir_opts(m4b_sy_ir, None, 0, True)) if al_truthy(xa_be_x64_ir_has_op_p(m4b_sy_ir, 53)) else None) if al_truthy(head(xa_be_x64_check_ir_opts(m4b_fl_ir, None, 0, True))) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(m4b_fl_ir, 18))) else None) if al_truthy(head(xa_be_x64_check_ir_opts(m4b_al_ir, None, 0, True))) else None) if al_truthy(xa_be_x64_ir_has_op_p(m4b_al_ir, 14)) else None) if al_truthy(xa_be_x64_ir_has_op_p(m4b_al_ir, 18)) else None) if (not al_truthy(xa_air_err_p(m4b_res))) else None) if (not (m4b_mod is None)) else None) if al_truthy(m4b_sys_ok) else None)
    sh_fr = [sym("x64-frame"), None, None, 0, 0, 0, 0, None, None, {}, -16, -24, -32, -40, 48, 48, {}, None, {}, None, 0, 0, {}]
    sh_vm = xa_sb_put("a", 0, xa_sb_put("b", 1, {}))
    sh_lm = xa_sb_put(0, "rcx", xa_sb_put(1, "rax", {}))
    sh_ir = reverse(nth(0, xa_be_x64_emit_shift(57, 57, "shl", "i64", cons(sym("gpr"), 0), [sym("var"), "a"], [sym("var"), "b"], sh_lm, sh_vm, sh_fr, {}, [None, None, cmod0])))
    sh_ok = ((xa_be_x64_ir_has_exact_op_p(sh_ir, [1, 1, 11]) if al_truthy(xa_be_x64_ir_has_exact_op_p(sh_ir, [1, 0, 1])) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sh_ir, [1, 11, 0])) else None)
    lim_ok = ((((((((not al_truthy(xa_be_x64_extra_arg_slot_ok_p(1023, sym("simd")))) if al_truthy(xa_be_x64_extra_arg_slot_ok_p(1022, sym("simd"))) else None) if (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(1024, sym("gpr")))) else None) if al_truthy(xa_be_x64_extra_arg_slot_ok_p(1023, sym("gpr"))) else None) if (not al_truthy(xa_be_x64_fp_ret_count_ok_p(9))) else None) if al_truthy(xa_be_x64_fp_ret_count_ok_p(8)) else None) if (not al_truthy(xa_be_x64_mv_off_ok_p(8))) else None) if al_truthy(xa_be_x64_mv_off_ok_p(7)) else None)
    sx_vm = xa_sb_put("b", 0, xa_sb_put("i", 1, xa_sb_put("v", 2, xa_sb_put("bp", 3, xa_sb_put("r13", 4, xa_sb_put("sp", 5, xa_sb_put("r12", 6, {})))))))
    sx_lm = xa_sb_put(0, "rax", xa_sb_put(1, "rcx", xa_sb_put(2, "rdx", xa_sb_put(3, "rbp", xa_sb_put(4, "r13", xa_sb_put(5, "rsp", xa_sb_put(6, "r12", {})))))))
    sx_l64 = reverse(nth(0, xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 8], [sym("imm-i"), 0]], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_l32 = reverse(nth(0, xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i32"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 4], [sym("imm-i"), 0]], "i32", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_l8 = reverse(nth(0, xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i8"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 1], [sym("imm-i"), 0]], "i8", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_s64 = reverse(nth(0, xa_be_x64_emit_storex([[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 8], [sym("imm-i"), 0], [sym("var"), "v"]], {}, sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_s32 = reverse(nth(0, xa_be_x64_emit_storex([[sym("imm-type"), "i32"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 4], [sym("imm-i"), 0], [sym("var"), "v"]], {}, sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_s8 = reverse(nth(0, xa_be_x64_emit_storex([[sym("imm-type"), "i8"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 1], [sym("imm-i"), 0], [sym("var"), "v"]], {}, sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_rbp = reverse(nth(0, xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i64"], [sym("var"), "bp"], [sym("var"), "i"], [sym("imm-i"), 8], [sym("imm-i"), 0]], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_r13 = reverse(nth(0, xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i64"], [sym("var"), "r13"], [sym("var"), "i"], [sym("imm-i"), 8], [sym("imm-i"), 0]], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_rsp = reverse(nth(0, xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "sp"], [sym("imm-i"), 8], [sym("imm-i"), 0]], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_r12 = reverse(nth(0, xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "r12"], [sym("imm-i"), 8], [sym("imm-i"), 0]], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_d16 = reverse(nth(0, xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 8], [sym("imm-i"), 16]], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_sd16 = reverse(nth(0, xa_be_x64_emit_storex([[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 8], [sym("imm-i"), 16], [sym("var"), "v"]], {}, sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    sx_ok = (((((((((((((((((((((head(xa_be_x64_check_ir_opts(cons([0, "xfn_sx"], xa_append_fast(sx_r13, [[21]])), None, 0, True)) if al_truthy(head(xa_be_x64_check_ir_opts(cons([0, "xfn_sx"], xa_append_fast(sx_rbp, [[21]])), None, 0, True))) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_sd16, [45, 0, 1, 2, 16])) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_d16, [44, 2, 0, 1, 16])) else None) if al_truthy(xa_be_x64_ir_has_op_p(sx_r12, 34)) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(sx_r12, 44))) else None) if al_truthy(xa_be_x64_ir_has_op_p(sx_rsp, 34)) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(sx_rsp, 44))) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_r13, [44, 2, 13, 1])) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_rbp, [44, 2, 5, 1])) else None) if (xa_list_len(sx_s8) == 1) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_s8, [41, 0, 1, 2])) else None) if (xa_list_len(sx_s32) == 1) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_s32, [43, 0, 1, 2])) else None) if (xa_list_len(sx_s64) == 1) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_s64, [45, 0, 1, 2])) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_l8, [40, 2, 0, 1])) else None) if (xa_be_x64_ir_count_op(sx_l32, 36, 0) == 0) else None) if (xa_be_x64_ir_count_op(sx_l32, 34, 0) == 0) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_l32, [120, 2, 0, 1])) else None) if (xa_list_len(sx_l64) == 1) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_l64, [44, 2, 0, 1])) else None)
    r3_nogc_ok = ((nth(3, xa_be_x64_rt_abi("rt_b_lt")) is None) and ((nth(3, xa_be_x64_rt_abi("rt_b_gt")) is None) and ((nth(3, xa_be_x64_rt_abi("rt_b_le")) is None) and ((nth(3, xa_be_x64_rt_abi("rt_b_ge")) is None) and ((nth(3, xa_be_x64_rt_abi("rt_b_num_eq")) is None) and ((nth(3, xa_be_x64_rt_abi("rt_b_nth")) is None) and ((nth(3, xa_be_x64_rt_abi("rt_f64_both")) is None) and ((nth(3, xa_be_x64_rt_abi("rt_big_cmp_abs")) is None) and ((nth(3, xa_be_x64_rt_abi("rt_el_core")) is None) and ((nth(3, xa_be_x64_rt_abi("rt_ryu_ent_mv")) is None) and ((nth(3, xa_be_x64_rt_abi("rt_b_int")) == True) and ((nth(3, xa_be_x64_rt_abi("rt_b_f64_to_int")) == True) and ((nth(3, xa_be_x64_rt_abi("rt_b_string_to_number")) == True) and ((nth(3, xa_be_x64_rt_abi("rt_b_string_ref")) == True) and (nth(3, xa_be_x64_rt_abi("rt_b_elt")) == True)))))))))))))))
    r3_src = "(air-module r3_mod\n              (func r3_clz_leaf ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (z i64) (l.clz x))\n                  (ret z)))\n              (func r3_sel_leaf ((c b1) (a i64) (b i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((c b1) (a i64) (b i64))\n                  (= (s i64) (l.select c a b))\n                  (ret s)))\n              (func r3_load_leaf ((p ptr)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((p ptr))\n                  (= (v i64) (l.load (type i64) p (i 8)))\n                  (= (w i64) (l.shl v (i 2)))\n                  (ret w)))\n              (func r3_bswap_fallback ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (y i64) (l.bswap x))\n                  (ret y)))\n              (func r3_mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memset d (i 65) n)\n                  (l.memcpy d s n)\n                  (ret n))))"
    r3_pr = xa_air_parse_str(r3_src)
    r3_mod = (tail(r3_pr) if al_truthy(head(r3_pr)) else None)
    r3_fn_map = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_sb_put("r3_mem_ops", ["xfn_r3_mem", "xclo_r3_mem", 3], __th_5))(xa_sb_put("r3_bswap_fallback", ["xfn_r3_bswap", "xclo_r3_bswap", 1], __th_4)))(xa_sb_put("r3_load_leaf", ["xfn_r3_load", "xclo_r3_load", 1], __th_3)))(xa_sb_put("r3_sel_leaf", ["xfn_r3_sel", "xclo_r3_sel", 3], __th_2)))(xa_sb_put("r3_clz_leaf", ["xfn_r3_clz", "xclo_r3_clz", 1], __th_1)))({})
    r3_res = (xa_air_err("r3 parse") if (r3_mod is None) else xa_be_x64_compile_mod(r3_mod, r3_fn_map, cmod0, None))
    r3_irs = (None if al_truthy(xa_air_err_p(r3_res)) else nth(0, tail(r3_res)))
    r3_clz_ir = (None if (r3_irs is None) else nth(0, r3_irs))
    r3_sel_ir = (None if (r3_irs is None) else nth(1, r3_irs))
    r3_load_ir = (None if (r3_irs is None) else nth(2, r3_irs))
    r3_bsw_ir = (None if (r3_irs is None) else nth(3, r3_irs))
    r3_mem_ir = (None if (r3_irs is None) else nth(4, r3_irs))
    sel_vm = xa_sb_put("c", 0, xa_sb_put("t", 1, xa_sb_put("f", 2, {})))
    sel_lm_c = xa_sb_put(0, "rax", xa_sb_put(1, "rcx", xa_sb_put(2, "rdx", {})))
    sel_c_alias = reverse(nth(0, xa_be_x64_emit_select(cons(sym("gpr"), 0), [sym("var"), "c"], [sym("var"), "t"], [sym("imm-i"), 9], sel_lm_c, sel_vm, sh_fr, {}, [None, None, cmod0])))
    sel_t_alias = reverse(nth(0, xa_be_x64_emit_select(cons(sym("gpr"), 1), [sym("var"), "c"], [sym("var"), "t"], [sym("imm-i"), 9], sel_lm_c, sel_vm, sh_fr, {}, [None, None, cmod0])))
    sel_f_alias = reverse(nth(0, xa_be_x64_emit_select(cons(sym("gpr"), 2), [sym("var"), "c"], [sym("imm-i"), 4], [sym("var"), "f"], sel_lm_c, sel_vm, sh_fr, {}, [None, None, cmod0])))
    sel_str_c = reverse(nth(0, xa_be_x64_emit_select(cons(sym("gpr"), 0), [sym("var"), "c"], [sym("imm-str"), "hi"], [sym("imm-nil")], sel_lm_c, sel_vm, sh_fr, {}, [None, None, cmod0])))
    clz_alias = reverse(nth(0, xa_be_x64_emit_clz_clean(cons(sym("gpr"), 0), [sym("var"), "c"], sel_lm_c, sel_vm, sh_fr, {}, [None, None, cmod0])))
    r3_ok = (((((((((((((((((((((((((xa_be_x64_ir_has_op_p(r3_bsw_ir, 18) if (not al_truthy(xa_be_x64_ir_has_op_p(r3_load_ir, 18))) else None) if al_truthy(xa_be_x64_ir_has_op_p(sel_str_c, 5)) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_f_alias, [76, "ne", 2, 11])) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_t_alias, [76, "e", 1, 11])) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_c_alias, [76, "ne", 0, 1])) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_c_alias, [28, 0, 0])) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 18))) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 7))) else None) if (xa_be_x64_ir_count_op(r3_sel_ir, 5, 0) == 1) else None) if al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 76)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 54)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 55)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 39)) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(r3_mem_ir, [3, 7, 0, 0])) else None) if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 37)) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(r3_mem_ir, [4, 0, 72340172838076673])) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(clz_alias, [139, 0, 11])) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(clz_alias, [1, 11, 0])) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 18))) else None) if al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 33)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 139)) else None) if al_truthy(xa_be_x64_check_all_fns_ir(r3_irs, xa_air_mod_funcs(r3_mod))) else None) if (not al_truthy(xa_air_err_p(r3_res))) else None) if (not (r3_mod is None)) else None) if al_truthy(r3_nogc_ok) else None)
    r4e_src = "(air-module r4e_mod\n              (func r4e_mcp_imm ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 15))\n                  (ret (i 15))))\n              (func r4e_call_clo_fast ((c val) (a val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                (block entry ((c val) (a val))\n                  (= (r val) (call.clo c c a))\n                  (ret r))))"
    r4e_pr = xa_air_parse_str(r4e_src)
    r4e_mod = (tail(r4e_pr) if al_truthy(head(r4e_pr)) else None)
    r4e_res = (xa_air_err("r4e parse") if (r4e_mod is None) else xa_be_x64_compile_mod(r4e_mod, {}, cmod0, None))
    r4e_irs = (None if al_truthy(xa_air_err_p(r4e_res)) else nth(0, tail(r4e_res)))
    r4e_mcp_ir = (None if (r4e_irs is None) else nth(0, r4e_irs))
    r4e_clo_ir = (None if (r4e_irs is None) else nth(1, r4e_irs))
    r4e_ok = ((((((((((((((xa_be_x64_ir_has_exact_op_p(r4e_clo_ir, [9, "rt_call_clo"]) if al_truthy(xa_be_x64_ir_has_exact_op_p(r4e_clo_ir, [59, 11])) else None) if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 38)) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(r3_mem_ir, [10, 1, 64])) else None) if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 39)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 38)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 136)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 135)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 3)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 2)) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 54))) else None) if (not al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 55))) else None) if al_truthy(xa_be_x64_check_all_fns_ir(r4e_irs, xa_air_mod_funcs(r4e_mod))) else None) if (not al_truthy(xa_air_err_p(r4e_res))) else None) if (not (r4e_mod is None)) else None)
    abi_f64str = xa_be_x64_rt_abi("rt_f64_to_str_raw")
    r5_src = "(air-module r5_mod\n              (func r5_ops ((p ptr) (x i64) (y i64)) -> (i64)\n                (attrs (effects read write div) (caps))\n                (block entry ((p ptr) (x i64) (y i64))\n                  (l.store (type i64) p (i 8) (i 0))\n                  (= (w16 i16) (l.load (type i16) p (i 16)))\n                  (l.store (type i16) p (i 16) w16)\n                  (= (w32 i32) (l.trunc x))\n                  (= (w32e i64) (l.sext w32))\n                  (= (m5 i64) (l.mul x (i 5)))\n                  (= (a3 i64) (l.add y w32e))\n                  (= (negp b1) (l.lt x (i 0)))\n                  (= (neg64 i64) (l.zext negp))\n                  (= (s0 i64) (l.add m5 a3))\n                  (= (s1 i64) (l.add s0 neg64))\n                  (jump (loop_hdr s1)))\n                (block loop_hdr ((k i64)) (attrs loop-header)\n                  (= (k1 i64) (l.sub k (i 1)))\n                  (= (done b1) (l.eq k1 (i 0)))\n                  (br done (exit_b k1) (loop_hdr k1)))\n                (block exit_b ((res i64))\n                  (ret res)))\n              (func r5_f64_str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s))))"
    r5_pr = xa_air_parse_str(r5_src)
    r5_mod = (tail(r5_pr) if al_truthy(head(r5_pr)) else None)
    r5_res = (xa_air_err("r5 parse") if (r5_mod is None) else xa_be_x64_compile_mod(r5_mod, {}, cmod0, None))
    r5_irs = (None if al_truthy(xa_air_err_p(r5_res)) else nth(0, tail(r5_res)))
    r5_ops_ir = (None if (r5_irs is None) else nth(0, r5_irs))
    r5_f64_ir = (None if (r5_irs is None) else nth(1, r5_irs))
    r5_cmp0 = reverse(nth(0, xa_be_x64_emit_cmp_b1("l", cons(sym("gpr"), 0), [sym("var"), "b"], [sym("imm-i"), 0], sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])))
    r5_ok = ((((((((((((((((((((xa_be_x64_ir_has_exact_op_p(r5_f64_ir, [150, 224, 0]) if (not al_truthy(xa_be_x64_ir_has_op_p(r5_f64_ir, 80))) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_f64_ir, [9, "rt_f64_to_str_raw"])) else None) if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 51)) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_ops_ir, [150, 224, 0])) else None) if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 148)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 145)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 144)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 143)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 142)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 141)) else None) if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 140)) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_cmp0, [141, 0])) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_cmp0, [140, "s", 0])) else None) if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_cmp0, [28, 0, 0])) else None) if al_truthy(xa_be_x64_check_all_fns_ir(r5_irs, xa_air_mod_funcs(r5_mod))) else None) if (not al_truthy(xa_air_err_p(r5_res))) else None) if (not (r5_mod is None)) else None) if (nth(3, abi_f64str) == True) else None) if (nth(2, abi_f64str) is None) else None) if (nth(1, abi_f64str) == 1) else None)
    bj_pr = xa_air_parse_str("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))")
    bj_mod = (tail(bj_pr) if al_truthy(head(bj_pr)) else raise_err(("bj parse: " + tail(bj_pr))))
    bj_fmap = xa_sb_put("bj_bug", ["xfn_bj_bug", "xclo_bj_bug", 2], {})
    bj_res = xa_be_x64_compile_mod_opts(bj_mod, bj_fmap, cmod0, None, True)
    bj_ir = (None if al_truthy(xa_air_err_p(bj_res)) else nth(0, nth(0, tail(bj_res))))
    bi_and_ok = (xa_be_x64_and_test_info(xa_air_mk_inst([["t", "i64"]], "l.and", [[sym("var"), "x"], [sym("imm-i"), 7]], None, None, None), xa_air_mk_inst([["c", "b1"]], "l.eq", [[sym("var"), "t"], [sym("imm-i"), -9223372036854775808]], None, None, None), xa_sb_put("t", 1, {}), {}, {}, None) is None)
    bi_bj_ok = (xa_be_x64_bool_join_info([sym("air-blk"), 1, "j", [["p", "i64", None]], xa_air_list_to_vec([xa_air_mk_inst([["q", "b1"]], "l.eq", [[sym("var"), "p"], [sym("imm-i"), -9223372036854775808]], None, None, None)]), xa_air_mk_term(sym("br"), [[sym("var"), "q"], [sym("blk-ref"), "t", None], [sym("blk-ref"), "f", None]], None, None), None], 1, xa_sb_put("p", 1, xa_sb_put("q", 1, {}))) is None)
    fl_peep = xa_be_x64_peep_run([[23, 0, 1], [28, 0, 0], [5, "e", 10], [1, 2, 3], [76, "o", 2, 1], [0, 10]], xa_sb_put(10, True, {}), -1000000000, True, None, None, None, None, None)
    adv_ok = ((((xa_be_x64_ir_has_exact_op_p(fl_peep, [28, 0, 0]) if al_truthy(bi_bj_ok) else None) if al_truthy(bi_and_ok) else None) if al_truthy(xa_be_x64_ir_has_op_p(bj_ir, 140)) else None) if (not al_truthy(xa_air_err_p(bj_res))) else None)
    all_ok = ((((((((((((((((((((adv_ok if al_truthy(r5_ok) else None) if al_truthy(r4e_ok) else None) if al_truthy(r3_ok) else None) if al_truthy(sx_ok) else None) if al_truthy(lim_ok) else None) if al_truthy(sh_ok) else None) if al_truthy(m4b_ok) else None) if al_truthy(priv_ok) else None) if al_truthy(self_counted_ok) else None) if al_truthy(h2_ok) else None) if al_truthy(neg_ok) else None) if al_truthy(par_lbl_ok) else None) if al_truthy(cs_ok) else None) if al_truthy(vb_ok) else None) if al_truthy(peep_ok) else None) if al_truthy(m3_checks) else None) if al_truthy(fast_ok) else None) if al_truthy(full_ok) else None) if al_truthy(parsed_ok) else None) if al_truthy(abi_ok) else None)
    if al_truthy(all_ok):
        return xa_air_ok([sym("abi"), abi_ok, sym("full"), full_ok, sym("fast"), fast_ok, sym("m3"), m3_checks, sym("peephole"), peep_ok, sym("val-bits"), vb_ok, sym("clo-self"), cs_ok, sym("par-lbl"), par_lbl_ok, sym("neg-caught"), neg_ok, sym("h2-big-shift"), h2_ok, sym("priv"), priv_ok, sym("m4b"), m4b_ok, sym("shift-clobber"), sh_ok, sym("limits"), lim_ok, sym("sib-loadx-storex"), sx_ok, sym("r3"), r3_ok, sym("r4e"), r4e_ok, sym("r5"), r5_ok, sym("n-funcs"), (xa_list_len(nth(0, tail(res_full))) if al_truthy(full_ok) else 0)])
    else:
        return xa_air_err([sym("abi"), abi_ok, sym("parsed"), (True if al_truthy(parsed_ok) else tail(pr)), sym("full"), (tail(res_full) if al_truthy(xa_air_err_p(res_full)) else full_ok), sym("fast"), (tail(res_fast) if al_truthy(xa_air_err_p(res_fast)) else fast_ok), sym("m3"), m3_checks, sym("peephole"), peep_ok, sym("val-bits"), (tail(vb_res) if al_truthy(xa_air_err_p(vb_res)) else vb_ok), sym("clo-self"), (tail(cs_res_full) if al_truthy(xa_air_err_p(cs_res_full)) else cs_ok), sym("par-lbl"), par_lbl_ok, sym("neg-caught"), neg_ok, sym("h2-big-shift"), (tail(h2_res) if al_truthy(xa_air_err_p(h2_res)) else h2_ok), sym("priv"), (tail(priv_res_full) if al_truthy(xa_air_err_p(priv_res_full)) else priv_ok), sym("m4b"), (tail(m4b_res) if al_truthy(xa_air_err_p(m4b_res)) else (True if al_truthy(m4b_ok) else [sym("sys"), m4b_sys_ok, sym("al18"), xa_be_x64_ir_has_op_p(m4b_al_ir, 18), sym("al14"), xa_be_x64_ir_has_op_p(m4b_al_ir, 14), sym("alchk"), xa_be_x64_check_ir_opts(m4b_al_ir, None, 0, True), sym("fl18"), xa_be_x64_ir_has_op_p(m4b_fl_ir, 18), sym("flchk"), xa_be_x64_check_ir_opts(m4b_fl_ir, None, 0, True), sym("sy53"), xa_be_x64_ir_has_op_p(m4b_sy_ir, 53), sym("sychk"), xa_be_x64_check_ir_opts(m4b_sy_ir, None, 0, True)])), sym("shift-clobber"), sh_ok, sym("limits"), lim_ok, sym("sib-loadx-storex"), [sym("l64"), xa_be_x64_ir_has_exact_op_p(sx_l64, [44, 2, 0, 1]), sym("l64len"), xa_list_len(sx_l64), sym("l32"), xa_be_x64_ir_has_exact_op_p(sx_l32, [120, 2, 0, 1]), sym("l32sh"), xa_be_x64_ir_count_op(sx_l32, 34, 0), sym("l32sa"), xa_be_x64_ir_count_op(sx_l32, 36, 0), sym("l8"), xa_be_x64_ir_has_exact_op_p(sx_l8, [40, 2, 0, 1]), sym("s64"), xa_be_x64_ir_has_exact_op_p(sx_s64, [45, 0, 1, 2]), sym("s32"), xa_be_x64_ir_has_exact_op_p(sx_s32, [43, 0, 1, 2]), sym("s8"), xa_be_x64_ir_has_exact_op_p(sx_s8, [41, 0, 1, 2]), sym("rbp"), xa_be_x64_ir_has_exact_op_p(sx_rbp, [44, 2, 5, 1]), sym("r13"), xa_be_x64_ir_has_exact_op_p(sx_r13, [44, 2, 13, 1]), sym("rsp"), [(not al_truthy(xa_be_x64_ir_has_op_p(sx_rsp, 44))), xa_be_x64_ir_has_op_p(sx_rsp, 34)], sym("r12"), [(not al_truthy(xa_be_x64_ir_has_op_p(sx_r12, 44))), xa_be_x64_ir_has_op_p(sx_r12, 34)], sym("d16"), xa_be_x64_ir_has_exact_op_p(sx_d16, [44, 2, 0, 1, 16]), sym("sd16"), xa_be_x64_ir_has_exact_op_p(sx_sd16, [45, 0, 1, 2, 16]), sym("chk1"), xa_be_x64_check_ir_opts(cons([0, "xfn_sx"], xa_append_fast(sx_rbp, [[21]])), None, 0, True), sym("chk2"), xa_be_x64_check_ir_opts(cons([0, "xfn_sx"], xa_append_fast(sx_r13, [[21]])), None, 0, True)], sym("r3"), (tail(r3_res) if al_truthy(xa_air_err_p(r3_res)) else (True if al_truthy(r3_ok) else [sym("nogc"), r3_nogc_ok, sym("chk"), xa_be_x64_check_all_fns_ir(r3_irs, xa_air_mod_funcs(r3_mod)), sym("clz"), [xa_be_x64_ir_has_op_p(r3_clz_ir, 139), (not al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 18)))], sym("mem"), [xa_be_x64_ir_has_exact_op_p(r3_mem_ir, [4, 0, 72340172838076673]), xa_be_x64_ir_has_op_p(r3_mem_ir, 37), xa_be_x64_ir_has_exact_op_p(r3_mem_ir, [3, 7, 0, 0]), xa_be_x64_ir_has_op_p(r3_mem_ir, 39), xa_be_x64_ir_has_op_p(r3_mem_ir, 55), xa_be_x64_ir_has_op_p(r3_mem_ir, 54)], sym("sel"), [xa_be_x64_ir_has_op_p(r3_sel_ir, 76), xa_be_x64_ir_count_op(r3_sel_ir, 5, 0), (not al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 7))), (not al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 18))), xa_be_x64_ir_has_exact_op_p(sel_c_alias, [28, 0, 0]), xa_be_x64_ir_has_exact_op_p(sel_c_alias, [76, "ne", 0, 1]), xa_be_x64_ir_has_exact_op_p(sel_t_alias, [76, "e", 1, 11]), xa_be_x64_ir_has_exact_op_p(sel_f_alias, [76, "ne", 2, 11]), xa_be_x64_ir_has_op_p(sel_str_c, 5)], sym("frameless"), [(not al_truthy(xa_be_x64_ir_has_op_p(r3_load_ir, 18))), xa_be_x64_ir_has_op_p(r3_bsw_ir, 18)]])), sym("r4e"), (tail(r4e_res) if al_truthy(xa_air_err_p(r4e_res)) else r4e_ok), sym("r5"), (tail(r5_res) if al_truthy(xa_air_err_p(r5_res)) else r5_ok)])

