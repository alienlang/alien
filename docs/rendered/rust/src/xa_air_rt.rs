// [Alien pure view (rust) | 330 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Normalizes an Alien-S v2 keyword (symbol, string, or nil) to a lowercase string for dispatch.
pub fn xa_air_rt_kw_str(x: Val) -> Val {
    if x.is_none() {
        "nil"
    } else if symbolp(x) {
        symbol_to_string(x)
    } else if stringp(x) {
        string_downcase(x)
    } else {
        None
    }
}

/// Extracts a routine, data, or symbol label name verbatim from a string or symbol.
pub fn xa_air_rt_lbl_str(x: Val) -> Val {
    if stringp(x) {
        x
    } else if symbolp(x) {
        symbol_to_string(x)
    } else {
        None
    }
}

/// Parses and validates an Alien-S v2 type designator against the AIR type system: a scalar type name, or a
/// `(vec ELEM LANES)` SIMD vector type (canonicalized by the AIR type parser).
pub fn xa_air_rt_parse_ty(x: Val) -> Val {
    if symbolp(x) {
        let s = symbol_to_string(x);
        if al_truthy(&(xa_air_type_valid_p(s))) {
            s
        } else {
            panic!("{}", concat("xa-air-rt: invalid type ", s));
        }
    } else if stringp(x) {
        if al_truthy(&(xa_air_type_valid_p(x))) {
            x
        } else {
            panic!("{}", concat("xa-air-rt: invalid type ", x));
        }
    } else if pairp(x) {
        let r = xa_air_parse_type(x);
        if al_truthy(&(xa_air_err_p(r))) {
            panic!("{}", tail(r));
        } else {
            tail(r)
        }
    } else {
        panic!("{}", "xa-air-rt: type must be symbol, string or (vec ELEM LANES)");
    }
}

/// Wraps a list of SSA variable names into (var name) AIR operands in original order.
pub fn xa_air_rt_rev_map_vars(vnames: Val, acc: Val) -> Val {
    if vnames.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_rev_map_vars(tail(vnames), cons(vec![sym("var"), head(vnames)], acc))
    }
}

/// Tail-recursive equality membership check for small Stage-0 slot-ID and symbol lists.
pub fn xa_air_rt_in_list_p(x: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (x == head(xs)) {
        true
    } else {
        xa_air_rt_in_list_p(x, tail(xs))
    }
}

/// Removes all occurrences of a symbol from a list while preserving relative order.
pub fn xa_air_rt_del_sym_loop(xs: Val, nm: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (head(xs) == nm) {
        xa_air_rt_del_sym_loop(tail(xs), nm, acc)
    } else {
        xa_air_rt_del_sym_loop(tail(xs), nm, cons(head(xs), acc))
    }
}

/// Allocates a fresh 7-slot hot / 9-slot cold SSA lowering state for one Alien-S v2 routine.
pub fn xa_air_rt_mk_st(target: Val, fn_sigs: Val, fn_rets: Val) -> Val {
    vec![
        0,
        None,
        None,
        vec![0, HashMap::new(), HashMap::new(), HashMap::new(), None, target, fn_sigs, fn_rets, None],
        0,
        HashMap::new(),
        None
    ]
}

/// Reports whether the lowerer currently has an open basic block accepting instructions.
pub fn xa_air_rt_st_open_p(st: Val) -> Val {
    (!st[6].is_none())
}

/// Returns the label name of the currently open basic block, or nil when closed.
pub fn xa_air_rt_st_bname(st: Val) -> Val {
    let b = st[6];
    if b.is_none() {
        None
    } else {
        b[0]
    }
}

/// Returns the SSA block-parameter list of the currently open basic block, or nil when closed.
pub fn xa_air_rt_st_bparams(st: Val) -> Val {
    let b = st[6];
    if b.is_none() {
        None
    } else {
        b[1]
    }
}

/// Returns the attribute list (e.g. loop-header) of the currently open basic block.
pub fn xa_air_rt_st_battrs(st: Val) -> Val {
    let b = st[6];
    if b.is_none() {
        None
    } else {
        b[2]
    }
}

/// Returns the reversed instruction accumulator for the currently open basic block.
pub fn xa_air_rt_st_insts(st: Val) -> Val {
    st[1]
}

/// Returns the reversed list of already-closed raw basic blocks for the current routine.
pub fn xa_air_rt_st_fblks(st: Val) -> Val {
    st[2]
}

/// Returns the next monotonically increasing SSA value-ID counter from the hot state.
pub fn xa_air_rt_st_vid(st: Val) -> Val {
    st[0]
}

/// Returns the next basic-block-ID counter from the hot state.
pub fn xa_air_rt_st_bid(st: Val) -> Val {
    st[4]
}

/// Returns the map of already-allocated SSA value and block names to prevent collisions.
pub fn xa_air_rt_st_used(st: Val) -> Val {
    st[5]
}

/// Returns the next lexical variable slot-ID counter from the cold state.
pub fn xa_air_rt_st_sid(st: Val) -> Val {
    st[3][0]
}

/// Returns the lexical variable-name to slot-ID map active at the current program point.
pub fn xa_air_rt_st_env(st: Val) -> Val {
    st[3][1]
}

/// Returns the slot-ID to AIR type map for all lexical variables in the current routine.
pub fn xa_air_rt_st_stys(st: Val) -> Val {
    st[3][2]
}

/// Returns the current SSA operand map (slot-ID -> AIR operand) tracking mutable variable versions.
pub fn xa_air_rt_st_svals(st: Val) -> Val {
    st[3][3]
}

/// Returns the stack of enclosing while-loop descriptors used to lower break and continue.
pub fn xa_air_rt_st_loops(st: Val) -> Val {
    st[3][4]
}

/// Returns the compilation target string ("x86-64", "aarch64", or "portable") for impl selection.
pub fn xa_air_rt_st_target(st: Val) -> Val {
    st[3][5]
}

/// Returns the module-wide routine-name to return-type-list map for call lowering.
pub fn xa_air_rt_st_sigs(st: Val) -> Val {
    st[3][6]
}

/// Returns the declared return-type list of the routine currently being lowered.
pub fn xa_air_rt_st_rets(st: Val) -> Val {
    st[3][7]
}

/// Returns the ordered list of in-scope lexical slot IDs eligible for join-point block parameters.
pub fn xa_air_rt_st_asids(st: Val) -> Val {
    st[3][8]
}

/// Functionally replaces the 9-slot cold state vector while keeping all hot slots.
pub fn xa_air_rt_st_with_cold(st: Val, ncold: Val) -> Val {
    vec![st[0], st[1], st[2], ncold, st[4], st[5], st[6]]
}

/// Updates the open basic block descriptor, current instruction list, and closed block list.
pub fn xa_air_rt_st_set_blk(st: Val, cbid: Val, bname: Val, bparams: Val, battrs: Val, insts_rev: Val, fblks_rev: Val) -> Val {
    vec![
        st[0],
        insts_rev,
        fblks_rev,
        st[3],
        st[4],
        st[5],
        (if cbid.is_none() { None } else { vec![bname, bparams, battrs] })
    ]
}

/// Updates the SSA value/block ID counters and reserved-name set after allocating a fresh name.
pub fn xa_air_rt_st_set_ids(st: Val, vid: Val, bid: Val, used: Val) -> Val {
    vec![vid, st[1], st[2], st[3], bid, used, st[6]]
}

/// Replaces lexical environment, slot-type/value maps, and active slot-ID list on scope changes.
pub fn xa_air_rt_st_set_vars(st: Val, sid_cnt: Val, env: Val, stys: Val, svals: Val, asids: Val) -> Val {
    let c = st[3];
    xa_air_rt_st_with_cold(st, vec![sid_cnt, env, stys, svals, c[4], c[5], c[6], c[7], asids])
}

/// Replaces only the current slot-ID to SSA-operand map (used on set! and CFG joins).
pub fn xa_air_rt_st_set_svals(st: Val, svals: Val) -> Val {
    let c = st[3];
    xa_air_rt_st_with_cold(st, vec![c[0], c[1], c[2], svals, c[4], c[5], c[6], c[7], c[8]])
}

/// Replaces the active while-loop stack when entering or leaving a loop body.
pub fn xa_air_rt_st_set_loops(st: Val, loops: Val) -> Val {
    let c = st[3];
    xa_air_rt_st_with_cold(st, vec![c[0], c[1], c[2], c[3], loops, c[5], c[6], c[7], c[8]])
}

/// Probes prefixed numeric candidates until finding an unused SSA value or block name.
pub fn xa_air_rt_fresh_name_loop(pfx: Val, id: Val, used: Val) -> Val {
    let cand = concat(pfx, number_to_string(id));
    if al_truthy(&(xa_sb_has_p(cand, used))) {
        xa_air_rt_fresh_name_loop(pfx, al_wrap((id + 1)), used)
    } else {
        vec![cand, al_wrap((id + 1)), xa_sb_put(cand, true, used)]
    }
}

/// Allocates a collision-free SSA value name with the given prefix and advances the value counter.
pub fn xa_air_rt_fresh_val(pfx: Val, st: Val) -> Val {
    let r = xa_air_rt_fresh_name_loop(pfx, xa_air_rt_st_vid(st), xa_air_rt_st_used(st));
    cons(nth(0, r), xa_air_rt_st_set_ids(st, nth(1, r), xa_air_rt_st_bid(st), nth(2, r)))
}

/// Allocates a collision-free basic block label with the given prefix and advances the block counter.
pub fn xa_air_rt_fresh_blk(pfx: Val, st: Val) -> Val {
    let r = xa_air_rt_fresh_name_loop(pfx, xa_air_rt_st_bid(st), xa_air_rt_st_used(st));
    cons(nth(0, r), xa_air_rt_st_set_ids(st, xa_air_rt_st_vid(st), nth(1, r), nth(2, r)))
}

/// Opens a new basic block with empty instruction list, ready to receive lowered AIR instructions.
pub fn xa_air_rt_open_blk(bname: Val, bparams: Val, battrs: Val, st: Val) -> Val {
    xa_air_rt_st_set_blk(st, 1, bname, bparams, battrs, None, xa_air_rt_st_fblks(st))
}

/// Appends an AIR instruction to the currently open block, dropping instructions in unreachable code.
pub fn xa_air_rt_push_inst(ins: Val, st: Val) -> Val {
    if (!al_truthy(&(xa_air_rt_st_open_p(st)))) {
        st
    } else {
        vec![st[0], cons(ins, st[1]), st[2], st[3], st[4], st[5], st[6]]
    }
}

/// Finalizes the open basic block with its terminator and pushes it onto the closed-blocks list.
pub fn xa_air_rt_close_blk(term: Val, st: Val) -> Val {
    if (!al_truthy(&(xa_air_rt_st_open_p(st)))) {
        st
    } else {
        let fb = vec![
            xa_air_rt_st_bname(st),
            xa_air_rt_st_bparams(st),
            reverse(xa_air_rt_st_insts(st)),
            term,
            xa_air_rt_st_battrs(st)
        ];
        xa_air_rt_st_set_blk(st, None, None, None, None, None, cons(fb, xa_air_rt_st_fblks(st)))
    }
}

/// Emits a single-result AIR instruction with attributes, returning ((var . ty) . next-state); the fresh
/// name and the instruction push share one hot-state rebuild (the push is dropped in unreachable code).
pub fn xa_air_rt_emit1_attrs(pfx: Val, ty: Val, op: Val, args: Val, attrs: Val, st: Val) -> Val {
    let r = xa_air_rt_fresh_name_loop(pfx, st[0], st[5]);
    let vn = head(r);
    let ins = xa_air_mk_inst(vec![vec![vn, ty]], op, args, None, None, attrs);
    let insts = (if st[6].is_none() { st[1] } else { cons(ins, st[1]) });
    cons(cons(vec![sym("var"), vn], ty), vec![nth(1, r), insts, st[2], st[3], st[4], nth(2, r), st[6]])
}

/// Emits a single-result AIR instruction without extra attributes, returning ((var . ty) . next-state).
pub fn xa_air_rt_emit1(pfx: Val, ty: Val, op: Val, args: Val, st: Val) -> Val {
    xa_air_rt_emit1_attrs(pfx, ty, op, args, None, st)
}

/// Emits a zero-result side-effecting AIR instruction carrying explicit attributes (e.g. memory ordering).
pub fn xa_air_rt_emit0_attrs(op: Val, args: Val, attrs: Val, st: Val) -> Val {
    xa_air_rt_push_inst(xa_air_mk_inst(None, op, args, None, None, attrs), st)
}

/// Emits a zero-result side-effecting AIR instruction (stores, fences, memcpy, void calls).
pub fn xa_air_rt_emit0(op: Val, args: Val, st: Val) -> Val {
    xa_air_rt_emit0_attrs(op, args, None, st)
}

/// Allocates a new lexical slot ID, binding a source variable name to its AIR type and initial operand.
pub fn xa_air_rt_bind_slot(nm: Val, ty: Val, op: Val, st: Val) -> Val {
    let sid = xa_air_rt_st_sid(st);
    let env = xa_sb_put(nm, sid, xa_air_rt_st_env(st));
    let stys = xa_sb_put(sid, ty, xa_air_rt_st_stys(st));
    let svals = xa_sb_put(sid, op, xa_air_rt_st_svals(st));
    let asids = cons(sid, xa_air_rt_st_asids(st));
    xa_air_rt_st_set_vars(st, al_wrap((sid + 1)), env, stys, svals, asids)
}

/// Collects identifier names introduced by a let/let*/let-mv binding list for shadowing analysis.
pub fn xa_air_rt_extract_bindings_names(bs: Val, acc: Val) -> Val {
    if bs.is_none() {
        acc
    } else {
        let b = head(bs);
        if (pairp(b) && pairp(tail(b))) {
            let nm = xa_air_ident_str(head(b));
            xa_air_rt_extract_bindings_names(tail(bs), (if stringp(nm) { cons(nm, acc) } else { acc }))
        } else {
            xa_air_rt_extract_bindings_names(tail(bs), acc)
        }
    }
}

/// Masks shadowed local variable names to nil in a scan environment so inner set! forms are ignored.
pub fn xa_air_rt_shadow_env(names: Val, env: Val) -> Val {
    if names.is_none() {
        env
    } else {
        xa_air_rt_shadow_env(tail(names), xa_sb_put(head(names), None, env))
    }
}

/// Worklist-scans a while-loop body for outer slot IDs mutated by set! to determine loop-header SSA params.
pub fn xa_air_rt_scan_mut_loop(wl: Val, sids_rev: Val, seen: Val) -> Val {
    if wl.is_none() {
        reverse(sids_rev)
    } else {
        let item = head(wl);
        let rem = tail(wl);
        let form = head(item);
        let env = tail(item);
        if (!(pairp(form) && al_truthy(&(xa_air_proper_list_p(form))))) {
            xa_air_rt_scan_mut_loop(rem, sids_rev, seen)
        } else {
            let hd = xa_air_rt_kw_str(head(form));
            if (hd == "set!") {
                let nm = xa_air_ident_str(nth(1, form));
                let h = (if stringp(nm) { xa_sb_get(nm, env) } else { None });
                let sid = (if h.is_none() { None } else { tail(h) });
                if ((!sid.is_none()) && (xa_air_rt_in_list_p(sid, seen)).is_none()) {
                    xa_air_rt_scan_mut_loop(rem, cons(sid, sids_rev), cons(sid, seen))
                } else {
                    xa_air_rt_scan_mut_loop(rem, sids_rev, seen)
                }
            } else if ((hd == "let") || (hd == "let*")) {
                let bnames = xa_air_rt_extract_bindings_names(nth(1, form), None);
                let nenv = xa_air_rt_shadow_env(bnames, env);
                let body = tail(tail(form));
                let wl1 = xa_air_rt_push_forms(body, nenv, rem);
                xa_air_rt_scan_mut_loop(wl1, sids_rev, seen)
            } else if (hd == "let-mv") {
                let bnames = xa_air_rt_extract_bindings_names(nth(1, form), None);
                let nenv = xa_air_rt_shadow_env(bnames, env);
                let body = tail(tail(tail(form)));
                let wl1 = xa_air_rt_push_forms(body, nenv, rem);
                xa_air_rt_scan_mut_loop(wl1, sids_rev, seen)
            } else if (hd == "if") {
                let w0 = (if (xa_list_len(form) >= 4) { cons(cons(nth(3, form), env), rem) } else { rem });
                let w1 = (if (xa_list_len(form) >= 3) { cons(cons(nth(2, form), env), w0) } else { w0 });
                xa_air_rt_scan_mut_loop(w1, sids_rev, seen)
            } else if ((hd == "progn") || (hd == "when") || (hd == "unless") || (hd == "while")) {
                let sub = (if (hd == "progn") { tail(form) } else { tail(tail(form)) });
                xa_air_rt_scan_mut_loop(xa_air_rt_push_forms(sub, env, rem), sids_rev, seen)
            } else if (hd == "impl") {
                let wl1 = xa_air_rt_push_impl_bodies(tail(form), env, rem);
                xa_air_rt_scan_mut_loop(wl1, sids_rev, seen)
            } else {
                xa_air_rt_scan_mut_loop(rem, sids_rev, seen)
            }
        }
    }
}

/// Pairs each form with its lexical scan environment and prepends them onto the mutation-scan worklist.
pub fn xa_air_rt_push_forms_acc(xs: Val, env: Val, acc: Val, wl: Val) -> Val {
    if xs.is_none() {
        xa_rev_prepend(acc, wl)
    } else {
        xa_air_rt_push_forms_acc(tail(xs), env, cons(cons(head(xs), env), acc), wl)
    }
}

/// Enqueues a sequence of AST forms under one scan environment onto the mutation-scan worklist.
pub fn xa_air_rt_push_forms(xs: Val, env: Val, wl: Val) -> Val {
    xa_air_rt_push_forms_acc(xs, env, None, wl)
}

/// Enqueues all target-conditional (impl ...) arm bodies for conservative loop-mutation analysis.
pub fn xa_air_rt_push_impl_bodies(arms: Val, env: Val, wl: Val) -> Val {
    if arms.is_none() {
        wl
    } else {
        let arm = head(arms);
        xa_air_rt_push_impl_bodies(tail(arms), env, (if pairp(arm) { xa_air_rt_push_forms(tail(arm), env, wl) } else { wl }))
    }
}

/// Parses an Alien-S v2 routine parameter list ((name ty) ...) into AIR parameter descriptors.
pub fn xa_air_rt_parse_param_list(pforms: Val, acc: Val) -> Val {
    if pforms.is_none() {
        reverse(acc)
    } else {
        let p = head(pforms);
        if (!(pairp(p) && (xa_list_len(p) == 2))) {
            panic!("{}", "xa-air-rt: routine param must be (name ty)");
        } else {
            let nm = xa_air_ident_str(nth(0, p));
            let ty = xa_air_rt_parse_ty(nth(1, p));
            xa_air_rt_parse_param_list(tail(pforms), cons(vec![nm, ty, None], acc))
        }
    }
}

/// Parses and validates a routine's (-> (ty ...)) return-type list.
pub fn xa_air_rt_parse_ret_list(rforms: Val, acc: Val) -> Val {
    if rforms.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_parse_ret_list(tail(rforms), cons(xa_air_rt_parse_ty(head(rforms)), acc))
    }
}

/// Extracts string label aliases from an (entry ...) routine attribute.
pub fn xa_air_rt_parse_entry_names(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let s = xa_air_rt_lbl_str(head(xs));
        if stringp(s) {
            xa_air_rt_parse_entry_names(tail(xs), cons(s, acc))
        } else {
            panic!("{}", "xa-air-rt: invalid entry alias name");
        }
    }
}

/// Parses a routine's (attrs ...) clause into normalized AIR attribute strings and (entry ...) pairs.
pub fn xa_air_rt_parse_attrs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let a = head(xs);
        if (symbolp(a) || stringp(a)) {
            xa_air_rt_parse_attrs(tail(xs), cons(xa_air_rt_kw_str(a), acc))
        } else if (pairp(a) && al_truthy(&(xa_air_proper_list_p(a)))) {
            let hd = xa_air_rt_kw_str(head(a));
            if (hd == "entry") {
                xa_air_rt_parse_attrs(tail(xs), cons(cons("entry", xa_air_rt_parse_entry_names(tail(a), None)), acc))
            } else {
                xa_air_rt_parse_attrs(tail(xs), cons(cons(hd, tail(a)), acc))
            }
        } else {
            panic!("{}", "xa-air-rt: invalid routine attr");
        }
    }
}

/// Parses a top-level (routine name params [-> rets] [(attrs ...)] body...) header.
pub fn xa_air_rt_parse_routine_hdr(form: Val) -> Val {
    if (!(pairp(form) && al_truthy(&(xa_air_proper_list_p(form))) && (xa_list_len(form) >= 3))) {
        panic!("{}", "xa-air-rt: malformed routine form");
    } else {
        let hd = xa_air_rt_kw_str(nth(0, form));
        let fname = xa_air_rt_lbl_str(nth(1, form));
        let params = xa_air_rt_parse_param_list(nth(2, form), None);
        let tail0 = tail(tail(tail(form)));
        let has_arrow = (pairp(tail0) && (xa_air_rt_kw_str(head(tail0)) == "->"));
        let rets = if al_truthy(&(has_arrow)) {
            {
                let rf = nth(1, tail0);
                if rf.is_none() {
                    None
                } else {
                    xa_air_rt_parse_ret_list(rf, None)
                }
            }
        } else {
            None
        };
        let tail1 = (if al_truthy(&(has_arrow)) { tail(tail(tail0)) } else { tail0 });
        let has_attrs = (pairp(tail1) && (pairp(head(tail1)) && (xa_air_rt_kw_str(head(head(tail1))) == "attrs")));
        let attrs = (if al_truthy(&(has_attrs)) { xa_air_rt_parse_attrs(tail(head(tail1)), None) } else { None });
        let body = (if al_truthy(&(has_attrs)) { tail(tail1) } else { tail1 });
        if ((!(hd == "routine")) || (!stringp(fname))) {
            panic!("{}", "xa-air-rt: expected (routine name ...)");
        } else {
            vec![fname, params, rets, attrs, body]
        }
    }
}

/// Reports whether an external hand-assembled trampoline symbol is a non-GC leaf (read/write only).
pub fn xa_air_rt_nogc_ext_p(fnm: Val) -> Val {
    (fnm == "rt_sha256_blocks_shani")
}

/// Seeds the routine signature map with return types for hand-assembled trampolines and GC/allocator entries.
pub fn xa_air_rt_default_sigs() -> Val {
    let m = HashMap::new();
    let m_2 = xa_sb_put("rt_gc_entry", None, m);
    let m_3 = xa_sb_put("rt_alloc", vec!["i64"], m_2);
    let m_4 = xa_sb_put("rt_alloc_slow", vec!["i64"], m_3);
    let m_5 = xa_sb_put("rt_call_clo", vec!["val"], m_4);
    let m_6 = xa_sb_put("rt_call_clo_vec", vec!["val"], m_5);
    let m_7 = xa_sb_put("rt_clone_thread", vec!["i64"], m_6);
    let m_8 = xa_sb_put("rt_jit_invoke_tramp", vec!["val"], m_7);
    let m_9 = xa_sb_put("rt_sb_longjmp", None, m_8);
    let m_10 = xa_sb_put("rt_sha256_blocks_shani", None, m_9);
    let m_11 = xa_sb_put("rt_b_xa_try", vec!["val"], m_10);
    let m_12 = xa_sb_put("rt_unwind_return", None, m_11);
    let m_13 = xa_sb_put("rt_lib_run_init_on_tc", vec!["i64"], m_12);
    let m_14 = xa_sb_put("xa_init_program", None, m_13);
    m_14
}

/// Pre-scans module forms to collect every routine's declared return-type list before lowering calls.
pub fn xa_air_rt_scan_mod_sigs(forms: Val, sigs: Val) -> Val {
    if forms.is_none() {
        sigs
    } else {
        let f = head(forms);
        if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "routine")) {
            let hdr = xa_air_rt_parse_routine_hdr(f);
            xa_air_rt_scan_mod_sigs(tail(forms), xa_sb_put(nth(0, hdr), nth(2, hdr), sigs))
        } else {
            xa_air_rt_scan_mod_sigs(tail(forms), sigs)
        }
    }
}

/// Returns true if form x is a proper list of exact length n.
pub fn xa_air_rt_s_form_p(x: Val, n: Val) -> Val {
    if pairp(x) {
        (if al_truthy(&(xa_air_proper_list_p(x))) { (xa_list_len(x) == n) } else { None })
    } else {
        None
    }
}

/// Validates a typed Alien-S identifier symbol, rejecting empty, nil/t, and reserved xa-s- names.
pub fn xa_air_rt_s_name(x: Val) -> Val {
    if (symbolp(x) && (!x.is_none()) && (!(al_eq(x, true)))) {
        let s = symbol_to_string(x);
        if (s.len() == 0) {
            panic!("{}", "Alien-S: empty identifier");
        } else if ((s.len() >= 5) &&
            ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-s-")) {
            panic!("{}", "Alien-S: names beginning with xa-s- are reserved");
        } else {
            s
        }
    } else {
        panic!("{}", "Alien-S: expected an identifier");
    }
}

/// Looks up an identifier in the typed Alien-S lexical environment or fails on unbound names.
pub fn xa_air_rt_s_binding(x: Val, env: Val) -> Val {
    let nm = xa_air_rt_s_name(x);
    let entry = xa_sb_get(nm, env);
    if entry.is_none() {
        panic!("{}", concat("Alien-S: unbound name ", nm));
    } else {
        tail(entry)
    }
}

/// Resolves a borrowed byte-slice parameter binding, rejecting scalar i64 locals.
pub fn xa_air_rt_s_slice(x: Val, env: Val) -> Val {
    let b = xa_air_rt_s_binding(x, env);
    if pairp(b) {
        b
    } else {
        panic!("{}", "Alien-S: expected a (slice u8) parameter");
    }
}

/// Resolve a writable (slice u8 mut) parameter binding, rejecting read-only slices and scalars.
pub fn xa_air_rt_s_mut_slice(x: Val, env: Val) -> Val {
    let b = xa_air_rt_s_binding(x, env);
    if (pairp(b) && al_truthy(&(nth(2, b)))) {
        b
    } else {
        panic!("{}", "Alien-S: put! requires a (slice u8 mut) parameter");
    }
}

/// Parses typed Alien-S parameters into the lexical env, flattened 64-bit ABI params, and hoisted ptr binds.
pub fn xa_air_rt_s_params(ps: Val, env: Val, abi_rev: Val, ptr_rev: Val) -> Val {
    if ps.is_none() {
        vec![env, reverse(abi_rev), reverse(ptr_rev)]
    } else {
        let p = head(ps);
        let valid = if al_truthy(&(xa_air_rt_s_form_p(p, 2))) {
            true
        } else {
            panic!("{}", "Alien-S: expected (name type) parameter")
        };
        let nm = xa_air_rt_s_name(head(p));
        let ty = nth(1, p);
        if (!(xa_sb_get(nm, env)).is_none()) {
            panic!("{}", concat("Alien-S: duplicate parameter ", nm));
        } else if al_eq(ty, sym("i64")) {
            xa_air_rt_s_params(tail(ps), xa_sb_put(nm, sym("i64"), env), cons(p, abi_rev), ptr_rev)
        } else if ((ty == vec![sym("slice"), sym("u8")]) || (ty == vec![sym("slice"), sym("u8"), sym("mut")])) {
            let base = string_to_symbol(concat("xa-s-base-", nm));
            let len_2 = string_to_symbol(concat("xa-s-len-", nm));
            let ptr = string_to_symbol(concat("xa-s-ptr-", nm));
            let mut_ = (ty == vec![sym("slice"), sym("u8"), sym("mut")]);
            xa_air_rt_s_params(tail(ps), xa_sb_put(nm, vec![ptr, len_2, mut_], env), cons(vec![len_2, sym("i64")], cons(vec![base, sym("i64")], abi_rev)), cons(vec![ptr, sym("ptr"), vec![sym("i64->ptr"), base]], ptr_rev))
        } else {
            panic!("{}", "Alien-S: expected i64, (slice u8), or (slice u8 mut) parameter");
        }
    }
}

/// Atom naming the constant zero in bounds facts.
pub fn xa_air_rt_s_zero() -> Val {
    "xa-s-zero"
}

/// Returns true if k is an integer with |k| < 2^31, the only constants bounds facts carry.
pub fn xa_air_rt_s_small_p(k: Val) -> Val {
    (numberp(k) && ((!f64p(k)) && ((k >= -2147483648) && (k <= 2147483647))))
}

/// Records fact a - b <= c, dropping trivial or oversized facts and keeping only the tightest c per (a, b).
pub fn xa_air_rt_s_fact_add(fs: Val, a: Val, b: Val, c: Val) -> Val {
    if (!al_truthy(&(xa_air_rt_s_small_p(c)))) {
        fs
    } else if ((a == b) && (c >= 0)) {
        fs
    } else {
        xa_air_rt_s_fact_add_loop(fs, fs, a, b, c, None)
    }
}

/// Scans for an existing (a b c') fact: keeps fs when c' <= c, replaces it when c is tighter, else prepends.
pub fn xa_air_rt_s_fact_add_loop(fs: Val, xs: Val, a: Val, b: Val, c: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(vec![a, b, c], fs)
    } else if ((nth(0, head(xs)) == a) && (nth(1, head(xs)) == b)) {
        if (nth(2, head(xs)) <= c) {
            fs
        } else {
            xa_rev_prepend(acc, cons(vec![a, b, c], tail(xs)))
        }
    } else {
        xa_air_rt_s_fact_add_loop(fs, tail(xs), a, b, c, cons(head(xs), acc))
    }
}

/// Records every fact of xs into fs.
pub fn xa_air_rt_s_fact_add_all(fs: Val, xs: Val) -> Val {
    if xs.is_none() {
        fs
    } else {
        xa_air_rt_s_fact_add_all(xa_air_rt_s_fact_add(fs, nth(0, head(xs)), nth(1, head(xs)), nth(2, head(xs))), tail(xs))
    }
}

/// One Bellman-Ford pass: each fact (a b c) relaxes edge b -> a with weight c; returns (changed . dist).
pub fn xa_air_rt_s_relax(cs: Val, dist: Val, changed: Val) -> Val {
    if cs.is_none() {
        cons(changed, dist)
    } else {
        let c = head(cs);
        let db = xa_sb_get_val(nth(1, c), dist);
        if db.is_none() {
            xa_air_rt_s_relax(tail(cs), dist, changed)
        } else {
            let nd = (db + nth(2, c));
            let da = xa_sb_get_val(nth(0, c), dist);
            if (da.is_none() || (nd < da)) {
                xa_air_rt_s_relax(tail(cs), xa_sb_put(nth(0, c), nd, dist), true)
            } else {
                xa_air_rt_s_relax(tail(cs), dist, changed)
            }
        }
    }
}

/// Repeats relaxation passes until stable; returns nil if a pass still changes after the bound (contradictory facts).
pub fn xa_air_rt_s_dists_loop(fs: Val, dist: Val, rounds: Val) -> Val {
    let r = xa_air_rt_s_relax(fs, dist, None);
    if head(r).is_none() {
        tail(r)
    } else if (rounds <= 0) {
        None
    } else {
        xa_air_rt_s_dists_loop(fs, tail(r), al_wrap((rounds - 1)))
    }
}

/// Maps each atom x reachable from src to the tightest c with x - src <= c, or nil when the facts contradict.
pub fn xa_air_rt_s_dists(fs: Val, src: Val) -> Val {
    xa_air_rt_s_dists_loop(fs, xa_sb_put(src, 0, HashMap::new()), xa_list_len(fs))
}

/// Returns the tightest derivable c with a - b <= c, or nil when unbounded or contradictory.
pub fn xa_air_rt_s_bound(fs: Val, a: Val, b: Val) -> Val {
    if (a == b) {
        0
    } else {
        let d = xa_air_rt_s_dists(fs, b);
        if d.is_none() {
            None
        } else {
            xa_sb_get_val(a, d)
        }
    }
}

/// Returns true if fs holds a direct fact (a b c') with c' <= c (the common one-step case, no path search).
pub fn xa_air_rt_s_direct_p(fs: Val, a: Val, b: Val, c: Val) -> Val {
    if fs.is_none() {
        None
    } else if ((nth(0, head(fs)) == a) && (nth(1, head(fs)) == b) && (nth(2, head(fs)) <= c)) {
        true
    } else {
        xa_air_rt_s_direct_p(tail(fs), a, b, c)
    }
}

/// Returns true if a - b <= c follows from fs.
pub fn xa_air_rt_s_prove(fs: Val, a: Val, b: Val, c: Val) -> Val {
    if al_truthy(&(xa_air_rt_s_direct_p(fs, a, b, c))) {
        true
    } else {
        let k = xa_air_rt_s_bound(fs, a, b);
        ((!k.is_none()) && (k <= c))
    }
}

/// Reverses every fact edge, so distances from x give bounds of x - y instead of y - x.
pub fn xa_air_rt_s_rev(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        acc
    } else {
        xa_air_rt_s_rev(tail(fs), cons(vec![nth(1, head(fs)), nth(0, head(fs)), nth(2, head(fs))], acc))
    }
}

/// Collects the distinct atoms mentioned by fs onto acc.
pub fn xa_air_rt_s_atoms(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        acc
    } else {
        let a = nth(0, head(fs));
        let b = nth(1, head(fs));
        let acc1 = (if al_truthy(&(xa_air_rt_in_list_p(a, acc))) { acc } else { cons(a, acc) });
        xa_air_rt_s_atoms(tail(fs), (if al_truthy(&(xa_air_rt_in_list_p(b, acc1))) { acc1 } else { cons(b, acc1) }))
    }
}

/// Adds edge (atom src 0) for every atom, giving one source that reaches the whole fact graph.
pub fn xa_air_rt_s_src_edges(atoms: Val, src: Val, acc: Val) -> Val {
    if atoms.is_none() {
        acc
    } else {
        xa_air_rt_s_src_edges(tail(atoms), src, cons(vec![head(atoms), src, 0], acc))
    }
}

/// Returns true unless fs is contradictory (a negative cycle, i.e. an unreachable program point).
pub fn xa_air_rt_s_feasible_p(fs: Val) -> Val {
    (!(xa_air_rt_s_dists(xa_air_rt_s_src_edges(xa_air_rt_s_atoms(fs, None), "xa-s-src", fs), "xa-s-src")).is_none())
}

/// Splits fs around atom x into (ins outs rest): ins are (u x c) facts and outs are (x v c) facts. A self-loop
/// (x x c) (c < 0: contradictory facts, an unreachable point) moves to rest as (zero zero c), keeping the
/// contradiction without mentioning x.
pub fn xa_air_rt_s_split(fs: Val, x: Val, ins: Val, outs: Val, rest: Val) -> Val {
    if fs.is_none() {
        vec![ins, outs, rest]
    } else if ((nth(0, head(fs)) == x) && (nth(1, head(fs)) == x)) {
        xa_air_rt_s_split(tail(fs), x, ins, outs, cons(vec![xa_air_rt_s_zero(), xa_air_rt_s_zero(), nth(2, head(fs))], rest))
    } else if (nth(1, head(fs)) == x) {
        xa_air_rt_s_split(tail(fs), x, cons(head(fs), ins), outs, rest)
    } else if (nth(0, head(fs)) == x) {
        xa_air_rt_s_split(tail(fs), x, ins, cons(head(fs), outs), rest)
    } else {
        xa_air_rt_s_split(tail(fs), x, ins, outs, cons(head(fs), rest))
    }
}

/// Combines one (u x c1) fact with every (x v c2) fact into u - v <= c1 + c2.
pub fn xa_air_rt_s_elim_pair(in_: Val, outs: Val, fs: Val) -> Val {
    if outs.is_none() {
        fs
    } else {
        xa_air_rt_s_elim_pair(in_, tail(outs), xa_air_rt_s_fact_add(fs, nth(0, in_), nth(1, head(outs)), (nth(2, in_) + nth(2, head(outs)))))
    }
}

/// Combines every (u x c1) fact with every (x v c2) fact.
pub fn xa_air_rt_s_elim_ins(ins: Val, outs: Val, fs: Val) -> Val {
    if ins.is_none() {
        fs
    } else {
        xa_air_rt_s_elim_ins(tail(ins), outs, xa_air_rt_s_elim_pair(head(ins), outs, fs))
    }
}

/// Forgets atom x but keeps every fact it implied between other atoms (Fourier-Motzkin elimination).
pub fn xa_air_rt_s_elim(fs: Val, x: Val) -> Val {
    let sp = xa_air_rt_s_split(fs, x, None, None, None);
    xa_air_rt_s_elim_ins(nth(0, sp), nth(1, sp), nth(2, sp))
}

/// Eliminates every atom named in xs.
pub fn xa_air_rt_s_elim_all(fs: Val, xs: Val) -> Val {
    if xs.is_none() {
        fs
    } else {
        xa_air_rt_s_elim_all(xa_air_rt_s_elim(fs, head(xs)), tail(xs))
    }
}

/// Rewrites facts for x := x + k: (x b c) becomes (x b c+k) and (a x c) becomes (a x c-k); a self-loop
/// (x x c) is unchanged by the shift.
pub fn xa_air_rt_s_shift(fs: Val, x: Val, k: Val, acc: Val) -> Val {
    if fs.is_none() {
        acc
    } else {
        let f = head(fs);
        let a = nth(0, f);
        let b = nth(1, f);
        let c = nth(2, f);
        xa_air_rt_s_shift(tail(fs), x, k, (if ((a == x) && (b == x)) { xa_air_rt_s_fact_add(acc, a, b, c) } else { (if (a == x) { xa_air_rt_s_fact_add(acc, a, b, (c + k)) } else { (if (b == x) { xa_air_rt_s_fact_add(acc, a, b, (c - k)) } else { xa_air_rt_s_fact_add(acc, a, b, c) }) }) }))
    }
}

/// Returns the larger of two bounds.
pub fn xa_air_rt_s_max(a: Val, b: Val) -> Val {
    if (a > b) {
        a
    } else {
        b
    }
}

/// Adds the join of both paths' bounds of each a - src (a in atoms) to acc.
pub fn xa_air_rt_s_join_dst(atoms: Val, src: Val, d1: Val, d2: Val, acc: Val) -> Val {
    if atoms.is_none() {
        acc
    } else {
        let a = head(atoms);
        let e1 = (if (d1.is_none() || (a == src)) { None } else { xa_sb_get_val(a, d1) });
        let e2 = (if (d2.is_none() || (a == src)) { None } else { xa_sb_get_val(a, d2) });
        xa_air_rt_s_join_dst(tail(atoms), src, d1, d2, if (e1.is_none() || e2.is_none()) {
            acc
        } else {
            xa_air_rt_s_fact_add(acc, a, src, xa_air_rt_s_max(e1, e2))
        })
    }
}

/// Adds joined bounds for every source atom in srcs.
pub fn xa_air_rt_s_join_src(srcs: Val, atoms: Val, f1: Val, f2: Val, acc: Val) -> Val {
    if srcs.is_none() {
        acc
    } else {
        let b = head(srcs);
        xa_air_rt_s_join_src(tail(srcs), atoms, f1, f2, xa_air_rt_s_join_dst(atoms, b, xa_air_rt_s_dists(f1, b), xa_air_rt_s_dists(f2, b), acc))
    }
}

/// Keeps the atoms of xs that also occur in ys.
pub fn xa_air_rt_s_common(xs: Val, ys: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if al_truthy(&(xa_air_rt_in_list_p(head(xs), ys))) {
        xa_air_rt_s_common(tail(xs), ys, cons(head(xs), acc))
    } else {
        xa_air_rt_s_common(tail(xs), ys, acc)
    }
}

/// Facts holding after either of two paths: every bound derivable on both, at the weaker constant
/// (only atoms mentioned on both paths can be bounded on both; a contradictory path contributes nothing).
pub fn xa_air_rt_s_join(f1: Val, f2: Val) -> Val {
    if (f1 == f2) {
        f1
    } else if (!al_truthy(&(xa_air_rt_s_feasible_p(f1)))) {
        f2
    } else if (!al_truthy(&(xa_air_rt_s_feasible_p(f2)))) {
        f1
    } else {
        let atoms = xa_air_rt_s_common(xa_air_rt_s_atoms(f1, None), xa_air_rt_s_atoms(f2, None), None);
        xa_air_rt_s_join_src(atoms, atoms, f1, f2, None)
    }
}

/// Joins a list of break-point fact sets into fs.
pub fn xa_air_rt_s_join_all(fss: Val, fs: Val) -> Val {
    if fss.is_none() {
        fs
    } else {
        xa_air_rt_s_join_all(tail(fss), xa_air_rt_s_join(head(fss), fs))
    }
}

/// Returns true if the source expression x mentions any symbol in names.
pub fn xa_air_rt_s_mentions_p(stk: Val, names: Val) -> Val {
    if stk.is_none() {
        None
    } else if symbolp(head(stk)) {
        if al_truthy(&(xa_air_rt_in_list_p(head(stk), names))) {
            true
        } else {
            xa_air_rt_s_mentions_p(tail(stk), names)
        }
    } else if pairp(head(stk)) {
        xa_air_rt_s_mentions_p(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), names)
    } else {
        xa_air_rt_s_mentions_p(tail(stk), names)
    }
}

/// Collects the names assigned by set! anywhere in a statement worklist (conservatively ignoring shadowing).
pub fn xa_air_rt_s_assigned(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if (!pairp(head(stk))) {
        xa_air_rt_s_assigned(tail(stk), acc)
    } else if (al_eq(head(head(stk)), sym("set!")) && pairp(tail(head(stk))) && symbolp(nth(1, head(stk)))) {
        let nm = symbol_to_string(nth(1, head(stk)));
        xa_air_rt_s_assigned(tail(stk), (if al_truthy(&(xa_air_rt_in_list_p(nm, acc))) { acc } else { cons(nm, acc) }))
    } else {
        xa_air_rt_s_assigned(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc)
    }
}

/// Returns true if atom p plus constant k stays in i64 range: some fact bounds p away from the end k moves toward.
/// Against zero the bound itself must leave room (k > 0: p <= e needs e <= INT64_MAX - k; k < 0: p >= -e needs
/// e <= 2^63 + k); against another atom y (itself in i64 range) it must keep a margin of |k|.
pub fn xa_air_rt_s_room_p(fs: Val, p: Val, k: Val) -> Val {
    if ((p == xa_air_rt_s_zero()) || (k == 0)) {
        true
    } else if (k > 0) {
        xa_air_rt_s_room_keys(xa_air_rt_s_atoms(fs, None), xa_air_rt_s_dists(xa_air_rt_s_rev(fs, None), p), p, (0 - k), (9223372036854775807 - k))
    } else {
        xa_air_rt_s_room_keys(xa_air_rt_s_atoms(fs, None), xa_air_rt_s_dists(fs, p), p, k, (9223372036854775808i128 + k))
    }
}

/// Scans atoms ks for zero bounded by at most zcap in distance map d, or another non-p atom bounded by at most lim.
pub fn xa_air_rt_s_room_keys(ks: Val, d: Val, p: Val, lim: Val, zcap: Val) -> Val {
    if (ks.is_none() || d.is_none()) {
        None
    } else {
        let e = (if (head(ks) == p) { None } else { xa_sb_get_val(head(ks), d) });
        if e.is_none() {
            xa_air_rt_s_room_keys(tail(ks), d, p, lim, zcap)
        } else if (head(ks) == xa_air_rt_s_zero()) {
            if (e <= zcap) {
                true
            } else {
                xa_air_rt_s_room_keys(tail(ks), d, p, lim, zcap)
            }
        } else if (e <= lim) {
            true
        } else {
            xa_air_rt_s_room_keys(tail(ks), d, p, lim, zcap)
        }
    }
}

/// Collects the symbols occurring anywhere in the forms of worklist stk onto acc.
pub fn xa_air_rt_s_syms(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if symbolp(head(stk)) {
        xa_air_rt_s_syms(tail(stk), if (head(stk).is_none() || al_truthy(&(xa_air_rt_in_list_p(head(stk), acc)))) {
            acc
        } else {
            cons(head(stk), acc)
        })
    } else if pairp(head(stk)) {
        xa_air_rt_s_syms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc)
    } else {
        xa_air_rt_s_syms(tail(stk), acc)
    }
}

/// Collects the symbols of the forms in stk that can carry an index-relevant value onto acc: subforms headed by
/// at, at-unchecked or load-u64 yield loaded data, so neither their slice nor their index symbols count.
pub fn xa_air_rt_s_flow_syms(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if symbolp(head(stk)) {
        xa_air_rt_s_flow_syms(tail(stk), if (head(stk).is_none() || al_truthy(&(xa_air_rt_in_list_p(head(stk), acc)))) {
            acc
        } else {
            cons(head(stk), acc)
        })
    } else if (pairp(head(stk)) &&
        al_truthy(&(xa_air_rt_in_list_p(head(head(stk)), vec![sym("at"), sym("at-unchecked"), sym("load-u64")])))) {
        xa_air_rt_s_flow_syms(tail(stk), acc)
    } else if pairp(head(stk)) {
        xa_air_rt_s_flow_syms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc)
    } else {
        xa_air_rt_s_flow_syms(tail(stk), acc)
    }
}

/// Collects the symbols a value can be a linear alias of: locals and slices of (len s) reached through +, -
/// and the arms of an if-expression (other operators and loads cannot alias an index for the prover).
pub fn xa_air_rt_s_value_syms(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        if symbolp(x) {
            xa_air_rt_s_value_syms(tail(stk), (if (x.is_none() || al_truthy(&(xa_air_rt_in_list_p(x, acc)))) { acc } else { cons(x, acc) }))
        } else if (al_truthy(&(xa_air_rt_s_form_p(x, 2))) && al_eq(head(x), sym("len"))) {
            xa_air_rt_s_value_syms(cons(nth(1, x), tail(stk)), acc)
        } else if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) &&
            (al_eq(head(x), sym("+")) || al_eq(head(x), sym("-")))) {
            xa_air_rt_s_value_syms(cons(nth(1, x), cons(nth(2, x), tail(stk))), acc)
        } else if (al_truthy(&(xa_air_rt_s_form_p(x, 4))) && al_eq(head(x), sym("if"))) {
            xa_air_rt_s_value_syms(cons(nth(2, x), cons(nth(3, x), tail(stk))), acc)
        } else {
            xa_air_rt_s_value_syms(tail(stk), acc)
        }
    }
}

/// Adds the symbols of xs missing from rel; returns (changed . rel).
pub fn xa_air_rt_s_rel_add(xs: Val, rel: Val, changed: Val) -> Val {
    if xs.is_none() {
        cons(changed, rel)
    } else if al_truthy(&(xa_air_rt_in_list_p(head(xs), rel))) {
        xa_air_rt_s_rel_add(tail(xs), rel, changed)
    } else {
        xa_air_rt_s_rel_add(tail(xs), cons(head(xs), rel), true)
    }
}

/// Returns true if any symbol of xs is in rel.
pub fn xa_air_rt_s_rel_any_p(xs: Val, rel: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(&(xa_air_rt_in_list_p(head(xs), rel))) {
        true
    } else {
        xa_air_rt_s_rel_any_p(tail(xs), rel)
    }
}

/// Relevance flows both ways across one assignment or binding of name x to e: a relevant x makes the symbols
/// e may alias relevant, and a relevant one of them makes x relevant (x may alias it). Returns (changed . rel).
pub fn xa_air_rt_s_rel_flow(x: Val, e: Val, rel: Val, changed: Val) -> Val {
    let xs = xa_air_rt_s_value_syms(vec![e], None);
    if al_truthy(&(xa_air_rt_in_list_p(x, rel))) {
        xa_air_rt_s_rel_add(xs, rel, changed)
    } else if al_truthy(&(xa_air_rt_s_rel_any_p(xs, rel))) {
        xa_air_rt_s_rel_add(vec![x], rel, changed)
    } else {
        cons(changed, rel)
    }
}

/// Applies the relevance flow rule to every (name i64 init) binding of a let/let* list.
pub fn xa_air_rt_s_rel_binds(bs: Val, rel: Val, changed: Val) -> Val {
    if (!pairp(bs)) {
        cons(changed, rel)
    } else if (al_truthy(&(xa_air_rt_s_form_p(head(bs), 3))) && symbolp(head(head(bs)))) {
        let r = xa_air_rt_s_rel_flow(head(head(bs)), nth(2, head(bs)), rel, changed);
        xa_air_rt_s_rel_binds(tail(bs), tail(r), head(r))
    } else {
        xa_air_rt_s_rel_binds(tail(bs), rel, changed)
    }
}

/// One relevance pass over a worklist of source forms: index operands of at/load-u64/put! are relevant; relevance
/// flows both ways across assignments and bindings and to every symbol of a comparison that mentions a relevant
/// one. Returns (changed . rel).
pub fn xa_air_rt_s_rel_pass(stk: Val, rel: Val, changed: Val) -> Val {
    if stk.is_none() {
        cons(changed, rel)
    } else {
        let f = head(stk);
        if (!(pairp(f) && al_truthy(&(xa_air_proper_list_p(f))))) {
            xa_air_rt_s_rel_pass(tail(stk), rel, changed)
        } else {
            let op = head(f);
            let n = xa_list_len(f);
            let r = (if ((al_eq(op, sym("at")) || al_eq(op, sym("load-u64")) || al_eq(op, sym("put!"))) && (n >= 3)) { xa_air_rt_s_rel_add(xa_air_rt_s_syms(vec![nth(2, f)], None), rel, changed) } else { (if (al_eq(op, sym("set!")) && (n == 3) && symbolp(nth(1, f))) { xa_air_rt_s_rel_flow(nth(1, f), nth(2, f), rel, changed) } else { (if ((al_eq(op, sym("let")) || al_eq(op, sym("let*"))) && (n >= 2)) { xa_air_rt_s_rel_binds(nth(1, f), rel, changed) } else { (if ((n == 3) &&
                al_truthy(&(xa_air_rt_in_list_p(op, vec![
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
                ])))) { {
                let xs = xa_air_rt_s_flow_syms(tail(f), None);
                if al_truthy(&(xa_air_rt_s_rel_any_p(xs, rel))) {
                    xa_air_rt_s_rel_add(xs, rel, changed)
                } else {
                    cons(changed, rel)
                }
            } } else { cons(changed, rel) }) }) }) });
            xa_air_rt_s_rel_pass(xa_append_fast((if pairp(op) { f } else { tail(f) }), tail(stk)), tail(r), head(r))
        }
    }
}

/// Repeats relevance passes over the body until no symbol is added.
pub fn xa_air_rt_s_rel_fix(body: Val, rel: Val) -> Val {
    let r = xa_air_rt_s_rel_pass(body, rel, None);
    if al_truthy(&(head(r))) {
        xa_air_rt_s_rel_fix(body, tail(r))
    } else {
        tail(r)
    }
}

/// Map of locals that can matter to a bounds proof (by name, flow-insensitively), seeded with the slice
/// parameter names so locals tied to a length count; facts about other locals are never recorded, which keeps
/// the fact graph small and only ever loses precision.
pub fn xa_air_rt_s_relevant(body: Val, seeds: Val) -> Val {
    xa_air_rt_s_rel_map(xa_air_rt_s_rel_fix(body, seeds), HashMap::new())
}

/// Symbols of the slice parameters in a typed parameter list (the relevance seeds).
pub fn xa_air_rt_s_slice_syms(ps: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        acc
    } else if (al_truthy(&(xa_air_rt_s_form_p(head(ps), 2))) &&
        pairp(nth(1, head(ps))) &&
        symbolp(head(head(ps)))) {
        xa_air_rt_s_slice_syms(tail(ps), cons(head(head(ps)), acc))
    } else {
        xa_air_rt_s_slice_syms(tail(ps), acc)
    }
}

/// Converts a symbol list into a name-string set.
pub fn xa_air_rt_s_rel_map(syms: Val, m: Val) -> Val {
    if syms.is_none() {
        m
    } else {
        xa_air_rt_s_rel_map(tail(syms), xa_sb_put(symbol_to_string(head(syms)), true, m))
    }
}

/// Returns true if fact atom a may carry facts: zero, slice lengths, and relevant locals (all, if no set is known).
pub fn xa_air_rt_s_rel_p(a: Val, env: Val) -> Val {
    let rel = xa_sb_get_val("xa-s-rel", env);
    if rel.is_none() {
        true
    } else {
        if (a == xa_air_rt_s_zero()) {
            true
        } else {
            if ((a.len() >= 9) &&
                    ((&a[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-s-len-")) {
                true
            } else {
                xa_sb_has_p(a, rel)
            }
        }
    }
}

/// Returns k when x is an integer literal usable as a bounds-fact constant (|k| < 2^31), else nil.
pub fn xa_air_rt_s_small_lit(x: Val) -> Val {
    if (numberp(x) && (!f64p(x)) && al_truthy(&(xa_air_rt_s_small_p(x)))) {
        x
    } else {
        None
    }
}

/// Resolves the innermost term of a constant chain: an i64 local, a slice length (len s), or a literal.
pub fn xa_air_rt_s_lin_atom(x: Val, env: Val) -> Val {
    if (!xa_air_rt_s_small_lit(x).is_none()) {
        cons(xa_air_rt_s_zero(), x)
    } else if symbolp(x) {
        let e = (if x.is_none() { None } else { xa_sb_get(symbol_to_string(x), env) });
        if ((!e.is_none()) && al_eq(tail(e), sym("i64"))) {
            cons(symbol_to_string(x), 0)
        } else {
            None
        }
    } else if (al_truthy(&(xa_air_rt_s_form_p(x, 2))) && al_eq(head(x), sym("len")) && symbolp(nth(1, x))) {
        let e = (if (nth(1, x)).is_none() { None } else { xa_sb_get(symbol_to_string(nth(1, x)), env) });
        if ((!e.is_none()) && pairp(tail(e))) {
            cons(symbol_to_string(nth(1, tail(e))), 0)
        } else {
            None
        }
    } else {
        None
    }
}

/// Peels `(+ e k)`, `(+ k e)` and `(- e k)` layers off x, pushing each constant (outermost last) onto ks.
/// Returns (innermost-term . constants innermost-first).
pub fn xa_air_rt_s_lin_peel(x: Val, ks: Val) -> Val {
    if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) &&
        (al_eq(head(x), sym("+")) || al_eq(head(x), sym("-")))) {
        let kr = xa_air_rt_s_small_lit(nth(2, x));
        let kl = (if al_eq(head(x), sym("+")) { xa_air_rt_s_small_lit(nth(1, x)) } else { None });
        if (!kr.is_none()) {
            xa_air_rt_s_lin_peel(nth(1, x), cons((if al_eq(head(x), sym("+")) { kr } else { (0 - kr) }), ks))
        } else if (!kl.is_none()) {
            xa_air_rt_s_lin_peel(nth(2, x), cons(kl, ks))
        } else {
            cons(x, ks)
        }
    } else {
        cons(x, ks)
    }
}

/// Adds the peeled constants innermost-first, requiring each partial sum atom + k to stay in i64 range.
pub fn xa_air_rt_s_lin_sum(fs: Val, p: Val, k: Val, ks: Val) -> Val {
    if ks.is_none() {
        cons(p, k)
    } else {
        let k1 = (k + head(ks));
        if (al_truthy(&(xa_air_rt_s_small_p(k1))) && al_truthy(&(xa_air_rt_s_room_p(fs, p, k1)))) {
            xa_air_rt_s_lin_sum(fs, p, k1, tail(ks))
        } else {
            None
        }
    }
}

/// Returns (atom . k) when expression x equals atom + k without wrapping, or nil when x is not such a linear term.
pub fn xa_air_rt_s_lin(x: Val, env: Val, fs: Val) -> Val {
    let pk = xa_air_rt_s_lin_peel(x, None);
    let base = xa_air_rt_s_lin_atom(head(pk), env);
    if base.is_none() {
        None
    } else {
        xa_air_rt_s_lin_sum(fs, head(base), tail(base), tail(pk))
    }
}

/// Records lin(a) - lin(b) <= c when both sides are linear terms.
pub fn xa_air_rt_s_fact_lin(fs: Val, la: Val, lb: Val, c: Val) -> Val {
    if (la.is_none() || lb.is_none()) {
        fs
    } else {
        xa_air_rt_s_fact_add(fs, head(la), head(lb), ((c - tail(la)) + tail(lb)))
    }
}

/// Linear term of x when its atom may carry facts (see xa-air-rt-s-rel-p), else nil.
pub fn xa_air_rt_s_rel_lin(x: Val, env: Val, fs: Val) -> Val {
    let l = xa_air_rt_s_lin(x, env, fs);
    if ((!l.is_none()) && al_truthy(&(xa_air_rt_s_rel_p(head(l), env)))) {
        l
    } else {
        None
    }
}

/// Returns true if linear term l is provably >= 0.
pub fn xa_air_rt_s_nonneg_p(fs: Val, l: Val) -> Val {
    if (!l.is_none()) {
        xa_air_rt_s_prove(fs, xa_air_rt_s_zero(), head(l), tail(l))
    } else {
        None
    }
}

/// Adds the facts implied by comparison `(op a b)` evaluating to pol.
pub fn xa_air_rt_s_cmp_facts(op: Val, a: Val, b: Val, pol: Val, env: Val, fs: Val) -> Val {
    if al_eq(op, sym(">")) {
        xa_air_rt_s_cmp_facts_lin(sym("<"), b, a, pol, env, fs)
    } else if al_eq(op, sym(">=")) {
        xa_air_rt_s_cmp_facts_lin(sym("<="), b, a, pol, env, fs)
    } else if al_eq(op, sym("u>")) {
        xa_air_rt_s_cmp_facts_lin(sym("u<"), b, a, pol, env, fs)
    } else if al_eq(op, sym("u>=")) {
        xa_air_rt_s_cmp_facts_lin(sym("u<="), b, a, pol, env, fs)
    } else {
        xa_air_rt_s_cmp_facts_lin(op, a, b, pol, env, fs)
    }
}

/// Adds the facts of a normalized comparison (op is <, <=, =, !=, u< or u<=) evaluating to pol.
pub fn xa_air_rt_s_cmp_facts_lin(op: Val, a: Val, b: Val, pol: Val, env: Val, fs: Val) -> Val {
    let la = xa_air_rt_s_rel_lin(a, env, fs);
    let lb = xa_air_rt_s_rel_lin(b, env, fs);
    let z = cons(xa_air_rt_s_zero(), 0);
    if al_eq(op, sym("<")) {
        if al_truthy(&(pol)) {
            xa_air_rt_s_fact_lin(fs, la, lb, -1)
        } else {
            xa_air_rt_s_fact_lin(fs, lb, la, 0)
        }
    } else if al_eq(op, sym("<=")) {
        if al_truthy(&(pol)) {
            xa_air_rt_s_fact_lin(fs, la, lb, 0)
        } else {
            xa_air_rt_s_fact_lin(fs, lb, la, -1)
        }
    } else if ((al_eq(op, sym("=")) && al_truthy(&(pol))) || (al_eq(op, sym("!=")) && (!al_truthy(&(pol))))) {
        xa_air_rt_s_fact_lin(xa_air_rt_s_fact_lin(fs, la, lb, 0), lb, la, 0)
    } else if (al_eq(op, sym("u<")) || al_eq(op, sym("u<="))) {
        let strict = (if al_eq(op, sym("u<")) { -1 } else { 0 });
        if (al_truthy(&(pol)) && al_truthy(&(xa_air_rt_s_nonneg_p(fs, lb)))) {
            xa_air_rt_s_fact_lin(xa_air_rt_s_fact_lin(fs, z, la, 0), la, lb, strict)
        } else if ((!al_truthy(&(pol))) &&
            al_truthy(&(xa_air_rt_s_nonneg_p(fs, la))) &&
            al_truthy(&(xa_air_rt_s_nonneg_p(fs, lb)))) {
            xa_air_rt_s_fact_lin(fs, lb, la, (-1 - strict))
        } else {
            fs
        }
    } else {
        fs
    }
}

/// Adds the facts implied by bool condition c evaluating to pol (and/or/not follow short-circuit order).
pub fn xa_air_rt_s_cond_facts(c: Val, pol: Val, env: Val, fs: Val) -> Val {
    if (!(pairp(c) && al_truthy(&(xa_air_proper_list_p(c))))) {
        fs
    } else {
        let op = head(c);
        let n = xa_list_len(c);
        if (al_eq(op, sym("not")) && (n == 2)) {
            xa_air_rt_s_cond_facts(nth(1, c), (!al_truthy(&(pol))), env, fs)
        } else if al_eq(op, sym("and")) {
            if al_truthy(&(pol)) {
                xa_air_rt_s_conj_facts(tail(c), true, env, fs)
            } else {
                fs
            }
        } else if al_eq(op, sym("or")) {
            if al_truthy(&(pol)) {
                fs
            } else {
                xa_air_rt_s_conj_facts(tail(c), None, env, fs)
            }
        } else if ((n == 3) &&
            al_truthy(&(xa_air_rt_in_list_p(op, vec![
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
            ])))) {
            xa_air_rt_s_cmp_facts(op, nth(1, c), nth(2, c), pol, env, fs)
        } else {
            fs
        }
    }
}

/// Adds the facts of every operand of an and (pol true) or or (pol false) in evaluation order.
pub fn xa_air_rt_s_conj_facts(cs: Val, pol: Val, env: Val, fs: Val) -> Val {
    if cs.is_none() {
        fs
    } else {
        xa_air_rt_s_conj_facts(tail(cs), pol, env, xa_air_rt_s_cond_facts(head(cs), pol, env, fs))
    }
}

/// Facts after local x takes the value of an if-expression: the join of both arms under their conditions.
pub fn xa_air_rt_s_assign_if(fs: Val, x: Val, e: Val, env: Val) -> Val {
    xa_air_rt_s_join(xa_air_rt_s_assign(xa_air_rt_s_cond_facts(nth(1, e), true, env, fs), x, nth(2, e), env), xa_air_rt_s_assign(xa_air_rt_s_cond_facts(nth(1, e), None, env, fs), x, nth(3, e), env))
}

/// Facts after local x takes the value of source expression e (if-expressions join both arms);
/// a local that cannot matter to a bounds proof just loses its facts.
pub fn xa_air_rt_s_assign(fs: Val, x: Val, e: Val, env: Val) -> Val {
    if (!(al_truthy(&(xa_air_rt_s_rel_p(x, env))))) {
        xa_air_rt_s_elim(fs, x)
    } else if (al_truthy(&(xa_air_rt_s_form_p(e, 4))) && al_eq(head(e), sym("if"))) {
        xa_air_rt_s_assign_if(fs, x, e, env)
    } else {
        xa_air_rt_s_assign_lin(fs, x, xa_air_rt_s_rel_lin(e, env, fs))
    }
}

/// Facts after local x takes the value lin l = (atom . k) (or an unknown value when l is nil).
pub fn xa_air_rt_s_assign_lin(fs: Val, x: Val, l: Val) -> Val {
    if l.is_none() {
        xa_air_rt_s_elim(fs, x)
    } else if (head(l) == x) {
        xa_air_rt_s_shift(fs, x, tail(l), None)
    } else {
        let fs1 = xa_air_rt_s_elim(fs, x);
        xa_air_rt_s_fact_add(xa_air_rt_s_fact_add(fs1, x, head(l), tail(l)), head(l), x, (0 - tail(l)))
    }
}

/// Chooses which index checks a w-byte access at source index idx must keep: both, neg, end, or none.
pub fn xa_air_rt_s_check_mode(idx: Val, sl: Val, w: Val, env: Val, fs: Val) -> Val {
    let l = xa_air_rt_s_lin(idx, env, fs);
    let lo = xa_air_rt_s_nonneg_p(fs, l);
    let hi = if (!l.is_none()) {
        xa_air_rt_s_prove(fs, head(l), symbol_to_string(nth(1, sl)), (0 - (tail(l) + w)))
    } else {
        None
    };
    if (al_truthy(&(lo)) && al_truthy(&(hi))) {
        sym("none")
    } else if al_truthy(&(lo)) {
        sym("end")
    } else if al_truthy(&(hi)) {
        sym("neg")
    } else {
        sym("both")
    }
}

/// Keeps the facts of cands that still follow from fs.
pub fn xa_air_rt_s_provable(fs: Val, cands: Val, acc: Val) -> Val {
    if cands.is_none() {
        reverse(acc)
    } else {
        let c = head(cands);
        xa_air_rt_s_provable(fs, tail(cands), if al_truthy(&(xa_air_rt_s_prove(fs, nth(0, c), nth(1, c), nth(2, c)))) {
            cons(c, acc)
        } else {
            acc
        })
    }
}

/// Adds candidate invariants relating assigned local x to every atom y the loop leaves unchanged.
pub fn xa_air_rt_s_cands_ys(ys: Val, x: Val, dfw: Val, dbw: Val, assigned: Val, acc: Val) -> Val {
    if ys.is_none() {
        acc
    } else {
        let y = head(ys);
        let ef = if (dfw.is_none() || al_truthy(&(xa_air_rt_in_list_p(y, assigned)))) {
            None
        } else {
            xa_sb_get_val(y, dfw)
        };
        let eb = if (dbw.is_none() || al_truthy(&(xa_air_rt_in_list_p(y, assigned)))) {
            None
        } else {
            xa_sb_get_val(y, dbw)
        };
        let acc1 = (if ef.is_none() { acc } else { xa_air_rt_s_fact_add(acc, y, x, ef) });
        xa_air_rt_s_cands_ys(tail(ys), x, dfw, dbw, assigned, (if eb.is_none() { acc1 } else { xa_air_rt_s_fact_add(acc1, x, y, eb) }))
    }
}

/// Candidate loop invariants: every bound between an assigned local and an atom the loop leaves unchanged.
pub fn xa_air_rt_s_loop_cands(xs: Val, fs: Val, assigned: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let x = head(xs);
        xa_air_rt_s_loop_cands(tail(xs), fs, assigned, xa_air_rt_s_cands_ys(xa_air_rt_s_atoms(fs, None), x, xa_air_rt_s_dists(fs, x), xa_air_rt_s_dists(xa_air_rt_s_rev(fs, None), x), assigned, acc))
    }
}

/// Drops facts about names from the break-point fact sets recorded since old (they leave a let scope).
pub fn xa_air_rt_s_brk_elim(brk: Val, old: Val, names: Val, acc: Val) -> Val {
    if (al_eq(brk, old) || (!pairp(brk))) {
        xa_rev_prepend(acc, brk)
    } else {
        xa_air_rt_s_brk_elim(tail(brk), old, names, cons(xa_air_rt_s_elim_all(head(brk), names), acc))
    }
}

/// Typechecks and expands a typed Alien-S expression, enforcing that its inferred type equals want.
pub fn xa_air_rt_s_expr(x: Val, want: Val, env: Val, fs: Val) -> Val {
    let typed = xa_air_rt_s_expr_type(x, env, fs);
    let actual = head(typed);
    if al_eq(actual, want) {
        tail(typed)
    } else {
        panic!("{}", concat("Alien-S: expected ", symbol_to_string(want), ", got ", symbol_to_string(actual)));
    }
}

/// Expands and/or operands in order, each under the facts its evaluation implies (and: earlier true, or: earlier false).
pub fn xa_air_rt_s_bool_args(xs: Val, pol: Val, env: Val, fs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let e = xa_air_rt_s_expr(head(xs), sym("bool"), env, fs);
        xa_air_rt_s_bool_args(tail(xs), pol, env, xa_air_rt_s_cond_facts(head(xs), pol, env, fs), cons(e, acc))
    }
}

/// Infers type ('i64 or 'bool) and expands a whitelisted typed Alien-S expression into routine-DSL form.
pub fn xa_air_rt_s_expr_type(x: Val, env: Val, fs: Val) -> Val {
    if (numberp(x) && (!f64p(x))) {
        if ((x < -9223372036854775808) || (x > 9223372036854775807)) {
            panic!("{}", "Alien-S: i64 literal out of range");
        } else {
            cons(sym("i64"), x)
        }
    } else if symbolp(x) {
        if al_eq(xa_air_rt_s_binding(x, env), sym("i64")) {
            cons(sym("i64"), x)
        } else {
            panic!("{}", "Alien-S: a slice isn't a scalar; use len or at");
        }
    } else if (pairp(x) && al_truthy(&(xa_air_proper_list_p(x)))) {
        let op = head(x);
        if (al_eq(op, sym("len")) && al_truthy(&(xa_air_rt_s_form_p(x, 2)))) {
            cons(sym("i64"), nth(1, xa_air_rt_s_slice(nth(1, x), env)))
        } else if (al_eq(op, sym("at")) && al_truthy(&(xa_air_rt_s_form_p(x, 3)))) {
            let sl = xa_air_rt_s_slice(nth(1, x), env);
            let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            let mode = xa_air_rt_s_check_mode(nth(2, x), sl, 1, env, fs);
            cons(
                sym("i64"),
                if al_eq(mode, sym("none")) {
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), head(sl), idx]]
                } else {
                    vec![sym("xa-s-byte-at"), mode, head(sl), nth(1, sl), idx]
                }
            )
        } else if (al_eq(op, sym("at-unchecked")) && al_truthy(&(xa_air_rt_s_form_p(x, 3)))) {
            let sl = xa_air_rt_s_slice(nth(1, x), env);
            let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            cons(sym("i64"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), head(sl), idx]])
        } else if (al_eq(op, sym("load-u64")) && al_truthy(&(xa_air_rt_s_form_p(x, 3)))) {
            let sl = xa_air_rt_s_slice(nth(1, x), env);
            let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            let mode = xa_air_rt_s_check_mode(nth(2, x), sl, 8, env, fs);
            cons(
                sym("i64"),
                if al_eq(mode, sym("none")) {
                    vec![sym("load"), sym("i64"), head(sl), idx]
                } else {
                    vec![sym("xa-s-load-u64"), mode, head(sl), nth(1, sl), idx]
                }
            )
        } else if (al_eq(op, sym("ctz")) && al_truthy(&(xa_air_rt_s_form_p(x, 2)))) {
            cons(sym("i64"), vec![sym("ctz"), xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs)])
        } else if (al_eq(op, sym("if")) && al_truthy(&(xa_air_rt_s_form_p(x, 4)))) {
            let c = xa_air_rt_s_expr(nth(1, x), sym("bool"), env, fs);
            let a = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, xa_air_rt_s_cond_facts(nth(1, x), true, env, fs));
            let b = xa_air_rt_s_expr(nth(3, x), sym("i64"), env, xa_air_rt_s_cond_facts(nth(1, x), None, env, fs));
            cons(sym("i64"), vec![sym("if"), c, a, b])
        } else if ((al_eq(op, sym("and")) || al_eq(op, sym("or"))) && (xa_list_len(x) >= 2)) {
            cons(sym("bool"), cons(op, xa_air_rt_s_bool_args(tail(x), al_eq(op, sym("and")), env, fs, None)))
        } else if (al_eq(op, sym("not")) && al_truthy(&(xa_air_rt_s_form_p(x, 2)))) {
            cons(sym("bool"), vec![sym("not"), xa_air_rt_s_expr(nth(1, x), sym("bool"), env, fs)])
        } else if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) && al_truthy(&(xa_air_rt_s_binop_p(op)))) {
            let math = xa_air_rt_in_list_p(op, vec![sym("+"), sym("-"), sym("*"), sym("bit-and"), sym("bit-or"), sym("bit-xor")]);
            let a = xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs);
            let b = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            cons(
                (if al_truthy(&(math)) { sym("i64") } else { sym("bool") }),
                vec![xa_air_rt_s_binop_target(op), a, b]
            )
        } else if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) && al_truthy(&(xa_air_rt_s_shift_p(op)))) {
            let a = xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs);
            let b = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            cons(sym("i64"), vec![op, a, xa_air_rt_s_shift_cnt(b)])
        } else {
            panic!("{}", "Alien-S: unsupported expression or wrong operand count");
        }
    } else {
        panic!("{}", "Alien-S: expected an i64 expression");
    }
}

/// Returns true if op is a whitelisted binary arithmetic, bitwise, or signed/unsigned comparison operator.
pub fn xa_air_rt_s_binop_p(op: Val) -> Val {
    xa_air_rt_in_list_p(op, vec![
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
}

/// Map a typed Alien-S binary operator symbol to the underlying routine-DSL operator.
pub fn xa_air_rt_s_binop_target(op: Val) -> Val {
    if al_eq(op, sym("bit-and")) {
        sym("and")
    } else if al_eq(op, sym("bit-or")) {
        sym("or")
    } else if al_eq(op, sym("bit-xor")) {
        sym("xor")
    } else if al_eq(op, sym("=")) {
        sym("==")
    } else {
        op
    }
}

/// Return true if op is one of the 64-bit i64 shift operators (shl, shr, sar).
pub fn xa_air_rt_s_shift_p(op: Val) -> Val {
    xa_air_rt_in_list_p(op, vec![sym("shl"), sym("shr"), sym("sar")])
}

/// Mask an i64 shift count modulo 64 (0..63), folding integer literals at expansion time.
pub fn xa_air_rt_s_shift_cnt(b: Val) -> Val {
    if numberp(b) {
        al_mod((al_mod(b, 64) + 64), 64)
    } else {
        vec![sym("and"), b, 63]
    }
}

/// Expands sequential let* scalar bindings left-to-right, returning (bindings env facts names).
pub fn xa_air_rt_s_bindings(bs: Val, env: Val, fs: Val, acc: Val, names: Val) -> Val {
    if bs.is_none() {
        vec![reverse(acc), env, fs, names]
    } else {
        let b = head(bs);
        let valid = if (al_truthy(&(xa_air_rt_s_form_p(b, 3))) && al_eq(nth(1, b), sym("i64"))) {
            true
        } else {
            panic!("{}", "Alien-S: expected (name i64 initializer)")
        };
        let nm = xa_air_rt_s_name(head(b));
        let init = xa_air_rt_s_expr(nth(2, b), sym("i64"), env, fs);
        xa_air_rt_s_bindings(tail(bs), xa_sb_put(nm, sym("i64"), env), xa_air_rt_s_assign(fs, nm, nth(2, b), env), cons(vec![head(b), sym("i64"), init], acc), cons(nm, names))
    }
}

/// Expand parallel let bindings in outer-env, rejecting duplicate names in the same binding list.
/// Initializers expand under the entry facts fs0 (they read the outer scope); fs accumulates the bindings.
/// Returns (bindings body-env facts names); an initializer naming an earlier sibling records no facts.
pub fn xa_air_rt_s_let_bindings(bs: Val, outer_env: Val, body_env: Val, fs0: Val, fs: Val, seen: Val, acc: Val, syms: Val) -> Val {
    if bs.is_none() {
        vec![reverse(acc), body_env, fs, xa_air_rt_s_sym_names(syms, None)]
    } else {
        let b = head(bs);
        let valid = if (al_truthy(&(xa_air_rt_s_form_p(b, 3))) && al_eq(nth(1, b), sym("i64"))) {
            true
        } else {
            panic!("{}", "Alien-S: expected (name i64 initializer)")
        };
        let nm = xa_air_rt_s_name(head(b));
        let dup = if (xa_sb_get(nm, seen)).is_none() {
            true
        } else {
            panic!("{}", concat("Alien-S: duplicate let binding ", nm))
        };
        let init = xa_air_rt_s_expr(nth(2, b), sym("i64"), outer_env, fs0);
        let fs1 = if al_truthy(&(xa_air_rt_s_mentions_p(vec![nth(2, b)], syms))) {
            xa_air_rt_s_elim(fs, nm)
        } else {
            xa_air_rt_s_assign(fs, nm, nth(2, b), outer_env)
        };
        xa_air_rt_s_let_bindings(tail(bs), outer_env, xa_sb_put(nm, sym("i64"), body_env), fs0, fs1, xa_sb_put(nm, true, seen), cons(vec![head(b), sym("i64"), init], acc), cons(head(b), syms))
    }
}

/// Converts bound symbols to their name strings.
pub fn xa_air_rt_s_sym_names(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        xa_air_rt_s_sym_names(tail(syms), cons(symbol_to_string(head(syms)), acc))
    }
}

/// Expands statements in order, threading facts; returns (stmts facts exits brk).
/// After a statement that never falls through, the rest is unreachable and keeps the earlier facts.
pub fn xa_air_rt_s_stmts(xs: Val, env: Val, fs: Val, brk: Val, acc: Val, exits: Val) -> Val {
    if xs.is_none() {
        vec![reverse(acc), fs, exits, brk]
    } else {
        let r = xa_air_rt_s_stmt(head(xs), env, fs, brk);
        xa_air_rt_s_stmts(tail(xs), env, (if al_truthy(&(nth(2, r))) { fs } else { nth(1, r) }), nth(3, r), cons(nth(0, r), acc), (if al_truthy(&(exits)) { exits } else { nth(2, r) }))
    }
}

/// Expands a let/let* body and leaves its scope: facts about the bound names are forgotten (also at breaks inside).
pub fn xa_air_rt_s_scope(head_2: Val, b: Val, body: Val, brk: Val) -> Val {
    let r = xa_air_rt_s_stmts(body, nth(1, b), nth(2, b), brk, None, None);
    let names = nth(3, b);
    vec![
        cons(head_2, cons(nth(0, b), nth(0, r))),
        xa_air_rt_s_elim_all(nth(1, r), names),
        nth(2, r),
        xa_air_rt_s_brk_elim(nth(3, r), brk, names, None)
    ]
}

/// Expands one if arm as a single statement, returning (stmt facts exits brk) like xa-air-rt-s-stmt.
pub fn xa_air_rt_s_arm(x: Val, env: Val, fs: Val, brk: Val) -> Val {
    let r = xa_air_rt_s_stmts(vec![x], env, fs, brk, None, None);
    vec![head(nth(0, r)), nth(1, r), nth(2, r), nth(3, r)]
}

/// Expands a while loop: candidate invariants that fail at the end of the body are dropped and the body re-expanded.
pub fn xa_air_rt_s_while_fix(x: Val, env: Val, base: Val, cands: Val, brk: Val) -> Val {
    let head_2 = xa_air_rt_s_fact_add_all(base, cands);
    let c = xa_air_rt_s_expr(nth(1, x), sym("bool"), env, head_2);
    let r = xa_air_rt_s_stmts(tail(tail(x)), env, xa_air_rt_s_cond_facts(nth(1, x), true, env, head_2), None, None, None);
    let kept = (if al_truthy(&(nth(2, r))) { cands } else { xa_air_rt_s_provable(nth(1, r), cands, None) });
    if (xa_list_len(kept) < xa_list_len(cands)) {
        xa_air_rt_s_while_fix(x, env, base, kept, brk)
    } else {
        vec![
            cons(sym("while"), cons(c, nth(0, r))),
            xa_air_rt_s_join_all(nth(3, r), xa_air_rt_s_cond_facts(nth(1, x), None, env, head_2)),
            None,
            brk
        ]
    }
}

/// Typechecks and expands one statement; returns (stmt facts exits brk), where brk lists break-point facts
/// of the innermost while (or is 'none outside loops) and exits is true when control never falls through.
pub fn xa_air_rt_s_stmt(x: Val, env: Val, fs: Val, brk: Val) -> Val {
    if (!(pairp(x) && al_truthy(&(xa_air_proper_list_p(x))))) {
        panic!("{}", "Alien-S: expected a statement");
    } else {
        let op = head(x);
        let n = xa_list_len(x);
        if (al_eq(op, sym("return")) && (n == 2)) {
            vec![vec![sym("ret"), xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs)], fs, true, brk]
        } else if (al_eq(op, sym("set!")) && (n == 3)) {
            let v = nth(1, x);
            if al_eq(xa_air_rt_s_binding(v, env), sym("i64")) {
                vec![
                    vec![sym("set!"), v, xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs)],
                    xa_air_rt_s_assign(fs, symbol_to_string(v), nth(2, x), env),
                    None,
                    brk
                ]
            } else {
                panic!("{}", "Alien-S: slice parameters cannot be assigned");
            }
        } else if (al_eq(op, sym("put!")) && (n == 4)) {
            let sl = xa_air_rt_s_mut_slice(nth(1, x), env);
            let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            let val = xa_air_rt_s_expr(nth(3, x), sym("i64"), env, fs);
            let mode = xa_air_rt_s_check_mode(nth(2, x), sl, 1, env, fs);
            vec![vec![sym("xa-s-byte-put"), mode, head(sl), nth(1, sl), idx, val], fs, None, brk]
        } else if (al_eq(op, sym("break")) && (n == 1)) {
            if al_eq(brk, sym("none")) {
                panic!("{}", "Alien-S: break outside while");
            } else {
                vec![vec![sym("break")], fs, true, cons(fs, brk)]
            }
        } else if (al_eq(op, sym("let")) && (n >= 3) && al_truthy(&(xa_air_proper_list_p(nth(1, x))))) {
            xa_air_rt_s_scope(sym("let"), xa_air_rt_s_let_bindings(nth(1, x), env, env, fs, fs, HashMap::new(), None, None), tail(tail(x)), brk)
        } else if (al_eq(op, sym("let*")) && (n >= 3) && al_truthy(&(xa_air_proper_list_p(nth(1, x))))) {
            xa_air_rt_s_scope(sym("let*"), xa_air_rt_s_bindings(nth(1, x), env, fs, None, None), tail(tail(x)), brk)
        } else if (al_eq(op, sym("if")) && ((n == 3) || (n == 4))) {
            let c = xa_air_rt_s_expr(nth(1, x), sym("bool"), env, fs);
            let rt = xa_air_rt_s_arm(nth(2, x), env, xa_air_rt_s_cond_facts(nth(1, x), true, env, fs), brk);
            let fe = xa_air_rt_s_cond_facts(nth(1, x), None, env, fs);
            let re = if (n == 4) {
                xa_air_rt_s_arm(nth(3, x), env, fe, nth(3, rt))
            } else {
                vec![None, fe, None, nth(3, rt)]
            };
            let ext = nth(2, rt);
            let exe = nth(2, re);
            vec![
                if (n == 4) {
                    vec![sym("if"), c, nth(0, rt), nth(0, re)]
                } else {
                    vec![sym("if"), c, nth(0, rt)]
                },
                (if (al_truthy(&(ext)) && al_truthy(&(exe))) { fs } else { (if al_truthy(&(ext)) { nth(1, re) } else { (if al_truthy(&(exe)) { nth(1, rt) } else { xa_air_rt_s_join(nth(1, rt), nth(1, re)) }) }) }),
                (if al_truthy(&(ext)) { exe } else { None }),
                nth(3, re)
            ]
        } else if (al_eq(op, sym("while")) && (n >= 3)) {
            let assigned = xa_air_rt_s_assigned(tail(tail(x)), None);
            xa_air_rt_s_while_fix(x, env, xa_air_rt_s_elim_all(fs, assigned), xa_air_rt_s_loop_cands(assigned, fs, assigned, None), brk)
        } else if al_eq(op, sym("progn")) {
            let r = xa_air_rt_s_stmts(tail(x), env, fs, brk, None, None);
            vec![cons(sym("progn"), nth(0, r)), nth(1, r), nth(2, r), nth(3, r)]
        } else {
            panic!("{}", "Alien-S: unsupported statement or wrong operand count");
        }
    }
}

/// Expands a typed Alien-S leaf `(def name (params...) -> i64 stmts...)` into a noguard routine form.
pub fn xa_air_rt_s_expand(form: Val) -> Val {
    if (!(pairp(form) &&
        al_truthy(&(xa_air_proper_list_p(form))) &&
        (xa_list_len(form) >= 6) &&
        al_eq(head(form), sym("def")) &&
        al_truthy(&(xa_air_proper_list_p(nth(2, form)))) &&
        al_eq(nth(3, form), sym("->")) &&
        al_eq(nth(4, form), sym("i64")))) {
        panic!("{}", "Alien-S: expected (def name (params...) -> i64 statements...)");
    } else {
        let name = xa_air_rt_s_name(nth(1, form));
        let p = xa_air_rt_s_params(nth(2, form), HashMap::new(), None, None);
        let src = tail(tail(tail(tail(tail(form)))));
        let env = xa_sb_put(
            "xa-s-rel",
            xa_air_rt_s_relevant(src, xa_air_rt_s_slice_syms(nth(2, form), None)),
            nth(0, p)
        );
        let body = nth(0, xa_air_rt_s_stmts(src, env, None, sym("none"), None, None));
        let ptrs = nth(2, p);
        let stmts = (if ptrs.is_none() { body } else { vec![cons(sym("let"), cons(ptrs, body))] });
        append(
            vec![
                sym("routine"),
                name,
                nth(1, p),
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard")]
            ],
            stmts
        )
    }
}

/// Maps an Alien-S v2 integer/bitwise binary operator keyword to its AIR-L opcode.
pub fn xa_air_rt_bin_alu_op(hd: Val) -> Val {
    if (hd == "+") {
        "l.add"
    } else if (hd == "-") {
        "l.sub"
    } else if (hd == "*") {
        "l.mul"
    } else if (hd == "sdiv") {
        "l.sdiv"
    } else if (hd == "srem") {
        "l.srem"
    } else if (hd == "udiv") {
        "l.udiv"
    } else if (hd == "urem") {
        "l.urem"
    } else if (hd == "and") {
        "l.and"
    } else if (hd == "or") {
        "l.or"
    } else if (hd == "xor") {
        "l.xor"
    } else if (hd == "shl") {
        "l.shl"
    } else if (hd == "shr") {
        "l.shr"
    } else if (hd == "sar") {
        "l.sar"
    } else {
        None
    }
}

/// Maps an Alien-S v2 signed or unsigned integer comparison keyword to its AIR-L opcode.
pub fn xa_air_rt_cmp_op(hd: Val) -> Val {
    if (hd == "==") {
        "l.eq"
    } else if (hd == "!=") {
        "l.ne"
    } else if (hd == "<") {
        "l.lt"
    } else if (hd == "<=") {
        "l.le"
    } else if (hd == ">") {
        "l.gt"
    } else if (hd == ">=") {
        "l.ge"
    } else if (hd == "u<") {
        "l.ult"
    } else if (hd == "u<=") {
        "l.ule"
    } else if (hd == "u>") {
        "l.ugt"
    } else if (hd == "u>=") {
        "l.uge"
    } else {
        None
    }
}

/// Maps an Alien-S v2 f64 or f32 binary arithmetic keyword to its (AIR-L-opcode result-type) pair.
pub fn xa_air_rt_fbin_op(hd: Val) -> Val {
    if (hd == "fadd") {
        vec!["l.fadd", "f64"]
    } else if (hd == "fsub") {
        vec!["l.fsub", "f64"]
    } else if (hd == "fmul") {
        vec!["l.fmul", "f64"]
    } else if (hd == "fdiv") {
        vec!["l.fdiv", "f64"]
    } else if (hd == "f32-add") {
        vec!["l.fadd", "f32"]
    } else if (hd == "f32-sub") {
        vec!["l.fsub", "f32"]
    } else if (hd == "f32-mul") {
        vec!["l.fmul", "f32"]
    } else if (hd == "f32-div") {
        vec!["l.fdiv", "f32"]
    } else {
        None
    }
}

/// Maps an Alien-S v2 floating-point comparison keyword to its AIR l.fcmp predicate symbol.
pub fn xa_air_rt_fcmp_op(hd: Val) -> Val {
    if (hd == "f==") {
        "oeq"
    } else if (hd == "f!=") {
        "une"
    } else if (hd == "f<") {
        "olt"
    } else if (hd == "f<=") {
        "ole"
    } else if (hd == "f>") {
        "ogt"
    } else if (hd == "f>=") {
        "oge"
    } else if (hd == "f-ord") {
        "ord"
    } else {
        None
    }
}

/// Resolves an ISA string, canonical target triple, or target descriptor to its ordered (impl ...) fallback chain.
/// Legacy ISA strings ("x86-64", "aarch64") prepend "static" so zero-libc --out-elf builds emit zero external C calls.
pub fn xa_air_rt_target_chain(target: Val) -> Val {
    if (pairp(target) && (xa_list_len(target) >= 8)) {
        xa_tgt_impl_chain(target)
    } else if (target == "x86-64") {
        vec!["static", "x86-64-linux", "linux-glibc", "linux", "linux-kernel", "x86-64", "portable"]
    } else if (target == "aarch64") {
        vec!["static", "aarch64-linux", "linux-glibc", "linux", "linux-kernel", "aarch64", "portable"]
    } else if stringp(target) {
        let td = xa_tgt_lookup(target);
        if (!td.is_none()) {
            xa_tgt_impl_chain(td)
        } else {
            vec![target, "portable"]
        }
    } else {
        vec!["portable"]
    }
}

/// Reports whether a target string or descriptor belongs to the Apple (Darwin/iOS) target family.
pub fn xa_air_rt_target_apple_p(target: Val) -> Val {
    (!(xa_air_rt_in_list_p("apple", xa_air_rt_target_chain(target))).is_none())
}

/// Reports whether a target string or descriptor belongs to the Windows target family.
pub fn xa_air_rt_target_windows_p(target: Val) -> Val {
    (!(xa_air_rt_in_list_p("windows", xa_air_rt_target_chain(target))).is_none())
}

/// Reports whether a target lowers Linux (sys ...) forms through PAL bridge routines (Apple or Windows).
pub fn xa_air_rt_target_pal_sys_p(target: Val) -> Val {
    al_or(xa_air_rt_target_apple_p(target), || xa_air_rt_target_windows_p(target))
}

/// Maps a Linux syscall name to its PAL compatibility bridge routine when lowering for Apple or Windows.
pub fn xa_air_rt_sys_pal_name(sname: Val) -> Val {
    if (sname == "mmap") {
        "rt_pal_sys_mmap"
    } else if (sname == "munmap") {
        "rt_pal_munmap"
    } else if (sname == "mprotect") {
        "rt_pal_mprotect"
    } else if (sname == "madvise") {
        "rt_pal_madvise"
    } else if (sname == "close") {
        "rt_pal_close"
    } else if (sname == "read") {
        "rt_pal_read"
    } else if (sname == "write") {
        "rt_pal_write"
    } else if (sname == "openat") {
        "rt_pal_sys_openat"
    } else if (sname == "exit_group") {
        "rt_pal_exit"
    } else if (sname == "sched_yield") {
        "rt_pal_sched_yield"
    } else if (sname == "gettid") {
        "rt_pal_tid"
    } else if (sname == "getrandom") {
        "rt_pal_sys_getrandom"
    } else if (sname == "clock_gettime") {
        "rt_pal_sys_clock_gettime"
    } else if (sname == "nanosleep") {
        "rt_pal_sys_nanosleep"
    } else if (sname == "futex") {
        "rt_pal_sys_futex"
    } else if (sname == "fcntl") {
        "rt_pal_sys_fcntl"
    } else if (sname == "socket") {
        "rt_pal_socket"
    } else if (sname == "bind") {
        "rt_pal_bind"
    } else if (sname == "listen") {
        "rt_pal_listen"
    } else if (sname == "accept4") {
        "rt_pal_sys_accept4"
    } else if (sname == "connect") {
        "rt_pal_connect"
    } else if (sname == "sendto") {
        "rt_pal_sendto"
    } else if (sname == "recvfrom") {
        "rt_pal_recvfrom"
    } else if (sname == "setsockopt") {
        "rt_pal_setsockopt"
    } else if (sname == "shutdown") {
        "rt_pal_shutdown"
    } else if (sname == "ppoll") {
        "rt_pal_sys_ppoll"
    } else if (sname == "pipe2") {
        "rt_pal_sys_pipe2"
    } else if (sname == "mkdirat") {
        "rt_pal_sys_mkdirat"
    } else if (sname == "unlinkat") {
        "rt_pal_sys_unlinkat"
    } else if (sname == "renameat") {
        "rt_pal_sys_renameat"
    } else if (sname == "readlinkat") {
        "rt_pal_sys_readlinkat"
    } else if (sname == "getcwd") {
        "rt_pal_getcwd"
    } else if (sname == "fchmod") {
        "rt_pal_sys_fchmod"
    } else if (sname == "fchmodat") {
        "rt_pal_sys_fchmodat"
    } else if (sname == "wait4") {
        "rt_pal_sys_wait4"
    } else if (sname == "kill") {
        "rt_pal_sys_kill"
    } else if (sname == "dup3") {
        "rt_pal_sys_dup3"
    } else if (sname == "ioctl") {
        "rt_pal_sys_ioctl"
    } else if (sname == "rt_sigaction") {
        "rt_pal_sys_sigaction"
    } else if (sname == "prlimit64") {
        "rt_pal_sys_prlimit64"
    } else if (sname == "getrlimit") {
        "rt_pal_sys_getrlimit"
    } else if (sname == "prctl") {
        "rt_pal_sys_enosys5"
    } else if (sname == "seccomp") {
        "rt_pal_sys_enosys3"
    } else if (sname == "close_range") {
        "rt_pal_sys_enosys3"
    } else if (sname == "clone") {
        "rt_pal_sys_enosys5"
    } else if (sname == "execve") {
        "rt_pal_sys_enosys3"
    } else if (sname == "statx") {
        "rt_pal_sys_statx"
    } else if (sname == "newfstatat") {
        "rt_pal_sys_fstatat"
    } else if (sname == "getdents64") {
        "rt_pal_sys_enosys3"
    } else {
        "rt_pal_sys_enosys0"
    }
}

/// Compatibility alias mapping a Linux syscall name to its PAL bridge routine on Apple or Windows targets.
pub fn xa_air_rt_apple_sys_pal_name(sname: Val) -> Val {
    xa_air_rt_sys_pal_name(sname)
}

/// Searches (impl ...) arms for the exact key string and returns its body list or nil.
pub fn xa_air_rt_find_impl_arm(arms: Val, key: Val) -> Val {
    if arms.is_none() {
        None
    } else {
        let a = head(arms);
        let k = (if pairp(a) { xa_air_rt_kw_str(head(a)) } else { None });
        if (k == key) {
            tail(a)
        } else {
            xa_air_rt_find_impl_arm(tail(arms), key)
        }
    }
}

/// Walks an ordered target-chain list, returning the first matching (impl ...) arm body or nil.
pub fn xa_air_rt_pick_impl_chain(arms: Val, chain: Val) -> Val {
    if chain.is_none() {
        None
    } else {
        let hit = xa_air_rt_find_impl_arm(arms, head(chain));
        if (!hit.is_none()) {
            hit
        } else {
            xa_air_rt_pick_impl_chain(arms, tail(chain))
        }
    }
}

/// Selects the highest-priority matching target arm from an (impl ...) form using the target's impl-chain.
pub fn xa_air_rt_pick_impl(arms: Val, target: Val) -> Val {
    xa_air_rt_pick_impl_chain(arms, xa_air_rt_target_chain(target))
}

/// Snapshots the current SSA operand for each listed slot ID to form branch/jump block arguments.
pub fn xa_air_rt_sids_ops(sids: Val, svals: Val, acc: Val) -> Val {
    if sids.is_none() {
        reverse(acc)
    } else {
        let sid = head(sids);
        let h = xa_sb_get(sid, svals);
        xa_air_rt_sids_ops(tail(sids), svals, cons((if h.is_none() { vec![sym("imm-i"), 0] } else { tail(h) }), acc))
    }
}

/// Finds active slot IDs whose SSA operands differ between two branches and therefore need join parameters.
pub fn xa_air_rt_diff_sids_loop(sids: Val, v1: Val, v2: Val, acc: Val) -> Val {
    if sids.is_none() {
        reverse(acc)
    } else {
        let sid = head(sids);
        let h1 = xa_sb_get(sid, v1);
        let h2 = xa_sb_get(sid, v2);
        let o1 = (if h1.is_none() { None } else { tail(h1) });
        let o2 = (if h2.is_none() { None } else { tail(h2) });
        xa_air_rt_diff_sids_loop(tail(sids), v1, v2, (if (o1 == o2) { acc } else { cons(sid, acc) }))
    }
}

/// Creates fresh SSA block parameters for mutated slots and returns the updated slot-to-operand map.
pub fn xa_air_rt_mk_blk_params(sids: Val, pfx: Val, stys: Val, st: Val, params_acc: Val, vals_map: Val) -> Val {
    if sids.is_none() {
        vec![reverse(params_acc), vals_map, st]
    } else {
        let sid = head(sids);
        let ty = tail(xa_sb_get(sid, stys));
        let vr = xa_air_rt_fresh_val(pfx, st);
        let vn = head(vr);
        let st1 = tail(vr);
        xa_air_rt_mk_blk_params(tail(sids), pfx, stys, st1, cons(vec![vn, ty, None], params_acc), xa_sb_put(sid, vec![sym("var"), vn], vals_map))
    }
}

/// Backpatches a branch's placeholder "__pending__" jump terminator once the join block and phi args are known.
pub fn xa_air_rt_patch_last_jump(fblks: Val, target_bid: Val, jblk_name: Val, args: Val) -> Val {
    xa_air_rt_patch_fblks_loop(fblks, target_bid, jblk_name, args, None)
}

/// Searches closed blocks for a specific predecessor block and replaces its terminator with a finalized jump.
pub fn xa_air_rt_patch_fblks_loop(fblks: Val, target_bname: Val, jblk_name: Val, args: Val, acc: Val) -> Val {
    if fblks.is_none() {
        reverse(acc)
    } else {
        let fb = head(fblks);
        if (nth(0, fb) == target_bname) {
            let nfb = vec![
                nth(0, fb),
                nth(1, fb),
                nth(2, fb),
                xa_air_mk_term("jump", vec![vec![sym("blk-ref"), jblk_name, args]], None, None),
                nth(4, fb)
            ];
            xa_rev_prepend(acc, cons(nfb, tail(fblks)))
        } else {
            xa_air_rt_patch_fblks_loop(tail(fblks), target_bname, jblk_name, args, cons(fb, acc))
        }
    }
}

/// Closes the current open block with an unconditional jump carrying block arguments.
pub fn xa_air_rt_close_with_jump(bname: Val, args: Val, st: Val) -> Val {
    xa_air_rt_close_blk(xa_air_mk_term("jump", vec![vec![sym("blk-ref"), bname, args]], None, None), st)
}

/// Distinguishes integer literals from f64 constants during condition and memory-address folding.
pub fn xa_air_rt_int_lit_p(x: Val) -> Val {
    (numberp(x) && (!f64p(x)))
}

/// Detects statically true integer `==`/`!=` literal comparisons so `while` and `step-cond` can elide dead tests.
pub fn xa_air_rt_const_true_p(form: Val) -> Val {
    if (pairp(form) &&
        al_truthy(&(xa_air_proper_list_p(form))) &&
        (xa_list_len(form) == 3) &&
        al_truthy(&(xa_air_rt_int_lit_p(nth(1, form)))) &&
        al_truthy(&(xa_air_rt_int_lit_p(nth(2, form))))) {
        let hd = xa_air_rt_kw_str(head(form));
        (
            ((hd == "==") && (nth(1, form) == nth(2, form))) ||
            ((hd == "!=") && (!(nth(1, form) == nth(2, form))))
        )
    } else {
        None
    }
}

/// Recognizes expressions guaranteed to yield an AIR `b1` value for direct short-circuit branching and `select`-to-`zext` lowering.
pub fn xa_air_rt_b1_expr_p(form: Val) -> Val {
    if (!(pairp(form) && al_truthy(&(xa_air_proper_list_p(form))))) {
        None
    } else {
        let hd = xa_air_rt_kw_str(head(form));
        if (!xa_air_rt_cmp_op(hd).is_none()) {
            true
        } else if (!xa_air_rt_fcmp_op(hd).is_none()) {
            true
        } else if (hd == "not") {
            true
        } else if ((hd == "and") || (hd == "or")) {
            if tail(form).is_none() {
                true
            } else {
                xa_air_rt_b1_expr_p(nth(1, form))
            }
        } else {
            None
        }
    }
}

/// Scans a loop body worklist (skipping nested `while`s and picking the active `impl` branch) to detect
/// whether any `break` exits the enclosing loop.
pub fn xa_air_rt_scan_break_loop(wl: Val, target: Val) -> Val {
    if wl.is_none() {
        None
    } else {
        let f = head(wl);
        let rest = tail(wl);
        if (!(pairp(f) && al_truthy(&(xa_air_proper_list_p(f))))) {
            xa_air_rt_scan_break_loop(rest, target)
        } else {
            let hd = xa_air_rt_kw_str(head(f));
            if (hd == "break") {
                true
            } else if (hd == "while") {
                xa_air_rt_scan_break_loop(rest, target)
            } else if (hd == "progn") {
                xa_air_rt_scan_break_loop(xa_append_fast(tail(f), rest), target)
            } else if ((hd == "let") || (hd == "let*")) {
                xa_air_rt_scan_break_loop(xa_append_fast(tail(tail(f)), rest), target)
            } else if (hd == "let-mv") {
                xa_air_rt_scan_break_loop(xa_append_fast(tail(tail(tail(f))), rest), target)
            } else if (hd == "if") {
                let wl1 = (if (xa_list_len(f) >= 4) { cons(nth(3, f), rest) } else { rest });
                xa_air_rt_scan_break_loop(cons(nth(2, f), wl1), target)
            } else if ((hd == "when") || (hd == "unless")) {
                xa_air_rt_scan_break_loop(xa_append_fast(tail(tail(f)), rest), target)
            } else if (hd == "impl") {
                let br = xa_air_rt_pick_impl(tail(f), target);
                if br.is_none() {
                    xa_air_rt_scan_break_loop(rest, target)
                } else {
                    xa_air_rt_scan_break_loop(xa_append_fast(br, rest), target)
                }
            } else {
                xa_air_rt_scan_break_loop(rest, target)
            }
        }
    }
}

/// Guards folded memory displacements within +/-1 MiB so combined offsets stay safely within native addressing-mode limits.
pub fn xa_air_rt_disp_ok_p(d: Val) -> Val {
    ((d >= -1048576) && (d <= 1048576))
}

/// Peels constant integer offsets out of nested `+`/`-` chains into a `(residual . disp)` pair whenever
/// the accumulated displacement stays in range.
pub fn xa_air_rt_peel_i64_const(expr: Val, acc: Val) -> Val {
    if (pairp(expr) && al_truthy(&(xa_air_proper_list_p(expr))) && (xa_list_len(expr) == 3)) {
        let hd = xa_air_rt_kw_str(head(expr));
        let a = nth(1, expr);
        let b = nth(2, expr);
        if ((hd == "+") &&
            al_truthy(&(xa_air_rt_int_lit_p(b))) &&
            al_truthy(&(xa_air_rt_disp_ok_p((acc + b))))) {
            xa_air_rt_peel_i64_const(a, (acc + b))
        } else if ((hd == "+") &&
            al_truthy(&(xa_air_rt_int_lit_p(a))) &&
            al_truthy(&(xa_air_rt_disp_ok_p((acc + a))))) {
            xa_air_rt_peel_i64_const(b, (acc + a))
        } else if ((hd == "-") &&
            al_truthy(&(xa_air_rt_int_lit_p(b))) &&
            al_truthy(&(xa_air_rt_disp_ok_p((acc - b))))) {
            xa_air_rt_peel_i64_const(a, (acc - b))
        } else {
            cons(expr, acc)
        }
    } else {
        cons(expr, acc)
    }
}

/// Extracts a constant byte displacement from `i64->ptr` (canceling `val->i64` round-trips) or constant `ptr+`
/// bases, returning `(base . disp)`.
pub fn xa_air_rt_peel_base(base_form: Val) -> Val {
    if (pairp(base_form) && al_truthy(&(xa_air_proper_list_p(base_form)))) {
        let hd = xa_air_rt_kw_str(head(base_form));
        let n = xa_list_len(base_form);
        if ((hd == "i64->ptr") && (n == 2)) {
            let pr = xa_air_rt_peel_i64_const(nth(1, base_form), 0);
            let e0 = head(pr);
            let k0 = tail(pr);
            if (pairp(e0) &&
                al_truthy(&(xa_air_proper_list_p(e0))) &&
                (xa_list_len(e0) == 2) &&
                (xa_air_rt_kw_str(head(e0)) == "val->i64")) {
                cons(nth(1, e0), k0)
            } else if (k0 == 0) {
                cons(base_form, 0)
            } else {
                cons(vec![sym("i64->ptr"), e0], k0)
            }
        } else if ((hd == "ptr+") &&
            (n == 3) &&
            al_truthy(&(xa_air_rt_int_lit_p(nth(2, base_form)))) &&
            al_truthy(&(xa_air_rt_disp_ok_p(nth(2, base_form))))) {
            cons(nth(1, base_form), nth(2, base_form))
        } else {
            cons(base_form, 0)
        }
    } else {
        cons(base_form, 0)
    }
}

/// Matches scaled-index expressions (`*` by scale, or `shl` by 2/3 for scale 4/8) and returns the unscaled
/// index expression or `nil` for SIB folding.
pub fn xa_air_rt_match_scaled(expr: Val, scale: Val) -> Val {
    if (pairp(expr) && al_truthy(&(xa_air_proper_list_p(expr))) && (xa_list_len(expr) == 3)) {
        let hd = xa_air_rt_kw_str(head(expr));
        let a = nth(1, expr);
        let b = nth(2, expr);
        if ((hd == "*") && al_truthy(&(xa_air_rt_int_lit_p(b))) && (b == scale)) {
            a
        } else if ((hd == "*") && al_truthy(&(xa_air_rt_int_lit_p(a))) && (a == scale)) {
            b
        } else if ((hd == "shl") && (scale == 8) && al_truthy(&(xa_air_rt_int_lit_p(b))) && (b == 3)) {
            a
        } else if ((hd == "shl") && (scale == 4) && al_truthy(&(xa_air_rt_int_lit_p(b))) && (b == 2)) {
            a
        } else {
            None
        }
    } else {
        None
    }
}

/// Maps an AIR memory element type to its native SIB index scale (8, 4, 1) or 0 when indexed addressing is unsupported.
pub fn xa_air_rt_native_sib_scale(mty: Val) -> Val {
    if ((mty == "i64") || (mty == "val") || (mty == "ptr")) {
        8
    } else if (mty == "i32") {
        4
    } else if (mty == "i8") {
        1
    } else {
        0
    }
}

/// Returns either (list 'load base-form off-form) or (list 'loadx base-form idx-form scale disp)
pub fn xa_air_rt_fold_mem(mty: Val, base_form: Val, off_form: Val) -> Val {
    let bp = xa_air_rt_peel_base(base_form);
    let b0 = head(bp);
    let k0 = tail(bp);
    let op = xa_air_rt_peel_i64_const(off_form, 0);
    let o0 = head(op);
    let k1 = tail(op);
    let tot = (k0 + k1);
    let sc = xa_air_rt_native_sib_scale(mty);
    if (al_truthy(&(xa_air_rt_int_lit_p(o0))) && al_truthy(&(xa_air_rt_disp_ok_p((o0 + tot))))) {
        let cdisp = (o0 + tot);
        if ((sc > 0) &&
            pairp(b0) &&
            al_truthy(&(xa_air_proper_list_p(b0))) &&
            (xa_list_len(b0) == 2) &&
            (xa_air_rt_kw_str(head(b0)) == "i64->ptr") &&
            pairp(nth(1, b0)) &&
            al_truthy(&(xa_air_proper_list_p(nth(1, b0)))) &&
            (xa_list_len(nth(1, b0)) == 3) &&
            (xa_air_rt_kw_str(head(nth(1, b0))) == "+")) {
            let a1 = nth(1, nth(1, b0));
            let a2 = nth(2, nth(1, b0));
            let idx2 = (if (sc == 1) { a2 } else { xa_air_rt_match_scaled(a2, sc) });
            let idx1 = (if (!idx2.is_none()) { None } else { (if (sc == 1) { None } else { xa_air_rt_match_scaled(a1, sc) }) });
            if (!idx2.is_none()) {
                let bp2 = xa_air_rt_peel_base(vec![sym("i64->ptr"), a1]);
                if al_truthy(&(xa_air_rt_disp_ok_p((cdisp + tail(bp2))))) {
                    vec![sym("loadx"), head(bp2), idx2, sc, (cdisp + tail(bp2))]
                } else {
                    vec![sym("load"), b0, cdisp]
                }
            } else if ((!idx1.is_none()) && symbolp(a2)) {
                let bp2 = xa_air_rt_peel_base(vec![sym("i64->ptr"), a2]);
                if al_truthy(&(xa_air_rt_disp_ok_p((cdisp + tail(bp2))))) {
                    vec![sym("loadx"), head(bp2), idx1, sc, (cdisp + tail(bp2))]
                } else {
                    vec![sym("load"), b0, cdisp]
                }
            } else {
                vec![sym("load"), b0, cdisp]
            }
        } else {
            vec![sym("load"), b0, cdisp]
        }
    } else if ((sc > 1) && al_truthy(&(xa_air_rt_disp_ok_p(tot)))) {
        let idx = xa_air_rt_match_scaled(o0, sc);
        if (!idx.is_none()) {
            vec![sym("loadx"), b0, idx, sc, tot]
        } else if (k0 == 0) {
            vec![sym("load"), b0, off_form]
        } else {
            vec![sym("load"), b0, vec![sym("+"), off_form, k0]]
        }
    } else if ((sc == 1) && al_truthy(&(xa_air_rt_disp_ok_p(tot)))) {
        vec![sym("loadx"), b0, o0, 1, tot]
    } else {
        if (k0 == 0) {
            vec![sym("load"), b0, off_form]
        } else {
            vec![sym("load"), base_form, off_form]
        }
    }
}

/// Lowers boolean conditions directly into CFG branches (inverting `not`, short-circuiting `b1` `and`/`or`,
/// and eliding constant-true tests) before falling back to value evaluation.
pub fn xa_air_rt_step_cond(cond_e: Val, tb: Val, targs: Val, fb: Val, fargs: Val, kstk: Val, st: Val) -> Val {
    if al_truthy(&(xa_air_rt_const_true_p(cond_e))) {
        xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_with_jump(tb, targs, st))
    } else if (pairp(cond_e) && al_truthy(&(xa_air_proper_list_p(cond_e)))) {
        let hd = xa_air_rt_kw_str(head(cond_e));
        let n = xa_list_len(cond_e);
        if ((hd == "not") && (n == 2)) {
            xa_air_rt_step_cond(nth(1, cond_e), fb, fargs, tb, targs, kstk, st)
        } else if ((hd == "and") && (n == 1)) {
            xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_with_jump(tb, targs, st))
        } else if ((hd == "and") && (n == 2)) {
            xa_air_rt_step_cond(nth(1, cond_e), tb, targs, fb, fargs, kstk, st)
        } else if ((hd == "and") && (n >= 3) && al_truthy(&(xa_air_rt_b1_expr_p(nth(1, cond_e))))) {
            let brm = xa_air_rt_fresh_blk("ca_", st);
            let mid = head(brm);
            let rest_e = (if (n == 3) { nth(2, cond_e) } else { cons(sym("and"), tail(tail(cond_e))) });
            xa_air_rt_step_cond(nth(1, cond_e), mid, None, fb, fargs, cons(vec![sym("k-cond-next"), mid, rest_e, tb, targs, fb, fargs], kstk), tail(brm))
        } else if ((hd == "or") && (n == 1)) {
            xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_with_jump(fb, fargs, st))
        } else if ((hd == "or") && (n == 2)) {
            xa_air_rt_step_cond(nth(1, cond_e), tb, targs, fb, fargs, kstk, st)
        } else if ((hd == "or") && (n >= 3) && al_truthy(&(xa_air_rt_b1_expr_p(nth(1, cond_e))))) {
            let brm = xa_air_rt_fresh_blk("co_", st);
            let mid = head(brm);
            let rest_e = (if (n == 3) { nth(2, cond_e) } else { cons(sym("or"), tail(tail(cond_e))) });
            xa_air_rt_step_cond(nth(1, cond_e), tb, targs, mid, None, cons(vec![sym("k-cond-next"), mid, rest_e, tb, targs, fb, fargs], kstk), tail(brm))
        } else {
            xa_air_rt_step(vec![sym("expr"), cond_e], cons(vec![sym("k-br-cond"), tb, targs, fb, fargs], kstk), st)
        }
    } else {
        xa_air_rt_step(vec![sym("expr"), cond_e], cons(vec![sym("k-br-cond"), tb, targs, fb, fargs], kstk), st)
    }
}

/// Resolves a thread-context (TC) slot's AIR type ("val" for GC-traced slots, "i64" for raw slots).
pub fn xa_air_rt_tc_slot_ty(sname: Val) -> Val {
    let info = xa_air_tc_slot_info(sname);
    if info.is_none() {
        panic!("{}", concat("xa-air-rt: unknown TC slot ", sname));
    } else if al_truthy(&(nth(1, info))) {
        "val"
    } else {
        "i64"
    }
}

/// Looks up a lexical variable's current SSA operand and AIR type, erroring if unbound.
pub fn xa_air_rt_eval_var(nm: Val, st: Val) -> Val {
    let key = (if stringp(nm) { nm } else { format_sexp(nm) });
    let h = xa_sb_get(key, xa_air_rt_st_env(st));
    let sid = (if h.is_none() { None } else { tail(h) });
    if sid.is_none() {
        panic!("{}", concat("xa-air-rt: unbound variable ", key));
    } else {
        let vop = tail(xa_sb_get(sid, xa_air_rt_st_svals(st)));
        let ty = tail(xa_sb_get(sid, xa_air_rt_st_stys(st)));
        cons(vop, ty)
    }
}

/// Parses (let-mv ((name ty) ...) ...) multi-value result bindings into (name . ty) pairs.
pub fn xa_air_rt_parse_mv_bindings(bs: Val, acc: Val) -> Val {
    if bs.is_none() {
        reverse(acc)
    } else {
        let b = head(bs);
        if (!(pairp(b) && (xa_list_len(b) == 2))) {
            panic!("{}", "xa-air-rt: let-mv binding must be (name ty)");
        } else {
            let nm = xa_air_ident_str(nth(0, b));
            let ty = xa_air_rt_parse_ty(nth(1, b));
            if (!stringp(nm)) {
                panic!("{}", "xa-air-rt: let-mv binding name must be identifier");
            } else {
                xa_air_rt_parse_mv_bindings(tail(bs), cons(cons(nm, ty), acc))
            }
        }
    }
}

/// Allocates fresh SSA destination names for a multi-value instruction (ovf arithmetic, CAS, multi-ret call).
pub fn xa_air_rt_fresh_mv_dsts(bs: Val, pfx: Val, st: Val, dsts_rev: Val, vars_rev: Val) -> Val {
    if bs.is_none() {
        vec![reverse(dsts_rev), reverse(vars_rev), st]
    } else {
        let b = head(bs);
        let nm = head(b);
        let ty = tail(b);
        let vr = xa_air_rt_fresh_val(pfx, st);
        let vn = head(vr);
        xa_air_rt_fresh_mv_dsts(tail(bs), pfx, tail(vr), cons(vec![vn, ty], dsts_rev), cons(vec![nm, ty, vec![sym("var"), vn]], vars_rev))
    }
}

/// Emits the AIR-L instruction for a unary Alien-S v2 operator (casts, bitops, float converts, boolean not).
pub fn xa_air_rt_apply_unop(hd: Val, pair_op: Val, st: Val) -> Val {
    let op = head(pair_op);
    if (hd == "val->i64") {
        xa_air_rt_emit1("vb_", "i64", "l.val.bits", vec![op], st)
    } else if (hd == "i64->val") {
        xa_air_rt_emit1("iv_", "val", "l.val.from.i64", vec![op], st)
    } else if (hd == "ptr->i64") {
        xa_air_rt_emit1("pi_", "i64", "l.ptr.to.i64", vec![op], st)
    } else if (hd == "i64->ptr") {
        xa_air_rt_emit1("ip_", "ptr", "l.i64.to.ptr", vec![op], st)
    } else if (hd == "fix-word") {
        xa_air_rt_emit1("fx_", "val", "l.fix.word", vec![op], st)
    } else if (hd == "neg") {
        xa_air_rt_emit1("ng_", "i64", "l.neg", vec![op], st)
    } else if (hd == "fsqrt") {
        xa_air_rt_emit1("sq_", "f64", "l.fsqrt", vec![op], st)
    } else if (hd == "i64->f64") {
        xa_air_rt_emit1("cf_", "f64", "l.cvt.f64.i64", vec![op], st)
    } else if (hd == "f64->i64") {
        xa_air_rt_emit1("ci_", "i64", "l.cvt.i64.f64", vec![op], st)
    } else if (hd == "f32->f64") {
        xa_air_rt_emit1("cf_", "f64", "l.cvt.f64.f32", vec![op], st)
    } else if (hd == "f64->f32") {
        xa_air_rt_emit1("cf_", "f32", "l.cvt.f32.f64", vec![op], st)
    } else if (hd == "popcnt") {
        xa_air_rt_emit1("pc_", "i64", "l.popcnt", vec![op], st)
    } else if (hd == "clz") {
        xa_air_rt_emit1("lz_", "i64", "l.clz", vec![op], st)
    } else if (hd == "ctz") {
        xa_air_rt_emit1("tz_", "i64", "l.ctz", vec![op], st)
    } else if (hd == "bswap32") {
        xa_air_rt_emit1("bs_", "i32", "l.bswap", vec![op], st)
    } else if (hd == "bswap64") {
        xa_air_rt_emit1("bs_", "i64", "l.bswap", vec![op], st)
    } else if (hd == "not") {
        let r1 = xa_air_rt_emit1("nz_", "i64", "l.zext", vec![vec![sym("imm-type"), "i64"], op], st);
        xa_air_rt_emit1("nt_", "b1", "l.eq", vec![head(head(r1)), vec![sym("imm-i"), 0]], tail(r1))
    } else {
        panic!("{}", concat("xa-air-rt: unknown unary op ", hd));
    }
}

/// Emits `opc a b` (true means out of bounds) in the open block and closes it with a branch to err-ref
/// or a fresh continuation block; returns (continuation-block . st) with the continuation still unopened.
pub fn xa_air_rt_s_guard(opc: Val, a: Val, b: Val, err_ref: Val, st: Val) -> Val {
    let c = xa_air_rt_emit1("ck_", "b1", opc, vec![a, b], st);
    let nx = xa_air_rt_fresh_blk("sck_", tail(c));
    let br = xa_air_mk_term("br", vec![head(head(c)), err_ref, vec![sym("blk-ref"), head(nx), None]], None, None);
    cons(head(nx), xa_air_rt_close_blk(br, tail(nx)))
}

/// Emits guard specs in order: `(opc a b)` traps when true (b may be 'tmp), `("sub8" x)` sets tmp = x - 8.
/// Returns (pending-block . st): pending, when non-nil, is the closed predecessor's unopened continuation.
pub fn xa_air_rt_s_guards_loop(specs: Val, tmp: Val, err_ref: Val, nxt: Val, st: Val) -> Val {
    if specs.is_none() {
        cons(nxt, st)
    } else {
        let st1 = (if nxt.is_none() { st } else { xa_air_rt_open_blk(nxt, None, None, st) });
        let sp = head(specs);
        if (head(sp) == "sub8") {
            let r = xa_air_rt_emit1("lm_", "i64", "l.sub", vec![nth(1, sp), vec![sym("imm-i"), 8]], st1);
            xa_air_rt_s_guards_loop(tail(specs), head(head(r)), err_ref, None, tail(r))
        } else {
            let g = xa_air_rt_s_guard(head(sp), nth(1, sp), (if al_eq(nth(2, sp), sym("tmp")) { tmp } else { nth(2, sp) }), err_ref, st1);
            xa_air_rt_s_guards_loop(tail(specs), tmp, err_ref, head(g), tail(g))
        }
    }
}

/// Emits typed Alien-S bounds guards (ending in a guard), one shared cold `trap bounds` block, and
/// opens the in-bounds continuation block.
pub fn xa_air_rt_s_guarded(specs: Val, st: Val) -> Val {
    let chk = (if specs.is_none() { panic!("{}", "xa-air-rt: checked access without guards") } else { true });
    let err = xa_air_rt_fresh_blk("soob_", st);
    let r = xa_air_rt_s_guards_loop(specs, None, vec![sym("blk-ref"), head(err), None], None, tail(err));
    let __th_1 = xa_air_rt_open_blk(head(err), None, vec!["cold"], tail(r));
    let __th_2 = xa_air_rt_close_blk(xa_air_mk_term("trap", vec![vec![sym("imm-sym"), "bounds"]], None, None), __th_1);
    xa_air_rt_open_blk(head(r), None, None, __th_2)
}

/// Guard specs for a w-byte (1 or 8) access at idx under check mode "both", "neg" (only idx >= 0 unproven),
/// "end" (only idx + w <= len unproven) or "none" (index proven; put! keeps its value guard); other modes are
/// rejected. Signed compares fail closed on negative lengths: idx >= len traps for w = 1; for w = 8, len < 8
/// traps and then idx u> len - 8 rejects both negative and too-large idx.
pub fn xa_air_rt_s_idx_specs(mode: Val, len_2: Val, idx: Val, w: Val) -> Val {
    let neg = vec!["l.lt", idx, vec![sym("imm-i"), 0]];
    let has_end = ((mode == "both") || (mode == "end"));
    if (!(al_truthy(&(has_end)) || (mode == "neg") || (mode == "none"))) {
        panic!("{}", concat("xa-air-rt: unknown typed Alien-S check mode ", mode.to_string()));
    } else if ((w == 8) && al_truthy(&(has_end))) {
        vec![
            vec!["l.lt", len_2, vec![sym("imm-i"), 8]],
            vec!["sub8", len_2],
            vec!["l.ugt", idx, sym("tmp")]
        ]
    } else if (mode == "none") {
        None
    } else if (w == 8) {
        vec![neg]
    } else if (mode == "both") {
        vec![neg, vec!["l.ge", idx, len_2]]
    } else if (mode == "end") {
        vec![vec!["l.ge", idx, len_2]]
    } else {
        vec![neg]
    }
}

/// Checked byte read for typed Alien-S `at`: emits the index guards mode requires, then zero-extends the byte.
pub fn xa_air_rt_s_byte_at(mode: Val, ptr: Val, len_2: Val, idx: Val, st: Val) -> Val {
    let st1 = xa_air_rt_s_guarded(xa_air_rt_s_idx_specs(mode, len_2, idx, 1), st);
    let byte = xa_air_rt_emit1("ld_", "i8", "l.load", vec![vec![sym("imm-type"), "i8"], ptr, idx], st1);
    xa_air_rt_emit1("cv_", "i64", "l.zext", vec![vec![sym("imm-type"), "i64"], head(head(byte))], tail(byte))
}

/// Checked little-endian 8-byte read for typed Alien-S `load-u64` (unaligned; both targets are little-endian).
pub fn xa_air_rt_s_load_u64(mode: Val, ptr: Val, len_2: Val, idx: Val, st: Val) -> Val {
    let st1 = xa_air_rt_s_guarded(xa_air_rt_s_idx_specs(mode, len_2, idx, 8), st);
    xa_air_rt_emit1("ld_", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], ptr, idx], st1)
}

/// Checked byte store for typed Alien-S `put!`: the index guards mode requires, then a value guard
/// (unsigned val > 255) before truncating and storing i8.
pub fn xa_air_rt_s_byte_put(mode: Val, ptr: Val, len_2: Val, idx: Val, val: Val, st: Val) -> Val {
    let specs = xa_append_fast(
        xa_air_rt_s_idx_specs(mode, len_2, idx, 1),
        vec![vec!["l.ugt", val, vec![sym("imm-i"), 255]]]
    );
    let st1 = xa_air_rt_s_guarded(specs, st);
    let bval = xa_air_rt_emit1("cv_", "i8", "l.trunc", vec![vec![sym("imm-type"), "i8"], val], st1);
    xa_air_rt_emit0("l.store", vec![vec![sym("imm-type"), "i8"], ptr, idx, head(head(bval))], tail(bval))
}

/// Emits the AIR instruction for a value-producing Alien-S v2 form once all argument expressions are lowered.
pub fn xa_air_rt_finish_expr_call(kind: Val, extra: Val, vals: Val, st: Val) -> Val {
    if (kind == sym("unop")) {
        xa_air_rt_apply_unop(extra, nth(0, vals), st)
    } else if (kind == sym("ty-unop")) {
        let op = head(nth(0, vals));
        let dty = extra;
        let air_op = head(extra);
        let mty = tail(extra);
        xa_air_rt_emit1("cv_", mty, air_op, vec![vec![sym("imm-type"), mty], op], st)
    } else if (kind == sym("binop")) {
        let a = head(nth(0, vals));
        let b = head(nth(1, vals));
        xa_air_rt_emit1("op_", nth(1, extra), nth(0, extra), vec![a, b], st)
    } else if (kind == sym("fcmp")) {
        xa_air_rt_emit1("fc_", "b1", "l.fcmp", vec![vec![sym("imm-sym"), extra], head(nth(0, vals)), head(nth(1, vals))], st)
    } else if (kind == sym("rotr32")) {
        let rty = (if (tail(nth(0, vals)) == "i32") { "i32" } else { "i64" });
        xa_air_rt_emit1("rr_", rty, "l.rotr32", vec![head(nth(0, vals)), head(nth(1, vals))], st)
    } else if (kind == sym("alloca")) {
        xa_air_rt_emit1("al_", "ptr", "l.alloca", vec![head(nth(0, vals))], st)
    } else if (kind == sym("ptr+")) {
        xa_air_rt_emit1("pa_", "ptr", "l.ptr.add", vec![head(nth(0, vals)), head(nth(1, vals))], st)
    } else if (kind == sym("select")) {
        xa_air_rt_emit1("sl_", tail(nth(1, vals)), "l.select", vec![head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], st)
    } else if (kind == sym("fma")) {
        xa_air_rt_emit1("fm_", extra, "l.fma", vec![head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], st)
    } else if (kind == sym("s-byte-at")) {
        xa_air_rt_s_byte_at(extra, head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals)), st)
    } else if (kind == sym("s-load-u64")) {
        xa_air_rt_s_load_u64(extra, head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals)), st)
    } else if (kind == sym("load")) {
        xa_air_rt_emit1("ld_", extra, "l.load", vec![vec![sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals))], st)
    } else if (kind == sym("load-acq")) {
        xa_air_rt_emit1_attrs("la_", extra, "l.load.acq", vec![vec![sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals))], vec![vec!["ord", "acq"]], st)
    } else if (kind == sym("load-vol")) {
        xa_air_rt_emit1("lv_", extra, "l.load.vol", vec![vec![sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals))], st)
    } else if (kind == sym("xadd")) {
        xa_air_rt_emit1_attrs("xa_", extra, "l.xadd", vec![vec![sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], vec![vec!["ord", "sc"]], st)
    } else if (kind == sym("xchg")) {
        xa_air_rt_emit1_attrs("xx_", extra, "l.xchg", vec![vec![sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], vec![vec!["ord", "sc"]], st)
    } else if (kind == sym("loadx")) {
        let mty = nth(0, extra);
        let sc = nth(1, extra);
        let disp = nth(2, extra);
        xa_air_rt_emit1("lx_", mty, "l.loadx", vec![
            vec![sym("imm-type"), mty],
            head(nth(0, vals)),
            head(nth(1, vals)),
            vec![sym("imm-i"), sc],
            vec![sym("imm-i"), disp]
        ], st)
    } else if (kind == sym("call-expr")) {
        let fnm = extra;
        let h = xa_sb_get(fnm, xa_air_rt_st_sigs(st));
        let rets = (if h.is_none() { None } else { tail(h) });
        let rty = if pairp(rets) {
            head(rets)
        } else {
            panic!("{}", concat("xa-air-rt: void/unknown call in expr: ", fnm))
        };
        let ops = xa_air_rt_collect_ops(vals, None);
        xa_air_rt_emit1("cr_", rty, "call", cons(vec![sym("imm-sym"), fnm], ops), st)
    } else if (kind == sym("call-clo-expr")) {
        let ops = xa_air_rt_collect_ops(vals, None);
        xa_air_rt_emit1("cc_", "val", "call.clo", ops, st)
    } else if (kind == sym("call-rt-expr")) {
        let fnm = extra;
        let h = xa_sb_get(fnm, xa_air_rt_st_sigs(st));
        let rets = (if h.is_none() { vec!["val"] } else { tail(h) });
        let rty = (if pairp(rets) { head(rets) } else { "val" });
        let ops = xa_air_rt_collect_ops(vals, None);
        xa_air_rt_emit1("rt_", rty, "call.rt", cons(vec![sym("imm-sym"), fnm], ops), st)
    } else if (kind == sym("call-ext-expr")) {
        let csym = nth(0, extra);
        let nfixed = nth(1, extra);
        let rty = nth(2, extra);
        let ops = xa_air_rt_collect_ops(vals, None);
        xa_air_rt_emit1("cx_", rty, "call.ext", cons(vec![sym("imm-sym"), csym], cons(vec![sym("imm-i"), nfixed], ops)), st)
    } else if (kind == sym("call-ext-raw-expr")) {
        let csym = nth(0, extra);
        let nfixed = nth(1, extra);
        let rty = nth(2, extra);
        let ops = xa_air_rt_collect_ops(vals, None);
        xa_air_rt_emit1("cr_", rty, "call.ext.raw", cons(vec![sym("imm-sym"), csym], cons(vec![sym("imm-i"), nfixed], ops)), st)
    } else if (kind == sym("sys-expr")) {
        let ops = xa_air_rt_collect_ops(vals, None);
        if al_truthy(&(xa_air_rt_target_pal_sys_p(xa_air_rt_st_target(st)))) {
            xa_air_rt_emit1("sy_", "i64", "call", cons(vec![sym("imm-sym"), xa_air_rt_sys_pal_name(extra)], ops), st)
        } else {
            xa_air_rt_emit1("sy_", "i64", "l.sys", cons(vec![sym("imm-sym"), extra], ops), st)
        }
    } else if (kind == sym("vload")) {
        xa_air_rt_emit1("vl_", extra, "v.load", vec![vec![sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals))], st)
    } else if (kind == sym("vbin")) {
        xa_air_rt_emit1("vb_", tail(nth(0, vals)), extra, vec![head(nth(0, vals)), head(nth(1, vals))], st)
    } else if (kind == sym("vfma")) {
        xa_air_rt_emit1("vf_", tail(nth(2, vals)), "v.fma", vec![head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], st)
    } else if (kind == sym("vbcast")) {
        xa_air_rt_emit1("vc_", extra, "v.broadcast", vec![vec![sym("imm-type"), extra], head(nth(0, vals))], st)
    } else if (kind == sym("vmask")) {
        xa_air_rt_emit1("vm_", "i64", "v.movemask", vec![vec![sym("imm-type"), tail(nth(0, vals))], head(nth(0, vals))], st)
    } else if (kind == sym("vred")) {
        let vty = tail(nth(0, vals));
        if (!al_truthy(&(xa_air_v_vec_type_p(vty)))) {
            panic!("{}", "xa-air-rt: vred expects a (vec ELEM LANES) operand");
        } else if (al_truthy(&(xa_air_v_float_type_p(nth(1, vty)))) &&
            ((extra == "and") || (extra == "or") || (extra == "xor"))) {
            panic!("{}", "xa-air-rt: vred and/or/xor needs integer lanes");
        } else {
            xa_air_rt_emit1("vr_", nth(1, vty), "v.reduce", vec![vec![sym("imm-sym"), extra], vec![sym("imm-type"), vty], head(nth(0, vals))], st)
        }
    } else if (kind == sym("vwiden")) {
        xa_air_rt_emit1("vw_", extra, "v.widen", vec![vec![sym("imm-type"), extra], head(nth(0, vals))], st)
    } else if (kind == sym("vget")) {
        xa_air_rt_emit1("vg_", head(extra), "v.extract", vec![vec![sym("imm-type"), head(extra)], head(nth(0, vals)), vec![sym("imm-i"), tail(extra)]], st)
    } else {
        panic!("{}", "xa-air-rt: unknown expr call kind");
    }
}

/// Strips type tags from evaluated (operand . type) pairs to produce a flat AIR argument operand list.
pub fn xa_air_rt_collect_ops(vals: Val, acc: Val) -> Val {
    if vals.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_collect_ops(tail(vals), cons(head(head(vals)), acc))
    }
}

/// Emits the AIR instruction or block terminator for a statement form once all argument expressions are lowered.
pub fn xa_air_rt_finish_stmt_call(kind: Val, extra: Val, vals: Val, st: Val) -> Val {
    if (kind == sym("s-byte-put")) {
        xa_air_rt_s_byte_put(extra, head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals)), head(nth(3, vals)), st)
    } else if (kind == sym("store")) {
        xa_air_rt_emit0("l.store", vec![vec![sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], st)
    } else if (kind == sym("store-rel")) {
        xa_air_rt_emit0_attrs("l.store.rel", vec![vec![sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], vec![vec!["ord", "rel"]], st)
    } else if (kind == sym("xadd-void")) {
        tail(xa_air_rt_emit1_attrs("xa_", extra, "l.xadd", vec![vec![sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], vec![vec!["ord", "sc"]], st))
    } else if (kind == sym("xchg-void")) {
        tail(xa_air_rt_emit1_attrs("xx_", extra, "l.xchg", vec![vec![sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], vec![vec!["ord", "sc"]], st))
    } else if (kind == sym("storex")) {
        let mty = nth(0, extra);
        let sc = nth(1, extra);
        let disp = nth(2, extra);
        xa_air_rt_emit0("l.storex", vec![
            vec![sym("imm-type"), mty],
            head(nth(0, vals)),
            head(nth(1, vals)),
            vec![sym("imm-i"), sc],
            vec![sym("imm-i"), disp],
            head(nth(2, vals))
        ], st)
    } else if (kind == sym("tc-store")) {
        let sname = extra;
        let sty = xa_air_rt_tc_slot_ty(sname);
        let ops = xa_air_rt_collect_ops(vals, None);
        xa_air_rt_emit0("l.tc.store", cons(vec![sym("imm-type"), sty], cons(vec![sym("imm-sym"), sname], ops)), st)
    } else if (kind == sym("hp-set")) {
        xa_air_rt_emit0("l.hp.set", vec![head(nth(0, vals))], st)
    } else if (kind == sym("hl-set")) {
        xa_air_rt_emit0("l.hl.set", vec![head(nth(0, vals))], st)
    } else if (kind == sym("memcpy")) {
        xa_air_rt_emit0("l.memcpy", xa_air_rt_collect_ops(vals, None), st)
    } else if (kind == sym("memset")) {
        xa_air_rt_emit0("l.memset", xa_air_rt_collect_ops(vals, None), st)
    } else if (kind == sym("icache-flush")) {
        xa_air_rt_emit0("l.icache.flush", xa_air_rt_collect_ops(vals, None), st)
    } else if (kind == sym("let-mv")) {
        let bs = nth(0, extra);
        let aop = nth(1, extra);
        let mty = nth(2, extra);
        let attrs = nth(3, extra);
        let ops0 = xa_air_rt_collect_ops(vals, None);
        let ops = (if mty.is_none() { ops0 } else { cons(vec![sym("imm-type"), mty], ops0) });
        let mr = xa_air_rt_fresh_mv_dsts(bs, "mv_", st, None, None);
        let dsts = nth(0, mr);
        let vars = nth(1, mr);
        let st1 = xa_air_rt_push_inst(xa_air_mk_inst(dsts, aop, ops, None, None, attrs), nth(2, mr));
        xa_air_rt_bind_list_slots(vars, st1)
    } else if (kind == sym("let-mv-call")) {
        let bs = nth(0, extra);
        let fnm = nth(1, extra);
        let ops = cons(vec![sym("imm-sym"), fnm], xa_air_rt_collect_ops(vals, None));
        let mr = xa_air_rt_fresh_mv_dsts(bs, "mv_", st, None, None);
        let dsts = nth(0, mr);
        let vars = nth(1, mr);
        let st1 = xa_air_rt_push_inst(xa_air_mk_inst(dsts, "call", ops, None, None, None), nth(2, mr));
        xa_air_rt_bind_list_slots(vars, st1)
    } else if (kind == sym("let-mv-clo")) {
        let bs = nth(0, extra);
        let ops = xa_air_rt_collect_ops(vals, None);
        let mr = xa_air_rt_fresh_mv_dsts(bs, "mv_", st, None, None);
        let dsts = nth(0, mr);
        let vars = nth(1, mr);
        let st1 = xa_air_rt_push_inst(xa_air_mk_inst(dsts, "call.clo", ops, None, None, None), nth(2, mr));
        xa_air_rt_bind_list_slots(vars, st1)
    } else if (kind == sym("sys-void")) {
        let ops = xa_air_rt_collect_ops(vals, None);
        if al_truthy(&(xa_air_rt_target_pal_sys_p(xa_air_rt_st_target(st)))) {
            let pnm = xa_air_rt_sys_pal_name(extra);
            let h = xa_sb_get(pnm, xa_air_rt_st_sigs(st));
            let rets = (if h.is_none() { None } else { tail(h) });
            if pairp(rets) {
                tail(xa_air_rt_emit1("sv_", head(rets), "call", cons(vec![sym("imm-sym"), pnm], ops), st))
            } else {
                xa_air_rt_emit0("call", cons(vec![sym("imm-sym"), pnm], ops), st)
            }
        } else {
            tail(xa_air_rt_emit1("sv_", "i64", "l.sys", cons(vec![sym("imm-sym"), extra], ops), st))
        }
    } else if (kind == sym("call-ext-void")) {
        let csym = nth(0, extra);
        let nfixed = nth(1, extra);
        let ops = xa_air_rt_collect_ops(vals, None);
        xa_air_rt_emit0("call.ext", cons(vec![sym("imm-sym"), csym], cons(vec![sym("imm-i"), nfixed], ops)), st)
    } else if (kind == sym("call-ext-raw-void")) {
        let csym = nth(0, extra);
        let nfixed = nth(1, extra);
        let ops = xa_air_rt_collect_ops(vals, None);
        xa_air_rt_emit0("call.ext.raw", cons(vec![sym("imm-sym"), csym], cons(vec![sym("imm-i"), nfixed], ops)), st)
    } else if (kind == sym("call-void")) {
        let fnm = extra;
        let h = xa_sb_get(fnm, xa_air_rt_st_sigs(st));
        let rets = (if h.is_none() { None } else { tail(h) });
        let ops = xa_air_rt_collect_ops(vals, None);
        if al_truthy(&(xa_air_rt_nogc_ext_p(fnm))) {
            xa_air_rt_emit0_attrs("call.rt", cons(vec![sym("imm-sym"), fnm], ops), vec![vec!["nogc", true], vec!["eff", 3]], st)
        } else if pairp(rets) {
            tail(xa_air_rt_emit1("cv_", head(rets), "call", cons(vec![sym("imm-sym"), fnm], ops), st))
        } else {
            xa_air_rt_emit0("call", cons(vec![sym("imm-sym"), fnm], ops), st)
        }
    } else if (kind == sym("call-clo-void")) {
        let ops = xa_air_rt_collect_ops(vals, None);
        tail(xa_air_rt_emit1("cv_", "val", "call.clo", ops, st))
    } else if (kind == sym("ret")) {
        xa_air_rt_close_blk(xa_air_mk_term("ret", xa_air_rt_collect_ops(vals, None), None, None), st)
    } else if (kind == sym("tailcall")) {
        let ops = xa_air_rt_collect_ops(vals, None);
        if al_truthy(&(xa_air_rt_nogc_ext_p(extra))) {
            xa_air_rt_close_blk(xa_air_mk_term(
                "tailcall.rt",
                cons(vec![sym("imm-sym"), extra], ops),
                None,
                vec![vec!["nogc", true], vec!["eff", 3]]
            ), st)
        } else {
            xa_air_rt_close_blk(xa_air_mk_term("tailcall", cons(vec![sym("imm-sym"), extra], ops), None, None), st)
        }
    } else if (kind == sym("tailcall-clo")) {
        xa_air_rt_close_blk(xa_air_mk_term("tailcall.clo", xa_air_rt_collect_ops(vals, None), None, None), st)
    } else if (kind == sym("vstore")) {
        xa_air_rt_emit0("v.store", vec![vec![sym("imm-type"), extra], head(nth(0, vals)), head(nth(1, vals)), head(nth(2, vals))], st)
    } else {
        panic!("{}", "xa-air-rt: unknown stmt call kind");
    }
}

/// Tail-recursive CPS trampoline dispatching statement, expression, value-continuation, and unit-continuation steps.
pub fn xa_air_rt_step(task: Val, kstk: Val, st: Val) -> Val {
    let tag = head(task);
    if al_eq(tag, sym("unit")) {
        xa_air_rt_apply_k_unit(kstk, st)
    } else if al_eq(tag, sym("val")) {
        xa_air_rt_apply_k_val(nth(1, task), kstk, st)
    } else if al_eq(tag, sym("expr")) {
        xa_air_rt_step_expr(nth(1, task), kstk, st)
    } else if al_eq(tag, sym("stmt")) {
        if (!al_truthy(&(xa_air_rt_st_open_p(st)))) {
            xa_air_rt_apply_k_unit(kstk, st)
        } else {
            xa_air_rt_step_stmt(nth(1, task), kstk, st)
        }
    } else {
        panic!("{}", "xa-air-rt: invalid CPS task");
    }
}

/// Resumes unit-returning continuations for sequencing, lexical scope exit, statement if-joins, and while exits.
pub fn xa_air_rt_apply_k_unit(kstk: Val, st: Val) -> Val {
    if kstk.is_none() {
        st
    } else {
        let k = head(kstk);
        let krem = tail(kstk);
        let kt = head(k);
        if al_eq(kt, sym("k-seq")) {
            let stmts = nth(1, k);
            if (stmts.is_none() || (!al_truthy(&(xa_air_rt_st_open_p(st))))) {
                xa_air_rt_apply_k_unit(krem, st)
            } else {
                xa_air_rt_step(vec![sym("stmt"), head(stmts)], cons(vec![sym("k-seq"), tail(stmts)], krem), st)
            }
        } else if al_eq(kt, sym("k-let-end")) {
            let saved_env = nth(1, k);
            let saved_asids = nth(2, k);
            xa_air_rt_apply_k_unit(krem, xa_air_rt_st_set_vars(st, xa_air_rt_st_sid(st), saved_env, xa_air_rt_st_stys(st), xa_air_rt_st_svals(st), saved_asids))
        } else if al_eq(kt, sym("k-if-then")) {
            let else_s = nth(1, k);
            let has_else = nth(2, k);
            let pre_sids = nth(3, k);
            let pre_vals = nth(4, k);
            let else_b = nth(6, k);
            let then_open = xa_air_rt_st_open_p(st);
            let then_end_b = xa_air_rt_st_bname(st);
            let then_end_vals = xa_air_rt_st_svals(st);
            if (!al_truthy(&(has_else))) {
                if (!al_truthy(&(then_open))) {
                    let st1 = xa_air_rt_st_set_svals(st, pre_vals);
                    xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(else_b, None, None, st1))
                } else {
                    let jr = xa_air_rt_fresh_blk("ifj_", st);
                    let join_b = head(jr);
                    let st1 = tail(jr);
                    let diff_sids = xa_air_rt_diff_sids_loop(pre_sids, pre_vals, then_end_vals, None);
                    let then_args = xa_air_rt_sids_ops(diff_sids, then_end_vals, None);
                    let false_args = xa_air_rt_sids_ops(diff_sids, pre_vals, None);
                    let st2 = xa_air_rt_close_with_jump(join_b, then_args, st1);
                    let st3 = xa_air_rt_open_blk(else_b, None, None, st2);
                    let st4 = xa_air_rt_close_with_jump(join_b, false_args, st3);
                    let jpr = xa_air_rt_mk_blk_params(diff_sids, "jp_", xa_air_rt_st_stys(st4), st4, None, pre_vals);
                    xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(join_b, nth(0, jpr), None, xa_air_rt_st_set_svals(nth(2, jpr), nth(1, jpr))))
                }
            } else {
                let st0 = (if al_truthy(&(then_open)) { xa_air_rt_close_with_jump("__pending__", None, st) } else { st });
                let st1 = xa_air_rt_open_blk(else_b, None, None, xa_air_rt_st_set_svals(st0, pre_vals));
                xa_air_rt_step(vec![sym("stmt"), else_s], cons(vec![sym("k-if-else"), pre_sids, pre_vals, then_open, then_end_b, then_end_vals], krem), st1)
            }
        } else if al_eq(kt, sym("k-if-else")) {
            let pre_sids = nth(1, k);
            let pre_vals = nth(2, k);
            let then_open = nth(3, k);
            let then_end_b = nth(4, k);
            let then_end_vals = nth(5, k);
            let else_open = xa_air_rt_st_open_p(st);
            let else_end_b = xa_air_rt_st_bname(st);
            let else_end_vals = xa_air_rt_st_svals(st);
            if ((!al_truthy(&(then_open))) && (!al_truthy(&(else_open)))) {
                xa_air_rt_apply_k_unit(krem, st)
            } else if (al_truthy(&(then_open)) && (!al_truthy(&(else_open)))) {
                let jr = xa_air_rt_fresh_blk("ifj_", st);
                let join_b = head(jr);
                let st1 = tail(jr);
                let nfblks = xa_air_rt_patch_last_jump(xa_air_rt_st_fblks(st1), then_end_b, join_b, None);
                let st2 = xa_air_rt_st_set_blk(st1, None, None, None, None, None, nfblks);
                let st3 = xa_air_rt_st_set_svals(st2, then_end_vals);
                xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(join_b, None, None, st3))
            } else if ((!al_truthy(&(then_open))) && al_truthy(&(else_open))) {
                let jr = xa_air_rt_fresh_blk("ifj_", st);
                let join_b = head(jr);
                let st1 = tail(jr);
                let st2 = xa_air_rt_close_with_jump(join_b, None, st1);
                let st3 = xa_air_rt_st_set_svals(st2, else_end_vals);
                xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(join_b, None, None, st3))
            } else {
                let jr = xa_air_rt_fresh_blk("ifj_", st);
                let join_b = head(jr);
                let st1 = tail(jr);
                let diff_sids = xa_air_rt_diff_sids_loop(pre_sids, then_end_vals, else_end_vals, None);
                let then_args = xa_air_rt_sids_ops(diff_sids, then_end_vals, None);
                let else_args = xa_air_rt_sids_ops(diff_sids, else_end_vals, None);
                let st2 = xa_air_rt_close_with_jump(join_b, else_args, st1);
                let nfblks = xa_air_rt_patch_last_jump(xa_air_rt_st_fblks(st2), then_end_b, join_b, then_args);
                let st3 = xa_air_rt_st_set_blk(st2, None, None, None, None, None, nfblks);
                let jpr = xa_air_rt_mk_blk_params(diff_sids, "jp_", xa_air_rt_st_stys(st3), st3, None, then_end_vals);
                xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(join_b, nth(0, jpr), None, xa_air_rt_st_set_svals(nth(2, jpr), nth(1, jpr))))
            }
        } else if al_eq(kt, sym("k-cond-next")) {
            let mid_b = nth(1, k);
            let rest_e = nth(2, k);
            let tb = nth(3, k);
            let targs = nth(4, k);
            let fb = nth(5, k);
            let fargs = nth(6, k);
            xa_air_rt_step_cond(rest_e, tb, targs, fb, fargs, krem, xa_air_rt_open_blk(mid_b, None, None, st))
        } else if al_eq(kt, sym("k-if-enter")) {
            let then_s = nth(1, k);
            let else_s = nth(2, k);
            let has_else = nth(3, k);
            let pre_sids = nth(4, k);
            let pre_vals = nth(5, k);
            let then_b = nth(6, k);
            let else_b = nth(7, k);
            xa_air_rt_step(vec![sym("stmt"), then_s], cons(vec![sym("k-if-then"), else_s, has_else, pre_sids, pre_vals, then_b, else_b], krem), xa_air_rt_open_blk(then_b, None, None, st))
        } else if al_eq(kt, sym("k-if-expr-enter")) {
            let then_e = nth(1, k);
            let else_e = nth(2, k);
            let pre_sids = nth(3, k);
            let pre_vals = nth(4, k);
            let then_b = nth(5, k);
            let else_b = nth(6, k);
            xa_air_rt_step(vec![sym("expr"), then_e], cons(vec![sym("k-if-expr-then"), else_e, else_b, pre_sids, pre_vals], krem), xa_air_rt_open_blk(then_b, None, None, st))
        } else if al_eq(kt, sym("k-while-enter")) {
            let hdr_b = nth(1, k);
            let body_b = nth(2, k);
            let after_b = nth(3, k);
            let mut_sids = nth(4, k);
            let after_params = nth(5, k);
            let after_svals = nth(6, k);
            let saved_loops = nth(7, k);
            let body = nth(8, k);
            let has_brk = nth(9, k);
            let loop_rec = vec![hdr_b, after_b, mut_sids];
            let st2 = xa_air_rt_open_blk(body_b, None, None, xa_air_rt_st_set_loops(st, cons(loop_rec, saved_loops)));
            xa_air_rt_step(vec![sym("stmt"), cons(sym("progn"), body)], cons(
                vec![
                    sym("k-while-body-end"),
                    hdr_b,
                    after_b,
                    mut_sids,
                    after_params,
                    after_svals,
                    saved_loops,
                    has_brk
                ],
                krem
            ), st2)
        } else if al_eq(kt, sym("k-while-body-end")) {
            let hdr_b = nth(1, k);
            let after_b = nth(2, k);
            let mut_sids = nth(3, k);
            let after_params = nth(4, k);
            let after_svals = nth(5, k);
            let saved_loops = nth(6, k);
            let has_brk = nth(7, k);
            let st0 = xa_air_rt_st_set_loops(st, saved_loops);
            let st1 = if al_truthy(&(xa_air_rt_st_open_p(st0))) {
                xa_air_rt_close_with_jump(hdr_b, xa_air_rt_sids_ops(mut_sids, xa_air_rt_st_svals(st0), None), st0)
            } else {
                st0
            };
            if al_truthy(&(has_brk)) {
                xa_air_rt_apply_k_unit(krem, xa_air_rt_open_blk(after_b, after_params, None, xa_air_rt_st_set_svals(st1, after_svals)))
            } else {
                xa_air_rt_apply_k_unit(krem, st1)
            }
        } else {
            panic!("{}", "xa-air-rt: unexpected unit kont");
        }
    }
}

/// Resumes value-receiving continuations for argument evaluation, n-ary folds, short-circuit logic, set!, let, if, and while.
pub fn xa_air_rt_apply_k_val(val_pair: Val, kstk: Val, st: Val) -> Val {
    let k = head(kstk);
    let krem = tail(kstk);
    let kt = head(k);
    let op = head(val_pair);
    let ty = tail(val_pair);
    if al_eq(kt, sym("k-args")) {
        let fn_kind = nth(1, k);
        let extra = nth(2, k);
        let rem_exprs = nth(3, k);
        let acc_pairs = cons(val_pair, nth(4, k));
        let is_stmt = nth(5, k);
        if pairp(rem_exprs) {
            xa_air_rt_step(vec![sym("expr"), head(rem_exprs)], cons(vec![sym("k-args"), fn_kind, extra, tail(rem_exprs), acc_pairs, is_stmt], krem), st)
        } else {
            let vals = reverse(acc_pairs);
            if al_truthy(&(is_stmt)) {
                xa_air_rt_apply_k_unit(krem, xa_air_rt_finish_stmt_call(fn_kind, extra, vals, st))
            } else {
                let res = xa_air_rt_finish_expr_call(fn_kind, extra, vals, st);
                xa_air_rt_apply_k_val(head(res), krem, tail(res))
            }
        }
    } else if al_eq(kt, sym("k-fold")) {
        let air_op = nth(1, k);
        let out_ty = nth(2, k);
        let rem_exprs = nth(3, k);
        let prev_pair = nth(4, k);
        let res = if prev_pair.is_none() {
            cons(val_pair, st)
        } else {
            xa_air_rt_emit1("fl_", out_ty, air_op, vec![head(prev_pair), op], st)
        };
        if pairp(rem_exprs) {
            xa_air_rt_step(vec![sym("expr"), head(rem_exprs)], cons(vec![sym("k-fold"), air_op, out_ty, tail(rem_exprs), head(res)], krem), tail(res))
        } else {
            xa_air_rt_apply_k_val(head(res), krem, tail(res))
        }
    } else if al_eq(kt, sym("k-and-first")) {
        let rem_exprs = nth(1, k);
        if rem_exprs.is_none() {
            xa_air_rt_apply_k_val(val_pair, krem, st)
        } else if (ty == "b1") {
            let brt = xa_air_rt_fresh_blk("andt_", st);
            let tb = head(brt);
            let brj = xa_air_rt_fresh_blk("andj_", tail(brt));
            let jb = head(brj);
            let __th_1 = brj;
            let __th_2 = tail(__th_1);
            let __th_3 = xa_air_rt_close_blk(xa_air_mk_term(
                "br",
                vec![op, vec![sym("blk-ref"), tb, None], vec![sym("blk-ref"), jb, vec![op]]],
                None,
                None
            ), __th_2);
            let __th_4 = xa_air_rt_open_blk(tb, None, None, __th_3);
            xa_air_rt_step(vec![sym("expr"), head(rem_exprs)], cons(vec![sym("k-logic-rest"), sym("and"), tail(rem_exprs), jb], krem), __th_4)
        } else {
            xa_air_rt_step(vec![sym("expr"), head(rem_exprs)], cons(vec![sym("k-fold"), "l.and", ty, tail(rem_exprs), val_pair], krem), st)
        }
    } else if al_eq(kt, sym("k-or-first")) {
        let rem_exprs = nth(1, k);
        if rem_exprs.is_none() {
            xa_air_rt_apply_k_val(val_pair, krem, st)
        } else if (ty == "b1") {
            let brf = xa_air_rt_fresh_blk("orf_", st);
            let fb = head(brf);
            let brj = xa_air_rt_fresh_blk("orj_", tail(brf));
            let jb = head(brj);
            let __th_1 = brj;
            let __th_2 = tail(__th_1);
            let __th_3 = xa_air_rt_close_blk(xa_air_mk_term(
                "br",
                vec![op, vec![sym("blk-ref"), jb, vec![op]], vec![sym("blk-ref"), fb, None]],
                None,
                None
            ), __th_2);
            let __th_4 = xa_air_rt_open_blk(fb, None, None, __th_3);
            xa_air_rt_step(vec![sym("expr"), head(rem_exprs)], cons(vec![sym("k-logic-rest"), sym("or"), tail(rem_exprs), jb], krem), __th_4)
        } else {
            xa_air_rt_step(vec![sym("expr"), head(rem_exprs)], cons(vec![sym("k-fold"), "l.or", ty, tail(rem_exprs), val_pair], krem), st)
        }
    } else if al_eq(kt, sym("k-logic-rest")) {
        let lkind = nth(1, k);
        let rem_exprs = nth(2, k);
        let jb = nth(3, k);
        if rem_exprs.is_none() {
            let vr = xa_air_rt_fresh_val("lg_", st);
            let vn = head(vr);
            let __th_1 = xa_air_rt_close_with_jump(jb, vec![op], tail(vr));
            let __th_2 = xa_air_rt_open_blk(jb, vec![vec![vn, "b1", None]], None, __th_1);
            xa_air_rt_apply_k_val(cons(vec![sym("var"), vn], "b1"), krem, __th_2)
        } else {
            let brn = xa_air_rt_fresh_blk("lgn_", st);
            let nb = head(brn);
            let st1 = tail(brn);
            let tref = if al_eq(lkind, sym("and")) {
                vec![sym("blk-ref"), nb, None]
            } else {
                vec![sym("blk-ref"), jb, vec![op]]
            };
            let fref = if al_eq(lkind, sym("and")) {
                vec![sym("blk-ref"), jb, vec![op]]
            } else {
                vec![sym("blk-ref"), nb, None]
            };
            let __th_1 = st1;
            let __th_2 = xa_air_rt_close_blk(xa_air_mk_term("br", vec![op, tref, fref], None, None), __th_1);
            let __th_3 = xa_air_rt_open_blk(nb, None, None, __th_2);
            xa_air_rt_step(vec![sym("expr"), head(rem_exprs)], cons(vec![sym("k-logic-rest"), lkind, tail(rem_exprs), jb], krem), __th_3)
        }
    } else if al_eq(kt, sym("k-set")) {
        let nm = nth(1, k);
        let h = xa_sb_get(nm, xa_air_rt_st_env(st));
        let sid = (if h.is_none() { panic!("{}", concat("xa-air-rt: set! unbound ", nm)) } else { tail(h) });
        let st1 = xa_air_rt_st_set_svals(st, xa_sb_put(sid, op, xa_air_rt_st_svals(st)));
        xa_air_rt_apply_k_unit(krem, st1)
    } else if al_eq(kt, sym("k-let-step")) {
        let is_seq = nth(1, k);
        let rem_bs = nth(2, k);
        let done_bs = cons(vec![nth(7, k), nth(8, k), op], nth(3, k));
        let body = nth(4, k);
        let saved_env = nth(5, k);
        let saved_asids = nth(6, k);
        let st1 = (if al_truthy(&(is_seq)) { xa_air_rt_bind_slot(nth(7, k), nth(8, k), op, st) } else { st });
        if pairp(rem_bs) {
            let nb = head(rem_bs);
            let nnm = xa_air_ident_str(nth(0, nb));
            let nty = xa_air_rt_parse_ty(nth(1, nb));
            xa_air_rt_step(vec![sym("expr"), nth(2, nb)], cons(
                vec![sym("k-let-step"), is_seq, tail(rem_bs), done_bs, body, saved_env, saved_asids, nnm, nty],
                krem
            ), st1)
        } else {
            let st2 = (if al_truthy(&(is_seq)) { st1 } else { xa_air_rt_bind_list_slots(reverse(done_bs), st1) });
            xa_air_rt_step(vec![sym("stmt"), cons(sym("progn"), body)], cons(vec![sym("k-let-end"), saved_env, saved_asids], krem), st2)
        }
    } else if al_eq(kt, sym("k-br-cond")) {
        let tb = nth(1, k);
        let targs = nth(2, k);
        let fb = nth(3, k);
        let fargs = nth(4, k);
        xa_air_rt_apply_k_unit(krem, xa_air_rt_close_blk(xa_air_mk_term(
            "br",
            vec![op, vec![sym("blk-ref"), tb, targs], vec![sym("blk-ref"), fb, fargs]],
            None,
            None
        ), st))
    } else if al_eq(kt, sym("k-if-expr-then")) {
        let else_e = nth(1, k);
        let else_b = nth(2, k);
        let pre_sids = nth(3, k);
        let pre_vals = nth(4, k);
        let then_end_b = xa_air_rt_st_bname(st);
        let then_end_vals = xa_air_rt_st_svals(st);
        let st0 = xa_air_rt_close_with_jump("__pending__", None, st);
        let st1 = xa_air_rt_open_blk(else_b, None, None, xa_air_rt_st_set_svals(st0, pre_vals));
        xa_air_rt_step(vec![sym("expr"), else_e], cons(vec![sym("k-if-expr-else"), pre_sids, pre_vals, then_end_b, then_end_vals, val_pair], krem), st1)
    } else if al_eq(kt, sym("k-if-expr-else")) {
        let pre_sids = nth(1, k);
        let pre_vals = nth(2, k);
        let then_end_b = nth(3, k);
        let then_end_vals = nth(4, k);
        let then_pair = nth(5, k);
        let then_op = head(then_pair);
        let rty = tail(then_pair);
        let jr = xa_air_rt_fresh_blk("iej_", st);
        let join_b = head(jr);
        let st1 = tail(jr);
        let diff_sids = xa_air_rt_diff_sids_loop(pre_sids, then_end_vals, xa_air_rt_st_svals(st1), None);
        let then_args = cons(then_op, xa_air_rt_sids_ops(diff_sids, then_end_vals, None));
        let else_args = cons(op, xa_air_rt_sids_ops(diff_sids, xa_air_rt_st_svals(st1), None));
        let st2 = xa_air_rt_close_with_jump(join_b, else_args, st1);
        let nfblks = xa_air_rt_patch_last_jump(xa_air_rt_st_fblks(st2), then_end_b, join_b, then_args);
        let st3 = xa_air_rt_st_set_blk(st2, None, None, None, None, None, nfblks);
        let vr = xa_air_rt_fresh_val("ie_", st3);
        let rvn = head(vr);
        let jpr = xa_air_rt_mk_blk_params(diff_sids, "jep_", xa_air_rt_st_stys(tail(vr)), tail(vr), None, then_end_vals);
        let jparams = cons(vec![rvn, rty, None], nth(0, jpr));
        let st4 = xa_air_rt_open_blk(join_b, jparams, None, xa_air_rt_st_set_svals(nth(2, jpr), nth(1, jpr)));
        xa_air_rt_apply_k_val(cons(vec![sym("var"), rvn], rty), krem, st4)
    } else {
        panic!("{}", "xa-air-rt: unexpected val kont");
    }
}

/// Commits a batch of evaluated (name ty operand) bindings into the lexical environment (parallel let / let-mv).
pub fn xa_air_rt_bind_list_slots(items: Val, st: Val) -> Val {
    if items.is_none() {
        st
    } else {
        let it = head(items);
        xa_air_rt_bind_list_slots(tail(items), xa_air_rt_bind_slot(nth(0, it), nth(1, it), nth(2, it), st))
    }
}

/// Evaluates an argument expression list left-to-right in CPS before finalizing a statement or expression call.
pub fn xa_air_rt_eval_args(kind: Val, extra: Val, exprs: Val, is_stmt: Val, kstk: Val, st: Val) -> Val {
    if exprs.is_none() {
        if al_truthy(&(is_stmt)) {
            xa_air_rt_apply_k_unit(kstk, xa_air_rt_finish_stmt_call(kind, extra, None, st))
        } else {
            let res = xa_air_rt_finish_expr_call(kind, extra, None, st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        }
    } else {
        xa_air_rt_step(vec![sym("expr"), head(exprs)], cons(vec![sym("k-args"), kind, extra, tail(exprs), None, is_stmt], kstk), st)
    }
}

/// Lowers one value-producing Alien-S v2 expression (literals, vars, TC/heap regs, ALU, loads, calls, if-expr) via CPS.
pub fn xa_air_rt_step_expr(form: Val, kstk: Val, st: Val) -> Val {
    if f64p(form) {
        xa_air_rt_apply_k_val(cons(vec![sym("imm-f"), f64_to_str(form)], "f64"), kstk, st)
    } else if numberp(form) {
        xa_air_rt_apply_k_val(cons(vec![sym("imm-i"), form], "i64"), kstk, st)
    } else if symbolp(form) {
        let nm = symbol_to_string(form);
        let res = xa_air_rt_eval_var(nm, st);
        xa_air_rt_apply_k_val(res, kstk, st)
    } else if stringp(form) {
        let res = xa_air_rt_emit1("cs_", "val", "h.const", vec![vec![sym("imm-str"), form]], st);
        xa_air_rt_apply_k_val(head(res), kstk, tail(res))
    } else if (!(pairp(form) && al_truthy(&(xa_air_proper_list_p(form))))) {
        panic!("{}", "xa-air-rt: invalid expr");
    } else {
        let hd = xa_air_rt_kw_str(head(form));
        if (hd == "nil") {
            let res = xa_air_rt_emit1("cn_", "val", "h.const", vec![vec![sym("imm-nil")]], st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if (hd == "true") {
            let res = xa_air_rt_emit1("ct_", "val", "h.const", vec![vec![sym("imm-t")]], st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if (hd == "f") {
            let fr = xa_air_parse_operand_f(nth(1, form));
            if al_truthy(&(xa_air_err_p(fr))) {
                panic!("{}", tail(fr));
            } else {
                xa_air_rt_apply_k_val(cons(tail(fr), "f64"), kstk, st)
            }
        } else if (hd == "arch-id") {
            let aid = if al_truthy(&(xa_air_rt_in_list_p("aarch64", xa_air_rt_target_chain(xa_air_rt_st_target(st))))) {
                1
            } else {
                0
            };
            xa_air_rt_apply_k_val(cons(vec![sym("imm-i"), aid], "i64"), kstk, st)
        } else if (hd == "alloca") {
            let sz = nth(1, form);
            if (numberp(sz) && (!f64p(sz))) {
                xa_air_rt_eval_args(sym("alloca"), None, vec![sz], None, kstk, st)
            } else {
                panic!("{}", "xa-air-rt: alloca size must be integer constant");
            }
        } else if (hd == "sym") {
            let sn = xa_air_rt_lbl_str(nth(1, form));
            let res = xa_air_rt_emit1("cs_", "val", "h.const", vec![vec![sym("imm-sym"), sn]], st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if (hd == "data") {
            let dn = xa_air_rt_lbl_str(nth(1, form));
            let res = xa_air_rt_emit1("cd_", "val", "h.const", vec![vec![sym("imm-data"), dn]], st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if (hd == "hp-get") {
            let res = xa_air_rt_emit1("hp_", "i64", "l.hp.get", None, st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if (hd == "hl-get") {
            let res = xa_air_rt_emit1("hl_", "i64", "l.hl.get", None, st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if (hd == "fp-get") {
            let res = xa_air_rt_emit1("fp_", "i64", "l.fp.get", None, st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if (hd == "cycles") {
            let res = xa_air_rt_emit1("cy_", "i64", "l.cycles", None, st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if (hd == "clo-self") {
            let res = xa_air_rt_emit1("cs_", "val", "l.clo.self", None, st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if (hd == "sym-addr") {
            let lbl = xa_air_rt_lbl_str(nth(1, form));
            let res = xa_air_rt_emit1("sa_", "i64", "l.sym.addr", vec![vec![sym("imm-sym"), lbl]], st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if (hd == "tc-load") {
            let sname = xa_air_rt_kw_str(nth(1, form));
            let sty = xa_air_rt_tc_slot_ty(sname);
            let res = xa_air_rt_emit1("tc_", sty, "l.tc.load", vec![vec![sym("imm-type"), sty], vec![sym("imm-sym"), sname]], st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if ((hd == "val->i64") ||
            (hd == "i64->val") ||
            (hd == "ptr->i64") ||
            (hd == "i64->ptr") ||
            (hd == "fix-word") ||
            (hd == "neg") ||
            (hd == "not") ||
            (hd == "fsqrt") ||
            (hd == "i64->f64") ||
            (hd == "f64->i64") ||
            (hd == "f32->f64") ||
            (hd == "f64->f32") ||
            (hd == "popcnt") ||
            (hd == "clz") ||
            (hd == "ctz") ||
            (hd == "bswap32") ||
            (hd == "bswap64")) {
            xa_air_rt_eval_args(sym("unop"), hd, vec![nth(1, form)], None, kstk, st)
        } else if (hd == "f64->bits") {
            xa_air_rt_eval_args(sym("ty-unop"), cons("l.bitcast", "i64"), vec![nth(1, form)], None, kstk, st)
        } else if (hd == "bits->f64") {
            xa_air_rt_eval_args(sym("ty-unop"), cons("l.bitcast", "f64"), vec![nth(1, form)], None, kstk, st)
        } else if (hd == "f32->bits") {
            xa_air_rt_eval_args(sym("ty-unop"), cons("l.bitcast", "i32"), vec![nth(1, form)], None, kstk, st)
        } else if (hd == "bits->f32") {
            xa_air_rt_eval_args(sym("ty-unop"), cons("l.bitcast", "f32"), vec![nth(1, form)], None, kstk, st)
        } else if ((hd == "zext") || (hd == "sext") || (hd == "trunc")) {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            let aop = concat("l.", hd);
            xa_air_rt_eval_args(sym("ty-unop"), cons(aop, mty), vec![nth(2, form)], None, kstk, st)
        } else if ((hd == "-") && (xa_list_len(form) == 2)) {
            xa_air_rt_eval_args(sym("unop"), "neg", vec![nth(1, form)], None, kstk, st)
        } else if (hd == "and") {
            if tail(form).is_none() {
                let res = xa_air_rt_emit1("tr_", "b1", "l.eq", vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]], st);
                xa_air_rt_apply_k_val(head(res), kstk, tail(res))
            } else {
                xa_air_rt_step(vec![sym("expr"), nth(1, form)], cons(vec![sym("k-and-first"), tail(tail(form))], kstk), st)
            }
        } else if (hd == "or") {
            if tail(form).is_none() {
                let res = xa_air_rt_emit1("fl_", "b1", "l.eq", vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 1]], st);
                xa_air_rt_apply_k_val(head(res), kstk, tail(res))
            } else {
                xa_air_rt_step(vec![sym("expr"), nth(1, form)], cons(vec![sym("k-or-first"), tail(tail(form))], kstk), st)
            }
        } else if (!xa_air_rt_bin_alu_op(hd).is_none()) {
            let aop = xa_air_rt_bin_alu_op(hd);
            if (xa_list_len(form) > 3) {
                xa_air_rt_step(vec![sym("expr"), nth(1, form)], cons(vec![sym("k-fold"), aop, "i64", tail(tail(form)), None], kstk), st)
            } else {
                xa_air_rt_eval_args(sym("binop"), vec![aop, "i64"], vec![nth(1, form), nth(2, form)], None, kstk, st)
            }
        } else if (!xa_air_rt_fbin_op(hd).is_none()) {
            let fpair = xa_air_rt_fbin_op(hd);
            if (xa_list_len(form) > 3) {
                xa_air_rt_step(vec![sym("expr"), nth(1, form)], cons(vec![sym("k-fold"), nth(0, fpair), nth(1, fpair), tail(tail(form)), None], kstk), st)
            } else {
                xa_air_rt_eval_args(sym("binop"), fpair, vec![nth(1, form), nth(2, form)], None, kstk, st)
            }
        } else if (!xa_air_rt_cmp_op(hd).is_none()) {
            xa_air_rt_eval_args(sym("binop"), vec![xa_air_rt_cmp_op(hd), "b1"], vec![nth(1, form), nth(2, form)], None, kstk, st)
        } else if (!xa_air_rt_fcmp_op(hd).is_none()) {
            xa_air_rt_eval_args(sym("fcmp"), xa_air_rt_fcmp_op(hd), vec![nth(1, form), nth(2, form)], None, kstk, st)
        } else if (hd == "rotr32") {
            xa_air_rt_eval_args(sym("rotr32"), None, vec![nth(1, form), nth(2, form)], None, kstk, st)
        } else if (hd == "mulh") {
            xa_air_rt_eval_args(sym("binop"), vec!["l.mulh", "i64"], vec![nth(1, form), nth(2, form)], None, kstk, st)
        } else if (hd == "umulh") {
            xa_air_rt_eval_args(sym("binop"), vec!["l.umulh", "i64"], vec![nth(1, form), nth(2, form)], None, kstk, st)
        } else if (hd == "ptr+") {
            xa_air_rt_eval_args(sym("ptr+"), None, vec![nth(1, form), nth(2, form)], None, kstk, st)
        } else if (hd == "select") {
            if ((xa_list_len(form) == 4) &&
                al_truthy(&(xa_air_rt_b1_expr_p(nth(1, form)))) &&
                al_truthy(&(xa_air_rt_int_lit_p(nth(2, form)))) &&
                al_truthy(&(xa_air_rt_int_lit_p(nth(3, form)))) &&
                (nth(2, form) == 1) &&
                (nth(3, form) == 0)) {
                xa_air_rt_eval_args(sym("ty-unop"), cons("l.zext", "i64"), vec![nth(1, form)], None, kstk, st)
            } else {
                xa_air_rt_eval_args(sym("select"), None, vec![nth(1, form), nth(2, form), nth(3, form)], None, kstk, st)
            }
        } else if (hd == "fma") {
            xa_air_rt_eval_args(sym("fma"), "f64", vec![nth(1, form), nth(2, form), nth(3, form)], None, kstk, st)
        } else if (hd == "f32-fma") {
            xa_air_rt_eval_args(sym("fma"), "f32", vec![nth(1, form), nth(2, form), nth(3, form)], None, kstk, st)
        } else if (hd == "if") {
            let ce = nth(1, form);
            let te = nth(2, form);
            let ee = nth(3, form);
            if (al_truthy(&(xa_air_rt_int_lit_p(te))) &&
                al_truthy(&(xa_air_rt_int_lit_p(ee))) &&
                (te == 1) &&
                (ee == 0) &&
                pairp(ce) &&
                al_truthy(&(xa_air_proper_list_p(ce))) &&
                ((!xa_air_rt_cmp_op(xa_air_rt_kw_str(head(ce))).is_none()) ||
                    (!xa_air_rt_fcmp_op(xa_air_rt_kw_str(head(ce))).is_none()))) {
                xa_air_rt_eval_args(sym("ty-unop"), cons("l.zext", "i64"), vec![ce], None, kstk, st)
            } else {
                let pre_sids = xa_air_rt_st_asids(st);
                let pre_vals = xa_air_rt_st_svals(st);
                let brt = xa_air_rt_fresh_blk("iet_", st);
                let then_b = head(brt);
                let bre = xa_air_rt_fresh_blk("iee_", tail(brt));
                let else_b = head(bre);
                xa_air_rt_step_cond(ce, then_b, None, else_b, None, cons(vec![sym("k-if-expr-enter"), te, ee, pre_sids, pre_vals, then_b, else_b], kstk), tail(bre))
            }
        } else if (hd == "xa-s-byte-at") {
            xa_air_rt_eval_args(sym("s-byte-at"), xa_air_rt_kw_str(nth(1, form)), tail(tail(form)), None, kstk, st)
        } else if (hd == "xa-s-load-u64") {
            xa_air_rt_eval_args(sym("s-load-u64"), xa_air_rt_kw_str(nth(1, form)), tail(tail(form)), None, kstk, st)
        } else if (hd == "load") {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            let fm = xa_air_rt_fold_mem(mty, nth(2, form), nth(3, form));
            if al_eq(head(fm), sym("loadx")) {
                xa_air_rt_eval_args(sym("loadx"), vec![mty, nth(3, fm), nth(4, fm)], vec![nth(1, fm), nth(2, fm)], None, kstk, st)
            } else {
                xa_air_rt_eval_args(sym("load"), mty, vec![nth(1, fm), nth(2, fm)], None, kstk, st)
            }
        } else if (hd == "load-acq") {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            xa_air_rt_eval_args(sym("load-acq"), mty, vec![nth(2, form), nth(3, form)], None, kstk, st)
        } else if (hd == "load-vol") {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            xa_air_rt_eval_args(sym("load-vol"), mty, vec![nth(2, form), nth(3, form)], None, kstk, st)
        } else if (hd == "xadd") {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            xa_air_rt_eval_args(sym("xadd"), mty, vec![nth(2, form), nth(3, form), nth(4, form)], None, kstk, st)
        } else if (hd == "xchg") {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            xa_air_rt_eval_args(sym("xchg"), mty, vec![nth(2, form), nth(3, form), nth(4, form)], None, kstk, st)
        } else if (hd == "loadx") {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            let sc = nth(4, form);
            let disp = nth(5, form);
            xa_air_rt_eval_args(sym("loadx"), vec![mty, sc, disp], vec![nth(2, form), nth(3, form)], None, kstk, st)
        } else if (hd == "call") {
            xa_air_rt_eval_args(sym("call-expr"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), None, kstk, st)
        } else if (hd == "call-clo") {
            xa_air_rt_eval_args(sym("call-clo-expr"), None, tail(form), None, kstk, st)
        } else if (hd == "call-rt") {
            xa_air_rt_eval_args(sym("call-rt-expr"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), None, kstk, st)
        } else if (hd == "call-ext") {
            xa_air_rt_eval_args(sym("call-ext-expr"), vec![xa_air_rt_lbl_str(nth(1, form)), nth(2, form), "i64"], tail(tail(tail(form))), None, kstk, st)
        } else if (hd == "call-ext-raw") {
            xa_air_rt_eval_args(sym("call-ext-raw-expr"), vec![xa_air_rt_lbl_str(nth(1, form)), nth(2, form), "i64"], tail(tail(tail(form))), None, kstk, st)
        } else if (hd == "call-ext-ty") {
            xa_air_rt_eval_args(sym("call-ext-expr"), vec![xa_air_rt_lbl_str(nth(2, form)), nth(3, form), xa_air_rt_parse_ty(nth(1, form))], tail(tail(tail(tail(form)))), None, kstk, st)
        } else if (hd == "call-ext-raw-ty") {
            xa_air_rt_eval_args(sym("call-ext-raw-expr"), vec![xa_air_rt_lbl_str(nth(2, form)), nth(3, form), xa_air_rt_parse_ty(nth(1, form))], tail(tail(tail(tail(form)))), None, kstk, st)
        } else if (hd == "sys") {
            xa_air_rt_eval_args(sym("sys-expr"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), None, kstk, st)
        } else if (hd == "vload") {
            xa_air_rt_eval_args(sym("vload"), xa_air_rt_parse_ty(nth(1, form)), vec![nth(2, form), nth(3, form)], None, kstk, st)
        } else if ((hd == "vadd") || (hd == "vmul") || (hd == "veq") || (hd == "vor")) {
            xa_air_rt_eval_args(sym("vbin"), (if (hd == "vadd") { "v.add" } else { (if (hd == "vmul") { "v.mul" } else { (if (hd == "vor") { "v.or" } else { "v.cmpeq" }) }) }), vec![nth(1, form), nth(2, form)], None, kstk, st)
        } else if (hd == "vfma") {
            xa_air_rt_eval_args(sym("vfma"), None, vec![nth(1, form), nth(2, form), nth(3, form)], None, kstk, st)
        } else if (hd == "vbcast") {
            xa_air_rt_eval_args(sym("vbcast"), xa_air_rt_parse_ty(nth(1, form)), vec![nth(2, form)], None, kstk, st)
        } else if (hd == "vzero") {
            let vty = xa_air_rt_parse_ty(nth(1, form));
            let chk = if al_truthy(&(xa_air_v_vec_type_p(vty))) {
                true
            } else {
                panic!("{}", "xa-air-rt: vzero expects (vec ELEM LANES)")
            };
            let z = if al_truthy(&(xa_air_v_float_type_p(nth(1, vty)))) {
                vec![sym("imm-f"), "0.0"]
            } else {
                vec![sym("imm-i"), 0]
            };
            let res = xa_air_rt_emit1("vz_", vty, "v.broadcast", vec![vec![sym("imm-type"), vty], z], st);
            xa_air_rt_apply_k_val(head(res), kstk, tail(res))
        } else if (hd == "vmask") {
            xa_air_rt_eval_args(sym("vmask"), None, vec![nth(1, form)], None, kstk, st)
        } else if (hd == "vred") {
            let rop = (if symbolp(nth(1, form)) { symbol_to_string(nth(1, form)) } else { "" });
            if (!(xa_list_len(form) == 3)) {
                panic!("{}", "xa-air-rt: vred expects (vred OP v)");
            } else if (!((rop == "add") ||
                (rop == "mul") ||
                (rop == "min") ||
                (rop == "max") ||
                (rop == "and") ||
                (rop == "or") ||
                (rop == "xor"))) {
                panic!("{}", "xa-air-rt: vred op must be add, mul, min, max, and, or or xor");
            } else {
                xa_air_rt_eval_args(sym("vred"), rop, vec![nth(2, form)], None, kstk, st)
            }
        } else if (hd == "vwiden") {
            xa_air_rt_eval_args(sym("vwiden"), xa_air_rt_parse_ty(nth(1, form)), vec![nth(2, form)], None, kstk, st)
        } else if (hd == "vget") {
            let k = nth(3, form);
            if (!(numberp(k) && (k >= 0) && (k < 64))) {
                panic!("{}", "xa-air-rt: vget lane/half index must be a literal 0..63");
            } else {
                xa_air_rt_eval_args(sym("vget"), cons(xa_air_rt_parse_ty(nth(1, form)), k), vec![nth(2, form)], None, kstk, st)
            }
        } else {
            panic!("{}", concat("xa-air-rt: unsupported expr op ", (if stringp(hd) { hd } else { format_sexp(form) })));
        }
    }
}

/// Lowers one Alien-S v2 statement (progn, let/let*/let-mv, set!, if/when/unless, while/break/continue, stores, ret/tailcall, impl).
pub fn xa_air_rt_step_stmt(form: Val, kstk: Val, st: Val) -> Val {
    if (!(pairp(form) && al_truthy(&(xa_air_proper_list_p(form))))) {
        panic!("{}", "xa-air-rt: invalid stmt");
    } else {
        let hd = xa_air_rt_kw_str(head(form));
        if (hd == "progn") {
            xa_air_rt_apply_k_unit(cons(vec![sym("k-seq"), tail(form)], kstk), st)
        } else if ((hd == "let") || (hd == "let*")) {
            let is_seq = (hd == "let*");
            let bs = nth(1, form);
            let body = tail(tail(form));
            let saved_env = xa_air_rt_st_env(st);
            let saved_asids = xa_air_rt_st_asids(st);
            if bs.is_none() {
                xa_air_rt_step(vec![sym("stmt"), cons(sym("progn"), body)], kstk, st)
            } else {
                let b0 = head(bs);
                let nm0 = xa_air_ident_str(nth(0, b0));
                let ty0 = xa_air_rt_parse_ty(nth(1, b0));
                xa_air_rt_step(vec![sym("expr"), nth(2, b0)], cons(vec![sym("k-let-step"), is_seq, tail(bs), None, body, saved_env, saved_asids, nm0, ty0], kstk), st)
            }
        } else if (hd == "let-mv") {
            let bs = xa_air_rt_parse_mv_bindings(nth(1, form), None);
            let expr = nth(2, form);
            let body = tail(tail(tail(form)));
            let saved_env = xa_air_rt_st_env(st);
            let saved_asids = xa_air_rt_st_asids(st);
            let kstk1 = cons(vec![sym("k-seq"), body], cons(vec![sym("k-let-end"), saved_env, saved_asids], kstk));
            let ehd = if (pairp(expr) && al_truthy(&(xa_air_proper_list_p(expr)))) {
                xa_air_rt_kw_str(head(expr))
            } else {
                panic!("{}", "xa-air-rt: let-mv expr must be a form")
            };
            if (ehd == "add-ovf") {
                xa_air_rt_eval_args(sym("let-mv"), vec![bs, "l.add.ovf", None, None], vec![nth(1, expr), nth(2, expr)], true, kstk1, st)
            } else if (ehd == "sub-ovf") {
                xa_air_rt_eval_args(sym("let-mv"), vec![bs, "l.sub.ovf", None, None], vec![nth(1, expr), nth(2, expr)], true, kstk1, st)
            } else if (ehd == "mul-ovf") {
                xa_air_rt_eval_args(sym("let-mv"), vec![bs, "l.mul.ovf", None, None], vec![nth(1, expr), nth(2, expr)], true, kstk1, st)
            } else if (ehd == "cas") {
                let mty = xa_air_rt_parse_ty(nth(1, expr));
                xa_air_rt_eval_args(sym("let-mv"), vec![bs, "l.cas", mty, vec![vec!["ord", "sc"]]], vec![nth(2, expr), nth(3, expr), nth(4, expr), nth(5, expr)], true, kstk1, st)
            } else if (ehd == "call") {
                xa_air_rt_eval_args(sym("let-mv-call"), vec![bs, xa_air_rt_lbl_str(nth(1, expr))], tail(tail(expr)), true, kstk1, st)
            } else if (ehd == "call-clo") {
                xa_air_rt_eval_args(sym("let-mv-clo"), vec![bs], tail(expr), true, kstk1, st)
            } else {
                panic!("{}", concat("xa-air-rt: unsupported let-mv expr ", (if stringp(ehd) { ehd } else { format_sexp(expr) })));
            }
        } else if (hd == "set!") {
            let nm = xa_air_ident_str(nth(1, form));
            xa_air_rt_step(vec![sym("expr"), nth(2, form)], cons(vec![sym("k-set"), nm], kstk), st)
        } else if (hd == "if") {
            let n = xa_list_len(form);
            let cond_e = nth(1, form);
            let then_s = nth(2, form);
            let has_else = (n >= 4);
            let else_s = (if al_truthy(&(has_else)) { nth(3, form) } else { None });
            let pre_sids = xa_air_rt_st_asids(st);
            let pre_vals = xa_air_rt_st_svals(st);
            let brt = xa_air_rt_fresh_blk("ift_", st);
            let then_b = head(brt);
            let bre = xa_air_rt_fresh_blk("ife_", tail(brt));
            let else_b = head(bre);
            xa_air_rt_step_cond(cond_e, then_b, None, else_b, None, cons(vec![sym("k-if-enter"), then_s, else_s, has_else, pre_sids, pre_vals, then_b, else_b], kstk), tail(bre))
        } else if (hd == "when") {
            xa_air_rt_step_stmt(vec![sym("if"), nth(1, form), cons(sym("progn"), tail(tail(form)))], kstk, st)
        } else if (hd == "unless") {
            xa_air_rt_step_stmt(vec![sym("if"), vec![sym("not"), nth(1, form)], cons(sym("progn"), tail(tail(form)))], kstk, st)
        } else if (hd == "while") {
            let cond_e = nth(1, form);
            let body = tail(tail(form));
            let env = xa_air_rt_st_env(st);
            let mut_sids = xa_air_rt_scan_mut_loop(xa_air_rt_push_forms(body, env, None), None, None);
            let pre_vals = xa_air_rt_st_svals(st);
            let stys = xa_air_rt_st_stys(st);
            let init_args = xa_air_rt_sids_ops(mut_sids, pre_vals, None);
            let is_inf = xa_air_rt_const_true_p(cond_e);
            let has_brk = if al_truthy(&(is_inf)) {
                xa_air_rt_scan_break_loop(body, xa_air_rt_st_target(st))
            } else {
                true
            };
            let brh = xa_air_rt_fresh_blk("wh_", st);
            let hdr_b = head(brh);
            let brb = if al_truthy(&(is_inf)) {
                cons(hdr_b, tail(brh))
            } else {
                xa_air_rt_fresh_blk("wb_", tail(brh))
            };
            let body_b = head(brb);
            let bra = xa_air_rt_fresh_blk("wa_", tail(brb));
            let after_b = head(bra);
            let st1 = xa_air_rt_close_with_jump(hdr_b, init_args, tail(bra));
            let hpr = xa_air_rt_mk_blk_params(mut_sids, "whp_", stys, st1, None, pre_vals);
            let hdr_params = nth(0, hpr);
            let hdr_svals = nth(1, hpr);
            let hdr_ops = xa_air_rt_sids_ops(mut_sids, hdr_svals, None);
            let apr = xa_air_rt_mk_blk_params(mut_sids, "wap_", stys, nth(2, hpr), None, pre_vals);
            let after_params = nth(0, apr);
            let after_svals = nth(1, apr);
            let st2 = xa_air_rt_open_blk(hdr_b, hdr_params, vec!["loop-header"], xa_air_rt_st_set_svals(nth(2, apr), hdr_svals));
            let saved_loops = xa_air_rt_st_loops(st2);
            if al_truthy(&(is_inf)) {
                let loop_rec = vec![hdr_b, after_b, mut_sids];
                let st3 = xa_air_rt_st_set_loops(st2, cons(loop_rec, saved_loops));
                xa_air_rt_step(vec![sym("stmt"), cons(sym("progn"), body)], cons(
                    vec![
                        sym("k-while-body-end"),
                        hdr_b,
                        after_b,
                        mut_sids,
                        after_params,
                        after_svals,
                        saved_loops,
                        has_brk
                    ],
                    kstk
                ), st3)
            } else {
                xa_air_rt_step_cond(cond_e, body_b, None, after_b, hdr_ops, cons(
                    vec![
                        sym("k-while-enter"),
                        hdr_b,
                        body_b,
                        after_b,
                        mut_sids,
                        after_params,
                        after_svals,
                        saved_loops,
                        body,
                        true
                    ],
                    kstk
                ), st2)
            }
        } else if (hd == "break") {
            let loops = xa_air_rt_st_loops(st);
            if loops.is_none() {
                panic!("{}", "xa-air-rt: break outside while");
            } else {
                let lp = head(loops);
                let after_b = nth(1, lp);
                let mut_sids = nth(2, lp);
                let args = xa_air_rt_sids_ops(mut_sids, xa_air_rt_st_svals(st), None);
                xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_with_jump(after_b, args, st))
            }
        } else if (hd == "continue") {
            let loops = xa_air_rt_st_loops(st);
            if loops.is_none() {
                panic!("{}", "xa-air-rt: continue outside while");
            } else {
                let lp = head(loops);
                let hdr_b = nth(0, lp);
                let mut_sids = nth(2, lp);
                let args = xa_air_rt_sids_ops(mut_sids, xa_air_rt_st_svals(st), None);
                xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_with_jump(hdr_b, args, st))
            }
        } else if (hd == "ret") {
            xa_air_rt_eval_args(sym("ret"), None, tail(form), true, kstk, st)
        } else if ((hd == "call") || (hd == "call-void")) {
            xa_air_rt_eval_args(sym("call-void"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), true, kstk, st)
        } else if ((hd == "call-ext") || (hd == "call-ext-void")) {
            xa_air_rt_eval_args(sym("call-ext-void"), vec![xa_air_rt_lbl_str(nth(1, form)), nth(2, form)], tail(tail(tail(form))), true, kstk, st)
        } else if ((hd == "call-ext-raw") || (hd == "call-ext-raw-void")) {
            xa_air_rt_eval_args(sym("call-ext-raw-void"), vec![xa_air_rt_lbl_str(nth(1, form)), nth(2, form)], tail(tail(tail(form))), true, kstk, st)
        } else if (hd == "call-clo") {
            xa_air_rt_eval_args(sym("call-clo-void"), None, tail(form), true, kstk, st)
        } else if (hd == "tailcall") {
            xa_air_rt_eval_args(sym("tailcall"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), true, kstk, st)
        } else if (hd == "tailcall-clo") {
            xa_air_rt_eval_args(sym("tailcall-clo"), None, tail(form), true, kstk, st)
        } else if (hd == "xa-s-byte-put") {
            xa_air_rt_eval_args(sym("s-byte-put"), xa_air_rt_kw_str(nth(1, form)), tail(tail(form)), true, kstk, st)
        } else if (hd == "store") {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            let fm = xa_air_rt_fold_mem(mty, nth(2, form), nth(3, form));
            if al_eq(head(fm), sym("loadx")) {
                xa_air_rt_eval_args(sym("storex"), vec![mty, nth(3, fm), nth(4, fm)], vec![nth(1, fm), nth(2, fm), nth(4, form)], true, kstk, st)
            } else {
                xa_air_rt_eval_args(sym("store"), mty, vec![nth(1, fm), nth(2, fm), nth(4, form)], true, kstk, st)
            }
        } else if (hd == "store-rel") {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            xa_air_rt_eval_args(sym("store-rel"), mty, vec![nth(2, form), nth(3, form), nth(4, form)], true, kstk, st)
        } else if (hd == "xadd") {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            xa_air_rt_eval_args(sym("xadd-void"), mty, vec![nth(2, form), nth(3, form), nth(4, form)], true, kstk, st)
        } else if (hd == "xchg") {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            xa_air_rt_eval_args(sym("xchg-void"), mty, vec![nth(2, form), nth(3, form), nth(4, form)], true, kstk, st)
        } else if (hd == "fence") {
            let ord = (if pairp(tail(form)) { xa_air_rt_kw_str(nth(1, form)) } else { "sc" });
            xa_air_rt_apply_k_unit(kstk, xa_air_rt_emit0_attrs("l.fence", None, vec![vec!["ord", ord]], st))
        } else if (hd == "spin-hint") {
            xa_air_rt_apply_k_unit(kstk, xa_air_rt_emit0("l.spin-hint", None, st))
        } else if (hd == "storex") {
            let mty = xa_air_rt_parse_ty(nth(1, form));
            let sc = nth(4, form);
            let disp = nth(5, form);
            xa_air_rt_eval_args(sym("storex"), vec![mty, sc, disp], vec![nth(2, form), nth(3, form), nth(6, form)], true, kstk, st)
        } else if (hd == "tc-store") {
            xa_air_rt_eval_args(sym("tc-store"), xa_air_rt_kw_str(nth(1, form)), tail(tail(form)), true, kstk, st)
        } else if (hd == "hp-set") {
            xa_air_rt_eval_args(sym("hp-set"), None, vec![nth(1, form)], true, kstk, st)
        } else if (hd == "hl-set") {
            xa_air_rt_eval_args(sym("hl-set"), None, vec![nth(1, form)], true, kstk, st)
        } else if (hd == "memcpy") {
            xa_air_rt_eval_args(sym("memcpy"), None, vec![nth(1, form), nth(2, form), nth(3, form)], true, kstk, st)
        } else if (hd == "memset") {
            xa_air_rt_eval_args(sym("memset"), None, vec![nth(1, form), nth(2, form), nth(3, form)], true, kstk, st)
        } else if (hd == "icache-flush") {
            xa_air_rt_eval_args(sym("icache-flush"), None, vec![nth(1, form), nth(2, form)], true, kstk, st)
        } else if (hd == "sys-void") {
            xa_air_rt_eval_args(sym("sys-void"), xa_air_rt_lbl_str(nth(1, form)), tail(tail(form)), true, kstk, st)
        } else if (hd == "trap") {
            let tk = xa_air_rt_kw_str(nth(1, form));
            xa_air_rt_apply_k_unit(kstk, xa_air_rt_close_blk(xa_air_mk_term("trap", vec![vec![sym("imm-sym"), tk]], None, None), st))
        } else if (hd == "impl") {
            let branch = xa_air_rt_pick_impl(tail(form), xa_air_rt_st_target(st));
            if branch.is_none() {
                xa_air_rt_apply_k_unit(kstk, st)
            } else {
                xa_air_rt_step(vec![sym("stmt"), cons(sym("progn"), branch)], kstk, st)
            }
        } else if (hd == "vstore") {
            xa_air_rt_eval_args(sym("vstore"), xa_air_rt_parse_ty(nth(1, form)), vec![nth(2, form), nth(3, form), nth(4, form)], true, kstk, st)
        } else if (hd == "vzeroupper") {
            xa_air_rt_apply_k_unit(kstk, xa_air_rt_emit0("v.zeroupper", None, st))
        } else {
            panic!("{}", concat("xa-air-rt: unsupported stmt op ", hd));
        }
    }
}

/// Reserves routine parameter names in the used-name map and binds their initial SSA slots before lowering the body.
pub fn xa_air_rt_seed_params(params: Val, st: Val) -> Val {
    if params.is_none() {
        st
    } else {
        let p = head(params);
        let nm = nth(0, p);
        let ty = nth(1, p);
        let __th_1 = st;
        let __th_2 = xa_air_rt_st_used(__th_1);
        let __th_3 = xa_sb_put(nm, true, __th_2);
        let __th_4 = xa_air_rt_st_set_ids(st, xa_air_rt_st_vid(st), xa_air_rt_st_bid(st), __th_3);
        let __th_5 = xa_air_rt_bind_slot(nm, ty, vec![sym("var"), nm], __th_4);
        xa_air_rt_seed_params(tail(params), __th_5)
    }
}

/// Lowers one Alien-S v2 (routine ...) form into a verified AIR-L function record using the module signature map.
pub fn xa_air_rt_lower_routine_sigs(form: Val, target: Val, sig_map: Val) -> Val {
    let hdr = xa_air_rt_parse_routine_hdr(form);
    let fname = nth(0, hdr);
    let params = nth(1, hdr);
    let rets = nth(2, hdr);
    let attrs = nth(3, hdr);
    let body = nth(4, hdr);
    let st0 = xa_air_rt_seed_params(params, xa_air_rt_mk_st(target, sig_map, rets));
    let st1 = xa_air_rt_open_blk("entry", params, None, st0);
    let st2 = xa_air_rt_step(vec![sym("stmt"), cons(sym("progn"), body)], None, st1);
    let st3 = if al_truthy(&(xa_air_rt_st_open_p(st2))) {
        if rets.is_none() {
            xa_air_rt_close_blk(xa_air_mk_term("ret", None, None, None), st2)
        } else {
            panic!("{}", concat("xa-air-rt: missing ret in non-void routine ", fname))
        }
    } else {
        st2
    };
    let raw_blks = reverse(xa_air_rt_st_fblks(st3));
    let bi = xa_air_l_build_blks_loop(raw_blks, 0, None, None, None, HashMap::new(), None, 0, HashMap::new());
    xa_air_mk_fn(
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
}

/// Standalone entry point lowering a single Alien-S v2 routine with default trampoline signatures.
pub fn xa_air_rt_lower_routine(form: Val, target: Val) -> Val {
    let hdr = xa_air_rt_parse_routine_hdr(form);
    let sigs = xa_sb_put(nth(0, hdr), nth(2, hdr), xa_air_rt_default_sigs());
    xa_air_rt_lower_routine_sigs(form, target, sigs)
}

/// Partitions module forms into parsed static (data ...) records and raw (routine ...) forms.
pub fn xa_air_rt_split_mod_items(forms: Val, data_rev: Val, rforms_rev: Val) -> Val {
    if forms.is_none() {
        cons(reverse(data_rev), reverse(rforms_rev))
    } else {
        let f = head(forms);
        if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "data")) {
            let dr = xa_air_parse_data(f);
            if al_truthy(&(xa_air_err_p(dr))) {
                panic!("{}", tail(dr));
            } else {
                xa_air_rt_split_mod_items(tail(forms), cons(tail(dr), data_rev), rforms_rev)
            }
        } else if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "routine")) {
            xa_air_rt_split_mod_items(tail(forms), data_rev, cons(f, rforms_rev))
        } else {
            panic!("{}", "xa-air-rt: unknown module form");
        }
    }
}

/// Tail-recursively lowers a list of Alien-S v2 routine forms into AIR-L functions.
pub fn xa_air_rt_lower_routines_seq(rforms: Val, target: Val, sigs: Val, acc: Val) -> Val {
    if rforms.is_none() {
        reverse(acc)
    } else {
        let fn_ = xa_air_rt_lower_routine_sigs(head(rforms), target, sigs);
        xa_air_rt_lower_routines_seq(tail(rforms), target, sigs, cons(fn_, acc))
    }
}

/// Lowers a list of Alien-S v2 routines under shared module signatures.
pub fn xa_air_rt_lower_routines(rforms: Val, target: Val, sigs: Val) -> Val {
    xa_air_rt_lower_routines_seq(rforms, target, sigs, None)
}

/// Splits and lowers a module's static data and routines into a (data . funcs) pair.
pub fn xa_air_rt_lower_mod_items(forms: Val, target: Val, sigs: Val, data_rev: Val, fns_rev: Val) -> Val {
    let dr = xa_air_rt_split_mod_items(forms, data_rev, None);
    let data = head(dr);
    let fns = xa_air_rt_lower_routines(tail(dr), target, sigs);
    cons(data, (if fns_rev.is_none() { fns } else { xa_append_fast(reverse(fns_rev), fns) }))
}

/// Lowers an Alien-S v2 module into a privileged AIR-L module, optionally running fixed-point effect inference.
pub fn xa_air_rt_lower_mod_opts(name: Val, forms: Val, target: Val, fix_eff_p: Val) -> Val {
    let mn = xa_air_rt_lbl_str(name);
    let sigs = xa_air_rt_scan_mod_sigs(forms, xa_air_rt_default_sigs());
    let df = xa_air_rt_lower_mod_items(forms, target, sigs, None, None);
    let fns = (if al_truthy(&(fix_eff_p)) { xa_air_l_fix_effects_opts(tail(df), true) } else { tail(df) });
    xa_air_mk_mod(mn, head(df), fns, vec!["privileged"])
}

/// Public entry lowering an Alien-S v2 module with full effect inference enabled.
pub fn xa_air_rt_lower_mod(name: Val, forms: Val, target: Val) -> Val {
    xa_air_rt_lower_mod_opts(name, forms, target, true)
}

/// Extracts the string name of a raw (routine ...) form, or nil for non-routine forms.
pub fn xa_air_rt_routine_name(f: Val) -> Val {
    if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "routine") && pairp(tail(f))) {
        xa_air_rt_lbl_str(nth(1, f))
    } else {
        None
    }
}

/// Indexes an override routine list by routine name so later waves replace M4a core stubs in place.
pub fn xa_air_rt_build_ov_map(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        let f = head(xs);
        let nm = xa_air_rt_routine_name(f);
        if stringp(nm) {
            xa_air_rt_build_ov_map(tail(xs), xa_sb_put(nm, f, m))
        } else {
            xa_air_rt_build_ov_map(tail(xs), m)
        }
    }
}

/// Replaces matching base routines with their override definitions while preserving base declaration order.
pub fn xa_air_rt_merge_base_loop(base: Val, ov_map: Val, seen: Val, acc: Val) -> Val {
    if base.is_none() {
        cons(seen, acc)
    } else {
        let f = head(base);
        let nm = xa_air_rt_routine_name(f);
        let h = (if stringp(nm) { xa_sb_get(nm, ov_map) } else { None });
        if (!h.is_none()) {
            xa_air_rt_merge_base_loop(tail(base), ov_map, xa_sb_put(nm, true, seen), cons(tail(h), acc))
        } else {
            xa_air_rt_merge_base_loop(tail(base), ov_map, seen, cons(f, acc))
        }
    }
}

/// Appends newly introduced override routines that did not replace an existing base routine.
pub fn xa_air_rt_merge_ov_loop(ovs: Val, ov_map: Val, seen: Val, acc: Val) -> Val {
    if ovs.is_none() {
        reverse(acc)
    } else {
        let f = head(ovs);
        let nm = xa_air_rt_routine_name(f);
        if (!stringp(nm)) {
            xa_air_rt_merge_ov_loop(tail(ovs), ov_map, seen, cons(f, acc))
        } else if (!(xa_sb_get(nm, seen)).is_none()) {
            xa_air_rt_merge_ov_loop(tail(ovs), ov_map, seen, acc)
        } else {
            let h = xa_sb_get(nm, ov_map);
            xa_air_rt_merge_ov_loop(tail(ovs), ov_map, xa_sb_put(nm, true, seen), cons((if h.is_none() { f } else { tail(h) }), acc))
        }
    }
}

/// Merges two routine lists by name so later runtime waves cleanly override earlier core stubs.
pub fn xa_air_rt_merge_routines(base_routines: Val, override_routines: Val) -> Val {
    if override_routines.is_none() {
        base_routines
    } else {
        let ov_map = xa_air_rt_build_ov_map(override_routines, HashMap::new());
        let r0 = xa_air_rt_merge_base_loop(base_routines, ov_map, HashMap::new(), None);
        xa_air_rt_merge_ov_loop(override_routines, ov_map, head(r0), tail(r0))
    }
}

/// Merges raw routine layers, keeping the pairwise semantics for an explicitly supplied base list.
pub fn xa_air_rt_merge_routine_groups(routine_lists: Val, acc: Val) -> Val {
    if routine_lists.is_none() {
        acc
    } else if acc.is_none() {
        xa_air_rt_merge_routine_groups_indexed(routine_lists)
    } else {
        xa_air_rt_merge_routine_groups(tail(routine_lists), xa_air_rt_merge_routines(acc, head(routine_lists)))
    }
}

/// Flattens nested lists of static (data ...) forms from all runtime waves into a single list.
pub fn xa_air_rt_flatten_data(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        if x.is_none() {
            xa_air_rt_flatten_data(tail(xs), acc)
        } else if (pairp(x) && (xa_air_rt_kw_str(head(x)) == "data")) {
            xa_air_rt_flatten_data(tail(xs), cons(x, acc))
        } else if pairp(x) {
            xa_air_rt_flatten_data(tail(xs), xa_rev_prepend(x, acc))
        } else {
            panic!("{}", "xa-air-rt: invalid data-list item");
        }
    }
}

/// Flattens wave data, merges layered routine groups by name, and lowers them as one privileged AIR-L module.
pub fn xa_air_rt_lower_mod_groups(mod_name: Val, target: Val, data_list: Val, routine_lists: Val) -> Val {
    let dlist = xa_air_rt_flatten_data(data_list, None);
    let routines = xa_air_rt_merge_routine_groups(routine_lists, None);
    let forms = xa_append_fast(dlist, routines);
    xa_air_rt_lower_mod(mod_name, forms, target)
}

/// Returns M4a core portable runtime static (data ...) forms: formatting tokens, type names, and error messages.
pub fn xa_air_rt_core_data() -> Val {
    vec![
        vec![sym("data"), "rt_d_err_pfx", "string", "LispError: "],
        vec![sym("data"), "rt_d_bt_hdr", "string", "Backtrace:\n"],
        vec![sym("data"), "rt_d_bt_at", "string", "  at "],
        vec![sym("data"), "rt_d_nl", "string", "\n"],
        vec![sym("data"), "rt_d_sp", "string", " "],
        vec![sym("data"), "rt_d_dot", "string", " . "],
        vec![sym("data"), "rt_d_lparen", "string", "("],
        vec![sym("data"), "rt_d_rparen", "string", ")"],
        vec![sym("data"), "rt_d_vec_open", "string", "#("],
        vec![sym("data"), "rt_d_nil", "string", "nil"],
        vec![sym("data"), "rt_d_t", "string", "t"],
        vec![sym("data"), "rt_d_empty", "string", ""],
        vec![sym("data"), "rt_d_quote", "string", "\""],
        vec![sym("data"), "rt_d_esc_q", "string", "\\\""],
        vec![sym("data"), "rt_d_esc_bs", "string", "\\\\"],
        vec![sym("data"), "rt_d_clo_str", "string", "#<fn>"],
        vec![sym("data"), "rt_d_f64_str", "string", "#<f64>"],
        vec![sym("data"), "rt_d_big_str", "string", "#<bigint>"],
        vec![sym("data"), "rt_d_obj_str", "string", "#<obj>"],
        vec![sym("data"), "rt_d_msg_pair", "string", "Expected pair\n"],
        vec![sym("data"), "rt_d_msg_not_num", "string", "Expected integer\n"],
        vec![sym("data"), "rt_d_msg_not_str", "string", "Expected string\n"],
        vec![sym("data"), "rt_d_msg_not_vec", "string", "Expected vector\n"],
        vec![sym("data"), "rt_d_msg_div_zero", "string", "Division by zero\n"],
        vec![sym("data"), "rt_d_msg_oob", "string", "Index out of bounds\n"],
        vec![
            sym("data"),
            "rt_d_msg_str_big",
            "string",
            "String length limit exceeded (limit 67108864 bytes)\n"
        ],
        vec![sym("data"), "rt_d_msg_arity", "string", "Arity mismatch\n"],
        vec![sym("data"), "rt_d_msg_notfn", "string", "Not callable\n"],
        vec![
            sym("data"),
            "rt_d_msg_gc_oom",
            "string",
            "Out of memory: heap size limit exceeded or cannot map more heap\n"
        ],
        vec![sym("data"), "rt_d_msg_stk_ovf", "string", "Stack overflow\n"],
        vec![sym("data"), "rt_d_msg_append_arg", "string", "append expects lists, got "],
        vec![sym("data"), "rt_d_type_nil", "string", "nil"],
        vec![sym("data"), "rt_d_type_int", "string", "integer"],
        vec![sym("data"), "rt_d_type_pair", "string", "pair"],
        vec![sym("data"), "rt_d_type_str", "string", "string"],
        vec![sym("data"), "rt_d_type_sym", "string", "symbol"],
        vec![sym("data"), "rt_d_type_fn", "string", "function"],
        vec![sym("data"), "rt_d_type_obj", "string", "object"],
        vec![sym("data"), "rt_d_type_vec", "string", "vec"],
        vec![sym("data"), "rt_d_type_f32v", "string", "f32-vec"],
        vec![sym("data"), "rt_d_type_i64v", "string", "i64-vec"],
        vec![sym("data"), "rt_d_type_map", "string", "map"],
        vec![sym("data"), "rt_d_type_i32v", "string", "i32-vec"],
        vec![sym("data"), "rt_d_type_slice", "string", "slice"],
        vec![sym("data"), "rt_d_type_strbuf", "string", "strbuf"],
        vec![sym("data"), "rt_d_type_f64", "string", "f64"],
        vec![sym("data"), "rt_d_type_u8v", "string", "u8-vec"],
        vec![sym("data"), "rt_d_type_f64v", "string", "f64-vec"],
        vec![sym("data"), "rt_d_type_pid", "string", "pid"],
        vec![sym("data"), "rt_d_type_struct", "string", "struct"],
        vec![sym("data"), "rt_d_msg_user", "string", "Runtime error"],
        vec![sym("data"), "rt_d_msg_error", "string", "error"],
        vec![sym("data"), "rt_d_msg_type", "string", "Runtime type error\n"],
        vec![
            sym("data"),
            "rt_d_msg_i64raw_ovf",
            "string",
            "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\n"
        ],
        vec![
            sym("data"),
            "rt_d_msg_i64ovf",
            "string",
            "i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\n"
        ],
        vec![sym("data"), "rt_d_msg_i64ty_pair", "string", "Type error: expected i64, got pair\n"],
        vec![sym("data"), "rt_d_msg_i64ty_str", "string", "Type error: expected i64, got string\n"],
        vec![sym("data"), "rt_d_msg_i64ty_sym", "string", "Type error: expected i64, got symbol\n"],
        vec![sym("data"), "rt_d_msg_i64ty_fn", "string", "Type error: expected i64, got function\n"],
        vec![sym("data"), "rt_d_msg_i64ty_vec", "string", "Type error: expected i64, got vec\n"],
        vec![sym("data"), "rt_d_msg_i64ty_f32v", "string", "Type error: expected i64, got f32-vec\n"],
        vec![sym("data"), "rt_d_msg_i64ty_i64v", "string", "Type error: expected i64, got i64-vec\n"],
        vec![sym("data"), "rt_d_msg_i64ty_map", "string", "Type error: expected i64, got map\n"],
        vec![sym("data"), "rt_d_msg_i64ty_i32v", "string", "Type error: expected i64, got i32-vec\n"],
        vec![sym("data"), "rt_d_msg_i64ty_slice", "string", "Type error: expected i64, got slice\n"],
        vec![sym("data"), "rt_d_msg_i64ty_f64", "string", "Type error: expected i64, got f64\n"],
        vec![sym("data"), "rt_d_msg_i64ty_u8v", "string", "Type error: expected i64, got u8-vec\n"],
        vec![sym("data"), "rt_d_msg_i64ty_f64v", "string", "Type error: expected i64, got f64-vec\n"],
        vec![sym("data"), "rt_d_msg_i64ty_pid", "string", "Type error: expected i64, got pid\n"],
        vec![sym("data"), "rt_d_msg_i64ty_struct", "string", "Type error: expected i64, got struct\n"],
        vec![sym("data"), "rt_d_msg_i64ty_obj", "string", "Type error: expected i64, got object\n"],
        vec![sym("data"), "rt_d_msg_i64ty_nil", "string", "Type error: expected i64, got nil\n"],
        vec![sym("data"), "rt_d_msg_i64ty_int", "string", "Type error: expected i64, got integer\n"],
        vec![sym("data"), "rt_d_ar_pfx", "string", "Arity mismatch: "],
        vec![sym("data"), "rt_d_ar_expects", "string", " expects "],
        vec![sym("data"), "rt_d_ar_arg", "string", " argument"],
        vec![sym("data"), "rt_d_ar_s", "string", "s"],
        vec![sym("data"), "rt_d_ar_got", "string", ", got "],
        vec![sym("data"), "rt_d_msg_sb_cap", "string", "Capability violation"],
        vec![sym("data"), "rt_d_msg_fuel", "string", "Sandbox fuel exhausted"],
        vec![sym("data"), "rt_d_msg_catch_depth", "string", "Catch-return nesting depth exceeded"],
        vec![sym("data"), "rt_d_efs_sapp", "string", "string-append expects strings, got "],
        vec![sym("data"), "rt_d_ef_len", "string", "len expects str, vec, map, slice, or list, got "],
        vec![sym("data"), "rt_d_ef_at", "string", "at expects str, list, vec, typed vec, or slice, got "],
        vec![sym("data"), "rt_d_ef_put", "string", "put expects vec, typed vec, f64-vec, or map, got "],
        vec![sym("data"), "rt_d_ef_int", "string", "int expects integer, str, or f64, got "],
        vec![sym("data"), "rt_d_ef_sym", "string", "sym expects str, sym, or slice, got "],
        vec![sym("data"), "rt_d_ef_vref", "string", "vec-ref expects vec, got "],
        vec![sym("data"), "rt_d_ef_vset", "string", "vec-set expects vec, got "],
        vec![sym("data"), "rt_d_ef_f64", "string", "expected an f64 value, got "],
        vec![sym("data"), "rt_d_ef_f64v", "string", "f64-vec operation expects an f64-vec, got "],
        vec![sym("data"), "rt_d_ef_f32v", "string", "f32-vec operation expects an f32-vec, got "],
        vec![sym("data"), "rt_d_ef_i32v", "string", "i32-vec operation expects an i32-vec, got "],
        vec![sym("data"), "rt_d_ef_u8v", "string", "u8-vec operation expects a u8-vec, got "],
        vec![sym("data"), "rt_d_ef_i64v", "string", "i64-vec operation expects an i64-vec, got "],
        vec![
            sym("data"),
            "rt_d_ef_aplist",
            "string",
            "apply expects a proper list as its last argument, got "
        ],
        vec![sym("data"), "rt_d_ef_vsz1", "string", "Vector size out of range (valid sizes are 0 to "],
        vec![sym("data"), "rt_d_ef_vsz2", "string", " elements)\n"],
        vec![sym("data"), "rt_d_prof_hdr", "string", "PROFILE_TOP:\n"],
        vec![sym("data"), "rt_d_prof_at", "string", "  at "],
        vec![sym("data"), "rt_d_prof_calls", "string", " calls="],
        vec![sym("data"), "rt_d_prof_cyc", "string", " cycles="],
        vec![sym("data"), "rt_d_profj_hdr", "string", "{\"profile\":["],
        vec![sym("data"), "rt_d_profj_fn", "string", "{\"fn\":\""],
        vec![sym("data"), "rt_d_profj_calls", "string", "\",\"calls\":"],
        vec![sym("data"), "rt_d_profj_cyc", "string", ",\"cycles\":"],
        vec![sym("data"), "rt_d_profj_rbrace", "string", "}"],
        vec![sym("data"), "rt_d_profj_comma", "string", ","],
        vec![sym("data"), "rt_d_profj_end", "string", "]}\n"],
        vec![sym("data"), "rt_d_profj_esc_q", "string", "\\\""],
        vec![sym("data"), "rt_d_profj_esc_bs", "string", "\\\\"],
        vec![sym("data"), "rt_d_profj_ufffd", "string", "\\ufffd"],
        vec![sym("data"), "rt_d_env_profjson", "string", "ALIEN_PROFILE_JSON="],
        vec![sym("data"), "rt_d_env_gcstats", "string", "ALIEN_GC_STATS="]
    ]
}

/// Returns M4a core low-level write helpers, fatal/type/arity/OOB error traps, and stub GC/arena/i64 helpers.
pub fn xa_air_rt_core_io_err_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_write_all",
            vec![vec![sym("fd"), sym("i64")], vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("off"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("off"), sym("n")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sys"),
                                    sym("write"),
                                    sym("fd"),
                                    vec![sym("+"), sym("buf"), sym("off")],
                                    vec![sym("-"), sym("n"), sym("off")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rc"), -4],
                            vec![sym("continue")],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("rc"), 0],
                                vec![sym("break")],
                                vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_write_cstr",
            vec![vec![sym("fd"), sym("i64")], vec![sym("s"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("obj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]],
                    vec![sym("buf"), sym("i64"), vec![sym("+"), sym("obj"), 16]]
                ],
                vec![sym("call-void"), "rt_write_all", sym("fd"), sym("buf"), sym("slen")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_write_raw_cstr",
            vec![vec![sym("fd"), sym("i64")], vec![sym("p"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("n"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![
                        sym("!="),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p")], sym("n")]
                        ],
                        0
                    ],
                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                ],
                vec![sym("call-void"), "rt_write_all", sym("fd"), sym("p"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_bt_scan_tbl",
            vec![
                vec![sym("ret_addr"), sym("i64")],
                vec![sym("tbl"), sym("i64")],
                vec![sym("end_addr"), sym("i64")],
                vec![sym("best"), sym("ptr")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("tbl"), 0], vec![sym("u>="), sym("ret_addr"), sym("end_addr")]],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("best_start"), sym("i64"), vec![sym("load"), sym("i64"), sym("best"), 0]],
                    vec![sym("best_name"), sym("i64"), vec![sym("load"), sym("i64"), sym("best"), 8]],
                    vec![sym("cur"), sym("i64"), sym("tbl")]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("name"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![sym("clo"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("clo"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("fn_start"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("clo")], 8]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("u<"), sym("fn_start"), sym("ret_addr")],
                                        vec![sym("u>"), sym("fn_start"), sym("best_start")]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("best_start"), sym("fn_start")],
                                        vec![sym("set!"), sym("best_name"), sym("name")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("bar_va"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("bar_va"), 0],
                                        vec![sym("u<"), sym("bar_va"), sym("ret_addr")],
                                        vec![sym("u>"), sym("bar_va"), sym("best_start")]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("best_start"), sym("bar_va")],
                                        vec![sym("set!"), sym("best_name"), 0]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 24]]
                ],
                vec![sym("store"), sym("i64"), sym("best"), 0, sym("best_start")],
                vec![sym("store"), sym("i64"), sym("best"), 8, sym("best_name")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_bt_scan_any",
            vec![
                vec![sym("ret_addr"), sym("i64")],
                vec![sym("tbl"), sym("i64")],
                vec![sym("end_addr"), sym("i64")],
                vec![sym("best"), sym("ptr")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("tbl"), 0], vec![sym("u>="), sym("ret_addr"), sym("end_addr")]],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), sym("tbl")]],
                vec![
                    sym("while"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], 0],
                    vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 24]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8], 1112817986],
                    vec![
                        sym("tailcall"),
                        "rt_bt_scan_tbl",
                        sym("ret_addr"),
                        vec![sym("+"), sym("cur"), 24],
                        sym("end_addr"),
                        sym("best")
                    ],
                    vec![sym("tailcall"), "rt_bt_scan_tbl", sym("ret_addr"), sym("tbl"), sym("end_addr"), sym("best")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_print_backtrace",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("fp"), sym("i64"), vec![sym("fp-get")]],
                    vec![sym("depth"), sym("i64"), 0],
                    vec![sym("printed"), sym("i64"), 0],
                    vec![sym("steps"), sym("i64"), 0],
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![sym("aot_exp"), sym("i64"), vec![sym("sym-addr"), "xa_exports_table"]],
                    vec![sym("aot_end"), sym("i64"), vec![sym("sym-addr"), "xa_init_program"]],
                    vec![sym("best"), sym("ptr"), vec![sym("alloca"), 16]]
                ],
                vec![
                    sym("while"),
                    vec![
                        sym("and"),
                        vec![sym("u>="), sym("fp"), 4096],
                        vec![sym("=="), vec![sym("and"), sym("fp"), 7], 0],
                        vec![sym("<"), sym("depth"), 24],
                        vec![sym("<"), sym("steps"), 4096]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ret_addr"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 8]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), sym("best"), 0, 0],
                        vec![sym("store"), sym("i64"), sym("best"), 8, 0],
                        vec![
                            sym("call-void"),
                            "rt_bt_scan_any",
                            sym("ret_addr"),
                            sym("aot_exp"),
                            sym("aot_end"),
                            sym("best")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("tc"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("jit_exp"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 296]], 0]
                                    ],
                                    vec![
                                        sym("jit_end"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 304]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("jit_exp"), 0],
                                    vec![
                                        sym("call-void"),
                                        "rt_bt_scan_any",
                                        sym("ret_addr"),
                                        sym("jit_exp"),
                                        sym("jit_end"),
                                        sym("best")
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("name"), sym("i64"), vec![sym("load"), sym("i64"), sym("best"), 8]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("name"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("printed"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("printed"), 1],
                                            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_bt_hdr"]]
                                        ]
                                    ],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_bt_at"]],
                                    vec![sym("call-void"), "rt_write_raw_cstr", 2, sym("name")],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_nl"]],
                                    vec![sym("set!"), sym("depth"), vec![sym("+"), sym("depth"), 1]]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("prev_fp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("u<="), sym("prev_fp"), sym("fp")],
                                    vec![sym("u>"), vec![sym("-"), sym("prev_fp"), sym("fp")], 16777216],
                                    vec![sym("!="), vec![sym("and"), sym("prev_fp"), 7], 0]
                                ],
                                vec![sym("break")]
                            ],
                            vec![sym("set!"), sym("fp"), sym("prev_fp")],
                            vec![sym("set!"), sym("steps"), vec![sym("+"), sym("steps"), 1]]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("printed")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fatal_nl",
            vec![vec![sym("msg"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("obj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("msg")], 2]],
                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("obj")], vec![sym("+"), 15, sym("n")]]
                            ],
                            10
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_nl"]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fatal_str",
            vec![vec![sym("msg"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_err_pfx"]],
            vec![sym("call-void"), "rt_write_cstr", 2, sym("msg")],
            vec![sym("call-void"), "rt_fatal_nl", sym("msg")],
            vec![sym("call-void"), "rt_print_backtrace"],
            vec![sym("sys-void"), sym("exit_group"), 1],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_type_name",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("word"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("tag"), sym("i64"), vec![sym("and"), sym("word"), 7]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("tag"), 0], vec![sym("=="), sym("tag"), 6]],
                    vec![sym("ret"), vec![sym("data"), "rt_d_type_int"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tag"), 1],
                    vec![sym("ret"), vec![sym("data"), "rt_d_type_pair"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tag"), 2],
                    vec![sym("ret"), vec![sym("data"), "rt_d_type_str"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tag"), 3],
                    vec![sym("ret"), vec![sym("data"), "rt_d_type_sym"]]
                ],
                vec![sym("if"), vec![sym("=="), sym("tag"), 4], vec![sym("ret"), vec![sym("data"), "rt_d_type_fn"]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tag"), 5],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("kind"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("word"), 5]], 0],
                                    248
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 104],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_vec"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 88],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_f32v"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 136],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_i64v"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 168],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_map"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 184],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_i32v"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 200],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_slice"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 208],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_strbuf"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 216],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_f64"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 248],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_u8v"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 56],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_f64v"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 72],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_pid"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("kind"), 120], vec![sym("=="), sym("kind"), 152]],
                            vec![sym("ret"), vec![sym("data"), "rt_d_type_struct"]]
                        ],
                        vec![sym("ret"), vec![sym("data"), "rt_d_type_obj"]]
                    ]
                ],
                vec![sym("ret"), vec![sym("data"), "rt_d_type_nil"]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_err_pair",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_pair"]]
        ],
        vec![
            sym("routine"),
            "rt_err_pair_val",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_err_pair"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_err_not_num",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_not_num"]]
        ],
        vec![
            sym("routine"),
            "rt_err_not_str",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_not_str"]]
        ],
        vec![
            sym("routine"),
            "rt_err_not_vec",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_not_vec"]]
        ],
        vec![
            sym("routine"),
            "rt_div_zero",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_div_zero"]]
        ],
        vec![
            sym("routine"),
            "rt_prim_oob",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_oob"]]
        ],
        vec![
            sym("routine"),
            "rt_prim_oob_val",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_prim_oob"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_err_str_big",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_str_big"]]
        ],
        vec![
            sym("routine"),
            "rt_err_str_big_val",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_err_str_big"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_err_arity",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_arity"]]
        ],
        vec![
            sym("routine"),
            "rt_err_notfn",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_notfn"]]
        ],
        vec![
            sym("routine"),
            "rt_gc_oom",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_gc_oom"]]
        ],
        vec![
            sym("routine"),
            "rt_sb_stack_err",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_stk_ovf"]]
        ],
        vec![
            sym("routine"),
            "rt_err_user",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_user"]]
        ],
        vec![
            sym("routine"),
            "rt_err_type",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_type"]]
        ],
        vec![
            sym("routine"),
            "rt_err_type_val",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_err_type"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_err_not_str_val",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_err_not_str"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_err_not_num_val",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_err_not_num"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_err_i64raw_ovf",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_i64raw_ovf"]]
        ],
        vec![
            sym("routine"),
            "rt_err_i64_msg",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 6],
                    vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ovf"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 0],
                    vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_int"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 1],
                    vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_pair"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 2],
                    vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_str"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 3],
                    vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_sym"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 4],
                    vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_fn"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sub"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                    248
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 104],
                            vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_vec"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 88],
                            vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_f32v"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 136],
                            vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_i64v"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 168],
                            vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_map"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 184],
                            vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_i32v"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 200],
                            vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_slice"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 216],
                            vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_f64"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 248],
                            vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_u8v"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 56],
                            vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_f64v"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 72],
                            vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_pid"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("sub"), 120], vec![sym("=="), sym("sub"), 152]],
                            vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_struct"]]
                        ],
                        vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_obj"]]
                    ]
                ],
                vec![sym("ret"), vec![sym("data"), "rt_d_msg_i64ty_nil"]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_err_i64_val",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("call"), "rt_err_i64_msg", sym("w")]]
        ],
        vec![
            sym("routine"),
            "rt_sb_cap_err",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_sb_cap"]]
        ],
        vec![
            sym("routine"),
            "rt_sandbox_fuel_err",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_fuel"]]
        ],
        vec![
            sym("routine"),
            "rt_sb_charge",
            vec![vec![sym("cost"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0],
                        2
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cur"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("cur"), sym("cost")],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0, -1],
                                vec![sym("call-void"), "rt_sandbox_fuel_err"],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]],
                            0,
                            vec![sym("-"), sym("cur"), sym("cost")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_err_catch_depth",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_msg_catch_depth"]]
        ],
        vec![
            sym("routine"),
            "rt_rem_slot",
            vec![vec![sym("slot_addr"), sym("i64")], vec![sym("vw"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_arena_unwind_to",
            vec![vec![sym("fp"), sym("i64")], vec![sym("cb"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_val_to_i64",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
                ],
                vec![sym("ret"), vec![sym("sar"), sym("w"), 3]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_val_to_raw_i64",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_val_to_i64", sym("x")]
        ],
        vec![
            sym("routine"),
            "rt_i64_to_val",
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("s"), sym("i64"), vec![sym("shl"), sym("x"), 3]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("sar"), sym("s"), 3], sym("x")],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_i64raw_ovf"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), sym("s")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_err_expects",
            vec![vec![sym("pfx"), sym("val")], vec![sym("w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noreturn")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ty"), sym("val"), vec![sym("call"), "rt_type_name", vec![sym("i64->val"), sym("w")]]],
                    vec![sym("m1"), sym("val"), vec![sym("call"), "rt_str_append2", sym("pfx"), sym("ty")]],
                    vec![
                        sym("m2"),
                        sym("val"),
                        vec![sym("call"), "rt_str_append2", sym("m1"), vec![sym("data"), "rt_d_nl"]]
                    ]
                ],
                vec![sym("tailcall"), "rt_fatal_str", sym("m2")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_clo_name_in_table",
            vec![vec![sym("w"), sym("i64")], vec![sym("tbl"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), sym("tbl")]],
                vec![sym("if"), vec![sym("=="), sym("cur"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("while"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8], 4],
                            sym("w")
                        ],
                        vec![sym("ret"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 24]]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_clo_name",
            vec![vec![sym("clo"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("clo")]],
                    vec![
                        sym("name"),
                        sym("i64"),
                        vec![sym("call"), "rt_clo_name_in_table", sym("w"), vec![sym("sym-addr"), "xa_exports_table"]]
                    ],
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("=="), sym("name"), 0], vec![sym("!="), sym("tc"), 0]],
                    vec![
                        sym("progn"),
                        vec![
                            sym("set!"),
                            sym("name"),
                            vec![
                                sym("call"),
                                "rt_clo_name_in_table",
                                sym("w"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 296]], 0]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("node"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 400]], 0]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("and"), vec![sym("=="), sym("name"), 0], vec![sym("!="), sym("node"), 0]],
                                vec![
                                    sym("set!"),
                                    sym("name"),
                                    vec![
                                        sym("call"),
                                        "rt_clo_name_in_table",
                                        sym("w"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("node"), 33554376]], 0]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("node"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("node"), 33554424]], 0]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("nm"), sym("val"), vec![sym("data"), "rt_d_type_fn"]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("name"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name")], sym("n")]
                                    ],
                                    0
                                ],
                                vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("n"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("nm"), vec![sym("call"), "rt_str_alloc", sym("n")]],
                                    vec![
                                        sym("memcpy"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nm")], 2], 16]],
                                        vec![sym("i64->ptr"), sym("name")],
                                        sym("n")
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("nm")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_err_arity_clo",
            vec![vec![sym("clo"), sym("val")], vec![sym("got"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noreturn")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("clo")]],
                    vec![
                        sym("ar"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), 12]], 0]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("nm"), sym("val"), vec![sym("call"), "rt_clo_name", sym("clo")]]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("m1"),
                                sym("val"),
                                vec![sym("call"), "rt_str_append2", vec![sym("data"), "rt_d_ar_pfx"], sym("nm")]
                            ],
                            vec![
                                sym("m2"),
                                sym("val"),
                                vec![sym("call"), "rt_str_append2", sym("m1"), vec![sym("data"), "rt_d_ar_expects"]]
                            ],
                            vec![
                                sym("m3"),
                                sym("val"),
                                vec![
                                    sym("call"),
                                    "rt_str_append2",
                                    sym("m2"),
                                    vec![sym("call"), "rt_b_number_to_string", vec![sym("fix-word"), vec![sym("shl"), sym("ar"), 3]]]
                                ]
                            ],
                            vec![
                                sym("m4"),
                                sym("val"),
                                vec![sym("call"), "rt_str_append2", sym("m3"), vec![sym("data"), "rt_d_ar_arg"]]
                            ],
                            vec![
                                sym("m5"),
                                sym("val"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("ar"), 1],
                                    sym("m4"),
                                    vec![sym("call"), "rt_str_append2", sym("m4"), vec![sym("data"), "rt_d_ar_s"]]
                                ]
                            ],
                            vec![
                                sym("m6"),
                                sym("val"),
                                vec![sym("call"), "rt_str_append2", sym("m5"), vec![sym("data"), "rt_d_ar_got"]]
                            ],
                            vec![
                                sym("m7"),
                                sym("val"),
                                vec![
                                    sym("call"),
                                    "rt_str_append2",
                                    sym("m6"),
                                    vec![sym("call"), "rt_b_number_to_string", vec![sym("fix-word"), vec![sym("shl"), sym("got"), 3]]]
                                ]
                            ],
                            vec![
                                sym("m8"),
                                sym("val"),
                                vec![sym("call"), "rt_str_append2", sym("m7"), vec![sym("data"), "rt_d_nl"]]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_fatal_str", sym("m8")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_err_len_type",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noreturn")],
            vec![
                sym("tailcall"),
                "rt_err_expects",
                vec![sym("data"), "rt_d_ef_len"],
                vec![sym("val->i64"), sym("x")]
            ]
        ]
    ]
}

/// Returns M4a core noguard copying-GC routines (rt_alloc, rt_alloc_slow, copy, scan, sweep, run, grow_for).
pub fn xa_air_rt_core_gc_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_alloc",
            vec![vec![sym("nbytes"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u>"), vec![sym("-"), sym("nbytes"), 1], 536870911],
                vec![sym("tailcall"), "rt_alloc_slow", sym("nbytes")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sz"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("nbytes"), 7], -8]],
                    vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                    vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("sz")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]],
                    vec![sym("progn"), vec![sym("hp-set"), sym("nxt")], vec![sym("ret"), sym("cur")]],
                    vec![sym("tailcall"), "rt_alloc_slow", sym("sz")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_alloc_slow",
            vec![vec![sym("nbytes"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u>"), sym("nbytes"), 536870912],
                vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("sz"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("nbytes"), 0],
                            8,
                            vec![sym("and"), vec![sym("+"), sym("nbytes"), 7], -8]
                        ]
                    ],
                    vec![sym("p"), sym("i64"), vec![sym("hp-get")]],
                    vec![sym("np"), sym("i64"), vec![sym("+"), sym("p"), sym("sz")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("not"),
                        vec![
                            sym("and"),
                            vec![sym("u>="), sym("np"), sym("p")],
                            vec![sym("u<="), sym("np"), vec![sym("hl-get")]]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_gc_entry"],
                        vec![sym("set!"), sym("p"), vec![sym("hp-get")]],
                        vec![sym("set!"), sym("np"), vec![sym("+"), sym("p"), sym("sz")]],
                        vec![
                            sym("if"),
                            vec![
                                sym("not"),
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), sym("np"), sym("p")],
                                    vec![sym("u<="), sym("np"), vec![sym("hl-get")]]
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_gc_grow_for", sym("sz")],
                                vec![sym("set!"), sym("p"), vec![sym("hp-get")]],
                                vec![sym("set!"), sym("np"), vec![sym("+"), sym("p"), sym("sz")]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("not"),
                                        vec![
                                            sym("and"),
                                            vec![sym("u>="), sym("np"), sym("p")],
                                            vec![sym("u<="), sym("np"), vec![sym("hl-get")]]
                                        ]
                                    ],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), 0]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("hp-set"), sym("np")],
                vec![sym("ret"), sym("p")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_gc_copy",
            vec![
                vec![sym("v"), sym("i64")],
                vec![sym("from_s"), sym("i64")],
                vec![sym("from_e"), sym("i64")],
                vec![sym("to_ptr_slot"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("v"), 7]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("tg"), 0], vec![sym("=="), sym("v"), 7]],
                    vec![sym("ret"), sym("v")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("obj"), sym("i64"), vec![sym("and"), sym("v"), -8]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u<"), sym("obj"), sym("from_s")],
                            vec![sym("u>="), sym("obj"), sym("from_e")]
                        ],
                        vec![sym("ret"), sym("v")]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("obj")]],
                            vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                            vec![sym("ret"), vec![sym("or"), vec![sym("-"), sym("hdr"), 1], sym("tg")]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("totb"), sym("i64"), vec![sym("shr"), sym("hdr"), 8]],
                                vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("to_ptr_slot")]],
                                vec![sym("dst"), sym("i64"), vec![sym("load"), sym("i64"), sym("tp"), 0]],
                                vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("dst")]]
                            ],
                            vec![sym("store"), sym("i64"), sym("tp"), 0, vec![sym("+"), sym("dst"), sym("totb")]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("totb"), 24],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), sym("dp"), 0, sym("hdr")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 8, vec![sym("load"), sym("i64"), sym("op"), 8]],
                                    vec![sym("store"), sym("i64"), sym("dp"), 16, vec![sym("load"), sym("i64"), sym("op"), 16]]
                                ],
                                vec![sym("memcpy"), sym("dp"), sym("op"), sym("totb")]
                            ],
                            vec![sym("store"), sym("i64"), sym("op"), 0, vec![sym("or"), sym("dst"), 1]],
                            vec![sym("ret"), vec![sym("or"), sym("dst"), sym("tg")]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_gc_scan_range",
            vec![
                vec![sym("start_i"), sym("i64")],
                vec![sym("end_i"), sym("i64")],
                vec![sym("from_s"), sym("i64")],
                vec![sym("from_e"), sym("i64")],
                vec![sym("to_ptr_slot"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), sym("start_i")]],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("cur"), sym("end_i")],
                    vec![
                        sym("let"),
                        vec![vec![sym("old_v"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("and"), sym("old_v"), 7], 0],
                                vec![sym("!="), sym("old_v"), 7]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("new_v"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_gc_copy", sym("old_v"), sym("from_s"), sym("from_e"), sym("to_ptr_slot")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("new_v"), sym("old_v")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("new_v")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 8]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_gc_scan_obj",
            vec![
                vec![sym("p"), sym("i64")],
                vec![sym("from_s"), sym("i64")],
                vec![sym("from_e"), sym("i64")],
                vec![sym("to_ptr_slot"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 0]],
                    vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]],
                    vec![sym("totb"), sym("i64"), vec![sym("shr"), sym("hdr"), 8]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sub"), 8],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("a"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 8]],
                            vec![sym("b"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 16]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), vec![sym("and"), sym("a"), 7], 0], vec![sym("!="), sym("a"), 7]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("na"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_gc_copy", sym("a"), sym("from_s"), sym("from_e"), sym("to_ptr_slot")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("na"), sym("a")],
                                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("na")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), vec![sym("and"), sym("b"), 7], 0], vec![sym("!="), sym("b"), 7]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("nb"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_gc_copy", sym("b"), sym("from_s"), sym("from_e"), sym("to_ptr_slot")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("nb"), sym("b")],
                                    vec![sym("store"), sym("i64"), sym("pp"), 16, sym("nb")]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("+"), sym("p"), 24]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("next"), sym("i64"), vec![sym("+"), sym("p"), sym("totb")]]],
                    vec![sym("if"), vec![sym("=="), sym("sub"), 16], vec![sym("ret"), sym("next")]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 104],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 8]]],
                            vec![
                                sym("call-void"),
                                "rt_gc_scan_range",
                                vec![sym("+"), sym("p"), 16],
                                vec![sym("+"), sym("p"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                                sym("from_s"),
                                sym("from_e"),
                                sym("to_ptr_slot")
                            ],
                            vec![sym("ret"), sym("next")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 32],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_gc_scan_range",
                                vec![sym("+"), sym("p"), 32],
                                sym("next"),
                                sym("from_s"),
                                sym("from_e"),
                                sym("to_ptr_slot")
                            ],
                            vec![sym("ret"), sym("next")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("shr"), 38305832, vec![sym("shr"), sym("sub"), 3]], 1], 0],
                        vec![
                            sym("call-void"),
                            "rt_gc_scan_range",
                            vec![sym("+"), sym("p"), 8],
                            vec![sym("+"), sym("p"), 16],
                            sym("from_s"),
                            sym("from_e"),
                            sym("to_ptr_slot")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 168],
                            vec![
                                sym("call-void"),
                                "rt_gc_scan_range",
                                vec![sym("+"), sym("p"), 16],
                                vec![sym("+"), sym("p"), 24],
                                sym("from_s"),
                                sym("from_e"),
                                sym("to_ptr_slot")
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sub"), 232],
                                vec![
                                    sym("call-void"),
                                    "rt_gc_scan_range",
                                    vec![sym("+"), sym("p"), 16],
                                    sym("next"),
                                    sym("from_s"),
                                    sym("from_e"),
                                    sym("to_ptr_slot")
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("next")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_gc_sweep_syms",
            vec![vec![sym("tc"), sym("i64")], vec![sym("from_s"), sym("i64")], vec![sym("from_e"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("prev_addr"), sym("i64"), vec![sym("+"), sym("tc"), 104]],
                    vec![sym("cur"), sym("i64"), vec![sym("tc-load"), sym("weak-sym-head")]]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("nxt"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 24]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("u>="), sym("cur"), sym("from_s")],
                                vec![sym("u<"), sym("cur"), sym("from_e")]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("moved"), sym("i64"), vec![sym("-"), sym("hdr"), 1]]],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev_addr")], 0, sym("moved")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("moved"), 24]],
                                            0,
                                            sym("nxt")
                                        ],
                                        vec![sym("set!"), sym("prev_addr"), vec![sym("+"), sym("moved"), 24]]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev_addr")], 0, sym("nxt")]
                                ]
                            ],
                            vec![sym("set!"), sym("prev_addr"), vec![sym("+"), sym("cur"), 24]]
                        ],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_gc_run",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![sym("from_s"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("from_e"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("sz0"), sym("i64"), vec![sym("tc-load"), sym("nursery-size")]],
                    vec![
                        sym("sz"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sz0"), 0],
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("from_e"), sym("from_s")],
                                vec![sym("-"), sym("from_e"), sym("from_s")],
                                65536
                            ],
                            sym("sz0")
                        ]
                    ],
                    vec![sym("to_s"), sym("i64"), vec![sym("tc-load"), sym("old-alt-start")]],
                    vec![sym("to_e"), sym("i64"), vec![sym("tc-load"), sym("old-alt-end")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("to_s"), 0],
                        vec![sym("u<"), vec![sym("-"), sym("to_e"), sym("to_s")], sym("sz")]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("to_s"), 0], vec![sym("u>"), sym("to_e"), sym("to_s")]],
                            vec![sym("sys-void"), sym("munmap"), sym("to_s"), vec![sym("-"), sym("to_e"), sym("to_s")]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                            ],
                            vec![sym("set!"), sym("to_s"), sym("m")],
                            vec![sym("set!"), sym("to_e"), vec![sym("+"), sym("m"), sym("sz")]]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("to_slot"), sym("i64"), vec![sym("+"), sym("tc"), 56]]],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("to_slot")], 0, sym("to_s")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("from_s"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("let"),
                                vec![vec![sym("cur_fp"), sym("i64"), vec![sym("fp-get")]]],
                                vec![
                                    sym("while"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("cur_fp"), 0],
                                        vec![sym("=="), vec![sym("and"), sym("cur_fp"), 7], 0]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("nslots"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur_fp"), 8]], 0]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym(">"), sym("nslots"), 0], vec![sym("<"), sym("nslots"), 65536]],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("s_beg"),
                                                        sym("i64"),
                                                        vec![sym("-"), sym("cur_fp"), vec![sym("*"), vec![sym("+"), sym("nslots"), 1], 8]]
                                                    ],
                                                    vec![sym("s_end"), sym("i64"), vec![sym("-"), sym("cur_fp"), 8]]
                                                ],
                                                vec![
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
                                    vec![
                                        sym("set!"),
                                        sym("cur_fp"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_fp")], 0]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("seg"), sym("i64"), vec![sym("tc-load"), sym("ffi-saved-fp")]]],
                                vec![
                                    sym("while"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("seg"), 0],
                                        vec![sym("=="), vec![sym("and"), sym("seg"), 7], 0]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("sfp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("seg")], 8]]],
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("sfp"), 0],
                                                vec![sym("=="), vec![sym("and"), sym("sfp"), 7], 0]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("nslots"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("sfp"), 8]], 0]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym(">"), sym("nslots"), 0], vec![sym("<"), sym("nslots"), 65536]],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("s_beg"),
                                                                sym("i64"),
                                                                vec![sym("-"), sym("sfp"), vec![sym("*"), vec![sym("+"), sym("nslots"), 1], 8]]
                                                            ],
                                                            vec![sym("s_end"), sym("i64"), vec![sym("-"), sym("sfp"), 8]]
                                                        ],
                                                        vec![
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
                                            vec![sym("set!"), sym("sfp"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sfp")], 0]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("seg"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("seg")], 0]]
                                ]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_gc_scan_range",
                                vec![sym("+"), sym("tc"), 232],
                                vec![sym("+"), sym("tc"), 264],
                                sym("from_s"),
                                sym("from_e"),
                                sym("to_slot")
                            ],
                            vec![
                                sym("call-void"),
                                "rt_gc_scan_range",
                                vec![sym("+"), sym("tc"), 65480],
                                vec![sym("+"), sym("tc"), 65488],
                                sym("from_s"),
                                sym("from_e"),
                                sym("to_slot")
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("jrs"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 280]], 0]
                                    ],
                                    vec![
                                        sym("jre"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 288]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("jrs"), 0], vec![sym("u<"), sym("jrs"), sym("jre")]],
                                    vec![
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
                            vec![
                                sym("let"),
                                vec![vec![sym("eargc"), sym("i64"), vec![sym("tc-load"), sym("extra-argc")]]],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("eargc"), 0],
                                    vec![
                                        sym("call-void"),
                                        "rt_gc_scan_range",
                                        vec![sym("+"), sym("tc"), 512],
                                        vec![sym("+"), sym("tc"), vec![sym("+"), 512, vec![sym("*"), sym("eargc"), 8]]],
                                        sym("from_s"),
                                        sym("from_e"),
                                        sym("to_slot")
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("scan"), sym("i64"), sym("to_s")]],
                                vec![
                                    sym("while"),
                                    vec![
                                        sym("u<"),
                                        sym("scan"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("to_slot")], 0]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("scan"),
                                        vec![sym("call"), "rt_gc_scan_obj", sym("scan"), sym("from_s"), sym("from_e"), sym("to_slot")]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_gc_sweep_syms", sym("tc"), sym("from_s"), sym("from_e")]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("new_hp"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("to_slot")], 0]
                            ]
                        ],
                        vec![sym("tc-store"), sym("nursery-start"), sym("to_s")],
                        vec![sym("tc-store"), sym("nursery-end"), sym("to_e")],
                        vec![sym("tc-store"), sym("nursery-size"), vec![sym("-"), sym("to_e"), sym("to_s")]],
                        vec![sym("tc-store"), sym("old-alt-start"), sym("from_s")],
                        vec![sym("tc-store"), sym("old-alt-end"), sym("from_e")],
                        vec![
                            sym("tc-store"),
                            sym("gc-minor-cnt"),
                            vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], 1]
                        ],
                        vec![sym("tc-store"), sym("gc-bytes-live"), vec![sym("-"), sym("new_hp"), sym("to_s")]],
                        vec![sym("hp-set"), sym("new_hp")],
                        vec![sym("hl-set"), sym("to_e")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_gc_grow_for",
            vec![vec![sym("nbytes"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("cur_s"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("cur_e"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("cur_hp"), sym("i64"), vec![sym("hp-get")]],
                    vec![
                        sym("live"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("cur_s"), 0], vec![sym("u>="), sym("cur_hp"), sym("cur_s")]],
                            vec![sym("-"), sym("cur_hp"), sym("cur_s")],
                            0
                        ]
                    ],
                    vec![sym("need"), sym("i64"), vec![sym("+"), sym("live"), sym("nbytes")]],
                    vec![
                        sym("cur_sz"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("cur_s"), 0], vec![sym("u>"), sym("cur_e"), sym("cur_s")]],
                            vec![sym("-"), sym("cur_e"), sym("cur_s")],
                            65536
                        ]
                    ],
                    vec![
                        sym("new_sz"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("u<"), sym("cur_sz"), 65536], 65536, sym("cur_sz")]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("new_sz"), sym("need")],
                    vec![
                        sym("if"),
                        vec![sym("u>="), sym("new_sz"), 2147483648],
                        vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                    ],
                    vec![sym("set!"), sym("new_sz"), vec![sym("shl"), sym("new_sz"), 1]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("alt_s"), sym("i64"), vec![sym("tc-load"), sym("old-alt-start")]],
                        vec![sym("alt_e"), sym("i64"), vec![sym("tc-load"), sym("old-alt-end")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("alt_s"), 0], vec![sym("u>"), sym("alt_e"), sym("alt_s")]],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]],
                            vec![sym("tc-store"), sym("old-alt-start"), 0],
                            vec![sym("tc-store"), sym("old-alt-end"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("new_sz"), 3, 34, -1, 0]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("cur_s"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("tc-store"), sym("nursery-start"), sym("m")],
                            vec![sym("tc-store"), sym("nursery-end"), vec![sym("+"), sym("m"), sym("new_sz")]],
                            vec![sym("tc-store"), sym("nursery-size"), sym("new_sz")],
                            vec![sym("hp-set"), sym("m")],
                            vec![sym("hl-set"), vec![sym("+"), sym("m"), sym("new_sz")]]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("tc-store"), sym("old-alt-start"), sym("m")],
                            vec![sym("tc-store"), sym("old-alt-end"), vec![sym("+"), sym("m"), sym("new_sz")]],
                            vec![sym("call-void"), "rt_gc_entry"]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Returns M4a core fixnum/variadic arithmetic, bitwise fx* ops, comparisons, eq, and type predicate routines.
pub fn xa_air_rt_core_num_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_add2",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wa"), sym("wb")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_sub2",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("-"), sym("wa"), sym("wb")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_mul2",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("*"), vec![sym("sar"), sym("wa"), 3], sym("wb")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_div2",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("wb"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_div_zero"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ax"), sym("i64"), vec![sym("sar"), sym("wa"), 3]],
                        vec![sym("bx"), sym("i64"), vec![sym("sar"), sym("wb"), 3]],
                        vec![sym("q"), sym("i64"), vec![sym("sdiv"), sym("ax"), sym("bx")]],
                        vec![sym("r"), sym("i64"), vec![sym("srem"), sym("ax"), sym("bx")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("r"), 0],
                            vec![sym("<"), vec![sym("xor"), sym("r"), sym("bx")], 0]
                        ],
                        vec![sym("set!"), sym("q"), vec![sym("-"), sym("q"), 1]]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("q"), 3]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_mod2",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("wb"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_div_zero"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ax"), sym("i64"), vec![sym("sar"), sym("wa"), 3]],
                        vec![sym("bx"), sym("i64"), vec![sym("sar"), sym("wb"), 3]],
                        vec![sym("r"), sym("i64"), vec![sym("srem"), sym("ax"), sym("bx")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("r"), 0],
                            vec![sym("<"), vec![sym("xor"), sym("r"), sym("bx")], 0]
                        ],
                        vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), sym("bx")]]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("r"), 3]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_lt",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("ret"),
                    vec![sym("if"), vec![sym("<"), sym("wa"), sym("wb")], vec![sym("true")], vec![None]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_gt",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("ret"),
                    vec![sym("if"), vec![sym(">"), sym("wa"), sym("wb")], vec![sym("true")], vec![None]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_le",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("ret"),
                    vec![sym("if"), vec![sym("<="), sym("wa"), sym("wb")], vec![sym("true")], vec![None]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_ge",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("ret"),
                    vec![sym("if"), vec![sym(">="), sym("wa"), sym("wb")], vec![sym("true")], vec![None]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_num_eq",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("ret"),
                    vec![sym("if"), vec![sym("=="), sym("wa"), sym("wb")], vec![sym("true")], vec![None]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_fx_add",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_add2", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_b_fx_sub",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_sub2", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_b_fx_mul",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_mul2", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_b_fx_div",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_div2", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_b_fx_mod",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_mod2", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_b_fx_lt",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_b_lt", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_b_fx_gt",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_b_gt", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_b_fx_le",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_b_le", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_b_fx_ge",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_b_ge", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_b_fx_eq",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_b_num_eq", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_b_fxand",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("tailcall"), "rt_err_not_num_val"]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("and"), sym("wa"), sym("wb")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_fxor",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("tailcall"), "rt_err_not_num_val"]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("wa"), sym("wb")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_fxxor",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("tailcall"), "rt_err_not_num_val"]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("xor"), sym("wa"), sym("wb")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_fxshl",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("tailcall"), "rt_err_not_num_val"]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("shl"), sym("wa"), vec![sym("sar"), sym("wb"), 3]]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_fxshr",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("tailcall"), "rt_err_not_num_val"]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("i64->val"),
                        vec![
                            sym("shl"),
                            vec![sym("sar"), vec![sym("sar"), sym("wa"), 3], vec![sym("sar"), sym("wb"), 3]],
                            3
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_numberp",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), vec![sym("val->i64"), sym("x")], 7]]],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("tg"), 0], vec![sym("=="), sym("tg"), 6]],
                        vec![sym("true")],
                        vec![None]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_null",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), vec![sym("entry"), "rt_b_not"]],
            vec![
                sym("ret"),
                vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("x")], 7], vec![sym("true")], vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_pairp",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("x")], 7], 1],
                    vec![sym("true")],
                    vec![None]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_symbolp",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("x")], 7], 3],
                    vec![sym("true")],
                    vec![None]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_stringp",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("x")], 7], 2],
                    vec![sym("true")],
                    vec![None]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_functionp",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("x")], 7], 4],
                    vec![sym("true")],
                    vec![None]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_vecp",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 5], vec![sym("ret"), vec![None]]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("sub"),
                            sym("i64"),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                248
                            ]
                        ]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("sub"), 104],
                                vec![sym("=="), sym("sub"), 120],
                                vec![sym("=="), sym("sub"), 152]
                            ],
                            vec![sym("true")],
                            vec![None]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_eq",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("val->i64"), sym("a")], vec![sym("val->i64"), sym("b")]],
                    vec![sym("true")],
                    vec![None]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_variadic_arg",
            vec![vec![sym("args"), sym("val")], vec![sym("argv"), sym("i64")], vec![sym("i"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("val->i64"), sym("args")], 7],
                vec![sym("ret"), vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]]
            ],
            vec![
                sym("ret"),
                vec![
                    sym("loadx"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("args")], 5]],
                    sym("i"),
                    8,
                    16
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_variadic_f64p",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 5], vec![sym("ret"), 0]],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                248
                            ],
                            216
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_add",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("acc"), sym("i64"), 0], vec![sym("i"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("argc")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("w"),
                                sym("i64"),
                                vec![sym("val->i64"), vec![sym("loadx"), sym("val"), sym("argv"), sym("i"), 8, 0]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("w"), 7], 0],
                            vec![
                                sym("tailcall"),
                                "rt_variadic_add",
                                vec![None],
                                sym("argc"),
                                vec![sym("ptr->i64"), sym("argv")]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("s"), sym("i64"), vec![sym("+"), sym("acc"), sym("w")]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("<"),
                                    vec![sym("and"), vec![sym("xor"), sym("s"), sym("acc")], vec![sym("xor"), sym("s"), sym("w")]],
                                    0
                                ],
                                vec![
                                    sym("tailcall"),
                                    "rt_variadic_add",
                                    vec![None],
                                    sym("argc"),
                                    vec![sym("ptr->i64"), sym("argv")]
                                ]
                            ],
                            vec![sym("set!"), sym("acc"), sym("s")],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), sym("acc")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_variadic_add",
            vec![vec![sym("args"), sym("val")], vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("av"), sym("i64"), sym("argv")],
                    vec![sym("acc"), sym("val"), vec![sym("i64->val"), 0]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("argc"), 2],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("a0"), sym("val"), vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 0]],
                            vec![sym("a1"), sym("val"), vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 1]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("call"), "rt_variadic_f64p", sym("a0")], 0],
                                vec![sym("!="), vec![sym("call"), "rt_variadic_f64p", sym("a1")], 0]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("facc"), sym("val"), vec![sym("call"), "rt_add2", sym("a0"), sym("a1")]],
                                    vec![sym("j"), sym("i64"), 2]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("j"), sym("argc")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("fe"), sym("val"), vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("call"), "rt_variadic_f64p", sym("fe")], 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("call-void"),
                                                    "rt_err_expects",
                                                    vec![sym("data"), "rt_d_ef_f64"],
                                                    vec![sym("val->i64"), sym("fe")]
                                                ],
                                                vec![sym("ret"), vec![None]]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("facc"), vec![sym("call"), "rt_add2", sym("facc"), sym("fe")]],
                                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                    ]
                                ],
                                vec![sym("ret"), sym("facc")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("argc")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("elem"),
                                sym("val"),
                                vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]
                            ]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_add2", sym("acc"), sym("elem")]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("ret"), sym("acc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_mul",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_variadic_mul",
                vec![None],
                sym("argc"),
                vec![sym("ptr->i64"), sym("argv")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_variadic_mul",
            vec![vec![sym("args"), sym("val")], vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("av"), sym("i64"), sym("argv")],
                    vec![sym("acc"), sym("val"), vec![sym("i64->val"), 8]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("argc"), 2],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("a0"), sym("val"), vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 0]],
                            vec![sym("a1"), sym("val"), vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 1]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("call"), "rt_variadic_f64p", sym("a0")], 0],
                                vec![sym("!="), vec![sym("call"), "rt_variadic_f64p", sym("a1")], 0]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("facc"), sym("val"), vec![sym("call"), "rt_mul2", sym("a0"), sym("a1")]],
                                    vec![sym("j"), sym("i64"), 2]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("j"), sym("argc")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("fe"), sym("val"), vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("call"), "rt_variadic_f64p", sym("fe")], 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("call-void"),
                                                    "rt_err_expects",
                                                    vec![sym("data"), "rt_d_ef_f64"],
                                                    vec![sym("val->i64"), sym("fe")]
                                                ],
                                                vec![sym("ret"), vec![None]]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("facc"), vec![sym("call"), "rt_mul2", sym("facc"), sym("fe")]],
                                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                    ]
                                ],
                                vec![sym("ret"), sym("facc")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("argc")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("elem"),
                                sym("val"),
                                vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]
                            ]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_mul2", sym("acc"), sym("elem")]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("ret"), sym("acc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sub",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("<"), sym("argc"), 1],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_arity"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("av"), sym("i64"), vec![sym("ptr->i64"), sym("argv")]],
                    vec![
                        sym("first"),
                        sym("val"),
                        vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], 0, 8, 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("argc"), 1],
                    vec![sym("tailcall"), "rt_sub2", vec![sym("i64->val"), 0], sym("first")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("acc"), sym("val"), sym("first")],
                        vec![sym("f64_fold"), sym("i64"), 0],
                        vec![sym("i"), sym("i64"), 1]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">="), sym("argc"), 3],
                            vec![sym("!="), vec![sym("call"), "rt_variadic_f64p", sym("first")], 0]
                        ],
                        vec![
                            sym("set!"),
                            sym("f64_fold"),
                            vec![
                                sym("call"),
                                "rt_variadic_f64p",
                                vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], 1, 8, 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("argc")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("elem"),
                                    sym("val"),
                                    vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], sym("i"), 8, 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("f64_fold"), 0],
                                    vec![sym("=="), vec![sym("call"), "rt_variadic_f64p", sym("elem")], 0]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("call-void"),
                                        "rt_err_expects",
                                        vec![sym("data"), "rt_d_ef_f64"],
                                        vec![sym("val->i64"), sym("elem")]
                                    ],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_sub2", sym("acc"), sym("elem")]],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret"), sym("acc")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_add2_fold",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), vec![sym("call"), "rt_variadic_f64p", sym("a")], 0],
                    vec![sym("=="), vec![sym("call"), "rt_variadic_f64p", sym("b")], 0]
                ],
                vec![
                    sym("progn"),
                    vec![
                        sym("call-void"),
                        "rt_err_expects",
                        vec![sym("data"), "rt_d_ef_f64"],
                        vec![sym("val->i64"), sym("b")]
                    ],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![sym("tailcall"), "rt_add2", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_sub2_fold",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), vec![sym("call"), "rt_variadic_f64p", sym("a")], 0],
                    vec![sym("=="), vec![sym("call"), "rt_variadic_f64p", sym("b")], 0]
                ],
                vec![
                    sym("progn"),
                    vec![
                        sym("call-void"),
                        "rt_err_expects",
                        vec![sym("data"), "rt_d_ef_f64"],
                        vec![sym("val->i64"), sym("b")]
                    ],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![sym("tailcall"), "rt_sub2", sym("a"), sym("b")]
        ],
        vec![
            sym("routine"),
            "rt_mul2_fold",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), vec![sym("call"), "rt_variadic_f64p", sym("a")], 0],
                    vec![sym("=="), vec![sym("call"), "rt_variadic_f64p", sym("b")], 0]
                ],
                vec![
                    sym("progn"),
                    vec![
                        sym("call-void"),
                        "rt_err_expects",
                        vec![sym("data"), "rt_d_ef_f64"],
                        vec![sym("val->i64"), sym("b")]
                    ],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![sym("tailcall"), "rt_mul2", sym("a"), sym("b")]
        ]
    ]
}

/// Returns M4a core pair/list routines (cons, car, cdr, length, nth, elt, reverse, list, append, equal).
pub fn xa_air_rt_core_list_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_cons_slow",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 24]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, 6152],
                vec![sym("store"), sym("val"), sym("pp"), 8, sym("a")],
                vec![sym("store"), sym("val"), sym("pp"), 16, sym("b")],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 1]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_cons",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                    vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), 24]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]],
                    vec![
                        sym("progn"),
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                            vec![sym("store"), sym("i64"), sym("pp"), 0, 6152],
                            vec![sym("store"), sym("val"), sym("pp"), 8, sym("a")],
                            vec![sym("store"), sym("val"), sym("pp"), 16, sym("b")],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 1]]]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_cons_slow", sym("a"), sym("b")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_car",
            vec![vec![sym("p"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("p")]]],
                vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![None]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 1],
                    vec![sym("tailcall"), "rt_err_pair_val"]
                ],
                vec![
                    sym("ret"),
                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 1]], 8]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_cdr",
            vec![vec![sym("p"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("p")]]],
                vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![None]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 1],
                    vec![sym("tailcall"), "rt_err_pair_val"]
                ],
                vec![
                    sym("ret"),
                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 1]], 16]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_length",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 2],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![
                                sym("shl"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 2]], 8],
                                3
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("hdr"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0]
                            ],
                            vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 104],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("fix-word"),
                                    vec![
                                        sym("shl"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8],
                                        3
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("sub"), 120], vec![sym("=="), sym("sub"), 152]],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("-"), vec![sym("shr"), sym("hdr"), 8], 8]]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("tailcall"), "rt_length_slow", sym("v")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("cur"), sym("i64"), sym("w")], vec![sym("cnt"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1],
                        vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![
                                sym("val->i64"),
                                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 16]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("cnt"), 3]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_length_slow",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), vec![sym("val->i64"), sym("v")]], vec![sym("cnt"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1],
                    vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), sym("cnt"), 63], 0],
                        vec![sym("call-void"), "rt_sb_charge", 1]
                    ],
                    vec![
                        sym("set!"),
                        sym("cur"),
                        vec![
                            sym("val->i64"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 16]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("cnt"), 3]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_nth",
            vec![vec![sym("idx"), sym("val")], vec![sym("lst"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    vec![sym("tailcall"), "rt_nth_slow", sym("idx"), sym("lst")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]],
                        vec![sym("cur"), sym("i64"), vec![sym("val->i64"), sym("lst")]]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("i"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("i"), 0],
                        vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("cur"), 7], 1], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![
                                sym("val->i64"),
                                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 16]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("-"), sym("i"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1],
                        vec![
                            sym("ret"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 8]
                        ]
                    ],
                    vec![sym("ret"), vec![None]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_nth_slow",
            vec![vec![sym("idx"), sym("val")], vec![sym("lst"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]],
                        vec![sym("cur"), sym("i64"), vec![sym("val->i64"), sym("lst")]]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("i"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("while"),
                            vec![sym("and"), vec![sym(">"), sym("i"), 0], vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("i"), 63], 0],
                                vec![sym("call-void"), "rt_sb_charge", 1]
                            ],
                            vec![
                                sym("set!"),
                                sym("cur"),
                                vec![
                                    sym("val->i64"),
                                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 16]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("-"), sym("i"), 1]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("and"), vec![sym(">"), sym("i"), 0], vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1]],
                            vec![
                                sym("set!"),
                                sym("cur"),
                                vec![
                                    sym("val->i64"),
                                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 16]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("-"), sym("i"), 1]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1],
                        vec![
                            sym("ret"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 8]
                        ],
                        vec![sym("ret"), vec![None]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_elt",
            vec![vec![sym("col"), sym("val")], vec![sym("idx"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("idx")], 7], 0],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("col")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 2],
                    vec![sym("tailcall"), "rt_b_string_ref", sym("col"), sym("idx")]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hdr"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("hdr"), 248], 104],
                            vec![sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]
                        ]
                    ]
                ],
                vec![sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_reverse_slow",
            vec![vec![sym("lst"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_reverse_onto", sym("lst"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_reverse_onto",
            vec![vec![sym("lst"), sym("val")], vec![sym("acc"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("cur"), sym("val"), sym("lst")],
                    vec![sym("out"), sym("val"), sym("acc")],
                    vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
                ],
                vec![sym("if"), vec![sym("=="), sym("sb"), 2], vec![sym("call-void"), "rt_sandbox_tick"]],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![sym("if"), vec![sym("=="), sym("sb"), 2], vec![sym("call-void"), "rt_sandbox_tick"]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hd"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    8
                                ]
                            ],
                            vec![
                                sym("tl"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    16
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("out"), vec![sym("call"), "rt_b_cons", sym("hd"), sym("out")]],
                        vec![sym("set!"), sym("cur"), sym("tl")]
                    ]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_reverse",
            vec![vec![sym("lst"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_reverse_onto", sym("lst"), vec![None]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("c"), sym("i64"), vec![sym("val->i64"), sym("lst")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("-"), sym("c"), 1], 7], 0],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("cur0"), sym("i64"), vec![sym("hp-get")]],
                        vec![sym("nxt0"), sym("i64"), vec![sym("+"), sym("cur0"), 24]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("nxt0"), vec![sym("hl-get")]],
                        vec![sym("tailcall"), "rt_reverse_onto", sym("lst"), vec![None]]
                    ],
                    vec![sym("hp-set"), sym("nxt0")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur0")], 0, 6152],
                    vec![
                        sym("store"),
                        sym("val"),
                        vec![sym("i64->ptr"), sym("cur0")],
                        8,
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("c")], 7]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur0")], 16, 7]
                ],
                vec![
                    sym("set!"),
                    sym("c"),
                    vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("c")], 15]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("-"), sym("c"), 1], 7], 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                            vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), 24]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]],
                            vec![
                                sym("tailcall"),
                                "rt_reverse_onto",
                                vec![sym("i64->val"), sym("c")],
                                vec![sym("i64->val"), vec![sym("-"), sym("cur"), 23]]
                            ]
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, 6152],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), sym("cur")],
                            8,
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("c")], 7]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("cur")],
                            16,
                            vec![sym("-"), sym("cur"), 23]
                        ],
                        vec![
                            sym("set!"),
                            sym("c"),
                            vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("c")], 15]]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("-"), vec![sym("hp-get")], 23]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_list",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<="), sym("argc"), 0], vec![sym("ret"), vec![None]]],
            vec![
                sym("if"),
                vec![sym("<="), sym("argc"), 33554432],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("totb"), sym("i64"), vec![sym("*"), sym("argc"), 24]],
                        vec![sym("hp0"), sym("i64"), vec![sym("hp-get")]],
                        vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("hp0"), sym("totb")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]],
                        vec![
                            sym("progn"),
                            vec![sym("hp-set"), sym("nxt")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("wp"), sym("i64"), sym("hp0")],
                                    vec![sym("av"), sym("i64"), vec![sym("ptr->i64"), sym("argv")]],
                                    vec![sym("last"), sym("i64"), vec![sym("-"), sym("argc"), 1]],
                                    vec![sym("i"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("i"), sym("last")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("nwp"), sym("i64"), vec![sym("+"), sym("wp"), 24]]],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wp")], 0, 6152],
                                        vec![
                                            sym("store"),
                                            sym("val"),
                                            vec![sym("i64->ptr"), sym("wp")],
                                            8,
                                            vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], sym("i"), 8, 0]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wp")], 16, vec![sym("or"), sym("nwp"), 1]],
                                        vec![sym("set!"), sym("wp"), sym("nwp")],
                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wp")], 0, 6152],
                                vec![
                                    sym("store"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), sym("wp")],
                                    8,
                                    vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], sym("last"), 8, 0]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wp")], 16, 7],
                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp0"), 1]]]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("tailcall"),
                "rt_variadic_list",
                vec![None],
                sym("argc"),
                vec![sym("ptr->i64"), sym("argv")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_variadic_list",
            vec![vec![sym("args"), sym("val")], vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("av"), sym("i64"), sym("argv")],
                    vec![sym("acc"), sym("val"), vec![None]],
                    vec![sym("i"), sym("i64"), vec![sym("-"), sym("argc"), 1]]
                ],
                vec![
                    sym("while"),
                    vec![sym(">="), sym("i"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("elem"),
                                sym("val"),
                                vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]
                            ]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("elem"), sym("acc")]],
                        vec![sym("set!"), sym("i"), vec![sym("-"), sym("i"), 1]]
                    ]
                ],
                vec![sym("ret"), sym("acc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_append",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("tailcall"),
                "rt_variadic_append",
                vec![None],
                sym("argc"),
                vec![sym("ptr->i64"), sym("argv")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_variadic_append",
            vec![vec![sym("args"), sym("val")], vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("if"), vec![sym("<="), sym("argc"), 0], vec![sym("ret"), vec![None]]],
            vec![
                sym("if"),
                vec![sym("=="), sym("argc"), 1],
                vec![sym("ret"), vec![sym("call"), "rt_variadic_arg", sym("args"), sym("argv"), 0]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("av"), sym("i64"), sym("argv")],
                    vec![sym("lim"), sym("i64"), vec![sym("-"), sym("argc"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("val->i64"), sym("args")], 7],
                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("n"), sym("i64"), 0], vec![sym("i0"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("and"), vec![sym("<"), sym("i0"), sym("lim")], vec![sym("<="), sym("n"), 33554432]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("c0"),
                                        sym("i64"),
                                        vec![
                                            sym("val->i64"),
                                            vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], sym("i0"), 8, 0]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), vec![sym("and"), sym("c0"), 7], 1],
                                        vec![sym("<="), sym("n"), 33554432]
                                    ],
                                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]],
                                    vec![
                                        sym("set!"),
                                        sym("c0"),
                                        vec![
                                            sym("val->i64"),
                                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("c0"), 1]], 16]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i0"), vec![sym("+"), sym("i0"), 1]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("n"), 0],
                            vec![sym("ret"), vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], sym("lim"), 8, 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("n"), 33554432],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("totb"), sym("i64"), vec![sym("*"), sym("n"), 24]],
                                    vec![sym("hp0"), sym("i64"), vec![sym("hp-get")]],
                                    vec![sym("hlim"), sym("i64"), vec![sym("hl-get")]],
                                    vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("hp0"), sym("totb")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("u>="), sym("nxt"), sym("hp0")],
                                        vec![sym("u<="), sym("nxt"), sym("hlim")]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("hp-set"), sym("nxt")],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("wp"), sym("i64"), sym("hp0")], vec![sym("i1"), sym("i64"), 0]],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("i1"), sym("lim")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("c1"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("val->i64"),
                                                                vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], sym("i1"), 8, 0]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym("=="), vec![sym("and"), sym("c1"), 7], 1],
                                                        vec![
                                                            sym("let*"),
                                                            vec![
                                                                vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("c1"), 1]]],
                                                                vec![sym("hd"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 8]],
                                                                vec![sym("tl"), sym("i64"), vec![sym("val->i64"), vec![sym("load"), sym("val"), sym("cp"), 16]]],
                                                                vec![sym("wpp"), sym("ptr"), vec![sym("i64->ptr"), sym("wp")]],
                                                                vec![sym("nwp"), sym("i64"), vec![sym("+"), sym("wp"), 24]]
                                                            ],
                                                            vec![sym("store"), sym("i64"), sym("wpp"), 0, 6152],
                                                            vec![sym("store"), sym("val"), sym("wpp"), 8, sym("hd")],
                                                            vec![
                                                                sym("store"),
                                                                sym("val"),
                                                                sym("wpp"),
                                                                16,
                                                                vec![sym("i64->val"), vec![sym("or"), sym("nwp"), 1]]
                                                            ],
                                                            vec![sym("set!"), sym("wp"), sym("nwp")],
                                                            vec![sym("set!"), sym("c1"), sym("tl")]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("i1"), vec![sym("+"), sym("i1"), 1]]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("val"),
                                                vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 24]],
                                                16,
                                                vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], sym("lim"), 8, 0]
                                            ],
                                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp0"), 1]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("head"), sym("val"), vec![None]],
                        vec![sym("tail"), sym("val"), vec![None]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("val->i64"), sym("args")], 7],
                        vec![
                            sym("let"),
                            vec![vec![sym("j"), sym("i64"), vec![sym("-"), sym("lim"), 1]]],
                            vec![
                                sym("while"),
                                vec![sym(">="), sym("j"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("arg"), sym("val"), vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), vec![sym("val->i64"), sym("arg")], 7],
                                            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("arg")], 7], 1]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("call-void"),
                                                "rt_fatal_str",
                                                vec![
                                                    sym("call"),
                                                    "rt_str_append2",
                                                    vec![
                                                        sym("call"),
                                                        "rt_str_append2",
                                                        vec![sym("data"), "rt_d_msg_append_arg"],
                                                        vec![sym("call"), "rt_type_name", sym("arg")]
                                                    ],
                                                    vec![sym("data"), "rt_d_nl"]
                                                ]
                                            ],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("j"), vec![sym("-"), sym("j"), 1]]
                            ]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("lim")],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("val"), vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]]],
                            vec![
                                sym("while"),
                                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("cp"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                        vec![sym("hd"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("cp")], 8]],
                                        vec![sym("nxt"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("cp")], 16]],
                                        vec![sym("node"), sym("val"), vec![sym("call"), "rt_b_cons", sym("hd"), vec![None]]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("val->i64"), sym("tail")], 7],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("head"), sym("node")],
                                            vec![sym("set!"), sym("tail"), sym("node")]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("slot"),
                                                    sym("i64"),
                                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("tail")], 1], 16]
                                                ]
                                            ],
                                            vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("slot")], 0, sym("node")],
                                            vec![sym("call-void"), "rt_rem_slot", sym("slot"), vec![sym("val->i64"), sym("node")]],
                                            vec![sym("set!"), sym("tail"), sym("node")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("last"),
                                sym("val"),
                                vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("lim")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("val->i64"), sym("tail")], 7],
                            vec![sym("ret"), sym("last")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("slot"),
                                        sym("i64"),
                                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("tail")], 1], 16]
                                    ]
                                ],
                                vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("slot")], 0, sym("last")],
                                vec![sym("call-void"), "rt_rem_slot", sym("slot"), vec![sym("val->i64"), sym("last")]],
                                vec![sym("ret"), sym("head")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_core_eq_self_kind",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]],
                vec![sym("if"), vec![sym("=="), sym("tg"), 1], vec![sym("ret"), 2]],
                vec![sym("if"), vec![sym("!="), sym("tg"), 5], vec![sym("ret"), 0]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("sub"),
                            sym("i64"),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                248
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("sub"), 216],
                            vec![sym("=="), sym("sub"), 56],
                            vec![sym("=="), sym("sub"), 88],
                            vec![sym("=="), sym("sub"), 120]
                        ],
                        vec![sym("ret"), 1]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("sub"), 104], vec![sym("ret"), 2]],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_core_nan_cand",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]],
                vec![sym("if"), vec![sym("=="), sym("tg"), 1], vec![sym("ret"), 1]],
                vec![sym("if"), vec![sym("!="), sym("tg"), 5], vec![sym("ret"), 0]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]]],
                        vec![sym("sub"), sym("i64"), vec![sym("and"), vec![sym("load"), sym("i64"), sym("op"), 0], 248]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 216],
                        vec![
                            sym("let"),
                            vec![vec![sym("fv"), sym("f64"), vec![sym("load"), sym("f64"), sym("op"), 8]]],
                            vec![sym("ret"), vec![sym("if"), vec![sym("f-ord"), sym("fv"), sym("fv")], 0, 2]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("sub"), 56],
                            vec![sym("=="), sym("sub"), 88],
                            vec![sym("=="), sym("sub"), 104],
                            vec![sym("=="), sym("sub"), 120]
                        ],
                        vec![sym("ret"), 1]
                    ],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_core_has_nan",
            vec![vec![sym("root_w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("v_ptr"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 512]]],
                    vec![sym("s_ptr"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 512]]],
                    vec![sym("v_cap"), sym("i64"), 64],
                    vec![sym("v_len"), sym("i64"), 0],
                    vec![sym("s_cap"), sym("i64"), 64],
                    vec![sym("s_len"), sym("i64"), 0],
                    vec![sym("cur"), sym("i64"), sym("root_w")],
                    vec![sym("res"), sym("i64"), 0],
                    vec![sym("zi"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("zi"), 64],
                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("v_ptr")], sym("zi"), 8, 0, 0],
                    vec![sym("set!"), sym("zi"), vec![sym("+"), sym("zi"), 1]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("cur"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("if"), vec![sym("=="), sym("s_len"), 0], vec![sym("break")]],
                            vec![sym("set!"), sym("s_len"), vec![sym("-"), sym("s_len"), 1]],
                            vec![
                                sym("set!"),
                                sym("cur"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8, 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("mask"), sym("i64"), vec![sym("-"), sym("v_cap"), 1]],
                            vec![sym("hk"), sym("i64"), vec![sym("shr"), sym("cur"), 3]],
                            vec![
                                sym("idx"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("*"), vec![sym("xor"), sym("hk"), vec![sym("shr"), sym("hk"), 30]], -7046029254386353131],
                                    sym("mask")
                                ]
                            ],
                            vec![sym("seen"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("ek"),
                                        sym("i64"),
                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8, 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("ek"), sym("cur")],
                                    vec![sym("progn"), vec![sym("set!"), sym("seen"), 1], vec![sym("break")]]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("ek"), 0], vec![sym("break")]],
                                vec![sym("set!"), sym("idx"), vec![sym("and"), vec![sym("+"), sym("idx"), 1], sym("mask")]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("seen"), 0],
                            vec![sym("progn"), vec![sym("set!"), sym("cur"), 0], vec![sym("continue")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), vec![sym("shl"), sym("v_len"), 1], sym("v_cap")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("ncap"),
                                        sym("i64"),
                                        vec![sym("if"), vec![sym("=="), sym("v_cap"), 64], 512, vec![sym("shl"), sym("v_cap"), 1]]
                                    ],
                                    vec![sym("nbytes"), sym("i64"), vec![sym("shl"), sym("ncap"), 3]],
                                    vec![sym("nv"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("nbytes"), 3, 34, -1, 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("<="), sym("nv"), 0], vec![sym("u>"), sym("nv"), -4096]],
                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 4], vec![sym("break")]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("nmask"), sym("i64"), vec![sym("-"), sym("ncap"), 1]], vec![sym("ri"), sym("i64"), 0]],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("ri"), sym("v_cap")],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("ek"),
                                                    sym("i64"),
                                                    vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("v_ptr")], sym("ri"), 8, 0]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("ek"), 0],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("rk"), sym("i64"), vec![sym("shr"), sym("ek"), 3]],
                                                        vec![
                                                            sym("rj"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("*"), vec![sym("xor"), sym("rk"), vec![sym("shr"), sym("rk"), 30]], -7046029254386353131],
                                                                sym("nmask")
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("while"),
                                                        vec![
                                                            sym("!="),
                                                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("nv")], sym("rj"), 8, 0],
                                                            0
                                                        ],
                                                        vec![sym("set!"), sym("rj"), vec![sym("and"), vec![sym("+"), sym("rj"), 1], sym("nmask")]]
                                                    ],
                                                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("nv")], sym("rj"), 8, 0, sym("ek")]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("ri"), vec![sym("+"), sym("ri"), 1]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("v_cap"), 64],
                                        vec![sym("sys-void"), sym("munmap"), sym("v_ptr"), vec![sym("shl"), sym("v_cap"), 3]]
                                    ],
                                    vec![sym("set!"), sym("v_ptr"), sym("nv")],
                                    vec![sym("set!"), sym("v_cap"), sym("ncap")],
                                    vec![
                                        sym("set!"),
                                        sym("idx"),
                                        vec![
                                            sym("and"),
                                            vec![sym("*"), vec![sym("xor"), sym("hk"), vec![sym("shr"), sym("hk"), 30]], -7046029254386353131],
                                            sym("nmask")
                                        ]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![
                                            sym("!="),
                                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8, 0],
                                            0
                                        ],
                                        vec![sym("set!"), sym("idx"), vec![sym("and"), vec![sym("+"), sym("idx"), 1], sym("nmask")]]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8, 0, sym("cur")],
                        vec![sym("set!"), sym("v_len"), vec![sym("+"), sym("v_len"), 1]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("cur"), 7]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tg"), 1],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]]],
                                    vec![sym("hd"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 8]],
                                    vec![sym("tl"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 16]],
                                    vec![sym("hc"), sym("i64"), vec![sym("call"), "rt_core_nan_cand", sym("hd")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("hc"), 2],
                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 1], vec![sym("break")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("hc"), 1],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym(">="), sym("s_len"), sym("s_cap")],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![
                                                        sym("ncap"),
                                                        sym("i64"),
                                                        vec![sym("if"), vec![sym("=="), sym("s_cap"), 64], 512, vec![sym("shl"), sym("s_cap"), 1]]
                                                    ],
                                                    vec![
                                                        sym("ns"),
                                                        sym("i64"),
                                                        vec![sym("sys"), sym("mmap"), 0, vec![sym("shl"), sym("ncap"), 3], 3, 34, -1, 0]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 4], vec![sym("break")]]
                                                ],
                                                vec![
                                                    sym("memcpy"),
                                                    vec![sym("i64->ptr"), sym("ns")],
                                                    vec![sym("i64->ptr"), sym("s_ptr")],
                                                    vec![sym("shl"), sym("s_len"), 3]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("s_cap"), 64],
                                                    vec![sym("sys-void"), sym("munmap"), sym("s_ptr"), vec![sym("shl"), sym("s_cap"), 3]]
                                                ],
                                                vec![sym("set!"), sym("s_ptr"), sym("ns")],
                                                vec![sym("set!"), sym("s_cap"), sym("ncap")]
                                            ]
                                        ],
                                        vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8, 0, sym("hd")],
                                        vec![sym("set!"), sym("s_len"), vec![sym("+"), sym("s_len"), 1]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("tc_c"), sym("i64"), vec![sym("call"), "rt_core_nan_cand", sym("tl")]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("tc_c"), 2],
                                        vec![sym("progn"), vec![sym("set!"), sym("res"), 1], vec![sym("break")]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("tc_c"), 1],
                                        vec![sym("progn"), vec![sym("set!"), sym("cur"), sym("tl")], vec![sym("continue")]]
                                    ]
                                ],
                                vec![sym("set!"), sym("cur"), 0],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tg"), 5],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 5]]],
                                    vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 0]],
                                    vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sub"), 216],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("fv"), sym("f64"), vec![sym("load"), sym("f64"), sym("op"), 8]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("not"), vec![sym("f-ord"), sym("fv"), sym("fv")]],
                                            vec![sym("progn"), vec![sym("set!"), sym("res"), 1], vec![sym("break")]]
                                        ],
                                        vec![sym("set!"), sym("cur"), 0],
                                        vec![sym("continue")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sub"), 56],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 8]],
                                            vec![sym("k"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("k"), sym("n")],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("fv"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("op"), sym("k"), 8, 16]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("not"), vec![sym("f-ord"), sym("fv"), sym("fv")]],
                                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 1], vec![sym("break")]]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                        ],
                                        vec![sym("if"), vec![sym("!="), sym("res"), 0], vec![sym("break")]],
                                        vec![sym("set!"), sym("cur"), 0],
                                        vec![sym("continue")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sub"), 88],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 8]],
                                            vec![sym("k"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("k"), sym("n")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("fv"),
                                                        sym("f64"),
                                                        vec![sym("f32->f64"), vec![sym("loadx"), sym("f32"), sym("op"), sym("k"), 4, 16]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("not"), vec![sym("f-ord"), sym("fv"), sym("fv")]],
                                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 1], vec![sym("break")]]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                        ],
                                        vec![sym("if"), vec![sym("!="), sym("res"), 0], vec![sym("break")]],
                                        vec![sym("set!"), sym("cur"), 0],
                                        vec![sym("continue")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sub"), 120],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("n"), sym("i64"), vec![sym("shr"), vec![sym("-"), vec![sym("shr"), sym("hdr"), 8], 16], 3]],
                                            vec![sym("k"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("k"), sym("n")],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("fv"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("op"), sym("k"), 8, 16]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("not"), vec![sym("f-ord"), sym("fv"), sym("fv")]],
                                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 1], vec![sym("break")]]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                        ],
                                        vec![sym("if"), vec![sym("!="), sym("res"), 0], vec![sym("break")]],
                                        vec![sym("set!"), sym("cur"), 0],
                                        vec![sym("continue")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sub"), 104],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 8]],
                                            vec![sym("k"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("k"), sym("n")],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("el"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("op"), sym("k"), 8, 16]],
                                                    vec![sym("ec"), sym("i64"), vec![sym("call"), "rt_core_nan_cand", sym("el")]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("ec"), 2],
                                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 1], vec![sym("break")]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("ec"), 1],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym(">="), sym("s_len"), sym("s_cap")],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![
                                                                        sym("ncap"),
                                                                        sym("i64"),
                                                                        vec![sym("if"), vec![sym("=="), sym("s_cap"), 64], 512, vec![sym("shl"), sym("s_cap"), 1]]
                                                                    ],
                                                                    vec![
                                                                        sym("ns"),
                                                                        sym("i64"),
                                                                        vec![sym("sys"), sym("mmap"), 0, vec![sym("shl"), sym("ncap"), 3], 3, 34, -1, 0]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                                                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 4], vec![sym("break")]]
                                                                ],
                                                                vec![
                                                                    sym("memcpy"),
                                                                    vec![sym("i64->ptr"), sym("ns")],
                                                                    vec![sym("i64->ptr"), sym("s_ptr")],
                                                                    vec![sym("shl"), sym("s_len"), 3]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("!="), sym("s_cap"), 64],
                                                                    vec![sym("sys-void"), sym("munmap"), sym("s_ptr"), vec![sym("shl"), sym("s_cap"), 3]]
                                                                ],
                                                                vec![sym("set!"), sym("s_ptr"), sym("ns")],
                                                                vec![sym("set!"), sym("s_cap"), sym("ncap")]
                                                            ]
                                                        ],
                                                        vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8, 0, sym("el")],
                                                        vec![sym("set!"), sym("s_len"), vec![sym("+"), sym("s_len"), 1]]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                        ],
                                        vec![sym("if"), vec![sym("!="), sym("res"), 0], vec![sym("break")]],
                                        vec![sym("set!"), sym("cur"), 0],
                                        vec![sym("continue")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("cur"), 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("v_cap"), 64],
                    vec![sym("sys-void"), sym("munmap"), sym("v_ptr"), vec![sym("shl"), sym("v_cap"), 3]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("s_cap"), 64],
                    vec![sym("sys-void"), sym("munmap"), sym("s_ptr"), vec![sym("shl"), sym("s_cap"), 3]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("res"), 4],
                    vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), 0]]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_equal_bool",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("let"),
                vec![vec![sym("ca"), sym("val"), sym("a")], vec![sym("cb"), sym("val"), sym("b")]],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("ca")]],
                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("cb")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("wa"), sym("wb")],
                            vec![
                                sym("let"),
                                vec![vec![sym("t0"), sym("i64"), vec![sym("and"), sym("wa"), 7]]],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("t0"), 1], vec![sym("!="), sym("t0"), 5]],
                                    vec![sym("ret"), 1]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("sk"), sym("i64"), vec![sym("call"), "rt_core_eq_self_kind", sym("wa")]]],
                                    vec![sym("if"), vec![sym("=="), sym("sk"), 0], vec![sym("ret"), 1]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("sk"), 2],
                                        vec![
                                            sym("ret"),
                                            vec![sym("if"), vec![sym("=="), vec![sym("call"), "rt_core_has_nan", sym("wa")], 0], 1, 0]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("ta"), sym("i64"), vec![sym("and"), sym("wa"), 7]],
                                vec![sym("tb"), sym("i64"), vec![sym("and"), sym("wb"), 7]]
                            ],
                            vec![sym("if"), vec![sym("!="), sym("ta"), sym("tb")], vec![sym("ret"), 0]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("ta"), 2],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("oa"), sym("i64"), vec![sym("-"), sym("wa"), 2]],
                                        vec![sym("ob"), sym("i64"), vec![sym("-"), sym("wb"), 2]],
                                        vec![sym("la"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oa")], 8]],
                                        vec![sym("lb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob")], 8]]
                                    ],
                                    vec![sym("if"), vec![sym("!="), sym("la"), sym("lb")], vec![sym("ret"), 0]],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("pa"), sym("i64"), vec![sym("+"), sym("oa"), 16]],
                                            vec![sym("pb"), sym("i64"), vec![sym("+"), sym("ob"), 16]],
                                            vec![sym("k"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">="), sym("la"), 8],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<="), vec![sym("+"), sym("k"), 8], sym("la")],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("!="),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("pa"), sym("k")]], 0],
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("pb"), sym("k")]], 0]
                                                        ],
                                                        vec![sym("ret"), 0]
                                                    ],
                                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("!="),
                                                        vec![
                                                            sym("load"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("pa"), vec![sym("-"), sym("la"), 8]]],
                                                            0
                                                        ],
                                                        vec![
                                                            sym("load"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("pb"), vec![sym("-"), sym("la"), 8]]],
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("ret"), 0]
                                                ],
                                                vec![sym("ret"), 1]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">="), sym("la"), 4],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("!="),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("pa")], 0]],
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("pb")], 0]]
                                                    ],
                                                    vec![sym("ret"), 0]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("!="),
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("load"),
                                                                sym("i32"),
                                                                vec![sym("i64->ptr"), vec![sym("+"), sym("pa"), vec![sym("-"), sym("la"), 4]]],
                                                                0
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("load"),
                                                                sym("i32"),
                                                                vec![sym("i64->ptr"), vec![sym("+"), sym("pb"), vec![sym("-"), sym("la"), 4]]],
                                                                0
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("ret"), 0]
                                                ],
                                                vec![sym("ret"), 1]
                                            ]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("k"), sym("la")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("ba"), sym("i8"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("pa")], sym("k")]],
                                                    vec![sym("bb"), sym("i8"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("pb")], sym("k")]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), vec![sym("zext"), sym("i64"), sym("ba")], vec![sym("zext"), sym("i64"), sym("bb")]],
                                                    vec![sym("ret"), 0]
                                                ],
                                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                            ]
                                        ]
                                    ],
                                    vec![sym("ret"), 1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("ta"), 3],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("sa"), sym("val"), vec![sym("call"), "rt_b_symbol_to_string", sym("ca")]],
                                        vec![sym("sb"), sym("val"), vec![sym("call"), "rt_b_symbol_to_string", sym("cb")]]
                                    ],
                                    vec![sym("tailcall"), "rt_equal_bool", sym("sa"), sym("sb")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("ta"), 1],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("ha"),
                                            sym("val"),
                                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 1]], 8]
                                        ],
                                        vec![
                                            sym("hb"),
                                            sym("val"),
                                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 1]], 8]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("call"), "rt_equal_bool", sym("ha"), sym("hb")], 0],
                                        vec![sym("ret"), 0]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("ca"),
                                        vec![
                                            sym("load"),
                                            sym("val"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("ca")], 1]],
                                            16
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("cb"),
                                        vec![
                                            sym("load"),
                                            sym("val"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cb")], 1]],
                                            16
                                        ]
                                    ],
                                    vec![sym("continue")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("ta"), 5],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("pa_i"), sym("i64"), vec![sym("-"), sym("wa"), 5]],
                                        vec![sym("pb_i"), sym("i64"), vec![sym("-"), sym("wb"), 5]],
                                        vec![sym("ha"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pa_i")], 0]],
                                        vec![sym("hb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pb_i")], 0]],
                                        vec![sym("suba"), sym("i64"), vec![sym("and"), sym("ha"), 248]],
                                        vec![sym("subb"), sym("i64"), vec![sym("and"), sym("hb"), 248]]
                                    ],
                                    vec![sym("if"), vec![sym("!="), sym("suba"), sym("subb")], vec![sym("ret"), 0]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("suba"), 216],
                                        vec![
                                            sym("ret"),
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("f=="),
                                                    vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pa_i")], 8],
                                                    vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pb_i")], 8]
                                                ],
                                                1,
                                                0
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("suba"), 56],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("la"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pa_i")], 8]],
                                                vec![sym("lb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pb_i")], 8]]
                                            ],
                                            vec![sym("if"), vec![sym("!="), sym("la"), sym("lb")], vec![sym("ret"), 0]],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("k"), sym("i64"), 0]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<"), sym("k"), sym("la")],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("not"),
                                                            vec![
                                                                sym("f=="),
                                                                vec![sym("loadx"), sym("f64"), vec![sym("i64->ptr"), sym("pa_i")], sym("k"), 8, 16],
                                                                vec![sym("loadx"), sym("f64"), vec![sym("i64->ptr"), sym("pb_i")], sym("k"), 8, 16]
                                                            ]
                                                        ],
                                                        vec![sym("ret"), 0]
                                                    ],
                                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                ],
                                                vec![sym("ret"), 1]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("suba"), 88],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("la"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pa_i")], 8]],
                                                vec![sym("lb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pb_i")], 8]]
                                            ],
                                            vec![sym("if"), vec![sym("!="), sym("la"), sym("lb")], vec![sym("ret"), 0]],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("k"), sym("i64"), 0]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<"), sym("k"), sym("la")],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("not"),
                                                            vec![
                                                                sym("f=="),
                                                                vec![
                                                                    sym("f32->f64"),
                                                                    vec![sym("loadx"), sym("f32"), vec![sym("i64->ptr"), sym("pa_i")], sym("k"), 4, 16]
                                                                ],
                                                                vec![
                                                                    sym("f32->f64"),
                                                                    vec![sym("loadx"), sym("f32"), vec![sym("i64->ptr"), sym("pb_i")], sym("k"), 4, 16]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![sym("ret"), 0]
                                                    ],
                                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                ],
                                                vec![sym("ret"), 1]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("suba"), 120],
                                        vec![
                                            sym("progn"),
                                            vec![sym("if"), vec![sym("!="), sym("ha"), sym("hb")], vec![sym("ret"), 0]],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("s0a"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("pa_i")], 8]],
                                                    vec![sym("s0b"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("pb_i")], 8]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), vec![sym("val->i64"), sym("s0a")], vec![sym("val->i64"), sym("s0b")]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), vec![sym("call"), "rt_equal_bool", sym("s0a"), sym("s0b")], 0],
                                                        vec![sym("ret"), 0]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("n"), sym("i64"), vec![sym("shr"), vec![sym("-"), vec![sym("shr"), sym("ha"), 8], 16], 3]],
                                                    vec![sym("k"), sym("i64"), 0]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<"), sym("k"), sym("n")],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![sym("pa_c"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("ca")], 5]],
                                                            vec![sym("pb_c"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("cb")], 5]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("not"),
                                                                vec![
                                                                    sym("f=="),
                                                                    vec![sym("loadx"), sym("f64"), vec![sym("i64->ptr"), sym("pa_c")], sym("k"), 8, 16],
                                                                    vec![sym("loadx"), sym("f64"), vec![sym("i64->ptr"), sym("pb_c")], sym("k"), 8, 16]
                                                                ]
                                                            ],
                                                            vec![sym("ret"), 0]
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                ],
                                                vec![sym("ret"), 1]
                                            ]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("!="), sym("suba"), 104], vec![sym("ret"), 0]],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("la"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pa_i")], 8]],
                                            vec![sym("lb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pb_i")], 8]]
                                        ],
                                        vec![sym("if"), vec![sym("!="), sym("la"), sym("lb")], vec![sym("ret"), 0]],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("k"), sym("i64"), 0]],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("k"), sym("la")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("ea"),
                                                            sym("val"),
                                                            vec![
                                                                sym("loadx"),
                                                                sym("val"),
                                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("ca")], 5]],
                                                                sym("k"),
                                                                8,
                                                                16
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("eb"),
                                                            sym("val"),
                                                            vec![
                                                                sym("loadx"),
                                                                sym("val"),
                                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cb")], 5]],
                                                                sym("k"),
                                                                8,
                                                                16
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), vec![sym("call"), "rt_equal_bool", sym("ea"), sym("eb")], 0],
                                                        vec![sym("ret"), 0]
                                                    ],
                                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                ]
                                            ]
                                        ],
                                        vec![sym("ret"), 1]
                                    ]
                                ]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_equal_slow",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("call"), "rt_equal_bool", sym("a"), sym("b")], 0],
                    vec![sym("true")],
                    vec![None]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_equal",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("wa"), sym("wb")],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("wa"), 3], 1],
                            vec![sym("ret"), vec![sym("true")]]
                        ],
                        vec![sym("tailcall"), "rt_equal_slow", sym("a"), sym("b")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("xor"), sym("wa"), sym("wb")], 7], 0],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ta"), sym("i64"), vec![sym("and"), sym("wa"), 7]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("ta"), 2],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("tailcall"), "rt_equal_slow", sym("a"), sym("b")]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("la"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 6]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("la"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 6]],
                                    vec![sym("ret"), vec![None]]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("la"), 0], vec![sym("ret"), vec![sym("true")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("u<="), sym("la"), 8],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("diff"),
                                                sym("i64"),
                                                vec![
                                                    sym("xor"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 14],
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 14]
                                                ]
                                            ],
                                            vec![
                                                sym("mask"),
                                                sym("i64"),
                                                vec![sym("shr"), -1, vec![sym("shl"), vec![sym("-"), 8, sym("la")], 3]]
                                            ]
                                        ],
                                        vec![
                                            sym("ret"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("and"), sym("diff"), sym("mask")], 0],
                                                vec![sym("true")],
                                                vec![None]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u<="), sym("la"), 16],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("d0"),
                                                sym("i64"),
                                                vec![
                                                    sym("xor"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 14],
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 14]
                                                ]
                                            ],
                                            vec![
                                                sym("d1"),
                                                sym("i64"),
                                                vec![
                                                    sym("xor"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wa"), sym("la")]], 6],
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wb"), sym("la")]], 6]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("ret"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("or"), sym("d0"), sym("d1")], 0],
                                                vec![sym("true")],
                                                vec![None]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u<="), sym("la"), 32],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![
                                                    sym("=="),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 14],
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 14]
                                                ],
                                                vec![
                                                    sym("=="),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 22],
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 22]
                                                ],
                                                vec![
                                                    sym("=="),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wa"), sym("la")]], -2],
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wb"), sym("la")]], -2]
                                                ],
                                                vec![
                                                    sym("=="),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wa"), sym("la")]], 6],
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wb"), sym("la")]], 6]
                                                ]
                                            ],
                                            vec![sym("true")],
                                            vec![None]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("k"), sym("i64"), 0], vec![sym("lim"), sym("i64"), vec![sym("-"), sym("la"), 8]]],
                                    vec![
                                        sym("while"),
                                        vec![sym("u<"), sym("k"), sym("lim")],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wa"), sym("k")]], 14],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wb"), sym("k")]], 14]
                                            ],
                                            vec![sym("ret"), vec![None]]
                                        ],
                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                    ],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("=="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wa"), sym("lim")]], 14],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wb"), sym("lim")]], 14]
                                            ],
                                            vec![sym("true")],
                                            vec![None]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), vec![sym("shr"), 98, sym("ta")], 1], 0],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![sym("tailcall"), "rt_equal_slow", sym("a"), sym("b")]
                ]
            ]
        ]
    ]
}

/// Returns M4a core string allocation, indexing, concatenation, downcasing, symbol interning, and number/string conversions.
pub fn xa_air_rt_core_str_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_str_alloc_slow",
            vec![vec![sym("nbytes"), sym("i64")], vec![sym("totb"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("nbytes")],
                vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 2]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_str_alloc",
            vec![vec![sym("nbytes"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u>"), vec![sym("-"), sym("nbytes"), 1], 67108863],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("nbytes"), 0],
                    vec![sym("ret"), vec![sym("data"), "rt_d_empty"]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("nbytes"), 0],
                        vec![sym("tailcall"), "rt_prim_oob_val"],
                        vec![sym("tailcall"), "rt_err_str_big_val"]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("nbytes"), 24], -8]],
                    vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                    vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]],
                    vec![sym("tailcall"), "rt_str_alloc_slow", sym("nbytes"), sym("totb")]
                ],
                vec![sym("hp-set"), sym("nxt")],
                vec![
                    sym("let"),
                    vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16]],
                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("nbytes")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], -8, 0],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_str_alloc_any",
            vec![vec![sym("nbytes"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u<="), sym("nbytes"), 67108864],
                vec![sym("tailcall"), "rt_str_alloc", sym("nbytes")]
            ],
            vec![sym("if"), vec![sym("u>"), sym("nbytes"), 536870888], vec![sym("tailcall"), "rt_prim_oob_val"]],
            vec![
                sym("tailcall"),
                "rt_str_alloc_slow",
                sym("nbytes"),
                vec![sym("and"), vec![sym("+"), sym("nbytes"), 24], -8]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_string_length",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 2],
                    vec![sym("tailcall"), "rt_err_not_str_val"]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 6], 3]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_char_code_at",
            vec![vec![sym("s"), sym("val")], vec![sym("idx"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ],
                        vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("i"), 0],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("slen")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("slen")]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("b"),
                                sym("i8"),
                                vec![
                                    sym("load"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]],
                                    vec![sym("+"), 16, sym("i")]
                                ]
                            ]
                        ],
                        vec![
                            sym("ret"),
                            vec![sym("fix-word"), vec![sym("shl"), vec![sym("zext"), sym("i64"), sym("b")], 3]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_str_append2",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![
                                sym("or"),
                                vec![sym("xor"), vec![sym("val->i64"), sym("a")], 2],
                                vec![sym("xor"), vec![sym("val->i64"), sym("b")], 2]
                            ],
                            7
                        ],
                        0
                    ],
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                ],
                vec![sym("tailcall"), "rt_str_append2_slow", sym("a"), sym("b")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("la"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("a")]], 6]
                    ],
                    vec![
                        sym("lb"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("b")]], 6]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("la"), 0], vec![sym("ret"), sym("b")]],
                vec![sym("if"), vec![sym("=="), sym("lb"), 0], vec![sym("ret"), sym("a")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("n"), sym("i64"), vec![sym("+"), sym("la"), sym("lb")]],
                        vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                        vec![
                            sym("nxt"),
                            sym("i64"),
                            vec![sym("+"), sym("cur"), vec![sym("and"), vec![sym("+"), sym("n"), 24], -8]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), sym("n"), 67108864],
                            vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                        ],
                        vec![sym("tailcall"), "rt_str_append2_slow", sym("a"), sym("b")]
                    ],
                    vec![sym("hp-set"), sym("nxt")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], -8, 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("cur")],
                        0,
                        vec![sym("or"), vec![sym("shl"), vec![sym("-"), sym("nxt"), sym("cur")], 8], 16]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8, sym("n")],
                    vec![
                        sym("if"),
                        vec![sym("u<="), sym("la"), 16],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("la"), 8],
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("la"), 4],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("la"), 2],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), sym("cur")],
                                            16,
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("a")]], 14]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store"),
                                                sym("i16"),
                                                vec![sym("i64->ptr"), sym("cur")],
                                                16,
                                                vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("a")]], 14]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i16"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("la")]],
                                                14,
                                                vec![
                                                    sym("load"),
                                                    sym("i16"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("a")], sym("la")]],
                                                    12
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), sym("cur")],
                                            16,
                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("a")]], 14]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("la")]],
                                            12,
                                            vec![
                                                sym("load"),
                                                sym("i32"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("a")], sym("la")]],
                                                10
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("cur")],
                                        16,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("a")]], 14]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("la")]],
                                        8,
                                        vec![
                                            sym("load"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("a")], sym("la")]],
                                            6
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("db"), sym("i64"), vec![sym("+"), sym("cur"), sym("la")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("u<="), sym("lb"), 16],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), sym("lb"), 8],
                                            vec![
                                                sym("if"),
                                                vec![sym("u<"), sym("lb"), 4],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u<"), sym("lb"), 2],
                                                    vec![
                                                        sym("store"),
                                                        sym("i8"),
                                                        vec![sym("i64->ptr"), sym("db")],
                                                        16,
                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("b")]], 14]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("store"),
                                                            sym("i16"),
                                                            vec![sym("i64->ptr"), sym("db")],
                                                            16,
                                                            vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("b")]], 14]
                                                        ],
                                                        vec![
                                                            sym("store"),
                                                            sym("i16"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("db"), sym("lb")]],
                                                            14,
                                                            vec![
                                                                sym("load"),
                                                                sym("i16"),
                                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], sym("lb")]],
                                                                12
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("store"),
                                                        sym("i32"),
                                                        vec![sym("i64->ptr"), sym("db")],
                                                        16,
                                                        vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("b")]], 14]
                                                    ],
                                                    vec![
                                                        sym("store"),
                                                        sym("i32"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("db"), sym("lb")]],
                                                        12,
                                                        vec![
                                                            sym("load"),
                                                            sym("i32"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], sym("lb")]],
                                                            10
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("db")],
                                                    16,
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("b")]], 14]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("db"), sym("lb")]],
                                                    8,
                                                    vec![
                                                        sym("load"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], sym("lb")]],
                                                        6
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                                    ]
                                ],
                                vec![
                                    sym("tailcall"),
                                    "rt_str_fill_at",
                                    sym("cur"),
                                    sym("db"),
                                    vec![sym("val->i64"), sym("b")],
                                    sym("lb")
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<="), sym("lb"), 16],
                        vec![
                            sym("let"),
                            vec![vec![sym("db"), sym("i64"), vec![sym("+"), sym("cur"), sym("la")]]],
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("lb"), 8],
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("lb"), 4],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("lb"), 2],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), sym("db")],
                                            16,
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("b")]], 14]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store"),
                                                sym("i16"),
                                                vec![sym("i64->ptr"), sym("db")],
                                                16,
                                                vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("b")]], 14]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i16"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("db"), sym("lb")]],
                                                14,
                                                vec![
                                                    sym("load"),
                                                    sym("i16"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], sym("lb")]],
                                                    12
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), sym("db")],
                                            16,
                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("b")]], 14]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("db"), sym("lb")]],
                                            12,
                                            vec![
                                                sym("load"),
                                                sym("i32"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], sym("lb")]],
                                                10
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("db")],
                                        16,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("b")]], 14]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("db"), sym("lb")]],
                                        8,
                                        vec![
                                            sym("load"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], sym("lb")]],
                                            6
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("tailcall"),
                                "rt_str_fill_at",
                                sym("cur"),
                                sym("cur"),
                                vec![sym("val->i64"), sym("a")],
                                sym("la")
                            ]
                        ]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_str_fill2",
                        sym("cur"),
                        vec![sym("val->i64"), sym("a")],
                        sym("la"),
                        vec![sym("val->i64"), sym("b")],
                        sym("lb")
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_str_fill2",
            vec![
                vec![sym("dst"), sym("i64")],
                vec![sym("wa"), sym("i64")],
                vec![sym("la"), sym("i64")],
                vec![sym("wb"), sym("i64")],
                vec![sym("lb"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u>="), sym("la"), 64],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), 16]],
                    vec![sym("i64->ptr"), vec![sym("+"), sym("wa"), 14]],
                    sym("la")
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("off"), sym("i64"), 8], vec![sym("lim"), sym("i64"), vec![sym("-"), sym("la"), 8]]],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("dst")],
                        16,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 14]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("la")]],
                        8,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wa"), sym("la")]], 6]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("u<"), sym("off"), sym("lim")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("off")]],
                            16,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wa"), sym("off")]], 14]
                        ],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]
                    ]
                ]
            ],
            vec![
                sym("tailcall"),
                "rt_str_fill_at",
                sym("dst"),
                vec![sym("+"), sym("dst"), sym("la")],
                sym("wb"),
                sym("lb")
            ]
        ],
        vec![
            sym("routine"),
            "rt_str_append2_slow",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wa"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wb"), 7], 2]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("la"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 2]], 8]
                        ],
                        vec![
                            sym("lb"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 2]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("la"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_sb_charge", 1], vec![sym("ret"), sym("b")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("lb"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_sb_charge", 1], vec![sym("ret"), sym("a")]]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_sb_charge",
                        vec![sym("+"), 1, vec![sym("shr"), vec![sym("+"), sym("la"), sym("lb")], 6]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("out"),
                                sym("val"),
                                vec![sym("call"), "rt_str_alloc", vec![sym("+"), sym("la"), sym("lb")]]
                            ],
                            vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]],
                            vec![sym("oa"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("a")], 2]],
                            vec![sym("ob"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("b")], 2]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("la"), 64],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("da"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]]],
                                    vec![sym("sa"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("oa"), 16]]],
                                    vec![sym("k"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<="), vec![sym("+"), sym("k"), 8], sym("la")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        sym("da"),
                                        sym("k"),
                                        vec![sym("load"), sym("i64"), sym("sa"), sym("k")]
                                    ],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), sym("la")],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        sym("da"),
                                        sym("k"),
                                        vec![sym("load"), sym("i8"), sym("sa"), sym("k")]
                                    ],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                ]
                            ],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                                vec![sym("i64->ptr"), vec![sym("+"), sym("oa"), 16]],
                                sym("la")
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("lb"), 64],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("db"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("oo"), 16], sym("la")]]
                                    ],
                                    vec![sym("sb"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ob"), 16]]],
                                    vec![sym("k"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<="), vec![sym("+"), sym("k"), 8], sym("lb")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        sym("db"),
                                        sym("k"),
                                        vec![sym("load"), sym("i64"), sym("sb"), sym("k")]
                                    ],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), sym("lb")],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        sym("db"),
                                        sym("k"),
                                        vec![sym("load"), sym("i8"), sym("sb"), sym("k")]
                                    ],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                ]
                            ],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("oo"), 16], sym("la")]],
                                vec![sym("i64->ptr"), vec![sym("+"), sym("ob"), 16]],
                                sym("lb")
                            ]
                        ],
                        vec![sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_string_append",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("tailcall"),
                    "rt_variadic_string_append",
                    vec![None],
                    sym("argc"),
                    vec![sym("ptr->i64"), sym("argv")]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("tot"), sym("i64"), 0], vec![sym("i"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("argc")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ws"),
                                sym("i64"),
                                vec![sym("val->i64"), vec![sym("loadx"), sym("val"), sym("argv"), sym("i"), 8, 0]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                            vec![
                                sym("tailcall"),
                                "rt_variadic_string_append",
                                vec![None],
                                sym("argc"),
                                vec![sym("ptr->i64"), sym("argv")]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("tot"),
                            vec![sym("+"), sym("tot"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tot"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                        vec![
                            sym("nxt"),
                            sym("i64"),
                            vec![sym("+"), sym("cur"), vec![sym("and"), vec![sym("+"), sym("tot"), 24], -8]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), sym("tot"), 67108864],
                            vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_variadic_string_append",
                            vec![None],
                            sym("argc"),
                            vec![sym("ptr->i64"), sym("argv")]
                        ]
                    ],
                    vec![sym("hp-set"), sym("nxt")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], -8, 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("cur")],
                        0,
                        vec![sym("or"), vec![sym("shl"), vec![sym("-"), sym("nxt"), sym("cur")], 8], 16]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8, sym("tot")],
                    vec![
                        sym("tailcall"),
                        "rt_str_append_fill",
                        sym("cur"),
                        sym("argc"),
                        vec![sym("ptr->i64"), sym("argv")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_str_append_fill",
            vec![vec![sym("dst"), sym("i64")], vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("dw"), sym("i64"), sym("dst")], vec![sym("i"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("argc")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("ws"),
                                sym("i64"),
                                vec![
                                    sym("val->i64"),
                                    vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]
                                ]
                            ],
                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("n"), 0],
                            vec![
                                sym("if"),
                                vec![sym("u<="), sym("n"), 16],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("n"), 8],
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), sym("n"), 4],
                                            vec![
                                                sym("if"),
                                                vec![sym("u<"), sym("n"), 2],
                                                vec![
                                                    sym("store"),
                                                    sym("i8"),
                                                    vec![sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ws")], 14]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("store"),
                                                        sym("i16"),
                                                        vec![sym("i64->ptr"), sym("dw")],
                                                        16,
                                                        vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("ws")], 14]
                                                    ],
                                                    vec![
                                                        sym("store"),
                                                        sym("i16"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("n")]],
                                                        14,
                                                        vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("n")]], 12]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("store"),
                                                    sym("i32"),
                                                    vec![sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("ws")], 14]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i32"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("n")]],
                                                    12,
                                                    vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("n")]], 10]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("dw")],
                                                16,
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 14]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("n")]],
                                                8,
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("n")]], 6]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("dw"), vec![sym("+"), sym("dw"), sym("n")]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("off"), sym("i64"), 8], vec![sym("lim"), sym("i64"), vec![sym("-"), sym("n"), 8]]],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("dw")],
                                        16,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 14]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("n")]],
                                        8,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("n")]], 6]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("u<"), sym("off"), sym("lim")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("off")]],
                                            16,
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("off")]], 14]
                                        ],
                                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]
                                    ],
                                    vec![sym("set!"), sym("dw"), vec![sym("+"), sym("dw"), vec![sym("+"), sym("lim"), 8]]]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("dst"), 2]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_variadic_string_append",
            vec![vec![sym("args"), sym("val")], vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_sb_charge", vec![sym("+"), 1, sym("argc")]],
            vec![
                sym("let"),
                vec![
                    vec![sym("av"), sym("i64"), sym("argv")],
                    vec![sym("tot"), sym("i64"), 0],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("argc")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("s"), sym("val"), vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]],
                            vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("argc"), 1030],
                                    vec![sym("call-void"), "rt_err_expects", vec![sym("data"), "rt_d_efs_sapp"], sym("ws")],
                                    vec![sym("call-void"), "rt_err_not_str"]
                                ],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("tot"),
                            vec![
                                sym("+"),
                                sym("tot"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tot"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                vec![
                    sym("call-void"),
                    "rt_sb_charge",
                    vec![sym("shr"), vec![sym("if"), vec![sym("u>"), sym("tot"), 67108864], 67108864, sym("tot")], 6]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("tot")]],
                        vec![sym("dst_off"), sym("i64"), 0],
                        vec![sym("j"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("j"), sym("argc")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("s"), sym("val"), vec![sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]],
                                vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                                vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os")], 8]],
                                vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("slen"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("slen"), 64],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("da"),
                                                sym("ptr"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("oo"), 16], sym("dst_off")]]
                                            ],
                                            vec![sym("sa"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]]],
                                            vec![sym("k"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<="), vec![sym("+"), sym("k"), 8], sym("slen")],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                sym("da"),
                                                sym("k"),
                                                vec![sym("load"), sym("i64"), sym("sa"), sym("k")]
                                            ],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("k"), sym("slen")],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                sym("da"),
                                                sym("k"),
                                                vec![sym("load"), sym("i8"), sym("sa"), sym("k")]
                                            ],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                        ]
                                    ],
                                    vec![
                                        sym("memcpy"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("oo"), 16], sym("dst_off")]],
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]],
                                        sym("slen")
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("dst_off"), vec![sym("+"), sym("dst_off"), sym("slen")]],
                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                        ]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_string_join",
            vec![vec![sym("lst"), sym("val")], vec![sym("sep"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("sep")], 7], 2],
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                ],
                vec![sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("c"), sym("i64"), vec![sym("val->i64"), sym("lst")]],
                    vec![sym("cnt"), sym("i64"), 0],
                    vec![sym("sum"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), sym("c"), 7], 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("we"),
                                sym("i64"),
                                vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("c")], 7]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("we"), 7], 2],
                            vec![sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
                        ],
                        vec![
                            sym("set!"),
                            sym("sum"),
                            vec![sym("+"), sym("sum"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("we")], 6]]
                        ],
                        vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
                        vec![
                            sym("set!"),
                            sym("c"),
                            vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("c")], 15]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("c"), 7],
                    vec![sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
                ],
                vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("cnt"), 1],
                    vec![
                        sym("ret"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("lst")]], 7]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("tot"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                sym("sum"),
                                vec![
                                    sym("*"),
                                    vec![sym("-"), sym("cnt"), 1],
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("sep")]], 6]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("tot"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                            vec![
                                sym("nxt"),
                                sym("i64"),
                                vec![sym("+"), sym("cur"), vec![sym("and"), vec![sym("+"), sym("tot"), 24], -8]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), sym("tot"), 67108864],
                                vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                            ],
                            vec![sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], -8, 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("cur")],
                            0,
                            vec![sym("or"), vec![sym("shl"), vec![sym("-"), sym("nxt"), sym("cur")], 8], 16]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8, sym("tot")],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("sep")]], 6],
                                0
                            ],
                            vec![sym("tailcall"), "rt_str_join_fill0", sym("cur"), vec![sym("val->i64"), sym("lst")]]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_str_join_fill",
                            sym("cur"),
                            vec![sym("val->i64"), sym("lst")],
                            vec![sym("val->i64"), sym("sep")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_str_join_fill0",
            vec![vec![sym("dst"), sym("i64")], vec![sym("c"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("dst")]],
                    vec![sym("cv"), sym("val"), vec![sym("i64->val"), sym("c")]]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), vec![sym("val->i64"), sym("cv")], 7],
                    vec![
                        sym("let"),
                        vec![vec![sym("wv"), sym("val"), vec![sym("load"), sym("val"), sym("cv"), 7]]],
                        vec![
                            sym("if"),
                            vec![sym("u<="), vec![sym("load"), sym("i64"), sym("wv"), 6], 16],
                            vec![
                                sym("let"),
                                vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("wv"), 6]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("n"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), sym("n"), 8],
                                            vec![
                                                sym("if"),
                                                vec![sym("u<"), sym("n"), 4],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u<"), sym("n"), 2],
                                                    vec![sym("store"), sym("i8"), sym("dp"), 16, vec![sym("load"), sym("i8"), sym("wv"), 14]],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("store"), sym("i16"), sym("dp"), 16, vec![sym("load"), sym("i16"), sym("wv"), 14]],
                                                        vec![
                                                            sym("store"),
                                                            sym("i16"),
                                                            vec![sym("ptr+"), sym("dp"), sym("n")],
                                                            14,
                                                            vec![
                                                                sym("load"),
                                                                sym("i16"),
                                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("wv")], sym("n")]],
                                                                12
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i32"), sym("dp"), 16, vec![sym("load"), sym("i32"), sym("wv"), 14]],
                                                    vec![
                                                        sym("store"),
                                                        sym("i32"),
                                                        vec![sym("ptr+"), sym("dp"), sym("n")],
                                                        12,
                                                        vec![
                                                            sym("load"),
                                                            sym("i32"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("wv")], sym("n")]],
                                                            10
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i64"), sym("dp"), 16, vec![sym("load"), sym("i64"), sym("wv"), 14]],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("ptr+"), sym("dp"), sym("n")],
                                                    8,
                                                    vec![
                                                        sym("load"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("wv")], sym("n")]],
                                                        6
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), sym("n")]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("wv"), 6]],
                                    vec![sym("off"), sym("i64"), 8],
                                    vec![sym("lim"), sym("i64"), vec![sym("-"), sym("n"), 8]]
                                ],
                                vec![sym("store"), sym("i64"), sym("dp"), 16, vec![sym("load"), sym("i64"), sym("wv"), 14]],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("ptr+"), sym("dp"), sym("n")],
                                    8,
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("wv")], sym("n")]],
                                        6
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("u<"), sym("off"), sym("lim")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("ptr+"), sym("dp"), sym("off")],
                                        16,
                                        vec![
                                            sym("load"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("wv")], sym("off")]],
                                            14
                                        ]
                                    ],
                                    vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]
                                ],
                                vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), vec![sym("+"), sym("lim"), 8]]]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cv"), vec![sym("load"), sym("val"), sym("cv"), 15]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("dst"), 2]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_str_join_fill",
            vec![vec![sym("dst"), sym("i64")], vec![sym("c"), sym("i64")], vec![sym("wsep"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("dw"), sym("i64"), sym("dst")]],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("we"),
                                sym("i64"),
                                vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("c")], 7]]
                            ],
                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("we")], 6]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("n"), 0],
                            vec![
                                sym("if"),
                                vec![sym("u<="), sym("n"), 16],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("n"), 8],
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), sym("n"), 4],
                                            vec![
                                                sym("if"),
                                                vec![sym("u<"), sym("n"), 2],
                                                vec![
                                                    sym("store"),
                                                    sym("i8"),
                                                    vec![sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("we")], 14]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("store"),
                                                        sym("i16"),
                                                        vec![sym("i64->ptr"), sym("dw")],
                                                        16,
                                                        vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("we")], 14]
                                                    ],
                                                    vec![
                                                        sym("store"),
                                                        sym("i16"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("n")]],
                                                        14,
                                                        vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), vec![sym("+"), sym("we"), sym("n")]], 12]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("store"),
                                                    sym("i32"),
                                                    vec![sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("we")], 14]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i32"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("n")]],
                                                    12,
                                                    vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("we"), sym("n")]], 10]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("dw")],
                                                16,
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("we")], 14]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("n")]],
                                                8,
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("we"), sym("n")]], 6]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("dw"), vec![sym("+"), sym("dw"), sym("n")]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("off"), sym("i64"), 8], vec![sym("lim"), sym("i64"), vec![sym("-"), sym("n"), 8]]],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("dw")],
                                        16,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("we")], 14]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("n")]],
                                        8,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("we"), sym("n")]], 6]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("u<"), sym("off"), sym("lim")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("off")]],
                                            16,
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("we"), sym("off")]], 14]
                                        ],
                                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]
                                    ],
                                    vec![sym("set!"), sym("dw"), vec![sym("+"), sym("dw"), vec![sym("+"), sym("lim"), 8]]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("c"),
                        vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("c")], 15]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("c"), 7], vec![sym("break")]],
                    vec![
                        sym("let"),
                        vec![vec![sym("sl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wsep")], 6]]],
                        vec![
                            sym("if"),
                            vec![sym("u<="), sym("sl"), 16],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("sl"), 8],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("sl"), 4],
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), sym("sl"), 2],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                vec![sym("i64->ptr"), sym("dw")],
                                                16,
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("wsep")], 14]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("store"),
                                                    sym("i16"),
                                                    vec![sym("i64->ptr"), sym("dw")],
                                                    16,
                                                    vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("wsep")], 14]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i16"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("sl")]],
                                                    14,
                                                    vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), vec![sym("+"), sym("wsep"), sym("sl")]], 12]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store"),
                                                sym("i32"),
                                                vec![sym("i64->ptr"), sym("dw")],
                                                16,
                                                vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("wsep")], 14]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i32"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("sl")]],
                                                12,
                                                vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("wsep"), sym("sl")]], 10]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("dw")],
                                            16,
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wsep")], 14]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("sl")]],
                                            8,
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wsep"), sym("sl")]], 6]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("dw"), vec![sym("+"), sym("dw"), sym("sl")]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("off"), sym("i64"), 8], vec![sym("lim"), sym("i64"), vec![sym("-"), sym("sl"), 8]]],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("dw")],
                                    16,
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wsep")], 14]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("sl")]],
                                    8,
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wsep"), sym("sl")]], 6]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("u<"), sym("off"), sym("lim")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("dw"), sym("off")]],
                                        16,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("wsep"), sym("off")]], 14]
                                    ],
                                    vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]
                                ],
                                vec![sym("set!"), sym("dw"), vec![sym("+"), sym("dw"), vec![sym("+"), sym("lim"), 8]]]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("dst"), 2]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_string_join_slow",
            vec![vec![sym("lst"), sym("val")], vec![sym("sep"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("wsep"), sym("i64"), vec![sym("val->i64"), sym("sep")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wsep"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("call-void"), "rt_sb_charge", 1],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cur"), sym("val"), sym("lst")],
                        vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                        vec![sym("cnt"), sym("i64"), 0],
                        vec![sym("sum"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                        vec![sym("if"), vec![sym("=="), sym("sb"), 2], vec![sym("call-void"), "rt_sb_charge", 1]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("cp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]]
                                ],
                                vec![sym("el"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 8]],
                                vec![sym("we"), sym("i64"), vec![sym("val->i64"), sym("el")]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), sym("we"), 7], 2],
                                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("elen"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("we"), 2]], 8]
                                    ]
                                ],
                                vec![sym("set!"), sym("sum"), vec![sym("+"), sym("sum"), sym("elen")]],
                                vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
                                vec![sym("set!"), sym("cur"), vec![sym("load"), sym("val"), sym("cp"), 16]]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("cnt"), 1],
                        vec![
                            sym("ret"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("lst")], 1]],
                                8
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("seplen"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("sep")], 2]],
                                    8
                                ]
                            ],
                            vec![
                                sym("tot"),
                                sym("i64"),
                                vec![sym("+"), sym("sum"), vec![sym("*"), vec![sym("-"), sym("cnt"), 1], sym("seplen")]]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("tot"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sb"), 2],
                            vec![
                                sym("call-void"),
                                "rt_sb_charge",
                                vec![sym("shr"), vec![sym("if"), vec![sym("u>"), sym("tot"), 67108864], 67108864, sym("tot")], 6]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("tot")]],
                                vec![sym("dst_off"), sym("i64"), 0],
                                vec![sym("c2"), sym("val"), sym("lst")],
                                vec![sym("fst"), sym("i64"), 1]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("c2")], 7], 1],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("fst"), 0],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("sep")], 2]],
                                            vec![sym("sl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os")], 8]],
                                            vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("sl"), 0],
                                            vec![
                                                sym("memcpy"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("oo"), 16], sym("dst_off")]],
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]],
                                                sym("sl")
                                            ]
                                        ],
                                        vec![sym("set!"), sym("dst_off"), vec![sym("+"), sym("dst_off"), sym("sl")]]
                                    ]
                                ],
                                vec![sym("set!"), sym("fst"), 0],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("cp"),
                                            sym("ptr"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]]
                                        ],
                                        vec![sym("el"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 8]],
                                        vec![sym("tl"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 16]],
                                        vec![sym("oe"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("el")], 2]],
                                        vec![sym("el_len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oe")], 8]],
                                        vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("el_len"), 0],
                                        vec![
                                            sym("memcpy"),
                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("oo"), 16], sym("dst_off")]],
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("oe"), 16]],
                                            sym("el_len")
                                        ]
                                    ],
                                    vec![sym("set!"), sym("dst_off"), vec![sym("+"), sym("dst_off"), sym("el_len")]],
                                    vec![sym("set!"), sym("c2"), sym("tl")]
                                ]
                            ],
                            vec![sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_substring",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")], vec![sym("end"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![
                                sym("or"),
                                vec![sym("xor"), vec![sym("val->i64"), sym("s")], 2],
                                vec![sym("or"), vec![sym("val->i64"), sym("start")], vec![sym("val->i64"), sym("end")]]
                            ],
                            7
                        ],
                        0
                    ],
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                ],
                vec![sym("tailcall"), "rt_substring_slow", sym("s"), sym("start"), sym("end")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("slen"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("s")]], 6]
                    ],
                    vec![sym("si"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("start")], 3]],
                    vec![sym("ei"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("end")], 3]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("si"), sym("slen")],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("si"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("si"), vec![sym("+"), sym("si"), sym("slen")]],
                            vec![sym("if"), vec![sym("<"), sym("si"), 0], vec![sym("set!"), sym("si"), 0]]
                        ],
                        vec![sym("set!"), sym("si"), sym("slen")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("ei"), sym("slen")],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("ei"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("ei"), vec![sym("+"), sym("ei"), sym("slen")]],
                            vec![sym("if"), vec![sym("<"), sym("ei"), 0], vec![sym("set!"), sym("ei"), 0]]
                        ],
                        vec![sym("set!"), sym("ei"), sym("slen")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("n"), sym("i64"), vec![sym("-"), sym("ei"), sym("si")]]],
                    vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                    vec![sym("if"), vec![sym("=="), sym("n"), sym("slen")], vec![sym("ret"), sym("s")]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                            vec![
                                sym("nxt"),
                                sym("i64"),
                                vec![sym("+"), sym("cur"), vec![sym("and"), vec![sym("+"), sym("n"), 24], -8]]
                            ],
                            vec![sym("w"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("s")], sym("si")]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), sym("n"), 67108864],
                                vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                            ],
                            vec![sym("tailcall"), "rt_substring_slow", sym("s"), sym("start"), sym("end")]
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], -8, 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("cur")],
                            0,
                            vec![sym("or"), vec![sym("shl"), vec![sym("-"), sym("nxt"), sym("cur")], 8], 16]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8, sym("n")],
                        vec![
                            sym("if"),
                            vec![sym("u<="), sym("n"), 16],
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("n"), 8],
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("n"), 4],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("n"), 2],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                vec![sym("i64->ptr"), sym("cur")],
                                                16,
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("w")], 14]
                                            ],
                                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store"),
                                                sym("i16"),
                                                vec![sym("i64->ptr"), sym("cur")],
                                                16,
                                                vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("w")], 14]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i16"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("n")]],
                                                14,
                                                vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("n")]], 12]
                                            ],
                                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), sym("cur")],
                                            16,
                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("w")], 14]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("n")]],
                                            12,
                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("n")]], 10]
                                        ],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("cur")],
                                        16,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 14]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("n")]],
                                        8,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("n")]], 6]
                                    ],
                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                                ]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_str_fill_long", sym("cur"), sym("w"), sym("n")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_str_fill_long",
            vec![vec![sym("dst"), sym("i64")], vec![sym("w"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u>="), sym("n"), 64],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), 16]],
                    vec![sym("i64->ptr"), vec![sym("+"), sym("w"), 14]],
                    sym("n")
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("off"), sym("i64"), 8], vec![sym("lim"), sym("i64"), vec![sym("-"), sym("n"), 8]]],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("dst")],
                        16,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 14]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("n")]],
                        8,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("n")]], 6]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("u<"), sym("off"), sym("lim")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("off")]],
                            16,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("off")]], 14]
                        ],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]
                    ]
                ]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("dst"), 2]]]
        ],
        vec![
            sym("routine"),
            "rt_str_fill_at",
            vec![
                vec![sym("dst"), sym("i64")],
                vec![sym("d"), sym("i64")],
                vec![sym("w"), sym("i64")],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u<="), sym("n"), 16],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("n"), 8],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("n"), 4],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("n"), 2],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("d")],
                                16,
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("w")], 14]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("d")],
                                    16,
                                    vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("w")], 14]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("d"), sym("n")]],
                                    14,
                                    vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("n")]], 12]
                                ]
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("d")],
                                16,
                                vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("w")], 14]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("d"), sym("n")]],
                                12,
                                vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("n")]], 10]
                            ]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("d")],
                            16,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 14]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("d"), sym("n")]],
                            8,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("n")]], 6]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), sym("n"), 64],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("d"), 16]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("w"), 14]],
                        sym("n")
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("off"), sym("i64"), 8], vec![sym("lim"), sym("i64"), vec![sym("-"), sym("n"), 8]]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("d")],
                            16,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 14]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("d"), sym("n")]],
                            8,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("n")]], 6]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("u<"), sym("off"), sym("lim")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("d"), sym("off")]],
                                16,
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("off")]], 14]
                            ],
                            vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]
                        ]
                    ]
                ]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("dst"), 2]]]
        ],
        vec![
            sym("routine"),
            "rt_substring_slow",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")], vec![sym("end"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("w1"), sym("i64"), vec![sym("val->i64"), sym("start")]],
                    vec![sym("w2"), sym("i64"), vec![sym("val->i64"), sym("end")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("w1"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("w2"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ],
                        vec![sym("si"), sym("i64"), vec![sym("sar"), sym("w1"), 3]],
                        vec![sym("ei"), sym("i64"), vec![sym("sar"), sym("w2"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("si"), 0],
                        vec![sym("set!"), sym("si"), vec![sym("+"), sym("si"), sym("slen")]]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("si"), 0], vec![sym("set!"), sym("si"), 0]],
                    vec![sym("if"), vec![sym(">"), sym("si"), sym("slen")], vec![sym("set!"), sym("si"), sym("slen")]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("ei"), 0],
                        vec![sym("set!"), sym("ei"), vec![sym("+"), sym("ei"), sym("slen")]]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("ei"), 0], vec![sym("set!"), sym("ei"), 0]],
                    vec![sym("if"), vec![sym(">"), sym("ei"), sym("slen")], vec![sym("set!"), sym("ei"), sym("slen")]],
                    vec![
                        sym("let"),
                        vec![vec![sym("sub_len"), sym("i64"), vec![sym("-"), sym("ei"), sym("si")]]],
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("sub_len"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_sb_charge", 1],
                                vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]
                            ]
                        ],
                        vec![sym("call-void"), "rt_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("sub_len"), 6]]],
                        vec![sym("if"), vec![sym("=="), sym("sub_len"), sym("slen")], vec![sym("ret"), sym("s")]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc_any", sym("sub_len")]],
                                vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]],
                                vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]]
                            ],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("os"), 16], sym("si")]],
                                sym("sub_len")
                            ],
                            vec![sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_string_downcase_slow",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![
                        sym("slen"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                    ]
                ],
                vec![sym("call-void"), "rt_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("slen"), 6]]],
                vec![sym("if"), vec![sym("=="), sym("slen"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16]]],
                        vec![sym("m80"), sym("i64"), -9187201950435737472],
                        vec![sym("c3f"), sym("i64"), 4557430888798830399],
                        vec![sym("c25"), sym("i64"), 2676586395008836901],
                        vec![sym("has_up"), sym("i64"), 0],
                        vec![sym("si"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<="), vec![sym("+"), sym("si"), 8], sym("slen")],
                        vec![
                            sym("let"),
                            vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), sym("si")]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("w"), sym("m80")], 0],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("!="),
                                        vec![
                                            sym("and"),
                                            vec![sym("xor"), vec![sym("+"), sym("w"), sym("c3f")], vec![sym("+"), sym("w"), sym("c25")]],
                                            sym("m80")
                                        ],
                                        0
                                    ],
                                    vec![sym("progn"), vec![sym("set!"), sym("has_up"), 1], vec![sym("break")]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("e8"), sym("i64"), vec![sym("+"), sym("si"), 8]],
                                        vec![sym("j"), sym("i64"), sym("si")]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("j"), sym("e8")],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("c"),
                                                    sym("i64"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("j")]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u<"), vec![sym("-"), sym("c"), 65], 26],
                                                vec![sym("progn"), vec![sym("set!"), sym("has_up"), 1], vec![sym("break")]]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                    ],
                                    vec![sym("if"), vec![sym("!="), sym("has_up"), 0], vec![sym("break")]]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("si"), vec![sym("+"), sym("si"), 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("has_up"), 0],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("si"), sym("slen")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("c"),
                                        sym("i64"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("si")]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), vec![sym("-"), sym("c"), 65], 26],
                                    vec![sym("progn"), vec![sym("set!"), sym("has_up"), 1], vec![sym("break")]]
                                ]
                            ],
                            vec![sym("set!"), sym("si"), vec![sym("+"), sym("si"), 1]]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("has_up"), 0], vec![sym("ret"), sym("s")]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc_any", sym("slen")]],
                        vec![
                            sym("oo"),
                            sym("i64"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]
                        ],
                        vec![sym("os"), sym("i64"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]],
                        vec![sym("m80"), sym("i64"), -9187201950435737472],
                        vec![sym("c3f"), sym("i64"), 4557430888798830399],
                        vec![sym("c25"), sym("i64"), 2676586395008836901],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("slen")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("w"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), sym("i")]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("w"), sym("m80")], 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("up"),
                                            sym("i64"),
                                            vec![
                                                sym("and"),
                                                vec![sym("xor"), vec![sym("+"), sym("w"), sym("c3f")], vec![sym("+"), sym("w"), sym("c25")]],
                                                sym("m80")
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), sym("i")]],
                                        0,
                                        vec![sym("or"), sym("w"), vec![sym("shr"), sym("up"), 2]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("e8"), sym("i64"), vec![sym("+"), sym("i"), 8]], vec![sym("j"), sym("i64"), sym("i")]],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("j"), sym("e8")],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("c"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("os")], sym("j")]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u<"), vec![sym("-"), sym("c"), 65], 26],
                                                vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 32]]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                vec![sym("i64->ptr"), sym("oo")],
                                                sym("j"),
                                                vec![sym("trunc"), sym("i8"), sym("c")]
                                            ],
                                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("slen")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("os")], sym("i")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u<"), vec![sym("-"), sym("c"), 65], 26],
                                vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 32]]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("oo")],
                                sym("i"),
                                vec![sym("trunc"), sym("i8"), sym("c")]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_string_downcase",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("tailcall"), "rt_err_not_str_val"]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("tailcall"), "rt_string_downcase_slow", sym("s")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]],
                    vec![sym("if"), vec![sym("=="), sym("slen"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]],
                            vec![sym("w"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<="), sym("slen"), 8],
                            vec![
                                sym("set!"),
                                sym("w"),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), sym("sp"), 0],
                                    vec![sym("shr"), -1, vec![sym("shl"), vec![sym("-"), 8, sym("slen")], 3]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("si"), sym("i64"), 0], vec![sym("lim"), sym("i64"), vec![sym("-"), sym("slen"), 8]]],
                                vec![
                                    sym("while"),
                                    vec![sym("u<"), sym("si"), sym("lim")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("cw"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), sym("si")]],
                                            vec![sym("lo"), sym("i64"), vec![sym("and"), sym("cw"), 9187201950435737471]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                vec![
                                                    sym("and"),
                                                    vec![
                                                        sym("and"),
                                                        vec![
                                                            sym("xor"),
                                                            vec![sym("+"), sym("lo"), 4557430888798830399],
                                                            vec![sym("+"), sym("lo"), 2676586395008836901]
                                                        ],
                                                        vec![sym("xor"), sym("cw"), -1]
                                                    ],
                                                    -9187201950435737472
                                                ],
                                                0
                                            ],
                                            vec![sym("tailcall"), "rt_string_downcase_slow", sym("s")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("si"), vec![sym("+"), sym("si"), 8]]
                                ],
                                vec![sym("set!"), sym("w"), vec![sym("load"), sym("i64"), sym("sp"), sym("lim")]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("lo"), sym("i64"), vec![sym("and"), sym("w"), 9187201950435737471]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("and"),
                                        vec![
                                            sym("and"),
                                            vec![
                                                sym("xor"),
                                                vec![sym("+"), sym("lo"), 4557430888798830399],
                                                vec![sym("+"), sym("lo"), 2676586395008836901]
                                            ],
                                            vec![sym("xor"), sym("w"), -1]
                                        ],
                                        -9187201950435737472
                                    ],
                                    0
                                ],
                                vec![sym("tailcall"), "rt_string_downcase_slow", sym("s")]
                            ]
                        ],
                        vec![sym("ret"), sym("s")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_string_ref",
            vec![vec![sym("s"), sym("val")], vec![sym("idx"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ],
                        vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("i"), 0],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("slen")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("slen")]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 1]],
                            vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                            vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]],
                            vec![
                                sym("b"),
                                sym("i8"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]], sym("i")]
                            ]
                        ],
                        vec![sym("store"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]], 0, sym("b")],
                        vec![sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_char_code",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 2],
                    vec![sym("tailcall"), "rt_err_not_str_val"]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 6]]],
                    vec![sym("if"), vec![sym("<="), sym("slen"), 0], vec![sym("ret"), vec![sym("i64->val"), 0]]],
                    vec![
                        sym("let"),
                        vec![vec![sym("b"), sym("i8"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("w")], 14]]],
                        vec![
                            sym("ret"),
                            vec![sym("fix-word"), vec![sym("shl"), vec![sym("zext"), sym("i64"), sym("b")], 3]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_symbol_to_string",
            vec![vec![sym("sym"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sym")]]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), vec![sym("-"), sym("w"), 3], 7], 0],
                    vec![sym("ret"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("w")], 5]]
                ],
                vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![sym("data"), "rt_d_nil"]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("w"), vec![sym("val->i64"), vec![sym("true")]]],
                    vec![sym("ret"), vec![sym("data"), "rt_d_t"]]
                ],
                vec![sym("tailcall"), "rt_err_type_val"]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_string_to_symbol",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("os"), sym("i64"), vec![sym("-"), sym("ws"), 2]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os")], 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("slen"), 1],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c0"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]], 0]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("=="), sym("c0"), 116], vec![sym("=="), sym("c0"), 84]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("tv"), sym("i64"), vec![sym("val->i64"), vec![sym("true")]]]],
                                    vec![sym("if"), vec![sym("!="), sym("tv"), 7], vec![sym("ret"), vec![sym("i64->val"), sym("tv")]]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("h"), sym("i64"), -3750763034362895579], vec![sym("i"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("slen")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("c"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]], sym("i")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym(">="), sym("c"), 65], vec![sym("<="), sym("c"), 90]],
                                    vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 32]]
                                ],
                                vec![sym("set!"), sym("h"), vec![sym("*"), vec![sym("xor"), sym("h"), sym("c")], 1099511628211]],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("i64"), vec![sym("tc-load"), sym("weak-sym-head")]]],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], sym("h")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("nv"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("cur")], 8]],
                                            vec![sym("no"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("nv")], 2]],
                                            vec![sym("nl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("no")], 8]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("nl"), sym("slen")],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("eq_p"), sym("i64"), 1], vec![sym("k"), sym("i64"), 0]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<"), sym("k"), sym("slen")],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("c1"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("zext"),
                                                                    sym("i64"),
                                                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]], sym("k")]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("c2"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("zext"),
                                                                    sym("i64"),
                                                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("no"), 16]], sym("k")]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("and"), vec![sym(">="), sym("c1"), 65], vec![sym("<="), sym("c1"), 90]],
                                                            vec![sym("set!"), sym("c1"), vec![sym("+"), sym("c1"), 32]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("c1"), sym("c2")],
                                                            vec![sym("progn"), vec![sym("set!"), sym("eq_p"), 0], vec![sym("break")]]
                                                        ],
                                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("eq_p"), 0],
                                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 3]]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("nm"), sym("val"), vec![sym("call"), "rt_b_string_downcase", sym("s")]],
                                vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 32]],
                                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                                vec![sym("head"), sym("i64"), vec![sym("tc-load"), sym("weak-sym-head")]]
                            ],
                            vec![sym("store"), sym("i64"), sym("pp"), 0, 8216],
                            vec![sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
                            vec![sym("store"), sym("i64"), sym("pp"), 16, sym("h")],
                            vec![sym("store"), sym("i64"), sym("pp"), 24, sym("head")],
                            vec![sym("tc-store"), sym("weak-sym-head"), sym("p")],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_intern_buf",
            vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("n")]]],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]]],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]],
                            vec![sym("i64->ptr"), sym("buf")],
                            sym("n")
                        ]
                    ]
                ],
                vec![sym("tailcall"), "rt_b_string_to_symbol", sym("s")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sym",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), vec![sym("val->i64"), sym("x")], 7]]],
                vec![sym("if"), vec![sym("=="), sym("tg"), 3], vec![sym("ret"), sym("x")]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 2],
                    vec![sym("tailcall"), "rt_b_string_to_symbol", sym("x")]
                ],
                vec![sym("call-void"), "rt_err_user"],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_str",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![sym("if"), vec![sym("=="), sym("tg"), 2], vec![sym("ret"), sym("x")]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 0],
                    vec![sym("tailcall"), "rt_b_number_to_string", sym("x")]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("tg"), 3], vec![sym("=="), sym("w"), 7]],
                    vec![sym("tailcall"), "rt_b_symbol_to_string", sym("x")]
                ],
                vec![sym("tailcall"), "rt_b_format_sexp", sym("x")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_number_to_string",
            vec![vec![sym("n"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("n")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("x"), sym("i64"), vec![sym("sar"), sym("w"), 3]],
                        vec![sym("neg"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("x"), 0], 1, 0]],
                        vec![
                            sym("u"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("<"), sym("x"), 0], vec![sym("-"), 0, sym("x")], sym("x")]
                        ],
                        vec![sym("tmp"), sym("i64"), sym("u")],
                        vec![sym("nd"), sym("i64"), 1]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("u>="), sym("tmp"), 10],
                        vec![sym("set!"), sym("nd"), vec![sym("+"), sym("nd"), 1]],
                        vec![sym("set!"), sym("tmp"), vec![sym("udiv"), sym("tmp"), 10]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("tot"), sym("i64"), vec![sym("+"), sym("nd"), sym("neg")]],
                            vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("tot")]],
                            vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]],
                            vec![sym("idx"), sym("i64"), vec![sym("-"), sym("tot"), 1]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("u>="), sym("u"), 10],
                            vec![
                                sym("let"),
                                vec![vec![sym("d"), sym("i64"), vec![sym("+"), vec![sym("urem"), sym("u"), 10], 48]]],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                                    sym("idx"),
                                    vec![sym("trunc"), sym("i8"), sym("d")]
                                ],
                                vec![sym("set!"), sym("u"), vec![sym("udiv"), sym("u"), 10]],
                                vec![sym("set!"), sym("idx"), vec![sym("-"), sym("idx"), 1]]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                            sym("idx"),
                            vec![sym("trunc"), sym("i8"), vec![sym("+"), sym("u"), 48]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("neg"), 0],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                                0,
                                vec![sym("trunc"), sym("i8"), 45]
                            ]
                        ],
                        vec![sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_string_to_number",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("os"), sym("i64"), vec![sym("-"), sym("ws"), 2]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os")], 8]],
                        vec![sym("i"), sym("i64"), 0],
                        vec![sym("sign"), sym("i64"), 1]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("slen")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]], sym("i")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("c"), 32],
                                    vec![sym("=="), sym("c"), 10],
                                    vec![sym("=="), sym("c"), 9],
                                    vec![sym("=="), sym("c"), 13]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                vec![sym("break")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("i"), sym("slen")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]], sym("i")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("c"), 45],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("sign"), -1],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("c"), 43],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("acc"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("slen")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("d"),
                                        sym("i64"),
                                        vec![
                                            sym("-"),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]], sym("i")]
                                            ],
                                            48
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                                    vec![sym("break")]
                                ],
                                vec![sym("set!"), sym("acc"), vec![sym("+"), vec![sym("*"), sym("acc"), 10], sym("d")]],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ],
                        vec![
                            sym("ret"),
                            vec![sym("fix-word"), vec![sym("shl"), vec![sym("*"), sym("acc"), sym("sign")], 3]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_int",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), vec![sym("val->i64"), sym("x")], 7]]],
                vec![sym("if"), vec![sym("=="), sym("tg"), 0], vec![sym("ret"), sym("x")]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 2],
                    vec![sym("tailcall"), "rt_b_string_to_number", sym("x")]
                ],
                vec![sym("call-void"), "rt_err_not_num"],
                vec![sym("ret"), vec![None]]
            ]
        ]
    ]
}

/// Returns M4a core vector ops, f64 boxing, polymorphic len/at/put stubs, S-exp formatter, print, and error routines.
pub fn xa_air_rt_core_vec_io_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_vec_slow",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u>"), sym("argc"), 33554432],
                vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("av"), sym("i64"), vec![sym("ptr->i64"), sym("argv")]],
                    vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("argc"), 3]]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 104]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("argc")],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("argc"), 0],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]],
                        vec![sym("i64->ptr"), sym("av")],
                        vec![sym("shl"), sym("argc"), 3]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_vec",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u>"), sym("argc"), 33554432],
                vec![sym("tailcall"), "rt_vec_slow", sym("argc"), sym("argv")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("bytes"), sym("i64"), vec![sym("shl"), sym("argc"), 3]],
                    vec![sym("totb"), sym("i64"), vec![sym("+"), 16, sym("bytes")]],
                    vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                    vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), sym("totb")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]],
                    vec![sym("tailcall"), "rt_vec_slow", sym("argc"), sym("argv")]
                ],
                vec![sym("hp-set"), sym("nxt")],
                vec![
                    sym("let"),
                    vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 104]],
                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("argc")],
                    vec![
                        sym("if"),
                        vec![sym("u>="), sym("bytes"), 32],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("dp"), sym("ptr"), vec![sym("ptr+"), sym("pp"), 16]],
                                vec![sym("sp"), sym("ptr"), sym("argv")],
                                vec![sym("end32"), sym("i64"), vec![sym("-"), sym("nxt"), 32]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("u<"), vec![sym("ptr->i64"), sym("dp")], sym("end32")],
                                vec![sym("store"), sym("val"), sym("dp"), 0, vec![sym("load"), sym("val"), sym("sp"), 0]],
                                vec![sym("store"), sym("val"), sym("dp"), 8, vec![sym("load"), sym("val"), sym("sp"), 8]],
                                vec![sym("store"), sym("val"), sym("dp"), 16, vec![sym("load"), sym("val"), sym("sp"), 16]],
                                vec![sym("store"), sym("val"), sym("dp"), 24, vec![sym("load"), sym("val"), sym("sp"), 24]],
                                vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 32]],
                                vec![sym("set!"), sym("sp"), vec![sym("ptr+"), sym("sp"), 32]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("ts"), sym("ptr"), vec![sym("ptr+"), sym("argv"), vec![sym("-"), sym("bytes"), 32]]],
                                    vec![sym("td"), sym("ptr"), vec![sym("i64->ptr"), sym("end32")]]
                                ],
                                vec![sym("store"), sym("val"), sym("td"), 0, vec![sym("load"), sym("val"), sym("ts"), 0]],
                                vec![sym("store"), sym("val"), sym("td"), 8, vec![sym("load"), sym("val"), sym("ts"), 8]],
                                vec![sym("store"), sym("val"), sym("td"), 16, vec![sym("load"), sym("val"), sym("ts"), 16]],
                                vec![sym("store"), sym("val"), sym("td"), 24, vec![sym("load"), sym("val"), sym("ts"), 24]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("bytes"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("val"), sym("pp"), 16, vec![sym("load"), sym("val"), sym("argv"), 0]],
                                vec![
                                    sym("if"),
                                    vec![sym("u>="), sym("bytes"), 16],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("val"), sym("pp"), 24, vec![sym("load"), sym("val"), sym("argv"), 8]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("bytes"), 24],
                                            vec![sym("store"), sym("val"), sym("pp"), 32, vec![sym("load"), sym("val"), sym("argv"), 16]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_vec_len",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("hdr"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0]
                        ],
                        vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("sub"), 120], vec![sym("=="), sym("sub"), 152]],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("-"), vec![sym("shr"), sym("hdr"), 8], 8]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("sub"), 104],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![
                                sym("shl"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_f64_box",
            vec![vec![sym("x"), sym("f64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                    vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), 16]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]],
                    vec![
                        sym("progn"),
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                            vec![sym("store"), sym("i64"), sym("pp"), 0, 4312],
                            vec![sym("store"), sym("f64"), sym("pp"), 8, sym("x")],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_f64_box_slow", sym("x")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_f64_box_slow",
            vec![vec![sym("x"), sym("f64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("bits"), sym("i64"), vec![sym("f64->bits"), sym("x")]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 16]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, 4312],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("bits")],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_vec_ref",
            vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_expects", vec![sym("data"), "rt_d_ef_vref"], sym("wv")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("sub"),
                            sym("i64"),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 0],
                                248
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 120],
                        vec![sym("tailcall"), "rt_vec_ref_raw", sym("v"), sym("idx"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 152],
                        vec![sym("tailcall"), "rt_vec_ref_raw", sym("v"), sym("idx"), 1]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("sub"), 104],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_err_expects", vec![sym("data"), "rt_d_ef_vref"], sym("wv")],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("n"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 8]
                            ],
                            vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("i"), 0],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
                            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("ret"),
                            vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], sym("i"), 8, 16]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_vec_ref_raw",
            vec![vec![sym("col"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("is_i64"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("oc"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("col")], 5]],
                    vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oc")], 0]],
                    vec![sym("n"), sym("i64"), vec![sym("shr"), vec![sym("-"), vec![sym("shr"), sym("hdr"), 8], 8], 3]],
                    vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]],
                    vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("i"), 0],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("i"), 0],
                    vec![sym("ret"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("oc")], 8]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("is_i64"), 0],
                    vec![
                        sym("tailcall"),
                        "rt_i64_to_val",
                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_f64_box",
                        vec![sym("loadx"), sym("f64"), vec![sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_try_unbox_i64",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![sym("tag"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![sym("if"), vec![sym("=="), sym("tag"), 0], vec![sym("ret"), vec![sym("sar"), sym("w"), 3], 1]],
                vec![sym("if"), vec![sym("!="), sym("tag"), 6], vec![sym("ret"), 0, 0]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 6]]],
                        vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 16]]
                    ],
                    vec![sym("if"), vec![sym("u>"), sym("n"), 2], vec![sym("ret"), 0, 0]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("mag"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("n"), 0],
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 24]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("n"), 2],
                            vec![
                                sym("set!"),
                                sym("mag"),
                                vec![
                                    sym("or"),
                                    sym("mag"),
                                    vec![sym("shl"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 28]], 32]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), vec![sym("load"), sym("i64"), sym("p"), 8], 0],
                            vec![
                                sym("progn"),
                                vec![sym("if"), vec![sym("u>"), sym("mag"), -9223372036854775808], vec![sym("ret"), 0, 0]],
                                vec![sym("ret"), vec![sym("-"), 0, sym("mag")], 1]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("mag"), 0], vec![sym("ret"), 0, 0]],
                        vec![sym("ret"), sym("mag"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_vec_set_raw",
            vec![
                vec![sym("v"), sym("val")],
                vec![sym("idx"), sym("val")],
                vec![sym("replacement"), sym("val")],
                vec![sym("sub"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("totb"),
                        sym("i64"),
                        vec![
                            sym("shr"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                0
                            ],
                            8
                        ]
                    ],
                    vec![sym("n"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("totb"), 8], 3]],
                    vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]],
                    vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]],
                    vec![sym("raw_bits"), sym("i64"), 0],
                    vec![sym("raw_ok"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("i"), 0],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("i"), 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 152],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("bits"), sym("i64")], vec![sym("ok"), sym("i64")]],
                            vec![sym("call"), "rt_try_unbox_i64", sym("replacement")],
                            vec![sym("set!"), sym("raw_bits"), sym("bits")],
                            vec![sym("set!"), sym("raw_ok"), sym("ok")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("replacement")]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("w"), 7], 5],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), 0], 248], 216],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("raw_bits"), vec![sym("load"), sym("i64"), sym("p"), 8]],
                                            vec![sym("set!"), sym("raw_ok"), 1]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("raw_ok"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![
                                sym("src"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]]
                            ]
                        ],
                        vec![sym("memcpy"), vec![sym("i64->ptr"), sym("p")], sym("src"), sym("totb")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("p")],
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("sub")]
                        ],
                        vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("p")], sym("i"), 8, 8, sym("raw_bits")],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("rev"), sym("val"), vec![None]], vec![sym("j"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("j"), sym("n")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("el"),
                                    sym("val"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("j"), sym("i")],
                                        sym("replacement"),
                                        vec![
                                            sym("call"),
                                            "rt_vec_ref_raw",
                                            sym("v"),
                                            vec![sym("fix-word"), vec![sym("shl"), sym("j"), 3]],
                                            vec![sym("if"), vec![sym("=="), sym("sub"), 152], 1, 0]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("rev"), vec![sym("call"), "rt_b_cons", sym("el"), sym("rev")]]
                        ],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("size"), sym("i64"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 8]]],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("size")]],
                            vec![sym("cur"), sym("val"), sym("rev")],
                            vec![sym("j2"), sym("i64"), vec![sym("-"), sym("n"), 1]]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("p")],
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("size"), 8], 104]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 8, sym("n")],
                        vec![
                            sym("while"),
                            vec![sym(">="), sym("j2"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cp"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), sym("p")],
                                    sym("j2"),
                                    8,
                                    16,
                                    vec![sym("load"), sym("val"), sym("cp"), 8]
                                ],
                                vec![sym("set!"), sym("cur"), vec![sym("load"), sym("val"), sym("cp"), 16]]
                            ],
                            vec![sym("set!"), sym("j2"), vec![sym("-"), sym("j2"), 1]]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_vec_set",
            vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_err_expects", vec![sym("data"), "rt_d_ef_vset"], sym("wv")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("sub"),
                            sym("i64"),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 0],
                                248
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("sub"), 120], vec![sym("=="), sym("sub"), 152]],
                        vec![sym("tailcall"), "rt_vec_set_raw", sym("v"), sym("idx"), sym("val_v"), sym("sub")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("sub"), 104],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_err_expects", vec![sym("data"), "rt_d_ef_vset"], sym("wv")],
                            vec![sym("ret"), vec![None]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("n"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 8]
                        ],
                        vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("i"), 0],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 8]]],
                            vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                            vec![sym("ov"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]]
                        ],
                        vec![sym("memcpy"), vec![sym("i64->ptr"), sym("p")], vec![sym("i64->ptr"), sym("ov")], sym("totb")],
                        vec![sym("storex"), sym("val"), vec![sym("i64->ptr"), sym("p")], sym("i"), 8, 16, sym("val_v")],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_len",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![sym("i64->val"), 0]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 2],
                    vec![sym("tailcall"), "rt_b_string_length", sym("v")]
                ],
                vec![sym("if"), vec![sym("=="), sym("tg"), 1], vec![sym("tailcall"), "rt_b_length", sym("v")]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sub"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                    248
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("sub"), 104],
                                vec![sym("=="), sym("sub"), 120],
                                vec![sym("=="), sym("sub"), 152]
                            ],
                            vec![sym("tailcall"), "rt_b_vec_len", sym("v")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_err_len_type", sym("v")],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_at",
            vec![vec![sym("col"), sym("val")], vec![sym("idx"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("col")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 2],
                    vec![sym("tailcall"), "rt_b_char_code_at", sym("col"), sym("idx")]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("tg"), 1], vec![sym("=="), sym("w"), 7]],
                    vec![sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sub"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                    248
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("sub"), 104],
                                vec![sym("=="), sym("sub"), 120],
                                vec![sym("=="), sym("sub"), 152]
                            ],
                            vec![sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_err_user"],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_put",
            vec![vec![sym("col"), sym("val")], vec![sym("k"), sym("val")], vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("col")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sub"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                    248
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("sub"), 104],
                                vec![sym("=="), sym("sub"), 120],
                                vec![sym("=="), sym("sub"), 152]
                            ],
                            vec![sym("tailcall"), "rt_b_vec_set", sym("col"), sym("k"), sym("v")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_err_not_vec"],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_quote_str",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("os0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os0")], 8]],
                    vec![sym("extra"), sym("i64"), 2],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("slen")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("c"),
                                sym("i64"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("os0"), 16]], sym("i")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("c"), 34], vec![sym("=="), sym("c"), 92]],
                            vec![sym("set!"), sym("extra"), vec![sym("+"), sym("extra"), 1]]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("out"),
                            sym("val"),
                            vec![sym("call"), "rt_str_alloc", vec![sym("+"), sym("slen"), sym("extra")]]
                        ],
                        vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]],
                        vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                        vec![sym("wp"), sym("i64"), 1],
                        vec![sym("j"), sym("i64"), 0]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                        0,
                        vec![sym("trunc"), sym("i8"), 34]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("j"), sym("slen")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]], sym("j")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("=="), sym("c"), 34], vec![sym("=="), sym("c"), 92]],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                                        sym("wp"),
                                        vec![sym("trunc"), sym("i8"), 92]
                                    ],
                                    vec![sym("set!"), sym("wp"), vec![sym("+"), sym("wp"), 1]]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                                sym("wp"),
                                vec![sym("trunc"), sym("i8"), sym("c")]
                            ],
                            vec![sym("set!"), sym("wp"), vec![sym("+"), sym("wp"), 1]],
                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                        sym("wp"),
                        vec![sym("trunc"), sym("i8"), 34]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_format_sexp",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![sym("data"), "rt_d_nil"]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("w"), vec![sym("val->i64"), vec![sym("true")]]],
                    vec![sym("ret"), vec![sym("data"), "rt_d_t"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 0],
                    vec![sym("tailcall"), "rt_b_number_to_string", sym("x")]
                ],
                vec![sym("if"), vec![sym("=="), sym("tg"), 2], vec![sym("tailcall"), "rt_quote_str", sym("x")]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 3],
                    vec![sym("tailcall"), "rt_b_symbol_to_string", sym("x")]
                ],
                vec![sym("if"), vec![sym("=="), sym("tg"), 4], vec![sym("ret"), vec![sym("data"), "rt_d_clo_str"]]],
                vec![sym("if"), vec![sym("=="), sym("tg"), 6], vec![sym("ret"), vec![sym("data"), "rt_d_big_str"]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 1],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("hd"), sym("val"), vec![sym("call"), "rt_b_car", sym("x")]],
                            vec![sym("hs"), sym("val"), vec![sym("call"), "rt_b_format_sexp", sym("hd")]],
                            vec![
                                sym("acc"),
                                sym("val"),
                                vec![sym("call"), "rt_str_append2", vec![sym("data"), "rt_d_lparen"], sym("hs")]
                            ],
                            vec![sym("cur"), sym("val"), vec![sym("call"), "rt_b_cdr", sym("x")]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("eh"), sym("val"), vec![sym("call"), "rt_b_car", sym("cur")]],
                                    vec![sym("es"), sym("val"), vec![sym("call"), "rt_b_format_sexp", sym("eh")]],
                                    vec![
                                        sym("sp"),
                                        sym("val"),
                                        vec![sym("call"), "rt_str_append2", sym("acc"), vec![sym("data"), "rt_d_sp"]]
                                    ]
                                ],
                                vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_str_append2", sym("sp"), sym("es")]],
                                vec![sym("set!"), sym("cur"), vec![sym("call"), "rt_b_cdr", sym("cur")]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("ds"),
                                        sym("val"),
                                        vec![sym("call"), "rt_str_append2", sym("acc"), vec![sym("data"), "rt_d_dot"]]
                                    ],
                                    vec![sym("ts"), sym("val"), vec![sym("call"), "rt_b_format_sexp", sym("cur")]]
                                ],
                                vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_str_append2", sym("ds"), sym("ts")]]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_str_append2", sym("acc"), vec![sym("data"), "rt_d_rparen"]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sub"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                    248
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 216],
                            vec![sym("ret"), vec![sym("data"), "rt_d_f64_str"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 104],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("n"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                                    ],
                                    vec![sym("acc"), sym("val"), vec![sym("data"), "rt_d_vec_open"]],
                                    vec![sym("i"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("i"), sym("n")],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("i"), 0],
                                        vec![
                                            sym("set!"),
                                            sym("acc"),
                                            vec![sym("call"), "rt_str_append2", sym("acc"), vec![sym("data"), "rt_d_sp"]]
                                        ]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("el"),
                                                sym("val"),
                                                vec![
                                                    sym("loadx"),
                                                    sym("val"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("x")], 5]],
                                                    sym("i"),
                                                    8,
                                                    16
                                                ]
                                            ],
                                            vec![sym("es"), sym("val"), vec![sym("call"), "rt_b_format_sexp", sym("el")]]
                                        ],
                                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_str_append2", sym("acc"), sym("es")]],
                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_str_append2", sym("acc"), vec![sym("data"), "rt_d_rparen"]]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("data"), "rt_d_obj_str"]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_print_fd",
            vec![vec![sym("fd"), sym("i64")], vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("av"), sym("i64"), vec![sym("ptr->i64"), sym("argv")]],
                    vec![sym("last"), sym("val"), vec![None]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("=="), vec![sym("and"), vec![sym("tc-load"), sym("caps-mask")], 1], 0]
                    ],
                    vec![sym("call-void"), "rt_sb_cap_err"]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("argc")],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("i"), 0],
                        vec![sym("call-void"), "rt_write_cstr", sym("fd"), vec![sym("data"), "rt_d_sp"]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("arg"),
                                sym("val"),
                                vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], sym("i"), 8, 0]
                            ]
                        ],
                        vec![sym("set!"), sym("last"), sym("arg")],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("arg")], 7], 2],
                            vec![sym("call-void"), "rt_write_cstr", sym("fd"), sym("arg")],
                            vec![
                                sym("let"),
                                vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_b_format_sexp", sym("arg")]]],
                                vec![sym("call-void"), "rt_write_cstr", sym("fd"), sym("s")]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("call-void"), "rt_write_cstr", sym("fd"), vec![sym("data"), "rt_d_nl"]],
                vec![sym("ret"), sym("last")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_print",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_print_fd", 1, sym("argc"), sym("argv")]
        ],
        vec![
            sym("routine"),
            "rt_b_print_err",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_print_fd", 2, sym("argc"), sym("argv")]
        ],
        vec![
            sym("routine"),
            "rt_b_error",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("let"),
                vec![vec![sym("av"), sym("i64"), vec![sym("ptr->i64"), sym("argv")]], vec![sym("i"), sym("i64"), 0]],
                vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_err_pfx"]],
                vec![
                    sym("if"),
                    vec![sym("<="), sym("argc"), 0],
                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_msg_error"]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("argc")],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("i"), 0],
                        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_sp"]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("arg"),
                                sym("val"),
                                vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], sym("i"), 8, 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("arg")], 7], 2],
                            vec![sym("call-void"), "rt_write_cstr", 2, sym("arg")],
                            vec![
                                sym("let"),
                                vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_b_format_sexp", sym("arg")]]],
                                vec![sym("call-void"), "rt_write_cstr", 2, sym("s")]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_nl"]],
                vec![sym("call-void"), "rt_print_backtrace"],
                vec![sym("sys-void"), sym("exit_group"), 1],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_time_ns",
            None,
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]]],
                vec![sym("store"), sym("i64"), sym("ts"), 0, 0],
                vec![sym("store"), sym("i64"), sym("ts"), 8, 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("_rc"),
                            sym("i64"),
                            vec![sym("sys"), sym("clock_gettime"), 1, vec![sym("ptr->i64"), sym("ts")]]
                        ],
                        vec![sym("sec"), sym("i64"), vec![sym("load"), sym("i64"), sym("ts"), 0]],
                        vec![sym("nsec"), sym("i64"), vec![sym("load"), sym("i64"), sym("ts"), 8]],
                        vec![sym("tot"), sym("i64"), vec![sym("+"), vec![sym("*"), sym("sec"), 1000000000], sym("nsec")]]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("tot"), 3]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_prof_write_u64",
            vec![vec![sym("fd"), sym("i64")], vec![sym("v"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 24]],
                    vec![sym("pos"), sym("i64"), 24],
                    vec![sym("u"), sym("i64"), sym("v")]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("u"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("pos"), 23],
                        vec![sym("store"), sym("i8"), sym("buf"), 23, vec![sym("trunc"), sym("i8"), 48]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("u"), 0],
                        vec![sym("set!"), sym("pos"), vec![sym("-"), sym("pos"), 1]],
                        vec![
                            sym("store"),
                            sym("i8"),
                            sym("buf"),
                            sym("pos"),
                            vec![sym("trunc"), sym("i8"), vec![sym("+"), vec![sym("urem"), sym("u"), 10], 48]]
                        ],
                        vec![sym("set!"), sym("u"), vec![sym("udiv"), sym("u"), 10]]
                    ]
                ],
                vec![
                    sym("call-void"),
                    "rt_write_all",
                    sym("fd"),
                    vec![sym("+"), vec![sym("ptr->i64"), sym("buf")], sym("pos")],
                    vec![sym("-"), 24, sym("pos")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_prof_write_cstr_raw",
            vec![vec![sym("fd"), sym("i64")], vec![sym("cstr"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("cstr"), 0], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("cstr")]], vec![sym("n"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("!="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("n")]], 0],
                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("n"), 0],
                    vec![sym("call-void"), "rt_write_all", sym("fd"), sym("cstr"), sym("n")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_prof_utf8_len",
            vec![vec![sym("p"), sym("ptr")], vec![sym("i"), sym("i64")], vec![sym("b"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym(">="), sym("b"), 194], vec![sym("<="), sym("b"), 223]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("b1"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), vec![sym("+"), sym("i"), 1]]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym(">="), sym("b1"), 128], vec![sym("<="), sym("b1"), 191]],
                        vec![sym("ret"), 2],
                        vec![sym("ret"), 0]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym(">="), sym("b"), 224], vec![sym("<="), sym("b"), 239]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("b1"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), vec![sym("+"), sym("i"), 1]]]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("b1"), 0], vec![sym("ret"), 0]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("b2"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), vec![sym("+"), sym("i"), 2]]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("b2"), 128], vec![sym(">"), sym("b2"), 191]],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("b"), 224],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym(">="), sym("b1"), 160], vec![sym("<="), sym("b1"), 191]],
                                vec![sym("ret"), 3],
                                vec![sym("ret"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("b"), 237],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym(">="), sym("b1"), 128], vec![sym("<="), sym("b1"), 159]],
                                    vec![sym("ret"), 3],
                                    vec![sym("ret"), 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym(">="), sym("b1"), 128], vec![sym("<="), sym("b1"), 191]],
                                    vec![sym("ret"), 3],
                                    vec![sym("ret"), 0]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym(">="), sym("b"), 240], vec![sym("<="), sym("b"), 244]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("b1"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), vec![sym("+"), sym("i"), 1]]]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("b1"), 0], vec![sym("ret"), 0]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("b2"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), vec![sym("+"), sym("i"), 2]]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("b2"), 128], vec![sym(">"), sym("b2"), 191]],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("b3"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), vec![sym("+"), sym("i"), 3]]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<"), sym("b3"), 128], vec![sym(">"), sym("b3"), 191]],
                                vec![sym("ret"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("b"), 240],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym(">="), sym("b1"), 144], vec![sym("<="), sym("b1"), 191]],
                                    vec![sym("ret"), 4],
                                    vec![sym("ret"), 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("b"), 244],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">="), sym("b1"), 128], vec![sym("<="), sym("b1"), 143]],
                                        vec![sym("ret"), 4],
                                        vec![sym("ret"), 0]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">="), sym("b1"), 128], vec![sym("<="), sym("b1"), 191]],
                                        vec![sym("ret"), 4],
                                        vec![sym("ret"), 0]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_prof_write_u00xx",
            vec![vec![sym("fd"), sym("i64")], vec![sym("b"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 8]],
                    vec![sym("hi"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("b"), 4], 15]],
                    vec![sym("lo"), sym("i64"), vec![sym("and"), sym("b"), 15]],
                    vec![
                        sym("hc"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("hi"), 10],
                            vec![sym("+"), sym("hi"), 48],
                            vec![sym("+"), sym("hi"), 87]
                        ]
                    ],
                    vec![
                        sym("lc"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("lo"), 10],
                            vec![sym("+"), sym("lo"), 48],
                            vec![sym("+"), sym("lo"), 87]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i8"), sym("buf"), 0, vec![sym("trunc"), sym("i8"), 92]],
                vec![sym("store"), sym("i8"), sym("buf"), 1, vec![sym("trunc"), sym("i8"), 117]],
                vec![sym("store"), sym("i8"), sym("buf"), 2, vec![sym("trunc"), sym("i8"), 48]],
                vec![sym("store"), sym("i8"), sym("buf"), 3, vec![sym("trunc"), sym("i8"), 48]],
                vec![sym("store"), sym("i8"), sym("buf"), 4, vec![sym("trunc"), sym("i8"), sym("hc")]],
                vec![sym("store"), sym("i8"), sym("buf"), 5, vec![sym("trunc"), sym("i8"), sym("lc")]],
                vec![sym("call-void"), "rt_write_all", sym("fd"), vec![sym("ptr->i64"), sym("buf")], 6]
            ]
        ],
        vec![
            sym("routine"),
            "rt_prof_write_json_cstr",
            vec![vec![sym("fd"), sym("i64")], vec![sym("cstr"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("cstr"), 0], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("cstr")]],
                    vec![sym("start"), sym("i64"), 0],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("b"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("b"), 0], vec![sym("break")]],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("b"), 128],
                            vec![
                                sym("let"),
                                vec![vec![sym("k"), sym("i64"), vec![sym("call"), "rt_prof_utf8_len", sym("p"), sym("i"), sym("b")]]],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("k"), 0],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("k")]],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("i"), sym("start")],
                                            vec![
                                                sym("call-void"),
                                                "rt_write_all",
                                                sym("fd"),
                                                vec![sym("+"), sym("cstr"), sym("start")],
                                                vec![sym("-"), sym("i"), sym("start")]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_write_cstr", sym("fd"), vec![sym("data"), "rt_d_profj_ufffd"]],
                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                        vec![sym("set!"), sym("start"), sym("i")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("b"), 34],
                                    vec![sym("=="), sym("b"), 92],
                                    vec![sym("<"), sym("b"), 32],
                                    vec![sym("=="), sym("b"), 127]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("i"), sym("start")],
                                        vec![
                                            sym("call-void"),
                                            "rt_write_all",
                                            sym("fd"),
                                            vec![sym("+"), sym("cstr"), sym("start")],
                                            vec![sym("-"), sym("i"), sym("start")]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("b"), 34],
                                        vec![sym("call-void"), "rt_write_cstr", sym("fd"), vec![sym("data"), "rt_d_profj_esc_q"]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("b"), 92],
                                            vec![sym("call-void"), "rt_write_cstr", sym("fd"), vec![sym("data"), "rt_d_profj_esc_bs"]],
                                            vec![sym("call-void"), "rt_prof_write_u00xx", sym("fd"), sym("b")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                    vec![sym("set!"), sym("start"), sym("i")]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("i"), sym("start")],
                    vec![
                        sym("call-void"),
                        "rt_write_all",
                        sym("fd"),
                        vec![sym("+"), sym("cstr"), sym("start")],
                        vec![sym("-"), sym("i"), sym("start")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_print_profile",
            vec![vec![sym("json_flag"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("tab"), sym("i64"), vec![sym("sym-addr"), "xa_prof_table"]],
                    vec![sym("emitted"), sym("i64"), 0],
                    vec![sym("top"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("json_flag"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 0], 0],
                            vec![sym("ret")]
                        ],
                        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_prof_hdr"]]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_profj_hdr"]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 0], 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_profj_end"]],
                                vec![sym("ret")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("top"), 25],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("cur"), sym("i64"), sym("tab")],
                            vec![sym("best_p"), sym("i64"), 0],
                            vec![sym("best_cyc"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("calls"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]],
                                    vec![sym("cyc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("u>"), sym("calls"), 0],
                                        vec![sym("or"), vec![sym("=="), sym("best_p"), 0], vec![sym("u>"), sym("cyc"), sym("best_cyc")]]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("best_p"), sym("cur")],
                                        vec![sym("set!"), sym("best_cyc"), sym("cyc")]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 24]]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("best_p"), 0], vec![sym("break")]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("nm"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("best_p")], 0]],
                                vec![
                                    sym("calls"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("best_p")], 8]
                                ],
                                vec![
                                    sym("cyc"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("best_p")], 16]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("json_flag"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_prof_at"]],
                                    vec![sym("call-void"), "rt_prof_write_cstr_raw", 2, sym("nm")],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_prof_calls"]],
                                    vec![sym("call-void"), "rt_prof_write_u64", 2, sym("calls")],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_prof_cyc"]],
                                    vec![sym("call-void"), "rt_prof_write_u64", 2, sym("cyc")],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_nl"]]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("emitted"), 0],
                                        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_profj_comma"]]
                                    ],
                                    vec![sym("set!"), sym("emitted"), vec![sym("+"), sym("emitted"), 1]],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_profj_fn"]],
                                    vec![sym("call-void"), "rt_prof_write_json_cstr", 2, sym("nm")],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_profj_calls"]],
                                    vec![sym("call-void"), "rt_prof_write_u64", 2, sym("calls")],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_profj_cyc"]],
                                    vec![sym("call-void"), "rt_prof_write_u64", 2, sym("cyc")],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_profj_rbrace"]]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("best_p")], 8, 0],
                            vec![sym("set!"), sym("top"), vec![sym("+"), sym("top"), 1]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("json_flag"), 0],
                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_profj_end"]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_env_prefix_eq1",
            vec![vec![sym("ent"), sym("i64")], vec![sym("pfx_s"), sym("val")], vec![sym("plen"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ep"), sym("ptr"), vec![sym("i64->ptr"), sym("ent")]],
                    vec![
                        sym("pp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("pfx_s")], 2], 16]]
                    ],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("plen")],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("ep"), sym("i")]],
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pp"), sym("i")]]
                        ],
                        vec![sym("ret"), 0]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("ep"), sym("plen")]],
                            49
                        ],
                        vec![
                            sym("=="),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), sym("ep"), vec![sym("+"), sym("plen"), 1]]
                            ],
                            0
                        ]
                    ],
                    vec![sym("ret"), 1],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_env_telemetry",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("envp"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                    ],
                    vec![sym("flags"), sym("i64"), 0],
                    vec![sym("idx"), sym("i64"), 0]
                ],
                vec![sym("if"), vec![sym("=="), sym("envp"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ent"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("envp")], sym("idx"), 8, 0]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("ent"), 0], vec![sym("break")]],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ent")], 0]],
                                65
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("!="),
                                        vec![sym("call"), "rt_cli_env_prefix_eq1", sym("ent"), vec![sym("data"), "rt_d_env_gcstats"], 15],
                                        0
                                    ],
                                    vec![sym("set!"), sym("flags"), vec![sym("or"), sym("flags"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("!="),
                                        vec![sym("call"), "rt_cli_env_prefix_eq1", sym("ent"), vec![sym("data"), "rt_d_env_profjson"], 19],
                                        0
                                    ],
                                    vec![sym("set!"), sym("flags"), vec![sym("or"), sym("flags"), 2]]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]]
                    ]
                ],
                vec![sym("ret"), sym("flags")]
            ]
        ]
    ]
}

/// Concatenates all six M4a core portable runtime routine groups in canonical order.
pub fn xa_air_rt_core_routines() -> Val {
    let __th_1 = xa_air_rt_core_vec_io_routines();
    let __th_2 = xa_append_fast(xa_air_rt_core_str_routines(), __th_1);
    let __th_3 = xa_append_fast(xa_air_rt_core_list_routines(), __th_2);
    let __th_4 = xa_append_fast(xa_air_rt_core_num_routines(), __th_3);
    let __th_5 = xa_append_fast(xa_air_rt_core_gc_routines(), __th_4);
    xa_append_fast(xa_air_rt_core_io_err_routines(), __th_5)
}

/// Lowers the standalone M4a core runtime module (xa_rt_core) for a given target architecture.
pub fn xa_air_rt_core_mod(target: Val) -> Val {
    let forms = xa_append_fast(xa_air_rt_core_data(), xa_air_rt_core_routines());
    xa_air_rt_lower_mod("xa_rt_core", forms, target)
}

/// Identifies runtime builtins using the variadic ABI (arity = -1) in the function-label table.
pub fn xa_air_rt_variadic_rt_p(nm: Val) -> Val {
    (
        (nm == "rt_b_vec") ||
        (
            (nm == "rt_b_list") ||
            (
                (nm == "rt_b_append") ||
                (
                    (nm == "rt_b_string_append") ||
                    (
                        (nm == "rt_b_print") ||
                        (
                            (nm == "rt_b_print_err") ||
                            (
                                (nm == "rt_b_error") ||
                                (
                                    (nm == "rt_b_add") ||
                                    (
                                        (nm == "rt_b_sub") ||
                                        (
                                            (nm == "rt_b_mul") ||
                                            (
                                                (nm == "rt_b_funcall") ||
                                                (
                                                    (nm == "rt_b_apply") ||
                                                    (
                                                        (nm == "rt_b_fx_sub_v") ||
                                                        (
                                                            (nm == "rt_b_map_new") ||
                                                            (
                                                                (nm == "rt_b_xa_jit_sandbox") ||
                                                                ((nm == "rt_b_xa_jit_sandbox_stats") || (nm == "rt_b_xa_jit_sandbox_isolated"))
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
}

/// Registers any extra (entry alias ...) labels from a routine's attributes into the label map.
pub fn xa_air_rt_reg_entry_aliases(aliases: Val, arity: Val, acc: Val) -> Val {
    if aliases.is_none() {
        acc
    } else {
        let it = head(aliases);
        if (pairp(it) && (head(it).to_string() == "entry")) {
            xa_air_rt_reg_entry_aliases(tail(aliases), arity, xa_air_rt_reg_entry_names(tail(it), arity, acc))
        } else {
            xa_air_rt_reg_entry_aliases(tail(aliases), arity, acc)
        }
    }
}

/// Inserts each entry-alias symbol into the (label nil arity) dispatch map.
pub fn xa_air_rt_reg_entry_names(names: Val, arity: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let s = head(names).to_string();
        xa_air_rt_reg_entry_names(tail(names), arity, xa_sb_put(s, vec![s, None, arity], acc))
    }
}

/// Builds the runtime function-label map (name -> (label nil arity)) from lowered AIR-L functions.
pub fn xa_air_rt_build_fn_lbl_loop(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        let fn_ = head(fns);
        let nm = xa_air_fn_name(fn_);
        let arity = if al_truthy(&(xa_air_rt_variadic_rt_p(nm))) {
            -1
        } else {
            xa_list_len(xa_air_fn_params(fn_))
        };
        let __th_1 = acc;
        let __th_2 = xa_sb_put(nm, vec![nm, None, arity], __th_1);
        let __th_3 = xa_air_rt_reg_entry_aliases(xa_air_fn_attrs(fn_), arity, __th_2);
        xa_air_rt_build_fn_lbl_loop(tail(fns), __th_3)
    }
}

/// Returns the function-label map for the M4a core runtime plus the hand-assembled rt_gc_entry trampoline.
pub fn xa_air_rt_core_fn_lbl_map() -> Val {
    let m0 = xa_air_rt_build_fn_lbl_loop(xa_air_mod_funcs(xa_air_rt_core_mod("x86-64")), HashMap::new());
    xa_sb_put("rt_gc_entry", vec!["rt_gc_entry", None, 0], m0)
}

/// Flattens the static (data ...) forms of core, W1 (num/data/sys), W2 (sb/par), and PAL in merge order: the data
/// prefix of `xa-air-rt-full-merged-forms`, built without touching any routine form.
pub fn xa_air_rt_full_data_forms() -> Val {
    xa_air_rt_full_data_forms_pal(xa_air_rt_pal_data())
}

/// `xa-air-rt-full-data-forms` over an already computed PAL data list (callers that also index the PAL labels).
pub fn xa_air_rt_full_data_forms_pal(pal: Val) -> Val {
    xa_air_rt_flatten_data(vec![
        xa_air_rt_core_data(),
        xa_air_rt_w1n_data(),
        xa_air_rt_w1d_data(),
        xa_air_rt_w1s_data(),
        xa_air_rt_w2s_data(),
        xa_air_rt_w2p_data(),
        pal
    ], None)
}

/// Assembles and merges all static data and layered routines across core, W1 (num/data/sys), W2 (sb/par), and PAL.
pub fn xa_air_rt_full_merged_forms() -> Val {
    let dlist = xa_air_rt_full_data_forms();
    let routine_lists = vec![
        xa_air_rt_core_routines(),
        xa_air_rt_w1n_routines(),
        xa_air_rt_w1d_routines(),
        xa_air_rt_w1s_routines(),
        xa_air_rt_w2s_routines(),
        xa_air_rt_w2p_routines(),
        xa_air_rt_pal_routines()
    ];
    let routines = xa_air_rt_merge_routine_groups(routine_lists, None);
    xa_append_fast(dlist, routines)
}

/// Adds the arch-specific hand-assembled trampolines (GC, closure call, try/unwind, clone, JIT, longjmp) to a label map.
pub fn xa_air_rt_add_tramp_lbls(m: Val) -> Val {
    let __th_1 = m;
    let __th_2 = xa_sb_put("rt_gc_entry", vec!["rt_gc_entry", None, 0], __th_1);
    let __th_3 = xa_sb_put("rt_call_clo", vec!["rt_call_clo", None, 3], __th_2);
    let __th_4 = xa_sb_put("rt_call_clo_vec", vec!["rt_call_clo_vec", None, 2], __th_3);
    let __th_5 = xa_sb_put("rt_b_xa_try", vec!["rt_b_xa_try", None, 1], __th_4);
    let __th_6 = xa_sb_put("rt_unwind_return", vec!["rt_unwind_return", None, 1], __th_5);
    let __th_7 = xa_sb_put("rt_clone_thread", vec!["rt_clone_thread", None, 4], __th_6);
    let __th_8 = xa_sb_put("rt_jit_invoke_tramp", vec!["rt_jit_invoke_tramp", None, 7], __th_7);
    let __th_9 = xa_sb_put("rt_sb_longjmp", vec!["rt_sb_longjmp", None, 1], __th_8);
    let __th_10 = xa_sb_put("rt_lib_run_init_on_tc", vec!["rt_lib_run_init_on_tc", None, 1], __th_9);
    let __th_11 = xa_sb_put("xa_init_program", vec!["xa_init_program", None, 0], __th_10);
    xa_sb_put("rt_sha256_blocks_shani", vec!["rt_sha256_blocks_shani", None, 3], __th_11)
}

/// Assembles merged runtime forms for a specific target, layering Win32 PAL overrides only on Windows targets.
pub fn xa_air_rt_full_merged_forms_for(target: Val) -> Val {
    if al_truthy(&(xa_air_rt_target_windows_p(target))) {
        let data_list = vec![
            xa_air_rt_core_data(),
            xa_air_rt_w1n_data(),
            xa_air_rt_w1d_data(),
            xa_air_rt_w1s_data(),
            xa_air_rt_w2s_data(),
            xa_air_rt_w2p_data(),
            xa_air_rt_pal_data(),
            xa_air_rt_pal_win_data()
        ];
        let routine_lists = vec![
            xa_air_rt_core_routines(),
            xa_air_rt_w1n_routines(),
            xa_air_rt_w1d_routines(),
            xa_air_rt_w1s_routines(),
            xa_air_rt_w2s_routines(),
            xa_air_rt_w2p_routines(),
            xa_air_rt_pal_routines(),
            xa_air_rt_pal_win_routines()
        ];
        let dlist = xa_air_rt_flatten_data(data_list, None);
        let routines = xa_air_rt_merge_routine_groups(routine_lists, None);
        xa_append_fast(dlist, routines)
    } else {
        xa_air_rt_full_merged_forms()
    }
}

/// Lowers the complete merged portable runtime (xa_rt_full) with effect inference for the requested target.
pub fn xa_air_rt_full_mod(target: Val) -> Val {
    xa_air_rt_lower_mod("xa_rt_full", xa_air_rt_full_merged_forms_for(target), target)
}

/// Lowers the full runtime without effect fixup and pairs it with its complete function-label map.
pub fn xa_air_rt_full_mod_and_lbl_map(target: Val) -> Val {
    let rt_mod = xa_air_rt_lower_mod_opts("xa_rt_full", xa_air_rt_full_merged_forms_for(target), target, None);
    let lbl_map = xa_air_rt_add_tramp_lbls(xa_air_rt_build_fn_lbl_loop(xa_air_mod_funcs(rt_mod), HashMap::new()));
    cons(rt_mod, lbl_map)
}

/// Builds the function-label map directly from raw routine headers without paying full lowering cost.
pub fn xa_air_rt_hdr_lbl_loop(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "routine")) {
            let hdr = xa_air_rt_parse_routine_hdr(f);
            let nm = nth(0, hdr);
            let params = nth(1, hdr);
            let attrs = nth(3, hdr);
            let arity = (if al_truthy(&(xa_air_rt_variadic_rt_p(nm))) { -1 } else { xa_list_len(params) });
            let __th_1 = acc;
            let __th_2 = xa_sb_put(nm, vec![nm, None, arity], __th_1);
            let __th_3 = xa_air_rt_reg_entry_aliases(attrs, arity, __th_2);
            xa_air_rt_hdr_lbl_loop(tail(forms), __th_3)
        } else {
            xa_air_rt_hdr_lbl_loop(tail(forms), acc)
        }
    }
}

/// Returns the complete runtime + trampoline function-label map parsed directly from merged routine headers.
pub fn xa_air_rt_full_fn_lbl_map() -> Val {
    xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(xa_air_rt_full_merged_forms(), HashMap::new()))
}

/// Populates the builtin-closure table mapping rt_clo_* labels to (target-fn-label arity) descriptors.
pub fn xa_air_rt_bclo_add_specs(specs: Val, m: Val) -> Val {
    if specs.is_none() {
        m
    } else {
        let sp = head(specs);
        let sfx = nth(0, sp);
        let arity = nth(1, sp);
        let flbl = (if tail(tail(sp)).is_none() { concat("rt_b_", sfx) } else { nth(2, sp) });
        let clbl = concat("rt_clo_", sfx);
        xa_air_rt_bclo_add_specs(tail(specs), xa_sb_put(clbl, vec![flbl, arity], m))
    }
}

/// Returns the complete map of first-class builtin closure descriptors (rt_clo_*) emitted on demand.
pub fn xa_air_rt_bclo_table() -> Val {
    let m0 = xa_air_rt_bclo_add_specs(vec![
        vec!["cons", 2],
        vec!["car", 1],
        vec!["cdr", 1],
        vec!["cadr", 1],
        vec!["cddr", 1],
        vec!["caar", 1],
        vec!["cdar", 1],
        vec!["list", -1],
        vec!["null", 1],
        vec!["not", 1],
        vec!["pairp", 1],
        vec!["symbolp", 1],
        vec!["stringp", 1],
        vec!["numberp", 1],
        vec!["functionp", 1],
        vec!["eq", 2],
        vec!["equal", 2],
        vec!["append", -1],
        vec!["reverse", 1],
        vec!["length", 1],
        vec!["nth", 2],
        vec!["elt", 2],
        vec!["assoc", 2],
        vec!["member", 2],
        vec!["add", -1],
        vec!["sub", -1],
        vec!["mul", -1],
        vec!["div", 2, "rt_div2"],
        vec!["mod", 2, "rt_mod2"],
        vec!["lt", 2],
        vec!["gt", 2],
        vec!["le", 2],
        vec!["ge", 2],
        vec!["num_eq", 2],
        vec!["string_length", 1],
        vec!["string_ref", 2],
        vec!["substring", 3],
        vec!["string_append", -1],
        vec!["string_downcase", 1],
        vec!["char_code", 1],
        vec!["string_to_symbol", 1],
        vec!["symbol_to_string", 1],
        vec!["string_to_number", 1],
        vec!["number_to_string", 1],
        vec!["funcall", -1],
        vec!["apply", -1],
        vec!["read_file", 1],
        vec!["write_file", 2],
        vec!["write_stdout", 1],
        vec!["read_line", 0],
        vec!["cli_args", 0],
        vec!["format_sexp", 1],
        vec!["format_program", 1],
        vec!["parse_lisp", 1],
        vec!["print", -1],
        vec!["print_err", -1],
        vec!["xa_try", 1],
        vec!["error", -1],
        vec!["vec", -1],
        vec!["vec_ref", 2],
        vec!["vec_set", 3],
        vec!["vec_len", 1],
        vec!["vecp", 1],
        vec!["make_map", 0],
        vec!["map", -1, "rt_b_map_new"],
        vec!["map_get", 2],
        vec!["map_put", 3],
        vec!["map_has", 2],
        vec!["map_del", 2],
        vec!["map_len", 1],
        vec!["map_keys", 1],
        vec!["mapp", 1],
        vec!["bytes_byte", 1],
        vec!["bytes_u32", 1],
        vec!["bytes_u64", 1],
        vec!["bytes_concat", 1],
        vec!["bytes_patch_u32", 3],
        vec!["bytes_write_file", 3],
        vec!["spawn", 2],
        vec!["self", 0],
        vec!["pidp", 1],
        vec!["send", 2],
        vec!["recv", 0],
        vec!["recv_timeout", 1],
        vec!["recv_mbox_raw", 1],
        vec!["recv_deadline", 1],
        vec!["recv_stash_put", 1],
        vec!["recv_stash_take", 0],
        vec!["monitor", 1],
        vec!["node_listen", 2],
        vec!["node_connect", 3],
        vec!["make_pid", 2],
        vec!["char_code_at", 2],
        vec!["string_eq_at", 3],
        vec!["string_find", 3],
        vec!["string_join", 2],
        vec!["xa_jit_call", 3],
        vec!["xa_jit_sandbox", -1],
        vec!["fx_add", 2],
        vec!["fx_sub", -1, "rt_b_fx_sub_v"],
        vec!["fx_mul", 2],
        vec!["fx_div", 2],
        vec!["fx_mod", 2],
        vec!["fx_lt", 2],
        vec!["fx_gt", 2],
        vec!["fx_le", 2],
        vec!["fx_ge", 2],
        vec!["fx_eq", 2],
        vec!["fxand", 2],
        vec!["fxor", 2],
        vec!["fxxor", 2],
        vec!["fxshl", 2],
        vec!["fxshr", 2],
        vec!["sys_argv", 0],
        vec!["sys_stat", 1],
        vec!["sys_lstat", 1],
        vec!["sys_readlink", 1],
        vec!["sys_getcwd", 0],
        vec!["append_file", 2],
        vec!["sys_mkdir", 1],
        vec!["sys_rename", 2],
        vec!["sys_unlink", 1],
        vec!["sys_time_ns", 0],
        vec!["sys_readdir", 1],
        vec!["sys_exec", 2],
        vec!["proc_spawn", 1],
        vec!["proc_write", 2],
        vec!["proc_read_line", 1],
        vec!["proc_wait", 1],
        vec!["bytes_u32_at", 2],
        vec!["bytes_u64_at", 2],
        vec!["mmap_file", 1],
        vec!["f64_vec_axpy", 3],
        vec!["xa_jit_sandbox_stats", -1],
        vec!["unix_listen", 1],
        vec!["unix_accept", 1],
        vec!["unix_connect", 1],
        vec!["unix_read_line_bounded", 3],
        vec!["unix_read_line", 1],
        vec!["unix_write_bounded", 3],
        vec!["unix_write", 2],
        vec!["unix_close", 1],
        vec!["write_elf_raw", 2],
        vec!["shm_ring_attach", 1],
        vec!["shm_ring_call", 3],
        vec!["shm_ring_close", 1]
    ], HashMap::new());
    let m1 = xa_air_rt_bclo_add_specs(vec![
        vec!["bytes_skip_ws", 2],
        vec!["bytes_scan_atom", 2],
        vec!["bytes_find_byte", 3],
        vec!["bytes_find_non_ascii", 2],
        vec!["bytes_find_byte_in", 4],
        vec!["bytes_find_json_special", 3],
        vec!["bytes_skip_json_ws", 3],
        vec!["strbuf_new", 1],
        vec!["strbufp", 1],
        vec!["strbuf_len", 1],
        vec!["strbuf_to_str", 1],
        vec!["strbuf_clear", 1],
        vec!["strbuf_push_byte", 2],
        vec!["strbuf_push_str", 2],
        vec!["strbuf_push_i64", 2],
        vec!["strbuf_push_slice", 4],
        vec!["bytes_i64_at", 2],
        vec!["slice", 3],
        vec!["slicep", 1],
        vec!["slice_len", 1],
        vec!["slice_ref", 2],
        vec!["slice_to_string", 1],
        vec!["slice_to_symbol", 1],
        vec!["slice_eq", 2],
        vec!["map_from_pairs", 1],
        vec!["map_merge", 2],
        vec!["f64_vec_from_list", 1],
        vec!["f64_vec_len", 1],
        vec!["f64_vec_ref", 2],
        vec!["f64_vec_dot", 2],
        vec!["f64", 1],
        vec!["f64_to_int", 1],
        vec!["f64_to_str", 1],
        vec!["f64p", 1],
        vec!["f64_add", 2],
        vec!["f64_sub", 2],
        vec!["f64_mul", 2],
        vec!["f64_div", 2],
        vec!["f64_sqrt", 1],
        vec!["f64_lt", 2],
        vec!["f64_gt", 2],
        vec!["f64_eq", 2],
        vec!["pmap", 2],
        vec!["len", 1],
        vec!["at", 2],
        vec!["put", 3],
        vec!["str", 1],
        vec!["sym", 1],
        vec!["int", 1],
        vec!["i64_vecp", 1],
        vec!["i64_vec_len", 1],
        vec!["i64_vec_make", 2],
        vec!["i64_vec_from_list", 1],
        vec!["i64_vec_ref", 2],
        vec!["i64_vec_set", 3],
        vec!["i64_vec_sum", 1],
        vec!["f64_vec_add", 2],
        vec!["f64_vec_mul", 2],
        vec!["f64_vec_scale", 2],
        vec!["f64_vec_sum", 1],
        vec!["f64_vec_set", 3],
        vec!["f32_vec_make", 2],
        vec!["f32_vec_from_list", 1],
        vec!["f32_vecp", 1],
        vec!["f64_vecp", 1],
        vec!["f32_vec_len", 1],
        vec!["f32_vec_ref", 2],
        vec!["f32_vec_set", 3],
        vec!["f32_vec_dot", 2],
        vec!["f32_vec_add", 2],
        vec!["f32_vec_scale", 2],
        vec!["f32_vec_sum", 1],
        vec!["i32_vec_make", 2],
        vec!["i32_vec_from_list", 1],
        vec!["i32_vecp", 1],
        vec!["i32_vec_len", 1],
        vec!["i32_vec_ref", 2],
        vec!["i32_vec_set", 3],
        vec!["i32_vec_add", 2],
        vec!["i32_vec_dot", 2],
        vec!["i32_vec_sum", 1],
        vec!["u8_vec_make", 2],
        vec!["u8_vec_from_list", 1],
        vec!["u8_vecp", 1],
        vec!["u8_vec_len", 1],
        vec!["u8_vec_ref", 2],
        vec!["u8_vec_set", 3],
        vec!["u8_vec_find", 3],
        vec!["u8_vec_copy_str", 3],
        vec!["u8_vec_sum", 1],
        vec!["pmap_vec", 2],
        vec!["pfold", 4],
        vec!["par_run", 1],
        vec!["future", 1],
        vec!["force", 1],
        vec!["futurep", 1],
        vec!["sha256", 1],
        vec!["hmac_sha256", 2],
        vec!["xa_jit_sandbox_isolated", -1]
    ], m0);
    let m2 = xa_air_rt_bclo_add_specs(vec![
        vec!["ffi_ptr_add", 2, "rt_ffi_ptr_add"],
        vec!["ffi_read_bytes", 2, "rt_ffi_read_bytes"],
        vec!["ffi_write_bytes", 3, "rt_ffi_write_bytes"],
        vec!["ffi_read_str", 2, "rt_ffi_read_str"],
        vec!["ffi_read_cstr", 2, "rt_ffi_read_cstr"],
        vec!["ffi_read_i64", 2, "rt_ffi_read_i64"],
        vec!["ffi_write_i64", 3, "rt_ffi_write_i64"],
        vec!["ffi_read_f64", 2, "rt_ffi_read_f64"],
        vec!["ffi_write_f64", 3, "rt_ffi_write_f64"],
        vec!["ffi_read_u8", 2, "rt_ffi_read_u8"],
        vec!["ffi_write_u8", 3, "rt_ffi_write_u8"],
        vec!["ffi_memcpy", 3, "rt_ffi_memcpy"],
        vec!["ffi_memset", 3, "rt_ffi_memset"],
        vec!["ffi_read_f64_vec", 2, "rt_ffi_read_f64_vec"],
        vec!["ffi_read_f64_vec_into", 3, "rt_ffi_read_f64_vec_into"],
        vec!["ffi_write_f64_vec", 3, "rt_ffi_write_f64_vec"],
        vec!["ffi_read_i64_vec", 2, "rt_ffi_read_i64_vec"],
        vec!["ffi_write_i64_vec", 3, "rt_ffi_write_i64_vec"],
        vec!["ffi_f64_dot_ptr", 3, "rt_ffi_f64_dot_ptr"],
        vec!["ffi_f64_dot_norm_ptr", 3, "rt_ffi_f64_dot_norm_ptr"],
        vec!["ffi_alloc_buf", 1, "rt_ffi_alloc_buf"],
        vec!["ffi_free_buf", 2, "rt_ffi_free_buf"],
        vec!["sys_fd_read_ptr", 3],
        vec!["sys_fd_read_exact_ptr", 3],
        vec!["sys_fd_write_ptr", 3],
        vec!["sys_fd_read_bytes", 2],
        vec!["sys_fd_write_bytes", 4]
    ], m1);
    m2
}

/// Checks whether a string label is a fresh rt_clo_* entry in tbl (rejecting non-'r' prefixes before hashing).
pub fn xa_air_rt_new_bclo_p(lbl: Val, tbl: Val, seen: Val) -> Val {
    if (lbl.len() >= 7) {
        if (al_at(lbl, 0) == 114) {
            if al_truthy(&(string_eq_at(lbl, 0, "rt_clo_"))) {
                if al_truthy(&(xa_sb_has_p(lbl, tbl))) {
                    (!(al_truthy(&(xa_sb_has_p(lbl, seen)))))
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Records a referenced builtin closure label once if present in the builtin-closure table. Every table key
/// starts with "rt_clo_", so a non-allocating prefix test rejects all other strings before any hashing.
pub fn xa_air_rt_add_bclo(lbl: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    if (stringp(lbl) && al_truthy(&(xa_air_rt_new_bclo_p(lbl, tbl, seen)))) {
        cons(xa_sb_put(lbl, true, seen), cons(lbl, acc))
    } else {
        cons(seen, acc)
    }
}

/// Resolves a __xa_b_* or builtin name from h.clo.new to its canonical rt_clo_* label.
pub fn xa_air_rt_resolve_clo_lbl(cname: Val) -> Val {
    let subnm = if ((cname.len() >= 7) &&
            ((&cname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_")) {
        (&cname[7..cname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        cname
    };
    let bi = xa_builtin_info(subnm);
    if (!bi.is_none()) {
        nth(2, bi)
    } else {
        cname
    }
}

/// Pushes vector elements onto an iterative scan stack for S-expression builtin-closure discovery.
pub fn xa_air_rt_push_vec_elems(v: Val, i: Val, n: Val, stk: Val) -> Val {
    if (i >= n) {
        stk
    } else {
        xa_air_rt_push_vec_elems(v, al_wrap((i + 1)), n, cons(al_at(v, i), stk))
    }
}

/// Fast-rejects the common AIR operand tag symbols so symbol-to-string is never called on them during scanning.
pub fn xa_air_rt_air_tag_sym_p(x: Val) -> Val {
    (
        al_eq(x, sym("var")) ||
        (
            al_eq(x, sym("imm-i")) ||
            (
                al_eq(x, sym("imm-sym")) ||
                (
                    al_eq(x, sym("imm-f")) ||
                    (al_eq(x, sym("imm-b")) || (al_eq(x, sym("type")) || al_eq(x, sym("blk"))))
                )
            )
        )
    )
}

/// Walks a list spine and deferred work stack without allocating cons cells for list traversal or 2-element AIR
/// operands, preserving exact left-to-right pair order and right-to-left vector element order with compact code.
pub fn xa_air_rt_scan_list_bclos(xs: Val, stk: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        if stk.is_none() {
            cons(seen, acc)
        } else {
            xa_air_rt_scan_list_bclos(head(stk), tail(stk), tbl, seen, acc)
        }
    } else if pairp(xs) {
        let hd = head(xs);
        let tl = tail(xs);
        if pairp(hd) {
            let h1 = head(hd);
            let h2 = tail(hd);
            if (pairp(h2) && tail(h2).is_none() && symbolp(h1) && al_truthy(&(xa_air_rt_air_tag_sym_p(h1)))) {
                let v = head(h2);
                if stringp(v) {
                    if al_truthy(&(xa_air_rt_new_bclo_p(v, tbl, seen))) {
                        xa_air_rt_scan_list_bclos(tl, stk, tbl, xa_sb_put(v, true, seen), cons(v, acc))
                    } else {
                        xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
                    }
                } else if (numberp(v) || v.is_none() || f64p(v)) {
                    xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
                } else {
                    xa_air_rt_scan_list_bclos(h2, (if tl.is_none() { stk } else { cons(tl, stk) }), tbl, seen, acc)
                }
            } else {
                xa_air_rt_scan_list_bclos(hd, (if tl.is_none() { stk } else { cons(tl, stk) }), tbl, seen, acc)
            }
        } else if stringp(hd) {
            if al_truthy(&(xa_air_rt_new_bclo_p(hd, tbl, seen))) {
                xa_air_rt_scan_list_bclos(tl, stk, tbl, xa_sb_put(hd, true, seen), cons(hd, acc))
            } else {
                xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
            }
        } else if symbolp(hd) {
            if al_truthy(&(xa_air_rt_air_tag_sym_p(hd))) {
                xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
            } else {
                let s = symbol_to_string(hd);
                if al_truthy(&(xa_air_rt_new_bclo_p(s, tbl, seen))) {
                    xa_air_rt_scan_list_bclos(tl, stk, tbl, xa_sb_put(s, true, seen), cons(s, acc))
                } else {
                    xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
                }
            }
        } else if vecp(hd) {
            xa_air_rt_scan_list_bclos(xa_air_rt_push_vec_elems(hd, 0, hd.len(), None), (if tl.is_none() { stk } else { cons(tl, stk) }), tbl, seen, acc)
        } else {
            xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
        }
    } else if (stringp(xs) || symbolp(xs) || vecp(xs)) {
        xa_air_rt_scan_list_bclos(vec![xs], stk, tbl, seen, acc)
    } else {
        xa_air_rt_scan_list_bclos(None, stk, tbl, seen, acc)
    }
}

/// Iteratively walks AIR/compiler data structures to find all referenced rt_clo_* builtin closure labels.
pub fn xa_air_rt_scan_sexp_bclos(stk: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    xa_air_rt_scan_list_bclos(stk, None, tbl, seen, acc)
}

/// Scans one block's instructions (including h.clo.new callees) for referenced builtin closure labels.
pub fn xa_air_rt_collect_insts_bclos(insts: Val, i: Val, n: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(seen, acc)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let args = xa_air_inst_args(ins);
        if ((op.len() == 9) && (op == "h.clo.new")) {
            let lbl = xa_air_rt_resolve_clo_lbl(xa_air_v_callee_name(args));
            let res1 = if (stringp(lbl) && al_truthy(&(xa_air_rt_new_bclo_p(lbl, tbl, seen)))) {
                xa_air_rt_scan_list_bclos(args, None, tbl, xa_sb_put(lbl, true, seen), cons(lbl, acc))
            } else {
                xa_air_rt_scan_list_bclos(args, None, tbl, seen, acc)
            };
            xa_air_rt_collect_insts_bclos(insts, al_wrap((i + 1)), n, tbl, head(res1), tail(res1))
        } else {
            let res1 = xa_air_rt_scan_list_bclos(args, None, tbl, seen, acc);
            xa_air_rt_collect_insts_bclos(insts, al_wrap((i + 1)), n, tbl, head(res1), tail(res1))
        }
    }
}

/// Scans all basic blocks and terminators of a function for referenced builtin closure labels.
pub fn xa_air_rt_collect_blks_bclos(blks: Val, b: Val, nb: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    if (b >= nb) {
        cons(seen, acc)
    } else {
        let blk = xa_air_v_blk_at(blks, b);
        let insts = xa_air_blk_insts(blk);
        let r0 = xa_air_rt_collect_insts_bclos(insts, 0, xa_air_v_ninsts(insts), tbl, seen, acc);
        let tm = xa_air_blk_term(blk);
        let r1 = if tm.is_none() {
            r0
        } else {
            xa_air_rt_scan_sexp_bclos(xa_air_term_args(tm), tbl, head(r0), tail(r0))
        };
        xa_air_rt_collect_blks_bclos(blks, al_wrap((b + 1)), nb, tbl, head(r1), tail(r1))
    }
}

/// Scans all functions in a lowered module for referenced builtin closure labels.
pub fn xa_air_rt_collect_fns_bclos(fns: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    if fns.is_none() {
        cons(seen, acc)
    } else {
        let blks = xa_air_fn_blocks(head(fns));
        let r = xa_air_rt_collect_blks_bclos(blks, 0, xa_air_v_nblks(blks), tbl, seen, acc);
        xa_air_rt_collect_fns_bclos(tail(fns), tbl, head(r), tail(r))
    }
}

/// Collects the deduplicated list of rt_clo_* builtin closures needed across lowered AIR and compiler data/quotes.
pub fn xa_air_rt_collect_bclo_refs(lmod: Val, cmod: Val) -> Val {
    let tbl = xa_air_rt_bclo_table();
    let r0 = if lmod.is_none() {
        cons(HashMap::new(), None)
    } else {
        xa_air_rt_collect_fns_bclos(xa_air_mod_funcs(lmod), tbl, HashMap::new(), None)
    };
    let r1 = if lmod.is_none() {
        r0
    } else {
        xa_air_rt_scan_sexp_bclos(xa_air_mod_data(lmod), tbl, head(r0), tail(r0))
    };
    let r2 = if cmod.is_none() {
        r1
    } else {
        xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(cmod), tbl, head(r1), tail(r1))
    };
    let r3 = if cmod.is_none() {
        r2
    } else {
        xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(cmod), tbl, head(r2), tail(r2))
    };
    reverse(tail(r3))
}

/// Maps an AIR trap kind string (type, bounds, div0, fuel, stack, etc.) to its runtime trap routine label.
pub fn xa_air_rt_trap_label(kind: Val) -> Val {
    if (kind == "type") {
        "rt_err_type"
    } else if (kind == "pair") {
        "rt_err_pair"
    } else if (kind == "int") {
        "rt_err_not_num"
    } else if (kind == "i64") {
        "rt_err_i64_val"
    } else if (kind == "bounds") {
        "rt_prim_oob"
    } else if (kind == "div0") {
        "rt_div_zero"
    } else if (kind == "arity") {
        "rt_err_arity"
    } else if (kind == "overflow") {
        "rt_err_i64raw_ovf"
    } else if (kind == "cap") {
        "rt_sb_cap_err"
    } else if (kind == "stack") {
        "rt_sb_stack_err"
    } else if (kind == "fuel") {
        "rt_sandbox_fuel_err"
    } else if (kind == "oom") {
        "rt_gc_oom"
    } else {
        "rt_err_type"
    }
}

/// Adds both the underlying builtin function and rt_clo_* label referenced by an h.clo.new callee.
pub fn xa_air_rt_shake_add_clo_ref(cname: Val, acc: Val) -> Val {
    let subnm = if ((cname.len() >= 7) &&
            ((&cname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_")) {
        (&cname[7..cname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        cname
    };
    let bi = xa_builtin_info(subnm);
    if bi.is_none() {
        cons(cname, acc)
    } else {
        cons(nth(1, bi), cons(nth(2, bi), acc))
    }
}

/// Extracts all direct and implicit runtime routine dependencies from one lowered AIR instruction for tree shaking.
pub fn xa_air_rt_shake_fn_refs_inst(ins: Val, acc: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let op = (if stringp(op0) { op0 } else { op0.to_string() });
    let args = xa_air_inst_args(ins);
    if ((op == "call") || (op == "call.u") || (op == "call.rt")) {
        cons(xa_air_v_callee_name(args), acc)
    } else if (op == "l.sym.addr") {
        cons(
            {
                let a0 = xa_air_v_op_arg1(nth(0, args));
                if stringp(a0) {
                    a0
                } else {
                    a0.to_string()
                }
            },
            acc
        )
    } else if (op == "h.clo.new") {
        let acc1 = (if (xa_list_len(args) > 1) { cons("rt_alloc_clo", acc) } else { acc });
        xa_air_rt_shake_add_clo_ref(xa_air_v_callee_name(args), acc1)
    } else if (op == "h.const") {
        if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
            cons(
                {
                    let a0 = xa_air_v_op_arg1(head(args));
                    if stringp(a0) {
                        a0
                    } else {
                        a0.to_string()
                    }
                },
                acc
            )
        } else {
            acc
        }
    } else if (op == "h.arena.enter") {
        cons("rt_arena_enter", acc)
    } else if (op == "h.arena.exit") {
        cons("rt_arena_exit", cons("rt_arena_exit_mv", acc))
    } else if (op == "h.catch.enter") {
        cons("rt_err_catch_depth", acc)
    } else if ((op == "call.clo") || (op == "h.mv.call")) {
        cons("rt_call_clo", acc)
    } else if ((op == "l.alloc") || (op == "l.alloc.fill")) {
        cons("rt_alloc", cons("rt_alloc_slow", cons("rt_rem_slot", acc)))
    } else if (op == "l.store.wb") {
        cons("rt_rem_slot", acc)
    } else if ((op == "l.sdiv") || (op == "l.udiv") || (op == "l.srem") || (op == "l.urem")) {
        cons("rt_div_zero", acc)
    } else {
        acc
    }
}

/// Extracts direct and implicit runtime routine dependencies from a block terminator (tailcalls, catch-ret, traps).
pub fn xa_air_rt_shake_fn_refs_term(tm: Val, acc: Val) -> Val {
    if tm.is_none() {
        acc
    } else {
        let op0 = xa_air_term_op(tm);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let args = xa_air_term_args(tm);
        if ((op == "tailcall") || (op == "tailcall.u") || (op == "tailcall.rt")) {
            cons(xa_air_v_callee_name(args), acc)
        } else if (op == "tailcall.clo") {
            cons("rt_call_clo", acc)
        } else if (op == "h.catch-ret") {
            cons("rt_arena_unwind_to", cons("rt_unwind_return", acc))
        } else if (op == "trap") {
            if pairp(args) {
                let k0 = xa_air_v_op_arg1(head(args));
                let kind = (if stringp(k0) { k0 } else { k0.to_string() });
                cons((if (kind == "user") { "rt_b_error" } else { xa_air_rt_trap_label(kind) }), acc)
            } else {
                acc
            }
        } else if (op == "unreachable") {
            cons("rt_err_type", acc)
        } else {
            acc
        }
    }
}

/// Collects runtime routine references across all instructions in a basic block.
pub fn xa_air_rt_shake_scan_insts(insts: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_rt_shake_scan_insts(insts, al_wrap((i + 1)), n, xa_air_rt_shake_fn_refs_inst(xa_air_v_inst_at(insts, i), acc))
    }
}

/// Collects runtime routine references across all blocks and terminators of an AIR function.
pub fn xa_air_rt_shake_scan_blks(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let __th_1 = acc;
        let __th_2 = xa_air_rt_shake_scan_insts(insts, 0, xa_air_v_ninsts(insts), __th_1);
        let __th_3 = xa_air_rt_shake_fn_refs_term(xa_air_blk_term(blk), __th_2);
        xa_air_rt_shake_scan_blks(blks, al_wrap((i + 1)), n, __th_3)
    }
}

/// Scans every function in a user AIR module to seed the runtime tree-shaker root set.
pub fn xa_air_rt_shake_scan_mod_fns(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        let blks = xa_air_fn_blocks(head(fns));
        xa_air_rt_shake_scan_mod_fns(tail(fns), xa_air_rt_shake_scan_blks(blks, 0, xa_air_v_nblks(blks), acc))
    }
}

/// Maps each (entry ...) alias label back to its canonical defining routine name.
pub fn xa_air_rt_shake_collect_entry_names(names: Val, canon: Val, alias_m: Val) -> Val {
    if names.is_none() {
        alias_m
    } else {
        xa_air_rt_shake_collect_entry_names(tail(names), canon, xa_sb_put(head(names).to_string(), canon, alias_m))
    }
}

/// Extracts (entry ...) aliases from a routine's attribute list into the canonical-name alias map.
pub fn xa_air_rt_shake_reg_attr_aliases(attrs: Val, canon: Val, alias_m: Val) -> Val {
    if attrs.is_none() {
        alias_m
    } else {
        let it = head(attrs);
        if (pairp(it) && (head(it).to_string() == "entry")) {
            xa_air_rt_shake_reg_attr_aliases(tail(attrs), canon, xa_air_rt_shake_collect_entry_names(tail(it), canon, alias_m))
        } else {
            xa_air_rt_shake_reg_attr_aliases(tail(attrs), canon, alias_m)
        }
    }
}

/// Builds function-lookup, alias-to-canonical, and always-kept rt_err_* maps for lowered runtime tree shaking.
pub fn xa_air_rt_shake_build_rt_maps(fns: Val, fn_m: Val, alias_m: Val, always_acc: Val) -> Val {
    if fns.is_none() {
        vec![fn_m, alias_m, always_acc]
    } else {
        let fn_ = head(fns);
        let nm = xa_air_fn_name(fn_);
        let fn_m1 = xa_sb_put(nm, fn_, fn_m);
        let alias_m1 = xa_air_rt_shake_reg_attr_aliases(xa_air_fn_attrs(fn_), nm, xa_sb_put(nm, nm, alias_m));
        let alw1 = if ((nm.len() >= 7) &&
                ((&nm[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_err_")) {
            cons(nm, always_acc)
        } else {
            always_acc
        };
        xa_air_rt_shake_build_rt_maps(tail(fns), fn_m1, alias_m1, alw1)
    }
}

/// Computes transitive reachability over lowered AIR runtime functions from the root worklist.
pub fn xa_air_rt_shake_worklist(wl: Val, visited: Val, alias_m: Val, fn_m: Val) -> Val {
    if wl.is_none() {
        visited
    } else {
        let sym_2 = head(wl);
        let rest = tail(wl);
        let ch = (if stringp(sym_2) { xa_sb_get(sym_2, alias_m) } else { None });
        if ch.is_none() {
            xa_air_rt_shake_worklist(rest, visited, alias_m, fn_m)
        } else {
            let cname = tail(ch);
            if (!(xa_sb_get(cname, visited)).is_none()) {
                xa_air_rt_shake_worklist(rest, visited, alias_m, fn_m)
            } else {
                let visited1 = xa_sb_put(cname, true, visited);
                let fh = xa_sb_get(cname, fn_m);
                let blks = (if fh.is_none() { None } else { xa_air_fn_blocks(tail(fh)) });
                let refs = if blks.is_none() {
                    None
                } else {
                    xa_air_rt_shake_scan_blks(blks, 0, xa_air_v_nblks(blks), None)
                };
                xa_air_rt_shake_worklist(xa_rev_prepend(refs, rest), visited1, alias_m, fn_m)
            }
        }
    }
}

/// Filters a runtime function list down to routines reached by the tree-shaker.
pub fn xa_air_rt_shake_filter_fns(fns: Val, visited: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(fns);
        xa_air_rt_shake_filter_fns(tail(fns), visited, (if (xa_sb_get(xa_air_fn_name(fn_), visited)).is_none() { acc } else { cons(fn_, acc) }))
    }
}

/// Tree-shakes an already-lowered AIR runtime module against user-module references, core GC/error roots, and extra roots.
pub fn xa_air_rt_shake_mod(user_mod: Val, rt_mod: Val, extra_roots: Val) -> Val {
    let rt_fns = xa_air_mod_funcs(rt_mod);
    let maps = xa_air_rt_shake_build_rt_maps(rt_fns, HashMap::new(), HashMap::new(), None);
    let fn_m = nth(0, maps);
    let alias_m = nth(1, maps);
    let err_roots = nth(2, maps);
    let core_roots = vec![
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
    ];
    let u_refs = if user_mod.is_none() {
        None
    } else {
        xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(user_mod), None)
    };
    let wl0 = xa_rev_prepend(err_roots, xa_rev_prepend(core_roots, xa_rev_prepend(extra_roots, u_refs)));
    let visited = xa_air_rt_shake_worklist(wl0, HashMap::new(), alias_m, fn_m);
    let kept_fns = xa_air_rt_shake_filter_fns(rt_fns, visited, None);
    xa_air_mk_mod(xa_air_mod_name(rt_mod), xa_air_mod_data(rt_mod), kept_fns, xa_air_mod_attrs(rt_mod))
}

/// Pushes a list of raw Alien-S v2 AST subforms onto the pre-lowering reachability scan stack.
pub fn xa_air_rt_raw_push_list(xs: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_air_rt_raw_push_list(tail(xs), cons(head(xs), stk))
    }
}

/// Enqueues only initializer expressions from let/let* bindings during raw AST dependency scanning.
pub fn xa_air_rt_raw_push_let_inits(bs: Val, stk: Val) -> Val {
    if bs.is_none() {
        stk
    } else {
        let b = head(bs);
        if (pairp(b) && (xa_list_len(b) >= 3)) {
            xa_air_rt_raw_push_let_inits(tail(bs), cons(nth(2, b), stk))
        } else {
            xa_air_rt_raw_push_let_inits(tail(bs), stk)
        }
    }
}

/// Scans an unlowered Alien-S v2 routine body for callee, data, closure, div-zero, and trap dependencies.
pub fn xa_air_rt_raw_scan_body(stk: Val, target: Val, bclo_tbl: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let form = head(stk);
        let rem = tail(stk);
        if stringp(form) {
            if ((form.len() >= 7) &&
                ((&form[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_clo_")) {
                let h = xa_sb_get(form, bclo_tbl);
                xa_air_rt_raw_scan_body(rem, target, bclo_tbl, (if h.is_none() { cons(form, acc) } else { cons(head(tail(h)), cons(form, acc)) }))
            } else {
                xa_air_rt_raw_scan_body(rem, target, bclo_tbl, acc)
            }
        } else if (!pairp(form)) {
            xa_air_rt_raw_scan_body(rem, target, bclo_tbl, acc)
        } else if (!al_truthy(&(xa_air_proper_list_p(form)))) {
            xa_air_rt_raw_scan_body(cons(head(form), cons(tail(form), rem)), target, bclo_tbl, acc)
        } else {
            let hd = xa_air_rt_kw_str(head(form));
            if (hd == "impl") {
                let branch = xa_air_rt_pick_impl(tail(form), target);
                xa_air_rt_raw_scan_body((if branch.is_none() { rem } else { xa_air_rt_raw_push_list(branch, rem) }), target, bclo_tbl, acc)
            } else if ((hd == "let") || (hd == "let*")) {
                let stk1 = xa_air_rt_raw_push_list(tail(tail(form)), rem);
                let stk2 = xa_air_rt_raw_push_let_inits(nth(1, form), stk1);
                xa_air_rt_raw_scan_body(stk2, target, bclo_tbl, acc)
            } else if (hd == "let-mv") {
                let stk1 = xa_air_rt_raw_push_list(tail(tail(tail(form))), rem);
                let stk2 = cons(nth(2, form), stk1);
                xa_air_rt_raw_scan_body(stk2, target, bclo_tbl, acc)
            } else if ((hd == "call") || (hd == "call-void") || (hd == "call-rt") || (hd == "tailcall")) {
                let nm = xa_air_rt_lbl_str(nth(1, form));
                let stk1 = xa_air_rt_raw_push_list(tail(tail(form)), rem);
                xa_air_rt_raw_scan_body(stk1, target, bclo_tbl, (if stringp(nm) { cons(nm, acc) } else { acc }))
            } else if ((hd == "call-ext") ||
                (hd == "call-ext-raw") ||
                (hd == "call-ext-void") ||
                (hd == "call-ext-raw-void")) {
                xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(tail(tail(form))), rem), target, bclo_tbl, acc)
            } else if ((hd == "call-ext-ty") || (hd == "call-ext-raw-ty")) {
                xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(tail(tail(tail(form)))), rem), target, bclo_tbl, acc)
            } else if ((hd == "sys") || (hd == "sys-void")) {
                let stk1 = xa_air_rt_raw_push_list(tail(tail(form)), rem);
                if al_truthy(&(xa_air_rt_target_pal_sys_p(target))) {
                    xa_air_rt_raw_scan_body(stk1, target, bclo_tbl, cons(xa_air_rt_sys_pal_name(xa_air_rt_lbl_str(nth(1, form))), acc))
                } else {
                    xa_air_rt_raw_scan_body(stk1, target, bclo_tbl, acc)
                }
            } else if ((hd == "sym-addr") || (hd == "data") || (hd == "sym")) {
                let nm = xa_air_rt_lbl_str(nth(1, form));
                xa_air_rt_raw_scan_body(rem, target, bclo_tbl, (if stringp(nm) { cons(nm, acc) } else { acc }))
            } else if ((hd == "call-clo") || (hd == "tailcall-clo")) {
                xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(form), rem), target, bclo_tbl, cons("rt_call_clo", acc))
            } else if ((hd == "sdiv") || (hd == "udiv") || (hd == "srem") || (hd == "urem")) {
                xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(form), rem), target, bclo_tbl, cons("rt_div_zero", acc))
            } else if ((hd == "xa-s-byte-at") || (hd == "xa-s-load-u64") || (hd == "xa-s-byte-put")) {
                xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(tail(form)), rem), target, bclo_tbl, cons("rt_prim_oob", acc))
            } else if (hd == "trap") {
                let kind = xa_air_rt_kw_str(nth(1, form));
                xa_air_rt_raw_scan_body(rem, target, bclo_tbl, cons((if (kind == "user") { "rt_b_error" } else { xa_air_rt_trap_label(kind) }), acc))
            } else {
                xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(tail(form), rem), target, bclo_tbl, acc)
            }
        }
    }
}

/// Indexes raw merged runtime routines into body, alias, signature, error-root, and label maps in one pass.
pub fn xa_air_rt_raw_build_maps_and_lbls(forms: Val, body_m: Val, alias_m: Val, sigs: Val, err_acc: Val, lbl_m: Val) -> Val {
    if forms.is_none() {
        vec![body_m, alias_m, sigs, err_acc, lbl_m]
    } else {
        let f = head(forms);
        if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "routine")) {
            let hdr = xa_air_rt_parse_routine_hdr(f);
            let nm = nth(0, hdr);
            let params = nth(1, hdr);
            let rets = nth(2, hdr);
            let attrs = nth(3, hdr);
            let body = nth(4, hdr);
            let arity = (if al_truthy(&(xa_air_rt_variadic_rt_p(nm))) { -1 } else { xa_list_len(params) });
            let body_m1 = xa_sb_put(nm, body, body_m);
            let alias_m1 = xa_air_rt_shake_reg_attr_aliases(attrs, nm, xa_sb_put(nm, nm, alias_m));
            let sigs1 = xa_sb_put(nm, rets, sigs);
            let err1 = if ((nm.len() >= 7) &&
                    ((&nm[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_err_")) {
                cons(nm, err_acc)
            } else {
                err_acc
            };
            let lbl_m1 = xa_air_rt_reg_entry_aliases(attrs, arity, xa_sb_put(nm, vec![nm, None, arity], lbl_m));
            xa_air_rt_raw_build_maps_and_lbls(tail(forms), body_m1, alias_m1, sigs1, err1, lbl_m1)
        } else {
            xa_air_rt_raw_build_maps_and_lbls(tail(forms), body_m, alias_m, sigs, err_acc, lbl_m)
        }
    }
}

/// Convenience wrapper returning the body, alias, signature, and error-root maps for raw pre-lowering shaking.
pub fn xa_air_rt_raw_build_maps(forms: Val, body_m: Val, alias_m: Val, sigs: Val, err_acc: Val) -> Val {
    let r = xa_air_rt_raw_build_maps_and_lbls(forms, body_m, alias_m, sigs, err_acc, HashMap::new());
    vec![nth(0, r), nth(1, r), nth(2, r), nth(3, r)]
}

/// Computes transitive reachability directly on raw Alien-S v2 routine bodies before lowering.
pub fn xa_air_rt_raw_worklist(wl: Val, visited: Val, alias_m: Val, body_m: Val, target: Val, bclo_tbl: Val) -> Val {
    if wl.is_none() {
        visited
    } else {
        let sym_2 = head(wl);
        let rest = tail(wl);
        let ch = (if stringp(sym_2) { xa_sb_get(sym_2, alias_m) } else { None });
        if ch.is_none() {
            xa_air_rt_raw_worklist(rest, visited, alias_m, body_m, target, bclo_tbl)
        } else {
            let cname = tail(ch);
            if (!(xa_sb_get(cname, visited)).is_none()) {
                xa_air_rt_raw_worklist(rest, visited, alias_m, body_m, target, bclo_tbl)
            } else {
                let visited1 = xa_sb_put(cname, true, visited);
                let bh = xa_sb_get(cname, body_m);
                let refs = (if bh.is_none() { None } else { xa_air_rt_raw_scan_body(tail(bh), target, bclo_tbl, None) });
                xa_air_rt_raw_worklist(xa_rev_prepend(refs, rest), visited1, alias_m, body_m, target, bclo_tbl)
            }
        }
    }
}

/// Keeps all static data forms and only the reachable raw routine forms selected by pre-lowering tree shaking.
pub fn xa_air_rt_raw_filter_forms(forms: Val, visited: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "routine")) {
            let nm = xa_air_rt_routine_name(f);
            xa_air_rt_raw_filter_forms(tail(forms), visited, (if (xa_sb_get(nm, visited)).is_none() { acc } else { cons(f, acc) }))
        } else {
            xa_air_rt_raw_filter_forms(tail(forms), visited, cons(f, acc))
        }
    }
}

/// Reports whether target lowers runtime impl arms through the static zero-libc chain (legacy static ELF builds).
pub fn xa_air_rt_static_target_p(target: Val) -> Val {
    (!(xa_air_rt_in_list_p("static", xa_air_rt_target_chain(target))).is_none())
}

/// Maps every label declared by a PAL data form list to t.
pub fn xa_air_rt_pal_data_label_set(ds: Val, m: Val) -> Val {
    if ds.is_none() {
        m
    } else {
        xa_air_rt_pal_data_label_set(tail(ds), xa_sb_put(nth(1, head(ds)), true, m))
    }
}

/// Returns true when a PAL data label is an FFI diagnostic string (`rt_d_ffi_*`) needed by zero-libc raw-buffer builtins.
pub fn xa_air_rt_pal_ffi_str_p(nm: Val) -> Val {
    (
        (nm.len() >= 9) &&
        ((&nm[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_d_ffi_")
    )
}

/// Maps PAL data labels that static x86-64 ELFs drop unconditionally (excluding `rt_d_ffi_*`, gated by `rt_ffi_trap_msg`).
pub fn xa_air_rt_pal_nonffi_label_set(ds: Val, m: Val) -> Val {
    if ds.is_none() {
        m
    } else {
        let nm = nth(1, head(ds));
        xa_air_rt_pal_nonffi_label_set(tail(ds), (if al_truthy(&(xa_air_rt_pal_ffi_str_p(nm))) { m } else { xa_sb_put(nm, true, m) }))
    }
}

/// Drops PAL-only data forms (--lib lifecycle, thread state, Darwin futex table, and unused FFI strings) on static
/// targets; retains `rt_d_ffi_*` error strings when `keep-ffi` is non-nil (static binary uses `ffi-*`/`sys-fd-*-ptr`).
pub fn xa_air_rt_drop_pal_data(forms: Val, pal_m: Val, keep_ffi: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        xa_air_rt_drop_pal_data(tail(forms), pal_m, keep_ffi, if (pairp(f) &&
                (xa_air_rt_kw_str(head(f)) == "data") &&
                pairp(tail(f)) &&
                stringp(nth(1, f)) &&
                al_truthy(&(xa_sb_has_p(nth(1, f), pal_m))) &&
                (!(al_truthy(&(keep_ffi)) && al_truthy(&(xa_air_rt_pal_ffi_str_p(nth(1, f))))))) {
            acc
        } else {
            cons(f, acc)
        })
    }
}

/// Returns the GC, allocation, symbol, arena and error routines every shaken raw runtime keeps, whatever the program.
pub fn xa_air_rt_shake_core_roots() -> Val {
    vec![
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
}

/// Select reachable raw routines and, for static x86 ELFs only, their portable data pre-interns (also dropping PAL-only
/// data on static targets), keeping complete signatures and function label map for lowering and lookup.
pub fn xa_air_rt_shaken_raw_from_refs_opts(target: Val, u_refs: Val, extra_roots: Val, trim_data: Val, index: Val) -> Val {
    let forms = xa_air_rt_full_merged_forms_for(target);
    let maps = xa_air_rt_raw_build_maps_and_lbls(forms, HashMap::new(), HashMap::new(), xa_air_rt_default_sigs(), None, HashMap::new());
    let body_m = nth(0, maps);
    let alias_m = nth(1, maps);
    let sigs = nth(2, maps);
    let err_roots = nth(3, maps);
    let lbl_map = xa_air_rt_add_tramp_lbls(nth(4, maps));
    let wl0 = xa_rev_prepend(
        err_roots,
        xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_rev_prepend(extra_roots, u_refs))
    );
    let bclo_tbl = xa_air_rt_bclo_table();
    let visited = if al_truthy(&(trim_data)) {
        xa_air_rt_raw_worklist_indexed(wl0, HashMap::new(), alias_m, body_m, target, bclo_tbl, index)
    } else {
        xa_air_rt_raw_worklist(wl0, HashMap::new(), alias_m, body_m, target, bclo_tbl)
    };
    let kept_forms0 = xa_air_rt_raw_filter_forms(forms, visited, None);
    let kept_forms = if al_truthy(&(xa_air_rt_static_target_p(target))) {
        xa_air_rt_drop_pal_data(kept_forms0, xa_air_rt_pal_data_label_set(xa_air_rt_pal_data(), HashMap::new()), (!(xa_sb_get("rt_ffi_trap_msg", visited)).is_none()), None)
    } else {
        kept_forms0
    };
    let dr = xa_air_rt_split_mod_items(kept_forms, None, None);
    vec![
        if al_truthy(&(trim_data)) {
            xa_air_rt_raw_live_data(head(dr), visited, None)
        } else {
            head(dr)
        },
        tail(dr),
        sigs,
        lbl_map
    ]
}

/// Pre-shakes raw merged runtime routines before lowering to skip dead routines, returning (rt-mod . full-lbl-map).
pub fn xa_air_rt_shaken_mod_from_refs_opts(target: Val, u_refs: Val, extra_roots: Val, fix_eff_p: Val) -> Val {
    let raw = xa_air_rt_shaken_raw_from_refs(target, u_refs, extra_roots);
    let fns0 = xa_air_rt_lower_routines(nth(1, raw), target, nth(2, raw));
    let fns = (if al_truthy(&(fix_eff_p)) { xa_air_l_fix_effects_opts(fns0, true) } else { fns0 });
    cons(xa_air_mk_mod("xa_rt_full", nth(0, raw), fns, vec!["privileged"]), nth(3, raw))
}

/// Splits the complete merged runtime WITHOUT lowering its routines, returning (data rforms sigs full-lbl-map);
/// lowering each rform with `xa-air-rt-lower-routine-sigs` reproduces `xa-air-rt-full-mod-and-lbl-map` exactly.
pub fn xa_air_rt_full_raw_and_lbl_map() -> Val {
    let forms = xa_air_rt_full_merged_forms();
    let sigs = xa_air_rt_scan_mod_sigs(forms, xa_air_rt_default_sigs());
    let dr = xa_air_rt_split_mod_items(forms, None, None);
    vec![
        head(dr),
        tail(dr),
        sigs,
        xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(forms, HashMap::new()))
    ]
}

/// Builds a name -> t membership map over raw (routine ...) forms (stands in for lowered-function lookups).
pub fn xa_air_rt_rform_names_map(rforms: Val, m: Val) -> Val {
    if rforms.is_none() {
        m
    } else {
        let nm = xa_air_rt_routine_name(head(rforms));
        xa_air_rt_rform_names_map(tail(rforms), (if stringp(nm) { xa_sb_put(nm, true, m) } else { m }))
    }
}

/// Returns one lowered function's distinct builtin-closure labels in first-occurrence order (per-function slice
/// of `xa-air-rt-collect-fns-bclos`, so parallel workers can scan their own functions).
pub fn xa_air_rt_fn_bclo_list(fn_: Val, tbl: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    reverse(tail(xa_air_rt_collect_blks_bclos(blks, 0, xa_air_v_nblks(blks), tbl, HashMap::new(), None)))
}

/// Per-function builtin-closure label lists for a lowered function list (module order).
pub fn xa_air_rt_fns_bclo_lists(fns: Val, tbl: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_fns_bclo_lists(tail(fns), tbl, cons(xa_air_rt_fn_bclo_list(head(fns), tbl), acc))
    }
}

/// Appends the not-yet-seen labels of one ordered label list onto a (seen . acc-rev) accumulator pair.
pub fn xa_air_rt_merge_bclo_list(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(seen, acc)
    } else if al_truthy(&(xa_sb_has_p(head(xs), seen))) {
        xa_air_rt_merge_bclo_list(tail(xs), seen, acc)
    } else {
        xa_air_rt_merge_bclo_list(tail(xs), xa_sb_put(head(xs), true, seen), cons(head(xs), acc))
    }
}

/// Folds per-function builtin-closure lists (in module function order) into a global (seen . acc-rev) pair,
/// matching a sequential `xa-air-rt-collect-fns-bclos` scan of the same functions.
pub fn xa_air_rt_merge_fn_bclo_lists(lists: Val, seen: Val, acc: Val) -> Val {
    if lists.is_none() {
        cons(seen, acc)
    } else {
        let m = xa_air_rt_merge_bclo_list(head(lists), seen, acc);
        xa_air_rt_merge_fn_bclo_lists(tail(lists), head(m), tail(m))
    }
}

/// Same result as `xa-air-rt-collect-bclo-refs` for a runtime module whose functions were scanned per function
/// (`fn-lists`, module order) instead of materialized: then data, `cmod` data and `cmod` quotes are scanned.
pub fn xa_air_rt_bclo_refs_from_fn_lists(fn_lists: Val, data: Val, cmod: Val, tbl: Val) -> Val {
    let r0 = xa_air_rt_merge_fn_bclo_lists(fn_lists, HashMap::new(), None);
    let r1 = xa_air_rt_scan_sexp_bclos(data, tbl, head(r0), tail(r0));
    let r2 = if cmod.is_none() {
        r1
    } else {
        xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(cmod), tbl, head(r1), tail(r1))
    };
    let r3 = if cmod.is_none() {
        r2
    } else {
        xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(cmod), tbl, head(r2), tail(r2))
    };
    reverse(tail(r3))
}

/// Pre-shakes and lowers the portable runtime from a user AIR module's references with optional effect fixup.
pub fn xa_air_rt_shaken_mod_and_lbl_map_opts(target: Val, user_lmod: Val, extra_roots: Val, fix_eff_p: Val) -> Val {
    let u_refs = if user_lmod.is_none() {
        None
    } else {
        xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(user_lmod), None)
    };
    xa_air_rt_shaken_mod_from_refs_opts(target, u_refs, extra_roots, fix_eff_p)
}

/// Pre-shakes and lowers the portable runtime (without effect fixup) together with its full label map.
pub fn xa_air_rt_shaken_mod_and_lbl_map(target: Val, user_lmod: Val, extra_roots: Val) -> Val {
    xa_air_rt_shaken_mod_and_lbl_map_opts(target, user_lmod, extra_roots, None)
}

/// Returns only the pre-shaken lowered AIR runtime module for a user program and extra roots.
pub fn xa_air_rt_shaken_mod(target: Val, user_lmod: Val, extra_roots: Val) -> Val {
    head(xa_air_rt_shaken_mod_and_lbl_map_opts(target, user_lmod, extra_roots, None))
}

/// Deduplicates runtime symbol names while preserving stable export order for the JIT symbol table.
pub fn xa_air_rt_jit_syms_dedup(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let s = head(xs);
        if (stringp(s) && (xa_sb_get(s, seen)).is_none()) {
            xa_air_rt_jit_syms_dedup(tail(xs), xa_sb_put(s, true, seen), cons(s, acc))
        } else {
            xa_air_rt_jit_syms_dedup(tail(xs), seen, acc)
        }
    }
}

/// Emits the x86-64 O(1)-stack return-guard and MV-truncation trampoline (`rt_tail_guard`, `rt_tail_guard_ret`,
/// `rt_tail_guard_chk`) onto an xa-asm accumulator.
/// Entry (via jmp after caller epilogue): rdi..r9 = args 0..5, r10 = clo, r11 = target code addr,
/// rax = guard code (0 = MV truncation only, 1..21 = primitive type guard + MV truncation).
/// Pushes at most one 0-GC-slot frame ([rbp-8] = 0, [rbp-16] = 45-bit exact-order guard state):
///   bits  2..21: mask_B  (non-fix guards inner to the most recent fix guard)
///   bit   22   : has_fix (whether code 1 / i64 guard is active)
///   bits 23..44: mask_A  (non-fix guards outer to the most recent fix guard, shifted by 23)
pub fn xa_air_rt_emit_tail_guard_x64_onto(acc: Val) -> Val {
    xa_asm(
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
}

/// Raw-pointer FD builtins (`sys-fd-read-ptr`, `sys-fd-read-exact-ptr`, `sys-fd-write-ptr`, which need `io` + `ffi`):
/// their entry routines and builtin closures.
pub fn xa_air_rt_raw_fd_ptr_sym_p(s: Val) -> Val {
    (
        (s == "rt_b_sys_fd_read_ptr") ||
        (
            (s == "rt_b_sys_fd_read_exact_ptr") ||
            (
                (s == "rt_b_sys_fd_write_ptr") ||
                (
                    (s == "rt_clo_sys_fd_read_ptr") ||
                    ((s == "rt_clo_sys_fd_read_exact_ptr") || (s == "rt_clo_sys_fd_write_ptr"))
                )
            )
        )
    )
}

/// Predicate excluding --lib/PAL/FFI routines from the static zero-libc ELF64 JIT symbol table. JIT units, Tier-1
/// sandboxes included, are never granted `ffi`, so nothing that touches raw memory is linkable from one: `rt_ffi_*`,
/// the in-place `rt_fbip_ffi_*`, the `rt_clo_ffi_*` builtin closures and the raw-pointer `sys-fd-*-ptr` symbols.
pub fn xa_air_rt_jit_skip_key_p(s: Val) -> Val {
    if stringp(s) {
        if ((s.len() >= 7) &&
                ((&s[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_lib_")) {
            true
        } else {
            if ((s.len() >= 7) &&
                    ((&s[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_pal_")) {
                true
            } else {
                if ((s.len() >= 7) &&
                        ((&s[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_ffi_")) {
                    true
                } else {
                    if ((s.len() >= 12) &&
                            ((&s[0..12] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_fbip_ffi_")) {
                        true
                    } else {
                        if ((s.len() >= 11) &&
                                ((&s[0..11] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_clo_ffi_")) {
                            true
                        } else {
                            al_or(xa_air_rt_raw_fd_ptr_sym_p(s), || (s == "rt_init_main_tc"))
                        }
                    }
                }
            }
        }
    } else {
        None
    }
}

/// Tail-recursively filters out --lib/PAL/FFI symbols from the static JIT symbol list.
pub fn xa_air_rt_jit_filter_keys(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        xa_air_rt_jit_filter_keys(tail(xs), (if al_truthy(&(xa_air_rt_jit_skip_key_p(x))) { acc } else { cons(x, acc) }))
    }
}

/// Builds the complete exported JIT symbol list (runtime functions, trampolines, BSS globals, and rt_clo_* closures).
pub fn xa_air_rt_jit_syms_from(lmap: Val) -> Val {
    let bclo = xa_air_rt_bclo_table();
    let tramps = vec![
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
    ];
    let globals = vec![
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
    ];
    let all = xa_append_fast(
        xa_air_rt_jit_filter_keys(map_keys(lmap), None),
        xa_append_fast(tramps, xa_append_fast(globals, xa_air_rt_jit_filter_keys(map_keys(bclo), None)))
    );
    xa_air_rt_jit_syms_dedup(all, HashMap::new(), None)
}

/// Returns the full deduplicated JIT runtime symbol table derived from the full merged label map.
pub fn xa_air_rt_jit_syms() -> Val {
    xa_air_rt_jit_syms_from(xa_air_rt_full_fn_lbl_map())
}

/// Tests whether a symbol references any JIT or sandbox runtime entry point or closure.
pub fn xa_air_rt_jit_ref_p(sym_2: Val) -> Val {
    (
        (sym_2 == "rt_b_xa_jit_call") ||
        (
            (sym_2 == "rt_b_xa_jit_sandbox") ||
            (
                (sym_2 == "rt_b_xa_jit_sandbox_stats") ||
                (
                    (sym_2 == "rt_b_xa_jit_sandbox_isolated") ||
                    (
                        (sym_2 == "rt_build_jit_symalist") ||
                        (
                            (sym_2 == "rt_clo_xa_jit_call") ||
                            (
                                (sym_2 == "rt_clo_xa_jit_sandbox") ||
                                ((sym_2 == "rt_clo_xa_jit_sandbox_stats") || (sym_2 == "rt_clo_xa_jit_sandbox_isolated"))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Reports whether any symbol in a reference list invokes JIT or sandbox runtime support.
pub fn xa_air_rt_any_jit_ref_p(refs: Val) -> Val {
    if refs.is_none() {
        None
    } else if al_truthy(&(xa_air_rt_jit_ref_p(head(refs)))) {
        true
    } else {
        xa_air_rt_any_jit_ref_p(tail(refs))
    }
}

/// Tests whether a compiled module defines a JIT compiler entry function (xa-jit-compile*).
pub fn xa_air_rt_jit_fn_name_p(nm: Val) -> Val {
    (
        (nm == "xa-jit-compile") ||
        (
            (nm == "xa-jit-compile-sandbox") ||
            ((nm == "xa_jit_compile") || (nm == "xa_jit_compile_sandbox"))
        )
    )
}

/// Reports whether any function in a module is a JIT compiler entry point.
pub fn xa_air_rt_any_jit_fn_p(fns: Val) -> Val {
    if fns.is_none() {
        None
    } else if al_truthy(&(xa_air_rt_jit_fn_name_p(xa_air_fn_name(head(fns))))) {
        true
    } else {
        xa_air_rt_any_jit_fn_p(tail(fns))
    }
}

/// Determines whether a lowered module requires the full JIT symbol table and unshaken runtime exports.
pub fn xa_air_rt_mod_uses_jit_p(lmod: Val) -> Val {
    if lmod.is_none() {
        None
    } else {
        al_or(
            xa_air_rt_any_jit_fn_p(xa_air_mod_funcs(lmod)),
            || al_or(
                xa_air_rt_any_jit_ref_p(xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(lmod), None)),
                || xa_air_rt_any_jit_ref_p(xa_air_rt_collect_bclo_refs(lmod, None))
            )
        )
    }
}

/// Filters candidate JIT symbol names to those actually defined in the linked symbol map.
pub fn xa_air_rt_filter_defined_syms(syms: Val, def_map: Val, acc: Val) -> Val {
    if syms.is_none() {
        reverse(acc)
    } else {
        let s = head(syms);
        xa_air_rt_filter_defined_syms(tail(syms), def_map, (if (xa_sb_get(s, def_map)).is_none() { acc } else { cons(s, acc) }))
    }
}

/// Builds a name-presence map from a list of AIR functions for subset parity assertions.
pub fn xa_air_rt_fn_names_map(fns: Val, m: Val) -> Val {
    if fns.is_none() {
        m
    } else {
        xa_air_rt_fn_names_map(tail(fns), xa_sb_put(xa_air_fn_name(head(fns)), true, m))
    }
}

/// Checks that every function in a list is present in a target name map.
pub fn xa_air_rt_fn_subset_p(fns: Val, target_m: Val) -> Val {
    if fns.is_none() {
        true
    } else if (xa_sb_get(xa_air_fn_name(head(fns)), target_m)).is_none() {
        None
    } else {
        xa_air_rt_fn_subset_p(tail(fns), target_m)
    }
}

/// True when IR instructions a, b are `(15 r lbl)` (lea-rip) then `(71 360 r)`: lbl becomes the gs:[360] landing pad
/// that rt_sb_longjmp jumps to.
pub fn xa_air_rt_m4b_pad_pair_p(a: Val, b: Val) -> Val {
    (
        pairp(a) &&
        (
            pairp(b) &&
            ((head(a) == 15) && ((head(b) == 71) && ((nth(1, b) == 360) && (nth(2, b) == nth(1, a)))))
        )
    )
}

/// Collects, in order, every rt_sb_longjmp landing-pad label the M4b x86-64 trampoline IR xs publishes in gs:[360].
pub fn xa_air_rt_m4b_unwind_pads(xs: Val, acc: Val) -> Val {
    if (xs.is_none() || tail(xs).is_none()) {
        reverse(acc)
    } else if al_truthy(&(xa_air_rt_m4b_pad_pair_p(head(xs), head(tail(xs))))) {
        xa_air_rt_m4b_unwind_pads(tail(tail(xs)), cons(nth(2, head(xs)), acc))
    } else {
        xa_air_rt_m4b_unwind_pads(tail(xs), acc)
    }
}

/// Returns the IR instructions after the label `(0 lbl)` in xs, or nil when xs never defines lbl.
pub fn xa_air_rt_m4b_after_label(xs: Val, lbl: Val) -> Val {
    if xs.is_none() {
        None
    } else if (pairp(head(xs)) && (head(head(xs)) == 0) && (nth(1, head(xs)) == lbl)) {
        tail(xs)
    } else {
        xa_air_rt_m4b_after_label(tail(xs), lbl)
    }
}

/// True when the straight-line prefix xs of a landing pad (up to its first label, branch, call, ret or jmp-r) reloads
/// each GC-root callee-saved register rbx/r14/r15 from an rbp frame slot (`(2 reg 5 off)`) and keeps it; flags r3/r14/r15
/// record the reloads seen so far, and a later mov-rr / mov-ri / gs load into that register clears its flag.
pub fn xa_air_rt_m4b_pad_reloads_p(xs: Val, r3: Val, r14: Val, r15: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let ins = head(xs);
        let op = (if pairp(ins) { head(ins) } else { -1 });
        let stop = ((op == 0) || ((op == 5) || ((op == 7) || ((op == 9) || ((op == 21) || (op == 60))))));
        let ld = ((op == 2) && (nth(2, ins) == 5));
        let wr = ((op == 1) || ((op == 4) || (op == 70)));
        let dst = (if (al_truthy(&(ld)) || al_truthy(&(wr))) { nth(1, ins) } else { -1 });
        if al_truthy(&(stop)) {
            (if al_truthy(&(r3)) { (if al_truthy(&(r14)) { r15 } else { None }) } else { None })
        } else {
            xa_air_rt_m4b_pad_reloads_p(tail(xs), (if (dst == 3) { ld } else { r3 }), (if (dst == 14) { ld } else { r14 }), (if (dst == 15) { ld } else { r15 }))
        }
    }
}

/// Returns the landing pads in lbls whose straight-line prefix in the trampoline IR ir reaches a call (or any branch)
/// before reloading rbx/r14/r15 from the counted frame. rt_sb_longjmp restores the entry-time TC+376..392 copies,
/// which no GC updates, and rt_gc_entry pushes those registers as roots.
pub fn xa_air_rt_m4b_stale_pads(ir: Val, lbls: Val, acc: Val) -> Val {
    if lbls.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_m4b_stale_pads(ir, tail(lbls), if al_truthy(&(xa_air_rt_m4b_pad_reloads_p(xa_air_rt_m4b_after_label(ir, head(lbls)), None, None, None))) {
            acc
        } else {
            cons(head(lbls), acc)
        })
    }
}

/// True when the string s is an element of the list xs.
pub fn xa_air_rt_m4b_str_in_p(s: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == s) {
        true
    } else {
        xa_air_rt_m4b_str_in_p(s, tail(xs))
    }
}

/// Verifies the full M4b merged runtime on x86-64 and aarch64, label-map parity, pre-shaken vs post-shaken soundness,
/// and that every x86-64 rt_sb_longjmp landing pad reloads its GC-updated rbx/r14/r15 before any call.
pub fn xa_air_rt_m4b_selftest() -> Val {
    let m_x64 = xa_air_rt_full_mod("x86-64");
    let m_a64 = xa_air_rt_full_mod("aarch64");
    let vx64 = xa_air_verify_mod_opts(m_x64, true);
    let va64 = xa_air_verify_mod_opts(m_a64, true);
    let e0 = if al_truthy(&(head(vx64))) {
        None
    } else {
        cons(concat("x64 full verify failed: ", (nth(1, vx64)).to_string()), None)
    };
    let e1 = if al_truthy(&(head(va64))) {
        e0
    } else {
        cons(concat("a64 full verify failed: ", (nth(1, va64)).to_string()), e0)
    };
    let lmap = xa_air_rt_full_fn_lbl_map();
    let lowered_lmap = {
        let __th_1 = xa_air_rt_build_fn_lbl_loop(xa_air_mod_funcs(m_x64), HashMap::new());
        let __th_2 = xa_sb_put("rt_gc_entry", vec!["rt_gc_entry", None, 0], __th_1);
        let __th_3 = xa_sb_put("rt_call_clo", vec!["rt_call_clo", None, 3], __th_2);
        let __th_4 = xa_sb_put("rt_call_clo_vec", vec!["rt_call_clo_vec", None, 2], __th_3);
        let __th_5 = xa_sb_put("rt_b_xa_try", vec!["rt_b_xa_try", None, 1], __th_4);
        let __th_6 = xa_sb_put("rt_unwind_return", vec!["rt_unwind_return", None, 1], __th_5);
        let __th_7 = xa_sb_put("rt_clone_thread", vec!["rt_clone_thread", None, 4], __th_6);
        let __th_8 = xa_sb_put("rt_jit_invoke_tramp", vec!["rt_jit_invoke_tramp", None, 7], __th_7);
        let __th_9 = xa_sb_put("rt_sb_longjmp", vec!["rt_sb_longjmp", None, 1], __th_8);
        let __th_10 = xa_sb_put("rt_lib_run_init_on_tc", vec!["rt_lib_run_init_on_tc", None, 1], __th_9);
        let __th_11 = xa_sb_put("xa_init_program", vec!["xa_init_program", None, 0], __th_10);
        xa_sb_put("rt_sha256_blocks_shani", vec!["rt_sha256_blocks_shani", None, 3], __th_11)
    };
    let e2 = if ((lmap == lowered_lmap) &&
            (tail(xa_sb_get("rt_b_sha256", lmap)) == vec!["rt_b_sha256", None, 1]) &&
            (tail(xa_sb_get("rt_b_hmac_sha256", lmap)) == vec!["rt_b_hmac_sha256", None, 2]) &&
            (tail(xa_sb_get("rt_b_funcall", lmap)) == vec!["rt_b_funcall", None, -1]) &&
            (tail(xa_sb_get("rt_b_apply", lmap)) == vec!["rt_b_apply", None, -1]) &&
            (tail(xa_sb_get("rt_b_xa_jit_sandbox", lmap)) == vec!["rt_b_xa_jit_sandbox", None, -1]) &&
            (tail(xa_sb_get("rt_clone_thread", lmap)) == vec!["rt_clone_thread", None, 4]) &&
            (tail(xa_sb_get("rt_jit_invoke_tramp", lmap)) == vec!["rt_jit_invoke_tramp", None, 7]) &&
            (tail(xa_sb_get("rt_call_clo_vec", lmap)) == vec!["rt_call_clo_vec", None, 2]) &&
            (tail(xa_sb_get("rt_lib_run_init_on_tc", lmap)) == vec!["rt_lib_run_init_on_tc", None, 1]) &&
            (tail(xa_sb_get("xa_init_program", lmap)) == vec!["xa_init_program", None, 0])) {
        e1
    } else {
        cons("full fn-lbl-map check failed", e1)
    };
    let shk_x64 = xa_air_rt_shake_mod(None, m_x64, None);
    let shk_pr_x64 = xa_air_rt_shaken_mod_and_lbl_map_opts("x86-64", None, None, true);
    let shkn_x64 = head(shk_pr_x64);
    let shk_a64 = xa_air_rt_shake_mod(None, m_a64, None);
    let shkn_a64 = head(xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", None, None, true));
    let vshk_x64 = xa_air_verify_mod_opts(shkn_x64, true);
    let vshk_a64 = xa_air_verify_mod_opts(shkn_a64, true);
    let e3 = if (al_truthy(&(head(vshk_x64))) &&
            al_truthy(&(head(vshk_a64))) &&
            (tail(shk_pr_x64) == lmap) &&
            al_truthy(&(xa_air_rt_fn_subset_p(xa_air_mod_funcs(shk_x64), xa_air_rt_fn_names_map(xa_air_mod_funcs(shkn_x64), HashMap::new())))) &&
            al_truthy(&(xa_air_rt_fn_subset_p(xa_air_mod_funcs(shk_a64), xa_air_rt_fn_names_map(xa_air_mod_funcs(shkn_a64), HashMap::new()))))) {
        e2
    } else {
        cons("shaken-mod parity/verify failed", e2)
    };
    let tramp_ir = xa_air_m4b_trampoline_ir();
    let pads = xa_air_rt_m4b_unwind_pads(tramp_ir, None);
    let stale = xa_air_rt_m4b_stale_pads(tramp_ir, pads, None);
    let e4 = (if (!(al_truthy(&(xa_air_rt_m4b_str_in_p("rt_sb_catch", pads))) &&
        al_truthy(&(xa_air_rt_m4b_str_in_p("rt_try_catch", pads))))) { cons(concat("m4b unwind landing pads not found: ", pads.to_string()), e3) } else { (if stale.is_none() { e3 } else { cons(concat("m4b unwind landing pads use stale TC+376..392 rbx/r14/r15: ", stale.to_string()), e3) }) });
    if e4.is_none() {
        vec![true, "xa-air-rt-m4b-selftest", xa_list_len(xa_air_mod_funcs(m_x64))]
    } else {
        vec![None, "xa-air-rt-m4b-selftest", reverse(e4)]
    }
}

/// Asserts that every GC/allocator routine carries noguard and never declares a GC-traced val SSA slot.
pub fn xa_air_rt_check_gc_nogc_slots(fns: Val, names: Val, errs: Val) -> Val {
    if names.is_none() {
        errs
    } else {
        let nm = head(names);
        let fn_ = xa_air_rt_find_fn(fns, nm);
        if fn_.is_none() {
            xa_air_rt_check_gc_nogc_slots(fns, tail(names), cons(concat("missing GC fn: ", nm), errs))
        } else {
            let has_val = xa_air_rt_valtbl_has_val_p(xa_air_fn_valord(fn_), xa_air_fn_valtbl(fn_));
            let has_ng = xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "noguard");
            let e1 = if al_truthy(&(has_val)) {
                cons(concat("GC fn uses val type (N>0): ", nm), errs)
            } else {
                errs
            };
            let e2 = (if al_truthy(&(has_ng)) { e1 } else { cons(concat("GC fn missing noguard: ", nm), e1) });
            xa_air_rt_check_gc_nogc_slots(fns, tail(names), e2)
        }
    }
}

/// Finds a lowered AIR function by exact string name in a module's function list.
pub fn xa_air_rt_find_fn(fns: Val, nm: Val) -> Val {
    if fns.is_none() {
        None
    } else if (xa_air_fn_name(head(fns)) == nm) {
        head(fns)
    } else {
        xa_air_rt_find_fn(tail(fns), nm)
    }
}

/// Checks whether a lowered function's SSA value table contains any GC-traced "val"-typed slot.
pub fn xa_air_rt_valtbl_has_val_p(vord: Val, valtbl: Val) -> Val {
    if vord.is_none() {
        None
    } else {
        let e = xa_sb_get(head(vord), valtbl);
        let ty = (if e.is_none() { None } else { nth(1, tail(e)) });
        if (stringp(ty) && (ty == "val")) {
            true
        } else {
            xa_air_rt_valtbl_has_val_p(tail(vord), valtbl)
        }
    }
}

/// Checks whether any instruction in a block issues a direct call to a named target routine.
pub fn xa_air_rt_insts_call_p(insts: Val, i: Val, n: Val, target: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins);
        let args = xa_air_inst_args(ins);
        if ((op == "call") && pairp(args) && (head(args) == vec![sym("imm-sym"), target])) {
            true
        } else {
            xa_air_rt_insts_call_p(insts, al_wrap((i + 1)), n, target)
        }
    }
}

/// Checks whether any block in a function calls or tailcalls a named target routine.
pub fn xa_air_rt_blks_call_p(blocks: Val, b: Val, nb: Val, target: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let tm = xa_air_blk_term(blk);
        let targs = (if tm.is_none() { None } else { xa_air_term_args(tm) });
        if (al_truthy(&(xa_air_rt_insts_call_p(insts, 0, xa_air_v_ninsts(insts), target))) ||
            ((!tm.is_none()) &&
                (xa_air_term_op(tm) == "tailcall") &&
                pairp(targs) &&
                (head(targs) == vec![sym("imm-sym"), target]))) {
            true
        } else {
            xa_air_rt_blks_call_p(blocks, al_wrap((b + 1)), nb, target)
        }
    }
}

/// Reports whether a lowered AIR function directly calls or tailcalls a given target symbol.
pub fn xa_air_rt_fn_calls_p(fn_: Val, target: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    xa_air_rt_blks_call_p(blocks, 0, xa_air_v_nblks(blocks), target)
}

/// Returns the first non-void return operand found across a function's basic blocks.
pub fn xa_air_rt_blks_ret_op(blocks: Val, b: Val, nb: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let tm = xa_air_blk_term(blk);
        let targs = (if tm.is_none() { None } else { xa_air_term_args(tm) });
        if ((!tm.is_none()) && (xa_air_term_op(tm) == "ret") && pairp(targs)) {
            head(targs)
        } else {
            xa_air_rt_blks_ret_op(blocks, al_wrap((b + 1)), nb)
        }
    }
}

/// Extracts the return operand of a single-return test function for selftest assertions.
pub fn xa_air_rt_fn_ret_op(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    xa_air_rt_blks_ret_op(blocks, 0, xa_air_v_nblks(blocks))
}

/// Selftest probe: lowers a one-routine module returning (arch-id) for the named target descriptor and reports
/// whether it folded to the constant want (1 for AArch64 targets, 0 for x86-64).
pub fn xa_air_rt_selftest_arch_td_p(tname: Val, want: Val) -> Val {
    let m = xa_air_rt_lower_mod_groups("m4b_arch_td", xa_tgt_lookup(tname), None, vec![
        vec![
            vec![
                sym("routine"),
                "f_arch_td",
                None,
                sym("->"),
                vec![sym("i64")],
                vec![sym("ret"), vec![sym("arch-id")]]
            ]
        ]
    ]);
    let f = xa_air_rt_find_fn(xa_air_mod_funcs(m), "f_arch_td");
    ((!f.is_none()) && (xa_air_rt_fn_ret_op(f) == vec![sym("imm-i"), want]))
}

/// Self-test suite verifying M4a core and M4b Alien-S v2 lowering, print/parse roundtrip, noguard GC invariants, and regressions.
pub fn xa_air_rt_selftest() -> Val {
    let m_x64 = xa_air_rt_core_mod("x86-64");
    let m_a64 = xa_air_rt_core_mod("aarch64");
    let vx64 = xa_air_verify_mod_opts(m_x64, true);
    let va64 = xa_air_verify_mod_opts(m_a64, true);
    let e0 = if al_truthy(&(head(vx64))) {
        None
    } else {
        cons(concat("x64 verify failed: ", (nth(1, vx64)).to_string()), None)
    };
    let e1 = if al_truthy(&(head(va64))) {
        e0
    } else {
        cons(concat("a64 verify failed: ", (nth(1, va64)).to_string()), e0)
    };
    let px64 = xa_air_parse_str(xa_air_print_mod(m_x64));
    let e2 = if al_truthy(&(head(px64))) {
        e1
    } else {
        cons(concat("x64 print/parse failed: ", tail(px64).to_string()), e1)
    };
    let e3 = xa_air_rt_check_gc_nogc_slots(xa_air_mod_funcs(m_x64), vec![
        "rt_alloc",
        "rt_alloc_slow",
        "rt_gc_copy",
        "rt_gc_scan_range",
        "rt_gc_scan_obj",
        "rt_gc_sweep_syms",
        "rt_gc_run",
        "rt_gc_grow_for"
    ], e2);
    let lmap = xa_air_rt_core_fn_lbl_map();
    let e4 = if ((tail(xa_sb_get("rt_b_cons", lmap)) == vec!["rt_b_cons", None, 2]) &&
            (tail(xa_sb_get("rt_b_vec", lmap)) == vec!["rt_b_vec", None, -1]) &&
            (tail(xa_sb_get("rt_b_not", lmap)) == vec!["rt_b_not", None, 1]) &&
            (tail(xa_sb_get("rt_intern_buf", lmap)) == vec!["rt_intern_buf", None, 2]) &&
            (tail(xa_sb_get("rt_err_type", lmap)) == vec!["rt_err_type", None, 0])) {
        e3
    } else {
        cons("fn-lbl-map check failed", e3)
    };
    let tmod = xa_air_rt_lower_mod("t_impl", vec![
        vec![
            sym("routine"),
            "f_impl",
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("sum"), sym("i64"), 0], vec![sym("i"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                    vec![
                        sym("let"),
                        vec![vec![sym("i"), sym("i64"), 99]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("i"), 2], vec![sym("continue")]],
                    vec![sym("if"), vec![sym(">"), sym("i"), 5], vec![sym("break")]],
                    vec![
                        sym("impl"),
                        vec![sym("x86-64"), vec![sym("set!"), sym("sum"), vec![sym("+"), sym("sum"), sym("i")]]],
                        vec![
                            sym("aarch64"),
                            vec![sym("set!"), sym("sum"), vec![sym("+"), sym("sum"), vec![sym("*"), sym("i"), 2]]]
                        ],
                        vec![sym("portable"), vec![sym("set!"), sym("sum"), vec![sym("+"), sym("sum"), sym("i")]]]
                    ]
                ],
                vec![sym("ret"), sym("sum")]
            ]
        ]
    ], "aarch64");
    let vt = xa_air_verify_mod_opts(tmod, true);
    let e5 = if al_truthy(&(head(vt))) {
        e4
    } else {
        cons(concat("t_impl verify failed: ", (nth(1, vt)).to_string()), e4)
    };
    let grow_x64 = xa_air_rt_find_fn(xa_air_mod_funcs(m_x64), "rt_gc_grow_for");
    let grow_a64 = xa_air_rt_find_fn(xa_air_mod_funcs(m_a64), "rt_gc_grow_for");
    let e6 = if ((!grow_x64.is_none()) &&
            (!grow_a64.is_none()) &&
            al_truthy(&(xa_air_rt_fn_calls_p(grow_x64, "rt_gc_entry"))) &&
            (!(al_truthy(&(xa_air_rt_fn_calls_p(grow_x64, "rt_gc_run"))))) &&
            al_truthy(&(xa_air_rt_fn_calls_p(grow_a64, "rt_gc_entry"))) &&
            (!(al_truthy(&(xa_air_rt_fn_calls_p(grow_a64, "rt_gc_run")))))) {
        e5
    } else {
        cons("rt_gc_grow_for gc_entry check failed", e5)
    };
    let eqset_mod = xa_air_rt_lower_mod("t_eq_set", vec![
        vec![
            sym("routine"),
            "f_eq_set",
            vec![vec![sym("c"), sym("i64")], vec![sym("y"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("let"),
                vec![vec![sym("x"), sym("i64"), 10]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("c"), 0],
                    vec![sym("set!"), sym("x"), sym("y")],
                    vec![sym("set!"), sym("x"), sym("y")]
                ],
                vec![sym("ret"), sym("x")]
            ]
        ]
    ], "x86-64");
    let veq = xa_air_verify_mod_opts(eqset_mod, true);
    let eqset_fn = xa_air_rt_find_fn(xa_air_mod_funcs(eqset_mod), "f_eq_set");
    let e7 = if (al_truthy(&(head(veq))) &&
            (!eqset_fn.is_none()) &&
            (xa_air_rt_fn_ret_op(eqset_fn) == vec![sym("var"), "y"])) {
        e6
    } else {
        cons("t_eq_set check failed", e6)
    };
    let m4b_forms_a = vec![
        vec![sym("data"), "d_m4b", "string", "m4b"],
        vec![sym("routine"), "f_arch", None, sym("->"), vec![sym("i64")], vec![sym("ret"), 999]],
        vec![
            sym("routine"),
            "f_mem_jit",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("let"),
                vec![vec![sym("p"), sym("ptr"), vec![sym("alloca"), 64]]],
                vec![sym("icache-flush"), vec![sym("ptr->i64"), sym("p")], 64],
                vec![sym("ret"), vec![sym("ptr->i64"), sym("p")]]
            ]
        ],
        vec![
            sym("routine"),
            "f_float",
            vec![vec![sym("x"), sym("i64")], vec![sym("a"), sym("f64")], vec![sym("b"), sym("f64")]],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("c"),
                        sym("f64"),
                        vec![
                            sym("fadd"),
                            vec![
                                sym("fsub"),
                                vec![sym("fmul"), sym("a"), sym("b")],
                                vec![sym("fdiv"), sym("a"), vec![sym("f"), 2.0]]
                            ],
                            vec![sym("fsqrt"), vec![sym("f"), 9.0]]
                        ]
                    ],
                    vec![sym("cf"), sym("f64"), vec![sym("fma"), sym("a"), sym("b"), sym("c")]],
                    vec![sym("d"), sym("f64"), vec![sym("fadd"), sym("cf"), vec![sym("i64->f64"), sym("x")]]],
                    vec![sym("f32a"), sym("f32"), vec![sym("f64->f32"), sym("a")]],
                    vec![sym("f32b"), sym("f32"), vec![sym("f64->f32"), sym("b")]],
                    vec![
                        sym("f32c"),
                        sym("f32"),
                        vec![
                            sym("f32-fma"),
                            sym("f32a"),
                            sym("f32b"),
                            vec![
                                sym("f32-add"),
                                vec![sym("f32-sub"), sym("f32a"), sym("f32b")],
                                vec![
                                    sym("f32-mul"),
                                    sym("f32a"),
                                    vec![sym("f32-div"), sym("f32b"), vec![sym("f64->f32"), vec![sym("f"), 2.0]]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("d2"), sym("f64"), vec![sym("fadd"), sym("d"), vec![sym("f32->f64"), sym("f32c")]]],
                    vec![
                        sym("ok"),
                        sym("b1"),
                        vec![
                            sym("and"),
                            vec![sym("f=="), sym("d2"), sym("d2")],
                            vec![sym("f!="), sym("d2"), vec![sym("f"), 0.0]],
                            vec![sym("f<"), vec![sym("f"), 1.0], vec![sym("f"), 2.0]],
                            vec![sym("f<="), vec![sym("f"), 1.0], vec![sym("f"), 1.0]],
                            vec![sym("f>"), vec![sym("f"), 2.0], vec![sym("f"), 1.0]],
                            vec![sym("f>="), vec![sym("f"), 2.0], vec![sym("f"), 2.0]],
                            vec![sym("f-ord"), sym("d2"), sym("d2")]
                        ]
                    ],
                    vec![
                        sym("b64"),
                        sym("i64"),
                        vec![sym("f64->bits"), vec![sym("bits->f64"), vec![sym("f64->bits"), sym("d2")]]]
                    ],
                    vec![
                        sym("b32"),
                        sym("i32"),
                        vec![sym("f32->bits"), vec![sym("bits->f32"), vec![sym("f32->bits"), sym("f32c")]]]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("+"),
                        vec![sym("f64->i64"), sym("d2")],
                        sym("b64"),
                        vec![sym("zext"), sym("i64"), sym("b32")],
                        vec![sym("if"), sym("ok"), 1, 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "f_bits",
            vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("popcnt"), sym("x")]],
                    vec![sym("l"), sym("i64"), vec![sym("clz"), sym("x")]],
                    vec![sym("tz"), sym("i64"), vec![sym("ctz"), sym("x")]],
                    vec![sym("sw"), sym("i32"), vec![sym("bswap32"), vec![sym("trunc"), sym("i32"), sym("x")]]],
                    vec![sym("r1"), sym("i64"), vec![sym("rotr32"), sym("x"), 7]],
                    vec![sym("r2"), sym("i32"), vec![sym("rotr32"), sym("sw"), 5]],
                    vec![sym("mh"), sym("i64"), vec![sym("mulh"), sym("x"), sym("y")]],
                    vec![sym("umh"), sym("i64"), vec![sym("umulh"), sym("x"), sym("y")]],
                    vec![sym("cy"), sym("i64"), vec![sym("cycles")]]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("+"),
                        sym("p"),
                        sym("l"),
                        sym("tz"),
                        vec![sym("zext"), sym("i64"), sym("sw")],
                        sym("r1"),
                        vec![sym("zext"), sym("i64"), sym("r2")],
                        sym("mh"),
                        sym("umh"),
                        sym("cy")
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "f_atomics",
            vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("let"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("alloca"), 64]],
                    vec![sym("acc"), sym("i64"), 0],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![sym("store-rel"), sym("i64"), sym("p"), 0, 10],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("la"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("p"), 0]],
                        vec![sym("lv"), sym("i64"), vec![sym("load-vol"), sym("i64"), sym("p"), 0]],
                        vec![sym("xa"), sym("i64"), vec![sym("xadd"), sym("i64"), sym("p"), 0, 5]],
                        vec![sym("xx"), sym("i64"), vec![sym("xchg"), sym("i64"), sym("p"), 0, 20]]
                    ],
                    vec![sym("fence")],
                    vec![sym("spin-hint")],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), 2],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("s"), sym("i64")], vec![sym("ov1"), sym("b1")]],
                            vec![sym("add-ovf"), sym("x"), sym("y")],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("d"), sym("i64")], vec![sym("ov2"), sym("b1")]],
                                vec![sym("sub-ovf"), sym("s"), sym("y")],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("m"), sym("i64")], vec![sym("ov3"), sym("b1")]],
                                    vec![sym("mul-ovf"), sym("d"), sym("y")],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                        vec![sym("cas"), sym("i64"), sym("p"), 0, 20, 30],
                                        vec![
                                            sym("set!"),
                                            sym("acc"),
                                            vec![
                                                sym("+"),
                                                sym("acc"),
                                                sym("m"),
                                                sym("old"),
                                                vec![sym("if"), vec![sym("and"), sym("ov1"), sym("ov2"), sym("ov3"), sym("ok")], 1, 0]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("+"), sym("acc"), sym("la"), sym("lv"), sym("xa"), sym("xx")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "f_clo",
            vec![vec![sym("c"), sym("val")], vec![sym("a"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("self"), sym("val"), vec![sym("clo-self")]],
                    vec![sym("r"), sym("val"), vec![sym("call-clo"), sym("c"), sym("self"), sym("a")]]
                ],
                vec![sym("tailcall-clo"), sym("c"), sym("r")]
            ]
        ]
    ];
    let m4b_data = vec![head(m4b_forms_a)];
    let m4b_r1 = tail(m4b_forms_a);
    let m4b_r2 = vec![
        vec![
            sym("routine"),
            "f_arch",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("ret"), vec![sym("arch-id")]]
        ],
        vec![sym("routine"), "f_merged_new", None, sym("->"), vec![sym("i64")], vec![sym("ret"), 77]]
    ];
    let m4b_x64 = xa_air_rt_lower_mod_groups("m4b_test", "x86-64", m4b_data, vec![m4b_r1, m4b_r2]);
    let m4b_a64 = xa_air_rt_lower_mod_groups("m4b_test", "aarch64", m4b_data, vec![m4b_r1, m4b_r2]);
    let vm4b_x64 = xa_air_verify_mod_opts(m4b_x64, true);
    let vm4b_a64 = xa_air_verify_mod_opts(m4b_a64, true);
    let e8 = if al_truthy(&(head(vm4b_x64))) {
        e7
    } else {
        cons(concat("m4b x64 verify failed: ", (nth(1, vm4b_x64)).to_string()), e7)
    };
    let e9 = if al_truthy(&(head(vm4b_a64))) {
        e8
    } else {
        cons(concat("m4b a64 verify failed: ", (nth(1, vm4b_a64)).to_string()), e8)
    };
    let arch_x64 = xa_air_rt_find_fn(xa_air_mod_funcs(m4b_x64), "f_arch");
    let arch_a64 = xa_air_rt_find_fn(xa_air_mod_funcs(m4b_a64), "f_arch");
    let new_x64 = xa_air_rt_find_fn(xa_air_mod_funcs(m4b_x64), "f_merged_new");
    let e10 = if ((xa_list_len(xa_air_mod_funcs(m4b_x64)) == 7) &&
            (!arch_x64.is_none()) &&
            (!arch_a64.is_none()) &&
            (!new_x64.is_none()) &&
            (xa_air_rt_fn_ret_op(arch_x64) == vec![sym("imm-i"), 0]) &&
            (xa_air_rt_fn_ret_op(arch_a64) == vec![sym("imm-i"), 1]) &&
            (xa_air_rt_fn_ret_op(new_x64) == vec![sym("imm-i"), 77])) {
        e9
    } else {
        cons("m4b merge/arch-id check failed", e9)
    };
    let bad_sel_mod = xa_air_rt_lower_mod("t_bad_sel", vec![
        vec![
            sym("routine"),
            "f_bad_sel",
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("ret"), vec![sym("select"), sym("x"), 1, 0]]
        ]
    ], "x86-64");
    let vbad_sel = xa_air_verify_mod_opts(bad_sel_mod, true);
    let e11 = if head(vbad_sel).is_none() {
        e10
    } else {
        cons("non-b1 (select x 1 0) unexpectedly passed verification", e10)
    };
    let merged = xa_air_rt_merge_routine_groups(vec![
        None,
        vec![
            vec![sym("routine"), "b", 1],
            vec![sym("routine"), sym("a"), 2],
            "b",
            None,
            vec![sym("routine"), "b", 3]
        ],
        vec![
            vec![sym("routine"), "c", 4],
            vec![sym("routine"), sym("b"), 5],
            vec![sym("extra"), sym("form")],
            vec![sym("routine"), "c", 6]
        ]
    ], None);
    let e12 = if (merged == vec![
            vec![sym("routine"), sym("b"), 5],
            vec![sym("routine"), sym("a"), 2],
            "b",
            None,
            vec![sym("routine"), "c", 6],
            vec![sym("extra"), sym("form")]
        ]) {
        e11
    } else {
        cons("indexed runtime merge changed declaration order or override semantics", e11)
    };
    let e13 = if (al_truthy(&(xa_air_rt_selftest_arch_td_p("aarch64-apple-darwin", 1))) &&
            al_truthy(&(xa_air_rt_selftest_arch_td_p("aarch64-apple-ios", 1))) &&
            al_truthy(&(xa_air_rt_selftest_arch_td_p("aarch64-linux-android", 1))) &&
            al_truthy(&(xa_air_rt_selftest_arch_td_p("aarch64-linux", 1))) &&
            al_truthy(&(xa_air_rt_selftest_arch_td_p("x86-64-linux-android", 0))) &&
            al_truthy(&(xa_air_rt_selftest_arch_td_p("x86-64-linux", 0)))) {
        e12
    } else {
        cons("(arch-id) ignored the ISA of a target descriptor", e12)
    };
    if e13.is_none() {
        vec![true, "xa-air-rt-selftest", xa_list_len(xa_air_mod_funcs(m_x64))]
    } else {
        vec![None, "xa-air-rt-selftest", reverse(e13)]
    }
}

/// Index each named routine once: keep its first position and last definition, and retain unnamed forms in place.
pub fn xa_air_rt_index_routine_groups(groups: Val, forms: Val, by_name: Val, order: Val) -> Val {
    if (!forms.is_none()) {
        let f = head(forms);
        let nm = xa_air_rt_routine_name(f);
        if stringp(nm) {
            let order1 = (if by_name.contains_key(nm) { order } else { cons(nm, order) });
            xa_air_rt_index_routine_groups(groups, tail(forms), map_put(by_name, nm, f), order1)
        } else {
            xa_air_rt_index_routine_groups(groups, tail(forms), by_name, cons(cons(None, f), order))
        }
    } else if groups.is_none() {
        cons(by_name, order)
    } else {
        xa_air_rt_index_routine_groups(tail(groups), head(groups), by_name, order)
    }
}

/// Resolve names in declaration order without rescanning earlier waves; boxed unnamed forms bypass lookup.
pub fn xa_air_rt_emit_routine_groups(order: Val, by_name: Val, acc: Val) -> Val {
    if order.is_none() {
        acc
    } else {
        let item = head(order);
        let form = (if stringp(item) { by_name.get(item) } else { tail(item) });
        xa_air_rt_emit_routine_groups(tail(order), by_name, cons(form, acc))
    }
}

/// Merge raw runtime waves from an empty base in one index pass and one emission pass.
pub fn xa_air_rt_merge_routine_groups_indexed(groups: Val) -> Val {
    let indexed = xa_air_rt_index_routine_groups(groups, None, HashMap::new(), None);
    xa_air_rt_emit_routine_groups(tail(indexed), head(indexed), None)
}

/// Pre-shake raw merged runtime routines for backends that need all portable data records.
pub fn xa_air_rt_shaken_raw_from_refs(target: Val, u_refs: Val, extra_roots: Val) -> Val {
    xa_air_rt_shaken_raw_from_refs_opts(target, u_refs, extra_roots, None, None)
}

/// Compute raw runtime reachability, also recording references to non-routine labels for static-data liveness.
pub fn xa_air_rt_raw_worklist_indexed(wl: Val, visited: Val, alias_m: Val, body_m: Val, target: Val, bclo_tbl: Val, index: Val) -> Val {
    if wl.is_none() {
        visited
    } else {
        let sym_2 = head(wl);
        let rest = tail(wl);
        let canon = (if stringp(sym_2) { xa_sb_get_val(sym_2, alias_m) } else { None });
        let key = (if canon.is_none() { sym_2 } else { canon });
        if ((!stringp(key)) || al_truthy(&(xa_sb_has_p(key, visited)))) {
            xa_air_rt_raw_worklist_indexed(rest, visited, alias_m, body_m, target, bclo_tbl, index)
        } else {
            let visited1 = xa_sb_put(key, true, visited);
            let deps = (if canon.is_none() { None } else { xa_air_m4b_tmpl_deps(index, canon, rest) });
            let next = (if canon.is_none() { {
                let clo = if ((key.len() >= 7) &&
                        ((&key[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_clo_")) {
                    xa_sb_get_val(key, bclo_tbl)
                } else {
                    None
                };
                if clo.is_none() {
                    rest
                } else {
                    cons(head(clo), rest)
                }
            } } else { (if al_truthy(&(deps)) { tail(deps) } else { xa_air_rt_raw_scan_body(xa_sb_get_val(canon, body_m), target, bclo_tbl, rest) }) });
            xa_air_rt_raw_worklist_indexed(next, visited1, alias_m, body_m, target, bclo_tbl, index)
        }
    }
}

/// Filter portable data by label; only data referenced by a kept routine needs eager interning in a static ELF.
pub fn xa_air_rt_raw_live_data(data: Val, visited: Val, acc: Val) -> Val {
    if data.is_none() {
        reverse(acc)
    } else {
        let item = head(data);
        xa_air_rt_raw_live_data(tail(data), visited, (if al_truthy(&(xa_sb_has_p(head(item), visited))) { cons(item, acc) } else { acc }))
    }
}

/// Parse only the portable data a static ELF interns eagerly, straight from the flattened data forms: PAL-only labels
/// (pal-m) and labels the reachability walk never recorded are dropped before parsing, keeping the merged order.
/// Keep live data forms in `visited` while skipping unconditionally dropped PAL labels (`pal-m`) and
/// gating `rt_d_ffi_*` diagnostic strings on `rt_ffi_trap_msg` reachability (matching `xa-air-rt-drop-pal-data`).
pub fn xa_air_rt_live_data_forms(forms: Val, pal_m: Val, visited: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        let lbl = (if (pairp(f) && pairp(tail(f))) { head(tail(f)) } else { None });
        if (stringp(lbl) &&
            (al_truthy(&(xa_sb_has_p(lbl, pal_m))) ||
                (!(al_truthy(&(xa_sb_has_p(lbl, visited))))) ||
                (al_truthy(&(xa_air_rt_pal_ffi_str_p(lbl))) &&
                    (!(al_truthy(&(xa_sb_has_p("rt_ffi_trap_msg", visited)))))))) {
            xa_air_rt_live_data_forms(tail(forms), pal_m, visited, acc)
        } else {
            let dr = xa_air_parse_data(f);
            if al_truthy(&(xa_air_err_p(dr))) {
                panic!("{}", tail(dr));
            } else if (al_truthy(&(xa_sb_has_p(head(tail(dr)), visited))) &&
                ((!al_truthy(&(xa_air_rt_pal_ffi_str_p(head(tail(dr)))))) ||
                    al_truthy(&(xa_sb_has_p("rt_ffi_trap_msg", visited))))) {
                xa_air_rt_live_data_forms(tail(forms), pal_m, visited, cons(tail(dr), acc))
            } else {
                xa_air_rt_live_data_forms(tail(forms), pal_m, visited, acc)
            }
        }
    }
}

/// The program-independent half of `xa-air-rt-live-data-forms` (a fused wave computes it on a worker): every portable
/// data form but the PAL-only ones (pal-m), parsed, each paired with the builtin-closure labels a scan of the record
/// finds, in scan order. Returns ((label kind payload) . closures) pairs in merged order.
pub fn xa_air_rt_static_data_items(forms: Val, pal_m: Val, tbl: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        let lbl = (if (pairp(f) && pairp(tail(f))) { head(tail(f)) } else { None });
        if (stringp(lbl) && al_truthy(&(xa_sb_has_p(lbl, pal_m)))) {
            xa_air_rt_static_data_items(tail(forms), pal_m, tbl, acc)
        } else {
            let dr = xa_air_parse_data(f);
            if al_truthy(&(xa_air_err_p(dr))) {
                panic!("{}", tail(dr));
            } else {
                xa_air_rt_static_data_items(tail(forms), pal_m, tbl, cons(
                    cons(tail(dr), reverse(tail(xa_air_rt_scan_sexp_bclos(vec![tail(dr)], tbl, HashMap::new(), None)))),
                    acc
                ))
            }
        }
    }
}

/// Keep the `xa-air-rt-static-data-items` records whose label the reachability walk recorded (gating `rt_d_ffi_*`
/// strings on `rt_ffi_trap_msg` reachability), in order. Returns (records . per-record-closure-lists).
pub fn xa_air_rt_live_data_items(items: Val, visited: Val, acc: Val, bacc: Val) -> Val {
    if items.is_none() {
        cons(reverse(acc), reverse(bacc))
    } else {
        let it = head(items);
        let lbl = head(head(it));
        if (al_truthy(&(xa_sb_has_p(lbl, visited))) &&
            ((!al_truthy(&(xa_air_rt_pal_ffi_str_p(lbl)))) ||
                al_truthy(&(xa_sb_has_p("rt_ffi_trap_msg", visited))))) {
            xa_air_rt_live_data_items(tail(items), visited, cons(head(it), acc), cons(tail(it), bacc))
        } else {
            xa_air_rt_live_data_items(tail(items), visited, acc, bacc)
        }
    }
}

/// `xa-air-rt-bclo-refs-from-fn-lists` without a module, for data records whose closures were scanned per record
/// (`data-lists`, in record order): the same first-occurrence merge without walking the payloads again.
pub fn xa_air_rt_bclo_refs_from_lists(fn_lists: Val, data_lists: Val) -> Val {
    let r0 = xa_air_rt_merge_fn_bclo_lists(fn_lists, HashMap::new(), None);
    let r1 = xa_air_rt_merge_fn_bclo_lists(data_lists, head(r0), tail(r0));
    reverse(tail(r1))
}

/// Map routine names (a template-selected runtime carries names) back to their merged raw forms; forms pass through.
pub fn xa_air_rt_named_forms(rforms: Val) -> Val {
    if (rforms.is_none() || (!stringp(head(rforms)))) {
        rforms
    } else {
        xa_air_rt_names_to_forms(rforms, xa_air_rt_index_forms_by_name(xa_air_rt_full_merged_forms(), HashMap::new()), None)
    }
}

/// Index the merged raw routine forms by routine name.
pub fn xa_air_rt_index_forms_by_name(forms: Val, m: Val) -> Val {
    if forms.is_none() {
        m
    } else {
        let nm = xa_air_rt_routine_name(head(forms));
        xa_air_rt_index_forms_by_name(tail(forms), (if stringp(nm) { xa_sb_put(nm, head(forms), m) } else { m }))
    }
}

/// Look every name up in the form index, raising on a name that is not a runtime routine.
pub fn xa_air_rt_names_to_forms(names: Val, m: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let f = xa_sb_get_val(head(names), m);
        if f.is_none() {
            panic!("{}", concat("xa-air-rt: unknown runtime routine ", head(names)));
        } else {
            xa_air_rt_names_to_forms(tail(names), m, cons(f, acc))
        }
    }
}

