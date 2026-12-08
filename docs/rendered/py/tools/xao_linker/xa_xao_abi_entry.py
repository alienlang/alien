# [Alien pure view (python) | 7 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Vet the `abi-entry` records of one XIF1 interface text before it is parsed; the stub accepts every interface.
def xa_xao_abi_entry_check(text: str) -> bool:
    return True

# True when the relocation against worker alias `sym` in linked object `obj` (index `oi`) is a checked direct call
# or jump backed by a matching importer record and provider descriptor, given every linked object `iobjs`, the target
# (`is-a64`) and the alias owners `owners` (alias -> defining object index); the stub accepts it.
def xa_xao_abi_entry_rel_ok_p(sym_2: str, oi: int, obj: list[Any], iobjs: list[XalIdxobjpair], is_a64: bool, owners: XalIntmap) -> bool:
    return True

# `(vec owners err)` after recording every `__air_w_*` definition of the packed `[u32 off, u32 slen, sym]*` table
# `bin` of object `oi` in `owners`; `err` names an alias a second object defines (no COMDAT folding), else nil.
def xa_xao_abi_entry_owners_bin(bin: str, pos: int, n: int, oi: int, owners: XalIntmap) -> list[Any]:
    if (pos >= n):
        return [owners, None]
    else:
        slen = xal_read_u32_at(bin, al_wrap((pos + 4)))
        s0 = al_wrap((pos + 8))
        sym_2 = xal_read_slice_at(bin, s0, slen, "def sym")
        w_p = string_eq_at(sym_2, 0, "__air_w_")
        prev = (owners.get(sym_2) if al_truthy(w_p) else None)
        if (not al_truthy(w_p)):
            return xa_xao_abi_entry_owners_bin(bin, al_wrap((s0 + slen)), n, oi, owners)
        elif ((not (prev is None)) and (not al_num_eq(prev, oi))):
            return [
                owners,
                ("Link error: guard-eliding worker alias " + sym_2 + " is defined twice or by a foreign object")
            ]
        else:
            return xa_xao_abi_entry_owners_bin(bin, al_wrap((s0 + slen)), n, oi, map_put(owners, sym_2, oi))

# `(vec owners err)` over the global text and deferred closure definition tables of every user object of `iobjs`
# (the objects xal-check-dup-syms walks), pinning each worker alias to its one defining object.
def xa_xao_abi_entry_owners(iobjs: list[XalIdxobjpair], owners: XalIntmap) -> list[Any]:
    if (iobjs is None):
        return [owners, None]
    else:
        oi = head(head(iobjs))
        obj = tail(head(iobjs))
        if (al_truthy(al_at(obj, 2)) or (not al_truthy(xal_obj_has_local_pfx(al_at(obj, 0))))):
            return xa_xao_abi_entry_owners(tail(iobjs), owners)
        else:
            r1 = xa_xao_abi_entry_owners_bin(al_at(obj, 7), 0, al_len(al_at(obj, 7)), oi, owners)
            r2 = (
                r1
                if al_truthy(al_at(r1, 1))
                else xa_xao_abi_entry_owners_bin(al_at(obj, 15), 0, al_len(al_at(obj, 15)), oi, al_at(r1, 0))
            )
            if al_truthy(al_at(r2, 1)):
                return r2
            else:
                return xa_xao_abi_entry_owners(tail(iobjs), al_at(r2, 0))

# First diagnostic for a relocation of object `obj` (index `oi`, packed relocation symbol table `rbin`) against a
# worker alias that xa-xao-abi-entry-rel-ok-p rejects, or nil; `ctx` is `(vec iobjs is-a64 owners)`.
def xa_xao_abi_entry_obj_rels(rbin: str, pos: int, n: int, oi: int, obj: list[Any], ctx: list[Any]) -> Any:
    if (pos >= n):
        return None
    else:
        sym_2, npos = xal_read_str_at(rbin, pos)
        if (al_truthy(string_eq_at(sym_2, 0, "__air_w_")) and
            (not al_truthy(xa_xao_abi_entry_rel_ok_p(sym_2, oi, obj, al_at(ctx, 0), al_at(ctx, 1), al_at(ctx, 2))))):
            return ("Link error: relocation against guard-eliding worker alias " + sym_2 + " in " + str(al_at(obj, 0)) + " is not a checked direct call")
        else:
            return xa_xao_abi_entry_obj_rels(rbin, npos, n, oi, obj, ctx)

# First relocation diagnostic over the final packed relocation tables of the objects `xs` (fresh or decoded), or nil.
def xa_xao_abi_entry_rels_loop(xs: list[XalIdxobjpair], ctx: list[Any]) -> Any:
    if (xs is None):
        return None
    else:
        obj = tail(head(xs))
        err = xa_xao_abi_entry_obj_rels(al_at(obj, 13), 0, al_len(al_at(obj, 13)), head(head(xs)), obj, ctx)
        if al_truthy(err):
            return err
        else:
            return xa_xao_abi_entry_rels_loop(tail(xs), ctx)

# Full `abi-entry` link check over every linked object `iobjs` for the target `is-a64`: pin each worker alias to one
# defining object, then check every relocation against one; returns the first diagnostic or nil.
def xa_xao_abi_entry_verify_links(iobjs: list[XalIdxobjpair], is_a64: bool) -> Any:
    ow = xa_xao_abi_entry_owners(iobjs, {})
    if al_truthy(al_at(ow, 1)):
        return al_at(ow, 1)
    else:
        return xa_xao_abi_entry_rels_loop(iobjs, [iobjs, is_a64, al_at(ow, 0)])

