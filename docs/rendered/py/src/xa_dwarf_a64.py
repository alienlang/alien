# [Alien pure view (python) | 10 fns, 0 structs | 1 effectful]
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
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# The 32-bit word at offset `i` of `s`.
def xa_dwa_word(s, i):
    return (al_at(s, i) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | (al_wrap((al_at(s, al_wrap((i + 2))) << 16)) | al_wrap((al_at(s, al_wrap((i + 3))) << 24)))))

# Sign-extend the low `n` bits of `v`.
def xa_dwa_sext(v, n):
    m = al_wrap((1 << (al_wrap((n - 1)) & 63)))
    if al_num_eq((v & m), 0):
        return v
    else:
        return al_wrap((v - al_wrap((m << 1))))

# Branch record of kind `k` whose `n`-bit word offset field starts at bit `lo` of `w`.
def xa_dwa_branch(w, k, lo, n):
    return xa_dwc_pk(
        4,
        k,
        al_wrap((al_wrap((4 * xa_dwa_sext(((w >> (lo & 63)) & al_wrap((al_wrap((1 << (n & 63))) - 1))), n))) - 4))
    )

# Amount of an `add`/`sub` (immediate) word: imm12, shifted left 12 when bit 22 is set.
def xa_dwa_addsub_imm(w):
    imm = ((w >> 10) & 4095)
    if al_num_eq((w & 4194304), 0):
        return imm
    else:
        return al_wrap((imm << 12))

# Classify a branch, exception or system word, or nil when it is none of them.
def xa_dwa_cls_branch(w):
    if al_num_eq((w & 4227858432), 335544320):
        return xa_dwa_branch(w, 9, 0, 26)
    elif al_num_eq((w & 4227858432), 2483027968):
        return xa_dwa_branch(w, 18, 0, 26)
    elif al_num_eq((w & 4278190096), 1409286144):
        return xa_dwa_branch(w, 10, 5, 19)
    elif al_num_eq((w & 2113929216), 872415232):
        return xa_dwa_branch(w, 10, 5, 19)
    elif al_num_eq((w & 2113929216), 905969664):
        return xa_dwa_branch(w, 10, 5, 14)
    elif al_num_eq((w & 4294966303), 3592355840):
        return xa_dwc_pk(4, 11, 0)
    elif al_num_eq((w & 4294966303), 3594452992):
        return xa_dwc_pk(4, 18, xa_dwc_no_target())
    elif al_num_eq((w & 4294966303), 3596550144):
        return xa_dwc_pk(4, 8, 0)
    elif al_num_eq((w & 4292870175), 3558866944):
        return xa_dwc_pk(4, 12, 0)
    elif al_num_eq((w >> 16), 0):
        return xa_dwc_pk(4, 12, 0)
    else:
        return None

# Classify an `add`/`sub` (immediate) or logical (immediate) word that may name sp: the tracked frame forms, any
# other write to sp (kind 13) or to x29 (kind 14), or nil.
def xa_dwa_cls_imm(w):
    rd = (w & 31)
    if al_num_eq(w, 2432697341):
        return xa_dwc_pk(4, 5, 0)
    elif al_num_eq(w, 2432697279):
        return xa_dwc_pk(4, 6, 0)
    elif al_num_eq((w & 4286579711), 3506439167):
        return xa_dwc_pk(4, 3, xa_dwa_addsub_imm(w))
    elif al_num_eq((w & 4286579711), 2432697343):
        return xa_dwc_pk(4, 4, xa_dwa_addsub_imm(w))
    elif (al_num_eq((w & 520093696), 285212672) and al_num_eq((w & 536870912), 0) and al_num_eq(rd, 31)):
        return xa_dwc_pk(4, 13, 0)
    elif (al_num_eq((w & 528482304), 301989888) and
        (not al_num_eq((w & 1610612736), 1610612736)) and
        al_num_eq(rd, 31)):
        return xa_dwc_pk(4, 13, 0)
    elif (al_num_eq((w & 469762048), 268435456) and al_num_eq(rd, 29)):
        return xa_dwc_pk(4, 14, 0)
    else:
        return None

# Classify a load/store word: the frame-record pair forms, any load into x29 (kind 14), any write-back to sp
# (kind 13), or nil (plain).
def xa_dwa_cls_ldst(w):
    rt = (w & 31)
    rn = ((w >> 5) & 31)
    rt2 = ((w >> 10) & 31)
    pair = al_bool(al_num_eq((w & 973078528), 671088640))
    load = al_bool((not al_num_eq((w & 4194304), 0)))
    if al_num_eq((w & 4290805759), 2843769853):
        return xa_dwc_pk(4, 19, al_wrap((-8 * xa_dwa_sext(((w >> 15) & 127), 7))))
    elif al_num_eq((w & 4290805759), 2831186941):
        return xa_dwc_pk(4, 20, al_wrap((8 * xa_dwa_sext(((w >> 15) & 127), 7))))
    elif (al_truthy(pair) and al_truthy(load) and (al_num_eq(rt, 29) or al_num_eq(rt2, 29))):
        return xa_dwc_pk(4, 14, 0)
    elif ((not al_truthy(pair)) and
        al_truthy(load) and
        al_num_eq(rt, 29) and
        al_num_eq((w & 1006632960), 939524096)):
        return xa_dwc_pk(4, 14, 0)
    elif (al_num_eq(rn, 31) and
        al_truthy(pair) and
        (not al_num_eq((w & 25165824), 16777216)) and
        (not al_num_eq((w & 25165824), 0))):
        return xa_dwc_pk(4, 13, 0)
    elif (al_num_eq(rn, 31) and
        (not al_truthy(pair)) and
        al_num_eq((w & 1006632960), 939524096) and
        al_num_eq((w & 16777216), 0) and
        al_num_eq((w & 2097152), 0) and
        al_num_eq((w & 1024), 1024)):
        return xa_dwc_pk(4, 13, 0)
    else:
        return None

# Decode the AArch64 instruction at offset `i` of `s` into a packed record (0 when it runs past `end`).
def xa_dwa_decode(s, i, end):
    if (al_wrap((i + 4)) > end):
        return 0
    else:
        w = xa_dwa_word(s, i)
        op0 = ((w >> 25) & 15)
        if al_num_eq((op0 & 14), 10):
            b = xa_dwa_cls_branch(w)
            if (b is None):
                return xa_dwc_pk(4, 0, 0)
            else:
                return b
        elif al_num_eq((op0 & 14), 8):
            b = xa_dwa_cls_imm(w)
            if (b is None):
                return xa_dwc_pk(4, 0, 0)
            else:
                return b
        elif al_num_eq((op0 & 5), 4):
            b = xa_dwa_cls_ldst(w)
            if (b is None):
                return xa_dwc_pk(4, 0, 0)
            else:
                return b
        elif (al_num_eq((op0 & 7), 5) and al_num_eq((w & 31), 29)):
            return xa_dwc_pk(4, 14, 0)
        else:
            if al_num_eq((w >> 16), 0):
                return xa_dwc_pk(4, 12, 0)
            else:
                return xa_dwc_pk(4, 0, 0)

# Final link of every AArch64 static ELF: an ordinary build gets `xa-be-a64-link-runtime-packed` unchanged; a module
# flagged `:dbg` gets `#(xa-dwarf-capture parts funs)` instead, the linker parts having the x86-64 finisher's shape.
def xa_dwarf_a64_link(cmod, code_chunks, rt_data, udata, jit_note_p):
    if (xa_cmod_xcmdbg(cmod) is None):
        return xa_be_a64_link_runtime_packed(code_chunks, rt_data, udata, jit_note_p)
    else:
        return [
            sym("xa-dwarf-capture"),
            xa_be_a64_link_runtime_parts(code_chunks, rt_data, udata, jit_note_p),
            xa_cmod_xcmfuns(cmod)
        ]

# `-g` twin of `xa-compile-air-a64-to-elf-full-prof`: compiles exactly as it does with the module flagged `:dbg`, then
# appends DWARF 4 debug info, AArch64 CFI and a symbol table to the unchanged image (`dbg` as for
# `xa-compile-air-m4b-elf-dbg`). Returns the finished ELF as one byte string.
# !caps: (!jit !io !fs-ro !try)
def xa_compile_air_a64_elf_dbg(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, dbg):
    cmod0 = xa_be_a64_cmod_with_lse(
        xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, True),
        xa_be_a64_cli_lse_p()
    )
    cap = xa_be_a64_build_elf_from_cmod(xa_cmod_upd(cmod0, _dbg, True), prof)
    if (vecp(cap) and al_eq(al_at(cap, 0), sym("xa-dwarf-capture"))):
        return xa_dwarf_elf_from_capture(cap, dbg, True)
    else:
        raise RuntimeError("-g: internal error: the AArch64 pipeline dropped the debug-info request")

