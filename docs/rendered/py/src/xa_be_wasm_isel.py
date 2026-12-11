# [Alien pure view (python) | 232 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Local index of an SSA value in the current function (error when unknown).
def xa_be_wasm_loc(name, fx):
    i = fx.get("loc").get(name)
    if (i is None):
        raise RuntimeError(("xa-be-wasm: unknown SSA value " + str(name) + " in " + str(fx.get("name"))))
    else:
        return i

# Tagged word of SSA value name when it is a rematerialized constant (xa-be-wasm-kconst-map), else nil.
def xa_be_wasm_kconst_of(name, fx):
    km = fx.get("kconst")
    if (km is None):
        return None
    else:
        return km.get(name)

# Wasm valtype of an SSA value's local.
def xa_be_wasm_lvt(name, fx):
    v = fx.get("lvt").get(name)
    if (v is None):
        return 126
    else:
        return v

# Convert the value on the wasm stack from valtype `from` to valtype `to` (bit-preserving moves).
def xa_be_wasm_conv(from_, to, acc):
    if al_num_eq(from_, to):
        return acc
    elif (al_num_eq(from_, 127) and al_num_eq(to, 126)):
        return cons(173, acc)
    elif (al_num_eq(from_, 126) and al_num_eq(to, 127)):
        return cons(167, acc)
    elif (al_num_eq(from_, 126) and al_num_eq(to, 124)):
        return cons(191, acc)
    elif (al_num_eq(from_, 124) and al_num_eq(to, 126)):
        return cons(189, acc)
    elif (al_num_eq(from_, 126) and al_num_eq(to, 125)):
        return cons(190, cons(167, acc))
    elif (al_num_eq(from_, 125) and al_num_eq(to, 126)):
        return cons(172, cons(188, acc))
    elif (al_num_eq(from_, 127) and al_num_eq(to, 125)):
        return cons(190, acc)
    elif (al_num_eq(from_, 125) and al_num_eq(to, 127)):
        return cons(188, acc)
    elif (al_num_eq(from_, 124) and al_num_eq(to, 125)):
        return cons(182, acc)
    elif (al_num_eq(from_, 125) and al_num_eq(to, 124)):
        return cons(187, acc)
    elif (al_num_eq(from_, 127) and al_num_eq(to, 124)):
        return cons(191, cons(173, acc))
    elif (al_num_eq(from_, 124) and al_num_eq(to, 127)):
        return cons(167, cons(189, acc))
    else:
        raise RuntimeError(("xa-be-wasm: unsupported value conversion " + str(from_) + " -> " + str(to)))

# Load an 8-byte cell at a data label (`i32.const addr; i64.load`).
def xa_be_wasm_load_cell(lbl, acc):
    return xa_obj_wasm_mem(41, 3, 0, xa_be_wasm_addr32(lbl, 0, acc))

# Decode an imm-f payload string into its IEEE-754 64-bit pattern.
def xa_be_wasm_fbits(a1):
    sp = xa_be_a64_float_special_bits(a1)
    if (not (sp is None)):
        return sp
    elif al_truthy(xa_air_hex_imm_p(a1)):
        return xa_be_a64_parse_hex_i64(a1)
    else:
        return xa_be_a64_f64_to_bits(f64(a1))

# Allocate a fresh data label with prefix through the cmod id counter, returning (lbl . mc).
def xa_be_wasm_new_lbl(pfx, mc):
    lp = xa_cmod_next_id(mc.get("cmod"))
    cm = tail(lp)
    return cons(xa_obj_sym(pfx, head(lp), cm), map_put(mc, "cmod", cm))

# Append one data IR record to the cmod data section held in mc.
def xa_be_wasm_emit_data(rec, mc):
    return map_put(mc, "cmod", xa_cmod_emit_data(rec, mc.get("cmod")))

# Push a boxed f64 constant (static 16-byte box object, tag 5) as an i64 val, deduplicated by raw bits.
def xa_be_wasm_static_f64_box(bits, mc, acc):
    fmap = mc.get("f64-lbls")
    hit = (None if (fmap is None) else fmap.get(bits))
    if (not (hit is None)):
        return cons(xa_be_wasm_addr64(hit, 5, acc), mc)
    else:
        lp = xa_be_wasm_new_lbl("xbw_df64_", mc)
        lbl = head(lp)
        mc1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_be_wasm_emit_data([46, bits], __th_4)
                                )(xa_be_wasm_emit_data([46, 4312], __th_3))
                        )(xa_be_wasm_emit_data([0, lbl], __th_2))
                )(xa_be_wasm_emit_data([50], __th_1))
        )(tail(lp))
        mc2 = (mc1 if (fmap is None) else map_put(mc1, "f64-lbls", map_put(fmap, bits, lbl)))
        return cons(xa_be_wasm_addr64(lbl, 5, acc), mc2)

# Push a static string object pointer (tag 2), using the empty-string singleton for "".
def xa_be_wasm_str_const(s, mc, acc):
    if al_num_eq(al_len(s), 0):
        return cons(xa_be_wasm_load_cell("rt_val_empty_str", acc), mc)
    else:
        pr = xa_cmod_intern_str(s, mc.get("cmod"))
        cm = tail(pr)
        lbl = xa_obj_sym("xstr_", head(pr), cm)
        return cons(xa_be_wasm_addr64(lbl, 2, acc), map_put(mc, "cmod", cm))

# Push an interned symbol value (loaded from its startup-initialized xsym_ slot, or rt_val_t for t).
def xa_be_wasm_sym_const(s, mc, acc):
    low = string_downcase(s)
    if al_equal(low, "t"):
        return cons(xa_be_wasm_load_cell("rt_val_t", acc), mc)
    else:
        pr = xa_cmod_intern_sym(low, mc.get("cmod"))
        cm = tail(pr)
        lbl = xa_obj_sym("xsym_", head(pr), cm)
        return cons(xa_be_wasm_load_cell(lbl, acc), map_put(mc, "cmod", cm))

# Push an integer as a tagged val: inline fixnum or a startup-parsed BigInt slot.
def xa_be_wasm_int_val(n, mc, acc):
    if al_truthy(xa_be_a64_fixnum_fits(n)):
        return cons(xa_obj_wasm_i64_const((n * 8), acc), mc)
    else:
        pr = xa_cmod_intern_big(number_to_string(n), mc.get("cmod"))
        cm = tail(pr)
        lbl = xa_obj_sym("xbig_", head(pr), cm)
        return cons(xa_be_wasm_load_cell(lbl, acc), map_put(mc, "cmod", cm))

# Push a static typed-vector object (u8/i32/i64) built from payload as a tagged val.
def xa_be_wasm_tvec_const(kind, payload, mc, acc):
    lp = xa_be_wasm_new_lbl("xbw_dtv_", mc)
    lbl = head(lp)
    xs = (None if (payload is None) else xa_be_a64_vec_to_list(payload))
    n = xa_list_len(xs)
    knum = (248 if al_equal(kind, "u8-vec") else (184 if al_equal(kind, "i32-vec") else 136))
    eb = (1 if al_equal(kind, "u8-vec") else (4 if al_equal(kind, "i32-vec") else 8))
    aligned = xa_be_a64_align_up((16 + (n * eb)), 8)
    hdr = (knum + (aligned * 256))
    mc1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_be_wasm_emit_data([46, n], __th_4))(xa_be_wasm_emit_data([46, hdr], __th_3))
                    )(xa_be_wasm_emit_data([0, lbl], __th_2))
            )(xa_be_wasm_emit_data([50], __th_1))
    )(tail(lp))
    cm = mc1.get("cmod")
    cm2 = (xa_be_a64_emit_byte_list_data(xs, cm) if al_equal(kind, "u8-vec") else (xa_be_a64_emit_i32_list_data(xs, cm) if al_equal(kind, "i32-vec") else xa_be_a64_emit_i64_list_data(xs, cm)))
    return cons(xa_be_wasm_addr64(lbl, 5, acc), map_put(mc1, "cmod", cm2))

# Push the value of a (data LABEL) operand according to its data-map kind (port of the AArch64 kit's rules).
def xa_be_wasm_data_const(lbl, boxed, fx, mc, acc):
    dm = fx.get("dm")
    entry = (None if (dm is None) else dm.get(lbl))
    if (entry is None):
        raise RuntimeError(("unsupported on wasm32: unresolved AIR data label " + str(lbl)))
    else:
        kind = nth(0, entry)
        payload = nth(1, entry)
        if al_equal(kind, "string"):
            return xa_be_wasm_str_const(payload, mc, acc)
        elif al_equal(kind, "bytes"):
            if stringp(payload):
                return xa_be_wasm_str_const(payload, mc, acc)
            else:
                return xa_be_wasm_str_const(xa_be_wasm_bytes_to_str(xa_be_a64_vec_to_list(payload), None), mc, acc)
        elif al_equal(kind, "raw"):
            if numberp(payload):
                return cons(xa_obj_wasm_i64_const(payload, acc), mc)
            elif (stringp(payload) or pairp(payload) or vecp(payload)):
                rmap = mc.get("raw-lbls")
                rkey = (None if (rmap is None) else (("r:" if al_truthy(fx.get("rt-p")) else "u:") + str(lbl)))
                hit = (None if (rkey is None) else rmap.get(rkey))
                if (not (hit is None)):
                    if al_equal(head(hit), payload):
                        return cons(xa_be_wasm_addr64(tail(hit), 0, acc), mc)
                    else:
                        raise RuntimeError(("xa-be-wasm: conflicting raw data payload for label " + rkey))
                else:
                    lp = xa_be_wasm_new_lbl("xbw_dr_", mc)
                    l2 = head(lp)
                    mc1 = tail(lp)
                    mc2 = (
                        map_put(mc1, "cmod", xa_be_a64_emit_raw_str_data(l2, payload, mc1.get("cmod")))
                        if stringp(payload)
                        else (
                            lambda m1:
                                (
                                    lambda cm:
                                        map_put(m1, "cmod", cm)
                                )(xa_be_a64_emit_byte_list_data(xa_be_a64_vec_to_list(payload), m1.get("cmod")))
                        )((
                                lambda __th_1:
                                    (lambda __th_2: xa_be_wasm_emit_data([0, l2], __th_2))(xa_be_wasm_emit_data([50], __th_1))
                            )(mc1))
                    )
                    mc3 = (mc2 if (rkey is None) else map_put(mc2, "raw-lbls", map_put(rmap, rkey, cons(payload, l2))))
                    return cons(xa_be_wasm_addr64(l2, 0, acc), mc3)
            else:
                return cons(xa_obj_wasm_i64_const(0, acc), mc)
        elif al_equal(kind, "symbol"):
            return xa_be_wasm_sym_const(str(payload), mc, acc)
        elif al_equal(kind, "bigint"):
            dec = (payload if stringp(payload) else number_to_string(payload))
            pr = xa_cmod_intern_big(dec, mc.get("cmod"))
            cm = tail(pr)
            return cons(xa_be_wasm_load_cell(xa_obj_sym("xbig_", head(pr), cm), acc), map_put(mc, "cmod", cm))
        elif al_equal(kind, "f64"):
            bits = xa_be_wasm_fbits((f64_to_str(payload) if f64p(payload) else str(payload)))
            if al_truthy(boxed):
                return xa_be_wasm_static_f64_box(bits, mc, acc)
            else:
                return cons(xa_obj_wasm_i64_const(bits, acc), mc)
        elif (al_equal(kind, "u8-vec") or al_equal(kind, "i32-vec") or al_equal(kind, "i64-vec")):
            return xa_be_wasm_tvec_const(kind, payload, mc, acc)
        elif (al_equal(kind, "pair") or al_equal(kind, "vec") or al_equal(kind, "map")):
            pr = xa_be_a64_data_quote(kind, lbl, payload, mc.get("cmod"))
            cm = tail(pr)
            return cons(xa_be_wasm_load_cell(xa_obj_sym("xq_", head(pr), cm), acc), map_put(mc, "cmod", cm))
        else:
            return cons(xa_obj_wasm_i64_const(7, acc), mc)

# Convert a list of byte integers into a byte string.
def xa_be_wasm_bytes_to_str(xs, acc):
    if (xs is None):
        return bytes_concat(reverse(acc))
    else:
        return xa_be_wasm_bytes_to_str(tail(xs), cons(bytes_byte(head(xs)), acc))

# Push operand `op` converted to valtype `want` (126/127/124/125/123); `boxed` selects val immediates
# (fixnum ints, boxed floats) as for h.const. Returns (acc . mc).
def xa_be_wasm_op(op, want, boxed, fx, mc, acc):
    tag = xa_air_v_op_tag(op)
    a1 = xa_air_v_op_arg1(op)
    if al_eq(tag, sym("var")):
        tr = xa_be_wasm_tree_of(a1, fx)
        if (not (tr is None)):
            return xa_be_wasm_emit_tree(tr, want, fx, mc, acc)
        else:
            kw = xa_be_wasm_kconst_of(a1, fx)
            if (not (kw is None)):
                return cons(xa_be_wasm_conv(126, want, xa_obj_wasm_i64_const(kw, acc)), mc)
            else:
                srm = fx.get("slot-res")
                sk = (None if (srm is None) else srm.get(a1))
                if (not (sk is None)):
                    return cons(
                        xa_be_wasm_conv(126, want, xa_obj_wasm_mem(41, 3, al_wrap((8 * sk)), xa_obj_wasm_local_get(fx.get("tsb"), acc))),
                        mc
                    )
                else:
                    return cons(
                        xa_be_wasm_conv(xa_be_wasm_lvt(a1, fx), want, xa_obj_wasm_local_get(xa_be_wasm_loc(a1, fx), acc)),
                        mc
                    )
    elif al_eq(tag, sym("imm-i")):
        if al_truthy(boxed):
            r = xa_be_wasm_int_val(a1, mc, acc)
            return cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
        elif al_num_eq(want, 127):
            return cons(xa_obj_wasm_i32_const(a1, acc), mc)
        elif al_num_eq(want, 124):
            return cons(xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(f64(a1)), acc), mc)
        elif al_num_eq(want, 125):
            return cons(cons(182, xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(f64(a1)), acc)), mc)
        else:
            return cons(xa_obj_wasm_i64_const(a1, acc), mc)
    elif al_eq(tag, sym("imm-f")):
        bits = xa_be_wasm_fbits(a1)
        if al_truthy(boxed):
            r = xa_be_wasm_static_f64_box(bits, mc, acc)
            return cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
        elif al_num_eq(want, 124):
            return cons(xa_obj_wasm_f64_const_bits(bits, acc), mc)
        elif al_num_eq(want, 125):
            return cons(cons(182, xa_obj_wasm_f64_const_bits(bits, acc)), mc)
        elif al_num_eq(want, 127):
            return cons(xa_obj_wasm_i32_const((bits % 4294967296), acc), mc)
        else:
            return cons(xa_obj_wasm_i64_const(bits, acc), mc)
    elif al_eq(tag, sym("imm-nil")):
        return cons(xa_be_wasm_conv(126, want, xa_obj_wasm_i64_const(7, acc)), mc)
    elif al_eq(tag, sym("imm-t")):
        return cons(xa_be_wasm_conv(126, want, xa_be_wasm_load_cell("rt_val_t", acc)), mc)
    elif al_eq(tag, sym("imm-sym")):
        r = xa_be_wasm_sym_const(str(a1), mc, acc)
        return cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
    elif al_eq(tag, sym("imm-str")):
        r = xa_be_wasm_str_const(a1, mc, acc)
        return cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
    elif al_eq(tag, sym("imm-data")):
        r = xa_be_wasm_data_const(a1, boxed, fx, mc, acc)
        return cons(xa_be_wasm_conv(126, want, head(r)), tail(r))
    else:
        raise RuntimeError(("xa-be-wasm: unsupported operand " + str(op)))

# Push a list of operands converted to the given valtype list (raw immediates).
def xa_be_wasm_ops(ops, wants, fx, mc, acc):
    if (ops is None):
        return cons(acc, mc)
    elif (wants is None):
        raise RuntimeError(("xa-be-wasm: too many call arguments in " + str(fx.get("name"))))
    else:
        r = xa_be_wasm_op(head(ops), head(wants), None, fx, mc, acc)
        return xa_be_wasm_ops(tail(ops), tail(wants), fx, tail(r), head(r))

# Store the i64/f64/... value on the stack (valtype `from`) into SSA destination `name` (or its shadow slot when slot-resident).
def xa_be_wasm_set(name, from_, fx, acc):
    srm = fx.get("slot-res")
    sk = (None if (srm is None) else srm.get(name))
    if (not (sk is None)):
        ta = fx.get("ta")
        __th_1 = xa_be_wasm_conv(from_, 126, acc)
        __th_2 = xa_obj_wasm_local_set(ta, __th_1)
        __th_3 = xa_obj_wasm_local_get(fx.get("tsb"), __th_2)
        __th_4 = xa_obj_wasm_local_get(ta, __th_3)
        return xa_obj_wasm_mem(55, 3, al_wrap((8 * sk)), __th_4)
    else:
        return xa_obj_wasm_local_set(
            xa_be_wasm_loc(name, fx),
            xa_be_wasm_conv(from_, xa_be_wasm_lvt(name, fx), acc)
        )

# Sign-extend the i64 on the stack to the canonical form of a narrow integer type (no-op for 64-bit types).
def xa_be_wasm_wrap(ty, acc):
    if al_equal(ty, "i8"):
        return cons(194, acc)
    elif al_equal(ty, "i16"):
        return cons(195, acc)
    elif al_equal(ty, "i32"):
        return cons(196, acc)
    else:
        return acc

# Byte mask for zero-extending a narrow source type (nil for 64-bit types).
def xa_be_wasm_zmask(ty):
    if al_equal(ty, "i8"):
        return 255
    elif al_equal(ty, "i16"):
        return 65535
    elif al_equal(ty, "i32"):
        return 4294967295
    else:
        return None

# Byte span of one load or store of AIR memory type ty (i8/b1 1, i16 2, i32/f32 4, vec 16, else 8).
def xa_be_wasm_mem_width(ty):
    if (al_equal(ty, "i8") or al_equal(ty, "b1")):
        return 1
    elif al_equal(ty, "i16"):
        return 2
    elif (al_equal(ty, "i32") or al_equal(ty, "f32")):
        return 4
    elif al_equal(ty, "vec"):
        return 16
    else:
        return 8

# Name of the outlined bounds-check helper for access width nb, or nil.
def xa_be_wasm_chk_stub(nb):
    if al_num_eq(nb, 1):
        return "__wasm_chk1"
    elif al_num_eq(nb, 2):
        return "__wasm_chk2"
    elif al_num_eq(nb, 4):
        return "__wasm_chk4"
    elif al_num_eq(nb, 8):
        return "__wasm_chk8"
    elif al_num_eq(nb, 16):
        return "__wasm_chk16"
    else:
        return None

# Turn the i64 address on the stack into a bounds-checked i32 address for an access of nb bytes. Calls the low-index
# outlined `__wasm_chkN` helper when present, falling back to inline checking for custom widths or unit fixtures.
def xa_be_wasm_chk_addr(nb, fx, mc, acc):
    snm = xa_be_wasm_chk_stub(nb)
    info = (None if (snm is None) else xa_be_wasm_fn_info(snm, mc))
    if (not (info is None)):
        return xa_obj_wasm_call(nth(0, info), acc)
    else:
        ta = fx.get("ta")
        lim = xa_be_wasm_g_lim(nb)
        __th_1 = acc
        __th_2 = xa_obj_wasm_local_tee(ta, __th_1)
        __th_3 = xa_obj_wasm_i64_const(4096, __th_2)
        __th_4 = xa_obj_wasm_op(125, __th_3)
        __th_5 = xa_be_wasm_chk_limit(nb, lim, __th_4)
        __th_6 = xa_be_wasm_oob_br(__th_5)
        __th_7 = xa_obj_wasm_local_get(ta, __th_6)
        return xa_obj_wasm_op(167, __th_7)

# Biased form of xa-be-wasm-chk-addr: the i64 on the stack is already addr - 4096, and the checked i32 it leaves
# is that biased value, so the access adds 4096 back through its memarg offset (xa-be-wasm-moff).
def xa_be_wasm_chk_addr_b(nb, fx, mc, acc):
    ta = fx.get("ta")
    __th_1 = acc
    __th_2 = xa_obj_wasm_local_tee(ta, __th_1)
    __th_3 = xa_be_wasm_chk_limit(nb, xa_be_wasm_g_lim(nb), __th_2)
    __th_4 = xa_be_wasm_oob_br(__th_3)
    __th_5 = xa_obj_wasm_local_get(ta, __th_4)
    return xa_obj_wasm_op(167, __th_5)

# Does a load or store with offset operand off use the biased address form? Only a nonzero immediate offset folds
# the -4096 bias into its own constant for free; the access then carries memarg offset 4096.
def xa_be_wasm_bias_p(off):
    return (
        al_eq(xa_air_v_op_tag(off), sym("imm-i")) and
        al_bool((not al_num_eq(xa_air_v_op_arg1(off), 0)))
    )

# Memarg offset of a load or store addressed by xa-be-wasm-addr-b / xa-be-wasm-addrx-b with offset operand off.
def xa_be_wasm_moff(off):
    if al_truthy(xa_be_wasm_bias_p(off)):
        return 4096
    else:
        return 0

# Compare addr - 4096 (on the stack) against the nb-byte access limit, from global lim when present.
def xa_be_wasm_chk_limit(nb, lim, acc):
    if (lim is None):
        return xa_be_wasm_chk_span(nb, xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), acc))
    else:
        return xa_obj_wasm_op(86, xa_obj_wasm_global_get(lim, acc))

# Branch to the function's shared memory-fault trap block (rt_wasm_oob_trap) when the i32 on the stack is nonzero:
# a `(tbr)` placeholder that xa-obj-wasm-pp-body turns into `br_if` once the body's nesting depth is known.
def xa_be_wasm_oob_br(acc):
    return cons([sym("tbr")], acc)

# Finish the bounds compare of xa-be-wasm-chk-addr ($memlim4k is on the stack above addr - 4096): a one-byte access
# traps on (addr - 4096) >=u $memlim4k, a wider one on (addr - 4096) >u ($memlim4k - nb).
def xa_be_wasm_chk_span(nb, acc):
    if (nb <= 1):
        return xa_obj_wasm_op(90, acc)
    else:
        __th_1 = acc
        __th_2 = xa_obj_wasm_i64_const(nb, __th_1)
        __th_3 = xa_obj_wasm_op(125, __th_2)
        return xa_obj_wasm_op(86, __th_3)

# Raise the memory-fault error unless [ta, ta + n) stays inside linear memory, given that xa-be-wasm-chk-addr has just
# accepted ta and the i64 local n holds a count already known to be <= $memlim4k (so the sum cannot wrap).
def xa_be_wasm_chk_range(n, fx, mc, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_local_get(fx.get("ta"), __th_1)
    __th_3 = xa_obj_wasm_i64_const(4096, __th_2)
    __th_4 = xa_obj_wasm_op(125, __th_3)
    __th_5 = xa_obj_wasm_local_get(n, __th_4)
    __th_6 = xa_obj_wasm_op(124, __th_5)
    __th_7 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), __th_6)
    __th_8 = xa_obj_wasm_op(86, __th_7)
    return xa_be_wasm_oob_br(__th_8)

# Push the i32 address base + off (both operands, off typically immediate), checked for an nb-byte access.
def xa_be_wasm_addr(base, off, nb, fx, mc, acc):
    r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
    r1 = (
        r0
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) and al_num_eq(xa_air_v_op_arg1(off), 0))
        else (
            lambda r:
                cons(cons(124, head(r)), tail(r))
        )(xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0)))
    )
    return cons(xa_be_wasm_chk_addr(nb, fx, tail(r1), head(r1)), tail(r1))

# Fold 1..4096 into a SIMD memarg: a passing biased check proves base did not wrap and fits wasm32.
def xa_be_wasm_vmem_addr(base, off, fx, mc, acc):
    k = (xa_air_v_op_arg1(off) if al_eq(xa_air_v_op_tag(off), sym("imm-i")) else 0)
    info = xa_be_wasm_fn_info("__wasm_chk16_off", mc)
    if ((not (info is None)) and (1 <= k) and (k <= 4096)):
        r = xa_be_wasm_op(base, 126, None, fx, mc, acc)
        return [xa_obj_wasm_call(nth(0, info), xa_obj_wasm_i64_const((4096 - k), head(r))), tail(r), k]
    else:
        r = xa_be_wasm_addr(base, off, 16, fx, mc, acc)
        return [head(r), tail(r), 0]

# Load/store addressing: like xa-be-wasm-addr, but a nonzero immediate offset k is pushed as k - 4096 and checked
# biased (xa-be-wasm-chk-addr-b), saving the separate bias subtraction; pair with memarg offset xa-be-wasm-moff.
def xa_be_wasm_addr_b(base, off, nb, fx, mc, acc):
    if al_truthy(xa_be_wasm_bias_p(off)):
        r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
        return cons(
            xa_be_wasm_chk_addr_b(nb, fx, tail(r0), cons(124, xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - 4096), head(r0)))),
            tail(r0)
        )
    else:
        return xa_be_wasm_addr(base, off, nb, fx, mc, acc)

# Indexed form of xa-be-wasm-addr-b: base + idx*scale + off (a zero immediate offset adds nothing).
def xa_be_wasm_addrx_b(base, idx, scale, off, nb, fx, mc, acc):
    r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
    r1 = xa_be_wasm_op(idx, 126, None, fx, tail(r0), head(r0))
    r2 = xa_be_wasm_op(scale, 126, None, fx, tail(r1), head(r1))
    a2 = cons(124, cons(126, head(r2)))
    if al_truthy(xa_be_wasm_bias_p(off)):
        return cons(
            xa_be_wasm_chk_addr_b(nb, fx, tail(r2), cons(124, xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - 4096), a2))),
            tail(r2)
        )
    elif al_eq(xa_air_v_op_tag(off), sym("imm-i")):
        return cons(xa_be_wasm_chk_addr(nb, fx, tail(r2), a2), tail(r2))
    else:
        r3 = xa_be_wasm_op(off, 126, None, fx, tail(r2), a2)
        return cons(xa_be_wasm_chk_addr(nb, fx, tail(r3), cons(124, head(r3))), tail(r3))

# Push the i32 address base + idx*scale + off, checked for an nb-byte access (skips `* 1` and `+ 0`).
def xa_be_wasm_addrx(base, idx, scale, off, nb, fx, mc, acc):
    r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
    r1 = xa_be_wasm_op(idx, 126, None, fx, tail(r0), head(r0))
    sk = (xa_air_v_op_arg1(scale) if al_eq(xa_air_v_op_tag(scale), sym("imm-i")) else 0)
    r2 = (r1 if al_num_eq(sk, 1) else (cons(cons(134, xa_obj_wasm_i64_const(1, head(r1))), tail(r1)) if al_num_eq(sk, 2) else (cons(cons(134, xa_obj_wasm_i64_const(2, head(r1))), tail(r1)) if al_num_eq(sk, 4) else (cons(cons(134, xa_obj_wasm_i64_const(3, head(r1))), tail(r1)) if al_num_eq(sk, 8) else (
        lambda rs:
            cons(cons(126, head(rs)), tail(rs))
    )(xa_be_wasm_op(scale, 126, None, fx, tail(r1), head(r1)))))))
    a2 = cons(124, head(r2))
    r3 = (
        cons(a2, tail(r2))
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) and al_num_eq(xa_air_v_op_arg1(off), 0))
        else (
            lambda ro:
                cons(cons(124, head(ro)), tail(ro))
        )(xa_be_wasm_op(off, 126, None, fx, tail(r2), a2))
    )
    return cons(xa_be_wasm_chk_addr(nb, fx, tail(r3), head(r3)), tail(r3))

# Emit a typed load from the i32 address on the stack, leaving the value in its natural valtype.
def xa_be_wasm_load_ty(ty, acc):
    return xa_be_wasm_load_ty_o(ty, 0, acc)

# xa-be-wasm-load-ty with static memarg offset mo.
def xa_be_wasm_load_ty_o(ty, mo, acc):
    if al_equal(ty, "f64"):
        return xa_obj_wasm_mem(43, 3, mo, acc)
    elif al_equal(ty, "f32"):
        return xa_obj_wasm_mem(42, 2, mo, acc)
    elif al_equal(ty, "i32"):
        return xa_obj_wasm_mem(52, 2, mo, acc)
    elif al_equal(ty, "i16"):
        return xa_obj_wasm_mem(50, 1, mo, acc)
    elif al_equal(ty, "i8"):
        return xa_obj_wasm_mem(48, 0, mo, acc)
    elif al_equal(ty, "b1"):
        __th_1 = acc
        __th_2 = xa_obj_wasm_mem(45, 0, mo, __th_1)
        __th_3 = xa_obj_wasm_i32_const(0, __th_2)
        return xa_obj_wasm_op(71, __th_3)
    elif al_equal(ty, "vec"):
        return xa_obj_wasm_uleb(mo, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(0, cons(253, acc))))
    else:
        return xa_obj_wasm_mem(41, 3, mo, acc)

# Emit a typed store of (i32 address, value) on the stack.
def xa_be_wasm_store_ty(ty, acc):
    return xa_be_wasm_store_ty_o(ty, 0, acc)

# xa-be-wasm-store-ty with static memarg offset mo.
def xa_be_wasm_store_ty_o(ty, mo, acc):
    if al_equal(ty, "f64"):
        return xa_obj_wasm_mem(57, 3, mo, acc)
    elif al_equal(ty, "f32"):
        return xa_obj_wasm_mem(56, 2, mo, acc)
    elif al_equal(ty, "i32"):
        return xa_obj_wasm_mem(62, 2, mo, acc)
    elif al_equal(ty, "i16"):
        return xa_obj_wasm_mem(61, 1, mo, acc)
    elif al_equal(ty, "i8"):
        return xa_obj_wasm_mem(60, 0, mo, acc)
    elif al_equal(ty, "b1"):
        return xa_obj_wasm_mem(58, 0, mo, acc)
    elif al_equal(ty, "vec"):
        return xa_obj_wasm_uleb(mo, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(11, cons(253, acc))))
    else:
        return xa_obj_wasm_mem(55, 3, mo, acc)

# Valtype produced by xa-be-wasm-load-ty for an AIR memory type.
def xa_be_wasm_mem_vt(ty):
    if al_equal(ty, "f64"):
        return 124
    elif al_equal(ty, "f32"):
        return 125
    elif al_equal(ty, "b1"):
        return 127
    elif al_equal(ty, "vec"):
        return 123
    else:
        return 126

# Extract the AIR type name of an (imm-type T) first operand, or nil.
def xa_be_wasm_imm_type(args):
    if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))):
        return xa_be_wasm_tyname(xa_air_v_op_arg1(head(args)))
    else:
        return None

# Look up a callable function's record (idx param-air-types ret-air-types var-results-p) by AIR name.
def xa_be_wasm_fn_info(name, mc):
    return mc.get("fns").get(name)

# Allocate (or reuse) the table slot of the closure thunk for function `name`, returning (slot . mc).
def xa_be_wasm_thunk_slot(name, mc):
    hit = mc.get("thunks").get(name)
    if (not (hit is None)):
        return cons(hit, mc)
    elif (xa_be_wasm_fn_info(name, mc) is None):
        raise RuntimeError(("xa-be-wasm: address of unknown function " + str(name)))
    else:
        k = al_wrap((mc.get("nthunk") + 1))
        return cons(
            k,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_be_wasm_mput("thunk-ord", cons(name, mc.get("thunk-ord")), __th_3)
                            )(xa_be_wasm_mput("thunks", map_put(mc.get("thunks"), name, k), __th_2))
                    )(xa_be_wasm_mput("nthunk", k, __th_1))
            )(mc)
        )

# Resolve a code label (xfn_N / runtime routine label) to its AIR function name, or nil for data labels.
def xa_be_wasm_code_lbl_name(lbl, mc):
    nm = mc.get("lbl2name").get(lbl)
    if (not (nm is None)):
        return nm
    elif (not (xa_be_wasm_fn_info(lbl, mc) is None)):
        return lbl
    else:
        return None

# Spill the given val names to their shadow slots (skipping slot-resident vals, already written on definition).
def xa_be_wasm_spill(names, fx, acc):
    if (names is None):
        return acc
    else:
        nm = head(names)
        srm = fx.get("slot-res")
        if ((not (srm is None)) and (not (srm.get(nm) is None))):
            return xa_be_wasm_spill(tail(names), fx, acc)
        else:
            k = fx.get("slots").get(nm)
            return xa_be_wasm_spill(tail(names), fx, (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_obj_wasm_mem(55, 3, al_wrap((8 * k)), __th_3)
                            )(xa_obj_wasm_local_get(xa_be_wasm_loc(nm, fx), __th_2))
                    )(xa_obj_wasm_local_get(fx.get("tsb"), __th_1))
            )(acc))

# Reload the given val names from their shadow slots (skipping slot-resident vals, always read directly from their slot).
def xa_be_wasm_reload(names, fx, acc):
    if (names is None):
        return acc
    else:
        nm = head(names)
        srm = fx.get("slot-res")
        if ((not (srm is None)) and (not (srm.get(nm) is None))):
            return xa_be_wasm_reload(tail(names), fx, acc)
        else:
            k = fx.get("slots").get(nm)
            return xa_be_wasm_reload(tail(names), fx, (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_obj_wasm_local_set(xa_be_wasm_loc(nm, fx), __th_3)
                            )(xa_obj_wasm_mem(41, 3, al_wrap((8 * k)), __th_2))
                    )(xa_obj_wasm_local_get(fx.get("tsb"), __th_1))
            )(acc))

# True when at least one name in `names` is NOT slot-resident (needs local spill/reload around a safepoint).
def xa_be_wasm_any_local_val_p(names, fx):
    srm = fx.get("slot-res")
    return xa_be_wasm_any_local_val_loop(names, srm)

# Tail-recursive check of xa-be-wasm-any-local-val-p.
def xa_be_wasm_any_local_val_loop(names, srm):
    if (names is None):
        return None
    elif ((srm is None) or (srm.get(head(names)) is None)):
        return True
    else:
        return xa_be_wasm_any_local_val_loop(tail(names), srm)

# Val names live across the safepoint at (bi, ii).
def xa_be_wasm_across(bi, ii, fx):
    return fx.get("across").get(al_wrap((al_wrap((bi * 100000)) + ii)))

# The names of xs to spill at safepoint (bi, ii): those whose slot does not already hold their current local value
# on every path there (xa-be-wasm-ssync-skip), in order.
def xa_be_wasm_unsynced(bi, ii, xs, fx):
    sk = fx.get("ssync").get(al_wrap((al_wrap((bi * 100000)) + ii)))
    if (sk is None):
        return xs
    else:
        return xa_be_wasm_ssync_drop(xs, sk, None)

# Names of xs that set map sk does not hold, in order.
def xa_be_wasm_ssync_drop(xs, sk, acc):
    if (xs is None):
        return reverse(acc)
    elif (sk.get(head(xs)) is None):
        return xa_be_wasm_ssync_drop(tail(xs), sk, cons(head(xs), acc))
    else:
        return xa_be_wasm_ssync_drop(tail(xs), sk, acc)

# Store each operand (as an i64 word) into consecutive stage slots starting at frame slot K.
def xa_be_wasm_stage(args, j, fx, mc, acc):
    if (args is None):
        return cons(acc, mc)
    else:
        a0 = xa_obj_wasm_local_get(fx.get("tsb"), acc)
        r = xa_be_wasm_op(head(args), 126, None, fx, mc, a0)
        a1 = xa_obj_wasm_mem(55, 3, al_wrap((8 * al_wrap((fx.get("K") + j)))), head(r))
        return xa_be_wasm_stage(tail(args), al_wrap((j + 1)), fx, tail(r), a1)

# Push the i32 argv pointer of the stage area.
def xa_be_wasm_argv32(fx, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1)
    __th_3 = xa_obj_wasm_i32_const(al_wrap((8 * fx.get("K"))), __th_2)
    return xa_obj_wasm_op(106, __th_3)

# Clear expired stage roots after their consumer returns, without disturbing the primary result.
def xa_be_wasm_clear_stage(n, fx, acc):
    if (n <= 0):
        return acc
    else:
        __th_1 = acc
        __th_2 = xa_be_wasm_argv32(fx, __th_1)
        __th_3 = xa_obj_wasm_i32_const(0, __th_2)
        __th_4 = xa_obj_wasm_i32_const(al_wrap((n * 8)), __th_3)
        return xa_obj_wasm_memory_fill(__th_4)

# Store received results: primary (valtype pvt, or none) into dst 0, extras from $mv globals.
def xa_be_wasm_recv(dsts, pvt, fixed_n, fx, acc):
    if (dsts is None):
        if (pvt is None):
            return acc
        else:
            return xa_obj_wasm_drop(acc)
    else:
        a0 = (
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_i64_const(7, acc))
            if (pvt is None)
            else xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), pvt, fx, acc)
        )
        return xa_be_wasm_recv_extra(tail(dsts), 1, fixed_n, fx, a0)

# Receive extra results k.. from $mv_k (guarded by $mvn unless the callee has a fixed result count > k).
def xa_be_wasm_recv_extra(dsts, k, fixed_n, fx, acc):
    if ((dsts is None) or (k > 7)):
        return acc
    else:
        nm = xa_air_v_dst_name(head(dsts))
        a1 = (
            xa_obj_wasm_global_get(xa_be_wasm_g_mv(k), acc)
            if ((not (fixed_n is None)) and (fixed_n > k))
            else (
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
                                                                    (lambda __th_8: xa_obj_wasm_end(__th_8))(xa_obj_wasm_i64_const(7, __th_7))
                                                            )(xa_obj_wasm_else(__th_6))
                                                    )(xa_obj_wasm_global_get(xa_be_wasm_g_mv(k), __th_5))
                                            )(xa_obj_wasm_if(126, __th_4))
                                    )(xa_obj_wasm_op(74, __th_3))
                            )(xa_obj_wasm_i32_const(k, __th_2))
                    )(xa_obj_wasm_global_get(xa_be_wasm_g_mvn(), __th_1))
            )(acc)
        )
        return xa_be_wasm_recv_extra(tail(dsts), al_wrap((k + 1)), fixed_n, fx, xa_be_wasm_set(nm, 126, fx, a1))

# Require explicit, fixed-arity returns; tail forwarding still uses the legacy result ABI.
def xa_be_wasm_native_rets_p(blks, i, n):
    if (i >= xa_air_v_nblks(blks)):
        return True
    else:
        tm = xa_air_blk_term(xa_air_v_blk_at(blks, i))
        op = str(xa_air_term_op(tm))
        return (
            xa_be_wasm_native_rets_p(blks, al_wrap((i + 1)), n)
            if al_truthy((al_bool(al_num_eq(n, xa_list_len(xa_air_term_args(tm)))) if al_equal(op, "ret") else (
                al_equal(op, "br") or
                (
                    al_equal(op, "jump") or
                    (al_equal(op, "switch") or (al_equal(op, "trap") or al_equal(op, "unreachable")))
                )
            )))
            else None
        )

# Plan stack pops in reverse order; also collect destinations that need nil padding.
def xa_be_wasm_native_pops(vts, ds, acc):
    if (vts is None):
        return cons(acc, ds)
    else:
        return xa_be_wasm_native_pops(tail(vts), (None if (ds is None) else tail(ds)), cons([head(vts), (None if (ds is None) else xa_air_v_dst_name(head(ds)))], acc))

# Consume native results before any safepoint, rooting tagged results exactly as for single-result calls.
def xa_be_wasm_native_recv(pops, fx, acc):
    if (pops is None):
        return acc
    else:
        p = head(pops)
        return xa_be_wasm_native_recv(tail(pops), fx, (xa_obj_wasm_drop(acc) if (nth(1, p) is None) else xa_be_wasm_set(nth(1, p), head(p), fx, acc)))

# Pad missing fixed results without reading or mutating the legacy multiple-value state.
def xa_be_wasm_native_pad(ds, k, fx, acc):
    if ((ds is None) or (k > 7)):
        return acc
    else:
        return xa_be_wasm_native_pad(tail(ds), al_wrap((k + 1)), fx, xa_be_wasm_set(xa_air_v_dst_name(head(ds)), 126, fx, xa_obj_wasm_i64_const(7, acc)))

# Stash typed extra results into the legacy globals, leaving the primary result on the stack.
def xa_be_wasm_native_to_mv(vts, k, acc):
    if (k <= 0):
        return acc
    else:
        return xa_be_wasm_native_to_mv(tail(vts), al_wrap((k - 1)), xa_obj_wasm_global_set(xa_be_wasm_g_mv(k), xa_be_wasm_conv(head(vts), 126, acc)))

# Bridge native results at legacy tail calls, closure thunks, and generated entry points.
def xa_be_wasm_call_legacy(info, acc):
    if (not al_truthy(nth(4, info))):
        return acc
    else:
        vts = xa_be_wasm_info_rvts(info)
        n = xa_list_len(vts)
        __th_1 = acc
        __th_2 = xa_be_wasm_native_to_mv(reverse(vts), al_wrap((n - 1)), __th_1)
        __th_3 = xa_obj_wasm_i32_const(n, __th_2)
        return xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), __th_3)

# Actual Wasm result vector of a callable, including all fixed native results when enabled.
def xa_be_wasm_info_rvts(info):
    if al_truthy(nth(4, info)):
        return xa_be_wasm_tys_to_vts(nth(2, info), None)
    else:
        return xa_be_wasm_res_vts(nth(2, info))

# Wasm param valtypes of a callable record.
def xa_be_wasm_info_pvts(info):
    return xa_be_wasm_tys_to_vts(nth(1, info), None)

# Map a list of AIR types to valtypes.
def xa_be_wasm_tys_to_vts(tys, acc):
    if (tys is None):
        return reverse(acc)
    else:
        return xa_be_wasm_tys_to_vts(tail(tys), cons(xa_be_wasm_vt(head(tys)), acc))

# Wasm primary result valtype of a callable record (nil when void).
def xa_be_wasm_info_rvt(info):
    rs = nth(2, info)
    if (rs is None):
        return None
    else:
        return xa_be_wasm_vt(head(rs))

# Fixed result count of a callable record (nil when var-results).
def xa_be_wasm_info_nres(info):
    if al_truthy(nth(3, info)):
        return None
    else:
        return xa_list_len(nth(2, info))

# Is runtime routine `nm` called with the variadic (argc, argv) ABI?
def xa_be_wasm_variadic_p(nm, mc):
    info = xa_be_wasm_fn_info(nm, mc)
    return (
        (
            al_bool(al_num_eq(xa_list_len(nth(1, info)), 2))
            if al_truthy(xa_be_a64_rt_variadic_p(nm))
            else None
        )
        if (not (info is None))
        else None
    )

# Emit a non-tail call to callable `nm` with operands `cargs` (variadic runtime ABI staged in frame slots).
# Leaves the primary result on the stack; returns (acc mc pvt info).
def xa_be_wasm_emit_call_core(nm, cargs, fx, mc, acc):
    info = xa_be_wasm_fn_info(nm, mc)
    if (info is None):
        raise RuntimeError(("unsupported on wasm32: call to unknown function " + str(nm)))
    elif al_truthy(xa_be_wasm_variadic_p(nm, mc)):
        r = xa_be_wasm_stage(cargs, 0, fx, mc, acc)
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (lambda __th_4: xa_obj_wasm_call(nth(0, info), __th_4))(xa_obj_wasm_op(173, __th_3))
                        )(xa_be_wasm_argv32(fx, __th_2))
                )(xa_obj_wasm_i64_const(xa_list_len(cargs), __th_1))
        )(head(r))
        return [xa_be_wasm_clear_stage(xa_list_len(cargs), fx, a1), tail(r), xa_be_wasm_info_rvt(info), info]
    else:
        pv = xa_be_wasm_info_pvts(info)
        _ = (
            raise_err(("xa-be-wasm: arity mismatch calling " + (str(nm) + (" from " + str(fx.get("name"))))))
            if (not al_num_eq(xa_list_len(pv), xa_list_len(cargs)))
            else True
        )
        r = xa_be_wasm_ops(cargs, pv, fx, mc, acc)
        return [xa_obj_wasm_call(nth(0, info), head(r)), tail(r), xa_be_wasm_info_rvt(info), info]

# Lower call / call.u / call.rt: inline hot writable/nursery probes when eligible, else spill, call, receive, reload.
def xa_be_wasm_emit_call(ins, bi, ii, fx, mc, acc):
    inl = xa_be_wasm_emit_call_inline(ins, bi, fx, mc, acc)
    if (not (inl is None)):
        return inl
    else:
        args = xa_air_inst_args(ins)
        nm = xa_air_v_callee_name(args)
        sp = xa_be_wasm_safepoint_p(ins, mc.get("nogc"))
        xs = (xa_be_wasm_across(bi, ii, fx) if al_truthy(sp) else None)
        a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc)
        cr = xa_be_wasm_emit_call_core(nm, tail(args), fx, mc, a0)
        info = nth(3, cr)
        ds = xa_air_inst_dsts(ins)
        a1 = (
            (
                lambda p:
                    xa_be_wasm_native_pad(tail(p), xa_be_wasm_info_nres(info), fx, xa_be_wasm_native_recv(head(p), fx, nth(0, cr)))
            )(xa_be_wasm_native_pops(xa_be_wasm_info_rvts(info), ds, None))
            if al_truthy(nth(4, info))
            else xa_be_wasm_recv(ds, nth(2, cr), xa_be_wasm_info_nres(info), fx, nth(0, cr))
        )
        return cons(xa_be_wasm_reload(xs, fx, a1), nth(1, cr))

# Push the closure-call operands (env, argv, argc, table index) for closure operand `clo` with staged args.
def xa_be_wasm_clo_callee(clo, argc, tail_p, fx, mc, acc):
    r = xa_be_wasm_op(clo, 126, None, fx, mc, acc)
    ta = fx.get("ta")
    a1 = xa_be_wasm_asm(
        head(r),
        ltee(ta),
        i64(7),
        op(131),
        i64(4),
        op(82),
        if_(64),
        call(nth(0, xa_be_wasm_fn_info("rt_err_notfn", mc))),
        unreach(),
        end(),
        lget(ta),
        xa_be_wasm_clo_argv(tail_p, fx),
        i32(argc),
        xa_be_wasm_load_clo_index(ta, fx, mc)
    )
    return cons(a1, tail(r))

# Tail calls use a dedicated handoff buffer; ordinary calls retain their counted shadow frame.
def xa_be_wasm_clo_argv(tail_p, fx, acc):
    if al_truthy(tail_p):
        return xa_be_wasm_addr32("rt_wasm_tail_argv", 0, acc)
    else:
        return xa_be_wasm_argv32(fx, acc)

# Lower call.clo / h.mv.call through the uniform closure signature.
def xa_be_wasm_emit_call_clo(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    cargs = tail(args)
    xs = xa_be_wasm_across(bi, ii, fx)
    a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc)
    r1 = xa_be_wasm_stage(cargs, 0, fx, mc, a0)
    r2 = xa_be_wasm_clo_callee(head(args), xa_list_len(cargs), None, fx, tail(r1), head(r1))
    a3 = xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), head(r2))
    a4 = xa_be_wasm_recv(xa_air_inst_dsts(ins), 126, None, fx, xa_be_wasm_clear_stage(xa_list_len(cargs), fx, a3))
    return cons(xa_be_wasm_reload(xs, fx, a4), tail(r2))

# Lower l.alloc: outlined bump fast path via `__wasm_alloc_hdr` (empty live-set) or `__wasm_try_alloc`, storing hdr.
def xa_be_wasm_emit_alloc(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    op_n = nth(0, args)
    op_h = nth(1, args)
    xs = xa_be_wasm_across(bi, ii, fx)
    ta = fx.get("ta")
    tb = fx.get("tb")
    imm_p = xa_be_wasm_alloc_imm_p(op_n)
    try_info = xa_be_wasm_fn_info("__wasm_try_alloc", mc)
    hdr_info = xa_be_wasm_fn_info("__wasm_alloc_hdr", mc)
    slow_idx = nth(0, xa_be_wasm_fn_info("rt_alloc_slow", mc))
    if (al_truthy(imm_p) and
        al_eq(xa_air_v_op_tag(op_h), sym("imm-i")) and
        (not al_truthy(xa_be_wasm_any_local_val_p(xs, fx))) and
        (not (hdr_info is None))):
        sz = xa_be_wasm_align(xa_air_v_op_arg1(op_n), 8)
        r1 = xa_be_wasm_op(op_h, 126, None, fx, mc, xa_obj_wasm_i64_const(sz, acc))
        return cons(
            xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 126, fx, xa_obj_wasm_call(nth(0, hdr_info), head(r1))),
            tail(r1)
        )
    else:
        r0 = (
            (
                lambda sz:
                    (
                        cons(
                            xa_be_wasm_asm(
                                acc,
                                i64(sz),
                                call(nth(0, try_info)),
                                ltee(tb),
                                op(80),
                                if_(64),
                                xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx),
                                i64(sz),
                                call(slow_idx),
                                lset(tb),
                                xa_be_wasm_reload(xs, fx),
                                end(),
                                lget(tb)
                            ),
                            mc
                        )
                        if (not (try_info is None))
                        else cons(
                            xa_be_wasm_asm(
                                acc,
                                gget(xa_be_wasm_g_hp()),
                                i64(sz),
                                op(124),
                                ltee(ta),
                                gget(xa_be_wasm_g_hl()),
                                op(88),
                                gget(xa_be_wasm_g_gc_stress()),
                                op(69),
                                op(113),
                                if_(126),
                                gget(xa_be_wasm_g_hp()),
                                lget(ta),
                                gset(xa_be_wasm_g_hp()),
                                else_(),
                                xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx),
                                i64(sz),
                                call(slow_idx),
                                xa_be_wasm_reload(xs, fx),
                                end()
                            ),
                            mc
                        )
                    )
            )(xa_be_wasm_align(xa_air_v_op_arg1(op_n), 8))
            if al_truthy(imm_p)
            else (
                lambda a1:
                    (
                        lambda r:
                            cons(
                                xa_be_wasm_reload(xs, fx, xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_alloc", mc)), head(r))),
                                tail(r)
                            )
                    )(xa_be_wasm_op(op_n, 126, None, fx, mc, a1))
            )(xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc))
        )
        a2 = xa_be_wasm_asm(head(r0), ltee(tb), op(167))
        r3 = xa_be_wasm_op(op_h, 126, None, fx, tail(r0), a2)
        a4 = xa_be_wasm_asm(head(r3), mem(55, 3, 0), lget(tb))
        return cons(xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 126, fx, a4), tail(r3))

# Lower l.alloc.fill N HDR v: allocate through rt_alloc, store the header, then fill and barrier via rt_wasm_alloc_fill.
def xa_be_wasm_emit_alloc_fill(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    op_n = nth(0, args)
    op_h = nth(1, args)
    op_v = nth(2, args)
    xs = xa_be_wasm_across(bi, ii, fx)
    tb = fx.get("tb")
    vfill = (
        xa_be_wasm_val_p(xa_air_v_op_arg1(op_v), fx.get("lvtbl"))
        if al_eq(xa_air_v_op_tag(op_v), sym("var"))
        else None
    )
    wbs = (
        16
        if (al_eq(xa_air_v_op_tag(op_h), sym("imm-i")) and al_num_eq((xa_air_v_op_arg1(op_h) % 256), 104))
        else 8
    )
    a1 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc)
    r1 = xa_be_wasm_op(op_n, 126, None, fx, mc, a1)
    a2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_obj_wasm_op(167, __th_4))(xa_obj_wasm_local_tee(tb, __th_3))
                    )(xa_be_wasm_reload(xs, fx, __th_2))
            )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_alloc", mc)), __th_1))
    )(head(r1))
    r2 = xa_be_wasm_op(op_h, 126, None, fx, tail(r1), a2)
    a3 = xa_obj_wasm_local_get(tb, xa_obj_wasm_mem(55, 3, 0, head(r2)))
    r3 = xa_be_wasm_op(op_n, 126, None, fx, tail(r2), a3)
    r4 = xa_be_wasm_op(op_v, 126, vfill, fx, tail(r3), head(r3))
    a5 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_obj_wasm_local_get(tb, __th_4)
                            )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_alloc_fill", tail(r4))), __th_3))
                    )(xa_obj_wasm_i64_const((1 if al_truthy(vfill) else 0), __th_2))
            )(xa_obj_wasm_i64_const(wbs, __th_1))
    )(head(r4))
    return cons(xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 126, fx, a5), tail(r4))

# Lower h.clo.new: static closure for capture-free functions, else rt_alloc_clo + capture stores with barriers.
def xa_be_wasm_emit_clo_new(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    fname = xa_air_v_callee_name(args)
    envs = tail(args)
    dname = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    if (envs is None):
        clbl = xa_be_a64_clo_lbl(fname, fx.get("flm"))
        if (clbl is None):
            raise RuntimeError(("unsupported on wasm32: unknown builtin closure " + str(fname)))
        else:
            return cons(xa_be_wasm_set(dname, 126, fx, xa_be_wasm_addr64(clbl, 4, acc)), mc)
    else:
        nenv = xa_list_len(envs)
        h = fx.get("flm").get(fname)
        arity = (0 if (h is None) else nth(2, h))
        tnm = (
            fname
            if ((not (xa_be_wasm_fn_info(fname, mc) is None)) or (h is None))
            else xa_be_wasm_code_lbl_name(nth(0, h), mc)
        )
        tfnm = (fname if (tnm is None) else tnm)
        xs = xa_be_wasm_across(bi, ii, fx)
        tb = fx.get("tb")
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
                                                                (lambda __th_8: xa_obj_wasm_local_set(tb, __th_8))(xa_be_wasm_reload(xs, fx, __th_7))
                                                        )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_alloc_clo", mc)), __th_6))
                                                )(xa_obj_wasm_i64_const(7, __th_5))
                                        )(xa_obj_wasm_i64_const(nenv, __th_4))
                                )(xa_obj_wasm_i64_const(arity, __th_3))
                        )(cons([sym("tslot"), tfnm], __th_2))
                )(xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, __th_1))
        )(acc)
        r = xa_be_wasm_clo_fill(envs, 0, fx, mc, a1)
        return cons(xa_be_wasm_set(dname, 126, fx, xa_obj_wasm_local_get(tb, head(r))), tail(r))

# Store closure captures at tagged offset 36+8i through `rt_rem_slot` (which stores and records 2-gen/arena barriers).
def xa_be_wasm_clo_fill(envs, i, fx, mc, acc):
    if (envs is None):
        return cons(acc, mc)
    else:
        tb = fx.get("tb")
        off = al_wrap((36 + al_wrap((8 * i))))
        a0 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_obj_wasm_op(124, __th_3))(xa_obj_wasm_i64_const(off, __th_2))
                )(xa_obj_wasm_local_get(tb, __th_1))
        )(acc)
        r = xa_be_wasm_op(head(envs), 126, None, fx, mc, a0)
        a2 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_rem_slot", mc)), head(r))
        return xa_be_wasm_clo_fill(tail(envs), al_wrap((i + 1)), fx, tail(r), a2)

# Push both operands of a binary op converted to valtype vt.
def xa_be_wasm_op2(args, vt, fx, mc, acc):
    r0 = xa_be_wasm_op(nth(0, args), vt, None, fx, mc, acc)
    return xa_be_wasm_op(nth(1, args), vt, None, fx, tail(r0), head(r0))

# Lower a two-operand integer ALU op (delegates to `xa-be-wasm-push-alu` for `& 0xffffffff` and `+/- 0` peepholes).
def xa_be_wasm_alu(ins, op64, op32, fx, mc, acc):
    dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    r = xa_be_wasm_push_alu(ins, op64, op32, fx, mc, acc)
    return cons(xa_be_wasm_set(dn, nth(2, r), fx, nth(0, r)), nth(1, r))

# Operand valtype used for an integer compare (i32 when an operand is a b1 value).
def xa_be_wasm_cmp_vt(args, fx):
    a = nth(0, args)
    b = nth(1, args)
    if ((al_eq(xa_air_v_op_tag(a), sym("var")) and
            al_num_eq(xa_be_wasm_lvt(xa_air_v_op_arg1(a), fx), 127)) or
        (al_eq(xa_air_v_op_tag(b), sym("var")) and
            al_num_eq(xa_be_wasm_lvt(xa_air_v_op_arg1(b), fx), 127))):
        return 127
    else:
        return 126

# Lower an integer compare producing b1 (uses `xa-be-wasm-push-cmp` for 1-byte `i64.eqz`/`i32.eqz`).
def xa_be_wasm_cmp(ins, op64, op32, fx, mc, acc):
    r = xa_be_wasm_push_cmp(str(xa_air_inst_op(ins)), xa_air_inst_args(ins), None, fx, mc, acc)
    dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    return cons(xa_be_wasm_set(dn, 127, fx, head(r)), tail(r))

# Lower l.shl/l.shr/l.sar with the AArch64 kit's narrow-type semantics (pre-extend for right shifts, re-wrap).
def xa_be_wasm_shift(ins, kind, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
    r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc)
    zm = xa_be_wasm_zmask(dt)
    a1 = (cons(131, xa_obj_wasm_i64_const(zm, head(r0))) if (al_equal(kind, "shr") and (not (zm is None))) else head(r0))
    r1 = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a1)
    opc = (134 if al_equal(kind, "shl") else (136 if al_equal(kind, "shr") else 135))
    return cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_be_wasm_wrap(dt, cons(opc, head(r1)))),
        tail(r1)
    )

# Detect signed overflow by shifting the wrapped product back, avoiding division for positive powers of two.
def xa_be_wasm_mul_pow2_ovf(ins, k, fx, mc, acc):
    r = xa_be_wasm_op(head(xa_air_inst_args(ins)), 126, None, fx, mc, acc)
    ds = xa_air_inst_dsts(ins)
    x = fx.get("ta")
    p = fx.get("tc")
    a = xa_be_wasm_asm(head(r), ltee(x), i64(k), op(134), ltee(p), i64(k), op(135), lget(x), op(82))
    a1 = (
        xa_obj_wasm_drop(a)
        if (tail(ds) is None)
        else xa_be_wasm_set(xa_air_v_dst_name(nth(1, ds)), 127, fx, a)
    )
    return cons(xa_be_wasm_set(xa_air_v_dst_name(head(ds)), 126, fx, xa_obj_wasm_local_get(p, a1)), tail(r))

# Avoid the generic multiply/divide overflow check for hot fixnum boxing and other constant shifts.
def xa_be_wasm_mul_ovf(ins, fx, mc, acc):
    b = nth(1, xa_air_inst_args(ins))
    k = (
        xa_air_opt_u64_pow2_exp(xa_air_v_op_arg1(b))
        if al_eq(xa_air_v_op_tag(b), sym("imm-i"))
        else -1
    )
    if ((k > 0) and (k < 63)):
        return xa_be_wasm_mul_pow2_ovf(ins, k, fx, mc, acc)
    else:
        return xa_be_wasm_ovf(ins, "mul", fx, mc, acc)

# Lower overflow-checked and carry ops producing (result, flag).
def xa_be_wasm_ovf(ins, kind, fx, mc, acc):
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    rn = xa_air_v_dst_name(nth(0, dsts))
    fn0 = (xa_air_v_dst_name(nth(1, dsts)) if (xa_list_len(dsts) >= 2) else None)
    ta = fx.get("ta")
    tb = fx.get("tb")
    tc = fx.get("tc")
    r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc)
    a0 = xa_obj_wasm_local_set(ta, head(r0))
    r1 = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a0)
    a1 = xa_obj_wasm_local_set(tb, head(r1))
    a2 = xa_be_wasm_str_case(
        kind,
        "add"(
            xa_be_wasm_asm(
                a1,
                lget(ta),
                lget(tb),
                op(124),
                ltee(tc),
                lget(ta),
                op(133),
                lget(tc),
                lget(tb),
                op(133),
                op(131),
                i64(0),
                op(83)
            )
        ),
        "sub"(
            xa_be_wasm_asm(
                a1,
                lget(ta),
                lget(tb),
                op(125),
                lset(tc),
                lget(ta),
                lget(tb),
                op(133),
                lget(ta),
                lget(tc),
                op(133),
                op(131),
                i64(0),
                op(83)
            )
        ),
        "addc"(xa_be_wasm_asm(a1, lget(ta), lget(tb), op(124), ltee(tc), lget(ta), op(84))),
        "subc"(xa_be_wasm_asm(a1, lget(ta), lget(tb), op(125), lset(tc), lget(ta), lget(tb), op(84))),
        else_(
            xa_be_wasm_asm(
                a1,
                lget(ta),
                lget(tb),
                op(126),
                lset(tc),
                lget(ta),
                op(80),
                if_(127),
                i32(0),
                else_(),
                lget(ta),
                i64(-1),
                op(81),
                if_(127),
                lget(tb),
                i64(-9223372036854775808),
                op(81),
                else_(),
                lget(tc),
                lget(ta),
                op(127),
                lget(tb),
                op(82),
                end(),
                end()
            )
        )
    )
    a3 = (xa_obj_wasm_drop(a2) if (fn0 is None) else xa_be_wasm_set(fn0, 127, fx, a2))
    a4 = xa_be_wasm_set(rn, 126, fx, xa_obj_wasm_local_get(tc, a3))
    return cons(a4, tail(r1))

# Lower l.sdiv/l.udiv/l.srem/l.urem via compact constant-divisor fast path or outlined stubs.
def xa_be_wasm_divrem(ins, kind, fx, mc, acc):
    return xa_be_wasm_divrem_diet(ins, kind, fx, mc, acc)

# Inline fallback for l.sdiv/l.udiv/l.srem/l.urem when outlined stubs are absent (unit fixtures).
def xa_be_wasm_divrem_fallback(ins, kind, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
    zm = xa_be_wasm_zmask(dt)
    unsigned = (al_equal(kind, "udiv") or al_equal(kind, "urem"))
    ta = fx.get("ta")
    tb = fx.get("tb")
    r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc)
    a0 = xa_obj_wasm_local_set(ta, xa_be_wasm_divrem_norm(unsigned, dt, zm, head(r0)))
    r1 = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a0)
    a1 = xa_obj_wasm_local_set(tb, xa_be_wasm_divrem_norm(unsigned, dt, zm, head(r1)))
    a2 = xa_be_wasm_asm(
        a1,
        lget(tb),
        op(80),
        if_(64),
        call(nth(0, xa_be_wasm_fn_info("rt_div_zero", mc))),
        unreach(),
        end()
    )
    a3 = xa_be_wasm_str_case(
        kind,
        "udiv"(xa_be_wasm_asm(a2, lget(ta), lget(tb), op(128))),
        "urem"(xa_be_wasm_asm(a2, lget(ta), lget(tb), op(130))),
        else_(
            xa_be_wasm_asm(
                a2,
                lget(tb),
                i64(-1),
                op(81),
                if_(126),
                i64(0),
                lget(ta),
                op(125),
                xa_be_wasm_sdiv_m1_fix(kind),
                else_(),
                lget(ta),
                lget(tb),
                op((127 if al_equal(kind, "sdiv") else 129)),
                end()
            )
        )
    )
    return cons(xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_be_wasm_wrap(dt, a3)), tail(r1))

# For srem by -1 the result is 0: replace the negation result with 0 (sdiv keeps 0 - a, wrapping MIN).
def xa_be_wasm_sdiv_m1_fix(kind, acc):
    if al_equal(kind, "srem"):
        return xa_obj_wasm_i64_const(0, xa_obj_wasm_drop(acc))
    else:
        return acc

# Lower a float binary op on f64 or f32 by destination type.
def xa_be_wasm_fbin(ins, o64, o32, fx, mc, acc):
    d = head(xa_air_inst_dsts(ins))
    f32p = al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(d)), "f32")
    vt = (125 if al_truthy(f32p) else 124)
    r = xa_be_wasm_op2(xa_air_inst_args(ins), vt, fx, mc, acc)
    return cons(
        xa_be_wasm_set(xa_air_v_dst_name(d), vt, fx, cons((o32 if al_truthy(f32p) else o64), head(r))),
        tail(r)
    )

# Lower l.fmin / l.fmax (exact `(a < b) ? a : b` / `(a > b) ? a : b`) as `select a b (f64.lt|f64.gt a b)`: the
# ordered compare is false on NaN, so NaN and equal (signed-zero) operands pick `b` as on x86-64 and AArch64 (never
# the NaN-propagating, zero-ordering `f64.min` / `f64.max`).
def xa_be_wasm_fminmax(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    tf = fx.get("tf")
    tf2 = fx.get("tf2")
    r0 = xa_be_wasm_op(nth(0, args), 124, None, fx, mc, acc)
    a0 = xa_obj_wasm_local_set(tf, head(r0))
    r1 = xa_be_wasm_op(nth(1, args), 124, None, fx, tail(r0), a0)
    a1 = xa_obj_wasm_local_set(tf2, head(r1))
    ab = xa_obj_wasm_local_get(tf2, xa_obj_wasm_local_get(tf, a1))
    cmp = cons(
        (99 if al_equal(str(xa_air_inst_op(ins)), "l.fmin") else 100),
        xa_obj_wasm_local_get(tf2, xa_obj_wasm_local_get(tf, ab))
    )
    return cons(xa_be_wasm_set(xa_air_v_dst_name(d), 124, fx, xa_obj_wasm_select(cmp)), tail(r1))

# Lower l.fcmp (pred a b) producing b1 (delegates to stack-direct `xa-be-wasm-fcmp-diet`).
def xa_be_wasm_fcmp(ins, fx, mc, acc):
    return xa_be_wasm_fcmp_diet(ins, fx, mc, acc)

# AIR type name of an operand (vars from the value table, immediates by tag).
def xa_be_wasm_opty(op, fx):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_be_wasm_vty(xa_air_v_op_arg1(op), fx.get("valtbl"))
    else:
        return xa_be_wasm_tyname(xa_air_v_op_type(op, None))

# Lower a plain move-like op (val.bits, ptr<->i64, refine, fix.word with tag0) into the destination.
def xa_be_wasm_move(ins, fx, mc, acc):
    d = head(xa_air_inst_dsts(ins))
    dn = xa_air_v_dst_name(d)
    vt = xa_be_wasm_lvt(dn, fx)
    r = xa_be_wasm_op(head(xa_air_inst_args(ins)), vt, None, fx, mc, acc)
    return cons(xa_be_wasm_set(dn, vt, fx, head(r)), tail(r))

# Name of the specialized 1-arg 64-bit load helper for constant offset `k`, or nil.
def xa_be_wasm_ld64_off_stub(k):
    if al_num_eq(k, 0):
        return "__wasm_ld64"
    elif al_num_eq(k, -5):
        return "__wasm_ld64_m5"
    elif al_num_eq(k, 3):
        return "__wasm_ld64_3"
    elif al_num_eq(k, 6):
        return "__wasm_ld64_6"
    elif al_num_eq(k, 7):
        return "__wasm_ld64_7"
    elif al_num_eq(k, 8):
        return "__wasm_ld64_8"
    elif al_num_eq(k, 11):
        return "__wasm_ld64_11"
    elif al_num_eq(k, 14):
        return "__wasm_ld64_14"
    elif al_num_eq(k, 15):
        return "__wasm_ld64_15"
    elif al_num_eq(k, 16):
        return "__wasm_ld64_16"
    elif al_num_eq(k, 19):
        return "__wasm_ld64_19"
    elif al_num_eq(k, 24):
        return "__wasm_ld64_24"
    elif al_num_eq(k, 27):
        return "__wasm_ld64_27"
    else:
        return None

# Name of the specialized 2-arg 64-bit store helper for constant offset `k`, or nil.
def xa_be_wasm_st64_off_stub(k):
    if al_num_eq(k, 0):
        return "__wasm_st64"
    elif al_num_eq(k, 8):
        return "__wasm_st64_8"
    elif al_num_eq(k, 16):
        return "__wasm_st64_16"
    elif al_num_eq(k, 24):
        return "__wasm_st64_24"
    elif al_num_eq(k, 32):
        return "__wasm_st64_32"
    else:
        return None

# Lower l.load family: (type T) base off. Outlines 64-bit and i8 loads to low-index helpers.
def xa_be_wasm_emit_load(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    d = head(xa_air_inst_dsts(ins))
    mty = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) if (ty is None) else ty)
    off = (nth(1, rest) if pairp(tail(rest)) else [sym("imm-i"), 0])
    ld_info = xa_be_wasm_fn_info("__wasm_ld64_o", mc)
    ld8_info = xa_be_wasm_fn_info("__wasm_ld8_o", mc)
    chk_p = al_bool((not (xa_be_wasm_fn_info("__wasm_chk8", mc) is None)))
    if ((not (ld_info is None)) and
        al_num_eq(xa_be_wasm_mem_vt(mty), 126) and
        al_num_eq(xa_be_wasm_mem_width(mty), 8)):
        spec = (
            xa_be_wasm_ld64_off_stub(xa_air_v_op_arg1(off))
            if al_eq(xa_air_v_op_tag(off), sym("imm-i"))
            else None
        )
        r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc)
        if (not (spec is None)):
            return cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(xa_be_wasm_fidx(spec, tail(r0)), head(r0))),
                tail(r0)
            )
        else:
            r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0))
            return cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(nth(0, ld_info), head(r1))),
                tail(r1)
            )
    elif ((not (ld8_info is None)) and al_equal(mty, "i8")):
        r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc)
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) and al_num_eq(xa_air_v_op_arg1(off), 0)):
            return cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld8", tail(r0)), head(r0))),
                tail(r0)
            )
        else:
            r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0))
            return cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(nth(0, ld8_info), head(r1))),
                tail(r1)
            )
    elif ((not (xa_be_wasm_fn_info("__wasm_ld32_o", mc) is None)) and al_equal(mty, "i32")):
        r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc)
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) and al_num_eq(xa_air_v_op_arg1(off), 0)):
            return cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld32", tail(r0)), head(r0))),
                tail(r0)
            )
        else:
            r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0))
            return cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld32_o", tail(r1)), head(r1))),
                tail(r1)
            )
    elif al_truthy(chk_p):
        r = xa_be_wasm_addr(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
        return cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
            tail(r)
        )
    else:
        r = xa_be_wasm_addr_b(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
        return cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), head(r))),
            tail(r)
        )

# Lower l.store family: (type T) base off val. Outlines 64-bit and i8 stores to low-index helpers.
def xa_be_wasm_emit_store(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    off = nth(1, rest)
    vop = nth(2, rest)
    mty = (xa_be_wasm_opty(vop, fx) if (ty is None) else ty)
    st_info = xa_be_wasm_fn_info("__wasm_st64_o", mc)
    st8_info = xa_be_wasm_fn_info("__wasm_st8_o", mc)
    chk_p = al_bool((not (xa_be_wasm_fn_info("__wasm_chk8", mc) is None)))
    if ((not (st_info is None)) and
        al_num_eq(xa_be_wasm_mem_vt(mty), 126) and
        al_num_eq(xa_be_wasm_mem_width(mty), 8)):
        spec = (
            xa_be_wasm_st64_off_stub(xa_air_v_op_arg1(off))
            if al_eq(xa_air_v_op_tag(off), sym("imm-i"))
            else None
        )
        r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc)
        if (not (spec is None)):
            r1 = xa_be_wasm_op(vop, 126, None, fx, tail(r0), head(r0))
            return cons(xa_obj_wasm_call(xa_be_wasm_fidx(spec, tail(r1)), head(r1)), tail(r1))
        else:
            r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0))
            r2 = xa_be_wasm_op(vop, 126, None, fx, tail(r1), head(r1))
            return cons(xa_obj_wasm_call(nth(0, st_info), head(r2)), tail(r2))
    elif ((not (st8_info is None)) and al_equal(mty, "i8")):
        r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc)
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) and al_num_eq(xa_air_v_op_arg1(off), 0)):
            r1 = xa_be_wasm_op(vop, 126, None, fx, tail(r0), head(r0))
            return cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st8", tail(r1)), head(r1)), tail(r1))
        else:
            r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0))
            r2 = xa_be_wasm_op(vop, 126, None, fx, tail(r1), head(r1))
            return cons(xa_obj_wasm_call(nth(0, st8_info), head(r2)), tail(r2))
    elif ((not (xa_be_wasm_fn_info("__wasm_st32_o", mc) is None)) and al_equal(mty, "i32")):
        r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc)
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) and al_num_eq(xa_air_v_op_arg1(off), 0)):
            r1 = xa_be_wasm_op(vop, 126, None, fx, tail(r0), head(r0))
            return cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st32", tail(r1)), head(r1)), tail(r1))
        else:
            r1 = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0))
            r2 = xa_be_wasm_op(vop, 126, None, fx, tail(r1), head(r1))
            return cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st32_o", tail(r2)), head(r2)), tail(r2))
    elif al_truthy(chk_p):
        r0 = xa_be_wasm_addr(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
        r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
        return cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))
    else:
        r0 = xa_be_wasm_addr_b(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
        r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
        return cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))

# Lower l.loadx: (type T) base idx scale off (delegates to outlined `x8`/`x4` stubs when available).
def xa_be_wasm_emit_loadx(ins, fx, mc, acc):
    return xa_be_wasm_emit_loadx_diet(ins, fx, mc, acc)

# Lower l.storex: (type T) base idx scale off val (delegates to outlined `x8`/`x4` stubs when available).
def xa_be_wasm_emit_storex(ins, fx, mc, acc):
    return xa_be_wasm_emit_storex_diet(ins, fx, mc, acc)

# Lower l.store.wb obj off v: single `rt_rem_slot` call (performs the store and records 2-gen/arena barriers).
def xa_be_wasm_emit_store_wb(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    obj = nth(0, args)
    off = nth(1, args)
    v = nth(2, args)
    r0 = xa_be_wasm_op(obj, 126, None, fx, mc, acc)
    r1 = (
        r0
        if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) and al_num_eq(xa_air_v_op_arg1(off), 0))
        else (
            lambda ro:
                cons(cons(124, head(ro)), tail(ro))
        )(xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0)))
    )
    r2 = xa_be_wasm_op(v, 126, None, fx, tail(r1), head(r1))
    return cons(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_rem_slot", tail(r2))), head(r2)), tail(r2))

# Push the i32 address of a TC slot (+ optional index*8, bounds-checked when dynamic).
def xa_be_wasm_tc_addr(sname, idx, fx, mc, acc):
    sinfo = xa_air_tc_slot_info(sname)
    _ = (
        raise_err(("unsupported on wasm32: unknown TC slot " + str(sname)))
        if (sinfo is None)
        else True
    )
    off = (xa_be_wasm_tc_base() + nth(0, sinfo))
    if (idx is None):
        return cons(xa_obj_wasm_i32_const(off, acc), mc)
    elif al_eq(xa_air_v_op_tag(idx), sym("imm-i")):
        return cons(xa_obj_wasm_i32_const((off + (8 * xa_air_v_op_arg1(idx))), acc), mc)
    else:
        r = xa_be_wasm_op(idx, 126, None, fx, mc, xa_obj_wasm_i64_const(off, acc))
        return cons(
            xa_be_wasm_chk_addr(8, fx, tail(r), cons(124, cons(134, xa_obj_wasm_i64_const(3, head(r))))),
            tail(r)
        )

# Lower l.tc.load: [(type T)] slot [idx] (folds fixed `base` = 4096 and Wasm32 `sandbox` = 0).
def xa_be_wasm_emit_tc_load(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rem = (args if (ty is None) else tail(args))
    d = head(xa_air_inst_dsts(ins))
    sn = xa_air_v_tc_slot_name(head(rem))
    has_idx = pairp(tail(rem))
    mty = ("f64" if al_truthy(xa_air_v_float_type_p(xa_air_v_dst_type(d))) else "i64")
    if ((not al_truthy(has_idx)) and al_equal(sn, "base")):
        return cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_i64_const(xa_be_wasm_tc_base(), acc)),
            mc
        )
    elif ((not al_truthy(has_idx)) and al_equal(sn, "sandbox")):
        return cons(xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_i64_const(0, acc)), mc)
    else:
        r = xa_be_wasm_tc_addr(sn, (nth(1, rem) if al_truthy(has_idx) else None), fx, mc, acc)
        return cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
            tail(r)
        )

# Lower l.tc.store: [(type T)] slot [idx] value.
def xa_be_wasm_emit_tc_store(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rem = (args if (ty is None) else tail(args))
    n = xa_list_len(rem)
    mty0 = ("i64" if (ty is None) else ty)
    mty = ("f64" if al_equal(mty0, "f64") else "i64")
    r0 = xa_be_wasm_tc_addr(xa_air_v_tc_slot_name(head(rem)), (nth(1, rem) if al_num_eq(n, 3) else None), fx, mc, acc)
    r1 = xa_be_wasm_op(nth(al_wrap((n - 1)), rem), xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
    return cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))

# Lower l.memcpy dst src n / l.memset dst byte n: calls outlined `__wasm_memcpy`/`__wasm_memset` when present.
def xa_be_wasm_emit_mem_bulk(ins, copy_p, fx, mc, acc):
    args = xa_air_inst_args(ins)
    sinfo = xa_be_wasm_fn_info(("__wasm_memcpy" if al_truthy(copy_p) else "__wasm_memset"), mc)
    if (not (sinfo is None)):
        r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc)
        r1 = xa_be_wasm_op(nth(1, args), (126 if al_truthy(copy_p) else 127), None, fx, tail(r0), head(r0))
        r2 = xa_be_wasm_op(nth(2, args), 126, None, fx, tail(r1), head(r1))
        return cons(xa_obj_wasm_call(nth(0, sinfo), head(r2)), tail(r2))
    else:
        tc = fx.get("tc")
        r0 = xa_be_wasm_op(nth(2, args), 126, None, fx, mc, acc)
        a0 = xa_be_wasm_asm(
            head(r0),
            ltee(tc),
            i64(0),
            op(85),
            if_(64),
            lget(tc),
            gget(xa_be_wasm_g_memlim()),
            op(86),
            xa_be_wasm_oob_br()
        )
        r1 = xa_be_wasm_op(nth(0, args), 126, None, fx, tail(r0), a0)
        a1 = xa_be_wasm_chk_range(tc, fx, tail(r1), xa_be_wasm_chk_addr(1, fx, tail(r1), xa_obj_wasm_local_tee(fx.get("ta"), head(r1))))
        r2 = (
            (
                lambda r:
                    cons(
                        xa_be_wasm_chk_range(tc, fx, tail(r), xa_be_wasm_chk_addr(1, fx, tail(r), xa_obj_wasm_local_tee(fx.get("ta"), head(r)))),
                        tail(r)
                    )
            )(xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r1), a1))
            if al_truthy(copy_p)
            else xa_be_wasm_op(nth(1, args), 127, None, fx, tail(r1), a1)
        )
        a3 = xa_be_wasm_asm(head(r2), lget(tc), op(167))
        a4 = (xa_obj_wasm_memory_copy(a3) if al_truthy(copy_p) else xa_obj_wasm_memory_fill(a3))
        return cons(xa_obj_wasm_end(a4), tail(r2))

# Lower l.cas / l.xadd / l.xchg as plain read-modify-write (wasm32 modules are single-threaded).
def xa_be_wasm_emit_atomic(ins, kind, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rem = (args if (ty is None) else tail(args))
    dsts = xa_air_inst_dsts(ins)
    mty = (xa_be_wasm_tyname(xa_air_v_dst_type(head(dsts))) if (ty is None) else ty)
    mvt = xa_be_wasm_mem_vt(mty)
    ta = fx.get("ta")
    ti = fx.get("ti")
    tb = fx.get("tb")
    r0 = xa_be_wasm_addr(nth(0, rem), nth(1, rem), xa_be_wasm_mem_width(mty), fx, mc, acc)
    a0 = xa_obj_wasm_local_set(ti, head(r0))
    old_a = xa_be_wasm_load_ty(mty, xa_obj_wasm_local_get(ti, a0))
    a1 = xa_obj_wasm_local_set(tb, xa_be_wasm_conv(mvt, 126, old_a))
    if al_equal(kind, "cas"):
        r1 = xa_be_wasm_op(nth(2, rem), 126, None, fx, tail(r0), xa_obj_wasm_local_get(tb, a1))
        a2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (lambda __th_4: xa_obj_wasm_local_get(ti, __th_4))(xa_obj_wasm_if(64, __th_3))
                        )(xa_obj_wasm_local_tee(fx.get("ti2"), __th_2))
                )(xa_obj_wasm_op(81, __th_1))
        )(xa_be_wasm_wrap(mty, head(r1)))
        r2 = xa_be_wasm_op(nth(3, rem), mvt, None, fx, tail(r1), a2)
        a3 = (
            lambda __th_1:
                (lambda __th_2: xa_obj_wasm_end(__th_2))(xa_be_wasm_store_ty(mty, __th_1))
        )(head(r2))
        a4 = (
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_local_get(tb, a3))
            if pairp(dsts)
            else a3
        )
        a5 = (
            xa_be_wasm_set(xa_air_v_dst_name(nth(1, dsts)), 127, fx, xa_obj_wasm_local_get(fx.get("ti2"), a4))
            if (xa_list_len(dsts) >= 2)
            else a4
        )
        return cons(a5, tail(r2))
    else:
        a2 = xa_obj_wasm_local_get(ti, a1)
        r1 = xa_be_wasm_op(nth(2, rem), 126, None, fx, tail(r0), (xa_obj_wasm_local_get(tb, a2) if al_equal(kind, "xadd") else a2))
        a3 = (cons(124, head(r1)) if al_equal(kind, "xadd") else head(r1))
        a4 = xa_be_wasm_store_ty(mty, xa_be_wasm_conv(126, mvt, a3))
        a5 = (
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_local_get(tb, a4))
            if pairp(dsts)
            else a4
        )
        return cons(a5, tail(r1))

# Syscall names emulated by `rt_wasm_sys_<name>` routines.
def xa_be_wasm_sys_routine_p(nm):
    return (
        al_equal(nm, "mmap") or
        (
            al_equal(nm, "munmap") or
            (
                al_equal(nm, "write") or
                (
                    al_equal(nm, "read") or
                    (al_equal(nm, "exit_group") or (al_equal(nm, "exit") or al_equal(nm, "clock_gettime")))
                )
            )
        )
    )

# Model the few portable runtime probes with defined single-instance behavior.
def xa_be_wasm_sys_const(nm):
    return xa_be_wasm_str_case(
        nm,
        ("futex"(
            "sched_yield",
            "nanosleep",
            "madvise",
            "mprotect",
            "rt_sigaction",
            "rt_sigprocmask",
            "sigaltstack",
            "close",
            "fsync",
            "membarrier",
            "set_robust_list",
            "munlock",
            "mlock",
            "getuid",
            "geteuid",
            "getgid",
            "getegid"
        ))(0),
        ("getpid"("gettid", "getppid"))(1),
        else_(None)
    )

# Format a user-facing diagnostic for an unsupported syscall on wasm32.
def xa_be_wasm_unsup_sys_msg(nm, wasi):
    if (al_equal(nm, "openat") or
        al_equal(nm, "open") or
        al_equal(nm, "statx") or
        al_equal(nm, "newfstatat") or
        al_equal(nm, "fstat") or
        al_equal(nm, "stat") or
        al_equal(nm, "lstat") or
        al_equal(nm, "unlinkat") or
        al_equal(nm, "unlink") or
        al_equal(nm, "mkdirat") or
        al_equal(nm, "mkdir") or
        al_equal(nm, "renameat") or
        al_equal(nm, "rename") or
        al_equal(nm, "getdents64") or
        al_equal(nm, "readlinkat") or
        al_equal(nm, "getcwd") or
        al_equal(nm, "ftruncate") or
        al_equal(nm, "fallocate") or
        al_equal(nm, "lseek")):
        return ("unsupported on " + ("wasm32-wasi" if al_truthy(wasi) else "wasm32") + ": filesystem access (" + ("open" if al_equal(nm, "openat") else ("stat" if al_equal(nm, "statx") else nm)) + ")")
    else:
        return ("unsupported on wasm32: syscall " + nm)

# Lower a supported syscall to emulation or a documented probe result.
def xa_be_wasm_emit_sys(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    nm = string_downcase(str(xa_air_v_op_arg1(head(args))))
    dsts = xa_air_inst_dsts(ins)
    rnm = ("rt_wasm_sys_" + nm)
    if (al_truthy(xa_be_wasm_sys_routine_p(nm)) and (not (xa_be_wasm_fn_info(rnm, mc) is None))):
        info = xa_be_wasm_fn_info(rnm, mc)
        np = xa_list_len(nth(1, info))
        cargs = xa_be_wasm_take_pad(tail(args), np, None)
        r = xa_be_wasm_ops(cargs, xa_be_wasm_info_pvts(info), fx, mc, acc)
        a1 = xa_obj_wasm_call(nth(0, info), head(r))
        return cons(
            (
                xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, a1)
                if pairp(dsts)
                else xa_obj_wasm_drop(a1)
            ),
            tail(r)
        )
    else:
        v = xa_be_wasm_sys_const(nm)
        if (v is None):
            raise RuntimeError(xa_be_wasm_unsup_sys_msg(nm, mc.get("wasi")))
        else:
            return cons(
                (
                    xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_i64_const(v, acc))
                    if pairp(dsts)
                    else acc
                ),
                mc
            )

# Take exactly n operands, padding with (imm-i 0).
def xa_be_wasm_take_pad(xs, n, acc):
    if (n <= 0):
        return reverse(acc)
    elif (xs is None):
        return xa_be_wasm_take_pad(None, al_wrap((n - 1)), cons([sym("imm-i"), 0], acc))
    else:
        return xa_be_wasm_take_pad(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))

# Store nil into every shadow slot not holding a value live across safepoint (bi, ii) (arena-exit scrub).
def xa_be_wasm_scrub(live, fx, acc):
    return xa_be_wasm_scrub_loop(0, fx.get("N"), xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(live, fx, None), {}), fx, acc)

# Map live names to their slot indices.
def xa_be_wasm_slot_ids(names, fx, acc):
    if (names is None):
        return acc
    else:
        return xa_be_wasm_slot_ids(tail(names), fx, cons(fx.get("slots").get(head(names)), acc))

# Scrub loop over slot indices.
def xa_be_wasm_scrub_loop(k, n, keep, fx, acc):
    if (k >= n):
        return acc
    else:
        return xa_be_wasm_scrub_loop(al_wrap((k + 1)), n, keep, fx, (
            acc
            if (not (keep.get(k) is None))
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_obj_wasm_mem(55, 3, al_wrap((8 * k)), __th_3)
                            )(xa_obj_wasm_i64_const(7, __th_2))
                    )(xa_obj_wasm_local_get(fx.get("tsb"), __th_1))
            )(acc)
        ))

# Lower h.arena.exit: scrub dead slots, then rt_arena_exit (one value) or rt_arena_exit_mv (staged values).
def xa_be_wasm_emit_arena_exit(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    xs = xa_be_wasm_across(bi, ii, fx)
    a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc)
    if (xa_list_len(dsts) <= 1):
        r = (
            xa_be_wasm_op(head(args), 126, None, fx, mc, a0)
            if pairp(args)
            else cons(xa_obj_wasm_i64_const(7, a0), mc)
        )
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_arena_exit", mc)), __th_4)
                                )(xa_obj_wasm_local_get(fx.get("ta"), __th_3))
                        )(xa_be_wasm_scrub(xs, fx, __th_2))
                )(xa_obj_wasm_local_set(fx.get("ta"), __th_1))
        )(head(r))
        a2 = (
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, a1)
            if pairp(dsts)
            else xa_obj_wasm_drop(a1)
        )
        return cons(xa_be_wasm_reload(xs, fx, a2), tail(r))
    else:
        r = xa_be_wasm_stage(args, 0, fx, mc, a0)
        keep = xa_be_wasm_scrub_keep_stage(xs, xa_list_len(args), fx)
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_arena_exit_mv", mc)), __th_2)
                )(xa_be_wasm_scrub_loop(0, fx.get("N"), keep, fx, __th_1))
        )(head(r))
        a2 = xa_be_wasm_clear_stage(xa_list_len(args), fx, xa_be_wasm_unstage(dsts, 0, fx, a1))
        return cons(xa_be_wasm_reload(xs, fx, a2), tail(r))

# Keep-set for multi-value arena exit: live slots plus the staged result slots.
def xa_be_wasm_scrub_keep_stage(live, n, fx):
    return xa_be_wasm_keep_range(fx.get("K"), n, xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(live, fx, None), {}))

# Add slot indices base..base+n-1 to a keep set.
def xa_be_wasm_keep_range(base, n, m):
    if (n <= 0):
        return m
    else:
        return xa_be_wasm_keep_range(al_wrap((base + 1)), al_wrap((n - 1)), map_put(m, base, True))

# Move staged stage-slot values back into destinations.
def xa_be_wasm_unstage(dsts, j, fx, acc):
    if (dsts is None):
        return acc
    else:
        return xa_be_wasm_unstage(tail(dsts), al_wrap((j + 1)), fx, xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_obj_wasm_mem(41, 3, al_wrap((8 * al_wrap((fx.get("K") + j)))), __th_2)
                )(xa_obj_wasm_local_get(fx.get("tsb"), __th_1))
        )(acc)))

# Lower conversion/bit ops with a single operand.
def xa_be_wasm_emit_unary(ins, op, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    src = (head(args) if (ty is None) else nth(1, args))
    d = head(xa_air_inst_dsts(ins))
    dn = xa_air_v_dst_name(d)
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
    sty = xa_be_wasm_opty(src, fx)
    return xa_be_wasm_str_case(
        op,
        "l.zext"(
            (
                (
                    lambda r:
                        cons(xa_be_wasm_set(dn, 126, fx, cons(173, head(r))), tail(r))
                )(xa_be_wasm_op(src, 127, None, fx, mc, acc))
                if al_equal(sty, "b1")
                else (
                    lambda r:
                        (
                            lambda zm:
                                cons(
                                    xa_be_wasm_set(dn, 126, fx, (head(r) if (zm is None) else (cons(173, cons(167, head(r))) if al_num_eq(zm, 4294967295) else cons(131, xa_obj_wasm_i64_const(zm, head(r)))))),
                                    tail(r)
                                )
                        )(xa_be_wasm_zmask(sty))
                )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
            )
        ),
        "l.sext"(
            (
                (
                    lambda r:
                        cons(xa_be_wasm_set(dn, 126, fx, cons(125, cons(173, head(r)))), tail(r))
                )(xa_be_wasm_op(src, 127, None, fx, mc, xa_obj_wasm_i64_const(0, acc)))
                if al_equal(sty, "b1")
                else (
                    lambda r:
                        cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, xa_be_wasm_wrap(sty, head(r)))), tail(r))
                )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
            )
        ),
        "l.trunc"(
            (
                (
                    lambda r:
                        cons(xa_be_wasm_set(dn, 127, fx, cons(113, xa_obj_wasm_i32_const(1, cons(167, head(r))))), tail(r))
                )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
                if al_equal(dt, "b1")
                else (
                    lambda r:
                        cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, head(r))), tail(r))
                )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
            )
        ),
        "l.bitcast"(
            (
                lambda svt:
                    (
                        lambda dvt:
                            (cons(xa_be_wasm_set(dn, 124, fx, xa_obj_wasm_f64_const_bits(xa_air_v_op_arg1(src), acc)), mc) if (al_eq(xa_air_v_op_tag(src), sym("imm-i")) and al_num_eq(dvt, 124)) else (cons(xa_be_wasm_set(dn, 125, fx, xa_obj_wasm_f32_const_bits(xa_air_v_op_arg1(src), acc)), mc) if (al_eq(xa_air_v_op_tag(src), sym("imm-i")) and al_num_eq(dvt, 125)) else (
                                lambda r:
                                    (
                                        lambda a1:
                                            (
                                                lambda a2:
                                                    cons(xa_be_wasm_set(dn, dvt, fx, a2), tail(r))
                                            )((
                                                    cons(196, a1)
                                                    if (al_num_eq(dvt, 126) and al_equal(dt, "i32") and (not al_num_eq(svt, 125)))
                                                    else a1
                                                ))
                                    )((cons(172, cons(188, head(r))) if (al_num_eq(svt, 125) and al_num_eq(dvt, 126)) else (cons(190, cons(167, head(r))) if (al_num_eq(svt, 126) and al_num_eq(dvt, 125)) else xa_be_wasm_conv(svt, dvt, head(r)))))
                            )(xa_be_wasm_op(src, svt, None, fx, mc, acc))))
                    )(xa_be_wasm_vt(dt))
            )(xa_be_wasm_vt(sty))
        ),
        "l.not"(
            (
                (
                    lambda r:
                        cons(xa_be_wasm_set(dn, 127, fx, cons(69, head(r))), tail(r))
                )(xa_be_wasm_op(src, 127, None, fx, mc, acc))
                if al_equal(dt, "b1")
                else (
                    lambda r:
                        cons(
                            xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, cons(133, xa_obj_wasm_i64_const(-1, head(r))))),
                            tail(r)
                        )
                )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
            )
        ),
        "l.neg"(
            (
                lambda r:
                    cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_wrap(dt, cons(125, head(r)))), tail(r))
            )(xa_be_wasm_op(src, 126, None, fx, mc, xa_obj_wasm_i64_const(0, acc)))
        ),
        "l.clz"(
            (
                lambda r:
                    cons(xa_be_wasm_set(dn, 126, fx, cons(121, head(r))), tail(r))
            )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
        ),
        "l.ctz"(
            (
                lambda r:
                    cons(xa_be_wasm_set(dn, 126, fx, cons(122, head(r))), tail(r))
            )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
        ),
        "l.popcnt"(
            (
                lambda r:
                    (
                        lambda zm:
                            (
                                lambda a1:
                                    cons(xa_be_wasm_set(dn, 126, fx, cons(123, a1)), tail(r))
                            )((head(r) if (zm is None) else cons(131, xa_obj_wasm_i64_const(zm, head(r)))))
                    )(xa_be_wasm_zmask(dt))
            )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
        ),
        "l.bswap"(
            (
                lambda r:
                    (
                        lambda a1:
                            (
                                lambda a2:
                                    cons(xa_be_wasm_set(dn, 126, fx, a2), tail(r))
                            )(xa_be_wasm_str_case(
                                    dt,
                                    "i8"(cons(194, head(r))),
                                    "i16"(cons(195, cons(135, xa_obj_wasm_i64_const(48, a1)))),
                                    "i32"(cons(196, cons(135, xa_obj_wasm_i64_const(32, a1)))),
                                    else_(a1)
                                ))
                    )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_bswap64", mc)), head(r)))
            )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
        ),
        "l.fsqrt"(
            (
                lambda f32p:
                    (
                        lambda r:
                            cons(
                                xa_be_wasm_set(dn, (125 if al_truthy(f32p) else 124), fx, cons((145 if al_truthy(f32p) else 159), head(r))),
                                tail(r)
                            )
                    )(xa_be_wasm_op(src, (125 if al_truthy(f32p) else 124), None, fx, mc, acc))
            )(al_equal(dt, "f32"))
        ),
        "l.cvt.i64.f64"(
            (
                lambda sinfo:
                    (
                        lambda r:
                            (
                                cons(xa_be_wasm_set(dn, 126, fx, xa_obj_wasm_call(nth(0, sinfo), head(r))), tail(r))
                                if (not (sinfo is None))
                                else (
                                    lambda tf:
                                        (
                                            lambda a1:
                                                cons(xa_be_wasm_set(dn, 126, fx, a1), tail(r))
                                        )(xa_be_wasm_asm(
                                                head(r),
                                                ltee(tf),
                                                lget(tf),
                                                op(97),
                                                lget(tf),
                                                f64b(-4332462841530417152),
                                                op(102),
                                                op(113),
                                                lget(tf),
                                                f64b(4890909195324358656),
                                                op(99),
                                                op(113),
                                                if_(126),
                                                lget(tf),
                                                op(176),
                                                else_(),
                                                i64(-9223372036854775808),
                                                end()
                                            ))
                                )(fx.get("tf"))
                            )
                    )(xa_be_wasm_op(src, 124, None, fx, mc, acc))
            )(xa_be_wasm_fn_info("__wasm_f64_to_i64", mc))
        ),
        "l.cvt.f64.i64"(
            (
                lambda f32p:
                    (
                        lambda r:
                            cons(
                                xa_be_wasm_set(dn, (125 if al_truthy(f32p) else 124), fx, cons((180 if al_truthy(f32p) else 185), head(r))),
                                tail(r)
                            )
                    )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
            )(al_equal(dt, "f32"))
        ),
        "l.cvt.f32.f64"(
            (
                lambda r:
                    cons(xa_be_wasm_set(dn, 125, fx, cons(182, head(r))), tail(r))
            )(xa_be_wasm_op(src, 124, None, fx, mc, acc))
        ),
        "l.cvt.f64.f32"(
            (
                lambda r:
                    cons(xa_be_wasm_set(dn, 124, fx, cons(187, head(r))), tail(r))
            )(xa_be_wasm_op(src, 125, None, fx, mc, acc))
        ),
        else_(raise_err(("unsupported on wasm32: " + op)))
    )

# Lower l.rotr32 x k (32-bit rotate; sign-extended for i32 destinations, zero-extended otherwise).
def xa_be_wasm_emit_rotr32(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    r0 = xa_be_wasm_op(nth(0, args), 127, None, fx, mc, acc)
    r1 = xa_be_wasm_op(nth(1, args), 127, None, fx, tail(r0), head(r0))
    a2 = cons(
        (172 if al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(d)), "i32") else 173),
        cons(120, head(r1))
    )
    return cons(xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, a2), tail(r1))

# Lower l.select c a b with numeric wasm `select`.
def xa_be_wasm_emit_select(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    dn = xa_air_v_dst_name(d)
    vt = xa_be_wasm_lvt(dn, fx)
    r0 = xa_be_wasm_op(nth(1, args), vt, None, fx, mc, acc)
    r1 = xa_be_wasm_op(nth(2, args), vt, None, fx, tail(r0), head(r0))
    r2 = xa_be_wasm_op(nth(0, args), 127, None, fx, tail(r1), head(r1))
    return cons(xa_be_wasm_set(dn, vt, fx, xa_obj_wasm_select(head(r2))), tail(r2))

# Lower l.sym.addr: function symbols become closure-thunk table slots, data symbols their linear address.
def xa_be_wasm_emit_sym_addr(ins, fx, mc, acc):
    lbl = str(xa_air_v_op_arg1(head(xa_air_inst_args(ins))))
    dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    fnm = xa_be_wasm_code_lbl_name(lbl, mc)
    if (fnm is None):
        return cons(xa_be_wasm_set(dn, 126, fx, xa_be_wasm_addr64(lbl, 0, acc)), mc)
    else:
        return cons(xa_be_wasm_set(dn, 126, fx, cons([sym("tslot"), fnm], acc)), mc)

# Lower a call to the named intrinsic with no operands, storing an i64 result into the first destination.
def xa_be_wasm_emit_nullary_call(ins, nm, pre, fx, mc, acc):
    a1 = xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info(nm, mc)), xa_be_wasm_acc_append(pre, acc))
    dsts = xa_air_inst_dsts(ins)
    return cons(
        (
            xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, a1)
            if pairp(dsts)
            else xa_obj_wasm_drop(a1)
        ),
        mc
    )

# Main per-instruction AIR-L -> wasm lowering dispatcher (every opcode lowered or rejected explicitly).
def xa_be_wasm_lower_inst(ins, bi, ii, fx, mc, acc):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    d0 = (xa_air_v_dst_name(head(dsts)) if pairp(dsts) else None)
    return xa_be_wasm_str_case(
        op,
        "h.const"(
            (
                cons(acc, mc)
                if (not (xa_be_wasm_kconst_of(d0, fx) is None))
                else (
                    lambda r:
                        cons(xa_be_wasm_set(d0, xa_be_wasm_lvt(d0, fx), fx, head(r)), tail(r))
                )(xa_be_wasm_op(head(args), xa_be_wasm_lvt(d0, fx), True, fx, mc, acc))
            )
        ),
        "l.add"("l.ptr.add")(xa_be_wasm_alu(ins, 124, 106, fx, mc, acc)),
        "l.sub"(xa_be_wasm_alu(ins, 125, 107, fx, mc, acc)),
        "l.mul"(xa_be_wasm_alu(ins, 126, 108, fx, mc, acc)),
        "l.and"(xa_be_wasm_alu(ins, 131, 113, fx, mc, acc)),
        "l.or"(xa_be_wasm_alu(ins, 132, 114, fx, mc, acc)),
        "l.xor"(xa_be_wasm_alu(ins, 133, 115, fx, mc, acc)),
        "l.eq"(xa_be_wasm_cmp(ins, 81, 70, fx, mc, acc)),
        "l.ne"(xa_be_wasm_cmp(ins, 82, 71, fx, mc, acc)),
        "l.lt"(xa_be_wasm_cmp(ins, 83, 72, fx, mc, acc)),
        "l.le"(xa_be_wasm_cmp(ins, 87, 76, fx, mc, acc)),
        "l.gt"(xa_be_wasm_cmp(ins, 85, 74, fx, mc, acc)),
        "l.ge"(xa_be_wasm_cmp(ins, 89, 78, fx, mc, acc)),
        "l.ult"(xa_be_wasm_cmp(ins, 84, 73, fx, mc, acc)),
        "l.ule"(xa_be_wasm_cmp(ins, 88, 77, fx, mc, acc)),
        "l.ugt"(xa_be_wasm_cmp(ins, 86, 75, fx, mc, acc)),
        "l.uge"(xa_be_wasm_cmp(ins, 90, 79, fx, mc, acc)),
        "l.shl"(xa_be_wasm_shift(ins, "shl", fx, mc, acc)),
        "l.shr"(xa_be_wasm_shift(ins, "shr", fx, mc, acc)),
        "l.sar"(xa_be_wasm_shift(ins, "sar", fx, mc, acc)),
        "l.add.ovf"(xa_be_wasm_ovf(ins, "add", fx, mc, acc)),
        "l.sub.ovf"(xa_be_wasm_ovf(ins, "sub", fx, mc, acc)),
        "l.mul.ovf"(xa_be_wasm_mul_ovf(ins, fx, mc, acc)),
        "l.add.c"(xa_be_wasm_ovf(ins, "addc", fx, mc, acc)),
        "l.sub.c"(xa_be_wasm_ovf(ins, "subc", fx, mc, acc)),
        "l.sdiv"(xa_be_wasm_divrem(ins, "sdiv", fx, mc, acc)),
        "l.udiv"(xa_be_wasm_divrem(ins, "udiv", fx, mc, acc)),
        "l.srem"(xa_be_wasm_divrem(ins, "srem", fx, mc, acc)),
        "l.urem"(xa_be_wasm_divrem(ins, "urem", fx, mc, acc)),
        "l.mulh"("l.umulh")(
            (
                lambda r:
                    cons(
                        xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_call(
                            nth(0, xa_be_wasm_fn_info(("rt_wasm_mulh" if al_equal(op, "l.mulh") else "rt_wasm_umulh"), mc)),
                            head(r)
                        )),
                        tail(r)
                    )
            )(xa_be_wasm_op2(args, 126, fx, mc, acc))
        ),
        "l.select"(xa_be_wasm_emit_select(ins, fx, mc, acc)),
        ("l.val.bits"("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))(xa_be_wasm_move(ins, fx, mc, acc)),
        "l.fix.word"(
            (
                xa_be_wasm_move(ins, fx, mc, acc)
                if (not (xa_air_v_get_attr(xa_air_inst_attrs(ins), "tag0") is None))
                else (
                    lambda r:
                        cons(xa_be_wasm_set(d0, 126, fx, cons(131, xa_obj_wasm_i64_const(-8, head(r)))), tail(r))
                )(xa_be_wasm_op(head(args), 126, None, fx, mc, acc))
            )
        ),
        "l.tag"(
            (
                lambda r:
                    cons(
                        xa_be_wasm_set(d0, 126, fx, cons(124, xa_obj_wasm_i64_const(xa_air_v_op_arg1(nth(1, args)), head(r)))),
                        tail(r)
                    )
            )(xa_be_wasm_op(head(args), 126, None, fx, mc, acc))
        ),
        "l.addr"(
            (
                lambda r:
                    cons(xa_be_wasm_set(d0, 126, fx, cons(131, xa_obj_wasm_i64_const(-8, head(r)))), tail(r))
            )(xa_be_wasm_op(head(args), 126, None, fx, mc, acc))
        ),
        ("l.load"("l.load.imm", "l.load.acq", "l.load.sc"))(xa_be_wasm_emit_load_opt(ins, bi, ii, fx, mc, acc)),
        ("l.store"("l.store.rel", "l.store.sc"))(xa_be_wasm_emit_store_opt(ins, bi, ii, fx, mc, acc)),
        "l.loadx"(xa_be_wasm_emit_loadx_opt(ins, bi, ii, fx, mc, acc)),
        "l.storex"(xa_be_wasm_emit_storex_opt(ins, bi, ii, fx, mc, acc)),
        "l.store.wb"(xa_be_wasm_emit_store_wb(ins, fx, mc, acc)),
        "l.alloc"(xa_be_wasm_emit_alloc(ins, bi, ii, fx, mc, acc)),
        "l.alloc.fill"(xa_be_wasm_emit_alloc_fill(ins, bi, ii, fx, mc, acc)),
        "l.alloca"(
            (
                lambda off:
                    cons(
                        xa_be_wasm_set(d0, 126, fx, (
                            xa_be_wasm_asm(acc, lget(fx.get("tlow")), op(173))
                            if al_num_eq(off, 0)
                            else xa_be_wasm_asm(acc, lget(fx.get("tlow")), op(173), i64(off), op(124))
                        )),
                        mc
                    )
            )(fx.get("alloca").get(d0))
        ),
        "l.hp.get"(cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_hp(), acc)), mc)),
        "l.hl.get"(cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_hl(), acc)), mc)),
        "l.fp.get"(cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_fp(), acc)), mc)),
        "l.clo.self"(cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_global_get(xa_be_wasm_g_clo(), acc)), mc)),
        "l.hp.set"(
            (
                lambda r:
                    cons(xa_obj_wasm_global_set(xa_be_wasm_g_hp(), head(r)), tail(r))
            )(xa_be_wasm_op(head(args), 126, None, fx, mc, acc))
        ),
        "l.hl.set"(
            (
                lambda r:
                    cons(xa_obj_wasm_global_set(xa_be_wasm_g_hl(), head(r)), tail(r))
            )(xa_be_wasm_op(head(args), 126, None, fx, mc, acc))
        ),
        "l.sym.addr"(xa_be_wasm_emit_sym_addr(ins, fx, mc, acc)),
        "l.tc.load"(xa_be_wasm_emit_tc_load(ins, fx, mc, acc)),
        "l.tc.store"(xa_be_wasm_emit_tc_store(ins, fx, mc, acc)),
        "l.memcpy"(xa_be_wasm_emit_mem_bulk(ins, True, fx, mc, acc)),
        "l.memset"(xa_be_wasm_emit_mem_bulk(ins, None, fx, mc, acc)),
        "l.cas"(xa_be_wasm_emit_atomic(ins, "cas", fx, mc, acc)),
        "l.xadd"(xa_be_wasm_emit_atomic(ins, "xadd", fx, mc, acc)),
        "l.xchg"(xa_be_wasm_emit_atomic(ins, "xchg", fx, mc, acc)),
        "l.fadd"(xa_be_wasm_fbin(ins, 160, 146, fx, mc, acc)),
        "l.fsub"(xa_be_wasm_fbin(ins, 161, 147, fx, mc, acc)),
        "l.fmul"(xa_be_wasm_fbin(ins, 162, 148, fx, mc, acc)),
        "l.fdiv"(xa_be_wasm_fbin(ins, 163, 149, fx, mc, acc)),
        "l.fma"(xa_be_wasm_emit_fma(ins, None, fx, mc, acc)),
        "l.fmsub"(xa_be_wasm_emit_fma(ins, True, fx, mc, acc)),
        "l.f16.widen"(xa_be_wasm_emit_f16(ins, True, fx, mc, acc)),
        "l.f16.narrow"(xa_be_wasm_emit_f16(ins, None, fx, mc, acc)),
        "l.fcmp"(xa_be_wasm_fcmp(ins, fx, mc, acc)),
        "l.fmin"("l.fmax")(xa_be_wasm_fminmax(ins, fx, mc, acc)),
        ("l.zext"(
            "l.sext",
            "l.trunc",
            "l.bitcast",
            "l.not",
            "l.neg",
            "l.clz",
            "l.ctz",
            "l.popcnt",
            "l.bswap",
            "l.fsqrt",
            "l.cvt.i64.f64",
            "l.cvt.f64.i64",
            "l.cvt.f32.f64",
            "l.cvt.f64.f32"
        ))(xa_be_wasm_emit_unary(ins, op, fx, mc, acc)),
        "l.rotr32"(xa_be_wasm_emit_rotr32(ins, fx, mc, acc)),
        "l.cycles"(xa_be_wasm_emit_nullary_call(ins, "rt_wasm_clock_ns", xa_obj_wasm_i64_const(1, None), fx, mc, acc)),
        "l.cpu.has"(cons(xa_be_wasm_set(d0, 126, fx, xa_obj_wasm_i64_const(0, acc)), mc)),
        "l.fence"(
            (
                raise_err("unsupported on wasm32: native hardware I/O fence")
                if al_truthy(xa_air_v_io_fence_ord(args, xa_air_inst_attrs(ins)))
                else cons(acc, mc)
            )
        ),
        ("l.spin-hint"("l.icache.flush", "v.zeroupper"))(cons(acc, mc)),
        "l.sys"(xa_be_wasm_emit_sys(ins, bi, ii, fx, mc, acc)),
        ("call"("call.u", "call.rt"))(xa_be_wasm_emit_call(ins, bi, ii, fx, mc, acc)),
        "call.clo"("h.mv.call")(xa_be_wasm_emit_call_clo(ins, bi, ii, fx, mc, acc)),
        "call.ext"("call.ext.raw")(xa_be_wasm_emit_call_ext(ins, bi, ii, fx, mc, acc)),
        "h.clo.new"(xa_be_wasm_emit_clo_new(ins, bi, ii, fx, mc, acc)),
        "h.arena.enter"(
            (
                lambda xs:
                    cons(
                        xa_be_wasm_asm(
                            acc,
                            xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx),
                            call(nth(0, xa_be_wasm_fn_info("rt_arena_enter", mc))),
                            xa_be_wasm_reload(xs, fx)
                        ),
                        mc
                    )
            )(xa_be_wasm_across(bi, ii, fx))
        ),
        "h.arena.exit"(xa_be_wasm_emit_arena_exit(ins, bi, ii, fx, mc, acc)),
        ("v.add"("v.sub", "v.mul", "v.div", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))(xa_be_wasm_emit_vbin(ins, op, fx, mc, acc)),
        "v.sqrt"(xa_be_wasm_emit_vsqrt(ins, fx, mc, acc)),
        "v.fma"(xa_be_wasm_emit_vfma(ins, fx, mc, acc)),
        "v.f16.widen"(xa_be_wasm_emit_vf16(ins, True, fx, mc, acc)),
        "v.f16.narrow"(xa_be_wasm_emit_vf16(ins, None, fx, mc, acc)),
        "v.sdot"(xa_be_wasm_emit_vsdot(ins, fx, mc, acc)),
        "v.broadcast"(xa_be_wasm_emit_vbcast(ins, fx, mc, acc)),
        "v.extract"(xa_be_wasm_emit_vextract(ins, fx, mc, acc)),
        "v.movemask"(xa_be_wasm_emit_vmovemask(ins, fx, mc, acc)),
        "v.widen"(xa_be_wasm_emit_vwiden(ins, fx, mc, acc)),
        "v.reduce"(xa_be_wasm_emit_vreduce(ins, fx, mc, acc)),
        "v.load"(
            (
                lambda _vi:
                    (
                        lambda r:
                            cons(xa_be_wasm_set(d0, 123, fx, xa_be_wasm_load_ty_o("vec", nth(2, r), head(r))), nth(1, r))
                    )(xa_be_wasm_vmem_addr(nth(1, args), nth(2, args), fx, mc, acc))
            )(xa_be_wasm_vinfo(xa_air_v_dst_type(head(dsts))))
        ),
        "v.store"(
            (
                lambda _vi:
                    (
                        lambda r0:
                            (
                                lambda r1:
                                    cons(xa_be_wasm_store_ty_o("vec", nth(2, r0), head(r1)), tail(r1))
                            )(xa_be_wasm_op(nth(3, args), 123, None, fx, nth(1, r0), head(r0)))
                    )(xa_be_wasm_vmem_addr(nth(1, args), nth(2, args), fx, mc, acc))
            )(xa_be_wasm_vinfo(xa_be_wasm_vop_ty(nth(3, args), fx)))
        ),
        else_(raise_err(("unsupported on wasm32: AIR-L op " + op)))
    )

# Wasm valtype of an FFI scalar type at the host boundary (i64/u64/int -> i64, f64, f32, else i32).
def xa_be_wasm_ffi_vt(ty):
    s = str(ty)
    if (al_equal(s, "i64") or al_equal(s, "u64") or al_equal(s, "int")):
        return 126
    elif al_equal(s, "f64"):
        return 124
    elif al_equal(s, "f32"):
        return 125
    else:
        return 127

# Lower call.ext / call.ext.raw to a declared extern-c host import (fail closed for any other symbol). The import runs
# inside a host import record, so an export the host re-enters can roll back to this call site and the caller resumes
# on its own shadow frame and arena state even if the host caught a trap of a nested export.
def xa_be_wasm_emit_call_ext(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    sym_2 = str(xa_air_v_op_arg1(head(args)))
    imp = mc.get("imports").get(sym_2)
    if (imp is None):
        raise RuntimeError(("unsupported on wasm32: call.ext " + sym_2 + " (only declared extern-c host imports are callable)"))
    else:
        cargs = tail(tail(args))
        pvts = nth(1, imp)
        xs = xa_be_wasm_across(bi, ii, fx)
        a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc)
        r = xa_be_wasm_ext_args(cargs, pvts, fx, mc, a0)
        a1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_return", mc), __th_3)
                        )(xa_obj_wasm_call(nth(0, imp), __th_2))
                )(xa_be_wasm_host_enter(fx, mc, __th_1))
        )(head(r))
        rvt = nth(2, imp)
        dsts = xa_air_inst_dsts(ins)
        a2 = ((a1 if (rvt is None) else xa_obj_wasm_drop(a1)) if (dsts is None) else (xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, xa_obj_wasm_i64_const(0, a1)) if (rvt is None) else (xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), 126, fx, cons((172 if al_truthy(nth(3, imp)) else 173), a1)) if al_num_eq(rvt, 127) else xa_be_wasm_set(xa_air_v_dst_name(head(dsts)), rvt, fx, a1))))
        return cons(xa_be_wasm_reload(xs, fx, a2), tail(r))

# Push extern-call arguments converted to their host valtypes (i64 raw words wrap to i32 where needed).
def xa_be_wasm_ext_args(ops, vts, fx, mc, acc):
    if ((ops is None) or (vts is None)):
        return cons(acc, mc)
    else:
        r = xa_be_wasm_op(head(ops), (126 if al_num_eq(head(vts), 127) else head(vts)), None, fx, mc, acc)
        return xa_be_wasm_ext_args(tail(ops), tail(vts), fx, tail(r), (cons(167, head(r)) if al_num_eq(head(vts), 127) else head(r)))

# Push a host import record ({previous record, $fp, arena depth, FFI cleanup head, c-str scratch top, $act}) below
# $ssp, publish it as $imp_rec and clear the in-wasm flag for the host call; the call arguments stay on the operand
# stack. A record that would reach the 64 KiB red zone raises the recoverable Stack overflow error instead.
# rt_wasm_host_return pops the record once the import returns.
def xa_be_wasm_host_enter(fx, mc, acc):
    ta = fx.get("ta")
    return xa_be_wasm_asm(
        acc,
        gget(xa_be_wasm_g_ssp()),
        i64(xa_be_wasm_host_rec_size()),
        op(125),
        ltee(ta),
        i64(xa_be_wasm_shadow_soft()),
        op(83),
        trap_if("rt_sb_stack_err", mc),
        lget(ta),
        gset(xa_be_wasm_g_ssp()),
        lget(ta),
        op(167),
        gget(xa_be_wasm_g_imp_rec()),
        mem(55, 3, 0),
        lget(ta),
        op(167),
        gget(xa_be_wasm_g_fp()),
        mem(55, 3, 8),
        lget(ta),
        op(167),
        i32(xa_be_wasm_tc_arena_depth()),
        mem(41, 3, 0),
        mem(55, 3, 16),
        lget(ta),
        op(167),
        i32(xa_be_wasm_tc_ffi_top()),
        mem(41, 3, 0),
        mem(55, 3, 24),
        lget(ta),
        op(167),
        i32(xa_be_wasm_tc_cstr_top()),
        mem(41, 3, 0),
        mem(55, 3, 32),
        lget(ta),
        op(167),
        gget(xa_be_wasm_g_act()),
        op(173),
        mem(55, 3, 40),
        lget(ta),
        gset(xa_be_wasm_g_imp_rec()),
        i32(0),
        gset(xa_be_wasm_g_act())
    )

# True when outlined shadow-frame prologue/epilogue helpers may be emitted strictly as a matched pair.
# Disabled for functions with catch/try handlers (`has-hnd`) so `$fp`/`tprev` always use local-based restoration.
def xa_be_wasm_outlined_frame_p(fx, mc):
    ng = fx.get("noguard")
    return (
        al_bool((not al_truthy(fx.get("has-hnd")))) and
        (
            al_bool((not (xa_be_wasm_fn_info("__wasm_epi", mc) is None))) and
            (
                al_bool((not (xa_be_wasm_fn_info("__wasm_epi1", mc) is None))) and
                (
                    al_bool((not (xa_be_wasm_fn_info(("__wasm_pro_ng" if al_truthy(ng) else "__wasm_pro"), mc) is None))) and
                    al_bool((not (xa_be_wasm_fn_info(("__wasm_pro0_ng" if al_truthy(ng) else "__wasm_pro0"), mc) is None)))
                )
            )
        )
    )

# Emit the frame epilogue (restore $fp and $ssp from [$fp] and $fp + 8 via `__wasm_epi`, paired with `__wasm_pro*`).
def xa_be_wasm_epi(fx, mc, acc):
    if (not al_truthy(fx.get("framed"))):
        return acc
    elif al_truthy(xa_be_wasm_outlined_frame_p(fx, mc)):
        return xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("__wasm_epi", mc)), acc)
    else:
        return xa_be_wasm_asm(
            acc,
            lget(fx.get("tprev")),
            gset(xa_be_wasm_g_fp()),
            lget(fx.get("tsb")),
            op(173),
            i64(al_wrap((8 * al_wrap((fx.get("N") + 2))))),
            op(124),
            gset(xa_be_wasm_g_ssp())
        )

# Emit the frame prologue via outlined `__wasm_pro0` (strictly N=0, R=0, tot=16) or `__wasm_pro`, paired with epilogue.
def xa_be_wasm_pro(fx, mc, acc):
    if (not al_truthy(fx.get("framed"))):
        return acc
    else:
        n = fx.get("N")
        rb = fx.get("R")
        tot = al_wrap((al_wrap((8 * al_wrap((n + 2)))) + rb))
        ng = fx.get("noguard")
        out_p = xa_be_wasm_outlined_frame_p(fx, mc)
        if (al_truthy(out_p) and al_num_eq(n, 0) and al_num_eq(rb, 0)):
            _chk = (True if al_num_eq(tot, 16) else raise_err("xa-be-wasm: __wasm_pro0 requires tot == 16"))
            return xa_obj_wasm_call(
                nth(0, xa_be_wasm_fn_info(("__wasm_pro0_ng" if al_truthy(ng) else "__wasm_pro0"), mc)),
                acc
            )
        elif (al_truthy(out_p) and
            al_num_eq(n, 0) and
            al_num_eq(al_len(fx.get("alloca")), 0) and
            (not (xa_be_wasm_fn_info(("__wasm_pro_nat_ng" if al_truthy(ng) else "__wasm_pro_nat"), mc) is None))):
            return xa_be_wasm_asm(
                acc,
                i32(tot),
                call(nth(0, xa_be_wasm_fn_info(("__wasm_pro_nat_ng" if al_truthy(ng) else "__wasm_pro_nat"), mc)))
            )
        elif al_truthy(out_p):
            pinfo = xa_be_wasm_fn_info(("__wasm_pro_ng" if al_truthy(ng) else "__wasm_pro"), mc)
            a0 = xa_be_wasm_asm(acc, i32(tot), i32(rb), i32(n), call(nth(0, pinfo)))
            if ((rb > 0) and (al_len(fx.get("alloca")) > 0)):
                return xa_be_wasm_asm(a0, ltee(fx.get("tsb")), i32(rb), op(107), lset(fx.get("tlow")))
            else:
                return xa_obj_wasm_local_set(fx.get("tsb"), a0)
        else:
            ta = fx.get("ta")
            lim = (xa_be_wasm_shadow_lo() if al_truthy(ng) else xa_be_wasm_shadow_soft())
            err = xa_be_wasm_fidx(("rt_wasm_stack_trap" if al_truthy(ng) else "rt_sb_stack_err"), mc)
            a0 = xa_be_wasm_asm(
                acc,
                gget(xa_be_wasm_g_ssp()),
                i64(tot),
                op(125),
                ltee(ta),
                i64(lim),
                op(83),
                if_(64),
                call(err),
                unreach(),
                end(),
                lget(ta),
                op(167),
                lset(fx.get("tlow")),
                lget(ta),
                i64(rb),
                op(124),
                op(167),
                lset(fx.get("tsb")),
                gget(xa_be_wasm_g_fp()),
                lset(fx.get("tprev")),
                lget(fx.get("tsb")),
                lget(fx.get("tprev")),
                mem(55, 3, al_wrap((8 * al_wrap((n + 1))))),
                lget(fx.get("tsb")),
                i64(n),
                mem(55, 3, al_wrap((8 * n)))
            )
            a1 = (
                xa_be_wasm_asm(a0, lget(fx.get("tsb")), i32(0), i32(al_wrap((8 * n))), mfill())
                if (n > 0)
                else a0
            )
            __th_1 = a1
            __th_2 = xa_obj_wasm_local_get(fx.get("tsb"), __th_1)
            __th_3 = xa_obj_wasm_op(173, __th_2)
            __th_4 = xa_obj_wasm_i64_const(al_wrap((8 * al_wrap((n + 1)))), __th_3)
            __th_5 = xa_obj_wasm_op(124, __th_4)
            __th_6 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), __th_5)
            __th_7 = xa_obj_wasm_local_get(ta, __th_6)
            return xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), __th_7)

# Index of an edge target in the emitted block order.
def xa_be_wasm_edge_idx(bref, fx):
    return fx.get("bidx").get(xa_air_v_op_arg1(bref))

# Number of structured labels already closed upon entering b.
def xa_be_wasm_label_level(fx, b):
    return fx.get("label-levels").get(b)

# Translate a forward edge into its Wasm label depth, using `lstack` under structured CFG or failing closed.
def xa_be_wasm_fwd_depth(bi, j, d, fx):
    ls = fx.get("lstack")
    if (not (ls is None)):
        return xa_be_wasm_scfg_depth(sym("blk"), j, d, ls)
    else:
        level = xa_be_wasm_label_level(fx, j)
        if (level <= xa_be_wasm_label_level(fx, al_wrap((j - 1)))):
            raise RuntimeError("xa-be-wasm: missing forward branch label")
        else:
            return al_wrap((al_wrap((al_wrap((level - xa_be_wasm_label_level(fx, bi))) - 1)) + d))

# Emit just the parallel copy of an edge. The stack holds all arguments before any destination is written.
def xa_be_wasm_edge_copy(bref, j, fx, mc, acc):
    params = fx.get("bparams").get(j)
    r = xa_be_wasm_edge_push(xa_air_v_op_arg2(bref), params, fx, mc, acc)
    return cons(xa_be_wasm_edge_pop(reverse(params), fx, head(r)), tail(r))

# Assign block-parameter locals and branch, omitting the jump on a top-level fallthrough.
def xa_be_wasm_edge(bref, bi, d, fx, mc, acc):
    j = xa_be_wasm_edge_idx(bref, fx)
    r = xa_be_wasm_edge_copy(bref, j, fx, mc, acc)
    a1 = head(r)
    return cons(
        (a1 if (al_num_eq(j, al_wrap((bi + 1))) and al_num_eq(d, 0)) else (xa_obj_wasm_br(xa_be_wasm_fwd_depth(bi, j, d, fx), a1) if (j > bi) else xa_be_wasm_back_edge(bi, j, d, fx, a1))),
        tail(r)
    )

# Jump back to the enclosing Wasm loop directly under structured CFG, or via `$tpc` dispatch for irreducible CFGs.
def xa_be_wasm_back_edge(bi, j, d, fx, acc):
    ls = fx.get("lstack")
    if (not (ls is None)):
        return xa_obj_wasm_br(xa_be_wasm_scfg_depth(sym("loop"), j, d, ls), acc)
    else:
        route = fx.get("dispatch")
        a1 = (
            acc
            if (route is None)
            else xa_obj_wasm_local_set(fx.get("tpc"), xa_obj_wasm_i32_const(route.get(j), acc))
        )
        depth = al_wrap((fx.get("nlabels") - xa_be_wasm_label_level(fx, bi)))
        return xa_obj_wasm_br(al_wrap((depth + d)), a1)

# Push edge arguments converted to the target parameters' valtypes.
def xa_be_wasm_edge_push(eargs, params, fx, mc, acc):
    if ((eargs is None) and (params is None)):
        return cons(acc, mc)
    elif ((eargs is None) or (params is None)):
        raise RuntimeError(("xa-be-wasm: block argument count mismatch in " + str(fx.get("name"))))
    else:
        r = xa_be_wasm_op(head(eargs), xa_be_wasm_lvt(head(params), fx), None, fx, mc, acc)
        return xa_be_wasm_edge_push(tail(eargs), tail(params), fx, tail(r), head(r))

# Pop edge values into the target parameter locals or shadow slots (reverse order).
def xa_be_wasm_edge_pop(rparams, fx, acc):
    if (rparams is None):
        return acc
    else:
        nm = head(rparams)
        srm = fx.get("slot-res")
        sk = (None if (srm is None) else srm.get(nm))
        if (not (sk is None)):
            ta = fx.get("ta")
            return xa_be_wasm_edge_pop(tail(rparams), fx, (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_obj_wasm_mem(55, 3, al_wrap((8 * sk)), __th_4)
                                    )(xa_obj_wasm_local_get(ta, __th_3))
                            )(xa_obj_wasm_local_get(fx.get("tsb"), __th_2))
                    )(xa_obj_wasm_local_set(ta, __th_1))
            )(acc))
        else:
            return xa_be_wasm_edge_pop(tail(rparams), fx, xa_obj_wasm_local_set(xa_be_wasm_loc(nm, fx), acc))

# A no-argument forward non-fallthrough edge (or structured back-edge) can branch on i32 directly via `br_if`.
def xa_be_wasm_brif_p(bref, bi, fx):
    j = xa_be_wasm_edge_idx(bref, fx)
    return (
        al_bool((xa_air_v_op_arg2(bref) is None)) and
        (
            al_bool((j > al_wrap((bi + 1)))) or
            (al_bool((not (fx.get("lstack") is None))) and al_bool((j <= bi)))
        )
    )

# Emit `br_if` to the compact label of a no-argument forward edge or structured loop header.
def xa_be_wasm_brif(bref, bi, d, fx, acc):
    j = xa_be_wasm_edge_idx(bref, fx)
    if (j <= bi):
        return xa_obj_wasm_br_if(xa_be_wasm_scfg_depth(sym("loop"), j, d, fx.get("lstack")), acc)
    else:
        return xa_obj_wasm_br_if(xa_be_wasm_fwd_depth(bi, j, d, fx), acc)

# An edge to the next emitted block can fall through after assigning its arguments.
def xa_be_wasm_fall_p(bref, bi, fx):
    return al_bool(al_num_eq(xa_be_wasm_edge_idx(bref, fx), al_wrap((bi + 1))))

# Emit a conditional arm, treating the immediate successor as fallthrough out of the `if`.
def xa_be_wasm_br_arm(bref, bi, d, fx, mc, acc):
    if al_truthy(xa_be_wasm_fall_p(bref, bi, fx)):
        return xa_be_wasm_edge_copy(bref, al_wrap((bi + 1)), fx, mc, acc)
    else:
        return xa_be_wasm_edge(bref, bi, d, fx, mc, acc)

# Emit a top-level conditional terminator, folding negated treed comparisons directly into inverted opcodes.
def xa_be_wasm_emit_br(args, bi, fx, mc, acc):
    c0 = nth(0, args)
    bt = nth(1, args)
    bf = nth(2, args)
    tf = xa_be_wasm_fall_p(bt, bi, fx)
    ff = xa_be_wasm_fall_p(bf, bi, fx)
    if al_truthy(xa_be_wasm_brif_p(bt, bi, fx)):
        r0 = xa_be_wasm_push_br_cond(c0, None, fx, mc, acc)
        return xa_be_wasm_edge(bf, bi, 0, fx, tail(r0), xa_be_wasm_brif(bt, bi, 0, fx, head(r0)))
    elif al_truthy(xa_be_wasm_brif_p(bf, bi, fx)):
        r0 = xa_be_wasm_push_br_cond(c0, True, fx, mc, acc)
        return xa_be_wasm_edge(bt, bi, 0, fx, tail(r0), xa_be_wasm_brif(bf, bi, 0, fx, head(r0)))
    elif (al_truthy(ff) and (xa_air_v_op_arg2(bf) is None)):
        r0 = xa_be_wasm_push_br_cond(c0, None, fx, mc, acc)
        r1 = xa_be_wasm_br_arm(bt, bi, 1, fx, tail(r0), xa_obj_wasm_if(64, head(r0)))
        return cons(xa_obj_wasm_end(head(r1)), tail(r1))
    elif (al_truthy(tf) and (xa_air_v_op_arg2(bt) is None)):
        r0 = xa_be_wasm_push_br_cond(c0, True, fx, mc, acc)
        r1 = xa_be_wasm_br_arm(bf, bi, 1, fx, tail(r0), xa_obj_wasm_if(64, head(r0)))
        return cons(xa_obj_wasm_end(head(r1)), tail(r1))
    else:
        r0 = xa_be_wasm_push_br_cond(c0, None, fx, mc, acc)
        r1 = xa_be_wasm_br_arm(bt, bi, 1, fx, tail(r0), xa_obj_wasm_if(64, head(r0)))
        r2 = xa_be_wasm_br_arm(bf, bi, 1, fx, tail(r1), xa_obj_wasm_else(head(r1)))
        a1 = xa_obj_wasm_end(head(r2))
        return cons((a1 if (al_truthy(tf) or al_truthy(ff)) else xa_obj_wasm_unreachable(a1)), tail(r2))

# Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return.
def xa_be_wasm_emit_ret(vals, fx, mc, acc):
    res = fx.get("res")
    r0 = (cons(acc, mc) if (res is None) else (cons(xa_be_wasm_conv(126, head(res), xa_obj_wasm_i64_const(7, acc)), mc) if (vals is None) else xa_be_wasm_op(head(vals), head(res), None, fx, mc, acc)))
    r1 = xa_be_wasm_ret_extra((None if (vals is None) else tail(vals)), 1, fx, tail(r0), head(r0))
    cnt = (1 if (vals is None) else xa_list_len(vals))
    skip_mvn = (
        al_bool(al_num_eq(cnt, 1)) and
        (
            al_bool((res is None)) or
            (al_bool(al_num_eq(head(res), 124)) or al_bool(al_num_eq(head(res), 125)))
        )
    )
    e1 = (
        xa_be_wasm_fn_info("__wasm_epi1", tail(r1))
        if (al_truthy(fx.get("framed")) and
            al_num_eq(cnt, 1) and
            (not al_truthy(skip_mvn)) and
            al_truthy(xa_be_wasm_outlined_frame_p(fx, tail(r1))))
        else None
    )
    if (not (e1 is None)):
        return cons(xa_obj_wasm_return(xa_obj_wasm_call(nth(0, e1), head(r1))), tail(r1))
    elif al_truthy(skip_mvn):
        return cons(xa_obj_wasm_return(xa_be_wasm_epi(fx, tail(r1), head(r1))), tail(r1))
    else:
        return cons(
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (lambda __th_4: xa_obj_wasm_return(__th_4))(xa_be_wasm_epi(fx, tail(r1), __th_3))
                            )(xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), __th_2))
                    )(xa_obj_wasm_i32_const(cnt, __th_1))
            )(head(r1)),
            tail(r1)
        )

# Store extra results into $mv_k (as raw 64-bit words).
def xa_be_wasm_ret_extra(vals, k, fx, mc, acc):
    if ((vals is None) or (k > 7)):
        return cons(acc, mc)
    else:
        vt = xa_be_wasm_vt(xa_be_wasm_opty(head(vals), fx))
        r = xa_be_wasm_op(head(vals), (124 if al_num_eq(vt, 124) else 126), None, fx, mc, acc)
        a1 = xa_obj_wasm_global_set(xa_be_wasm_g_mv(k), (cons(189, head(r)) if al_num_eq(vt, 124) else head(r)))
        return xa_be_wasm_ret_extra(tail(vals), al_wrap((k + 1)), fx, tail(r), a1)

# After a non-tail call left a primary result of valtype pvt, convert it to this function's result and return.
def xa_be_wasm_ret_after_call(pvt, fx, mc, acc):
    res = fx.get("res")
    a1 = ((acc if (pvt is None) else xa_obj_wasm_drop(acc)) if (res is None) else (xa_be_wasm_conv(126, head(res), xa_obj_wasm_i64_const(7, acc)) if (pvt is None) else xa_be_wasm_conv(pvt, head(res), acc)))
    __th_1 = a1
    __th_2 = xa_be_wasm_epi(fx, mc, __th_1)
    return xa_obj_wasm_return(__th_2)

# Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none).
def xa_be_wasm_retguard(attrs):
    return xa_be_a64_retguard_code(attrs)

# Tail call f: `return_call`, or `call` + `return` under --wasm-no-tail-call (hosts without the tail-call proposal).
def xa_be_wasm_rcall(f, mc, acc):
    if al_truthy(xa_be_wasm_o(mc, "no-tail-call")):
        return xa_obj_wasm_return(xa_obj_wasm_call(f, acc))
    else:
        return xa_obj_wasm_return_call(f, acc)

# Tail call through the closure table at type ty: `return_call_indirect`, or `call_indirect` + `return`.
def xa_be_wasm_ricall(ty, mc, acc):
    if al_truthy(xa_be_wasm_o(mc, "no-tail-call")):
        return xa_obj_wasm_return(xa_obj_wasm_call_indirect(ty, acc))
    else:
        return xa_obj_wasm_return_call_indirect(ty, acc)

# Lower tailcall / tailcall.u: wasm `return_call` (call + return under --wasm-no-tail-call) when result types
# match, else call + return.
def xa_be_wasm_emit_tailcall(tm, fx, mc, acc):
    args = xa_air_term_args(tm)
    nm = xa_air_v_callee_name(args)
    info = xa_be_wasm_fn_info(nm, mc)
    _ = (
        raise_err(("unsupported on wasm32: tail call to unknown function " + str(nm)))
        if (info is None)
        else True
    )
    res = fx.get("res")
    same = al_equal(res, xa_be_wasm_info_rvts(info))
    tg = xa_be_wasm_retguard(xa_air_term_attrs(tm))
    if (al_truthy(same) and (tg is None) and (not al_truthy(xa_be_wasm_variadic_p(nm, mc)))):
        r = xa_be_wasm_ops(tail(args), xa_be_wasm_info_pvts(info), fx, mc, acc)
        return cons(xa_be_wasm_rcall(nth(0, info), tail(r), xa_be_wasm_epi(fx, tail(r), head(r))), tail(r))
    else:
        cr = xa_be_wasm_emit_call_core(nm, tail(args), fx, mc, acc)
        return cons(
            xa_be_wasm_guard_ret(tg, nth(2, cr), fx, nth(1, cr), xa_be_wasm_call_legacy(info, nth(0, cr))),
            nth(1, cr)
        )

# Apply an optional return guard to the call result on the stack, then return it.
def xa_be_wasm_guard_ret(tg, pvt, fx, mc, acc):
    if ((tg is None) or (pvt is None)):
        return xa_be_wasm_ret_after_call(pvt, fx, mc, acc)
    else:
        a1 = (
            acc
            if al_num_eq(tg, 0)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_wasm_retguard", mc)), __th_3)
                            )(xa_obj_wasm_i64_const(tg, __th_2))
                    )(xa_be_wasm_conv(pvt, 126, __th_1))
            )(acc)
        )
        __th_1 = a1
        __th_2 = xa_obj_wasm_i32_const(1, __th_1)
        __th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), __th_2)
        return xa_be_wasm_ret_after_call((pvt if al_num_eq(tg, 0) else 126), fx, mc, __th_3)

# Stage a tail-call handoff. The thunk consumes this buffer before the next safepoint.
def xa_be_wasm_stage_tail(args, j, fx, mc, acc):
    if (args is None):
        return cons(acc, mc)
    else:
        a0 = xa_be_wasm_addr32("rt_wasm_tail_argv", (8 * j), acc)
        r = xa_be_wasm_op(head(args), 126, None, fx, mc, a0)
        return xa_be_wasm_stage_tail(tail(args), al_wrap((j + 1)), fx, tail(r), xa_obj_wasm_mem(55, 3, 0, head(r)))

# Lower tailcall.clo: true `return_call_indirect` through the uniform closure ABI, or guarded call + return.
def xa_be_wasm_emit_tailcall_clo(tm, fx, mc, acc):
    args = xa_air_term_args(tm)
    cargs = tail(args)
    tg = xa_be_wasm_retguard(xa_air_term_attrs(tm))
    argc = xa_list_len(cargs)
    tail_p = (al_bool((tg is None)) and (al_bool((argc <= 1024)) and al_equal(fx.get("res"), [126])))
    r1 = (
        xa_be_wasm_stage_tail(cargs, 0, fx, mc, acc)
        if al_truthy(tail_p)
        else xa_be_wasm_stage(cargs, 0, fx, mc, acc)
    )
    r2 = xa_be_wasm_clo_callee(head(args), argc, tail_p, fx, tail(r1), head(r1))
    if al_truthy(tail_p):
        return cons(
            xa_be_wasm_ricall(xa_be_wasm_clo_type(), tail(r2), xa_be_wasm_epi(fx, tail(r2), head(r2))),
            tail(r2)
        )
    else:
        return cons(
            xa_be_wasm_guard_ret(tg, 126, fx, tail(r2), xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), head(r2))),
            tail(r2)
        )

# Map a trap kind to its runtime error routine.
def xa_be_wasm_trap_fn(kind):
    if al_equal(kind, "user_str"):
        return "rt_wasm_error_str"
    else:
        return xa_be_a64_trap_label(kind)

# Lower a block's terminator at the outer level of its structured body.
def xa_be_wasm_lower_term(tm, bi, fx, mc, acc):
    op = str(xa_air_term_op(tm))
    args = xa_air_term_args(tm)
    if al_equal(op, "jump"):
        return xa_be_wasm_edge(head(args), bi, 0, fx, mc, acc)
    elif al_equal(op, "br"):
        return xa_be_wasm_emit_br(args, bi, fx, mc, acc)
    elif al_equal(op, "switch"):
        return xa_be_wasm_emit_switch(args, bi, 0, fx, mc, acc)
    elif al_equal(op, "ret"):
        res = fx.get("res")
        if (not pairp(tail(res))):
            return xa_be_wasm_emit_ret(args, fx, mc, acc)
        else:
            r = xa_be_wasm_ops(args, res, fx, mc, acc)
            return cons(xa_obj_wasm_return(xa_be_wasm_epi(fx, tail(r), head(r))), tail(r))
    elif (al_equal(op, "tailcall") or al_equal(op, "tailcall.u")):
        return xa_be_wasm_emit_tailcall(tm, fx, mc, acc)
    elif al_equal(op, "tailcall.rt"):
        return xa_be_wasm_emit_tailcall(tm, fx, mc, acc)
    elif al_equal(op, "tailcall.clo"):
        return xa_be_wasm_emit_tailcall_clo(tm, fx, mc, acc)
    elif al_equal(op, "trap"):
        kind = str(xa_air_v_op_arg1(head(args)))
        if al_equal(kind, "user"):
            targs = tail(args)
            r = xa_be_wasm_stage(targs, 0, fx, mc, acc)
            return cons(
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        xa_obj_wasm_unreachable(__th_5)
                                                )(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_b_error", tail(r))), __th_4))
                                        )(xa_obj_wasm_op(173, __th_3))
                                )(xa_be_wasm_argv32(fx, __th_2))
                        )(xa_obj_wasm_i64_const(xa_list_len(targs), __th_1))
                )(head(r)),
                tail(r)
            )
        else:
            fnm = xa_be_wasm_trap_fn(kind)
            info = xa_be_wasm_fn_info(fnm, mc)
            _ = (raise_err(("unsupported on wasm32: trap stub " + fnm)) if (info is None) else True)
            np = xa_list_len(nth(1, info))
            r = xa_be_wasm_ops(xa_be_wasm_take_pad(tail(args), np, None), xa_be_wasm_info_pvts(info), fx, mc, acc)
            a1 = xa_obj_wasm_call(nth(0, info), head(r))
            a2 = (a1 if (xa_be_wasm_info_rvt(info) is None) else xa_obj_wasm_drop(a1))
            return cons(xa_obj_wasm_unreachable(a2), tail(r))
    elif al_equal(op, "unreachable"):
        return cons(
            xa_obj_wasm_unreachable(xa_obj_wasm_call(nth(0, xa_be_wasm_fn_info("rt_err_type", mc)), acc)),
            mc
        )
    else:
        raise RuntimeError(("unsupported on wasm32: AIR terminator " + op))

# Lower `switch scrut arm... default` as a compare chain (fixnum keys boxed for val scrutinees).
def xa_be_wasm_emit_switch(args, bi, d, fx, mc, acc):
    scrut = head(args)
    rev_rest = reverse(tail(args))
    dflt = head(rev_rest)
    arms = reverse(tail(rev_rest))
    valp = al_equal(xa_be_wasm_opty(scrut, fx), "val")
    return xa_be_wasm_switch_arms(scrut, valp, arms, dflt, bi, d, fx, mc, acc)

# Emit each switch arm test, then the default edge.
def xa_be_wasm_switch_arms(scrut, valp, arms, dflt, bi, d, fx, mc, acc):
    if (arms is None):
        return xa_be_wasm_edge(dflt, bi, d, fx, mc, acc)
    else:
        arm = head(arms)
        key = xa_air_v_op_arg1(arm)
        bref = xa_air_v_op_arg2(arm)
        r0 = xa_be_wasm_op(scrut, 126, None, fx, mc, acc)
        r1 = (xa_be_wasm_sym_const(key, tail(r0), head(r0)) if stringp(key) else (xa_be_wasm_int_val(key, tail(r0), head(r0)) if al_truthy(valp) else cons(xa_obj_wasm_i64_const(key, head(r0)), tail(r0))))
        r2 = xa_be_wasm_edge(bref, bi, al_wrap((d + 1)), fx, tail(r1), xa_obj_wasm_if(64, cons(81, head(r1))))
        return xa_be_wasm_switch_arms(scrut, valp, tail(arms), dflt, bi, d, fx, tail(r2), xa_obj_wasm_end(head(r2)))

# Ops the lowering dispatcher implements (used by the fail-closed pre-scan).
def xa_be_wasm_op_supported_p(op):
    return (
        True
        if al_equal(op, "h.const")
        else (
            True
            if al_equal(op, "h.refine")
            else (
                True
                if al_equal(op, "h.clo.new")
                else (
                    True
                    if al_equal(op, "h.arena.enter")
                    else (
                        True
                        if al_equal(op, "h.arena.exit")
                        else (
                            True
                            if al_equal(op, "h.mv.call")
                            else (
                                True
                                if al_equal(op, "call")
                                else (
                                    True
                                    if al_equal(op, "call.u")
                                    else (
                                        True
                                        if al_equal(op, "call.rt")
                                        else (
                                            True
                                            if al_equal(op, "call.clo")
                                            else (
                                                True
                                                if al_equal(op, "call.ext")
                                                else (
                                                    True
                                                    if al_equal(op, "call.ext.raw")
                                                    else (
                                                        True
                                                        if al_equal(op, "v.load")
                                                        else (
                                                            True
                                                            if al_equal(op, "v.store")
                                                            else (
                                                                True
                                                                if al_equal(op, "v.zeroupper")
                                                                else al_or(
                                                                    xa_be_wasm_simd_op_p(op),
                                                                    lambda: (
                                                                        al_bool((al_len(op) >= 2)) and
                                                                        (
                                                                            al_equal(al_sub(op, 0, 2), "l.") and
                                                                            (
                                                                                al_bool((not (xa_air_op_info(op) is None))) and
                                                                                (
                                                                                    al_bool((not al_equal(op, "l.alloca.dyn"))) and
                                                                                    (
                                                                                        al_bool((not al_equal(op, "l.load.vol"))) and
                                                                                        (al_bool((not al_equal(op, "l.store.vol"))) and al_bool((not al_equal(op, "l.isa"))))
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

# Return an "unsupported on wasm32" message for the first unsupported construct of a function, or nil.
def xa_be_wasm_fn_unsup(fn, mc):
    blks = xa_air_fn_blocks(fn)
    return xa_be_wasm_unsup_blks(blks, 0, xa_air_v_nblks(blks), mc)

# Scan blocks for unsupported constructs.
def xa_be_wasm_unsup_blks(blks, i, n, mc):
    if (i >= n):
        return None
    else:
        b = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(b)
        m1 = xa_be_wasm_unsup_insts(insts, 0, xa_air_v_ninsts(insts), mc)
        if (not (m1 is None)):
            return m1
        else:
            m2 = xa_be_wasm_unsup_term(xa_air_blk_term(b), mc)
            if (not (m2 is None)):
                return m2
            else:
                return xa_be_wasm_unsup_blks(blks, al_wrap((i + 1)), n, mc)

# Format a user-facing reason for calling a native-only runtime routine on wasm32.
def xa_be_wasm_unsup_rt_msg(nm, kind):
    if al_equal(nm, "rt_b_xa_try"):
        return "xa-try"
    else:
        return (kind + " to native-only routine " + str(nm))

# Scan instructions for unsupported constructs.
def xa_be_wasm_unsup_insts(insts, i, n, mc):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        m = (("AIR-L op " + op) if (not al_truthy(xa_be_wasm_op_supported_p(op))) else (("SIMD op " + op + " under --wasm-no-simd") if (al_truthy(xa_be_wasm_vop_p(op)) and
            (not al_equal(op, "v.zeroupper")) and
            al_truthy(xa_be_wasm_o(mc, "no-simd"))) else ((op + " of a vector that is not 128 bits wide") if (al_truthy(xa_be_wasm_vop_p(op)) and
            al_truthy(xa_be_wasm_v_wide_p(op, args, xa_air_inst_dsts(ins)))) else ("native hardware I/O fence" if (al_equal(op, "l.fence") and al_truthy(xa_air_v_io_fence_ord(args, xa_air_inst_attrs(ins)))) else (("native-only call.ext.raw " + str(xa_air_v_op_arg1(head(args)))) if al_equal(op, "call.ext.raw") else ((
            lambda s:
                (
                    lambda imp:
                        (
                            ("undeclared or mismatched host import " + s)
                            if ((imp is None) or
                                (not al_num_eq(xa_air_v_op_arg1(nth(1, args)), 0)) or
                                (not al_num_eq(xa_list_len(tail(tail(args))), xa_list_len(nth(1, imp)))))
                            else None
                        )
                )(mc.get("imports").get(s))
        )(str(xa_air_v_op_arg1(head(args)))) if al_equal(op, "call.ext") else ((
            lambda nm:
                (xa_be_wasm_unsup_rt_msg(nm, "call") if (xa_be_wasm_fn_info(nm, mc) is None) else None)
        )(xa_air_v_callee_name(args)) if (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "call.rt")) else ((
            lambda s:
                (
                    ("address of native-only symbol " + s)
                    if ((xa_be_wasm_code_lbl_name(s, mc) is None) and
                        (not al_truthy(xa_be_wasm_data_lbl_known_p(s, mc))))
                    else None
                )
        )(str(xa_air_v_op_arg1(head(args)))) if al_equal(op, "l.sym.addr") else ((
            ("closure of " + xa_air_v_callee_name(args))
            if (xa_be_a64_clo_lbl(xa_air_v_callee_name(args), mc.get("flm-any")) is None)
            else None
        ) if (al_equal(op, "h.clo.new") and (tail(args) is None)) else None)))))))))
        if (not (m is None)):
            return m
        else:
            return xa_be_wasm_unsup_insts(insts, al_wrap((i + 1)), n, mc)

# Scan a terminator for unsupported constructs.
def xa_be_wasm_unsup_term(tm, mc):
    if (tm is None):
        return None
    else:
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        if (al_equal(op, "jump") or
            al_equal(op, "br") or
            al_equal(op, "switch") or
            al_equal(op, "ret") or
            al_equal(op, "unreachable") or
            al_equal(op, "tailcall.clo")):
            return None
        elif (al_equal(op, "tailcall") or al_equal(op, "tailcall.u") or al_equal(op, "tailcall.rt")):
            nm = xa_air_v_callee_name(args)
            if (xa_be_wasm_fn_info(nm, mc) is None):
                return xa_be_wasm_unsup_rt_msg(nm, "tail call")
            else:
                return None
        elif al_equal(op, "trap"):
            kind = str(xa_air_v_op_arg1(head(args)))
            if (al_equal(kind, "user") or (not (xa_be_wasm_fn_info(xa_be_wasm_trap_fn(kind), mc) is None))):
                return None
            else:
                return ("trap stub " + xa_be_wasm_trap_fn(kind))
        else:
            return ("AIR terminator " + op)

# Is `s` a data label the image will define (runtime/user data, cmod-interned labels, or wasm pseudo labels)?
def xa_be_wasm_data_lbl_known_p(s, mc):
    return al_bool((not (mc.get("data-lbls").get(s) is None)))

# Assign wasm locals: params first, then block params and instruction destinations, returning (loc lvt next ltypes-rev).
def xa_be_wasm_assign_locals(blks, i, n, loc, lvt, next, lts):
    if (i >= n):
        return [loc, lvt, next, lts]
    else:
        b = xa_air_v_blk_at(blks, i)
        r1 = (
            [loc, lvt, next, lts]
            if al_num_eq(i, 0)
            else xa_be_wasm_assign_params(xa_air_blk_params(b), loc, lvt, next, lts)
        )
        insts = xa_air_blk_insts(b)
        r2 = xa_be_wasm_assign_dsts(insts, 0, xa_air_v_ninsts(insts), nth(0, r1), nth(1, r1), nth(2, r1), nth(3, r1))
        return xa_be_wasm_assign_locals(blks, al_wrap((i + 1)), n, nth(0, r2), nth(1, r2), nth(2, r2), nth(3, r2))

# Assign locals to block parameters.
def xa_be_wasm_assign_params(ps, loc, lvt, next, lts):
    if (ps is None):
        return [loc, lvt, next, lts]
    else:
        nm = xa_air_v_param_name(head(ps))
        vt = xa_be_wasm_vt(xa_air_v_param_type(head(ps)))
        if (not (loc.get(nm) is None)):
            return xa_be_wasm_assign_params(tail(ps), loc, lvt, next, lts)
        else:
            return xa_be_wasm_assign_params(tail(ps), map_put(loc, nm, next), map_put(lvt, nm, vt), al_wrap((next + 1)), cons(vt, lts))

# Assign locals to instruction destinations of a block.
def xa_be_wasm_assign_dsts(insts, i, n, loc, lvt, next, lts):
    if (i >= n):
        return [loc, lvt, next, lts]
    else:
        r = xa_be_wasm_assign_dlist(xa_air_inst_dsts(xa_air_v_inst_at(insts, i)), loc, lvt, next, lts)
        return xa_be_wasm_assign_dsts(insts, al_wrap((i + 1)), n, nth(0, r), nth(1, r), nth(2, r), nth(3, r))

# Assign locals to one destination list.
def xa_be_wasm_assign_dlist(ds, loc, lvt, next, lts):
    if (ds is None):
        return [loc, lvt, next, lts]
    else:
        nm = xa_air_v_dst_name(head(ds))
        vt = xa_be_wasm_vt(xa_air_v_dst_type(head(ds)))
        if (not (loc.get(nm) is None)):
            return xa_be_wasm_assign_dlist(tail(ds), loc, lvt, next, lts)
        else:
            return xa_be_wasm_assign_dlist(tail(ds), map_put(loc, nm, next), map_put(lvt, nm, vt), al_wrap((next + 1)), cons(vt, lts))

# Seed param locals (function params, aliased by the entry block's parameter names).
def xa_be_wasm_seed_params(fps, eps, i, loc, lvt):
    if (fps is None):
        return cons(loc, lvt)
    else:
        vt = xa_be_wasm_vt(xa_air_v_param_type(head(fps)))
        l1 = map_put(loc, xa_air_v_param_name(head(fps)), i)
        v1 = map_put(lvt, xa_air_v_param_name(head(fps)), vt)
        l2 = (map_put(l1, xa_air_v_param_name(head(eps)), i) if pairp(eps) else l1)
        v2 = (map_put(v1, xa_air_v_param_name(head(eps)), vt) if pairp(eps) else v1)
        return xa_be_wasm_seed_params(tail(fps), (tail(eps) if pairp(eps) else None), al_wrap((i + 1)), l2, v2)

# Peak stage-slot need of one instruction.
def xa_be_wasm_inst_stage(ins, mc):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    if (al_equal(op, "call.clo") or al_equal(op, "h.mv.call")):
        return al_wrap((xa_list_len(args) - 1))
    elif (al_equal(op, "call.rt") or al_equal(op, "call") or al_equal(op, "call.u")):
        if al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(args), mc)):
            return al_wrap((xa_list_len(args) - 1))
        else:
            return 0
    elif al_equal(op, "h.arena.exit"):
        if (xa_list_len(xa_air_inst_dsts(ins)) > 1):
            return xa_list_len(args)
        else:
            return 0
    else:
        return 0

# Peak stage-slot need of a terminator.
def xa_be_wasm_term_stage(tm, mc):
    if (tm is None):
        return 0
    else:
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        if al_equal(op, "tailcall.clo"):
            return al_wrap((xa_list_len(args) - 1))
        elif (al_equal(op, "tailcall.rt") or al_equal(op, "tailcall") or al_equal(op, "tailcall.u")):
            if al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(args), mc)):
                return al_wrap((xa_list_len(args) - 1))
            else:
                return 0
        elif (al_equal(op, "trap") and al_equal(str(xa_air_v_op_arg1(head(args))), "user")):
            return al_wrap((xa_list_len(args) - 1))
        else:
            return 0

# Scan a function for stage need, alloca offsets (16-byte aligned), fp.get use and non-tail calls:
# (S R alloca-map fp-p calls-p).
def xa_be_wasm_scan_fn(blks, i, n, mc, s, r, am, fpp, cp):
    if (i >= n):
        return [s, r, am, fpp, cp]
    else:
        b = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(b)
        res = xa_be_wasm_scan_insts(insts, 0, xa_air_v_ninsts(insts), mc, s, r, am, fpp, cp)
        s2 = (
            lambda ts:
                (ts if (ts > nth(0, res)) else nth(0, res))
        )(xa_be_wasm_term_stage(xa_air_blk_term(b), mc))
        return xa_be_wasm_scan_fn(blks, al_wrap((i + 1)), n, mc, s2, nth(1, res), nth(2, res), nth(3, res), nth(4, res))

# True for the AIR ops lowered to a wasm call that keeps the caller's engine frame live while the callee runs
# (direct, runtime, closure and host import calls; tail calls are terminators and reuse the frame).
def xa_be_wasm_call_op_p(op):
    return (
        al_equal(op, "call") or
        (
            al_equal(op, "call.u") or
            (
                al_equal(op, "call.rt") or
                (
                    al_equal(op, "call.clo") or
                    (al_equal(op, "h.mv.call") or (al_equal(op, "call.ext") or al_equal(op, "call.ext.raw")))
                )
            )
        )
    )

# Shadow-stack bytes a function that makes calls reserves for its own engine frame: 10 bytes per wasm param or local
# plus 128, 16-aligned. V8's baseline frames measure about 8.3 bytes per local, so the 960 KiB above the red zone
# holds less recursion than V8's default 984 KiB stack, and deep Alien recursion raises the recoverable Stack overflow
# error before the engine could raise an uncatchable RangeError that skips every export-c cleanup.
def xa_be_wasm_native_reserve(nvars):
    return xa_be_wasm_align(al_wrap((al_wrap((10 * nvars)) + 128)), 16)

# Scan instructions of one block (see xa-be-wasm-scan-fn).
def xa_be_wasm_scan_insts(insts, i, n, mc, s, r, am, fpp, cp):
    if (i >= n):
        return [s, r, am, fpp, cp]
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        st = xa_be_wasm_inst_stage(ins, mc)
        s1 = (st if (st > s) else s)
        alloca_p = al_equal(op, "l.alloca")
        asz = (
            (
                lambda a0:
                    xa_be_wasm_align((xa_air_v_op_arg1(a0) if al_eq(xa_air_v_op_tag(a0), sym("imm-i")) else 8), 16)
            )(head(xa_air_inst_args(ins)))
            if al_truthy(alloca_p)
            else 0
        )
        am1 = (map_put(am, xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), r) if al_truthy(alloca_p) else am)
        return xa_be_wasm_scan_insts(insts, al_wrap((i + 1)), n, mc, s1, al_wrap((r + asz)), am1, (fpp if al_truthy(fpp) else al_equal(op, "l.fp.get")), (cp if al_truthy(cp) else xa_be_wasm_call_op_p(op)))

# Map block index -> parameter names (entry block uses its own parameter names, aliased to function params).
def xa_be_wasm_bparams(blks, i, n, m):
    if (i >= n):
        return m
    else:
        return xa_be_wasm_bparams(blks, al_wrap((i + 1)), n, map_put(m, i, xa_be_wasm_param_names(xa_air_blk_params(xa_air_v_blk_at(blks, i)), None)))

# Mark forward targets that need a label and backward targets that need a dispatcher case, excluding entry.
def xa_be_wasm_label_targets(succs, i, min_j, marks, back):
    if (succs is None):
        return cons(marks, back)
    else:
        j = head(succs)
        if (j <= i):
            return xa_be_wasm_label_targets(tail(succs), i, min_j, (marks if al_num_eq(j, 0) else map_put(marks, j, True)), map_put(back, j, True))
        elif (j >= min_j):
            return xa_be_wasm_label_targets(tail(succs), i, min_j, map_put(marks, j, True), back)
        else:
            return xa_be_wasm_label_targets(tail(succs), i, min_j, marks, back)

# Ignore normal fallthroughs and native 2-block loop bodies. An immediate successor of a switch can still be the target of a nested arm.
def xa_be_wasm_label_marks(blks, infos, nlb, i, n, layout):
    if (i >= n):
        return layout
    elif (not (nlb.get(i) is None)):
        return xa_be_wasm_label_marks(blks, infos, nlb, al_wrap((i + 1)), n, layout)
    else:
        tm = xa_air_blk_term(xa_air_v_blk_at(blks, i))
        min_j = (
            al_wrap((i + 1))
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "switch"))
            else al_wrap((i + 2))
        )
        return xa_be_wasm_label_marks(blks, infos, nlb, al_wrap((i + 1)), n, xa_be_wasm_label_targets(nth(0, infos.get(i)), i, min_j, head(layout), tail(layout)))

# Map each block to the prefix count of used labels through its entry.
def xa_be_wasm_label_levels(marks, i, n, level, acc):
    if (i >= n):
        return acc
    else:
        level1 = (level if (marks.get(i) is None) else al_wrap((level + 1)))
        return xa_be_wasm_label_levels(marks, al_wrap((i + 1)), n, level1, map_put(acc, i, level1))

# Assign compact PCs to actual backward targets. The extra innermost block gives entry label depth 0.
def xa_be_wasm_dispatch_plan(back, levels, i, n, pc, routes, depths):
    if (i >= n):
        return cons(routes, reverse(depths))
    elif (al_num_eq(i, 0) or (not (back.get(i) is None))):
        return xa_be_wasm_dispatch_plan(back, levels, al_wrap((i + 1)), n, al_wrap((pc + 1)), map_put(routes, i, pc), cons(levels.get(i), depths))
    else:
        return xa_be_wasm_dispatch_plan(back, levels, al_wrap((i + 1)), n, pc, routes, depths)

# True when any instruction in block `insts` is a catch/try handler op requiring local-based frame epilogues.
def xa_be_wasm_insts_has_hnd_p(insts, i, n):
    if (i >= n):
        return None
    else:
        op = str(xa_air_inst_op(xa_air_v_inst_at(insts, i)))
        if (al_equal(op, "h.catch.enter") or
            al_equal(op, "h.catch.exit") or
            al_equal(op, "l.catch.enter") or
            al_equal(op, "h.try") or
            al_equal(op, "l.try")):
            return True
        else:
            return xa_be_wasm_insts_has_hnd_p(insts, al_wrap((i + 1)), n)

# True when any block in `blks` is a catch handler or contains a catch/try handler instruction.
def xa_be_wasm_fn_has_hnd_p(blks, bi, nb):
    if (bi >= nb):
        return None
    else:
        blk = xa_air_v_blk_at(blks, bi)
        insts = xa_air_blk_insts(blk)
        if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) or
            al_truthy(xa_be_wasm_insts_has_hnd_p(insts, 0, xa_air_v_ninsts(insts)))):
            return True
        else:
            return xa_be_wasm_fn_has_hnd_p(blks, al_wrap((bi + 1)), nb)

# Build the function context map (locals, liveness, slots, frame layout, structured CFG, bounds plan) for an AIR fn.
def xa_be_wasm_mk_fx(fn, dm, flm, rt_p, mc):
    blks0 = xa_air_fn_blocks(fn)
    nb0 = xa_air_v_nblks(blks0)
    has_hnd = xa_be_wasm_fn_has_hnd_p(blks0, 0, nb0)
    scfg = xa_be_wasm_scfg_plan(blks0, nb0, has_hnd)
    blks = (blks0 if (scfg is None) else nth(0, scfg))
    nb = xa_air_v_nblks(blks)
    valtbl = xa_air_fn_valtbl(fn)
    fps = xa_air_fn_params(fn)
    np = xa_list_len(fps)
    eps = (xa_air_blk_params(xa_air_v_blk_at(blks, 0)) if (nb > 0) else None)
    sp = xa_be_wasm_seed_params(fps, eps, 0, {}, {})
    al = xa_be_wasm_assign_locals(blks, 0, nb, head(sp), tail(sp), np, None)
    next = nth(2, al)
    uses = xa_be_wasm_kconst_uses(blks, 0, nb, {})
    kcs = xa_be_wasm_kconst_map(blks, nb, nth(1, al), dm)
    kc = head(kcs)
    lvtbl = (
        valtbl
        if al_num_eq(al_len(tail(kcs)), 0)
        else xa_be_wasm_kconst_valtbl(map_keys(tail(kcs)), valtbl)
    )
    cfg = xa_be_wasm_cfg_info(blks, lvtbl)
    infos = nth(2, cfg)
    nloops = (xa_be_wasm_nloops(blks, infos, nth(1, cfg), nb) if (scfg is None) else cons({}, {}))
    layout = (
        xa_be_wasm_label_marks(blks, infos, tail(nloops), 0, nb, cons({}, {}))
        if (scfg is None)
        else cons(nth(2, scfg), {})
    )
    levels = (xa_be_wasm_label_levels(head(layout), 0, nb, 0, {}) if (scfg is None) else {})
    back = tail(layout)
    entry_only = (al_bool((not (scfg is None))) or al_eq(al_len(back), (0 if (back.get(0) is None) else 1)))
    dispatch = (None if al_truthy(entry_only) else xa_be_wasm_dispatch_plan(back, levels, 0, nb, 0, {}, None))
    livein = xa_be_wasm_live_fix(infos, {}, nb)
    across = xa_be_wasm_across_all(blks, infos, livein, 0, nb, lvtbl, mc.get("nogc"), {})
    sl = xa_be_wasm_assign_slots(map_keys(across), across, {}, 0)
    srm = xa_be_wasm_slot_res_map(head(sl), across, uses, blks)
    vpair = xa_be_wasm_vpair_plan(blks, nb, nth(1, al), valtbl, uses, srm, head(sl))
    mchk = xa_be_wasm_mchk_plan(blks, infos, nb, scfg, mc.get("nogc"), valtbl)
    ilb = (None if (scfg is None) else nth(4, scfg))
    use_tlim8 = (
        al_bool((not al_truthy(xa_be_wasm_o(mc, "compact")))) and
        (
            al_bool((not al_truthy(rt_p))) and
            (al_bool((not (ilb is None))) and al_bool((al_len(ilb) > 0)))
        )
    )
    bparams = xa_be_wasm_bparams(blks, 0, nb, {})
    k = tail(sl)
    scan = xa_be_wasm_scan_fn(blks, 0, nb, mc, 0, 0, {}, None, None)
    s = nth(0, scan)
    r = nth(1, scan)
    has_v128 = al_or(xa_be_wasm_has_v128_local_p(nth(3, al)), lambda: xa_be_wasm_fn_has_sdot_p(blks, 0, nb))
    temps = (
        [126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126, 126, 123, 123]
        if al_truthy(has_v128)
        else [126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126, 126]
    )
    nat = (
        xa_be_wasm_native_reserve(al_wrap((np + al_wrap((xa_list_len(temps) + xa_list_len(nth(3, al)))))))
        if al_truthy(nth(4, scan))
        else 0
    )
    framed = (
        True
        if (al_wrap((k + s)) > 0)
        else (True if (r > 0) else al_or(nth(3, scan), lambda: al_bool((nat > 0))))
    )
    rets = xa_air_fn_rets(fn)
    __th_1 = {}
    __th_2 = xa_be_wasm_mput("name", xa_air_fn_name(fn), __th_1)
    __th_3 = xa_be_wasm_mput("valtbl", valtbl, __th_2)
    __th_4 = xa_be_wasm_mput("kconst", kc, __th_3)
    __th_5 = xa_be_wasm_mput("tree", xa_be_wasm_build_trees(blks, nb, kc, srm, head(sl)), __th_4)
    __th_6 = xa_be_wasm_mput("vpair-pos", head(vpair), __th_5)
    __th_7 = xa_be_wasm_mput("dead-add16", tail(vpair), __th_6)
    __th_8 = xa_be_wasm_mput("nloop-hdr", head(nloops), __th_7)
    __th_9 = xa_be_wasm_mput("nloop-body", tail(nloops), __th_8)
    __th_10 = xa_be_wasm_mput("scfg", scfg, __th_9)
    __th_11 = xa_be_wasm_mput("in-loop-blks", ilb, __th_10)
    __th_12 = xa_be_wasm_mput("use-tlim8", use_tlim8, __th_11)
    __th_13 = xa_be_wasm_mput("mchk-skip", head(mchk), __th_12)
    __th_14 = xa_be_wasm_mput("mchk-span", tail(mchk), __th_13)
    __th_15 = xa_be_wasm_mput("lvtbl", lvtbl, __th_14)
    __th_16 = xa_be_wasm_mput("loc", nth(0, al), __th_15)
    __th_17 = xa_be_wasm_mput("lvt", nth(1, al), __th_16)
    __th_18 = xa_be_wasm_mput("ltypes", xa_be_wasm_revcat(temps, nth(3, al)), __th_17)
    __th_19 = xa_be_wasm_mput("ta", next, __th_18)
    __th_20 = xa_be_wasm_mput("tb", al_wrap((next + 1)), __th_19)
    __th_21 = xa_be_wasm_mput("tc", al_wrap((next + 2)), __th_20)
    __th_22 = xa_be_wasm_mput("tf", al_wrap((next + 3)), __th_21)
    __th_23 = xa_be_wasm_mput("tf2", al_wrap((next + 4)), __th_22)
    __th_24 = xa_be_wasm_mput("tg", al_wrap((next + 5)), __th_23)
    __th_25 = xa_be_wasm_mput("tg2", al_wrap((next + 6)), __th_24)
    __th_26 = xa_be_wasm_mput("ti", al_wrap((next + 7)), __th_25)
    __th_27 = xa_be_wasm_mput("ti2", al_wrap((next + 8)), __th_26)
    __th_28 = xa_be_wasm_mput("tpc", al_wrap((next + 9)), __th_27)
    __th_29 = xa_be_wasm_mput("tsb", al_wrap((next + 10)), __th_28)
    __th_30 = xa_be_wasm_mput("tlow", al_wrap((next + 11)), __th_29)
    __th_31 = xa_be_wasm_mput("tprev", al_wrap((next + 12)), __th_30)
    __th_32 = xa_be_wasm_mput("tlim8", al_wrap((next + 13)), __th_31)
    __th_33 = xa_be_wasm_mput("tv0", (al_wrap((next + 14)) if al_truthy(has_v128) else None), __th_32)
    __th_34 = xa_be_wasm_mput("tv1", (al_wrap((next + 15)) if al_truthy(has_v128) else None), __th_33)
    __th_35 = xa_be_wasm_mput("slots", head(sl), __th_34)
    __th_36 = xa_be_wasm_mput("slot-res", srm, __th_35)
    __th_37 = xa_be_wasm_mput("K", k, __th_36)
    __th_38 = xa_be_wasm_mput("S", s, __th_37)
    __th_39 = xa_be_wasm_mput("N", al_wrap((k + s)), __th_38)
    __th_40 = xa_be_wasm_mput("R", al_wrap((xa_be_wasm_align(r, 16) + nat)), __th_39)
    __th_41 = xa_be_wasm_mput("alloca", nth(2, scan), __th_40)
    __th_42 = xa_be_wasm_mput("framed", framed, __th_41)
    __th_43 = xa_be_wasm_mput("has-hnd", has_hnd, __th_42)
    __th_44 = xa_be_wasm_mput("noguard", xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "noguard"), __th_43)
    __th_45 = xa_be_wasm_mput("across", across, __th_44)
    __th_46 = xa_be_wasm_mput("ssync", xa_be_wasm_ssync_skip(blks, infos, nb, across, bparams), __th_45)
    __th_47 = xa_be_wasm_mput("bidx", nth(1, cfg), __th_46)
    __th_48 = xa_be_wasm_mput("bparams", bparams, __th_47)
    __th_49 = xa_be_wasm_mput("nb", nb, __th_48)
    __th_50 = xa_be_wasm_mput("back", al_bool((al_len(back) > 0)), __th_49)
    __th_51 = xa_be_wasm_mput("dispatch", head(dispatch), __th_50)
    __th_52 = xa_be_wasm_mput("dispatch-depths", tail(dispatch), __th_51)
    __th_53 = xa_be_wasm_mput("label-levels", levels, __th_52)
    __th_54 = xa_be_wasm_mput("nlabels", al_len(head(layout)), __th_53)
    __th_55 = xa_be_wasm_mput(
        "res",
        (
            lambda info:
                (xa_be_wasm_res_vts(rets) if (info is None) else xa_be_wasm_info_rvts(info))
        )((None if (mc.get("fns") is None) else xa_be_wasm_fn_info(xa_air_fn_name(fn), mc))),
        __th_54
    )
    __th_56 = xa_be_wasm_mput("rets", rets, __th_55)
    __th_57 = xa_be_wasm_mput("dm", dm, __th_56)
    __th_58 = xa_be_wasm_mput("flm", flm, __th_57)
    return xa_be_wasm_mput("rt-p", rt_p, __th_58)

# Emit one block's instructions and terminator, wrapping native 2-block loops in a direct Wasm `loop ... br 0 ... end`.
def xa_be_wasm_emit_blk(b, bi, fx, mc, acc):
    hdr = fx.get("nloop-hdr").get(bi)
    body_h = fx.get("nloop-body").get(bi)
    a0 = (acc if (hdr is None) else xa_obj_wasm_loop(64, acc))
    insts = xa_air_blk_insts(b)
    r = xa_be_wasm_emit_insts(insts, 0, xa_air_v_ninsts(insts), bi, fx, mc, a0)
    tm = xa_air_blk_term(b)
    r1 = (cons(xa_obj_wasm_unreachable(head(r)), tail(r)) if (tm is None) else (xa_be_wasm_emit_nloop_br(tm, bi, fx, tail(r), head(r)) if (not (hdr is None)) else (xa_be_wasm_emit_nloop_back(tm, body_h, fx, tail(r), head(r)) if (not (body_h is None)) else xa_be_wasm_lower_term(tm, bi, fx, tail(r), head(r)))))
    if (body_h is None):
        return r1
    else:
        return cons(xa_obj_wasm_end(head(r1)), tail(r1))

# Emit a block's instructions in order (skipping treed or fused-add16 defs, and fusing paired 2x128-bit vector accesses).
def xa_be_wasm_emit_insts(insts, i, n, bi, fx, mc, acc):
    if (i >= n):
        return cons(acc, mc)
    else:
        ins = xa_air_v_inst_at(insts, i)
        ds = xa_air_inst_dsts(ins)
        dn = (xa_air_v_dst_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        if ((not (dn is None)) and
            ((not (xa_be_wasm_tree_of(dn, fx) is None)) or (not (fx.get("dead-add16").get(dn) is None)))):
            return xa_be_wasm_emit_insts(insts, al_wrap((i + 1)), n, bi, fx, mc, acc)
        elif (not (fx.get("vpair-pos").get(al_wrap((al_wrap((bi * 4294967296)) + i))) is None)):
            r = xa_be_wasm_emit_vpair(ins, xa_air_v_inst_at(insts, al_wrap((i + 1))), fx, mc, acc)
            return xa_be_wasm_emit_insts(insts, al_wrap((i + 2)), n, bi, fx, tail(r), head(r))
        else:
            src = xa_air_inst_src(ins)
            acc0 = (
                cons([sym("dbg"), src], acc)
                if ((not (src is None)) and (not (xa_be_wasm_o(mc, "dbg") is None)))
                else acc
            )
            r = xa_be_wasm_lower_inst(ins, bi, i, fx, mc, acc0)
            a1 = (
                xa_obj_wasm_local_set(fx.get("tlim8"), xa_obj_wasm_global_get(xa_be_wasm_g_lim(8), head(r)))
                if (al_truthy(fx.get("use-tlim8")) and al_truthy(xa_be_wasm_may_grow_p(ins, tail(r).get("nogc"))))
                else head(r)
            )
            return xa_be_wasm_emit_insts(insts, al_wrap((i + 1)), n, bi, fx, tail(r), a1)

# Emit all blocks in order, closing a Wasm label only when the next block has one.
def xa_be_wasm_emit_blks(blks, i, n, fx, mc, acc):
    if (i >= n):
        return cons(acc, mc)
    else:
        r = xa_be_wasm_emit_blk(xa_air_v_blk_at(blks, i), i, fx, mc, acc)
        close = (
            al_bool((i < al_wrap((n - 1)))) and
            al_bool((xa_be_wasm_label_level(fx, i) < xa_be_wasm_label_level(fx, al_wrap((i + 1)))))
        )
        a1 = (xa_obj_wasm_end(head(r)) if al_truthy(close) else head(r))
        return xa_be_wasm_emit_blks(blks, al_wrap((i + 1)), n, fx, tail(r), a1)

# Open k nested void blocks.
def xa_be_wasm_open_blocks(k, acc):
    if (k <= 0):
        return acc
    else:
        return xa_be_wasm_open_blocks(al_wrap((k - 1)), xa_obj_wasm_block(64, acc))

# Force a collection at the slow allocator boundary when the host enables the test mode.
def xa_be_wasm_alloc_pro(nm, mc, acc):
    if al_equal(nm, "rt_alloc"):
        __th_1 = acc
        __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_1)
        __th_3 = xa_obj_wasm_if(64, __th_2)
        __th_4 = xa_obj_wasm_local_get(0, __th_3)
        __th_5 = xa_be_wasm_rcall(xa_be_wasm_fidx("rt_alloc_slow", mc), mc, __th_4)
        return xa_obj_wasm_end(__th_5)
    elif al_equal(nm, "rt_b_cons"):
        __th_1 = acc
        __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_1)
        __th_3 = xa_obj_wasm_if(64, __th_2)
        __th_4 = xa_obj_wasm_local_get(0, __th_3)
        __th_5 = xa_obj_wasm_local_get(1, __th_4)
        __th_6 = xa_be_wasm_rcall(xa_be_wasm_fidx("rt_cons_slow", mc), mc, __th_5)
        return xa_obj_wasm_end(__th_6)
    elif al_equal(nm, "rt_alloc_slow"):
        __th_1 = acc
        __th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), __th_1)
        __th_3 = xa_obj_wasm_if(64, __th_2)
        __th_4 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_gc_entry", mc), __th_3)
        __th_5 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress_count(), __th_4)
        __th_6 = xa_obj_wasm_i64_const(1, __th_5)
        __th_7 = xa_obj_wasm_op(124, __th_6)
        __th_8 = xa_obj_wasm_global_set(xa_be_wasm_g_gc_stress_count(), __th_7)
        return xa_obj_wasm_end(__th_8)
    else:
        return acc

# Enter the loop's first block or the block selected by a previously taken backward edge.
def xa_be_wasm_emit_dispatch(fx, acc):
    depths = fx.get("dispatch-depths")
    if (depths is None):
        return acc
    else:
        __th_1 = acc
        __th_2 = xa_obj_wasm_block(64, __th_1)
        __th_3 = xa_obj_wasm_local_get(fx.get("tpc"), __th_2)
        __th_4 = xa_obj_wasm_br_table(depths, 0, __th_3)
        return xa_obj_wasm_end(__th_4)

# Spill entry parameters that are slot-resident into their shadow slots once after the frame prologue.
def xa_be_wasm_init_slot_params_loop(fps, eps, i, srm, tsb, acc):
    if (fps is None):
        return acc
    else:
        fnm = xa_air_v_param_name(head(fps))
        enm = (xa_air_v_param_name(head(eps)) if pairp(eps) else None)
        k1 = srm.get(fnm)
        k2 = (srm.get(enm) if ((not (enm is None)) and (not al_equal(enm, fnm))) else None)
        a1 = (
            acc
            if (k1 is None)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_obj_wasm_mem(55, 3, al_wrap((8 * k1)), __th_3)
                            )(xa_obj_wasm_local_get(i, __th_2))
                    )(xa_obj_wasm_local_get(tsb, __th_1))
            )(acc)
        )
        a2 = (
            a1
            if (k2 is None)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_obj_wasm_mem(55, 3, al_wrap((8 * k2)), __th_3)
                            )(xa_obj_wasm_local_get(i, __th_2))
                    )(xa_obj_wasm_local_get(tsb, __th_1))
            )(a1)
        )
        return xa_be_wasm_init_slot_params_loop(tail(fps), (tail(eps) if pairp(eps) else None), al_wrap((i + 1)), srm, tsb, a2)

# Spill any slot-resident entry parameters into their shadow slots before entering the CFG loop.
def xa_be_wasm_init_slot_params(fn, fx, acc):
    srm = fx.get("slot-res")
    if ((srm is None) or al_num_eq(al_len(srm), 0)):
        return acc
    else:
        blks = xa_air_fn_blocks(fn)
        eps = (xa_air_blk_params(xa_air_v_blk_at(blks, 0)) if (xa_air_v_nblks(blks) > 0) else None)
        return xa_be_wasm_init_slot_params_loop(xa_air_fn_params(fn), eps, 0, srm, fx.get("tsb"), acc)

# Emit the whole function body (prologue + structured reducible CFG or fallback dispatcher), returning (body-rev . mc).
def xa_be_wasm_emit_body(fn, fx, mc):
    if (not (fx.get("scfg") is None)):
        return xa_be_wasm_scfg_emit_body(fn, fx, mc)
    else:
        blks = xa_air_fn_blocks(fn)
        a0 = xa_be_wasm_init_slot_params(fn, fx, xa_be_wasm_pro(fx, mc, xa_be_wasm_alloc_pro(xa_air_fn_name(fn), mc, None)))
        back = fx.get("back")
        a1 = xa_be_wasm_open_blocks(fx.get("nlabels"), (xa_obj_wasm_loop(64, a0) if al_truthy(back) else a0))
        r = xa_be_wasm_emit_blks(blks, 0, fx.get("nb"), fx, mc, xa_be_wasm_emit_dispatch(fx, a1))
        a2 = (xa_obj_wasm_end(head(r)) if al_truthy(back) else head(r))
        return cons(xa_obj_wasm_unreachable(a2), tail(r))

# Compile one AIR function to (list name type-params type-results locals body-rev), threading mc. Dual-width AVX2
# selects legalize to 2x128-bit SIMD128 loops (failing closed to xa-air-opt-lv-avx2-strip-fn on unsupported shapes);
# under --wasm-no-simd they strip to 128-bit, scalarize 128-bit copies, and reject any remaining v128 value.
def xa_be_wasm_compile_fn(fn00, dm, flm, rt_p, mc):
    ns = xa_be_wasm_o(mc, "no-simd")
    leaf = (xa_be_wasm_media_leaf_rec(xa_air_fn_name(fn00), ns) if al_truthy(rt_p) else None)
    if (not (leaf is None)):
        return cons(leaf, mc)
    else:
        fn0 = (xa_air_opt_lv_avx2_strip_fn(fn00) if al_truthy(ns) else xa_be_wasm_w256_fn(fn00, mc))
        fn1 = (xa_be_wasm_nosimd_fn(fn0) if al_truthy(ns) else fn0)
        fn = xa_be_wasm_prune_fn(fn1)
        nm = xa_air_fn_name(fn)
        pv = xa_be_wasm_param_vts(xa_air_fn_params(fn), None)
        msg = xa_be_wasm_fn_unsup(fn, mc)
        if (not (msg is None)):
            raise RuntimeError(("unsupported on wasm32: " + msg + " in " + str(nm)))
        else:
            fx = xa_be_wasm_mk_fx(fn, dm, flm, rt_p, mc)
            _ = (
                raise_err(("unsupported on wasm32 with --wasm-no-simd: v128 value in " + str(nm)))
                if (al_truthy(ns) and
                    (al_truthy(xa_air_v_in_list_p(123, pv)) or
                        al_truthy(xa_air_v_in_list_p(123, fx.get("res"))) or
                        al_truthy(xa_air_v_in_list_p(123, fx.get("ltypes")))))
                else True
            )
            r = xa_be_wasm_emit_body(fn, fx, mc)
            mc1 = xa_obj_wasm_rec_dbg_vmap(tail(r), rt_p, nm, fn, fx, pv)
            return cons([nm, pv, fx.get("res"), reverse(fx.get("ltypes")), head(r)], mc1)

# Add one reference to each of names in the count map m.
def xa_be_wasm_ns_bump(names, m):
    if (names is None):
        return m
    else:
        c = m.get(head(names))
        return xa_be_wasm_ns_bump(tail(names), map_put(m, head(names), (1 if (c is None) else al_wrap((c + 1)))))

# --wasm-no-simd use counts of a block's instructions, threading (all references, v.store value references, names
# defined by 128-bit v.load).
def xa_be_wasm_ns_count_insts(insts, i, n, c):
    if (i >= n):
        return c
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        d = head(xa_air_inst_dsts(ins))
        v = (nth(3, args) if al_equal(op, "v.store") else None)
        return xa_be_wasm_ns_count_insts(insts, al_wrap((i + 1)), n, [
            xa_be_wasm_ns_bump(xa_be_wasm_ops_vars(args, None), nth(0, c)),
            (
                xa_be_wasm_ns_bump([nth(1, v)], nth(1, c))
                if al_eq(xa_air_v_op_tag(v), sym("var"))
                else nth(1, c)
            ),
            (
                map_put(nth(2, c), xa_air_v_dst_name(d), True)
                if (al_equal(op, "v.load") and al_truthy(xa_be_wasm_v128_ty_p(xa_air_v_dst_type(d))))
                else nth(2, c)
            )
        ])

# Use counts of all blocks, terminator operands included.
def xa_be_wasm_ns_count(blks, i, n, c):
    if (i >= n):
        return c
    else:
        b = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(b)
        c1 = xa_be_wasm_ns_count_insts(insts, 0, xa_air_v_ninsts(insts), c)
        tm = xa_air_blk_term(b)
        return xa_be_wasm_ns_count(blks, al_wrap((i + 1)), n, (
            c1
            if (tm is None)
            else cons(xa_be_wasm_ns_bump(xa_be_wasm_ops_vars(xa_air_term_args(tm), None), head(c1)), tail(c1))
        ))

# Whether 128-bit value nm is scalarized: a v.load result whose every reference is a v.store value.
def xa_be_wasm_ns_p(nm, c):
    return (
        (al_equal((nth(0, c)).get(nm), (nth(1, c)).get(nm)) if al_truthy((nth(2, c)).get(nm)) else None)
        if (not (nm is None))
        else None
    )

# Rewrite a scalarized v.load (v.store) into two i64 l.load (l.store) at off and off + 8, adding the offset in a
# fresh i64 when it is not an immediate. Returns (insts-rev . valtbl).
def xa_be_wasm_ns_split(ins, nm, bi, i, vt, acc):
    args = xa_air_inst_args(ins)
    ld = al_equal(str(xa_air_inst_op(ins)), "v.load")
    off = nth(2, args)
    imm = al_eq(xa_air_v_op_tag(off), sym("imm-i"))
    tmp = (str(nm) + ("%o" + (str(bi) + ("_" + str(i)))))
    off8 = ([sym("imm-i"), (nth(1, off) + 8)] if al_truthy(imm) else [sym("var"), tmp])
    pre = (
        acc
        if al_truthy(imm)
        else cons(xa_air_mk_inst([[tmp, "i64"]], "l.add", [off, [sym("imm-i"), 8]], None, None, None), acc)
    )
    lo = (str(nm) + "%lo")
    hi = (str(nm) + "%hi")
    ty = [sym("imm-type"), "i64"]
    base = nth(1, args)
    vt0 = (vt if al_truthy(imm) else xa_be_wasm_mput(tmp, [tmp, "i64", None], vt))
    vt1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_wasm_mput(hi, [hi, "i64", None], __th_2)
            )(xa_be_wasm_mput(lo, [lo, "i64", None], __th_1))
    )(vt0)
    return cons(
        (
            cons(
                xa_air_mk_inst([[hi, "i64"]], "l.load", [ty, base, off8], None, None, None),
                cons(xa_air_mk_inst([[lo, "i64"]], "l.load", [ty, base, off], None, None, None), pre)
            )
            if al_truthy(ld)
            else cons(
                xa_air_mk_inst(None, "l.store", [ty, base, off8, [sym("var"), hi]], None, None, None),
                cons(xa_air_mk_inst(None, "l.store", [ty, base, off, [sym("var"), lo]], None, None, None), pre)
            )
        ),
        vt1
    )

# Scalarize one block's instructions. Returns (insts-rev . valtbl).
def xa_be_wasm_ns_insts(insts, i, n, bi, c, vt, acc):
    if (i >= n):
        return cons(acc, vt)
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        v = nth(3, xa_air_inst_args(ins))
        nm = (xa_air_v_dst_name(head(xa_air_inst_dsts(ins))) if al_equal(op, "v.load") else (nth(1, v) if (al_equal(op, "v.store") and al_eq(xa_air_v_op_tag(v), sym("var"))) else None))
        r = (
            xa_be_wasm_ns_split(ins, nm, bi, i, vt, acc)
            if al_truthy(xa_be_wasm_ns_p(nm, c))
            else cons(cons(ins, acc), vt)
        )
        return xa_be_wasm_ns_insts(insts, al_wrap((i + 1)), n, bi, c, tail(r), head(r))

# Scalarize every block. Returns (blocks-rev . valtbl).
def xa_be_wasm_ns_blks(blks, i, n, c, vt, acc):
    if (i >= n):
        return cons(acc, vt)
    else:
        b = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(b)
        r = xa_be_wasm_ns_insts(insts, 0, xa_air_v_ninsts(insts), i, c, vt, None)
        b1 = xa_air_mk_blk(
            xa_air_blk_id(b),
            xa_air_blk_name(b),
            xa_air_blk_params(b),
            xa_air_list_to_vec(reverse(head(r))),
            xa_air_blk_term(b),
            xa_air_blk_attrs(b)
        )
        return xa_be_wasm_ns_blks(blks, al_wrap((i + 1)), n, c, tail(r), cons(b1, acc))

# --wasm-no-simd: lower the 128-bit copies of the runtime (a v.load feeding only v.stores, as in the GC's object
# moves) to scalar i64 loads and stores; any other vector code is left for the fail-closed pre-scan.
def xa_be_wasm_nosimd_fn(fn):
    blks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blks)
    c = xa_be_wasm_ns_count(blks, 0, nb, [{}, {}, {}])
    if al_num_eq(al_len(nth(2, c)), 0):
        return fn
    else:
        r = xa_be_wasm_ns_blks(blks, 0, nb, c, (lambda vt: ({} if (vt is None) else vt))(xa_air_fn_valtbl(fn)), None)
        return xa_air_mk_fn(
            xa_air_fn_name(fn),
            xa_air_fn_params(fn),
            xa_air_fn_rets(fn),
            xa_air_fn_effects(fn),
            xa_air_fn_caps(fn),
            xa_air_list_to_vec(reverse(head(r))),
            tail(r),
            xa_air_fn_valord(fn),
            xa_air_fn_blkidx(fn),
            xa_air_fn_attrs(fn)
        )

# Compile a list of AIR functions, accumulating compiled records (reversed).
def xa_be_wasm_compile_fns(fns, dm, flm, rt_p, mc, acc):
    if (fns is None):
        return cons(acc, mc)
    else:
        r = xa_be_wasm_compile_fn(head(fns), dm, flm, rt_p, mc)
        return xa_be_wasm_compile_fns(tail(fns), dm, flm, rt_p, tail(r), cons(head(r), acc))

# (ety lanes lane-bytes bytes) of a 16-byte AIR vector type, failing closed on any other type or width: wasm32
# SIMD128 has only 128-bit vectors (256-bit AIR vectors are x86-64 AVX only).
def xa_be_wasm_vinfo(vty):
    if (pairp(vty) and al_eq(head(vty), sym("vec")) and al_num_eq(nth(3, xa_be_a64_vec_info(vty)), 16)):
        return xa_be_a64_vec_info(vty)
    else:
        raise RuntimeError(("unsupported on wasm32: " + (format_sexp(vty) + " is not a 128-bit vector type")))

# Declared AIR type of operand op (a vector variable's (vec T N) type).
def xa_be_wasm_vop_ty(op, fx):
    return xa_air_v_op_type(op, fx.get("valtbl"))

# Whether a lane element type is f32 or f64.
def xa_be_wasm_vfl_p(ety):
    return (al_equal(ety, "f32") or al_equal(ety, "f64"))

# SIMD128 sub-opcode of a lane-wise binary AIR op on element type ety, or nil where the op needs an expansion
# (float and i64 min/max, i8 multiply). Integer compares and min/max are signed.
def xa_be_wasm_vbin_code(op, ety):
    k = (0 if al_equal(ety, "i8") else (1 if al_equal(ety, "i16") else (2 if al_equal(ety, "i32") else (3 if al_equal(ety, "i64") else (4 if al_equal(ety, "f32") else 5)))))
    return xa_be_wasm_str_case(
        op,
        "v.add"(nth(k, [110, 142, 174, 206, 228, 240])),
        "v.sub"(nth(k, [113, 145, 177, 209, 229, 241])),
        "v.mul"(nth(k, [None, 149, 181, 213, 230, 242])),
        "v.div"(nth(k, [None, None, None, None, 231, 243])),
        "v.cmpeq"(nth(k, [35, 45, 55, 214, 65, 71])),
        "v.cmpgt"(nth(k, [39, 49, 59, 217, 68, 74])),
        "v.min"(nth(k, [118, 150, 182, None, None, None])),
        "v.max"(nth(k, [120, 152, 184, None, None, None])),
        "v.and"(78),
        "v.or"(80),
        "v.xor"(81),
        else_(None)
    )

# Push vector operands x then y and apply SIMD128 sub-opcode code. Returns (acc . mc).
def xa_be_wasm_vpush2(x, y, code, fx, mc, acc):
    r0 = xa_be_wasm_op(x, 123, None, fx, mc, acc)
    r1 = xa_be_wasm_op(y, 123, None, fx, tail(r0), head(r0))
    return cons(xa_obj_wasm_simd(code, head(r1)), tail(r1))

# pmin/pmax sub-opcode for f32/f64 lanes, applied to (b, a): pmin(b, a) = (a < b) ? a : b and pmax(b, a) =
# (a > b) ? a : b, exactly AIR float v.min/v.max (b on NaN or equal lanes, like minps/maxps with a as destination).
def xa_be_wasm_vfmm_code(min_p, ety):
    if al_equal(ety, "f32"):
        if al_truthy(min_p):
            return 234
        else:
            return 235
    elif al_truthy(min_p):
        return 246
    else:
        return 247

# i64x2 signed min/max: v128.bitselect(a, b, i64x2.gt_s(b, a)) for min, bitselect(a, b, gt_s(a, b)) for max.
def xa_be_wasm_emit_v_i64mm(min_p, a, b, fx, mc, acc):
    r0 = xa_be_wasm_op(a, 123, None, fx, mc, acc)
    r1 = xa_be_wasm_op(b, 123, None, fx, tail(r0), head(r0))
    r2 = (
        xa_be_wasm_vpush2(b, a, 217, fx, tail(r1), head(r1))
        if al_truthy(min_p)
        else xa_be_wasm_vpush2(a, b, 217, fx, tail(r1), head(r1))
    )
    return cons(xa_obj_wasm_simd(82, head(r2)), tail(r2))

# i8x16 wrapping multiply: the even (low) bytes of the i16x8.extmul_low/high_i8x16_s products, by one shuffle.
def xa_be_wasm_emit_v_i8mul(a, b, fx, mc, acc):
    r0 = xa_be_wasm_vpush2(a, b, 156, fx, mc, acc)
    r1 = xa_be_wasm_vpush2(a, b, 157, fx, tail(r0), head(r0))
    return cons(
        xa_obj_wasm_simd_bytes(13, [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30], head(r1)),
        tail(r1)
    )

# Push a lane-wise binary v.* op (add sub mul div min max and or xor cmpeq cmpgt) onto the Wasm stack, keeping
# the exact AIR operand order of every float op so NaN payload selection matches the scalar -O1 code.
def xa_be_wasm_push_vbin(ins, op, fx, mc, acc):
    args = xa_air_inst_args(ins)
    a = nth(0, args)
    b = nth(1, args)
    ety = nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(a, fx)))
    code = xa_be_wasm_vbin_code(op, ety)
    mm = (al_equal(op, "v.min") or al_equal(op, "v.max"))
    if (not (code is None)):
        return xa_be_wasm_vpush2(a, b, code, fx, mc, acc)
    elif (al_truthy(mm) and al_truthy(xa_be_wasm_vfl_p(ety))):
        return xa_be_wasm_vpush2(b, a, xa_be_wasm_vfmm_code(al_equal(op, "v.min"), ety), fx, mc, acc)
    elif (al_truthy(mm) and al_equal(ety, "i64")):
        return xa_be_wasm_emit_v_i64mm(al_equal(op, "v.min"), a, b, fx, mc, acc)
    elif (al_equal(op, "v.mul") and al_equal(ety, "i8")):
        return xa_be_wasm_emit_v_i8mul(a, b, fx, mc, acc)
    else:
        raise RuntimeError(("unsupported on wasm32: " + (op + (" on " + ety))))

# Lower a lane-wise binary v.* op into its v128 destination.
def xa_be_wasm_emit_vbin(ins, op, fx, mc, acc):
    d0 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    r = xa_be_wasm_push_vbin(ins, op, fx, mc, acc)
    return cons(xa_be_wasm_set(d0, 123, fx, head(r)), tail(r))

# Push `v.sqrt` of `(vec f32 4)` (`f32x4.sqrt`, 227) or `(vec f64 2)` (`f64x2.sqrt`, 239) onto the Wasm stack.
def xa_be_wasm_push_vsqrt(ins, fx, mc, acc):
    src = head(xa_air_inst_args(ins))
    ety = nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx)))
    code = (227 if al_equal(ety, "f32") else (239 if al_equal(ety, "f64") else raise_err(("unsupported on wasm32: v.sqrt on " + ety))))
    r = xa_be_wasm_op(src, 123, None, fx, mc, acc)
    return cons(xa_obj_wasm_simd(code, head(r)), tail(r))

# Lower `v.sqrt` into its v128 destination, lane-wise IEEE-754 exactly like `l.fsqrt`.
def xa_be_wasm_emit_vsqrt(ins, fx, mc, acc):
    d0 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    r = xa_be_wasm_push_vsqrt(ins, fx, mc, acc)
    return cons(xa_be_wasm_set(d0, 123, fx, head(r)), tail(r))

# Push lane k of float vector op as an f64 (f32 lanes promoted exactly). Returns (acc . mc).
def xa_be_wasm_vlane_f64(op, ety, k, fx, mc, acc):
    r = xa_be_wasm_op(op, 123, None, fx, mc, acc)
    return cons(
        (
            cons(187, xa_obj_wasm_simd_lane(31, k, head(r)))
            if al_equal(ety, "f32")
            else xa_obj_wasm_simd_lane(33, k, head(r))
        ),
        tail(r)
    )

# Push lane k of integer vector op as an i64, sign-extended from the lane width. Returns (acc . mc).
def xa_be_wasm_vlane_i64(op, ety, k, fx, mc, acc):
    r = xa_be_wasm_op(op, 123, None, fx, mc, acc)
    return cons(
        xa_be_wasm_str_case(
            ety,
            "i8"(cons(172, xa_obj_wasm_simd_lane(21, k, head(r)))),
            "i16"(cons(172, xa_obj_wasm_simd_lane(24, k, head(r)))),
            "i32"(cons(172, xa_obj_wasm_simd_lane(27, k, head(r)))),
            else_(xa_obj_wasm_simd_lane(29, k, head(r)))
        ),
        tail(r)
    )

# Prepend n lanes of the eb-byte little-endian two's-complement image of integer v (v128.const immediate bytes).
def xa_be_wasm_vconst_rep(v, eb, n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_be_wasm_vconst_rep(v, eb, al_wrap((n - 1)), xa_obj_wasm_le(v, eb, acc))

# Lower v.broadcast: an integer immediate on integer lanes becomes v128.const (the low lane bits of the value), any
# other source a splat (i64 sources wrapped to i32 for i8/i16/i32 lanes, which keeps the low lane bits exactly).
def xa_be_wasm_emit_vbcast(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    has_ty = al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))
    src = (nth(1, args) if al_truthy(has_ty) else head(args))
    d = head(xa_air_inst_dsts(ins))
    vi = xa_be_wasm_vinfo((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else xa_air_v_dst_type(d)))
    ety = nth(0, vi)
    fl = xa_be_wasm_vfl_p(ety)
    r = (
        cons(
            xa_be_wasm_vconst_rep(xa_air_v_op_arg1(src), nth(2, vi), nth(1, vi), xa_obj_wasm_simd(12, acc)),
            mc
        )
        if (al_eq(xa_air_v_op_tag(src), sym("imm-i")) and (not al_truthy(fl)))
        else (
            lambda r0:
                (
                    lambda a0:
                        cons(
                            xa_obj_wasm_simd(
                                xa_be_wasm_str_case(ety, "i8"(15), "i16"(16), "i32"(17), "i64"(18), "f32"(19), else_(20)),
                                a0
                            ),
                            tail(r0)
                        )
                )((head(r0) if (al_truthy(fl) or al_equal(ety, "i64")) else cons(167, head(r0))))
        )(xa_be_wasm_op(src, (124 if al_equal(ety, "f64") else (125 if al_equal(ety, "f32") else 126)), None, fx, mc, acc))
    )
    return cons(xa_be_wasm_set(xa_air_v_dst_name(d), 123, fx, head(r)), tail(r))

# Lower v.extract of scalar lane k: integer lanes sign-extended into the i64 local (the canonical narrow form, as
# AArch64 SMOV), float lanes into their f32/f64 local. Vector-part extraction needs a 256-bit source and fails closed.
def xa_be_wasm_emit_vextract(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    rem = (tail(args) if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) else args)
    src = nth(0, rem)
    k = xa_air_v_op_arg1(nth(1, rem))
    d = head(xa_air_inst_dsts(ins))
    vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx))
    ety = nth(0, vi)
    chk = (
        raise_err(("unsupported on wasm32: v.extract lane " + format_sexp(nth(1, rem))))
        if (pairp(xa_air_v_dst_type(d)) or (not numberp(k)) or (k < 0) or (k >= nth(1, vi)))
        else True
    )
    r = (
        xa_be_wasm_op(src, 123, None, fx, mc, acc)
        if al_truthy(xa_be_wasm_vfl_p(ety))
        else xa_be_wasm_vlane_i64(src, ety, k, fx, mc, acc)
    )
    pr = (cons(125, xa_obj_wasm_simd_lane(31, k, head(r))) if al_equal(ety, "f32") else (cons(124, xa_obj_wasm_simd_lane(33, k, head(r))) if al_equal(ety, "f64") else cons(126, head(r))))
    return cons(xa_be_wasm_set(xa_air_v_dst_name(d), head(pr), fx, tail(pr)), tail(r))

# Lower v.movemask: the lane sign bits in lane order (bit i from lane i, like pmovmskb / movmskps) through
# i8x16/i16x8/i32x4/i64x2.bitmask, zero-extended to the i64 destination.
def xa_be_wasm_emit_vmovemask(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    src = (nth(1, args) if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) else head(args))
    ety = nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx)))
    code = (100 if al_equal(ety, "i8") else (132 if al_equal(ety, "i16") else (164 if (al_equal(ety, "i32") or al_equal(ety, "f32")) else 196)))
    r = xa_be_wasm_op(src, 123, None, fx, mc, acc)
    return cons(
        xa_be_wasm_set(xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), 126, fx, cons(173, xa_obj_wasm_simd(code, head(r)))),
        tail(r)
    )

# Lower v.widen of the low lanes to double width (the verified forms): i64x2.extend_low_i32x4_s for i32 -> i64 and
# f64x2.promote_low_f32x4 for f32 -> f64.
def xa_be_wasm_emit_vwiden(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    has_ty = al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))
    src = (nth(1, args) if al_truthy(has_ty) else head(args))
    d = head(xa_air_inst_dsts(ins))
    dety = nth(
        0,
        xa_be_wasm_vinfo((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else xa_air_v_dst_type(d)))
    )
    sety = nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx)))
    code = (199 if (al_equal(dety, "i64") and al_equal(sety, "i32")) else (95 if (al_equal(dety, "f64") and al_equal(sety, "f32")) else raise_err(("unsupported on wasm32: v.widen " + (sety + (" -> " + dety))))))
    r = xa_be_wasm_op(src, 123, None, fx, mc, acc)
    return cons(xa_be_wasm_set(xa_air_v_dst_name(d), 123, fx, xa_obj_wasm_simd(code, head(r))), tail(r))

# Fold integer lanes k..n-1 of src into the i64 accumulator local tb with reduction rop (min/max select the lane
# on lane < acc / lane > acc, as the AArch64 csel fold).
def xa_be_wasm_vred_i(rop, src, ety, k, n, fx, mc, acc):
    if (k >= n):
        return cons(acc, mc)
    else:
        tb = fx.get("tb")
        tc = fx.get("tc")
        r = xa_be_wasm_vlane_i64(src, ety, k, fx, mc, acc)
        a1 = (
            xa_be_wasm_asm(
                head(r),
                lset(tc),
                lget(tc),
                lget(tb),
                lget(tc),
                lget(tb),
                op((83 if al_equal(rop, "min") else 85)),
                select(),
                lset(tb)
            )
            if (al_equal(rop, "min") or al_equal(rop, "max"))
            else xa_be_wasm_asm(
                head(r),
                lget(tb),
                op(
                    xa_be_wasm_str_case(
                        rop,
                        "mul"(126),
                        "and"(131),
                        "or"(132),
                        "xor"(133),
                        "add"(124),
                        else_(raise_err(("unsupported on wasm32: v.reduce " + rop)))
                    )
                ),
                lset(tb)
            )
        )
        return xa_be_wasm_vred_i(rop, src, ety, al_wrap((k + 1)), n, fx, tail(r), a1)

# Fold float lanes k..n-1 of src into the f64 accumulator local tf: add/mul in lane order, min/max keeping a NaN
# accumulator, else taking a NaN lane, else the ordered min/max (the AArch64 kit's fold, bit for bit).
def xa_be_wasm_vred_f(rop, src, ety, k, n, fx, mc, acc):
    if (k >= n):
        return cons(acc, mc)
    else:
        tf = fx.get("tf")
        tf2 = fx.get("tf2")
        r = xa_be_wasm_vlane_f64(src, ety, k, fx, mc, acc)
        a1 = (
            xa_be_wasm_asm(
                head(r),
                lset(tf2),
                lget(tf),
                lget(tf2),
                lget(tf),
                lget(tf),
                op(98),
                lget(tf),
                lget(tf2),
                op((101 if al_equal(rop, "min") else 102)),
                op(114),
                select(),
                lset(tf)
            )
            if (al_equal(rop, "min") or al_equal(rop, "max"))
            else xa_be_wasm_asm(
                head(r),
                lset(tf2),
                lget(tf),
                lget(tf2),
                op(
                    xa_be_wasm_str_case(
                        rop,
                        "mul"(162),
                        "add"(160),
                        else_(raise_err(("unsupported on wasm32: v.reduce " + rop)))
                    )
                ),
                lset(tf)
            )
        )
        return xa_be_wasm_vred_f(rop, src, ety, al_wrap((k + 1)), n, fx, tail(r), a1)

# Keep the reduction accumulator on the stack in lane order, including f32's wide intermediate.
def xa_be_wasm_vred_stack(code, src, ety, k, n, fx, mc, acc):
    if (k >= n):
        return cons(acc, mc)
    else:
        r = (
            xa_be_wasm_vlane_f64(src, ety, k, fx, mc, acc)
            if al_truthy(xa_be_wasm_vfl_p(ety))
            else xa_be_wasm_vlane_i64(src, ety, k, fx, mc, acc)
        )
        return xa_be_wasm_vred_stack(code, src, ety, al_wrap((k + 1)), n, fx, tail(r), (head(r) if al_num_eq(k, 0) else cons(code, head(r))))

# Select a stack-fold instruction only where the scalar lane order and operand types stay unchanged.
def xa_be_wasm_vred_stack_op(rop, ety):
    if al_truthy(xa_be_wasm_vfl_p(ety)):
        return xa_be_wasm_str_case(rop, "add"(160), "mul"(162), else_(None))
    else:
        return xa_be_wasm_str_case(rop, "add"(124), "mul"(126), "and"(131), "or"(132), "xor"(133), else_(None))

# Lower v.reduce (add mul and or xor min max, default add) of all lanes in lane order: integer lanes in i64 then
# wrapped to the lane width, float lanes in f64 with one final rounding for f32.
def xa_be_wasm_emit_vreduce(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    has_rop = al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))
    rop = (string_downcase(str(xa_air_v_op_arg1(head(args)))) if al_truthy(has_rop) else "add")
    rem = (tail(args) if al_truthy(has_rop) else args)
    src = (nth(1, rem) if al_eq(xa_air_v_op_tag(head(rem)), sym("imm-type")) else head(rem))
    vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx))
    ety = nth(0, vi)
    d0 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    code = xa_be_wasm_vred_stack_op(rop, ety)
    if (not (code is None)):
        r = xa_be_wasm_vred_stack(code, src, ety, 0, nth(1, vi), fx, mc, acc)
        a = head(r)
        return cons(
            (xa_be_wasm_set(d0, 125, fx, cons(182, a)) if al_equal(ety, "f32") else (xa_be_wasm_set(d0, 124, fx, a) if al_equal(ety, "f64") else xa_be_wasm_set(d0, 126, fx, xa_be_wasm_wrap(ety, a)))),
            tail(r)
        )
    elif al_truthy(xa_be_wasm_vfl_p(ety)):
        tf = fx.get("tf")
        r0 = xa_be_wasm_vlane_f64(src, ety, 0, fx, mc, acc)
        r1 = xa_be_wasm_vred_f(rop, src, ety, 1, nth(1, vi), fx, tail(r0), xa_obj_wasm_local_set(tf, head(r0)))
        a2 = xa_obj_wasm_local_get(tf, head(r1))
        return cons(
            (
                xa_be_wasm_set(d0, 125, fx, cons(182, a2))
                if al_equal(ety, "f32")
                else xa_be_wasm_set(d0, 124, fx, a2)
            ),
            tail(r1)
        )
    else:
        tb = fx.get("tb")
        r0 = xa_be_wasm_vlane_i64(src, ety, 0, fx, mc, acc)
        r1 = xa_be_wasm_vred_i(rop, src, ety, 1, nth(1, vi), fx, tail(r0), xa_obj_wasm_local_set(tb, head(r0)))
        return cons(
            xa_be_wasm_set(d0, 126, fx, xa_be_wasm_wrap(ety, xa_obj_wasm_local_get(tb, head(r1)))),
            tail(r1)
        )

# SIMD128-lowered v.* ops beyond v.load / v.store / v.zeroupper (used by the fail-closed pre-scan).
def xa_be_wasm_simd_op_p(op):
    return (
        al_equal(op, "v.add") or
        (
            al_equal(op, "v.sub") or
            (
                al_equal(op, "v.mul") or
                (
                    al_equal(op, "v.min") or
                    (
                        al_equal(op, "v.max") or
                        (
                            al_equal(op, "v.and") or
                            (
                                al_equal(op, "v.or") or
                                (
                                    al_equal(op, "v.xor") or
                                    (
                                        al_equal(op, "v.cmpeq") or
                                        (
                                            al_equal(op, "v.cmpgt") or
                                            (
                                                al_equal(op, "v.fma") or
                                                (
                                                    al_equal(op, "v.sdot") or
                                                    (
                                                        al_equal(op, "v.broadcast") or
                                                        (
                                                            al_equal(op, "v.extract") or
                                                            (
                                                                al_equal(op, "v.movemask") or
                                                                (
                                                                    al_equal(op, "v.widen") or
                                                                    (
                                                                        al_equal(op, "v.reduce") or
                                                                        (
                                                                            al_equal(op, "v.div") or
                                                                            (al_equal(op, "v.sqrt") or (al_equal(op, "v.f16.widen") or al_equal(op, "v.f16.narrow")))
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

# Whether op is a v.* vector op (the fail-closed pre-scan width-checks every one of them).
def xa_be_wasm_vop_p(op):
    return (stringp(op) and (al_bool((al_len(op) > 2)) and al_equal(al_sub(op, 0, 2), "v.")))

# Whether vector type ty is a 16-byte (vec T N), the only width SIMD128 holds in one v128.
def xa_be_wasm_v128_ty_p(ty):
    return (
        pairp(ty) and
        (al_eq(head(ty), sym("vec")) and al_bool(al_num_eq(nth(3, xa_be_a64_vec_info(ty)), 16)))
    )

# Whether any vector type among the dsts types is not 16 bytes wide.
def xa_be_wasm_v_wide_dsts_p(dsts):
    if (dsts is None):
        return None
    elif al_truthy(xa_be_wasm_v_wide_ty_p(xa_air_v_dst_type(head(dsts)))):
        return True
    else:
        return xa_be_wasm_v_wide_dsts_p(tail(dsts))

# Whether ty is a (vec T N) type that is not 16 bytes wide (scalar types are never wide).
def xa_be_wasm_v_wide_ty_p(ty):
    return (
        pairp(ty) and
        (al_eq(head(ty), sym("vec")) and al_bool((not al_truthy(xa_be_wasm_v128_ty_p(ty)))))
    )

# Whether v.* op names a vector type SIMD128 cannot hold: a v.load / v.store whose leading imm-type is not a 16-byte
# vector, any other v.* op whose leading imm-type or result is a vector of another width (every vector operand is
# some v.* op's result, so checking all of them covers every operand too).
def xa_be_wasm_v_wide_p(op, args, dsts):
    a0 = (head(args) if pairp(args) else None)
    ty = (xa_air_v_op_arg1(a0) if al_eq(xa_air_v_op_tag(a0), sym("imm-type")) else None)
    if (al_equal(op, "v.load") or al_equal(op, "v.store")):
        return al_bool((not al_truthy(xa_be_wasm_v128_ty_p(ty))))
    elif al_truthy(xa_be_wasm_v_wide_ty_p(ty)):
        return True
    else:
        return xa_be_wasm_v_wide_dsts_p(dsts)

