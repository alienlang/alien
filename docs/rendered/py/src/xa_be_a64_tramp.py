# [Alien pure view (python) | 68 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Selftest helper: check whether an AArch64 IR list contains an instruction matching an exact tuple.
def xa_be_a64_ir_has_exact_op_p(ir, pat):
    if (ir is None):
        return None
    elif al_equal(head(ir), pat):
        return True
    else:
        return xa_be_a64_ir_has_exact_op_p(tail(ir), pat)

# Selftest helper: count occurrences of a given mnemonic in an AArch64 IR list.
def xa_be_a64_ir_count_op_loop(ir, op, acc):
    if (ir is None):
        return acc
    elif (pairp(head(ir)) and al_eq(head(head(ir)), op)):
        return xa_be_a64_ir_count_op_loop(tail(ir), op, al_wrap((acc + 1)))
    else:
        return xa_be_a64_ir_count_op_loop(tail(ir), op, acc)

# Concatenate a module's per-function IR lists.
def xa_be_a64_neon_cat_irs(irs, acc):
    if (irs is None):
        return acc
    else:
        return xa_be_a64_neon_cat_irs(tail(irs), xa_append_fast(acc, head(irs)))

# Emit an AArch64 C-ABI export trampoline with explicit lib-p, resolved AIR label, LSE toggle, and outlining toggle.
def xa_be_a64_emit_export_c_tramp_lbl_opts_lse_out(export_decl, lib_pfx, tgt_desc, alien_fn_lbl, lib_p, lse_p, out_p):
    c_sym = xa_ffi_exp_c_sym(export_decl)
    alien_fn = (alien_fn_lbl if stringp(alien_fn_lbl) else str(xa_ffi_exp_alien_fn(export_decl)))
    params = xa_ffi_exp_params(export_decl)
    ret_ty = xa_ffi_exp_ret(export_decl)
    on_err = xa_ffi_exp_on_error(export_decl)
    return xa_be_a64_emit_c_tramp_core_lse_err_opt(
        c_sym,
        alien_fn,
        params,
        ret_ty,
        lib_p,
        tgt_desc,
        lse_p,
        on_err,
        out_p
    )

# Emit an AArch64 C-ABI export trampoline with explicit lib-p, resolved AIR function label, and LSE toggle.
def xa_be_a64_emit_export_c_tramp_lbl_opts_lse(export_decl, lib_pfx, tgt_desc, alien_fn_lbl, lib_p, lse_p):
    return xa_be_a64_emit_export_c_tramp_lbl_opts_lse_out(export_decl, lib_pfx, tgt_desc, alien_fn_lbl, lib_p, lse_p, None)

# Emit an AArch64 C-ABI export trampoline with explicit lib-p mode and resolved AIR function label.
def xa_be_a64_emit_export_c_tramp_lbl_opts(export_decl, lib_pfx, tgt_desc, alien_fn_lbl, lib_p):
    lse_p = (
        al_bool((not (tgt_desc is None))) and
        (al_equal(xa_tgt_os(tgt_desc), "darwin") or al_equal(xa_tgt_os(tgt_desc), "ios-sim"))
    )
    return xa_be_a64_emit_export_c_tramp_lbl_opts_lse(export_decl, lib_pfx, tgt_desc, alien_fn_lbl, lib_p, lse_p)

# Emit an AArch64 C-ABI export trampoline targeting resolved AIR label alien-fn-lbl (defaults to --lib mode).
def xa_be_a64_emit_export_c_tramp_lbl(export_decl, lib_pfx, tgt_desc, alien_fn_lbl):
    return xa_be_a64_emit_export_c_tramp_lbl_opts(export_decl, lib_pfx, tgt_desc, alien_fn_lbl, True)

# Tail-recursively emit AArch64 internal-linkage C-ABI trampolines for static ffi-callback descriptors.
def xa_be_a64_emit_callback_tramps_loop(cbs, lib_p, tgt_desc, fn_lbl_map, lse_p, acc):
    if (cbs is None):
        return reverse(acc)
    else:
        cb = head(cbs)
        cb_lbl = nth(0, cb)
        afn = nth(1, cb)
        params = nth(2, cb)
        ret_ty = nth(3, cb)
        k = string_downcase(str(afn))
        hit = (None if (fn_lbl_map is None) else xa_sb_get(k, fn_lbl_map))
        flbl = (xa_be_a64_fn_lbl(k, fn_lbl_map) if (hit is None) else head(tail(hit)))
        tir = xa_be_a64_emit_c_tramp_core_lse(cb_lbl, flbl, params, ret_ty, lib_p, tgt_desc, lse_p)
        return xa_be_a64_emit_callback_tramps_loop(tail(cbs), lib_p, tgt_desc, fn_lbl_map, lse_p, xa_rev_prepend(tir, acc))

# Emit AArch64 static internal-linkage C-ABI callback trampolines with explicit LSE toggle.
def xa_be_a64_emit_callback_tramps_lse(cbs, lib_p, tgt_desc, fn_lbl_map, lse_p):
    return xa_be_a64_emit_callback_tramps_loop(cbs, lib_p, tgt_desc, fn_lbl_map, lse_p, None)

# Emit an AArch64 C-ABI export trampoline using the export-decl's alien-fn name directly.
def xa_be_a64_emit_export_c_tramp(export_decl, lib_pfx, tgt_desc):
    return xa_be_a64_emit_export_c_tramp_lbl(export_decl, lib_pfx, tgt_desc, str(xa_ffi_exp_alien_fn(export_decl)))

# Emit the 5 core C-ABI library lifecycle wrapper symbols (plus 13 R2 ext-bytes wrappers when `eb-p`) plus rt_lib_run_init_on_tc.
def xa_be_a64_emit_lib_lifecycle_wrappers_opt(lib_pfx, eb_p):
    pfx = (lib_pfx if stringp(lib_pfx) else "")
    saved_regs = xa_append_fast([cons(29, 32), cons(30, 40)], xa_be_a64_tramp_reg_pairs(19, 28, 48, None))
    frame_sz = 128
    a0 = [[sym("lbl"), "rt_lib_run_init_on_tc"]]
    a1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_23:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda __th_24:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda __th_25:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda __th_26:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda __th_27:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda __th_28:
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        lambda __th_29:
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                lambda __th_30:
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        lambda __th_31:
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                lambda __th_32:
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        lambda __th_33:
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                lambda __th_34:
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        lambda __th_35:
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                lambda __th_36:
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        lambda __th_37:
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                lambda __th_38:
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        lambda __th_39:
                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                lambda __th_40:
                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                        lambda __th_41:
                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                lambda __th_42:
                                                                                                                                                                                                                                                                                                                                                    cons([sym("ret")], __th_42)
                                                                                                                                                                                                                                                                                                                                            )(xa_be_a64_emit_add_off_onto(31, 31, frame_sz, 17, __th_41))
                                                                                                                                                                                                                                                                                                                                    )(xa_be_a64_tramp_load_regs(sym("x"), saved_regs, __th_40))
                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lrt_a64_init_done"], __th_39))
                                                                                                                                                                                                                                                                                                                    )(cons([sym("movn"), 0, 0, 0], __th_38))
                                                                                                                                                                                                                                                                                                            )(xa_be_a64_emit_store_off_onto(sym("x"), 26, 28, 70024, 17, __th_37))
                                                                                                                                                                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 27, 28, 70016, 17, __th_36))
                                                                                                                                                                                                                                                                                            )(cons([sym("bl"), "rt_ffi_cleanup_unwind"], __th_35))
                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 0, 0, 0], __th_34))
                                                                                                                                                                                                                                                                            )(cons([sym("bl"), "rt_ffi_set_last_err_val"], __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("add-i"), 31, 16, 0], __th_32))
                                                                                                                                                                                                                                                            )(xa_be_a64_emit_load_off_onto(sym("x"), 16, 28, 352, 17, __th_31))
                                                                                                                                                                                                                                                    )(xa_be_a64_emit_load_off_onto(sym("x"), 29, 28, 344, 17, __th_30))
                                                                                                                                                                                                                                            )(cons([sym("movz"), 22, 7, 0], __th_29))
                                                                                                                                                                                                                                    )(cons([sym("movz"), 21, 7, 0], __th_28))
                                                                                                                                                                                                                            )(cons([sym("movz"), 20, 7, 0], __th_27))
                                                                                                                                                                                                                    )(cons([sym("movz"), 19, 7, 0], __th_26))
                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lrt_a64_init_catch"], __th_25))
                                                                                                                                                                                                    )(cons([sym("b"), ".Lrt_a64_init_done"], __th_24))
                                                                                                                                                                                            )(cons([sym("movz"), 0, 0, 0], __th_23))
                                                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 26, 28, 70024, 17, __th_22))
                                                                                                                                                                            )(xa_be_a64_emit_store_off_onto(sym("x"), 27, 28, 70016, 17, __th_21))
                                                                                                                                                                    )(cons([sym("bl"), "rt_lib_init_globals_on_tc"], __th_20))
                                                                                                                                                            )(xa_be_a64_emit_store_off_onto(sym("x"), 16, 28, 320, 17, __th_19))
                                                                                                                                                    )(cons([sym("movz"), 16, 3, 0], __th_18))
                                                                                                                                            )(xa_be_a64_emit_store_off_onto(sym("x"), 16, 28, 360, 17, __th_17))
                                                                                                                                    )(cons([sym("adr-lbl"), 16, ".Lrt_a64_init_catch"], __th_16))
                                                                                                                            )(xa_be_a64_emit_store_off_onto(sym("x"), 16, 28, 352, 17, __th_15))
                                                                                                                    )(cons([sym("add-i"), 16, 31, 0], __th_14))
                                                                                                            )(xa_be_a64_emit_store_off_onto(sym("x"), 29, 28, 344, 17, __th_13))
                                                                                                    )(cons([sym("stur-x"), 31, 29, -8], __th_12))
                                                                                            )(cons([sym("str-x"), 31, 29, 0], __th_11))
                                                                                    )(xa_be_a64_emit_add_off_onto(29, 31, 16, 17, __th_10))
                                                                            )(cons([sym("movz"), 22, 7, 0], __th_9))
                                                                    )(cons([sym("movz"), 21, 7, 0], __th_8))
                                                            )(cons([sym("movz"), 20, 7, 0], __th_7))
                                                    )(cons([sym("movz"), 19, 7, 0], __th_6))
                                            )(xa_be_a64_emit_load_off_onto(sym("x"), 26, 28, 70024, 17, __th_5))
                                    )(xa_be_a64_emit_load_off_onto(sym("x"), 27, 28, 70016, 17, __th_4))
                            )(cons([sym("mov-rr"), 28, 0], __th_3))
                    )(xa_be_a64_tramp_save_regs(sym("x"), saved_regs, __th_2))
            )(xa_be_a64_emit_add_off_onto(31, 31, al_wrap((0 - frame_sz)), 17, __th_1))
    )(a0)
    return xa_append_fast(
        [
            [sym("lbl"), (pfx + "alien_abi_version")],
            [sym("movz"), 0, 1, 0],
            [sym("ret")],
            [sym("lbl"), (pfx + "alien_lib_init")],
            [sym("b"), "rt_lib_init"],
            [sym("lbl"), (pfx + "alien_lib_thread_detach")],
            [sym("b"), "rt_lib_thread_detach"],
            [sym("lbl"), (pfx + "alien_lib_thread_trim")],
            [sym("b"), "rt_lib_thread_trim"],
            [sym("lbl"), (pfx + "alien_lib_shutdown")],
            [sym("b"), "rt_lib_shutdown"],
            [sym("lbl"), (pfx + "alien_last_error")],
            [sym("b"), "rt_lib_last_error"]
        ],
        xa_append_fast(
            (
                [
                    [sym("lbl"), (pfx + "alien_ext_bytes_registry_init")],
                    [sym("b"), "rt_lib_ext_bytes_registry_init"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_bind_registry")],
                    [sym("b"), "rt_lib_ext_bytes_bind_registry"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_disable_host_reg")],
                    [sym("b"), "rt_lib_ext_bytes_disable_host_reg"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_set_va_cap")],
                    [sym("b"), "rt_lib_ext_bytes_set_va_cap"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_va_reserve")],
                    [sym("b"), "rt_lib_ext_bytes_va_reserve"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_va_release")],
                    [sym("b"), "rt_lib_ext_bytes_va_release"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_va_quarantine_raw")],
                    [sym("b"), "rt_lib_ext_bytes_va_quarantine_raw"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_register")],
                    [sym("b"), "rt_lib_ext_bytes_register"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_pin")],
                    [sym("b"), "rt_lib_ext_bytes_pin"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_unpin")],
                    [sym("b"), "rt_lib_ext_bytes_unpin"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_revoke")],
                    [sym("b"), "rt_lib_ext_bytes_revoke"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_force_revoke_tag")],
                    [sym("b"), "rt_lib_ext_bytes_force_revoke_tag"],
                    [sym("lbl"), (pfx + "alien_ext_bytes_force_revoke_thread")],
                    [sym("b"), "rt_lib_ext_bytes_force_revoke_thread"]
                ]
                if al_truthy(eb_p)
                else None
            ),
            xa_append_fast(reverse(a1), xa_be_a64_emit_run_trim_gc())
        )
    )

# Emit AArch64 internal `rt_lib_run_trim_gc_on_tc(x0=tc) -> 0/-1`: safely runs a major GC on an idle `--lib` TC.
# local
def xa_be_a64_emit_run_trim_gc():
    gprs = xa_append_fast([cons(29, 32), cons(30, 40)], xa_be_a64_tramp_reg_pairs(19, 28, 48, None))
    fprs = xa_be_a64_tramp_reg_pairs(8, 15, 128, None)
    frame_sz = 192
    a = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_23:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda __th_24:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda __th_25:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda __th_26:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda __th_27:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda __th_28:
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        lambda __th_29:
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                lambda __th_30:
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        lambda __th_31:
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                lambda __th_32:
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        lambda __th_33:
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                lambda __th_34:
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        lambda __th_35:
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                lambda __th_36:
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        lambda __th_37:
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                lambda __th_38:
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        lambda __th_39:
                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                lambda __th_40:
                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                        lambda __th_41:
                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                lambda __th_42:
                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                        lambda __th_43:
                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                lambda __th_44:
                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                        lambda __th_45:
                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                lambda __th_46:
                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_47:
                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_48:
                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_49:
                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_50:
                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_51:
                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_52:
                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_53:
                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_54:
                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_55:
                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_56:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_57:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_58:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_59:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda __th_60:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda __th_61:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            cons([sym("ret")], __th_61)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_be_a64_emit_add_off_onto(31, 31, frame_sz, 17, __th_60))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xa_be_a64_tramp_load_regs(sym("x"), gprs, __th_59))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_be_a64_tramp_load_regs(sym("d"), fprs, __th_58))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("lbl"), ".Lrt_a64_tgc_done"], __th_57))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movn"), 0, 0, 0], __th_56))
                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xa_be_a64_emit_store_off_onto(sym("x"), 31, 28, 70040, 17, __th_55))
                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 26, 28, 70024, 17, __th_54))
                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xa_be_a64_emit_store_off_onto(sym("x"), 27, 28, 70016, 17, __th_53))
                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 16, 28, 320, 17, __th_52))
                                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 16, 3, 0], __th_51))
                                                                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 31, 28, 224], __th_50))
                                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 31, 28, 200], __th_49))
                                                                                                                                                                                                                                                                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 31, 28, 63392, 17, __th_48))
                                                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 31, 28, 208], __th_47))
                                                                                                                                                                                                                                                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 16, 28, 504, 17, __th_46))
                                                                                                                                                                                                                                                                                                                                                                            )(xa_be_a64_emit_load_off_onto(sym("x"), 16, 28, 73808, 17, __th_45))
                                                                                                                                                                                                                                                                                                                                                                    )(cons([sym("bl"), "rt_ffi_set_last_err_val"], __th_44))
                                                                                                                                                                                                                                                                                                                                                            )(cons([sym("add-i"), 31, 16, 0], __th_43))
                                                                                                                                                                                                                                                                                                                                                    )(xa_be_a64_emit_load_off_onto(sym("x"), 16, 28, 352, 17, __th_42))
                                                                                                                                                                                                                                                                                                                                            )(xa_be_a64_emit_load_off_onto(sym("x"), 29, 28, 344, 17, __th_41))
                                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 22, 7, 0], __th_40))
                                                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 21, 7, 0], __th_39))
                                                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 20, 7, 0], __th_38))
                                                                                                                                                                                                                                                                                                            )(cons([sym("movz"), 19, 7, 0], __th_37))
                                                                                                                                                                                                                                                                                                    )(cons([sym("lbl"), ".Lrt_a64_tgc_catch"], __th_36))
                                                                                                                                                                                                                                                                                            )(cons([sym("b"), ".Lrt_a64_tgc_done"], __th_35))
                                                                                                                                                                                                                                                                                    )(cons([sym("movz"), 0, 0, 0], __th_34))
                                                                                                                                                                                                                                                                            )(xa_be_a64_emit_store_off_onto(sym("x"), 31, 28, 70040, 17, __th_33))
                                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 31, 28, 208], __th_32))
                                                                                                                                                                                                                                                            )(cons([sym("str-x"), 31, 28, 224], __th_31))
                                                                                                                                                                                                                                                    )(cons([sym("str-x"), 31, 28, 200], __th_30))
                                                                                                                                                                                                                                            )(xa_be_a64_emit_store_off_onto(sym("x"), 26, 28, 70024, 17, __th_29))
                                                                                                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 27, 28, 70016, 17, __th_28))
                                                                                                                                                                                                                            )(cons([sym("bl"), "rt_lib_trim_gc_body"], __th_27))
                                                                                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 16, 28, 70040, 17, __th_26))
                                                                                                                                                                                                            )(cons([sym("movz"), 16, 1, 0], __th_25))
                                                                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 16, 28, 320, 17, __th_24))
                                                                                                                                                                                            )(cons([sym("movz"), 16, 3, 0], __th_23))
                                                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 16, 28, 360, 17, __th_22))
                                                                                                                                                                            )(cons([sym("adr-lbl"), 16, ".Lrt_a64_tgc_catch"], __th_21))
                                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 16, 28, 352, 17, __th_20))
                                                                                                                                                            )(cons([sym("add-i"), 16, 31, 0], __th_19))
                                                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 29, 28, 344, 17, __th_18))
                                                                                                                                            )(xa_be_a64_emit_store_off_onto(sym("x"), 31, 28, 63392, 17, __th_17))
                                                                                                                                    )(cons([sym("str-x"), 31, 28, 208], __th_16))
                                                                                                                            )(cons([sym("str-x"), 31, 28, 224], __th_15))
                                                                                                                    )(cons([sym("str-x"), 31, 28, 200], __th_14))
                                                                                                            )(cons([sym("stur-x"), 31, 29, -8], __th_13))
                                                                                                    )(cons([sym("str-x"), 31, 29, 0], __th_12))
                                                                                            )(xa_be_a64_emit_add_off_onto(29, 31, 16, 17, __th_11))
                                                                                    )(cons([sym("movz"), 22, 7, 0], __th_10))
                                                                            )(cons([sym("movz"), 21, 7, 0], __th_9))
                                                                    )(cons([sym("movz"), 20, 7, 0], __th_8))
                                                            )(cons([sym("movz"), 19, 7, 0], __th_7))
                                                    )(xa_be_a64_emit_load_off_onto(sym("x"), 26, 28, 70024, 17, __th_6))
                                            )(xa_be_a64_emit_load_off_onto(sym("x"), 27, 28, 70016, 17, __th_5))
                                    )(cons([sym("mov-rr"), 28, 0], __th_4))
                            )(xa_be_a64_tramp_save_regs(sym("d"), fprs, __th_3))
                    )(xa_be_a64_tramp_save_regs(sym("x"), gprs, __th_2))
            )(xa_be_a64_emit_add_off_onto(31, 31, al_wrap((0 - frame_sz)), 17, __th_1))
    )([[sym("lbl"), "rt_lib_run_trim_gc_on_tc"]])
    return reverse(a)

# Compatibility wrapper emitting all 18 AArch64 `--lib` lifecycle wrappers (5 core + 13 ext-bytes).
def xa_be_a64_emit_lib_lifecycle_wrappers(lib_pfx):
    return xa_be_a64_emit_lib_lifecycle_wrappers_opt(lib_pfx, True)

# Emit the C-ABI `rt_thr_pthread_start(desc)` start routine for Linux --lib/.o runtime threads created with
# pthread_create: desc is the {entry, arg, tc, 0} block from rt_pal_spawn_thread. Saves x19..x30 and d8..d15, installs
# x28 = tc (TPIDR_EL0 stays glibc's thread pointer), loads hp/hl, defaults the stack guard, scrubs the root registers,
# runs entry(arg) with x29 = 0, restores, and returns NULL so the thread exits through glibc and stays joinable.
def xa_be_a64_emit_pthread_start_tramp():
    gprs = xa_append_fast([cons(29, 0), cons(30, 8)], xa_be_a64_tramp_reg_pairs(19, 28, 16, None))
    fprs = xa_be_a64_tramp_reg_pairs(8, 15, 96, None)
    a0 = [[sym("lbl"), "rt_thr_pthread_start"]]
    a1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_23:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda __th_24:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda __th_25:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda __th_26:
                                                                                                                                                                                                                    (lambda __th_27: cons([sym("ret")], __th_27))(cons([sym("movz"), 0, 0, 0], __th_26))
                                                                                                                                                                                                            )(xa_be_a64_emit_add_off_onto(31, 31, 176, 17, __th_25))
                                                                                                                                                                                                    )(xa_be_a64_tramp_load_regs(sym("x"), gprs, __th_24))
                                                                                                                                                                                            )(xa_be_a64_tramp_load_regs(sym("d"), fprs, __th_23))
                                                                                                                                                                                    )(cons([sym("blr"), 9], __th_22))
                                                                                                                                                                            )(cons([sym("movz"), 22, 7, 0], __th_21))
                                                                                                                                                                    )(cons([sym("movz"), 21, 7, 0], __th_20))
                                                                                                                                                            )(cons([sym("movz"), 20, 7, 0], __th_19))
                                                                                                                                                    )(cons([sym("movz"), 19, 7, 0], __th_18))
                                                                                                                                            )(cons([sym("movz"), 29, 0, 0], __th_17))
                                                                                                                                    )(cons([sym("ldr-x"), 0, 0, 8], __th_16))
                                                                                                                            )(cons([sym("ldr-x"), 9, 0, 0], __th_15))
                                                                                                                    )(cons([sym("lbl"), ".La_thr_start_sg_ok"], __th_14))
                                                                                                            )(cons([sym("str-x"), 16, 28, 504], __th_13))
                                                                                                    )(cons([sym("sub-i12"), 16, 31, 64], __th_12))
                                                                                            )(cons([sym("bcond"), "ne", ".La_thr_start_sg_ok"], __th_11))
                                                                                    )(cons([sym("cmp-i"), 16, 0], __th_10))
                                                                            )(cons([sym("ldr-x"), 16, 28, 504], __th_9))
                                                                    )(cons([sym("ldr-x"), 26, 28, 24], __th_8))
                                                            )(cons([sym("ldr-x"), 27, 28, 16], __th_7))
                                                    )(cons([sym("str-x"), 28, 28, 0], __th_6))
                                            )(cons([sym("ldr-x"), 28, 0, 16], __th_5))
                                    )(cons([sym("str-x"), 0, 31, 160], __th_4))
                            )(xa_be_a64_tramp_save_regs(sym("d"), fprs, __th_3))
                    )(xa_be_a64_tramp_save_regs(sym("x"), gprs, __th_2))
            )(xa_be_a64_emit_add_off_onto(31, 31, -176, 17, __th_1))
    )(a0)
    return reverse(a1)

# Emit the Darwin standalone C-ABI `_main(argc, argv)` entrypoint using public libSystem APIs (zero `svc`, x18 preserved).
def xa_be_a64_emit_darwin_main_sized(entry_fn_lbl, tgt_desc, nursery_bytes):
    _chk = (
        True
        if ((not (tgt_desc is None)) and al_truthy(xa_tgt_darwin_p(tgt_desc)))
        else raise_err("xa-be-a64-emit-darwin-main requires aarch64-apple-darwin target")
    )
    saved_regs = xa_append_fast([cons(29, 32), cons(30, 40)], xa_be_a64_tramp_reg_pairs(19, 28, 48, None))
    frame_sz = 128
    fail_lbl = ".Ldarwin_main_fail"
    done_lbl = ".Ldarwin_main_done"
    a0 = [[sym("lbl"), "main"]]
    a1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: cons([sym("mov-rr"), 20, 1], __th_4))(cons([sym("mov-rr"), 19, 0], __th_3))
                    )(xa_be_a64_tramp_save_regs(sym("x"), saved_regs, __th_2))
            )(xa_be_a64_emit_add_off_onto(31, 31, al_wrap((0 - frame_sz)), 17, __th_1))
    )(a0)
    a2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            cons([sym("bcond"), "lt", fail_lbl], __th_3)
                    )(cons([sym("cmp-i"), 0, 0], __th_2))
            )(cons([sym("bl"), "rt_pal_futex_table_init"], __th_1))
    )(a1)
    a3 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            cons([sym("str-x"), 28, 28, 0], __th_11)
                                                                                    )(cons([sym("mov-rr"), 28, 0], __th_10))
                                                                            )(cons([sym("bcond"), "eq", fail_lbl], __th_9))
                                                                    )(cons([sym("cmn-i"), 0, 1], __th_8))
                                                            )(cons([sym("bl"), "mmap"], __th_7))
                                                    )(cons([sym("movz"), 5, 0, 0], __th_6))
                                            )(cons([sym("movn"), 4, 0, 0], __th_5))
                                    )(cons([sym("movz"), 3, 4098, 0], __th_4))
                            )(cons([sym("movz"), 2, 3, 0], __th_3))
                    )(xa_be_a64_emit_imm64_onto(1, 131072, __th_2))
            )(cons([sym("movz"), 0, 0, 0], __th_1))
    )(a2)
    a4 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    xa_be_a64_emit_store_off_onto(sym("x"), 22, 28, 504, 17, __th_10)
                                                                            )(xa_be_a64_emit_add_off_onto(22, 22, 65536, 17, __th_9))
                                                                    )(cons([sym("sub-r"), 22, 22, 0], __th_8))
                                                            )(cons([sym("bl"), "pthread_get_stacksize_np"], __th_7))
                                                    )(cons([sym("mov-rr"), 0, 21], __th_6))
                                            )(cons([sym("mov-rr"), 22, 0], __th_5))
                                    )(cons([sym("bl"), "pthread_get_stackaddr_np"], __th_4))
                            )(cons([sym("mov-rr"), 0, 21], __th_3))
                    )(cons([sym("mov-rr"), 21, 0], __th_2))
            )(cons([sym("bl"), "pthread_self"], __th_1))
    )(a3)
    a5 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    cons([sym("bl"), "rt_freeze_const_globals"], __th_16)
                                                                                                                            )(cons([sym("bl"), "xa_init_program"], __th_15))
                                                                                                                    )(cons([sym("bl"), "rt_sigaction_ign_pipe"], __th_14))
                                                                                                            )(cons([sym("stur-x"), 31, 29, -8], __th_13))
                                                                                                    )(cons([sym("str-x"), 31, 29, 0], __th_12))
                                                                                            )(xa_be_a64_emit_add_off_onto(29, 31, 16, 17, __th_11))
                                                                                    )(cons([sym("movz"), 22, 7, 0], __th_10))
                                                                            )(cons([sym("movz"), 21, 7, 0], __th_9))
                                                                    )(cons([sym("movz"), 20, 7, 0], __th_8))
                                                            )(cons([sym("movz"), 19, 7, 0], __th_7))
                                                    )(xa_be_a64_emit_load_off_onto(sym("x"), 26, 28, 70024, 17, __th_6))
                                            )(xa_be_a64_emit_load_off_onto(sym("x"), 27, 28, 70016, 17, __th_5))
                                    )(cons([sym("bl"), "rt_init_main_tc"], __th_4))
                            )(xa_be_a64_emit_imm64_onto(2, nursery_bytes, __th_3))
                    )(cons([sym("mov-rr"), 1, 20], __th_2))
            )(cons([sym("mov-rr"), 0, 19], __th_1))
    )(a4)
    a5b = (
        cons([sym("bl"), entry_fn_lbl], a5)
        if (stringp(entry_fn_lbl) and (al_len(entry_fn_lbl) > 0))
        else cons([sym("movz"), 0, 0, 0], a5)
    )
    a5c = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            cons([sym("b"), done_lbl], __th_5)
                                    )(cons([sym("csel"), 0, 16, 17, "eq"], __th_4))
                            )(cons([sym("movz"), 17, 0, 0], __th_3))
                    )(cons([sym("sbfm"), 16, 0, 3, 63], __th_2))
            )(cons([sym("tst-bm"), 0, 0, 2], __th_1))
    )(a5b)
    a6 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    cons([sym("ret")], __th_6)
                                            )(xa_be_a64_emit_add_off_onto(31, 31, frame_sz, 17, __th_5))
                                    )(xa_be_a64_tramp_load_regs(sym("x"), saved_regs, __th_4))
                            )(cons([sym("lbl"), done_lbl], __th_3))
                    )(cons([sym("movz"), 0, 1, 0], __th_2))
            )(cons([sym("lbl"), fail_lbl], __th_1))
    )(a5c)
    return reverse(a6)

# Preserve the default nursery size for callers that emit a Darwin entrypoint directly.
def xa_be_a64_emit_darwin_main(entry_fn_lbl, tgt_desc):
    return xa_be_a64_emit_darwin_main_sized(entry_fn_lbl, tgt_desc, 4194304)

# Emit C-ABI main(argc, argv) wrapper for aarch64-linux --out-obj standalone (non---lib) executables.
def xa_be_a64_emit_linux_c_main(entry_fn_lbl, nursery_bytes):
    saved_regs = xa_append_fast([cons(29, 32), cons(30, 40)], xa_be_a64_tramp_reg_pairs(19, 28, 48, None))
    frame_sz = 128
    fail_lbl = ".La64_cmain_fail"
    done_lbl = ".La64_cmain_done"
    a0 = [[sym("lbl"), "main"]]
    a1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_23:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda __th_24:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda __th_25:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda __th_26:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda __th_27:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda __th_28:
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        lambda __th_29:
                                                                                                                                                                                                                                            cons([sym("bl"), "rt_freeze_const_globals"], __th_29)
                                                                                                                                                                                                                                    )(cons([sym("bl"), "xa_init_program"], __th_28))
                                                                                                                                                                                                                            )(cons([sym("stur-x"), 31, 29, -8], __th_27))
                                                                                                                                                                                                                    )(cons([sym("str-x"), 31, 29, 0], __th_26))
                                                                                                                                                                                                            )(xa_be_a64_emit_add_off_onto(29, 31, 16, 17, __th_25))
                                                                                                                                                                                                    )(cons([sym("movz"), 22, 7, 0], __th_24))
                                                                                                                                                                                            )(cons([sym("movz"), 21, 7, 0], __th_23))
                                                                                                                                                                                    )(cons([sym("movz"), 20, 7, 0], __th_22))
                                                                                                                                                                            )(cons([sym("movz"), 19, 7, 0], __th_21))
                                                                                                                                                                    )(xa_be_a64_emit_load_off_onto(sym("x"), 26, 28, 70024, 17, __th_20))
                                                                                                                                                            )(xa_be_a64_emit_load_off_onto(sym("x"), 27, 28, 70016, 17, __th_19))
                                                                                                                                                    )(cons([sym("bl"), "rt_init_main_tc"], __th_18))
                                                                                                                                            )(xa_be_a64_emit_imm64_onto(2, nursery_bytes, __th_17))
                                                                                                                                    )(cons([sym("mov-rr"), 1, 20], __th_16))
                                                                                                                            )(cons([sym("mov-rr"), 0, 19], __th_15))
                                                                                                                    )(xa_be_a64_emit_store_off_onto(sym("x"), 0, 28, 504, 17, __th_14))
                                                                                                            )(cons([sym("bl"), "rt_pal_stack_limit_raw"], __th_13))
                                                                                                    )(cons([sym("str-x"), 28, 28, 0], __th_12))
                                                                                            )(cons([sym("mov-rr"), 28, 0], __th_11))
                                                                                    )(cons([sym("bcond"), "le", fail_lbl], __th_10))
                                                                            )(cons([sym("cmp-i"), 0, 0], __th_9))
                                                                    )(cons([sym("bl"), "rt_pal_mmap_anon_raw"], __th_8))
                                                            )(xa_be_a64_emit_imm64_onto(0, 131072, __th_7))
                                                    )(cons([sym("bl"), "a64_detect_cpu_features"], __th_6))
                                            )(cons([sym("mov-rr"), 0, 2], __th_5))
                                    )(cons([sym("mov-rr"), 20, 1], __th_4))
                            )(cons([sym("mov-rr"), 19, 0], __th_3))
                    )(xa_be_a64_tramp_save_regs(sym("x"), saved_regs, __th_2))
            )(xa_be_a64_emit_add_off_onto(31, 31, al_wrap((0 - frame_sz)), 17, __th_1))
    )(a0)
    a2 = (
        cons([sym("bl"), entry_fn_lbl], a1)
        if (stringp(entry_fn_lbl) and (al_len(entry_fn_lbl) > 0))
        else cons([sym("movz"), 0, 0, 0], a1)
    )
    a3 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            cons([sym("ret")], __th_11)
                                                                                    )(xa_be_a64_emit_add_off_onto(31, 31, frame_sz, 17, __th_10))
                                                                            )(xa_be_a64_tramp_load_regs(sym("x"), saved_regs, __th_9))
                                                                    )(cons([sym("lbl"), done_lbl], __th_8))
                                                            )(cons([sym("movz"), 0, 1, 0], __th_7))
                                                    )(cons([sym("lbl"), fail_lbl], __th_6))
                                            )(cons([sym("b"), done_lbl], __th_5))
                                    )(cons([sym("csel"), 0, 16, 17, "eq"], __th_4))
                            )(cons([sym("movz"), 17, 0, 0], __th_3))
                    )(cons([sym("sbfm"), 16, 0, 3, 63], __th_2))
            )(cons([sym("tst-bm"), 0, 0, 2], __th_1))
    )(a2)
    return reverse(a3)

# Compile AIR-L functions on 8 `pmap-vec` workers when `nfuncs >= 32` (quote labels pre-registered), else sequentially.
def xa_be_a64_compile_mod_par(funcs, fn_lbl_map, data_map, cmod0, fast_ra_p, check_p):
    nfuncs = xa_list_len(funcs)
    cmod = (cmod0 if (nfuncs < 32) else xa_cmod_prereg_quote_dm(data_map, cmod0))
    if (nfuncs < 32):
        return xa_be_a64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, None)
    else:
        nworkers = 8
        q = al_div(nfuncs, nworkers)
        r = (nfuncs % nworkers)
        id0 = xa_cmod_xcmid(cmod)
        id_step = 10000000
        tasks = xa_be_a64_par_split_tasks(
            funcs,
            0,
            nworkers,
            q,
            r,
            id0,
            id_step,
            cmod,
            fn_lbl_map,
            data_map,
            fast_ra_p,
            check_p,
            None
        )
        res_vec = pmap_vec(xa_be_a64_par_compile_chunk, tasks)
        new_id = (id0 + ((nworkers + 1) * id_step))
        return xa_be_a64_par_merge_res(
            res_vec,
            0,
            nworkers,
            cmod,
            new_id,
            None,
            xa_cmod_xcmsyms(cmod),
            xa_cmod_xcmsymord(cmod),
            xa_cmod_xcmstrs(cmod),
            xa_cmod_xcmstrord(cmod),
            xa_cmod_xcmbigs(cmod),
            xa_cmod_xcmbigord(cmod),
            xa_cmod_xcmquos(cmod),
            xa_cmod_xcmdata(cmod)
        )

# Compile and immediately stream-assemble functions into one packed `i64-vec` code chunk using optional module `sv-m`.
def xa_be_a64_compile_fns_packed_loop_sv(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sst, sv_m):
    return xa_be_a64_compile_fns_packed_loop_nhr(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sst, sv_m, None)

# `xa-be-a64-compile-fns-packed-loop-sv` threading no-heap-regs facts `nhr` (see `xa-be-a64-nhr-resolve`).
def xa_be_a64_compile_fns_packed_loop_nhr(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sst, sv_m, nhr):
    if (funcs is None):
        return xa_air_ok([xa_be_a64_stream_finish_chunk(sst), cmod])
    else:
        res = xa_be_a64_compile_fn_with_tgt_sv_nhr(
            head(funcs),
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            check_p,
            target,
            sv_m,
            nhr
        )
        if al_truthy(xa_air_err_p(res)):
            return res
        else:
            payload = tail(res)
            cmod1 = nth(1, payload)
            fn_ir = xa_be_a64_qs_guard_fn_ir(nth(0, payload), cmod1, cmod)
            sst1 = xa_be_a64_stream_add_fn_ir(fn_ir, 0, sst)
            return xa_be_a64_compile_fns_packed_loop_nhr(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, target, sst1, sv_m, nhr)

# Stream a list of AArch64 function IRs into packed stream `sst`.
# local
def xa_be_a64_stream_irs_loop(irs, sst):
    if (irs is None):
        return sst
    else:
        return xa_be_a64_stream_irs_loop(tail(irs), xa_be_a64_stream_add_fn_ir(head(irs), 0, sst))

# Compile `funcs` to IRs under `-Os` (collecting ISR labels), outline repeated epilogues, and stream into `sst`.
# local
def xa_be_a64_compile_fns_os_ir_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, nhr, irs_acc, isr_m):
    if (funcs is None):
        return xa_air_ok([reverse(irs_acc), cmod, isr_m])
    else:
        fn = head(funcs)
        res = xa_be_a64_compile_fn_with_tgt_sv_nhr(
            fn,
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            check_p,
            target,
            sv_m,
            nhr
        )
        if al_truthy(xa_air_err_p(res)):
            return res
        else:
            pl = tail(res)
            cmod1 = nth(1, pl)
            fn_ir = xa_be_a64_qs_guard_fn_ir(nth(0, pl), cmod1, cmod)
            isr1 = (
                map_put(isr_m, xa_be_a64_fn_lbl(xa_air_fn_name(fn), fn_lbl_map), True)
                if al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "isr"))
                else isr_m
            )
            return xa_be_a64_compile_fns_os_ir_loop(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, target, sv_m, nhr, cons(fn_ir, irs_acc), isr1)

# Worker entry point compiling and stream-assembling a chunk of functions into a packed code chunk.
def xa_be_a64_par_compile_packed_chunk(task):
    base_id = nth(0, task)
    chunk_funcs = nth(1, task)
    cmod = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    fast_ra_p = nth(5, task)
    check_p = nth(6, task)
    sv_m = (nth(7, task) if (xa_list_len(task) > 7) else None)
    nhr = (nth(8, task) if (xa_list_len(task) > 8) else None)
    m0 = xa_be_a64_cmod_chunk_init(cmod, base_id)
    if (al_truthy(xa_cmod_opt_size_p(m0)) and
        (xa_cmod_xcmdbg(m0) is None) and
        pairp(chunk_funcs) and
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(head(chunk_funcs)), "opt-size"))):
        r = xa_be_a64_compile_fns_os_ir_loop(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, check_p, xa_air_ra_target_a64(), sv_m, nhr, None, {})
        if al_truthy(xa_air_err_p(r)):
            return r
        else:
            pl = tail(r)
            pfx = ("__xa_a64_epi_w" + (str(base_id) + "_"))
            ep = xa_be_a64_outline_epilogues_pair(nth(0, pl), None, nth(2, pl), pfx)
            sst1 = xa_be_a64_stream_irs_loop(nth(0, ep), xa_be_a64_stream_new(0, None))
            sst2 = (sst1 if (nth(2, ep) is None) else xa_be_a64_stream_add_fn_ir(nth(2, ep), 0, sst1))
            return xa_air_ok([xa_be_a64_stream_finish_chunk(sst2), nth(1, pl)])
    else:
        return xa_be_a64_compile_fns_packed_loop_nhr(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, check_p, xa_air_ra_target_a64(), xa_be_a64_stream_new(0, None), sv_m, nhr)

# Merge parallel-assembled packed code chunks and intern tables in deterministic worker order.
def xa_be_a64_par_merge_packed_res(res_vec, idx, nchunks, cmod, new_id, chunks_rev, syms, symord, strs, strord, bigs, bigord, quos, data):
    if (idx >= nchunks):
        return xa_air_ok(
            [
                reverse(chunks_rev),
                xa_be_a64_cmod_merge_final(cmod, new_id, syms, symord, strs, strord, bigs, bigord, quos, data)
            ]
        )
    else:
        cr = al_at(res_vec, idx)
        if al_truthy(xa_air_err_p(cr)):
            return cr
        else:
            pl = tail(cr)
            ch = nth(0, pl)
            cm = nth(1, pl)
            csymord = xa_cmod_xcmsymord(cm)
            cstrord = xa_cmod_xcmstrord(cm)
            cbigord = xa_cmod_xcmbigord(cm)
            cquos = xa_cmod_xcmquos(cm)
            cdata = xa_cmod_xcmdata(cm)
            return xa_be_a64_par_merge_packed_res(res_vec, al_wrap((idx + 1)), nchunks, xa_dws_merge_dbg_cm(cmod, cm), new_id, cons(ch, chunks_rev), xa_be_a64_par_merge_intern(csymord, syms), xa_append_fast(csymord, symord), xa_be_a64_par_merge_intern(cstrord, strs), xa_append_fast(cstrord, strord), xa_be_a64_par_merge_intern(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(cquos, quos), xa_append_fast(cdata, data))

# Compile and stream-assemble a module into packed code chunks using 8 parallel workers for `nfuncs >= 32`.
def xa_be_a64_compile_mod_packed_par(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p):
    return xa_be_a64_compile_mod_packed_par_nhr(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, None)

# `xa-be-a64-compile-mod-packed-par` with no-heap-regs facts `nhr` (nil for runtime modules, a module map for user code).
def xa_be_a64_compile_mod_packed_par_nhr(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, nhr):
    nfuncs = xa_list_len(funcs)
    sv_m = xa_be_a64_compute_sv_lbls(funcs, fn_lbl_map)
    if ((nfuncs < 32) or (not (xa_cmod_sandbox_p(cmod) is None))):
        r = (
            (
                lambda r0:
                    (
                        r0
                        if al_truthy(xa_air_err_p(r0))
                        else (
                            lambda pl:
                                (
                                    lambda pfx:
                                        (
                                            lambda ep:
                                                (
                                                    lambda sst1:
                                                        (
                                                            lambda sst2:
                                                                xa_air_ok([xa_be_a64_stream_finish_chunk(sst2), nth(1, pl)])
                                                        )((sst1 if (nth(2, ep) is None) else xa_be_a64_stream_add_fn_ir(nth(2, ep), 0, sst1)))
                                                )(xa_be_a64_stream_irs_loop(nth(0, ep), xa_be_a64_stream_new(0, None)))
                                        )(xa_be_a64_outline_epilogues_pair(nth(0, pl), None, nth(2, pl), pfx))
                                )(("__xa_a64_epi_" + (xa_be_a64_fn_lbl(xa_air_fn_name(head(funcs)), fn_lbl_map) + "_")))
                        )(tail(r0))
                    )
            )(xa_be_a64_compile_fns_os_ir_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_a64(), sv_m, nhr, None, {}))
            if (al_truthy(xa_cmod_opt_size_p(cmod)) and
                (xa_cmod_xcmdbg(cmod) is None) and
                pairp(funcs) and
                al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(head(funcs)), "opt-size")))
            else xa_be_a64_compile_fns_packed_loop_nhr(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_a64(), xa_be_a64_stream_new(0, None), sv_m, nhr)
        )
        if al_truthy(xa_air_err_p(r)):
            return r
        else:
            return xa_air_ok([[nth(0, tail(r))], nth(1, tail(r))])
    else:
        nworkers = 8
        q = al_div(nfuncs, nworkers)
        r = (nfuncs % nworkers)
        id0 = xa_cmod_xcmid(cmod)
        id_step = 10000000
        tasks = xa_be_a64_par_tasks_add_nhr(
            xa_be_a64_par_split_tasks_sv(
                funcs,
                0,
                nworkers,
                q,
                r,
                id0,
                id_step,
                cmod,
                fn_lbl_map,
                data_map,
                fast_ra_p,
                check_p,
                sv_m,
                None
            ),
            0,
            nworkers,
            nhr
        )
        res_vec = pmap_vec(xa_be_a64_par_compile_packed_chunk, tasks)
        new_id = (id0 + ((nworkers + 1) * id_step))
        return xa_be_a64_par_merge_packed_res(res_vec, 0, nworkers, cmod, new_id, None, xa_cmod_xcmsyms(cmod), xa_cmod_xcmsymord(cmod), xa_cmod_xcmstrs(cmod), xa_cmod_xcmstrord(cmod), xa_cmod_xcmbigs(cmod), xa_cmod_xcmbigord(cmod), xa_cmod_xcmquos(cmod), xa_cmod_xcmdata(cmod))

# Analyze only the raw forms that can affect the single-value return summary. The lowered worker audit
# below makes this prediction safe even if a future Alien-S construct is not recognized here.
# local
def xa_be_a64_rt_sv_body(xs, next, deps, fn_lbl_map):
    if (xs is None):
        if (next is None):
            return cons(True, deps)
        else:
            return xa_be_a64_rt_sv_body(head(next), tail(next), deps, fn_lbl_map)
    elif (not pairp(head(xs))):
        return xa_be_a64_rt_sv_body(tail(xs), next, deps, fn_lbl_map)
    else:
        f = head(xs)
        op = head(f)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("ret")):
            if pairp(tail(tail(f))):
                return None
            else:
                return xa_be_a64_rt_sv_body(tail(xs), next, deps, fn_lbl_map)
        elif al_equal(__xar_case_k, sym("tailcall-clo")):
            return None
        elif al_equal(__xar_case_k, sym("tailcall")):
            nm = xa_air_rt_lbl_str(head(tail(f)))
            if al_truthy(xa_air_rt_nogc_ext_p(nm)):
                if al_truthy(xa_be_a64_peep_rt_sv_p(nm)):
                    return xa_be_a64_rt_sv_body(tail(xs), next, deps, fn_lbl_map)
                else:
                    return None
            else:
                return xa_be_a64_rt_sv_body(tail(xs), next, cons(xa_be_a64_fn_lbl(nm, fn_lbl_map), deps), fn_lbl_map)
        elif al_equal(__xar_case_k, sym("impl")):
            return xa_be_a64_rt_sv_body(xa_air_rt_pick_impl(tail(f), "aarch64"), cons(tail(xs), next), deps, fn_lbl_map)
        else:
            return xa_be_a64_rt_sv_body(f, cons(tail(xs), next), deps, fn_lbl_map)

# Seed the shared return map and tail dependencies with the original (not lowered) runtime form order.
# local
def xa_be_a64_rt_sv_init(rforms, fn_lbl_map, sv_m, deps):
    if (rforms is None):
        return xa_be_x64_sv_fixpoint(deps, sv_m)
    else:
        hdr = xa_air_rt_parse_routine_hdr(head(rforms))
        nm = xa_be_a64_fn_lbl(head(hdr), fn_lbl_map)
        r = xa_be_a64_rt_sv_body(nth(4, hdr), None, None, fn_lbl_map)
        if (r is None):
            return xa_be_a64_rt_sv_init(tail(rforms), fn_lbl_map, sv_m, deps)
        else:
            return xa_be_a64_rt_sv_init(tail(rforms), fn_lbl_map, map_put(sv_m, nm, True), (deps if (tail(r) is None) else cons(cons(nm, tail(r)), deps)))

# Confirm global predictions against each lowered AIR-L function and the same tail dependency relation.
# local
def xa_be_a64_rt_sv_matches_p(fns, fn_lbl_map, sv_m):
    if (fns is None):
        return True
    else:
        fn = head(fns)
        blks = xa_air_fn_blocks(fn)
        nm = xa_be_a64_fn_lbl(xa_air_fn_name(fn), fn_lbl_map)
        r = xa_be_a64_sv_scan_blks(blks, 0, xa_air_v_nblks(blks), fn_lbl_map, None)
        ok = (xa_air_pwf_ro_cs_in_p(tail(r), sv_m) if al_truthy(head(r)) else None)
        return (
            xa_be_a64_rt_sv_matches_p(tail(fns), fn_lbl_map, sv_m)
            if al_equal(al_bool((not (ok is None))), al_bool((nm in sv_m)))
            else None
        )

# Build round-robin balanced AArch64 runtime worker tasks from bucket map `bmap`.
# local
def xa_be_a64_rr_rt_tasks(bmap, k, nworkers, id0, id_step, cmod, fn_lbl_map, data_map, fast_p, shared, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_be_a64_rr_rt_tasks(bmap, al_wrap((k + 1)), nworkers, id0, id_step, cmod, fn_lbl_map, data_map, fast_p, shared, cons(
            [
                (id0 + ((k + 1) * id_step)),
                reverse(xa_sb_get_val(k, bmap)),
                cmod,
                fn_lbl_map,
                data_map,
                fast_p,
                None,
                shared
            ],
            acc
        ))

# Lower and assemble one trusted runtime slice on the same worker, keeping AIR-L off the handoff path.
# local
def xa_be_a64_full_rt_chunk(task):
    rt_lbls = nth(3, task)
    shared = nth(7, task)
    fns = xa_air_rt_lower_routines(nth(1, task), "aarch64", head(shared))
    sv_m = tail(shared)
    cm = xa_be_a64_cmod_chunk_init(nth(2, task), head(task))
    if al_truthy(xa_be_a64_rt_sv_matches_p(fns, rt_lbls, sv_m)):
        return xa_be_a64_compile_fns_packed_loop_sv(fns, rt_lbls, nth(4, task), cm, nth(5, task), None, xa_air_ra_target_a64(), xa_be_a64_stream_new(0, None), sv_m)
    else:
        return None

# A prediction mismatch discards every packed worker result before linking.
# local
def xa_be_a64_full_rt_lowered_p(chunks, i, n):
    return (
        True
        if (i >= n)
        else (
            xa_be_a64_full_rt_lowered_p(chunks, al_wrap((i + 1)), n)
            if (not (al_at(chunks, i) is None))
            else None
        )
    )

# Partition runtime forms round-robin across workers, exchanging packed code instead of lowered AIR-L.
def xa_be_a64_compile_full_rt_packed(rforms, sigs, fn_lbl_map, data_map, cmod):
    n = xa_list_len(rforms)
    nworkers = (8 if (n >= 120) else 4)
    id0 = xa_cmod_xcmid(cmod)
    id_step = 10000000
    sv_m = xa_be_a64_rt_sv_init(rforms, fn_lbl_map, {}, None)
    if ((n < 48) or (not (xa_cmod_sandbox_p(cmod) is None))):
        return xa_be_a64_compile_mod_packed_par(xa_air_rt_lower_routines(rforms, "aarch64", sigs), fn_lbl_map, data_map, cmod, None, None)
    else:
        bmap = xa_air_rr_deal_loop(rforms, 0, nworkers, {})
        tasks = xa_be_a64_rr_rt_tasks(bmap, 0, nworkers, id0, id_step, cmod, fn_lbl_map, data_map, None, cons(sigs, sv_m), None)
        res_vec = pmap_vec(xa_be_a64_full_rt_chunk, tasks)
        new_id = al_wrap((id0 + al_wrap((al_wrap((nworkers + 1)) * id_step))))
        if al_truthy(xa_be_a64_full_rt_lowered_p(res_vec, 0, nworkers)):
            return xa_be_a64_par_merge_packed_res(res_vec, 0, nworkers, cmod, new_id, None, xa_cmod_xcmsyms(cmod), xa_cmod_xcmsymord(cmod), xa_cmod_xcmstrs(cmod), xa_cmod_xcmstrord(cmod), xa_cmod_xcmbigs(cmod), xa_cmod_xcmbigord(cmod), xa_cmod_xcmquos(cmod), xa_cmod_xcmdata(cmod))
        else:
            return xa_be_a64_compile_mod_packed_par(xa_air_rt_lower_routines(rforms, "aarch64", sigs), fn_lbl_map, data_map, cmod, None, None)

# Return true for known single-value Alien builtins guaranteed to return 1 value with `[x28+224] == 0`.
def xa_be_a64_ast_sv_builtin_p(bn):
    return xa_set_has(
        bn,
        " + - * / mod fx+ fx- fx* fx/ fxmod fxand fxor fxxor fxshl fxshr fx= fx< fx<= fx> fx>= = < <= > >= eq equal null not pairp symbolp stringp numberp f64p vecp mapp car cdr cadr cddr caar cdar cons list vec len length at put get get-or has del cat sub byte char-code char-code-at substring reverse string-append string-downcase bytes-concat bytes-skip-ws bytes-scan-atom bytes-find-byte bytes-find-html-special str-range-to-sym str-range-to-str slice vec-ref vec-len map make-map map-get map-put map-get-or map-has map-del map-keys map-len int str sym format-sexp string-to-symbol symbol-to-string string-to-number number-to-string error string-ref append assoc nth elt member "
    )

# Push tail expression of every `cond` clause onto the AST single-value scan stack.
def xa_be_a64_ast_sv_push_cond(cls, env, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xa_air_proper_list_p(cl))):
            tl = (head(reverse(tail(cl))) if pairp(tail(cl)) else head(cl))
            return xa_be_a64_ast_sv_push_cond(tail(cls), env, cons(cons(tl, env), stk))
        else:
            return xa_be_a64_ast_sv_push_cond(tail(cls), env, stk)

# Push tail expression of every `case` clause onto the AST single-value scan stack.
def xa_be_a64_ast_sv_push_case(cls, env, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)) and pairp(tail(cl))):
            return xa_be_a64_ast_sv_push_case(tail(cls), env, cons(cons(head(reverse(tail(cl))), env), stk))
        else:
            return xa_be_a64_ast_sv_push_case(tail(cls), env, stk)

# Iteratively scan tail AST expressions of one function to verify single-value return; returns `(cons ok-p dep-lbls)`.
def xa_be_a64_ast_sv_expr_loop(stk, fn_sigs, fn_lbl_map, deps):
    if (stk is None):
        return cons(True, deps)
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        env = tail(it)
        if ((not pairp(e)) or (not al_truthy(xa_air_proper_list_p(e)))):
            return xa_be_a64_ast_sv_expr_loop(rem, fn_sigs, fn_lbl_map, deps)
        elif (not symbolp(head(e))):
            return cons(None, None)
        else:
            hn0 = symbol_to_string(head(e))
            is_ali = xa_bi_alias_p(hn0)
            hn = (xa_bi_name(hn0) if al_truthy(is_ali) else hn0)
            args = tail(e)
            if (al_equal(hn, "quote") or
                al_equal(hn, "lambda") or
                al_equal(hn, "__xa_vec_lit") or
                al_equal(hn, "__xa_while") or
                al_equal(hn, "__xa_setq") or
                al_equal(hn, "__xa_raw_f64_struct") or
                al_equal(hn, "__xa_raw_f64_ref") or
                al_equal(hn, "__xa_raw_i64_struct") or
                al_equal(hn, "__xa_raw_i64_ref") or
                al_equal(hn, "__xa_plain_vec_p") or
                al_equal(hn, "__xa_raw_f64_struct_p") or
                al_equal(hn, "__xa_raw_i64_struct_p")):
                return xa_be_a64_ast_sv_expr_loop(rem, fn_sigs, fn_lbl_map, deps)
            elif al_equal(hn, "values"):
                if al_num_eq(xa_list_len(args), 1):
                    return xa_be_a64_ast_sv_expr_loop(rem, fn_sigs, fn_lbl_map, deps)
                else:
                    return cons(None, None)
            elif al_equal(hn, "__xa_uniq"):
                return xa_be_a64_ast_sv_expr_loop((cons(cons(nth(1, args), env), rem) if pairp(tail(args)) else rem), fn_sigs, fn_lbl_map, deps)
            elif (al_equal(hn, "progn") or al_equal(hn, "with-arena") or al_equal(hn, "and")):
                return xa_be_a64_ast_sv_expr_loop((rem if (args is None) else cons(cons(head(reverse(args)), env), rem)), fn_sigs, fn_lbl_map, deps)
            elif al_equal(hn, "or"):
                return xa_be_a64_ast_sv_expr_loop(xa_air_opt_kd_add_ref_aliases(args, env, rem), fn_sigs, fn_lbl_map, deps)
            elif al_equal(hn, "if"):
                if (tail(args) is None):
                    return xa_be_a64_ast_sv_expr_loop(rem, fn_sigs, fn_lbl_map, deps)
                else:
                    s1 = cons(cons(nth(1, args), env), rem)
                    s2 = (cons(cons(nth(2, args), env), s1) if pairp(tail(tail(args))) else s1)
                    return xa_be_a64_ast_sv_expr_loop(s2, fn_sigs, fn_lbl_map, deps)
            elif al_equal(hn, "cond"):
                return xa_be_a64_ast_sv_expr_loop(xa_be_a64_ast_sv_push_cond(args, env, rem), fn_sigs, fn_lbl_map, deps)
            elif al_equal(hn, "case"):
                if (args is None):
                    return xa_be_a64_ast_sv_expr_loop(rem, fn_sigs, fn_lbl_map, deps)
                else:
                    return xa_be_a64_ast_sv_expr_loop(xa_be_a64_ast_sv_push_case(tail(args), env, rem), fn_sigs, fn_lbl_map, deps)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                if ((args is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return cons(None, None)
                else:
                    nenv = xa_air_l_bind_let_names(head(args), env)
                    bdy = tail(args)
                    return xa_be_a64_ast_sv_expr_loop((rem if (bdy is None) else cons(cons(head(reverse(bdy)), nenv), rem)), fn_sigs, fn_lbl_map, deps)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if ((args is None) or (tail(args) is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return cons(None, None)
                else:
                    nenv = xa_air_l_bind_sym_names(head(args), env)
                    bdy = tail(tail(args))
                    return xa_be_a64_ast_sv_expr_loop((rem if (bdy is None) else cons(cons(head(reverse(bdy)), nenv), rem)), fn_sigs, fn_lbl_map, deps)
            elif al_equal(hn, "apply"):
                if (pairp(args) and
                    symbolp(head(args)) and
                    al_truthy((
                        lambda an0:
                            (
                                lambda a_ali:
                                    (
                                        lambda an:
                                            (
                                                (
                                                    al_equal(an, "+") or
                                                    (
                                                        al_equal(an, "*") or
                                                        (
                                                            al_equal(an, "list") or
                                                            (al_equal(an, "vec") or (al_equal(an, "append") or al_equal(an, "string-append")))
                                                        )
                                                    )
                                                )
                                                if al_truthy((a_ali if al_truthy(a_ali) else al_bool((not al_truthy(xa_sb_has_p(an0, env))))))
                                                else None
                                            )
                                    )((xa_bi_name(an0) if al_truthy(a_ali) else an0))
                            )(xa_bi_alias_p(an0))
                    )(symbol_to_string(head(args))))):
                    return xa_be_a64_ast_sv_expr_loop(rem, fn_sigs, fn_lbl_map, deps)
                else:
                    return cons(None, None)
            elif (al_equal(hn, "catch-return") or al_equal(hn, "return-val") or al_equal(hn, "->>")):
                return cons(None, None)
            elif al_truthy(is_ali):
                if al_truthy(xa_be_a64_ast_sv_builtin_p(hn)):
                    return xa_be_a64_ast_sv_expr_loop(rem, fn_sigs, fn_lbl_map, deps)
                else:
                    return cons(None, None)
            elif al_truthy(xa_sb_has_p(hn, env)):
                return cons(None, None)
            elif al_truthy(xa_sb_has_p(hn, fn_sigs)):
                return xa_be_a64_ast_sv_expr_loop(rem, fn_sigs, fn_lbl_map, cons(xa_be_a64_fn_lbl(hn, fn_lbl_map), deps))
            elif al_truthy(xa_be_a64_ast_sv_builtin_p(hn)):
                return xa_be_a64_ast_sv_expr_loop(rem, fn_sigs, fn_lbl_map, deps)
            else:
                return cons(None, None)

# Initial scan of parsed top-level AST defs for single-value return eligibility in the fused parallel pipeline.
def xa_be_a64_ast_sv_init(defs, fn_sigs, fn_lbl_map, sv_m, deps):
    if (defs is None):
        return cons(sv_m, deps)
    else:
        d = head(defs)
        fname = nth(0, d)
        sig = xa_sb_get_val(fname, fn_sigs)
        body = nth(4, d)
        is_main = nth(5, d)
        if ((not al_truthy(is_main)) and (not (sig is None)) and (not (nth(1, sig) > 1)) and pairp(body)):
            flbl = xa_be_a64_fn_lbl(fname, fn_lbl_map)
            env0 = xa_air_l_seed_param_names_set(nth(9, d), {})
            sr = xa_be_a64_ast_sv_expr_loop([cons(head(reverse(body)), env0)], fn_sigs, fn_lbl_map, None)
            if al_truthy(head(sr)):
                return xa_be_a64_ast_sv_init(tail(defs), fn_sigs, fn_lbl_map, map_put(sv_m, flbl, True), (deps if (tail(sr) is None) else cons(cons(flbl, tail(sr)), deps)))
            else:
                return xa_be_a64_ast_sv_init(tail(defs), fn_sigs, fn_lbl_map, sv_m, deps)
        else:
            return xa_be_a64_ast_sv_init(tail(defs), fn_sigs, fn_lbl_map, sv_m, deps)

# Compute the conservative set of top-level user function labels guaranteed to return with `[x28+224] == 0`
# for the fused parallel AArch64 pipeline (`>=64` defs).
def xa_be_a64_compute_ast_sv_lbls(defs, fn_sigs, fn_lbl_map):
    ir = xa_be_a64_ast_sv_init(defs, fn_sigs, fn_lbl_map, {}, None)
    if (tail(ir) is None):
        return head(ir)
    else:
        return xa_be_x64_sv_fixpoint(tail(ir), head(ir))

# Partition top-level AST definitions into parallel tasks with disjoint label-id and data-id ranges
# for the fused AST -> AIR-H -> AIR-L -> AArch64 packed pipeline (`prof` and `sv-m` ride along).
def xa_be_a64_split_fused_chunks_loop(items, k, nworkers, q, r, id0, cmodp, fn_sigs, fn_lbl_map0, top_fn, prof, sv_m, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ck = (q + (1 if (k < r) else 0))
        pr = xa_be_a64_par_take_drop(items, ck, None)
        task = [
            k,
            (id0 + ((k + 1) * 10000000)),
            ((k + 1) * 1000000),
            head(pr),
            cmodp,
            fn_sigs,
            fn_lbl_map0,
            top_fn,
            prof,
            sv_m
        ]
        return xa_be_a64_split_fused_chunks_loop(tail(pr), (k + 1), nworkers, q, r, id0, cmodp, fn_sigs, fn_lbl_map0, top_fn, prof, sv_m, cons(task, acc))

# Deduplicate string runtime references incrementally into `(seen . acc)` while streaming fused chunks.
def xa_be_a64_dedup_refs_loop(xs, seen, acc):
    if (xs is None):
        return cons(seen, acc)
    else:
        x = head(xs)
        if (stringp(x) and (not (x in seen))):
            return xa_be_a64_dedup_refs_loop(tail(xs), map_put(seen, x, True), cons(x, acc))
        else:
            return xa_be_a64_dedup_refs_loop(tail(xs), seen, acc)

# Run per-function AIR-H opt, H2L lowering, AIR-L opt, optional `--profile` fid tagging, incremental ref/bclo/JIT
# scanning, AArch64 codegen (with module `sv-m`), and streaming assembly in one fused pass.
def xa_be_a64_par_fused_chunk_loop(hfuncs, data_kinds, funs, top_fn, prof, sv_m, fn_lbl_map, data_map, bclo_tbl, mod, sst, target, jit_p, bclo_seen, bclo_acc, rt_seen, rt_acc):
    if (hfuncs is None):
        return [mod, sst, jit_p, bclo_seen, bclo_acc, rt_acc]
    else:
        afn1 = xa_air_opt_h_fn_dk(head(hfuncs), data_kinds)
        afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds)
        afn3 = xa_air_opt_l_fn(afn2)
        afn4 = (afn3 if (prof is None) else xa_air_attach_prof_fid_one(afn3, funs, top_fn))
        blks = xa_air_fn_blocks(afn4)
        nb = xa_air_v_nblks(blks)
        fn_refs = (None if al_truthy(jit_p) else xa_air_rt_shake_scan_blks(blks, 0, nb, None))
        br = (
            cons(bclo_seen, bclo_acc)
            if al_truthy(jit_p)
            else xa_air_rt_collect_blks_bclos(blks, 0, nb, bclo_tbl, bclo_seen, bclo_acc)
        )
        nb_seen = head(br)
        nb_acc = tail(br)
        jit1 = (
            jit_p
            if al_truthy(jit_p)
            else al_or(
                xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn4)),
                lambda: al_or(
                    xa_air_m4b_any_full_runtime_ref_p(fn_refs),
                    lambda: (xa_air_m4b_any_full_runtime_ref_p(nb_acc) if (not al_eq(nb_acc, bclo_acc)) else None)
                )
            )
        )
        rr = (
            cons(rt_seen, rt_acc)
            if al_truthy(jit1)
            else xa_be_a64_dedup_refs_loop(fn_refs, rt_seen, rt_acc)
        )
        res = xa_be_a64_compile_fn_with_tgt_sv_nhr(
            afn4,
            fn_lbl_map,
            data_map,
            mod,
            None,
            None,
            target,
            sv_m,
            sym("local")
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            new_mod = nth(1, payload)
            fn_ir = xa_be_a64_qs_guard_fn_ir(nth(0, payload), new_mod, mod)
            nsst = (
                [
                    sym("epi-buf"),
                    cons(fn_ir, nth(1, sst)),
                    (
                        map_put(nth(2, sst), xa_be_a64_fn_lbl(xa_air_fn_name(afn4), fn_lbl_map), True)
                        if al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(afn4), "isr"))
                        else nth(2, sst)
                    )
                ]
                if (pairp(sst) and al_eq(head(sst), sym("epi-buf")))
                else xa_be_a64_stream_add_fn_ir(fn_ir, 0, sst)
            )
            return xa_be_a64_par_fused_chunk_loop(tail(hfuncs), data_kinds, funs, top_fn, prof, sv_m, fn_lbl_map, data_map, bclo_tbl, xa_be_a64_cmod_reset_code(new_mod), nsst, target, jit1, nb_seen, nb_acc, head(rr), tail(rr))

# Worker entry point for large programs (>=64 defs): lowers AST defs through AIR to a packed AArch64 chunk
# and streams runtime shaker references, builtin closure refs, and JIT usage flags incrementally.
def xa_be_a64_par_fused_chunk(task):
    k = nth(0, task)
    base_id = nth(1, task)
    base_did = nth(2, task)
    chunk_defs = nth(3, task)
    cmodp = nth(4, task)
    fn_sigs = nth(5, task)
    fn_lbl_map0 = nth(6, task)
    top_fn = nth(7, task)
    prof = nth(8, task)
    sv_m = (nth(9, task) if (xa_list_len(task) > 9) else None)
    st0 = xa_air_l_mk_st(fn_sigs, {}, None, base_did)
    st0a = xa_air_l_st_set_opts(st0, True, None, None, top_fn)
    lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None)
    if al_truthy(xa_air_err_p(lr)):
        raise RuntimeError(tail(lr))
    else:
        hfuncs = head(tail(lr))
        chunk_data = tail(tail(lr))
        data_map = xa_air_build_data_map_loop(chunk_data, {})
        data_kinds = xa_air_h2l_build_data_kinds(chunk_data, {})
        objpfx = ("_c" + (str(k) + "_"))
        fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs, fn_lbl_map0, objpfx, 0)
        m0a = xa_be_a64_cmod_chunk_init(cmodp, base_id)
        m0 = xa_be_a64_cmod_set_data(
            m0a,
            xa_air_emit_lam_clos_loop(hfuncs, fn_lbl_map, top_fn, fn_lbl_map0, xa_cmod_xcmdata(m0a))
        )
        bclo_tbl = xa_air_rt_bclo_table()
        target = xa_air_ra_target_a64()
        os_p = (al_bool((xa_cmod_xcmdbg(m0) is None)) if al_truthy(xa_cmod_opt_size_p(m0)) else None)
        res = xa_be_a64_par_fused_chunk_loop(hfuncs, data_kinds, xa_cmod_xcmfuns(m0), top_fn, prof, sv_m, fn_lbl_map, data_map, bclo_tbl, m0, ([sym("epi-buf"), None, {}] if al_truthy(os_p) else xa_be_a64_stream_new(0, None)), target, None, {}, None, {}, None)
        mf = nth(0, res)
        csst = (
            (
                lambda ep:
                    (
                        lambda s1:
                            (s1 if (nth(2, ep) is None) else xa_be_a64_stream_add_fn_ir(nth(2, ep), 0, s1))
                    )(xa_be_a64_stream_irs_loop(nth(0, ep), xa_be_a64_stream_new(0, None)))
            )(xa_be_a64_outline_epilogues_pair(reverse(nth(1, nth(1, res))), None, nth(2, nth(1, res)), ("__xa_a64_epi_c" + (str(k) + "_"))))
            if al_truthy(os_p)
            else nth(1, res)
        )
        jit0 = nth(2, res)
        bseen0 = nth(3, res)
        bacc0 = nth(4, res)
        rt_refs = nth(5, res)
        chunk = xa_be_a64_stream_finish_chunk(csst)
        b1 = (
            cons(bseen0, bacc0)
            if al_truthy(jit0)
            else xa_air_rt_scan_sexp_bclos(chunk_data, bclo_tbl, bseen0, bacc0)
        )
        b2 = (
            b1
            if al_truthy(jit0)
            else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(mf), bclo_tbl, head(b1), tail(b1))
        )
        b3 = (
            b2
            if al_truthy(jit0)
            else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(mf), bclo_tbl, head(b2), tail(b2))
        )
        bclo_refs = (None if al_truthy(jit0) else reverse(tail(b3)))
        uses_jit_p = (jit0 if al_truthy(jit0) else xa_air_m4b_any_full_runtime_ref_p(bclo_refs))
        u_refs = (None if al_truthy(uses_jit_p) else rt_refs)
        return xa_air_ok([chunk, mf, u_refs, bclo_refs, uses_jit_p])

# Merge results of fused parallel workers (packed chunks, cmod interns, runtime refs, bclo refs, JIT flag).
def xa_be_a64_par_merge_fused_res(res_vec, idx, nchunks, cmod, new_id, chunks_rev, urefs_rev, bclo_refs, uses_jit_p, syms, symord, strs, strord, bigs, bigord, quos, data):
    if (idx >= nchunks):
        return xa_air_ok(
            [
                reverse(chunks_rev),
                xa_be_a64_cmod_merge_final(cmod, new_id, syms, symord, strs, strord, bigs, bigord, quos, data),
                reverse(urefs_rev),
                bclo_refs,
                uses_jit_p
            ]
        )
    else:
        cr = al_at(res_vec, idx)
        if al_truthy(xa_air_err_p(cr)):
            return cr
        else:
            pl = tail(cr)
            ch = nth(0, pl)
            cm = nth(1, pl)
            curefs = nth(2, pl)
            cbclos = nth(3, pl)
            cjit = nth(4, pl)
            csymord = xa_cmod_xcmsymord(cm)
            cstrord = xa_cmod_xcmstrord(cm)
            cbigord = xa_cmod_xcmbigord(cm)
            cquos = xa_cmod_xcmquos(cm)
            cdata = xa_cmod_xcmdata(cm)
            return xa_be_a64_par_merge_fused_res(res_vec, al_wrap((idx + 1)), nchunks, xa_dws_merge_dbg_cm(cmod, cm), new_id, cons(ch, chunks_rev), xa_rev_prepend(curefs, urefs_rev), xa_be_a64_merge_bclos(bclo_refs, cbclos), (uses_jit_p if al_truthy(uses_jit_p) else cjit), xa_be_a64_par_merge_intern(csymord, syms), xa_append_fast(csymord, symord), xa_be_a64_par_merge_intern(cstrord, strs), xa_append_fast(cstrord, strord), xa_be_a64_par_merge_intern(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(cquos, quos), xa_append_fast(cdata, data))

# Verify and parallel-compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
def xa_be_a64_compile_mod_par_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, verify_p, check_p):
    vres = (xa_air_verify_mod_opts(air_l_mod, allow_priv_p) if al_truthy(verify_p) else [True, None])
    if (nth(0, vres) is None):
        return xa_air_err(("AIR module verification failed: " + xa_be_a64_join_errs(nth(1, vres))))
    else:
        dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(air_l_mod), {})
        return xa_be_a64_compile_mod_par(xa_air_mod_funcs(air_l_mod), fn_lbl_map, dm, cmod, fast_ra_p, check_p)

# Verify and sequentially compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
def xa_be_a64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, verify_p, check_p):
    vres = (xa_air_verify_mod_opts(air_l_mod, allow_priv_p) if al_truthy(verify_p) else [True, None])
    if (nth(0, vres) is None):
        return xa_air_err(("AIR module verification failed: " + xa_be_a64_join_errs(nth(1, vres))))
    else:
        dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(air_l_mod), {})
        return xa_be_a64_compile_mod_loop_opts(
            xa_air_mod_funcs(air_l_mod),
            fn_lbl_map,
            dm,
            cmod,
            fast_ra_p,
            check_p,
            None
        )

# Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
def xa_be_a64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p):
    return xa_be_a64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, True, True)

# True when `ins` is a position-independent callee-saved restore, frame teardown, or MV-clear safe to outline before `ret`.
# local
def xa_be_a64_epi_ins1_ok_p(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("str-x")):
        return (al_equal(nth(1, ins), 31) and (al_equal(nth(2, ins), 28) and al_equal(nth(3, ins), 224)))
    elif al_equal(__xar_case_k, sym("mov-rr")):
        return (al_equal(nth(1, ins), 31) and al_equal(nth(2, ins), 29))
    elif al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("add-i12")):
        return (al_equal(nth(1, ins), 31) and al_equal(nth(2, ins), 31))
    elif al_equal(__xar_case_k, sym("ldp-post")):
        r1 = nth(1, ins)
        r2 = nth(2, ins)
        return (
            al_equal(nth(3, ins), 31) and
            (
                al_bool((r1 >= 19)) and
                (al_bool((r1 <= 30)) and (al_bool((r2 >= 19)) and al_bool((r2 <= 30))))
            )
        )
    elif al_equal(__xar_case_k, sym("ldp-off")):
        r1 = nth(1, ins)
        r2 = nth(2, ins)
        b = nth(3, ins)
        return (
            (al_bool(al_num_eq(b, 29)) or al_bool(al_num_eq(b, 31))) and
            (
                al_bool((r1 >= 19)) and
                (al_bool((r1 <= 30)) and (al_bool((r2 >= 19)) and al_bool((r2 <= 30))))
            )
        )
    elif al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-x")):
        r = nth(1, ins)
        b = nth(2, ins)
        return (
            (al_bool(al_num_eq(b, 29)) or al_bool(al_num_eq(b, 31))) and
            (al_bool((r >= 19)) and al_bool((r <= 30)))
        )
    elif al_equal(__xar_case_k, sym("ldp-d-off")):
        d1 = nth(1, ins)
        d2 = nth(2, ins)
        b = nth(3, ins)
        return (
            (al_bool(al_num_eq(b, 29)) or al_bool(al_num_eq(b, 31))) and
            (al_bool((d1 >= 8)) and (al_bool((d1 <= 15)) and (al_bool((d2 >= 8)) and al_bool((d2 <= 15)))))
        )
    elif al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldr-d")):
        d = nth(1, ins)
        b = nth(2, ins)
        return (
            (al_bool(al_num_eq(b, 29)) or al_bool(al_num_eq(b, 31))) and
            (al_bool((d >= 8)) and al_bool((d <= 15)))
        )
    else:
        return None

# True when `(ins1, ins2)` is an atomic 2-instruction deep-frame callee-saved restore (`sub-i/sub-i12 + ldr/ldur`).
# local
def xa_be_a64_epi_pair_ok_p(ins1, ins2):
    op1 = head(ins1)
    op2 = head(ins2)
    return (
        (
            (
                lambda r:
                    (
                        (
                            al_bool((r >= 19)) and
                            (
                                al_bool((r <= 28)) and
                                (
                                    (al_eq(op2, sym("ldr-x")) or al_eq(op2, sym("ldur-x"))) and
                                    (al_equal(nth(1, ins2), r) and al_equal(nth(2, ins2), r))
                                )
                            )
                        ) or
                        (
                            al_bool(al_num_eq(r, 17)) and
                            (
                                (al_eq(op2, sym("ldr-d")) or al_eq(op2, sym("ldur-d"))) and
                                (
                                    al_bool((nth(1, ins2) >= 8)) and
                                    (al_bool((nth(1, ins2) <= 15)) and al_equal(nth(2, ins2), 17))
                                )
                            )
                        )
                    )
            )(nth(1, ins1))
            if al_equal(nth(2, ins1), 29)
            else None
        )
        if (al_eq(op1, sym("sub-i")) or al_eq(op1, sym("sub-i12")))
        else None
    )

# Flatten a forward list of `(ins-len . ins-list)` epilogue units into a plain instruction list.
# local
def xa_be_a64_epi_flat_units(us, acc):
    if (us is None):
        return reverse(acc)
    else:
        return xa_be_a64_epi_flat_units(tail(us), xa_rev_prepend(tail(head(us)), acc))

# Push reversed units `urev` verbatim onto reversed IR accumulator `acc`.
# local
def xa_be_a64_epi_flush_rev(urev, acc):
    if (urev is None):
        return acc
    else:
        return xa_be_a64_epi_flush_rev(tail(urev), xa_rev_prepend(tail(head(urev)), acc))

# First label string of function IR `ir`, or `""` if none.
# local
def xa_be_a64_epi_fn_lbl(ir):
    if (pairp(ir) and al_eq(head(head(ir)), sym("lbl")) and stringp(nth(1, head(ir)))):
        return nth(1, head(ir))
    else:
        return ""

# Trim reversed epilogue unit list `urev` (instruction count `ilen`) to keep at most `cap` (24) trailing instructions,
# returning `(cons trimmed-urev trimmed-ilen)` so per-`ret` suffix hashing and lookup stay strictly O(1).
# local
def xa_be_a64_epi_trim_rev(urev, cap, acc, tot):
    if ((urev is None) or (al_wrap((tot + head(head(urev)))) > cap)):
        return cons(reverse(acc), tot)
    else:
        u = head(urev)
        return xa_be_a64_epi_trim_rev(tail(urev), cap, cons(u, acc), al_wrap((tot + head(u))))

# Split reversed epilogue unit list `urev` into `(cons keep-rev flush-fwd)` keeping at most `cap` trailing instructions
# (flush-fwd contains any older overflow units in forward order so `rw-ir` preserves them verbatim).
# local
def xa_be_a64_epi_split_rev(urev, cap, keep, tot):
    if ((urev is None) or (al_wrap((tot + head(head(urev)))) > cap)):
        return cons(reverse(keep), reverse(urev))
    else:
        u = head(urev)
        return xa_be_a64_epi_split_rev(tail(urev), cap, cons(u, keep), al_wrap((tot + head(u))))

# Scan one function IR for epilogue sites (`3 <= len <= 24`), returning `(list full-cnt full-ord sites tot-ins)`.
# local
def xa_be_a64_epi_scan_ir(xs, urev, ilen, fcnt, ford, sites, tot):
    if (xs is None):
        return [fcnt, ford, sites, tot]
    else:
        ins = head(xs)
        r1 = tail(xs)
        if (al_eq(head(ins), sym("ret")) and (ilen >= 2)):
            tr = (xa_be_a64_epi_trim_rev(urev, 23, None, 0) if (ilen > 23) else cons(urev, ilen))
            units = reverse(cons(cons(1, [ins]), head(tr)))
            seq = xa_be_a64_epi_flat_units(units, None)
            c0 = fcnt.get(seq)
            fc1 = map_put(fcnt, seq, (1 if (c0 is None) else al_wrap((c0 + 1))))
            fo1 = (cons(seq, ford) if (c0 is None) else ford)
            return xa_be_a64_epi_scan_ir(r1, None, 0, fc1, fo1, cons(cons(al_wrap((tail(tr) + 1)), units), sites), al_wrap((tot + 1)))
        elif (pairp(r1) and al_truthy(xa_be_a64_epi_pair_ok_p(ins, head(r1)))):
            return xa_be_a64_epi_scan_ir(tail(r1), cons(cons(2, [ins, head(r1)]), urev), al_wrap((ilen + 2)), fcnt, ford, sites, al_wrap((tot + 2)))
        elif al_truthy(xa_be_a64_epi_ins1_ok_p(ins)):
            return xa_be_a64_epi_scan_ir(r1, cons(cons(1, [ins]), urev), al_wrap((ilen + 1)), fcnt, ford, sites, al_wrap((tot + 1)))
        else:
            return xa_be_a64_epi_scan_ir(r1, None, 0, fcnt, ford, sites, al_wrap((tot + 1)))

# Scan all IR lists in `irs`, counting ALL functions' instructions in `tot-ins` (including skipped functions so
# `+-128 MiB` branch reachability accounts for skipped text), and collecting sites only from non-skipped functions.
# local
def xa_be_a64_epi_scan_irs(irs, skip_m, fcnt, ford, sites, tot):
    if (irs is None):
        return [fcnt, ford, sites, tot]
    else:
        ir = head(irs)
        if ((not (skip_m is None)) and (xa_be_a64_epi_fn_lbl(ir) in skip_m)):
            return xa_be_a64_epi_scan_irs(tail(irs), skip_m, fcnt, ford, sites, al_wrap((tot + xa_list_len(ir))))
        else:
            r = xa_be_a64_epi_scan_ir(ir, None, 0, fcnt, ford, sites, tot)
            return xa_be_a64_epi_scan_irs(tail(irs), skip_m, nth(0, r), nth(1, r), nth(2, r), nth(3, r))

# Find the longest suffix of `units` (total instruction count `rem`) with length `>= 3` whose flat sequence is in `m`;
# returns `(cons prefix-insns-rev value)` or nil.
# local
def xa_be_a64_epi_match_longest(units, rem, m, pfx_rev):
    if (rem < 3):
        return None
    else:
        seq = xa_be_a64_epi_flat_units(units, None)
        hit = m.get(seq)
        if (not (hit is None)):
            return cons(pfx_rev, hit)
        else:
            u0 = head(units)
            return xa_be_a64_epi_match_longest(tail(units), al_wrap((rem - head(u0))), m, xa_rev_prepend(tail(u0), pfx_rev))

# Record proper suffixes (`len >= 3`) of `units` (total `rem`) into `(cons suf-cnt suf-ord)`.
# local
def xa_be_a64_epi_add_sufs(units, rem, scnt, sord):
    if (rem < 3):
        return cons(scnt, sord)
    else:
        seq = xa_be_a64_epi_flat_units(units, None)
        c0 = scnt.get(seq)
        sc1 = map_put(scnt, seq, (1 if (c0 is None) else al_wrap((c0 + 1))))
        so1 = (cons(seq, sord) if (c0 is None) else sord)
        return xa_be_a64_epi_add_sufs(tail(units), al_wrap((rem - head(head(units)))), sc1, so1)

# Collect proper-suffix counts across sites not already covered by `chosen-m`.
# local
def xa_be_a64_epi_count_rem_sufs(sites, chosen_m, scnt, sord, rem_acc):
    if (sites is None):
        return [scnt, sord, rem_acc]
    else:
        st = head(sites)
        len_2 = head(st)
        us = tail(st)
        if (not (xa_be_a64_epi_match_longest(us, len_2, chosen_m, None) is None)):
            return xa_be_a64_epi_count_rem_sufs(tail(sites), chosen_m, scnt, sord, rem_acc)
        else:
            u0 = head(us)
            sr = xa_be_a64_epi_add_sufs(tail(us), al_wrap((len_2 - head(u0))), scnt, sord)
            return xa_be_a64_epi_count_rem_sufs(tail(sites), chosen_m, head(sr), tail(sr), cons(st, rem_acc))

# Tally actual longest-match hits across `rem-sites` against `cand-m`.
# local
def xa_be_a64_epi_tally_hits(rem_sites, cand_m, hcnt):
    if (rem_sites is None):
        return hcnt
    else:
        st = head(rem_sites)
        hit = xa_be_a64_epi_match_longest(tail(st), head(st), cand_m, None)
        if (hit is None):
            return xa_be_a64_epi_tally_hits(tail(rem_sites), cand_m, hcnt)
        else:
            k = tail(hit)
            c0 = hcnt.get(k)
            return xa_be_a64_epi_tally_hits(tail(rem_sites), cand_m, map_put(hcnt, k, (1 if (c0 is None) else al_wrap((c0 + 1)))))

# Promote sequences in `ord` with count `>= 3` in `cnt-m` into `chosen-m` and `helpers-rev`.
# local
def xa_be_a64_epi_promote(ord, cnt_m, pfx, idx, chosen_m, helpers_rev):
    if (ord is None):
        return [idx, chosen_m, helpers_rev]
    else:
        seq = head(ord)
        c = cnt_m.get(seq)
        if ((not (c is None)) and (c >= 3) and (not (seq in chosen_m))):
            lbl = (pfx + str(idx))
            return xa_be_a64_epi_promote(tail(ord), cnt_m, pfx, al_wrap((idx + 1)), map_put(chosen_m, seq, lbl), cons(cons(lbl, seq), helpers_rev))
        else:
            return xa_be_a64_epi_promote(tail(ord), cnt_m, pfx, idx, chosen_m, helpers_rev)

# Build candidate set mapping every sequence in `ord` with `(get scnt seq) >= 3` to itself.
# local
def xa_be_a64_epi_cand_set(ord, scnt, cm):
    if (ord is None):
        return cm
    else:
        seq = head(ord)
        c = scnt.get(seq)
        return xa_be_a64_epi_cand_set(tail(ord), scnt, (map_put(cm, seq, seq) if ((not (c is None)) and (c >= 3)) else cm))

# Rewrite one function IR replacing each matched return-epilogue suffix (`<= 24` insns) with `(b __xa_a64_epi_N)`.
# local
def xa_be_a64_epi_rw_ir(xs, urev, ilen, chosen_m, acc):
    if (xs is None):
        return reverse(xa_be_a64_epi_flush_rev(reverse(urev), acc))
    else:
        ins = head(xs)
        r1 = tail(xs)
        if (al_eq(head(ins), sym("ret")) and (ilen >= 2)):
            sp = (xa_be_a64_epi_split_rev(urev, 23, None, 0) if (ilen > 23) else cons(urev, None))
            acc0 = (acc if (tail(sp) is None) else xa_be_a64_epi_flush_rev(tail(sp), acc))
            keep_rev = head(sp)
            keep_len = (tail(xa_be_a64_epi_trim_rev(urev, 23, None, 0)) if (ilen > 23) else ilen)
            units = reverse(cons(cons(1, [ins]), keep_rev))
            hit = xa_be_a64_epi_match_longest(units, al_wrap((keep_len + 1)), chosen_m, None)
            if (hit is None):
                return xa_be_a64_epi_rw_ir(r1, None, 0, chosen_m, cons(ins, xa_be_a64_epi_flush_rev(reverse(keep_rev), acc0)))
            else:
                return xa_be_a64_epi_rw_ir(r1, None, 0, chosen_m, cons([sym("b"), tail(hit)], xa_append_fast(head(hit), acc0)))
        elif (pairp(r1) and al_truthy(xa_be_a64_epi_pair_ok_p(ins, head(r1)))):
            return xa_be_a64_epi_rw_ir(tail(r1), cons(cons(2, [ins, head(r1)]), urev), al_wrap((ilen + 2)), chosen_m, acc)
        elif al_truthy(xa_be_a64_epi_ins1_ok_p(ins)):
            return xa_be_a64_epi_rw_ir(r1, cons(cons(1, [ins]), urev), al_wrap((ilen + 1)), chosen_m, acc)
        else:
            return xa_be_a64_epi_rw_ir(r1, None, 0, chosen_m, cons(ins, xa_be_a64_epi_flush_rev(reverse(urev), acc)))

# Rewrite all non-skipped function IR lists in `irs` using `chosen-m`.
# local
def xa_be_a64_epi_rw_irs(irs, skip_m, chosen_m, acc):
    if (irs is None):
        return reverse(acc)
    else:
        ir = head(irs)
        return xa_be_a64_epi_rw_irs(tail(irs), skip_m, chosen_m, cons(
            (
                ir
                if ((not (skip_m is None)) and (xa_be_a64_epi_fn_lbl(ir) in skip_m))
                else xa_be_a64_epi_rw_ir(ir, None, 0, chosen_m, None)
            ),
            acc
        ))

# Emit flat shared helper IR list `(lbl __xa_a64_epi_N) ... (ret)` from `(reverse helpers-rev)`.
# local
def xa_be_a64_epi_emit_helpers(hs, acc):
    if (hs is None):
        return reverse(acc)
    else:
        h = head(hs)
        return xa_be_a64_epi_emit_helpers(tail(hs), xa_rev_prepend(tail(h), cons([sym("lbl"), head(h)], acc)))

# Outline repeated AArch64 `-Os` return-epilogue sequences (`len >= 3`, `count >= 3`) across two IR list groups
# `(irs-a, irs-b)`, skipping any function whose entry label is in `skip-m`; returns `(list irs-a2 irs-b2 helper-ir)`.
def xa_be_a64_outline_epilogues_pair(irs_a, irs_b, skip_m, pfx):
    sa = xa_be_a64_epi_scan_irs(irs_a, skip_m, {}, None, None, 0)
    sb = xa_be_a64_epi_scan_irs(irs_b, skip_m, nth(0, sa), nth(1, sa), nth(2, sa), nth(3, sa))
    if ((nth(3, sb) >= 8388608) or (nth(2, sb) is None)):
        return [irs_a, irs_b, None]
    else:
        p1 = xa_be_a64_epi_promote(reverse(nth(1, sb)), nth(0, sb), pfx, 0, {}, None)
        rs = xa_be_a64_epi_count_rem_sufs(nth(2, sb), nth(1, p1), {}, None, None)
        sord = reverse(nth(1, rs))
        cand_m = xa_be_a64_epi_cand_set(sord, nth(0, rs), {})
        hcnt = ({} if al_num_eq(al_len(cand_m), 0) else xa_be_a64_epi_tally_hits(nth(2, rs), cand_m, {}))
        p2 = xa_be_a64_epi_promote(sord, hcnt, pfx, nth(0, p1), nth(1, p1), nth(2, p1))
        chosen_m = nth(1, p2)
        helpers = reverse(nth(2, p2))
        if (helpers is None):
            return [irs_a, irs_b, None]
        else:
            return [
                xa_be_a64_epi_rw_irs(irs_a, skip_m, chosen_m, None),
                xa_be_a64_epi_rw_irs(irs_b, skip_m, chosen_m, None),
                xa_be_a64_epi_emit_helpers(helpers, None)
            ]

# Collect label set of functions carrying `"isr"` attribute so epilogue outlining never alters ISR frames.
def xa_be_a64_epi_isr_lbls(funcs, fn_lbl_map, m):
    if (funcs is None):
        return m
    else:
        fn = head(funcs)
        return xa_be_a64_epi_isr_lbls(tail(funcs), fn_lbl_map, (
            map_put(m, xa_be_a64_fn_lbl(xa_air_fn_name(fn), fn_lbl_map), True)
            if al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "isr"))
            else m
        ))

# Provide local AArch64 JIT fallback stubs for Wave S7 traps missing from an older Stage-0 host's `rt_jit_symtab`.
def xa_be_a64_jit_boot_trap_patch(code_forms, udata, ext_tbl):
    m_val = al_bool((not ("rt_err_val" in ext_tbl)))
    m_ma = al_bool((not ("rt_err_match_arity" in ext_tbl)))
    m_mf = al_bool((not ("rt_err_match_fail" in ext_tbl)))
    if (not (al_truthy(m_val) or al_truthy(m_ma) or al_truthy(m_mf))):
        return cons(code_forms, udata)
    else:
        s_val = (
            [
                [sym("lbl"), "rt_err_val"],
                [sym("sub-i"), 31, 31, 16],
                [sym("str-x"), 0, 31, 0],
                [sym("movz"), 0, 1, 0],
                [sym("add-i"), 1, 31, 0],
                [sym("bl"), "rt_b_error"],
                [sym("brk"), 0]
            ]
            if al_truthy(m_val)
            else None
        )
        s_ma = (
            [
                [sym("lbl"), "rt_err_match_arity"],
                [sym("adr-lbl"), 0, ".Ljb_ma"],
                [sym("add-i"), 0, 0, 2],
                [sym("b"), "rt_fatal_str"]
            ]
            if al_truthy(m_ma)
            else None
        )
        s_mf = (
            [
                [sym("lbl"), "rt_err_match_fail"],
                [sym("adr-lbl"), 0, ".Ljb_mf"],
                [sym("add-i"), 0, 0, 2],
                [sym("b"), "rt_fatal_str"]
            ]
            if al_truthy(m_mf)
            else None
        )
        d_ma = (
            xa_be_a64_x86data_to_a64_loop(
                xa_be_x64_jit_boot_str_ir(".Ljb_ma", "Match error: corrupted ADT arity"),
                None
            )
            if al_truthy(m_ma)
            else None
        )
        d_mf = (
            xa_be_a64_x86data_to_a64_loop(xa_be_x64_jit_boot_str_ir(".Ljb_mf", "Match failure"), None)
            if al_truthy(m_mf)
            else None
        )
        return cons(
            xa_append_fast(code_forms, xa_append_fast(s_val, xa_append_fast(s_ma, s_mf))),
            xa_append_fast(udata, xa_append_fast(d_ma, d_mf))
        )

