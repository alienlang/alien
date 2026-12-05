# [Alien pure view (python) | 330 fns, 0 structs | 0 effectful]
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Normalizes an Alien-S v2 keyword (symbol, string, or nil) to a lowercase string for dispatch.
def xa_air_rt_kw_str(x):
    if (x is None):
        return "nil"
    elif symbolp(x):
        return symbol_to_string(x)
    elif stringp(x):
        return string_downcase(x)
    else:
        return None

# Extracts a routine, data, or symbol label name verbatim from a string or symbol.
def xa_air_rt_lbl_str(x):
    if stringp(x):
        return x
    elif symbolp(x):
        return symbol_to_string(x)
    else:
        return None

# Parses and validates an Alien-S v2 type designator against the AIR type system: a scalar type name, or a
# `(vec ELEM LANES)` SIMD vector type (canonicalized by the AIR type parser).
def xa_air_rt_parse_ty(x):
    if symbolp(x):
        s = symbol_to_string(x)
        if al_truthy(xa_air_type_valid_p(s)):
            return s
        else:
            raise RuntimeError(("xa-air-rt: invalid type " + s))
    elif stringp(x):
        if al_truthy(xa_air_type_valid_p(x)):
            return x
        else:
            raise RuntimeError(("xa-air-rt: invalid type " + x))
    elif pairp(x):
        r = xa_air_parse_type(x)
        if al_truthy(xa_air_err_p(r)):
            raise RuntimeError(tail(r))
        else:
            return tail(r)
    else:
        raise RuntimeError("xa-air-rt: type must be symbol, string or (vec ELEM LANES)")

# Wraps a list of SSA variable names into (var name) AIR operands in original order.
def xa_air_rt_rev_map_vars(vnames, acc):
    if (vnames is None):
        return reverse(acc)
    else:
        return xa_air_rt_rev_map_vars(tail(vnames), cons([sym("var"), head(vnames)], acc))

# Tail-recursive equality membership check for small Stage-0 slot-ID and symbol lists.
def xa_air_rt_in_list_p(x, xs):
    if (xs is None):
        return None
    elif al_equal(x, head(xs)):
        return True
    else:
        return xa_air_rt_in_list_p(x, tail(xs))

# Removes all occurrences of a symbol from a list while preserving relative order.
def xa_air_rt_del_sym_loop(xs, nm, acc):
    if (xs is None):
        return reverse(acc)
    elif al_equal(head(xs), nm):
        return xa_air_rt_del_sym_loop(tail(xs), nm, acc)
    else:
        return xa_air_rt_del_sym_loop(tail(xs), nm, cons(head(xs), acc))

# Allocates a fresh 7-slot hot / 9-slot cold SSA lowering state for one Alien-S v2 routine.
def xa_air_rt_mk_st(target, fn_sigs, fn_rets):
    return [0, None, None, [0, {}, {}, {}, None, target, fn_sigs, fn_rets, None], 0, {}, None]

# Reports whether the lowerer currently has an open basic block accepting instructions.
def xa_air_rt_st_open_p(st):
    return al_bool((not (st[6] is None)))

# Returns the label name of the currently open basic block, or nil when closed.
def xa_air_rt_st_bname(st):
    b = st[6]
    if (b is None):
        return None
    else:
        return b[0]

# Returns the SSA block-parameter list of the currently open basic block, or nil when closed.
def xa_air_rt_st_bparams(st):
    b = st[6]
    if (b is None):
        return None
    else:
        return b[1]

# Returns the attribute list (e.g. loop-header) of the currently open basic block.
def xa_air_rt_st_battrs(st):
    b = st[6]
    if (b is None):
        return None
    else:
        return b[2]

# Returns the reversed instruction accumulator for the currently open basic block.
def xa_air_rt_st_insts(st):
    return st[1]

# Returns the reversed list of already-closed raw basic blocks for the current routine.
def xa_air_rt_st_fblks(st):
    return st[2]

# Returns the next monotonically increasing SSA value-ID counter from the hot state.
def xa_air_rt_st_vid(st):
    return st[0]

# Returns the next basic-block-ID counter from the hot state.
def xa_air_rt_st_bid(st):
    return st[4]

# Returns the map of already-allocated SSA value and block names to prevent collisions.
def xa_air_rt_st_used(st):
    return st[5]

# Returns the next lexical variable slot-ID counter from the cold state.
def xa_air_rt_st_sid(st):
    return st[3][0]

# Returns the lexical variable-name to slot-ID map active at the current program point.
def xa_air_rt_st_env(st):
    return st[3][1]

# Returns the slot-ID to AIR type map for all lexical variables in the current routine.
def xa_air_rt_st_stys(st):
    return st[3][2]

# Returns the current SSA operand map (slot-ID -> AIR operand) tracking mutable variable versions.
def xa_air_rt_st_svals(st):
    return st[3][3]

# Returns the stack of enclosing while-loop descriptors used to lower break and continue.
def xa_air_rt_st_loops(st):
    return st[3][4]

# Returns the compilation target string ("x86-64", "aarch64", or "portable") for impl selection.
def xa_air_rt_st_target(st):
    return st[3][5]

# Returns the module-wide routine-name to return-type-list map for call lowering.
def xa_air_rt_st_sigs(st):
    return st[3][6]

# Returns the declared return-type list of the routine currently being lowered.
def xa_air_rt_st_rets(st):
    return st[3][7]

# Returns the ordered list of in-scope lexical slot IDs eligible for join-point block parameters.
def xa_air_rt_st_asids(st):
    return st[3][8]

# Functionally replaces the 9-slot cold state vector while keeping all hot slots.
def xa_air_rt_st_with_cold(st, ncold):
    return [st[0], st[1], st[2], ncold, st[4], st[5], st[6]]

# Updates the open basic block descriptor, current instruction list, and closed block list.
def xa_air_rt_st_set_blk(st, cbid, bname, bparams, battrs, insts_rev, fblks_rev):
    return [
        st[0],
        insts_rev,
        fblks_rev,
        st[3],
        st[4],
        st[5],
        (None if (cbid is None) else [bname, bparams, battrs])
    ]

# Updates the SSA value/block ID counters and reserved-name set after allocating a fresh name.
def xa_air_rt_st_set_ids(st, vid, bid, used):
    return [vid, st[1], st[2], st[3], bid, used, st[6]]

# Replaces lexical environment, slot-type/value maps, and active slot-ID list on scope changes.
def xa_air_rt_st_set_vars(st, sid_cnt, env, stys, svals, asids):
    c = st[3]
    return xa_air_rt_st_with_cold(st, [sid_cnt, env, stys, svals, c[4], c[5], c[6], c[7], asids])

# Replaces only the current slot-ID to SSA-operand map (used on set! and CFG joins).
def xa_air_rt_st_set_svals(st, svals):
    c = st[3]
    return xa_air_rt_st_with_cold(st, [c[0], c[1], c[2], svals, c[4], c[5], c[6], c[7], c[8]])

# Replaces the active while-loop stack when entering or leaving a loop body.
def xa_air_rt_st_set_loops(st, loops):
    c = st[3]
    return xa_air_rt_st_with_cold(st, [c[0], c[1], c[2], c[3], loops, c[5], c[6], c[7], c[8]])

# Probes prefixed numeric candidates until finding an unused SSA value or block name.
def xa_air_rt_fresh_name_loop(pfx, id, used):
    cand = (pfx + number_to_string(id))
    if al_truthy(xa_sb_has_p(cand, used)):
        return xa_air_rt_fresh_name_loop(pfx, al_wrap((id + 1)), used)
    else:
        return [cand, al_wrap((id + 1)), xa_sb_put(cand, True, used)]

# Allocates a collision-free SSA value name with the given prefix and advances the value counter.
def xa_air_rt_fresh_val(pfx, st):
    r = xa_air_rt_fresh_name_loop(pfx, xa_air_rt_st_vid(st), xa_air_rt_st_used(st))
    return cons(nth(0, r), xa_air_rt_st_set_ids(st, nth(1, r), xa_air_rt_st_bid(st), nth(2, r)))

# Allocates a collision-free basic block label with the given prefix and advances the block counter.
def xa_air_rt_fresh_blk(pfx, st):
    r = xa_air_rt_fresh_name_loop(pfx, xa_air_rt_st_bid(st), xa_air_rt_st_used(st))
    return cons(nth(0, r), xa_air_rt_st_set_ids(st, xa_air_rt_st_vid(st), nth(1, r), nth(2, r)))

# Opens a new basic block with empty instruction list, ready to receive lowered AIR instructions.
def xa_air_rt_open_blk(bname, bparams, battrs, st):
    return xa_air_rt_st_set_blk(st, 1, bname, bparams, battrs, None, xa_air_rt_st_fblks(st))

# Appends an AIR instruction to the currently open block, dropping instructions in unreachable code.
def xa_air_rt_push_inst(ins, st):
    if (not al_truthy(xa_air_rt_st_open_p(st))):
        return st
    else:
        return [st[0], cons(ins, st[1]), st[2], st[3], st[4], st[5], st[6]]

# Finalizes the open basic block with its terminator and pushes it onto the closed-blocks list.
def xa_air_rt_close_blk(term, st):
    if (not al_truthy(xa_air_rt_st_open_p(st))):
        return st
    else:
        fb = [
            xa_air_rt_st_bname(st),
            xa_air_rt_st_bparams(st),
            reverse(xa_air_rt_st_insts(st)),
            term,
            xa_air_rt_st_battrs(st)
        ]
        return xa_air_rt_st_set_blk(st, None, None, None, None, None, cons(fb, xa_air_rt_st_fblks(st)))

# Emits a single-result AIR instruction with attributes, returning ((var . ty) . next-state); the fresh
# name and the instruction push share one hot-state rebuild (the push is dropped in unreachable code).
def xa_air_rt_emit1_attrs(pfx, ty, op, args, attrs, st):
    r = xa_air_rt_fresh_name_loop(pfx, st[0], st[5])
    vn = head(r)
    ins = xa_air_mk_inst([[vn, ty]], op, args, None, None, attrs)
    insts = (st[1] if (st[6] is None) else cons(ins, st[1]))
    return cons(cons([sym("var"), vn], ty), [nth(1, r), insts, st[2], st[3], st[4], nth(2, r), st[6]])

# Emits a single-result AIR instruction without extra attributes, returning ((var . ty) . next-state).
def xa_air_rt_emit1(pfx, ty, op, args, st):
    return xa_air_rt_emit1_attrs(pfx, ty, op, args, None, st)

# Emits a zero-result side-effecting AIR instruction carrying explicit attributes (e.g. memory ordering).
def xa_air_rt_emit0_attrs(op, args, attrs, st):
    return xa_air_rt_push_inst(xa_air_mk_inst(None, op, args, None, None, attrs), st)

# Emits a zero-result side-effecting AIR instruction (stores, fences, memcpy, void calls).
def xa_air_rt_emit0(op, args, st):
    return xa_air_rt_emit0_attrs(op, args, None, st)

# Allocates a new lexical slot ID, binding a source variable name to its AIR type and initial operand.
def xa_air_rt_bind_slot(nm, ty, op, st):
    sid = xa_air_rt_st_sid(st)
    env = xa_sb_put(nm, sid, xa_air_rt_st_env(st))
    stys = xa_sb_put(sid, ty, xa_air_rt_st_stys(st))
    svals = xa_sb_put(sid, op, xa_air_rt_st_svals(st))
    asids = cons(sid, xa_air_rt_st_asids(st))
    return xa_air_rt_st_set_vars(st, al_wrap((sid + 1)), env, stys, svals, asids)

# Collects identifier names introduced by a let/let*/let-mv binding list for shadowing analysis.
def xa_air_rt_extract_bindings_names(bs, acc):
    if (bs is None):
        return acc
    else:
        b = head(bs)
        if (pairp(b) and pairp(tail(b))):
            nm = xa_air_ident_str(head(b))
            return xa_air_rt_extract_bindings_names(tail(bs), (cons(nm, acc) if stringp(nm) else acc))
        else:
            return xa_air_rt_extract_bindings_names(tail(bs), acc)

# Masks shadowed local variable names to nil in a scan environment so inner set! forms are ignored.
def xa_air_rt_shadow_env(names, env):
    if (names is None):
        return env
    else:
        return xa_air_rt_shadow_env(tail(names), xa_sb_put(head(names), None, env))

# Worklist-scans a while-loop body for outer slot IDs mutated by set! to determine loop-header SSA params.
def xa_air_rt_scan_mut_loop(wl, sids_rev, seen):
    if (wl is None):
        return reverse(sids_rev)
    else:
        item = head(wl)
        rem = tail(wl)
        form = head(item)
        env = tail(item)
        if (not (pairp(form) and al_truthy(xa_air_proper_list_p(form)))):
            return xa_air_rt_scan_mut_loop(rem, sids_rev, seen)
        else:
            hd = xa_air_rt_kw_str(head(form))
            if al_equal(hd, "set!"):
                nm = xa_air_ident_str(nth(1, form))
                h = (xa_sb_get(nm, env) if stringp(nm) else None)
                sid = (None if (h is None) else tail(h))
                if ((not (sid is None)) and (xa_air_rt_in_list_p(sid, seen) is None)):
                    return xa_air_rt_scan_mut_loop(rem, cons(sid, sids_rev), cons(sid, seen))
                else:
                    return xa_air_rt_scan_mut_loop(rem, sids_rev, seen)
            elif (al_equal(hd, "let") or al_equal(hd, "let*")):
                bnames = xa_air_rt_extract_bindings_names(nth(1, form), None)
                nenv = xa_air_rt_shadow_env(bnames, env)
                body = tail(tail(form))
                wl1 = xa_air_rt_push_forms(body, nenv, rem)
                return xa_air_rt_scan_mut_loop(wl1, sids_rev, seen)
            elif al_equal(hd, "let-mv"):
                bnames = xa_air_rt_extract_bindings_names(nth(1, form), None)
                nenv = xa_air_rt_shadow_env(bnames, env)
                body = tail(tail(tail(form)))
                wl1 = xa_air_rt_push_forms(body, nenv, rem)
                return xa_air_rt_scan_mut_loop(wl1, sids_rev, seen)
            elif al_equal(hd, "if"):
                w0 = (cons(cons(nth(3, form), env), rem) if (xa_list_len(form) >= 4) else rem)
                w1 = (cons(cons(nth(2, form), env), w0) if (xa_list_len(form) >= 3) else w0)
                return xa_air_rt_scan_mut_loop(w1, sids_rev, seen)
            elif (al_equal(hd, "progn") or
                al_equal(hd, "when") or
                al_equal(hd, "unless") or
                al_equal(hd, "while")):
                sub = (tail(form) if al_equal(hd, "progn") else tail(tail(form)))
                return xa_air_rt_scan_mut_loop(xa_air_rt_push_forms(sub, env, rem), sids_rev, seen)
            elif al_equal(hd, "impl"):
                wl1 = xa_air_rt_push_impl_bodies(tail(form), env, rem)
                return xa_air_rt_scan_mut_loop(wl1, sids_rev, seen)
            else:
                return xa_air_rt_scan_mut_loop(rem, sids_rev, seen)

# Pairs each form with its lexical scan environment and prepends them onto the mutation-scan worklist.
def xa_air_rt_push_forms_acc(xs, env, acc, wl):
    if (xs is None):
        return xa_rev_prepend(acc, wl)
    else:
        return xa_air_rt_push_forms_acc(tail(xs), env, cons(cons(head(xs), env), acc), wl)

# Enqueues a sequence of AST forms under one scan environment onto the mutation-scan worklist.
def xa_air_rt_push_forms(xs, env, wl):
    return xa_air_rt_push_forms_acc(xs, env, None, wl)

# Enqueues all target-conditional (impl ...) arm bodies for conservative loop-mutation analysis.
def xa_air_rt_push_impl_bodies(arms, env, wl):
    if (arms is None):
        return wl
    else:
        arm = head(arms)
        return xa_air_rt_push_impl_bodies(tail(arms), env, (xa_air_rt_push_forms(tail(arm), env, wl) if pairp(arm) else wl))

# Parses an Alien-S v2 routine parameter list ((name ty) ...) into AIR parameter descriptors.
def xa_air_rt_parse_param_list(pforms, acc):
    if (pforms is None):
        return reverse(acc)
    else:
        p = head(pforms)
        if (not (pairp(p) and al_equal(xa_list_len(p), 2))):
            raise RuntimeError("xa-air-rt: routine param must be (name ty)")
        else:
            nm = xa_air_ident_str(nth(0, p))
            ty = xa_air_rt_parse_ty(nth(1, p))
            return xa_air_rt_parse_param_list(tail(pforms), cons([nm, ty, None], acc))

# Parses and validates a routine's (-> (ty ...)) return-type list.
def xa_air_rt_parse_ret_list(rforms, acc):
    if (rforms is None):
        return reverse(acc)
    else:
        return xa_air_rt_parse_ret_list(tail(rforms), cons(xa_air_rt_parse_ty(head(rforms)), acc))

# Extracts string label aliases from an (entry ...) routine attribute.
def xa_air_rt_parse_entry_names(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        s = xa_air_rt_lbl_str(head(xs))
        if stringp(s):
            return xa_air_rt_parse_entry_names(tail(xs), cons(s, acc))
        else:
            raise RuntimeError("xa-air-rt: invalid entry alias name")

# Parses a routine's (attrs ...) clause into normalized AIR attribute strings and (entry ...) pairs.
def xa_air_rt_parse_attrs(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        a = head(xs)
        if (symbolp(a) or stringp(a)):
            return xa_air_rt_parse_attrs(tail(xs), cons(xa_air_rt_kw_str(a), acc))
        elif (pairp(a) and al_truthy(xa_air_proper_list_p(a))):
            hd = xa_air_rt_kw_str(head(a))
            if al_equal(hd, "entry"):
                return xa_air_rt_parse_attrs(tail(xs), cons(cons("entry", xa_air_rt_parse_entry_names(tail(a), None)), acc))
            else:
                return xa_air_rt_parse_attrs(tail(xs), cons(cons(hd, tail(a)), acc))
        else:
            raise RuntimeError("xa-air-rt: invalid routine attr")

# Parses a top-level (routine name params [-> rets] [(attrs ...)] body...) header.
def xa_air_rt_parse_routine_hdr(form):
    if (not (pairp(form) and al_truthy(xa_air_proper_list_p(form)) and (xa_list_len(form) >= 3))):
        raise RuntimeError("xa-air-rt: malformed routine form")
    else:
        hd = xa_air_rt_kw_str(nth(0, form))
        fname = xa_air_rt_lbl_str(nth(1, form))
        params = xa_air_rt_parse_param_list(nth(2, form), None)
        tail0 = tail(tail(tail(form)))
        has_arrow = (pairp(tail0) and al_equal(xa_air_rt_kw_str(head(tail0)), "->"))
        rets = (
            (lambda rf: (None if (rf is None) else xa_air_rt_parse_ret_list(rf, None)))(nth(1, tail0))
            if al_truthy(has_arrow)
            else None
        )
        tail1 = (tail(tail(tail0)) if al_truthy(has_arrow) else tail0)
        has_attrs = (
            pairp(tail1) and
            (pairp(head(tail1)) and al_equal(xa_air_rt_kw_str(head(head(tail1))), "attrs"))
        )
        attrs = (xa_air_rt_parse_attrs(tail(head(tail1)), None) if al_truthy(has_attrs) else None)
        body = (tail(tail1) if al_truthy(has_attrs) else tail1)
        if ((not al_equal(hd, "routine")) or (not stringp(fname))):
            raise RuntimeError("xa-air-rt: expected (routine name ...)")
        else:
            return [fname, params, rets, attrs, body]

# Reports whether an external hand-assembled trampoline symbol is a non-GC leaf (read/write only).
def xa_air_rt_nogc_ext_p(fnm):
    return al_equal(fnm, "rt_sha256_blocks_shani")

# Seeds the routine signature map with return types for hand-assembled trampolines and GC/allocator entries.
def xa_air_rt_default_sigs():
    m = {}
    m_2 = xa_sb_put("rt_gc_entry", None, m)
    m_3 = xa_sb_put("rt_alloc", ["i64"], m_2)
    m_4 = xa_sb_put("rt_alloc_slow", ["i64"], m_3)
    m_5 = xa_sb_put("rt_call_clo", ["val"], m_4)
    m_6 = xa_sb_put("rt_call_clo_vec", ["val"], m_5)
    m_7 = xa_sb_put("rt_clone_thread", ["i64"], m_6)
    m_8 = xa_sb_put("rt_jit_invoke_tramp", ["val"], m_7)
    m_9 = xa_sb_put("rt_sb_longjmp", None, m_8)
    m_10 = xa_sb_put("rt_sha256_blocks_shani", None, m_9)
    m_11 = xa_sb_put("rt_b_xa_try", ["val"], m_10)
    m_12 = xa_sb_put("rt_unwind_return", None, m_11)
    m_13 = xa_sb_put("rt_lib_run_init_on_tc", ["i64"], m_12)
    m_14 = xa_sb_put("xa_init_program", None, m_13)
    return m_14

# Pre-scans module forms to collect every routine's declared return-type list before lowering calls.
def xa_air_rt_scan_mod_sigs(forms, sigs):
    if (forms is None):
        return sigs
    else:
        f = head(forms)
        if (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "routine")):
            hdr = xa_air_rt_parse_routine_hdr(f)
            return xa_air_rt_scan_mod_sigs(tail(forms), xa_sb_put(nth(0, hdr), nth(2, hdr), sigs))
        else:
            return xa_air_rt_scan_mod_sigs(tail(forms), sigs)

# Returns true if form x is a proper list of exact length n.
def xa_air_rt_s_form_p(x, n):
    return (
        (al_bool(al_num_eq(xa_list_len(x), n)) if al_truthy(xa_air_proper_list_p(x)) else None)
        if pairp(x)
        else None
    )

# Validates a typed Alien-S identifier symbol, rejecting empty, nil/t, and reserved xa-s- names.
def xa_air_rt_s_name(x):
    if (symbolp(x) and (not (x is None)) and (not al_eq(x, True))):
        s = symbol_to_string(x)
        if al_num_eq(al_len(s), 0):
            raise RuntimeError("Alien-S: empty identifier")
        elif ((al_len(s) >= 5) and al_equal(al_sub(s, 0, 5), "xa-s-")):
            raise RuntimeError("Alien-S: names beginning with xa-s- are reserved")
        else:
            return s
    else:
        raise RuntimeError("Alien-S: expected an identifier")

# Looks up an identifier in the typed Alien-S lexical environment or fails on unbound names.
def xa_air_rt_s_binding(x, env):
    nm = xa_air_rt_s_name(x)
    entry = xa_sb_get(nm, env)
    if (entry is None):
        raise RuntimeError(("Alien-S: unbound name " + nm))
    else:
        return tail(entry)

# Resolves a borrowed byte-slice parameter binding, rejecting scalar i64 locals.
def xa_air_rt_s_slice(x, env):
    b = xa_air_rt_s_binding(x, env)
    if pairp(b):
        return b
    else:
        raise RuntimeError("Alien-S: expected a (slice u8) parameter")

# Resolve a writable (slice u8 mut) parameter binding, rejecting read-only slices and scalars.
def xa_air_rt_s_mut_slice(x, env):
    b = xa_air_rt_s_binding(x, env)
    if (pairp(b) and al_truthy(nth(2, b))):
        return b
    else:
        raise RuntimeError("Alien-S: put! requires a (slice u8 mut) parameter")

# Parses typed Alien-S parameters into the lexical env, flattened 64-bit ABI params, and hoisted ptr binds.
def xa_air_rt_s_params(ps, env, abi_rev, ptr_rev):
    if (ps is None):
        return [env, reverse(abi_rev), reverse(ptr_rev)]
    else:
        p = head(ps)
        valid = (
            True
            if al_truthy(xa_air_rt_s_form_p(p, 2))
            else raise_err("Alien-S: expected (name type) parameter")
        )
        nm = xa_air_rt_s_name(head(p))
        ty = nth(1, p)
        if (not (xa_sb_get(nm, env) is None)):
            raise RuntimeError(("Alien-S: duplicate parameter " + nm))
        elif al_eq(ty, sym("i64")):
            return xa_air_rt_s_params(tail(ps), xa_sb_put(nm, sym("i64"), env), cons(p, abi_rev), ptr_rev)
        elif (al_equal(ty, [sym("slice"), sym("u8")]) or al_equal(ty, [sym("slice"), sym("u8"), sym("mut")])):
            base = string_to_symbol(("xa-s-base-" + nm))
            len_2 = string_to_symbol(("xa-s-len-" + nm))
            ptr = string_to_symbol(("xa-s-ptr-" + nm))
            mut = al_equal(ty, [sym("slice"), sym("u8"), sym("mut")])
            return xa_air_rt_s_params(tail(ps), xa_sb_put(nm, [ptr, len_2, mut], env), cons([len_2, sym("i64")], cons([base, sym("i64")], abi_rev)), cons([ptr, sym("ptr"), [sym("i64->ptr"), base]], ptr_rev))
        else:
            raise RuntimeError("Alien-S: expected i64, (slice u8), or (slice u8 mut) parameter")

# Atom naming the constant zero in bounds facts.
def xa_air_rt_s_zero():
    return "xa-s-zero"

# Returns true if k is an integer with |k| < 2^31, the only constants bounds facts carry.
def xa_air_rt_s_small_p(k):
    return (
        numberp(k) and
        (al_bool((not f64p(k))) and (al_bool((k >= -2147483648)) and al_bool((k <= 2147483647))))
    )

# Records fact a - b <= c, dropping trivial or oversized facts and keeping only the tightest c per (a, b).
def xa_air_rt_s_fact_add(fs, a, b, c):
    if (not al_truthy(xa_air_rt_s_small_p(c))):
        return fs
    elif (al_equal(a, b) and (c >= 0)):
        return fs
    else:
        return xa_air_rt_s_fact_add_loop(fs, fs, a, b, c, None)

# Scans for an existing (a b c') fact: keeps fs when c' <= c, replaces it when c is tighter, else prepends.
def xa_air_rt_s_fact_add_loop(fs, xs, a, b, c, acc):
    if (xs is None):
        return cons([a, b, c], fs)
    elif (al_equal(nth(0, head(xs)), a) and al_equal(nth(1, head(xs)), b)):
        if (nth(2, head(xs)) <= c):
            return fs
        else:
            return xa_rev_prepend(acc, cons([a, b, c], tail(xs)))
    else:
        return xa_air_rt_s_fact_add_loop(fs, tail(xs), a, b, c, cons(head(xs), acc))

# Records every fact of xs into fs.
def xa_air_rt_s_fact_add_all(fs, xs):
    if (xs is None):
        return fs
    else:
        return xa_air_rt_s_fact_add_all(xa_air_rt_s_fact_add(fs, nth(0, head(xs)), nth(1, head(xs)), nth(2, head(xs))), tail(xs))

# One Bellman-Ford pass: each fact (a b c) relaxes edge b -> a with weight c; returns (changed . dist).
def xa_air_rt_s_relax(cs, dist, changed):
    if (cs is None):
        return cons(changed, dist)
    else:
        c = head(cs)
        db = xa_sb_get_val(nth(1, c), dist)
        if (db is None):
            return xa_air_rt_s_relax(tail(cs), dist, changed)
        else:
            nd = (db + nth(2, c))
            da = xa_sb_get_val(nth(0, c), dist)
            if ((da is None) or (nd < da)):
                return xa_air_rt_s_relax(tail(cs), xa_sb_put(nth(0, c), nd, dist), True)
            else:
                return xa_air_rt_s_relax(tail(cs), dist, changed)

# Repeats relaxation passes until stable; returns nil if a pass still changes after the bound (contradictory facts).
def xa_air_rt_s_dists_loop(fs, dist, rounds):
    r = xa_air_rt_s_relax(fs, dist, None)
    if (head(r) is None):
        return tail(r)
    elif (rounds <= 0):
        return None
    else:
        return xa_air_rt_s_dists_loop(fs, tail(r), al_wrap((rounds - 1)))

# Maps each atom x reachable from src to the tightest c with x - src <= c, or nil when the facts contradict.
def xa_air_rt_s_dists(fs, src):
    return xa_air_rt_s_dists_loop(fs, xa_sb_put(src, 0, {}), xa_list_len(fs))

# Returns the tightest derivable c with a - b <= c, or nil when unbounded or contradictory.
def xa_air_rt_s_bound(fs, a, b):
    if al_equal(a, b):
        return 0
    else:
        d = xa_air_rt_s_dists(fs, b)
        if (d is None):
            return None
        else:
            return xa_sb_get_val(a, d)

# Returns true if fs holds a direct fact (a b c') with c' <= c (the common one-step case, no path search).
def xa_air_rt_s_direct_p(fs, a, b, c):
    if (fs is None):
        return None
    elif (al_equal(nth(0, head(fs)), a) and al_equal(nth(1, head(fs)), b) and (nth(2, head(fs)) <= c)):
        return True
    else:
        return xa_air_rt_s_direct_p(tail(fs), a, b, c)

# Returns true if a - b <= c follows from fs.
def xa_air_rt_s_prove(fs, a, b, c):
    if al_truthy(xa_air_rt_s_direct_p(fs, a, b, c)):
        return True
    else:
        k = xa_air_rt_s_bound(fs, a, b)
        return (al_bool((not (k is None))) and al_bool((k <= c)))

# Reverses every fact edge, so distances from x give bounds of x - y instead of y - x.
def xa_air_rt_s_rev(fs, acc):
    if (fs is None):
        return acc
    else:
        return xa_air_rt_s_rev(tail(fs), cons([nth(1, head(fs)), nth(0, head(fs)), nth(2, head(fs))], acc))

# Collects the distinct atoms mentioned by fs onto acc.
def xa_air_rt_s_atoms(fs, acc):
    if (fs is None):
        return acc
    else:
        a = nth(0, head(fs))
        b = nth(1, head(fs))
        acc1 = (acc if al_truthy(xa_air_rt_in_list_p(a, acc)) else cons(a, acc))
        return xa_air_rt_s_atoms(tail(fs), (acc1 if al_truthy(xa_air_rt_in_list_p(b, acc1)) else cons(b, acc1)))

# Adds edge (atom src 0) for every atom, giving one source that reaches the whole fact graph.
def xa_air_rt_s_src_edges(atoms, src, acc):
    if (atoms is None):
        return acc
    else:
        return xa_air_rt_s_src_edges(tail(atoms), src, cons([head(atoms), src, 0], acc))

# Returns true unless fs is contradictory (a negative cycle, i.e. an unreachable program point).
def xa_air_rt_s_feasible_p(fs):
    return al_bool((not (xa_air_rt_s_dists(xa_air_rt_s_src_edges(xa_air_rt_s_atoms(fs, None), "xa-s-src", fs), "xa-s-src") is None)))

# Splits fs around atom x into (ins outs rest): ins are (u x c) facts and outs are (x v c) facts. A self-loop
# (x x c) (c < 0: contradictory facts, an unreachable point) moves to rest as (zero zero c), keeping the
# contradiction without mentioning x.
def xa_air_rt_s_split(fs, x, ins, outs, rest):
    if (fs is None):
        return [ins, outs, rest]
    elif (al_equal(nth(0, head(fs)), x) and al_equal(nth(1, head(fs)), x)):
        return xa_air_rt_s_split(tail(fs), x, ins, outs, cons([xa_air_rt_s_zero(), xa_air_rt_s_zero(), nth(2, head(fs))], rest))
    elif al_equal(nth(1, head(fs)), x):
        return xa_air_rt_s_split(tail(fs), x, cons(head(fs), ins), outs, rest)
    elif al_equal(nth(0, head(fs)), x):
        return xa_air_rt_s_split(tail(fs), x, ins, cons(head(fs), outs), rest)
    else:
        return xa_air_rt_s_split(tail(fs), x, ins, outs, cons(head(fs), rest))

# Combines one (u x c1) fact with every (x v c2) fact into u - v <= c1 + c2.
def xa_air_rt_s_elim_pair(in_, outs, fs):
    if (outs is None):
        return fs
    else:
        return xa_air_rt_s_elim_pair(in_, tail(outs), xa_air_rt_s_fact_add(fs, nth(0, in_), nth(1, head(outs)), (nth(2, in_) + nth(2, head(outs)))))

# Combines every (u x c1) fact with every (x v c2) fact.
def xa_air_rt_s_elim_ins(ins, outs, fs):
    if (ins is None):
        return fs
    else:
        return xa_air_rt_s_elim_ins(tail(ins), outs, xa_air_rt_s_elim_pair(head(ins), outs, fs))

# Forgets atom x but keeps every fact it implied between other atoms (Fourier-Motzkin elimination).
def xa_air_rt_s_elim(fs, x):
    sp = xa_air_rt_s_split(fs, x, None, None, None)
    return xa_air_rt_s_elim_ins(nth(0, sp), nth(1, sp), nth(2, sp))

# Eliminates every atom named in xs.
def xa_air_rt_s_elim_all(fs, xs):
    if (xs is None):
        return fs
    else:
        return xa_air_rt_s_elim_all(xa_air_rt_s_elim(fs, head(xs)), tail(xs))

# Rewrites facts for x := x + k: (x b c) becomes (x b c+k) and (a x c) becomes (a x c-k); a self-loop
# (x x c) is unchanged by the shift.
def xa_air_rt_s_shift(fs, x, k, acc):
    if (fs is None):
        return acc
    else:
        f = head(fs)
        a = nth(0, f)
        b = nth(1, f)
        c = nth(2, f)
        return xa_air_rt_s_shift(tail(fs), x, k, (xa_air_rt_s_fact_add(acc, a, b, c) if (al_equal(a, x) and al_equal(b, x)) else (xa_air_rt_s_fact_add(acc, a, b, (c + k)) if al_equal(a, x) else (xa_air_rt_s_fact_add(acc, a, b, (c - k)) if al_equal(b, x) else xa_air_rt_s_fact_add(acc, a, b, c)))))

# Returns the larger of two bounds.
def xa_air_rt_s_max(a, b):
    if (a > b):
        return a
    else:
        return b

# Adds the join of both paths' bounds of each a - src (a in atoms) to acc.
def xa_air_rt_s_join_dst(atoms, src, d1, d2, acc):
    if (atoms is None):
        return acc
    else:
        a = head(atoms)
        e1 = (None if ((d1 is None) or al_equal(a, src)) else xa_sb_get_val(a, d1))
        e2 = (None if ((d2 is None) or al_equal(a, src)) else xa_sb_get_val(a, d2))
        return xa_air_rt_s_join_dst(tail(atoms), src, d1, d2, (
            acc
            if ((e1 is None) or (e2 is None))
            else xa_air_rt_s_fact_add(acc, a, src, xa_air_rt_s_max(e1, e2))
        ))

# Adds joined bounds for every source atom in srcs.
def xa_air_rt_s_join_src(srcs, atoms, f1, f2, acc):
    if (srcs is None):
        return acc
    else:
        b = head(srcs)
        return xa_air_rt_s_join_src(tail(srcs), atoms, f1, f2, xa_air_rt_s_join_dst(atoms, b, xa_air_rt_s_dists(f1, b), xa_air_rt_s_dists(f2, b), acc))

# Keeps the atoms of xs that also occur in ys.
def xa_air_rt_s_common(xs, ys, acc):
    if (xs is None):
        return acc
    elif al_truthy(xa_air_rt_in_list_p(head(xs), ys)):
        return xa_air_rt_s_common(tail(xs), ys, cons(head(xs), acc))
    else:
        return xa_air_rt_s_common(tail(xs), ys, acc)

# Facts holding after either of two paths: every bound derivable on both, at the weaker constant
# (only atoms mentioned on both paths can be bounded on both; a contradictory path contributes nothing).
def xa_air_rt_s_join(f1, f2):
    if al_equal(f1, f2):
        return f1
    elif (not al_truthy(xa_air_rt_s_feasible_p(f1))):
        return f2
    elif (not al_truthy(xa_air_rt_s_feasible_p(f2))):
        return f1
    else:
        atoms = xa_air_rt_s_common(xa_air_rt_s_atoms(f1, None), xa_air_rt_s_atoms(f2, None), None)
        return xa_air_rt_s_join_src(atoms, atoms, f1, f2, None)

# Joins a list of break-point fact sets into fs.
def xa_air_rt_s_join_all(fss, fs):
    if (fss is None):
        return fs
    else:
        return xa_air_rt_s_join_all(tail(fss), xa_air_rt_s_join(head(fss), fs))

# Returns true if the source expression x mentions any symbol in names.
def xa_air_rt_s_mentions_p(stk, names):
    if (stk is None):
        return None
    elif symbolp(head(stk)):
        if al_truthy(xa_air_rt_in_list_p(head(stk), names)):
            return True
        else:
            return xa_air_rt_s_mentions_p(tail(stk), names)
    elif pairp(head(stk)):
        return xa_air_rt_s_mentions_p(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), names)
    else:
        return xa_air_rt_s_mentions_p(tail(stk), names)

# Collects the names assigned by set! anywhere in a statement worklist (conservatively ignoring shadowing).
def xa_air_rt_s_assigned(stk, acc):
    if (stk is None):
        return acc
    elif (not pairp(head(stk))):
        return xa_air_rt_s_assigned(tail(stk), acc)
    elif (al_eq(head(head(stk)), sym("set!")) and pairp(tail(head(stk))) and symbolp(nth(1, head(stk)))):
        nm = symbol_to_string(nth(1, head(stk)))
        return xa_air_rt_s_assigned(tail(stk), (acc if al_truthy(xa_air_rt_in_list_p(nm, acc)) else cons(nm, acc)))
    else:
        return xa_air_rt_s_assigned(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc)

# Returns true if atom p plus constant k stays in i64 range: some fact bounds p away from the end k moves toward.
# Against zero the bound itself must leave room (k > 0: p <= e needs e <= INT64_MAX - k; k < 0: p >= -e needs
# e <= 2^63 + k); against another atom y (itself in i64 range) it must keep a margin of |k|.
def xa_air_rt_s_room_p(fs, p, k):
    if (al_equal(p, xa_air_rt_s_zero()) or al_num_eq(k, 0)):
        return True
    elif (k > 0):
        return xa_air_rt_s_room_keys(xa_air_rt_s_atoms(fs, None), xa_air_rt_s_dists(xa_air_rt_s_rev(fs, None), p), p, (0 - k), (9223372036854775807 - k))
    else:
        return xa_air_rt_s_room_keys(xa_air_rt_s_atoms(fs, None), xa_air_rt_s_dists(fs, p), p, k, (9223372036854775808 + k))

# Scans atoms ks for zero bounded by at most zcap in distance map d, or another non-p atom bounded by at most lim.
def xa_air_rt_s_room_keys(ks, d, p, lim, zcap):
    if ((ks is None) or (d is None)):
        return None
    else:
        e = (None if al_equal(head(ks), p) else xa_sb_get_val(head(ks), d))
        if (e is None):
            return xa_air_rt_s_room_keys(tail(ks), d, p, lim, zcap)
        elif al_equal(head(ks), xa_air_rt_s_zero()):
            if (e <= zcap):
                return True
            else:
                return xa_air_rt_s_room_keys(tail(ks), d, p, lim, zcap)
        elif (e <= lim):
            return True
        else:
            return xa_air_rt_s_room_keys(tail(ks), d, p, lim, zcap)

# Collects the symbols occurring anywhere in the forms of worklist stk onto acc.
def xa_air_rt_s_syms(stk, acc):
    if (stk is None):
        return acc
    elif symbolp(head(stk)):
        return xa_air_rt_s_syms(tail(stk), (
            acc
            if ((head(stk) is None) or al_truthy(xa_air_rt_in_list_p(head(stk), acc)))
            else cons(head(stk), acc)
        ))
    elif pairp(head(stk)):
        return xa_air_rt_s_syms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc)
    else:
        return xa_air_rt_s_syms(tail(stk), acc)

# Collects the symbols of the forms in stk that can carry an index-relevant value onto acc: subforms headed by
# at, at-unchecked or load-u64 yield loaded data, so neither their slice nor their index symbols count.
def xa_air_rt_s_flow_syms(stk, acc):
    if (stk is None):
        return acc
    elif symbolp(head(stk)):
        return xa_air_rt_s_flow_syms(tail(stk), (
            acc
            if ((head(stk) is None) or al_truthy(xa_air_rt_in_list_p(head(stk), acc)))
            else cons(head(stk), acc)
        ))
    elif (pairp(head(stk)) and
        al_truthy(xa_air_rt_in_list_p(head(head(stk)), [sym("at"), sym("at-unchecked"), sym("load-u64")]))):
        return xa_air_rt_s_flow_syms(tail(stk), acc)
    elif pairp(head(stk)):
        return xa_air_rt_s_flow_syms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc)
    else:
        return xa_air_rt_s_flow_syms(tail(stk), acc)

# Collects the symbols a value can be a linear alias of: locals and slices of (len s) reached through +, -
# and the arms of an if-expression (other operators and loads cannot alias an index for the prover).
def xa_air_rt_s_value_syms(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        if symbolp(x):
            return xa_air_rt_s_value_syms(tail(stk), (acc if ((x is None) or al_truthy(xa_air_rt_in_list_p(x, acc))) else cons(x, acc)))
        elif (al_truthy(xa_air_rt_s_form_p(x, 2)) and al_eq(head(x), sym("len"))):
            return xa_air_rt_s_value_syms(cons(nth(1, x), tail(stk)), acc)
        elif (al_truthy(xa_air_rt_s_form_p(x, 3)) and (al_eq(head(x), sym("+")) or al_eq(head(x), sym("-")))):
            return xa_air_rt_s_value_syms(cons(nth(1, x), cons(nth(2, x), tail(stk))), acc)
        elif (al_truthy(xa_air_rt_s_form_p(x, 4)) and al_eq(head(x), sym("if"))):
            return xa_air_rt_s_value_syms(cons(nth(2, x), cons(nth(3, x), tail(stk))), acc)
        else:
            return xa_air_rt_s_value_syms(tail(stk), acc)

# Adds the symbols of xs missing from rel; returns (changed . rel).
def xa_air_rt_s_rel_add(xs, rel, changed):
    if (xs is None):
        return cons(changed, rel)
    elif al_truthy(xa_air_rt_in_list_p(head(xs), rel)):
        return xa_air_rt_s_rel_add(tail(xs), rel, changed)
    else:
        return xa_air_rt_s_rel_add(tail(xs), cons(head(xs), rel), True)

# Returns true if any symbol of xs is in rel.
def xa_air_rt_s_rel_any_p(xs, rel):
    if (xs is None):
        return None
    elif al_truthy(xa_air_rt_in_list_p(head(xs), rel)):
        return True
    else:
        return xa_air_rt_s_rel_any_p(tail(xs), rel)

# Relevance flows both ways across one assignment or binding of name x to e: a relevant x makes the symbols
# e may alias relevant, and a relevant one of them makes x relevant (x may alias it). Returns (changed . rel).
def xa_air_rt_s_rel_flow(x, e, rel, changed):
    xs = xa_air_rt_s_value_syms([e], None)
    if al_truthy(xa_air_rt_in_list_p(x, rel)):
        return xa_air_rt_s_rel_add(xs, rel, changed)
    elif al_truthy(xa_air_rt_s_rel_any_p(xs, rel)):
        return xa_air_rt_s_rel_add([x], rel, changed)
    else:
        return cons(changed, rel)

# Applies the relevance flow rule to every (name i64 init) binding of a let/let* list.
def xa_air_rt_s_rel_binds(bs, rel, changed):
    if (not pairp(bs)):
        return cons(changed, rel)
    elif (al_truthy(xa_air_rt_s_form_p(head(bs), 3)) and symbolp(head(head(bs)))):
        r = xa_air_rt_s_rel_flow(head(head(bs)), nth(2, head(bs)), rel, changed)
        return xa_air_rt_s_rel_binds(tail(bs), tail(r), head(r))
    else:
        return xa_air_rt_s_rel_binds(tail(bs), rel, changed)

# One relevance pass over a worklist of source forms: index operands of at/load-u64/put! are relevant; relevance
# flows both ways across assignments and bindings and to every symbol of a comparison that mentions a relevant
# one. Returns (changed . rel).
def xa_air_rt_s_rel_pass(stk, rel, changed):
    if (stk is None):
        return cons(changed, rel)
    else:
        f = head(stk)
        if (not (pairp(f) and al_truthy(xa_air_proper_list_p(f)))):
            return xa_air_rt_s_rel_pass(tail(stk), rel, changed)
        else:
            op = head(f)
            n = xa_list_len(f)
            r = (xa_air_rt_s_rel_add(xa_air_rt_s_syms([nth(2, f)], None), rel, changed) if ((al_eq(op, sym("at")) or al_eq(op, sym("load-u64")) or al_eq(op, sym("put!"))) and (n >= 3)) else (xa_air_rt_s_rel_flow(nth(1, f), nth(2, f), rel, changed) if (al_eq(op, sym("set!")) and al_num_eq(n, 3) and symbolp(nth(1, f))) else (xa_air_rt_s_rel_binds(nth(1, f), rel, changed) if ((al_eq(op, sym("let")) or al_eq(op, sym("let*"))) and (n >= 2)) else ((
                lambda xs:
                    (
                        xa_air_rt_s_rel_add(xs, rel, changed)
                        if al_truthy(xa_air_rt_s_rel_any_p(xs, rel))
                        else cons(changed, rel)
                    )
            )(xa_air_rt_s_flow_syms(tail(f), None)) if (al_num_eq(n, 3) and
                al_truthy(xa_air_rt_in_list_p(op, [
                    sym("<"),
                    sym("<="),
                    sym(">"),
                    sym(">="),
                    sym("="),
                    sym("!="),
                    sym("u<"),
                    sym("u<="),
                    sym("u>"),
                    sym("u>=")
                ]))) else cons(changed, rel)))))
            return xa_air_rt_s_rel_pass(xa_append_fast((f if pairp(op) else tail(f)), tail(stk)), tail(r), head(r))

# Repeats relevance passes over the body until no symbol is added.
def xa_air_rt_s_rel_fix(body, rel):
    r = xa_air_rt_s_rel_pass(body, rel, None)
    if al_truthy(head(r)):
        return xa_air_rt_s_rel_fix(body, tail(r))
    else:
        return tail(r)

# Map of locals that can matter to a bounds proof (by name, flow-insensitively), seeded with the slice
# parameter names so locals tied to a length count; facts about other locals are never recorded, which keeps
# the fact graph small and only ever loses precision.
def xa_air_rt_s_relevant(body, seeds):
    return xa_air_rt_s_rel_map(xa_air_rt_s_rel_fix(body, seeds), {})

# Symbols of the slice parameters in a typed parameter list (the relevance seeds).
def xa_air_rt_s_slice_syms(ps, acc):
    if (not pairp(ps)):
        return acc
    elif (al_truthy(xa_air_rt_s_form_p(head(ps), 2)) and
        pairp(nth(1, head(ps))) and
        symbolp(head(head(ps)))):
        return xa_air_rt_s_slice_syms(tail(ps), cons(head(head(ps)), acc))
    else:
        return xa_air_rt_s_slice_syms(tail(ps), acc)

# Converts a symbol list into a name-string set.
def xa_air_rt_s_rel_map(syms, m):
    if (syms is None):
        return m
    else:
        return xa_air_rt_s_rel_map(tail(syms), xa_sb_put(symbol_to_string(head(syms)), True, m))

# Returns true if fact atom a may carry facts: zero, slice lengths, and relevant locals (all, if no set is known).
def xa_air_rt_s_rel_p(a, env):
    rel = xa_sb_get_val("xa-s-rel", env)
    return (
        True
        if (rel is None)
        else (
            True
            if al_equal(a, xa_air_rt_s_zero())
            else (True if ((al_len(a) >= 9) and al_equal(al_sub(a, 0, 9), "xa-s-len-")) else xa_sb_has_p(a, rel))
        )
    )

# Returns k when x is an integer literal usable as a bounds-fact constant (|k| < 2^31), else nil.
def xa_air_rt_s_small_lit(x):
    if (numberp(x) and (not f64p(x)) and al_truthy(xa_air_rt_s_small_p(x))):
        return x
    else:
        return None

# Resolves the innermost term of a constant chain: an i64 local, a slice length (len s), or a literal.
def xa_air_rt_s_lin_atom(x, env):
    if (not (xa_air_rt_s_small_lit(x) is None)):
        return cons(xa_air_rt_s_zero(), x)
    elif symbolp(x):
        e = (None if (x is None) else xa_sb_get(symbol_to_string(x), env))
        if ((not (e is None)) and al_eq(tail(e), sym("i64"))):
            return cons(symbol_to_string(x), 0)
        else:
            return None
    elif (al_truthy(xa_air_rt_s_form_p(x, 2)) and al_eq(head(x), sym("len")) and symbolp(nth(1, x))):
        e = (None if (nth(1, x) is None) else xa_sb_get(symbol_to_string(nth(1, x)), env))
        if ((not (e is None)) and pairp(tail(e))):
            return cons(symbol_to_string(nth(1, tail(e))), 0)
        else:
            return None
    else:
        return None

# Peels `(+ e k)`, `(+ k e)` and `(- e k)` layers off x, pushing each constant (outermost last) onto ks.
# Returns (innermost-term . constants innermost-first).
def xa_air_rt_s_lin_peel(x, ks):
    if (al_truthy(xa_air_rt_s_form_p(x, 3)) and (al_eq(head(x), sym("+")) or al_eq(head(x), sym("-")))):
        kr = xa_air_rt_s_small_lit(nth(2, x))
        kl = (xa_air_rt_s_small_lit(nth(1, x)) if al_eq(head(x), sym("+")) else None)
        if (not (kr is None)):
            return xa_air_rt_s_lin_peel(nth(1, x), cons((kr if al_eq(head(x), sym("+")) else (0 - kr)), ks))
        elif (not (kl is None)):
            return xa_air_rt_s_lin_peel(nth(2, x), cons(kl, ks))
        else:
            return cons(x, ks)
    else:
        return cons(x, ks)

# Adds the peeled constants innermost-first, requiring each partial sum atom + k to stay in i64 range.
def xa_air_rt_s_lin_sum(fs, p, k, ks):
    if (ks is None):
        return cons(p, k)
    else:
        k1 = (k + head(ks))
        if (al_truthy(xa_air_rt_s_small_p(k1)) and al_truthy(xa_air_rt_s_room_p(fs, p, k1))):
            return xa_air_rt_s_lin_sum(fs, p, k1, tail(ks))
        else:
            return None

# Returns (atom . k) when expression x equals atom + k without wrapping, or nil when x is not such a linear term.
def xa_air_rt_s_lin(x, env, fs):
    pk = xa_air_rt_s_lin_peel(x, None)
    base = xa_air_rt_s_lin_atom(head(pk), env)
    if (base is None):
        return None
    else:
        return xa_air_rt_s_lin_sum(fs, head(base), tail(base), tail(pk))

# Records lin(a) - lin(b) <= c when both sides are linear terms.
def xa_air_rt_s_fact_lin(fs, la, lb, c):
    if ((la is None) or (lb is None)):
        return fs
    else:
        return xa_air_rt_s_fact_add(fs, head(la), head(lb), ((c - tail(la)) + tail(lb)))

# Linear term of x when its atom may carry facts (see xa-air-rt-s-rel-p), else nil.
def xa_air_rt_s_rel_lin(x, env, fs):
    l = xa_air_rt_s_lin(x, env, fs)
    if ((not (l is None)) and al_truthy(xa_air_rt_s_rel_p(head(l), env))):
        return l
    else:
        return None

# Returns true if linear term l is provably >= 0.
def xa_air_rt_s_nonneg_p(fs, l):
    return (xa_air_rt_s_prove(fs, xa_air_rt_s_zero(), head(l), tail(l)) if (not (l is None)) else None)

# Adds the facts implied by comparison `(op a b)` evaluating to pol.
def xa_air_rt_s_cmp_facts(op, a, b, pol, env, fs):
    if al_eq(op, sym(">")):
        return xa_air_rt_s_cmp_facts_lin(sym("<"), b, a, pol, env, fs)
    elif al_eq(op, sym(">=")):
        return xa_air_rt_s_cmp_facts_lin(sym("<="), b, a, pol, env, fs)
    elif al_eq(op, sym("u>")):
        return xa_air_rt_s_cmp_facts_lin(sym("u<"), b, a, pol, env, fs)
    elif al_eq(op, sym("u>=")):
        return xa_air_rt_s_cmp_facts_lin(sym("u<="), b, a, pol, env, fs)
    else:
        return xa_air_rt_s_cmp_facts_lin(op, a, b, pol, env, fs)

# Adds the facts of a normalized comparison (op is <, <=, =, !=, u< or u<=) evaluating to pol.
def xa_air_rt_s_cmp_facts_lin(op, a, b, pol, env, fs):
    la = xa_air_rt_s_rel_lin(a, env, fs)
    lb = xa_air_rt_s_rel_lin(b, env, fs)
    z = cons(xa_air_rt_s_zero(), 0)
    if al_eq(op, sym("<")):
        if al_truthy(pol):
            return xa_air_rt_s_fact_lin(fs, la, lb, -1)
        else:
            return xa_air_rt_s_fact_lin(fs, lb, la, 0)
    elif al_eq(op, sym("<=")):
        if al_truthy(pol):
            return xa_air_rt_s_fact_lin(fs, la, lb, 0)
        else:
            return xa_air_rt_s_fact_lin(fs, lb, la, -1)
    elif ((al_eq(op, sym("=")) and al_truthy(pol)) or (al_eq(op, sym("!=")) and (not al_truthy(pol)))):
        return xa_air_rt_s_fact_lin(xa_air_rt_s_fact_lin(fs, la, lb, 0), lb, la, 0)
    elif (al_eq(op, sym("u<")) or al_eq(op, sym("u<="))):
        strict = (-1 if al_eq(op, sym("u<")) else 0)
        if (al_truthy(pol) and al_truthy(xa_air_rt_s_nonneg_p(fs, lb))):
            return xa_air_rt_s_fact_lin(xa_air_rt_s_fact_lin(fs, z, la, 0), la, lb, strict)
        elif ((not al_truthy(pol)) and
            al_truthy(xa_air_rt_s_nonneg_p(fs, la)) and
            al_truthy(xa_air_rt_s_nonneg_p(fs, lb))):
            return xa_air_rt_s_fact_lin(fs, lb, la, (-1 - strict))
        else:
            return fs
    else:
        return fs

# Adds the facts implied by bool condition c evaluating to pol (and/or/not follow short-circuit order).
def xa_air_rt_s_cond_facts(c, pol, env, fs):
    if (not (pairp(c) and al_truthy(xa_air_proper_list_p(c)))):
        return fs
    else:
        op = head(c)
        n = xa_list_len(c)
        if (al_eq(op, sym("not")) and al_num_eq(n, 2)):
            return xa_air_rt_s_cond_facts(nth(1, c), al_bool((not al_truthy(pol))), env, fs)
        elif al_eq(op, sym("and")):
            if al_truthy(pol):
                return xa_air_rt_s_conj_facts(tail(c), True, env, fs)
            else:
                return fs
        elif al_eq(op, sym("or")):
            if al_truthy(pol):
                return fs
            else:
                return xa_air_rt_s_conj_facts(tail(c), None, env, fs)
        elif (al_num_eq(n, 3) and
            al_truthy(xa_air_rt_in_list_p(op, [
                sym("<"),
                sym("<="),
                sym(">"),
                sym(">="),
                sym("="),
                sym("!="),
                sym("u<"),
                sym("u<="),
                sym("u>"),
                sym("u>=")
            ]))):
            return xa_air_rt_s_cmp_facts(op, nth(1, c), nth(2, c), pol, env, fs)
        else:
            return fs

# Adds the facts of every operand of an and (pol true) or or (pol false) in evaluation order.
def xa_air_rt_s_conj_facts(cs, pol, env, fs):
    if (cs is None):
        return fs
    else:
        return xa_air_rt_s_conj_facts(tail(cs), pol, env, xa_air_rt_s_cond_facts(head(cs), pol, env, fs))

# Facts after local x takes the value of an if-expression: the join of both arms under their conditions.
def xa_air_rt_s_assign_if(fs, x, e, env):
    return xa_air_rt_s_join(xa_air_rt_s_assign(xa_air_rt_s_cond_facts(nth(1, e), True, env, fs), x, nth(2, e), env), xa_air_rt_s_assign(xa_air_rt_s_cond_facts(nth(1, e), None, env, fs), x, nth(3, e), env))

# Facts after local x takes the value of source expression e (if-expressions join both arms);
# a local that cannot matter to a bounds proof just loses its facts.
def xa_air_rt_s_assign(fs, x, e, env):
    if (not al_truthy(xa_air_rt_s_rel_p(x, env))):
        return xa_air_rt_s_elim(fs, x)
    elif (al_truthy(xa_air_rt_s_form_p(e, 4)) and al_eq(head(e), sym("if"))):
        return xa_air_rt_s_assign_if(fs, x, e, env)
    else:
        return xa_air_rt_s_assign_lin(fs, x, xa_air_rt_s_rel_lin(e, env, fs))

# Facts after local x takes the value lin l = (atom . k) (or an unknown value when l is nil).
def xa_air_rt_s_assign_lin(fs, x, l):
    if (l is None):
        return xa_air_rt_s_elim(fs, x)
    elif al_equal(head(l), x):
        return xa_air_rt_s_shift(fs, x, tail(l), None)
    else:
        fs1 = xa_air_rt_s_elim(fs, x)
        return xa_air_rt_s_fact_add(xa_air_rt_s_fact_add(fs1, x, head(l), tail(l)), head(l), x, (0 - tail(l)))

# Chooses which index checks a w-byte access at source index idx must keep: both, neg, end, or none.
def xa_air_rt_s_check_mode(idx, sl, w, env, fs):
    l = xa_air_rt_s_lin(idx, env, fs)
    lo = xa_air_rt_s_nonneg_p(fs, l)
    hi = (
        xa_air_rt_s_prove(fs, head(l), symbol_to_string(nth(1, sl)), (0 - (tail(l) + w)))
        if (not (l is None))
        else None
    )
    if (al_truthy(lo) and al_truthy(hi)):
        return sym("none")
    elif al_truthy(lo):
        return sym("end")
    elif al_truthy(hi):
        return sym("neg")
    else:
        return sym("both")

# Keeps the facts of cands that still follow from fs.
def xa_air_rt_s_provable(fs, cands, acc):
    if (cands is None):
        return reverse(acc)
    else:
        c = head(cands)
        return xa_air_rt_s_provable(fs, tail(cands), (cons(c, acc) if al_truthy(xa_air_rt_s_prove(fs, nth(0, c), nth(1, c), nth(2, c))) else acc))

# Adds candidate invariants relating assigned local x to every atom y the loop leaves unchanged.
def xa_air_rt_s_cands_ys(ys, x, dfw, dbw, assigned, acc):
    if (ys is None):
        return acc
    else:
        y = head(ys)
        ef = (
            None
            if ((dfw is None) or al_truthy(xa_air_rt_in_list_p(y, assigned)))
            else xa_sb_get_val(y, dfw)
        )
        eb = (
            None
            if ((dbw is None) or al_truthy(xa_air_rt_in_list_p(y, assigned)))
            else xa_sb_get_val(y, dbw)
        )
        acc1 = (acc if (ef is None) else xa_air_rt_s_fact_add(acc, y, x, ef))
        return xa_air_rt_s_cands_ys(tail(ys), x, dfw, dbw, assigned, (acc1 if (eb is None) else xa_air_rt_s_fact_add(acc1, x, y, eb)))

# Candidate loop invariants: every bound between an assigned local and an atom the loop leaves unchanged.
def xa_air_rt_s_loop_cands(xs, fs, assigned, acc):
    if (xs is None):
        return acc
    else:
        x = head(xs)
        return xa_air_rt_s_loop_cands(tail(xs), fs, assigned, xa_air_rt_s_cands_ys(xa_air_rt_s_atoms(fs, None), x, xa_air_rt_s_dists(fs, x), xa_air_rt_s_dists(xa_air_rt_s_rev(fs, None), x), assigned, acc))

# Drops facts about names from the break-point fact sets recorded since old (they leave a let scope).
def xa_air_rt_s_brk_elim(brk, old, names, acc):
    if (al_eq(brk, old) or (not pairp(brk))):
        return xa_rev_prepend(acc, brk)
    else:
        return xa_air_rt_s_brk_elim(tail(brk), old, names, cons(xa_air_rt_s_elim_all(head(brk), names), acc))

# Typechecks and expands a typed Alien-S expression, enforcing that its inferred type equals want.
def xa_air_rt_s_expr(x, want, env, fs):
    typed = xa_air_rt_s_expr_type(x, env, fs)
    actual = head(typed)
    if al_eq(actual, want):
        return tail(typed)
    else:
        raise RuntimeError(("Alien-S: expected " + symbol_to_string(want) + ", got " + symbol_to_string(actual)))

# Expands and/or operands in order, each under the facts its evaluation implies (and: earlier true, or: earlier false).
def xa_air_rt_s_bool_args(xs, pol, env, fs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        e = xa_air_rt_s_expr(head(xs), sym("bool"), env, fs)
        return xa_air_rt_s_bool_args(tail(xs), pol, env, xa_air_rt_s_cond_facts(head(xs), pol, env, fs), cons(e, acc))

# Infers type ('i64 or 'bool) and expands a whitelisted typed Alien-S expression into routine-DSL form.
def xa_air_rt_s_expr_type(x, env, fs):
    if (numberp(x) and (not f64p(x))):
        if ((x < -9223372036854775808) or (x > 9223372036854775807)):
            raise RuntimeError("Alien-S: i64 literal out of range")
        else:
            return cons(sym("i64"), x)
    elif symbolp(x):
        if al_eq(xa_air_rt_s_binding(x, env), sym("i64")):
            return cons(sym("i64"), x)
        else:
            raise RuntimeError("Alien-S: a slice isn't a scalar; use len or at")
    elif (pairp(x) and al_truthy(xa_air_proper_list_p(x))):
        op = head(x)
        if (al_eq(op, sym("len")) and al_truthy(xa_air_rt_s_form_p(x, 2))):
            return cons(sym("i64"), nth(1, xa_air_rt_s_slice(nth(1, x), env)))
        elif (al_eq(op, sym("at")) and al_truthy(xa_air_rt_s_form_p(x, 3))):
            sl = xa_air_rt_s_slice(nth(1, x), env)
            idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs)
            mode = xa_air_rt_s_check_mode(nth(2, x), sl, 1, env, fs)
            return cons(
                sym("i64"),
                (
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), head(sl), idx]]
                    if al_eq(mode, sym("none"))
                    else [sym("xa-s-byte-at"), mode, head(sl), nth(1, sl), idx]
                )
            )
        elif (al_eq(op, sym("at-unchecked")) and al_truthy(xa_air_rt_s_form_p(x, 3))):
            sl = xa_air_rt_s_slice(nth(1, x), env)
            idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs)
            return cons(sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), head(sl), idx]])
        elif (al_eq(op, sym("load-u64")) and al_truthy(xa_air_rt_s_form_p(x, 3))):
            sl = xa_air_rt_s_slice(nth(1, x), env)
            idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs)
            mode = xa_air_rt_s_check_mode(nth(2, x), sl, 8, env, fs)
            return cons(
                sym("i64"),
                (
                    [sym("load"), sym("i64"), head(sl), idx]
                    if al_eq(mode, sym("none"))
                    else [sym("xa-s-load-u64"), mode, head(sl), nth(1, sl), idx]
                )
            )
        elif (al_eq(op, sym("ctz")) and al_truthy(xa_air_rt_s_form_p(x, 2))):
            return cons(sym("i64"), [sym("ctz"), xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs)])
        elif (al_eq(op, sym("if")) and al_truthy(xa_air_rt_s_form_p(x, 4))):
            c = xa_air_rt_s_expr(nth(1, x), sym("bool"), env, fs)
            a = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, xa_air_rt_s_cond_facts(nth(1, x), True, env, fs))
            b = xa_air_rt_s_expr(nth(3, x), sym("i64"), env, xa_air_rt_s_cond_facts(nth(1, x), None, env, fs))
            return cons(sym("i64"), [sym("if"), c, a, b])
        elif ((al_eq(op, sym("and")) or al_eq(op, sym("or"))) and (xa_list_len(x) >= 2)):
            return cons(sym("bool"), cons(op, xa_air_rt_s_bool_args(tail(x), al_eq(op, sym("and")), env, fs, None)))
        elif (al_eq(op, sym("not")) and al_truthy(xa_air_rt_s_form_p(x, 2))):
            return cons(sym("bool"), [sym("not"), xa_air_rt_s_expr(nth(1, x), sym("bool"), env, fs)])
        elif (al_truthy(xa_air_rt_s_form_p(x, 3)) and al_truthy(xa_air_rt_s_binop_p(op))):
            math = xa_air_rt_in_list_p(op, [sym("+"), sym("-"), sym("*"), sym("bit-and"), sym("bit-or"), sym("bit-xor")])
            a = xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs)
            b = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs)
            return cons((sym("i64") if al_truthy(math) else sym("bool")), [xa_air_rt_s_binop_target(op), a, b])
        elif (al_truthy(xa_air_rt_s_form_p(x, 3)) and al_truthy(xa_air_rt_s_shift_p(op))):
            a = xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs)
            b = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs)
            return cons(sym("i64"), [op, a, xa_air_rt_s_shift_cnt(b)])
        else:
            raise RuntimeError("Alien-S: unsupported expression or wrong operand count")
    else:
        raise RuntimeError("Alien-S: expected an i64 expression")

# Returns true if op is a whitelisted binary arithmetic, bitwise, or signed/unsigned comparison operator.
def xa_air_rt_s_binop_p(op):
    return xa_air_rt_in_list_p(op, [
        sym("+"),
        sym("-"),
        sym("*"),
        sym("bit-and"),
        sym("bit-or"),
        sym("bit-xor"),
        sym("="),
        sym("!="),
        sym("<"),
        sym("<="),
        sym(">"),
        sym(">="),
        sym("u<"),
        sym("u<="),
        sym("u>"),
        sym("u>=")
    ])

# Map a typed Alien-S binary operator symbol to the underlying routine-DSL operator.
def xa_air_rt_s_binop_target(op):
    if al_eq(op, sym("bit-and")):
        return sym("and")
    elif al_eq(op, sym("bit-or")):
        return sym("or")
    elif al_eq(op, sym("bit-xor")):
        return sym("xor")
    elif al_eq(op, sym("=")):
        return sym("==")
    else:
        return op

# Return true if op is one of the 64-bit i64 shift operators (shl, shr, sar).
def xa_air_rt_s_shift_p(op):
    return xa_air_rt_in_list_p(op, [sym("shl"), sym("shr"), sym("sar")])

# Mask an i64 shift count modulo 64 (0..63), folding integer literals at expansion time.
def xa_air_rt_s_shift_cnt(b):
    if numberp(b):
        return (((b % 64) + 64) % 64)
    else:
        return [sym("and"), b, 63]

# Expands sequential let* scalar bindings left-to-right, returning (bindings env facts names).
def xa_air_rt_s_bindings(bs, env, fs, acc, names):
    if (bs is None):
        return [reverse(acc), env, fs, names]
    else:
        b = head(bs)
        valid = (
            True
            if (al_truthy(xa_air_rt_s_form_p(b, 3)) and al_eq(nth(1, b), sym("i64")))
            else raise_err("Alien-S: expected (name i64 initializer)")
        )
        nm = xa_air_rt_s_name(head(b))
        init = xa_air_rt_s_expr(nth(2, b), sym("i64"), env, fs)
        return xa_air_rt_s_bindings(tail(bs), xa_sb_put(nm, sym("i64"), env), xa_air_rt_s_assign(fs, nm, nth(2, b), env), cons([head(b), sym("i64"), init], acc), cons(nm, names))

# Expand parallel let bindings in outer-env, rejecting duplicate names in the same binding list.
# Initializers expand under the entry facts fs0 (they read the outer scope); fs accumulates the bindings.
# Returns (bindings body-env facts names); an initializer naming an earlier sibling records no facts.
def xa_air_rt_s_let_bindings(bs, outer_env, body_env, fs0, fs, seen, acc, syms):
    if (bs is None):
        return [reverse(acc), body_env, fs, xa_air_rt_s_sym_names(syms, None)]
    else:
        b = head(bs)
        valid = (
            True
            if (al_truthy(xa_air_rt_s_form_p(b, 3)) and al_eq(nth(1, b), sym("i64")))
            else raise_err("Alien-S: expected (name i64 initializer)")
        )
        nm = xa_air_rt_s_name(head(b))
        dup = (True if (xa_sb_get(nm, seen) is None) else raise_err(("Alien-S: duplicate let binding " + nm)))
        init = xa_air_rt_s_expr(nth(2, b), sym("i64"), outer_env, fs0)
        fs1 = (
            xa_air_rt_s_elim(fs, nm)
            if al_truthy(xa_air_rt_s_mentions_p([nth(2, b)], syms))
            else xa_air_rt_s_assign(fs, nm, nth(2, b), outer_env)
        )
        return xa_air_rt_s_let_bindings(tail(bs), outer_env, xa_sb_put(nm, sym("i64"), body_env), fs0, fs1, xa_sb_put(nm, True, seen), cons([head(b), sym("i64"), init], acc), cons(head(b), syms))

# Converts bound symbols to their name strings.
def xa_air_rt_s_sym_names(syms, acc):
    if (syms is None):
        return acc
    else:
        return xa_air_rt_s_sym_names(tail(syms), cons(symbol_to_string(head(syms)), acc))

# Expands statements in order, threading facts; returns (stmts facts exits brk).
# After a statement that never falls through, the rest is unreachable and keeps the earlier facts.
def xa_air_rt_s_stmts(xs, env, fs, brk, acc, exits):
    if (xs is None):
        return [reverse(acc), fs, exits, brk]
    else:
        r = xa_air_rt_s_stmt(head(xs), env, fs, brk)
        return xa_air_rt_s_stmts(tail(xs), env, (fs if al_truthy(nth(2, r)) else nth(1, r)), nth(3, r), cons(nth(0, r), acc), (exits if al_truthy(exits) else nth(2, r)))

# Expands a let/let* body and leaves its scope: facts about the bound names are forgotten (also at breaks inside).
def xa_air_rt_s_scope(head_2, b, body, brk):
    r = xa_air_rt_s_stmts(body, nth(1, b), nth(2, b), brk, None, None)
    names = nth(3, b)
    return [
        cons(head_2, cons(nth(0, b), nth(0, r))),
        xa_air_rt_s_elim_all(nth(1, r), names),
        nth(2, r),
        xa_air_rt_s_brk_elim(nth(3, r), brk, names, None)
    ]

# Expands one if arm as a single statement, returning (stmt facts exits brk) like xa-air-rt-s-stmt.
def xa_air_rt_s_arm(x, env, fs, brk):
    r = xa_air_rt_s_stmts([x], env, fs, brk, None, None)
    return [head(nth(0, r)), nth(1, r), nth(2, r), nth(3, r)]

# Expands a while loop: candidate invariants that fail at the end of the body are dropped and the body re-expanded.
def xa_air_rt_s_while_fix(x, env, base, cands, brk):
    head_2 = xa_air_rt_s_fact_add_all(base, cands)
    c = xa_air_rt_s_expr(nth(1, x), sym("bool"), env, head_2)
    r = xa_air_rt_s_stmts(tail(tail(x)), env, xa_air_rt_s_cond_facts(nth(1, x), True, env, head_2), None, None, None)
    kept = (cands if al_truthy(nth(2, r)) else xa_air_rt_s_provable(nth(1, r), cands, None))
    if (xa_list_len(kept) < xa_list_len(cands)):
        return xa_air_rt_s_while_fix(x, env, base, kept, brk)
    else:
        return [
            cons(sym("while"), cons(c, nth(0, r))),
            xa_air_rt_s_join_all(nth(3, r), xa_air_rt_s_cond_facts(nth(1, x), None, env, head_2)),
            None,
            brk
        ]

# Typechecks and expands one statement; returns (stmt facts exits brk), where brk lists break-point facts
# of the innermost while (or is 'none outside loops) and exits is true when control never falls through.
def xa_air_rt_s_stmt(x, env, fs, brk):
    if (not (pairp(x) and al_truthy(xa_air_proper_list_p(x)))):
        raise RuntimeError("Alien-S: expected a statement")
    else:
        op = head(x)
        n = xa_list_len(x)
        if (al_eq(op, sym("return")) and al_num_eq(n, 2)):
            return [[sym("ret"), xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs)], fs, True, brk]
        elif (al_eq(op, sym("set!")) and al_num_eq(n, 3)):
            v = nth(1, x)
            if al_eq(xa_air_rt_s_binding(v, env), sym("i64")):
                return [
                    [sym("set!"), v, xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs)],
                    xa_air_rt_s_assign(fs, symbol_to_string(v), nth(2, x), env),
                    None,
                    brk
                ]
            else:
                raise RuntimeError("Alien-S: slice parameters cannot be assigned")
        elif (al_eq(op, sym("put!")) and al_num_eq(n, 4)):
            sl = xa_air_rt_s_mut_slice(nth(1, x), env)
            idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs)
            val = xa_air_rt_s_expr(nth(3, x), sym("i64"), env, fs)
            mode = xa_air_rt_s_check_mode(nth(2, x), sl, 1, env, fs)
            return [[sym("xa-s-byte-put"), mode, head(sl), nth(1, sl), idx, val], fs, None, brk]
        elif (al_eq(op, sym("break")) and al_num_eq(n, 1)):
            if al_eq(brk, sym("none")):
                raise RuntimeError("Alien-S: break outside while")
            else:
                return [[sym("break")], fs, True, cons(fs, brk)]
        elif (al_eq(op, sym("let")) and (n >= 3) and al_truthy(xa_air_proper_list_p(nth(1, x)))):
            return xa_air_rt_s_scope(sym("let"), xa_air_rt_s_let_bindings(nth(1, x), env, env, fs, fs, {}, None, None), tail(tail(x)), brk)
        elif (al_eq(op, sym("let*")) and (n >= 3) and al_truthy(xa_air_proper_list_p(nth(1, x)))):
            return xa_air_rt_s_scope(sym("let*"), xa_air_rt_s_bindings(nth(1, x), env, fs, None, None), tail(tail(x)), brk)
        elif (al_eq(op, sym("if")) and (al_num_eq(n, 3) or al_num_eq(n, 4))):
            c = xa_air_rt_s_expr(nth(1, x), sym("bool"), env, fs)
            rt = xa_air_rt_s_arm(nth(2, x), env, xa_air_rt_s_cond_facts(nth(1, x), True, env, fs), brk)
            fe = xa_air_rt_s_cond_facts(nth(1, x), None, env, fs)
            re = (
                xa_air_rt_s_arm(nth(3, x), env, fe, nth(3, rt))
                if al_num_eq(n, 4)
                else [None, fe, None, nth(3, rt)]
            )
            ext = nth(2, rt)
            exe = nth(2, re)
            return [
                ([sym("if"), c, nth(0, rt), nth(0, re)] if al_num_eq(n, 4) else [sym("if"), c, nth(0, rt)]),
                (fs if (al_truthy(ext) and al_truthy(exe)) else (nth(1, re) if al_truthy(ext) else (nth(1, rt) if al_truthy(exe) else xa_air_rt_s_join(nth(1, rt), nth(1, re))))),
                (exe if al_truthy(ext) else None),
                nth(3, re)
            ]
        elif (al_eq(op, sym("while")) and (n >= 3)):
            assigned = xa_air_rt_s_assigned(tail(tail(x)), None)
            return xa_air_rt_s_while_fix(x, env, xa_air_rt_s_elim_all(fs, assigned), xa_air_rt_s_loop_cands(assigned, fs, assigned, None), brk)
        elif al_eq(op, sym("progn")):
            r = xa_air_rt_s_stmts(tail(x), env, fs, brk, None, None)
            return [cons(sym("progn"), nth(0, r)), nth(1, r), nth(2, r), nth(3, r)]
        else:
            raise RuntimeError("Alien-S: unsupported statement or wrong operand count")

# Expands a typed Alien-S leaf `(def name (params...) -> i64 stmts...)` into a noguard routine form.
def xa_air_rt_s_expand(form):
    if (not (pairp(form) and
        al_truthy(xa_air_proper_list_p(form)) and
        (xa_list_len(form) >= 6) and
        al_eq(head(form), sym("def")) and
        al_truthy(xa_air_proper_list_p(nth(2, form))) and
        al_eq(nth(3, form), sym("->")) and
        al_eq(nth(4, form), sym("i64")))):
        raise RuntimeError("Alien-S: expected (def name (params...) -> i64 statements...)")
    else:
        name = xa_air_rt_s_name(nth(1, form))
        p = xa_air_rt_s_params(nth(2, form), {}, None, None)
        src = tail(tail(tail(tail(tail(form)))))
        env = xa_sb_put(
            "xa-s-rel",
            xa_air_rt_s_relevant(src, xa_air_rt_s_slice_syms(nth(2, form), None)),
            nth(0, p)
        )
        body = nth(0, xa_air_rt_s_stmts(src, env, None, sym("none"), None, None))
        ptrs = nth(2, p)
        stmts = (body if (ptrs is None) else [cons(sym("let"), cons(ptrs, body))])
        return append(
            [sym("routine"), name, nth(1, p), sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")]],
            stmts
        )

# Maps an Alien-S v2 integer/bitwise binary operator keyword to its AIR-L opcode.
def xa_air_rt_bin_alu_op(hd):
    if al_equal(hd, "+"):
        return "l.add"
    elif al_equal(hd, "-"):
        return "l.sub"
    elif al_equal(hd, "*"):
        return "l.mul"
    elif al_equal(hd, "sdiv"):
        return "l.sdiv"
    elif al_equal(hd, "srem"):
        return "l.srem"
    elif al_equal(hd, "udiv"):
        return "l.udiv"
    elif al_equal(hd, "urem"):
        return "l.urem"
    elif al_equal(hd, "and"):
        return "l.and"
    elif al_equal(hd, "or"):
        return "l.or"
    elif al_equal(hd, "xor"):
        return "l.xor"
    elif al_equal(hd, "shl"):
        return "l.shl"
    elif al_equal(hd, "shr"):
        return "l.shr"
    elif al_equal(hd, "sar"):
        return "l.sar"
    else:
        return None

# Maps an Alien-S v2 signed or unsigned integer comparison keyword to its AIR-L opcode.
def xa_air_rt_cmp_op(hd):
    if al_equal(hd, "=="):
        return "l.eq"
    elif al_equal(hd, "!="):
        return "l.ne"
    elif al_equal(hd, "<"):
        return "l.lt"
    elif al_equal(hd, "<="):
        return "l.le"
    elif al_equal(hd, ">"):
        return "l.gt"
    elif al_equal(hd, ">="):
        return "l.ge"
    elif al_equal(hd, "u<"):
        return "l.ult"
    elif al_equal(hd, "u<="):
        return "l.ule"
    elif al_equal(hd, "u>"):
        return "l.ugt"
    elif al_equal(hd, "u>="):
        return "l.uge"
    else:
        return None

# Maps an Alien-S v2 f64 or f32 binary arithmetic keyword to its (AIR-L-opcode result-type) pair.
def xa_air_rt_fbin_op(hd):
    if al_equal(hd, "fadd"):
        return ["l.fadd", "f64"]
    elif al_equal(hd, "fsub"):
        return ["l.fsub", "f64"]
    elif al_equal(hd, "fmul"):
        return ["l.fmul", "f64"]
    elif al_equal(hd, "fdiv"):
        return ["l.fdiv", "f64"]
    elif al_equal(hd, "f32-add"):
        return ["l.fadd", "f32"]
    elif al_equal(hd, "f32-sub"):
        return ["l.fsub", "f32"]
    elif al_equal(hd, "f32-mul"):
        return ["l.fmul", "f32"]
    elif al_equal(hd, "f32-div"):
        return ["l.fdiv", "f32"]
    else:
        return None

# Maps an Alien-S v2 floating-point comparison keyword to its AIR l.fcmp predicate symbol.
def xa_air_rt_fcmp_op(hd):
    if al_equal(hd, "f=="):
        return "oeq"
    elif al_equal(hd, "f!="):
        return "une"
    elif al_equal(hd, "f<"):
        return "olt"
    elif al_equal(hd, "f<="):
        return "ole"
    elif al_equal(hd, "f>"):
        return "ogt"
    elif al_equal(hd, "f>="):
        return "oge"
    elif al_equal(hd, "f-ord"):
        return "ord"
    else:
        return None

# Resolves an ISA string, canonical target triple, or target descriptor to its ordered (impl ...) fallback chain.
# Legacy ISA strings ("x86-64", "aarch64") prepend "static" so zero-libc --out-elf builds emit zero external C calls.
def xa_air_rt_target_chain(target):
    if (pairp(target) and (xa_list_len(target) >= 8)):
        return xa_tgt_impl_chain(target)
    elif al_equal(target, "x86-64"):
        return ["static", "x86-64-linux", "linux-glibc", "linux", "linux-kernel", "x86-64", "portable"]
    elif al_equal(target, "aarch64"):
        return ["static", "aarch64-linux", "linux-glibc", "linux", "linux-kernel", "aarch64", "portable"]
    elif stringp(target):
        td = xa_tgt_lookup(target)
        if (not (td is None)):
            return xa_tgt_impl_chain(td)
        else:
            return [target, "portable"]
    else:
        return ["portable"]

# Reports whether a target string or descriptor belongs to the Apple (Darwin/iOS) target family.
def xa_air_rt_target_apple_p(target):
    return al_bool((not (xa_air_rt_in_list_p("apple", xa_air_rt_target_chain(target)) is None)))

# Reports whether a target string or descriptor belongs to the Windows target family.
def xa_air_rt_target_windows_p(target):
    return al_bool((not (xa_air_rt_in_list_p("windows", xa_air_rt_target_chain(target)) is None)))

# Reports whether a target lowers Linux (sys ...) forms through PAL bridge routines (Apple or Windows).
def xa_air_rt_target_pal_sys_p(target):
    return al_or(xa_air_rt_target_apple_p(target), lambda: xa_air_rt_target_windows_p(target))

# Maps a Linux syscall name to its PAL compatibility bridge routine when lowering for Apple or Windows.
def xa_air_rt_sys_pal_name(sname):
    if al_equal(sname, "mmap"):
        return "rt_pal_sys_mmap"
    elif al_equal(sname, "munmap"):
        return "rt_pal_munmap"
    elif al_equal(sname, "mprotect"):
        return "rt_pal_mprotect"
    elif al_equal(sname, "madvise"):
        return "rt_pal_madvise"
    elif al_equal(sname, "close"):
        return "rt_pal_close"
    elif al_equal(sname, "read"):
        return "rt_pal_read"
    elif al_equal(sname, "write"):
        return "rt_pal_write"
    elif al_equal(sname, "openat"):
        return "rt_pal_sys_openat"
    elif al_equal(sname, "exit_group"):
        return "rt_pal_exit"
    elif al_equal(sname, "sched_yield"):
        return "rt_pal_sched_yield"
    elif al_equal(sname, "gettid"):
        return "rt_pal_tid"
    elif al_equal(sname, "getrandom"):
        return "rt_pal_sys_getrandom"
    elif al_equal(sname, "clock_gettime"):
        return "rt_pal_sys_clock_gettime"
    elif al_equal(sname, "nanosleep"):
        return "rt_pal_sys_nanosleep"
    elif al_equal(sname, "futex"):
        return "rt_pal_sys_futex"
    elif al_equal(sname, "fcntl"):
        return "rt_pal_sys_fcntl"
    elif al_equal(sname, "socket"):
        return "rt_pal_socket"
    elif al_equal(sname, "bind"):
        return "rt_pal_bind"
    elif al_equal(sname, "listen"):
        return "rt_pal_listen"
    elif al_equal(sname, "accept4"):
        return "rt_pal_sys_accept4"
    elif al_equal(sname, "connect"):
        return "rt_pal_connect"
    elif al_equal(sname, "sendto"):
        return "rt_pal_sendto"
    elif al_equal(sname, "recvfrom"):
        return "rt_pal_recvfrom"
    elif al_equal(sname, "setsockopt"):
        return "rt_pal_setsockopt"
    elif al_equal(sname, "shutdown"):
        return "rt_pal_shutdown"
    elif al_equal(sname, "ppoll"):
        return "rt_pal_sys_ppoll"
    elif al_equal(sname, "pipe2"):
        return "rt_pal_sys_pipe2"
    elif al_equal(sname, "mkdirat"):
        return "rt_pal_sys_mkdirat"
    elif al_equal(sname, "unlinkat"):
        return "rt_pal_sys_unlinkat"
    elif al_equal(sname, "renameat"):
        return "rt_pal_sys_renameat"
    elif al_equal(sname, "readlinkat"):
        return "rt_pal_sys_readlinkat"
    elif al_equal(sname, "getcwd"):
        return "rt_pal_getcwd"
    elif al_equal(sname, "fchmod"):
        return "rt_pal_sys_fchmod"
    elif al_equal(sname, "fchmodat"):
        return "rt_pal_sys_fchmodat"
    elif al_equal(sname, "wait4"):
        return "rt_pal_sys_wait4"
    elif al_equal(sname, "kill"):
        return "rt_pal_sys_kill"
    elif al_equal(sname, "dup3"):
        return "rt_pal_sys_dup3"
    elif al_equal(sname, "ioctl"):
        return "rt_pal_sys_ioctl"
    elif al_equal(sname, "rt_sigaction"):
        return "rt_pal_sys_sigaction"
    elif al_equal(sname, "prlimit64"):
        return "rt_pal_sys_prlimit64"
    elif al_equal(sname, "getrlimit"):
        return "rt_pal_sys_getrlimit"
    elif al_equal(sname, "prctl"):
        return "rt_pal_sys_enosys5"
    elif al_equal(sname, "seccomp"):
        return "rt_pal_sys_enosys3"
    elif al_equal(sname, "close_range"):
        return "rt_pal_sys_enosys3"
    elif al_equal(sname, "clone"):
        return "rt_pal_sys_enosys5"
    elif al_equal(sname, "execve"):
        return "rt_pal_sys_enosys3"
    elif al_equal(sname, "statx"):
        return "rt_pal_sys_statx"
    elif al_equal(sname, "newfstatat"):
        return "rt_pal_sys_fstatat"
    elif al_equal(sname, "getdents64"):
        return "rt_pal_sys_enosys3"
    else:
        return "rt_pal_sys_enosys0"

# Compatibility alias mapping a Linux syscall name to its PAL bridge routine on Apple or Windows targets.
def xa_air_rt_apple_sys_pal_name(sname):
    return xa_air_rt_sys_pal_name(sname)

# Searches (impl ...) arms for the exact key string and returns its body list or nil.
def xa_air_rt_find_impl_arm(arms, key):
    if (arms is None):
        return None
    else:
        a = head(arms)
        k = (xa_air_rt_kw_str(head(a)) if pairp(a) else None)
        if al_equal(k, key):
            return tail(a)
        else:
            return xa_air_rt_find_impl_arm(tail(arms), key)

# Walks an ordered target-chain list, returning the first matching (impl ...) arm body or nil.
def xa_air_rt_pick_impl_chain(arms, chain):
    if (chain is None):
        return None
    else:
        hit = xa_air_rt_find_impl_arm(arms, head(chain))
        if (not (hit is None)):
            return hit
        else:
            return xa_air_rt_pick_impl_chain(arms, tail(chain))

# Selects the highest-priority matching target arm from an (impl ...) form using the target's impl-chain.
def xa_air_rt_pick_impl(arms, target):
    return xa_air_rt_pick_impl_chain(arms, xa_air_rt_target_chain(target))

# Snapshots the current SSA operand for each listed slot ID to form branch/jump block arguments.
def xa_air_rt_sids_ops(sids, svals, acc):
    if (sids is None):
        return reverse(acc)
    else:
        sid = head(sids)
        h = xa_sb_get(sid, svals)
        return xa_air_rt_sids_ops(tail(sids), svals, cons(([sym("imm-i"), 0] if (h is None) else tail(h)), acc))

# Finds active slot IDs whose SSA operands differ between two branches and therefore need join parameters.
def xa_air_rt_diff_sids_loop(sids, v1, v2, acc):
    if (sids is None):
        return reverse(acc)
    else:
        sid = head(sids)
        h1 = xa_sb_get(sid, v1)
        h2 = xa_sb_get(sid, v2)
        o1 = (None if (h1 is None) else tail(h1))
        o2 = (None if (h2 is None) else tail(h2))
        return xa_air_rt_diff_sids_loop(tail(sids), v1, v2, (acc if al_equal(o1, o2) else cons(sid, acc)))

# Creates fresh SSA block parameters for mutated slots and returns the updated slot-to-operand map.
def xa_air_rt_mk_blk_params(sids, pfx, stys, st, params_acc, vals_map):
    if (sids is None):
        return [reverse(params_acc), vals_map, st]
    else:
        sid = head(sids)
        ty = tail(xa_sb_get(sid, stys))
        vr = xa_air_rt_fresh_val(pfx, st)
        vn = head(vr)
        st1 = tail(vr)
        return xa_air_rt_mk_blk_params(tail(sids), pfx, stys, st1, cons([vn, ty, None], params_acc), xa_sb_put(sid, [sym("var"), vn], vals_map))

# Backpatches a branch's placeholder "__pending__" jump terminator once the join block and phi args are known.
def xa_air_rt_patch_last_jump(fblks, target_bid, jblk_name, args):
    return xa_air_rt_patch_fblks_loop(fblks, target_bid, jblk_name, args, None)

# Searches closed blocks for a specific predecessor block and replaces its terminator with a finalized jump.
def xa_air_rt_patch_fblks_loop(fblks, target_bname, jblk_name, args, acc):
    if (fblks is None):
        return reverse(acc)
    else:
        fb = head(fblks)
        if al_equal(nth(0, fb), target_bname):
            nfb = [
                nth(0, fb),
                nth(1, fb),
                nth(2, fb),
                xa_air_mk_term("jump", [[sym("blk-ref"), jblk_name, args]], None, None),
                nth(4, fb)
            ]
            return xa_rev_prepend(acc, cons(nfb, tail(fblks)))
        else:
            return xa_air_rt_patch_fblks_loop(tail(fblks), target_bname, jblk_name, args, cons(fb, acc))

# Closes the current open block with an unconditional jump carrying block arguments.
def xa_air_rt_close_with_jump(bname, args, st):
    return xa_air_rt_close_blk(xa_air_mk_term("jump", [[sym("blk-ref"), bname, args]], None, None), st)

# Distinguishes integer literals from f64 constants during condition and memory-address folding.
def xa_air_rt_int_lit_p(x):
    return (numberp(x) and al_bool((not f64p(x))))

# Detects statically true integer `==`/`!=` literal comparisons so `while` and `step-cond` can elide dead tests.
def xa_air_rt_const_true_p(form):
    if (pairp(form) and
        al_truthy(xa_air_proper_list_p(form)) and
        al_equal(xa_list_len(form), 3) and
        al_truthy(xa_air_rt_int_lit_p(nth(1, form))) and
        al_truthy(xa_air_rt_int_lit_p(nth(2, form)))):
        hd = xa_air_rt_kw_str(head(form))
        return (
            (al_equal(hd, "==") and al_bool(al_num_eq(nth(1, form), nth(2, form)))) or
            (al_equal(hd, "!=") and al_bool((not al_num_eq(nth(1, form), nth(2, form)))))
        )
    else:
        return None

# Recognizes expressions guaranteed to yield an AIR `b1` value for direct short-circuit branching and `select`-to-`zext` lowering.
def xa_air_rt_b1_expr_p(form):
    if (not (pairp(form) and al_truthy(xa_air_proper_list_p(form)))):
        return None
    else:
        hd = xa_air_rt_kw_str(head(form))
        if (not (xa_air_rt_cmp_op(hd) is None)):
            return True
        elif (not (xa_air_rt_fcmp_op(hd) is None)):
            return True
        elif al_equal(hd, "not"):
            return True
        elif (al_equal(hd, "and") or al_equal(hd, "or")):
            if (tail(form) is None):
                return True
            else:
                return xa_air_rt_b1_expr_p(nth(1, form))
        else:
            return None

# Scans a loop body worklist (skipping nested `while`s and picking the active `impl` branch) to detect
# whether any `break` exits the enclosing loop.
def xa_air_rt_scan_break_loop(wl, target):
    if (wl is None):
        return None
    else:
        f = head(wl)
        rest = tail(wl)
        if (not (pairp(f) and al_truthy(xa_air_proper_list_p(f)))):
            return xa_air_rt_scan_break_loop(rest, target)
        else:
            hd = xa_air_rt_kw_str(head(f))
            if al_equal(hd, "break"):
                return True
            elif al_equal(hd, "while"):
                return xa_air_rt_scan_break_loop(rest, target)
            elif al_equal(hd, "progn"):
                return xa_air_rt_scan_break_loop(xa_append_fast(tail(f), rest), target)
            elif (al_equal(hd, "let") or al_equal(hd, "let*")):
                return xa_air_rt_scan_break_loop(xa_append_fast(tail(tail(f)), rest), target)
            elif al_equal(hd, "let-mv"):
                return xa_air_rt_scan_break_loop(xa_append_fast(tail(tail(tail(f))), rest), target)
            elif al_equal(hd, "if"):
                wl1 = (cons(nth(3, f), rest) if (xa_list_len(f) >= 4) else rest)
                return xa_air_rt_scan_break_loop(cons(nth(2, f), wl1), target)
            elif (al_equal(hd, "when") or al_equal(hd, "unless")):
                return xa_air_rt_scan_break_loop(xa_append_fast(tail(tail(f)), rest), target)
            elif al_equal(hd, "impl"):
                br = xa_air_rt_pick_impl(tail(f), target)
                if (br is None):
                    return xa_air_rt_scan_break_loop(rest, target)
                else:
                    return xa_air_rt_scan_break_loop(xa_append_fast(br, rest), target)
            else:
                return xa_air_rt_scan_break_loop(rest, target)

# Guards folded memory displacements within +/-1 MiB so combined offsets stay safely within native addressing-mode limits.
def xa_air_rt_disp_ok_p(d):
    return (al_bool((d >= -1048576)) and al_bool((d <= 1048576)))

# Peels constant integer offsets out of nested `+`/`-` chains into a `(residual . disp)` pair whenever
# the accumulated displacement stays in range.
def xa_air_rt_peel_i64_const(expr, acc):
    if (pairp(expr) and al_truthy(xa_air_proper_list_p(expr)) and al_equal(xa_list_len(expr), 3)):
        hd = xa_air_rt_kw_str(head(expr))
        a = nth(1, expr)
        b = nth(2, expr)
        if (al_equal(hd, "+") and
            al_truthy(xa_air_rt_int_lit_p(b)) and
            al_truthy(xa_air_rt_disp_ok_p((acc + b)))):
            return xa_air_rt_peel_i64_const(a, (acc + b))
        elif (al_equal(hd, "+") and
            al_truthy(xa_air_rt_int_lit_p(a)) and
            al_truthy(xa_air_rt_disp_ok_p((acc + a)))):
            return xa_air_rt_peel_i64_const(b, (acc + a))
        elif (al_equal(hd, "-") and
            al_truthy(xa_air_rt_int_lit_p(b)) and
            al_truthy(xa_air_rt_disp_ok_p((acc - b)))):
            return xa_air_rt_peel_i64_const(a, (acc - b))
        else:
            return cons(expr, acc)
    else:
        return cons(expr, acc)

# Extracts a constant byte displacement from `i64->ptr` (canceling `val->i64` round-trips) or constant `ptr+`
# bases, returning `(base . disp)`.
def xa_air_rt_peel_base(base_form):
    if (pairp(base_form) and al_truthy(xa_air_proper_list_p(base_form))):
        hd = xa_air_rt_kw_str(head(base_form))
        n = xa_list_len(base_form)
        if (al_equal(hd, "i64->ptr") and al_equal(n, 2)):
            pr = xa_air_rt_peel_i64_const(nth(1, base_form), 0)
            e0 = head(pr)
            k0 = tail(pr)
            if (pairp(e0) and
                al_truthy(xa_air_proper_list_p(e0)) and
                al_equal(xa_list_len(e0), 2) and
                al_equal(xa_air_rt_kw_str(head(e0)), "val->i64")):
                return cons(nth(1, e0), k0)
            elif al_num_eq(k0, 0):
                return cons(base_form, 0)
            else:
                return cons([sym("i64->ptr"), e0], k0)
        elif (al_equal(hd, "ptr+") and
            al_equal(n, 3) and
            al_truthy(xa_air_rt_int_lit_p(nth(2, base_form))) and
            al_truthy(xa_air_rt_disp_ok_p(nth(2, base_form)))):
            return cons(nth(1, base_form), nth(2, base_form))
        else:
            return cons(base_form, 0)
    else:
        return cons(base_form, 0)

# Matches scaled-index expressions (`*` by scale, or `shl` by 2/3 for scale 4/8) and returns the unscaled
# index expression or `nil` for SIB folding.
def xa_air_rt_match_scaled(expr, scale):
    if (pairp(expr) and al_truthy(xa_air_proper_list_p(expr)) and al_equal(xa_list_len(expr), 3)):
        hd = xa_air_rt_kw_str(head(expr))
        a = nth(1, expr)
        b = nth(2, expr)
        if (al_equal(hd, "*") and al_truthy(xa_air_rt_int_lit_p(b)) and al_num_eq(b, scale)):
            return a
        elif (al_equal(hd, "*") and al_truthy(xa_air_rt_int_lit_p(a)) and al_num_eq(a, scale)):
            return b
        elif (al_equal(hd, "shl") and
            al_num_eq(scale, 8) and
            al_truthy(xa_air_rt_int_lit_p(b)) and
            al_num_eq(b, 3)):
            return a
        elif (al_equal(hd, "shl") and
            al_num_eq(scale, 4) and
            al_truthy(xa_air_rt_int_lit_p(b)) and
            al_num_eq(b, 2)):
            return a
        else:
            return None
    else:
        return None

# Maps an AIR memory element type to its native SIB index scale (8, 4, 1) or 0 when indexed addressing is unsupported.
def xa_air_rt_native_sib_scale(mty):
    if (al_equal(mty, "i64") or al_equal(mty, "val") or al_equal(mty, "ptr")):
        return 8
    elif al_equal(mty, "i32"):
        return 4
    elif al_equal(mty, "i8"):
        return 1
    else:
        return 0

# Returns either (list 'load base-form off-form) or (list 'loadx base-form idx-form scale disp)
def xa_air_rt_fold_mem(mty, base_form, off_form):
    bp = xa_air_rt_peel_base(base_form)
    b0 = head(bp)
    k0 = tail(bp)
    op = xa_air_rt_peel_i64_const(off_form, 0)
    o0 = head(op)
    k1 = tail(op)
    tot = (k0 + k1)
    sc = xa_air_rt_native_sib_scale(mty)
    if (al_truthy(xa_air_rt_int_lit_p(o0)) and al_truthy(xa_air_rt_disp_ok_p((o0 + tot)))):
        cdisp = (o0 + tot)
        if ((sc > 0) and
            pairp(b0) and
            al_truthy(xa_air_proper_list_p(b0)) and
            al_equal(xa_list_len(b0), 2) and
            al_equal(xa_air_rt_kw_str(head(b0)), "i64->ptr") and
            pairp(nth(1, b0)) and
            al_truthy(xa_air_proper_list_p(nth(1, b0))) and
            al_equal(xa_list_len(nth(1, b0)), 3) and
            al_equal(xa_air_rt_kw_str(head(nth(1, b0))), "+")):
            a1 = nth(1, nth(1, b0))
            a2 = nth(2, nth(1, b0))
            idx2 = (a2 if al_num_eq(sc, 1) else xa_air_rt_match_scaled(a2, sc))
            idx1 = (None if (not (idx2 is None)) else (None if al_num_eq(sc, 1) else xa_air_rt_match_scaled(a1, sc)))
            if (not (idx2 is None)):
                bp2 = xa_air_rt_peel_base([sym("i64->ptr"), a1])
                if al_truthy(xa_air_rt_disp_ok_p((cdisp + tail(bp2)))):
                    return [sym("loadx"), head(bp2), idx2, sc, (cdisp + tail(bp2))]
                else:
                    return [sym("load"), b0, cdisp]
            elif ((not (idx1 is None)) and symbolp(a2)):
                bp2 = xa_air_rt_peel_base([sym("i64->ptr"), a2])
                if al_truthy(xa_air_rt_disp_ok_p((cdisp + tail(bp2)))):
                    return [sym("loadx"), head(bp2), idx1, sc, (cdisp + tail(bp2))]
                else:
                    return [sym("load"), b0, cdisp]
            else:
                return [sym("load"), b0, cdisp]
        else:
            return [sym("load"), b0, cdisp]
    elif ((sc > 1) and al_truthy(xa_air_rt_disp_ok_p(tot))):
        idx = xa_air_rt_match_scaled(o0, sc)
        if (not (idx is None)):
            return [sym("loadx"), b0, idx, sc, tot]
        elif al_num_eq(k0, 0):
            return [sym("load"), b0, off_form]
        else:
            return [sym("load"), b0, [sym("+"), off_form, k0]]
    elif (al_num_eq(sc, 1) and al_truthy(xa_air_rt_disp_ok_p(tot))):
        return [sym("loadx"), b0, o0, 1, tot]
    else:
        if al_num_eq(k0, 0):
            return [sym("load"), b0, off_form]
        else:
            return [sym("load"), base_form, off_form]

# Lowers boolean conditions directly into CFG branches (inverting `not`, short-circuiting `b1` `and`/`or`,
# and eliding constant-true tests) before falling back to value evaluation.
def xa_air_rt_step_cond(cond_e, tb, targs, fb, fargs, kstk, st):
    if al_truthy(xa_air_rt_const_true_p(cond_e)):
        return xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_with_jump(tb, targs, st))
    elif (pairp(cond_e) and al_truthy(xa_air_proper_list_p(cond_e))):
        hd = xa_air_rt_kw_str(head(cond_e))
        n = xa_list_len(cond_e)
        if (al_equal(hd, "not") and al_equal(n, 2)):
            return xa_air_rt_step_cond(nth(1, cond_e), fb, fargs, tb, targs, kstk, st)
        elif (al_equal(hd, "and") and al_equal(n, 1)):
            return xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_with_jump(tb, targs, st))
        elif (al_equal(hd, "and") and al_equal(n, 2)):
            return xa_air_rt_step_cond(nth(1, cond_e), tb, targs, fb, fargs, kstk, st)
        elif (al_equal(hd, "and") and (n >= 3) and al_truthy(xa_air_rt_b1_expr_p(nth(1, cond_e)))):
            brm = xa_air_rt_fresh_blk("ca_", st)
            mid = head(brm)
            rest_e = (nth(2, cond_e) if al_equal(n, 3) else cons(sym("and"), tail(tail(cond_e))))
            return xa_air_rt_step_cond(nth(1, cond_e), mid, None, fb, fargs, cons([sym("k-cond-next"), mid, rest_e, tb, targs, fb, fargs], kstk), tail(brm))
        elif (al_equal(hd, "or") and al_equal(n, 1)):
            return xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_with_jump(fb, fargs, st))
        elif (al_equal(hd, "or") and al_equal(n, 2)):
            return xa_air_rt_step_cond(nth(1, cond_e), tb, targs, fb, fargs, kstk, st)
        elif (al_equal(hd, "or") and (n >= 3) and al_truthy(xa_air_rt_b1_expr_p(nth(1, cond_e)))):
            brm = xa_air_rt_fresh_blk("co_", st)
            mid = head(brm)
            rest_e = (nth(2, cond_e) if al_equal(n, 3) else cons(sym("or"), tail(tail(cond_e))))
            return xa_air_rt_step_cond(nth(1, cond_e), tb, targs, mid, None, cons([sym("k-cond-next"), mid, rest_e, tb, targs, fb, fargs], kstk), tail(brm))
        else:
            return xa_air_rt_step([sym("expr"), cond_e], cons([sym("k-br-cond"), tb, targs, fb, fargs], kstk), st)
    else:
        return xa_air_rt_step([sym("expr"), cond_e], cons([sym("k-br-cond"), tb, targs, fb, fargs], kstk), st)

# Resolves a thread-context (TC) slot's AIR type ("val" for GC-traced slots, "i64" for raw slots).
def xa_air_rt_tc_slot_ty(sname):
    info = xa_air_tc_slot_info(sname)
    if (info is None):
        raise RuntimeError(("xa-air-rt: unknown TC slot " + sname))
    elif al_truthy(nth(1, info)):
        return "val"
    else:
        return "i64"

# Looks up a lexical variable's current SSA operand and AIR type, erroring if unbound.
def xa_air_rt_eval_var(nm, st):
    key = (nm if stringp(nm) else format_sexp(nm))
    h = xa_sb_get(key, xa_air_rt_st_env(st))
    sid = (None if (h is None) else tail(h))
    if (sid is None):
        raise RuntimeError(("xa-air-rt: unbound variable " + key))
    else:
        vop = tail(xa_sb_get(sid, xa_air_rt_st_svals(st)))
        ty = tail(xa_sb_get(sid, xa_air_rt_st_stys(st)))
        return cons(vop, ty)

# Parses (let-mv ((name ty) ...) ...) multi-value result bindings into (name . ty) pairs.
def xa_air_rt_parse_mv_bindings(bs, acc):
    if (bs is None):
        return reverse(acc)
    else:
        b = head(bs)
        if (not (pairp(b) and al_equal(xa_list_len(b), 2))):
            raise RuntimeError("xa-air-rt: let-mv binding must be (name ty)")
        else:
            nm = xa_air_ident_str(nth(0, b))
            ty = xa_air_rt_parse_ty(nth(1, b))
            if (not stringp(nm)):
                raise RuntimeError("xa-air-rt: let-mv binding name must be identifier")
            else:
                return xa_air_rt_parse_mv_bindings(tail(bs), cons(cons(nm, ty), acc))

# Allocates fresh SSA destination names for a multi-value instruction (ovf arithmetic, CAS, multi-ret call).
def xa_air_rt_fresh_mv_dsts(bs, pfx, st, dsts_rev, vars_rev):
    if (bs is None):
        return [reverse(dsts_rev), reverse(vars_rev), st]
    else:
        b = head(bs)
        nm = head(b)
        ty = tail(b)
        vr = xa_air_rt_fresh_val(pfx, st)
        vn = head(vr)
        return xa_air_rt_fresh_mv_dsts(tail(bs), pfx, tail(vr), cons([vn, ty], dsts_rev), cons([nm, ty, [sym("var"), vn]], vars_rev))

# Emits the AIR-L instruction for a unary Alien-S v2 operator (casts, bitops, float converts, boolean not).
def xa_air_rt_apply_unop(hd, pair_op, st):
    op = head(pair_op)
    if al_equal(hd, "val->i64"):
        return xa_air_rt_emit1("vb_", "i64", "l.val.bits", [op], st)
    elif al_equal(hd, "i64->val"):
        return xa_air_rt_emit1("iv_", "val", "l.val.from.i64", [op], st)
    elif al_equal(hd, "ptr->i64"):
        return xa_air_rt_emit1("pi_", "i64", "l.ptr.to.i64", [op], st)
    elif al_equal(hd, "i64->ptr"):
        return xa_air_rt_emit1("ip_", "ptr", "l.i64.to.ptr", [op], st)
    elif al_equal(hd, "fix-word"):
        return xa_air_rt_emit1("fx_", "val", "l.fix.word", [op], st)
    elif al_equal(hd, "neg"):
        return xa_air_rt_emit1("ng_", "i64", "l.neg", [op], st)
    elif al_equal(hd, "fsqrt"):
        return xa_air_rt_emit1("sq_", "f64", "l.fsqrt", [op], st)
    elif al_equal(hd, "i64->f64"):
        return xa_air_rt_emit1("cf_", "f64", "l.cvt.f64.i64", [op], st)
    elif al_equal(hd, "f64->i64"):
        return xa_air_rt_emit1("ci_", "i64", "l.cvt.i64.f64", [op], st)
    elif al_equal(hd, "f32->f64"):
        return xa_air_rt_emit1("cf_", "f64", "l.cvt.f64.f32", [op], st)
    elif al_equal(hd, "f64->f32"):
        return xa_air_rt_emit1("cf_", "f32", "l.cvt.f32.f64", [op], st)
    elif al_equal(hd, "popcnt"):
        return xa_air_rt_emit1("pc_", "i64", "l.popcnt", [op], st)
    elif al_equal(hd, "clz"):
        return xa_air_rt_emit1("lz_", "i64", "l.clz", [op], st)
    elif al_equal(hd, "ctz"):
        return xa_air_rt_emit1("tz_", "i64", "l.ctz", [op], st)
    elif al_equal(hd, "bswap32"):
        return xa_air_rt_emit1("bs_", "i32", "l.bswap", [op], st)
    elif al_equal(hd, "bswap64"):
        return xa_air_rt_emit1("bs_", "i64", "l.bswap", [op], st)
    elif al_equal(hd, "not"):
        r1 = xa_air_rt_emit1("nz_", "i64", "l.zext", [[sym("imm-type"), "i64"], op], st)
        return xa_air_rt_emit1("nt_", "b1", "l.eq", [head(head(r1)), [sym("imm-i"), 0]], tail(r1))
    else:
        raise RuntimeError(("xa-air-rt: unknown unary op " + hd))

# Emits `opc a b` (true means out of bounds) in the open block and closes it with a branch to err-ref
# or a fresh continuation block; returns (continuation-block . st) with the continuation still unopened.
def xa_air_rt_s_guard(opc, a, b, err_ref, st):
    c = xa_air_rt_emit1("ck_", "b1", opc, [a, b], st)
    nx = xa_air_rt_fresh_blk("sck_", tail(c))
    br = xa_air_mk_term("br", [head(head(c)), err_ref, [sym("blk-ref"), head(nx), None]], None, None)
    return cons(head(nx), xa_air_rt_close_blk(br, tail(nx)))

# Emits guard specs in order: `(opc a b)` traps when true (b may be 'tmp), `("sub8" x)` sets tmp = x - 8.
# Returns (pending-block . st): pending, when non-nil, is the closed predecessor's unopened continuation.
def xa_air_rt_s_guards_loop(specs, tmp, err_ref, nxt, st):
    if (specs is None):
        return cons(nxt, st)
    else:
        st1 = (st if (nxt is None) else xa_air_rt_open_blk(nxt, None, None, st))
        sp = head(specs)
        if al_equal(head(sp), "sub8"):
            r = xa_air_rt_emit1("lm_", "i64", "l.sub", [nth(1, sp), [sym("imm-i"), 8]], st1)
            return xa_air_rt_s_guards_loop(tail(specs), head(head(r)), err_ref, None, tail(r))
        else:
            g = xa_air_rt_s_guard(head(sp), nth(1, sp), (tmp if al_eq(nth(2, sp), sym("tmp")) else nth(2, sp)), err_ref, st1)
            return xa_air_rt_s_guards_loop(tail(specs), tmp, err_ref, head(g), tail(g))

# Emits typed Alien-S bounds guards (ending in a guard), one shared cold `trap bounds` block, and
# opens the in-bounds continuation block.
def xa_air_rt_s_guarded(specs, st):
    chk = (raise_err("xa-air-rt: checked access without guards") if (specs is None) else True)
    err = xa_air_rt_fresh_blk("soob_", st)
    r = xa_air_rt_s_guards_loop(specs, None, [sym("blk-ref"), head(err), None], None, tail(err))
    __th_1 = xa_air_rt_open_blk(head(err), None, ["cold"], tail(r))
    __th_2 = xa_air_rt_close_blk(xa_air_mk_term("trap", [[sym("imm-sym"), "bounds"]], None, None), __th_1)
    return xa_air_rt_open_blk(head(r), None, None, __th_2)

# Guard specs for a w-byte (1 or 8) access at idx under check mode "both", "neg" (only idx >= 0 unproven),
# "end" (only idx + w <= len unproven) or "none" (index proven; put! keeps its value guard); other modes are
# rejected. Signed compares fail closed on negative lengths: idx >= len traps for w = 1; for w = 8, len < 8
# traps and then idx u> len - 8 rejects both negative and too-large idx.
def xa_air_rt_s_idx_specs(mode, len_2, idx, w):
    neg = ["l.lt", idx, [sym("imm-i"), 0]]
    has_end = (al_equal(mode, "both") or al_equal(mode, "end"))
    if (not (al_truthy(has_end) or al_equal(mode, "neg") or al_equal(mode, "none"))):
        raise RuntimeError(("xa-air-rt: unknown typed Alien-S check mode " + str(mode)))
    elif (al_num_eq(w, 8) and al_truthy(has_end)):
        return [["l.lt", len_2, [sym("imm-i"), 8]], ["sub8", len_2], ["l.ugt", idx, sym("tmp")]]
    elif al_equal(mode, "none"):
        return None
    elif al_num_eq(w, 8):
        return [neg]
    elif al_equal(mode, "both"):
        return [neg, ["l.ge", idx, len_2]]
    elif al_equal(mode, "end"):
        return [["l.ge", idx, len_2]]
    else:
        return [neg]

# Checked byte read for typed Alien-S `at`: emits the index guards mode requires, then zero-extends the byte.
def xa_air_rt_s_byte_at(mode, ptr, len_2, idx, st):
    st1 = xa_air_rt_s_guarded(xa_air_rt_s_idx_specs(mode, len_2, idx, 1), st)
    byte = xa_air_rt_emit1("ld_", "i8", "l.load", [[sym("imm-type"), "i8"], ptr, idx], st1)
    return xa_air_rt_emit1("cv_", "i64", "l.zext", [[sym("imm-type"), "i64"], head(head(byte))], tail(byte))

# Checked little-endian 8-byte read for typed Alien-S `load-u64` (unaligned; both targets are little-endian).
def xa_air_rt_s_load_u64(mode, ptr, len_2, idx, st):
    st1 = xa_air_rt_s_guarded(xa_air_rt_s_idx_specs(mode, len_2, idx, 8), st)
    return xa_air_rt_emit1("ld_", "i64", "l.load", [[sym("imm-type"), "i64"], ptr, idx], st1)

# Checked byte store for typed Alien-S `put!`: the index guards mode requires, then a value guard
# (unsigned val > 255) before truncating and storing i8.
def xa_air_rt_s_byte_put(mode, ptr, len_2, idx, val, st):
    specs = xa_append_fast(xa_air_rt_s_idx_specs(mode, len_2, idx, 1), [["l.ugt", val, [sym("imm-i"), 255]]])
    st1 = xa_air_rt_s_guarded(specs, st)
    bval = xa_air_rt_emit1("cv_", "i8", "l.trunc", [[sym("imm-type"), "i8"], val], st1)
    return xa_air_rt_emit0("l.store", [[sym("imm-type"), "i8"], ptr, idx, head(head(bval))], tail(bval))

# Emits the AIR instruction for a value-producing Alien-S v2 form once all argument expressions are lowered.
def xa_air_rt_finish_expr_call(kind, extra, vals, st):
    if al_equal(kind, sym("unop")):
        return xa_air_rt_apply_unop(extra, nth(0, vals), st)
    elif al_equal(kind, sym("ty-unop")):
        op = head(nth(0, vals))
        dty = extra
        air_op = head(extra)
        mty = tail(extra)
        return xa_air_rt_emit1("cv_", mty, air_op, [[sym("imm-type"), mty], op], st)
    elif al_equal(kind, sym("binop")):
        a = head(nth(0, vals))
        b = head(nth(1, vals))
        return xa_air_rt_emit1("op_", nth(1, extra), nth(0, extra), [a, b], st)
    elif al_equal(kind, sym("fcmp")):
        return xa_air_rt_emit1("fc_", "b1", "l.fcmp", [[sym("imm-sym"), extra], head(nth(0, vals)), head(nth(1, vals))], st)
    elif al_equal(kind, sym("rotr32")):
        rty = ("i32" if al_equal(tail(nth(0, vals)), "i32") else "i64")
        return xa_air_rt_emit1("rr_", rty, "l.rotr32", [head(nth(0, vals)), head(nth(1, vals))], st)
    elif al_equal(kind, sym("alloca")):
        return xa_air_rt_emit1("al_", "ptr", "l.alloca", [head(nth(0, vals))], st)
    elif al_equal(kind, sym("ptr+")):
        return xa_air_rt_emit1("pa_", "ptr", "l.ptr.add", [head(nth(0, vals)), head(nth(1, vals))], st)
    elif al_equal(kind, sym("select")):
        return xa_air_rt_emit1("sl_", tail(nth(1, vals)), "l.select", [head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], st)
    elif al_equal(kind, sym("fma")):
        return xa_air_rt_emit1("fm_", extra, "l.fma", [head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], st)
    elif al_equal(kind, sym("s-byte-at")):
        return xa_air_rt_s_byte_at(extra, head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals)), st)
    elif al_equal(kind, sym("s-load-u64")):
        return xa_air_rt_s_load_u64(extra, head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals)), st)
    elif al_equal(kind, sym("load")):
        return xa_air_rt_emit1("ld_", extra, "l.load", [[sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals))], st)
    elif al_equal(kind, sym("load-acq")):
        return xa_air_rt_emit1_attrs("la_", extra, "l.load.acq", [[sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals))], [["ord", "acq"]], st)
    elif al_equal(kind, sym("load-vol")):
        return xa_air_rt_emit1("lv_", extra, "l.load.vol", [[sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals))], st)
    elif al_equal(kind, sym("xadd")):
        return xa_air_rt_emit1_attrs("xa_", extra, "l.xadd", [[sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], [["ord", "sc"]], st)
    elif al_equal(kind, sym("xchg")):
        return xa_air_rt_emit1_attrs("xx_", extra, "l.xchg", [[sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], [["ord", "sc"]], st)
    elif al_equal(kind, sym("loadx")):
        mty = nth(0, extra)
        sc = nth(1, extra)
        disp = nth(2, extra)
        return xa_air_rt_emit1("lx_", mty, "l.loadx", [
            [sym("imm-type"), mty],
            head(nth(0, vals)),
            head(nth(1, vals)),
            [sym("imm-i"), sc],
            [sym("imm-i"), disp]
        ], st)
    elif al_equal(kind, sym("call-expr")):
        fnm = extra
        h = xa_sb_get(fnm, xa_air_rt_st_sigs(st))
        rets = (None if (h is None) else tail(h))
        rty = (head(rets) if pairp(rets) else raise_err(("xa-air-rt: void/unknown call in expr: " + fnm)))
        ops = xa_air_rt_collect_ops(vals, None)
        return xa_air_rt_emit1("cr_", rty, "call", cons([sym("imm-sym"), fnm], ops), st)
    elif al_equal(kind, sym("call-clo-expr")):
        ops = xa_air_rt_collect_ops(vals, None)
        return xa_air_rt_emit1("cc_", "val", "call.clo", ops, st)
    elif al_equal(kind, sym("call-rt-expr")):
        fnm = extra
        h = xa_sb_get(fnm, xa_air_rt_st_sigs(st))
        rets = (["val"] if (h is None) else tail(h))
        rty = (head(rets) if pairp(rets) else "val")
        ops = xa_air_rt_collect_ops(vals, None)
        return xa_air_rt_emit1("rt_", rty, "call.rt", cons([sym("imm-sym"), fnm], ops), st)
    elif al_equal(kind, sym("call-ext-expr")):
        csym = nth(0, extra)
        nfixed = nth(1, extra)
        rty = nth(2, extra)
        ops = xa_air_rt_collect_ops(vals, None)
        return xa_air_rt_emit1("cx_", rty, "call.ext", cons([sym("imm-sym"), csym], cons([sym("imm-i"), nfixed], ops)), st)
    elif al_equal(kind, sym("call-ext-raw-expr")):
        csym = nth(0, extra)
        nfixed = nth(1, extra)
        rty = nth(2, extra)
        ops = xa_air_rt_collect_ops(vals, None)
        return xa_air_rt_emit1("cr_", rty, "call.ext.raw", cons([sym("imm-sym"), csym], cons([sym("imm-i"), nfixed], ops)), st)
    elif al_equal(kind, sym("sys-expr")):
        ops = xa_air_rt_collect_ops(vals, None)
        if al_truthy(xa_air_rt_target_pal_sys_p(xa_air_rt_st_target(st))):
            return xa_air_rt_emit1("sy_", "i64", "call", cons([sym("imm-sym"), xa_air_rt_sys_pal_name(extra)], ops), st)
        else:
            return xa_air_rt_emit1("sy_", "i64", "l.sys", cons([sym("imm-sym"), extra], ops), st)
    elif al_equal(kind, sym("vload")):
        return xa_air_rt_emit1("vl_", extra, "v.load", [[sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals))], st)
    elif al_equal(kind, sym("vbin")):
        return xa_air_rt_emit1("vb_", tail(nth(0, vals)), extra, [head(nth(0, vals)), head(nth(1, vals))], st)
    elif al_equal(kind, sym("vfma")):
        return xa_air_rt_emit1("vf_", tail(nth(2, vals)), "v.fma", [head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], st)
    elif al_equal(kind, sym("vbcast")):
        return xa_air_rt_emit1("vc_", extra, "v.broadcast", [[sym("imm-type"), extra], head(nth(0, vals))], st)
    elif al_equal(kind, sym("vmask")):
        return xa_air_rt_emit1("vm_", "i64", "v.movemask", [[sym("imm-type"), tail(nth(0, vals))], head(nth(0, vals))], st)
    elif al_equal(kind, sym("vred")):
        vty = tail(nth(0, vals))
        if (not al_truthy(xa_air_v_vec_type_p(vty))):
            raise RuntimeError("xa-air-rt: vred expects a (vec ELEM LANES) operand")
        elif (al_truthy(xa_air_v_float_type_p(nth(1, vty))) and
            (al_equal(extra, "and") or al_equal(extra, "or") or al_equal(extra, "xor"))):
            raise RuntimeError("xa-air-rt: vred and/or/xor needs integer lanes")
        else:
            return xa_air_rt_emit1("vr_", nth(1, vty), "v.reduce", [[sym("imm-sym"), extra], [sym("imm-type"), vty], head(nth(0, vals))], st)
    elif al_equal(kind, sym("vwiden")):
        return xa_air_rt_emit1("vw_", extra, "v.widen", [[sym("imm-type"), extra], head(nth(0, vals))], st)
    elif al_equal(kind, sym("vget")):
        return xa_air_rt_emit1("vg_", head(extra), "v.extract", [[sym("imm-type"), head(extra)], head(nth(0, vals)), [sym("imm-i"), tail(extra)]], st)
    else:
        raise RuntimeError("xa-air-rt: unknown expr call kind")

# Strips type tags from evaluated (operand . type) pairs to produce a flat AIR argument operand list.
def xa_air_rt_collect_ops(vals, acc):
    if (vals is None):
        return reverse(acc)
    else:
        return xa_air_rt_collect_ops(tail(vals), cons(head(head(vals)), acc))

# Emits the AIR instruction or block terminator for a statement form once all argument expressions are lowered.
def xa_air_rt_finish_stmt_call(kind, extra, vals, st):
    if al_equal(kind, sym("s-byte-put")):
        return xa_air_rt_s_byte_put(extra, head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals)), head(nth(3, vals)), st)
    elif al_equal(kind, sym("store")):
        return xa_air_rt_emit0("l.store", [[sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], st)
    elif al_equal(kind, sym("store-rel")):
        return xa_air_rt_emit0_attrs("l.store.rel", [[sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], [["ord", "rel"]], st)
    elif al_equal(kind, sym("xadd-void")):
        return tail(xa_air_rt_emit1_attrs("xa_", extra, "l.xadd", [[sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], [["ord", "sc"]], st))
    elif al_equal(kind, sym("xchg-void")):
        return tail(xa_air_rt_emit1_attrs("xx_", extra, "l.xchg", [[sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], [["ord", "sc"]], st))
    elif al_equal(kind, sym("storex")):
        mty = nth(0, extra)
        sc = nth(1, extra)
        disp = nth(2, extra)
        return xa_air_rt_emit0("l.storex", [
            [sym("imm-type"), mty],
            head(nth(0, vals)),
            head(nth(1, vals)),
            [sym("imm-i"), sc],
            [sym("imm-i"), disp],
            head(nth(2, vals))
        ], st)
    elif al_equal(kind, sym("tc-store")):
        sname = extra
        sty = xa_air_rt_tc_slot_ty(sname)
        ops = xa_air_rt_collect_ops(vals, None)
        return xa_air_rt_emit0("l.tc.store", cons([sym("imm-type"), sty], cons([sym("imm-sym"), sname], ops)), st)
    elif al_equal(kind, sym("hp-set")):
        return xa_air_rt_emit0("l.hp.set", [head(nth(0, vals))], st)
    elif al_equal(kind, sym("hl-set")):
        return xa_air_rt_emit0("l.hl.set", [head(nth(0, vals))], st)
    elif al_equal(kind, sym("memcpy")):
        return xa_air_rt_emit0("l.memcpy", xa_air_rt_collect_ops(vals, None), st)
    elif al_equal(kind, sym("memset")):
        return xa_air_rt_emit0("l.memset", xa_air_rt_collect_ops(vals, None), st)
    elif al_equal(kind, sym("icache-flush")):
        return xa_air_rt_emit0("l.icache.flush", xa_air_rt_collect_ops(vals, None), st)
    elif al_equal(kind, sym("let-mv")):
        bs = nth(0, extra)
        aop = nth(1, extra)
        mty = nth(2, extra)
        attrs = nth(3, extra)
        ops0 = xa_air_rt_collect_ops(vals, None)
        ops = (ops0 if (mty is None) else cons([sym("imm-type"), mty], ops0))
        mr = xa_air_rt_fresh_mv_dsts(bs, "mv_", st, None, None)
        dsts = nth(0, mr)
        vars = nth(1, mr)
        st1 = xa_air_rt_push_inst(xa_air_mk_inst(dsts, aop, ops, None, None, attrs), nth(2, mr))
        return xa_air_rt_bind_list_slots(vars, st1)
    elif al_equal(kind, sym("let-mv-call")):
        bs = nth(0, extra)
        fnm = nth(1, extra)
        ops = cons([sym("imm-sym"), fnm], xa_air_rt_collect_ops(vals, None))
        mr = xa_air_rt_fresh_mv_dsts(bs, "mv_", st, None, None)
        dsts = nth(0, mr)
        vars = nth(1, mr)
        st1 = xa_air_rt_push_inst(xa_air_mk_inst(dsts, "call", ops, None, None, None), nth(2, mr))
        return xa_air_rt_bind_list_slots(vars, st1)
    elif al_equal(kind, sym("let-mv-clo")):
        bs = nth(0, extra)
        ops = xa_air_rt_collect_ops(vals, None)
        mr = xa_air_rt_fresh_mv_dsts(bs, "mv_", st, None, None)
        dsts = nth(0, mr)
        vars = nth(1, mr)
        st1 = xa_air_rt_push_inst(xa_air_mk_inst(dsts, "call.clo", ops, None, None, None), nth(2, mr))
        return xa_air_rt_bind_list_slots(vars, st1)
    elif al_equal(kind, sym("sys-void")):
        ops = xa_air_rt_collect_ops(vals, None)
        if al_truthy(xa_air_rt_target_pal_sys_p(xa_air_rt_st_target(st))):
            pnm = xa_air_rt_sys_pal_name(extra)
            h = xa_sb_get(pnm, xa_air_rt_st_sigs(st))
            rets = (None if (h is None) else tail(h))
            if pairp(rets):
                return tail(xa_air_rt_emit1("sv_", head(rets), "call", cons([sym("imm-sym"), pnm], ops), st))
            else:
                return xa_air_rt_emit0("call", cons([sym("imm-sym"), pnm], ops), st)
        else:
            return tail(xa_air_rt_emit1("sv_", "i64", "l.sys", cons([sym("imm-sym"), extra], ops), st))
    elif al_equal(kind, sym("call-ext-void")):
        csym = nth(0, extra)
        nfixed = nth(1, extra)
        ops = xa_air_rt_collect_ops(vals, None)
        return xa_air_rt_emit0("call.ext", cons([sym("imm-sym"), csym], cons([sym("imm-i"), nfixed], ops)), st)
    elif al_equal(kind, sym("call-ext-raw-void")):
        csym = nth(0, extra)
        nfixed = nth(1, extra)
        ops = xa_air_rt_collect_ops(vals, None)
        return xa_air_rt_emit0("call.ext.raw", cons([sym("imm-sym"), csym], cons([sym("imm-i"), nfixed], ops)), st)
    elif al_equal(kind, sym("call-void")):
        fnm = extra
        h = xa_sb_get(fnm, xa_air_rt_st_sigs(st))
        rets = (None if (h is None) else tail(h))
        ops = xa_air_rt_collect_ops(vals, None)
        if al_truthy(xa_air_rt_nogc_ext_p(fnm)):
            return xa_air_rt_emit0_attrs("call.rt", cons([sym("imm-sym"), fnm], ops), [["nogc", True], ["eff", 3]], st)
        elif pairp(rets):
            return tail(xa_air_rt_emit1("cv_", head(rets), "call", cons([sym("imm-sym"), fnm], ops), st))
        else:
            return xa_air_rt_emit0("call", cons([sym("imm-sym"), fnm], ops), st)
    elif al_equal(kind, sym("call-clo-void")):
        ops = xa_air_rt_collect_ops(vals, None)
        return tail(xa_air_rt_emit1("cv_", "val", "call.clo", ops, st))
    elif al_equal(kind, sym("ret")):
        return xa_air_rt_close_blk(xa_air_mk_term("ret", xa_air_rt_collect_ops(vals, None), None, None), st)
    elif al_equal(kind, sym("tailcall")):
        ops = xa_air_rt_collect_ops(vals, None)
        if al_truthy(xa_air_rt_nogc_ext_p(extra)):
            return xa_air_rt_close_blk(xa_air_mk_term(
                "tailcall.rt",
                cons([sym("imm-sym"), extra], ops),
                None,
                [["nogc", True], ["eff", 3]]
            ), st)
        else:
            return xa_air_rt_close_blk(xa_air_mk_term("tailcall", cons([sym("imm-sym"), extra], ops), None, None), st)
    elif al_equal(kind, sym("tailcall-clo")):
        return xa_air_rt_close_blk(xa_air_mk_term("tailcall.clo", xa_air_rt_collect_ops(vals, None), None, None), st)
    elif al_equal(kind, sym("vstore")):
        return xa_air_rt_emit0("v.store", [[sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], st)
    else:
        raise RuntimeError("xa-air-rt: unknown stmt call kind")

# Tail-recursive CPS trampoline dispatching statement, expression, value-continuation, and unit-continuation steps.
def xa_air_rt_step(task, kstk, st):
    tag = head(task)
    if al_eq(tag, sym("unit")):
        return xa_air_rt_apply_k_unit(kstk, st)
    elif al_eq(tag, sym("val")):
        return xa_air_rt_apply_k_val(nth(1, task), kstk, st)
    elif al_eq(tag, sym("expr")):
        return xa_air_rt_step_expr(nth(1, task), kstk, st)
    elif al_eq(tag, sym("stmt")):
        if (not al_truthy(xa_air_rt_st_open_p(st))):
            return xa_air_rt_apply_k_unit(kstk, st)
        else:
            return xa_air_rt_step_stmt(nth(1, task), kstk, st)
    else:
        raise RuntimeError("xa-air-rt: invalid CPS task")

# Resumes unit-returning continuations for sequencing, lexical scope exit, statement if-joins, and while exits.
def xa_air_rt_apply_k_unit(kstk, st):
    if (kstk is None):
        return st
    else:
        k = head(kstk)
        krem = tail(kstk)
        kt = head(k)
        if al_eq(kt, sym("k-seq")):
            stmts = nth(1, k)
            if ((stmts is None) or (not al_truthy(xa_air_rt_st_open_p(st)))):
                return xa_air_rt_apply_k_unit(krem, st)
            else:
                return xa_air_rt_step([sym("stmt"), head(stmts)], cons([sym("k-seq"), tail(stmts)], krem), st)
        elif al_eq(kt, sym("k-let-end")):
            saved_env = nth(1, k)
            saved_asids = nth(2, k)
            return xa_air_rt_apply_k_unit(krem, xa_air_rt_st_set_vars(st, xa_air_rt_st_sid(st), saved_env, xa_air_rt_st_stys(st), xa_air_rt_st_svals(st), saved_asids))
        elif al_eq(kt, sym("k-if-then")):
            else_s = nth(1, k)
            has_else = nth(2, k)
            pre_sids = nth(3, k)
            pre_vals = nth(4, k)
            else_b = nth(6, k)
            then_open = xa_air_rt_st_open_p(st)
            then_end_b = xa_air_rt_st_bname(st)
            then_end_vals = xa_air_rt_st_svals(st)
            if (not al_truthy(has_else)):
                if (not al_truthy(then_open)):
                    st1 = xa_air_rt_st_set_svals(st, pre_vals)
                    return xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(else_b, None, None, st1))
                else:
                    jr = xa_air_rt_fresh_blk("ifj_", st)
                    join_b = head(jr)
                    st1 = tail(jr)
                    diff_sids = xa_air_rt_diff_sids_loop(pre_sids, pre_vals, then_end_vals, None)
                    then_args = xa_air_rt_sids_ops(diff_sids, then_end_vals, None)
                    false_args = xa_air_rt_sids_ops(diff_sids, pre_vals, None)
                    st2 = xa_air_rt_close_with_jump(join_b, then_args, st1)
                    st3 = xa_air_rt_open_blk(else_b, None, None, st2)
                    st4 = xa_air_rt_close_with_jump(join_b, false_args, st3)
                    jpr = xa_air_rt_mk_blk_params(diff_sids, "jp_", xa_air_rt_st_stys(st4), st4, None, pre_vals)
                    return xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(join_b, nth(0, jpr), None, xa_air_rt_st_set_svals(nth(2, jpr), nth(1, jpr))))
            else:
                st0 = (xa_air_rt_close_with_jump("__pending__", None, st) if al_truthy(then_open) else st)
                st1 = xa_air_rt_open_blk(else_b, None, None, xa_air_rt_st_set_svals(st0, pre_vals))
                return xa_air_rt_step([sym("stmt"), else_s], cons([sym("k-if-else"), pre_sids, pre_vals, then_open, then_end_b, then_end_vals], krem), st1)
        elif al_eq(kt, sym("k-if-else")):
            pre_sids = nth(1, k)
            pre_vals = nth(2, k)
            then_open = nth(3, k)
            then_end_b = nth(4, k)
            then_end_vals = nth(5, k)
            else_open = xa_air_rt_st_open_p(st)
            else_end_b = xa_air_rt_st_bname(st)
            else_end_vals = xa_air_rt_st_svals(st)
            if ((not al_truthy(then_open)) and (not al_truthy(else_open))):
                return xa_air_rt_apply_k_unit(krem, st)
            elif (al_truthy(then_open) and (not al_truthy(else_open))):
                jr = xa_air_rt_fresh_blk("ifj_", st)
                join_b = head(jr)
                st1 = tail(jr)
                nfblks = xa_air_rt_patch_last_jump(xa_air_rt_st_fblks(st1), then_end_b, join_b, None)
                st2 = xa_air_rt_st_set_blk(st1, None, None, None, None, None, nfblks)
                st3 = xa_air_rt_st_set_svals(st2, then_end_vals)
                return xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(join_b, None, None, st3))
            elif ((not al_truthy(then_open)) and al_truthy(else_open)):
                jr = xa_air_rt_fresh_blk("ifj_", st)
                join_b = head(jr)
                st1 = tail(jr)
                st2 = xa_air_rt_close_with_jump(join_b, None, st1)
                st3 = xa_air_rt_st_set_svals(st2, else_end_vals)
                return xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(join_b, None, None, st3))
            else:
                jr = xa_air_rt_fresh_blk("ifj_", st)
                join_b = head(jr)
                st1 = tail(jr)
                diff_sids = xa_air_rt_diff_sids_loop(pre_sids, then_end_vals, else_end_vals, None)
                then_args = xa_air_rt_sids_ops(diff_sids, then_end_vals, None)
                else_args = xa_air_rt_sids_ops(diff_sids, else_end_vals, None)
                st2 = xa_air_rt_close_with_jump(join_b, else_args, st1)
                nfblks = xa_air_rt_patch_last_jump(xa_air_rt_st_fblks(st2), then_end_b, join_b, then_args)
                st3 = xa_air_rt_st_set_blk(st2, None, None, None, None, None, nfblks)
                jpr = xa_air_rt_mk_blk_params(diff_sids, "jp_", xa_air_rt_st_stys(st3), st3, None, then_end_vals)
                return xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(join_b, nth(0, jpr), None, xa_air_rt_st_set_svals(nth(2, jpr), nth(1, jpr))))
        elif al_eq(kt, sym("k-cond-next")):
            mid_b = nth(1, k)
            rest_e = nth(2, k)
            tb = nth(3, k)
            targs = nth(4, k)
            fb = nth(5, k)
            fargs = nth(6, k)
            return xa_air_rt_step_cond(rest_e, tb, targs, fb, fargs, krem, xa_air_rt_open_blk(mid_b, None, None, st))
        elif al_eq(kt, sym("k-if-enter")):
            then_s = nth(1, k)
            else_s = nth(2, k)
            has_else = nth(3, k)
            pre_sids = nth(4, k)
            pre_vals = nth(5, k)
            then_b = nth(6, k)
            else_b = nth(7, k)
            return xa_air_rt_step([sym("stmt"), then_s], cons([sym("k-if-then"), else_s, has_else, pre_sids, pre_vals, then_b, else_b], krem), xa_air_rt_open_blk(then_b, None, None, st))
        elif al_eq(kt, sym("k-if-expr-enter")):
            then_e = nth(1, k)
            else_e = nth(2, k)
            pre_sids = nth(3, k)
            pre_vals = nth(4, k)
            then_b = nth(5, k)
            else_b = nth(6, k)
            return xa_air_rt_step([sym("expr"), then_e], cons([sym("k-if-expr-then"), else_e, else_b, pre_sids, pre_vals], krem), xa_air_rt_open_blk(then_b, None, None, st))
        elif al_eq(kt, sym("k-while-enter")):
            hdr_b = nth(1, k)
            body_b = nth(2, k)
            after_b = nth(3, k)
            mut_sids = nth(4, k)
            after_params = nth(5, k)
            after_svals = nth(6, k)
            saved_loops = nth(7, k)
            body = nth(8, k)
            has_brk = nth(9, k)
            loop_rec = [hdr_b, after_b, mut_sids]
            st2 = xa_air_rt_open_blk(body_b, None, None, xa_air_rt_st_set_loops(st, cons(loop_rec, saved_loops)))
            return xa_air_rt_step([sym("stmt"), cons(sym("progn"), body)], cons(
                [sym("k-while-body-end"), hdr_b, after_b, mut_sids, after_params, after_svals, saved_loops, has_brk],
                krem
            ), st2)
        elif al_eq(kt, sym("k-while-body-end")):
            hdr_b = nth(1, k)
            after_b = nth(2, k)
            mut_sids = nth(3, k)
            after_params = nth(4, k)
            after_svals = nth(5, k)
            saved_loops = nth(6, k)
            has_brk = nth(7, k)
            st0 = xa_air_rt_st_set_loops(st, saved_loops)
            st1 = (
                xa_air_rt_close_with_jump(hdr_b, xa_air_rt_sids_ops(mut_sids, xa_air_rt_st_svals(st0), None), st0)
                if al_truthy(xa_air_rt_st_open_p(st0))
                else st0
            )
            if al_truthy(has_brk):
                return xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(after_b, after_params, None, xa_air_rt_st_set_svals(st1, after_svals)))
            else:
                return xa_air_rt_apply_k_unit(krem, st1)
        else:
            raise RuntimeError("xa-air-rt: unexpected unit kont")

# Resumes value-receiving continuations for argument evaluation, n-ary folds, short-circuit logic, set!, let, if, and while.
def xa_air_rt_apply_k_val(val_pair, kstk, st):
    k = head(kstk)
    krem = tail(kstk)
    kt = head(k)
    op = head(val_pair)
    ty = tail(val_pair)
    if al_eq(kt, sym("k-args")):
        fn_kind = nth(1, k)
        extra = nth(2, k)
        rem_exprs = nth(3, k)
        acc_pairs = cons(val_pair, nth(4, k))
        is_stmt = nth(5, k)
        if pairp(rem_exprs):
            return xa_air_rt_step([sym("expr"), head(rem_exprs)], cons([sym("k-args"), fn_kind, extra, tail(rem_exprs), acc_pairs, is_stmt], krem), st)
        else:
            vals = reverse(acc_pairs)
            if al_truthy(is_stmt):
                return xa_air_rt_apply_k_unit(krem, xa_air_rt_finish_stmt_call(fn_kind, extra, vals, st))
            else:
                res = xa_air_rt_finish_expr_call(fn_kind, extra, vals, st)
                return xa_air_rt_apply_k_val(head(res), krem, tail(res))
    elif al_eq(kt, sym("k-fold")):
        air_op = nth(1, k)
        out_ty = nth(2, k)
        rem_exprs = nth(3, k)
        prev_pair = nth(4, k)
        res = (
            cons(val_pair, st)
            if (prev_pair is None)
            else xa_air_rt_emit1("fl_", out_ty, air_op, [head(prev_pair), op], st)
        )
        if pairp(rem_exprs):
            return xa_air_rt_step([sym("expr"), head(rem_exprs)], cons([sym("k-fold"), air_op, out_ty, tail(rem_exprs), head(res)], krem), tail(res))
        else:
            return xa_air_rt_apply_k_val(head(res), krem, tail(res))
    elif al_eq(kt, sym("k-and-first")):
        rem_exprs = nth(1, k)
        if (rem_exprs is None):
            return xa_air_rt_apply_k_val(val_pair, krem, st)
        elif al_equal(ty, "b1"):
            brt = xa_air_rt_fresh_blk("andt_", st)
            tb = head(brt)
            brj = xa_air_rt_fresh_blk("andj_", tail(brt))
            jb = head(brj)
            __th_1 = brj
            __th_2 = tail(__th_1)
            __th_3 = xa_air_rt_close_blk(xa_air_mk_term("br", [op, [sym("blk-ref"), tb, None], [sym("blk-ref"), jb, [op]]], None, None), __th_2)
            __th_4 = xa_air_rt_open_blk(tb, None, None, __th_3)
            return xa_air_rt_step([sym("expr"), head(rem_exprs)], cons([sym("k-logic-rest"), sym("and"), tail(rem_exprs), jb], krem), __th_4)
        else:
            return xa_air_rt_step([sym("expr"), head(rem_exprs)], cons([sym("k-fold"), "l.and", ty, tail(rem_exprs), val_pair], krem), st)
    elif al_eq(kt, sym("k-or-first")):
        rem_exprs = nth(1, k)
        if (rem_exprs is None):
            return xa_air_rt_apply_k_val(val_pair, krem, st)
        elif al_equal(ty, "b1"):
            brf = xa_air_rt_fresh_blk("orf_", st)
            fb = head(brf)
            brj = xa_air_rt_fresh_blk("orj_", tail(brf))
            jb = head(brj)
            __th_1 = brj
            __th_2 = tail(__th_1)
            __th_3 = xa_air_rt_close_blk(xa_air_mk_term("br", [op, [sym("blk-ref"), jb, [op]], [sym("blk-ref"), fb, None]], None, None), __th_2)
            __th_4 = xa_air_rt_open_blk(fb, None, None, __th_3)
            return xa_air_rt_step([sym("expr"), head(rem_exprs)], cons([sym("k-logic-rest"), sym("or"), tail(rem_exprs), jb], krem), __th_4)
        else:
            return xa_air_rt_step([sym("expr"), head(rem_exprs)], cons([sym("k-fold"), "l.or", ty, tail(rem_exprs), val_pair], krem), st)
    elif al_eq(kt, sym("k-logic-rest")):
        lkind = nth(1, k)
        rem_exprs = nth(2, k)
        jb = nth(3, k)
        if (rem_exprs is None):
            vr = xa_air_rt_fresh_val("lg_", st)
            vn = head(vr)
            __th_1 = xa_air_rt_close_with_jump(jb, [op], tail(vr))
            __th_2 = xa_air_rt_open_blk(jb, [[vn, "b1", None]], None, __th_1)
            return xa_air_rt_apply_k_val(cons([sym("var"), vn], "b1"), krem, __th_2)
        else:
            brn = xa_air_rt_fresh_blk("lgn_", st)
            nb = head(brn)
            st1 = tail(brn)
            tref = ([sym("blk-ref"), nb, None] if al_eq(lkind, sym("and")) else [sym("blk-ref"), jb, [op]])
            fref = ([sym("blk-ref"), jb, [op]] if al_eq(lkind, sym("and")) else [sym("blk-ref"), nb, None])
            __th_1 = st1
            __th_2 = xa_air_rt_close_blk(xa_air_mk_term("br", [op, tref, fref], None, None), __th_1)
            __th_3 = xa_air_rt_open_blk(nb, None, None, __th_2)
            return xa_air_rt_step([sym("expr"), head(rem_exprs)], cons([sym("k-logic-rest"), lkind, tail(rem_exprs), jb], krem), __th_3)
    elif al_eq(kt, sym("k-set")):
        nm = nth(1, k)
        h = xa_sb_get(nm, xa_air_rt_st_env(st))
        sid = (raise_err(("xa-air-rt: set! unbound " + nm)) if (h is None) else tail(h))
        st1 = xa_air_rt_st_set_svals(st, xa_sb_put(sid, op, xa_air_rt_st_svals(st)))
        return xa_air_rt_apply_k_unit(krem, st1)
    elif al_eq(kt, sym("k-let-step")):
        is_seq = nth(1, k)
        rem_bs = nth(2, k)
        done_bs = cons([nth(7, k), nth(8, k), op], nth(3, k))
        body = nth(4, k)
        saved_env = nth(5, k)
        saved_asids = nth(6, k)
        st1 = (xa_air_rt_bind_slot(nth(7, k), nth(8, k), op, st) if al_truthy(is_seq) else st)
        if pairp(rem_bs):
            nb = head(rem_bs)
            nnm = xa_air_ident_str(nth(0, nb))
            nty = xa_air_rt_parse_ty(nth(1, nb))
            return xa_air_rt_step([sym("expr"), nth(2, nb)], cons(
                [sym("k-let-step"), is_seq, tail(rem_bs), done_bs, body, saved_env, saved_asids, nnm, nty],
                krem
            ), st1)
        else:
            st2 = (st1 if al_truthy(is_seq) else xa_air_rt_bind_list_slots(reverse(done_bs), st1))
            return xa_air_rt_step([sym("stmt"), cons(sym("progn"), body)], cons([sym("k-let-end"), saved_env, saved_asids], krem), st2)
    elif al_eq(kt, sym("k-br-cond")):
        tb = nth(1, k)
        targs = nth(2, k)
        fb = nth(3, k)
        fargs = nth(4, k)
        return xa_air_rt_apply_k_unit(krem, xa_air_rt_close_blk(xa_air_mk_term("br", [op, [sym("blk-ref"), tb, targs], [sym("blk-ref"), fb, fargs]], None, None), st))
    elif al_eq(kt, sym("k-if-expr-then")):
        else_e = nth(1, k)
        else_b = nth(2, k)
        pre_sids = nth(3, k)
        pre_vals = nth(4, k)
        then_end_b = xa_air_rt_st_bname(st)
        then_end_vals = xa_air_rt_st_svals(st)
        st0 = xa_air_rt_close_with_jump("__pending__", None, st)
        st1 = xa_air_rt_open_blk(else_b, None, None, xa_air_rt_st_set_svals(st0, pre_vals))
        return xa_air_rt_step([sym("expr"), else_e], cons([sym("k-if-expr-else"), pre_sids, pre_vals, then_end_b, then_end_vals, val_pair], krem), st1)
    elif al_eq(kt, sym("k-if-expr-else")):
        pre_sids = nth(1, k)
        pre_vals = nth(2, k)
        then_end_b = nth(3, k)
        then_end_vals = nth(4, k)
        then_pair = nth(5, k)
        then_op = head(then_pair)
        rty = tail(then_pair)
        jr = xa_air_rt_fresh_blk("iej_", st)
        join_b = head(jr)
        st1 = tail(jr)
        diff_sids = xa_air_rt_diff_sids_loop(pre_sids, then_end_vals, xa_air_rt_st_svals(st1), None)
        then_args = cons(then_op, xa_air_rt_sids_ops(diff_sids, then_end_vals, None))
        else_args = cons(op, xa_air_rt_sids_ops(diff_sids, xa_air_rt_st_svals(st1), None))
        st2 = xa_air_rt_close_with_jump(join_b, else_args, st1)
        nfblks = xa_air_rt_patch_last_jump(xa_air_rt_st_fblks(st2), then_end_b, join_b, then_args)
        st3 = xa_air_rt_st_set_blk(st2, None, None, None, None, None, nfblks)
        vr = xa_air_rt_fresh_val("ie_", st3)
        rvn = head(vr)
        jpr = xa_air_rt_mk_blk_params(diff_sids, "jep_", xa_air_rt_st_stys(tail(vr)), tail(vr), None, then_end_vals)
        jparams = cons([rvn, rty, None], nth(0, jpr))
        st4 = xa_air_rt_open_blk(join_b, jparams, None, xa_air_rt_st_set_svals(nth(2, jpr), nth(1, jpr)))
        return xa_air_rt_apply_k_val(cons([sym("var"), rvn], rty), krem, st4)
    else:
        raise RuntimeError("xa-air-rt: unexpected val kont")

# Commits a batch of evaluated (name ty operand) bindings into the lexical environment (parallel let / let-mv).
def xa_air_rt_bind_list_slots(items, st):
    if (items is None):
        return st
    else:
        it = head(items)
        return xa_air_rt_bind_list_slots(tail(items), xa_air_rt_bind_slot(nth(0, it), nth(1, it), nth(2, it), st))

# Evaluates an argument expression list left-to-right in CPS before finalizing a statement or expression call.
def xa_air_rt_eval_args(kind, extra, exprs, is_stmt, kstk, st):
    if (exprs is None):
        if al_truthy(is_stmt):
            return xa_air_rt_apply_k_unit(kstk, xa_air_rt_finish_stmt_call(kind, extra, None, st))
        else:
            res = xa_air_rt_finish_expr_call(kind, extra, None, st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
    else:
        return xa_air_rt_step([sym("expr"), head(exprs)], cons([sym("k-args"), kind, extra, tail(exprs), None, is_stmt], kstk), st)

# Lowers one value-producing Alien-S v2 expression (literals, vars, TC/heap regs, ALU, loads, calls, if-expr) via CPS.
def xa_air_rt_step_expr(form, kstk, st):
    if f64p(form):
        return xa_air_rt_apply_k_val(cons([sym("imm-f"), f64_to_str(form)], "f64"), kstk, st)
    elif numberp(form):
        return xa_air_rt_apply_k_val(cons([sym("imm-i"), form], "i64"), kstk, st)
    elif symbolp(form):
        nm = symbol_to_string(form)
        res = xa_air_rt_eval_var(nm, st)
        return xa_air_rt_apply_k_val(res, kstk, st)
    elif stringp(form):
        res = xa_air_rt_emit1("cs_", "val", "h.const", [[sym("imm-str"), form]], st)
        return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
    elif (not (pairp(form) and al_truthy(xa_air_proper_list_p(form)))):
        raise RuntimeError("xa-air-rt: invalid expr")
    else:
        hd = xa_air_rt_kw_str(head(form))
        if al_equal(hd, "nil"):
            res = xa_air_rt_emit1("cn_", "val", "h.const", [[sym("imm-nil")]], st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif al_equal(hd, "true"):
            res = xa_air_rt_emit1("ct_", "val", "h.const", [[sym("imm-t")]], st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif al_equal(hd, "f"):
            fr = xa_air_parse_operand_f(nth(1, form))
            if al_truthy(xa_air_err_p(fr)):
                raise RuntimeError(tail(fr))
            else:
                return xa_air_rt_apply_k_val(cons(tail(fr), "f64"), kstk, st)
        elif al_equal(hd, "arch-id"):
            aid = (
                1
                if al_truthy(xa_air_rt_in_list_p("aarch64", xa_air_rt_target_chain(xa_air_rt_st_target(st))))
                else 0
            )
            return xa_air_rt_apply_k_val(cons([sym("imm-i"), aid], "i64"), kstk, st)
        elif al_equal(hd, "alloca"):
            sz = nth(1, form)
            if (numberp(sz) and (not f64p(sz))):
                return xa_air_rt_eval_args(sym("alloca"), None, [sz], None, kstk, st)
            else:
                raise RuntimeError("xa-air-rt: alloca size must be integer constant")
        elif al_equal(hd, "sym"):
            sn = xa_air_rt_lbl_str(nth(1, form))
            res = xa_air_rt_emit1("cs_", "val", "h.const", [[sym("imm-sym"), sn]], st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif al_equal(hd, "data"):
            dn = xa_air_rt_lbl_str(nth(1, form))
            res = xa_air_rt_emit1("cd_", "val", "h.const", [[sym("imm-data"), dn]], st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif al_equal(hd, "hp-get"):
            res = xa_air_rt_emit1("hp_", "i64", "l.hp.get", None, st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif al_equal(hd, "hl-get"):
            res = xa_air_rt_emit1("hl_", "i64", "l.hl.get", None, st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif al_equal(hd, "fp-get"):
            res = xa_air_rt_emit1("fp_", "i64", "l.fp.get", None, st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif al_equal(hd, "cycles"):
            res = xa_air_rt_emit1("cy_", "i64", "l.cycles", None, st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif al_equal(hd, "clo-self"):
            res = xa_air_rt_emit1("cs_", "val", "l.clo.self", None, st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif al_equal(hd, "sym-addr"):
            lbl = xa_air_rt_lbl_str(nth(1, form))
            res = xa_air_rt_emit1("sa_", "i64", "l.sym.addr", [[sym("imm-sym"), lbl]], st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif al_equal(hd, "tc-load"):
            sname = xa_air_rt_kw_str(nth(1, form))
            sty = xa_air_rt_tc_slot_ty(sname)
            res = xa_air_rt_emit1("tc_", sty, "l.tc.load", [[sym("imm-type"), sty], [sym("imm-sym"), sname]], st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif (al_equal(hd, "val->i64") or
            al_equal(hd, "i64->val") or
            al_equal(hd, "ptr->i64") or
            al_equal(hd, "i64->ptr") or
            al_equal(hd, "fix-word") or
            al_equal(hd, "neg") or
            al_equal(hd, "not") or
            al_equal(hd, "fsqrt") or
            al_equal(hd, "i64->f64") or
            al_equal(hd, "f64->i64") or
            al_equal(hd, "f32->f64") or
            al_equal(hd, "f64->f32") or
            al_equal(hd, "popcnt") or
            al_equal(hd, "clz") or
            al_equal(hd, "ctz") or
            al_equal(hd, "bswap32") or
            al_equal(hd, "bswap64")):
            return xa_air_rt_eval_args(sym("unop"), hd, [nth(1, form)], None, kstk, st)
        elif al_equal(hd, "f64->bits"):
            return xa_air_rt_eval_args(sym("ty-unop"), cons("l.bitcast", "i64"), [nth(1, form)], None, kstk, st)
        elif al_equal(hd, "bits->f64"):
            return xa_air_rt_eval_args(sym("ty-unop"), cons("l.bitcast", "f64"), [nth(1, form)], None, kstk, st)
        elif al_equal(hd, "f32->bits"):
            return xa_air_rt_eval_args(sym("ty-unop"), cons("l.bitcast", "i32"), [nth(1, form)], None, kstk, st)
        elif al_equal(hd, "bits->f32"):
            return xa_air_rt_eval_args(sym("ty-unop"), cons("l.bitcast", "f32"), [nth(1, form)], None, kstk, st)
        elif (al_equal(hd, "zext") or al_equal(hd, "sext") or al_equal(hd, "trunc")):
            mty = xa_air_rt_parse_ty(nth(1, form))
            aop = ("l." + hd)
            return xa_air_rt_eval_args(sym("ty-unop"), cons(aop, mty), [nth(2, form)], None, kstk, st)
        elif (al_equal(hd, "-") and al_equal(xa_list_len(form), 2)):
            return xa_air_rt_eval_args(sym("unop"), "neg", [nth(1, form)], None, kstk, st)
        elif al_equal(hd, "and"):
            if (tail(form) is None):
                res = xa_air_rt_emit1("tr_", "b1", "l.eq", [[sym("imm-i"), 0], [sym("imm-i"), 0]], st)
                return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
            else:
                return xa_air_rt_step([sym("expr"), nth(1, form)], cons([sym("k-and-first"), tail(tail(form))], kstk), st)
        elif al_equal(hd, "or"):
            if (tail(form) is None):
                res = xa_air_rt_emit1("fl_", "b1", "l.eq", [[sym("imm-i"), 0], [sym("imm-i"), 1]], st)
                return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
            else:
                return xa_air_rt_step([sym("expr"), nth(1, form)], cons([sym("k-or-first"), tail(tail(form))], kstk), st)
        elif (not (xa_air_rt_bin_alu_op(hd) is None)):
            aop = xa_air_rt_bin_alu_op(hd)
            if (xa_list_len(form) > 3):
                return xa_air_rt_step([sym("expr"), nth(1, form)], cons([sym("k-fold"), aop, "i64", tail(tail(form)), None], kstk), st)
            else:
                return xa_air_rt_eval_args(sym("binop"), [aop, "i64"], [nth(1, form), nth(2, form)], None, kstk, st)
        elif (not (xa_air_rt_fbin_op(hd) is None)):
            fpair = xa_air_rt_fbin_op(hd)
            if (xa_list_len(form) > 3):
                return xa_air_rt_step([sym("expr"), nth(1, form)], cons([sym("k-fold"), nth(0, fpair), nth(1, fpair), tail(tail(form)), None], kstk), st)
            else:
                return xa_air_rt_eval_args(sym("binop"), fpair, [nth(1, form), nth(2, form)], None, kstk, st)
        elif (not (xa_air_rt_cmp_op(hd) is None)):
            return xa_air_rt_eval_args(sym("binop"), [xa_air_rt_cmp_op(hd), "b1"], [nth(1, form), nth(2, form)], None, kstk, st)
        elif (not (xa_air_rt_fcmp_op(hd) is None)):
            return xa_air_rt_eval_args(sym("fcmp"), xa_air_rt_fcmp_op(hd), [nth(1, form), nth(2, form)], None, kstk, st)
        elif al_equal(hd, "rotr32"):
            return xa_air_rt_eval_args(sym("rotr32"), None, [nth(1, form), nth(2, form)], None, kstk, st)
        elif al_equal(hd, "mulh"):
            return xa_air_rt_eval_args(sym("binop"), ["l.mulh", "i64"], [nth(1, form), nth(2, form)], None, kstk, st)
        elif al_equal(hd, "umulh"):
            return xa_air_rt_eval_args(sym("binop"), ["l.umulh", "i64"], [nth(1, form), nth(2, form)], None, kstk, st)
        elif al_equal(hd, "ptr+"):
            return xa_air_rt_eval_args(sym("ptr+"), None, [nth(1, form), nth(2, form)], None, kstk, st)
        elif al_equal(hd, "select"):
            if (al_equal(xa_list_len(form), 4) and
                al_truthy(xa_air_rt_b1_expr_p(nth(1, form))) and
                al_truthy(xa_air_rt_int_lit_p(nth(2, form))) and
                al_truthy(xa_air_rt_int_lit_p(nth(3, form))) and
                al_num_eq(nth(2, form), 1) and
                al_num_eq(nth(3, form), 0)):
                return xa_air_rt_eval_args(sym("ty-unop"), cons("l.zext", "i64"), [nth(1, form)], None, kstk, st)
            else:
                return xa_air_rt_eval_args(sym("select"), None, [nth(1, form), nth(2, form), nth(3, form)], None, kstk, st)
        elif al_equal(hd, "fma"):
            return xa_air_rt_eval_args(sym("fma"), "f64", [nth(1, form), nth(2, form), nth(3, form)], None, kstk, st)
        elif al_equal(hd, "f32-fma"):
            return xa_air_rt_eval_args(sym("fma"), "f32", [nth(1, form), nth(2, form), nth(3, form)], None, kstk, st)
        elif al_equal(hd, "if"):
            ce = nth(1, form)
            te = nth(2, form)
            ee = nth(3, form)
            if (al_truthy(xa_air_rt_int_lit_p(te)) and
                al_truthy(xa_air_rt_int_lit_p(ee)) and
                al_num_eq(te, 1) and
                al_num_eq(ee, 0) and
                pairp(ce) and
                al_truthy(xa_air_proper_list_p(ce)) and
                ((not (xa_air_rt_cmp_op(xa_air_rt_kw_str(head(ce))) is None)) or
                    (not (xa_air_rt_fcmp_op(xa_air_rt_kw_str(head(ce))) is None)))):
                return xa_air_rt_eval_args(sym("ty-unop"), cons("l.zext", "i64"), [ce], None, kstk, st)
            else:
                pre_sids = xa_air_rt_st_asids(st)
                pre_vals = xa_air_rt_st_svals(st)
                brt = xa_air_rt_fresh_blk("iet_", st)
                then_b = head(brt)
                bre = xa_air_rt_fresh_blk("iee_", tail(brt))
                else_b = head(bre)
                return xa_air_rt_step_cond(ce, then_b, None, else_b, None, cons([sym("k-if-expr-enter"), te, ee, pre_sids, pre_vals, then_b, else_b], kstk), tail(bre))
        elif al_equal(hd, "xa-s-byte-at"):
            return xa_air_rt_eval_args(sym("s-byte-at"), xa_air_rt_kw_str(nth(1, form)), tail(tail(form)), None, kstk, st)
        elif al_equal(hd, "xa-s-load-u64"):
            return xa_air_rt_eval_args(sym("s-load-u64"), xa_air_rt_kw_str(nth(1, form)), tail(tail(form)), None, kstk, st)
        elif al_equal(hd, "load"):
            mty = xa_air_rt_parse_ty(nth(1, form))
            fm = xa_air_rt_fold_mem(mty, nth(2, form), nth(3, form))
            if al_eq(head(fm), sym("loadx")):
                return xa_air_rt_eval_args(sym("loadx"), [mty, nth(3, fm), nth(4, fm)], [nth(1, fm), nth(2, fm)], None, kstk, st)
            else:
                return xa_air_rt_eval_args(sym("load"), mty, [nth(1, fm), nth(2, fm)], None, kstk, st)
        elif al_equal(hd, "load-acq"):
            mty = xa_air_rt_parse_ty(nth(1, form))
            return xa_air_rt_eval_args(sym("load-acq"), mty, [nth(2, form), nth(3, form)], None, kstk, st)
        elif al_equal(hd, "load-vol"):
            mty = xa_air_rt_parse_ty(nth(1, form))
            return xa_air_rt_eval_args(sym("load-vol"), mty, [nth(2, form), nth(3, form)], None, kstk, st)
        elif al_equal(hd, "xadd"):
            mty = xa_air_rt_parse_ty(nth(1, form))
            return xa_air_rt_eval_args(sym("xadd"), mty, [nth(2, form), nth(3, form), nth(4, form)], None, kstk, st)
        elif al_equal(hd, "xchg"):
            mty = xa_air_rt_parse_ty(nth(1, form))
            return xa_air_rt_eval_args(sym("xchg"), mty, [nth(2, form), nth(3, form), nth(4, form)], None, kstk, st)
        elif al_equal(hd, "loadx"):
            mty = xa_air_rt_parse_ty(nth(1, form))
            sc = nth(4, form)
            disp = nth(5, form)
            return xa_air_rt_eval_args(sym("loadx"), [mty, sc, disp], [nth(2, form), nth(3, form)], None, kstk, st)
        elif al_equal(hd, "call"):
            return xa_air_rt_eval_args(sym("call-expr"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), None, kstk, st)
        elif al_equal(hd, "call-clo"):
            return xa_air_rt_eval_args(sym("call-clo-expr"), None, tail(form), None, kstk, st)
        elif al_equal(hd, "call-rt"):
            return xa_air_rt_eval_args(sym("call-rt-expr"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), None, kstk, st)
        elif al_equal(hd, "call-ext"):
            return xa_air_rt_eval_args(sym("call-ext-expr"), [xa_air_rt_lbl_str(nth(1, form)), nth(2, form), "i64"], tail(tail(tail(form))), None, kstk, st)
        elif al_equal(hd, "call-ext-raw"):
            return xa_air_rt_eval_args(sym("call-ext-raw-expr"), [xa_air_rt_lbl_str(nth(1, form)), nth(2, form), "i64"], tail(tail(tail(form))), None, kstk, st)
        elif al_equal(hd, "call-ext-ty"):
            return xa_air_rt_eval_args(sym("call-ext-expr"), [xa_air_rt_lbl_str(nth(2, form)), nth(3, form), xa_air_rt_parse_ty(nth(1, form))], tail(tail(tail(tail(form)))), None, kstk, st)
        elif al_equal(hd, "call-ext-raw-ty"):
            return xa_air_rt_eval_args(sym("call-ext-raw-expr"), [xa_air_rt_lbl_str(nth(2, form)), nth(3, form), xa_air_rt_parse_ty(nth(1, form))], tail(tail(tail(tail(form)))), None, kstk, st)
        elif al_equal(hd, "sys"):
            return xa_air_rt_eval_args(sym("sys-expr"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), None, kstk, st)
        elif al_equal(hd, "vload"):
            return xa_air_rt_eval_args(sym("vload"), xa_air_rt_parse_ty(nth(1, form)), [nth(2, form), nth(3, form)], None, kstk, st)
        elif (al_equal(hd, "vadd") or al_equal(hd, "vmul") or al_equal(hd, "veq") or al_equal(hd, "vor")):
            return xa_air_rt_eval_args(sym("vbin"), ("v.add" if al_equal(hd, "vadd") else ("v.mul" if al_equal(hd, "vmul") else ("v.or" if al_equal(hd, "vor") else "v.cmpeq"))), [nth(1, form), nth(2, form)], None, kstk, st)
        elif al_equal(hd, "vfma"):
            return xa_air_rt_eval_args(sym("vfma"), None, [nth(1, form), nth(2, form), nth(3, form)], None, kstk, st)
        elif al_equal(hd, "vbcast"):
            return xa_air_rt_eval_args(sym("vbcast"), xa_air_rt_parse_ty(nth(1, form)), [nth(2, form)], None, kstk, st)
        elif al_equal(hd, "vzero"):
            vty = xa_air_rt_parse_ty(nth(1, form))
            chk = (
                True
                if al_truthy(xa_air_v_vec_type_p(vty))
                else raise_err("xa-air-rt: vzero expects (vec ELEM LANES)")
            )
            z = ([sym("imm-f"), "0.0"] if al_truthy(xa_air_v_float_type_p(nth(1, vty))) else [sym("imm-i"), 0])
            res = xa_air_rt_emit1("vz_", vty, "v.broadcast", [[sym("imm-type"), vty], z], st)
            return xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        elif al_equal(hd, "vmask"):
            return xa_air_rt_eval_args(sym("vmask"), None, [nth(1, form)], None, kstk, st)
        elif al_equal(hd, "vred"):
            rop = (symbol_to_string(nth(1, form)) if symbolp(nth(1, form)) else "")
            if (not al_num_eq(xa_list_len(form), 3)):
                raise RuntimeError("xa-air-rt: vred expects (vred OP v)")
            elif (not (al_equal(rop, "add") or
                al_equal(rop, "mul") or
                al_equal(rop, "min") or
                al_equal(rop, "max") or
                al_equal(rop, "and") or
                al_equal(rop, "or") or
                al_equal(rop, "xor"))):
                raise RuntimeError("xa-air-rt: vred op must be add, mul, min, max, and, or or xor")
            else:
                return xa_air_rt_eval_args(sym("vred"), rop, [nth(2, form)], None, kstk, st)
        elif al_equal(hd, "vwiden"):
            return xa_air_rt_eval_args(sym("vwiden"), xa_air_rt_parse_ty(nth(1, form)), [nth(2, form)], None, kstk, st)
        elif al_equal(hd, "vget"):
            k = nth(3, form)
            if (not (numberp(k) and (k >= 0) and (k < 64))):
                raise RuntimeError("xa-air-rt: vget lane/half index must be a literal 0..63")
            else:
                return xa_air_rt_eval_args(sym("vget"), cons(xa_air_rt_parse_ty(nth(1, form)), k), [nth(2, form)], None, kstk, st)
        else:
            raise RuntimeError(("xa-air-rt: unsupported expr op " + (hd if stringp(hd) else format_sexp(form))))

# Lowers one Alien-S v2 statement (progn, let/let*/let-mv, set!, if/when/unless, while/break/continue, stores, ret/tailcall, impl).
def xa_air_rt_step_stmt(form, kstk, st):
    if (not (pairp(form) and al_truthy(xa_air_proper_list_p(form)))):
        raise RuntimeError("xa-air-rt: invalid stmt")
    else:
        hd = xa_air_rt_kw_str(head(form))
        if al_equal(hd, "progn"):
            return xa_air_rt_apply_k_unit(cons([sym("k-seq"), tail(form)], kstk), st)
        elif (al_equal(hd, "let") or al_equal(hd, "let*")):
            is_seq = al_equal(hd, "let*")
            bs = nth(1, form)
            body = tail(tail(form))
            saved_env = xa_air_rt_st_env(st)
            saved_asids = xa_air_rt_st_asids(st)
            if (bs is None):
                return xa_air_rt_step([sym("stmt"), cons(sym("progn"), body)], kstk, st)
            else:
                b0 = head(bs)
                nm0 = xa_air_ident_str(nth(0, b0))
                ty0 = xa_air_rt_parse_ty(nth(1, b0))
                return xa_air_rt_step([sym("expr"), nth(2, b0)], cons([sym("k-let-step"), is_seq, tail(bs), None, body, saved_env, saved_asids, nm0, ty0], kstk), st)
        elif al_equal(hd, "let-mv"):
            bs = xa_air_rt_parse_mv_bindings(nth(1, form), None)
            expr = nth(2, form)
            body = tail(tail(tail(form)))
            saved_env = xa_air_rt_st_env(st)
            saved_asids = xa_air_rt_st_asids(st)
            kstk1 = cons([sym("k-seq"), body], cons([sym("k-let-end"), saved_env, saved_asids], kstk))
            ehd = (
                xa_air_rt_kw_str(head(expr))
                if (pairp(expr) and al_truthy(xa_air_proper_list_p(expr)))
                else raise_err("xa-air-rt: let-mv expr must be a form")
            )
            if al_equal(ehd, "add-ovf"):
                return xa_air_rt_eval_args(sym("let-mv"), [bs, "l.add.ovf", None, None], [nth(1, expr), nth(2, expr)], True, kstk1, st)
            elif al_equal(ehd, "sub-ovf"):
                return xa_air_rt_eval_args(sym("let-mv"), [bs, "l.sub.ovf", None, None], [nth(1, expr), nth(2, expr)], True, kstk1, st)
            elif al_equal(ehd, "mul-ovf"):
                return xa_air_rt_eval_args(sym("let-mv"), [bs, "l.mul.ovf", None, None], [nth(1, expr), nth(2, expr)], True, kstk1, st)
            elif al_equal(ehd, "cas"):
                mty = xa_air_rt_parse_ty(nth(1, expr))
                return xa_air_rt_eval_args(sym("let-mv"), [bs, "l.cas", mty, [["ord", "sc"]]], [nth(2, expr), nth(3, expr), nth(4, expr), nth(5, expr)], True, kstk1, st)
            elif al_equal(ehd, "call"):
                return xa_air_rt_eval_args(sym("let-mv-call"), [bs, xa_air_rt_lbl_str(nth(1, expr))], tail(tail(expr)), True, kstk1, st)
            elif al_equal(ehd, "call-clo"):
                return xa_air_rt_eval_args(sym("let-mv-clo"), [bs], tail(expr), True, kstk1, st)
            else:
                raise RuntimeError(("xa-air-rt: unsupported let-mv expr " + (ehd if stringp(ehd) else format_sexp(expr))))
        elif al_equal(hd, "set!"):
            nm = xa_air_ident_str(nth(1, form))
            return xa_air_rt_step([sym("expr"), nth(2, form)], cons([sym("k-set"), nm], kstk), st)
        elif al_equal(hd, "if"):
            n = xa_list_len(form)
            cond_e = nth(1, form)
            then_s = nth(2, form)
            has_else = al_bool((n >= 4))
            else_s = (nth(3, form) if al_truthy(has_else) else None)
            pre_sids = xa_air_rt_st_asids(st)
            pre_vals = xa_air_rt_st_svals(st)
            brt = xa_air_rt_fresh_blk("ift_", st)
            then_b = head(brt)
            bre = xa_air_rt_fresh_blk("ife_", tail(brt))
            else_b = head(bre)
            return xa_air_rt_step_cond(cond_e, then_b, None, else_b, None, cons([sym("k-if-enter"), then_s, else_s, has_else, pre_sids, pre_vals, then_b, else_b], kstk), tail(bre))
        elif al_equal(hd, "when"):
            return xa_air_rt_step_stmt([sym("if"), nth(1, form), cons(sym("progn"), tail(tail(form)))], kstk, st)
        elif al_equal(hd, "unless"):
            return xa_air_rt_step_stmt([sym("if"), [sym("not"), nth(1, form)], cons(sym("progn"), tail(tail(form)))], kstk, st)
        elif al_equal(hd, "while"):
            cond_e = nth(1, form)
            body = tail(tail(form))
            env = xa_air_rt_st_env(st)
            mut_sids = xa_air_rt_scan_mut_loop(xa_air_rt_push_forms(body, env, None), None, None)
            pre_vals = xa_air_rt_st_svals(st)
            stys = xa_air_rt_st_stys(st)
            init_args = xa_air_rt_sids_ops(mut_sids, pre_vals, None)
            is_inf = xa_air_rt_const_true_p(cond_e)
            has_brk = (xa_air_rt_scan_break_loop(body, xa_air_rt_st_target(st)) if al_truthy(is_inf) else True)
            brh = xa_air_rt_fresh_blk("wh_", st)
            hdr_b = head(brh)
            brb = (cons(hdr_b, tail(brh)) if al_truthy(is_inf) else xa_air_rt_fresh_blk("wb_", tail(brh)))
            body_b = head(brb)
            bra = xa_air_rt_fresh_blk("wa_", tail(brb))
            after_b = head(bra)
            st1 = xa_air_rt_close_with_jump(hdr_b, init_args, tail(bra))
            hpr = xa_air_rt_mk_blk_params(mut_sids, "whp_", stys, st1, None, pre_vals)
            hdr_params = nth(0, hpr)
            hdr_svals = nth(1, hpr)
            hdr_ops = xa_air_rt_sids_ops(mut_sids, hdr_svals, None)
            apr = xa_air_rt_mk_blk_params(mut_sids, "wap_", stys, nth(2, hpr), None, pre_vals)
            after_params = nth(0, apr)
            after_svals = nth(1, apr)
            st2 = xa_air_rt_open_blk(hdr_b, hdr_params, ["loop-header"], xa_air_rt_st_set_svals(nth(2, apr), hdr_svals))
            saved_loops = xa_air_rt_st_loops(st2)
            if al_truthy(is_inf):
                loop_rec = [hdr_b, after_b, mut_sids]
                st3 = xa_air_rt_st_set_loops(st2, cons(loop_rec, saved_loops))
                return xa_air_rt_step([sym("stmt"), cons(sym("progn"), body)], cons(
                    [sym("k-while-body-end"), hdr_b, after_b, mut_sids, after_params, after_svals, saved_loops, has_brk],
                    kstk
                ), st3)
            else:
                return xa_air_rt_step_cond(cond_e, body_b, None, after_b, hdr_ops, cons(
                    [
                        sym("k-while-enter"),
                        hdr_b,
                        body_b,
                        after_b,
                        mut_sids,
                        after_params,
                        after_svals,
                        saved_loops,
                        body,
                        True
                    ],
                    kstk
                ), st2)
        elif al_equal(hd, "break"):
            loops = xa_air_rt_st_loops(st)
            if (loops is None):
                raise RuntimeError("xa-air-rt: break outside while")
            else:
                lp = head(loops)
                after_b = nth(1, lp)
                mut_sids = nth(2, lp)
                args = xa_air_rt_sids_ops(mut_sids, xa_air_rt_st_svals(st), None)
                return xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_with_jump(after_b, args, st))
        elif al_equal(hd, "continue"):
            loops = xa_air_rt_st_loops(st)
            if (loops is None):
                raise RuntimeError("xa-air-rt: continue outside while")
            else:
                lp = head(loops)
                hdr_b = nth(0, lp)
                mut_sids = nth(2, lp)
                args = xa_air_rt_sids_ops(mut_sids, xa_air_rt_st_svals(st), None)
                return xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_with_jump(hdr_b, args, st))
        elif al_equal(hd, "ret"):
            return xa_air_rt_eval_args(sym("ret"), None, tail(form), True, kstk, st)
        elif (al_equal(hd, "call") or al_equal(hd, "call-void")):
            return xa_air_rt_eval_args(sym("call-void"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), True, kstk, st)
        elif (al_equal(hd, "call-ext") or al_equal(hd, "call-ext-void")):
            return xa_air_rt_eval_args(sym("call-ext-void"), [xa_air_rt_lbl_str(nth(1, form)), nth(2, form)], tail(tail(tail(form))), True, kstk, st)
        elif (al_equal(hd, "call-ext-raw") or al_equal(hd, "call-ext-raw-void")):
            return xa_air_rt_eval_args(sym("call-ext-raw-void"), [xa_air_rt_lbl_str(nth(1, form)), nth(2, form)], tail(tail(tail(form))), True, kstk, st)
        elif al_equal(hd, "call-clo"):
            return xa_air_rt_eval_args(sym("call-clo-void"), None, tail(form), True, kstk, st)
        elif al_equal(hd, "tailcall"):
            return xa_air_rt_eval_args(sym("tailcall"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), True, kstk, st)
        elif al_equal(hd, "tailcall-clo"):
            return xa_air_rt_eval_args(sym("tailcall-clo"), None, tail(form), True, kstk, st)
        elif al_equal(hd, "xa-s-byte-put"):
            return xa_air_rt_eval_args(sym("s-byte-put"), xa_air_rt_kw_str(nth(1, form)), tail(tail(form)), True, kstk, st)
        elif al_equal(hd, "store"):
            mty = xa_air_rt_parse_ty(nth(1, form))
            fm = xa_air_rt_fold_mem(mty, nth(2, form), nth(3, form))
            if al_eq(head(fm), sym("loadx")):
                return xa_air_rt_eval_args(sym("storex"), [mty, nth(3, fm), nth(4, fm)], [nth(1, fm), nth(2, fm), nth(4, form)], True, kstk, st)
            else:
                return xa_air_rt_eval_args(sym("store"), mty, [nth(1, fm), nth(2, fm), nth(4, form)], True, kstk, st)
        elif al_equal(hd, "store-rel"):
            mty = xa_air_rt_parse_ty(nth(1, form))
            return xa_air_rt_eval_args(sym("store-rel"), mty, [nth(2, form), nth(3, form), nth(4, form)], True, kstk, st)
        elif al_equal(hd, "xadd"):
            mty = xa_air_rt_parse_ty(nth(1, form))
            return xa_air_rt_eval_args(sym("xadd-void"), mty, [nth(2, form), nth(3, form), nth(4, form)], True, kstk, st)
        elif al_equal(hd, "xchg"):
            mty = xa_air_rt_parse_ty(nth(1, form))
            return xa_air_rt_eval_args(sym("xchg-void"), mty, [nth(2, form), nth(3, form), nth(4, form)], True, kstk, st)
        elif al_equal(hd, "fence"):
            ord = (xa_air_rt_kw_str(nth(1, form)) if pairp(tail(form)) else "sc")
            return xa_air_rt_apply_k_unit(kstk, xa_air_rt_emit0_attrs("l.fence", None, [["ord", ord]], st))
        elif al_equal(hd, "spin-hint"):
            return xa_air_rt_apply_k_unit(kstk, xa_air_rt_emit0("l.spin-hint", None, st))
        elif al_equal(hd, "storex"):
            mty = xa_air_rt_parse_ty(nth(1, form))
            sc = nth(4, form)
            disp = nth(5, form)
            return xa_air_rt_eval_args(sym("storex"), [mty, sc, disp], [nth(2, form), nth(3, form), nth(6, form)], True, kstk, st)
        elif al_equal(hd, "tc-store"):
            return xa_air_rt_eval_args(sym("tc-store"), xa_air_rt_kw_str(nth(1, form)), tail(tail(form)), True, kstk, st)
        elif al_equal(hd, "hp-set"):
            return xa_air_rt_eval_args(sym("hp-set"), None, [nth(1, form)], True, kstk, st)
        elif al_equal(hd, "hl-set"):
            return xa_air_rt_eval_args(sym("hl-set"), None, [nth(1, form)], True, kstk, st)
        elif al_equal(hd, "memcpy"):
            return xa_air_rt_eval_args(sym("memcpy"), None, [nth(1, form), nth(2, form), nth(3, form)], True, kstk, st)
        elif al_equal(hd, "memset"):
            return xa_air_rt_eval_args(sym("memset"), None, [nth(1, form), nth(2, form), nth(3, form)], True, kstk, st)
        elif al_equal(hd, "icache-flush"):
            return xa_air_rt_eval_args(sym("icache-flush"), None, [nth(1, form), nth(2, form)], True, kstk, st)
        elif al_equal(hd, "sys-void"):
            return xa_air_rt_eval_args(sym("sys-void"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), True, kstk, st)
        elif al_equal(hd, "trap"):
            tk = xa_air_rt_kw_str(nth(1, form))
            return xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_blk(xa_air_mk_term("trap", [[sym("imm-sym"), tk]], None, None), st))
        elif al_equal(hd, "impl"):
            branch = xa_air_rt_pick_impl(tail(form), xa_air_rt_st_target(st))
            if (branch is None):
                return xa_air_rt_apply_k_unit(kstk, st)
            else:
                return xa_air_rt_step([sym("stmt"), cons(sym("progn"), branch)], kstk, st)
        elif al_equal(hd, "vstore"):
            return xa_air_rt_eval_args(sym("vstore"), xa_air_rt_parse_ty(nth(1, form)), [nth(2, form), nth(3, form), nth(4, form)], True, kstk, st)
        elif al_equal(hd, "vzeroupper"):
            return xa_air_rt_apply_k_unit(kstk, xa_air_rt_emit0("v.zeroupper", None, st))
        else:
            raise RuntimeError(("xa-air-rt: unsupported stmt op " + hd))

# Reserves routine parameter names in the used-name map and binds their initial SSA slots before lowering the body.
def xa_air_rt_seed_params(params, st):
    if (params is None):
        return st
    else:
        p = head(params)
        nm = nth(0, p)
        ty = nth(1, p)
        __th_1 = st
        __th_2 = xa_air_rt_st_used(__th_1)
        __th_3 = xa_sb_put(nm, True, __th_2)
        __th_4 = xa_air_rt_st_set_ids(st, xa_air_rt_st_vid(st), xa_air_rt_st_bid(st), __th_3)
        __th_5 = xa_air_rt_bind_slot(nm, ty, [sym("var"), nm], __th_4)
        return xa_air_rt_seed_params(tail(params), __th_5)

# Lowers one Alien-S v2 (routine ...) form into a verified AIR-L function record using the module signature map.
def xa_air_rt_lower_routine_sigs(form, target, sig_map):
    hdr = xa_air_rt_parse_routine_hdr(form)
    fname = nth(0, hdr)
    params = nth(1, hdr)
    rets = nth(2, hdr)
    attrs = nth(3, hdr)
    body = nth(4, hdr)
    st0 = xa_air_rt_seed_params(params, xa_air_rt_mk_st(target, sig_map, rets))
    st1 = xa_air_rt_open_blk("entry", params, None, st0)
    st2 = xa_air_rt_step([sym("stmt"), cons(sym("progn"), body)], None, st1)
    st3 = (
        (
            xa_air_rt_close_blk(xa_air_mk_term("ret", None, None, None), st2)
            if (rets is None)
            else raise_err(("xa-air-rt: missing ret in non-void routine " + fname))
        )
        if al_truthy(xa_air_rt_st_open_p(st2))
        else st2
    )
    raw_blks = reverse(xa_air_rt_st_fblks(st3))
    bi = xa_air_l_build_blks_loop(raw_blks, 0, None, None, None, {}, None, 0, {})
    return xa_air_mk_fn(
        fname,
        params,
        rets,
        0,
        0,
        xa_air_list_to_vec(nth(0, bi)),
        nth(1, bi),
        nth(2, bi),
        nth(3, bi),
        attrs
    )

# Standalone entry point lowering a single Alien-S v2 routine with default trampoline signatures.
def xa_air_rt_lower_routine(form, target):
    hdr = xa_air_rt_parse_routine_hdr(form)
    sigs = xa_sb_put(nth(0, hdr), nth(2, hdr), xa_air_rt_default_sigs())
    return xa_air_rt_lower_routine_sigs(form, target, sigs)

# Partitions module forms into parsed static (data ...) records and raw (routine ...) forms.
def xa_air_rt_split_mod_items(forms, data_rev, rforms_rev):
    if (forms is None):
        return cons(reverse(data_rev), reverse(rforms_rev))
    else:
        f = head(forms)
        if (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "data")):
            dr = xa_air_parse_data(f)
            if al_truthy(xa_air_err_p(dr)):
                raise RuntimeError(tail(dr))
            else:
                return xa_air_rt_split_mod_items(tail(forms), cons(tail(dr), data_rev), rforms_rev)
        elif (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "routine")):
            return xa_air_rt_split_mod_items(tail(forms), data_rev, cons(f, rforms_rev))
        else:
            raise RuntimeError("xa-air-rt: unknown module form")

# Tail-recursively lowers a list of Alien-S v2 routine forms into AIR-L functions.
def xa_air_rt_lower_routines_seq(rforms, target, sigs, acc):
    if (rforms is None):
        return reverse(acc)
    else:
        fn = xa_air_rt_lower_routine_sigs(head(rforms), target, sigs)
        return xa_air_rt_lower_routines_seq(tail(rforms), target, sigs, cons(fn, acc))

# Lowers a list of Alien-S v2 routines under shared module signatures.
def xa_air_rt_lower_routines(rforms, target, sigs):
    return xa_air_rt_lower_routines_seq(rforms, target, sigs, None)

# Splits and lowers a module's static data and routines into a (data . funcs) pair.
def xa_air_rt_lower_mod_items(forms, target, sigs, data_rev, fns_rev):
    dr = xa_air_rt_split_mod_items(forms, data_rev, None)
    data = head(dr)
    fns = xa_air_rt_lower_routines(tail(dr), target, sigs)
    return cons(data, (fns if (fns_rev is None) else xa_append_fast(reverse(fns_rev), fns)))

# Lowers an Alien-S v2 module into a privileged AIR-L module, optionally running fixed-point effect inference.
def xa_air_rt_lower_mod_opts(name, forms, target, fix_eff_p):
    mn = xa_air_rt_lbl_str(name)
    sigs = xa_air_rt_scan_mod_sigs(forms, xa_air_rt_default_sigs())
    df = xa_air_rt_lower_mod_items(forms, target, sigs, None, None)
    fns = (xa_air_l_fix_effects_opts(tail(df), True) if al_truthy(fix_eff_p) else tail(df))
    return xa_air_mk_mod(mn, head(df), fns, ["privileged"])

# Public entry lowering an Alien-S v2 module with full effect inference enabled.
def xa_air_rt_lower_mod(name, forms, target):
    return xa_air_rt_lower_mod_opts(name, forms, target, True)

# Extracts the string name of a raw (routine ...) form, or nil for non-routine forms.
def xa_air_rt_routine_name(f):
    if (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "routine") and pairp(tail(f))):
        return xa_air_rt_lbl_str(nth(1, f))
    else:
        return None

# Indexes an override routine list by routine name so later waves replace M4a core stubs in place.
def xa_air_rt_build_ov_map(xs, m):
    if (xs is None):
        return m
    else:
        f = head(xs)
        nm = xa_air_rt_routine_name(f)
        if stringp(nm):
            return xa_air_rt_build_ov_map(tail(xs), xa_sb_put(nm, f, m))
        else:
            return xa_air_rt_build_ov_map(tail(xs), m)

# Replaces matching base routines with their override definitions while preserving base declaration order.
def xa_air_rt_merge_base_loop(base, ov_map, seen, acc):
    if (base is None):
        return cons(seen, acc)
    else:
        f = head(base)
        nm = xa_air_rt_routine_name(f)
        h = (xa_sb_get(nm, ov_map) if stringp(nm) else None)
        if (not (h is None)):
            return xa_air_rt_merge_base_loop(tail(base), ov_map, xa_sb_put(nm, True, seen), cons(tail(h), acc))
        else:
            return xa_air_rt_merge_base_loop(tail(base), ov_map, seen, cons(f, acc))

# Appends newly introduced override routines that did not replace an existing base routine.
def xa_air_rt_merge_ov_loop(ovs, ov_map, seen, acc):
    if (ovs is None):
        return reverse(acc)
    else:
        f = head(ovs)
        nm = xa_air_rt_routine_name(f)
        if (not stringp(nm)):
            return xa_air_rt_merge_ov_loop(tail(ovs), ov_map, seen, cons(f, acc))
        elif (not (xa_sb_get(nm, seen) is None)):
            return xa_air_rt_merge_ov_loop(tail(ovs), ov_map, seen, acc)
        else:
            h = xa_sb_get(nm, ov_map)
            return xa_air_rt_merge_ov_loop(tail(ovs), ov_map, xa_sb_put(nm, True, seen), cons((f if (h is None) else tail(h)), acc))

# Merges two routine lists by name so later runtime waves cleanly override earlier core stubs.
def xa_air_rt_merge_routines(base_routines, override_routines):
    if (override_routines is None):
        return base_routines
    else:
        ov_map = xa_air_rt_build_ov_map(override_routines, {})
        r0 = xa_air_rt_merge_base_loop(base_routines, ov_map, {}, None)
        return xa_air_rt_merge_ov_loop(override_routines, ov_map, head(r0), tail(r0))

# Merges raw routine layers, keeping the pairwise semantics for an explicitly supplied base list.
def xa_air_rt_merge_routine_groups(routine_lists, acc):
    if (routine_lists is None):
        return acc
    elif (acc is None):
        return xa_air_rt_merge_routine_groups_indexed(routine_lists)
    else:
        return xa_air_rt_merge_routine_groups(tail(routine_lists), xa_air_rt_merge_routines(acc, head(routine_lists)))

# Flattens nested lists of static (data ...) forms from all runtime waves into a single list.
def xa_air_rt_flatten_data(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        if (x is None):
            return xa_air_rt_flatten_data(tail(xs), acc)
        elif (pairp(x) and al_equal(xa_air_rt_kw_str(head(x)), "data")):
            return xa_air_rt_flatten_data(tail(xs), cons(x, acc))
        elif pairp(x):
            return xa_air_rt_flatten_data(tail(xs), xa_rev_prepend(x, acc))
        else:
            raise RuntimeError("xa-air-rt: invalid data-list item")

# Flattens wave data, merges layered routine groups by name, and lowers them as one privileged AIR-L module.
def xa_air_rt_lower_mod_groups(mod_name, target, data_list, routine_lists):
    dlist = xa_air_rt_flatten_data(data_list, None)
    routines = xa_air_rt_merge_routine_groups(routine_lists, None)
    forms = xa_append_fast(dlist, routines)
    return xa_air_rt_lower_mod(mod_name, forms, target)

# Returns M4a core portable runtime static (data ...) forms: formatting tokens, type names, and error messages.
def xa_air_rt_core_data():
    return [
        [sym("data"), "rt_d_err_pfx", "string", "LispError: "],
        [sym("data"), "rt_d_bt_hdr", "string", "Backtrace:\n"],
        [sym("data"), "rt_d_bt_at", "string", "  at "],
        [sym("data"), "rt_d_nl", "string", "\n"],
        [sym("data"), "rt_d_sp", "string", " "],
        [sym("data"), "rt_d_dot", "string", " . "],
        [sym("data"), "rt_d_lparen", "string", "("],
        [sym("data"), "rt_d_rparen", "string", ")"],
        [sym("data"), "rt_d_vec_open", "string", "#("],
        [sym("data"), "rt_d_nil", "string", "nil"],
        [sym("data"), "rt_d_t", "string", "t"],
        [sym("data"), "rt_d_empty", "string", ""],
        [sym("data"), "rt_d_quote", "string", "\""],
        [sym("data"), "rt_d_esc_q", "string", "\\\""],
        [sym("data"), "rt_d_esc_bs", "string", "\\\\"],
        [sym("data"), "rt_d_clo_str", "string", "#<fn>"],
        [sym("data"), "rt_d_f64_str", "string", "#<f64>"],
        [sym("data"), "rt_d_big_str", "string", "#<bigint>"],
        [sym("data"), "rt_d_obj_str", "string", "#<obj>"],
        [sym("data"), "rt_d_msg_pair", "string", "Expected pair\n"],
        [sym("data"), "rt_d_msg_not_num", "string", "Expected integer\n"],
        [sym("data"), "rt_d_msg_not_str", "string", "Expected string\n"],
        [sym("data"), "rt_d_msg_not_vec", "string", "Expected vector\n"],
        [sym("data"), "rt_d_msg_div_zero", "string", "Division by zero\n"],
        [sym("data"), "rt_d_msg_oob", "string", "Index out of bounds\n"],
        [sym("data"), "rt_d_msg_str_big", "string", "String length limit exceeded (limit 67108864 bytes)\n"],
        [sym("data"), "rt_d_msg_arity", "string", "Arity mismatch\n"],
        [sym("data"), "rt_d_msg_notfn", "string", "Not callable\n"],
        [
            sym("data"),
            "rt_d_msg_gc_oom",
            "string",
            "Out of memory: heap size limit exceeded or cannot map more heap\n"
        ],
        [sym("data"), "rt_d_msg_stk_ovf", "string", "Stack overflow\n"],
        [sym("data"), "rt_d_msg_append_arg", "string", "append expects lists, got "],
        [sym("data"), "rt_d_type_nil", "string", "nil"],
        [sym("data"), "rt_d_type_int", "string", "integer"],
        [sym("data"), "rt_d_type_pair", "string", "pair"],
        [sym("data"), "rt_d_type_str", "string", "string"],
        [sym("data"), "rt_d_type_sym", "string", "symbol"],
        [sym("data"), "rt_d_type_fn", "string", "function"],
        [sym("data"), "rt_d_type_obj", "string", "object"],
        [sym("data"), "rt_d_type_vec", "string", "vec"],
        [sym("data"), "rt_d_type_f32v", "string", "f32-vec"],
        [sym("data"), "rt_d_type_i64v", "string", "i64-vec"],
        [sym("data"), "rt_d_type_map", "string", "map"],
        [sym("data"), "rt_d_type_i32v", "string", "i32-vec"],
        [sym("data"), "rt_d_type_slice", "string", "slice"],
        [sym("data"), "rt_d_type_strbuf", "string", "strbuf"],
        [sym("data"), "rt_d_type_f64", "string", "f64"],
        [sym("data"), "rt_d_type_u8v", "string", "u8-vec"],
        [sym("data"), "rt_d_type_f64v", "string", "f64-vec"],
        [sym("data"), "rt_d_type_pid", "string", "pid"],
        [sym("data"), "rt_d_type_struct", "string", "struct"],
        [sym("data"), "rt_d_msg_user", "string", "Runtime error"],
        [sym("data"), "rt_d_msg_error", "string", "error"],
        [sym("data"), "rt_d_msg_type", "string", "Runtime type error\n"],
        [
            sym("data"),
            "rt_d_msg_i64raw_ovf",
            "string",
            "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\n"
        ],
        [
            sym("data"),
            "rt_d_msg_i64ovf",
            "string",
            "i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\n"
        ],
        [sym("data"), "rt_d_msg_i64ty_pair", "string", "Type error: expected i64, got pair\n"],
        [sym("data"), "rt_d_msg_i64ty_str", "string", "Type error: expected i64, got string\n"],
        [sym("data"), "rt_d_msg_i64ty_sym", "string", "Type error: expected i64, got symbol\n"],
        [sym("data"), "rt_d_msg_i64ty_fn", "string", "Type error: expected i64, got function\n"],
        [sym("data"), "rt_d_msg_i64ty_vec", "string", "Type error: expected i64, got vec\n"],
        [sym("data"), "rt_d_msg_i64ty_f32v", "string", "Type error: expected i64, got f32-vec\n"],
        [sym("data"), "rt_d_msg_i64ty_i64v", "string", "Type error: expected i64, got i64-vec\n"],
        [sym("data"), "rt_d_msg_i64ty_map", "string", "Type error: expected i64, got map\n"],
        [sym("data"), "rt_d_msg_i64ty_i32v", "string", "Type error: expected i64, got i32-vec\n"],
        [sym("data"), "rt_d_msg_i64ty_slice", "string", "Type error: expected i64, got slice\n"],
        [sym("data"), "rt_d_msg_i64ty_f64", "string", "Type error: expected i64, got f64\n"],
        [sym("data"), "rt_d_msg_i64ty_u8v", "string", "Type error: expected i64, got u8-vec\n"],
        [sym("data"), "rt_d_msg_i64ty_f64v", "string", "Type error: expected i64, got f64-vec\n"],
        [sym("data"), "rt_d_msg_i64ty_pid", "string", "Type error: expected i64, got pid\n"],
        [sym("data"), "rt_d_msg_i64ty_struct", "string", "Type error: expected i64, got struct\n"],
        [sym("data"), "rt_d_msg_i64ty_obj", "string", "Type error: expected i64, got object\n"],
        [sym("data"), "rt_d_msg_i64ty_nil", "string", "Type error: expected i64, got nil\n"],
        [sym("data"), "rt_d_msg_i64ty_int", "string", "Type error: expected i64, got integer\n"],
        [sym("data"), "rt_d_ar_pfx", "string", "Arity mismatch: "],
        [sym("data"), "rt_d_ar_expects", "string", " expects "],
        [sym("data"), "rt_d_ar_arg", "string", " argument"],
        [sym("data"), "rt_d_ar_s", "string", "s"],
        [sym("data"), "rt_d_ar_got", "string", ", got "],
        [sym("data"), "rt_d_msg_sb_cap", "string", "Capability violation"],
        [sym("data"), "rt_d_msg_fuel", "string", "Sandbox fuel exhausted"],
        [sym("data"), "rt_d_msg_catch_depth", "string", "Catch-return nesting depth exceeded"],
        [sym("data"), "rt_d_efs_sapp", "string", "string-append expects strings, got "],
        [sym("data"), "rt_d_ef_len", "string", "len expects str, vec, map, slice, or list, got "],
        [sym("data"), "rt_d_ef_at", "string", "at expects str, list, vec, typed vec, or slice, got "],
        [sym("data"), "rt_d_ef_put", "string", "put expects vec, typed vec, f64-vec, or map, got "],
        [sym("data"), "rt_d_ef_int", "string", "int expects integer, str, or f64, got "],
        [sym("data"), "rt_d_ef_sym", "string", "sym expects str, sym, or slice, got "],
        [sym("data"), "rt_d_ef_vref", "string", "vec-ref expects vec, got "],
        [sym("data"), "rt_d_ef_vset", "string", "vec-set expects vec, got "],
        [sym("data"), "rt_d_ef_f64", "string", "expected an f64 value, got "],
        [sym("data"), "rt_d_ef_f64v", "string", "f64-vec operation expects an f64-vec, got "],
        [sym("data"), "rt_d_ef_f32v", "string", "f32-vec operation expects an f32-vec, got "],
        [sym("data"), "rt_d_ef_i32v", "string", "i32-vec operation expects an i32-vec, got "],
        [sym("data"), "rt_d_ef_u8v", "string", "u8-vec operation expects a u8-vec, got "],
        [sym("data"), "rt_d_ef_i64v", "string", "i64-vec operation expects an i64-vec, got "],
        [sym("data"), "rt_d_ef_aplist", "string", "apply expects a proper list as its last argument, got "],
        [sym("data"), "rt_d_ef_vsz1", "string", "Vector size out of range (valid sizes are 0 to "],
        [sym("data"), "rt_d_ef_vsz2", "string", " elements)\n"],
        [sym("data"), "rt_d_prof_hdr", "string", "PROFILE_TOP:\n"],
        [sym("data"), "rt_d_prof_at", "string", "  at "],
        [sym("data"), "rt_d_prof_calls", "string", " calls="],
        [sym("data"), "rt_d_prof_cyc", "string", " cycles="],
        [sym("data"), "rt_d_profj_hdr", "string", "{\"profile\":["],
        [sym("data"), "rt_d_profj_fn", "string", "{\"fn\":\""],
        [sym("data"), "rt_d_profj_calls", "string", "\",\"calls\":"],
        [sym("data"), "rt_d_profj_cyc", "string", ",\"cycles\":"],
        [sym("data"), "rt_d_profj_rbrace", "string", "}"],
        [sym("data"), "rt_d_profj_comma", "string", ","],
        [sym("data"), "rt_d_profj_end", "string", "]}\n"],
        [sym("data"), "rt_d_profj_esc_q", "string", "\\\""],
        [sym("data"), "rt_d_profj_esc_bs", "string", "\\\\"],
        [sym("data"), "rt_d_profj_ufffd", "string", "\\ufffd"],
        [sym("data"), "rt_d_env_profjson", "string", "ALIEN_PROFILE_JSON="],
        [sym("data"), "rt_d_env_gcstats", "string", "ALIEN_GC_STATS="]
    ]

# Returns M4a core low-level write helpers, fatal/type/arity/OOB error traps, and stub GC/arena/i64 helpers.
def xa_air_rt_core_io_err_routines():
    return [
        [
            sym("routine"),
            "rt_write_all",
            [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("off"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("off"), sym("n")],
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sys"),
                                    sym("write"),
                                    sym("fd"),
                                    [sym("+"), sym("buf"), sym("off")],
                                    [sym("-"), sym("n"), sym("off")]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("rc"), -4],
                            [sym("continue")],
                            [
                                sym("if"),
                                [sym("<="), sym("rc"), 0],
                                [sym("break")],
                                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_write_cstr",
            [[sym("fd"), sym("i64")], [sym("s"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                    [sym("buf"), sym("i64"), [sym("+"), sym("obj"), 16]]
                ],
                [sym("call-void"), "rt_write_all", sym("fd"), sym("buf"), sym("slen")]
            ]
        ],
        [
            sym("routine"),
            "rt_write_raw_cstr",
            [[sym("fd"), sym("i64")], [sym("p"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("n"), sym("i64"), 0]],
                [
                    sym("while"),
                    [
                        sym("!="),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], sym("n")]],
                        0
                    ],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                ],
                [sym("call-void"), "rt_write_all", sym("fd"), sym("p"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_bt_scan_tbl",
            [
                [sym("ret_addr"), sym("i64")],
                [sym("tbl"), sym("i64")],
                [sym("end_addr"), sym("i64")],
                [sym("best"), sym("ptr")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("tbl"), 0], [sym("u>="), sym("ret_addr"), sym("end_addr")]],
                [sym("ret")]
            ],
            [
                sym("let"),
                [
                    [sym("best_start"), sym("i64"), [sym("load"), sym("i64"), sym("best"), 0]],
                    [sym("best_name"), sym("i64"), [sym("load"), sym("i64"), sym("best"), 8]],
                    [sym("cur"), sym("i64"), sym("tbl")]
                ],
                [
                    sym("while"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], 0],
                    [
                        sym("let"),
                        [
                            [sym("name"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("clo"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("clo"), 0],
                            [
                                sym("let"),
                                [[sym("fn_start"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("clo")], 8]]],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("u<"), sym("fn_start"), sym("ret_addr")],
                                        [sym("u>"), sym("fn_start"), sym("best_start")]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("best_start"), sym("fn_start")],
                                        [sym("set!"), sym("best_name"), sym("name")]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("bar_va"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]]],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("bar_va"), 0],
                                        [sym("u<"), sym("bar_va"), sym("ret_addr")],
                                        [sym("u>"), sym("bar_va"), sym("best_start")]
                                    ],
                                    [sym("progn"), [sym("set!"), sym("best_start"), sym("bar_va")], [sym("set!"), sym("best_name"), 0]]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 24]]
                ],
                [sym("store"), sym("i64"), sym("best"), 0, sym("best_start")],
                [sym("store"), sym("i64"), sym("best"), 8, sym("best_name")]
            ]
        ],
        [
            sym("routine"),
            "rt_bt_scan_any",
            [
                [sym("ret_addr"), sym("i64")],
                [sym("tbl"), sym("i64")],
                [sym("end_addr"), sym("i64")],
                [sym("best"), sym("ptr")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("tbl"), 0], [sym("u>="), sym("ret_addr"), sym("end_addr")]],
                [sym("ret")]
            ],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), sym("tbl")]],
                [
                    sym("while"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], 0],
                    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 24]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8], 1112817986],
                    [
                        sym("tailcall"),
                        "rt_bt_scan_tbl",
                        sym("ret_addr"),
                        [sym("+"), sym("cur"), 24],
                        sym("end_addr"),
                        sym("best")
                    ],
                    [sym("tailcall"), "rt_bt_scan_tbl", sym("ret_addr"), sym("tbl"), sym("end_addr"), sym("best")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_print_backtrace",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("fp"), sym("i64"), [sym("fp-get")]],
                    [sym("depth"), sym("i64"), 0],
                    [sym("printed"), sym("i64"), 0],
                    [sym("steps"), sym("i64"), 0],
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("aot_exp"), sym("i64"), [sym("sym-addr"), "xa_exports_table"]],
                    [sym("aot_end"), sym("i64"), [sym("sym-addr"), "xa_init_program"]],
                    [sym("best"), sym("ptr"), [sym("alloca"), 16]]
                ],
                [
                    sym("while"),
                    [
                        sym("and"),
                        [sym("u>="), sym("fp"), 4096],
                        [sym("=="), [sym("and"), sym("fp"), 7], 0],
                        [sym("<"), sym("depth"), 24],
                        [sym("<"), sym("steps"), 4096]
                    ],
                    [
                        sym("let"),
                        [[sym("ret_addr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 8]]],
                        [sym("store"), sym("i64"), sym("best"), 0, 0],
                        [sym("store"), sym("i64"), sym("best"), 8, 0],
                        [sym("call-void"), "rt_bt_scan_any", sym("ret_addr"), sym("aot_exp"), sym("aot_end"), sym("best")],
                        [
                            sym("if"),
                            [sym("!="), sym("tc"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("jit_exp"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0]
                                    ],
                                    [
                                        sym("jit_end"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("jit_exp"), 0],
                                    [sym("call-void"), "rt_bt_scan_any", sym("ret_addr"), sym("jit_exp"), sym("jit_end"), sym("best")]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("name"), sym("i64"), [sym("load"), sym("i64"), sym("best"), 8]]],
                            [
                                sym("if"),
                                [sym("!="), sym("name"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("printed"), 0],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("printed"), 1],
                                            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_bt_hdr"]]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_bt_at"]],
                                    [sym("call-void"), "rt_write_raw_cstr", 2, sym("name")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]],
                                    [sym("set!"), sym("depth"), [sym("+"), sym("depth"), 1]]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("prev_fp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("u<="), sym("prev_fp"), sym("fp")],
                                    [sym("u>"), [sym("-"), sym("prev_fp"), sym("fp")], 16777216],
                                    [sym("!="), [sym("and"), sym("prev_fp"), 7], 0]
                                ],
                                [sym("break")]
                            ],
                            [sym("set!"), sym("fp"), sym("prev_fp")],
                            [sym("set!"), sym("steps"), [sym("+"), sym("steps"), 1]]
                        ]
                    ]
                ],
                [sym("ret"), sym("printed")]
            ]
        ],
        [
            sym("routine"),
            "rt_fatal_nl",
            [[sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("msg")], 2]],
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("n"), 0],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("obj")], [sym("+"), 15, sym("n")]]
                            ],
                            10
                        ],
                        [sym("ret")]
                    ]
                ],
                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]]
            ]
        ],
        [
            sym("routine"),
            "rt_fatal_str",
            [[sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_err_pfx"]],
            [sym("call-void"), "rt_write_cstr", 2, sym("msg")],
            [sym("call-void"), "rt_fatal_nl", sym("msg")],
            [sym("call-void"), "rt_print_backtrace"],
            [sym("sys-void"), sym("exit_group"), 1],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_type_name",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("word"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("tag"), sym("i64"), [sym("and"), sym("word"), 7]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tag"), 0], [sym("=="), sym("tag"), 6]],
                    [sym("ret"), [sym("data"), "rt_d_type_int"]]
                ],
                [sym("if"), [sym("=="), sym("tag"), 1], [sym("ret"), [sym("data"), "rt_d_type_pair"]]],
                [sym("if"), [sym("=="), sym("tag"), 2], [sym("ret"), [sym("data"), "rt_d_type_str"]]],
                [sym("if"), [sym("=="), sym("tag"), 3], [sym("ret"), [sym("data"), "rt_d_type_sym"]]],
                [sym("if"), [sym("=="), sym("tag"), 4], [sym("ret"), [sym("data"), "rt_d_type_fn"]]],
                [
                    sym("if"),
                    [sym("=="), sym("tag"), 5],
                    [
                        sym("let"),
                        [
                            [
                                sym("kind"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("word"), 5]], 0], 248]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("kind"), 104], [sym("ret"), [sym("data"), "rt_d_type_vec"]]],
                        [sym("if"), [sym("=="), sym("kind"), 88], [sym("ret"), [sym("data"), "rt_d_type_f32v"]]],
                        [sym("if"), [sym("=="), sym("kind"), 136], [sym("ret"), [sym("data"), "rt_d_type_i64v"]]],
                        [sym("if"), [sym("=="), sym("kind"), 168], [sym("ret"), [sym("data"), "rt_d_type_map"]]],
                        [sym("if"), [sym("=="), sym("kind"), 184], [sym("ret"), [sym("data"), "rt_d_type_i32v"]]],
                        [sym("if"), [sym("=="), sym("kind"), 200], [sym("ret"), [sym("data"), "rt_d_type_slice"]]],
                        [sym("if"), [sym("=="), sym("kind"), 208], [sym("ret"), [sym("data"), "rt_d_type_strbuf"]]],
                        [sym("if"), [sym("=="), sym("kind"), 216], [sym("ret"), [sym("data"), "rt_d_type_f64"]]],
                        [sym("if"), [sym("=="), sym("kind"), 248], [sym("ret"), [sym("data"), "rt_d_type_u8v"]]],
                        [sym("if"), [sym("=="), sym("kind"), 56], [sym("ret"), [sym("data"), "rt_d_type_f64v"]]],
                        [sym("if"), [sym("=="), sym("kind"), 72], [sym("ret"), [sym("data"), "rt_d_type_pid"]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("kind"), 120], [sym("=="), sym("kind"), 152]],
                            [sym("ret"), [sym("data"), "rt_d_type_struct"]]
                        ],
                        [sym("ret"), [sym("data"), "rt_d_type_obj"]]
                    ]
                ],
                [sym("ret"), [sym("data"), "rt_d_type_nil"]]
            ]
        ],
        [
            sym("routine"),
            "rt_err_pair",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_pair"]]
        ],
        [
            sym("routine"),
            "rt_err_pair_val",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_err_pair"],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_err_not_num",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_not_num"]]
        ],
        [
            sym("routine"),
            "rt_err_not_str",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_not_str"]]
        ],
        [
            sym("routine"),
            "rt_err_not_vec",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_not_vec"]]
        ],
        [
            sym("routine"),
            "rt_div_zero",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_div_zero"]]
        ],
        [
            sym("routine"),
            "rt_prim_oob",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_oob"]]
        ],
        [
            sym("routine"),
            "rt_prim_oob_val",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_prim_oob"],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_err_str_big",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_str_big"]]
        ],
        [
            sym("routine"),
            "rt_err_str_big_val",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_err_str_big"],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_err_arity",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_arity"]]
        ],
        [
            sym("routine"),
            "rt_err_notfn",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_notfn"]]
        ],
        [
            sym("routine"),
            "rt_gc_oom",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_gc_oom"]]
        ],
        [
            sym("routine"),
            "rt_sb_stack_err",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_stk_ovf"]]
        ],
        [
            sym("routine"),
            "rt_err_user",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_user"]]
        ],
        [
            sym("routine"),
            "rt_err_type",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_type"]]
        ],
        [
            sym("routine"),
            "rt_err_type_val",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_err_type"],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_err_not_str_val",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_err_not_str"],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_err_not_num_val",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_err_not_num"],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_err_i64raw_ovf",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_i64raw_ovf"]]
        ],
        [
            sym("routine"),
            "rt_err_i64_msg",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]],
                [sym("if"), [sym("=="), sym("tg"), 6], [sym("ret"), [sym("data"), "rt_d_msg_i64ovf"]]],
                [sym("if"), [sym("=="), sym("tg"), 0], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_int"]]],
                [sym("if"), [sym("=="), sym("tg"), 1], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_pair"]]],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_str"]]],
                [sym("if"), [sym("=="), sym("tg"), 3], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_sym"]]],
                [sym("if"), [sym("=="), sym("tg"), 4], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_fn"]]],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let"),
                        [
                            [
                                sym("sub"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("sub"), 104], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_vec"]]],
                        [sym("if"), [sym("=="), sym("sub"), 88], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f32v"]]],
                        [sym("if"), [sym("=="), sym("sub"), 136], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_i64v"]]],
                        [sym("if"), [sym("=="), sym("sub"), 168], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_map"]]],
                        [sym("if"), [sym("=="), sym("sub"), 184], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_i32v"]]],
                        [sym("if"), [sym("=="), sym("sub"), 200], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_slice"]]],
                        [sym("if"), [sym("=="), sym("sub"), 216], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f64"]]],
                        [sym("if"), [sym("=="), sym("sub"), 248], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_u8v"]]],
                        [sym("if"), [sym("=="), sym("sub"), 56], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f64v"]]],
                        [sym("if"), [sym("=="), sym("sub"), 72], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_pid"]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
                            [sym("ret"), [sym("data"), "rt_d_msg_i64ty_struct"]]
                        ],
                        [sym("ret"), [sym("data"), "rt_d_msg_i64ty_obj"]]
                    ]
                ],
                [sym("ret"), [sym("data"), "rt_d_msg_i64ty_nil"]]
            ]
        ],
        [
            sym("routine"),
            "rt_err_i64_val",
            [[sym("w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("call"), "rt_err_i64_msg", sym("w")]]
        ],
        [
            sym("routine"),
            "rt_sb_cap_err",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_sb_cap"]]
        ],
        [
            sym("routine"),
            "rt_sandbox_fuel_err",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_fuel"]]
        ],
        [
            sym("routine"),
            "rt_sb_charge",
            [[sym("cost"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0], 2],
                    [
                        sym("let"),
                        [
                            [
                                sym("cur"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("cur"), sym("cost")],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0, -1],
                                [sym("call-void"), "rt_sandbox_fuel_err"],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 328]],
                            0,
                            [sym("-"), sym("cur"), sym("cost")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_err_catch_depth",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_catch_depth"]]
        ],
        [
            sym("routine"),
            "rt_rem_slot",
            [[sym("slot_addr"), sym("i64")], [sym("vw"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_arena_unwind_to",
            [[sym("fp"), sym("i64")], [sym("cb"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_val_to_i64",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0]]
                ],
                [sym("ret"), [sym("sar"), sym("w"), 3]]
            ]
        ],
        [
            sym("routine"),
            "rt_val_to_raw_i64",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_val_to_i64", sym("x")]
        ],
        [
            sym("routine"),
            "rt_i64_to_val",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("s"), sym("i64"), [sym("shl"), sym("x"), 3]]],
                [
                    sym("if"),
                    [sym("!="), [sym("sar"), sym("s"), 3], sym("x")],
                    [sym("progn"), [sym("call-void"), "rt_err_i64raw_ovf"], [sym("ret"), [None]]]
                ],
                [sym("ret"), [sym("i64->val"), sym("s")]]
            ]
        ],
        [
            sym("routine"),
            "rt_err_expects",
            [[sym("pfx"), sym("val")], [sym("w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noreturn")],
            [
                sym("let*"),
                [
                    [sym("ty"), sym("val"), [sym("call"), "rt_type_name", [sym("i64->val"), sym("w")]]],
                    [sym("m1"), sym("val"), [sym("call"), "rt_str_append2", sym("pfx"), sym("ty")]],
                    [sym("m2"), sym("val"), [sym("call"), "rt_str_append2", sym("m1"), [sym("data"), "rt_d_nl"]]]
                ],
                [sym("tailcall"), "rt_fatal_str", sym("m2")]
            ]
        ],
        [
            sym("routine"),
            "rt_clo_name_in_table",
            [[sym("w"), sym("i64")], [sym("tbl"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), sym("tbl")]],
                [sym("if"), [sym("=="), sym("cur"), 0], [sym("ret"), 0]],
                [
                    sym("while"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8], 4], sym("w")],
                        [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]
                    ],
                    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 24]]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_clo_name",
            [[sym("clo"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("clo")]],
                    [
                        sym("name"),
                        sym("i64"),
                        [sym("call"), "rt_clo_name_in_table", sym("w"), [sym("sym-addr"), "xa_exports_table"]]
                    ],
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("name"), 0], [sym("!="), sym("tc"), 0]],
                    [
                        sym("progn"),
                        [
                            sym("set!"),
                            sym("name"),
                            [
                                sym("call"),
                                "rt_clo_name_in_table",
                                sym("w"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("node"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("and"), [sym("=="), sym("name"), 0], [sym("!="), sym("node"), 0]],
                                [
                                    sym("set!"),
                                    sym("name"),
                                    [
                                        sym("call"),
                                        "rt_clo_name_in_table",
                                        sym("w"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554376]], 0]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("node"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424]], 0]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("nm"), sym("val"), [sym("data"), "rt_d_type_fn"]]],
                    [
                        sym("if"),
                        [sym("!="), sym("name"), 0],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [
                                    sym("!="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name")], sym("n")]],
                                    0
                                ],
                                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("n"), 0],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("nm"), [sym("call"), "rt_str_alloc", sym("n")]],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2], 16]],
                                        [sym("i64->ptr"), sym("name")],
                                        sym("n")
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), sym("nm")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_err_arity_clo",
            [[sym("clo"), sym("val")], [sym("got"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noreturn")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("clo")]],
                    [sym("ar"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), 12]], 0]]
                ],
                [
                    sym("let"),
                    [[sym("nm"), sym("val"), [sym("call"), "rt_clo_name", sym("clo")]]],
                    [
                        sym("let*"),
                        [
                            [sym("m1"), sym("val"), [sym("call"), "rt_str_append2", [sym("data"), "rt_d_ar_pfx"], sym("nm")]],
                            [
                                sym("m2"),
                                sym("val"),
                                [sym("call"), "rt_str_append2", sym("m1"), [sym("data"), "rt_d_ar_expects"]]
                            ],
                            [
                                sym("m3"),
                                sym("val"),
                                [
                                    sym("call"),
                                    "rt_str_append2",
                                    sym("m2"),
                                    [sym("call"), "rt_b_number_to_string", [sym("fix-word"), [sym("shl"), sym("ar"), 3]]]
                                ]
                            ],
                            [sym("m4"), sym("val"), [sym("call"), "rt_str_append2", sym("m3"), [sym("data"), "rt_d_ar_arg"]]],
                            [
                                sym("m5"),
                                sym("val"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("ar"), 1],
                                    sym("m4"),
                                    [sym("call"), "rt_str_append2", sym("m4"), [sym("data"), "rt_d_ar_s"]]
                                ]
                            ],
                            [sym("m6"), sym("val"), [sym("call"), "rt_str_append2", sym("m5"), [sym("data"), "rt_d_ar_got"]]],
                            [
                                sym("m7"),
                                sym("val"),
                                [
                                    sym("call"),
                                    "rt_str_append2",
                                    sym("m6"),
                                    [sym("call"), "rt_b_number_to_string", [sym("fix-word"), [sym("shl"), sym("got"), 3]]]
                                ]
                            ],
                            [sym("m8"), sym("val"), [sym("call"), "rt_str_append2", sym("m7"), [sym("data"), "rt_d_nl"]]]
                        ],
                        [sym("tailcall"), "rt_fatal_str", sym("m8")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_err_len_type",
            [[sym("x"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noreturn")],
            [sym("tailcall"), "rt_err_expects", [sym("data"), "rt_d_ef_len"], [sym("val->i64"), sym("x")]]
        ]
    ]

# Returns M4a core noguard copying-GC routines (rt_alloc, rt_alloc_slow, copy, scan, sweep, run, grow_for).
def xa_air_rt_core_gc_routines():
    return [
        [
            sym("routine"),
            "rt_alloc",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), [sym("-"), sym("nbytes"), 1], 536870911],
                [sym("tailcall"), "rt_alloc_slow", sym("nbytes")]
            ],
            [
                sym("let*"),
                [
                    [sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("nbytes"), 7], -8]],
                    [sym("cur"), sym("i64"), [sym("hp-get")]],
                    [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), sym("sz")]]
                ],
                [
                    sym("if"),
                    [sym("u<="), sym("nxt"), [sym("hl-get")]],
                    [sym("progn"), [sym("hp-set"), sym("nxt")], [sym("ret"), sym("cur")]],
                    [sym("tailcall"), "rt_alloc_slow", sym("sz")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_alloc_slow",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), sym("nbytes"), 536870912],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0]]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("sz"),
                        sym("i64"),
                        [sym("if"), [sym("=="), sym("nbytes"), 0], 8, [sym("and"), [sym("+"), sym("nbytes"), 7], -8]]
                    ],
                    [sym("p"), sym("i64"), [sym("hp-get")]],
                    [sym("np"), sym("i64"), [sym("+"), sym("p"), sym("sz")]]
                ],
                [
                    sym("if"),
                    [
                        sym("not"),
                        [sym("and"), [sym("u>="), sym("np"), sym("p")], [sym("u<="), sym("np"), [sym("hl-get")]]]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_gc_entry"],
                        [sym("set!"), sym("p"), [sym("hp-get")]],
                        [sym("set!"), sym("np"), [sym("+"), sym("p"), sym("sz")]],
                        [
                            sym("if"),
                            [
                                sym("not"),
                                [sym("and"), [sym("u>="), sym("np"), sym("p")], [sym("u<="), sym("np"), [sym("hl-get")]]]
                            ],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_gc_grow_for", sym("sz")],
                                [sym("set!"), sym("p"), [sym("hp-get")]],
                                [sym("set!"), sym("np"), [sym("+"), sym("p"), sym("sz")]],
                                [
                                    sym("if"),
                                    [
                                        sym("not"),
                                        [sym("and"), [sym("u>="), sym("np"), sym("p")], [sym("u<="), sym("np"), [sym("hl-get")]]]
                                    ],
                                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("hp-set"), sym("np")],
                [sym("ret"), sym("p")]
            ]
        ],
        [
            sym("routine"),
            "rt_gc_copy",
            [
                [sym("v"), sym("i64")],
                [sym("from_s"), sym("i64")],
                [sym("from_e"), sym("i64")],
                [sym("to_ptr_slot"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("v"), 7]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("v"), 7]],
                    [sym("ret"), sym("v")]
                ],
                [
                    sym("let"),
                    [[sym("obj"), sym("i64"), [sym("and"), sym("v"), -8]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("u<"), sym("obj"), sym("from_s")], [sym("u>="), sym("obj"), sym("from_e")]],
                        [sym("ret"), sym("v")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                            [sym("ret"), [sym("or"), [sym("-"), sym("hdr"), 1], sym("tg")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]],
                                [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("to_ptr_slot")]],
                                [sym("dst"), sym("i64"), [sym("load"), sym("i64"), sym("tp"), 0]],
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]]
                            ],
                            [sym("store"), sym("i64"), sym("tp"), 0, [sym("+"), sym("dst"), sym("totb")]],
                            [
                                sym("if"),
                                [sym("=="), sym("totb"), 24],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), sym("dp"), 0, sym("hdr")],
                                    [sym("store"), sym("i64"), sym("dp"), 8, [sym("load"), sym("i64"), sym("op"), 8]],
                                    [sym("store"), sym("i64"), sym("dp"), 16, [sym("load"), sym("i64"), sym("op"), 16]]
                                ],
                                [sym("memcpy"), sym("dp"), sym("op"), sym("totb")]
                            ],
                            [sym("store"), sym("i64"), sym("op"), 0, [sym("or"), sym("dst"), 1]],
                            [sym("ret"), [sym("or"), sym("dst"), sym("tg")]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_gc_scan_range",
            [
                [sym("start_i"), sym("i64")],
                [sym("end_i"), sym("i64")],
                [sym("from_s"), sym("i64")],
                [sym("from_e"), sym("i64")],
                [sym("to_ptr_slot"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), sym("start_i")]],
                [
                    sym("while"),
                    [sym("u<"), sym("cur"), sym("end_i")],
                    [
                        sym("let"),
                        [[sym("old_v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), [sym("and"), sym("old_v"), 7], 0], [sym("!="), sym("old_v"), 7]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("new_v"),
                                        sym("i64"),
                                        [sym("call"), "rt_gc_copy", sym("old_v"), sym("from_s"), sym("from_e"), sym("to_ptr_slot")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("new_v"), sym("old_v")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("new_v")]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_gc_scan_obj",
            [
                [sym("p"), sym("i64")],
                [sym("from_s"), sym("i64")],
                [sym("from_e"), sym("i64")],
                [sym("to_ptr_slot"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 0]],
                    [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
                    [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 8],
                    [
                        sym("let"),
                        [
                            [sym("a"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8]],
                            [sym("b"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), [sym("and"), sym("a"), 7], 0], [sym("!="), sym("a"), 7]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("na"),
                                        sym("i64"),
                                        [sym("call"), "rt_gc_copy", sym("a"), sym("from_s"), sym("from_e"), sym("to_ptr_slot")]
                                    ]
                                ],
                                [sym("if"), [sym("!="), sym("na"), sym("a")], [sym("store"), sym("i64"), sym("pp"), 8, sym("na")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), [sym("and"), sym("b"), 7], 0], [sym("!="), sym("b"), 7]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("nb"),
                                        sym("i64"),
                                        [sym("call"), "rt_gc_copy", sym("b"), sym("from_s"), sym("from_e"), sym("to_ptr_slot")]
                                    ]
                                ],
                                [sym("if"), [sym("!="), sym("nb"), sym("b")], [sym("store"), sym("i64"), sym("pp"), 16, sym("nb")]]
                            ]
                        ],
                        [sym("ret"), [sym("+"), sym("p"), 24]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("next"), sym("i64"), [sym("+"), sym("p"), sym("totb")]]],
                    [sym("if"), [sym("=="), sym("sub"), 16], [sym("ret"), sym("next")]],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 104],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8]]],
                            [
                                sym("call-void"),
                                "rt_gc_scan_range",
                                [sym("+"), sym("p"), 16],
                                [sym("+"), sym("p"), [sym("+"), 16, [sym("shl"), sym("n"), 3]]],
                                sym("from_s"),
                                sym("from_e"),
                                sym("to_ptr_slot")
                            ],
                            [sym("ret"), sym("next")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 32],
                        [
                            sym("progn"),
                            [
                                sym("call-void"),
                                "rt_gc_scan_range",
                                [sym("+"), sym("p"), 32],
                                sym("next"),
                                sym("from_s"),
                                sym("from_e"),
                                sym("to_ptr_slot")
                            ],
                            [sym("ret"), sym("next")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("shr"), 38305832, [sym("shr"), sym("sub"), 3]], 1], 0],
                        [
                            sym("call-void"),
                            "rt_gc_scan_range",
                            [sym("+"), sym("p"), 8],
                            [sym("+"), sym("p"), 16],
                            sym("from_s"),
                            sym("from_e"),
                            sym("to_ptr_slot")
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 168],
                            [
                                sym("call-void"),
                                "rt_gc_scan_range",
                                [sym("+"), sym("p"), 16],
                                [sym("+"), sym("p"), 24],
                                sym("from_s"),
                                sym("from_e"),
                                sym("to_ptr_slot")
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("sub"), 232],
                                [
                                    sym("call-void"),
                                    "rt_gc_scan_range",
                                    [sym("+"), sym("p"), 16],
                                    sym("next"),
                                    sym("from_s"),
                                    sym("from_e"),
                                    sym("to_ptr_slot")
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), sym("next")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_gc_sweep_syms",
            [[sym("tc"), sym("i64")], [sym("from_s"), sym("i64")], [sym("from_e"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("prev_addr"), sym("i64"), [sym("+"), sym("tc"), 104]],
                    [sym("cur"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("nxt"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 24]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("u>="), sym("cur"), sym("from_s")], [sym("u<"), sym("cur"), sym("from_e")]],
                            [
                                sym("let"),
                                [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                                    [
                                        sym("let"),
                                        [[sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1]]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev_addr")], 0, sym("moved")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("moved"), 24]], 0, sym("nxt")],
                                        [sym("set!"), sym("prev_addr"), [sym("+"), sym("moved"), 24]]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev_addr")], 0, sym("nxt")]
                                ]
                            ],
                            [sym("set!"), sym("prev_addr"), [sym("+"), sym("cur"), 24]]
                        ],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_gc_run",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("from_s"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("from_e"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("sz0"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                    [
                        sym("sz"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), sym("sz0"), 0],
                            [
                                sym("if"),
                                [sym("u>"), sym("from_e"), sym("from_s")],
                                [sym("-"), sym("from_e"), sym("from_s")],
                                65536
                            ],
                            sym("sz0")
                        ]
                    ],
                    [sym("to_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                    [sym("to_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("to_s"), 0],
                        [sym("u<"), [sym("-"), sym("to_e"), sym("to_s")], sym("sz")]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("to_s"), 0], [sym("u>"), sym("to_e"), sym("to_s")]],
                            [sym("sys-void"), sym("munmap"), sym("to_s"), [sym("-"), sym("to_e"), sym("to_s")]]
                        ],
                        [
                            sym("let"),
                            [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                            ],
                            [sym("set!"), sym("to_s"), sym("m")],
                            [sym("set!"), sym("to_e"), [sym("+"), sym("m"), sym("sz")]]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("to_slot"), sym("i64"), [sym("+"), sym("tc"), 56]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0, sym("to_s")],
                    [
                        sym("if"),
                        [sym("!="), sym("from_s"), 0],
                        [
                            sym("progn"),
                            [
                                sym("let"),
                                [[sym("cur_fp"), sym("i64"), [sym("fp-get")]]],
                                [
                                    sym("while"),
                                    [sym("and"), [sym("!="), sym("cur_fp"), 0], [sym("=="), [sym("and"), sym("cur_fp"), 7], 0]],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("nslots"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur_fp"), 8]], 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym(">"), sym("nslots"), 0], [sym("<"), sym("nslots"), 65536]],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("s_beg"), sym("i64"), [sym("-"), sym("cur_fp"), [sym("*"), [sym("+"), sym("nslots"), 1], 8]]],
                                                    [sym("s_end"), sym("i64"), [sym("-"), sym("cur_fp"), 8]]
                                                ],
                                                [
                                                    sym("call-void"),
                                                    "rt_gc_scan_range",
                                                    sym("s_beg"),
                                                    sym("s_end"),
                                                    sym("from_s"),
                                                    sym("from_e"),
                                                    sym("to_slot")
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("cur_fp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_fp")], 0]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("seg"), sym("i64"), [sym("tc-load"), sym("ffi-saved-fp")]]],
                                [
                                    sym("while"),
                                    [sym("and"), [sym("!="), sym("seg"), 0], [sym("=="), [sym("and"), sym("seg"), 7], 0]],
                                    [
                                        sym("let"),
                                        [[sym("sfp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("seg")], 8]]],
                                        [
                                            sym("while"),
                                            [sym("and"), [sym("!="), sym("sfp"), 0], [sym("=="), [sym("and"), sym("sfp"), 7], 0]],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("nslots"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sfp"), 8]], 0]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym(">"), sym("nslots"), 0], [sym("<"), sym("nslots"), 65536]],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [sym("s_beg"), sym("i64"), [sym("-"), sym("sfp"), [sym("*"), [sym("+"), sym("nslots"), 1], 8]]],
                                                            [sym("s_end"), sym("i64"), [sym("-"), sym("sfp"), 8]]
                                                        ],
                                                        [
                                                            sym("call-void"),
                                                            "rt_gc_scan_range",
                                                            sym("s_beg"),
                                                            sym("s_end"),
                                                            sym("from_s"),
                                                            sym("from_e"),
                                                            sym("to_slot")
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [sym("set!"), sym("sfp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sfp")], 0]]
                                        ]
                                    ],
                                    [sym("set!"), sym("seg"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("seg")], 0]]
                                ]
                            ],
                            [
                                sym("call-void"),
                                "rt_gc_scan_range",
                                [sym("+"), sym("tc"), 232],
                                [sym("+"), sym("tc"), 264],
                                sym("from_s"),
                                sym("from_e"),
                                sym("to_slot")
                            ],
                            [
                                sym("call-void"),
                                "rt_gc_scan_range",
                                [sym("+"), sym("tc"), 65480],
                                [sym("+"), sym("tc"), 65488],
                                sym("from_s"),
                                sym("from_e"),
                                sym("to_slot")
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("jrs"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0]
                                    ],
                                    [
                                        sym("jre"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("jrs"), 0], [sym("u<"), sym("jrs"), sym("jre")]],
                                    [
                                        sym("call-void"),
                                        "rt_gc_scan_range",
                                        sym("jrs"),
                                        sym("jre"),
                                        sym("from_s"),
                                        sym("from_e"),
                                        sym("to_slot")
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("eargc"), sym("i64"), [sym("tc-load"), sym("extra-argc")]]],
                                [
                                    sym("if"),
                                    [sym(">"), sym("eargc"), 0],
                                    [
                                        sym("call-void"),
                                        "rt_gc_scan_range",
                                        [sym("+"), sym("tc"), 512],
                                        [sym("+"), sym("tc"), [sym("+"), 512, [sym("*"), sym("eargc"), 8]]],
                                        sym("from_s"),
                                        sym("from_e"),
                                        sym("to_slot")
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("scan"), sym("i64"), sym("to_s")]],
                                [
                                    sym("while"),
                                    [sym("u<"), sym("scan"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0]],
                                    [
                                        sym("set!"),
                                        sym("scan"),
                                        [sym("call"), "rt_gc_scan_obj", sym("scan"), sym("from_s"), sym("from_e"), sym("to_slot")]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_gc_sweep_syms", sym("tc"), sym("from_s"), sym("from_e")]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("new_hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0]]],
                        [sym("tc-store"), sym("nursery-start"), sym("to_s")],
                        [sym("tc-store"), sym("nursery-end"), sym("to_e")],
                        [sym("tc-store"), sym("nursery-size"), [sym("-"), sym("to_e"), sym("to_s")]],
                        [sym("tc-store"), sym("old-alt-start"), sym("from_s")],
                        [sym("tc-store"), sym("old-alt-end"), sym("from_e")],
                        [sym("tc-store"), sym("gc-minor-cnt"), [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], 1]],
                        [sym("tc-store"), sym("gc-bytes-live"), [sym("-"), sym("new_hp"), sym("to_s")]],
                        [sym("hp-set"), sym("new_hp")],
                        [sym("hl-set"), sym("to_e")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_gc_grow_for",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cur_s"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("cur_e"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                    [
                        sym("live"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("cur_s"), 0], [sym("u>="), sym("cur_hp"), sym("cur_s")]],
                            [sym("-"), sym("cur_hp"), sym("cur_s")],
                            0
                        ]
                    ],
                    [sym("need"), sym("i64"), [sym("+"), sym("live"), sym("nbytes")]],
                    [
                        sym("cur_sz"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("cur_s"), 0], [sym("u>"), sym("cur_e"), sym("cur_s")]],
                            [sym("-"), sym("cur_e"), sym("cur_s")],
                            65536
                        ]
                    ],
                    [sym("new_sz"), sym("i64"), [sym("if"), [sym("u<"), sym("cur_sz"), 65536], 65536, sym("cur_sz")]]
                ],
                [
                    sym("while"),
                    [sym("u<"), sym("new_sz"), sym("need")],
                    [
                        sym("if"),
                        [sym("u>="), sym("new_sz"), 2147483648],
                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                    ],
                    [sym("set!"), sym("new_sz"), [sym("shl"), sym("new_sz"), 1]]
                ],
                [
                    sym("let"),
                    [
                        [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                        [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("alt_s"), 0], [sym("u>"), sym("alt_e"), sym("alt_s")]],
                        [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]],
                            [sym("tc-store"), sym("old-alt-start"), 0],
                            [sym("tc-store"), sym("old-alt-end"), 0]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("new_sz"), 3, 34, -1, 0]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("cur_s"), 0],
                        [
                            sym("progn"),
                            [sym("tc-store"), sym("nursery-start"), sym("m")],
                            [sym("tc-store"), sym("nursery-end"), [sym("+"), sym("m"), sym("new_sz")]],
                            [sym("tc-store"), sym("nursery-size"), sym("new_sz")],
                            [sym("hp-set"), sym("m")],
                            [sym("hl-set"), [sym("+"), sym("m"), sym("new_sz")]]
                        ],
                        [
                            sym("progn"),
                            [sym("tc-store"), sym("old-alt-start"), sym("m")],
                            [sym("tc-store"), sym("old-alt-end"), [sym("+"), sym("m"), sym("new_sz")]],
                            [sym("call-void"), "rt_gc_entry"]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Returns M4a core fixnum/variadic arithmetic, bitwise fx* ops, comparisons, eq, and type predicate routines.
def xa_air_rt_core_num_routines():
    return [
        [
            sym("routine"),
            "rt_add2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [sym("ret"), [sym("i64->val"), [sym("+"), sym("wa"), sym("wb")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_sub2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [sym("ret"), [sym("i64->val"), [sym("-"), sym("wa"), sym("wb")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_mul2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [sym("ret"), [sym("i64->val"), [sym("*"), [sym("sar"), sym("wa"), 3], sym("wb")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_div2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("wb"), 0],
                    [sym("progn"), [sym("call-void"), "rt_div_zero"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ax"), sym("i64"), [sym("sar"), sym("wa"), 3]],
                        [sym("bx"), sym("i64"), [sym("sar"), sym("wb"), 3]],
                        [sym("q"), sym("i64"), [sym("sdiv"), sym("ax"), sym("bx")]],
                        [sym("r"), sym("i64"), [sym("srem"), sym("ax"), sym("bx")]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("r"), 0], [sym("<"), [sym("xor"), sym("r"), sym("bx")], 0]],
                        [sym("set!"), sym("q"), [sym("-"), sym("q"), 1]]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("shl"), sym("q"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_mod2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("wb"), 0],
                    [sym("progn"), [sym("call-void"), "rt_div_zero"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ax"), sym("i64"), [sym("sar"), sym("wa"), 3]],
                        [sym("bx"), sym("i64"), [sym("sar"), sym("wb"), 3]],
                        [sym("r"), sym("i64"), [sym("srem"), sym("ax"), sym("bx")]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("r"), 0], [sym("<"), [sym("xor"), sym("r"), sym("bx")], 0]],
                        [sym("set!"), sym("r"), [sym("+"), sym("r"), sym("bx")]]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("shl"), sym("r"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_lt",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [sym("ret"), [sym("if"), [sym("<"), sym("wa"), sym("wb")], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_gt",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [sym("ret"), [sym("if"), [sym(">"), sym("wa"), sym("wb")], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_le",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [sym("ret"), [sym("if"), [sym("<="), sym("wa"), sym("wb")], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_ge",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [sym("ret"), [sym("if"), [sym(">="), sym("wa"), sym("wb")], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_num_eq",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [sym("ret"), [sym("if"), [sym("=="), sym("wa"), sym("wb")], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fx_add",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_add2", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_b_fx_sub",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_sub2", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_b_fx_mul",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_mul2", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_b_fx_div",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_div2", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_b_fx_mod",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_mod2", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_b_fx_lt",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_b_lt", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_b_fx_gt",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_b_gt", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_b_fx_le",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_b_le", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_b_fx_ge",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_b_ge", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_b_fx_eq",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_b_num_eq", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_b_fxand",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_err_not_num_val"]
                ],
                [sym("ret"), [sym("i64->val"), [sym("and"), sym("wa"), sym("wb")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fxor",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_err_not_num_val"]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("wa"), sym("wb")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fxxor",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_err_not_num_val"]
                ],
                [sym("ret"), [sym("i64->val"), [sym("xor"), sym("wa"), sym("wb")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fxshl",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_err_not_num_val"]
                ],
                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("wa"), [sym("sar"), sym("wb"), 3]]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_fxshr",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7], 0],
                    [sym("tailcall"), "rt_err_not_num_val"]
                ],
                [
                    sym("ret"),
                    [
                        sym("i64->val"),
                        [sym("shl"), [sym("sar"), [sym("sar"), sym("wa"), 3], [sym("sar"), sym("wb"), 3]], 3]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_numberp",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("x")], 7]]],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("tg"), 6]],
                        [sym("true")],
                        [None]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_null",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard"), [sym("entry"), "rt_b_not"]],
            [sym("ret"), [sym("if"), [sym("=="), [sym("val->i64"), sym("x")], 7], [sym("true")], [None]]]
        ],
        [
            sym("routine"),
            "rt_b_pairp",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("ret"),
                [sym("if"), [sym("=="), [sym("and"), [sym("val->i64"), sym("x")], 7], 1], [sym("true")], [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_symbolp",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("ret"),
                [sym("if"), [sym("=="), [sym("and"), [sym("val->i64"), sym("x")], 7], 3], [sym("true")], [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_stringp",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("ret"),
                [sym("if"), [sym("=="), [sym("and"), [sym("val->i64"), sym("x")], 7], 2], [sym("true")], [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_functionp",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("ret"),
                [sym("if"), [sym("=="), [sym("and"), [sym("val->i64"), sym("x")], 7], 4], [sym("true")], [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_vecp",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 5], [sym("ret"), [None]]],
                [
                    sym("let"),
                    [
                        [
                            sym("sub"),
                            sym("i64"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                        ]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("sub"), 104],
                                [sym("=="), sym("sub"), 120],
                                [sym("=="), sym("sub"), 152]
                            ],
                            [sym("true")],
                            [None]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_eq",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("ret"),
                [
                    sym("if"),
                    [sym("=="), [sym("val->i64"), sym("a")], [sym("val->i64"), sym("b")]],
                    [sym("true")],
                    [None]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_variadic_arg",
            [[sym("args"), sym("val")], [sym("argv"), sym("i64")], [sym("i"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("val->i64"), sym("args")], 7],
                [sym("ret"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]]
            ],
            [
                sym("ret"),
                [
                    sym("loadx"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("args")], 5]],
                    sym("i"),
                    8,
                    16
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_variadic_f64p",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 5], [sym("ret"), 0]],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                            216
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_add",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("acc"), sym("i64"), 0], [sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("let"),
                        [[sym("w"), sym("i64"), [sym("val->i64"), [sym("loadx"), sym("val"), sym("argv"), sym("i"), 8, 0]]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("w"), 7], 0],
                            [sym("tailcall"), "rt_variadic_add", [None], sym("argc"), [sym("ptr->i64"), sym("argv")]]
                        ],
                        [
                            sym("let"),
                            [[sym("s"), sym("i64"), [sym("+"), sym("acc"), sym("w")]]],
                            [
                                sym("if"),
                                [sym("<"), [sym("and"), [sym("xor"), sym("s"), sym("acc")], [sym("xor"), sym("s"), sym("w")]], 0],
                                [sym("tailcall"), "rt_variadic_add", [None], sym("argc"), [sym("ptr->i64"), sym("argv")]]
                            ],
                            [sym("set!"), sym("acc"), sym("s")],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), sym("acc")]]
            ]
        ],
        [
            sym("routine"),
            "rt_variadic_add",
            [[sym("args"), sym("val")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("av"), sym("i64"), sym("argv")],
                    [sym("acc"), sym("val"), [sym("i64->val"), 0]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("argc"), 2],
                    [
                        sym("let"),
                        [
                            [sym("a0"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 0]],
                            [sym("a1"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 1]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a0")], 0],
                                [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a1")], 0]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("facc"), sym("val"), [sym("call"), "rt_add2", sym("a0"), sym("a1")]],
                                    [sym("j"), sym("i64"), 2]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("j"), sym("argc")],
                                    [
                                        sym("let"),
                                        [[sym("fe"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]]],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("call"), "rt_variadic_f64p", sym("fe")], 0],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("fe")]],
                                                [sym("ret"), [None]]
                                            ]
                                        ],
                                        [sym("set!"), sym("facc"), [sym("call"), "rt_add2", sym("facc"), sym("fe")]],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                    ]
                                ],
                                [sym("ret"), sym("facc")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("let"),
                        [[sym("elem"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]]],
                        [sym("set!"), sym("acc"), [sym("call"), "rt_add2", sym("acc"), sym("elem")]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_mul",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_variadic_mul", [None], sym("argc"), [sym("ptr->i64"), sym("argv")]]
        ],
        [
            sym("routine"),
            "rt_variadic_mul",
            [[sym("args"), sym("val")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("av"), sym("i64"), sym("argv")],
                    [sym("acc"), sym("val"), [sym("i64->val"), 8]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("argc"), 2],
                    [
                        sym("let"),
                        [
                            [sym("a0"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 0]],
                            [sym("a1"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 1]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a0")], 0],
                                [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a1")], 0]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("facc"), sym("val"), [sym("call"), "rt_mul2", sym("a0"), sym("a1")]],
                                    [sym("j"), sym("i64"), 2]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("j"), sym("argc")],
                                    [
                                        sym("let"),
                                        [[sym("fe"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]]],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("call"), "rt_variadic_f64p", sym("fe")], 0],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("fe")]],
                                                [sym("ret"), [None]]
                                            ]
                                        ],
                                        [sym("set!"), sym("facc"), [sym("call"), "rt_mul2", sym("facc"), sym("fe")]],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                    ]
                                ],
                                [sym("ret"), sym("facc")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("let"),
                        [[sym("elem"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]]],
                        [sym("set!"), sym("acc"), [sym("call"), "rt_mul2", sym("acc"), sym("elem")]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sub",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("<"), sym("argc"), 1],
                [sym("progn"), [sym("call-void"), "rt_err_arity"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
                    [sym("first"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0, 8, 0]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("argc"), 1],
                    [sym("tailcall"), "rt_sub2", [sym("i64->val"), 0], sym("first")]
                ],
                [
                    sym("let"),
                    [
                        [sym("acc"), sym("val"), sym("first")],
                        [sym("f64_fold"), sym("i64"), 0],
                        [sym("i"), sym("i64"), 1]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym(">="), sym("argc"), 3],
                            [sym("!="), [sym("call"), "rt_variadic_f64p", sym("first")], 0]
                        ],
                        [
                            sym("set!"),
                            sym("f64_fold"),
                            [sym("call"), "rt_variadic_f64p", [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 1, 8, 0]]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("argc")],
                        [
                            sym("let"),
                            [[sym("elem"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8, 0]]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("f64_fold"), 0],
                                    [sym("=="), [sym("call"), "rt_variadic_f64p", sym("elem")], 0]
                                ],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("elem")]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("set!"), sym("acc"), [sym("call"), "rt_sub2", sym("acc"), sym("elem")]],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("ret"), sym("acc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_add2_fold",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a")], 0],
                    [sym("=="), [sym("call"), "rt_variadic_f64p", sym("b")], 0]
                ],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("b")]],
                    [sym("ret"), [None]]
                ]
            ],
            [sym("tailcall"), "rt_add2", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_sub2_fold",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a")], 0],
                    [sym("=="), [sym("call"), "rt_variadic_f64p", sym("b")], 0]
                ],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("b")]],
                    [sym("ret"), [None]]
                ]
            ],
            [sym("tailcall"), "rt_sub2", sym("a"), sym("b")]
        ],
        [
            sym("routine"),
            "rt_mul2_fold",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a")], 0],
                    [sym("=="), [sym("call"), "rt_variadic_f64p", sym("b")], 0]
                ],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("b")]],
                    [sym("ret"), [None]]
                ]
            ],
            [sym("tailcall"), "rt_mul2", sym("a"), sym("b")]
        ]
    ]

# Returns M4a core pair/list routines (cons, car, cdr, length, nth, elt, reverse, list, append, equal).
def xa_air_rt_core_list_routines():
    return [
        [
            sym("routine"),
            "rt_cons_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 24]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, 6152],
                [sym("store"), sym("val"), sym("pp"), 8, sym("a")],
                [sym("store"), sym("val"), sym("pp"), 16, sym("b")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 1]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_cons",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [[sym("cur"), sym("i64"), [sym("hp-get")]], [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 24]]],
                [
                    sym("if"),
                    [sym("u<="), sym("nxt"), [sym("hl-get")]],
                    [
                        sym("progn"),
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                            [sym("store"), sym("i64"), sym("pp"), 0, 6152],
                            [sym("store"), sym("val"), sym("pp"), 8, sym("a")],
                            [sym("store"), sym("val"), sym("pp"), 16, sym("b")],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 1]]]
                        ]
                    ],
                    [sym("tailcall"), "rt_cons_slow", sym("a"), sym("b")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_car",
            [[sym("p"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("p")]]],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [None]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 1], [sym("tailcall"), "rt_err_pair_val"]],
                [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1]], 8]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_cdr",
            [[sym("p"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("p")]]],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [None]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 1], [sym("tailcall"), "rt_err_pair_val"]],
                [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1]], 16]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_length",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 2],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 2]], 8], 3]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let*"),
                        [
                            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0]],
                            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 104],
                            [
                                sym("ret"),
                                [
                                    sym("fix-word"),
                                    [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8], 3]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
                            [sym("ret"), [sym("fix-word"), [sym("-"), [sym("shr"), sym("hdr"), 8], 8]]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("tailcall"), "rt_length_slow", sym("v")]
                ],
                [
                    sym("let"),
                    [[sym("cur"), sym("i64"), sym("w")], [sym("cnt"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("=="), [sym("and"), sym("cur"), 7], 1],
                        [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                        [
                            sym("set!"),
                            sym("cur"),
                            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16]]
                        ]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("cnt"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_length_slow",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("val->i64"), sym("v")]], [sym("cnt"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), sym("cur"), 7], 1],
                    [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                    [sym("if"), [sym("=="), [sym("and"), sym("cnt"), 63], 0], [sym("call-void"), "rt_sb_charge", 1]],
                    [
                        sym("set!"),
                        sym("cur"),
                        [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16]]
                    ]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("cnt"), 3]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_nth",
            [[sym("idx"), sym("val")], [sym("lst"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wi"), 7], 0],
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    [sym("tailcall"), "rt_nth_slow", sym("idx"), sym("lst")]
                ],
                [
                    sym("let"),
                    [
                        [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]],
                        [sym("cur"), sym("i64"), [sym("val->i64"), sym("lst")]]
                    ],
                    [sym("if"), [sym("<"), sym("i"), 0], [sym("ret"), [None]]],
                    [
                        sym("while"),
                        [sym(">"), sym("i"), 0],
                        [sym("if"), [sym("!="), [sym("and"), sym("cur"), 7], 1], [sym("ret"), [None]]],
                        [
                            sym("set!"),
                            sym("cur"),
                            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16]]
                        ],
                        [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("cur"), 7], 1],
                        [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 8]]
                    ],
                    [sym("ret"), [None]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_nth_slow",
            [[sym("idx"), sym("val")], [sym("lst"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]],
                        [sym("cur"), sym("i64"), [sym("val->i64"), sym("lst")]]
                    ],
                    [sym("if"), [sym("<"), sym("i"), 0], [sym("ret"), [None]]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("while"),
                            [sym("and"), [sym(">"), sym("i"), 0], [sym("=="), [sym("and"), sym("cur"), 7], 1]],
                            [sym("if"), [sym("=="), [sym("and"), sym("i"), 63], 0], [sym("call-void"), "rt_sb_charge", 1]],
                            [
                                sym("set!"),
                                sym("cur"),
                                [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16]]
                            ],
                            [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]]
                        ],
                        [
                            sym("while"),
                            [sym("and"), [sym(">"), sym("i"), 0], [sym("=="), [sym("and"), sym("cur"), 7], 1]],
                            [
                                sym("set!"),
                                sym("cur"),
                                [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16]]
                            ],
                            [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("cur"), 7], 1],
                        [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 8]],
                        [sym("ret"), [None]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_elt",
            [[sym("col"), sym("val")], [sym("idx"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("idx")], 7], 0],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_b_string_ref", sym("col"), sym("idx")]],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let"),
                        [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("hdr"), 248], 104],
                            [sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
            ]
        ],
        [
            sym("routine"),
            "rt_reverse_slow",
            [[sym("lst"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_reverse_onto", sym("lst"), [None]]
        ],
        [
            sym("routine"),
            "rt_reverse_onto",
            [[sym("lst"), sym("val")], [sym("acc"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("cur"), sym("val"), sym("lst")],
                    [sym("out"), sym("val"), sym("acc")],
                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
                ],
                [sym("if"), [sym("=="), sym("sb"), 2], [sym("call-void"), "rt_sandbox_tick"]],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [sym("if"), [sym("=="), sym("sb"), 2], [sym("call-void"), "rt_sandbox_tick"]],
                    [
                        sym("let"),
                        [
                            [
                                sym("hd"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                            ],
                            [
                                sym("tl"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                            ]
                        ],
                        [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("hd"), sym("out")]],
                        [sym("set!"), sym("cur"), sym("tl")]
                    ]
                ],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_reverse",
            [[sym("lst"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_reverse_onto", sym("lst"), [None]]
            ],
            [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("val->i64"), sym("lst")]]],
                [sym("if"), [sym("!="), [sym("and"), [sym("-"), sym("c"), 1], 7], 0], [sym("ret"), [None]]],
                [
                    sym("let*"),
                    [[sym("cur0"), sym("i64"), [sym("hp-get")]], [sym("nxt0"), sym("i64"), [sym("+"), sym("cur0"), 24]]],
                    [
                        sym("if"),
                        [sym("u>"), sym("nxt0"), [sym("hl-get")]],
                        [sym("tailcall"), "rt_reverse_onto", sym("lst"), [None]]
                    ],
                    [sym("hp-set"), sym("nxt0")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur0")], 0, 6152],
                    [
                        sym("store"),
                        sym("val"),
                        [sym("i64->ptr"), sym("cur0")],
                        8,
                        [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 7]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur0")], 16, 7]
                ],
                [
                    sym("set!"),
                    sym("c"),
                    [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 15]]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("-"), sym("c"), 1], 7], 0],
                    [
                        sym("let*"),
                        [[sym("cur"), sym("i64"), [sym("hp-get")]], [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 24]]],
                        [
                            sym("if"),
                            [sym("u>"), sym("nxt"), [sym("hl-get")]],
                            [
                                sym("tailcall"),
                                "rt_reverse_onto",
                                [sym("i64->val"), sym("c")],
                                [sym("i64->val"), [sym("-"), sym("cur"), 23]]
                            ]
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, 6152],
                        [
                            sym("store"),
                            sym("val"),
                            [sym("i64->ptr"), sym("cur")],
                            8,
                            [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 7]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16, [sym("-"), sym("cur"), 23]],
                        [
                            sym("set!"),
                            sym("c"),
                            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 15]]
                        ]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("-"), [sym("hp-get")], 23]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_list",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<="), sym("argc"), 0], [sym("ret"), [None]]],
            [
                sym("if"),
                [sym("<="), sym("argc"), 33554432],
                [
                    sym("let*"),
                    [
                        [sym("totb"), sym("i64"), [sym("*"), sym("argc"), 24]],
                        [sym("hp0"), sym("i64"), [sym("hp-get")]],
                        [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), sym("totb")]]
                    ],
                    [
                        sym("if"),
                        [sym("u<="), sym("nxt"), [sym("hl-get")]],
                        [
                            sym("progn"),
                            [sym("hp-set"), sym("nxt")],
                            [
                                sym("let"),
                                [
                                    [sym("wp"), sym("i64"), sym("hp0")],
                                    [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
                                    [sym("last"), sym("i64"), [sym("-"), sym("argc"), 1]],
                                    [sym("i"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("last")],
                                    [
                                        sym("let"),
                                        [[sym("nwp"), sym("i64"), [sym("+"), sym("wp"), 24]]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0, 6152],
                                        [
                                            sym("store"),
                                            sym("val"),
                                            [sym("i64->ptr"), sym("wp")],
                                            8,
                                            [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8, 0]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 16, [sym("or"), sym("nwp"), 1]],
                                        [sym("set!"), sym("wp"), sym("nwp")],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0, 6152],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), sym("wp")],
                                    8,
                                    [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("last"), 8, 0]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 16, 7],
                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 1]]]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_variadic_list", [None], sym("argc"), [sym("ptr->i64"), sym("argv")]]
        ],
        [
            sym("routine"),
            "rt_variadic_list",
            [[sym("args"), sym("val")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("av"), sym("i64"), sym("argv")],
                    [sym("acc"), sym("val"), [None]],
                    [sym("i"), sym("i64"), [sym("-"), sym("argc"), 1]]
                ],
                [
                    sym("while"),
                    [sym(">="), sym("i"), 0],
                    [
                        sym("let"),
                        [[sym("elem"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]]],
                        [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("elem"), sym("acc")]],
                        [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_append",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_variadic_append", [None], sym("argc"), [sym("ptr->i64"), sym("argv")]]
        ],
        [
            sym("routine"),
            "rt_variadic_append",
            [[sym("args"), sym("val")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("if"), [sym("<="), sym("argc"), 0], [sym("ret"), [None]]],
            [
                sym("if"),
                [sym("=="), sym("argc"), 1],
                [sym("ret"), [sym("call"), "rt_variadic_arg", sym("args"), sym("argv"), 0]]
            ],
            [
                sym("let"),
                [[sym("av"), sym("i64"), sym("argv")], [sym("lim"), sym("i64"), [sym("-"), sym("argc"), 1]]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("val->i64"), sym("args")], 7],
                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    [
                        sym("let"),
                        [[sym("n"), sym("i64"), 0], [sym("i0"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("and"), [sym("<"), sym("i0"), sym("lim")], [sym("<="), sym("n"), 33554432]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("c0"),
                                        sym("i64"),
                                        [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i0"), 8, 0]]
                                    ]
                                ],
                                [
                                    sym("while"),
                                    [sym("and"), [sym("=="), [sym("and"), sym("c0"), 7], 1], [sym("<="), sym("n"), 33554432]],
                                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]],
                                    [
                                        sym("set!"),
                                        sym("c0"),
                                        [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("c0"), 1]], 16]]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i0"), [sym("+"), sym("i0"), 1]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("n"), 0],
                            [sym("ret"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("lim"), 8, 0]]
                        ],
                        [
                            sym("if"),
                            [sym("<="), sym("n"), 33554432],
                            [
                                sym("let*"),
                                [
                                    [sym("totb"), sym("i64"), [sym("*"), sym("n"), 24]],
                                    [sym("hp0"), sym("i64"), [sym("hp-get")]],
                                    [sym("hlim"), sym("i64"), [sym("hl-get")]],
                                    [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), sym("totb")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("u>="), sym("nxt"), sym("hp0")], [sym("u<="), sym("nxt"), sym("hlim")]],
                                    [
                                        sym("progn"),
                                        [sym("hp-set"), sym("nxt")],
                                        [
                                            sym("let"),
                                            [[sym("wp"), sym("i64"), sym("hp0")], [sym("i1"), sym("i64"), 0]],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("i1"), sym("lim")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("c1"),
                                                            sym("i64"),
                                                            [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i1"), 8, 0]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("while"),
                                                        [sym("=="), [sym("and"), sym("c1"), 7], 1],
                                                        [
                                                            sym("let*"),
                                                            [
                                                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("c1"), 1]]],
                                                                [sym("hd"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8]],
                                                                [sym("tl"), sym("i64"), [sym("val->i64"), [sym("load"), sym("val"), sym("cp"), 16]]],
                                                                [sym("wpp"), sym("ptr"), [sym("i64->ptr"), sym("wp")]],
                                                                [sym("nwp"), sym("i64"), [sym("+"), sym("wp"), 24]]
                                                            ],
                                                            [sym("store"), sym("i64"), sym("wpp"), 0, 6152],
                                                            [sym("store"), sym("val"), sym("wpp"), 8, sym("hd")],
                                                            [sym("store"), sym("val"), sym("wpp"), 16, [sym("i64->val"), [sym("or"), sym("nwp"), 1]]],
                                                            [sym("set!"), sym("wp"), sym("nwp")],
                                                            [sym("set!"), sym("c1"), sym("tl")]
                                                        ]
                                                    ]
                                                ],
                                                [sym("set!"), sym("i1"), [sym("+"), sym("i1"), 1]]
                                            ],
                                            [
                                                sym("store"),
                                                sym("val"),
                                                [sym("i64->ptr"), [sym("-"), sym("wp"), 24]],
                                                16,
                                                [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("lim"), 8, 0]
                                            ],
                                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 1]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("head"), sym("val"), [None]], [sym("tail"), sym("val"), [None]], [sym("i"), sym("i64"), 0]],
                    [
                        sym("if"),
                        [sym("!="), [sym("val->i64"), sym("args")], 7],
                        [
                            sym("let"),
                            [[sym("j"), sym("i64"), [sym("-"), sym("lim"), 1]]],
                            [
                                sym("while"),
                                [sym(">="), sym("j"), 0],
                                [
                                    sym("let"),
                                    [[sym("arg"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), [sym("val->i64"), sym("arg")], 7],
                                            [sym("!="), [sym("and"), [sym("val->i64"), sym("arg")], 7], 1]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("call-void"),
                                                "rt_fatal_str",
                                                [
                                                    sym("call"),
                                                    "rt_str_append2",
                                                    [
                                                        sym("call"),
                                                        "rt_str_append2",
                                                        [sym("data"), "rt_d_msg_append_arg"],
                                                        [sym("call"), "rt_type_name", sym("arg")]
                                                    ],
                                                    [sym("data"), "rt_d_nl"]
                                                ]
                                            ],
                                            [sym("ret"), [None]]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("j"), [sym("-"), sym("j"), 1]]
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("lim")],
                        [
                            sym("let"),
                            [[sym("cur"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]]],
                            [
                                sym("while"),
                                [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                                [
                                    sym("let*"),
                                    [
                                        [sym("cp"), sym("i64"), [sym("-"), [sym("val->i64"), sym("cur")], 1]],
                                        [sym("hd"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cp")], 8]],
                                        [sym("nxt"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cp")], 16]],
                                        [sym("node"), sym("val"), [sym("call"), "rt_b_cons", sym("hd"), [None]]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("val->i64"), sym("tail")], 7],
                                        [sym("progn"), [sym("set!"), sym("head"), sym("node")], [sym("set!"), sym("tail"), sym("node")]],
                                        [
                                            sym("let"),
                                            [[sym("slot"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("tail")], 1], 16]]],
                                            [sym("store"), sym("val"), [sym("i64->ptr"), sym("slot")], 0, sym("node")],
                                            [sym("call-void"), "rt_rem_slot", sym("slot"), [sym("val->i64"), sym("node")]],
                                            [sym("set!"), sym("tail"), sym("node")]
                                        ]
                                    ],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [
                        sym("let"),
                        [[sym("last"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("lim")]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("val->i64"), sym("tail")], 7],
                            [sym("ret"), sym("last")],
                            [
                                sym("let"),
                                [[sym("slot"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("tail")], 1], 16]]],
                                [sym("store"), sym("val"), [sym("i64->ptr"), sym("slot")], 0, sym("last")],
                                [sym("call-void"), "rt_rem_slot", sym("slot"), [sym("val->i64"), sym("last")]],
                                [sym("ret"), sym("head")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_core_eq_self_kind",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]],
                [sym("if"), [sym("=="), sym("tg"), 1], [sym("ret"), 2]],
                [sym("if"), [sym("!="), sym("tg"), 5], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [
                            sym("sub"),
                            sym("i64"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("sub"), 216],
                            [sym("=="), sym("sub"), 56],
                            [sym("=="), sym("sub"), 88],
                            [sym("=="), sym("sub"), 120]
                        ],
                        [sym("ret"), 1]
                    ],
                    [sym("if"), [sym("=="), sym("sub"), 104], [sym("ret"), 2]],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_core_nan_cand",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]],
                [sym("if"), [sym("=="), sym("tg"), 1], [sym("ret"), 1]],
                [sym("if"), [sym("!="), sym("tg"), 5], [sym("ret"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]]],
                        [sym("sub"), sym("i64"), [sym("and"), [sym("load"), sym("i64"), sym("op"), 0], 248]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 216],
                        [
                            sym("let"),
                            [[sym("fv"), sym("f64"), [sym("load"), sym("f64"), sym("op"), 8]]],
                            [sym("ret"), [sym("if"), [sym("f-ord"), sym("fv"), sym("fv")], 0, 2]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("sub"), 56],
                            [sym("=="), sym("sub"), 88],
                            [sym("=="), sym("sub"), 104],
                            [sym("=="), sym("sub"), 120]
                        ],
                        [sym("ret"), 1]
                    ],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_core_has_nan",
            [[sym("root_w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("v_ptr"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512]]],
                    [sym("s_ptr"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512]]],
                    [sym("v_cap"), sym("i64"), 64],
                    [sym("v_len"), sym("i64"), 0],
                    [sym("s_cap"), sym("i64"), 64],
                    [sym("s_len"), sym("i64"), 0],
                    [sym("cur"), sym("i64"), sym("root_w")],
                    [sym("res"), sym("i64"), 0],
                    [sym("zi"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("zi"), 64],
                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("zi"), 8, 0, 0],
                    [sym("set!"), sym("zi"), [sym("+"), sym("zi"), 1]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym("=="), sym("cur"), 0],
                        [
                            sym("progn"),
                            [sym("if"), [sym("=="), sym("s_len"), 0], [sym("break")]],
                            [sym("set!"), sym("s_len"), [sym("-"), sym("s_len"), 1]],
                            [
                                sym("set!"),
                                sym("cur"),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8, 0]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("mask"), sym("i64"), [sym("-"), sym("v_cap"), 1]],
                            [sym("hk"), sym("i64"), [sym("shr"), sym("cur"), 3]],
                            [
                                sym("idx"),
                                sym("i64"),
                                [
                                    sym("and"),
                                    [sym("*"), [sym("xor"), sym("hk"), [sym("shr"), sym("hk"), 30]], -7046029254386353131],
                                    sym("mask")
                                ]
                            ],
                            [sym("seen"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("ek"),
                                        sym("i64"),
                                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8, 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("ek"), sym("cur")],
                                    [sym("progn"), [sym("set!"), sym("seen"), 1], [sym("break")]]
                                ],
                                [sym("if"), [sym("=="), sym("ek"), 0], [sym("break")]],
                                [sym("set!"), sym("idx"), [sym("and"), [sym("+"), sym("idx"), 1], sym("mask")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("seen"), 0],
                            [sym("progn"), [sym("set!"), sym("cur"), 0], [sym("continue")]]
                        ],
                        [
                            sym("if"),
                            [sym(">="), [sym("shl"), sym("v_len"), 1], sym("v_cap")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("ncap"),
                                        sym("i64"),
                                        [sym("if"), [sym("=="), sym("v_cap"), 64], 512, [sym("shl"), sym("v_cap"), 1]]
                                    ],
                                    [sym("nbytes"), sym("i64"), [sym("shl"), sym("ncap"), 3]],
                                    [sym("nv"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("nbytes"), 3, 34, -1, 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("nv"), 0], [sym("u>"), sym("nv"), -4096]],
                                    [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("nmask"), sym("i64"), [sym("-"), sym("ncap"), 1]], [sym("ri"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("ri"), sym("v_cap")],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("ek"),
                                                    sym("i64"),
                                                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("ri"), 8, 0]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("ek"), 0],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("rk"), sym("i64"), [sym("shr"), sym("ek"), 3]],
                                                        [
                                                            sym("rj"),
                                                            sym("i64"),
                                                            [
                                                                sym("and"),
                                                                [sym("*"), [sym("xor"), sym("rk"), [sym("shr"), sym("rk"), 30]], -7046029254386353131],
                                                                sym("nmask")
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("while"),
                                                        [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("rj"), 8, 0], 0],
                                                        [sym("set!"), sym("rj"), [sym("and"), [sym("+"), sym("rj"), 1], sym("nmask")]]
                                                    ],
                                                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("rj"), 8, 0, sym("ek")]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("v_cap"), 64],
                                        [sym("sys-void"), sym("munmap"), sym("v_ptr"), [sym("shl"), sym("v_cap"), 3]]
                                    ],
                                    [sym("set!"), sym("v_ptr"), sym("nv")],
                                    [sym("set!"), sym("v_cap"), sym("ncap")],
                                    [
                                        sym("set!"),
                                        sym("idx"),
                                        [
                                            sym("and"),
                                            [sym("*"), [sym("xor"), sym("hk"), [sym("shr"), sym("hk"), 30]], -7046029254386353131],
                                            sym("nmask")
                                        ]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8, 0], 0],
                                        [sym("set!"), sym("idx"), [sym("and"), [sym("+"), sym("idx"), 1], sym("nmask")]]
                                    ]
                                ]
                            ]
                        ],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8, 0, sym("cur")],
                        [sym("set!"), sym("v_len"), [sym("+"), sym("v_len"), 1]]
                    ],
                    [
                        sym("let"),
                        [[sym("tg"), sym("i64"), [sym("and"), sym("cur"), 7]]],
                        [
                            sym("if"),
                            [sym("=="), sym("tg"), 1],
                            [
                                sym("let*"),
                                [
                                    [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]]],
                                    [sym("hd"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8]],
                                    [sym("tl"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16]],
                                    [sym("hc"), sym("i64"), [sym("call"), "rt_core_nan_cand", sym("hd")]]
                                ],
                                [sym("if"), [sym("=="), sym("hc"), 2], [sym("progn"), [sym("set!"), sym("res"), 1], [sym("break")]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("hc"), 1],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym(">="), sym("s_len"), sym("s_cap")],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("ncap"),
                                                        sym("i64"),
                                                        [sym("if"), [sym("=="), sym("s_cap"), 64], 512, [sym("shl"), sym("s_cap"), 1]]
                                                    ],
                                                    [sym("ns"), sym("i64"), [sym("sys"), sym("mmap"), 0, [sym("shl"), sym("ncap"), 3], 3, 34, -1, 0]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("or"), [sym("<="), sym("ns"), 0], [sym("u>"), sym("ns"), -4096]],
                                                    [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]
                                                ],
                                                [
                                                    sym("memcpy"),
                                                    [sym("i64->ptr"), sym("ns")],
                                                    [sym("i64->ptr"), sym("s_ptr")],
                                                    [sym("shl"), sym("s_len"), 3]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("s_cap"), 64],
                                                    [sym("sys-void"), sym("munmap"), sym("s_ptr"), [sym("shl"), sym("s_cap"), 3]]
                                                ],
                                                [sym("set!"), sym("s_ptr"), sym("ns")],
                                                [sym("set!"), sym("s_cap"), sym("ncap")]
                                            ]
                                        ],
                                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8, 0, sym("hd")],
                                        [sym("set!"), sym("s_len"), [sym("+"), sym("s_len"), 1]]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("tc_c"), sym("i64"), [sym("call"), "rt_core_nan_cand", sym("tl")]]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("tc_c"), 2],
                                        [sym("progn"), [sym("set!"), sym("res"), 1], [sym("break")]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("tc_c"), 1],
                                        [sym("progn"), [sym("set!"), sym("cur"), sym("tl")], [sym("continue")]]
                                    ]
                                ],
                                [sym("set!"), sym("cur"), 0],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("tg"), 5],
                            [
                                sym("let*"),
                                [
                                    [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 5]]],
                                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0]],
                                    [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sub"), 216],
                                    [
                                        sym("let"),
                                        [[sym("fv"), sym("f64"), [sym("load"), sym("f64"), sym("op"), 8]]],
                                        [
                                            sym("if"),
                                            [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                                            [sym("progn"), [sym("set!"), sym("res"), 1], [sym("break")]]
                                        ],
                                        [sym("set!"), sym("cur"), 0],
                                        [sym("continue")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sub"), 56],
                                    [
                                        sym("let"),
                                        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8]], [sym("k"), sym("i64"), 0]],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("n")],
                                            [
                                                sym("let"),
                                                [[sym("fv"), sym("f64"), [sym("loadx"), sym("f64"), sym("op"), sym("k"), 8, 16]]],
                                                [
                                                    sym("if"),
                                                    [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                                                    [sym("progn"), [sym("set!"), sym("res"), 1], [sym("break")]]
                                                ]
                                            ],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                        ],
                                        [sym("if"), [sym("!="), sym("res"), 0], [sym("break")]],
                                        [sym("set!"), sym("cur"), 0],
                                        [sym("continue")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sub"), 88],
                                    [
                                        sym("let"),
                                        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8]], [sym("k"), sym("i64"), 0]],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("n")],
                                            [
                                                sym("let"),
                                                [[sym("fv"), sym("f64"), [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("op"), sym("k"), 4, 16]]]],
                                                [
                                                    sym("if"),
                                                    [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                                                    [sym("progn"), [sym("set!"), sym("res"), 1], [sym("break")]]
                                                ]
                                            ],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                        ],
                                        [sym("if"), [sym("!="), sym("res"), 0], [sym("break")]],
                                        [sym("set!"), sym("cur"), 0],
                                        [sym("continue")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sub"), 120],
                                    [
                                        sym("let"),
                                        [
                                            [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 16], 3]],
                                            [sym("k"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("n")],
                                            [
                                                sym("let"),
                                                [[sym("fv"), sym("f64"), [sym("loadx"), sym("f64"), sym("op"), sym("k"), 8, 16]]],
                                                [
                                                    sym("if"),
                                                    [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                                                    [sym("progn"), [sym("set!"), sym("res"), 1], [sym("break")]]
                                                ]
                                            ],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                        ],
                                        [sym("if"), [sym("!="), sym("res"), 0], [sym("break")]],
                                        [sym("set!"), sym("cur"), 0],
                                        [sym("continue")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sub"), 104],
                                    [
                                        sym("let"),
                                        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8]], [sym("k"), sym("i64"), 0]],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("n")],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("el"), sym("i64"), [sym("loadx"), sym("i64"), sym("op"), sym("k"), 8, 16]],
                                                    [sym("ec"), sym("i64"), [sym("call"), "rt_core_nan_cand", sym("el")]]
                                                ],
                                                [sym("if"), [sym("=="), sym("ec"), 2], [sym("progn"), [sym("set!"), sym("res"), 1], [sym("break")]]],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("ec"), 1],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("if"),
                                                            [sym(">="), sym("s_len"), sym("s_cap")],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [
                                                                        sym("ncap"),
                                                                        sym("i64"),
                                                                        [sym("if"), [sym("=="), sym("s_cap"), 64], 512, [sym("shl"), sym("s_cap"), 1]]
                                                                    ],
                                                                    [sym("ns"), sym("i64"), [sym("sys"), sym("mmap"), 0, [sym("shl"), sym("ncap"), 3], 3, 34, -1, 0]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("or"), [sym("<="), sym("ns"), 0], [sym("u>"), sym("ns"), -4096]],
                                                                    [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]
                                                                ],
                                                                [
                                                                    sym("memcpy"),
                                                                    [sym("i64->ptr"), sym("ns")],
                                                                    [sym("i64->ptr"), sym("s_ptr")],
                                                                    [sym("shl"), sym("s_len"), 3]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), sym("s_cap"), 64],
                                                                    [sym("sys-void"), sym("munmap"), sym("s_ptr"), [sym("shl"), sym("s_cap"), 3]]
                                                                ],
                                                                [sym("set!"), sym("s_ptr"), sym("ns")],
                                                                [sym("set!"), sym("s_cap"), sym("ncap")]
                                                            ]
                                                        ],
                                                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8, 0, sym("el")],
                                                        [sym("set!"), sym("s_len"), [sym("+"), sym("s_len"), 1]]
                                                    ]
                                                ]
                                            ],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                        ],
                                        [sym("if"), [sym("!="), sym("res"), 0], [sym("break")]],
                                        [sym("set!"), sym("cur"), 0],
                                        [sym("continue")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("cur"), 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("v_cap"), 64],
                    [sym("sys-void"), sym("munmap"), sym("v_ptr"), [sym("shl"), sym("v_cap"), 3]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("s_cap"), 64],
                    [sym("sys-void"), sym("munmap"), sym("s_ptr"), [sym("shl"), sym("s_cap"), 3]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("res"), 4],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                ],
                [sym("ret"), sym("res")]
            ]
        ],
        [
            sym("routine"),
            "rt_equal_bool",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [
                sym("let"),
                [[sym("ca"), sym("val"), sym("a")], [sym("cb"), sym("val"), sym("b")]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [sym("wa"), sym("i64"), [sym("val->i64"), sym("ca")]],
                            [sym("wb"), sym("i64"), [sym("val->i64"), sym("cb")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("wa"), sym("wb")],
                            [
                                sym("let"),
                                [[sym("t0"), sym("i64"), [sym("and"), sym("wa"), 7]]],
                                [sym("if"), [sym("and"), [sym("!="), sym("t0"), 1], [sym("!="), sym("t0"), 5]], [sym("ret"), 1]],
                                [
                                    sym("let"),
                                    [[sym("sk"), sym("i64"), [sym("call"), "rt_core_eq_self_kind", sym("wa")]]],
                                    [sym("if"), [sym("=="), sym("sk"), 0], [sym("ret"), 1]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sk"), 2],
                                        [sym("ret"), [sym("if"), [sym("=="), [sym("call"), "rt_core_has_nan", sym("wa")], 0], 1, 0]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7]],
                                [sym("tb"), sym("i64"), [sym("and"), sym("wb"), 7]]
                            ],
                            [sym("if"), [sym("!="), sym("ta"), sym("tb")], [sym("ret"), 0]],
                            [
                                sym("if"),
                                [sym("=="), sym("ta"), 2],
                                [
                                    sym("let*"),
                                    [
                                        [sym("oa"), sym("i64"), [sym("-"), sym("wa"), 2]],
                                        [sym("ob"), sym("i64"), [sym("-"), sym("wb"), 2]],
                                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa")], 8]],
                                        [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob")], 8]]
                                    ],
                                    [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0]],
                                    [
                                        sym("let"),
                                        [
                                            [sym("pa"), sym("i64"), [sym("+"), sym("oa"), 16]],
                                            [sym("pb"), sym("i64"), [sym("+"), sym("ob"), 16]],
                                            [sym("k"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("if"),
                                            [sym(">="), sym("la"), 8],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("while"),
                                                    [sym("<="), [sym("+"), sym("k"), 8], sym("la")],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("!="),
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pa"), sym("k")]], 0],
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pb"), sym("k")]], 0]
                                                        ],
                                                        [sym("ret"), 0]
                                                    ],
                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("!="),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pa"), [sym("-"), sym("la"), 8]]], 0],
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pb"), [sym("-"), sym("la"), 8]]], 0]
                                                    ],
                                                    [sym("ret"), 0]
                                                ],
                                                [sym("ret"), 1]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym(">="), sym("la"), 4],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("!="),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("pa")], 0]],
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("pb")], 0]]
                                                    ],
                                                    [sym("ret"), 0]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("!="),
                                                        [
                                                            sym("zext"),
                                                            sym("i64"),
                                                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("pa"), [sym("-"), sym("la"), 4]]], 0]
                                                        ],
                                                        [
                                                            sym("zext"),
                                                            sym("i64"),
                                                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("pb"), [sym("-"), sym("la"), 4]]], 0]
                                                        ]
                                                    ],
                                                    [sym("ret"), 0]
                                                ],
                                                [sym("ret"), 1]
                                            ]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("la")],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("ba"), sym("i8"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pa")], sym("k")]],
                                                    [sym("bb"), sym("i8"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pb")], sym("k")]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), [sym("zext"), sym("i64"), sym("ba")], [sym("zext"), sym("i64"), sym("bb")]],
                                                    [sym("ret"), 0]
                                                ],
                                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                            ]
                                        ]
                                    ],
                                    [sym("ret"), 1]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("ta"), 3],
                                [
                                    sym("let"),
                                    [
                                        [sym("sa"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("ca")]],
                                        [sym("sb"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("cb")]]
                                    ],
                                    [sym("tailcall"), "rt_equal_bool", sym("sa"), sym("sb")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("ta"), 1],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ha"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("wa"), 1]], 8]],
                                        [sym("hb"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("wb"), 1]], 8]]
                                    ],
                                    [sym("if"), [sym("=="), [sym("call"), "rt_equal_bool", sym("ha"), sym("hb")], 0], [sym("ret"), 0]],
                                    [
                                        sym("set!"),
                                        sym("ca"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ca")], 1]], 16]
                                    ],
                                    [
                                        sym("set!"),
                                        sym("cb"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cb")], 1]], 16]
                                    ],
                                    [sym("continue")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("ta"), 5],
                                [
                                    sym("let*"),
                                    [
                                        [sym("pa_i"), sym("i64"), [sym("-"), sym("wa"), 5]],
                                        [sym("pb_i"), sym("i64"), [sym("-"), sym("wb"), 5]],
                                        [sym("ha"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 0]],
                                        [sym("hb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 0]],
                                        [sym("suba"), sym("i64"), [sym("and"), sym("ha"), 248]],
                                        [sym("subb"), sym("i64"), [sym("and"), sym("hb"), 248]]
                                    ],
                                    [sym("if"), [sym("!="), sym("suba"), sym("subb")], [sym("ret"), 0]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("suba"), 216],
                                        [
                                            sym("ret"),
                                            [
                                                sym("if"),
                                                [
                                                    sym("f=="),
                                                    [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pa_i")], 8],
                                                    [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pb_i")], 8]
                                                ],
                                                1,
                                                0
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("suba"), 56],
                                        [
                                            sym("let"),
                                            [
                                                [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8]],
                                                [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8]]
                                            ],
                                            [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0]],
                                            [
                                                sym("let"),
                                                [[sym("k"), sym("i64"), 0]],
                                                [
                                                    sym("while"),
                                                    [sym("<"), sym("k"), sym("la")],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("not"),
                                                            [
                                                                sym("f=="),
                                                                [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pa_i")], sym("k"), 8, 16],
                                                                [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pb_i")], sym("k"), 8, 16]
                                                            ]
                                                        ],
                                                        [sym("ret"), 0]
                                                    ],
                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                ],
                                                [sym("ret"), 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("suba"), 88],
                                        [
                                            sym("let"),
                                            [
                                                [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8]],
                                                [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8]]
                                            ],
                                            [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0]],
                                            [
                                                sym("let"),
                                                [[sym("k"), sym("i64"), 0]],
                                                [
                                                    sym("while"),
                                                    [sym("<"), sym("k"), sym("la")],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("not"),
                                                            [
                                                                sym("f=="),
                                                                [sym("f32->f64"), [sym("loadx"), sym("f32"), [sym("i64->ptr"), sym("pa_i")], sym("k"), 4, 16]],
                                                                [sym("f32->f64"), [sym("loadx"), sym("f32"), [sym("i64->ptr"), sym("pb_i")], sym("k"), 4, 16]]
                                                            ]
                                                        ],
                                                        [sym("ret"), 0]
                                                    ],
                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                ],
                                                [sym("ret"), 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("suba"), 120],
                                        [
                                            sym("progn"),
                                            [sym("if"), [sym("!="), sym("ha"), sym("hb")], [sym("ret"), 0]],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("s0a"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pa_i")], 8]],
                                                    [sym("s0b"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pb_i")], 8]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), [sym("val->i64"), sym("s0a")], [sym("val->i64"), sym("s0b")]],
                                                    [sym("if"), [sym("=="), [sym("call"), "rt_equal_bool", sym("s0a"), sym("s0b")], 0], [sym("ret"), 0]]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("ha"), 8], 16], 3]],
                                                    [sym("k"), sym("i64"), 0]
                                                ],
                                                [
                                                    sym("while"),
                                                    [sym("<"), sym("k"), sym("n")],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [sym("pa_c"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ca")], 5]],
                                                            [sym("pb_c"), sym("i64"), [sym("-"), [sym("val->i64"), sym("cb")], 5]]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("not"),
                                                                [
                                                                    sym("f=="),
                                                                    [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pa_c")], sym("k"), 8, 16],
                                                                    [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pb_c")], sym("k"), 8, 16]
                                                                ]
                                                            ],
                                                            [sym("ret"), 0]
                                                        ]
                                                    ],
                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                ],
                                                [sym("ret"), 1]
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym("!="), sym("suba"), 104], [sym("ret"), 0]],
                                    [
                                        sym("let"),
                                        [
                                            [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8]],
                                            [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8]]
                                        ],
                                        [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0]],
                                        [
                                            sym("let"),
                                            [[sym("k"), sym("i64"), 0]],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("k"), sym("la")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("ea"),
                                                            sym("val"),
                                                            [
                                                                sym("loadx"),
                                                                sym("val"),
                                                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ca")], 5]],
                                                                sym("k"),
                                                                8,
                                                                16
                                                            ]
                                                        ],
                                                        [
                                                            sym("eb"),
                                                            sym("val"),
                                                            [
                                                                sym("loadx"),
                                                                sym("val"),
                                                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cb")], 5]],
                                                                sym("k"),
                                                                8,
                                                                16
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("if"), [sym("=="), [sym("call"), "rt_equal_bool", sym("ea"), sym("eb")], 0], [sym("ret"), 0]],
                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                ]
                                            ]
                                        ],
                                        [sym("ret"), 1]
                                    ]
                                ]
                            ],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_equal_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("ret"),
                [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_equal_bool", sym("a"), sym("b")], 0],
                    [sym("true")],
                    [None]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_equal",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("wa"), sym("wb")],
                    [
                        sym("progn"),
                        [sym("if"), [sym("!="), [sym("and"), sym("wa"), 3], 1], [sym("ret"), [sym("true")]]],
                        [sym("tailcall"), "rt_equal_slow", sym("a"), sym("b")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("xor"), sym("wa"), sym("wb")], 7], 0],
                    [sym("ret"), [None]]
                ],
                [
                    sym("let"),
                    [[sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7]]],
                    [
                        sym("if"),
                        [sym("=="), sym("ta"), 2],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("tailcall"), "rt_equal_slow", sym("a"), sym("b")]
                            ],
                            [
                                sym("let"),
                                [[sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 6]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("la"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 6]],
                                    [sym("ret"), [None]]
                                ],
                                [sym("if"), [sym("=="), sym("la"), 0], [sym("ret"), [sym("true")]]],
                                [
                                    sym("if"),
                                    [sym("u<="), sym("la"), 8],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("diff"),
                                                sym("i64"),
                                                [
                                                    sym("xor"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 14],
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 14]
                                                ]
                                            ],
                                            [sym("mask"), sym("i64"), [sym("shr"), -1, [sym("shl"), [sym("-"), 8, sym("la")], 3]]]
                                        ],
                                        [
                                            sym("ret"),
                                            [sym("if"), [sym("=="), [sym("and"), sym("diff"), sym("mask")], 0], [sym("true")], [None]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("u<="), sym("la"), 16],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("d0"),
                                                sym("i64"),
                                                [
                                                    sym("xor"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 14],
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 14]
                                                ]
                                            ],
                                            [
                                                sym("d1"),
                                                sym("i64"),
                                                [
                                                    sym("xor"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("la")]], 6],
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wb"), sym("la")]], 6]
                                                ]
                                            ]
                                        ],
                                        [sym("ret"), [sym("if"), [sym("=="), [sym("or"), sym("d0"), sym("d1")], 0], [sym("true")], [None]]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("u<="), sym("la"), 32],
                                    [
                                        sym("ret"),
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [
                                                    sym("=="),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 14],
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 14]
                                                ],
                                                [
                                                    sym("=="),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 22],
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 22]
                                                ],
                                                [
                                                    sym("=="),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("la")]], -2],
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wb"), sym("la")]], -2]
                                                ],
                                                [
                                                    sym("=="),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("la")]], 6],
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wb"), sym("la")]], 6]
                                                ]
                                            ],
                                            [sym("true")],
                                            [None]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("k"), sym("i64"), 0], [sym("lim"), sym("i64"), [sym("-"), sym("la"), 8]]],
                                    [
                                        sym("while"),
                                        [sym("u<"), sym("k"), sym("lim")],
                                        [
                                            sym("if"),
                                            [
                                                sym("!="),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("k")]], 14],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wb"), sym("k")]], 14]
                                            ],
                                            [sym("ret"), [None]]
                                        ],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                    ],
                                    [
                                        sym("ret"),
                                        [
                                            sym("if"),
                                            [
                                                sym("=="),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("lim")]], 14],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wb"), sym("lim")]], 14]
                                            ],
                                            [sym("true")],
                                            [None]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("if"), [sym("=="), [sym("and"), [sym("shr"), 98, sym("ta")], 1], 0], [sym("ret"), [None]]],
                    [sym("tailcall"), "rt_equal_slow", sym("a"), sym("b")]
                ]
            ]
        ]
    ]

# Returns M4a core string allocation, indexing, concatenation, downcasing, symbol interning, and number/string conversions.
def xa_air_rt_core_str_routines():
    return [
        [
            sym("routine"),
            "rt_str_alloc_slow",
            [[sym("nbytes"), sym("i64")], [sym("totb"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16]],
                [sym("store"), sym("i64"), sym("pp"), 8, sym("nbytes")],
                [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8], 0],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_str_alloc",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), [sym("-"), sym("nbytes"), 1], 67108863],
                [
                    sym("if"),
                    [sym("=="), sym("nbytes"), 0],
                    [sym("ret"), [sym("data"), "rt_d_empty"]],
                    [
                        sym("if"),
                        [sym("<"), sym("nbytes"), 0],
                        [sym("tailcall"), "rt_prim_oob_val"],
                        [sym("tailcall"), "rt_err_str_big_val"]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("nbytes"), 24], -8]],
                    [sym("cur"), sym("i64"), [sym("hp-get")]],
                    [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), sym("totb")]]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("nxt"), [sym("hl-get")]],
                    [sym("tailcall"), "rt_str_alloc_slow", sym("nbytes"), sym("totb")]
                ],
                [sym("hp-set"), sym("nxt")],
                [
                    sym("let"),
                    [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                    [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16]],
                    [sym("store"), sym("i64"), sym("pp"), 8, sym("nbytes")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_alloc_any",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("u<="), sym("nbytes"), 67108864], [sym("tailcall"), "rt_str_alloc", sym("nbytes")]],
            [sym("if"), [sym("u>"), sym("nbytes"), 536870888], [sym("tailcall"), "rt_prim_oob_val"]],
            [
                sym("tailcall"),
                "rt_str_alloc_slow",
                sym("nbytes"),
                [sym("and"), [sym("+"), sym("nbytes"), 24], -8]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_length",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 2], [sym("tailcall"), "rt_err_not_str_val"]],
                [
                    sym("ret"),
                    [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6], 3]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_char_code_at",
            [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]],
                        [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]]
                    ],
                    [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("slen")]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("slen")]],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("b"),
                                sym("i8"),
                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], [sym("+"), 16, sym("i")]]
                            ]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_append2",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("or"),
                    [
                        sym("!="),
                        [
                            sym("and"),
                            [
                                sym("or"),
                                [sym("xor"), [sym("val->i64"), sym("a")], 2],
                                [sym("xor"), [sym("val->i64"), sym("b")], 2]
                            ],
                            7
                        ],
                        0
                    ],
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                [sym("tailcall"), "rt_str_append2_slow", sym("a"), sym("b")]
            ],
            [
                sym("let"),
                [
                    [
                        sym("la"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 6]
                    ],
                    [
                        sym("lb"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 6]
                    ]
                ],
                [sym("if"), [sym("=="), sym("la"), 0], [sym("ret"), sym("b")]],
                [sym("if"), [sym("=="), sym("lb"), 0], [sym("ret"), sym("a")]],
                [
                    sym("let*"),
                    [
                        [sym("n"), sym("i64"), [sym("+"), sym("la"), sym("lb")]],
                        [sym("cur"), sym("i64"), [sym("hp-get")]],
                        [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("n"), 24], -8]]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u>"), sym("n"), 67108864], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                        [sym("tailcall"), "rt_str_append2_slow", sym("a"), sym("b")]
                    ],
                    [sym("hp-set"), sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("cur")],
                        0,
                        [sym("or"), [sym("shl"), [sym("-"), sym("nxt"), sym("cur")], 8], 16]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8, sym("n")],
                    [
                        sym("if"),
                        [sym("u<="), sym("la"), 16],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u<"), sym("la"), 8],
                                [
                                    sym("if"),
                                    [sym("u<"), sym("la"), 4],
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("la"), 2],
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            [sym("i64->ptr"), sym("cur")],
                                            16,
                                            [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 14]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i16"),
                                                [sym("i64->ptr"), sym("cur")],
                                                16,
                                                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 14]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i16"),
                                                [sym("i64->ptr"), [sym("+"), sym("cur"), sym("la")]],
                                                14,
                                                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], sym("la")]], 12]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i32"),
                                            [sym("i64->ptr"), sym("cur")],
                                            16,
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 14]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("cur"), sym("la")]],
                                            12,
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], sym("la")]], 10]
                                        ]
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("cur")],
                                        16,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 14]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("cur"), sym("la")]],
                                        8,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], sym("la")]], 6]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("db"), sym("i64"), [sym("+"), sym("cur"), sym("la")]]],
                                [
                                    sym("if"),
                                    [sym("u<="), sym("lb"), 16],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("lb"), 8],
                                            [
                                                sym("if"),
                                                [sym("u<"), sym("lb"), 4],
                                                [
                                                    sym("if"),
                                                    [sym("u<"), sym("lb"), 2],
                                                    [
                                                        sym("store"),
                                                        sym("i8"),
                                                        [sym("i64->ptr"), sym("db")],
                                                        16,
                                                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("store"),
                                                            sym("i16"),
                                                            [sym("i64->ptr"), sym("db")],
                                                            16,
                                                            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                                        ],
                                                        [
                                                            sym("store"),
                                                            sym("i16"),
                                                            [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                                                            14,
                                                            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 12]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("store"),
                                                        sym("i32"),
                                                        [sym("i64->ptr"), sym("db")],
                                                        16,
                                                        [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                                    ],
                                                    [
                                                        sym("store"),
                                                        sym("i32"),
                                                        [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                                                        12,
                                                        [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 10]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("db")],
                                                    16,
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                                ],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                                                    8,
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 6]
                                                ]
                                            ]
                                        ],
                                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                                    ]
                                ],
                                [sym("tailcall"), "rt_str_fill_at", sym("cur"), sym("db"), [sym("val->i64"), sym("b")], sym("lb")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u<="), sym("lb"), 16],
                        [
                            sym("let"),
                            [[sym("db"), sym("i64"), [sym("+"), sym("cur"), sym("la")]]],
                            [
                                sym("if"),
                                [sym("u<"), sym("lb"), 8],
                                [
                                    sym("if"),
                                    [sym("u<"), sym("lb"), 4],
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("lb"), 2],
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            [sym("i64->ptr"), sym("db")],
                                            16,
                                            [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i16"),
                                                [sym("i64->ptr"), sym("db")],
                                                16,
                                                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i16"),
                                                [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                                                14,
                                                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 12]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i32"),
                                            [sym("i64->ptr"), sym("db")],
                                            16,
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                                            12,
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 10]
                                        ]
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("db")],
                                        16,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                                        8,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 6]
                                    ]
                                ]
                            ],
                            [sym("tailcall"), "rt_str_fill_at", sym("cur"), sym("cur"), [sym("val->i64"), sym("a")], sym("la")]
                        ]
                    ],
                    [
                        sym("tailcall"),
                        "rt_str_fill2",
                        sym("cur"),
                        [sym("val->i64"), sym("a")],
                        sym("la"),
                        [sym("val->i64"), sym("b")],
                        sym("lb")
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_fill2",
            [
                [sym("dst"), sym("i64")],
                [sym("wa"), sym("i64")],
                [sym("la"), sym("i64")],
                [sym("wb"), sym("i64")],
                [sym("lb"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>="), sym("la"), 64],
                [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("dst"), 16]],
                    [sym("i64->ptr"), [sym("+"), sym("wa"), 14]],
                    sym("la")
                ],
                [
                    sym("let"),
                    [[sym("off"), sym("i64"), 8], [sym("lim"), sym("i64"), [sym("-"), sym("la"), 8]]],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("dst")],
                        16,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 14]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("dst"), sym("la")]],
                        8,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("la")]], 6]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("off"), sym("lim")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]],
                            16,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("off")]], 14]
                        ],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                    ]
                ]
            ],
            [
                sym("tailcall"),
                "rt_str_fill_at",
                sym("dst"),
                [sym("+"), sym("dst"), sym("la")],
                sym("wb"),
                sym("lb")
            ]
        ],
        [
            sym("routine"),
            "rt_str_append2_slow",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                    [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wa"), 7], 2], [sym("!="), [sym("and"), sym("wb"), 7], 2]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2]], 8]],
                        [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 2]], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("la"), 0],
                        [sym("progn"), [sym("call-void"), "rt_sb_charge", 1], [sym("ret"), sym("b")]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("lb"), 0],
                        [sym("progn"), [sym("call-void"), "rt_sb_charge", 1], [sym("ret"), sym("a")]]
                    ],
                    [sym("call-void"), "rt_sb_charge", [sym("+"), 1, [sym("shr"), [sym("+"), sym("la"), sym("lb")], 6]]],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("la"), sym("lb")]]],
                            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]],
                            [sym("oa"), sym("i64"), [sym("-"), [sym("val->i64"), sym("a")], 2]],
                            [sym("ob"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 2]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("la"), 64],
                            [
                                sym("let"),
                                [
                                    [sym("da"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("oo"), 16]]],
                                    [sym("sa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("oa"), 16]]],
                                    [sym("k"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("k"), 8], sym("la")],
                                    [sym("store"), sym("i64"), sym("da"), sym("k"), [sym("load"), sym("i64"), sym("sa"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("la")],
                                    [sym("store"), sym("i8"), sym("da"), sym("k"), [sym("load"), sym("i8"), sym("sa"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                [sym("i64->ptr"), [sym("+"), sym("oa"), 16]],
                                sym("la")
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("lb"), 64],
                            [
                                sym("let"),
                                [
                                    [sym("db"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("la")]]],
                                    [sym("sb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ob"), 16]]],
                                    [sym("k"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("k"), 8], sym("lb")],
                                    [sym("store"), sym("i64"), sym("db"), sym("k"), [sym("load"), sym("i64"), sym("sb"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("lb")],
                                    [sym("store"), sym("i8"), sym("db"), sym("k"), [sym("load"), sym("i8"), sym("sb"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("la")]],
                                [sym("i64->ptr"), [sym("+"), sym("ob"), 16]],
                                sym("lb")
                            ]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_append",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_variadic_string_append", [None], sym("argc"), [sym("ptr->i64"), sym("argv")]]
            ],
            [
                sym("let"),
                [[sym("tot"), sym("i64"), 0], [sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("let"),
                        [[sym("ws"), sym("i64"), [sym("val->i64"), [sym("loadx"), sym("val"), sym("argv"), sym("i"), 8, 0]]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("ws"), 7], 2],
                            [sym("tailcall"), "rt_variadic_string_append", [None], sym("argc"), [sym("ptr->i64"), sym("argv")]]
                        ],
                        [
                            sym("set!"),
                            sym("tot"),
                            [sym("+"), sym("tot"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tot"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("let*"),
                    [
                        [sym("cur"), sym("i64"), [sym("hp-get")]],
                        [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("tot"), 24], -8]]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u>"), sym("tot"), 67108864], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                        [sym("tailcall"), "rt_variadic_string_append", [None], sym("argc"), [sym("ptr->i64"), sym("argv")]]
                    ],
                    [sym("hp-set"), sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("cur")],
                        0,
                        [sym("or"), [sym("shl"), [sym("-"), sym("nxt"), sym("cur")], 8], 16]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8, sym("tot")],
                    [sym("tailcall"), "rt_str_append_fill", sym("cur"), sym("argc"), [sym("ptr->i64"), sym("argv")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_append_fill",
            [[sym("dst"), sym("i64")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("dw"), sym("i64"), sym("dst")], [sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("ws"),
                                sym("i64"),
                                [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]]
                            ],
                            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("n"), 0],
                            [
                                sym("if"),
                                [sym("u<="), sym("n"), 16],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("n"), 8],
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("n"), 4],
                                            [
                                                sym("if"),
                                                [sym("u<"), sym("n"), 2],
                                                [
                                                    sym("store"),
                                                    sym("i8"),
                                                    [sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ws")], 14]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("store"),
                                                        sym("i16"),
                                                        [sym("i64->ptr"), sym("dw")],
                                                        16,
                                                        [sym("load"), sym("i16"), [sym("i64->ptr"), sym("ws")], 14]
                                                    ],
                                                    [
                                                        sym("store"),
                                                        sym("i16"),
                                                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                                        14,
                                                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("n")]], 12]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("store"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ws")], 14]
                                                ],
                                                [
                                                    sym("store"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                                    12,
                                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("n")]], 10]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("dw")],
                                                16,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 14]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                                8,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("n")]], 6]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("dw"), [sym("+"), sym("dw"), sym("n")]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("off"), sym("i64"), 8], [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8]]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("dw")],
                                        16,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 14]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                        8,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("n")]], 6]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("u<"), sym("off"), sym("lim")],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("dw"), sym("off")]],
                                            16,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("off")]], 14]
                                        ],
                                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                                    ],
                                    [sym("set!"), sym("dw"), [sym("+"), sym("dw"), [sym("+"), sym("lim"), 8]]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_variadic_string_append",
            [[sym("args"), sym("val")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_sb_charge", [sym("+"), 1, sym("argc")]],
            [
                sym("let"),
                [[sym("av"), sym("i64"), sym("argv")], [sym("tot"), sym("i64"), 0], [sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("let*"),
                        [
                            [sym("s"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]],
                            [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("ws"), 7], 2],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym(">"), sym("argc"), 1030],
                                    [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_efs_sapp"], sym("ws")],
                                    [sym("call-void"), "rt_err_not_str"]
                                ],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("tot"),
                            [sym("+"), sym("tot"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tot"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("call-void"),
                    "rt_sb_charge",
                    [sym("shr"), [sym("if"), [sym("u>"), sym("tot"), 67108864], 67108864, sym("tot")], 6]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
                        [sym("dst_off"), sym("i64"), 0],
                        [sym("j"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("argc")],
                        [
                            sym("let*"),
                            [
                                [sym("s"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]],
                                [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8]],
                                [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("slen"), 0],
                                [
                                    sym("if"),
                                    [sym("<"), sym("slen"), 64],
                                    [
                                        sym("let"),
                                        [
                                            [sym("da"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("dst_off")]]],
                                            [sym("sa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]]],
                                            [sym("k"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("<="), [sym("+"), sym("k"), 8], sym("slen")],
                                            [sym("store"), sym("i64"), sym("da"), sym("k"), [sym("load"), sym("i64"), sym("sa"), sym("k")]],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("slen")],
                                            [sym("store"), sym("i8"), sym("da"), sym("k"), [sym("load"), sym("i8"), sym("sa"), sym("k")]],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                        ]
                                    ],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("dst_off")]],
                                        [sym("i64->ptr"), [sym("+"), sym("os"), 16]],
                                        sym("slen")
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("dst_off"), [sym("+"), sym("dst_off"), sym("slen")]],
                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                        ]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_join",
            [[sym("lst"), sym("val")], [sym("sep"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("sep")], 7], 2],
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                [sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
            ],
            [
                sym("let"),
                [
                    [sym("c"), sym("i64"), [sym("val->i64"), sym("lst")]],
                    [sym("cnt"), sym("i64"), 0],
                    [sym("sum"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), sym("c"), 7], 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("we"),
                                sym("i64"),
                                [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 7]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("we"), 7], 2],
                            [sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
                        ],
                        [
                            sym("set!"),
                            sym("sum"),
                            [sym("+"), sym("sum"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("we")], 6]]
                        ],
                        [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                        [
                            sym("set!"),
                            sym("c"),
                            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 15]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("c"), 7],
                    [sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
                ],
                [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("if"),
                    [sym("=="), sym("cnt"), 1],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("lst")]], 7]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("tot"),
                            sym("i64"),
                            [
                                sym("+"),
                                sym("sum"),
                                [
                                    sym("*"),
                                    [sym("-"), sym("cnt"), 1],
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("sep")]], 6]
                                ]
                            ]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("tot"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                    [
                        sym("let*"),
                        [
                            [sym("cur"), sym("i64"), [sym("hp-get")]],
                            [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("tot"), 24], -8]]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("u>"), sym("tot"), 67108864], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                            [sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("cur")],
                            0,
                            [sym("or"), [sym("shl"), [sym("-"), sym("nxt"), sym("cur")], 8], 16]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8, sym("tot")],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("sep")]], 6], 0],
                            [sym("tailcall"), "rt_str_join_fill0", sym("cur"), [sym("val->i64"), sym("lst")]]
                        ],
                        [
                            sym("tailcall"),
                            "rt_str_join_fill",
                            sym("cur"),
                            [sym("val->i64"), sym("lst")],
                            [sym("val->i64"), sym("sep")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_join_fill0",
            [[sym("dst"), sym("i64")], [sym("c"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                    [sym("cv"), sym("val"), [sym("i64->val"), sym("c")]]
                ],
                [
                    sym("while"),
                    [sym("!="), [sym("val->i64"), sym("cv")], 7],
                    [
                        sym("let"),
                        [[sym("wv"), sym("val"), [sym("load"), sym("val"), sym("cv"), 7]]],
                        [
                            sym("if"),
                            [sym("u<="), [sym("load"), sym("i64"), sym("wv"), 6], 16],
                            [
                                sym("let"),
                                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("wv"), 6]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("n"), 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("n"), 8],
                                            [
                                                sym("if"),
                                                [sym("u<"), sym("n"), 4],
                                                [
                                                    sym("if"),
                                                    [sym("u<"), sym("n"), 2],
                                                    [sym("store"), sym("i8"), sym("dp"), 16, [sym("load"), sym("i8"), sym("wv"), 14]],
                                                    [
                                                        sym("progn"),
                                                        [sym("store"), sym("i16"), sym("dp"), 16, [sym("load"), sym("i16"), sym("wv"), 14]],
                                                        [
                                                            sym("store"),
                                                            sym("i16"),
                                                            [sym("ptr+"), sym("dp"), sym("n")],
                                                            14,
                                                            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")]], 12]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i32"), sym("dp"), 16, [sym("load"), sym("i32"), sym("wv"), 14]],
                                                    [
                                                        sym("store"),
                                                        sym("i32"),
                                                        [sym("ptr+"), sym("dp"), sym("n")],
                                                        12,
                                                        [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")]], 10]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), sym("dp"), 16, [sym("load"), sym("i64"), sym("wv"), 14]],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("ptr+"), sym("dp"), sym("n")],
                                                    8,
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")]], 6]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), sym("n")]]
                                    ]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("wv"), 6]],
                                    [sym("off"), sym("i64"), 8],
                                    [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8]]
                                ],
                                [sym("store"), sym("i64"), sym("dp"), 16, [sym("load"), sym("i64"), sym("wv"), 14]],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("ptr+"), sym("dp"), sym("n")],
                                    8,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")]], 6]
                                ],
                                [
                                    sym("while"),
                                    [sym("u<"), sym("off"), sym("lim")],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("ptr+"), sym("dp"), sym("off")],
                                        16,
                                        [
                                            sym("load"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("off")]],
                                            14
                                        ]
                                    ],
                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                                ],
                                [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), [sym("+"), sym("lim"), 8]]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cv"), [sym("load"), sym("val"), sym("cv"), 15]]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_str_join_fill",
            [[sym("dst"), sym("i64")], [sym("c"), sym("i64")], [sym("wsep"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("dw"), sym("i64"), sym("dst")]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let*"),
                        [
                            [
                                sym("we"),
                                sym("i64"),
                                [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 7]]
                            ],
                            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("we")], 6]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("n"), 0],
                            [
                                sym("if"),
                                [sym("u<="), sym("n"), 16],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("n"), 8],
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("n"), 4],
                                            [
                                                sym("if"),
                                                [sym("u<"), sym("n"), 2],
                                                [
                                                    sym("store"),
                                                    sym("i8"),
                                                    [sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    [sym("load"), sym("i8"), [sym("i64->ptr"), sym("we")], 14]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("store"),
                                                        sym("i16"),
                                                        [sym("i64->ptr"), sym("dw")],
                                                        16,
                                                        [sym("load"), sym("i16"), [sym("i64->ptr"), sym("we")], 14]
                                                    ],
                                                    [
                                                        sym("store"),
                                                        sym("i16"),
                                                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                                        14,
                                                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("n")]], 12]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("store"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    [sym("load"), sym("i32"), [sym("i64->ptr"), sym("we")], 14]
                                                ],
                                                [
                                                    sym("store"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                                    12,
                                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("n")]], 10]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("dw")],
                                                16,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("we")], 14]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                                8,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("n")]], 6]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("dw"), [sym("+"), sym("dw"), sym("n")]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("off"), sym("i64"), 8], [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8]]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("dw")],
                                        16,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("we")], 14]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                                        8,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("n")]], 6]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("u<"), sym("off"), sym("lim")],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("dw"), sym("off")]],
                                            16,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("off")]], 14]
                                        ],
                                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                                    ],
                                    [sym("set!"), sym("dw"), [sym("+"), sym("dw"), [sym("+"), sym("lim"), 8]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("c"),
                        [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 15]]
                    ],
                    [sym("if"), [sym("=="), sym("c"), 7], [sym("break")]],
                    [
                        sym("let"),
                        [[sym("sl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsep")], 6]]],
                        [
                            sym("if"),
                            [sym("u<="), sym("sl"), 16],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("u<"), sym("sl"), 8],
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("sl"), 4],
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("sl"), 2],
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                [sym("i64->ptr"), sym("dw")],
                                                16,
                                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("wsep")], 14]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("store"),
                                                    sym("i16"),
                                                    [sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    [sym("load"), sym("i16"), [sym("i64->ptr"), sym("wsep")], 14]
                                                ],
                                                [
                                                    sym("store"),
                                                    sym("i16"),
                                                    [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                                                    14,
                                                    [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("sl")]], 12]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i32"),
                                                [sym("i64->ptr"), sym("dw")],
                                                16,
                                                [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wsep")], 14]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i32"),
                                                [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                                                12,
                                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("sl")]], 10]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("dw")],
                                            16,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsep")], 14]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                                            8,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("sl")]], 6]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("dw"), [sym("+"), sym("dw"), sym("sl")]]
                            ],
                            [
                                sym("let"),
                                [[sym("off"), sym("i64"), 8], [sym("lim"), sym("i64"), [sym("-"), sym("sl"), 8]]],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("dw")],
                                    16,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsep")], 14]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                                    8,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("sl")]], 6]
                                ],
                                [
                                    sym("while"),
                                    [sym("u<"), sym("off"), sym("lim")],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("off")]],
                                        16,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("off")]], 14]
                                    ],
                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                                ],
                                [sym("set!"), sym("dw"), [sym("+"), sym("dw"), [sym("+"), sym("lim"), 8]]]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_string_join_slow",
            [[sym("lst"), sym("val")], [sym("sep"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("wsep"), sym("i64"), [sym("val->i64"), sym("sep")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wsep"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [sym("call-void"), "rt_sb_charge", 1],
                [
                    sym("let"),
                    [
                        [sym("cur"), sym("val"), sym("lst")],
                        [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                        [sym("cnt"), sym("i64"), 0],
                        [sym("sum"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                        [sym("if"), [sym("=="), sym("sb"), 2], [sym("call-void"), "rt_sb_charge", 1]],
                        [
                            sym("let*"),
                            [
                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]]],
                                [sym("el"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8]],
                                [sym("we"), sym("i64"), [sym("val->i64"), sym("el")]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("we"), 7], 2],
                                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let"),
                                [[sym("elen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("we"), 2]], 8]]],
                                [sym("set!"), sym("sum"), [sym("+"), sym("sum"), sym("elen")]],
                                [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                                [sym("set!"), sym("cur"), [sym("load"), sym("val"), sym("cp"), 16]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("val->i64"), sym("cur")], 7],
                        [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
                    ],
                    [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                    [
                        sym("if"),
                        [sym("=="), sym("cnt"), 1],
                        [
                            sym("ret"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("lst")], 1]], 8]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("seplen"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("sep")], 2]], 8]
                            ],
                            [
                                sym("tot"),
                                sym("i64"),
                                [sym("+"), sym("sum"), [sym("*"), [sym("-"), sym("cnt"), 1], sym("seplen")]]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("tot"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                        [
                            sym("if"),
                            [sym("=="), sym("sb"), 2],
                            [
                                sym("call-void"),
                                "rt_sb_charge",
                                [sym("shr"), [sym("if"), [sym("u>"), sym("tot"), 67108864], 67108864, sym("tot")], 6]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
                                [sym("dst_off"), sym("i64"), 0],
                                [sym("c2"), sym("val"), sym("lst")],
                                [sym("fst"), sym("i64"), 1]
                            ],
                            [
                                sym("while"),
                                [sym("=="), [sym("and"), [sym("val->i64"), sym("c2")], 7], 1],
                                [
                                    sym("if"),
                                    [sym("=="), sym("fst"), 0],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("sep")], 2]],
                                            [sym("sl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8]],
                                            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym(">"), sym("sl"), 0],
                                            [
                                                sym("memcpy"),
                                                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("dst_off")]],
                                                [sym("i64->ptr"), [sym("+"), sym("os"), 16]],
                                                sym("sl")
                                            ]
                                        ],
                                        [sym("set!"), sym("dst_off"), [sym("+"), sym("dst_off"), sym("sl")]]
                                    ]
                                ],
                                [sym("set!"), sym("fst"), 0],
                                [
                                    sym("let*"),
                                    [
                                        [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]]],
                                        [sym("el"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8]],
                                        [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16]],
                                        [sym("oe"), sym("i64"), [sym("-"), [sym("val->i64"), sym("el")], 2]],
                                        [sym("el_len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oe")], 8]],
                                        [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("el_len"), 0],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("dst_off")]],
                                            [sym("i64->ptr"), [sym("+"), sym("oe"), 16]],
                                            sym("el_len")
                                        ]
                                    ],
                                    [sym("set!"), sym("dst_off"), [sym("+"), sym("dst_off"), sym("el_len")]],
                                    [sym("set!"), sym("c2"), sym("tl")]
                                ]
                            ],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_substring",
            [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("or"),
                    [
                        sym("!="),
                        [
                            sym("and"),
                            [
                                sym("or"),
                                [sym("xor"), [sym("val->i64"), sym("s")], 2],
                                [sym("or"), [sym("val->i64"), sym("start")], [sym("val->i64"), sym("end")]]
                            ],
                            7
                        ],
                        0
                    ],
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                [sym("tailcall"), "rt_substring_slow", sym("s"), sym("start"), sym("end")]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("slen"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("s")]], 6]
                    ],
                    [sym("si"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("start")], 3]],
                    [sym("ei"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("end")], 3]]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("si"), sym("slen")],
                    [
                        sym("if"),
                        [sym("<"), sym("si"), 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("si"), [sym("+"), sym("si"), sym("slen")]],
                            [sym("if"), [sym("<"), sym("si"), 0], [sym("set!"), sym("si"), 0]]
                        ],
                        [sym("set!"), sym("si"), sym("slen")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("ei"), sym("slen")],
                    [
                        sym("if"),
                        [sym("<"), sym("ei"), 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("ei"), [sym("+"), sym("ei"), sym("slen")]],
                            [sym("if"), [sym("<"), sym("ei"), 0], [sym("set!"), sym("ei"), 0]]
                        ],
                        [sym("set!"), sym("ei"), sym("slen")]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("-"), sym("ei"), sym("si")]]],
                    [sym("if"), [sym("<="), sym("n"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                    [sym("if"), [sym("=="), sym("n"), sym("slen")], [sym("ret"), sym("s")]],
                    [
                        sym("let*"),
                        [
                            [sym("cur"), sym("i64"), [sym("hp-get")]],
                            [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("n"), 24], -8]]],
                            [sym("w"), sym("i64"), [sym("+"), [sym("val->i64"), sym("s")], sym("si")]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("u>"), sym("n"), 67108864], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                            [sym("tailcall"), "rt_substring_slow", sym("s"), sym("start"), sym("end")]
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("cur")],
                            0,
                            [sym("or"), [sym("shl"), [sym("-"), sym("nxt"), sym("cur")], 8], 16]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8, sym("n")],
                        [
                            sym("if"),
                            [sym("u<="), sym("n"), 16],
                            [
                                sym("if"),
                                [sym("u<"), sym("n"), 8],
                                [
                                    sym("if"),
                                    [sym("u<"), sym("n"), 4],
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("n"), 2],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                [sym("i64->ptr"), sym("cur")],
                                                16,
                                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("w")], 14]
                                            ],
                                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i16"),
                                                [sym("i64->ptr"), sym("cur")],
                                                16,
                                                [sym("load"), sym("i16"), [sym("i64->ptr"), sym("w")], 14]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i16"),
                                                [sym("i64->ptr"), [sym("+"), sym("cur"), sym("n")]],
                                                14,
                                                [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 12]
                                            ],
                                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                                        ]
                                    ],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i32"),
                                            [sym("i64->ptr"), sym("cur")],
                                            16,
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), sym("w")], 14]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("cur"), sym("n")]],
                                            12,
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 10]
                                        ],
                                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("cur")],
                                        16,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("cur"), sym("n")]],
                                        8,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 6]
                                    ],
                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                                ]
                            ]
                        ],
                        [sym("tailcall"), "rt_str_fill_long", sym("cur"), sym("w"), sym("n")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_fill_long",
            [[sym("dst"), sym("i64")], [sym("w"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>="), sym("n"), 64],
                [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("dst"), 16]],
                    [sym("i64->ptr"), [sym("+"), sym("w"), 14]],
                    sym("n")
                ],
                [
                    sym("let"),
                    [[sym("off"), sym("i64"), 8], [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8]]],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("dst")],
                        16,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("dst"), sym("n")]],
                        8,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 6]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("off"), sym("lim")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]],
                            16,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("off")]], 14]
                        ],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                    ]
                ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2]]]
        ],
        [
            sym("routine"),
            "rt_str_fill_at",
            [[sym("dst"), sym("i64")], [sym("d"), sym("i64")], [sym("w"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u<="), sym("n"), 16],
                [
                    sym("if"),
                    [sym("u<"), sym("n"), 8],
                    [
                        sym("if"),
                        [sym("u<"), sym("n"), 4],
                        [
                            sym("if"),
                            [sym("u<"), sym("n"), 2],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("d")],
                                16,
                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("w")], 14]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i16"),
                                    [sym("i64->ptr"), sym("d")],
                                    16,
                                    [sym("load"), sym("i16"), [sym("i64->ptr"), sym("w")], 14]
                                ],
                                [
                                    sym("store"),
                                    sym("i16"),
                                    [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
                                    14,
                                    [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 12]
                                ]
                            ]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("d")],
                                16,
                                [sym("load"), sym("i32"), [sym("i64->ptr"), sym("w")], 14]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
                                12,
                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 10]
                            ]
                        ]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("d")],
                            16,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
                            8,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 6]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("n"), 64],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("d"), 16]],
                        [sym("i64->ptr"), [sym("+"), sym("w"), 14]],
                        sym("n")
                    ],
                    [
                        sym("let"),
                        [[sym("off"), sym("i64"), 8], [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8]]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("d")],
                            16,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
                            8,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 6]
                        ],
                        [
                            sym("while"),
                            [sym("u<"), sym("off"), sym("lim")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("d"), sym("off")]],
                                16,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("off")]], 14]
                            ],
                            [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                        ]
                    ]
                ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2]]]
        ],
        [
            sym("routine"),
            "rt_substring_slow",
            [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("w1"), sym("i64"), [sym("val->i64"), sym("start")]],
                    [sym("w2"), sym("i64"), [sym("val->i64"), sym("end")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("w1"), 7], 0], [sym("!="), [sym("and"), sym("w2"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]],
                        [sym("si"), sym("i64"), [sym("sar"), sym("w1"), 3]],
                        [sym("ei"), sym("i64"), [sym("sar"), sym("w2"), 3]]
                    ],
                    [sym("if"), [sym("<"), sym("si"), 0], [sym("set!"), sym("si"), [sym("+"), sym("si"), sym("slen")]]],
                    [sym("if"), [sym("<"), sym("si"), 0], [sym("set!"), sym("si"), 0]],
                    [sym("if"), [sym(">"), sym("si"), sym("slen")], [sym("set!"), sym("si"), sym("slen")]],
                    [sym("if"), [sym("<"), sym("ei"), 0], [sym("set!"), sym("ei"), [sym("+"), sym("ei"), sym("slen")]]],
                    [sym("if"), [sym("<"), sym("ei"), 0], [sym("set!"), sym("ei"), 0]],
                    [sym("if"), [sym(">"), sym("ei"), sym("slen")], [sym("set!"), sym("ei"), sym("slen")]],
                    [
                        sym("let"),
                        [[sym("sub_len"), sym("i64"), [sym("-"), sym("ei"), sym("si")]]],
                        [
                            sym("if"),
                            [sym("<="), sym("sub_len"), 0],
                            [sym("progn"), [sym("call-void"), "rt_sb_charge", 1], [sym("ret"), [sym("data"), "rt_d_empty"]]]
                        ],
                        [sym("call-void"), "rt_sb_charge", [sym("+"), 1, [sym("shr"), sym("sub_len"), 6]]],
                        [sym("if"), [sym("=="), sym("sub_len"), sym("slen")], [sym("ret"), sym("s")]],
                        [
                            sym("let*"),
                            [
                                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("sub_len")]],
                                [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]],
                                [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("os"), 16], sym("si")]],
                                sym("sub_len")
                            ],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_string_downcase_slow",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]]
                ],
                [sym("call-void"), "rt_sb_charge", [sym("+"), 1, [sym("shr"), sym("slen"), 6]]],
                [sym("if"), [sym("=="), sym("slen"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("let"),
                    [
                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2], 16]]],
                        [sym("m80"), sym("i64"), -9187201950435737472],
                        [sym("c3f"), sym("i64"), 4557430888798830399],
                        [sym("c25"), sym("i64"), 2676586395008836901],
                        [sym("has_up"), sym("i64"), 0],
                        [sym("si"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("si"), 8], sym("slen")],
                        [
                            sym("let"),
                            [[sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), sym("si")]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("w"), sym("m80")], 0],
                                [
                                    sym("if"),
                                    [
                                        sym("!="),
                                        [
                                            sym("and"),
                                            [sym("xor"), [sym("+"), sym("w"), sym("c3f")], [sym("+"), sym("w"), sym("c25")]],
                                            sym("m80")
                                        ],
                                        0
                                    ],
                                    [sym("progn"), [sym("set!"), sym("has_up"), 1], [sym("break")]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("e8"), sym("i64"), [sym("+"), sym("si"), 8]], [sym("j"), sym("i64"), sym("si")]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("j"), sym("e8")],
                                        [
                                            sym("let"),
                                            [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("j")]]]],
                                            [
                                                sym("if"),
                                                [sym("u<"), [sym("-"), sym("c"), 65], 26],
                                                [sym("progn"), [sym("set!"), sym("has_up"), 1], [sym("break")]]
                                            ]
                                        ],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                    ],
                                    [sym("if"), [sym("!="), sym("has_up"), 0], [sym("break")]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("si"), [sym("+"), sym("si"), 8]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("has_up"), 0],
                        [
                            sym("while"),
                            [sym("<"), sym("si"), sym("slen")],
                            [
                                sym("let"),
                                [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("si")]]]],
                                [
                                    sym("if"),
                                    [sym("u<"), [sym("-"), sym("c"), 65], 26],
                                    [sym("progn"), [sym("set!"), sym("has_up"), 1], [sym("break")]]
                                ]
                            ],
                            [sym("set!"), sym("si"), [sym("+"), sym("si"), 1]]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("has_up"), 0], [sym("ret"), sym("s")]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("slen")]],
                        [sym("oo"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                        [sym("os"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]],
                        [sym("m80"), sym("i64"), -9187201950435737472],
                        [sym("c3f"), sym("i64"), 4557430888798830399],
                        [sym("c25"), sym("i64"), 2676586395008836901],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("i"), 8], sym("slen")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("w"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("os"), sym("i")]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("w"), sym("m80")], 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("up"),
                                            sym("i64"),
                                            [
                                                sym("and"),
                                                [sym("xor"), [sym("+"), sym("w"), sym("c3f")], [sym("+"), sym("w"), sym("c25")]],
                                                sym("m80")
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("oo"), sym("i")]],
                                        0,
                                        [sym("or"), sym("w"), [sym("shr"), sym("up"), 2]]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("e8"), sym("i64"), [sym("+"), sym("i"), 8]], [sym("j"), sym("i64"), sym("i")]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("j"), sym("e8")],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("c"),
                                                    sym("i64"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("os")], sym("j")]]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("u<"), [sym("-"), sym("c"), 65], 26],
                                                [sym("set!"), sym("c"), [sym("+"), sym("c"), 32]]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i8"),
                                                [sym("i64->ptr"), sym("oo")],
                                                sym("j"),
                                                [sym("trunc"), sym("i8"), sym("c")]
                                            ],
                                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 8]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("c"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("os")], sym("i")]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("u<"), [sym("-"), sym("c"), 65], 26],
                                [sym("set!"), sym("c"), [sym("+"), sym("c"), 32]]
                            ],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("oo")],
                                sym("i"),
                                [sym("trunc"), sym("i8"), sym("c")]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_downcase",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_err_not_str_val"]],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("tailcall"), "rt_string_downcase_slow", sym("s")]
                ],
                [
                    sym("let"),
                    [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]],
                    [sym("if"), [sym("=="), sym("slen"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                    [
                        sym("let"),
                        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]], [sym("w"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym("u<="), sym("slen"), 8],
                            [
                                sym("set!"),
                                sym("w"),
                                [
                                    sym("and"),
                                    [sym("load"), sym("i64"), sym("sp"), 0],
                                    [sym("shr"), -1, [sym("shl"), [sym("-"), 8, sym("slen")], 3]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("si"), sym("i64"), 0], [sym("lim"), sym("i64"), [sym("-"), sym("slen"), 8]]],
                                [
                                    sym("while"),
                                    [sym("u<"), sym("si"), sym("lim")],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("cw"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), sym("si")]],
                                            [sym("lo"), sym("i64"), [sym("and"), sym("cw"), 9187201950435737471]]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("!="),
                                                [
                                                    sym("and"),
                                                    [
                                                        sym("and"),
                                                        [sym("xor"), [sym("+"), sym("lo"), 4557430888798830399], [sym("+"), sym("lo"), 2676586395008836901]],
                                                        [sym("xor"), sym("cw"), -1]
                                                    ],
                                                    -9187201950435737472
                                                ],
                                                0
                                            ],
                                            [sym("tailcall"), "rt_string_downcase_slow", sym("s")]
                                        ]
                                    ],
                                    [sym("set!"), sym("si"), [sym("+"), sym("si"), 8]]
                                ],
                                [sym("set!"), sym("w"), [sym("load"), sym("i64"), sym("sp"), sym("lim")]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("lo"), sym("i64"), [sym("and"), sym("w"), 9187201950435737471]]],
                            [
                                sym("if"),
                                [
                                    sym("!="),
                                    [
                                        sym("and"),
                                        [
                                            sym("and"),
                                            [sym("xor"), [sym("+"), sym("lo"), 4557430888798830399], [sym("+"), sym("lo"), 2676586395008836901]],
                                            [sym("xor"), sym("w"), -1]
                                        ],
                                        -9187201950435737472
                                    ],
                                    0
                                ],
                                [sym("tailcall"), "rt_string_downcase_slow", sym("s")]
                            ]
                        ],
                        [sym("ret"), sym("s")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_ref",
            [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]],
                        [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]]
                    ],
                    [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("slen")]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("slen")]],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 1]],
                            [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]],
                            [
                                sym("b"),
                                sym("i8"),
                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("i")]
                            ]
                        ],
                        [sym("store"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("oo"), 16]], 0, sym("b")],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_char_code",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 2], [sym("tailcall"), "rt_err_not_str_val"]],
                [
                    sym("let"),
                    [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6]]],
                    [sym("if"), [sym("<="), sym("slen"), 0], [sym("ret"), [sym("i64->val"), 0]]],
                    [
                        sym("let"),
                        [[sym("b"), sym("i8"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("w")], 14]]],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_symbol_to_string",
            [[sym("sym"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("sym")]]],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("-"), sym("w"), 3], 7], 0],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("w")], 5]]
                ],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [sym("data"), "rt_d_nil"]]],
                [
                    sym("if"),
                    [sym("=="), sym("w"), [sym("val->i64"), [sym("true")]]],
                    [sym("ret"), [sym("data"), "rt_d_t"]]
                ],
                [sym("tailcall"), "rt_err_type_val"]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_to_symbol",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("os"), sym("i64"), [sym("-"), sym("ws"), 2]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("slen"), 1],
                        [
                            sym("let"),
                            [
                                [
                                    sym("c0"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], 0]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("c0"), 116], [sym("=="), sym("c0"), 84]],
                                [
                                    sym("let"),
                                    [[sym("tv"), sym("i64"), [sym("val->i64"), [sym("true")]]]],
                                    [sym("if"), [sym("!="), sym("tv"), 7], [sym("ret"), [sym("i64->val"), sym("tv")]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("h"), sym("i64"), -3750763034362895579], [sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("slen")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("c"),
                                        sym("i64"),
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("i")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("c"), 65], [sym("<="), sym("c"), 90]],
                                    [sym("set!"), sym("c"), [sym("+"), sym("c"), 32]]
                                ],
                                [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("c")], 1099511628211]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("h")],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("nv"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cur")], 8]],
                                            [sym("no"), sym("i64"), [sym("-"), [sym("val->i64"), sym("nv")], 2]],
                                            [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("nl"), sym("slen")],
                                            [
                                                sym("let"),
                                                [[sym("eq_p"), sym("i64"), 1], [sym("k"), sym("i64"), 0]],
                                                [
                                                    sym("while"),
                                                    [sym("<"), sym("k"), sym("slen")],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("c1"),
                                                                sym("i64"),
                                                                [
                                                                    sym("zext"),
                                                                    sym("i64"),
                                                                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("k")]
                                                                ]
                                                            ],
                                                            [
                                                                sym("c2"),
                                                                sym("i64"),
                                                                [
                                                                    sym("zext"),
                                                                    sym("i64"),
                                                                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("no"), 16]], sym("k")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("and"), [sym(">="), sym("c1"), 65], [sym("<="), sym("c1"), 90]],
                                                            [sym("set!"), sym("c1"), [sym("+"), sym("c1"), 32]]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("c1"), sym("c2")],
                                                            [sym("progn"), [sym("set!"), sym("eq_p"), 0], [sym("break")]]
                                                        ],
                                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("eq_p"), 0],
                                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 3]]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("nm"), sym("val"), [sym("call"), "rt_b_string_downcase", sym("s")]],
                                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32]],
                                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                                [sym("head"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]
                            ],
                            [sym("store"), sym("i64"), sym("pp"), 0, 8216],
                            [sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
                            [sym("store"), sym("i64"), sym("pp"), 16, sym("h")],
                            [sym("store"), sym("i64"), sym("pp"), 24, sym("head")],
                            [sym("tc-store"), sym("weak-sym-head"), sym("p")],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_intern_buf",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]]],
                [
                    sym("if"),
                    [sym(">"), sym("n"), 0],
                    [
                        sym("let"),
                        [[sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]]],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("os"), 16]],
                            [sym("i64->ptr"), sym("buf")],
                            sym("n")
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_b_string_to_symbol", sym("s")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sym",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("x")], 7]]],
                [sym("if"), [sym("=="), sym("tg"), 3], [sym("ret"), sym("x")]],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_b_string_to_symbol", sym("x")]],
                [sym("call-void"), "rt_err_user"],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_str",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("ret"), sym("x")]],
                [sym("if"), [sym("=="), sym("tg"), 0], [sym("tailcall"), "rt_b_number_to_string", sym("x")]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 3], [sym("=="), sym("w"), 7]],
                    [sym("tailcall"), "rt_b_symbol_to_string", sym("x")]
                ],
                [sym("tailcall"), "rt_b_format_sexp", sym("x")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_number_to_string",
            [[sym("n"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("n")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("x"), sym("i64"), [sym("sar"), sym("w"), 3]],
                        [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0], 1, 0]],
                        [sym("u"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0], [sym("-"), 0, sym("x")], sym("x")]],
                        [sym("tmp"), sym("i64"), sym("u")],
                        [sym("nd"), sym("i64"), 1]
                    ],
                    [
                        sym("while"),
                        [sym("u>="), sym("tmp"), 10],
                        [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1]],
                        [sym("set!"), sym("tmp"), [sym("udiv"), sym("tmp"), 10]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("tot"), sym("i64"), [sym("+"), sym("nd"), sym("neg")]],
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
                            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]],
                            [sym("idx"), sym("i64"), [sym("-"), sym("tot"), 1]]
                        ],
                        [
                            sym("while"),
                            [sym("u>="), sym("u"), 10],
                            [
                                sym("let"),
                                [[sym("d"), sym("i64"), [sym("+"), [sym("urem"), sym("u"), 10], 48]]],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                    sym("idx"),
                                    [sym("trunc"), sym("i8"), sym("d")]
                                ],
                                [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10]],
                                [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1]]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                            sym("idx"),
                            [sym("trunc"), sym("i8"), [sym("+"), sym("u"), 48]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("neg"), 0],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                0,
                                [sym("trunc"), sym("i8"), 45]
                            ]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_string_to_number",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("os"), sym("i64"), [sym("-"), sym("ws"), 2]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8]],
                        [sym("i"), sym("i64"), 0],
                        [sym("sign"), sym("i64"), 1]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("c"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("i")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("c"), 32],
                                    [sym("=="), sym("c"), 10],
                                    [sym("=="), sym("c"), 9],
                                    [sym("=="), sym("c"), 13]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [sym("break")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("c"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("i")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("c"), 45],
                                [sym("progn"), [sym("set!"), sym("sign"), -1], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                                [sym("if"), [sym("=="), sym("c"), 43], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("acc"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("slen")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("d"),
                                        sym("i64"),
                                        [
                                            sym("-"),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("i")]
                                            ],
                                            48
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                                [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10], sym("d")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("*"), sym("acc"), sym("sign")], 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_int",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("x")], 7]]],
                [sym("if"), [sym("=="), sym("tg"), 0], [sym("ret"), sym("x")]],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_b_string_to_number", sym("x")]],
                [sym("call-void"), "rt_err_not_num"],
                [sym("ret"), [None]]
            ]
        ]
    ]

# Returns M4a core vector ops, f64 boxing, polymorphic len/at/put stubs, S-exp formatter, print, and error routines.
def xa_air_rt_core_vec_io_routines():
    return [
        [
            sym("routine"),
            "rt_vec_slow",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), sym("argc"), 33554432],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
                    [sym("totb"), sym("i64"), [sym("+"), 16, [sym("shl"), sym("argc"), 3]]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 104]],
                [sym("store"), sym("i64"), sym("pp"), 8, sym("argc")],
                [
                    sym("if"),
                    [sym(">"), sym("argc"), 0],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("p"), 16]],
                        [sym("i64->ptr"), sym("av")],
                        [sym("shl"), sym("argc"), 3]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_vec",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), sym("argc"), 33554432],
                [sym("tailcall"), "rt_vec_slow", sym("argc"), sym("argv")]
            ],
            [
                sym("let*"),
                [
                    [sym("bytes"), sym("i64"), [sym("shl"), sym("argc"), 3]],
                    [sym("totb"), sym("i64"), [sym("+"), 16, sym("bytes")]],
                    [sym("cur"), sym("i64"), [sym("hp-get")]],
                    [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), sym("totb")]]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("nxt"), [sym("hl-get")]],
                    [sym("tailcall"), "rt_vec_slow", sym("argc"), sym("argv")]
                ],
                [sym("hp-set"), sym("nxt")],
                [
                    sym("let"),
                    [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                    [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 104]],
                    [sym("store"), sym("i64"), sym("pp"), 8, sym("argc")],
                    [
                        sym("if"),
                        [sym("u>="), sym("bytes"), 32],
                        [
                            sym("let"),
                            [
                                [sym("dp"), sym("ptr"), [sym("ptr+"), sym("pp"), 16]],
                                [sym("sp"), sym("ptr"), sym("argv")],
                                [sym("end32"), sym("i64"), [sym("-"), sym("nxt"), 32]]
                            ],
                            [
                                sym("while"),
                                [sym("u<"), [sym("ptr->i64"), sym("dp")], sym("end32")],
                                [sym("store"), sym("val"), sym("dp"), 0, [sym("load"), sym("val"), sym("sp"), 0]],
                                [sym("store"), sym("val"), sym("dp"), 8, [sym("load"), sym("val"), sym("sp"), 8]],
                                [sym("store"), sym("val"), sym("dp"), 16, [sym("load"), sym("val"), sym("sp"), 16]],
                                [sym("store"), sym("val"), sym("dp"), 24, [sym("load"), sym("val"), sym("sp"), 24]],
                                [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 32]],
                                [sym("set!"), sym("sp"), [sym("ptr+"), sym("sp"), 32]]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("ts"), sym("ptr"), [sym("ptr+"), sym("argv"), [sym("-"), sym("bytes"), 32]]],
                                    [sym("td"), sym("ptr"), [sym("i64->ptr"), sym("end32")]]
                                ],
                                [sym("store"), sym("val"), sym("td"), 0, [sym("load"), sym("val"), sym("ts"), 0]],
                                [sym("store"), sym("val"), sym("td"), 8, [sym("load"), sym("val"), sym("ts"), 8]],
                                [sym("store"), sym("val"), sym("td"), 16, [sym("load"), sym("val"), sym("ts"), 16]],
                                [sym("store"), sym("val"), sym("td"), 24, [sym("load"), sym("val"), sym("ts"), 24]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("bytes"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("val"), sym("pp"), 16, [sym("load"), sym("val"), sym("argv"), 0]],
                                [
                                    sym("if"),
                                    [sym("u>="), sym("bytes"), 16],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("val"), sym("pp"), 24, [sym("load"), sym("val"), sym("argv"), 8]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("bytes"), 24],
                                            [sym("store"), sym("val"), sym("pp"), 32, [sym("load"), sym("val"), sym("argv"), 16]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_vec_len",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0]],
                        [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
                        [sym("ret"), [sym("fix-word"), [sym("-"), [sym("shr"), sym("hdr"), 8], 8]]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("sub"), 104],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8], 3]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_f64_box",
            [[sym("x"), sym("f64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [[sym("cur"), sym("i64"), [sym("hp-get")]], [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 16]]],
                [
                    sym("if"),
                    [sym("u<="), sym("nxt"), [sym("hl-get")]],
                    [
                        sym("progn"),
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                            [sym("store"), sym("i64"), sym("pp"), 0, 4312],
                            [sym("store"), sym("f64"), sym("pp"), 8, sym("x")],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5]]]
                        ]
                    ],
                    [sym("tailcall"), "rt_f64_box_slow", sym("x")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_f64_box_slow",
            [[sym("x"), sym("f64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("bits"), sym("i64"), [sym("f64->bits"), sym("x")]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, 4312],
                [sym("store"), sym("i64"), sym("pp"), 8, sym("bits")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_vec_ref",
            [[sym("v"), sym("val")], [sym("idx"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wv"), 7], 5],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vref"], sym("wv")],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("sub"),
                            sym("i64"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 0], 248]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 120],
                        [sym("tailcall"), "rt_vec_ref_raw", sym("v"), sym("idx"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 152],
                        [sym("tailcall"), "rt_vec_ref_raw", sym("v"), sym("idx"), 1]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("sub"), 104],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vref"], sym("wv")],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("wi"), 7], 0],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 8]],
                            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]]
                        ],
                        [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                        ],
                        [
                            sym("ret"),
                            [sym("loadx"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], sym("i"), 8, 16]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_vec_ref_raw",
            [[sym("col"), sym("val")], [sym("idx"), sym("val")], [sym("is_i64"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("oc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("col")], 5]],
                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oc")], 0]],
                    [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 8], 3]],
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]],
                    [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("i"), 0],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("oc")], 8]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("is_i64"), 0],
                    [
                        sym("tailcall"),
                        "rt_i64_to_val",
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                    ],
                    [
                        sym("tailcall"),
                        "rt_f64_box",
                        [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_try_unbox_i64",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [sym("tag"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [sym("if"), [sym("=="), sym("tag"), 0], [sym("ret"), [sym("sar"), sym("w"), 3], 1]],
                [sym("if"), [sym("!="), sym("tag"), 6], [sym("ret"), 0, 0]],
                [
                    sym("let*"),
                    [
                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 6]]],
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 16]]
                    ],
                    [sym("if"), [sym("u>"), sym("n"), 2], [sym("ret"), 0, 0]],
                    [
                        sym("let"),
                        [
                            [
                                sym("mag"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym(">"), sym("n"), 0],
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 24]],
                                    0
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("n"), 2],
                            [
                                sym("set!"),
                                sym("mag"),
                                [
                                    sym("or"),
                                    sym("mag"),
                                    [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 28]], 32]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), [sym("load"), sym("i64"), sym("p"), 8], 0],
                            [
                                sym("progn"),
                                [sym("if"), [sym("u>"), sym("mag"), -9223372036854775808], [sym("ret"), 0, 0]],
                                [sym("ret"), [sym("-"), 0, sym("mag")], 1]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("mag"), 0], [sym("ret"), 0, 0]],
                        [sym("ret"), sym("mag"), 1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_vec_set_raw",
            [
                [sym("v"), sym("val")],
                [sym("idx"), sym("val")],
                [sym("replacement"), sym("val")],
                [sym("sub"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [
                        sym("totb"),
                        sym("i64"),
                        [
                            sym("shr"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]], 0],
                            8
                        ]
                    ],
                    [sym("n"), sym("i64"), [sym("shr"), [sym("-"), sym("totb"), 8], 3]],
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]],
                    [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]],
                    [sym("raw_bits"), sym("i64"), 0],
                    [sym("raw_ok"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("i"), 0],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 152],
                        [
                            sym("let-mv"),
                            [[sym("bits"), sym("i64")], [sym("ok"), sym("i64")]],
                            [sym("call"), "rt_try_unbox_i64", sym("replacement")],
                            [sym("set!"), sym("raw_bits"), sym("bits")],
                            [sym("set!"), sym("raw_ok"), sym("ok")]
                        ],
                        [
                            sym("let"),
                            [[sym("w"), sym("i64"), [sym("val->i64"), sym("replacement")]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("w"), 7], 5],
                                [
                                    sym("let"),
                                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), 0], 248], 216],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("raw_bits"), [sym("load"), sym("i64"), sym("p"), 8]],
                                            [sym("set!"), sym("raw_ok"), 1]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("raw_ok"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                            [sym("src"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]]]
                        ],
                        [sym("memcpy"), [sym("i64->ptr"), sym("p")], sym("src"), sym("totb")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("p")],
                            0,
                            [sym("or"), [sym("shl"), sym("totb"), 8], sym("sub")]
                        ],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8, 8, sym("raw_bits")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("rev"), sym("val"), [None]], [sym("j"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("n")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("el"),
                                    sym("val"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("j"), sym("i")],
                                        sym("replacement"),
                                        [
                                            sym("call"),
                                            "rt_vec_ref_raw",
                                            sym("v"),
                                            [sym("fix-word"), [sym("shl"), sym("j"), 3]],
                                            [sym("if"), [sym("=="), sym("sub"), 152], 1, 0]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("rev"), [sym("call"), "rt_b_cons", sym("el"), sym("rev")]]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("size"), sym("i64"), [sym("+"), 16, [sym("*"), sym("n"), 8]]],
                            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("size")]],
                            [sym("cur"), sym("val"), sym("rev")],
                            [sym("j2"), sym("i64"), [sym("-"), sym("n"), 1]]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("p")],
                            0,
                            [sym("or"), [sym("shl"), sym("size"), 8], 104]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8, sym("n")],
                        [
                            sym("while"),
                            [sym(">="), sym("j2"), 0],
                            [
                                sym("let"),
                                [[sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]]]],
                                [
                                    sym("storex"),
                                    sym("val"),
                                    [sym("i64->ptr"), sym("p")],
                                    sym("j2"),
                                    8,
                                    16,
                                    [sym("load"), sym("val"), sym("cp"), 8]
                                ],
                                [sym("set!"), sym("cur"), [sym("load"), sym("val"), sym("cp"), 16]]
                            ],
                            [sym("set!"), sym("j2"), [sym("-"), sym("j2"), 1]]
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_vec_set",
            [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wv"), 7], 5],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vset"], sym("wv")],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("sub"),
                            sym("i64"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 0], 248]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
                        [sym("tailcall"), "rt_vec_set_raw", sym("v"), sym("idx"), sym("val_v"), sym("sub")]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("sub"), 104],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vset"], sym("wv")],
                            [sym("ret"), [None]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wi"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 8]],
                        [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]]
                    ],
                    [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("totb"), sym("i64"), [sym("+"), 16, [sym("*"), sym("n"), 8]]],
                            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                            [sym("ov"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]]
                        ],
                        [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("ov")], sym("totb")],
                        [sym("storex"), sym("val"), [sym("i64->ptr"), sym("p")], sym("i"), 8, 16, sym("val_v")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_len",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [sym("i64->val"), 0]]],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_b_string_length", sym("v")]],
                [sym("if"), [sym("=="), sym("tg"), 1], [sym("tailcall"), "rt_b_length", sym("v")]],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let"),
                        [
                            [
                                sym("sub"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("sub"), 104],
                                [sym("=="), sym("sub"), 120],
                                [sym("=="), sym("sub"), 152]
                            ],
                            [sym("tailcall"), "rt_b_vec_len", sym("v")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_err_len_type", sym("v")],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_at",
            [[sym("col"), sym("val")], [sym("idx"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 2],
                    [sym("tailcall"), "rt_b_char_code_at", sym("col"), sym("idx")]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 1], [sym("=="), sym("w"), 7]],
                    [sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let"),
                        [
                            [
                                sym("sub"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("sub"), 104],
                                [sym("=="), sym("sub"), 120],
                                [sym("=="), sym("sub"), 152]
                            ],
                            [sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_err_user"],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_put",
            [[sym("col"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let"),
                        [
                            [
                                sym("sub"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("sub"), 104],
                                [sym("=="), sym("sub"), 120],
                                [sym("=="), sym("sub"), 152]
                            ],
                            [sym("tailcall"), "rt_b_vec_set", sym("col"), sym("k"), sym("v")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_err_not_vec"],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_quote_str",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("os0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8]],
                    [sym("extra"), sym("i64"), 2],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("slen")],
                    [
                        sym("let"),
                        [
                            [
                                sym("c"),
                                sym("i64"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os0"), 16]], sym("i")]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("c"), 34], [sym("=="), sym("c"), 92]],
                            [sym("set!"), sym("extra"), [sym("+"), sym("extra"), 1]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("slen"), sym("extra")]]],
                        [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]],
                        [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                        [sym("wp"), sym("i64"), 1],
                        [sym("j"), sym("i64"), 0]
                    ],
                    [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                        0,
                        [sym("trunc"), sym("i8"), 34]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("slen")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("c"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16]], sym("j")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("c"), 34], [sym("=="), sym("c"), 92]],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                        sym("wp"),
                                        [sym("trunc"), sym("i8"), 92]
                                    ],
                                    [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1]]
                                ]
                            ],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                sym("wp"),
                                [sym("trunc"), sym("i8"), sym("c")]
                            ],
                            [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1]],
                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                        sym("wp"),
                        [sym("trunc"), sym("i8"), 34]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_format_sexp",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [sym("data"), "rt_d_nil"]]],
                [
                    sym("if"),
                    [sym("=="), sym("w"), [sym("val->i64"), [sym("true")]]],
                    [sym("ret"), [sym("data"), "rt_d_t"]]
                ],
                [sym("if"), [sym("=="), sym("tg"), 0], [sym("tailcall"), "rt_b_number_to_string", sym("x")]],
                [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_quote_str", sym("x")]],
                [sym("if"), [sym("=="), sym("tg"), 3], [sym("tailcall"), "rt_b_symbol_to_string", sym("x")]],
                [sym("if"), [sym("=="), sym("tg"), 4], [sym("ret"), [sym("data"), "rt_d_clo_str"]]],
                [sym("if"), [sym("=="), sym("tg"), 6], [sym("ret"), [sym("data"), "rt_d_big_str"]]],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 1],
                    [
                        sym("let*"),
                        [
                            [sym("hd"), sym("val"), [sym("call"), "rt_b_car", sym("x")]],
                            [sym("hs"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("hd")]],
                            [sym("acc"), sym("val"), [sym("call"), "rt_str_append2", [sym("data"), "rt_d_lparen"], sym("hs")]],
                            [sym("cur"), sym("val"), [sym("call"), "rt_b_cdr", sym("x")]]
                        ],
                        [
                            sym("while"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                            [
                                sym("let*"),
                                [
                                    [sym("eh"), sym("val"), [sym("call"), "rt_b_car", sym("cur")]],
                                    [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("eh")]],
                                    [sym("sp"), sym("val"), [sym("call"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_sp"]]]
                                ],
                                [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("sp"), sym("es")]],
                                [sym("set!"), sym("cur"), [sym("call"), "rt_b_cdr", sym("cur")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("val->i64"), sym("cur")], 7],
                            [
                                sym("let*"),
                                [
                                    [sym("ds"), sym("val"), [sym("call"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_dot"]]],
                                    [sym("ts"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("cur")]]
                                ],
                                [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("ds"), sym("ts")]]
                            ]
                        ],
                        [sym("tailcall"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_rparen"]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let"),
                        [
                            [
                                sym("sub"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("sub"), 216], [sym("ret"), [sym("data"), "rt_d_f64_str"]]],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 104],
                            [
                                sym("let"),
                                [
                                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]],
                                    [sym("acc"), sym("val"), [sym("data"), "rt_d_vec_open"]],
                                    [sym("i"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("n")],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("i"), 0],
                                        [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_sp"]]]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("el"),
                                                sym("val"),
                                                [
                                                    sym("loadx"),
                                                    sym("val"),
                                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("x")], 5]],
                                                    sym("i"),
                                                    8,
                                                    16
                                                ]
                                            ],
                                            [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
                                        ],
                                        [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("acc"), sym("es")]],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ]
                                ],
                                [sym("tailcall"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_rparen"]]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), [sym("data"), "rt_d_obj_str"]]
            ]
        ],
        [
            sym("routine"),
            "rt_print_fd",
            [[sym("fd"), sym("i64")], [sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
                    [sym("last"), sym("val"), [None]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 1], 0]
                    ],
                    [sym("call-void"), "rt_sb_cap_err"]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("if"),
                        [sym(">"), sym("i"), 0],
                        [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_sp"]]
                    ],
                    [
                        sym("let"),
                        [[sym("arg"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8, 0]]],
                        [sym("set!"), sym("last"), sym("arg")],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("arg")], 7], 2],
                            [sym("call-void"), "rt_write_cstr", sym("fd"), sym("arg")],
                            [
                                sym("let"),
                                [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("arg")]]],
                                [sym("call-void"), "rt_write_cstr", sym("fd"), sym("s")]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_nl"]],
                [sym("ret"), sym("last")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_print",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_print_fd", 1, sym("argc"), sym("argv")]
        ],
        [
            sym("routine"),
            "rt_b_print_err",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_print_fd", 2, sym("argc"), sym("argv")]
        ],
        [
            sym("routine"),
            "rt_b_error",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let"),
                [[sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]], [sym("i"), sym("i64"), 0]],
                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_err_pfx"]],
                [
                    sym("if"),
                    [sym("<="), sym("argc"), 0],
                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_msg_error"]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("if"),
                        [sym(">"), sym("i"), 0],
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_sp"]]
                    ],
                    [
                        sym("let"),
                        [[sym("arg"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8, 0]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("arg")], 7], 2],
                            [sym("call-void"), "rt_write_cstr", 2, sym("arg")],
                            [
                                sym("let"),
                                [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("arg")]]],
                                [sym("call-void"), "rt_write_cstr", 2, sym("s")]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]],
                [sym("call-void"), "rt_print_backtrace"],
                [sym("sys-void"), sym("exit_group"), 1],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_time_ns",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("ts"), sym("ptr"), [sym("alloca"), 16]]],
                [sym("store"), sym("i64"), sym("ts"), 0, 0],
                [sym("store"), sym("i64"), sym("ts"), 8, 0],
                [
                    sym("let*"),
                    [
                        [sym("_rc"), sym("i64"), [sym("sys"), sym("clock_gettime"), 1, [sym("ptr->i64"), sym("ts")]]],
                        [sym("sec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 0]],
                        [sym("nsec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 8]],
                        [sym("tot"), sym("i64"), [sym("+"), [sym("*"), sym("sec"), 1000000000], sym("nsec")]]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("tot"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_prof_write_u64",
            [[sym("fd"), sym("i64")], [sym("v"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("buf"), sym("ptr"), [sym("alloca"), 24]],
                    [sym("pos"), sym("i64"), 24],
                    [sym("u"), sym("i64"), sym("v")]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("u"), 0],
                    [
                        sym("progn"),
                        [sym("set!"), sym("pos"), 23],
                        [sym("store"), sym("i8"), sym("buf"), 23, [sym("trunc"), sym("i8"), 48]]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("u"), 0],
                        [sym("set!"), sym("pos"), [sym("-"), sym("pos"), 1]],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("buf"),
                            sym("pos"),
                            [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("u"), 10], 48]]
                        ],
                        [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10]]
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_write_all",
                    sym("fd"),
                    [sym("+"), [sym("ptr->i64"), sym("buf")], sym("pos")],
                    [sym("-"), 24, sym("pos")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_prof_write_cstr_raw",
            [[sym("fd"), sym("i64")], [sym("cstr"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("cstr"), 0], [sym("ret")]],
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("cstr")]], [sym("n"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("n")]], 0],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("n"), 0],
                    [sym("call-void"), "rt_write_all", sym("fd"), sym("cstr"), sym("n")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_prof_utf8_len",
            [[sym("p"), sym("ptr")], [sym("i"), sym("i64")], [sym("b"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("and"), [sym(">="), sym("b"), 194], [sym("<="), sym("b"), 223]],
                [
                    sym("let"),
                    [
                        [
                            sym("b1"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 1]]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym(">="), sym("b1"), 128], [sym("<="), sym("b1"), 191]],
                        [sym("ret"), 2],
                        [sym("ret"), 0]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("and"), [sym(">="), sym("b"), 224], [sym("<="), sym("b"), 239]],
                [
                    sym("let"),
                    [
                        [
                            sym("b1"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 1]]]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("b1"), 0], [sym("ret"), 0]],
                    [
                        sym("let"),
                        [
                            [
                                sym("b2"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 2]]]
                            ]
                        ],
                        [sym("if"), [sym("or"), [sym("<"), sym("b2"), 128], [sym(">"), sym("b2"), 191]], [sym("ret"), 0]],
                        [
                            sym("if"),
                            [sym("=="), sym("b"), 224],
                            [
                                sym("if"),
                                [sym("and"), [sym(">="), sym("b1"), 160], [sym("<="), sym("b1"), 191]],
                                [sym("ret"), 3],
                                [sym("ret"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("b"), 237],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("b1"), 128], [sym("<="), sym("b1"), 159]],
                                    [sym("ret"), 3],
                                    [sym("ret"), 0]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("b1"), 128], [sym("<="), sym("b1"), 191]],
                                    [sym("ret"), 3],
                                    [sym("ret"), 0]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("and"), [sym(">="), sym("b"), 240], [sym("<="), sym("b"), 244]],
                [
                    sym("let"),
                    [
                        [
                            sym("b1"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 1]]]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("b1"), 0], [sym("ret"), 0]],
                    [
                        sym("let"),
                        [
                            [
                                sym("b2"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 2]]]
                            ]
                        ],
                        [sym("if"), [sym("or"), [sym("<"), sym("b2"), 128], [sym(">"), sym("b2"), 191]], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("b3"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 3]]]
                                ]
                            ],
                            [sym("if"), [sym("or"), [sym("<"), sym("b3"), 128], [sym(">"), sym("b3"), 191]], [sym("ret"), 0]],
                            [
                                sym("if"),
                                [sym("=="), sym("b"), 240],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("b1"), 144], [sym("<="), sym("b1"), 191]],
                                    [sym("ret"), 4],
                                    [sym("ret"), 0]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("b"), 244],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("b1"), 128], [sym("<="), sym("b1"), 143]],
                                        [sym("ret"), 4],
                                        [sym("ret"), 0]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("b1"), 128], [sym("<="), sym("b1"), 191]],
                                        [sym("ret"), 4],
                                        [sym("ret"), 0]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_prof_write_u00xx",
            [[sym("fd"), sym("i64")], [sym("b"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("buf"), sym("ptr"), [sym("alloca"), 8]],
                    [sym("hi"), sym("i64"), [sym("and"), [sym("shr"), sym("b"), 4], 15]],
                    [sym("lo"), sym("i64"), [sym("and"), sym("b"), 15]],
                    [
                        sym("hc"),
                        sym("i64"),
                        [sym("if"), [sym("<"), sym("hi"), 10], [sym("+"), sym("hi"), 48], [sym("+"), sym("hi"), 87]]
                    ],
                    [
                        sym("lc"),
                        sym("i64"),
                        [sym("if"), [sym("<"), sym("lo"), 10], [sym("+"), sym("lo"), 48], [sym("+"), sym("lo"), 87]]
                    ]
                ],
                [sym("store"), sym("i8"), sym("buf"), 0, [sym("trunc"), sym("i8"), 92]],
                [sym("store"), sym("i8"), sym("buf"), 1, [sym("trunc"), sym("i8"), 117]],
                [sym("store"), sym("i8"), sym("buf"), 2, [sym("trunc"), sym("i8"), 48]],
                [sym("store"), sym("i8"), sym("buf"), 3, [sym("trunc"), sym("i8"), 48]],
                [sym("store"), sym("i8"), sym("buf"), 4, [sym("trunc"), sym("i8"), sym("hc")]],
                [sym("store"), sym("i8"), sym("buf"), 5, [sym("trunc"), sym("i8"), sym("lc")]],
                [sym("call-void"), "rt_write_all", sym("fd"), [sym("ptr->i64"), sym("buf")], 6]
            ]
        ],
        [
            sym("routine"),
            "rt_prof_write_json_cstr",
            [[sym("fd"), sym("i64")], [sym("cstr"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("cstr"), 0], [sym("ret")]],
            [
                sym("let"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("cstr")]],
                    [sym("start"), sym("i64"), 0],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]]]],
                        [sym("if"), [sym("=="), sym("b"), 0], [sym("break")]],
                        [
                            sym("if"),
                            [sym(">="), sym("b"), 128],
                            [
                                sym("let"),
                                [[sym("k"), sym("i64"), [sym("call"), "rt_prof_utf8_len", sym("p"), sym("i"), sym("b")]]],
                                [
                                    sym("if"),
                                    [sym(">"), sym("k"), 0],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("k")]],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym(">"), sym("i"), sym("start")],
                                            [
                                                sym("call-void"),
                                                "rt_write_all",
                                                sym("fd"),
                                                [sym("+"), sym("cstr"), sym("start")],
                                                [sym("-"), sym("i"), sym("start")]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_profj_ufffd"]],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                        [sym("set!"), sym("start"), sym("i")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("b"), 34],
                                    [sym("=="), sym("b"), 92],
                                    [sym("<"), sym("b"), 32],
                                    [sym("=="), sym("b"), 127]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym(">"), sym("i"), sym("start")],
                                        [
                                            sym("call-void"),
                                            "rt_write_all",
                                            sym("fd"),
                                            [sym("+"), sym("cstr"), sym("start")],
                                            [sym("-"), sym("i"), sym("start")]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("b"), 34],
                                        [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_profj_esc_q"]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("b"), 92],
                                            [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_profj_esc_bs"]],
                                            [sym("call-void"), "rt_prof_write_u00xx", sym("fd"), sym("b")]
                                        ]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                    [sym("set!"), sym("start"), sym("i")]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("i"), sym("start")],
                    [
                        sym("call-void"),
                        "rt_write_all",
                        sym("fd"),
                        [sym("+"), sym("cstr"), sym("start")],
                        [sym("-"), sym("i"), sym("start")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_print_profile",
            [[sym("json_flag"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("tab"), sym("i64"), [sym("sym-addr"), "xa_prof_table"]],
                    [sym("emitted"), sym("i64"), 0],
                    [sym("top"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("json_flag"), 0],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0], 0],
                            [sym("ret")]
                        ],
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_prof_hdr"]]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_hdr"]],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0], 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_end"]],
                                [sym("ret")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("top"), 25],
                    [
                        sym("let"),
                        [
                            [sym("cur"), sym("i64"), sym("tab")],
                            [sym("best_p"), sym("i64"), 0],
                            [sym("best_cyc"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], 0],
                            [
                                sym("let"),
                                [
                                    [sym("calls"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                                    [sym("cyc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("u>"), sym("calls"), 0],
                                        [sym("or"), [sym("=="), sym("best_p"), 0], [sym("u>"), sym("cyc"), sym("best_cyc")]]
                                    ],
                                    [sym("progn"), [sym("set!"), sym("best_p"), sym("cur")], [sym("set!"), sym("best_cyc"), sym("cyc")]]
                                ]
                            ],
                            [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 24]]
                        ],
                        [sym("if"), [sym("=="), sym("best_p"), 0], [sym("break")]],
                        [
                            sym("let"),
                            [
                                [sym("nm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("best_p")], 0]],
                                [sym("calls"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("best_p")], 8]],
                                [sym("cyc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("best_p")], 16]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("json_flag"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_prof_at"]],
                                    [sym("call-void"), "rt_prof_write_cstr_raw", 2, sym("nm")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_prof_calls"]],
                                    [sym("call-void"), "rt_prof_write_u64", 2, sym("calls")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_prof_cyc"]],
                                    [sym("call-void"), "rt_prof_write_u64", 2, sym("cyc")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym(">"), sym("emitted"), 0],
                                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_comma"]]
                                    ],
                                    [sym("set!"), sym("emitted"), [sym("+"), sym("emitted"), 1]],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_fn"]],
                                    [sym("call-void"), "rt_prof_write_json_cstr", 2, sym("nm")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_calls"]],
                                    [sym("call-void"), "rt_prof_write_u64", 2, sym("calls")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_cyc"]],
                                    [sym("call-void"), "rt_prof_write_u64", 2, sym("cyc")],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_rbrace"]]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("best_p")], 8, 0],
                            [sym("set!"), sym("top"), [sym("+"), sym("top"), 1]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("json_flag"), 0],
                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_profj_end"]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_env_prefix_eq1",
            [[sym("ent"), sym("i64")], [sym("pfx_s"), sym("val")], [sym("plen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("ent")]],
                    [
                        sym("pp"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("pfx_s")], 2], 16]]
                    ],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("plen")],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), sym("i")]],
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pp"), sym("i")]]
                        ],
                        [sym("ret"), 0]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), sym("plen")]], 49],
                        [
                            sym("=="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), [sym("+"), sym("plen"), 1]]],
                            0
                        ]
                    ],
                    [sym("ret"), 1],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_env_telemetry",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("envp"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                    ],
                    [sym("flags"), sym("i64"), 0],
                    [sym("idx"), sym("i64"), 0]
                ],
                [sym("if"), [sym("=="), sym("envp"), 0], [sym("ret"), 0]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("ent"),
                                sym("i64"),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("envp")], sym("idx"), 8, 0]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("ent"), 0], [sym("break")]],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ent")], 0]],
                                65
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [
                                        sym("!="),
                                        [sym("call"), "rt_cli_env_prefix_eq1", sym("ent"), [sym("data"), "rt_d_env_gcstats"], 15],
                                        0
                                    ],
                                    [sym("set!"), sym("flags"), [sym("or"), sym("flags"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("!="),
                                        [sym("call"), "rt_cli_env_prefix_eq1", sym("ent"), [sym("data"), "rt_d_env_profjson"], 19],
                                        0
                                    ],
                                    [sym("set!"), sym("flags"), [sym("or"), sym("flags"), 2]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]]
                    ]
                ],
                [sym("ret"), sym("flags")]
            ]
        ]
    ]

# Concatenates all six M4a core portable runtime routine groups in canonical order.
def xa_air_rt_core_routines():
    __th_1 = xa_air_rt_core_vec_io_routines()
    __th_2 = xa_append_fast(xa_air_rt_core_str_routines(), __th_1)
    __th_3 = xa_append_fast(xa_air_rt_core_list_routines(), __th_2)
    __th_4 = xa_append_fast(xa_air_rt_core_num_routines(), __th_3)
    __th_5 = xa_append_fast(xa_air_rt_core_gc_routines(), __th_4)
    return xa_append_fast(xa_air_rt_core_io_err_routines(), __th_5)

# Lowers the standalone M4a core runtime module (xa_rt_core) for a given target architecture.
def xa_air_rt_core_mod(target):
    forms = xa_append_fast(xa_air_rt_core_data(), xa_air_rt_core_routines())
    return xa_air_rt_lower_mod("xa_rt_core", forms, target)

# Identifies runtime builtins using the variadic ABI (arity = -1) in the function-label table.
def xa_air_rt_variadic_rt_p(nm):
    return (
        al_equal(nm, "rt_b_vec") or
        (
            al_equal(nm, "rt_b_list") or
            (
                al_equal(nm, "rt_b_append") or
                (
                    al_equal(nm, "rt_b_string_append") or
                    (
                        al_equal(nm, "rt_b_print") or
                        (
                            al_equal(nm, "rt_b_print_err") or
                            (
                                al_equal(nm, "rt_b_error") or
                                (
                                    al_equal(nm, "rt_b_add") or
                                    (
                                        al_equal(nm, "rt_b_sub") or
                                        (
                                            al_equal(nm, "rt_b_mul") or
                                            (
                                                al_equal(nm, "rt_b_funcall") or
                                                (
                                                    al_equal(nm, "rt_b_apply") or
                                                    (
                                                        al_equal(nm, "rt_b_fx_sub_v") or
                                                        (
                                                            al_equal(nm, "rt_b_map_new") or
                                                            (
                                                                al_equal(nm, "rt_b_xa_jit_sandbox") or
                                                                (al_equal(nm, "rt_b_xa_jit_sandbox_stats") or al_equal(nm, "rt_b_xa_jit_sandbox_isolated"))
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

# Registers any extra (entry alias ...) labels from a routine's attributes into the label map.
def xa_air_rt_reg_entry_aliases(aliases, arity, acc):
    if (aliases is None):
        return acc
    else:
        it = head(aliases)
        if (pairp(it) and al_equal(str(head(it)), "entry")):
            return xa_air_rt_reg_entry_aliases(tail(aliases), arity, xa_air_rt_reg_entry_names(tail(it), arity, acc))
        else:
            return xa_air_rt_reg_entry_aliases(tail(aliases), arity, acc)

# Inserts each entry-alias symbol into the (label nil arity) dispatch map.
def xa_air_rt_reg_entry_names(names, arity, acc):
    if (names is None):
        return acc
    else:
        s = str(head(names))
        return xa_air_rt_reg_entry_names(tail(names), arity, xa_sb_put(s, [s, None, arity], acc))

# Builds the runtime function-label map (name -> (label nil arity)) from lowered AIR-L functions.
def xa_air_rt_build_fn_lbl_loop(fns, acc):
    if (fns is None):
        return acc
    else:
        fn = head(fns)
        nm = xa_air_fn_name(fn)
        arity = (-1 if al_truthy(xa_air_rt_variadic_rt_p(nm)) else xa_list_len(xa_air_fn_params(fn)))
        __th_1 = acc
        __th_2 = xa_sb_put(nm, [nm, None, arity], __th_1)
        __th_3 = xa_air_rt_reg_entry_aliases(xa_air_fn_attrs(fn), arity, __th_2)
        return xa_air_rt_build_fn_lbl_loop(tail(fns), __th_3)

# Returns the function-label map for the M4a core runtime plus the hand-assembled rt_gc_entry trampoline.
def xa_air_rt_core_fn_lbl_map():
    m0 = xa_air_rt_build_fn_lbl_loop(xa_air_mod_funcs(xa_air_rt_core_mod("x86-64")), {})
    return xa_sb_put("rt_gc_entry", ["rt_gc_entry", None, 0], m0)

# Flattens the static (data ...) forms of core, W1 (num/data/sys), W2 (sb/par), and PAL in merge order: the data
# prefix of `xa-air-rt-full-merged-forms`, built without touching any routine form.
def xa_air_rt_full_data_forms():
    return xa_air_rt_full_data_forms_pal(xa_air_rt_pal_data())

# `xa-air-rt-full-data-forms` over an already computed PAL data list (callers that also index the PAL labels).
def xa_air_rt_full_data_forms_pal(pal):
    return xa_air_rt_flatten_data([
        xa_air_rt_core_data(),
        xa_air_rt_w1n_data(),
        xa_air_rt_w1d_data(),
        xa_air_rt_w1s_data(),
        xa_air_rt_w2s_data(),
        xa_air_rt_w2p_data(),
        pal
    ], None)

# Assembles and merges all static data and layered routines across core, W1 (num/data/sys), W2 (sb/par), and PAL.
def xa_air_rt_full_merged_forms():
    dlist = xa_air_rt_full_data_forms()
    routine_lists = [
        xa_air_rt_core_routines(),
        xa_air_rt_w1n_routines(),
        xa_air_rt_w1d_routines(),
        xa_air_rt_w1s_routines(),
        xa_air_rt_w2s_routines(),
        xa_air_rt_w2p_routines(),
        xa_air_rt_pal_routines()
    ]
    routines = xa_air_rt_merge_routine_groups(routine_lists, None)
    return xa_append_fast(dlist, routines)

# Adds the arch-specific hand-assembled trampolines (GC, closure call, try/unwind, clone, JIT, longjmp) to a label map.
def xa_air_rt_add_tramp_lbls(m):
    __th_1 = m
    __th_2 = xa_sb_put("rt_gc_entry", ["rt_gc_entry", None, 0], __th_1)
    __th_3 = xa_sb_put("rt_call_clo", ["rt_call_clo", None, 3], __th_2)
    __th_4 = xa_sb_put("rt_call_clo_vec", ["rt_call_clo_vec", None, 2], __th_3)
    __th_5 = xa_sb_put("rt_b_xa_try", ["rt_b_xa_try", None, 1], __th_4)
    __th_6 = xa_sb_put("rt_unwind_return", ["rt_unwind_return", None, 1], __th_5)
    __th_7 = xa_sb_put("rt_clone_thread", ["rt_clone_thread", None, 4], __th_6)
    __th_8 = xa_sb_put("rt_jit_invoke_tramp", ["rt_jit_invoke_tramp", None, 7], __th_7)
    __th_9 = xa_sb_put("rt_sb_longjmp", ["rt_sb_longjmp", None, 1], __th_8)
    __th_10 = xa_sb_put("rt_lib_run_init_on_tc", ["rt_lib_run_init_on_tc", None, 1], __th_9)
    __th_11 = xa_sb_put("xa_init_program", ["xa_init_program", None, 0], __th_10)
    return xa_sb_put("rt_sha256_blocks_shani", ["rt_sha256_blocks_shani", None, 3], __th_11)

# Assembles merged runtime forms for a specific target, layering Win32 PAL overrides only on Windows targets.
def xa_air_rt_full_merged_forms_for(target):
    if al_truthy(xa_air_rt_target_windows_p(target)):
        data_list = [
            xa_air_rt_core_data(),
            xa_air_rt_w1n_data(),
            xa_air_rt_w1d_data(),
            xa_air_rt_w1s_data(),
            xa_air_rt_w2s_data(),
            xa_air_rt_w2p_data(),
            xa_air_rt_pal_data(),
            xa_air_rt_pal_win_data()
        ]
        routine_lists = [
            xa_air_rt_core_routines(),
            xa_air_rt_w1n_routines(),
            xa_air_rt_w1d_routines(),
            xa_air_rt_w1s_routines(),
            xa_air_rt_w2s_routines(),
            xa_air_rt_w2p_routines(),
            xa_air_rt_pal_routines(),
            xa_air_rt_pal_win_routines()
        ]
        dlist = xa_air_rt_flatten_data(data_list, None)
        routines = xa_air_rt_merge_routine_groups(routine_lists, None)
        return xa_append_fast(dlist, routines)
    else:
        return xa_air_rt_full_merged_forms()

# Lowers the complete merged portable runtime (xa_rt_full) with effect inference for the requested target.
def xa_air_rt_full_mod(target):
    return xa_air_rt_lower_mod("xa_rt_full", xa_air_rt_full_merged_forms_for(target), target)

# Lowers the full runtime without effect fixup and pairs it with its complete function-label map.
def xa_air_rt_full_mod_and_lbl_map(target):
    rt_mod = xa_air_rt_lower_mod_opts("xa_rt_full", xa_air_rt_full_merged_forms_for(target), target, None)
    lbl_map = xa_air_rt_add_tramp_lbls(xa_air_rt_build_fn_lbl_loop(xa_air_mod_funcs(rt_mod), {}))
    return cons(rt_mod, lbl_map)

# Builds the function-label map directly from raw routine headers without paying full lowering cost.
def xa_air_rt_hdr_lbl_loop(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "routine")):
            hdr = xa_air_rt_parse_routine_hdr(f)
            nm = nth(0, hdr)
            params = nth(1, hdr)
            attrs = nth(3, hdr)
            arity = (-1 if al_truthy(xa_air_rt_variadic_rt_p(nm)) else xa_list_len(params))
            __th_1 = acc
            __th_2 = xa_sb_put(nm, [nm, None, arity], __th_1)
            __th_3 = xa_air_rt_reg_entry_aliases(attrs, arity, __th_2)
            return xa_air_rt_hdr_lbl_loop(tail(forms), __th_3)
        else:
            return xa_air_rt_hdr_lbl_loop(tail(forms), acc)

# Returns the complete runtime + trampoline function-label map parsed directly from merged routine headers.
def xa_air_rt_full_fn_lbl_map():
    return xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(xa_air_rt_full_merged_forms(), {}))

# Populates the builtin-closure table mapping rt_clo_* labels to (target-fn-label arity) descriptors.
def xa_air_rt_bclo_add_specs(specs, m):
    if (specs is None):
        return m
    else:
        sp = head(specs)
        sfx = nth(0, sp)
        arity = nth(1, sp)
        flbl = (("rt_b_" + sfx) if (tail(tail(sp)) is None) else nth(2, sp))
        clbl = ("rt_clo_" + sfx)
        return xa_air_rt_bclo_add_specs(tail(specs), xa_sb_put(clbl, [flbl, arity], m))

# Returns the complete map of first-class builtin closure descriptors (rt_clo_*) emitted on demand.
def xa_air_rt_bclo_table():
    m0 = xa_air_rt_bclo_add_specs([
        ["cons", 2],
        ["car", 1],
        ["cdr", 1],
        ["cadr", 1],
        ["cddr", 1],
        ["caar", 1],
        ["cdar", 1],
        ["list", -1],
        ["null", 1],
        ["not", 1],
        ["pairp", 1],
        ["symbolp", 1],
        ["stringp", 1],
        ["numberp", 1],
        ["functionp", 1],
        ["eq", 2],
        ["equal", 2],
        ["append", -1],
        ["reverse", 1],
        ["length", 1],
        ["nth", 2],
        ["elt", 2],
        ["assoc", 2],
        ["member", 2],
        ["add", -1],
        ["sub", -1],
        ["mul", -1],
        ["div", 2, "rt_div2"],
        ["mod", 2, "rt_mod2"],
        ["lt", 2],
        ["gt", 2],
        ["le", 2],
        ["ge", 2],
        ["num_eq", 2],
        ["string_length", 1],
        ["string_ref", 2],
        ["substring", 3],
        ["string_append", -1],
        ["string_downcase", 1],
        ["char_code", 1],
        ["string_to_symbol", 1],
        ["symbol_to_string", 1],
        ["string_to_number", 1],
        ["number_to_string", 1],
        ["funcall", -1],
        ["apply", -1],
        ["read_file", 1],
        ["write_file", 2],
        ["write_stdout", 1],
        ["read_line", 0],
        ["cli_args", 0],
        ["format_sexp", 1],
        ["format_program", 1],
        ["parse_lisp", 1],
        ["print", -1],
        ["print_err", -1],
        ["xa_try", 1],
        ["error", -1],
        ["vec", -1],
        ["vec_ref", 2],
        ["vec_set", 3],
        ["vec_len", 1],
        ["vecp", 1],
        ["make_map", 0],
        ["map", -1, "rt_b_map_new"],
        ["map_get", 2],
        ["map_put", 3],
        ["map_has", 2],
        ["map_del", 2],
        ["map_len", 1],
        ["map_keys", 1],
        ["mapp", 1],
        ["bytes_byte", 1],
        ["bytes_u32", 1],
        ["bytes_u64", 1],
        ["bytes_concat", 1],
        ["bytes_patch_u32", 3],
        ["bytes_write_file", 3],
        ["spawn", 2],
        ["self", 0],
        ["pidp", 1],
        ["send", 2],
        ["recv", 0],
        ["recv_timeout", 1],
        ["recv_mbox_raw", 1],
        ["recv_deadline", 1],
        ["recv_stash_put", 1],
        ["recv_stash_take", 0],
        ["monitor", 1],
        ["node_listen", 2],
        ["node_connect", 3],
        ["make_pid", 2],
        ["char_code_at", 2],
        ["string_eq_at", 3],
        ["string_find", 3],
        ["string_join", 2],
        ["xa_jit_call", 3],
        ["xa_jit_sandbox", -1],
        ["fx_add", 2],
        ["fx_sub", -1, "rt_b_fx_sub_v"],
        ["fx_mul", 2],
        ["fx_div", 2],
        ["fx_mod", 2],
        ["fx_lt", 2],
        ["fx_gt", 2],
        ["fx_le", 2],
        ["fx_ge", 2],
        ["fx_eq", 2],
        ["fxand", 2],
        ["fxor", 2],
        ["fxxor", 2],
        ["fxshl", 2],
        ["fxshr", 2],
        ["sys_argv", 0],
        ["sys_stat", 1],
        ["sys_lstat", 1],
        ["sys_readlink", 1],
        ["sys_getcwd", 0],
        ["append_file", 2],
        ["sys_mkdir", 1],
        ["sys_rename", 2],
        ["sys_unlink", 1],
        ["sys_time_ns", 0],
        ["sys_readdir", 1],
        ["sys_exec", 2],
        ["proc_spawn", 1],
        ["proc_write", 2],
        ["proc_read_line", 1],
        ["proc_wait", 1],
        ["bytes_u32_at", 2],
        ["bytes_u64_at", 2],
        ["mmap_file", 1],
        ["f64_vec_axpy", 3],
        ["xa_jit_sandbox_stats", -1],
        ["unix_listen", 1],
        ["unix_accept", 1],
        ["unix_connect", 1],
        ["unix_read_line_bounded", 3],
        ["unix_read_line", 1],
        ["unix_write_bounded", 3],
        ["unix_write", 2],
        ["unix_close", 1],
        ["write_elf_raw", 2],
        ["shm_ring_attach", 1],
        ["shm_ring_call", 3],
        ["shm_ring_close", 1]
    ], {})
    m1 = xa_air_rt_bclo_add_specs([
        ["bytes_skip_ws", 2],
        ["bytes_scan_atom", 2],
        ["bytes_find_byte", 3],
        ["bytes_find_non_ascii", 2],
        ["bytes_find_byte_in", 4],
        ["bytes_find_json_special", 3],
        ["bytes_skip_json_ws", 3],
        ["strbuf_new", 1],
        ["strbufp", 1],
        ["strbuf_len", 1],
        ["strbuf_to_str", 1],
        ["strbuf_clear", 1],
        ["strbuf_push_byte", 2],
        ["strbuf_push_str", 2],
        ["strbuf_push_i64", 2],
        ["strbuf_push_slice", 4],
        ["bytes_i64_at", 2],
        ["slice", 3],
        ["slicep", 1],
        ["slice_len", 1],
        ["slice_ref", 2],
        ["slice_to_string", 1],
        ["slice_to_symbol", 1],
        ["slice_eq", 2],
        ["map_from_pairs", 1],
        ["map_merge", 2],
        ["f64_vec_from_list", 1],
        ["f64_vec_len", 1],
        ["f64_vec_ref", 2],
        ["f64_vec_dot", 2],
        ["f64", 1],
        ["f64_to_int", 1],
        ["f64_to_str", 1],
        ["f64p", 1],
        ["f64_add", 2],
        ["f64_sub", 2],
        ["f64_mul", 2],
        ["f64_div", 2],
        ["f64_sqrt", 1],
        ["f64_lt", 2],
        ["f64_gt", 2],
        ["f64_eq", 2],
        ["pmap", 2],
        ["len", 1],
        ["at", 2],
        ["put", 3],
        ["str", 1],
        ["sym", 1],
        ["int", 1],
        ["i64_vecp", 1],
        ["i64_vec_len", 1],
        ["i64_vec_make", 2],
        ["i64_vec_from_list", 1],
        ["i64_vec_ref", 2],
        ["i64_vec_set", 3],
        ["i64_vec_sum", 1],
        ["f64_vec_add", 2],
        ["f64_vec_mul", 2],
        ["f64_vec_scale", 2],
        ["f64_vec_sum", 1],
        ["f64_vec_set", 3],
        ["f32_vec_make", 2],
        ["f32_vec_from_list", 1],
        ["f32_vecp", 1],
        ["f64_vecp", 1],
        ["f32_vec_len", 1],
        ["f32_vec_ref", 2],
        ["f32_vec_set", 3],
        ["f32_vec_dot", 2],
        ["f32_vec_add", 2],
        ["f32_vec_scale", 2],
        ["f32_vec_sum", 1],
        ["i32_vec_make", 2],
        ["i32_vec_from_list", 1],
        ["i32_vecp", 1],
        ["i32_vec_len", 1],
        ["i32_vec_ref", 2],
        ["i32_vec_set", 3],
        ["i32_vec_add", 2],
        ["i32_vec_dot", 2],
        ["i32_vec_sum", 1],
        ["u8_vec_make", 2],
        ["u8_vec_from_list", 1],
        ["u8_vecp", 1],
        ["u8_vec_len", 1],
        ["u8_vec_ref", 2],
        ["u8_vec_set", 3],
        ["u8_vec_find", 3],
        ["u8_vec_copy_str", 3],
        ["u8_vec_sum", 1],
        ["pmap_vec", 2],
        ["pfold", 4],
        ["par_run", 1],
        ["future", 1],
        ["force", 1],
        ["futurep", 1],
        ["sha256", 1],
        ["hmac_sha256", 2],
        ["xa_jit_sandbox_isolated", -1]
    ], m0)
    m2 = xa_air_rt_bclo_add_specs([
        ["ffi_ptr_add", 2, "rt_ffi_ptr_add"],
        ["ffi_read_bytes", 2, "rt_ffi_read_bytes"],
        ["ffi_write_bytes", 3, "rt_ffi_write_bytes"],
        ["ffi_read_str", 2, "rt_ffi_read_str"],
        ["ffi_read_cstr", 2, "rt_ffi_read_cstr"],
        ["ffi_read_i64", 2, "rt_ffi_read_i64"],
        ["ffi_write_i64", 3, "rt_ffi_write_i64"],
        ["ffi_read_f64", 2, "rt_ffi_read_f64"],
        ["ffi_write_f64", 3, "rt_ffi_write_f64"],
        ["ffi_read_u8", 2, "rt_ffi_read_u8"],
        ["ffi_write_u8", 3, "rt_ffi_write_u8"],
        ["ffi_memcpy", 3, "rt_ffi_memcpy"],
        ["ffi_memset", 3, "rt_ffi_memset"],
        ["ffi_read_f64_vec", 2, "rt_ffi_read_f64_vec"],
        ["ffi_read_f64_vec_into", 3, "rt_ffi_read_f64_vec_into"],
        ["ffi_write_f64_vec", 3, "rt_ffi_write_f64_vec"],
        ["ffi_read_i64_vec", 2, "rt_ffi_read_i64_vec"],
        ["ffi_write_i64_vec", 3, "rt_ffi_write_i64_vec"],
        ["ffi_f64_dot_ptr", 3, "rt_ffi_f64_dot_ptr"],
        ["ffi_f64_dot_norm_ptr", 3, "rt_ffi_f64_dot_norm_ptr"],
        ["ffi_alloc_buf", 1, "rt_ffi_alloc_buf"],
        ["ffi_free_buf", 2, "rt_ffi_free_buf"],
        ["sys_fd_read_ptr", 3],
        ["sys_fd_read_exact_ptr", 3],
        ["sys_fd_write_ptr", 3],
        ["sys_fd_read_bytes", 2],
        ["sys_fd_write_bytes", 4]
    ], m1)
    return m2

# Checks whether a string label is a fresh rt_clo_* entry in tbl (rejecting non-'r' prefixes before hashing).
def xa_air_rt_new_bclo_p(lbl, tbl, seen):
    return (
        (
            (
                (al_bool((not al_truthy(xa_sb_has_p(lbl, seen)))) if al_truthy(xa_sb_has_p(lbl, tbl)) else None)
                if al_truthy(string_eq_at(lbl, 0, "rt_clo_"))
                else None
            )
            if al_num_eq(al_at(lbl, 0), 114)
            else None
        )
        if (al_len(lbl) >= 7)
        else None
    )

# Records a referenced builtin closure label once if present in the builtin-closure table. Every table key
# starts with "rt_clo_", so a non-allocating prefix test rejects all other strings before any hashing.
def xa_air_rt_add_bclo(lbl, tbl, seen, acc):
    if (stringp(lbl) and al_truthy(xa_air_rt_new_bclo_p(lbl, tbl, seen))):
        return cons(xa_sb_put(lbl, True, seen), cons(lbl, acc))
    else:
        return cons(seen, acc)

# Resolves a __xa_b_* or builtin name from h.clo.new to its canonical rt_clo_* label.
def xa_air_rt_resolve_clo_lbl(cname):
    subnm = (
        al_sub(cname, 7, al_len(cname))
        if ((al_len(cname) >= 7) and al_equal(al_sub(cname, 0, 7), "__xa_b_"))
        else cname
    )
    bi = xa_builtin_info(subnm)
    if (not (bi is None)):
        return nth(2, bi)
    else:
        return cname

# Pushes vector elements onto an iterative scan stack for S-expression builtin-closure discovery.
def xa_air_rt_push_vec_elems(v, i, n, stk):
    if (i >= n):
        return stk
    else:
        return xa_air_rt_push_vec_elems(v, al_wrap((i + 1)), n, cons(al_at(v, i), stk))

# Fast-rejects the common AIR operand tag symbols so symbol-to-string is never called on them during scanning.
def xa_air_rt_air_tag_sym_p(x):
    return (
        al_eq(x, sym("var")) or
        (
            al_eq(x, sym("imm-i")) or
            (
                al_eq(x, sym("imm-sym")) or
                (
                    al_eq(x, sym("imm-f")) or
                    (al_eq(x, sym("imm-b")) or (al_eq(x, sym("type")) or al_eq(x, sym("blk"))))
                )
            )
        )
    )

# Walks a list spine and deferred work stack without allocating cons cells for list traversal or 2-element AIR
# operands, preserving exact left-to-right pair order and right-to-left vector element order with compact code.
def xa_air_rt_scan_list_bclos(xs, stk, tbl, seen, acc):
    if (xs is None):
        if (stk is None):
            return cons(seen, acc)
        else:
            return xa_air_rt_scan_list_bclos(head(stk), tail(stk), tbl, seen, acc)
    elif pairp(xs):
        hd = head(xs)
        tl = tail(xs)
        if pairp(hd):
            h1 = head(hd)
            h2 = tail(hd)
            if (pairp(h2) and (tail(h2) is None) and symbolp(h1) and al_truthy(xa_air_rt_air_tag_sym_p(h1))):
                v = head(h2)
                if stringp(v):
                    if al_truthy(xa_air_rt_new_bclo_p(v, tbl, seen)):
                        return xa_air_rt_scan_list_bclos(tl, stk, tbl, xa_sb_put(v, True, seen), cons(v, acc))
                    else:
                        return xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
                elif (numberp(v) or (v is None) or f64p(v)):
                    return xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
                else:
                    return xa_air_rt_scan_list_bclos(h2, (stk if (tl is None) else cons(tl, stk)), tbl, seen, acc)
            else:
                return xa_air_rt_scan_list_bclos(hd, (stk if (tl is None) else cons(tl, stk)), tbl, seen, acc)
        elif stringp(hd):
            if al_truthy(xa_air_rt_new_bclo_p(hd, tbl, seen)):
                return xa_air_rt_scan_list_bclos(tl, stk, tbl, xa_sb_put(hd, True, seen), cons(hd, acc))
            else:
                return xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
        elif symbolp(hd):
            if al_truthy(xa_air_rt_air_tag_sym_p(hd)):
                return xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
            else:
                s = symbol_to_string(hd)
                if al_truthy(xa_air_rt_new_bclo_p(s, tbl, seen)):
                    return xa_air_rt_scan_list_bclos(tl, stk, tbl, xa_sb_put(s, True, seen), cons(s, acc))
                else:
                    return xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
        elif vecp(hd):
            return xa_air_rt_scan_list_bclos(xa_air_rt_push_vec_elems(hd, 0, al_len(hd), None), (stk if (tl is None) else cons(tl, stk)), tbl, seen, acc)
        else:
            return xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
    elif (stringp(xs) or symbolp(xs) or vecp(xs)):
        return xa_air_rt_scan_list_bclos([xs], stk, tbl, seen, acc)
    else:
        return xa_air_rt_scan_list_bclos(None, stk, tbl, seen, acc)

# Iteratively walks AIR/compiler data structures to find all referenced rt_clo_* builtin closure labels.
def xa_air_rt_scan_sexp_bclos(stk, tbl, seen, acc):
    return xa_air_rt_scan_list_bclos(stk, None, tbl, seen, acc)

# Scans one block's instructions (including h.clo.new callees) for referenced builtin closure labels.
def xa_air_rt_collect_insts_bclos(insts, i, n, tbl, seen, acc):
    if (i >= n):
        return cons(seen, acc)
    else:
        ins = xa_air_v_inst_at(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        args = xa_air_inst_args(ins)
        if (al_num_eq(al_len(op), 9) and al_equal(op, "h.clo.new")):
            lbl = xa_air_rt_resolve_clo_lbl(xa_air_v_callee_name(args))
            res1 = (
                xa_air_rt_scan_list_bclos(args, None, tbl, xa_sb_put(lbl, True, seen), cons(lbl, acc))
                if (stringp(lbl) and al_truthy(xa_air_rt_new_bclo_p(lbl, tbl, seen)))
                else xa_air_rt_scan_list_bclos(args, None, tbl, seen, acc)
            )
            return xa_air_rt_collect_insts_bclos(insts, al_wrap((i + 1)), n, tbl, head(res1), tail(res1))
        else:
            res1 = xa_air_rt_scan_list_bclos(args, None, tbl, seen, acc)
            return xa_air_rt_collect_insts_bclos(insts, al_wrap((i + 1)), n, tbl, head(res1), tail(res1))

# Scans all basic blocks and terminators of a function for referenced builtin closure labels.
def xa_air_rt_collect_blks_bclos(blks, b, nb, tbl, seen, acc):
    if (b >= nb):
        return cons(seen, acc)
    else:
        blk = xa_air_v_blk_at(blks, b)
        insts = xa_air_blk_insts(blk)
        r0 = xa_air_rt_collect_insts_bclos(insts, 0, xa_air_v_ninsts(insts), tbl, seen, acc)
        tm = xa_air_blk_term(blk)
        r1 = (
            r0
            if (tm is None)
            else xa_air_rt_scan_sexp_bclos(xa_air_term_args(tm), tbl, head(r0), tail(r0))
        )
        return xa_air_rt_collect_blks_bclos(blks, al_wrap((b + 1)), nb, tbl, head(r1), tail(r1))

# Scans all functions in a lowered module for referenced builtin closure labels.
def xa_air_rt_collect_fns_bclos(fns, tbl, seen, acc):
    if (fns is None):
        return cons(seen, acc)
    else:
        blks = xa_air_fn_blocks(head(fns))
        r = xa_air_rt_collect_blks_bclos(blks, 0, xa_air_v_nblks(blks), tbl, seen, acc)
        return xa_air_rt_collect_fns_bclos(tail(fns), tbl, head(r), tail(r))

# Collects the deduplicated list of rt_clo_* builtin closures needed across lowered AIR and compiler data/quotes.
def xa_air_rt_collect_bclo_refs(lmod, cmod):
    tbl = xa_air_rt_bclo_table()
    r0 = (
        cons({}, None)
        if (lmod is None)
        else xa_air_rt_collect_fns_bclos(xa_air_mod_funcs(lmod), tbl, {}, None)
    )
    r1 = (
        r0
        if (lmod is None)
        else xa_air_rt_scan_sexp_bclos(xa_air_mod_data(lmod), tbl, head(r0), tail(r0))
    )
    r2 = (
        r1
        if (cmod is None)
        else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(cmod), tbl, head(r1), tail(r1))
    )
    r3 = (
        r2
        if (cmod is None)
        else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(cmod), tbl, head(r2), tail(r2))
    )
    return reverse(tail(r3))

# Maps an AIR trap kind string (type, bounds, div0, fuel, stack, etc.) to its runtime trap routine label.
def xa_air_rt_trap_label(kind):
    if al_equal(kind, "type"):
        return "rt_err_type"
    elif al_equal(kind, "pair"):
        return "rt_err_pair"
    elif al_equal(kind, "int"):
        return "rt_err_not_num"
    elif al_equal(kind, "i64"):
        return "rt_err_i64_val"
    elif al_equal(kind, "bounds"):
        return "rt_prim_oob"
    elif al_equal(kind, "div0"):
        return "rt_div_zero"
    elif al_equal(kind, "arity"):
        return "rt_err_arity"
    elif al_equal(kind, "overflow"):
        return "rt_err_i64raw_ovf"
    elif al_equal(kind, "cap"):
        return "rt_sb_cap_err"
    elif al_equal(kind, "stack"):
        return "rt_sb_stack_err"
    elif al_equal(kind, "fuel"):
        return "rt_sandbox_fuel_err"
    elif al_equal(kind, "oom"):
        return "rt_gc_oom"
    else:
        return "rt_err_type"

# Adds both the underlying builtin function and rt_clo_* label referenced by an h.clo.new callee.
def xa_air_rt_shake_add_clo_ref(cname, acc):
    subnm = (
        al_sub(cname, 7, al_len(cname))
        if ((al_len(cname) >= 7) and al_equal(al_sub(cname, 0, 7), "__xa_b_"))
        else cname
    )
    bi = xa_builtin_info(subnm)
    if (bi is None):
        return cons(cname, acc)
    else:
        return cons(nth(1, bi), cons(nth(2, bi), acc))

# Extracts all direct and implicit runtime routine dependencies from one lowered AIR instruction for tree shaking.
def xa_air_rt_shake_fn_refs_inst(ins, acc):
    op0 = xa_air_inst_op(ins)
    op = (op0 if stringp(op0) else str(op0))
    args = xa_air_inst_args(ins)
    if (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "call.rt")):
        return cons(xa_air_v_callee_name(args), acc)
    elif al_equal(op, "l.sym.addr"):
        return cons((lambda a0: (a0 if stringp(a0) else str(a0)))(xa_air_v_op_arg1(nth(0, args))), acc)
    elif al_equal(op, "h.clo.new"):
        acc1 = (cons("rt_alloc_clo", acc) if (xa_list_len(args) > 1) else acc)
        return xa_air_rt_shake_add_clo_ref(xa_air_v_callee_name(args), acc1)
    elif al_equal(op, "h.const"):
        if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))):
            return cons((lambda a0: (a0 if stringp(a0) else str(a0)))(xa_air_v_op_arg1(head(args))), acc)
        else:
            return acc
    elif al_equal(op, "h.arena.enter"):
        return cons("rt_arena_enter", acc)
    elif al_equal(op, "h.arena.exit"):
        return cons("rt_arena_exit", cons("rt_arena_exit_mv", acc))
    elif al_equal(op, "h.catch.enter"):
        return cons("rt_err_catch_depth", acc)
    elif (al_equal(op, "call.clo") or al_equal(op, "h.mv.call")):
        return cons("rt_call_clo", acc)
    elif (al_equal(op, "l.alloc") or al_equal(op, "l.alloc.fill")):
        return cons("rt_alloc", cons("rt_alloc_slow", cons("rt_rem_slot", acc)))
    elif al_equal(op, "l.store.wb"):
        return cons("rt_rem_slot", acc)
    elif (al_equal(op, "l.sdiv") or
        al_equal(op, "l.udiv") or
        al_equal(op, "l.srem") or
        al_equal(op, "l.urem")):
        return cons("rt_div_zero", acc)
    else:
        return acc

# Extracts direct and implicit runtime routine dependencies from a block terminator (tailcalls, catch-ret, traps).
def xa_air_rt_shake_fn_refs_term(tm, acc):
    if (tm is None):
        return acc
    else:
        op0 = xa_air_term_op(tm)
        op = (op0 if stringp(op0) else str(op0))
        args = xa_air_term_args(tm)
        if (al_equal(op, "tailcall") or al_equal(op, "tailcall.u") or al_equal(op, "tailcall.rt")):
            return cons(xa_air_v_callee_name(args), acc)
        elif al_equal(op, "tailcall.clo"):
            return cons("rt_call_clo", acc)
        elif al_equal(op, "h.catch-ret"):
            return cons("rt_arena_unwind_to", cons("rt_unwind_return", acc))
        elif al_equal(op, "trap"):
            if pairp(args):
                k0 = xa_air_v_op_arg1(head(args))
                kind = (k0 if stringp(k0) else str(k0))
                return cons(("rt_b_error" if al_equal(kind, "user") else xa_air_rt_trap_label(kind)), acc)
            else:
                return acc
        elif al_equal(op, "unreachable"):
            return cons("rt_err_type", acc)
        else:
            return acc

# Collects runtime routine references across all instructions in a basic block.
def xa_air_rt_shake_scan_insts(insts, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_rt_shake_scan_insts(insts, al_wrap((i + 1)), n, xa_air_rt_shake_fn_refs_inst(xa_air_v_inst_at(insts, i), acc))

# Collects runtime routine references across all blocks and terminators of an AIR function.
def xa_air_rt_shake_scan_blks(blks, i, n, acc):
    if (i >= n):
        return acc
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        __th_1 = acc
        __th_2 = xa_air_rt_shake_scan_insts(insts, 0, xa_air_v_ninsts(insts), __th_1)
        __th_3 = xa_air_rt_shake_fn_refs_term(xa_air_blk_term(blk), __th_2)
        return xa_air_rt_shake_scan_blks(blks, al_wrap((i + 1)), n, __th_3)

# Scans every function in a user AIR module to seed the runtime tree-shaker root set.
def xa_air_rt_shake_scan_mod_fns(fns, acc):
    if (fns is None):
        return acc
    else:
        blks = xa_air_fn_blocks(head(fns))
        return xa_air_rt_shake_scan_mod_fns(tail(fns), xa_air_rt_shake_scan_blks(blks, 0, xa_air_v_nblks(blks), acc))

# Maps each (entry ...) alias label back to its canonical defining routine name.
def xa_air_rt_shake_collect_entry_names(names, canon, alias_m):
    if (names is None):
        return alias_m
    else:
        return xa_air_rt_shake_collect_entry_names(tail(names), canon, xa_sb_put(str(head(names)), canon, alias_m))

# Extracts (entry ...) aliases from a routine's attribute list into the canonical-name alias map.
def xa_air_rt_shake_reg_attr_aliases(attrs, canon, alias_m):
    if (attrs is None):
        return alias_m
    else:
        it = head(attrs)
        if (pairp(it) and al_equal(str(head(it)), "entry")):
            return xa_air_rt_shake_reg_attr_aliases(tail(attrs), canon, xa_air_rt_shake_collect_entry_names(tail(it), canon, alias_m))
        else:
            return xa_air_rt_shake_reg_attr_aliases(tail(attrs), canon, alias_m)

# Builds function-lookup, alias-to-canonical, and always-kept rt_err_* maps for lowered runtime tree shaking.
def xa_air_rt_shake_build_rt_maps(fns, fn_m, alias_m, always_acc):
    if (fns is None):
        return [fn_m, alias_m, always_acc]
    else:
        fn = head(fns)
        nm = xa_air_fn_name(fn)
        fn_m1 = xa_sb_put(nm, fn, fn_m)
        alias_m1 = xa_air_rt_shake_reg_attr_aliases(xa_air_fn_attrs(fn), nm, xa_sb_put(nm, nm, alias_m))
        alw1 = (
            cons(nm, always_acc)
            if ((al_len(nm) >= 7) and al_equal(al_sub(nm, 0, 7), "rt_err_"))
            else always_acc
        )
        return xa_air_rt_shake_build_rt_maps(tail(fns), fn_m1, alias_m1, alw1)

# Computes transitive reachability over lowered AIR runtime functions from the root worklist.
def xa_air_rt_shake_worklist(wl, visited, alias_m, fn_m):
    if (wl is None):
        return visited
    else:
        sym_2 = head(wl)
        rest = tail(wl)
        ch = (xa_sb_get(sym_2, alias_m) if stringp(sym_2) else None)
        if (ch is None):
            return xa_air_rt_shake_worklist(rest, visited, alias_m, fn_m)
        else:
            cname = tail(ch)
            if (not (xa_sb_get(cname, visited) is None)):
                return xa_air_rt_shake_worklist(rest, visited, alias_m, fn_m)
            else:
                visited1 = xa_sb_put(cname, True, visited)
                fh = xa_sb_get(cname, fn_m)
                blks = (None if (fh is None) else xa_air_fn_blocks(tail(fh)))
                refs = (None if (blks is None) else xa_air_rt_shake_scan_blks(blks, 0, xa_air_v_nblks(blks), None))
                return xa_air_rt_shake_worklist(xa_rev_prepend(refs, rest), visited1, alias_m, fn_m)

# Filters a runtime function list down to routines reached by the tree-shaker.
def xa_air_rt_shake_filter_fns(fns, visited, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        return xa_air_rt_shake_filter_fns(tail(fns), visited, (acc if (xa_sb_get(xa_air_fn_name(fn), visited) is None) else cons(fn, acc)))

# Tree-shakes an already-lowered AIR runtime module against user-module references, core GC/error roots, and extra roots.
def xa_air_rt_shake_mod(user_mod, rt_mod, extra_roots):
    rt_fns = xa_air_mod_funcs(rt_mod)
    maps = xa_air_rt_shake_build_rt_maps(rt_fns, {}, {}, None)
    fn_m = nth(0, maps)
    alias_m = nth(1, maps)
    err_roots = nth(2, maps)
    core_roots = [
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_gc_run",
        "rt_gc_copy",
        "rt_gc_scan_obj",
        "rt_gc_scan_range",
        "rt_gc_sweep_syms",
        "rt_gc_grow_for",
        "rt_intern_buf",
        "rt_b_string_to_symbol",
        "rt_str_alloc",
        "rt_sb_stack_err",
        "rt_div_zero",
        "rt_prim_oob",
        "rt_b_error",
        "rt_fatal_str",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_arity_clo",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth",
        "rt_arena_enter",
        "rt_arena_exit",
        "rt_arena_exit_mv",
        "rt_arena_unwind_to",
        "rt_alloc_clo"
    ]
    u_refs = (None if (user_mod is None) else xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(user_mod), None))
    wl0 = xa_rev_prepend(err_roots, xa_rev_prepend(core_roots, xa_rev_prepend(extra_roots, u_refs)))
    visited = xa_air_rt_shake_worklist(wl0, {}, alias_m, fn_m)
    kept_fns = xa_air_rt_shake_filter_fns(rt_fns, visited, None)
    return xa_air_mk_mod(xa_air_mod_name(rt_mod), xa_air_mod_data(rt_mod), kept_fns, xa_air_mod_attrs(rt_mod))

# Pushes a list of raw Alien-S v2 AST subforms onto the pre-lowering reachability scan stack.
def xa_air_rt_raw_push_list(xs, stk):
    if (xs is None):
        return stk
    else:
        return xa_air_rt_raw_push_list(tail(xs), cons(head(xs), stk))

# Enqueues only initializer expressions from let/let* bindings during raw AST dependency scanning.
def xa_air_rt_raw_push_let_inits(bs, stk):
    if (bs is None):
        return stk
    else:
        b = head(bs)
        if (pairp(b) and (xa_list_len(b) >= 3)):
            return xa_air_rt_raw_push_let_inits(tail(bs), cons(nth(2, b), stk))
        else:
            return xa_air_rt_raw_push_let_inits(tail(bs), stk)

# Scans an unlowered Alien-S v2 routine body for callee, data, closure, div-zero, and trap dependencies.
def xa_air_rt_raw_scan_body(stk, target, bclo_tbl, acc):
    if (stk is None):
        return acc
    else:
        form = head(stk)
        rem = tail(stk)
        if stringp(form):
            if ((al_len(form) >= 7) and al_equal(al_sub(form, 0, 7), "rt_clo_")):
                h = xa_sb_get(form, bclo_tbl)
                return xa_air_rt_raw_scan_body(rem, target, bclo_tbl, (cons(form, acc) if (h is None) else cons(head(tail(h)), cons(form, acc))))
            else:
                return xa_air_rt_raw_scan_body(rem, target, bclo_tbl, acc)
        elif (not pairp(form)):
            return xa_air_rt_raw_scan_body(rem, target, bclo_tbl, acc)
        elif (not al_truthy(xa_air_proper_list_p(form))):
            return xa_air_rt_raw_scan_body(cons(head(form), cons(tail(form), rem)), target, bclo_tbl, acc)
        else:
            hd = xa_air_rt_kw_str(head(form))
            if al_equal(hd, "impl"):
                branch = xa_air_rt_pick_impl(tail(form), target)
                return xa_air_rt_raw_scan_body((rem if (branch is None) else xa_air_rt_raw_push_list(branch, rem)), target, bclo_tbl, acc)
            elif (al_equal(hd, "let") or al_equal(hd, "let*")):
                stk1 = xa_air_rt_raw_push_list(tail(tail(form)), rem)
                stk2 = xa_air_rt_raw_push_let_inits(nth(1, form), stk1)
                return xa_air_rt_raw_scan_body(stk2, target, bclo_tbl, acc)
            elif al_equal(hd, "let-mv"):
                stk1 = xa_air_rt_raw_push_list(tail(tail(tail(form))), rem)
                stk2 = cons(nth(2, form), stk1)
                return xa_air_rt_raw_scan_body(stk2, target, bclo_tbl, acc)
            elif (al_equal(hd, "call") or
                al_equal(hd, "call-void") or
                al_equal(hd, "call-rt") or
                al_equal(hd, "tailcall")):
                nm = xa_air_rt_lbl_str(nth(1, form))
                stk1 = xa_air_rt_raw_push_list(tail(tail(form)), rem)
                return xa_air_rt_raw_scan_body(stk1, target, bclo_tbl, (cons(nm, acc) if stringp(nm) else acc))
            elif (al_equal(hd, "call-ext") or
                al_equal(hd, "call-ext-raw") or
                al_equal(hd, "call-ext-void") or
                al_equal(hd, "call-ext-raw-void")):
                return xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(tail(tail(form))), rem), target, bclo_tbl, acc)
            elif (al_equal(hd, "call-ext-ty") or al_equal(hd, "call-ext-raw-ty")):
                return xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(tail(tail(tail(form)))), rem), target, bclo_tbl, acc)
            elif (al_equal(hd, "sys") or al_equal(hd, "sys-void")):
                stk1 = xa_air_rt_raw_push_list(tail(tail(form)), rem)
                if al_truthy(xa_air_rt_target_pal_sys_p(target)):
                    return xa_air_rt_raw_scan_body(stk1, target, bclo_tbl, cons(xa_air_rt_sys_pal_name(xa_air_rt_lbl_str(nth(1, form))), acc))
                else:
                    return xa_air_rt_raw_scan_body(stk1, target, bclo_tbl, acc)
            elif (al_equal(hd, "sym-addr") or al_equal(hd, "data") or al_equal(hd, "sym")):
                nm = xa_air_rt_lbl_str(nth(1, form))
                return xa_air_rt_raw_scan_body(rem, target, bclo_tbl, (cons(nm, acc) if stringp(nm) else acc))
            elif (al_equal(hd, "call-clo") or al_equal(hd, "tailcall-clo")):
                return xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(form), rem), target, bclo_tbl, cons("rt_call_clo", acc))
            elif (al_equal(hd, "sdiv") or al_equal(hd, "udiv") or al_equal(hd, "srem") or al_equal(hd, "urem")):
                return xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(form), rem), target, bclo_tbl, cons("rt_div_zero", acc))
            elif (al_equal(hd, "xa-s-byte-at") or al_equal(hd, "xa-s-load-u64") or al_equal(hd, "xa-s-byte-put")):
                return xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(tail(form)), rem), target, bclo_tbl, cons("rt_prim_oob", acc))
            elif al_equal(hd, "trap"):
                kind = xa_air_rt_kw_str(nth(1, form))
                return xa_air_rt_raw_scan_body(rem, target, bclo_tbl, cons(("rt_b_error" if al_equal(kind, "user") else xa_air_rt_trap_label(kind)), acc))
            else:
                return xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(form), rem), target, bclo_tbl, acc)

# Indexes raw merged runtime routines into body, alias, signature, error-root, and label maps in one pass.
def xa_air_rt_raw_build_maps_and_lbls(forms, body_m, alias_m, sigs, err_acc, lbl_m):
    if (forms is None):
        return [body_m, alias_m, sigs, err_acc, lbl_m]
    else:
        f = head(forms)
        if (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "routine")):
            hdr = xa_air_rt_parse_routine_hdr(f)
            nm = nth(0, hdr)
            params = nth(1, hdr)
            rets = nth(2, hdr)
            attrs = nth(3, hdr)
            body = nth(4, hdr)
            arity = (-1 if al_truthy(xa_air_rt_variadic_rt_p(nm)) else xa_list_len(params))
            body_m1 = xa_sb_put(nm, body, body_m)
            alias_m1 = xa_air_rt_shake_reg_attr_aliases(attrs, nm, xa_sb_put(nm, nm, alias_m))
            sigs1 = xa_sb_put(nm, rets, sigs)
            err1 = (
                cons(nm, err_acc)
                if ((al_len(nm) >= 7) and al_equal(al_sub(nm, 0, 7), "rt_err_"))
                else err_acc
            )
            lbl_m1 = xa_air_rt_reg_entry_aliases(attrs, arity, xa_sb_put(nm, [nm, None, arity], lbl_m))
            return xa_air_rt_raw_build_maps_and_lbls(tail(forms), body_m1, alias_m1, sigs1, err1, lbl_m1)
        else:
            return xa_air_rt_raw_build_maps_and_lbls(tail(forms), body_m, alias_m, sigs, err_acc, lbl_m)

# Convenience wrapper returning the body, alias, signature, and error-root maps for raw pre-lowering shaking.
def xa_air_rt_raw_build_maps(forms, body_m, alias_m, sigs, err_acc):
    r = xa_air_rt_raw_build_maps_and_lbls(forms, body_m, alias_m, sigs, err_acc, {})
    return [nth(0, r), nth(1, r), nth(2, r), nth(3, r)]

# Computes transitive reachability directly on raw Alien-S v2 routine bodies before lowering.
def xa_air_rt_raw_worklist(wl, visited, alias_m, body_m, target, bclo_tbl):
    if (wl is None):
        return visited
    else:
        sym_2 = head(wl)
        rest = tail(wl)
        ch = (xa_sb_get(sym_2, alias_m) if stringp(sym_2) else None)
        if (ch is None):
            return xa_air_rt_raw_worklist(rest, visited, alias_m, body_m, target, bclo_tbl)
        else:
            cname = tail(ch)
            if (not (xa_sb_get(cname, visited) is None)):
                return xa_air_rt_raw_worklist(rest, visited, alias_m, body_m, target, bclo_tbl)
            else:
                visited1 = xa_sb_put(cname, True, visited)
                bh = xa_sb_get(cname, body_m)
                refs = (None if (bh is None) else xa_air_rt_raw_scan_body(tail(bh), target, bclo_tbl, None))
                return xa_air_rt_raw_worklist(xa_rev_prepend(refs, rest), visited1, alias_m, body_m, target, bclo_tbl)

# Keeps all static data forms and only the reachable raw routine forms selected by pre-lowering tree shaking.
def xa_air_rt_raw_filter_forms(forms, visited, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "routine")):
            nm = xa_air_rt_routine_name(f)
            return xa_air_rt_raw_filter_forms(tail(forms), visited, (acc if (xa_sb_get(nm, visited) is None) else cons(f, acc)))
        else:
            return xa_air_rt_raw_filter_forms(tail(forms), visited, cons(f, acc))

# Reports whether target lowers runtime impl arms through the static zero-libc chain (legacy static ELF builds).
def xa_air_rt_static_target_p(target):
    return al_bool((not (xa_air_rt_in_list_p("static", xa_air_rt_target_chain(target)) is None)))

# Maps every label declared by a PAL data form list to t.
def xa_air_rt_pal_data_label_set(ds, m):
    if (ds is None):
        return m
    else:
        return xa_air_rt_pal_data_label_set(tail(ds), xa_sb_put(nth(1, head(ds)), True, m))

# Returns true when a PAL data label is an FFI diagnostic string (`rt_d_ffi_*`) needed by zero-libc raw-buffer builtins.
def xa_air_rt_pal_ffi_str_p(nm):
    return (al_bool((al_len(nm) >= 9)) and al_equal(al_sub(nm, 0, 9), "rt_d_ffi_"))

# Maps PAL data labels that static x86-64 ELFs drop unconditionally (excluding `rt_d_ffi_*`, gated by `rt_ffi_trap_msg`).
def xa_air_rt_pal_nonffi_label_set(ds, m):
    if (ds is None):
        return m
    else:
        nm = nth(1, head(ds))
        return xa_air_rt_pal_nonffi_label_set(tail(ds), (m if al_truthy(xa_air_rt_pal_ffi_str_p(nm)) else xa_sb_put(nm, True, m)))

# Drops PAL-only data forms (--lib lifecycle, thread state, Darwin futex table, and unused FFI strings) on static
# targets; retains `rt_d_ffi_*` error strings when `keep-ffi` is non-nil (static binary uses `ffi-*`/`sys-fd-*-ptr`).
def xa_air_rt_drop_pal_data(forms, pal_m, keep_ffi, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        return xa_air_rt_drop_pal_data(tail(forms), pal_m, keep_ffi, (
            acc
            if (pairp(f) and
                al_equal(xa_air_rt_kw_str(head(f)), "data") and
                pairp(tail(f)) and
                stringp(nth(1, f)) and
                al_truthy(xa_sb_has_p(nth(1, f), pal_m)) and
                (not (al_truthy(keep_ffi) and al_truthy(xa_air_rt_pal_ffi_str_p(nth(1, f))))))
            else cons(f, acc)
        ))

# Returns the GC, allocation, symbol, arena and error routines every shaken raw runtime keeps, whatever the program.
def xa_air_rt_shake_core_roots():
    return [
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_gc_run",
        "rt_gc_copy",
        "rt_gc_scan_obj",
        "rt_gc_scan_range",
        "rt_gc_sweep_syms",
        "rt_gc_grow_for",
        "rt_intern_buf",
        "rt_b_string_to_symbol",
        "rt_str_alloc",
        "rt_sb_stack_err",
        "rt_div_zero",
        "rt_prim_oob",
        "rt_b_error",
        "rt_fatal_str",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_arity_clo",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth",
        "rt_arena_enter",
        "rt_arena_exit",
        "rt_arena_exit_mv",
        "rt_arena_unwind_to",
        "rt_alloc_clo"
    ]

# Select reachable raw routines and, for static x86 ELFs only, their portable data pre-interns (also dropping PAL-only
# data on static targets), keeping complete signatures and function label map for lowering and lookup.
def xa_air_rt_shaken_raw_from_refs_opts(target, u_refs, extra_roots, trim_data, index):
    forms = xa_air_rt_full_merged_forms_for(target)
    maps = xa_air_rt_raw_build_maps_and_lbls(forms, {}, {}, xa_air_rt_default_sigs(), None, {})
    body_m = nth(0, maps)
    alias_m = nth(1, maps)
    sigs = nth(2, maps)
    err_roots = nth(3, maps)
    lbl_map = xa_air_rt_add_tramp_lbls(nth(4, maps))
    wl0 = xa_rev_prepend(
        err_roots,
        xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_rev_prepend(extra_roots, u_refs))
    )
    bclo_tbl = xa_air_rt_bclo_table()
    visited = (
        xa_air_rt_raw_worklist_indexed(wl0, {}, alias_m, body_m, target, bclo_tbl, index)
        if al_truthy(trim_data)
        else xa_air_rt_raw_worklist(wl0, {}, alias_m, body_m, target, bclo_tbl)
    )
    kept_forms0 = xa_air_rt_raw_filter_forms(forms, visited, None)
    kept_forms = (
        xa_air_rt_drop_pal_data(kept_forms0, xa_air_rt_pal_data_label_set(xa_air_rt_pal_data(), {}), al_bool((not (xa_sb_get("rt_ffi_trap_msg", visited) is None))), None)
        if al_truthy(xa_air_rt_static_target_p(target))
        else kept_forms0
    )
    dr = xa_air_rt_split_mod_items(kept_forms, None, None)
    return [
        (xa_air_rt_raw_live_data(head(dr), visited, None) if al_truthy(trim_data) else head(dr)),
        tail(dr),
        sigs,
        lbl_map
    ]

# Pre-shakes raw merged runtime routines before lowering to skip dead routines, returning (rt-mod . full-lbl-map).
def xa_air_rt_shaken_mod_from_refs_opts(target, u_refs, extra_roots, fix_eff_p):
    raw = xa_air_rt_shaken_raw_from_refs(target, u_refs, extra_roots)
    fns0 = xa_air_rt_lower_routines(nth(1, raw), target, nth(2, raw))
    fns = (xa_air_l_fix_effects_opts(fns0, True) if al_truthy(fix_eff_p) else fns0)
    return cons(xa_air_mk_mod("xa_rt_full", nth(0, raw), fns, ["privileged"]), nth(3, raw))

# Splits the complete merged runtime WITHOUT lowering its routines, returning (data rforms sigs full-lbl-map);
# lowering each rform with `xa-air-rt-lower-routine-sigs` reproduces `xa-air-rt-full-mod-and-lbl-map` exactly.
def xa_air_rt_full_raw_and_lbl_map():
    forms = xa_air_rt_full_merged_forms()
    sigs = xa_air_rt_scan_mod_sigs(forms, xa_air_rt_default_sigs())
    dr = xa_air_rt_split_mod_items(forms, None, None)
    return [head(dr), tail(dr), sigs, xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(forms, {}))]

# Builds a name -> t membership map over raw (routine ...) forms (stands in for lowered-function lookups).
def xa_air_rt_rform_names_map(rforms, m):
    if (rforms is None):
        return m
    else:
        nm = xa_air_rt_routine_name(head(rforms))
        return xa_air_rt_rform_names_map(tail(rforms), (xa_sb_put(nm, True, m) if stringp(nm) else m))

# Returns one lowered function's distinct builtin-closure labels in first-occurrence order (per-function slice
# of `xa-air-rt-collect-fns-bclos`, so parallel workers can scan their own functions).
def xa_air_rt_fn_bclo_list(fn, tbl):
    blks = xa_air_fn_blocks(fn)
    return reverse(tail(xa_air_rt_collect_blks_bclos(blks, 0, xa_air_v_nblks(blks), tbl, {}, None)))

# Per-function builtin-closure label lists for a lowered function list (module order).
def xa_air_rt_fns_bclo_lists(fns, tbl, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_air_rt_fns_bclo_lists(tail(fns), tbl, cons(xa_air_rt_fn_bclo_list(head(fns), tbl), acc))

# Appends the not-yet-seen labels of one ordered label list onto a (seen . acc-rev) accumulator pair.
def xa_air_rt_merge_bclo_list(xs, seen, acc):
    if (xs is None):
        return cons(seen, acc)
    elif al_truthy(xa_sb_has_p(head(xs), seen)):
        return xa_air_rt_merge_bclo_list(tail(xs), seen, acc)
    else:
        return xa_air_rt_merge_bclo_list(tail(xs), xa_sb_put(head(xs), True, seen), cons(head(xs), acc))

# Folds per-function builtin-closure lists (in module function order) into a global (seen . acc-rev) pair,
# matching a sequential `xa-air-rt-collect-fns-bclos` scan of the same functions.
def xa_air_rt_merge_fn_bclo_lists(lists, seen, acc):
    if (lists is None):
        return cons(seen, acc)
    else:
        m = xa_air_rt_merge_bclo_list(head(lists), seen, acc)
        return xa_air_rt_merge_fn_bclo_lists(tail(lists), head(m), tail(m))

# Same result as `xa-air-rt-collect-bclo-refs` for a runtime module whose functions were scanned per function
# (`fn-lists`, module order) instead of materialized: then data, `cmod` data and `cmod` quotes are scanned.
def xa_air_rt_bclo_refs_from_fn_lists(fn_lists, data, cmod, tbl):
    r0 = xa_air_rt_merge_fn_bclo_lists(fn_lists, {}, None)
    r1 = xa_air_rt_scan_sexp_bclos(data, tbl, head(r0), tail(r0))
    r2 = (
        r1
        if (cmod is None)
        else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(cmod), tbl, head(r1), tail(r1))
    )
    r3 = (
        r2
        if (cmod is None)
        else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(cmod), tbl, head(r2), tail(r2))
    )
    return reverse(tail(r3))

# Pre-shakes and lowers the portable runtime from a user AIR module's references with optional effect fixup.
def xa_air_rt_shaken_mod_and_lbl_map_opts(target, user_lmod, extra_roots, fix_eff_p):
    u_refs = (
        None
        if (user_lmod is None)
        else xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(user_lmod), None)
    )
    return xa_air_rt_shaken_mod_from_refs_opts(target, u_refs, extra_roots, fix_eff_p)

# Pre-shakes and lowers the portable runtime (without effect fixup) together with its full label map.
def xa_air_rt_shaken_mod_and_lbl_map(target, user_lmod, extra_roots):
    return xa_air_rt_shaken_mod_and_lbl_map_opts(target, user_lmod, extra_roots, None)

# Returns only the pre-shaken lowered AIR runtime module for a user program and extra roots.
def xa_air_rt_shaken_mod(target, user_lmod, extra_roots):
    return head(xa_air_rt_shaken_mod_and_lbl_map_opts(target, user_lmod, extra_roots, None))

# Deduplicates runtime symbol names while preserving stable export order for the JIT symbol table.
def xa_air_rt_jit_syms_dedup(xs, seen, acc):
    if (xs is None):
        return reverse(acc)
    else:
        s = head(xs)
        if (stringp(s) and (xa_sb_get(s, seen) is None)):
            return xa_air_rt_jit_syms_dedup(tail(xs), xa_sb_put(s, True, seen), cons(s, acc))
        else:
            return xa_air_rt_jit_syms_dedup(tail(xs), seen, acc)

# Emits the x86-64 O(1)-stack return-guard and MV-truncation trampoline (`rt_tail_guard`, `rt_tail_guard_ret`,
# `rt_tail_guard_chk`) onto an xa-asm accumulator.
# Entry (via jmp after caller epilogue): rdi..r9 = args 0..5, r10 = clo, r11 = target code addr,
# rax = guard code (0 = MV truncation only, 1..21 = primitive type guard + MV truncation).
# Pushes at most one 0-GC-slot frame ([rbp-8] = 0, [rbp-16] = 45-bit exact-order guard state):
#   bits  2..21: mask_B  (non-fix guards inner to the most recent fix guard)
#   bit   22   : has_fix (whether code 1 / i64 guard is active)
#   bits 23..44: mask_A  (non-fix guards outer to the most recent fix guard, shifted by 23)
def xa_air_rt_emit_tail_guard_x64_onto(acc):
    return xa_asm(
        acc,
        label("rt_tail_guard"),
        push(0),
        push(1),
        push(7),
        lea_rip(7, "rt_tail_guard_ret"),
        mov_rm(1, 4, 24),
        cmp_rr(1, 7),
        jcc("ne", ".Lrt_tg_push_new"),
        cmp_ri(0, 0),
        jcc("e", ".Lrt_tg_go"),
        cmp_ri(0, 1),
        jcc("ne", ".Lrt_tg_upd_b"),
        mov_rm(1, 4, 32),
        mov_rr(7, 1),
        and_ri(7, 4194300),
        shl_ri(7, 23),
        and_ri(1, -4194304),
        or_rr(1, 7),
        or_ri(1, 4194304),
        mov_mr(4, 32, 1),
        jmp(".Lrt_tg_go"),
        label(".Lrt_tg_upd_b"),
        mov_rr(1, 0),
        mov_ri(7, 1),
        shl_rcl(7),
        mov_rm(1, 4, 32),
        or_rr(1, 7),
        mov_mr(4, 32, 1),
        label(".Lrt_tg_go"),
        pop(7),
        pop(1),
        pop(0),
        jmp_r(11),
        label(".Lrt_tg_push_new"),
        cmp_ri(0, 0),
        jcc("e", ".Lrt_tg_push"),
        cmp_ri(0, 1),
        jcc("ne", ".Lrt_tg_init_b"),
        mov_ri(0, 4194304),
        jmp(".Lrt_tg_push"),
        label(".Lrt_tg_init_b"),
        mov_rr(1, 0),
        mov_ri(0, 1),
        shl_rcl(0),
        label(".Lrt_tg_push"),
        pop(7),
        pop(1),
        add_ri(4, 8),
        push(5),
        mov_rr(5, 4),
        push_i(0),
        push(0),
        call_r(11),
        label("rt_tail_guard_ret"),
        mov_rm(11, 5, -16),
        and_ri(11, 4194300),
        call(".Lrt_tg_chk_mask"),
        mov_rm(11, 5, -16),
        test_ri(11, 4194304),
        jcc("e", ".Lrt_tg_p3"),
        mov_ri(11, 1),
        call("rt_tail_guard_chk"),
        label(".Lrt_tg_p3"),
        mov_rm(11, 5, -16),
        shr_ri(11, 23),
        call(".Lrt_tg_chk_mask"),
        mov_gsi64(224, 0),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label(".Lrt_tg_chk_mask"),
        cmp_ri(11, 0),
        jcc("e", ".Lrt_tg_cm_done"),
        push(11),
        bsf_rr(11, 11),
        call("rt_tail_guard_chk"),
        pop(11),
        lea_rm(10, 11, -1),
        and_rr(11, 10),
        jmp(".Lrt_tg_chk_mask"),
        label(".Lrt_tg_cm_done"),
        ret(),
        label("rt_tail_guard_chk"),
        mov_gsi64(224, 0),
        cmp_ri(11, 0),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(11, 1),
        jcc("ne", ".Lrt_tg_c6"),
        test_ri(0, 7),
        jcc("e", ".Lrt_tg_ok"),
        mov_rr(7, 0),
        mov_rr(6, 0),
        jmp("rt_err_i64_val"),
        label(".Lrt_tg_c6"),
        cmp_ri(11, 6),
        jcc("ne", ".Lrt_tg_c17"),
        cmp_ri(0, 7),
        jcc("e", ".Lrt_tg_ok"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(10, 1),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_c17"),
        cmp_ri(11, 17),
        jcc("ne", ".Lrt_tg_c7"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(10, 0),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 6),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(10, 0, -5),
        and_ri(10, 248),
        cmp_ri(10, 216),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_c7"),
        cmp_ri(11, 7),
        jcc("ne", ".Lrt_tg_tags"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(10, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(10, 0, -5),
        and_ri(10, 248),
        cmp_ri(10, 104),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 120),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 152),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_tags"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(11, 3),
        jcc("ne", ".Lrt_tg_t4"),
        cmp_ri(10, 2),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t4"),
        cmp_ri(11, 4),
        jcc("ne", ".Lrt_tg_t5"),
        cmp_ri(10, 3),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t5"),
        cmp_ri(11, 5),
        jcc("ne", ".Lrt_tg_t9"),
        cmp_ri(10, 1),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t9"),
        cmp_ri(11, 9),
        jcc("ne", ".Lrt_tg_t18"),
        cmp_ri(10, 4),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t18"),
        cmp_ri(11, 18),
        jcc("ne", ".Lrt_tg_sub"),
        cmp_ri(10, 6),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_sub"),
        cmp_ri(10, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(10, 0, -5),
        and_ri(10, 248),
        cmp_ri(11, 2),
        jcc("ne", ".Lrt_tg_s8"),
        cmp_ri(10, 216),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s8"),
        cmp_ri(11, 8),
        jcc("ne", ".Lrt_tg_s10"),
        cmp_ri(10, 168),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s10"),
        cmp_ri(11, 10),
        jcc("ne", ".Lrt_tg_s11"),
        cmp_ri(10, 200),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s11"),
        cmp_ri(11, 11),
        jcc("ne", ".Lrt_tg_s12"),
        cmp_ri(10, 72),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s12"),
        cmp_ri(11, 12),
        jcc("ne", ".Lrt_tg_s13"),
        cmp_ri(10, 136),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s13"),
        cmp_ri(11, 13),
        jcc("ne", ".Lrt_tg_s14"),
        cmp_ri(10, 56),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s14"),
        cmp_ri(11, 14),
        jcc("ne", ".Lrt_tg_s15"),
        cmp_ri(10, 88),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s15"),
        cmp_ri(11, 15),
        jcc("ne", ".Lrt_tg_s16"),
        cmp_ri(10, 184),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s16"),
        cmp_ri(11, 16),
        jcc("ne", ".Lrt_tg_s19"),
        cmp_ri(10, 248),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s19"),
        cmp_ri(11, 19),
        jcc("ne", ".Lrt_tg_s20"),
        cmp_ri(10, 176),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s20"),
        cmp_ri(11, 20),
        jcc("ne", ".Lrt_tg_s21"),
        cmp_ri(10, 120),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s21"),
        cmp_ri(11, 21),
        jcc("ne", "rt_err_type"),
        cmp_ri(10, 152),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_ok"),
        ret()
    )

# Raw-pointer FD builtins (`sys-fd-read-ptr`, `sys-fd-read-exact-ptr`, `sys-fd-write-ptr`, which need `io` + `ffi`):
# their entry routines and builtin closures.
def xa_air_rt_raw_fd_ptr_sym_p(s):
    return (
        al_equal(s, "rt_b_sys_fd_read_ptr") or
        (
            al_equal(s, "rt_b_sys_fd_read_exact_ptr") or
            (
                al_equal(s, "rt_b_sys_fd_write_ptr") or
                (
                    al_equal(s, "rt_clo_sys_fd_read_ptr") or
                    (al_equal(s, "rt_clo_sys_fd_read_exact_ptr") or al_equal(s, "rt_clo_sys_fd_write_ptr"))
                )
            )
        )
    )

# Predicate excluding --lib/PAL/FFI routines from the static zero-libc ELF64 JIT symbol table. JIT units, Tier-1
# sandboxes included, are never granted `ffi`, so nothing that touches raw memory is linkable from one: `rt_ffi_*`,
# the in-place `rt_fbip_ffi_*`, the `rt_clo_ffi_*` builtin closures and the raw-pointer `sys-fd-*-ptr` symbols.
def xa_air_rt_jit_skip_key_p(s):
    return (
        (
            True
            if ((al_len(s) >= 7) and al_equal(al_sub(s, 0, 7), "rt_lib_"))
            else (
                True
                if ((al_len(s) >= 7) and al_equal(al_sub(s, 0, 7), "rt_pal_"))
                else (
                    True
                    if ((al_len(s) >= 7) and al_equal(al_sub(s, 0, 7), "rt_ffi_"))
                    else (
                        True
                        if ((al_len(s) >= 12) and al_equal(al_sub(s, 0, 12), "rt_fbip_ffi_"))
                        else (
                            True
                            if ((al_len(s) >= 11) and al_equal(al_sub(s, 0, 11), "rt_clo_ffi_"))
                            else al_or(xa_air_rt_raw_fd_ptr_sym_p(s), lambda: al_equal(s, "rt_init_main_tc"))
                        )
                    )
                )
            )
        )
        if stringp(s)
        else None
    )

# Tail-recursively filters out --lib/PAL/FFI symbols from the static JIT symbol list.
def xa_air_rt_jit_filter_keys(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        return xa_air_rt_jit_filter_keys(tail(xs), (acc if al_truthy(xa_air_rt_jit_skip_key_p(x)) else cons(x, acc)))

# Builds the complete exported JIT symbol list (runtime functions, trampolines, BSS globals, and rt_clo_* closures).
def xa_air_rt_jit_syms_from(lmap):
    bclo = xa_air_rt_bclo_table()
    tramps = [
        "_start",
        "rt_gc_entry",
        "rt_call_clo",
        "rt_call_clo_vec",
        "rt_tail_guard",
        "rt_tail_guard_chk",
        "rt_b_xa_try",
        "rt_unwind_return",
        "rt_bad_ret",
        "rt_try_catch",
        "rt_clone_thread",
        "rt_jit_invoke_tramp",
        "rt_sb_longjmp",
        "rt_sha256_blocks_shani",
        "rt_cons_slow",
        "rt_f64_xmm0_to_int",
        "rt_bytes_notstr",
        "rt_err_i64_r0",
        "rt_err_i64_r1",
        "rt_err_i64_r2",
        "rt_err_i64_r3",
        "rt_err_i64_r4",
        "rt_err_i64_r5",
        "rt_err_i64_r6",
        "rt_err_i64_r7",
        "rt_err_i64_r8",
        "rt_err_i64_r9",
        "rt_err_i64_r10",
        "rt_err_i64_r11",
        "rt_err_i64_r12",
        "rt_err_i64_r13",
        "rt_err_i64_r14",
        "rt_err_i64_r15"
    ]
    globals = [
        "xa_bss_base",
        "rt_static_roots_start",
        "rt_val_t",
        "rt_val_empty_str",
        "rt_user_cli_list",
        "rt_cli_call_args",
        "rt_static_roots_end",
        "rt_str_empty",
        "rt_jit_symtab",
        "rt_opt_sbworker",
        "rt_dyn_roots_head",
        "rt_mut_roots_head",
        "rt_const_roots_head",
        "rt_arena_stack",
        "rt_rem_head",
        "rt_cli_argc",
        "rt_cli_argv",
        "rt_cli_envp",
        "rt_main_stk_limit",
        "rt_const_frozen",
        "rt_perm_lock",
        "rt_perm_ptr",
        "rt_perm_end",
        "rt_sym_lock",
        "rt_sym_buckets",
        "rt_hash_seed",
        "rt_semi_size",
        "rt_multicore_active",
        "rt_weak_swept",
        "rt_node_id",
        "rt_next_local_id",
        "rt_actor_lock",
        "rt_actor_buckets",
        "rt_mon_fl_lock",
        "rt_mon_freelist",
        "rt_msg_slab_lock",
        "rt_msg_slab_head",
        "rt_msg_slab_cnt",
        "rt_xf_blk_lock",
        "rt_xf_blk_head",
        "rt_xf_blk_cnt",
        "rt_dead_thr_lock",
        "rt_dead_thr_head",
        "rt_pool_lock",
        "rt_pool_inited",
        "rt_pool_nworkers",
        "rt_pool_wake_seq",
        "rt_pool_l0_lock",
        "rt_pool_l0_job",
        "rt_pool_l0_gen",
        "rt_pool_l0_done",
        "rt_pool_l0_scratch",
        "rt_pool_l0_inline_job",
        "rt_pool_l1_lock",
        "rt_pool_l1_job",
        "rt_pool_l1_done",
        "rt_pool_l1_helpers",
        "rt_pool_l1_inline_job",
        "rt_pool_fut_lock",
        "rt_pool_fut_ring",
        "rt_pool_fut_head",
        "rt_pool_fut_tail",
        "rt_peer_lock",
        "rt_peer_buckets",
        "rt_listen_fd",
        "rt_listen_port",
        "rt_tcp_conn_cnt",
        "rt_remote_pend",
        "rt_cpend_next",
        "rt_conn_pend",
        "rt_hs_next",
        "rt_hs_slots",
        "rt_ux_fd_lock",
        "rt_ux_fd_generation",
        "rt_unix_fd_tab",
        "rt_shm_generation",
        "rt_shm_tab",
        "rt_proc_lock",
        "rt_proc_generation",
        "rt_rl_stdin_poison",
        "rt_proc_tab",
        "rt_has_avx2_fma",
        "rt_has_sha_ni"
    ]
    all = xa_append_fast(
        xa_air_rt_jit_filter_keys(map_keys(lmap), None),
        xa_append_fast(tramps, xa_append_fast(globals, xa_air_rt_jit_filter_keys(map_keys(bclo), None)))
    )
    return xa_air_rt_jit_syms_dedup(all, {}, None)

# Returns the full deduplicated JIT runtime symbol table derived from the full merged label map.
def xa_air_rt_jit_syms():
    return xa_air_rt_jit_syms_from(xa_air_rt_full_fn_lbl_map())

# Tests whether a symbol references any JIT or sandbox runtime entry point or closure.
def xa_air_rt_jit_ref_p(sym_2):
    return (
        al_equal(sym_2, "rt_b_xa_jit_call") or
        (
            al_equal(sym_2, "rt_b_xa_jit_sandbox") or
            (
                al_equal(sym_2, "rt_b_xa_jit_sandbox_stats") or
                (
                    al_equal(sym_2, "rt_b_xa_jit_sandbox_isolated") or
                    (
                        al_equal(sym_2, "rt_build_jit_symalist") or
                        (
                            al_equal(sym_2, "rt_clo_xa_jit_call") or
                            (
                                al_equal(sym_2, "rt_clo_xa_jit_sandbox") or
                                (
                                    al_equal(sym_2, "rt_clo_xa_jit_sandbox_stats") or
                                    al_equal(sym_2, "rt_clo_xa_jit_sandbox_isolated")
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Reports whether any symbol in a reference list invokes JIT or sandbox runtime support.
def xa_air_rt_any_jit_ref_p(refs):
    if (refs is None):
        return None
    elif al_truthy(xa_air_rt_jit_ref_p(head(refs))):
        return True
    else:
        return xa_air_rt_any_jit_ref_p(tail(refs))

# Tests whether a compiled module defines a JIT compiler entry function (xa-jit-compile*).
def xa_air_rt_jit_fn_name_p(nm):
    return (
        al_equal(nm, "xa-jit-compile") or
        (
            al_equal(nm, "xa-jit-compile-sandbox") or
            (al_equal(nm, "xa_jit_compile") or al_equal(nm, "xa_jit_compile_sandbox"))
        )
    )

# Reports whether any function in a module is a JIT compiler entry point.
def xa_air_rt_any_jit_fn_p(fns):
    if (fns is None):
        return None
    elif al_truthy(xa_air_rt_jit_fn_name_p(xa_air_fn_name(head(fns)))):
        return True
    else:
        return xa_air_rt_any_jit_fn_p(tail(fns))

# Determines whether a lowered module requires the full JIT symbol table and unshaken runtime exports.
def xa_air_rt_mod_uses_jit_p(lmod):
    if (lmod is None):
        return None
    else:
        return al_or(
            xa_air_rt_any_jit_fn_p(xa_air_mod_funcs(lmod)),
            lambda: al_or(
                xa_air_rt_any_jit_ref_p(xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(lmod), None)),
                lambda: xa_air_rt_any_jit_ref_p(xa_air_rt_collect_bclo_refs(lmod, None))
            )
        )

# Filters candidate JIT symbol names to those actually defined in the linked symbol map.
def xa_air_rt_filter_defined_syms(syms, def_map, acc):
    if (syms is None):
        return reverse(acc)
    else:
        s = head(syms)
        return xa_air_rt_filter_defined_syms(tail(syms), def_map, (acc if (xa_sb_get(s, def_map) is None) else cons(s, acc)))

# Builds a name-presence map from a list of AIR functions for subset parity assertions.
def xa_air_rt_fn_names_map(fns, m):
    if (fns is None):
        return m
    else:
        return xa_air_rt_fn_names_map(tail(fns), xa_sb_put(xa_air_fn_name(head(fns)), True, m))

# Checks that every function in a list is present in a target name map.
def xa_air_rt_fn_subset_p(fns, target_m):
    if (fns is None):
        return True
    elif (xa_sb_get(xa_air_fn_name(head(fns)), target_m) is None):
        return None
    else:
        return xa_air_rt_fn_subset_p(tail(fns), target_m)

# True when IR instructions a, b are `(15 r lbl)` (lea-rip) then `(71 360 r)`: lbl becomes the gs:[360] landing pad
# that rt_sb_longjmp jumps to.
def xa_air_rt_m4b_pad_pair_p(a, b):
    return (
        pairp(a) and
        (
            pairp(b) and
            (
                al_equal(head(a), 15) and
                (al_equal(head(b), 71) and (al_equal(nth(1, b), 360) and al_equal(nth(2, b), nth(1, a))))
            )
        )
    )

# Collects, in order, every rt_sb_longjmp landing-pad label the M4b x86-64 trampoline IR xs publishes in gs:[360].
def xa_air_rt_m4b_unwind_pads(xs, acc):
    if ((xs is None) or (tail(xs) is None)):
        return reverse(acc)
    elif al_truthy(xa_air_rt_m4b_pad_pair_p(head(xs), head(tail(xs)))):
        return xa_air_rt_m4b_unwind_pads(tail(tail(xs)), cons(nth(2, head(xs)), acc))
    else:
        return xa_air_rt_m4b_unwind_pads(tail(xs), acc)

# Returns the IR instructions after the label `(0 lbl)` in xs, or nil when xs never defines lbl.
def xa_air_rt_m4b_after_label(xs, lbl):
    if (xs is None):
        return None
    elif (pairp(head(xs)) and al_equal(head(head(xs)), 0) and al_equal(nth(1, head(xs)), lbl)):
        return tail(xs)
    else:
        return xa_air_rt_m4b_after_label(tail(xs), lbl)

# True when the straight-line prefix xs of a landing pad (up to its first label, branch, call, ret or jmp-r) reloads
# each GC-root callee-saved register rbx/r14/r15 from an rbp frame slot (`(2 reg 5 off)`) and keeps it; flags r3/r14/r15
# record the reloads seen so far, and a later mov-rr / mov-ri / gs load into that register clears its flag.
def xa_air_rt_m4b_pad_reloads_p(xs, r3, r14, r15):
    if (xs is None):
        return None
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else -1)
        stop = (
            al_equal(op, 0) or
            (
                al_equal(op, 5) or
                (al_equal(op, 7) or (al_equal(op, 9) or (al_equal(op, 21) or al_equal(op, 60))))
            )
        )
        ld = (al_equal(op, 2) and al_equal(nth(2, ins), 5))
        wr = (al_equal(op, 1) or (al_equal(op, 4) or al_equal(op, 70)))
        dst = (nth(1, ins) if (al_truthy(ld) or al_truthy(wr)) else -1)
        if al_truthy(stop):
            return ((r15 if al_truthy(r14) else None) if al_truthy(r3) else None)
        else:
            return xa_air_rt_m4b_pad_reloads_p(tail(xs), (ld if al_equal(dst, 3) else r3), (ld if al_equal(dst, 14) else r14), (ld if al_equal(dst, 15) else r15))

# Returns the landing pads in lbls whose straight-line prefix in the trampoline IR ir reaches a call (or any branch)
# before reloading rbx/r14/r15 from the counted frame. rt_sb_longjmp restores the entry-time TC+376..392 copies,
# which no GC updates, and rt_gc_entry pushes those registers as roots.
def xa_air_rt_m4b_stale_pads(ir, lbls, acc):
    if (lbls is None):
        return reverse(acc)
    else:
        return xa_air_rt_m4b_stale_pads(ir, tail(lbls), (
            acc
            if al_truthy(xa_air_rt_m4b_pad_reloads_p(xa_air_rt_m4b_after_label(ir, head(lbls)), None, None, None))
            else cons(head(lbls), acc)
        ))

# True when the string s is an element of the list xs.
def xa_air_rt_m4b_str_in_p(s, xs):
    if (xs is None):
        return None
    elif al_equal(head(xs), s):
        return True
    else:
        return xa_air_rt_m4b_str_in_p(s, tail(xs))

# Verifies the full M4b merged runtime on x86-64 and aarch64, label-map parity, pre-shaken vs post-shaken soundness,
# and that every x86-64 rt_sb_longjmp landing pad reloads its GC-updated rbx/r14/r15 before any call.
def xa_air_rt_m4b_selftest():
    m_x64 = xa_air_rt_full_mod("x86-64")
    m_a64 = xa_air_rt_full_mod("aarch64")
    vx64 = xa_air_verify_mod_opts(m_x64, True)
    va64 = xa_air_verify_mod_opts(m_a64, True)
    e0 = (
        None
        if al_truthy(head(vx64))
        else cons(("x64 full verify failed: " + str(nth(1, vx64))), None)
    )
    e1 = (e0 if al_truthy(head(va64)) else cons(("a64 full verify failed: " + str(nth(1, va64))), e0))
    lmap = xa_air_rt_full_fn_lbl_map()
    lowered_lmap = (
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
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            xa_sb_put("rt_sha256_blocks_shani", ["rt_sha256_blocks_shani", None, 3], __th_11)
                                                                                    )(xa_sb_put("xa_init_program", ["xa_init_program", None, 0], __th_10))
                                                                            )(xa_sb_put("rt_lib_run_init_on_tc", ["rt_lib_run_init_on_tc", None, 1], __th_9))
                                                                    )(xa_sb_put("rt_sb_longjmp", ["rt_sb_longjmp", None, 1], __th_8))
                                                            )(xa_sb_put("rt_jit_invoke_tramp", ["rt_jit_invoke_tramp", None, 7], __th_7))
                                                    )(xa_sb_put("rt_clone_thread", ["rt_clone_thread", None, 4], __th_6))
                                            )(xa_sb_put("rt_unwind_return", ["rt_unwind_return", None, 1], __th_5))
                                    )(xa_sb_put("rt_b_xa_try", ["rt_b_xa_try", None, 1], __th_4))
                            )(xa_sb_put("rt_call_clo_vec", ["rt_call_clo_vec", None, 2], __th_3))
                    )(xa_sb_put("rt_call_clo", ["rt_call_clo", None, 3], __th_2))
            )(xa_sb_put("rt_gc_entry", ["rt_gc_entry", None, 0], __th_1))
    )(xa_air_rt_build_fn_lbl_loop(xa_air_mod_funcs(m_x64), {}))
    e2 = (
        e1
        if (al_equal(lmap, lowered_lmap) and
            al_equal(tail(xa_sb_get("rt_b_sha256", lmap)), ["rt_b_sha256", None, 1]) and
            al_equal(tail(xa_sb_get("rt_b_hmac_sha256", lmap)), ["rt_b_hmac_sha256", None, 2]) and
            al_equal(tail(xa_sb_get("rt_b_funcall", lmap)), ["rt_b_funcall", None, -1]) and
            al_equal(tail(xa_sb_get("rt_b_apply", lmap)), ["rt_b_apply", None, -1]) and
            al_equal(tail(xa_sb_get("rt_b_xa_jit_sandbox", lmap)), ["rt_b_xa_jit_sandbox", None, -1]) and
            al_equal(tail(xa_sb_get("rt_clone_thread", lmap)), ["rt_clone_thread", None, 4]) and
            al_equal(tail(xa_sb_get("rt_jit_invoke_tramp", lmap)), ["rt_jit_invoke_tramp", None, 7]) and
            al_equal(tail(xa_sb_get("rt_call_clo_vec", lmap)), ["rt_call_clo_vec", None, 2]) and
            al_equal(tail(xa_sb_get("rt_lib_run_init_on_tc", lmap)), ["rt_lib_run_init_on_tc", None, 1]) and
            al_equal(tail(xa_sb_get("xa_init_program", lmap)), ["xa_init_program", None, 0]))
        else cons("full fn-lbl-map check failed", e1)
    )
    shk_x64 = xa_air_rt_shake_mod(None, m_x64, None)
    shk_pr_x64 = xa_air_rt_shaken_mod_and_lbl_map_opts("x86-64", None, None, True)
    shkn_x64 = head(shk_pr_x64)
    shk_a64 = xa_air_rt_shake_mod(None, m_a64, None)
    shkn_a64 = head(xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", None, None, True))
    vshk_x64 = xa_air_verify_mod_opts(shkn_x64, True)
    vshk_a64 = xa_air_verify_mod_opts(shkn_a64, True)
    e3 = (
        e2
        if (al_truthy(head(vshk_x64)) and
            al_truthy(head(vshk_a64)) and
            al_equal(tail(shk_pr_x64), lmap) and
            al_truthy(xa_air_rt_fn_subset_p(xa_air_mod_funcs(shk_x64), xa_air_rt_fn_names_map(xa_air_mod_funcs(shkn_x64), {}))) and
            al_truthy(xa_air_rt_fn_subset_p(xa_air_mod_funcs(shk_a64), xa_air_rt_fn_names_map(xa_air_mod_funcs(shkn_a64), {}))))
        else cons("shaken-mod parity/verify failed", e2)
    )
    tramp_ir = xa_air_m4b_trampoline_ir()
    pads = xa_air_rt_m4b_unwind_pads(tramp_ir, None)
    stale = xa_air_rt_m4b_stale_pads(tramp_ir, pads, None)
    e4 = (cons(("m4b unwind landing pads not found: " + str(pads)), e3) if (not (al_truthy(xa_air_rt_m4b_str_in_p("rt_sb_catch", pads)) and
        al_truthy(xa_air_rt_m4b_str_in_p("rt_try_catch", pads)))) else (e3 if (stale is None) else cons(("m4b unwind landing pads use stale TC+376..392 rbx/r14/r15: " + str(stale)), e3)))
    if (e4 is None):
        return [True, "xa-air-rt-m4b-selftest", xa_list_len(xa_air_mod_funcs(m_x64))]
    else:
        return [None, "xa-air-rt-m4b-selftest", reverse(e4)]

# Asserts that every GC/allocator routine carries noguard and never declares a GC-traced val SSA slot.
def xa_air_rt_check_gc_nogc_slots(fns, names, errs):
    if (names is None):
        return errs
    else:
        nm = head(names)
        fn = xa_air_rt_find_fn(fns, nm)
        if (fn is None):
            return xa_air_rt_check_gc_nogc_slots(fns, tail(names), cons(("missing GC fn: " + nm), errs))
        else:
            has_val = xa_air_rt_valtbl_has_val_p(xa_air_fn_valord(fn), xa_air_fn_valtbl(fn))
            has_ng = xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "noguard")
            e1 = (cons(("GC fn uses val type (N>0): " + nm), errs) if al_truthy(has_val) else errs)
            e2 = (e1 if al_truthy(has_ng) else cons(("GC fn missing noguard: " + nm), e1))
            return xa_air_rt_check_gc_nogc_slots(fns, tail(names), e2)

# Finds a lowered AIR function by exact string name in a module's function list.
def xa_air_rt_find_fn(fns, nm):
    if (fns is None):
        return None
    elif al_equal(xa_air_fn_name(head(fns)), nm):
        return head(fns)
    else:
        return xa_air_rt_find_fn(tail(fns), nm)

# Checks whether a lowered function's SSA value table contains any GC-traced "val"-typed slot.
def xa_air_rt_valtbl_has_val_p(vord, valtbl):
    if (vord is None):
        return None
    else:
        e = xa_sb_get(head(vord), valtbl)
        ty = (None if (e is None) else nth(1, tail(e)))
        if (stringp(ty) and al_equal(ty, "val")):
            return True
        else:
            return xa_air_rt_valtbl_has_val_p(tail(vord), valtbl)

# Checks whether any instruction in a block issues a direct call to a named target routine.
def xa_air_rt_insts_call_p(insts, i, n, target):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(ins)
        args = xa_air_inst_args(ins)
        if (al_equal(op, "call") and pairp(args) and al_equal(head(args), [sym("imm-sym"), target])):
            return True
        else:
            return xa_air_rt_insts_call_p(insts, al_wrap((i + 1)), n, target)

# Checks whether any block in a function calls or tailcalls a named target routine.
def xa_air_rt_blks_call_p(blocks, b, nb, target):
    if (b >= nb):
        return None
    else:
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        targs = (None if (tm is None) else xa_air_term_args(tm))
        if (al_truthy(xa_air_rt_insts_call_p(insts, 0, xa_air_v_ninsts(insts), target)) or
            ((not (tm is None)) and
                al_equal(xa_air_term_op(tm), "tailcall") and
                pairp(targs) and
                al_equal(head(targs), [sym("imm-sym"), target]))):
            return True
        else:
            return xa_air_rt_blks_call_p(blocks, al_wrap((b + 1)), nb, target)

# Reports whether a lowered AIR function directly calls or tailcalls a given target symbol.
def xa_air_rt_fn_calls_p(fn, target):
    blocks = xa_air_fn_blocks(fn)
    return xa_air_rt_blks_call_p(blocks, 0, xa_air_v_nblks(blocks), target)

# Returns the first non-void return operand found across a function's basic blocks.
def xa_air_rt_blks_ret_op(blocks, b, nb):
    if (b >= nb):
        return None
    else:
        blk = xa_air_v_blk_at(blocks, b)
        tm = xa_air_blk_term(blk)
        targs = (None if (tm is None) else xa_air_term_args(tm))
        if ((not (tm is None)) and al_equal(xa_air_term_op(tm), "ret") and pairp(targs)):
            return head(targs)
        else:
            return xa_air_rt_blks_ret_op(blocks, al_wrap((b + 1)), nb)

# Extracts the return operand of a single-return test function for selftest assertions.
def xa_air_rt_fn_ret_op(fn):
    blocks = xa_air_fn_blocks(fn)
    return xa_air_rt_blks_ret_op(blocks, 0, xa_air_v_nblks(blocks))

# Selftest probe: lowers a one-routine module returning (arch-id) for the named target descriptor and reports
# whether it folded to the constant want (1 for AArch64 targets, 0 for x86-64).
def xa_air_rt_selftest_arch_td_p(tname, want):
    m = xa_air_rt_lower_mod_groups("m4b_arch_td", xa_tgt_lookup(tname), None, [[[sym("routine"), "f_arch_td", None, sym("->"), [sym("i64")], [sym("ret"), [sym("arch-id")]]]]])
    f = xa_air_rt_find_fn(xa_air_mod_funcs(m), "f_arch_td")
    return (al_bool((not (f is None))) and al_equal(xa_air_rt_fn_ret_op(f), [sym("imm-i"), want]))

# Self-test suite verifying M4a core and M4b Alien-S v2 lowering, print/parse roundtrip, noguard GC invariants, and regressions.
def xa_air_rt_selftest():
    m_x64 = xa_air_rt_core_mod("x86-64")
    m_a64 = xa_air_rt_core_mod("aarch64")
    vx64 = xa_air_verify_mod_opts(m_x64, True)
    va64 = xa_air_verify_mod_opts(m_a64, True)
    e0 = (None if al_truthy(head(vx64)) else cons(("x64 verify failed: " + str(nth(1, vx64))), None))
    e1 = (e0 if al_truthy(head(va64)) else cons(("a64 verify failed: " + str(nth(1, va64))), e0))
    px64 = xa_air_parse_str(xa_air_print_mod(m_x64))
    e2 = (e1 if al_truthy(head(px64)) else cons(("x64 print/parse failed: " + str(tail(px64))), e1))
    e3 = xa_air_rt_check_gc_nogc_slots(xa_air_mod_funcs(m_x64), [
        "rt_alloc",
        "rt_alloc_slow",
        "rt_gc_copy",
        "rt_gc_scan_range",
        "rt_gc_scan_obj",
        "rt_gc_sweep_syms",
        "rt_gc_run",
        "rt_gc_grow_for"
    ], e2)
    lmap = xa_air_rt_core_fn_lbl_map()
    e4 = (
        e3
        if (al_equal(tail(xa_sb_get("rt_b_cons", lmap)), ["rt_b_cons", None, 2]) and
            al_equal(tail(xa_sb_get("rt_b_vec", lmap)), ["rt_b_vec", None, -1]) and
            al_equal(tail(xa_sb_get("rt_b_not", lmap)), ["rt_b_not", None, 1]) and
            al_equal(tail(xa_sb_get("rt_intern_buf", lmap)), ["rt_intern_buf", None, 2]) and
            al_equal(tail(xa_sb_get("rt_err_type", lmap)), ["rt_err_type", None, 0]))
        else cons("fn-lbl-map check failed", e3)
    )
    tmod = xa_air_rt_lower_mod("t_impl", [
        [
            sym("routine"),
            "f_impl",
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("sum"), sym("i64"), 0], [sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                    [sym("let"), [[sym("i"), sym("i64"), 99]], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]],
                    [sym("if"), [sym("=="), sym("i"), 2], [sym("continue")]],
                    [sym("if"), [sym(">"), sym("i"), 5], [sym("break")]],
                    [
                        sym("impl"),
                        [sym("x86-64"), [sym("set!"), sym("sum"), [sym("+"), sym("sum"), sym("i")]]],
                        [sym("aarch64"), [sym("set!"), sym("sum"), [sym("+"), sym("sum"), [sym("*"), sym("i"), 2]]]],
                        [sym("portable"), [sym("set!"), sym("sum"), [sym("+"), sym("sum"), sym("i")]]]
                    ]
                ],
                [sym("ret"), sym("sum")]
            ]
        ]
    ], "aarch64")
    vt = xa_air_verify_mod_opts(tmod, True)
    e5 = (e4 if al_truthy(head(vt)) else cons(("t_impl verify failed: " + str(nth(1, vt))), e4))
    grow_x64 = xa_air_rt_find_fn(xa_air_mod_funcs(m_x64), "rt_gc_grow_for")
    grow_a64 = xa_air_rt_find_fn(xa_air_mod_funcs(m_a64), "rt_gc_grow_for")
    e6 = (
        e5
        if ((not (grow_x64 is None)) and
            (not (grow_a64 is None)) and
            al_truthy(xa_air_rt_fn_calls_p(grow_x64, "rt_gc_entry")) and
            (not al_truthy(xa_air_rt_fn_calls_p(grow_x64, "rt_gc_run"))) and
            al_truthy(xa_air_rt_fn_calls_p(grow_a64, "rt_gc_entry")) and
            (not al_truthy(xa_air_rt_fn_calls_p(grow_a64, "rt_gc_run"))))
        else cons("rt_gc_grow_for gc_entry check failed", e5)
    )
    eqset_mod = xa_air_rt_lower_mod("t_eq_set", [
        [
            sym("routine"),
            "f_eq_set",
            [[sym("c"), sym("i64")], [sym("y"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [
                sym("let"),
                [[sym("x"), sym("i64"), 10]],
                [
                    sym("if"),
                    [sym("!="), sym("c"), 0],
                    [sym("set!"), sym("x"), sym("y")],
                    [sym("set!"), sym("x"), sym("y")]
                ],
                [sym("ret"), sym("x")]
            ]
        ]
    ], "x86-64")
    veq = xa_air_verify_mod_opts(eqset_mod, True)
    eqset_fn = xa_air_rt_find_fn(xa_air_mod_funcs(eqset_mod), "f_eq_set")
    e7 = (
        e6
        if (al_truthy(head(veq)) and
            (not (eqset_fn is None)) and
            al_equal(xa_air_rt_fn_ret_op(eqset_fn), [sym("var"), "y"]))
        else cons("t_eq_set check failed", e6)
    )
    m4b_forms_a = [
        [sym("data"), "d_m4b", "string", "m4b"],
        [sym("routine"), "f_arch", None, sym("->"), [sym("i64")], [sym("ret"), 999]],
        [
            sym("routine"),
            "f_mem_jit",
            None,
            sym("->"),
            [sym("i64")],
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("alloca"), 64]]],
                [sym("icache-flush"), [sym("ptr->i64"), sym("p")], 64],
                [sym("ret"), [sym("ptr->i64"), sym("p")]]
            ]
        ],
        [
            sym("routine"),
            "f_float",
            [[sym("x"), sym("i64")], [sym("a"), sym("f64")], [sym("b"), sym("f64")]],
            sym("->"),
            [sym("i64")],
            [
                sym("let*"),
                [
                    [
                        sym("c"),
                        sym("f64"),
                        [
                            sym("fadd"),
                            [sym("fsub"), [sym("fmul"), sym("a"), sym("b")], [sym("fdiv"), sym("a"), [sym("f"), 2.0]]],
                            [sym("fsqrt"), [sym("f"), 9.0]]
                        ]
                    ],
                    [sym("cf"), sym("f64"), [sym("fma"), sym("a"), sym("b"), sym("c")]],
                    [sym("d"), sym("f64"), [sym("fadd"), sym("cf"), [sym("i64->f64"), sym("x")]]],
                    [sym("f32a"), sym("f32"), [sym("f64->f32"), sym("a")]],
                    [sym("f32b"), sym("f32"), [sym("f64->f32"), sym("b")]],
                    [
                        sym("f32c"),
                        sym("f32"),
                        [
                            sym("f32-fma"),
                            sym("f32a"),
                            sym("f32b"),
                            [
                                sym("f32-add"),
                                [sym("f32-sub"), sym("f32a"), sym("f32b")],
                                [sym("f32-mul"), sym("f32a"), [sym("f32-div"), sym("f32b"), [sym("f64->f32"), [sym("f"), 2.0]]]]
                            ]
                        ]
                    ],
                    [sym("d2"), sym("f64"), [sym("fadd"), sym("d"), [sym("f32->f64"), sym("f32c")]]],
                    [
                        sym("ok"),
                        sym("b1"),
                        [
                            sym("and"),
                            [sym("f=="), sym("d2"), sym("d2")],
                            [sym("f!="), sym("d2"), [sym("f"), 0.0]],
                            [sym("f<"), [sym("f"), 1.0], [sym("f"), 2.0]],
                            [sym("f<="), [sym("f"), 1.0], [sym("f"), 1.0]],
                            [sym("f>"), [sym("f"), 2.0], [sym("f"), 1.0]],
                            [sym("f>="), [sym("f"), 2.0], [sym("f"), 2.0]],
                            [sym("f-ord"), sym("d2"), sym("d2")]
                        ]
                    ],
                    [sym("b64"), sym("i64"), [sym("f64->bits"), [sym("bits->f64"), [sym("f64->bits"), sym("d2")]]]],
                    [sym("b32"), sym("i32"), [sym("f32->bits"), [sym("bits->f32"), [sym("f32->bits"), sym("f32c")]]]]
                ],
                [
                    sym("ret"),
                    [
                        sym("+"),
                        [sym("f64->i64"), sym("d2")],
                        sym("b64"),
                        [sym("zext"), sym("i64"), sym("b32")],
                        [sym("if"), sym("ok"), 1, 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "f_bits",
            [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("popcnt"), sym("x")]],
                    [sym("l"), sym("i64"), [sym("clz"), sym("x")]],
                    [sym("tz"), sym("i64"), [sym("ctz"), sym("x")]],
                    [sym("sw"), sym("i32"), [sym("bswap32"), [sym("trunc"), sym("i32"), sym("x")]]],
                    [sym("r1"), sym("i64"), [sym("rotr32"), sym("x"), 7]],
                    [sym("r2"), sym("i32"), [sym("rotr32"), sym("sw"), 5]],
                    [sym("mh"), sym("i64"), [sym("mulh"), sym("x"), sym("y")]],
                    [sym("umh"), sym("i64"), [sym("umulh"), sym("x"), sym("y")]],
                    [sym("cy"), sym("i64"), [sym("cycles")]]
                ],
                [
                    sym("ret"),
                    [
                        sym("+"),
                        sym("p"),
                        sym("l"),
                        sym("tz"),
                        [sym("zext"), sym("i64"), sym("sw")],
                        sym("r1"),
                        [sym("zext"), sym("i64"), sym("r2")],
                        sym("mh"),
                        sym("umh"),
                        sym("cy")
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "f_atomics",
            [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [
                sym("let"),
                [
                    [sym("p"), sym("ptr"), [sym("alloca"), 64]],
                    [sym("acc"), sym("i64"), 0],
                    [sym("i"), sym("i64"), 0]
                ],
                [sym("store-rel"), sym("i64"), sym("p"), 0, 10],
                [
                    sym("let"),
                    [
                        [sym("la"), sym("i64"), [sym("load-acq"), sym("i64"), sym("p"), 0]],
                        [sym("lv"), sym("i64"), [sym("load-vol"), sym("i64"), sym("p"), 0]],
                        [sym("xa"), sym("i64"), [sym("xadd"), sym("i64"), sym("p"), 0, 5]],
                        [sym("xx"), sym("i64"), [sym("xchg"), sym("i64"), sym("p"), 0, 20]]
                    ],
                    [sym("fence")],
                    [sym("spin-hint")],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), 2],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                        [
                            sym("let-mv"),
                            [[sym("s"), sym("i64")], [sym("ov1"), sym("b1")]],
                            [sym("add-ovf"), sym("x"), sym("y")],
                            [
                                sym("let-mv"),
                                [[sym("d"), sym("i64")], [sym("ov2"), sym("b1")]],
                                [sym("sub-ovf"), sym("s"), sym("y")],
                                [
                                    sym("let-mv"),
                                    [[sym("m"), sym("i64")], [sym("ov3"), sym("b1")]],
                                    [sym("mul-ovf"), sym("d"), sym("y")],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [sym("cas"), sym("i64"), sym("p"), 0, 20, 30],
                                        [
                                            sym("set!"),
                                            sym("acc"),
                                            [
                                                sym("+"),
                                                sym("acc"),
                                                sym("m"),
                                                sym("old"),
                                                [sym("if"), [sym("and"), sym("ov1"), sym("ov2"), sym("ov3"), sym("ok")], 1, 0]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("+"), sym("acc"), sym("la"), sym("lv"), sym("xa"), sym("xx")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "f_clo",
            [[sym("c"), sym("val")], [sym("a"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("self"), sym("val"), [sym("clo-self")]],
                    [sym("r"), sym("val"), [sym("call-clo"), sym("c"), sym("self"), sym("a")]]
                ],
                [sym("tailcall-clo"), sym("c"), sym("r")]
            ]
        ]
    ]
    m4b_data = [head(m4b_forms_a)]
    m4b_r1 = tail(m4b_forms_a)
    m4b_r2 = [
        [sym("routine"), "f_arch", None, sym("->"), [sym("i64")], [sym("ret"), [sym("arch-id")]]],
        [sym("routine"), "f_merged_new", None, sym("->"), [sym("i64")], [sym("ret"), 77]]
    ]
    m4b_x64 = xa_air_rt_lower_mod_groups("m4b_test", "x86-64", m4b_data, [m4b_r1, m4b_r2])
    m4b_a64 = xa_air_rt_lower_mod_groups("m4b_test", "aarch64", m4b_data, [m4b_r1, m4b_r2])
    vm4b_x64 = xa_air_verify_mod_opts(m4b_x64, True)
    vm4b_a64 = xa_air_verify_mod_opts(m4b_a64, True)
    e8 = (
        e7
        if al_truthy(head(vm4b_x64))
        else cons(("m4b x64 verify failed: " + str(nth(1, vm4b_x64))), e7)
    )
    e9 = (
        e8
        if al_truthy(head(vm4b_a64))
        else cons(("m4b a64 verify failed: " + str(nth(1, vm4b_a64))), e8)
    )
    arch_x64 = xa_air_rt_find_fn(xa_air_mod_funcs(m4b_x64), "f_arch")
    arch_a64 = xa_air_rt_find_fn(xa_air_mod_funcs(m4b_a64), "f_arch")
    new_x64 = xa_air_rt_find_fn(xa_air_mod_funcs(m4b_x64), "f_merged_new")
    e10 = (
        e9
        if (al_equal(xa_list_len(xa_air_mod_funcs(m4b_x64)), 7) and
            (not (arch_x64 is None)) and
            (not (arch_a64 is None)) and
            (not (new_x64 is None)) and
            al_equal(xa_air_rt_fn_ret_op(arch_x64), [sym("imm-i"), 0]) and
            al_equal(xa_air_rt_fn_ret_op(arch_a64), [sym("imm-i"), 1]) and
            al_equal(xa_air_rt_fn_ret_op(new_x64), [sym("imm-i"), 77]))
        else cons("m4b merge/arch-id check failed", e9)
    )
    bad_sel_mod = xa_air_rt_lower_mod("t_bad_sel", [
        [
            sym("routine"),
            "f_bad_sel",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("ret"), [sym("select"), sym("x"), 1, 0]]
        ]
    ], "x86-64")
    vbad_sel = xa_air_verify_mod_opts(bad_sel_mod, True)
    e11 = (
        e10
        if (head(vbad_sel) is None)
        else cons("non-b1 (select x 1 0) unexpectedly passed verification", e10)
    )
    merged = xa_air_rt_merge_routine_groups([
        None,
        [[sym("routine"), "b", 1], [sym("routine"), sym("a"), 2], "b", None, [sym("routine"), "b", 3]],
        [
            [sym("routine"), "c", 4],
            [sym("routine"), sym("b"), 5],
            [sym("extra"), sym("form")],
            [sym("routine"), "c", 6]
        ]
    ], None)
    e12 = (
        e11
        if al_equal(merged, [
            [sym("routine"), sym("b"), 5],
            [sym("routine"), sym("a"), 2],
            "b",
            None,
            [sym("routine"), "c", 6],
            [sym("extra"), sym("form")]
        ])
        else cons("indexed runtime merge changed declaration order or override semantics", e11)
    )
    e13 = (
        e12
        if (al_truthy(xa_air_rt_selftest_arch_td_p("aarch64-apple-darwin", 1)) and
            al_truthy(xa_air_rt_selftest_arch_td_p("aarch64-apple-ios", 1)) and
            al_truthy(xa_air_rt_selftest_arch_td_p("aarch64-linux-android", 1)) and
            al_truthy(xa_air_rt_selftest_arch_td_p("aarch64-linux", 1)) and
            al_truthy(xa_air_rt_selftest_arch_td_p("x86-64-linux-android", 0)) and
            al_truthy(xa_air_rt_selftest_arch_td_p("x86-64-linux", 0)))
        else cons("(arch-id) ignored the ISA of a target descriptor", e12)
    )
    if (e13 is None):
        return [True, "xa-air-rt-selftest", xa_list_len(xa_air_mod_funcs(m_x64))]
    else:
        return [None, "xa-air-rt-selftest", reverse(e13)]

# Index each named routine once: keep its first position and last definition, and retain unnamed forms in place.
def xa_air_rt_index_routine_groups(groups, forms, by_name, order):
    if (not (forms is None)):
        f = head(forms)
        nm = xa_air_rt_routine_name(f)
        if stringp(nm):
            order1 = (order if (nm in by_name) else cons(nm, order))
            return xa_air_rt_index_routine_groups(groups, tail(forms), map_put(by_name, nm, f), order1)
        else:
            return xa_air_rt_index_routine_groups(groups, tail(forms), by_name, cons(cons(None, f), order))
    elif (groups is None):
        return cons(by_name, order)
    else:
        return xa_air_rt_index_routine_groups(tail(groups), head(groups), by_name, order)

# Resolve names in declaration order without rescanning earlier waves; boxed unnamed forms bypass lookup.
def xa_air_rt_emit_routine_groups(order, by_name, acc):
    if (order is None):
        return acc
    else:
        item = head(order)
        form = (by_name.get(item) if stringp(item) else tail(item))
        return xa_air_rt_emit_routine_groups(tail(order), by_name, cons(form, acc))

# Merge raw runtime waves from an empty base in one index pass and one emission pass.
def xa_air_rt_merge_routine_groups_indexed(groups):
    indexed = xa_air_rt_index_routine_groups(groups, None, {}, None)
    return xa_air_rt_emit_routine_groups(tail(indexed), head(indexed), None)

# Pre-shake raw merged runtime routines for backends that need all portable data records.
def xa_air_rt_shaken_raw_from_refs(target, u_refs, extra_roots):
    return xa_air_rt_shaken_raw_from_refs_opts(target, u_refs, extra_roots, None, None)

# Compute raw runtime reachability, also recording references to non-routine labels for static-data liveness.
def xa_air_rt_raw_worklist_indexed(wl, visited, alias_m, body_m, target, bclo_tbl, index):
    if (wl is None):
        return visited
    else:
        sym_2 = head(wl)
        rest = tail(wl)
        canon = (xa_sb_get_val(sym_2, alias_m) if stringp(sym_2) else None)
        key = (sym_2 if (canon is None) else canon)
        if ((not stringp(key)) or al_truthy(xa_sb_has_p(key, visited))):
            return xa_air_rt_raw_worklist_indexed(rest, visited, alias_m, body_m, target, bclo_tbl, index)
        else:
            visited1 = xa_sb_put(key, True, visited)
            deps = (None if (canon is None) else xa_air_m4b_tmpl_deps(index, canon, rest))
            next = ((
                lambda clo:
                    (rest if (clo is None) else cons(head(clo), rest))
            )((
                    xa_sb_get_val(key, bclo_tbl)
                    if ((al_len(key) >= 7) and al_equal(al_sub(key, 0, 7), "rt_clo_"))
                    else None
                )) if (canon is None) else (tail(deps) if al_truthy(deps) else xa_air_rt_raw_scan_body(xa_sb_get_val(canon, body_m), target, bclo_tbl, rest)))
            return xa_air_rt_raw_worklist_indexed(next, visited1, alias_m, body_m, target, bclo_tbl, index)

# Filter portable data by label; only data referenced by a kept routine needs eager interning in a static ELF.
def xa_air_rt_raw_live_data(data, visited, acc):
    if (data is None):
        return reverse(acc)
    else:
        item = head(data)
        return xa_air_rt_raw_live_data(tail(data), visited, (cons(item, acc) if al_truthy(xa_sb_has_p(head(item), visited)) else acc))

# Parse only the portable data a static ELF interns eagerly, straight from the flattened data forms: PAL-only labels
# (pal-m) and labels the reachability walk never recorded are dropped before parsing, keeping the merged order.
# Keep live data forms in `visited` while skipping unconditionally dropped PAL labels (`pal-m`) and
# gating `rt_d_ffi_*` diagnostic strings on `rt_ffi_trap_msg` reachability (matching `xa-air-rt-drop-pal-data`).
def xa_air_rt_live_data_forms(forms, pal_m, visited, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        lbl = (head(tail(f)) if (pairp(f) and pairp(tail(f))) else None)
        if (stringp(lbl) and
            (al_truthy(xa_sb_has_p(lbl, pal_m)) or
                (not al_truthy(xa_sb_has_p(lbl, visited))) or
                (al_truthy(xa_air_rt_pal_ffi_str_p(lbl)) and
                    (not al_truthy(xa_sb_has_p("rt_ffi_trap_msg", visited)))))):
            return xa_air_rt_live_data_forms(tail(forms), pal_m, visited, acc)
        else:
            dr = xa_air_parse_data(f)
            if al_truthy(xa_air_err_p(dr)):
                raise RuntimeError(tail(dr))
            elif (al_truthy(xa_sb_has_p(head(tail(dr)), visited)) and
                ((not al_truthy(xa_air_rt_pal_ffi_str_p(head(tail(dr))))) or
                    al_truthy(xa_sb_has_p("rt_ffi_trap_msg", visited)))):
                return xa_air_rt_live_data_forms(tail(forms), pal_m, visited, cons(tail(dr), acc))
            else:
                return xa_air_rt_live_data_forms(tail(forms), pal_m, visited, acc)

# The program-independent half of `xa-air-rt-live-data-forms` (a fused wave computes it on a worker): every portable
# data form but the PAL-only ones (pal-m), parsed, each paired with the builtin-closure labels a scan of the record
# finds, in scan order. Returns ((label kind payload) . closures) pairs in merged order.
def xa_air_rt_static_data_items(forms, pal_m, tbl, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        lbl = (head(tail(f)) if (pairp(f) and pairp(tail(f))) else None)
        if (stringp(lbl) and al_truthy(xa_sb_has_p(lbl, pal_m))):
            return xa_air_rt_static_data_items(tail(forms), pal_m, tbl, acc)
        else:
            dr = xa_air_parse_data(f)
            if al_truthy(xa_air_err_p(dr)):
                raise RuntimeError(tail(dr))
            else:
                return xa_air_rt_static_data_items(tail(forms), pal_m, tbl, cons(cons(tail(dr), reverse(tail(xa_air_rt_scan_sexp_bclos([tail(dr)], tbl, {}, None)))), acc))

# Keep the `xa-air-rt-static-data-items` records whose label the reachability walk recorded (gating `rt_d_ffi_*`
# strings on `rt_ffi_trap_msg` reachability), in order. Returns (records . per-record-closure-lists).
def xa_air_rt_live_data_items(items, visited, acc, bacc):
    if (items is None):
        return cons(reverse(acc), reverse(bacc))
    else:
        it = head(items)
        lbl = head(head(it))
        if (al_truthy(xa_sb_has_p(lbl, visited)) and
            ((not al_truthy(xa_air_rt_pal_ffi_str_p(lbl))) or
                al_truthy(xa_sb_has_p("rt_ffi_trap_msg", visited)))):
            return xa_air_rt_live_data_items(tail(items), visited, cons(head(it), acc), cons(tail(it), bacc))
        else:
            return xa_air_rt_live_data_items(tail(items), visited, acc, bacc)

# `xa-air-rt-bclo-refs-from-fn-lists` without a module, for data records whose closures were scanned per record
# (`data-lists`, in record order): the same first-occurrence merge without walking the payloads again.
def xa_air_rt_bclo_refs_from_lists(fn_lists, data_lists):
    r0 = xa_air_rt_merge_fn_bclo_lists(fn_lists, {}, None)
    r1 = xa_air_rt_merge_fn_bclo_lists(data_lists, head(r0), tail(r0))
    return reverse(tail(r1))

# Map routine names (a template-selected runtime carries names) back to their merged raw forms; forms pass through.
def xa_air_rt_named_forms(rforms):
    if ((rforms is None) or (not stringp(head(rforms)))):
        return rforms
    else:
        return xa_air_rt_names_to_forms(rforms, xa_air_rt_index_forms_by_name(xa_air_rt_full_merged_forms(), {}), None)

# Index the merged raw routine forms by routine name.
def xa_air_rt_index_forms_by_name(forms, m):
    if (forms is None):
        return m
    else:
        nm = xa_air_rt_routine_name(head(forms))
        return xa_air_rt_index_forms_by_name(tail(forms), (xa_sb_put(nm, head(forms), m) if stringp(nm) else m))

# Look every name up in the form index, raising on a name that is not a runtime routine.
def xa_air_rt_names_to_forms(names, m, acc):
    if (names is None):
        return reverse(acc)
    else:
        f = xa_sb_get_val(head(names), m)
        if (f is None):
            raise RuntimeError(("xa-air-rt: unknown runtime routine " + head(names)))
        else:
            return xa_air_rt_names_to_forms(tail(names), m, cons(f, acc))

