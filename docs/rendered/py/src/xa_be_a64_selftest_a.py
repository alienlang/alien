# [Alien pure view (python) | 46 fns, 0 structs | 1 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Selftest helper: check whether an AArch64 IR list contains any instruction with mnemonic `op`.
def xa_be_a64_ir_has_op_p(ir, op):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_eq(head(head(ir)), op)):
        return True
    else:
        return xa_be_a64_ir_has_op_p(tail(ir), op)

# Selftest helper: check whether an AArch64 IR list contains an instruction matching an exact tuple.
def xa_be_a64_ir_has_exact_op_p(ir, pat):
    if (ir is None):
        return None
    elif al_equal(head(ir), pat):
        return True
    else:
        return xa_be_a64_ir_has_exact_op_p(tail(ir), pat)

# Selftest helper: return the 0-based index of the first AArch64 IR instruction matching `pat`, or -1 if absent.
def xa_be_a64_ir_index_exact(ir, pat, idx):
    if (ir is None):
        return -1
    elif al_equal(head(ir), pat):
        return idx
    else:
        return xa_be_a64_ir_index_exact(tail(ir), pat, al_wrap((idx + 1)))

# Selftest helper: return the 0-based index of the first AArch64 IR instruction with mnemonic `op`, or -1 if absent.
def xa_be_a64_ir_index_op(ir, op, idx):
    if (ir is None):
        return -1
    elif (pairp(head(ir)) and al_eq(head(head(ir)), op)):
        return idx
    else:
        return xa_be_a64_ir_index_op(tail(ir), op, al_wrap((idx + 1)))

# Selftest helper: count occurrences of a given mnemonic in an AArch64 IR list.
def xa_be_a64_ir_count_op_loop(ir, op, acc):
    if (ir is None):
        return acc
    elif (pairp(head(ir)) and al_eq(head(head(ir)), op)):
        return xa_be_a64_ir_count_op_loop(tail(ir), op, al_wrap((acc + 1)))
    else:
        return xa_be_a64_ir_count_op_loop(tail(ir), op, acc)

# Selftest helper: check whether an AArch64 IR list defines `(lbl <lbl>)`.
def xa_be_a64_ir_has_lbl_def_p(ir, lbl):
    if (ir is None):
        return None
    elif al_equal(head(ir), [sym("lbl"), lbl]):
        return True
    else:
        return xa_be_a64_ir_has_lbl_def_p(tail(ir), lbl)

# Selftest helper: check whether an AArch64 IR list branches to or calls `lbl`.
def xa_be_a64_ir_has_lbl_ref_p(ir, lbl):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and
        al_truthy((
            lambda op:
                (
                    ((al_eq(op, sym("b")) or al_eq(op, sym("bl"))) and al_equal(nth(1, head(ir)), lbl)) or
                    (
                        (
                            (al_eq(op, sym("bcond")) or (al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz")))) and
                            al_equal(nth(2, head(ir)), lbl)
                        ) or
                        ((al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) and al_equal(nth(3, head(ir)), lbl))
                    )
                )
        )(head(head(ir))))):
        return True
    else:
        return xa_be_a64_ir_has_lbl_ref_p(tail(ir), lbl)

# Return the multi-function AIR selftest module exercising arithmetic, FP/f32, SIMD, atomics, arenas, catches, and batch alloc.
def xa_be_a64_selftest_src():
    return "(air-module be_a64_test\n    (data d_str string \"hello\")\n    (data d_big bigint 123456789012345678901234567890)\n    (data d_f64 f64 3.5)\n    (data d_pair pair (1 . 2))\n    (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n      (attrs (effects read write alloc move hp) (caps))\n      (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) a)\n        (l.store (type val) p (i 16) g)\n        (= (pv val) (l.tag p (i 1)))\n        (l.store.wb (type val) pv (i 7) b)\n        (ret pv g)))\n    (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n      (attrs (effects div trap) (caps))\n      (block entry ((x i64) (y i64) (fx f64) (fy f64))\n        (= ((s i64) (ovf b1)) (l.add.ovf x y))\n        (= ((mp i64) (mov b1)) (l.mul.ovf x y))\n        (= (q i64) (l.sdiv s y))\n        (= (r i64) (l.srem mp y))\n        (= (sh i64) (l.shl q r))\n        (= (rt i32) (l.trunc q))\n        (= (r32 i32) (l.trunc r))\n        (= (rr i32) (l.rotr32 rt r32))\n        (= (pc i64) (l.popcnt sh))\n        (= (lz i64) (l.clz pc))\n        (= (tz i64) (l.ctz lz))\n        (= (has_neon b1) (l.cpu.has (sym neon)))\n        (= (fz f64) (l.fadd fx fy))\n        (= (fm f64) (l.fma fx fy fz))\n        (= (fs f64) (l.fsqrt fm))\n        (= (fc b1) (l.fcmp (sym ult) fx fs))\n        (= (f32a f32) (l.cvt.f32.f64 fx))\n        (= (f32b f32) (l.cvt.f32.f64 fy))\n        (= (f32m f32) (l.fma f32a f32b f32a))\n        (= (f32s f32) (l.fsqrt f32m))\n        (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n        (= (fc64 i64) (l.zext fc))\n        (= (f32c64 i64) (l.zext f32c))\n        (= (cboth i64) (l.or fc64 f32c64))\n        (= (tzc i64) (l.add tz cboth))\n        (= (rri i64) (l.zext rr))\n        (= (tzi i64) (l.add tzc rri))\n        (= (fi i64) (l.cvt.i64.f64 fm))\n        (= (mov64 i64) (l.zext mov))\n        (= (sel0 i64) (l.select ovf fi tzi))\n        (= (sel i64) (l.add sel0 mov64))\n        (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n      (block b0 ((v0 i64))\n        (= (b0v i64) (l.add v0 (i 10)))\n        (ret b0v))\n      (block b1 ((v1 i64))\n        (= (b1v i64) (l.sub v1 (i 1)))\n        (ret b1v))\n      (block bdef ((vd i64))\n        (ret vd)))\n    (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n      (attrs (effects) (caps))\n      (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n        (= (s89 f64) (l.fadd a8 a9))\n        (= (s f64) (l.fadd a0 s89))\n        (= (cinf val) (h.const (f inf)))\n        (ret cinf s)))\n    (func simd_mem ((p ptr) (n i64)) -> (i64)\n      (attrs (effects read write alloc move hp sync) (caps))\n      (block entry ((p ptr) (n i64))\n        (l.storex (type i64) p n (i 8) (i 0) (i 42))\n        (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n        (= (c1 i32) (l.trunc (i 1)))\n        (= (c2 i32) (l.trunc (i 2)))\n        (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n        (= (cnil val) (h.const nil))\n        (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n        (= (dynt val) (l.tag dynp (i 1)))\n        (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n        (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n        (= (vc (vec f64 2)) (v.fma va vb va))\n        (v.store (type (vec f64 2)) dynp (i 0) vc)\n        (= (rsum f64) (v.reduce vc))\n        (= (c7 i32) (l.trunc (i 7)))\n        (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n        (= (vj (vec i32 4)) (v.add vi vi))\n        (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n        (= (msk i64) (v.movemask vceq))\n        (= (ri i64) (l.cvt.i64.f64 rsum))\n        (= (s1 i64) (l.add msk ri))\n        (= (s2 i64) (l.add lv s1))\n        (ret s2)))\n    (func arena_catch_mv ((x val) (n i64)) -> (val)\n      (attrs (effects read write alloc move hp trap div) (caps dyn))\n      (block entry ((x val) (n i64))\n        (= cnil (h.const nil))\n        (= ct (h.const t))\n        (= csym (h.const (sym foo)))\n        (= cstr (h.const \"hi\"))\n        (= cs (h.const (data d_str)))\n        (= cb (h.const (data d_big)))\n        (= cf (h.const (data d_f64)))\n        (= cp (h.const (data d_pair)))\n        (= clo0 (h.clo.new (sym helper)))\n        (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n        (h.arena.enter)\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) r0)\n        (l.store (type val) p (i 16) r1)\n        (= (av val) (l.tag p (i 1)))\n        (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n        (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n        (h.catch.enter (blk hblk))\n        (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n        (h.catch.exit)\n        (ret cv))\n      (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n        (ret hv0)))\n    (func tail_fp_target ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (= (s f64) (l.fadd a b))\n        (ret s)))\n    (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (tailcall tail_fp_target b a)))\n    (func m3_features ((x val) (y i64)) -> (val)\n      (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n      (block entry ((x val) (y i64))\n        (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n        (l.store (type val) p1 (i 8) x)\n        (l.store (type val) p1 (i 16) x)\n        (= (t1 val) (l.tag p1 (i 1)))\n        (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n        (l.store (type val) p2 (i 8) t1)\n        (l.store (type val) p2 (i 16) t1)\n        (= (t2 val) (l.tag p2 (i 1)))\n        (ret t2)))\n    (func reg_fixes ((p ptr) (idx i64) (a f32)) -> (f32)\n      (attrs (effects read write) (caps))\n      (block entry ((p ptr) (idx i64) (a f32))\n        (l.store (type f64) p idx (f #x3ff0000000000001))\n        (= (fa f32) (l.fadd a a))\n        (ret fa))))"

# Return the privileged AIR selftest module testing `l.sys`, `l.hp.get/set`, `noguard`, and `(entry ...)` aliases.
def xa_be_a64_selftest_priv_src():
    return "(air-module be_a64_priv (attrs privileged)\n    (func sys_demo ((fd i64) (buf ptr) (n i64)) -> (i64)\n      (attrs (effects read write move hp trap div sync) (caps io) noguard (entry \"my_sys_alias\"))\n      (block entry ((fd i64) (buf ptr) (n i64))\n        (= (r i64) (l.sys (sym write) fd buf n))\n        (= (hp i64) (l.hp.get))\n        (l.hp.set hp)\n        (ret r))))"

# Verify that far-branch widening encodes unconditional `AL`/`NV` (cond 14/15) as `B target; NOP` in ELF and XAO1.
def xa_be_a64_far_unconditional_selftest():
    tbl = map_put({}, "far", cons(1048584, True))
    expected = cons(335806466, 3573751839)
    local = xa_be_a64_enc_text_xao_bcond_far("nv", "far", 0, tbl, None, None)
    external = xa_be_a64_enc_text_xao_bcond_far(15, "external", 0, tbl, None, None)
    if (al_equal(expected, xa_be_a64_bcond_far_words("al", "far", 0, tbl)) and
        al_equal(expected, xa_be_a64_bcond_far_words(15, "far", 0, tbl)) and
        al_equal(local, [[xa_pk_u32(3573751839), xa_pk_u32(335806466)], None]) and
        al_equal(external, [[xa_pk_u32(3573751839), xa_pk_u32(335544320)], [["TEXT_REL_A64_JUMP26", 0, "external"]]])):
        return True
    else:
        raise RuntimeError("AArch64 far AL/NV branch encoding failed")

# Verify that streaming packed assembly encodes local and external `bcond-far` with `AL`/`NV` correctly.
def xa_be_a64_packed_far_unconditional_selftest():
    ltbl = map_put({}, 1, cons(1048584, True))
    local = xa_be_a64_fn_encode_loop([[sym("bcond-far"), "nv", 1]], 0, 0, ltbl, {}, None, None, 0)
    external = xa_be_a64_fn_encode_loop([[sym("bcond-far"), 15, "external"]], 0, 0, ltbl, {}, None, None, 0)
    if (al_equal(local, [[xa_pk_u32(3573751839), xa_pk_u32(335806466)], None, 2]) and
        al_equal(external, [[xa_pk_u32(3573751839), xa_pk_u32(0)], [[sym("b26"), 0, "external", 335544320]], 2])):
        return True
    else:
        raise RuntimeError("AArch64 packed far NV branch encoding failed")

# LLVM-sourced (clang --target=aarch64-linux-gnu, objdump) words for the NEON forms of xa-be-a64-inst-word, covering
# every mnemonic, arrangement class, shift/lane limit and register extreme the lowering emits (the FDIV / FSQRT
# vector words come from the Arm ARM field layout, each checked against GNU objdump -m aarch64).
def xa_be_a64_neon_enc_table():
    return [
        [[sym("v-add"), sym("b8"), 0, 1, 2], 237143072],
        [[sym("v-add"), sym("b16"), 3, 4, 5], 1311081603],
        [[sym("v-add"), sym("h4"), 6, 7, 8], 241730790],
        [[sym("v-add"), sym("h8"), 9, 10, 11], 1315669321],
        [[sym("v-add"), sym("s2"), 12, 13, 14], 246318508],
        [[sym("v-add"), sym("s4"), 15, 16, 17], 1320257039],
        [[sym("v-add"), sym("d2"), 29, 30, 31], 1325369309],
        [[sym("v-mul"), sym("b16"), 0, 1, 2], 1310891040],
        [[sym("v-mul"), sym("h8"), 3, 4, 5], 1315282051],
        [[sym("v-mul"), sym("s2"), 6, 7, 8], 245931238],
        [[sym("v-mul"), sym("s4"), 30, 31, 0], 1319149566],
        [[sym("v-mla"), sym("h4"), 1, 2, 3], 241407041],
        [[sym("v-mla"), sym("s4"), 31, 30, 29], 1321048031],
        [[sym("v-smin"), sym("b8"), 0, 1, 2], 237136928],
        [[sym("v-smin"), sym("b16"), 3, 4, 5], 1311075459],
        [[sym("v-smin"), sym("h8"), 9, 10, 11], 1315663177],
        [[sym("v-smin"), sym("s4"), 15, 16, 17], 1320250895],
        [[sym("v-smax"), sym("b8"), 0, 1, 2], 237134880],
        [[sym("v-smax"), sym("b16"), 31, 30, 29], 1312647135],
        [[sym("v-smax"), sym("h8"), 4, 5, 6], 1315333284],
        [[sym("v-smax"), sym("s4"), 10, 11, 12], 1319921002],
        [[sym("v-bsl"), sym("b8"), 0, 1, 2], 778181664],
        [[sym("v-bsl"), sym("b16"), 31, 30, 29], 1853693919],
        [[sym("v-cmeq"), sym("b16"), 0, 1, 2], 1847757856],
        [[sym("v-cmeq"), sym("s2"), 3, 4, 5], 782601347],
        [[sym("v-cmeq"), sym("d2"), 6, 7, 8], 1860734182],
        [[sym("v-cmgt"), sym("b16"), 0, 1, 2], 1310864416],
        [[sym("v-cmgt"), sym("d2"), 6, 7, 8], 1323840742],
        [[sym("v-fadd"), sym("s2"), 0, 1, 2], 237163552],
        [[sym("v-fadd"), sym("s4"), 3, 4, 5], 1311102083],
        [[sym("v-fadd"), sym("d2"), 30, 31, 29], 1316870142],
        [[sym("v-fmul"), sym("s4"), 6, 7, 8], 1848171750],
        [[sym("v-fmul"), sym("d2"), 9, 10, 11], 1852562761],
        [[sym("v-fdiv"), sym("d2"), 9, 10, 11], 1852570953],
        [[sym("v-fdiv"), sym("d2"), 31, 30, 29], 1853751263],
        [[sym("v-fdiv"), sym("d2"), 0, 0, 0], 1851849728],
        [[sym("v-fdiv"), sym("s4"), 3, 4, 5], 1847983235],
        [[sym("v-fdiv"), sym("s2"), 12, 13, 14], 774831532],
        [[sym("v-fsqrt"), sym("d2"), 9, 10], 1860303177],
        [[sym("v-fsqrt"), sym("d2"), 31, 30], 1860303839],
        [[sym("v-fsqrt"), sym("d2"), 0, 31], 1860303840],
        [[sym("v-fsqrt"), sym("s4"), 15, 16], 1856109071],
        [[sym("v-fsqrt"), sym("s2"), 1, 2], 782366785],
        [[sym("v-fmla"), sym("s2"), 12, 13, 14], 237948332],
        [[sym("v-fmla"), sym("s4"), 15, 16, 17], 1311886863],
        [[sym("v-fmla"), sym("d2"), 31, 30, 0], 1314967519],
        [[sym("v-fmls"), sym("s4"), 15, 16, 17], 1320275471],
        [[sym("v-fmls"), sym("d2"), 31, 30, 0], 1323356127],
        [[sym("v-fcmeq"), sym("s4"), 1, 2, 3], 1310975041],
        [[sym("v-fcmeq"), sym("d2"), 4, 5, 6], 1315366052],
        [[sym("v-fcmgt"), sym("s4"), 1, 2, 3], 1856234561],
        [[sym("v-fcmgt"), sym("d2"), 4, 5, 6], 1860625572],
        [[sym("crc32cb"), 0, 1, 3], 449007648],
        [[sym("crc32ch"), 0, 1, 3], 449008672],
        [[sym("crc32cw"), 0, 1, 3], 449009696],
        [[sym("crc32cx"), 0, 1, 3], 2596494368],
        [[sym("v-rev32"), 4, 5], 1847593124],
        [[sym("v-sha1c"), 0, 1, 2], 1577189408],
        [[sym("v-sha1p"), 0, 1, 2], 1577193504],
        [[sym("v-sha1m"), 0, 1, 2], 1577197600],
        [[sym("v-sha1su0"), 4, 5, 6], 1577463972],
        [[sym("v-sha1h"), 2, 0], 1579681794],
        [[sym("v-sha1su1"), 4, 7], 1579686116],
        [[sym("v-sha256h"), 0, 1, 16], 1578123296],
        [[sym("v-sha256h2"), 1, 17, 16], 1578127905],
        [[sym("v-sha256su0"), 4, 5], 1579690148],
        [[sym("v-sha256su1"), 4, 6, 7], 1577541828],
        [[sym("v-orr"), sym("b8"), 7, 8, 9], 245964039],
        [[sym("v-orr"), sym("b16"), 10, 11, 12], 1319902570],
        [[sym("v-mov"), 30, 7], 1319574782],
        [[sym("v-mov"), 0, 31], 1321148384],
        [[sym("v-fcvtl"), 1, 2], 241268801],
        [[sym("v-fcvtl2"), 30, 31], 1315011582],
        [[sym("v-sxtl"), 3, 4], 253797507],
        [[sym("v-smull-s4"), 0, 1, 2], 241352736],
        [[sym("v-smull2-s4"), 0, 1, 2], 1315094560],
        [[sym("v-smull-h8"), 0, 1, 2], 237158432],
        [[sym("v-smull2-h8"), 0, 1, 2], 1310900256],
        [[sym("v-saddlp-s4"), 0, 1], 1314924576],
        [[sym("v-addp-s4"), 0, 1, 2], 1319287840],
        [[sym("v-sdot-s4"), 0, 1, 2], 1317180448],
        [[sym("v-ushr"), sym("b8"), 0, 1, 1], 789513248],
        [[sym("v-ushr"), sym("b16"), 31, 30, 7], 1862862815],
        [[sym("v-ushr"), sym("h4"), 2, 3, 15], 789644386],
        [[sym("v-ushr"), sym("h8"), 4, 5, 16], 1863320740],
        [[sym("v-ushr"), sym("s2"), 6, 7, 31], 790693094],
        [[sym("v-ushr"), sym("s4"), 8, 9, 32], 1864369448],
        [[sym("v-ushr"), sym("d2"), 10, 11, 63], 1866532202],
        [[sym("v-ushr"), sym("d2"), 12, 13, 64], 1866466732],
        [[sym("v-usra"), sym("h4"), 31, 31, 7], 790173695],
        [[sym("v-usra"), sym("h8"), 31, 31, 7], 1863915519],
        [[sym("v-usra"), sym("s2"), 31, 31, 14], 791812095],
        [[sym("v-usra"), sym("s4"), 31, 31, 14], 1865553919],
        [[sym("v-usra"), sym("s4"), 31, 31, 15], 1865488383],
        [[sym("v-usra"), sym("d2"), 31, 31, 28], 1868830719],
        [[sym("v-usra"), sym("d2"), 31, 31, 31], 1868634111],
        [[sym("v-addv"), sym("b8"), 0, 1], 238139424],
        [[sym("v-addv"), sym("b16"), 2, 3], 1311881314],
        [[sym("v-addv"), sym("h4"), 4, 5], 242333860],
        [[sym("v-addv"), sym("h8"), 6, 7], 1316075750],
        [[sym("v-addv"), sym("s4"), 31, 30], 1320270815],
        [[sym("v-sminv"), sym("b16"), 0, 1], 1311877152],
        [[sym("v-sminv"), sym("h8"), 2, 3], 1316071522],
        [[sym("v-sminv"), sym("s4"), 4, 5], 1320265892],
        [[sym("v-sminv"), sym("b8"), 6, 7], 238135526],
        [[sym("v-smaxv"), sym("b16"), 31, 30], 1311812575],
        [[sym("v-smaxv"), sym("h4"), 8, 9], 242264360],
        [[sym("v-smaxv"), sym("s4"), 10, 11], 1320200554],
        [[sym("v-addp-d"), 31, 30], 1592900575],
        [[sym("v-faddp-d"), 1, 2], 2121324609],
        [[sym("v-dup-gpr"), sym("b8"), 0, 16], 234950144],
        [[sym("v-dup-gpr"), sym("b16"), 1, 17], 1308692001],
        [[sym("v-dup-gpr"), sym("h4"), 2, 3], 235015266],
        [[sym("v-dup-gpr"), sym("h8"), 4, 5], 1308757156],
        [[sym("v-dup-gpr"), sym("s2"), 6, 7], 235146470],
        [[sym("v-dup-gpr"), sym("s4"), 30, 0], 1308888094],
        [[sym("v-dup-gpr"), sym("d2"), 31, 16], 1309150751],
        [[sym("v-dup-elt"), sym("d2"), 0, 31, 0], 1309149152],
        [[sym("v-dup-elt"), sym("d2"), 1, 2, 1], 1310196801],
        [[sym("v-dup-elt"), sym("s4"), 3, 4, 3], 1310459011],
        [[sym("v-dup-elt"), sym("s2"), 5, 6, 0], 235144389],
        [[sym("v-dup-s"), 0, 1, 3], 1578894368],
        [[sym("v-dup-s"), 30, 31, 0], 1577322494],
        [[sym("v-dup-d"), 2, 3, 1], 1578632290],
        [[sym("v-dup-d"), 31, 30, 0], 1577584607],
        [[sym("v-umov-b"), 0, 1, 15], 236928032],
        [[sym("v-umov-b"), 16, 31, 0], 234962928],
        [[sym("v-umov-b"), 17, 31, 8], 236011505],
        [[sym("v-umov-h"), 2, 3, 7], 236862562],
        [[sym("v-umov-s"), 4, 5, 3], 236731556],
        [[sym("v-umov-d"), 6, 7, 1], 1310211302],
        [[sym("v-umov-d"), 16, 31, 0], 1309163504],
        [[sym("v-smov-b"), 0, 1, 15], 1310665760],
        [[sym("v-smov-b"), 16, 31, 0], 1308700656],
        [[sym("v-smov-h"), 2, 3, 7], 1310600290],
        [[sym("v-smov-s"), 4, 5, 3], 1310469284],
        [[sym("v-movi0"), 31], 1862329375],
        [[sym("v-movi0"), 0], 1862329344],
        [[sym("ldr-rq"), 0, 1, 2, 0], 1021470752],
        [[sym("ldr-rq"), 3, 4, 5, 1], 1021671555],
        [[sym("str-rq"), 6, 7, 8, 0], 1017669862],
        [[sym("str-rq"), 30, 16, 17, 1], 1018264094]
    ]

# NEON forms the A64 IR checker must reject: reserved or unknown arrangements, registers past 31, shifts outside
# 1..esize, lane indices past the 128-bit register (including ones whose product with the lane width would wrap a
# fixnum) and register-offset scales other than 0/1.
def xa_be_a64_neon_bad_forms():
    return [
        [sym("v-mul"), sym("d2"), 0, 1, 2],
        [sym("v-mla"), sym("d2"), 0, 1, 2],
        [sym("v-smin"), sym("d2"), 0, 1, 2],
        [sym("v-smax"), sym("d2"), 0, 1, 2],
        [sym("v-bsl"), sym("s4"), 0, 1, 2],
        [sym("v-addv"), sym("s2"), 0, 1],
        [sym("v-addv"), sym("d2"), 0, 1],
        [sym("v-sminv"), sym("d2"), 0, 1],
        [sym("v-orr"), sym("s4"), 0, 1, 2],
        [sym("v-fadd"), sym("b16"), 0, 1, 2],
        [sym("v-fmla"), sym("h8"), 0, 1, 2],
        [sym("v-add"), sym("q4"), 0, 1, 2],
        [sym("v-add"), sym("s4"), 32, 0, 0],
        [sym("v-ushr"), sym("b16"), 0, 1, 0],
        [sym("v-ushr"), sym("b16"), 0, 1, 9],
        [sym("v-usra"), sym("d2"), 0, 1, 65],
        [sym("v-dup-elt"), sym("d2"), 0, 1, 2],
        [sym("v-dup-elt"), sym("b16"), 0, 1, 16],
        [sym("v-umov-b"), 0, 1, 16],
        [sym("v-smov-s"), 0, 1, 4],
        [sym("v-dup-d"), 0, 1, 2],
        [sym("v-movi0"), 32],
        [sym("ldr-rq"), 0, 1, 2, 2],
        [sym("v-dup-gpr"), sym("x2"), 0, 1],
        [sym("v-mov"), 0, 32],
        [sym("v-umov-d"), 0, 1, 18014398509481984],
        [sym("v-umov-b"), 0, 1, 144115188075855872],
        [sym("v-dup-elt"), sym("d2"), 0, 1, 1152921504606846975]
    ]

# Collect the table entries whose encoding differs from LLVM or which the checker rejects.
def xa_be_a64_neon_enc_loop(tbl, acc):
    if (tbl is None):
        return reverse(acc)
    else:
        ins = head(head(tbl))
        want = nth(1, head(tbl))
        got = xa_be_a64_inst_word(ins, 0, {})
        errs = xa_be_a64_chk_one_inst(ins, 0, None)
        return xa_be_a64_neon_enc_loop(tail(tbl), (acc if (al_equal(got, want) and (errs is None)) else cons([ins, want, got, errs], acc)))

# Collect the forms of `forms` that the checker wrongly accepts.
def xa_be_a64_neon_bad_loop(forms, acc):
    if (forms is None):
        return reverse(acc)
    else:
        return xa_be_a64_neon_bad_loop(tail(forms), (cons(head(forms), acc) if (xa_be_a64_chk_one_inst(head(forms), 0, None) is None) else acc))

# Whether instruction `ins` matches `pat` element-wise, the symbol `_` matching any element.
def xa_be_a64_ins_match_p(ins, pat):
    if (pat is None):
        return al_bool((ins is None))
    elif (not pairp(ins)):
        return None
    elif (al_eq(head(pat), sym("_")) or al_equal(head(pat), head(ins))):
        return xa_be_a64_ins_match_p(tail(ins), tail(pat))
    else:
        return None

# Whether some instruction of `ir` matches `pat` (see xa-be-a64-ins-match-p).
def xa_be_a64_ir_match_p(ir, pat):
    if (ir is None):
        return None
    elif al_truthy(xa_be_a64_ins_match_p(head(ir), pat)):
        return True
    else:
        return xa_be_a64_ir_match_p(tail(ir), pat)

# Concatenate a module's per-function IR lists.
def xa_be_a64_neon_cat_irs(irs, acc):
    if (irs is None):
        return acc
    else:
        return xa_be_a64_neon_cat_irs(tail(irs), xa_append_fast(acc, head(irs)))

# Collect the patterns no instruction of `ir` matches.
def xa_be_a64_neon_missing_loop(ir, pats, acc):
    if (pats is None):
        return reverse(acc)
    else:
        return xa_be_a64_neon_missing_loop(ir, tail(pats), (acc if al_truthy(xa_be_a64_ir_match_p(ir, head(pats))) else cons(head(pats), acc)))

# AIR module whose f64x2/f32x4/i32x4/u8x16 `v.*` ops must take their NEON forms (i64x2 multiply and multiply-add keep
# the lane emulation); its execution counterpart is the NEON step of tests/run_air_m5a_selftest.aln.
def xa_be_a64_neon_selftest_src():
    return "(air-module a64_neon (attrs privileged)\n     (func n_f64 ((p ptr)) -> (f64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n         (= (b (vec f64 2)) (v.load (type (vec f64 2)) p (i 16)))\n         (= (c (vec f64 2)) (v.fma a b a))\n         (= (d (vec f64 2)) (v.mul c b))\n         (= (e (vec f64 2)) (v.add d a))\n         (= (z (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 0.0)))\n         (= (q (vec f64 2)) (v.cmpeq e z))\n         (v.store (type (vec f64 2)) p (i 32) q)\n         (= (k (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n         (v.store (type (vec f64 2)) p (i 48) k)\n         (= (h f64) (v.extract (type f64) e (i 1)))\n         (= (s f64) (v.reduce (sym add) (type (vec f64 2)) e))\n         (= (dv (vec f64 2)) (v.div e b))\n         (= (sq (vec f64 2)) (v.sqrt dv))\n         (v.store (type (vec f64 2)) p (i 64) sq)\n         (= (r f64) (l.fadd s h))\n         (ret r)))\n     (func n_f32 ((p ptr)) -> (f32)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f32 4)) (v.load (type (vec f32 4)) p (i 0)))\n         (= (b (vec f32 4)) (v.fma a a a))\n         (= (w (vec f64 2)) (v.widen (type (vec f64 2)) b))\n         (v.store (type (vec f64 2)) p (i 16) w)\n         (= (s f32) (v.reduce (sym add) (type (vec f32 4)) b))\n         (ret s)))\n     (func n_i32 ((p ptr) (k i64)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr) (k i64))\n         (= (a (vec i32 4)) (v.load (type (vec i32 4)) p k))\n         (= (b (vec i32 4)) (v.mul a a))\n         (= (c (vec i32 4)) (v.fma a b a))\n         (= (d (vec i32 4)) (v.add c b))\n         (= (w (vec i64 2)) (v.widen (type (vec i64 2)) d))\n         (v.store (type (vec i64 2)) p k w)\n         (= (e i32) (v.extract (type i32) d (i 2)))\n         (= (s i32) (v.reduce (sym add) (type (vec i32 4)) d))\n         (= (s64 i64) (l.sext (type i64) s))\n         (= (e64 i64) (l.sext (type i64) e))\n         (= (r i64) (l.add s64 e64))\n         (ret r)))\n     (func n_u8 ((p ptr) (tg i64)) -> (i64)\n       (attrs (effects read) noguard)\n       (block b0 ((p ptr) (tg i64))\n         (= (tv (vec i8 16)) (v.broadcast (type (vec i8 16)) tg))\n         (= (a (vec i8 16)) (v.load (type (vec i8 16)) p (i 0)))\n         (= (e (vec i8 16)) (v.cmpeq a tv))\n         (= (g (vec i8 16)) (v.cmpgt tv a))\n         (= (o (vec i8 16)) (v.or e g))\n         (= (m i64) (v.movemask (type (vec i8 16)) o))\n         (= (lo i8) (v.reduce (sym min) (type (vec i8 16)) e))\n         (= (hi i8) (v.reduce (sym max) (type (vec i8 16)) e))\n         (= (lo64 i64) (l.sext (type i64) lo))\n         (= (hi64 i64) (l.sext (type i64) hi))\n         (= (r1 i64) (l.add m lo64))\n         (= (r i64) (l.add r1 hi64))\n         (ret r)))\n     (func n_i64 ((p ptr)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n         (= (b (vec i64 2)) (v.mul a a))\n         (v.store (type (vec i64 2)) p (i 16) b)\n         (= (c (vec i64 2)) (v.fma a b a))\n         (v.store (type (vec i64 2)) p (i 32) c)\n         (= (x i64) (v.extract (type i64) b (i 1)))\n         (= (s i64) (v.reduce (sym add) (type (vec i64 2)) a))\n         (= (r i64) (l.add s x))\n         (ret r))))"

# NEON instruction shapes the lowering of xa-be-a64-neon-selftest-src must produce (`_` = any operand).
def xa_be_a64_neon_lower_pats():
    return [
        [sym("v-fmla"), sym("d2"), sym("_"), sym("_"), sym("_")],
        [sym("v-fmul"), sym("d2"), sym("_"), sym("_"), sym("_")],
        [sym("v-fadd"), sym("d2"), sym("_"), sym("_"), sym("_")],
        [sym("v-fcmeq"), sym("d2"), sym("_"), sym("_"), sym("_")],
        [sym("v-movi0"), sym("_")],
        [sym("v-dup-d"), sym("_"), sym("_"), 1],
        [sym("v-dup-elt"), sym("d2"), sym("_"), 31, 0],
        [sym("v-faddp-d"), sym("_"), sym("_")],
        [sym("v-fmla"), sym("s4"), sym("_"), sym("_"), sym("_")],
        [sym("v-fcvtl"), sym("_"), sym("_")],
        [sym("v-fcvtl2"), 30, sym("_")],
        [sym("fcvt-sd"), sym("_"), 31],
        [sym("v-mul"), sym("s4"), sym("_"), sym("_"), sym("_")],
        [sym("v-mla"), sym("s4"), sym("_"), sym("_"), sym("_")],
        [sym("v-add"), sym("s4"), sym("_"), sym("_"), sym("_")],
        [sym("v-sxtl"), sym("_"), sym("_")],
        [sym("v-smov-s"), sym("_"), sym("_"), 2],
        [sym("v-addv"), sym("s4"), 31, sym("_")],
        [sym("v-smov-s"), sym("_"), 31, 0],
        [sym("v-dup-gpr"), sym("b16"), sym("_"), sym("_")],
        [sym("v-cmeq"), sym("b16"), sym("_"), sym("_"), sym("_")],
        [sym("v-cmgt"), sym("b16"), sym("_"), sym("_"), sym("_")],
        [sym("v-orr"), sym("b16"), sym("_"), sym("_"), sym("_")],
        [sym("v-ushr"), sym("b16"), 31, sym("_"), 7],
        [sym("v-usra"), sym("h8"), 31, 31, 7],
        [sym("v-usra"), sym("s4"), 31, 31, 14],
        [sym("v-usra"), sym("d2"), 31, 31, 28],
        [sym("v-umov-b"), sym("_"), 31, 0],
        [sym("v-umov-b"), 17, 31, 8],
        [sym("add-r-lsl"), sym("_"), sym("_"), 17, 8],
        [sym("v-sminv"), sym("b16"), 31, sym("_")],
        [sym("v-smaxv"), sym("b16"), 31, sym("_")],
        [sym("v-smov-b"), sym("_"), 31, 0],
        [sym("v-addp-d"), 31, sym("_")],
        [sym("v-umov-d"), sym("_"), 31, 0],
        [sym("v-umov-d"), sym("_"), sym("_"), 1],
        [sym("v-fdiv"), sym("d2"), sym("_"), sym("_"), sym("_")],
        [sym("v-fsqrt"), sym("d2"), sym("_"), sym("_")]
    ]

# Compile the NEON self-test module (full or fast RA) and return the problems: a compile error, the lowering shapes
# it lacks, or an i64x2 multiply / multiply-add that left the lane emulation.
def xa_be_a64_neon_lower_check(fast_p):
    pr = xa_air_parse_str(xa_be_a64_neon_selftest_src())
    cr = (
        xa_be_a64_compile_mod_opts(tail(pr), {}, xa_cmod_new(), fast_p, True)
        if al_truthy(head(pr))
        else xa_air_err(("parse: " + str(tail(pr))))
    )
    ir = (None if al_truthy(xa_air_err_p(cr)) else xa_be_a64_neon_cat_irs(nth(0, tail(cr)), None))
    if al_truthy(xa_air_err_p(cr)):
        return [sym("compile"), tail(cr)]
    elif (al_truthy(xa_be_a64_ir_match_p(ir, [sym("v-mul"), sym("d2"), sym("_"), sym("_"), sym("_")])) or
        al_truthy(xa_be_a64_ir_match_p(ir, [sym("v-mla"), sym("d2"), sym("_"), sym("_"), sym("_")]))):
        return [sym("i64-mul-not-emulated")]
    else:
        return xa_be_a64_neon_missing_loop(ir, (
            xa_be_a64_neon_lower_pats()
            if al_truthy(fast_p)
            else cons(
                [sym("ldr-rq"), sym("_"), sym("_"), sym("_"), 0],
                cons([sym("str-rq"), sym("_"), sym("_"), sym("_"), 0], xa_be_a64_neon_lower_pats())
            )
        ), None)

# AArch64 NEON self-test: LLVM-checked encodings, checker rejections, and the NEON shapes of the v.* lowering under
# both register allocators (i64x2 multiply stays emulated). Returns t or raises with the failures.
def xa_be_a64_neon_selftest():
    enc_bad = xa_be_a64_neon_enc_loop(xa_be_a64_neon_enc_table(), None)
    chk_bad = xa_be_a64_neon_bad_loop(xa_be_a64_neon_bad_forms(), None)
    full_bad = xa_be_a64_neon_lower_check(None)
    fast_bad = xa_be_a64_neon_lower_check(True)
    if ((enc_bad is None) and (chk_bad is None) and (full_bad is None) and (fast_bad is None)):
        return True
    else:
        raise RuntimeError(("a64 NEON selftest failed: " + format_sexp([sym("enc"), enc_bad, sym("chk"), chk_bad, sym("full"), full_bad, sym("fast"), fast_bad])))

# Selftest helper: generate dense AIR switch arm text `(k (blk))` for keys lo..hi-1.
def xa_be_a64_jtbl_arms_text(k, hi, blk, acc):
    if (k >= hi):
        return string_join(reverse(acc), " ")
    else:
        return xa_be_a64_jtbl_arms_text(al_wrap((k + 1)), hi, blk, cons(("(" + (str(k) + (" (" + (blk + "))")))), acc))

# Selftest helper: true when an AArch64 IR list contains `(cmp-i _ imm)`.
def xa_be_a64_ir_has_cmp_i_p(ir, imm):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_eq(head(head(ir)), sym("cmp-i")) and al_equal(nth(2, head(ir)), imm)):
        return True
    else:
        return xa_be_a64_ir_has_cmp_i_p(tail(ir), imm)

# Self-test for AArch64 cold-safepoint l.alloc, direct jump-tables (incl. i8 mask safety),
# shifted-reg/madd/cmp-select isel fusions, new D/Q pair + shifted-ALU encodings, and peephole wins.
def xa_be_a64_p4_codegen_selftest():
    _exact_armv8_word_encodings_vals = xa_be_a64_p4_codegen_selftest_exact_armv8_word_encodings()
    enc_ok = head(_exact_armv8_word_encodings_vals)
    csp_ok = nth(1, _exact_armv8_word_encodings_vals)
    jt_ok = nth(2, _exact_armv8_word_encodings_vals)
    fus_ok = nth(3, _exact_armv8_word_encodings_vals)
    _peephole_unit_checks_jump_vals = xa_be_a64_p4_codegen_selftest_peephole_unit_checks_jump()
    p_out = head(_peephole_unit_checks_jump_vals)
    peep_ok = nth(1, _peephole_unit_checks_jump_vals)
    peep_snd_ok = nth(2, _peephole_unit_checks_jump_vals)
    bad_ldp = nth(3, _peephole_unit_checks_jump_vals)
    if (al_truthy(enc_ok) and
        al_truthy(csp_ok) and
        al_truthy(jt_ok) and
        al_truthy(fus_ok) and
        al_truthy(peep_ok) and
        al_truthy(peep_snd_ok) and
        (head(bad_ldp) is None)):
        return True
    else:
        raise RuntimeError(("a64 p4 codegen selftest failed: " + format_sexp(
    [
        sym("enc"),
        enc_ok,
        sym("csp"),
        csp_ok,
        sym("jt"),
        jt_ok,
        sym("fus"),
        fus_ok,
        sym("peep"),
        peep_ok,
        sym("peep-snd"),
        peep_snd_ok,
        sym("bad-ldp"),
        head(bad_ldp),
        sym("p-out"),
        p_out
    ]
)))

# Check segment of `xa-be-a64-p4-codegen-selftest`: Exact ARMv8 word encodings verified against objdump
# Evaluates bindings `enc-ok` through `fus-ok` in order and returns the list (enc-ok csp-ok jt-ok fus-ok) consumed by later checks.
# local
def xa_be_a64_p4_codegen_selftest_exact_armv8_word_encodings():
    enc_ok = (
        al_bool(al_num_eq(xa_be_a64_inst_word([sym("stp-d-off"), 8, 9, 29, -2], 0, None), 1832855464)) and
        (
            al_bool(al_num_eq(xa_be_a64_inst_word([sym("ldp-d-off"), 8, 9, 29, -2], 0, None), 1837049768)) and
            (
                al_bool(al_num_eq(xa_be_a64_inst_word([sym("stp-q-off"), 0, 1, 0, 2], 0, None), 2902524928)) and
                (
                    al_bool(al_num_eq(xa_be_a64_inst_word([sym("ldp-q-off"), 0, 1, 1, -2], 0, None), 2910782496)) and
                    (
                        al_bool(al_num_eq(xa_be_a64_inst_word([sym("add-r-lsr"), 0, 1, 2, 5], 0, None), 2336363552)) and
                        (
                            al_bool(al_num_eq(xa_be_a64_inst_word([sym("add-r-asr"), 0, 1, 2, 5], 0, None), 2340557856)) and
                            (
                                al_bool(al_num_eq(xa_be_a64_inst_word([sym("sub-r-lsr"), 0, 1, 2, 5], 0, None), 3410105376)) and
                                (
                                    al_bool(al_num_eq(xa_be_a64_inst_word([sym("sub-r-asr"), 0, 1, 2, 5], 0, None), 3414299680)) and
                                    (
                                        al_bool(al_num_eq(xa_be_a64_inst_word([sym("and-r-lsl"), 0, 1, 2, 5], 0, None), 2315392032)) and
                                        (
                                            al_bool(al_num_eq(xa_be_a64_inst_word([sym("and-r-lsr"), 0, 1, 2, 5], 0, None), 2319586336)) and
                                            (
                                                al_bool(al_num_eq(xa_be_a64_inst_word([sym("and-r-asr"), 0, 1, 2, 5], 0, None), 2323780640)) and
                                                (
                                                    al_bool(al_num_eq(xa_be_a64_inst_word([sym("orr-r-lsl"), 0, 1, 2, 5], 0, None), 2852262944)) and
                                                    (
                                                        al_bool(al_num_eq(xa_be_a64_inst_word([sym("orr-r-lsr"), 0, 1, 2, 5], 0, None), 2856457248)) and
                                                        (
                                                            al_bool(al_num_eq(xa_be_a64_inst_word([sym("orr-r-asr"), 0, 1, 2, 5], 0, None), 2860651552)) and
                                                            (
                                                                al_bool(al_num_eq(xa_be_a64_inst_word([sym("eor-r-lsl"), 0, 1, 2, 5], 0, None), 3389133856)) and
                                                                (
                                                                    al_bool(al_num_eq(xa_be_a64_inst_word([sym("eor-r-lsr"), 0, 1, 2, 5], 0, None), 3393328160)) and
                                                                    al_bool(al_num_eq(xa_be_a64_inst_word([sym("eor-r-asr"), 0, 1, 2, 5], 0, None), 3397522464))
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
    csp_src = "(air-module a64_csp_test\n              (func cons5 ((a val) (b val) (c val) (d val) (e val) (f f64)) -> (val f64)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((a val) (b val) (c val) (d val) (e val) (f f64))\n                  (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p1 (i 8) a)\n                  (l.store (type val) p1 (i 16) b)\n                  (= (v1 val) (l.tag p1 (i 1)))\n                  (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p2 (i 8) c)\n                  (l.store (type val) p2 (i 16) d)\n                  (= (v2 val) (l.tag p2 (i 1)))\n                  (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p3 (i 8) v1)\n                  (l.store (type val) p3 (i 16) e)\n                  (= (v3 val) (l.tag p3 (i 1)))\n                  (= (p4 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p4 (i 8) v2)\n                  (l.store (type val) p4 (i 16) v3)\n                  (= (v4 val) (l.tag p4 (i 1)))\n                  (ret v4 f))))"
    csp_pr = xa_air_parse_str(csp_src)
    csp_mod = (tail(csp_pr) if al_truthy(head(csp_pr)) else raise_err(("a64 csp parse: " + tail(csp_pr))))
    csp_tgt = xa_air_ra_target_a64()
    csp_mir = xa_be_a64_build_mir(head(xa_air_mod_funcs(csp_mod)), csp_tgt)
    csp_ra = xa_air_ra_allocate_opts(nth(0, csp_mir), csp_tgt, True)
    csp_cr = xa_be_a64_compile_mod_opts(csp_mod, {}, xa_cmod_new(), None, True)
    csp_ir = (None if al_truthy(xa_air_err_p(csp_cr)) else nth(0, nth(0, tail(csp_cr))))
    csp_ok = (
        (
            (
                xa_be_a64_ir_has_op_p(csp_ir, sym("stp-off"))
                if al_truthy(xa_be_a64_ir_has_op_p(csp_ir, sym("bl")))
                else None
            )
            if pairp(xa_air_ra_res_save_plan(csp_ra))
            else None
        )
        if (not al_truthy(xa_air_err_p(csp_cr)))
        else None
    )
    jtbl_src = string_join(
        [
            "(air-module a64_jtbl_mask",
            "(func sw_i8 ((a i8)) -> (i64) (block entry ((a i8))",
            "(= (x i8) (l.and a (i 128))) (switch x",
            xa_be_a64_jtbl_arms_text(0, 64, "b0", None),
            "(128 (b1)) (default (bd)))) (block b0 () (ret (i 10))) (block b1 () (ret (i 128)))",
            "(block bd () (ret (i 42))))",
            "(func sw_i64 ((a i64)) -> (i64) (block entry ((a i64))",
            "(= (x i64) (l.and a (i 7))) (switch x",
            xa_be_a64_jtbl_arms_text(0, 8, "b0", None),
            "(default (bd)))) (block b0 () (ret (i 1))) (block bd () (ret (i 2)))))"
        ],
        " "
    )
    jt_pr = xa_air_parse_str(jtbl_src)
    jt_cr = (
        xa_be_a64_compile_mod_opts(tail(jt_pr), {}, xa_cmod_new(), None, True)
        if al_truthy(head(jt_pr))
        else xa_air_err("jt parse")
    )
    jt_irs = (None if al_truthy(xa_air_err_p(jt_cr)) else nth(0, tail(jt_cr)))
    jt_ok = (
        (
            (
                (
                    (
                        al_bool((not al_truthy(xa_be_a64_ir_has_cmp_i_p(nth(1, jt_irs), 8))))
                        if al_truthy(xa_be_a64_ir_has_op_p(nth(1, jt_irs), sym("ldr-rx")))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_cmp_i_p(nth(0, jt_irs), 129))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_op_p(nth(0, jt_irs), sym("ldr-rx")))
                else None
            )
            if pairp(tail(jt_irs))
            else None
        )
        if pairp(jt_irs)
        else None
    )
    fus_src = "(air-module a64_fus_test\n              (func fus_all ((a i64) (b i64) (c i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((a i64) (b i64) (c i64))\n                  (= (lt b1) (l.ult a (i 4)))\n                  (= (cl i64) (l.select lt a (i 4)))\n                  (= (sh i64) (l.shl b (i 5)))\n                  (= (xr i64) (l.xor cl sh))\n                  (= (sh2 i64) (l.shr xr (i 16)))\n                  (= (bf i64) (l.and sh2 (i 127)))\n                  (= (p1 i64) (l.mul a b))\n                  (= (m1 i64) (l.add p1 bf))\n                  (= (p2 i64) (l.mul b c))\n                  (= (m2 i64) (l.sub m1 p2))\n                  (= (ng i64) (l.sub (i 0) m2))\n                  (ret ng))))"
    fus_pr = xa_air_parse_str(fus_src)
    fus_cr = (
        xa_be_a64_compile_mod_opts(tail(fus_pr), {}, xa_cmod_new(), None, True)
        if al_truthy(head(fus_pr))
        else xa_air_err("fus parse")
    )
    fus_ir = (None if al_truthy(xa_air_err_p(fus_cr)) else nth(0, nth(0, tail(fus_cr))))
    fus_ok = (
        (
            (
                (
                    (
                        (
                            (
                                xa_be_a64_ir_has_op_p(fus_ir, sym("neg-r"))
                                if al_truthy(xa_be_a64_ir_has_op_p(fus_ir, sym("msub")))
                                else None
                            )
                            if al_truthy(xa_be_a64_ir_has_op_p(fus_ir, sym("madd")))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_op_p(fus_ir, sym("ubfm")))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_op_p(fus_ir, sym("eor-r-lsl")))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_op_p(fus_ir, sym("csel")))
                else None
            )
            if (not al_truthy(xa_be_a64_ir_has_op_p(fus_ir, sym("cset"))))
            else None
        )
        if (not al_truthy(xa_air_err_p(fus_cr)))
        else None
    )
    return [enc_ok, csp_ok, jt_ok, fus_ok]

# Check segment of `xa-be-a64-p4-codegen-selftest`: Peephole unit checks (jump-thread, mov-op/mem fwd, retarget, ubfx, ext-m, tst->tbz, mov...
# Evaluates bindings `p-out` through `bad-ldp` in order and returns the list (p-out peep-ok peep-snd-ok bad-ldp) consumed by later checks.
# local
def xa_be_a64_p4_codegen_selftest_peephole_unit_checks_jump():
    p_out = xa_be_a64_peephole(
        [
            [sym("lbl"), "p4_fn"],
            [sym("mov-rr"), 1, 0],
            [sym("and-bm"), 1, 1, 0, 2],
            [sym("add-i"), 2, 0, 14],
            [sym("add-i"), 2, 0, 14],
            [sym("movz"), 16, 6152, 0],
            [sym("movz"), 16, 6152, 0],
            [sym("ubfm"), 3, 0, 16, 63],
            [sym("and-bm"), 3, 3, 0, 6],
            [sym("v-smov-b"), 4, 0, 0],
            [sym("sbfm"), 4, 4, 0, 7],
            [sym("add-i"), 5, 0, 1],
            [sym("mov-rr"), 6, 5],
            [sym("mov-rr"), 5, 1],
            [sym("str-x"), 16, 2, 24],
            [sym("str-x"), 4, 2, 40],
            [sym("str-x"), 6, 2, 56],
            [sym("str-x"), 5, 2, 72],
            [sym("tst-bm"), 0, 61, 0],
            [sym("bcond"), "eq", 101],
            [sym("lbl"), 100],
            [sym("b"), 102],
            [sym("lbl"), 101],
            [sym("stur-q"), 30, 29, -32],
            [sym("ldur-q"), 30, 29, -32],
            [sym("ldur-q"), 1, 0, 0],
            [sym("ldur-q"), 2, 0, 16],
            [sym("ldur-x"), 0, 0, 0],
            [sym("ldur-x"), 1, 0, 8],
            [sym("stur-x"), 1, 2, 8],
            [sym("stur-x"), 3, 2, 16],
            [sym("add-r"), 7, 0, 1],
            [sym("ldur-x"), 7, 7, 0],
            [sym("add-r-lsl"), 8, 0, 1, 3],
            [sym("ldur-x"), 8, 8, 0],
            [sym("mov-rr"), 2, 1],
            [sym("cmp-i"), 2, 7],
            [sym("bcond"), "eq", 102],
            [sym("and-bm"), 2, 2, 0, 2],
            [sym("mov-rr"), 16, 2],
            [sym("stur-x"), 16, 29, -48],
            [sym("lbl"), 102],
            [sym("movz"), 0, 7, 0],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    ld65k = reverse(xa_be_a64_emit_load_off_onto(sym("x"), 16, 28, 65496, 17, None))
    peep_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    xa_be_a64_ir_has_exact_op_p(ld65k, [sym("ldr-x"), 16, 16, 4056])
                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(ld65k, [sym("add-i12"), 16, 28, 15]))
                                                                                    else None
                                                                                )
                                                                                if al_num_eq(xa_list_len(ld65k), 2)
                                                                                else None
                                                                            )
                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("and-bm"), 2, 1, 0, 2]))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("cmp-i"), 1, 7]))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("ldr-rx"), 8, 0, 1, 1]))
                                                                    else None
                                                                )
                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("ldr-rx"), 7, 0, 1, 0]))
                                                                else None
                                                            )
                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("stur-x"), 2, 29, -48]))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("stp-off"), 1, 3, 2, 1]))
                                                        else None
                                                    )
                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("ldur-x"), 1, 0, 8]))
                                                    else None
                                                )
                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("ldur-x"), 0, 0, 0]))
                                                else None
                                            )
                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("ldp-q-off"), 1, 2, 0, 0]))
                                            else None
                                        )
                                        if (not al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("ldur-q"), 30, 29, -32])))
                                        else None
                                    )
                                    if (not al_truthy(xa_be_a64_ir_has_op_p(p_out, sym("tst-bm"))))
                                    else None
                                )
                                if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("tbnz"), 0, 3, 102]))
                                else None
                            )
                            if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("add-i"), 6, 0, 1]))
                            else None
                        )
                        if (not al_truthy(xa_be_a64_ir_has_op_p(p_out, sym("sbfm"))))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("ubfm"), 3, 0, 16, 22]))
                    else None
                )
                if al_num_eq(xa_be_a64_ir_count_op_loop(p_out, sym("movz"), 0), 2)
                else None
            )
            if al_num_eq(xa_be_a64_ir_count_op_loop(p_out, sym("add-i"), 0), 2)
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(p_out, [sym("and-bm"), 1, 0, 0, 2]))
        else None
    )
    p_b_x16 = xa_be_a64_peephole(
        [
            [sym("lbl"), "f_bx16"],
            [sym("mov-rr"), 16, 1],
            [sym("stur-x"), 2, 16, 0],
            [sym("b"), 10],
            [sym("lbl"), 20],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("mov-rr"), 0, 16],
            [sym("ret")]
        ]
    )
    p_b_rx17 = xa_be_a64_peephole(
        [
            [sym("lbl"), "f_brx17"],
            [sym("add-r-lsl"), 17, 20, 3, 3],
            [sym("stur-x"), 16, 17, 0],
            [sym("b"), 12],
            [sym("lbl"), 22],
            [sym("ret")],
            [sym("lbl"), 12],
            [sym("add-i"), 0, 17, 16],
            [sym("ret")]
        ]
    )
    p_ovl_q = xa_be_a64_peephole(
        [
            [sym("lbl"), "f_ovlq"],
            [sym("stur-q"), 0, 29, -64],
            [sym("stur-q"), 1, 29, -72],
            [sym("ldur-q"), 0, 29, -64],
            [sym("ret")]
        ]
    )
    p_ovl_x = xa_be_a64_peephole(
        [
            [sym("lbl"), "f_ovlx"],
            [sym("stur-x"), 0, 29, -16],
            [sym("stur-x"), 1, 29, -20],
            [sym("ldur-x"), 0, 29, -16],
            [sym("ret")]
        ]
    )
    peep_snd_ok = (
        (
            (
                (
                    (
                        xa_be_a64_ins_fp_below_p([sym("ldr-rx"), 1, 2, 29, 0], -8)
                        if al_truthy(xa_be_a64_ins_fp_below_p([sym("add-r"), 1, 2, 29], -8))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(p_ovl_x, [sym("ldur-x"), 0, 29, -16]))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(p_ovl_q, [sym("ldur-q"), 0, 29, -64]))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_exact_op_p(p_b_rx17, [sym("add-r-lsl"), 17, 20, 3, 3]))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(p_b_x16, [sym("mov-rr"), 16, 1]))
        else None
    )
    bad_ldp = xa_be_a64_check_ir_opts(
        [[sym("lbl"), "f"], [sym("ldp-off"), 1, 1, 29, -2], [sym("ret")]],
        None,
        0,
        True
    )
    return [p_out, peep_ok, peep_snd_ok, bad_ldp]

# Self-test for Round 2 AArch64 encodings, fast bitmask encoder, peephole/liveness DCE/retarget/fusions,
# 1-apart LDP/STP + xzr STP pairing, isel (`csinc`/`csinv`/`cmp-i12`/`adds-i12`), shared epilogue, and MV clamp fix.
def xa_be_a64_r2_codegen_selftest():
    _exact_armv8_word_encodings_vals = xa_be_a64_r2_codegen_selftest_exact_armv8_word_encodings()
    enc_ok = head(_exact_armv8_word_encodings_vals)
    adr_ok = nth(1, _exact_armv8_word_encodings_vals)
    bm_ok = nth(2, _exact_armv8_word_encodings_vals)
    r2_p = nth(3, _exact_armv8_word_encodings_vals)
    peep2_ok = nth(4, _exact_armv8_word_encodings_vals)
    _full_air_l_compilation_vals = xa_be_a64_r2_codegen_selftest_full_air_l_compilation()
    ir_isel = head(_full_air_l_compilation_vals)
    ir_epi = nth(1, _full_air_l_compilation_vals)
    isel_ok = nth(2, _full_air_l_compilation_vals)
    bad_aadd = nth(3, _full_air_l_compilation_vals)
    bad_astr = nth(4, _full_air_l_compilation_vals)
    bad_cmps = nth(5, _full_air_l_compilation_vals)
    rev_hp = nth(6, _full_air_l_compilation_vals)
    rev_fl = nth(7, _full_air_l_compilation_vals)
    rev_al = nth(8, _full_air_l_compilation_vals)
    rev_tr = nth(9, _full_air_l_compilation_vals)
    rev_gc_bl = nth(10, _full_air_l_compilation_vals)
    rev_gc_tr = nth(11, _full_air_l_compilation_vals)
    rev_fp_mv = nth(12, _full_air_l_compilation_vals)
    _g_x29_derived_registers_vals = xa_be_a64_r2_codegen_selftest_x29_derived()
    rev_fp_sub = head(_g_x29_derived_registers_vals)
    rev_xzr = nth(1, _g_x29_derived_registers_vals)
    rev_fp_alias = nth(2, _g_x29_derived_registers_vals)
    rev_fp_off = nth(3, _g_x29_derived_registers_vals)
    rev_fp_loop = nth(4, _g_x29_derived_registers_vals)
    rev_ok = xa_be_a64_r2_codegen_selftest_rev_ok(rev_hp, rev_fl, rev_al, rev_tr, rev_gc_bl, rev_gc_tr, rev_fp_mv, rev_fp_sub, rev_xzr, rev_fp_alias, rev_fp_off, rev_fp_loop)
    if (al_truthy(enc_ok) and
        al_truthy(adr_ok) and
        al_truthy(bm_ok) and
        al_truthy(peep2_ok) and
        al_truthy(isel_ok) and
        al_truthy(rev_ok) and
        (head(bad_aadd) is None) and
        (head(bad_astr) is None) and
        (head(bad_cmps) is None)):
        return True
    else:
        raise RuntimeError(("a64 r2 codegen selftest failed: " + format_sexp(
    [
        sym("enc"),
        enc_ok,
        sym("adr"),
        adr_ok,
        sym("bm"),
        bm_ok,
        sym("peep2"),
        peep2_ok,
        sym("isel"),
        isel_ok,
        sym("rev"),
        rev_ok,
        sym("baadd"),
        head(bad_aadd),
        sym("bastr"),
        head(bad_astr),
        sym("bcmps"),
        head(bad_cmps),
        sym("r2-p"),
        r2_p,
        sym("rev-hp"),
        rev_hp,
        sym("rev-fl"),
        rev_fl,
        sym("rev-al"),
        rev_al,
        sym("rev-tr"),
        rev_tr,
        sym("ir-isel"),
        ir_isel,
        sym("ir-epi"),
        ir_epi
    ]
)))

# Check segment of `xa-be-a64-r2-codegen-selftest`: Exact ARMv8 word encodings verified against GNU objdump -D -b binary -m aarch64
# Evaluates bindings `enc-ok` through `peep2-ok` in order and returns the list (enc-ok adr-ok bm-ok r2-p peep2-ok) consumed by later checks.
# local
def xa_be_a64_r2_codegen_selftest_exact_armv8_word_encodings():
    enc_ok = (
        al_bool(al_num_eq(xa_be_a64_inst_word([sym("csinc"), 0, 1, 2, "eq"], 0, None), 2592212000)) and
        (
            al_bool(al_num_eq(xa_be_a64_inst_word([sym("csinv"), 0, 1, 2, "ne"], 0, None), 3665956896)) and
            (
                al_bool(al_num_eq(xa_be_a64_inst_word([sym("csneg"), 0, 1, 1, "ge"], 0, None), 3665929248)) and
                (
                    al_bool(al_num_eq(xa_be_a64_inst_word([sym("cmp-i12"), 0, 1], 0, None), 4047504415)) and
                    (
                        al_bool(al_num_eq(xa_be_a64_inst_word([sym("cmn-i12"), 0, 1], 0, None), 2973762591)) and
                        (
                            al_bool(al_num_eq(xa_be_a64_inst_word([sym("adds-i12"), 0, 1, 1], 0, None), 2973762592)) and
                            (
                                al_bool(al_num_eq(xa_be_a64_inst_word([sym("subs-i12"), 0, 1, 1], 0, None), 4047504416)) and
                                (
                                    al_bool(al_num_eq(xa_be_a64_inst_word([sym("cmp-r-lsl"), 0, 1, 3], 0, None), 3942714399)) and
                                    (
                                        al_bool(al_num_eq(xa_be_a64_inst_word([sym("cmp-r-lsr"), 0, 1, 3], 0, None), 3946908703)) and
                                        (
                                            al_bool(al_num_eq(xa_be_a64_inst_word([sym("cmp-r-asr"), 0, 1, 3], 0, None), 3951103007)) and
                                            (
                                                al_bool(al_num_eq(xa_be_a64_inst_word([sym("tst-r-lsl"), 0, 1, 3], 0, None), 3925937183)) and
                                                (
                                                    al_bool(al_num_eq(xa_be_a64_inst_word([sym("tst-r-lsr"), 0, 1, 3], 0, None), 3930131487)) and
                                                    (
                                                        al_bool(al_num_eq(xa_be_a64_inst_word([sym("tst-r-asr"), 0, 1, 3], 0, None), 3934325791)) and
                                                        al_bool(al_num_eq(xa_be_a64_inst_word([sym("bic-r"), 0, 1, 2], 0, None), 2317484064))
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
    lbls_a = map_put({}, "rt_val_t", cons(4259856, None))
    w_aldr = xa_be_a64_adrp_ldr_words(0, "rt_val_t", 4194480, lbls_a)
    w_aadd = xa_be_a64_adrp_add_words(0, "rt_val_t", 5, 4194480, lbls_a)
    w_astr = xa_be_a64_adrp_str_words(1, 2, "rt_val_t", 4194480, lbls_a)
    xao_exp = xa_be_a64_xao_widen_ext_bcond(
        [
            [sym("adr-ldr-x"), 0, "rt_val_t"],
            [sym("adr-lbl-add"), 1, "xstr_0", 2],
            [sym("adr-str-x"), 3, 4, "rt_val_t"]
        ],
        {},
        None
    )
    adr_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        xa_be_a64_ir_has_exact_op_p(xao_exp, [sym("str-x"), 3, 4, 0])
                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(xao_exp, [sym("add-i"), 1, 1, 2]))
                                        else None
                                    )
                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(xao_exp, [sym("ldr-x"), 0, 0, 0]))
                                    else None
                                )
                                if al_truthy(xa_be_a64_ir_has_exact_op_p(xao_exp, [sym("adr-lbl"), 0, "rt_val_t"]))
                                else None
                            )
                            if al_num_eq(tail(w_astr), 4177528897)
                            else None
                        )
                        if al_num_eq(head(w_astr), 2415919234)
                        else None
                    )
                    if al_num_eq(tail(w_aadd), 2432717824)
                    else None
                )
                if al_num_eq(head(w_aadd), 2415919232)
                else None
            )
            if al_num_eq(tail(w_aldr), 4181723136)
            else None
        )
        if al_num_eq(head(w_aldr), 2415919232)
        else None
    )
    bm_ok = (
        al_equal(xa_be_a64_encode_bitmask(7), [1, 0, 2]) and
        (
            al_equal(xa_be_a64_encode_bitmask(-8), [1, 61, 60]) and
            (
                al_equal(xa_be_a64_encode_bitmask(15), [1, 0, 3]) and
                (
                    al_equal(xa_be_a64_encode_bitmask(-16), [1, 60, 59]) and
                    (
                        al_equal(xa_be_a64_encode_bitmask(255), [1, 0, 7]) and
                        (
                            al_equal(xa_be_a64_encode_bitmask(65535), [1, 0, 15]) and
                            (
                                al_equal(xa_be_a64_encode_bitmask(4294967295), [1, 0, 31]) and
                                (
                                    al_equal(xa_be_a64_encode_bitmask(248), [1, 61, 4]) and
                                    (
                                        al_equal(xa_be_a64_encode_bitmask(-2), [1, 63, 62]) and
                                        (
                                            al_equal(xa_be_a64_encode_bitmask(-65536), [1, 48, 47]) and
                                            (
                                                al_bool((xa_be_a64_encode_bitmask(0) is None)) and
                                                (
                                                    al_bool((xa_be_a64_encode_bitmask(-1) is None)) and
                                                    al_bool((xa_be_a64_encode_bitmask(5) is None))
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
    r2_p = xa_be_a64_peephole(
        [
            [sym("lbl"), "r2_fn"],
            [sym("add-i"), 9, 0, 99],
            [sym("cmp-i"), 1, 0],
            [sym("cset"), 10, "lt"],
            [sym("neg-r"), 11, 1],
            [sym("cmp-i"), 10, 0],
            [sym("csel"), 1, 11, 1, "ne"],
            [sym("cmp-i"), 2, 0],
            [sym("cset"), 12, "gt"],
            [sym("add-r"), 2, 2, 12],
            [sym("mvn-r"), 13, 3],
            [sym("and-r"), 3, 2, 13],
            [sym("ubfm"), 4, 1, 61, 60],
            [sym("and-bm"), 4, 4, 61, 60],
            [sym("ubfm"), 6, 3, 8, 7],
            [sym("sbfm"), 6, 6, 56, 63],
            [sym("ubfm"), 7, 4, 61, 60],
            [sym("cmp-r"), 6, 7],
            [sym("bcond"), "eq", 20],
            [sym("movz"), 16, 0, 0],
            [sym("stur-x"), 16, 29, -16],
            [sym("stur-x"), 6, 29, -8],
            [sym("ldur-x"), 14, 29, -32],
            [sym("add-i"), 0, 4, 1],
            [sym("ldur-x"), 15, 29, -24],
            [sym("adr-lbl"), 16, "rt_val_t"],
            [sym("ldr-x"), 16, 16, 0],
            [sym("add-r"), 0, 0, 14],
            [sym("add-r"), 0, 0, 15],
            [sym("add-r"), 0, 0, 16],
            [sym("add-r"), 0, 0, 1],
            [sym("add-r"), 0, 0, 2],
            [sym("add-r"), 0, 0, 3],
            [sym("add-i"), 5, 0, 8],
            [sym("stur-x"), 2, 29, -48],
            [sym("mov-rr"), 0, 5],
            [sym("lbl"), 20],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    r2_haz = xa_be_a64_peep_pair_ldst(
        [[sym("stur-x"), 16, 29, -8], [sym("movz"), 16, 7, 0], [sym("stur-x"), 16, 29, -16]],
        None
    )
    peep2_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    al_bool((not al_truthy(xa_be_a64_ir_has_op_p(r2_haz, sym("stp-off")))))
                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(r2_p, [sym("adr-ldr-x"), 16, "rt_val_t"]))
                                                    else None
                                                )
                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(r2_p, [sym("ldp-off"), 14, 15, 29, -4]))
                                                else None
                                            )
                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(r2_p, [sym("stp-off"), 31, 6, 29, -2]))
                                            else None
                                        )
                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(r2_p, [sym("cmp-r-lsl"), 6, 4, 3]))
                                        else None
                                    )
                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(r2_p, [sym("sbfm"), 6, 3, 0, 7]))
                                    else None
                                )
                                if (not al_truthy(xa_be_a64_ir_has_op_p(r2_p, sym("and-bm"))))
                                else None
                            )
                            if al_truthy(xa_be_a64_ir_has_exact_op_p(r2_p, [sym("bic-r"), 3, 2, 3]))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_exact_op_p(r2_p, [sym("csinc"), 2, 2, 2, "le"]))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(r2_p, [sym("csneg"), 1, 1, 1, "ge"]))
                    else None
                )
                if (not al_truthy(xa_be_a64_ir_has_exact_op_p(r2_p, [sym("mov-rr"), 0, 5])))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_exact_op_p(r2_p, [sym("add-i"), 0, 0, 8]))
            else None
        )
        if (not al_truthy(xa_be_a64_ir_has_exact_op_p(r2_p, [sym("add-i"), 9, 0, 99])))
        else None
    )
    return [enc_ok, adr_ok, bm_ok, r2_p, peep2_ok]

# Check segment of `xa-be-a64-r2-codegen-selftest`: Full AIR-L compilation checks: cmp-i12/cmn-i12/adds-i12, select->csinc/csinv, shared ep...
# Evaluates bindings `r2-src` through `rev-fp-mv` in order and returns the list (ir-isel ir-epi isel-ok bad-aadd bad-astr bad-cmps rev-hp rev-fl rev-al rev-tr rev-gc-bl rev-gc-tr rev-fp-mv) consumed by later checks.
# local
def xa_be_a64_r2_codegen_selftest_full_air_l_compilation():
    r2_src = "(air-module a64_r2_isel\n              (func callee ((x val)) -> (val val)\n                (attrs (effects) (caps))\n                (block entry ((x val)) (ret x x)))\n              (func r2_isel ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c1 b1) (l.eq x (i 4096)))\n                  (= (s1 i64) (l.select c1 y (i 1)))\n                  (= (c2 b1) (l.eq s1 (i -4096)))\n                  (= (s2 i64) (l.select c2 (i -1) s1))\n                  (= ((s3 i64) (ov b1)) (l.add.ovf s2 (i 4096)))\n                  (ret s3)))\n              (func r2_epi ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap) (caps))\n                (block entry ((x val) (n i64))\n                  (= ((r0 val) (r1 val)) (call (sym callee) x))\n                  (= (c1 b1) (l.eq n (i 1)))\n                  (br c1 (b1) (b2)))\n                (block b1 () (ret r0))\n                (block b2 ()\n                  (= (c2 b1) (l.eq n (i 2)))\n                  (br c2 (b3) (b4)))\n                (block b3 () (attrs cold) (ret r1))\n                (block b4 () (attrs cold) (ret x))))"
    r2_pr = xa_air_parse_str(r2_src)
    r2_mod = (tail(r2_pr) if al_truthy(head(r2_pr)) else raise_err(("r2 parse: " + tail(r2_pr))))
    r2_fmap = map_put(map_put(map_put({}, "callee", ["xfn_callee", "xclo_callee", 1]), "r2_isel", ["xfn_r2_isel", "xclo_r2_isel", 2]), "r2_epi", ["xfn_r2_epi", "xclo_r2_epi", 2])
    r2_cr = xa_be_a64_compile_mod_opts(r2_mod, r2_fmap, xa_cmod_new(), None, True)
    r2_irs = (None if al_truthy(xa_air_err_p(r2_cr)) else nth(0, tail(r2_cr)))
    ir_isel = (nth(1, r2_irs) if pairp(r2_irs) else None)
    ir_epi = (nth(2, r2_irs) if pairp(r2_irs) else None)
    isel_ok = (
        (
            (
                (
                    (
                        (
                            (
                                al_bool(al_num_eq(xa_be_a64_ir_count_op_loop(ir_epi, sym("ret"), 0), 1)) and
                                al_bool(al_num_eq(xa_be_a64_ir_count_op_loop(ir_epi, sym("csel"), 0), 1))
                            )
                            if al_truthy(xa_be_a64_ir_has_op_p(ir_isel, sym("csinv")))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_op_p(ir_isel, sym("csinc")))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_op_p(ir_isel, sym("adds-i12")))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_op_p(ir_isel, sym("cmn-i12")))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_op_p(ir_isel, sym("cmp-i12")))
            else None
        )
        if (not al_truthy(xa_air_err_p(r2_cr)))
        else None
    )
    bad_aadd = xa_be_a64_check_ir_opts(
        [[sym("lbl"), "f"], [sym("adr-lbl-add"), 0, "xstr_0", 8], [sym("ret")]],
        None,
        0,
        True
    )
    bad_astr = xa_be_a64_check_ir_opts(
        [[sym("lbl"), "f"], [sym("adr-str-x"), 1, 1, "rt_val_t"], [sym("ret")]],
        None,
        0,
        True
    )
    bad_cmps = xa_be_a64_check_ir_opts(
        [[sym("lbl"), "f"], [sym("cmp-r-lsl"), 0, 1, 64], [sym("ret")]],
        None,
        0,
        True
    )
    rev_hp = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_hp"],
            [sym("add-i"), 27, 27, 24],
            [sym("mov-rr"), 0, 27],
            [sym("add-i"), 26, 26, 16],
            [sym("ldr-x"), 1, 26, 0],
            [sym("bl"), "rt_gc_run"],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_fl = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_fl"],
            [sym("cmp-i"), 0, 1],
            [sym("cset"), 2, "eq"],
            [sym("cmp-i"), 2, 0],
            [sym("csel"), 1, 3, 4, "ne"],
            [sym("lbl"), 10],
            [sym("bcond"), "eq", 10],
            [sym("mov-rr"), 0, 1],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_al = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_al"],
            [sym("adr-lbl"), 0, "rt_gc_run"],
            [sym("ldr-x"), 0, 0, 0],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_tr = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_tr"],
            [sym("adr-lbl"), 16, 10],
            [sym("str-x"), 16, 28, 208],
            [sym("add-i"), 19, 0, 5],
            [sym("b"), "rt_err_type"],
            [sym("lbl"), 10],
            [sym("mov-rr"), 0, 19],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_gc_bl = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_gc_bl"],
            [sym("movz"), 19, 7, 0],
            [sym("movz"), 20, 7, 0],
            [sym("bl"), "rt_arena_exit"],
            [sym("ldp-off"), 19, 20, 29, -4],
            [sym("mov-rr"), 31, 29],
            [sym("ldp-post"), 29, 30, 31, 2],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_gc_tr = xa_be_a64_peephole([[sym("lbl"), "rev_gc_tr"], [sym("movz"), 21, 7, 0], [sym("b"), "rt_err_type"]])
    rev_fp_mv = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_fp_mv"],
            [sym("movz"), 1, 11, 0],
            [sym("stur-x"), 1, 29, -16],
            [sym("mov-rr"), 2, 29],
            [sym("movz"), 3, 22, 0],
            [sym("stur-x"), 3, 2, -16],
            [sym("ldur-x"), 0, 29, -16],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    return [
        ir_isel,
        ir_epi,
        isel_ok,
        bad_aadd,
        bad_astr,
        bad_cmps,
        rev_hp,
        rev_fl,
        rev_al,
        rev_tr,
        rev_gc_bl,
        rev_gc_tr,
        rev_fp_mv
    ]

# Check segment of `xa-be-a64-r2-codegen-selftest`: (g) x29-derived registers (rev-4 R10 LOW-1): a store through a copy/offset of x29 made...
# Evaluates bindings `rev-fp-sub` through `rev-fp-loop` in order and returns the list (rev-fp-sub rev-xzr rev-fp-alias rev-fp-off rev-fp-loop) consumed by later checks.
# local
def xa_be_a64_r2_codegen_selftest_x29_derived():
    rev_fp_sub = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_fp_sub"],
            [sym("movz"), 1, 11, 0],
            [sym("stur-x"), 1, 29, -16],
            [sym("subs-i"), 2, 29, 16],
            [sym("movz"), 3, 22, 0],
            [sym("stur-x"), 3, 2, 0],
            [sym("ldur-x"), 0, 29, -16],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_xzr = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_xzr"],
            [sym("ubfm"), 1, 0, 61, 60],
            [sym("and-bm"), 31, 1, 61, 60],
            [sym("mov-rr"), 0, 1],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_fp_alias = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_fp_alias"],
            [sym("mov-rr"), 2, 29],
            [sym("movz"), 1, 11, 0],
            [sym("stur-x"), 1, 29, -16],
            [sym("movz"), 3, 22, 0],
            [sym("stur-x"), 3, 2, -16],
            [sym("ldur-x"), 0, 29, -16],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_fp_off = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_fp_off"],
            [sym("sub-i"), 2, 29, 16],
            [sym("movz"), 1, 11, 0],
            [sym("stur-x"), 1, 29, -16],
            [sym("movz"), 3, 22, 0],
            [sym("stur-x"), 3, 2, 0],
            [sym("ldur-x"), 0, 29, -16],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_fp_loop = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_fp_loop"],
            [sym("movz"), 19, 0, 0],
            [sym("lbl"), 13],
            [sym("movz"), 1, 11, 0],
            [sym("stur-x"), 1, 29, -16],
            [sym("movz"), 3, 22, 0],
            [sym("stur-x"), 3, 19, -16],
            [sym("ldur-x"), 0, 29, -16],
            [sym("mov-rr"), 19, 29],
            [sym("cbnz"), 0, 13],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    return [rev_fp_sub, rev_xzr, rev_fp_alias, rev_fp_off, rev_fp_loop]

# Check segment of `xa-be-a64-r2-codegen-selftest`: indirect entries: a `br` target (non-local label) and an address-taken catch handler en...
# Evaluates bindings `rev-fp-esc` through `rev-ok` in order and returns `rev-ok`.
# local
def xa_be_a64_r2_codegen_selftest_rev_ok(rev_hp, rev_fl, rev_al, rev_tr, rev_gc_bl, rev_gc_tr, rev_fp_mv, rev_fp_sub, rev_xzr, rev_fp_alias, rev_fp_off, rev_fp_loop):
    rev_fp_esc = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_fp_esc"],
            [sym("sub-i"), 2, 29, 16],
            [sym("str-x"), 2, 5, 0],
            [sym("movz"), 1, 11, 0],
            [sym("stur-x"), 1, 29, -16],
            [sym("ldr-x"), 4, 5, 0],
            [sym("movz"), 3, 22, 0],
            [sym("stur-x"), 3, 4, 0],
            [sym("ldur-x"), 0, 29, -16],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_fp_cs = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_fp_cs"],
            [sym("mov-rr"), 19, 29],
            [sym("bl"), "rt_fp_any"],
            [sym("movz"), 1, 11, 0],
            [sym("stur-x"), 1, 29, -16],
            [sym("movz"), 3, 22, 0],
            [sym("stur-x"), 3, 19, -16],
            [sym("ldur-x"), 0, 29, -16],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_fp_br = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_fp_br"],
            [sym("mov-rr"), 19, 29],
            [sym("ldr-x"), 16, 28, 8],
            [sym("br"), 16],
            [sym("lbl"), "rev_fp_br_t"],
            [sym("movz"), 1, 11, 0],
            [sym("stur-x"), 1, 29, -16],
            [sym("movz"), 3, 22, 0],
            [sym("stur-x"), 3, 19, -16],
            [sym("ldur-x"), 0, 29, -16],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_fp_catch = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_fp_catch"],
            [sym("mov-rr"), 19, 29],
            [sym("adr-lbl"), 0, ".Lrev_fp_h"],
            [sym("bl"), "rt_fp_try"],
            [sym("b"), ".Lrev_fp_out"],
            [sym("lbl"), ".Lrev_fp_h"],
            [sym("movz"), 1, 11, 0],
            [sym("stur-x"), 1, 29, -16],
            [sym("movz"), 3, 22, 0],
            [sym("stur-x"), 3, 19, -16],
            [sym("ldur-x"), 0, 29, -16],
            [sym("lbl"), ".Lrev_fp_out"],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_fp_alloca = xa_be_a64_peephole_ex(
        [
            [sym("lbl"), "rev_fp_alloca"],
            [sym("sub-i"), 2, 29, 128],
            [sym("sub-i"), 4, 29, 16],
            [sym("movz"), 1, 11, 0],
            [sym("stur-x"), 1, 29, -16],
            [sym("movz"), 3, 22, 0],
            [sym("str-x"), 3, 2, 0],
            [sym("ldur-x"), 0, 29, -16],
            [sym("stur-x"), 3, 4, -8],
            [sym("ldur-x"), 5, 29, -16],
            [sym("add-r"), 0, 0, 5],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ],
        -64,
        True
    )
    rev_fp_heap = xa_be_a64_peephole(
        [
            [sym("lbl"), "rev_fp_heap"],
            [sym("sub-i12"), 17, 29, 1],
            [sym("stur-x"), 6, 17, -16],
            [sym("add-i"), 17, 5, 8],
            [sym("movz"), 1, 11, 0],
            [sym("stur-x"), 1, 29, -16],
            [sym("movz"), 3, 22, 0],
            [sym("str-x"), 3, 17, 0],
            [sym("str-x"), 3, 7, 8],
            [sym("ldur-x"), 0, 29, -16],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    rev_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_heap, [sym("ldur-x"), 0, 29, -16]))))
                                                                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_alloca, [sym("ldur-x"), 5, 29, -16]))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if (not al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_alloca, [sym("ldur-x"), 0, 29, -16])))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_catch, [sym("ldur-x"), 0, 29, -16]))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_br, [sym("ldur-x"), 0, 29, -16]))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_cs, [sym("ldur-x"), 0, 29, -16]))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_esc, [sym("ldur-x"), 0, 29, -16]))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_loop, [sym("ldur-x"), 0, 29, -16]))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_off, [sym("ldur-x"), 0, 29, -16]))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_alias, [sym("ldur-x"), 0, 29, -16]))
                                                                                            else None
                                                                                        )
                                                                                        if (not al_truthy(xa_be_a64_ir_has_exact_op_p(rev_xzr, [sym("mov-rr"), 31, 1])))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_sub, [sym("ldur-x"), 0, 29, -16]))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fp_mv, [sym("ldur-x"), 0, 29, -16]))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_gc_tr, [sym("movz"), 21, 7, 0]))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_gc_bl, [sym("movz"), 20, 7, 0]))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_gc_bl, [sym("movz"), 19, 7, 0]))
                                                                    else None
                                                                )
                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_tr, [sym("add-i"), 19, 0, 5]))
                                                                else None
                                                            )
                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_al, [sym("adr-lbl"), 0, "rt_gc_run"]))
                                                            else None
                                                        )
                                                        if (not al_truthy(xa_be_a64_ir_has_op_p(rev_al, sym("adr-ldr-x"))))
                                                        else None
                                                    )
                                                    if al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_cli_argc"))
                                                    else None
                                                )
                                                if al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_val_empty_str"))
                                                else None
                                            )
                                            if al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_val_t"))
                                            else None
                                        )
                                        if (not al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_val_to_i64")))
                                        else None
                                    )
                                    if (not al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_cli_file_arg")))
                                    else None
                                )
                                if (not al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_gc_entry")))
                                else None
                            )
                            if (not al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_gc_run")))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fl, [sym("cset"), 2, "eq"]))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_fl, [sym("cmp-i"), 2, 0]))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_hp, [sym("add-i"), 26, 26, 16]))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_hp, [sym("mov-rr"), 0, 27]))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(rev_hp, [sym("add-i"), 27, 27, 24]))
        else None
    )
    return rev_ok

# Unit & adversarial regression tests for Round 3 AArch64 codegen: callee-saved remapping + frameless leaf recovery,
# early-exit shrink-wrapping (with BTBL trap framing & swap hazard rejection), tbz/tbnz #63, ubfx/sbfx, LHS shift-cmp,
# narrow-load boxed char cmp, spilled-base ldr-rx/str-rx, trap DCE, rt_tail_guard_chk x11 liveness, and dup mvclr removal.
def xa_be_a64_r3_codegen_selftest():
    _peephole_round_3_cmp_vals = xa_be_a64_r3_codegen_selftest_peephole_round_3_cmp()
    r3_p = head(_peephole_round_3_cmp_vals)
    peep3_ok = nth(1, _peephole_round_3_cmp_vals)
    fr_unc = nth(2, _peephole_round_3_cmp_vals)
    rcs_leaf = nth(3, _peephole_round_3_cmp_vals)
    rcs_ok = nth(4, _peephole_round_3_cmp_vals)
    fr_cnt = nth(5, _peephole_round_3_cmp_vals)
    sw_out = nth(6, _peephole_round_3_cmp_vals)
    sw_haz = nth(7, _peephole_round_3_cmp_vals)
    sw_ok = xa_be_a64_r3_codegen_selftest_sw_ok(fr_unc, fr_cnt, sw_out, sw_haz)
    _full_air_l_compilation_vals = xa_be_a64_r3_codegen_selftest_full_air_l_compilation(fr_cnt)
    ir_r3 = head(_full_air_l_compilation_vals)
    isel3_ok = nth(1, _full_air_l_compilation_vals)
    mv3_ok = nth(2, _full_air_l_compilation_vals)
    if (al_truthy(peep3_ok) and
        al_truthy(rcs_ok) and
        al_truthy(sw_ok) and
        al_truthy(isel3_ok) and
        al_truthy(mv3_ok)):
        return True
    else:
        raise RuntimeError(("a64 r3 codegen selftest failed: " + format_sexp(
    [
        sym("peep3"),
        peep3_ok,
        sym("rcs"),
        rcs_ok,
        sym("sw"),
        sw_ok,
        sym("isel3"),
        isel3_ok,
        sym("mv3"),
        mv3_ok,
        sym("r3-p"),
        r3_p,
        sym("rcs-leaf"),
        rcs_leaf,
        sym("sw-out"),
        sw_out,
        sym("sw-haz"),
        sw_haz,
        sym("ir-r3"),
        ir_r3
    ]
)))

# Check segment of `xa-be-a64-r3-codegen-selftest`: Peephole Round 3: cmp-i 0 + b.lt/b.ge -> tbnz/tbz #63, 1-bit and-bm+cbz -> tbz,
# Evaluates bindings `r3-p` through `sw-haz` in order and returns the list (r3-p peep3-ok fr-unc rcs-leaf rcs-ok fr-cnt sw-out sw-haz) consumed by later checks.
# local
def xa_be_a64_r3_codegen_selftest_peephole_round_3_cmp():
    r3_p = xa_be_a64_peephole(
        [
            [sym("lbl"), "r3_fn"],
            [sym("cmp-i"), 0, 0],
            [sym("bcond"), "lt", 10],
            [sym("and-bm"), 4, 1, 62, 0],
            [sym("cbz"), 4, 10],
            [sym("and-bm"), 5, 2, 0, 10],
            [sym("ubfm"), 2, 5, 10, 63],
            [sym("ubfm"), 6, 3, 48, 47],
            [sym("sbfm"), 3, 6, 24, 63],
            [sym("ubfm"), 7, 1, 61, 60],
            [sym("cmp-r"), 7, 2],
            [sym("bcond"), "lt", 10],
            [sym("ldr-rb"), 8, 1, 2, 0],
            [sym("ubfm"), 8, 8, 61, 60],
            [sym("cmp-i"), 8, 736],
            [sym("bcond"), "eq", 20],
            [sym("mov-rr"), 9, 0],
            [sym("bl"), "rt_err_pair"],
            [sym("brk"), 0],
            [sym("lbl"), 10],
            [sym("str-x"), 31, 28, 224],
            [sym("add-r"), 0, 2, 3],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")],
            [sym("lbl"), 20],
            [sym("movz"), 11, 5, 0],
            [sym("bl"), "rt_tail_guard_chk"],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ]
    )
    peep3_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        al_bool(al_num_eq(xa_be_a64_ir_count_op_loop(r3_p, sym("str-x"), 0), 2))
                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(r3_p, [sym("movz"), 11, 5, 0]))
                                        else None
                                    )
                                    if (not al_truthy(xa_be_a64_ir_has_exact_op_p(r3_p, [sym("mov-rr"), 9, 0])))
                                    else None
                                )
                                if al_truthy(xa_be_a64_ir_has_exact_op_p(r3_p, [sym("cmp-i"), 8, 92]))
                                else None
                            )
                            if al_truthy(xa_be_a64_ir_has_exact_op_p(r3_p, [sym("bcond"), "gt", 10]))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_exact_op_p(r3_p, [sym("cmp-r-lsl"), 2, 1, 3]))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(r3_p, [sym("sbfm"), 3, 3, 8, 47]))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(r3_p, [sym("ubfm"), 2, 2, 10, 10]))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_exact_op_p(r3_p, [sym("tbz"), 1, 2, 10]))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(r3_p, [sym("tbnz"), 0, 63, 10]))
        else None
    )
    fr_unc = [
        sym("a64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        ["x19"],
        [cons("x19", -16)],
        [cons("x23", -24)],
        None,
        {},
        -48,
        -64,
        -80,
        -96,
        96,
        {},
        None,
        {},
        None,
        0,
        0,
        {},
        32,
        {}
    ]
    ir_leaf_cs = [
        [sym("lbl"), "r3_leaf"],
        [sym("ldr-x"), 16, 28, 504],
        [sym("cmp-sp"), 31, 16],
        [sym("bcond"), "ls", "rt_sb_stack_err"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 32],
        [sym("stur-x"), 31, 29, -8],
        [sym("stp-off"), 23, 19, 29, -3],
        [sym("mov-rr"), 19, 0],
        [sym("add-i"), 23, 1, 5],
        [sym("cbz"), 19, 10],
        [sym("add-r"), 0, 19, 23],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 23, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("bl"), "rt_err_type"],
        [sym("brk"), 0]
    ]
    rcs_leaf = xa_be_a64_remap_callee_saved(ir_leaf_cs, fr_unc, None, None, {})
    ir_catch_cs = [
        [sym("lbl"), "r3_catch"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 32],
        [sym("stur-x"), 31, 29, -8],
        [sym("stp-off"), 23, 19, 29, -3],
        [sym("adr-lbl"), 16, 10],
        [sym("str-x"), 16, 28, 208],
        [sym("mov-rr"), 19, 0],
        [sym("add-i"), 23, 1, 5],
        [sym("add-r"), 0, 19, 23],
        [sym("lbl"), 10],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 23, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    rcs_catch = xa_be_a64_remap_callee_saved(ir_catch_cs, fr_unc, None, None, {})
    rcs_ok = (
        (
            (
                (
                    (
                        (
                            (
                                xa_be_a64_ir_has_op_p(rcs_catch, sym("ldp-off"))
                                if al_truthy(xa_be_a64_ir_has_op_p(rcs_catch, sym("stp-off")))
                                else None
                            )
                            if al_truthy(head(xa_be_a64_check_ir_opts(rcs_leaf, None, 0, None)))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_exact_op_p(rcs_leaf, [sym("stp-pre"), 29, 30, 31, -2]))
                        else None
                    )
                    if (not al_truthy(xa_be_a64_ir_uses_neg_fp_p(rcs_leaf)))
                    else None
                )
                if (not al_truthy(xa_be_a64_ir_has_op_p(rcs_leaf, sym("ldp-post"))))
                else None
            )
            if (not al_truthy(xa_be_a64_ir_has_op_p(rcs_leaf, sym("ldp-off"))))
            else None
        )
        if (not al_truthy(xa_be_a64_ir_has_op_p(rcs_leaf, sym("stp-off"))))
        else None
    )
    fr_cnt = [
        sym("a64-frame"),
        True,
        None,
        2,
        0,
        3,
        2,
        ["x19", "x20"],
        None,
        None,
        None,
        {},
        -48,
        -64,
        -80,
        -96,
        96,
        {},
        None,
        {},
        None,
        0,
        0,
        {},
        32,
        {}
    ]
    ir_sw_in = [
        [sym("lbl"), "r3_sw"],
        [sym("ldr-x"), 16, 28, 504],
        [sym("cmp-sp"), 31, 16],
        [sym("bcond"), "ls", "rt_sb_stack_err"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 48],
        [sym("movz"), 16, 3, 0],
        [sym("stur-x"), 16, 29, -8],
        [sym("stp-off"), 20, 19, 29, -3],
        [sym("movz"), 16, 7, 0],
        [sym("stur-x"), 16, 29, -32],
        [sym("tst-bm"), 0, 0, 2],
        [sym("bcond"), "ne", 10],
        [sym("mov-rr"), 19, 0],
        [sym("mov-rr"), 20, 1],
        [sym("cbz"), 19, 20],
        [sym("bl"), "rt_alloc"],
        [sym("add-r"), 0, 0, 20],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 20, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 20],
        [sym("mov-rr"), 0, 20],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 20, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("bl"), "rt_err_type"],
        [sym("brk"), 0]
    ]
    sw_out = head(xa_be_a64_shrink_wrap(ir_sw_in, fr_cnt, None, None, xa_cmod_new()))
    ir_sw_haz = [
        [sym("lbl"), "r3_swhaz"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 32],
        [sym("stur-x"), 31, 29, -8],
        [sym("stp-off"), 20, 19, 29, -3],
        [sym("mov-rr"), 19, 0],
        [sym("mov-rr"), 20, 1],
        [sym("cbz"), 2, 20],
        [sym("bl"), "rt_alloc"],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 20, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 20],
        [sym("mov-rr"), 0, 20],
        [sym("add-r"), 0, 0, 19],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 20, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    sw_haz = head(xa_be_a64_shrink_wrap(ir_sw_haz, fr_unc, True, None, xa_cmod_new()))
    return [r3_p, peep3_ok, fr_unc, rcs_leaf, rcs_ok, fr_cnt, sw_out, sw_haz]

# Check segment of `xa-be-a64-r3-codegen-selftest`: Regression #1: multi-insn movz/movk x16 entry constant MUST NOT split across prologue
# Evaluates bindings `ir-sw-x16a` through `sw-ok` in order and returns `sw-ok`.
# local
def xa_be_a64_r3_codegen_selftest_sw_ok(fr_unc, fr_cnt, sw_out, sw_haz):
    ir_sw_x16a = [
        [sym("lbl"), "r3_sw_x16a"],
        [sym("ldr-x"), 16, 28, 504],
        [sym("cmp-sp"), 31, 16],
        [sym("bcond"), "ls", "rt_sb_stack_err"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 32],
        [sym("stur-x"), 31, 29, -8],
        [sym("stp-off"), 20, 19, 29, -3],
        [sym("movz"), 16, 46080, 0],
        [sym("movk"), 16, 37282, 1],
        [sym("cmp-r"), 0, 16],
        [sym("bcond"), "eq", 20],
        [sym("movz"), 16, 1, 0],
        [sym("bl"), "rt_alloc"],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 20, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 20],
        [sym("movz"), 0, 6216, 0],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 20, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    sw_x16a = head(xa_be_a64_shrink_wrap(ir_sw_x16a, fr_unc, None, None, xa_cmod_new()))
    ir_sw_x16b = [
        [sym("lbl"), "r3_sw_x16b"],
        [sym("ldr-x"), 16, 28, 504],
        [sym("cmp-sp"), 31, 16],
        [sym("bcond"), "ls", "rt_sb_stack_err"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 48],
        [sym("movz"), 16, 3, 0],
        [sym("stur-x"), 16, 29, -8],
        [sym("stp-off"), 20, 19, 29, -3],
        [sym("movz"), 16, 7, 0],
        [sym("stur-x"), 16, 29, -32],
        [sym("mul"), 3, 0, 16],
        [sym("cmp-i"), 3, 168],
        [sym("bcond"), "eq", 20],
        [sym("bl"), "rt_alloc"],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 20, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 20],
        [sym("movz"), 0, 7992, 0],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 20, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    sw_x16b = head(xa_be_a64_shrink_wrap(ir_sw_x16b, fr_cnt, None, None, xa_cmod_new()))
    ir_sw_x16c = [
        [sym("lbl"), "r3_sw_x16c"],
        [sym("ldr-x"), 16, 28, 504],
        [sym("cmp-sp"), 31, 16],
        [sym("bcond"), "ls", "rt_sb_stack_err"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 48],
        [sym("movz"), 16, 3, 0],
        [sym("stur-x"), 16, 29, -8],
        [sym("stp-off"), 20, 19, 29, -3],
        [sym("movz"), 16, 7, 0],
        [sym("stur-x"), 16, 29, -32],
        [sym("cbz"), 0, 20],
        [sym("bl"), "rt_alloc"],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 20, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 20],
        [sym("mov-rr"), 0, 16],
        [sym("str-x"), 31, 28, 224],
        [sym("ldp-off"), 20, 19, 29, -3],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    sw_x16c = head(xa_be_a64_shrink_wrap(ir_sw_x16c, fr_cnt, None, None, xa_cmod_new()))
    ir_sw_x17a = [
        [sym("lbl"), "r15_sw_x17a"],
        [sym("ldr-x"), 16, 28, 504],
        [sym("cmp-sp"), 31, 16],
        [sym("bcond"), "ls", "rt_sb_stack_err"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 32],
        [sym("movz"), 16, 3, 0],
        [sym("movz"), 17, 7, 0],
        [sym("stp-off"), 17, 16, 29, -2],
        [sym("stp-off"), 17, 17, 29, -4],
        [sym("cmp-i"), 0, 0],
        [sym("csel"), 0, 2, 17, "gt"],
        [sym("cbz"), 1, 20],
        [sym("bl"), "rt_alloc"],
        [sym("str-x"), 31, 28, 224],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 20],
        [sym("str-x"), 31, 28, 224],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    sw_x17a = head(xa_be_a64_shrink_wrap(ir_sw_x17a, fr_cnt, None, None, xa_cmod_new()))
    ir_sw_x17b = [
        [sym("lbl"), "r15_sw_x17b"],
        [sym("ldr-x"), 16, 28, 504],
        [sym("cmp-sp"), 31, 16],
        [sym("bcond"), "ls", "rt_sb_stack_err"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 32],
        [sym("movz"), 16, 3, 0],
        [sym("movz"), 17, 7, 0],
        [sym("stp-off"), 17, 16, 29, -2],
        [sym("stp-off"), 17, 17, 29, -4],
        [sym("cbz"), 0, 20],
        [sym("bl"), "rt_alloc"],
        [sym("str-x"), 31, 28, 224],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 20],
        [sym("mov-rr"), 0, 17],
        [sym("str-x"), 31, 28, 224],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    sw_x17b = head(xa_be_a64_shrink_wrap(ir_sw_x17b, fr_cnt, None, None, xa_cmod_new()))
    scm_adj_ir = [
        [sym("lbl"), "f"],
        [sym("cbz"), 0, 100],
        [sym("mov-rr"), 5, 3],
        [sym("cbnz"), 1, 200],
        [sym("movz"), 5, 0, 0],
        [sym("add-r"), 0, 5, 5],
        [sym("ret")],
        [sym("lbl"), 100],
        [sym("lbl"), 200],
        [sym("add-r"), 0, 5, 0],
        [sym("ret")]
    ]
    scm_adj_out = xa_be_a64_peep_sink_cold_mov(scm_adj_ir)
    scm_ok_ir = [
        [sym("lbl"), "f"],
        [sym("mov-rr"), 5, 3],
        [sym("cbnz"), 1, 200],
        [sym("movz"), 5, 0, 0],
        [sym("add-r"), 0, 5, 5],
        [sym("ret")],
        [sym("lbl"), 200],
        [sym("add-r"), 0, 5, 0],
        [sym("ret")]
    ]
    scm_ok_out = xa_be_a64_peep_sink_cold_mov(scm_ok_ir)
    sw_ok = (
        (
            (
                (
                    (
                        (
                            (
                                al_bool((xa_be_a64_ir_index_exact(sw_x16b, [sym("mul"), 3, 0, 16], 0) > xa_be_a64_ir_index_exact(sw_x16b, [sym("stp-pre"), 29, 30, 31, -2], 0))) and
                                (
                                    al_bool((xa_be_a64_ir_index_exact(sw_x16c, [sym("cbz"), 0, 20], 0) > xa_be_a64_ir_index_exact(sw_x16c, [sym("stp-pre"), 29, 30, 31, -2], 0))) and
                                    (
                                        al_bool((xa_be_a64_ir_index_exact(sw_x17a, [sym("csel"), 0, 2, 17, "gt"], 0) > xa_be_a64_ir_index_exact(sw_x17a, [sym("stp-pre"), 29, 30, 31, -2], 0))) and
                                        (
                                            al_bool((xa_be_a64_ir_index_exact(sw_x17b, [sym("cbz"), 0, 20], 0) > xa_be_a64_ir_index_exact(sw_x17b, [sym("stp-pre"), 29, 30, 31, -2], 0))) and
                                            (
                                                al_equal(scm_adj_out, scm_adj_ir) and
                                                al_equal(scm_ok_out, [
                                                    [sym("lbl"), "f"],
                                                    [sym("cbnz"), 1, 200],
                                                    [sym("movz"), 5, 0, 0],
                                                    [sym("add-r"), 0, 5, 5],
                                                    [sym("ret")],
                                                    [sym("lbl"), 200],
                                                    [sym("mov-rr"), 5, 3],
                                                    [sym("add-r"), 0, 5, 0],
                                                    [sym("ret")]
                                                ])
                                            )
                                        )
                                    )
                                )
                            )
                            if al_truthy(head(xa_be_a64_check_ir_opts(sw_x16a, None, 0, None)))
                            else None
                        )
                        if (xa_be_a64_ir_index_exact(sw_x16a, [sym("movz"), 16, 46080, 0], 0) < xa_be_a64_ir_index_exact(sw_x16a, [sym("movk"), 16, 37282, 1], 0))
                        else None
                    )
                    if (xa_be_a64_ir_index_exact(sw_haz, [sym("cbz"), 2, 20], 0) > xa_be_a64_ir_index_exact(sw_haz, [sym("stp-pre"), 29, 30, 31, -2], 0))
                    else None
                )
                if al_truthy(head(xa_be_a64_check_ir_opts(sw_out, True, 3, None)))
                else None
            )
            if (xa_be_a64_ir_index_exact(sw_out, [sym("cbz"), 0, nth(2, nth(5, sw_out))], 0) < xa_be_a64_ir_index_exact(sw_out, [sym("stp-pre"), 29, 30, 31, -2], 0))
            else None
        )
        if (xa_be_a64_ir_index_exact(sw_out, [sym("tst-bm"), 0, 0, 2], 0) < xa_be_a64_ir_index_exact(sw_out, [sym("stp-pre"), 29, 30, 31, -2], 0))
        else None
    )
    return sw_ok

# Check segment of `xa-be-a64-r3-codegen-selftest`: Full AIR-L compilation checks: sign-bit tbnz #63, and+shr -> ubfx, shl+sar -> sbfx, shi...
# Evaluates bindings `r3-src` through `mv3-ok` in order and returns the list (ir-r3 isel3-ok mv3-ok) consumed by later checks.
# local
def xa_be_a64_r3_codegen_selftest_full_air_l_compilation(fr_cnt):
    r3_src = "(air-module a64_r3_isel\n              (func r3_sign ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c b1) (l.lt x (i 0)))\n                  (br c (neg) (pos)))\n                (block neg () (ret y))\n                (block pos ()\n                  (= (a i64) (l.and x (i 2047)))\n                  (= (u i64) (l.shr a (i 10)))\n                  (= (s1 i64) (l.shl y (i 16)))\n                  (= (s2 i64) (l.sar s1 (i 24)))\n                  (= (r i64) (l.add u s2))\n                  (= (sh i64) (l.shl r (i 3)))\n                  (= (c2 b1) (l.lt sh x))\n                  (br c2 (lo) (hi)))\n                (block lo () (ret r))\n                (block hi () (ret x))))"
    r3_pr = xa_air_parse_str(r3_src)
    r3_mod = (tail(r3_pr) if al_truthy(head(r3_pr)) else raise_err(("r3 parse: " + tail(r3_pr))))
    r3_fmap = map_put({}, "r3_sign", ["xfn_r3_sign", "xclo_r3_sign", 2])
    r3_cr = xa_be_a64_compile_mod_opts(r3_mod, r3_fmap, xa_cmod_new(), None, True)
    ir_r3 = (None if al_truthy(xa_air_err_p(r3_cr)) else nth(0, nth(0, tail(r3_cr))))
    isel3_ok = (
        (
            (
                (
                    (
                        (
                            al_bool(al_num_eq(xa_be_a64_rt_fixed_arity_1("rt_b_cons"), 2)) and
                            (
                                al_bool(al_num_eq(xa_be_a64_rt_fixed_arity_1("rt_b_self"), 0)) and
                                (
                                    al_bool(al_num_eq(xa_be_a64_rt_fixed_arity_1("rt_jit_invoke_tramp"), 7)) and
                                    al_bool(al_num_eq(xa_be_a64_rt_fixed_arity_1("rt_unknown_xyz"), -1))
                                )
                            )
                        )
                        if al_truthy(xa_be_a64_ir_has_op_p(ir_r3, sym("cmp-r-lsl")))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_op_p(ir_r3, sym("sbfm")))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r3, [sym("ubfm"), 2, 0, 10, 10]))
                else None
            )
            if al_truthy(al_or(
                xa_be_a64_ir_has_op_p(ir_r3, sym("tbnz")),
                lambda: xa_be_a64_ir_has_op_p(ir_r3, sym("tbz"))
            ))
            else None
        )
        if (not al_truthy(xa_air_err_p(r3_cr)))
        else None
    )
    mv_dead_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_mv_gpr_recv_core(
                ["x0", "x1", "x2"],
                [cons(sym("gpr"), 0), cons(sym("gpr"), 1), cons(sym("gpr"), 2)],
                [True, None, None],
                fr_cnt,
                None,
                [None, None, xa_cmod_new()]
            )
        )
    )
    mv_live_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_mv_gpr_recv_core(
                ["x0", "x1", "x2"],
                [cons(sym("gpr"), 0), cons(sym("gpr"), 1), cons(sym("gpr"), 2)],
                [True, True, None],
                fr_cnt,
                None,
                [None, None, xa_cmod_new()]
            )
        )
    )
    mv3_ok = (
        (
            (
                (
                    (
                        al_bool((not al_truthy(xa_be_a64_ir_has_op_p(mv_live_ir, sym("bcond")))))
                        if al_truthy(xa_be_a64_ir_has_exact_op_p(mv_live_ir, [sym("ccmp-i"), 17, 1, 4, "eq"]))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(mv_live_ir, [sym("ldp-off"), 17, 16, 28, 27]))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(mv_dead_ir, [sym("str-x"), 31, 28, 224]))
                else None
            )
            if (not al_truthy(xa_be_a64_ir_has_exact_op_p(mv_dead_ir, [sym("ldr-x"), 16, 28, 224])))
            else None
        )
        if (not al_truthy(xa_be_a64_ir_has_op_p(mv_dead_ir, sym("ldp-off"))))
        else None
    )
    return [ir_r3, isel3_ok, mv3_ok]

# Exercise late branch, addressing, and frame peepholes and their rejection cases.
def xa_be_a64_r5_local_peep_selftest():
    loop_ir = [
        [sym("lbl"), "fn"],
        [sym("movz"), 0, 0, 0],
        [sym("lbl"), 10],
        [sym("cmp-i"), 0, 3],
        [sym("bcond"), "ge", 12],
        [sym("lbl"), 11],
        [sym("add-i"), 0, 0, 1],
        [sym("b"), 10],
        [sym("lbl"), 12],
        [sym("ret")]
    ]
    loop_out = [
        [sym("lbl"), "fn"],
        [sym("movz"), 0, 0, 0],
        [sym("b"), 10],
        [sym("lbl"), 11],
        [sym("add-i"), 0, 0, 1],
        [sym("lbl"), 10],
        [sym("cmp-i"), 0, 3],
        [sym("bcond"), "lt", 11],
        [sym("lbl"), 12],
        [sym("ret")]
    ]
    no_rotate = [
        [sym("lbl"), "fn"],
        [sym("lbl"), 10],
        [sym("cbz"), 3, 12],
        [sym("lbl"), 11],
        [sym("align8")],
        [sym("b"), 10],
        [sym("lbl"), 12],
        [sym("ret")]
    ]
    adr = [sym("add-r-lsl"), 13, 8, 12, 3]
    mid = [sym("ldr-rx"), 14, 9, 12, 0]
    mem = [sym("stur-x"), 14, 13, 0]
    store_ir = [
        [sym("stur-x"), 0, 29, -16],
        [sym("ldur-x"), 0, 29, -16],
        [sym("stp-off"), 1, 2, 29, -4],
        [sym("ldur-x"), 2, 29, -24],
        [sym("lbl"), 1],
        [sym("ldur-x"), 1, 29, -32],
        [sym("ret")]
    ]
    store_out = [
        [sym("stur-x"), 0, 29, -16],
        [sym("stp-off"), 1, 2, 29, -4],
        [sym("lbl"), 1],
        [sym("ldur-x"), 1, 29, -32],
        [sym("ret")]
    ]
    wide = reverse(nth(0, xa_be_a64_init_nil_slots(0, 10, [None, None, None])))
    wide_edge = reverse(nth(0, xa_be_a64_init_nil_slots(119, 127, [None, None, None])))
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            xa_be_a64_csp_own_peep_selftest()
                                                            if al_equal(wide_edge, [
                                                                [sym("v-dup-gpr"), sym("d2"), 31, 16],
                                                                [sym("stp-q-off"), 31, 31, 29, -62],
                                                                [sym("stp-q-off"), 31, 31, 29, -64]
                                                            ])
                                                            else None
                                                        )
                                                        if al_equal(wide, [
                                                            [sym("stur-x"), 16, 29, -16],
                                                            [sym("v-dup-gpr"), sym("d2"), 31, 16],
                                                            [sym("stp-q-off"), 31, 31, 29, -3],
                                                            [sym("stp-q-off"), 31, 31, 29, -5],
                                                            [sym("stur-x"), 16, 29, -88]
                                                        ])
                                                        else None
                                                    )
                                                    if al_equal(xa_be_a64_peep_final_reloads(store_ir, -8, None), store_ir)
                                                    else None
                                                )
                                                if al_equal(xa_be_a64_peep_final_reloads(store_ir, -64, None), store_out)
                                                else None
                                            )
                                            if (xa_be_a64_peep_bwd_fold_addr_middle(adr, mid, mem, xa_be_a64_peep_gbit(13)) is None)
                                            else None
                                        )
                                        if (xa_be_a64_peep_bwd_fold_addr_middle(adr, [sym("ldr-rx"), 14, 9, 13, 0], mem, 0) is None)
                                        else None
                                    )
                                    if (xa_be_a64_peep_bwd_fold_addr_middle(adr, [sym("ldr-rx"), 8, 9, 12, 0], mem, 0) is None)
                                    else None
                                )
                                if al_equal(xa_be_a64_peep_bwd_fold_addr_middle(adr, mid, mem, 0), [sym("str-rx"), 14, 8, 12, 1])
                                else None
                            )
                            if (xa_be_a64_peep_branch_select(
                                [sym("bcond"), "eq", 12],
                                [[sym("lbl"), 11], [sym("mov-rr"), 0, 1], [sym("lbl"), 12]],
                                12
                            ) is None)
                            else None
                        )
                        if (xa_be_a64_peep_branch_select(
                            [sym("bcond"), "eq", 12],
                            [[sym("mov-rr"), 0, 31], [sym("lbl"), 12]],
                            12
                        ) is None)
                        else None
                    )
                    if al_equal(xa_be_a64_peep_branch_select(
                        [sym("bcond"), "ne", 12],
                        [[sym("movn"), 2, 0, 0], [sym("lbl"), 12]],
                        12
                    ), [sym("csinv"), 2, 2, 31, "ne"])
                    else None
                )
                if al_equal(xa_be_a64_peep_branch_select(
                    [sym("bcond"), "eq", 12],
                    [[sym("add-i"), 0, 1, 1], [sym("lbl"), 12]],
                    12
                ), [sym("csinc"), 0, 0, 1, "eq"])
                else None
            )
            if al_equal(xa_be_a64_peep_rotate_loops(no_rotate, None), no_rotate)
            else None
        )
        if al_equal(xa_be_a64_peep_rotate_loops(loop_ir, None), loop_out)
        else None
    )

# Verify csp-v1 owner tracking across diamond csel/csneg and fused tbnz, plus fpd/x17 cold-safepoint save preservation.
def xa_be_a64_csp_own_peep_selftest():
    o7 = [7, 1, None]
    o8 = [8, 0, None]
    o9 = [9, 0, None]
    o12a = [12, 0, None]
    o12b = [12, 3, None]
    o12c = [12, 4, None]
    o16 = [16, 0, None]
    i_movz = [sym("movz"), 21, 8192, 1]
    i_ldur = [sym("ldur-x"), 0, 19, 6]
    csel_in = [
        [sym("bcond"), "gt", 10],
        [sym("mov-rr"), 21, 1],
        [sym("b"), 11],
        [sym("lbl"), 10],
        i_movz,
        [sym("lbl"), 11],
        i_ldur
    ]
    csel_oin = [o7, o7, o7, o8, o8, o9, o9]
    csel_out = [i_movz, [sym("csel"), 21, 21, 1, "gt"], i_ldur]
    csel_oout = xa_be_a64_own_step(csel_in, csel_oin, csel_out)
    csneg_oout = xa_be_a64_own_step(csel_in, csel_oin, [i_movz, [sym("csneg"), 21, 21, 21, "le"], i_ldur])
    i_bl = [sym("bl"), "xfn_1"]
    i_lbl16 = [sym("lbl"), 20]
    br_in = [i_bl, [sym("tst-bm"), 0, 54, 0], [sym("bcond"), "ne", 21], i_lbl16]
    br_oin = [o12a, o12b, o12c, o16]
    br_oout = xa_be_a64_own_step(br_in, br_oin, [i_bl, [sym("tbnz"), 0, 10, 21], i_lbl16])
    sw_oout = xa_be_a64_own_step(br_in, br_oin, [i_bl, [sym("cmp-i"), 0, 7], [sym("cbnz"), 0, 21], i_lbl16])
    cm = [cons(10, 3), cons(12, 3)]
    fpd8 = xa_be_a64_peep_gbit(8)
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    xa_be_a64_td_x1617_selftest()
                                    if al_equal(xa_be_a64_peep_copy_prop_fpd([sym("str-x"), 10, 5, 0], cm, fpd8), [sym("str-x"), 3, 5, 0])
                                    else None
                                )
                                if al_equal(xa_be_a64_peep_copy_prop_fpd([sym("stp-off"), 10, 12, 8, -2], cm, fpd8), [sym("stp-off"), 10, 12, 8, -2])
                                else None
                            )
                            if al_equal(xa_be_a64_peep_copy_prop_fpd([sym("str-x"), 10, 8, 0], cm, fpd8), [sym("str-x"), 10, 8, 0])
                            else None
                        )
                        if al_equal(xa_be_a64_peep_copy_prop_fpd([sym("str-x"), 10, 17, 0], cm, 0), [sym("str-x"), 10, 17, 0])
                        else None
                    )
                    if (nth(2, sw_oout) is None)
                    else None
                )
                if al_equal(nth(1, br_oout), o12c)
                else None
            )
            if al_equal(nth(1, csneg_oout), o8)
            else None
        )
        if al_equal(nth(1, csel_oout), o8)
        else None
    )

# Verify `xa-be-a64-peep-fold-tail-diamond` rejects upward-exposed `x16`/`x17`/`movk` reads in `seq-s` while allowing
# internal `x16` definitions and non-scratch `seq-s`, plus `xa-be-a64-own-step` dst-retarget same-tail ownership.
def xa_be_a64_td_x1617_selftest():
    ref = map_put({}, 10, 1)
    bm = {}
    br = [sym("bcond"), "gt", 10]
    td_x16 = [
        [sym("mov-rr"), 0, 16],
        [sym("b"), 11],
        [sym("lbl"), 10],
        [sym("ldur-x"), 16, 29, -64],
        [sym("mov-rr"), 0, 16],
        [sym("lbl"), 11]
    ]
    td_x17 = [
        [sym("mov-rr"), 0, 17],
        [sym("b"), 11],
        [sym("lbl"), 10],
        [sym("ldur-x"), 17, 29, -64],
        [sym("mov-rr"), 0, 17],
        [sym("lbl"), 11]
    ]
    td_movk = [
        [sym("movk"), 16, 1, 1],
        [sym("b"), 11],
        [sym("lbl"), 10],
        [sym("ldur-x"), 16, 29, -64],
        [sym("movk"), 16, 1, 1],
        [sym("lbl"), 11]
    ]
    td_def16 = [
        [sym("movz"), 16, 42, 0],
        [sym("mov-rr"), 0, 16],
        [sym("b"), 11],
        [sym("lbl"), 10],
        [sym("neg-r"), 2, 2],
        [sym("movz"), 16, 42, 0],
        [sym("mov-rr"), 0, 16],
        [sym("lbl"), 11]
    ]
    td_def16k = [
        [sym("movz"), 16, 42, 0],
        [sym("movk"), 16, 1, 1],
        [sym("mov-rr"), 0, 16],
        [sym("b"), 11],
        [sym("lbl"), 10],
        [sym("neg-r"), 2, 2],
        [sym("movz"), 16, 42, 0],
        [sym("movk"), 16, 1, 1],
        [sym("mov-rr"), 0, 16],
        [sym("lbl"), 11]
    ]
    td_ok = [
        [sym("mov-rr"), 0, 1],
        [sym("b"), 11],
        [sym("lbl"), 10],
        [sym("neg-r"), 1, 1],
        [sym("mov-rr"), 0, 1],
        [sym("lbl"), 11]
    ]
    i_st = [sym("stur-x"), 1, 0, 24]
    i_b = [sym("b"), 3]
    o4 = [6, 4, None]
    o5 = [6, 5, None]
    o6 = [6, 6, None]
    o8 = [6, 8, None]
    o10 = [6, 10, None]
    own_in = [
        i_st,
        [sym("add-i"), 1, 0, 5],
        [sym("ldur-x"), 19, 1, 19],
        [sym("mov-rr"), 2, 20],
        [sym("add-i"), 2, 2, 8],
        [sym("mov-rr"), 20, 2],
        i_b
    ]
    own_oin = [o4, o5, o6, [6, 7, None], o8, o10, o10]
    own_out = [i_st, [sym("ldr-x"), 19, 0, 24], [sym("add-i"), 20, 20, 8], i_b]
    own_res = xa_be_a64_own_step(own_in, own_oin, own_out)
    return (
        al_bool((xa_be_a64_peep_fold_tail_diamond(br, td_x16, 10, ref, bm) is None)) and
        (
            al_bool((xa_be_a64_peep_fold_tail_diamond(br, td_x17, 10, ref, bm) is None)) and
            (
                al_bool((xa_be_a64_peep_fold_tail_diamond(br, td_movk, 10, ref, bm) is None)) and
                (
                    pairp(xa_be_a64_peep_fold_tail_diamond(br, td_def16, 10, ref, bm)) and
                    (
                        pairp(xa_be_a64_peep_fold_tail_diamond(br, td_def16k, 10, ref, bm)) and
                        (
                            pairp(xa_be_a64_peep_fold_tail_diamond(br, td_ok, 10, ref, bm)) and
                            (al_equal(nth(1, own_res), o6) and al_equal(nth(2, own_res), o8))
                        )
                    )
                )
            )
        )
    )

# Seed parcopy simulator state `(cons regs mem)`: register location `"xN"`/`"dN"` or `(raw-slot k)` (via frame `fr`)
# initially holds the location itself as a unique token.
def xa_be_a64_pcmix_seed(loc, regs, mem, fr):
    if stringp(loc):
        return cons(map_put(regs, loc, loc), mem)
    else:
        return cons(regs, map_put(mem, xa_be_a64_fr_raw_map(fr).get(nth(1, loc)), loc))

# Seed every destination and source location of a parallel copy `copies` (`(dst . src)` pairs) with its own token.
def xa_be_a64_pcmix_init(copies, regs, mem, fr):
    if (copies is None):
        return cons(regs, mem)
    else:
        s1 = xa_be_a64_pcmix_seed(head(head(copies)), regs, mem, fr)
        s2 = xa_be_a64_pcmix_seed(tail(head(copies)), head(s1), tail(s1), fr)
        return xa_be_a64_pcmix_init(tail(copies), head(s2), tail(s2), fr)

# Execute the `x29`-relative move subset a lowered parallel copy may contain over register map `regs` and 8-byte slot
# map `mem` (a 16-byte `q` store also writes `hi` into the upper lane); returns `(cons regs mem)`, or nil on other ops.
def xa_be_a64_pcmix_sim(xs, regs, mem):
    if (xs is None):
        return cons(regs, mem)
    else:
        ins = head(xs)
        op = head(ins)
        a = nth(1, ins)
        b = nth(2, ins)
        off = (nth(3, ins) if pairp(tail(tail(tail(ins)))) else 0)
        mem_p = al_equal(b, 29)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("mov-rr")):
            return xa_be_a64_pcmix_sim(tail(xs), map_put(regs, ("x" + str(a)), regs.get(("x" + str(b)))), mem)
        elif al_equal(__xar_case_k, sym("fmov-dd")) or al_equal(__xar_case_k, sym("v-mov")):
            return xa_be_a64_pcmix_sim(tail(xs), map_put(regs, ("d" + str(a)), regs.get(("d" + str(b)))), mem)
        elif al_equal(__xar_case_k, sym("fmov-xd")):
            return xa_be_a64_pcmix_sim(tail(xs), map_put(regs, ("x" + str(a)), regs.get(("d" + str(b)))), mem)
        elif al_equal(__xar_case_k, sym("fmov-dx")):
            return xa_be_a64_pcmix_sim(tail(xs), map_put(regs, ("d" + str(a)), regs.get(("x" + str(b)))), mem)
        elif al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-x")):
            if al_truthy(mem_p):
                return xa_be_a64_pcmix_sim(tail(xs), map_put(regs, ("x" + str(a)), mem.get(off)), mem)
            else:
                return None
        elif al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("str-x")):
            if al_truthy(mem_p):
                return xa_be_a64_pcmix_sim(tail(xs), regs, map_put(mem, off, regs.get(("x" + str(a)))))
            else:
                return None
        elif al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("ldr-q")):
            if al_truthy(mem_p):
                return xa_be_a64_pcmix_sim(tail(xs), map_put(regs, ("d" + str(a)), mem.get(off)), mem)
            else:
                return None
        elif al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("str-d")):
            if al_truthy(mem_p):
                return xa_be_a64_pcmix_sim(tail(xs), regs, map_put(mem, off, regs.get(("d" + str(a)))))
            else:
                return None
        elif al_equal(__xar_case_k, sym("stur-q")) or al_equal(__xar_case_k, sym("str-q")):
            if al_truthy(mem_p):
                return xa_be_a64_pcmix_sim(tail(xs), regs, map_put(map_put(mem, off, regs.get(("d" + str(a)))), al_wrap((off + 8)), sym("hi")))
            else:
                return None
        else:
            return None

# True when every `(dst . src)` copy in `rem` finds `src`'s initial token at `dst` in the final simulator state.
def xa_be_a64_pcmix_check(rem, regs, mem, fr):
    if (rem is None):
        return True
    elif al_truthy((
        lambda d:
            al_equal((regs.get(d) if stringp(d) else mem.get(xa_be_a64_fr_raw_map(fr).get(nth(1, d)))), tail(head(rem)))
    )(head(head(rem)))):
        return xa_be_a64_pcmix_check(tail(rem), regs, mem, fr)
    else:
        return None

# Resolve, lower and simulate one AArch64 parallel copy, returning true when it delivers every source to its destination.
def xa_be_a64_pcmix_run(copies, fr):
    movs = xa_air_ra_resolve_parcopy(copies, "x16")
    ins = reverse(head(xa_be_a64_emit_parcopy_movs(movs, fr, [None, None, None])))
    init = xa_be_a64_pcmix_init(copies, {}, {}, fr)
    fin = xa_be_a64_pcmix_sim(ins, head(init), tail(init))
    return (xa_be_a64_pcmix_check(copies, head(fin), tail(fin), fr) if (not (fin is None)) else None)

# Compile a standalone privileged AIR-L module with `main () -> (i64)` to a Linux AArch64 ELF64 executable
# whose `_start` calls `xfn_main` and exits with its return code (for multi-target qemu-aarch64 regression tests).
# !caps: (!io !fs-rw)
def xa_be_a64_air_elf_cli():
    args = xa_obj_cli_after_dd(sys_argv())
    in_path = nth(0, args)
    out_path = nth(1, args)
    pr = xa_air_parse_str(read_file(in_path))
    m = (tail(pr) if al_truthy(head(pr)) else raise_err(("A64 AIR-L parse failed: " + str(tail(pr)))))
    cmod = (
        xa_be_a64_cmod_with_dotprod(xa_cmod_new(), sym("on"))
        if ((xa_list_len(args) >= 3) and al_equal(nth(2, args), "--a64-dotprod"))
        else xa_cmod_new()
    )
    res = xa_be_a64_compile_mod_opts(m, {}, cmod, None, True)
    irs = (raise_err(str(tail(res))) if al_truthy(xa_air_err_p(res)) else nth(1, res))
    fn_ir = xa_obj_flatten_irs_rev(irs, None)
    start_ir = [
        [sym("lbl"), "_start"],
        [sym("adr-lbl"), 28, "tc_stub"],
        [sym("bl"), "xfn_main"],
        [sym("movz"), 8, 94, 0],
        [sym("svc"), 0]
    ]
    elf = xa_be_a64_emit_elf(
        xa_append_fast(start_ir, fn_ir),
        [[sym("align16")], [sym("lbl"), "tc_stub"], [sym("zeros"), 4096]],
        0
    )
    xa_obj_write_file(out_path, xa_chunks_to_bytes(tail(elf)))
    return 0

