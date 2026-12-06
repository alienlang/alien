# [Alien pure view (python) | 2 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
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

xae_def_b_bytes_at(xae_b_bytes_u16_at, "bytes-u16-at", 2, bytes_u16_at)

xae_def_b_bytes_at(xae_b_bytes_u56_at, "bytes-u56-at", 7, bytes_u56_at)

xae_def_b_bytes_at(xae_b_bytes_u16be_at, "bytes-u16be-at", 2, bytes_u16be_at)

xae_def_b_bytes_at(xae_b_bytes_u32be_at, "bytes-u32be-at", 4, bytes_u32be_at)

xae_def_b(xae_b_fxmulhi, "fxmulhi", fxmulhi, idx, idx)

xae_def_b(xae_b_strbuf_push_u16, "strbuf-push-u16!", strbuf_push_u16_bang, any, any)

xae_def_b(xae_b_strbuf_push_u32, "strbuf-push-u32!", strbuf_push_u32_bang, any, any)

xae_def_b(xae_b_strbuf_push_u56, "strbuf-push-u56!", strbuf_push_u56_bang, any, any)

xae_def_b(xae_b_strbuf_push_u64, "strbuf-push-u64!", strbuf_push_u64_bang, any, any)

# Registers the word builtins in the global binding map built by xae-make-env-ex.
def xae_word_reg_builtins(m: XaeSymMap) -> XaeSymMap:
    return xae_reg_builtins(
        m,
        [
            sym("bytes-u16-at"),
            sym("bytes-u56-at"),
            sym("bytes-u16be-at"),
            sym("bytes-u32be-at"),
            sym("fxmulhi"),
            sym("strbuf-push-u16!"),
            sym("strbuf-push-u32!"),
            sym("strbuf-push-u56!"),
            sym("strbuf-push-u64!")
        ]
    )

# Last pure dispatch stage: the word builtins, else the unknown-builtin error.
def xae_dispatch_word(bname, arg_vals, genv):
    __xar_case_k = bname
    if al_equal(__xar_case_k, sym("bytes-u16-at")):
        return xae_b_bytes_u16_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-u56-at")):
        return xae_b_bytes_u56_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-u16be-at")):
        return xae_b_bytes_u16be_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-u32be-at")):
        return xae_b_bytes_u32be_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fxmulhi")):
        return xae_b_fxmulhi(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("strbuf-push-u16!")):
        return xae_b_strbuf_push_u16(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("strbuf-push-u32!")):
        return xae_b_strbuf_push_u32(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("strbuf-push-u56!")):
        return xae_b_strbuf_push_u56(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("strbuf-push-u64!")):
        return xae_b_strbuf_push_u64(arg_vals, genv)
    else:
        return xae_raise(("Unknown builtin: " + str(bname)))

