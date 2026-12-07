# [Alien pure view (python) | 8 fns, 0 structs | 2 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Two verified user functions with distinct tables, including a two-slot table with distinct local targets.
# local
def xav_sip_test_dump() -> list[Any]:
    return [
        sym("xa-air-mir-dump"),
        "binding-test",
        None,
        None,
        [
            [
                "xfn_sip_entry",
                0,
                0,
                True,
                [
                    [0, "xfn_sip_entry"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [9, "xfn_sip_leaf"],
                    [4, 1, 0],
                    [15, 10, "xjtbl_sip"],
                    [44, 11, 10, 1],
                    [60, 11],
                    [0, "xjta_sip"],
                    [4, 0, 7],
                    [7, 50],
                    [0, "xjtd_sip"],
                    [4, 0, 15],
                    [0, 50],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_sip", "xjta_sip", "xjtd_sip"]]
            ],
            [
                "xfn_sip_leaf",
                0,
                0,
                True,
                [
                    [0, "xfn_sip_leaf"],
                    [4, 1, 0],
                    [15, 10, "xjtbl_sip_leaf"],
                    [44, 11, 10, 1],
                    [60, 11],
                    [0, "xjta_sip_leaf"],
                    [4, 0, 7],
                    [21]
                ],
                [["xjtbl_sip_leaf", "xjta_sip_leaf"]]
            ]
        ]
    ]

# Change one byte without changing layout, to distinguish content failures from parse failures.
# local
def xav_sip_test_flip(s: str, i: int) -> str:
    return (al_sub(s, 0, i) + bytes_byte((al_at(s, i) ^ 1)) + al_sub(s, al_wrap((i + 1)), al_len(s)))

# Exercise exact binding even when all files still have valid PT_LOAD headers.
# local
# !caps: (!fs !exec)
def xav_sip_test_binding(elf: str, dump, comp: str, td: str) -> str:
    text = xav_elf_bind_form(xav_sip_test_flip(elf, 192), dump, comp, td)
    data = xav_elf_bind_form(xav_sip_test_flip(elf, al_wrap((al_len(elf) - 8))), dump, comp, td)
    dead = xav_elf_bind_form(elf, xav_sip_test_dead_dump(), comp, td)
    first_table = xav_elf_bind_form(xav_sip_test_flip(elf, al_wrap((al_len(elf) - 24))), dump, comp, td)
    if (not al_equal(text, "ELF text differs from re-encoded MIR")):
        return ("text mutation: " + text)
    elif (not al_equal(data, "ELF jump-table data differs from the MIR manifest")):
        return ("second table mutation: " + data)
    elif (not al_equal(first_table, "ELF jump-table data differs from the MIR manifest")):
        return ("first table mutation: " + first_table)
    elif (string_find(dead, "unreachable instruction", 0) < 0):
        return ("unreachable gadget block: " + dead)
    elif al_equal(xav_elf_bind_bytes(xav_sip_test_flip(elf, 128), elf), ""):
        return "accepted a modified PT_LOAD offset"
    elif al_equal(xav_elf_bind_bytes((elf + "extra"), elf), ""):
        return "accepted trailing file bytes"
    elif al_equal(xav_elf_bind_bytes(xav_sip_test_flip(elf, 176), elf), ""):
        return "accepted modified padding"
    else:
        return xav_elf_bind_form(elf, dump, comp, td)

# The caller relies on the callee's checked return ABI. A local frame address must not reach its rax.
# local
def xav_sip_test_return_dump() -> list[Any]:
    return [
        sym("xa-air-mir-dump"),
        "return-test",
        None,
        None,
        [
            [
                "xfn_sip_caller",
                0,
                0,
                True,
                [
                    [0, "xfn_sip_caller"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [9, "xfn_sip_bad_result"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                None
            ],
            [
                "xfn_sip_bad_result",
                0,
                0,
                True,
                [[0, "xfn_sip_bad_result"], [18, 5], [1, 5, 4], [20, 0], [14, 0, 5, -8], [1, 4, 5], [19, 5], [21]],
                None
            ]
        ]
    ]

# An unrestricted user argument cannot serve as the count of a staged runtime frame window.
# local
def xav_sip_test_count_dump(bounded: bool) -> list[Any]:
    body = append(
        [[0, "xfn_sip_count"], [18, 5], [1, 5, 4], [20, 1], [12, 4, 8], [142, 5, -16, 7]],
        ([[31, 7, 1]] if al_truthy(bounded) else None),
        [[14, 6, 5, -16], [9, "rt_b_vec"], [1, 4, 5], [19, 5], [21]]
    )
    return [
        sym("xa-air-mir-dump"),
        "count-test",
        None,
        None,
        [
            [
                "xfn_sip_forward_count",
                0,
                0,
                True,
                [
                    [0, "xfn_sip_forward_count"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [9, "xfn_sip_count"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                None
            ],
            ["xfn_sip_count", 1, 0, True, body, None]
        ]
    ]

# A block no control path reaches is checked for opcode and label bounds only, so its bytes must never be bound.
# local
def xav_sip_test_dead_dump() -> list[Any]:
    return [
        sym("xa-air-mir-dump"),
        "dead-test",
        None,
        None,
        [
            [
                "xfn_sip_dead",
                0,
                0,
                True,
                [
                    [0, "xfn_sip_dead"],
                    [4, 0, 7],
                    [21],
                    [0, ".Lsip_dead"],
                    [4, 0, 4198408],
                    [3, 0, 0, 1],
                    [4, 11, 4194496],
                    [60, 11],
                    [71, 208, 0],
                    [21]
                ],
                None
            ]
        ]
    ]

# Require a negative to fail at the intended verifier check, not an unrelated shape or encoder error.
# local
def xav_sip_test_mir_err(dump, diagnostic: str) -> str:
    ok, msg, _af, _mf, _mi = xav_verify_air_form_rt(dump, xav_make_rt_tables_opts(True))
    if ((not al_truthy(ok)) and (string_find(msg, diagnostic, 0) >= 0)):
        return ""
    else:
        return ("expected " + diagnostic + ": " + msg)

# Generate the candidate with independent ordered relocations, then test strict MIR and full-image binding.
# !caps: (!fs !exec)
def xav_sip_selftest(comp: str, td: str) -> str:
    dump = xav_sip_test_dump()
    fns = nth(4, dump)
    code = cons([0, "_start"], append(nth(4, head(fns)), nth(4, head(tail(fns)))))
    data = [[0, "xjtbl_sip"], [47, "xjta_sip"], [47, "xjtd_sip"], [0, "xjtbl_sip_leaf"], [47, "xjta_sip_leaf"]]
    out = xav_path_join(td, "elf-bind-fixture")
    err_ret = xav_sip_test_mir_err(xav_sip_test_return_dump(), "frame pointer passed in rax to <return>")
    err_count = xav_sip_test_mir_err(xav_sip_test_count_dump(None), "staged-array count in rdi")
    if (not al_equal(err_ret, "")):
        return err_ret
    elif (not al_equal(err_count, "")):
        return err_count
    else:
        ok_count, msg_count, _af, _mf, _mi = xav_verify_air_form_rt(xav_sip_test_count_dump(True), xav_make_rt_tables_opts(True))
        if (not al_truthy(ok_count)):
            return ("bounded dynamic staged count: " + msg_count)
        else:
            ok, msg = xav_elf_encode(comp, td, code, data, out)
            if al_truthy(ok):
                return xav_sip_test_binding(read_file(out), dump, comp, td)
            else:
                return msg

