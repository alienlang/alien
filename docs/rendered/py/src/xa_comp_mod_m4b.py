# [Alien pure view (python) | 124 fns, 0 structs | 0 effectful]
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Smallest cons-cell count shipped as a global-DAG static image; 16 packs medium quoted lists off the startup heap.
def xa_qs_min_cells():
    return 16

# Whether the global static quote DAG totals 64Ki+ cells, the compiler-sized case `xa-qs-prefault-ir` serves.
def xa_qs_prefault_p(ncells):
    return al_bool((ncells >= 65536))

# Count the cons cells of the quoted data on the work stack `stk` while every atom has a static encoding (nil,
# numbers, strings, symbols); -1 at the first vector or map literal or other value.
def xa_qs_cells_loop(stk, n):
    if (stk is None):
        return n
    else:
        x = head(stk)
        rem = tail(stk)
        if (x is None):
            return xa_qs_cells_loop(rem, n)
        elif pairp(x):
            if al_truthy(xa_qs_marker_p(head(x))):
                return -1
            else:
                return xa_qs_cells_loop(cons(head(x), cons(tail(x), rem)), al_wrap((n + 1)))
        elif (numberp(x) or f64p(x) or stringp(x) or symbolp(x)):
            return xa_qs_cells_loop(rem, n)
        else:
            return -1

# True when quoted datum `qv` ships as a lazily unpacked static image: an encodable pair of at least
# `xa-qs-min-cells` cells.
def xa_qs_static_p(qv):
    return (pairp(qv) and al_bool((xa_qs_cells_loop([qv], 0) >= xa_qs_min_cells())))

# Static quote slot labels added to the quote list `qs` in front of the pre-compile list `old`.
def xa_qs_new_lbls(qs, old, mod, acc):
    if ((qs is None) or al_eq(qs, old)):
        return acc
    else:
        ent = head(qs)
        return xa_qs_new_lbls(tail(qs), old, mod, (cons(xa_obj_sym("xq_", head(ent), mod), acc) if al_truthy(xa_qs_static_p(tail(ent))) else acc))

# True when slot label `s` appears in `lbls`.
def xa_qs_lbl_in_p(s, lbls):
    if (lbls is None):
        return None
    elif al_equal(s, head(lbls)):
        return True
    else:
        return xa_qs_lbl_in_p(s, tail(lbls))

# True when an instruction's operand list `ops` references any static quote slot in `lbls`.
def xa_qs_ins_has_p(ops, lbls):
    if (not pairp(ops)):
        return None
    elif (stringp(head(ops)) and al_truthy(xa_qs_lbl_in_p(head(ops), lbls))):
        return True
    else:
        return xa_qs_ins_has_p(tail(ops), lbls)

# Rewrite one function's final IR so every instruction touching a static quote slot first runs `call xa_qs_chk`,
# which leaves the flags and all registers intact.
def xa_qs_rewrite_ir(ir, lbls, acc):
    if (ir is None):
        return reverse(acc)
    else:
        ins = head(ir)
        hit = (xa_qs_ins_has_p(tail(ins), lbls) if pairp(ins) else None)
        return xa_qs_rewrite_ir(tail(ir), lbls, cons(ins, (cons([9, "xa_qs_chk"], acc) if al_truthy(hit) else acc)))

# Resolve non-pair, non-nil, non-small-fixnum atom `x` to `(list lbl tag qmod1 wide-m1 wide-rev1 nwide1)` for `xa-qs-hc-u`.
# local
def xa_qs_atom_info(x, qmod, wide_m, wide_rev, nwide):
    if f64p(x):
        pr = xa_cmod_add_quote(x, qmod)
        return [xa_obj_sym("xq_", head(pr), tail(pr)), 2, tail(pr), wide_m, wide_rev, nwide]
    elif numberp(x):
        if al_truthy(xa_fixnum_fits(x)):
            hit = wide_m.get(x)
            if (not (hit is None)):
                return [hit, 2, qmod, wide_m, wide_rev, nwide]
            else:
                lbl = xa_obj_sym("xqw_", nwide, qmod)
                return [lbl, 2, qmod, map_put(wide_m, x, lbl), cons(cons(lbl, (x * 8)), wide_rev), al_wrap((nwide + 1))]
        else:
            pr = xa_cmod_intern_big(str(x), qmod)
            return [xa_obj_sym("xbig_", head(pr), tail(pr)), 2, tail(pr), wide_m, wide_rev, nwide]
    elif stringp(x):
        if al_num_eq(al_len(x), 0):
            return ["rt_val_empty_str", 2, qmod, wide_m, wide_rev, nwide]
        else:
            pr = xa_cmod_intern_str(x, qmod)
            return [xa_obj_sym("xstr_", head(pr), tail(pr)), 4, tail(pr), wide_m, wide_rev, nwide]
    else:
        low = string_downcase(str(x))
        if al_equal(low, "t"):
            return ["rt_val_t", 2, qmod, wide_m, wide_rev, nwide]
        else:
            pr = xa_cmod_intern_sym(low, qmod)
            return [xa_obj_sym("xsym_", head(pr), tail(pr)), 2, tail(pr), wide_m, wide_rev, nwide]

# Little-endian 8-byte image word for wide fixnum `w` (may exceed fixnum range, split into two 32-bit halves).
def xa_qs_word_bytes(w):
    if ((w >= -1152921504606846976) and (w <= 1152921504606846975)):
        return bytes_u64(w)
    else:
        lo = (w % 4294967296)
        hi = (al_div((w - lo), 4294967296) % 4294967296)
        return bytes_concat([bytes_u32(lo), bytes_u32(hi)])

# Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`.
# local
def xa_qs_push_cell(car_w, cdr_w, acc):
    if (cdr_w < 268435456):
        return cons(bytes_u64((car_w | al_wrap((cdr_w << 32)))), acc)
    else:
        return cons(bytes_u32(cdr_w), cons(bytes_u32(car_w), acc))

# Fused in-place `!map`/`!vec` bottom-up DAG hash-conser for static quotes using unique `(vec)` sentinel `mark`
# (collision-free since `xa-qs-static-p` rejects vectors), eliminating per-pair vector/HAMT copies and tag conses.
# local
# !unique: src_m: !map, hc_f: !map, hc_s: !map, misc: !vec
def xa_qs_hc_u(sq, roots_rev, qid, stk, w_stk, mark, src_m: dict[Any, Any], hc_f: dict[Any, Any], hc_s: dict[Any, Any], misc: list[Any], bytes_rev, ncells: int):
    if (stk is None):
        roots1 = cons(cons(qid, (head(w_stk) >> 3)), roots_rev)
        if (sq is None):
            return [
                reverse(roots1),
                [
                    al_at(misc, 0),
                    src_m,
                    al_at(misc, 1),
                    al_at(misc, 2),
                    al_at(misc, 3),
                    al_at(misc, 4),
                    al_at(misc, 5),
                    hc_f,
                    hc_s,
                    bytes_rev,
                    ncells
                ]
            ]
        else:
            ent = head(sq)
            return xa_qs_hc_u(tail(sq), roots1, head(ent), [tail(ent)], None, mark, src_m, hc_f, hc_s, misc, bytes_rev, ncells)
    else:
        top = head(stk)
        rem = tail(stk)
        if al_eq(top, mark):
            cdr_w = head(w_stk)
            w1 = tail(w_stk)
            car_w = head(w1)
            w2 = tail(w1)
            fast_p = (al_bool((car_w < 1073741824)) and al_bool((cdr_w < 1073741824)))
            k = ((al_wrap((car_w << 30)) | cdr_w) if al_truthy(fast_p) else ((car_w * 4294967296) + cdr_w))
            hit = (hc_f.get(k) if al_truthy(fast_p) else hc_s.get(k))
            if (not (hit is None)):
                return xa_qs_hc_u(sq, roots_rev, qid, rem, cons((al_wrap((hit << 3)) | 1), w2), mark, src_m, hc_f, hc_s, misc, bytes_rev, ncells)
            else:
                _chk = (raise_err("xa-qs-intern-pair: DAG cell index overflow") if (ncells >= 536870912) else None)
                return xa_qs_hc_u(sq, roots_rev, qid, rem, cons((al_wrap((ncells << 3)) | 1), w2), mark, src_m, (map_put(hc_f, k, ncells) if al_truthy(fast_p) else hc_f), (hc_s if al_truthy(fast_p) else map_put(hc_s, k, ncells)), misc, xa_qs_push_cell(car_w, cdr_w, bytes_rev), al_wrap((ncells + 1)))
        elif pairp(top):
            return xa_qs_hc_u(sq, roots_rev, qid, cons(head(top), cons(tail(top), cons(mark, rem))), w_stk, mark, src_m, hc_f, hc_s, misc, bytes_rev, ncells)
        elif (top is None):
            return xa_qs_hc_u(sq, roots_rev, qid, rem, cons(7, w_stk), mark, src_m, hc_f, hc_s, misc, bytes_rev, ncells)
        elif (numberp(top) and (not f64p(top)) and (top >= -268435456) and (top <= 268435455)):
            w0 = al_wrap((top * 8))
            return xa_qs_hc_u(sq, roots_rev, qid, rem, cons(((w0 + 4294967296) if (w0 < 0) else w0), w_stk), mark, src_m, hc_f, hc_s, misc, bytes_rev, ncells)
        else:
            info = xa_qs_atom_info(top, al_at(misc, 0), al_at(misc, 3), al_at(misc, 4), al_at(misc, 5))
            lbl = nth(0, info)
            tag = nth(1, info)
            m1: list[Any] = vec_set(
                vec_set(vec_set(vec_set(misc, 0, nth(2, info)), 3, nth(3, info)), 4, nth(4, info)),
                5,
                nth(5, info)
            )  # !unique
            hit = src_m.get(lbl)
            if (not (hit is None)):
                return xa_qs_hc_u(sq, roots_rev, qid, rem, cons((al_wrap((hit << 3)) | tag), w_stk), mark, src_m, hc_f, hc_s, m1, bytes_rev, ncells)
            else:
                idx = al_at(m1, 2)
                _chk = (raise_err("xa-qs-src-word: source table index overflow") if (idx >= 536870912) else None)
                m2: list[Any] = vec_set(vec_set(m1, 1, cons(lbl, al_at(m1, 1))), 2, al_wrap((idx + 1)))  # !unique
                return xa_qs_hc_u(sq, roots_rev, qid, rem, cons((al_wrap((idx << 3)) | tag), w_stk), mark, map_put(src_m, lbl, idx), hc_f, hc_s, m2, bytes_rev, ncells)

# Hash-cons every static quote of `sq` (`(qid . datum)` entries) into one shared DAG; returns `#(roots-fwd st)`.
def xa_qs_images_loop(sq, roots_rev, st):
    if (sq is None):
        return [reverse(roots_rev), st]
    else:
        ent = head(sq)
        s1 = al_at(st, 1)
        s7 = al_at(st, 7)
        s8 = al_at(st, 8)
        src_m: dict[Any, Any] = ({} if al_num_eq(al_len(s1), 0) else xa_air_copy_to_umap(map_keys(s1), s1, {}))  # !unique
        hc_f: dict[Any, Any] = ({} if al_num_eq(al_len(s7), 0) else xa_air_copy_to_umap(map_keys(s7), s7, {}))  # !unique
        hc_s: dict[Any, Any] = ({} if al_num_eq(al_len(s8), 0) else xa_air_copy_to_umap(map_keys(s8), s8, {}))  # !unique
        misc: list[Any] = [al_at(st, 0), al_at(st, 2), al_at(st, 3), al_at(st, 4), al_at(st, 5), al_at(st, 6)]  # !unique
        return xa_qs_hc_u(tail(sq), roots_rev, head(ent), [tail(ent)], None, [], src_m, hc_f, hc_s, misc, al_at(st, 9), al_at(st, 10))

# Static quote entries of the emission-ordered quote list `rquos`, kept in order.
def xa_qs_static_quos(rquos, acc):
    if (rquos is None):
        return reverse(acc)
    elif al_truthy(xa_qs_static_p(tail(head(rquos)))):
        return xa_qs_static_quos(tail(rquos), cons(head(rquos), acc))
    else:
        return xa_qs_static_quos(tail(rquos), acc)

# Build a map of static quote IDs for O(1) filtering in `xa-qs-eager-quos`.
def xa_qs_qid_set(sq, m):
    if (sq is None):
        return m
    else:
        return xa_qs_qid_set(tail(sq), map_put(m, head(head(sq)), True))

# The emission-ordered quote list `rquos` without the static entries in `sq-m`: the quotes `xa_init_program` builds.
def xa_qs_eager_quos(rquos, sq_m, acc):
    if (rquos is None):
        return reverse(acc)
    elif (head(head(rquos)) in sq_m):
        return xa_qs_eager_quos(tail(rquos), sq_m, acc)
    else:
        return xa_qs_eager_quos(tail(rquos), sq_m, cons(head(rquos), acc))

# Prepend wide-fixnum 8-byte data slots onto reversed data accumulator `acc`.
# local
def xa_qs_wide_items(ws, acc):
    if (ws is None):
        return acc
    else:
        w = head(ws)
        return xa_qs_wide_items(tail(ws), cons([48, xa_qs_word_bytes(tail(w))], cons([0, head(w)], acc)))

# Prepend `(root-byte-off+1, &xq_<qid>)` pairs for each static quote onto reversed data accumulator `acc`.
# local
def xa_qs_root_items(roots, mod, acc):
    if (roots is None):
        return acc
    else:
        r = head(roots)
        return xa_qs_root_items(tail(roots), mod, cons([47, xa_obj_sym("xq_", head(r), mod)], cons([46, al_wrap((al_wrap((tail(r) * 24)) + 1))], acc)))

# Prepend the source table entries (labels in index order) onto `acc`.
def xa_qs_src_items(lbls, acc):
    if (lbls is None):
        return acc
    else:
        return xa_qs_src_items(tail(lbls), cons([47, head(lbls)], acc))

# User-data records for the compact global DAG (`xa_qs_state`, wide fixnums, `xa_qs_src`, `xa_qs_roots`, `xqp_all`)
# followed by the 16-aligned `.bss` target buffer `xa_qs_cells` (moved to NOBITS by `xa-rt-bss-split`).
def xa_qs_data(roots, wide_rev, srcs, packed_bytes, ncells, mod):
    bss_bytes = (al_wrap((al_wrap((ncells * 24)) + 15)) & -16)
    return reverse(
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
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        (
                                                                            lambda __th_9:
                                                                                (lambda __th_10: cons([49, bss_bytes], __th_10))(cons([0, "xa_qs_cells"], __th_9))
                                                                        )(cons([51], __th_8))
                                                                )(cons([48, packed_bytes], __th_7))
                                                        )(cons([0, "xqp_all"], __th_6))
                                                )(xa_qs_root_items(roots, mod, __th_5))
                                        )(cons([0, "xa_qs_roots"], __th_4))
                                )(xa_qs_src_items(srcs, __th_3))
                        )(cons([0, "xa_qs_src"], __th_2))
                )(xa_qs_wide_items(reverse(wide_rev), __th_1))
        )([
                [46, bss_bytes],
                [46, xa_list_len(roots)],
                [46, ncells],
                [46, 0],
                [46, 0],
                [46, 0],
                [0, "xa_qs_state"],
                [50]
            ])
    )

# Append one field unpack of `xa_qs_fix`: load u32 `[rdi+src-off]`, decode tag 1 (DAG cell), 2 (source slot),
# 4 (static string), or sign-extended small fixnum / nil (7), and store the 64-bit value at `[rdx+dst-off]`.
def xa_qs_fix_field_ir(src_off, dst_off, sfx, acc):
    la = (".Lxa_qs_fa" + sfx)
    lb = (".Lxa_qs_fb" + sfx)
    lc = (".Lxa_qs_fc" + sfx)
    le = (".Lxa_qs_fe" + sfx)
    return xa_asm(
        acc,
        mov_rm32(0, 7, src_off),
        mov_rr(9, 0),
        and_ri(9, 7),
        cmp_ri(9, 1),
        jcc("ne", la),
        shr_ri(0, 3),
        imul_rri(0, 0, 24),
        add_rr(0, 6),
        add_ri(0, 1),
        jmp(le),
        label(la),
        cmp_ri(9, 2),
        jcc("ne", lb),
        shr_ri(0, 3),
        mov_rx64(0, 8, 0),
        mov_rm(0, 0, 0),
        jmp(le),
        label(lb),
        cmp_ri(9, 4),
        jcc("ne", lc),
        shr_ri(0, 3),
        mov_rx64(0, 8, 0),
        add_ri(0, 2),
        jmp(le),
        label(lc),
        shl_ri(0, 32),
        sar_ri(0, 32),
        label(le),
        mov_mr(2, dst_off, 0)
    )

# Raw `xa_qs_chk` / `xa_qs_fix` routines (forward IR). `xa_qs_chk` returns immediately when `[xa_qs_state]` is set;
# otherwise it takes the spin lock at `[xa_qs_state+8]`, optionally kicks `rt_w2s_qs_pf_kick` on `xa_qs_cells`,
# runs `xa_qs_fix` to unpack `xqp_all` into `.bss` `xa_qs_cells` and populate all `xq_*` root slots, publishes the
# flag and unlocks while preserving flags and every register.
def xa_qs_routines_ir():
    pushfq = bytes_byte(156)
    popfq = bytes_byte(157)
    a0 = xa_asm(
        None,
        label("xa_qs_chk"),
        ascii(pushfq),
        push(0),
        mov_rrip(0, "xa_qs_state"),
        test_rr(0, 0),
        jcc("e", ".Lxa_qs_slow"),
        pop(0),
        ascii(popfq),
        ret(),
        label(".Lxa_qs_slow"),
        push(3),
        push(1),
        push(2),
        push(6),
        push(7),
        push(8),
        push(9),
        push(10),
        push(11),
        lea_rip(3, "xa_qs_state"),
        mov_rm(0, 3, 16),
        cmp_ri(0, 1),
        jcc("ne", ".Lxa_qs_retry"),
        mov_rgs(0, 224),
        push(0),
        mov_rr(3, 4),
        and_ri(4, -16),
        lea_rip(7, "xa_qs_state"),
        add_ri(7, 16),
        lea_rip(6, "xa_qs_cells"),
        mov_rm(2, 7, 24),
        add_rr(2, 6),
        call("rt_w2s_qs_pf_kick"),
        mov_rr(4, 3),
        pop(0),
        mov_gsr(224, 0),
        lea_rip(3, "xa_qs_state"),
        label(".Lxa_qs_retry"),
        mov_rm(0, 3, 0),
        test_rr(0, 0),
        jcc("ne", ".Lxa_qs_out"),
        mov_ri(0, 0),
        mov_ri(1, 1),
        lock_cmpxchg_mr(3, 8, 1),
        jcc("ne", ".Lxa_qs_spin"),
        mov_rm(0, 3, 0),
        test_rr(0, 0),
        jcc("ne", ".Lxa_qs_unlock"),
        call("xa_qs_fix"),
        mov_ri(0, 1),
        mov_mr(3, 0, 0),
        label(".Lxa_qs_unlock"),
        mov_ri(0, 0),
        mov_mr(3, 8, 0),
        jmp(".Lxa_qs_out"),
        label(".Lxa_qs_spin"),
        pause(),
        jmp(".Lxa_qs_retry"),
        label(".Lxa_qs_out"),
        pop(11),
        pop(10),
        pop(9),
        pop(8),
        pop(7),
        pop(6),
        pop(2),
        pop(1),
        pop(3),
        pop(0),
        ascii(popfq),
        ret()
    )
    return xa_qs_fix_ir(a0)

# Append leaf `xa_qs_fix` IR onto reversed accumulator `a0` and return the combined forward IR list.
# Unpacks `xqp_all` into `.bss` `xa_qs_cells` and populates `xa_qs_roots` without touching `rsp`/`rbp`/XMM.
def xa_qs_fix_ir(a0):
    a1 = xa_asm(
        a0,
        label("xa_qs_fix"),
        lea_rip(6, "xa_qs_cells"),
        mov_rr(2, 6),
        lea_rip(7, "xqp_all"),
        mov_rm(1, 3, 24),
        lea_rip(8, "xa_qs_src"),
        mov_ri(11, 6152),
        label(".Lxa_qs_cell"),
        test_rr(1, 1),
        jcc("e", ".Lxa_qs_roots"),
        mov_mr(2, 0, 11)
    )
    a2 = xa_qs_fix_field_ir(4, 16, "d", xa_qs_fix_field_ir(0, 8, "a", a1))
    return reverse(
        xa_asm(
            a2,
            add_ri(7, 8),
            add_ri(2, 24),
            sub_ri(1, 1),
            jmp(".Lxa_qs_cell"),
            label(".Lxa_qs_roots"),
            lea_rip(7, "xa_qs_roots"),
            mov_rm(1, 3, 32),
            label(".Lxa_qs_rloop"),
            test_rr(1, 1),
            jcc("e", ".Lxa_qs_done"),
            mov_rm(0, 7, 0),
            add_rr(0, 6),
            mov_rm(9, 7, 8),
            mov_mr(9, 0, 0),
            add_ri(7, 16),
            sub_ri(1, 1),
            jmp(".Lxa_qs_rloop"),
            label(".Lxa_qs_done"),
            ret()
        )
    )

# Startup IR run first in `xa_init_program` when the global DAG has 64Ki+ cells: it calls `rt_w2s_qs_prefault`
# over the `.bss` cell buffer `[xa_qs_cells, xa_qs_cells + bss_bytes)`.
def xa_qs_prefault_ir():
    return reverse(
        xa_asm(
            None,
            lea_rip(7, "xa_qs_state"),
            add_ri(7, 16),
            lea_rip(6, "xa_qs_cells"),
            mov_rm(2, 7, 24),
            add_rr(2, 6),
            call("rt_w2s_qs_prefault")
        )
    )

# `xa-air-m4b-compile-init-program` for the par-fused M4b paths, whose workers rewrote every static quote slot load
# (`xa-qs-rewrite-ir`). Returns `((cmod . sst) . qs-data)`: static quotes are hash-consed into one compact global
# DAG unpacked lazily into `.bss` `xa_qs_cells`, while small quotes stay in `xa_init_program`.
def xa_air_m4b_compile_init_program_qs(cmod, top_fn, sst):
    qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None)
    sq = xa_qs_static_quos(reverse(xa_cmod_xcmquos(qmod0)), None)
    if (sq is None):
        return cons(xa_air_m4b_init_program_core(qmod0, reverse(xa_cmod_xcmquos(qmod0)), top_fn, sst, None), None)
    else:
        st0 = [qmod0, {}, None, 0, {}, None, 0, {}, {}, None, 0]
        ir = xa_qs_images_loop(sq, None, st0)
        st1 = al_at(ir, 1)
        qmod1 = al_at(st1, 0)
        ncells = al_at(st1, 10)
        pre_ir = (xa_qs_prefault_ir() if al_truthy(xa_qs_prefault_p(ncells)) else None)
        eager = xa_qs_eager_quos(reverse(xa_cmod_xcmquos(qmod1)), xa_qs_qid_set(sq, {}), None)
        ipr = xa_air_m4b_init_program_core(qmod1, eager, top_fn, sst, pre_ir)
        sst2 = xa_stream_add_ir(xa_qs_routines_ir(), 4194304, tail(ipr))
        packed = bytes_concat(reverse(al_at(st1, 9)))
        return cons(
            cons(head(ipr), sst2),
            xa_qs_data(al_at(ir, 0), al_at(st1, 5), reverse(al_at(st1, 2)), packed, ncells, qmod1)
        )

# Build pooled AOT data, then append the separately laid-out static quote images when present.
def xa_air_m4b_user_data_qs(mod, qsd):
    data = xa_build_user_data_pooled(mod)
    if (qsd is None):
        return data
    else:
        return xa_append_fast(data, qsd)

# Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
def xa_air_m4b_compile_init_program(cmod, top_fn, sst):
    qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None)
    return xa_air_m4b_init_program_core(qmod0, reverse(xa_cmod_xcmquos(qmod0)), top_fn, sst, None)

# Init program body over the code-reset module `qmod0`, building the emission-ordered quotes `rquos`; the forward
# IR `pre-ir` runs right after the prologue, before symbol interning.
def xa_air_m4b_init_program_core(qmod0, rquos, top_fn, sst, pre_ir):
    initregs = [3, 14, 15]
    ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None)
    if (xa_list_len(rquos) >= 16):
        pi = xa_init_preintern_quotes(rquos, 0, 0, 0, None, qmod0)
        maxs = nth(0, pi)
        totw = nth(1, pi)
        wquos = nth(2, pi)
        smod2 = nth(3, pi)
        nslots0 = (3 + maxs)
        nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
        objpfx = xa_cmod_xcmobjpfx(smod2)
        pbuf0 = xa_asm(None, label("xa_init_program"))
        pbuf1 = xa_rt_pro_with(nslots, 0, pbuf0)
        pbuf2 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, xa_rev_prepend(pre_ir, pbuf1))
        pbuf3 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, pbuf2)
        sst1 = xa_stream_add_ir(xa_peephole_for_mod(reverse(pbuf3), smod2), 4194304, sst)
        sst2 = xa_init_stream_par_quotes(wquos, rquos, totw, 0, xa_cmod_o2_p(smod2), smod2, 4194304, sst1)
        fbuf = xa_asm(None, call("rt_freeze_const_globals"))
        topcode = (None if (xa_cmod_xcmtops(smod2) is None) else xa_asm(None, call(("xfn_" + top_fn))))
        tpr = xa_emit_init_topcode(topcode, True, smod2, fbuf)
        smod2b = tail(tpr)
        tbuf = xa_rt_epi_onto(head(tpr))
        sst3 = xa_stream_add_ir(xa_peephole_for_mod(reverse(tbuf), smod2b), 4194304, sst2)
        smod3 = xa_cmod_upd(smod2b, _code, None)
        return cons(smod3, sst3)
    else:
        rq = xa_init_quotes_loop(rquos, ctx0, qmod0)
        ctx2 = head(rq)
        qmod1 = tail(rq)
        quocode = reverse(xa_cmod_xcmcode(qmod1))
        smod2 = xa_cmod_upd(qmod1, _code, None)
        objpfx = xa_cmod_xcmobjpfx(smod2)
        nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2))
        nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
        buf = xa_asm(None, label("xa_init_program"))
        buf_2 = xa_rt_pro_with(nslots, 0, buf)
        buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, xa_rev_prepend(pre_ir, buf_2))
        buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3)
        buf_5 = xa_rev_prepend(quocode, buf_4)
        buf_6 = xa_asm(buf_5, call("rt_freeze_const_globals"))
        topcode = (None if (xa_cmod_xcmtops(smod2) is None) else xa_asm(None, call(("xfn_" + top_fn))))
        tpr = xa_emit_init_topcode(topcode, True, smod2, buf_6)
        smod2b = tail(tpr)
        buf_7 = xa_rt_epi_onto(head(tpr))
        opt = xa_peephole_for_mod(reverse(buf_7), smod2b)
        sst2 = xa_stream_add_ir(opt, 4194304, sst)
        smod3 = xa_cmod_upd(smod2b, _code, None)
        return cons(smod3, sst2)

# Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
def xa_air_m4b_bclo_target_fns(refs, tbl, acc):
    if (refs is None):
        return acc
    else:
        hit = xa_sb_get(head(refs), tbl)
        if (hit is None):
            return xa_air_m4b_bclo_target_fns(tail(refs), tbl, acc)
        else:
            return xa_air_m4b_bclo_target_fns(tail(refs), tbl, cons(nth(0, tail(hit)), acc))

# Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
def xa_air_m4b_merge_bclos_loop(xs, seen, acc):
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        if (xa_sb_get(x, seen) is None):
            return xa_air_m4b_merge_bclos_loop(tail(xs), xa_sb_put(x, True, seen), cons(x, acc))
        else:
            return xa_air_m4b_merge_bclos_loop(tail(xs), seen, acc)

# Merge two builtin-closure reference lists without duplicates.
def xa_air_m4b_merge_bclos(a, b):
    return xa_air_m4b_merge_bclos_loop(xa_append_fast(a, b), {}, None)

# Runtime functions the fixed M4b trampolines, startup and CLI paths call in every static ELF, whatever the program.
def xa_air_m4b_static_rt_roots():
    return [
        "rt_gc_run",
        "rt_intern_buf",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_arity_clo",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth",
        "rt_fatal_str",
        "rt_b_vec",
        "rt_arena_unwind_to",
        "rt_arena_unwind_to_depth",
        "rt_sigaction_ign_pipe",
        "rt_init_main_stk",
        "rt_w1s_init_heap",
        "rt_freeze_const_globals",
        "rt_find_export",
        "rt_write_cstr",
        "rt_write_all",
        "rt_w1s_str_from_cstr",
        "rt_b_cons",
        "rt_b_reverse",
        "rt_prim_oob",
        "rt_sb_stack_err",
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_cli_env_telemetry",
        "rt_print_profile"
    ]

# Minimal startup roots for compact shaken static ELFs (`dd-p` adds `m4b_parse_cli_dashdash` deps when `cli-args` is live).
def xa_air_m4b_static_rt_roots_compact(dd_p):
    base = [
        "rt_intern_buf",
        "rt_freeze_const_globals",
        "rt_sigaction_ign_pipe",
        "rt_init_main_stk",
        "rt_w1s_init_heap",
        "rt_find_export",
        "rt_write_cstr",
        "rt_write_all",
        "rt_cli_env_telemetry",
        "rt_print_profile",
        "rt_fatal_str",
        "rt_call_clo"
    ]
    if al_truthy(dd_p):
        return cons("rt_w1s_str_from_cstr", cons("rt_b_cons", base))
    else:
        return base

# Runtime calls only the generic startup dispatcher emits; an exported xa-cli-main already owns argument handling.
def xa_air_m4b_generic_cli_roots():
    return [
        "rt_cstr_to_num",
        "rt_b_parse_lisp",
        "rt_cli_args_list",
        "rt_apply_list",
        "rt_w1s_str_from_cstr",
        "rt_b_cons",
        "rt_b_reverse",
        "rt_cli_file_arg",
        "rt_cli_aln_file_arg",
        "rt_cli_aln_manifest",
        "rt_cli_validate_flags",
        "rt_cli_run_repl",
        "rt_cli_run_comp_daemon",
        "rt_cli_emit_result"
    ]

# Check every exported function in `names` against `funs`: mode `'zero` requires arity == 0, `'repl` checks arity == 2 or -1.
# local
def xa_air_m4b_exports_arity_loop(names, cmod, funs, mode):
    if (names is None):
        return al_eq(mode, sym("zero"))
    else:
        nm = head(names)
        if (not al_truthy(xa_air_m4b_export_p(cmod, nm))):
            return xa_air_m4b_exports_arity_loop(tail(names), cmod, funs, mode)
        else:
            rec = xa_sb_get_val(nm, funs)
            ar = (nth(1, rec) if pairp(rec) else -1)
            if al_eq(mode, sym("zero")):
                if (numberp(ar) and al_num_eq(ar, 0)):
                    return xa_air_m4b_exports_arity_loop(tail(names), cmod, funs, mode)
                else:
                    return None
            elif (numberp(ar) and (al_num_eq(ar, 2) or al_num_eq(ar, -1))):
                return True
            else:
                return xa_air_m4b_exports_arity_loop(tail(names), cmod, funs, mode)

# True when every exported function in `cmod` has fixed arity 0 (so CLI argument flags cannot invoke any export).
def xa_air_m4b_exports_all_zero_p(cmod):
    return (
        xa_air_m4b_exports_arity_loop(xa_cmod_xcmfunord(cmod), cmod, xa_cmod_xcmfuns(cmod), sym("zero"))
        if (not (cmod is None))
        else None
    )

# True when at least one exported function in `cmod` can serve as a 2-arg `--repl-step` handler (arity 2 or variadic).
def xa_air_m4b_exports_has_repl_step_p(cmod):
    return (
        xa_air_m4b_exports_arity_loop(xa_cmod_xcmfunord(cmod), cmod, xa_cmod_xcmfuns(cmod), sym("repl"))
        if (not (cmod is None))
        else None
    )

# Compute the shaken x86-64 trampoline bitmask from `cli-main-p`, kept runtime set `rt-kept`, `u-refs`, and `bclo-refs0`.
def xa_air_m4b_tramp_mask_from_kept(cli_main_p, rt_kept, u_refs, bclo_refs0):
    m0 = (1 if al_truthy(cli_main_p) else 0)
    m1 = ((m0 | 2) if al_truthy(xa_sb_has_p("rt_gc_run", rt_kept)) else m0)
    try_p = al_or(
        xa_sb_has_p("rt_b_xa_try", rt_kept),
        lambda: al_or(
            xa_air_rt_refs_use_try_p(u_refs),
            lambda: al_or(
                xa_sb_has_p("rt_w2p_try_fresh_arena", rt_kept),
                lambda: xa_sb_has_p("rt_w2p_exec_future_inline_try", rt_kept)
            )
        )
    )
    catch_p = (
        al_or(
            xa_sb_has_p("rt_catch_barrier", rt_kept),
            lambda: al_or(
                xa_sb_has_p("rt_unwind_return", rt_kept),
                lambda: al_or(
                    xa_sb_has_p("rt_bad_ret", rt_kept),
                    lambda: al_or(
                        xa_sb_has_p("rt_w2p_call_clo_barrier", rt_kept),
                        lambda: al_or(
                            xa_air_rt_in_list_p("rt_catch_barrier", u_refs),
                            lambda: xa_air_rt_in_list_p("rt_unwind_return", u_refs)
                        )
                    )
                )
            )
        )
        if (not al_truthy(try_p))
        else None
    )
    m2 = ((m1 | 4) if al_truthy(try_p) else ((m1 | 1024) if al_truthy(catch_p) else m1))
    m3 = (
        (m2 | 8)
        if (al_truthy(xa_sb_has_p("rt_clone_thread", rt_kept)) or
            al_truthy(xa_sb_has_p("rt_pal_spawn_thread", rt_kept)) or
            al_truthy(xa_sb_has_p("rt_pal_thread_spawn", rt_kept)))
        else m2
    )
    m4 = (
        (m3 | 32)
        if (al_truthy(xa_sb_has_p("rt_tail_guard", rt_kept)) or
            al_truthy(xa_sb_has_p("rt_tail_guard_chk", rt_kept)) or
            al_truthy(xa_air_rt_in_list_p("rt_tail_guard", u_refs)))
        else m3
    )
    m5 = (
        (m4 | 64)
        if (al_truthy(xa_sb_has_p("rt_call_clo_vec", rt_kept)) or
            al_truthy(xa_sb_has_p("rt_b_apply", rt_kept)) or
            al_truthy(xa_sb_has_p("rt_w1s_apply", rt_kept)) or
            al_truthy(xa_sb_has_p("rt_apply_list", rt_kept)) or
            al_truthy(xa_sb_has_p("rt_apply_list_plain", rt_kept)) or
            al_truthy(xa_sb_has_p("rt_w2p_task_vec_entry", rt_kept)) or
            al_truthy(xa_sb_has_p("rt_call_clo_task_vec", rt_kept)))
        else m4
    )
    m6 = (
        (m5 | 128)
        if (al_truthy(xa_sb_has_p("rt_b_cli_args", rt_kept)) or
            al_truthy(xa_air_rt_in_list_p("rt_b_cli_args", u_refs)) or
            al_truthy(xa_air_rt_in_list_p("rt_clo_cli_args", bclo_refs0)))
        else m5
    )
    sblj_p = (
        try_p
        if al_truthy(try_p)
        else al_or(
            xa_sb_has_p("rt_fatal_str", rt_kept),
            lambda: al_or(
                xa_sb_has_p("rt_b_error", rt_kept),
                lambda: al_or(
                    xa_sb_has_p("rt_w2s_error_uncaught", rt_kept),
                    lambda: al_or(
                        xa_sb_has_p("rt_sb_longjmp", rt_kept),
                        lambda: al_or(
                            xa_sb_has_p("rt_jit_invoke_tramp", rt_kept),
                            lambda: xa_sb_has_p("rt_w2p_actor_catch", rt_kept)
                        )
                    )
                )
            )
        )
    )
    m7 = ((m6 | 256) if al_truthy(sblj_p) else m6)
    if (al_truthy(xa_sb_has_p("rt_crc32c_raw", rt_kept)) or
        al_truthy(xa_sb_has_p("rt_crc32c_hw", rt_kept))):
        return (m7 | 512)
    else:
        return m7

# Prove the startup lookup for export name `nm` succeeds using the exact export rules of `xa-build-user-data`.
def xa_air_m4b_export_p(cmod, nm):
    return (
        (
            (
                lambda exps:
                    (
                        al_bool((xa_sb_get_val(nm, xa_cmod_xcmlocals(cmod)) is None))
                        if (exps is None)
                        else xa_str_in_list_p(nm, exps)
                    )
            )(xa_cmod_xcmexports(cmod))
            if al_truthy(xa_str_in_list_p(nm, xa_cmod_xcmfunord(cmod)))
            else None
        )
        if al_truthy(xa_sb_has_p(nm, xa_cmod_xcmfuns(cmod)))
        else None
    )

# Prove the startup lookup succeeds using the same export rules as xa-build-user-data, not mere name presence.
def xa_air_m4b_main_export_p(cmod):
    return xa_air_m4b_export_p(cmod, "xa-cli-main")

# True when `cmod` exports both `--compile-daemon` hooks (`xa-daemon-prefix` and `xa-daemon-compile`).
def xa_air_m4b_daemon_export_p(cmod):
    return (
        xa_air_m4b_export_p(cmod, "xa-daemon-compile")
        if al_truthy(xa_air_m4b_export_p(cmod, "xa-daemon-prefix"))
        else None
    )

# Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
def xa_air_m4b_extra_roots_opts(cmod, bclo_refs, bclo_tbl, uses_jit_p):
    base = xa_air_m4b_static_rt_roots()
    r0a = (
        base
        if al_truthy(xa_air_m4b_main_export_p(cmod))
        else xa_rev_prepend(xa_air_m4b_generic_cli_roots(), base)
    )
    r0 = (
        cons("rt_sandbox_worker_main", cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", r0a)))
        if al_truthy(uses_jit_p)
        else r0a
    )
    __th_1 = (r0 if (xa_cmod_xcmbigord(cmod) is None) else cons("rt_cstr_to_num", r0))
    __th_2 = xa_air_rt_scan_quos_roots(xa_cmod_xcmquos(cmod), None, __th_1)
    return xa_air_m4b_bclo_target_fns(bclo_refs, bclo_tbl, __th_2)

# True when the shaken runtime retains any SHA-256 routine that calls `rt_sha256_blocks_shani`.
# local
def xa_rt_shani_needed_p(rt_names):
    return xa_air_m4b_rt_shani_needed_p(rt_names)

# Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
# `rt-names` is the name -> t membership map of the kept runtime routines.
def xa_air_m4b_nonjit_stubs_ir(rt_names):
    a0 = None
    a1 = (
        xa_asm(a0, label("rt_sandbox_worker_main"), mov_ri(7, 1), mov_ri(0, 231), syscall())
        if (xa_sb_has_p("rt_sandbox_worker_main", rt_names) is None)
        else a0
    )
    a2 = (
        xa_asm(a1, label("rt_w2s_jit_cli_exec"), mov_ri(7, 1), mov_ri(0, 231), syscall())
        if (not (al_truthy(xa_sb_has_p("rt_w2s_jit_cli_exec", rt_names)) or
            al_truthy(xa_sb_has_p("rt_aot_jit_cli_exec", rt_names))))
        else a1
    )
    a3 = (
        xa_asm(a2, label("rt_w2s_jit_cli_cleanup"), ret())
        if (xa_sb_has_p("rt_w2s_jit_cli_cleanup", rt_names) is None)
        else a2
    )
    base = reverse(xa_air_m4b_standalone_jit_stubs(xa_air_rt_standalone_jit_alts(), rt_names, a3))
    with_shani = (
        xa_append_fast(base, reverse(xa_air_m4b_tramp_shani_only_ir(None)))
        if al_truthy(xa_rt_shani_needed_p(rt_names))
        else base
    )
    with_aead = (
        xa_append_fast(with_shani, xa_rt_aead_x64_ir())
        if al_truthy(xa_rt_aead_needed_p(rt_names))
        else with_shani
    )
    with_ecc = (
        xa_append_fast(with_aead, xa_rt_ecc_x64_ir())
        if al_truthy(xa_rt_ecc_needed_p(rt_names))
        else with_aead
    )
    with_modexp = (
        xa_append_fast(with_ecc, xa_rt_modexp_x64_ir())
        if al_truthy(xa_rt_modexp_needed_p(rt_names))
        else with_ecc
    )
    if al_truthy(xa_rt_ffi_bmi2_needed_p(rt_names)):
        return xa_append_fast(with_modexp, xa_rt_ffi_bmi2_x64_ir())
    else:
        return with_modexp

# Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
def xa_air_m4b_jit_err_i64_stubs(i, acc):
    if (i > 15):
        return acc
    else:
        return xa_air_m4b_jit_err_i64_stubs((i + 1), xa_asm(acc, label(("rt_err_i64_r" + str(i))), jmp("rt_err_not_num")))

# Emit JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) and AEAD + ECC HW leaves for M4b.
def xa_air_m4b_jit_compat_ir():
    return xa_append_fast(
        reverse(
            xa_air_m4b_jit_err_i64_stubs(0, xa_asm(
                None,
                label("rt_bytes_notstr"),
                jmp("rt_err_not_str"),
                label("rt_f64_xmm0_to_int"),
                movq_rx(1, 0),
                shr_ri(1, 52),
                and_ri(1, 2047),
                cmp_ri(1, 2047),
                jcc("e", "rt_err_type"),
                cvttsd2si_rx(7, 0),
                mov_ri(1, 1),
                shl_ri(1, 63),
                cmp_rr(7, 1),
                jcc("ne", "rt_i64_to_val"),
                movq_rx(1, 0),
                mov_ri(2, 50144),
                shl_ri(2, 48),
                cmp_rr(1, 2),
                jcc("ne", "rt_err_type"),
                jmp("rt_i64_to_val")
            ))
        ),
        xa_append_fast(
            reverse(xa_air_m4b_tramp_shani_only_ir(None)),
            xa_append_fast(
                xa_rt_aead_x64_ir(),
                xa_append_fast(xa_rt_ecc_x64_ir(), xa_append_fast(xa_rt_modexp_x64_ir(), xa_rt_ffi_bmi2_x64_ir()))
            )
        )
    )

# Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
def xa_air_m4b_dedup_refs_loop(xs, seen, acc):
    if (xs is None):
        return cons(seen, acc)
    else:
        x = head(xs)
        if (stringp(x) and (xa_sb_get(x, seen) is None)):
            return xa_air_m4b_dedup_refs_loop(tail(xs), xa_sb_put(x, True, seen), cons(x, acc))
        else:
            return xa_air_m4b_dedup_refs_loop(tail(xs), seen, acc)

# Scan newly prepended prefix `[cur .. stop)` of a bclo accumulator for full-runtime references in O(delta).
# local
def xa_air_m4b_any_full_rt_until_p(cur, stop):
    if ((cur is None) or al_eq(cur, stop)):
        return None
    elif al_truthy(xa_air_m4b_full_runtime_ref_p(head(cur))):
        return True
    else:
        return xa_air_m4b_any_full_rt_until_p(tail(cur), stop)

# Lower one fused worker chunk `hfuncs` through H-opt -> H2L -> L-opt -> optional `--profile` fid tag,
# collecting runtime-shaker refs, builtin-closure refs, and JIT usage while returning `(list lfuncs jit bseen bacc rt-acc)`.
# local
def xa_air_m4b_par_fused_lower_loop(hfuncs, data_kinds, bclo_tbl, jit_p, bclo_seen, bclo_acc, rt_seen, rt_acc, pctx, kd_ctx, acc):
    if (hfuncs is None):
        return [reverse(acc), jit_p, bclo_seen, bclo_acc, rt_acc]
    else:
        it = head(hfuncs)
        afn3 = (
            xa_air_opt_l_fn_post(xa_air_opt_kd_apply_one(tail(it), kd_ctx))
            if al_eq(head(it), sym("ptw-l"))
            else xa_air_opt_l_fn(
                xa_air_opt_kd_apply_one(
                    xa_air_h2l_fn_with_data(xa_air_opt_h_fn_dk(it, data_kinds), data_kinds),
                    kd_ctx
                )
            )
        )
        afn4 = (afn3 if (pctx is None) else xa_air_attach_prof_fid_one(afn3, head(pctx), tail(pctx)))
        blks = xa_air_fn_blocks(afn3)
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
                xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
                lambda: al_or(
                    xa_air_m4b_any_full_runtime_ref_p(fn_refs),
                    lambda: xa_air_m4b_any_full_rt_until_p(nb_acc, bclo_acc)
                )
            )
        )
        rr = (
            cons(rt_seen, rt_acc)
            if al_truthy(jit1)
            else xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc)
        )
        return xa_air_m4b_par_fused_lower_loop(tail(hfuncs), data_kinds, bclo_tbl, jit1, nb_seen, nb_acc, head(rr), tail(rr), pctx, kd_ctx, cons(afn4, acc))

# Compile and stream already-lowered chunk `lfuncs` with chunk-wide GC and no-heap-regs facts.
# local
def xa_air_m4b_par_fused_be_loop(lfuncs, fn_lbl_map, data_map, mod, sst, sdefs, target, nogc_fns, nhr_ctx):
    if (lfuncs is None):
        return [mod, sst, sdefs]
    else:
        res = xa_be_x64_compile_fn_with_facts_nhr(
            head(lfuncs),
            fn_lbl_map,
            data_map,
            mod,
            None,
            None,
            target,
            None,
            nogc_fns,
            nhr_ctx
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_mod = nth(1, payload)
            opt0 = xa_peephole_o2(ir_list)
            qsl = xa_qs_new_lbls(xa_cmod_xcmquos(new_mod), xa_cmod_xcmquos(mod), new_mod, None)
            opt = (opt0 if (qsl is None) else xa_qs_rewrite_ir(opt0, qsl, None))
            streamed = xa_par_stream_fn(opt, sst, sdefs)
            nsst = head(streamed)
            nsdefs = tail(streamed)
            return xa_air_m4b_par_fused_be_loop(tail(lfuncs), fn_lbl_map, data_map, xa_par_reset_code(new_mod), nsst, nsdefs, target, nogc_fns, nhr_ctx)

# Streaming 1-pass fused M4b worker loop for large chunks (>32 fns): drops each AIR-L function immediately after
# codegen so nursery/GC pressure stays O(1), while still unlocking local no-heap-regs via a hoisted target descriptor.
# local
def xa_air_m4b_par_fused_stream_loop(hfuncs, data_kinds, fn_lbl_map, data_map, bclo_tbl, mod, sst, sdefs, target, nhr_ctx, jit_p, bclo_seen, bclo_acc, rt_seen, rt_acc, pctx, kd_ctx):
    if (hfuncs is None):
        return [mod, sst, sdefs, jit_p, bclo_seen, bclo_acc, rt_acc]
    else:
        it = head(hfuncs)
        afn3 = (
            xa_air_opt_l_fn_post(xa_air_opt_kd_apply_one(tail(it), kd_ctx))
            if al_eq(head(it), sym("ptw-l"))
            else xa_air_opt_l_fn(
                xa_air_opt_kd_apply_one(
                    xa_air_h2l_fn_with_data(xa_air_opt_h_fn_dk(it, data_kinds), data_kinds),
                    kd_ctx
                )
            )
        )
        afn4 = (afn3 if (pctx is None) else xa_air_attach_prof_fid_one(afn3, head(pctx), tail(pctx)))
        blks = xa_air_fn_blocks(afn3)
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
                xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
                lambda: al_or(
                    xa_air_m4b_any_full_runtime_ref_p(fn_refs),
                    lambda: xa_air_m4b_any_full_rt_until_p(nb_acc, bclo_acc)
                )
            )
        )
        rr = (
            cons(rt_seen, rt_acc)
            if al_truthy(jit1)
            else xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc)
        )
        res = xa_be_x64_compile_fn_with_facts_nhr(
            afn4,
            fn_lbl_map,
            data_map,
            mod,
            None,
            None,
            target,
            None,
            None,
            nhr_ctx
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_mod = nth(1, payload)
            opt0 = xa_peephole_o2(ir_list)
            qsl = xa_qs_new_lbls(xa_cmod_xcmquos(new_mod), xa_cmod_xcmquos(mod), new_mod, None)
            opt = (opt0 if (qsl is None) else xa_qs_rewrite_ir(opt0, qsl, None))
            streamed = xa_par_stream_fn(opt, sst, sdefs)
            nsst = head(streamed)
            nsdefs = tail(streamed)
            return xa_air_m4b_par_fused_stream_loop(tail(hfuncs), data_kinds, fn_lbl_map, data_map, bclo_tbl, xa_par_reset_code(new_mod), nsst, nsdefs, target, nhr_ctx, jit1, nb_seen, nb_acc, head(rr), tail(rr), pctx, kd_ctx)

# Fused M4b worker inner loop: uses 2-pass chunk-wide nogc/no-heap-regs GFP for small chunks (<=32 fns) and
# 1-pass zero-retention streaming with hoisted local no-heap-regs for large chunks.
def xa_air_m4b_par_fused_chunk_loop(hfuncs, data_kinds, fn_lbl_map, data_map, bclo_tbl, mod, sst, sdefs, target, jit_p, bclo_seen, bclo_acc, rt_seen, rt_acc, pctx, kd_ctx):
    if (xa_list_len(hfuncs) > 32):
        return xa_air_m4b_par_fused_stream_loop(hfuncs, data_kinds, fn_lbl_map, data_map, bclo_tbl, mod, sst, sdefs, target, cons(sym("local"), xa_air_ra_target_x64_for_nhr(target)), jit_p, bclo_seen, bclo_acc, rt_seen, rt_acc, pctx, kd_ctx)
    else:
        lr = xa_air_m4b_par_fused_lower_loop(hfuncs, data_kinds, bclo_tbl, jit_p, bclo_seen, bclo_acc, rt_seen, rt_acc, pctx, kd_ctx, None)
        lfuncs = nth(0, lr)
        nogc_fns = xa_be_x64_compute_nogc_fns(lfuncs)
        nhr_ctx = xa_be_x64_mk_nhr_ctx(lfuncs, target)
        br = xa_air_m4b_par_fused_be_loop(lfuncs, fn_lbl_map, data_map, mod, sst, sdefs, target, nogc_fns, nhr_ctx)
        return [nth(0, br), nth(1, br), nth(2, br), nth(1, lr), nth(2, lr), nth(3, lr), nth(4, lr)]

# Whether source-level instrumentation requires preserving M4b calls as written.
def xa_air_m4b_no_inline_p(cmod, prof):
    return (prof if al_truthy(prof) else al_or(xa_cmod_trace_fn(cmod), lambda: xa_cmod_contracts_p(cmod)))

# Find private inlinees using the -O2 inliner's 95-node AST screen, without admitting a self-recursive peel.
def xa_air_m4b_inline_candidates(names, funs, counts, utbl, acc):
    if (names is None):
        return acc
    else:
        name = head(names)
        count = xa_o2_cc_get(name, counts)
        rec = xa_sb_get_val(name, funs)
        body = nth(3, rec)
        uniq = tail(xa_uq_utbl_get(name, utbl))
        cost = (
            xa_o2_inline_ast_loop(body, name, funs, 0, 0, 0)
            if ((count > 0) and
                (count <= 3) and
                (nth(1, rec) <= 6) and
                pairp(body) and
                (tail(body) is None) and
                (uniq is None))
            else None
        )
        return xa_air_m4b_inline_candidates(tail(names), funs, counts, utbl, (
            map_put(acc, name, count)
            if (al_truthy(cost) and al_num_eq(nth(1, cost), 0) and (al_num_eq(count, 1) or (head(cost) <= 35)))
            else acc
        ))

# Thin inlinee screen over every definition the private screen did not pick: called at least once, non-recursive, at
# most 8 parameters, none unique, and a single-form body of at most 16 AST nodes (accessor-style getters and the thin
# wrappers a module exports over its private kernels). Maps a private name to 0 and any other name to -1; the lowered
# body must still fit the thin AIR budget (`xa-air-m4b-thin-fits-p`).
# local
def xa_air_m4b_inline_thin_cands(names, funs, counts, utbl, privs, acc):
    if (names is None):
        return acc
    else:
        name = head(names)
        rec = xa_sb_get_val(name, funs)
        body = nth(3, rec)
        cost = (
            xa_o2_inline_ast_loop(body, name, funs, 0, 0, 0)
            if ((not (name in acc)) and
                (xa_o2_cc_get(name, counts) > 0) and
                numberp(nth(1, rec)) and
                (nth(1, rec) <= 8) and
                pairp(body) and
                (tail(body) is None) and
                (tail(xa_uq_utbl_get(name, utbl)) is None))
            else None
        )
        return xa_air_m4b_inline_thin_cands(tail(names), funs, counts, utbl, privs, (
            map_put(acc, name, (0 if al_truthy(xa_sb_has_p(name, privs)) else -1))
            if (al_truthy(cost) and
                al_num_eq(nth(1, cost), 0) and
                (head(cost) <= (28 if al_truthy(xa_sb_has_p(name, privs)) else 16)))
            else acc
        ))

# Reuse the -O2 inliner's call-site cost estimate for private callees (count >= 1) and add the thin screen's entries
# (0 for private, -1 for exported names). Dead-definition removal separately proves there are no references.
def xa_air_m4b_inline_plan(cmod):
    locals = xa_cmod_xcmlocals(cmod)
    names = xa_cmod_xcmfunord(cmod)
    exports = xa_build_name_set(xa_cmod_xcmexports(cmod), None)
    private = xa_air_m4b_inline_private(names, locals, exports, None)
    funs = xa_cmod_xcmfuns(cmod)
    utbl = xa_cmod_utbl(cmod)
    counts = xa_o2_cc_defuns(names, funs, xa_o2_cc_scan(xa_cmod_xcmtops(cmod), "", funs, {}))
    return xa_air_m4b_inline_thin_cands(names, funs, counts, utbl, xa_build_name_set(private, None), ({} if (private is None) else xa_air_m4b_inline_candidates(private, funs, counts, utbl, {})))

# Collect only private definitions which are not named in an explicit export list.
def xa_air_m4b_inline_private(names, locals, exports, acc):
    if (names is None):
        return reverse(acc)
    else:
        name = head(names)
        return xa_air_m4b_inline_private(tail(names), locals, exports, (
            cons(name, acc)
            if (al_truthy(xa_sb_get_val(name, locals)) and (not al_truthy(xa_sb_has_p(name, exports))))
            else acc
        ))

# Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
def xa_air_m4b_inline_safe_insts(insts, i, n, vt, kinds):
    if (i >= n):
        return True
    else:
        ins = al_at(insts, i)
        op = xa_air_inst_op(ins)
        return (
            (
                (
                    (
                        (
                            xa_air_m4b_inline_safe_insts(insts, al_wrap((i + 1)), n, vt, kinds)
                            if al_truthy(xa_air_m4b_inline_data_ok_p(xa_air_inst_args(ins), kinds))
                            else None
                        )
                        if (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), vt)))
                        else None
                    )
                    if (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique")))
                    else None
                )
                if (not al_truthy(xa_air_v_is_consuming_p(ins)))
                else None
            )
            if (not (al_equal(op, "h.catch.enter") or
                al_equal(op, "h.catch.exit") or
                al_equal(op, "h.arena.enter") or
                al_equal(op, "h.arena.exit") or
                al_equal(op, "h.clo.new") or
                al_equal(op, "h.case") or
                al_equal(op, "call.clo") or
                al_equal(op, "h.mv.call") or
                (al_equal(op, "call.rt") and
                    al_truthy(xa_air_v_fbip_rt_p(xa_air_v_callee_name(xa_air_inst_args(ins)))))))
            else None
        )

# `xa-air-opt-h-inline-data-ok-p` that also admits a boxed `f64` literal (immutable shared data, as the single M4b data
# list makes every label module-wide), so an `f64` kernel comparing against `0.0` stays inlinable.
# local
def xa_air_m4b_inline_data_ok_p(args, kinds):
    if (args is None):
        return True
    elif (al_eq(xa_air_v_op_tag(head(args)), sym("imm-data")) and
        al_equal(kinds.get(str(xa_air_v_op_arg1(head(args)))), "f64")):
        return xa_air_m4b_inline_data_ok_p(tail(args), kinds)
    elif al_truthy(xa_air_opt_h_inline_data_ok_p([head(args)], kinds)):
        return xa_air_m4b_inline_data_ok_p(tail(args), kinds)
    else:
        return None

# Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
def xa_air_m4b_inline_returning_block(blk, sigs, nrets, rets, used, next):
    term = xa_air_blk_term(blk)
    args = xa_air_term_args(term)
    op = xa_air_term_op(term)
    sig = (xa_sb_get_val(xa_air_v_callee_name(args), sigs) if al_equal(op, "tailcall") else None)
    tret = (
        tail(nth(5, sig))
        if (al_truthy(sig) and (xa_list_len(sig) > 5) and pairp(nth(5, sig)))
        else "val"
    )
    if (not al_truthy(xa_air_v_tailcall_op_p(op))):
        return cons(blk, next)
    elif (al_truthy(sig) and
        (xa_air_term_attrs(term) is None) and
        al_num_eq(nth(1, sig), nrets) and
        ((al_num_eq(nrets, 1) and al_equal(tret, head(rets))) or
            ((nrets > 1) and al_truthy(nth(4, sig))))):
        fr = xa_air_m4b_inline_results(rets, used, next, None)
        dsts = head(fr)
        c = xa_air_mk_inst(
            dsts,
            "call",
            args,
            xa_air_m4b_inline_call_facts(sig, nrets, tret),
            xa_air_term_src(term),
            ([["mv-exact", True]] if (nrets > 1) else None)
        )
        insts = xa_air_blk_insts(blk)
        ni = xa_air_list_to_vec(reverse(cons(c, xa_air_opt_vec_to_rev_list(insts, 0, al_len(insts), None))))
        ret = xa_air_mk_term("ret", xa_air_m4b_inline_result_ops(dsts, None), xa_air_term_src(term), None)
        return cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ni,
                ret,
                xa_air_blk_attrs(blk)
            ),
            tail(fr)
        )
    else:
        return None

# The fact a normalized single-value `val` tail call's result carries: the one its target's single return guard proves
# (as `xa-air-l-emit-call1` gives every direct call), so a join of an inlined chain keeps the result's `f64` kind.
# local
def xa_air_m4b_inline_call_facts(sig, nrets, tret):
    rg = (nth(3, sig) if (al_num_eq(nrets, 1) and al_equal(tret, "val")) else None)
    f = (xa_air_l_retguard_fact(head(rg)) if (pairp(rg) and (tail(rg) is None)) else None)
    if (f is None):
        return None
    else:
        return [f]

# Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
def xa_air_m4b_inline_results(rets, used, next, acc):
    if (rets is None):
        return cons(reverse(acc), next)
    else:
        fr = xa_air_opt_fresh_var("inlret", next, used)
        return xa_air_m4b_inline_results(tail(rets), used, tail(fr), cons([head(fr), head(rets)], acc))

# Project SSA variables from a fixed-width result list.
def xa_air_m4b_inline_result_ops(dsts, acc):
    if (dsts is None):
        return reverse(acc)
    else:
        return xa_air_m4b_inline_result_ops(tail(dsts), cons([sym("var"), head(head(dsts))], acc))

# Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
def xa_air_m4b_inline_callee_blocks(blocks, i, n, vt, kinds, sigs, nrets, rets, next, acc):
    if (i >= n):
        return reverse(acc)
    else:
        blk = al_at(blocks, i)
        ins = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        op = xa_air_term_op(term)
        if ((not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) and
            al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(blk), vt)) and
            al_truthy(xa_air_m4b_inline_safe_insts(ins, 0, al_len(ins), vt, kinds)) and
            al_truthy((
                (
                    al_bool((xa_air_term_attrs(term) is None)) and
                    al_bool(al_num_eq(xa_list_len(xa_air_term_args(term)), nrets))
                )
                if al_equal(op, "ret")
                else (
                    True
                    if al_equal(op, "jump")
                    else (
                        True
                        if al_equal(op, "br")
                        else (
                            True
                            if al_equal(op, "switch")
                            else (True if al_equal(op, "trap") else xa_air_v_tailcall_op_p(op))
                        )
                    )
                )
            ))):
            r = xa_air_m4b_inline_returning_block(blk, sigs, nrets, rets, vt, next)
            if al_truthy(r):
                return xa_air_m4b_inline_callee_blocks(blocks, al_wrap((i + 1)), n, vt, kinds, sigs, nrets, rets, tail(r), cons(head(r), acc))
            else:
                return None
        else:
            return None

# Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks. A callee
# must also pass xa-air-m4b-inline-capfree-p (`fmap` maps names to functions), so a clone never moves a capability.
def xa_air_m4b_inline_air_candidates(fns, plan, sigs, kinds, fmap, acc):
    if (fns is None):
        return acc
    else:
        fn = head(fns)
        name = xa_air_fn_name(fn)
        sig = (xa_sb_get_val(name, sigs) if (name in plan) else None)
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        rets = xa_air_fn_rets(fn)
        nrets = (nth(1, sig) if al_truthy(sig) else 0)
        new = (
            xa_air_m4b_inline_callee_blocks(blocks, 0, nb, xa_air_fn_valtbl(fn), kinds, sigs, nrets, rets, 0, None)
            if (al_truthy(sig) and
                (nrets > 0) and
                al_num_eq(xa_list_len(rets), nrets) and
                (al_num_eq(nrets, 1) or al_truthy(nth(4, sig))) and
                (nb <= 16) and
                al_num_eq(xa_air_fn_caps(fn), 0) and
                (not al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(fn))) and
                al_truthy(xa_air_opt_h_inline_acyclic_p(blocks, xa_air_fn_blkidx(fn))) and
                al_truthy(xa_air_m4b_inline_capfree_p(fn, fmap)))
            else None
        )
        return xa_air_m4b_inline_air_candidates(tail(fns), plan, sigs, kinds, fmap, (
            map_put(acc, name, xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(new)))
            if al_truthy(new)
            else acc
        ))

# True when `fn` is pure under an empty capability grant: the AIR verifier's capability walk (xa-air-v-caps-eff-blks,
# zero caps, unprivileged) finds no `(cap ...)` / `(caps ...)` attribute, privileged op, unproven-pure dynamic call or
# call of a function holding a capability (`fmap` maps names to functions). Inlining such a body into any caller,
# under any `--caps` grant, adds no capability use to it.
# local
def xa_air_m4b_inline_capfree_p(fn, fmap):
    bs = xa_air_fn_blocks(fn)
    return al_bool((tail(xa_air_v_caps_eff_blks(bs, 0, al_len(bs), None, 0, fmap, xa_air_fn_name(fn), 0, None)) is None))

# The inline plan `acc` with the raw worker of each dual-entry function among `names` (the xa-air-l-dual-target of its
# signature in `sigs`) given its wrapper's plan entry: every direct call of the function enters the worker, so the
# inliner takes the worker there, and a call site it skips still passes `f64` arguments unboxed.
# local
def xa_air_m4b_inline_plan_duals(names, sigs, acc):
    if (names is None):
        return acc
    else:
        w = xa_air_l_dual_target(xa_sb_get_val(head(names), sigs))
        return xa_air_m4b_inline_plan_duals(tail(names), sigs, (map_put(acc, w, acc.get(head(names))) if stringp(w) else acc))

# Thin AIR budget: a normalized private `def-` inlinee of at most 20 instructions over at most 10 blocks (or an
# exported cross-module thin callee of at most 8 instructions over at most 8 blocks).
# local
def xa_air_m4b_thin_fits_p(fn, priv_p):
    blocks = xa_air_fn_blocks(fn)
    return (
        al_bool((al_len(blocks) <= (10 if al_truthy(priv_p) else 8))) and
        al_bool((xa_air_opt_h_inline_count_insts_blks(blocks, 0, al_len(blocks), 0) <= (20 if al_truthy(priv_p) else 8)))
    )

# Split the normalized candidates `cands` (names `names`): thin ones join the thin set and inline under the per-caller
# thin cap, other ones stay only when the private screen picked them (plan count >= 1). Returns `(cands . thin)`.
# local
def xa_air_m4b_inline_thin_split(names, cands, plan, acc, thin):
    if (names is None):
        return cons(acc, thin)
    else:
        nm = head(names)
        fn = cands.get(nm)
        pv = plan.get(nm)
        tp = xa_air_m4b_thin_fits_p(fn, (numberp(pv) and al_bool((pv >= 0))))
        return xa_air_m4b_inline_thin_split(tail(names), cands, plan, (map_put(acc, nm, fn) if (al_truthy(tp) or (numberp(pv) and (pv > 0))) else acc), (map_put(thin, nm, True) if al_truthy(tp) else thin))

# The entries of map `m` whose names `keep` holds.
# local
def xa_air_m4b_inline_sub_map(names, m, keep, acc):
    if (names is None):
        return acc
    elif (head(names) in keep):
        return xa_air_m4b_inline_sub_map(tail(names), m, keep, map_put(acc, head(names), m.get(head(names))))
    else:
        return xa_air_m4b_inline_sub_map(tail(names), m, keep, acc)

# Collapse thin-to-thin chains once, keeping an expanded body within the private (28/14) or exported (16/12) cap.
# local
def xa_air_m4b_inline_thin_chain(names, cands, thin, tcands, plan, acc):
    if (names is None):
        return acc
    else:
        nm = head(names)
        fn = cands.get(nm)
        pv = plan.get(nm)
        priv_p = (numberp(pv) and al_bool((pv >= 0)))
        nf = (head(xa_air_m4b_inline_air_fns([fn], tcands, thin, None)) if (nm in thin) else fn)
        nbs = xa_air_fn_blocks(nf)
        return xa_air_m4b_inline_thin_chain(tail(names), cands, thin, tcands, plan, map_put(acc, nm, (
            nf
            if ((not al_eq(nf, fn)) and
                (al_len(nbs) <= (14 if al_truthy(priv_p) else 12)) and
                (xa_air_opt_h_inline_count_insts_blks(nbs, 0, al_len(nbs), 0) <= (28 if al_truthy(priv_p) else 16)))
            else fn
        )))

# Final candidate set for one compile: the private picks plus thin callees with their thin chains collapsed.
# Returns `(cands . thin)`.
# local
def xa_air_m4b_inline_final_cands(cands0, plan):
    ct = xa_air_m4b_inline_thin_split(map_keys(cands0), cands0, plan, {}, {})
    cands = head(ct)
    thin = tail(ct)
    if al_num_eq(al_len(thin), 0):
        return ct
    else:
        return cons(
            xa_air_m4b_inline_thin_chain(map_keys(cands), cands, thin, xa_air_m4b_inline_sub_map(map_keys(cands), cands, thin, {}), plan, {}),
            thin
        )

# Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
def xa_air_m4b_inline_call_candidate(ins, caller, candidates):
    args = xa_air_inst_args(ins)
    name = (xa_air_v_callee_name(args) if al_equal(xa_air_inst_op(ins), "call") else None)
    cand = (
        candidates.get(name)
        if (al_truthy(name) and (not al_equal(name, xa_air_fn_name(caller))))
        else None
    )
    attrs = xa_air_inst_attrs(ins)
    dsts = xa_air_inst_dsts(ins)
    vt = xa_air_fn_valtbl(caller)
    if (al_truthy(cand) and
        ((attrs is None) or al_equal(attrs, [["mv-exact", True]])) and
        (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique"))) and
        (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(dsts, vt))) and
        al_truthy(xa_air_opt_h_inline_dsts_match_p(dsts, xa_air_fn_rets(cand))) and
        al_truthy(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(cand), vt))):
        return cand
    else:
        return None

# Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
# `ctx` is `(vt cnt used-bnames b-cnt out n-private thin n-thin cold)`: at most 3 private and 16 thin sites per caller,
# and no thin site in a cold block (`cold` marks the original block being scanned), where inlining buys nothing.
def xa_air_m4b_inline_block(ins, i, n, cur_name, params, attrs, term, caller, candidates, acc, ctx):
    if (i >= n):
        return [
            cons(xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(acc)), term, attrs), nth(4, ctx)),
            nth(0, ctx),
            nth(1, ctx),
            nth(2, ctx),
            nth(3, ctx),
            nth(5, ctx),
            nth(7, ctx)
        ]
    else:
        site = al_at(ins, i)
        cand0 = xa_air_m4b_inline_call_candidate(site, caller, candidates)
        thin_p = (al_bool((xa_air_fn_name(cand0) in nth(6, ctx))) if al_truthy(cand0) else None)
        cand = (None if (cand0 is None) else ((cand0 if ((nth(7, ctx) < 16) and (not al_truthy(nth(8, ctx)))) else None) if al_truthy(thin_p) else (cand0 if (nth(5, ctx) < 3) else None)))
        if (cand is None):
            return xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, cur_name, params, attrs, term, caller, candidates, cons(site, acc), ctx)
        else:
            blocks = xa_air_fn_blocks(cand)
            src = xa_air_inst_src(site)
            abn = xa_air_opt_h_inline_alloc_bnames(blocks, 0, al_len(blocks), nth(2, ctx), nth(3, ctx), {})
            bmap = nth(2, abn)
            post = xa_air_opt_fresh_var("inljoin", nth(1, abn), nth(0, abn))
            entry = bmap.get(xa_air_blk_name(al_at(blocks, 0)))
            args = tail(xa_air_inst_args(site))
            bp = xa_air_opt_h_inline_bind_params(
                xa_air_fn_params(cand),
                args,
                src,
                nth(0, ctx),
                xa_air_fn_valtbl(caller),
                nth(1, ctx),
                {},
                acc,
                0
            )
            jmp = xa_air_mk_term("jump", [[sym("blk-ref"), entry, None]], src, None)
            pre = xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(nth(4, bp))), jmp, attrs)
            crpo = head(xa_air_opt_blks_rpo(blocks, xa_air_fn_blkidx(cand)))
            cl = xa_air_opt_h_inline_clone_blks_rpo(
                crpo,
                blocks,
                bmap,
                head(post),
                xa_dws_inl_ctx(src, xa_air_fn_name(cand), head(post)),
                nth(0, bp),
                nth(1, bp),
                nth(2, bp),
                nth(3, bp),
                0,
                {}
            )
            out = xa_air_m4b_inline_clones(nth(5, cl), 0, nth(4, cl), cons(pre, nth(4, ctx)))
            post_params = xa_air_m4b_inline_post_params(xa_air_inst_dsts(site), xa_air_inst_facts(site), None)
            next = [
                nth(0, cl),
                nth(2, cl),
                map_put(nth(0, abn), head(post), True),
                tail(post),
                out,
                (nth(5, ctx) if al_truthy(thin_p) else al_wrap((nth(5, ctx) + 1))),
                nth(6, ctx),
                (al_wrap((nth(7, ctx) + 1)) if al_truthy(thin_p) else nth(7, ctx)),
                nth(8, ctx)
            ]
            return xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, head(post), post_params, None, term, caller, candidates, None, next)

# Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
def xa_air_m4b_inline_clones(blks, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_m4b_inline_clones(blks, al_wrap((i + 1)), n, cons(blks.get(i), acc))

# Bind the original call result names, including all MV slots, on the continuation block.
def xa_air_m4b_inline_post_params(dsts, facts, acc):
    if (dsts is None):
        return reverse(acc)
    else:
        d = head(dsts)
        return xa_air_m4b_inline_post_params(tail(dsts), facts, cons([xa_air_v_dst_name(d), xa_air_v_dst_type(d), facts], acc))

# Walk only original blocks and preserve the original function when no call was changed.
def xa_air_m4b_inline_blocks(blocks, i, n, caller, candidates, ctx):
    if (i >= n):
        if (al_num_eq(nth(5, ctx), 0) and al_num_eq(nth(7, ctx), 0)):
            return caller
        else:
            return xa_air_opt_rebuild_fn(caller, xa_air_list_to_vec(reverse(nth(4, ctx))))
    else:
        blk = al_at(blocks, i)
        ins = xa_air_blk_insts(blk)
        r = xa_air_m4b_inline_block(ins, 0, al_len(ins), xa_air_blk_name(blk), xa_air_blk_params(blk), xa_air_blk_attrs(blk), xa_air_blk_term(blk), caller, candidates, None, ctx)
        return xa_air_m4b_inline_blocks(blocks, al_wrap((i + 1)), n, caller, candidates, [
            nth(1, r),
            nth(2, r),
            nth(3, r),
            nth(4, r),
            nth(0, r),
            nth(5, r),
            nth(6, ctx),
            nth(6, r),
            (
                xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(blocks, al_wrap((i + 1)))), "cold")
                if (al_wrap((i + 1)) < n)
                else None
            )
        ])

# Rewrite one caller with a small per-function expansion budget (`thin` names thin callees) and jump merging,
# skipping callers with zero matching `call` sites before allocating block-name maps.
def xa_air_m4b_inline_air_one(fn, candidates, thin):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    if ((nb <= 0) or
        (not al_truthy(xa_air_opt_h_inline_has_site_p(blocks, 0, nb, candidates, xa_air_fn_name(fn))))):
        return fn
    else:
        nf = xa_air_m4b_inline_blocks(blocks, 0, nb, fn, candidates, [
            xa_air_fn_valtbl(fn),
            0,
            xa_air_opt_h_inline_seed_bnames(blocks, 0, nb, {}),
            0,
            None,
            0,
            thin,
            0,
            xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(blocks, 0)), "cold")
        ])
        if al_eq(nf, fn):
            return fn
        else:
            return xa_air_m4b_merge_jumps(nf)

# Rewrite callers with a small per-function expansion budget (`thin` names the thin callees), retaining original
# exported definitions.
def xa_air_m4b_inline_air_fns(fns, candidates, thin, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_air_m4b_inline_air_fns(tail(fns), candidates, thin, cons(xa_air_m4b_inline_air_one(head(fns), candidates, thin), acc))

# Count each terminator edge into a block (`blk-ref`, also inside `sw-arm`) in `cnt`.
# local
def xa_air_m4b_mj_count(ops, cnt):
    if (ops is None):
        return cnt
    elif (pairp(head(ops)) and al_eq(head(head(ops)), sym("blk-ref"))):
        o = cnt.get(nth(1, head(ops)))
        return xa_air_m4b_mj_count(tail(ops), map_put(cnt, nth(1, head(ops)), (1 if (o is None) else al_wrap((o + 1)))))
    elif (pairp(head(ops)) and al_eq(head(head(ops)), sym("sw-arm"))):
        return xa_air_m4b_mj_count(cons(nth(2, head(ops)), tail(ops)), cnt)
    else:
        return xa_air_m4b_mj_count(tail(ops), cnt)

# True when an instruction of `insts` from `i` on opens or closes a catch or arena region or names a block (`h.case`).
# local
def xa_air_m4b_mj_region_p(insts, i, n):
    if (i >= n):
        return None
    elif al_truthy((
        lambda op:
            (
                al_equal(op, "h.catch.enter") or
                (
                    al_equal(op, "h.catch.exit") or
                    (al_equal(op, "h.arena.enter") or (al_equal(op, "h.arena.exit") or al_equal(op, "h.case")))
                )
            )
    )(str(xa_air_inst_op(al_vec_ref(insts, i))))):
        return True
    else:
        return xa_air_m4b_mj_region_p(insts, al_wrap((i + 1)), n)

# True when no instruction of `insts` from `i` on is pinned (`h.refine` or a flag-4 op): the AIR verifier keeps those
# in the leading prefix of their own block, justified by its entry edge.
# local
def xa_air_m4b_mj_unpinned_p(insts, i, n):
    if (i >= n):
        return True
    elif al_truthy((
        lambda op:
            (
                lambda info:
                    (
                        al_bool((info is None)) or
                        (al_equal(str(op), "h.refine") or al_bool((not al_num_eq((xa_air_v_op_flags(info) & 4), 0))))
                    )
            )(xa_air_op_info(op))
    )(xa_air_inst_op(al_vec_ref(insts, i)))):
        return None
    else:
        return xa_air_m4b_mj_unpinned_p(insts, al_wrap((i + 1)), n)

# Predecessor-edge count of every block name, and whether some instruction opens a region or names a block (such a
# function is left alone). Returns `(cnt . region)`.
# local
def xa_air_m4b_mj_scan(blocks, b, nb, cnt, region):
    if (b >= nb):
        return cons(cnt, region)
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        insts = xa_air_blk_insts(blk)
        return xa_air_m4b_mj_scan(blocks, al_wrap((b + 1)), nb, (cnt if (term is None) else xa_air_m4b_mj_count(xa_air_term_args(term), cnt)), (region if al_truthy(region) else xa_air_m4b_mj_region_p(insts, 0, al_len(insts))))

# True when every fact of `pfs` (a block parameter's facts) is `equal` to one of `afs` (its argument's facts).
# local
def xa_air_m4b_mj_facts_in_p(pfs, afs):
    if (pfs is None):
        return True
    elif al_truthy(xa_air_m4b_mj_mem_p(head(pfs), afs)):
        return xa_air_m4b_mj_facts_in_p(tail(pfs), afs)
    else:
        return None

# True when `x` is `equal` to an element of `xs`.
# local
def xa_air_m4b_mj_mem_p(x, xs):
    if (xs is None):
        return None
    elif al_equal(x, head(xs)):
        return True
    else:
        return xa_air_m4b_mj_mem_p(x, tail(xs))

# Facts value `nm` is known to carry: its value-table facts, plus the kind an `h.check` defining it proves (the check
# traps otherwise), which AIR-H facts only record later.
# local
def xa_air_m4b_mj_arg_facts(nm, vt, blocks):
    ve = xa_air_v_val_entry(nm, vt)
    fs = nth(2, ve)
    ins = (
        al_vec_ref(xa_air_blk_insts(al_vec_ref(blocks, nth(3, ve))), nth(4, ve))
        if (pairp(ve) and al_equal(nth(5, ve), "h.check") and numberp(nth(3, ve)) and numberp(nth(4, ve)))
        else None
    )
    a0 = (None if (ins is None) else head(xa_air_inst_args(ins)))
    k = (
        str(xa_air_v_op_arg1(a0))
        if (pairp(a0) and al_eq(xa_air_v_op_tag(a0), sym("imm-kind")))
        else None
    )
    if (k is None):
        return fs
    elif al_equal(k, "fix"):
        return cons("fix", fs)
    else:
        return cons(["kind", k], fs)

# Bind the parameters `ps` of a block being absorbed to its edge arguments `args` (resolved through the substitution
# built so far) in `subst`; nil when an argument is not a variable or is not known (`xa-air-m4b-mj-arg-facts`) to carry
# a fact its parameter carries, so no fact is ever lost.
# local
def xa_air_m4b_mj_bind(ps, args, vt, blocks, subst):
    a = (xa_air_opt_subst_resolve(head(args), subst, 0) if pairp(args) else None)
    if ((ps is None) and (args is None)):
        return subst
    elif ((ps is None) or (args is None)):
        return None
    elif (not al_eq(xa_air_v_op_tag(a), sym("var"))):
        return None
    elif (not al_truthy(xa_air_m4b_mj_facts_in_p(nth(2, head(ps)), xa_air_m4b_mj_arg_facts(xa_air_v_op_arg1(a), vt, blocks)))):
        return None
    else:
        return xa_air_m4b_mj_bind(tail(ps), tail(args), vt, blocks, map_put(subst, nth(0, head(ps)), a))

# Index of the block that terminator `term` of block `self` may absorb: the target of an unconditional `jump` that no
# other edge enters, holding no pinned instruction, and neither the entry, a handler nor a loop header; else nil.
# local
def xa_air_m4b_mj_target(term, self, entry, blocks, blkidx, cnt, absorbed):
    targs = (
        xa_air_term_args(term)
        if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "jump"))
        else None
    )
    r = (
        head(targs)
        if (pairp(targs) and
            (tail(targs) is None) and
            pairp(head(targs)) and
            al_eq(head(head(targs)), sym("blk-ref")))
        else None
    )
    nm = (None if (r is None) else nth(1, r))
    ci = (None if (nm is None) else blkidx.get(nm))
    c = (None if (ci is None) else al_vec_ref(blocks, ci))
    if ((not (c is None)) and
        (not al_equal(nm, self)) and
        (not al_equal(nm, entry)) and
        al_equal(cnt.get(nm), 1) and
        (not (ci in absorbed)) and
        (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(c), "handler"))) and
        (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(c), "loop-header"))) and
        al_truthy(xa_air_m4b_mj_unpinned_p(xa_air_blk_insts(c), 0, al_len(xa_air_blk_insts(c))))):
        return ci
    else:
        return None

# Absorb the chain of single-entry jump targets that follows block `self` (reversed instructions `insts-rev`, current
# terminator `term`), at most `fuel` blocks. Returns `(insts-rev term absorbed subst)`.
# local
def xa_air_m4b_mj_chain(self, insts_rev, term, blocks, blkidx, entry, cnt, vt, absorbed, subst, fuel):
    ci = (
        None
        if (fuel <= 0)
        else xa_air_m4b_mj_target(term, self, entry, blocks, blkidx, cnt, absorbed)
    )
    c = (None if (ci is None) else al_vec_ref(blocks, ci))
    s2 = (
        None
        if (c is None)
        else xa_air_m4b_mj_bind(xa_air_blk_params(c), nth(2, head(xa_air_term_args(term))), vt, blocks, subst)
    )
    if (s2 is None):
        return [insts_rev, term, absorbed, subst]
    else:
        return xa_air_m4b_mj_chain(self, xa_air_opt_vec_to_rev_list(xa_air_blk_insts(c), 0, al_len(xa_air_blk_insts(c)), insts_rev), xa_air_blk_term(c), blocks, blkidx, entry, cnt, vt, map_put(absorbed, ci, True), s2, al_wrap((fuel - 1)))

# Visit the blocks of `rpo` in order, each absorbing its chain (absorbed blocks are skipped; a block's only
# predecessor precedes it in RPO). Returns `(rewritten-map absorbed subst)`.
# local
def xa_air_m4b_mj_loop(rpo, blocks, blkidx, entry, cnt, vt, out, absorbed, subst):
    if (rpo is None):
        return [out, absorbed, subst]
    elif (head(rpo) in absorbed):
        return xa_air_m4b_mj_loop(tail(rpo), blocks, blkidx, entry, cnt, vt, out, absorbed, subst)
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        r = xa_air_m4b_mj_chain(xa_air_blk_name(blk), xa_air_opt_vec_to_rev_list(insts, 0, al_len(insts), None), xa_air_blk_term(blk), blocks, blkidx, entry, cnt, vt, absorbed, subst, 64)
        return xa_air_m4b_mj_loop(tail(rpo), blocks, blkidx, entry, cnt, vt, (
            out
            if al_eq(nth(1, r), xa_air_blk_term(blk))
            else map_put(out, b, xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_list_to_vec(reverse(nth(0, r))),
                nth(1, r),
                xa_air_blk_attrs(blk)
            ))
        ), nth(2, r), nth(3, r))

# Blocks `b`..`nb`-1 with the rewritten ones of `out`, dropping the absorbed ones.
# local
def xa_air_m4b_mj_keep(blocks, b, nb, out, absorbed, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    elif (b in absorbed):
        return xa_air_m4b_mj_keep(blocks, al_wrap((b + 1)), nb, out, absorbed, acc)
    else:
        return xa_air_m4b_mj_keep(blocks, al_wrap((b + 1)), nb, out, absorbed, cons((lambda o: (al_vec_ref(blocks, b) if (o is None) else o))(out.get(b)), acc))

# In a function the M4b inliner rewrote, merge every block that a single unconditional `jump` enters into the block
# ending in that jump, binding its parameters to the edge arguments. Inlining splits the caller around each clone; this
# removes the split, the clone's entry-to-body hand-off and a single-return continuation, so the f64 join analysis
# (`xa-air-h2l-fp-select`) sees no single-entry parameter that would keep an inlined helper's float boxed. A function
# with a catch, arena or `h.case` region is left unchanged.
# local
def xa_air_m4b_merge_jumps(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    blkidx = xa_air_fn_blkidx(fn)
    sc = xa_air_m4b_mj_scan(blocks, 0, nb, {}, None)
    r = (
        [None, {}, None]
        if al_truthy(tail(sc))
        else xa_air_m4b_mj_loop(head(xa_air_opt_blks_rpo(blocks, blkidx)), blocks, blkidx, xa_air_blk_name(blocks[0]), head(sc), xa_air_fn_valtbl(fn), {}, {}, {})
    )
    if al_num_eq(al_len(nth(1, r)), 0):
        return fn
    else:
        kept = xa_air_m4b_mj_keep(blocks, 0, nb, nth(0, r), nth(1, r), None)
        return xa_air_opt_rebuild_fn(fn, xa_air_opt_apply_subst_blks(kept, 0, al_len(kept), nth(2, r), None))

# Direct-spine AST node weight walker skipping atoms and single-tail pushes, capping at `lim`.
# local
def xa_air_expr_weight_walk(x, stk, w: int, lim: int) -> int:
    if (w >= lim):
        return w
    elif pairp(x):
        hd = head(x)
        tl = tail(x)
        if al_eq(hd, sym("quote")):
            w2 = al_wrap((w + 2))
            if ((w2 >= lim) or (stk is None)):
                return w2
            else:
                return xa_air_expr_weight_walk(head(stk), tail(stk), w2, lim)
        elif pairp(hd):
            return xa_air_expr_weight_walk(hd, (cons(tl, stk) if pairp(tl) else stk), al_wrap((w + 1)), lim)
        elif pairp(tl):
            return xa_air_expr_weight_walk(tl, stk, al_wrap((w + 1)), lim)
        elif (stk is None):
            return al_wrap((w + 1))
        else:
            return xa_air_expr_weight_walk(head(stk), tail(stk), al_wrap((w + 1)), lim)
    elif (stk is None):
        return w
    else:
        return xa_air_expr_weight_walk(head(stk), tail(stk), w, lim)

# Estimate unquoted AST node weight of an expression, skipping inside `(quote ...)` and capping at `lim`.
def xa_air_expr_weight_loop(stk, w, lim):
    if ((stk is None) or (w >= lim)):
        return w
    else:
        return xa_air_expr_weight_walk(head(stk), tail(stk), w, lim)

# Compute unquoted AST compilation weight for a scanned definition record `(fname params retcnt caps body ...)`.
def xa_air_def_weight(d):
    return xa_air_expr_weight_loop([nth(4, d)], 1, 2500)

# Sum AIR block instruction counts across a function's block vector to weight parallel compilation chunks.
def xa_air_hfn_blks_weight(blks, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_hfn_blks_weight(blks, al_wrap((i + 1)), n, al_wrap((acc + al_wrap((2 + al_len(xa_air_blk_insts(al_at(blks, i))))))))

# Compute total AIR instruction weight for an already-lowered AIR-H function (or `'ptw-l` pre-lowered entry).
def xa_air_hfn_weight(afn):
    blks = xa_air_fn_blocks((tail(afn) if al_eq(head(afn), sym("ptw-l")) else afn))
    return xa_air_hfn_blks_weight(blks, 0, al_len(blks), 1)

# Sum total AIR-H instruction counts across a list of lowered functions for O(n) inline size guarding.
def xa_air_m4b_count_fns_insts(fns, acc):
    if (fns is None):
        return acc
    else:
        return xa_air_m4b_count_fns_insts(tail(fns), al_wrap((acc + xa_air_hfn_weight(head(fns)))))

# Stable descending merge of two `(weight . item)` lists sorted by non-increasing fixnum weight.
def xa_air_wmerge_desc(a, b, acc):
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif (head(head(a)) >= head(head(b))):
        return xa_air_wmerge_desc(tail(a), b, cons(head(a), acc))
    else:
        return xa_air_wmerge_desc(a, tail(b), cons(head(b), acc))

# Merge adjacent pairs of descending sorted runs into a single pass of bottom-up merge sort.
def xa_air_wmerge_pass_desc(runs, acc):
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_air_wmerge_pass_desc(tail(tail(runs)), cons(xa_air_wmerge_desc(head(runs), nth(1, runs), None), acc))

# Split `(weight . item)` pairs into maximal non-increasing runs for bottom-up natural merge sort.
def xa_air_wruns_desc(xs, cur_rev, runs):
    if (xs is None):
        return reverse((runs if (cur_rev is None) else cons(reverse(cur_rev), runs)))
    elif ((cur_rev is None) or (head(head(cur_rev)) >= head(head(xs)))):
        return xa_air_wruns_desc(tail(xs), cons(head(xs), cur_rev), runs)
    else:
        return xa_air_wruns_desc(tail(xs), [head(xs)], cons(reverse(cur_rev), runs))

# Repeatedly merge descending run lists until a single globally sorted list remains.
def xa_air_wmsort_runs_desc(runs):
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_air_wmsort_runs_desc(xa_air_wmerge_pass_desc(runs, None))

# Deterministically sort `(weight . item)` pairs by non-increasing fixnum weight (preserving input order on ties).
def xa_air_wsort_desc(xs):
    return xa_air_wmsort_runs_desc(xa_air_wruns_desc(xs, None, None))

# Attach unquoted AST weights to scanned defs in module order.
def xa_air_weight_defs_loop(defs, acc):
    if (defs is None):
        return reverse(acc)
    else:
        d = head(defs)
        return xa_air_weight_defs_loop(tail(defs), cons(cons(xa_air_def_weight(d), d), acc))

# Attach AIR instruction weights to lowered AIR-H functions in module order.
def xa_air_weight_hfns_loop(hfns, acc):
    if (hfns is None):
        return reverse(acc)
    else:
        f = head(hfns)
        return xa_air_weight_hfns_loop(tail(hfns), cons(cons(xa_air_hfn_weight(f), f), acc))

# Maps each pre-certification function name to its original weight so LPT chunking preserves exact baseline layout.
# local
# !unique: acc: !map, -> !map
def xa_air_hfn_weight_map(hfns, acc: dict[Any, Any]) -> dict[Any, Any]:
    if (hfns is None):
        return acc
    else:
        f = head(hfns)
        return xa_air_hfn_weight_map(tail(hfns), map_put(acc, xa_air_fn_name(f), xa_air_hfn_weight(f)))

# Pairs each function in `hfns` with its pre-certification weight from `wmap` (falling back to current weight).
# local
def xa_air_weight_hfns_orig_loop(hfns, wmap, acc):
    if (hfns is None):
        return reverse(acc)
    else:
        f = head(hfns)
        af = (tail(f) if al_eq(head(f), sym("ptw-l")) else f)
        w0 = wmap.get(xa_air_fn_name(af))
        return xa_air_weight_hfns_orig_loop(tail(hfns), wmap, cons(cons((xa_air_hfn_weight(af) if (w0 is None) else w0), f), acc))

# Find the bucket index in `[0, k)` with minimum current load (breaking ties by smallest index).
def xa_air_lpt_min_idx(loads, i, k, best_i, best_v):
    if (i >= k):
        return best_i
    else:
        v = al_vec_ref(loads, i)
        if (v < best_v):
            return xa_air_lpt_min_idx(loads, al_wrap((i + 1)), k, i, v)
        else:
            return xa_air_lpt_min_idx(loads, al_wrap((i + 1)), k, best_i, best_v)

# Greedily assign descending weighted items to the lightest of `k` buckets (deterministic LPT scheduling).
def xa_air_lpt_assign(witems, loads, bmap, k):
    if (witems is None):
        return cons(loads, bmap)
    else:
        wi = head(witems)
        w = head(wi)
        it = tail(wi)
        bi = xa_air_lpt_min_idx(loads, 1, k, 0, loads[0])
        nloads = i64_vec_set(loads, bi, al_wrap((al_vec_ref(loads, bi) + w)))
        cur = xa_sb_get_val(bi, bmap)
        nbmap = xa_sb_put(bi, cons(it, cur), bmap)
        return xa_air_lpt_assign(tail(witems), nloads, nbmap, k)

# Collect non-empty LPT buckets as `(load . forward-items)` pairs for heaviest-first work-stealing ordering.
def xa_air_lpt_collect(loads, bmap, i, k, acc):
    if (i >= k):
        return reverse(acc)
    else:
        rev = xa_sb_get_val(i, bmap)
        if (rev is None):
            return xa_air_lpt_collect(loads, bmap, al_wrap((i + 1)), k, acc)
        else:
            return xa_air_lpt_collect(loads, bmap, al_wrap((i + 1)), k, cons(cons(al_vec_ref(loads, i), reverse(rev)), acc))

# Strip total-load keys from sorted LPT buckets to produce the final chunk list (heaviest chunk first).
def xa_air_lpt_strip_loads(wbuckets, acc):
    if (wbuckets is None):
        return reverse(acc)
    else:
        return xa_air_lpt_strip_loads(tail(wbuckets), cons(tail(head(wbuckets)), acc))

# Partition weighted items into up to `nchunks` deterministic LPT buckets ordered heaviest-first for `pmap-vec`.
def xa_air_lpt_partition(witems, nchunks):
    if (witems is None):
        return None
    else:
        n = xa_list_len(witems)
        k = (n if (n < nchunks) else nchunks)
        sorted = xa_air_wsort_desc(witems)
        res = xa_air_lpt_assign(sorted, ([0] * k), {}, k)
        raw_b = xa_air_lpt_collect(head(res), tail(res), 0, k, None)
        return xa_air_lpt_strip_loads(xa_air_wsort_desc(raw_b), None)

# Choose deterministic user chunk count fitting per-chunk allocations inside the 16 MiB worker nursery.
def xa_air_choose_nchunks(n, unified_jit_p):
    if (n >= 256):
        return 16
    elif (n >= 48):
        if al_truthy(unified_jit_p):
            return 11
        else:
            return 12
    elif al_truthy(unified_jit_p):
        return 7
    else:
        return 8

# Lower a list of scanned definitions to AIR-H, using LPT-balanced parallel chunks from 64 defs on.
def xa_air_m4b_lower_defs_par(defs, sigs, top_fn, pure_clo):
    n = xa_list_len(defs)
    if (n >= 64):
        k = (16 if (n >= 160) else 8)
        chunks = xa_air_lpt_partition(xa_air_weight_defs_loop(defs, None), k)
        tasks = xa_air_mk_lower_tasks(chunks, 0, sigs, top_fn, pure_clo, None)
        return xa_air_merge_lower_chunks(pmap_vec(xa_air_par_lower_chunk, tasks), 0, None, None)
    else:
        r = xa_air_par_lower_chunk([0, defs, sigs, top_fn, pure_clo])
        if al_truthy(xa_air_err_p(r)):
            raise RuntimeError(tail(r))
        else:
            return tail(r)

# Pack LPT def chunks into a vector of `xa-air-par-lower-chunk` tasks with disjoint data-label base IDs.
def xa_air_mk_lower_tasks(chunks, idx, sigs, top_fn, pure_clo, acc):
    if (chunks is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_mk_lower_tasks(tail(chunks), al_wrap((idx + 1)), sigs, top_fn, pure_clo, cons([(al_wrap((idx + 1)) * 1000000), head(chunks), sigs, top_fn, pure_clo], acc))

# Prove a private definition has no remaining direct call, tail call, or closure reference.
def xa_air_m4b_inline_live_name(op, args, candidates, live):
    if (al_truthy(xa_air_v_call_op_p(op)) or al_equal(op, "h.clo.new")):
        name = xa_air_v_callee_name(args)
        if (name in candidates):
            return map_put(live, name, True)
        else:
            return live
    else:
        return live

# Accumulate candidate references in one lowered instruction vector.
def xa_air_m4b_inline_live_insts(ins, i, n, candidates, live):
    if (i >= n):
        return live
    else:
        in_ = al_at(ins, i)
        return xa_air_m4b_inline_live_insts(ins, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_name(xa_air_inst_op(in_), xa_air_inst_args(in_), candidates, live))

# Include terminators so a surviving tail call keeps its target and closure metadata.
def xa_air_m4b_inline_live_blocks(blocks, i, n, candidates, live):
    if (i >= n):
        return live
    else:
        b = al_at(blocks, i)
        ins = xa_air_blk_insts(b)
        term = xa_air_blk_term(b)
        next = xa_air_m4b_inline_live_name(xa_air_term_op(term), xa_air_term_args(term), candidates, live)
        return xa_air_m4b_inline_live_blocks(blocks, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_insts(ins, 0, al_len(ins), candidates, next))

# Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
def xa_air_m4b_inline_live_fns(fns, candidates, live):
    if (fns is None):
        return live
    else:
        blocks = xa_air_fn_blocks(head(fns))
        return xa_air_m4b_inline_live_fns(tail(fns), candidates, xa_air_m4b_inline_live_blocks(blocks, 0, al_len(blocks), candidates, live))

# Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
def xa_air_m4b_inline_shake_fns(fns, candidates, live, dead, kept):
    if (fns is None):
        return cons(reverse(kept), dead)
    else:
        fn = head(fns)
        name = xa_air_fn_name(fn)
        if ((name in candidates) and
            (not (name in live)) and
            (not al_truthy(xa_fp_std_hook_p(name))) and
            (not al_truthy(xa_air_rt_jit_fn_name_p(name)))):
            return xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, map_put(dead, name, True), kept)
        else:
            return xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, dead, cons(fn, kept))

# Drop closure and backtrace data for the private definitions removed from codegen.
def xa_air_m4b_inline_keep_ord(names, dead, acc):
    if (names is None):
        return reverse(acc)
    else:
        return xa_air_m4b_inline_keep_ord(tail(names), dead, (acc if (head(names) in dead) else cons(head(names), acc)))

# Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
def xa_air_m4b_worker_cmod(mod, prof):
    return make_xa_cmod(
        None,
        None,
        xa_cmod_xcmid(mod),
        (xa_cmod_xcmfuns(mod) if al_truthy(prof) else None),
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmsyms(mod),
        None,
        xa_cmod_xcmstrs(mod),
        None,
        xa_cmod_xcmbigs(mod),
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmprof(mod),
        xa_cmod_xcmobjpfx(mod),
        xa_cmod_xcmpure(mod),
        xa_cmod_o2_p(mod),
        xa_cmod_xcmqlbls(mod),
        xa_cmod_xcmdbg(mod)
    )

# Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
# registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
def xa_air_m4b_par_fused_chunk(task):
    k = nth(0, task)
    base_id = nth(1, task)
    base_did = nth(2, task)
    chunk_defs = nth(3, task)
    cmodp = nth(4, task)
    fn_sigs = nth(5, task)
    flm_in = nth(6, task)
    fn_lbl_map0 = (
        flm_in
        if ((not (flm_in is None)) and (sym("xa-fpx-preconditions") in flm_in))
        else xa_be_x64_fpx_label_map(flm_in)
    )
    top_fn = nth(7, task)
    wopts = nth(8, task)
    init_jit_p = nth(0, wopts)
    prof = nth(1, wopts)
    inline_p = nth(2, wopts)
    pure_clo = nth(3, wopts)
    wt4 = tail(tail(tail(tail(wopts))))
    hoist_bclo = (head(wt4) if pairp(wt4) else None)
    hoist_tgt = (head(tail(wt4)) if (pairp(wt4) and pairp(tail(wt4))) else None)
    st0 = xa_air_l_mk_st(fn_sigs, {}, None, base_did)
    st0a = xa_air_l_st_set_opts(st0, pure_clo, None, None, top_fn)
    lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None)
    if al_truthy(xa_air_err_p(lr)):
        raise RuntimeError(tail(lr))
    else:
        hfuncs = head(tail(lr))
        chunk_data = tail(tail(lr))
        data_map = xa_air_build_data_map_loop(chunk_data, {})
        data_kinds = xa_air_h2l_build_data_kinds(chunk_data, {})
        hfuncs1 = (xa_air_opt_h_known_clo_local(hfuncs) if al_truthy(inline_p) else hfuncs)
        objpfx = xa_cat3("_c", str(k), "_")
        fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs1, fn_lbl_map0, objpfx, 0)
        m0 = xa_cmod_upd(
            cmodp,
            _code,
            None,
            _cold,
            None,
            _id,
            base_id,
            _lams,
            None,
            _symord,
            None,
            _strord,
            None,
            _bigord,
            None,
            _quos,
            None,
            _data,
            xa_air_emit_lam_clos_loop(hfuncs1, fn_lbl_map, top_fn, fn_lbl_map0, None),
            _dbg,
            xa_dws_dbg_worker(xa_cmod_xcmdbg(cmodp), base_id)
        )
        bclo_tbl = ({} if al_truthy(init_jit_p) else (hoist_bclo if (not (hoist_bclo is None)) else xa_air_rt_bclo_table()))
        target = (xa_air_ra_target_x64() if (hoist_tgt is None) else hoist_tgt)
        pctx = (None if (prof is None) else cons(xa_cmod_xcmfuns(m0), top_fn))
        res = xa_air_m4b_par_fused_chunk_loop(hfuncs1, data_kinds, fn_lbl_map, data_map, bclo_tbl, m0, xa_stream_new(0, None), None, target, init_jit_p, {}, None, {}, None, pctx, None)
        mf = nth(0, res)
        csst = nth(1, res)
        sdefs = nth(2, res)
        jit0 = nth(3, res)
        bseen0 = nth(4, res)
        bacc0 = nth(5, res)
        rt_refs = nth(6, res)
        b1 = (
            cons(bseen0, bacc0)
            if (al_truthy(jit0) or (chunk_data is None))
            else xa_air_rt_scan_sexp_bclos(chunk_data, bclo_tbl, bseen0, bacc0)
        )
        mfd = xa_cmod_xcmdata(mf)
        mfq = xa_cmod_xcmquos(mf)
        b2 = (
            b1
            if (al_truthy(jit0) or (mfd is None))
            else xa_air_rt_scan_sexp_bclos(mfd, bclo_tbl, head(b1), tail(b1))
        )
        b3 = (
            b2
            if (al_truthy(jit0) or (mfq is None))
            else xa_air_rt_scan_sexp_bclos(mfq, bclo_tbl, head(b2), tail(b2))
        )
        bclos = (None if al_truthy(jit0) else reverse(tail(b3)))
        jit_f = (jit0 if al_truthy(jit0) else xa_air_m4b_any_full_runtime_ref_p(bclos))
        cpos0 = head(csst)
        cpad = xa_align16_pad(cpos0)
        cpos = al_wrap((cpos0 + cpad))
        cacc = xa_push_nops(cpad, nth(2, csst))
        packed = xa_par_pack_cacc(cacc, 0, None, None)
        pchunk = [
            cpos,
            nth(0, packed),
            nth(1, packed),
            nth(2, packed),
            sdefs,
            xa_cmod_xcmcold(mf),
            xa_cmod_xcmsymord(mf),
            xa_cmod_xcmstrord(mf),
            xa_cmod_xcmbigord(mf),
            mfq,
            mfd,
            xa_cmod_xcmdbg(mf)
        ]
        return [pchunk, jit_f, bclos, (None if al_truthy(jit_f) else rt_refs)]

# Sum cons-cell counts of all static quote images (`>= xa-qs-min-cells` cells) in `(qid . qv)` list `quos`.
# local
def xa_air_m4b_qs_cells_sum(quos, acc):
    if (quos is None):
        return acc
    else:
        qv = tail(head(quos))
        n = (xa_qs_cells_loop([qv], 0) if pairp(qv) else -1)
        return xa_air_m4b_qs_cells_sum(tail(quos), (al_wrap((acc + n)) if (n >= xa_qs_min_cells()) else acc))

