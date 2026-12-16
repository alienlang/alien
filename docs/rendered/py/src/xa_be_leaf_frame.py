# [Alien pure view (python) | 188 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Private bailout label of export c-sym (a dot label: never a symbol).
def xa_be_leaf_bail_lbl(c_sym):
    return (".Lleaf_bail_" + c_sym)

# Bailout descriptor: strict label string alone when `ro-err-p` is nil, or `(strict . ro-bail)` for per-site `R8e`.
def xa_be_leaf_bail_pair(c_sym, ro_err_p):
    b = xa_be_leaf_bail_lbl(c_sym)
    if al_truthy(ro_err_p):
        return cons(b, (".Lleaf_bail_ro_" + c_sym))
    else:
        return b

def xa_be_leaf_bail_any_p(l, bail):
    return (
        ((al_equal(l, head(bail)) or al_equal(l, tail(bail))) if pairp(bail) else al_equal(l, bail))
        if (not (l is None))
        else None
    )

# Rewrite verified per-site `ro-bail` branches to `bail` so both kinds share one compact teardown stub in the object.
def xa_be_leaf_merge_ro_bail(xs, isa, bail, ro_bail, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        ins1 = (ins if (not pairp(ins)) else (([op, bail] if ((al_equal(op, 7) or al_equal(op, 8)) and al_equal(nth(1, ins), ro_bail)) else ([op, nth(1, ins), bail] if ((al_equal(op, 5) or al_equal(op, 6)) and al_equal(nth(2, ins), ro_bail)) else ins)) if al_equal(isa, "x86-64") else ([sym("b"), bail] if (al_eq(op, sym("b")) and al_equal(nth(1, ins), ro_bail)) else ([op, nth(1, ins), bail] if (al_truthy(xa_be_x64_leaf_in_p(op, [sym("bcond"), sym("cbz"), sym("cbnz")])) and
            al_equal(nth(2, ins), ro_bail)) else ([op, nth(1, ins), nth(2, ins), bail] if (al_truthy(xa_be_x64_leaf_in_p(op, [sym("tbz"), sym("tbnz")])) and
            al_equal(nth(3, ins), ro_bail)) else ins)))))
        return xa_be_leaf_merge_ro_bail(tail(xs), isa, bail, ro_bail, cons(ins1, acc))

# Local non-dot fast-body symbol of export c-sym.
def xa_be_leaf_fast_lbl(c_sym):
    return ("xa_lf_fast_" + c_sym)

# Local non-dot general-trampoline symbol of export c-sym.
def xa_be_leaf_slow_lbl(c_sym):
    return ("xa_lf_slow_" + c_sym)

# The data map handed to the backend by the clone compilers only: a symbol key no user data label can spell, so the
# `no-tc` attribute alone (privileged runtime routines carry it too) never enables `leaf_bail` lowering.
def xa_be_leaf_ctx_data_map(c_sym, plan):
    return map_put({}, sym("xa-leaf-clone-ctx"), [sym("leaf-ctx"), c_sym, xa_be_leaf_bail_lbl(c_sym), plan])

# lfn with the codegen-only `leaf-nojt` function attribute, added at the clone compile after the translation validator
# and the `("no-tc" "noguard")` attribute check: the backends lower its switches of at most xa-be-leaf-nojt-max-arms
# arms as compare chains instead of a jump table (whose table is cmod data the clone compile declines, and whose
# indirect branch the clone MIR checks reject), so a small dense `case` still compiles to a register-only clone.
# The attribute is added only while the jump-table switches of lfn total at most that many arms and none of them lies
# on a CFG cycle, so the converted switches add at most one maximal switch's worth of chained compares per call (switches
# that were compare chains already are unchanged); larger, more numerous or
# looping switches keep their jump tables (and so the general path), where the chains would cost more than the entry
# saves. a64-p picks the AArch64 jump-table rule. The clone stays subject to every independent MIR check.
# CSE redundant pure ops (notably repeated `(l.shr q 3)` + `(l.i64.to.ptr)` across adjacent FFI loads after R3
# collapse) on a verified leaf clone before x86-64/AArch64 instruction selection.
def xa_be_leaf_cse_fn(lfn):
    if (not al_truthy(xa_be_leaf_fn_has_op_p(lfn, ["l.shr", "l.sar", "l.i64.to.ptr"]))):
        return lfn
    else:
        gr = xa_air_opt_gvn_opt_aux(
            xa_air_fn_blocks(lfn),
            xa_air_fn_blkidx(lfn),
            None,
            None,
            xa_air_fn_valtbl(lfn),
            None,
            None
        )
        if al_truthy(nth(1, gr)):
            return xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(lfn, nth(0, gr)))
        else:
            return lfn

# Tag `lfn` with `leaf-nojt` when its jump-table switches fit `xa-be-leaf-nojt-max-arms`.
def xa_be_leaf_nojt_fn(lfn, a64_p):
    if (xa_be_leaf_nojt_arms(xa_air_fn_blocks(lfn), 0, xa_air_fn_valtbl(lfn), a64_p, 0) > xa_be_leaf_nojt_max_arms()):
        return lfn
    else:
        return xa_air_mk_fn(
            xa_air_fn_name(lfn),
            xa_air_fn_params(lfn),
            xa_air_fn_rets(lfn),
            xa_air_fn_effects(lfn),
            xa_air_fn_caps(lfn),
            xa_air_fn_blocks(lfn),
            xa_air_fn_valtbl(lfn),
            xa_air_fn_valord(lfn),
            xa_air_fn_blkidx(lfn),
            cons("leaf-nojt", xa_air_fn_attrs(lfn))
        )

# Total arms of the jump-table switches in blocks i.. of bs (acc running), under the x86-64 or AArch64 rule; a
# jump-table switch on a CFG cycle counts as over budget. Stops at the first excess, so at most 4 cycle walks run
# (every jump-table switch has at least 4 arms).
def xa_be_leaf_nojt_arms(bs, i, valtbl, a64_p, acc):
    if (i >= xa_air_v_nblks(bs)):
        return acc
    else:
        blk = xa_air_v_blk_at(bs, i)
        tm = xa_air_blk_term(blk)
        ji = (
            (
                xa_be_a64_switch_jtbl_info(xa_air_term_args(tm), valtbl)
                if al_truthy(a64_p)
                else xa_be_x64_switch_jtbl_info(xa_air_term_args(tm), valtbl)
            )
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "switch"))
            else None
        )
        nacc = (acc if (ji is None) else al_wrap((acc + xa_list_len(nth(4, ji)))))
        if (nacc > xa_be_leaf_nojt_max_arms()):
            return nacc
        elif ((not (ji is None)) and
            al_truthy(xa_be_leaf_nojt_reach_p(bs, xa_be_leaf_nojt_bmap(bs, 0, {}), xa_be_leaf_nojt_succs(tm), {}, xa_air_blk_name(blk)))):
            return al_wrap((xa_be_leaf_nojt_max_arms() + 1))
        else:
            return xa_be_leaf_nojt_arms(bs, al_wrap((i + 1)), valtbl, a64_p, nacc)

# Map block name -> index for blocks i.. of bs.
def xa_be_leaf_nojt_bmap(bs, i, m):
    if (i >= xa_air_v_nblks(bs)):
        return m
    else:
        return xa_be_leaf_nojt_bmap(bs, al_wrap((i + 1)), map_put(m, xa_air_blk_name(xa_air_v_blk_at(bs, i)), i))

# Successor block names of terminator tm (every jump, br and switch target; none for ret, trap or a missing term).
def xa_be_leaf_nojt_succs(tm):
    if (tm is None):
        return None
    else:
        return xa_air_ipa_fwd_names(xa_be_leaf_iv_term_refs(tm), None)

# True when block target is reachable from the worklist of block names (seen: names already expanded). An unknown
# name counts as reaching target, so a malformed CFG keeps the jump tables.
def xa_be_leaf_nojt_reach_p(bs, bmap, work, seen, target):
    if (work is None):
        return None
    elif al_equal(head(work), target):
        return True
    elif (head(work) in seen):
        return xa_be_leaf_nojt_reach_p(bs, bmap, tail(work), seen, target)
    elif (not (head(work) in bmap)):
        return True
    else:
        return xa_be_leaf_nojt_reach_p(bs, bmap, xa_append_fast(
            xa_be_leaf_nojt_succs(xa_air_blk_term(xa_air_v_blk_at(bs, bmap.get(head(work))))),
            tail(work)
        ), map_put(seen, head(work), True), target)

# True when air-fn carries the `leaf-nojt` attribute set by xa-be-leaf-nojt-fn.
def xa_be_leaf_nojt_p(air_fn):
    return xa_air_v_has_attr_p(xa_air_fn_attrs(air_fn), "leaf-nojt")

# Most arms a `leaf-nojt` switch lowers as a compare chain, and most jump-table arms a clone may convert in total.
def xa_be_leaf_nojt_max_arms():
    return 16

# Jump-table metadata ji (arms in slot 4) as a `leaf-nojt` fn sees it: nil (compare chain) for small switches.
def xa_be_leaf_nojt_jinfo(nojt, ji):
    if (al_truthy(nojt) and
        (not (ji is None)) and
        (xa_list_len(nth(4, ji)) <= xa_be_leaf_nojt_max_arms())):
        return None
    else:
        return ji

# The clone context `#(leaf-ctx c-sym bail-lbl plan [ro-bail-lbl ro-err-blks])` carried by data-map, or nil outside a clone compile.
def xa_be_leaf_ctx_of(data_map):
    if (mapp(data_map) and (sym("xa-leaf-clone-ctx") in data_map)):
        c = data_map.get(sym("xa-leaf-clone-ctx"))
        if (vecp(c) and
            (al_num_eq(al_len(c), 4) or al_num_eq(al_len(c), 6)) and
            al_eq(c[0], sym("leaf-ctx")) and
            stringp(c[2])):
            return c
        else:
            return None
    else:
        return None

# Lower `(trap "leaf_bail")` on x86-64: routes verified per-site `R8e` AIR block names to `.Lleaf_bail_ro_<c-sym>`
# and every other bailout to strict `.Lleaf_bail_<c-sym>`, else errors outside a clone context.
def xa_be_x64_leaf_bail_lower(data_map, bname, st):
    c = xa_be_leaf_ctx_of(data_map)
    if (c is None):
        raise RuntimeError("x86-64: (trap \"leaf_bail\") lowered outside an explicit internal leaf clone context")
    else:
        rb = (c[5] if (al_len(c) >= 6) else None)
        tgt = (c[4] if (mapp(rb) and stringp(bname) and (bname in rb)) else c[2])
        return xa_be_x64_emit([7, tgt], st)

# Lower `(trap "leaf_bail")` on AArch64: routes verified per-site `R8e` AIR block names to `.Lleaf_bail_ro_<c-sym>`
# and every other bailout to strict `.Lleaf_bail_<c-sym>`, else errors outside a clone context.
def xa_be_a64_leaf_bail_lower(data_map, bname, st):
    c = xa_be_leaf_ctx_of(data_map)
    if (c is None):
        raise RuntimeError("aarch64: (trap \"leaf_bail\") lowered outside an explicit internal leaf clone context")
    else:
        rb = (c[5] if (al_len(c) >= 6) else None)
        tgt = (c[4] if (mapp(rb) and stringp(bname) and (bname in rb)) else c[2])
        return xa_be_a64_emit([sym("b"), tgt], st)

# Per-division identity tags (Section 3.4 (a)-(d); Sol R2-H1). Inside an explicit clone context ONLY, the selector tags
# the division it just emitted (the newest `div-r`/`idiv-r`, resp. `sdiv`/`udiv`, between the code accumulator of st1
# and the shared tail of st0) with `(xa-div name aloc bloc)`: the AIR division's SSA destination name, which keys the
# validator's per-division witness record, and the resolved locations of its dividend and divisor operands
# (`(gpr . r)`, `(mem . off)`, `(imm . word)`, or `(unk)`). The MIR verifier matches each MIR division to its own record
# and binds the divisor and dividend registers to those locations; the clone drivers strip every tag before encoding,
# and outside a clone context st1 is returned unchanged (ordinary codegen is byte-identical).
def xa_be_leaf_tag_div(data_map, ops, d0, aloc, bloc, st0, st1):
    if ((xa_be_leaf_ctx_of(data_map) is None) or (d0 is None)):
        return st1
    else:
        return cons(
            xa_be_leaf_tag_seg(head(st1), head(st0), ops, [sym("xa-div"), xa_air_v_dst_name(d0), aloc, bloc]),
            tail(st1)
        )

# Copy of the newest-first accumulator segment xs down to the shared tail old, the newest instruction whose opcode is
# in ops gaining the trailing tag.
def xa_be_leaf_tag_seg(xs, old, ops, tag):
    return xa_be_leaf_tag_seg_acc(xs, old, ops, tag, None)

def xa_be_leaf_tag_seg_acc(xs, old, ops, tag, acc):
    if ((xs is None) or al_eq(xs, old)):
        return xa_rev_prepend(acc, xs)
    elif (pairp(head(xs)) and al_truthy(xa_be_x64_leaf_in_p(head(head(xs)), ops))):
        return xa_rev_prepend(acc, cons(xa_append_fast(head(xs), [tag]), tail(xs)))
    else:
        return xa_be_leaf_tag_seg_acc(tail(xs), old, ops, tag, cons(head(xs), acc))

# Tag location of AIR operand op whose register / slot resolution is xloc (nil for an immediate).
def xa_be_leaf_op_tag_loc(op, xloc):
    if (al_eq(xa_air_v_op_tag(op), sym("imm-i")) and
        numberp(xa_air_v_op_arg1(op)) and
        (not f64p(xa_air_v_op_arg1(op)))):
        return cons(sym("imm"), tail(xa_be_leaf_iv_word(xa_air_v_op_arg1(op))))
    elif (pairp(xloc) and
        al_truthy(xa_be_x64_leaf_in_p(head(xloc), [sym("gpr"), sym("mem")])) and
        numberp(tail(xloc))):
        return cons(head(xloc), tail(xloc))
    elif (pairp(xloc) and
        al_eq(head(xloc), sym("mem-sp")) and
        pairp(tail(xloc)) and
        numberp(head(tail(xloc)))):
        return cons(sym("mem"), head(tail(xloc)))
    else:
        return [sym("unk")]

# x86-64 selector hook: tag the division just emitted for AIR operands op-a (dividend) and op-b (divisor).
def xa_be_x64_leaf_tag_div(data_map, d0, op_a, op_b, loc_map, vmap, fr, st0, st1):
    if (xa_be_leaf_ctx_of(data_map) is None):
        return st1
    else:
        return xa_be_leaf_tag_div(data_map, [65, 66, 238], d0, xa_be_leaf_op_tag_loc(op_a, (
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
            if al_eq(xa_air_v_op_tag(op_a), sym("var"))
            else None
        )), xa_be_leaf_op_tag_loc(op_b, (
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
            if al_eq(xa_air_v_op_tag(op_b), sym("var"))
            else None
        )), st0, st1)

# AArch64 selector hook: tag the division just emitted for AIR operands op-a (dividend) and op-b (divisor).
def xa_be_a64_leaf_tag_div(data_map, d0, op_a, op_b, loc_map, vmap, fr, st0, st1):
    if (xa_be_leaf_ctx_of(data_map) is None):
        return st1
    else:
        return xa_be_leaf_tag_div(data_map, [sym("sdiv"), sym("udiv"), sym("udiv32")], d0, xa_be_leaf_op_tag_loc(op_a, (
            xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
            if al_eq(xa_air_v_op_tag(op_a), sym("var"))
            else None
        )), xa_be_leaf_op_tag_loc(op_b, (
            xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
            if al_eq(xa_air_v_op_tag(op_b), sym("var"))
            else None
        )), st0, st1)

# True when x is a division identity tag `(xa-div name aloc bloc)`.
def xa_be_leaf_div_tag_p(x):
    return (
        pairp(x) and
        (
            al_eq(head(x), sym("xa-div")) and
            (
                al_bool(al_num_eq(xa_list_len(x), 4)) and
                (stringp(nth(1, x)) and (pairp(nth(2, x)) and pairp(nth(3, x))))
            )
        )
    )

# Rebuilt AArch64 3-register instruction new keeping the division identity tag of the instruction old it replaces, so a
# copy-propagation or move fold carries the identity to the MIR verifier (which re-proves the operand binding).
def xa_be_leaf_keep_div_tag(old, new):
    if (al_num_eq(xa_list_len(old), 5) and al_truthy(xa_be_leaf_div_tag_p(nth(4, old)))):
        return xa_append_fast(new, [nth(4, old)])
    else:
        return new

# MIR list xs with every division identity tag removed (the instruction's last element), for final encoding.
def xa_be_leaf_strip_div_tags(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(head(xs)) and al_truthy(xa_be_leaf_div_tag_p(xa_be_leaf_last(head(xs))))):
        return xa_be_leaf_strip_div_tags(tail(xs), cons(xa_be_leaf_butlast(head(xs)), acc))
    else:
        return xa_be_leaf_strip_div_tags(tail(xs), cons(head(xs), acc))

def xa_be_leaf_last(xs):
    if (tail(xs) is None):
        return head(xs)
    else:
        return xa_be_leaf_last(tail(xs))

def xa_be_leaf_butlast(xs):
    return reverse(tail(reverse(xs)))

# Build a descriptor (see the file header).
def xa_be_leaf_mk_desc(isa, abi, framed_p, raw_p, cs, n, saves):
    return [sym("leaf-frame"), isa, abi, framed_p, raw_p, cs, n, saves]

# Descriptor accessors.
def xa_be_leaf_desc_isa(d):
    return d[1]

def xa_be_leaf_desc_abi(d):
    return d[2]

def xa_be_leaf_desc_framed_p(d):
    return d[3]

def xa_be_leaf_desc_raw_p(d):
    return d[4]

def xa_be_leaf_desc_cs(d):
    return d[5]

def xa_be_leaf_desc_n(d):
    return d[6]

def xa_be_leaf_desc_saves(d):
    return d[7]

# The frameless Tier-1 descriptor (no frame, packed entry).
def xa_be_leaf_frameless_desc(isa, abi):
    return xa_be_leaf_mk_desc(isa, abi, None, None, None, 0, None)

# Round n up to a multiple of 16.
def xa_be_leaf_align16(n):
    return (al_wrap((n + 15)) & -16)

# Raw-argument save slots `(kind reg off)` for the argument registers `args` (`(kind . reg)` in ABI order), the
# first at offset `top - 8` and each next 8 bytes lower.
def xa_be_leaf_save_slots(args, top, acc):
    if (args is None):
        return reverse(acc)
    else:
        return xa_be_leaf_save_slots(tail(args), al_wrap((top - 8)), cons([head(head(args)), tail(head(args)), al_wrap((top - 8))], acc))

# Extract the Wave 4A-3 `"leaf-c-abi"` plan `#(leaf-c-abi cls-list tags td)` from data-map, or nil.
def xa_be_leaf_c_abi_plan(data_map):
    c = xa_be_leaf_ctx_of(data_map)
    p = (None if (c is None) else c[3])
    if (vecp(p) and al_num_eq(al_len(p), 4) and al_eq(p[0], sym("leaf-c-abi"))):
        return p
    else:
        return None

# True when any entry `(idx class slot sz)` of `cls-list` is passed on the caller stack (`"stack"`).
def xa_be_leaf_cls_has_stack_p(cls_list):
    if (cls_list is None):
        return None
    elif al_equal(nth(1, head(cls_list)), "stack"):
        return True
    else:
        return xa_be_leaf_cls_has_stack_p(tail(cls_list))

# Count `(ngpr . nfpr)` register-passed arguments in `cls-list` (never counts `"stack"` entries).
def xa_be_leaf_cls_reg_counts(cls_list, ng, nf):
    if (cls_list is None):
        return cons(ng, nf)
    else:
        cls = nth(1, head(cls_list))
        return xa_be_leaf_cls_reg_counts(tail(cls_list), (al_wrap((ng + 1)) if al_equal(cls, "gpr") else ng), (al_wrap((nf + 1)) if al_equal(cls, "fpr") else nf))

# x86-64 descriptor with explicit `force-frame-p` (mandatory for Wave 4A-3 stack-arg leaves): pushes `cs` after
# `push rbp`, then `sub rsp, n` holding the raw-argument slots right below the pushed registers and the `spill`
# bytes of private RA spill slots below them, with `(8 + 8k + n) % 16 == 8` so the body runs with `rsp % 16 == 0`.
def xa_be_x64_leaf_mk_desc_ex(abi, cs, raw_p, args, spill, force_frame_p):
    k = xa_list_len(cs)
    saves = (
        xa_be_leaf_save_slots(args, al_wrap((0 - al_wrap((8 * k)))), None)
        if al_truthy(raw_p)
        else None
    )
    base = al_wrap((spill + al_wrap((8 * xa_list_len(saves)))))
    pad = (al_wrap((16 - (al_wrap((al_wrap((8 * k)) + base)) & 15))) & 15)
    return xa_be_leaf_mk_desc("x86-64", abi, (
        raw_p
        if al_truthy(raw_p)
        else (True if pairp(cs) else (True if (spill > 0) else force_frame_p))
    ), raw_p, cs, al_wrap((base + pad)), saves)

# AArch64 descriptor with explicit `spill` and `force-frame-p`: `n` (16-aligned) holds the `<cs>` pair slots at
# `[x29, #-16]`, ..., the raw-argument slots right below them, and the `spill` bytes of private RA spill slots below.
def xa_be_a64_leaf_mk_desc_ex(cs, raw_p, args, spill, force_frame_p):
    cs_bytes = al_wrap((16 * (al_wrap((xa_list_len(cs) + 1)) >> 1)))
    saves = (xa_be_leaf_save_slots(args, al_wrap((0 - cs_bytes)), None) if al_truthy(raw_p) else None)
    n = xa_be_leaf_align16(al_wrap((cs_bytes + al_wrap((al_wrap((8 * xa_list_len(saves))) + spill)))))
    return xa_be_leaf_mk_desc("aarch64", "aapcs64", (
        raw_p
        if al_truthy(raw_p)
        else (True if pairp(cs) else (True if (spill > 0) else force_frame_p))
    ), raw_p, cs, n, saves)

# True when register r appears at most once in xs.
def xa_be_leaf_uniq_p(xs, seen):
    if (xs is None):
        return True
    elif (head(xs) in seen):
        return None
    else:
        return xa_be_leaf_uniq_p(tail(xs), map_put(seen, head(xs), True))

# True when every save slot of `saves` is 8-byte aligned, inside `[lo, hi)`, and pairwise disjoint (distinct
# offsets of 8-byte slots), and names each `(kind . reg)` once.
def xa_be_leaf_saves_ok_p(saves, lo, hi, offs, regs):
    if (saves is None):
        return True
    else:
        s = head(saves)
        off = nth(2, s)
        key = (str(nth(0, s)) + ":" + str(nth(1, s)))
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    xa_be_leaf_saves_ok_p(tail(saves), lo, hi, map_put(offs, off, True), map_put(regs, key, True))
                                    if (al_eq(nth(0, s), sym("g")) or al_eq(nth(0, s), sym("f")))
                                    else None
                                )
                                if (not (key in regs))
                                else None
                            )
                            if (not (off in offs))
                            else None
                        )
                        if (al_wrap((off + 8)) <= hi)
                        else None
                    )
                    if (off >= lo)
                    else None
                )
                if al_num_eq((off & 7), 0)
                else None
            )
            if numberp(off)
            else None
        )

# Allowed callee-saved GPRs of a framed leaf: SysV rbx/r12..r15, Win64 also rdi/rsi, AArch64 x19..x27 ONLY.
def xa_be_leaf_cs_allowed(isa, abi):
    if al_equal(isa, "aarch64"):
        return [19, 20, 21, 22, 23, 24, 25, 26, 27]
    elif al_equal(abi, "win64"):
        return [3, 6, 7, 12, 13, 14, 15]
    else:
        return [3, 12, 13, 14, 15]

# True when every element of xs is in ys.
def xa_be_leaf_subset_p(xs, ys):
    if (xs is None):
        return True
    elif al_truthy(xa_be_x64_leaf_in_p(head(xs), ys)):
        return xa_be_leaf_subset_p(tail(xs), ys)
    else:
        return None

# Check a descriptor (Section 3.6): allowed unique callee-saved set, `n` within 4096 B (Win64 Tier 2 within
# 1024 B, its live-qualified cap, swept natively up to N = 1016 B; Section 7.7), ISA alignment (x86-64 `(8k + n) % 16 == 0`; AArch64 `n % 16 == 0`), save slots disjoint and inside the
# private allocation below the callee-saved area, a frameless descriptor carrying nothing.
def xa_be_leaf_desc_ok_p(d, tier):
    isa = xa_be_leaf_desc_isa(d)
    abi = xa_be_leaf_desc_abi(d)
    cs = xa_be_leaf_desc_cs(d)
    n = xa_be_leaf_desc_n(d)
    k = xa_list_len(cs)
    cs_bytes = (al_wrap((16 * (al_wrap((k + 1)) >> 1))) if al_equal(isa, "aarch64") else al_wrap((8 * k)))
    if (not (vecp(d) and al_eq(d[0], sym("leaf-frame")) and numberp(n) and (n >= 0))):
        return None
    elif (not al_truthy(xa_be_leaf_desc_framed_p(d))):
        return (
            al_bool((cs is None)) and
            (
                al_bool(al_num_eq(n, 0)) and
                (
                    al_bool((xa_be_leaf_desc_saves(d) is None)) and
                    al_bool((not al_truthy(xa_be_leaf_desc_raw_p(d))))
                )
            )
        )
    else:
        return (
            (
                (
                    (
                        (
                            (
                                xa_be_leaf_saves_ok_p(xa_be_leaf_desc_saves(d), (al_wrap((0 - n)) if al_equal(isa, "aarch64") else al_wrap((0 - al_wrap((cs_bytes + n))))), al_wrap((0 - cs_bytes)), {}, {})
                                if al_truthy(al_or(xa_be_leaf_desc_raw_p(d), lambda: al_bool((xa_be_leaf_desc_saves(d) is None))))
                                else None
                            )
                            if al_truthy((al_bool((n >= cs_bytes)) if al_equal(isa, "aarch64") else True))
                            else None
                        )
                        if al_truthy((
                            al_bool(al_num_eq((n & 15), 0))
                            if al_equal(isa, "aarch64")
                            else al_bool(al_num_eq((al_wrap((al_wrap((8 * k)) + n)) & 15), 0))
                        ))
                        else None
                    )
                    if (n <= (1024 if (al_equal(abi, "win64") and al_num_eq(tier, 2)) else 4096))
                    else None
                )
                if al_truthy(xa_be_leaf_uniq_p(cs, {}))
                else None
            )
            if al_truthy(xa_be_leaf_subset_p(cs, xa_be_leaf_cs_allowed(isa, abi)))
            else None
        )

# Raw-argument registers `(kind . reg)` of params on x86-64 in ABI order: SysV GPRs rdi..r9 and xmm0..7; Win64
# positional slots rcx/rdx/r8/r9 or xmm<pos>.
def xa_be_x64_leaf_arg_regs(params, win64_p, pos, gi, fi, acc):
    if (params is None):
        return reverse(acc)
    else:
        f64_p = al_equal(xa_be_x64_param_fty(head(params)), "f64")
        return xa_be_x64_leaf_arg_regs(tail(params), win64_p, al_wrap((pos + 1)), (gi if al_truthy(f64_p) else al_wrap((gi + 1))), (al_wrap((fi + 1)) if al_truthy(f64_p) else fi), cons(
            (cons(sym("f"), pos) if (al_truthy(f64_p) and al_truthy(win64_p)) else (cons(sym("f"), fi) if al_truthy(f64_p) else (cons(sym("g"), nth(pos, [1, 2, 8, 9])) if al_truthy(win64_p) else cons(sym("g"), nth(gi, [7, 6, 2, 1, 8, 9]))))),
            acc
        ))

# Store (`store-p`) or reload every raw-argument slot of saves (base rbp): `mov [rbp+off], r` / `movsd [rbp+off], x`.
def xa_be_x64_leaf_slot_moves(saves, store_p, acc):
    if (saves is None):
        return reverse(acc)
    else:
        s = head(saves)
        g_p = al_eq(nth(0, s), sym("g"))
        r = nth(1, s)
        off = nth(2, s)
        return xa_be_x64_leaf_slot_moves(tail(saves), store_p, cons(
            ([3, 5, off, r] if (al_truthy(store_p) and al_truthy(g_p)) else ([96, 5, off, r] if al_truthy(store_p) else ([2, r, 5, off] if al_truthy(g_p) else [95, r, 5, off]))),
            acc
        ))

# Framed prologue: `push rbp; mov rbp, rsp; push <cs_1..k>; [sub rsp, n]` then the Tier-2 raw-argument saves.
def xa_be_x64_leaf_prologue(d):
    return xa_append_fast(
        xa_append_fast([[18, 5], [1, 5, 4]], xa_be_x64_leaf_push_list(xa_be_leaf_desc_cs(d), None)),
        xa_append_fast(
            ([[12, 4, xa_be_leaf_desc_n(d)]] if (xa_be_leaf_desc_n(d) > 0) else None),
            (
                xa_be_x64_leaf_slot_moves(xa_be_leaf_desc_saves(d), True, None)
                if al_truthy(xa_be_leaf_desc_raw_p(d))
                else None
            )
        )
    )

# `push r` for each register of cs, in order.
def xa_be_x64_leaf_push_list(cs, acc):
    if (cs is None):
        return reverse(acc)
    else:
        return xa_be_x64_leaf_push_list(tail(cs), cons([18, head(cs)], acc))

# Framed epilogue ending in `tail`: `[add rsp, n;] pop <cs_k..1>; pop rbp; tail`, with nothing after the last pop.
def xa_be_x64_leaf_epilogue(d, tail_2):
    return xa_append_fast(
        ([[11, 4, xa_be_leaf_desc_n(d)]] if (xa_be_leaf_desc_n(d) > 0) else None),
        xa_append_fast(xa_be_x64_leaf_pop_rev(xa_be_leaf_desc_cs(d), None), [[19, 5], tail_2])
    )

# `pop r` for each register of cs, in reverse push order (the last pushed register is popped first).
def xa_be_x64_leaf_pop_rev(cs, acc):
    if (cs is None):
        return acc
    else:
        return xa_be_x64_leaf_pop_rev(tail(cs), cons([19, head(cs)], acc))

# The Tier-2 bailout stub: restore every raw argument, tear the frame down, and `jmp xa_lf_slow_<c-sym>`.
def xa_be_x64_leaf_bail_stub(d, c_sym):
    return cons(
        [0, xa_be_leaf_bail_lbl(c_sym)],
        xa_append_fast(
            xa_be_x64_leaf_slot_moves(xa_be_leaf_desc_saves(d), None, None),
            xa_be_x64_leaf_epilogue(d, [7, xa_be_leaf_slow_lbl(c_sym)])
        )
    )

# Replace every `ret` of the swept clone body with the framed epilogue (frameless bodies are returned unchanged).
def xa_be_x64_leaf_frame_rets(body, d, acc):
    if (body is None):
        return reverse(acc)
    elif (al_truthy(xa_be_leaf_desc_framed_p(d)) and al_equal(head(body), [21])):
        return xa_be_x64_leaf_frame_rets(tail(body), d, xa_rev_prepend(xa_be_x64_leaf_epilogue(d, [21]), acc))
    else:
        return xa_be_x64_leaf_frame_rets(tail(body), d, cons(head(body), acc))

# The complete `xa_lf_fast_<c-sym>` body: label, prologue (framed), the raw-entry packing `pack` (Tier-2 raw
# convention), the clone with framed returns, and the bailout stub for Tier 2 only.
def xa_be_x64_leaf_fast_body(c_sym, body, d, tier, pack):
    return cons(
        [0, xa_be_leaf_fast_lbl(c_sym)],
        xa_append_fast(
            (xa_be_x64_leaf_prologue(d) if al_truthy(xa_be_leaf_desc_framed_p(d)) else None),
            xa_append_fast(
                pack,
                xa_append_fast(
                    xa_be_x64_leaf_frame_rets(body, d, None),
                    (xa_be_x64_leaf_bail_stub(d, c_sym) if al_num_eq(tier, 2) else None)
                )
            )
        )
    )

# GPR mask a leaf may touch: SysV rax/rcx/rdx/rsi/rdi/r8..r11, Win64 rax/rcx/rdx/r8..r11, plus the allowed
# callee-saved set when cs-p (a framed leaf saves exactly the ones it uses).
def xa_be_x64_leaf_rmask(win64_p, cs_p):
    return ((3847 if al_truthy(win64_p) else 4039) | ((61640 if al_truthy(win64_p) else 61448) if al_truthy(cs_p) else 0))

# Bit of GPR r when allowed by rmask, else -1.
def xa_be_x64_leaf_rbit(r, rmask):
    if (numberp(r) and
        (r >= 0) and
        (r <= 15) and
        (not al_num_eq((rmask & al_wrap((1 << (r & 63)))), 0))):
        return al_wrap((1 << (r & 63)))
    else:
        return -1

# OR of the bits of the GPR operands of ins at positions ps (all allowed), or -1.
def xa_be_x64_leaf_rbits(ins, ps, rmask, acc):
    if (ps is None):
        return acc
    else:
        b = xa_be_x64_leaf_rbit(nth(head(ps), ins), rmask)
        if (b < 0):
            return -1
        else:
            return xa_be_x64_leaf_rbits(ins, tail(ps), rmask, (acc | b))

# True when every XMM operand of ins at positions ps passes `xa-be-x64-leaf-xmm-ok-p` (xmm0..5 only on Win64).
def xa_be_x64_leaf_xmms_ok_p(ins, ps, win64_p):
    return (
        True
        if (ps is None)
        else (
            xa_be_x64_leaf_xmms_ok_p(ins, tail(ps), win64_p)
            if al_truthy(xa_be_x64_leaf_xmm_ok_p(nth(head(ps), ins), win64_p))
            else None
        )
    )

# True when x is an int32 displacement or immediate.
def xa_be_x64_leaf_i32_p(x):
    return (
        numberp(x) and
        (al_bool((not f64p(x))) and (al_bool((x >= -2147483648)) and al_bool((x <= 2147483647))))
    )

# Displacement of an indexed SIB form (optional 5th field, default 0).
def xa_be_x64_leaf_idx_disp(ins):
    if (xa_list_len(ins) > 4):
        return nth(4, ins)
    else:
        return 0

# True when r may be a SIB index (never rsp = 4; r12 = 12 is valid with REX.X = 1 per Intel SDM Vol 2 Table 2-3).
def xa_be_x64_leaf_idx_ok_p(r):
    return (numberp(r) and al_bool((not al_equal(r, 4))))

# Audited x86-64 leaf MIR allowlist (Section 3.3): return the mask of GPRs ins names, or -1 to fail closed.
# Extract optional verified read-only LUT label set from x86-64 mode `mo`, or nil.
def xa_be_x64_leaf_mo_ro(mo):
    if (vecp(mo) and (al_len(mo) > 4) and mapp(mo[4])):
        return mo[4]
    else:
        return None

# Mode predicates for structured leaf memory mode `mm`:
# `nil` (no non-spill memory), `'ro` (read-only LUT loads only), `('alloca . al-sz)` (stack scratch + optional LUT,
# no foreign memory), `t` (FFI foreign memory, no LUT/alloca), `'ffi-ro` (FFI foreign memory + read-only LUT),
# or `('ffi . al-sz)` (FFI foreign memory + stack scratch + optional LUT).
def xa_be_leaf_mm_ffi_p(mm):
    return (al_eq(mm, True) or (al_eq(mm, sym("ffi-ro")) or (pairp(mm) and al_eq(head(mm), sym("ffi")))))

def xa_be_leaf_mm_al_sz(mm):
    if pairp(mm):
        return tail(mm)
    else:
        return 0

def xa_be_leaf_mm_ro_only_p(mm):
    return al_eq(mm, sym("ro"))

# Register-only integer and scalar SSE2 forms over the allowed GPRs and XMMs; with mem-p the base+disp, indexed SIB
# and scalar SSE loads/stores of the catalogue (int32 displacements, index never rsp (r12 allowed via
# REX.X=1), no gs:/fs:, no RIP-relative write); multiply / divide forms (`cqo`, `mul`, `imul`, `div`, `idiv`; never
# `div r32` 238); branches only to clone labels (keys of lm, the bailout label included).
def xa_be_x64_leaf_mir_regs(ins, lm, rmask, win64_p, mo):
    op = (head(ins) if pairp(ins) else None)
    mem_p = (mo[0] if vecp(mo) else mo)
    if (not numberp(op)):
        return -1
    elif al_truthy(xa_be_x64_leaf_spill_p(ins, mo)):
        if (al_num_eq(op, 2) or al_num_eq(op, 3)):
            return xa_be_x64_leaf_rbits(ins, ([1] if al_num_eq(op, 2) else [3]), rmask, 0)
        elif al_num_eq(op, 142):
            if numberp(nth(3, ins)):
                return 0
            else:
                return -1
        elif al_truthy(xa_be_x64_leaf_xmms_ok_p(ins, ([1] if al_num_eq(op, 95) else [3]), win64_p)):
            return 0
        else:
            return -1
    elif al_truthy(xa_be_x64_leaf_stk_p(ins, mo, win64_p)):
        if (al_num_eq(op, 2) or al_num_eq(op, 38) or al_num_eq(op, 135)):
            return xa_be_x64_leaf_rbits(ins, [1], rmask, 0)
        elif al_truthy(xa_be_x64_leaf_xmms_ok_p(ins, [1], win64_p)):
            return 0
        else:
            return -1
    else:
        __xar_case_k = op
        if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191) or al_equal(__xar_case_k, 267) or al_equal(__xar_case_k, 52):
            return 0
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
            if (stringp(nth(1, ins)) and (nth(2, ins) in lm)):
                return 0
            else:
                return -1
        elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
            if (nth(1, ins) in lm):
                return 0
            else:
                return -1
        elif al_equal(__xar_case_k, 14):
            if (al_truthy(xa_be_x64_leaf_i32_p(nth(3, ins))) and
                ((vecp(mo) and
                        (xa_be_leaf_mm_al_sz(mem_p) > 0) and
                        al_equal(nth(2, ins), 5) and
                        numberp(nth(3, ins)) and
                        (nth(3, ins) < 0) and
                        al_num_eq((nth(3, ins) & 7), 0) and
                        (nth(3, ins) >= mo[1]) and
                        (al_wrap((nth(3, ins) + 8)) <= mo[2])) or
                    (not al_equal(nth(2, ins), 5)))):
                return xa_be_x64_leaf_rbits(ins, ([1] if al_equal(nth(2, ins), 5) else [1, 2]), rmask, 0)
            else:
                return -1
        elif al_equal(__xar_case_k, 15):
            ro = xa_be_x64_leaf_mo_ro(mo)
            if (al_truthy(ro) and (nth(2, ins) in ro)):
                return xa_be_x64_leaf_rbits(ins, [1], rmask, 0)
            else:
                return -1
        elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 163) or al_equal(__xar_case_k, 263):
            return xa_be_x64_leaf_rbits(ins, [1, 2], rmask, 0)
        elif al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 183) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 266):
            return xa_be_x64_leaf_rbits(ins, [1], rmask, 0)
        elif al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66):
            return xa_be_x64_leaf_rbits(ins, [1], rmask, 7)
        elif al_equal(__xar_case_k, 148):
            return xa_be_x64_leaf_rbits(ins, [1, 2, 3], rmask, 0)
        elif al_equal(__xar_case_k, 76):
            return xa_be_x64_leaf_rbits(ins, [2, 3], rmask, 0)
        elif al_equal(__xar_case_k, 140):
            return xa_be_x64_leaf_rbits(ins, [2], rmask, 0)
        elif al_equal(__xar_case_k, 145):
            if (al_equal(nth(1, ins), 8) or al_equal(nth(1, ins), 16) or al_equal(nth(1, ins), 32)):
                return xa_be_x64_leaf_rbits(ins, [2, 3], rmask, 0)
            else:
                return -1
        elif al_equal(__xar_case_k, 16):
            if al_equal(nth(2, ins), "rt_val_t"):
                return xa_be_x64_leaf_rbits(ins, [1], rmask, 0)
            else:
                return -1
        elif al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 92):
            if al_truthy(xa_be_x64_leaf_xmms_ok_p(ins, [1], win64_p)):
                return xa_be_x64_leaf_rbits(ins, [2], rmask, 0)
            else:
                return -1
        elif al_equal(__xar_case_k, 80):
            if al_truthy(xa_be_x64_leaf_xmms_ok_p(ins, [2], win64_p)):
                return xa_be_x64_leaf_rbits(ins, [1], rmask, 0)
            else:
                return -1
        elif al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 184) or al_equal(__xar_case_k, 185) or al_equal(__xar_case_k, 195) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117):
            if al_truthy(xa_be_x64_leaf_xmms_ok_p(ins, [1, 2], win64_p)):
                return 0
            else:
                return -1
        else:
            if al_truthy(mem_p):
                return xa_be_x64_leaf_mir_mem_regs(ins, op, rmask, win64_p, mem_p)
            else:
                return -1

# True when ins is a private RA spill or reload in the clone's own frame: `mov r, [rbp+off]` (2), `mov [rbp+off], r`
# (3), `mov qword [rbp+off], imm32` (142), `movsd x, [rbp+off]` (95) or `movsd [rbp+off], x` (96) with off an 8-aligned
# negative slot of the RA spill range `[lo, hi)` carried by mode mo `#(mem-p lo hi [stk-desc])`.
def xa_be_x64_leaf_spill_p(ins, mo):
    return (
        (
            (
                lambda op:
                    (
                        lambda base:
                            (
                                lambda off:
                                    (
                                        al_equal(base, 5) and
                                        (
                                            numberp(off) and
                                            (
                                                al_bool((off < 0)) and
                                                (
                                                    al_bool(al_num_eq((off & 7), 0)) and
                                                    (al_bool((off >= mo[1])) and al_bool((al_wrap((off + 8)) <= mo[2])))
                                                )
                                            )
                                        )
                                    )
                            )((nth(3, ins) if al_truthy(xa_be_x64_leaf_in_p(op, [2, 95])) else (nth(2, ins) if al_truthy(xa_be_x64_leaf_in_p(op, [3, 96, 142])) else None)))
                    )((nth(2, ins) if al_truthy(xa_be_x64_leaf_in_p(op, [2, 95])) else (nth(1, ins) if al_truthy(xa_be_x64_leaf_in_p(op, [3, 96, 142])) else -1)))
            )(head(ins))
            if pairp(ins)
            else None
        )
        if vecp(mo)
        else None
    )

# True when ins is a read-only Wave 4A-3 caller-stack load `[rbp + 16 + slot]` matching an entry of `stk-desc`
# carried in slot 3 of mode mo (never a store; pair adjacency and exact home/bounds are checked by
# `xa-be-leaf-prefix-ok-ex-p`).
def xa_be_x64_leaf_stk_p(ins, mo, win64_p):
    return (
        (
            (
                (
                    (
                        lambda op:
                            (
                                lambda base:
                                    (
                                        lambda disp:
                                            (
                                                lambda e:
                                                    (
                                                        (
                                                            (
                                                                lambda tag, home:
                                                                    ((
                                                                        (al_bool(al_num_eq(op, 2)) and al_equal(nth(1, ins), 11))
                                                                        if (pairp(home) and al_eq(head(home), sym("mem")))
                                                                        else (xa_be_x64_leaf_xmm_ok_p(nth(1, ins), win64_p) if al_num_eq(op, 95) else None)
                                                                    ) if al_equal(tag, "raw-f64") else (al_bool(al_num_eq(op, 135)) if (al_equal(tag, "raw-i32") or al_equal(tag, "raw-u32")) else (al_bool(al_num_eq(op, 38)) if al_equal(tag, "raw-bool") else al_bool(al_num_eq(op, 2)))))
                                                            )(nth(1, e), nth(3, e))
                                                            if (not al_eq(nth(3, e), sym("dead")))
                                                            else None
                                                        )
                                                        if (not (e is None))
                                                        else None
                                                    )
                                            )((xa_be_leaf_stk_entry(mo[3], disp) if (numberp(disp) and (disp >= 16)) else None))
                                    )((nth(3, ins) if al_equal(base, 5) else -1))
                            )((nth(2, ins) if al_truthy(xa_be_x64_leaf_in_p(op, [2, 38, 95, 135])) else -1))
                    )(head(ins))
                    if pairp(ins)
                    else None
                )
                if pairp(mo[3])
                else None
            )
            if (al_len(mo) > 3)
            else None
        )
        if vecp(mo)
        else None
    )

# Non-spill memory half of `xa-be-x64-leaf-mir-regs` (Section 3.3 MIR catalogue; `'ro` rejects all stores).
def xa_be_x64_leaf_mir_mem_regs(ins, op, rmask, win64_p, mem_p):
    ro_only = xa_be_leaf_mm_ro_only_p(mem_p)
    __xar_case_k = op
    if al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 261):
        if al_truthy(xa_be_x64_leaf_i32_p(nth(3, ins))):
            return xa_be_x64_leaf_rbits(ins, [1, 2], rmask, 0)
        else:
            return -1
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144):
        if ((not al_truthy(ro_only)) and al_truthy(xa_be_x64_leaf_i32_p(nth(2, ins)))):
            return xa_be_x64_leaf_rbits(ins, [1, 3], rmask, 0)
        else:
            return -1
    elif al_equal(__xar_case_k, 142):
        if ((not al_truthy(ro_only)) and
            al_truthy(xa_be_x64_leaf_i32_p(nth(2, ins))) and
            al_truthy(xa_be_x64_leaf_i32_p(nth(3, ins)))):
            return xa_be_x64_leaf_rbits(ins, [1], rmask, 0)
        else:
            return -1
    elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
        if (al_truthy(xa_be_x64_leaf_idx_ok_p(nth(3, ins))) and
            al_truthy(xa_be_x64_leaf_i32_p(xa_be_x64_leaf_idx_disp(ins)))):
            return xa_be_x64_leaf_rbits(ins, [1, 2, 3], rmask, 0)
        else:
            return -1
    elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 248):
        if ((not al_truthy(ro_only)) and
            al_truthy(xa_be_x64_leaf_idx_ok_p(nth(2, ins))) and
            al_truthy(xa_be_x64_leaf_i32_p(xa_be_x64_leaf_idx_disp(ins)))):
            return xa_be_x64_leaf_rbits(ins, [1, 2, 3], rmask, 0)
        else:
            return -1
    elif al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 114):
        if (al_truthy(xa_be_x64_leaf_i32_p(nth(3, ins))) and
            al_truthy(xa_be_x64_leaf_xmms_ok_p(ins, [1], win64_p))):
            return xa_be_x64_leaf_rbits(ins, [2], rmask, 0)
        else:
            return -1
    elif al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 115):
        if ((not al_truthy(ro_only)) and
            al_truthy(xa_be_x64_leaf_i32_p(nth(2, ins))) and
            al_truthy(xa_be_x64_leaf_xmms_ok_p(ins, [3], win64_p))):
            return xa_be_x64_leaf_rbits(ins, [1], rmask, 0)
        else:
            return -1
    elif al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197):
        if (al_truthy(xa_be_x64_leaf_idx_ok_p(nth(3, ins))) and
            al_truthy(xa_be_x64_leaf_i32_p(nth(4, ins))) and
            numberp(nth(5, ins)) and
            (nth(5, ins) >= 0) and
            (nth(5, ins) <= 3) and
            al_truthy(xa_be_x64_leaf_xmms_ok_p(ins, [1], win64_p))):
            return xa_be_x64_leaf_rbits(ins, [2, 3], rmask, 0)
        else:
            return -1
    else:
        return -1

# Scan one block up to its first ret/jmp: `(successors . falls-through-p)`, 'fail on a branch outside lm. A branch
# to the bailout label `bail` is an exit (the stub is appended later, only for Tier 2).
def xa_be_x64_leaf_u_succs(xs, lm, bail, acc):
    if (xs is None):
        return cons(acc, True)
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        if al_equal(op, 21):
            return cons(acc, None)
        elif (al_equal(op, 7) or al_equal(op, 8)):
            if al_truthy(xa_be_leaf_bail_any_p(nth(1, ins), bail)):
                return cons(acc, None)
            elif (nth(1, ins) in lm):
                return cons(cons(nth(1, ins), acc), None)
            else:
                return sym("fail")
        elif (al_equal(op, 5) or al_equal(op, 6)):
            if al_truthy(xa_be_leaf_bail_any_p(nth(2, ins), bail)):
                return xa_be_x64_leaf_u_succs(tail(xs), lm, bail, acc)
            elif (nth(2, ins) in lm):
                return xa_be_x64_leaf_u_succs(tail(xs), lm, bail, cons(nth(2, ins), acc))
            else:
                return sym("fail")
        else:
            return xa_be_x64_leaf_u_succs(tail(xs), lm, bail, acc)

# Unreachable-MIR sweep: mark every block reachable from wl (branches and fallthrough; bailout jumps are exits);
# 'fail when a reachable block falls off the end or branches outside the clone.
def xa_be_x64_leaf_u_reach(wl, bm, nxt, lm, bail, seen):
    if (wl is None):
        return seen
    elif al_truthy(seen.get(head(wl))):
        return xa_be_x64_leaf_u_reach(tail(wl), bm, nxt, lm, bail, seen)
    elif (not (head(wl) in bm)):
        return sym("fail")
    else:
        sr = xa_be_x64_leaf_u_succs(bm.get(head(wl)), lm, bail, None)
        if al_eq(sr, sym("fail")):
            return sym("fail")
        elif (al_truthy(tail(sr)) and (not (head(wl) in nxt))):
            return sym("fail")
        else:
            return xa_be_x64_leaf_u_reach(xa_rev_prepend(head(sr), (cons(nxt.get(head(wl)), tail(wl)) if al_truthy(tail(sr)) else tail(wl))), bm, nxt, lm, bail, map_put(seen, head(wl), True))

# Copy one reachable block up to its first ret/jmp (align16 padding kept after it), renaming branch targets through
# lm (short branches widened), each instruction checked by `xa-be-x64-leaf-mir-regs`. Returns
# `(rev-acc . used-mask)` or 'fail.
def xa_be_x64_leaf_u_emit_insts(xs, lm, rmask, win64_p, mem_p, dead, acc, used):
    if (xs is None):
        return cons(acc, used)
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        if al_truthy(dead):
            return xa_be_x64_leaf_u_emit_insts(tail(xs), lm, rmask, win64_p, mem_p, True, (
                cons(ins, acc)
                if (al_equal(ins, [51]) or al_equal(ins, [191]) or al_equal(ins, [267]))
                else acc
            ), used)
        else:
            m = xa_be_x64_leaf_mir_regs(ins, lm, rmask, win64_p, mem_p)
            if (m < 0):
                return sym("fail")
            elif al_equal(op, 21):
                return xa_be_x64_leaf_u_emit_insts(tail(xs), lm, rmask, win64_p, mem_p, True, cons(ins, acc), (used | m))
            elif (al_equal(op, 7) or al_equal(op, 8)):
                return xa_be_x64_leaf_u_emit_insts(tail(xs), lm, rmask, win64_p, mem_p, True, cons([7, lm.get(nth(1, ins))], acc), used)
            elif (al_equal(op, 5) or al_equal(op, 6)):
                return xa_be_x64_leaf_u_emit_insts(tail(xs), lm, rmask, win64_p, mem_p, None, cons([5, nth(1, ins), lm.get(nth(2, ins))], acc), used)
            else:
                return xa_be_x64_leaf_u_emit_insts(tail(xs), lm, rmask, win64_p, mem_p, None, cons(ins, acc), (used | m))

# Emit the swept blocks in layout order under their clone labels: `(rev-acc . used-mask)` or 'fail.
def xa_be_x64_leaf_u_emit_blks(blks, seen, lm, rmask, win64_p, mem_p, acc, used):
    if (blks is None):
        return cons(acc, used)
    elif (seen.get(head(head(blks))) is None):
        return xa_be_x64_leaf_u_emit_blks(tail(blks), seen, lm, rmask, win64_p, mem_p, acc, used)
    else:
        r = xa_be_x64_leaf_u_emit_insts(tail(head(blks)), lm, rmask, win64_p, mem_p, None, cons([0, lm.get(head(head(blks)))], acc), used)
        if al_eq(r, sym("fail")):
            return sym("fail")
        else:
            return xa_be_x64_leaf_u_emit_blks(tail(blks), seen, lm, rmask, win64_p, mem_p, head(r), tail(r))

# Number of branches to the bailout label left in the swept stream (Tier 2 iff positive).
def xa_be_leaf_bail_refs(xs, bail, n):
    if (xs is None):
        return n
    elif (pairp(head(xs)) and
        ((al_truthy(xa_be_x64_leaf_in_p(head(head(xs)), [5, 6])) and
                al_truthy(xa_be_leaf_bail_any_p(nth(2, head(xs)), bail))) or
            (al_truthy(xa_be_x64_leaf_in_p(head(head(xs)), [7, 8])) and
                al_truthy(xa_be_leaf_bail_any_p(nth(1, head(xs)), bail))))):
        return xa_be_leaf_bail_refs(tail(xs), bail, al_wrap((n + 1)))
    else:
        return xa_be_leaf_bail_refs(tail(xs), bail, n)

# Callee-saved registers (in cs-order) whose bit is set in used.
def xa_be_leaf_used_cs(order, used, acc):
    if (order is None):
        return reverse(acc)
    elif (not al_num_eq((used & al_wrap((1 << (head(order) & 63)))), 0)):
        return xa_be_leaf_used_cs(tail(order), used, cons(head(order), acc))
    else:
        return xa_be_leaf_used_cs(tail(order), used, acc)

# Strip the RA-emitted frame of a spilling clone body: `push rbp; mov rbp, rsp; [push imm;] [sub rsp, S]` at entry and
# `mov rsp, rbp; pop rbp; ret` at every exit (the canonical leaf template replaces both). Returns `#(body h s)` with
# the RA spill slots in `[-(h + s), -h)` (h = 8 with the header push), `#(xs 0 0)` for a frameless body, or 'fail.
def xa_be_x64_leaf_ra_unframe(xs):
    if (not (pairp(xs) and al_equal(head(xs), [18, 5]))):
        return [xs, 0, 0]
    elif (not (pairp(tail(xs)) and al_equal(nth(1, xs), [1, 5, 4]))):
        return sym("fail")
    else:
        r1 = tail(tail(xs))
        h = (8 if (pairp(r1) and pairp(head(r1)) and al_equal(head(head(r1)), 20)) else 0)
        r2 = (tail(r1) if al_num_eq(h, 8) else r1)
        s = (
            nth(2, head(r2))
            if (pairp(r2) and
                pairp(head(r2)) and
                al_equal(head(head(r2)), 12) and
                al_equal(nth(1, head(r2)), 4) and
                numberp(nth(2, head(r2))))
            else 0
        )
        r3 = (tail(r2) if (s > 0) else r2)
        if ((not al_num_eq((s & 7), 0)) or (s > 3840)):
            return sym("fail")
        else:
            return [xa_be_x64_leaf_unframe_exits(r3, None), h, s]

# Replace every `mov rsp, rbp; pop rbp; ret` exit with a plain `ret`.
def xa_be_x64_leaf_unframe_exits(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif (al_equal(head(xs), [1, 4, 5]) and
        pairp(tail(xs)) and
        al_equal(nth(1, xs), [19, 5]) and
        pairp(tail(tail(xs))) and
        al_equal(nth(2, xs), [21])):
        return xa_be_x64_leaf_unframe_exits(tail(tail(tail(xs))), cons([21], acc))
    else:
        return xa_be_x64_leaf_unframe_exits(tail(xs), cons(head(xs), acc))

# Remap the private negative RA spill slot offsets of a clone body into the descriptor's private spill area: a slot
# `off < 0` of the RA frame (header h) moves to `off + h - 8k - 8 * nsaves` below the callee-saved pushes and the
# raw-argument slots. Positive `[rbp + 16 + slot]` caller-stack argument loads are NEVER modified.
def xa_be_x64_leaf_remap_spills(xs, delta, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        return xa_be_x64_leaf_remap_spills(tail(xs), delta, cons(
            ([op, nth(1, ins), 5, al_wrap((nth(3, ins) + delta))] if (al_truthy(xa_be_x64_leaf_in_p(op, [2, 14, 95])) and
                al_equal(nth(2, ins), 5) and
                numberp(nth(3, ins)) and
                (nth(3, ins) < 0)) else ([op, 5, al_wrap((nth(2, ins) + delta)), nth(3, ins)] if (al_truthy(xa_be_x64_leaf_in_p(op, [3, 96, 142])) and
                al_equal(nth(1, ins), 5) and
                numberp(nth(2, ins)) and
                (nth(2, ins) < 0)) else ins)),
            acc
        ))

# Minimum negative `[rbp + off]` spill offset used in xs (0 if none).
def xa_be_x64_leaf_min_neg_rbp(xs, mn):
    if (xs is None):
        return mn
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        off = (nth(3, ins) if (al_truthy(xa_be_x64_leaf_in_p(op, [2, 14, 95])) and
            al_equal(nth(2, ins), 5) and
            numberp(nth(3, ins)) and
            (nth(3, ins) < 0)) else (nth(2, ins) if (al_truthy(xa_be_x64_leaf_in_p(op, [3, 96, 142])) and
            al_equal(nth(1, ins), 5) and
            numberp(nth(2, ins)) and
            (nth(2, ins) < 0)) else 0))
        return xa_be_x64_leaf_min_neg_rbp(tail(xs), (off if (off < mn) else mn))

# True when x86-64 MIR list xs references private slot `[rbp + off]`.
def xa_be_x64_leaf_uses_rbp_off_p(xs, off):
    if (xs is None):
        return None
    elif al_truthy((
        lambda ins:
            (
                lambda op:
                    al_or(
                        (
                            (al_equal(nth(2, ins), 5) and al_equal(nth(3, ins), off))
                            if al_truthy(xa_be_x64_leaf_in_p(op, [2, 95]))
                            else None
                        ),
                        lambda: (
                            (al_equal(nth(1, ins), 5) and al_equal(nth(2, ins), off))
                            if al_truthy(xa_be_x64_leaf_in_p(op, [3, 96, 142]))
                            else None
                        )
                    )
            )((head(ins) if pairp(ins) else None))
    )(head(xs))):
        return True
    else:
        return xa_be_x64_leaf_uses_rbp_off_p(tail(xs), off)

# Verify `stk-desc` matches every `"stack"` entry of canonical classifier `cls-list` paired with `tags` in exact order.
def xa_be_leaf_stk_desc_matches_cls_p(stk_desc, cls_list, tags):
    if ((cls_list is None) or (tags is None)):
        return al_bool((stk_desc is None))
    elif (not al_equal(nth(1, head(cls_list)), "stack")):
        return xa_be_leaf_stk_desc_matches_cls_p(stk_desc, tail(cls_list), tail(tags))
    elif (stk_desc is None):
        return None
    else:
        c = head(cls_list)
        e = head(stk_desc)
        return (
            (
                (
                    (
                        (
                            xa_be_leaf_stk_desc_matches_cls_p(tail(stk_desc), tail(cls_list), tail(tags))
                            if al_equal(nth(2, e), nth(3, c))
                            else None
                        )
                        if al_equal(nth(1, e), head(tags))
                        else None
                    )
                    if al_equal(nth(0, e), al_wrap((16 + nth(2, c))))
                    else None
                )
                if al_num_eq(xa_list_len(e), 4)
                else None
            )
            if pairp(e)
            else None
        )

# True when any entry of `stk-desc` already has register home `(gpr . r)`.
def xa_be_leaf_stk_has_gpr_p(stk_desc, r):
    if (stk_desc is None):
        return None
    elif al_equal(nth(3, head(stk_desc)), cons(sym("gpr"), r)):
        return True
    else:
        return xa_be_leaf_stk_has_gpr_p(tail(stk_desc), r)

# Locate the exact straight-line entry caller-stack load of `disp` for `tg` into scratch register `scratch`:
# returns the index right after the load (or `raw-i32` pair), or -1 if absent before any branch/label/terminator.
def xa_be_leaf_promo_find_load(code, i, disp, tg, isa, scratch):
    if (i >= al_len(code)):
        return -1
    else:
        ins = al_vec_ref(code, i)
        x64_p = al_equal(isa, "x86-64")
        op = (head(ins) if pairp(ins) else None)
        if (not pairp(ins)):
            return -1
        elif ((i > 0) and al_equal(op, (0 if al_truthy(x64_p) else sym("lbl")))):
            return -1
        elif (al_truthy(x64_p) and al_equal(tg, "raw-i32") and al_equal(ins, [135, scratch, 5, disp])):
            if ((al_wrap((i + 1)) < al_len(code)) and
                al_equal(al_vec_ref(code, al_wrap((i + 1))), [145, 32, scratch, scratch])):
                return al_wrap((i + 2))
            else:
                return -1
        elif (al_truthy(x64_p) and al_equal(tg, "raw-u32") and al_equal(ins, [135, scratch, 5, disp])):
            return al_wrap((i + 1))
        elif (al_truthy(x64_p) and al_equal(tg, "raw-bool") and al_equal(ins, [38, scratch, 5, disp])):
            return al_wrap((i + 1))
        elif (al_truthy(x64_p) and
            (not al_equal(tg, "raw-i32")) and
            (not al_equal(tg, "raw-u32")) and
            (not al_equal(tg, "raw-bool")) and
            al_equal(ins, [2, scratch, 5, disp])):
            return al_wrap((i + 1))
        elif ((not al_truthy(x64_p)) and
            al_equal(tg, "raw-i32") and
            al_equal(ins, [sym("ldrsw-x"), scratch, 29, disp])):
            return al_wrap((i + 1))
        elif ((not al_truthy(x64_p)) and
            al_equal(tg, "raw-u32") and
            al_equal(ins, [sym("ldr-w"), scratch, 29, disp])):
            return al_wrap((i + 1))
        elif ((not al_truthy(x64_p)) and
            al_equal(tg, "raw-bool") and
            al_equal(ins, [sym("ldr-b"), scratch, 29, disp])):
            return al_wrap((i + 1))
        elif ((not al_truthy(x64_p)) and
            (not al_equal(tg, "raw-i32")) and
            (not al_equal(tg, "raw-u32")) and
            (not al_equal(tg, "raw-bool")) and
            al_equal(ins, [sym("ldr-x"), scratch, 29, disp])):
            return al_wrap((i + 1))
        elif (al_truthy(xa_be_leaf_mir_term_p(ins, isa)) or (not (xa_be_leaf_mir_br_lbl(ins, isa) is None))):
            return -1
        else:
            return xa_be_leaf_promo_find_load(code, al_wrap((i + 1)), disp, tg, isa, scratch)

# Skip 0..fuel straight-line in-place scratch tag-conversion ops starting at index j.
def xa_be_leaf_promo_skip_conv(code, j, isa, fuel):
    if ((j >= al_len(code)) or (fuel <= 0)):
        return j
    elif al_truthy((
        xa_be_leaf_x64_r11_conv_p(al_vec_ref(code, j))
        if al_equal(isa, "x86-64")
        else xa_be_leaf_a64_x16_conv_p(al_vec_ref(code, j))
    )):
        return xa_be_leaf_promo_skip_conv(code, al_wrap((j + 1)), isa, al_wrap((fuel - 1)))
    else:
        return j

# True when `ins` is a read-only frame-pointer load (`[rbp + disp]` on x86-64, `[x29, #disp]` on AArch64) into a
# non-frame register. Every other instruction touching `rbp`/`rsp` (x86-64) or `x29`/`x30`/`sp` (AArch64), including
# ANY private stack store (GPR, FPR, vector, narrow, wide, pair, immediate, indexed, push, RMW, or address-taking
# `lea`/`add` of `rbp`/`x29`/`sp`), is rejected by `xa-be-leaf-promo-priv-store-p`.
def xa_be_leaf_promo_fp_load_p(ins, isa):
    return (
        (
            lambda op:
                (
                    (
                        (
                            al_equal(nth(2, ins), 5) and
                            (
                                numberp(nth(3, ins)) and
                                (al_bool(al_num_eq(op, 95)) or al_bool((not al_truthy(xa_be_leaf_x64_fp_sp_p(nth(1, ins))))))
                            )
                        )
                        if al_truthy(xa_be_x64_leaf_in_p(op, [2, 38, 95, 135]))
                        else None
                    )
                    if al_equal(isa, "x86-64")
                    else (
                        (
                            (
                                al_or(
                                    xa_be_x64_leaf_in_p(op, [sym("ldr-d"), sym("ldur-d")]),
                                    lambda: al_bool((not al_truthy(xa_be_leaf_a64_fp_sp_p(nth(1, ins)))))
                                )
                                if numberp(nth(3, ins))
                                else None
                            )
                            if al_equal(nth(2, ins), 29)
                            else None
                        )
                        if al_truthy(xa_be_x64_leaf_in_p(
                            op,
                            [
                                sym("ldr-x"),
                                sym("ldr-w"),
                                sym("ldrsw-x"),
                                sym("ldr-b"),
                                sym("ldr-d"),
                                sym("ldur-x"),
                                sym("ldur-d")
                            ]
                        ))
                        else None
                    )
                )
        )(head(ins))
        if pairp(ins)
        else None
    )

# True when `ins` is ANY private stack store or other forbidden frame/stack-pointer access (GPR, FPR, vector,
# narrow, wide, pair, immediate, indexed, push/pop/call/probe, RMW, or address-taking `lea`/`add` of `rbp`/`rsp`/
# `x29`/`x30`/`sp`): rejects promotion unconditionally with zero copy-tracking heuristics (Sol-R3-H1 / Opus-R3-L1).
def xa_be_leaf_promo_priv_store_p(ins, isa):
    if (not pairp(ins)):
        return True
    elif al_truthy(xa_be_leaf_promo_fp_load_p(ins, isa)):
        return None
    elif al_equal(isa, "x86-64"):
        return xa_be_leaf_x64_touches_fp_sp_p(ins)
    else:
        return xa_be_leaf_a64_touches_fp_sp_p(ins)

# Update scratch-liveness across known leaf MIR instruction `ins`: returns `'keep`, `'kill` (writes `scratch`),
# or `'bad` on any unknown opcode (fail closed). No copy-alias heuristics are needed because ANY reachable private
# stack store after the promoted load rejects promotion unconditionally.
def xa_be_leaf_promo_step(ins, isa, scratch):
    if (not pairp(ins)):
        return sym("bad")
    else:
        op = head(ins)
        if al_equal(isa, "x86-64"):
            if (not numberp(op)):
                return sym("bad")
            else:
                __xar_case_k = op
                if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191) or al_equal(__xar_case_k, 267) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 248) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 184) or al_equal(__xar_case_k, 185) or al_equal(__xar_case_k, 195) or al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 92):
                    return sym("keep")
                elif al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66):
                    if (al_equal(scratch, 0) or al_equal(scratch, 2)):
                        return sym("kill")
                    else:
                        return sym("keep")
                elif al_equal(__xar_case_k, 52):
                    if al_equal(scratch, 2):
                        return sym("kill")
                    else:
                        return sym("keep")
                elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 140) or al_equal(__xar_case_k, 145):
                    if al_equal(nth(2, ins), scratch):
                        return sym("kill")
                    else:
                        return sym("keep")
                elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 163) or al_equal(__xar_case_k, 183) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247) or al_equal(__xar_case_k, 261) or al_equal(__xar_case_k, 266):
                    if al_equal(nth(1, ins), scratch):
                        return sym("kill")
                    else:
                        return sym("keep")
                else:
                    return sym("bad")
        elif (not symbolp(op)):
            return sym("bad")
        else:
            __xar_case_k = op
            if al_equal(__xar_case_k, sym("lbl")) or al_equal(__xar_case_k, sym("nop")) or al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmn-i")) or al_equal(__xar_case_k, sym("cmp-i12")) or al_equal(__xar_case_k, sym("cmn-i12")) or al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("tst-bm0")) or al_equal(__xar_case_k, sym("ccmp-i")) or al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("cmp-r-asr63")) or al_equal(__xar_case_k, sym("tst-r")) or al_equal(__xar_case_k, sym("cmp-r-lsl")) or al_equal(__xar_case_k, sym("cmp-r-lsr")) or al_equal(__xar_case_k, sym("cmp-r-asr")) or al_equal(__xar_case_k, sym("tst-r-lsl")) or al_equal(__xar_case_k, sym("tst-r-lsr")) or al_equal(__xar_case_k, sym("tst-r-asr")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("fadd-d")) or al_equal(__xar_case_k, sym("fsub-d")) or al_equal(__xar_case_k, sym("fmul-d")) or al_equal(__xar_case_k, sym("fdiv-d")) or al_equal(__xar_case_k, sym("fsqrt-d")) or al_equal(__xar_case_k, sym("frintm-d")) or al_equal(__xar_case_k, sym("frintp-d")) or al_equal(__xar_case_k, sym("frintz-d")) or al_equal(__xar_case_k, sym("fmov-dd")) or al_equal(__xar_case_k, sym("fcvt-ds")) or al_equal(__xar_case_k, sym("fcvt-sd")) or al_equal(__xar_case_k, sym("fmadd-d")) or al_equal(__xar_case_k, sym("fmsub-d")) or al_equal(__xar_case_k, sym("fcmp-d")) or al_equal(__xar_case_k, sym("fcsel-d")) or al_equal(__xar_case_k, sym("fmov-dx")) or al_equal(__xar_case_k, sym("scvtf-dx")) or al_equal(__xar_case_k, sym("v-movi0")) or al_equal(__xar_case_k, sym("fmov-di")):
                return sym("keep")
            elif al_equal(__xar_case_k, sym("ldp-off")):
                if (al_equal(nth(1, ins), scratch) or al_equal(nth(2, ins), scratch)):
                    return sym("kill")
                else:
                    return sym("keep")
            elif al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("movk")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("clz")) or al_equal(__xar_case_k, sym("rbit")) or al_equal(__xar_case_k, sym("rev")) or al_equal(__xar_case_k, sym("rev32")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("ror-i32")) or al_equal(__xar_case_k, sym("ror-i64")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm0")) or al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("bic-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("smulh")) or al_equal(__xar_case_k, sym("umulh")) or al_equal(__xar_case_k, sym("lslv")) or al_equal(__xar_case_k, sym("lsrv")) or al_equal(__xar_case_k, sym("asrv")) or al_equal(__xar_case_k, sym("rorv")) or al_equal(__xar_case_k, sym("rorv32")) or al_equal(__xar_case_k, sym("sdiv")) or al_equal(__xar_case_k, sym("udiv")) or al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("msub")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsr")) or al_equal(__xar_case_k, sym("sub-r-asr")) or al_equal(__xar_case_k, sym("and-r-lsl")) or al_equal(__xar_case_k, sym("and-r-lsr")) or al_equal(__xar_case_k, sym("and-r-asr")) or al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("orr-r-lsr")) or al_equal(__xar_case_k, sym("orr-r-asr")) or al_equal(__xar_case_k, sym("eor-r-lsl")) or al_equal(__xar_case_k, sym("eor-r-lsr")) or al_equal(__xar_case_k, sym("eor-r-asr")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("subs-r")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("adds-i12")) or al_equal(__xar_case_k, sym("subs-i12")) or al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("csinc")) or al_equal(__xar_case_k, sym("csinv")) or al_equal(__xar_case_k, sym("csneg")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("adr-ldr-x")) or al_equal(__xar_case_k, sym("adr-lbl-add")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldrsb-rx")):
                if al_equal(nth(1, ins), scratch):
                    return sym("kill")
                else:
                    return sym("keep")
            else:
                return sym("bad")

# Forward CFG walk from `j1` (right after a promoted candidate load + in-place conversions): visits EVERY instruction
# reachable from `j1` (never stopping on scratch kill), rejects immediately on ANY private stack store (GPR, FPR,
# vector, narrow, wide, pair, immediate, indexed, push, RMW, or any non-load access to `rbp`/`rsp`/`x29`/`x30`/`sp`)
# or any unknown opcode / bad branch / fall-off, and requires `scratch` to actually be read before overwrite on at
# least one path (blocking omitted/dead stores).
def xa_be_leaf_promo_walk(code, wl, isa, scratch, lbls, bail, seen, any_read):
    if (wl is None):
        return any_read
    else:
        i = head(head(wl))
        live = tail(head(wl))
        rest = tail(wl)
        bit = (2 if al_truthy(live) else 1)
        if ((i < 0) or (i >= al_len(code))):
            return None
        else:
            old = (seen.get(i) if (i in seen) else 0)
            if (not al_num_eq((old & bit), 0)):
                return xa_be_leaf_promo_walk(code, rest, isa, scratch, lbls, bail, seen, any_read)
            else:
                seen1 = map_put(seen, i, (old | bit))
                ins = al_vec_ref(code, i)
                x64_p = al_equal(isa, "x86-64")
                op = (head(ins) if pairp(ins) else None)
                if (not pairp(ins)):
                    return None
                elif al_equal(op, (0 if al_truthy(x64_p) else sym("lbl"))):
                    return xa_be_leaf_promo_walk(code, cons(cons(al_wrap((i + 1)), live), rest), isa, scratch, lbls, bail, seen1, any_read)
                elif al_truthy(xa_be_leaf_promo_priv_store_p(ins, isa)):
                    return None
                else:
                    rd_hit = (
                        (
                            xa_be_x64_leaf_reads_reg_p(ins, scratch)
                            if al_truthy(x64_p)
                            else xa_be_a64_leaf_reads_gpr_p(ins, scratch)
                        )
                        if al_truthy(live)
                        else None
                    )
                    ar1 = (any_read if al_truthy(any_read) else rd_hit)
                    st = xa_be_leaf_promo_step(ins, isa, scratch)
                    live1 = (al_eq(st, sym("keep")) if al_truthy(live) else None)
                    l = xa_be_leaf_mir_br_lbl(ins, isa)
                    bail_p = xa_be_leaf_bail_any_p(l, bail)
                    if al_eq(st, sym("bad")):
                        return None
                    elif al_truthy(xa_be_leaf_mir_term_p(ins, isa)):
                        if ((l is None) or al_truthy(bail_p)):
                            return xa_be_leaf_promo_walk(code, rest, isa, scratch, lbls, bail, seen1, ar1)
                        elif (l in lbls):
                            return xa_be_leaf_promo_walk(code, cons(cons(lbls.get(l), live1), rest), isa, scratch, lbls, bail, seen1, ar1)
                        else:
                            return None
                    elif (not (l is None)):
                        if al_truthy(bail_p):
                            return xa_be_leaf_promo_walk(code, cons(cons(al_wrap((i + 1)), live1), rest), isa, scratch, lbls, bail, seen1, ar1)
                        elif (l in lbls):
                            return xa_be_leaf_promo_walk(code, cons(cons(al_wrap((i + 1)), live1), cons(cons(lbls.get(l), live1), rest)), isa, scratch, lbls, bail, seen1, ar1)
                        else:
                            return None
                    else:
                        return xa_be_leaf_promo_walk(code, cons(cons(al_wrap((i + 1)), live1), rest), isa, scratch, lbls, bail, seen1, ar1)

# True iff a non-`raw-f64` spilled parameter whose RA slot disappeared from `code` is a genuine peephole-forwarded
# scratch home: its exact caller-stack load into `scratch` sits in the straight-line entry prefix, NO private stack
# store of any kind is reachable after the promoted load, and `scratch` is actually read before kill.
def xa_be_leaf_promo_forwarded_p(code, disp, tg, isa, scratch, lbls, bail):
    x64_p = al_equal(isa, "x86-64")
    lbl0_p = (
        al_bool((al_len(code) > 0)) and
        (pairp(code[0]) and al_equal(head(code[0]), (0 if al_truthy(x64_p) else sym("lbl"))))
    )
    j0 = xa_be_leaf_promo_find_load(code, (1 if al_truthy(lbl0_p) else 0), disp, tg, isa, scratch)
    if (j0 < 0):
        return None
    else:
        j1 = xa_be_leaf_promo_skip_conv(code, j0, isa, (4 if al_truthy(x64_p) else 3))
        return xa_be_leaf_promo_walk(code, [cons(j1, True)], isa, scratch, lbls, bail, {}, None)

# Remap any `(mem . ra-off)` spill homes in `stk-desc` by `delta` into final descriptor offsets; when a non-`raw-f64`
# integer/bool/ptr RA spill slot was genuinely eliminated by peephole forwarding into scratch register `scratch`
# (at most ONE promoted home per scratch register, ZERO reachable private stack stores after the promoted load, and
# scratch actually read before kill), promote its exact home to `(gpr . scratch)`. Never promotes `raw-f64`.
def xa_be_leaf_remap_stk_desc_body_ex(stk_desc, delta, body, isa, scratch, bail):
    code = xa_air_list_to_vec(body)
    lbls = xa_be_leaf_mir_labels(code, 0, (0 if al_equal(isa, "x86-64") else sym("lbl")), {})
    pused = xa_be_leaf_stk_has_gpr_p(stk_desc, scratch)
    return xa_be_leaf_remap_stk_desc_loop(stk_desc, delta, body, code, isa, scratch, lbls, bail, pused, None)

def xa_be_leaf_remap_stk_desc_loop(stk_desc, delta, body, code, isa, scratch, lbls, bail, pused, acc):
    if (stk_desc is None):
        return reverse(acc)
    else:
        e = head(stk_desc)
        disp = nth(0, e)
        tg = nth(1, e)
        h = nth(3, e)
        promo = (
            (
                (
                    (
                        (
                            xa_be_leaf_promo_forwarded_p(code, disp, tg, isa, scratch, lbls, bail)
                            if (not al_truthy((
                                xa_be_x64_leaf_uses_rbp_off_p(body, tail(h))
                                if al_equal(isa, "x86-64")
                                else xa_be_a64_leaf_uses_fp_off_p(body, tail(h))
                            )))
                            else None
                        )
                        if (not al_equal(tg, "raw-f64"))
                        else None
                    )
                    if al_eq(head(h), sym("mem"))
                    else None
                )
                if pairp(h)
                else None
            )
            if (not al_truthy(pused))
            else None
        )
        h1 = (h if (not (pairp(h) and al_eq(head(h), sym("mem")))) else (cons(sym("gpr"), scratch) if al_truthy(promo) else cons(sym("mem"), al_wrap((tail(h) + delta)))))
        return xa_be_leaf_remap_stk_desc_loop(tail(stk_desc), delta, body, code, isa, scratch, lbls, bail, (pused if al_truthy(pused) else promo), cons([disp, tg, nth(2, e), h1], acc))

# True when provenance tag `v` tracks a restricted pointer (`'ro`, `'al`, or poisoned `'bad-al`).
def xa_be_leaf_prov_tracked_p(v):
    return (al_eq(v, sym("ro")) or (al_eq(v, sym("bad-al")) or (pairp(v) and al_eq(head(v), sym("al")))))

# True when any tracked negative private spill slot `s < 0` in `pt` overlaps frame range `[lo, hi)`.
def xa_be_leaf_prov_ovlp_spill_p(pt, lo, hi, ks):
    if (ks is None):
        return None
    elif ((head(ks) < 0) and
        al_truthy(xa_be_leaf_prov_tracked_p(pt.get(head(ks)))) and
        (head(ks) < hi) and
        ((head(ks) + 8) > lo)):
        return True
    else:
        return xa_be_leaf_prov_ovlp_spill_p(pt, lo, hi, tail(ks))

# Check a base+disp memory access of `sz` bytes through tag `tg` (`'al` carries `(list 'al base-off rem)`).
def xa_be_leaf_prov_mem_ok_p(pt, tg, disp, sz, store_p, ffi_p):
    if al_eq(tg, sym("bad-al")):
        return None
    elif al_eq(tg, sym("ro")):
        return al_bool((not al_truthy(store_p)))
    elif (pairp(tg) and al_eq(head(tg), sym("al"))):
        d = nth(1, tg)
        rem = nth(2, tg)
        return (
            (
                (
                    (
                        store_p
                        if al_truthy(store_p)
                        else al_bool((not al_truthy(xa_be_leaf_prov_ovlp_spill_p(pt, (d + disp), ((d + disp) + sz), map_keys(pt)))))
                    )
                    if ((disp + sz) <= rem)
                    else None
                )
                if (disp >= 0)
                else None
            )
            if numberp(disp)
            else None
        )
    else:
        return ffi_p

# Check an indexed memory access `[base + idx*sc + disp]` of `sz` bytes symmetrically across `tb` and `ti`.
def xa_be_leaf_prov_idx_ok_p(pt, tb, ti, disp, sc, sz, store_p, ffi_p):
    if (al_eq(tb, sym("bad-al")) or al_eq(ti, sym("bad-al"))):
        return None
    elif (al_truthy(xa_be_leaf_prov_tracked_p(tb)) and al_truthy(xa_be_leaf_prov_tracked_p(ti))):
        return None
    elif al_eq(tb, sym("ro")):
        return al_bool((not al_truthy(store_p)))
    elif al_eq(ti, sym("ro")):
        return (al_bool((not al_truthy(store_p))) and al_bool(al_num_eq(sc, 1)))
    elif (pairp(tb) and al_eq(head(tb), sym("al"))):
        d = nth(1, tb)
        rem = nth(2, tb)
        if (pairp(ti) and al_eq(head(ti), sym("k"))):
            eo = (disp + (tail(ti) * sc))
            return (
                (
                    (
                        store_p
                        if al_truthy(store_p)
                        else al_bool((not al_truthy(xa_be_leaf_prov_ovlp_spill_p(pt, (d + eo), ((d + eo) + sz), map_keys(pt)))))
                    )
                    if ((eo + sz) <= rem)
                    else None
                )
                if (eo >= 0)
                else None
            )
        else:
            return (
                (
                    (
                        (
                            store_p
                            if al_truthy(store_p)
                            else al_bool((not al_truthy(xa_be_leaf_prov_ovlp_spill_p(pt, d, (d + rem), map_keys(pt)))))
                        )
                        if ((disp + sz) <= rem)
                        else None
                    )
                    if (disp >= 0)
                    else None
                )
                if numberp(disp)
                else None
            )
    elif (pairp(ti) and al_eq(head(ti), sym("al"))):
        d = nth(1, ti)
        rem = nth(2, ti)
        if (not al_num_eq(sc, 1)):
            return None
        elif (pairp(tb) and al_eq(head(tb), sym("k"))):
            eo = (disp + tail(tb))
            return (
                (
                    (
                        store_p
                        if al_truthy(store_p)
                        else al_bool((not al_truthy(xa_be_leaf_prov_ovlp_spill_p(pt, (d + eo), ((d + eo) + sz), map_keys(pt)))))
                    )
                    if ((eo + sz) <= rem)
                    else None
                )
                if (eo >= 0)
                else None
            )
        else:
            return (
                (
                    (
                        (
                            store_p
                            if al_truthy(store_p)
                            else al_bool((not al_truthy(xa_be_leaf_prov_ovlp_spill_p(pt, d, (d + rem), map_keys(pt)))))
                        )
                        if ((disp + sz) <= rem)
                        else None
                    )
                    if (disp >= 0)
                    else None
                )
                if numberp(disp)
                else None
            )
    else:
        return ffi_p

# Advance a provenance tag by constant byte offset `imm` (out-of-range `'al` offset poisons to `'bad-al`).
def xa_be_leaf_prov_off(tg, imm):
    if al_eq(tg, sym("bad-al")):
        return sym("bad-al")
    elif al_eq(tg, sym("ro")):
        return sym("ro")
    elif (pairp(tg) and al_eq(head(tg), sym("al"))):
        if (numberp(imm) and (not f64p(imm)) and (imm >= 0) and (imm < nth(2, tg))):
            return [sym("al"), (nth(1, tg) + imm), (nth(2, tg) - imm)]
        else:
            return sym("bad-al")
    else:
        return None

# Combine two operands under `add`/`lea`/`add-r`/`add-r-lsl` (`t1 + t2 * sc + disp`); adding a non-constant
# register to `'al` or combining two tracked pointers poisons to `'bad-al`.
def xa_be_leaf_prov_comb(t1, t2, disp, sc):
    if (al_eq(t1, sym("bad-al")) or al_eq(t2, sym("bad-al"))):
        return sym("bad-al")
    elif (al_truthy(xa_be_leaf_prov_tracked_p(t1)) and al_truthy(xa_be_leaf_prov_tracked_p(t2))):
        return sym("bad-al")
    elif al_eq(t1, sym("ro")):
        return sym("ro")
    elif al_eq(t2, sym("ro")):
        if al_num_eq(sc, 1):
            return sym("ro")
        else:
            return sym("bad-al")
    elif (pairp(t1) and al_eq(head(t1), sym("al"))):
        if (pairp(t2) and al_eq(head(t2), sym("k"))):
            return xa_be_leaf_prov_off(t1, (disp + (tail(t2) * sc)))
        else:
            return sym("bad-al")
    elif (pairp(t2) and al_eq(head(t2), sym("al"))):
        if (al_num_eq(sc, 1) and pairp(t1) and al_eq(head(t1), sym("k"))):
            return xa_be_leaf_prov_off(t2, (disp + tail(t1)))
        else:
            return sym("bad-al")
    else:
        return None

# Map update helper deleting key `k` when `v` is nil.
def xa_be_leaf_prov_set(pt, k, v):
    if (v is None):
        if (k in pt):
            return map_del(pt, k)
        else:
            return pt
    else:
        return map_put(pt, k, v)

# Poison tracked negative private spill slots overlapping `[lo, hi)` to `'bad-al` (and drop overlapping constants)
# on any store through an `'al` pointer; disjoint RA spill slots outside `[lo, hi)` keep their exact provenance.
def xa_be_leaf_prov_clr_spills(pt, lo, hi, ks):
    if (ks is None):
        return pt
    else:
        k = head(ks)
        return xa_be_leaf_prov_clr_spills((
            (
                map_put(pt, k, sym("bad-al"))
                if al_truthy(xa_be_leaf_prov_tracked_p(pt.get(k)))
                else map_del(pt, k)
            )
            if ((k < 0) and (k < hi) and ((k + 8) > lo))
            else pt
        ), lo, hi, tail(ks))

# True when `ins` reads any tracked GPR (`'ro`, `'al`, `'bad-al`) present in `pt`.
def xa_be_leaf_prov_reads_tr_p(ins, pt, isa, ks):
    if (ks is None):
        return None
    elif ((head(ks) >= 0) and
        al_truthy(xa_be_leaf_prov_tracked_p(pt.get(head(ks)))) and
        al_truthy((
            xa_be_x64_leaf_reads_reg_p(ins, head(ks))
            if al_equal(isa, "x86-64")
            else xa_be_a64_leaf_reads_gpr_p(ins, head(ks))
        ))):
        return True
    else:
        return xa_be_leaf_prov_reads_tr_p(ins, pt, isa, tail(ks))

# GPRs written by an x86-64 MIR instruction (for conservative kill/poison).
def xa_be_leaf_x64_gw(ins):
    op = (head(ins) if pairp(ins) else None)
    if (not numberp(op)):
        return None
    else:
        __xar_case_k = op
        if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191) or al_equal(__xar_case_k, 267) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 248) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 184) or al_equal(__xar_case_k, 185) or al_equal(__xar_case_k, 195) or al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 263):
            return None
        elif al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66):
            return [0, 2]
        elif al_equal(__xar_case_k, 52):
            return [2]
        elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 140) or al_equal(__xar_case_k, 145):
            return [nth(2, ins)]
        else:
            return [nth(1, ins)]

# Apply kill or `'bad-al` poison to every GPR written by `ins` (never washes tracked provenance out to nil).
def xa_be_leaf_prov_kill_ws(pt, ws, pois):
    if (ws is None):
        return pt
    else:
        return xa_be_leaf_prov_kill_ws((
            xa_be_leaf_prov_set(pt, head(ws), (sym("bad-al") if al_truthy(pois) else None))
            if (numberp(head(ws)) and (head(ws) >= 0))
            else pt
        ), tail(ws), pois)

def xa_be_leaf_prov_kill(pt, ins, isa):
    ws = (xa_be_leaf_x64_gw(ins) if al_equal(isa, "x86-64") else xa_be_a64_leaf_gw(ins))
    if (ws is None):
        return pt
    else:
        return xa_be_leaf_prov_kill_ws(pt, ws, xa_be_leaf_prov_reads_tr_p(ins, pt, isa, map_keys(pt)))

# Monotone lattice meet over the UNION of keys: any mismatch involving a tracked tag produces `'bad-al`.
def xa_be_leaf_prov_meet_val(va, vb):
    if al_equal(va, vb):
        return va
    elif (pairp(va) and
        al_eq(head(va), sym("al")) and
        pairp(vb) and
        al_eq(head(vb), sym("al")) and
        al_equal(nth(1, va), nth(1, vb))):
        return [sym("al"), nth(1, va), (nth(2, va) if (nth(2, va) < nth(2, vb)) else nth(2, vb))]
    elif (al_truthy(xa_be_leaf_prov_tracked_p(va)) or al_truthy(xa_be_leaf_prov_tracked_p(vb))):
        return sym("bad-al")
    else:
        return None

def xa_be_leaf_prov_meet_ks(a, b, ks, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        v = xa_be_leaf_prov_meet_val((a.get(k) if (k in a) else None), (b.get(k) if (k in b) else None))
        return xa_be_leaf_prov_meet_ks(a, b, tail(ks), (acc if (v is None) else map_put(acc, k, v)))

def xa_be_leaf_prov_meet(a, b):
    return xa_be_leaf_prov_meet_ks(a, b, map_keys(b), xa_be_leaf_prov_meet_ks(a, b, map_keys(a), {}))

def xa_be_leaf_prov_eq_p(a, b):
    return (xa_be_leaf_prov_eq_ks(a, b, map_keys(a)) if al_num_eq(al_len(a), al_len(b)) else None)

def xa_be_leaf_prov_eq_ks(a, b, ks):
    if (ks is None):
        return True
    elif ((head(ks) in b) and al_equal(a.get(head(ks)), b.get(head(ks)))):
        return xa_be_leaf_prov_eq_ks(a, b, tail(ks))
    else:
        return None

# Exact x86-64 byte width and SIB scale matching `src/xa_ir_asm.aln` (`197` is 4-byte `movss` load).
def xa_be_leaf_x64_mem_sz(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 41):
        return 1
    elif al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 246):
        return 2
    elif al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 247) or al_equal(__xar_case_k, 248) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 261):
        return 4
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 196):
        return 8
    else:
        return 0

def xa_be_leaf_x64_sib_sc(ins, op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 120):
        return 4
    elif al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 45):
        return 8
    elif al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197):
        return al_wrap((1 << (nth(5, ins) & 63)))
    else:
        return 1

# Single-instruction provenance transfer for x86-64 MIR.
def xa_be_leaf_prov_step_x64(ins, pt, ffi_p, al_sz, hi):
    op = (head(ins) if pairp(ins) else None)
    if (not numberp(op)):
        return pt
    elif al_num_eq(op, 21):
        if al_truthy(xa_be_leaf_prov_tracked_p(pt.get(0))):
            return sym("fail")
        else:
            return pt
    elif ((al_num_eq(op, 2) or al_num_eq(op, 95)) and
        al_equal(nth(2, ins), 5) and
        numberp(nth(3, ins)) and
        (nth(3, ins) < 0)):
        sv = pt.get(nth(3, ins))
        if al_num_eq(op, 2):
            return xa_be_leaf_prov_set(pt, nth(1, ins), sv)
        elif al_truthy(xa_be_leaf_prov_tracked_p(sv)):
            return sym("fail")
        else:
            return pt
    elif ((al_num_eq(op, 3) or al_num_eq(op, 96) or al_num_eq(op, 142)) and
        al_equal(nth(1, ins), 5) and
        numberp(nth(2, ins)) and
        (nth(2, ins) < 0)):
        return xa_be_leaf_prov_set(pt, nth(2, ins), (pt.get(nth(3, ins)) if al_num_eq(op, 3) else None))
    elif ((al_num_eq(op, 2) or al_num_eq(op, 38) or al_num_eq(op, 95) or al_num_eq(op, 135)) and
        al_equal(nth(2, ins), 5) and
        numberp(nth(3, ins)) and
        (nth(3, ins) >= 16)):
        if al_num_eq(op, 95):
            return pt
        else:
            return xa_be_leaf_prov_set(pt, nth(1, ins), None)
    elif al_num_eq(op, 4):
        return xa_be_leaf_prov_set(pt, nth(1, ins), (cons(sym("k"), nth(2, ins)) if (numberp(nth(2, ins)) and (not f64p(nth(2, ins)))) else None))
    elif ((al_num_eq(op, 27) or al_num_eq(op, 24) or al_num_eq(op, 163)) and
        al_equal(nth(1, ins), nth(2, ins))):
        return xa_be_leaf_prov_set(pt, nth(1, ins), cons(sym("k"), 0))
    elif (al_num_eq(op, 79) or al_num_eq(op, 92)):
        if al_truthy(xa_be_leaf_prov_tracked_p(pt.get(nth(2, ins)))):
            return sym("fail")
        else:
            return pt
    elif al_num_eq(op, 15):
        return xa_be_leaf_prov_set(pt, nth(1, ins), sym("ro"))
    elif (al_num_eq(op, 14) and al_equal(nth(2, ins), 5)):
        d = nth(3, ins)
        r0 = (al_wrap((hi - d)) if (numberp(d) and (d < 0)) else 0)
        rem = (al_sz if (al_sz < r0) else r0)
        if (rem < 1):
            return sym("fail")
        else:
            return xa_be_leaf_prov_set(pt, nth(1, ins), [sym("al"), d, rem])
    elif al_num_eq(op, 1):
        return xa_be_leaf_prov_set(pt, nth(1, ins), pt.get(nth(2, ins)))
    elif al_num_eq(op, 11):
        return xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_off(pt.get(nth(1, ins)), nth(2, ins)))
    elif al_num_eq(op, 14):
        return xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_off(pt.get(nth(2, ins)), nth(3, ins)))
    elif al_num_eq(op, 23):
        return xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_comb(pt.get(nth(1, ins)), pt.get(nth(2, ins)), 0, 1))
    elif al_num_eq(op, 148):
        return xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_comb(pt.get(nth(2, ins)), pt.get(nth(3, ins)), nth(5, ins), al_wrap((1 << (nth(4, ins) & 63)))))
    else:
        __xar_case_k = op
        if al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 261) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 114):
            if al_truthy(xa_be_leaf_prov_mem_ok_p(pt, pt.get(nth(2, ins)), nth(3, ins), xa_be_leaf_x64_mem_sz(op), None, ffi_p)):
                return xa_be_leaf_prov_kill_ws(pt, xa_be_leaf_x64_gw(ins), None)
            else:
                return sym("fail")
        elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247) or al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197):
            if al_truthy(xa_be_leaf_prov_idx_ok_p(pt, pt.get(nth(2, ins)), pt.get(nth(3, ins)), xa_be_x64_leaf_idx_disp(ins), xa_be_leaf_x64_sib_sc(ins, op), xa_be_leaf_x64_mem_sz(op), None, ffi_p)):
                return xa_be_leaf_prov_kill_ws(pt, xa_be_leaf_x64_gw(ins), None)
            else:
                return sym("fail")
        elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 115):
            tb = pt.get(nth(1, ins))
            sz = xa_be_leaf_x64_mem_sz(op)
            vtr = (
                xa_be_leaf_prov_tracked_p(pt.get(nth(3, ins)))
                if (al_num_eq(op, 3) or al_num_eq(op, 39) or al_num_eq(op, 136) or al_num_eq(op, 144))
                else None
            )
            if ((not al_truthy(vtr)) and
                al_truthy(xa_be_leaf_prov_mem_ok_p(pt, tb, nth(2, ins), sz, True, ffi_p))):
                if (pairp(tb) and al_eq(head(tb), sym("al"))):
                    lo = (nth(1, tb) + nth(2, ins))
                    return xa_be_leaf_prov_clr_spills(pt, lo, (lo + sz), map_keys(pt))
                else:
                    return pt
            else:
                return sym("fail")
        elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 248):
            tb = pt.get(nth(1, ins))
            ti = pt.get(nth(2, ins))
            sc = xa_be_leaf_x64_sib_sc(ins, op)
            sz = xa_be_leaf_x64_mem_sz(op)
            if ((not al_truthy(xa_be_leaf_prov_tracked_p(pt.get(nth(3, ins))))) and
                al_truthy(xa_be_leaf_prov_idx_ok_p(pt, tb, ti, xa_be_x64_leaf_idx_disp(ins), sc, sz, True, ffi_p))):
                al = (tb if (pairp(tb) and al_eq(head(tb), sym("al"))) else (ti if (pairp(ti) and al_eq(head(ti), sym("al"))) else None))
                ot = (ti if al_eq(al, tb) else tb)
                if al_truthy(al):
                    if (pairp(ot) and al_eq(head(ot), sym("k"))):
                        lo = (nth(1, al) + (xa_be_x64_leaf_idx_disp(ins) + (tail(ot) * (sc if al_eq(al, tb) else 1))))
                        return xa_be_leaf_prov_clr_spills(pt, lo, (lo + sz), map_keys(pt))
                    else:
                        return xa_be_leaf_prov_clr_spills(pt, -1048576, 0, map_keys(pt))
                else:
                    return pt
            else:
                return sym("fail")
        else:
            return xa_be_leaf_prov_kill(pt, ins, "x86-64")

# Single-instruction provenance transfer for AArch64 MIR.
def xa_be_leaf_prov_step_a64(ins, pt, ffi_p, al_sz, hi, ra_s):
    op = (head(ins) if pairp(ins) else None)
    if al_eq(op, sym("ret")):
        if al_truthy(xa_be_leaf_prov_tracked_p(pt.get(0))):
            return sym("fail")
        else:
            return pt
    elif ((al_eq(op, sym("ldur-x")) or al_eq(op, sym("ldur-d"))) and
        al_equal(nth(2, ins), 29) and
        (nth(3, ins) < 0)):
        sv = pt.get(nth(3, ins))
        if al_eq(op, sym("ldur-x")):
            return xa_be_leaf_prov_set(pt, nth(1, ins), sv)
        elif al_truthy(xa_be_leaf_prov_tracked_p(sv)):
            return sym("fail")
        else:
            return pt
    elif ((al_eq(op, sym("stur-x")) or al_eq(op, sym("stur-d"))) and
        al_equal(nth(2, ins), 29) and
        (nth(3, ins) < 0)):
        return xa_be_leaf_prov_set(pt, nth(3, ins), (pt.get(nth(1, ins)) if al_eq(op, sym("stur-x")) else None))
    elif ((al_eq(op, sym("ldr-x")) or al_eq(op, sym("ldr-d"))) and al_equal(nth(2, ins), 31)):
        off = (al_wrap((nth(3, ins) - ra_s)) if ((ra_s > 256) and numberp(nth(3, ins))) else 0)
        if (off >= 0):
            return sym("fail")
        else:
            sv = pt.get(off)
            if al_eq(op, sym("ldr-x")):
                return xa_be_leaf_prov_set(pt, nth(1, ins), sv)
            elif al_truthy(xa_be_leaf_prov_tracked_p(sv)):
                return sym("fail")
            else:
                return pt
    elif ((al_eq(op, sym("str-x")) or al_eq(op, sym("str-d"))) and al_equal(nth(2, ins), 31)):
        off = (al_wrap((nth(3, ins) - ra_s)) if ((ra_s > 256) and numberp(nth(3, ins))) else 0)
        if (off >= 0):
            return sym("fail")
        else:
            return xa_be_leaf_prov_set(pt, off, (pt.get(nth(1, ins)) if al_eq(op, sym("str-x")) else None))
    elif ((al_eq(op, sym("ldr-x")) or
            al_eq(op, sym("ldr-w")) or
            al_eq(op, sym("ldrsw-x")) or
            al_eq(op, sym("ldr-b")) or
            al_eq(op, sym("ldr-d"))) and
        al_equal(nth(2, ins), 29) and
        (nth(3, ins) >= 16)):
        return xa_be_leaf_prov_kill_ws(pt, xa_be_a64_leaf_gw(ins), None)
    elif al_eq(op, sym("movz")):
        return xa_be_leaf_prov_set(pt, nth(1, ins), (cons(sym("k"), nth(2, ins)) if (numberp(nth(2, ins)) and al_equal(nth(3, ins), 0)) else None))
    elif (al_eq(op, sym("fmov-dx")) or al_eq(op, sym("scvtf-dx"))):
        if al_truthy(xa_be_leaf_prov_tracked_p(pt.get(nth(2, ins)))):
            return sym("fail")
        else:
            return pt
    elif al_eq(op, sym("adr-lbl-add")):
        return xa_be_leaf_prov_set(pt, nth(1, ins), sym("ro"))
    elif (al_eq(op, sym("sub-i")) and al_equal(nth(2, ins), 29)):
        d = (al_wrap((0 - nth(3, ins))) if (numberp(nth(3, ins)) and (nth(3, ins) > 0)) else 0)
        r0 = (al_wrap((hi - d)) if (d < 0) else 0)
        rem = (al_sz if (al_sz < r0) else r0)
        if (rem < 1):
            return sym("fail")
        else:
            return xa_be_leaf_prov_set(pt, nth(1, ins), [sym("al"), d, rem])
    elif al_eq(op, sym("mov-rr")):
        return xa_be_leaf_prov_set(pt, nth(1, ins), pt.get(nth(2, ins)))
    elif al_eq(op, sym("add-i")):
        return xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_off(pt.get(nth(2, ins)), nth(3, ins)))
    elif al_eq(op, sym("add-r")):
        return xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_comb(pt.get(nth(2, ins)), pt.get(nth(3, ins)), 0, 1))
    elif al_eq(op, sym("add-r-lsl")):
        return xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_comb(pt.get(nth(2, ins)), pt.get(nth(3, ins)), 0, al_wrap((1 << (nth(4, ins) & 63)))))
    else:
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldur-s")):
            if al_truthy(xa_be_leaf_prov_mem_ok_p(pt, pt.get(nth(2, ins)), nth(3, ins), xa_be_a64_leaf_ldst_size(op), None, ffi_p)):
                return xa_be_leaf_prov_kill_ws(pt, xa_be_a64_leaf_gw(ins), None)
            else:
                return sym("fail")
        elif al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldrsb-rx")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")):
            sz = xa_be_a64_leaf_ldst_size(op)
            if al_truthy(xa_be_leaf_prov_idx_ok_p(pt, pt.get(nth(2, ins)), pt.get(nth(3, ins)), 0, (sz if al_equal(nth(4, ins), 1) else 1), sz, None, ffi_p)):
                return xa_be_leaf_prov_kill_ws(pt, xa_be_a64_leaf_gw(ins), None)
            else:
                return sym("fail")
        elif al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("stur-s")):
            tb = pt.get(nth(2, ins))
            sz = xa_be_a64_leaf_ldst_size(op)
            vtr = (
                xa_be_leaf_prov_tracked_p(pt.get(nth(1, ins)))
                if (not (al_eq(op, sym("str-d")) or
                    al_eq(op, sym("str-s")) or
                    al_eq(op, sym("stur-d")) or
                    al_eq(op, sym("stur-s"))))
                else None
            )
            if ((not al_truthy(vtr)) and
                al_truthy(xa_be_leaf_prov_mem_ok_p(pt, tb, nth(3, ins), sz, True, ffi_p))):
                if (pairp(tb) and al_eq(head(tb), sym("al"))):
                    lo = (nth(1, tb) + nth(3, ins))
                    return xa_be_leaf_prov_clr_spills(pt, lo, (lo + sz), map_keys(pt))
                else:
                    return pt
            else:
                return sym("fail")
        elif al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rs")):
            tb = pt.get(nth(2, ins))
            ti = pt.get(nth(3, ins))
            sz = xa_be_a64_leaf_ldst_size(op)
            sc = (xa_be_a64_leaf_ldst_size(op) if al_equal(nth(4, ins), 1) else 1)
            vtr = (
                xa_be_leaf_prov_tracked_p(pt.get(nth(1, ins)))
                if (not (al_eq(op, sym("str-rd")) or al_eq(op, sym("str-rs"))))
                else None
            )
            if ((not al_truthy(vtr)) and
                al_truthy(xa_be_leaf_prov_idx_ok_p(pt, tb, ti, 0, sc, sz, True, ffi_p))):
                al = (tb if (pairp(tb) and al_eq(head(tb), sym("al"))) else (ti if (pairp(ti) and al_eq(head(ti), sym("al"))) else None))
                ot = (ti if al_eq(al, tb) else tb)
                if al_truthy(al):
                    if (pairp(ot) and al_eq(head(ot), sym("k"))):
                        lo = (nth(1, al) + (tail(ot) * (sc if al_eq(al, tb) else 1)))
                        return xa_be_leaf_prov_clr_spills(pt, lo, (lo + sz), map_keys(pt))
                    else:
                        return xa_be_leaf_prov_clr_spills(pt, -1048576, 0, map_keys(pt))
                else:
                    return pt
            else:
                return sym("fail")
        elif al_equal(__xar_case_k, sym("ldp-off")) or al_equal(__xar_case_k, sym("stp-off")):
            tb = pt.get(nth(3, ins))
            sp = al_eq(op, sym("stp-off"))
            bo = al_wrap((8 * nth(4, ins)))
            if (((not al_truthy(sp)) or
                    ((not al_truthy(xa_be_leaf_prov_tracked_p(pt.get(nth(1, ins))))) and
                        (not al_truthy(xa_be_leaf_prov_tracked_p(pt.get(nth(2, ins))))))) and
                al_truthy(xa_be_leaf_prov_mem_ok_p(pt, tb, bo, 16, sp, ffi_p))):
                if al_truthy(sp):
                    if (pairp(tb) and al_eq(head(tb), sym("al"))):
                        lo = (nth(1, tb) + bo)
                        return xa_be_leaf_prov_clr_spills(pt, lo, (lo + 16), map_keys(pt))
                    else:
                        return pt
                else:
                    return xa_be_leaf_prov_kill_ws(pt, xa_be_a64_leaf_gw(ins), None)
            else:
                return sym("fail")
        else:
            return xa_be_leaf_prov_kill(pt, ins, "aarch64")

# Worklist CFG fixpoint walk returning converged provenance map `pc -> pt`, or `'fail` on any provenance violation.
def xa_be_leaf_prov_walk(code, lbls, wl, seen, isa, ffi_p, al_sz, hi, ra_s, bail):
    if (wl is None):
        return seen
    else:
        pc = head(head(wl))
        inc = tail(head(wl))
        rest = tail(wl)
        old = seen.get(pc)
        pt = (inc if (old is None) else xa_be_leaf_prov_meet(old, inc))
        if ((pc is None) or (pc >= al_len(code))):
            return sym("fail")
        elif ((not (old is None)) and al_truthy(xa_be_leaf_prov_eq_p(pt, old))):
            return xa_be_leaf_prov_walk(code, lbls, rest, seen, isa, ffi_p, al_sz, hi, ra_s, bail)
        else:
            ins = al_vec_ref(code, pc)
            nx = (
                xa_be_leaf_prov_step_x64(ins, pt, ffi_p, al_sz, hi)
                if al_equal(isa, "x86-64")
                else xa_be_leaf_prov_step_a64(ins, pt, ffi_p, al_sz, hi, ra_s)
            )
            l = xa_be_leaf_mir_br_lbl(ins, isa)
            bp = (al_bool((not (l is None))) and al_bool((not al_truthy(xa_be_leaf_bail_any_p(l, bail)))))
            term = xa_be_leaf_mir_term_p(ins, isa)
            tgt = (lbls.get(l) if al_truthy(bp) else None)
            seen1 = map_put(seen, pc, pt)
            if (al_eq(nx, sym("fail")) or (al_truthy(bp) and (tgt is None))):
                return sym("fail")
            else:
                w1 = (rest if al_truthy(term) else cons(cons(al_wrap((pc + 1)), nx), rest))
                w2 = (cons(cons(tgt, nx), w1) if al_truthy(bp) else w1)
                return xa_be_leaf_prov_walk(code, lbls, w2, seen1, isa, ffi_p, al_sz, hi, ra_s, bail)

# Return converged MIR provenance map `pc -> pt` for `'ro`/`'al` modes (nil for `nil`/`t`, `'fail` on violation).
def xa_be_leaf_prov_map(code, isa, mem_mode, hi, ra_s, bail):
    if al_eq(mem_mode, sym("bad-al")):
        return sym("fail")
    elif ((mem_mode is None) or al_eq(mem_mode, True)):
        return None
    else:
        lbls = xa_be_leaf_mir_labels(code, 0, (0 if al_equal(isa, "x86-64") else sym("lbl")), {})
        return xa_be_leaf_prov_walk(code, lbls, [cons(0, {})], {}, isa, xa_be_leaf_mm_ffi_p(mem_mode), xa_be_leaf_mm_al_sz(mem_mode), hi, ra_s, bail)

# Entry point for MIR memory-provenance verification (skipped in O(1) when `mem-mode` is `nil` or pure-FFI `t`).
def xa_be_leaf_mir_mem_prov_ok_p(body, isa, mem_mode, hi, ra_s, bail):
    return al_bool((not al_eq(xa_be_leaf_prov_map(xa_air_list_to_vec(body), isa, mem_mode, hi, ra_s, bail), sym("fail"))))

# Clone and verify a compiled x86-64 unified leaf body with optional RA spill unframing and Wave 4A-3 `stk-desc`
# (or `#(stk-ro homes ro-lbls)`). Returns `#(body tier cs spill h)` or nil.
def xa_be_x64_leaf_clone_u_ex(u_ir, flbl, c_sym, fixr, win64_p, cs_p, mem_p, spill_p, stk_desc0):
    srp = (vecp(stk_desc0) and (al_bool((al_len(stk_desc0) >= 3)) and al_eq(stk_desc0[0], sym("stk-ro"))))
    stk_desc = (stk_desc0[1] if al_truthy(srp) else stk_desc0)
    ro_lbls = (stk_desc0[2] if al_truthy(srp) else None)
    ro_err_p = ((stk_desc0[3] if (al_len(stk_desc0) >= 4) else None) if al_truthy(srp) else None)
    ir = xa_norm_insts(u_ir)
    b0 = xa_be_leaf_bail_lbl(c_sym)
    bail = xa_be_leaf_bail_pair(c_sym, ro_err_p)
    stk_p = pairp(stk_desc)
    ro_p = (mapp(ro_lbls) and al_bool((al_len(ro_lbls) > 0)))
    uf = (
        xa_be_x64_leaf_ra_unframe(xa_be_x64_leaf_strip_gs224(xa_be_x64_leaf_strip_dbg(tail(ir), None), None))
        if (pairp(ir) and al_equal(head(ir), [0, flbl]))
        else sym("fail")
    )
    body0 = (
        sym("fail")
        if (al_eq(uf, sym("fail")) or
            ((not al_truthy(spill_p)) and (not al_truthy(stk_p)) and (uf[2] > 0)))
        else uf[0]
    )
    mo = (mem_p if al_eq(uf, sym("fail")) else ([mem_p, al_wrap((0 - al_wrap((uf[1] + uf[2])))), al_wrap((0 - uf[1])), stk_desc, ro_lbls] if ((uf[2] > 0) or al_truthy(stk_p) or al_truthy(ro_p)) else mem_p))
    lm0 = (
        sym("fail")
        if al_eq(body0, sym("fail"))
        else xa_be_x64_leaf_label_map(body0, flbl, (".Llf_" + (c_sym + "_")), {}, {})
    )
    lm = (sym("fail") if (al_eq(lm0, sym("fail")) or (b0 in lm0) or (al_truthy(ro_err_p) and (tail(bail) in lm0))) else (map_put(map_put(lm0, head(bail), head(bail)), tail(bail), tail(bail)) if pairp(bail) else map_put(lm0, bail, bail)))
    tails = (
        None
        if al_eq(lm, sym("fail"))
        else (
            lambda t0, v:
                (map_put(map_put(t0, head(bail), v), tail(bail), v) if pairp(bail) else map_put(t0, bail, v))
        )(xa_be_x64_leaf_label_tails(body0, {}), [[21]])
    )
    sh = (
        sym("fail")
        if (al_eq(lm, sym("fail")) or al_truthy(xa_be_x64_leaf_refs_p(body0, flbl)))
        else xa_be_x64_leaf_strip_head(body0, fixr, None, None, tails)
    )
    body = (sym("fail") if al_eq(sh, sym("fail")) else tail(sh))
    blks = (None if al_eq(body, sym("fail")) else xa_be_x64_leaf_split(body, flbl, None, None))
    seen = (
        sym("fail")
        if al_eq(body, sym("fail"))
        else xa_be_x64_leaf_u_reach([flbl], xa_be_x64_leaf_blk_map(blks, {}), xa_be_x64_leaf_next_map(blks, {}), lm, bail, {})
    )
    rmask = xa_be_x64_leaf_rmask(win64_p, cs_p)
    r = (
        sym("fail")
        if al_eq(seen, sym("fail"))
        else xa_be_x64_leaf_u_emit_blks(blks, seen, map_put(lm, flbl, (".Lleaf_" + c_sym)), rmask, win64_p, mo, None, 0)
    )
    fwd = (None if al_eq(r, sym("fail")) else reverse(head(r)))
    mneg = (
        xa_be_x64_leaf_min_neg_rbp(fwd, 0)
        if (al_truthy(stk_p) and (not al_eq(r, sym("fail"))))
        else 0
    )
    spill1 = ((0 if al_eq(uf, sym("fail")) else uf[2]) if (not al_truthy(stk_p)) else (al_wrap((al_wrap((0 - uf[1])) - mneg)) if (mneg < 0) else 0))
    h1 = ((0 if al_eq(uf, sym("fail")) else uf[1]) if (not al_truthy(stk_p)) else (uf[1] if (mneg < 0) else 0))
    if ((not al_eq(r, sym("fail"))) and
        (al_truthy(spill_p) or al_num_eq(spill1, 0)) and
        al_truthy(xa_be_x64_leaf_ends_p(head(r))) and
        al_truthy(xa_be_leaf_mir_mem_prov_ok_p(fwd, "x86-64", mem_p, al_wrap((0 - uf[1])), 0, bail)) and
        ((not al_truthy(head(sh))) or
            al_truthy(xa_be_x64_leaf_r11_dead_p(
                fwd,
                11,
                (
                    lambda t0, v:
                        (map_put(map_put(t0, head(bail), v), tail(bail), v) if pairp(bail) else map_put(t0, bail, v))
                )(xa_be_x64_leaf_label_tails(fwd, {}), [[21]]),
                {}
            )))):
        return [
            fwd,
            (2 if (xa_be_leaf_bail_refs(fwd, bail, 0) > 0) else 1),
            xa_be_leaf_used_cs(([3, 6, 7, 12, 13, 14, 15] if al_truthy(win64_p) else [3, 12, 13, 14, 15]), tail(r), None),
            spill1,
            h1
        ]
    else:
        return None

# True when every parameter has an admitted leaf C type (`i64`/`int`/`u64`/`c-ptr`/`i32`/`u32`/`bool`/`f64`).
def xa_be_leaf_c_params_ok_p(params):
    if (params is None):
        return True
    elif al_truthy((
        lambda fty:
            (
                True
                if al_equal(fty, "f64")
                else (True if al_equal(fty, "bool") else xa_be_x64_leaf_int_fty_p(fty))
            )
    )(xa_be_x64_param_fty(head(params)))):
        return xa_be_leaf_c_params_ok_p(tail(params))
    else:
        return None

# Unified x86-64 signature gate (Sections 3.1, 3.8): admits register-only signatures AND framed C-stack
# signatures up to 16 total parameters via `xa-ffi-classify-args`.
def xa_be_x64_leaf_u_sig_p(params, ret_ty, win64_p):
    return (
        (
            al_or(
                xa_be_x64_leaf_sig_ok_td_p(params, "i64", win64_p, 0, 0),
                lambda: al_bool((xa_list_len(params) <= 16))
            )
            if al_truthy(xa_be_leaf_c_params_ok_p(params))
            else None
        )
        if (al_equal(ret_ty, "i64") or
            al_equal(ret_ty, "int") or
            al_equal(ret_ty, "u64") or
            al_equal(ret_ty, "i32") or
            al_equal(ret_ty, "u32") or
            al_equal(ret_ty, "bool") or
            al_equal(ret_ty, "void") or
            al_equal(ret_ty, "f64"))
        else None
    )

# Wave 4A-3 `"leaf-c-abi"` entry parameter split on x86-64 driven by `xa-ffi-classify-args`:
# returns `(list reg-pairs stk-loads)` where each `stk-loads` item is `(list slot sz tag loc)`.
def xa_be_x64_leaf_cabi_split(params, cls_list, tags, loc_map, vmap, live_m, win64_p, reg_pairs, stk_loads):
    if ((params is None) or (cls_list is None) or (tags is None)):
        return [reverse(reg_pairs), reverse(stk_loads)]
    else:
        p = head(params)
        e = head(cls_list)
        tg = head(tags)
        cls = nth(1, e)
        slot = nth(2, e)
        sz = nth(3, e)
        vid0 = xa_air_ra_vmap_get(vmap, xa_air_v_param_name(p))
        vid = (-1 if (vid0 is None) else vid0)
        live_p = (xa_be_x64_live_vid_p(live_m, vid) if (vid >= 0) else None)
        loc = (loc_map.get(vid) if al_truthy(live_p) else None)
        if al_equal(cls, "gpr"):
            src = nth(
                slot,
                (["rcx", "rdx", "r8", "r9"] if al_truthy(win64_p) else ["rdi", "rsi", "rdx", "rcx", "r8", "r9"])
            )
            return xa_be_x64_leaf_cabi_split(tail(params), tail(cls_list), tail(tags), loc_map, vmap, live_m, win64_p, (reg_pairs if (loc is None) else cons(cons(loc, src), reg_pairs)), stk_loads)
        elif al_equal(cls, "fpr"):
            src = nth(slot, ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"])
            return xa_be_x64_leaf_cabi_split(tail(params), tail(cls_list), tail(tags), loc_map, vmap, live_m, win64_p, (reg_pairs if (loc is None) else cons(cons(loc, src), reg_pairs)), stk_loads)
        elif al_equal(cls, "stack"):
            return xa_be_x64_leaf_cabi_split(tail(params), tail(cls_list), tail(tags), loc_map, vmap, live_m, win64_p, reg_pairs, (stk_loads if (loc is None) else cons([slot, sz, tg, loc], stk_loads)))
        else:
            raise RuntimeError(("x64 leaf-c-abi: unexpected arg class: " + str(cls)))

# Emit read-only per-tag caller-stack loads `[rbp + 16 + slot]` for Wave 4A-3 `"leaf-c-abi"` (Sections 3.4, 3.5, 3.8).
def xa_be_x64_leaf_cabi_load_stk(stk_loads, fr, st):
    if (stk_loads is None):
        return st
    else:
        it = head(stk_loads)
        slot = nth(0, it)
        tg = nth(2, it)
        xloc = xa_be_x64_resolve_loc(nth(3, it), fr)
        disp = al_wrap((16 + slot))
        gpr_p = al_eq(head(xloc), sym("gpr"))
        xmm_p = al_eq(head(xloc), sym("xmm"))
        r = (tail(xloc) if al_truthy(gpr_p) else 11)
        st1 = ((
            xa_be_x64_emit([95, tail(xloc), 5, disp], st)
            if al_truthy(xmm_p)
            else (
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([2, 11, 5, disp], __th_1))
            )(st)
        ) if al_equal(tg, "raw-f64") else ((
            lambda s0:
                (s0 if al_truthy(gpr_p) else xa_be_x64_store_gpr(xloc, 11, s0))
        )((
                lambda __th_1:
                    (
                        lambda __th_2:
                            (lambda __th_3: xa_be_x64_emit([34, r, 3], __th_3))(xa_be_x64_emit([145, 32, r, 11], __th_2))
                    )(xa_be_x64_emit([135, 11, 5, disp], __th_1))
            )(st)) if al_equal(tg, "raw-i32") else ((
            lambda s0:
                (s0 if al_truthy(gpr_p) else xa_be_x64_store_gpr(xloc, 11, s0))
        )((
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_emit([34, r, 3], __th_2))(xa_be_x64_emit([135, r, 5, disp], __th_1))
            )(st)) if al_equal(tg, "raw-u32") else ((
            lambda s0:
                (s0 if al_truthy(gpr_p) else xa_be_x64_store_gpr(xloc, 11, s0))
        )((
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (lambda __th_4: xa_be_x64_emit([141, r], __th_4))(xa_be_x64_emit([140, "ne", r], __th_3))
                            )(xa_be_x64_emit([28, r, r], __th_2))
                    )(xa_be_x64_emit([38, r, 5, disp], __th_1))
            )(st)) if al_equal(tg, "raw-bool") else ((
            lambda s0:
                (s0 if al_truthy(gpr_p) else xa_be_x64_store_gpr(xloc, 11, s0))
        )(xa_be_x64_emit([2, r, 5, disp], st)) if (al_equal(tg, "raw-u64-mod") or al_equal(tg, "raw-ptr56")) else (
            lambda s0:
                (s0 if al_truthy(gpr_p) else xa_be_x64_store_gpr(xloc, 11, s0))
        )((
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_emit([34, r, 3], __th_2))(xa_be_x64_emit([2, r, 5, disp], __th_1))
            )(st)))))))
        return xa_be_x64_leaf_cabi_load_stk(tail(stk_loads), fr, st1)

# Emit x86-64 `"leaf-c-abi"` entry parameter copies: register parcopy first, then read-only `[rbp + 16 + slot]` loads.
def xa_be_x64_emit_entry_params_leaf_c_abi(air_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, plan, st):
    params = xa_air_fn_params(air_fn)
    live_m = xa_be_x64_fr_live_m(fr)
    win64_p = xa_tgt_win64_abi_p(plan[3])
    sp = xa_be_x64_leaf_cabi_split(params, plan[1], plan[2], loc_map, vmap, live_m, win64_p, None, None)
    reg_pairs = xa_append_fast(nth(0, sp), xa_be_x64_clo_self_pairs(clo_self_vids, loc_map, live_m, None))
    movs = (None if (reg_pairs is None) else xa_be_x64_resolve_parcopy_fr(reg_pairs, fr))
    if (pairp(movs) and al_eq(head(movs), sym("err"))):
        raise RuntimeError(("x64 leaf-c-abi parcopy error: " + nth(1, movs)))
    else:
        __th_1 = st
        __th_2 = xa_be_x64_emit_parcopy_movs(movs, fr, __th_1)
        return xa_be_x64_leaf_cabi_load_stk(nth(1, sp), fr, __th_2)

# Build the initial caller-stack descriptor `(disp tag sz home)` from exact RA locations for a `"leaf-c-abi"` clone:
# `'dead`, `(gpr . id)`, `(fpr . id)`, or `(mem . ra-off)` (never erased to `'reg`).
def xa_be_x64_leaf_param_homes(air_fn, plan, loc_map, vmap, fr):
    return xa_be_x64_leaf_param_homes_loop(xa_air_fn_params(air_fn), plan[1], plan[2], loc_map, vmap, xa_be_x64_fr_live_m(fr), fr, None)

def xa_be_x64_leaf_param_homes_loop(params, cls_list, tags, loc_map, vmap, live_m, fr, acc):
    if ((params is None) or (cls_list is None) or (tags is None)):
        return reverse(acc)
    else:
        e = head(cls_list)
        tg = head(tags)
        if (not al_equal(nth(1, e), "stack")):
            return xa_be_x64_leaf_param_homes_loop(tail(params), tail(cls_list), tail(tags), loc_map, vmap, live_m, fr, acc)
        else:
            vid0 = xa_air_ra_vmap_get(vmap, xa_air_v_param_name(head(params)))
            vid = (-1 if (vid0 is None) else vid0)
            loc = (loc_map.get(vid) if ((vid >= 0) and al_truthy(xa_be_x64_live_vid_p(live_m, vid))) else None)
            xloc = (None if (loc is None) else xa_be_x64_resolve_loc(loc, fr))
            home = (sym("dead") if (xloc is None) else (cons(sym("mem"), tail(xloc)) if al_eq(head(xloc), sym("mem")) else (cons(sym("gpr"), tail(xloc)) if al_eq(head(xloc), sym("gpr")) else (cons(sym("fpr"), tail(xloc)) if al_eq(head(xloc), sym("xmm")) else sym("bad")))))
            return xa_be_x64_leaf_param_homes_loop(tail(params), tail(cls_list), tail(tags), loc_map, vmap, live_m, fr, cons([al_wrap((16 + nth(2, e))), tg, nth(3, e), home], acc))

# Raw-argument register list `(kind . reg)` for Tier-2 `arg_save`, driven by `cls-list` (never saves `"stack"` slots).
def xa_be_x64_leaf_arg_regs_cls(cls_list, win64_p, acc):
    if (cls_list is None):
        return reverse(acc)
    else:
        e = head(cls_list)
        cls = nth(1, e)
        slot = nth(2, e)
        return xa_be_x64_leaf_arg_regs_cls(tail(cls_list), win64_p, (cons(cons(sym("g"), nth(slot, ([1, 2, 8, 9] if al_truthy(win64_p) else [7, 6, 2, 1, 8, 9]))), acc) if al_equal(cls, "gpr") else (cons(cons(sym("f"), slot), acc) if al_equal(cls, "fpr") else acc)))

# Register-passed tagged fixnum GPRs from `cls-list` and `tags` (excludes `"fpr"` and `"stack"` entries).
def xa_be_x64_leaf_fix_regs_cls(cls_list, tags, win64_p, acc):
    if ((cls_list is None) or (tags is None)):
        return acc
    else:
        e = head(cls_list)
        tg = head(tags)
        regs = ([1, 2, 8, 9] if al_truthy(win64_p) else [7, 6, 2, 1, 8, 9])
        return xa_be_x64_leaf_fix_regs_cls(tail(cls_list), tail(tags), win64_p, (
            cons(nth(nth(2, e), regs), acc)
            if (al_equal(nth(1, e), "gpr") and
                (al_equal(tg, "tagged-61-signed") or
                    al_equal(tg, "tagged-60-unsigned") or
                    al_equal(tg, "tagged-56-ptr") or
                    al_equal(tg, "raw-i32") or
                    al_equal(tg, "raw-u32")))
            else acc
        ))

# Count `tagged-61-signed` parameters in `tags` (for 2^60 bias amortization).
def xa_be_leaf_cnt_tag61(tags, n):
    if (tags is None):
        return n
    elif al_equal(head(tags), "tagged-61-signed"):
        return xa_be_leaf_cnt_tag61(tail(tags), al_wrap((n + 1)))
    else:
        return xa_be_leaf_cnt_tag61(tail(tags), n)

# Classifier-driven x86-64 `c-sym` entry checks (register GPRs and read-only `[rsp + 8 + slot]` stack args) onto
# reversed `acc`, branching `jne l-slow` immediately on failure while preserving `r11`, `rsp`, and all arg regs.
def xa_be_x64_leaf_chk_cls(cls_list, tags, win64_p, l_slow, acc):
    use_bias = al_bool((xa_be_leaf_cnt_tag61(tags, 0) >= 2))
    a0 = (cons([4, 10, 1152921504606846976], acc) if al_truthy(use_bias) else acc)
    return xa_be_x64_leaf_chk_cls_loop(cls_list, tags, win64_p, l_slow, use_bias, a0)

def xa_be_x64_leaf_chk_cls_loop(cls_list, tags, win64_p, l_slow, use_bias, acc):
    if ((cls_list is None) or (tags is None)):
        return acc
    else:
        e = head(cls_list)
        cls = nth(1, e)
        slot = nth(2, e)
        tg = head(tags)
        regs = ([1, 2, 8, 9] if al_truthy(win64_p) else [7, 6, 2, 1, 8, 9])
        a1 = ((
            lambda reg:
                ((
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (lambda __th_3: cons([5, "ne", l_slow], __th_3))(cons([35, 0, 61], __th_2))
                        )(cons([148, 0, reg, 10, 0, 0], __th_1))
                )(acc) if (al_truthy(use_bias) and al_equal(tg, "tagged-61-signed")) else ((
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (lambda __th_5: cons([5, "ne", l_slow], __th_5))(cons([27, 0, reg], __th_4))
                                        )(cons([36, 0, 3], __th_3))
                                )(cons([34, 0, 3], __th_2))
                        )(cons([1, 0, reg], __th_1))
                )(acc) if al_equal(tg, "tagged-61-signed") else ((
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        cons([5, "ne", l_slow], __th_3)
                                )(cons([35, 0, (60 if al_equal(tg, "tagged-60-unsigned") else 56)], __th_2))
                        )(cons([1, 0, reg], __th_1))
                )(acc) if (al_equal(tg, "tagged-60-unsigned") or
                    al_equal(tg, "tagged-56-ptr") or
                    al_equal(tg, "raw-ptr56")) else acc)))
        )(nth(slot, regs)) if al_equal(cls, "gpr") else ((
            lambda disp:
                ((
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (lambda __th_4: cons([5, "ne", l_slow], __th_4))(cons([35, 0, 61], __th_3))
                                )(cons([148, 0, 0, 10, 0, 0], __th_2))
                        )(cons([2, 0, 4, disp], __th_1))
                )(acc) if (al_truthy(use_bias) and al_equal(tg, "tagged-61-signed")) else ((
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        (lambda __th_6: cons([5, "ne", l_slow], __th_6))(cons([27, 10, 0], __th_5))
                                                )(cons([36, 10, 3], __th_4))
                                        )(cons([34, 10, 3], __th_3))
                                )(cons([1, 10, 0], __th_2))
                        )(cons([2, 0, 4, disp], __th_1))
                )(acc) if al_equal(tg, "tagged-61-signed") else ((
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        cons([5, "ne", l_slow], __th_3)
                                )(cons([35, 0, (60 if al_equal(tg, "tagged-60-unsigned") else 56)], __th_2))
                        )(cons([2, 0, 4, disp], __th_1))
                )(acc) if (al_equal(tg, "tagged-60-unsigned") or
                    al_equal(tg, "tagged-56-ptr") or
                    al_equal(tg, "raw-ptr56")) else acc)))
        )(al_wrap((8 + slot))) if al_equal(cls, "stack") else acc))
        return xa_be_x64_leaf_chk_cls_loop(tail(cls_list), tail(tags), win64_p, l_slow, use_bias, a1)

# Classifier-driven in-place register tagging for x86-64 `"leaf-c-abi"` (tags `"gpr"` regs in place; `"fpr"` and
# `"stack"` entries are untouched).
def xa_be_x64_leaf_tag_cls(cls_list, tags, win64_p, acc):
    if ((cls_list is None) or (tags is None)):
        return acc
    else:
        e = head(cls_list)
        tg = head(tags)
        regs = ([1, 2, 8, 9] if al_truthy(win64_p) else [7, 6, 2, 1, 8, 9])
        a1 = (
            acc
            if (not al_equal(nth(1, e), "gpr"))
            else (
                lambda reg:
                    (cons([34, reg, 3], acc) if (al_equal(tg, "tagged-61-signed") or
                        al_equal(tg, "tagged-60-unsigned") or
                        al_equal(tg, "tagged-56-ptr")) else (acc if (al_equal(tg, "raw-u64-mod") or al_equal(tg, "raw-ptr56")) else ((
                        lambda __th_1:
                            (
                                lambda __th_2:
                                    (
                                        lambda __th_3:
                                            (lambda __th_4: cons([141, reg], __th_4))(cons([140, "ne", reg], __th_3))
                                    )(cons([28, reg, reg], __th_2))
                            )(cons([141, reg], __th_1))
                    )(acc) if al_equal(tg, "raw-bool") else (cons([34, reg, 3], cons([145, 32, reg, reg], acc)) if al_equal(tg, "raw-i32") else (cons([34, reg, 3], cons([56, reg, reg], acc)) if al_equal(tg, "raw-u32") else acc)))))
            )(nth(nth(2, e), regs))
        )
        return xa_be_x64_leaf_tag_cls(tail(cls_list), tail(tags), win64_p, a1)

# Framed-leaf RA target: the volatile set first, then the allowed callee-saved GPRs as allocatable scratch (the leaf
# template saves exactly the ones the body uses), rbp/rsp pinned; Win64 keeps xmm0..5 only.
def xa_be_x64_leaf_ra_tgt_cs(win64_p):
    if al_truthy(win64_p):
        return xa_air_ra_mk_target(
            "x86-64",
            None,
            None,
            ["rax", "rcx", "rdx", "r8", "r9", "r10", "rbx", "rsi", "rdi", "r12", "r13", "r14", "r15"],
            ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5"],
            None,
            ["rbp", "rsp"],
            ["r11"],
            8,
            ["rcx", "rdx", "r8", "r9"],
            ["rax", "rdx", "rcx", "r8"]
        )
    else:
        return xa_air_ra_mk_target(
            "x86-64",
            None,
            None,
            ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10", "rbx", "r12", "r13", "r14", "r15"],
            [
                "xmm0",
                "xmm1",
                "xmm2",
                "xmm3",
                "xmm4",
                "xmm5",
                "xmm6",
                "xmm7",
                "xmm8",
                "xmm9",
                "xmm10",
                "xmm11",
                "xmm12",
                "xmm13",
                "xmm14"
            ],
            None,
            ["rbp", "rsp"],
            ["r11", "xmm15"],
            8,
            ["rdi", "rsi", "rdx", "rcx", "r8", "r9"],
            ["rax", "rdx", "rcx", "r8"]
        )

# Compile lfn under the explicit clone context of c-sym with optional `"leaf-c-abi"` plan and verified `.rodata` map:
# returns `(cons ir homes)` or nil (when `plan` is `(list 'plan-ro plan0 ro-names ro)`, enriches data-map with `.rodata`).
def xa_be_x64_leaf_u_compile_plan(lfn, flbl, c_sym, ra_tgt, td, plan):
    return xa_be_x64_leaf_u_compile_plan_ex(lfn, flbl, c_sym, ra_tgt, td, plan, None)

# Extended entry of `xa-be-x64-leaf-u-compile-plan` supporting `no-stk11-p` to suppress caller-stack `r11` spill
# forwarding when `xa-be-x64-leaf-u-assemble` rejects scratch promotion.
def xa_be_x64_leaf_u_compile_plan_ex(lfn, flbl, c_sym, ra_tgt, td, plan, no_stk11_p):
    rp = (pairp(plan) and al_eq(head(plan), sym("plan-ro")))
    p0 = (nth(1, plan) if al_truthy(rp) else plan)
    rns = (nth(2, plan) if al_truthy(rp) else None)
    ro = (nth(3, plan) if al_truthy(rp) else None)
    rbl = (nth(4, plan) if (al_truthy(rp) and (xa_list_len(plan) > 4)) else None)
    fm = map_put({}, xa_air_fn_name(lfn), [flbl, ""])
    dm0 = (
        map_put({}, sym("xa-leaf-clone-ctx"), [sym("leaf-ctx"), c_sym, xa_be_leaf_bail_lbl(c_sym), p0, (".Lleaf_bail_ro_" + c_sym), rbl])
        if (mapp(rbl) and (al_len(rbl) > 0))
        else xa_be_leaf_ctx_data_map(c_sym, p0)
    )
    dm1 = xa_be_leaf_ro_add_dm(dm0, rns, ro)
    dm = (map_put(dm1, sym("xa-leaf-no-stk11-fwd"), True) if al_truthy(no_stk11_p) else dm1)
    cr = xa_be_x64_compile_fn_ra_sv_td_nhr(
        xa_be_leaf_nojt_fn(lfn, None),
        fm,
        dm,
        xa_cmod_new(),
        None,
        True,
        ra_tgt,
        {},
        td,
        None,
        None
    )
    if (al_truthy(xa_air_err_p(cr)) or (not (xa_cmod_xcmdata(nth(1, tail(cr))) is None))):
        return None
    else:
        meta = nth(2, tail(cr))
        homes = (nth(5, meta) if (pairp(meta) and (xa_list_len(meta) > 5)) else None)
        if pairp(rns):
            return [sym("ir-ro"), nth(0, tail(cr)), homes, xa_be_leaf_ro_sym_set(rns, {})]
        else:
            return cons(nth(0, tail(cr)), homes)

# True when some AIR instruction of f has an opcode in ops.
def xa_be_leaf_fn_has_op_p(f, ops):
    return xa_be_leaf_has_op_blks(xa_air_fn_blocks(f), 0, ops)

def xa_be_leaf_has_op_blks(bs, i, ops):
    if (i >= xa_air_v_nblks(bs)):
        return None
    elif al_truthy(xa_be_leaf_has_op_insts(xa_air_blk_insts(xa_air_v_blk_at(bs, i)), 0, ops)):
        return True
    else:
        return xa_be_leaf_has_op_blks(bs, al_wrap((i + 1)), ops)

def xa_be_leaf_has_op_insts(xs, i, ops):
    if (i >= xa_air_v_ninsts(xs)):
        return None
    elif al_truthy(xa_be_x64_leaf_in_p(str(xa_air_inst_op(xa_air_v_inst_at(xs, i))), ops)):
        return True
    else:
        return xa_be_leaf_has_op_insts(xs, al_wrap((i + 1)), ops)

# Foreign-memory admission for the MIR allowlist (Section 3.3): true only when the clone performs foreign memory
# ops through `l.i64.to.ptr` under the `ffi` capability and carries an address-capable C parameter tag.
# `xa-be-leaf-mem-mode` combines this with read-only LUTs (`'ro`) and bounded `l.alloca` stack scratch (`'alloca` /
# `'ffi . al-sz`) without granting foreign-memory or store permission to non-FFI clones.
def xa_be_leaf_mem_ok_p(lfn, tags):
    return (
        (
            xa_be_leaf_addr_tag_p(tags)
            if al_truthy(xa_air_cap_allowed_p(xa_air_cap_bit("ffi"), xa_air_fn_caps(lfn)))
            else None
        )
        if al_truthy(xa_be_leaf_fn_has_op_p(lfn, ["l.i64.to.ptr"]))
        else None
    )

def xa_be_leaf_fn_alloca_bytes(lfn):
    return xa_be_leaf_al_blks(xa_air_fn_blocks(lfn), 0, 0, 0)

def xa_be_leaf_al_blks(bs, i, k, tot):
    if (tot > 2048):
        return -1
    elif (i >= xa_air_v_nblks(bs)):
        return tot
    else:
        is_ = xa_air_blk_insts(xa_air_v_blk_at(bs, i))
        if (k >= xa_air_v_ninsts(is_)):
            return xa_be_leaf_al_blks(bs, al_wrap((i + 1)), 0, tot)
        else:
            ins = xa_air_v_inst_at(is_, k)
            al_p = al_equal(str(xa_air_inst_op(ins)), "l.alloca")
            a0 = (xa_be_leaf_rw_arg(ins, 0) if al_truthy(al_p) else None)
            n = (
                nth(1, a0)
                if (al_truthy(al_p) and
                    pairp(a0) and
                    al_eq(head(a0), sym("imm-i")) and
                    numberp(nth(1, a0)) and
                    (not f64p(nth(1, a0))) and
                    (nth(1, a0) >= 1) and
                    (nth(1, a0) <= 2048))
                else 0
            )
            if (al_truthy(al_p) and al_num_eq(n, 0)):
                return -1
            else:
                return xa_be_leaf_al_blks(bs, i, al_wrap((k + 1)), (al_wrap((tot + xa_be_x64_align_up(n, 8))) if (n > 0) else tot))

def xa_be_leaf_mem_mode(lfn, tags, ro_names):
    fmem = xa_be_leaf_mem_ok_p(lfn, tags)
    al = xa_be_leaf_fn_alloca_bytes(lfn)
    if (al < 0):
        return sym("bad-al")
    elif (al_truthy(fmem) and (al > 0)):
        return cons(sym("ffi"), al)
    elif (al_truthy(fmem) and pairp(ro_names)):
        return sym("ffi-ro")
    elif al_truthy(fmem):
        return True
    elif (al > 0):
        return cons(sym("alloca"), al)
    elif pairp(ro_names):
        return sym("ro")
    else:
        return None

def xa_be_leaf_addr_tag_p(tags):
    if (tags is None):
        return None
    elif al_truthy((
        lambda tg:
            (
                al_equal(tg, "tagged-56-ptr") or
                (
                    al_equal(tg, "raw-ptr56") or
                    (
                        al_equal(tg, "tagged-61-signed") or
                        (al_equal(tg, "tagged-60-unsigned") or al_equal(tg, "raw-u64-mod"))
                    )
                )
            )
    )(head(tags))):
        return True
    else:
        return xa_be_leaf_addr_tag_p(tail(tags))

# Clone the compiled body and run the independent MIR checks: division reaching-definition / reaching-flag proof FIRST
# (matching each division by its identity tag to the validator's per-division witness record in wits, proving zero
# `#DE` on every path), then prefix classification for Tier 2 (verified non-trapping divisions, proven private
# `l.alloca`/`.rodata` ops, and validated `R8e` read-only integer loads stay replayable in PRE).
# Returns `#(body tier cs spill h stk-desc div-ok mem-p ro-err-p)` with every division identity tag stripped, or nil.
def xa_be_x64_leaf_u_clone_checked_ex(ir_h, flbl, c_sym, fixr, win64_p, cs_p, mem_p, spill_p, wits):
    r3p = (pairp(ir_h) and al_eq(head(ir_h), sym("ir-ro")))
    ir = (nth(1, ir_h) if al_truthy(r3p) else (head(ir_h) if pairp(ir_h) else None))
    homes = (nth(2, ir_h) if al_truthy(r3p) else (tail(ir_h) if pairp(ir_h) else None))
    ro_lbls = (nth(3, ir_h) if al_truthy(r3p) else None)
    ro_err_p = al_bool((not (xa_be_leaf_wits_ro_err_blks(wits) is None)))
    sd = (
        [sym("stk-ro"), homes, ro_lbls, ro_err_p]
        if (al_truthy(ro_lbls) or al_truthy(ro_err_p))
        else homes
    )
    bail = xa_be_leaf_bail_pair(c_sym, ro_err_p)
    r = (
        None
        if (ir is None)
        else xa_be_x64_leaf_clone_u_ex(ir, flbl, c_sym, fixr, win64_p, cs_p, mem_p, spill_p, sd)
    )
    div_ok = (xa_be_x64_leaf_div_ok_p(r[0], wits, fixr) if (not (r is None)) else None)
    fhi0 = (al_wrap((0 - r[4])) if (not (r is None)) else 0)
    if (al_truthy(div_ok) and
        (pairp(homes) or
            al_num_eq(r[1], 1) or
            al_truthy(xa_be_leaf_prefix_ok_ex3_p(
                xa_air_list_to_vec(r[0]),
                "x86-64",
                bail,
                None,
                -4096,
                fhi0,
                win64_p,
                True,
                mem_p,
                0,
                ro_err_p
            )))):
        return [xa_be_leaf_strip_div_tags(r[0], None), r[1], r[2], r[3], r[4], homes, True, mem_p, ro_err_p]
    else:
        return None

# Unified x86-64 leaf of export d (target label flbl) for target td: `#(leaf-clone fast desc tier tags cls-list)`
# where fast is the complete `xa_lf_fast_<c-sym>` instruction list, or nil to keep the general trampoline.
# Wave 4A-3 stack-arg signatures compile strictly framed under `"leaf-c-abi"` (volatile target first, then cs).
# Win64 Tier 2 is opt-in through `--win64-leaf-tier2` (Section 7.7, qualified live on Windows 11 build 22631); without
# it a Win64 Tier-2 outcome declines. Its `N <= 1024 B` cap (swept live up to 1016 B) is enforced by
# `xa-be-leaf-desc-ok-p`. A backend decline of a clone with untagging steps is retried without them; a Win64-default
# Tier-2 refusal is retried only for an R9g-carrying untag script, as a backstop to the AIR-level strictly-better-tier
# fallback in `xa-be-leaf-ub-finish-pick`. A clone with a loop-raw R14 step is compared against the base variant's
# (`xa-be-leaf-pick-loopraw`).
def xa_be_x64_leaf_u_try(d, flbl, idx, td):
    r = xa_be_x64_leaf_u_try_opt(d, flbl, idx, td, True)
    if al_truthy(xa_be_leaf_loopraw_retry_p(tail(r))):
        return xa_be_leaf_pick_loopraw_td(
            head(r),
            xa_be_x64_leaf_u_try_fin(d, flbl, idx, td, xa_be_x64_leaf_u_try_opt_u(d, flbl, idx, td, sym("base"), tail(tail(r)))),
            td
        )
    else:
        return xa_be_x64_leaf_u_try_fin(d, flbl, idx, td, r)

# Finish a driver attempt r of `xa-be-x64-leaf-u-try-opt`: its clone, or the retry without untagging on a decline (a
# Win64-default Tier-2 refusal only for an R9g-carrying script).
def xa_be_x64_leaf_u_try_fin(d, flbl, idx, td, r):
    if al_eq(head(r), sym("t2-refused")):
        if al_eq(tail(r), sym("r9g")):
            return xa_be_x64_leaf_u_try_plain(head(xa_be_x64_leaf_u_try_opt(d, flbl, idx, td, None)))
        else:
            return None
    elif ((head(r) is None) and al_truthy(tail(r))):
        return xa_be_x64_leaf_u_try_plain(head(xa_be_x64_leaf_u_try_opt(d, flbl, idx, td, None)))
    else:
        return head(r)

# A no-untag attempt's clone, with the Win64 Tier-2 refusal marker mapped to nil.
def xa_be_x64_leaf_u_try_plain(c):
    if al_eq(c, sym("t2-refused")):
        return None
    else:
        return c

# One driver attempt with the untagging passes enabled only when untag-p: `(clone . retry)`, clone nil on a backend
# decline or 't2-refused when only the Win64 Tier-2 opt-in refused it, retry from
# `xa-be-leaf-unbox-air-wits-mod-data-opt`. Declines of an untagged clone are retried without the untagging passes;
# a Win64 Tier-2 refusal only when untagging also added an R9g bailout (otherwise the clone without it is Tier 2 too).
def xa_be_x64_leaf_u_try_opt(d, flbl, idx, td, untag_p):
    return xa_be_x64_leaf_u_try_opt_u(d, flbl, idx, td, untag_p, None)

# The same attempt on the precomputed driver view pu of the unified pipeline when it is a list.
def xa_be_x64_leaf_u_try_opt_u(d, flbl, idx, td, untag_p, pu):
    params = xa_ffi_exp_params(d)
    ret_ty = str(xa_ffi_exp_ret(d))
    c_sym = xa_ffi_exp_c_sym(d)
    td0 = (xa_tgt_lookup("x86-64-linux") if (td is None) else td)
    win64_p = xa_tgt_win64_abi_p(td0)
    hit = (None if (idx is None) else idx.get(flbl))
    ok = (
        (
            al_equal(string_downcase(str(xa_air_fn_name(head(hit)))), string_downcase(str(xa_ffi_exp_alien_fn(d))))
            if al_truthy(xa_be_x64_leaf_u_sig_p(params, ret_ty, win64_p))
            else None
        )
        if pairp(hit)
        else None
    )
    cls_list = (xa_ffi_classify_args(params, td0, 0) if al_truthy(ok) else None)
    has_stk_p = (xa_be_leaf_cls_has_stack_p(cls_list) if al_truthy(ok) else None)
    u = (None if (not (al_truthy(ok) and ((not al_truthy(has_stk_p)) or (xa_list_len(params) <= 16)))) else (pu if pairp(pu) else xa_be_leaf_unbox_air_wits_mod_data_opt(
        head(hit),
        (xa_be_leaf_idx_fn_map(idx) if al_truthy(xa_be_leaf_fn_has_calls_p(head(hit))) else None),
        params,
        ret_ty,
        xa_be_leaf_idx_mod_data(idx),
        untag_p
    )))
    return cons(
        (
            None
            if (u is None)
            else (
                lambda lfn:
                    (
                        lambda tags:
                            (
                                lambda wits:
                                    (
                                        lambda mdata:
                                            (
                                                lambda ro:
                                                    (
                                                        lambda ro_names:
                                                            (
                                                                lambda ro_err_blks:
                                                                    (
                                                                        lambda plan0:
                                                                            (
                                                                                lambda plan:
                                                                                    (
                                                                                        lambda eps:
                                                                                            (
                                                                                                lambda fixr:
                                                                                                    (
                                                                                                        lambda mem_p:
                                                                                                            (
                                                                                                                lambda vtgt:
                                                                                                                    (
                                                                                                                        lambda stk_cls:
                                                                                                                            (
                                                                                                                                lambda a0:
                                                                                                                                    (
                                                                                                                                        lambda a1:
                                                                                                                                            (
                                                                                                                                                xa_be_x64_leaf_u_try_stage(lfn, flbl, c_sym, vtgt, td, plan, fixr, win64_p, None, mem_p, True, wits, params, td0, tags, stk_cls)
                                                                                                                                                if (a1 is None)
                                                                                                                                                else a1
                                                                                                                                            )
                                                                                                                                    )((
                                                                                                                                            xa_be_x64_leaf_u_try_stage(lfn, flbl, c_sym, xa_be_x64_leaf_ra_tgt_cs(win64_p), td, plan, fixr, win64_p, True, mem_p, True, wits, params, td0, tags, stk_cls)
                                                                                                                                            if (a0 is None)
                                                                                                                                            else a0
                                                                                                                                        ))
                                                                                                                            )(xa_be_x64_leaf_u_try_stage(lfn, flbl, c_sym, vtgt, td, plan, fixr, win64_p, None, mem_p, None, wits, params, td0, tags, stk_cls))
                                                                                                                    )((cls_list if al_truthy(has_stk_p) else None))
                                                                                                            )((xa_be_x64_leaf_ra_tgt_win64() if al_truthy(win64_p) else xa_be_x64_leaf_ra_tgt_sysv()))
                                                                                                    )(xa_be_leaf_mem_mode(lfn, tags, ro_names))
                                                                                            )((
                                                                                                    xa_be_x64_leaf_fix_regs_cls(cls_list, tags, win64_p, None)
                                                                                                    if al_truthy(has_stk_p)
                                                                                                    else xa_be_x64_leaf_fix_regs_tags(
                                                                                                        eps,
                                                                                                        ([1, 2, 8, 9] if al_truthy(win64_p) else [7, 6, 2, 1, 8, 9]),
                                                                                                        0,
                                                                                                        None
                                                                                                    )
                                                                                                ))
                                                                                    )(xa_be_leaf_entry_params(params, tags))
                                                                            )((
                                                                                    [sym("plan-ro"), plan0, ro_names, ro, ro_err_blks]
                                                                                    if (pairp(ro_names) or mapp(ro_err_blks))
                                                                                    else plan0
                                                                                ))
                                                                    )(([sym("leaf-c-abi"), cls_list, tags, td0] if al_truthy(has_stk_p) else None))
                                                            )(xa_be_leaf_wits_ro_err_blks(wits))
                                                    )(xa_be_leaf_fn_ro_lbls(lfn, mdata))
                                            )(xa_be_leaf_md_ro(mdata))
                                    )(xa_be_leaf_idx_mod_data(idx))
                            )(nth(2, u))
                    )(nth(1, u))
            )(xa_be_leaf_cse_fn(nth(0, u)))
        ),
        xa_be_leaf_u_retry(u)
    )

# Finish a checked x86-64 leaf clone `r` through Win64 Tier-2 opt-in and exact `xa-be-x64-leaf-u-assemble` acceptance.
# local
def xa_be_x64_leaf_u_fin_r(r, c_sym, params, td0, tags, stk_cls, win64_p):
    if (r is None):
        return None
    elif (al_truthy(win64_p) and al_num_eq(r[1], 2) and (not al_truthy(xa_be_leaf_win64_t2_p(td0)))):
        return sym("t2-refused")
    else:
        return xa_be_x64_leaf_u_assemble(c_sym, params, r, td0, tags, stk_cls)

# Run one x86-64 leaf RA stage (`r0`/`r1`/`r2`) through exact `xa-be-x64-leaf-u-assemble` acceptance; on a spilling
# caller-stack stage whose first attempt fails assembly (e.g. `xa-be-leaf-promo-walk` rejected `r11` promotion),
# retry that stage with caller-stack `r11` spill forwarding suppressed (`no-stk11-p = t`).
# local
def xa_be_x64_leaf_u_try_stage(lfn, flbl, c_sym, ra_tgt, td, plan, fixr, win64_p, cs_p, mem_p, spill_p, wits, params, td0, tags, stk_cls):
    r0 = xa_be_x64_leaf_u_clone_checked_ex(xa_be_x64_leaf_u_compile_plan_ex(lfn, flbl, c_sym, ra_tgt, td, plan, None), flbl, c_sym, fixr, win64_p, cs_p, mem_p, spill_p, wits)
    a0 = xa_be_x64_leaf_u_fin_r(r0, c_sym, params, td0, tags, stk_cls, win64_p)
    if (not (a0 is None)):
        return a0
    elif ((not (stk_cls is None)) and al_truthy(spill_p)):
        return xa_be_x64_leaf_u_fin_r(xa_be_x64_leaf_u_clone_checked_ex(xa_be_x64_leaf_u_compile_plan_ex(lfn, flbl, c_sym, ra_tgt, td, plan, True), flbl, c_sym, fixr, win64_p, cs_p, mem_p, spill_p, wits), c_sym, params, td0, tags, stk_cls, win64_p)
    else:
        return None

# Win64 Tier-2 bailout leaves are opt-in (Section 7.7): true when the target descriptor's implementation chain carries
# `"win64-leaf-tier2"`, which the object CLI adds for `--win64-leaf-tier2` (`xa-tgt-with-win64-leaf-tier2`).
def xa_be_leaf_win64_t2_p(td):
    return (xa_tgt_impl_has_p(nth(7, td), "win64-leaf-tier2") if pairp(td) else None)

# Build the descriptor and the `xa_lf_fast_<c-sym>` body from a checked clone result r, verify the caller-stack
# prefix exception on the final remapped stream (Section 3.5) and the final-stream structural check;
# returns `#(leaf-clone fast desc tier tags cls-list)` or nil.
def xa_be_x64_leaf_u_assemble(c_sym, params, r, td, tags, stk_cls):
    win64_p = (xa_tgt_win64_abi_p(td) if (not (td is None)) else None)
    abi = ("win64" if al_truthy(win64_p) else "sysv")
    tier = r[1]
    raw_p = al_bool(al_num_eq(tier, 2))
    has_stk_p = al_bool((not (stk_cls is None)))
    eps = xa_be_leaf_entry_params(params, tags)
    args = (
        xa_be_x64_leaf_arg_regs_cls(stk_cls, win64_p, None)
        if al_truthy(has_stk_p)
        else xa_be_x64_leaf_arg_regs(params, win64_p, 0, 0, 0, None)
    )
    desc = xa_be_x64_leaf_mk_desc_ex(abi, r[2], raw_p, args, r[3], has_stk_p)
    k = xa_list_len(r[2])
    ns = xa_list_len(xa_be_leaf_desc_saves(desc))
    delta = al_wrap((r[4] - al_wrap((8 * al_wrap((k + ns))))))
    body0 = r[0]
    body1 = (xa_be_x64_leaf_remap_spills(body0, delta, None) if (r[3] > 0) else body0)
    flo = al_wrap((0 - al_wrap((al_wrap((8 * k)) + xa_be_leaf_desc_n(desc)))))
    fhi = al_wrap((0 - al_wrap((8 * al_wrap((k + ns))))))
    div_ok = (r[6] if (al_len(r) > 6) else None)
    mem_m = (r[7] if (al_len(r) > 7) else None)
    ro_err_p = (r[8] if (al_len(r) > 8) else None)
    bail = xa_be_leaf_bail_pair(c_sym, ro_err_p)
    stk_desc = (
        xa_be_leaf_remap_stk_desc_body_ex(r[5], delta, body0, "x86-64", 11, (bail if al_truthy(raw_p) else None))
        if al_truthy(has_stk_p)
        else None
    )
    stk_ok = (
        True
        if (not al_truthy(has_stk_p))
        else (
            (
                xa_be_leaf_prefix_ok_ex3_p(
                    xa_air_list_to_vec(body1),
                    "x86-64",
                    (bail if al_truthy(raw_p) else None),
                    stk_desc,
                    flo,
                    fhi,
                    win64_p,
                    div_ok,
                    mem_m,
                    0,
                    ro_err_p
                )
                if al_truthy(xa_be_leaf_stk_desc_matches_cls_p(stk_desc, stk_cls, tags))
                else None
            )
            if al_truthy(xa_be_leaf_desc_framed_p(desc))
            else None
        )
    )
    body2 = (
        xa_be_leaf_merge_ro_bail(body1, "x86-64", xa_be_leaf_bail_lbl(c_sym), (".Lleaf_bail_ro_" + c_sym), None)
        if (al_truthy(stk_ok) and al_truthy(ro_err_p))
        else body1
    )
    pack = (None if (not al_truthy(raw_p)) else (reverse(xa_be_x64_leaf_tag_cls(stk_cls, tags, win64_p, None)) if al_truthy(has_stk_p) else reverse(xa_be_x64_leaf_tag_args_td(eps, 0, 0, 0, win64_p, None))))
    fast = xa_be_x64_leaf_fast_body(c_sym, body2, desc, tier, pack)
    if (al_truthy(stk_ok) and
        al_truthy(xa_be_leaf_desc_ok_p(desc, tier)) and
        al_truthy(xa_be_x64_leaf_final_ok_p(fast, desc, tier, c_sym))):
        return [sym("leaf-clone"), fast, desc, tier, tags, stk_cls]
    else:
        return None

# Final-stream structural check of `xa_lf_fast_<c-sym>` (Section 3.6): the exact prologue for a framed body, every
# `ret` and the bailout `jmp xa_lf_slow_<c-sym>` IMMEDIATELY preceded by the exact epilogue (zero instructions in
# between), the bailout label defined exactly once iff Tier 2 and named only by in-clone branches, no stack probe
# (op 182), no branch to an undefined label, and nothing but the frame code touching rsp/rbp (the allowlist already
# excluded both from the clone body).
def xa_be_x64_leaf_final_ok_p(fast, d, tier, c_sym):
    code = xa_air_list_to_vec(fast)
    lbls = xa_be_leaf_mir_labels(code, 0, 0, {})
    bail = xa_be_leaf_bail_lbl(c_sym)
    slow = xa_be_leaf_slow_lbl(c_sym)
    pro = (xa_be_x64_leaf_prologue(d) if al_truthy(xa_be_leaf_desc_framed_p(d)) else None)
    epi_n = al_wrap((xa_list_len(xa_be_leaf_desc_cs(d)) + (2 if (xa_be_leaf_desc_n(d) > 0) else 1)))
    return (
        (
            (
                (
                    xa_be_x64_leaf_final_scan(code, 0, lbls, d, epi_n, bail, slow)
                    if al_truthy((al_bool((bail in lbls)) if al_num_eq(tier, 2) else al_bool((not (bail in lbls)))))
                    else None
                )
                if al_truthy(xa_be_leaf_prefix_eq_p(code, 1, pro))
                else None
            )
            if al_truthy(xa_be_leaf_mir_cap_ok_p(fast, 0))
            else None
        )
        if al_equal(code[0], [0, xa_be_leaf_fast_lbl(c_sym)])
        else None
    )

# Section 6.3 per-export MIR cap (Sol R1 C4): the complete `xa_lf_fast_<c-sym>` body AFTER frame expansion (prologue,
# Tier-2 raw saves and packing, clone, epilogues, bailout stub) holds at most 2048 MIR instructions, labels excluded
# (alignment padding counts). Separate from the 2048-byte RA spill bound.
def xa_be_leaf_mir_max():
    return 2048

def xa_be_leaf_mir_cap_ok_p(fast, n):
    if (n > xa_be_leaf_mir_max()):
        return None
    elif (fast is None):
        return True
    elif (pairp(head(fast)) and (al_equal(head(head(fast)), 0) or al_eq(head(head(fast)), sym("lbl")))):
        return xa_be_leaf_mir_cap_ok_p(tail(fast), n)
    else:
        return xa_be_leaf_mir_cap_ok_p(tail(fast), al_wrap((n + 1)))

# True when the instructions of code from index i begin with the list xs.
def xa_be_leaf_prefix_eq_p(code, i, xs):
    if (xs is None):
        return True
    elif (i >= al_len(code)):
        return None
    elif al_equal(al_vec_ref(code, i), head(xs)):
        return xa_be_leaf_prefix_eq_p(code, al_wrap((i + 1)), tail(xs))
    else:
        return None

# Walk the fast body: branches resolve to defined labels (or the slow symbol from the stub), no op 182, and each
# `ret` / `jmp slow` of a framed body sits right after the exact epilogue of length epi-n.
def xa_be_x64_leaf_final_scan(code, i, lbls, d, epi_n, bail, slow):
    if (i >= al_len(code)):
        return True
    else:
        ins = al_vec_ref(code, i)
        op = head(ins)
        l = xa_be_leaf_mir_br_lbl(ins, "x86-64")
        return (
            (
                (
                    xa_be_x64_leaf_final_scan(code, al_wrap((i + 1)), lbls, d, epi_n, bail, slow)
                    if al_truthy((
                        (
                            (
                                xa_be_x64_leaf_epi_indep_p(code, al_wrap((i - 1)), xa_be_x64_leaf_code_pushes(code, 3, None), xa_be_x64_leaf_code_alloc(code))
                                if al_truthy(xa_be_leaf_prefix_eq_p(code, al_wrap((i - epi_n)), xa_be_x64_leaf_epilogue(d, ins)))
                                else None
                            )
                            if (i >= epi_n)
                            else None
                        )
                        if (al_truthy(xa_be_leaf_desc_framed_p(d)) and
                            (al_equal(op, 21) or (al_equal(op, 7) and al_equal(l, slow))))
                        else al_bool((not (al_equal(op, 7) and al_equal(l, slow))))
                    ))
                    else None
                )
                if ((l is None) or (l in lbls) or (al_equal(l, slow) and al_equal(op, 7)))
                else None
            )
            if (not al_equal(op, 182))
            else None
        )

# Assemble the three-symbol x86-64 leaf of export c-sym (Section 3.6): `c-sym` (frameless guard: the RIP-relative
# `rt_lib_init_state` load first, then each per-tag entry check ending in its own flag-setting op and `jne
# xa_lf_slow_<c-sym>`, so an argument that fails its entry check leaves after that check alone (the Section 6.3
# forced-slow no-regression rule), then `init_state ^ 1`, `rt_lib_err_active`, and the `rt_lib_init_errbuf` byte OR-ed
# into r11 with the final `jne`; the checks use r11/r10/rax/r9 (r9 only on SysV) and never touch an argument register;
# Tier 1 then packs the arguments), `xa_lf_fast_<c-sym>` (the clone record's fast body), and `xa_lf_slow_<c-sym>` (the
# general trampoline), contiguous and in that order.
def xa_be_x64_leaf_emit_tramp3(c_sym, alien_fn, params, ret_ty, on_err, cl, td, tags):
    eps = xa_be_leaf_entry_params(params, tags)
    win64_p = (xa_tgt_win64_abi_p(td) if (not (td is None)) else None)
    tc_r15_p = (xa_tgt_tc_r15_p(td) if (not (td is None)) else None)
    l_slow = xa_be_leaf_slow_lbl(c_sym)
    raw_p = xa_be_leaf_desc_raw_p(cl[2])
    stk_cls = (cl[5] if (al_len(cl) > 5) else None)
    slow0 = (
        xa_be_x64_emit_export_c_tramp_win64_err(c_sym, alien_fn, params, ret_ty, on_err)
        if al_truthy(win64_p)
        else xa_be_x64_emit_export_c_tramp_sysv_v2_opt(c_sym, alien_fn, params, ret_ty, tc_r15_p, on_err, True)
    )
    g0 = (lambda __th_1: cons([16, 11, "rt_lib_init_state"], __th_1))([[0, c_sym], [51]])
    ga = (
        xa_be_x64_leaf_chk_cls(stk_cls, tags, win64_p, l_slow, g0)
        if (not (stk_cls is None))
        else xa_append_fast(
            xa_be_x64_leaf_g_early(xa_be_x64_leaf_chk_args_td(eps, win64_p, None), l_slow, None),
            g0
        )
    )
    g1 = (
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
                                                    (lambda __th_7: cons([5, "ne", l_slow], __th_7))(cons([25, 11, 10], __th_6))
                                            )(cons([31, 10, 255], __th_5))
                                    )(cons([16, 10, "rt_lib_init_errbuf"], __th_4))
                            )(cons([25, 11, 0], __th_3))
                    )(cons([16, 0, "rt_lib_err_active"], __th_2))
            )(cons([33, 11, 1], __th_1))
    )(ga)
    g2 = (g1 if al_truthy(raw_p) else (xa_be_x64_leaf_tag_cls(stk_cls, tags, win64_p, g1) if (not (stk_cls is None)) else xa_be_x64_leaf_tag_args_td(eps, 0, 0, 0, win64_p, g1)))
    if al_equal(head(slow0), [0, c_sym]):
        return xa_rev_prepend(g2, cons([51], xa_append_fast(cl[1], cons([51], cons([0, l_slow], tail(slow0))))))
    else:
        raise RuntimeError(("xa-be-x64-leaf-emit-tramp3: general trampoline must start at its C symbol: " + c_sym))

# The reversed entry-check stream rcode with every check's final `or r11, rax` / `or r11, r9` (each check's result is
# zero iff its argument passes, and the op before it sets ZF from that result: `shr`, or the `xor` of the 61-bit
# round trip) replaced by `jne slow`, in the same reversed order.
def xa_be_x64_leaf_g_early(rcode, slow, acc):
    if (rcode is None):
        return reverse(acc)
    elif (al_equal(head(rcode), [25, 11, 0]) or al_equal(head(rcode), [25, 11, 9])):
        return xa_be_x64_leaf_g_early(tail(rcode), slow, cons([5, "ne", slow], acc))
    else:
        return xa_be_x64_leaf_g_early(tail(rcode), slow, cons(head(rcode), acc))

# True when fn names a framed leaf fast body (`xa_lf_fast_*`).
def xa_obj_x64_leaf_fast_p(fn):
    return ((string_eq_at(fn, 0, "xa_lf_fast_") if (al_len(fn) > 11) else None) if stringp(fn) else None)

# True when the reversed unwind op list holds an 8-byte alloc (a `push imm`, op 20, in the prologue).
def xa_obj_x64_unw_has_alloc_p(ops):
    if (ops is None):
        return None
    elif al_eq(head(head(ops)), sym("alloc")):
        return True
    else:
        return xa_obj_x64_unw_has_alloc_p(tail(ops))

# Close an rbp frame at its first non-push instruction ins (ending at prolog offset rel): for an `xa_lf_fast_*`
# leaf whose prologue holds no `push imm` and whose first non-push is `sub rsp, N` (N > 0), the record is exactly
# `PUSH_NONVOL rbp`, `PUSH_NONVOL <cs_1..k>`, `ALLOC N` with the prolog ending after `sub rsp, N`, a fixed
# RSP-relative frame (FrameRegister = 0) and NO `SET_FPREG` (rsp never moves between prolog and epilogue); every other
# frame (and a leaf with N = 0) keeps `xa-obj-x64-unw-fp-close`. Returns `(prolog-end . reversed-ops)`.
def xa_obj_x64_leaf_unw_close(fn, ins, ops, pro, rel, nk):
    if (al_truthy(xa_obj_x64_leaf_fast_p(fn)) and
        al_equal(head(ins), 12) and
        al_equal(nth(1, ins), 4) and
        numberp(nth(2, ins)) and
        (nth(2, ins) > 0) and
        al_num_eq((nth(2, ins) & 7), 0) and
        (not al_truthy(xa_obj_x64_unw_has_alloc_p(ops)))):
        return cons(rel, cons([sym("alloc"), rel, nth(2, ins)], ops))
    else:
        return cons(pro, xa_obj_x64_unw_fp_close(fn, ops, pro, nk))

# Pushes `(r ...)` of a framed fast body read back from its code (after `push rbp; mov rbp, rsp`, from index i).
def xa_be_x64_leaf_code_pushes(code, i, acc):
    if ((i < al_len(code)) and al_equal(head(al_vec_ref(code, i)), 18)):
        return xa_be_x64_leaf_code_pushes(code, al_wrap((i + 1)), cons(nth(1, al_vec_ref(code, i)), acc))
    else:
        return acc

# The `sub rsp, N` allocation of a framed fast body read back from its code (0 when absent).
def xa_be_x64_leaf_code_alloc(code):
    return xa_be_x64_leaf_code_alloc_at(code, al_wrap((3 + xa_list_len(xa_be_x64_leaf_code_pushes(code, 3, None)))))

def xa_be_x64_leaf_code_alloc_at(code, i):
    ins = (al_vec_ref(code, i) if (i < al_len(code)) else None)
    if (pairp(ins) and al_equal(head(ins), 12) and al_equal(nth(1, ins), 4)):
        return nth(2, ins)
    else:
        return 0

# Independent epilogue check ending at index p (the instruction right before `ret` / `jmp slow`): `pop rbp`, then the
# pops of rpushes (the pushes in reverse push order, last pushed first, as read from the prologue), then
# `add rsp, alloc` when the prologue allocated.
def xa_be_x64_leaf_epi_indep_p(code, p, rpushes, alloc):
    return (
        (
            xa_be_x64_leaf_epi_pops_p(code, al_wrap((p - 1)), reverse(rpushes), alloc)
            if al_equal(al_vec_ref(code, p), [19, 5])
            else None
        )
        if (p >= 0)
        else None
    )

def xa_be_x64_leaf_epi_pops_p(code, p, pushes, alloc):
    if (pushes is None):
        return (
            al_bool(al_num_eq(alloc, 0)) or
            (al_bool((p >= 0)) and al_equal(al_vec_ref(code, p), [11, 4, alloc]))
        )
    elif ((p >= 0) and al_equal(al_vec_ref(code, p), [19, head(pushes)])):
        return xa_be_x64_leaf_epi_pops_p(code, al_wrap((p - 1)), tail(pushes), alloc)
    else:
        return None

# Map boxed `!ffi` zero-copy crypto runtime label `rtn` (with exact arity `n`) to its `no-tc` kernel label, or nil.
def xa_be_leaf_zc_rt_target(rtn, n):
    if ((not stringp(rtn)) or
        (al_len(rtn) < 16) or
        (not al_truthy(string_eq_at(rtn, 0, "rt_ffi_zc_")))):
        return None
    else:
        stem = al_sub(rtn, 10, al_len(rtn))
        c = xa_kv_code(
            stem,
            " sha256:4 hmac_sha256:6 hmac_sha256_trunc:6 aes128_ecb_block:6 aes256_ecb_block:6 chacha20_hp_mask:6 chacha20_block:7 chacha20_xor:9 hkdf_sha256_extract:6 hkdf_sha256_expand:6 hkdf_sha256_expand_label:8 aes128_gcm_seal:< aes128_gcm_open:< aes128_gcm_open_noclobb:< aes256_gcm_seal:< aes256_gcm_open:< aes256_gcm_open_noclobb:< chacha20_poly1305_seal:< chacha20_poly1305_open:< chacha20_poly1305_open_noclobb:< aes128_gcm_ctx_seal:; aes128_gcm_ctx_open:; aes128_gcm_ctx_open_noclobb:; aes256_gcm_ctx_seal:; aes256_gcm_ctx_open:; aes256_gcm_ctx_open_noclobb:; aes128_ecb_ctx_init:3 aes128_ecb_ctx_encrypt_block:5 aes128_ecb_ctx_hp_mask:5 aes128_ecb_ctx_wipe:1 aes256_ecb_ctx_init:3 aes256_ecb_ctx_encrypt_block:5 aes256_ecb_ctx_hp_mask:5 aes256_ecb_ctx_wipe:1 aes128_gcm_ctx_init:3 aes128_gcm_ctx_wipe:1 aes256_gcm_ctx_init:3 aes256_gcm_ctx_wipe:1 "
        )
        if (al_num_eq(c, 0) or (not al_num_eq(al_wrap((c - 48)), n))):
            return None
        elif (al_num_eq(n, 11) or al_num_eq(n, 12)):
            return ("rt_zc_" + stem + "_ctx")
        elif (al_num_eq(n, 1) or al_num_eq(n, 3) or al_num_eq(n, 5)):
            return ("rt_zc_" + stem)
        else:
            return ("rt_zc_" + stem + "_raw")

# True when `params` is a list of alternating `(c-ptr, i64)` pairs.
# local
def xa_be_leaf_zc_pairs_ok_p(params):
    if (params is None):
        return True
    elif (pairp(tail(params)) and
        al_equal(xa_be_x64_param_fty(head(params)), "c-ptr") and
        al_equal(xa_be_x64_param_fty(head(tail(params))), "i64")):
        return xa_be_leaf_zc_pairs_ok_p(tail(tail(params)))
    else:
        return None

# True when `params` matches the exact zero-copy C-ABI parameter layout for `nparams` (4/6/8/12 pairs, 1/3/5/11 ctx+pairs, or 7/9 counter).
# local
def xa_be_leaf_zc_params_ok_p(params, nparams):
    if (al_num_eq(nparams, 7) or al_num_eq(nparams, 9)):
        return (
            (
                (
                    (
                        (
                            (
                                xa_be_leaf_zc_pairs_ok_p(tail(tail(tail(params))))
                                if al_equal(xa_be_x64_param_fty(nth(2, params)), "i64")
                                else None
                            )
                            if al_equal(xa_be_x64_param_fty(head(tail(params))), "i64")
                            else None
                        )
                        if al_equal(xa_be_x64_param_fty(head(params)), "c-ptr")
                        else None
                    )
                    if pairp(tail(tail(params)))
                    else None
                )
                if pairp(tail(params))
                else None
            )
            if pairp(params)
            else None
        )
    elif al_num_eq((nparams & 1), 1):
        return (
            (
                xa_be_leaf_zc_pairs_ok_p(tail(params))
                if al_equal(xa_be_x64_param_fty(head(params)), "c-ptr")
                else None
            )
            if pairp(params)
            else None
        )
    else:
        return xa_be_leaf_zc_pairs_ok_p(params)

# Build name -> block map for AIR-L function blocks `blks` from index `i` to `nb`.
# local
def xa_be_leaf_zc_blk_map(blks, i, nb, acc):
    if (i >= nb):
        return acc
    else:
        b = xa_air_v_blk_at(blks, i)
        return xa_be_leaf_zc_blk_map(blks, al_wrap((i + 1)), nb, map_put(acc, str(xa_air_blk_name(b)), b))

# Extract SSA variable name from AIR operand `o` (resolved through `alias`), or nil.
# local
def xa_be_leaf_zc_var(o, alias):
    if (pairp(o) and al_eq(xa_air_v_op_tag(o), sym("var"))):
        nm = str(xa_air_v_op_arg1(o))
        hit = alias.get(nm)
        if (hit is None):
            return nm
        else:
            return hit
    else:
        return None

# Extract integer immediate, symbol string, zero-arg block-ref name, or single destination name from AIR nodes.
# local
def xa_be_leaf_zc_immi(o):
    if (pairp(o) and al_eq(xa_air_v_op_tag(o), sym("imm-i")) and numberp(xa_air_v_op_arg1(o))):
        return xa_air_v_op_arg1(o)
    else:
        return None

# local
def xa_be_leaf_zc_bref(r):
    if (pairp(r) and al_eq(head(r), sym("blk-ref")) and (nth(2, r) is None)):
        return str(nth(1, r))
    else:
        return None

# local
def xa_be_leaf_zc_dst1(ins):
    ds = xa_air_inst_dsts(ins)
    if (pairp(ds) and (tail(ds) is None)):
        return str(xa_air_v_param_name(head(ds)))
    else:
        return None

# True when `cargs` match entry parameter names `pnames` in exact order through `alias`.
# local
def xa_be_leaf_zc_args_ok_p(cargs, pnames, alias):
    if ((cargs is None) and (pnames is None)):
        return True
    elif (pairp(cargs) and
        pairp(pnames) and
        al_equal(xa_be_leaf_zc_var(head(cargs), alias), head(pnames))):
        return xa_be_leaf_zc_args_ok_p(tail(cargs), tail(pnames), alias)
    else:
        return None

# Consume leading pure alias instructions (`h.refine`/`l.copy`) in `insts` from `i` to `n`; returns `(next-i . alias)`.
# local
def xa_be_leaf_zc_skip_alias(insts, i, n, alias):
    if (i >= n):
        return cons(i, alias)
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        d = xa_be_leaf_zc_dst1(ins)
        sv = (
            xa_be_leaf_zc_var(head(args), alias)
            if (pairp(args) and (al_equal(op, "h.refine") or al_equal(op, "l.copy")))
            else None
        )
        if ((not (d is None)) and (not (sv is None))):
            return xa_be_leaf_zc_skip_alias(insts, al_wrap((i + 1)), n, map_put(alias, d, sv))
        else:
            return cons(i, alias)

# True when `big-nm` is the exact BigInt (`tag == 6`) companion block of an `int` guard diamond targeting `ok-nm`.
# local
def xa_be_leaf_zc_int_big_ok_p(bmap, big_nm, ok_nm, tg_nm):
    bb = bmap.get(big_nm)
    if ((bb is None) or (not (xa_air_blk_params(bb) is None))):
        return None
    else:
        is_ = xa_air_blk_insts(bb)
        tm = xa_air_blk_term(bb)
        targs = xa_air_term_args(tm)
        if (not (al_num_eq(xa_air_v_ninsts(is_), 1) and
            al_equal(str(xa_air_term_op(tm)), "br") and
            al_num_eq(xa_list_len(targs), 3))):
            return None
        else:
            i0 = xa_air_v_inst_at(is_, 0)
            d0 = xa_be_leaf_zc_dst1(i0)
            a0 = xa_air_inst_args(i0)
            fb = xa_be_leaf_zc_bref(nth(2, targs))
            trp = (None if (fb is None) else bmap.get(fb))
            return (
                al_bool((not (d0 is None))) and
                (
                    al_equal(str(xa_air_inst_op(i0)), "l.eq") and
                    (
                        al_bool(al_num_eq(xa_list_len(a0), 2)) and
                        (
                            al_equal(xa_be_leaf_zc_var(nth(0, a0), {}), tg_nm) and
                            (
                                al_equal(xa_be_leaf_zc_immi(nth(1, a0)), 6) and
                                (
                                    al_equal(xa_be_leaf_zc_var(nth(0, targs), {}), d0) and
                                    (
                                        al_equal(xa_be_leaf_zc_bref(nth(1, targs)), ok_nm) and
                                        (
                                            al_bool((not (trp is None))) and
                                            (
                                                al_bool((xa_air_blk_params(trp) is None)) and
                                                (
                                                    al_bool(al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(trp)), 0)) and
                                                    al_equal(str(xa_air_term_op(xa_air_blk_term(trp))), "trap")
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

# Check whether block `blk` at `i` is a sound `int` (`tag == 0 || tag == 6`) parameter guard on `pset`; returns `ok-nm` or nil.
# local
def xa_be_leaf_zc_int_guard_next(bmap, blk, i, n, pset, alias):
    is_ = xa_air_blk_insts(blk)
    tm = xa_air_blk_term(blk)
    targs = xa_air_term_args(tm)
    if (not (al_num_eq(al_wrap((n - i)), 3) and
        al_equal(str(xa_air_term_op(tm)), "br") and
        al_num_eq(xa_list_len(targs), 3))):
        return None
    else:
        i0 = xa_air_v_inst_at(is_, i)
        i1 = xa_air_v_inst_at(is_, al_wrap((i + 1)))
        i2 = xa_air_v_inst_at(is_, al_wrap((i + 2)))
        d0 = xa_be_leaf_zc_dst1(i0)
        d1 = xa_be_leaf_zc_dst1(i1)
        d2 = xa_be_leaf_zc_dst1(i2)
        a0 = xa_air_inst_args(i0)
        a1 = xa_air_inst_args(i1)
        a2 = xa_air_inst_args(i2)
        pv = (
            xa_be_leaf_zc_var(nth(0, a0), alias)
            if (al_equal(str(xa_air_inst_op(i0)), "l.val.bits") and al_num_eq(xa_list_len(a0), 1))
            else None
        )
        ok_nm = xa_be_leaf_zc_bref(nth(1, targs))
        big_nm = xa_be_leaf_zc_bref(nth(2, targs))
        if ((not (pv is None)) and
            (not (pset.get(pv) is None)) and
            (not (d0 is None)) and
            (not (d1 is None)) and
            (not (d2 is None)) and
            al_equal(str(xa_air_inst_op(i1)), "l.and") and
            al_num_eq(xa_list_len(a1), 2) and
            al_equal(xa_be_leaf_zc_var(nth(0, a1), {}), d0) and
            al_equal(xa_be_leaf_zc_immi(nth(1, a1)), 7) and
            al_equal(str(xa_air_inst_op(i2)), "l.eq") and
            al_num_eq(xa_list_len(a2), 2) and
            al_equal(xa_be_leaf_zc_var(nth(0, a2), {}), d1) and
            al_equal(xa_be_leaf_zc_immi(nth(1, a2)), 0) and
            al_equal(xa_be_leaf_zc_var(nth(0, targs), {}), d2) and
            (not (ok_nm is None)) and
            (not (big_nm is None)) and
            al_truthy(xa_be_leaf_zc_int_big_ok_p(bmap, big_nm, ok_nm, d1))):
            return ok_nm
        else:
            return None

# Walk `lfn` blocks from `blk` verifying only sound `int` param guards + exact forwarding `call.rt`/`tailcall.rt`.
# local
def xa_be_leaf_zc_walk(bmap, blk, pnames, pset, nparams, alias, fuel):
    if ((blk is None) or (fuel <= 0)):
        return None
    else:
        is_ = xa_air_blk_insts(blk)
        n = xa_air_v_ninsts(is_)
        sk = xa_be_leaf_zc_skip_alias(is_, 0, n, alias)
        i = head(sk)
        al1 = tail(sk)
        tm = xa_air_blk_term(blk)
        top = str(xa_air_term_op(tm))
        targs = xa_air_term_args(tm)
        if (al_num_eq(i, n) and al_equal(top, "jmp") and al_num_eq(xa_list_len(targs), 1)):
            nx = xa_be_leaf_zc_bref(nth(0, targs))
            nb = (None if (nx is None) else bmap.get(nx))
            if ((not (nb is None)) and (xa_air_blk_params(nb) is None)):
                return xa_be_leaf_zc_walk(bmap, nb, pnames, pset, nparams, al1, al_wrap((fuel - 1)))
            else:
                return None
        elif (al_num_eq(i, n) and
            al_equal(top, "tailcall.rt") and
            pairp(targs) and
            pairp(head(targs)) and
            al_eq(xa_air_v_op_tag(head(targs)), sym("imm-sym"))):
            tgt = xa_be_leaf_zc_rt_target(str(xa_air_v_op_arg1(head(targs))), nparams)
            if ((not (tgt is None)) and al_truthy(xa_be_leaf_zc_args_ok_p(tail(targs), pnames, al1))):
                return cons(tgt, nparams)
            else:
                return None
        elif (i < n):
            ins = xa_air_v_inst_at(is_, i)
            if al_equal(str(xa_air_inst_op(ins)), "call.rt"):
                ia = xa_air_inst_args(ins)
                rd = xa_be_leaf_zc_dst1(ins)
                tgt = (
                    xa_be_leaf_zc_rt_target(str(xa_air_v_op_arg1(head(ia))), nparams)
                    if (pairp(ia) and pairp(head(ia)) and al_eq(xa_air_v_op_tag(head(ia)), sym("imm-sym")))
                    else None
                )
                sk2 = xa_be_leaf_zc_skip_alias(is_, al_wrap((i + 1)), n, al1)
                if ((not (rd is None)) and
                    (not (tgt is None)) and
                    al_num_eq(head(sk2), n) and
                    al_equal(top, "ret") and
                    al_num_eq(xa_list_len(targs), 1) and
                    al_equal(xa_be_leaf_zc_var(nth(0, targs), tail(sk2)), rd) and
                    al_truthy(xa_be_leaf_zc_args_ok_p(tail(ia), pnames, al1))):
                    return cons(tgt, nparams)
                else:
                    return None
            else:
                nx = xa_be_leaf_zc_int_guard_next(bmap, blk, i, n, pset, al1)
                nb = (None if (nx is None) else bmap.get(nx))
                if ((not (nb is None)) and (xa_air_blk_params(nb) is None)):
                    return xa_be_leaf_zc_walk(bmap, nb, pnames, pset, nparams, al1, al_wrap((fuel - 1)))
                else:
                    return None
        else:
            return None

# Collect string names of AIR parameter list `ps` into `(pnames . pset)`.
# local
def xa_be_leaf_zc_pnames(ps, nacc, macc):
    if (ps is None):
        return cons(reverse(nacc), macc)
    else:
        nm = str(xa_air_v_param_name(head(ps)))
        return xa_be_leaf_zc_pnames(tail(ps), cons(nm, nacc), map_put(macc, nm, True))

# Match an `export-c` descriptor `d` whose AIR-L target `flbl` in `idx` is an exact zero-copy crypto forwarder.
def xa_be_leaf_zc_crypto_match(d, flbl, idx):
    hit = (None if (idx is None) else idx.get(flbl))
    params = xa_ffi_exp_params(d)
    nparams = xa_list_len(params)
    ret_ty = str(xa_ffi_exp_ret(d))
    if (not (pairp(hit) and
        al_truthy(xa_be_x64_leaf_in_p(nparams, [1, 3, 4, 5, 6, 7, 8, 9, 11, 12])) and
        (al_equal(ret_ty, "i64") or al_equal(ret_ty, "int")) and
        al_truthy(xa_be_leaf_zc_params_ok_p(params, nparams)) and
        al_equal(string_downcase(str(xa_air_fn_name(head(hit)))), string_downcase(str(xa_ffi_exp_alien_fn(d)))))):
        return None
    else:
        lfn = head(hit)
        blks = xa_air_fn_blocks(lfn)
        nb = xa_air_v_nblks(blks)
        eblk = (xa_air_v_blk_at(blks, 0) if (nb > 0) else None)
        pm = xa_be_leaf_zc_pnames((None if (eblk is None) else xa_air_blk_params(eblk)), None, {})
        if (not al_num_eq(xa_list_len(head(pm)), nparams)):
            return None
        else:
            return xa_be_leaf_zc_walk(xa_be_leaf_zc_blk_map(blks, 0, nb, {}), eblk, head(pm), tail(pm), nparams, {}, 64)

# Build SysV x86-64 `xa_lf_fast_<c-sym>` MIR: tail jump (<= 6 args) or framed stack packer for 7/8 (64B), 9 (80B), 11/12 (96B).
# local
def xa_be_x64_leaf_zc_fast_body(c_sym, rt_zc_sym, nparams):
    if (nparams <= 6):
        return [[0, xa_be_leaf_fast_lbl(c_sym)], [7, rt_zc_sym]]
    else:
        fsz = (64 if (al_num_eq(nparams, 7) or al_num_eq(nparams, 8)) else (80 if al_num_eq(nparams, 9) else 96))
        b0 = al_wrap((0 - fsz))
        d = xa_be_leaf_mk_desc("x86-64", "sysv", True, None, None, fsz, None)
        pack_regs = [
            [3, 5, b0, 7],
            [3, 5, al_wrap((b0 + 8)), 6],
            [3, 5, al_wrap((b0 + 16)), 2],
            [3, 5, al_wrap((b0 + 24)), 1],
            [3, 5, al_wrap((b0 + 32)), 8],
            [3, 5, al_wrap((b0 + 40)), 9]
        ]
        pack_stk = ([[2, 0, 5, 16], [3, 5, -16, 0]] if al_num_eq(nparams, 7) else ([[2, 0, 5, 16], [2, 10, 5, 24], [3, 5, -16, 0], [3, 5, -8, 10]] if al_num_eq(nparams, 8) else ([[2, 0, 5, 16], [2, 10, 5, 24], [3, 5, -32, 0], [3, 5, -24, 10], [2, 0, 5, 32], [3, 5, -16, 0]] if al_num_eq(nparams, 9) else ([
            [2, 0, 5, 16],
            [2, 10, 5, 24],
            [3, 5, -48, 0],
            [3, 5, -40, 10],
            [2, 0, 5, 32],
            [2, 10, 5, 40],
            [3, 5, -32, 0],
            [3, 5, -24, 10],
            [2, 0, 5, 48],
            [27, 10, 10],
            [3, 5, -16, 0],
            [3, 5, -8, 10]
        ] if al_num_eq(nparams, 11) else [
            [2, 0, 5, 16],
            [2, 10, 5, 24],
            [3, 5, -48, 0],
            [3, 5, -40, 10],
            [2, 0, 5, 32],
            [2, 10, 5, 40],
            [3, 5, -32, 0],
            [3, 5, -24, 10],
            [2, 0, 5, 48],
            [2, 10, 5, 56],
            [3, 5, -16, 0],
            [3, 5, -8, 10]
        ]))))
        return cons(
            [0, xa_be_leaf_fast_lbl(c_sym)],
            xa_append_fast(
                xa_be_x64_leaf_prologue(d),
                xa_append_fast(
                    pack_regs,
                    xa_append_fast(
                        pack_stk,
                        xa_append_fast([[1, 7, 4], [9, rt_zc_sym]], xa_be_x64_leaf_epilogue(d, [21]))
                    )
                )
            )
        )

# Emit 3-symbol TC-free x86-64 SysV leaf trampoline (`--lib-tc=gs`/`r15`) for zero-copy crypto export `d`, or nil on Win64/mismatch.
def xa_be_x64_leaf_zc_tramp_try(d, flbl, idx, td):
    td0 = (xa_tgt_lookup("x86-64-linux") if (td is None) else td)
    m = (None if al_truthy(xa_tgt_win64_abi_p(td0)) else xa_be_leaf_zc_crypto_match(d, flbl, idx))
    if (m is None):
        return None
    else:
        c_sym = xa_ffi_exp_c_sym(d)
        l_slow = xa_be_leaf_slow_lbl(c_sym)
        slow0 = xa_be_x64_emit_export_c_tramp_sysv_v2_err(
            c_sym,
            flbl,
            xa_ffi_exp_params(d),
            str(xa_ffi_exp_ret(d)),
            xa_tgt_tc_r15_p(td0),
            xa_ffi_exp_on_error(d)
        )
        g1 = [
            [5, "ne", l_slow],
            [25, 11, 10],
            [31, 10, 255],
            [16, 10, "rt_lib_init_errbuf"],
            [25, 11, 0],
            [16, 0, "rt_lib_err_active"],
            [33, 11, 1],
            [16, 11, "rt_lib_init_state"],
            [51],
            [0, c_sym]
        ]
        fast = xa_be_x64_leaf_zc_fast_body(c_sym, head(m), tail(m))
        if al_equal(head(slow0), [0, c_sym]):
            return xa_rev_prepend(g1, cons([51], xa_append_fast(fast, cons([51], cons([0, l_slow], tail(slow0))))))
        else:
            raise RuntimeError(("xa-be-x64-leaf-zc-tramp-try: general trampoline must start at its C symbol: " + c_sym))

