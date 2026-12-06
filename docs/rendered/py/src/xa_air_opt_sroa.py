# [Alien pure view (python) | 101 fns, 0 structs | 0 effectful]
from __future__ import annotations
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Integer key of instruction `i` of block `b` in the per-function action maps.
def xa_air_sroa_key(b, i):
    return al_wrap((al_wrap((b * 1048576)) + i))

# Variable name of a `(var name)` operand, or nil for any other operand.
def xa_air_sroa_vname(op):
    if (pairp(op) and al_eq(head(op), sym("var"))):
        return nth(1, op)
    else:
        return None

# Fixnum payload of an `(imm-i k)` operand, or nil (also for a 64-bit literal outside the fixnum range, so constant
# folding never feeds a BigInt to the `fx*` ops).
def xa_air_sroa_imm_int(op):
    if (pairp(op) and
        al_eq(head(op), sym("imm-i")) and
        numberp(nth(1, op)) and
        (not f64p(nth(1, op))) and
        al_truthy(xa_air_l_fixnum_fits(nth(1, op)))):
        return nth(1, op)
    else:
        return None

# Type string of an `(imm-type T)` operand, or nil.
def xa_air_sroa_imm_type(op):
    if (pairp(op) and al_eq(head(op), sym("imm-type"))):
        return str(nth(1, op))
    else:
        return None

# Single destination name of an instruction, or nil when it has none or several.
def xa_air_sroa_dst1(ins):
    dsts = xa_air_inst_dsts(ins)
    if (pairp(dsts) and (tail(dsts) is None)):
        return xa_air_v_dst_name(head(dsts))
    else:
        return None

# True when a field operand of AIR type `ty` can stand in for a read: a variable, or an immediate one instruction
# rematerializes (`h.const` for `val`, `l.add k 0` for `i64`).
def xa_air_sroa_op_ok_p(op, ty):
    tag = (head(op) if pairp(op) else None)
    if al_eq(tag, sym("var")):
        return True
    elif al_equal(ty, "i64"):
        return al_eq(tag, sym("imm-i"))
    elif al_equal(ty, "val"):
        return (
            al_eq(tag, sym("imm-i")) or
            (al_eq(tag, sym("imm-nil")) or (al_eq(tag, sym("imm-t")) or al_eq(tag, sym("imm-sym"))))
        )
    else:
        return None

# Root record of one candidate: (kind tag hdr slots elems ptr def-key del-keys). `slots` maps a tagged byte offset to
# `(type . operand)`, `elems` holds the pair fields `(car cdr)`, `ptr` names the raw allocation (or nil), `def-key`
# keys the defining instruction and `del-keys` the allocation and its initializing stores.
def xa_air_sroa_mk_root(kind, tag, hdr, slots, elems, ptr, def_key, del_keys):
    return [kind, tag, hdr, slots, elems, ptr, def_key, del_keys]

# Kind name of a root record.
def xa_air_sroa_r_kind(r):
    return nth(0, r)

# Pointer tag of a root record.
def xa_air_sroa_r_tag(r):
    return nth(1, r)

# Header word of a root record (nil for a pair).
def xa_air_sroa_r_hdr(r):
    return nth(2, r)

# Tagged-offset slot map of a root record.
def xa_air_sroa_r_slots(r):
    return nth(3, r)

# Pair fields `(car cdr)` of a root record.
def xa_air_sroa_r_elems(r):
    return nth(4, r)

# Header kind name of a scalar-replaceable raw allocation (raw i64/f64 struct or boxed vector), or nil.
def xa_air_sroa_hdr_kind(hdr):
    k = (hdr & 255)
    if al_num_eq(k, 152):
        return "raw-i64-struct"
    elif al_num_eq(k, 120):
        return "raw-f64-struct"
    elif al_num_eq(k, 104):
        return "vec"
    else:
        return None

# Static result of an `h.is` / `h.check` kind test on a root ('yes, 'no, or nil when undecided), evaluated exactly as
# H-to-L lowers the test (`xa-air-h2l-kind-spec`): a pair has pointer tag 1, every other root pointer tag 5 and the
# header subtag of its kind (so `vec` also holds for a raw struct), and a fresh record is never nil or a number.
def xa_air_sroa_kind_test(r, k):
    spec = xa_air_h2l_kind_spec(k)
    tag = xa_air_sroa_r_tag(r)
    hdr = xa_air_sroa_r_hdr(r)
    sub = (None if (hdr is None) else (hdr & 248))
    if (spec is None):
        return None
    elif al_eq(head(spec), sym("word")):
        return sym("no")
    elif al_eq(head(spec), sym("tag")):
        if al_equal(tail(spec), tag):
            return sym("yes")
        else:
            return sym("no")
    elif al_eq(head(spec), sym("subtags")):
        if (al_equal(tag, 5) and (not (sub is None)) and al_truthy(xa_air_sroa_int_in_p(sub, tail(spec)))):
            return sym("yes")
        else:
            return sym("no")
    elif al_eq(head(spec), sym("number")):
        return sym("no")
    elif al_eq(head(spec), sym("list")):
        if al_equal(tag, 1):
            return sym("yes")
        else:
            return sym("no")
    else:
        return None

# Static truth of an `h.refine` / `h.check` fact on a root: kind and pointer-tag facts are decided, any other fact is not.
def xa_air_sroa_fact_test(r, f):
    if (pairp(f) and al_equal(head(f), "kind")):
        return xa_air_sroa_kind_test(r, nth(1, f))
    elif (pairp(f) and al_equal(head(f), "tag")):
        if al_equal(nth(1, f), xa_air_sroa_r_tag(r)):
            return sym("yes")
        else:
            return sym("no")
    else:
        return None

# Adds one to `cnt[name]` for each `(var name)` of `ops` (block-reference arguments included) that `keys` holds.
def xa_air_sroa_count_refs(ops, keys, cnt):
    if (ops is None):
        return cnt
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("var")):
            nm = nth(1, op)
            c = cnt.get(nm)
            return xa_air_sroa_count_refs(tail(ops), keys, (map_put(cnt, nm, al_wrap(((0 if (c is None) else c) + 1))) if (nm in keys) else cnt))
        elif al_eq(tag, sym("blk-ref")):
            return xa_air_sroa_count_refs(xa_append_fast(nth(2, op), tail(ops)), keys, cnt)
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_sroa_count_refs(cons(nth(2, op), tail(ops)), keys, cnt)
        else:
            return xa_air_sroa_count_refs(tail(ops), keys, cnt)

# Pass A over one block: indexes `l.alloc` results as `name -> (blk idx size hdr)`.
def xa_air_sroa_scan_allocs(insts, i, n, b, allocs):
    if (i >= n):
        return allocs
    else:
        ins = al_vec_ref(insts, i)
        args = xa_air_inst_args(ins)
        d0 = xa_air_sroa_dst1(ins)
        ok = (
            al_bool((not (d0 is None))) and
            (
                al_equal(str(xa_air_inst_op(ins)), "l.alloc") and
                (
                    al_bool(al_num_eq(xa_list_len(args), 2)) and
                    (
                        al_bool((not (xa_air_sroa_imm_int(nth(0, args)) is None))) and
                        al_bool((not (xa_air_sroa_imm_int(nth(1, args)) is None)))
                    )
                )
            )
        )
        return xa_air_sroa_scan_allocs(insts, al_wrap((i + 1)), n, b, (
            map_put(allocs, d0, [b, i, xa_air_sroa_imm_int(nth(0, args)), xa_air_sroa_imm_int(nth(1, args))])
            if al_truthy(ok)
            else allocs
        ))

# Pass B over one block: for every `l.alloc` pointer, records its `l.store`s `(b i type off val)` and `l.tag`s
# `(b i dst tag)` and counts every reference. Returns `(stores tags refs)`.
def xa_air_sroa_scan_ptr_uses(insts, i, n, b, allocs, st):
    if (i >= n):
        return st
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        p = (
            xa_air_sroa_vname((head(args) if al_equal(op, "l.tag") else nth(1, args)))
            if pairp(args)
            else None
        )
        hit = (al_bool((not (p is None))) and al_bool((p in allocs)))
        refs = xa_air_sroa_count_refs(args, allocs, nth(2, st))
        stores = (
            map_put(nth(0, st), p, cons(
                [b, i, xa_air_sroa_imm_type(nth(0, args)), xa_air_sroa_imm_int(nth(2, args)), nth(3, args)],
                (nth(0, st)).get(p)
            ))
            if (al_truthy(hit) and
                al_equal(op, "l.store") and
                al_num_eq(xa_list_len(args), 4) and
                (not (xa_air_sroa_imm_type(nth(0, args)) is None)) and
                (not (xa_air_sroa_imm_int(nth(2, args)) is None)))
            else nth(0, st)
        )
        tags = (
            map_put(nth(1, st), p, cons([b, i, xa_air_sroa_dst1(ins), xa_air_sroa_imm_int(nth(1, args))], (nth(1, st)).get(p)))
            if (al_truthy(hit) and
                al_equal(op, "l.tag") and
                al_num_eq(xa_list_len(args), 2) and
                (not (xa_air_sroa_dst1(ins) is None)) and
                (not (xa_air_sroa_imm_int(nth(1, args)) is None)))
            else nth(1, st)
        )
        return xa_air_sroa_scan_ptr_uses(insts, al_wrap((i + 1)), n, b, allocs, [stores, tags, refs])

# Folds a raw allocation's stores into a tagged-offset slot map plus the keys to delete, or nil when a store is not an
# 8-byte aligned in-bounds i64/val/f64 field write between the allocation `ai` and the tag `ti` of block `ab`, writes a
# slot twice, or stores a value no read can rematerialize.
def xa_air_sroa_store_slots(sts, ab, ai, ti, size, tag, slots, dels):
    if (sts is None):
        return cons(slots, dels)
    else:
        s = head(sts)
        ty = nth(2, s)
        off = nth(3, s)
        key = al_wrap((off - tag))
        if (al_num_eq(nth(0, s), ab) and
            (nth(1, s) > ai) and
            (nth(1, s) < ti) and
            (al_equal(ty, "i64") or al_equal(ty, "val") or al_equal(ty, "f64")) and
            (off >= 8) and
            (al_wrap((off + 8)) <= size) and
            al_num_eq((off % 8), 0) and
            (not (key in slots)) and
            al_truthy(xa_air_sroa_op_ok_p(nth(4, s), ty))):
            return xa_air_sroa_store_slots(tail(sts), ab, ai, ti, size, tag, map_put(slots, key, cons(ty, nth(4, s))), cons(xa_air_sroa_key(nth(0, s), nth(1, s)), dels))
        else:
            return None

# Root record `(name . record)` of one tagged raw allocation, or nil when its tag, header, stores or reference count
# (every reference must be one of its own initializing stores or its single `l.tag`) disqualify it.
def xa_air_sroa_alloc_root(p, ainfo, stores, tags, refs):
    tg = tags.get(p)
    sts = stores.get(p)
    nref = refs.get(p)
    ab = nth(0, ainfo)
    ai = nth(1, ainfo)
    size = nth(2, ainfo)
    hdr = nth(3, ainfo)
    kind = xa_air_sroa_hdr_kind(hdr)
    if (pairp(tg) and
        (tail(tg) is None) and
        (not (kind is None)) and
        al_num_eq(nth(3, head(tg)), 5) and
        al_num_eq(nth(0, head(tg)), ab) and
        al_num_eq(al_wrap((hdr // 256)), size) and
        (not (nref is None)) and
        al_num_eq(nref, al_wrap((xa_list_len(sts) + 1)))):
        sr = xa_air_sroa_store_slots(sts, ab, ai, nth(1, head(tg)), size, 5, {}, None)
        if (sr is None):
            return None
        else:
            return cons(
                nth(2, head(tg)),
                xa_air_sroa_mk_root(kind, 5, hdr, head(sr), None, p, xa_air_sroa_key(ab, nth(1, head(tg))), cons(xa_air_sroa_key(ab, ai), tail(sr)))
            )
    else:
        return None

# Element slots of an `h.vec.new` root (element k at tagged offset 11+8k), or nil when an element cannot be read back.
def xa_air_sroa_vec_slots(args, k, slots):
    if (args is None):
        return slots
    elif (not al_truthy(xa_air_sroa_op_ok_p(head(args), "val"))):
        return None
    else:
        return xa_air_sroa_vec_slots(tail(args), al_wrap((k + 1)), map_put(slots, al_wrap((11 + al_wrap((k * 8)))), cons("val", head(args))))

# Root record of a fresh composite value instruction (`h.vec.new` boxed vector or `h.cons` pair), or nil.
def xa_air_sroa_value_root(op, args, key):
    if (al_equal(op, "h.cons") and
        al_num_eq(xa_list_len(args), 2) and
        al_truthy(xa_air_sroa_op_ok_p(nth(0, args), "val")) and
        al_truthy(xa_air_sroa_op_ok_p(nth(1, args), "val"))):
        return xa_air_sroa_mk_root("pair", 1, None, {}, args, None, key, None)
    elif (al_equal(op, "h.vec.new") and pairp(args)):
        n = xa_list_len(args)
        slots = xa_air_sroa_vec_slots(args, 0, map_put({}, 3, cons("i64", [sym("imm-i"), n])))
        if (slots is None):
            return None
        else:
            return xa_air_sroa_mk_root("vec", 5, al_wrap((al_wrap((al_wrap((16 + al_wrap((n * 8)))) * 256)) + 104)), slots, None, None, key, None)
    else:
        return None

# Pass C over one block: collects composite value roots, the `h.refine` / `h.check` forwarding pairs `(dst . src)` and
# `h.const` integer and symbol constants. Returns `(roots names fwds)`.
def xa_air_sroa_scan_values(insts, i, n, b, acc):
    if (i >= n):
        return acc
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        d0 = xa_air_sroa_dst1(ins)
        r = (None if (d0 is None) else xa_air_sroa_value_root(op, args, xa_air_sroa_key(b, i)))
        src = (None if (d0 is None) else (xa_air_sroa_vname(head(args)) if al_equal(op, "h.refine") else (xa_air_sroa_vname(nth(1, args)) if al_equal(op, "h.check") else None)))
        return xa_air_sroa_scan_values(insts, al_wrap((i + 1)), n, b, [
            (nth(0, acc) if (r is None) else map_put(nth(0, acc), d0, r)),
            (nth(1, acc) if (r is None) else cons(d0, nth(1, acc))),
            (nth(2, acc) if (src is None) else cons(cons(d0, src), nth(2, acc)))
        ])

# Adds the raw allocation roots of `ps` (allocation pointer names) to `(roots names fwds)`.
def xa_air_sroa_add_alloc_roots(ps, allocs, st, acc):
    if (ps is None):
        return acc
    else:
        pr = xa_air_sroa_alloc_root(head(ps), allocs.get(head(ps)), nth(0, st), nth(1, st), nth(2, st))
        return xa_air_sroa_add_alloc_roots(tail(ps), allocs, st, (
            acc
            if (pr is None)
            else [map_put(nth(0, acc), head(pr), tail(pr)), cons(head(pr), nth(1, acc)), nth(2, acc)]
        ))

# Discovery pass C over all blocks: composite value roots and forwarding pairs. Returns `(roots names fwds)`.
def xa_air_sroa_values_loop(blocks, b, nb, acc):
    if (b >= nb):
        return acc
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_sroa_values_loop(blocks, al_wrap((b + 1)), nb, xa_air_sroa_scan_values(insts, 0, al_len(insts), b, acc))

# Discovery pass B over all blocks (terminators included in the reference counts). Returns `(stores tags refs)`.
def xa_air_sroa_ptr_loop(blocks, b, nb, allocs, st):
    if (b >= nb):
        return st
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        st1 = xa_air_sroa_scan_ptr_uses(insts, 0, al_len(insts), b, allocs, st)
        refs = xa_air_sroa_count_refs(xa_air_term_args(xa_air_blk_term(blk)), allocs, nth(2, st1))
        return xa_air_sroa_ptr_loop(blocks, al_wrap((b + 1)), nb, allocs, [nth(0, st1), nth(1, st1), refs])

# Collects the `l.alloc` pointers of all blocks as `name -> (blk idx size hdr)`.
def xa_air_sroa_allocs_loop(blocks, b, nb, allocs):
    if (b >= nb):
        return allocs
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_sroa_allocs_loop(blocks, al_wrap((b + 1)), nb, xa_air_sroa_scan_allocs(insts, 0, al_len(insts), b, allocs))

# Runs candidate discovery over a function's blocks. Returns `(roots names fwds)`.
def xa_air_sroa_discover(blocks, nb):
    acc = xa_air_sroa_values_loop(blocks, 0, nb, [{}, None, None])
    allocs = xa_air_sroa_allocs_loop(blocks, 0, nb, {})
    if al_num_eq(al_len(allocs), 0):
        return acc
    else:
        st = xa_air_sroa_ptr_loop(blocks, 0, nb, allocs, [{}, {}, {}])
        return xa_air_sroa_add_alloc_roots(map_keys(nth(1, st)), allocs, st, acc)

# Records every block-reference target of `ops` (and its argument list) into `inc` (name -> list of arg lists).
def xa_air_sroa_edges(ops, inc):
    if (ops is None):
        return inc
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("blk-ref")):
            return xa_air_sroa_edges(tail(ops), map_put(inc, nth(1, op), cons(nth(2, op), inc.get(nth(1, op)))))
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_sroa_edges(cons(nth(2, op), tail(ops)), inc)
        else:
            return xa_air_sroa_edges(tail(ops), inc)

# Marks block-reference targets of instruction operands (handlers) as ineligible for parameter aliasing.
def xa_air_sroa_inst_targets(insts, i, n, badt):
    if (i >= n):
        return badt
    else:
        return xa_air_sroa_inst_targets(insts, al_wrap((i + 1)), n, xa_air_sroa_mark_edge_targets(xa_air_inst_args(al_vec_ref(insts, i)), badt))

# Adds every block-reference target name of `ops` to the set `badt`.
def xa_air_sroa_mark_edge_targets(ops, badt):
    if (ops is None):
        return badt
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("blk-ref")):
            return xa_air_sroa_mark_edge_targets(tail(ops), map_put(badt, nth(1, op), True))
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_sroa_mark_edge_targets(cons(nth(2, op), tail(ops)), badt)
        else:
            return xa_air_sroa_mark_edge_targets(tail(ops), badt)

# Builds `(inc . badt)`: the terminator edges into each block and the blocks whose parameters may not alias (entry,
# handler blocks and instruction-level targets).
def xa_air_sroa_cfg_loop(blocks, b, nb, inc, badt):
    if (b >= nb):
        return cons(inc, badt)
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        badt1 = (
            map_put(badt, xa_air_blk_name(blk), True)
            if (al_num_eq(b, 0) or al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")))
            else badt
        )
        return xa_air_sroa_cfg_loop(blocks, al_wrap((b + 1)), nb, xa_air_sroa_edges(xa_air_term_args(xa_air_blk_term(blk)), inc), xa_air_sroa_inst_targets(insts, 0, al_len(insts), badt1))

# Forwards aliases through `h.refine` / `h.check` pairs. Returns `(alias . changed)`.
def xa_air_sroa_alias_fwds(fwds, alias, chg):
    if (fwds is None):
        return cons(alias, chg)
    else:
        f = head(fwds)
        r = alias.get(tail(f))
        if ((r is None) or (head(f) in alias)):
            return xa_air_sroa_alias_fwds(tail(fwds), alias, chg)
        else:
            return xa_air_sroa_alias_fwds(tail(fwds), map_put(alias, head(f), r), True)

# Common root of argument `j` over every incoming argument list, or nil when one is missing or not an alias of it.
def xa_air_sroa_common_root(arglists, j, alias, root):
    if (arglists is None):
        return root
    else:
        nm = xa_air_sroa_vname(nth(j, head(arglists)))
        r = (None if (nm is None) else alias.get(nm))
        if ((r is None) or ((not (root is None)) and (not al_equal(r, root)))):
            return None
        else:
            return xa_air_sroa_common_root(tail(arglists), j, alias, r)

# Aliases each parameter of one block whose incoming arguments all alias one root; records it in `pmap`
# (name -> (block . index)). Returns `(alias pmap changed)`.
def xa_air_sroa_alias_bparams(ps, j, bname, arglists, nps, alias, pmap, chg):
    if (ps is None):
        return [alias, pmap, chg]
    else:
        nm = xa_air_v_param_name(head(ps))
        r = (
            None
            if ((nm in alias) or (arglists is None))
            else xa_air_sroa_common_root(arglists, j, alias, None)
        )
        lens_ok = xa_air_sroa_arg_lens_p(arglists, nps)
        if ((not (r is None)) and al_truthy(lens_ok)):
            return xa_air_sroa_alias_bparams(tail(ps), al_wrap((j + 1)), bname, arglists, nps, map_put(alias, nm, r), map_put(pmap, nm, cons(bname, j)), True)
        else:
            return xa_air_sroa_alias_bparams(tail(ps), al_wrap((j + 1)), bname, arglists, nps, alias, pmap, chg)

# True when every incoming argument list has exactly `n` entries.
def xa_air_sroa_arg_lens_p(arglists, n):
    if (arglists is None):
        return True
    elif (not al_num_eq(xa_list_len(head(arglists)), n)):
        return None
    else:
        return xa_air_sroa_arg_lens_p(tail(arglists), n)

# One parameter-aliasing sweep over all eligible blocks. Returns `(alias pmap changed)`.
def xa_air_sroa_alias_blocks(blocks, b, nb, inc, badt, alias, pmap, chg):
    if (b >= nb):
        return [alias, pmap, chg]
    else:
        blk = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk)
        ps = xa_air_blk_params(blk)
        if ((ps is None) or (bname in badt)):
            return xa_air_sroa_alias_blocks(blocks, al_wrap((b + 1)), nb, inc, badt, alias, pmap, chg)
        else:
            r = xa_air_sroa_alias_bparams(ps, 0, bname, inc.get(bname), xa_list_len(ps), alias, pmap, chg)
            return xa_air_sroa_alias_blocks(blocks, al_wrap((b + 1)), nb, inc, badt, nth(0, r), nth(1, r), nth(2, r))

# Alias fixpoint over forwarding instructions and block parameters (bounded by `fuel` sweeps).
# Returns `(alias . pmap)`, `alias` mapping every alias name (roots included) to its root name.
def xa_air_sroa_alias_fix(blocks, inc, badt, fwds, alias, pmap, fuel: int):
    fr = xa_air_sroa_alias_fwds(fwds, alias, None)
    br = xa_air_sroa_alias_blocks(blocks, 0, al_len(blocks), inc, badt, head(fr), pmap, None)
    if ((fuel > 0) and (al_truthy(tail(fr)) or al_truthy(nth(2, br)))):
        return xa_air_sroa_alias_fix(blocks, inc, badt, fwds, nth(0, br), nth(1, br), al_wrap((fuel - 1)))
    else:
        return cons(nth(0, br), nth(1, br))

# Seeds the alias map with each root naming itself.
def xa_air_sroa_seed_alias(names, alias):
    if (names is None):
        return alias
    else:
        return xa_air_sroa_seed_alias(tail(names), map_put(alias, head(names), head(names)))

# Active root record of an operand (an alias of a root in `good`), or nil.
def xa_air_sroa_op_root(op, ctx, good):
    nm = xa_air_sroa_vname(op)
    rn = (None if (nm is None) else (nth(1, ctx)).get(nm))
    if ((not (rn is None)) and (rn in good)):
        return (nth(0, ctx)).get(rn)
    else:
        return None

# Known i64 integer of an operand (`imm-i` or a propagated i64 constant), or nil.
def xa_air_sroa_ci_of(op, ci):
    k = xa_air_sroa_imm_int(op)
    if (not (k is None)):
        return k
    else:
        nm = xa_air_sroa_vname(op)
        if (nm is None):
            return None
        else:
            return ci.get(nm)

# Known val constant of an operand as `(i . k)` or `(s . name)`, or nil.
def xa_air_sroa_cv_of(op, cv):
    tag = (head(op) if pairp(op) else None)
    if al_eq(tag, sym("imm-i")):
        if (xa_air_sroa_imm_int(op) is None):
            return None
        else:
            return cons(sym("i"), nth(1, op))
    elif al_eq(tag, sym("imm-sym")):
        return cons(sym("s"), str(nth(1, op)))
    elif al_eq(tag, sym("var")):
        return cv.get(nth(1, op))
    else:
        return None

# 2^k for 0 <= k < 62.
def xa_air_sroa_pow2(k: int, acc: int):
    if (k <= 0):
        return acc
    else:
        return xa_air_sroa_pow2(al_wrap((k - 1)), al_wrap((acc * 2)))

# Folds an `l.shr` / `l.and` of a non-negative known i64 by a small immediate, or nil.
def xa_air_sroa_fold_i64(op, args, ci):
    a = xa_air_sroa_ci_of(nth(0, args), ci)
    k = xa_air_sroa_imm_int(nth(1, args))
    if ((a is None) or (k is None) or (a < 0) or (k < 0)):
        return None
    elif (al_equal(op, "l.shr") and (k < 62)):
        return al_wrap((a // xa_air_sroa_pow2(k, 1)))
    elif al_equal(op, "l.and"):
        return (a & k)
    else:
        return None

# Folds an integer comparison of two non-negative known i64 operands to 'true / 'false, or nil.
def xa_air_sroa_fold_cmp(op, args, ci):
    a = xa_air_sroa_ci_of(nth(0, args), ci)
    b = xa_air_sroa_ci_of(nth(1, args), ci)
    if ((a is None) or (b is None) or (a < 0) or (b < 0)):
        return None
    else:
        r = (al_bool(al_num_eq(a, b)) if al_equal(op, "l.eq") else (al_bool((not al_num_eq(a, b))) if al_equal(op, "l.ne") else (al_bool((a >= b)) if (al_equal(op, "l.uge") or al_equal(op, "l.ge")) else (al_bool((a > b)) if (al_equal(op, "l.ugt") or al_equal(op, "l.gt")) else (al_bool((a <= b)) if (al_equal(op, "l.ule") or al_equal(op, "l.le")) else (al_bool((a < b)) if (al_equal(op, "l.ult") or al_equal(op, "l.lt")) else sym("none")))))))
        if al_eq(r, sym("none")):
            return None
        elif al_truthy(r):
            return sym("true")
        else:
            return sym("false")

# Folds a fixnum comparison or identity test of two known val constants to 'true / 'false, or nil.
def xa_air_sroa_fold_vcmp(op, args, cv):
    a = xa_air_sroa_cv_of(nth(0, args), cv)
    b = xa_air_sroa_cv_of(nth(1, args), cv)
    if ((a is None) or (b is None)):
        return None
    elif al_equal(op, "h.eq"):
        if (al_eq(head(a), head(b)) and al_equal(tail(a), tail(b))):
            return sym("true")
        else:
            return sym("false")
    elif (not (al_eq(head(a), sym("i")) and al_eq(head(b), sym("i")))):
        return None
    elif al_equal(op, "h.fx.eq"):
        if al_num_eq(tail(a), tail(b)):
            return sym("true")
        else:
            return sym("false")
    elif al_equal(op, "h.fx.lt"):
        if (tail(a) < tail(b)):
            return sym("true")
        else:
            return sym("false")
    elif al_equal(op, "h.fx.le"):
        if (tail(a) <= tail(b)):
            return sym("true")
        else:
            return sym("false")
    elif al_equal(op, "h.fx.gt"):
        if (tail(a) > tail(b)):
            return sym("true")
        else:
            return sym("false")
    elif al_equal(op, "h.fx.ge"):
        if (tail(a) >= tail(b)):
            return sym("true")
        else:
            return sym("false")
    else:
        return None

# Field operand a read of root `r` yields, or nil: `l.load` (type `ty`, tagged offset), `h.car` / `h.cdr`, or
# `h.vec.ref` with a known non-negative index. A header read is resolved separately.
def xa_air_sroa_field_op(r, op, args, ci, cv):
    if al_equal(op, "l.load"):
        ty = xa_air_sroa_imm_type(nth(0, args))
        off = xa_air_sroa_imm_int(nth(2, args))
        s = (
            None
            if ((ty is None) or (off is None) or (not al_num_eq(xa_list_len(args), 3)))
            else xa_air_sroa_r_slots(r).get(off)
        )
        if (pairp(s) and al_equal(head(s), ty)):
            return tail(s)
        else:
            return None
    elif (al_equal(op, "h.car") and al_equal(xa_air_sroa_r_kind(r), "pair")):
        return nth(0, xa_air_sroa_r_elems(r))
    elif (al_equal(op, "h.cdr") and al_equal(xa_air_sroa_r_kind(r), "pair")):
        return nth(1, xa_air_sroa_r_elems(r))
    elif (al_equal(op, "h.vec.ref") and
        al_equal(xa_air_sroa_r_kind(r), "vec") and
        al_num_eq(xa_list_len(args), 2)):
        kc = xa_air_sroa_cv_of(nth(1, args), cv)
        k = (tail(kc) if (pairp(kc) and al_eq(head(kc), sym("i"))) else None)
        s = (
            None
            if ((k is None) or (k < 0))
            else xa_air_sroa_r_slots(r).get(al_wrap((11 + al_wrap((k * 8)))))
        )
        if (pairp(s) and al_equal(head(s), "val")):
            return tail(s)
        else:
            return None
    else:
        return None

# True when an `l.load` of root `r` reads its header word.
def xa_air_sroa_hdr_load_p(r, args):
    return (
        al_bool((not (xa_air_sroa_r_hdr(r) is None))) and
        (
            al_bool(al_num_eq(xa_list_len(args), 3)) and
            (
                al_equal(xa_air_sroa_imm_type(nth(0, args)), "i64") and
                al_equal(xa_air_sroa_imm_int(nth(2, args)), al_wrap((0 - xa_air_sroa_r_tag(r))))
            )
        )
    )

# Vector length of an active vector root, from its length slot, or nil.
def xa_air_sroa_vec_len(r):
    s = xa_air_sroa_r_slots(r).get(3)
    if (al_equal(xa_air_sroa_r_kind(r), "vec") and pairp(s) and al_equal(head(s), "i64")):
        return xa_air_sroa_imm_int(tail(s))
    else:
        return None

# Records the constant facts one instruction defines given the active roots: header and field reads, kind tests,
# vector lengths and the comparisons over them. Returns `(ci cv cb)`.
def xa_air_sroa_const_inst(ins, ctx, good, cs):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    d0 = xa_air_sroa_dst1(ins)
    ci = nth(0, cs)
    cv = nth(1, cs)
    cb = nth(2, cs)
    r0 = (xa_air_sroa_op_root(head(args), ctx, good) if pairp(args) else None)
    r1 = (xa_air_sroa_op_root(nth(1, args), ctx, good) if (pairp(args) and pairp(tail(args))) else None)
    if ((d0 is None) or (d0 in ci) or (d0 in cv) or (d0 in cb)):
        return cs
    elif al_equal(op, "h.const"):
        c = xa_air_sroa_cv_of(head(args), cv)
        if (c is None):
            return cs
        else:
            return [ci, map_put(cv, d0, c), cb]
    elif ((not (r1 is None)) and al_equal(op, "l.load") and al_truthy(xa_air_sroa_hdr_load_p(r1, args))):
        return [map_put(ci, d0, xa_air_sroa_r_hdr(r1)), cv, cb]
    elif ((not (r1 is None)) and al_equal(op, "l.load")):
        f = xa_air_sroa_field_op(r1, op, args, ci, cv)
        ty = xa_air_sroa_imm_type(nth(0, args))
        if (f is None):
            return cs
        elif al_equal(ty, "i64"):
            k = xa_air_sroa_ci_of(f, ci)
            if (k is None):
                return cs
            else:
                return [map_put(ci, d0, k), cv, cb]
        elif al_equal(ty, "val"):
            c = xa_air_sroa_cv_of(f, cv)
            if (c is None):
                return cs
            else:
                return [ci, map_put(cv, d0, c), cb]
        else:
            return cs
    elif ((not (r1 is None)) and
        al_equal(op, "h.is") and
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind"))):
        k = xa_air_sroa_kind_test(r1, str(nth(1, head(args))))
        if (k is None):
            return cs
        else:
            return [ci, cv, map_put(cb, d0, (sym("true") if al_eq(k, sym("yes")) else sym("false")))]
    elif ((not (r0 is None)) and al_equal(op, "h.null?")):
        return [ci, cv, map_put(cb, d0, sym("false"))]
    elif ((not (r0 is None)) and al_equal(op, "h.vec.len")):
        n = xa_air_sroa_vec_len(r0)
        if (n is None):
            return cs
        else:
            return [ci, map_put(cv, d0, cons(sym("i"), n)), cb]
    elif ((not (r0 is None)) and
        (al_equal(op, "h.car") or al_equal(op, "h.cdr") or al_equal(op, "h.vec.ref"))):
        f = xa_air_sroa_field_op(r0, op, args, ci, cv)
        c = (None if (f is None) else xa_air_sroa_cv_of(f, cv))
        if (c is None):
            return cs
        else:
            return [ci, map_put(cv, d0, c), cb]
    elif (al_equal(op, "l.shr") or al_equal(op, "l.and")):
        k = xa_air_sroa_fold_i64(op, args, ci)
        if (k is None):
            return cs
        else:
            return [map_put(ci, d0, k), cv, cb]
    elif ((al_len(op) > 2) and al_equal(al_sub(op, 0, 2), "l.") and al_num_eq(xa_list_len(args), 2)):
        t1 = xa_air_sroa_fold_cmp(op, args, ci)
        if (t1 is None):
            return cs
        else:
            return [ci, cv, map_put(cb, d0, t1)]
    elif ((al_len(op) > 2) and al_equal(al_sub(op, 0, 2), "h.") and al_num_eq(xa_list_len(args), 2)):
        t1 = xa_air_sroa_fold_vcmp(op, args, cv)
        if (t1 is None):
            return cs
        else:
            return [ci, cv, map_put(cb, d0, t1)]
    else:
        return cs

# Constant sweep over one block's instructions.
def xa_air_sroa_const_insts(insts, i, n, ctx, good, cs):
    if (i >= n):
        return cs
    else:
        return xa_air_sroa_const_insts(insts, al_wrap((i + 1)), n, ctx, good, xa_air_sroa_const_inst(al_vec_ref(insts, i), ctx, good, cs))

# Constant sweeps over all blocks, repeated (bounded by `fuel`) until no new fact appears. Returns `(ci cv cb)`.
def xa_air_sroa_consts(blocks, b, nb, ctx, good, cs, fuel: int, n0: int):
    if (b >= nb):
        n1 = al_wrap((al_len(nth(0, cs)) + al_wrap((al_len(nth(1, cs)) + al_len(nth(2, cs))))))
        if ((fuel > 0) and (not al_num_eq(n1, n0))):
            return xa_air_sroa_consts(blocks, 0, nb, ctx, good, cs, al_wrap((fuel - 1)), n1)
        else:
            return cs
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_sroa_consts(blocks, al_wrap((b + 1)), nb, ctx, good, xa_air_sroa_const_insts(insts, 0, al_len(insts), ctx, good, cs), fuel, n0)

# Successor block names of one block under the decided branches of `cb` (instruction-level targets included).
def xa_air_sroa_succ_names(blk, cb):
    term = xa_air_opt_cfold_term(xa_air_blk_term(blk), cb)
    insts = xa_air_blk_insts(blk)
    return xa_air_sroa_inst_succs(insts, 0, al_len(insts), xa_air_sroa_edge_names(xa_air_term_args(term), None))

# Appends the instruction-level block-reference targets of `insts` to `acc`.
def xa_air_sroa_inst_succs(insts, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_sroa_inst_succs(insts, al_wrap((i + 1)), n, xa_air_sroa_edge_names(xa_air_inst_args(al_vec_ref(insts, i)), acc))

# Prepends the block-reference target names of `ops` to `acc`.
def xa_air_sroa_edge_names(ops, acc):
    if (ops is None):
        return acc
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("blk-ref")):
            return xa_air_sroa_edge_names(tail(ops), cons(nth(1, op), acc))
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_sroa_edge_names(cons(nth(2, op), tail(ops)), acc)
        else:
            return xa_air_sroa_edge_names(tail(ops), acc)

# Worklist reachability from the entry block over decided edges. Returns the set of reachable block names.
def xa_air_sroa_reach(work, blocks, blkidx, cb, seen):
    if (work is None):
        return seen
    else:
        nm = head(work)
        if (nm in seen):
            return xa_air_sroa_reach(tail(work), blocks, blkidx, cb, seen)
        else:
            bi = blkidx.get(nm)
            if (bi is None):
                return xa_air_sroa_reach(tail(work), blocks, blkidx, cb, seen)
            else:
                return xa_air_sroa_reach(xa_append_fast(xa_air_sroa_succ_names(al_vec_ref(blocks, bi), cb), tail(work)), blocks, blkidx, cb, map_put(seen, nm, True))

# Positions of the operands of `args` that alias an active root, as a list of `(pos . root-name)`. An alias nested in
# a `blk-ref` or `sw-arm` operand (an `h.case` target argument) gets position -1, which no use action accepts.
def xa_air_sroa_alias_args(args, j, ctx, good, acc):
    if (args is None):
        return acc
    else:
        op = head(args)
        tag = (head(op) if pairp(op) else None)
        nm = xa_air_sroa_vname(op)
        rn = (None if (nm is None) else (nth(1, ctx)).get(nm))
        return xa_air_sroa_alias_args(tail(args), al_wrap((j + 1)), ctx, good, (xa_air_sroa_alias_nested([op], ctx, good, acc) if (al_eq(tag, sym("blk-ref")) or al_eq(tag, sym("sw-arm"))) else (cons(cons(j, rn), acc) if ((not (rn is None)) and (rn in good)) else acc)))

# Worklist walk of nested `blk-ref` / `sw-arm` operands: every active alias found is recorded at position -1.
def xa_air_sroa_alias_nested(ops, ctx, good, acc):
    if (ops is None):
        return acc
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        nm = xa_air_sroa_vname(op)
        rn = (None if (nm is None) else (nth(1, ctx)).get(nm))
        if al_eq(tag, sym("blk-ref")):
            return xa_air_sroa_alias_nested(xa_append_fast(nth(2, op), tail(ops)), ctx, good, acc)
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_sroa_alias_nested(cons(nth(2, op), tail(ops)), ctx, good, acc)
        elif ((not (rn is None)) and (rn in good)):
            return xa_air_sroa_alias_nested(tail(ops), ctx, good, cons(cons(-1, rn), acc))
        else:
            return xa_air_sroa_alias_nested(tail(ops), ctx, good, acc)

# Marks every root of a `(pos . root)` list bad.
def xa_air_sroa_mark_bad(hits, bad):
    if (hits is None):
        return bad
    else:
        return xa_air_sroa_mark_bad(tail(hits), map_put(bad, tail(head(hits)), True))

# Rewrite action for one use of root `r` at operand `pos` of instruction `ins`, or nil when the use escapes:
# 'del (a decided forwarding check whose result `alias` maps to the same root `rn`), `(rep inst)` or
# `(val dst type operand)` for a field read.
def xa_air_sroa_use_action(r, rn, pos, ins, cs, alias):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    src = xa_air_inst_src(ins)
    ci = nth(0, cs)
    cv = nth(1, cs)
    if (pos < 0):
        return None
    elif (not (pairp(dsts) and (tail(dsts) is None))):
        return None
    elif ((al_equal(op, "h.refine") or al_equal(op, "h.check")) and
        (not al_equal(alias.get(xa_air_v_dst_name(head(dsts))), rn))):
        return None
    elif (al_equal(op, "h.refine") and
        al_num_eq(pos, 0) and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-fact"))):
        if al_eq(xa_air_sroa_fact_test(r, nth(1, nth(1, args))), sym("yes")):
            return sym("del")
        else:
            return None
    elif (al_equal(op, "h.check") and
        al_num_eq(pos, 1) and
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind"))):
        if al_eq(xa_air_sroa_kind_test(r, str(nth(1, head(args)))), sym("yes")):
            return sym("del")
        else:
            return None
    elif (al_equal(op, "h.is") and
        al_num_eq(pos, 1) and
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind"))):
        k = xa_air_sroa_kind_test(r, str(nth(1, head(args))))
        if (k is None):
            return None
        else:
            return [sym("rep"), xa_air_opt_h_b1_fold_inst(dsts, src, None, al_eq(k, sym("yes")))]
    elif (al_equal(op, "h.null?") and al_num_eq(pos, 0)):
        return [sym("rep"), xa_air_opt_h_b1_fold_inst(dsts, src, None, None)]
    elif (al_equal(op, "l.load") and al_num_eq(pos, 1) and al_truthy(xa_air_sroa_hdr_load_p(r, args))):
        return [
            sym("rep"),
            xa_air_mk_inst(
                dsts,
                "l.add",
                [[sym("imm-i"), xa_air_sroa_r_hdr(r)], [sym("imm-i"), 0]],
                None,
                src,
                None
            )
        ]
    elif (al_equal(op, "h.vec.len") and al_num_eq(pos, 0) and (not (xa_air_sroa_vec_len(r) is None))):
        c = [sym("imm-i"), xa_air_sroa_vec_len(r)]
        return [sym("rep"), xa_air_mk_inst(dsts, "h.const", [c], ["fix"], src, None)]
    elif ((al_equal(op, "l.load") and al_num_eq(pos, 1)) or
        (al_num_eq(pos, 0) and
            (al_equal(op, "h.car") or al_equal(op, "h.cdr") or al_equal(op, "h.vec.ref")))):
        f = xa_air_sroa_field_op(r, op, args, ci, cv)
        ty = (xa_air_sroa_imm_type(nth(0, args)) if al_equal(op, "l.load") else "val")
        if (f is None):
            return None
        else:
            return [sym("val"), xa_air_v_dst_name(head(dsts)), ty, f]
    else:
        return None

# Classifies the instructions of one reachable block. Returns `(bad acts)`, `acts` mapping a root name to its list of
# `(key . action)`.
def xa_air_sroa_classify_insts(insts, i, n, b, ctx, good, cs, bad, acts):
    if (i >= n):
        return [bad, acts]
    else:
        ins = al_vec_ref(insts, i)
        hits = xa_air_sroa_alias_args(xa_air_inst_args(ins), 0, ctx, good, None)
        if (hits is None):
            return xa_air_sroa_classify_insts(insts, al_wrap((i + 1)), n, b, ctx, good, cs, bad, acts)
        elif pairp(tail(hits)):
            return xa_air_sroa_classify_insts(insts, al_wrap((i + 1)), n, b, ctx, good, cs, xa_air_sroa_mark_bad(hits, bad), acts)
        else:
            rn = tail(head(hits))
            a = xa_air_sroa_use_action((nth(0, ctx)).get(rn), rn, head(head(hits)), ins, cs, nth(1, ctx))
            if (a is None):
                return xa_air_sroa_classify_insts(insts, al_wrap((i + 1)), n, b, ctx, good, cs, map_put(bad, rn, True), acts)
            else:
                return xa_air_sroa_classify_insts(insts, al_wrap((i + 1)), n, b, ctx, good, cs, bad, map_put(acts, rn, cons(cons(xa_air_sroa_key(b, i), a), acts.get(rn))))

# Checks the block-reference arguments of a reachable terminator: an active alias may only flow into a parameter that
# aliases the same root. Returns the updated bad set.
def xa_air_sroa_classify_edge(bname, args, j, ctx, good, bad):
    if (args is None):
        return bad
    else:
        nm = xa_air_sroa_vname(head(args))
        rn = (None if (nm is None) else (nth(1, ctx)).get(nm))
        pn = xa_air_sroa_param_name_at(ctx, bname, j)
        ok = (
            al_bool((rn is None)) or
            (
                al_bool((not (rn in good))) or
                (
                    al_bool((not (pn is None))) and
                    (al_bool((pn in nth(4, ctx))) and al_equal((nth(1, ctx)).get(pn), rn))
                )
            )
        )
        return xa_air_sroa_classify_edge(bname, tail(args), al_wrap((j + 1)), ctx, good, (bad if al_truthy(ok) else map_put(bad, rn, True)))

# Name of parameter `j` of block `bname`, or nil.
def xa_air_sroa_param_name_at(ctx, bname, j):
    bi = (nth(3, ctx)).get(bname)
    if (bi is None):
        return None
    else:
        p = nth(j, xa_air_blk_params(al_vec_ref(nth(2, ctx), bi)))
        if (p is None):
            return None
        else:
            return xa_air_v_param_name(p)

# Checks all operands of a reachable terminator (decided branches folded first): a direct alias operand escapes.
def xa_air_sroa_classify_term(ops, ctx, good, bad):
    if (ops is None):
        return bad
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("blk-ref")):
            return xa_air_sroa_classify_term(tail(ops), ctx, good, xa_air_sroa_classify_edge(nth(1, op), nth(2, op), 0, ctx, good, bad))
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_sroa_classify_term(cons(nth(2, op), tail(ops)), ctx, good, bad)
        else:
            return xa_air_sroa_classify_term(tail(ops), ctx, good, xa_air_sroa_mark_bad(xa_air_sroa_alias_args([op], 0, ctx, good, None), bad))

# Classifies every reachable block. Returns `(bad acts)`.
def xa_air_sroa_classify(blocks, b, nb, ctx, good, cs, reach, bad, acts):
    if (b >= nb):
        return [bad, acts]
    else:
        blk = al_vec_ref(blocks, b)
        if (not (xa_air_blk_name(blk) in reach)):
            return xa_air_sroa_classify(blocks, al_wrap((b + 1)), nb, ctx, good, cs, reach, bad, acts)
        else:
            insts = xa_air_blk_insts(blk)
            r = xa_air_sroa_classify_insts(insts, 0, al_len(insts), b, ctx, good, cs, bad, acts)
            term = xa_air_opt_cfold_term(xa_air_blk_term(blk), nth(2, cs))
            bad2 = xa_air_sroa_classify_term(xa_air_term_args(term), ctx, good, nth(0, r))
            return xa_air_sroa_classify(blocks, al_wrap((b + 1)), nb, ctx, good, cs, reach, bad2, nth(1, r))

# Removes the roots of `names` that `bad` holds from the active set. Returns `(good . removed-any)`.
def xa_air_sroa_drop_bad(names, bad, good, chg):
    if (names is None):
        return cons(good, chg)
    elif ((head(names) in bad) and (head(names) in good)):
        return xa_air_sroa_drop_bad(tail(names), bad, map_del(good, head(names)), True)
    else:
        return xa_air_sroa_drop_bad(tail(names), bad, good, chg)

# Shrinks the active root set to a fixed point: constant facts and reachability come from the active roots only, and a
# root with an escaping use in a reachable block leaves the set. Returns `(good cs reach acts)`.
def xa_air_sroa_solve(ctx, good, fuel: int):
    blocks = nth(2, ctx)
    nb = al_len(blocks)
    cs = xa_air_sroa_consts(blocks, 0, nb, ctx, good, [{}, {}, {}], 6, 0)
    reach = xa_air_sroa_reach([xa_air_blk_name(blocks[0])], blocks, nth(3, ctx), nth(2, cs), {})
    cr = xa_air_sroa_classify(blocks, 0, nb, ctx, good, cs, reach, {}, {})
    dr = xa_air_sroa_drop_bad(nth(5, ctx), nth(0, cr), good, None)
    if (al_truthy(tail(dr)) and (fuel > 0) and (al_len(head(dr)) > 0)):
        return xa_air_sroa_solve(ctx, head(dr), al_wrap((fuel - 1)))
    else:
        return [({} if al_truthy(tail(dr)) else good), cs, reach, nth(1, cr)]

# Builds the rewrite tables of the surviving roots: `(act subst dead drop)` with `act` (key -> action), `subst`
# (field read dst -> variable), `dead` (alias names) and `drop` (block name -> dropped parameter indices).
def xa_air_sroa_plan(names, ctx, good, acts, tbl):
    if (names is None):
        return tbl
    else:
        rn = head(names)
        if (not (rn in good)):
            return xa_air_sroa_plan(tail(names), ctx, good, acts, tbl)
        else:
            r = (nth(0, ctx)).get(rn)
            act0 = xa_air_sroa_plan_dels(cons(nth(6, r), nth(7, r)), nth(0, tbl))
            st = xa_air_sroa_plan_acts(acts.get(rn), act0, nth(1, tbl))
            return xa_air_sroa_plan(tail(names), ctx, good, acts, [head(st), tail(st), nth(2, tbl), nth(3, tbl)])

# Marks the defining, allocation and store instruction keys of a surviving root for deletion.
def xa_air_sroa_plan_dels(keys, act):
    if (keys is None):
        return act
    else:
        return xa_air_sroa_plan_dels(tail(keys), map_put(act, head(keys), sym("del")))

# Adds one root's use actions to `act`, routing variable field reads into `subst`. Returns `(act . subst)`.
def xa_air_sroa_plan_acts(as_, act, subst):
    if (as_ is None):
        return cons(act, subst)
    else:
        k = head(head(as_))
        a = tail(head(as_))
        if (pairp(a) and al_eq(head(a), sym("val")) and al_eq(xa_air_v_op_tag(nth(3, a)), sym("var"))):
            return xa_air_sroa_plan_acts(tail(as_), map_put(act, k, sym("del")), map_put(subst, nth(1, a), nth(3, a)))
        else:
            return xa_air_sroa_plan_acts(tail(as_), map_put(act, k, a), subst)

# Collects the dead alias names and dropped block parameters of the surviving roots by walking the alias names.
def xa_air_sroa_plan_aliases(anames, ctx, good, dead, drop):
    if (anames is None):
        return cons(dead, drop)
    else:
        nm = head(anames)
        rn = (nth(1, ctx)).get(nm)
        pp = (nth(4, ctx)).get(nm)
        if (not (rn in good)):
            return xa_air_sroa_plan_aliases(tail(anames), ctx, good, dead, drop)
        else:
            return xa_air_sroa_plan_aliases(tail(anames), ctx, good, map_put(dead, nm, True), (drop if (pp is None) else map_put(drop, head(pp), cons(tail(pp), drop.get(head(pp))))))

# Resolves an operand through the substitution map (bounded chain walk).
def xa_air_sroa_resolve(op, subst, fuel: int):
    nm = xa_air_sroa_vname(op)
    rep = (None if (nm is None) else subst.get(nm))
    if ((rep is None) or (fuel <= 0)):
        return op
    else:
        return xa_air_sroa_resolve(rep, subst, al_wrap((fuel - 1)))

# True when integer `j` occurs in list `xs`.
def xa_air_sroa_int_in_p(j, xs):
    if (xs is None):
        return None
    elif al_num_eq(head(xs), j):
        return True
    else:
        return xa_air_sroa_int_in_p(j, tail(xs))

# Substitutes operands, dropping the arguments of removed parameters inside block references.
def xa_air_sroa_subst_ops(ops, subst, drop, acc):
    if (ops is None):
        return reverse(acc)
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        return xa_air_sroa_subst_ops(tail(ops), subst, drop, cons(
            (xa_air_sroa_resolve(op, subst, 64) if al_eq(tag, sym("var")) else (xa_air_sroa_subst_blk_ref(op, subst, drop) if al_eq(tag, sym("blk-ref")) else ([sym("sw-arm"), nth(1, op), xa_air_sroa_subst_blk_ref(nth(2, op), subst, drop)] if (al_eq(tag, sym("sw-arm")) and al_eq(xa_air_v_op_tag(nth(2, op)), sym("blk-ref"))) else op))),
            acc
        ))

# Block reference with the arguments of its target's removed parameters dropped and the rest substituted.
def xa_air_sroa_subst_blk_ref(op, subst, drop):
    return [
        sym("blk-ref"),
        nth(1, op),
        xa_air_sroa_drop_args(nth(2, op), 0, drop.get(nth(1, op)), subst, None)
    ]

# Block-reference argument list without the dropped indices, the rest substituted.
def xa_air_sroa_drop_args(args, j, dj, subst, acc):
    if (args is None):
        return reverse(acc)
    elif al_truthy(xa_air_sroa_int_in_p(j, dj)):
        return xa_air_sroa_drop_args(tail(args), al_wrap((j + 1)), dj, subst, acc)
    else:
        return xa_air_sroa_drop_args(tail(args), al_wrap((j + 1)), dj, subst, cons(xa_air_sroa_resolve(head(args), subst, 64), acc))

# Facts with `len-of` references renamed through `subst` and dropped when they name a dead alias or a non-variable.
def xa_air_sroa_facts(facts, subst, dead, acc):
    if (facts is None):
        return reverse(acc)
    else:
        f = head(facts)
        if (pairp(f) and al_equal(head(f), "len-of") and pairp(tail(f))):
            rep = xa_air_sroa_resolve([sym("var"), nth(1, f)], subst, 64)
            return xa_air_sroa_facts(tail(facts), subst, dead, (
                acc
                if ((not al_eq(head(rep), sym("var"))) or (nth(1, rep) in dead))
                else cons(["len-of", nth(1, rep)], acc)
            ))
        else:
            return xa_air_sroa_facts(tail(facts), subst, dead, cons(f, acc))

# Materializes a non-variable field operand read into `dst` of type `ty` (`h.const` or `l.add k 0`).
def xa_air_sroa_remat(dst, ty, op, src):
    if al_equal(ty, "i64"):
        return xa_air_mk_inst([[dst, "i64"]], "l.add", [op, [sym("imm-i"), 0]], None, src, None)
    else:
        return xa_air_mk_inst([[dst, "val"]], "h.const", [op], None, src, None)

# Rewrites one block's instructions under the plan. Returns the new instruction list (reversed in `acc`).
def xa_air_sroa_rw_insts(insts, i, n, b, tbl, acc):
    if (i >= n):
        return reverse(acc)
    else:
        ins = al_vec_ref(insts, i)
        a = (nth(0, tbl)).get(xa_air_sroa_key(b, i))
        subst = nth(1, tbl)
        if al_eq(a, sym("del")):
            return xa_air_sroa_rw_insts(insts, al_wrap((i + 1)), n, b, tbl, acc)
        elif (pairp(a) and al_eq(head(a), sym("rep"))):
            return xa_air_sroa_rw_insts(insts, al_wrap((i + 1)), n, b, tbl, cons(nth(1, a), acc))
        elif (pairp(a) and al_eq(head(a), sym("val"))):
            return xa_air_sroa_rw_insts(insts, al_wrap((i + 1)), n, b, tbl, cons(
                xa_air_sroa_remat(nth(1, a), nth(2, a), xa_air_sroa_resolve(nth(3, a), subst, 64), xa_air_inst_src(ins)),
                acc
            ))
        else:
            return xa_air_sroa_rw_insts(insts, al_wrap((i + 1)), n, b, tbl, cons(
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    xa_air_inst_op(ins),
                    xa_air_sroa_subst_ops(xa_air_inst_args(ins), subst, nth(3, tbl), None),
                    xa_air_sroa_facts(xa_air_inst_facts(ins), subst, nth(2, tbl), None),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                ),
                acc
            ))

# Block parameters without the dropped indices, the `len-of` facts of the rest renamed like instruction facts.
def xa_air_sroa_rw_params(ps, j, dj, tbl, acc):
    if (ps is None):
        return reverse(acc)
    elif al_truthy(xa_air_sroa_int_in_p(j, dj)):
        return xa_air_sroa_rw_params(tail(ps), al_wrap((j + 1)), dj, tbl, acc)
    else:
        p = head(ps)
        return xa_air_sroa_rw_params(tail(ps), al_wrap((j + 1)), dj, tbl, cons(
            (
                [nth(0, p), nth(1, p), xa_air_sroa_facts(nth(2, p), nth(1, tbl), nth(2, tbl), None)]
                if (pairp(tail(p)) and pairp(tail(tail(p))))
                else p
            ),
            acc
        ))

# Rewrites every reachable block (decided branches become jumps) and drops the unreachable ones.
def xa_air_sroa_rw_blocks(blocks, b, nb, reach, cb, tbl, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk)
        if (not (bname in reach)):
            return xa_air_sroa_rw_blocks(blocks, al_wrap((b + 1)), nb, reach, cb, tbl, acc)
        else:
            insts = xa_air_blk_insts(blk)
            term = xa_air_opt_cfold_term(xa_air_blk_term(blk), cb)
            nterm = xa_air_mk_term(
                xa_air_term_op(term),
                xa_air_sroa_subst_ops(xa_air_term_args(term), nth(1, tbl), nth(3, tbl), None),
                xa_air_term_src(term),
                xa_air_term_attrs(term)
            )
            nblk = xa_air_mk_blk(
                xa_air_blk_id(blk),
                bname,
                xa_air_sroa_rw_params(xa_air_blk_params(blk), 0, (nth(3, tbl)).get(bname), tbl, None),
                xa_air_list_to_vec(xa_air_sroa_rw_insts(insts, 0, al_len(insts), b, tbl, None)),
                nterm,
                xa_air_blk_attrs(blk)
            )
            return xa_air_sroa_rw_blocks(blocks, al_wrap((b + 1)), nb, reach, cb, tbl, cons(nblk, acc))

# Block-name index of a block vector, rebuilt here because an inliner may leave the function's own index stale.
def xa_air_sroa_blkidx(blocks, b, nb, idx):
    if (b >= nb):
        return idx
    else:
        return xa_air_sroa_blkidx(blocks, al_wrap((b + 1)), nb, map_put(idx, xa_air_blk_name(al_vec_ref(blocks, b)), b))

# Initial active set: every discovered root.
def xa_air_sroa_all_good(names, good):
    if (names is None):
        return good
    else:
        return xa_air_sroa_all_good(tail(names), map_put(good, head(names), True))

# One SROA round over a function: discovery, aliasing, the escape fixed point and the rewrite. Returns `fn` itself when
# no root survives.
def xa_air_sroa_round(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    disc = xa_air_sroa_discover(blocks, nb)
    names = nth(1, disc)
    if (names is None):
        return fn
    else:
        cfg = xa_air_sroa_cfg_loop(blocks, 0, nb, {}, {})
        af = xa_air_sroa_alias_fix(blocks, head(cfg), tail(cfg), nth(2, disc), xa_air_sroa_seed_alias(names, {}), {}, 8)
        blkidx = xa_air_sroa_blkidx(blocks, 0, nb, {})
        ctx = [nth(0, disc), head(af), blocks, blkidx, tail(af), names]
        sv = xa_air_sroa_solve(ctx, xa_air_sroa_all_good(names, {}), al_wrap((xa_list_len(names) + 1)))
        good = nth(0, sv)
        if al_num_eq(al_len(good), 0):
            return fn
        else:
            t0 = xa_air_sroa_plan(names, ctx, good, nth(3, sv), [{}, {}, {}, {}])
            dd = xa_air_sroa_plan_aliases(map_keys(head(af)), ctx, good, {}, {})
            tbl = [nth(0, t0), nth(1, t0), head(dd), tail(dd)]
            return xa_air_opt_rebuild_fn(
                fn,
                xa_air_sroa_rw_blocks(blocks, 0, nb, nth(2, sv), nth(2, nth(1, sv)), tbl, None)
            )

# Repeats SROA rounds (bounded by `fuel`) so a record that only escaped into another record's fields (`Point` inside
# `Rect`) is replaced once its container is gone.
def xa_air_sroa_fn_loop(fn, fuel: int):
    if (fuel <= 0):
        return fn
    else:
        r = xa_air_sroa_round(fn)
        if al_eq(r, fn):
            return fn
        else:
            return xa_air_sroa_fn_loop(r, al_wrap((fuel - 1)))

# Public per-function entry: scalar-replaces non-escaping fresh records of `-O2` (`loop-opt`) functions, returning
# other functions (the runtime, `-O1` code) unchanged.
def xa_air_opt_sroa_fn(fn):
    if al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "loop-opt")):
        return xa_air_sroa_fn_loop(fn, 4)
    else:
        return fn

# Data-kind table for a multi-block inline candidate. An `-O2` (`loop-opt`) user callee is marked `rt-ok`, admitting
# the boxing and checked-read slow paths of its inlined struct reads (`xa-air-opt-sroa-inl-rt-p`). It is also marked
# `trap-ok`, so the AIR-H inliner clones its `trap` exits as the x86-64 M4b inliner does, when those exits are all
# `cold` (typed-parameter unboxing), the callee returns a record it allocates (a constructor or wrapper whose record
# SROA can then replace in the caller), or it is tiny (at most 40 instructions: a guarded struct consumer such as a
# point sum). Larger callees with error exits stay out of line, so hot callers keep their inline budget. Generated
# struct accessors and updaters (`__xa_sv` first parameter) keep their out-of-line cold error path, and runtime
# routines (no `loop-opt`) keep the stricter rule.
def xa_air_opt_sroa_inl_kinds(fn, data_kinds):
    p0 = head(xa_air_fn_params(fn))
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    if ((not al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "loop-opt"))) or
        (pairp(p0) and al_equal(str(xa_air_v_param_name(p0)), "__xa_sv"))):
        return data_kinds
    elif (al_truthy(xa_air_sroa_traps_cold_p(blocks, 0, nb)) or
        al_truthy(xa_air_sroa_returns_fresh_p(blocks, 0, nb)) or
        (xa_air_sroa_n_insts(blocks, 0, nb, 0) <= 40)):
        return map_put(map_put(data_kinds, sym("rt-ok"), True), sym("trap-ok"), True)
    else:
        return map_put(data_kinds, sym("rt-ok"), True)

# Total instruction count of a block vector.
def xa_air_sroa_n_insts(blocks, b, nb, acc):
    if (b >= nb):
        return acc
    else:
        return xa_air_sroa_n_insts(blocks, al_wrap((b + 1)), nb, al_wrap((acc + al_len(xa_air_blk_insts(al_vec_ref(blocks, b))))))

# True when every block ending in `trap` is marked `cold`.
def xa_air_sroa_traps_cold_p(blocks, b, nb):
    if (b >= nb):
        return True
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        if ((not (term is None)) and
            al_equal(str(xa_air_term_op(term)), "trap") and
            (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold")))):
            return None
        else:
            return xa_air_sroa_traps_cold_p(blocks, al_wrap((b + 1)), nb)

# True when some block returns a record it allocates itself (`l.tag`, `h.vec.new` or `h.cons` result).
def xa_air_sroa_returns_fresh_p(blocks, b, nb):
    if (b >= nb):
        return None
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        v = (
            xa_air_sroa_vname(head(xa_air_term_args(term)))
            if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "ret"))
            else None
        )
        insts = xa_air_blk_insts(blk)
        if ((not (v is None)) and al_truthy(xa_air_sroa_defined_fresh_p(insts, 0, al_len(insts), v))):
            return True
        else:
            return xa_air_sroa_returns_fresh_p(blocks, al_wrap((b + 1)), nb)

# True when `insts` define `v` by a fresh-record instruction.
def xa_air_sroa_defined_fresh_p(insts, i, n, v):
    if (i >= n):
        return None
    elif al_equal(xa_air_sroa_dst1(al_vec_ref(insts, i)), v):
        op = str(xa_air_inst_op(al_vec_ref(insts, i)))
        return (al_equal(op, "l.tag") or (al_equal(op, "h.vec.new") or al_equal(op, "h.cons")))
    else:
        return xa_air_sroa_defined_fresh_p(insts, al_wrap((i + 1)), n, v)

# Runtime routines an AIR-H inline candidate may call: the leaf FFI whitelist, plus, for an `-O2` callee (`rt-ok`),
# the scalar boxing/unboxing and checked-read slow paths of typed struct constructors and accessors.
def xa_air_opt_sroa_inl_rt_p(rt_name, data_kinds):
    return al_or(
        xa_air_opt_h_inline_leaf_rt_p(rt_name),
        lambda: (
            al_bool((not (data_kinds.get(sym("rt-ok")) is None))) and
            (
                al_equal(rt_name, "rt_val_to_raw_i64") or
                (al_equal(rt_name, "rt_i64_to_val") or al_equal(rt_name, "rt_b_vec_ref"))
            )
        )
    )

# Self-test fixture functions, part 1: a raw struct read through a join, its cold slow path and its header check (all
# replaced), the same struct returned (kept), the same struct in a function without `loop-opt` (untouched), and a
# `vec` kind test on a raw struct (true, as H-to-L lowers it).
def xa_air_sroa_st_src_a():
    alloc = ("      (= (s val) (h.const (sym __struct_pt)))\n      (= (p ptr) (l.alloc (i 32) (i 8344)))\n" + "      (l.store (type val) p (i 8) s)\n      (l.store (type i64) p (i 16) a)\n" + "      (l.store (type i64) p (i 24) b)\n      (= (r val) (l.tag p (i 5)))\n")
    reads = ("    (block j ((q val))\n      (= (k b1) (h.is (kind raw-i64-struct) q))\n      (br k ok slow))\n" + "    (block ok ()\n      (= (q2 val) (h.refine q (fact (kind raw-i64-struct))))\n" + "      (= (h i64) (l.load (type i64) q2 (i -5)))\n      (= (sz i64) (l.shr h (i 8)))\n" + "      (= (big b1) (l.uge sz (i 32)))\n      (br big rd slow))\n" + "    (block rd ()\n      (= (x i64) (l.load (type i64) q2 (i 11)))\n" + "      (= (y i64) (l.load (type i64) q2 (i 19)))\n      (= (z i64) (l.add x y))\n" + "      (= (zv val) (l.fix.word z))\n      (ret zv))\n" + "    (block slow ()\n      (= (one val) (h.const (i 1)))\n" + "      (= (e val) (call.rt (sym rt_b_vec_ref) q one))\n      (ret e)))\n")
    return ("  (func sroa_raw ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry ((a i64) (b i64))\n" + alloc + "      (jump j r))\n" + reads + "  (func sroa_noattr ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((a i64) (b i64))\n" + alloc + "      (jump j r))\n" + reads + "  (func sroa_ret ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry ((a i64) (b i64))\n" + alloc + "      (ret r)))\n" + "  (func sroa_vecp ((a i64) (b i64) (y val) (n val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry ((a i64) (b i64) (y val) (n val))\n" + alloc + "      (= (kv b1) (h.is (kind vec) r))\n      (br kv yes no))\n" + "    (block yes ()\n      (ret y))\n    (block no ()\n      (ret n)))\n")

# Self-test fixture functions, part 2: a pair forwarded through a block parameter (replaced), two pairs merged at a join
# (kept), a pair compared by identity (kept), and a tuple read by constant index and length (replaced).
def xa_air_sroa_st_src_b():
    return ("  (func sroa_pair ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" + "    (block entry ((a val) (b val))\n      (= (c val) (h.cons a b))\n      (jump j c))\n" + "    (block j ((d val))\n      (= (x val) (h.cdr d))\n      (ret x)))\n" + "  (func sroa_merge ((a val) (b val) (f b1)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" + "    (block entry ((a val) (b val) (f b1))\n      (br f l r))\n" + "    (block l ()\n      (= (c1 val) (h.cons a b))\n      (jump j c1))\n" + "    (block r ()\n      (= (c2 val) (h.cons b a))\n      (jump j c2))\n" + "    (block j ((d val))\n      (= (x val) (h.car d))\n      (ret x)))\n" + "  (func sroa_eq ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" + "    (block entry ((a val) (b val))\n      (= (c val) (h.cons a b))\n      (= (e b1) (h.eq c c))\n" + "      (br e y n))\n    (block y ()\n      (= (x val) (h.car c))\n      (ret x))\n" + "    (block n ()\n      (ret b)))\n" + "  (func sroa_vec ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" + "    (block entry ((a val) (b val))\n      (= (s val) (h.const (sym __struct_gp)))\n" + "      (= (v val) (h.vec.new s a b))\n      (= (n val) (h.vec.len v))\n      (= (k val) (h.const (i 3)))\n" + "      (= (ok b1) (h.fx.eq n k))\n      (br ok rd bad))\n" + "    (block rd ()\n      (= (i2 val) (h.const (i 2)))\n      (= (x val) (h.vec.ref v i2))\n      (ret x))\n" + "    (block bad ()\n      (ret v)))\n")

# Self-test fixture functions, part 3: a pair passed as an `h.case` target argument (kept: the nested block reference
# is an escape) and a raw struct holding a non-fixnum 64-bit literal compared by `l.eq` (replaced, never folded).
def xa_air_sroa_st_src_c():
    return ("  (func sroa_case ((a val) (b val) (x val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" + "    (block entry ((a val) (b val) (x val))\n      (= (c val) (h.cons a b))\n" + "      (h.case x (((i 1) (t1 c))) (default (t1 c)))\n      (jump (t1 c)))\n" + "    (block t1 ((p val))\n      (= (y val) (h.car p))\n      (ret y)))\n" + "  (func sroa_big ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry ((a i64) (b i64))\n      (= (s val) (h.const (sym __struct_pt)))\n" + "      (= (p ptr) (l.alloc (i 32) (i 8344)))\n      (l.store (type val) p (i 8) s)\n" + "      (l.store (type i64) p (i 16) (i 4611686018427387904))\n      (l.store (type i64) p (i 24) b)\n" + "      (= (r val) (l.tag p (i 5)))\n      (= (x i64) (l.load (type i64) r (i 11)))\n" + "      (= (e b1) (l.eq x (i 4611686018427387904)))\n      (br e y n))\n" + "    (block y ()\n      (= (av val) (l.fix.word a))\n      (ret av))\n" + "    (block n ()\n      (= (bv val) (l.fix.word b))\n      (ret bv))))\n")

# Number of instructions with opcode `op` over all blocks of a function.
def xa_air_sroa_st_count(blocks, b, nb, op, acc):
    if (b >= nb):
        return acc
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_sroa_st_count(blocks, al_wrap((b + 1)), nb, op, xa_air_sroa_st_count_insts(insts, 0, al_len(insts), op, acc))

# Instruction walk of `xa-air-sroa-st-count`.
def xa_air_sroa_st_count_insts(insts, i, n, op, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_sroa_st_count_insts(insts, al_wrap((i + 1)), n, op, (al_wrap((acc + 1)) if al_equal(str(xa_air_inst_op(al_vec_ref(insts, i))), op) else acc))

# Count of opcode `op` in function `fname` of module `m` (-1 when the function is missing).
def xa_air_sroa_st_n(m, fname, op):
    fn = xa_air_opt_licm_st_find_fn(m, fname)
    if (fn is None):
        return -1
    else:
        bs = xa_air_fn_blocks(fn)
        return xa_air_sroa_st_count(bs, 0, al_len(bs), op, 0)

# True when function `fname` of module `m` has a block named `bname`.
def xa_air_sroa_st_blk_p(m, fname, bname):
    fn = xa_air_opt_licm_st_find_fn(m, fname)
    return (
        al_bool((not (fn is None))) and
        al_bool((bname in xa_air_sroa_blkidx(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), {})))
    )

# Applies `xa-air-opt-sroa-fn` to every function of a module.
def xa_air_sroa_st_map(fns, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_air_sroa_st_map(tail(fns), cons(xa_air_opt_sroa_fn(head(fns)), acc))

# Runs the SROA self-test: replaced fixtures lose their allocations and dead slow paths, escaping ones keep them, a
# function without `loop-opt` is untouched, and the rewritten module passes the AIR verifier. Returns nil on success or
# the failing check names.
def xa_air_sroa_selftest():
    pr = xa_air_parse_str(("(air-module st_sroa\n" + (xa_air_sroa_st_src_a() + (xa_air_sroa_st_src_b() + xa_air_sroa_st_src_c()))))
    if al_truthy(xa_air_err_p(pr)):
        return [("sroa-parse: " + str(tail(pr)))]
    else:
        m0 = tail(pr)
        fns = xa_air_sroa_st_map(xa_air_mod_funcs(m0), None)
        m = xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), fns, xa_air_mod_attrs(m0))
        v0 = xa_air_verify_mod(m0)
        v1 = xa_air_verify_mod(m)
        return xa_air_opt_licm_st_fails(
            [
                xa_air_opt_licm_st_check(al_bool((not (head(v0) is None))), "sroa-fixture-verify"),
                xa_air_opt_licm_st_check(al_bool((not (head(v1) is None))), "sroa-out-verify"),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "sroa_raw", "l.alloc"), 0)),
                    "sroa-raw-alloc-gone"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "sroa_raw", "l.store"), 0)),
                    "sroa-raw-stores-gone"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "sroa_raw", "call.rt"), 0)),
                    "sroa-raw-slow-path-gone"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "sroa_raw", "l.load"), 0)),
                    "sroa-raw-loads-gone"
                ),
                xa_air_opt_licm_st_check(
                    al_eq(xa_air_opt_licm_st_find_fn(m, "sroa_noattr"), xa_air_opt_licm_st_find_fn(m0, "sroa_noattr")),
                    "sroa-no-attr-untouched"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "sroa_ret", "l.alloc"), 1)),
                    "sroa-returned-kept"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (
                            al_bool((not al_truthy(xa_air_sroa_st_blk_p(m, "sroa_vecp", "no"))))
                            if al_truthy(xa_air_sroa_st_blk_p(m, "sroa_vecp", "yes"))
                            else None
                        )
                        if al_num_eq(xa_air_sroa_st_n(m, "sroa_vecp", "l.alloc"), 0)
                        else None
                    ),
                    "sroa-raw-struct-is-vec"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "sroa_pair", "h.cons"), 0)),
                    "sroa-pair-param-replaced"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "sroa_merge", "h.cons"), 2)),
                    "sroa-merged-pairs-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "sroa_eq", "h.cons"), 1)),
                    "sroa-identity-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "sroa_vec", "h.vec.new"), 0)),
                    "sroa-tuple-replaced"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "sroa_case", "h.cons"), 1)),
                    "sroa-hcase-arg-kept"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (
                            (
                                xa_air_sroa_st_blk_p(m, "sroa_big", "n")
                                if al_truthy(xa_air_sroa_st_blk_p(m, "sroa_big", "y"))
                                else None
                            )
                            if al_num_eq(xa_air_sroa_st_n(m, "sroa_big", "l.eq"), 1)
                            else None
                        )
                        if al_num_eq(xa_air_sroa_st_n(m, "sroa_big", "l.alloc"), 0)
                        else None
                    ),
                    "sroa-big-imm-not-folded"
                )
            ],
            None
        )

