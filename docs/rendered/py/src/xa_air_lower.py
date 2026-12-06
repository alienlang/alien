# [Alien pure view (python) | 931 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# List of SSA variable names, diagnostic messages, or reserved identifier strings.
type XaAirLStrList = list[str]

# List of generated or parameter symbol names in AST lowering.
type XaAirLSymList = list[str]

# Pair of AIR-H opcode strings for compound accessor expansions (`cadr`/`cddr`/etc.).
type XaAirLStrPair = tuple[str, str]

# String-to-string lookup map used by lowering environments and kind maps.
type XaAirLStrMap = dict[str, str]

# String membership set used by Tarjan SCC and f64 box-elision analyses.
type XaAirLStrSet = dict[str, bool]

# Function-name to effect-bitmask map used by interprocedural effect summarization.
type XaAirLEffMap = dict[str, int]

# Check whether an integer fits in the signed 61-bit tagged fixnum range ([-2^60, 2^60-1]).
def xa_air_l_fixnum_fits(n) -> bool:
    return (al_bool((n >= -1152921504606846976)) and al_bool((n <= 1152921504606846975)))

# Test whether a value is a symbol whose print name equals the target string.
def xa_air_l_sym_eq(s, target: str) -> bool:
    return (symbolp(s) and al_equal(symbol_to_string(s), target))

# Extract the leading symbol name of a list form as a string, or nil for non-symbol heads.
def xa_air_l_head_name(expr):
    if (pairp(expr) and symbolp(head(expr))):
        return symbol_to_string(head(expr))
    else:
        return None

# Concatenate verifier error entries into a single `; `-delimited diagnostic string.
def xa_air_l_join_errs(errs, acc: str) -> str:
    if (errs is None):
        return acc
    elif pairp(errs):
        hd = head(errs)
        s = (hd if stringp(hd) else str(hd))
        nxt = (s if al_equal(acc, "") else xa_cat3(acc, "; ", s))
        return xa_air_l_join_errs(tail(errs), nxt)
    else:
        s = (errs if stringp(errs) else str(errs))
        if al_equal(acc, ""):
            return s
        else:
            return xa_cat3(acc, "; ", s)

# Build an AIR return-type list containing the requested count of `val` entries.
def xa_air_l_n_vals(n: int, acc: XaAirLStrList) -> XaAirLStrList:
    if (n <= 0):
        return acc
    else:
        return xa_air_l_n_vals(al_wrap((n - 1)), cons("val", acc))

# Take the first N elements of a list, padding missing tail slots with nil.
def xa_air_l_take_n(xs: list[Any], n: int, acc: list[Any]) -> list[Any]:
    if (n <= 0):
        return reverse(acc)
    elif (xs is None):
        return xa_air_l_take_n(None, al_wrap((n - 1)), cons(None, acc))
    else:
        return xa_air_l_take_n(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))

# Wrap SSA variable names into `(var <name>)` AIR instruction operands.
def xa_air_l_map_vars(vnames: XaAirLStrList, acc: list[Any]) -> list[Any]:
    if (vnames is None):
        return reverse(acc)
    else:
        return xa_air_l_map_vars(tail(vnames), cons([sym("var"), head(vnames)], acc))

# Recognize `!`-prefixed capability or annotation symbols (length > 1, leading `!`).
def xa_air_l_bang_sym_p(x) -> bool:
    return (
        (
            lambda s:
                (al_bool((al_len(s) > 1)) and al_bool(al_num_eq(al_at(s, 0), 33)))
        )(symbol_to_string(x))
        if symbolp(x)
        else None
    )

# Check that a syntactic keyword is not shadowed by a lexical binding or user function.
def xa_air_l_kw_free_p(nm: str, env, fn_sigs) -> bool:
    return (al_bool((xa_sb_has_p(nm, env) is None)) and al_bool((xa_sb_has_p(nm, fn_sigs) is None)))

# State vector: 5-slot hot (vec vid insts-rev blk-hdr fblks cold) + 25-slot cold
# Hot slots:
#  0: next-vid          1: cur-binsts-rev    2: blk-hdr (nil or (vec bname bparams battrs))
#  3: finished-blks-rev 4: cold (25 slots)
# Cold slots:
#  0: cur-fn            1: cur-arity         2: cur-ret-count     3: fn-sigs
#  4: data-tbl          5: data-rev          6: next-data-id      7: next-bid
#  8: used-names        9: loop-hdr-p       10: arena-depth      11: catch-stack
#  12: req-caps         13: fn-caps          14: ret-guards       15: (self-target . pguards)
#  16: pure-clo-p       17: is-main-p        18: next-lam-id      19: lifted-fns-rev
#  20: setq-names       21: mut-keys         22: mut-vals         23: next-mut-id
#  24: root-fn
def xa_air_l_mk_st(fn_sigs, data_tbl, data_rev, next_data_id):
    return [
        0,
        None,
        None,
        None,
        [
            None,
            0,
            1,
            fn_sigs,
            data_tbl,
            data_rev,
            next_data_id,
            0,
            {},
            None,
            0,
            None,
            0,
            0,
            None,
            cons("entry", None),
            None,
            None,
            0,
            None,
            None,
            None,
            None,
            0,
            None,
            None
        ]
    ]

# Read the name of the function currently being lowered from cold state.
def xa_air_l_st_fn(st):
    return st[4][0]

# Read the parameter count of the function currently being lowered.
def xa_air_l_st_arity(st):
    return st[4][1]

# Read the declared or inferred return arity of the current function (negative means callee-forwarded).
def xa_air_l_st_retcnt(st):
    return st[4][2]

# Read the module function signature map (`name -> (arity retcnt caps ret-guards)`).
def xa_air_l_st_fnsigs(st):
    return st[4][3]

# Read the deduplication map from interned constant keys to module data labels.
def xa_air_l_st_datatbl(st):
    return st[4][4]

# Read the reversed list of interned module data entries emitted so far.
def xa_air_l_st_datarev(st):
    return st[4][5]

# Read the next sequential counter for interned module data labels.
def xa_air_l_st_dataid(st):
    return st[4][6]

# Read the next SSA value counter used to mint fresh virtual register names.
def xa_air_l_st_vid(st):
    return st[0]

# Read the next basic-block counter used to mint fresh block labels.
def xa_air_l_st_bid(st):
    return st[4][7]

# Read the set of reserved SSA names (such as parameters) that fresh value IDs must avoid.
def xa_air_l_st_used(st):
    return st[4][8]

# Read the label of the currently open basic block, or nil when no block is open.
def xa_air_l_st_bname(st):
    h = st[2]
    if (h is None):
        return None
    else:
        return h[0]

# Read the SSA block-parameter list of the currently open basic block.
def xa_air_l_st_bparams(st):
    h = st[2]
    if (h is None):
        return None
    else:
        return h[1]

# Read the reversed instruction list accumulated in the currently open basic block.
def xa_air_l_st_binsts(st):
    return st[1]

# Read the attribute list (e.g. `cold`, `handler`) of the currently open basic block.
def xa_air_l_st_battrs(st):
    h = st[2]
    if (h is None):
        return None
    else:
        return h[2]

# Read the reversed list of finalized raw basic blocks for the current function.
def xa_air_l_st_fblks(st):
    return st[3]

# Read whether a self-tail-call back-edge was emitted, requiring a `loop-header` block attribute.
def xa_air_l_st_loophdr(st):
    return st[4][9]

# Read the current lexical nesting depth of enclosing `with-arena` regions.
def xa_air_l_st_adepth(st):
    return st[4][10]

# Read the stack of lexically enclosing `catch-return` frames for local early-return lowering.
def xa_air_l_st_cstack(st):
    return st[4][11]

# Read the bitmask of capabilities dynamically required by instructions lowered in the current function.
def xa_air_l_st_rcaps(st):
    return st[4][12]

# Read the declared capability bitmask of the function currently being lowered.
def xa_air_l_st_fncaps(st):
    return st[4][13]

# Read the per-slot return type guard kinds enforced before returning from the current function.
def xa_air_l_st_retguards(st):
    return st[4][14]

# Read the target block label for self-tail-call jumps (`entry` or `body_0` after parameter guards).
def xa_air_l_st_selftgt(st):
    return head(st[4][15])

# Read the per-parameter scalar guard kinds re-enforced on self-tail-call back-edges, or nil when none exist.
def xa_air_l_st_pguards(st):
    return tail(st[4][15])

# Read whether closures in this module are statically verified pure (omitting `dyn` caps on calls).
def xa_air_l_st_pureclop(st):
    return st[4][16]

# Read whether the function currently being lowered is the synthetic top-level entry function.
def xa_air_l_st_ismainp(st):
    return st[4][17]

# Read the next sequential counter for naming lifted `lambda` functions.
def xa_air_l_st_lamid(st):
    return st[4][18]

# Read the reversed list of lifted `lambda` AIR functions accumulated across the module.
def xa_air_l_st_lifted(st):
    return st[4][19]

# Read the set of variable names assigned via `__xa_setq` anywhere in the current function.
def xa_air_l_st_setqnames(st):
    return st[4][20]

# Read the ordered list of active mutable-variable keys threaded as implicit SSA block parameters.
def xa_air_l_st_mutkeys(st):
    return st[4][21]

# Read the map from active mutable-variable keys to their current SSA value names.
def xa_air_l_st_mutvals(st):
    return st[4][22]

# Read the next disambiguating ID counter for unique mutable-variable keys (`name@id`).
def xa_air_l_st_mutid(st):
    return st[4][23]

# Read the enclosing top-level function name used to namespace lifted lambda symbols.
def xa_air_l_st_rootfn(st):
    return st[4][24]

# Read the current function's FBIP linear-ownership SSA variable maps `(rlin mlin vlin)`, or nil.
def xa_air_l_st_fbip(st):
    return st[4][25]

# Rebuild the hot 5-slot lowering state vector with a replacement cold state vector.
def xa_air_l_st_with_cold(st, ncold):
    return [st[0], st[1], st[2], st[3], ncold]

# Reset per-function lowering state (blocks, counters, caps, mutables) while preserving module-wide data
# and lifted lambdas.
def xa_air_l_st_reset_fn(st, fname, arity, retcnt, used, fn_caps, ret_guards, self_tgt, pguards):
    c = st[4]
    return [
        0,
        None,
        None,
        None,
        [
            fname,
            arity,
            retcnt,
            c[3],
            c[4],
            c[5],
            c[6],
            0,
            used,
            None,
            0,
            None,
            0,
            fn_caps,
            ret_guards,
            cons(self_tgt, pguards),
            c[16],
            c[17],
            c[18],
            c[19],
            c[20],
            None,
            {},
            0,
            c[24],
            None
        ]
    ]

# Replace the currently open basic block header and instruction list in the lowering state.
def xa_air_l_st_set_blk(st, bname, bparams, binsts, battrs):
    hdr = (
        None
        if ((bname is None) and (bparams is None) and (battrs is None))
        else [bname, bparams, battrs]
    )
    return [st[0], binsts, hdr, st[3], st[4]]

# Prepend a closed raw block to the function's finished block list and clear the open block.
def xa_air_l_st_add_fblk(st, fblk):
    return [st[0], None, None, cons(fblk, st[3]), st[4]]

# Update both the next SSA value counter and the reserved-names map.
def xa_air_l_st_set_vid(st, vid, used):
    c = st[4]
    return [
        vid,
        st[1],
        st[2],
        st[3],
        [
            c[0],
            c[1],
            c[2],
            c[3],
            c[4],
            c[5],
            c[6],
            c[7],
            used,
            c[9],
            c[10],
            c[11],
            c[12],
            c[13],
            c[14],
            c[15],
            c[16],
            c[17],
            c[18],
            c[19],
            c[20],
            c[21],
            c[22],
            c[23],
            c[24],
            c[25]
        ]
    ]

# Advance the hot SSA value counter without reallocating the cold state vector.
def xa_air_l_st_set_vid_only(st, vid):
    return [vid, st[1], st[2], st[3], st[4]]

# Atomically advance the SSA value counter and prepend an emitted instruction to the open block.
def xa_air_l_st_set_vid_inst(st, vid, ins):
    return [vid, cons(ins, st[1]), st[2], st[3], st[4]]

# Prepend an instruction onto the currently open basic block's reversed instruction list.
def xa_air_l_st_push_inst(st, ins):
    return [st[0], cons(ins, st[1]), st[2], st[3], st[4]]

# Update the next basic-block ID counter in the cold lowering state.
def xa_air_l_st_set_bid(st, bid):
    c = st[4]
    return xa_air_l_st_with_cold(st, vec_set(c, 7, bid))

# Update the module interned-data lookup table, reversed entry list, and next data ID counter.
def xa_air_l_st_set_data(st, data_tbl, data_rev, data_id):
    c = st[4]
    return xa_air_l_st_with_cold(st, [
        c[0],
        c[1],
        c[2],
        c[3],
        data_tbl,
        data_rev,
        data_id,
        c[7],
        c[8],
        c[9],
        c[10],
        c[11],
        c[12],
        c[13],
        c[14],
        c[15],
        c[16],
        c[17],
        c[18],
        c[19],
        c[20],
        c[21],
        c[22],
        c[23],
        c[24],
        c[25]
    ])

# Mark the current function as having a self-tail-call back-edge so its target block gets `loop-header`.
def xa_air_l_st_set_loophdr(st):
    c = st[4]
    return xa_air_l_st_with_cold(st, vec_set(c, 9, True))

# Update the active `with-arena` nesting depth in the lowering state.
def xa_air_l_st_set_adepth(st, ad):
    c = st[4]
    return xa_air_l_st_with_cold(st, vec_set(c, 10, ad))

# Replace the active lexical `catch-return` handler stack in the lowering state.
def xa_air_l_st_set_cstack(st, cs):
    c = st[4]
    return xa_air_l_st_with_cold(st, vec_set(c, 11, cs))

# Bitwise-OR a required capability bitmask into the current function's observed capability set.
def xa_air_l_st_add_cap(st, cap_bit):
    c = st[4]
    if al_num_eq((c[12] & cap_bit), cap_bit):
        return st
    else:
        return xa_air_l_st_with_cold(st, vec_set(c, 12, (c[12] | cap_bit)))

# Configure per-function lowering options: immutable module-wide pure-closure mode, entry-function flag, `setq` set,
# and root function name.
def xa_air_l_st_set_opts(st, pure_clo_p, is_main_p, setq_names, root_fn):
    c = st[4]
    return xa_air_l_st_with_cold(st, [
        c[0],
        c[1],
        c[2],
        c[3],
        c[4],
        c[5],
        c[6],
        c[7],
        c[8],
        c[9],
        c[10],
        c[11],
        c[12],
        c[13],
        c[14],
        c[15],
        pure_clo_p,
        is_main_p,
        c[18],
        c[19],
        setq_names,
        c[21],
        c[22],
        c[23],
        root_fn,
        c[25]
    ])

# Set the current function's FBIP linear-ownership SSA variable maps `(rlin mlin vlin)`.
def xa_air_l_st_set_fbip(st, fbip_vars):
    c = st[4]
    return xa_air_l_st_with_cold(st, vec_set(c, 25, fbip_vars))

# Update the SSA mutable-variable threading state (key order, key-to-SSA map, and key counter).
def xa_air_l_st_set_mut(st, mut_keys, mut_vals, mut_id):
    c = st[4]
    return xa_air_l_st_with_cold(st, [
        c[0],
        c[1],
        c[2],
        c[3],
        c[4],
        c[5],
        c[6],
        c[7],
        c[8],
        c[9],
        c[10],
        c[11],
        c[12],
        c[13],
        c[14],
        c[15],
        c[16],
        c[17],
        c[18],
        c[19],
        c[20],
        mut_keys,
        mut_vals,
        mut_id,
        c[24],
        c[25]
    ])

# Update module-wide function signatures, lambda counter, and lifted lambda list.
def xa_air_l_st_set_lam(st, fn_sigs, lam_id, lifted_fns):
    c = st[4]
    return xa_air_l_st_with_cold(st, [
        c[0],
        c[1],
        c[2],
        fn_sigs,
        c[4],
        c[5],
        c[6],
        c[7],
        c[8],
        c[9],
        c[10],
        c[11],
        c[12],
        c[13],
        c[14],
        c[15],
        c[16],
        c[17],
        lam_id,
        lifted_fns,
        c[20],
        c[21],
        c[22],
        c[23],
        c[24],
        c[25]
    ])

# Construct a fresh per-function lowering state for a lifted `lambda` while sharing module data and
# lambda counters.
def xa_air_l_st_mk_lam(st, lam_name, arity, retcnt, fn_sigs0, rguards, self_tgt, pguards, nlam_id, sq, root0, used0):
    c = st[4]
    return [
        0,
        None,
        None,
        None,
        [
            lam_name,
            arity,
            retcnt,
            fn_sigs0,
            c[4],
            c[5],
            c[6],
            0,
            used0,
            None,
            0,
            None,
            0,
            c[13],
            rguards,
            cons(self_tgt, pguards),
            c[16],
            None,
            nlam_id,
            c[19],
            sq,
            None,
            {},
            0,
            root0,
            None
        ]
    ]

# Restore the enclosing function's lowering state after compiling a lambda, merging back data,
# signatures, and lifted lambdas.
def xa_air_l_st_restore_lam(st, st_end, fn_sigs1, nlifted):
    c = st[4]
    return xa_air_l_st_with_cold(st, [
        c[0],
        c[1],
        c[2],
        fn_sigs1,
        xa_air_l_st_datatbl(st_end),
        xa_air_l_st_datarev(st_end),
        xa_air_l_st_dataid(st_end),
        c[7],
        c[8],
        c[9],
        c[10],
        c[11],
        c[12],
        c[13],
        c[14],
        c[15],
        c[16],
        c[17],
        xa_air_l_st_lamid(st_end),
        nlifted,
        c[20],
        c[21],
        c[22],
        c[23],
        c[24],
        c[25]
    ])

# Scan forward from the value counter until finding a prefixed SSA name absent from the reserved set.
def xa_air_l_fresh_val_loop(pfx, vid, used):
    cand = (pfx + number_to_string(vid))
    if (al_bool((cand in used)) is None):
        return cons(cand, al_wrap((vid + 1)))
    else:
        return xa_air_l_fresh_val_loop(pfx, al_wrap((vid + 1)), used)

# Allocate a single fresh SSA variable name and advance the lowering state's value counter.
def xa_air_l_fresh_val(pfx, st):
    r = xa_air_l_fresh_val_loop(pfx, xa_air_l_st_vid(st), xa_air_l_st_used(st))
    return cons(head(r), xa_air_l_st_set_vid_only(st, tail(r)))

# Allocate a sequence of fresh SSA variable names for multi-value destinations or block parameters.
def xa_air_l_fresh_vals_loop(pfx, n, st, acc):
    if (n <= 0):
        return cons(reverse(acc), st)
    else:
        vr = xa_air_l_fresh_val(pfx, st)
        return xa_air_l_fresh_vals_loop(pfx, al_wrap((n - 1)), tail(vr), cons(head(vr), acc))

# Allocate a fresh basic-block label and advance the lowering state's block counter.
def xa_air_l_fresh_blk(pfx, st):
    bid = xa_air_l_st_bid(st)
    nm = (pfx + number_to_string(bid))
    st1 = xa_air_l_st_set_bid(st, al_wrap((bid + 1)))
    return cons(nm, st1)

# Deduplicate a constant payload into module data, returning an existing label on hit or allocating a new entry.
def xa_air_l_intern_data(pfx, kind, key, payload, st):
    tbl = xa_air_l_st_datatbl(st)
    lbl0 = tbl.get(key)
    if (not (lbl0 is None)):
        return cons(lbl0, st)
    else:
        did = xa_air_l_st_dataid(st)
        lbl = (pfx + number_to_string(did))
        ntbl = map_put(tbl, key, lbl)
        ndata = cons([lbl, kind, payload], xa_air_l_st_datarev(st))
        st1 = xa_air_l_st_set_data(st, ntbl, ndata, al_wrap((did + 1)))
        return cons(lbl, st1)

# Allocate a fresh deterministic module data label without string-key deduplication (for huge literal tables).
def xa_air_l_alloc_data(pfx, kind, payload, st):
    did = xa_air_l_st_dataid(st)
    lbl = (pfx + number_to_string(did))
    ndata = cons([lbl, kind, payload], xa_air_l_st_datarev(st))
    st1 = xa_air_l_st_set_data(st, xa_air_l_st_datatbl(st), ndata, al_wrap((did + 1)))
    return cons(lbl, st1)

# Push vector elements `i..n-1` onto the bounded-size traversal stack `stk` tail-recursively.
def xa_air_l_small_vec_push(v, i, n, stk):
    if (i >= n):
        return stk
    else:
        return xa_air_l_small_vec_push(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), stk))

# Tail-recursively check whether an S-expression datum (pairs and vectors) contains at most `rem` nodes.
def xa_air_l_small_sexp_p(cur, stk, rem):
    if (rem <= 0):
        return None
    elif pairp(cur):
        return xa_air_l_small_sexp_p(head(cur), cons(tail(cur), stk), al_wrap((rem - 1)))
    elif vecp(cur):
        n = al_len(cur)
        if (n >= rem):
            return None
        elif al_num_eq(n, 0):
            if (stk is None):
                return True
            else:
                return xa_air_l_small_sexp_p(head(stk), tail(stk), al_wrap((rem - 1)))
        else:
            return xa_air_l_small_sexp_p(cur[0], xa_air_l_small_vec_push(cur, 1, n, stk), al_wrap((rem - 1)))
    elif (stk is None):
        return True
    else:
        return xa_air_l_small_sexp_p(head(stk), tail(stk), al_wrap((rem - 1)))

# Encode a capability bitmask into AIR `cap` or `caps` instruction attributes (collapsing mask 6 to `fs`).
def xa_air_l_caps_attrs(mask):
    if al_num_eq(mask, 0):
        return None
    elif al_num_eq(mask, 6):
        return [["cap", "fs"]]
    else:
        names = xa_air_cap_names(mask)
        if (pairp(names) and (tail(names) is None)):
            return [["cap", head(names)]]
        else:
            return [["caps", mask]]

# Open a new basic block with empty instructions, explicit parameters, and attributes.
def xa_air_l_open_blk(bname, bparams, battrs, st):
    return xa_air_l_st_set_blk(st, bname, bparams, None, battrs)

# Append a constructed AIR instruction to the currently open basic block.
def xa_air_l_emit_inst(ins, st):
    return xa_air_l_st_push_inst(st, ins)

# Finalize the open basic block with a terminator, reversing its instructions into program order.
def xa_air_l_close_blk(term, st):
    fblk = [
        xa_air_l_st_bname(st),
        xa_air_l_st_bparams(st),
        reverse(xa_air_l_st_binsts(st)),
        term,
        xa_air_l_st_battrs(st)
    ]
    return xa_air_l_st_add_fblk(st, fblk)

# Emit a single-result AIR instruction with a fresh SSA destination and no attributes.
def xa_air_l_emit1(pfx, ty, op, args, st):
    vr = xa_air_l_fresh_val_loop(pfx, xa_air_l_st_vid(st), xa_air_l_st_used(st))
    vn = head(vr)
    ins = xa_air_mk_inst([[vn, ty]], op, args, None, None, None)
    return cons(vn, xa_air_l_st_set_vid_inst(st, tail(vr), ins))

# Emit a single-result AIR instruction with a fresh SSA destination and explicit attributes.
def xa_air_l_emit1_attrs(pfx, ty, op, args, attrs, st):
    vr = xa_air_l_fresh_val_loop(pfx, xa_air_l_st_vid(st), xa_air_l_st_used(st))
    vn = head(vr)
    ins = xa_air_mk_inst([[vn, ty]], op, args, None, None, attrs)
    return cons(vn, xa_air_l_st_set_vid_inst(st, tail(vr), ins))

# Like xa-air-l-emit1, attaching `facts` to the single destination (e.g. a callee's enforced return kind).
def xa_air_l_emit1_facts(pfx, ty, op, args, facts, st):
    vr = xa_air_l_fresh_val_loop(pfx, xa_air_l_st_vid(st), xa_air_l_st_used(st))
    vn = head(vr)
    ins = xa_air_mk_inst([[vn, ty]], op, args, facts, None, None)
    return cons(vn, xa_air_l_st_set_vid_inst(st, tail(vr), ins))

# Convert SSA variable names into `(name "val")` instruction destination descriptors.
def xa_air_l_mk_dst_specs(vns, acc):
    if (vns is None):
        return reverse(acc)
    else:
        return xa_air_l_mk_dst_specs(tail(vns), cons([head(vns), "val"], acc))

# Emit a multi-value AIR instruction producing multiple fresh `val` SSA destinations.
def xa_air_l_emit_mv(pfx, n, op, args, attrs, st):
    vr = xa_air_l_fresh_vals_loop(pfx, n, st, None)
    vns = head(vr)
    st1 = tail(vr)
    dsts = xa_air_l_mk_dst_specs(vns, None)
    ins = xa_air_mk_inst(dsts, op, args, None, None, attrs)
    return cons(vns, xa_air_l_emit_inst(ins, st1))

# Emit a zero-result side-effecting AIR instruction (e.g. region enter/exit or store).
def xa_air_l_emit_0(op, args, st):
    return xa_air_l_emit_inst(xa_air_mk_inst(None, op, args, None, None, None), st)

# Intern a string literal in module data and emit an `h.const` referencing its label with `(kind string)` fact.
def xa_air_l_emit_str_const(s, st):
    dr = xa_air_l_intern_data("str_", "string", ("S:" + s), s, st)
    return xa_air_l_emit1_facts("v", "val", "h.const", [[sym("imm-data"), head(dr)]], [["kind", "string"]], tail(dr))

# Emit an `h.const` producing the immediate `nil` value.
def xa_air_l_emit_nil(st):
    return xa_air_l_emit1("v", "val", "h.const", [[sym("imm-nil")]], st)

# Emit an `h.const` producing the immediate `t` value.
def xa_air_l_emit_t(st):
    return xa_air_l_emit1("v", "val", "h.const", [[sym("imm-t")]], st)

# Emit an immediate `h.const` for 61-bit fixnums, or intern wider integers as `bigint` module data.
def xa_air_l_emit_int(n, st):
    if al_truthy(xa_air_l_fixnum_fits(n)):
        return xa_air_l_emit1("v", "val", "h.const", [[sym("imm-i"), n]], st)
    else:
        dr = xa_air_l_intern_data("bi_", "bigint", ("B:" + number_to_string(n)), n, st)
        return xa_air_l_emit1_facts("v", "val", "h.const", [[sym("imm-data"), head(dr)]], [["kind", "bigint"]], tail(dr))

# Intern an `f64` constant in module data and emit an `h.const` referencing its label. No `(kind f64)` fact is
# attached: a speculative fixed-offset load inside a branch the optimizer has not yet proven dead would then be
# bounds-checked against the `f64` header window and rejected by `xa-air-verify-mod`.
def xa_air_l_emit_f64(f, st):
    dr = xa_air_l_intern_data("f64_", "f64", ("F:" + f64_to_str(f)), f, st)
    return xa_air_l_emit1("v", "val", "h.const", [[sym("imm-data"), head(dr)]], tail(dr))

# True when element x is a list headed by the reader's `__xa_vec_lit` vector-literal marker.
def xa_air_l_vec_lit_head_p(x) -> bool:
    return ((xa_air_l_sym_eq(head(x), "__xa_vec_lit") if symbolp(head(x)) else None) if pairp(x) else None)

# Push every car of list spine x, then a non-nil improper tail (or embedded `__xa_vec_lit` tail), onto the element worklist.
def xa_air_l_ml_spine_push(x, work):
    if al_truthy(xa_air_l_vec_lit_head_p(x)):
        return cons(x, work)
    elif pairp(x):
        return xa_air_l_ml_spine_push(tail(x), cons(head(x), work))
    elif (x is None):
        return work
    else:
        return cons(x, work)

# Push the elements of vector v from index i onto acc (the result is the element list reversed).
def xa_air_l_ml_vec_rev(v, i: int, acc):
    if (i >= al_len(v)):
        return acc
    else:
        return xa_air_l_ml_vec_rev(v, al_wrap((i + 1)), cons(al_vec_ref(v, i), acc))

# Scan a worklist of element-position values for a `(__xa_vec_lit ...)` form inside pairs or vectors.
def xa_air_l_has_vec_lit_loop(work) -> bool:
    if (work is None):
        return None
    else:
        x = head(work)
        if al_truthy(xa_air_l_vec_lit_head_p(x)):
            return True
        elif pairp(x):
            return xa_air_l_has_vec_lit_loop(xa_air_l_ml_spine_push(x, tail(work)))
        elif vecp(x):
            return xa_air_l_has_vec_lit_loop(xa_air_l_ml_vec_rev(x, 0, tail(work)))
        else:
            return xa_air_l_has_vec_lit_loop(tail(work))

# Turn reversed elements into `(v e)` conversion items in source order ahead of work.
def xa_air_l_ml_push_rev(rev, work):
    if (rev is None):
        return work
    else:
        return xa_air_l_ml_push_rev(tail(rev), cons([sym("v"), head(rev)], work))

# Pop n converted values from vals onto acc (restoring source order); returns (acc . remaining-vals).
def xa_air_l_ml_pop(n: int, vals, acc):
    if (n <= 0):
        return cons(acc, vals)
    else:
        return xa_air_l_ml_pop(al_wrap((n - 1)), tail(vals), cons(head(vals), acc))

# Walk list spine x collecting its cars reversed and their count (stopping before embedded proper `__xa_vec_lit` tails); returns (rev-cars n tail).
def xa_air_l_ml_spine(x, rev, n: int):
    if (pairp(x) and
        (not ((n > 0) and al_truthy(xa_air_l_vec_lit_head_p(x)) and al_truthy(xa_air_proper_list_p(x))))):
        return xa_air_l_ml_spine(tail(x), cons(head(x), rev), al_wrap((n + 1)))
    else:
        return [rev, n, x]

# Iterative post-order rebuild: `(v x)` converts an element, `(w n)` pops n values into a vector and
# `(l n tail?)` pops n cars (after the converted improper tail when tail? is set) into a list.
def xa_air_l_ml_loop(work, vals):
    if (work is None):
        return head(vals)
    else:
        it = head(work)
        rest = tail(work)
        tag = head(it)
        if al_eq(tag, sym("v")):
            x = nth(1, it)
            if (al_truthy(xa_air_l_vec_lit_head_p(x)) and al_truthy(xa_air_proper_list_p(x))):
                return xa_air_l_ml_loop(xa_air_l_ml_push_rev(reverse(tail(x)), cons([sym("w"), xa_list_len(tail(x))], rest)), vals)
            elif pairp(x):
                sp = xa_air_l_ml_spine(x, None, 0)
                tl = nth(2, sp)
                has_tl = al_bool((not (tl is None)))
                rev = (cons(tl, head(sp)) if al_truthy(has_tl) else head(sp))
                return xa_air_l_ml_loop(xa_air_l_ml_push_rev(rev, cons([sym("l"), nth(1, sp), has_tl], rest)), vals)
            elif vecp(x):
                return xa_air_l_ml_loop(xa_air_l_ml_push_rev(xa_air_l_ml_vec_rev(x, 0, None), cons([sym("w"), al_len(x)], rest)), vals)
            else:
                return xa_air_l_ml_loop(rest, cons(x, vals))
        elif al_eq(tag, sym("w")):
            pr = xa_air_l_ml_pop(nth(1, it), vals, None)
            return xa_air_l_ml_loop(rest, cons(xa_air_list_to_vec(head(pr)), tail(pr)))
        else:
            has_tl = nth(2, it)
            tl = (head(vals) if al_truthy(has_tl) else None)
            vals1 = (tail(vals) if al_truthy(has_tl) else vals)
            pr = xa_air_l_ml_pop(nth(1, it), vals1, tl)
            return xa_air_l_ml_loop(rest, cons(head(pr), tail(pr)))

# Materialize every nested `(__xa_vec_lit ...)` form of quoted or vector literal data into a real vector (improper
# pairs preserved) so module data, `--emit-air` text and alien-air-eval agree with native code; marker-free data is
# returned unchanged.
def xa_air_l_materialize_vec_lits(x):
    if al_truthy(xa_air_l_has_vec_lit_loop([x])):
        return xa_air_l_ml_loop([[sym("v"), x]], None)
    else:
        return x

# Intern a quoted cons-list constant in module data (deduplicating compact lists; avoiding megabyte key
# formatting on giant literal tables) and emit an `h.const` referencing its label. No `(kind pair)` fact is
# attached: speculative tag-5 header reads (`rt_b_at`, `vecp`) inside a branch the optimizer has not yet proven
# dead would then be bounds-checked against the pair window `[-1..15]` and rejected by `xa-air-verify-mod`.
def xa_air_l_emit_pair_data(p0, st):
    p = xa_air_l_materialize_vec_lits(p0)
    dr = (
        xa_air_l_intern_data("pair_", "pair", ("P:" + xa_std_format_sexp(p)), p, st)
        if al_truthy(xa_air_l_small_sexp_p(p, None, 128))
        else xa_air_l_alloc_data("pair_", "pair", p, st)
    )
    return xa_air_l_emit1("v", "val", "h.const", [[sym("imm-data"), head(dr)]], tail(dr))

# Intern a constant vector literal in module data (deduplicating compact vectors) and emit an `h.const`
# referencing its label with `(kind vec)` fact.
def xa_air_l_emit_vec_data(v0, st):
    v = xa_air_l_materialize_vec_lits(v0)
    dr = (
        xa_air_l_intern_data("vec_", "vec", ("V:" + xa_std_format_sexp(v)), v, st)
        if al_truthy(xa_air_l_small_sexp_p(v, None, 128))
        else xa_air_l_alloc_data("vec_", "vec", v, st)
    )
    return xa_air_l_emit1_facts("v", "val", "h.const", [[sym("imm-data"), head(dr)]], [["kind", "vec"]], tail(dr))

# Emit an `h.const` producing an immediate symbol value.
def xa_air_l_emit_sym(s, st):
    return xa_air_l_emit1("v", "val", "h.const", [[sym("imm-sym"), s]], st)

# Materialize a `b1` condition into a boxed Lisp boolean (`t` or `nil`) using a branch diamond and join block.
def xa_air_l_b1_to_val(cvar, st):
    brt = xa_air_l_fresh_blk("bt_", st)
    bt = head(brt)
    brf = xa_air_l_fresh_blk("bf_", tail(brt))
    bf = head(brf)
    brj = xa_air_l_fresh_blk("bj_", tail(brf))
    bj = head(brj)
    vr = xa_air_l_fresh_val("b_", tail(brj))
    rnm = head(vr)
    st1 = tail(vr)
    term = xa_air_mk_term(
        "br",
        [[sym("var"), cvar], [sym("blk-ref"), bt, None], [sym("blk-ref"), bf, None]],
        None,
        None
    )
    st2 = xa_air_l_close_blk(term, st1)
    st3 = xa_air_l_open_blk(bt, None, None, st2)
    rt = xa_air_l_emit_t(st3)
    st4 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), bj, [[sym("var"), head(rt)]]]], None, None), tail(rt))
    st5 = xa_air_l_open_blk(bf, None, None, st4)
    rf = xa_air_l_emit_nil(st5)
    __th_1 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), bj, [[sym("var"), head(rf)]]]], None, None), tail(rf))
    __th_2 = xa_air_l_open_blk(bj, [[rnm, "val", None]], None, __th_1)
    return cons(rnm, __th_2)

# Normalize a list of SSA values to a target arity by truncating or padding trailing slots with `nil`.
def xa_air_l_pad_vals_loop(vns, target_n, st, acc):
    if (target_n <= 0):
        return cons(reverse(acc), st)
    elif pairp(vns):
        return xa_air_l_pad_vals_loop(tail(vns), al_wrap((target_n - 1)), st, cons(head(vns), acc))
    else:
        nr = xa_air_l_emit_nil(st)
        return xa_air_l_pad_vals_loop(None, al_wrap((target_n - 1)), tail(nr), cons(head(nr), acc))

# Map a canonical lowercase type annotation name (e.g. `i64`, `str`, `fn`) to its AIR runtime guard kind.
def xa_air_l_guard_kind_sym(s):
    low = string_downcase(s)
    if (al_equal(low, "i64") or al_equal(low, "fixnum") or al_equal(low, "fix")):
        return "fix"
    elif (al_equal(low, "int") or al_equal(low, "integer")):
        return "int"
    elif (al_equal(low, "num") or al_equal(low, "number")):
        return "number"
    elif (al_equal(low, "str") or al_equal(low, "string")):
        return "string"
    elif (al_equal(low, "sym") or al_equal(low, "symbol")):
        return "symbol"
    elif (al_equal(low, "vec") or al_equal(low, "vector")):
        return "vec"
    elif al_equal(low, "map"):
        return "map"
    elif al_equal(low, "pair"):
        return "pair"
    elif al_equal(low, "list"):
        return "list"
    elif (al_equal(low, "f64") or al_equal(low, "float")):
        return "f64"
    elif al_equal(low, "pid"):
        return "pid"
    elif al_equal(low, "slice"):
        return "slice"
    elif al_equal(low, "strbuf"):
        return "strbuf"
    elif (al_equal(low, "closure") or al_equal(low, "fn") or al_equal(low, "function")):
        return "closure"
    elif (al_equal(low, "f64-vec") or
        al_equal(low, "i64-vec") or
        al_equal(low, "f32-vec") or
        al_equal(low, "i32-vec") or
        al_equal(low, "u8-vec") or
        al_equal(low, "bigint") or
        al_equal(low, "future") or
        al_equal(low, "cell") or
        al_equal(low, "hnode") or
        al_equal(low, "raw-f64-struct") or
        al_equal(low, "raw-i64-struct")):
        return low
    else:
        return None

# Extract an AIR guard kind from a parameter or return type annotation (stripping leading `!` and
# handling compound heads).
def xa_air_l_guard_kind(typ):
    if symbolp(typ):
        s = symbol_to_string(typ)
        if ((al_len(s) > 1) and al_num_eq(al_at(s, 0), 33)):
            return xa_air_l_guard_kind_sym(al_sub(s, 1, al_len(s)))
        else:
            return xa_air_l_guard_kind_sym(s)
    elif stringp(typ):
        return xa_air_l_guard_kind_sym(typ)
    elif (pairp(typ) and al_truthy(xa_air_proper_list_p(typ)) and symbolp(head(typ))):
        hs = string_downcase(symbol_to_string(head(typ)))
        if al_equal(hs, "pair"):
            return "pair"
        elif al_equal(hs, "list"):
            return "list"
        elif (al_equal(hs, "vec") or al_equal(hs, "vector") or al_equal(hs, "!vec")):
            return "vec"
        elif (al_equal(hs, "map") or al_equal(hs, "!map")):
            return "map"
        elif al_equal(hs, "future"):
            return "future"
        else:
            return None
    else:
        return None

# Check whether a parameter name can serve directly as an AIR SSA identifier without alpha-renaming.
def xa_air_l_valid_ssa_nm_p(nm):
    return (
        stringp(nm) and
        (
            al_bool((al_len(nm) > 0)) and
            (
                al_bool((not al_equal(nm, "t"))) and
                (
                    al_bool((not al_equal(nm, "nil"))) and
                    al_bool((not (xa_air_val_ident_str(string_to_symbol(nm)) is None)))
                )
            )
        )
    )

# Synthesize a collision-free `p_<raw>_<idx>` SSA identifier for a parameter whose source name is not
# valid in AIR.
def xa_air_l_fresh_param_name(raw_nm, idx, seen):
    cand = xa_cat4("p_", raw_nm, "_", number_to_string(idx))
    if (al_truthy(xa_air_l_valid_ssa_nm_p(cand)) and (xa_sb_has_p(cand, seen) is None)):
        return cons(cand, al_wrap((idx + 1)))
    else:
        return xa_air_l_fresh_param_name(raw_nm, al_wrap((idx + 1)), seen)

# Extract an Alien source variable name from a symbol (allowing the empty symbol `||`).
def xa_air_l_var_sym_str(x):
    if symbolp(x):
        return symbol_to_string(x)
    else:
        return None

# Parse a single untyped `x` or typed `(x Type)` parameter form into `(name . guard-kind)`.
def xa_air_l_parse_param(p):
    if symbolp(p):
        nm = xa_air_l_var_sym_str(p)
        if (nm is None):
            return xa_air_err("air-lower: invalid parameter name")
        else:
            return xa_air_ok(cons(nm, None))
    elif (pairp(p) and al_truthy(xa_air_proper_list_p(p)) and (xa_list_len(p) >= 2)):
        nm = xa_air_l_var_sym_str(head(p))
        if (nm is None):
            return xa_air_err("air-lower: invalid typed parameter name")
        else:
            return xa_air_ok(cons(nm, xa_air_l_guard_kind(nth(1, p))))
    else:
        return xa_air_err("air-lower: malformed parameter")

# Validate parameter forms in order, rejecting malformed entries and duplicate names.
def xa_air_l_parse_params_collect(ps, seen, raws_rev):
    if (ps is None):
        return xa_air_ok(cons(reverse(raws_rev), seen))
    else:
        pr = xa_air_l_parse_param(head(ps))
        if al_truthy(xa_air_err_p(pr)):
            return pr
        else:
            nm = head(tail(pr))
            gk = tail(tail(pr))
            if al_truthy(xa_sb_has_p(nm, seen)):
                return xa_air_err(("air-lower: duplicate parameter " + nm))
            else:
                return xa_air_l_parse_params_collect(tail(ps), xa_sb_put(nm, True, seen), cons(cons(nm, gk), raws_rev))

# Assign valid AIR SSA identifiers to parsed parameters while preserving their guard kinds and raw source names.
def xa_air_l_finalize_params_loop(raws, seen, idx, pacc, gacc, rnacc):
    if (raws is None):
        return [reverse(pacc), reverse(gacc), reverse(rnacc)]
    else:
        it = head(raws)
        raw_nm = head(it)
        gk = tail(it)
        if al_truthy(xa_air_l_valid_ssa_nm_p(raw_nm)):
            return xa_air_l_finalize_params_loop(tail(raws), seen, idx, cons([raw_nm, "val", None], pacc), cons(gk, gacc), cons(raw_nm, rnacc))
        else:
            fr = xa_air_l_fresh_param_name(raw_nm, idx, seen)
            ssa_nm = head(fr)
            return xa_air_l_finalize_params_loop(tail(raws), xa_sb_put(ssa_nm, True, seen), tail(fr), cons([ssa_nm, "val", None], pacc), cons(gk, gacc), cons(raw_nm, rnacc))

# Parse a parameter list into `(ssa-params guard-kinds raw-names)` ready for entry block construction.
def xa_air_l_parse_params_full(ps):
    cr = xa_air_l_parse_params_collect(ps, {}, None)
    if al_truthy(xa_air_err_p(cr)):
        return cr
    else:
        raws = head(tail(cr))
        seen = tail(tail(cr))
        return xa_air_ok(xa_air_l_finalize_params_loop(raws, seen, 0, None, None, None))

# Parse a parameter list and return only the `(ssa-params . guard-kinds)` projection.
def xa_air_l_parse_params_loop(ps, seen, acc, gacc):
    fr = xa_air_l_parse_params_full(ps)
    if al_truthy(xa_air_err_p(fr)):
        return fr
    else:
        return xa_air_ok(cons(nth(0, tail(fr)), nth(1, tail(fr))))

# Parse a single `!cap` symbol into its capability bitmask, rejecting removed `!pure` and unknown caps.
def xa_air_l_parse_one_cap(sym_2):
    if (not al_truthy(xa_air_l_bang_sym_p(sym_2))):
        return xa_air_err(("air-lower: invalid capability annotation " + str(sym_2)))
    else:
        raw = symbol_to_string(sym_2)
        low = string_downcase(al_sub(raw, 1, al_len(raw)))
        bit = xa_air_cap_bit(low)
        if al_equal(low, "pure"):
            return xa_air_err("air-lower: !pure is removed; functions are pure by default")
        elif al_num_eq(bit, 0):
            return xa_air_err(("air-lower: unknown capability " + raw))
        else:
            return xa_air_ok(bit)

# Combine a list of `!cap` capability symbols into a bitwise-OR capability mask.
def xa_air_l_parse_cap_list(xs, mask):
    if (xs is None):
        return xa_air_ok(mask)
    else:
        cr = xa_air_l_parse_one_cap(head(xs))
        if al_truthy(xa_air_err_p(cr)):
            return cr
        else:
            return xa_air_l_parse_cap_list(tail(xs), (mask | tail(cr)))

# Parse either a single `!cap` annotation or a non-empty list of capability annotations into a bitmask.
def xa_air_l_parse_caps(c0):
    if symbolp(c0):
        return xa_air_l_parse_one_cap(c0)
    elif (pairp(c0) and al_truthy(xa_air_proper_list_p(c0))):
        if (c0 is None):
            return xa_air_err("air-lower: empty capability list")
        else:
            return xa_air_l_parse_cap_list(c0, 0)
    else:
        return xa_air_err("air-lower: malformed capability spec")

# Drop leading `requires`, `ensures`, and `decreases` contract clauses before lowering a function body.
def xa_air_l_strip_contracts(body):
    if (pairp(body) and pairp(tail(body))):
        hn = xa_air_l_head_name(head(body))
        if (al_equal(hn, "requires") or al_equal(hn, "ensures") or al_equal(hn, "decreases")):
            return xa_air_l_strip_contracts(tail(body))
        else:
            return body
    else:
        return body

# Determine the declared return-value count from a return type (`(values ...)` arity or 1).
def xa_air_l_ret_count_from_type(rawret):
    if (pairp(rawret) and
        al_truthy(xa_air_proper_list_p(rawret)) and
        al_truthy(xa_air_l_sym_eq(head(rawret), "values"))):
        return xa_list_len(tail(rawret))
    else:
        return 1

# Map a list of `(values ...)` return types to guard kinds, returning nil when none require runtime checks.
def xa_air_l_ret_guards_list(ts, has_any, acc):
    if (ts is None):
        if al_truthy(has_any):
            return reverse(acc)
        else:
            return None
    else:
        gk = xa_air_l_guard_kind(head(ts))
        return xa_air_l_ret_guards_list(tail(ts), (has_any if al_truthy(has_any) else al_bool((not (gk is None)))), cons(gk, acc))

# Extract per-slot return guard kinds from a scalar or `(values ...)` return type annotation.
def xa_air_l_ret_guards_from_type(rawret):
    if (pairp(rawret) and
        al_truthy(xa_air_proper_list_p(rawret)) and
        al_truthy(xa_air_l_sym_eq(head(rawret), "values"))):
        return xa_air_l_ret_guards_list(tail(rawret), None, None)
    else:
        gk = xa_air_l_guard_kind(rawret)
        if (gk is None):
            return None
        else:
            return [gk]

# Parse a `let`/`let*` binding (`(x e)`, `((x T) e)`, or `(x !T e)`) into `(name rhs-expr)`.
def xa_air_l_let_bind_name(b):
    if (not (pairp(b) and al_truthy(xa_air_proper_list_p(b)))):
        return None
    elif (al_num_eq(xa_list_len(b), 2) and symbolp(head(b))):
        return [symbol_to_string(head(b)), nth(1, b)]
    elif (al_num_eq(xa_list_len(b), 2) and
        pairp(head(b)) and
        al_truthy(xa_air_proper_list_p(head(b))) and
        symbolp(head(head(b)))):
        return [symbol_to_string(head(head(b))), nth(1, b)]
    elif (al_num_eq(xa_list_len(b), 3) and
        symbolp(head(b)) and
        al_truthy(xa_air_l_bang_sym_p(nth(1, b)))):
        return [symbol_to_string(head(b)), nth(2, b)]
    else:
        return None

# Recognize special forms that are lowered structurally rather than called as ordinary functions or `->>` steps.
def xa_air_l_special_form_p(hn):
    return (
        al_equal(hn, "quote") or
        (
            al_equal(hn, "__xa_vec_lit") or
            (
                al_equal(hn, "__xa_uniq") or
                (
                    al_equal(hn, "__xa_while") or
                    (
                        al_equal(hn, "__xa_setq") or
                        (
                            al_equal(hn, "__xa_raw_f64_struct") or
                            (
                                al_equal(hn, "__xa_raw_f64_ref") or
                                (
                                    al_equal(hn, "__xa_raw_i64_struct") or
                                    (
                                        al_equal(hn, "__xa_raw_i64_ref") or
                                        (
                                            al_equal(hn, "__xa_plain_vec_p") or
                                            (
                                                al_equal(hn, "__xa_raw_f64_struct_p") or
                                                (
                                                    al_equal(hn, "__xa_raw_i64_struct_p") or
                                                    (
                                                        al_equal(hn, "__xa_lam_ret") or
                                                        (
                                                            al_equal(hn, "lambda") or
                                                            (
                                                                al_equal(hn, "->>") or
                                                                (
                                                                    al_equal(hn, "progn") or
                                                                    (
                                                                        al_equal(hn, "let") or
                                                                        (
                                                                            al_equal(hn, "let*") or
                                                                            (
                                                                                al_equal(hn, "if") or
                                                                                (
                                                                                    al_equal(hn, "cond") or
                                                                                    (
                                                                                        al_equal(hn, "case") or
                                                                                        (
                                                                                            al_equal(hn, "and") or
                                                                                            (
                                                                                                al_equal(hn, "or") or
                                                                                                (
                                                                                                    al_equal(hn, "values") or
                                                                                                    (
                                                                                                        al_equal(hn, "mv-let") or
                                                                                                        (
                                                                                                            al_equal(hn, "bind") or
                                                                                                            (
                                                                                                                al_equal(hn, "with-arena") or
                                                                                                                (
                                                                                                                    al_equal(hn, "catch-return") or
                                                                                                                    (
                                                                                                                        al_equal(hn, "return-val") or
                                                                                                                        (
                                                                                                                            al_equal(hn, "def") or
                                                                                                                            (
                                                                                                                                al_equal(hn, "def-") or
                                                                                                                                (al_equal(hn, "defun") or (al_equal(hn, "defun-local") or al_equal(hn, "export")))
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

# Push every expression in a list onto the return-count analysis worklist with the same mode and environment.
def xa_air_l_push_all_mode(exprs, mode, env, in_catch, stk):
    if (exprs is None):
        return stk
    else:
        return xa_air_l_push_all_mode(tail(exprs), mode, env, in_catch, cons([mode, head(exprs), env, in_catch], stk))

# Push a sequential body onto the return-count worklist, analyzing only the tail form in `mode` (and
# non-tail forms when inside `catch-return`).
def xa_air_l_push_seq_mode(exprs, mode, env, in_catch, stk):
    if (exprs is None):
        return stk
    elif (tail(exprs) is None):
        return cons([mode, head(exprs), env, in_catch], stk)
    elif al_truthy(in_catch):
        return xa_air_l_push_seq_mode(tail(exprs), mode, env, in_catch, cons([sym("scan-ret"), head(exprs), env, True], stk))
    else:
        return xa_air_l_push_seq_mode(tail(exprs), mode, env, in_catch, stk)

# Add all names bound by a `let` binding list into a lexical shadowing set.
def xa_air_l_bind_let_names(bs, env):
    if (bs is None):
        return env
    else:
        bn = xa_air_l_let_bind_name(head(bs))
        if (bn is None):
            return xa_air_l_bind_let_names(tail(bs), env)
        else:
            return xa_air_l_bind_let_names(tail(bs), xa_sb_put(head(bn), True, env))

# Add a list of symbol names (e.g. `mv-let`/`bind` targets) into a lexical shadowing set.
def xa_air_l_bind_sym_names(vs, env):
    if (vs is None):
        return env
    else:
        nm = xa_air_l_var_sym_str(head(vs))
        if (nm is None):
            return xa_air_l_bind_sym_names(tail(vs), env)
        else:
            return xa_air_l_bind_sym_names(tail(vs), xa_sb_put(nm, True, env))

# Walk `let`/`let*` bindings for return-count inference, scanning RHS forms inside `catch-return` and
# updating sequential shadowing.
def xa_air_l_push_let_binds(bs, seq_p, mode_rhs, env, in_catch, stk):
    if (bs is None):
        return cons(env, stk)
    else:
        bn = xa_air_l_let_bind_name(head(bs))
        s1 = (
            cons([sym("scan-ret"), nth(1, bn), env, True], stk)
            if (al_truthy(in_catch) and (not (bn is None)))
            else stk
        )
        nenv = (xa_sb_put(head(bn), True, env) if (al_truthy(seq_p) and (not (bn is None))) else env)
        return xa_air_l_push_let_binds(tail(bs), seq_p, mode_rhs, nenv, in_catch, s1)

# Push `cond` test and body expressions onto the return-count inference worklist.
def xa_air_l_push_cond_clauses(cls, mode, env, in_catch, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)))):
            return xa_air_l_push_cond_clauses(tail(cls), mode, env, in_catch, stk)
        else:
            tst = head(cl)
            cbdy = tail(cl)
            if (cbdy is None):
                return xa_air_l_push_cond_clauses(tail(cls), mode, env, in_catch, cons([mode, tst, env, in_catch], stk))
            else:
                __th_1 = (cons([sym("scan-ret"), tst, env, True], stk) if al_truthy(in_catch) else stk)
                __th_2 = xa_air_l_push_seq_mode(cbdy, mode, env, in_catch, __th_1)
                return xa_air_l_push_cond_clauses(tail(cls), mode, env, in_catch, __th_2)

# Push `case` clause bodies onto the return-count worklist and track whether any clause has an empty body.
def xa_air_l_push_case_clauses(cls, mode, env, in_catch, stk, has_empty):
    if (cls is None):
        return cons(has_empty, stk)
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)))):
            return xa_air_l_push_case_clauses(tail(cls), mode, env, in_catch, stk, has_empty)
        else:
            cbdy = tail(cl)
            if (cbdy is None):
                return xa_air_l_push_case_clauses(tail(cls), mode, env, in_catch, stk, True)
            else:
                return xa_air_l_push_case_clauses(tail(cls), mode, env, in_catch, xa_air_l_push_seq_mode(cbdy, mode, env, in_catch, stk), has_empty)

# Inside `catch-return`, queue non-final `->>` step arguments for `return-val` scanning.
def xa_air_l_push_thread_nonlast(steps, env, stk):
    if ((steps is None) or (tail(steps) is None)):
        return stk
    else:
        s = head(steps)
        s1 = (
            xa_air_l_push_all_mode(tail(s), sym("scan-ret"), env, True, stk)
            if (pairp(s) and al_truthy(xa_air_proper_list_p(s)))
            else stk
        )
        return xa_air_l_push_thread_nonlast(tail(steps), env, s1)

# A negative inferred count describes a function whose actual result arity
# follows its tail callee. Its AIR signature reserves up to eight value lanes.
def xa_air_l_retcnt_capacity(rc):
    if (rc < 0):
        return 8
    else:
        return rc

# Query either the scalar arities used during the module fixpoint or a read-only signature table view.
# The latter avoids projecting the whole module before inferring each lambda or return-val expression.
# local
def xa_air_l_retcnt_get(name, arities):
    if pairp(arities):
        return nth(1, xa_sb_get_val(name, head(arities)))
    else:
        return xa_sb_get_val(name, arities)

# Test membership independently of the result count, preserving catch-return's unknown-callee rules.
# local
def xa_air_l_retcnt_has_p(name, arities):
    return xa_sb_has_p(name, (head(arities) if pairp(arities) else arities))

# Look up the inferred return-value count of a call target, returning -1 for dynamic/higher-order callees.
def xa_air_l_infer_call_retcnt(hn, env, fn_ret_map):
    alias_p = (xa_bi_alias_p(hn) if (not (hn is None)) else None)
    name = (xa_bi_name(hn) if al_truthy(alias_p) else hn)
    lexical_p = (
        (xa_sb_has_p(name, env) if (not (name is None)) else None)
        if (not al_truthy(alias_p))
        else None
    )
    rc = (
        None
        if (al_truthy(alias_p) or al_truthy(lexical_p) or (name is None))
        else xa_air_l_retcnt_get(name, fn_ret_map)
    )
    if (not (rc is None)):
        return rc
    elif ((not al_truthy(lexical_p)) and al_equal(name, "ffi-f64-dot-norm-ptr")):
        return 2
    elif ((name is None) or al_truthy(lexical_p) or al_equal(name, "funcall") or al_equal(name, "apply")):
        return -1
    else:
        return 1

# Infer the return-value count of a call with arguments, resolving unshadowed known-fn/builtin `funcall`/`apply` targets.
def xa_air_l_infer_call_retcnt_args(hn, args, env, fn_ret_map):
    alias_p = (xa_bi_alias_p(hn) if (not (hn is None)) else None)
    name = (xa_bi_name(hn) if al_truthy(alias_p) else hn)
    lexical_p = (
        (xa_sb_has_p(name, env) if (not (name is None)) else None)
        if (not al_truthy(alias_p))
        else None
    )
    rc = (
        None
        if (al_truthy(alias_p) or al_truthy(lexical_p) or (name is None))
        else xa_air_l_retcnt_get(name, fn_ret_map)
    )
    if (not (rc is None)):
        return rc
    elif ((not al_truthy(lexical_p)) and al_equal(name, "ffi-f64-dot-norm-ptr")):
        return 2
    elif ((not al_truthy(lexical_p)) and (al_equal(name, "funcall") or al_equal(name, "apply"))):
        if (pairp(args) and
            symbolp(head(args)) and
            (not (head(args) is None)) and
            (not al_eq(head(args), True))):
            tnm = symbol_to_string(head(args))
            t_alias = xa_bi_alias_p(tnm)
            t_base = (xa_bi_name(tnm) if al_truthy(t_alias) else tnm)
            if (al_equal(t_base, "funcall") or al_equal(t_base, "apply")):
                return -1
            elif ((not al_truthy(t_alias)) and al_truthy(xa_sb_has_p(t_base, env))):
                return -1
            elif ((not al_truthy(t_alias)) and al_truthy(xa_air_l_retcnt_has_p(t_base, fn_ret_map))):
                return xa_air_l_retcnt_get(t_base, fn_ret_map)
            elif al_equal(t_base, "ffi-f64-dot-norm-ptr"):
                return 2
            elif al_truthy(xa_air_l_builtin_sym_p(t_base)):
                return 1
            else:
                return -1
        else:
            return -1
    elif ((name is None) or al_truthy(lexical_p)):
        return -1
    else:
        return 1

# Worklist-driven analyzer inferring a function body's return arity (1, N, or -1 for callee-forwarded
# dynamic arity).
def xa_air_l_infer_retcnt_loop(stk, fn_ret_map, has_mv, max_cnt):
    if (stk is None):
        if al_truthy(has_mv):
            return max_cnt
        else:
            return 1
    else:
        it = head(stk)
        rem = tail(stk)
        mode = nth(0, it)
        e = nth(1, it)
        env = nth(2, it)
        in_catch = nth(3, it)
        if (not pairp(e)):
            nc = (1 if (al_eq(mode, sym("tail")) and (max_cnt < 1)) else max_cnt)
            return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, nc)
        elif (not al_truthy(xa_air_proper_list_p(e))):
            return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
        elif (not symbolp(head(e))):
            if (al_eq(mode, sym("tail")) or al_truthy(in_catch)):
                return -1
            else:
                return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
        else:
            hn = symbol_to_string(head(e))
            args = tail(e)
            if (al_equal(hn, "quote") or al_equal(hn, "lambda") or al_equal(hn, "__xa_vec_lit")):
                nc = (1 if (al_eq(mode, sym("tail")) and (max_cnt < 1)) else max_cnt)
                return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, nc)
            elif (al_equal(hn, "__xa_while") or
                al_equal(hn, "__xa_raw_f64_struct") or
                al_equal(hn, "__xa_raw_f64_ref") or
                al_equal(hn, "__xa_raw_i64_struct") or
                al_equal(hn, "__xa_raw_i64_ref") or
                al_equal(hn, "__xa_plain_vec_p") or
                al_equal(hn, "__xa_raw_f64_struct_p") or
                al_equal(hn, "__xa_raw_i64_struct_p") or
                al_equal(hn, "__xa_lam_ret")):
                s1 = (xa_air_l_push_all_mode(args, sym("scan-ret"), env, True, rem) if al_truthy(in_catch) else rem)
                nc = (1 if (al_eq(mode, sym("tail")) and (max_cnt < 1)) else max_cnt)
                return xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, nc)
            elif al_equal(hn, "__xa_setq"):
                s1 = (
                    cons([sym("scan-ret"), nth(1, args), env, True], rem)
                    if (al_truthy(in_catch) and pairp(tail(args)))
                    else rem
                )
                nc = (1 if (al_eq(mode, sym("tail")) and (max_cnt < 1)) else max_cnt)
                return xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, nc)
            elif al_equal(hn, "__xa_uniq"):
                if pairp(tail(args)):
                    return xa_air_l_infer_retcnt_loop(cons([mode, nth(1, args), env, in_catch], rem), fn_ret_map, has_mv, max_cnt)
                else:
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
            elif al_equal(hn, "values"):
                s1 = (xa_air_l_push_all_mode(args, sym("scan-ret"), env, True, rem) if al_truthy(in_catch) else rem)
                if al_eq(mode, sym("tail")):
                    nv = xa_list_len(args)
                    return xa_air_l_infer_retcnt_loop(s1, fn_ret_map, True, (nv if (nv > max_cnt) else max_cnt))
                else:
                    return xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, max_cnt)
            elif (al_equal(hn, "progn") or al_equal(hn, "with-arena")):
                if (args is None):
                    nc = (1 if (al_eq(mode, sym("tail")) and (max_cnt < 1)) else max_cnt)
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, nc)
                else:
                    return xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(args, mode, env, in_catch, rem), fn_ret_map, has_mv, max_cnt)
            elif al_equal(hn, "catch-return"):
                if al_eq(mode, sym("scan-ret")):
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                elif (args is None):
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, (1 if (max_cnt < 1) else max_cnt))
                else:
                    return xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(args, sym("tail"), env, True, rem), fn_ret_map, has_mv, max_cnt)
            elif al_equal(hn, "return-val"):
                if al_truthy(in_catch):
                    if pairp(args):
                        return xa_air_l_infer_retcnt_loop(cons([sym("tail"), head(args), env, True], rem), fn_ret_map, has_mv, max_cnt)
                    else:
                        return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, (1 if (max_cnt < 1) else max_cnt))
                else:
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                if ((args is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                else:
                    seq_p = al_equal(hn, "let*")
                    pr = xa_air_l_push_let_binds(head(args), seq_p, sym("scan-ret"), env, in_catch, rem)
                    nenv = (head(pr) if al_truthy(seq_p) else xa_air_l_bind_let_names(head(args), env))
                    s1 = tail(pr)
                    bdy = tail(args)
                    if (bdy is None):
                        nc = (1 if (al_eq(mode, sym("tail")) and (max_cnt < 1)) else max_cnt)
                        return xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, nc)
                    else:
                        return xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(bdy, mode, nenv, in_catch, s1), fn_ret_map, has_mv, max_cnt)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if ((args is None) or (tail(args) is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                else:
                    vars = head(args)
                    prod = nth(1, args)
                    bdy = tail(tail(args))
                    nenv = xa_air_l_bind_sym_names(vars, env)
                    s1 = (cons([sym("scan-ret"), prod, env, True], rem) if al_truthy(in_catch) else rem)
                    if (bdy is None):
                        nc = (1 if (al_eq(mode, sym("tail")) and (max_cnt < 1)) else max_cnt)
                        return xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, nc)
                    else:
                        return xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(bdy, mode, nenv, in_catch, s1), fn_ret_map, has_mv, max_cnt)
            elif al_equal(hn, "if"):
                if (tail(args) is None):
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                else:
                    s1 = (cons([sym("scan-ret"), nth(0, args), env, True], rem) if al_truthy(in_catch) else rem)
                    s2 = cons([mode, nth(1, args), env, in_catch], s1)
                    has_els = pairp(tail(tail(args)))
                    s3 = (cons([mode, nth(2, args), env, in_catch], s2) if al_truthy(has_els) else s2)
                    nc = (1 if ((not al_truthy(has_els)) and al_eq(mode, sym("tail")) and (max_cnt < 1)) else max_cnt)
                    return xa_air_l_infer_retcnt_loop(s3, fn_ret_map, has_mv, nc)
            elif al_equal(hn, "cond"):
                if (args is None):
                    nc = (1 if (al_eq(mode, sym("tail")) and (max_cnt < 1)) else max_cnt)
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, nc)
                else:
                    return xa_air_l_infer_retcnt_loop(xa_air_l_push_cond_clauses(args, mode, env, in_catch, rem), fn_ret_map, has_mv, max_cnt)
            elif al_equal(hn, "case"):
                if (args is None):
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                else:
                    s1 = (cons([sym("scan-ret"), head(args), env, True], rem) if al_truthy(in_catch) else rem)
                    cr = xa_air_l_push_case_clauses(tail(args), mode, env, in_catch, s1, None)
                    nc = (
                        1
                        if (((tail(args) is None) or al_truthy(head(cr))) and al_eq(mode, sym("tail")) and (max_cnt < 1))
                        else max_cnt
                    )
                    return xa_air_l_infer_retcnt_loop(tail(cr), fn_ret_map, has_mv, nc)
            elif (al_equal(hn, "and") or al_equal(hn, "or")):
                if (args is None):
                    nc = (1 if (al_eq(mode, sym("tail")) and (max_cnt < 1)) else max_cnt)
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, nc)
                else:
                    return xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(args, mode, env, in_catch, rem), fn_ret_map, has_mv, max_cnt)
            elif (al_equal(hn, "->>") and al_truthy(in_catch) and pairp(tail(args))):
                return -1
            elif al_equal(hn, "->>"):
                if (args is None):
                    return xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                else:
                    init = head(args)
                    steps = tail(args)
                    if (steps is None):
                        return xa_air_l_infer_retcnt_loop(cons([mode, init, env, in_catch], rem), fn_ret_map, has_mv, max_cnt)
                    else:
                        s1 = (cons([sym("scan-ret"), init, env, True], rem) if al_truthy(in_catch) else rem)
                        s2 = (xa_air_l_push_thread_nonlast(steps, env, s1) if al_truthy(in_catch) else s1)
                        ls = head(reverse(steps))
                        s3 = (
                            xa_air_l_push_all_mode(tail(ls), sym("scan-ret"), env, True, s2)
                            if (al_truthy(in_catch) and pairp(ls) and al_truthy(xa_air_proper_list_p(ls)))
                            else s2
                        )
                        lhn = (symbol_to_string(ls) if symbolp(ls) else (symbol_to_string(head(ls)) if (pairp(ls) and al_truthy(xa_air_proper_list_p(ls)) and symbolp(head(ls))) else None))
                        if (not al_eq(mode, sym("tail"))):
                            return xa_air_l_infer_retcnt_loop(s3, fn_ret_map, has_mv, max_cnt)
                        else:
                            rc = xa_air_l_infer_call_retcnt(lhn, env, fn_ret_map)
                            if (rc < 0):
                                return -1
                            elif al_num_eq(rc, 1):
                                return xa_air_l_infer_retcnt_loop(s3, fn_ret_map, has_mv, (1 if (max_cnt < 1) else max_cnt))
                            else:
                                return xa_air_l_infer_retcnt_loop(s3, fn_ret_map, True, (rc if (rc > max_cnt) else max_cnt))
            else:
                s1 = (xa_air_l_push_all_mode(args, sym("scan-ret"), env, True, rem) if al_truthy(in_catch) else rem)
                rc = xa_air_l_infer_call_retcnt_args(hn, args, env, fn_ret_map)
                bn = (xa_bi_name(hn) if al_truthy(xa_bi_alias_p(hn)) else hn)
                if (al_truthy(in_catch) and
                    ((rc < 0) or
                        al_truthy(xa_air_l_retcnt_has_p(hn, fn_ret_map)) or
                        al_equal(bn, "funcall") or
                        al_equal(bn, "apply"))):
                    return -1
                elif (not al_eq(mode, sym("tail"))):
                    return xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, max_cnt)
                elif (rc < 0):
                    return -1
                elif al_num_eq(rc, 1):
                    return xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, (1 if (max_cnt < 1) else max_cnt))
                else:
                    return xa_air_l_infer_retcnt_loop(s1, fn_ret_map, True, (rc if (rc > max_cnt) else max_cnt))

# Seed a lexical shadowing set with parameter names from either string names or `(name ...)` descriptors.
def xa_air_l_seed_param_names_set(params, m):
    if (params is None):
        return m
    else:
        it = head(params)
        return xa_air_l_seed_param_names_set(tail(params), xa_sb_put((it if stringp(it) else nth(0, it)), True, m))

# Infer the return-value arity of a single expression in tail position.
def xa_air_l_infer_expr_retcnt(expr, env, fn_ret_map):
    return xa_air_l_infer_retcnt_loop([[sym("tail"), expr, env, None]], fn_ret_map, None, 0)

# Infer the return-value arity of a function or lambda from its tail body expression and parameter shadowing set.
def xa_air_l_infer_fn_retcnt(body, params, fn_ret_map):
    last_b = head(reverse(body))
    env0 = xa_air_l_seed_param_names_set(params, {})
    return xa_air_l_infer_expr_retcnt(last_b, env0, fn_ret_map)

# Initialize the function return-count map from parsed top-level definition records.
def xa_air_l_fnsigs_to_retmap_defs(defs, m):
    if (defs is None):
        return m
    else:
        d = head(defs)
        return xa_air_l_fnsigs_to_retmap_defs(tail(defs), xa_sb_put(nth(0, d), nth(2, d), m))

# The prefilter must admit every call the fixed-point pass could widen.
def xa_air_l_call_can_mv_p(hn, env, mv_set, fn_ret_map):
    return (
        True
        if (not al_num_eq(xa_air_l_infer_call_retcnt(hn, env, fn_ret_map), 1))
        else (
            (xa_sb_has_p(hn, mv_set) if (not al_truthy(xa_bi_alias_p(hn))) else None)
            if (not (hn is None))
            else None
        )
    )

# Prefilter helper checking whether a call (including `funcall`/`apply` of a candidate callee) may yield multiple values.
def xa_air_l_call_can_mv_p_args(hn, args, env, mv_set, fn_ret_map):
    return (
        True
        if (not al_num_eq(xa_air_l_infer_call_retcnt_args(hn, args, env, fn_ret_map), 1))
        else al_or(
            (
                (xa_sb_has_p(hn, mv_set) if (not al_truthy(xa_bi_alias_p(hn))) else None)
                if (not (hn is None))
                else None
            ),
            lambda: (
                lambda bn:
                    (
                        (
                            (
                                (
                                    lambda tnm:
                                        (xa_sb_has_p(tnm, mv_set) if (not al_truthy(xa_bi_alias_p(tnm))) else None)
                                )(symbol_to_string(head(args)))
                                if symbolp(head(args))
                                else None
                            )
                            if pairp(args)
                            else None
                        )
                        if (al_equal(bn, "funcall") or al_equal(bn, "apply"))
                        else None
                    )
            )((xa_bi_name(hn) if ((not (hn is None)) and al_truthy(xa_bi_alias_p(hn))) else hn))
        )
    )

# Fast prefilter worklist checking whether an expression can return multiple values or forward a dynamic
# multi-value tail call.
def xa_air_l_expr_can_mv_loop(stk, mv_set, fn_ret_map):
    if (stk is None):
        return None
    else:
        it = head(stk)
        rem = tail(stk)
        mode = nth(0, it)
        e = nth(1, it)
        env = nth(2, it)
        in_catch = nth(3, it)
        if ((not pairp(e)) or (not al_truthy(xa_air_proper_list_p(e)))):
            return xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
        elif (not symbolp(head(e))):
            return (
                True
                if al_eq(mode, sym("tail"))
                else (in_catch if al_truthy(in_catch) else xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map))
            )
        else:
            hn = symbol_to_string(head(e))
            args = tail(e)
            if (al_equal(hn, "quote") or al_equal(hn, "lambda") or al_equal(hn, "__xa_vec_lit")):
                return xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
            elif (al_equal(hn, "__xa_while") or
                al_equal(hn, "__xa_raw_f64_struct") or
                al_equal(hn, "__xa_raw_f64_ref") or
                al_equal(hn, "__xa_raw_i64_struct") or
                al_equal(hn, "__xa_raw_i64_ref") or
                al_equal(hn, "__xa_plain_vec_p") or
                al_equal(hn, "__xa_raw_f64_struct_p") or
                al_equal(hn, "__xa_raw_i64_struct_p") or
                al_equal(hn, "__xa_lam_ret")):
                return xa_air_l_expr_can_mv_loop((xa_air_l_push_all_mode(args, sym("scan-ret"), env, True, rem) if al_truthy(in_catch) else rem), mv_set, fn_ret_map)
            elif al_equal(hn, "__xa_setq"):
                return xa_air_l_expr_can_mv_loop((
                    cons([sym("scan-ret"), nth(1, args), env, True], rem)
                    if (al_truthy(in_catch) and pairp(tail(args)))
                    else rem
                ), mv_set, fn_ret_map)
            elif al_equal(hn, "__xa_uniq"):
                return xa_air_l_expr_can_mv_loop((cons([mode, nth(1, args), env, in_catch], rem) if pairp(tail(args)) else rem), mv_set, fn_ret_map)
            elif al_equal(hn, "values"):
                if (al_eq(mode, sym("tail")) and (not al_num_eq(xa_list_len(args), 1))):
                    return True
                else:
                    return xa_air_l_expr_can_mv_loop((xa_air_l_push_all_mode(args, sym("scan-ret"), env, True, rem) if al_truthy(in_catch) else rem), mv_set, fn_ret_map)
            elif (al_equal(hn, "progn") or
                al_equal(hn, "with-arena") or
                al_equal(hn, "and") or
                al_equal(hn, "or")):
                return xa_air_l_expr_can_mv_loop((rem if (args is None) else xa_air_l_push_seq_mode(args, mode, env, in_catch, rem)), mv_set, fn_ret_map)
            elif al_equal(hn, "catch-return"):
                if (al_eq(mode, sym("scan-ret")) or (args is None)):
                    return xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                else:
                    return xa_air_l_expr_can_mv_loop(xa_air_l_push_seq_mode(args, sym("tail"), env, True, rem), mv_set, fn_ret_map)
            elif al_equal(hn, "return-val"):
                return xa_air_l_expr_can_mv_loop((
                    cons([sym("tail"), head(args), env, True], rem)
                    if (al_truthy(in_catch) and pairp(args))
                    else rem
                ), mv_set, fn_ret_map)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                if ((args is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                else:
                    seq_p = al_equal(hn, "let*")
                    pr = xa_air_l_push_let_binds(head(args), seq_p, sym("scan-ret"), env, in_catch, rem)
                    nenv = (head(pr) if al_truthy(seq_p) else xa_air_l_bind_let_names(head(args), env))
                    s1 = tail(pr)
                    bdy = tail(args)
                    return xa_air_l_expr_can_mv_loop((s1 if (bdy is None) else xa_air_l_push_seq_mode(bdy, mode, nenv, in_catch, s1)), mv_set, fn_ret_map)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if ((args is None) or (tail(args) is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                else:
                    nenv = xa_air_l_bind_sym_names(head(args), env)
                    s1 = (cons([sym("scan-ret"), nth(1, args), env, True], rem) if al_truthy(in_catch) else rem)
                    bdy = tail(tail(args))
                    return xa_air_l_expr_can_mv_loop((s1 if (bdy is None) else xa_air_l_push_seq_mode(bdy, mode, nenv, in_catch, s1)), mv_set, fn_ret_map)
            elif al_equal(hn, "if"):
                if (tail(args) is None):
                    return xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                else:
                    s1 = (cons([sym("scan-ret"), nth(0, args), env, True], rem) if al_truthy(in_catch) else rem)
                    s2 = cons([mode, nth(1, args), env, in_catch], s1)
                    s3 = (cons([mode, nth(2, args), env, in_catch], s2) if pairp(tail(tail(args))) else s2)
                    return xa_air_l_expr_can_mv_loop(s3, mv_set, fn_ret_map)
            elif al_equal(hn, "cond"):
                return xa_air_l_expr_can_mv_loop((rem if (args is None) else xa_air_l_push_cond_clauses(args, mode, env, in_catch, rem)), mv_set, fn_ret_map)
            elif al_equal(hn, "case"):
                if (args is None):
                    return xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                else:
                    s1 = (cons([sym("scan-ret"), head(args), env, True], rem) if al_truthy(in_catch) else rem)
                    cr = xa_air_l_push_case_clauses(tail(args), mode, env, in_catch, s1, None)
                    return xa_air_l_expr_can_mv_loop(tail(cr), mv_set, fn_ret_map)
            elif al_equal(hn, "->>"):
                if (args is None):
                    return xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                elif (tail(args) is None):
                    return xa_air_l_expr_can_mv_loop(cons([mode, head(args), env, in_catch], rem), mv_set, fn_ret_map)
                elif al_truthy(in_catch):
                    return True
                elif al_eq(mode, sym("tail")):
                    step = head(reverse(tail(args)))
                    head_2 = (head(step) if pairp(step) else step)
                    lhn = (symbol_to_string(head_2) if symbolp(head_2) else None)
                    return al_or(
                        xa_air_l_call_can_mv_p(lhn, env, mv_set, fn_ret_map),
                        lambda: xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                    )
                else:
                    return xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
            else:
                bn = (xa_bi_name(hn) if al_truthy(xa_bi_alias_p(hn)) else hn)
                return al_or(
                    (
                        xa_air_l_call_can_mv_p_args(hn, args, env, mv_set, fn_ret_map)
                        if al_truthy((in_catch if al_truthy(in_catch) else al_eq(mode, sym("tail"))))
                        else None
                    ),
                    lambda: al_or(
                        (
                            al_or(xa_sb_has_p(hn, fn_ret_map), lambda: (al_equal(bn, "funcall") or al_equal(bn, "apply")))
                            if al_truthy(in_catch)
                            else None
                        ),
                        lambda: xa_air_l_expr_can_mv_loop((xa_air_l_push_all_mode(args, sym("scan-ret"), env, True, rem) if al_truthy(in_catch) else rem), mv_set, fn_ret_map)
                    )
                )

# Collect top-level functions lacking explicit return annotations as candidates for multi-value arity widening.
def xa_air_l_build_mv_cand_set(defs, acc):
    if (defs is None):
        return acc
    else:
        d = head(defs)
        return xa_air_l_build_mv_cand_set(tail(defs), (acc if (al_truthy(nth(5, d)) or al_truthy(nth(8, d))) else xa_sb_put(nth(0, d), True, acc)))

# Filter unannotated definitions down to those whose bodies can potentially return multiple values.
def xa_air_l_filter_mv_defs(defs, mv_set, fn_ret_map, acc):
    if (defs is None):
        return reverse(acc)
    else:
        d = head(defs)
        is_main = nth(5, d)
        has_ret = nth(8, d)
        if (al_truthy(is_main) or al_truthy(has_ret)):
            return xa_air_l_filter_mv_defs(tail(defs), mv_set, fn_ret_map, acc)
        else:
            last_b = head(reverse(nth(4, d)))
            env0 = xa_air_l_seed_param_names_set(nth(9, d), {})
            keep = xa_air_l_expr_can_mv_loop([[sym("tail"), last_b, env0, None]], mv_set, fn_ret_map)
            return xa_air_l_filter_mv_defs(tail(defs), mv_set, fn_ret_map, (cons(d, acc) if al_truthy(keep) else acc))

# Run one fixpoint pass updating inferred return counts across candidate multi-value definitions.
def xa_air_l_retcnt_fp_pass(defs, fn_ret_map, changed):
    if (defs is None):
        return cons(fn_ret_map, changed)
    else:
        d = head(defs)
        fname = nth(0, d)
        params = nth(9, d)
        body = nth(4, d)
        is_main = nth(5, d)
        has_ret = nth(8, d)
        if (al_truthy(is_main) or al_truthy(has_ret)):
            return xa_air_l_retcnt_fp_pass(tail(defs), fn_ret_map, changed)
        else:
            old_rc = xa_sb_get_val(fname, fn_ret_map)
            new_rc = xa_air_l_infer_fn_retcnt(body, params, fn_ret_map)
            if al_num_eq(old_rc, new_rc):
                return xa_air_l_retcnt_fp_pass(tail(defs), fn_ret_map, changed)
            else:
                return xa_air_l_retcnt_fp_pass(tail(defs), xa_sb_put(fname, new_rc, fn_ret_map), True)

# Iterate return-count inference until fixpoint or the iteration bound is reached.
def xa_air_l_retcnt_fp_loop(defs, fn_ret_map, iters):
    if (iters <= 0):
        return fn_ret_map
    else:
        res = xa_air_l_retcnt_fp_pass(defs, fn_ret_map, None)
        if (tail(res) is None):
            return head(res)
        else:
            return xa_air_l_retcnt_fp_loop(defs, head(res), al_wrap((iters - 1)))

# Write converged return counts back into parsed definition records and the module signature table; a sig's fifth
# element marks callees that return exactly `rc` values on every path (see `xa-air-l-exact-mv-loop`).
def xa_air_l_apply_retcnt_defs(defs, fn_ret_map, exact_m, fn_sigs, acc):
    if (defs is None):
        return [fn_sigs, reverse(acc)]
    else:
        d = head(defs)
        fname = nth(0, d)
        params = nth(1, d)
        rc = xa_sb_get_val(fname, fn_ret_map)
        caps = nth(3, d)
        fbip = (nth(10, d) if (xa_list_len(d) > 10) else None)
        nd = xa_append_fast(
            [fname, params, rc, caps, nth(4, d), nth(5, d), nth(6, d), nth(7, d), nth(8, d), nth(9, d), fbip],
            xa_air_l_def_tail(d, 11)
        )
        nsigs = xa_sb_put(fname, [xa_list_len(params), rc, caps, nth(7, d), xa_sb_get_val(fname, exact_m)], fn_sigs)
        return xa_air_l_apply_retcnt_defs(tail(defs), fn_ret_map, exact_m, nsigs, cons(nd, acc))

# Optional trailing fields of a def record from index `k` on (`kst` at 11, struct guard info at 12), or nil.
def xa_air_l_def_tail(d, k):
    if (d is None):
        return None
    elif (k <= 0):
        return d
    else:
        return xa_air_l_def_tail(tail(d), al_wrap((k - 1)))

# Parse a top-level `def`/`defun` form into a normalized definition record with params, return guards,
# caps, and stripped body.
def xa_air_l_parse_def(form):
    if ((not al_truthy(xa_air_proper_list_p(form))) or (xa_list_len(form) < 4)):
        return xa_air_err("air-lower: malformed def form")
    else:
        fname = xa_air_ident_str(nth(1, form))
        pforms = nth(2, form)
        rest = tail(tail(tail(form)))
        if (fname is None):
            return xa_air_err("air-lower: def name must be non-empty symbol")
        elif (not al_truthy(xa_air_proper_list_p(pforms))):
            return xa_air_err("air-lower: def params must be proper list")
        else:
            pr = xa_air_l_parse_params_full(pforms)
            if al_truthy(xa_air_err_p(pr)):
                return pr
            else:
                pinfo = tail(pr)
                params = nth(0, pinfo)
                pguards = nth(1, pinfo)
                raw_pnames = nth(2, pinfo)
                has_ret = (
                    (pairp(tail(rest)) if al_truthy(xa_air_l_sym_eq(head(rest), "->")) else None)
                    if pairp(rest)
                    else None
                )
                rawret = (nth(1, rest) if al_truthy(has_ret) else None)
                after_ret = (tail(tail(rest)) if al_truthy(has_ret) else rest)
                has_cap = (
                    (
                        al_or(
                            xa_air_l_bang_sym_p(head(after_ret)),
                            lambda: (xa_air_l_bang_sym_p(head(head(after_ret))) if pairp(head(after_ret)) else None)
                        )
                        if pairp(tail(after_ret))
                        else None
                    )
                    if pairp(after_ret)
                    else None
                )
                cr = (xa_air_l_parse_caps(head(after_ret)) if al_truthy(has_cap) else xa_air_ok(0))
                body0 = (tail(after_ret) if al_truthy(has_cap) else after_ret)
                body = xa_air_l_strip_contracts(body0)
                if al_truthy(xa_air_err_p(cr)):
                    return cr
                elif (xa_list_len(params) > 1030):
                    return xa_air_err(("air-lower: Too many function parameters (max 1030) in " + fname))
                elif (body is None):
                    return xa_air_err(("air-lower: empty body in " + fname))
                else:
                    retcnt = (xa_air_l_ret_count_from_type(rawret) if al_truthy(has_ret) else 1)
                    rguards = (xa_air_l_ret_guards_from_type(rawret) if al_truthy(has_ret) else None)
                    if (retcnt > 8):
                        return xa_air_err("values: more than 8 return values not supported")
                    else:
                        return xa_air_ok([fname, params, retcnt, tail(cr), body, None, pguards, rguards, has_ret, raw_pnames])

# Run the multi-value prefilter and fixpoint return-arity inference across all module definitions, then find the
# exact multi-value functions. Imported signatures (`sigs0` entries no local def overrides, e.g. XAO externs whose
# dynamic -1 count is unknown) seed the map so a local tail call to them widens the caller exactly as a funcall does.
def xa_air_l_resolve_retcnts(defs0, sigs0):
    rm0 = xa_air_l_fnsigs_to_retmap_defs(defs0, xa_air_l_fnsigs_to_retmap(sigs0))
    mv_set = xa_air_l_build_mv_cand_set(defs0, {})
    mv_defs = xa_air_l_filter_mv_defs(defs0, mv_set, rm0, None)
    rm1 = (
        rm0
        if (mv_defs is None)
        else xa_air_l_retcnt_fp_loop(mv_defs, rm0, al_wrap((xa_list_len(mv_defs) + 2)))
    )
    ex0 = xa_air_l_exact_cands(mv_defs, rm1, {})
    ex1 = (
        ex0
        if al_num_eq(al_len(ex0), 0)
        else xa_air_l_exact_fp_loop(mv_defs, rm1, sigs0, ex0, al_wrap((xa_list_len(mv_defs) + 2)))
    )
    return xa_air_l_apply_retcnt_defs(defs0, rm1, ex1, sigs0, None)

# Tail-position worklist: t when every path returns exactly `n` values (non-call tails pad to `n`; tail calls must hit an
# exact local function of count `n`); nil for other user/imported, closure, funcall/apply, `->>` or catch tails.
def xa_air_l_exact_mv_loop(stk, n, fn_ret_map, sigs, exact_m):
    if (stk is None):
        return True
    else:
        it = head(stk)
        rem = tail(stk)
        e = nth(1, it)
        env = nth(2, it)
        if (not pairp(e)):
            return xa_air_l_exact_mv_loop(rem, n, fn_ret_map, sigs, exact_m)
        elif ((not al_truthy(xa_air_proper_list_p(e))) or (not symbolp(head(e)))):
            return None
        else:
            hn = symbol_to_string(head(e))
            args = tail(e)
            if (al_equal(hn, "quote") or
                al_equal(hn, "lambda") or
                al_equal(hn, "values") or
                al_equal(hn, "__xa_vec_lit") or
                al_equal(hn, "__xa_while") or
                al_equal(hn, "__xa_setq") or
                al_equal(hn, "__xa_raw_f64_struct") or
                al_equal(hn, "__xa_raw_f64_ref") or
                al_equal(hn, "__xa_raw_i64_struct") or
                al_equal(hn, "__xa_raw_i64_ref") or
                al_equal(hn, "__xa_plain_vec_p") or
                al_equal(hn, "__xa_raw_f64_struct_p") or
                al_equal(hn, "__xa_raw_i64_struct_p") or
                al_equal(hn, "__xa_lam_ret")):
                return xa_air_l_exact_mv_loop(rem, n, fn_ret_map, sigs, exact_m)
            elif al_equal(hn, "__xa_uniq"):
                return xa_air_l_exact_mv_loop((cons([sym("tail"), nth(1, args), env, None], rem) if pairp(tail(args)) else rem), n, fn_ret_map, sigs, exact_m)
            elif (al_equal(hn, "catch-return") or al_equal(hn, "return-val") or al_equal(hn, "->>")):
                return None
            elif (al_equal(hn, "progn") or
                al_equal(hn, "with-arena") or
                al_equal(hn, "and") or
                al_equal(hn, "or")):
                return xa_air_l_exact_mv_loop(xa_air_l_push_seq_mode(args, sym("tail"), env, None, rem), n, fn_ret_map, sigs, exact_m)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                if ((args is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return None
                else:
                    return xa_air_l_exact_mv_loop(xa_air_l_push_seq_mode(tail(args), sym("tail"), xa_air_l_bind_let_names(head(args), env), None, rem), n, fn_ret_map, sigs, exact_m)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if ((args is None) or (tail(args) is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return None
                else:
                    return xa_air_l_exact_mv_loop(xa_air_l_push_seq_mode(tail(tail(args)), sym("tail"), xa_air_l_bind_sym_names(head(args), env), None, rem), n, fn_ret_map, sigs, exact_m)
            elif al_equal(hn, "if"):
                s1 = (cons([sym("tail"), nth(1, args), env, None], rem) if pairp(tail(args)) else rem)
                s2 = (
                    cons([sym("tail"), nth(2, args), env, None], s1)
                    if (pairp(tail(args)) and pairp(tail(tail(args))))
                    else s1
                )
                return xa_air_l_exact_mv_loop(s2, n, fn_ret_map, sigs, exact_m)
            elif al_equal(hn, "cond"):
                return xa_air_l_exact_mv_loop(xa_air_l_push_cond_clauses(args, sym("tail"), env, None, rem), n, fn_ret_map, sigs, exact_m)
            elif al_equal(hn, "case"):
                if (args is None):
                    return xa_air_l_exact_mv_loop(rem, n, fn_ret_map, sigs, exact_m)
                else:
                    return xa_air_l_exact_mv_loop(tail(xa_air_l_push_case_clauses(tail(args), sym("tail"), env, None, rem, None)), n, fn_ret_map, sigs, exact_m)
            else:
                alias_p = xa_bi_alias_p(hn)
                bn = (xa_bi_name(hn) if al_truthy(alias_p) else hn)
                if ((not al_truthy(alias_p)) and al_truthy(xa_sb_has_p(hn, env))):
                    return None
                elif ((not al_truthy(alias_p)) and
                    (al_truthy(xa_sb_has_p(hn, fn_ret_map)) or al_truthy(xa_sb_has_p(hn, sigs)))):
                    if (al_truthy(xa_sb_get_val(hn, exact_m)) and al_equal(xa_sb_get_val(hn, fn_ret_map), n)):
                        return xa_air_l_exact_mv_loop(rem, n, fn_ret_map, sigs, exact_m)
                    else:
                        return None
                elif (al_equal(bn, "funcall") or al_equal(bn, "apply")):
                    return None
                else:
                    return xa_air_l_exact_mv_loop(rem, n, fn_ret_map, sigs, exact_m)

# Optimistic exact-MV candidates: unannotated non-entry definitions whose inferred return count is >= 2.
def xa_air_l_exact_cands(defs, fn_ret_map, acc):
    if (defs is None):
        return acc
    else:
        d = head(defs)
        rc = xa_sb_get_val(nth(0, d), fn_ret_map)
        return xa_air_l_exact_cands(tail(defs), fn_ret_map, (
            xa_sb_put(nth(0, d), True, acc)
            if (numberp(rc) and (rc >= 2) and (not al_truthy(nth(5, d))) and (not al_truthy(nth(8, d))))
            else acc
        ))

# One pass dropping candidates that have an inexact tail position under the current exact set.
def xa_air_l_exact_fp_pass(defs, fn_ret_map, sigs, exact_m, changed):
    if (defs is None):
        return cons(exact_m, changed)
    else:
        d = head(defs)
        fname = nth(0, d)
        if (not al_truthy(xa_sb_get_val(fname, exact_m))):
            return xa_air_l_exact_fp_pass(tail(defs), fn_ret_map, sigs, exact_m, changed)
        else:
            n = xa_sb_get_val(fname, fn_ret_map)
            env0 = xa_air_l_seed_param_names_set(nth(9, d), {})
            ok = xa_air_l_exact_mv_loop([[sym("tail"), head(reverse(nth(4, d))), env0, None]], n, fn_ret_map, sigs, exact_m)
            if al_truthy(ok):
                return xa_air_l_exact_fp_pass(tail(defs), fn_ret_map, sigs, exact_m, changed)
            else:
                return xa_air_l_exact_fp_pass(tail(defs), fn_ret_map, sigs, xa_sb_put(fname, None, exact_m), True)

# Iterate the exact-MV pass to its greatest fixpoint (a non-converged bound falls back to no exact functions).
def xa_air_l_exact_fp_loop(defs, fn_ret_map, sigs, exact_m, iters):
    if (iters <= 0):
        return {}
    else:
        res = xa_air_l_exact_fp_pass(defs, fn_ret_map, sigs, exact_m, None)
        if (tail(res) is None):
            return head(res)
        else:
            return xa_air_l_exact_fp_loop(defs, fn_ret_map, sigs, head(res), al_wrap((iters - 1)))

# Partition top-level forms into function definitions and top-level statements, synthesizing the entry
# function and resolving return arities.
def xa_air_l_scan_top_loop(forms, fn_sigs, defs_rev, tops_rev, top_fn_name):
    if (forms is None):
        tfn = (top_fn_name if (stringp(top_fn_name) and (al_len(top_fn_name) > 0)) else "xa_main")
        base_res = (xa_air_ok([fn_sigs, reverse(defs_rev)]) if (tops_rev is None) else (xa_air_err(("air-lower: top-level expressions conflict with existing " + (tfn + " definition"))) if al_truthy(xa_sb_has_p(tfn, fn_sigs)) else (
            lambda main_def:
                (
                    lambda nsigs:
                        xa_air_ok([nsigs, reverse(cons(main_def, defs_rev))])
                )(xa_sb_put(tfn, [0, 1, 0], fn_sigs))
        )([tfn, None, 1, 0, reverse(tops_rev), True, None, None, True, None])))
        if al_truthy(xa_air_err_p(base_res)):
            return base_res
        else:
            return xa_air_ok(xa_air_l_resolve_retcnts(nth(1, tail(base_res)), nth(0, tail(base_res))))
    else:
        f = head(forms)
        rem = tail(forms)
        if pairp(f):
            hn = xa_air_l_head_name(f)
            if (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                dr = xa_air_l_parse_def(f)
                if al_truthy(xa_air_err_p(dr)):
                    return dr
                else:
                    d = tail(dr)
                    fnm = nth(0, d)
                    if al_truthy(xa_sb_has_p(fnm, fn_sigs)):
                        return xa_air_err(("air-lower: duplicate function " + fnm))
                    else:
                        nsigs = xa_sb_put(fnm, [xa_list_len(nth(1, d)), nth(2, d), nth(3, d), nth(7, d)], fn_sigs)
                        return xa_air_l_scan_top_loop(rem, nsigs, cons(d, defs_rev), tops_rev, top_fn_name)
            elif al_equal(hn, "extern-c"):
                d = xa_ffi_parse_extern(f)
                anm = xa_ffi_ext_alien_name(d)
                csym = xa_ffi_ext_c_sym(d)
                ps = xa_ffi_ext_params(d)
                rty = xa_ffi_ext_ret(d)
                if al_truthy(xa_sb_has_p(anm, fn_sigs)):
                    return xa_air_err(("air-lower: duplicate function " + anm))
                else:
                    nsigs = xa_sb_put(
                        anm,
                        [xa_ffi_list_len(ps), 1, 512, None, None, None, sym("extern-c"), csym, ps, rty],
                        fn_sigs
                    )
                    return xa_air_l_scan_top_loop(rem, nsigs, defs_rev, tops_rev, top_fn_name)
            elif (al_equal(hn, "export") or
                al_equal(hn, "export-c") or
                al_equal(hn, "module") or
                al_equal(hn, "import") or
                al_equal(hn, "declare")):
                return xa_air_l_scan_top_loop(rem, fn_sigs, defs_rev, tops_rev, top_fn_name)
            else:
                return xa_air_l_scan_top_loop(rem, fn_sigs, defs_rev, cons(f, tops_rev), top_fn_name)
        else:
            return xa_air_l_scan_top_loop(rem, fn_sigs, defs_rev, cons(f, tops_rev), top_fn_name)

# Verify that every `->>` pipeline step is a callable symbol or proper list and not a special form.
def xa_air_l_validate_thread_steps(steps):
    if (steps is None):
        return xa_air_ok(True)
    else:
        s = head(steps)
        if (symbolp(s) and (not (s is None)) and (not al_eq(s, True))):
            if al_truthy(xa_air_l_special_form_p(symbol_to_string(s))):
                return xa_air_err(("air-lower: special form not allowed as ->> step: " + symbol_to_string(s)))
            else:
                return xa_air_l_validate_thread_steps(tail(steps))
        elif (pairp(s) and al_truthy(xa_air_proper_list_p(s))):
            if (symbolp(head(s)) and al_truthy(xa_air_l_special_form_p(symbol_to_string(head(s))))):
                return xa_air_err(("air-lower: special form not allowed as ->> step: " + symbol_to_string(head(s))))
            else:
                return xa_air_l_validate_thread_steps(tail(steps))
        else:
            return xa_air_err("air-lower: invalid ->> step")

# Lower a `quote` datum into an `h.const` immediate or interned module data reference.
def xa_air_l_quote_eval(qval, st):
    if (qval is None):
        return xa_air_l_emit_nil(st)
    elif al_eq(qval, True):
        return xa_air_l_emit_t(st)
    elif numberp(qval):
        return xa_air_l_emit_int(qval, st)
    elif f64p(qval):
        return xa_air_l_emit_f64(qval, st)
    elif stringp(qval):
        return xa_air_l_emit_str_const(qval, st)
    elif symbolp(qval):
        return xa_air_l_emit_sym(symbol_to_string(qval), st)
    elif vecp(qval):
        return xa_air_l_emit_vec_data(qval, st)
    elif pairp(qval):
        if (al_truthy(xa_air_proper_list_p(qval)) and
            symbolp(head(qval)) and
            al_truthy(xa_air_l_sym_eq(head(qval), "__xa_vec_lit"))):
            return xa_air_l_emit_vec_data(xa_air_list_to_vec(tail(qval)), st)
        else:
            return xa_air_l_emit_pair_data(qval, st)
    else:
        return xa_air_l_emit_nil(st)

# Builtins the lowerer expands inline rather than via a runtime `rt_clo_*` symbol. `fixnump` is the whole list:
# direct calls lower to one `h.is fix` tag test on x86-64 and AArch64, and value-position references synthesize
# a zero-capture pure lambda `(lambda (__xa_fp_x) (__xa_b_fixnump __xa_fp_x))` so `(map fixnump xs)` and
# Phase 19 builtin parity work without adding a runtime template entry.
def xa_air_l_inline_only_builtin_p(bnm):
    return al_equal(bnm, "fixnump")

# Map a single-argument type predicate builtin (e.g. `pairp`, `f64p`) to its AIR `h.is` kind name. `fixnump`
# and the compiler-synthesized `__xa_fixp` (user code cannot name `__xa_` operators) share the one-op `fix`
# tag test, so `fixnump` needs no runtime routine and no x86-64 template entry of its own.
def xa_air_l_pred_kind(hn):
    if al_equal(hn, "pairp"):
        return "pair"
    elif al_equal(hn, "stringp"):
        return "string"
    elif al_equal(hn, "symbolp"):
        return "symbol"
    elif al_equal(hn, "vecp"):
        return "vec"
    elif al_equal(hn, "f64p"):
        return "f64"
    elif al_equal(hn, "mapp"):
        return "map"
    elif al_equal(hn, "pidp"):
        return "pid"
    elif al_equal(hn, "slicep"):
        return "slice"
    elif al_equal(hn, "strbufp"):
        return "strbuf"
    elif al_equal(hn, "functionp"):
        return "closure"
    elif al_equal(hn, "i64-vecp"):
        return "i64-vec"
    elif al_equal(hn, "f64-vecp"):
        return "f64-vec"
    elif al_equal(hn, "f32-vecp"):
        return "f32-vec"
    elif al_equal(hn, "i32-vecp"):
        return "i32-vec"
    elif al_equal(hn, "u8-vecp"):
        return "u8-vec"
    elif al_equal(hn, "futurep"):
        return "future"
    elif (al_equal(hn, "fixnump") or al_equal(hn, "__xa_fixp")):
        return "fix"
    else:
        return None

# Map a binary comparison builtin (generic, fixnum, `eq`, `equal`) to its AIR-H `b1`-producing opcode.
def xa_air_l_cmp_op(hn: str):
    if al_equal(hn, "<"):
        return "h.lt"
    elif al_equal(hn, "<="):
        return "h.le"
    elif al_equal(hn, ">"):
        return "h.gt"
    elif (al_equal(hn, ">=") or al_equal(hn, "__xa_contract_nonnegative")):
        return "h.ge"
    elif al_equal(hn, "="):
        return "h.num.eq"
    elif al_equal(hn, "fx<"):
        return "h.fx.lt"
    elif al_equal(hn, "fx<="):
        return "h.fx.le"
    elif al_equal(hn, "fx>"):
        return "h.fx.gt"
    elif al_equal(hn, "fx>="):
        return "h.fx.ge"
    elif al_equal(hn, "fx="):
        return "h.fx.eq"
    elif al_equal(hn, "eq"):
        return "h.eq"
    elif al_equal(hn, "equal"):
        return "h.equal"
    else:
        return None

# Map a unary structural builtin (`car`, `cdr`, `vec-len`, `string-length`) to its AIR-H opcode.
def xa_air_l_unary_h_op(hn: str):
    if al_equal(hn, "car"):
        return "h.car"
    elif al_equal(hn, "cdr"):
        return "h.cdr"
    elif al_equal(hn, "vec-len"):
        return "h.vec.len"
    elif al_equal(hn, "string-length"):
        return "h.str.len"
    else:
        return None

# Expand 2-deep cons accessors (`cadr`, `cddr`, `caar`, `cdar`) into ordered pairs of `h.car`/`h.cdr` opcodes.
def xa_air_l_compound_pair_ops(hn: str):
    if al_equal(hn, "cadr"):
        return cons("h.cdr", "h.car")
    elif al_equal(hn, "cddr"):
        return cons("h.cdr", "h.cdr")
    elif al_equal(hn, "caar"):
        return cons("h.car", "h.car")
    elif al_equal(hn, "cdar"):
        return cons("h.car", "h.cdr")
    else:
        return None

# Map a binary fixnum, pair, vector, string-byte, or map builtin to its AIR-H opcode.
def xa_air_l_binary_h_op(hn: str):
    if al_equal(hn, "fx+"):
        return "h.fx.add"
    elif al_equal(hn, "fx*"):
        return "h.fx.mul"
    elif al_equal(hn, "fx/"):
        return "h.fx.div"
    elif al_equal(hn, "fxmod"):
        return "h.fx.mod"
    elif al_equal(hn, "fxand"):
        return "h.fx.and"
    elif al_equal(hn, "fxor"):
        return "h.fx.or"
    elif al_equal(hn, "fxxor"):
        return "h.fx.xor"
    elif al_equal(hn, "fxshl"):
        return "h.fx.shl"
    elif al_equal(hn, "fxshr"):
        return "h.fx.shr"
    elif al_equal(hn, "cons"):
        return "h.cons"
    elif al_equal(hn, "mod"):
        return "h.mod"
    elif al_equal(hn, "vec-ref"):
        return "h.vec.ref"
    elif (al_equal(hn, "char-code-at") or al_equal(hn, "byte")):
        return "h.str.byte"
    elif (al_equal(hn, "get") or al_equal(hn, "map-get")):
        return "h.map.get"
    else:
        return None

# Map a ternary container update builtin (`vec-set`, `map-put`) to its AIR-H opcode.
def xa_air_l_ternary_h_op(hn):
    if al_equal(hn, "vec-set"):
        return "h.vec.set"
    elif al_equal(hn, "map-put"):
        return "h.map.put"
    else:
        return None

# Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte `< 109` (`_`..`l`), else nil.
def xa_air_l_rt_builtin_lo(hn):
    if al_equal(hn, "len"):
        return [1, 1, "rt_b_len", None]
    elif al_equal(hn, "length"):
        return [1, 1, "rt_b_length", None]
    elif al_equal(hn, "at"):
        return [2, 2, "rt_b_at", None]
    elif al_equal(hn, "elt"):
        return [2, 2, "rt_b_elt", None]
    elif al_equal(hn, "append"):
        return [0, -1, "rt_b_append", None]
    elif al_equal(hn, "assoc"):
        return [2, 2, "rt_b_assoc", None]
    elif al_equal(hn, "del"):
        return [2, 2, "rt_b_map_del", None]
    elif al_equal(hn, "has"):
        return [2, 2, "rt_b_map_has", None]
    elif al_equal(hn, "apply"):
        return [2, -1, "rt_b_apply", "dyn"]
    elif al_equal(hn, "funcall"):
        return [1, -1, "rt_b_funcall", "dyn"]
    elif al_equal(hn, "char-code"):
        return [1, 1, "rt_b_char_code", None]
    elif al_equal(hn, "int"):
        return [1, 1, "rt_b_int", None]
    elif al_equal(hn, "f64"):
        return [1, 1, "rt_b_f64", None]
    elif al_equal(hn, "f64->int"):
        return [1, 1, "rt_b_f64_to_int", None]
    elif al_equal(hn, "f64->str"):
        return [1, 1, "rt_b_f64_to_str", None]
    elif al_equal(hn, "f64+"):
        return [2, 2, "rt_b_f64_add", None]
    elif al_equal(hn, "f64-"):
        return [2, 2, "rt_b_f64_sub", None]
    elif al_equal(hn, "f64*"):
        return [2, 2, "rt_b_f64_mul", None]
    elif al_equal(hn, "f64/"):
        return [2, 2, "rt_b_f64_div", None]
    elif al_equal(hn, "f64sqrt"):
        return [1, 1, "rt_b_f64_sqrt", None]
    elif al_equal(hn, "f64<"):
        return [2, 2, "rt_b_f64_lt", None]
    elif al_equal(hn, "f64>"):
        return [2, 2, "rt_b_f64_gt", None]
    elif al_equal(hn, "f64="):
        return [2, 2, "rt_b_f64_eq", None]
    elif al_equal(hn, "format-sexp"):
        return [1, 1, "rt_b_format_sexp", None]
    elif al_equal(hn, "ffi-ptr-add"):
        return [2, 2, "rt_ffi_ptr_add", "ffi"]
    elif al_equal(hn, "ffi-read-bytes"):
        return [2, 2, "rt_ffi_read_bytes", "ffi"]
    elif al_equal(hn, "ffi-write-bytes"):
        return [3, 3, "rt_ffi_write_bytes", "ffi"]
    elif al_equal(hn, "ffi-read-str"):
        return [2, 2, "rt_ffi_read_str", "ffi"]
    elif al_equal(hn, "ffi-read-cstr"):
        return [2, 2, "rt_ffi_read_cstr", "ffi"]
    elif al_equal(hn, "ffi-read-i64"):
        return [2, 2, "rt_ffi_read_i64", "ffi"]
    elif al_equal(hn, "ffi-write-i64"):
        return [3, 3, "rt_ffi_write_i64", "ffi"]
    elif al_equal(hn, "ffi-read-f64"):
        return [2, 2, "rt_ffi_read_f64", "ffi"]
    elif al_equal(hn, "ffi-write-f64"):
        return [3, 3, "rt_ffi_write_f64", "ffi"]
    elif al_equal(hn, "ffi-alloc-buf"):
        return [1, 1, "rt_ffi_alloc_buf", "ffi"]
    elif al_equal(hn, "ffi-free-buf"):
        return [2, 2, "rt_ffi_free_buf", "ffi"]
    elif al_equal(hn, "ffi-read-u8"):
        return [2, 2, "rt_ffi_read_u8", "ffi"]
    elif al_equal(hn, "ffi-write-u8"):
        return [3, 3, "rt_ffi_write_u8", "ffi"]
    elif al_equal(hn, "ffi-memcpy"):
        return [3, 3, "rt_ffi_memcpy", "ffi"]
    elif al_equal(hn, "ffi-memset"):
        return [3, 3, "rt_ffi_memset", "ffi"]
    elif al_equal(hn, "ffi-find-json-special"):
        return [3, 3, "rt_ffi_find_json_special", "ffi"]
    elif al_equal(hn, "ffi-skip-json-ws"):
        return [3, 3, "rt_ffi_skip_json_ws", "ffi"]
    elif al_equal(hn, "ffi-span-eq"):
        return [3, 3, "rt_ffi_span_eq", "ffi"]
    elif al_equal(hn, "ffi-copy-at"):
        return [5, 5, "rt_ffi_copy_at", "ffi"]
    elif al_equal(hn, "ffi-scan-copy-json-str"):
        return [6, 6, "rt_ffi_scan_copy_json_str", "ffi"]
    elif al_equal(hn, "ffi-parse-i64-to"):
        return [5, 5, "rt_ffi_parse_i64_to", "ffi"]
    elif al_equal(hn, "ffi-read-f64-vec"):
        return [2, 2, "rt_ffi_read_f64_vec", "ffi"]
    elif al_equal(hn, "ffi-read-f64-vec-into!"):
        return [3, 3, "rt_ffi_read_f64_vec_into", "ffi"]
    elif al_equal(hn, "ffi-write-f64-vec"):
        return [3, 3, "rt_ffi_write_f64_vec", "ffi"]
    elif al_equal(hn, "ffi-read-i64-vec"):
        return [2, 2, "rt_ffi_read_i64_vec", "ffi"]
    elif al_equal(hn, "ffi-write-i64-vec"):
        return [3, 3, "rt_ffi_write_i64_vec", "ffi"]
    elif al_equal(hn, "ffi-f64-dot-ptr"):
        return [3, 3, "rt_ffi_f64_dot_ptr", "ffi"]
    elif al_equal(hn, "ffi-f64-dot-norm-ptr"):
        return [3, 3, "rt_ffi_f64_dot_norm_ptr", "ffi"]
    elif al_equal(hn, "cli-args"):
        return [0, 0, "rt_b_cli_args", "io"]
    elif al_equal(hn, "append-file"):
        return [2, 2, "rt_b_append_file", "fs-rw"]
    elif al_equal(hn, "fd-open"):
        return [3, 3, "rt_b_fd_open", "fs-rw"]
    elif al_equal(hn, "fd-close"):
        return [1, 1, "rt_b_fd_close", "fs-rw"]
    elif al_equal(hn, "fd-size"):
        return [1, 1, "rt_b_fd_size", "fs-ro"]
    elif al_equal(hn, "fd-pread"):
        return [3, 3, "rt_b_fd_pread", "fs-ro"]
    elif al_equal(hn, "fd-pwrite"):
        return [3, 3, "rt_b_fd_pwrite", "fs-rw"]
    elif al_equal(hn, "fd-write-append"):
        return [2, 2, "rt_b_fd_write_append", "fs-rw"]
    elif al_equal(hn, "fd-pread-u8"):
        return [3, 3, "rt_b_fd_pread_u8", "fs-ro"]
    elif al_equal(hn, "fd-pwrite-u8"):
        return [5, 5, "rt_b_fd_pwrite_u8", "fs-rw"]
    elif al_equal(hn, "fd-fdatasync"):
        return [1, 1, "rt_b_fd_fdatasync", "fs-rw"]
    elif al_equal(hn, "fd-ftruncate"):
        return [2, 2, "rt_b_fd_ftruncate", "fs-rw"]
    elif al_equal(hn, "fd-fsync-dir"):
        return [1, 1, "rt_b_fd_fsync_dir", "fs-rw"]
    elif al_equal(hn, "fd-flock"):
        return [2, 2, "rt_b_fd_flock", "fs-rw"]
    elif al_equal(hn, "fd-mmap-ro"):
        return [3, 3, "rt_b_fd_mmap_ro", "fs-ro"]
    elif al_equal(hn, "fd-munmap"):
        return [1, 1, "rt_b_fd_munmap", "fs-ro"]
    elif al_equal(hn, "fd-mmap-len"):
        return [1, 1, "rt_b_fd_mmap_len", "fs-ro"]
    elif al_equal(hn, "fd-mmap-read-u8"):
        return [3, 3, "rt_b_fd_mmap_read_u8", "fs-ro"]
    elif al_equal(hn, "fd-mmap-read-i64"):
        return [2, 2, "rt_b_fd_mmap_read_i64", "fs-ro"]
    elif al_equal(hn, "fd-mmap-read-i64-vec"):
        return [3, 3, "rt_b_fd_mmap_read_i64_vec", "fs-ro"]
    elif al_equal(hn, "fd-mmap-read-f64-vec"):
        return [3, 3, "rt_b_fd_mmap_read_f64_vec", "fs-ro"]
    elif al_equal(hn, "__xa_b_f64"):
        return [1, 1, "rt_b_f64", None]
    elif al_equal(hn, "__xa_slice_chk"):
        return [3, 3, "rt_slice_chk", None]
    elif al_equal(hn, "__xa_str_range_to_str"):
        return [3, 3, "rt_str_range_to_str", None]
    elif al_equal(hn, "__xa_str_range_to_sym"):
        return [3, 3, "rt_str_range_to_sym", None]
    elif al_equal(hn, "__xa_map_get_str_range"):
        return [4, 4, "rt_map_get_str_range", None]
    elif al_equal(hn, "__xa_str_range_eq"):
        return [4, 4, "rt_str_range_eq", None]
    else:
        return None

# Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte in `109..114` (`m`..`r`), else nil.
def xa_air_l_rt_builtin_mid(hn):
    if al_equal(hn, "nth"):
        return [2, 2, "rt_b_nth", None]
    elif al_equal(hn, "put"):
        return [3, 3, "rt_b_put", None]
    elif al_equal(hn, "reverse"):
        return [1, 1, "rt_b_reverse", None]
    elif al_equal(hn, "member"):
        return [2, 2, "rt_b_member", None]
    elif al_equal(hn, "make-map"):
        return [0, 0, "rt_b_make_map", None]
    elif al_equal(hn, "map-has"):
        return [2, 2, "rt_b_map_has", None]
    elif al_equal(hn, "map-del"):
        return [2, 2, "rt_b_map_del", None]
    elif al_equal(hn, "map-len"):
        return [1, 1, "rt_b_map_len", None]
    elif al_equal(hn, "map-keys"):
        return [1, 1, "rt_b_map_keys", None]
    elif al_equal(hn, "map-from-pairs"):
        return [1, 1, "rt_b_map_from_pairs", None]
    elif al_equal(hn, "map-merge"):
        return [2, 2, "rt_b_map_merge", None]
    elif al_equal(hn, "number-to-string"):
        return [1, 1, "rt_b_number_to_string", None]
    elif al_equal(hn, "numberp"):
        return [1, 1, "rt_b_numberp", None]
    elif al_equal(hn, "parse-lisp"):
        return [1, 1, "rt_b_parse_lisp", None]
    elif al_equal(hn, "print"):
        return [0, -1, "rt_b_print", "io"]
    elif al_equal(hn, "print-err"):
        return [0, -1, "rt_b_print_err", "io"]
    elif al_equal(hn, "read-line"):
        return [0, 0, "rt_b_read_line", "io"]
    elif al_equal(hn, "proc-spawn"):
        return [1, 1, "rt_b_proc_spawn", "exec"]
    elif al_equal(hn, "proc-write"):
        return [2, 2, "rt_b_proc_write", "exec"]
    elif al_equal(hn, "proc-read-line"):
        return [1, 1, "rt_b_proc_read_line", "exec"]
    elif al_equal(hn, "proc-wait"):
        return [1, 1, "rt_b_proc_wait", "exec"]
    elif al_equal(hn, "read-file"):
        return [1, 1, "rt_b_read_file", "fs-ro"]
    else:
        return None

# Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte `>= 115` (`s`..`z`), else nil.
def xa_air_l_rt_builtin_hi(hn):
    if al_equal(hn, "str"):
        return [1, 1, "rt_b_str", None]
    elif al_equal(hn, "sym"):
        return [1, 1, "rt_b_sym", None]
    elif (al_equal(hn, "sub") or al_equal(hn, "substring")):
        return [3, 3, "rt_b_substring", None]
    elif al_equal(hn, "symbol-to-string"):
        return [1, 1, "rt_b_symbol_to_string", None]
    elif al_equal(hn, "string-downcase"):
        return [1, 1, "rt_b_string_downcase", None]
    elif al_equal(hn, "string-to-symbol"):
        return [1, 1, "rt_b_string_to_symbol", None]
    elif al_equal(hn, "string-to-number"):
        return [1, 1, "rt_b_string_to_number", None]
    elif al_equal(hn, "string-ref"):
        return [2, 2, "rt_b_string_ref", None]
    elif al_equal(hn, "string-find"):
        return [3, 3, "rt_b_string_find", None]
    elif al_equal(hn, "string-eq-at"):
        return [3, 3, "rt_b_string_eq_at", None]
    elif al_equal(hn, "string-join"):
        return [2, 2, "rt_b_string_join", None]
    elif al_equal(hn, "sha256"):
        return [1, 1, "rt_b_sha256", None]
    elif al_equal(hn, "sys-argv"):
        return [0, 0, "rt_b_sys_argv", "io"]
    elif al_equal(hn, "sys-time-ns"):
        return [0, 0, "rt_b_sys_time_ns", "io"]
    elif al_equal(hn, "sys-random-bytes"):
        return [1, 1, "rt_b_sys_random_bytes", "fs-ro"]
    elif al_equal(hn, "sys-fd-read-ptr"):
        return [3, 3, "rt_b_sys_fd_read_ptr", "io+ffi"]
    elif al_equal(hn, "sys-fd-read-exact-ptr"):
        return [3, 3, "rt_b_sys_fd_read_exact_ptr", "io+ffi"]
    elif al_equal(hn, "sys-fd-write-ptr"):
        return [3, 3, "rt_b_sys_fd_write_ptr", "io+ffi"]
    elif al_equal(hn, "sys-fd-read-bytes"):
        return [2, 2, "rt_b_sys_fd_read_bytes", "io+fs-ro"]
    elif al_equal(hn, "sys-fd-write-bytes"):
        return [4, 4, "rt_b_sys_fd_write_bytes", "io+fs-rw"]
    elif al_equal(hn, "write-file"):
        return [2, 2, "rt_b_write_file", "fs-rw"]
    elif al_equal(hn, "write-stdout"):
        return [1, 1, "rt_b_write_stdout", "io"]
    elif al_equal(hn, "xa-try"):
        return [1, 1, "rt_b_xa_try", "try"]
    elif al_equal(hn, "uring-probe"):
        return [0, 0, "rt_b_uring_probe", "fs-ro"]
    elif al_equal(hn, "uring-batch-pwrite-sync"):
        return [4, 4, "rt_b_uring_batch_pwrite_sync", "fs-rw"]
    elif al_equal(hn, "uring-batch-pread-u8"):
        return [3, 3, "rt_b_uring_batch_pread_u8", "fs-ro"]
    else:
        return None

# Returns `(list min-args max-args rt-name cap-or-nil)` or nil, dispatched by first character before general fallback.
def xa_air_l_rt_builtin(hn):
    c0 = (al_at(hn, 0) if (stringp(hn) and (al_len(hn) > 0)) else 0)
    hit = (xa_air_l_rt_builtin_lo(hn) if (c0 < 109) else (xa_air_l_rt_builtin_mid(hn) if (c0 < 115) else xa_air_l_rt_builtin_hi(hn)))
    if (not (hit is None)):
        return hit
    else:
        bi = xa_builtin_info(hn)
        if (bi is None):
            return None
        else:
            ar = nth(0, bi)
            rt = nth(1, bi)
            rng = xa_builtin_arity_range(hn, ar)
            cap = xa_op_required_cap(hn)
            return [head(rng), tail(rng), rt, cap]

# Left-fold a variadic arithmetic operator over evaluated SSA operands using binary AIR-H instructions.
def xa_air_l_fold_binop_loop(op, acc, vnames, st):
    if (vnames is None):
        return cons(acc, st)
    else:
        r = xa_air_l_emit1("v", "val", op, [[sym("var"), acc], [sym("var"), head(vnames)]], st)
        return xa_air_l_fold_binop_loop(op, head(r), tail(vnames), tail(r))

# Fold the third and later operands of a direct +, - or * call, tagging each step `(attr vfold t)` so its cold path
# (rt_add2_fold / rt_sub2_fold / rt_mul2_fold) raises alien-eval's f64-fold diagnostic for a non-f64 operand.
def xa_air_l_fold_arith_loop(op, acc, vnames, st):
    if (vnames is None):
        return cons(acc, st)
    else:
        r = xa_air_l_emit1_attrs("v", "val", op, [[sym("var"), acc], [sym("var"), head(vnames)]], [["vfold", True]], st)
        return xa_air_l_fold_arith_loop(op, head(r), tail(vnames), tail(r))

# Left-fold a direct 2+ operand +, - or *: the first binary step is a plain AIR-H op (so (+ 1.5 2) still raises
# "Expected integer") and every later step continues the fold through xa-air-l-fold-arith-loop.
def xa_air_l_fold_arith(op, vnames, st):
    r = xa_air_l_emit1("v", "val", op, [[sym("var"), head(vnames)], [sym("var"), head(tail(vnames))]], st)
    return xa_air_l_fold_arith_loop(op, head(r), tail(tail(vnames)), tail(r))

# Right-fold reversed evaluated element SSA values into a linked list via `h.cons` instructions.
def xa_air_l_build_list_loop(rev_vs, tail_v, st):
    if (rev_vs is None):
        return cons(tail_v, st)
    else:
        r = xa_air_l_emit1("p", "val", "h.cons", [[sym("var"), head(rev_vs)], [sym("var"), tail_v]], st)
        return xa_air_l_build_list_loop(tail(rev_vs), head(r), tail(r))

# Sequentially insert evaluated key/value SSA pairs into a map via `h.map.put` instructions.
def xa_air_l_build_map_loop(vs, cur_m, st):
    if (vs is None):
        return cons(cur_m, st)
    else:
        k = head(vs)
        v = nth(1, vs)
        r = xa_air_l_emit1("m", "val", "h.map.put", [[sym("var"), cur_m], [sym("var"), k], [sym("var"), v]], st)
        return xa_air_l_build_map_loop(tail(tail(vs)), head(r), tail(r))

# Validate parallel `let` bindings for syntactic well-formedness and duplicate variable names.
def xa_air_l_check_let_binds(bs, seen):
    if (bs is None):
        return xa_air_ok(True)
    else:
        bn = xa_air_l_let_bind_name(head(bs))
        if (bn is None):
            return xa_air_err("air-lower: malformed let binding")
        else:
            nm = head(bn)
            if al_truthy(xa_sb_has_p(nm, seen)):
                return xa_air_err(("air-lower: duplicate let binding " + nm))
            else:
                return xa_air_l_check_let_binds(tail(bs), xa_sb_put(nm, True, seen))

# Validate `mv-let`/`bind` target variable symbols, rejecting non-symbols and duplicates.
def xa_air_l_check_mv_vars(vars, seen):
    if (vars is None):
        return xa_air_ok(True)
    else:
        v = head(vars)
        if (not symbolp(v)):
            return xa_air_err("air-lower: mv-let/bind target must be symbol")
        else:
            nm = xa_air_l_var_sym_str(v)
            if (nm is None):
                return xa_air_err("air-lower: invalid mv-let/bind variable")
            elif al_truthy(xa_sb_has_p(nm, seen)):
                return xa_air_err(("air-lower: duplicate mv-let/bind variable " + nm))
            else:
                return xa_air_l_check_mv_vars(tail(vars), xa_sb_put(nm, True, seen))

# Resolve an environment entry to its current SSA variable name, dereferencing `(mut key)` slots via state.
def xa_air_l_lookup_var(vh, st):
    if (pairp(vh) and al_eq(head(vh), sym("mut"))):
        return xa_sb_get_val(nth(1, vh), xa_air_l_st_mutvals(st))
    else:
        return vh

# Bind a lexical variable in the environment, allocating a threaded `(mut key)` slot when the name is
# mutated by `__xa_setq`.
def xa_air_l_bind_lex(nm, ssa_var, env, st0):
    st = (st0 if (xa_air_l_st_fbip(st0) is None) else xa_air_l_uniq_bind(st0, nm, ssa_var))
    sq = xa_air_l_st_setqnames(st)
    if ((sq is None) or (xa_sb_has_p(nm, sq) is None)):
        return cons(xa_sb_put(nm, ssa_var, env), st)
    else:
        mid = xa_air_l_st_mutid(st)
        mkey = (nm + ("@" + number_to_string(mid)))
        nenv = xa_sb_put(nm, [sym("mut"), mkey], env)
        st1 = xa_air_l_st_set_mut(st, xa_append_fast(xa_air_l_st_mutkeys(st), [mkey]), xa_sb_put(mkey, ssa_var, xa_air_l_st_mutvals(st)), al_wrap((mid + 1)))
        return cons(nenv, st1)

# Commit all evaluated parallel `let` bindings into the lexical environment and mutable-variable state.
def xa_air_l_bind_parallel_env_st(pairs, env, st):
    if (pairs is None):
        return cons(env, st)
    else:
        p = head(pairs)
        br = xa_air_l_bind_lex(head(p), tail(p), env, st)
        return xa_air_l_bind_parallel_env_st(tail(pairs), head(br), tail(br))

# Bind `mv-let`/`bind` target variables to produced SSA values, threading mutable slots for `setq`-assigned names.
def xa_air_l_bind_mv_env_st(vars, vnames, env, st):
    if (vars is None):
        return cons(env, st)
    else:
        nm = xa_air_l_var_sym_str(head(vars))
        if (nm is None):
            return xa_air_l_bind_mv_env_st(tail(vars), tail(vnames), env, st)
        else:
            br = xa_air_l_bind_lex(nm, head(vnames), env, st)
            return xa_air_l_bind_mv_env_st(tail(vars), tail(vnames), head(br), tail(br))

# Bind a list of `(name . ssa-var)` pairs directly into an immutable lexical environment.
def xa_air_l_bind_parallel_env(pairs, env):
    if (pairs is None):
        return env
    else:
        p = head(pairs)
        return xa_air_l_bind_parallel_env(tail(pairs), xa_sb_put(head(p), tail(p), env))

# Bind target variable symbols to SSA value names directly into an immutable lexical environment.
def xa_air_l_bind_mv_env(vars, vnames, env):
    if (vars is None):
        return env
    else:
        nm = xa_air_l_var_sym_str(head(vars))
        if (nm is None):
            return xa_air_l_bind_mv_env(tail(vars), tail(vnames), env)
        else:
            return xa_air_l_bind_mv_env(tail(vars), tail(vnames), xa_sb_put(nm, head(vnames), env))

# Collect `(var <ssa>)` branch arguments for an ordered list of active mutable-variable keys.
def xa_air_l_mut_blk_args_keys(mkeys, mvals, acc):
    if (mkeys is None):
        return reverse(acc)
    else:
        mv = xa_sb_get_val(head(mkeys), mvals)
        return xa_air_l_mut_blk_args_keys(tail(mkeys), mvals, cons([sym("var"), ("" if (mv is None) else mv)], acc))

# Collect implicit branch arguments for all currently active mutable variables in state.
def xa_air_l_mut_blk_args(st):
    mkeys = xa_air_l_st_mutkeys(st)
    if (mkeys is None):
        return None
    else:
        return xa_air_l_mut_blk_args_keys(mkeys, xa_air_l_st_mutvals(st), None)

# Rebind active mutable-variable keys to the fresh SSA block parameters of a newly opened block.
def xa_air_l_put_mut_params(mkeys, mpnames, mvals):
    if ((mkeys is None) or (mpnames is None)):
        return mvals
    else:
        return xa_air_l_put_mut_params(tail(mkeys), tail(mpnames), xa_sb_put(head(mkeys), head(mpnames), mvals))

# Open a basic block and append fresh SSA block parameters for all active mutable variables.
def xa_air_l_open_blk_mut(bname, bparams, battrs, st):
    mkeys = xa_air_l_st_mutkeys(st)
    if (mkeys is None):
        return xa_air_l_open_blk(bname, bparams, battrs, st)
    else:
        vr = xa_air_l_fresh_vals_loop("mv_", xa_list_len(mkeys), st, None)
        mpnames = head(vr)
        st1 = tail(vr)
        mparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(mpnames, None), None)
        nmvals = xa_air_l_put_mut_params(mkeys, mpnames, xa_air_l_st_mutvals(st1))
        st2 = xa_air_l_st_set_mut(st1, mkeys, nmvals, xa_air_l_st_mutid(st1))
        return xa_air_l_open_blk(bname, xa_append_fast(bparams, mparams), battrs, st2)

# Build an unconditional `jump` terminator forwarding explicit arguments plus all active
# mutable-variable SSA values.
def xa_air_l_jump_term(target, arg_vars, st):
    vargs = xa_air_l_map_vars(arg_vars, None)
    margs = xa_air_l_mut_blk_args(st)
    return xa_air_mk_term(
        "jump",
        [[sym("blk-ref"), target, (vargs if (margs is None) else xa_append_fast(vargs, margs))]],
        None,
        None
    )

# Build a conditional `br` terminator forwarding all active mutable-variable SSA values along both branches.
def xa_air_l_br_term(cvar, t_blk, f_blk, st):
    margs = xa_air_l_mut_blk_args(st)
    return xa_air_mk_term(
        "br",
        [[sym("var"), cvar], [sym("blk-ref"), t_blk, margs], [sym("blk-ref"), f_blk, margs]],
        None,
        None
    )

# Emit an `h.refine` flow-sensitive type narrowing instruction at a branch target and rebind the refined variable
# (the fixnum kind is the bare `fix` fact; every other predicate kind is a `(kind K)` fact).
def xa_air_l_apply_refine(bname, ref_info, env, st):
    if ((not (ref_info is None)) and al_equal(bname, nth(0, ref_info))):
        sym_2 = nth(1, ref_info)
        orig_v = nth(2, ref_info)
        kind = nth(3, ref_info)
        rr = xa_air_l_emit1((sym_2 + "_r"), "val", "h.refine", [[sym("var"), orig_v], [sym("imm-fact"), ("fix" if al_equal(kind, "fix") else ["kind", kind])]], st)
        return cons(xa_sb_put(sym_2, head(rr), env), tail(rr))
    else:
        return cons(env, st)

# Emit `h.check` runtime guards for each non-nil parameter guard slot on a self-tail-call edge so
# recursive iterations enforce declared scalar parameter types identically to function entry. A descriptor
# with no single AIR kind (the `int` union) re-enforces through the same member chain function entry uses.
def xa_air_l_apply_pguards_loop(vnames, pguards, st, acc):
    if ((vnames is None) or (pguards is None)):
        return cons(xa_rev_prepend(acc, vnames), st)
    elif (head(pguards) is None):
        return xa_air_l_apply_pguards_loop(tail(vnames), tail(pguards), st, cons(head(vnames), acc))
    elif stringp(xa_air_l_gk_expand(head(pguards))):
        r = xa_air_l_emit1("pg", "val", "h.check", [[sym("imm-kind"), xa_air_l_gk_expand(head(pguards))], [sym("var"), head(vnames)]], st)
        return xa_air_l_apply_pguards_loop(tail(vnames), tail(pguards), tail(r), cons(head(r), acc))
    else:
        r = xa_air_l_emit_one_retguard_nonopt(head(vnames), xa_air_l_gk_expand(head(pguards)), st)
        return xa_air_l_apply_pguards_loop(tail(vnames), tail(pguards), tail(r), cons(head(r), acc))

# Build a plain conditional `br` terminator without mutable-variable block arguments for local guard checks.
def xa_air_l_emit_br_plain(cvar, t_blk, f_blk):
    return xa_air_mk_term(
        "br",
        [[sym("var"), cvar], [sym("blk-ref"), t_blk, None], [sym("blk-ref"), f_blk, None]],
        None,
        None
    )

# Branch to `bok` iff `v` is a plain tag-5 boxed vector (subtag 104 only, rejecting raw structs 120/152), else `btr`.
# The vec-family test goes through `h.is`, whose own header read is lowered in H->L (so no AIR-H kind window
# applies), and the subtag read is taken through an `h.refine (kind vec)` justified by that test, keeping the
# `-5` offset in bounds for `xa-air-verify-mod` even when `v` still carries a disjoint fact such as `(kind pair)`.
def xa_air_l_emit_plain_vec_guard_br(v, bok, btr, st):
    kr = xa_air_l_emit1("pvk", "b1", "h.is", [[sym("imm-kind"), "vec"], [sym("var"), v]], st)
    bh = xa_air_l_fresh_blk("pvh_", tail(kr))
    st1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(kr), head(bh), btr), tail(bh))
    st2 = xa_air_l_open_blk(head(bh), None, None, st1)
    vvr = xa_air_l_emit1("pvv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", "vec"]]], st2)
    hdr = xa_air_l_emit1("pvhd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), -5]], tail(vvr))
    subr = xa_air_l_emit1("pvsb", "i64", "l.and", [[sym("var"), head(hdr)], [sym("imm-i"), 248]], tail(hdr))
    i104 = xa_air_l_emit1("pv104", "b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104]], tail(subr))
    return xa_air_l_close_blk(xa_air_l_emit_br_plain(head(i104), bok, btr), tail(i104))

# Mint a guard's success block, reusing the caller's block when a union member supplies one.
def xa_air_l_guard_ok_blk(pfx, bok0, st):
    if (bok0 is None):
        return xa_air_l_fresh_blk(pfx, st)
    else:
        return cons(bok0, st)

# Mint a guard's failure block: the caller's next-member block for a union member, else a private trap block.
def xa_air_l_guard_fail_blk(pfx, bfail, st):
    if (bfail is None):
        return xa_air_l_fresh_blk(pfx, st)
    else:
        return cons(bfail, st)

# Close a guard emitted in trapping mode by raising `Type error` on the cold failure block and opening the
# success block; a union member (non-nil `bfail`) leaves both blocks to the chain that owns them.
def xa_air_l_finish_guard_blks(bok, btr, bfail, st):
    if (bfail is None):
        __th_1 = st
        __th_2 = xa_air_l_open_blk(btr, None, ["cold"], __th_1)
        __th_3 = xa_air_l_close_blk(xa_air_mk_term("trap", [[sym("imm-sym"), "type"]], None, None), __th_2)
        return xa_air_l_open_blk(bok, None, None, __th_3)
    else:
        return st

# Emit a runtime return guard validating a `(tuple ...)` plain boxed vector (subtag 104) of exact length `n`.
# `bok0`/`bfail` are nil for a standalone guard (own success block, trap on failure) and name the chain's
# blocks when this is one member of a `(or ...)` union guard.
def xa_air_l_emit_tup_retguard(v, n, bok0, bfail, st):
    bl = xa_air_l_fresh_blk("tgl_", st)
    okr = xa_air_l_guard_ok_blk("tgok_", bok0, tail(bl))
    trr = xa_air_l_guard_fail_blk("tgtr_", bfail, tail(okr))
    bok = head(okr)
    btr = head(trr)
    st1 = xa_air_l_emit_plain_vec_guard_br(v, head(bl), btr, tail(trr))
    st2 = xa_air_l_open_blk(head(bl), None, None, st1)
    vvr = xa_air_l_emit1("tgv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", "vec"]]], st2)
    lnr = xa_air_l_emit1("tgln", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), 3]], tail(vvr))
    lck = xa_air_l_emit1("tglk", "b1", "l.eq", [[sym("var"), head(lnr)], [sym("imm-i"), n]], tail(lnr))
    __th_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(lck), bok, btr), tail(lck))
    __th_2 = xa_air_l_finish_guard_blks(bok, btr, bfail, __th_1)
    return cons(head(vvr), __th_2)

# Emit a runtime return guard validating a Wave-T9B length-indexed typed vector (`f64-vec` .. `u8-vec`) of
# exact length `n`: the AIR kind test, then the element count the header stores at +3. The count load runs on
# the refined value, so its offset stays inside that kind's layout window for `xa-air-verify-mod`.
# `bok0`/`bfail` are nil for a standalone guard and name the chain's blocks inside a `(or ...)` union guard.
def xa_air_l_emit_tvec_retguard(v, kind, n, bok0, bfail, st):
    bl = xa_air_l_fresh_blk("tvl_", st)
    okr = xa_air_l_guard_ok_blk("tvok_", bok0, tail(bl))
    trr = xa_air_l_guard_fail_blk("tvtr_", bfail, tail(okr))
    bok = head(okr)
    btr = head(trr)
    kr = xa_air_l_emit1("tvk", "b1", "h.is", [[sym("imm-kind"), kind], [sym("var"), v]], tail(trr))
    st1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(kr), head(bl), btr), tail(kr))
    st2 = xa_air_l_open_blk(head(bl), None, None, st1)
    vvr = xa_air_l_emit1("tvv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", kind]]], st2)
    lnr = xa_air_l_emit1("tvln", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), 3]], tail(vvr))
    lck = xa_air_l_emit1("tvlk", "b1", "l.eq", [[sym("var"), head(lnr)], [sym("imm-i"), n]], tail(lnr))
    __th_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(lck), bok, btr), tail(lck))
    __th_2 = xa_air_l_finish_guard_blks(bok, btr, bfail, __th_1)
    return cons(head(vvr), __th_2)

# Emit a runtime guard validating an ADT value: a plain boxed vector whose slot-0 fixnum tag lies in
# `[base, base + nvars)`. Returns the `vec`-refined value so field reads inside the guarded region stay in bounds.
def xa_air_l_emit_adt_retguard(v, base, nvars, bok0, bfail, st):
    bl = xa_air_l_fresh_blk("agl_", st)
    bt = xa_air_l_fresh_blk("agt_", tail(bl))
    blo = xa_air_l_fresh_blk("aglo_", tail(bt))
    bhi = xa_air_l_fresh_blk("aghi_", tail(blo))
    okr = xa_air_l_guard_ok_blk("agok_", bok0, tail(bhi))
    trr = xa_air_l_guard_fail_blk("agtr_", bfail, tail(okr))
    bok = head(okr)
    btr = head(trr)
    st1 = xa_air_l_emit_plain_vec_guard_br(v, head(bl), btr, tail(trr))
    st2 = xa_air_l_open_blk(head(bl), None, None, st1)
    vvr = xa_air_l_emit1("agv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", "vec"]]], st2)
    lnr = xa_air_l_emit1("agln", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), 3]], tail(vvr))
    lck = xa_air_l_emit1("aglk", "b1", "l.ge", [[sym("var"), head(lnr)], [sym("imm-i"), 1]], tail(lnr))
    st3 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(lck), head(bt), btr), tail(lck))
    st4 = xa_air_l_open_blk(head(bt), None, None, st3)
    t0r = xa_air_l_emit1("agtg", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), head(vvr)], [sym("imm-i"), 11]], st4)
    fkr = xa_air_l_emit1("agfk", "b1", "h.is", [[sym("imm-kind"), "fix"], [sym("var"), head(t0r)]], tail(t0r))
    st5 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(fkr), head(blo), btr), tail(fkr))
    st6 = xa_air_l_open_blk(head(blo), None, None, st5)
    tfr = xa_air_l_emit1("agtf", "val", "h.refine", [[sym("var"), head(t0r)], [sym("imm-fact"), "fix"]], st6)
    cbr = xa_air_l_emit_int(base, tail(tfr))
    g1r = xa_air_l_emit1("agg1", "b1", "h.fx.ge", [[sym("var"), head(tfr)], [sym("var"), head(cbr)]], tail(cbr))
    st7 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(g1r), head(bhi), btr), tail(g1r))
    st8 = xa_air_l_open_blk(head(bhi), None, None, st7)
    cer = xa_air_l_emit_int(al_wrap((base + nvars)), st8)
    g2r = xa_air_l_emit1("agg2", "b1", "h.fx.lt", [[sym("var"), head(tfr)], [sym("var"), head(cer)]], tail(cer))
    __th_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(g2r), bok, btr), tail(g2r))
    __th_2 = xa_air_l_finish_guard_blks(bok, btr, bfail, __th_1)
    return cons(head(vvr), __th_2)

# Emit a runtime guard validating a boxed (`struct`) or raw (`raw-f64-struct` / `raw-i64-struct`) struct value:
# its kind, its exact field count, and its slot-0 tag symbol. The field reads go through an `h.refine` justified
# by the kind test just branched on, so the header and slot offsets stay in bounds for `xa-air-verify-mod` even
# when `v` still carries a disjoint fact such as `(kind pair)` (a union member sees exactly that).
def xa_air_l_emit_struct_retguard(v, gk, bok0, bfail, st):
    is_boxed = al_eq(head(gk), sym("struct"))
    kstr = ("raw-f64-struct" if al_eq(head(gk), sym("raw-f64-struct")) else ("raw-i64-struct" if al_eq(head(gk), sym("raw-i64-struct")) else "vec"))
    nf = nth(1, gk)
    tsym_str = nth(2, gk)
    bl = xa_air_l_fresh_blk("sgl_", st)
    bt = xa_air_l_fresh_blk("sgt_", tail(bl))
    okr = xa_air_l_guard_ok_blk("sgok_", bok0, tail(bt))
    trr = xa_air_l_guard_fail_blk("sgtr_", bfail, tail(okr))
    bok = head(okr)
    btr = head(trr)
    st1 = (
        xa_air_l_emit_plain_vec_guard_br(v, head(bl), btr, tail(trr))
        if al_truthy(is_boxed)
        else (
            lambda kr:
                xa_air_l_close_blk(xa_air_l_emit_br_plain(head(kr), head(bl), btr), tail(kr))
        )(xa_air_l_emit1("sgk", "b1", "h.is", [[sym("imm-kind"), kstr], [sym("var"), v]], tail(trr)))
    )
    st2 = xa_air_l_open_blk(head(bl), None, None, st1)
    vvr = xa_air_l_emit1("sgv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", kstr]]], st2)
    sv = head(vvr)
    raw_p = al_bool((not al_eq(head(gk), sym("struct"))))
    lck = (
        (
            lambda hdr:
                (
                    lambda szr:
                        xa_air_l_emit1("sglk", "b1", "l.eq", [[sym("var"), head(szr)], [sym("imm-i"), al_wrap((8 * al_wrap((nf + 2))))]], tail(szr))
                )(xa_air_l_emit1("sgsz", "i64", "l.shr", [[sym("var"), head(hdr)], [sym("imm-i"), 8]], tail(hdr)))
        )(xa_air_l_emit1("sghd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), sv], [sym("imm-i"), -5]], tail(vvr)))
        if al_truthy(raw_p)
        else (
            lambda lnr:
                xa_air_l_emit1("sglk", "b1", "l.eq", [[sym("var"), head(lnr)], [sym("imm-i"), al_wrap((nf + 1))]], tail(lnr))
        )(xa_air_l_emit1("sgln", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), sv], [sym("imm-i"), 3]], tail(vvr)))
    )
    st3 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(lck), head(bt), btr), tail(lck))
    st4 = xa_air_l_open_blk(head(bt), None, None, st3)
    t0r = xa_air_l_emit1("sgt0", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), sv], [sym("imm-i"), (3 if al_truthy(raw_p) else 11)]], st4)
    tgr = xa_air_l_quote_eval(string_to_symbol(tsym_str), tail(t0r))
    tck = xa_air_l_emit1("sgtk", "b1", "h.eq", [[sym("var"), head(t0r)], [sym("var"), head(tgr)]], tail(tgr))
    __th_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(tck), bok, btr), tail(tck))
    __th_2 = xa_air_l_finish_guard_blks(bok, btr, bfail, __th_1)
    return cons(sv, __th_2)

# Emit one non-optional return-type guard (scalar `h.check`, boxed/raw struct, ADT, `pvec`, `tup`, or `(or ...)`
# union) on `v`; a nested `(opt ...)` descriptor goes back through the nullable wrapper.
def xa_air_l_emit_one_retguard_nonopt(v, gk0, st):
    gk = xa_air_l_gk_expand(gk0)
    if stringp(gk):
        return xa_air_l_emit1("rg", "val", "h.check", [[sym("imm-kind"), gk], [sym("var"), v]], st)
    elif al_truthy(xa_air_l_gk_or_p(gk)):
        return xa_air_l_emit_or_retguard(v, tail(gk), st)
    elif (pairp(gk) and al_eq(head(gk), sym("opt"))):
        return xa_air_l_emit_one_retguard(v, gk, st)
    elif (pairp(gk) and al_eq(head(gk), sym("adt"))):
        return xa_air_l_emit_adt_retguard(v, nth(1, gk), nth(2, gk), None, None, st)
    elif (pairp(gk) and
        (al_eq(head(gk), sym("struct")) or
            al_eq(head(gk), sym("raw-f64-struct")) or
            al_eq(head(gk), sym("raw-i64-struct")))):
        return xa_air_l_emit_struct_retguard(v, gk, None, None, st)
    elif (pairp(gk) and al_eq(head(gk), sym("pvec"))):
        return xa_air_l_emit_pvec_retguard(v, None, None, st)
    elif (pairp(gk) and al_eq(head(gk), sym("tup"))):
        return xa_air_l_emit_tup_retguard(v, nth(1, gk), None, None, st)
    elif al_truthy(xa_air_l_gk_tvec_p(gk)):
        return xa_air_l_emit_tvec_retguard(v, nth(1, gk), nth(2, gk), None, None, st)
    else:
        return cons(v, st)

# True for a union guard descriptor `(cons 'or members)`: the value must satisfy at least one member.
def xa_air_l_gk_or_p(gk):
    return (pairp(gk) and al_eq(head(gk), sym("or")))

# True for the `int` guard descriptor (spelled `int` or `integer` in source): the Alien integer type, whose
# values are the 61-bit tagged fixnums and the heap BigInts alike, never an `f64`. It is kept as a descriptor
# string rather than an AIR kind because no single header kind covers both representations, so the closed-world
# analysis can still reason about it while `xa-air-l-gk-expand` turns it into a test at every emission site.
def xa_air_l_gk_int_p(gk):
    return (stringp(gk) and (al_equal(gk, "int") or al_equal(gk, "integer")))

# Expand a scalar guard descriptor into one an emitter can lower directly: `int` becomes the `(or fix bigint)`
# union matching `integerp` (a BigInt argument must never trap), `num` the `number` kind matching `numberp`
# (fixnum, BigInt or `f64`), and every other descriptor passes through untouched. Both expansions use only
# kinds `h.is` already lowers, so x86-64 and AArch64, `-O1` and `-O2` enforce the identical test.
def xa_air_l_gk_expand(gk):
    if al_truthy(xa_air_l_gk_int_p(gk)):
        return [sym("or"), "fix", "bigint"]
    elif (stringp(gk) and al_equal(gk, "num")):
        return "number"
    else:
        return gk

# True for the kinds the `int` guard accepts: a tagged fixnum or a heap BigInt (never `f64`).
def xa_air_l_int_kind_p(k):
    return (al_equal(k, "fix") or al_equal(k, "bigint"))

# True for the head symbol of a composite guard descriptor, so a descriptor carried as the cdr of a dotted
# `(cons 'opt inner)` is recognized as the whole inner descriptor and never read as a one-element list.
def xa_air_l_gk_head_p(h):
    return (
        al_eq(h, sym("or")) or
        (
            al_eq(h, sym("opt")) or
            (
                al_eq(h, sym("pvec")) or
                (
                    al_eq(h, sym("tup")) or
                    (
                        al_eq(h, sym("adt")) or
                        (
                            al_eq(h, sym("tvec")) or
                            (
                                al_eq(h, sym("struct")) or
                                (al_eq(h, sym("raw-f64-struct")) or al_eq(h, sym("raw-i64-struct")))
                            )
                        )
                    )
                )
            )
        )
    )

# Inner descriptor of a nullable guard descriptor, accepting the canonical `(list 'opt inner)` spelling and the
# dotted `(cons 'opt inner)` one a normalized `(? T)` type carries.
def xa_air_l_gk_opt_inner(gk):
    d = tail(gk)
    if (not pairp(d)):
        return d
    elif al_truthy(xa_air_l_gk_head_p(head(d))):
        return d
    elif (tail(d) is None):
        return head(d)
    else:
        return d

# True for an AIR kind name `h.is` can test (exactly the names `xa-air-h2l-kind-spec` lowers); an unknown name
# would lower to a constant-false test, so a guard naming one is elided instead of rejecting every value.
def xa_air_l_kind_testable_p(k):
    return (stringp(k) and al_bool((not (xa_air_h2l_kind_spec(k) is None))))

# Emit an unconditional jump to `blk`, used when a guard descriptor carries no runtime check.
def xa_air_l_emit_guard_jump(v, blk, st):
    return cons(v, xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), blk, None]], None, None), st))

# Emit a scalar kind test on `v` branching to `bok` or `bfail` (the non-trapping `h.is` form of `h.check`).
def xa_air_l_emit_kind_test_br(v, k, bok, bfail, st):
    if (xa_air_l_kind_testable_p(k) is None):
        return xa_air_l_emit_guard_jump(v, bok, st)
    else:
        kr = xa_air_l_emit1("mgk", "b1", "h.is", [[sym("imm-kind"), k], [sym("var"), v]], st)
        return cons(v, xa_air_l_close_blk(xa_air_l_emit_br_plain(head(kr), bok, bfail), tail(kr)))

# Emit a nullable guard test: `nil` short-circuits to `bok`, any other value must satisfy `inner`.
def xa_air_l_emit_opt_test_br(v, inner, bok, bfail, st):
    knil = xa_air_l_emit1("ogn", "b1", "h.null?", [[sym("var"), v]], st)
    bchk = xa_air_l_fresh_blk("ogc_", tail(knil))
    st1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(knil), bok, head(bchk)), tail(bchk))
    return xa_air_l_emit_guard_test_br(v, inner, bok, bfail, xa_air_l_open_blk(head(bchk), None, None, st1))

# Emit one guard descriptor as a test on `v` branching to `bok` (passes) or `bfail` (fails), never trapping:
# the building block union members chain through. An unrecognized descriptor jumps to `bok` (no check).
def xa_air_l_emit_guard_test_br(v, gk0, bok, bfail, st):
    gk = xa_air_l_gk_expand(gk0)
    if al_equal(gk, 1):
        return xa_air_l_emit_kind_test_br(v, "fix", bok, bfail, st)
    elif stringp(gk):
        return xa_air_l_emit_kind_test_br(v, gk, bok, bfail, st)
    elif (not pairp(gk)):
        return xa_air_l_emit_guard_jump(v, bok, st)
    elif al_eq(head(gk), sym("or")):
        return xa_air_l_emit_or_members_br(v, tail(gk), bok, bfail, st)
    elif al_eq(head(gk), sym("opt")):
        return xa_air_l_emit_opt_test_br(v, xa_air_l_gk_opt_inner(gk), bok, bfail, st)
    elif al_eq(head(gk), sym("adt")):
        return xa_air_l_emit_adt_retguard(v, nth(1, gk), nth(2, gk), bok, bfail, st)
    elif (al_eq(head(gk), sym("struct")) or
        al_eq(head(gk), sym("raw-f64-struct")) or
        al_eq(head(gk), sym("raw-i64-struct"))):
        return xa_air_l_emit_struct_retguard(v, gk, bok, bfail, st)
    elif al_eq(head(gk), sym("pvec")):
        return xa_air_l_emit_pvec_retguard(v, bok, bfail, st)
    elif al_eq(head(gk), sym("tup")):
        return xa_air_l_emit_tup_retguard(v, nth(1, gk), bok, bfail, st)
    elif al_eq(head(gk), sym("tvec")):
        return xa_air_l_emit_tvec_retguard(v, nth(1, gk), nth(2, gk), bok, bfail, st)
    else:
        return xa_air_l_emit_guard_jump(v, bok, st)

# Emit a short-circuiting chain of union member tests: the first member that accepts `v` jumps to `bok`, and
# the last member's failure falls through to `bfail`. An empty member list carries no check.
def xa_air_l_emit_or_members_br(v, ms, bok, bfail, st):
    if (ms is None):
        return xa_air_l_emit_guard_jump(v, bok, st)
    elif (tail(ms) is None):
        return xa_air_l_emit_guard_test_br(v, head(ms), bok, bfail, st)
    else:
        bn = xa_air_l_fresh_blk("orn_", st)
        r = xa_air_l_emit_guard_test_br(v, head(ms), bok, head(bn), tail(bn))
        return xa_air_l_emit_or_members_br(v, tail(ms), bok, bfail, xa_air_l_open_blk(head(bn), None, None, tail(r)))

# Emit a union return guard: `v` must satisfy at least one member descriptor, else it raises `Type error`.
# The result keeps the unrefined value because each member proves a different kind on its own edge.
def xa_air_l_emit_or_retguard(v, ms, st):
    bok = xa_air_l_fresh_blk("orok_", st)
    btr = xa_air_l_fresh_blk("ortr_", tail(bok))
    r = xa_air_l_emit_or_members_br(v, ms, head(bok), head(btr), tail(btr))
    __th_1 = tail(r)
    __th_2 = xa_air_l_open_blk(head(btr), None, ["cold"], __th_1)
    __th_3 = xa_air_l_close_blk(xa_air_mk_term("trap", [[sym("imm-sym"), "type"]], None, None), __th_2)
    __th_4 = xa_air_l_open_blk(head(bok), None, None, __th_3)
    return cons(v, __th_4)

# Emit one return-type guard on `v`, handling optional `(? T)` (`(opt inner-gk)`) by short-circuiting `nil`.
def xa_air_l_emit_one_retguard(v, gk, st):
    if (pairp(gk) and al_eq(head(gk), sym("opt"))):
        knil = xa_air_l_emit1("ogn", "b1", "h.null?", [[sym("var"), v]], st)
        bchk = xa_air_l_fresh_blk("ogc_", tail(knil))
        bok = xa_air_l_fresh_blk("ogok_", tail(bchk))
        st1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(knil), head(bok), head(bchk)), tail(bok))
        st2 = xa_air_l_open_blk(head(bchk), None, None, st1)
        ir = xa_air_l_emit_one_retguard_nonopt(v, xa_air_l_gk_opt_inner(gk), st2)
        __th_1 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), head(bok), None]], None, None), tail(ir))
        __th_2 = xa_air_l_open_blk(head(bok), None, None, __th_1)
        return cons(v, __th_2)
    else:
        return xa_air_l_emit_one_retguard_nonopt(v, gk, st)

# Emit a full AIR-H return guard validating all `xa-pvec-ok-p` invariants (N-10) on value `v`:
# 5-slot plain vec tagged `'__pvec`, fixnum `cnt >= 0`, fixnum `shift` in `{5,10,...,60}`,
# 32-slot `tail` vec, and `nil` or 32-slot `root` vec. `bok0`/`bfail` name the chain's blocks when this is
# one member of a `(or ...)` union guard, and are nil for a standalone trapping guard.
def xa_air_l_emit_pvec_retguard(v, bok0, bfail, st):
    bl = xa_air_l_fresh_blk("pvl_", st)
    bt = xa_air_l_fresh_blk("pvt_", tail(bl))
    bc = xa_air_l_fresh_blk("pvc_", tail(bt))
    bcg = xa_air_l_fresh_blk("pvcg_", tail(bc))
    bs = xa_air_l_fresh_blk("pvs_", tail(bcg))
    bsg = xa_air_l_fresh_blk("pvsg_", tail(bs))
    bsl = xa_air_l_fresh_blk("pvsl_", tail(bsg))
    bsm = xa_air_l_fresh_blk("pvsm_", tail(bsl))
    btl = xa_air_l_fresh_blk("pvtl_", tail(bsm))
    btll = xa_air_l_fresh_blk("pvtll_", tail(btl))
    br = xa_air_l_fresh_blk("pvr_", tail(btll))
    brv = xa_air_l_fresh_blk("pvrv_", tail(br))
    brvl = xa_air_l_fresh_blk("pvrvl_", tail(brv))
    okr = xa_air_l_guard_ok_blk("pvok_", bok0, tail(brvl))
    trr = xa_air_l_guard_fail_blk("pvtr_", bfail, tail(okr))
    bok = head(okr)
    btr = head(trr)
    st1 = xa_air_l_emit_plain_vec_guard_br(v, head(bl), btr, tail(trr))
    st2 = xa_air_l_open_blk(head(bl), None, None, st1)
    lnr = xa_air_l_emit1("pvln", "val", "h.vec.len", [[sym("var"), v]], st2)
    c5 = xa_air_l_emit_int(5, tail(lnr))
    lck = xa_air_l_emit1("pvlk", "b1", "h.fx.eq", [[sym("var"), head(lnr)], [sym("var"), head(c5)]], tail(c5))
    st3 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(lck), head(bt), btr), tail(lck))
    st4 = xa_air_l_open_blk(head(bt), None, None, st3)
    c0 = xa_air_l_emit_int(0, st4)
    t0r = xa_air_l_emit1("pvt0", "val", "h.vec.ref", [[sym("var"), v], [sym("var"), head(c0)]], tail(c0))
    tgr = xa_air_l_quote_eval(sym("__pvec"), tail(t0r))
    tck = xa_air_l_emit1("pvtk", "b1", "h.eq", [[sym("var"), head(t0r)], [sym("var"), head(tgr)]], tail(tgr))
    st5 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(tck), head(bc), btr), tail(tck))
    st6 = xa_air_l_open_blk(head(bc), None, None, st5)
    c1 = xa_air_l_emit_int(1, st6)
    cntr = xa_air_l_emit1("pvcnt", "val", "h.vec.ref", [[sym("var"), v], [sym("var"), head(c1)]], tail(c1))
    cfix = xa_air_l_emit1("pvcf", "b1", "h.is", [[sym("imm-kind"), "fix"], [sym("var"), head(cntr)]], tail(cntr))
    st7 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(cfix), head(bcg), btr), tail(cfix))
    st8 = xa_air_l_open_blk(head(bcg), None, None, st7)
    z0 = xa_air_l_emit_int(0, st8)
    cge = xa_air_l_emit1("pvcg", "b1", "h.fx.ge", [[sym("var"), head(cntr)], [sym("var"), head(z0)]], tail(z0))
    st9 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(cge), head(bs), btr), tail(cge))
    st10 = xa_air_l_open_blk(head(bs), None, None, st9)
    c2 = xa_air_l_emit_int(2, st10)
    shfr = xa_air_l_emit1("pvshf", "val", "h.vec.ref", [[sym("var"), v], [sym("var"), head(c2)]], tail(c2))
    sfix = xa_air_l_emit1("pvsf", "b1", "h.is", [[sym("imm-kind"), "fix"], [sym("var"), head(shfr)]], tail(shfr))
    st11 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(sfix), head(bsg), btr), tail(sfix))
    st12 = xa_air_l_open_blk(head(bsg), None, None, st11)
    k5 = xa_air_l_emit_int(5, st12)
    sge5 = xa_air_l_emit1("pvsg5", "b1", "h.fx.ge", [[sym("var"), head(shfr)], [sym("var"), head(k5)]], tail(k5))
    st13 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(sge5), head(bsl), btr), tail(sge5))
    st14 = xa_air_l_open_blk(head(bsl), None, None, st13)
    k60 = xa_air_l_emit_int(60, st14)
    sle60 = xa_air_l_emit1("pvsl60", "b1", "h.fx.le", [[sym("var"), head(shfr)], [sym("var"), head(k60)]], tail(k60))
    st15 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(sle60), head(bsm), btr), tail(sle60))
    st16 = xa_air_l_open_blk(head(bsm), None, None, st15)
    k60b = xa_air_l_emit_int(60, st16)
    seq60 = xa_air_l_emit1("pvse60", "b1", "h.fx.eq", [[sym("var"), head(shfr)], [sym("var"), head(k60b)]], tail(k60b))
    bmask = xa_air_l_fresh_blk("pvmk_", tail(seq60))
    st17 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(seq60), head(btl), head(bmask)), tail(bmask))
    st18 = xa_air_l_open_blk(head(bmask), None, None, st17)
    km = xa_air_l_emit_int(37191016277640224, st18)
    k1 = xa_air_l_emit_int(1, tail(km))
    shr1 = xa_air_l_emit1("pvshr", "val", "h.fx.shr", [[sym("var"), head(km)], [sym("var"), head(shfr)]], tail(k1))
    and1 = xa_air_l_emit1("pvand", "val", "h.fx.and", [[sym("var"), head(shr1)], [sym("var"), head(k1)]], tail(shr1))
    meq1 = xa_air_l_emit1("pvmeq", "b1", "h.fx.eq", [[sym("var"), head(and1)], [sym("var"), head(k1)]], tail(and1))
    st19 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(meq1), head(btl), btr), tail(meq1))
    st20 = xa_air_l_open_blk(head(btl), None, None, st19)
    c4 = xa_air_l_emit_int(4, st20)
    tlr = xa_air_l_emit1("pvtl", "val", "h.vec.ref", [[sym("var"), v], [sym("var"), head(c4)]], tail(c4))
    tlvec = xa_air_l_emit1("pvtlv", "b1", "h.is", [[sym("imm-kind"), "vec"], [sym("var"), head(tlr)]], tail(tlr))
    st21 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(tlvec), head(btll), btr), tail(tlvec))
    st22 = xa_air_l_open_blk(head(btll), None, None, st21)
    tlln = xa_air_l_emit1("pvtll", "val", "h.vec.len", [[sym("var"), head(tlr)]], st22)
    k32a = xa_air_l_emit_int(32, tail(tlln))
    tllck = xa_air_l_emit1("pvtlk", "b1", "h.fx.eq", [[sym("var"), head(tlln)], [sym("var"), head(k32a)]], tail(k32a))
    st23 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(tllck), head(br), btr), tail(tllck))
    st24 = xa_air_l_open_blk(head(br), None, None, st23)
    c3 = xa_air_l_emit_int(3, st24)
    rtr = xa_air_l_emit1("pvrt", "val", "h.vec.ref", [[sym("var"), v], [sym("var"), head(c3)]], tail(c3))
    rtnil = xa_air_l_emit1("pvrn", "b1", "h.null?", [[sym("var"), head(rtr)]], tail(rtr))
    st25 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(rtnil), bok, head(brv)), tail(rtnil))
    st26 = xa_air_l_open_blk(head(brv), None, None, st25)
    rtvec = xa_air_l_emit1("pvrv", "b1", "h.is", [[sym("imm-kind"), "vec"], [sym("var"), head(rtr)]], st26)
    st27 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(rtvec), head(brvl), btr), tail(rtvec))
    st28 = xa_air_l_open_blk(head(brvl), None, None, st27)
    rtln = xa_air_l_emit1("pvrl", "val", "h.vec.len", [[sym("var"), head(rtr)]], st28)
    k32b = xa_air_l_emit_int(32, tail(rtln))
    rtlck = xa_air_l_emit1("pvrlk", "b1", "h.fx.eq", [[sym("var"), head(rtln)], [sym("var"), head(k32b)]], tail(k32b))
    __th_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(rtlck), bok, btr), tail(rtlck))
    __th_2 = xa_air_l_finish_guard_blks(bok, btr, bfail, __th_1)
    return cons(v, __th_2)

# Emit return type guards for each non-nil guard slot before a function returns.
def xa_air_l_apply_retguards_loop(rvars, rguards, st, acc):
    if ((rvars is None) or (rguards is None)):
        return cons(xa_rev_prepend(acc, rvars), st)
    elif (head(rguards) is None):
        return xa_air_l_apply_retguards_loop(tail(rvars), tail(rguards), st, cons(head(rvars), acc))
    else:
        r = xa_air_l_emit_one_retguard(head(rvars), head(rguards), st)
        return xa_air_l_apply_retguards_loop(tail(rvars), tail(rguards), tail(r), cons(head(r), acc))

# Classify the current function's tail-call return guard for `rt_tail_guard`: nil (var-results, direct tailcall),
# `"any"` (MV truncation only), `"<kind>"` (primitive type guard + truncation, which `(pid M)` normalizes into),
# or `'unsupported` (struct/ADT/`pvec`/tuple/union/MV, all composite checks that need a full post-call guard).
def xa_air_l_tail_retguard_kind(st):
    rcnt = xa_air_l_st_retcnt(st)
    rguards = xa_air_l_st_retguards(st)
    if ((rcnt < 0) and (rguards is None)):
        return None
    elif al_num_eq(rcnt, 1):
        if (rguards is None):
            return "any"
        elif (tail(rguards) is None):
            g0 = head(rguards)
            if (g0 is None):
                return "any"
            elif al_equal(g0, "strbuf"):
                return sym("unsupported")
            elif al_truthy(xa_air_l_gk_int_p(g0)):
                return sym("unsupported")
            elif stringp(g0):
                return g0
            else:
                return sym("unsupported")
        else:
            return sym("unsupported")
    else:
        return sym("unsupported")

# Extract the static or dynamic (`"call"` / join / handler) result-count metadata carried by a lowered
# value result.
def xa_air_l_result_count(vres):
    count = nth(3, vres)
    if (not (count is None)):
        return count
    elif al_eq(head(vres), sym("ok")):
        return 1
    else:
        return xa_list_len(nth(1, vres))

# Emit `h.catch.exit` on normal or local-return exit from `catch-return`, attaching result-count
# metadata for multi-value handlers.
def xa_air_l_emit_catch_exit(handler, vres, st):
    if (handler is None):
        return xa_air_l_emit_0("h.catch.exit", None, st)
    else:
        count = xa_air_l_result_count(vres)
        args = ([[sym("var"), head(nth(1, vres))]] if al_equal(count, "call") else None)
        attrs = [["catch-result-count", count]]
        return xa_air_l_emit_inst(xa_air_mk_inst(None, "h.catch.exit", args, None, None, attrs), st)

# Coerce a lowered expression result to the caller's expected value arity, or emit return guards and
# close the block with `ret` in tail position.
def xa_air_l_finish_val(vres, in_tail, want_mv, st):
    if (al_eq(head(vres), sym("err")) or al_eq(head(vres), sym("term"))):
        return cons(vres, st)
    elif (in_tail is None):
        tag = head(vres)
        if (al_eq(tag, sym("ok")) and (want_mv > 1)):
            pr = xa_air_l_pad_vals_loop([nth(1, vres)], want_mv, st, None)
            return cons([sym("mv"), head(pr), None, 1], tail(pr))
        elif (al_eq(tag, sym("mv")) and al_num_eq(want_mv, 1)):
            vs = nth(1, vres)
            if pairp(vs):
                return cons([sym("ok"), head(vs)], st)
            else:
                nr = xa_air_l_emit_nil(st)
                return cons([sym("ok"), head(nr)], tail(nr))
        else:
            return cons(vres, st)
    else:
        rcnt = xa_air_l_st_retcnt(st)
        vs = ([nth(1, vres)] if al_eq(head(vres), sym("ok")) else nth(1, vres))
        pr = (cons(vs, st) if (rcnt < 0) else (xa_air_l_pad_vals_loop(vs, rcnt, st, None) if (xa_list_len(vs) < rcnt) else cons(xa_air_l_take_n(vs, rcnt, None), st)))
        rguards = xa_air_l_st_retguards(st)
        gr0 = (pr if (rguards is None) else xa_air_l_apply_retguards_loop(head(pr), rguards, tail(pr), None))
        gr = (
            (
                lambda u:
                    cons([head(u)], tail(u))
            )(xa_air_l_emit1("ur", "f64", "h.f64.unbox", [[sym("var"), head(head(gr0))]], tail(gr0)))
            if (al_num_eq(rcnt, 1) and pairp(head(gr0)) and al_equal(xa_air_l_rcc_cur_rty(tail(gr0)), "f64"))
            else gr0
        )
        rvars = head(gr)
        st1 = tail(gr)
        attrs = (
            (nth(2, vres) if (nth(3, vres) is None) else [["catch-result-count", nth(3, vres)]])
            if (rcnt < 0)
            else None
        )
        term = xa_air_mk_term("ret", xa_air_l_map_vars(rvars, None), None, attrs)
        return cons([sym("term")], xa_air_l_close_blk(term, st1))

# True when every non-nil caller return guard slot is implied by the callee's own (identical) declared guard,
# i.e. a tail call may skip the caller's guard because the callee checks its result itself.
def xa_air_l_ret_guards_covered_p(caller, callee):
    if (caller is None):
        return True
    elif (callee is None):
        return None
    elif ((head(caller) is None) or al_equal(head(caller), head(callee))):
        return xa_air_l_ret_guards_covered_p(tail(caller), tail(callee))
    else:
        return None

# Finalize a lowered expression value for the current tail/multi-value context and invoke the
# continuation machine.
def xa_air_l_return(vres, in_tail, want_mv, kstk, st):
    fr = xa_air_l_finish_val(vres, in_tail, want_mv, st)
    return xa_air_l_cont(head(fr), kstk, tail(fr))

# Emit a `jump` to a control-flow join block, attaching `catch-result-count` when joining multi-value results.
def xa_air_l_jump_result(jblk, vals, vres, want_mv, st):
    jump = xa_air_l_jump_term(jblk, vals, st)
    if (want_mv <= 1):
        return jump
    else:
        return xa_air_mk_term(
            "jump",
            xa_air_term_args(jump),
            None,
            [["catch-result-count", xa_air_l_result_count(vres)]]
        )

# Open a control-flow join block with fresh result parameters (plus mutable threads) and continue with
# its merged value(s).
def xa_air_l_open_join_return(jblk, want_mv, in_tail, rem, st):
    vr = xa_air_l_fresh_vals_loop("mr_", want_mv, st, None)
    pnames = head(vr)
    jparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(pnames, None), None)
    st1 = xa_air_l_open_blk_mut(jblk, jparams, None, tail(vr))
    return xa_air_l_return((
        [sym("ok"), head(pnames)]
        if al_num_eq(want_mv, 1)
        else [sym("mv"), pnames, None, ["join", jblk]]
    ), in_tail, want_mv, rem, st1)

# Normalize an `(ok v)` or `(mv vs ...)` result to an exact list of `want-n` SSA variables, padding with
# `nil` or truncating.
def xa_air_l_res_to_vars(vres, want_n, st):
    vs = ([nth(1, vres)] if al_eq(head(vres), sym("ok")) else nth(1, vres))
    n = xa_list_len(vs)
    if al_num_eq(n, want_n):
        return cons(vs, st)
    elif (n < want_n):
        return xa_air_l_pad_vals_loop(vs, want_n, st, None)
    else:
        return cons(xa_air_l_take_n(vs, want_n, None), st)

# Check whether indirect closure calls may be marked `pure`: the per-function declared caps lack `!dyn`
# (bit 256) AND either the module-wide pure-clo flag is set or the capability checker already verified
# this module (pureclop = `'caps-verified`), so per-function declared caps are authoritative.
def xa_air_l_pure_clo_ok_p(st):
    return (
        al_bool((not (xa_air_l_st_pureclop(st) is None))) and
        al_bool(al_num_eq((xa_air_l_st_fncaps(st) & 256), 0))
    )

# Return `((pure t))` when closure calls are statically known pure, otherwise `nil`.
def xa_air_l_clo_call_attrs(st):
    if al_truthy(xa_air_l_pure_clo_ok_p(st)):
        return [["pure", True]]
    else:
        return None

# Recognize a `case` catch-all clause key (`t` or `else`).
def xa_air_l_is_case_default_p(hd):
    return (al_eq(hd, True) or (symbolp(hd) and al_equal(symbol_to_string(hd), "else")))

# Recognize an unshadowed `cond` default clause test (`t`, `else`, or `otherwise`).
def xa_air_l_is_cond_default_p(tst, env, fn_sigs):
    return al_or(
        (xa_air_l_kw_free_p("t", env, fn_sigs) if al_eq(tst, True) else None),
        lambda: al_or(
            (
                (xa_air_l_kw_free_p("else", env, fn_sigs) if al_equal(symbol_to_string(tst), "else") else None)
                if symbolp(tst)
                else None
            ),
            lambda: (
                (
                    xa_air_l_kw_free_p("otherwise", env, fn_sigs)
                    if al_equal(symbol_to_string(tst), "otherwise")
                    else None
                )
                if symbolp(tst)
                else None
            )
        )
    )

# Emit `n` nested `h.arena.exit` instructions along a local `return-val` exit, promoting surviving
# result values out of each arena.
def xa_air_l_unwind_arenas_loop(n, vars, st):
    if (n <= 0):
        return cons(vars, st)
    elif (vars is None):
        nr = xa_air_l_emit_nil(st)
        er = xa_air_l_emit1("ev", "val", "h.arena.exit", [[sym("var"), head(nr)]], tail(nr))
        return xa_air_l_unwind_arenas_loop(al_wrap((n - 1)), None, tail(er))
    else:
        er = xa_air_l_emit_mv("ev", xa_list_len(vars), "h.arena.exit", xa_air_l_map_vars(vars, None), None, st)
        return xa_air_l_unwind_arenas_loop(al_wrap((n - 1)), head(er), tail(er))

# Lower a sequential expression list (`progn`/body), discarding non-final results and forwarding tail/MV
# context to the last form.
def xa_air_l_eval_seq(exprs, env, in_tail, want_mv, kstk, st):
    if (exprs is None):
        nr = xa_air_l_emit_nil(st)
        return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
    elif (tail(exprs) is None):
        return xa_air_l_eval(head(exprs), env, in_tail, want_mv, kstk, st)
    else:
        return xa_air_l_eval(head(exprs), env, None, 1, cons([sym("seq"), tail(exprs), env, in_tail, want_mv], kstk), st)

# Check whether `args` of an `and` condition is the exact shadow-proof 61-bit fixnum guard pattern
# `((__xa_b_numberp x) (__xa_b_not (__xa_b_f64p x)) (__xa_b_>= x -2^60) (__xa_b_<= x 2^60-1))`, returning `x` or nil.
def xa_air_l_cond_fixnum_and_sym(args):
    if (not al_num_eq(xa_list_len(args), 4)):
        return None
    else:
        c0 = nth(0, args)
        if (not (pairp(c0) and
            al_truthy(xa_air_proper_list_p(c0)) and
            al_num_eq(xa_list_len(c0), 2) and
            al_truthy(xa_air_l_sym_eq(head(c0), "__xa_b_numberp")) and
            symbolp(nth(1, c0)) and
            (not (nth(1, c0) is None)) and
            (not al_eq(nth(1, c0), True)))):
            return None
        else:
            vs = nth(1, c0)
            c_nf = nth(1, args)
            c_lo = nth(2, args)
            c_hi = nth(3, args)
            if (pairp(c_nf) and
                al_truthy(xa_air_proper_list_p(c_nf)) and
                al_num_eq(xa_list_len(c_nf), 2) and
                al_truthy(xa_air_l_sym_eq(head(c_nf), "__xa_b_not")) and
                al_truthy((
                    lambda nf1:
                        (
                            (
                                (
                                    (al_eq(nth(1, nf1), vs) if al_truthy(xa_air_l_sym_eq(head(nf1), "__xa_b_f64p")) else None)
                                    if al_num_eq(xa_list_len(nf1), 2)
                                    else None
                                )
                                if al_truthy(xa_air_proper_list_p(nf1))
                                else None
                            )
                            if pairp(nf1)
                            else None
                        )
                )(nth(1, c_nf))) and
                pairp(c_lo) and
                al_truthy(xa_air_proper_list_p(c_lo)) and
                al_num_eq(xa_list_len(c_lo), 3) and
                al_truthy(xa_air_l_sym_eq(head(c_lo), "__xa_b_>=")) and
                al_eq(nth(1, c_lo), vs) and
                al_equal(nth(2, c_lo), -1152921504606846976) and
                pairp(c_hi) and
                al_truthy(xa_air_proper_list_p(c_hi)) and
                al_num_eq(xa_list_len(c_hi), 3) and
                al_truthy(xa_air_l_sym_eq(head(c_hi), "__xa_b_<=")) and
                al_eq(nth(1, c_hi), vs) and
                al_equal(nth(2, c_hi), 1152921504606846975)):
                return vs
            else:
                return None

# Return the immutable lexical variable name of symbol expression `e` when `allow` is true, else nil.
def xa_air_l_cond_ref_sym(allow, e, env):
    if (al_truthy(allow) and symbolp(e) and (not (e is None)) and (not al_eq(e, True))):
        sn = symbol_to_string(e)
        vh = xa_sb_get_val(sn, env)
        if stringp(vh):
            return sn
        else:
            return None
    else:
        return None

# Return the proven non-nil refinement kind of an elided `opt:<inner>` parameter named by symbol `e`, else nil.
def xa_air_l_known_opt_kind(e, env, st):
    fb = xa_air_l_st_fbip(st)
    if ((not pairp(fb)) or
        (not pairp(tail(fb))) or
        (not pairp(tail(tail(fb)))) or
        (not symbolp(e)) or
        (e is None) or
        al_eq(e, True)):
        return None
    else:
        km = nth(2, fb)
        vh = xa_sb_get_val(symbol_to_string(e), env)
        hit = (xa_sb_get_val(vh, km) if (stringp(vh) and (not (km is None))) else None)
        if (pairp(hit) and al_eq(head(hit), sym("opt"))):
            return tail(hit)
        else:
            return None

# Lower a boolean condition directly into control-flow branches
# (`and`/`or`/`not`/`null`/comparisons/`h.is`/plain-vec/raw-struct) with type-refinement propagation.
def xa_air_l_eval_cond(test, env, true_blk, false_blk, allow_t, allow_f, kstk, st):
    if (not (pairp(test) and al_truthy(xa_air_proper_list_p(test)) and symbolp(head(test)))):
        okind = (xa_air_l_known_opt_kind(test, env, st) if al_truthy(allow_t) else None)
        rsym = (None if (okind is None) else xa_air_l_cond_ref_sym(allow_t, test, env))
        return xa_air_l_eval(test, env, None, 1, cons([sym("cond-val"), true_blk, false_blk, env, rsym, okind], kstk), st)
    else:
        hn0 = symbol_to_string(head(test))
        is_alias = xa_bi_alias_p(hn0)
        hn = (xa_bi_name(hn0) if al_truthy(is_alias) else hn0)
        args = tail(test)
        fn_sigs = xa_air_l_st_fnsigs(st)
        if ((not al_truthy(is_alias)) and al_equal(hn, "and")):
            fx_sym = xa_air_l_cond_fixnum_and_sym(args)
            if (not (fx_sym is None)):
                ref_sym = xa_air_l_cond_ref_sym(allow_t, fx_sym, env)
                return xa_air_l_eval(fx_sym, env, None, 1, cons([sym("cond-is"), "fix", ref_sym, true_blk, false_blk, env], kstk), st)
            elif (args is None):
                st1 = xa_air_l_close_blk(xa_air_l_jump_term(true_blk, None, st), st)
                return xa_air_l_cont([sym("cond-done"), None, True, None, env, env], kstk, st1)
            elif (tail(args) is None):
                return xa_air_l_eval_cond(head(args), env, true_blk, false_blk, allow_t, allow_f, kstk, st)
            else:
                br = xa_air_l_fresh_blk("and_", st)
                nxt = head(br)
                st1 = tail(br)
                return xa_air_l_eval_cond(head(args), env, nxt, false_blk, True, None, cons([sym("cond-and-next"), nxt, tail(args), env, true_blk, false_blk, allow_t, allow_f], kstk), st1)
        elif ((not al_truthy(is_alias)) and al_equal(hn, "or")):
            if (args is None):
                st1 = xa_air_l_close_blk(xa_air_l_jump_term(false_blk, None, st), st)
                return xa_air_l_cont([sym("cond-done"), None, None, True, env, env], kstk, st1)
            elif (tail(args) is None):
                return xa_air_l_eval_cond(head(args), env, true_blk, false_blk, allow_t, allow_f, kstk, st)
            else:
                br = xa_air_l_fresh_blk("or_", st)
                nxt = head(br)
                st1 = tail(br)
                return xa_air_l_eval_cond(head(args), env, true_blk, nxt, None, True, cons([sym("cond-or-next"), nxt, tail(args), env, true_blk, false_blk, allow_t, allow_f], kstk), st1)
        elif ((not al_truthy(is_alias)) and al_equal(hn, "progn")):
            return xa_air_l_eval_cond_body(args, env, true_blk, false_blk, allow_t, allow_f, None, kstk, st)
        elif ((not al_truthy(is_alias)) and
            (al_equal(hn, "let") or al_equal(hn, "let*")) and
            al_truthy(xa_air_l_cond_let_ok_p(al_equal(hn, "let*"), args, st))):
            return xa_air_l_eval_cond_let(al_equal(hn, "let*"), args, env, true_blk, false_blk, allow_t, allow_f, kstk, st)
        elif ((not al_truthy(is_alias)) and
            al_equal(hn, "__xa_plain_vec_p") and
            al_num_eq(xa_list_len(args), 1)):
            a0 = head(args)
            ref_sym = xa_air_l_cond_ref_sym(allow_t, a0, env)
            return xa_air_l_eval(a0, env, None, 1, cons([sym("cond-plain-vec-p"), ref_sym, true_blk, false_blk, env], kstk), st)
        elif ((not al_truthy(is_alias)) and
            (al_equal(hn, "__xa_raw_f64_struct_p") or al_equal(hn, "__xa_raw_i64_struct_p")) and
            al_num_eq(xa_list_len(args), 3) and
            al_truthy((
                lambda nf, tag_sym:
                    (
                        (
                            (
                                (symbolp(tag_sym) if al_truthy(xa_air_l_fixnum_fits((nf + 1))) else None)
                                if (nf >= 0)
                                else None
                            )
                            if (not f64p(nf))
                            else None
                        )
                        if numberp(nf)
                        else None
                    )
            )(nth(1, args), xa_air_l_unwrap_tag_sym(nth(2, args))))):
            sub = (120 if al_equal(hn, "__xa_raw_f64_struct_p") else 152)
            a0 = head(args)
            nf = nth(1, args)
            tag_sym = xa_air_l_unwrap_tag_sym(nth(2, args))
            ref_sym = xa_air_l_cond_ref_sym(allow_t, a0, env)
            return xa_air_l_eval(a0, env, None, 1, cons([sym("cond-raw-struct-p"), sub, nf, tag_sym, ref_sym, true_blk, false_blk, env], kstk), st)
        elif ((not al_truthy(is_alias)) and (not al_truthy(xa_air_l_kw_free_p(hn, env, fn_sigs)))):
            return xa_air_l_eval(test, env, None, 1, cons([sym("cond-val"), true_blk, false_blk, env, None, None], kstk), st)
        elif (al_equal(hn, "not") and al_num_eq(xa_list_len(args), 1)):
            return xa_air_l_eval_cond(head(args), env, false_blk, true_blk, allow_f, allow_t, cons([sym("cond-swap")], kstk), st)
        elif (al_equal(hn, "null") and al_num_eq(xa_list_len(args), 1)):
            a0 = head(args)
            okind = (xa_air_l_known_opt_kind(a0, env, st) if al_truthy(allow_f) else None)
            rsym = (None if (okind is None) else xa_air_l_cond_ref_sym(allow_f, a0, env))
            return xa_air_l_eval(a0, env, None, 1, cons([sym("cond-null"), true_blk, false_blk, env, rsym, okind], kstk), st)
        elif ((not (xa_air_l_cmp_op(hn) is None)) and al_num_eq(xa_list_len(args), 2)):
            cop = xa_air_l_cmp_op(hn)
            return xa_air_l_eval(head(args), env, None, 1, cons([sym("cond-cmp-l"), cop, nth(1, args), env, true_blk, false_blk], kstk), st)
        elif ((not (xa_air_l_pred_kind(hn) is None)) and al_num_eq(xa_list_len(args), 1)):
            pk = xa_air_l_pred_kind(hn)
            a0 = head(args)
            ref_sym = (xa_air_l_cond_ref_sym(allow_t, a0, env) if (not al_equal(pk, "number")) else None)
            return xa_air_l_eval(a0, env, None, 1, cons([sym("cond-is"), pk, ref_sym, true_blk, false_blk, env], kstk), st)
        else:
            return xa_air_l_eval(test, env, None, 1, cons([sym("cond-val"), true_blk, false_blk, env, None, None], kstk), st)

# Lower a `progn`/`let` body in test position: earlier forms as discarded values, the final form as the condition.
# `outer-env` is nil when the body binds nothing (its branch scopes then stand), else the scope of the `let` itself:
# the condition's scopes and refinement mention the `let` names, so the `cond-env-exit` frame reports `outer-env`.
def xa_air_l_eval_cond_body(body, env, true_blk, false_blk, allow_t, allow_f, outer_env, kstk, st):
    if (body is None):
        st1 = xa_air_l_close_blk(xa_air_l_jump_term(false_blk, None, st), st)
        oe = (env if (outer_env is None) else outer_env)
        return xa_air_l_cont([sym("cond-done"), None, None, True, oe, oe], kstk, st1)
    elif (tail(body) is None):
        return xa_air_l_eval_cond(head(body), env, true_blk, false_blk, allow_t, allow_f, (kstk if (outer_env is None) else cons([sym("cond-env-exit"), outer_env], kstk)), st)
    else:
        return xa_air_l_eval(head(body), env, None, 1, cons([sym("cond-seq"), tail(body), env, true_blk, false_blk, allow_t, allow_f, outer_env], kstk), st)

# True for a well-formed `let`/`let*` (proper binding list, every binding parseable, no duplicate `let` names) that
# binds no `__xa_setq`-assigned name (whose mutable slot would add block arguments to the condition's edges).
def xa_air_l_cond_let_ok_p(seq_p, args, st):
    return (
        (
            (
                (
                    seq_p
                    if al_truthy(seq_p)
                    else al_bool((not al_truthy(xa_air_err_p(xa_air_l_check_let_binds(head(args), {})))))
                )
                if al_truthy(xa_air_l_cond_let_binds_ok_p(head(args), xa_air_l_st_setqnames(st)))
                else None
            )
            if al_truthy(xa_air_proper_list_p(head(args)))
            else None
        )
        if pairp(args)
        else None
    )

# True when every binding parses and none of the bound names is in the setq name set `sq`.
def xa_air_l_cond_let_binds_ok_p(bs, sq):
    if (bs is None):
        return True
    else:
        bn = xa_air_l_let_bind_name(head(bs))
        return (
            (
                xa_air_l_cond_let_binds_ok_p(tail(bs), sq)
                if ((sq is None) or (xa_sb_has_p(head(bn), sq) is None))
                else None
            )
            if (not (bn is None))
            else None
        )

# Lower a well-formed `let`/`let*` in test position: bindings evaluate exactly as in value position, then the body
# runs in test position (`xa-air-l-eval-cond-body`) and the branch scopes revert to `env`.
def xa_air_l_eval_cond_let(seq_p, args, env, true_blk, false_blk, allow_t, allow_f, kstk, st):
    bs = head(args)
    body = tail(args)
    if (bs is None):
        return xa_air_l_eval_cond_body(body, env, true_blk, false_blk, allow_t, allow_f, None, kstk, st)
    else:
        b0 = xa_air_l_let_bind_name(head(bs))
        return xa_air_l_eval(nth(1, b0), env, None, 1, cons(
            (
                [sym("cond-letstar-rhs"), head(b0), tail(bs), body, env, true_blk, false_blk, allow_t, allow_f, env]
                if al_truthy(seq_p)
                else [sym("cond-let-rhs"), head(b0), tail(bs), None, body, env, true_blk, false_blk, allow_t, allow_f]
            ),
            kstk
        ), st)

# Emit a chain of `h.null?`/`h.eq`/`h.equal` branches testing a `case` subject against one clause's literal keys.
def xa_air_l_eval_case_keys(keys, subj, hit_blk, next_blk, env, kstk, st):
    if (keys is None):
        st1 = xa_air_l_close_blk(xa_air_l_jump_term(next_blk, None, st), st)
        return xa_air_l_cont([sym("case-keys-done")], kstk, st1)
    else:
        k = head(keys)
        rem = tail(keys)
        kr = (xa_air_l_emit1("c", "b1", "h.null?", [[sym("var"), subj]], st) if (k is None) else ((
            lambda r0:
                (
                    lambda r1:
                        r1
                )(xa_air_l_emit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0)))
        )(xa_air_l_emit_t(st)) if al_eq(k, True) else ((
            lambda r0:
                (
                    lambda r1:
                        r1
                )(xa_air_l_emit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0)))
        )(xa_air_l_emit_int(k, st)) if (numberp(k) and al_truthy(xa_air_l_fixnum_fits(k))) else ((
            lambda r0:
                (
                    lambda r1:
                        r1
                )(xa_air_l_emit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0)))
        )(xa_air_l_emit_sym(symbol_to_string(k), st)) if symbolp(k) else (
            lambda r0:
                (
                    lambda r1:
                        r1
                )(xa_air_l_emit1("c", "b1", "h.equal", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0)))
        )(xa_air_l_quote_eval(k, st))))))
        cvar = head(kr)
        st1 = tail(kr)
        if (rem is None):
            st2 = xa_air_l_close_blk(xa_air_l_br_term(cvar, hit_blk, next_blk, st1), st1)
            return xa_air_l_cont([sym("case-keys-done")], kstk, st2)
        else:
            br = xa_air_l_fresh_blk("ck_", st1)
            nk = head(br)
            __th_1 = br
            __th_2 = tail(__th_1)
            __th_3 = xa_air_l_close_blk(xa_air_l_br_term(cvar, hit_blk, nk, tail(br)), __th_2)
            __th_4 = xa_air_l_open_blk_mut(nk, None, None, __th_3)
            return xa_air_l_eval_case_keys(rem, subj, hit_blk, next_blk, env, kstk, __th_4)

# Advance lowering through `case` clauses one by one, dispatching key tests or default/fallback `nil` arms.
def xa_air_l_step_case_clause(cls, subj, env, in_tail, want_mv, jblk, jcnt, kstk, st):
    if (cls is None):
        nr = xa_air_l_emit_nil(st)
        return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, cons([sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), tail(nr))
    else:
        cl = head(cls)
        rem = tail(cls)
        if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)))):
            return xa_air_l_cont([sym("err"), "air-lower: malformed case clause"], kstk, st)
        else:
            hd = head(cl)
            body = tail(cl)
            if al_truthy(xa_air_l_is_case_default_p(hd)):
                return xa_air_l_eval_seq(body, env, in_tail, want_mv, cons([sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), st)
            elif (pairp(hd) and (not al_truthy(xa_air_proper_list_p(hd)))):
                return xa_air_l_cont([sym("err"), "air-lower: malformed case key list"], kstk, st)
            else:
                keys = (None if (hd is None) else (hd if pairp(hd) else [hd]))
                if (keys is None):
                    return xa_air_l_step_case_clause(rem, subj, env, in_tail, want_mv, jblk, jcnt, kstk, st)
                else:
                    brh = xa_air_l_fresh_blk("chit_", st)
                    hit_b = head(brh)
                    brn = xa_air_l_fresh_blk("cnxt_", tail(brh))
                    nxt_b = head(brn)
                    st1 = tail(brn)
                    return xa_air_l_eval_case_keys(keys, subj, hit_b, nxt_b, env, cons(
                        [sym("case-after-keys"), hit_b, nxt_b, body, rem, subj, env, in_tail, want_mv, jblk, jcnt],
                        kstk
                    ), st1)

# Advance lowering through `cond` clauses, handling default clauses, 1-element value-returning tests,
# and guarded test/body arms.
def xa_air_l_step_cond_clause(cls, env, in_tail, want_mv, jblk, jcnt, kstk, st):
    if (cls is None):
        nr = xa_air_l_emit_nil(st)
        return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, cons([sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), tail(nr))
    else:
        cl = head(cls)
        rem = tail(cls)
        if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)))):
            return xa_air_l_cont([sym("err"), "air-lower: malformed cond clause"], kstk, st)
        else:
            tst = head(cl)
            body = tail(cl)
            if al_truthy(xa_air_l_is_cond_default_p(tst, env, xa_air_l_st_fnsigs(st))):
                if (body is None):
                    tr = xa_air_l_emit_t(st)
                    return xa_air_l_return([sym("ok"), head(tr)], in_tail, want_mv, cons([sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), tail(tr))
                else:
                    return xa_air_l_eval_seq(body, env, in_tail, want_mv, cons([sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), st)
            elif ((not (body is None)) and (numberp(tst) or stringp(tst))):
                return xa_air_l_eval_seq(body, env, in_tail, want_mv, cons([sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), st)
            elif (body is None):
                return xa_air_l_eval(tst, env, None, 1, cons([sym("cond-1test"), rem, env, in_tail, want_mv, jblk, jcnt], kstk), st)
            else:
                brt = xa_air_l_fresh_blk("cth_", st)
                thn_b = head(brt)
                bre = xa_air_l_fresh_blk("cel_", tail(brt))
                els_b = head(bre)
                st1 = tail(bre)
                return xa_air_l_eval_cond(tst, env, thn_b, els_b, True, True, cons([sym("cond-after-test"), thn_b, els_b, body, rem, env, in_tail, want_mv, jblk, jcnt], kstk), st1)

# Return t when `rt-name` is one of the 6 scalar FFI builtins lowered inline to AIR-L.
def xa_air_l_ffi_inline_p(rt_name):
    return (
        al_equal(rt_name, "rt_ffi_ptr_add") or
        (
            al_equal(rt_name, "rt_ffi_read_i64") or
            (
                al_equal(rt_name, "rt_ffi_write_i64") or
                (
                    al_equal(rt_name, "rt_ffi_read_u8") or
                    (al_equal(rt_name, "rt_ffi_write_u8") or al_equal(rt_name, "rt_ffi_write_f64"))
                )
            )
        )
    )

# Shared helper: convert the fixnum-sum result `(sum . st)` from `xa-air-l-emit-ffi-addr-guard` into a
# cap-ffi-tagged raw foreign pointer; returns `(ptr-var . st)` for the open fast block.
def xa_air_l_emit_ffi_addr_ptr(gr):
    addr = xa_air_l_emit1("ffa", "i64", "l.shr", [[sym("var"), head(gr)], [sym("imm-i"), 3]], tail(gr))
    return xa_air_l_emit1_attrs("ffp", "ptr", "l.i64.to.ptr", [[sym("var"), head(addr)]], [["cap", "ffi"]], tail(addr))

# Guard inline scalar FFI base pointer and offset as fixnums with `wp > 0` and non-wrapping sum; branch to
# `b-cold` on any edge case and leave the fast block open returning `(sum . st)`.
def xa_air_l_emit_ffi_addr_guard(pv, offv, allow_zero_sum_p, b_cold, st):
    wpr = xa_air_l_emit1("fpw", "i64", "l.val.bits", [[sym("var"), pv]], st)
    wp = head(wpr)
    ptg = xa_air_l_emit1("fpt", "i64", "l.and", [[sym("var"), wp], [sym("imm-i"), 7]], tail(wpr))
    pfix = xa_air_l_emit1("fpf", "b1", "l.eq", [[sym("var"), head(ptg)], [sym("imm-i"), 0]], tail(ptg))
    bp1 = xa_air_l_fresh_blk("ffp_", tail(pfix))
    st1 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        [[sym("var"), head(pfix)], [sym("blk-ref"), head(bp1), None], [sym("blk-ref"), b_cold, None]],
        None,
        None
    ), tail(bp1))
    st1o = xa_air_l_open_blk(head(bp1), None, None, st1)
    ppos = xa_air_l_emit1("fpp", "b1", "l.gt", [[sym("var"), wp], [sym("imm-i"), 0]], st1o)
    bp2 = xa_air_l_fresh_blk("ffo_", tail(ppos))
    st2 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        [[sym("var"), head(ppos)], [sym("blk-ref"), head(bp2), None], [sym("blk-ref"), b_cold, None]],
        None,
        None
    ), tail(bp2))
    st2o = xa_air_l_open_blk(head(bp2), None, None, st2)
    wor = xa_air_l_emit1("fow", "i64", "l.val.bits", [[sym("var"), offv]], st2o)
    wo = head(wor)
    otg = xa_air_l_emit1("fot", "i64", "l.and", [[sym("var"), wo], [sym("imm-i"), 7]], tail(wor))
    ofix = xa_air_l_emit1("fof", "b1", "l.eq", [[sym("var"), head(otg)], [sym("imm-i"), 0]], tail(otg))
    bp3 = xa_air_l_fresh_blk("ffs_", tail(ofix))
    st3 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        [[sym("var"), head(ofix)], [sym("blk-ref"), head(bp3), None], [sym("blk-ref"), b_cold, None]],
        None,
        None
    ), tail(bp3))
    st3o = xa_air_l_open_blk(head(bp3), None, None, st3)
    sumr = xa_air_l_emit1("fsu", "i64", "l.add", [[sym("var"), wp], [sym("var"), wo]], st3o)
    sum_2 = head(sumr)
    sok = xa_air_l_emit1("fsk", "b1", ("l.ge" if al_truthy(allow_zero_sum_p) else "l.gt"), [[sym("var"), sum_2], [sym("imm-i"), 0]], tail(sumr))
    bfast = xa_air_l_fresh_blk("fff_", tail(sok))
    st4 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        [[sym("var"), head(sok)], [sym("blk-ref"), head(bfast), None], [sym("blk-ref"), b_cold, None]],
        None,
        None
    ), tail(bfast))
    return cons(sum_2, xa_air_l_open_blk(head(bfast), None, None, st4))

# Guard an inline FFI write value as a fixnum (and in `[0..255]` when `u8-p` is true), branching to
# `b-cold` on failure and returning `(wv . st)` in the open fast block.
def xa_air_l_emit_ffi_val_guard(vv, u8_p, b_cold, st):
    wvr = xa_air_l_emit1("fvw", "i64", "l.val.bits", [[sym("var"), vv]], st)
    wv = head(wvr)
    vtg = xa_air_l_emit1("fvt", "i64", "l.and", [[sym("var"), wv], [sym("imm-i"), 7]], tail(wvr))
    vfix = xa_air_l_emit1("fvf", "b1", "l.eq", [[sym("var"), head(vtg)], [sym("imm-i"), 0]], tail(vtg))
    bv1 = xa_air_l_fresh_blk("ffv_", tail(vfix))
    st1 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        [[sym("var"), head(vfix)], [sym("blk-ref"), head(bv1), None], [sym("blk-ref"), b_cold, None]],
        None,
        None
    ), tail(bv1))
    st1o = xa_air_l_open_blk(head(bv1), None, None, st1)
    if (u8_p is None):
        return cons(wv, st1o)
    else:
        vok = xa_air_l_emit1("fvu", "b1", "l.ule", [[sym("var"), wv], [sym("imm-i"), 2040]], st1o)
        bv2 = xa_air_l_fresh_blk("ffb_", tail(vok))
        st2 = xa_air_l_close_blk(xa_air_mk_term(
            "br",
            [[sym("var"), head(vok)], [sym("blk-ref"), head(bv2), None], [sym("blk-ref"), b_cold, None]],
            None,
            None
        ), tail(bv2))
        return cons(wv, xa_air_l_open_blk(head(bv2), None, None, st2))

# Emit the cold `call.rt` fallback block for an inline scalar FFI op and open `b-join` with its `val` result.
def xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, st):
    stc = xa_air_l_open_blk(b_cold, None, ["cold"], st)
    cargs = cons([sym("imm-sym"), rt_name], xa_air_l_map_vars(vnames, None))
    cr = xa_air_l_emit1_attrs("ffc", "val", "call.rt", cargs, [["cap", "ffi"]], stc)
    st1 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), b_join, [[sym("var"), head(cr)]]]], None, None), tail(cr))
    resr = xa_air_l_fresh_val("ffr_", st1)
    return cons(head(resr), xa_air_l_open_blk(b_join, [[head(resr), "val", None]], None, tail(resr)))

# Lower scalar FFI builtins (`ffi-ptr-add`, `ffi-read/write-i64`, `ffi-read/write-u8`) to inline AIR-L fast paths,
# using `call.rt rt_ffi_*` on edge cases and, for memory accesses, in a Tier-1 sandbox (its entry gate refuses).
def xa_air_l_emit_ffi_scalar(rt_name, vnames, st):
    bc = xa_air_l_fresh_blk("ffcl_", st)
    bj = xa_air_l_fresh_blk("ffjn_", tail(bc))
    b_cold = head(bc)
    b_join = head(bj)
    st0 = (tail(bj) if al_equal(rt_name, "rt_ffi_ptr_add") else xa_air_l_emit_sb2_br(b_cold, tail(bj)))
    pv = nth(0, vnames)
    offv = nth(1, vnames)
    if al_equal(rt_name, "rt_ffi_ptr_add"):
        gr = xa_air_l_emit_ffi_addr_guard(pv, offv, True, b_cold, st0)
        fwr = xa_air_l_emit1_attrs("ffx", "val", "l.fix.word", [[sym("var"), head(gr)]], [["tag0", True]], tail(gr))
        stf = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), b_join, [[sym("var"), head(fwr)]]]], None, None), tail(fwr))
        return xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)
    elif al_equal(rt_name, "rt_ffi_read_i64"):
        gr = xa_air_l_emit_ffi_addr_guard(pv, offv, None, b_cold, st0)
        ptr = xa_air_l_emit_ffi_addr_ptr(gr)
        raw = xa_air_l_emit1("ffv", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(ptr)], [sym("imm-i"), 0]], tail(ptr))
        sh = xa_air_l_emit1("ffh", "i64", "l.shl", [[sym("var"), head(raw)], [sym("imm-i"), 3]], tail(raw))
        chk = xa_air_l_emit1("ffk", "i64", "l.sar", [[sym("var"), head(sh)], [sym("imm-i"), 3]], tail(sh))
        fits = xa_air_l_emit1("ffq", "b1", "l.eq", [[sym("var"), head(chk)], [sym("var"), head(raw)]], tail(chk))
        bok = xa_air_l_fresh_blk("ffok_", tail(fits))
        st1 = xa_air_l_close_blk(xa_air_mk_term(
            "br",
            [[sym("var"), head(fits)], [sym("blk-ref"), head(bok), None], [sym("blk-ref"), b_cold, None]],
            None,
            None
        ), tail(bok))
        fwr = xa_air_l_emit1_attrs("ffx", "val", "l.fix.word", [[sym("var"), head(sh)]], [["tag0", True]], xa_air_l_open_blk(head(bok), None, None, st1))
        stf = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), b_join, [[sym("var"), head(fwr)]]]], None, None), tail(fwr))
        return xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)
    elif al_equal(rt_name, "rt_ffi_write_i64"):
        gr = xa_air_l_emit_ffi_addr_guard(pv, offv, None, b_cold, st0)
        vr = xa_air_l_emit_ffi_val_guard(nth(2, vnames), None, b_cold, tail(gr))
        ptr = xa_air_l_emit_ffi_addr_ptr(cons(head(gr), tail(vr)))
        iv = xa_air_l_emit1("ffi", "i64", "l.sar", [[sym("var"), head(vr)], [sym("imm-i"), 3]], tail(ptr))
        sts = xa_air_l_emit_0("l.store", [[sym("imm-type"), "i64"], [sym("var"), head(ptr)], [sym("imm-i"), 0], [sym("var"), head(iv)]], tail(iv))
        nr = xa_air_l_emit_nil(sts)
        stf = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), b_join, [[sym("var"), head(nr)]]]], None, None), tail(nr))
        return xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)
    elif al_equal(rt_name, "rt_ffi_read_u8"):
        gr = xa_air_l_emit_ffi_addr_guard(pv, offv, None, b_cold, st0)
        ptr = xa_air_l_emit_ffi_addr_ptr(gr)
        br = xa_air_l_emit1("ffb", "i8", "l.load", [[sym("imm-type"), "i8"], [sym("var"), head(ptr)], [sym("imm-i"), 0]], tail(ptr))
        zr = xa_air_l_emit1("ffz", "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(br)]], tail(br))
        sh = xa_air_l_emit1("ffh", "i64", "l.shl", [[sym("var"), head(zr)], [sym("imm-i"), 3]], tail(zr))
        fwr = xa_air_l_emit1_attrs("ffx", "val", "l.fix.word", [[sym("var"), head(sh)]], [["tag0", True]], tail(sh))
        stf = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), b_join, [[sym("var"), head(fwr)]]]], None, None), tail(fwr))
        return xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)
    elif al_equal(rt_name, "rt_ffi_write_f64"):
        gr = xa_air_l_emit_ffi_addr_guard(pv, offv, None, b_cold, st0)
        wvr = xa_air_l_emit1("fvw", "i64", "l.val.bits", [[sym("var"), nth(2, vnames)]], tail(gr))
        vtg = xa_air_l_emit1("fvt", "i64", "l.and", [[sym("var"), head(wvr)], [sym("imm-i"), 7]], tail(wvr))
        vok1 = xa_air_l_emit1("fv1", "b1", "l.eq", [[sym("var"), head(vtg)], [sym("imm-i"), 5]], tail(vtg))
        bv1 = xa_air_l_fresh_blk("ffvf_", tail(vok1))
        st1o = xa_air_l_open_blk(head(bv1), None, None, xa_air_l_close_blk(xa_air_mk_term(
            "br",
            [[sym("var"), head(vok1)], [sym("blk-ref"), head(bv1), None], [sym("blk-ref"), b_cold, None]],
            None,
            None
        ), tail(bv1)))
        hoff = xa_air_l_emit1("fvo", "i64", "l.sub", [[sym("var"), head(wvr)], [sym("imm-i"), 5]], st1o)
        hp = xa_air_l_emit1_attrs("fvhp", "ptr", "l.i64.to.ptr", [[sym("var"), head(hoff)]], [["cap", "ffi"]], tail(hoff))
        hdr = xa_air_l_emit1("fvh", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(hp)], [sym("imm-i"), 0]], tail(hp))
        sub = xa_air_l_emit1("fvs", "i64", "l.and", [[sym("var"), head(hdr)], [sym("imm-i"), 248]], tail(hdr))
        vok2 = xa_air_l_emit1("fv2", "b1", "l.eq", [[sym("var"), head(sub)], [sym("imm-i"), 216]], tail(sub))
        bv2 = xa_air_l_fresh_blk("ffvf2_", tail(vok2))
        st2o = xa_air_l_open_blk(head(bv2), None, None, xa_air_l_close_blk(xa_air_mk_term(
            "br",
            [[sym("var"), head(vok2)], [sym("blk-ref"), head(bv2), None], [sym("blk-ref"), b_cold, None]],
            None,
            None
        ), tail(bv2)))
        payld = xa_air_l_emit1("fvf", "f64", "l.load", [[sym("imm-type"), "f64"], [sym("var"), head(hp)], [sym("imm-i"), 8]], st2o)
        ptr = xa_air_l_emit_ffi_addr_ptr(cons(head(gr), tail(payld)))
        sts = xa_air_l_emit_0("l.store", [[sym("imm-type"), "f64"], [sym("var"), head(ptr)], [sym("imm-i"), 0], [sym("var"), head(payld)]], tail(ptr))
        nr = xa_air_l_emit_nil(sts)
        stf = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), b_join, [[sym("var"), head(nr)]]]], None, None), tail(nr))
        return xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)
    else:
        gr = xa_air_l_emit_ffi_addr_guard(pv, offv, None, b_cold, st0)
        vr = xa_air_l_emit_ffi_val_guard(nth(2, vnames), True, b_cold, tail(gr))
        ptr = xa_air_l_emit_ffi_addr_ptr(cons(head(gr), tail(vr)))
        iv = xa_air_l_emit1("ffi", "i64", "l.shr", [[sym("var"), head(vr)], [sym("imm-i"), 3]], tail(ptr))
        bv = xa_air_l_emit1("ffb", "i8", "l.trunc", [[sym("imm-type"), "i8"], [sym("var"), head(iv)]], tail(iv))
        sts = xa_air_l_emit_0("l.store", [[sym("imm-type"), "i8"], [sym("var"), head(ptr)], [sym("imm-i"), 0], [sym("var"), head(bv)]], tail(bv))
        nr = xa_air_l_emit_nil(sts)
        stf = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), b_join, [[sym("var"), head(nr)]]]], None, None), tail(nr))
        return xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)

# Emit the AIR-H instruction or terminator for a planned primitive, raw-struct op, direct call, runtime
# call, or closure call after all arguments are evaluated.
def xa_air_l_finish_args(tag, data, vnames, env, kstk, st):
    if al_eq(tag, sym("values")):
        in_tail = nth(0, data)
        want_mv = nth(1, data)
        return xa_air_l_return([sym("mv"), vnames], in_tail, want_mv, kstk, st)
    elif al_eq(tag, sym("prim-h")):
        r = xa_air_l_emit1("v", "val", nth(0, data), xa_air_l_map_vars(vnames, None), st)
        return xa_air_l_return([sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
    elif al_eq(tag, sym("prim-pair2")):
        r1 = xa_air_l_emit1("v", "val", nth(0, data), [[sym("var"), head(vnames)]], st)
        r2 = xa_air_l_emit1("v", "val", nth(1, data), [[sym("var"), head(r1)]], tail(r1))
        return xa_air_l_return([sym("ok"), head(r2)], nth(2, data), nth(3, data), kstk, tail(r2))
    elif al_eq(tag, sym("prim-null")):
        rc = xa_air_l_emit1("c", "b1", "h.null?", [[sym("var"), head(vnames)]], st)
        rb = xa_air_l_b1_to_val(head(rc), tail(rc))
        return xa_air_l_return([sym("ok"), head(rb)], nth(0, data), nth(1, data), kstk, tail(rb))
    elif al_eq(tag, sym("prim-is")):
        rc = xa_air_l_emit1("c", "b1", "h.is", [[sym("imm-kind"), nth(0, data)], [sym("var"), head(vnames)]], st)
        rb = xa_air_l_b1_to_val(head(rc), tail(rc))
        return xa_air_l_return([sym("ok"), head(rb)], nth(1, data), nth(2, data), kstk, tail(rb))
    elif al_eq(tag, sym("val-cmp")):
        rc = xa_air_l_emit1("c", "b1", nth(0, data), xa_air_l_map_vars(vnames, None), st)
        rb = xa_air_l_b1_to_val(head(rc), tail(rc))
        return xa_air_l_return([sym("ok"), head(rb)], nth(1, data), nth(2, data), kstk, tail(rb))
    elif al_eq(tag, sym("prim-add")):
        if (vnames is None):
            r = xa_air_l_emit_int(0, st)
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        elif (tail(vnames) is None):
            rz = xa_air_l_emit_int(0, st)
            r = xa_air_l_emit1("v", "val", "h.add", [[sym("var"), head(vnames)], [sym("var"), head(rz)]], tail(rz))
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        else:
            r = xa_air_l_fold_arith("h.add", vnames, st)
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
    elif al_eq(tag, sym("prim-sub")):
        if (tail(vnames) is None):
            rz = xa_air_l_emit_int(0, st)
            r = xa_air_l_emit1("v", "val", "h.sub", [[sym("var"), head(rz)], [sym("var"), head(vnames)]], tail(rz))
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        else:
            r = xa_air_l_fold_arith("h.sub", vnames, st)
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
    elif al_eq(tag, sym("prim-mul")):
        if (vnames is None):
            r = xa_air_l_emit_int(1, st)
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        elif (tail(vnames) is None):
            ro = xa_air_l_emit_int(1, st)
            r = xa_air_l_emit1("v", "val", "h.mul", [[sym("var"), head(vnames)], [sym("var"), head(ro)]], tail(ro))
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        else:
            r = xa_air_l_fold_arith("h.mul", vnames, st)
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
    elif al_eq(tag, sym("prim-div")):
        r = xa_air_l_fold_binop_loop("h.div", head(vnames), tail(vnames), st)
        return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
    elif al_eq(tag, sym("prim-fxsub")):
        if (tail(vnames) is None):
            rz = xa_air_l_emit_int(0, st)
            r = xa_air_l_emit1("v", "val", "h.fx.sub", [[sym("var"), head(rz)], [sym("var"), head(vnames)]], tail(rz))
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        else:
            r = xa_air_l_emit1("v", "val", "h.fx.sub", xa_air_l_map_vars(vnames, None), st)
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
    elif al_eq(tag, sym("prim-list")):
        if (vnames is None):
            rn = xa_air_l_emit_nil(st)
            return xa_air_l_return([sym("ok"), head(rn)], nth(0, data), nth(1, data), kstk, tail(rn))
        else:
            rn = xa_air_l_emit_nil(st)
            rl = xa_air_l_build_list_loop(reverse(vnames), head(rn), tail(rn))
            return xa_air_l_return([sym("ok"), head(rl)], nth(0, data), nth(1, data), kstk, tail(rl))
    elif al_eq(tag, sym("prim-cat")):
        if (vnames is None):
            r = xa_air_l_emit_str_const("", st)
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        elif (tail(vnames) is None):
            re = xa_air_l_emit_str_const("", st)
            rc = xa_air_l_emit1("s", "val", "h.str.cat", [[sym("var"), head(vnames)], [sym("var"), head(re)]], tail(re))
            return xa_air_l_return([sym("ok"), head(rc)], nth(0, data), nth(1, data), kstk, tail(rc))
        else:
            r = xa_air_l_emit1("v", "val", "h.str.cat", xa_air_l_map_vars(vnames, None), st)
            return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
    elif al_eq(tag, sym("prim-map")):
        rm = xa_air_l_emit1("m", "val", "call.rt", [[sym("imm-sym"), "rt_b_make_map"]], st)
        rp = xa_air_l_build_map_loop(vnames, head(rm), tail(rm))
        return xa_air_l_return([sym("ok"), head(rp)], nth(0, data), nth(1, data), kstk, tail(rp))
    elif al_eq(tag, sym("prim-call-rt")):
        rt_name = nth(0, data)
        cap = nth(1, data)
        in_tail = nth(2, data)
        want_mv = nth(3, data)
        xattrs = xa_air_l_nth_or_nil(data, 4)
        attrs = (xattrs if (cap is None) else cons(["cap", cap], xattrs))
        st1 = (st if (cap is None) else xa_air_l_st_add_cap(st, xa_air_cap_bit(cap)))
        mv_rt_p = (
            al_equal(rt_name, "rt_b_apply") or
            (al_equal(rt_name, "rt_b_funcall") or al_equal(rt_name, "rt_ffi_f64_dot_norm_ptr"))
        )
        rcnt = xa_air_l_st_retcnt(st1)
        eff_mv0 = (
            xa_air_l_retcnt_capacity(rcnt)
            if (al_truthy(in_tail) and (xa_air_l_retcnt_capacity(rcnt) > want_mv))
            else want_mv
        )
        eff_mv = (2 if (al_equal(rt_name, "rt_ffi_f64_dot_norm_ptr") and (eff_mv0 < 2)) else eff_mv0)
        call_args = cons([sym("imm-sym"), rt_name], xa_air_l_map_vars(vnames, None))
        tg = xa_air_l_tail_retguard_kind(st1)
        tg_ok = (al_bool((tg is None)) or stringp(tg))
        if (al_equal(rt_name, "rt_b_funcall") and pairp(vnames) and (xa_list_len(tail(vnames)) > 1030)):
            return xa_air_l_cont([sym("err"), "Too many call arguments (max 1030)"], kstk, st1)
        elif (al_equal(rt_name, "rt_b_funcall") and
            pairp(vnames) and
            al_truthy(in_tail) and
            al_truthy(tg_ok) and
            al_num_eq(xa_air_l_st_adepth(st1), 0) and
            (xa_air_l_st_cstack(st1) is None)):
            a0 = ([["pure", True]] if (cap is None) else None)
            a1 = (cons(["ret-guard", tg], a0) if stringp(tg) else a0)
            st2 = xa_air_l_close_blk(xa_air_mk_term("tailcall.clo", xa_air_l_map_vars(vnames, None), None, a1), st1)
            return xa_air_l_cont([sym("term")], kstk, st2)
        elif (al_truthy(mv_rt_p) and
            al_truthy(in_tail) and
            al_truthy(tg_ok) and
            al_num_eq(xa_air_l_st_adepth(st1), 0) and
            (xa_air_l_st_cstack(st1) is None)):
            a1 = (cons(["ret-guard", tg], attrs) if stringp(tg) else attrs)
            st2 = xa_air_l_close_blk(xa_air_mk_term("tailcall.rt", call_args, None, a1), st1)
            return xa_air_l_cont([sym("term")], kstk, st2)
        elif (al_truthy(mv_rt_p) and (eff_mv > 8)):
            return xa_air_l_cont([sym("err"), "air-lower: call.rt exceeds max 8 return values"], kstk, st1)
        elif (al_truthy(mv_rt_p) and (eff_mv > 1)):
            r = xa_air_l_emit_mv("r", eff_mv, "call.rt", call_args, attrs, st1)
            return xa_air_l_return([sym("mv"), head(r), None, "call"], in_tail, want_mv, kstk, tail(r))
        elif al_truthy(xa_air_l_ffi_inline_p(rt_name)):
            r = xa_air_l_emit_ffi_scalar(rt_name, vnames, st1)
            return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        else:
            r = xa_air_l_emit1_attrs("r", "val", "call.rt", call_args, attrs, st1)
            return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    elif al_eq(tag, sym("prim-ffi-null-ptr")):
        r = xa_air_l_emit_int(0, st)
        return xa_air_l_return([sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
    elif al_eq(tag, sym("prim-ffi-ptr-null-p")):
        rz = xa_air_l_emit_int(0, st)
        rc = xa_air_l_emit1("c", "b1", "h.eq", [[sym("var"), head(vnames)], [sym("var"), head(rz)]], tail(rz))
        rb = xa_air_l_b1_to_val(head(rc), tail(rc))
        return xa_air_l_return([sym("ok"), head(rb)], nth(0, data), nth(1, data), kstk, tail(rb))
    elif al_eq(tag, sym("call-ext")):
        csym = nth(0, data)
        params = nth(1, data)
        rty = nth(2, data)
        in_tail = nth(3, data)
        want_mv = nth(4, data)
        st0 = xa_air_l_emit_ffi_sb_gate(xa_air_l_st_add_cap(st, 512))
        mr = xa_air_l_ext_marshal_args(vnames, params, None, 0, st0)
        raw_ops = nth(0, mr)
        cstr_cnt = nth(1, mr)
        st1 = nth(2, mr)
        cargs = cons([sym("imm-sym"), csym], cons([sym("imm-i"), 0], raw_ops))
        attrs = [["cap", "ffi"]]
        cr = xa_air_l_ext_emit_call(rty, cargs, attrs, st1)
        raw_ret = head(cr)
        st2 = xa_air_l_ext_emit_cleanups(cstr_cnt, tail(cr))
        ur = xa_air_l_ext_unmarshal_ret(rty, raw_ret, st2)
        return xa_air_l_return([sym("ok"), head(ur)], in_tail, want_mv, kstk, tail(ur))
    elif al_eq(tag, sym("prim-error")):
        if (vnames is None):
            rm = xa_air_l_emit_str_const("error", st)
            st1 = xa_air_l_close_blk(xa_air_mk_term("trap", [[sym("imm-sym"), "user"], [sym("var"), head(rm)]], None, None), tail(rm))
            return xa_air_l_cont([sym("term")], kstk, st1)
        else:
            st1 = xa_air_l_close_blk(xa_air_mk_term("trap", cons([sym("imm-sym"), "user"], xa_air_l_map_vars(vnames, None)), None, None), st)
            return xa_air_l_cont([sym("term")], kstk, st1)
    elif al_eq(tag, sym("raw-f64-struct")):
        r = xa_air_l_emit_raw_f64_struct(nth(0, data), vnames, st)
        return xa_air_l_return([sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
    elif al_eq(tag, sym("raw-i64-struct")):
        r = xa_air_l_emit_raw_i64_struct(nth(0, data), vnames, st)
        return xa_air_l_return([sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
    elif al_eq(tag, sym("raw-f64-ref")):
        ci = nth(0, data)
        if numberp(ci):
            r = (
                xa_air_l_emit_raw_known_f64_ref(nth(0, vnames), ci, st)
                if al_truthy(nth(3, data))
                else xa_air_l_emit_raw_checked_ref(120, nth(0, vnames), ci, st)
            )
            return xa_air_l_return([sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
        else:
            r = xa_air_l_emit1("rr", "val", "call.rt", cons([sym("imm-sym"), "rt_b_vec_ref"], xa_air_l_map_vars(vnames, None)), st)
            return xa_air_l_return([sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
    elif al_eq(tag, sym("raw-i64-ref")):
        ci = nth(0, data)
        if numberp(ci):
            r = (
                xa_air_l_emit_raw_known_i64_ref(nth(0, vnames), ci, st)
                if al_truthy(nth(3, data))
                else xa_air_l_emit_raw_checked_ref(152, nth(0, vnames), ci, st)
            )
            return xa_air_l_return([sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
        else:
            r = xa_air_l_emit1("rr", "val", "call.rt", cons([sym("imm-sym"), "rt_b_vec_ref"], xa_air_l_map_vars(vnames, None)), st)
            return xa_air_l_return([sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
    elif al_eq(tag, sym("call-fn")):
        fname = nth(0, data)
        retcnt = nth(1, data)
        fcaps = nth(2, data)
        in_tail = nth(3, data)
        want_mv = nth(4, data)
        callee_rg = nth(5, data)
        rcc = nth(7, data)
        st00 = xa_air_l_st_add_cap(st, fcaps)
        eff_tail = (
            (
                al_bool(al_num_eq(xa_air_l_st_adepth(st00), 0)) and
                al_bool((xa_air_l_st_cstack(st00) is None))
            )
            if al_truthy(in_tail)
            else None
        )
        has_rg = al_bool((not al_truthy(xa_air_l_ret_guards_covered_p(xa_air_l_st_retguards(st00), callee_rg))))
        self_tgt = xa_air_l_st_selftgt(st00)
        self_p = (
            (
                al_equal(fname, xa_air_l_st_fn(st00)) and
                al_bool(al_num_eq(xa_list_len(vnames), xa_air_l_st_arity(st00)))
            )
            if al_truthy(eff_tail)
            else None
        )
        cvr = (
            cons(xa_air_l_map_vars(vnames, None), st00)
            if ((rcc is None) or al_truthy(self_p))
            else xa_air_l_rcc_conv_args(vnames, head(rcc), st00, None)
        )
        vargs = head(cvr)
        st0 = tail(cvr)
        callee_rty = ("val" if (rcc is None) else tail(rcc))
        rty_ok = al_equal(callee_rty, xa_air_l_rcc_cur_rty(st0))
        tg = xa_air_l_tail_retguard_kind(st0)
        if (xa_list_len(vnames) > 1030):
            return xa_air_l_cont([sym("err"), "Too many call arguments (max 1030)"], kstk, st0)
        elif (retcnt > 8):
            return xa_air_l_cont([sym("err"), ("air-lower: call exceeds max 8 return values calling " + fname)], kstk, st0)
        elif al_truthy(self_p):
            pguards = xa_air_l_st_pguards(st0)
            pgr = (
                cons(vnames, st0)
                if (pguards is None)
                else xa_air_l_apply_pguards_loop(vnames, pguards, st0, None)
            )
            sr = (
                cons(xa_air_l_map_vars(head(pgr), None), tail(pgr))
                if (rcc is None)
                else xa_air_l_rcc_conv_args(head(pgr), head(rcc), tail(pgr), None)
            )
            cvargs = head(sr)
            __th_1 = tail(sr)
            __th_2 = xa_air_l_st_set_loophdr(__th_1)
            __th_3 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), self_tgt, cvargs]], None, None), __th_2)
            return xa_air_l_cont([sym("term")], kstk, __th_3)
        elif (al_truthy(eff_tail) and
            (not al_truthy(has_rg)) and
            al_truthy(rty_ok) and
            (al_num_eq(retcnt, xa_air_l_st_retcnt(st0)) or
                ((retcnt >= 0) and ((xa_air_l_st_retcnt(st0) < 0) or (retcnt <= xa_air_l_st_retcnt(st0)))))):
            st1 = xa_air_l_close_blk(xa_air_mk_term("tailcall", cons([sym("imm-sym"), fname], vargs), None, None), st0)
            return xa_air_l_cont([sym("term")], kstk, st1)
        elif (al_truthy(eff_tail) and stringp(tg) and al_truthy(rty_ok)):
            st1 = xa_air_l_close_blk(xa_air_mk_term("tailcall", cons([sym("imm-sym"), fname], vargs), None, [["ret-guard", tg]]), st0)
            return xa_air_l_cont([sym("term")], kstk, st1)
        elif al_num_eq(retcnt, 0):
            st1 = xa_air_l_emit_0("call", cons([sym("imm-sym"), fname], vargs), st0)
            return xa_air_l_return([sym("mv"), None], in_tail, want_mv, kstk, st1)
        elif (al_num_eq(retcnt, 1) and al_equal(callee_rty, "f64")):
            r = xa_air_l_emit1("rf", "f64", "call", cons([sym("imm-sym"), fname], vargs), st0)
            b = xa_air_l_emit1_facts("r", "val", "h.f64.box", [[sym("var"), head(r)]], [["kind", "f64"]], tail(r))
            return xa_air_l_return([sym("ok"), head(b)], in_tail, want_mv, kstk, tail(b))
        elif al_num_eq(retcnt, 1):
            rg0 = (head(callee_rg) if (pairp(callee_rg) and (tail(callee_rg) is None)) else None)
            rfact = (("fix" if al_equal(rg0, "fix") else (None if al_truthy(xa_air_l_gk_int_p(rg0)) else (["kind", rg0] if (not (xa_air_kind_info(rg0) is None)) else None))) if stringp(rg0) else ((["kind", "vec"] if (al_eq(head(rg0), sym("tup")) or
                al_eq(head(rg0), sym("struct")) or
                al_eq(head(rg0), sym("adt")) or
                al_eq(head(rg0), sym("pvec"))) else (["kind", nth(1, rg0)] if al_eq(head(rg0), sym("tvec")) else (["kind", "raw-f64-struct"] if al_eq(head(rg0), sym("raw-f64-struct")) else (["kind", "raw-i64-struct"] if al_eq(head(rg0), sym("raw-i64-struct")) else None)))) if pairp(rg0) else None))
            r = (
                xa_air_l_emit1("r", "val", "call", cons([sym("imm-sym"), fname], vargs), st0)
                if (rfact is None)
                else xa_air_l_emit1_facts("r", "val", "call", cons([sym("imm-sym"), fname], vargs), [rfact], st0)
            )
            return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        else:
            r = xa_air_l_emit_mv("r", xa_air_l_retcnt_capacity(retcnt), "call", cons([sym("imm-sym"), fname], vargs), ([["mv-exact", True]] if (al_truthy(nth(6, data)) and (retcnt >= 2)) else None), st0)
            return xa_air_l_return([sym("mv"), head(r), None, ("call" if (retcnt < 0) else None)], in_tail, want_mv, kstk, tail(r))
    else:
        in_tail = nth(0, data)
        want_mv = nth(1, data)
        pure_ok = xa_air_l_pure_clo_ok_p(st)
        st0 = (st if al_truthy(pure_ok) else xa_air_l_st_add_cap(st, 256))
        eff_tail = (
            (al_bool(al_num_eq(xa_air_l_st_adepth(st0), 0)) and al_bool((xa_air_l_st_cstack(st0) is None)))
            if al_truthy(in_tail)
            else None
        )
        tg = xa_air_l_tail_retguard_kind(st0)
        vargs = xa_air_l_map_vars(vnames, None)
        cattrs = xa_air_l_clo_call_attrs(st0)
        if (pairp(vnames) and (xa_list_len(tail(vnames)) > 1030)):
            return xa_air_l_cont([sym("err"), "Too many call arguments (max 1030)"], kstk, st0)
        elif (want_mv > 8):
            return xa_air_l_cont([sym("err"), "air-lower: h.mv.call exceeds max 8 return values"], kstk, st0)
        elif (al_truthy(eff_tail) and ((tg is None) or stringp(tg))):
            tattrs = (cons(["ret-guard", tg], cattrs) if stringp(tg) else cattrs)
            st1 = xa_air_l_close_blk(xa_air_mk_term("tailcall.clo", vargs, None, tattrs), st0)
            return xa_air_l_cont([sym("term")], kstk, st1)
        elif (want_mv > 1):
            r = xa_air_l_emit_mv("r", want_mv, "h.mv.call", vargs, cattrs, st0)
            return xa_air_l_return([sym("mv"), head(r), None, "call"], in_tail, want_mv, kstk, tail(r))
        else:
            r = xa_air_l_emit1_attrs("r", "val", "call.clo", vargs, cattrs, st0)
            return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))

# Evaluate call argument expressions left-to-right via the continuation stack and append pre-evaluated
# trailing values (used by `->>`).
def xa_air_l_eval_args_last(exprs, last_vs, env, tag, data, kstk, st):
    if (exprs is None):
        return xa_air_l_finish_args(tag, data, last_vs, env, kstk, st)
    else:
        return xa_air_l_eval(head(exprs), env, None, 1, cons([sym("args-next"), tail(exprs), env, None, tag, data, last_vs], kstk), st)

# Evaluate call argument expressions left-to-right before dispatching to `xa-air-l-finish-args`.
def xa_air_l_eval_args(exprs, env, tag, data, kstk, st):
    return xa_air_l_eval_args_last(exprs, None, env, tag, data, kstk, st)

# Check whether a symbol passed as the callee to `apply`/`funcall` resolves to a statically known user
# function or non-higher-order builtin whose exact capabilities are verified directly on `h.clo.new`.
def xa_air_l_direct_callee_sym_p(s, env, fn_sigs):
    if ((not symbolp(s)) or al_eq(s, True)):
        return None
    else:
        raw = symbol_to_string(s)
        is_alias = xa_bi_alias_p(raw)
        nm = (xa_bi_name(raw) if al_truthy(is_alias) else raw)
        if al_truthy(is_alias):
            return (al_bool((xa_fncap_ho_kind(nm) is None)) if al_truthy(xa_air_l_builtin_sym_p(nm)) else None)
        elif al_truthy(xa_sb_has_p(nm, env)):
            return None
        elif al_truthy(xa_sb_has_p(nm, fn_sigs)):
            return True
        elif al_truthy(xa_air_l_builtin_sym_p(nm)):
            return al_bool((xa_fncap_ho_kind(nm) is None))
        else:
            return None

# Check whether a `funcall`/`apply` callee expression is a statically known non-HO symbol or unshadowed inline
# `lambda` whose capabilities are checked directly on its `h.clo.new`.
def xa_air_l_direct_callee_p(s, env, fn_sigs):
    return al_or(
        xa_air_l_direct_callee_sym_p(s, env, fn_sigs),
        lambda: (
            (
                (
                    (xa_air_l_kw_free_p("lambda", env, fn_sigs) if pairp(tail(s)) else None)
                    if al_truthy(xa_air_l_sym_eq(head(s), "lambda"))
                    else None
                )
                if al_truthy(xa_air_proper_list_p(s))
                else None
            )
            if pairp(s)
            else None
        )
    )

# Format a compile-time call arity mismatch error.
def xa_air_l_arity_err(name, lo, hi, argc):
    return xa_air_err(("Arity mismatch: " + (name + (" expects " + (((number_to_string(lo) + (" argument" if al_num_eq(lo, 1) else " arguments")) if al_num_eq(lo, hi) else (("at least " + (number_to_string(lo) + (" argument" if al_num_eq(lo, 1) else " arguments"))) if (hi < 0) else (number_to_string(lo) + (" to " + (number_to_string(hi) + " arguments"))))) + (", got " + number_to_string(argc)))))))

# Validate arity and select the AIR-H lowering plan (tag + metadata) for a builtin or runtime primitive call.
def xa_air_l_plan_builtin_opts(fn_name, argc, args, env, fn_sigs, in_tail, want_mv, pure_clo_ok):
    if (al_equal(fn_name, "not") or al_equal(fn_name, "null")):
        if (not al_num_eq(argc, 1)):
            return xa_air_l_arity_err(fn_name, 1, 1, argc)
        else:
            return xa_air_ok([sym("prim-null"), [in_tail, want_mv]])
    elif (not (xa_air_l_pred_kind(fn_name) is None)):
        if (not al_num_eq(argc, 1)):
            return xa_air_l_arity_err(fn_name, 1, 1, argc)
        else:
            return xa_air_ok([sym("prim-is"), [xa_air_l_pred_kind(fn_name), in_tail, want_mv]])
    elif (not (xa_air_l_cmp_op(fn_name) is None)):
        if (not al_num_eq(argc, 2)):
            return xa_air_l_arity_err(fn_name, 2, 2, argc)
        else:
            return xa_air_ok([sym("val-cmp"), [xa_air_l_cmp_op(fn_name), in_tail, want_mv]])
    elif al_equal(fn_name, "+"):
        return xa_air_ok([sym("prim-add"), [in_tail, want_mv]])
    elif al_equal(fn_name, "-"):
        if al_num_eq(argc, 0):
            return xa_air_l_arity_err(fn_name, 1, -1, argc)
        else:
            return xa_air_ok([sym("prim-sub"), [in_tail, want_mv]])
    elif al_equal(fn_name, "*"):
        return xa_air_ok([sym("prim-mul"), [in_tail, want_mv]])
    elif al_equal(fn_name, "/"):
        if (not al_num_eq(argc, 2)):
            return xa_air_l_arity_err(fn_name, 2, 2, argc)
        else:
            return xa_air_ok([sym("prim-div"), [in_tail, want_mv]])
    elif al_equal(fn_name, "fx-"):
        if ((argc < 1) or (argc > 2)):
            return xa_air_l_arity_err(fn_name, 1, 2, argc)
        else:
            return xa_air_ok([sym("prim-fxsub"), [in_tail, want_mv]])
    elif (not (xa_air_l_unary_h_op(fn_name) is None)):
        if (not al_num_eq(argc, 1)):
            return xa_air_l_arity_err(fn_name, 1, 1, argc)
        else:
            return xa_air_ok([sym("prim-h"), [xa_air_l_unary_h_op(fn_name), in_tail, want_mv]])
    elif (not (xa_air_l_compound_pair_ops(fn_name) is None)):
        if (not al_num_eq(argc, 1)):
            return xa_air_l_arity_err(fn_name, 1, 1, argc)
        else:
            ops = xa_air_l_compound_pair_ops(fn_name)
            return xa_air_ok([sym("prim-pair2"), [head(ops), tail(ops), in_tail, want_mv]])
    elif (not (xa_air_l_binary_h_op(fn_name) is None)):
        if (not al_num_eq(argc, 2)):
            return xa_air_l_arity_err(fn_name, 2, 2, argc)
        else:
            return xa_air_ok([sym("prim-h"), [xa_air_l_binary_h_op(fn_name), in_tail, want_mv]])
    elif (not (xa_air_l_ternary_h_op(fn_name) is None)):
        if (not al_num_eq(argc, 3)):
            return xa_air_l_arity_err(fn_name, 3, 3, argc)
        else:
            return xa_air_ok([sym("prim-h"), [xa_air_l_ternary_h_op(fn_name), in_tail, want_mv]])
    elif al_equal(fn_name, "list"):
        return xa_air_ok([sym("prim-list"), [in_tail, want_mv]])
    elif al_equal(fn_name, "vec"):
        return xa_air_ok([sym("prim-h"), ["h.vec.new", in_tail, want_mv]])
    elif (al_equal(fn_name, "cat") or al_equal(fn_name, "string-append")):
        return xa_air_ok([sym("prim-cat"), [in_tail, want_mv]])
    elif al_equal(fn_name, "map"):
        if (not al_num_eq((argc % 2), 0)):
            return xa_air_err("air-lower: map literal requires even number of args")
        else:
            return xa_air_ok([sym("prim-map"), [in_tail, want_mv]])
    elif al_equal(fn_name, "ffi-null-ptr"):
        if (not al_num_eq(argc, 0)):
            return xa_air_l_arity_err(fn_name, 0, 0, argc)
        else:
            return xa_air_ok([sym("prim-ffi-null-ptr"), [in_tail, want_mv]])
    elif al_equal(fn_name, "ffi-ptr-null?"):
        if (not al_num_eq(argc, 1)):
            return xa_air_l_arity_err(fn_name, 1, 1, argc)
        else:
            return xa_air_ok([sym("prim-ffi-ptr-null-p"), [in_tail, want_mv]])
    elif (al_equal(fn_name, "error") or al_equal(fn_name, "__xa_contract_fail")):
        return xa_air_ok([sym("prim-error"), None])
    elif (not (xa_air_l_rt_builtin(fn_name) is None)):
        bi = xa_air_l_rt_builtin(fn_name)
        mn = nth(0, bi)
        mx = nth(1, bi)
        rtn = nth(2, bi)
        cap0 = ("io" if al_truthy(xa_op_stdio_fd_call_p(fn_name, args)) else nth(3, bi))
        cap = (
            None
            if (al_equal(cap0, "dyn") and
                (al_truthy(pure_clo_ok) or
                    (pairp(args) and al_truthy(xa_air_l_direct_callee_p(head(args), env, fn_sigs)))))
            else cap0
        )
        if ((argc < mn) or ((mx >= 0) and (argc > mx))):
            return xa_air_l_arity_err(fn_name, mn, mx, argc)
        elif (al_equal(rtn, "rt_b_funcall") and (al_wrap((argc - 1)) > 1030)):
            return xa_air_err("Too many call arguments (max 1030)")
        else:
            return xa_air_ok([sym("prim-call-rt"), [rtn, cap, in_tail, want_mv]])
    else:
        if (xa_builtin_info(fn_name) is None):
            return xa_air_err(("Unbound variable: " + fn_name))
        else:
            return xa_air_err(("air-lower: unknown function " + fn_name))

# Plan a builtin call with `pure-clo-ok` disabled.
def xa_air_l_plan_builtin(fn_name, argc, args, env, fn_sigs, in_tail, want_mv):
    return xa_air_l_plan_builtin_opts(fn_name, argc, args, env, fn_sigs, in_tail, want_mv, None)

# Resolve a symbol call following Lisp-1 precedence: `__xa_b_` aliases, lexical bindings (closure call),
# user functions, then builtins.
def xa_air_l_plan_call_opts(fn_name, argc, args, env, fn_sigs, in_tail, want_mv, pure_clo_ok):
    if al_truthy(xa_bi_alias_p(fn_name)):
        return xa_air_l_plan_builtin_opts(xa_bi_name(fn_name), argc, args, env, fn_sigs, in_tail, want_mv, pure_clo_ok)
    elif al_truthy(xa_sb_has_p(fn_name, env)):
        if (argc > 1030):
            return xa_air_err("Too many call arguments (max 1030)")
        else:
            return xa_air_ok([sym("call-clo-sym"), [in_tail, want_mv]])
    elif al_truthy(xa_sb_has_p(fn_name, fn_sigs)):
        sig = xa_sb_get_val(fn_name, fn_sigs)
        arity = nth(0, sig)
        retcnt = nth(1, sig)
        fcaps = nth(2, sig)
        if (not al_num_eq(argc, arity)):
            return xa_air_l_arity_err(fn_name, arity, arity, argc)
        elif ((xa_list_len(sig) > 6) and al_eq(nth(6, sig), sym("extern-c"))):
            return xa_air_ok([sym("call-ext"), [nth(7, sig), nth(8, sig), nth(9, sig), in_tail, want_mv]])
        elif (argc > 1030):
            return xa_air_err("Too many call arguments (max 1030)")
        else:
            return xa_air_ok(
                [
                    sym("call-fn"),
                    [
                        fn_name,
                        retcnt,
                        fcaps,
                        in_tail,
                        want_mv,
                        nth(3, sig),
                        nth(4, sig),
                        (nth(5, sig) if (xa_list_len(sig) > 5) else None)
                    ]
                ]
            )
    elif (al_equal(fn_name, "t") or al_equal(fn_name, "nil")):
        if (argc > 1030):
            return xa_air_err("Too many call arguments (max 1030)")
        else:
            return xa_air_ok([sym("call-clo-sym"), [in_tail, want_mv]])
    else:
        return xa_air_l_plan_builtin_opts(fn_name, argc, args, env, fn_sigs, in_tail, want_mv, pure_clo_ok)

# Plan a symbol call with `pure-clo-ok` disabled.
def xa_air_l_plan_call(fn_name, argc, args, env, fn_sigs, in_tail, want_mv):
    return xa_air_l_plan_call_opts(fn_name, argc, args, env, fn_sigs, in_tail, want_mv, None)

# Lower one `->>` pipeline step by planning the step callee with the threaded value appended as its
# final argument.
def xa_air_l_eval_thread_step(step, last_v, env, in_tail, want_mv, kstk, st):
    hd = (step if symbolp(step) else head(step))
    explicit_args = (None if symbolp(step) else tail(step))
    argc = al_wrap((xa_list_len(explicit_args) + 1))
    if (not symbolp(hd)):
        return xa_air_l_eval_args_last(cons(hd, explicit_args), [last_v], env, sym("call-clo"), [in_tail, want_mv], kstk, st)
    else:
        fn_name = symbol_to_string(hd)
        pr = xa_air_l_plan_call_opts(fn_name, argc, explicit_args, env, xa_air_l_st_fnsigs(st), in_tail, want_mv, xa_air_l_pure_clo_ok_p(st))
        if al_truthy(xa_air_err_p(pr)):
            return xa_air_l_cont([sym("err"), tail(pr)], kstk, st)
        else:
            plan = tail(pr)
            tag = nth(0, plan)
            data = nth(1, plan)
            if al_eq(tag, sym("call-clo-sym")):
                return xa_air_l_eval_args_last(cons(hd, explicit_args), [last_v], env, sym("call-clo"), data, kstk, st)
            else:
                return xa_air_l_eval_args_last(explicit_args, [last_v], env, tag, data, kstk, st)

# Push all elements of a list onto an iterative AST scan worklist, optionally pairing each with an extra
# tag/context.
def xa_air_l_push_list_items(xs, item_tag, extra, acc):
    if (xs is None):
        return acc
    else:
        return xa_air_l_push_list_items(tail(xs), item_tag, extra, cons((head(xs) if (item_tag is None) else [head(xs), extra]), acc))

# Queue only potential assignment-containing children, preserving the scanner's visit order.
# local
def xa_air_l_push_setq_forms(xs, acc):
    if (xs is None):
        return acc
    else:
        e = head(xs)
        return xa_air_l_push_setq_forms(tail(xs), (cons(e, acc) if pairp(e) else acc))

# Queue all `cond` clause test and body forms onto the `__xa_setq` scanner worklist.
def xa_air_l_push_cond_scan(cls, acc):
    if (cls is None):
        return acc
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)))):
            return xa_air_l_push_cond_scan(tail(cls), acc)
        else:
            return xa_air_l_push_cond_scan(tail(cls), xa_air_l_push_setq_forms(cl, acc))

# Queue all `case` clause body forms onto the `__xa_setq` scanner worklist.
def xa_air_l_push_case_scan(cls, acc):
    if (cls is None):
        return acc
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)))):
            return xa_air_l_push_case_scan(tail(cls), acc)
        else:
            return xa_air_l_push_case_scan(tail(cls), xa_air_l_push_setq_forms(tail(cl), acc))

# Find `__xa_setq` targets without descending into quoted data or nested lambdas.
def xa_air_l_scan_setq_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        e = head(stk)
        rem = tail(stk)
        if (not (pairp(e) and al_truthy(xa_air_proper_list_p(e)))):
            return xa_air_l_scan_setq_loop(rem, acc)
        elif (not symbolp(head(e))):
            return xa_air_l_scan_setq_loop(xa_air_l_push_setq_forms(e, rem), acc)
        else:
            hn = head(e)
            args = tail(e)
            if (al_eq(hn, sym("quote")) or al_eq(hn, sym("lambda")) or al_eq(hn, sym("__xa_vec_lit"))):
                return xa_air_l_scan_setq_loop(rem, acc)
            elif al_eq(hn, sym("__xa_setq")):
                nm = (symbol_to_string(head(args)) if (pairp(args) and symbolp(head(args))) else None)
                nacc = (acc if (nm is None) else xa_sb_put(nm, True, acc))
                rhs = nth(1, args)
                return xa_air_l_scan_setq_loop((cons(rhs, rem) if pairp(rhs) else rem), nacc)
            elif al_eq(hn, sym("case")):
                tail_2 = xa_air_l_push_case_scan(tail(args), rem)
                return xa_air_l_scan_setq_loop((cons(head(args), tail_2) if pairp(head(args)) else tail_2), acc)
            elif al_eq(hn, sym("cond")):
                return xa_air_l_scan_setq_loop(xa_air_l_push_cond_scan(args, rem), acc)
            else:
                return xa_air_l_scan_setq_loop(xa_air_l_push_setq_forms(args, rem), acc)

# Pre-scan a function or lambda body (which may be entirely immutable) for `__xa_setq` targets.
def xa_air_l_scan_setq_names(body):
    return xa_air_l_scan_setq_loop(body, None)

# Push every expression in a list onto a scope-aware AST worklist paired with the current bound-names set.
def xa_air_l_push_bound_all(xs, bnd, acc):
    if (xs is None):
        return acc
    else:
        return xa_air_l_push_bound_all(tail(xs), bnd, cons([head(xs), bnd], acc))

# Queue `let`/`let*` RHS expressions with their active bound-name set and return the extended sequential
# binding set.
def xa_air_l_push_let_bnd(bs, seq_p, bnd, acc):
    if (bs is None):
        return cons(bnd, acc)
    else:
        bn = xa_air_l_let_bind_name(head(bs))
        if (bn is None):
            return xa_air_l_push_let_bnd(tail(bs), seq_p, bnd, acc)
        else:
            s1 = cons([nth(1, bn), bnd], acc)
            nb = (xa_sb_put(head(bn), True, bnd) if al_truthy(seq_p) else bnd)
            return xa_air_l_push_let_bnd(tail(bs), seq_p, nb, s1)

# Queue `cond` clause test and body forms paired with the current lexical bound-name set.
def xa_air_l_push_cond_bnd(cls, bnd, acc):
    if (cls is None):
        return acc
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)))):
            return xa_air_l_push_cond_bnd(tail(cls), bnd, acc)
        else:
            return xa_air_l_push_cond_bnd(tail(cls), bnd, xa_air_l_push_bound_all(tail(cl), bnd, cons([head(cl), bnd], acc)))

# Queue `case` clause body forms paired with the current lexical bound-name set.
def xa_air_l_push_case_bnd(cls, bnd, acc):
    if (cls is None):
        return acc
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)))):
            return xa_air_l_push_case_bnd(tail(cls), bnd, acc)
        else:
            return xa_air_l_push_case_bnd(tail(cls), bnd, xa_air_l_push_bound_all(tail(cl), bnd, acc))

# Walk expressions tracking lexical shadowing to find outer mutable-variable keys written by `__xa_setq`.
def xa_air_l_collect_mkeys_loop(stk, env, seen, acc_rev):
    if (stk is None):
        return reverse(acc_rev)
    else:
        it = head(stk)
        rem = tail(stk)
        e = nth(0, it)
        bnd = nth(1, it)
        if (not (pairp(e) and al_truthy(xa_air_proper_list_p(e)))):
            return xa_air_l_collect_mkeys_loop(rem, env, seen, acc_rev)
        elif (not symbolp(head(e))):
            return xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(e, bnd, rem), env, seen, acc_rev)
        else:
            hn = symbol_to_string(head(e))
            args = tail(e)
            if (al_equal(hn, "quote") or al_equal(hn, "lambda") or al_equal(hn, "__xa_vec_lit")):
                return xa_air_l_collect_mkeys_loop(rem, env, seen, acc_rev)
            elif al_equal(hn, "__xa_setq"):
                nm = (symbol_to_string(head(args)) if (pairp(args) and symbolp(head(args))) else None)
                vh = (xa_sb_get_val(nm, env) if ((not (nm is None)) and (xa_sb_has_p(nm, bnd) is None)) else None)
                mkey = (nth(1, vh) if (pairp(vh) and al_eq(head(vh), sym("mut"))) else None)
                add_p = (al_bool((not (mkey is None))) and al_bool((xa_sb_has_p(mkey, seen) is None)))
                nseen = (xa_sb_put(mkey, True, seen) if al_truthy(add_p) else seen)
                nacc = (cons(mkey, acc_rev) if al_truthy(add_p) else acc_rev)
                nstk = (cons([nth(1, args), bnd], rem) if pairp(tail(args)) else rem)
                return xa_air_l_collect_mkeys_loop(nstk, env, nseen, nacc)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                if ((args is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return xa_air_l_collect_mkeys_loop(rem, env, seen, acc_rev)
                else:
                    seq_p = al_equal(hn, "let*")
                    pr = xa_air_l_push_let_bnd(head(args), seq_p, bnd, rem)
                    nbnd = (head(pr) if al_truthy(seq_p) else xa_air_l_bind_let_names(head(args), bnd))
                    return xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(tail(args), nbnd, tail(pr)), env, seen, acc_rev)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if ((args is None) or (tail(args) is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return xa_air_l_collect_mkeys_loop(rem, env, seen, acc_rev)
                else:
                    nbnd = xa_air_l_bind_sym_names(head(args), bnd)
                    s1 = cons([nth(1, args), bnd], rem)
                    return xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(tail(tail(args)), nbnd, s1), env, seen, acc_rev)
            elif al_equal(hn, "case"):
                nstk = (cons([head(args), bnd], xa_air_l_push_case_bnd(tail(args), bnd, rem)) if pairp(args) else rem)
                return xa_air_l_collect_mkeys_loop(nstk, env, seen, acc_rev)
            elif al_equal(hn, "cond"):
                return xa_air_l_collect_mkeys_loop(xa_air_l_push_cond_bnd(args, bnd, rem), env, seen, acc_rev)
            else:
                return xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(args, bnd, rem), env, seen, acc_rev)

# Deduplicate and append mutable-variable keys while preserving first-seen order.
def xa_air_l_union_mkeys_loop(xs, seen, acc_rev):
    if (xs is None):
        return reverse(acc_rev)
    else:
        k = head(xs)
        if al_truthy(xa_sb_has_p(k, seen)):
            return xa_air_l_union_mkeys_loop(tail(xs), seen, acc_rev)
        else:
            return xa_air_l_union_mkeys_loop(tail(xs), xa_sb_put(k, True, seen), cons(k, acc_rev))

# Collect the ordered union of outer mutable-variable keys and any keys mutated within a list of expressions.
def xa_air_l_collect_setq_mkeys(exprs, env, outer_mkeys):
    init_stk = xa_air_l_push_bound_all(exprs, {}, None)
    found = xa_air_l_collect_mkeys_loop(init_stk, env, {}, None)
    return xa_air_l_union_mkeys_loop(found, {}, reverse(xa_air_l_union_mkeys_loop(outer_mkeys, {}, None)))

# Queue `->>` step symbols and subexpressions paired with the current lexical bound-name set for
# free-variable analysis.
def xa_air_l_push_thread_bnd(steps, bnd, acc):
    if (steps is None):
        return acc
    else:
        s = head(steps)
        s1 = (cons([s, bnd], acc) if symbolp(s) else (xa_air_l_push_bound_all(s, bnd, acc) if (pairp(s) and al_truthy(xa_air_proper_list_p(s))) else acc))
        return xa_air_l_push_thread_bnd(tail(steps), bnd, s1)

# Compute the ordered list of captured `(name . outer-ssa)` free variables referenced inside a `lambda` body.
def xa_air_l_free_vars_loop(stk, env, st, seen, acc_rev):
    if (stk is None):
        return reverse(acc_rev)
    else:
        it = head(stk)
        rem = tail(stk)
        e = nth(0, it)
        bnd = nth(1, it)
        if symbolp(e):
            nm = symbol_to_string(e)
            if ((not al_truthy(xa_bi_alias_p(nm))) and
                (xa_sb_has_p(nm, bnd) is None) and
                (xa_sb_has_p(nm, seen) is None)):
                ev = xa_sb_get_val(nm, env)
                if (not (ev is None)):
                    ssa = xa_air_l_lookup_var(ev, st)
                    return xa_air_l_free_vars_loop(rem, env, st, xa_sb_put(nm, True, seen), cons(cons(nm, ssa), acc_rev))
                else:
                    return xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
            else:
                return xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
        elif (not (pairp(e) and al_truthy(xa_air_proper_list_p(e)))):
            return xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
        elif (not symbolp(head(e))):
            return xa_air_l_free_vars_loop(xa_air_l_push_bound_all(e, bnd, rem), env, st, seen, acc_rev)
        else:
            hn = symbol_to_string(head(e))
            args = tail(e)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
            elif al_equal(hn, "lambda"):
                if ((args is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
                else:
                    pr = xa_air_l_parse_params_full(head(args))
                    if al_truthy(xa_air_err_p(pr)):
                        return xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
                    else:
                        rns = nth(2, tail(pr))
                        nbnd = xa_air_l_seed_param_names_set(rns, bnd)
                        return xa_air_l_free_vars_loop(xa_air_l_push_bound_all(tail(args), nbnd, rem), env, st, seen, acc_rev)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                if ((args is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
                else:
                    seq_p = al_equal(hn, "let*")
                    pr = xa_air_l_push_let_bnd(head(args), seq_p, bnd, rem)
                    nbnd = (head(pr) if al_truthy(seq_p) else xa_air_l_bind_let_names(head(args), bnd))
                    return xa_air_l_free_vars_loop(xa_air_l_push_bound_all(tail(args), nbnd, tail(pr)), env, st, seen, acc_rev)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if ((args is None) or (tail(args) is None) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
                else:
                    nbnd = xa_air_l_bind_sym_names(head(args), bnd)
                    s1 = cons([nth(1, args), bnd], rem)
                    return xa_air_l_free_vars_loop(xa_air_l_push_bound_all(tail(tail(args)), nbnd, s1), env, st, seen, acc_rev)
            elif al_equal(hn, "case"):
                nstk = (cons([head(args), bnd], xa_air_l_push_case_bnd(tail(args), bnd, rem)) if pairp(args) else rem)
                return xa_air_l_free_vars_loop(nstk, env, st, seen, acc_rev)
            elif al_equal(hn, "cond"):
                return xa_air_l_free_vars_loop(xa_air_l_push_cond_bnd(args, bnd, rem), env, st, seen, acc_rev)
            elif al_equal(hn, "->>"):
                if (args is None):
                    return xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
                else:
                    return xa_air_l_free_vars_loop(cons([head(args), bnd], xa_air_l_push_thread_bnd(tail(args), bnd, rem)), env, st, seen, acc_rev)
            elif (al_truthy(xa_air_l_special_form_p(hn)) or al_truthy(xa_bi_alias_p(hn))):
                return xa_air_l_free_vars_loop(xa_air_l_push_bound_all(args, bnd, rem), env, st, seen, acc_rev)
            else:
                return xa_air_l_free_vars_loop(xa_air_l_push_bound_all(e, bnd, rem), env, st, seen, acc_rev)

# Seed a function or lambda entry environment from parameters, allocating mutable slots for any
# parameter mutated by `__xa_setq`.
def xa_air_l_seed_param_env_mut(params, raw_pnames, env, used, st):
    if (params is None):
        return [env, used, st]
    else:
        ssa_nm = nth(0, head(params))
        raw_nm = (head(raw_pnames) if pairp(raw_pnames) else ssa_nm)
        br = xa_air_l_bind_lex(raw_nm, ssa_nm, env, st)
        return xa_air_l_seed_param_env_mut(tail(params), (tail(raw_pnames) if pairp(raw_pnames) else None), head(br), xa_sb_put(ssa_nm, True, used), tail(br))

# Bind post-guard `body_0` SSA block parameters back to source parameter names, creating mutable slots
# where needed.
def xa_air_l_bind_body_params_mut(raw_pnames, bnames, env, bparams_acc, st):
    if (raw_pnames is None):
        return [env, reverse(bparams_acc), st]
    else:
        raw_nm = head(raw_pnames)
        bnm = head(bnames)
        br = xa_air_l_bind_lex(raw_nm, bnm, env, st)
        return xa_air_l_bind_body_params_mut(tail(raw_pnames), tail(bnames), head(br), cons([bnm, "val", None], bparams_acc), tail(br))

# Emit `l.load` instructions at offsets `36 + 8*i` from `l.clo.self` to unpack captured closure
# variables into the lambda entry environment.
def xa_air_l_emit_lam_caps_loop(caps, self_clo, idx, env, st):
    if (caps is None):
        return cons(env, st)
    else:
        orig_nm = head(head(caps))
        off = al_wrap((36 + al_wrap((8 * idx))))
        lr = xa_air_l_emit1("cap", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), self_clo], [sym("imm-i"), off]], st)
        br = xa_air_l_bind_lex(orig_nm, head(lr), env, tail(lr))
        return xa_air_l_emit_lam_caps_loop(tail(caps), self_clo, al_wrap((idx + 1)), head(br), tail(br))

# Mint a unique lifted lambda function name `__air_lam_<root>_<id>` avoiding collisions with existing signatures.
def xa_air_l_fresh_lam_name(root_fn, lam_id, fn_sigs):
    cand = xa_cat4("__air_lam_", root_fn, "_", number_to_string(lam_id))
    if (xa_sb_has_p(cand, fn_sigs) is None):
        return cons(cand, al_wrap((lam_id + 1)))
    else:
        return xa_air_l_fresh_lam_name(root_fn, al_wrap((lam_id + 1)), fn_sigs)

# Extract `(var <ssa>)` operands for captured outer values to pass into `h.clo.new`.
def xa_air_l_cap_vars_loop(caps, acc):
    if (caps is None):
        return reverse(acc)
    else:
        return xa_air_l_cap_vars_loop(tail(caps), cons([sym("var"), tail(head(caps))], acc))

# Extract a compiler-injected leading `(__xa_lam_ret "<kind>")` return-guard directive from a lambda body,
# returning `(cons kind-str remaining-body)` or `(cons nil body0)` when absent.
def xa_air_l_extract_lam_ret(body0):
    if (pairp(body0) and pairp(tail(body0))):
        hd = head(body0)
        if (pairp(hd) and
            al_truthy(xa_air_proper_list_p(hd)) and
            al_num_eq(xa_list_len(hd), 2) and
            al_truthy(xa_air_l_sym_eq(head(hd), "__xa_lam_ret")) and
            stringp(nth(1, hd))):
            return cons(nth(1, hd), tail(body0))
        else:
            return cons(None, body0)
    else:
        return cons(None, body0)

# Lambda-lift an anonymous `(lambda params body...)` into a top-level AIR function, record it in module
# state, and emit `h.clo.new` with its captures.
def xa_air_l_lower_lambda(pforms, body0, env, st):
    if (not al_truthy(xa_air_proper_list_p(pforms))):
        return cons(xa_air_err("air-lower: lambda params must be proper list"), st)
    else:
        pr = xa_air_l_parse_params_full(pforms)
        if al_truthy(xa_air_err_p(pr)):
            return cons(pr, st)
        else:
            pinfo = tail(pr)
            params = nth(0, pinfo)
            pguards = nth(1, pinfo)
            raw_pnames = nth(2, pinfo)
            lret = xa_air_l_extract_lam_ret(body0)
            lam_ret_gk = head(lret)
            body = xa_air_l_strip_contracts(tail(lret))
            if (xa_list_len(params) > 1030):
                return cons(xa_air_err("air-lower: Too many function parameters (max 1030)"), st)
            elif (body is None):
                return cons(xa_air_err("air-lower: empty lambda body"), st)
            else:
                bnd0 = xa_air_l_seed_param_names_set(raw_pnames, {})
                caps = xa_air_l_free_vars_loop(xa_air_l_push_bound_all(body, bnd0, None), env, st, {}, None)
                fn_sigs0 = xa_air_l_st_fnsigs(st)
                root0 = (
                    lambda rf:
                        (
                            rf
                            if (stringp(rf) and (al_len(rf) > 0))
                            else (lambda cf: (cf if stringp(cf) else "fn"))(xa_air_l_st_fn(st))
                        )
                )(xa_air_l_st_rootfn(st))
                lnr = xa_air_l_fresh_lam_name(root0, xa_air_l_st_lamid(st), fn_sigs0)
                lam_name = head(lnr)
                nlam_id = tail(lnr)
                retcnt = (
                    1
                    if (not (lam_ret_gk is None))
                    else xa_air_l_infer_fn_retcnt(body, xa_append_fast(raw_pnames, caps), cons(fn_sigs0, True))
                )
                rguards = (
                    None
                    if ((lam_ret_gk is None) or al_equal(lam_ret_gk, "any"))
                    else (lambda gk: (None if (gk is None) else [gk]))(xa_air_l_guard_kind_sym(lam_ret_gk))
                )
                if (retcnt > 8):
                    return cons(xa_air_err("values: more than 8 return values not supported"), st)
                else:
                    has_pguards = xa_air_l_has_nonnil_p(pguards)
                    self_tgt = ("body_0" if al_truthy(has_pguards) else "entry")
                    sq = xa_air_l_scan_setq_names(body)
                    eu = xa_air_l_seed_param_env(params, {}, {})
                    used0 = tail(eu)
                    st_lam1 = xa_air_l_st_mk_lam(st, lam_name, xa_list_len(params), retcnt, fn_sigs0, rguards, self_tgt, (pguards if al_truthy(has_pguards) else None), nlam_id, sq, root0, used0)
                    st_ent0 = xa_air_l_open_blk("entry", params, None, st_lam1)
                    cap_res = (
                        cons({}, st_ent0)
                        if (caps is None)
                        else (
                            lambda scr:
                                xa_air_l_emit_lam_caps_loop(caps, head(scr), 0, {}, tail(scr))
                        )(xa_air_l_emit1("sclo", "val", "l.clo.self", None, st_ent0))
                    )
                    env1 = head(cap_res)
                    st_ent1 = tail(cap_res)
                    prep = (
                        (
                            lambda se:
                                cons(nth(0, se), nth(2, se))
                        )(xa_air_l_seed_param_env_mut(params, raw_pnames, env1, used0, st_ent1))
                        if (not al_truthy(has_pguards))
                        else (
                            lambda gr:
                                (
                                    lambda gvars:
                                        (
                                            lambda st1:
                                                (
                                                    lambda bvr:
                                                        (
                                                            lambda bpnames:
                                                                (
                                                                    lambda bp_specs:
                                                                        (
                                                                            lambda st2:
                                                                                (
                                                                                    lambda bb:
                                                                                        cons(nth(0, bb), nth(2, bb))
                                                                                )(xa_air_l_bind_body_params_mut(raw_pnames, bpnames, env1, None, st2))
                                                                        )(xa_air_l_open_blk_mut("body_0", bp_specs, None, tail(bvr)))
                                                                )(xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(bpnames, None), None))
                                                        )(head(bvr))
                                                )(xa_air_l_fresh_vals_loop("bp_", xa_list_len(params), st1, None))
                                        )(xa_air_l_close_blk(xa_air_l_jump_term("body_0", gvars, tail(gr)), tail(gr)))
                                )(head(gr))
                        )(xa_air_l_emit_param_guards_loop(params, pguards, st_ent1, None))
                    )
                    res = xa_air_l_eval_seq(body, head(prep), True, xa_air_l_retcnt_capacity(retcnt), None, tail(prep))
                    vres = head(res)
                    st_end = tail(res)
                    if al_eq(head(vres), sym("err")):
                        return cons(xa_air_err(nth(1, vres)), st)
                    else:
                        raw_blks = reverse(xa_air_l_st_fblks(st_end))
                        bi = xa_air_l_build_blks_loop(raw_blks, 0, xa_air_l_st_loophdr(st_end), self_tgt, None, {}, None, 0, {})
                        rets = xa_air_l_n_vals(xa_air_l_retcnt_capacity(retcnt), None)
                        lam_caps = xa_air_l_st_rcaps(st_end)
                        lam_fn = xa_air_mk_fn(
                            lam_name,
                            params,
                            rets,
                            0,
                            lam_caps,
                            xa_air_list_to_vec(nth(0, bi)),
                            nth(1, bi),
                            nth(2, bi),
                            nth(3, bi),
                            (["var-results"] if (retcnt < 0) else None)
                        )
                        fn_sigs1 = xa_sb_put(lam_name, [xa_list_len(params), retcnt, lam_caps, rguards], xa_air_l_st_fnsigs(st_end))
                        nlifted = cons(lam_fn, xa_air_l_st_lifted(st_end))
                        st_back = xa_air_l_st_restore_lam(st, st_end, fn_sigs1, nlifted)
                        cattrs = xa_air_l_caps_attrs(lam_caps)
                        st_cap = xa_air_l_st_add_cap(st_back, lam_caps)
                        clo_args = cons([sym("imm-sym"), lam_name], xa_air_l_cap_vars_loop(caps, None))
                        cr = xa_air_l_emit1_attrs("clo", "val", "h.clo.new", clo_args, cattrs, st_cap)
                        return cons(xa_air_ok(head(cr)), tail(cr))

# Unbox raw-f64-struct constructor fields: an `h.check` of kind `f64` (trapping with `type` like a field type guard;
# dropped when the field is proven f64) then `h.f64.unbox`, which reuses the raw register of a same-block f64 result
# whose box H->L lowering then elides.
def xa_air_l_unbox_f64_loop(vnames, st, acc):
    if (vnames is None):
        return cons(reverse(acc), st)
    else:
        v = head(vnames)
        cr = xa_air_l_emit1("fc", "val", "h.check", [[sym("imm-kind"), "f64"], [sym("var"), v]], st)
        ur = xa_air_l_emit1("fu", "f64", "h.f64.unbox", [[sym("var"), head(cr)]], tail(cr))
        return xa_air_l_unbox_f64_loop(tail(vnames), tail(ur), cons(head(ur), acc))

# Store unboxed `f64` or `i64` field values sequentially at byte offsets `16 + 8*i` of a freshly
# allocated raw struct.
def xa_air_l_store_raw_fields(mty, p, uvars, idx, st):
    if (uvars is None):
        return st
    else:
        st1 = xa_air_l_emit_0("l.store", [
            [sym("imm-type"), mty],
            [sym("var"), p],
            [sym("imm-i"), al_wrap((16 + al_wrap((idx * 8))))],
            [sym("var"), head(uvars)]
        ], st)
        return xa_air_l_store_raw_fields(mty, p, tail(uvars), al_wrap((idx + 1)), st1)

# Strip an outer `(quote sym)` wrapper from a raw-struct tag argument if present.
def xa_air_l_unwrap_tag_sym(tag_q):
    if (pairp(tag_q) and
        al_truthy(xa_air_proper_list_p(tag_q)) and
        al_truthy(xa_air_l_sym_eq(head(tag_q), "quote")) and
        pairp(tail(tag_q))):
        return nth(1, tag_q)
    else:
        return tag_q

# Lower `__xa_raw_f64_struct`: unbox f64 fields, allocate a subtag-120 object, store its tag and unboxed
# fields, and tag as pointer 5.
def xa_air_l_emit_raw_f64_struct(tag_q, vnames, st):
    ur = xa_air_l_unbox_f64_loop(vnames, st, None)
    uvars = head(ur)
    st1 = tail(ur)
    tr = xa_air_l_quote_eval(xa_air_l_unwrap_tag_sym(tag_q), st1)
    tag_v = head(tr)
    st2 = tail(tr)
    k = xa_list_len(uvars)
    totb = al_wrap((16 + al_wrap((k * 8))))
    hdr = al_wrap((al_wrap((totb * 256)) + 120))
    pr = xa_air_l_emit1("rs", "ptr", "l.alloc", [[sym("imm-i"), totb], [sym("imm-i"), hdr]], st2)
    p = head(pr)
    __th_1 = xa_air_l_emit_0("l.store", [[sym("imm-type"), "val"], [sym("var"), p], [sym("imm-i"), 8], [sym("var"), tag_v]], tail(pr))
    __th_2 = xa_air_l_store_raw_fields("f64", p, uvars, 0, __th_1)
    return xa_air_l_emit1("rfs", "val", "l.tag", [[sym("var"), p], [sym("imm-i"), 5]], __th_2)

# Emit inline fixnum-shift fast paths plus bignum `rt_val_to_raw_i64` / `trap i64` slow paths to unbox
# raw-i64-struct fields.
def xa_air_l_unbox_i64_loop(vnames, st, acc):
    if (vnames is None):
        return cons(reverse(acc), st)
    else:
        v = head(vnames)
        wr = xa_air_l_emit1("iw", "i64", "l.val.bits", [[sym("var"), v]], st)
        w = head(wr)
        tgr = xa_air_l_emit1("itg", "i64", "l.and", [[sym("var"), w], [sym("imm-i"), 7]], tail(wr))
        isf = xa_air_l_emit1("ifx", "b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 0]], tail(tgr))
        bf = xa_air_l_fresh_blk("rif_", tail(isf))
        bs = xa_air_l_fresh_blk("ris_", tail(bf))
        bd = xa_air_l_fresh_blk("rid_", tail(bs))
        bt = xa_air_l_fresh_blk("rit_", tail(bd))
        bb = xa_air_l_fresh_blk("rib_", tail(bt))
        st1 = xa_air_l_close_blk(xa_air_mk_term(
            "br",
            [[sym("var"), head(isf)], [sym("blk-ref"), head(bf), None], [sym("blk-ref"), head(bs), None]],
            None,
            None
        ), tail(bb))
        st2 = xa_air_l_open_blk(head(bf), None, None, st1)
        rfr = xa_air_l_emit1("irf", "i64", "l.sar", [[sym("var"), w], [sym("imm-i"), 3]], st2)
        st3 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), head(bd), [[sym("var"), head(rfr)]]]], None, None), tail(rfr))
        st4 = xa_air_l_open_blk(head(bs), None, ["cold"], st3)
        is6 = xa_air_l_emit1("ib6", "b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 6]], st4)
        st4a = xa_air_l_close_blk(xa_air_mk_term(
            "br",
            [[sym("var"), head(is6)], [sym("blk-ref"), head(bb), None], [sym("blk-ref"), head(bt), None]],
            None,
            None
        ), tail(is6))
        st4b = xa_air_l_open_blk(head(bt), None, ["cold"], st4a)
        st4c = xa_air_l_close_blk(xa_air_mk_term("trap", [[sym("imm-sym"), "i64"], [sym("var"), v]], None, None), st4b)
        st4d = xa_air_l_open_blk(head(bb), None, ["cold"], st4c)
        rsr = xa_air_l_emit1("irs", "i64", "call.rt", [[sym("imm-sym"), "rt_val_to_raw_i64"], [sym("var"), v]], st4d)
        st5 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), head(bd), [[sym("var"), head(rsr)]]]], None, None), tail(rsr))
        rvr = xa_air_l_fresh_val("iru_", st5)
        st6 = xa_air_l_open_blk(head(bd), [[head(rvr), "i64", None]], None, tail(rvr))
        return xa_air_l_unbox_i64_loop(tail(vnames), st6, cons(head(rvr), acc))

# Lower `__xa_raw_i64_struct`: unbox i64 fields, allocate a subtag-152 object, store its tag and unboxed
# fields, and tag as pointer 5.
def xa_air_l_emit_raw_i64_struct(tag_q, vnames, st):
    ur = xa_air_l_unbox_i64_loop(vnames, st, None)
    rvars = head(ur)
    st1 = tail(ur)
    tr = xa_air_l_quote_eval(xa_air_l_unwrap_tag_sym(tag_q), st1)
    tag_v = head(tr)
    st2 = tail(tr)
    k = xa_list_len(rvars)
    totb = al_wrap((16 + al_wrap((k * 8))))
    hdr = al_wrap((al_wrap((totb * 256)) + 152))
    pr = xa_air_l_emit1("rs", "ptr", "l.alloc", [[sym("imm-i"), totb], [sym("imm-i"), hdr]], st2)
    p = head(pr)
    __th_1 = xa_air_l_emit_0("l.store", [[sym("imm-type"), "val"], [sym("var"), p], [sym("imm-i"), 8], [sym("var"), tag_v]], tail(pr))
    __th_2 = xa_air_l_store_raw_fields("i64", p, rvars, 0, __th_1)
    return xa_air_l_emit1("ris", "val", "l.tag", [[sym("var"), p], [sym("imm-i"), 5]], __th_2)

# Lower constant-index `__xa_raw_f64_ref` on a raw f64 struct known to hold field `ci`: load the field and box it with
# `h.f64.box` (elided by H->L lowering when only same-block f64 consumers use it).
def xa_air_l_emit_raw_known_f64_ref(obj_v, ci, st):
    fvr = xa_air_l_emit1("rfv", "f64", "l.load", [
        [sym("imm-type"), "f64"],
        [sym("var"), obj_v],
        [sym("imm-i"), al_wrap((11 + al_wrap((al_wrap((ci - 1)) * 8))))]
    ], st)
    return xa_air_l_emit1("rfb", "val", "h.f64.box", [[sym("var"), head(fvr)]], tail(fvr))

# Lower constant-index `__xa_raw_i64_ref` on a raw i64 struct known to hold field `ci`: load the field and box it as a
# fixnum, or as a bignum through cold `rt_i64_to_val` when it does not fit.
def xa_air_l_emit_raw_known_i64_ref(obj_v, ci, st):
    rvr = xa_air_l_emit1("rrv", "i64", "l.load", [
        [sym("imm-type"), "i64"],
        [sym("var"), obj_v],
        [sym("imm-i"), al_wrap((11 + al_wrap((al_wrap((ci - 1)) * 8))))]
    ], st)
    rv = head(rvr)
    shr = xa_air_l_fresh_val("rsh_", tail(rvr))
    ovfr = xa_air_l_fresh_val("rov_", tail(shr))
    st1 = xa_air_l_emit_inst(xa_air_mk_inst(
        [[head(shr), "i64"], [head(ovfr), "b1"]],
        "l.mul.ovf",
        [[sym("var"), rv], [sym("imm-i"), 8]],
        None,
        None,
        None
    ), tail(ovfr))
    bo = xa_air_l_fresh_blk("rso_", st1)
    bv = xa_air_l_fresh_blk("rsv_", tail(bo))
    bj = xa_air_l_fresh_blk("rsj_", tail(bv))
    st2 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        [[sym("var"), head(ovfr)], [sym("blk-ref"), head(bv), None], [sym("blk-ref"), head(bo), None]],
        None,
        None
    ), tail(bj))
    fwr = xa_air_l_emit1("rfx", "val", "l.fix.word", [[sym("var"), head(shr)]], xa_air_l_open_blk(head(bo), None, None, st2))
    st3 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(fwr)]]]], None, None), tail(fwr))
    bvr = xa_air_l_emit1("rbg", "val", "call.rt", [[sym("imm-sym"), "rt_i64_to_val"], [sym("var"), rv]], xa_air_l_open_blk(head(bv), None, ["cold"], st3))
    st4 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(bvr)]]]], None, None), tail(bvr))
    resr = xa_air_l_fresh_val("rr_", st4)
    return cons(head(resr), xa_air_l_open_blk(head(bj), [[head(resr), "val", None]], None, tail(resr)))

# Field count of the raw struct (subtag `sub`) that symbol `e` names in `env` when it is a struct parameter whose
# guard dominates the whole body (or was elided as proven): the third table of the function's FBIP slot. Else nil.
def xa_air_l_known_raw_struct_nf(sub, e, env, st):
    fb = xa_air_l_st_fbip(st)
    if ((not pairp(fb)) or (not pairp(tail(fb))) or (not pairp(tail(tail(fb)))) or (not symbolp(e))):
        return None
    else:
        km = nth(2, fb)
        vh = xa_sb_get_val(symbol_to_string(e), env)
        hit = (xa_sb_get_val(vh, km) if (stringp(vh) and (not (km is None))) else None)
        if (pairp(hit) and al_equal(head(hit), sub)):
            return tail(hit)
        else:
            return None

# Map `(pname sub nf)` struct/tuple and `(pname 'opt kind)` optional parameter entries through the entry
# environment to SSA name -> `(sub . nf)` or `('opt . kind)`.
def xa_air_l_known_struct_map(kst, env, acc):
    if (kst is None):
        return acc
    else:
        it = head(kst)
        vh = xa_sb_get_val(nth(0, it), env)
        tag = nth(1, it)
        return xa_air_l_known_struct_map(tail(kst), env, (
            xa_sb_put(vh, cons(tag, nth(2, it)), acc)
            if (stringp(vh) and (numberp(tag) or al_eq(tag, sym("opt"))))
            else acc
        ))

# Map `(pname uniq base)` unique (`!T`) parameter entries through the entry environment to ownership entries at arena
# depth 0 (the `__u:<param>` seeds).
def xa_air_l_uniq_param_map(kst, env, acc):
    if (kst is None):
        return acc
    else:
        vh = xa_sb_get_val(nth(0, head(kst)), env)
        return xa_air_l_uniq_param_map(tail(kst), env, (
            xa_sb_put(xa_air_l_uniq_key(nth(0, head(kst)), vh), cons(nth(2, head(kst)), 0), acc)
            if (stringp(vh) and al_eq(nth(1, head(kst)), sym("uniq")))
            else acc
        ))

# Lower constant-index `__xa_raw_{f64,i64}_ref`: check tag/subtag via `h.is`, refine to the exact raw-struct kind
# after the subtag check, verify header size, load and box the raw field (with overflow-to-bignum for i64), or
# fall back to `rt_b_vec_ref`.
def xa_air_l_emit_raw_checked_ref(sub, obj_v, ci, st):
    reqb = al_wrap((16 + al_wrap((ci * 8))))
    off = al_wrap((11 + al_wrap((al_wrap((ci - 1)) * 8))))
    kstr = ("raw-f64-struct" if al_num_eq(sub, 120) else "raw-i64-struct")
    kr = xa_air_l_emit1("rsk", "b1", "h.is", [[sym("imm-kind"), kstr], [sym("var"), obj_v]], st)
    bl = xa_air_l_fresh_blk("rsl_", tail(kr))
    bf = xa_air_l_fresh_blk("rsf_", tail(bl))
    bs = xa_air_l_fresh_blk("rss_", tail(bf))
    bj = xa_air_l_fresh_blk("rsj_", tail(bs))
    st1 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        [[sym("var"), head(kr)], [sym("blk-ref"), head(bl), None], [sym("blk-ref"), head(bs), None]],
        None,
        None
    ), tail(bj))
    st2 = xa_air_l_open_blk(head(bl), None, None, st1)
    vrv = xa_air_l_emit1("rsr", "val", "h.refine", [[sym("var"), obj_v], [sym("imm-fact"), ["kind", kstr]]], st2)
    rv = head(vrv)
    hdrr = xa_air_l_emit1("rhdr", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), rv], [sym("imm-i"), -5]], tail(vrv))
    szr = xa_air_l_emit1("rsz", "i64", "l.shr", [[sym("var"), head(hdrr)], [sym("imm-i"), 8]], tail(hdrr))
    szok = xa_air_l_emit1("rlen", "b1", "l.uge", [[sym("var"), head(szr)], [sym("imm-i"), reqb]], tail(szr))
    st3 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        [[sym("var"), head(szok)], [sym("blk-ref"), head(bf), None], [sym("blk-ref"), head(bs), None]],
        None,
        None
    ), tail(szok))
    st4 = xa_air_l_open_blk(head(bf), None, None, st3)
    st5 = (
        (
            lambda fvr:
                (
                    lambda bpr:
                        (
                            lambda st4a:
                                (
                                    lambda bxr:
                                        xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(bxr)]]]], None, None), tail(bxr))
                                )(xa_air_l_emit1("fbx", "val", "l.tag", [[sym("var"), head(bpr)], [sym("imm-i"), 5]], st4a))
                        )(xa_air_l_emit_0("l.store", [[sym("imm-type"), "f64"], [sym("var"), head(bpr)], [sym("imm-i"), 8], [sym("var"), head(fvr)]], tail(bpr)))
                )(xa_air_l_emit1("fbp", "ptr", "l.alloc", [[sym("imm-i"), 16], [sym("imm-i"), 4312]], tail(fvr)))
        )(xa_air_l_emit1("rfv", "f64", "l.load", [[sym("imm-type"), "f64"], [sym("var"), rv], [sym("imm-i"), off]], st4))
        if al_num_eq(sub, 120)
        else (
            lambda rvr:
                (
                    lambda iv:
                        (
                            lambda shr:
                                (
                                    lambda ovfr:
                                        (
                                            lambda st4a:
                                                (
                                                    lambda bo:
                                                        (
                                                            lambda bv:
                                                                (
                                                                    lambda st4b:
                                                                        (
                                                                            lambda st4c:
                                                                                (
                                                                                    lambda fwr:
                                                                                        (
                                                                                            lambda st4d:
                                                                                                (
                                                                                                    lambda st4e:
                                                                                                        (
                                                                                                            lambda bvr:
                                                                                                                xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(bvr)]]]], None, None), tail(bvr))
                                                                                                        )(xa_air_l_emit1("rbg", "val", "call.rt", [[sym("imm-sym"), "rt_i64_to_val"], [sym("var"), iv]], st4e))
                                                                                                )(xa_air_l_open_blk(head(bv), None, ["cold"], st4d))
                                                                                        )(xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(fwr)]]]], None, None), tail(fwr)))
                                                                                )(xa_air_l_emit1("rfx", "val", "l.fix.word", [[sym("var"), head(shr)]], st4c))
                                                                        )(xa_air_l_open_blk(head(bo), None, None, st4b))
                                                                )(xa_air_l_close_blk(xa_air_mk_term(
                                                                        "br",
                                                                        [[sym("var"), head(ovfr)], [sym("blk-ref"), head(bv), None], [sym("blk-ref"), head(bo), None]],
                                                                        None,
                                                                        None
                                                                    ), tail(bv)))
                                                        )(xa_air_l_fresh_blk("rsv_", tail(bo)))
                                                )(xa_air_l_fresh_blk("rso_", st4a))
                                        )(xa_air_l_emit_inst(xa_air_mk_inst(
                                                [[head(shr), "i64"], [head(ovfr), "b1"]],
                                                "l.mul.ovf",
                                                [[sym("var"), iv], [sym("imm-i"), 8]],
                                                None,
                                                None,
                                                None
                                            ), tail(ovfr)))
                                )(xa_air_l_fresh_val("rov_", tail(shr)))
                        )(xa_air_l_fresh_val("rsh_", tail(rvr)))
                )(head(rvr))
        )(xa_air_l_emit1("rrv", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), rv], [sym("imm-i"), off]], st4))
    )
    st6 = xa_air_l_open_blk(head(bs), None, ["cold"], st5)
    cir = xa_air_l_emit_int(ci, st6)
    svr = xa_air_l_emit1("rsv", "val", "call.rt", [[sym("imm-sym"), "rt_b_vec_ref"], [sym("var"), obj_v], [sym("var"), head(cir)]], tail(cir))
    st7 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(svr)]]]], None, None), tail(svr))
    resr = xa_air_l_fresh_val("rr_", st7)
    st8 = xa_air_l_open_blk(head(bj), [[head(resr), "val", None]], None, tail(resr))
    return cons(head(resr), st8)

# Return true when every byte of `s` from index `i` through `n - 1` is 7-bit ASCII (< 128).
def xa_air_l_symcase_ascii_p(s, i, n):
    if (i >= n):
        return True
    elif (al_at(s, i) >= 128):
        return None
    else:
        return xa_air_l_symcase_ascii_p(s, al_wrap((i + 1)), n)

# Sample one discriminating byte from a symbol name (`>= 0` fixed offset, `-1` last, `-2` mid, `<= -100` clamped).
def xa_air_l_symcase_byte_at(s, sel):
    if (sel >= 0):
        return al_at(s, sel)
    elif al_num_eq(sel, -1):
        return al_at(s, al_wrap((al_len(s) - 1)))
    elif (sel <= -100):
        k = al_wrap((-100 - sel))
        lst = al_wrap((al_len(s) - 1))
        return al_at(s, (k if (k < lst) else lst))
    else:
        return al_at(s, (al_len(s) >> 1))

# Pack symbol length and up to two sampled bytes into a compact hash pre-key.
def xa_air_l_symcase_key(s, sel1, sel2):
    n = al_len(s)
    b1 = (0 if (sel1 is None) else xa_air_l_symcase_byte_at(s, sel1))
    b2 = (0 if (sel2 is None) else xa_air_l_symcase_byte_at(s, sel2))
    return al_wrap((al_wrap((n << 16)) + al_wrap((al_wrap((b1 << 8)) + b2))))

# Combine symbol length and three sampled bytes via shifts and XOR when two bytes cannot disambiguate all keys.
def xa_air_l_symcase_key3(s, sel1, sel2, sel3):
    n = al_len(s)
    b1 = xa_air_l_symcase_byte_at(s, sel1)
    b2 = xa_air_l_symcase_byte_at(s, sel2)
    b3 = xa_air_l_symcase_byte_at(s, sel3)
    return (((al_wrap((n << 18)) ^ al_wrap((b1 << 11))) ^ al_wrap((b2 << 5))) ^ b3)

# Build candidate byte-offset selectors `0..lim-1` plus `-1` (last byte) and `-2` (midpoint).
def xa_air_l_symcase_cands_loop(cur, lim, acc):
    if (cur >= lim):
        return reverse(cons(-2, cons(-1, acc)))
    else:
        return xa_air_l_symcase_cands_loop(al_wrap((cur + 1)), lim, cons(cur, acc))

# Build clamped byte-offset selectors `-100 - k` for offsets `k` in `cur..lim-1` to distinguish mixed-length names.
def xa_air_l_symcase_clamp_cands_loop(cur, lim, acc):
    if (cur >= lim):
        return reverse(acc)
    else:
        return xa_air_l_symcase_clamp_cands_loop(al_wrap((cur + 1)), lim, cons(al_wrap((-100 - cur)), acc))

# Take at most `n` leading elements of `xs` to bound the 3-byte selector triple search.
def xa_air_l_symcase_take(xs, n, acc):
    if ((xs is None) or (n <= 0)):
        return reverse(acc)
    else:
        return xa_air_l_symcase_take(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))

# Test whether a 0-, 1-, or 2-byte selector tuple assigns a unique pre-key to every symbol entry.
def xa_air_l_symcase_pair_keys(syms, sel1, sel2, seen, acc):
    if (syms is None):
        return reverse(acc)
    else:
        it = head(syms)
        k = xa_air_l_symcase_key(head(it), sel1, sel2)
        if al_truthy(xa_sb_has_p(k, seen)):
            return None
        else:
            return xa_air_l_symcase_pair_keys(tail(syms), sel1, sel2, xa_sb_put(k, True, seen), cons(cons(k, it), acc))

# Test whether a 3-byte selector triple assigns a unique pre-key to every symbol entry.
def xa_air_l_symcase_pair_keys3(syms, sel1, sel2, sel3, seen, acc):
    if (syms is None):
        return reverse(acc)
    else:
        it = head(syms)
        k = xa_air_l_symcase_key3(head(it), sel1, sel2, sel3)
        if al_truthy(xa_sb_has_p(k, seen)):
            return None
        else:
            return xa_air_l_symcase_pair_keys3(tail(syms), sel1, sel2, sel3, xa_sb_put(k, True, seen), cons(cons(k, it), acc))

# Search pairs of byte-offset selectors for a collision-free symbol pre-key.
def xa_air_l_symcase_find_sels2(syms, c1, rem2, allc):
    if (c1 is None):
        return None
    elif (rem2 is None):
        nx = tail(c1)
        if ((nx is None) or (tail(nx) is None)):
            return None
        else:
            return xa_air_l_symcase_find_sels2(syms, nx, tail(nx), allc)
    else:
        res = xa_air_l_symcase_pair_keys(syms, head(c1), head(rem2), None, None)
        if (not (res is None)):
            return [head(c1), head(rem2), res]
        else:
            return xa_air_l_symcase_find_sels2(syms, c1, tail(rem2), allc)

# Try single byte-offset selectors first before falling back to 2-byte selector pairs.
def xa_air_l_symcase_find_sels1(syms, cands, allc):
    if (cands is None):
        return xa_air_l_symcase_find_sels2(syms, allc, (tail(allc) if pairp(allc) else None), allc)
    else:
        res = xa_air_l_symcase_pair_keys(syms, head(cands), None, None, None)
        if (not (res is None)):
            return [head(cands), None, res]
        else:
            return xa_air_l_symcase_find_sels1(syms, tail(cands), allc)

# Search ordered selector triples from the candidate list for a collision-free 3-byte pre-key.
def xa_air_l_symcase_find_sels3(syms, c1, c2, c3):
    if (c1 is None):
        return None
    elif ((c2 is None) or (tail(c2) is None)):
        if (tail(c1) is None):
            return None
        else:
            n2 = tail(tail(c1))
            return xa_air_l_symcase_find_sels3(syms, tail(c1), n2, (tail(n2) if pairp(n2) else None))
    elif (c3 is None):
        return xa_air_l_symcase_find_sels3(syms, c1, tail(c2), tail(tail(c2)))
    else:
        r = xa_air_l_symcase_pair_keys3(syms, head(c1), head(c2), head(c3), None, None)
        if (not (r is None)):
            return [head(c1), head(c2), head(c3), r]
        else:
            return xa_air_l_symcase_find_sels3(syms, c1, c2, tail(c3))

# Find the simplest collision-free byte-selector tuple (0, 1, 2, or 3 bytes) distinguishing all case symbols.
def xa_air_l_symcase_find_sels(syms, minlen, maxlen):
    res0 = xa_air_l_symcase_pair_keys(syms, None, None, None, None)
    if (not (res0 is None)):
        return [None, None, None, res0]
    else:
        lim = (minlen if (minlen < 16) else 16)
        clim = (maxlen if (maxlen < 16) else 16)
        cands = xa_append_fast(
            xa_air_l_symcase_cands_loop(0, lim, None),
            xa_air_l_symcase_clamp_cands_loop(lim, clim, None)
        )
        r12 = xa_air_l_symcase_find_sels1(syms, cands, cands)
        if (not (r12 is None)):
            return [head(r12), nth(1, r12), None, nth(2, r12)]
        else:
            r3 = xa_air_l_symcase_pair_keys3(syms, 0, -2, -1, None, None)
            if (not (r3 is None)):
                return [0, -2, -1, r3]
            else:
                tc = xa_air_l_symcase_take(cands, 12, None)
                return xa_air_l_symcase_find_sels3(syms, tc, (tail(tc) if pairp(tc) else None), (tail(tail(tc)) if (pairp(tc) and pairp(tail(tc))) else None))

# Round a symbol count up to the next power of two (minimum `p`) for perfect-hash table sizing.
def xa_air_l_symcase_next_pow2(n, p):
    if (p >= n):
        return p
    else:
        return xa_air_l_symcase_next_pow2(n, al_wrap((p * 2)))

# Test whether `((key * mult) >> sh) & mask` maps every symbol pre-key to a distinct table slot.
def xa_air_l_symcase_try_slots(klist, mask, mult, sh, smap):
    if (klist is None):
        return smap
    else:
        it = head(klist)
        key = head(it)
        slot = ((al_wrap((key * mult)) >> (sh & 63)) & mask)
        if al_truthy(xa_sb_has_p(slot, smap)):
            return None
        else:
            return xa_air_l_symcase_try_slots(tail(klist), mask, mult, sh, xa_sb_put(slot, tail(it), smap))

# Search candidate right-shift amounts for a collision-free multiplicative perfect hash.
def xa_air_l_symcase_try_shifts(klist, mask, mult, shifts):
    if (shifts is None):
        return None
    else:
        sh = head(shifts)
        hit = xa_air_l_symcase_try_slots(klist, mask, mult, sh, None)
        if (not (hit is None)):
            return cons(sh, hit)
        else:
            return xa_air_l_symcase_try_shifts(klist, mask, mult, tail(shifts))

# Search candidate hash multipliers for a collision-free slot mapping.
def xa_air_l_symcase_try_mults(klist, mask, mults, shifts):
    if (mults is None):
        return None
    else:
        mult = head(mults)
        hit = xa_air_l_symcase_try_shifts(klist, mask, mult, shifts)
        if (not (hit is None)):
            return cons(mult, hit)
        else:
            return xa_air_l_symcase_try_mults(klist, mask, tail(mults), shifts)

# Search candidate power-of-two table sizes (up to 256) for a minimal collision-free perfect hash.
def xa_air_l_symcase_try_ms(klist, ms, mults, shifts):
    if (ms is None):
        return None
    else:
        m = head(ms)
        hit = xa_air_l_symcase_try_mults(klist, al_wrap((m - 1)), mults, shifts)
        if (not (hit is None)):
            return [m, head(hit), head(tail(hit)), tail(tail(hit))]
        else:
            return xa_air_l_symcase_try_ms(klist, tail(ms), mults, shifts)

# Solve an O(1) multiplicative perfect hash `(sel1 sel2 msz mult sh smap sel3)` for a symbol `case`, or nil.
def xa_air_l_symcase_solve(syms, cnt, minlen, maxlen):
    sels = xa_air_l_symcase_find_sels(syms, minlen, maxlen)
    if (sels is None):
        return None
    else:
        sel1 = head(sels)
        sel2 = nth(1, sels)
        sel3 = nth(2, sels)
        klist = nth(3, sels)
        m0 = xa_air_l_symcase_next_pow2(cnt, 4)
        m1 = (al_wrap((m0 * 2)) if (al_wrap((m0 * 2)) < 256) else 256)
        m2 = (al_wrap((m0 * 4)) if (al_wrap((m0 * 4)) < 256) else 256)
        ms = (None if (m0 > 256) else ([256] if al_num_eq(m0, 256) else ([m0, m1] if al_num_eq(m1, m2) else [m0, m1, m2])))
        s1 = [16, 8, 0, 12, 4, 20, 24, 28, 22, 18, 14, 10, 6, 2, 26, 30, 32, 34, 36]
        h1 = xa_air_l_symcase_try_ms(klist, ms, [1], [0, 8, 16, 1, 2, 4, 12, 20])
        sol = (
            h1
            if (not (h1 is None))
            else xa_air_l_symcase_try_ms(klist, ms, [
                1103515245,
                1664525,
                2147483629,
                1597334677,
                2050157723,
                1839767929,
                134775813,
                2000000033,
                1013904223,
                48271
            ], s1)
        )
        if (sol is None):
            return None
        else:
            return [sel1, sel2, head(sol), nth(1, sol), nth(2, sol), nth(3, sol), sel3]

# Bucket canonical symbol names by first byte and length. Reject skewed tables rather than growing a linear search.
def xa_air_l_symcase_prefix_slots(syms, mask, slots):
    if (syms is None):
        return slots
    else:
        it = head(syms)
        s = head(it)
        k = (al_wrap((al_at(s, 0) + al_wrap((al_len(s) << 2)))) & mask)
        bucket = xa_sb_get_val(k, slots)
        if (pairp(bucket) and pairp(tail(bucket)) and pairp(tail(tail(bucket)))):
            return None
        else:
            return xa_air_l_symcase_prefix_slots(tail(syms), mask, xa_sb_put(k, cons(tail(it), bucket), slots))

# Prefer a cheap bounded prefix dispatch on medium-sized, well-distributed cases; keep the PHF for skewed names.
def xa_air_l_symcase_prefix(syms, cnt):
    if ((cnt >= 12) and (cnt <= 64)):
        n = xa_air_l_symcase_next_pow2(al_wrap((cnt * 2)), 32)
        slots = xa_air_l_symcase_prefix_slots(syms, al_wrap((n - 1)), {})
        if (slots is None):
            return None
        else:
            return [sym("prefix"), n, slots]
    else:
        return None

# Classify and deduplicate one `case` clause's keys (nil, t, PHF/non-PHF symbol, fixnum, other), keeping first match.
def xa_air_l_case_scan_keys(keys, arm_idx, pst, kept_p):
    if (keys is None):
        return cons(kept_p, pst)
    else:
        k = head(keys)
        rem = tail(keys)
        seen_sym = nth(0, pst)
        seen_fx = nth(1, pst)
        seen_nil = nth(2, pst)
        t_arm = nth(3, pst)
        pi = nth(4, pst)
        nonphf = nth(5, pst)
        fi = nth(6, pst)
        all_rev = nth(7, pst)
        if (k is None):
            if al_truthy(seen_nil):
                return xa_air_l_case_scan_keys(rem, arm_idx, pst, kept_p)
            else:
                return xa_air_l_case_scan_keys(rem, arm_idx, [seen_sym, seen_fx, True, t_arm, pi, nonphf, fi, cons([None, None, arm_idx], all_rev)], True)
        elif (al_eq(k, True) or (symbolp(k) and al_equal(string_downcase(symbol_to_string(k)), "t"))):
            if (not (t_arm is None)):
                return xa_air_l_case_scan_keys(rem, arm_idx, pst, kept_p)
            else:
                return xa_air_l_case_scan_keys(rem, arm_idx, [seen_sym, seen_fx, seen_nil, arm_idx, pi, nonphf, fi, cons([True, True, arm_idx], all_rev)], True)
        elif symbolp(k):
            orig = symbol_to_string(k)
            low = string_downcase(orig)
            if al_truthy(xa_sb_has_p(low, seen_sym)):
                return xa_air_l_case_scan_keys(rem, arm_idx, pst, kept_p)
            else:
                nsym = xa_sb_put(low, True, seen_sym)
                slen = al_len(low)
                if ((slen >= 1) and (slen < 256) and al_truthy(xa_air_l_symcase_ascii_p(low, 0, slen))):
                    pc = nth(1, pi)
                    nmin = (slen if al_num_eq(pc, 0) else (slen if (slen < nth(2, pi)) else nth(2, pi)))
                    nmax = (slen if al_num_eq(pc, 0) else (slen if (slen > nth(3, pi)) else nth(3, pi)))
                    npi = [cons([low, orig, arm_idx], nth(0, pi)), al_wrap((pc + 1)), nmin, nmax]
                    return xa_air_l_case_scan_keys(rem, arm_idx, [nsym, seen_fx, seen_nil, t_arm, npi, nonphf, fi, cons([sym("phf-sym"), orig, arm_idx], all_rev)], True)
                else:
                    return xa_air_l_case_scan_keys(rem, arm_idx, [
                        nsym,
                        seen_fx,
                        seen_nil,
                        t_arm,
                        pi,
                        cons([orig, arm_idx], nonphf),
                        fi,
                        cons([sym("nonphf-sym"), orig, arm_idx], all_rev)
                    ], True)
        elif (numberp(k) and (not f64p(k)) and al_truthy(xa_air_l_fixnum_fits(k))):
            if al_truthy(xa_sb_has_p(k, seen_fx)):
                return xa_air_l_case_scan_keys(rem, arm_idx, pst, kept_p)
            else:
                nfx = xa_sb_put(k, True, seen_fx)
                fc = nth(1, fi)
                nmin = (k if al_num_eq(fc, 0) else (k if (k < nth(2, fi)) else nth(2, fi)))
                nmax = (k if al_num_eq(fc, 0) else (k if (k > nth(3, fi)) else nth(3, fi)))
                nfi = [cons(cons(k, arm_idx), nth(0, fi)), al_wrap((fc + 1)), nmin, nmax]
                return xa_air_l_case_scan_keys(rem, arm_idx, [seen_sym, nfx, seen_nil, t_arm, pi, nonphf, nfi, cons([sym("fix"), k, arm_idx], all_rev)], True)
        else:
            return xa_air_l_case_scan_keys(rem, arm_idx, [seen_sym, seen_fx, seen_nil, t_arm, pi, nonphf, fi, cons([sym("other"), k, arm_idx], all_rev)], True)

# Scan `case` clauses up to the first default clause; return `(pst arms def-body)` or nil on malformed syntax.
def xa_air_l_case_scan_clauses(cls, pst, arms_rev, next_arm):
    if (cls is None):
        return [pst, reverse(arms_rev), None]
    else:
        cl = head(cls)
        rem = tail(cls)
        if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)))):
            return None
        else:
            hd = head(cl)
            body = tail(cl)
            if al_truthy(xa_air_l_is_case_default_p(hd)):
                return [pst, reverse(arms_rev), body]
            elif (pairp(hd) and (not al_truthy(xa_air_proper_list_p(hd)))):
                return None
            else:
                keys = (None if (hd is None) else (hd if pairp(hd) else [hd]))
                if (keys is None):
                    return xa_air_l_case_scan_clauses(rem, pst, arms_rev, next_arm)
                else:
                    kr = xa_air_l_case_scan_keys(keys, next_arm, pst, None)
                    if al_truthy(head(kr)):
                        return xa_air_l_case_scan_clauses(rem, tail(kr), cons(cons(next_arm, body), arms_rev), al_wrap((next_arm + 1)))
                    else:
                        return xa_air_l_case_scan_clauses(rem, tail(kr), arms_rev, next_arm)

# Keep only keys that can still match in the fallback chain after tag-partitioned symbol PHF and/or fixnum dispatch.
def xa_air_l_case_filter_rem(items, use_sym, use_fx, acc):
    if (items is None):
        return reverse(acc)
    else:
        it = head(items)
        kd = nth(0, it)
        rem = tail(items)
        if (al_eq(kd, sym("phf-sym")) or al_eq(kd, sym("nonphf-sym"))):
            if al_truthy(use_sym):
                return xa_air_l_case_filter_rem(rem, use_sym, use_fx, acc)
            else:
                return xa_air_l_case_filter_rem(rem, use_sym, use_fx, cons([sym("sym"), nth(1, it), nth(2, it)], acc))
        elif al_eq(kd, True):
            if al_truthy(use_sym):
                return xa_air_l_case_filter_rem(rem, use_sym, use_fx, acc)
            else:
                return xa_air_l_case_filter_rem(rem, use_sym, use_fx, cons(it, acc))
        elif al_eq(kd, sym("fix")):
            if al_truthy(use_fx):
                return xa_air_l_case_filter_rem(rem, use_sym, use_fx, acc)
            else:
                return xa_air_l_case_filter_rem(rem, use_sym, use_fx, cons(it, acc))
        else:
            return xa_air_l_case_filter_rem(rem, use_sym, use_fx, cons(it, acc))

# Plan fast-path `case` lowering (symbol PHF and/or fixnum switch/BST plus remaining chain), or nil to use the linear chain.
def xa_air_l_case_plan(cls):
    init_pst = [{}, {}, None, None, [None, 0, 0, 0], None, [None, 0, 0, 0], None]
    sc = xa_air_l_case_scan_clauses(cls, init_pst, None, 0)
    if (sc is None):
        return None
    else:
        pst = nth(0, sc)
        arms = nth(1, sc)
        def_body = nth(2, sc)
        t_arm = nth(3, pst)
        pi = nth(4, pst)
        phf_syms = reverse(nth(0, pi))
        phf_cnt = nth(1, pi)
        phf_min = nth(2, pi)
        phf_max = nth(3, pi)
        nonphf = reverse(nth(5, pst))
        fi = nth(6, pst)
        fx_items = reverse(nth(0, fi))
        fx_cnt = nth(1, fi)
        fx_min = nth(2, fi)
        fx_max = nth(3, fi)
        all_items = reverse(nth(7, pst))
        prefix = xa_air_l_symcase_prefix(phf_syms, phf_cnt)
        sol = (prefix if al_truthy(prefix) else (xa_air_l_symcase_solve(phf_syms, phf_cnt, phf_min, phf_max) if ((phf_cnt >= 4) and (phf_cnt <= 256)) else None))
        use_sym = al_bool((not (sol is None)))
        use_fx = al_bool((fx_cnt >= 4))
        if ((not al_truthy(use_sym)) and (not al_truthy(use_fx))):
            return None
        else:
            sym_spec = ([sol, phf_min, phf_max, t_arm, nonphf] if al_truthy(use_sym) else None)
            fx_spec = ([fx_items, fx_cnt, fx_min, fx_max] if al_truthy(use_fx) else None)
            rem_items = xa_air_l_case_filter_rem(all_items, use_sym, use_fx, None)
            return [arms, def_body, sym_spec, fx_spec, rem_items]

# Allocate one shared arm block per reachable `case` clause and return `(arm-blk-map arm-blks st)`.
def xa_air_l_case_alloc_arms(arms, ab_map, ab_acc, st):
    if (arms is None):
        return [ab_map, reverse(ab_acc), st]
    else:
        a = head(arms)
        br = xa_air_l_fresh_blk("csa_", st)
        ab = head(br)
        return xa_air_l_case_alloc_arms(tail(arms), xa_sb_put(head(a), ab, ab_map), cons(cons(ab, tail(a)), ab_acc), tail(br))

# Emit AIR-L instructions loading and zero-extending one discriminating byte from symbol name `nm` (length `ln`).
def xa_air_l_symcase_emit_byte(nm, ln, lm1_opt, sel, st):
    if (sel >= 0):
        rb = xa_air_l_emit1("csb", "i8", "l.load", [[sym("imm-type"), "i8"], [sym("var"), nm], [sym("imm-i"), al_wrap((14 + sel))]], st)
        return xa_air_l_emit1("csbz", "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(rb)]], tail(rb))
    elif al_num_eq(sel, -1):
        ri = (
            xa_air_l_emit1("csi", "i64", "l.sub", [[sym("var"), ln], [sym("imm-i"), 1]], st)
            if (lm1_opt is None)
            else cons(lm1_opt, st)
        )
        rb = xa_air_l_emit1("csb", "i8", "l.loadx", [
            [sym("imm-type"), "i8"],
            [sym("var"), nm],
            [sym("var"), head(ri)],
            [sym("imm-i"), 1],
            [sym("imm-i"), 14]
        ], tail(ri))
        return xa_air_l_emit1("csbz", "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(rb)]], tail(rb))
    elif (sel <= -100):
        k = al_wrap((-100 - sel))
        rl = (
            xa_air_l_emit1("csl", "i64", "l.sub", [[sym("var"), ln], [sym("imm-i"), 1]], st)
            if (lm1_opt is None)
            else cons(lm1_opt, st)
        )
        rc = xa_air_l_emit1("csc", "b1", "l.ult", [[sym("var"), head(rl)], [sym("imm-i"), k]], tail(rl))
        ri = xa_air_l_emit1("csi", "i64", "l.select", [[sym("var"), head(rc)], [sym("var"), head(rl)], [sym("imm-i"), k]], tail(rc))
        rb = xa_air_l_emit1("csb", "i8", "l.loadx", [
            [sym("imm-type"), "i8"],
            [sym("var"), nm],
            [sym("var"), head(ri)],
            [sym("imm-i"), 1],
            [sym("imm-i"), 14]
        ], tail(ri))
        return xa_air_l_emit1("csbz", "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(rb)]], tail(rb))
    else:
        ri = xa_air_l_emit1("csi", "i64", "l.shr", [[sym("var"), ln], [sym("imm-i"), 1]], st)
        rb = xa_air_l_emit1("csb", "i8", "l.loadx", [
            [sym("imm-type"), "i8"],
            [sym("var"), nm],
            [sym("var"), head(ri)],
            [sym("imm-i"), 1],
            [sym("imm-i"), 14]
        ], tail(ri))
        return xa_air_l_emit1("csbz", "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(rb)]], tail(rb))

# Emit AIR-L instructions computing the packed length+bytes hash pre-key matching `xa-air-l-symcase-key`/`key3`.
def xa_air_l_symcase_emit_key(nm, ln, lm1_opt, sel1, sel2, sel3, st):
    if (not (sel3 is None)):
        k0 = xa_air_l_emit1("csk", "i64", "l.shl", [[sym("var"), ln], [sym("imm-i"), 18]], st)
        b1 = xa_air_l_symcase_emit_byte(nm, ln, lm1_opt, sel1, tail(k0))
        s1 = xa_air_l_emit1("css", "i64", "l.shl", [[sym("var"), head(b1)], [sym("imm-i"), 11]], tail(b1))
        k1 = xa_air_l_emit1("csk", "i64", "l.xor", [[sym("var"), head(k0)], [sym("var"), head(s1)]], tail(s1))
        b2 = xa_air_l_symcase_emit_byte(nm, ln, lm1_opt, sel2, tail(k1))
        s2 = xa_air_l_emit1("css", "i64", "l.shl", [[sym("var"), head(b2)], [sym("imm-i"), 5]], tail(b2))
        k2 = xa_air_l_emit1("csk", "i64", "l.xor", [[sym("var"), head(k1)], [sym("var"), head(s2)]], tail(s2))
        b3 = xa_air_l_symcase_emit_byte(nm, ln, lm1_opt, sel3, tail(k2))
        return xa_air_l_emit1("csk", "i64", "l.xor", [[sym("var"), head(k2)], [sym("var"), head(b3)]], tail(b3))
    else:
        k0 = xa_air_l_emit1("csk", "i64", "l.shl", [[sym("var"), ln], [sym("imm-i"), 16]], st)
        k1 = (
            k0
            if (sel1 is None)
            else (
                lambda b1:
                    (
                        lambda s1:
                            xa_air_l_emit1("csk", "i64", "l.or", [[sym("var"), head(k0)], [sym("var"), head(s1)]], tail(s1))
                    )(xa_air_l_emit1("css", "i64", "l.shl", [[sym("var"), head(b1)], [sym("imm-i"), 8]], tail(b1)))
            )(xa_air_l_symcase_emit_byte(nm, ln, lm1_opt, sel1, tail(k0)))
        )
        if (sel2 is None):
            return k1
        else:
            b2 = xa_air_l_symcase_emit_byte(nm, ln, lm1_opt, sel2, tail(k1))
            return xa_air_l_emit1("csk", "i64", "l.or", [[sym("var"), head(k1)], [sym("var"), head(b2)]], tail(b2))

# Build dense `sw-arm` entries for all `0..lim-1` PHF slots, allocating a verification block for each occupied slot.
def xa_air_l_symcase_build_slots(idx, lim, smap, ab_map, miss_b, margs, sw_acc, sb_acc, st):
    if (idx >= lim):
        return [reverse(sw_acc), reverse(sb_acc), st]
    else:
        hit = xa_sb_get_val(idx, smap)
        if (hit is None):
            return xa_air_l_symcase_build_slots(al_wrap((idx + 1)), lim, smap, ab_map, miss_b, margs, cons([sym("sw-arm"), idx, [sym("blk-ref"), miss_b, margs]], sw_acc), sb_acc, st)
        else:
            br = xa_air_l_fresh_blk("css_", st)
            sb = head(br)
            ab = xa_sb_get_val(nth(2, hit), ab_map)
            return xa_air_l_symcase_build_slots(al_wrap((idx + 1)), lim, smap, ab_map, miss_b, margs, cons([sym("sw-arm"), idx, [sym("blk-ref"), sb, margs]], sw_acc), cons([sb, nth(1, hit), ab], sb_acc), tail(br))

# Emit exact `h.eq` symbol verification blocks for every occupied PHF slot.
def xa_air_l_symcase_emit_slot_blks(sblks, subj, miss_b, st):
    if (sblks is None):
        return st
    else:
        it = head(sblks)
        sb = nth(0, it)
        orig = nth(1, it)
        ab = nth(2, it)
        st1 = xa_air_l_open_blk_mut(sb, None, None, st)
        sr = xa_air_l_emit_sym(orig, st1)
        er = xa_air_l_emit1("cse", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(sr)]], tail(sr))
        st2 = xa_air_l_close_blk(xa_air_l_br_term(head(er), ab, miss_b, tail(er)), tail(er))
        return xa_air_l_symcase_emit_slot_blks(tail(sblks), subj, miss_b, st2)

# Emit the linear `h.eq` tail chain for excluded non-PHF symbol keys (empty, >= 256 bytes, or non-ASCII).
def xa_air_l_symcase_emit_nonphf(items, subj, ab_map, def_b, st):
    it = head(items)
    rem = tail(items)
    ab = xa_sb_get_val(nth(1, it), ab_map)
    sr = xa_air_l_emit_sym(nth(0, it), st)
    er = xa_air_l_emit1("csne", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(sr)]], tail(sr))
    if (rem is None):
        return xa_air_l_close_blk(xa_air_l_br_term(head(er), ab, def_b, tail(er)), tail(er))
    else:
        br = xa_air_l_fresh_blk("csnt_", tail(er))
        nb = head(br)
        __th_1 = br
        __th_2 = tail(__th_1)
        __th_3 = xa_air_l_close_blk(xa_air_l_br_term(head(er), ab, nb, tail(br)), __th_2)
        __th_4 = xa_air_l_open_blk_mut(nb, None, None, __th_3)
        return xa_air_l_symcase_emit_nonphf(rem, subj, ab_map, def_b, __th_4)

# Build a dense switch with one exact-match chain per nonempty bucket; misses keep the non-PHF fallback.
def xa_air_l_symcase_prefix_arms(idx, n, slots, miss_b, margs, arms, checks, st):
    if (idx >= n):
        return [reverse(arms), checks, st]
    else:
        bucket = xa_sb_get_val(idx, slots)
        b = (cons(miss_b, st) if (bucket is None) else xa_air_l_fresh_blk("csp_", st))
        return xa_air_l_symcase_prefix_arms(al_wrap((idx + 1)), n, slots, miss_b, margs, cons([sym("sw-arm"), idx, [sym("blk-ref"), head(b), margs]], arms), (checks if (bucket is None) else cons(cons(head(b), bucket), checks)), tail(b))

# Compare the interned symbol, not just the hash, so an unlisted name can never select a case body.
def xa_air_l_symcase_prefix_checks(checks, subj, ab_map, miss_b, st):
    if (checks is None):
        return st
    else:
        entry = head(checks)
        __th_1 = st
        __th_2 = xa_air_l_open_blk_mut(head(entry), None, None, __th_1)
        __th_3 = xa_air_l_symcase_emit_nonphf(reverse(tail(entry)), subj, ab_map, miss_b, __th_2)
        return xa_air_l_symcase_prefix_checks(tail(checks), subj, ab_map, miss_b, __th_3)

# Dispatch on a canonical name's first byte and length. Even an empty name has a NUL byte at offset zero.
def xa_air_l_symcase_emit_prefix(nm, ln, subj, sol, ab_map, miss_b, st):
    n = nth(1, sol)
    br = xa_air_l_symcase_emit_byte(nm, ln, None, 0, st)
    lr = xa_air_l_emit1("cspl", "i64", "l.shl", [[sym("var"), ln], [sym("imm-i"), 2]], tail(br))
    kr = xa_air_l_emit1("cspk", "i64", "l.add", [[sym("var"), head(br)], [sym("var"), head(lr)]], tail(lr))
    sr = xa_air_l_emit1("csps", "i64", "l.and", [[sym("var"), head(kr)], [sym("imm-i"), al_wrap((n - 1))]], tail(kr))
    margs = xa_air_l_mut_blk_args(tail(sr))
    ar = xa_air_l_symcase_prefix_arms(0, n, nth(2, sol), miss_b, margs, None, None, tail(sr))
    sw = xa_air_mk_term(
        "switch",
        cons([sym("var"), head(sr)], xa_append_fast(nth(0, ar), [[sym("blk-ref"), miss_b, margs]])),
        None,
        None
    )
    st1 = xa_air_l_close_blk(sw, nth(2, ar))
    return xa_air_l_symcase_prefix_checks(nth(1, ar), subj, ab_map, miss_b, st1)

# Emit the O(1) symbol dispatch subgraph and check its candidate names by identity.
def xa_air_l_symcase_emit(sym_b, subj, sym_spec, ab_map, def_b, st):
    sol = nth(0, sym_spec)
    t_arm = nth(3, sym_spec)
    nonphf = nth(4, sym_spec)
    mr = (cons(def_b, st) if (nonphf is None) else xa_air_l_fresh_blk("csnp_", st))
    miss_b = head(mr)
    st0 = xa_air_l_open_blk_mut(sym_b, None, None, tail(mr))
    st1 = (
        st0
        if (t_arm is None)
        else (
            lambda tab:
                (
                    lambda tv:
                        (
                            lambda te:
                                (
                                    lambda bp:
                                        (
                                            lambda __th_1:
                                                (
                                                    lambda __th_2:
                                                        (
                                                            lambda __th_3:
                                                                xa_air_l_open_blk_mut(head(bp), None, None, __th_3)
                                                        )(xa_air_l_close_blk(xa_air_l_br_term(head(te), tab, head(bp), tail(bp)), __th_2))
                                                )(tail(__th_1))
                                        )(bp)
                                )(xa_air_l_fresh_blk("csph_", tail(te)))
                        )(xa_air_l_emit1("cst", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(tv)]], tail(tv)))
                )(xa_air_l_emit_t(st0))
        )(xa_sb_get_val(t_arm, ab_map))
    )
    subjr = xa_air_l_emit1("cssr", "val", "h.refine", [[sym("var"), subj], [sym("imm-fact"), ["kind", "symbol"]]], st1)
    nmr = xa_air_l_emit1("csnm", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), head(subjr)], [sym("imm-i"), 5]], tail(subjr))
    nm = head(nmr)
    lnr = xa_air_l_emit1("csln", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), nm], [sym("imm-i"), 6]], tail(nmr))
    ln = head(lnr)
    st2 = (
        xa_air_l_symcase_emit_prefix(nm, ln, subj, sol, ab_map, miss_b, tail(lnr))
        if al_eq(head(sol), sym("prefix"))
        else xa_air_l_symcase_emit_phf(nm, ln, subj, sym_spec, ab_map, miss_b, tail(lnr))
    )
    if (nonphf is None):
        return st2
    else:
        return xa_air_l_symcase_emit_nonphf(nonphf, subj, ab_map, def_b, xa_air_l_open_blk_mut(miss_b, None, None, st2))

# Emit the multiplicative PHF when the bounded prefix buckets are unsuitable.
def xa_air_l_symcase_emit_phf(nm, ln, subj, sym_spec, ab_map, miss_b, st):
    sol = nth(0, sym_spec)
    minlen = nth(1, sym_spec)
    maxlen = nth(2, sym_spec)
    sel1 = nth(0, sol)
    sel2 = nth(1, sol)
    msz = nth(2, sol)
    mult = nth(3, sol)
    sh = nth(4, sol)
    smap = nth(5, sol)
    sel3 = nth(6, sol)
    lres = (
        (
            lambda r:
                [None, head(r), tail(r)]
        )(xa_air_l_emit1("cslk", "b1", "l.eq", [[sym("var"), ln], [sym("imm-i"), minlen]], st))
        if al_num_eq(minlen, maxlen)
        else (
            lambda dr:
                (
                    lambda r:
                        [(head(dr) if al_num_eq(minlen, 1) else None), head(r), tail(r)]
                )(xa_air_l_emit1("cslk", "b1", "l.ule", [[sym("var"), head(dr)], [sym("imm-i"), al_wrap((maxlen - minlen))]], tail(dr)))
        )(xa_air_l_emit1("csld", "i64", "l.sub", [[sym("var"), ln], [sym("imm-i"), minlen]], st))
    )
    lm1_opt = nth(0, lres)
    lok_v = nth(1, lres)
    bh = xa_air_l_fresh_blk("csh_", nth(2, lres))
    st2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            xa_air_l_open_blk_mut(head(bh), None, None, __th_3)
                    )(xa_air_l_close_blk(xa_air_l_br_term(lok_v, head(bh), miss_b, tail(bh)), __th_2))
            )(tail(__th_1))
    )(bh)
    sr = (
        cons(ln, st2)
        if ((sel1 is None) and
            (sel2 is None) and
            (sel3 is None) and
            al_num_eq(mult, 1) and
            al_num_eq(sh, 16))
        else (
            lambda kr:
                (
                    lambda pr:
                        (
                            pr
                            if al_num_eq(sh, 0)
                            else xa_air_l_emit1("csh", "i64", "l.shr", [[sym("var"), head(pr)], [sym("imm-i"), sh]], tail(pr))
                        )
                )((
                        kr
                        if al_num_eq(mult, 1)
                        else xa_air_l_emit1("csm", "i64", "l.mul", [[sym("var"), head(kr)], [sym("imm-i"), mult]], tail(kr))
                    ))
        )(xa_air_l_symcase_emit_key(nm, ln, lm1_opt, sel1, sel2, sel3, st2))
    )
    slr = xa_air_l_emit1("cssl", "i64", "l.and", [[sym("var"), head(sr)], [sym("imm-i"), al_wrap((msz - 1))]], tail(sr))
    margs = xa_air_l_mut_blk_args(tail(slr))
    slb = xa_air_l_symcase_build_slots(0, msz, smap, ab_map, miss_b, margs, None, None, tail(slr))
    sw_arms = nth(0, slb)
    sblks = nth(1, slb)
    sw_term = xa_air_mk_term(
        "switch",
        cons([sym("var"), head(slr)], xa_append_fast(sw_arms, [[sym("blk-ref"), miss_b, margs]])),
        None,
        None
    )
    st3 = xa_air_l_close_blk(sw_term, nth(2, slb))
    return xa_air_l_symcase_emit_slot_blks(sblks, subj, miss_b, st3)

# Wrap each `(key . arm-idx)` pair into a singleton sorted run for bottom-up tail-recursive merge sort.
def xa_air_l_case_fx_runs(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_air_l_case_fx_runs(tail(xs), cons([head(xs)], acc))

# Merge two sorted lists of `(key . arm-idx)` pairs by ascending fixnum key.
def xa_air_l_case_fx_merge(a, b, acc):
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif (head(head(a)) < head(head(b))):
        return xa_air_l_case_fx_merge(tail(a), b, cons(head(a), acc))
    else:
        return xa_air_l_case_fx_merge(a, tail(b), cons(head(b), acc))

# Perform one pairwise merge pass over a list of sorted fixnum-key runs.
def xa_air_l_case_fx_merge_pass(runs, acc):
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_air_l_case_fx_merge_pass(tail(tail(runs)), cons(xa_air_l_case_fx_merge(head(runs), head(tail(runs)), None), acc))

# Sort `(key . arm-idx)` runs to a single ascending list using bottom-up merge sort.
def xa_air_l_case_fx_sort_loop(runs):
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_air_l_case_fx_sort_loop(xa_air_l_case_fx_merge_pass(runs, None))

# Build `sw-arm` operands mapping each fixnum `(key . arm-idx)` entry to its shared arm block.
def xa_air_l_case_fx_mk_arms(items, ab_map, margs, acc):
    if (items is None):
        return reverse(acc)
    else:
        it = head(items)
        ab = xa_sb_get_val(tail(it), ab_map)
        return xa_air_l_case_fx_mk_arms(tail(items), ab_map, margs, cons([sym("sw-arm"), head(it), [sym("blk-ref"), ab, margs]], acc))

# Emit a balanced binary search tree of `l.lt`/`l.eq` compares over sorted vector `arr` using an explicit worklist.
def xa_air_l_case_fx_emit_bst(work, arr, kv, ab_map, def_b, st):
    if (work is None):
        return st
    else:
        item = head(work)
        rem = tail(work)
        blk = nth(0, item)
        lo = nth(1, item)
        hi = nth(2, item)
        open_p = nth(3, item)
        n = al_wrap((hi - lo))
        st0 = (st if al_truthy(open_p) else xa_air_l_open_blk_mut(blk, None, None, st))
        if al_num_eq(n, 1):
            e0 = al_vec_ref(arr, lo)
            ab0 = xa_sb_get_val(tail(e0), ab_map)
            cr = xa_air_l_emit1("csbe", "b1", "l.eq", [[sym("var"), kv], [sym("imm-i"), head(e0)]], st0)
            st1 = xa_air_l_close_blk(xa_air_l_br_term(head(cr), ab0, def_b, tail(cr)), tail(cr))
            return xa_air_l_case_fx_emit_bst(rem, arr, kv, ab_map, def_b, st1)
        elif al_num_eq(n, 2):
            e0 = al_vec_ref(arr, lo)
            ab0 = xa_sb_get_val(tail(e0), ab_map)
            br1 = xa_air_l_fresh_blk("csb_", st0)
            cr = xa_air_l_emit1("csbe", "b1", "l.eq", [[sym("var"), kv], [sym("imm-i"), head(e0)]], tail(br1))
            st1 = xa_air_l_close_blk(xa_air_l_br_term(head(cr), ab0, head(br1), tail(cr)), tail(cr))
            return xa_air_l_case_fx_emit_bst(cons([head(br1), al_wrap((lo + 1)), hi, None], rem), arr, kv, ab_map, def_b, st1)
        else:
            mid = al_wrap((lo + (n >> 1)))
            piv = head(al_vec_ref(arr, mid))
            brl = xa_air_l_fresh_blk("csbl_", st0)
            brr = xa_air_l_fresh_blk("csbr_", tail(brl))
            cr = xa_air_l_emit1("csbl", "b1", "l.lt", [[sym("var"), kv], [sym("imm-i"), piv]], tail(brr))
            st1 = xa_air_l_close_blk(xa_air_l_br_term(head(cr), head(brl), head(brr), tail(cr)), tail(cr))
            return xa_air_l_case_fx_emit_bst(cons([head(brl), lo, mid, None], cons([head(brr), mid, hi, None], rem)), arr, kv, ab_map, def_b, st1)

# Emit fixnum `case` dispatch inside `int-b`: unbox `k`, then emit a dense/small `switch` or O(log n) balanced BST.
def xa_air_l_case_fx_emit(int_b, subj, bits_opt, fx_spec, ab_map, def_b, st):
    fx_items = nth(0, fx_spec)
    fx_cnt = nth(1, fx_spec)
    fx_min = nth(2, fx_spec)
    fx_max = nth(3, fx_spec)
    span = ((fx_max - fx_min) + 1)
    dense_p = (
        al_bool((span > 0)) and
        (al_bool((span <= 256)) and al_bool((span <= (al_wrap((2 * fx_cnt)) + 8))))
    )
    st0 = xa_air_l_open_blk_mut(int_b, None, None, st)
    wr = (
        xa_air_l_emit1("sww", "i64", "l.val.bits", [[sym("var"), subj]], st0)
        if (bits_opt is None)
        else cons(bits_opt, st0)
    )
    kr = xa_air_l_emit1("swk", "i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3]], tail(wr))
    if (al_truthy(dense_p) or (fx_cnt < 8)):
        margs = xa_air_l_mut_blk_args(tail(kr))
        sw_arms = xa_air_l_case_fx_mk_arms(fx_items, ab_map, margs, None)
        sw_term = xa_air_mk_term(
            "switch",
            cons([sym("var"), head(kr)], xa_append_fast(sw_arms, [[sym("blk-ref"), def_b, margs]])),
            None,
            None
        )
        return xa_air_l_close_blk(sw_term, tail(kr))
    else:
        sorted = xa_air_l_case_fx_sort_loop(xa_air_l_case_fx_runs(fx_items, None))
        arr = xa_air_list_to_vec(sorted)
        return xa_air_l_case_fx_emit_bst([[int_b, 0, fx_cnt, True]], arr, head(kr), ab_map, def_b, tail(kr))

# Emit one condition check (`h.null?`, `h.eq`, or `h.equal`) for a fallback-chain `case` key item.
def xa_air_l_case_emit_rem_test(it, subj, st):
    kd = nth(0, it)
    k = nth(1, it)
    if al_eq(kd, None):
        return xa_air_l_emit1("c", "b1", "h.null?", [[sym("var"), subj]], st)
    elif al_eq(kd, True):
        r0 = xa_air_l_emit_t(st)
        return xa_air_l_emit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0))
    elif al_eq(kd, sym("sym")):
        r0 = xa_air_l_emit_sym(k, st)
        return xa_air_l_emit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0))
    elif al_eq(kd, sym("fix")):
        r0 = xa_air_l_emit_int(k, st)
        return xa_air_l_emit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0))
    else:
        r0 = xa_air_l_quote_eval(k, st)
        return xa_air_l_emit1("c", "b1", "h.equal", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0))

# Emit the remaining linear chain over keys not handled by symbol PHF or fixnum dispatch, falling through to `def-b`.
def xa_air_l_case_emit_rem_chain(items, subj, ab_map, def_b, st):
    it = head(items)
    rem = tail(items)
    ab = xa_sb_get_val(nth(2, it), ab_map)
    cr = xa_air_l_case_emit_rem_test(it, subj, st)
    if (rem is None):
        return xa_air_l_close_blk(xa_air_l_br_term(head(cr), ab, def_b, tail(cr)), tail(cr))
    else:
        br = xa_air_l_fresh_blk("csr_", tail(cr))
        nb = head(br)
        __th_1 = br
        __th_2 = tail(__th_1)
        __th_3 = xa_air_l_close_blk(xa_air_l_br_term(head(cr), ab, nb, tail(br)), __th_2)
        __th_4 = xa_air_l_open_blk_mut(nb, None, None, __th_3)
        return xa_air_l_case_emit_rem_chain(rem, subj, ab_map, def_b, __th_4)

# Lower each fast-path `case` arm block sequentially, finishing with the default block once all arms are emitted.
def xa_air_l_step_sw_arm(arm_blks, def_b, def_body, env, in_tail, want_mv, jblk, jcnt, kstk, st):
    if (arm_blks is None):
        st1 = xa_air_l_open_blk_mut(def_b, None, None, st)
        if (def_body is None):
            nr = xa_air_l_emit_nil(st1)
            return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, cons([sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), tail(nr))
        else:
            return xa_air_l_eval_seq(def_body, env, in_tail, want_mv, cons([sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), st1)
    else:
        arm = head(arm_blks)
        ab = head(arm)
        body = tail(arm)
        rem = tail(arm_blks)
        st1 = xa_air_l_open_blk_mut(ab, None, None, st)
        if (body is None):
            nr = xa_air_l_emit_nil(st1)
            return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, cons([sym("switch-after-arm"), rem, def_b, def_body, env, in_tail, want_mv, jblk, jcnt], kstk), tail(nr))
        else:
            return xa_air_l_eval_seq(body, env, in_tail, want_mv, cons([sym("switch-after-arm"), rem, def_b, def_body, env, in_tail, want_mv, jblk, jcnt], kstk), st1)

# Lower a planned fast-path `case`: partition by scrutinee tag into symbol PHF, fixnum switch/BST, and remaining chain.
def xa_air_l_emit_case_plan(subj, plan, env, in_tail, want_mv, kstk, st):
    arms = nth(0, plan)
    def_body = nth(1, plan)
    sym_spec = nth(2, plan)
    fx_spec = nth(3, plan)
    rem_items = nth(4, plan)
    has_sym = al_bool((not (sym_spec is None)))
    has_fx = al_bool((not (fx_spec is None)))
    has_rem = al_bool((not (rem_items is None)))
    ar = xa_air_l_case_alloc_arms(arms, {}, None, st)
    ab_map = nth(0, ar)
    arm_blks = nth(1, ar)
    brd = xa_air_l_fresh_blk("csd_", nth(2, ar))
    def_b = head(brd)
    brj = xa_air_l_fresh_blk("csj_", tail(brd))
    jblk = head(brj)
    brn = (xa_air_l_fresh_blk("csn_", tail(brj)) if al_truthy(has_rem) else cons(def_b, tail(brj)))
    next_b = head(brn)
    brs = (xa_air_l_fresh_blk("cssy_", tail(brn)) if al_truthy(has_sym) else cons(None, tail(brn)))
    sym_b = head(brs)
    bri = (xa_air_l_fresh_blk("csi_", tail(brs)) if al_truthy(has_fx) else cons(None, tail(brs)))
    int_b = head(bri)
    st1 = tail(bri)
    st2 = ((
        lambda brc:
            (
                lambda chk_b:
                    (
                        lambda wr:
                            (
                                lambda tgr:
                                    (
                                        lambda iss:
                                            (
                                                lambda sa:
                                                    (
                                                        lambda sb:
                                                            (
                                                                lambda sc:
                                                                    (
                                                                        lambda isf:
                                                                            (
                                                                                lambda sd:
                                                                                    xa_air_l_case_fx_emit(int_b, subj, head(wr), fx_spec, ab_map, def_b, sd)
                                                                            )(xa_air_l_close_blk(xa_air_l_br_term(head(isf), int_b, next_b, tail(isf)), tail(isf)))
                                                                    )(xa_air_l_emit1("csfx", "b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 0]], sc))
                                                            )(xa_air_l_open_blk_mut(chk_b, None, None, sb))
                                                    )(xa_air_l_symcase_emit(sym_b, subj, sym_spec, ab_map, def_b, sa))
                                            )(xa_air_l_close_blk(xa_air_l_br_term(head(iss), sym_b, chk_b, tail(iss)), tail(iss)))
                                    )(xa_air_l_emit1("cssm", "b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 3]], tail(tgr)))
                            )(xa_air_l_emit1("cstg", "i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr)))
                    )(xa_air_l_emit1("csw", "i64", "l.val.bits", [[sym("var"), subj]], tail(brc)))
            )(head(brc))
    )(xa_air_l_fresh_blk("csci_", st1)) if (al_truthy(has_sym) and al_truthy(has_fx)) else ((
        lambda iss:
            (
                lambda sa:
                    xa_air_l_symcase_emit(sym_b, subj, sym_spec, ab_map, def_b, sa)
            )(xa_air_l_close_blk(xa_air_l_br_term(head(iss), sym_b, next_b, tail(iss)), tail(iss)))
    )(xa_air_l_emit1("cssm", "b1", "h.is", [[sym("imm-kind"), "symbol"], [sym("var"), subj]], st1)) if al_truthy(has_sym) else (
        lambda isf:
            (
                lambda sa:
                    xa_air_l_case_fx_emit(int_b, subj, None, fx_spec, ab_map, def_b, sa)
            )(xa_air_l_close_blk(xa_air_l_br_term(head(isf), int_b, next_b, tail(isf)), tail(isf)))
    )(xa_air_l_emit1("csfx", "b1", "h.is", [[sym("imm-kind"), "fix"], [sym("var"), subj]], st1))))
    st3 = (
        xa_air_l_case_emit_rem_chain(rem_items, subj, ab_map, def_b, xa_air_l_open_blk_mut(next_b, None, None, st2))
        if al_truthy(has_rem)
        else st2
    )
    return xa_air_l_step_sw_arm(arm_blks, def_b, def_body, env, in_tail, want_mv, jblk, 0, kstk, st3)

# True when leading byte `c0` can begin a special form dispatched by `xa-air-l-eval-call`.
def xa_air_l_special_c0_p(c0):
    return (
        al_bool(al_num_eq(c0, 45)) or
        (
            al_bool((c0 >= 95)) and
            (al_bool((c0 <= 119)) and al_bool(al_num_eq(((26174493 >> (al_wrap((c0 - 95)) & 63)) & 1), 1)))
        )
    )

# Rewrite a closure call with more than 1030 arguments (past the register + 1024-qword call ABI) into
# `(apply f (list a...))`, spelled with the shadow-proof `__xa_b_` builtin aliases.
def xa_air_l_wide_call_form(fexpr, args):
    return [string_to_symbol("__xa_b_apply"), fexpr, cons(string_to_symbol("__xa_b_list"), args)]

# Lower list expressions by dispatching all special forms (`quote`, `lambda`, bindings,
# control flow, regions, raw structs, `while`/`setq`) and function/builtin/tail-apply calls.
def xa_air_l_eval_call(expr, env, in_tail, want_mv, kstk, st):
    if (not al_truthy(xa_air_proper_list_p(expr))):
        return xa_air_l_cont([sym("err"), "air-lower: improper list in call"], kstk, st)
    else:
        hd = head(expr)
        args = tail(expr)
        if (not symbolp(hd)):
            if (xa_list_len(args) > 1030):
                return xa_air_l_eval(xa_air_l_wide_call_form(hd, args), env, in_tail, want_mv, kstk, st)
            else:
                return xa_air_l_eval_args(cons(hd, args), env, sym("call-clo"), [in_tail, want_mv], kstk, st)
        else:
            hn = symbol_to_string(hd)
            argc = xa_list_len(args)
            fn_sigs = xa_air_l_st_fnsigs(st)
            c0 = (al_at(hn, 0) if (al_len(hn) > 0) else 0)
            if (not al_truthy(xa_air_l_special_c0_p(c0))):
                return xa_air_l_eval_call_planned(hd, hn, argc, args, env, fn_sigs, in_tail, want_mv, kstk, st)
            elif al_equal(hn, "quote"):
                if (not al_num_eq(argc, 1)):
                    return xa_air_l_cont([sym("err"), "air-lower: quote expects 1 arg"], kstk, st)
                else:
                    qr = xa_air_l_quote_eval(head(args), st)
                    return xa_air_l_return([sym("ok"), head(qr)], in_tail, want_mv, kstk, tail(qr))
            elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_vec_lit")):
                r = xa_air_l_emit_vec_data(xa_air_list_to_vec(args), st)
                return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
            elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_ffi_cb")):
                return xa_air_l_lower_ffi_cb(expr, in_tail, want_mv, kstk, st)
            elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_uniq")):
                if (argc < 2):
                    return xa_air_l_cont([sym("err"), "air-lower: malformed __xa_uniq"], kstk, st)
                elif (al_truthy(in_tail) or (not al_equal(want_mv, 1)) or (not stringp(head(args)))):
                    return xa_air_l_eval(nth(1, args), env, in_tail, want_mv, kstk, st)
                else:
                    return xa_air_l_eval(nth(1, args), env, None, 1, cons([sym("uniq-mark"), head(args)], kstk), st)
            elif al_equal(hn, "lambda"):
                if (argc < 2):
                    return xa_air_l_cont([sym("err"), "air-lower: lambda requires params and body"], kstk, st)
                else:
                    lr = xa_air_l_lower_lambda(head(args), tail(args), env, st)
                    if al_truthy(xa_air_err_p(head(lr))):
                        return xa_air_l_cont([sym("err"), tail(head(lr))], kstk, tail(lr))
                    else:
                        return xa_air_l_return([sym("ok"), tail(head(lr))], in_tail, want_mv, kstk, tail(lr))
            elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_while")):
                if (argc < 1):
                    return xa_air_l_cont([sym("err"), "air-lower: __xa_while requires condition"], kstk, st)
                else:
                    brh = xa_air_l_fresh_blk("wh_", st)
                    hdr_b = head(brh)
                    brb = xa_air_l_fresh_blk("wb_", tail(brh))
                    body_b = head(brb)
                    brx = xa_air_l_fresh_blk("wx_", tail(brb))
                    exit_b = head(brx)
                    st1 = tail(brx)
                    __th_1 = st1
                    __th_2 = xa_air_l_close_blk(xa_air_l_jump_term(hdr_b, None, st1), __th_1)
                    __th_3 = xa_air_l_open_blk_mut(hdr_b, None, ["loop-header"], __th_2)
                    return xa_air_l_eval_cond(head(args), env, body_b, exit_b, True, True, cons([sym("while-after-cond"), body_b, exit_b, tail(args), env, in_tail, want_mv, hdr_b], kstk), __th_3)
            elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_setq")):
                if (not (al_num_eq(argc, 2) and symbolp(head(args)))):
                    return xa_air_l_cont([sym("err"), "air-lower: __xa_setq requires var and expr"], kstk, st)
                else:
                    nm = symbol_to_string(head(args))
                    vh = xa_sb_get_val(nm, env)
                    if (not (pairp(vh) and al_eq(head(vh), sym("mut")))):
                        return xa_air_l_cont([sym("err"), ("air-lower: __xa_setq on non-mutable or unbound var " + nm)], kstk, st)
                    else:
                        return xa_air_l_eval(nth(1, args), env, None, 1, cons([sym("setq-val"), nth(1, vh), in_tail, want_mv], kstk), st)
            elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_raw_f64_struct")):
                if (argc < 1):
                    return xa_air_l_cont([sym("err"), "air-lower: __xa_raw_f64_struct expects tag"], kstk, st)
                else:
                    return xa_air_l_eval_args(tail(args), env, sym("raw-f64-struct"), [head(args), in_tail, want_mv], kstk, st)
            elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_raw_i64_struct")):
                if (argc < 1):
                    return xa_air_l_cont([sym("err"), "air-lower: __xa_raw_i64_struct expects tag"], kstk, st)
                else:
                    return xa_air_l_eval_args(tail(args), env, sym("raw-i64-struct"), [head(args), in_tail, want_mv], kstk, st)
            elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_raw_f64_ref")):
                if (not al_num_eq(argc, 2)):
                    return xa_air_l_cont([sym("err"), "air-lower: __xa_raw_f64_ref expects 2 args"], kstk, st)
                else:
                    idx_e = nth(1, args)
                    ci = (idx_e if (numberp(idx_e) and (idx_e >= 1) and (idx_e <= 6)) else None)
                    knf = (None if (ci is None) else xa_air_l_known_raw_struct_nf(120, head(args), env, st))
                    eval_list = (args if (ci is None) else [head(args)])
                    return xa_air_l_eval_args(eval_list, env, sym("raw-f64-ref"), [ci, in_tail, want_mv, (numberp(knf) and al_bool((ci <= knf)))], kstk, st)
            elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_raw_i64_ref")):
                if (not al_num_eq(argc, 2)):
                    return xa_air_l_cont([sym("err"), "air-lower: __xa_raw_i64_ref expects 2 args"], kstk, st)
                else:
                    idx_e = nth(1, args)
                    ci = (idx_e if (numberp(idx_e) and (idx_e >= 1) and (idx_e <= 6)) else None)
                    knf = (None if (ci is None) else xa_air_l_known_raw_struct_nf(152, head(args), env, st))
                    eval_list = (args if (ci is None) else [head(args)])
                    return xa_air_l_eval_args(eval_list, env, sym("raw-i64-ref"), [ci, in_tail, want_mv, (numberp(knf) and al_bool((ci <= knf)))], kstk, st)
            elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_lam_ret")):
                nr = xa_air_l_emit_nil(st)
                return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
            elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_plain_vec_p")):
                if (not al_num_eq(argc, 1)):
                    return xa_air_l_cont([sym("err"), "air-lower: __xa_plain_vec_p expects 1 arg"], kstk, st)
                else:
                    return xa_air_l_eval(nth(0, args), env, None, 1, cons([sym("plain-vec-p"), in_tail, want_mv], kstk), st)
            elif (al_num_eq(c0, 95) and
                (al_equal(hn, "__xa_raw_f64_struct_p") or al_equal(hn, "__xa_raw_i64_struct_p"))):
                sub = (120 if al_equal(hn, "__xa_raw_f64_struct_p") else 152)
                if (not al_num_eq(argc, 3)):
                    return xa_air_l_cont([sym("err"), ("air-lower: " + (hn + " expects 3 args"))], kstk, st)
                else:
                    nf = nth(1, args)
                    tag_sym = xa_air_l_unwrap_tag_sym(nth(2, args))
                    if ((not numberp(nf)) or f64p(nf) or (nf < 0) or (not al_truthy(xa_air_l_fixnum_fits((nf + 1))))):
                        return xa_air_l_cont([sym("err"), ("air-lower: " + (hn + " expects valid field count"))], kstk, st)
                    elif (not symbolp(tag_sym)):
                        return xa_air_l_cont([sym("err"), ("air-lower: " + (hn + " expects quoted symbol tag"))], kstk, st)
                    else:
                        return xa_air_l_eval(nth(0, args), env, None, 1, cons([sym("raw-struct-p"), sub, nf, tag_sym, in_tail, want_mv], kstk), st)
            elif al_equal(hn, "->>"):
                if (argc < 1):
                    return xa_air_l_cont([sym("err"), "air-lower: ->> requires at least 1 argument"], kstk, st)
                else:
                    vr = xa_air_l_validate_thread_steps(tail(args))
                    if al_truthy(xa_air_err_p(vr)):
                        return xa_air_l_cont([sym("err"), tail(vr)], kstk, st)
                    elif (tail(args) is None):
                        return xa_air_l_eval(head(args), env, in_tail, want_mv, kstk, st)
                    else:
                        return xa_air_l_eval(head(args), env, None, 1, cons([sym("thread-step"), tail(args), env, in_tail, want_mv], kstk), st)
            elif al_equal(hn, "progn"):
                return xa_air_l_eval_seq(args, env, in_tail, want_mv, kstk, st)
            elif al_equal(hn, "let"):
                if (argc < 1):
                    return xa_air_l_cont([sym("err"), "air-lower: let requires bindings"], kstk, st)
                elif (not al_truthy(xa_air_proper_list_p(head(args)))):
                    return xa_air_l_cont([sym("err"), "air-lower: let bindings must be proper list"], kstk, st)
                else:
                    cr = xa_air_l_check_let_binds(head(args), {})
                    if al_truthy(xa_air_err_p(cr)):
                        return xa_air_l_cont([sym("err"), tail(cr)], kstk, st)
                    elif (head(args) is None):
                        return xa_air_l_eval_seq(tail(args), env, in_tail, want_mv, kstk, st)
                    else:
                        b0 = xa_air_l_let_bind_name(head(head(args)))
                        return xa_air_l_eval(nth(1, b0), env, None, 1, cons([sym("let-rhs"), head(b0), tail(head(args)), None, tail(args), env, in_tail, want_mv], kstk), st)
            elif al_equal(hn, "let*"):
                if (argc < 1):
                    return xa_air_l_cont([sym("err"), "air-lower: let* requires bindings"], kstk, st)
                elif (not al_truthy(xa_air_proper_list_p(head(args)))):
                    return xa_air_l_cont([sym("err"), "air-lower: let* bindings must be proper list"], kstk, st)
                elif (head(args) is None):
                    return xa_air_l_eval_seq(tail(args), env, in_tail, want_mv, kstk, st)
                else:
                    b0 = xa_air_l_let_bind_name(head(head(args)))
                    if (b0 is None):
                        return xa_air_l_cont([sym("err"), "air-lower: malformed let* binding"], kstk, st)
                    else:
                        k1 = (
                            kstk
                            if (xa_air_l_st_setqnames(st) is None)
                            else cons([sym("restore-mkeys"), xa_air_l_st_mutkeys(st)], kstk)
                        )
                        return xa_air_l_eval(nth(1, b0), env, None, 1, cons([sym("letstar-rhs"), head(b0), tail(head(args)), tail(args), env, in_tail, want_mv], k1), st)
            elif al_equal(hn, "if"):
                if ((argc < 2) or (argc > 3)):
                    return xa_air_l_cont([sym("err"), "air-lower: if expects 2 or 3 arguments"], kstk, st)
                else:
                    tst = nth(0, args)
                    thn = nth(1, args)
                    els = (nth(2, args) if al_num_eq(argc, 3) else None)
                    brt = xa_air_l_fresh_blk("thn_", st)
                    thn_b = head(brt)
                    bre = xa_air_l_fresh_blk("els_", tail(brt))
                    els_b = head(bre)
                    st1 = tail(bre)
                    return xa_air_l_eval_cond(tst, env, thn_b, els_b, True, True, cons([sym("if-after-test"), thn_b, els_b, thn, els, env, in_tail, want_mv], kstk), st1)
            elif al_equal(hn, "cond"):
                if (args is None):
                    nr = xa_air_l_emit_nil(st)
                    return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
                else:
                    brj = xa_air_l_fresh_blk("cdj_", st)
                    jblk = head(brj)
                    st1 = tail(brj)
                    return xa_air_l_step_cond_clause(args, env, in_tail, want_mv, jblk, 0, kstk, st1)
            elif al_equal(hn, "case"):
                if (argc < 1):
                    return xa_air_l_cont([sym("err"), "air-lower: case expects subject"], kstk, st)
                else:
                    return xa_air_l_eval(head(args), env, None, 1, cons([sym("case-subj"), tail(args), env, in_tail, want_mv], kstk), st)
            elif al_equal(hn, "and"):
                if (args is None):
                    tr = xa_air_l_emit_t(st)
                    return xa_air_l_return([sym("ok"), head(tr)], in_tail, want_mv, kstk, tail(tr))
                elif (tail(args) is None):
                    return xa_air_l_eval(head(args), env, in_tail, want_mv, kstk, st)
                else:
                    brj = xa_air_l_fresh_blk("anj_", st)
                    jblk = head(brj)
                    st1 = tail(brj)
                    return xa_air_l_eval(head(args), env, None, 1, cons([sym("and-next"), tail(args), env, in_tail, want_mv, jblk, 0], kstk), st1)
            elif al_equal(hn, "or"):
                if (args is None):
                    nr = xa_air_l_emit_nil(st)
                    return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
                elif (tail(args) is None):
                    return xa_air_l_eval(head(args), env, in_tail, want_mv, kstk, st)
                else:
                    brj = xa_air_l_fresh_blk("orj_", st)
                    jblk = head(brj)
                    st1 = tail(brj)
                    return xa_air_l_eval(head(args), env, None, 1, cons([sym("or-next"), tail(args), env, in_tail, want_mv, jblk, 0], kstk), st1)
            elif al_equal(hn, "values"):
                if (argc > 8):
                    return xa_air_l_cont([sym("err"), "values: more than 8 return values not supported"], kstk, st)
                else:
                    return xa_air_l_eval_args(args, env, sym("values"), [in_tail, want_mv], kstk, st)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if ((argc < 2) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                    return xa_air_l_cont([sym("err"), "air-lower: mv-let requires var list and producer"], kstk, st)
                else:
                    vars = head(args)
                    vr = xa_air_l_check_mv_vars(vars, {})
                    if al_truthy(xa_air_err_p(vr)):
                        return xa_air_l_cont([sym("err"), tail(vr)], kstk, st)
                    else:
                        nv = xa_list_len(vars)
                        prod = nth(1, args)
                        body = tail(tail(args))
                        return xa_air_l_eval(prod, env, None, (8 if (nv > 8) else (nv if (nv > 0) else 1)), cons([sym("mvlet-prod"), vars, nv, body, env, in_tail, want_mv], kstk), st)
            elif al_equal(hn, "with-arena"):
                if (args is None):
                    nr = xa_air_l_emit_nil(st)
                    return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
                else:
                    old_ad = xa_air_l_st_adepth(st)
                    st1 = xa_air_l_emit_0("h.arena.enter", None, st)
                    st2 = xa_air_l_st_set_adepth(st1, al_wrap((old_ad + 1)))
                    bmv = (xa_air_l_retcnt_capacity(xa_air_l_st_retcnt(st2)) if al_truthy(in_tail) else want_mv)
                    return xa_air_l_eval_seq(args, env, None, bmv, cons([sym("arena-end"), old_ad, in_tail, want_mv], kstk), st2)
            elif al_equal(hn, "catch-return"):
                if (args is None):
                    nr = xa_air_l_emit_nil(st)
                    return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
                else:
                    bmv = (xa_air_l_retcnt_capacity(xa_air_l_st_retcnt(st)) if al_truthy(in_tail) else want_mv)
                    if (bmv > 8):
                        return xa_air_l_cont([sym("err"), "air-lower: catch-return exceeds max 8 values"], kstk, st)
                    else:
                        brh = xa_air_l_fresh_blk("ch_", st)
                        hblk = head(brh)
                        brj = xa_air_l_fresh_blk("cj_", tail(brh))
                        jblk = head(brj)
                        st1 = tail(brj)
                        old_cs = xa_air_l_st_cstack(st1)
                        cur_ad = xa_air_l_st_adepth(st1)
                        catch_mkeys = xa_air_l_st_mutkeys(st1)
                        pre_mvals = xa_air_l_st_mutvals(st1)
                        st2 = xa_air_l_emit_0("h.catch.enter", [[sym("blk-ref"), hblk, None]], st1)
                        handler = (hblk if (bmv > 1) else None)
                        st3 = xa_air_l_st_set_cstack(st2, cons([jblk, cur_ad, bmv, catch_mkeys, handler], old_cs))
                        return xa_air_l_eval_seq(args, env, None, bmv, cons([sym("catch-end"), hblk, jblk, bmv, old_cs, in_tail, want_mv, catch_mkeys, pre_mvals], kstk), st3)
            elif al_equal(hn, "return-val"):
                cs = xa_air_l_st_cstack(st)
                if (argc > 1):
                    return xa_air_l_cont([sym("err"), "air-lower: return-val expects at most 1 arg"], kstk, st)
                elif (args is None):
                    nr = xa_air_l_emit_nil(st)
                    return xa_air_l_cont([sym("ok"), head(nr)], cons([sym("ret-val-done")], kstk), tail(nr))
                elif (not (cs is None)):
                    cmv = nth(2, head(cs))
                    return xa_air_l_eval(head(args), env, None, cmv, cons([sym("ret-val-done")], kstk), st)
                else:
                    rmv = xa_air_l_retcnt_capacity(xa_air_l_infer_expr_retcnt(head(args), env, cons(fn_sigs, True)))
                    if (rmv > 8):
                        return xa_air_l_cont([sym("err"), "air-lower: return-val exceeds max 8 return values"], kstk, st)
                    else:
                        return xa_air_l_eval(head(args), env, None, rmv, cons([sym("ret-val-done")], kstk), st)
            else:
                return xa_air_l_eval_call_planned(hd, hn, argc, args, env, fn_sigs, in_tail, want_mv, kstk, st)

# Plan and lower a non-special-form symbol-headed call (direct function, builtin, FBIP, or closure).
def xa_air_l_eval_call_planned(hd, hn, argc, args, env, fn_sigs, in_tail, want_mv, kstk, st):
    if ((argc > 1030) and (not al_truthy(xa_bi_alias_p(hn))) and al_truthy(xa_sb_has_p(hn, env))):
        return xa_air_l_eval(xa_air_l_wide_call_form(hd, args), env, in_tail, want_mv, kstk, st)
    elif ((argc > 1031) and
        (al_equal(hn, "__xa_b_funcall") or
            (al_equal(hn, "funcall") and
                (xa_sb_has_p(hn, env) is None) and
                (xa_sb_has_p(hn, fn_sigs) is None)))):
        return xa_air_l_eval(xa_air_l_wide_call_form(head(args), tail(args)), env, in_tail, want_mv, kstk, st)
    else:
        pr = xa_air_l_plan_call_opts(hn, argc, args, env, fn_sigs, in_tail, want_mv, xa_air_l_pure_clo_ok_p(st))
        if al_truthy(xa_air_err_p(pr)):
            return xa_air_l_cont([sym("err"), tail(pr)], kstk, st)
        else:
            plan = tail(pr)
            tag = nth(0, plan)
            data = nth(1, plan)
            if al_eq(tag, sym("call-clo-sym")):
                return xa_air_l_eval_args(cons(hd, args), env, sym("call-clo"), data, kstk, st)
            elif (al_eq(tag, sym("prim-call-rt")) and
                al_equal(nth(0, data), "rt_b_funcall") and
                pairp(args) and
                symbolp(head(args)) and
                (not (head(args) is None)) and
                (not al_eq(head(args), True)) and
                al_truthy((
                    lambda fnm:
                        (
                            lambda sig:
                                (al_bool((not (sig is None))) and al_bool(al_num_eq(xa_list_len(tail(args)), nth(0, sig))))
                        )((
                                None
                                if (al_truthy(xa_bi_alias_p(fnm)) or al_truthy(xa_sb_has_p(fnm, env)))
                                else xa_sb_get_val(fnm, fn_sigs)
                            ))
                )(symbol_to_string(head(args))))):
                fnm = symbol_to_string(head(args))
                sig = xa_sb_get_val(fnm, fn_sigs)
                return xa_air_l_eval_args(tail(args), env, sym("call-fn"), [fnm, nth(1, sig), nth(2, sig), in_tail, want_mv, nth(3, sig), nth(4, sig)], kstk, st)
            elif (al_eq(tag, sym("prim-call-rt")) and
                al_equal(nth(0, data), "rt_b_apply") and
                al_truthy(in_tail) and
                al_truthy(xa_air_l_apply_spread_p(args, env, fn_sigs))):
                return xa_air_l_eval(cons(string_to_symbol("__xa_b_funcall"), xa_air_l_apply_spread_args(args, None)), env, in_tail, want_mv, kstk, st)
            elif (al_eq(tag, sym("prim-call-rt")) and
                al_equal(hn, "apply") and
                al_truthy(in_tail) and
                pairp(args) and
                pairp(tail(args)) and
                al_truthy(xa_air_proper_list_p(args)) and
                (xa_list_len(args) <= 7) and
                al_num_eq(xa_air_l_st_adepth(st), 0) and
                (xa_air_l_st_cstack(st) is None) and
                (al_truthy(xa_air_l_pure_clo_ok_p(st)) or
                    (not (nth(1, data) is None)) or
                    al_truthy(xa_air_l_direct_callee_sym_p(head(args), env, fn_sigs))) and
                al_truthy((lambda tg: (al_bool((tg is None)) or stringp(tg)))(xa_air_l_tail_retguard_kind(st)))):
                return xa_air_l_eval(xa_air_l_apply_dispatch(args, env, fn_sigs), env, in_tail, want_mv, kstk, st)
            elif (al_eq(tag, sym("prim-call-rt")) and
                al_equal(nth(0, data), "rt_b_f64") and
                al_num_eq(argc, 1) and
                al_truthy((
                    lambda a0:
                        (True if f64p(a0) else (xa_air_l_fixnum_fits(a0) if numberp(a0) else None))
                )(head(args)))):
                a0 = head(args)
                r = xa_air_l_emit_f64((a0 if f64p(a0) else f64(a0)), st)
                return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
            elif (al_eq(tag, sym("prim-h")) and
                (al_equal(nth(0, data), "h.fx.shl") or al_equal(nth(0, data), "h.fx.shr")) and
                al_num_eq(argc, 2) and
                numberp(nth(1, args)) and
                (not f64p(nth(1, args))) and
                (not al_equal(nth(1, args), (nth(1, args) % 64)))):
                return xa_air_l_eval_args([head(args), (nth(1, args) % 64)], env, tag, data, kstk, st)
            elif (al_eq(tag, sym("prim-call-rt")) and
                al_equal(nth(0, data), "rt_b_reverse") and
                al_num_eq(argc, 1) and
                al_truthy(xa_air_l_fbip_var_p(0, head(args), env, st))):
                return xa_air_l_eval_args(args, env, sym("prim-call-rt"), ["rt_fbip_reverse", None, in_tail, want_mv], kstk, st)
            elif (al_eq(tag, sym("prim-h")) and
                al_equal(nth(0, data), "h.map.put") and
                al_num_eq(argc, 3) and
                al_truthy(xa_air_l_fbip_var_p(1, head(args), env, st))):
                return xa_air_l_eval_args(args, env, sym("prim-call-rt"), ["rt_fbip_map_put", None, in_tail, want_mv], kstk, st)
            elif (al_num_eq(argc, 1) and
                ((al_eq(tag, sym("prim-h")) and al_equal(nth(0, data), "h.vec.len")) or
                    (al_eq(tag, sym("prim-call-rt")) and al_equal(nth(0, data), "rt_b_len"))) and
                numberp(xa_air_l_known_raw_struct_nf(104, head(args), env, st))):
                r = xa_air_l_emit_int(xa_air_l_known_raw_struct_nf(104, head(args), env, st), st)
                return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
            elif (al_num_eq(argc, 2) and
                ((al_eq(tag, sym("prim-h")) and al_equal(nth(0, data), "h.vec.ref")) or
                    (al_eq(tag, sym("prim-call-rt")) and al_equal(nth(0, data), "rt_b_at"))) and
                numberp(nth(1, args)) and
                (not f64p(nth(1, args))) and
                al_truthy((
                    lambda kn, idx, is_at:
                        (
                            (
                                True
                                if ((idx >= 0) and (idx < kn))
                                else ((al_bool((idx < 0)) and al_bool(((kn + idx) >= 0))) if al_truthy(is_at) else None)
                            )
                            if numberp(kn)
                            else None
                        )
                )(xa_air_l_known_raw_struct_nf(104, head(args), env, st), nth(1, args), al_eq(tag, sym("prim-call-rt"))))):
                kn = xa_air_l_known_raw_struct_nf(104, head(args), env, st)
                idx = nth(1, args)
                slot = (al_wrap((kn + idx)) if (idx < 0) else idx)
                vn = xa_sb_get_val(symbol_to_string(head(args)), env)
                r = xa_air_l_emit1("tv", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), vn], [sym("imm-i"), al_wrap((11 + al_wrap((8 * slot))))]], st)
                return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
            elif ((al_eq(tag, sym("prim-h")) or al_eq(tag, sym("prim-call-rt"))) and
                (al_num_eq(argc, 3) or al_truthy(string_eq_at(xa_bi_name(hn), 0, "strbuf-"))) and
                (not (xa_air_l_fbip_upd_lbl(hn, args, env, st) is None))):
                return xa_air_l_eval_args(args, env, sym("prim-call-rt"), [
                    xa_air_l_fbip_upd_lbl(hn, args, env, st),
                    (nth(1, data) if al_eq(tag, sym("prim-call-rt")) else None),
                    in_tail,
                    want_mv
                ], kstk, st)
            elif (al_eq(tag, sym("prim-call-rt")) and
                al_equal(nth(0, data), "rt_b_send") and
                al_num_eq(argc, 2) and
                (not (xa_air_l_send_move_kind(nth(1, args), env, st) is None))):
                return xa_air_l_eval_args(args, env, sym("prim-call-rt"), [
                    "rt_b_send",
                    nth(1, data),
                    in_tail,
                    want_mv,
                    [["send-move", xa_air_l_send_move_kind(nth(1, args), env, st)]]
                ], kstk, st)
            else:
                return xa_air_l_eval_args(args, env, tag, data, kstk, st)

# Packed vector kind ("i64-vec" or "f64-vec") of a uniquely owned `send` message, else nil. Only stock-inert
# metadata: the `send-move` attr it yields is read solely by the opt-in ACR pass (`rt_acr_send_move`).
def xa_air_l_send_move_kind(e, env, st):
    ub = xa_air_l_uniq_expr_base(e, env, st)
    if (al_equal(ub, "i64-vec") or al_equal(ub, "f64-vec")):
        return ub
    else:
        return None

# Test whether symbol expression `arg-expr` resolves in `env` to an unshadowed FBIP linear-ownership parameter
# in slot `kind-idx` (0=rlin, 1=mlin) of the current function's FBIP table.
def xa_air_l_fbip_var_p(kind_idx, arg_expr, env, st):
    fb = xa_air_l_st_fbip(st)
    if ((fb is None) or (not symbolp(arg_expr))):
        return None
    else:
        fm = nth(kind_idx, fb)
        if (fm is None):
            return None
        else:
            vh = xa_sb_get_val(symbol_to_string(arg_expr), env)
            return (xa_sb_has_p(vh, fm) if stringp(vh) else None)

# Element `i` of a list, or nil past its end.
def xa_air_l_nth_or_nil(xs, i):
    if (not pairp(xs)):
        return None
    elif (i <= 0):
        return head(xs)
    else:
        return xa_air_l_nth_or_nil(tail(xs), al_wrap((i - 1)))

# The function's FBIP slot `(rlin-map mlin-map known-struct-map uniq-map uniq-pending)` with element `i` replaced.
def xa_air_l_st_set_fbip_at(st, i, v):
    fb = xa_air_l_st_fbip(st)
    return xa_air_l_st_set_fbip(st, [
        (v if al_num_eq(i, 0) else xa_air_l_nth_or_nil(fb, 0)),
        (v if al_num_eq(i, 1) else xa_air_l_nth_or_nil(fb, 1)),
        (v if al_num_eq(i, 2) else xa_air_l_nth_or_nil(fb, 2)),
        (v if al_num_eq(i, 3) else xa_air_l_nth_or_nil(fb, 3)),
        (v if al_num_eq(i, 4) else xa_air_l_nth_or_nil(fb, 4))
    ])

# Key of a uniquely owned binding: the variable name and the SSA value it is bound to (so an alias under another
# name, or a rebinding, never inherits the ownership).
def xa_air_l_uniq_key(nm, v):
    return (nm + (" " + v))

# Record that the `__xa_uniq` (`!T` let initializer) result `v` owns a container of `base` at the current arena
# depth; the binding that receives it (`xa-air-l-uniq-bind`) claims the ownership.
def xa_air_l_uniq_pend(st, v, base):
    pm = xa_air_l_nth_or_nil(xa_air_l_st_fbip(st), 4)
    return xa_air_l_st_set_fbip_at(st, 4, xa_sb_put(v, cons(base, xa_air_l_st_adepth(st)), ({} if (pm is None) else pm)))

# Track unique ownership through a lexical binding of `nm` to `v`, mirroring the `__u:` entries: binding a
# pending `__xa_uniq` result makes `nm` its owner; any other binding of `nm` to `v` drops a stale ownership.
def xa_air_l_uniq_bind(st, nm, v):
    fb = xa_air_l_st_fbip(st)
    um = xa_air_l_nth_or_nil(fb, 3)
    pm = xa_air_l_nth_or_nil(fb, 4)
    if (not stringp(v)):
        return st
    elif ((not (pm is None)) and al_truthy(xa_sb_has_p(v, pm))):
        return xa_air_l_st_set_fbip_at(xa_air_l_st_set_fbip_at(st, 4, map_del(pm, v)), 3, xa_sb_put(xa_air_l_uniq_key(nm, v), xa_sb_get_val(v, pm), ({} if (um is None) else um)))
    elif ((not (um is None)) and al_truthy(xa_sb_has_p(xa_air_l_uniq_key(nm, v), um))):
        return xa_air_l_st_set_fbip_at(st, 3, map_del(um, xa_air_l_uniq_key(nm, v)))
    else:
        return st

# Container kind owned by the immutable variable `e` names in `env`, when it was created at the current arena depth.
def xa_air_l_uniq_sym_base(e, env, st):
    um = xa_air_l_nth_or_nil(xa_air_l_st_fbip(st), 3)
    if ((um is None) or (not symbolp(e)) or (e is None) or al_eq(e, True)):
        return None
    else:
        nm = symbol_to_string(e)
        vh = xa_sb_get_val(nm, env)
        ent = (xa_sb_get_val(xa_air_l_uniq_key(nm, vh), um) if stringp(vh) else None)
        if (pairp(ent) and al_equal(tail(ent), xa_air_l_st_adepth(st))):
            return head(ent)
        else:
            return None

# Builtins always allocating a fresh container, mapped to its kind, else nil.
def xa_air_l_uniq_fresh_base(bn, argc):
    if (al_num_eq(argc, 1) and al_equal(bn, "strbuf-new")):
        return "strbuf"
    elif al_equal(bn, "vec"):
        return "vec"
    elif ((al_equal(bn, "make-map") or al_equal(bn, "map")) and al_num_eq(argc, 0)):
        return "map"
    elif ((al_num_eq(argc, 2) and (al_equal(bn, "i64-vec-make") or al_equal(bn, "ffi-read-i64-vec"))) or
        (al_num_eq(argc, 1) and al_equal(bn, "i64-vec-from-list"))):
        return "i64-vec"
    elif ((al_num_eq(argc, 1) and al_equal(bn, "f64-vec-from-list")) or
        (al_num_eq(argc, 2) and
            (al_equal(bn, "f64-vec-add") or
                al_equal(bn, "f64-vec-mul") or
                al_equal(bn, "f64-vec-scale") or
                al_equal(bn, "ffi-read-f64-vec")))):
        return "f64-vec"
    elif ((al_num_eq(argc, 1) and al_equal(bn, "f32-vec-from-list")) or
        (al_num_eq(argc, 2) and
            (al_equal(bn, "f32-vec-make") or al_equal(bn, "f32-vec-add") or al_equal(bn, "f32-vec-scale")))):
        return "f32-vec"
    elif ((al_num_eq(argc, 1) and al_equal(bn, "i32-vec-from-list")) or
        (al_num_eq(argc, 2) and (al_equal(bn, "i32-vec-make") or al_equal(bn, "i32-vec-add")))):
        return "i32-vec"
    elif ((al_num_eq(argc, 1) and al_equal(bn, "u8-vec-from-list")) or
        (al_num_eq(argc, 2) and
            (al_equal(bn, "u8-vec-make") or
                al_equal(bn, "ffi-read-bytes") or
                al_equal(bn, "sys-fd-read-bytes")))):
        return "u8-vec"
    else:
        return None

# Argument index of the container an ownership-preserving update builtin returns, else -1.
def xa_air_l_uniq_upd_idx(bn, argc):
    if (al_truthy(xa_strbuf_update_p(bn, argc)) or
        (al_num_eq(argc, 1) and al_equal(bn, "strbuf-clear!"))):
        return 0
    elif (al_num_eq(argc, 3) and al_equal(bn, "f64-vec-axpy")):
        return 2
    elif (al_num_eq(argc, 3) and
        (al_equal(bn, "put") or
            al_equal(bn, "vec-set") or
            al_equal(bn, "i64-vec-set") or
            al_equal(bn, "f64-vec-set") or
            al_equal(bn, "f32-vec-set") or
            al_equal(bn, "i32-vec-set") or
            al_equal(bn, "u8-vec-set") or
            al_equal(bn, "u8-vec-copy-str") or
            al_equal(bn, "map-put") or
            al_equal(bn, "ffi-read-f64-vec-into!"))):
        return 0
    else:
        return -1

# Container kind of a uniquely owned value an expression yields: an owning variable,
# a `__xa_uniq` initializer, a fresh-container builtin, or an update chain on one; else nil.
def xa_air_l_uniq_expr_base(e, env, st):
    if symbolp(e):
        return xa_air_l_uniq_sym_base(e, env, st)
    elif (not (pairp(e) and symbolp(head(e)) and al_truthy(xa_air_proper_list_p(e)))):
        return None
    else:
        hn = symbol_to_string(head(e))
        args = tail(e)
        argc = xa_list_len(args)
        if al_equal(hn, "__xa_uniq"):
            if pairp(tail(args)):
                return xa_air_l_uniq_expr_base(nth(1, args), env, st)
            else:
                return None
        elif ((not al_truthy(xa_bi_alias_p(hn))) and
            (al_truthy(xa_sb_has_p(hn, env)) or al_truthy(xa_sb_has_p(hn, xa_air_l_st_fnsigs(st))))):
            return None
        else:
            bn = xa_bi_name(hn)
            fp = xa_air_l_uniq_fresh_base(bn, argc)
            ui = (xa_air_l_uniq_upd_idx(bn, argc) if (fp is None) else -1)
            if (not (fp is None)):
                return fp
            elif (ui >= 0):
                return xa_air_l_uniq_expr_base(nth(ui, args), env, st)
            else:
                return None

# In-place `rt_fbip_*` routine for an update on a uniquely owned container, else nil.
def xa_air_l_fbip_upd_lbl(hn, args, env, st):
    bn = xa_bi_name(hn)
    if (al_truthy(string_eq_at(bn, 0, "strbuf-")) and
        (al_truthy(xa_strbuf_update_p(bn, xa_list_len(args))) or
            (al_equal(bn, "strbuf-clear!") and al_num_eq(xa_list_len(args), 1)))):
        if al_equal(xa_air_l_uniq_expr_base(head(args), env, st), "strbuf"):
            return ("rt_fbip" + al_sub((nth(1, xa_builtin_info(bn))), 4, al_len(nth(1, xa_builtin_info(bn)))))
        else:
            return None
    elif al_equal(bn, "put"):
        ub = xa_air_l_uniq_expr_base(head(args), env, st)
        if al_equal(ub, "map"):
            return "rt_fbip_map_put"
        elif al_equal(ub, "i64-vec"):
            return "rt_fbip_i64_vec_set"
        elif al_equal(ub, "f64-vec"):
            return "rt_fbip_f64_vec_set"
        elif al_equal(ub, "f32-vec"):
            return "rt_fbip_f32_vec_set"
        elif al_equal(ub, "i32-vec"):
            return "rt_fbip_i32_vec_set"
        elif al_equal(ub, "u8-vec"):
            return "rt_fbip_u8_vec_set"
        elif al_equal(ub, "vec"):
            return "rt_fbip_vec_set"
        else:
            return None
    elif al_equal(bn, "f64-vec-axpy"):
        if (xa_air_l_uniq_expr_base(nth(2, args), env, st) is None):
            return None
        else:
            return "rt_fbip_f64_vec_axpy"
    elif al_equal(bn, "u8-vec-copy-str"):
        if al_equal(xa_air_l_uniq_expr_base(head(args), env, st), "u8-vec"):
            return "rt_fbip_u8_vec_copy_str"
        else:
            return None
    elif al_equal(bn, "ffi-read-f64-vec-into!"):
        if al_equal(xa_air_l_uniq_expr_base(head(args), env, st), "f64-vec"):
            return "rt_fbip_ffi_read_f64_vec_into"
        else:
            return None
    elif (not (al_equal(bn, "vec-set") or
        al_equal(bn, "i64-vec-set") or
        al_equal(bn, "f64-vec-set") or
        al_equal(bn, "f32-vec-set") or
        al_equal(bn, "i32-vec-set") or
        al_equal(bn, "u8-vec-set") or
        al_equal(bn, "map-put"))):
        return None
    elif (xa_air_l_uniq_expr_base(head(args), env, st) is None):
        return None
    elif al_equal(bn, "vec-set"):
        return "rt_fbip_vec_set"
    elif al_equal(bn, "map-put"):
        return "rt_fbip_map_put"
    else:
        return ("rt_fbip_" + (al_sub(bn, 0, al_wrap((al_len(bn) - 8))) + "_vec_set"))

# Map a list of certified FBIP parameter names through the function's entry environment into SSA-name lookup maps.
def xa_air_l_fbip_bind_map(pnames, env, acc):
    if (pnames is None):
        return acc
    else:
        vh = xa_sb_get_val(head(pnames), env)
        return xa_air_l_fbip_bind_map(tail(pnames), env, (xa_sb_put(vh, True, acc) if stringp(vh) else acc))

# Collect certified FBIP linear-ownership parameter names `(rlin-names mlin-names)` for `fname` from `-O2` `lintbl`.
def xa_air_l_cmod_fbip_pnames_loop(fname, pnames, cmod, r_acc, m_acc):
    if (pnames is None):
        if ((r_acc is None) and (m_acc is None)):
            return None
        else:
            return [r_acc, m_acc]
    else:
        pn = head(pnames)
        return xa_air_l_cmod_fbip_pnames_loop(fname, tail(pnames), cmod, (cons(pn, r_acc) if al_truthy(xa_o2_param_rlin_p(fname, pn, cmod)) else r_acc), (cons(pn, m_acc) if al_truthy(xa_o2_param_mlin_p(fname, pn, cmod)) else m_acc))

# Desugar of a tail (apply f p1..pk L) with runtime list L. f/p/L are evaluated once, in order.
# Synthesize a numbered temporary symbol (`pfx + i`) used in tail `apply` desugaring.
def xa_air_l_ap_sym(pfx, i):
    return string_to_symbol((pfx + number_to_string(i)))

# Generate a list of `n` numbered temporary parameter symbols for tail `apply` prefix arguments.
def xa_air_l_ap_names(pfx, i, n, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_air_l_ap_names(pfx, al_wrap((i + 1)), n, cons(xa_air_l_ap_sym(pfx, i), acc))

# Pair temporary symbols with prefix argument expressions into `let*` binding forms.
def xa_air_l_ap_binds(names, exprs, acc):
    if (names is None):
        return reverse(acc)
    else:
        return xa_air_l_ap_binds(tail(names), tail(exprs), cons([head(names), head(exprs)], acc))

# (cdr^i lv)
# Build nested `__xa_b_cdr` calls indexing the i-th tail of a runtime `apply` argument list.
def xa_air_l_ap_tail_expr(lv, i):
    if al_num_eq(i, 0):
        return lv
    else:
        return xa_air_l_ap_tail_expr([string_to_symbol("__xa_b_cdr"), lv], al_wrap((i - 1)))

# Build `(__xa_b_car (cdr^i lv))` extraction forms for elements `0..n-1` of a runtime `apply` list.
def xa_air_l_ap_elems(lv, i, n, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_air_l_ap_elems(lv, al_wrap((i + 1)), n, cons([string_to_symbol("__xa_b_car"), xa_air_l_ap_tail_expr(lv, i)], acc))

# Build `(__xa_b_pairp (cdr^i lv))` guards verifying a runtime `apply` list has at least `n` cons cells.
def xa_air_l_ap_pairs(lv, i, n, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_air_l_ap_pairs(lv, al_wrap((i + 1)), n, cons([string_to_symbol("__xa_b_pairp"), xa_air_l_ap_tail_expr(lv, i)], acc))

# Construct one `cond` branch matching an exact `n`-element runtime list and tail-calling via `__xa_b_funcall`.
def xa_air_l_ap_clause(fv, pnames, lv, n):
    return [
        cons(
            string_to_symbol("and"),
            append(
                xa_air_l_ap_pairs(lv, 0, n, None),
                [[string_to_symbol("__xa_b_null"), xa_air_l_ap_tail_expr(lv, n)]]
            )
        ),
        cons(
            string_to_symbol("__xa_b_funcall"),
            cons(fv, append(pnames, xa_air_l_ap_elems(lv, 0, n, None)))
        )
    ]

# Generate `cond` dispatch clauses for runtime `apply` list lengths from `n` up to `max`.
def xa_air_l_ap_clauses(fv, pnames, lv, n, max_2, acc):
    if (n > max_2):
        return reverse(acc)
    else:
        return xa_air_l_ap_clauses(fv, pnames, lv, al_wrap((n + 1)), max_2, cons(xa_air_l_ap_clause(fv, pnames, lv, n), acc))

# Desugar a tail `(apply f p1..pk L)` into a `let*` + `cond` dispatching list lengths up to 6 total args
# to guaranteed tail `__xa_b_funcall` calls.
def xa_air_l_apply_dispatch(args, env, fn_sigs):
    f = head(args)
    k = al_wrap((xa_list_len(args) - 2))
    ps = tail(reverse(tail(reverse(args))))
    lexpr = head(reverse(args))
    direct = xa_air_l_direct_callee_sym_p(f, env, fn_sigs)
    fsym = string_to_symbol("__xa_ap_f")
    fv = (f if al_truthy(direct) else fsym)
    pnames = xa_air_l_ap_names("__xa_ap_a", 0, k, None)
    lv = string_to_symbol("__xa_ap_l")
    binds = append(
        (None if al_truthy(direct) else [[fsym, f]]),
        append(xa_air_l_ap_binds(pnames, ps, None), [[lv, lexpr]])
    )
    clauses = xa_air_l_ap_clauses(fv, pnames, lv, 0, al_wrap((6 - k)), None)
    fallback = [1, cons(string_to_symbol("__xa_b_apply"), cons(fv, append(pnames, [lv])))]
    return [string_to_symbol("let*"), binds, cons(string_to_symbol("cond"), append(clauses, [fallback]))]

# (apply f p... (list e...)) whose last argument is a literal (list ...) call of the builtin list
def xa_air_l_apply_spread_p(args, env, fn_sigs):
    return (
        (
            (
                (
                    lambda l:
                        (
                            (
                                (
                                    symbolp(head(l)) and
                                    (
                                        al_equal(symbol_to_string(head(l)), "list") and
                                        (
                                            al_bool((xa_sb_has_p("list", env) is None)) and
                                            (
                                                al_bool((xa_sb_has_p("list", fn_sigs) is None)) and
                                                al_bool((al_wrap((xa_list_len(args) + xa_list_len(tail(l)))) <= 1031))
                                            )
                                        )
                                    )
                                )
                                if al_truthy(xa_air_proper_list_p(l))
                                else None
                            )
                            if pairp(l)
                            else None
                        )
                )(head(reverse(args)))
                if al_truthy(xa_air_proper_list_p(args))
                else None
            )
            if pairp(tail(args))
            else None
        )
        if pairp(args)
        else None
    )

# Splice the trailing literal `(list ...)` elements directly into the preceding `apply` argument list.
def xa_air_l_apply_spread_args(args, acc):
    if (tail(args) is None):
        return append(reverse(acc), tail(head(args)))
    else:
        return xa_air_l_apply_spread_args(tail(args), cons(head(args), acc))

# Populate a `name -> retcnt` map by iterating over all keys of the module function signature table.
def xa_air_l_fnsigs_retmap_keys(ks, fn_sigs, m):
    if (ks is None):
        return m
    else:
        k = head(ks)
        sig = xa_sb_get_val(k, fn_sigs)
        return xa_air_l_fnsigs_retmap_keys(tail(ks), fn_sigs, xa_sb_put(k, nth(1, sig), m))

# Project the module `fn-sigs` table down to a `name -> retcnt` map for return-arity inference.
def xa_air_l_fnsigs_to_retmap(fn_sigs):
    return xa_air_l_fnsigs_retmap_keys(map_keys(fn_sigs), fn_sigs, {})

# Check whether a symbol name denotes any recognized builtin or primitive (used for first-class builtin
# closure references and purity checks).
def xa_air_l_builtin_sym_p(hn):
    return (
        al_bool((not (xa_air_l_pred_kind(hn) is None))) or
        (
            al_bool((not (xa_air_l_cmp_op(hn) is None))) or
            (
                al_bool((not (xa_air_l_unary_h_op(hn) is None))) or
                (
                    al_bool((not (xa_air_l_compound_pair_ops(hn) is None))) or
                    (
                        al_bool((not (xa_air_l_binary_h_op(hn) is None))) or
                        (
                            al_bool((not (xa_air_l_ternary_h_op(hn) is None))) or
                            (
                                al_bool((not (xa_air_l_rt_builtin(hn) is None))) or
                                (
                                    al_equal(hn, "+") or
                                    (
                                        al_equal(hn, "-") or
                                        (
                                            al_equal(hn, "*") or
                                            (
                                                al_equal(hn, "/") or
                                                (
                                                    al_equal(hn, "fx-") or
                                                    (
                                                        al_equal(hn, "list") or
                                                        (
                                                            al_equal(hn, "vec") or
                                                            (
                                                                al_equal(hn, "map") or
                                                                (
                                                                    al_equal(hn, "cat") or
                                                                    (
                                                                        al_equal(hn, "string-append") or
                                                                        (
                                                                            al_equal(hn, "not") or
                                                                            (al_equal(hn, "null") or (al_equal(hn, "error") or al_equal(hn, "__xa_contract_fail")))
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

# Main AST expression lowering entry: emit constants, resolve variables/functions/builtins as values, or
# dispatch list forms to `xa-air-l-eval-call`.
def xa_air_l_eval(expr, env, in_tail, want_mv, kstk, st):
    if (expr is None):
        r = xa_air_l_emit_nil(st)
        return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    elif (al_eq(expr, True) and (xa_sb_has_p("t", env) is None)):
        r = xa_air_l_emit_t(st)
        return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    elif numberp(expr):
        r = xa_air_l_emit_int(expr, st)
        return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    elif f64p(expr):
        r = xa_air_l_emit_f64(expr, st)
        return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    elif stringp(expr):
        r = xa_air_l_emit_str_const(expr, st)
        return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    elif vecp(expr):
        r = xa_air_l_emit_vec_data(expr, st)
        return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    elif symbolp(expr):
        nm = symbol_to_string(expr)
        is_alias = xa_bi_alias_p(nm)
        bnm = (xa_bi_name(nm) if al_truthy(is_alias) else nm)
        vh = (None if al_truthy(is_alias) else xa_sb_get_val(nm, env))
        fh = (None if al_truthy(is_alias) else xa_sb_get_val(nm, xa_air_l_st_fnsigs(st)))
        if (not (vh is None)):
            return xa_air_l_return([sym("ok"), xa_air_l_lookup_var(vh, st)], in_tail, want_mv, kstk, st)
        elif (not (fh is None)):
            fcaps = nth(2, fh)
            attrs = xa_air_l_caps_attrs(fcaps)
            st0 = xa_air_l_st_add_cap(st, fcaps)
            r = xa_air_l_emit1_attrs("clo", "val", "h.clo.new", [[sym("imm-sym"), nm]], attrs, st0)
            return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        elif (al_truthy(xa_air_l_builtin_sym_p(bnm)) and al_truthy(xa_air_l_inline_only_builtin_p(bnm))):
            lr = xa_air_l_lower_lambda([sym("__xa_fp_x")], [[string_to_symbol(("__xa_b_" + bnm)), sym("__xa_fp_x")]], None, st)
            if al_truthy(xa_air_err_p(head(lr))):
                return xa_air_l_cont([sym("err"), tail(head(lr))], kstk, tail(lr))
            else:
                return xa_air_l_return([sym("ok"), tail(head(lr))], in_tail, want_mv, kstk, tail(lr))
        elif al_truthy(xa_air_l_builtin_sym_p(bnm)):
            bi = xa_air_l_rt_builtin(bnm)
            cap0 = (xa_op_required_cap(bnm) if (bi is None) else nth(3, bi))
            cap = (None if (al_equal(cap0, "dyn") and al_truthy(xa_air_l_pure_clo_ok_p(st))) else cap0)
            attrs = (None if (cap is None) else [["cap", cap]])
            st0 = (st if (cap is None) else xa_air_l_st_add_cap(st, xa_air_cap_bit(cap)))
            r = xa_air_l_emit1_attrs("clo", "val", "h.clo.new", [[sym("imm-sym"), nm]], attrs, st0)
            return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        elif al_equal(nm, "t"):
            r = xa_air_l_emit_t(st)
            return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        elif al_equal(nm, "nil"):
            r = xa_air_l_emit_nil(st)
            return xa_air_l_return([sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        else:
            return xa_air_l_cont([sym("err"), ("Unbound variable: " + nm)], kstk, st)
    elif pairp(expr):
        return xa_air_l_eval_call(expr, env, in_tail, want_mv, kstk, st)
    else:
        return xa_air_l_cont([sym("err"), "air-lower: unsupported expression form"], kstk, st)

# Identify continuation frame tags that simply propagate an already-terminated (`term`) control-flow
# result upward without emitting dead code.
def xa_air_l_cont_term_pass_p(tag):
    return (
        al_eq(tag, sym("seq")) or
        (
            al_eq(tag, sym("args-next")) or
            (
                al_eq(tag, sym("thread-step")) or
                (
                    al_eq(tag, sym("let-rhs")) or
                    (
                        al_eq(tag, sym("letstar-rhs")) or
                        (
                            al_eq(tag, sym("mvlet-prod")) or
                            (
                                al_eq(tag, sym("setq-val")) or
                                (
                                    al_eq(tag, sym("cond-val")) or
                                    (
                                        al_eq(tag, sym("cond-null")) or
                                        (
                                            al_eq(tag, sym("cond-cmp-l")) or
                                            (
                                                al_eq(tag, sym("cond-cmp-r")) or
                                                (
                                                    al_eq(tag, sym("cond-is")) or
                                                    (
                                                        al_eq(tag, sym("cond-plain-vec-p")) or
                                                        (
                                                            al_eq(tag, sym("cond-raw-struct-p")) or
                                                            (
                                                                al_eq(tag, sym("cond-seq")) or
                                                                (
                                                                    al_eq(tag, sym("cond-env-exit")) or
                                                                    (
                                                                        al_eq(tag, sym("cond-let-rhs")) or
                                                                        (
                                                                            al_eq(tag, sym("cond-letstar-rhs")) or
                                                                            (
                                                                                al_eq(tag, sym("case-subj")) or
                                                                                (
                                                                                    al_eq(tag, sym("ret-val-done")) or
                                                                                    (
                                                                                        al_eq(tag, sym("val-null")) or
                                                                                        (
                                                                                            al_eq(tag, sym("val-is")) or
                                                                                            (
                                                                                                al_eq(tag, sym("val-cmp")) or
                                                                                                (
                                                                                                    al_eq(tag, sym("bin-with-val")) or
                                                                                                    (
                                                                                                        al_eq(tag, sym("pair2")) or
                                                                                                        (al_eq(tag, sym("plain-vec-p")) or al_eq(tag, sym("raw-struct-p")))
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
                )
            )
        )
    )

# Lower `__xa_plain_vec_p`: return `t` iff `v` is a tag-5 boxed vector with subtag 104 (excluding raw structs
# 120/152). The vec-family test uses `h.is` and the subtag read goes through an `h.refine (kind vec)` justified
# by it, so the `-5` header offset stays inside a verified AIR-H kind window.
def xa_air_l_emit_plain_vec_p(v, in_tail, want_mv, rem, st):
    kr = xa_air_l_emit1("pvk", "b1", "h.is", [[sym("imm-kind"), "vec"], [sym("var"), v]], st)
    bh = xa_air_l_fresh_blk("pvh_", tail(kr))
    bok = xa_air_l_fresh_blk("pvo_", tail(bh))
    bf = xa_air_l_fresh_blk("pvf_", tail(bok))
    bj = xa_air_l_fresh_blk("pvj_", tail(bf))
    st1 = xa_air_l_close_blk(xa_air_l_br_term(head(kr), head(bh), head(bf), tail(bj)), tail(bj))
    st2 = xa_air_l_open_blk_mut(head(bh), None, None, st1)
    vvr = xa_air_l_emit1("pvv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", "vec"]]], st2)
    hdr = xa_air_l_emit1("pvhd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), -5]], tail(vvr))
    subr = xa_air_l_emit1("pvsb", "i64", "l.and", [[sym("var"), head(hdr)], [sym("imm-i"), 248]], tail(hdr))
    i104 = xa_air_l_emit1("pv104", "b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104]], tail(subr))
    st3 = xa_air_l_close_blk(xa_air_l_br_term(head(i104), head(bok), head(bf), tail(i104)), tail(i104))
    st4 = xa_air_l_open_blk_mut(head(bok), None, None, st3)
    tvr = xa_air_l_emit_t(st4)
    st5 = xa_air_l_close_blk(xa_air_l_jump_term(head(bj), [head(tvr)], tail(tvr)), tail(tvr))
    st6 = xa_air_l_open_blk_mut(head(bf), None, None, st5)
    nvr = xa_air_l_emit_nil(st6)
    st7 = xa_air_l_close_blk(xa_air_l_jump_term(head(bj), [head(nvr)], tail(nvr)), tail(nvr))
    vr = xa_air_l_fresh_vals_loop("mr_", 1, st7, None)
    pnames = head(vr)
    jparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(pnames, None), None)
    st8 = xa_air_l_open_blk_mut(head(bj), jparams, None, tail(vr))
    return xa_air_l_return([sym("ok"), head(pnames)], in_tail, want_mv, rem, st8)

# Lower `__xa_raw_{f64,i64}_struct_p`: emit short-circuiting kind (`h.is`, foldable by facts), exact header size
# (`8 * (nf + 2)` bytes, i.e. `nf + 1` slots) and slot-0 tag checks, reading the object directly; returns `t` or `nil`.
# The header and slot reads go through an `h.refine` justified by the kind test just branched on, so their negative
# and positive offsets stay in bounds for `xa-air-verify-mod` even when `v` still carries a disjoint static kind.
def xa_air_l_emit_raw_struct_p(v, sub, nf, tag_sym, in_tail, want_mv, rem, st):
    kind_str = ("raw-f64-struct" if al_num_eq(sub, 120) else "raw-i64-struct")
    kr = xa_air_l_emit1("rk", "b1", "h.is", [[sym("imm-kind"), kind_str], [sym("var"), v]], st)
    bl = xa_air_l_fresh_blk("rsl_", tail(kr))
    bt = xa_air_l_fresh_blk("rst_", tail(bl))
    bok = xa_air_l_fresh_blk("rso_", tail(bt))
    bf = xa_air_l_fresh_blk("rsf_", tail(bok))
    bj = xa_air_l_fresh_blk("rsj_", tail(bf))
    st1 = xa_air_l_close_blk(xa_air_l_br_term(head(kr), head(bl), head(bf), tail(bj)), tail(bj))
    st2 = xa_air_l_open_blk_mut(head(bl), None, None, st1)
    vvr = xa_air_l_emit1("rsv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", kind_str]]], st2)
    sv = head(vvr)
    hdr = xa_air_l_emit1("rhd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), sv], [sym("imm-i"), -5]], tail(vvr))
    szr = xa_air_l_emit1("rsz", "i64", "l.shr", [[sym("var"), head(hdr)], [sym("imm-i"), 8]], tail(hdr))
    lck = xa_air_l_emit1("rlk", "b1", "l.eq", [[sym("var"), head(szr)], [sym("imm-i"), al_wrap((8 * al_wrap((nf + 2))))]], tail(szr))
    st3 = xa_air_l_close_blk(xa_air_l_br_term(head(lck), head(bt), head(bf), tail(lck)), tail(lck))
    st4 = xa_air_l_open_blk_mut(head(bt), None, None, st3)
    t0r = xa_air_l_emit1("rt0_", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), sv], [sym("imm-i"), 3]], st4)
    tgr = xa_air_l_quote_eval(tag_sym, tail(t0r))
    tck = xa_air_l_emit1("rtk", "b1", "h.eq", [[sym("var"), head(t0r)], [sym("var"), head(tgr)]], tail(tgr))
    st5 = xa_air_l_close_blk(xa_air_l_br_term(head(tck), head(bok), head(bf), tail(tck)), tail(tck))
    st6 = xa_air_l_open_blk_mut(head(bok), None, None, st5)
    tvr = xa_air_l_emit_t(st6)
    st7 = xa_air_l_close_blk(xa_air_l_jump_term(head(bj), [head(tvr)], tail(tvr)), tail(tvr))
    st8 = xa_air_l_open_blk_mut(head(bf), None, None, st7)
    nvr = xa_air_l_emit_nil(st8)
    st9 = xa_air_l_close_blk(xa_air_l_jump_term(head(bj), [head(nvr)], tail(nvr)), tail(nvr))
    vr = xa_air_l_fresh_vals_loop("mr_", 1, st9, None)
    pnames = head(vr)
    jparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(pnames, None), None)
    st10 = xa_air_l_open_blk_mut(head(bj), jparams, None, tail(vr))
    return xa_air_l_return([sym("ok"), head(pnames)], in_tail, want_mv, rem, st10)

# Tail-recursive continuation-machine dispatcher resuming every suspended lowering step
# (`seq`, args, `->>`, bindings, `setq`, `while`, conditionals, `with-arena`, `catch-return`).
def xa_air_l_cont(vres, kstk, st):
    if (kstk is None):
        return cons(vres, st)
    elif al_eq(head(vres), sym("err")):
        return cons(vres, st)
    else:
        fr = head(kstk)
        rem = tail(kstk)
        tag = head(fr)
        if (al_eq(head(vres), sym("term")) and al_truthy(xa_air_l_cont_term_pass_p(tag))):
            return xa_air_l_cont(vres, rem, st)
        elif al_eq(tag, sym("restore-mkeys")):
            st1 = xa_air_l_st_set_mut(st, nth(1, fr), xa_air_l_st_mutvals(st), xa_air_l_st_mutid(st))
            return xa_air_l_cont(vres, rem, st1)
        elif al_eq(tag, sym("uniq-mark")):
            return xa_air_l_cont(vres, rem, (
                xa_air_l_uniq_pend(st, nth(1, vres), nth(1, fr))
                if (al_eq(head(vres), sym("ok")) and stringp(nth(1, vres)))
                else st
            ))
        elif al_eq(tag, sym("seq")):
            return xa_air_l_eval_seq(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), rem, st)
        elif al_eq(tag, sym("args-next")):
            todo = nth(1, fr)
            env = nth(2, fr)
            done = cons(nth(1, vres), nth(3, fr))
            ctag = nth(4, fr)
            cdata = nth(5, fr)
            last_vs = nth(6, fr)
            if (todo is None):
                return xa_air_l_finish_args(ctag, cdata, xa_append_fast(reverse(done), last_vs), env, rem, st)
            else:
                return xa_air_l_eval(head(todo), env, None, 1, cons([sym("args-next"), tail(todo), env, done, ctag, cdata, last_vs], rem), st)
        elif al_eq(tag, sym("thread-step")):
            steps = nth(1, fr)
            env = nth(2, fr)
            in_tail = nth(3, fr)
            want_mv = nth(4, fr)
            step = head(steps)
            rsteps = tail(steps)
            if (rsteps is None):
                return xa_air_l_eval_thread_step(step, nth(1, vres), env, in_tail, want_mv, rem, st)
            else:
                return xa_air_l_eval_thread_step(step, nth(1, vres), env, None, 1, cons([sym("thread-step"), rsteps, env, in_tail, want_mv], rem), st)
        elif al_eq(tag, sym("let-rhs")):
            nm = nth(1, fr)
            todo = nth(2, fr)
            done = cons(cons(nm, nth(1, vres)), nth(3, fr))
            body = nth(4, fr)
            env = nth(5, fr)
            in_tail = nth(6, fr)
            want_mv = nth(7, fr)
            if (todo is None):
                old_mkeys = xa_air_l_st_mutkeys(st)
                br = xa_air_l_bind_parallel_env_st(reverse(done), env, st)
                nenv = head(br)
                st1 = tail(br)
                rem1 = (
                    rem
                    if al_num_eq(xa_list_len(xa_air_l_st_mutkeys(st1)), xa_list_len(old_mkeys))
                    else cons([sym("restore-mkeys"), old_mkeys], rem)
                )
                return xa_air_l_eval_seq(body, nenv, in_tail, want_mv, rem1, st1)
            else:
                bn = xa_air_l_let_bind_name(head(todo))
                return xa_air_l_eval(nth(1, bn), env, None, 1, cons([sym("let-rhs"), head(bn), tail(todo), done, body, env, in_tail, want_mv], rem), st)
        elif al_eq(tag, sym("letstar-rhs")):
            nm = nth(1, fr)
            todo = nth(2, fr)
            body = nth(3, fr)
            br = xa_air_l_bind_lex(nm, nth(1, vres), nth(4, fr), st)
            nenv = head(br)
            st1 = tail(br)
            in_tail = nth(5, fr)
            want_mv = nth(6, fr)
            if (todo is None):
                return xa_air_l_eval_seq(body, nenv, in_tail, want_mv, rem, st1)
            else:
                bn = xa_air_l_let_bind_name(head(todo))
                if (bn is None):
                    return xa_air_l_cont([sym("err"), "air-lower: malformed let* binding"], rem, st1)
                else:
                    return xa_air_l_eval(nth(1, bn), nenv, None, 1, cons([sym("letstar-rhs"), head(bn), tail(todo), body, nenv, in_tail, want_mv], rem), st1)
        elif al_eq(tag, sym("mvlet-prod")):
            vars = nth(1, fr)
            nv = nth(2, fr)
            body = nth(3, fr)
            env = nth(4, fr)
            in_tail = nth(5, fr)
            want_mv = nth(6, fr)
            pr = xa_air_l_res_to_vars(vres, nv, st)
            old_mkeys = xa_air_l_st_mutkeys(tail(pr))
            br = xa_air_l_bind_mv_env_st(vars, head(pr), env, tail(pr))
            nenv = head(br)
            st1 = tail(br)
            rem1 = (
                rem
                if al_num_eq(xa_list_len(xa_air_l_st_mutkeys(st1)), xa_list_len(old_mkeys))
                else cons([sym("restore-mkeys"), old_mkeys], rem)
            )
            return xa_air_l_eval_seq(body, nenv, in_tail, want_mv, rem1, st1)
        elif al_eq(tag, sym("setq-val")):
            mkey = nth(1, fr)
            in_tail = nth(2, fr)
            want_mv = nth(3, fr)
            v = nth(1, vres)
            st1 = xa_air_l_st_set_mut(st, xa_air_l_st_mutkeys(st), xa_sb_put(mkey, v, xa_air_l_st_mutvals(st)), xa_air_l_st_mutid(st))
            return xa_air_l_return([sym("ok"), v], in_tail, want_mv, rem, st1)
        elif al_eq(tag, sym("while-after-cond")):
            if al_eq(head(vres), sym("term")):
                return xa_air_l_cont(vres, rem, st)
            else:
                body_b = nth(1, fr)
                exit_b = nth(2, fr)
                body = nth(3, fr)
                in_tail = nth(5, fr)
                want_mv = nth(6, fr)
                hdr_b = nth(7, fr)
                rinfo = nth(1, vres)
                ht = nth(2, vres)
                hf = nth(3, vres)
                tenv = nth(4, vres)
                fenv = nth(5, vres)
                if al_truthy(ht):
                    st1 = xa_air_l_open_blk_mut(body_b, None, None, st)
                    ar = xa_air_l_apply_refine(body_b, rinfo, tenv, st1)
                    return xa_air_l_eval_seq(body, head(ar), None, 1, cons([sym("while-after-body"), hdr_b, exit_b, hf, in_tail, want_mv, fenv, rinfo], rem), tail(ar))
                elif al_truthy(hf):
                    st1 = xa_air_l_open_blk_mut(exit_b, None, None, st)
                    ar = xa_air_l_apply_refine(exit_b, rinfo, fenv, st1)
                    nr = xa_air_l_emit_nil(tail(ar))
                    return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, rem, tail(nr))
                else:
                    return xa_air_l_cont([sym("term")], rem, st)
        elif al_eq(tag, sym("while-after-body")):
            hdr_b = nth(1, fr)
            exit_b = nth(2, fr)
            hf = nth(3, fr)
            in_tail = nth(4, fr)
            want_mv = nth(5, fr)
            st1 = (
                st
                if al_eq(head(vres), sym("term"))
                else xa_air_l_close_blk(xa_air_l_jump_term(hdr_b, None, st), st)
            )
            if (hf is None):
                return xa_air_l_cont([sym("term")], rem, st1)
            else:
                st2 = xa_air_l_open_blk_mut(exit_b, None, None, st1)
                nr = xa_air_l_emit_nil(st2)
                return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, rem, tail(nr))
        elif al_eq(tag, sym("cond-swap")):
            if al_eq(head(vres), sym("term")):
                return xa_air_l_cont(vres, rem, st)
            else:
                return xa_air_l_cont([sym("cond-done"), nth(1, vres), nth(3, vres), nth(2, vres), nth(5, vres), nth(4, vres)], rem, st)
        elif al_eq(tag, sym("cond-val")):
            tv = nth(1, vres)
            tb = nth(1, fr)
            fb = nth(2, fr)
            env = nth(3, fr)
            rsym = (nth(4, fr) if (xa_list_len(fr) > 4) else None)
            okind = (nth(5, fr) if (xa_list_len(fr) > 5) else None)
            rc = xa_air_l_emit1("c", "b1", "h.null?", [[sym("var"), tv]], st)
            st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), fb, tb, tail(rc)), tail(rc))
            rinfo = ([tb, rsym, tv, okind] if ((not (rsym is None)) and (not (okind is None))) else None)
            return xa_air_l_cont([sym("cond-done"), rinfo, True, True, env, env], rem, st1)
        elif al_eq(tag, sym("cond-null")):
            tv = nth(1, vres)
            tb = nth(1, fr)
            fb = nth(2, fr)
            env = nth(3, fr)
            rsym = (nth(4, fr) if (xa_list_len(fr) > 4) else None)
            okind = (nth(5, fr) if (xa_list_len(fr) > 5) else None)
            rc = xa_air_l_emit1("c", "b1", "h.null?", [[sym("var"), tv]], st)
            st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), tb, fb, tail(rc)), tail(rc))
            rinfo = ([fb, rsym, tv, okind] if ((not (rsym is None)) and (not (okind is None))) else None)
            return xa_air_l_cont([sym("cond-done"), rinfo, True, True, env, env], rem, st1)
        elif al_eq(tag, sym("cond-plain-vec-p")):
            ref_sym = nth(1, fr)
            tb = nth(2, fr)
            fb = nth(3, fr)
            env = nth(4, fr)
            va = nth(1, vres)
            kr = xa_air_l_emit1("pvk", "b1", "h.is", [[sym("imm-kind"), "vec"], [sym("var"), va]], st)
            bh = xa_air_l_fresh_blk("pvh_", tail(kr))
            st1 = xa_air_l_close_blk(xa_air_l_br_term(head(kr), head(bh), fb, tail(bh)), tail(bh))
            st2 = xa_air_l_open_blk_mut(head(bh), None, None, st1)
            vvr = xa_air_l_emit1("pvv", "val", "h.refine", [[sym("var"), va], [sym("imm-fact"), ["kind", "vec"]]], st2)
            hdr = xa_air_l_emit1("pvhd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), -5]], tail(vvr))
            subr = xa_air_l_emit1("pvsb", "i64", "l.and", [[sym("var"), head(hdr)], [sym("imm-i"), 248]], tail(hdr))
            i104 = xa_air_l_emit1("pv104", "b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104]], tail(subr))
            st3 = xa_air_l_close_blk(xa_air_l_br_term(head(i104), tb, fb, tail(i104)), tail(i104))
            rinfo = (None if (ref_sym is None) else [tb, ref_sym, va, "vec"])
            return xa_air_l_cont([sym("cond-done"), rinfo, True, True, env, env], rem, st3)
        elif al_eq(tag, sym("cond-raw-struct-p")):
            sub = nth(1, fr)
            nf = nth(2, fr)
            tag_sym = nth(3, fr)
            ref_sym = nth(4, fr)
            tb = nth(5, fr)
            fb = nth(6, fr)
            env = nth(7, fr)
            va = nth(1, vres)
            kind_str = ("raw-f64-struct" if al_num_eq(sub, 120) else "raw-i64-struct")
            kr = xa_air_l_emit1("rk", "b1", "h.is", [[sym("imm-kind"), kind_str], [sym("var"), va]], st)
            bl = xa_air_l_fresh_blk("rsl_", tail(kr))
            bt = xa_air_l_fresh_blk("rst_", tail(bl))
            st1 = xa_air_l_close_blk(xa_air_l_br_term(head(kr), head(bl), fb, tail(bt)), tail(bt))
            st2 = xa_air_l_open_blk_mut(head(bl), None, None, st1)
            vvr = xa_air_l_emit1("rsv", "val", "h.refine", [[sym("var"), va], [sym("imm-fact"), ["kind", kind_str]]], st2)
            sv = head(vvr)
            hdr = xa_air_l_emit1("rhd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), sv], [sym("imm-i"), -5]], tail(vvr))
            szr = xa_air_l_emit1("rsz", "i64", "l.shr", [[sym("var"), head(hdr)], [sym("imm-i"), 8]], tail(hdr))
            lck = xa_air_l_emit1("rlk", "b1", "l.eq", [[sym("var"), head(szr)], [sym("imm-i"), al_wrap((8 * al_wrap((nf + 2))))]], tail(szr))
            st3 = xa_air_l_close_blk(xa_air_l_br_term(head(lck), head(bt), fb, tail(lck)), tail(lck))
            st4 = xa_air_l_open_blk_mut(head(bt), None, None, st3)
            t0r = xa_air_l_emit1("rt0_", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), sv], [sym("imm-i"), 3]], st4)
            tgr = xa_air_l_quote_eval(tag_sym, tail(t0r))
            tck = xa_air_l_emit1("rtk", "b1", "h.eq", [[sym("var"), head(t0r)], [sym("var"), head(tgr)]], tail(tgr))
            st5 = xa_air_l_close_blk(xa_air_l_br_term(head(tck), tb, fb, tail(tck)), tail(tck))
            rinfo = (None if (ref_sym is None) else [tb, ref_sym, va, kind_str])
            return xa_air_l_cont([sym("cond-done"), rinfo, True, True, env, env], rem, st5)
        elif al_eq(tag, sym("cond-cmp-l")):
            cop = nth(1, fr)
            e2 = nth(2, fr)
            env = nth(3, fr)
            tb = nth(4, fr)
            fb = nth(5, fr)
            return xa_air_l_eval(e2, env, None, 1, cons([sym("cond-cmp-r"), cop, nth(1, vres), tb, fb, env], rem), st)
        elif al_eq(tag, sym("cond-cmp-r")):
            cop = nth(1, fr)
            v1 = nth(2, fr)
            v2 = nth(1, vres)
            tb = nth(3, fr)
            fb = nth(4, fr)
            env = nth(5, fr)
            rc = xa_air_l_emit1("c", "b1", cop, [[sym("var"), v1], [sym("var"), v2]], st)
            st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), tb, fb, tail(rc)), tail(rc))
            return xa_air_l_cont([sym("cond-done"), None, True, True, env, env], rem, st1)
        elif al_eq(tag, sym("cond-is")):
            pk = nth(1, fr)
            ref_sym = nth(2, fr)
            tb = nth(3, fr)
            fb = nth(4, fr)
            env = nth(5, fr)
            va = nth(1, vres)
            rc = xa_air_l_emit1("c", "b1", "h.is", [[sym("imm-kind"), pk], [sym("var"), va]], st)
            st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), tb, fb, tail(rc)), tail(rc))
            rinfo = (None if (ref_sym is None) else [tb, ref_sym, va, pk])
            return xa_air_l_cont([sym("cond-done"), rinfo, True, True, env, env], rem, st1)
        elif al_eq(tag, sym("cond-and-next")):
            if al_eq(head(vres), sym("term")):
                return xa_air_l_cont(vres, rem, st)
            elif (nth(2, vres) is None):
                return xa_air_l_cont([sym("cond-done"), None, None, nth(3, vres), nth(3, fr), nth(3, fr)], rem, st)
            else:
                nxt = nth(1, fr)
                args = nth(2, fr)
                env = nth(3, fr)
                tb = nth(4, fr)
                fb = nth(5, fr)
                at = nth(6, fr)
                af = nth(7, fr)
                rinfo = nth(1, vres)
                had_f = nth(3, vres)
                st1 = xa_air_l_open_blk_mut(nxt, None, None, st)
                ar = xa_air_l_apply_refine(nxt, rinfo, nth(4, vres), st1)
                env1 = head(ar)
                st2 = tail(ar)
                if (tail(args) is None):
                    return xa_air_l_eval_cond(head(args), env1, tb, fb, at, None, cons([sym("cond-join-hf"), had_f, env], rem), st2)
                else:
                    br = xa_air_l_fresh_blk("and_", st2)
                    nxt2 = head(br)
                    return xa_air_l_eval_cond(head(args), env1, nxt2, fb, True, None, cons(
                        [sym("cond-and-next"), nxt2, tail(args), env1, tb, fb, at, af],
                        cons([sym("cond-join-hf"), had_f, env], rem)
                    ), tail(br))
        elif al_eq(tag, sym("cond-or-next")):
            if al_eq(head(vres), sym("term")):
                return xa_air_l_cont(vres, rem, st)
            elif (nth(3, vres) is None):
                return xa_air_l_cont([sym("cond-done"), None, nth(2, vres), None, nth(3, fr), nth(3, fr)], rem, st)
            else:
                nxt = nth(1, fr)
                args = nth(2, fr)
                env = nth(3, fr)
                tb = nth(4, fr)
                fb = nth(5, fr)
                at = nth(6, fr)
                af = nth(7, fr)
                rinfo = nth(1, vres)
                had_t = nth(2, vres)
                st1 = xa_air_l_open_blk_mut(nxt, None, None, st)
                ar = xa_air_l_apply_refine(nxt, rinfo, nth(5, vres), st1)
                env1 = head(ar)
                st2 = tail(ar)
                if (tail(args) is None):
                    return xa_air_l_eval_cond(head(args), env1, tb, fb, None, af, cons([sym("cond-join-ht"), had_t, env], rem), st2)
                else:
                    br = xa_air_l_fresh_blk("or_", st2)
                    nxt2 = head(br)
                    return xa_air_l_eval_cond(head(args), env1, tb, nxt2, None, True, cons(
                        [sym("cond-or-next"), nxt2, tail(args), env1, tb, fb, at, af],
                        cons([sym("cond-join-ht"), had_t, env], rem)
                    ), tail(br))
        elif al_eq(tag, sym("cond-join-hf")):
            had_f = nth(1, fr)
            orig_env = nth(2, fr)
            if al_eq(head(vres), sym("term")):
                if al_truthy(had_f):
                    return xa_air_l_cont([sym("cond-done"), None, None, True, orig_env, orig_env], rem, st)
                else:
                    return xa_air_l_cont(vres, rem, st)
            else:
                return xa_air_l_cont([
                    sym("cond-done"),
                    nth(1, vres),
                    nth(2, vres),
                    (had_f if al_truthy(had_f) else nth(3, vres)),
                    nth(4, vres),
                    orig_env
                ], rem, st)
        elif al_eq(tag, sym("cond-join-ht")):
            had_t = nth(1, fr)
            orig_env = nth(2, fr)
            if al_eq(head(vres), sym("term")):
                if al_truthy(had_t):
                    return xa_air_l_cont([sym("cond-done"), None, True, None, orig_env, orig_env], rem, st)
                else:
                    return xa_air_l_cont(vres, rem, st)
            else:
                return xa_air_l_cont([
                    sym("cond-done"),
                    nth(1, vres),
                    (had_t if al_truthy(had_t) else nth(2, vres)),
                    nth(3, vres),
                    orig_env,
                    nth(5, vres)
                ], rem, st)
        elif al_eq(tag, sym("cond-seq")):
            return xa_air_l_eval_cond_body(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), nth(6, fr), nth(7, fr), rem, st)
        elif al_eq(tag, sym("cond-env-exit")):
            return xa_air_l_cont([sym("cond-done"), None, nth(2, vres), nth(3, vres), nth(1, fr), nth(1, fr)], rem, st)
        elif al_eq(tag, sym("cond-let-rhs")):
            todo = nth(2, fr)
            done = cons(cons(nth(1, fr), nth(1, vres)), nth(3, fr))
            env = nth(5, fr)
            if (todo is None):
                br = xa_air_l_bind_parallel_env_st(reverse(done), env, st)
                return xa_air_l_eval_cond_body(nth(4, fr), head(br), nth(6, fr), nth(7, fr), nth(8, fr), nth(9, fr), env, rem, tail(br))
            else:
                bn = xa_air_l_let_bind_name(head(todo))
                return xa_air_l_eval(nth(1, bn), env, None, 1, cons(
                    [
                        sym("cond-let-rhs"),
                        head(bn),
                        tail(todo),
                        done,
                        nth(4, fr),
                        env,
                        nth(6, fr),
                        nth(7, fr),
                        nth(8, fr),
                        nth(9, fr)
                    ],
                    rem
                ), st)
        elif al_eq(tag, sym("cond-letstar-rhs")):
            todo = nth(2, fr)
            br = xa_air_l_bind_lex(nth(1, fr), nth(1, vres), nth(4, fr), st)
            nenv = head(br)
            st1 = tail(br)
            if (todo is None):
                return xa_air_l_eval_cond_body(nth(3, fr), nenv, nth(5, fr), nth(6, fr), nth(7, fr), nth(8, fr), nth(9, fr), rem, st1)
            else:
                bn = xa_air_l_let_bind_name(head(todo))
                return xa_air_l_eval(nth(1, bn), nenv, None, 1, cons(
                    [
                        sym("cond-letstar-rhs"),
                        head(bn),
                        tail(todo),
                        nth(3, fr),
                        nenv,
                        nth(5, fr),
                        nth(6, fr),
                        nth(7, fr),
                        nth(8, fr),
                        nth(9, fr)
                    ],
                    rem
                ), st1)
        elif al_eq(tag, sym("if-after-test")):
            if al_eq(head(vres), sym("term")):
                return xa_air_l_cont(vres, rem, st)
            else:
                thn_b = nth(1, fr)
                els_b = nth(2, fr)
                thn = nth(3, fr)
                els = nth(4, fr)
                in_tail = nth(6, fr)
                want_mv = nth(7, fr)
                rinfo = nth(1, vres)
                ht = nth(2, vres)
                hf = nth(3, vres)
                tenv = nth(4, vres)
                fenv = nth(5, vres)
                if (al_truthy(ht) and al_truthy(hf)):
                    st1 = xa_air_l_open_blk_mut(thn_b, None, None, st)
                    ar = xa_air_l_apply_refine(thn_b, rinfo, tenv, st1)
                    return xa_air_l_eval(thn, head(ar), in_tail, want_mv, cons([sym("if-after-then"), els_b, els, fenv, rinfo, in_tail, want_mv], rem), tail(ar))
                elif al_truthy(ht):
                    st1 = xa_air_l_open_blk_mut(thn_b, None, None, st)
                    ar = xa_air_l_apply_refine(thn_b, rinfo, tenv, st1)
                    return xa_air_l_eval(thn, head(ar), in_tail, want_mv, rem, tail(ar))
                elif al_truthy(hf):
                    st1 = xa_air_l_open_blk_mut(els_b, None, None, st)
                    ar = xa_air_l_apply_refine(els_b, rinfo, fenv, st1)
                    return xa_air_l_eval(els, head(ar), in_tail, want_mv, rem, tail(ar))
                else:
                    return xa_air_l_cont([sym("term")], rem, st)
        elif al_eq(tag, sym("if-after-then")):
            els_b = nth(1, fr)
            els = nth(2, fr)
            env = nth(3, fr)
            rinfo = nth(4, fr)
            in_tail = nth(5, fr)
            want_mv = nth(6, fr)
            if (al_truthy(in_tail) or al_eq(head(vres), sym("term"))):
                st1 = xa_air_l_open_blk_mut(els_b, None, None, st)
                ar = xa_air_l_apply_refine(els_b, rinfo, env, st1)
                return xa_air_l_eval(els, head(ar), in_tail, want_mv, cons([sym("if-after-else"), None, None, want_mv], rem), tail(ar))
            else:
                brj = xa_air_l_fresh_blk("ifj_", st)
                jblk = head(brj)
                pr = xa_air_l_res_to_vars(vres, want_mv, tail(brj))
                tvs = head(pr)
                st1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, tvs, vres, want_mv, tail(pr)), tail(pr))
                st2 = xa_air_l_open_blk_mut(els_b, None, None, st1)
                ar = xa_air_l_apply_refine(els_b, rinfo, env, st2)
                return xa_air_l_eval(els, head(ar), None, want_mv, cons([sym("if-after-else"), jblk, True, want_mv], rem), tail(ar))
        elif al_eq(tag, sym("if-after-else")):
            jblk = nth(1, fr)
            thn_joined = nth(2, fr)
            want_mv = nth(3, fr)
            if (thn_joined is None):
                return xa_air_l_cont(vres, rem, st)
            elif al_eq(head(vres), sym("term")):
                return xa_air_l_open_join_return(jblk, want_mv, None, rem, st)
            else:
                pr = xa_air_l_res_to_vars(vres, want_mv, st)
                evs = head(pr)
                st1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, evs, vres, want_mv, tail(pr)), tail(pr))
                return xa_air_l_open_join_return(jblk, want_mv, None, rem, st1)
        elif al_eq(tag, sym("cond-after-test")):
            if al_eq(head(vres), sym("term")):
                in_tail = nth(6, fr)
                want_mv = nth(7, fr)
                jblk = nth(8, fr)
                jcnt = nth(9, fr)
                if ((in_tail is None) and (jcnt > 0)):
                    return xa_air_l_open_join_return(jblk, want_mv, None, rem, st)
                else:
                    return xa_air_l_cont(vres, rem, st)
            else:
                thn_b = nth(1, fr)
                els_b = nth(2, fr)
                body = nth(3, fr)
                remcls = nth(4, fr)
                in_tail = nth(6, fr)
                want_mv = nth(7, fr)
                jblk = nth(8, fr)
                jcnt = nth(9, fr)
                rinfo = nth(1, vres)
                ht = nth(2, vres)
                hf = nth(3, vres)
                tenv = nth(4, vres)
                fenv = nth(5, vres)
                if (al_truthy(ht) and al_truthy(hf)):
                    st1 = xa_air_l_open_blk_mut(thn_b, None, None, st)
                    ar = xa_air_l_apply_refine(thn_b, rinfo, tenv, st1)
                    return xa_air_l_eval_seq(body, head(ar), in_tail, want_mv, cons([sym("cond-after-body"), els_b, remcls, fenv, rinfo, in_tail, want_mv, jblk, jcnt], rem), tail(ar))
                elif al_truthy(ht):
                    st1 = xa_air_l_open_blk_mut(thn_b, None, None, st)
                    ar = xa_air_l_apply_refine(thn_b, rinfo, tenv, st1)
                    return xa_air_l_eval_seq(body, head(ar), in_tail, want_mv, cons([sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], rem), tail(ar))
                elif al_truthy(hf):
                    st1 = xa_air_l_open_blk_mut(els_b, None, None, st)
                    ar = xa_air_l_apply_refine(els_b, rinfo, fenv, st1)
                    return xa_air_l_step_cond_clause(remcls, head(ar), in_tail, want_mv, jblk, jcnt, rem, tail(ar))
                else:
                    return xa_air_l_cont([sym("term")], rem, st)
        elif al_eq(tag, sym("cond-after-body")):
            els_b = nth(1, fr)
            remcls = nth(2, fr)
            env = nth(3, fr)
            rinfo = nth(4, fr)
            in_tail = nth(5, fr)
            want_mv = nth(6, fr)
            jblk = nth(7, fr)
            jcnt = nth(8, fr)
            if (al_truthy(in_tail) or al_eq(head(vres), sym("term"))):
                st1 = xa_air_l_open_blk_mut(els_b, None, None, st)
                ar = xa_air_l_apply_refine(els_b, rinfo, env, st1)
                return xa_air_l_step_cond_clause(remcls, head(ar), in_tail, want_mv, jblk, jcnt, rem, tail(ar))
            else:
                pr = xa_air_l_res_to_vars(vres, want_mv, st)
                st1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), vres, want_mv, tail(pr)), tail(pr))
                st2 = xa_air_l_open_blk_mut(els_b, None, None, st1)
                ar = xa_air_l_apply_refine(els_b, rinfo, env, st2)
                return xa_air_l_step_cond_clause(remcls, head(ar), None, want_mv, jblk, al_wrap((jcnt + 1)), rem, tail(ar))
        elif al_eq(tag, sym("cond-1test")):
            remcls = nth(1, fr)
            env = nth(2, fr)
            in_tail = nth(3, fr)
            want_mv = nth(4, fr)
            jblk = nth(5, fr)
            jcnt = nth(6, fr)
            if al_eq(head(vres), sym("term")):
                if ((in_tail is None) and (jcnt > 0)):
                    return xa_air_l_open_join_return(jblk, want_mv, None, rem, st)
                else:
                    return xa_air_l_cont(vres, rem, st)
            else:
                tv = nth(1, vres)
                brh = xa_air_l_fresh_blk("ch1_", st)
                hblk = head(brh)
                brn = xa_air_l_fresh_blk("cn1_", tail(brh))
                nblk = head(brn)
                rc = xa_air_l_emit1("c", "b1", "h.null?", [[sym("var"), tv]], tail(brn))
                st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), nblk, hblk, tail(rc)), tail(rc))
                st2 = xa_air_l_open_blk_mut(hblk, None, None, st1)
                if al_truthy(in_tail):
                    __th_1 = st2
                    __th_2 = xa_air_l_finish_val([sym("ok"), tv], True, want_mv, __th_1)
                    __th_3 = tail(__th_2)
                    __th_4 = xa_air_l_open_blk_mut(nblk, None, None, __th_3)
                    return xa_air_l_step_cond_clause(remcls, env, True, want_mv, jblk, jcnt, rem, __th_4)
                else:
                    pr = xa_air_l_res_to_vars([sym("ok"), tv], want_mv, st2)
                    __th_1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), [sym("ok"), tv], want_mv, tail(pr)), tail(pr))
                    __th_2 = xa_air_l_open_blk_mut(nblk, None, None, __th_1)
                    return xa_air_l_step_cond_clause(remcls, env, None, want_mv, jblk, al_wrap((jcnt + 1)), rem, __th_2)
        elif (al_eq(tag, sym("cond-arm-end")) or
            al_eq(tag, sym("cond-def-end")) or
            al_eq(tag, sym("case-arm-end"))):
            in_tail = (nth(3, fr) if al_eq(tag, sym("cond-arm-end")) else nth(1, fr))
            want_mv = (nth(4, fr) if al_eq(tag, sym("cond-arm-end")) else nth(2, fr))
            jblk = (nth(5, fr) if al_eq(tag, sym("cond-arm-end")) else nth(3, fr))
            jcnt = (nth(6, fr) if al_eq(tag, sym("cond-arm-end")) else nth(4, fr))
            res = (nth(1, fr) if al_eq(tag, sym("cond-arm-end")) else vres)
            if al_eq(head(res), sym("term")):
                if al_num_eq(jcnt, 0):
                    return xa_air_l_cont(res, rem, st)
                else:
                    return xa_air_l_open_join_return(jblk, want_mv, in_tail, rem, st)
            elif al_num_eq(jcnt, 0):
                return xa_air_l_return(res, in_tail, want_mv, rem, st)
            else:
                pr = xa_air_l_res_to_vars(res, want_mv, st)
                st1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), res, want_mv, tail(pr)), tail(pr))
                return xa_air_l_open_join_return(jblk, want_mv, in_tail, rem, st1)
        elif al_eq(tag, sym("case-subj")):
            cls = nth(1, fr)
            env = nth(2, fr)
            in_tail = nth(3, fr)
            want_mv = nth(4, fr)
            subj = nth(1, vres)
            if (cls is None):
                nr = xa_air_l_emit_nil(st)
                return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, rem, tail(nr))
            else:
                plan = xa_air_l_case_plan(cls)
                if (not (plan is None)):
                    return xa_air_l_emit_case_plan(subj, plan, env, in_tail, want_mv, rem, st)
                else:
                    brj = xa_air_l_fresh_blk("csj_", st)
                    return xa_air_l_step_case_clause(cls, subj, env, in_tail, want_mv, head(brj), 0, rem, tail(brj))
        elif al_eq(tag, sym("switch-after-arm")):
            rem_arms = nth(1, fr)
            def_b = nth(2, fr)
            def_body = nth(3, fr)
            env = nth(4, fr)
            in_tail = nth(5, fr)
            want_mv = nth(6, fr)
            jblk = nth(7, fr)
            jcnt = nth(8, fr)
            if (al_truthy(in_tail) or al_eq(head(vres), sym("term"))):
                return xa_air_l_step_sw_arm(rem_arms, def_b, def_body, env, in_tail, want_mv, jblk, jcnt, rem, st)
            else:
                pr = xa_air_l_res_to_vars(vres, want_mv, st)
                st1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), vres, want_mv, tail(pr)), tail(pr))
                return xa_air_l_step_sw_arm(rem_arms, def_b, def_body, env, None, want_mv, jblk, al_wrap((jcnt + 1)), rem, st1)
        elif al_eq(tag, sym("case-after-keys")):
            hit_b = nth(1, fr)
            nxt_b = nth(2, fr)
            body = nth(3, fr)
            remcls = nth(4, fr)
            subj = nth(5, fr)
            env = nth(6, fr)
            in_tail = nth(7, fr)
            want_mv = nth(8, fr)
            jblk = nth(9, fr)
            jcnt = nth(10, fr)
            st1 = xa_air_l_open_blk_mut(hit_b, None, None, st)
            if (body is None):
                nr = xa_air_l_emit_nil(st1)
                return xa_air_l_return([sym("ok"), head(nr)], in_tail, want_mv, cons([sym("case-after-body"), nxt_b, remcls, subj, env, in_tail, want_mv, jblk, jcnt], rem), tail(nr))
            else:
                return xa_air_l_eval_seq(body, env, in_tail, want_mv, cons([sym("case-after-body"), nxt_b, remcls, subj, env, in_tail, want_mv, jblk, jcnt], rem), st1)
        elif al_eq(tag, sym("case-after-body")):
            nxt_b = nth(1, fr)
            remcls = nth(2, fr)
            subj = nth(3, fr)
            env = nth(4, fr)
            in_tail = nth(5, fr)
            want_mv = nth(6, fr)
            jblk = nth(7, fr)
            jcnt = nth(8, fr)
            if (al_truthy(in_tail) or al_eq(head(vres), sym("term"))):
                st1 = xa_air_l_open_blk_mut(nxt_b, None, None, st)
                return xa_air_l_step_case_clause(remcls, subj, env, in_tail, want_mv, jblk, jcnt, rem, st1)
            else:
                pr = xa_air_l_res_to_vars(vres, want_mv, st)
                __th_1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), vres, want_mv, tail(pr)), tail(pr))
                __th_2 = xa_air_l_open_blk_mut(nxt_b, None, None, __th_1)
                return xa_air_l_step_case_clause(remcls, subj, env, None, want_mv, jblk, al_wrap((jcnt + 1)), rem, __th_2)
        elif al_eq(tag, sym("and-next")):
            todo = nth(1, fr)
            env = nth(2, fr)
            in_tail = nth(3, fr)
            want_mv = nth(4, fr)
            jblk = nth(5, fr)
            jcnt = nth(6, fr)
            if al_eq(head(vres), sym("term")):
                if (al_truthy(in_tail) or al_num_eq(jcnt, 0)):
                    return xa_air_l_cont(vres, rem, st)
                else:
                    return xa_air_l_open_join_return(jblk, want_mv, None, rem, st)
            else:
                v = nth(1, vres)
                rc = xa_air_l_emit1("c", "b1", "h.null?", [[sym("var"), v]], st)
                brf = xa_air_l_fresh_blk("af_", tail(rc))
                fblk = head(brf)
                brn = xa_air_l_fresh_blk("an_", tail(brf))
                nblk = head(brn)
                st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), fblk, nblk, tail(brn)), tail(brn))
                st2 = xa_air_l_open_blk_mut(fblk, None, None, st1)
                if al_truthy(in_tail):
                    fr1 = xa_air_l_finish_val([sym("ok"), v], True, want_mv, st2)
                    st3 = xa_air_l_open_blk_mut(nblk, None, None, tail(fr1))
                    if (tail(todo) is None):
                        return xa_air_l_eval(head(todo), env, True, want_mv, rem, st3)
                    else:
                        return xa_air_l_eval(head(todo), env, None, 1, cons([sym("and-next"), tail(todo), env, True, want_mv, jblk, jcnt], rem), st3)
                else:
                    pr = xa_air_l_res_to_vars([sym("ok"), v], want_mv, st2)
                    st3 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), [sym("ok"), v], want_mv, tail(pr)), tail(pr))
                    st4 = xa_air_l_open_blk_mut(nblk, None, None, st3)
                    if (tail(todo) is None):
                        return xa_air_l_eval(head(todo), env, None, want_mv, cons([sym("cond-def-end"), None, want_mv, jblk, al_wrap((jcnt + 1))], rem), st4)
                    else:
                        return xa_air_l_eval(head(todo), env, None, 1, cons([sym("and-next"), tail(todo), env, None, want_mv, jblk, al_wrap((jcnt + 1))], rem), st4)
        elif al_eq(tag, sym("or-next")):
            todo = nth(1, fr)
            env = nth(2, fr)
            in_tail = nth(3, fr)
            want_mv = nth(4, fr)
            jblk = nth(5, fr)
            jcnt = nth(6, fr)
            if al_eq(head(vres), sym("term")):
                if (al_truthy(in_tail) or al_num_eq(jcnt, 0)):
                    return xa_air_l_cont(vres, rem, st)
                else:
                    return xa_air_l_open_join_return(jblk, want_mv, None, rem, st)
            else:
                v = nth(1, vres)
                rc = xa_air_l_emit1("c", "b1", "h.null?", [[sym("var"), v]], st)
                brh = xa_air_l_fresh_blk("oh_", tail(rc))
                hblk = head(brh)
                brn = xa_air_l_fresh_blk("on_", tail(brh))
                nblk = head(brn)
                st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), nblk, hblk, tail(brn)), tail(brn))
                st2 = xa_air_l_open_blk_mut(hblk, None, None, st1)
                if al_truthy(in_tail):
                    fr1 = xa_air_l_finish_val([sym("ok"), v], True, want_mv, st2)
                    st3 = xa_air_l_open_blk_mut(nblk, None, None, tail(fr1))
                    if (tail(todo) is None):
                        return xa_air_l_eval(head(todo), env, True, want_mv, rem, st3)
                    else:
                        return xa_air_l_eval(head(todo), env, None, 1, cons([sym("or-next"), tail(todo), env, True, want_mv, jblk, jcnt], rem), st3)
                else:
                    pr = xa_air_l_res_to_vars([sym("ok"), v], want_mv, st2)
                    st3 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), [sym("ok"), v], want_mv, tail(pr)), tail(pr))
                    st4 = xa_air_l_open_blk_mut(nblk, None, None, st3)
                    if (tail(todo) is None):
                        return xa_air_l_eval(head(todo), env, None, want_mv, cons([sym("cond-def-end"), None, want_mv, jblk, al_wrap((jcnt + 1))], rem), st4)
                    else:
                        return xa_air_l_eval(head(todo), env, None, 1, cons([sym("or-next"), tail(todo), env, None, want_mv, jblk, al_wrap((jcnt + 1))], rem), st4)
        elif al_eq(tag, sym("arena-end")):
            old_ad = nth(1, fr)
            in_tail = nth(2, fr)
            want_mv = nth(3, fr)
            st1 = xa_air_l_st_set_adepth(st, old_ad)
            if al_eq(head(vres), sym("term")):
                return xa_air_l_cont(vres, rem, st1)
            else:
                vs = ([nth(1, vres)] if al_eq(head(vres), sym("ok")) else nth(1, vres))
                nvs = xa_list_len(vs)
                if al_num_eq(nvs, 0):
                    nr = xa_air_l_emit_nil(st1)
                    er = xa_air_l_emit1("ev", "val", "h.arena.exit", [[sym("var"), head(nr)]], tail(nr))
                    return xa_air_l_return([sym("mv"), None], in_tail, want_mv, rem, tail(er))
                else:
                    attrs = ([["catch-result-count", xa_air_l_result_count(vres)]] if (nvs > 1) else None)
                    er = xa_air_l_emit_mv("ev", nvs, "h.arena.exit", xa_air_l_map_vars(vs, None), attrs, st1)
                    return xa_air_l_return(([sym("ok"), head(head(er))] if al_num_eq(nvs, 1) else [sym("mv"), head(er), None, "call"]), in_tail, want_mv, rem, tail(er))
        elif al_eq(tag, sym("catch-end")):
            hblk = nth(1, fr)
            jblk = nth(2, fr)
            bmv = nth(3, fr)
            old_cs = nth(4, fr)
            in_tail = nth(5, fr)
            want_mv = nth(6, fr)
            catch_mkeys = nth(7, fr)
            pre_mvals = nth(8, fr)
            st1 = xa_air_l_st_set_cstack(st, old_cs)
            st2 = (
                st1
                if al_eq(head(vres), sym("term"))
                else (
                    lambda pr:
                        (
                            lambda handler:
                                (
                                    lambda st_ex:
                                        (
                                            lambda vargs:
                                                (
                                                    lambda margs:
                                                        (
                                                            lambda jargs:
                                                                xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), jblk, jargs]], None, None), st_ex)
                                                        )((vargs if (margs is None) else xa_append_fast(vargs, margs)))
                                                )((
                                                        None
                                                        if (catch_mkeys is None)
                                                        else xa_air_l_mut_blk_args_keys(catch_mkeys, xa_air_l_st_mutvals(st_ex), None)
                                                    ))
                                        )(xa_air_l_map_vars(head(pr), None))
                                )(xa_air_l_emit_catch_exit(handler, vres, tail(pr)))
                        )((hblk if (bmv > 1) else None))
                )(xa_air_l_res_to_vars(vres, bmv, st1))
            )
            hvr = xa_air_l_fresh_vals_loop("ch_", bmv, st2, None)
            hpnames = head(hvr)
            hparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(hpnames, None), None)
            st3 = xa_air_l_open_blk(hblk, hparams, ["handler"], tail(hvr))
            hvargs = xa_air_l_map_vars(hpnames, None)
            hmargs = (None if (catch_mkeys is None) else xa_air_l_mut_blk_args_keys(catch_mkeys, pre_mvals, None))
            hjargs = (hvargs if (hmargs is None) else xa_append_fast(hvargs, hmargs))
            st4 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), jblk, hjargs]], None, None), st3)
            st4m = xa_air_l_st_set_mut(st4, catch_mkeys, xa_air_l_st_mutvals(st4), xa_air_l_st_mutid(st4))
            vr = xa_air_l_fresh_vals_loop("cr_", bmv, st4m, None)
            pnames = head(vr)
            jparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(pnames, None), None)
            st5 = xa_air_l_open_blk_mut(jblk, jparams, None, tail(vr))
            return xa_air_l_return((
                [sym("ok"), head(pnames)]
                if al_num_eq(bmv, 1)
                else [sym("mv"), pnames, [["catch-result-handler", hblk]], ["handler", hblk]]
            ), in_tail, want_mv, rem, st5)
        elif al_eq(tag, sym("ret-val-done")):
            cs = xa_air_l_st_cstack(st)
            if (cs is None):
                vs = ([nth(1, vres)] if al_eq(head(vres), sym("ok")) else nth(1, vres))
                if (xa_list_len(vs) > 8):
                    return xa_air_l_cont([sym("err"), "air-lower: h.catch-ret exceeds max 8 return values"], rem, st)
                else:
                    st1 = xa_air_l_close_blk(xa_air_mk_term(
                        "h.catch-ret",
                        xa_air_l_map_vars(vs, None),
                        None,
                        (None if (nth(3, vres) is None) else [["catch-result-count", nth(3, vres)]])
                    ), st)
                    return xa_air_l_cont([sym("term")], rem, st1)
            else:
                cf = head(cs)
                jblk = nth(0, cf)
                catch_ad = nth(1, cf)
                catch_mv = nth(2, cf)
                catch_mkeys = nth(3, cf)
                cur_ad = xa_air_l_st_adepth(st)
                unwind_cnt = al_wrap((cur_ad - catch_ad))
                pr = xa_air_l_res_to_vars(vres, catch_mv, st)
                ur = xa_air_l_unwind_arenas_loop(unwind_cnt, head(pr), tail(pr))
                st1 = xa_air_l_emit_catch_exit(nth(4, cf), vres, tail(ur))
                vargs = xa_air_l_map_vars(head(ur), None)
                margs = (
                    None
                    if (catch_mkeys is None)
                    else xa_air_l_mut_blk_args_keys(catch_mkeys, xa_air_l_st_mutvals(st1), None)
                )
                jargs = (vargs if (margs is None) else xa_append_fast(vargs, margs))
                st2 = xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), jblk, jargs]], None, None), st1)
                return xa_air_l_cont([sym("term")], rem, st2)
        elif al_eq(tag, sym("plain-vec-p")):
            return xa_air_l_emit_plain_vec_p(nth(1, vres), nth(1, fr), nth(2, fr), rem, st)
        elif al_eq(tag, sym("raw-struct-p")):
            return xa_air_l_emit_raw_struct_p(nth(1, vres), nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), rem, st)
        else:
            return xa_air_l_cont([sym("err"), "air-lower: unknown continuation frame"], rem, st)

# Upgrade `(name type)` destination specs into `(name type nil)` block-parameter triples with empty fact lists.
def xa_air_l_params_add_nil_facts(dsts, acc):
    if (dsts is None):
        return reverse(acc)
    else:
        d = head(dsts)
        return xa_air_l_params_add_nil_facts(tail(dsts), cons([nth(0, d), nth(1, d), None], acc))

# Register a basic block's SSA parameters into the function value table (`valtbl`) and definition-order
# list (`valord`).
def xa_air_l_reg_params_vt(params, blk_id, valtbl, valord_rev, vid):
    if (params is None):
        return [valtbl, valord_rev, vid]
    else:
        p = head(params)
        pname = nth(0, p)
        pty = nth(1, p)
        pfacts = nth(2, p)
        return xa_air_l_reg_params_vt(tail(params), blk_id, map_put(valtbl, pname, [vid, pty, pfacts, blk_id, -1, "param"]), cons(pname, valord_rev), al_wrap((vid + 1)))

# Register an instruction's SSA destinations into the function value table and definition-order list.
def xa_air_l_reg_dsts_vt(dsts, op, facts, blk_id, idx, valtbl, valord_rev, vid):
    if (dsts is None):
        return [valtbl, valord_rev, vid]
    else:
        d = head(dsts)
        dname = nth(0, d)
        dty = nth(1, d)
        return xa_air_l_reg_dsts_vt(tail(dsts), op, facts, blk_id, idx, map_put(valtbl, dname, [vid, dty, facts, blk_id, idx, op]), cons(dname, valord_rev), al_wrap((vid + 1)))

# Iterate over a block's instruction vector to populate `valtbl` and `valord`, inlining the common 0-dst and
# 1-dst cases directly without tuple allocation and walking the air-inst spine once for dsts, op and facts.
def xa_air_l_reg_insts_vt(insts, i, n, blk_id, valtbl, valord_rev, vid):
    if (i >= n):
        return [valtbl, valord_rev, vid]
    else:
        ins = al_vec_ref(insts, i)
        ia = (tail(ins) if pairp(ins) else None)
        dsts = (head(ia) if pairp(ia) else None)
        if (dsts is None):
            return xa_air_l_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, valtbl, valord_rev, vid)
        else:
            ib = (tail(ia) if pairp(ia) else None)
            op = (head(ib) if pairp(ib) else None)
            ic = (tail(ib) if pairp(ib) else None)
            id = (tail(ic) if pairp(ic) else None)
            facts = (head(id) if pairp(id) else None)
            if (tail(dsts) is None):
                d = head(dsts)
                dname = head(d)
                return xa_air_l_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, map_put(valtbl, dname, [vid, head(tail(d)), facts, blk_id, i, op]), cons(dname, valord_rev), al_wrap((vid + 1)))
            else:
                st = xa_air_l_reg_dsts_vt(dsts, op, facts, blk_id, i, valtbl, valord_rev, vid)
                return xa_air_l_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, nth(0, st), nth(1, st), nth(2, st))

# Finalize raw lowered blocks into indexed AIR block records, attaching `loop-header` where needed and
# building `valtbl`, `valord`, and `blkidx`.
def xa_air_l_build_blks_loop(raw_blks, blk_id, loophdr, self_tgt, blk_acc, valtbl, valord_rev, vid, blkidx):
    if (raw_blks is None):
        return [reverse(blk_acc), valtbl, reverse(valord_rev), blkidx]
    else:
        rb = head(raw_blks)
        r1 = (tail(rb) if pairp(rb) else None)
        r2 = (tail(r1) if pairp(r1) else None)
        r3 = (tail(r2) if pairp(r2) else None)
        r4 = (tail(r3) if pairp(r3) else None)
        bname = (head(rb) if pairp(rb) else None)
        bparams = (head(r1) if pairp(r1) else None)
        insts_vec = xa_air_list_to_vec((head(r2) if pairp(r2) else None))
        term = (head(r3) if pairp(r3) else None)
        battrs0 = head(r4)
        battrs = (
            cons("loop-header", battrs0)
            if (al_truthy(loophdr) and al_equal(bname, self_tgt))
            else battrs0
        )
        blk = xa_air_mk_blk(blk_id, bname, bparams, insts_vec, term, battrs)
        nblkidx = map_put(blkidx, bname, blk_id)
        inst_n = al_len(insts_vec)
        sti = (
            xa_air_l_reg_insts_vt(insts_vec, 0, inst_n, blk_id, valtbl, valord_rev, vid)
            if (bparams is None)
            else (
                lambda stp:
                    xa_air_l_reg_insts_vt(insts_vec, 0, inst_n, blk_id, head(stp), head(tail(stp)), nth(2, stp))
            )(xa_air_l_reg_params_vt(bparams, blk_id, valtbl, valord_rev, vid))
        )
        return xa_air_l_build_blks_loop(tail(raw_blks), al_wrap((blk_id + 1)), loophdr, self_tgt, cons(blk, blk_acc), nth(0, sti), nth(1, sti), nth(2, sti), nblkidx)

# Populate an identity lexical environment and reserved-name set from a function's SSA parameter specs.
def xa_air_l_seed_param_env(params, env, used):
    if (params is None):
        return cons(env, used)
    else:
        nm = nth(0, head(params))
        return xa_air_l_seed_param_env(tail(params), map_put(env, nm, nm), map_put(used, nm, True))

# Check whether a guard-kind list contains at least one non-nil runtime check.
def xa_air_l_has_nonnil_p(xs):
    if (xs is None):
        return None
    elif (not (head(xs) is None)):
        return True
    else:
        return xa_air_l_has_nonnil_p(tail(xs))

# Emit `h.check` instructions in the entry block for each typed parameter guard, passing checked SSA
# values into `body_0`. A descriptor with no single AIR kind (the `int` union) lowers to the same
# short-circuiting member chain a return guard uses, trapping `type` when no member accepts the value.
def xa_air_l_emit_param_guards_loop(params, pguards, st, arg_acc):
    if (params is None):
        return cons(reverse(arg_acc), st)
    else:
        pnm = nth(0, head(params))
        gk = xa_air_l_gk_expand(head(pguards))
        if (gk is None):
            return xa_air_l_emit_param_guards_loop(tail(params), tail(pguards), st, cons(pnm, arg_acc))
        elif stringp(gk):
            r = xa_air_l_emit1((pnm + "_g"), "val", "h.check", [[sym("imm-kind"), gk], [sym("var"), pnm]], st)
            return xa_air_l_emit_param_guards_loop(tail(params), tail(pguards), tail(r), cons(head(r), arg_acc))
        else:
            r = xa_air_l_emit_one_retguard_nonopt(pnm, gk, st)
            return xa_air_l_emit_param_guards_loop(tail(params), tail(pguards), tail(r), cons(head(r), arg_acc))

# Map original parameter names to post-guard `body_0` SSA parameter names and construct `body_0`'s
# block-parameter specs.
def xa_air_l_bind_body_params_loop(params, bnames, env, bparams_acc):
    if (params is None):
        return cons(env, reverse(bparams_acc))
    else:
        pnm = nth(0, head(params))
        bnm = head(bnames)
        return xa_air_l_bind_body_params_loop(tail(params), tail(bnames), xa_sb_put(pnm, bnm, env), cons([bnm, "val", None], bparams_acc))

# True when some parameter carries an imported `f64` fact (a closed-world elided guard); such a function keeps a
# separate `body_0` self-tail-call header so the loop-carried f64 stays an unboxable block parameter.
def xa_air_l_params_have_facts_p(params):
    if (params is None):
        return None
    elif al_truthy(xa_air_v_in_list_p(["kind", "f64"], nth(2, head(params)))):
        return True
    else:
        return xa_air_l_params_have_facts_p(tail(params))

# Copy each function parameter's imported facts (closed-world elided guards) onto the matching `body_0` parameter.
def xa_air_l_copy_param_facts(bparams, params, acc):
    if (bparams is None):
        return reverse(acc)
    else:
        bp = head(bparams)
        pf = (nth(2, head(params)) if pairp(params) else None)
        return xa_air_l_copy_param_facts(tail(bparams), (tail(params) if pairp(params) else None), cons((bp if (pf is None) else [nth(0, bp), nth(1, bp), pf]), acc))

# Parameter specs with each raw-`f64` position (per `ptys`) retyped `f64` (facts dropped: the value is raw).
def xa_air_l_rcc_param_specs(params, ptys, acc):
    if (params is None):
        return reverse(acc)
    else:
        p = head(params)
        return xa_air_l_rcc_param_specs(tail(params), (tail(ptys) if pairp(ptys) else None), cons(([nth(0, p), "f64", None] if (pairp(ptys) and al_equal(head(ptys), "f64")) else p), acc))

# `body_0` parameter specs under the original `bp_*` names (the bound names differ for raw positions).
def xa_air_l_rcc_bp_specs(bpnames, bspecs, acc):
    if (bpnames is None):
        return reverse(acc)
    else:
        return xa_air_l_rcc_bp_specs(tail(bpnames), (tail(bspecs) if pairp(bspecs) else None), cons([head(bpnames), "val", (nth(2, head(bspecs)) if pairp(bspecs) else None)], acc))

# Names the body binds to `body_0` parameters: a fresh `pb_*` box name for each raw-`f64` position, else the
# parameter itself. Returns `(names . st)`.
def xa_air_l_rcc_box_names(bpnames, ptys, st, acc):
    if (bpnames is None):
        return cons(reverse(acc), st)
    elif (pairp(ptys) and al_equal(head(ptys), "f64")):
        r = xa_air_l_fresh_val("pb_", st)
        return xa_air_l_rcc_box_names(tail(bpnames), tail(ptys), tail(r), cons(head(r), acc))
    else:
        return xa_air_l_rcc_box_names(tail(bpnames), (tail(ptys) if pairp(ptys) else None), st, cons(head(bpnames), acc))

# Box each raw-`f64` `body_0` parameter into its bound name at the top of `body_0` (a known boxed f64).
def xa_air_l_rcc_emit_boxes(bpnames, bxnames, ptys, st):
    if (bpnames is None):
        return st
    elif (pairp(ptys) and al_equal(head(ptys), "f64")):
        return xa_air_l_rcc_emit_boxes(tail(bpnames), tail(bxnames), tail(ptys), xa_air_l_emit_inst(xa_air_mk_inst(
            [[head(bxnames), "val"]],
            "h.f64.box",
            [[sym("var"), head(bpnames)]],
            [["kind", "f64"]],
            None,
            None
        ), st))
    else:
        return xa_air_l_rcc_emit_boxes(tail(bpnames), tail(bxnames), (tail(ptys) if pairp(ptys) else None), st)

# Convert call arguments to a callee's representations: `h.f64.unbox` each raw-`f64` position. Returns
# `(arg-operands . st)`.
def xa_air_l_rcc_conv_args(vnames, ptys, st, acc):
    if (vnames is None):
        return cons(reverse(acc), st)
    elif (pairp(ptys) and al_equal(head(ptys), "f64")):
        r = xa_air_l_emit1("ua", "f64", "h.f64.unbox", [[sym("var"), head(vnames)]], st)
        return xa_air_l_rcc_conv_args(tail(vnames), tail(ptys), tail(r), cons([sym("var"), head(r)], acc))
    else:
        return xa_air_l_rcc_conv_args(tail(vnames), (tail(ptys) if pairp(ptys) else None), st, cons([sym("var"), head(vnames)], acc))

# Return representation of the function being lowered ("f64" for a raw `f64` return, else "val").
def xa_air_l_rcc_cur_rty(st):
    rcc = xa_air_l_rcc_of(xa_air_l_st_fn(st), xa_air_l_st_fnsigs(st))
    if (rcc is None):
        return "val"
    else:
        return tail(rcc)

# Lower one top-level function definition into a complete AIR-H function record, including parameter
# guards, body lowering, and block finalization.
def xa_air_l_lower_def(def_item, st):
    fname = nth(0, def_item)
    params = nth(1, def_item)
    retcnt = nth(2, def_item)
    caps = nth(3, def_item)
    body = nth(4, def_item)
    is_main = nth(5, def_item)
    pguards = nth(6, def_item)
    rguards = nth(7, def_item)
    raw_pnames = nth(9, def_item)
    fbip_pnames = (nth(10, def_item) if (xa_list_len(def_item) > 10) else None)
    kst = (nth(11, def_item) if (xa_list_len(def_item) > 11) else None)
    if (xa_list_len(params) > 1030):
        return cons(xa_air_err(("air-lower: Too many function parameters (max 1030) in " + fname)), st)
    elif (retcnt > 8):
        return cons(xa_air_err("values: more than 8 return values not supported"), st)
    else:
        rcc = xa_air_l_rcc_of(fname, xa_air_l_st_fnsigs(st))
        ptys = (None if (rcc is None) else head(rcc))
        raw_p = xa_air_l_rcc_any_f64_p(ptys)
        eparams = (xa_air_l_rcc_param_specs(params, ptys, None) if al_truthy(raw_p) else params)
        has_pguards = xa_air_l_has_nonnil_p(pguards)
        use_body0 = (
            has_pguards
            if al_truthy(has_pguards)
            else (raw_p if al_truthy(raw_p) else xa_air_l_params_have_facts_p(params))
        )
        self_tgt = ("body_0" if al_truthy(use_body0) else "entry")
        sq = xa_air_l_scan_setq_names(body)
        eu0 = xa_air_l_seed_param_env(params, {}, {})
        used0 = tail(eu0)
        st0 = xa_air_l_st_reset_fn(st, fname, xa_list_len(params), retcnt, used0, caps, rguards, self_tgt, (pguards if al_truthy(has_pguards) else None))
        st0a = xa_air_l_st_set_opts(st0, xa_air_l_st_pureclop(st0), is_main, sq, fname)
        st_ent = xa_air_l_open_blk("entry", eparams, None, st0a)
        prep = (
            (
                lambda eu:
                    cons(nth(0, eu), nth(2, eu))
            )(xa_air_l_seed_param_env_mut(params, raw_pnames, {}, used0, st_ent))
            if (not al_truthy(use_body0))
            else (
                lambda gr:
                    (
                        lambda gvars:
                            (
                                lambda st1:
                                    (
                                        lambda bvr:
                                            (
                                                lambda bpnames:
                                                    (
                                                        lambda bxr:
                                                            (
                                                                lambda st2:
                                                                    (
                                                                        lambda bb:
                                                                            (
                                                                                lambda bspecs:
                                                                                    (
                                                                                        lambda st3:
                                                                                            (
                                                                                                lambda st4:
                                                                                                    cons(nth(0, bb), st4)
                                                                                            )((xa_air_l_rcc_emit_boxes(bpnames, head(bxr), ptys, st3) if al_truthy(raw_p) else st3))
                                                                                    )(xa_air_l_open_blk("body_0", (
                                                                                            xa_air_l_rcc_param_specs(xa_air_l_rcc_bp_specs(bpnames, bspecs, None), ptys, None)
                                                                                            if al_truthy(raw_p)
                                                                                            else bspecs
                                                                                        ), None, nth(2, bb)))
                                                                            )(xa_air_l_copy_param_facts(nth(1, bb), params, None))
                                                                    )(xa_air_l_bind_body_params_mut(raw_pnames, head(bxr), {}, None, st2))
                                                            )(tail(bxr))
                                                    )((
                                                            xa_air_l_rcc_box_names(bpnames, ptys, tail(bvr), None)
                                                            if al_truthy(raw_p)
                                                            else cons(bpnames, tail(bvr))
                                                        ))
                                            )(head(bvr))
                                    )(xa_air_l_fresh_vals_loop("bp_", xa_list_len(params), st1, None))
                            )(xa_air_l_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), "body_0", xa_air_l_map_vars(gvars, None)]], None, None), tail(gr)))
                    )(head(gr))
            )(xa_air_l_emit_param_guards_loop(params, pguards, st_ent, None))
        )
        st_body = (
            tail(prep)
            if ((fbip_pnames is None) and (kst is None))
            else (
                lambda env0:
                    (
                        lambda rm:
                            (
                                lambda mm:
                                    (
                                        lambda km:
                                            (
                                                lambda um:
                                                    xa_air_l_st_set_fbip(tail(prep), [rm, mm, km, um, None])
                                            )((None if (kst is None) else xa_air_l_uniq_param_map(kst, env0, {})))
                                    )((None if (kst is None) else xa_air_l_known_struct_map(kst, env0, {})))
                            )((
                                    None
                                    if (nth(1, fbip_pnames) is None)
                                    else xa_air_l_fbip_bind_map(nth(1, fbip_pnames), env0, {})
                                ))
                    )((
                            None
                            if (nth(0, fbip_pnames) is None)
                            else xa_air_l_fbip_bind_map(nth(0, fbip_pnames), env0, {})
                        ))
            )(head(prep))
        )
        res = xa_air_l_eval_seq(body, head(prep), True, xa_air_l_retcnt_capacity(retcnt), None, st_body)
        vres = head(res)
        st2 = tail(res)
        if al_eq(head(vres), sym("err")):
            return cons(xa_air_err(nth(1, vres)), st2)
        else:
            raw_blks = reverse(xa_air_l_st_fblks(st2))
            bi = xa_air_l_build_blks_loop(raw_blks, 0, xa_air_l_st_loophdr(st2), self_tgt, None, {}, None, 0, {})
            rets = (
                ["f64"]
                if ((not (rcc is None)) and al_equal(tail(rcc), "f64"))
                else xa_air_l_n_vals(xa_air_l_retcnt_capacity(retcnt), None)
            )
            final_caps = (xa_air_l_st_rcaps(st2) if al_truthy(is_main) else caps)
            fn = xa_air_mk_fn(
                fname,
                eparams,
                rets,
                0,
                final_caps,
                xa_air_list_to_vec(nth(0, bi)),
                nth(1, bi),
                nth(2, bi),
                nth(3, bi),
                (["var-results"] if (retcnt < 0) else None)
            )
            return cons(xa_air_ok(fn), st2)

# Lower all top-level module definitions in order, appending any lifted lambda functions and finalized
# module data entries.
def xa_air_l_lower_defs_loop(defs, st, acc):
    if (defs is None):
        lifted = reverse(xa_air_l_st_lifted(st))
        all_fns = xa_append_fast(reverse(acc), lifted)
        return xa_air_ok(cons(all_fns, reverse(xa_air_l_st_datarev(st))))
    else:
        r = xa_air_l_lower_def(head(defs), st)
        fres = head(r)
        st1 = tail(r)
        if al_truthy(xa_air_err_p(fres)):
            return fres
        else:
            return xa_air_l_lower_defs_loop(tail(defs), st1, cons(tail(fres), acc))

# Accumulate the local effect bitmask of one AIR op/terminator (including non-tail call trap bit 32 and
# self-recursion divergence bit 64) and record intra-module callees.
# Read the effect attribute once: `call.rt`/`tailcall.rt` honor an explicit override only when
# `priv-p` is true, matching `xa-air-v-check-op-caps-eff`.
def xa_air_l_op_local_eff(op, args, attrs, fn_name, fn_map, priv_p, acc_eff, callees):
    opstr = str(op)
    info = xa_air_op_info(op)
    op_eff = xa_air_v_op_eff(info)
    ae = (cons(None, 0) if (attrs is None) else xa_air_v_attr_eff_mask(attrs, 0, None))
    attr_eff = tail(ae)
    rg_attr = (None if (attrs is None) else xa_air_v_get_attr(attrs, "ret-guard"))
    rg_trap = (32 if ((not (rg_attr is None)) and (not al_equal(tail(rg_attr), "any"))) else 0)
    if al_truthy(xa_air_v_call_op_p(opstr)):
        cname = xa_air_v_callee_name(args)
        is_nontail = (al_equal(opstr, "call") or al_equal(opstr, "call.u"))
        call_trap = ((32 if al_truthy(is_nontail) else 0) | rg_trap)
        rec_div = (64 if al_equal(cname, fn_name) else 0)
        ch = (None if (cname is None) else xa_sb_has_p(cname, fn_map))
        if (ch is None):
            return cons((((acc_eff | op_eff) | attr_eff) | call_trap), callees)
        else:
            return cons((((acc_eff | attr_eff) | call_trap) | rec_div), cons(cname, callees))
    elif (al_equal(opstr, "call.rt") or al_equal(opstr, "tailcall.rt")):
        call_trap = ((32 if al_equal(opstr, "call.rt") else 0) | rg_trap)
        use_eff = (attr_eff if (al_truthy(priv_p) and al_truthy(head(ae))) else (op_eff | attr_eff))
        return cons(((acc_eff | use_eff) | call_trap), callees)
    elif (al_equal(opstr, "call.clo") or al_equal(opstr, "h.mv.call")):
        return cons((((acc_eff | op_eff) | attr_eff) | 32), callees)
    else:
        return cons((((acc_eff | op_eff) | attr_eff) | rg_trap), callees)

# Scan a block's instruction vector to aggregate local effects and intra-module call targets.
def xa_air_l_scan_insts_eff(insts, i, n, fn_name, fn_map, priv_p, eff, callees):
    if (i >= n):
        return cons(eff, callees)
    else:
        ins = al_vec_ref(insts, i)
        r = xa_air_l_op_local_eff(xa_air_inst_op(ins), xa_air_inst_args(ins), xa_air_inst_attrs(ins), fn_name, fn_map, priv_p, eff, callees)
        return xa_air_l_scan_insts_eff(insts, al_wrap((i + 1)), n, fn_name, fn_map, priv_p, head(r), tail(r))

# Scan all blocks and terminators of a function to collect its local effect bitmask and intra-module callee list.
def xa_air_l_scan_blks_eff(blocks, b, nb, fn_name, fn_map, priv_p, eff, callees):
    if (b >= nb):
        return cons(eff, callees)
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        r1 = xa_air_l_scan_insts_eff(insts, 0, al_len(insts), fn_name, fn_map, priv_p, eff, callees)
        term = xa_air_blk_term(blk)
        r2 = (
            r1
            if (term is None)
            else xa_air_l_op_local_eff(xa_air_term_op(term), xa_air_term_args(term), xa_air_term_attrs(term), fn_name, fn_map, priv_p, head(r1), tail(r1))
        )
        return xa_air_l_scan_blks_eff(blocks, al_wrap((b + 1)), nb, fn_name, fn_map, priv_p, head(r2), tail(r2))

# Extract successor block indices referenced by `blk-ref` and `sw-arm` operands of a block terminator.
def xa_air_l_term_succs(args, blkidx, acc):
    if (args is None):
        return acc
    else:
        a = head(args)
        tag = xa_air_v_op_tag(a)
        if al_eq(tag, sym("blk-ref")):
            b = xa_sb_get_val(xa_air_v_op_arg1(a), blkidx)
            return xa_air_l_term_succs(tail(args), blkidx, (acc if (b is None) else cons(b, acc)))
        elif al_eq(tag, sym("sw-arm")):
            bref = xa_air_v_op_arg2(a)
            if al_eq(xa_air_v_op_tag(bref), sym("blk-ref")):
                b = xa_sb_get_val(xa_air_v_op_arg1(bref), blkidx)
                return xa_air_l_term_succs(tail(args), blkidx, (acc if (b is None) else cons(b, acc)))
            else:
                return xa_air_l_term_succs(tail(args), blkidx, acc)
        else:
            return xa_air_l_term_succs(tail(args), blkidx, acc)

# Extract exceptional CFG successors from `h.catch.enter` instructions in a block.
# It is the only instruction that carries the catch-entry flag used by the opcode table.
def xa_air_l_catch_succs(insts, i, n, blkidx, acc):
    if (i >= n):
        return acc
    else:
        inst = al_vec_ref(insts, i)
        op = xa_air_inst_op(inst)
        if al_equal((op if stringp(op) else str(op)), "h.catch.enter"):
            args = xa_air_inst_args(inst)
            a0 = (head(args) if pairp(args) else None)
            b = (
                xa_sb_get_val(xa_air_v_op_arg1(a0), blkidx)
                if ((not (a0 is None)) and al_eq(xa_air_v_op_tag(a0), sym("blk-ref")))
                else None
            )
            return xa_air_l_catch_succs(insts, al_wrap((i + 1)), n, blkidx, (acc if (b is None) else cons(b, acc)))
        else:
            return xa_air_l_catch_succs(insts, al_wrap((i + 1)), n, blkidx, acc)

# Collect all CFG successor block indices of a block from both `h.catch.enter` handlers and its terminator.
def xa_air_l_blk_succs(blk, blkidx):
    insts = xa_air_blk_insts(blk)
    term = xa_air_blk_term(blk)
    acc0 = xa_air_l_catch_succs(insts, 0, al_len(insts), blkidx, None)
    if (term is None):
        return acc0
    else:
        return xa_air_l_term_succs(xa_air_term_args(term), blkidx, acc0)

# Iterative DFS over a function's CFG detecting any cycle/back-edge (which implies potential divergence).
def xa_air_l_has_back_edge_dfs(stk, vis, on_stk, blocks, blkidx):
    if (stk is None):
        return None
    else:
        top = head(stk)
        b = head(top)
        rem = tail(top)
        if (rem is None):
            return xa_air_l_has_back_edge_dfs(tail(stk), vis, map_del(on_stk, b), blocks, blkidx)
        else:
            s = head(rem)
            nstk = cons(cons(b, tail(rem)), tail(stk))
            if al_truthy(xa_sb_has_p(s, on_stk)):
                return True
            elif (xa_sb_has_p(s, vis) is None):
                return xa_air_l_has_back_edge_dfs(cons(cons(s, xa_air_l_blk_succs(al_vec_ref(blocks, s), blkidx)), nstk), xa_sb_put(s, True, vis), xa_sb_put(s, True, on_stk), blocks, blkidx)
            else:
                return xa_air_l_has_back_edge_dfs(nstk, vis, on_stk, blocks, blkidx)

# Test whether a function's CFG reachable from block 0 contains a loop back-edge.
def xa_air_l_has_back_edge_fast_p(blocks, blkidx):
    s0 = xa_air_l_blk_succs(blocks[0], blkidx)
    if (s0 is None):
        return None
    else:
        return xa_air_l_has_back_edge_dfs([cons(0, s0)], xa_sb_put(0, True, {}), xa_sb_put(0, True, {}), blocks, blkidx)

# Compute `(fn-name local-eff callees)` for one AIR function, adding divergence bit 64 when its CFG has
# a back-edge.
def xa_air_l_fn_local_info(fn, fn_map, priv_p):
    fname = xa_air_fn_name(fn)
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    blkidx = xa_air_fn_blkidx(fn)
    r = xa_air_l_scan_blks_eff(blocks, 0, nb, fname, fn_map, priv_p, 0, None)
    leff0 = head(r)
    loop_div = (0 if ((nb <= 0) or (not al_num_eq((leff0 & 64), 0))) else (64 if al_truthy(xa_air_l_has_back_edge_fast_p(blocks, blkidx)) else 0))
    return [fname, (leff0 | loop_div), tail(r)]

# Index all AIR functions in a module by name for intra-module call lookup during effect analysis.
def xa_air_l_build_fn_map(fns, m):
    if (fns is None):
        return m
    else:
        fn = head(fns)
        return xa_air_l_build_fn_map(tail(fns), xa_sb_put(xa_air_fn_name(fn), fn, m))

# Compute local effect masks and callee lists for every function in the module.
def xa_air_l_collect_local_infos(fns, fn_map, priv_p, info_acc):
    if (fns is None):
        return reverse(info_acc)
    else:
        return xa_air_l_collect_local_infos(tail(fns), fn_map, priv_p, cons(xa_air_l_fn_local_info(head(fns), fn_map, priv_p), info_acc))

# Split per-function local info records into separate `name -> local-eff` and call-graph adjacency maps.
def xa_air_l_build_leff_adj(infos, leff_m, adj_m):
    if (infos is None):
        return cons(leff_m, adj_m)
    else:
        info = head(infos)
        return xa_air_l_build_leff_adj(tail(infos), xa_sb_put(nth(0, info), nth(1, info), leff_m), xa_sb_put(nth(0, info), nth(2, info), adj_m))

# Linear membership test for a string in a callee list (used to detect direct self-recursion cycles).
def xa_air_l_has_str_p(xs: XaAirLStrList, target: str) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), target):
        return True
    else:
        return xa_air_l_has_str_p(tail(xs), target)

# Pop nodes off Tarjan's SCC stack down to the component root and remove them from the on-stack set.
def xa_air_l_tarjan_pop_scc(scc_stk: XaAirLStrList, on_scc: XaAirLStrSet, root: str, scc_acc: XaAirLStrList) -> list[Any]:
    if (scc_stk is None):
        return [scc_acc, None, on_scc]
    else:
        x = head(scc_stk)
        rem_stk = tail(scc_stk)
        on1 = map_del(on_scc, x)
        acc1 = cons(x, scc_acc)
        if al_equal(x, root):
            return [acc1, rem_stk, on1]
        else:
            return xa_air_l_tarjan_pop_scc(rem_stk, on1, root, acc1)

# Bitwise-OR the already-solved effect summaries of all outgoing callees from a node in an SCC.
def xa_air_l_scc_callees_eff(callees: XaAirLStrList, eff_m: XaAirLEffMap, acc: int) -> int:
    if (callees is None):
        return acc
    else:
        e = xa_sb_get_val(head(callees), eff_m)
        return xa_air_l_scc_callees_eff(tail(callees), eff_m, (acc if (e is None) else (acc | e)))

# Compute the combined effect bitmask for an entire strongly connected component from its local effects
# and outgoing callee summaries.
def xa_air_l_scc_compute_eff(nodes, leff_m, adj_m, eff_m, acc):
    if (nodes is None):
        return acc
    else:
        u = head(nodes)
        le = xa_sb_get_val(u, leff_m)
        ah = xa_sb_get(u, adj_m)
        acc1 = (acc if (le is None) else (acc | le))
        acc2 = (acc1 if (ah is None) else xa_air_l_scc_callees_eff(tail(ah), eff_m, acc1))
        return xa_air_l_scc_compute_eff(tail(nodes), leff_m, adj_m, eff_m, acc2)

# Record the solved SCC effect summary for every function belonging to the component.
def xa_air_l_scc_store_eff(nodes, scc_eff, eff_m):
    if (nodes is None):
        return eff_m
    else:
        return xa_air_l_scc_store_eff(tail(nodes), scc_eff, xa_sb_put(head(nodes), scc_eff, eff_m))

# Iterative Tarjan's SCC traversal over the call graph, solving effect summaries bottom-up and marking
# cyclic SCCs with divergence bit 64.
def xa_air_l_tarjan_dfs(dfs_stk, leff_m, adj_m, idx_m, low_m, next_idx, scc_stk, on_scc, eff_m):
    if (dfs_stk is None):
        return [idx_m, low_m, next_idx, scc_stk, on_scc, eff_m]
    else:
        top = head(dfs_stk)
        u = nth(0, top)
        rem = nth(1, top)
        if pairp(rem):
            v = head(rem)
            dfs1 = cons([u, tail(rem)], tail(dfs_stk))
            v_idx = xa_sb_get_val(v, idx_m)
            if (v_idx is None):
                ah = xa_sb_get(v, adj_m)
                vc = (None if (ah is None) else tail(ah))
                return xa_air_l_tarjan_dfs(cons([v, vc], dfs1), leff_m, adj_m, xa_sb_put(v, next_idx, idx_m), xa_sb_put(v, next_idx, low_m), al_wrap((next_idx + 1)), cons(v, scc_stk), xa_sb_put(v, True, on_scc), eff_m)
            elif al_truthy(xa_sb_has_p(v, on_scc)):
                u_low = xa_sb_get_val(u, low_m)
                low1 = (xa_sb_put(u, v_idx, low_m) if (v_idx < u_low) else low_m)
                return xa_air_l_tarjan_dfs(dfs1, leff_m, adj_m, idx_m, low1, next_idx, scc_stk, on_scc, eff_m)
            else:
                return xa_air_l_tarjan_dfs(dfs1, leff_m, adj_m, idx_m, low_m, next_idx, scc_stk, on_scc, eff_m)
        else:
            rem_dfs = tail(dfs_stk)
            u_idx = xa_sb_get_val(u, idx_m)
            u_low = xa_sb_get_val(u, low_m)
            low1 = (
                (
                    lambda p:
                        (
                            lambda p_low:
                                (xa_sb_put(p, u_low, low_m) if (u_low < p_low) else low_m)
                        )(xa_sb_get_val(p, low_m))
                )(nth(0, head(rem_dfs)))
                if pairp(rem_dfs)
                else low_m
            )
            if (not al_num_eq(u_low, u_idx)):
                return xa_air_l_tarjan_dfs(rem_dfs, leff_m, adj_m, idx_m, low1, next_idx, scc_stk, on_scc, eff_m)
            else:
                pr = xa_air_l_tarjan_pop_scc(scc_stk, on_scc, u, None)
                nodes = nth(0, pr)
                scc_stk1 = nth(1, pr)
                on_scc1 = nth(2, pr)
                cyc_p = (
                    True
                    if pairp(tail(nodes))
                    else (
                        lambda ah:
                            (xa_air_l_has_str_p(tail(ah), u) if (not (ah is None)) else None)
                    )(xa_sb_get(u, adj_m))
                )
                base_eff = (64 if al_truthy(cyc_p) else 0)
                scc_eff = xa_air_l_scc_compute_eff(nodes, leff_m, adj_m, eff_m, base_eff)
                eff_m1 = xa_air_l_scc_store_eff(nodes, scc_eff, eff_m)
                return xa_air_l_tarjan_dfs(rem_dfs, leff_m, adj_m, idx_m, low1, next_idx, scc_stk1, on_scc1, eff_m1)

# Drive Tarjan's SCC effect propagation across all unvisited functions in the module.
def xa_air_l_tarjan_outer(infos, leff_m, adj_m, idx_m, low_m, next_idx, scc_stk, on_scc, eff_m):
    if (infos is None):
        return eff_m
    else:
        u = nth(0, head(infos))
        if al_truthy(xa_sb_has_p(u, idx_m)):
            return xa_air_l_tarjan_outer(tail(infos), leff_m, adj_m, idx_m, low_m, next_idx, scc_stk, on_scc, eff_m)
        else:
            ah = xa_sb_get(u, adj_m)
            uc = (None if (ah is None) else tail(ah))
            st = xa_air_l_tarjan_dfs([[u, uc]], leff_m, adj_m, xa_sb_put(u, next_idx, idx_m), xa_sb_put(u, next_idx, low_m), al_wrap((next_idx + 1)), cons(u, scc_stk), xa_sb_put(u, True, on_scc), eff_m)
            return xa_air_l_tarjan_outer(tail(infos), leff_m, adj_m, nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), nth(5, st))

# Rebuild each AIR function record with its converged interprocedural effect summary bitmask.
def xa_air_l_apply_effs(fns, eff_m, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        fname = xa_air_fn_name(fn)
        eff = xa_sb_get_val(fname, eff_m)
        nfn = xa_air_mk_fn(
            fname,
            xa_air_fn_params(fn),
            xa_air_fn_rets(fn),
            eff,
            xa_air_fn_caps(fn),
            xa_air_fn_blocks(fn),
            xa_air_fn_valtbl(fn),
            xa_air_fn_valord(fn),
            xa_air_fn_blkidx(fn),
            xa_air_fn_attrs(fn)
        )
        return xa_air_l_apply_effs(tail(fns), eff_m, cons(nfn, acc))

# Run the call-graph SCC effect summary fixpoint pass with explicit privilege flag (`priv-p`).
def xa_air_l_fix_effects_opts(fns, priv_p):
    fn_map = xa_air_l_build_fn_map(fns, {})
    infos = xa_air_l_collect_local_infos(fns, fn_map, priv_p, None)
    maps = xa_air_l_build_leff_adj(infos, {}, {})
    eff_m = xa_air_l_tarjan_outer(infos, head(maps), tail(maps), {}, {}, 0, None, {}, {})
    return xa_air_l_apply_effs(fns, eff_m, None)

# Run the call-graph SCC effect summary fixpoint pass (unprivileged default) and attach effect masks to all functions.
def xa_air_l_fix_effects(fns):
    return xa_air_l_fix_effects_opts(fns, None)

# Marshal one evaluated Alien `val` argument into its raw C-ABI AIR scalar for `call.ext`.
def xa_air_l_ext_marshal_one(v, ty, st):
    if al_equal(ty, "i64"):
        return xa_air_l_emit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_i64"], [sym("var"), v]], st)
    elif (al_equal(ty, "u64") or al_equal(ty, "c-ptr")):
        return xa_air_l_emit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_u64"], [sym("var"), v]], st)
    elif al_equal(ty, "i32"):
        return xa_air_l_emit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_i32"], [sym("var"), v]], st)
    elif al_equal(ty, "u32"):
        return xa_air_l_emit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_u32"], [sym("var"), v]], st)
    elif al_equal(ty, "f64"):
        return xa_air_l_emit1("fa", "f64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_f64"], [sym("var"), v]], st)
    elif al_equal(ty, "f32"):
        return xa_air_l_emit1("fa", "f32", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_f32"], [sym("var"), v]], st)
    elif al_equal(ty, "bool"):
        return xa_air_l_emit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_bool"], [sym("var"), v]], st)
    elif al_equal(ty, "c-str"):
        return xa_air_l_emit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_cstr_buf"], [sym("var"), v]], st)
    elif al_truthy(xa_ffi_c_fn_ty_p(ty)):
        return xa_air_l_emit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_u64"], [sym("var"), v]], st)
    else:
        return xa_air_l_emit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_i64"], [sym("var"), v]], st)

# Lower a canonical `(__xa_ffi_cb "afn" "names" "sig")` form, behind the Tier-1 gate, to the address of its static C-ABI
# trampoline label (`l.sym.addr`, privileged) boxed as a `c-ptr` value; the label comes from the module callback table.
def xa_air_l_lower_ffi_cb(expr, in_tail, want_mv, kstk, st):
    if (not al_truthy(xa_ffi_cb_canon_p(expr))):
        return xa_air_l_cont([sym("err"), "air-lower: malformed internal ffi-callback form"], kstk, st)
    else:
        cb = xa_ffi_cb_decode(expr)
        lbl = xa_air_l_st_datatbl(st).get(("CB:" + xa_ffi_cb_sig_key(nth(1, cb), nth(2, cb), nth(3, cb))))
        if (not stringp(lbl)):
            return xa_air_l_cont([sym("err"), ("air-lower: ffi-callback trampoline label not registered for " + nth(1, cb))], kstk, st)
        else:
            st0 = xa_air_l_emit_ffi_sb_gate(xa_air_l_st_add_cap(st, 512))
            ra = xa_air_l_emit1("cba", "i64", "l.sym.addr", [[sym("imm-sym"), lbl]], st0)
            rv = xa_air_l_emit1("cbv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_u64_to_val"], [sym("var"), head(ra)]], tail(ra))
            return xa_air_l_return([sym("ok"), head(rv)], in_tail, want_mv, kstk, tail(rv))

# Seed a lowering data table with `"CB:<sig-key>" -> "__alien_cb_<N>_<fn>"` entries from a callback key map.
def xa_air_l_seed_cb_tbl(ks, cb_map, tbl):
    if (ks is None):
        return tbl
    else:
        return xa_air_l_seed_cb_tbl(tail(ks), cb_map, map_put(tbl, ("CB:" + head(ks)), cb_map.get(head(ks))))

# Build the initial lowering data table holding the module's callback labels (empty map when there are none).
def xa_air_l_cb_data_tbl(cb_map):
    if ((cb_map is None) or al_num_eq(al_len(cb_map), 0)):
        return {}
    else:
        return xa_air_l_seed_cb_tbl(map_keys(cb_map), cb_map, {})

# Tail-recursively marshal all evaluated Alien arguments of an `extern-c` call into raw AIR operands, counting `c-str` args.
def xa_air_l_ext_marshal_args(vnames, params, acc, cstr_cnt, st):
    if ((vnames is None) or (params is None)):
        return [reverse(acc), cstr_cnt, st]
    else:
        ty = tail(head(params))
        r = xa_air_l_ext_marshal_one(head(vnames), ty, st)
        nc = (al_wrap((cstr_cnt + 1)) if al_equal(ty, "c-str") else cstr_cnt)
        return xa_air_l_ext_marshal_args(tail(vnames), tail(params), cons([sym("var"), head(r)], acc), nc, tail(r))

# Emit the `call.ext` instruction with raw return type matching `rty` (or 0 dsts for `"void"`).
def xa_air_l_ext_emit_call(rty, cargs, attrs, st):
    if al_equal(rty, "void"):
        return cons(None, xa_air_l_emit_inst(xa_air_mk_inst(None, "call.ext", cargs, None, None, attrs), st))
    elif al_equal(rty, "f64"):
        return xa_air_l_emit1_attrs("er", "f64", "call.ext", cargs, attrs, st)
    elif al_equal(rty, "f32"):
        return xa_air_l_emit1_attrs("er", "f32", "call.ext", cargs, attrs, st)
    else:
        return xa_air_l_emit1_attrs("er", "i64", "call.ext", cargs, attrs, st)

# Emit `cnt` calls to `rt_ffi_cleanup_pop_one` to unwind temporary `c-str` argument buffers after `call.ext`.
def xa_air_l_ext_emit_cleanups(cnt, st):
    if (cnt <= 0):
        return st
    else:
        return xa_air_l_ext_emit_cleanups(al_wrap((cnt - 1)), xa_air_l_emit_0("call.rt", [[sym("imm-sym"), "rt_ffi_cleanup_pop_one"]], st))

# Unmarshal the raw C-ABI return value of `call.ext` back into a tagged Alien `val` (a C `bool` keeps only its
# ABI-defined low byte, so garbage above bit 7 in x0/rax never reads as true).
def xa_air_l_ext_unmarshal_ret(rty, raw_v, st):
    if al_equal(rty, "void"):
        return xa_air_l_emit_nil(st)
    elif al_equal(rty, "i64"):
        return xa_air_l_emit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_i64_to_val"], [sym("var"), raw_v]], st)
    elif (al_equal(rty, "u64") or al_equal(rty, "c-ptr")):
        return xa_air_l_emit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_u64_to_val"], [sym("var"), raw_v]], st)
    elif al_equal(rty, "i32"):
        r1 = xa_air_l_emit1("s1", "i64", "l.shl", [[sym("var"), raw_v], [sym("imm-i"), 32]], st)
        r2 = xa_air_l_emit1("s2", "i64", "l.sar", [[sym("var"), head(r1)], [sym("imm-i"), 32]], tail(r1))
        return xa_air_l_emit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_i64_to_val"], [sym("var"), head(r2)]], tail(r2))
    elif al_equal(rty, "u32"):
        r1 = xa_air_l_emit1("u1", "i64", "l.and", [[sym("var"), raw_v], [sym("imm-i"), 4294967295]], st)
        return xa_air_l_emit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_u64_to_val"], [sym("var"), head(r1)]], tail(r1))
    elif al_equal(rty, "f64"):
        return xa_air_l_emit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_box_f64"], [sym("var"), raw_v]], st)
    elif al_equal(rty, "f32"):
        r1 = xa_air_l_emit1("fd", "f64", "l.cvt.f64.f32", [[sym("var"), raw_v]], st)
        return xa_air_l_emit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_box_f64"], [sym("var"), head(r1)]], tail(r1))
    elif al_equal(rty, "bool"):
        r1 = xa_air_l_emit1("b8", "i64", "l.and", [[sym("var"), raw_v], [sym("imm-i"), 255]], st)
        return xa_air_l_emit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_bool_to_val"], [sym("var"), head(r1)]], tail(r1))
    else:
        return xa_air_l_emit_nil(st)

# Test whether any signature entry in `fn-sigs` represents an `(extern-c ...)` declaration.
def xa_air_l_has_extern_c_sigs_loop(ks, fn_sigs):
    if (ks is None):
        return None
    else:
        sig = xa_sb_get_val(head(ks), fn_sigs)
        if (pairp(sig) and (xa_list_len(sig) > 6) and al_eq(nth(6, sig), sym("extern-c"))):
            return True
        else:
            return xa_air_l_has_extern_c_sigs_loop(tail(ks), fn_sigs)

# Return true when `fn-sigs` contains at least one `(extern-c ...)` declaration.
def xa_air_l_has_extern_c_sigs_p(fn_sigs):
    if (fn_sigs is None):
        return None
    else:
        return xa_air_l_has_extern_c_sigs_loop(map_keys(fn_sigs), fn_sigs)

# Seed `fn-sigs` with `(extern-c ...)` declarations collected on `cmod`.
def xa_air_l_cmod_add_externs(exts, fn_sigs):
    if (exts is None):
        return fn_sigs
    else:
        d = head(exts)
        anm = xa_ffi_ext_alien_name(d)
        csym = xa_ffi_ext_c_sym(d)
        ps = xa_ffi_ext_params(d)
        rty = xa_ffi_ext_ret(d)
        return xa_air_l_cmod_add_externs(tail(exts), xa_sb_put(
            anm,
            [xa_ffi_list_len(ps), 1, 512, None, None, None, sym("extern-c"), csym, ps, rty],
            fn_sigs
        ))

# Lower a module's top-level S-expression forms into an AIR-H module, supporting custom entry name,
# pure-closure flag, and external function signatures.
def xa_air_lower_mod_forms_ext(mod_name, forms0, top_fn_name, pure_clo_verified, ext_sigs):
    mn = (lambda s: (s if stringp(s) else "module"))(xa_air_ident_str(mod_name))
    tfn = ("xa_main" if (top_fn_name is None) else (top_fn_name if (stringp(top_fn_name) and (al_len(top_fn_name) > 0)) else (lambda ts: (ts if stringp(ts) else "xa_main"))(xa_air_ident_str(top_fn_name))))
    if (not al_truthy(xa_air_proper_list_p(forms0))):
        return xa_air_err("air-lower: forms must be a proper list")
    else:
        forms = head(xa_ffi_cb_rewrite_body(forms0))
        cb_map = tail(xa_ffi_collect_callbacks_forms(forms))
        sr = xa_air_l_scan_top_loop(forms, ({} if (ext_sigs is None) else ext_sigs), None, None, tfn)
        if al_truthy(xa_air_err_p(sr)):
            return sr
        else:
            fn_sigs = nth(0, tail(sr))
            defs = nth(1, tail(sr))
            has_ext = al_or(xa_air_l_has_extern_c_sigs_p(fn_sigs), lambda: al_bool((al_len(cb_map) > 0)))
            st0 = xa_air_l_mk_st(fn_sigs, xa_air_l_cb_data_tbl(cb_map), None, 0)
            st0a = xa_air_l_st_set_opts(st0, pure_clo_verified, None, None, tfn)
            lr = xa_air_l_lower_defs_loop(defs, st0a, None)
            if al_truthy(xa_air_err_p(lr)):
                return lr
            else:
                fns0 = head(tail(lr))
                data = tail(tail(lr))
                fns = xa_air_l_fix_effects_opts(fns0, has_ext)
                mattrs = (["target-independent", "privileged"] if al_truthy(has_ext) else ["target-independent"])
                return xa_air_ok(xa_air_mk_mod(mn, data, fns, mattrs))

# Internal wrapper forwarding module-form lowering with no external signatures.
def xa_air_l_lower_mod_forms_opts(mod_name, forms, top_fn_name, pure_clo_verified):
    return xa_air_lower_mod_forms_ext(mod_name, forms, top_fn_name, pure_clo_verified, None)

# Test whether a string appears in a list of strings (used for reserved-name and capability-list checks).
def xa_air_l_cmod_in_str_list_p(s: str, xs: XaAirLStrList) -> bool:
    if (xs is None):
        return None
    elif al_equal(s, head(xs)):
        return True
    else:
        return xa_air_l_cmod_in_str_list_p(s, tail(xs))

# Convert a compiler-module `struct:<name>` type string into its runtime tag symbol name `__struct_<name>`.
def xa_air_l_cmod_tag_sym_name(pt: str) -> str:
    low = string_downcase(pt)
    if ((al_len(low) >= 7) and al_equal(al_sub(low, 0, 7), "struct:")):
        return ("__struct_" + al_sub(low, 7, al_len(low)))
    else:
        return ("__struct_" + low)

# Collapse a function body expression list into a single expression (wrapping multi-form bodies in `progn`).
def xa_air_l_cmod_body_expr(body: list[Any]):
    if (body is None):
        return None
    elif (tail(body) is None):
        return head(body)
    else:
        return cons(sym("progn"), body)

# Tail-recursively parse a non-empty unsigned decimal integer string, returning `nil` on invalid characters.
def xa_air_l_parse_uint_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xa_air_l_parse_uint_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
        else:
            return None

# Parse a non-empty unsigned decimal string into an integer, or `nil` if empty or non-decimal.
def xa_air_l_parse_uint(s):
    if (stringp(s) and (al_len(s) > 0)):
        return xa_air_l_parse_uint_loop(s, 0, al_len(s), 0)
    else:
        return None

# Strip one or more leading `"opt:"` prefixes from a normalized optional runtime type string.
def xa_air_l_strip_opt_pfx(s):
    if (stringp(s) and (al_len(s) >= 5) and al_equal(al_sub(s, 0, 4), "opt:")):
        return xa_air_l_strip_opt_pfx(al_sub(s, 4, al_len(s)))
    else:
        return s

# True when string `s` starts with prefix `p` and carries at least one byte after it.
def xa_air_l_vn_pfx_p(s, p):
    return (al_bool((al_len(s) > al_len(p))) and al_equal(al_sub(s, 0, al_len(p)), p))

# Pair a length-indexed descriptor's AIR kind with the fixed length parsed from its `<N>` suffix, or nil
# when the suffix is not a decimal count.
def xa_air_l_vn_mk(kind, ns):
    n = xa_air_l_parse_uint(ns)
    if (n is None):
        return None
    else:
        return cons(kind, n)

# Split a Wave-T9B length-indexed vector descriptor (`"vecn:4"`, `"f64vn:16"`, `"i64vn:15"`, `"f32vn:8"`,
# `"i32vn:4"`, `"u8vn:16"`) into `(air-kind . N)`; nil for every other normalized type code. `"vecn:<N>"` is a
# plain boxed vector (subtag 104) of exactly `N` elements, exactly the shape `"tup:<N>"` already describes.
def xa_air_l_vn_spec(pt):
    if (not stringp(pt)):
        return None
    elif al_truthy(xa_air_l_vn_pfx_p(pt, "vecn:")):
        return xa_air_l_vn_mk("vec", al_sub(pt, 5, al_len(pt)))
    elif al_truthy(xa_air_l_vn_pfx_p(pt, "f64vn:")):
        return xa_air_l_vn_mk("f64-vec", al_sub(pt, 6, al_len(pt)))
    elif al_truthy(xa_air_l_vn_pfx_p(pt, "i64vn:")):
        return xa_air_l_vn_mk("i64-vec", al_sub(pt, 6, al_len(pt)))
    elif al_truthy(xa_air_l_vn_pfx_p(pt, "f32vn:")):
        return xa_air_l_vn_mk("f32-vec", al_sub(pt, 6, al_len(pt)))
    elif al_truthy(xa_air_l_vn_pfx_p(pt, "i32vn:")):
        return xa_air_l_vn_mk("i32-vec", al_sub(pt, 6, al_len(pt)))
    elif al_truthy(xa_air_l_vn_pfx_p(pt, "u8vn:")):
        return xa_air_l_vn_mk("u8-vec", al_sub(pt, 5, al_len(pt)))
    else:
        return None

# True for a typed (non plain-vector) length-indexed guard descriptor `(tvec <air-kind> N)`.
def xa_air_l_gk_tvec_p(gk):
    return (pairp(gk) and al_eq(head(gk), sym("tvec")))

# Synthesize an inline primitive predicate expression for the inner type of an `"opt:<inner>"` guard.
def xa_air_l_cmod_prim_guard_expr(var_sym, pt):
    if al_equal(pt, "i64"):
        return [sym("__xa_fixp"), var_sym]
    elif (al_equal(pt, "int") or al_equal(pt, "integer")):
        return [sym("and"), [sym("__xa_b_numberp"), var_sym], [sym("__xa_b_not"), [sym("__xa_b_f64p"), var_sym]]]
    elif (al_equal(pt, "num") or al_equal(pt, "number")):
        return [sym("or"), [sym("__xa_b_numberp"), var_sym], [sym("__xa_b_f64p"), var_sym]]
    elif al_equal(pt, "f64"):
        return [sym("__xa_b_f64p"), var_sym]
    elif al_equal(pt, "str"):
        return [sym("__xa_b_stringp"), var_sym]
    elif al_equal(pt, "sym"):
        return [sym("__xa_b_symbolp"), var_sym]
    elif al_equal(pt, "pair"):
        return [sym("__xa_b_pairp"), var_sym]
    elif al_equal(pt, "list"):
        return [sym("or"), [sym("__xa_b_null"), var_sym], [sym("__xa_b_pairp"), var_sym]]
    elif al_equal(pt, "fn"):
        return [sym("__xa_b_functionp"), var_sym]
    elif al_equal(pt, "vec"):
        return [sym("__xa_b_vecp"), var_sym]
    elif al_equal(pt, "map"):
        return [sym("__xa_b_mapp"), var_sym]
    elif al_equal(pt, "slice"):
        return [sym("__xa_b_slicep"), var_sym]
    elif al_equal(pt, "strbuf"):
        return [sym("__xa_b_strbufp"), var_sym]
    elif al_equal(pt, "pid"):
        return [sym("__xa_b_pidp"), var_sym]
    elif al_equal(pt, "future"):
        return [sym("__xa_b_futurep"), var_sym]
    elif al_equal(pt, "i64-vec"):
        return [sym("__xa_b_i64-vecp"), var_sym]
    elif al_equal(pt, "f64-vec"):
        return [sym("__xa_b_f64-vecp"), var_sym]
    elif al_equal(pt, "f32-vec"):
        return [sym("__xa_b_f32-vecp"), var_sym]
    elif al_equal(pt, "i32-vec"):
        return [sym("__xa_b_i32-vecp"), var_sym]
    elif al_equal(pt, "u8-vec"):
        return [sym("__xa_b_u8-vecp"), var_sym]
    else:
        return None

# Synthesize a source-level runtime guard expression for non-optional complex types (`pvec`, `tup:<N>`,
# the Wave-T9B length-indexed vector descriptors, boxed/raw structs, and ADTs). `future` and `strbuf` use
# scalar `h.check`, preserving the entry binding's ownership facts.
def xa_air_l_cmod_struct_guard_nonopt(var_sym, pt, cmod):
    if (not stringp(pt)):
        return None
    elif (not (xa_air_l_vn_spec(pt) is None)):
        sp = xa_air_l_vn_spec(pt)
        if al_equal(head(sp), "vec"):
            return [
                sym("and"),
                [sym("__xa_plain_vec_p"), var_sym],
                [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), var_sym], tail(sp)]
            ]
        else:
            return [
                sym("and"),
                xa_air_l_cmod_prim_guard_expr(var_sym, head(sp)),
                [sym("__xa_b_fx="), [sym("__xa_b_len"), var_sym], tail(sp)]
            ]
    elif ((al_len(pt) >= 5) and al_equal(al_sub(pt, 0, 4), "tup:")):
        n = xa_air_l_parse_uint(al_sub(pt, 4, al_len(pt)))
        if (n is None):
            return None
        else:
            return [
                sym("and"),
                [sym("__xa_plain_vec_p"), var_sym],
                [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), var_sym], n]
            ]
    elif al_equal(pt, "pvec"):
        return [
            sym("and"),
            [sym("__xa_plain_vec_p"), var_sym],
            [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), var_sym], 5],
            [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), var_sym, 0], [sym("quote"), sym("__pvec")]],
            [
                sym("let"),
                [
                    [sym("__air_pcnt"), [sym("__xa_b_vec-ref"), var_sym, 1]],
                    [sym("__air_pshf"), [sym("__xa_b_vec-ref"), var_sym, 2]],
                    [sym("__air_proot"), [sym("__xa_b_vec-ref"), var_sym, 3]],
                    [sym("__air_ptail"), [sym("__xa_b_vec-ref"), var_sym, 4]]
                ],
                [
                    sym("and"),
                    [sym("__xa_b_numberp"), sym("__air_pcnt")],
                    [sym("__xa_b_>="), sym("__air_pcnt"), 0],
                    [sym("__xa_b_<="), sym("__air_pcnt"), 1152921504606846975],
                    [sym("__xa_b_numberp"), sym("__air_pshf")],
                    [sym("__xa_b_>="), sym("__air_pshf"), 5],
                    [sym("__xa_b_<="), sym("__air_pshf"), 60],
                    [
                        sym("if"),
                        [sym("__xa_b_fx="), sym("__air_pshf"), 60],
                        True,
                        [
                            sym("__xa_b_fx="),
                            [sym("__xa_b_fxand"), [sym("__xa_b_fxshr"), 37191016277640224, sym("__air_pshf")], 1],
                            1
                        ]
                    ],
                    [sym("__xa_b_vecp"), sym("__air_ptail")],
                    [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), sym("__air_ptail")], 32],
                    [
                        sym("or"),
                        [sym("__xa_b_null"), sym("__air_proot")],
                        [
                            sym("and"),
                            [sym("__xa_b_vecp"), sym("__air_proot")],
                            [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), sym("__air_proot")], 32]
                        ]
                    ]
                ]
            ]
        ]
    else:
        nf = xa_typ_struct_nf(pt, cmod)
        if numberp(nf):
            tsym = string_to_symbol(xa_air_l_cmod_tag_sym_name(pt))
            if (al_truthy(xa_typ_struct_all_f64_p(pt, cmod)) and (nf >= 1)):
                return [sym("__xa_raw_f64_struct_p"), var_sym, nf, [sym("quote"), tsym]]
            elif (al_truthy(xa_typ_struct_all_i64_p(pt, cmod)) and (nf >= 1)):
                return [sym("__xa_raw_i64_struct_p"), var_sym, nf, [sym("quote"), tsym]]
            else:
                return [
                    sym("and"),
                    [sym("__xa_plain_vec_p"), var_sym],
                    [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), var_sym], (nf + 1)],
                    [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), var_sym, 0], [sym("quote"), tsym]]
                ]
        elif ((not (xa_typ_data_rec(pt, cmod) is None)) or
            ((al_len(pt) >= 4) and al_equal(al_sub(pt, 0, 4), "adt:"))):
            dpt = (
                ("data:" + al_sub(pt, 4, al_len(pt)))
                if ((al_len(pt) >= 4) and al_equal(al_sub(pt, 0, 4), "adt:"))
                else pt
            )
            drec = xa_typ_data_rec(dpt, cmod)
            if (drec is None):
                return None
            else:
                base = head(drec)
                nvars = xa_list_len(nth(1, drec))
                return [
                    sym("and"),
                    [sym("__xa_plain_vec_p"), var_sym],
                    [sym("__xa_b_fx>="), [sym("__xa_b_vec-len"), var_sym], 1],
                    [
                        sym("let"),
                        [[sym("__air_tag"), [sym("__xa_b_vec-ref"), var_sym, 0]]],
                        [
                            sym("or"),
                            [
                                sym("and"),
                                [sym("__xa_fixp"), sym("__air_tag")],
                                [sym("__xa_b_fx>="), sym("__air_tag"), base],
                                [sym("__xa_b_fx<"), sym("__air_tag"), (base + nvars)]
                            ],
                            [
                                sym("and"),
                                [sym("__xa_b_numberp"), sym("__air_tag")],
                                [sym("__xa_b_>="), sym("__air_tag"), base],
                                [sym("__xa_b_<"), sym("__air_tag"), (base + nvars)]
                            ]
                        ]
                    ]
                ]
        else:
            return None

# True for a normalized union type `(cons 'or members)`: a value satisfying any member satisfies the union.
def xa_air_l_ty_or_p(pt):
    return (pairp(pt) and al_eq(head(pt), sym("or")))

# True for a normalized nullable type `(cons 'opt inner)`.
def xa_air_l_ty_opt_p(pt):
    return (pairp(pt) and al_eq(head(pt), sym("opt")))

# Inner type of a normalized nullable type, accepting both the dotted `(cons 'opt inner)` spelling and the
# `(list 'opt inner)` one.
def xa_air_l_ty_opt_inner(pt):
    d = tail(pt)
    if (not pairp(d)):
        return d
    elif (al_eq(head(d), sym("or")) or al_eq(head(d), sym("opt"))):
        return d
    elif (tail(d) is None):
        return head(d)
    else:
        return d

# Worklist flattening of a normalized union or nullable type into `(nullable . member-types)`: nested
# `(or ...)` members collapse into one list and every `(opt ...)` or `"opt:<inner>"` member contributes a
# single `nil` short-circuit, so one guard chain covers the whole type.
def xa_air_l_ty_flatten_loop(stk, nullable, acc):
    if (stk is None):
        return cons(nullable, reverse(acc))
    elif al_truthy(xa_air_l_ty_or_p(head(stk))):
        ms = tail(head(stk))
        if al_truthy(xa_air_proper_list_p(ms)):
            return xa_air_l_ty_flatten_loop(xa_append_fast(ms, tail(stk)), nullable, acc)
        else:
            return xa_air_l_ty_flatten_loop(tail(stk), nullable, cons(0, acc))
    elif al_truthy(xa_air_l_ty_opt_p(head(stk))):
        return xa_air_l_ty_flatten_loop(cons(xa_air_l_ty_opt_inner(head(stk)), tail(stk)), True, acc)
    elif (stringp(head(stk)) and (al_len(head(stk)) >= 5) and al_equal(al_sub(head(stk), 0, 4), "opt:")):
        return xa_air_l_ty_flatten_loop(cons(xa_air_l_strip_opt_pfx(head(stk)), tail(stk)), True, acc)
    else:
        return xa_air_l_ty_flatten_loop(tail(stk), nullable, cons(head(stk), acc))

# Flatten a normalized union or nullable type into `(nullable . member-types)`.
def xa_air_l_ty_flatten(pt):
    return xa_air_l_ty_flatten_loop([pt], None, None)

# Source-level guard expression for one flattened union member: `1` is a fixnum, a primitive type its own
# predicate (a `!T` unique annotation guards as its base type), and anything else its struct, ADT, `pvec` or
# tuple shape check (nil when it has no guard).
def xa_air_l_cmod_member_guard_expr(var_sym, m, cmod):
    if al_equal(m, 1):
        return [sym("__xa_fixp"), var_sym]
    elif (not stringp(m)):
        return None
    else:
        b = (al_sub(m, 1, al_len(m)) if ((al_len(m) > 1) and al_num_eq(al_at(m, 0), 33)) else m)
        return al_or(
            xa_air_l_cmod_prim_guard_expr(var_sym, b),
            lambda: xa_air_l_cmod_struct_guard_nonopt(var_sym, b, cmod)
        )

# Guard expressions of all union members in order, or nil as soon as one member has no synthesizable guard:
# an unguardable member makes the union unconstrained, so no guard may be emitted for it at all.
def xa_air_l_cmod_or_guard_loop(var_sym, ms, cmod, acc):
    if (ms is None):
        return reverse(acc)
    else:
        g = xa_air_l_cmod_member_guard_expr(var_sym, head(ms), cmod)
        if (g is None):
            return None
        else:
            return xa_air_l_cmod_or_guard_loop(var_sym, tail(ms), cmod, cons(g, acc))

# Synthesize a source-level runtime guard expression for a normalized string type code (`opt:<inner>`,
# `tup:<N>`, `pvec`, struct or ADT).
def xa_air_l_cmod_str_guard_expr(var_sym, pt, cmod):
    if ((al_len(pt) >= 5) and al_equal(al_sub(pt, 0, 4), "opt:")):
        inner = xa_air_l_strip_opt_pfx(pt)
        ig = al_or(
            xa_air_l_cmod_prim_guard_expr(var_sym, inner),
            lambda: xa_air_l_cmod_struct_guard_nonopt(var_sym, inner, cmod)
        )
        if (ig is None):
            return None
        else:
            return [sym("or"), [sym("__xa_b_null"), var_sym], ig]
    else:
        return xa_air_l_cmod_struct_guard_nonopt(var_sym, pt, cmod)

# Synthesize a source-level runtime guard expression validating a struct, ADT, `pvec`, `future`,
# `tup:<N>`, `opt:<inner>`, `(or ...)` union, or `(opt ...)` nullable value.
def xa_air_l_cmod_struct_guard_expr(var_sym, pt, cmod):
    if stringp(pt):
        return xa_air_l_cmod_str_guard_expr(var_sym, pt, cmod)
    elif (al_truthy(xa_air_l_ty_or_p(pt)) or al_truthy(xa_air_l_ty_opt_p(pt))):
        fl = xa_air_l_ty_flatten(pt)
        gs = xa_air_l_cmod_or_guard_loop(var_sym, tail(fl), cmod, None)
        if (gs is None):
            return None
        elif (head(fl) is None):
            if (tail(gs) is None):
                return head(gs)
            else:
                return cons(sym("or"), gs)
        else:
            return cons(sym("or"), cons([sym("__xa_b_null"), var_sym], gs))
    else:
        return None

# Wrap a compiler-module function body in a `let` checking its struct/ADT return guard before returning.
def xa_air_l_cmod_wrap_ret_guard(body, rtype, cmod):
    g = xa_air_l_cmod_struct_guard_expr(sym("__air_ret"), rtype, cmod)
    if (g is None):
        return body
    else:
        return [
            [
                sym("let"),
                [[sym("__air_ret"), xa_air_l_cmod_body_expr(body)]],
                [sym("if"), g, sym("__air_ret"), [sym("__xa_b_error"), "Runtime type error\n"]]
            ]
        ]

# Check whether any parameter in a compiler-module function signature requires a synthesized struct/ADT/union
# runtime guard.
def xa_air_l_cmod_has_struct_param_p(ptypes, cmod):
    if (ptypes is None):
        return None
    else:
        pt = head(ptypes)
        if (not (xa_air_l_cmod_struct_guard_expr(sym("p"), pt, cmod) is None)):
            return True
        else:
            return xa_air_l_cmod_has_struct_param_p(tail(ptypes), cmod)

# Zip parameter symbols with their declared types in reverse order for inside-out guard wrapping.
def xa_air_l_cmod_rev_param_types(params: list[Any], ptypes: list[Any], pacc: list[Any], tacc: list[Any]) -> tuple[list[Any], list[Any]]:
    if (params is None):
        return cons(pacc, tacc)
    else:
        pt = (head(ptypes) if pairp(ptypes) else 0)
        npt = (tail(ptypes) if pairp(ptypes) else None)
        return xa_air_l_cmod_rev_param_types(tail(params), npt, cons(head(params), pacc), cons(pt, tacc))

# Wrap a function body in nested `if` runtime struct/ADT parameter guards preserving left-to-right check order.
def xa_air_l_cmod_wrap_param_guards_rev(rparams: list[Any], rptypes: list[Any], body: list[Any], cmod) -> list[Any]:
    if ((rparams is None) or (rptypes is None)):
        return body
    else:
        p = head(rparams)
        pt = head(rptypes)
        g = xa_air_l_cmod_struct_guard_expr(p, pt, cmod)
        nbody = (
            body
            if (g is None)
            else [[sym("if"), g, xa_air_l_cmod_body_expr(body), [sym("__xa_b_error"), "Runtime type error\n"]]]
        )
        return xa_air_l_cmod_wrap_param_guards_rev(tail(rparams), tail(rptypes), nbody, cmod)

# The struct/ADT guards are emitted as source calls to `__xa_b_*` aliases and special forms (and bind
# `__air_ret`/`__air_tag`). A user parameter with one of these names would capture them, so such params
# are alpha-renamed first.
def xa_air_l_cmod_guard_reserved_names() -> XaAirLStrList:
    return [
        "__xa_b_vecp",
        "__xa_b_vec-len",
        "__xa_b_vec-ref",
        "__xa_b_eq",
        "__xa_b_fx=",
        "__xa_b_fx>=",
        "__xa_b_fx<",
        "__xa_fixp",
        "__xa_b_numberp",
        "__xa_b_>=",
        "__xa_b_<",
        "__xa_b_<=",
        "__xa_b_fxand",
        "__xa_b_fxshr",
        "__xa_b_null",
        "__xa_b_f64p",
        "__xa_b_stringp",
        "__xa_b_symbolp",
        "__xa_b_pairp",
        "__xa_b_not",
        "__xa_b_functionp",
        "__xa_b_mapp",
        "__xa_b_slicep",
        "__xa_b_strbufp",
        "__xa_b_pidp",
        "__xa_b_futurep",
        "__xa_b_i64-vecp",
        "__xa_b_f64-vecp",
        "__xa_b_f32-vecp",
        "__xa_b_i32-vecp",
        "__xa_b_u8-vecp",
        "__xa_b_len",
        "__xa_b_error",
        "and",
        "or",
        "if",
        "let",
        "quote",
        "__air_ret",
        "__air_tag",
        "__air_pcnt",
        "__air_pshf",
        "__air_proot",
        "__air_ptail",
        "__xa_plain_vec_p",
        "__xa_raw_f64_struct_p",
        "__xa_raw_i64_struct_p"
    ]

# Check whether any parameter name collides with the builtins/temporaries referenced by synthesized
# struct/ADT guards.
def xa_air_l_cmod_any_reserved_param_p(params: list[Any]) -> bool:
    if (params is None):
        return None
    elif (symbolp(head(params)) and
        al_truthy(xa_air_l_cmod_in_str_list_p(str(head(params)), xa_air_l_cmod_guard_reserved_names()))):
        return True
    else:
        return xa_air_l_cmod_any_reserved_param_p(tail(params))

# Generate fresh `__xa_gp<idx>` alpha-renamed parameter symbols so guard expressions cannot be shadowed
# by user parameters.
def xa_air_l_cmod_guard_fresh_params(params: list[Any], idx: int, acc: XaAirLSymList) -> XaAirLSymList:
    if (params is None):
        return reverse(acc)
    else:
        return xa_air_l_cmod_guard_fresh_params(tail(params), (idx + 1), cons(string_to_symbol(("__xa_gp" + str(idx))), acc))

# Recognize a genuine pre-`-O2` generated `__xa_raw_i64_ref` field accessor (whose i64 result can be a bignum,
# skipping a fixnum-only return guard).
def xa_air_l_cmod_raw_i64_ref_p(fname: str, body: list[Any], cmod) -> bool:
    tt = xa_cmod_typtbl(cmod)
    st = (None if (tt is None) else head(tail(tt)))
    return xa_typ_stypes_has_ri64_ref_p(fname, body, st)

# Recognize a genuine pre-`-O2` generated raw-i64-struct constructor or single-field `vec-set` updater whose `i64`
# parameters accept bignums within 64-bit range.
def xa_air_l_cmod_raw_i64_ctor_p(fname: str, rtype, body, cmod):
    if (xa_typ_struct_all_i64_p(rtype, cmod) is None):
        return None
    else:
        tt = xa_cmod_typtbl(cmod)
        st = (None if (tt is None) else head(tail(tt)))
        return xa_typ_stypes_has_ri64_ctor_p(fname, body, st)

# Map a compiler-module type code (`1` -> `i64`, primitive type string) to a scalar AIR guard name,
# excluding `any`/`bool`/struct/ADT/`pvec`/`tup:`/`opt:`/length-indexed types (`future` uses scalar `h.check`).
def xa_air_l_cmod_type_sym_name(tc, allowbig):
    if (al_truthy(allowbig) and al_equal(tc, 1)):
        return None
    elif ((tc is None) or al_equal(tc, 0) or al_equal(tc, "bool") or al_equal(tc, "pvec")):
        return None
    elif al_equal(tc, 1):
        return "i64"
    elif (not (xa_air_l_vn_spec(tc) is None)):
        return None
    elif stringp(tc):
        if (((al_len(tc) >= 7) and al_equal(al_sub(tc, 0, 7), "struct:")) or
            ((al_len(tc) >= 4) and al_equal(al_sub(tc, 0, 4), "adt:")) or
            ((al_len(tc) >= 5) and al_equal(al_sub(tc, 0, 4), "tup:")) or
            ((al_len(tc) >= 5) and al_equal(al_sub(tc, 0, 4), "opt:"))):
            return None
        else:
            return tc
    else:
        return None

# Map a type string (stripping any leading `!`) to its canonical AIR guard kind.
def xa_air_l_cmod_guard_kind_str(s):
    if ((al_len(s) > 1) and al_num_eq(al_at(s, 0), 33)):
        return xa_air_l_guard_kind_sym(al_sub(s, 1, al_len(s)))
    else:
        return xa_air_l_guard_kind_sym(s)

# Validate compiler-module function parameters and pair each name with its scalar AIR guard kind.
def xa_air_l_cmod_collect_params(ps, ptypes, allowbig, seen, raws_rev):
    if (ps is None):
        return xa_air_ok(cons(reverse(raws_rev), seen))
    else:
        p = head(ps)
        if (not symbolp(p)):
            return xa_air_err("air-lower: malformed parameter")
        else:
            nm = xa_air_l_var_sym_str(p)
            if (nm is None):
                return xa_air_err("air-lower: invalid parameter name")
            elif al_truthy(xa_sb_has_p(nm, seen)):
                return xa_air_err(("air-lower: duplicate parameter " + nm))
            else:
                pt = (head(ptypes) if pairp(ptypes) else 0)
                npt = (tail(ptypes) if pairp(ptypes) else None)
                ts = xa_air_l_cmod_type_sym_name(pt, allowbig)
                gk = (None if (ts is None) else xa_air_l_cmod_guard_kind_str(ts))
                return xa_air_l_cmod_collect_params(tail(ps), npt, allowbig, xa_sb_put(nm, True, seen), cons(cons(nm, gk), raws_rev))

# Convert a compiler-module function's list of declared capability strings into an AIR capability bitmask.
def xa_air_l_cmod_caps_mask(dcaps, mask):
    if (dcaps is None):
        return xa_air_ok(mask)
    else:
        raw = head(dcaps)
        low = string_downcase(raw)
        bit = xa_air_cap_bit(low)
        if al_equal(low, "pure"):
            return xa_air_err("air-lower: !pure is removed; functions are pure by default")
        elif al_num_eq(bit, 0):
            return xa_air_err(("air-lower: unknown capability !" + raw))
        else:
            return xa_air_l_cmod_caps_mask(tail(dcaps), (mask | bit))

# Build a non-optional structured return-guard descriptor for structs, `pvec`, `future`, `tup:<N>`, the
# Wave-T9B length-indexed vector descriptors, or ADTs.
def xa_air_l_cmod_struct_ret_guard_nonopt(pt, cmod):
    if (not stringp(pt)):
        return None
    elif al_equal(pt, "pvec"):
        return [sym("pvec")]
    elif al_equal(pt, "future"):
        return "future"
    elif (not (xa_air_l_vn_spec(pt) is None)):
        sp = xa_air_l_vn_spec(pt)
        if al_equal(head(sp), "vec"):
            return [sym("tup"), tail(sp)]
        else:
            return [sym("tvec"), head(sp), tail(sp)]
    elif ((al_len(pt) >= 5) and al_equal(al_sub(pt, 0, 4), "tup:")):
        n = xa_air_l_parse_uint(al_sub(pt, 4, al_len(pt)))
        if (n is None):
            return None
        else:
            return [sym("tup"), n]
    else:
        nf = xa_typ_struct_nf(pt, cmod)
        if numberp(nf):
            tsym = xa_air_l_cmod_tag_sym_name(pt)
            if (al_truthy(xa_typ_struct_all_f64_p(pt, cmod)) and (nf >= 1)):
                return [sym("raw-f64-struct"), nf, tsym]
            elif (al_truthy(xa_typ_struct_all_i64_p(pt, cmod)) and (nf >= 1)):
                return [sym("raw-i64-struct"), nf, tsym]
            else:
                return [sym("struct"), nf, tsym]
        elif ((not (xa_typ_data_rec(pt, cmod) is None)) or
            ((al_len(pt) >= 4) and al_equal(al_sub(pt, 0, 4), "adt:"))):
            dpt = (
                ("data:" + al_sub(pt, 4, al_len(pt)))
                if ((al_len(pt) >= 4) and al_equal(al_sub(pt, 0, 4), "adt:"))
                else pt
            )
            drec = xa_typ_data_rec(dpt, cmod)
            if (drec is None):
                return None
            else:
                return [sym("adt"), head(drec), xa_list_len(nth(1, drec))]
        else:
            return None

# Structured guard descriptor for one flattened union member: a scalar AIR kind name, or the composite
# descriptor of a struct, ADT, `pvec` or tuple member (nil when the member has no runtime guard).
def xa_air_l_cmod_member_ret_guard(m, cmod):
    if al_equal(m, 1):
        return "fix"
    elif (not stringp(m)):
        return None
    else:
        return al_or(xa_air_l_cmod_struct_ret_guard_nonopt(m, cmod), lambda: xa_air_l_cmod_guard_kind_str(m))

# Member descriptors of a union in order, or nil as soon as one member has no guard (which leaves the union
# unconstrained, so no guard may be emitted for it).
def xa_air_l_cmod_or_ret_guard_loop(ms, cmod, acc):
    if (ms is None):
        return reverse(acc)
    else:
        d = xa_air_l_cmod_member_ret_guard(head(ms), cmod)
        if (d is None):
            return None
        else:
            return xa_air_l_cmod_or_ret_guard_loop(tail(ms), cmod, cons(d, acc))

# Build a structured return-guard descriptor for a struct, `pvec`, `future`, `tup:<N>`, `opt:<inner>`, ADT,
# `(or ...)` union, or `(opt ...)` nullable return type.
def xa_air_l_cmod_struct_ret_guard(pt, cmod):
    if (al_truthy(xa_air_l_ty_or_p(pt)) or al_truthy(xa_air_l_ty_opt_p(pt))):
        fl = xa_air_l_ty_flatten(pt)
        ds = xa_air_l_cmod_or_ret_guard_loop(tail(fl), cmod, None)
        if (ds is None):
            return None
        elif (head(fl) is None):
            if (tail(ds) is None):
                return head(ds)
            else:
                return cons(sym("or"), ds)
        else:
            return [sym("opt"), (head(ds) if (tail(ds) is None) else cons(sym("or"), ds))]
    elif (not stringp(pt)):
        return None
    elif ((al_len(pt) >= 5) and al_equal(al_sub(pt, 0, 4), "opt:")):
        inner = xa_air_l_strip_opt_pfx(pt)
        ig = al_or(
            xa_air_l_cmod_struct_ret_guard_nonopt(inner, cmod),
            lambda: xa_air_l_guard_kind_sym(inner)
        )
        if (ig is None):
            return None
        else:
            return [sym("opt"), ig]
    else:
        return xa_air_l_cmod_struct_ret_guard_nonopt(pt, cmod)

# Convert one compiled-module (`cmod`) function record into an AIR-lowerable def record with struct/ADT
# guards, tracing, and caps.
def xa_air_l_cmod_build_def(fname, frec, cmod, ftypes, fncaps, tfn):
    if al_equal(fname, "xa-std-lparen"):
        return xa_air_ok(["xa-std-lparen", None, 1, 0, [xa_std_lparen()], None, None, None, None, None])
    elif al_equal(fname, "xa-std-rparen"):
        return xa_air_ok(["xa-std-rparen", None, 1, 0, [xa_std_rparen()], None, None, None, None, None])
    else:
        oparams0 = nth(2, frec)
        body0 = nth(3, frec)
        obody1 = ([None] if (body0 is None) else body0)
        fthit = (None if (ftypes is None) else xa_sb_get(fname, ftypes))
        ptypes = (None if (fthit is None) else head(tail(fthit)))
        rtype = (0 if (fthit is None) else tail(tail(fthit)))
        sguard = xa_air_l_cmod_struct_ret_guard(rtype, cmod)
        guard_p = xa_air_l_cmod_has_struct_param_p(ptypes, cmod)
        rename_p = (xa_air_l_cmod_any_reserved_param_p(oparams0) if al_truthy(guard_p) else None)
        params0 = (xa_air_l_cmod_guard_fresh_params(oparams0, 0, None) if al_truthy(rename_p) else oparams0)
        body1 = (
            [cons(sym("let"), cons(xa_trace_param_bnds(oparams0, params0, None), obody1))]
            if al_truthy(rename_p)
            else obody1
        )
        traced_p = (xa_trace_matches_p(tfn, fname) if (not (tfn is None)) else None)
        tr = (
            xa_maybe_trace_fn(fname, params0, body1, cmod)
            if al_truthy(traced_p)
            else cons(params0, body1)
        )
        use_params = head(tr)
        body3 = tail(tr)
        body4 = (
            body3
            if (not al_truthy(guard_p))
            else (
                lambda rp:
                    xa_air_l_cmod_wrap_param_guards_rev(head(rp), tail(rp), body3, cmod)
            )(xa_air_l_cmod_rev_param_types(use_params, ptypes, None, None))
        )
        body = xa_air_l_strip_contracts(body4)
        allowbig = xa_air_l_cmod_raw_i64_ctor_p(fname, rtype, obody1, cmod)
        pr = xa_air_l_cmod_collect_params(use_params, ptypes, allowbig, {}, None)
        if al_truthy(xa_air_err_p(pr)):
            return pr
        elif (xa_list_len(use_params) > 1030):
            return xa_air_err(("air-lower: Too many function parameters (max 1030) in " + fname))
        elif (body is None):
            return xa_air_err(("air-lower: empty body in " + fname))
        else:
            chit = (None if (fncaps is None) else xa_sb_get(fname, fncaps))
            cspec = (None if ((chit is None) or (tail(chit) is None)) else tail(chit))
            dcaps0 = (None if (cspec is None) else head(cspec))
            need_io = (
                (traced_p if al_truthy(traced_p) else al_bool((not al_truthy(xa_trace_std_helper_p(fname)))))
                if (not (tfn is None))
                else None
            )
            dcaps = (
                cons("io", dcaps0)
                if (al_truthy(need_io) and (xa_air_l_cmod_in_str_list_p("io", dcaps0) is None))
                else dcaps0
            )
            cr = (xa_air_ok(0) if (dcaps is None) else xa_air_l_cmod_caps_mask(dcaps, 0))
            if al_truthy(xa_air_err_p(cr)):
                return cr
            else:
                pinfo = xa_air_l_finalize_params_loop(head(tail(pr)), tail(tail(pr)), 0, None, None, None)
                rsym_str = (None if (not (sguard is None)) else (None if (al_equal(rtype, 1) and al_truthy(xa_air_l_cmod_raw_i64_ref_p(fname, obody1, cmod))) else ("any" if ((al_equal(rtype, 0) or
                        al_equal(rtype, "bool") or
                        al_truthy(xa_air_l_ty_or_p(rtype)) or
                        al_truthy(xa_air_l_ty_opt_p(rtype))) and
                    al_equal(xa_cmod_declared_retcnt(fname, cmod), 1)) else xa_air_l_cmod_type_sym_name(rtype, None))))
                has_ret = (al_bool((not (sguard is None))) or al_bool((not (rsym_str is None))))
                rgk = (sguard if (not (sguard is None)) else (xa_air_l_cmod_guard_kind_str(rsym_str) if al_truthy(has_ret) else None))
                rguards = (None if (rgk is None) else [rgk])
                fbip_pn = (
                    xa_air_l_cmod_fbip_pnames_loop(fname, nth(2, pinfo), cmod, None, None)
                    if al_truthy(xa_cmod_o2_p(cmod))
                    else None
                )
                kst = xa_append_fast(
                    (
                        xa_air_l_cmod_raw_struct_params(use_params, ptypes, cmod, None)
                        if al_truthy(guard_p)
                        else None
                    ),
                    xa_air_l_cmod_uniq_params(fname, use_params, cmod)
                )
                sgi = (
                    [body3, use_params, ptypes, xa_air_l_cmod_param_descs(use_params, ptypes, cmod, None)]
                    if (al_truthy(guard_p) and (not al_truthy(traced_p)))
                    else None
                )
                return xa_air_ok(
                    [
                        fname,
                        nth(0, pinfo),
                        1,
                        tail(cr),
                        body,
                        None,
                        nth(1, pinfo),
                        rguards,
                        has_ret,
                        nth(2, pinfo),
                        fbip_pn,
                        kst,
                        sgi
                    ]
                )

# Unique (`!T`) parameters `(pname uniq base)` of a definition from the uniqueness table (whose checker guarantees
# affine use), for in-place updates (`xa-air-l-fbip-upd-lbl`).
def xa_air_l_cmod_uniq_params(fname, params, cmod):
    uhit = xa_uq_utbl_get(fname, xa_cmod_utbl(cmod))
    if ((uhit is None) or (not pairp(tail(uhit)))):
        return None
    else:
        return xa_air_l_cmod_uniq_params_loop(params, head(tail(uhit)), None)

# Zip parameter names with their unique container kinds.
def xa_air_l_cmod_uniq_params_loop(params, puniqs, acc):
    if ((params is None) or (not pairp(puniqs))):
        return reverse(acc)
    else:
        pn = (symbol_to_string(head(params)) if symbolp(head(params)) else head(params))
        return xa_air_l_cmod_uniq_params_loop(tail(params), tail(puniqs), (cons([pn, sym("uniq"), head(puniqs)], acc) if (stringp(pn) and stringp(head(puniqs))) else acc))

# Struct guard descriptor (`xa-air-l-cmod-struct-ret-guard`) of each parameter's type, nil for the unguarded ones.
def xa_air_l_cmod_param_descs(params, ptypes, cmod, acc):
    if (params is None):
        return reverse(acc)
    else:
        return xa_air_l_cmod_param_descs(tail(params), (tail(ptypes) if pairp(ptypes) else None), cmod, cons((xa_air_l_cmod_struct_ret_guard(head(ptypes), cmod) if pairp(ptypes) else None), acc))

# Raw f64/i64 struct parameters `(pname sub nf)` of a definition: each one's struct guard wraps the whole body, so its
# fields can be read unchecked inside it (see `xa-air-l-known-raw-struct-nf`).
def xa_air_l_cmod_raw_struct_params(params, ptypes, cmod, acc):
    if ((params is None) or (not pairp(ptypes))):
        return reverse(acc)
    else:
        d = xa_air_l_cmod_struct_ret_guard(head(ptypes), cmod)
        pn = (symbol_to_string(head(params)) if symbolp(head(params)) else head(params))
        return xa_air_l_cmod_raw_struct_params(tail(params), tail(ptypes), cmod, (acc if (not (pairp(d) and stringp(pn))) else (cons([pn, 120, nth(1, d)], acc) if al_eq(head(d), sym("raw-f64-struct")) else (cons([pn, 152, nth(1, d)], acc) if al_eq(head(d), sym("raw-i64-struct")) else acc))))

# Iterate over a compiler module's ordered function names to build normalized AIR def records and
# signature entries.
def xa_air_l_cmod_scan_defs_loop(names, funs, cmod, ftypes, fncaps, tfn, fn_sigs, defs_rev):
    if (names is None):
        return xa_air_ok(cons(fn_sigs, defs_rev))
    else:
        fname = head(names)
        fhit = xa_sb_get(fname, funs)
        if (fhit is None):
            return xa_air_l_cmod_scan_defs_loop(tail(names), funs, cmod, ftypes, fncaps, tfn, fn_sigs, defs_rev)
        elif al_truthy(xa_sb_has_p(fname, fn_sigs)):
            return xa_air_err(("air-lower: duplicate function " + fname))
        else:
            dr = xa_air_l_cmod_build_def(fname, tail(fhit), cmod, ftypes, fncaps, tfn)
            if al_truthy(xa_air_err_p(dr)):
                return dr
            else:
                d = tail(dr)
                nsigs = xa_sb_put(fname, [xa_list_len(nth(1, d)), nth(2, d), nth(3, d), nth(7, d)], fn_sigs)
                return xa_air_l_cmod_scan_defs_loop(tail(names), funs, cmod, ftypes, fncaps, tfn, nsigs, cons(d, defs_rev))

# Parse keyword-style `cmod` lowering options (`mod-name`, `pure-clo`, `ext-sigs`) from a property list.
def xa_air_l_cmod_parse_plist(xs, mn, pc, es):
    if ((xs is None) or (tail(xs) is None)):
        return [mn, pc, es]
    else:
        k = string_downcase(str(head(xs)))
        v = head(tail(xs))
        if (al_equal(k, "mod-name") or al_equal(k, ":mod-name")):
            return xa_air_l_cmod_parse_plist(tail(tail(xs)), (v if stringp(v) else mn), pc, es)
        elif (al_equal(k, "pure-clo") or
            al_equal(k, ":pure-clo") or
            al_equal(k, "pure-clo-verified") or
            al_equal(k, ":pure-clo-verified")):
            return xa_air_l_cmod_parse_plist(tail(tail(xs)), mn, v, es)
        elif (al_equal(k, "ext-sigs") or al_equal(k, ":ext-sigs")):
            return xa_air_l_cmod_parse_plist(tail(tail(xs)), mn, pc, v)
        else:
            return xa_air_l_cmod_parse_plist(tail(tail(xs)), mn, pc, es)

# Normalize flexible `cmod` lowering options (nil, bool, map, plist, or positional list) into `(mod-name
# pure-clo ext-sigs)`.
def xa_air_l_cmod_parse_opts(opts):
    if (opts is None):
        return ["module", None, None]
    elif al_eq(opts, True):
        return ["module", True, None]
    elif mapp(opts):
        mn = opts.get("mod-name")
        return [(mn if stringp(mn) else "module"), opts.get("pure-clo"), opts.get("ext-sigs")]
    elif pairp(opts):
        if symbolp(head(opts)):
            return xa_air_l_cmod_parse_plist(opts, "module", None, None)
        else:
            mn = nth(0, opts)
            return [
                (mn if stringp(mn) else "module"),
                (nth(1, opts) if pairp(tail(opts)) else None),
                (nth(2, opts) if (pairp(tail(opts)) and pairp(tail(tail(opts)))) else None)
            ]
    else:
        return ["module", al_bool((not (opts is None))), None]

# True for the kinds a `list` guard accepts (`pair`, `nil`, or the `list` union itself).
def xa_air_l_cw_list_k_p(k):
    return (al_equal(k, "pair") or (al_equal(k, "nil") or al_equal(k, "list")))

# True for the kinds a `number` guard accepts (fixnum, bigint, boxed `f64`, or the `number` union itself).
def xa_air_l_cw_num_k_p(k):
    return (al_equal(k, "fix") or (al_equal(k, "bigint") or (al_equal(k, "f64") or al_equal(k, "number"))))

# True for a struct/tuple kind: `(S . desc)` for a value passing guard descriptor `desc` (`(raw-f64-struct nf tag)`,
# `(raw-i64-struct nf tag)`, `(struct nf tag)`, `(adt base nvars)`, `(pvec)`, or `(tup n)`), or `(R lo hi [len])`
# for a plain vector whose slot 0 is a fixnum ADT tag in `[lo, hi]` with optional exact length `len`.
def xa_air_l_cw_st_p(k):
    return (pairp(k) and (al_eq(head(k), sym("s")) or al_eq(head(k), sym("r"))))

# True for an optional nullable kind `(O . inner)`.
def xa_air_l_cw_opt_p(k):
    return (pairp(k) and al_eq(head(k), sym("o")))

# Exact plain boxed vector (subtag 104) length of a struct/tuple kind, or nil when unknown or raw-struct.
def xa_air_l_cw_st_plain_len(k):
    if (not al_truthy(xa_air_l_cw_st_p(k))):
        return None
    elif al_eq(head(k), sym("s")):
        t1 = nth(1, k)
        if al_eq(t1, sym("tup")):
            return nth(2, k)
        elif al_eq(t1, sym("struct")):
            return al_wrap((nth(2, k) + 1))
        elif al_eq(t1, sym("pvec")):
            return 5
        else:
            return None
    elif (xa_list_len(k) > 3):
        return nth(3, k)
    else:
        return None

# AIR kind every value of struct/tuple kind `k` has: raw structs and length-indexed typed vectors keep their
# own subtag kind, the others are plain vectors.
def xa_air_l_cw_st_base(k):
    if (al_eq(head(k), sym("s")) and al_eq(nth(1, k), sym("raw-f64-struct"))):
        return "raw-f64-struct"
    elif (al_eq(head(k), sym("s")) and al_eq(nth(1, k), sym("raw-i64-struct"))):
        return "raw-i64-struct"
    elif (al_eq(head(k), sym("s")) and al_eq(nth(1, k), sym("tvec"))):
        return nth(2, k)
    else:
        return "vec"

# Closed-world kind of a non-optional structured guard descriptor (`struct`, `raw-*`, `adt`, `pvec`, `tup`,
# `tvec`), else `'none`. A `(or ...)` union admits values of several kinds at once, so it is deliberately
# unknown here: no caller may read one concrete kind out of it, and no guard of it is ever proven redundant.
def xa_air_l_cw_desc_kind_nonopt(d):
    if stringp(d):
        return d
    elif al_truthy(xa_air_l_gk_or_p(d)):
        return sym("none")
    elif (pairp(d) and
        (al_eq(head(d), sym("raw-f64-struct")) or
            al_eq(head(d), sym("raw-i64-struct")) or
            al_eq(head(d), sym("struct")) or
            al_eq(head(d), sym("adt")) or
            al_eq(head(d), sym("pvec")) or
            al_eq(head(d), sym("tup")) or
            al_eq(head(d), sym("tvec")))):
        return cons(sym("s"), d)
    else:
        return sym("none")

# Closed-world kind of a structured guard descriptor (`struct`, `raw-*`, `adt`, `pvec`, `tup`, `tvec`, `opt`),
# else `'none`.
def xa_air_l_cw_desc_kind(d):
    if (pairp(d) and al_eq(head(d), sym("opt"))):
        ik = xa_air_l_cw_desc_kind_nonopt(xa_air_l_gk_opt_inner(d))
        if (al_eq(ik, sym("none")) or al_equal(ik, "nil")):
            return sym("none")
        else:
            return cons(sym("o"), ik)
    else:
        return xa_air_l_cw_desc_kind_nonopt(d)

# True when every value of struct/tuple kind `k` passes the guard of struct/tuple kind `g`: equal kinds, an ADT tag
# range inside `[base, base + nvars)`, or a plain-vec kind with exact length matching `(S tup n)`.
def xa_air_l_cw_st_sat_p(k, g):
    if al_equal(k, g):
        return True
    elif (pairp(k) and
        al_eq(head(k), sym("r")) and
        al_eq(head(g), sym("s")) and
        al_eq(nth(1, g), sym("adt"))):
        return (al_bool((nth(1, k) >= nth(2, g))) and al_bool((nth(2, k) < (nth(2, g) + nth(3, g)))))
    elif (al_eq(head(g), sym("s")) and al_eq(nth(1, g), sym("tup"))):
        kl = xa_air_l_cw_st_plain_len(k)
        return (numberp(kl) and al_equal(kl, nth(2, g)))
    else:
        return None

# Join of two struct/tuple kinds: equal kind, hull of two ADT tag ranges (preserving equal length), ADT guard covering
# a range, common exact plain-vec length `(S tup n)`, else join of their AIR kinds.
def xa_air_l_cw_st_join(a, b):
    if al_equal(a, b):
        return a
    elif (al_eq(head(a), sym("r")) and al_eq(head(b), sym("r"))):
        la = xa_air_l_cw_st_plain_len(a)
        lb = xa_air_l_cw_st_plain_len(b)
        lo = (nth(1, a) if (nth(1, a) < nth(1, b)) else nth(1, b))
        hi = (nth(2, a) if (nth(2, a) > nth(2, b)) else nth(2, b))
        if (numberp(la) and al_equal(la, lb)):
            return [sym("r"), lo, hi, la]
        else:
            return [sym("r"), lo, hi]
    elif (al_eq(head(a), sym("r")) and
        al_eq(head(b), sym("s")) and
        al_truthy(xa_air_l_cw_st_sat_p(a, b))):
        return b
    elif (al_eq(head(b), sym("r")) and
        al_eq(head(a), sym("s")) and
        al_truthy(xa_air_l_cw_st_sat_p(b, a))):
        return a
    else:
        la = xa_air_l_cw_st_plain_len(a)
        lb = xa_air_l_cw_st_plain_len(b)
        if (numberp(la) and al_equal(la, lb)):
            return [sym("s"), sym("tup"), la]
        else:
            return xa_air_l_cw_join(xa_air_l_cw_st_base(a), xa_air_l_cw_st_base(b))

# True for the members of the AIR `vec` family a `vec` guard accepts (plain vectors, raw f64/i64 structs and the
# struct kinds). A length-indexed typed vector (`(S tvec "f64-vec" N)`) is NOT one: `f64-vec` .. `u8-vec` carry
# their own header subtags and fail a plain `vec` check.
def xa_air_l_cw_vec_k_p(k):
    return (
        True
        if al_equal(k, "vec")
        else (
            True
            if al_equal(k, "raw-f64-struct")
            else (
                True
                if al_equal(k, "raw-i64-struct")
                else (
                    al_bool((not (al_eq(head(k), sym("s")) and al_eq(nth(1, k), sym("tvec")))))
                    if al_truthy(xa_air_l_cw_st_p(k))
                    else None
                )
            )
        )
    )

# True for a multiple-value kind `(mv k0 k1 ...)`.
def xa_air_l_cw_mv_p(k):
    return (pairp(k) and al_eq(head(k), sym("mv")))

# Single-value view of a kind: slot 0 of a multiple-value kind (`nil` for zero values), else the kind itself.
def xa_air_l_cw_k1(k):
    if (not al_truthy(xa_air_l_cw_mv_p(k))):
        return k
    elif pairp(tail(k)):
        return nth(1, k)
    else:
        return "nil"

# Non-nil projection of a single-value kind (used for short-circuiting non-final `or` operands).
def xa_air_l_cw_nonnil(k):
    k1 = xa_air_l_cw_k1(k)
    if al_equal(k1, "nil"):
        return sym("bot")
    elif al_truthy(xa_air_l_cw_opt_p(k1)):
        return tail(k1)
    elif al_equal(k1, "list"):
        return "pair"
    else:
        return k1

# Slotwise join of two multiple-value slot lists; a slot only one side has becomes `'none` (it may be padded).
def xa_air_l_cw_join_slots(as_, bs, acc):
    if ((as_ is None) and (bs is None)):
        return cons(sym("mv"), reverse(acc))
    elif ((as_ is None) or (bs is None)):
        return xa_air_l_cw_join_slots((tail(as_) if pairp(as_) else None), (tail(bs) if pairp(bs) else None), cons(sym("none"), acc))
    else:
        return xa_air_l_cw_join_slots(tail(as_), tail(bs), cons(xa_air_l_cw_join(head(as_), head(bs)), acc))

# Wrap a non-nil joined kind into `(O . j)` unless it is already unknown, multi-value, `nil`, or `list`.
def xa_air_l_cw_wrap_opt(j):
    if (al_eq(j, sym("none")) or al_truthy(xa_air_l_cw_mv_p(j))):
        return sym("none")
    elif al_eq(j, sym("bot")):
        return "nil"
    elif (al_equal(j, "nil") or al_equal(j, "list") or al_truthy(xa_air_l_cw_opt_p(j))):
        return j
    elif al_equal(j, "pair"):
        return "list"
    else:
        return cons(sym("o"), j)

# Least upper bound of two non-optional, non-nil, single-value closed-world kinds.
def xa_air_l_cw_join_nonopt(a, b):
    if al_eq(a, sym("bot")):
        return b
    elif al_eq(b, sym("bot")):
        return a
    elif (al_eq(a, sym("none")) or al_eq(b, sym("none"))):
        return sym("none")
    elif al_equal(a, b):
        return a
    elif (al_truthy(xa_air_l_cw_st_p(a)) and al_truthy(xa_air_l_cw_st_p(b))):
        return xa_air_l_cw_st_join(a, b)
    elif al_truthy(xa_air_l_cw_st_p(a)):
        if stringp(b):
            return xa_air_l_cw_join_nonopt(xa_air_l_cw_st_base(a), b)
        else:
            return sym("none")
    elif al_truthy(xa_air_l_cw_st_p(b)):
        if stringp(a):
            return xa_air_l_cw_join_nonopt(a, xa_air_l_cw_st_base(b))
        else:
            return sym("none")
    elif ((not stringp(a)) or (not stringp(b))):
        return sym("none")
    elif (al_truthy(xa_air_l_cw_list_k_p(a)) and al_truthy(xa_air_l_cw_list_k_p(b))):
        return "list"
    elif (al_truthy(xa_air_l_cw_num_k_p(a)) and al_truthy(xa_air_l_cw_num_k_p(b))):
        return "number"
    elif (al_truthy(xa_air_l_cw_vec_k_p(a)) and al_truthy(xa_air_l_cw_vec_k_p(b))):
        return "vec"
    else:
        return sym("none")

# Least upper bound of two closed-world kinds: `'bot` is the identity, `'none` absorbs, multiple-value kinds join
# slotwise (a single value counting as one slot), `nil` joins with concrete kinds to `(O . k)` (or `list` for `pair`),
# and mixed list, number or vec family kinds widen to their AIR union.
def xa_air_l_cw_join(a, b):
    if al_eq(a, sym("bot")):
        return b
    elif al_eq(b, sym("bot")):
        return a
    elif (al_eq(a, sym("none")) or al_eq(b, sym("none"))):
        return sym("none")
    elif (al_truthy(xa_air_l_cw_mv_p(a)) or al_truthy(xa_air_l_cw_mv_p(b))):
        return xa_air_l_cw_join_slots((tail(a) if al_truthy(xa_air_l_cw_mv_p(a)) else [a]), (tail(b) if al_truthy(xa_air_l_cw_mv_p(b)) else [b]), None)
    elif al_equal(a, b):
        return a
    elif al_equal(a, "nil"):
        return xa_air_l_cw_wrap_opt(b)
    elif al_equal(b, "nil"):
        return xa_air_l_cw_wrap_opt(a)
    elif (al_truthy(xa_air_l_cw_opt_p(a)) and al_truthy(xa_air_l_cw_opt_p(b))):
        return xa_air_l_cw_wrap_opt(xa_air_l_cw_join_nonopt(tail(a), tail(b)))
    elif al_truthy(xa_air_l_cw_opt_p(a)):
        return xa_air_l_cw_wrap_opt(xa_air_l_cw_join_nonopt(tail(a), b))
    elif al_truthy(xa_air_l_cw_opt_p(b)):
        return xa_air_l_cw_wrap_opt(xa_air_l_cw_join_nonopt(a, tail(b)))
    else:
        return xa_air_l_cw_join_nonopt(a, b)

# True when every value of kind `k` passes the runtime check of guard kind `g`: an `h.check` kind, a struct/tuple
# guard kind, or an optional `(O . inner)` guard kind (`'bot` passes vacuously).
def xa_air_l_cw_sat_p(k, g):
    if al_eq(k, sym("bot")):
        return True
    elif al_truthy(xa_air_l_cw_opt_p(g)):
        if al_equal(k, "nil"):
            return True
        elif al_truthy(xa_air_l_cw_opt_p(k)):
            return xa_air_l_cw_sat_p(tail(k), tail(g))
        else:
            return xa_air_l_cw_sat_p(k, tail(g))
    elif al_truthy(xa_air_l_cw_opt_p(k)):
        return (xa_air_l_cw_sat_p(tail(k), "list") if al_equal(g, "list") else None)
    elif al_truthy(xa_air_l_cw_st_p(g)):
        return xa_air_l_cw_st_sat_p(k, g)
    elif (al_truthy(xa_air_l_cw_st_p(k)) and stringp(g)):
        return xa_air_l_cw_sat_p(xa_air_l_cw_st_base(k), g)
    elif ((not stringp(k)) or (not stringp(g))):
        return None
    elif al_equal(k, g):
        return True
    elif al_equal(g, "list"):
        return xa_air_l_cw_list_k_p(k)
    elif al_equal(g, "int"):
        return xa_air_l_int_kind_p(k)
    elif al_equal(g, "number"):
        return xa_air_l_cw_num_k_p(k)
    elif al_equal(g, "vec"):
        return xa_air_l_cw_vec_k_p(k)
    else:
        return None

# Runtime kind of a quoted or self-evaluating datum (quoted vectors are plain subtag-104 tuples of known length).
# A quoted vector literal reaches the walk as the reader's `(__xa_vec_lit e ...)` marker list, never as a `vecp`,
# so it must be classified as a tuple before the `pairp` arm (matching `xa-air-l-emit-quoted`); misreading it as
# `"pair"` would elide a `pair` guard on a value that is really a boxed vector.
def xa_air_l_cw_datum_kind(d):
    if (d is None):
        return "nil"
    elif f64p(d):
        return "f64"
    elif numberp(d):
        if al_truthy(xa_air_l_fixnum_fits(d)):
            return "fix"
        else:
            return "bigint"
    elif stringp(d):
        return "string"
    elif symbolp(d):
        return "symbol"
    elif (al_truthy(xa_air_l_vec_lit_head_p(d)) and al_truthy(xa_air_proper_list_p(d))):
        return [sym("s"), sym("tup"), xa_list_len(tail(d))]
    elif pairp(d):
        return "pair"
    elif vecp(d):
        return [sym("s"), sym("tup"), al_len(d)]
    else:
        return sym("none")

# Kind proven by an AIR result fact (`fix`, `(kind K)` or `(tag 7)`), else `'none`.
def xa_air_l_cw_fact_kind(f):
    if al_equal(f, "fix"):
        return "fix"
    elif (pairp(f) and al_equal(head(f), "kind") and pairp(tail(f)) and stringp(nth(1, f))):
        return nth(1, f)
    elif (pairp(f) and al_equal(head(f), "tag") and pairp(tail(f)) and al_equal(nth(1, f), 7)):
        return "nil"
    else:
        return sym("none")

# Result kind of builtin `bn` applied to argument kinds `kinds` (`argc` of them): the AIR-H proven result fact of the
# op or runtime routine `xa-air-l-plan-builtin-opts` lowers it to, refined for kind-preserving `put` and string `at`
# (`'bot` for `error`, `'none` when unknown).
def xa_air_l_cw_bi_kind(bn, argc, kinds):
    hop = (xa_air_l_unary_h_op(bn) if (not (xa_air_l_unary_h_op(bn) is None)) else (xa_air_l_binary_h_op(bn) if (not (xa_air_l_binary_h_op(bn) is None)) else (xa_air_l_ternary_h_op(bn) if (not (xa_air_l_ternary_h_op(bn) is None)) else None)))
    if (al_equal(bn, "error") or al_equal(bn, "__xa_contract_fail")):
        return sym("bot")
    elif (al_equal(bn, "not") or
        al_equal(bn, "null") or
        (not (xa_air_l_pred_kind(bn) is None)) or
        (not (xa_air_l_cmp_op(bn) is None))):
        return sym("none")
    elif al_equal(bn, "fx-"):
        return "fix"
    elif al_equal(bn, "__xa_future"):
        return "future"
    elif al_equal(bn, "vec-set"):
        k0 = (head(kinds) if pairp(kinds) else sym("none"))
        pl = xa_air_l_cw_st_plain_len(k0)
        if al_eq(k0, sym("bot")):
            return sym("bot")
        elif numberp(pl):
            return [sym("s"), sym("tup"), pl]
        else:
            return "vec"
    elif (not (hop is None)):
        return xa_air_l_cw_fact_kind(xa_air_opt_h_def_proven_fact(hop, None))
    elif al_equal(bn, "list"):
        if al_num_eq(argc, 0):
            return "nil"
        else:
            return "pair"
    elif al_equal(bn, "vec"):
        return [sym("s"), sym("tup"), argc]
    elif (al_equal(bn, "cat") or al_equal(bn, "string-append")):
        return "string"
    elif al_equal(bn, "map"):
        return "map"
    elif al_equal(bn, "put"):
        k0 = (head(kinds) if pairp(kinds) else sym("none"))
        if al_eq(k0, sym("bot")):
            return sym("bot")
        elif numberp(xa_air_l_cw_st_plain_len(k0)):
            return [sym("s"), sym("tup"), xa_air_l_cw_st_plain_len(k0)]
        elif (al_truthy(xa_air_l_cw_st_p(k0)) and
            al_eq(head(k0), sym("s")) and
            al_eq(nth(1, k0), sym("tvec"))):
            return k0
        elif al_truthy(xa_air_l_cw_vec_k_p(k0)):
            return "vec"
        elif (al_equal(k0, "map") or
            al_equal(k0, "i64-vec") or
            al_equal(k0, "f64-vec") or
            al_equal(k0, "f32-vec") or
            al_equal(k0, "i32-vec") or
            al_equal(k0, "u8-vec")):
            return k0
        else:
            return sym("none")
    elif al_equal(bn, "at"):
        if (not pairp(kinds)):
            return sym("none")
        elif al_eq(head(kinds), sym("bot")):
            return sym("bot")
        elif al_equal(head(kinds), "string"):
            return "fix"
        else:
            return sym("none")
    else:
        bi = xa_air_l_rt_builtin(bn)
        if (bi is None):
            return sym("none")
        else:
            return xa_air_l_cw_fact_kind(xa_air_opt_h_rt_proven_fact(nth(2, bi)))

# Struct kind of a raw struct constructor `(__xa_raw_{f64,i64}_struct 'tag f1 ... fn)`: its `n` fields and tag are
# exactly what the struct guard checks (the plain raw kind when the tag is not a symbol).
def xa_air_l_cw_raw_ctor_kind(f64_p, args, argc):
    tg = (xa_air_l_unwrap_tag_sym(head(args)) if pairp(args) else None)
    if (symbolp(tg) and (not (tg is None)) and (argc >= 2)):
        return [
            sym("s"),
            (sym("raw-f64-struct") if al_truthy(f64_p) else sym("raw-i64-struct")),
            al_wrap((argc - 1)),
            symbol_to_string(tg)
        ]
    elif al_truthy(f64_p):
        return "raw-f64-struct"
    else:
        return "raw-i64-struct"

# Struct/tuple kind of a builtin `(vec x0 ...)` call: boxed struct when `x0` is a quoted non-nil symbol, ADT tag range
# with exact length when `x0` is a fixnum literal, else plain tuple `(S tup argc)`.
def xa_air_l_cw_vec_lit_kind(args, argc):
    a0 = (head(args) if pairp(args) else None)
    if (argc < 1):
        return [sym("s"), sym("tup"), 0]
    elif (pairp(a0) and
        al_truthy(xa_air_proper_list_p(a0)) and
        al_num_eq(xa_list_len(a0), 2) and
        al_truthy(xa_air_l_sym_eq(head(a0), "quote")) and
        symbolp(nth(1, a0)) and
        (not (nth(1, a0) is None))):
        return [sym("s"), sym("struct"), al_wrap((argc - 1)), symbol_to_string(nth(1, a0))]
    elif (numberp(a0) and (not f64p(a0)) and al_truthy(xa_air_l_fixnum_fits(a0))):
        return [sym("r"), a0, a0, argc]
    else:
        return [sym("s"), sym("tup"), argc]

# Result kind of a direct call to `nm`: the kind of a single-value scalar return guard (which the callee checks on
# every value it returns), else the kind inferred for an unguarded body (`ret-kinds`), else unknown.
def xa_air_l_cw_ret_kind(nm, ctx):
    return xa_air_l_cw_ret_kind_rk(xa_sb_get_val(nm, ctx[1]), xa_sb_get_val(nm, ctx[4]))

# xa-air-l-cw-ret-kind for a callee whose signature `sig` and `ret-kinds` entry `rk` (nil when absent) the call site
# already read. Signatures are lists and inferred kinds are never nil, so each read decides membership too.
def xa_air_l_cw_ret_kind_rk(sig, rk):
    rg = (
        head(tail(tail(tail(sig))))
        if (pairp(sig) and pairp(tail(sig)) and pairp(tail(tail(sig))) and pairp(tail(tail(tail(sig)))))
        else None
    )
    if pairp(rg):
        if (not ((tail(rg) is None) and al_equal(nth(1, sig), 1))):
            return sym("none")
        elif stringp(head(rg)):
            return head(rg)
        else:
            return xa_air_l_cw_desc_kind(head(rg))
    elif (rk is None):
        return sym("none")
    else:
        return rk

# Replace slot `i` of the closed-world context `#(cands fn-sigs proofs escaped ret-kinds callers cur-fn log bi-kinds)`,
# where `log` is nil or, while a fixpoint walk records its escape and call events, `('log . events-newest-first)`, and
# `bi-kinds` memoizes the builtin result kinds that depend on the builtin's name alone (xa-air-l-cw-bi-memo).
def xa_air_l_cw_ctx_set(ctx, i, v):
    return [
        (v if al_num_eq(i, 0) else ctx[0]),
        (v if al_num_eq(i, 1) else ctx[1]),
        (v if al_num_eq(i, 2) else ctx[2]),
        (v if al_num_eq(i, 3) else ctx[3]),
        (v if al_num_eq(i, 4) else ctx[4]),
        (v if al_num_eq(i, 5) else ctx[5]),
        (v if al_num_eq(i, 6) else ctx[6]),
        (v if al_num_eq(i, 7) else ctx[7]),
        (v if al_num_eq(i, 8) else ctx[8])
    ]

# Replace slot `i` (2 or 3) of the closed-world context with `v`, appending event `ev` to its event log when one is
# being recorded.
def xa_air_l_cw_ctx_set_logged(ctx, i, v, ev):
    lg = ctx[7]
    return [
        ctx[0],
        ctx[1],
        (v if al_num_eq(i, 2) else ctx[2]),
        (v if al_num_eq(i, 3) else ctx[3]),
        ctx[4],
        ctx[5],
        ctx[6],
        (None if (lg is None) else cons(sym("log"), cons(ev, tail(lg)))),
        ctx[8]
    ]

# Mark candidate `nm` as escaped (used as a value, shadowed, or called with a mismatched arity).
def xa_air_l_cw_escape(nm, ctx):
    if al_truthy(xa_sb_has_p(nm, ctx[0])):
        return xa_air_l_cw_ctx_set_logged(ctx, 3, xa_sb_put(nm, True, ctx[3]), cons(sym("esc"), nm))
    else:
        return ctx

# While inferring return kinds (`cur-fn` set), remember that the current function calls `nm` so a change of `nm`'s
# inferred kind re-queues it.
def xa_air_l_cw_note_call(nm, ctx):
    return xa_air_l_cw_note_call_rk(nm, xa_sb_has_p(nm, ctx[4]), ctx)

# xa-air-l-cw-note-call given whether `nm` has an inferred kind (`in-rk`).
def xa_air_l_cw_note_call_rk(nm, in_rk, ctx):
    cur = ctx[6]
    if ((not stringp(cur)) or (not al_truthy(in_rk))):
        return ctx
    else:
        cs = xa_sb_get_val(nm, ctx[5])
        if ((not (cs is None)) and al_truthy(xa_sb_has_p(cur, cs))):
            return ctx
        else:
            return xa_air_l_cw_ctx_set(ctx, 5, xa_sb_put(nm, xa_sb_put(cur, True, ({} if (cs is None) else cs)), ctx[5]))

# Bind `nm` to kind `k` in a closed-world scope `(vars . setq-set)` (unknown when the scope reassigns it); binding a
# candidate's name shadows the function, so the candidate is conservatively escaped. Returns `(env . ctx)`.
def xa_air_l_cw_bind(nm, k, env, ctx):
    sq = tail(env)
    return cons(
        cons(
            xa_sb_put(
                nm,
                (sym("none") if ((not (sq is None)) and al_truthy(xa_sb_has_p(nm, sq))) else xa_air_l_cw_k1(k)),
                head(env)
            ),
            sq
        ),
        xa_air_l_cw_escape(nm, ctx)
    )

# Bind a name list to a kind list in order (parallel `let`), returning `(env . ctx)`.
def xa_air_l_cw_bind_all(names, kinds, env, ctx):
    if (names is None):
        return cons(env, ctx)
    else:
        br = xa_air_l_cw_bind(head(names), (head(kinds) if pairp(kinds) else sym("none")), env, ctx)
        return xa_air_l_cw_bind_all(tail(names), (tail(kinds) if pairp(kinds) else None), head(br), tail(br))

# Bind `lambda` or `mv-let` names (bare symbols or typed `(x T)` forms) as unknown kinds, returning `(env . ctx)`.
def xa_air_l_cw_bind_unknown(ps, env, ctx):
    if (not pairp(ps)):
        return cons(env, ctx)
    else:
        p = head(ps)
        nm = (symbol_to_string(p) if symbolp(p) else (symbol_to_string(head(p)) if (pairp(p) and symbolp(head(p))) else None))
        if (nm is None):
            return xa_air_l_cw_bind_unknown(tail(ps), env, ctx)
        else:
            br = xa_air_l_cw_bind(nm, sym("none"), env, ctx)
            return xa_air_l_cw_bind_unknown(tail(ps), head(br), tail(br))

# Bind `mv-let`/`bind` names to the slots of producer kind `p`: per-slot kinds of a multiple-value kind, a single
# value's kind for the first name, `'bot` for all when `p` yields nothing, and unknown otherwise. Returns `(env . ctx)`.
def xa_air_l_cw_bind_mv(vars, p, env, ctx):
    if (not pairp(vars)):
        return cons(env, ctx)
    else:
        v = head(vars)
        nm = (symbol_to_string(v) if symbolp(v) else None)
        k = (sym("bot") if al_eq(p, sym("bot")) else ((nth(1, p) if pairp(tail(p)) else sym("none")) if al_truthy(xa_air_l_cw_mv_p(p)) else p))
        np = (sym("bot") if al_eq(p, sym("bot")) else ((cons(sym("mv"), tail(tail(p))) if pairp(tail(p)) else sym("none")) if al_truthy(xa_air_l_cw_mv_p(p)) else sym("none")))
        br = (cons(env, ctx) if (nm is None) else xa_air_l_cw_bind(nm, k, env, ctx))
        return xa_air_l_cw_bind_mv(tail(vars), np, head(br), tail(br))

# Make the bound names among `names` unknown (variables a `lambda` body reassigns; captures are by value, so every
# other captured variable keeps its kind).
def xa_air_l_cw_forget(names, vm):
    if (names is None):
        return vm
    elif al_truthy(xa_sb_has_p(head(names), vm)):
        return xa_air_l_cw_forget(tail(names), xa_sb_put(head(names), sym("none"), vm))
    else:
        return xa_air_l_cw_forget(tail(names), vm)

# Kind of a symbol reference resolved like `xa-air-l-eval`; a candidate used as a value escapes. Returns `(k . ctx)`.
# Scope kinds are never nil, so one lookup both finds a bound name and reads its kind.
def xa_air_l_cw_sym_kind(e, env, ctx):
    nm = symbol_to_string(e)
    alias = xa_bi_alias_p(nm)
    vk = (None if al_truthy(alias) else xa_sb_get_val(nm, head(env)))
    if al_truthy(alias):
        return cons("closure", ctx)
    elif (not (vk is None)):
        return cons(vk, ctx)
    elif al_eq(e, True):
        return cons("symbol", ctx)
    elif al_truthy(xa_sb_has_p(nm, ctx[0])):
        return cons("closure", xa_air_l_cw_escape(nm, ctx))
    elif al_truthy(xa_sb_has_p(nm, ctx[1])):
        return cons("closure", ctx)
    elif al_equal(nm, "nil"):
        return cons("nil", ctx)
    elif al_equal(nm, "t"):
        return cons("symbol", ctx)
    else:
        return cons(sym("none"), ctx)

# Prepend a lazy `(evs exprs . env)` frame evaluating `exprs` left to right (xa-air-l-cw-run evaluates the first and
# re-queues the rest), leaving one kind per expression on the kind stack.
def xa_air_l_cw_push_args(exprs, env, ks):
    if pairp(exprs):
        return cons(cons(sym("evs"), cons(exprs, env)), ks)
    else:
        return ks

# Prepend frames evaluating a body sequence (each non-final value popped) so only its last kind remains; an empty
# body yields `nil`.
def xa_air_l_cw_push_seq(body, env, ks):
    if (body is None):
        return cons([sym("push"), "nil"], ks)
    else:
        return xa_air_l_cw_push_seq_rev(reverse(body), env, ks, True)

# Prepend the frames of a reversed body sequence; `last-p` marks the final expression, whose kind is kept.
def xa_air_l_cw_push_seq_rev(rbody, env, ks, last_p):
    if (rbody is None):
        return ks
    else:
        return xa_air_l_cw_push_seq_rev(tail(rbody), env, (
            cons([sym("ev"), head(rbody), env], ks)
            if al_truthy(last_p)
            else cons([sym("ev"), head(rbody), env], cons([sym("pop")], ks))
        ), None)

# Pop `n` kinds, returning `(kinds-in-push-order . rest)`.
def xa_air_l_cw_take(vs, n, acc):
    if ((n <= 0) or (vs is None)):
        return cons(acc, vs)
    else:
        return xa_air_l_cw_take(tail(vs), al_wrap((n - 1)), cons(head(vs), acc))

# Drop `n` kinds from the kind stack.
def xa_air_l_cw_drop(vs, n):
    if ((n <= 0) or (vs is None)):
        return vs
    else:
        return xa_air_l_cw_drop(tail(vs), al_wrap((n - 1)))

# Pop `n` kinds and push their join.
def xa_air_l_cw_pop_join(vs, n, acc):
    if ((n <= 0) or (vs is None)):
        return cons(acc, vs)
    else:
        return xa_air_l_cw_pop_join(tail(vs), al_wrap((n - 1)), xa_air_l_cw_join(acc, head(vs)))

# Builtin a call head resolves to (an `__xa_b_` alias, else a name no local or user function shadows), or nil.
def xa_air_l_cw_bi_head(hd, env, ctx):
    if ((hd is None) or (not symbolp(hd))):
        return None
    else:
        hn = symbol_to_string(hd)
        if al_truthy(xa_bi_alias_p(hn)):
            return xa_bi_name(hn)
        elif (al_truthy(xa_sb_has_p(hn, head(env))) or al_truthy(xa_sb_has_p(hn, ctx[1]))):
            return None
        else:
            return hn

# Narrow variable `x` to kind `k` in a branch scope, keeping an already more precise kind and leaving reassigned
# (`__xa_setq`) or unbound names alone.
def xa_air_l_cw_narrow(x, k, env):
    nm = symbol_to_string(x)
    vm = head(env)
    sq = tail(env)
    if ((not al_truthy(xa_sb_has_p(nm, vm))) or
        ((not (sq is None)) and al_truthy(xa_sb_has_p(nm, sq))) or
        al_truthy(xa_air_l_cw_sat_p(xa_sb_get_val(nm, vm), k))):
        return env
    else:
        return cons(xa_sb_put(nm, k, vm), sq)

# Branch scopes `(then-env . else-env)` of an atomic test: a builtin type predicate applied to a variable, or a bare
# `list`-kinded variable (non-nil means `pair`); any other test refines nothing.
def xa_air_l_cw_refine_atom(tst, env, ctx):
    if (pairp(tst) and
        symbolp(head(tst)) and
        al_truthy(xa_air_proper_list_p(tst)) and
        al_num_eq(xa_list_len(tst), 4) and
        (al_equal(str(head(tst)), "__xa_raw_f64_struct_p") or
            al_equal(str(head(tst)), "__xa_raw_i64_struct_p")) and
        symbolp(nth(1, tst)) and
        (not (nth(1, tst) is None)) and
        (not al_eq(nth(1, tst), True)) and
        numberp(nth(2, tst)) and
        (not f64p(nth(2, tst))) and
        al_truthy(xa_air_l_fixnum_fits(nth(2, tst))) and
        (nth(2, tst) >= 1) and
        symbolp(xa_air_l_unwrap_tag_sym(nth(3, tst))) and
        (not (xa_air_l_unwrap_tag_sym(nth(3, tst)) is None))):
        return cons(
            xa_air_l_cw_narrow(nth(1, tst), [
                sym("s"),
                (
                    sym("raw-f64-struct")
                    if al_equal(str(head(tst)), "__xa_raw_f64_struct_p")
                    else sym("raw-i64-struct")
                ),
                nth(2, tst),
                symbol_to_string(xa_air_l_unwrap_tag_sym(nth(3, tst)))
            ], env),
            env
        )
    elif (pairp(tst) and
        symbolp(head(tst)) and
        al_truthy(xa_air_proper_list_p(tst)) and
        al_num_eq(xa_list_len(tst), 2) and
        al_equal(str(head(tst)), "__xa_plain_vec_p") and
        symbolp(nth(1, tst)) and
        (not (nth(1, tst) is None)) and
        (not al_eq(nth(1, tst), True))):
        return cons(xa_air_l_cw_narrow(nth(1, tst), "vec", env), env)
    elif (symbolp(tst) and
        (not (tst is None)) and
        (not al_eq(tst, True)) and
        al_truthy((
            lambda vk:
                (True if al_equal(vk, "list") else xa_air_l_cw_opt_p(vk))
        )(xa_sb_get_val(symbol_to_string(tst), head(env))))):
        vk = xa_sb_get_val(symbol_to_string(tst), head(env))
        if al_equal(vk, "list"):
            return cons(xa_air_l_cw_narrow(tst, "pair", env), xa_air_l_cw_narrow(tst, "nil", env))
        else:
            return cons(xa_air_l_cw_narrow(tst, tail(vk), env), xa_air_l_cw_narrow(tst, "nil", env))
    elif (pairp(tst) and
        pairp(tail(tst)) and
        (tail(tail(tst)) is None) and
        symbolp(nth(1, tst)) and
        (not (nth(1, tst) is None)) and
        (not al_eq(nth(1, tst), True))):
        bn = xa_air_l_cw_bi_head(head(tst), env, ctx)
        k = (None if (bn is None) else xa_air_l_pred_kind(bn))
        if (k is None):
            return cons(env, env)
        else:
            return cons(xa_air_l_cw_narrow(nth(1, tst), k, env), env)
    else:
        return cons(env, env)

# Then-scope of an `and` of tests: each atomic conjunct narrows the scope seen by the rest.
def xa_air_l_cw_refine_and(conj, env, ctx):
    if (not pairp(conj)):
        return env
    else:
        return xa_air_l_cw_refine_and(tail(conj), head(xa_air_l_cw_refine_atom(head(conj), env, ctx)), ctx)

# Branch scopes of a test: an atomic test, its builtin `null`/`not` negation (scopes swapped), or an `and` form.
def xa_air_l_cw_refine(tst, env, ctx):
    bn = (
        xa_air_l_cw_bi_head(head(tst), env, ctx)
        if (pairp(tst) and al_truthy(xa_air_proper_list_p(tst)))
        else None
    )
    if ((al_equal(bn, "null") or al_equal(bn, "not")) and
        pairp(tail(tst)) and
        (tail(tail(tst)) is None)):
        r = xa_air_l_cw_refine_atom(nth(1, tst), env, ctx)
        return cons(tail(r), head(r))
    elif al_equal(bn, "and"):
        return cons(xa_air_l_cw_refine_and(tail(tst), env, ctx), env)
    else:
        return xa_air_l_cw_refine_atom(tst, env, ctx)

# Pair each `and` operand with its scope (narrowed by the atomic tests before it), in reverse order.
def xa_air_l_cw_and_scopes(args, env, ctx, acc):
    if (not pairp(args)):
        return acc
    else:
        return xa_air_l_cw_and_scopes(tail(args), head(xa_air_l_cw_refine_atom(head(args), env, ctx)), ctx, cons(cons(head(args), env), acc))

# Prepend frames for reversed `(expr . scope)` pairs, popping every value but the last.
def xa_air_l_cw_push_scoped_rev(rpairs, ks, last_p):
    if (rpairs is None):
        return ks
    else:
        return xa_air_l_cw_push_scoped_rev(tail(rpairs), (
            cons([sym("ev"), head(head(rpairs)), tail(head(rpairs))], ks)
            if al_truthy(last_p)
            else cons([sym("ev"), head(head(rpairs)), tail(head(rpairs))], cons([sym("pop")], ks))
        ), None)

# Prepend frames for reversed `or` operands, projecting each non-final result to its non-nil slot-0 kind.
def xa_air_l_cw_push_or_rev(rargs, env, ks, last_p):
    if (rargs is None):
        return ks
    else:
        return xa_air_l_cw_push_or_rev(tail(rargs), env, cons([sym("ev"), head(rargs), env], (ks if al_truthy(last_p) else cons([sym("one-nonnil")], ks))), None)

# True when some `cond` clause always matches (an unshadowed `t`/`else`/`otherwise` test, or a literal test with a body).
def xa_air_l_cw_cond_has_def(cls, env, fn_sigs):
    if (cls is None):
        return None
    elif (pairp(head(cls)) and
        al_truthy((
            lambda tst:
                al_or(
                    xa_air_l_is_cond_default_p(tst, head(env), fn_sigs),
                    lambda: (pairp(tail(head(cls))) and (numberp(tst) or stringp(tst)))
                )
        )(head(head(cls))))):
        return True
    else:
        return xa_air_l_cw_cond_has_def(tail(cls), env, fn_sigs)

# Prepend the frames of reversed `cond` clauses: a default yields its body (or `t`), a 1-element clause its test value,
# any other clause its body (in the test's then-scope) after the popped test. Malformed clauses yield `'none`.
def xa_air_l_cw_push_cond_rev(rcls, env, ctx, ks):
    if (rcls is None):
        return ks
    else:
        cl = head(rcls)
        fn_sigs = ctx[1]
        return xa_air_l_cw_push_cond_rev(tail(rcls), env, ctx, (
            cons([sym("push"), sym("none")], ks)
            if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl))))
            else (
                lambda tst:
                    (
                        lambda body:
                            (
                                lambda dflt:
                                    (cons([sym("push"), "symbol"], ks) if (al_truthy(dflt) and (body is None)) else (xa_air_l_cw_push_seq(body, env, ks) if al_truthy(dflt) else (cons([sym("ev"), tst, env], cons([sym("one")], ks)) if (body is None) else cons(
                                        [sym("ev"), tst, env],
                                        cons([sym("pop")], xa_air_l_cw_push_seq(body, head(xa_air_l_cw_refine(tst, env, ctx)), ks))
                                    ))))
                            )(al_or(
                                    xa_air_l_is_cond_default_p(tst, head(env), fn_sigs),
                                    lambda: (al_bool((not (body is None))) and (numberp(tst) or stringp(tst)))
                                ))
                    )(tail(cl))
            )(head(cl))
        ))

# Prepend the frames of reversed `case` clauses (keys are literal data; empty bodies yield `nil`).
def xa_air_l_cw_push_case_rev(rcls, env, ks):
    if (rcls is None):
        return ks
    else:
        cl = head(rcls)
        return xa_air_l_cw_push_case_rev(tail(rcls), env, (
            cons([sym("push"), sym("none")], ks)
            if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl))))
            else xa_air_l_cw_push_seq(tail(cl), env, ks)
        ))

# True when some `case` clause is a `t`/`else` default.
def xa_air_l_cw_case_has_def(cls):
    if (cls is None):
        return None
    elif (pairp(head(cls)) and al_truthy(xa_air_l_is_case_default_p(head(head(cls))))):
        return True
    else:
        return xa_air_l_cw_case_has_def(tail(cls))

# Collect `(name rhs)` pairs of a `let` binding list via `xa-air-l-let-bind-name`, or `'bad` for a malformed binding.
def xa_air_l_cw_let_pairs(bs, acc):
    if (bs is None):
        return reverse(acc)
    elif (not pairp(bs)):
        return sym("bad")
    else:
        b0 = xa_air_l_let_bind_name(head(bs))
        if (b0 is None):
            return sym("bad")
        else:
            return xa_air_l_cw_let_pairs(tail(bs), cons(b0, acc))

# Project the names (`which` = 0) or right-hand sides (`which` = 1) of `(name rhs)` binding pairs.
def xa_air_l_cw_pair_col(ps, which, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_air_l_cw_pair_col(tail(ps), which, cons(nth(which, head(ps)), acc))

# Evaluate the next `let*` binding's right-hand side (bound by a `lets` frame), or queue the body once all are bound.
def xa_air_l_cw_lets_step(bs, body, env, ks, vs, ctx):
    if (bs is None):
        return xa_air_l_cw_run(xa_air_l_cw_push_seq(body, env, ks), vs, ctx)
    else:
        b0 = (xa_air_l_let_bind_name(head(bs)) if pairp(bs) else None)
        if (b0 is None):
            return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
        else:
            return xa_air_l_cw_ev(nth(1, b0), env, cons([sym("lets"), head(b0), tail(bs), body, env], ks), vs, ctx)

# Queue the next `->>` step as a call whose last argument is the threaded value already on the kind stack, resolving
# the step head like `xa-air-l-eval-thread-step`.
def xa_air_l_cw_thread(steps, env, ks, vs, ctx):
    if (steps is None):
        return xa_air_l_cw_run(ks, vs, ctx)
    else:
        step = head(steps)
        if (pairp(step) and (not al_truthy(xa_air_proper_list_p(step)))):
            return xa_air_l_cw_run(ks, cons(sym("none"), xa_air_l_cw_drop(vs, 1)), ctx)
        else:
            hd = (head(step) if pairp(step) else step)
            eargs = (tail(step) if pairp(step) else None)
            argc = al_wrap((xa_list_len(eargs) + 1))
            k1 = cons([sym("thread"), tail(steps), env], ks)
            if ((hd is None) or (not symbolp(hd))):
                return xa_air_l_cw_run(xa_air_l_cw_push_args(cons(hd, eargs), env, cons([sym("popn"), al_wrap((argc + 1)), sym("none")], k1)), vs, ctx)
            else:
                hn = symbol_to_string(hd)
                if al_truthy(xa_bi_alias_p(hn)):
                    return xa_air_l_cw_run(xa_air_l_cw_push_args(eargs, env, cons([sym("bit"), xa_bi_name(hn), argc], k1)), vs, ctx)
                elif al_truthy(xa_sb_has_p(hn, head(env))):
                    return xa_air_l_cw_run(xa_air_l_cw_push_args(eargs, env, cons([sym("popn"), argc, sym("none")], k1)), vs, ctx)
                elif al_truthy(xa_sb_has_p(hn, ctx[1])):
                    if al_num_eq(argc, nth(0, xa_sb_get_val(hn, ctx[1]))):
                        return xa_air_l_cw_run(xa_air_l_cw_push_args(eargs, env, cons([sym("callt"), hn, argc], k1)), vs, ctx)
                    else:
                        return xa_air_l_cw_run(xa_air_l_cw_push_args(eargs, env, cons([sym("popn"), argc, sym("none")], k1)), vs, xa_air_l_cw_escape(hn, ctx))
                else:
                    return xa_air_l_cw_run(xa_air_l_cw_push_args(eargs, env, cons([sym("bit"), hn, argc], k1)), vs, ctx)

# Queue a call whose head symbol resolves like `xa-air-l-plan-call-opts`: `__xa_b_` alias, lexical closure, user
# function (a direct call site, or an escape on an arity mismatch), then builtin.
def xa_air_l_cw_ev_call(hn, args, argc, env, ks, vs, ctx):
    if ((al_equal(hn, "vec") or al_equal(hn, "__xa_b_vec")) and
        (not al_truthy(xa_sb_has_p(hn, head(env)))) and
        (al_truthy(xa_bi_alias_p(hn)) or (not al_truthy(xa_sb_has_p(hn, ctx[1])))) and
        (not (xa_air_l_cw_vec_lit_kind(args, argc) is None))):
        return xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons([sym("popn"), argc, xa_air_l_cw_vec_lit_kind(args, argc)], ks)), vs, ctx)
    elif al_truthy(xa_bi_alias_p(hn)):
        return xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons([sym("bi"), xa_bi_name(hn), argc], ks)), vs, ctx)
    elif al_truthy(xa_sb_has_p(hn, head(env))):
        return xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons([sym("popn"), argc, sym("none")], ks)), vs, ctx)
    else:
        sig = xa_sb_get_val(hn, ctx[1])
        if (sig is None):
            return xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons([sym("bi"), hn, argc], ks)), vs, ctx)
        elif al_num_eq(argc, nth(0, sig)):
            return xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons([sym("call"), hn, argc, sig], ks)), vs, ctx)
        else:
            return xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons([sym("popn"), argc, sym("none")], ks)), vs, xa_air_l_cw_escape(hn, ctx))

# True when leading byte `c0` can begin a special form dispatched by `xa-air-l-cw-ev-list`.
def xa_air_l_cw_special_c0_p(c0):
    return (
        al_bool(al_num_eq(c0, 45)) or
        (
            al_bool((c0 >= 95)) and
            (al_bool((c0 <= 119)) and al_bool(al_num_eq(((26174589 >> (al_wrap((c0 - 95)) & 63)) & 1), 1)))
        )
    )

# Element count of a proper list, or -1 for an improper one (xa-air-proper-list-p and xa-list-len in one pass).
def xa_air_l_cw_plen(xs, n: int) -> int:
    if (xs is None):
        return n
    elif pairp(xs):
        return xa_air_l_cw_plen(tail(xs), al_wrap((n + 1)))
    else:
        return -1

# Dispatch a list form, mirroring the special forms of `xa-air-l-eval-call` (anything malformed yields `'none`, since
# lowering rejects it anyway). `e` is a pair, so it is a proper list exactly when its argument list is.
def xa_air_l_cw_ev_list(e, env, ks, vs, ctx):
    return xa_air_l_cw_ev_form(e, xa_air_l_cw_plen(tail(e), 0), env, ks, vs, ctx)

# xa-air-l-cw-ev-list for a form with argument count `argc` (-1 for an improper list).
def xa_air_l_cw_ev_form(e, argc, env, ks, vs, ctx):
    if (argc < 0):
        return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
    else:
        hd = head(e)
        args = tail(e)
        hn = (symbol_to_string(hd) if symbolp(hd) else "")
        c0 = (al_at(hn, 0) if (al_len(hn) > 0) else 0)
        if (not symbolp(hd)):
            return xa_air_l_cw_run(xa_air_l_cw_push_args(e, env, cons([sym("popn"), al_wrap((argc + 1)), sym("none")], ks)), vs, ctx)
        elif (not al_truthy(xa_air_l_cw_special_c0_p(c0))):
            return xa_air_l_cw_ev_call(hn, args, argc, env, ks, vs, ctx)
        elif al_equal(hn, "quote"):
            return xa_air_l_cw_run(ks, cons((xa_air_l_cw_datum_kind(head(args)) if al_num_eq(argc, 1) else sym("none")), vs), ctx)
        elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_vec_lit")):
            k = (
                [sym("r"), head(args), head(args), argc]
                if ((argc >= 1) and
                    numberp(head(args)) and
                    (not f64p(head(args))) and
                    al_truthy(xa_air_l_fixnum_fits(head(args))))
                else [sym("s"), sym("tup"), argc]
            )
            return xa_air_l_cw_run(ks, cons(k, vs), ctx)
        elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_uniq")):
            if (argc >= 2):
                return xa_air_l_cw_ev(nth(1, args), env, ks, vs, ctx)
            else:
                return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
        elif al_equal(hn, "lambda"):
            if ((argc < 2) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            else:
                lsq = xa_air_l_scan_setq_names(tail(args))
                lvm = (head(env) if (lsq is None) else xa_air_l_cw_forget(map_keys(lsq), head(env)))
                br = xa_air_l_cw_bind_unknown(head(args), cons(lvm, lsq), ctx)
                return xa_air_l_cw_run(xa_air_l_cw_push_seq(tail(args), head(br), cons([sym("popn"), 1, "closure"], ks)), vs, tail(br))
        elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_while")):
            return xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons([sym("popn"), argc, sym("none")], ks)), vs, ctx)
        elif al_equal(hn, "values"):
            return xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons([sym("values"), argc], ks)), vs, ctx)
        elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_setq")):
            if al_num_eq(argc, 2):
                return xa_air_l_cw_ev(nth(1, args), env, cons([sym("popn"), 1, sym("none")], ks), vs, ctx)
            else:
                return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
        elif (al_num_eq(c0, 95) and
            (al_equal(hn, "__xa_raw_f64_struct") or al_equal(hn, "__xa_raw_i64_struct"))):
            if (argc < 1):
                return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            else:
                return xa_air_l_cw_run(xa_air_l_cw_push_args(tail(args), env, cons(
                    [
                        sym("popn"),
                        al_wrap((argc - 1)),
                        xa_air_l_cw_raw_ctor_kind(al_equal(hn, "__xa_raw_f64_struct"), args, argc)
                    ],
                    ks
                )), vs, ctx)
        elif (al_num_eq(c0, 95) and al_equal(hn, "__xa_raw_f64_ref")):
            if al_num_eq(argc, 2):
                return xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons([sym("rawref"), nth(1, args)], ks)), vs, ctx)
            else:
                return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
        elif (al_num_eq(c0, 95) and
            (al_equal(hn, "__xa_raw_i64_ref") or
                al_equal(hn, "__xa_plain_vec_p") or
                al_equal(hn, "__xa_raw_f64_struct_p") or
                al_equal(hn, "__xa_raw_i64_struct_p") or
                al_equal(hn, "__xa_lam_ret"))):
            return xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons([sym("popn"), argc, sym("none")], ks)), vs, ctx)
        elif al_equal(hn, "->>"):
            if (argc < 1):
                return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            else:
                return xa_air_l_cw_ev(head(args), env, cons([sym("thread"), tail(args), env], ks), vs, ctx)
        elif (al_equal(hn, "progn") or al_equal(hn, "with-arena")):
            return xa_air_l_cw_run(xa_air_l_cw_push_seq(args, env, ks), vs, ctx)
        elif al_equal(hn, "let"):
            ps = (
                xa_air_l_cw_let_pairs(head(args), None)
                if (pairp(args) and al_truthy(xa_air_proper_list_p(head(args))))
                else sym("bad")
            )
            if al_eq(ps, sym("bad")):
                return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            else:
                return xa_air_l_cw_run(xa_air_l_cw_push_args(xa_air_l_cw_pair_col(ps, 1, None), env, cons([sym("letb"), xa_air_l_cw_pair_col(ps, 0, None), tail(args), env], ks)), vs, ctx)
        elif al_equal(hn, "let*"):
            if (pairp(args) and al_truthy(xa_air_proper_list_p(head(args)))):
                return xa_air_l_cw_lets_step(head(args), tail(args), env, ks, vs, ctx)
            else:
                return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
        elif al_equal(hn, "if"):
            if ((argc < 2) or (argc > 3)):
                return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            else:
                rf = xa_air_l_cw_refine(nth(0, args), env, ctx)
                return xa_air_l_cw_ev(nth(0, args), env, cons(
                    [sym("pop")],
                    cons(
                        [sym("ev"), nth(1, args), head(rf)],
                        cons(
                            ([sym("ev"), nth(2, args), tail(rf)] if al_num_eq(argc, 3) else [sym("push"), "nil"]),
                            cons([sym("join"), 2], ks)
                        )
                    )
                ), vs, ctx)
        elif al_equal(hn, "cond"):
            hasdef = xa_air_l_cw_cond_has_def(args, env, ctx[1])
            tail_2 = (
                cons([sym("join"), argc], ks)
                if al_truthy(hasdef)
                else cons([sym("push"), "nil"], cons([sym("join"), al_wrap((argc + 1))], ks))
            )
            return xa_air_l_cw_run(xa_air_l_cw_push_cond_rev(reverse(args), env, ctx, tail_2), vs, ctx)
        elif al_equal(hn, "case"):
            if (argc < 1):
                return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            else:
                cls = tail(args)
                ncl = xa_list_len(cls)
                tail_2 = (
                    cons([sym("join"), ncl], ks)
                    if al_truthy(xa_air_l_cw_case_has_def(cls))
                    else cons([sym("push"), "nil"], cons([sym("join"), al_wrap((ncl + 1))], ks))
                )
                return xa_air_l_cw_ev(head(args), env, cons([sym("pop")], xa_air_l_cw_push_case_rev(reverse(cls), env, tail_2)), vs, ctx)
        elif al_equal(hn, "and"):
            if (args is None):
                return xa_air_l_cw_run(ks, cons("symbol", vs), ctx)
            elif (tail(args) is None):
                return xa_air_l_cw_ev(head(args), env, ks, vs, ctx)
            else:
                return xa_air_l_cw_run(xa_air_l_cw_push_scoped_rev(xa_air_l_cw_and_scopes(args, env, ctx, None), cons([sym("push"), "nil"], cons([sym("join"), 2], ks)), True), vs, ctx)
        elif al_equal(hn, "or"):
            if (args is None):
                return xa_air_l_cw_run(ks, cons("nil", vs), ctx)
            else:
                return xa_air_l_cw_run(xa_air_l_cw_push_or_rev(reverse(args), env, cons([sym("join"), argc], ks), True), vs, ctx)
        elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
            if ((argc < 2) or (not al_truthy(xa_air_proper_list_p(head(args))))):
                return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            else:
                return xa_air_l_cw_ev(nth(1, args), env, cons([sym("mvbind"), head(args), tail(tail(args)), env], ks), vs, ctx)
        elif al_equal(hn, "catch-return"):
            return xa_air_l_cw_run(xa_air_l_cw_push_seq(args, env, cons([sym("popn"), 1, sym("none")], ks)), vs, ctx)
        elif al_equal(hn, "return-val"):
            return xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons([sym("popn"), argc, sym("bot")], ks)), vs, ctx)
        elif (al_equal(hn, "def") or
            al_equal(hn, "def-") or
            al_equal(hn, "defun") or
            al_equal(hn, "defun-local") or
            al_equal(hn, "export")):
            return xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
        else:
            return xa_air_l_cw_ev_call(hn, args, argc, env, ks, vs, ctx)

# Evaluate one AST expression of the closed-world walk: push its kind, or the frames computing it, and resume.
def xa_air_l_cw_ev(e, env, ks, vs, ctx):
    if (e is None):
        return xa_air_l_cw_run(ks, cons("nil", vs), ctx)
    elif symbolp(e):
        nm = symbol_to_string(e)
        vk = (None if al_truthy(xa_bi_alias_p(nm)) else xa_sb_get_val(nm, head(env)))
        if (not (vk is None)):
            return xa_air_l_cw_run(ks, cons(vk, vs), ctx)
        else:
            r = xa_air_l_cw_sym_kind(e, env, ctx)
            return xa_air_l_cw_run(ks, cons(head(r), vs), tail(r))
    elif pairp(e):
        return xa_air_l_cw_ev_list(e, env, ks, vs, ctx)
    else:
        return xa_air_l_cw_run(ks, cons(xa_air_l_cw_datum_kind(e), vs), ctx)

# Elementwise AND of a candidate's guard proofs with whether each argument kind satisfies its parameter's guard.
def xa_air_l_cw_and_proofs(pg, kinds, old, acc):
    if (pg is None):
        return reverse(acc)
    else:
        ok = (
            (
                (
                    True
                    if (head(pg) is None)
                    else xa_air_l_cw_sat_p((xa_air_l_cw_k1(head(kinds)) if pairp(kinds) else sym("none")), head(pg))
                )
                if al_truthy(head(old))
                else None
            )
            if pairp(old)
            else None
        )
        return xa_air_l_cw_and_proofs(tail(pg), (tail(kinds) if pairp(kinds) else None), (tail(old) if pairp(old) else None), cons((True if al_truthy(ok) else None), acc))

# Record one direct call of `nm` with argument kinds `kinds` (in order) against its guard proofs.
def xa_air_l_cw_record(nm, kinds, ctx):
    pg = xa_sb_get_val(nm, ctx[0])
    if (pg is None):
        return ctx
    elif al_truthy(xa_sb_has_p(nm, ctx[3])):
        if (ctx[7] is None):
            return ctx
        else:
            return xa_air_l_cw_ctx_set_logged(ctx, 2, ctx[2], cons(sym("rec"), cons(nm, kinds)))
    else:
        return xa_air_l_cw_ctx_set_logged(ctx, 2, xa_sb_put(nm, xa_air_l_cw_and_proofs(pg, kinds, xa_sb_get_val(nm, ctx[2]), None), ctx[2]), cons(sym("rec"), cons(nm, kinds)))

# Single-value views of a kind list (builtin arguments).
def xa_air_l_cw_k1_all(ks, acc):
    if (ks is None):
        return reverse(acc)
    else:
        return xa_air_l_cw_k1_all(tail(ks), cons(xa_air_l_cw_k1(head(ks)), acc))

# True for the builtins whose xa-air-l-cw-bi-kind result reads their argument kinds (`vec-set`, `put`, `at`) or count
# (`list`, `vec`); every other builtin's result kind depends on its name alone.
def xa_air_l_cw_bi_dep_p(bn):
    return (
        al_equal(bn, "put") or
        (
            al_equal(bn, "at") or
            (al_equal(bn, "list") or (al_equal(bn, "vec") or al_equal(bn, "vec-set")))
        )
    )

# Result kind of a builtin outside xa-air-l-cw-bi-dep-p through the context's per-module memo (result kinds are never
# nil, so a nil read is a miss). Returns `(kind . ctx)`.
def xa_air_l_cw_bi_memo(bn, ctx):
    hit = xa_sb_get_val(bn, ctx[8])
    if (not (hit is None)):
        return cons(hit, ctx)
    else:
        k = xa_air_l_cw_bi_kind(bn, 0, None)
        return cons(k, xa_air_l_cw_ctx_set(ctx, 8, xa_sb_put(bn, k, ctx[8])))

# Frame interpreter of the closed-world walk over the continuation stack `ks` and kind stack `vs`, returning the final
# `(vs . ctx)`; `ctx` is the closed-world context of xa-air-l-cw-ctx-set.
def xa_air_l_cw_run(ks, vs, ctx):
    if (ks is None):
        return cons(vs, ctx)
    else:
        fr = head(ks)
        rem = tail(ks)
        tag = head(fr)
        if al_eq(tag, sym("ev")):
            d = tail(fr)
            return xa_air_l_cw_ev(head(d), head(tail(d)), rem, vs, ctx)
        elif al_eq(tag, sym("evs")):
            d = tail(fr)
            xs = head(d)
            env = tail(d)
            return xa_air_l_cw_ev(head(xs), env, (cons(cons(sym("evs"), cons(tail(xs), env)), rem) if pairp(tail(xs)) else rem), vs, ctx)
        elif al_eq(tag, sym("pop")):
            return xa_air_l_cw_run(rem, tail(vs), ctx)
        elif al_eq(tag, sym("push")):
            return xa_air_l_cw_run(rem, cons(head(tail(fr)), vs), ctx)
        elif al_eq(tag, sym("one")):
            return xa_air_l_cw_run(rem, cons(xa_air_l_cw_k1(head(vs)), tail(vs)), ctx)
        elif al_eq(tag, sym("one-nonnil")):
            return xa_air_l_cw_run(rem, cons(xa_air_l_cw_nonnil(head(vs)), tail(vs)), ctx)
        elif al_eq(tag, sym("popn")):
            d = tail(fr)
            return xa_air_l_cw_run(rem, cons(head(tail(d)), xa_air_l_cw_drop(vs, head(d))), ctx)
        elif al_eq(tag, sym("join")):
            pr = xa_air_l_cw_pop_join(vs, head(tail(fr)), sym("bot"))
            return xa_air_l_cw_run(rem, cons(head(pr), tail(pr)), ctx)
        elif al_eq(tag, sym("bi")):
            d = tail(fr)
            bn = head(d)
            n = head(tail(d))
            if al_truthy(xa_air_l_cw_bi_dep_p(bn)):
                pr = xa_air_l_cw_take(vs, n, None)
                return xa_air_l_cw_run(rem, cons(xa_air_l_cw_bi_kind(bn, n, xa_air_l_cw_k1_all(head(pr), None)), tail(pr)), ctx)
            else:
                mk = xa_air_l_cw_bi_memo(bn, ctx)
                return xa_air_l_cw_run(rem, cons(head(mk), xa_air_l_cw_drop(vs, n)), tail(mk))
        elif al_eq(tag, sym("bit")):
            if al_truthy(xa_air_l_cw_bi_dep_p(nth(1, fr))):
                pr = xa_air_l_cw_take(vs, al_wrap((nth(2, fr) - 1)), None)
                prev = (head(tail(pr)) if pairp(tail(pr)) else sym("none"))
                return xa_air_l_cw_run(rem, cons(
                    xa_air_l_cw_bi_kind(nth(1, fr), nth(2, fr), xa_air_l_cw_k1_all(xa_append_fast(head(pr), [prev]), None)),
                    xa_air_l_cw_drop(tail(pr), 1)
                ), ctx)
            else:
                mk = xa_air_l_cw_bi_memo(nth(1, fr), ctx)
                return xa_air_l_cw_run(rem, cons(head(mk), xa_air_l_cw_drop(vs, nth(2, fr))), tail(mk))
        elif al_eq(tag, sym("call")):
            d = tail(fr)
            nm = head(d)
            pr = xa_air_l_cw_take(vs, head(tail(d)), None)
            rk = xa_sb_get_val(nm, ctx[4])
            return xa_air_l_cw_run(rem, cons(xa_air_l_cw_ret_kind_rk(head(tail(tail(d))), rk), tail(pr)), xa_air_l_cw_note_call_rk(nm, al_bool((not (rk is None))), xa_air_l_cw_record(nm, head(pr), ctx)))
        elif al_eq(tag, sym("callt")):
            pr = xa_air_l_cw_take(vs, al_wrap((nth(2, fr) - 1)), None)
            prev = (head(tail(pr)) if pairp(tail(pr)) else sym("none"))
            return xa_air_l_cw_run(rem, cons(xa_air_l_cw_ret_kind(nth(1, fr), ctx), xa_air_l_cw_drop(tail(pr), 1)), xa_air_l_cw_note_call(nth(1, fr), xa_air_l_cw_record(nth(1, fr), xa_append_fast(head(pr), [prev]), ctx)))
        elif al_eq(tag, sym("values")):
            pr = xa_air_l_cw_take(vs, nth(1, fr), None)
            return xa_air_l_cw_run(rem, cons(cons(sym("mv"), xa_air_l_cw_k1_all(head(pr), None)), tail(pr)), ctx)
        elif al_eq(tag, sym("rawref")):
            obj = xa_air_l_cw_k1(nth(1, vs))
            idx = nth(1, fr)
            return xa_air_l_cw_run(rem, cons(
                (sym("bot") if al_eq(obj, sym("bot")) else (sym("none") if (not (numberp(idx) and (not f64p(idx)) and al_truthy(xa_air_l_fixnum_fits(idx)) and (idx >= 1))) else ("f64" if (al_equal(obj, "raw-f64-struct") or
                    (al_truthy(xa_air_l_cw_st_p(obj)) and al_equal(xa_air_l_cw_st_base(obj), "raw-f64-struct"))) else sym("none")))),
                xa_air_l_cw_drop(vs, 2)
            ), ctx)
        elif al_eq(tag, sym("letb")):
            names = nth(1, fr)
            pr = xa_air_l_cw_take(vs, xa_list_len(names), None)
            br = xa_air_l_cw_bind_all(names, head(pr), nth(3, fr), ctx)
            return xa_air_l_cw_run(xa_air_l_cw_push_seq(nth(2, fr), head(br), rem), tail(pr), tail(br))
        elif al_eq(tag, sym("lets")):
            br = xa_air_l_cw_bind(nth(1, fr), head(vs), nth(4, fr), ctx)
            return xa_air_l_cw_lets_step(nth(2, fr), nth(3, fr), head(br), rem, tail(vs), tail(br))
        elif al_eq(tag, sym("mvbind")):
            br = xa_air_l_cw_bind_mv(nth(1, fr), head(vs), nth(3, fr), ctx)
            return xa_air_l_cw_run(xa_air_l_cw_push_seq(nth(2, fr), head(br), rem), tail(vs), tail(br))
        elif al_eq(tag, sym("thread")):
            return xa_air_l_cw_thread(nth(1, fr), nth(2, fr), rem, vs, ctx)
        else:
            return xa_air_l_cw_run(rem, vs, ctx)

# Map each parameter's source name to its runtime guard kind (unknown when unguarded or reassigned by `__xa_setq`).
def xa_air_l_cw_param_env(rnames, pguards, sq, vm):
    if (not pairp(rnames)):
        return vm
    else:
        nm = head(rnames)
        g = (head(pguards) if pairp(pguards) else None)
        k = (sym("none") if ((g is None) or ((not (sq is None)) and al_truthy(xa_sb_has_p(nm, sq)))) else g)
        return xa_air_l_cw_param_env(tail(rnames), (tail(pguards) if pairp(pguards) else None), sq, xa_sb_put(nm, k, vm))

# Mark candidates shadowed by a definition's parameter names as escaped.
def xa_air_l_cw_mark_names(rnames, ctx):
    if (not pairp(rnames)):
        return ctx
    else:
        return xa_air_l_cw_mark_names(tail(rnames), (xa_air_l_cw_escape(head(rnames), ctx) if stringp(head(rnames)) else ctx))

# Walk one definition body with its parameters' guard kinds in scope, returning `(body-kind . ctx)`. `sq` is the
# body's `__xa_setq` name set (xa-air-l-scan-setq-names), computed once so repeated fixpoint walks reuse it.
def xa_air_l_cw_walk_def_sq(d, sq, ctx):
    body = nth(4, d)
    rnames = nth(9, d)
    env = cons(xa_air_l_cw_param_env(rnames, xa_air_l_cw_guards(d), sq, {}), sq)
    r = xa_air_l_cw_run(xa_air_l_cw_push_seq(body, env, None), None, xa_air_l_cw_mark_names(rnames, ctx))
    return cons((head(head(r)) if pairp(head(r)) else sym("none")), tail(r))

# Record every definition's direct calls and escapes (the final pass, with converged return kinds); returns
# `(ctx . body-kinds)` (a name defined twice gets the unknown kind). `sqs` lists each definition's setq name set.
def xa_air_l_cw_scan_defs(defs, sqs, ctx, bks):
    if (defs is None):
        return cons(ctx, bks)
    else:
        r = xa_air_l_cw_walk_def_sq(head(defs), head(sqs), ctx)
        nm = nth(0, head(defs))
        return xa_air_l_cw_scan_defs(tail(defs), tail(sqs), tail(r), (bks if (not stringp(nm)) else (xa_sb_put(nm, sym("none"), bks) if al_truthy(xa_sb_has_p(nm, bks)) else xa_sb_put(nm, head(r), bks))))

# The setq name set (xa-air-l-scan-setq-names) of every definition body, in definition order.
def xa_air_l_cw_setq_sets(defs, acc):
    if (defs is None):
        return reverse(acc)
    else:
        return xa_air_l_cw_setq_sets(tail(defs), cons(xa_air_l_scan_setq_names(nth(4, head(defs))), acc))

# Def records with optional field 12 (struct guard info, used only by this analysis) dropped.
def xa_air_l_cw_strip_defs(defs, acc):
    if (defs is None):
        return reverse(acc)
    else:
        return xa_air_l_cw_strip_defs(tail(defs), cons(xa_air_l_cw_first_n(head(defs), 12, None), acc))

# Definitions whose call results are inferred from their bodies: neither the entry function nor return-guarded.
# Maps each such name to `(def . setq-set)` (`sqs` lists the setq sets of `defs`).
def xa_air_l_cw_infer_defs(defs, sqs, dm, acc):
    if (defs is None):
        return cons(dm, reverse(acc))
    else:
        d = head(defs)
        if ((not (nth(5, d) is None)) or
            pairp(nth(7, d)) or
            (not stringp(nth(0, d))) or
            al_truthy(xa_sb_has_p(nth(0, d), dm))):
            return xa_air_l_cw_infer_defs(tail(defs), tail(sqs), dm, acc)
        else:
            return xa_air_l_cw_infer_defs(tail(defs), tail(sqs), xa_sb_put(nth(0, d), cons(d, head(sqs)), dm), cons(nth(0, d), acc))

# Seed every inferred definition's return kind to `'bot` (least fixpoint start).
def xa_air_l_cw_bot_kinds(names, acc):
    if (names is None):
        return acc
    else:
        return xa_air_l_cw_bot_kinds(tail(names), xa_sb_put(head(names), sym("bot"), acc))

# Push the forms of a body sequence onto the tail-self worklist as `(form . tail-p)` items: the last proper element
# with flag `tl`, every other element (an improper tail atom included) non-tail.
def xa_air_l_cw_tself_seq(forms, tl, stk):
    if (forms is None):
        return stk
    elif (not pairp(forms)):
        return cons(cons(forms, None), stk)
    elif (tail(forms) is None):
        return cons(cons(head(forms), tl), stk)
    else:
        return xa_air_l_cw_tself_seq(tail(forms), tl, cons(cons(head(forms), None), stk))

# Push every element of a (possibly improper) list onto the tail-self worklist as non-tail.
def xa_air_l_cw_tself_all(xs, stk):
    if (xs is None):
        return stk
    elif (not pairp(xs)):
        return cons(cons(xs, None), stk)
    else:
        return xa_air_l_cw_tself_all(tail(xs), cons(cons(head(xs), None), stk))

# Push the clauses of a `cond` (test non-tail, body tail `tl`; a test-only or malformed clause wholly non-tail).
def xa_air_l_cw_tself_cond(cls, tl, stk):
    if (not pairp(cls)):
        return xa_air_l_cw_tself_all(cls, stk)
    else:
        cl = head(cls)
        return xa_air_l_cw_tself_cond(tail(cls), tl, (
            cons(cons(head(cl), None), xa_air_l_cw_tself_seq(tail(cl), tl, stk))
            if (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)) and pairp(tail(cl)))
            else cons(cons(cl, None), stk)
        ))

# Push the clauses of a `case` (literal keys skipped, body tail `tl`; a malformed clause wholly non-tail).
def xa_air_l_cw_tself_case(cls, tl, stk):
    if (not pairp(cls)):
        return xa_air_l_cw_tself_all(cls, stk)
    else:
        cl = head(cls)
        return xa_air_l_cw_tself_case(tail(cls), tl, (
            xa_air_l_cw_tself_seq(tail(cl), tl, stk)
            if (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)))
            else cons(cons(cl, None), stk)
        ))

# Worklist of xa-air-l-cw-tail-self-p over `(form . tail-p)` items; nil at the first use of `self` that is not the head
# of a tail-position call.
def xa_air_l_cw_tself_loop(stk, self):
    if (stk is None):
        return True
    else:
        it = head(stk)
        e = head(it)
        tl = tail(it)
        rem = tail(stk)
        if al_eq(e, self):
            return None
        elif (not pairp(e)):
            return xa_air_l_cw_tself_loop(rem, self)
        elif (not al_truthy(xa_air_proper_list_p(e))):
            return xa_air_l_cw_tself_loop(xa_air_l_cw_tself_all(e, rem), self)
        else:
            hd = head(e)
            args = tail(e)
            argc = xa_list_len(tail(e))
            if al_eq(hd, self):
                if al_truthy(tl):
                    return xa_air_l_cw_tself_loop(xa_air_l_cw_tself_all(args, rem), self)
                else:
                    return None
            elif al_eq(hd, sym("quote")):
                return xa_air_l_cw_tself_loop(rem, self)
            elif (al_eq(hd, sym("if")) and (al_num_eq(argc, 2) or al_num_eq(argc, 3))):
                return xa_air_l_cw_tself_loop(cons(cons(head(args), None), xa_air_l_cw_tself_seq_all(tail(args), tl, rem)), self)
            elif al_eq(hd, sym("cond")):
                return xa_air_l_cw_tself_loop(xa_air_l_cw_tself_cond(args, tl, rem), self)
            elif (al_eq(hd, sym("case")) and (argc >= 1)):
                return xa_air_l_cw_tself_loop(cons(cons(head(args), None), xa_air_l_cw_tself_case(tail(args), tl, rem)), self)
            elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("let*"))) and (argc >= 1)):
                return xa_air_l_cw_tself_loop(xa_air_l_cw_tself_binds(head(args), xa_air_l_cw_tself_seq(tail(args), tl, rem)), self)
            elif ((al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))) and (argc >= 2)):
                return xa_air_l_cw_tself_loop(xa_air_l_cw_tself_all(head(args), cons(cons(nth(1, args), None), xa_air_l_cw_tself_seq(tail(tail(args)), tl, rem))), self)
            elif (al_eq(hd, sym("progn")) or
                al_eq(hd, sym("with-arena")) or
                al_eq(hd, sym("and")) or
                al_eq(hd, sym("or"))):
                return xa_air_l_cw_tself_loop(xa_air_l_cw_tself_seq(args, tl, rem), self)
            else:
                return xa_air_l_cw_tself_loop(xa_air_l_cw_tself_all(e, rem), self)

# Push every element of each `let` binding (name, type and right-hand side alike) onto the tail-self worklist as
# non-tail, so a binding is never mistaken for a form headed by its name.
def xa_air_l_cw_tself_binds(bs, stk):
    if (not pairp(bs)):
        if (bs is None):
            return stk
        else:
            return cons(cons(bs, None), stk)
    elif pairp(head(bs)):
        return xa_air_l_cw_tself_binds(tail(bs), xa_air_l_cw_tself_all(head(bs), stk))
    else:
        return xa_air_l_cw_tself_binds(tail(bs), cons(cons(head(bs), None), stk))

# Push every element of a list onto the tail-self worklist with flag `tl` (both `if` branches).
def xa_air_l_cw_tself_seq_all(xs, tl, stk):
    if pairp(xs):
        return xa_air_l_cw_tself_seq_all(tail(xs), tl, cons(cons(head(xs), tl), stk))
    else:
        return stk

# True when every occurrence of definition `nm`'s name in its body heads a call in tail position. The walk then joins
# the definition's own kind into the body kind and nowhere else (no argument, binding or test sees it), so when the
# new kind `nk` is single-valued (every joined kind then is: an `mv` operand keeps a join `mv` unless `'none` absorbs
# it) the semilattice laws give `F(nk) = F(old) = nk`: a re-walk caused only by that change logs the same body kind
# and events and changes nothing, so xa-air-l-cw-fix skips it.
def xa_air_l_cw_tail_self_p(nm, body):
    return xa_air_l_cw_tself_loop(xa_air_l_cw_tself_seq(body, True, None), string_to_symbol(nm))

# Copy of a name list without `nm`.
def xa_air_l_cw_drop_name(names, nm, acc):
    if (names is None):
        return reverse(acc)
    elif al_equal(head(names), nm):
        return xa_air_l_cw_drop_name(tail(names), nm, acc)
    else:
        return xa_air_l_cw_drop_name(tail(names), nm, cons(head(names), acc))

# Queue each caller in a caller set that is not already queued; returns `(queue . queued-set)`.
def xa_air_l_cw_enqueue(names, q, qs):
    if (names is None):
        return cons(q, qs)
    elif al_truthy(xa_sb_has_p(head(names), qs)):
        return xa_air_l_cw_enqueue(tail(names), q, qs)
    else:
        return xa_air_l_cw_enqueue(tail(names), cons(head(names), q), xa_sb_put(head(names), True, qs))

# Worklist least fixpoint of the inferred return kinds: re-walk a queued definition, join its body kind into its
# return kind, and re-queue its callers when that grows. `fuel` bounds the walks; on exhaustion every inferred kind
# becomes unknown (sound). Returns `(ctx . logs)`: `logs` maps each walked name to `(body-kind . events)` of its last
# walk (escape and call events in walk order), or is nil when the fuel ran out.
def xa_air_l_cw_fix(q, qs, dm, ctx, fuel, logs):
    if (q is None):
        return cons(ctx, logs)
    elif (fuel <= 0):
        return cons(xa_air_l_cw_ctx_set(ctx, 4, xa_air_l_cw_none_kinds(map_keys(ctx[4]), ctx[4])), None)
    else:
        nm = head(q)
        qs1 = map_del(qs, nm)
        de = xa_sb_get_val(nm, dm)
        r = xa_air_l_cw_walk_def_sq(head(de), tail(de), xa_air_l_cw_ctx_set(xa_air_l_cw_ctx_set(ctx, 6, nm), 7, [sym("log")]))
        ctx1 = xa_air_l_cw_ctx_set(tail(r), 7, None)
        nlogs = xa_sb_put(nm, cons(head(r), reverse(tail(tail(r)[7]))), logs)
        old = xa_sb_get_val(nm, ctx1[4])
        nk = xa_air_l_cw_join(old, head(r))
        if al_equal(nk, old):
            return xa_air_l_cw_fix(tail(q), qs1, dm, ctx1, al_wrap((fuel - 1)), nlogs)
        else:
            ctx2 = xa_air_l_cw_ctx_set(ctx1, 4, xa_sb_put(nm, nk, ctx1[4]))
            cs = xa_sb_get_val(nm, ctx2[5])
            ks = (None if (cs is None) else map_keys(cs))
            eq1 = xa_air_l_cw_enqueue((
                xa_air_l_cw_drop_name(ks, nm, None)
                if (al_truthy(xa_sb_has_p(nm, cs)) and
                    (not al_truthy(xa_air_l_cw_mv_p(nk))) and
                    al_truthy(xa_air_l_cw_tail_self_p(nm, nth(4, head(de)))))
                else ks
            ), tail(q), qs1)
            return xa_air_l_cw_fix(head(eq1), tail(eq1), dm, ctx2, al_wrap((fuel - 1)), nlogs)

# Replays one walk's escape and call events (xa-air-l-cw-escape / xa-air-l-cw-record, in walk order) into `ctx`.
def xa_air_l_cw_replay(evs, ctx):
    if (evs is None):
        return ctx
    elif al_eq(head(head(evs)), sym("esc")):
        return xa_air_l_cw_replay(tail(evs), xa_air_l_cw_escape(tail(head(evs)), ctx))
    else:
        return xa_air_l_cw_replay(tail(evs), xa_air_l_cw_record(head(tail(head(evs))), tail(tail(head(evs))), ctx))

# xa-air-l-cw-scan-defs reusing the fixpoint: when the worklist drains, the last walk of every inferred definition
# already saw the final return kinds (any later change would have re-queued it), so its body kind and its escape and
# call events equal those of a fresh walk, and replaying the events in definition order reproduces the scan. Other
# definitions (entry, return-guarded, a repeated name) are walked as before.
def xa_air_l_cw_scan_logged(defs, sqs, dm, logs, ctx, bks):
    if (defs is None):
        return cons(ctx, bks)
    else:
        d = head(defs)
        nm = nth(0, d)
        lg = (xa_sb_get_val(nm, logs) if stringp(nm) else None)
        de = (None if (lg is None) else xa_sb_get_val(nm, dm))
        r = (
            cons(head(lg), xa_air_l_cw_replay(tail(lg), ctx))
            if (pairp(de) and al_eq(head(de), d))
            else xa_air_l_cw_walk_def_sq(d, head(sqs), ctx)
        )
        return xa_air_l_cw_scan_logged(tail(defs), tail(sqs), dm, logs, tail(r), (bks if (not stringp(nm)) else (xa_sb_put(nm, sym("none"), bks) if al_truthy(xa_sb_has_p(nm, bks)) else xa_sb_put(nm, head(r), bks))))

# Map every inferred return kind to unknown.
def xa_air_l_cw_none_kinds(names, acc):
    if (names is None):
        return acc
    else:
        return xa_air_l_cw_none_kinds(tail(names), xa_sb_put(head(names), sym("none"), acc))

# Names the runtime or toolchain may invoke directly (stdlib hooks, `pvec` helpers, the CLI entry, `__xa_b_` aliases).
def xa_air_l_cw_hook_name_p(nm: str) -> bool:
    return al_or(
        xa_bi_alias_p(nm),
        lambda: (
            (al_bool((al_len(nm) >= 7)) and al_equal(al_sub(nm, 0, 7), "xa-std-")) or
            (
                (al_bool((al_len(nm) >= 4)) and al_equal(al_sub(nm, 0, 4), "pvec")) or
                al_equal(nm, "xa-cli-main")
            )
        )
    )

# A definition's parameter guard kinds: scalar `h.check` kinds, plus struct kinds for parameters whose struct guard
# wraps the body (def field 12, `(body3 use-params ptypes sdescs)`, present only for struct-guarded definitions).
def xa_air_l_cw_guards(d):
    sg = (nth(12, d) if (xa_list_len(d) > 12) else None)
    if (sg is None):
        return nth(6, d)
    else:
        return xa_air_l_cw_guards_loop(nth(6, d), nth(3, sg), None)

# Zip scalar parameter guards with struct guard descriptors (a scalar guard wins; there is never both).
def xa_air_l_cw_guards_loop(pg, sd, acc):
    if ((pg is None) and (sd is None)):
        return reverse(acc)
    else:
        g = (head(pg) if pairp(pg) else None)
        d = (head(sd) if pairp(sd) else None)
        k = (g if (not (g is None)) else (None if (d is None) else (lambda dk: (None if al_eq(dk, sym("none")) else dk))(xa_air_l_cw_desc_kind(d))))
        return xa_air_l_cw_guards_loop((tail(pg) if pairp(pg) else None), (tail(sd) if pairp(sd) else None), cons(k, acc))

# Candidates: non-entry `def-` functions (never hook names, never named by an explicit `(export ...)`, which makes
# them resolvable by `--call`) with at least one scalar or struct parameter guard, mapped to their guard kind lists.
def xa_air_l_cw_cands(defs, locals, exports, tfn, acc):
    if (defs is None):
        return acc
    else:
        d = head(defs)
        nm = nth(0, d)
        local_p = (xa_sb_get_val(nm, locals) if stringp(nm) else None)
        keep = (
            (
                al_bool((nth(5, d) is None)) and
                (
                    al_bool((not al_equal(nm, tfn))) and
                    (
                        al_bool((not al_truthy(xa_air_l_cw_hook_name_p(nm)))) and
                        (
                            al_bool((not al_truthy(xa_sb_has_p(nm, exports)))) and
                            al_bool((not al_truthy(xa_sb_has_p(nm, acc))))
                        )
                    )
                )
            )
            if al_truthy(local_p)
            else None
        )
        guards = (xa_air_l_cw_guards(d) if al_truthy(keep) else None)
        return xa_air_l_cw_cands(tail(defs), locals, exports, tfn, (
            xa_sb_put(nm, guards, acc)
            if (al_truthy(keep) and (al_truthy(xa_air_l_has_nonnil_p(guards)) or pairp(nth(7, d))))
            else acc
        ))

# Set of the explicitly exported function names (`(export ...)` entries, as strings).
def xa_air_l_cw_export_set(names, acc):
    if (not pairp(names)):
        return acc
    elif stringp(head(names)):
        return xa_air_l_cw_export_set(tail(names), xa_sb_put(head(names), True, acc))
    elif (symbolp(head(names)) and (not (head(names) is None))):
        return xa_air_l_cw_export_set(tail(names), xa_sb_put(symbol_to_string(head(names)), True, acc))
    else:
        return xa_air_l_cw_export_set(tail(names), acc)

# Seed every candidate's guard proofs to all-true (one slot per parameter).
def xa_air_l_cw_init_proofs(names, cands, acc):
    if (names is None):
        return acc
    else:
        return xa_air_l_cw_init_proofs(tail(names), cands, xa_sb_put(head(names), xa_air_l_cw_trues(xa_sb_get_val(head(names), cands), None), acc))

# One `t` per element of `xs`.
def xa_air_l_cw_trues(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_air_l_cw_trues(tail(xs), cons(True, acc))

# Imported fact for guard kind `g`: `fix`, `(kind K)` for a concrete AIR kind, or nil for the `int`/`list`/`number`
# unions, whose values span several kinds (a fixnum-only `fix` fact on an `int` would let a BigInt be read as one).
def xa_air_l_cw_kind_fact(g):
    if al_equal(g, "fix"):
        return "fix"
    elif al_truthy(xa_air_l_gk_int_p(g)):
        return None
    elif (not (xa_air_kind_info(g) is None)):
        return ["kind", g]
    else:
        return None

# Drop each proven guard of the guard kinds `cg` (a nil slot in the scalar guards `pg`; a struct/tuple/opt guard is
# dropped by `xa-air-l-cw-rewrap-body`) and move its AIR kind onto the parameter spec as a fact (none for nullable `O`);
# returns `(params . pguards)`.
def xa_air_l_cw_rewrite_params(ps, cg, pg, proofs, pacc, gacc):
    if (ps is None):
        return cons(reverse(pacc), reverse(gacc))
    else:
        p = head(ps)
        g = (head(cg) if pairp(cg) else None)
        ok = ((head(proofs) if pairp(proofs) else None) if (not (g is None)) else None)
        f = (None if (not al_truthy(ok)) else (xa_air_l_cw_kind_fact(g) if stringp(g) else (None if al_truthy(xa_air_l_cw_opt_p(g)) else xa_air_l_cw_kind_fact(xa_air_l_cw_st_base(g)))))
        return xa_air_l_cw_rewrite_params(tail(ps), (tail(cg) if pairp(cg) else None), (tail(pg) if pairp(pg) else None), (tail(proofs) if pairp(proofs) else None), cons((p if (f is None) else [nth(0, p), nth(1, p), [f]]), pacc), cons((None if (al_truthy(ok) or (not pairp(pg))) else head(pg)), gacc))

# Per-parameter flags: a struct/tuple/opt guard kind proven at every call site (its body-wrapping guard is dropped).
def xa_air_l_cw_st_drops(cg, proofs, acc):
    if (cg is None):
        return reverse(acc)
    else:
        return xa_air_l_cw_st_drops(tail(cg), (tail(proofs) if pairp(proofs) else None), cons(
            (
                ((True if al_truthy(head(proofs)) else None) if pairp(proofs) else None)
                if al_truthy(al_or(xa_air_l_cw_st_p(head(cg)), lambda: xa_air_l_cw_opt_p(head(cg))))
                else None
            ),
            acc
        ))

# AIR refinement kind string for the inner type of a dropped `(O . inner)` parameter, or nil for unions
# (the `int` union included: no single kind covers both a fixnum and a BigInt).
def xa_air_l_cw_opt_refine_kind(inner):
    if al_equal(inner, "fix"):
        return "fix"
    elif al_truthy(xa_air_l_gk_int_p(inner)):
        return None
    elif stringp(inner):
        if (not (xa_air_kind_info(inner) is None)):
            return inner
        else:
            return None
    elif al_truthy(xa_air_l_cw_st_p(inner)):
        return xa_air_l_cw_st_base(inner)
    else:
        return None

# Build extra `kst` entries for CW-dropped plain-vec (`(pn 104 len)`) and optional (`(pn 'opt kind)`) parameters.
def xa_air_l_cw_dropped_kst(rnames, cg, proofs, acc):
    if ((rnames is None) or (cg is None)):
        return acc
    else:
        pn = head(rnames)
        g = head(cg)
        ok = ((head(proofs) if pairp(proofs) else None) if stringp(pn) else None)
        pl = (xa_air_l_cw_st_plain_len(g) if al_truthy(ok) else None)
        oknd = (
            xa_air_l_cw_opt_refine_kind(tail(g))
            if (al_truthy(ok) and al_truthy(xa_air_l_cw_opt_p(g)))
            else None
        )
        nacc = (cons([pn, 104, pl], acc) if numberp(pl) else (cons([pn, sym("opt"), oknd], acc) if (not (oknd is None)) else acc))
        return xa_air_l_cw_dropped_kst(tail(rnames), tail(cg), (tail(proofs) if pairp(proofs) else None), nacc)

# Parameter types with each dropped struct parameter's type replaced by untyped `0`.
def xa_air_l_cw_drop_types(pts, drops, acc):
    if (pts is None):
        return reverse(acc)
    else:
        return xa_air_l_cw_drop_types(tail(pts), (tail(drops) if pairp(drops) else None), cons((0 if (pairp(drops) and al_truthy(head(drops))) else head(pts)), acc))

# Rebuild a body from struct guard info `(body3 use-params ptypes sdescs)` exactly as `xa-air-l-cmod-build-def` does,
# leaving out the struct guards of the dropped parameters.
def xa_air_l_cw_rewrap_body(sgi, drops, cmod):
    rp = xa_air_l_cmod_rev_param_types(nth(1, sgi), xa_air_l_cw_drop_types(nth(2, sgi), drops, None), None, None)
    return xa_air_l_strip_contracts(xa_air_l_cmod_wrap_param_guards_rev(head(rp), tail(rp), nth(0, sgi), cmod))

# True when single return guard list `rg` of a one-value definition is satisfied by its body kind `bk`.
def xa_air_l_cw_ret_proven_p(rg, rc, bk):
    return (
        (
            (
                (
                    xa_air_l_cw_sat_p(bk, (head(rg) if stringp(head(rg)) else xa_air_l_cw_desc_kind(head(rg))))
                    if (not (bk is None))
                    else None
                )
                if al_equal(rc, 1)
                else None
            )
            if (tail(rg) is None)
            else None
        )
        if pairp(rg)
        else None
    )

# First `n` elements of a list.
def xa_air_l_cw_first_n(xs, n, acc):
    if ((xs is None) or (n <= 0)):
        return reverse(acc)
    else:
        return xa_air_l_cw_first_n(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))

# Append extra `kst` entries onto a 10..12-element def tail `(fbip-pn [kst])`.
def xa_air_l_cw_append_kst(tail_2, extra):
    if (extra is None):
        return tail_2
    elif (tail_2 is None):
        return [None, extra]
    elif (tail(tail_2) is None):
        return [head(tail_2), extra]
    else:
        return [head(tail_2), xa_append_fast(nth(1, tail_2), extra)]

# Rewrite non-escaped `def-` candidates (eliding proven scalar/struct/tuple/opt parameter guards and adding dropped
# plain-vec/opt `kst` hints) and elide proven single return guards on all non-entry definitions; drops field 12.
def xa_air_l_cw_rewrite_defs(defs, ctx, bks, cmod, tfn, acc):
    if (defs is None):
        return reverse(acc)
    else:
        d = head(defs)
        nm = nth(0, d)
        live = (
            al_bool((not al_truthy(xa_sb_has_p(nm, ctx[3]))))
            if al_truthy(xa_sb_has_p(nm, ctx[0]))
            else None
        )
        pf = (xa_sb_get_val(nm, ctx[2]) if al_truthy(live) else None)
        d12 = xa_air_l_cw_first_n(d, 12, None)
        rg_elide = (
            (
                xa_air_l_cw_ret_proven_p(nth(7, d), nth(2, d), xa_sb_get_val(nm, bks))
                if (not al_equal(nm, tfn))
                else None
            )
            if (nth(5, d) is None)
            else None
        )
        rg = (None if al_truthy(rg_elide) else nth(7, d))
        nd = ((
            lambda cg:
                (
                    lambda pr:
                        (
                            lambda sgi:
                                (
                                    lambda drops:
                                        (
                                            lambda body:
                                                (
                                                    lambda ekst:
                                                        xa_append_fast(
                                                            [nth(0, d), head(pr), nth(2, d), nth(3, d), body, nth(5, d), tail(pr), rg, nth(8, d), nth(9, d)],
                                                            xa_air_l_cw_append_kst(xa_air_l_def_tail(d12, 10), ekst)
                                                        )
                                                )(xa_air_l_cw_dropped_kst(nth(9, d), cg, pf, None))
                                        )((
                                                xa_air_l_cw_rewrap_body(sgi, drops, cmod)
                                                if ((not (sgi is None)) and al_truthy(xa_air_l_has_nonnil_p(drops)))
                                                else nth(4, d)
                                            ))
                                )(xa_air_l_cw_st_drops(cg, pf, None))
                        )((nth(12, d) if (xa_list_len(d) > 12) else None))
                )(xa_air_l_cw_rewrite_params(nth(1, d), cg, nth(6, d), pf, None, None))
        )(xa_air_l_cw_guards(d)) if al_truthy(live) else (xa_append_fast(
            [
                nth(0, d),
                nth(1, d),
                nth(2, d),
                nth(3, d),
                nth(4, d),
                nth(5, d),
                nth(6, d),
                None,
                nth(8, d),
                nth(9, d)
            ],
            xa_air_l_def_tail(d12, 10)
        ) if al_truthy(rg_elide) else d12))
        return xa_air_l_cw_rewrite_defs(tail(defs), ctx, bks, cmod, tfn, cons(nd, acc))

# True when an AST body contains a form the raw-return lowering does not handle (`catch-return`, `return-val`,
# `with-arena`, `__xa_setq`, `__xa_while`) anywhere (worklist walk).
def xa_air_l_rcc_body_bad_p(stk):
    if (stk is None):
        return None
    elif (not pairp(head(stk))):
        return xa_air_l_rcc_body_bad_p(tail(stk))
    else:
        e = head(stk)
        hd = head(e)
        if (symbolp(hd) and
            al_truthy((
                lambda hn:
                    (
                        al_equal(hn, "catch-return") or
                        (
                            al_equal(hn, "return-val") or
                            (al_equal(hn, "with-arena") or (al_equal(hn, "__xa_setq") or al_equal(hn, "__xa_while")))
                        )
                    )
            )(symbol_to_string(hd)))):
            return True
        else:
            return xa_air_l_rcc_body_bad_p(xa_air_l_rcc_push_items(e, tail(stk)))

# Push the elements of a (possibly improper) list onto a worklist.
def xa_air_l_rcc_push_items(e, stk):
    if pairp(e):
        return xa_air_l_rcc_push_items(tail(e), cons(head(e), stk))
    else:
        return stk

# Possibly-tail positions of an expression list body: push its last form.
def xa_air_l_rcc_push_last(body, stk):
    if pairp(body):
        return cons(head(reverse(body)), stk)
    else:
        return stk

# Push the last body form of each `cond`/`case` clause (clauses with a body only).
def xa_air_l_rcc_push_clauses(cls, stk):
    if (not pairp(cls)):
        return stk
    elif (pairp(head(cls)) and pairp(tail(head(cls)))):
        return xa_air_l_rcc_push_clauses(tail(cls), xa_air_l_rcc_push_last(tail(head(cls)), stk))
    else:
        return xa_air_l_rcc_push_clauses(tail(cls), stk)

# Over-approximate the user functions an expression calls in tail position (`fn-sigs` names, shadowing ignored):
# walks `if` branches, `cond`/`case` clause bodies, the last form of `let`/`let*`/`progn`/`bind`/`mv-let`/`and`/`or`/
# `__xa_uniq`/`with-arena`/`catch-return` and the last `->>` step. Returns the name set.
def xa_air_l_rcc_tails(stk, fn_sigs, acc):
    if (stk is None):
        return acc
    else:
        e = head(stk)
        rem = tail(stk)
        if (not pairp(e)):
            return xa_air_l_rcc_tails(rem, fn_sigs, acc)
        elif (not symbolp(head(e))):
            return xa_air_l_rcc_tails(rem, fn_sigs, acc)
        else:
            hn = symbol_to_string(head(e))
            args = tail(e)
            if al_equal(hn, "if"):
                return xa_air_l_rcc_tails((xa_air_l_rcc_push_items(tail(args), rem) if pairp(args) else rem), fn_sigs, acc)
            elif (al_equal(hn, "cond") or al_equal(hn, "case")):
                return xa_air_l_rcc_tails(xa_air_l_rcc_push_clauses(((tail(args) if pairp(args) else None) if al_equal(hn, "case") else args), rem), fn_sigs, acc)
            elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "bind") or al_equal(hn, "mv-let")):
                return xa_air_l_rcc_tails((xa_air_l_rcc_push_last(tail(args), rem) if pairp(args) else rem), fn_sigs, acc)
            elif (al_equal(hn, "progn") or
                al_equal(hn, "and") or
                al_equal(hn, "or") or
                al_equal(hn, "with-arena") or
                al_equal(hn, "catch-return") or
                al_equal(hn, "__xa_uniq")):
                return xa_air_l_rcc_tails(xa_air_l_rcc_push_last(args, rem), fn_sigs, acc)
            elif al_equal(hn, "->>"):
                ls = (head(reverse(args)) if (pairp(args) and pairp(tail(args))) else None)
                lh = (ls if symbolp(ls) else (head(ls) if (pairp(ls) and symbolp(head(ls))) else None))
                return xa_air_l_rcc_tails(rem, fn_sigs, (
                    xa_sb_put(symbol_to_string(lh), True, acc)
                    if ((not (lh is None)) and al_truthy(xa_sb_has_p(symbol_to_string(lh), fn_sigs)))
                    else acc
                ))
            elif al_truthy(xa_sb_has_p(hn, fn_sigs)):
                return xa_air_l_rcc_tails(rem, fn_sigs, xa_sb_put(hn, True, acc))
            else:
                return xa_air_l_rcc_tails(rem, fn_sigs, acc)

# Every `lambda` form inside an AST (worklist walk), as a list.
def xa_air_l_rcc_lambdas(stk, acc):
    if (stk is None):
        return acc
    elif (not pairp(head(stk))):
        return xa_air_l_rcc_lambdas(tail(stk), acc)
    else:
        e = head(stk)
        return xa_air_l_rcc_lambdas(xa_air_l_rcc_push_items(e, tail(stk)), (cons(e, acc) if (symbolp(head(e)) and al_equal(symbol_to_string(head(e)), "lambda")) else acc))

# Tail-call map `callee -> (caller-set)` over all definitions; lambda bodies count as the caller "" (never raw).
def xa_air_l_rcc_tail_map(defs, fn_sigs, acc):
    if (defs is None):
        return acc
    else:
        d = head(defs)
        nm = nth(0, d)
        body = nth(4, d)
        t1 = xa_air_l_rcc_tails(xa_air_l_rcc_push_last(body, None), fn_sigs, {})
        acc1 = xa_air_l_rcc_add_callers((None if (t1 is None) else map_keys(t1)), (nm if stringp(nm) else ""), acc)
        lams = xa_air_l_rcc_lambdas([body], None)
        return xa_air_l_rcc_tail_map(tail(defs), fn_sigs, xa_air_l_rcc_lam_tails(lams, fn_sigs, acc1))

# Record each lambda body's tail callees with caller "".
def xa_air_l_rcc_lam_tails(lams, fn_sigs, acc):
    if (lams is None):
        return acc
    else:
        lm = head(lams)
        body = (tail(tail(lm)) if (pairp(tail(lm)) and pairp(tail(tail(lm)))) else None)
        t1 = xa_air_l_rcc_tails(xa_air_l_rcc_push_last(body, None), fn_sigs, {})
        return xa_air_l_rcc_lam_tails(tail(lams), fn_sigs, xa_air_l_rcc_add_callers((None if (t1 is None) else map_keys(t1)), "", acc))

# Add `caller` to the caller set of every callee in `callees`.
def xa_air_l_rcc_add_callers(callees, caller, acc):
    if (callees is None):
        return acc
    else:
        cs = xa_sb_get_val(head(callees), acc)
        return xa_air_l_rcc_add_callers(tail(callees), caller, xa_sb_put(head(callees), xa_sb_put(caller, True, ({} if (cs is None) else cs)), acc))

# True when some caller in `callers` other than `self` is outside the raw-return set `rset`.
def xa_air_l_rcc_bad_caller_p(callers, self, rset):
    if (callers is None):
        return None
    elif ((not al_equal(head(callers), self)) and (not al_truthy(xa_sb_has_p(head(callers), rset)))):
        return True
    else:
        return xa_air_l_rcc_bad_caller_p(tail(callers), self, rset)

# One pass removing raw-return functions tail-called from outside the set; returns `(rset . changed)`.
def xa_air_l_rcc_ret_pass(names, tmap, rset, changed):
    if (names is None):
        return cons(rset, changed)
    else:
        nm = head(names)
        cs = xa_sb_get_val(nm, tmap)
        if ((not (cs is None)) and al_truthy(xa_air_l_rcc_bad_caller_p(map_keys(cs), nm, rset))):
            return xa_air_l_rcc_ret_pass(tail(names), tmap, map_del(rset, nm), True)
        else:
            return xa_air_l_rcc_ret_pass(tail(names), tmap, rset, changed)

# Greatest fixpoint of the raw-return set (bounded; on exhaustion no function returns raw).
def xa_air_l_rcc_ret_fix(tmap, rset, iters):
    if al_num_eq(al_len(rset), 0):
        return rset
    elif (iters <= 0):
        return {}
    else:
        r = xa_air_l_rcc_ret_pass(map_keys(rset), tmap, rset, None)
        if al_truthy(tail(r)):
            return xa_air_l_rcc_ret_fix(tmap, head(r), al_wrap((iters - 1)))
        else:
            return head(r)

# Parameter representation list of a live candidate: "f64" where its `f64` guard is proven at every call site and
# the body never reassigns the parameter, else "val".
def xa_air_l_rcc_ptys(cg, proofs, rnames, sq, acc):
    if (cg is None):
        return reverse(acc)
    else:
        ok = (
            (
                (
                    (
                        pairp(rnames) and
                        (
                            stringp(head(rnames)) and
                            al_bool((not ((not (sq is None)) and al_truthy(xa_sb_has_p(head(rnames), sq)))))
                        )
                    )
                    if al_truthy(head(proofs))
                    else None
                )
                if pairp(proofs)
                else None
            )
            if al_equal(head(cg), "f64")
            else None
        )
        return xa_air_l_rcc_ptys(tail(cg), (tail(proofs) if pairp(proofs) else None), (tail(rnames) if pairp(rnames) else None), sq, cons(("f64" if al_truthy(ok) else "val"), acc))

# True when a representation list holds an "f64".
def xa_air_l_rcc_any_f64_p(ptys):
    if (ptys is None):
        return None
    elif al_equal(head(ptys), "f64"):
        return True
    else:
        return xa_air_l_rcc_any_f64_p(tail(ptys))

# First pass over the original definitions: parameter representations of live candidates with at most six
# parameters, and the raw-return seed set (single `f64` return guard, one result, a body the lowering supports).
# Returns `(ptys-map . rset)`.
def xa_air_l_rcc_seed(defs, ctx, pm, rset):
    if (defs is None):
        return cons(pm, rset)
    else:
        d = head(defs)
        nm = nth(0, d)
        live = (
            (
                (al_bool((not al_truthy(xa_sb_has_p(nm, ctx[3])))) and al_bool((xa_list_len(nth(1, d)) <= 6)))
                if al_truthy(xa_sb_has_p(nm, ctx[0]))
                else None
            )
            if stringp(nm)
            else None
        )
        ptys = (
            xa_air_l_rcc_ptys(xa_air_l_cw_guards(d), xa_sb_get_val(nm, ctx[2]), nth(9, d), xa_air_l_scan_setq_names(nth(4, d)), None)
            if al_truthy(live)
            else None
        )
        rg = nth(7, d)
        rraw = (
            (
                al_equal(nth(2, d), 1) and
                (
                    pairp(rg) and
                    (
                        al_bool((tail(rg) is None)) and
                        (al_equal(head(rg), "f64") and al_bool((not al_truthy(xa_air_l_rcc_body_bad_p(nth(4, d))))))
                    )
                )
            )
            if al_truthy(live)
            else None
        )
        return xa_air_l_rcc_seed(tail(defs), ctx, (
            xa_sb_put(nm, ptys, pm)
            if (al_truthy(live) and al_truthy(xa_air_l_rcc_any_f64_p(ptys)))
            else pm
        ), (xa_sb_put(nm, True, rset) if al_truthy(rraw) else rset))

# Canonical builtin name of a call head (`__xa_b_` alias prefix stripped), or nil when the head is not a symbol.
def xa_air_l_rcc_head(e):
    if (pairp(e) and symbolp(head(e))):
        return xa_bi_name(symbol_to_string(head(e)))
    else:
        return None

# 2 for a binary f64 builtin H->L lowering consumes unboxed (arithmetic, comparison), 1 for a unary one
# (`f64sqrt`, `f64->str`), else 0 (user functions shadow builtins).
def xa_air_l_rcc_f64_op_class(hn, fn_sigs):
    if al_truthy(xa_sb_has_p(hn, fn_sigs)):
        return 0
    elif (al_equal(hn, "f64+") or
        al_equal(hn, "f64-") or
        al_equal(hn, "f64*") or
        al_equal(hn, "f64/") or
        al_equal(hn, "f64<") or
        al_equal(hn, "f64>") or
        al_equal(hn, "f64=")):
        return 2
    elif (al_equal(hn, "f64sqrt") or al_equal(hn, "f64->str")):
        return 1
    else:
        return 0

# True when an expression is statically an f64: a literal, a proven-f64 parameter (`fpar`), an f64 builtin result, or
# a call to a function with a single `f64` return guard.
def xa_air_l_rcc_known_f64_p(e, fpar, fn_sigs):
    if f64p(e):
        return True
    elif symbolp(e):
        return xa_sb_has_p(symbol_to_string(e), fpar)
    else:
        hn = xa_air_l_rcc_head(e)
        if (hn is None):
            return None
        elif al_equal(hn, "quote"):
            return (pairp(tail(e)) and f64p(head(tail(e))))
        elif al_truthy(xa_sb_has_p(hn, fn_sigs)):
            rg = nth(3, xa_sb_get_val(hn, fn_sigs))
            return (pairp(rg) and (al_bool((tail(rg) is None)) and al_equal(head(rg), "f64")))
        else:
            return (
                al_equal(hn, "f64+") or
                (
                    al_equal(hn, "f64-") or
                    (
                        al_equal(hn, "f64*") or
                        (al_equal(hn, "f64/") or (al_equal(hn, "f64sqrt") or al_equal(hn, "f64")))
                    )
                )
            )

# Push each form of a body: the last with context `ctx`, the others with 'none.
def xa_air_l_rcc_push_body(forms, ctx, stk):
    if (not pairp(forms)):
        return stk
    elif (not pairp(tail(forms))):
        return cons(cons(head(forms), ctx), stk)
    else:
        return xa_air_l_rcc_push_body(tail(forms), ctx, cons(cons(head(forms), sym("none")), stk))

# Push every element of a (possibly improper) list with context 'none.
def xa_air_l_rcc_push_none(xs, stk):
    if pairp(xs):
        return xa_air_l_rcc_push_none(tail(xs), cons(cons(head(xs), sym("none")), stk))
    else:
        return stk

# Push the bodies of `cond` clauses (tests 'none, bodies per `xa-air-l-rcc-push-body`), or of `case` clauses when
# `case-p` (keys are data).
def xa_air_l_rcc_push_clauses_ctx(cls, ctx, case_p, stk):
    if (not pairp(cls)):
        return stk
    elif (not pairp(head(cls))):
        return xa_air_l_rcc_push_clauses_ctx(tail(cls), ctx, case_p, stk)
    else:
        c = head(cls)
        s1 = (stk if al_truthy(case_p) else cons(cons(head(c), sym("none")), stk))
        return xa_air_l_rcc_push_clauses_ctx(tail(cls), ctx, case_p, xa_air_l_rcc_push_body(tail(c), ctx, s1))

# Push the arguments of a binary/unary f64 builtin, skipping a `p` operand the builtin consumes unboxed (a binary
# operand needs the other operand statically f64).
def xa_air_l_rcc_push_f64_args(args, p, cls, fpar, fn_sigs, stk):
    if (al_num_eq(cls, 2) and pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
        a = head(args)
        b = head(tail(args))
        ap = (symbolp(a) and al_equal(symbol_to_string(a), p))
        bp = (symbolp(b) and al_equal(symbol_to_string(b), p))
        s1 = (
            stk
            if (al_truthy(ap) and al_truthy(xa_air_l_rcc_known_f64_p(b, fpar, fn_sigs)))
            else cons(cons(a, sym("none")), stk)
        )
        if (al_truthy(bp) and al_truthy(xa_air_l_rcc_known_f64_p(a, fpar, fn_sigs))):
            return s1
        else:
            return cons(cons(b, sym("none")), s1)
    elif (al_num_eq(cls, 1) and
        pairp(args) and
        (tail(args) is None) and
        symbolp(head(args)) and
        al_equal(symbol_to_string(head(args)), p)):
        return stk
    else:
        return xa_air_l_rcc_push_none(args, stk)

# Push the arguments of a raw-convention call, skipping a `p` argument at a raw-`f64` position.
def xa_air_l_rcc_push_call_args(args, ptys, p, stk):
    if (not pairp(args)):
        return stk
    else:
        return xa_air_l_rcc_push_call_args(tail(args), (tail(ptys) if pairp(ptys) else None), p, (
            stk
            if (pairp(ptys) and
                al_equal(head(ptys), "f64") and
                symbolp(head(args)) and
                al_equal(symbol_to_string(head(args)), p))
            else cons(cons(head(args), sym("none")), stk)
        ))

# Profitability check for a raw `f64` parameter `p`: true when every occurrence in the body is consumed unboxed (an f64
# builtin operand, a raw-position argument of a raw-convention call in `pm`, or a tail result of a raw-return
# function when `rraw`), so the callee never needs to box it. Worklist items are `(expr . ctx)`, ctx 'tail or 'none.
# Correctness does not depend on this (H->L lowering boxes whenever a use needs the box).
def xa_air_l_rcc_uses_ok_p(stk, p, rraw, fpar, pm, fn_sigs):
    if (stk is None):
        return True
    else:
        it = head(stk)
        e = head(it)
        tl = tail(it)
        rem = tail(stk)
        if symbolp(e):
            if (al_equal(symbol_to_string(e), p) and (not (al_truthy(rraw) and al_eq(tl, sym("tail"))))):
                return None
            else:
                return xa_air_l_rcc_uses_ok_p(rem, p, rraw, fpar, pm, fn_sigs)
        elif (not pairp(e)):
            return xa_air_l_rcc_uses_ok_p(rem, p, rraw, fpar, pm, fn_sigs)
        elif (not symbolp(head(e))):
            return xa_air_l_rcc_uses_ok_p(xa_air_l_rcc_push_none(e, rem), p, rraw, fpar, pm, fn_sigs)
        else:
            hn0 = symbol_to_string(head(e))
            hn = xa_bi_name(hn0)
            args = tail(e)
            cls = xa_air_l_rcc_f64_op_class(hn, fn_sigs)
            return xa_air_l_rcc_uses_ok_p((rem if (al_equal(hn0, "quote") or al_equal(hn0, "__xa_vec_lit")) else ((
                cons(cons(head(args), sym("none")), xa_air_l_rcc_push_none_ctx(tail(args), tl, rem))
                if pairp(args)
                else rem
            ) if al_equal(hn0, "if") else (xa_air_l_rcc_push_clauses_ctx(args, tl, None, rem) if al_equal(hn0, "cond") else ((
                cons(cons(head(args), sym("none")), xa_air_l_rcc_push_clauses_ctx(tail(args), tl, True, rem))
                if pairp(args)
                else rem
            ) if al_equal(hn0, "case") else ((
                cons(cons(head(args), sym("none")), xa_air_l_rcc_push_body(tail(args), tl, rem))
                if pairp(args)
                else rem
            ) if (al_equal(hn0, "let") or
                al_equal(hn0, "let*") or
                al_equal(hn0, "bind") or
                al_equal(hn0, "mv-let")) else (xa_air_l_rcc_push_body(args, tl, rem) if (al_equal(hn0, "progn") or al_equal(hn0, "and") or al_equal(hn0, "or")) else (xa_air_l_rcc_push_none(args, rem) if al_equal(hn0, "lambda") else (xa_air_l_rcc_push_f64_args(args, p, cls, fpar, fn_sigs, rem) if (cls > 0) else (xa_air_l_rcc_push_call_args(args, xa_sb_get_val(hn0, pm), p, rem) if al_truthy(xa_sb_has_p(hn0, pm)) else xa_air_l_rcc_push_none(args, rem)))))))))), p, rraw, fpar, pm, fn_sigs)

# Push every element of a list with context `ctx` (the branches of an `if`).
def xa_air_l_rcc_push_none_ctx(xs, ctx, stk):
    if pairp(xs):
        return xa_air_l_rcc_push_none_ctx(tail(xs), ctx, cons(cons(head(xs), ctx), stk))
    else:
        return stk

# Proven-f64 parameter names of a function: the source names at the `f64` positions of `ptys`.
def xa_air_l_rcc_fpar(names, ptys, acc):
    if ((names is None) or (ptys is None)):
        return acc
    else:
        return xa_air_l_rcc_fpar(tail(names), tail(ptys), (
            xa_sb_put(head(names), True, acc)
            if (al_equal(head(ptys), "f64") and stringp(head(names)))
            else acc
        ))

# Re-check each raw position of one function's representation list; returns the new list.
def xa_air_l_rcc_recheck(names, ptys, body, rraw, fpar, pm, fn_sigs, acc):
    if (ptys is None):
        return reverse(acc)
    else:
        ok = (
            True
            if (not al_equal(head(ptys), "f64"))
            else xa_air_l_rcc_uses_ok_p(xa_air_l_rcc_push_body(body, sym("tail"), None), head(names), rraw, fpar, pm, fn_sigs)
        )
        return xa_air_l_rcc_recheck(tail(names), tail(ptys), body, rraw, fpar, pm, fn_sigs, cons((head(ptys) if al_truthy(ok) else "val"), acc))

# One pass of the raw-parameter profitability fixpoint over `defs`; returns `(pm . changed)`.
def xa_air_l_rcc_param_pass(defs, pm0, pm, rset, fpars, fn_sigs, changed):
    if (defs is None):
        return cons(pm, changed)
    else:
        d = head(defs)
        nm = nth(0, d)
        ptys = (xa_sb_get_val(nm, pm) if stringp(nm) else None)
        if (ptys is None):
            return xa_air_l_rcc_param_pass(tail(defs), pm0, pm, rset, fpars, fn_sigs, changed)
        else:
            np = xa_air_l_rcc_recheck(nth(9, d), ptys, nth(4, d), xa_sb_has_p(nm, rset), xa_sb_get_val(nm, fpars), pm, fn_sigs, None)
            same = al_equal(np, ptys)
            return xa_air_l_rcc_param_pass(tail(defs), pm0, (pm if al_truthy(same) else (xa_sb_put(nm, np, pm) if al_truthy(xa_air_l_rcc_any_f64_p(np)) else map_del(pm, nm))), rset, fpars, fn_sigs, (changed if al_truthy(changed) else al_bool((not al_truthy(same)))))

# Greatest fixpoint of raw parameter positions (bounded; on exhaustion no parameter is raw).
def xa_air_l_rcc_param_fix(defs, pm, rset, fpars, fn_sigs, iters):
    if al_num_eq(al_len(pm), 0):
        return pm
    elif (iters <= 0):
        return {}
    else:
        r = xa_air_l_rcc_param_pass(defs, pm, pm, rset, fpars, fn_sigs, None)
        if al_truthy(tail(r)):
            return xa_air_l_rcc_param_fix(defs, head(r), rset, fpars, fn_sigs, al_wrap((iters - 1)))
        else:
            return head(r)

# Proven-f64 parameter name sets of every function in `pm`.
def xa_air_l_rcc_fpars(defs, pm, acc):
    if (defs is None):
        return acc
    else:
        d = head(defs)
        nm = nth(0, d)
        ptys = (xa_sb_get_val(nm, pm) if stringp(nm) else None)
        return xa_air_l_rcc_fpars(tail(defs), pm, (acc if (ptys is None) else xa_sb_put(nm, xa_air_l_rcc_fpar(nth(9, d), ptys, {}), acc)))

# Attach `(ptys . rty)` to the signature of every function with a raw parameter or a raw return.
def xa_air_l_rcc_attach(names, pm, rset, arities, fn_sigs):
    if (names is None):
        return fn_sigs
    else:
        nm = head(names)
        sig = xa_sb_get_val(nm, fn_sigs)
        ptys0 = xa_sb_get_val(nm, pm)
        ptys = (xa_air_l_n_vals(xa_sb_get_val(nm, arities), None) if (ptys0 is None) else ptys0)
        rty = ("f64" if al_truthy(xa_sb_has_p(nm, rset)) else "val")
        return xa_air_l_rcc_attach(tail(names), pm, rset, arities, (
            fn_sigs
            if ((not pairp(sig)) or (xa_list_len(sig) < 5))
            else xa_sb_put(
                nm,
                [nth(0, sig), nth(1, sig), nth(2, sig), nth(3, sig), nth(4, sig), cons(ptys, rty)],
                fn_sigs
            )
        ))

# Arity map of definitions.
def xa_air_l_rcc_arities(defs, acc):
    if (defs is None):
        return acc
    else:
        return xa_air_l_rcc_arities(tail(defs), (
            xa_sb_put(nth(0, head(defs)), xa_list_len(nth(1, head(defs))), acc)
            if stringp(nth(0, head(defs)))
            else acc
        ))

# Choose the unboxed-f64 representations (original definitions `defs`, final closed-world context `ctx`) and return
# the updated signature table.
def xa_air_l_rcc_apply(defs, ctx, fn_sigs):
    sr = xa_air_l_rcc_seed(defs, ctx, {}, {})
    pm0 = head(sr)
    rset0 = tail(sr)
    rset = (
        rset0
        if al_num_eq(al_len(rset0), 0)
        else xa_air_l_rcc_ret_fix(xa_air_l_rcc_tail_map(defs, fn_sigs, {}), rset0, al_wrap((al_len(rset0) + 2)))
    )
    pm = (
        pm0
        if al_num_eq(al_len(pm0), 0)
        else xa_air_l_rcc_param_fix(defs, pm0, rset, xa_air_l_rcc_fpars(defs, pm0, {}), fn_sigs, al_wrap((al_len(pm0) + 8)))
    )
    names = xa_air_l_rcc_union(map_keys(pm), rset)
    if (names is None):
        return fn_sigs
    else:
        return xa_air_l_rcc_attach(names, pm, rset, xa_air_l_rcc_arities(defs, {}), fn_sigs)

# Names of `xs` plus the keys of `m` not already in `xs`.
def xa_air_l_rcc_union(xs, m):
    return xa_air_l_rcc_union_loop(map_keys(m), xa_air_l_rcc_name_set(xs, {}), xs)

# Set of names.
def xa_air_l_rcc_name_set(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_air_l_rcc_name_set(tail(xs), xa_sb_put(head(xs), True, acc))

# Append the names not in `seen`.
def xa_air_l_rcc_union_loop(ks, seen, acc):
    if (ks is None):
        return acc
    elif al_truthy(xa_sb_has_p(head(ks), seen)):
        return xa_air_l_rcc_union_loop(tail(ks), seen, acc)
    else:
        return xa_air_l_rcc_union_loop(tail(ks), xa_sb_put(head(ks), True, seen), cons(head(ks), acc))

# The `(ptys . rty)` representation of function `nm` in `fn-sigs`, or nil for the boxed convention.
def xa_air_l_rcc_of(nm, fn_sigs):
    sig = (xa_sb_get_val(nm, fn_sigs) if stringp(nm) else None)
    if (pairp(sig) and (xa_list_len(sig) > 5)):
        return nth(5, sig)
    else:
        return None

# True when at least one non-entry definition carries a single-value return guard eligible for return-guard elision.
def xa_air_l_cw_any_retguard_p(defs, tfn):
    if (defs is None):
        return None
    elif al_truthy((
        lambda d:
            (
                al_bool((nth(5, d) is None)) and
                (
                    al_bool((not al_equal(nth(0, d), tfn))) and
                    (al_equal(nth(2, d), 1) and (pairp(nth(7, d)) and al_bool((tail(nth(7, d)) is None))))
                )
            )
    )(head(defs))):
        return True
    else:
        return xa_air_l_cw_any_retguard_p(tail(defs), tfn)

# Closed-world guard elision over resolved `(fn-sigs defs)`: disabled under `--trace` and `--no-typecheck`.
def xa_air_l_cw_apply(sd, cmod, tfn):
    fn_sigs = nth(0, sd)
    defs = nth(1, sd)
    if ((not (xa_cmod_trace_fn(cmod) is None)) or al_truthy(xa_cmod_no_typecheck_p(cmod))):
        return [fn_sigs, xa_air_l_cw_strip_defs(defs, None)]
    else:
        cands = xa_air_l_cw_cands(defs, xa_cmod_xcmlocals(cmod), xa_air_l_cw_export_set(xa_cmod_xcmexports(cmod), {}), tfn, {})
        if (al_num_eq(al_len(cands), 0) and (not al_truthy(xa_air_l_cw_any_retguard_p(defs, tfn)))):
            return [fn_sigs, xa_air_l_cw_strip_defs(defs, None)]
        else:
            sqs = xa_air_l_cw_setq_sets(defs, None)
            ir = xa_air_l_cw_infer_defs(defs, sqs, {}, None)
            names = tail(ir)
            bottoms = xa_air_l_cw_bot_kinds(names, {})
            ctx0 = [cands, fn_sigs, {}, {}, bottoms, {}, None, None, {}]
            fx = xa_air_l_cw_fix(names, bottoms, head(ir), ctx0, al_wrap((al_wrap((8 * xa_list_len(names))) + 64)), {})
            ctx1 = head(fx)
            sctx = [
                cands,
                fn_sigs,
                xa_air_l_cw_init_proofs(map_keys(cands), cands, {}),
                {},
                ctx1[4],
                {},
                None,
                None,
                ctx1[8]
            ]
            sr = (
                xa_air_l_cw_scan_defs(defs, sqs, sctx, {})
                if (tail(fx) is None)
                else xa_air_l_cw_scan_logged(defs, sqs, head(ir), tail(fx), sctx, {})
            )
            return [
                xa_air_l_rcc_apply(defs, head(sr), fn_sigs),
                xa_air_l_cw_rewrite_defs(defs, head(sr), tail(sr), cmod, tfn, None)
            ]

# Extract function definitions and top-level forms from a compiler module (`cmod`), append `xa_main`,
# and resolve return arities.
def xa_air_l_scan_cmod(cmod0, top_fn, ext_sigs):
    cmod = xa_rstl_lower_cmod(cmod0)
    tfn = ("xa_main" if (top_fn is None) else (top_fn if (stringp(top_fn) and (al_len(top_fn) > 0)) else (lambda ts: (ts if stringp(ts) else "xa_main"))(xa_air_ident_str(top_fn))))
    tt = xa_cmod_typtbl(cmod)
    ftypes = (None if (tt is None) else head(tt))
    ffi = xa_cmod_ffi(cmod)
    exts = (head(ffi) if pairp(ffi) else None)
    sigs_seed = xa_air_l_cmod_add_externs(exts, ({} if (ext_sigs is None) else ext_sigs))
    dr = xa_air_l_cmod_scan_defs_loop(xa_cmod_xcmfunord(cmod), xa_cmod_xcmfuns(cmod), cmod, ftypes, xa_cmod_fncaps(cmod), xa_cmod_trace_fn(cmod), sigs_seed, None)
    if al_truthy(xa_air_err_p(dr)):
        return dr
    else:
        fn_sigs0 = head(tail(dr))
        defs_rev = tail(tail(dr))
        tops = xa_cmod_xcmtops(cmod)
        sr = (
            xa_air_ok(xa_air_l_resolve_retcnts(reverse(defs_rev), fn_sigs0))
            if (tops is None)
            else xa_air_l_scan_top_loop(tops, fn_sigs0, defs_rev, None, tfn)
        )
        if al_truthy(xa_air_err_p(sr)):
            return sr
        else:
            return xa_air_ok(xa_air_l_cw_apply(tail(sr), cmod, tfn))

# Determine module-wide `pureclop` for `cmod` lowering: true when requested because the capability
# checker (`xa-check-fn-caps-mod`) already validated per-function `!dyn` requirements, so the
# per-function declared-caps test in `xa-air-l-pure-clo-ok-p` is authoritative even when the
# module has escaping effectful closures (`" ?xe " = 1`).
def xa_air_l_cmod_pure_clo_p(cmod, pure_clo_verified):
    return al_bool((not (pure_clo_verified is None)))

# Lower an entire compiler module (`cmod`) into a target-independent AIR-H module with converged
# interprocedural effects.
def xa_air_l_lower_mod_cmod_opts(cmod, top_fn, opts):
    op = xa_air_l_cmod_parse_opts(opts)
    mod_name = nth(0, op)
    pure_clo_verified = xa_air_l_cmod_pure_clo_p(cmod, nth(1, op))
    ext_sigs = nth(2, op)
    mn = (lambda s: (s if stringp(s) else "module"))(xa_air_ident_str(mod_name))
    tfn = ("xa_main" if (top_fn is None) else (top_fn if (stringp(top_fn) and (al_len(top_fn) > 0)) else (lambda ts: (ts if stringp(ts) else "xa_main"))(xa_air_ident_str(top_fn))))
    sr = xa_air_l_scan_cmod(cmod, tfn, ext_sigs)
    if al_truthy(xa_air_err_p(sr)):
        return sr
    else:
        fn_sigs = nth(0, tail(sr))
        defs = nth(1, tail(sr))
        cb_map = xa_ffi_collect_callback_map(cmod)
        has_cb = (al_bool((not (cb_map is None))) and al_bool((al_len(cb_map) > 0)))
        has_ext = al_or(xa_air_l_has_extern_c_sigs_p(fn_sigs), lambda: has_cb)
        st0 = xa_air_l_mk_st(fn_sigs, xa_air_l_cb_data_tbl(cb_map), None, 0)
        st0a = xa_air_l_st_set_opts(st0, pure_clo_verified, None, None, tfn)
        lr = xa_air_l_lower_defs_loop(defs, st0a, None)
        if al_truthy(xa_air_err_p(lr)):
            return lr
        else:
            fns0 = head(tail(lr))
            data = tail(tail(lr))
            fns = xa_air_l_fix_effects_opts(fns0, has_ext)
            mattrs = (["target-independent", "privileged"] if al_truthy(has_ext) else ["target-independent"])
            return xa_air_ok(xa_air_mk_mod(mn, data, fns, mattrs))

# Public API: lower module forms to AIR-H with a custom entry function name and pure-closure verification flag.
def xa_air_lower_mod_forms_opts(mod_name, forms, top_fn_name, pure_clo_verified):
    return xa_air_lower_mod_forms_ext(mod_name, forms, top_fn_name, pure_clo_verified, None)

# Public API: lower module forms to AIR-H with a custom entry function name.
def xa_air_lower_mod_forms(mod_name, forms, top_fn_name):
    return xa_air_lower_mod_forms_opts(mod_name, forms, top_fn_name, None)

# Public API: lower module forms to AIR-H using the default `xa_main` entry function name.
def xa_air_lower_forms(mod_name, forms):
    return xa_air_lower_mod_forms(mod_name, forms, "xa_main")

# Public API: parse an ALIEN source string and lower it into an AIR-H module.
def xa_air_lower_str(mod_name, src):
    if (not stringp(src)):
        return xa_air_err("air-lower: expected string source")
    else:
        forms = xa_std_parse_lisp(src)
        return xa_air_lower_forms(mod_name, forms)

# Public API: parse, lower to AIR-H, verify, and pretty-print the module as AIR text.
def xa_air_lower_to_text(mod_name, src):
    lr = xa_air_lower_str(mod_name, src)
    if al_truthy(xa_air_err_p(lr)):
        return lr
    else:
        mod = tail(lr)
        priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(mod), "privileged")
        vr = xa_air_verify_mod_opts(mod, priv_p)
        if (head(vr) is None):
            return xa_air_err(xa_air_l_join_errs(nth(1, vr), ""))
        else:
            return xa_air_ok(xa_air_print_mod(mod))

# State vector: 6-slot hot (vec vid insts-rev fblks-rev bid blk-hdr cold) + 11-slot cold
# Hot slots:
#  0: next-vid       1: cur-binsts-rev  2: fblks-rev       3: next-bid
#  4: blk-hdr (nil or (vec bname bparams battrs))           5: cold (11 slots)
# Cold slots:
#  0: used-vals      1: used-blks       2: subst           3: cur-src
#  4: kind-map       5: data-kind-map   6: f64-unbox-map   7: elide-box-set
#  8: trap-type (nil or (cons bid src))
#  9: vector shape facts (nil or 9-slot vec, see xa-air-h2l-vs-*)
# 10: block-local `h.f64.unbox` results (used only in their defining block; renamed instead of copied)
def xa_air_h2l_mk_st(used_vals, used_blks, subst):
    return [0, None, None, 0, None, [used_vals, used_blks, subst, None, {}, {}, {}, {}, None, None, None]]

# Read the next SSA value counter for fresh `l_*` AIR-L virtual registers.
def xa_air_h2l_st_vid(st):
    return st[0]

# Read the reversed instruction list accumulated in the currently open AIR-L block.
def xa_air_h2l_st_insts(st):
    return st[1]

# Read the reversed list of finalized raw AIR-L basic blocks for the current function.
def xa_air_h2l_st_fblks(st):
    return st[2]

# Read the next basic-block counter for fresh `lb_*` AIR-L block labels.
def xa_air_h2l_st_bid(st):
    return st[3]

# Read the set of pre-existing SSA value names in the function that fresh `l_*` names must skip.
def xa_air_h2l_st_uvals(st):
    return st[5][0]

# Read the set of pre-existing basic-block labels in the function that fresh `lb_*` names must skip.
def xa_air_h2l_st_ublks(st):
    return st[5][1]

# Read the variable substitution map collapsing eliminated `h.refine`/`h.check` results to their source
# SSA values.
def xa_air_h2l_st_subst(st):
    return st[5][2]

# Read the source-location metadata attached to the AIR-H instruction currently being lowered.
def xa_air_h2l_st_src(st):
    return st[5][3]

# Read the SSA value-to-kind map used to elide redundant tag checks during H->L lowering.
def xa_air_h2l_st_kmap(st):
    return st[5][4]

# Read the module data-label-to-kind map used to infer constant kinds from `imm-data` operands.
def xa_air_h2l_st_dkmap(st):
    return st[5][5]

# Read the per-block map from boxed `val` f64 destinations to their live unboxed `f64` SSA counterparts.
def xa_air_h2l_st_f64map(st):
    return st[5][6]

# Read the set of f64-producing SSA destinations whose heap box allocation can be elided safely.
def xa_air_h2l_st_elidebox(st):
    return st[5][7]

# Read the shared per-function trap-block alist `(kind bid . src)`, or `'no-share` inside arena/catch regions.
def xa_air_h2l_st_traptype(st):
    return st[5][8]

# Rebuild the hot 6-slot H->L state vector with a replacement cold state vector.
def xa_air_h2l_st_with_cold(st, ncold):
    return [st[0], st[1], st[2], st[3], st[4], ncold]

# Advance the hot `l_*` SSA value counter in the H->L state.
def xa_air_h2l_st_set_vid(st, vid):
    return [vid, st[1], st[2], st[3], st[4], st[5]]

# Atomically advance the `l_*` SSA value counter and prepend an emitted AIR-L instruction.
def xa_air_h2l_st_set_vid_inst(st, vid, ins):
    return [vid, cons(ins, st[1]), st[2], st[3], st[4], st[5]]

# Prepend a lowered AIR-L instruction onto the currently open block's reversed instruction list.
def xa_air_h2l_st_push_inst(st, ins):
    return vec_set(st, 1, cons(ins, st[1]))

# Update the next `lb_*` basic-block ID counter in the hot H->L state.
def xa_air_h2l_st_set_bid(st, bid):
    return [st[0], st[1], st[2], bid, st[4], st[5]]

# Replace the currently open AIR-L block header and instruction list.
def xa_air_h2l_st_set_blk(st, bname, bparams, binsts, battrs):
    hdr = (
        None
        if ((bname is None) and (bparams is None) and (battrs is None))
        else [bname, bparams, battrs]
    )
    return [st[0], binsts, st[2], st[3], hdr, st[5]]

# Append a closed raw AIR-L block to the finished list and clear the open block header and instructions.
def xa_air_h2l_st_add_fblk(st, fblk):
    return [st[0], None, cons(fblk, st[2]), st[3], None, st[5]]

# Set the current source-location tag propagated to all AIR-L instructions emitted for the active H instruction.
def xa_air_h2l_st_set_src(st, src):
    c = st[5]
    if al_eq(c[3], src):
        return st
    else:
        return xa_air_h2l_st_with_cold(st, vec_set(c, 3, src))

# Install the precomputed SSA `kind-map` and module `data-kind-map` into the H->L state.
def xa_air_h2l_st_set_kinds(st, kind_map, data_map):
    c = st[5]
    return xa_air_h2l_st_with_cold(st, [c[0], c[1], c[2], c[3], kind_map, data_map, c[6], c[7], c[8], c[9], c[10]])

# Replace the intra-block boxed-to-unboxed `f64` tracking map (reset at block boundaries).
def xa_air_h2l_st_set_f64map(st, f64map):
    c = st[5]
    if al_eq(c[6], f64map):
        return st
    else:
        return xa_air_h2l_st_with_cold(st, vec_set(c, 6, f64map))

# Install the precomputed set of f64 destinations whose heap boxing can be elided.
def xa_air_h2l_st_set_elidebox(st, elidebox):
    c = st[5]
    return xa_air_h2l_st_with_cold(st, vec_set(c, 7, elidebox))

# Update the shared trap-block registry (or set `'no-share` for functions containing regions).
def xa_air_h2l_st_set_traptype(st, tt):
    c = st[5]
    return xa_air_h2l_st_with_cold(st, vec_set(c, 8, tt))

# Read the set of block-local `h.f64.unbox` results.
def xa_air_h2l_st_localf(st):
    return st[5][10]

# Install the set of block-local `h.f64.unbox` results.
def xa_air_h2l_st_set_localf(st, m):
    c = st[5]
    return xa_air_h2l_st_with_cold(st, vec_set(c, 10, m))

# Replace the substitution map (block-local renames are added and dropped around one block).
def xa_air_h2l_st_set_subst(st, subst):
    c = st[5]
    if al_eq(c[2], subst):
        return st
    else:
        return xa_air_h2l_st_with_cold(st, vec_set(c, 2, subst))

# Read the per-function vector shape facts (`xa-air-h2l-vs-analyze`), or nil when disabled.
def xa_air_h2l_st_vs(st):
    return st[5][9]

# Replace the vector shape facts.
def xa_air_h2l_st_set_vs(st, vs):
    c = st[5]
    return xa_air_h2l_st_with_cold(st, vec_set(c, 9, vs))

# Allocate a fresh `l_*` SSA variable name avoiding all pre-existing value names in the function.
def xa_air_h2l_fresh_val(st):
    r = xa_air_l_fresh_val_loop("l_", xa_air_h2l_st_vid(st), xa_air_h2l_st_uvals(st))
    return cons(head(r), xa_air_h2l_st_set_vid(st, tail(r)))

# Allocate a fresh `lb_*` basic-block label avoiding all pre-existing block labels in the function.
def xa_air_h2l_fresh_blk(st):
    r = xa_air_l_fresh_val_loop("lb_", xa_air_h2l_st_bid(st), xa_air_h2l_st_ublks(st))
    return cons(head(r), xa_air_h2l_st_set_bid(st, tail(r)))

# Look up an existing shared trap block entry by trap kind in the function's trap alist.
def xa_air_h2l_trap_find(kind, lst):
    if (lst is None):
        return None
    elif al_equal(head(head(lst)), kind):
        return head(lst)
    else:
        return xa_air_h2l_trap_find(kind, tail(lst))

# Shared per-function trap blocks, one per trap kind (an alist of (kind bid . src)); 'no-share inside regions.
def xa_air_h2l_ensure_type_trap_blk(kind, src, st):
    cur = xa_air_h2l_st_traptype(st)
    ent = (xa_air_h2l_trap_find(kind, cur) if pairp(cur) else None)
    if pairp(ent):
        return cons(head(tail(ent)), st)
    elif al_eq(cur, sym("no-share")):
        return xa_air_h2l_fresh_blk(st)
    else:
        brt = xa_air_h2l_fresh_blk(st)
        tblk = head(brt)
        return cons(tblk, xa_air_h2l_st_set_traptype(tail(brt), cons(cons(kind, cons(tblk, src)), cur)))

# Emit a local cold trap block immediately when trap-block sharing is disabled (`'no-share`); no-op when shared.
def xa_air_h2l_finish_local_trap_blk(kind, tblk, src, st):
    if al_eq(xa_air_h2l_st_traptype(st), sym("no-share")):
        return xa_air_h2l_emit_trap_blk(tblk, kind, src, st)
    else:
        return st

# Trap block carrying the offending value (kind "i64": typed-i64 guard failure needs the value's type for the message).
# Always emitted locally (the value is only in scope here), right after the branch that targets it.
def xa_air_h2l_emit_trap_blk_val(bname, trap_kind, vop, src, st):
    __th_1 = st
    __th_2 = xa_air_h2l_open_blk(bname, None, ["cold"], __th_1)
    return xa_air_h2l_close_blk(xa_air_mk_term("trap", [[sym("imm-sym"), trap_kind], vop], src, None), __th_2)

# Open an AIR-L basic block with empty instructions, explicit parameters, and attributes.
def xa_air_h2l_open_blk(bname, bparams, battrs, st):
    return xa_air_h2l_st_set_blk(st, bname, bparams, None, battrs)

# Append a pre-constructed AIR-L instruction to the currently open block.
def xa_air_h2l_emit_inst(ins, st):
    return xa_air_h2l_st_push_inst(st, ins)

# Record a raw block in lowering order, unpacking the shared header only once.
def xa_air_h2l_close_blk(term, st):
    hdr = st[4]
    insts = reverse(xa_air_h2l_st_insts(st))
    fblk = ([None, None, insts, term, None] if (hdr is None) else [hdr[0], hdr[1], insts, term, hdr[2]])
    return xa_air_h2l_st_add_fblk(st, fblk)

# Emit an AIR-L instruction carrying the current source location and empty fact list.
def xa_air_h2l_emit(dsts, op, args, attrs, st):
    return xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, op, args, None, xa_air_h2l_st_src(st), attrs), st)

# Emit an AIR-L instruction preserving explicit type/aliasing facts and attributes.
def xa_air_h2l_emit_facts(dsts, op, args, facts, attrs, st):
    return xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, op, args, facts, xa_air_h2l_st_src(st), attrs), st)

# Emit a single-destination AIR-L instruction writing into an already-named SSA variable.
def xa_air_h2l_emit_dst(dname, ty, op, args, attrs, st):
    return xa_air_h2l_emit([[dname, ty]], op, args, attrs, st)

# Emit a single-destination AIR-L instruction into a fresh `l_*` SSA variable with no attributes.
def xa_air_h2l_emit_fresh(ty, op, args, st):
    vr = xa_air_l_fresh_val_loop("l_", xa_air_h2l_st_vid(st), xa_air_h2l_st_uvals(st))
    vn = head(vr)
    ins = xa_air_mk_inst([[vn, ty]], op, args, None, xa_air_h2l_st_src(st), None)
    return cons(vn, xa_air_h2l_st_set_vid_inst(st, tail(vr), ins))

# Emit a single-destination AIR-L instruction into a fresh `l_*` SSA variable with explicit attributes.
def xa_air_h2l_emit_fresh_attrs(ty, op, args, attrs, st):
    vr = xa_air_l_fresh_val_loop("l_", xa_air_h2l_st_vid(st), xa_air_h2l_st_uvals(st))
    vn = head(vr)
    ins = xa_air_mk_inst([[vn, ty]], op, args, None, xa_air_h2l_st_src(st), attrs)
    return cons(vn, xa_air_h2l_st_set_vid_inst(st, tail(vr), ins))

# Construct an unconditional AIR-L `jump` terminator forwarding SSA variable arguments.
def xa_air_h2l_jump_term(target, arg_vars, src):
    return xa_air_mk_term("jump", [[sym("blk-ref"), target, xa_air_l_map_vars(arg_vars, None)]], src, None)

# Construct a conditional AIR-L `br` terminator forwarding branch arguments to both target blocks.
def xa_air_h2l_br_term(cond_v, t_blk, t_args, f_blk, f_args, src):
    return xa_air_mk_term(
        "br",
        [
            [sym("var"), cond_v],
            [sym("blk-ref"), t_blk, xa_air_l_map_vars(t_args, None)],
            [sym("blk-ref"), f_blk, xa_air_l_map_vars(f_args, None)]
        ],
        src,
        None
    )

# Emit a standalone cold basic block terminating immediately with `(trap <kind>)`.
def xa_air_h2l_emit_trap_blk(bname, trap_kind, src, st):
    __th_1 = st
    __th_2 = xa_air_h2l_open_blk(bname, None, ["cold"], __th_1)
    return xa_air_h2l_close_blk(xa_air_mk_term("trap", [[sym("imm-sym"), trap_kind]], src, None), __th_2)

# Fact / kind helpers for H->L
# Map each module data label to its runtime kind string (`string`, `f64`, `vec`, `pair`, `bigint`); a string
# payload of at most 32 bytes is also kept under "$s:<label>" for `xa-air-h2l-short-str-const`.
def xa_air_h2l_build_data_kinds(data, acc):
    if (data is None):
        return acc
    else:
        d = head(data)
        return xa_air_h2l_build_data_kinds(tail(data), (
            (
                lambda acc1:
                    (
                        xa_sb_put(("$s:" + nth(0, d)), nth(2, d), acc1)
                        if (al_equal(str(nth(1, d)), "string") and
                            pairp(tail(tail(d))) and
                            stringp(nth(2, d)) and
                            (al_len(nth(2, d)) <= 32))
                        else acc1
                    )
            )(xa_sb_put(nth(0, d), str(nth(1, d)), acc))
            if (pairp(d) and pairp(tail(d)) and stringp(nth(0, d)))
            else acc
        ))

# Extract the first recognized runtime kind name from an AIR fact list (`"pair"`, `("kind" "pair")`, or the
# fixnum fact `"fix"`, which maps to kind "fix").
def xa_air_h2l_extract_fact_kind(facts):
    if (facts is None):
        return None
    else:
        f = head(facts)
        if stringp(f):
            if (al_equal(f, "fix") or (not (xa_air_kind_info(f) is None))):
                return f
            else:
                return xa_air_h2l_extract_fact_kind(tail(facts))
        elif (pairp(f) and al_equal(str(head(f)), "kind") and pairp(tail(f))):
            return str(nth(1, f))
        else:
            return xa_air_h2l_extract_fact_kind(tail(facts))

# Check whether a variable operand is recorded as having `target-kind` in the function's kind map.
def xa_air_h2l_op_is_kind_p(orig_op, kind_map, target_kind):
    return (
        al_eq(xa_air_v_op_tag(orig_op), sym("var")) and
        al_equal(xa_sb_get_val(xa_air_v_op_arg1(orig_op), kind_map), target_kind)
    )

# Normalize short kind aliases (`str`/`sym`/`clo`/`struct`) before kind-disjointness checks.
def xa_air_h2l_norm_kind(k):
    if al_equal(k, "str"):
        return "string"
    elif al_equal(k, "sym"):
        return "symbol"
    elif al_equal(k, "clo"):
        return "closure"
    elif al_equal(k, "struct"):
        return "vec"
    else:
        return k

# Return the known static kind string of a variable operand from `kind-map` or the verifier fact chain, else nil.
def xa_air_h2l_op_known_kind(op, kind_map, valtbl, blocks):
    if (not al_eq(xa_air_v_op_tag(op), sym("var"))):
        return None
    else:
        vn = xa_air_v_op_arg1(op)
        km = xa_sb_get_val(vn, kind_map)
        if stringp(km):
            return km
        elif ((valtbl is None) or (blocks is None)):
            return None
        else:
            kf = xa_air_v_chain_get_fact_loop(vn, "kind", valtbl, blocks, {}, 0)
            if (kf is None):
                return None
            else:
                return str(tail(kf))

# Test whether a value statically known to have kind `known` (or nil if unknown) can possibly match `target`.
def xa_air_h2l_kind_may_be_p(known, target):
    if (known is None):
        return True
    else:
        kk = xa_air_h2l_norm_kind(known)
        tk = xa_air_h2l_norm_kind(target)
        if al_equal(kk, tk):
            return True
        elif al_equal(tk, "vec"):
            return (al_equal(kk, "raw-f64-struct") or al_equal(kk, "raw-i64-struct"))
        elif (al_equal(tk, "raw-f64-struct") or al_equal(tk, "raw-i64-struct")):
            return al_equal(kk, "vec")
        elif al_equal(tk, "pair"):
            return al_equal(kk, "list")
        elif al_equal(tk, "nil"):
            return al_equal(kk, "list")
        elif al_equal(tk, "list"):
            return (al_equal(kk, "pair") or al_equal(kk, "nil"))
        elif al_equal(tk, "number"):
            return (al_equal(kk, "fix") or (al_equal(kk, "bigint") or al_equal(kk, "f64")))
        elif (al_equal(tk, "fix") or al_equal(tk, "bigint") or al_equal(tk, "f64")):
            return al_equal(kk, "number")
        else:
            return None

# Test whether `op` can possibly have runtime kind `target`, avoiding dead tagged loads on conflicting `(kind ...)` facts.
def xa_air_h2l_op_may_be_kind_p(op, kind_map, valtbl, blocks, target):
    return xa_air_h2l_kind_may_be_p(xa_air_h2l_op_known_kind(op, kind_map, valtbl, blocks), target)

# Infer the static runtime kind produced by an AIR-H instruction from its facts, opcode, constant
# payload, or runtime callee.
def xa_air_h2l_inst_kind(op, args, facts, kind_map, data_map):
    fk = xa_air_h2l_extract_fact_kind(facts)
    if (not (fk is None)):
        return fk
    elif al_equal(op, "h.const"):
        if (args is None):
            return None
        else:
            tg = xa_air_v_op_tag(head(args))
            if al_eq(tg, sym("imm-i")):
                return "fix"
            elif al_eq(tg, sym("imm-nil")):
                return "nil"
            elif al_eq(tg, sym("imm-sym")):
                return "symbol"
            elif al_eq(tg, sym("imm-str")):
                return "string"
            elif al_eq(tg, sym("imm-data")):
                return xa_sb_get_val(str(xa_air_v_op_arg1(head(args))), data_map)
            else:
                return None
    elif al_equal(op, "l.fix.word"):
        return "fix"
    elif al_truthy(string_eq_at(op, 0, "l.")):
        return None
    elif al_equal(op, "h.refine"):
        f1 = (xa_air_v_op_arg1(nth(1, args)) if pairp(tail(args)) else None)
        rk = (None if (f1 is None) else xa_air_h2l_extract_fact_kind([f1]))
        if (not (rk is None)):
            return rk
        elif (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("var"))):
            return xa_sb_get_val(xa_air_v_op_arg1(head(args)), kind_map)
        else:
            return None
    elif al_equal(op, "h.check"):
        if pairp(args):
            return str(xa_air_v_op_arg1(head(args)))
        else:
            return None
    elif al_equal(op, "h.cons"):
        return "pair"
    elif al_equal(op, "h.vec.new"):
        return "vec"
    elif al_equal(op, "h.f64.box"):
        return "f64"
    elif (al_equal(op, "h.map.put") or al_equal(op, "h.map.put.reuse")):
        return "map"
    elif ((al_truthy(string_eq_at(op, 0, "h.fx.")) and
            ((not (xa_air_h2l_fx_bin_l_op(op) is None)) or
                al_equal(op, "h.fx.mul") or
                al_equal(op, "h.fx.shl") or
                al_equal(op, "h.fx.shr") or
                al_equal(op, "h.fx.div") or
                al_equal(op, "h.fx.mod"))) or
        al_equal(op, "h.vec.len") or
        al_equal(op, "h.str.len") or
        al_equal(op, "h.str.byte")):
        return "fix"
    elif al_equal(op, "call.rt"):
        rtn = (
            str(xa_air_v_op_arg1(nth(0, args)))
            if (pairp(args) and al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym")))
            else None
        )
        if (al_equal(rtn, "rt_b_f64_add") or
            al_equal(rtn, "rt_b_f64_sub") or
            al_equal(rtn, "rt_b_f64_mul") or
            al_equal(rtn, "rt_b_f64_div") or
            al_equal(rtn, "rt_b_f64_sqrt") or
            al_equal(rtn, "rt_b_f64")):
            return "f64"
        elif (al_equal(rtn, "rt_b_make_map") or
            al_equal(rtn, "rt_b_map_put") or
            al_equal(rtn, "rt_fbip_map_put") or
            al_equal(rtn, "rt_b_map_from_pairs") or
            al_equal(rtn, "rt_b_map_merge") or
            al_equal(rtn, "rt_b_map_del")):
            return "map"
        elif (al_equal(rtn, "rt_b_sym") or
            al_equal(rtn, "rt_b_string_to_symbol") or
            al_equal(rtn, "rt_str_range_to_sym")):
            return "symbol"
        elif (al_equal(rtn, "rt_b_f64_to_str") or
            al_equal(rtn, "rt_b_str") or
            al_equal(rtn, "rt_str_append2") or
            al_equal(rtn, "rt_b_string_append") or
            al_equal(rtn, "rt_b_number_to_string") or
            al_equal(rtn, "rt_b_symbol_to_string") or
            al_equal(rtn, "rt_b_mmap_file") or
            al_equal(rtn, "rt_b_read_file") or
            al_equal(rtn, "rt_b_bytes_concat") or
            al_equal(rtn, "rt_b_strbuf_to_str")):
            return "string"
        elif (al_equal(rtn, "rt_b_vec") or al_equal(rtn, "rt_b_vec_set") or al_equal(rtn, "rt_fbip_vec_set")):
            return "vec"
        elif (al_equal(rtn, "rt_b_f64_vec_ref") or
            (al_equal(rtn, "rt_b_at") and
                al_num_eq(xa_list_len(args), 3) and
                al_truthy(xa_air_h2l_op_is_kind_p(nth(1, args), kind_map, "f64-vec")))):
            return "f64"
        elif al_equal(rtn, "rt_b_future"):
            return "future"
        elif (al_equal(rtn, "rt_b_len") or
            al_equal(rtn, "rt_b_length") or
            al_equal(rtn, "rt_b_i64_vec_len") or
            al_equal(rtn, "rt_b_f64_vec_len") or
            al_equal(rtn, "rt_b_vec_len") or
            al_equal(rtn, "rt_b_string_length") or
            al_equal(rtn, "rt_b_bytes_skip_ws") or
            al_equal(rtn, "rt_b_bytes_scan_atom") or
            al_equal(rtn, "rt_b_bytes_find_byte") or
            al_equal(rtn, "rt_b_bytes_u32_at") or
            al_equal(rtn, "rt_b_bytes_find_byte_in") or
            al_equal(rtn, "rt_b_bytes_find_json_special") or
            al_equal(rtn, "rt_b_bytes_skip_json_ws") or
            al_equal(rtn, "rt_b_strbuf_len")):
            return "fix"
        else:
            return None
    else:
        return None

# True when an `h.refine` re-proves a heap kind contradicting the static kind its input already carries, so
# collapsing the refinement into that input would strip the justification a guarded header or field read at a
# negative offset needs to pass `xa-air-verify-mod` on the AIR-L module. Such a refinement is lowered as a
# real AIR-L instruction (both backend kits emit it as a move) instead of being substituted away.
def xa_air_h2l_refine_narrows_p(args, kind_map):
    if ((not pairp(args)) or
        (not pairp(tail(args))) or
        (not al_eq(xa_air_v_op_tag(head(args)), sym("var")))):
        return None
    else:
        f1 = xa_air_v_op_arg1(nth(1, args))
        rk = (None if (f1 is None) else xa_air_h2l_extract_fact_kind([f1]))
        pk = xa_sb_get_val(xa_air_v_op_arg1(head(args)), kind_map)
        return (
            al_bool((not (rk is None))) and
            (al_bool((not (pk is None))) and al_bool((not al_equal(rk, pk))))
        )

# Seed the kind map from function and block parameter facts, in lowering order.
# local
def xa_air_h2l_seed_params(ps, kind_map):
    if (ps is None):
        return kind_map
    else:
        p = head(ps)
        pk = xa_air_h2l_extract_fact_kind(nth(2, p))
        return xa_air_h2l_seed_params(tail(ps), (kind_map if (pk is None) else map_put(kind_map, head(p), pk)))

# Keep function-signature names reserved even in parsed AIR where only block parameters are indexed.
# local
def xa_air_h2l_reserve_params(ps, used):
    if (ps is None):
        return used
    else:
        name = head(head(ps))
        return xa_air_h2l_reserve_params(tail(ps), (used if (name in used) else xa_sb_put(name, True, used)))

# Shortlist box producers before edge kind propagation. An immediate runtime callee cannot change under SSA substitution.
# local
def xa_air_h2l_f64_site_p(op, args):
    return (
        True
        if al_equal(op, "h.f64.box")
        else (
            (
                (
                    (
                        lambda callee:
                            (True if al_equal(callee, "rt_b_at") else string_eq_at(callee, 0, "rt_b_f64"))
                    )(str(xa_air_v_op_arg1(head(args))))
                    if al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))
                    else None
                )
                if pairp(args)
                else None
            )
            if al_equal(op, "call.rt")
            else None
        )
    )

# Seed a block's aliases and kinds, and collect only potential box producers and raw unbox definitions.
# Candidate classification waits until edge kinds and vector-read substitutions are complete.
# local
def xa_air_h2l_seed_insts(insts, i, n, b, subst, kind_map, sites, localf, data_map):
    if (i >= n):
        return [subst, kind_map, sites, localf]
    else:
        ins = al_vec_ref(insts, i)
        dsts = xa_air_inst_dsts(ins)
        if ((dsts is None) or (not (tail(dsts) is None))):
            return xa_air_h2l_seed_insts(insts, al_wrap((i + 1)), n, b, subst, kind_map, sites, localf, data_map)
        else:
            dnm = head(head(dsts))
            op0 = xa_air_inst_op(ins)
            op = (op0 if stringp(op0) else str(op0))
            args = xa_air_inst_args(ins)
            ns = ((
                subst
                if al_truthy(xa_air_h2l_refine_narrows_p(args, kind_map))
                else map_put(subst, dnm, xa_air_v_op_arg1(head(args)))
            ) if (al_equal(op, "h.refine") and pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("var"))) else (map_put(subst, dnm, xa_air_v_op_arg1(nth(1, args))) if (al_equal(op, "h.check") and
                pairp(tail(args)) and
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))) else subst))
            ik = xa_air_h2l_inst_kind(op, args, xa_air_inst_facts(ins), kind_map, data_map)
            nkm = (kind_map if (ik is None) else map_put(kind_map, dnm, ik))
            nl = (map_put(localf, dnm, b) if al_equal(op, "h.f64.unbox") else localf)
            nsites = (cons(cons(b, ins), sites) if al_truthy(xa_air_h2l_f64_site_p(op, args)) else sites)
            return xa_air_h2l_seed_insts(insts, al_wrap((i + 1)), n, b, ns, nkm, nsites, nl, data_map)

# Seed H-to-L metadata in block order, reusing the AIR function's existing name indices for fresh-name checks.
# local
def xa_air_h2l_seed_blks(blocks, b, nb, subst, kind_map, sites, localf, data_map):
    if (b >= nb):
        return [subst, kind_map, sites, localf]
    else:
        blk = al_vec_ref(blocks, b)
        km = xa_air_h2l_seed_params(xa_air_blk_params(blk), kind_map)
        insts = xa_air_blk_insts(blk)
        r = xa_air_h2l_seed_insts(insts, 0, al_len(insts), b, subst, km, sites, localf, data_map)
        return xa_air_h2l_seed_blks(blocks, al_wrap((b + 1)), nb, head(r), nth(1, r), nth(2, r), nth(3, r), data_map)

# Propagate known kinds (fixnum immediates or typed variables) from a single predecessor's branch
# arguments to target block parameters.
def xa_air_h2l_prop_param_kinds(params, args, kind_map):
    if ((params is None) or (args is None)):
        return kind_map
    else:
        pnm = nth(0, head(params))
        a = head(args)
        ak = ("fix" if al_eq(xa_air_v_op_tag(a), sym("imm-i")) else (xa_sb_get_val(xa_air_v_op_arg1(a), kind_map) if al_eq(xa_air_v_op_tag(a), sym("var")) else None))
        nkm = (
            xa_sb_put(pnm, ak, kind_map)
            if ((not (ak is None)) and (xa_sb_has_p(pnm, kind_map) is None))
            else kind_map
        )
        return xa_air_h2l_prop_param_kinds(tail(params), tail(args), nkm)

# Propagate kinds along a non-handler block's only forward edge. Instruction-level targets may have extra edges.
# local
def xa_air_h2l_prop_single_pred(blocks, b, nb, emap, irefs, kind_map):
    if (b >= nb):
        return kind_map
    else:
        blk = al_vec_ref(blocks, b)
        ps = xa_air_blk_params(blk)
        bname = xa_air_blk_name(blk)
        edges = (emap.get(bname) if pairp(ps) else None)
        edge = (head(edges) if (pairp(edges) and (tail(edges) is None)) else None)
        nkm = (
            xa_air_h2l_prop_param_kinds(ps, tail(edge), kind_map)
            if (pairp(edge) and
                (head(edge) < b) and
                (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) and
                (not (bname in irefs)) and
                al_num_eq(xa_list_len(ps), xa_list_len(tail(edge))))
            else kind_map
        )
        return xa_air_h2l_prop_single_pred(blocks, al_wrap((b + 1)), nb, emap, irefs, nkm)

# Record terminator edges as target -> list of (source index . arguments), including repeated switch targets.
# local
def xa_air_h2l_rec_edge_args(ops, b, emap):
    if (ops is None):
        return emap
    else:
        opnd = head(ops)
        if al_eq(xa_air_v_op_tag(opnd), sym("blk-ref")):
            tname = nth(1, opnd)
            return xa_air_h2l_rec_edge_args(tail(ops), b, map_put(emap, tname, cons(cons(b, nth(2, opnd)), emap.get(tname))))
        elif (pairp(opnd) and al_eq(head(opnd), sym("sw-arm"))):
            return xa_air_h2l_rec_edge_args(cons(nth(2, opnd), tail(ops)), b, emap)
        else:
            return xa_air_h2l_rec_edge_args(tail(ops), b, emap)

# Add the blocks named by blk-ref operands (bare or inside sw-arm groups) of one non-terminator instruction (catch
# handlers, h.case arms) to `acc`.
def xa_air_h2l_mark_inst_blkrefs(ops, acc):
    if (ops is None):
        return acc
    else:
        o = head(ops)
        tag = (head(o) if pairp(o) else None)
        if al_eq(tag, sym("blk-ref")):
            return xa_air_h2l_mark_inst_blkrefs(tail(ops), xa_sb_put(head(tail(o)), True, acc))
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_h2l_mark_inst_blkrefs(cons(nth(2, o), tail(ops)), acc)
        else:
            return xa_air_h2l_mark_inst_blkrefs(tail(ops), acc)

# Collect instruction-level edges, region barriers and vector-shape eligibility in one walk.
# Once an instruction names a block or opens/closes a region, vector analysis is disabled.
# local
def xa_air_h2l_scan_inst_meta(insts, i, n, subst, valtbl, blocks, irefs, region, cls):
    if (i >= n):
        return [irefs, region, cls]
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        args = xa_air_inst_args(ins)
        next_refs = xa_air_h2l_mark_inst_blkrefs(args, irefs)
        next_region = (
            region
            if al_truthy(region)
            else (
                al_equal(op, "h.arena.enter") or
                (
                    al_equal(op, "h.arena.exit") or
                    (al_equal(op, "h.catch.enter") or al_equal(op, "h.catch.exit"))
                )
            )
        )
        next_cls = (sym("none") if (al_truthy(next_region) or (not (next_refs is None))) else (cls if al_eq(cls, sym("fbip")) else (sym("fbip") if al_truthy(xa_air_h2l_vs_fbip_p(op, args)) else (sym("ok") if (al_eq(cls, sym("none")) and (not (xa_air_h2l_vs_desc(op, ins, subst, valtbl, blocks) is None))) else cls))))
        return xa_air_h2l_scan_inst_meta(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, next_refs, next_region, next_cls)

# Compute ((terminator edges . instruction edges) region? vector-class) for one AIR-H function.
# local
def xa_air_h2l_scan_meta(blocks, b, nb, subst, valtbl, emap, irefs, region, cls):
    if (b >= nb):
        return [cons(emap, ({} if (irefs is None) else irefs)), region, cls]
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        insts = xa_air_blk_insts(blk)
        nemap = (emap if (term is None) else xa_air_h2l_rec_edge_args(xa_air_term_args(term), b, emap))
        meta = xa_air_h2l_scan_inst_meta(insts, 0, al_len(insts), subst, valtbl, blocks, irefs, (region if al_truthy(region) else xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")), cls)
        return xa_air_h2l_scan_meta(blocks, al_wrap((b + 1)), nb, subst, valtbl, nemap, head(meta), nth(1, meta), nth(2, meta))

# True iff every recorded edge passes exactly np arguments.
def xa_air_h2l_mp_edges_arity_p(edges, np):
    if (edges is None):
        return True
    elif al_num_eq(xa_list_len(tail(head(edges))), np):
        return xa_air_h2l_mp_edges_arity_p(tail(edges), np)
    else:
        return None

# Param blocks eligible for edge-based kind inference: (bname params edges) for each non-entry, non-handler block
# that no instruction operand names and whose recorded edges all pass one argument per param.
def xa_air_h2l_mp_cands(blocks, b, nb, emap, irefs, acc):
    if (b >= nb):
        return acc
    else:
        blk = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk)
        ps = xa_air_blk_params(blk)
        edges = xa_sb_get_val(bname, emap)
        ok = (
            (
                (
                    (
                        xa_air_h2l_mp_edges_arity_p(edges, xa_list_len(ps))
                        if (xa_sb_get_val(bname, irefs) is None)
                        else None
                    )
                    if (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")))
                    else None
                )
                if pairp(edges)
                else None
            )
            if pairp(ps)
            else None
        )
        return xa_air_h2l_mp_cands(blocks, al_wrap((b + 1)), nb, emap, irefs, (cons([bname, ps, edges], acc) if al_truthy(ok) else acc))

# Add the val-typed params of one candidate block that have no kind yet to the candidate set.
def xa_air_h2l_mp_cset_params(ps, kind_map, acc):
    if (ps is None):
        return acc
    else:
        pnm = nth(0, head(ps))
        return xa_air_h2l_mp_cset_params(tail(ps), kind_map, (
            acc
            if (al_truthy(xa_sb_has_p(pnm, kind_map)) or (not al_equal(str(nth(1, head(ps))), "val")))
            else xa_sb_put(pnm, True, acc)
        ))

# Set of all not-yet-kinded params of the candidate blocks.
def xa_air_h2l_mp_cset(cands, kind_map, acc):
    if (cands is None):
        return acc
    else:
        return xa_air_h2l_mp_cset(tail(cands), kind_map, xa_air_h2l_mp_cset_params(nth(1, head(cands)), kind_map, acc))

# Canonical name of a kind that edge-based param inference propagates (fixnums, the list family, the vector family,
# strings, symbols, maps and typed vectors; the `str`/`sym` kind aliases of `h.check` canonicalize), else nil. Boxed
# `f64` stays out: an `f64` param kind selects the unboxed-loop rewrite.
def xa_air_h2l_mp_kind(k):
    if al_equal(k, "str"):
        return "string"
    elif al_equal(k, "sym"):
        return "symbol"
    elif (al_equal(k, "fix") or
        al_equal(k, "pair") or
        al_equal(k, "nil") or
        al_equal(k, "list") or
        al_equal(k, "vec") or
        al_equal(k, "struct") or
        al_equal(k, "raw-f64-struct") or
        al_equal(k, "raw-i64-struct") or
        al_equal(k, "string") or
        al_equal(k, "symbol") or
        al_equal(k, "map") or
        al_equal(k, "future") or
        al_equal(k, "i64-vec") or
        al_equal(k, "f64-vec") or
        al_equal(k, "f32-vec") or
        al_equal(k, "i32-vec") or
        al_equal(k, "u8-vec")):
        return k
    else:
        return None

# True for the members of the list family (`pair`, `nil`, `list`).
def xa_air_h2l_mp_list_fam_p(k):
    return (al_equal(k, "pair") or (al_equal(k, "nil") or al_equal(k, "list")))

# True for the members of the vector family (every one a tag-5 object with subtag 104, 120 or 152).
def xa_air_h2l_mp_vec_fam_p(k):
    return (
        al_equal(k, "vec") or
        (al_equal(k, "struct") or (al_equal(k, "raw-f64-struct") or al_equal(k, "raw-i64-struct")))
    )

# Kind of one edge argument under the current assumption: a propagated kind (`xa-air-h2l-mp-kind`; fixnum literals
# count as "fix"), 'top (undecided candidate param) or 'none.
def xa_air_h2l_mp_arg_kind(a, kind_map, cset, pk):
    tg = xa_air_v_op_tag(a)
    if al_eq(tg, sym("imm-i")):
        if al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(a))):
            return "fix"
        else:
            return sym("none")
    elif al_eq(tg, sym("imm-nil")):
        return "nil"
    elif al_eq(tg, sym("var")):
        vn = xa_air_v_op_arg1(a)
        k = xa_sb_get_val(vn, kind_map)
        if (not (k is None)):
            ck = xa_air_h2l_mp_kind(k)
            if (ck is None):
                return sym("none")
            else:
                return ck
        elif al_truthy(xa_sb_has_p(vn, pk)):
            return xa_sb_get_val(vn, pk)
        elif al_truthy(xa_sb_has_p(vn, cset)):
            return sym("top")
        else:
            return sym("none")
    else:
        return sym("none")

# Lattice join of edge kinds: 'top is the identity, 'none absorbs, equal kinds stay, two members of the list or vector
# family widen to `list` or `vec`, and any other pair is 'none.
def xa_air_h2l_mp_meet(acc, k):
    if al_eq(k, sym("top")):
        return acc
    elif al_eq(acc, sym("top")):
        return k
    elif (al_eq(acc, sym("none")) or al_eq(k, sym("none"))):
        return sym("none")
    elif al_equal(acc, k):
        return acc
    elif (al_truthy(xa_air_h2l_mp_list_fam_p(acc)) and al_truthy(xa_air_h2l_mp_list_fam_p(k))):
        return "list"
    elif (al_truthy(xa_air_h2l_mp_vec_fam_p(acc)) and al_truthy(xa_air_h2l_mp_vec_fam_p(k))):
        return "vec"
    else:
        return sym("none")

# Meet of argument j over every edge.
def xa_air_h2l_mp_edges_meet(edges, j, kind_map, cset, pk, acc):
    if ((edges is None) or al_eq(acc, sym("none"))):
        return acc
    else:
        return xa_air_h2l_mp_edges_meet(tail(edges), j, kind_map, cset, pk, xa_air_h2l_mp_meet(acc, xa_air_h2l_mp_arg_kind(nth(j, tail(head(edges))), kind_map, cset, pk)))

# Re-evaluate the candidate params of one block; returns (pk . changed). States only descend (top -> kind -> family
# kind -> none).
def xa_air_h2l_mp_update_params(ps, j, edges, kind_map, cset, pk, changed):
    if (ps is None):
        return cons(pk, changed)
    else:
        pnm = nth(0, head(ps))
        if (not al_truthy(xa_sb_has_p(pnm, cset))):
            return xa_air_h2l_mp_update_params(tail(ps), al_wrap((j + 1)), edges, kind_map, cset, pk, changed)
        else:
            cur = (xa_sb_get_val(pnm, pk) if al_truthy(xa_sb_has_p(pnm, pk)) else sym("top"))
            nk = xa_air_h2l_mp_edges_meet(edges, j, kind_map, cset, pk, sym("top"))
            if (al_eq(nk, sym("top")) or al_equal(nk, cur)):
                return xa_air_h2l_mp_update_params(tail(ps), al_wrap((j + 1)), edges, kind_map, cset, pk, changed)
            else:
                return xa_air_h2l_mp_update_params(tail(ps), al_wrap((j + 1)), edges, kind_map, cset, xa_sb_put(pnm, nk, pk), True)

# One pass over all candidate blocks; returns (pk . changed).
def xa_air_h2l_mp_pass(cands, kind_map, cset, pk, changed):
    if (cands is None):
        return cons(pk, changed)
    else:
        c = head(cands)
        r = xa_air_h2l_mp_update_params(nth(1, c), 0, nth(2, c), kind_map, cset, pk, changed)
        return xa_air_h2l_mp_pass(tail(cands), kind_map, cset, head(r), tail(r))

# Iterate passes to the greatest fixpoint; a run that has not converged within `iters` passes infers nothing.
def xa_air_h2l_mp_fix(cands, kind_map, cset, pk, iters):
    r = xa_air_h2l_mp_pass(cands, kind_map, cset, pk, None)
    if (tail(r) is None):
        return head(r)
    elif (iters <= 0):
        return {}
    else:
        return xa_air_h2l_mp_fix(cands, kind_map, cset, head(r), al_wrap((iters - 1)))

# Copy the params that settled on a concrete kind into the kind map.
def xa_air_h2l_mp_merge(ks, pk, kind_map):
    if (ks is None):
        return kind_map
    else:
        k = xa_sb_get_val(head(ks), pk)
        return xa_air_h2l_mp_merge(tail(ks), pk, (xa_sb_put(head(ks), k, kind_map) if stringp(k) else kind_map))

# Edge-based kinds for params of multi-predecessor blocks (loop headers, joins): a param gets the join of the kinds
# every incoming terminator edge passes, with params passed around a cycle optimistically assumed to agree until some
# edge disagrees (`sc` is the edge pair from xa-air-h2l-scan-meta). Lets h2l drop tag checks on loop-carried typed counters,
# accumulators and lists (a `list` param tested non-nil is a pair).
def xa_air_h2l_prop_multi_pred(blocks, nb, sc, kind_map):
    cands = xa_air_h2l_mp_cands(blocks, 1, nb, head(sc), tail(sc), None)
    cset = xa_air_h2l_mp_cset(cands, kind_map, {})
    if al_num_eq(al_len(cset), 0):
        return kind_map
    else:
        pk = xa_air_h2l_mp_fix(cands, kind_map, cset, {}, al_wrap((al_wrap((3 * al_len(cset))) + 3)))
        return xa_air_h2l_mp_merge(map_keys(pk), pk, kind_map)

# Chase the `h.refine`/`h.check` substitution map up to 64 hops to find the underlying SSA value name.
def xa_air_h2l_resolve_var(vn, subst, steps):
    if (steps >= 64):
        return vn
    else:
        nv = xa_sb_get_val(vn, subst)
        if (nv is None):
            return vn
        else:
            return xa_air_h2l_resolve_var(nv, subst, al_wrap((steps + 1)))

# Rewrite SSA variable arguments inside a `blk-ref` operand through the substitution map.
def xa_air_h2l_subst_blkref(opnd, subst):
    if (pairp(opnd) and al_eq(head(opnd), sym("blk-ref"))):
        args = nth(2, opnd)
        next = xa_air_h2l_subst_ops(args, subst)
        if al_eq(args, next):
            return opnd
        else:
            return [sym("blk-ref"), nth(1, opnd), next]
    else:
        return opnd

# Rewrite a single AIR operand, keeping the original record when an alias does not change it.
def xa_air_h2l_subst_op(opnd, subst):
    if (not pairp(opnd)):
        return opnd
    else:
        tag = head(opnd)
        if al_eq(tag, sym("var")):
            v = head(tail(opnd))
            root = xa_air_h2l_resolve_var(v, subst, 0)
            if al_eq(v, root):
                return opnd
            else:
                return [sym("var"), root]
        elif al_eq(tag, sym("blk-ref")):
            return xa_air_h2l_subst_blkref(opnd, subst)
        elif al_eq(tag, sym("sw-arm")):
            ref = nth(2, opnd)
            next = xa_air_h2l_subst_blkref(ref, subst)
            if al_eq(ref, next):
                return opnd
            else:
                return [sym("sw-arm"), nth(1, opnd), next]
        else:
            return opnd

# Copy the checked prefix only after finding a changed operand.
# local
def xa_air_h2l_subst_prefix(ops, stop, acc):
    if al_eq(ops, stop):
        return acc
    else:
        return xa_air_h2l_subst_prefix(tail(ops), stop, cons(head(ops), acc))

# Rewrite the suffix once the first alias is found.
# local
def xa_air_h2l_subst_tail(ops, subst, acc):
    if (ops is None):
        return reverse(acc)
    else:
        return xa_air_h2l_subst_tail(tail(ops), subst, cons(xa_air_h2l_subst_op(head(ops), subst), acc))

# Find the first changed operand, returning the input list without allocation if nothing changes.
# local
def xa_air_h2l_subst_scan(ops, orig, subst):
    if (ops is None):
        return orig
    else:
        next = xa_air_h2l_subst_op(head(ops), subst)
        if al_eq(next, head(ops)):
            return xa_air_h2l_subst_scan(tail(ops), orig, subst)
        else:
            return xa_air_h2l_subst_tail(tail(ops), subst, cons(next, xa_air_h2l_subst_prefix(orig, ops, None)))

# Reuse the original operand list unless the refine/check map actually rewrites it.
def xa_air_h2l_subst_ops(ops, subst):
    if ((ops is None) or al_num_eq(al_len(subst), 0)):
        return ops
    else:
        return xa_air_h2l_subst_scan(ops, ops, subst)

# Kind classification for h.is / h.check
# Classify an AIR kind name into its low-level representation test: exact word (`nil`), 3-bit low tag,
# heap header subtag list, `list`, or `number`.
def xa_air_h2l_kind_spec(k):
    if al_equal(k, "nil"):
        return cons(sym("word"), 7)
    elif al_equal(k, "fix"):
        return cons(sym("tag"), 0)
    elif al_equal(k, "pair"):
        return cons(sym("tag"), 1)
    elif (al_equal(k, "string") or al_equal(k, "str")):
        return cons(sym("tag"), 2)
    elif (al_equal(k, "symbol") or al_equal(k, "sym")):
        return cons(sym("tag"), 3)
    elif (al_equal(k, "closure") or al_equal(k, "clo")):
        return cons(sym("tag"), 4)
    elif al_equal(k, "bigint"):
        return cons(sym("tag"), 6)
    elif al_equal(k, "number"):
        return cons(sym("number"), None)
    elif al_equal(k, "list"):
        return cons(sym("list"), None)
    elif al_equal(k, "cell"):
        return cons(sym("subtags"), [40])
    elif al_equal(k, "f64-vec"):
        return cons(sym("subtags"), [56])
    elif al_equal(k, "pid"):
        return cons(sym("subtags"), [72])
    elif al_equal(k, "f32-vec"):
        return cons(sym("subtags"), [88])
    elif (al_equal(k, "vec") or al_equal(k, "struct")):
        return cons(sym("subtags"), [104, 120, 152])
    elif al_equal(k, "raw-f64-struct"):
        return cons(sym("subtags"), [120])
    elif al_equal(k, "i64-vec"):
        return cons(sym("subtags"), [136])
    elif al_equal(k, "raw-i64-struct"):
        return cons(sym("subtags"), [152])
    elif al_equal(k, "map"):
        return cons(sym("subtags"), [168])
    elif al_equal(k, "future"):
        return cons(sym("subtags"), [176])
    elif al_equal(k, "i32-vec"):
        return cons(sym("subtags"), [184])
    elif al_equal(k, "slice"):
        return cons(sym("subtags"), [200])
    elif al_equal(k, "strbuf"):
        return cons(sym("subtags"), [208])
    elif al_equal(k, "f64"):
        return cons(sym("subtags"), [216])
    elif al_equal(k, "hnode"):
        return cons(sym("subtags"), [232])
    elif al_equal(k, "u8-vec"):
        return cons(sym("subtags"), [248])
    else:
        return None

# Refine a value on the edge where its 3-bit pointer tag was just proven to be 5, so the header read at `-5`
# stays inside the window `xa-air-verify-mod` checks even when the value still carries a disjoint static kind
# fact. A union member guard reaches exactly that: `(or f64 str)` tests the `f64` subtag on a value the
# compiler already knows is a string. Non-variable operands carry no facts and pass through unchanged.
def xa_air_h2l_refine_tag5(x_op, st):
    if (not al_eq(xa_air_v_op_tag(x_op), sym("var"))):
        return cons(x_op, st)
    else:
        rr = xa_air_h2l_emit_fresh("val", "h.refine", [x_op, [sym("imm-fact"), ["tag", 5]]], st)
        return cons([sym("var"), head(rr)], tail(rr))

# Emit a short-circuiting chain of `l.eq` branches checking an object's masked header subtag against one
# or more valid subtag codes.
def xa_air_h2l_emit_subtag_loop(subv, subtags, jblk, src, st):
    st1 = head(subtags)
    rem = tail(subtags)
    if (rem is None):
        cr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), subv], [sym("imm-i"), st1]], st)
        st2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(cr)], src), tail(cr))
        return st2
    else:
        cr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), subv], [sym("imm-i"), st1]], st)
        brn = xa_air_h2l_fresh_blk(tail(cr))
        nblk = head(brn)
        __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), jblk, [head(cr)], nblk, None, src), tail(brn))
        __th_2 = xa_air_h2l_open_blk(nblk, None, None, __th_1)
        return xa_air_h2l_emit_subtag_loop(subv, rem, jblk, src, __th_2)

# Choose the destination `b1` SSA variable name for a multi-block `h.is` join block (reusing `dst-opt`
# or allocating fresh).
def xa_air_h2l_emit_is_join_res(dst_opt, st):
    if (dst_opt is None):
        return xa_air_h2l_fresh_val(st)
    else:
        return cons(dst_opt, st)

# Lower an `h.is` / `h.check` runtime kind test into AIR-L low-tag, word, or tag-5 header subtag comparisons.
def xa_air_h2l_emit_is(kind, x_op, dst_opt, st):
    spec = xa_air_h2l_kind_spec(kind)
    known = xa_air_h2l_op_known_kind(x_op, xa_air_h2l_st_kmap(st), None, None)
    src = xa_air_h2l_st_src(st)
    if ((spec is None) or (not al_truthy(xa_air_h2l_kind_may_be_p(known, kind)))):
        if (dst_opt is None):
            return xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("imm-i"), 0], [sym("imm-i"), 1]], st)
        else:
            return cons(
                dst_opt,
                xa_air_h2l_emit_dst(dst_opt, "b1", "l.eq", [[sym("imm-i"), 0], [sym("imm-i"), 1]], None, st)
            )
    elif (al_eq(head(spec), sym("number")) and
        (al_equal(known, "fix") or
            al_equal(known, "bigint") or
            al_equal(known, "f64") or
            al_equal(known, "number"))):
        if (dst_opt is None):
            return xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("imm-i"), 0], [sym("imm-i"), 0]], st)
        else:
            return cons(
                dst_opt,
                xa_air_h2l_emit_dst(dst_opt, "b1", "l.eq", [[sym("imm-i"), 0], [sym("imm-i"), 0]], None, st)
            )
    else:
        wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], st)
        wv = head(wr)
        st1 = tail(wr)
        if al_eq(head(spec), sym("word")):
            if (dst_opt is None):
                return xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), wv], [sym("imm-i"), tail(spec)]], st1)
            else:
                return cons(
                    dst_opt,
                    xa_air_h2l_emit_dst(dst_opt, "b1", "l.eq", [[sym("var"), wv], [sym("imm-i"), tail(spec)]], None, st1)
                )
        elif al_eq(head(spec), sym("tag")):
            tr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), wv], [sym("imm-i"), 7]], st1)
            tv = head(tr)
            st2 = tail(tr)
            if (dst_opt is None):
                return xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), tv], [sym("imm-i"), tail(spec)]], st2)
            else:
                return cons(
                    dst_opt,
                    xa_air_h2l_emit_dst(dst_opt, "b1", "l.eq", [[sym("var"), tv], [sym("imm-i"), tail(spec)]], None, st2)
                )
        elif al_eq(head(spec), sym("list")):
            nr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), wv], [sym("imm-i"), 7]], st1)
            is_nil = head(nr)
            brp = xa_air_h2l_fresh_blk(tail(nr))
            pblk = head(brp)
            brj = xa_air_h2l_fresh_blk(tail(brp))
            jblk = head(brj)
            st2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(is_nil, jblk, [is_nil], pblk, None, src), tail(brj))
            st3 = xa_air_h2l_open_blk(pblk, None, None, st2)
            tr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), wv], [sym("imm-i"), 7]], st3)
            pr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 1]], tail(tr))
            st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(pr)], src), tail(pr))
            rr = xa_air_h2l_emit_is_join_res(dst_opt, st4)
            rv = head(rr)
            return cons(rv, xa_air_h2l_open_blk(jblk, [[rv, "b1", None]], None, tail(rr)))
        elif al_eq(head(spec), sym("subtags")):
            tr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), wv], [sym("imm-i"), 7]], st1)
            t5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 5]], tail(tr))
            is_t5 = head(t5r)
            brh = xa_air_h2l_fresh_blk(tail(t5r))
            hblk = head(brh)
            brj = xa_air_h2l_fresh_blk(tail(brh))
            jblk = head(brj)
            st2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(is_t5, hblk, None, jblk, [is_t5], src), tail(brj))
            st3 = xa_air_h2l_open_blk(hblk, None, None, st2)
            rfr = xa_air_h2l_refine_tag5(x_op, st3)
            hr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], head(rfr), [sym("imm-i"), -5]], tail(rfr))
            sr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(hr)], [sym("imm-i"), 248]], tail(hr))
            st4 = xa_air_h2l_emit_subtag_loop(head(sr), tail(spec), jblk, src, tail(sr))
            rr = xa_air_h2l_emit_is_join_res(dst_opt, st4)
            rv = head(rr)
            return cons(rv, xa_air_h2l_open_blk(jblk, [[rv, "b1", None]], None, tail(rr)))
        else:
            tr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), wv], [sym("imm-i"), 7]], st1)
            tg = head(tr)
            fr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), tg], [sym("imm-i"), 0]], tail(tr))
            is_fix = head(fr)
            brb = xa_air_h2l_fresh_blk(tail(fr))
            bblk = head(brb)
            br5 = xa_air_h2l_fresh_blk(tail(brb))
            t5blk = head(br5)
            brh = xa_air_h2l_fresh_blk(tail(br5))
            hblk = head(brh)
            brj = xa_air_h2l_fresh_blk(tail(brh))
            jblk = head(brj)
            st2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(is_fix, jblk, [is_fix], bblk, None, src), tail(brj))
            st3 = xa_air_h2l_open_blk(bblk, None, None, st2)
            bir = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), tg], [sym("imm-i"), 6]], st3)
            st4 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bir), jblk, [head(bir)], t5blk, None, src), tail(bir))
            st5 = xa_air_h2l_open_blk(t5blk, None, None, st4)
            t5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), tg], [sym("imm-i"), 5]], st5)
            st6 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(t5r), hblk, None, jblk, [head(t5r)], src), tail(t5r))
            st7 = xa_air_h2l_open_blk(hblk, None, None, st6)
            rfr = xa_air_h2l_refine_tag5(x_op, st7)
            hr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], head(rfr), [sym("imm-i"), -5]], tail(rfr))
            sr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(hr)], [sym("imm-i"), 248]], tail(hr))
            f64r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(sr)], [sym("imm-i"), 216]], tail(sr))
            st8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(f64r)], src), tail(f64r))
            rr = xa_air_h2l_emit_is_join_res(dst_opt, st8)
            rv = head(rr)
            return cons(rv, xa_air_h2l_open_blk(jblk, [[rv, "b1", None]], None, tail(rr)))

# Constant fixnum, known-fixnum, and power-of-2 helpers
# Resolve an SSA operand back to its compile-time 61-bit fixnum immediate `(t . n)` if defined by
# `h.const`, else nil.
def xa_air_h2l_const_fixnum(opnd, valtbl, blocks):
    if (not al_eq(xa_air_v_op_tag(opnd), sym("var"))):
        return None
    else:
        ve = xa_air_v_val_entry(xa_air_v_op_arg1(opnd), valtbl)
        if (ve is None):
            return None
        else:
            def_site = tail(tail(tail(ve)))
            def_inst = tail(def_site)
            op0 = head(tail(def_inst))
            if (not al_equal((op0 if stringp(op0) else str(op0)), "h.const")):
                return None
            else:
                b = head(def_site)
                i = head(def_inst)
                if ((b >= 0) and (i >= 0)):
                    blk = xa_air_v_blk_at(blocks, b)
                    inst = xa_air_v_inst_at(xa_air_blk_insts(blk), i)
                    iargs = xa_air_inst_args(inst)
                    if (pairp(iargs) and al_eq(xa_air_v_op_tag(head(iargs)), sym("imm-i"))):
                        n = xa_air_v_op_arg1(head(iargs))
                        if (numberp(n) and (not f64p(n)) and al_truthy(xa_air_l_fixnum_fits(n))):
                            return cons(True, n)
                        else:
                            return None
                    else:
                        return None
                else:
                    return None

# Check whether an operand is statically known to hold a tagged fixnum via immediate, `fix` fact chain,
# or `h.const`.
def xa_air_h2l_op_known_fix_p(opnd, valtbl, blocks):
    tg = xa_air_v_op_tag(opnd)
    if al_eq(tg, sym("imm-i")):
        return xa_air_l_fixnum_fits(xa_air_v_op_arg1(opnd))
    elif al_eq(tg, sym("var")):
        vn = xa_air_v_op_arg1(opnd)
        return al_or(
            xa_air_v_chain_has_fact_loop(vn, "fix", valtbl, blocks, {}, 0),
            lambda: al_bool((not (xa_air_h2l_const_fixnum(opnd, valtbl, blocks) is None)))
        )
    else:
        return None

# Check whether an SSA operand is directly produced by `h.vec.new` (guaranteeing standard boxed vector
# layout, subtag 104).
def xa_air_h2l_known_vec_new_p(opnd, valtbl):
    return (
        (
            lambda ve:
                (al_bool((not (ve is None))) and al_equal(str(nth(5, ve)), "h.vec.new"))
        )(xa_air_v_val_entry(xa_air_v_op_arg1(opnd), valtbl))
        if al_eq(xa_air_v_op_tag(opnd), sym("var"))
        else None
    )

# Repeatedly divide by 2 to find the exponent `k` (<= 59) of a power-of-two integer, or return -1.
def xa_air_h2l_pow2_exp_loop(n, k: int) -> int:
    if (k > 59):
        return -1
    elif al_num_eq(n, 1):
        return k
    elif (not al_num_eq((n % 2), 0)):
        return -1
    else:
        return xa_air_h2l_pow2_exp_loop(al_div(n, 2), al_wrap((k + 1)))

# Return `k >= 1` when `n` is a positive integer power of two (`2^k`), or -1 otherwise.
def xa_air_h2l_pow2_exp(n) -> int:
    if ((not numberp(n)) or f64p(n) or (n <= 1)):
        return -1
    else:
        return xa_air_h2l_pow2_exp_loop(n, 0)

# Compute `2^k` iteratively for building power-of-two modulo bitmasks.
def xa_air_h2l_pow2_val_loop(k: int, acc):
    if (k <= 0):
        return acc
    else:
        return xa_air_h2l_pow2_val_loop(al_wrap((k - 1)), (acc * 2))

# Extract a tagged fixnum operand's 64-bit bit pattern (folded to `n * 8` when constant, or via `l.val.bits`).
def xa_air_h2l_fx_unbox(opnd, cnst, st):
    if (not (cnst is None)):
        return cons([sym("imm-i"), (tail(cnst) * 8)], st)
    else:
        r = xa_air_h2l_emit_fresh("i64", "l.val.bits", [opnd], st)
        return cons([sym("var"), head(r)], tail(r))

# Emit the minimal low-3-bit tag-zero check covering only operands not statically proven to be fixnums.
def xa_air_h2l_fx_tag_cond(wa_op, wb_op, a_fix, b_fix, st):
    if (al_truthy(a_fix) and al_truthy(b_fix)):
        return cons(None, st)
    elif al_truthy(a_fix):
        andr = xa_air_h2l_emit_fresh("i64", "l.and", [wb_op, [sym("imm-i"), 7]], st)
        okr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(andr)], [sym("imm-i"), 0]], tail(andr))
        return cons(head(okr), tail(okr))
    elif al_truthy(b_fix):
        andr = xa_air_h2l_emit_fresh("i64", "l.and", [wa_op, [sym("imm-i"), 7]], st)
        okr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(andr)], [sym("imm-i"), 0]], tail(andr))
        return cons(head(okr), tail(okr))
    else:
        orr = xa_air_h2l_emit_fresh("i64", "l.or", [wa_op, wb_op], st)
        andr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(orr)], [sym("imm-i"), 7]], tail(orr))
        okr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(andr)], [sym("imm-i"), 0]], tail(andr))
        return cons(head(okr), tail(okr))

# Fixnum guard + op lowering for h.fx.*
# Unbox two `h.fx.*` operands and emit a branch to an `int` type-trap block if either operand lacks a
# static fixnum proof.
def xa_air_h2l_guard_fx2(a_op, b_op, a_fix, b_fix, a_const, b_const, st):
    src = xa_air_h2l_st_src(st)
    ar = xa_air_h2l_fx_unbox(a_op, a_const, st)
    wa_op = head(ar)
    br = xa_air_h2l_fx_unbox(b_op, b_const, tail(ar))
    wb_op = head(br)
    cr = xa_air_h2l_fx_tag_cond(wa_op, wb_op, a_fix, b_fix, tail(br))
    ok_v = head(cr)
    st1 = tail(cr)
    if (ok_v is None):
        return [wa_op, wb_op, st1]
    else:
        bro = xa_air_h2l_fresh_blk(st1)
        oblk = head(bro)
        brt = xa_air_h2l_ensure_type_trap_blk("int", src, tail(bro))
        tblk = head(brt)
        __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(ok_v, oblk, None, tblk, None, src), tail(brt))
        __th_2 = xa_air_h2l_finish_local_trap_blk("int", tblk, src, __th_1)
        __th_3 = xa_air_h2l_open_blk(oblk, None, None, __th_2)
        return [wa_op, wb_op, __th_3]

# Map fixnum arithmetic/bitwise AIR-H opcodes whose tagged-word representations operate directly (`add`,
# `sub`, `and`, `or`, `xor`) to AIR-L ops.
def xa_air_h2l_fx_bin_l_op(op):
    if al_equal(op, "h.fx.add"):
        return "l.add"
    elif al_equal(op, "h.fx.sub"):
        return "l.sub"
    elif al_equal(op, "h.fx.and"):
        return "l.and"
    elif al_equal(op, "h.fx.or"):
        return "l.or"
    elif al_equal(op, "h.fx.xor"):
        return "l.xor"
    else:
        return None

# Map fixnum comparison AIR-H opcodes (`h.fx.eq`/`lt`/`le`/`gt`/`ge`) to signed AIR-L integer comparisons.
def xa_air_h2l_fx_cmp_l_op(op):
    if al_equal(op, "h.fx.eq"):
        return "l.eq"
    elif al_equal(op, "h.fx.lt"):
        return "l.lt"
    elif al_equal(op, "h.fx.le"):
        return "l.le"
    elif al_equal(op, "h.fx.gt"):
        return "l.gt"
    elif al_equal(op, "h.fx.ge"):
        return "l.ge"
    else:
        return None

# Emit strength-reduced floored division (`sar k` + mask `-8`) or modulo (`and (2^k - 1)*8`) on tagged
# fixnum words for power-of-two divisors.
def xa_air_h2l_emit_pow2_divmod_body(is_div, wa_op, k, dst_opt, attrs, st):
    rr = (
        (
            lambda sr:
                xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(sr)], [sym("imm-i"), -8]], tail(sr))
        )(xa_air_h2l_emit_fresh("i64", "l.sar", [wa_op, [sym("imm-i"), k]], st))
        if al_truthy(is_div)
        else (
            lambda mask:
                xa_air_h2l_emit_fresh("i64", "l.and", [wa_op, [sym("imm-i"), mask]], st)
        )(((xa_air_h2l_pow2_val_loop(k, 1) - 1) * 8))
    )
    fattrs = (attrs if al_truthy(xa_air_v_has_attr_p(attrs, "tag0")) else cons(["tag0", True], attrs))
    if (dst_opt is None):
        return xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(rr)]], fattrs, tail(rr))
    else:
        return xa_air_h2l_emit_dst(dst_opt, "val", "l.fix.word", [[sym("var"), head(rr)]], fattrs, tail(rr))

# Produce -1 when the truncated remainder must be adjusted for a variable divisor, else 0.
# A fixnum remainder cannot be INT64_MIN: xor/sub can select rem or -rem before testing its sign.
def xa_air_h2l_floor_adjust_mask(rem, bu_op, st):
    sign = xa_air_h2l_emit_fresh("i64", "l.sar", [bu_op, [sym("imm-i"), 63]], st)
    sop = [sym("var"), head(sign)]
    flip = xa_air_h2l_emit_fresh("i64", "l.xor", [[sym("var"), rem], sop], tail(sign))
    dir = xa_air_h2l_emit_fresh("i64", "l.sub", [[sym("var"), head(flip)], sop], tail(flip))
    return xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(dir)], [sym("imm-i"), 63]], tail(dir))

# Branch-free floor fix for a constant divisor d != 0: m = (d > 0 ? rem : -rem) >> 63 is -1 iff rem's sign opposes d
# (|rem| < |d|, no overflow); the floored result is q + m or rem + (m & d). Returns (i64-var . st).
def xa_air_h2l_floor_adjust_const(is_div, q, rem, d, st):
    tr = (
        cons(rem, st)
        if (d > 0)
        else xa_air_h2l_emit_fresh("i64", "l.sub", [[sym("imm-i"), 0], [sym("var"), rem]], st)
    )
    mr = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(tr)], [sym("imm-i"), 63]], tail(tr))
    if al_truthy(is_div):
        return xa_air_h2l_emit_fresh("i64", "l.add", [[sym("var"), q], [sym("var"), head(mr)]], tail(mr))
    else:
        ar = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(mr)], [sym("imm-i"), d]], tail(mr))
        return xa_air_h2l_emit_fresh("i64", "l.add", [[sym("var"), rem], [sym("var"), head(ar)]], tail(ar))

# Lower general fixnum floored division or modulo using signed `l.sdiv`/`l.srem` with branchless
# sign-mismatch floor adjustment.
def xa_air_h2l_emit_floored_divmod_body(is_div, wa_op, wb_op, a_const, b_const, dst_opt, attrs, st):
    aur = (
        cons([sym("imm-i"), tail(a_const)], st)
        if (not (a_const is None))
        else (
            lambda r:
                cons([sym("var"), head(r)], tail(r))
        )(xa_air_h2l_emit_fresh("i64", "l.sar", [wa_op, [sym("imm-i"), 3]], st))
    )
    au_op = head(aur)
    bur = (
        cons([sym("imm-i"), tail(b_const)], tail(aur))
        if (not (b_const is None))
        else (
            lambda r:
                cons([sym("var"), head(r)], tail(r))
        )(xa_air_h2l_emit_fresh("i64", "l.sar", [wb_op, [sym("imm-i"), 3]], tail(aur)))
    )
    bu_op = head(bur)
    qrr = (
        (
            lambda qr:
                (
                    lambda qv:
                        (
                            lambda pr:
                                (
                                    lambda rr:
                                        [qv, head(rr), tail(rr)]
                                )(xa_air_h2l_emit_fresh("i64", "l.sub", [au_op, [sym("var"), head(pr)]], tail(pr)))
                        )(xa_air_h2l_emit_fresh("i64", "l.mul", [[sym("var"), qv], bu_op], tail(qr)))
                )(head(qr))
        )(xa_air_h2l_emit_fresh("i64", "l.sdiv", [au_op, bu_op], tail(bur)))
        if al_truthy(is_div)
        else (
            lambda rr:
                [None, head(rr), tail(rr)]
        )(xa_air_h2l_emit_fresh("i64", "l.srem", [au_op, bu_op], tail(bur)))
    )
    q = nth(0, qrr)
    rem = nth(1, qrr)
    selr = (
        xa_air_h2l_floor_adjust_const(is_div, q, rem, tail(b_const), nth(2, qrr))
        if ((not (b_const is None)) and (not al_num_eq(tail(b_const), 0)))
        else (
            lambda mr:
                (
                    lambda mask:
                        (
                            xa_air_h2l_emit_fresh("i64", "l.add", [[sym("var"), q], mask], tail(mr))
                            if al_truthy(is_div)
                            else (
                                lambda ar:
                                    xa_air_h2l_emit_fresh("i64", "l.add", [[sym("var"), rem], [sym("var"), head(ar)]], tail(ar))
                            )(xa_air_h2l_emit_fresh("i64", "l.and", [mask, bu_op], tail(mr)))
                        )
                )([sym("var"), head(mr)])
        )(xa_air_h2l_floor_adjust_mask(rem, bu_op, nth(2, qrr)))
    )
    shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(selr)], [sym("imm-i"), 3]], tail(selr))
    fattrs = (attrs if al_truthy(xa_air_v_has_attr_p(attrs, "tag0")) else cons(["tag0", True], attrs))
    if (dst_opt is None):
        return xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(shr)]], fattrs, tail(shr))
    else:
        return xa_air_h2l_emit_dst(dst_opt, "val", "l.fix.word", [[sym("var"), head(shr)]], fattrs, tail(shr))

# Lower `h.fx.div`/`h.fx.mod` with a zero-divisor `div0` trap check (skipped for non-zero constants) and
# power-of-two fast path.
def xa_air_h2l_emit_fx_divmod(is_div, wa_op, wb_op, a_const, b_const, dst, attrs, st):
    src = xa_air_h2l_st_src(st)
    nb = (None if (b_const is None) else tail(b_const))
    p2k = (-1 if (nb is None) else xa_air_h2l_pow2_exp(nb))
    is_pow2_fast = ((is_div if al_truthy(is_div) else al_bool((p2k <= 28))) if (p2k >= 1) else None)
    st_body = (
        st
        if ((not (nb is None)) and (not al_num_eq(nb, 0)))
        else (
            lambda nzr:
                (
                    lambda brd:
                        (
                            lambda dblk:
                                (
                                    lambda br0:
                                        (
                                            lambda zblk:
                                                (
                                                    lambda __th_1:
                                                        (
                                                            lambda __th_2:
                                                                xa_air_h2l_open_blk(dblk, None, None, __th_2)
                                                        )(xa_air_h2l_emit_trap_blk(zblk, "div0", src, __th_1))
                                                )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nzr), dblk, None, zblk, None, src), tail(br0)))
                                        )(head(br0))
                                )(xa_air_h2l_fresh_blk(tail(brd)))
                        )(head(brd))
                )(xa_air_h2l_fresh_blk(tail(nzr)))
        )(xa_air_h2l_emit_fresh("b1", "l.ne", [wb_op, [sym("imm-i"), 0]], st))
    )
    if al_truthy(is_pow2_fast):
        return xa_air_h2l_emit_pow2_divmod_body(is_div, wa_op, p2k, dst, attrs, st_body)
    else:
        return xa_air_h2l_emit_floored_divmod_body(is_div, wa_op, wb_op, a_const, b_const, dst, attrs, st_body)

# Split a positive integer into `(s . q)` with `n = 2^s * q` and `q` odd.
def xa_air_h2l_odd_split(n, s: int):
    if al_num_eq((n % 2), 0):
        return xa_air_h2l_odd_split(al_div(n, 2), al_wrap((s + 1)))
    else:
        return cons(s, n)

# One Newton step `x * (2 - q*x) mod 2^64` per call (operands kept non-negative), doubling the correct low
# bits of the inverse of odd `q`; the seed `q` is right to 3 bits, so 5 steps reach 64.
def xa_air_h2l_u64_inv_loop(q, x, k: int):
    if (k <= 0):
        return x
    else:
        w = 18446744073709551616
        qx = ((q * x) % w)
        f = (((w + 2) - qx) % w)
        return xa_air_h2l_u64_inv_loop(q, ((x * f) % w), al_wrap((k - 1)))

# The inverse of odd `q` modulo 2^64, in signed i64 form for an `imm-i` operand.
def xa_air_h2l_u64_inv(q):
    x = xa_air_h2l_u64_inv_loop(q, q, 5)
    if (x >= 9223372036854775808):
        return (x - 18446744073709551616)
    else:
        return x

# `(x . d)` when operand `m` (unsubstituted, so it still names the dividend's `h.fx.mod`) is the result of
# `(h.fx.mod x C)` for a variable dividend `x` (after substitution) and a constant C whose |C| = d has an odd
# factor of at least 3 (powers of two keep their cheaper mask lowering), else nil.
def xa_air_h2l_fxmod_def(m_orig, m_op, valtbl, blocks, subst):
    if ((not al_eq(xa_air_v_op_tag(m_orig), sym("var"))) or (not al_equal(m_orig, m_op))):
        return None
    else:
        ve = xa_air_v_val_entry(xa_air_v_op_arg1(m_orig), valtbl)
        if ((ve is None) or
            (not al_equal(str(nth(5, ve)), "h.fx.mod")) or
            (nth(3, ve) < 0) or
            (nth(4, ve) < 0)):
            return None
        else:
            iargs = xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(xa_air_v_blk_at(blocks, nth(3, ve))), nth(4, ve)))
            if (not (pairp(iargs) and pairp(tail(iargs)))):
                return None
            else:
                c = xa_air_h2l_const_fixnum(head(tail(iargs)), valtbl, blocks)
                cv = (0 if (c is None) else tail(c))
                d = ((0 - cv) if (cv < 0) else cv)
                x = head(xa_air_h2l_subst_ops([head(iargs)], subst))
                if ((d > 2) and al_eq(xa_air_v_op_tag(x), sym("var")) and (tail(xa_air_h2l_odd_split(d, 0)) > 1)):
                    return cons(x, d)
                else:
                    return None

# `(x . d)` when an `h.fx.eq` compares a qualifying `(h.fx.mod x C)` result (xa-air-h2l-fxmod-def) with the
# constant 0, on either side, else nil.
def xa_air_h2l_fx_eq0_mod(orig_args, args, a_const, b_const, valtbl, blocks, subst):
    if (not (pairp(args) and pairp(tail(args)) and pairp(orig_args) and pairp(tail(orig_args)))):
        return None
    elif ((not (b_const is None)) and al_num_eq(tail(b_const), 0) and (a_const is None)):
        return xa_air_h2l_fxmod_def(head(orig_args), head(args), valtbl, blocks, subst)
    elif ((not (a_const is None)) and al_num_eq(tail(a_const), 0) and (b_const is None)):
        return xa_air_h2l_fxmod_def(head(tail(orig_args)), head(tail(args)), valtbl, blocks, subst)
    else:
        return None

# Lower `(fx= (fxmod x C) 0)` to a multiply divisibility test on the dividend (the `h.fx.mod`, which dominates the
# compare, already checked x's fixnum tag; its value goes dead when the compare was its only use). With |C| = d =
# 2^s * q, q odd: x' = x + K*d (K*d = ceil(2^60/d)*d) is a non-negative u64 below 2^62 and d | x iff d | x', and
# d | x' iff rotr64(x' * q^-1 mod 2^64, s) <=u floor((2^64 - 1) / d).
def xa_air_h2l_emit_fx_divisible(x, d, dst, st):
    sq = xa_air_h2l_odd_split(d, 0)
    s = head(sq)
    kd = (al_div((1152921504606846975 + d), d) * d)
    xb = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x], st)
    xu = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(xb)], [sym("imm-i"), 3]], tail(xb))
    xp = xa_air_h2l_emit_fresh("i64", "l.add", [[sym("var"), head(xu)], [sym("imm-i"), kd]], tail(xu))
    pr = xa_air_h2l_emit_fresh("i64", "l.mul", [[sym("var"), head(xp)], [sym("imm-i"), xa_air_h2l_u64_inv(tail(sq))]], tail(xp))
    rr = (
        pr
        if al_num_eq(s, 0)
        else (
            lambda lo:
                (
                    lambda hi:
                        xa_air_h2l_emit_fresh("i64", "l.or", [[sym("var"), head(lo)], [sym("var"), head(hi)]], tail(hi))
                )(xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(pr)], [sym("imm-i"), al_wrap((64 - s))]], tail(lo)))
        )(xa_air_h2l_emit_fresh("i64", "l.shr", [[sym("var"), head(pr)], [sym("imm-i"), s]], tail(pr)))
    )
    return xa_air_h2l_emit_dst(dst, "b1", "l.ule", [[sym("var"), head(rr)], [sym("imm-i"), al_div(18446744073709551615, d)]], None, tail(rr))

# Lower any `h.fx.*` arithmetic, bitwise, shift, comparison, or divmod instruction into guarded AIR-L
# integer operations.
def xa_air_h2l_emit_fx(op, a_op, b_op, dst, attrs, a_fix, b_fix, a_const, b_const, st):
    gr = xa_air_h2l_guard_fx2(a_op, b_op, a_fix, b_fix, a_const, b_const, st)
    wa_op = nth(0, gr)
    wb_op = nth(1, gr)
    st1 = nth(2, gr)
    binop = xa_air_h2l_fx_bin_l_op(op)
    cmpop = xa_air_h2l_fx_cmp_l_op(op)
    t0_attrs = (attrs if al_truthy(xa_air_v_has_attr_p(attrs, "tag0")) else cons(["tag0", True], attrs))
    if (not (binop is None)):
        rr = xa_air_h2l_emit_fresh("i64", binop, [wa_op, wb_op], st1)
        return xa_air_h2l_emit_dst(dst, "val", "l.fix.word", [[sym("var"), head(rr)]], t0_attrs, tail(rr))
    elif (not (cmpop is None)):
        return xa_air_h2l_emit_dst(dst, "b1", cmpop, [wa_op, wb_op], attrs, st1)
    elif al_equal(op, "h.fx.mul"):
        rr = (xa_air_h2l_emit_fresh("i64", "l.mul", [[sym("imm-i"), tail(a_const)], wb_op], st1) if (not (a_const is None)) else (xa_air_h2l_emit_fresh("i64", "l.mul", [wa_op, [sym("imm-i"), tail(b_const)]], st1) if (not (b_const is None)) else (
            lambda aur:
                xa_air_h2l_emit_fresh("i64", "l.mul", [[sym("var"), head(aur)], wb_op], tail(aur))
        )(xa_air_h2l_emit_fresh("i64", "l.sar", [wa_op, [sym("imm-i"), 3]], st1))))
        return xa_air_h2l_emit_dst(dst, "val", "l.fix.word", [[sym("var"), head(rr)]], t0_attrs, tail(rr))
    elif al_equal(op, "h.fx.shl"):
        sr = (
            cons([sym("imm-i"), tail(b_const)], st1)
            if (not (b_const is None))
            else (
                lambda r:
                    cons([sym("var"), head(r)], tail(r))
            )(xa_air_h2l_emit_fresh("i64", "l.sar", [wb_op, [sym("imm-i"), 3]], st1))
        )
        rr = xa_air_h2l_emit_fresh("i64", "l.shl", [wa_op, head(sr)], tail(sr))
        return xa_air_h2l_emit_dst(dst, "val", "l.fix.word", [[sym("var"), head(rr)]], t0_attrs, tail(rr))
    elif al_equal(op, "h.fx.shr"):
        aur = (
            cons([sym("imm-i"), tail(a_const)], st1)
            if (not (a_const is None))
            else (
                lambda r:
                    cons([sym("var"), head(r)], tail(r))
            )(xa_air_h2l_emit_fresh("i64", "l.sar", [wa_op, [sym("imm-i"), 3]], st1))
        )
        sr = (
            cons([sym("imm-i"), tail(b_const)], tail(aur))
            if (not (b_const is None))
            else (
                lambda r:
                    cons([sym("var"), head(r)], tail(r))
            )(xa_air_h2l_emit_fresh("i64", "l.sar", [wb_op, [sym("imm-i"), 3]], tail(aur)))
        )
        rur = xa_air_h2l_emit_fresh("i64", "l.sar", [head(aur), head(sr)], tail(sr))
        rr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(rur)], [sym("imm-i"), 3]], tail(rur))
        return xa_air_h2l_emit_dst(dst, "val", "l.fix.word", [[sym("var"), head(rr)]], t0_attrs, tail(rr))
    else:
        return xa_air_h2l_emit_fx_divmod(al_equal(op, "h.fx.div"), wa_op, wb_op, a_const, b_const, dst, attrs, st1)

# Generic arithmetic (h.add / h.sub / h.mul) and comparisons (h.lt / h.le / h.gt / h.ge / h.num.eq)
# Map generic `h.add`/`h.sub`/`h.mul` to `(overflow-l-op runtime-fallback is-mul)` descriptors.
def xa_air_h2l_gen_arith_info(op):
    if al_equal(op, "h.add"):
        return ["l.add.ovf", "rt_add2", None]
    elif al_equal(op, "h.sub"):
        return ["l.sub.ovf", "rt_sub2", None]
    elif al_equal(op, "h.mul"):
        return ["l.mul.ovf", "rt_mul2", True]
    else:
        return None

# Like xa-air-h2l-gen-arith-info, but a later step of a direct n-ary fold (`(attr vfold t)`) falls back to the
# rt_*2_fold routine, which raises the f64-fold diagnostic when the accumulator is f64 and the operand is not.
def xa_air_h2l_gen_arith_info_attrs(op, attrs):
    if (not al_truthy(xa_air_v_has_attr_p(attrs, "vfold"))):
        return xa_air_h2l_gen_arith_info(op)
    elif al_equal(op, "h.add"):
        return ["l.add.ovf", "rt_add2_fold", None]
    elif al_equal(op, "h.sub"):
        return ["l.sub.ovf", "rt_sub2_fold", None]
    elif al_equal(op, "h.mul"):
        return ["l.mul.ovf", "rt_mul2_fold", True]
    else:
        return None

# Map generic numeric comparisons (`h.lt`/`le`/`gt`/`ge`/`h.num.eq`) to `(l-cmp-op runtime-fallback)` descriptors.
def xa_air_h2l_gen_cmp_info(op):
    if al_equal(op, "h.lt"):
        return ["l.lt", "rt_b_lt"]
    elif al_equal(op, "h.le"):
        return ["l.le", "rt_b_le"]
    elif al_equal(op, "h.gt"):
        return ["l.gt", "rt_b_gt"]
    elif al_equal(op, "h.ge"):
        return ["l.ge", "rt_b_ge"]
    elif al_equal(op, "h.num.eq"):
        return ["l.eq", "rt_b_num_eq"]
    else:
        return None

# True when a generic `h.mul` fast path by fixnum constant `c` must untag its variable operand `w-op` first. The
# tagged word times the untagged `c` is tag-correct only for a proven fixnum, and a fact-trusted operand (`trusted`:
# no tag check was emitted, as for a typed call result or a closed-world `def-` parameter) carries no proof that
# alien-ir-verify can see, so its product would be raw (R1) whenever it stays live across a GC call.
def xa_air_h2l_mul_untag_p(w_op, c, trusted):
    return (
        (al_eq(head(w_op), sym("var")) and al_bool((not al_num_eq((c % 8), 0))))
        if al_truthy(trusted)
        else None
    )

# Emit the fixnum fast-path overflow-checked arithmetic op (`l.add/sub/mul.ovf`) branching to the slow
# path on signed overflow. A constant multiplier against a fact-trusted operand (xa-air-h2l-mul-untag-p) multiplies
# `(w >> 3)` by the tagged constant `8c` like the variable-multiplier path: the same product and overflow flag for
# every fixnum `w`, with the low 3 bits zero whatever `w` holds, so the result is a fixnum word by construction.
def xa_air_h2l_emit_gen_arith_body(ovf_op, is_mul, wa_op, wb_op, a_const, b_const, trusted, oblk, sblk, src, st):
    lr = ([wa_op, wb_op, st] if (not al_truthy(is_mul)) else ((
        lambda sr:
            [[sym("imm-i"), (tail(a_const) * 8)], [sym("var"), head(sr)], tail(sr)]
    )(xa_air_h2l_emit_fresh("i64", "l.sar", [wb_op, [sym("imm-i"), 3]], st)) if ((not (a_const is None)) and al_truthy(xa_air_h2l_mul_untag_p(wb_op, tail(a_const), trusted))) else ([[sym("imm-i"), tail(a_const)], wb_op, st] if (not (a_const is None)) else ((
        lambda sr:
            [[sym("var"), head(sr)], [sym("imm-i"), (tail(b_const) * 8)], tail(sr)]
    )(xa_air_h2l_emit_fresh("i64", "l.sar", [wa_op, [sym("imm-i"), 3]], st)) if ((not (b_const is None)) and al_truthy(xa_air_h2l_mul_untag_p(wa_op, tail(b_const), trusted))) else ([wa_op, [sym("imm-i"), tail(b_const)], st] if (not (b_const is None)) else (
        lambda sr:
            [[sym("var"), head(sr)], wb_op, tail(sr)]
    )(xa_air_h2l_emit_fresh("i64", "l.sar", [wa_op, [sym("imm-i"), 3]], st)))))))
    lhs = nth(0, lr)
    rhs = nth(1, lr)
    st1 = nth(2, lr)
    rwr = xa_air_h2l_fresh_val(st1)
    rw = head(rwr)
    ovfr = xa_air_h2l_fresh_val(tail(rwr))
    ovf = head(ovfr)
    __th_1 = xa_air_h2l_emit([[rw, "i64"], [ovf, "b1"]], ovf_op, [lhs, rhs], None, tail(ovfr))
    __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(ovf, sblk, None, oblk, None, src), __th_1)
    return cons(rw, __th_2)

# Lower generic `h.add`/`h.sub`/`h.mul` into an inline fixnum fast path with overflow check and cold
# runtime fallback (`rt_add2`/`sub2`/`mul2`).
def xa_air_h2l_emit_gen_arith(info, a_op, b_op, dst, a_fix, b_fix, a_const, b_const, st):
    ovf_op = nth(0, info)
    rt_lbl = nth(1, info)
    is_mul = nth(2, info)
    src = xa_air_h2l_st_src(st)
    ar = xa_air_h2l_fx_unbox(a_op, a_const, st)
    wa_op = head(ar)
    br = xa_air_h2l_fx_unbox(b_op, b_const, tail(ar))
    wb_op = head(br)
    cr = xa_air_h2l_fx_tag_cond(wa_op, wb_op, a_fix, b_fix, tail(br))
    ok_v = head(cr)
    st1 = tail(cr)
    bro = xa_air_h2l_fresh_blk(st1)
    oblk = head(bro)
    brs = xa_air_h2l_fresh_blk(tail(bro))
    sblk = head(brs)
    brj = xa_air_h2l_fresh_blk(tail(brs))
    jblk = head(brj)
    st2 = (
        tail(brj)
        if (ok_v is None)
        else (
            lambda brf:
                (
                    lambda fblk:
                        (
                            lambda s0:
                                xa_air_h2l_open_blk(fblk, None, None, s0)
                        )(xa_air_h2l_close_blk(xa_air_h2l_br_term(ok_v, fblk, None, sblk, None, src), tail(brf)))
                )(head(brf))
        )(xa_air_h2l_fresh_blk(tail(brj)))
    )
    bdr = xa_air_h2l_emit_gen_arith_body(ovf_op, is_mul, wa_op, wb_op, a_const, b_const, al_bool((ok_v is None)), oblk, sblk, src, st2)
    rw = head(bdr)
    st5 = tail(bdr)
    st6 = xa_air_h2l_open_blk(oblk, None, None, st5)
    fvr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), rw]], [["tag0", True]], st6)
    st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fvr)], src), tail(fvr))
    st8 = xa_air_h2l_open_blk(sblk, None, ["cold"], st7)
    svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rt_lbl], a_op, b_op], st8)
    st9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
    return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st9)

# Lower generic numeric comparisons into an inline fixnum comparison fast path with cold runtime
# fallback for bignums/f64.
def xa_air_h2l_emit_gen_cmp(info, a_op, b_op, dst, a_fix, b_fix, a_const, b_const, st):
    lcmp = nth(0, info)
    rt_lbl = nth(1, info)
    src = xa_air_h2l_st_src(st)
    ar = xa_air_h2l_fx_unbox(a_op, a_const, st)
    wa_op = head(ar)
    br = xa_air_h2l_fx_unbox(b_op, b_const, tail(ar))
    wb_op = head(br)
    cr = xa_air_h2l_fx_tag_cond(wa_op, wb_op, a_fix, b_fix, tail(br))
    ok_v = head(cr)
    st1 = tail(cr)
    if (ok_v is None):
        return xa_air_h2l_emit_dst(dst, "b1", lcmp, [wa_op, wb_op], None, st1)
    else:
        brf = xa_air_h2l_fresh_blk(st1)
        fblk = head(brf)
        brs = xa_air_h2l_fresh_blk(tail(brf))
        sblk = head(brs)
        brj = xa_air_h2l_fresh_blk(tail(brs))
        jblk = head(brj)
        st2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(ok_v, fblk, None, sblk, None, src), tail(brj))
        st3 = xa_air_h2l_open_blk(fblk, None, None, st2)
        fcr = xa_air_h2l_emit_fresh("b1", lcmp, [wa_op, wb_op], st3)
        st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fcr)], src), tail(fcr))
        st5 = xa_air_h2l_open_blk(sblk, None, ["cold"], st4)
        srr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rt_lbl], a_op, b_op], st5)
        swr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[sym("var"), head(srr)]], tail(srr))
        scr = xa_air_h2l_emit_fresh("b1", "l.ne", [[sym("var"), head(swr)], [sym("imm-i"), 7]], tail(swr))
        st6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(scr)], src), tail(scr))
        return xa_air_h2l_open_blk(jblk, [[dst, "b1", None]], None, st6)

# Emit the chained fast-path guards (fixnum tags, non-zero divisor, and `INT_MIN / -1` overflow) routing
# edge cases to the runtime fallback.
def xa_air_h2l_emit_gen_divmod_guards(wa_op, wb_op, a_fix, b_fix, a_const, nb, need_tag, need_nz, need_ovf, fblk, sblk, src, st):
    st1 = (
        st
        if (not al_truthy(need_tag))
        else (
            lambda cr:
                (
                    lambda ok_v:
                        (
                            (
                                lambda br:
                                    (
                                        lambda nxblk:
                                            (
                                                lambda s0:
                                                    xa_air_h2l_open_blk(nxblk, None, None, s0)
                                            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(ok_v, nxblk, None, sblk, None, src), tail(br)))
                                    )(head(br))
                            )(xa_air_h2l_fresh_blk(tail(cr)))
                            if (al_truthy(need_nz) or al_truthy(need_ovf))
                            else xa_air_h2l_close_blk(xa_air_h2l_br_term(ok_v, fblk, None, sblk, None, src), tail(cr))
                        )
                )(head(cr))
        )(xa_air_h2l_fx_tag_cond(wa_op, wb_op, a_fix, b_fix, st))
    )
    st2 = (
        st1
        if (not al_truthy(need_nz))
        else (
            lambda nzr:
                (
                    (
                        lambda br:
                            (
                                lambda ovblk:
                                    (
                                        lambda s0:
                                            xa_air_h2l_open_blk(ovblk, None, None, s0)
                                    )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nzr), ovblk, None, sblk, None, src), tail(br)))
                            )(head(br))
                    )(xa_air_h2l_fresh_blk(tail(nzr)))
                    if al_truthy(need_ovf)
                    else xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nzr), fblk, None, sblk, None, src), tail(nzr))
                )
        )(xa_air_h2l_emit_fresh("b1", "l.ne", [wb_op, [sym("imm-i"), 0]], st1))
    )
    if (not al_truthy(need_ovf)):
        return st2
    elif ((not (nb is None)) and al_num_eq(nb, -1)):
        nminr = xa_air_h2l_emit_fresh("b1", "l.ne", [wa_op, [sym("imm-i"), -9223372036854775808]], st2)
        return xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nminr), fblk, None, sblk, None, src), tail(nminr))
    else:
        ism1r = xa_air_h2l_emit_fresh("b1", "l.eq", [wb_op, [sym("imm-i"), -8]], st2)
        brm = xa_air_h2l_fresh_blk(tail(ism1r))
        m1blk = head(brm)
        s0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ism1r), m1blk, None, fblk, None, src), tail(brm))
        s1 = xa_air_h2l_open_blk(m1blk, None, ["cold"], s0)
        nminr = xa_air_h2l_emit_fresh("b1", "l.ne", [wa_op, [sym("imm-i"), -9223372036854775808]], s1)
        return xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nminr), fblk, None, sblk, None, src), tail(nminr))

# Lower generic `h.div`/`h.mod` using power-of-two or floored fixnum fast paths with cold
# `rt_div2`/`rt_mod2` fallback for bignums, zero, or overflow.
def xa_air_h2l_emit_gen_divmod(is_div, a_op, b_op, dst, a_fix, b_fix, a_const, b_const, st):
    src = xa_air_h2l_st_src(st)
    rt_lbl = ("rt_div2" if al_truthy(is_div) else "rt_mod2")
    nb = (None if (b_const is None) else tail(b_const))
    p2k = (-1 if (nb is None) else xa_air_h2l_pow2_exp(nb))
    is_pow2_fast = ((is_div if al_truthy(is_div) else al_bool((p2k <= 28))) if (p2k >= 1) else None)
    if ((not (nb is None)) and al_num_eq(nb, 0)):
        return xa_air_h2l_emit_dst(dst, "val", "call.rt", [[sym("imm-sym"), rt_lbl], a_op, b_op], None, st)
    elif al_truthy(is_pow2_fast):
        ar = xa_air_h2l_fx_unbox(a_op, a_const, st)
        wa_op = head(ar)
        st1 = tail(ar)
        if al_truthy(a_fix):
            return xa_air_h2l_emit_pow2_divmod_body(is_div, wa_op, p2k, dst, None, st1)
        else:
            andr = xa_air_h2l_emit_fresh("i64", "l.and", [wa_op, [sym("imm-i"), 7]], st1)
            fxr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(andr)], [sym("imm-i"), 0]], tail(andr))
            brf = xa_air_h2l_fresh_blk(tail(fxr))
            fblk = head(brf)
            brs = xa_air_h2l_fresh_blk(tail(brf))
            sblk = head(brs)
            brj = xa_air_h2l_fresh_blk(tail(brs))
            jblk = head(brj)
            st2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(fxr), fblk, None, sblk, None, src), tail(brj))
            st3 = xa_air_h2l_open_blk(fblk, None, None, st2)
            rr = xa_air_h2l_emit_pow2_divmod_body(is_div, wa_op, p2k, None, None, st3)
            st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(rr)], src), tail(rr))
            st5 = xa_air_h2l_open_blk(sblk, None, ["cold"], st4)
            svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rt_lbl], a_op, b_op], st5)
            st6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
            return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st6)
    else:
        ar = xa_air_h2l_fx_unbox(a_op, a_const, st)
        wa_op = head(ar)
        br = xa_air_h2l_fx_unbox(b_op, b_const, tail(ar))
        wb_op = head(br)
        st1 = tail(br)
        need_tag = al_bool((not (al_truthy(a_fix) and al_truthy(b_fix))))
        need_nz = al_bool((nb is None))
        need_ovf = (
            (al_bool((nb is None)) or al_bool(al_num_eq(nb, -1))) and
            (al_bool((a_const is None)) or al_bool(al_num_eq(tail(a_const), -1152921504606846976)))
        )
        if ((not al_truthy(need_tag)) and (not al_truthy(need_nz)) and (not al_truthy(need_ovf))):
            return xa_air_h2l_emit_floored_divmod_body(is_div, wa_op, wb_op, a_const, b_const, dst, None, st1)
        else:
            brf = xa_air_h2l_fresh_blk(st1)
            fblk = head(brf)
            brs = xa_air_h2l_fresh_blk(tail(brf))
            sblk = head(brs)
            brj = xa_air_h2l_fresh_blk(tail(brs))
            jblk = head(brj)
            st2 = xa_air_h2l_emit_gen_divmod_guards(wa_op, wb_op, a_fix, b_fix, a_const, nb, need_tag, need_nz, need_ovf, fblk, sblk, src, tail(brj))
            st3 = xa_air_h2l_open_blk(fblk, None, None, st2)
            rr = xa_air_h2l_emit_floored_divmod_body(is_div, wa_op, wb_op, a_const, b_const, None, None, st3)
            st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(rr)], src), tail(rr))
            st5 = xa_air_h2l_open_blk(sblk, None, ["cold"], st4)
            svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rt_lbl], a_op, b_op], st5)
            st6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
            return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st6)

# Direct runtime-mapped H ops (fallback for larger vec.new or ops without inline fast paths)
def xa_air_h2l_rt_op_name(op, args):
    if al_equal(op, "h.div"):
        return "rt_div2"
    elif al_equal(op, "h.mod"):
        return "rt_mod2"
    elif al_equal(op, "h.vec.len"):
        return "rt_b_vec_len"
    elif al_equal(op, "h.vec.new"):
        return "rt_b_vec"
    elif al_equal(op, "h.vec.ref"):
        return "rt_b_vec_ref"
    elif al_equal(op, "h.vec.set"):
        return "rt_b_vec_set"
    elif al_equal(op, "h.vec.set.reuse"):
        return "rt_fbip_vec_set"
    elif al_equal(op, "h.str.len"):
        return "rt_b_string_length"
    elif al_equal(op, "h.str.byte"):
        return "rt_b_char_code_at"
    elif al_equal(op, "h.str.cat"):
        if al_num_eq(xa_list_len(args), 2):
            return "rt_str_append2"
        else:
            return "rt_b_string_append"
    elif al_equal(op, "h.map.get"):
        return "rt_b_map_get"
    elif al_equal(op, "h.map.put"):
        return "rt_b_map_put"
    elif al_equal(op, "h.map.put.reuse"):
        return "rt_fbip_map_put"
    elif al_equal(op, "h.rev.reuse"):
        return "rt_fbip_reverse"
    elif al_equal(op, "h.f64.box"):
        return "rt_f64_box"
    elif al_equal(op, "h.f64.unbox"):
        return "rt_f64_unbox"
    elif al_equal(op, "h.fuel"):
        return "rt_sandbox_tick"
    else:
        return None

# Pair alloc / car / cdr
# Lower `h.cons` into a 24-byte `l.alloc` (header 6152), car/cdr stores at offsets 8 and 16, and tag-1
# pointer tagging.
def xa_air_h2l_emit_cons(a_op, b_op, dst, facts, attrs, st):
    pr = xa_air_h2l_emit_fresh("ptr", "l.alloc", [[sym("imm-i"), 24], [sym("imm-i"), 6152]], st)
    p = head(pr)
    __th_1 = xa_air_h2l_emit(None, "l.store", [[sym("imm-type"), "val"], [sym("var"), p], [sym("imm-i"), 8], a_op], None, tail(pr))
    __th_2 = xa_air_h2l_emit(None, "l.store", [[sym("imm-type"), "val"], [sym("var"), p], [sym("imm-i"), 16], b_op], None, __th_1)
    return xa_air_h2l_emit_facts([[dst, "val"]], "l.tag", [[sym("var"), p], [sym("imm-i"), 1]], facts, attrs, __th_2)

# Lower `h.car`/`h.cdr` into a direct `l.load` when known-pair, a tag-1 trap-pair check when proven
# non-nil, otherwise check tag 1, return `nil` on `nil` (word 7), or trap `pair`.
def xa_air_h2l_emit_car_cdr(off, x_op, dst, known_pair, non_nil_p, st):
    if al_truthy(known_pair):
        return xa_air_h2l_emit_dst(dst, "val", "l.load", [[sym("imm-type"), "val"], x_op, [sym("imm-i"), off]], None, st)
    elif al_truthy(non_nil_p):
        src = xa_air_h2l_st_src(st)
        wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], st)
        tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
        ipr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 1]], tail(tgr))
        brp = xa_air_h2l_fresh_blk(tail(ipr))
        pblk = head(brp)
        brt = xa_air_h2l_ensure_type_trap_blk("pair", src, tail(brp))
        tblk = head(brt)
        __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ipr), pblk, None, tblk, None, src), tail(brt))
        __th_2 = xa_air_h2l_finish_local_trap_blk("pair", tblk, src, __th_1)
        __th_3 = xa_air_h2l_open_blk(pblk, None, None, __th_2)
        return xa_air_h2l_emit_dst(dst, "val", "l.load", [[sym("imm-type"), "val"], x_op, [sym("imm-i"), off]], None, __th_3)
    else:
        src = xa_air_h2l_st_src(st)
        wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], st)
        w = head(wr)
        tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), w], [sym("imm-i"), 7]], tail(wr))
        ipr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 1]], tail(tgr))
        brp = xa_air_h2l_fresh_blk(tail(ipr))
        pblk = head(brp)
        brc = xa_air_h2l_fresh_blk(tail(brp))
        cblk = head(brc)
        brn = xa_air_h2l_fresh_blk(tail(brc))
        nblk = head(brn)
        brt = xa_air_h2l_ensure_type_trap_blk("pair", src, tail(brn))
        tblk = head(brt)
        brj = xa_air_h2l_fresh_blk(tail(brt))
        jblk = head(brj)
        st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ipr), pblk, None, cblk, None, src), tail(brj))
        st2 = xa_air_h2l_open_blk(pblk, None, None, st1)
        lr = xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], x_op, [sym("imm-i"), off]], st2)
        st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(lr)], src), tail(lr))
        st4 = xa_air_h2l_open_blk(cblk, None, ["cold"], st3)
        inr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), w], [sym("imm-i"), 7]], st4)
        st5 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(inr), nblk, None, tblk, None, src), tail(inr))
        st5b = xa_air_h2l_finish_local_trap_blk("pair", tblk, src, st5)
        st6 = xa_air_h2l_open_blk(nblk, None, ["cold"], st5b)
        rnr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-nil")]], st6)
        __th_1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(rnr)], src), tail(rnr))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, __th_1)

# For a proven pair-or-nil, branch on nil alone and retain the nil result without touching memory.
def xa_air_h2l_emit_list_field(off, x_op, dst, st):
    src = xa_air_h2l_st_src(st)
    wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], st)
    nr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
    p = xa_air_h2l_fresh_blk(tail(nr))
    n = xa_air_h2l_fresh_blk(tail(p))
    j = xa_air_h2l_fresh_blk(tail(n))
    ps = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(head(p), None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nr), head(n), None, head(p), None, src), __th_1))
    )(tail(j))
    lr = xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], x_op, [sym("imm-i"), off]], ps)
    ns = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(head(n), None, ["cold"], __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(j), [head(lr)], src), __th_1))
    )(tail(lr))
    nv = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-nil")]], ns)
    __th_1 = tail(nv)
    __th_2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(j), [head(nv)], src), __th_1)
    return xa_air_h2l_open_blk(head(j), [[dst, "val", None]], None, __th_2)

# Lower pair access without computing arithmetic metadata, selecting the weakest check needed by the operand facts.
def xa_air_h2l_lower_car_cdr(op, dsts, orig_args, args, attrs, valtbl, blocks, st):
    x = head(args)
    o = head(orig_args)
    kmap = xa_air_h2l_st_kmap(st)
    k = xa_air_v_get_attr(attrs, "k0")
    nn = al_bool((not (xa_air_v_get_attr(attrs, "non-nil") is None)))
    dst = (head(head(dsts)) if pairp(dsts) else None)
    off = (7 if al_equal(op, "h.car") else 15)
    xk = xa_air_h2l_op_known_kind(x, kmap, valtbl, blocks)
    kp = (
        True
        if al_equal(tail(k), "pair")
        else al_or(
            xa_air_h2l_op_is_kind_p(o, kmap, "pair"),
            lambda: xa_air_h2l_op_is_kind_p(x, kmap, "pair")
        )
    )
    kl = (
        (
            True
            if al_equal(tail(k), "list")
            else al_or(
                xa_air_h2l_op_is_kind_p(o, kmap, "list"),
                lambda: xa_air_h2l_op_is_kind_p(x, kmap, "list")
            )
        )
        if (not al_truthy(kp))
        else None
    )
    if ((not al_truthy(kp)) and
        (not al_truthy(kl)) and
        (not al_truthy(xa_air_h2l_kind_may_be_p(xk, "pair")))):
        if al_equal(xk, "nil"):
            return xa_air_h2l_emit_dst(dst, "val", "h.const", [[sym("imm-nil")]], None, st)
        else:
            return xa_air_h2l_emit_facts(dsts, "call.rt", [[sym("imm-sym"), ("rt_b_car" if al_equal(op, "h.car") else "rt_b_cdr")], x], None, attrs, st)
    elif (al_truthy(kl) and (not al_truthy(nn))):
        return xa_air_h2l_emit_list_field(off, x, dst, st)
    else:
        return xa_air_h2l_emit_car_cdr(off, x, dst, (kp if al_truthy(kp) else (nn if al_truthy(kl) else None)), nn, st)

# Lower `(at x i)` of unknown kind: a plain vector (tag 5, subtag 104) with a fixnum 0 <= i < len loads inline; any
# other value or index takes a cold `rt_b_at` call, so results and errors are unchanged.
def xa_air_h2l_emit_at_fast(x_op, i_op, const_k, known_fix, dst, st):
    src = xa_air_h2l_st_src(st)
    brs = xa_air_h2l_fresh_blk(st)
    sblk = head(brs)
    brj = xa_air_h2l_fresh_blk(tail(brs))
    jblk = head(brj)
    wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], tail(brj))
    tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
    i5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 5]], tail(tgr))
    brh = xa_air_h2l_fresh_blk(tail(i5r))
    st1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(head(brh), None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i5r), head(brh), None, sblk, None, src), __th_1))
    )(tail(brh))
    hdrr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), -5]], st1)
    subr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248]], tail(hdrr))
    isr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104]], tail(subr))
    brl = xa_air_h2l_fresh_blk(tail(isr))
    st2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(head(brl), None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), head(brl), None, sblk, None, src), __th_1))
    )(tail(brl))
    st3 = (
        st2
        if ((not (const_k is None)) or al_truthy(known_fix))
        else (
            lambda wir:
                (
                    lambda itr:
                        (
                            lambda ifr:
                                (
                                    lambda bri:
                                        (
                                            lambda __th_1:
                                                (
                                                    lambda __th_2:
                                                        xa_air_h2l_open_blk(head(bri), None, None, __th_2)
                                                )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), head(bri), None, sblk, None, src), __th_1))
                                        )(tail(bri))
                                )(xa_air_h2l_fresh_blk(tail(ifr)))
                        )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0]], tail(itr)))
                )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7]], tail(wir)))
        )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [i_op], st2))
    )
    uir = (
        cons([sym("imm-i"), const_k], st3)
        if (not (const_k is None))
        else (
            lambda wir:
                (
                    lambda sr:
                        cons([sym("var"), head(sr)], tail(sr))
                )(xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3]], tail(wir)))
        )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [i_op], st3))
    )
    ui_op = head(uir)
    lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), 3]], tail(uir))
    bndr = xa_air_h2l_emit_fresh("b1", "l.ult", [ui_op, [sym("var"), head(lr)]], tail(lr))
    brf = xa_air_h2l_fresh_blk(tail(bndr))
    st4 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(head(brf), None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), head(brf), None, sblk, None, src), __th_1))
    )(tail(brf))
    er = (
        xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], x_op, [sym("imm-i"), (11 + (8 * const_k))]], st4)
        if (not (const_k is None))
        else xa_air_h2l_emit_fresh("val", "l.loadx", [[sym("imm-type"), "val"], x_op, ui_op, [sym("imm-i"), 8], [sym("imm-i"), 11]], st4)
    )
    st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(er)], src), tail(er))
    st6 = xa_air_h2l_open_blk(sblk, None, ["cold"], st5)
    svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_at"], x_op, i_op], st6)
    st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
    return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st7)

# Emit the tag-5 and header-subtag `sub` checks on `x-op`, branching to `fail-blk` on a mismatch; returns the state
# positioned in the block where both checks passed.
def xa_air_h2l_emit_subtag_guard(x_op, sub, fail_blk, src, st):
    wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], st)
    tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
    i5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 5]], tail(tgr))
    brh = xa_air_h2l_fresh_blk(tail(i5r))
    st1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(head(brh), None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i5r), head(brh), None, fail_blk, None, src), __th_1))
    )(tail(brh))
    hdrr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), -5]], st1)
    subr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248]], tail(hdrr))
    isr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), sub]], tail(subr))
    brl = xa_air_h2l_fresh_blk(tail(isr))
    __th_1 = tail(brl)
    __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), head(brl), None, fail_blk, None, src), __th_1)
    return xa_air_h2l_open_blk(head(brl), None, None, __th_2)

# Emit the fixnum-tag check on `i-op`, branching to `fail-blk` otherwise; returns the state positioned in the block
# where it passed.
def xa_air_h2l_emit_fix_guard(i_op, fail_blk, src, st):
    wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [i_op], st)
    itr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7]], tail(wir))
    ifr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0]], tail(itr))
    bri = xa_air_h2l_fresh_blk(tail(ifr))
    __th_1 = tail(bri)
    __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), head(bri), None, fail_blk, None, src), __th_1)
    return xa_air_h2l_open_blk(head(bri), None, None, __th_2)

# Continue in a fresh block after a successful runtime guard, or branch to the shared fallback.
# local
def xa_air_h2l_guard(cmp, args, fail, src, st):
    test = xa_air_h2l_emit_fresh("b1", cmp, args, st)
    next = xa_air_h2l_fresh_blk(tail(test))
    __th_1 = tail(next)
    __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(test), head(next), None, fail, None, src), __th_1)
    return xa_air_h2l_open_blk(head(next), None, None, __th_2)

# Inline only already-certified affine packed setters. Non-nursery objects and unusual inputs use the full
# FBIP routine, which owns the old-space, negative-index, large-value, and error cases.
# local
def xa_air_h2l_emit_packed_set(rtn, args, dst, st):
    v = nth(1, args)
    idx = nth(2, args)
    x = nth(3, args)
    u8 = al_equal(rtn, "rt_fbip_u8_vec_set")
    ty = ("i8" if al_truthy(u8) else "i64")
    src = xa_air_h2l_st_src(st)
    slow = xa_air_h2l_fresh_blk(st)
    fail = head(slow)
    join = xa_air_h2l_fresh_blk(tail(slow))
    sb = xa_air_h2l_emit_fresh("i64", "l.tc.load", [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], tail(join))
    s0 = xa_air_h2l_guard("l.ne", [[sym("var"), head(sb)], [sym("imm-i"), 2]], fail, src, tail(sb))
    s1 = xa_air_h2l_emit_subtag_guard(v, (248 if al_truthy(u8) else 136), fail, src, s0)
    vw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [v], s1)
    obj = xa_air_h2l_emit_fresh("i64", "l.sub", [[sym("var"), head(vw)], [sym("imm-i"), 5]], tail(vw))
    owner = xa_air_h2l_emit_fresh("i64", "call.rt", [[sym("imm-sym"), "rt_w1d_in_nursery"], [sym("var"), head(obj)]], tail(obj))
    s3 = xa_air_h2l_guard("l.ne", [[sym("var"), head(owner)], [sym("imm-i"), 0]], fail, src, tail(owner))
    s4 = xa_air_h2l_emit_fix_guard(idx, fail, src, s3)
    iw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx], s4)
    i = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(iw)], [sym("imm-i"), 3]], tail(iw))
    lenr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], v, [sym("imm-i"), 3]], tail(i))
    s5 = xa_air_h2l_guard("l.ult", [[sym("var"), head(i)], [sym("var"), head(lenr)]], fail, src, tail(lenr))
    s6 = xa_air_h2l_emit_fix_guard(x, fail, src, s5)
    xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x], s6)
    raw = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(xw)], [sym("imm-i"), 3]], tail(xw))
    lane = (
        (
            lambda ok:
                xa_air_h2l_emit_fresh("i8", "l.trunc", [[sym("imm-type"), "i8"], [sym("var"), head(raw)]], ok)
        )(xa_air_h2l_guard("l.ule", [[sym("var"), head(raw)], [sym("imm-i"), 255]], fail, src, tail(raw)))
        if al_truthy(u8)
        else raw
    )
    s7 = xa_air_h2l_emit_facts(None, "l.storex", [
        [sym("imm-type"), ty],
        v,
        [sym("var"), head(i)],
        [sym("imm-i"), (1 if al_truthy(u8) else 8)],
        [sym("imm-i"), 11],
        [sym("var"), head(lane)]
    ], None, None, tail(lane))
    s8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), [xa_air_v_op_arg1(v)], src), s7)
    s9 = xa_air_h2l_open_blk(fail, None, ["cold"], s8)
    ret = xa_air_h2l_emit_fresh("val", "call.rt", args, s9)
    s10 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), [head(ret)], src), tail(ret))
    return xa_air_h2l_open_blk(head(join), [[dst, "val", None]], None, s10)

# Inline certified affine `strbuf-push-byte!` updates for nursery-resident builders with spare capacity.
# Old-space, full, sandboxed, and ill-typed calls branch to the cold `rt_fbip_strbuf_push_byte` slow path.
# local
def xa_air_h2l_emit_strbuf_push_byte(args, kf, dst, st):
    sb_op = nth(1, args)
    b_op = nth(2, args)
    src = xa_air_h2l_st_src(st)
    slow = xa_air_h2l_fresh_blk(st)
    fail = head(slow)
    join = xa_air_h2l_fresh_blk(tail(slow))
    sbm = xa_air_h2l_emit_fresh("i64", "l.tc.load", [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], tail(join))
    s0 = xa_air_h2l_guard("l.ne", [[sym("var"), head(sbm)], [sym("imm-i"), 2]], fail, src, tail(sbm))
    s1 = xa_air_h2l_emit_subtag_guard(sb_op, 208, fail, src, s0)
    s2 = (s1 if al_truthy(kf) else xa_air_h2l_emit_fix_guard(b_op, fail, src, s1))
    vw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [sb_op], s2)
    obj = xa_air_h2l_emit_fresh("i64", "l.sub", [[sym("var"), head(vw)], [sym("imm-i"), 5]], tail(vw))
    owner = xa_air_h2l_emit_fresh("i64", "call.rt", [[sym("imm-sym"), "rt_w1d_in_nursery"], [sym("var"), head(obj)]], tail(obj))
    s3 = xa_air_h2l_guard("l.ne", [[sym("var"), head(owner)], [sym("imm-i"), 0]], fail, src, tail(owner))
    nr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], sb_op, [sym("imm-i"), 3]], s3)
    capr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], sb_op, [sym("imm-i"), 11]], tail(nr))
    s4 = xa_air_h2l_guard("l.ult", [[sym("var"), head(nr)], [sym("var"), head(capr)]], fail, src, tail(capr))
    bw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [b_op], s4)
    raw = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(bw)], [sym("imm-i"), 3]], tail(bw))
    b8 = xa_air_h2l_emit_fresh("i8", "l.trunc", [[sym("imm-type"), "i8"], [sym("var"), head(raw)]], tail(raw))
    s5 = xa_air_h2l_emit_facts(None, "l.storex", [
        [sym("imm-type"), "i8"],
        sb_op,
        [sym("var"), head(nr)],
        [sym("imm-i"), 1],
        [sym("imm-i"), 19],
        [sym("var"), head(b8)]
    ], None, None, tail(b8))
    n1 = xa_air_h2l_emit_fresh("i64", "l.add", [[sym("var"), head(nr)], [sym("imm-i"), 1]], s5)
    s6 = xa_air_h2l_emit_facts(None, "l.store", [[sym("imm-type"), "i64"], sb_op, [sym("imm-i"), 3], [sym("var"), head(n1)]], None, None, tail(n1))
    s7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), [xa_air_v_op_arg1(sb_op)], src), s6)
    s8 = xa_air_h2l_open_blk(fail, None, ["cold"], s7)
    ret = xa_air_h2l_emit_fresh("val", "call.rt", args, s8)
    s9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), [head(ret)], src), tail(ret))
    return xa_air_h2l_open_blk(head(join), [[dst, "val", None]], None, s9)

# Lower a length read whose exact value a dominating fact proved (a `len == N` guard edge, or an
# `h.vec.new` of `N` elements) as that fixnum constant: no header load at all. Alien vectors never change
# length, so the fact holds for every later read of the same value.
def xa_air_h2l_emit_const_len(nlen, dst, st):
    return xa_air_h2l_emit_dst(dst, "val", "h.const", [[sym("imm-i"), nlen]], None, st)

# Lower the length of a typed vector or map (`rt_b_len` on a known one, `rt_b_i64_vec_len`, `rt_b_f64_vec_len`) inline
# as the element count at +3, the runtime's own formula. Unless `known`, the tag-5/subtag-`sub` check comes first and a
# mismatch calls `rtn` (cold) for its result or error.
def xa_air_h2l_emit_tvec_len(x_op, sub, known, rtn, dst, st):
    if al_truthy(known):
        lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), 3]], st)
        shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3]], tail(lr))
        return xa_air_h2l_emit_dst(dst, "val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", True]], tail(shr))
    else:
        src = xa_air_h2l_st_src(st)
        brs = xa_air_h2l_fresh_blk(st)
        sblk = head(brs)
        brj = xa_air_h2l_fresh_blk(tail(brs))
        jblk = head(brj)
        st1 = xa_air_h2l_emit_subtag_guard(x_op, sub, sblk, src, tail(brj))
        lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), 3]], st1)
        shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3]], tail(lr))
        fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", True]], tail(shr))
        st2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
        st3 = xa_air_h2l_open_blk(sblk, None, ["cold"], st2)
        svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rtn], x_op], st3)
        st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st4)

# Lower an element read of an `f64-vec` (`ek` 'f64) or `i64-vec` ('i64) inline: fixnum index, unsigned bounds check
# against the count at +3, raw element load at +11 (the runtime routines' fast path). Every other case calls `rtn`
# (cold): an unproven kind (`known` nil) failing the subtag check, a negative or out-of-range index, and an i64 element
# outside the fixnum range. An f64 element joins unboxed into `f64-unbox-map`, boxed unless the box is elided.
# `inb` (a constant index the vector-shape pass proved below a dominating exact or minimum length, see
# `xa-air-h2l-vs-inb-p`) drops the bounds check entirely; with a proven kind and an f64 element that leaves a
# single raw load with no cold path at all.
def xa_air_h2l_emit_tvec_ref(ek, rtn, x_op, i_op, known, const_k, known_fix, inb, dst, facts, attrs, st):
    if (al_truthy(inb) and al_truthy(known) and (not (const_k is None)) and al_eq(ek, sym("f64"))):
        er = xa_air_h2l_emit_fresh("f64", "l.load", [[sym("imm-type"), "f64"], x_op, [sym("imm-i"), (11 + (8 * const_k))]], st)
        return tail(xa_air_h2l_box_f64_to(head(er), dst, facts, attrs, tail(er)))
    else:
        return xa_air_h2l_emit_tvec_ref_chk(ek, rtn, x_op, i_op, known, const_k, known_fix, inb, dst, facts, attrs, st)

# Emit the checked form of a typed element read (see `xa-air-h2l-emit-tvec-ref`), skipping only the bounds
# comparison when `inb` proves the constant index is inside the vector's length.
def xa_air_h2l_emit_tvec_ref_chk(ek, rtn, x_op, i_op, known, const_k, known_fix, inb, dst, facts, attrs, st):
    src = xa_air_h2l_st_src(st)
    brs = xa_air_h2l_fresh_blk(st)
    sblk = head(brs)
    brj = xa_air_h2l_fresh_blk(tail(brs))
    jblk = head(brj)
    st1 = (
        tail(brj)
        if al_truthy(known)
        else xa_air_h2l_emit_subtag_guard(x_op, (56 if al_eq(ek, sym("f64")) else 136), sblk, src, tail(brj))
    )
    st2 = (
        st1
        if ((not (const_k is None)) or al_truthy(known_fix))
        else xa_air_h2l_emit_fix_guard(i_op, sblk, src, st1)
    )
    uir = (
        cons([sym("imm-i"), const_k], st2)
        if (not (const_k is None))
        else (
            lambda wir:
                (
                    lambda sr:
                        cons([sym("var"), head(sr)], tail(sr))
                )(xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3]], tail(wir)))
        )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [i_op], st2))
    )
    ui_op = head(uir)
    bce = (al_bool((not (const_k is None))) if al_truthy(inb) else None)
    st3 = (
        tail(uir)
        if al_truthy(bce)
        else (
            lambda lr:
                (
                    lambda bndr:
                        (
                            lambda brf:
                                (
                                    lambda __th_1:
                                        (
                                            lambda __th_2:
                                                xa_air_h2l_open_blk(head(brf), None, None, __th_2)
                                        )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), head(brf), None, sblk, None, src), __th_1))
                                )(tail(brf))
                        )(xa_air_h2l_fresh_blk(tail(bndr)))
                )(xa_air_h2l_emit_fresh("b1", "l.ult", [ui_op, [sym("var"), head(lr)]], tail(lr)))
        )(xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), 3]], tail(uir)))
    )
    ety = ("f64" if al_eq(ek, sym("f64")) else "i64")
    er = (
        xa_air_h2l_emit_fresh(ety, "l.load", [[sym("imm-type"), ety], x_op, [sym("imm-i"), (11 + (8 * const_k))]], st3)
        if (not (const_k is None))
        else xa_air_h2l_emit_fresh(ety, "l.loadx", [[sym("imm-type"), ety], x_op, ui_op, [sym("imm-i"), 8], [sym("imm-i"), 11]], st3)
    )
    if al_eq(ek, sym("f64")):
        st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(er)], src), tail(er))
        st5 = xa_air_h2l_open_blk(sblk, None, ["cold"], st4)
        svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rtn], x_op, i_op], st5)
        uvr = xa_air_h2l_emit_fresh("f64", "call.rt", [[sym("imm-sym"), "rt_f64_unbox"], [sym("var"), head(svr)]], tail(svr))
        st6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(uvr)], src), tail(uvr))
        fvr = xa_air_h2l_fresh_val(st6)
        st7 = xa_air_h2l_open_blk(jblk, [[head(fvr), "f64", None]], None, tail(fvr))
        return tail(xa_air_h2l_box_f64_to(head(fvr), dst, facts, attrs, st7))
    else:
        sxr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(er)], [sym("imm-i"), 3]], tail(er))
        bxr = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(sxr)], [sym("imm-i"), 3]], tail(sxr))
        okr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(bxr)], [sym("var"), head(er)]], tail(bxr))
        bro = xa_air_h2l_fresh_blk(tail(okr))
        st4 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_air_h2l_open_blk(head(bro), None, None, __th_2)
                )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(okr), head(bro), None, sblk, None, src), __th_1))
        )(tail(bro))
        fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(sxr)]], [["tag0", True]], st4)
        st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
        st6 = xa_air_h2l_open_blk(sblk, None, ["cold"], st5)
        svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rtn], x_op, i_op], st6)
        st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st7)

# True when argument `j` of an instruction is known to have `kind`: its `kJ` attribute value `ak`, or the kind map
# entry of the operand before or after substitution.
def xa_air_h2l_arg_kind_p(j, ak, orig_args, args, kmap, kind):
    return (
        True
        if al_equal(ak, kind)
        else al_or(
            (
                xa_air_h2l_op_is_kind_p(nth(j, orig_args), kmap, kind)
                if (j < xa_list_len(orig_args))
                else None
            ),
            lambda: (xa_air_h2l_op_is_kind_p(nth(j, args), kmap, kind) if (j < xa_list_len(args)) else None)
        )
    )

# Typed element read lowered by `xa-air-h2l-emit-tvec-ref`: 'f64 or 'i64 for an explicit `f64-vec-ref`/`i64-vec-ref`
# or an `at` on a vector known to be an `f64-vec`/`i64-vec`, else nil. The f64 box-elision scan uses it too, so the
# reads it lets join unboxed are exactly the ones lowered that way.
def xa_air_h2l_tvec_ref_kind(cname, args, orig_args, dsts, attrs, kmap, valtbl):
    if (not ((al_equal(cname, "rt_b_at") or
            al_equal(cname, "rt_b_f64_vec_ref") or
            al_equal(cname, "rt_b_i64_vec_ref")) and
        al_num_eq(xa_list_len(args), 3) and
        pairp(dsts) and
        (tail(dsts) is None) and
        (not (nth(0, head(dsts)) is None)) and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
        al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
        al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val"))):
        return None
    elif al_equal(cname, "rt_b_f64_vec_ref"):
        return sym("f64")
    elif al_equal(cname, "rt_b_i64_vec_ref"):
        return sym("i64")
    else:
        ak1h = xa_air_v_get_attr(attrs, "k1")
        ak1 = (None if (ak1h is None) else tail(ak1h))
        if al_truthy(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "f64-vec")):
            return sym("f64")
        elif al_truthy(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "i64-vec")):
            return sym("i64")
        else:
            return None

# Header subtag of a typed vector or map kind whose length `rt_b_len` reads at +3, else nil.
def xa_air_h2l_tlen_subtag(k):
    if al_equal(k, "i64-vec"):
        return 136
    elif al_equal(k, "f64-vec"):
        return 56
    elif al_equal(k, "f32-vec"):
        return 88
    elif al_equal(k, "i32-vec"):
        return 184
    elif al_equal(k, "u8-vec"):
        return 248
    elif al_equal(k, "map"):
        return 168
    else:
        return None

# Proven typed vector or map kind (`xa-air-h2l-tlen-subtag`) of argument `j`, else nil.
def xa_air_h2l_arg_tlen_kind(j, ak, orig_args, args, kmap):
    oa = (nth(j, orig_args) if (j < xa_list_len(orig_args)) else None)
    a = (nth(j, args) if (j < xa_list_len(args)) else None)
    ko = (
        xa_sb_get_val(xa_air_v_op_arg1(oa), kmap)
        if ((not (oa is None)) and al_eq(xa_air_v_op_tag(oa), sym("var")))
        else None
    )
    ka = (
        xa_sb_get_val(xa_air_v_op_arg1(a), kmap)
        if ((not (a is None)) and al_eq(xa_air_v_op_tag(a), sym("var")))
        else None
    )
    if (not (xa_air_h2l_tlen_subtag(ak) is None)):
        return ak
    elif (not (xa_air_h2l_tlen_subtag(ko) is None)):
        return ko
    elif (not (xa_air_h2l_tlen_subtag(ka) is None)):
        return ka
    else:
        return None

# Lower `(nth k lst)` for a constant 0 <= k <= 3 inline: k pair-guarded cdr steps then a pair-guarded car, any
# non-pair yielding nil, exactly rt_b_nth's walk for a non-negative fixnum index; no allocation or call.
def xa_air_h2l_emit_nth(k, lst_op, dst, st):
    src = xa_air_h2l_st_src(st)
    brn = xa_air_h2l_fresh_blk(st)
    nblk = head(brn)
    brj = xa_air_h2l_fresh_blk(tail(brn))
    jblk = head(brj)
    r = xa_air_h2l_nth_steps(k, lst_op, nblk, src, tail(brj))
    lr = xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], head(r), [sym("imm-i"), 7]], tail(r))
    st1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(lr)], src), tail(lr))
    st2 = xa_air_h2l_open_blk(nblk, None, None, st1)
    rnr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-nil")]], st2)
    __th_1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(rnr)], src), tail(rnr))
    return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, __th_1)

# Emit the pair guard on `cur-op` (a non-pair jumps to `nblk`) and, while `k` > 0, a cdr step; returns the operand
# known to be a pair, with the state positioned after its guard.
def xa_air_h2l_nth_steps(k, cur_op, nblk, src, st):
    wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [cur_op], st)
    tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
    ipr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 1]], tail(tgr))
    brp = xa_air_h2l_fresh_blk(tail(ipr))
    st1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(head(brp), None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ipr), head(brp), None, nblk, None, src), __th_1))
    )(tail(brp))
    if al_num_eq(k, 0):
        return cons(cur_op, st1)
    else:
        dr = xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], cur_op, [sym("imm-i"), 15]], st1)
        return xa_air_h2l_nth_steps(al_wrap((k - 1)), [sym("var"), head(dr)], nblk, src, tail(dr))

# Inline vec.new / vec.len / vec.ref / str.len / str.byte
# Emit sequential `l.store` instructions writing vector element operands at byte offsets `16 + 8*i`.
def xa_air_h2l_store_vec_elems(p, elems, idx, st):
    if (elems is None):
        return st
    else:
        st1 = xa_air_h2l_emit(None, "l.store", [
            [sym("imm-type"), "val"],
            [sym("var"), p],
            [sym("imm-i"), al_wrap((16 + al_wrap((idx * 8))))],
            head(elems)
        ], None, st)
        return xa_air_h2l_store_vec_elems(p, tail(elems), al_wrap((idx + 1)), st1)

# Lower small `h.vec.new` (<= 12 elems) inline via `l.alloc` (subtag 104), length store at offset 8,
# element stores, and tag 5.
def xa_air_h2l_emit_vec_new(args, dst, facts, attrs, st):
    n = xa_list_len(args)
    totb = al_wrap((16 + al_wrap((n * 8))))
    hdr = al_wrap((al_wrap((totb * 256)) + 104))
    pr = xa_air_h2l_emit_fresh("ptr", "l.alloc", [[sym("imm-i"), totb], [sym("imm-i"), hdr]], st)
    p = head(pr)
    __th_1 = xa_air_h2l_emit(None, "l.store", [[sym("imm-type"), "i64"], [sym("var"), p], [sym("imm-i"), 8], [sym("imm-i"), n]], None, tail(pr))
    __th_2 = xa_air_h2l_store_vec_elems(p, args, 0, __th_1)
    return xa_air_h2l_emit_facts([[dst, "val"]], "l.tag", [[sym("var"), p], [sym("imm-i"), 5]], facts, attrs, __th_2)

# Lower `rt_b_numberp` inline as `(tag == 0 || tag == 6)` (fixnum or bigint, excluding f64) into a
# boolean `val` via `l.select` so AIR-L jump-threading eliminates the select in branch positions.
def xa_air_h2l_emit_numberp(x_op, dst, st):
    src = xa_air_h2l_st_src(st)
    wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], st)
    tr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
    tg = head(tr)
    f0r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), tg], [sym("imm-i"), 0]], tail(tr))
    is0 = head(f0r)
    br6 = xa_air_h2l_fresh_blk(tail(f0r))
    b6 = head(br6)
    brj = xa_air_h2l_fresh_blk(tail(br6))
    jblk = head(brj)
    st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(is0, jblk, [is0], b6, None, src), tail(brj))
    st2 = xa_air_h2l_open_blk(b6, None, None, st1)
    f6r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), tg], [sym("imm-i"), 6]], st2)
    st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(f6r)], src), tail(f6r))
    vr = xa_air_h2l_fresh_val(st3)
    rv = head(vr)
    st4 = xa_air_h2l_open_blk(jblk, [[rv, "b1", None]], None, tail(vr))
    tvr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-t")]], st4)
    nvr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-nil")]], tail(tvr))
    return xa_air_h2l_emit_dst(dst, "val", "l.select", [[sym("var"), rv], [sym("var"), head(tvr)], [sym("var"), head(nvr)]], None, tail(nvr))

# Lower `h.vec.len` inline for known `h.vec.new` (direct load), known `vec` (subtag 104 vs raw-struct
# 120/152 with zero runtime fallback), or general values falling back to `rt_b_vec_len`.
def xa_air_h2l_emit_vec_len(v_op, dst, known_vec_new, known_vec, st):
    if al_truthy(known_vec_new):
        lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], v_op, [sym("imm-i"), 3]], st)
        shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3]], tail(lr))
        return xa_air_h2l_emit_dst(dst, "val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", True]], tail(shr))
    elif al_truthy(known_vec):
        src = xa_air_h2l_st_src(st)
        hr = xa_air_h2l_vs_hdr(v_op, st)
        isr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(hr)], [sym("imm-i"), 104]], tail(hr))
        brf = xa_air_h2l_fresh_blk(tail(isr))
        fblk = head(brf)
        brrb = xa_air_h2l_fresh_blk(tail(brf))
        rblk = head(brrb)
        brj = xa_air_h2l_fresh_blk(tail(brrb))
        jblk = head(brj)
        st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), fblk, None, rblk, None, src), tail(brj))
        st2 = xa_air_h2l_open_blk(fblk, None, None, st1)
        lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], v_op, [sym("imm-i"), 3]], st2)
        shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3]], tail(lr))
        fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", True]], tail(shr))
        st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
        st4 = xa_air_h2l_open_blk(rblk, None, ["cold"], st3)
        hdrr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], v_op, [sym("imm-i"), -5]], st4)
        szr = xa_air_h2l_emit_fresh("i64", "l.shr", [[sym("var"), head(hdrr)], [sym("imm-i"), 8]], tail(hdrr))
        sub8 = xa_air_h2l_emit_fresh("i64", "l.sub", [[sym("var"), head(szr)], [sym("imm-i"), 8]], tail(szr))
        fwr0 = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(sub8)]], [["tag0", True]], tail(sub8))
        st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr0)], src), tail(fwr0))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st5)
    else:
        src = xa_air_h2l_st_src(st)
        wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [v_op], st)
        tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
        i5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 5]], tail(tgr))
        brh = xa_air_h2l_fresh_blk(tail(i5r))
        hblk = head(brh)
        brr = xa_air_h2l_fresh_blk(tail(brh))
        rcblk = head(brr)
        brr2 = xa_air_h2l_fresh_blk(tail(brr))
        rc2blk = head(brr2)
        brrb = xa_air_h2l_fresh_blk(tail(brr2))
        rblk = head(brrb)
        brf = xa_air_h2l_fresh_blk(tail(brrb))
        fblk = head(brf)
        brs = xa_air_h2l_fresh_blk(tail(brf))
        sblk = head(brs)
        brj = xa_air_h2l_fresh_blk(tail(brs))
        jblk = head(brj)
        st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i5r), hblk, None, sblk, None, src), tail(brj))
        st2 = xa_air_h2l_open_blk(hblk, None, None, st1)
        hdrr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], v_op, [sym("imm-i"), -5]], st2)
        subr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248]], tail(hdrr))
        isr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104]], tail(subr))
        st2a = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), fblk, None, rcblk, None, src), tail(isr))
        st2b = xa_air_h2l_open_blk(rcblk, None, None, st2a)
        i120r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 120]], st2b)
        st2b2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i120r), rblk, None, rc2blk, None, src), tail(i120r))
        st2b3 = xa_air_h2l_open_blk(rc2blk, None, None, st2b2)
        i152r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 152]], st2b3)
        st2c = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i152r), rblk, None, sblk, None, src), tail(i152r))
        st2d = xa_air_h2l_open_blk(rblk, None, None, st2c)
        szr = xa_air_h2l_emit_fresh("i64", "l.shr", [[sym("var"), head(hdrr)], [sym("imm-i"), 8]], st2d)
        sub8 = xa_air_h2l_emit_fresh("i64", "l.sub", [[sym("var"), head(szr)], [sym("imm-i"), 8]], tail(szr))
        fwr0 = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(sub8)]], [["tag0", True]], tail(sub8))
        st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr0)], src), tail(fwr0))
        st4 = xa_air_h2l_open_blk(fblk, None, None, st3)
        lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], v_op, [sym("imm-i"), 3]], st4)
        shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3]], tail(lr))
        fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", True]], tail(shr))
        st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
        st6 = xa_air_h2l_open_blk(sblk, None, ["cold"], st5)
        svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_vec_len"], v_op], st6)
        st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st7)

# Re-box an unboxed `i64` index operand as a tagged fixnum `val` for slow-path runtime calls, clamping
# overflowing indices out of bounds.
def xa_air_h2l_box_i64_idx(idx_op, st):
    if al_eq(xa_air_v_op_tag(idx_op), sym("imm-i")):
        n = xa_air_v_op_arg1(idx_op)
        sn = (
            n
            if (numberp(n) and (not f64p(n)) and al_truthy(xa_air_l_fixnum_fits(n)))
            else 1152921504606846975
        )
        cr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-i"), sn]], st)
        return cons([sym("var"), head(cr)], tail(cr))
    else:
        shvr = xa_air_h2l_fresh_val(st)
        ovvr = xa_air_h2l_fresh_val(tail(shvr))
        st1 = xa_air_h2l_emit([[head(shvr), "i64"], [head(ovvr), "b1"]], "l.mul.ovf", [idx_op, [sym("imm-i"), 8]], None, tail(ovvr))
        selr = xa_air_h2l_emit_fresh("i64", "l.select", [[sym("var"), head(ovvr)], [sym("imm-i"), 9223372036854775800], [sym("var"), head(shvr)]], st1)
        fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(selr)]], [["tag0", True]], tail(selr))
        return cons([sym("var"), head(fwr)], tail(fwr))

# Lower `h.vec.ref` into inline tag/subtag/bounds checks and `l.load`/`l.loadx` (emitting a single `l.load`
# with zero extra blocks when known plain subtag-104 vec + proven in-bounds constant index, skipping tag-5
# checks when `known-vec`, trapping `bounds` directly for known-nonneg constant OOB, and omitting cold
# `rt_b_vec_ref` when unreachable).
def xa_air_h2l_emit_vec_ref(v_op, idx_op, is_i64_idx, known_fix_idx, known_vec_new, known_vec, const_k, dst, st):
    inb = (xa_air_h2l_vs_inb_p(dst, st) if (not (const_k is None)) else None)
    if (al_truthy(known_vec_new) and al_truthy(inb)):
        return xa_air_h2l_emit_dst(dst, "val", "l.load", [[sym("imm-type"), "val"], v_op, [sym("imm-i"), (11 + (8 * const_k))]], None, st)
    else:
        src = xa_air_h2l_st_src(st)
        has_const_k = al_bool((not (const_k is None)))
        idx_known = (
            is_i64_idx
            if al_truthy(is_i64_idx)
            else (known_fix_idx if al_truthy(known_fix_idx) else has_const_k)
        )
        no_sblk = al_or(
            (has_const_k if al_truthy(known_vec_new) else None),
            lambda: (
                (al_bool(al_num_eq(const_k, 0)) if al_truthy(has_const_k) else None)
                if al_truthy(known_vec)
                else None
            )
        )
        brf = xa_air_h2l_fresh_blk(st)
        fblk = head(brf)
        brs = (cons(None, tail(brf)) if al_truthy(no_sblk) else xa_air_h2l_fresh_blk(tail(brf)))
        sblk = head(brs)
        brj = xa_air_h2l_fresh_blk(tail(brs))
        jblk = head(brj)
        st1 = tail(brj)
        st4 = ((
            st1
            if al_truthy(idx_known)
            else (
                lambda brl:
                    (
                        lambda lblk:
                            (
                                lambda wir:
                                    (
                                        lambda itr:
                                            (
                                                lambda ifr:
                                                    (
                                                        lambda s0:
                                                            xa_air_h2l_open_blk(lblk, None, None, s0)
                                                    )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr)))
                                            )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0]], tail(itr)))
                                    )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7]], tail(wir)))
                            )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx_op], tail(brl)))
                    )(head(brl))
            )(xa_air_h2l_fresh_blk(st1))
        ) if al_truthy(known_vec_new) else ((
            lambda brl:
                (
                    lambda lblk:
                        (
                            lambda hr:
                                (
                                    lambda isr:
                                        (
                                            lambda s2:
                                                xa_air_h2l_open_blk(lblk, None, None, s2)
                                        )(((
                                                lambda br0:
                                                    (
                                                        lambda r0blk:
                                                            (
                                                                lambda s2a:
                                                                    (
                                                                        lambda s2d:
                                                                            (
                                                                                lambda er0:
                                                                                    xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(er0)], src), tail(er0))
                                                                            )(xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], v_op, [sym("imm-i"), 3]], s2d))
                                                                    )(xa_air_h2l_open_blk(r0blk, None, ["cold"], s2a))
                                                            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), lblk, None, r0blk, None, src), tail(br0)))
                                                    )(head(br0))
                                            )(xa_air_h2l_fresh_blk(tail(isr))) if (al_truthy(has_const_k) and al_num_eq(const_k, 0)) else (xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), lblk, None, sblk, None, src), tail(isr)) if al_truthy(idx_known) else (
                                                lambda brix:
                                                    (
                                                        lambda ixblk:
                                                            (
                                                                lambda s2a:
                                                                    (
                                                                        lambda s2b:
                                                                            (
                                                                                lambda wir:
                                                                                    (
                                                                                        lambda itr:
                                                                                            (
                                                                                                lambda ifr:
                                                                                                    xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr))
                                                                                            )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0]], tail(itr)))
                                                                                    )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7]], tail(wir)))
                                                                            )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx_op], s2b))
                                                                    )(xa_air_h2l_open_blk(ixblk, None, None, s2a))
                                                            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), ixblk, None, sblk, None, src), tail(brix)))
                                                    )(head(brix))
                                            )(xa_air_h2l_fresh_blk(tail(isr))))))
                                )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(hr)], [sym("imm-i"), 104]], tail(hr)))
                        )(xa_air_h2l_vs_hdr(v_op, tail(brl)))
                )(head(brl))
        )(xa_air_h2l_fresh_blk(st1)) if al_truthy(known_vec) else (
            lambda wr:
                (
                    lambda tgr:
                        (
                            lambda i5r:
                                (
                                    lambda brh:
                                        (
                                            lambda hblk:
                                                (
                                                    lambda brl:
                                                        (
                                                            lambda lblk:
                                                                (
                                                                    lambda s0:
                                                                        (
                                                                            lambda s1:
                                                                                (
                                                                                    lambda hdrr:
                                                                                        (
                                                                                            lambda subr:
                                                                                                (
                                                                                                    lambda isr:
                                                                                                        (
                                                                                                            lambda s2:
                                                                                                                xa_air_h2l_open_blk(lblk, None, None, s2)
                                                                                                        )(((
                                                                                                                lambda brr:
                                                                                                                    (
                                                                                                                        lambda rchk_blk:
                                                                                                                            (
                                                                                                                                lambda brr2:
                                                                                                                                    (
                                                                                                                                        lambda rchk2_blk:
                                                                                                                                            (
                                                                                                                                                lambda br0:
                                                                                                                                                    (
                                                                                                                                                        lambda r0blk:
                                                                                                                                                            (
                                                                                                                                                                lambda s2a:
                                                                                                                                                                    (
                                                                                                                                                                        lambda s2b:
                                                                                                                                                                            (
                                                                                                                                                                                lambda i120r:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda s2b2:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda s2b3:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda i152r:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda s2c:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda s2d:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda er0:
                                                                                                                                                                                                                                    xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(er0)], src), tail(er0))
                                                                                                                                                                                                                            )(xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], v_op, [sym("imm-i"), 3]], s2d))
                                                                                                                                                                                                                    )(xa_air_h2l_open_blk(r0blk, None, None, s2c))
                                                                                                                                                                                                            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i152r), r0blk, None, sblk, None, src), tail(i152r)))
                                                                                                                                                                                                    )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 152]], s2b3))
                                                                                                                                                                                            )(xa_air_h2l_open_blk(rchk2_blk, None, None, s2b2))
                                                                                                                                                                                    )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i120r), r0blk, None, rchk2_blk, None, src), tail(i120r)))
                                                                                                                                                                            )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 120]], s2b))
                                                                                                                                                                    )(xa_air_h2l_open_blk(rchk_blk, None, None, s2a))
                                                                                                                                                            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), lblk, None, rchk_blk, None, src), tail(br0)))
                                                                                                                                                    )(head(br0))
                                                                                                                                            )(xa_air_h2l_fresh_blk(tail(brr2)))
                                                                                                                                    )(head(brr2))
                                                                                                                            )(xa_air_h2l_fresh_blk(tail(brr)))
                                                                                                                    )(head(brr))
                                                                                                            )(xa_air_h2l_fresh_blk(tail(isr))) if (al_truthy(has_const_k) and al_num_eq(const_k, 0)) else (xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), lblk, None, sblk, None, src), tail(isr)) if al_truthy(idx_known) else (
                                                                                                                lambda brix:
                                                                                                                    (
                                                                                                                        lambda ixblk:
                                                                                                                            (
                                                                                                                                lambda s2a:
                                                                                                                                    (
                                                                                                                                        lambda s2b:
                                                                                                                                            (
                                                                                                                                                lambda wir:
                                                                                                                                                    (
                                                                                                                                                        lambda itr:
                                                                                                                                                            (
                                                                                                                                                                lambda ifr:
                                                                                                                                                                    xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr))
                                                                                                                                                            )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0]], tail(itr)))
                                                                                                                                                    )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7]], tail(wir)))
                                                                                                                                            )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx_op], s2b))
                                                                                                                                    )(xa_air_h2l_open_blk(ixblk, None, None, s2a))
                                                                                                                            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), ixblk, None, sblk, None, src), tail(brix)))
                                                                                                                    )(head(brix))
                                                                                                            )(xa_air_h2l_fresh_blk(tail(isr))))))
                                                                                                )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104]], tail(subr)))
                                                                                        )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248]], tail(hdrr)))
                                                                                )(xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], v_op, [sym("imm-i"), -5]], s1))
                                                                        )(xa_air_h2l_open_blk(hblk, None, None, s0))
                                                                )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i5r), hblk, None, sblk, None, src), tail(brl)))
                                                        )(head(brl))
                                                )(xa_air_h2l_fresh_blk(tail(brh)))
                                        )(head(brh))
                                )(xa_air_h2l_fresh_blk(tail(i5r)))
                        )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 5]], tail(tgr)))
                )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr)))
        )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [v_op], st1))))
        uir = (cons([sym("imm-i"), const_k], st4) if al_truthy(has_const_k) else (cons(idx_op, st4) if al_truthy(is_i64_idx) else (
            lambda wir:
                (
                    lambda sr:
                        cons([sym("var"), head(sr)], tail(sr))
                )(xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3]], tail(wir)))
        )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx_op], st4))))
        ui_op = head(uir)
        st6 = (
            tail(uir)
            if al_truthy(inb)
            else (
                lambda lr:
                    (
                        lambda bndr:
                            (
                                lambda st5:
                                    xa_air_h2l_open_blk(fblk, None, None, st5)
                            )((
                                    (
                                        lambda brt:
                                            (
                                                lambda tblk:
                                                    (
                                                        lambda __th_1:
                                                            xa_air_h2l_finish_local_trap_blk("bounds", tblk, src, __th_1)
                                                    )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), fblk, None, tblk, None, src), tail(brt)))
                                            )(head(brt))
                                    )(xa_air_h2l_ensure_type_trap_blk("bounds", src, tail(bndr)))
                                    if al_truthy(has_const_k)
                                    else xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), fblk, None, sblk, None, src), tail(bndr))
                                ))
                    )(xa_air_h2l_emit_fresh("b1", "l.ult", [ui_op, [sym("var"), head(lr)]], tail(lr)))
            )(xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], v_op, [sym("imm-i"), 3]], tail(uir)))
        )
        er = (
            xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], v_op, [sym("imm-i"), (11 + (8 * const_k))]], st6)
            if al_truthy(has_const_k)
            else xa_air_h2l_emit_fresh("val", "l.loadx", [[sym("imm-type"), "val"], v_op, ui_op, [sym("imm-i"), 8], [sym("imm-i"), 11]], st6)
        )
        st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(er)], src), tail(er))
        st9 = (
            st7
            if al_truthy(no_sblk)
            else (
                lambda st8:
                    (
                        lambda boxr:
                            (
                                lambda svr:
                                    xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
                            )(xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_vec_ref"], v_op, head(boxr)], tail(boxr)))
                    )((xa_air_h2l_box_i64_idx(idx_op, st8) if al_truthy(is_i64_idx) else cons(idx_op, st8)))
            )(xa_air_h2l_open_blk(sblk, None, ["cold"], st7))
        )
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st9)

# Lower `h.str.len` into a direct offset-6 length load shifted to fixnum when known-string, or tag-2
# check with cold `rt_b_string_length` fallback.
def xa_air_h2l_emit_str_len(s_op, dst, known_str, st):
    if al_truthy(known_str):
        lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], s_op, [sym("imm-i"), 6]], st)
        shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3]], tail(lr))
        return xa_air_h2l_emit_dst(dst, "val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", True]], tail(shr))
    else:
        src = xa_air_h2l_st_src(st)
        wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [s_op], st)
        tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
        i2r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 2]], tail(tgr))
        brf = xa_air_h2l_fresh_blk(tail(i2r))
        fblk = head(brf)
        brs = xa_air_h2l_fresh_blk(tail(brf))
        sblk = head(brs)
        brj = xa_air_h2l_fresh_blk(tail(brs))
        jblk = head(brj)
        st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i2r), fblk, None, sblk, None, src), tail(brj))
        st2 = xa_air_h2l_open_blk(fblk, None, None, st1)
        lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], s_op, [sym("imm-i"), 6]], st2)
        shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3]], tail(lr))
        fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", True]], tail(shr))
        st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
        st4 = xa_air_h2l_open_blk(sblk, None, ["cold"], st3)
        svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_string_length"], s_op], st4)
        st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st5)

# Inline a checked byte read, preserving char-code-at as the cold fallback.
def xa_air_h2l_emit_str_byte(s_op, idx_op, is_i64_idx, known_str, known_fix_idx, const_k, dst, st):
    return xa_air_h2l_emit_str_word(s_op, idx_op, is_i64_idx, known_str, known_fix_idx, const_k, "i8", "rt_b_char_code_at", dst, st)

# Share tag and index guards between byte reads and unaligned little-endian u32 reads.
def xa_air_h2l_emit_str_word(s_op, idx_op, is_i64_idx, known_str, known_fix_idx, const_k, ty, rtn, dst, st):
    src = xa_air_h2l_st_src(st)
    has_const_k = al_bool((not (const_k is None)))
    idx_known = (
        is_i64_idx
        if al_truthy(is_i64_idx)
        else (known_fix_idx if al_truthy(known_fix_idx) else has_const_k)
    )
    brf = xa_air_h2l_fresh_blk(st)
    fblk = head(brf)
    brs = xa_air_h2l_fresh_blk(tail(brf))
    sblk = head(brs)
    brj = xa_air_h2l_fresh_blk(tail(brs))
    jblk = head(brj)
    st1 = tail(brj)
    st4 = (st1 if (al_truthy(known_str) and al_truthy(idx_known)) else ((
        lambda brl:
            (
                lambda lblk:
                    (
                        lambda wir:
                            (
                                lambda itr:
                                    (
                                        lambda ifr:
                                            (
                                                lambda s0:
                                                    xa_air_h2l_open_blk(lblk, None, None, s0)
                                            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr)))
                                    )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0]], tail(itr)))
                            )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7]], tail(wir)))
                    )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx_op], tail(brl)))
            )(head(brl))
    )(xa_air_h2l_fresh_blk(st1)) if al_truthy(known_str) else (
        lambda brl:
            (
                lambda lblk:
                    (
                        lambda wr:
                            (
                                lambda tgr:
                                    (
                                        lambda i2r:
                                            (
                                                lambda s0:
                                                    xa_air_h2l_open_blk(lblk, None, None, s0)
                                            )((
                                                    xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i2r), lblk, None, sblk, None, src), tail(i2r))
                                                    if al_truthy(idx_known)
                                                    else (
                                                        lambda brix:
                                                            (
                                                                lambda ixblk:
                                                                    (
                                                                        lambda s0a:
                                                                            (
                                                                                lambda s0b:
                                                                                    (
                                                                                        lambda wir:
                                                                                            (
                                                                                                lambda itr:
                                                                                                    (
                                                                                                        lambda ifr:
                                                                                                            xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr))
                                                                                                    )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0]], tail(itr)))
                                                                                            )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7]], tail(wir)))
                                                                                    )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx_op], s0b))
                                                                            )(xa_air_h2l_open_blk(ixblk, None, None, s0a))
                                                                    )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i2r), ixblk, None, sblk, None, src), tail(brix)))
                                                            )(head(brix))
                                                    )(xa_air_h2l_fresh_blk(tail(i2r)))
                                                ))
                                    )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 2]], tail(tgr)))
                            )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr)))
                    )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [s_op], tail(brl)))
            )(head(brl))
    )(xa_air_h2l_fresh_blk(st1))))
    uir = (cons([sym("imm-i"), const_k], st4) if al_truthy(has_const_k) else (cons(idx_op, st4) if al_truthy(is_i64_idx) else (
        lambda wir:
            (
                lambda sr:
                    cons([sym("var"), head(sr)], tail(sr))
            )(xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3]], tail(wir)))
    )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx_op], st4))))
    ui_op = head(uir)
    lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], s_op, [sym("imm-i"), 6]], tail(uir))
    bndr = (
        xa_air_h2l_emit_fresh("b1", "l.ult", [ui_op, [sym("var"), head(lr)]], tail(lr))
        if al_equal(ty, "i8")
        else (
            lambda first:
                (
                    lambda more:
                        (
                            lambda sb:
                                (
                                    lambda last:
                                        xa_air_h2l_emit_fresh("b1", "l.ult", [[sym("var"), head(last)], [sym("var"), head(lr)]], tail(last))
                                )(xa_air_h2l_emit_fresh("i64", "l.add", [ui_op, [sym("imm-i"), 3]], sb))
                        )((
                                lambda __th_1:
                                    (
                                        lambda __th_2:
                                            xa_air_h2l_open_blk(head(more), None, None, __th_2)
                                    )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(first), head(more), None, sblk, None, src), __th_1))
                            )(tail(more)))
                )(xa_air_h2l_fresh_blk(tail(first)))
        )(xa_air_h2l_emit_fresh("b1", "l.ult", [ui_op, [sym("var"), head(lr)]], tail(lr)))
    )
    st5 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), fblk, None, sblk, None, src), tail(bndr))
    st6 = xa_air_h2l_open_blk(fblk, None, None, st5)
    b8r = (
        xa_air_h2l_emit_fresh(ty, "l.load", [[sym("imm-type"), ty], s_op, [sym("imm-i"), (14 + const_k)]], st6)
        if al_truthy(has_const_k)
        else xa_air_h2l_emit_fresh(ty, "l.loadx", [[sym("imm-type"), ty], s_op, ui_op, [sym("imm-i"), 1], [sym("imm-i"), 14]], st6)
    )
    zr = xa_air_h2l_emit_fresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(b8r)]], tail(b8r))
    shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(zr)], [sym("imm-i"), 3]], tail(zr))
    fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", True]], tail(shr))
    st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
    st8 = xa_air_h2l_open_blk(sblk, None, ["cold"], st7)
    boxr = (xa_air_h2l_box_i64_idx(idx_op, st8) if al_truthy(is_i64_idx) else cons(idx_op, st8))
    svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rtn], s_op, head(boxr)], tail(boxr))
    st9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
    return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st9)

# Tagged bits of an `h.const` fixnum or nil operand, or nil: `equal` against such a value is word identity, since
# rt_equal_bool treats equal words as equal for these kinds and differing words (any tag) as unequal.
def xa_air_h2l_eqv_imm_bits(opnd, valtbl, blocks):
    if (not al_eq(xa_air_v_op_tag(opnd), sym("var"))):
        return None
    else:
        c = xa_air_h2l_const_fixnum(opnd, valtbl, blocks)
        if pairp(c):
            return (tail(c) * 8)
        else:
            ve = xa_air_v_val_entry(xa_air_v_op_arg1(opnd), valtbl)
            if ((ve is None) or
                (not al_equal(str(nth(5, ve)), "h.const")) or
                (not numberp(nth(3, ve))) or
                (not numberp(nth(4, ve))) or
                (nth(3, ve) < 0) or
                (nth(4, ve) < 0)):
                return None
            else:
                iargs = xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(xa_air_v_blk_at(blocks, nth(3, ve))), nth(4, ve)))
                if (pairp(iargs) and al_eq(xa_air_v_op_tag(head(iargs)), sym("imm-nil"))):
                    return 7
                else:
                    return None

# The payload of a short ASCII string constant operand (a var defined by `h.const` of string data kept in the
# data-kind map, see xa-air-h2l-build-data-kinds), or nil.
def xa_air_h2l_short_str_const(opnd, valtbl, blocks, dkmap):
    if (not al_eq(xa_air_v_op_tag(opnd), sym("var"))):
        return None
    else:
        ve = xa_air_v_val_entry(xa_air_v_op_arg1(opnd), valtbl)
        if ((ve is None) or
            (not al_equal(str(nth(5, ve)), "h.const")) or
            (not numberp(nth(3, ve))) or
            (not numberp(nth(4, ve))) or
            (nth(3, ve) < 0) or
            (nth(4, ve) < 0)):
            return None
        else:
            inst = xa_air_v_inst_at(xa_air_blk_insts(xa_air_v_blk_at(blocks, nth(3, ve))), nth(4, ve))
            iargs = xa_air_inst_args(inst)
            s = (
                xa_sb_get_val(("$s:" + str(xa_air_v_op_arg1(head(iargs)))), dkmap)
                if (pairp(iargs) and al_eq(xa_air_v_op_tag(head(iargs)), sym("imm-data")))
                else None
            )
            if (stringp(s) and al_truthy(xa_air_h2l_ascii_p(s, 0, al_len(s)))):
                return s
            else:
                return None

# True when every byte of `s` from index `i` is 7-bit ASCII.
def xa_air_h2l_ascii_p(s, i, n):
    if (i >= n):
        return True
    elif (al_at(s, i) >= 128):
        return None
    else:
        return xa_air_h2l_ascii_p(s, al_wrap((i + 1)), n)

# Little-endian word of the bytes of `s` from `off` (at most 8, fewer at the end; `mul` = 256^k); ASCII keeps it
# below 2^63.
def xa_air_h2l_str_word(s, off, k, n, mul, acc):
    if ((k >= 8) or (al_wrap((off + k)) >= n)):
        return acc
    else:
        return xa_air_h2l_str_word(s, off, al_wrap((k + 1)), n, (mul * 256), (acc + (al_at(s, al_wrap((off + k))) * mul)))

# Lower `(equal x "lit")` (short ASCII literal) inline as rt_equal_bool's string case: tag 2, equal length, equal data
# words (last one masked); each failing check passes its false condition to the join. No allocation or call.
def xa_air_h2l_emit_equal_str(x_op, s, dst, st):
    src = xa_air_h2l_st_src(st)
    brj = xa_air_h2l_fresh_blk(st)
    jblk = head(brj)
    wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], tail(brj))
    tr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
    cr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 2]], tail(tr))
    brl = xa_air_h2l_fresh_blk(tail(cr))
    st1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(head(brl), None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), head(brl), None, jblk, [head(cr)], src), __th_1))
    )(tail(brl))
    lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), 6]], st1)
    n = al_len(s)
    er = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(lr)], [sym("imm-i"), n]], tail(lr))
    st2 = xa_air_h2l_equal_str_words(x_op, s, 0, n, head(er), jblk, src, tail(er))
    return xa_air_h2l_open_blk(jblk, [[dst, "b1", None]], None, st2)

# Emit the word compares of xa-air-h2l-emit-equal-str from byte `off`; `cv` is the previous check's condition.
def xa_air_h2l_equal_str_words(x_op, s, off, n, cv, jblk, src, st):
    if (off >= n):
        return xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [cv], src), st)
    else:
        brw = xa_air_h2l_fresh_blk(st)
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_air_h2l_open_blk(head(brw), None, None, __th_2)
                )(xa_air_h2l_close_blk(xa_air_h2l_br_term(cv, head(brw), None, jblk, [cv], src), __th_1))
        )(tail(brw))
        rem = al_wrap((n - off))
        wr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), al_wrap((14 + off))]], st1)
        mr = (
            wr
            if (rem >= 8)
            else xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), al_wrap((al_wrap((1 << (al_wrap((8 * rem)) & 63))) - 1))]], tail(wr))
        )
        er = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(mr)], [sym("imm-i"), xa_air_h2l_str_word(s, off, 0, n, 1, 0)]], tail(mr))
        return xa_air_h2l_equal_str_words(x_op, s, al_wrap((off + 8)), n, head(er), jblk, src, tail(er))

# Lower `bytes-skip-ws` inline for token boundaries (byte at idx > 32 -> idx; one space then > 32 -> idx + 1).
# In sandbox mode 2 use the cold runtime call even at a token boundary; it accounts for fuel as well as scanning.
def xa_air_h2l_emit_skip_ws(s_op, i_op, known_str, known_fix, dst, st):
    src = xa_air_h2l_st_src(st)
    i_nm = xa_air_v_op_arg1(i_op)
    brs = xa_air_h2l_fresh_blk(st)
    sblk = head(brs)
    brj = xa_air_h2l_fresh_blk(tail(brs))
    jblk = head(brj)
    brf = xa_air_h2l_fresh_blk(tail(brj))
    fblk = head(brf)
    sbr = xa_air_h2l_emit_fresh("i64", "l.tc.load", [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], tail(brf))
    scr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(sbr)], [sym("imm-i"), 2]], tail(sbr))
    stf = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(fblk, None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(scr), sblk, None, fblk, None, src), __th_1))
    )(tail(scr))
    st1 = (
        stf
        if al_truthy(known_str)
        else (
            lambda brn:
                (
                    lambda wr:
                        (
                            lambda tr:
                                (
                                    lambda cr:
                                        (
                                            lambda __th_1:
                                                (
                                                    lambda __th_2:
                                                        xa_air_h2l_open_blk(head(brn), None, None, __th_2)
                                                )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), head(brn), None, sblk, None, src), __th_1))
                                        )(tail(cr))
                                )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 2]], tail(tr)))
                        )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr)))
                )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [s_op], tail(brn)))
        )(xa_air_h2l_fresh_blk(stf))
    )
    wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [i_op], st1)
    wi_op = [sym("var"), head(wir)]
    st2 = (
        tail(wir)
        if al_truthy(known_fix)
        else (
            lambda brn:
                (
                    lambda tr:
                        (
                            lambda cr:
                                (
                                    lambda __th_1:
                                        (
                                            lambda __th_2:
                                                xa_air_h2l_open_blk(head(brn), None, None, __th_2)
                                        )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), head(brn), None, sblk, None, src), __th_1))
                                )(tail(cr))
                        )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 0]], tail(tr)))
                )(xa_air_h2l_emit_fresh("i64", "l.and", [wi_op, [sym("imm-i"), 7]], tail(brn)))
        )(xa_air_h2l_fresh_blk(tail(wir)))
    )
    posr = xa_air_h2l_emit_fresh("i64", "l.sar", [wi_op, [sym("imm-i"), 3]], st2)
    pos_op = [sym("var"), head(posr)]
    lenr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], s_op, [sym("imm-i"), 6]], tail(posr))
    len_op = [sym("var"), head(lenr)]
    in0r = xa_air_h2l_emit_fresh("b1", "l.ult", [pos_op, len_op], tail(lenr))
    br0 = xa_air_h2l_fresh_blk(tail(in0r))
    b0blk = head(br0)
    st3 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(b0blk, None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(in0r), b0blk, None, sblk, None, src), __th_1))
    )(tail(br0))
    c0r = xa_air_h2l_emit_fresh("i8", "l.loadx", [[sym("imm-type"), "i8"], s_op, pos_op, [sym("imm-i"), 1], [sym("imm-i"), 14]], st3)
    z0r = xa_air_h2l_emit_fresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(c0r)]], tail(c0r))
    z0_op = [sym("var"), head(z0r)]
    g0r = xa_air_h2l_emit_fresh("b1", "l.gt", [z0_op, [sym("imm-i"), 32]], tail(z0r))
    brsp = xa_air_h2l_fresh_blk(tail(g0r))
    spblk = head(brsp)
    st4 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(spblk, None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(g0r), jblk, [i_nm], spblk, None, src), __th_1))
    )(tail(brsp))
    e0r = xa_air_h2l_emit_fresh("b1", "l.eq", [z0_op, [sym("imm-i"), 32]], st4)
    brn1 = xa_air_h2l_fresh_blk(tail(e0r))
    n1blk = head(brn1)
    st5 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(n1blk, None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(e0r), n1blk, None, sblk, None, src), __th_1))
    )(tail(brn1))
    p1r = xa_air_h2l_emit_fresh("i64", "l.add", [pos_op, [sym("imm-i"), 1]], st5)
    p1_op = [sym("var"), head(p1r)]
    in1r = xa_air_h2l_emit_fresh("b1", "l.ult", [p1_op, len_op], tail(p1r))
    br1 = xa_air_h2l_fresh_blk(tail(in1r))
    b1blk = head(br1)
    st6 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(b1blk, None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(in1r), b1blk, None, sblk, None, src), __th_1))
    )(tail(br1))
    c1r = xa_air_h2l_emit_fresh("i8", "l.loadx", [[sym("imm-type"), "i8"], s_op, p1_op, [sym("imm-i"), 1], [sym("imm-i"), 14]], st6)
    z1r = xa_air_h2l_emit_fresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(c1r)]], tail(c1r))
    g1r = xa_air_h2l_emit_fresh("b1", "l.gt", [[sym("var"), head(z1r)], [sym("imm-i"), 32]], tail(z1r))
    bra = xa_air_h2l_fresh_blk(tail(g1r))
    ablk = head(bra)
    st7 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(ablk, None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(g1r), ablk, None, sblk, None, src), __th_1))
    )(tail(bra))
    w8r = xa_air_h2l_emit_fresh("i64", "l.add", [wi_op, [sym("imm-i"), 8]], st7)
    fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), head(w8r)]], [["tag0", True]], tail(w8r))
    st8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
    st9 = xa_air_h2l_open_blk(sblk, None, ["cold"], st8)
    svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_bytes_skip_ws"], s_op, i_op], st9)
    st10 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
    return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st10)

# Inline empty-root fast path for h.map.get when map kind is known and key is statically known non-symbol.
def xa_air_h2l_emit_map_get_raw(m_op, k_op, dst, st):
    src = xa_air_h2l_st_src(st)
    bre = xa_air_h2l_fresh_blk(st)
    eblk = head(bre)
    brs = xa_air_h2l_fresh_blk(tail(bre))
    sblk = head(brs)
    brj = xa_air_h2l_fresh_blk(tail(brs))
    jblk = head(brj)
    rootr = xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], m_op, [sym("imm-i"), 11]], tail(brj))
    rwr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[sym("var"), head(rootr)]], tail(rootr))
    ier = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(rwr)], [sym("imm-i"), 7]], tail(rwr))
    st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ier), eblk, None, sblk, None, src), tail(ier))
    st2 = xa_air_h2l_open_blk(eblk, None, None, st1)
    nilr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-nil")]], st2)
    st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(nilr)], src), tail(nilr))
    st4 = xa_air_h2l_open_blk(sblk, None, None, st3)
    rvr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_map_get_raw"], m_op, k_op], st4)
    st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(rvr)], src), tail(rvr))
    return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st5)

# Inline 1-level HAMT root lookup for h.map.get when map kind is known
def xa_air_h2l_emit_map_get(m_op, k_op, known_sym, dst, st):
    src = xa_air_h2l_st_src(st)
    bre = xa_air_h2l_fresh_blk(st)
    eblk = head(bre)
    brh = xa_air_h2l_fresh_blk(tail(bre))
    hblk = head(brh)
    brm = xa_air_h2l_fresh_blk(tail(brh))
    mblk = head(brm)
    brsl = xa_air_h2l_fresh_blk(tail(brm))
    slotblk = head(brsl)
    brp = xa_air_h2l_fresh_blk(tail(brsl))
    pairblk = head(brp)
    brv = xa_air_h2l_fresh_blk(tail(brp))
    valblk = head(brv)
    brss = xa_air_h2l_fresh_blk(tail(brv))
    sblk_sym = head(brss)
    brj = xa_air_h2l_fresh_blk(tail(brss))
    jblk = head(brj)
    rootr = xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], m_op, [sym("imm-i"), 11]], tail(brj))
    root = head(rootr)
    rwr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[sym("var"), root]], tail(rootr))
    ier = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(rwr)], [sym("imm-i"), 7]], tail(rwr))
    st1 = (
        xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ier), eblk, None, hblk, None, src), tail(ier))
        if al_truthy(known_sym)
        else (
            lambda brc:
                (
                    lambda cblk:
                        (
                            lambda brsr:
                                (
                                    lambda sblk_raw:
                                        (
                                            lambda s0:
                                                (
                                                    lambda s1:
                                                        (
                                                            lambda kwr:
                                                                (
                                                                    lambda ktgr:
                                                                        (
                                                                            lambda isr:
                                                                                (
                                                                                    lambda s2:
                                                                                        (
                                                                                            lambda s3:
                                                                                                (
                                                                                                    lambda rvr:
                                                                                                        xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(rvr)], src), tail(rvr))
                                                                                                )(xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_map_get_raw"], m_op, k_op], s3))
                                                                                        )(xa_air_h2l_open_blk(sblk_raw, None, ["cold"], s2))
                                                                                )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), hblk, None, sblk_raw, None, src), tail(isr)))
                                                                        )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(ktgr)], [sym("imm-i"), 3]], tail(ktgr)))
                                                                )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(kwr)], [sym("imm-i"), 7]], tail(kwr)))
                                                        )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [k_op], s1))
                                                )(xa_air_h2l_open_blk(cblk, None, None, s0))
                                        )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ier), eblk, None, cblk, None, src), tail(brsr)))
                                )(head(brsr))
                        )(xa_air_h2l_fresh_blk(tail(brc)))
                )(head(brc))
        )(xa_air_h2l_fresh_blk(tail(ier)))
    )
    st2 = xa_air_h2l_open_blk(hblk, None, None, st1)
    hr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], k_op, [sym("imm-i"), 13]], st2)
    bmr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), root], [sym("imm-i"), 3]], tail(hr))
    colr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(bmr)], [sym("imm-i"), 4294967296]], tail(bmr))
    ncr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(colr)], [sym("imm-i"), 0]], tail(colr))
    st3 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ncr), mblk, None, sblk_sym, None, src), tail(ncr))
    st4 = xa_air_h2l_open_blk(mblk, None, None, st3)
    idx5r = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(hr)], [sym("imm-i"), 31]], st4)
    bitr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("imm-i"), 1], [sym("var"), head(idx5r)]], tail(idx5r))
    presr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(bmr)], [sym("var"), head(bitr)]], tail(bitr))
    hasr = xa_air_h2l_emit_fresh("b1", "l.ne", [[sym("var"), head(presr)], [sym("imm-i"), 0]], tail(presr))
    st5 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(hasr), slotblk, None, eblk, None, src), tail(hasr))
    st6 = xa_air_h2l_open_blk(slotblk, None, None, st5)
    maskr = xa_air_h2l_emit_fresh("i64", "l.sub", [[sym("var"), head(bitr)], [sym("imm-i"), 1]], st6)
    maskedr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(bmr)], [sym("var"), head(maskr)]], tail(maskr))
    slotr = xa_air_h2l_emit_fresh("i64", "l.popcnt", [[sym("var"), head(maskedr)]], tail(maskedr))
    entr = xa_air_h2l_emit_fresh("val", "l.loadx", [
        [sym("imm-type"), "val"],
        [sym("var"), root],
        [sym("var"), head(slotr)],
        [sym("imm-i"), 8],
        [sym("imm-i"), 11]
    ], tail(slotr))
    ewr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[sym("var"), head(entr)]], tail(entr))
    etgr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(ewr)], [sym("imm-i"), 7]], tail(ewr))
    ispr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(etgr)], [sym("imm-i"), 1]], tail(etgr))
    st7 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ispr), pairblk, None, sblk_sym, None, src), tail(ispr))
    st8 = xa_air_h2l_open_blk(pairblk, None, None, st7)
    ekr = xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], [sym("var"), head(entr)], [sym("imm-i"), 7]], st8)
    ekwr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[sym("var"), head(ekr)]], tail(ekr))
    kwr2 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [k_op], tail(ekwr))
    kmr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(ekwr)], [sym("var"), head(kwr2)]], tail(kwr2))
    st9 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(kmr), valblk, None, eblk, None, src), tail(kmr))
    st10 = xa_air_h2l_open_blk(valblk, None, None, st9)
    vr = xa_air_h2l_emit_fresh("val", "l.load", [[sym("imm-type"), "val"], [sym("var"), head(entr)], [sym("imm-i"), 15]], st10)
    st11 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(vr)], src), tail(vr))
    st12 = xa_air_h2l_open_blk(eblk, None, None, st11)
    nilr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-nil")]], st12)
    st13 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(nilr)], src), tail(nilr))
    st14 = xa_air_h2l_open_blk(sblk_sym, None, ["cold"], st13)
    svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_map_get_sym_raw"], m_op, k_op], st14)
    st15 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
    return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st15)

# Inline f64 math, comparisons & box/unbox
# Map binary f64 runtime builtin names (`rt_b_f64_{add,sub,mul,div}`) to their AIR-L floating-point opcodes.
def xa_air_h2l_f64_bin_lop(rtn):
    if al_equal(rtn, "rt_b_f64_add"):
        return "l.fadd"
    elif al_equal(rtn, "rt_b_f64_sub"):
        return "l.fsub"
    elif al_equal(rtn, "rt_b_f64_mul"):
        return "l.fmul"
    elif al_equal(rtn, "rt_b_f64_div"):
        return "l.fdiv"
    else:
        return None

# Map f64 comparison runtime builtin names (`rt_b_f64_{lt,gt,eq}`) to ordered `l.fcmp` predicates
# (`olt`/`ogt`/`oeq`).
def xa_air_h2l_f64_cmp_pred(rtn):
    if al_equal(rtn, "rt_b_f64_lt"):
        return "olt"
    elif al_equal(rtn, "rt_b_f64_gt"):
        return "ogt"
    elif al_equal(rtn, "rt_b_f64_eq"):
        return "oeq"
    else:
        return None

# Look up whether a boxed `val` operand has an already-live unboxed `f64` SSA register in the current
# block's `f64-unbox-map`.
def xa_air_h2l_lookup_unboxed_f64(x_op, st):
    if al_eq(xa_air_v_op_tag(x_op), sym("var")):
        return xa_sb_get_val(xa_air_v_op_arg1(x_op), xa_air_h2l_st_f64map(st))
    else:
        return None

# Obtain an unboxed `f64` SSA value by reusing `f64-unbox-map`, directly loading offset 3 if known-f64,
# or checking tag 5 / subtag 216 before loading.
def xa_air_h2l_unbox_f64_chk(x_op, known_f64, fail_blk, src, st):
    uv = xa_air_h2l_lookup_unboxed_f64(x_op, st)
    if (not (uv is None)):
        return cons(uv, st)
    elif al_truthy(known_f64):
        return xa_air_h2l_emit_fresh("f64", "l.load", [[sym("imm-type"), "f64"], x_op, [sym("imm-i"), 3]], st)
    else:
        wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], st)
        tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
        i5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 5]], tail(tgr))
        brh = xa_air_h2l_fresh_blk(tail(i5r))
        hblk = head(brh)
        bro = xa_air_h2l_fresh_blk(tail(brh))
        oblk = head(bro)
        st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i5r), hblk, None, fail_blk, None, src), tail(bro))
        st2 = xa_air_h2l_open_blk(hblk, None, None, st1)
        hdrr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), -5]], st2)
        subr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248]], tail(hdrr))
        isr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 216]], tail(subr))
        __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), oblk, None, fail_blk, None, src), tail(isr))
        __th_2 = xa_air_h2l_open_blk(oblk, None, None, __th_1)
        return xa_air_h2l_emit_fresh("f64", "l.load", [[sym("imm-type"), "f64"], x_op, [sym("imm-i"), 3]], __th_2)

# Box an `f64` SSA value into a 16-byte tag-5/header-4312 heap object, recording it in `f64-unbox-map`
# and skipping allocation when in `elide-box-set`.
def xa_air_h2l_box_f64_to(fvar, dst, facts, attrs, st):
    if (dst is None):
        pr = xa_air_h2l_emit_fresh("ptr", "l.alloc", [[sym("imm-i"), 16], [sym("imm-i"), 4312]], st)
        p = head(pr)
        st1 = xa_air_h2l_emit(None, "l.store", [[sym("imm-type"), "f64"], [sym("var"), p], [sym("imm-i"), 8], [sym("var"), fvar]], None, tail(pr))
        return xa_air_h2l_emit_fresh("val", "l.tag", [[sym("var"), p], [sym("imm-i"), 5]], st1)
    else:
        st_rec = xa_air_h2l_st_set_f64map(st, xa_sb_put(dst, fvar, xa_air_h2l_st_f64map(st)))
        if al_truthy(xa_sb_has_p(dst, xa_air_h2l_st_elidebox(st_rec))):
            return cons(dst, st_rec)
        else:
            pr = xa_air_h2l_emit_fresh("ptr", "l.alloc", [[sym("imm-i"), 16], [sym("imm-i"), 4312]], st_rec)
            p = head(pr)
            st1 = xa_air_h2l_emit(None, "l.store", [[sym("imm-type"), "f64"], [sym("var"), p], [sym("imm-i"), 8], [sym("var"), fvar]], None, tail(pr))
            return cons(
                dst,
                xa_air_h2l_emit_facts([[dst, "val"]], "l.tag", [[sym("var"), p], [sym("imm-i"), 5]], facts, attrs, st1)
            )

# Lower `(f64 x)` on a known fixnum via `l.cvt.f64.i64` followed by (potentially elided) f64 boxing.
def xa_air_h2l_emit_f64_from_fix(x_op, a_const, dst, facts, attrs, st):
    fr = (
        xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", [[sym("imm-i"), tail(a_const)]], st)
        if (not (a_const is None))
        else (
            lambda wr:
                (
                    lambda sr:
                        xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", [[sym("var"), head(sr)]], tail(sr))
                )(xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3]], tail(wr)))
        )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], st))
    )
    return tail(xa_air_h2l_box_f64_to(head(fr), dst, facts, attrs, tail(fr)))

# Lower an elided-box `(f64 x)` on a dynamic value directly into an unboxed `f64` join value (inline
# fixnum convert or cold `rt_b_f64` + unbox).
def xa_air_h2l_emit_f64_dyn_unboxed(num_op, dst, st):
    src = xa_air_h2l_st_src(st)
    wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [num_op], st)
    w = head(wr)
    tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), w], [sym("imm-i"), 7]], tail(wr))
    ifr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 0]], tail(tgr))
    brf = xa_air_h2l_fresh_blk(tail(ifr))
    fblk = head(brf)
    brs = xa_air_h2l_fresh_blk(tail(brf))
    sblk = head(brs)
    brj = xa_air_h2l_fresh_blk(tail(brs))
    jblk = head(brj)
    fvr = xa_air_h2l_fresh_val(tail(brj))
    f_res = head(fvr)
    st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), fblk, None, sblk, None, src), tail(fvr))
    st2 = xa_air_h2l_open_blk(fblk, None, None, st1)
    sr = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), w], [sym("imm-i"), 3]], st2)
    cvr = xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", [[sym("var"), head(sr)]], tail(sr))
    st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(cvr)], src), tail(cvr))
    st4 = xa_air_h2l_open_blk(sblk, None, ["cold"], st3)
    bvr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_f64"], num_op], st4)
    uvr = xa_air_h2l_emit_fresh("f64", "call.rt", [[sym("imm-sym"), "rt_f64_unbox"], [sym("var"), head(bvr)]], tail(bvr))
    st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(uvr)], src), tail(uvr))
    st6 = xa_air_h2l_open_blk(jblk, [[f_res, "f64", None]], None, st5)
    return xa_air_h2l_st_set_f64map(st6, xa_sb_put(dst, f_res, xa_air_h2l_st_f64map(st6)))

# Lower `rt_b_f64_{add,sub,mul,div}` into inline unbox + `l.fadd/fsub/fmul/fdiv` + box (eliding
# guards/boxing when proven safe), with cold runtime fallback.
def xa_air_h2l_emit_f64_bin(lop, rtn, a_op, b_op, ka, kb, dst, facts, attrs, st):
    ka1 = (ka if al_truthy(ka) else al_bool((not (xa_air_h2l_lookup_unboxed_f64(a_op, st) is None))))
    kb1 = (kb if al_truthy(kb) else al_bool((not (xa_air_h2l_lookup_unboxed_f64(b_op, st) is None))))
    if (al_truthy(ka1) and al_truthy(kb1)):
        src = xa_air_h2l_st_src(st)
        ar = xa_air_h2l_unbox_f64_chk(a_op, True, None, src, st)
        br = xa_air_h2l_unbox_f64_chk(b_op, True, None, src, tail(ar))
        vr = xa_air_h2l_emit_fresh("f64", lop, [[sym("var"), head(ar)], [sym("var"), head(br)]], tail(br))
        return tail(xa_air_h2l_box_f64_to(head(vr), dst, facts, attrs, tail(vr)))
    else:
        src = xa_air_h2l_st_src(st)
        brs = xa_air_h2l_fresh_blk(st)
        sblk = head(brs)
        brj = xa_air_h2l_fresh_blk(tail(brs))
        jblk = head(brj)
        ar = xa_air_h2l_unbox_f64_chk(a_op, ka1, sblk, src, tail(brj))
        br = xa_air_h2l_unbox_f64_chk(b_op, kb1, sblk, src, tail(ar))
        vr = xa_air_h2l_emit_fresh("f64", lop, [[sym("var"), head(ar)], [sym("var"), head(br)]], tail(br))
        bxr = xa_air_h2l_box_f64_to(head(vr), None, None, None, tail(vr))
        st1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(bxr)], src), tail(bxr))
        st2 = xa_air_h2l_open_blk(sblk, None, ["cold"], st1)
        svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rtn], a_op, b_op], st2)
        st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st3)

# Lower `rt_b_f64_sqrt` into inline unbox + `l.fsqrt` + box, falling back to the runtime call if the
# operand is not known f64.
def xa_air_h2l_emit_f64_sqrt(a_op, ka, dst, facts, attrs, st):
    ka1 = (ka if al_truthy(ka) else al_bool((not (xa_air_h2l_lookup_unboxed_f64(a_op, st) is None))))
    if al_truthy(ka1):
        ar = xa_air_h2l_unbox_f64_chk(a_op, True, None, xa_air_h2l_st_src(st), st)
        vr = xa_air_h2l_emit_fresh("f64", "l.fsqrt", [[sym("var"), head(ar)]], tail(ar))
        return tail(xa_air_h2l_box_f64_to(head(vr), dst, facts, attrs, tail(vr)))
    else:
        src = xa_air_h2l_st_src(st)
        brs = xa_air_h2l_fresh_blk(st)
        sblk = head(brs)
        brj = xa_air_h2l_fresh_blk(tail(brs))
        jblk = head(brj)
        ar = xa_air_h2l_unbox_f64_chk(a_op, None, sblk, src, tail(brj))
        vr = xa_air_h2l_emit_fresh("f64", "l.fsqrt", [[sym("var"), head(ar)]], tail(ar))
        bxr = xa_air_h2l_box_f64_to(head(vr), None, None, None, tail(vr))
        st1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(bxr)], src), tail(bxr))
        st2 = xa_air_h2l_open_blk(sblk, None, ["cold"], st1)
        svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_f64_sqrt"], a_op], st2)
        st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st3)

# Lower `rt_b_f64_{lt,gt,eq}` into inline unbox + `l.fcmp` + `l.select` of `t`/`nil`, with cold runtime
# fallback on non-f64 inputs.
def xa_air_h2l_emit_f64_cmp(pred, rtn, a_op, b_op, ka, kb, dst, st):
    ka1 = (ka if al_truthy(ka) else al_bool((not (xa_air_h2l_lookup_unboxed_f64(a_op, st) is None))))
    kb1 = (kb if al_truthy(kb) else al_bool((not (xa_air_h2l_lookup_unboxed_f64(b_op, st) is None))))
    if (al_truthy(ka1) and al_truthy(kb1)):
        src = xa_air_h2l_st_src(st)
        ar = xa_air_h2l_unbox_f64_chk(a_op, True, None, src, st)
        br = xa_air_h2l_unbox_f64_chk(b_op, True, None, src, tail(ar))
        cr = xa_air_h2l_emit_fresh("b1", "l.fcmp", [[sym("imm-sym"), pred], [sym("var"), head(ar)], [sym("var"), head(br)]], tail(br))
        tvr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-t")]], tail(cr))
        nvr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-nil")]], tail(tvr))
        return xa_air_h2l_emit_dst(dst, "val", "l.select", [[sym("var"), head(cr)], [sym("var"), head(tvr)], [sym("var"), head(nvr)]], None, tail(nvr))
    else:
        src = xa_air_h2l_st_src(st)
        brs = xa_air_h2l_fresh_blk(st)
        sblk = head(brs)
        brj = xa_air_h2l_fresh_blk(tail(brs))
        jblk = head(brj)
        ar = xa_air_h2l_unbox_f64_chk(a_op, ka1, sblk, src, tail(brj))
        br = xa_air_h2l_unbox_f64_chk(b_op, kb1, sblk, src, tail(ar))
        cr = xa_air_h2l_emit_fresh("b1", "l.fcmp", [[sym("imm-sym"), pred], [sym("var"), head(ar)], [sym("var"), head(br)]], tail(br))
        tvr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-t")]], tail(cr))
        nvr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-nil")]], tail(tvr))
        selr = xa_air_h2l_emit_fresh("val", "l.select", [[sym("var"), head(cr)], [sym("var"), head(tvr)], [sym("var"), head(nvr)]], tail(nvr))
        st1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(selr)], src), tail(selr))
        st2 = xa_air_h2l_open_blk(sblk, None, ["cold"], st1)
        svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rtn], a_op, b_op], st2)
        st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st3)

# Lower `h.f64.unbox` by forwarding a cached unboxed `f64`, loading offset 3 for known f64, or guarding
# with cold `rt_f64_unbox` fallback.
def xa_air_h2l_emit_f64_unbox(x_op, known_f64, dst, st):
    uv = xa_air_h2l_lookup_unboxed_f64(x_op, st)
    if ((not (uv is None)) and
        (not (dst is None)) and
        al_truthy(xa_sb_has_p(dst, xa_air_h2l_st_localf(st)))):
        return xa_air_h2l_st_set_subst(st, xa_sb_put(dst, uv, xa_air_h2l_st_subst(st)))
    elif (not (uv is None)):
        return xa_air_h2l_emit_dst(dst, "f64", "l.fsub", [[sym("var"), uv], [sym("imm-f"), "0.0"]], None, st)
    elif al_truthy(known_f64):
        return xa_air_h2l_emit_dst(dst, "f64", "l.load", [[sym("imm-type"), "f64"], x_op, [sym("imm-i"), 3]], None, st)
    else:
        src = xa_air_h2l_st_src(st)
        brs = xa_air_h2l_fresh_blk(st)
        sblk = head(brs)
        brj = xa_air_h2l_fresh_blk(tail(brs))
        jblk = head(brj)
        fr = xa_air_h2l_unbox_f64_chk(x_op, None, sblk, src, tail(brj))
        st1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fr)], src), tail(fr))
        st2 = xa_air_h2l_open_blk(sblk, None, ["cold"], st1)
        svr = xa_air_h2l_emit_fresh("f64", "call.rt", [[sym("imm-sym"), "rt_f64_unbox"], x_op], st2)
        st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
        return xa_air_h2l_open_blk(jblk, [[dst, "f64", None]], None, st3)

# Re-box an `i64` index operand back to `val` before lowering container ops (`h.vec.ref`/`set`,
# `h.str.byte`) to runtime fallback calls.
def xa_air_h2l_box_i64_idx_op(op, args, valtbl, st):
    if ((al_equal(op, "h.vec.ref") or
            al_equal(op, "h.vec.set") or
            al_equal(op, "h.vec.set.reuse") or
            al_equal(op, "h.str.byte")) and
        pairp(args) and
        pairp(tail(args)) and
        al_equal(xa_air_v_op_type(nth(1, args), valtbl), "i64")):
        br = xa_air_h2l_box_i64_idx(nth(1, args), st)
        vop = head(br)
        nargs = (
            cons(nth(0, args), cons(vop, tail(tail(args))))
            if pairp(tail(tail(args)))
            else [nth(0, args), vop]
        )
        return cons(nargs, tail(br))
    else:
        return cons(args, st)

# Ensure FBIP in-place reuse ops (`*.reuse`) retain a `("reuse" t)` attribute when lowered to `call.rt`.
def xa_air_h2l_reuse_attrs(op, attrs):
    if ((al_equal(op, "h.vec.set.reuse") or
            al_equal(op, "h.map.put.reuse") or
            al_equal(op, "h.rev.reuse")) and
        (xa_air_v_get_attr(attrs, "reuse") is None) and
        (not al_truthy(xa_air_v_in_list_p("reuse", attrs)))):
        return cons(["reuse", True], attrs)
    else:
        return attrs

# Extract a compile-time non-negative index within `[0, max-k]` from an `i64` immediate or constant
# fixnum for direct-offset loads.
def xa_air_h2l_const_nonneg_idx(idx_op, is_i64, b_const, max_k):
    if al_truthy(is_i64):
        if al_eq(xa_air_v_op_tag(idx_op), sym("imm-i")):
            k = xa_air_v_op_arg1(idx_op)
            if (numberp(k) and (not f64p(k)) and (k >= 0) and (k <= max_k)):
                return k
            else:
                return None
        else:
            return None
    elif ((not (b_const is None)) and (tail(b_const) >= 0) and (tail(b_const) <= max_k)):
        return tail(b_const)
    else:
        return None

# Lower `rt_b_f64_to_str` to `rt_f64_to_str_raw` when the input is an unboxed/known f64 or known fixnum,
# avoiding intermediate boxing.
def xa_air_h2l_emit_f64_to_str(ins, args, orig_args, dsts, facts, attrs, kmap, kfix1, b_const, src, st):
    a0 = nth(1, args)
    oa0 = (nth(1, orig_args) if (pairp(orig_args) and pairp(tail(orig_args))) else a0)
    uv = xa_air_h2l_lookup_unboxed_f64(a0, st)
    kf = al_or(
        xa_air_h2l_op_is_kind_p(oa0, kmap, "f64"),
        lambda: xa_air_h2l_op_is_kind_p(a0, kmap, "f64")
    )
    if (not (uv is None)):
        return xa_air_h2l_emit_facts(dsts, "call.rt", [[sym("imm-sym"), "rt_f64_to_str_raw"], [sym("var"), uv]], facts, attrs, st)
    elif al_truthy(kf):
        fr = xa_air_h2l_emit_fresh("f64", "l.load", [[sym("imm-type"), "f64"], a0, [sym("imm-i"), 3]], st)
        return xa_air_h2l_emit_facts(dsts, "call.rt", [[sym("imm-sym"), "rt_f64_to_str_raw"], [sym("var"), head(fr)]], facts, attrs, tail(fr))
    elif al_truthy(kfix1):
        fr = (
            xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", [[sym("imm-i"), tail(b_const)]], st)
            if (not (b_const is None))
            else (
                lambda wr:
                    (
                        lambda sr:
                            xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", [[sym("var"), head(sr)]], tail(sr))
                    )(xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3]], tail(wr)))
            )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [a0], st))
        )
        return xa_air_h2l_emit_facts(dsts, "call.rt", [[sym("imm-sym"), "rt_f64_to_str_raw"], [sym("var"), head(fr)]], facts, attrs, tail(fr))
    else:
        return xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs), st)

# Dispatch one AIR-H instruction. Walk the fixed record spine once, and do not unpack
# facts or attributes when an unchanged instruction can be forwarded verbatim.
def xa_air_h2l_inst(ins, valtbl, blocks, st):
    fields = tail(ins)
    op_args = tail(fields)
    arg_meta = tail(op_args)
    meta = tail(arg_meta)
    op0 = head(op_args)
    op = (op0 if stringp(op0) else str(op0))
    dsts = head(fields)
    src = head(tail(meta))
    st0 = xa_air_h2l_st_set_src(st, src)
    action = xa_air_h2l_vs_action(dsts, xa_air_h2l_st_vs(st0))
    if al_eq(action, sym("skip")):
        return st0
    elif (not (action is None)):
        return xa_air_h2l_emit_dst(head(head(dsts)), "b1", "l.eq", [[sym("imm-i"), 0], [sym("imm-i"), (0 if al_eq(action, True) else 1)]], None, st0)
    else:
        orig_args = head(arg_meta)
        subst = xa_air_h2l_st_subst(st0)
        args = (
            orig_args
            if ((orig_args is None) or al_num_eq(al_len(subst), 0))
            else xa_air_h2l_subst_scan(orig_args, orig_args, subst)
        )
        if (al_truthy(string_eq_at(op, 0, "l.")) or
            al_equal(op, "h.const") or
            al_equal(op, "call") or
            al_equal(op, "call.clo")):
            return xa_air_h2l_emit_inst((
                ins
                if al_eq(args, orig_args)
                else xa_air_mk_inst(dsts, op0, args, head(meta), src, nth(2, meta))
            ), st0)
        else:
            return xa_air_h2l_inst_h(ins, op0, op, dsts, orig_args, args, head(meta), src, nth(2, meta), subst, valtbl, blocks, st0)

# Lower simple H-ops before handing arithmetic and runtime specializations to the slow dispatch.
# local
def xa_air_h2l_inst_h(ins, op0, op, dsts, orig_args, args, facts, src, attrs, subst, valtbl, blocks, st0):
    if al_equal(op, "h.refine"):
        a0 = nth(0, args)
        if (al_eq(xa_air_v_op_tag(a0), sym("var")) and
            pairp(dsts) and
            (xa_sb_get_val(head(head(dsts)), subst) is None)):
            return xa_air_h2l_emit_inst((ins if al_eq(args, orig_args) else xa_air_mk_inst(dsts, op0, args, facts, src, attrs)), st0)
        elif al_eq(xa_air_v_op_tag(a0), sym("var")):
            return st0
        else:
            d0ty = (xa_air_v_dst_type(head(dsts)) if pairp(dsts) else None)
            ty = ("val" if (d0ty is None) else d0ty)
            if al_equal(ty, "i64"):
                return xa_air_h2l_emit_facts(dsts, "l.add", [a0, [sym("imm-i"), 0]], facts, attrs, st0)
            else:
                return xa_air_h2l_emit_facts(dsts, "h.const", [a0], facts, attrs, st0)
    elif al_equal(op, "h.check"):
        kind = xa_air_v_op_arg1(nth(0, args))
        x_op = nth(1, args)
        is_var = al_eq(xa_air_v_op_tag(x_op), sym("var"))
        imr = (cons(None, st0) if al_truthy(is_var) else xa_air_h2l_emit_fresh("val", "h.const", [x_op], st0))
        chk_op = (x_op if al_truthy(is_var) else [sym("var"), head(imr)])
        ir = xa_air_h2l_emit_is(kind, chk_op, None, tail(imr))
        cvar = head(ir)
        bro = xa_air_h2l_fresh_blk(tail(ir))
        oblk = head(bro)
        i64_p = al_equal(kind, "fix")
        brt = (
            xa_air_h2l_fresh_blk(tail(bro))
            if al_truthy(i64_p)
            else xa_air_h2l_ensure_type_trap_blk("type", src, tail(bro))
        )
        tblk = head(brt)
        st1 = (
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_air_h2l_open_blk(oblk, None, None, __th_2)
                    )(xa_air_h2l_emit_trap_blk_val(tblk, "i64", chk_op, src, __th_1))
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(cvar, oblk, None, tblk, None, src), tail(brt)))
            if al_truthy(i64_p)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_air_h2l_open_blk(oblk, None, None, __th_2)
                    )(xa_air_h2l_finish_local_trap_blk("type", tblk, src, __th_1))
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(cvar, oblk, None, tblk, None, src), tail(brt)))
        )
        if al_truthy(is_var):
            return st1
        else:
            return xa_air_h2l_emit_facts(dsts, "h.const", [x_op], facts, attrs, st1)
    elif al_equal(op, "h.null?"):
        dst = (nth(0, head(dsts)) if pairp(dsts) else None)
        wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [nth(0, args)], st0)
        return xa_air_h2l_emit_dst(dst, "b1", "l.eq", [[sym("var"), head(wr)], [sym("imm-i"), 7]], attrs, tail(wr))
    elif (al_equal(op, "h.eq") or al_equal(op, "h.ne")):
        dst = (nth(0, head(dsts)) if pairp(dsts) else None)
        lcmp = ("l.eq" if al_equal(op, "h.eq") else "l.ne")
        ar = xa_air_h2l_emit_fresh("i64", "l.val.bits", [nth(0, args)], st0)
        br = xa_air_h2l_emit_fresh("i64", "l.val.bits", [nth(1, args)], tail(ar))
        return xa_air_h2l_emit_dst(dst, "b1", lcmp, [[sym("var"), head(ar)], [sym("var"), head(br)]], attrs, tail(br))
    elif al_equal(op, "h.is"):
        dst = (nth(0, head(dsts)) if pairp(dsts) else None)
        kind = xa_air_v_op_arg1(nth(0, args))
        x_op = nth(1, args)
        return tail(xa_air_h2l_emit_is(kind, x_op, dst, st0))
    elif al_equal(op, "h.cons"):
        return xa_air_h2l_emit_cons(nth(0, args), nth(1, args), (nth(0, head(dsts)) if pairp(dsts) else None), facts, attrs, st0)
    elif al_equal(op, "h.equal"):
        dst = (nth(0, head(dsts)) if pairp(dsts) else None)
        has_a0 = pairp(args)
        has_a1 = (pairp(tail(args)) if al_truthy(has_a0) else None)
        dkm = xa_air_h2l_st_dkmap(st0)
        kb1 = (xa_air_h2l_eqv_imm_bits(nth(1, args), valtbl, blocks) if al_truthy(has_a1) else None)
        kb0 = (
            xa_air_h2l_eqv_imm_bits(nth(0, args), valtbl, blocks)
            if ((kb1 is None) and al_truthy(has_a0))
            else None
        )
        s1 = (xa_air_h2l_short_str_const(nth(1, args), valtbl, blocks, dkm) if al_truthy(has_a1) else None)
        s0 = (
            xa_air_h2l_short_str_const(nth(0, args), valtbl, blocks, dkm)
            if ((s1 is None) and al_truthy(has_a0))
            else None
        )
        if ((not (kb1 is None)) and al_truthy(has_a0) and al_eq(xa_air_v_op_tag(nth(0, args)), sym("var"))):
            wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [nth(0, args)], st0)
            return xa_air_h2l_emit_dst(dst, "b1", "l.eq", [[sym("var"), head(wr)], [sym("imm-i"), kb1]], attrs, tail(wr))
        elif ((not (kb0 is None)) and al_truthy(has_a1) and al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))):
            wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [nth(1, args)], st0)
            return xa_air_h2l_emit_dst(dst, "b1", "l.eq", [[sym("var"), head(wr)], [sym("imm-i"), kb0]], attrs, tail(wr))
        elif ((not (s1 is None)) and
            al_truthy(has_a0) and
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) and
            al_truthy(xa_air_h2l_op_may_be_kind_p(nth(0, args), xa_air_h2l_st_kmap(st0), valtbl, blocks, "string"))):
            return xa_air_h2l_emit_equal_str(nth(0, args), s1, dst, st0)
        elif ((not (s0 is None)) and
            al_truthy(has_a1) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
            al_truthy(xa_air_h2l_op_may_be_kind_p(nth(1, args), xa_air_h2l_st_kmap(st0), valtbl, blocks, "string"))):
            return xa_air_h2l_emit_equal_str(nth(1, args), s0, dst, st0)
        else:
            srr = xa_air_h2l_emit_fresh("val", "call.rt", cons([sym("imm-sym"), "rt_b_equal"], args), st0)
            swr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[sym("var"), head(srr)]], tail(srr))
            return xa_air_h2l_emit_dst(dst, "b1", "l.ne", [[sym("var"), head(swr)], [sym("imm-i"), 7]], attrs, tail(swr))
    elif (al_equal(op, "h.car") or al_equal(op, "h.cdr")):
        return xa_air_h2l_lower_car_cdr(op, dsts, orig_args, args, attrs, valtbl, blocks, st0)
    elif (al_equal(op, "h.vec.new") and (xa_list_len(args) <= 12)):
        return xa_air_h2l_emit_vec_new(args, (nth(0, head(dsts)) if pairp(dsts) else None), facts, attrs, st0)
    else:
        return xa_air_h2l_inst_slow(ins, op, dsts, orig_args, args, facts, src, attrs, valtbl, blocks, st0)

# Check the kind attribute and the operand's aliases before looking up its defining AIR instruction.
def xa_air_h2l_arg_fix_p(j, ak, orig_args, args, kmap, valtbl, blocks):
    return (
        True
        if al_equal(ak, "fix")
        else al_or(
            xa_air_h2l_op_is_kind_p(nth(j, orig_args), kmap, "fix"),
            lambda: (
                lambda a:
                    al_or(
                        xa_air_h2l_op_is_kind_p(a, kmap, "fix"),
                        lambda: xa_air_h2l_op_known_fix_p(a, valtbl, blocks)
                    )
            )(nth(j, args))
        )
    )

# Lower arithmetic, comparison, container-access, f64, and `call.rt` AIR-H ops requiring kind/constant analysis.
# Dispatches non-arithmetic ops (`h.car`/`h.cdr`, `h.vec.*`, `h.str.*`, `h.map.get`, `h.f64.*`, `call.rt`) before
# computing fixnum-pair metadata needed only by arithmetic and comparison ops.
def xa_air_h2l_inst_slow(ins, op, dsts, orig_args, args, facts, src, attrs, valtbl, blocks, st0):
    kmap = xa_air_h2l_st_kmap(st0)
    dst = (nth(0, head(dsts)) if pairp(dsts) else None)
    d0ty = (xa_air_v_dst_type(head(dsts)) if pairp(dsts) else None)
    has_a0 = pairp(args)
    has_a1 = (pairp(tail(args)) if al_truthy(has_a0) else None)
    ak0 = (None if (attrs is None) else tail(xa_air_v_get_attr(attrs, "k0")))
    ak1 = (None if (attrs is None) else tail(xa_air_v_get_attr(attrs, "k1")))
    ak2 = (None if (attrs is None) else tail(xa_air_v_get_attr(attrs, "k2")))
    if (al_equal(op, "h.vec.len") and (not (xa_air_h2l_vs_len_known(dst, st0) is None))):
        return xa_air_h2l_emit_const_len(xa_air_h2l_vs_len_known(dst, st0), dst, st0)
    elif (al_equal(op, "h.vec.len") and
        al_truthy(has_a0) and
        al_truthy(xa_air_h2l_op_may_be_kind_p(nth(0, args), kmap, valtbl, blocks, "vec"))):
        kvn = al_or(xa_air_h2l_known_vec_new_p(nth(0, args), valtbl), lambda: xa_air_h2l_vs_plain_p(dst, st0))
        kv = (
            kvn
            if al_truthy(kvn)
            else (
                True
                if al_equal(ak0, "vec")
                else al_or(
                    (xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "vec") if pairp(orig_args) else None),
                    lambda: al_or(
                        (xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "vec") if al_truthy(has_a0) else None),
                        lambda: (
                            al_bool((not (xa_air_h2l_vs_hdr_get(nth(0, args), st0) is None)))
                            if al_truthy(has_a0)
                            else None
                        )
                    )
                )
            )
        )
        return xa_air_h2l_emit_vec_len(nth(0, args), dst, kvn, kv, st0)
    elif (al_equal(op, "h.vec.ref") and
        al_truthy(has_a0) and
        al_truthy(xa_air_h2l_op_may_be_kind_p(nth(0, args), kmap, valtbl, blocks, "vec"))):
        is_i64 = al_equal(xa_air_v_op_type(nth(1, args), valtbl), "i64")
        b_const = (None if al_truthy(is_i64) else xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks))
        kfix1 = (
            True
            if (not (b_const is None))
            else xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
        )
        kvn = al_or(xa_air_h2l_known_vec_new_p(nth(0, args), valtbl), lambda: xa_air_h2l_vs_plain_p(dst, st0))
        kv = (
            kvn
            if al_truthy(kvn)
            else (
                True
                if al_equal(ak0, "vec")
                else al_or(
                    (xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "vec") if pairp(orig_args) else None),
                    lambda: al_or(
                        (xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "vec") if al_truthy(has_a0) else None),
                        lambda: (
                            al_bool((not (xa_air_h2l_vs_hdr_get(nth(0, args), st0) is None)))
                            if al_truthy(has_a0)
                            else None
                        )
                    )
                )
            )
        )
        ck0 = xa_air_h2l_const_nonneg_idx(nth(1, args), is_i64, b_const, 268435454)
        ck = (xa_air_h2l_vs_negk(dst, st0) if (ck0 is None) else ck0)
        return xa_air_h2l_emit_vec_ref(nth(0, args), nth(1, args), is_i64, kfix1, kvn, kv, ck, dst, st0)
    elif (al_equal(op, "h.str.len") and
        al_truthy(has_a0) and
        al_truthy(xa_air_h2l_op_may_be_kind_p(nth(0, args), kmap, valtbl, blocks, "string"))):
        ks = (
            True
            if al_equal(ak0, "string")
            else al_or(
                (xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "string") if pairp(orig_args) else None),
                lambda: (xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "string") if al_truthy(has_a0) else None)
            )
        )
        return xa_air_h2l_emit_str_len(nth(0, args), dst, ks, st0)
    elif (al_equal(op, "h.str.byte") and
        al_truthy(has_a0) and
        al_truthy(xa_air_h2l_op_may_be_kind_p(nth(0, args), kmap, valtbl, blocks, "string"))):
        ks = (
            True
            if al_equal(ak0, "string")
            else al_or(
                (xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "string") if pairp(orig_args) else None),
                lambda: (xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "string") if al_truthy(has_a0) else None)
            )
        )
        is_i64 = al_equal(xa_air_v_op_type(nth(1, args), valtbl), "i64")
        b_const = (None if al_truthy(is_i64) else xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks))
        kfix1 = (
            True
            if (not (b_const is None))
            else xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
        )
        ck = xa_air_h2l_const_nonneg_idx(nth(1, args), is_i64, b_const, 2147483600)
        return xa_air_h2l_emit_str_byte(nth(0, args), nth(1, args), is_i64, ks, kfix1, ck, dst, st0)
    elif (al_equal(op, "h.map.get") and
        (al_equal(ak0, "map") or
            (pairp(orig_args) and al_truthy(xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "map"))) or
            (al_truthy(has_a0) and al_truthy(xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "map"))))):
        ksym = (
            True
            if al_equal(ak1, "symbol")
            else al_or(
                (
                    (
                        al_or(
                            xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "symbol"),
                            lambda: xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "sym")
                        )
                        if pairp(tail(orig_args))
                        else None
                    )
                    if pairp(orig_args)
                    else None
                ),
                lambda: (
                    al_or(
                        xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "symbol"),
                        lambda: xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "sym")
                    )
                    if al_truthy(has_a1)
                    else None
                )
            )
        )
        may_sym = (
            True
            if (not al_truthy(has_a1))
            else xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, "symbol")
        )
        if (al_truthy(ksym) or al_truthy(may_sym)):
            return xa_air_h2l_emit_map_get(nth(0, args), nth(1, args), ksym, dst, st0)
        else:
            return xa_air_h2l_emit_map_get_raw(nth(0, args), nth(1, args), dst, st0)
    elif (al_equal(op, "h.f64.box") and
        al_num_eq(xa_list_len(args), 1) and
        al_equal(xa_air_v_op_type(nth(0, args), valtbl), "f64") and
        ((d0ty is None) or al_equal(d0ty, "val"))):
        fv = (xa_air_v_op_arg1(nth(0, args)) if al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) else None)
        if (fv is None):
            return xa_air_h2l_emit_facts(dsts, "call.rt", cons([sym("imm-sym"), "rt_f64_box"], args), facts, attrs, st0)
        else:
            return tail(xa_air_h2l_box_f64_to(fv, dst, facts, attrs, st0))
    elif (al_equal(op, "h.f64.unbox") and
        al_num_eq(xa_list_len(args), 1) and
        al_equal(xa_air_v_op_type(nth(0, args), valtbl), "val") and
        al_equal(d0ty, "f64") and
        al_truthy(xa_air_h2l_op_may_be_kind_p(nth(0, args), kmap, valtbl, blocks, "f64"))):
        kf = (
            True
            if al_equal(ak0, "f64")
            else al_or(
                (xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "f64") if pairp(orig_args) else None),
                lambda: (xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "f64") if al_truthy(has_a0) else None)
            )
        )
        return xa_air_h2l_emit_f64_unbox(nth(0, args), kf, dst, st0)
    elif (al_equal(op, "call.rt") and
        pairp(dsts) and
        (tail(dsts) is None) and
        ((d0ty is None) or al_equal(d0ty, "val")) and
        (xa_air_v_get_attr(attrs, "cap") is None) and
        pairp(args) and
        al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym"))):
        cname = str(xa_air_v_op_arg1(nth(0, args)))
        f64_name = string_eq_at(cname, 0, "rt_b_f64_")
        blop = (xa_air_h2l_f64_bin_lop(cname) if al_truthy(f64_name) else None)
        cpred = (xa_air_h2l_f64_cmp_pred(cname) if al_truthy(f64_name) else None)
        tvk0 = xa_air_h2l_tvec_ref_kind(cname, args, orig_args, dsts, attrs, kmap, valtbl)
        tvk = (
            sym("f64")
            if ((tvk0 is None) and
                (not (dst is None)) and
                al_num_eq(xa_list_len(args), 3) and
                (al_equal(cname, "rt_b_at") or al_equal(cname, "rt_b_f64_vec_ref")) and
                al_truthy(xa_sb_has_p(dst, xa_air_h2l_st_elidebox(st0))))
            else tvk0
        )
        if (al_equal(cname, "rt_b_numberp") and
            al_num_eq(xa_list_len(args), 2) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val")):
            if al_truthy(xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)):
                return xa_air_h2l_emit_dst(dst, "val", "h.const", [[sym("imm-t")]], None, st0)
            else:
                return xa_air_h2l_emit_numberp(nth(1, args), dst, st0)
        elif ((not (dst is None)) and
            (not (xa_air_h2l_vs_len_known(dst, st0) is None)) and
            (al_truthy(xa_air_h2l_vs_tlen_rt_p(cname)) or al_equal(cname, "rt_b_len")) and
            al_num_eq(xa_list_len(args), 2)):
            return xa_air_h2l_emit_const_len(xa_air_h2l_vs_len_known(dst, st0), dst, st0)
        elif ((al_equal(cname, "rt_b_i64_vec_len") or al_equal(cname, "rt_b_f64_vec_len")) and
            al_num_eq(xa_list_len(args), 2) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
            (not (dst is None)) and
            al_truthy(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, ("i64-vec" if al_equal(cname, "rt_b_i64_vec_len") else "f64-vec")))):
            kd = ("i64-vec" if al_equal(cname, "rt_b_i64_vec_len") else "f64-vec")
            return xa_air_h2l_emit_tvec_len(nth(1, args), xa_air_h2l_tlen_subtag(kd), xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, kd), cname, dst, st0)
        elif ((not (tvk is None)) and
            (((not (dst is None)) and al_truthy(xa_sb_has_p(dst, xa_air_h2l_st_elidebox(st0)))) or
                al_truthy(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, ("f64-vec" if al_eq(tvk, sym("f64")) else "i64-vec"))))):
            a1 = nth(2, args)
            c2 = xa_air_h2l_const_fixnum(a1, valtbl, blocks)
            kf2 = (
                True
                if al_equal(ak2, "fix")
                else (
                    True
                    if (not (c2 is None))
                    else al_or(
                        xa_air_h2l_op_is_kind_p(a1, kmap, "fix"),
                        lambda: xa_air_h2l_op_known_fix_p(a1, valtbl, blocks)
                    )
                )
            )
            ck1 = xa_air_h2l_const_nonneg_idx(a1, None, c2, 268435454)
            ck = (xa_air_h2l_vs_negk(dst, st0) if (ck1 is None) else ck1)
            known = (
                al_bool((not (tvk0 is None)))
                if al_equal(cname, "rt_b_at")
                else xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, ("f64-vec" if al_eq(tvk, sym("f64")) else "i64-vec"))
            )
            inb = (xa_air_h2l_vs_inb_p(dst, st0) if (not (ck is None)) else None)
            return xa_air_h2l_emit_tvec_ref(tvk, cname, nth(1, args), a1, known, ck, kf2, inb, dst, facts, attrs, st0)
        elif (al_equal(cname, "rt_b_len") and
            al_num_eq(xa_list_len(args), 2) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val")):
            a0 = nth(1, args)
            oa0 = (nth(1, orig_args) if (pairp(orig_args) and pairp(tail(orig_args))) else a0)
            ks = (
                True
                if al_equal(ak1, "string")
                else al_or(
                    xa_air_h2l_op_is_kind_p(oa0, kmap, "string"),
                    lambda: al_or(
                        xa_air_h2l_op_is_kind_p(oa0, kmap, "str"),
                        lambda: al_or(
                            xa_air_h2l_op_is_kind_p(a0, kmap, "string"),
                            lambda: xa_air_h2l_op_is_kind_p(a0, kmap, "str")
                        )
                    )
                )
            )
            kvn = al_or(xa_air_h2l_known_vec_new_p(a0, valtbl), lambda: xa_air_h2l_vs_plain_p(dst, st0))
            kv = (
                kvn
                if al_truthy(kvn)
                else (
                    True
                    if al_equal(ak1, "vec")
                    else al_or(
                        xa_air_h2l_op_is_kind_p(oa0, kmap, "vec"),
                        lambda: al_or(
                            xa_air_h2l_op_is_kind_p(a0, kmap, "vec"),
                            lambda: al_bool((not (xa_air_h2l_vs_hdr_get(a0, st0) is None)))
                        )
                    )
                )
            )
            tl = xa_air_h2l_arg_tlen_kind(1, ak1, orig_args, args, kmap)
            if al_truthy(ks):
                return xa_air_h2l_emit_str_len(a0, dst, True, st0)
            elif al_truthy(kv):
                return xa_air_h2l_emit_vec_len(a0, dst, kvn, True, st0)
            elif ((not (tl is None)) and (not (dst is None))):
                return xa_air_h2l_emit_tvec_len(a0, xa_air_h2l_tlen_subtag(tl), True, cname, dst, st0)
            else:
                return xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs), st0)
        elif (al_equal(cname, "rt_b_nth") and
            al_num_eq(xa_list_len(args), 3) and
            al_eq(xa_air_v_op_tag(nth(2, args)), sym("var")) and
            al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val") and
            al_truthy(xa_air_h2l_op_may_be_kind_p(nth(2, args), kmap, valtbl, blocks, "pair")) and
            al_truthy((
                lambda c:
                    (pairp(c) and (al_bool((tail(c) >= 0)) and al_bool((tail(c) <= 3))))
            )(xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks)))):
            return xa_air_h2l_emit_nth(tail(xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks)), nth(2, args), dst, st0)
        elif (al_equal(cname, "rt_b_at") and
            al_num_eq(xa_list_len(args), 3) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
            al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val")):
            a0 = nth(1, args)
            a1 = nth(2, args)
            oa0 = (nth(1, orig_args) if (pairp(orig_args) and pairp(tail(orig_args))) else a0)
            ks = (
                True
                if al_equal(ak1, "string")
                else al_or(
                    xa_air_h2l_op_is_kind_p(oa0, kmap, "string"),
                    lambda: al_or(
                        xa_air_h2l_op_is_kind_p(oa0, kmap, "str"),
                        lambda: al_or(
                            xa_air_h2l_op_is_kind_p(a0, kmap, "string"),
                            lambda: xa_air_h2l_op_is_kind_p(a0, kmap, "str")
                        )
                    )
                )
            )
            kvn = al_or(xa_air_h2l_known_vec_new_p(a0, valtbl), lambda: xa_air_h2l_vs_plain_p(dst, st0))
            kv = (
                kvn
                if al_truthy(kvn)
                else (
                    True
                    if al_equal(ak1, "vec")
                    else al_or(
                        xa_air_h2l_op_is_kind_p(oa0, kmap, "vec"),
                        lambda: al_or(
                            xa_air_h2l_op_is_kind_p(a0, kmap, "vec"),
                            lambda: al_bool((not (xa_air_h2l_vs_hdr_get(a0, st0) is None)))
                        )
                    )
                )
            )
            c2 = xa_air_h2l_const_fixnum(a1, valtbl, blocks)
            kf2 = (
                True
                if al_equal(ak2, "fix")
                else (
                    True
                    if (not (c2 is None))
                    else al_or(
                        xa_air_h2l_op_is_kind_p(a1, kmap, "fix"),
                        lambda: xa_air_h2l_op_known_fix_p(a1, valtbl, blocks)
                    )
                )
            )
            ck = xa_air_h2l_const_nonneg_idx(a1, None, c2, 268435454)
            if al_truthy(ks):
                return xa_air_h2l_emit_str_byte(a0, a1, None, True, kf2, ck, dst, st0)
            elif al_truthy(kv):
                return xa_air_h2l_emit_vec_ref(a0, a1, None, kf2, kvn, True, ck, dst, st0)
            elif (al_eq(xa_air_v_op_tag(a0), sym("var")) and
                al_eq(xa_air_v_op_tag(a1), sym("var")) and
                (not (dst is None)) and
                al_truthy(xa_air_h2l_op_may_be_kind_p(a0, kmap, valtbl, blocks, "vec"))):
                return xa_air_h2l_emit_at_fast(a0, a1, ck, kf2, dst, st0)
            else:
                return xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs), st0)
        elif ((al_equal(cname, "rt_fbip_u8_vec_set") or al_equal(cname, "rt_fbip_i64_vec_set")) and
            al_num_eq(xa_list_len(args), 4) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
            al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val") and
            al_equal(xa_air_v_op_type(nth(3, args), valtbl), "val")):
            return xa_air_h2l_emit_packed_set(cname, args, dst, st0)
        elif (al_equal(cname, "rt_fbip_strbuf_push_byte") and
            (not (dst is None)) and
            al_num_eq(xa_list_len(args), 3) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
            al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val")):
            b_op = nth(2, args)
            kf = (
                True
                if al_equal(ak2, "fix")
                else al_or(
                    xa_air_h2l_op_is_kind_p(b_op, kmap, "fix"),
                    lambda: xa_air_h2l_op_known_fix_p(b_op, valtbl, blocks)
                )
            )
            return xa_air_h2l_emit_strbuf_push_byte(args, kf, dst, st0)
        elif (al_equal(cname, "rt_b_bytes_u32_at") and
            al_num_eq(xa_list_len(args), 3) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
            al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val") and
            al_truthy(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "string"))):
            idx = nth(2, args)
            c = xa_air_h2l_const_fixnum(idx, valtbl, blocks)
            ck = xa_air_h2l_const_nonneg_idx(idx, None, c, 268435450)
            kf = (True if al_equal(ak2, "fix") else xa_air_h2l_op_known_fix_p(idx, valtbl, blocks))
            return xa_air_h2l_emit_str_word(nth(1, args), idx, None, True, kf, ck, "i32", cname, dst, st0)
        elif (al_equal(cname, "rt_b_bytes_skip_ws") and
            al_num_eq(xa_list_len(args), 3) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, args)), sym("var")) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
            al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val") and
            al_truthy(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, "string"))):
            a0 = nth(1, args)
            a1 = nth(2, args)
            oa0 = (nth(1, orig_args) if (pairp(orig_args) and pairp(tail(orig_args))) else a0)
            oa1 = (
                nth(2, orig_args)
                if (pairp(orig_args) and pairp(tail(orig_args)) and pairp(tail(tail(orig_args))))
                else a1
            )
            ks = (
                True
                if al_equal(ak1, "string")
                else al_or(
                    xa_air_h2l_op_is_kind_p(oa0, kmap, "string"),
                    lambda: al_or(
                        xa_air_h2l_op_is_kind_p(oa0, kmap, "str"),
                        lambda: al_or(
                            xa_air_h2l_op_is_kind_p(a0, kmap, "string"),
                            lambda: xa_air_h2l_op_is_kind_p(a0, kmap, "str")
                        )
                    )
                )
            )
            kf = (
                True
                if al_equal(ak2, "fix")
                else al_or(
                    xa_air_h2l_op_is_kind_p(oa1, kmap, "fix"),
                    lambda: al_or(
                        xa_air_h2l_op_is_kind_p(a1, kmap, "fix"),
                        lambda: xa_air_h2l_op_known_fix_p(a1, valtbl, blocks)
                    )
                )
            )
            return xa_air_h2l_emit_skip_ws(a0, a1, ks, kf, dst, st0)
        elif (al_equal(cname, "rt_b_f64") and
            al_num_eq(xa_list_len(args), 2) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val")):
            b_const = xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks)
            kfix1 = (
                True
                if (not (b_const is None))
                else xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
            )
            if al_truthy(kfix1):
                return xa_air_h2l_emit_f64_from_fix(nth(1, args), b_const, dst, facts, attrs, st0)
            elif ((not (dst is None)) and al_truthy(xa_sb_has_p(dst, xa_air_h2l_st_elidebox(st0)))):
                return xa_air_h2l_emit_f64_dyn_unboxed(nth(1, args), dst, st0)
            else:
                return xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs), st0)
        elif (al_equal(cname, "rt_b_f64_to_str") and
            al_num_eq(xa_list_len(args), 2) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val")):
            b_const = xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks)
            kfix1 = (
                True
                if (not (b_const is None))
                else xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
            )
            return xa_air_h2l_emit_f64_to_str(ins, args, orig_args, dsts, facts, attrs, kmap, kfix1, b_const, src, st0)
        elif ((not (blop is None)) and
            al_num_eq(xa_list_len(args), 3) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
            al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val") and
            al_truthy(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, "f64")) and
            al_truthy(xa_air_h2l_op_may_be_kind_p(nth(2, args), kmap, valtbl, blocks, "f64"))):
            ka = al_or(
                xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "f64"),
                lambda: xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "f64")
            )
            kb = al_or(
                xa_air_h2l_op_is_kind_p(nth(2, orig_args), kmap, "f64"),
                lambda: xa_air_h2l_op_is_kind_p(nth(2, args), kmap, "f64")
            )
            return xa_air_h2l_emit_f64_bin(blop, cname, nth(1, args), nth(2, args), ka, kb, dst, facts, attrs, st0)
        elif (al_equal(cname, "rt_b_f64_sqrt") and
            al_num_eq(xa_list_len(args), 2) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
            al_truthy(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, "f64"))):
            ka = al_or(
                xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "f64"),
                lambda: xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "f64")
            )
            return xa_air_h2l_emit_f64_sqrt(nth(1, args), ka, dst, facts, attrs, st0)
        elif ((not (cpred is None)) and
            al_num_eq(xa_list_len(args), 3) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
            al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val") and
            al_truthy(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, "f64")) and
            al_truthy(xa_air_h2l_op_may_be_kind_p(nth(2, args), kmap, valtbl, blocks, "f64"))):
            ka = al_or(
                xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "f64"),
                lambda: xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "f64")
            )
            kb = al_or(
                xa_air_h2l_op_is_kind_p(nth(2, orig_args), kmap, "f64"),
                lambda: xa_air_h2l_op_is_kind_p(nth(2, args), kmap, "f64")
            )
            return xa_air_h2l_emit_f64_cmp(cpred, cname, nth(1, args), nth(2, args), ka, kb, dst, st0)
        else:
            return xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs), st0)
    else:
        fx_p = string_eq_at(op, 0, "h.fx.")
        gai = (None if al_truthy(fx_p) else xa_air_h2l_gen_arith_info_attrs(op, attrs))
        gci = (None if al_truthy(fx_p) else xa_air_h2l_gen_cmp_info(op))
        if ((al_truthy(fx_p) and
                ((not (xa_air_h2l_fx_bin_l_op(op) is None)) or
                    (not (xa_air_h2l_fx_cmp_l_op(op) is None)) or
                    al_equal(op, "h.fx.mul") or
                    al_equal(op, "h.fx.shl") or
                    al_equal(op, "h.fx.shr") or
                    al_equal(op, "h.fx.div") or
                    al_equal(op, "h.fx.mod"))) or
            (not (gai is None)) or
            (not (gci is None)) or
            al_equal(op, "h.div") or
            al_equal(op, "h.mod")):
            a_const = (xa_air_h2l_const_fixnum(nth(0, args), valtbl, blocks) if al_truthy(has_a0) else None)
            b_const = (xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks) if al_truthy(has_a1) else None)
            kfix0 = (
                True
                if (not (a_const is None))
                else xa_air_h2l_arg_fix_p(0, ak0, orig_args, args, kmap, valtbl, blocks)
            )
            kfix1 = (
                True
                if (not (b_const is None))
                else xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
            )
            dvp = (
                xa_air_h2l_fx_eq0_mod(orig_args, args, a_const, b_const, valtbl, blocks, xa_air_h2l_st_subst(st0))
                if (al_equal(op, "h.fx.eq") and (not (dst is None)))
                else None
            )
            if (not (dvp is None)):
                return xa_air_h2l_emit_fx_divisible(head(dvp), tail(dvp), dst, st0)
            elif (not (gai is None)):
                return xa_air_h2l_emit_gen_arith(gai, nth(0, args), nth(1, args), dst, kfix0, kfix1, a_const, b_const, st0)
            elif (not (gci is None)):
                return xa_air_h2l_emit_gen_cmp(gci, nth(0, args), nth(1, args), dst, kfix0, kfix1, a_const, b_const, st0)
            elif (al_equal(op, "h.div") or al_equal(op, "h.mod")):
                return xa_air_h2l_emit_gen_divmod(al_equal(op, "h.div"), nth(0, args), nth(1, args), dst, kfix0, kfix1, a_const, b_const, st0)
            else:
                return xa_air_h2l_emit_fx(op, nth(0, args), nth(1, args), dst, attrs, kfix0, kfix1, a_const, b_const, st0)
        else:
            rtn = xa_air_h2l_rt_op_name(op, args)
            if (rtn is None):
                return xa_air_h2l_emit_inst((
                    ins
                    if al_eq(args, orig_args)
                    else xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs)
                ), st0)
            else:
                br = xa_air_h2l_box_i64_idx_op(op, args, valtbl, st0)
                rargs = head(br)
                st1 = tail(br)
                rattrs = xa_air_h2l_reuse_attrs(op, attrs)
                return xa_air_h2l_emit_facts(dsts, "call.rt", cons([sym("imm-sym"), rtn], rargs), facts, rattrs, st1)

# Classify an instruction as an inline unboxed-f64 consumer (`'unbox`, `'sqrt`, `'f64-to-str`, or
# `'bin`) that can read `f64-unbox-map` directly.
def xa_air_h2l_is_f64_consumer_op_p(op, args, dsts, attrs, valtbl):
    if (al_equal(op, "h.f64.unbox") and
        al_num_eq(xa_list_len(args), 1) and
        pairp(dsts) and
        (tail(dsts) is None) and
        al_equal(xa_air_v_op_type(nth(0, args), valtbl), "val") and
        al_equal(xa_air_v_dst_type(head(dsts)), "f64")):
        return sym("unbox")
    elif (al_equal(op, "call.rt") and
        pairp(dsts) and
        (tail(dsts) is None) and
        al_truthy((lambda d0ty: (al_bool((d0ty is None)) or al_equal(d0ty, "val")))(xa_air_v_dst_type(head(dsts)))) and
        (xa_air_v_get_attr(attrs, "cap") is None) and
        pairp(args) and
        al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym"))):
        cname = str(xa_air_v_op_arg1(nth(0, args)))
        if (al_equal(cname, "rt_b_f64_sqrt") and
            al_num_eq(xa_list_len(args), 2) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val")):
            return sym("sqrt")
        elif (al_equal(cname, "rt_b_f64_to_str") and
            al_num_eq(xa_list_len(args), 2) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val")):
            return sym("f64-to-str")
        elif (((not (xa_air_h2l_f64_bin_lop(cname) is None)) or
                (not (xa_air_h2l_f64_cmp_pred(cname) is None))) and
            al_num_eq(xa_list_len(args), 3) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
            al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val")):
            return sym("bin")
        else:
            return None
    else:
        return None

# Check whether an instruction produces a boxed `f64` (`h.f64.box`, known-f64 `f64` math/sqrt, `rt_b_f64`, or a
# typed `f64-vec` element read) eligible for box elision.
def xa_air_h2l_is_f64_box_cand_p(op, args, orig_args, dsts, attrs, valtbl, blocks, kmap):
    if (not (pairp(dsts) and (tail(dsts) is None))):
        return None
    else:
        d0ty = xa_air_v_dst_type(head(dsts))
        if (al_equal(op, "h.f64.box") and
            al_num_eq(xa_list_len(args), 1) and
            al_equal(xa_air_v_op_type(nth(0, args), valtbl), "f64") and
            ((d0ty is None) or al_equal(d0ty, "val")) and
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("var"))):
            return True
        elif (al_equal(op, "call.rt") and
            ((d0ty is None) or al_equal(d0ty, "val")) and
            (xa_air_v_get_attr(attrs, "cap") is None) and
            pairp(args) and
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym"))):
            cname = str(xa_air_v_op_arg1(nth(0, args)))
            if ((not (xa_air_h2l_f64_bin_lop(cname) is None)) and
                al_num_eq(xa_list_len(args), 3) and
                al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
                al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val")):
                return (
                    al_or(
                        xa_air_h2l_op_is_kind_p(nth(2, orig_args), kmap, "f64"),
                        lambda: xa_air_h2l_op_is_kind_p(nth(2, args), kmap, "f64")
                    )
                    if al_truthy(al_or(
                        xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "f64"),
                        lambda: xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "f64")
                    ))
                    else None
                )
            elif (al_equal(cname, "rt_b_f64_sqrt") and
                al_num_eq(xa_list_len(args), 2) and
                al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val")):
                return al_or(
                    xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "f64"),
                    lambda: xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "f64")
                )
            elif (al_equal(cname, "rt_b_f64") and
                al_num_eq(xa_list_len(args), 2) and
                al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val")):
                return True
            elif al_eq(xa_air_h2l_tvec_ref_kind(cname, args, orig_args, dsts, attrs, kmap, valtbl), sym("f64")):
                return True
            else:
                return None
        else:
            return None

# Boxes of raw f64 parameters may unbox from their dominating parameter in every block.
# local
def xa_air_h2l_pbox_add(op, dst, args, valtbl, pbox):
    if (al_equal(op, "h.f64.box") and
        pairp(args) and
        (tail(args) is None) and
        al_eq(xa_air_v_op_tag(head(args)), sym("var"))):
        name = xa_air_v_op_arg1(head(args))
        ve = xa_air_v_val_entry(name, valtbl)
        if ((not (ve is None)) and al_equal(str(nth(1, ve)), "f64") and al_equal(str(nth(5, ve)), "param")):
            return map_put(pbox, dst, name)
        else:
            return pbox
    else:
        return pbox

# Confirm post-propagation box-elision candidates and collect raw parameter boxes from the same shortlist.
# local
def xa_air_h2l_f64_sites(sites, valtbl, blocks, subst, kmap, def_blk, cands, pbox):
    if (sites is None):
        return [def_blk, cands, pbox]
    else:
        site = head(sites)
        ins = tail(site)
        dsts = xa_air_inst_dsts(ins)
        dst = head(head(dsts))
        op = str(xa_air_inst_op(ins))
        orig_args = xa_air_inst_args(ins)
        args = xa_air_h2l_subst_ops(orig_args, subst)
        cand = xa_air_h2l_is_f64_box_cand_p(op, args, orig_args, dsts, xa_air_inst_attrs(ins), valtbl, blocks, kmap)
        return xa_air_h2l_f64_sites(tail(sites), valtbl, blocks, subst, kmap, (map_put(def_blk, dst, head(site)) if al_truthy(cand) else def_blk), (cons(dst, cands) if al_truthy(cand) else cands), xa_air_h2l_pbox_add(op, dst, orig_args, valtbl, pbox))

# Mark every SSA variable (and its substitution root) referenced in arbitrary operands or terminators as
# requiring a boxed representation.
def xa_air_h2l_mark_vars_stk(stk, subst, must_box):
    if (stk is None):
        return must_box
    else:
        opnd = head(stk)
        rem = tail(stk)
        if (not pairp(opnd)):
            return xa_air_h2l_mark_vars_stk(rem, subst, must_box)
        else:
            tag = head(opnd)
            if al_eq(tag, sym("var")):
                vn = nth(1, opnd)
                rv = xa_air_h2l_resolve_var(vn, subst, 0)
                mb1 = xa_sb_put(vn, True, must_box)
                return xa_air_h2l_mark_vars_stk(rem, subst, (mb1 if al_equal(rv, vn) else xa_sb_put(rv, True, mb1)))
            elif al_eq(tag, sym("blk-ref")):
                return xa_air_h2l_mark_vars_stk(xa_append_fast(nth(2, opnd), rem), subst, must_box)
            elif al_eq(tag, sym("sw-arm")):
                return xa_air_h2l_mark_vars_stk(cons(nth(2, opnd), rem), subst, must_box)
            else:
                return xa_air_h2l_mark_vars_stk(rem, subst, must_box)

# Mark an f64 consumer operand as `must-box` if it crosses a basic-block boundary, differs from its
# substitution alias, or pairs with a non-f64 sibling.
def xa_air_h2l_mark_f64_arg(opnd, orig_opnd, b, other_op, other_orig_op, is_bin, def_blk, kmap, pbox, must_box):
    mb0 = (
        xa_sb_put(xa_air_v_op_arg1(orig_opnd), True, must_box)
        if (al_eq(xa_air_v_op_tag(orig_opnd), sym("var")) and
            ((not al_eq(xa_air_v_op_tag(opnd), sym("var"))) or
                (not al_equal(xa_air_v_op_arg1(orig_opnd), xa_air_v_op_arg1(opnd)))))
        else must_box
    )
    if (not al_eq(xa_air_v_op_tag(opnd), sym("var"))):
        return mb0
    else:
        vn = xa_air_v_op_arg1(opnd)
        db = xa_sb_get_val(vn, def_blk)
        if (((db is None) or (not al_num_eq(db, b))) and (not al_truthy(xa_sb_has_p(vn, pbox)))):
            return xa_sb_put(vn, True, mb0)
        elif (al_truthy(is_bin) and
            (not (al_truthy(xa_air_h2l_op_is_kind_p(other_orig_op, kmap, "f64")) or
                al_truthy(xa_air_h2l_op_is_kind_p(other_op, kmap, "f64"))))):
            return xa_sb_put(vn, True, mb0)
        else:
            return mb0

# Scan a block's instructions to mark every SSA value that escapes an intra-block unboxed f64 consumer
# as `must-box`.
def xa_air_h2l_scan_f64_uses_insts(insts, i, n, b, valtbl, subst, def_blk, kmap, pbox, must_box):
    if (i >= n):
        return must_box
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        dsts = xa_air_inst_dsts(ins)
        orig_args = xa_air_inst_args(ins)
        args = xa_air_h2l_subst_ops(orig_args, subst)
        ckind = xa_air_h2l_is_f64_consumer_op_p(op, args, dsts, xa_air_inst_attrs(ins), valtbl)
        nmb = (xa_air_h2l_mark_f64_arg(nth(0, args), nth(0, orig_args), b, None, None, None, def_blk, kmap, pbox, must_box) if al_eq(ckind, sym("unbox")) else (xa_air_h2l_mark_f64_arg(nth(1, args), nth(1, orig_args), b, None, None, None, def_blk, kmap, pbox, must_box) if al_eq(ckind, sym("sqrt")) else (xa_air_h2l_mark_f64_arg(nth(1, args), nth(1, orig_args), b, None, None, None, def_blk, kmap, pbox, must_box) if al_eq(ckind, sym("f64-to-str")) else ((
            lambda mb1:
                xa_air_h2l_mark_f64_arg(nth(2, args), nth(2, orig_args), b, nth(1, args), nth(1, orig_args), True, def_blk, kmap, pbox, mb1)
        )(xa_air_h2l_mark_f64_arg(nth(1, args), nth(1, orig_args), b, nth(2, args), nth(2, orig_args), True, def_blk, kmap, pbox, must_box)) if al_eq(ckind, sym("bin")) else xa_air_h2l_mark_vars_stk(orig_args, subst, must_box)))))
        return xa_air_h2l_scan_f64_uses_insts(insts, al_wrap((i + 1)), n, b, valtbl, subst, def_blk, kmap, pbox, nmb)

# Mark the edge arguments of one `blk-ref` as `must-box`, except an argument defined in this block `b` that flows into
# an unboxed f64 parameter (`conv`): its raw value is still in the block's `f64-unbox-map` at the terminator.
def xa_air_h2l_fp_mark_edge_args(args, qs, b, subst, def_blk, conv, must_box):
    if (args is None):
        return must_box
    else:
        a = head(args)
        q = (head(qs) if pairp(qs) else None)
        rv = (
            xa_air_h2l_resolve_var(xa_air_v_op_arg1(a), subst, 0)
            if al_eq(xa_air_v_op_tag(a), sym("var"))
            else None
        )
        keep = (
            (
                (al_equal(xa_sb_get_val(rv, def_blk), b) if al_truthy(xa_sb_has_p(nth(0, q), conv)) else None)
                if pairp(q)
                else None
            )
            if (not (rv is None))
            else None
        )
        return xa_air_h2l_fp_mark_edge_args(tail(args), (tail(qs) if pairp(qs) else None), b, subst, def_blk, conv, (must_box if al_truthy(keep) else xa_air_h2l_mark_vars_stk([a], subst, must_box)))

# Mark terminator operands as `must-box` (see `xa-air-h2l-fp-mark-edge-args` for edges into unboxed f64 params).
def xa_air_h2l_fp_mark_term(ops, b, subst, def_blk, conv, bpm, must_box):
    if (ops is None):
        return must_box
    else:
        o = head(ops)
        if (pairp(o) and al_eq(head(o), sym("blk-ref"))):
            return xa_air_h2l_fp_mark_term(tail(ops), b, subst, def_blk, conv, bpm, xa_air_h2l_fp_mark_edge_args(nth(2, o), xa_sb_get_val(nth(1, o), bpm), b, subst, def_blk, conv, must_box))
        elif (pairp(o) and al_eq(head(o), sym("sw-arm"))):
            return xa_air_h2l_fp_mark_term(cons(nth(2, o), tail(ops)), b, subst, def_blk, conv, bpm, must_box)
        else:
            return xa_air_h2l_fp_mark_term(tail(ops), b, subst, def_blk, conv, bpm, xa_air_h2l_mark_vars_stk([o], subst, must_box))

# Scan all instructions and terminators of a function to compute the complete `must-box` set for f64
# box-elision analysis.
def xa_air_h2l_scan_f64_uses_blks(blocks, b, nb, valtbl, subst, def_blk, kmap, conv, bpm, pbox, must_box):
    if (b >= nb):
        return must_box
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        mb1 = xa_air_h2l_scan_f64_uses_insts(insts, 0, al_len(insts), b, valtbl, subst, def_blk, kmap, pbox, must_box)
        term = xa_air_blk_term(blk)
        mb2 = (mb1 if (term is None) else (xa_air_h2l_mark_vars_stk(xa_air_term_args(term), subst, mb1) if al_num_eq(al_len(conv), 0) else xa_air_h2l_fp_mark_term(xa_air_term_args(term), b, subst, def_blk, conv, bpm, mb1)))
        return xa_air_h2l_scan_f64_uses_blks(blocks, al_wrap((b + 1)), nb, valtbl, subst, def_blk, kmap, conv, bpm, pbox, mb2)

# Subtract `must-box` variables from box-elision candidates to form the final `elide-box-set`.
def xa_air_h2l_build_elide_set(cands: XaAirLStrList, must_box: XaAirLStrSet, acc: XaAirLStrSet) -> XaAirLStrSet:
    if (cands is None):
        return acc
    else:
        v = head(cands)
        return xa_air_h2l_build_elide_set(tail(cands), must_box, (acc if (v in must_box) else map_put(acc, v, True)))

# For converted loop edges, preserve the same-block test even when substitution roots are not box candidates.
# local
def xa_air_h2l_single_def_blocks(blocks, b, nb, insts, i, n, acc):
    if (i < n):
        ds = xa_air_inst_dsts(al_vec_ref(insts, i))
        return xa_air_h2l_single_def_blocks(blocks, b, nb, insts, al_wrap((i + 1)), n, (map_put(acc, head(head(ds)), al_wrap((b - 1))) if (pairp(ds) and (tail(ds) is None)) else acc))
    elif (b >= nb):
        return acc
    else:
        v = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_h2l_single_def_blocks(blocks, al_wrap((b + 1)), nb, v, 0, al_len(v), acc)

# Compute the subset of box candidates whose uses can consume their unboxed representations.
# local
def xa_air_h2l_f64_elide_set(blocks, nb, valtbl, subst, kmap, conv, bpm, info):
    cands = nth(1, info)
    if (cands is None):
        return {}
    else:
        defs = (
            head(info)
            if al_num_eq(al_len(conv), 0)
            else xa_air_h2l_single_def_blocks(blocks, 0, nb, None, 0, 0, {})
        )
        mb = xa_air_h2l_scan_f64_uses_blks(blocks, 0, nb, valtbl, subst, defs, kmap, conv, bpm, nth(2, info), {})
        return xa_air_h2l_build_elide_set(cands, mb, {})

# Drop candidates used by an instruction or terminator of another block.
def xa_air_h2l_localf_prune(blocks, b, nb, cands):
    if (b >= nb):
        return cands
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        c1 = xa_air_h2l_localf_prune_insts(xa_air_blk_insts(blk), 0, b, cands)
        return xa_air_h2l_localf_prune(blocks, al_wrap((b + 1)), nb, (c1 if (term is None) else xa_air_h2l_localf_prune_ops(xa_air_term_args(term), b, c1)))

# Prune over one block's instruction operands.
def xa_air_h2l_localf_prune_insts(insts, i, b, cands):
    if (i >= al_len(insts)):
        return cands
    else:
        return xa_air_h2l_localf_prune_insts(insts, al_wrap((i + 1)), b, xa_air_h2l_localf_prune_ops(xa_air_inst_args(al_vec_ref(insts, i)), b, cands))

# Prune over an operand list (nested `blk-ref`/`sw-arm` arguments included).
def xa_air_h2l_localf_prune_ops(ops, b, cands):
    if (ops is None):
        return cands
    else:
        o = head(ops)
        if (not pairp(o)):
            return xa_air_h2l_localf_prune_ops(tail(ops), b, cands)
        elif al_eq(head(o), sym("var")):
            db = xa_sb_get_val(nth(1, o), cands)
            return xa_air_h2l_localf_prune_ops(tail(ops), b, (cands if ((db is None) or al_num_eq(db, b)) else map_del(cands, nth(1, o))))
        elif al_eq(head(o), sym("blk-ref")):
            return xa_air_h2l_localf_prune_ops(xa_append_fast(nth(2, o), tail(ops)), b, cands)
        elif al_eq(head(o), sym("sw-arm")):
            return xa_air_h2l_localf_prune_ops(cons(nth(2, o), tail(ops)), b, cands)
        else:
            return xa_air_h2l_localf_prune_ops(tail(ops), b, cands)

# Union of two `name -> raw` maps (entries of `b` win).
def xa_air_h2l_merge_maps(ks, b, a):
    if (ks is None):
        return a
    else:
        return xa_air_h2l_merge_maps(tail(ks), b, xa_sb_put(head(ks), xa_sb_get_val(head(ks), b), a))

# Map block names to their AIR-H parameter lists (edge positions -> target parameters).
def xa_air_h2l_fp_bparams(blocks, b, nb, acc):
    if (b >= nb):
        return acc
    else:
        blk = al_vec_ref(blocks, b)
        return xa_air_h2l_fp_bparams(blocks, al_wrap((b + 1)), nb, xa_sb_put(xa_air_blk_name(blk), xa_air_blk_params(blk), acc))

# True when an operand list holds only SSA variables.
def xa_air_h2l_fp_all_vars_p(ops):
    if (ops is None):
        return True
    elif al_eq(xa_air_v_op_tag(head(ops)), sym("var")):
        return xa_air_h2l_fp_all_vars_p(tail(ops))
    else:
        return None

# Unbox only arguments of unconditional jumps; a load on a conditional edge could execute on its untaken path.
# local
def xa_air_h2l_fp_edges_ok_p(edges, nps, blocks):
    if (edges is None):
        return True
    else:
        edge = head(edges)
        args = tail(edge)
        term = xa_air_blk_term(al_vec_ref(blocks, head(edge)))
        return (
            (
                (
                    xa_air_h2l_fp_edges_ok_p(tail(edges), nps, blocks)
                    if al_truthy(xa_air_h2l_fp_all_vars_p(args))
                    else None
                )
                if al_num_eq(xa_list_len(args), nps)
                else None
            )
            if al_equal(str(xa_air_term_op(term)), "jump")
            else None
        )

# Add a block's `val` parameters whose kind is `f64` to the candidate set.
def xa_air_h2l_fp_cand_params(ps, kmap, acc):
    if (ps is None):
        return acc
    else:
        p = head(ps)
        return xa_air_h2l_fp_cand_params(tail(ps), kmap, (
            xa_sb_put(nth(0, p), True, acc)
            if (al_equal(str(nth(1, p)), "val") and al_equal(xa_sb_get_val(nth(0, p), kmap), "f64"))
            else acc
        ))

# Candidate parameters of non-entry, non-handler `loop-header` blocks that no instruction operand names, that only
# unconditional `jump`s enter, and whose incoming edges all pass one variable per parameter.
# local
def xa_air_h2l_fp_cands(blocks, b, nb, emap, irefs, kmap, acc):
    if (b >= nb):
        return acc
    else:
        blk = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk)
        ps = xa_air_blk_params(blk)
        attrs = xa_air_blk_attrs(blk)
        edges = xa_sb_get_val(bname, emap)
        ok = (
            (
                (
                    (
                        (
                            xa_air_h2l_fp_edges_ok_p(edges, xa_list_len(ps), blocks)
                            if (xa_sb_get_val(bname, irefs) is None)
                            else None
                        )
                        if (not al_truthy(xa_air_v_has_attr_p(attrs, "handler")))
                        else None
                    )
                    if al_truthy(xa_air_v_has_attr_p(attrs, "loop-header"))
                    else None
                )
                if pairp(edges)
                else None
            )
            if pairp(ps)
            else None
        )
        return xa_air_h2l_fp_cands(blocks, al_wrap((b + 1)), nb, emap, irefs, kmap, (xa_air_h2l_fp_cand_params(ps, kmap, acc) if al_truthy(ok) else acc))

# Mark every candidate variable occurring anywhere in an operand stack (nested `blk-ref`/`sw-arm` included) as bad.
def xa_air_h2l_fp_bad_ops(stk, cands, bad):
    if (stk is None):
        return bad
    else:
        o = head(stk)
        rem = tail(stk)
        if (not pairp(o)):
            return xa_air_h2l_fp_bad_ops(rem, cands, bad)
        elif al_eq(head(o), sym("var")):
            return xa_air_h2l_fp_bad_ops(rem, cands, (xa_sb_put(nth(1, o), True, bad) if al_truthy(xa_sb_has_p(nth(1, o), cands)) else bad))
        elif al_eq(head(o), sym("blk-ref")):
            return xa_air_h2l_fp_bad_ops(xa_append_fast(nth(2, o), rem), cands, bad)
        elif al_eq(head(o), sym("sw-arm")):
            return xa_air_h2l_fp_bad_ops(cons(nth(2, o), rem), cands, bad)
        else:
            return xa_air_h2l_fp_bad_ops(rem, cands, bad)

# A candidate operand of a binary f64 op stays raw only when the other operand is known f64 (else the op's cold
# runtime fallback would need the box).
def xa_air_h2l_fp_bin_opnd(opnd, other, other_orig, cands, kmap, bad):
    if (al_eq(xa_air_v_op_tag(opnd), sym("var")) and
        al_truthy(xa_sb_has_p(xa_air_v_op_arg1(opnd), cands)) and
        (not (al_truthy(xa_air_h2l_op_is_kind_p(other, kmap, "f64")) or
            al_truthy(xa_air_h2l_op_is_kind_p(other_orig, kmap, "f64"))))):
        return xa_sb_put(xa_air_v_op_arg1(opnd), True, bad)
    else:
        return bad

# Scan one block's instructions: candidates are fine as inline f64 consumer operands, bad anywhere else.
def xa_air_h2l_fp_scan_insts(insts, i, n, subst, valtbl, cands, kmap, bad):
    if (i >= n):
        return bad
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        orig_args = xa_air_inst_args(ins)
        args = xa_air_h2l_subst_ops(orig_args, subst)
        ck = (
            sym("skip")
            if al_equal(op, "h.refine")
            else xa_air_h2l_is_f64_consumer_op_p(op, args, xa_air_inst_dsts(ins), xa_air_inst_attrs(ins), valtbl)
        )
        nbad = (bad if (al_eq(ck, sym("skip")) or
            al_eq(ck, sym("unbox")) or
            al_eq(ck, sym("sqrt")) or
            al_eq(ck, sym("f64-to-str"))) else (xa_air_h2l_fp_bin_opnd(nth(2, args), nth(1, args), nth(1, orig_args), cands, kmap, xa_air_h2l_fp_bin_opnd(nth(1, args), nth(2, args), nth(2, orig_args), cands, kmap, bad)) if al_eq(ck, sym("bin")) else xa_air_h2l_fp_bad_ops(args, cands, bad)))
        return xa_air_h2l_fp_scan_insts(insts, al_wrap((i + 1)), n, subst, valtbl, cands, kmap, nbad)

# Record the edge uses of one `blk-ref`: a candidate passed to a candidate parameter depends on it, to anything
# else it is bad. Returns `(bad . deps)`.
def xa_air_h2l_fp_edge_uses(args, qs, cands, bad, deps):
    if (args is None):
        return cons(bad, deps)
    else:
        a = head(args)
        q = (head(qs) if pairp(qs) else None)
        v = (xa_air_v_op_arg1(a) if al_eq(xa_air_v_op_tag(a), sym("var")) else None)
        if ((v is None) or (not al_truthy(xa_sb_has_p(v, cands)))):
            return xa_air_h2l_fp_edge_uses(tail(args), (tail(qs) if pairp(qs) else None), cands, bad, deps)
        elif (pairp(q) and al_truthy(xa_sb_has_p(nth(0, q), cands))):
            return xa_air_h2l_fp_edge_uses(tail(args), tail(qs), cands, bad, xa_sb_put(v, cons(nth(0, q), xa_sb_get_val(v, deps)), deps))
        else:
            return xa_air_h2l_fp_edge_uses(tail(args), (tail(qs) if pairp(qs) else None), cands, xa_sb_put(v, True, bad), deps)

# Scan terminator operands: edges via `xa-air-h2l-fp-edge-uses`, a lone candidate under `ret` is fine, anything else
# bad. Returns `(bad . deps)`.
def xa_air_h2l_fp_scan_term(ops, cands, bpm, bad, deps):
    if (ops is None):
        return cons(bad, deps)
    else:
        o = head(ops)
        if (pairp(o) and al_eq(head(o), sym("blk-ref"))):
            r = xa_air_h2l_fp_edge_uses(nth(2, o), xa_sb_get_val(nth(1, o), bpm), cands, bad, deps)
            return xa_air_h2l_fp_scan_term(tail(ops), cands, bpm, head(r), tail(r))
        elif (pairp(o) and al_eq(head(o), sym("sw-arm"))):
            return xa_air_h2l_fp_scan_term(cons(nth(2, o), tail(ops)), cands, bpm, bad, deps)
        else:
            return xa_air_h2l_fp_scan_term(tail(ops), cands, bpm, xa_air_h2l_fp_bad_ops([o], cands, bad), deps)

# Scan every block for candidate uses, returning `((bad . deps) . rets)` where `rets` holds the candidates a
# single-value `ret` returns.
def xa_air_h2l_fp_scan_blks(blocks, b, nb, subst, valtbl, cands, kmap, bpm, bad, deps, rets):
    if (b >= nb):
        return cons(cons(bad, deps), rets)
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        bad1 = xa_air_h2l_fp_scan_insts(insts, 0, al_len(insts), subst, valtbl, cands, kmap, bad)
        term = xa_air_blk_term(blk)
        targs = (None if (term is None) else xa_air_h2l_subst_ops(xa_air_term_args(term), subst))
        top = ("" if (term is None) else str(xa_air_term_op(term)))
        ret1 = (
            al_equal(top, "ret") and
            (
                pairp(targs) and
                (al_bool((tail(targs) is None)) and al_eq(xa_air_v_op_tag(head(targs)), sym("var")))
            )
        )
        r = (cons(bad1, deps) if (term is None) else (cons(bad1, deps) if al_truthy(ret1) else (xa_air_h2l_fp_scan_term(targs, cands, bpm, bad1, deps) if (al_equal(top, "jump") or al_equal(top, "br") or al_equal(top, "switch")) else cons(xa_air_h2l_fp_bad_ops(targs, cands, bad1), deps))))
        return xa_air_h2l_fp_scan_blks(blocks, al_wrap((b + 1)), nb, subst, valtbl, cands, kmap, bpm, head(r), tail(r), (xa_sb_put(xa_air_v_op_arg1(head(targs)), True, rets) if al_truthy(ret1) else rets))

# Candidates that are neither bad nor (transitively) passed to a dropped candidate parameter.
def xa_air_h2l_fp_keep(names, bad, deps, acc):
    if (names is None):
        return acc
    else:
        return xa_air_h2l_fp_keep(tail(names), bad, deps, (acc if al_truthy(xa_sb_has_p(head(names), bad)) else xa_sb_put(head(names), True, acc)))

# Drop every kept candidate with a dependency outside the kept set; returns `(set . changed)`.
def xa_air_h2l_fp_prune(names, deps, keep, changed):
    if (names is None):
        return cons(keep, changed)
    else:
        v = head(names)
        ds = xa_sb_get_val(v, deps)
        ok = xa_air_h2l_fp_all_in_p(ds, keep)
        if (al_truthy(ok) or (not al_truthy(xa_sb_has_p(v, keep)))):
            return xa_air_h2l_fp_prune(tail(names), deps, keep, changed)
        else:
            return xa_air_h2l_fp_prune(tail(names), deps, map_del(keep, v), True)

# True when every name of a list is in set `m`.
def xa_air_h2l_fp_all_in_p(xs, m):
    if (xs is None):
        return True
    elif al_truthy(xa_sb_has_p(head(xs), m)):
        return xa_air_h2l_fp_all_in_p(tail(xs), m)
    else:
        return None

# Iterate `xa-air-h2l-fp-prune` to its fixpoint (each pass removes at least one name, so it terminates).
def xa_air_h2l_fp_prune_fix(deps, keep):
    r = xa_air_h2l_fp_prune(map_keys(keep), deps, keep, None)
    if al_truthy(tail(r)):
        return xa_air_h2l_fp_prune_fix(deps, head(r))
    else:
        return head(r)

# Selected parameters that need a memo: those returned by a `ret`, and (transitively) those passed to one that does.
def xa_air_h2l_fp_memo_fix(names, deps, keep, memo):
    r = xa_air_h2l_fp_memo_pass(names, deps, keep, memo, None)
    if al_truthy(tail(r)):
        return xa_air_h2l_fp_memo_fix(names, deps, keep, head(r))
    else:
        return head(r)

# One propagation pass of `xa-air-h2l-fp-memo-fix`; returns `(memo . changed)`.
def xa_air_h2l_fp_memo_pass(names, deps, keep, memo, changed):
    if (names is None):
        return cons(memo, changed)
    else:
        v = head(names)
        if (al_truthy(xa_sb_has_p(v, memo)) or
            (not al_truthy(xa_sb_has_p(v, keep))) or
            (not al_truthy(xa_air_h2l_fp_any_in_p(xa_sb_get_val(v, deps), memo)))):
            return xa_air_h2l_fp_memo_pass(tail(names), deps, keep, memo, changed)
        else:
            return xa_air_h2l_fp_memo_pass(tail(names), deps, keep, xa_sb_put(v, True, memo), True)

# True when some name of a list is in set `m`.
def xa_air_h2l_fp_any_in_p(xs, m):
    if (xs is None):
        return None
    elif al_truthy(xa_sb_has_p(head(xs), m)):
        return True
    else:
        return xa_air_h2l_fp_any_in_p(tail(xs), m)

# Kept members of a candidate set.
def xa_air_h2l_fp_only_kept(names, keep, acc):
    if (names is None):
        return acc
    else:
        return xa_air_h2l_fp_only_kept(tail(names), keep, (xa_sb_put(head(names), True, acc) if al_truthy(xa_sb_has_p(head(names), keep)) else acc))

# The loop-carried f64 parameters to unbox and the subset needing a memo. Build the block-parameter index only
# when at least one candidate needs edge-use analysis.
# local
def xa_air_h2l_fp_select(blocks, nb, escan, kmap, subst, valtbl):
    cands = xa_air_h2l_fp_cands(blocks, 1, nb, head(escan), tail(escan), kmap, {})
    if al_num_eq(al_len(cands), 0):
        return [cands, {}, None]
    else:
        bpm = xa_air_h2l_fp_bparams(blocks, 0, nb, {})
        r = xa_air_h2l_fp_scan_blks(blocks, 0, nb, subst, valtbl, cands, kmap, bpm, {}, {}, {})
        deps = tail(head(r))
        keep = xa_air_h2l_fp_prune_fix(deps, xa_air_h2l_fp_keep(map_keys(cands), head(head(r)), deps, {}))
        names = map_keys(keep)
        return [
            keep,
            xa_air_h2l_fp_memo_fix(names, deps, keep, xa_air_h2l_fp_only_kept(map_keys(tail(r)), keep, {})),
            bpm
        ]

# Assign fresh raw `f64` names (and memo `val` names where `memo` asks) to each selected parameter: returns
# `((conv . seed) . st)` with `conv`: name -> (raw . memo-or-nil) and `seed`: name -> raw (the `f64-unbox-map` every
# block starts with).
def xa_air_h2l_fp_names(names, memo, conv, seed, st):
    if (names is None):
        return cons(cons(conv, seed), st)
    else:
        rr = xa_air_h2l_fresh_val(st)
        mr = (
            xa_air_h2l_fresh_val(tail(rr))
            if al_truthy(xa_sb_has_p(head(names), memo))
            else cons(None, tail(rr))
        )
        return xa_air_h2l_fp_names(tail(names), memo, xa_sb_put(head(names), cons(head(rr), head(mr)), conv), xa_sb_put(head(names), head(rr), seed), tail(mr))

# Rewrite a block's parameters: each selected one becomes its raw `f64` parameter, and the memo `val` parameters are
# appended in order.
def xa_air_h2l_fp_block_params(ps, conv, pacc, macc):
    if (ps is None):
        return xa_append_fast(reverse(pacc), reverse(macc))
    else:
        p = head(ps)
        c = xa_sb_get_val(nth(0, p), conv)
        if (c is None):
            return xa_air_h2l_fp_block_params(tail(ps), conv, cons(p, pacc), macc)
        else:
            return xa_air_h2l_fp_block_params(tail(ps), conv, cons([head(c), "f64", None], pacc), (macc if (tail(c) is None) else cons([tail(c), "val", None], macc)))

# Raw f64 operand and (when `want-memo`) memo operand for edge argument `a` into a selected parameter: a selected
# parameter forwards its own pair; a value with a live unboxed register passes it (memo `nil` when its box was elided,
# else the box); any other (known f64) value is loaded. Returns `((raw . memo) . st)`.
def xa_air_h2l_fp_edge_arg(a, conv, want_memo, st):
    v = xa_air_v_op_arg1(a)
    c = xa_sb_get_val(v, conv)
    uv = xa_sb_get_val(v, xa_air_h2l_st_f64map(st))
    if (not (c is None)):
        return cons(cons([sym("var"), head(c)], ([sym("var"), tail(c)] if al_truthy(want_memo) else None)), st)
    elif ((not (uv is None)) and al_truthy(xa_sb_has_p(v, xa_air_h2l_st_elidebox(st)))):
        if al_truthy(want_memo):
            nr = xa_air_h2l_emit_fresh("val", "h.const", [[sym("imm-nil")]], st)
            return cons(cons([sym("var"), uv], [sym("var"), head(nr)]), tail(nr))
        else:
            return cons(cons([sym("var"), uv], None), st)
    elif (not (uv is None)):
        return cons(cons([sym("var"), uv], a), st)
    else:
        lr = xa_air_h2l_emit_fresh("f64", "l.load", [[sym("imm-type"), "f64"], a, [sym("imm-i"), 3]], st)
        return cons(cons([sym("var"), head(lr)], a), tail(lr))

# Rewrite the arguments of one edge into a block with selected parameters (memo arguments appended in order).
# Returns `(args . st)`.
def xa_air_h2l_fp_edge_args(args, qs, conv, racc, macc, st):
    if (args is None):
        return cons(xa_append_fast(reverse(racc), reverse(macc)), st)
    else:
        a = head(args)
        q = (head(qs) if pairp(qs) else None)
        if (pairp(q) and al_truthy(xa_sb_has_p(nth(0, q), conv))):
            wm = al_bool((not (tail(xa_sb_get_val(nth(0, q), conv)) is None)))
            r = xa_air_h2l_fp_edge_arg(a, conv, wm, st)
            return xa_air_h2l_fp_edge_args(tail(args), tail(qs), conv, cons(head(head(r)), racc), (cons(tail(head(r)), macc) if al_truthy(wm) else macc), tail(r))
        else:
            return xa_air_h2l_fp_edge_args(tail(args), (tail(qs) if pairp(qs) else None), conv, cons(a, racc), macc, st)

# Rewrite the `blk-ref`/`sw-arm` operands of a terminator for targets with selected parameters. Returns `(ops . st)`.
def xa_air_h2l_fp_term_ops(ops, conv, bpm, acc, st):
    if (ops is None):
        return cons(reverse(acc), st)
    else:
        o = head(ops)
        if (pairp(o) and al_eq(head(o), sym("blk-ref"))):
            r = xa_air_h2l_fp_edge_args(nth(2, o), xa_sb_get_val(nth(1, o), bpm), conv, None, None, st)
            return xa_air_h2l_fp_term_ops(tail(ops), conv, bpm, cons([sym("blk-ref"), nth(1, o), head(r)], acc), tail(r))
        elif (pairp(o) and
            al_eq(head(o), sym("sw-arm")) and
            pairp(nth(2, o)) and
            al_eq(head(nth(2, o)), sym("blk-ref"))):
            b = nth(2, o)
            r = xa_air_h2l_fp_edge_args(nth(2, b), xa_sb_get_val(nth(1, b), bpm), conv, None, None, st)
            return xa_air_h2l_fp_term_ops(tail(ops), conv, bpm, cons([sym("sw-arm"), nth(1, o), [sym("blk-ref"), nth(1, b), head(r)]], acc), tail(r))
        else:
            return xa_air_h2l_fp_term_ops(tail(ops), conv, bpm, cons(o, acc), st)

# Close the current block with a (substituted) terminator, unboxing edges into selected parameters; a `ret` of a
# selected parameter returns its memo box when present and boxes the raw value otherwise.
def xa_air_h2l_fp_close(term, conv, bpm, st):
    top = str(xa_air_term_op(term))
    targs = xa_air_term_args(term)
    src = xa_air_term_src(term)
    tattrs = xa_air_term_attrs(term)
    c = (
        xa_sb_get_val(xa_air_v_op_arg1(head(targs)), conv)
        if (al_equal(top, "ret") and
            pairp(targs) and
            (tail(targs) is None) and
            al_eq(xa_air_v_op_tag(head(targs)), sym("var")))
        else None
    )
    if (not (c is None)):
        wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[sym("var"), tail(c)]], st)
        cr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
        brb = xa_air_h2l_fresh_blk(tail(cr))
        brr = xa_air_h2l_fresh_blk(tail(brb))
        st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), head(brb), None, head(brr), None, src), tail(brr))
        st2 = xa_air_h2l_close_blk(xa_air_mk_term("ret", [[sym("var"), tail(c)]], src, tattrs), xa_air_h2l_open_blk(head(brr), None, None, st1))
        bxr = xa_air_h2l_box_f64_to(head(c), None, None, None, xa_air_h2l_open_blk(head(brb), None, None, st2))
        return xa_air_h2l_close_blk(xa_air_mk_term("ret", [[sym("var"), head(bxr)]], src, tattrs), tail(bxr))
    elif (al_equal(top, "jump") or al_equal(top, "br") or al_equal(top, "switch")):
        r = xa_air_h2l_fp_term_ops(targs, conv, bpm, None, st)
        return xa_air_h2l_close_blk(xa_air_mk_term(xa_air_term_op(term), head(r), src, tattrs), tail(r))
    else:
        return xa_air_h2l_close_blk(term, st)

# Lower all AIR-H instructions in a block's instruction vector sequentially into AIR-L.
def xa_air_h2l_insts_loop(insts, i, n, valtbl, blocks, st):
    if (i >= n):
        return st
    else:
        return xa_air_h2l_insts_loop(insts, al_wrap((i + 1)), n, valtbl, blocks, xa_air_h2l_inst(al_vec_ref(insts, i), valtbl, blocks, st))

# Lower every basic block of a function from AIR-H to AIR-L, resetting `f64-unbox-map` per block (to the raw
# registers of unboxed f64 parameters, `fp` = `(conv seed bpm)` or nil) and substituting terminator operands.
def xa_air_h2l_blks_loop(blocks, b, nb, valtbl, fp, seed, st):
    if (b >= nb):
        return st
    else:
        blk = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk)
        bparams0 = xa_air_blk_params(blk)
        bparams = (bparams0 if (fp is None) else xa_air_h2l_fp_block_params(bparams0, nth(0, fp), None, None))
        battrs = xa_air_blk_attrs(blk)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        st1 = xa_air_h2l_st_set_f64map(xa_air_h2l_open_blk(bname, bparams, battrs, xa_air_h2l_vs_enter(b, st)), seed)
        vs1 = xa_air_h2l_st_vs(st1)
        fz = (None if (vs1 is None) else xa_sb_get_val(b, vs1[7]))
        if (not (fz is None)):
            return xa_air_h2l_blks_loop(blocks, al_wrap((b + 1)), nb, valtbl, fp, seed, xa_air_h2l_st_set_subst(xa_air_h2l_emit_is_br(fz, xa_air_h2l_vs_leave(b, xa_air_h2l_insts_loop(insts, 0, al_wrap((al_len(insts) - 1)), valtbl, blocks, st1))), xa_air_h2l_st_subst(st)))
        else:
            return xa_air_h2l_blks_loop_term(blocks, b, nb, valtbl, fp, seed, insts, term, st1, st)

# Lower block `b`'s instructions and its own terminator (the unfused path of `xa-air-h2l-blks-loop`), then continue.
def xa_air_h2l_blks_loop_term(blocks, b, nb, valtbl, fp, seed, insts, term, st1, st):
    st2 = xa_air_h2l_vs_leave(b, xa_air_h2l_insts_loop(insts, 0, al_len(insts), valtbl, blocks, st1))
    nterm = (
        None
        if (term is None)
        else xa_air_mk_term(
            xa_air_term_op(term),
            xa_air_h2l_subst_ops(xa_air_term_args(term), xa_air_h2l_st_subst(st2)),
            xa_air_term_src(term),
            xa_air_term_attrs(term)
        )
    )
    return xa_air_h2l_blks_loop(blocks, al_wrap((b + 1)), nb, valtbl, fp, seed, xa_air_h2l_st_set_subst((
        xa_air_h2l_close_blk(nterm, st2)
        if ((fp is None) or (nterm is None))
        else xa_air_h2l_fp_close(nterm, nth(0, fp), nth(2, fp), st2)
    ), xa_air_h2l_st_subst(st)))

# Append all deferred per-function shared cold trap blocks at the end of the lowered function.
def xa_air_h2l_emit_shared_trap_blks(ents, st):
    if (ents is None):
        return st
    else:
        e = head(ents)
        return xa_air_h2l_emit_shared_trap_blks(tail(ents), xa_air_h2l_emit_trap_blk(head(tail(e)), head(e), tail(tail(e)), st))

# Root SSA name of a `var` operand through the refine/check substitution map, else nil.
def xa_air_h2l_vs_root(op, subst):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_air_h2l_resolve_var(xa_air_v_op_arg1(op), subst, 0)
    else:
        return None

# Constant non-negative index `k` of an element-read index operand (a raw `i64` immediate or a constant fixnum).
def xa_air_h2l_vs_const_idx(io, valtbl, blocks):
    is_i64 = al_equal(xa_air_v_op_type(io, valtbl), "i64")
    return xa_air_h2l_const_nonneg_idx(io, is_i64, (None if al_truthy(is_i64) else xa_air_h2l_const_fixnum(io, valtbl, blocks)), 268435454)

# True for the runtime length routines of a vector family whose result is the element count the header stores at
# +3: exactly the quantity `vec-len`/`len` return and every element bounds check compares against.
def xa_air_h2l_vs_tlen_rt_p(cn):
    return (
        al_equal(cn, "rt_b_vec_len") or
        (
            al_equal(cn, "rt_b_f64_vec_len") or
            (
                al_equal(cn, "rt_b_i64_vec_len") or
                (
                    al_equal(cn, "rt_b_f32_vec_len") or
                    (al_equal(cn, "rt_b_i32_vec_len") or al_equal(cn, "rt_b_u8_vec_len"))
                )
            )
        )
    )

# Kind a length routine verifies before returning the count, as the short tag the length keys carry: "gen" for
# polymorphic `len` (which accepts strings, lists and maps and verifies no vector kind at all) and one tag per
# vector family. Nil for anything that is not a length routine. Keys are partitioned by this tag so a length a
# dominating read produced under one kind never stands in for a read that must still verify a different one.
def xa_air_h2l_vs_len_kt(cn):
    if al_equal(cn, "rt_b_len"):
        return "gen"
    elif al_equal(cn, "rt_b_vec_len"):
        return "vec"
    elif al_equal(cn, "rt_b_f64_vec_len"):
        return "f64v"
    elif al_equal(cn, "rt_b_i64_vec_len"):
        return "i64v"
    elif al_equal(cn, "rt_b_f32_vec_len"):
        return "f32v"
    elif al_equal(cn, "rt_b_i32_vec_len"):
        return "i32v"
    elif al_equal(cn, "rt_b_u8_vec_len"):
        return "u8v"
    else:
        return None

# Verified kind of a length-read descriptor tag, else nil for the element-read and `h.vec.new` tags. `h.vec.len`
# ("L") verifies the plain vector kind exactly as `rt_b_vec_len` ("Nvec") does, so both carry "vec".
def xa_air_h2l_vs_tag_kt(tag):
    if al_equal(tag, "L"):
        return "vec"
    elif al_equal(tag, "Ngen"):
        return "gen"
    elif al_equal(tag, "Nvec"):
        return "vec"
    elif al_equal(tag, "Nf64v"):
        return "f64v"
    elif al_equal(tag, "Ni64v"):
        return "i64v"
    elif al_equal(tag, "Nf32v"):
        return "f32v"
    elif al_equal(tag, "Ni32v"):
        return "i32v"
    elif al_equal(tag, "Nu8v"):
        return "u8v"
    else:
        return None

# Kind tags of the typed length families, in key order: the facts a polymorphic `len` may soundly reuse, since
# each one was established by a routine that proved its vector kind before returning the element count.
def xa_air_h2l_vs_kind_tags():
    return ["vec", "f64v", "i64v", "f32v", "i32v", "u8v"]

# True for the runtime element-read routines of a typed vector: a completed read proves the stored count
# exceeds the index (unlike `rt_b_at` on a list, which yields nil past the end).
def xa_air_h2l_vs_tref_rt_p(cn):
    return (
        al_equal(cn, "rt_b_f64_vec_ref") or
        (
            al_equal(cn, "rt_b_i64_vec_ref") or
            (
                al_equal(cn, "rt_b_f32_vec_ref") or
                (al_equal(cn, "rt_b_i32_vec_ref") or al_equal(cn, "rt_b_u8_vec_ref"))
            )
        )
    )

# Constant negative index `k` (`-1` = last element) of an element-read index operand, else nil. Only `vec-ref`
# and the typed `*-vec-ref` routines resolve a negative index against the length, so only they use this.
def xa_air_h2l_vs_neg_idx(io, valtbl, blocks):
    is_i64 = al_equal(xa_air_v_op_type(io, valtbl), "i64")
    k = (xa_air_v_op_arg1(io) if (al_truthy(is_i64) and al_eq(xa_air_v_op_tag(io), sym("imm-i"))) else (None if al_truthy(is_i64) else (lambda c: (tail(c) if pairp(c) else None))(xa_air_h2l_const_fixnum(io, valtbl, blocks))))
    if (numberp(k) and (f64p(k) is None) and (k < 0) and (k > -268435454)):
        return k
    else:
        return None

# Vector-read descriptor `(tag root k)` of a single-destination AIR-H instruction: "L" `h.vec.len`, "N<kind>" a
# length routine tagged with the kind it verifies ("Ngen" polymorphic `rt_b_len`, "Nvec", "Nf64v", "Ni64v",
# "Nf32v", "Ni32v", "Nu8v"), "R" constant-index `h.vec.ref`, "A" constant-index `rt_b_at`, "T" constant-index
# typed `rt_b_*_vec_ref`, "G" negative constant-index `vec-ref` / typed `*-vec-ref`, "V" `h.vec.new`
# (root = its result, k = its length).
def xa_air_h2l_vs_desc(op, ins, subst, valtbl, blocks):
    if (not (al_equal(op, "call.rt") or al_truthy(string_eq_at(op, 0, "h.vec.")))):
        return None
    else:
        args = xa_air_inst_args(ins)
        dsts = xa_air_inst_dsts(ins)
        if ((not pairp(dsts)) or pairp(tail(dsts)) or (not al_equal(xa_air_v_dst_type(head(dsts)), "val"))):
            return None
        elif al_equal(op, "h.vec.len"):
            r = (xa_air_h2l_vs_root(head(args), subst) if pairp(args) else None)
            if (r is None):
                return None
            else:
                return ["L", r, None]
        elif al_equal(op, "h.vec.ref"):
            if (pairp(args) and pairp(tail(args))):
                r = xa_air_h2l_vs_root(head(args), subst)
                k = xa_air_h2l_vs_const_idx(nth(1, args), valtbl, blocks)
                if (r is None):
                    return None
                elif (not (k is None)):
                    return ["R", r, k]
                else:
                    nk = xa_air_h2l_vs_neg_idx(nth(1, args), valtbl, blocks)
                    if (nk is None):
                        return None
                    else:
                        return ["G", r, nk]
            else:
                return None
        elif al_equal(op, "h.vec.new"):
            return ["V", head(head(dsts)), xa_list_len(args)]
        elif (al_equal(op, "call.rt") and pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))):
            cn = str(xa_air_v_op_arg1(head(args)))
            if ((not (xa_air_h2l_vs_len_kt(cn) is None)) and al_num_eq(xa_list_len(args), 2)):
                r = xa_air_h2l_vs_root(nth(1, args), subst)
                if (r is None):
                    return None
                else:
                    return [("N" + xa_air_h2l_vs_len_kt(cn)), r, None]
            elif (al_equal(cn, "rt_b_at") and al_num_eq(xa_list_len(args), 3)):
                r = xa_air_h2l_vs_root(nth(1, args), subst)
                k = xa_air_h2l_vs_const_idx(nth(2, args), valtbl, blocks)
                if ((r is None) or (k is None)):
                    return None
                else:
                    return ["A", r, k]
            elif (al_truthy(xa_air_h2l_vs_tref_rt_p(cn)) and al_num_eq(xa_list_len(args), 3)):
                r = xa_air_h2l_vs_root(nth(1, args), subst)
                k = xa_air_h2l_vs_const_idx(nth(2, args), valtbl, blocks)
                if (r is None):
                    return None
                elif (not (k is None)):
                    return ["T", r, k]
                else:
                    nk = xa_air_h2l_vs_neg_idx(nth(2, args), valtbl, blocks)
                    if (nk is None):
                        return None
                    else:
                        return ["G", r, nk]
            else:
                return None
        else:
            return None

# In-place FBIP updates disable vector read reuse, but not length facts or header-subtag checks.
def xa_air_h2l_vs_fbip_p(op, args):
    return al_or(
        (string_eq_at(op, al_wrap((al_len(op) - 6)), ".reuse") if (al_len(op) >= 6) else None),
        lambda: (
            (
                (
                    string_eq_at(str(xa_air_v_op_arg1(head(args))), 0, "rt_fbip_")
                    if al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))
                    else None
                )
                if pairp(args)
                else None
            )
            if al_equal(op, "call.rt")
            else None
        )
    )

# Read-key string of descriptor tag `tag` on `root` (with constant index `k` for element reads).
def xa_air_h2l_vs_key(tag, root, k):
    if (k is None):
        return xa_cat3(tag, "|", root)
    else:
        return xa_cat5(tag, "|", root, "|", str(k))

# Defining AIR-H instruction of SSA value `vn` (via the value table), or nil for parameters and unknown values.
def xa_air_h2l_vs_def_inst(vn, valtbl, blocks):
    ve = xa_air_v_val_entry(vn, valtbl)
    vb = (nth(3, ve) if pairp(ve) else None)
    vi = (head(tail(tail(tail(tail(ve))))) if pairp(ve) else None)
    if ((ve is None) or
        (not numberp(vb)) or
        (not numberp(vi)) or
        (vb < 0) or
        (vi < 0) or
        (vb >= al_len(blocks))):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, vb))
        if (vi >= al_len(insts)):
            return None
        else:
            return al_vec_ref(insts, vi)

# Relation of a comparison opcode on fixnums as 'ge/'gt/'le/'lt/'eq, else nil.
def xa_air_h2l_vs_rel(op):
    if (al_equal(op, "h.fx.ge") or al_equal(op, "h.ge")):
        return sym("ge")
    elif (al_equal(op, "h.fx.gt") or al_equal(op, "h.gt")):
        return sym("gt")
    elif (al_equal(op, "h.fx.le") or al_equal(op, "h.le")):
        return sym("le")
    elif (al_equal(op, "h.fx.lt") or al_equal(op, "h.lt")):
        return sym("lt")
    elif (al_equal(op, "h.fx.eq") or al_equal(op, "h.num.eq") or al_equal(op, "h.eq")):
        return sym("eq")
    else:
        return None

# Relation with its operands swapped.
def xa_air_h2l_vs_flip(rel):
    if al_eq(rel, sym("ge")):
        return sym("le")
    elif al_eq(rel, sym("gt")):
        return sym("lt")
    elif al_eq(rel, sym("le")):
        return sym("ge")
    elif al_eq(rel, sym("lt")):
        return sym("gt")
    else:
        return rel

# Raise the proven minimum length of `root` in `ml` to `n` (bounds below 1 prove nothing).
def xa_air_h2l_vs_raise(root, n, ml):
    old = xa_sb_get_val(root, ml)
    if ((n < 1) or ((not (old is None)) and (old >= n))):
        return ml
    else:
        return xa_sb_put(root, n, ml)

# Key of the exact-length fact of `root` under verified kind `kt` in the length-fact map (`E|<kt>|<root>`): the
# length read of `root` on this edge is exactly `N`, not merely at least `N`, and the routine that proved it
# verified kind `kt`. Partitioning by kind keeps a fact a polymorphic `len` (or one vector family) established
# from folding a read that must still verify a different kind. `P|` and `A|` (`at` reads) share the same map.
def xa_air_h2l_vs_exact_key(root, kt):
    return xa_cat4("E|", kt, "|", root)

# Record `length(root) == n` as verified under kind `kt` (a `len == N` branch edge, or the exact size of an
# `h.vec.new`). A later contradictory fact of the same kind simply replaces this one: it dominates, and two
# different exact lengths of one value make the code holding both unreachable.
def xa_air_h2l_vs_set_exact(root, kt, n, ml):
    if ((root is None) or (kt is None) or (n < 0)):
        return ml
    else:
        return xa_sb_put(xa_air_h2l_vs_exact_key(root, kt), n, ml)

# Exact length proven for `root` under verified kind `kt`, else nil.
def xa_air_h2l_vs_exact_get(root, kt, ml):
    if ((root is None) or (kt is None)):
        return None
    else:
        return xa_sb_get_val(xa_air_h2l_vs_exact_key(root, kt), ml)

# Exact length proven for `root` under any kind in `kts`, else nil. Only a read whose own verification is implied
# by the fact's kind may use this: a fact of any vector family proves both the kind and the element count a
# polymorphic `len` would return, and every negative constant index resolves against that same count once the
# read's own kind check has passed.
def xa_air_h2l_vs_exact_any(root, kts, ml):
    if ((root is None) or (kts is None)):
        return None
    else:
        v = xa_air_h2l_vs_exact_get(root, head(kts), ml)
        if (v is None):
            return xa_air_h2l_vs_exact_any(root, tail(kts), ml)
        else:
            return v

# Exact length of `root` proven under any kind: the polymorphic fact first, then each vector family's. Only a read
# whose own verification the fact's kind implies may use it: every family's fact proves both the kind and the
# element count `len` returns, and a negative constant index resolves against that count once the read's own kind
# check has passed.
def xa_air_h2l_vs_exact_any_kind(root, ml):
    g = xa_air_h2l_vs_exact_get(root, "gen", ml)
    if (g is None):
        return xa_air_h2l_vs_exact_any(root, xa_air_h2l_vs_kind_tags(), ml)
    else:
        return g

# Minimum length implied by `len REL k` having truth value `truth` (nil when it bounds nothing from below).
def xa_air_h2l_vs_bound(rel, truth, k):
    if (al_truthy(truth) and (al_eq(rel, sym("ge")) or al_eq(rel, sym("eq")))):
        return k
    elif (al_truthy(truth) and al_eq(rel, sym("gt"))):
        return al_wrap((k + 1))
    elif ((not al_truthy(truth)) and al_eq(rel, sym("lt"))):
        return k
    elif ((not al_truthy(truth)) and al_eq(rel, sym("le"))):
        return al_wrap((k + 1))
    else:
        return None

# Add the length facts of branch condition `c-op` taking value `truth`: a comparison of a length read (`lenof` maps
# length-read results to `(root . kind)`, the value read and the kind that read verified) with a fixnum constant
# raises the minimum length, and a true `len == N` edge also pins the exact length under that kind (which folds
# later length reads verifying the same kind, and proves constant indices in bounds).
def xa_air_h2l_vs_cond_fact(c_op, truth, valtbl, blocks, lenof, ml):
    ins = (
        xa_air_h2l_vs_def_inst(xa_air_v_op_arg1(c_op), valtbl, blocks)
        if al_eq(xa_air_v_op_tag(c_op), sym("var"))
        else None
    )
    if (ins is None):
        return ml
    else:
        rel = xa_air_h2l_vs_rel(str(xa_air_inst_op(ins)))
        args = xa_air_inst_args(ins)
        if ((rel is None) or (not al_num_eq(xa_list_len(args), 2))):
            return ml
        else:
            a = nth(0, args)
            b = nth(1, args)
            ra = (xa_sb_get_val(xa_air_v_op_arg1(a), lenof) if al_eq(xa_air_v_op_tag(a), sym("var")) else None)
            rb = (xa_sb_get_val(xa_air_v_op_arg1(b), lenof) if al_eq(xa_air_v_op_tag(b), sym("var")) else None)
            kb = (None if (ra is None) else xa_air_h2l_const_fixnum(b, valtbl, blocks))
            ka = (None if ((not (ra is None)) or (rb is None)) else xa_air_h2l_const_fixnum(a, valtbl, blocks))
            rp = (rb if (kb is None) else ra)
            root = (None if (rp is None) else head(rp))
            kt = (None if (rp is None) else tail(rp))
            rel2 = (xa_air_h2l_vs_flip(rel) if (kb is None) else rel)
            kc = (ka if (kb is None) else kb)
            k = (None if (kc is None) else tail(kc))
            n = (None if (k is None) else xa_air_h2l_vs_bound(rel2, truth, k))
            ml1 = (ml if ((n is None) or (root is None)) else xa_air_h2l_vs_raise(root, n, ml))
            if (al_truthy(truth) and al_eq(rel2, sym("eq")) and (not (k is None)) and (k >= 0)):
                return xa_air_h2l_vs_set_exact(root, kt, k, ml1)
            else:
                return ml1

# Length facts on entry to block `b` from its single predecessor `p`'s `br` terminator.
def xa_air_h2l_vs_edge_fact(p, b, blocks, valtbl, lenof, ml):
    term = xa_air_blk_term(al_vec_ref(blocks, p))
    targs = (None if (term is None) else xa_air_term_args(term))
    if ((term is None) or
        (not al_equal(str(xa_air_term_op(term)), "br")) or
        (not al_num_eq(xa_list_len(targs), 3)) or
        (not al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref"))) or
        (not al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref")))):
        return ml
    else:
        bname = xa_air_blk_name(al_vec_ref(blocks, b))
        tn = nth(1, nth(1, targs))
        fname = nth(1, nth(2, targs))
        if (al_equal(tn, bname) and (not al_equal(fname, bname))):
            return xa_air_h2l_vs_cond_fact(nth(0, targs), True, valtbl, blocks, lenof, ml)
        elif (al_equal(fname, bname) and (not al_equal(tn, bname))):
            return xa_air_h2l_vs_cond_fact(nth(0, targs), None, valtbl, blocks, lenof, ml)
        else:
            return ml

# Truth of comparison `ins` (a length read against a fixnum constant, either operand order) implied by the proven
# minimum lengths `ml` (lengths are never negative): 't, 'f, or nil when undecided. Only plain `ml` keys count: the
# `A|` keys that `at` reads raise do not bound list lengths (`at` past a list's end yields nil).
def xa_air_h2l_vs_cmp_truth(op, ins, valtbl, blocks, lenof, ml):
    rel = xa_air_h2l_vs_rel(op)
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    if ((rel is None) or
        (not al_num_eq(xa_list_len(args), 2)) or
        (not pairp(dsts)) or
        pairp(tail(dsts)) or
        (not al_equal(xa_air_v_dst_type(head(dsts)), "b1"))):
        return None
    else:
        a = nth(0, args)
        b = nth(1, args)
        ra = (xa_sb_get_val(xa_air_v_op_arg1(a), lenof) if al_eq(xa_air_v_op_tag(a), sym("var")) else None)
        rb = (
            xa_sb_get_val(xa_air_v_op_arg1(b), lenof)
            if ((ra is None) and al_eq(xa_air_v_op_tag(b), sym("var")))
            else None
        )
        kc = (xa_air_h2l_const_fixnum(b, valtbl, blocks) if (not (ra is None)) else (xa_air_h2l_const_fixnum(a, valtbl, blocks) if (not (rb is None)) else None))
        if (kc is None):
            return None
        else:
            r = (xa_air_h2l_vs_flip(rel) if (ra is None) else rel)
            m0 = xa_sb_get_val(head((rb if (ra is None) else ra)), ml)
            m = (0 if (m0 is None) else m0)
            k = tail(kc)
            if (al_eq(r, sym("ge")) and (m >= k)):
                return True
            elif (al_eq(r, sym("gt")) and (m > k)):
                return True
            elif (al_eq(r, sym("lt")) and (m >= k)):
                return sym("f")
            elif (al_eq(r, sym("le")) and (m > k)):
                return sym("f")
            elif (al_eq(r, sym("eq")) and (m > k)):
                return sym("f")
            else:
                return None

# Extract the `var` operand when `c-op` is `l.eq (l.and (l.load i64 v -5) 248) 104`, proving `v` is a plain
# tag-5 boxed vector (subtag 104); returns its resolved root name or nil.
def xa_air_h2l_vs_plain_cond_root(c_op, subst, valtbl, blocks):
    cins = (
        xa_air_h2l_vs_def_inst(xa_air_v_op_arg1(c_op), valtbl, blocks)
        if al_eq(xa_air_v_op_tag(c_op), sym("var"))
        else None
    )
    if ((cins is None) or
        (not al_equal(str(xa_air_inst_op(cins)), "l.eq")) or
        (not al_num_eq(xa_list_len(xa_air_inst_args(cins)), 2))):
        return None
    else:
        ca = xa_air_inst_args(cins)
        sub_op = (nth(0, ca) if (al_eq(xa_air_v_op_tag(nth(1, ca)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(1, ca)), 104)) else (nth(1, ca) if (al_eq(xa_air_v_op_tag(nth(0, ca)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(0, ca)), 104)) else None))
        sins = (
            xa_air_h2l_vs_def_inst(xa_air_v_op_arg1(sub_op), valtbl, blocks)
            if ((not (sub_op is None)) and al_eq(xa_air_v_op_tag(sub_op), sym("var")))
            else None
        )
        if ((sins is None) or
            (not al_equal(str(xa_air_inst_op(sins)), "l.and")) or
            (not al_num_eq(xa_list_len(xa_air_inst_args(sins)), 2))):
            return None
        else:
            sa = xa_air_inst_args(sins)
            hdr_op = (nth(0, sa) if (al_eq(xa_air_v_op_tag(nth(1, sa)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, sa)), 248)) else (nth(1, sa) if (al_eq(xa_air_v_op_tag(nth(0, sa)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(0, sa)), 248)) else None))
            hins = (
                xa_air_h2l_vs_def_inst(xa_air_v_op_arg1(hdr_op), valtbl, blocks)
                if ((not (hdr_op is None)) and al_eq(xa_air_v_op_tag(hdr_op), sym("var")))
                else None
            )
            if ((not (hins is None)) and
                al_equal(str(xa_air_inst_op(hins)), "l.load") and
                al_num_eq(xa_list_len(xa_air_inst_args(hins)), 3) and
                al_truthy((
                    lambda ha:
                        (
                            al_eq(xa_air_v_op_tag(nth(0, ha)), sym("imm-type")) and
                            (
                                al_equal(str(xa_air_v_op_arg1(nth(0, ha))), "i64") and
                                (
                                    al_eq(xa_air_v_op_tag(nth(2, ha)), sym("imm-i")) and
                                    al_equal(xa_air_v_op_arg1(nth(2, ha)), -5)
                                )
                            )
                        )
                )(xa_air_inst_args(hins)))):
                return xa_air_h2l_vs_root(nth(1, xa_air_inst_args(hins)), subst)
            else:
                return None

# Plain-vector (`subtag 104`) edge facts on entry to block `b` from its single predecessor `p`'s `br` terminator.
def xa_air_h2l_vs_edge_plain(p, b, blocks, subst, valtbl, plain):
    term = xa_air_blk_term(al_vec_ref(blocks, p))
    targs = (None if (term is None) else xa_air_term_args(term))
    if ((term is None) or
        (not al_equal(str(xa_air_term_op(term)), "br")) or
        (not al_num_eq(xa_list_len(targs), 3)) or
        (not al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref"))) or
        (not al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref")))):
        return plain
    else:
        bname = xa_air_blk_name(al_vec_ref(blocks, b))
        tn = nth(1, nth(1, targs))
        fname = nth(1, nth(2, targs))
        if (al_equal(tn, bname) and (not al_equal(fname, bname))):
            pr = xa_air_h2l_vs_plain_cond_root(nth(0, targs), subst, valtbl, blocks)
            if (pr is None):
                return plain
            else:
                return xa_sb_put(pr, True, plain)
        else:
            return plain

# Extract vector root for dynamic-index `h.vec.ref` / `rt_b_at` (for recording plain-vec reads).
def xa_air_h2l_vs_dyn_vec_root(ins, subst):
    op0 = xa_air_inst_op(ins)
    op = (op0 if stringp(op0) else str(op0))
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    if ((not pairp(dsts)) or pairp(tail(dsts)) or (not al_equal(xa_air_v_dst_type(head(dsts)), "val"))):
        return None
    elif (al_equal(op, "h.vec.ref") and pairp(args)):
        return xa_air_h2l_vs_root(head(args), subst)
    elif (al_equal(op, "call.rt") and
        al_num_eq(xa_list_len(args), 3) and
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) and
        al_equal(str(xa_air_v_op_arg1(head(args))), "rt_b_at")):
        return xa_air_h2l_vs_root(nth(1, args), subst)
    else:
        return None

# Collect resolved SSA variable names of `h.vec.new` arguments (<= 12 elements, all `'var`), or nil.
def xa_air_h2l_vs_vn_args(args, subst, cse, acc):
    if (args is None):
        return xa_air_list_to_vec(reverse(acc))
    elif (not al_eq(xa_air_v_op_tag(head(args)), sym("var"))):
        return None
    else:
        r0 = xa_air_h2l_resolve_var(xa_air_v_op_arg1(head(args)), subst, 0)
        r1 = xa_air_h2l_resolve_var(r0, cse, 0)
        return xa_air_h2l_vs_vn_args(tail(args), subst, cse, cons(r1, acc))

# Recognize `(l.load (imm-type "val") v (imm-i off))` at a plain-vector element slot (`off = 11 + 8*k`, `k >= 0`),
# returning `(root . k)` or nil.
def xa_air_h2l_vs_vload_slot(ins, subst):
    op0 = xa_air_inst_op(ins)
    op = (op0 if stringp(op0) else str(op0))
    dsts = xa_air_inst_dsts(ins)
    args = xa_air_inst_args(ins)
    if (al_equal(op, "l.load") and
        pairp(dsts) and
        (tail(dsts) is None) and
        al_equal(xa_air_v_dst_type(head(dsts)), "val") and
        al_num_eq(xa_list_len(args), 3) and
        al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-type")) and
        al_equal(str(xa_air_v_op_arg1(nth(0, args))), "val") and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
        al_eq(xa_air_v_op_tag(nth(2, args)), sym("imm-i"))):
        off = xa_air_v_op_arg1(nth(2, args))
        if (numberp(off) and (not f64p(off)) and (off >= 11) and al_num_eq((al_wrap((off - 11)) & 7), 0)):
            return cons(xa_air_h2l_vs_root(nth(1, args), subst), (al_wrap((off - 11)) >> 3))
        else:
            return None
    else:
        return None

# True when `ins` is a call or raw store that could potentially mutate a heap vector (all `call`/`call.clo`/`call.u`/
# `h.mv.call`, `l.store*`, and `call.rt` other than pure read-only accessors), requiring `vne` forwarding to reset.
def xa_air_h2l_vs_call_clobbers_p(ins):
    op0 = xa_air_inst_op(ins)
    op = (op0 if stringp(op0) else str(op0))
    if (al_equal(op, "call") or
        al_equal(op, "call.clo") or
        al_equal(op, "call.u") or
        al_equal(op, "h.mv.call") or
        al_equal(op, "l.store") or
        al_equal(op, "l.storex") or
        al_equal(op, "l.store.rel") or
        al_equal(op, "l.store.sc") or
        al_equal(op, "l.store.wb")):
        return True
    elif al_equal(op, "call.rt"):
        args = xa_air_inst_args(ins)
        cn = (
            str(xa_air_v_op_arg1(head(args)))
            if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
            else ""
        )
        return al_bool((not (al_equal(cn, "rt_b_at") or
            al_equal(cn, "rt_b_len") or
            al_equal(cn, "rt_b_vec_len") or
            al_equal(cn, "rt_b_vec_ref") or
            al_equal(cn, "rt_b_string_length") or
            al_equal(cn, "rt_b_char_code_at"))))
    else:
        return None

# Look up an intra-block forwarded element variable from `vne` (`root -> elem-vec`) for slot `k`, else nil.
def xa_air_h2l_vs_vne_get(root, k, vne):
    if (al_num_eq(al_len(vne), 0) or (root is None) or (k is None) or (k < 0)):
        return None
    else:
        ev = xa_sb_get_val(root, vne)
        if ((not (ev is None)) and (k < al_len(ev))):
            return al_vec_ref(ev, k)
        else:
            return None

# Walk one block's instructions with the reads available (`avail`: key -> result), length bounds (`ml`),
# proven plain-vector (`subtag 104`) set (`plain`), and intra-block `h.vec.new` elements (`vne`).
# `acc` is `(vec cse inb lenof cmpk plain-insts)`. Returns `((list avail ml plain) . acc)`.
# True when element read `tag` on `root` may stand in for a dominated identical read: never for `at` ("A": each read
# of a packed float or wide i64 element boxes afresh), and for `h.vec.ref` ("R") only on a vector this function built
# with `h.vec.new` (marked `P|root` in `ml`: its slots hold values, whereas a raw f64 struct field boxes afresh).
def xa_air_h2l_vs_reuse_p(tag, root, ml):
    return (al_equal(tag, "R") and al_bool((not (xa_sb_get_val(("P|" + root), ml) is None))))

# Result of a dominating length read of `root` that a polymorphic `len` read may stand down for: any typed
# family's read, which verified its kind and returned the same element count `len` would. The reverse never
# holds, so a typed read only ever reuses its own kind's key.
def xa_air_h2l_vs_gen_prev(root, kts, avail):
    if (kts is None):
        return None
    else:
        v = xa_sb_get_val(xa_air_h2l_vs_key(("N" + head(kts)), root, None), avail)
        if (v is None):
            return xa_air_h2l_vs_gen_prev(root, tail(kts), avail)
        else:
            return v

def xa_air_h2l_vs_insts(insts, i, n, subst, valtbl, blocks, data_map, cse_ok, avail, ml, plain, vne, acc):
    if (i >= n):
        return cons([avail, ml, plain], acc)
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        d = xa_air_h2l_vs_desc(op, ins, subst, valtbl, blocks)
        if (d is None):
            vl = (xa_air_h2l_vs_vload_slot(ins, subst) if (al_truthy(cse_ok) and (al_len(vne) > 0)) else None)
            fwd = (None if (vl is None) else xa_air_h2l_vs_vne_get(head(vl), tail(vl), vne))
            if (not (fwd is None)):
                return xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, avail, ml, plain, vne, [
                    xa_sb_put(head(head(xa_air_inst_dsts(ins))), fwd, acc[0]),
                    acc[1],
                    acc[2],
                    acc[3],
                    acc[4],
                    acc[5],
                    acc[6]
                ])
            else:
                lenof = acc[2]
                ct = (
                    None
                    if al_num_eq(al_len(lenof), 0)
                    else xa_air_h2l_vs_cmp_truth(op, ins, valtbl, blocks, lenof, ml)
                )
                dsts = xa_air_inst_dsts(ins)
                args = xa_air_inst_args(ins)
                is_const_vec = (
                    al_equal(op, "h.const") and
                    (
                        pairp(dsts) and
                        (
                            al_bool((tail(dsts) is None)) and
                            (
                                pairp(args) and
                                (
                                    al_eq(xa_air_v_op_tag(head(args)), sym("imm-data")) and
                                    al_equal(xa_sb_get_val(str(xa_air_v_op_arg1(head(args))), data_map), "vec")
                                )
                            )
                        )
                    )
                )
                nplain = (xa_sb_put(head(head(dsts)), True, plain) if al_truthy(is_const_vec) else plain)
                nvne = ({} if ((al_len(vne) > 0) and al_truthy(xa_air_h2l_vs_call_clobbers_p(ins))) else vne)
                dr = (None if al_num_eq(al_len(nplain), 0) else xa_air_h2l_vs_dyn_vec_root(ins, subst))
                pi = (
                    xa_sb_put(head(head(dsts)), True, acc[4])
                    if ((not (dr is None)) and al_truthy(xa_sb_has_p(dr, nplain)))
                    else acc[4]
                )
                nacc = (
                    acc
                    if ((ct is None) and al_eq(pi, acc[4]))
                    else [
                        acc[0],
                        acc[1],
                        acc[2],
                        (acc[3] if (ct is None) else xa_sb_put(head(head(dsts)), ct, acc[3])),
                        pi,
                        acc[5],
                        acc[6]
                    ]
                )
                return xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, avail, ml, nplain, nvne, nacc)
        else:
            tag = nth(0, d)
            root = nth(1, d)
            k = nth(2, d)
            kt = xa_air_h2l_vs_tag_kt(tag)
            dst = head(head(xa_air_inst_dsts(ins)))
            key = xa_air_h2l_vs_key(tag, root, k)
            fwd = (
                xa_air_h2l_vs_vne_get(root, k, vne)
                if (al_truthy(cse_ok) and (al_equal(tag, "R") or al_equal(tag, "A")))
                else None
            )
            prev = (fwd if (not (fwd is None)) else (None if ((not al_truthy(cse_ok)) or
                al_equal(tag, "V") or
                al_equal(tag, "A") or
                al_equal(tag, "T") or
                al_equal(tag, "G") or
                (al_equal(tag, "R") and (not al_truthy(xa_air_h2l_vs_reuse_p(tag, root, ml))))) else (xa_sb_get_val(key, avail) if (not (xa_sb_get_val(key, avail) is None)) else (xa_air_h2l_vs_gen_prev(root, xa_air_h2l_vs_kind_tags(), avail) if al_equal(tag, "Ngen") else None))))
            lenof = (acc[2] if (kt is None) else xa_sb_put(dst, cons(root, kt), acc[2]))
            pi = (
                xa_sb_put(dst, True, acc[4])
                if ((not al_equal(tag, "V")) and al_truthy(xa_sb_has_p(root, plain)))
                else acc[4]
            )
            if al_equal(tag, "V"):
                vargs = xa_air_inst_args(ins)
                ev = (
                    xa_air_h2l_vs_vn_args(vargs, subst, acc[0], None)
                    if (al_truthy(cse_ok) and (k <= 12))
                    else None
                )
                nvne = (vne if (ev is None) else xa_sb_put(root, ev, vne))
                return xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, avail, xa_sb_put(
                    ("P|" + root),
                    1,
                    xa_air_h2l_vs_set_exact(root, "vec", k, xa_air_h2l_vs_raise(root, k, ml))
                ), xa_sb_put(root, True, plain), nvne, acc)
            elif (not (prev is None)):
                return xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, avail, ml, plain, vne, [xa_sb_put(dst, prev, acc[0]), acc[1], lenof, acc[3], pi, acc[5], acc[6]])
            elif (not (kt is None)):
                ex = (
                    xa_air_h2l_vs_exact_any_kind(root, ml)
                    if al_equal(kt, "gen")
                    else xa_air_h2l_vs_exact_get(root, kt, ml)
                )
                lenk = (acc[5] if (ex is None) else xa_sb_put(dst, ex, acc[5]))
                return xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, (xa_sb_put(key, dst, avail) if al_truthy(cse_ok) else avail), ml, plain, vne, [acc[0], acc[1], lenof, acc[3], pi, lenk, acc[6]])
            elif al_equal(tag, "G"):
                ex = xa_air_h2l_vs_exact_any_kind(root, ml)
                nk = (None if (ex is None) else al_wrap((ex + k)))
                ok = (al_bool((not (nk is None))) and al_bool((nk >= 0)))
                inb = (xa_sb_put(dst, True, acc[1]) if al_truthy(ok) else acc[1])
                negk = (xa_sb_put(dst, nk, acc[6]) if al_truthy(ok) else acc[6])
                return xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, avail, ml, plain, vne, [acc[0], inb, lenof, acc[3], pi, acc[5], negk])
            else:
                akey = ("A|" + root)
                h0 = xa_sb_get_val(root, ml)
                h1 = xa_sb_get_val(akey, ml)
                have = (h0 if (h1 is None) else (h1 if (h0 is None) else (h1 if (h1 > h0) else h0)))
                inb = (xa_sb_put(dst, True, acc[1]) if ((not (have is None)) and (have > k)) else acc[1])
                return xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, (
                    xa_sb_put(key, dst, avail)
                    if (al_truthy(cse_ok) and al_truthy(xa_air_h2l_vs_reuse_p(tag, root, ml)))
                    else avail
                ), xa_air_h2l_vs_raise((akey if al_equal(tag, "A") else root), al_wrap((k + 1)), ml), plain, vne, [acc[0], inb, lenof, acc[3], pi, acc[5], acc[6]])

# Walk the reachable blocks in reverse postorder, starting each from the facts at the end of its immediate dominator
# plus its single-predecessor edge facts (the entry block starts empty). Returns `acc`.
def xa_air_h2l_vs_walk(rpo, blocks, idom, preds_m, subst, valtbl, data_map, cse_ok, ends, acc):
    if (rpo is None):
        return acc
    else:
        b = head(rpo)
        d = (None if al_num_eq(b, 0) else xa_sb_get_val(b, idom))
        base = (None if (d is None) else xa_sb_get_val(d, ends))
        avail0 = ({} if (base is None) else nth(0, base))
        ml0 = ({} if (base is None) else nth(1, base))
        plain0 = ({} if (base is None) else nth(2, base))
        ps = (None if (base is None) else xa_sb_get_val(b, preds_m))
        single_p = (pairp(ps) and (al_bool((tail(ps) is None)) and al_bool(al_num_eq(head(ps), d))))
        ml1 = (xa_air_h2l_vs_edge_fact(d, b, blocks, valtbl, acc[2], ml0) if al_truthy(single_p) else ml0)
        plain1 = (
            xa_air_h2l_vs_edge_plain(d, b, blocks, subst, valtbl, plain0)
            if al_truthy(single_p)
            else plain0
        )
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        r = xa_air_h2l_vs_insts(insts, 0, al_len(insts), subst, valtbl, blocks, data_map, cse_ok, avail0, ml1, plain1, {}, acc)
        return xa_air_h2l_vs_walk(tail(rpo), blocks, idom, preds_m, subst, valtbl, data_map, cse_ok, xa_sb_put(b, head(r), ends), tail(r))

# Vector shape facts of a region-free AIR-H function: `(cse . vs)` where `cse` maps each skipped read's result to the
# reused one (merged into the substitution map) and `vs` is the 9-slot H->L state vector
# `(vec skip inb hdr-cur hdr-ends idom cmpk edge-hdrs fuse plain-insts)`; nil when the function has no vector reads.
def xa_air_h2l_vs_analyze(fn, subst, valtbl, data_map, cls):
    if al_eq(cls, sym("none")):
        return None
    else:
        blocks = xa_air_fn_blocks(fn)
        cr = xa_air_opt_blks_pri(blocks, xa_air_fn_blkidx(fn))
        preds_m = nth(0, cr)
        idom = nth(2, cr)
        acc = xa_air_h2l_vs_walk(nth(1, cr), blocks, idom, preds_m, subst, valtbl, data_map, al_eq(cls, sym("ok")), {}, [{}, {}, {}, {}, {}, {}, {}])
        cse = acc[0]
        return cons(cse, [cse, acc[1], {}, {}, idom, acc[3], {}, {}, acc[4], acc[5], acc[6]])

# True when vector read `dst` operates on a value proven to be a plain subtag-104 boxed vector.
def xa_air_h2l_vs_plain_p(dst, st):
    vs = xa_air_h2l_st_vs(st)
    return ((xa_sb_has_p(dst, vs[8]) if (not (dst is None)) else None) if (not (vs is None)) else None)

# Published header subtag of vector root `v-op` visible in the current block, or nil.
def xa_air_h2l_vs_hdr_get(v_op, st):
    vs = xa_air_h2l_st_vs(st)
    if ((vs is None) or (not al_eq(xa_air_v_op_tag(v_op), sym("var")))):
        return None
    else:
        return xa_sb_get_val(xa_air_v_op_arg1(v_op), vs[2])

# Header subtag of known vector `v-op`: the published subtag, else a fresh header load and mask whose subtag is
# published for the reads this one dominates (only the masked subtag, so the full header word never stays live
# across later safepoints). Returns `(sub . st)`.
def xa_air_h2l_vs_hdr(v_op, st):
    hit = xa_air_h2l_vs_hdr_get(v_op, st)
    if (not (hit is None)):
        return cons(hit, st)
    else:
        hdrr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], v_op, [sym("imm-i"), -5]], st)
        subr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248]], tail(hdrr))
        vs = xa_air_h2l_st_vs(tail(subr))
        return cons(
            head(subr),
            (
                tail(subr)
                if ((vs is None) or (not al_eq(xa_air_v_op_tag(v_op), sym("var"))))
                else xa_air_h2l_st_set_vs(tail(subr), xa_air_h2l_vs_with(vs, 2, xa_sb_put(xa_air_v_op_arg1(v_op), head(subr), vs[2])))
            )
        )

# Exact constant length a dominating fact proved for the vector whose length read produced `dst`, else nil:
# the length folds to that constant instead of reloading the header count.
def xa_air_h2l_vs_len_known(dst, st):
    vs = xa_air_h2l_st_vs(st)
    if ((vs is None) or (dst is None)):
        return None
    else:
        return xa_sb_get_val(dst, vs[9])

# Non-negative index a negative constant index normalized to (`E + k` for a value of proven exact length
# `E`), else nil: the read lowers as that constant index, with no runtime index resolution.
def xa_air_h2l_vs_negk(dst, st):
    vs = xa_air_h2l_st_vs(st)
    if ((vs is None) or (dst is None)):
        return None
    else:
        return xa_sb_get_val(dst, vs[10])

# True when element read `dst` was proven in bounds of the plain-vector length.
def xa_air_h2l_vs_inb_p(dst, st):
    vs = xa_air_h2l_st_vs(st)
    return ((xa_sb_has_p(dst, vs[1]) if (not (dst is None)) else None) if (not (vs is None)) else None)

# Skip a read replaced by a dominating one, fold a decided length comparison ('t / 'f), or lower normally (nil).
# local
def xa_air_h2l_vs_action(dsts, vs):
    if ((not (vs is None)) and pairp(dsts) and (tail(dsts) is None)):
        dst = head(head(dsts))
        if al_truthy(xa_sb_has_p(dst, vs[0])):
            return sym("skip")
        else:
            return xa_sb_get_val(dst, vs[5])
    else:
        return None

# Start lowering block `b`: the published headers are those at the end of its immediate dominator when that block
# was already lowered (blocks lower in index order), else none; plus the subtag a fused vector test published for its
# true edge into `b` (`xa-air-h2l-emit-is-br`).
def xa_air_h2l_vs_enter(b, st):
    vs = xa_air_h2l_st_vs(st)
    if (vs is None):
        return st
    else:
        d = (None if al_num_eq(b, 0) else xa_sb_get_val(b, vs[4]))
        cur0 = (None if (d is None) else xa_sb_get_val(d, vs[3]))
        cur1 = ({} if (cur0 is None) else cur0)
        eh = xa_sb_get_val(b, vs[6])
        return xa_air_h2l_st_set_vs(st, xa_air_h2l_vs_with(vs, 2, (cur1 if (eh is None) else xa_sb_put(head(eh), tail(eh), cur1))))

# Blocks whose `br` terminator only tests the vector-family `h.is` the block computes last: block index ->
# `(cvar x-op subtags t-name f-name t-idx src)`. The test result has no other use, neither target takes arguments, and the
# true target has no other predecessor (nor an instruction operand naming it), so the subtag the fused test loads
# dominates that target (`xa-air-h2l-emit-is-br`).
def xa_air_h2l_fuse_blocks(blocks, nb, blkidx, emap, irefs):
    cands = xa_air_h2l_fuse_cands(blocks, 0, nb, blkidx, emap, irefs, {})
    if al_num_eq(al_len(cands), 0):
        return cands
    else:
        ks = map_keys(cands)
        uses = xa_air_h2l_fuse_uses(blocks, 0, nb, xa_air_h2l_fuse_cvars(ks, cands, {}), {})
        return xa_air_h2l_fuse_keep(ks, cands, uses, {})

# Collect `xa-air-h2l-fuse-cand` entries of blocks `b..nb-1` into `acc`.
def xa_air_h2l_fuse_cands(blocks, b, nb, blkidx, emap, irefs, acc):
    if (b >= nb):
        return acc
    else:
        c = xa_air_h2l_fuse_cand(al_vec_ref(blocks, b), blkidx, emap, irefs)
        return xa_air_h2l_fuse_cands(blocks, al_wrap((b + 1)), nb, blkidx, emap, irefs, (acc if (c is None) else xa_sb_put(b, c, acc)))

# Fusion entry of one block (see `xa-air-h2l-fuse-blocks`; the single-use check comes later), else nil.
def xa_air_h2l_fuse_cand(blk, blkidx, emap, irefs):
    term = xa_air_blk_term(blk)
    insts = xa_air_blk_insts(blk)
    n = al_len(insts)
    targs = (None if (term is None) else xa_air_term_args(term))
    if ((term is None) or
        al_num_eq(n, 0) or
        (not al_equal(str(xa_air_term_op(term)), "br")) or
        (not al_num_eq(xa_list_len(targs), 3))):
        return None
    else:
        cop = nth(0, targs)
        tref = nth(1, targs)
        fref = nth(2, targs)
        ins = al_vec_ref(insts, al_wrap((n - 1)))
        dsts = xa_air_inst_dsts(ins)
        iargs = xa_air_inst_args(ins)
        kd = (
            str(xa_air_v_op_arg1(nth(0, iargs)))
            if (al_num_eq(xa_list_len(iargs), 2) and al_eq(xa_air_v_op_tag(nth(0, iargs)), sym("imm-kind")))
            else None
        )
        if (al_eq(xa_air_v_op_tag(cop), sym("var")) and
            al_eq(xa_air_v_op_tag(tref), sym("blk-ref")) and
            al_eq(xa_air_v_op_tag(fref), sym("blk-ref")) and
            (nth(2, tref) is None) and
            (nth(2, fref) is None) and
            (not al_equal(nth(1, tref), nth(1, fref))) and
            pairp(dsts) and
            (tail(dsts) is None) and
            al_equal(head(head(dsts)), xa_air_v_op_arg1(cop)) and
            al_equal(str(xa_air_inst_op(ins)), "h.is") and
            (not (kd is None)) and
            al_truthy(xa_air_h2l_mp_vec_fam_p(kd)) and
            al_eq(xa_air_v_op_tag(nth(1, iargs)), sym("var")) and
            al_truthy((lambda edges: (pairp(edges) and al_bool((tail(edges) is None))))(emap.get(nth(1, tref)))) and
            (xa_sb_get_val(nth(1, tref), irefs) is None) and
            al_truthy(xa_sb_has_p(nth(1, tref), blkidx))):
            return [
                xa_air_v_op_arg1(cop),
                nth(1, iargs),
                tail(xa_air_h2l_kind_spec(kd)),
                nth(1, tref),
                nth(1, fref),
                xa_sb_get_val(nth(1, tref), blkidx),
                xa_air_inst_src(ins)
            ]
        else:
            return None

# Set of the candidates' test result names.
def xa_air_h2l_fuse_cvars(ks, cands, acc):
    if (ks is None):
        return acc
    else:
        return xa_air_h2l_fuse_cvars(tail(ks), cands, xa_sb_put(head(xa_sb_get_val(head(ks), cands)), True, acc))

# Count the operand uses of the names in `cset` across every instruction and terminator of blocks `b..nb-1`.
def xa_air_h2l_fuse_uses(blocks, b, nb, cset, acc):
    if (b >= nb):
        return acc
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        a1 = xa_air_h2l_fuse_uses_insts(insts, 0, al_len(insts), cset, acc)
        return xa_air_h2l_fuse_uses(blocks, al_wrap((b + 1)), nb, cset, (a1 if (term is None) else xa_air_h2l_fuse_count_ops(xa_air_term_args(term), cset, a1)))

# Count candidate uses in the operands of instructions `i..n-1`.
def xa_air_h2l_fuse_uses_insts(insts, i, n, cset, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_h2l_fuse_uses_insts(insts, al_wrap((i + 1)), n, cset, xa_air_h2l_fuse_count_ops(xa_air_inst_args(al_vec_ref(insts, i)), cset, acc))

# Count candidate `var` operands, including those inside `blk-ref` argument lists and `sw-arm` groups.
def xa_air_h2l_fuse_count_ops(ops, cset, acc):
    if (ops is None):
        return acc
    else:
        o = head(ops)
        if (not pairp(o)):
            return xa_air_h2l_fuse_count_ops(tail(ops), cset, acc)
        elif al_eq(head(o), sym("var")):
            nm = nth(1, o)
            return xa_air_h2l_fuse_count_ops(tail(ops), cset, (
                xa_sb_put(
                    nm,
                    al_wrap((1 + (xa_sb_get_val(nm, acc) if al_truthy(xa_sb_has_p(nm, acc)) else 0))),
                    acc
                )
                if al_truthy(xa_sb_has_p(nm, cset))
                else acc
            ))
        elif al_eq(head(o), sym("blk-ref")):
            return xa_air_h2l_fuse_count_ops(xa_append_fast(nth(2, o), tail(ops)), cset, acc)
        elif al_eq(head(o), sym("sw-arm")):
            return xa_air_h2l_fuse_count_ops(cons(nth(2, o), tail(ops)), cset, acc)
        else:
            return xa_air_h2l_fuse_count_ops(tail(ops), cset, acc)

# Keep the candidates whose test result is used exactly once (by their own `br`).
def xa_air_h2l_fuse_keep(ks, cands, uses, acc):
    if (ks is None):
        return acc
    else:
        c = xa_sb_get_val(head(ks), cands)
        return xa_air_h2l_fuse_keep(tail(ks), cands, uses, (xa_sb_put(head(ks), c, acc) if al_equal(xa_sb_get_val(head(c), uses), 1) else acc))

# Lower a fused vector-family test and `br` (`xa-air-h2l-fuse-blocks` entry `fz`) into tag-5 and header-subtag
# branches straight to the targets, publishing the loaded subtag for the true target, whose only predecessor this
# test is: its first vector read reuses the subtag instead of reloading the header.
def xa_air_h2l_emit_is_br(fz, st):
    x_op = xa_air_h2l_subst_op(nth(1, fz), xa_air_h2l_st_subst(st))
    subtags = nth(2, fz)
    tblk = nth(3, fz)
    fblk = nth(4, fz)
    src = nth(6, fz)
    st0 = xa_air_h2l_st_set_src(st, src)
    wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], st0)
    tr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
    t5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 5]], tail(tr))
    brh = xa_air_h2l_fresh_blk(tail(t5r))
    hblk = head(brh)
    st1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_open_blk(hblk, None, None, __th_2)
            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(t5r), hblk, None, fblk, None, src), __th_1))
    )(tail(brh))
    hr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), -5]], st1)
    sr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(hr)], [sym("imm-i"), 248]], tail(hr))
    st2 = xa_air_h2l_emit_subtag_br(head(sr), subtags, tblk, fblk, src, tail(sr))
    vs = xa_air_h2l_st_vs(st2)
    if ((vs is None) or (not al_eq(xa_air_v_op_tag(x_op), sym("var")))):
        return st2
    else:
        return xa_air_h2l_st_set_vs(st2, xa_air_h2l_vs_with(vs, 6, xa_sb_put(nth(5, fz), cons(xa_air_v_op_arg1(x_op), head(sr)), vs[6])))

# Branch on masked subtag `subv`: each listed subtag jumps to `tblk`, and a mismatch of the last one to `fblk`.
def xa_air_h2l_emit_subtag_br(subv, subtags, tblk, fblk, src, st):
    cr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), subv], [sym("imm-i"), head(subtags)]], st)
    if (tail(subtags) is None):
        return xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), tblk, None, fblk, None, src), tail(cr))
    else:
        brn = xa_air_h2l_fresh_blk(tail(cr))
        __th_1 = tail(brn)
        __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), tblk, None, head(brn), None, src), __th_1)
        __th_3 = xa_air_h2l_open_blk(head(brn), None, None, __th_2)
        return xa_air_h2l_emit_subtag_br(subv, tail(subtags), tblk, fblk, src, __th_3)

# Copy of the 9-slot vector shape state `vs` with slot `i` replaced by `v`.
def xa_air_h2l_vs_with(vs, i, v):
    return [
        (v if al_num_eq(i, 0) else vs[0]),
        (v if al_num_eq(i, 1) else vs[1]),
        (v if al_num_eq(i, 2) else vs[2]),
        (v if al_num_eq(i, 3) else vs[3]),
        (v if al_num_eq(i, 4) else vs[4]),
        (v if al_num_eq(i, 5) else vs[5]),
        (v if al_num_eq(i, 6) else vs[6]),
        (v if al_num_eq(i, 7) else vs[7]),
        (v if al_num_eq(i, 8) else vs[8]),
        (v if al_num_eq(i, 9) else vs[9]),
        (v if al_num_eq(i, 10) else vs[10])
    ]

# Add each skipped read's `result -> reused result` pair to the refine/check substitution map.
def xa_air_h2l_vs_merge_subst(ks, cse, subst):
    if (ks is None):
        return subst
    else:
        return xa_air_h2l_vs_merge_subst(tail(ks), cse, xa_sb_put(head(ks), xa_sb_get_val(head(ks), cse), subst))

# Finish lowering block `b`: remember its published headers for the blocks it dominates.
def xa_air_h2l_vs_leave(b, st):
    vs = xa_air_h2l_st_vs(st)
    if (vs is None):
        return st
    else:
        return xa_air_h2l_st_set_vs(st, xa_air_h2l_vs_with(vs, 3, xa_sb_put(b, vs[2], vs[3])))

# Legalize one AIR-H function into AIR-L using module data kinds: seed kinds/substs, compute f64 box
# elision, lower all blocks, and rebuild indices.
def xa_air_h2l_fn_with_data(fn, data_map):
    fparams = xa_air_fn_params(fn)
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    valtbl = xa_air_fn_valtbl(fn)
    blkidx = xa_air_fn_blkidx(fn)
    sr = xa_air_h2l_seed_blks(blocks, 0, nb, {}, xa_air_h2l_seed_params(fparams, {}), None, {}, data_map)
    meta = xa_air_h2l_scan_meta(blocks, 0, nb, head(sr), valtbl, {}, None, None, sym("none"))
    escan = head(meta)
    kmap1 = xa_air_h2l_prop_multi_pred(blocks, nb, escan, xa_air_h2l_prop_single_pred(blocks, 1, nb, head(escan), tail(escan), nth(1, sr)))
    has_reg = nth(1, meta)
    vsr = (
        None
        if (al_truthy(has_reg) or (al_len(tail(escan)) > 0))
        else xa_air_h2l_vs_analyze(fn, head(sr), valtbl, data_map, nth(2, meta))
    )
    subst0 = (
        head(sr)
        if (vsr is None)
        else xa_air_h2l_vs_merge_subst(map_keys(head(vsr)), head(vsr), head(sr))
    )
    fsel = (
        [{}, {}, None]
        if al_truthy(has_reg)
        else xa_air_h2l_fp_select(blocks, nb, escan, kmap1, subst0, valtbl)
    )
    conv0 = head(fsel)
    bpm = nth(2, fsel)
    finfo = xa_air_h2l_f64_sites(reverse(nth(2, sr)), valtbl, blocks, subst0, kmap1, {}, None, {})
    pbox = nth(2, finfo)
    elide_m = xa_air_h2l_f64_elide_set(blocks, nb, valtbl, subst0, kmap1, conv0, bpm, finfo)
    st0a = xa_air_h2l_st_set_elidebox(xa_air_h2l_st_set_kinds(xa_air_h2l_mk_st(xa_air_h2l_reserve_params(fparams, valtbl), blkidx, subst0), kmap1, data_map), elide_m)
    lc = nth(3, sr)
    st0l = xa_air_h2l_st_set_localf(st0a, (lc if al_num_eq(al_len(lc), 0) else xa_air_h2l_localf_prune(blocks, 0, nb, lc)))
    st0v = (
        st0l
        if (vsr is None)
        else xa_air_h2l_st_set_vs(st0l, xa_air_h2l_vs_with(tail(vsr), 7, xa_air_h2l_fuse_blocks(blocks, nb, blkidx, head(escan), tail(escan))))
    )
    st0b = (xa_air_h2l_st_set_traptype(st0v, sym("no-share")) if al_truthy(has_reg) else st0v)
    fpn = (
        None
        if al_num_eq(al_len(conv0), 0)
        else xa_air_h2l_fp_names(map_keys(conv0), nth(1, fsel), {}, {}, st0b)
    )
    fp = (None if (fpn is None) else [head(head(fpn)), tail(head(fpn)), bpm])
    st0 = (st0b if (fpn is None) else tail(fpn))
    seed = (({} if (fp is None) else nth(1, fp)) if al_num_eq(al_len(pbox), 0) else (pbox if (fp is None) else xa_air_h2l_merge_maps(map_keys(pbox), pbox, nth(1, fp))))
    st1 = xa_air_h2l_blks_loop(blocks, 0, nb, valtbl, fp, seed, st0)
    tt = xa_air_h2l_st_traptype(st1)
    st2 = (xa_air_h2l_emit_shared_trap_blks(tt, st1) if pairp(tt) else st1)
    raw_blks = reverse(xa_air_h2l_st_fblks(st2))
    bi = xa_air_l_build_blks_loop(raw_blks, 0, None, None, None, {}, None, 0, {})
    return xa_air_mk_fn(
        xa_air_fn_name(fn),
        fparams,
        xa_air_fn_rets(fn),
        xa_air_fn_effects(fn),
        xa_air_fn_caps(fn),
        xa_air_list_to_vec(nth(0, bi)),
        nth(1, bi),
        nth(2, bi),
        nth(3, bi),
        xa_air_fn_attrs(fn)
    )

# Legalize a standalone AIR-H function into AIR-L with an empty module data-kind map.
def xa_air_h2l_fn(fn):
    return xa_air_h2l_fn_with_data(fn, {})

# Legalize every function in a module from AIR-H to AIR-L in order.
def xa_air_h2l_fns_loop(fns, data_map, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_air_h2l_fns_loop(tail(fns), data_map, cons(xa_air_h2l_fn_with_data(head(fns), data_map), acc))

# Legalize an entire AIR-H module into AIR-L and recompute exact interprocedural effect summaries on the
# lowered functions.
def xa_air_h2l_mod(hmod):
    data_map = xa_air_h2l_build_data_kinds(xa_air_mod_data(hmod), {})
    fns1 = xa_air_h2l_fns_loop(xa_air_mod_funcs(hmod), data_map, None)
    priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(hmod), "privileged")
    fns = xa_air_l_fix_effects_opts(fns1, priv_p)
    return xa_air_ok(xa_air_mk_mod(xa_air_mod_name(hmod), xa_air_mod_data(hmod), fns, xa_air_mod_attrs(hmod)))

# Public API: lower module forms to AIR-H, verify, legalize to AIR-L, and verify the resulting AIR-L module.
def xa_air_lower_to_l_mod_forms(mod_name, forms, top_fn_name):
    hr = xa_air_lower_mod_forms(mod_name, forms, top_fn_name)
    if al_truthy(xa_air_err_p(hr)):
        return hr
    else:
        hmod = tail(hr)
        priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(hmod), "privileged")
        vr1 = xa_air_verify_mod_opts(hmod, priv_p)
        if (head(vr1) is None):
            return xa_air_err(xa_air_l_join_errs(nth(1, vr1), ""))
        else:
            lr = xa_air_h2l_mod(hmod)
            if al_truthy(xa_air_err_p(lr)):
                return lr
            else:
                lmod = tail(lr)
                vr2 = xa_air_verify_mod_opts(lmod, priv_p)
                if (head(vr2) is None):
                    return xa_air_err(xa_air_l_join_errs(nth(1, vr2), ""))
                else:
                    return xa_air_ok(lmod)

# Public API: lower module forms to verified AIR-L using the default `xa_main` entry function name.
def xa_air_lower_to_l_forms(mod_name, forms):
    return xa_air_lower_to_l_mod_forms(mod_name, forms, "xa_main")

# Public API: parse an ALIEN source string, lower and verify to AIR-L, and pretty-print as AIR text.
def xa_air_lower_to_l_text(mod_name, src):
    if (not stringp(src)):
        return xa_air_err("air-lower: expected string source")
    else:
        forms = xa_std_parse_lisp(src)
        lr = xa_air_lower_to_l_forms(mod_name, forms)
        if al_truthy(xa_air_err_p(lr)):
            return lr
        else:
            return xa_air_ok(xa_air_print_mod(tail(lr)))

# Test TC `sandbox` == 2, the Tier-1 mode in which AOT code runs for a host closure handed to `xa-jit-sandbox`;
# no sandbox holds `ffi`, so foreign code must not run there. Returns `(b1-var . st)`.
def xa_air_l_emit_sb2_test(st):
    sr = xa_air_l_emit1("sbm", "i64", "l.tc.load", [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], st)
    return xa_air_l_emit1("sbc", "b1", "l.eq", [[sym("var"), head(sr)], [sym("imm-i"), 2]], tail(sr))

# Emit the Tier-1 gate ahead of an `extern-c` call or an `ffi-callback` address: under a Tier-1 sandbox a cold block
# traps "Capability violation" (trap kind `cap`). The normal path is one TC load, a compare and a not-taken branch;
# returns the state positioned in the passing block.
def xa_air_l_emit_ffi_sb_gate(st):
    cr = xa_air_l_emit_sb2_test(st)
    bt = xa_air_l_fresh_blk("sbt_", tail(cr))
    bo = xa_air_l_fresh_blk("sbo_", tail(bt))
    __th_1 = tail(bo)
    __th_2 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(cr), head(bt), head(bo)), __th_1)
    __th_3 = xa_air_l_open_blk(head(bt), None, ["cold"], __th_2)
    __th_4 = xa_air_l_close_blk(xa_air_mk_term("trap", [[sym("imm-sym"), "cap"]], None, None), __th_3)
    return xa_air_l_open_blk(head(bo), None, None, __th_4)

# Under a Tier-1 sandbox, branch to block `b-tier1` (an inline FFI op's cold `call.rt` path, whose runtime entry gate
# raises "Capability violation"); returns the state positioned in a fresh fall-through block.
def xa_air_l_emit_sb2_br(b_tier1, st):
    cr = xa_air_l_emit_sb2_test(st)
    bo = xa_air_l_fresh_blk("sbo_", tail(cr))
    __th_1 = tail(bo)
    __th_2 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(cr), b_tier1, head(bo)), __th_1)
    return xa_air_l_open_blk(head(bo), None, None, __th_2)

