// [Alien pure view (rust) | 929 fns, 0 structs | 0 effectful]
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// List of SSA variable names, diagnostic messages, or reserved identifier strings.
pub type XaAirLStrList = Vec<String>;

/// List of generated or parameter symbol names in AST lowering.
pub type XaAirLSymList = Vec<Symbol>;

/// Pair of AIR-H opcode strings for compound accessor expansions (`cadr`/`cddr`/etc.).
pub type XaAirLStrPair = (String, String);

/// String-to-string lookup map used by lowering environments and kind maps.
pub type XaAirLStrMap = HashMap<String, String>;

/// String membership set used by Tarjan SCC and f64 box-elision analyses.
pub type XaAirLStrSet = HashMap<String, bool>;

/// Function-name to effect-bitmask map used by interprocedural effect summarization.
pub type XaAirLEffMap = HashMap<String, i64>;

/// Check whether an integer fits in the signed 61-bit tagged fixnum range ([-2^60, 2^60-1]).
pub fn xa_air_l_fixnum_fits(n: Val) -> bool {
    ((n >= -1152921504606846976) && (n <= 1152921504606846975))
}

/// Test whether a value is a symbol whose print name equals the target string.
pub fn xa_air_l_sym_eq(s: Val, target: String) -> bool {
    (symbolp(s) && (symbol_to_string(s) == target))
}

/// Extract the leading symbol name of a list form as a string, or nil for non-symbol heads.
pub fn xa_air_l_head_name(expr: Val) -> Val {
    if (pairp(expr) && symbolp(head(expr))) {
        symbol_to_string(head(expr))
    } else {
        None
    }
}

/// Concatenate verifier error entries into a single `; `-delimited diagnostic string.
pub fn xa_air_l_join_errs(errs: Val, acc: String) -> String {
    if errs.is_none() {
        acc
    } else if pairp(errs) {
        let hd = head(errs);
        let s = (if stringp(hd) { hd } else { hd.to_string() });
        let nxt = (if (acc == "") { s } else { xa_cat3(acc, "; ", s) });
        xa_air_l_join_errs(tail(errs), nxt)
    } else {
        let s = (if stringp(errs) { errs } else { errs.to_string() });
        if (acc == "") {
            s
        } else {
            xa_cat3(acc, "; ", s)
        }
    }
}

/// Build an AIR return-type list containing the requested count of `val` entries.
pub fn xa_air_l_n_vals(n: i64, acc: XaAirLStrList) -> XaAirLStrList {
    if (n <= 0) {
        acc
    } else {
        xa_air_l_n_vals(al_wrap((n - 1)), cons("val", acc))
    }
}

/// Take the first N elements of a list, padding missing tail slots with nil.
pub fn xa_air_l_take_n(xs: Vec<Val>, n: i64, acc: Vec<Val>) -> Vec<Val> {
    if (n <= 0) {
        reverse(acc)
    } else if xs.is_none() {
        xa_air_l_take_n(None, al_wrap((n - 1)), cons(None, acc))
    } else {
        xa_air_l_take_n(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))
    }
}

/// Wrap SSA variable names into `(var <name>)` AIR instruction operands.
pub fn xa_air_l_map_vars(vnames: XaAirLStrList, acc: Vec<Val>) -> Vec<Val> {
    if vnames.is_none() {
        reverse(acc)
    } else {
        xa_air_l_map_vars(tail(vnames), cons(vec![sym("var"), head(vnames)], acc))
    }
}

/// Recognize `!`-prefixed capability or annotation symbols (length > 1, leading `!`).
pub fn xa_air_l_bang_sym_p(x: Val) -> bool {
    if symbolp(x) {
        {
            let s = symbol_to_string(x);
            ((s.len() > 1) && (al_at(s, 0) == 33))
        }
    } else {
        None
    }
}

/// Check that a syntactic keyword is not shadowed by a lexical binding or user function.
pub fn xa_air_l_kw_free_p(nm: String, env: Val, fn_sigs: Val) -> bool {
    ((xa_sb_has_p(nm, env)).is_none() && (xa_sb_has_p(nm, fn_sigs)).is_none())
}

/// State vector: 5-slot hot (vec vid insts-rev blk-hdr fblks cold) + 25-slot cold
/// Hot slots:
///  0: next-vid          1: cur-binsts-rev    2: blk-hdr (nil or (vec bname bparams battrs))
///  3: finished-blks-rev 4: cold (25 slots)
/// Cold slots:
///  0: cur-fn            1: cur-arity         2: cur-ret-count     3: fn-sigs
///  4: data-tbl          5: data-rev          6: next-data-id      7: next-bid
///  8: used-names        9: loop-hdr-p       10: arena-depth      11: catch-stack
///  12: req-caps         13: fn-caps          14: ret-guards       15: (self-target . pguards)
///  16: pure-clo-p       17: is-main-p        18: next-lam-id      19: lifted-fns-rev
///  20: setq-names       21: mut-keys         22: mut-vals         23: next-mut-id
///  24: root-fn
pub fn xa_air_l_mk_st(fn_sigs: Val, data_tbl: Val, data_rev: Val, next_data_id: Val) -> Val {
    vec![
        0,
        None,
        None,
        None,
        vec![
            None,
            0,
            1,
            fn_sigs,
            data_tbl,
            data_rev,
            next_data_id,
            0,
            HashMap::new(),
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
}

/// Read the name of the function currently being lowered from cold state.
pub fn xa_air_l_st_fn(st: Val) -> Val {
    st[4][0]
}

/// Read the parameter count of the function currently being lowered.
pub fn xa_air_l_st_arity(st: Val) -> Val {
    st[4][1]
}

/// Read the declared or inferred return arity of the current function (negative means callee-forwarded).
pub fn xa_air_l_st_retcnt(st: Val) -> Val {
    st[4][2]
}

/// Read the module function signature map (`name -> (arity retcnt caps ret-guards)`).
pub fn xa_air_l_st_fnsigs(st: Val) -> Val {
    st[4][3]
}

/// Read the deduplication map from interned constant keys to module data labels.
pub fn xa_air_l_st_datatbl(st: Val) -> Val {
    st[4][4]
}

/// Read the reversed list of interned module data entries emitted so far.
pub fn xa_air_l_st_datarev(st: Val) -> Val {
    st[4][5]
}

/// Read the next sequential counter for interned module data labels.
pub fn xa_air_l_st_dataid(st: Val) -> Val {
    st[4][6]
}

/// Read the next SSA value counter used to mint fresh virtual register names.
pub fn xa_air_l_st_vid(st: Val) -> Val {
    st[0]
}

/// Read the next basic-block counter used to mint fresh block labels.
pub fn xa_air_l_st_bid(st: Val) -> Val {
    st[4][7]
}

/// Read the set of reserved SSA names (such as parameters) that fresh value IDs must avoid.
pub fn xa_air_l_st_used(st: Val) -> Val {
    st[4][8]
}

/// Read the label of the currently open basic block, or nil when no block is open.
pub fn xa_air_l_st_bname(st: Val) -> Val {
    let h = st[2];
    if h.is_none() {
        None
    } else {
        h[0]
    }
}

/// Read the SSA block-parameter list of the currently open basic block.
pub fn xa_air_l_st_bparams(st: Val) -> Val {
    let h = st[2];
    if h.is_none() {
        None
    } else {
        h[1]
    }
}

/// Read the reversed instruction list accumulated in the currently open basic block.
pub fn xa_air_l_st_binsts(st: Val) -> Val {
    st[1]
}

/// Read the attribute list (e.g. `cold`, `handler`) of the currently open basic block.
pub fn xa_air_l_st_battrs(st: Val) -> Val {
    let h = st[2];
    if h.is_none() {
        None
    } else {
        h[2]
    }
}

/// Read the reversed list of finalized raw basic blocks for the current function.
pub fn xa_air_l_st_fblks(st: Val) -> Val {
    st[3]
}

/// Read whether a self-tail-call back-edge was emitted, requiring a `loop-header` block attribute.
pub fn xa_air_l_st_loophdr(st: Val) -> Val {
    st[4][9]
}

/// Read the current lexical nesting depth of enclosing `with-arena` regions.
pub fn xa_air_l_st_adepth(st: Val) -> Val {
    st[4][10]
}

/// Read the stack of lexically enclosing `catch-return` frames for local early-return lowering.
pub fn xa_air_l_st_cstack(st: Val) -> Val {
    st[4][11]
}

/// Read the bitmask of capabilities dynamically required by instructions lowered in the current function.
pub fn xa_air_l_st_rcaps(st: Val) -> Val {
    st[4][12]
}

/// Read the declared capability bitmask of the function currently being lowered.
pub fn xa_air_l_st_fncaps(st: Val) -> Val {
    st[4][13]
}

/// Read the per-slot return type guard kinds enforced before returning from the current function.
pub fn xa_air_l_st_retguards(st: Val) -> Val {
    st[4][14]
}

/// Read the target block label for self-tail-call jumps (`entry` or `body_0` after parameter guards).
pub fn xa_air_l_st_selftgt(st: Val) -> Val {
    head(st[4][15])
}

/// Read the per-parameter scalar guard kinds re-enforced on self-tail-call back-edges, or nil when none exist.
pub fn xa_air_l_st_pguards(st: Val) -> Val {
    tail(st[4][15])
}

/// Read whether closures in this module are statically verified pure (omitting `dyn` caps on calls).
pub fn xa_air_l_st_pureclop(st: Val) -> Val {
    st[4][16]
}

/// Read whether the function currently being lowered is the synthetic top-level entry function.
pub fn xa_air_l_st_ismainp(st: Val) -> Val {
    st[4][17]
}

/// Read the next sequential counter for naming lifted `lambda` functions.
pub fn xa_air_l_st_lamid(st: Val) -> Val {
    st[4][18]
}

/// Read the reversed list of lifted `lambda` AIR functions accumulated across the module.
pub fn xa_air_l_st_lifted(st: Val) -> Val {
    st[4][19]
}

/// Read the set of variable names assigned via `__xa_setq` anywhere in the current function.
pub fn xa_air_l_st_setqnames(st: Val) -> Val {
    st[4][20]
}

/// Read the ordered list of active mutable-variable keys threaded as implicit SSA block parameters.
pub fn xa_air_l_st_mutkeys(st: Val) -> Val {
    st[4][21]
}

/// Read the map from active mutable-variable keys to their current SSA value names.
pub fn xa_air_l_st_mutvals(st: Val) -> Val {
    st[4][22]
}

/// Read the next disambiguating ID counter for unique mutable-variable keys (`name@id`).
pub fn xa_air_l_st_mutid(st: Val) -> Val {
    st[4][23]
}

/// Read the enclosing top-level function name used to namespace lifted lambda symbols.
pub fn xa_air_l_st_rootfn(st: Val) -> Val {
    st[4][24]
}

/// Read the current function's FBIP linear-ownership SSA variable maps `(rlin mlin vlin)`, or nil.
pub fn xa_air_l_st_fbip(st: Val) -> Val {
    st[4][25]
}

/// Rebuild the hot 5-slot lowering state vector with a replacement cold state vector.
pub fn xa_air_l_st_with_cold(st: Val, ncold: Val) -> Val {
    vec![st[0], st[1], st[2], st[3], ncold]
}

/// Reset per-function lowering state (blocks, counters, caps, mutables) while preserving module-wide data
/// and lifted lambdas.
pub fn xa_air_l_st_reset_fn(st: Val, fname: Val, arity: Val, retcnt: Val, used: Val, fn_caps: Val, ret_guards: Val, self_tgt: Val, pguards: Val) -> Val {
    let c = st[4];
    vec![
        0,
        None,
        None,
        None,
        vec![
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
            HashMap::new(),
            0,
            c[24],
            None
        ]
    ]
}

/// Replace the currently open basic block header and instruction list in the lowering state.
pub fn xa_air_l_st_set_blk(st: Val, bname: Val, bparams: Val, binsts: Val, battrs: Val) -> Val {
    let hdr = if (bname.is_none() && bparams.is_none() && battrs.is_none()) {
        None
    } else {
        vec![bname, bparams, battrs]
    };
    vec![st[0], binsts, hdr, st[3], st[4]]
}

/// Prepend a closed raw block to the function's finished block list and clear the open block.
pub fn xa_air_l_st_add_fblk(st: Val, fblk: Val) -> Val {
    vec![st[0], None, None, cons(fblk, st[3]), st[4]]
}

/// Update both the next SSA value counter and the reserved-names map.
pub fn xa_air_l_st_set_vid(st: Val, vid: Val, used: Val) -> Val {
    let c = st[4];
    vec![
        vid,
        st[1],
        st[2],
        st[3],
        vec![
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
}

/// Advance the hot SSA value counter without reallocating the cold state vector.
pub fn xa_air_l_st_set_vid_only(st: Val, vid: Val) -> Val {
    vec![vid, st[1], st[2], st[3], st[4]]
}

/// Atomically advance the SSA value counter and prepend an emitted instruction to the open block.
pub fn xa_air_l_st_set_vid_inst(st: Val, vid: Val, ins: Val) -> Val {
    vec![vid, cons(ins, st[1]), st[2], st[3], st[4]]
}

/// Prepend an instruction onto the currently open basic block's reversed instruction list.
pub fn xa_air_l_st_push_inst(st: Val, ins: Val) -> Val {
    vec![st[0], cons(ins, st[1]), st[2], st[3], st[4]]
}

/// Update the next basic-block ID counter in the cold lowering state.
pub fn xa_air_l_st_set_bid(st: Val, bid: Val) -> Val {
    let c = st[4];
    xa_air_l_st_with_cold(st, vec_set(c, 7, bid))
}

/// Update the module interned-data lookup table, reversed entry list, and next data ID counter.
pub fn xa_air_l_st_set_data(st: Val, data_tbl: Val, data_rev: Val, data_id: Val) -> Val {
    let c = st[4];
    xa_air_l_st_with_cold(st, vec![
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
}

/// Mark the current function as having a self-tail-call back-edge so its target block gets `loop-header`.
pub fn xa_air_l_st_set_loophdr(st: Val) -> Val {
    let c = st[4];
    xa_air_l_st_with_cold(st, vec_set(c, 9, true))
}

/// Update the active `with-arena` nesting depth in the lowering state.
pub fn xa_air_l_st_set_adepth(st: Val, ad: Val) -> Val {
    let c = st[4];
    xa_air_l_st_with_cold(st, vec_set(c, 10, ad))
}

/// Replace the active lexical `catch-return` handler stack in the lowering state.
pub fn xa_air_l_st_set_cstack(st: Val, cs: Val) -> Val {
    let c = st[4];
    xa_air_l_st_with_cold(st, vec_set(c, 11, cs))
}

/// Bitwise-OR a required capability bitmask into the current function's observed capability set.
pub fn xa_air_l_st_add_cap(st: Val, cap_bit: Val) -> Val {
    let c = st[4];
    if ((c[12] & cap_bit) == cap_bit) {
        st
    } else {
        xa_air_l_st_with_cold(st, vec_set(c, 12, (c[12] | cap_bit)))
    }
}

/// Configure per-function lowering options: immutable module-wide pure-closure mode, entry-function flag, `setq` set,
/// and root function name.
pub fn xa_air_l_st_set_opts(st: Val, pure_clo_p: Val, is_main_p: Val, setq_names: Val, root_fn: Val) -> Val {
    let c = st[4];
    xa_air_l_st_with_cold(st, vec![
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
}

/// Set the current function's FBIP linear-ownership SSA variable maps `(rlin mlin vlin)`.
pub fn xa_air_l_st_set_fbip(st: Val, fbip_vars: Val) -> Val {
    let c = st[4];
    xa_air_l_st_with_cold(st, vec_set(c, 25, fbip_vars))
}

/// Update the SSA mutable-variable threading state (key order, key-to-SSA map, and key counter).
pub fn xa_air_l_st_set_mut(st: Val, mut_keys: Val, mut_vals: Val, mut_id: Val) -> Val {
    let c = st[4];
    xa_air_l_st_with_cold(st, vec![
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
}

/// Update module-wide function signatures, lambda counter, and lifted lambda list.
pub fn xa_air_l_st_set_lam(st: Val, fn_sigs: Val, lam_id: Val, lifted_fns: Val) -> Val {
    let c = st[4];
    xa_air_l_st_with_cold(st, vec![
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
}

/// Construct a fresh per-function lowering state for a lifted `lambda` while sharing module data and
/// lambda counters.
pub fn xa_air_l_st_mk_lam(st: Val, lam_name: Val, arity: Val, retcnt: Val, fn_sigs0: Val, rguards: Val, self_tgt: Val, pguards: Val, nlam_id: Val, sq: Val, root0: Val, used0: Val) -> Val {
    let c = st[4];
    vec![
        0,
        None,
        None,
        None,
        vec![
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
            HashMap::new(),
            0,
            root0,
            None
        ]
    ]
}

/// Restore the enclosing function's lowering state after compiling a lambda, merging back data,
/// signatures, and lifted lambdas.
pub fn xa_air_l_st_restore_lam(st: Val, st_end: Val, fn_sigs1: Val, nlifted: Val) -> Val {
    let c = st[4];
    xa_air_l_st_with_cold(st, vec![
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
}

/// Scan forward from the value counter until finding a prefixed SSA name absent from the reserved set.
pub fn xa_air_l_fresh_val_loop(pfx: Val, vid: Val, used: Val) -> Val {
    let cand = concat(pfx, number_to_string(vid));
    if used.contains_key(cand).is_none() {
        cons(cand, al_wrap((vid + 1)))
    } else {
        xa_air_l_fresh_val_loop(pfx, al_wrap((vid + 1)), used)
    }
}

/// Allocate a single fresh SSA variable name and advance the lowering state's value counter.
pub fn xa_air_l_fresh_val(pfx: Val, st: Val) -> Val {
    let r = xa_air_l_fresh_val_loop(pfx, xa_air_l_st_vid(st), xa_air_l_st_used(st));
    cons(head(r), xa_air_l_st_set_vid_only(st, tail(r)))
}

/// Allocate a sequence of fresh SSA variable names for multi-value destinations or block parameters.
pub fn xa_air_l_fresh_vals_loop(pfx: Val, n: Val, st: Val, acc: Val) -> Val {
    if (n <= 0) {
        cons(reverse(acc), st)
    } else {
        let vr = xa_air_l_fresh_val(pfx, st);
        xa_air_l_fresh_vals_loop(pfx, al_wrap((n - 1)), tail(vr), cons(head(vr), acc))
    }
}

/// Allocate a fresh basic-block label and advance the lowering state's block counter.
pub fn xa_air_l_fresh_blk(pfx: Val, st: Val) -> Val {
    let bid = xa_air_l_st_bid(st);
    let nm = concat(pfx, number_to_string(bid));
    let st1 = xa_air_l_st_set_bid(st, al_wrap((bid + 1)));
    cons(nm, st1)
}

/// Deduplicate a constant payload into module data, returning an existing label on hit or allocating a new entry.
pub fn xa_air_l_intern_data(pfx: Val, kind: Val, key: Val, payload: Val, st: Val) -> Val {
    let tbl = xa_air_l_st_datatbl(st);
    let lbl0 = tbl.get(key);
    if (!lbl0.is_none()) {
        cons(lbl0, st)
    } else {
        let did = xa_air_l_st_dataid(st);
        let lbl = concat(pfx, number_to_string(did));
        let ntbl = map_put(tbl, key, lbl);
        let ndata = cons(vec![lbl, kind, payload], xa_air_l_st_datarev(st));
        let st1 = xa_air_l_st_set_data(st, ntbl, ndata, al_wrap((did + 1)));
        cons(lbl, st1)
    }
}

/// Push vector elements `i..n-1` onto the bounded-size traversal stack `stk` tail-recursively.
pub fn xa_air_l_small_vec_push(v: Val, i: Val, n: Val, stk: Val) -> Val {
    if (i >= n) {
        stk
    } else {
        xa_air_l_small_vec_push(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), stk))
    }
}

/// Tail-recursively check whether an S-expression datum (pairs and vectors) contains at most `rem` nodes.
pub fn xa_air_l_small_sexp_p(cur: Val, stk: Val, rem: Val) -> Val {
    if (rem <= 0) {
        None
    } else if pairp(cur) {
        xa_air_l_small_sexp_p(head(cur), cons(tail(cur), stk), al_wrap((rem - 1)))
    } else if vecp(cur) {
        let n = cur.len();
        if (n >= rem) {
            None
        } else if (n == 0) {
            if stk.is_none() {
                true
            } else {
                xa_air_l_small_sexp_p(head(stk), tail(stk), al_wrap((rem - 1)))
            }
        } else {
            xa_air_l_small_sexp_p(cur[0], xa_air_l_small_vec_push(cur, 1, n, stk), al_wrap((rem - 1)))
        }
    } else if stk.is_none() {
        true
    } else {
        xa_air_l_small_sexp_p(head(stk), tail(stk), al_wrap((rem - 1)))
    }
}

/// Encode a capability bitmask into AIR `cap` or `caps` instruction attributes (collapsing mask 6 to `fs`).
pub fn xa_air_l_caps_attrs(mask: Val) -> Val {
    if (mask == 0) {
        None
    } else if (mask == 6) {
        vec![vec!["cap", "fs"]]
    } else {
        let names = xa_air_cap_names(mask);
        if (pairp(names) && tail(names).is_none()) {
            vec![vec!["cap", head(names)]]
        } else {
            vec![vec!["caps", mask]]
        }
    }
}

/// Open a new basic block with empty instructions, explicit parameters, and attributes.
pub fn xa_air_l_open_blk(bname: Val, bparams: Val, battrs: Val, st: Val) -> Val {
    xa_air_l_st_set_blk(st, bname, bparams, None, battrs)
}

/// Append a constructed AIR instruction to the currently open basic block.
pub fn xa_air_l_emit_inst(ins: Val, st: Val) -> Val {
    xa_air_l_st_push_inst(st, ins)
}

/// Finalize the open basic block with a terminator, reversing its instructions into program order.
pub fn xa_air_l_close_blk(term: Val, st: Val) -> Val {
    let fblk = vec![
        xa_air_l_st_bname(st),
        xa_air_l_st_bparams(st),
        reverse(xa_air_l_st_binsts(st)),
        term,
        xa_air_l_st_battrs(st)
    ];
    xa_air_l_st_add_fblk(st, fblk)
}

/// Emit a single-result AIR instruction with a fresh SSA destination and no attributes.
pub fn xa_air_l_emit1(pfx: Val, ty: Val, op: Val, args: Val, st: Val) -> Val {
    let vr = xa_air_l_fresh_val_loop(pfx, xa_air_l_st_vid(st), xa_air_l_st_used(st));
    let vn = head(vr);
    let ins = xa_air_mk_inst(vec![vec![vn, ty]], op, args, None, None, None);
    cons(vn, xa_air_l_st_set_vid_inst(st, tail(vr), ins))
}

/// Emit a single-result AIR instruction with a fresh SSA destination and explicit attributes.
pub fn xa_air_l_emit1_attrs(pfx: Val, ty: Val, op: Val, args: Val, attrs: Val, st: Val) -> Val {
    let vr = xa_air_l_fresh_val_loop(pfx, xa_air_l_st_vid(st), xa_air_l_st_used(st));
    let vn = head(vr);
    let ins = xa_air_mk_inst(vec![vec![vn, ty]], op, args, None, None, attrs);
    cons(vn, xa_air_l_st_set_vid_inst(st, tail(vr), ins))
}

/// Like xa-air-l-emit1, attaching `facts` to the single destination (e.g. a callee's enforced return kind).
pub fn xa_air_l_emit1_facts(pfx: Val, ty: Val, op: Val, args: Val, facts: Val, st: Val) -> Val {
    let vr = xa_air_l_fresh_val_loop(pfx, xa_air_l_st_vid(st), xa_air_l_st_used(st));
    let vn = head(vr);
    let ins = xa_air_mk_inst(vec![vec![vn, ty]], op, args, facts, None, None);
    cons(vn, xa_air_l_st_set_vid_inst(st, tail(vr), ins))
}

/// Convert SSA variable names into `(name "val")` instruction destination descriptors.
pub fn xa_air_l_mk_dst_specs(vns: Val, acc: Val) -> Val {
    if vns.is_none() {
        reverse(acc)
    } else {
        xa_air_l_mk_dst_specs(tail(vns), cons(vec![head(vns), "val"], acc))
    }
}

/// Emit a multi-value AIR instruction producing multiple fresh `val` SSA destinations.
pub fn xa_air_l_emit_mv(pfx: Val, n: Val, op: Val, args: Val, attrs: Val, st: Val) -> Val {
    let vr = xa_air_l_fresh_vals_loop(pfx, n, st, None);
    let vns = head(vr);
    let st1 = tail(vr);
    let dsts = xa_air_l_mk_dst_specs(vns, None);
    let ins = xa_air_mk_inst(dsts, op, args, None, None, attrs);
    cons(vns, xa_air_l_emit_inst(ins, st1))
}

/// Emit a zero-result side-effecting AIR instruction (e.g. region enter/exit or store).
pub fn xa_air_l_emit_0(op: Val, args: Val, st: Val) -> Val {
    xa_air_l_emit_inst(xa_air_mk_inst(None, op, args, None, None, None), st)
}

/// Intern a string literal in module data and emit an `h.const` referencing its label with `(kind string)` fact.
pub fn xa_air_l_emit_str_const(s: Val, st: Val) -> Val {
    let dr = xa_air_l_intern_data("str_", "string", concat("S:", s), s, st);
    xa_air_l_emit1_facts("v", "val", "h.const", vec![vec![sym("imm-data"), head(dr)]], vec![vec!["kind", "string"]], tail(dr))
}

/// Emit an `h.const` producing the immediate `nil` value.
pub fn xa_air_l_emit_nil(st: Val) -> Val {
    xa_air_l_emit1("v", "val", "h.const", vec![vec![sym("imm-nil")]], st)
}

/// Emit an `h.const` producing the immediate `t` value.
pub fn xa_air_l_emit_t(st: Val) -> Val {
    xa_air_l_emit1("v", "val", "h.const", vec![vec![sym("imm-t")]], st)
}

/// Emit an immediate `h.const` for 61-bit fixnums, or intern wider integers as `bigint` module data.
pub fn xa_air_l_emit_int(n: Val, st: Val) -> Val {
    if al_truthy(&(xa_air_l_fixnum_fits(n))) {
        xa_air_l_emit1("v", "val", "h.const", vec![vec![sym("imm-i"), n]], st)
    } else {
        let dr = xa_air_l_intern_data("bi_", "bigint", concat("B:", number_to_string(n)), n, st);
        xa_air_l_emit1_facts("v", "val", "h.const", vec![vec![sym("imm-data"), head(dr)]], vec![vec!["kind", "bigint"]], tail(dr))
    }
}

/// Intern an `f64` constant in module data and emit an `h.const` referencing its label. No `(kind f64)` fact is
/// attached: a speculative fixed-offset load inside a branch the optimizer has not yet proven dead would then be
/// bounds-checked against the `f64` header window and rejected by `xa-air-verify-mod`.
pub fn xa_air_l_emit_f64(f: Val, st: Val) -> Val {
    let dr = xa_air_l_intern_data("f64_", "f64", concat("F:", f64_to_str(f)), f, st);
    xa_air_l_emit1("v", "val", "h.const", vec![vec![sym("imm-data"), head(dr)]], tail(dr))
}

/// True when element x is a list headed by the reader's `__xa_vec_lit` vector-literal marker.
pub fn xa_air_l_vec_lit_head_p(x: Val) -> bool {
    if pairp(x) {
        (if symbolp(head(x)) { xa_air_l_sym_eq(head(x), "__xa_vec_lit") } else { None })
    } else {
        None
    }
}

/// Push every car of list spine x, then a non-nil improper tail (or embedded `__xa_vec_lit` tail), onto the element worklist.
pub fn xa_air_l_ml_spine_push(x: Val, work: Val) -> Val {
    if al_truthy(&(xa_air_l_vec_lit_head_p(x))) {
        cons(x, work)
    } else if pairp(x) {
        xa_air_l_ml_spine_push(tail(x), cons(head(x), work))
    } else if x.is_none() {
        work
    } else {
        cons(x, work)
    }
}

/// Push the elements of vector v from index i onto acc (the result is the element list reversed).
pub fn xa_air_l_ml_vec_rev(v: Val, i: i64, acc: Val) -> Val {
    if (i >= v.len()) {
        acc
    } else {
        xa_air_l_ml_vec_rev(v, al_wrap((i + 1)), cons(al_vec_ref(v, i), acc))
    }
}

/// Scan a worklist of element-position values for a `(__xa_vec_lit ...)` form inside pairs or vectors.
pub fn xa_air_l_has_vec_lit_loop(work: Val) -> bool {
    if work.is_none() {
        None
    } else {
        let x = head(work);
        if al_truthy(&(xa_air_l_vec_lit_head_p(x))) {
            true
        } else if pairp(x) {
            xa_air_l_has_vec_lit_loop(xa_air_l_ml_spine_push(x, tail(work)))
        } else if vecp(x) {
            xa_air_l_has_vec_lit_loop(xa_air_l_ml_vec_rev(x, 0, tail(work)))
        } else {
            xa_air_l_has_vec_lit_loop(tail(work))
        }
    }
}

/// Turn reversed elements into `(v e)` conversion items in source order ahead of work.
pub fn xa_air_l_ml_push_rev(rev: Val, work: Val) -> Val {
    if rev.is_none() {
        work
    } else {
        xa_air_l_ml_push_rev(tail(rev), cons(vec![sym("v"), head(rev)], work))
    }
}

/// Pop n converted values from vals onto acc (restoring source order); returns (acc . remaining-vals).
pub fn xa_air_l_ml_pop(n: i64, vals: Val, acc: Val) -> Val {
    if (n <= 0) {
        cons(acc, vals)
    } else {
        xa_air_l_ml_pop(al_wrap((n - 1)), tail(vals), cons(head(vals), acc))
    }
}

/// Walk list spine x collecting its cars reversed and their count (stopping before embedded proper `__xa_vec_lit` tails); returns (rev-cars n tail).
pub fn xa_air_l_ml_spine(x: Val, rev: Val, n: i64) -> Val {
    if (pairp(x) &&
        (!((n > 0) && al_truthy(&(xa_air_l_vec_lit_head_p(x))) && al_truthy(&(xa_air_proper_list_p(x)))))) {
        xa_air_l_ml_spine(tail(x), cons(head(x), rev), al_wrap((n + 1)))
    } else {
        vec![rev, n, x]
    }
}

/// Iterative post-order rebuild: `(v x)` converts an element, `(w n)` pops n values into a vector and
/// `(l n tail?)` pops n cars (after the converted improper tail when tail? is set) into a list.
pub fn xa_air_l_ml_loop(work: Val, vals: Val) -> Val {
    if work.is_none() {
        head(vals)
    } else {
        let it = head(work);
        let rest = tail(work);
        let tag = head(it);
        if al_eq(tag, sym("v")) {
            let x = nth(1, it);
            if (al_truthy(&(xa_air_l_vec_lit_head_p(x))) && al_truthy(&(xa_air_proper_list_p(x)))) {
                xa_air_l_ml_loop(xa_air_l_ml_push_rev(reverse(tail(x)), cons(vec![sym("w"), xa_list_len(tail(x))], rest)), vals)
            } else if pairp(x) {
                let sp = xa_air_l_ml_spine(x, None, 0);
                let tl = nth(2, sp);
                let has_tl = (!tl.is_none());
                let rev = (if al_truthy(&(has_tl)) { cons(tl, head(sp)) } else { head(sp) });
                xa_air_l_ml_loop(xa_air_l_ml_push_rev(rev, cons(vec![sym("l"), nth(1, sp), has_tl], rest)), vals)
            } else if vecp(x) {
                xa_air_l_ml_loop(xa_air_l_ml_push_rev(xa_air_l_ml_vec_rev(x, 0, None), cons(vec![sym("w"), x.len()], rest)), vals)
            } else {
                xa_air_l_ml_loop(rest, cons(x, vals))
            }
        } else if al_eq(tag, sym("w")) {
            let pr = xa_air_l_ml_pop(nth(1, it), vals, None);
            xa_air_l_ml_loop(rest, cons(xa_air_list_to_vec(head(pr)), tail(pr)))
        } else {
            let has_tl = nth(2, it);
            let tl = (if al_truthy(&(has_tl)) { head(vals) } else { None });
            let vals1 = (if al_truthy(&(has_tl)) { tail(vals) } else { vals });
            let pr = xa_air_l_ml_pop(nth(1, it), vals1, tl);
            xa_air_l_ml_loop(rest, cons(head(pr), tail(pr)))
        }
    }
}

/// Materialize every nested `(__xa_vec_lit ...)` form of quoted or vector literal data into a real vector (improper
/// pairs preserved) so module data, `--emit-air` text and alien-air-eval agree with native code; marker-free data is
/// returned unchanged.
pub fn xa_air_l_materialize_vec_lits(x: Val) -> Val {
    if al_truthy(&(xa_air_l_has_vec_lit_loop(vec![x]))) {
        xa_air_l_ml_loop(vec![vec![sym("v"), x]], None)
    } else {
        x
    }
}

/// Emit a quoted cons-list constant keyed by source datum identity `src` (distinct source literals never alias under
/// `eq`, while copies sharing one source datum share its label). No `(kind pair)` fact is attached: speculative tag-5
/// header reads (`rt_b_at`, `vecp`) inside a branch the optimizer has not yet proven dead would then be bounds-checked
/// against the pair window `[-1..15]` and rejected by `xa-air-verify-mod`.
pub fn xa_air_l_emit_pair_data_src(src: Val, p0: Val, st: Val) -> Val {
    let p = xa_air_l_materialize_vec_lits(p0);
    let dr = xa_air_l_ident_data("pair_", "pair", src, p, st);
    xa_air_l_emit1("v", "val", "h.const", vec![vec![sym("imm-data"), head(dr)]], tail(dr))
}

/// Emit a constant vector literal keyed by source datum identity `src` (distinct source literals never alias under
/// `eq`, while copies sharing one source datum share its label) with `(kind vec)` fact.
pub fn xa_air_l_emit_vec_data_src(src: Val, v0: Val, st: Val) -> Val {
    let v = xa_air_l_materialize_vec_lits(v0);
    let dr = xa_air_l_ident_data("vec_", "vec", src, v, st);
    xa_air_l_emit1_facts("v", "val", "h.const", vec![vec![sym("imm-data"), head(dr)]], vec![vec!["kind", "vec"]], tail(dr))
}

/// Emit a constant vector literal keyed by `v0`'s own object identity.
pub fn xa_air_l_emit_vec_data(v0: Val, st: Val) -> Val {
    xa_air_l_emit_vec_data_src(v0, v0, st)
}

/// Emit an `h.const` producing an immediate symbol value.
pub fn xa_air_l_emit_sym(s: Val, st: Val) -> Val {
    xa_air_l_emit1("v", "val", "h.const", vec![vec![sym("imm-sym"), s]], st)
}

/// Materialize a `b1` condition into a boxed Lisp boolean (`t` or `nil`) using a branch diamond and join block.
pub fn xa_air_l_b1_to_val(cvar: Val, st: Val) -> Val {
    let brt = xa_air_l_fresh_blk("bt_", st);
    let bt = head(brt);
    let brf = xa_air_l_fresh_blk("bf_", tail(brt));
    let bf = head(brf);
    let brj = xa_air_l_fresh_blk("bj_", tail(brf));
    let bj = head(brj);
    let vr = xa_air_l_fresh_val("b_", tail(brj));
    let rnm = head(vr);
    let st1 = tail(vr);
    let term = xa_air_mk_term(
        "br",
        vec![vec![sym("var"), cvar], vec![sym("blk-ref"), bt, None], vec![sym("blk-ref"), bf, None]],
        None,
        None
    );
    let st2 = xa_air_l_close_blk(term, st1);
    let st3 = xa_air_l_open_blk(bt, None, None, st2);
    let rt = xa_air_l_emit_t(st3);
    let st4 = xa_air_l_close_blk(xa_air_mk_term("jump", vec![vec![sym("blk-ref"), bj, vec![vec![sym("var"), head(rt)]]]], None, None), tail(rt));
    let st5 = xa_air_l_open_blk(bf, None, None, st4);
    let rf = xa_air_l_emit_nil(st5);
    let __th_1 = xa_air_l_close_blk(xa_air_mk_term("jump", vec![vec![sym("blk-ref"), bj, vec![vec![sym("var"), head(rf)]]]], None, None), tail(rf));
    let __th_2 = xa_air_l_open_blk(bj, vec![vec![rnm, "val", None]], None, __th_1);
    cons(rnm, __th_2)
}

/// Normalize a list of SSA values to a target arity by truncating or padding trailing slots with `nil`.
pub fn xa_air_l_pad_vals_loop(vns: Val, target_n: Val, st: Val, acc: Val) -> Val {
    if (target_n <= 0) {
        cons(reverse(acc), st)
    } else if pairp(vns) {
        xa_air_l_pad_vals_loop(tail(vns), al_wrap((target_n - 1)), st, cons(head(vns), acc))
    } else {
        let nr = xa_air_l_emit_nil(st);
        xa_air_l_pad_vals_loop(None, al_wrap((target_n - 1)), tail(nr), cons(head(nr), acc))
    }
}

/// Map a canonical lowercase type annotation name (e.g. `i64`, `str`, `fn`) to its AIR runtime guard kind.
pub fn xa_air_l_guard_kind_sym(s: Val) -> Val {
    let low = string_downcase(s);
    if ((low == "i64") || (low == "fixnum") || (low == "fix")) {
        "fix"
    } else if ((low == "int") || (low == "integer")) {
        "int"
    } else if ((low == "num") || (low == "number")) {
        "number"
    } else if ((low == "str") || (low == "string")) {
        "string"
    } else if ((low == "sym") || (low == "symbol")) {
        "symbol"
    } else if ((low == "vec") || (low == "vector")) {
        "vec"
    } else if (low == "map") {
        "map"
    } else if (low == "pair") {
        "pair"
    } else if (low == "list") {
        "list"
    } else if ((low == "f64") || (low == "float")) {
        "f64"
    } else if (low == "pid") {
        "pid"
    } else if (low == "slice") {
        "slice"
    } else if (low == "strbuf") {
        "strbuf"
    } else if ((low == "closure") || (low == "fn") || (low == "function")) {
        "closure"
    } else if ((low == "f64-vec") ||
        (low == "i64-vec") ||
        (low == "f32-vec") ||
        (low == "i32-vec") ||
        (low == "u8-vec") ||
        (low == "bigint") ||
        (low == "future") ||
        (low == "cell") ||
        (low == "hnode") ||
        (low == "raw-f64-struct") ||
        (low == "raw-i64-struct")) {
        low
    } else {
        None
    }
}

/// Extract an AIR guard kind from a parameter or return type annotation (stripping leading `!` and
/// handling compound heads).
pub fn xa_air_l_guard_kind(typ: Val) -> Val {
    if symbolp(typ) {
        let s = symbol_to_string(typ);
        if ((s.len() > 1) && (al_at(s, 0) == 33)) {
            xa_air_l_guard_kind_sym((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            xa_air_l_guard_kind_sym(s)
        }
    } else if stringp(typ) {
        xa_air_l_guard_kind_sym(typ)
    } else if (pairp(typ) && al_truthy(&(xa_air_proper_list_p(typ))) && symbolp(head(typ))) {
        let hs = string_downcase(symbol_to_string(head(typ)));
        if (hs == "pair") {
            "pair"
        } else if (hs == "list") {
            "list"
        } else if ((hs == "vec") || (hs == "vector") || (hs == "!vec")) {
            "vec"
        } else if ((hs == "map") || (hs == "!map")) {
            "map"
        } else if (hs == "future") {
            "future"
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether a parameter name can serve directly as an AIR SSA identifier without alpha-renaming.
pub fn xa_air_l_valid_ssa_nm_p(nm: Val) -> Val {
    (
        stringp(nm) &&
        (
            (nm.len() > 0) &&
            (
                (!(nm == "t")) &&
                ((!(nm == "nil")) && (!xa_air_val_ident_str(string_to_symbol(nm)).is_none()))
            )
        )
    )
}

/// Synthesize a collision-free `p_<raw>_<idx>` SSA identifier for a parameter whose source name is not
/// valid in AIR.
pub fn xa_air_l_fresh_param_name(raw_nm: Val, idx: Val, seen: Val) -> Val {
    let cand = xa_cat4("p_", raw_nm, "_", number_to_string(idx));
    if (al_truthy(&(xa_air_l_valid_ssa_nm_p(cand))) && (xa_sb_has_p(cand, seen)).is_none()) {
        cons(cand, al_wrap((idx + 1)))
    } else {
        xa_air_l_fresh_param_name(raw_nm, al_wrap((idx + 1)), seen)
    }
}

/// Extract an Alien source variable name from a symbol (allowing the empty symbol `||`).
pub fn xa_air_l_var_sym_str(x: Val) -> Val {
    if symbolp(x) {
        symbol_to_string(x)
    } else {
        None
    }
}

/// Parse a single untyped `x` or typed `(x Type)` parameter form into `(name . guard-kind)`.
pub fn xa_air_l_parse_param(p: Val) -> Val {
    if symbolp(p) {
        let nm = xa_air_l_var_sym_str(p);
        if nm.is_none() {
            xa_air_err("air-lower: invalid parameter name")
        } else {
            xa_air_ok(cons(nm, None))
        }
    } else if (pairp(p) && al_truthy(&(xa_air_proper_list_p(p))) && (xa_list_len(p) >= 2)) {
        let nm = xa_air_l_var_sym_str(head(p));
        if nm.is_none() {
            xa_air_err("air-lower: invalid typed parameter name")
        } else {
            xa_air_ok(cons(nm, xa_air_l_guard_kind(nth(1, p))))
        }
    } else {
        xa_air_err("air-lower: malformed parameter")
    }
}

/// Validate parameter forms in order, rejecting malformed entries and duplicate names.
pub fn xa_air_l_parse_params_collect(ps: Val, seen: Val, raws_rev: Val) -> Val {
    if ps.is_none() {
        xa_air_ok(cons(reverse(raws_rev), seen))
    } else {
        let pr = xa_air_l_parse_param(head(ps));
        if al_truthy(&(xa_air_err_p(pr))) {
            pr
        } else {
            let nm = head(tail(pr));
            let gk = tail(tail(pr));
            if al_truthy(&(xa_sb_has_p(nm, seen))) {
                xa_air_err(concat("air-lower: duplicate parameter ", nm))
            } else {
                xa_air_l_parse_params_collect(tail(ps), xa_sb_put(nm, true, seen), cons(cons(nm, gk), raws_rev))
            }
        }
    }
}

/// Assign valid AIR SSA identifiers to parsed parameters while preserving their guard kinds and raw source names.
pub fn xa_air_l_finalize_params_loop(raws: Val, seen: Val, idx: Val, pacc: Val, gacc: Val, rnacc: Val) -> Val {
    if raws.is_none() {
        vec![reverse(pacc), reverse(gacc), reverse(rnacc)]
    } else {
        let it = head(raws);
        let raw_nm = head(it);
        let gk = tail(it);
        if al_truthy(&(xa_air_l_valid_ssa_nm_p(raw_nm))) {
            xa_air_l_finalize_params_loop(tail(raws), seen, idx, cons(vec![raw_nm, "val", None], pacc), cons(gk, gacc), cons(raw_nm, rnacc))
        } else {
            let fr = xa_air_l_fresh_param_name(raw_nm, idx, seen);
            let ssa_nm = head(fr);
            xa_air_l_finalize_params_loop(tail(raws), xa_sb_put(ssa_nm, true, seen), tail(fr), cons(vec![ssa_nm, "val", None], pacc), cons(gk, gacc), cons(raw_nm, rnacc))
        }
    }
}

/// Parse a parameter list into `(ssa-params guard-kinds raw-names)` ready for entry block construction.
pub fn xa_air_l_parse_params_full(ps: Val) -> Val {
    let cr = xa_air_l_parse_params_collect(ps, HashMap::new(), None);
    if al_truthy(&(xa_air_err_p(cr))) {
        cr
    } else {
        let raws = head(tail(cr));
        let seen = tail(tail(cr));
        xa_air_ok(xa_air_l_finalize_params_loop(raws, seen, 0, None, None, None))
    }
}

/// Parse a parameter list and return only the `(ssa-params . guard-kinds)` projection.
pub fn xa_air_l_parse_params_loop(ps: Val, seen: Val, acc: Val, gacc: Val) -> Val {
    let fr = xa_air_l_parse_params_full(ps);
    if al_truthy(&(xa_air_err_p(fr))) {
        fr
    } else {
        xa_air_ok(cons(nth(0, tail(fr)), nth(1, tail(fr))))
    }
}

/// Parse a single `!cap` symbol into its capability bitmask, rejecting removed `!pure` and unknown caps.
pub fn xa_air_l_parse_one_cap(sym_2: Val) -> Val {
    if (!al_truthy(&(xa_air_l_bang_sym_p(sym_2)))) {
        xa_air_err(concat("air-lower: invalid capability annotation ", sym_2.to_string()))
    } else {
        let raw = symbol_to_string(sym_2);
        let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let bit = xa_air_cap_bit(low);
        if (low == "pure") {
            xa_air_err("air-lower: !pure is removed; functions are pure by default")
        } else if (bit == 0) {
            xa_air_err(concat("air-lower: unknown capability ", raw))
        } else {
            xa_air_ok(bit)
        }
    }
}

/// Combine a list of `!cap` capability symbols into a bitwise-OR capability mask.
pub fn xa_air_l_parse_cap_list(xs: Val, mask: Val) -> Val {
    if xs.is_none() {
        xa_air_ok(mask)
    } else {
        let cr = xa_air_l_parse_one_cap(head(xs));
        if al_truthy(&(xa_air_err_p(cr))) {
            cr
        } else {
            xa_air_l_parse_cap_list(tail(xs), (mask | tail(cr)))
        }
    }
}

/// Parse either a single `!cap` annotation or a non-empty list of capability annotations into a bitmask.
pub fn xa_air_l_parse_caps(c0: Val) -> Val {
    if symbolp(c0) {
        xa_air_l_parse_one_cap(c0)
    } else if (pairp(c0) && al_truthy(&(xa_air_proper_list_p(c0)))) {
        if c0.is_none() {
            xa_air_err("air-lower: empty capability list")
        } else {
            xa_air_l_parse_cap_list(c0, 0)
        }
    } else {
        xa_air_err("air-lower: malformed capability spec")
    }
}

/// Drop leading `requires`, `ensures`, and `decreases` contract clauses before lowering a function body.
pub fn xa_air_l_strip_contracts(body: Val) -> Val {
    if (pairp(body) && pairp(tail(body))) {
        let hn = xa_air_l_head_name(head(body));
        if ((hn == "requires") || (hn == "ensures") || (hn == "decreases")) {
            xa_air_l_strip_contracts(tail(body))
        } else {
            body
        }
    } else {
        body
    }
}

/// Determine the declared return-value count from a return type (`(values ...)` arity or 1).
pub fn xa_air_l_ret_count_from_type(rawret: Val) -> Val {
    if (pairp(rawret) &&
        al_truthy(&(xa_air_proper_list_p(rawret))) &&
        al_truthy(&(xa_air_l_sym_eq(head(rawret), "values")))) {
        xa_list_len(tail(rawret))
    } else {
        1
    }
}

/// Map a list of `(values ...)` return types to guard kinds, returning nil when none require runtime checks.
pub fn xa_air_l_ret_guards_list(ts: Val, has_any: Val, acc: Val) -> Val {
    if ts.is_none() {
        if al_truthy(&(has_any)) {
            reverse(acc)
        } else {
            None
        }
    } else {
        let gk = xa_air_l_guard_kind(head(ts));
        xa_air_l_ret_guards_list(tail(ts), (if al_truthy(&(has_any)) { has_any } else { (!gk.is_none()) }), cons(gk, acc))
    }
}

/// Extract per-slot return guard kinds from a scalar or `(values ...)` return type annotation.
pub fn xa_air_l_ret_guards_from_type(rawret: Val) -> Val {
    if (pairp(rawret) &&
        al_truthy(&(xa_air_proper_list_p(rawret))) &&
        al_truthy(&(xa_air_l_sym_eq(head(rawret), "values")))) {
        xa_air_l_ret_guards_list(tail(rawret), None, None)
    } else {
        let gk = xa_air_l_guard_kind(rawret);
        if gk.is_none() {
            None
        } else {
            vec![gk]
        }
    }
}

/// Parse a `let`/`let*` binding (`(x e)`, `((x T) e)`, or `(x !T e)`) into `(name rhs-expr)`.
pub fn xa_air_l_let_bind_name(b: Val) -> Val {
    if (!(pairp(b) && al_truthy(&(xa_air_proper_list_p(b))))) {
        None
    } else if ((xa_list_len(b) == 2) && symbolp(head(b))) {
        vec![symbol_to_string(head(b)), nth(1, b)]
    } else if ((xa_list_len(b) == 2) &&
        pairp(head(b)) &&
        al_truthy(&(xa_air_proper_list_p(head(b)))) &&
        symbolp(head(head(b)))) {
        vec![symbol_to_string(head(head(b))), nth(1, b)]
    } else if ((xa_list_len(b) == 3) && symbolp(head(b)) && al_truthy(&(xa_air_l_bang_sym_p(nth(1, b))))) {
        vec![symbol_to_string(head(b)), nth(2, b)]
    } else {
        None
    }
}

/// Recognize special forms that are lowered structurally rather than called as ordinary functions or `->>` steps.
pub fn xa_air_l_special_form_p(hn: Val) -> Val {
    (
        (hn == "quote") ||
        (
            (hn == "__xa_vec_lit") ||
            (
                (hn == "__xa_uniq") ||
                (
                    (hn == "__xa_while") ||
                    (
                        (hn == "__xa_setq") ||
                        (
                            (hn == "__xa_raw_f64_struct") ||
                            (
                                (hn == "__xa_raw_f64_ref") ||
                                (
                                    (hn == "__xa_raw_i64_struct") ||
                                    (
                                        (hn == "__xa_raw_i64_ref") ||
                                        (
                                            (hn == "__xa_plain_vec_p") ||
                                            (
                                                (hn == "__xa_raw_f64_struct_p") ||
                                                (
                                                    (hn == "__xa_raw_i64_struct_p") ||
                                                    (
                                                        (hn == "__xa_lam_ret") ||
                                                        (
                                                            (hn == "lambda") ||
                                                            (
                                                                (hn == "->>") ||
                                                                (
                                                                    (hn == "progn") ||
                                                                    (
                                                                        (hn == "let") ||
                                                                        (
                                                                            (hn == "let*") ||
                                                                            (
                                                                                (hn == "if") ||
                                                                                (
                                                                                    (hn == "cond") ||
                                                                                    (
                                                                                        (hn == "case") ||
                                                                                        (
                                                                                            (hn == "and") ||
                                                                                            (
                                                                                                (hn == "or") ||
                                                                                                (
                                                                                                    (hn == "values") ||
                                                                                                    (
                                                                                                        (hn == "mv-let") ||
                                                                                                        (
                                                                                                            (hn == "bind") ||
                                                                                                            (
                                                                                                                (hn == "with-arena") ||
                                                                                                                (
                                                                                                                    (hn == "catch-return") ||
                                                                                                                    (
                                                                                                                        (hn == "return-val") ||
                                                                                                                        (
                                                                                                                            (hn == "def") ||
                                                                                                                            ((hn == "def-") || ((hn == "defun") || ((hn == "defun-local") || (hn == "export"))))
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
}

/// Push every expression in a list onto the return-count analysis worklist with the same mode and environment.
pub fn xa_air_l_push_all_mode(exprs: Val, mode: Val, env: Val, in_catch: Val, stk: Val) -> Val {
    if exprs.is_none() {
        stk
    } else {
        xa_air_l_push_all_mode(tail(exprs), mode, env, in_catch, cons(vec![mode, head(exprs), env, in_catch], stk))
    }
}

/// Push a sequential body onto the return-count worklist, analyzing only the tail form in `mode` (and
/// non-tail forms when inside `catch-return`).
pub fn xa_air_l_push_seq_mode(exprs: Val, mode: Val, env: Val, in_catch: Val, stk: Val) -> Val {
    if exprs.is_none() {
        stk
    } else if tail(exprs).is_none() {
        cons(vec![mode, head(exprs), env, in_catch], stk)
    } else if al_truthy(&(in_catch)) {
        xa_air_l_push_seq_mode(tail(exprs), mode, env, in_catch, cons(vec![sym("scan-ret"), head(exprs), env, true], stk))
    } else {
        xa_air_l_push_seq_mode(tail(exprs), mode, env, in_catch, stk)
    }
}

/// Add all names bound by a `let` binding list into a lexical shadowing set.
pub fn xa_air_l_bind_let_names(bs: Val, env: Val) -> Val {
    if bs.is_none() {
        env
    } else {
        let bn = xa_air_l_let_bind_name(head(bs));
        if bn.is_none() {
            xa_air_l_bind_let_names(tail(bs), env)
        } else {
            xa_air_l_bind_let_names(tail(bs), xa_sb_put(head(bn), true, env))
        }
    }
}

/// Add a list of symbol names (e.g. `mv-let`/`bind` targets) into a lexical shadowing set.
pub fn xa_air_l_bind_sym_names(vs: Val, env: Val) -> Val {
    if vs.is_none() {
        env
    } else {
        let nm = xa_air_l_var_sym_str(head(vs));
        if nm.is_none() {
            xa_air_l_bind_sym_names(tail(vs), env)
        } else {
            xa_air_l_bind_sym_names(tail(vs), xa_sb_put(nm, true, env))
        }
    }
}

/// Walk `let`/`let*` bindings for return-count inference, scanning RHS forms inside `catch-return` and
/// updating sequential shadowing.
pub fn xa_air_l_push_let_binds(bs: Val, seq_p: Val, mode_rhs: Val, env: Val, in_catch: Val, stk: Val) -> Val {
    if bs.is_none() {
        cons(env, stk)
    } else {
        let bn = xa_air_l_let_bind_name(head(bs));
        let s1 = if (al_truthy(&(in_catch)) && (!bn.is_none())) {
            cons(vec![sym("scan-ret"), nth(1, bn), env, true], stk)
        } else {
            stk
        };
        let nenv = (if (al_truthy(&(seq_p)) && (!bn.is_none())) { xa_sb_put(head(bn), true, env) } else { env });
        xa_air_l_push_let_binds(tail(bs), seq_p, mode_rhs, nenv, in_catch, s1)
    }
}

/// Push `cond` test and body expressions onto the return-count inference worklist.
pub fn xa_air_l_push_cond_clauses(cls: Val, mode: Val, env: Val, in_catch: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            xa_air_l_push_cond_clauses(tail(cls), mode, env, in_catch, stk)
        } else {
            let tst = head(cl);
            let cbdy = tail(cl);
            if cbdy.is_none() {
                xa_air_l_push_cond_clauses(tail(cls), mode, env, in_catch, cons(vec![mode, tst, env, in_catch], stk))
            } else {
                let __th_1 = (if al_truthy(&(in_catch)) { cons(vec![sym("scan-ret"), tst, env, true], stk) } else { stk });
                let __th_2 = xa_air_l_push_seq_mode(cbdy, mode, env, in_catch, __th_1);
                xa_air_l_push_cond_clauses(tail(cls), mode, env, in_catch, __th_2)
            }
        }
    }
}

/// Push `case` clause bodies onto the return-count worklist and track whether any clause has an empty body.
pub fn xa_air_l_push_case_clauses(cls: Val, mode: Val, env: Val, in_catch: Val, stk: Val, has_empty: Val) -> Val {
    if cls.is_none() {
        cons(has_empty, stk)
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            xa_air_l_push_case_clauses(tail(cls), mode, env, in_catch, stk, has_empty)
        } else {
            let cbdy = tail(cl);
            if cbdy.is_none() {
                xa_air_l_push_case_clauses(tail(cls), mode, env, in_catch, stk, true)
            } else {
                xa_air_l_push_case_clauses(tail(cls), mode, env, in_catch, xa_air_l_push_seq_mode(cbdy, mode, env, in_catch, stk), has_empty)
            }
        }
    }
}

/// Inside `catch-return`, queue non-final `->>` step arguments for `return-val` scanning.
pub fn xa_air_l_push_thread_nonlast(steps: Val, env: Val, stk: Val) -> Val {
    if (steps.is_none() || tail(steps).is_none()) {
        stk
    } else {
        let s = head(steps);
        let s1 = if (pairp(s) && al_truthy(&(xa_air_proper_list_p(s)))) {
            xa_air_l_push_all_mode(tail(s), sym("scan-ret"), env, true, stk)
        } else {
            stk
        };
        xa_air_l_push_thread_nonlast(tail(steps), env, s1)
    }
}

/// A negative inferred count describes a function whose actual result arity
/// follows its tail callee. Its AIR signature reserves up to eight value lanes.
pub fn xa_air_l_retcnt_capacity(rc: Val) -> Val {
    if (rc < 0) {
        8
    } else {
        rc
    }
}

/// Query either the scalar arities used during the module fixpoint or a read-only signature table view.
/// The latter avoids projecting the whole module before inferring each lambda or return-val expression.
// local
fn xa_air_l_retcnt_get(name: Val, arities: Val) -> Val {
    if pairp(arities) {
        nth(1, xa_sb_get_val(name, head(arities)))
    } else {
        xa_sb_get_val(name, arities)
    }
}

/// Test membership independently of the result count, preserving catch-return's unknown-callee rules.
// local
fn xa_air_l_retcnt_has_p(name: Val, arities: Val) -> Val {
    xa_sb_has_p(name, (if pairp(arities) { head(arities) } else { arities }))
}

/// Look up the inferred return-value count of a call target, returning -1 for dynamic/higher-order callees.
pub fn xa_air_l_infer_call_retcnt(hn: Val, env: Val, fn_ret_map: Val) -> Val {
    let alias_p = (if (!hn.is_none()) { xa_bi_alias_p(hn) } else { None });
    let name = (if al_truthy(&(alias_p)) { xa_bi_name(hn) } else { hn });
    let lexical_p = if (!al_truthy(&(alias_p))) {
        (if (!name.is_none()) { xa_sb_has_p(name, env) } else { None })
    } else {
        None
    };
    let rc = if (al_truthy(&(alias_p)) || al_truthy(&(lexical_p)) || name.is_none()) {
        None
    } else {
        xa_air_l_retcnt_get(name, fn_ret_map)
    };
    if (!rc.is_none()) {
        rc
    } else if ((!al_truthy(&(lexical_p))) && (name == "ffi-f64-dot-norm-ptr")) {
        2
    } else if (name.is_none() || al_truthy(&(lexical_p)) || (name == "funcall") || (name == "apply")) {
        -1
    } else {
        1
    }
}

/// Infer the return-value count of a call with arguments, resolving unshadowed known-fn/builtin `funcall`/`apply` targets.
pub fn xa_air_l_infer_call_retcnt_args(hn: Val, args: Val, env: Val, fn_ret_map: Val) -> Val {
    let alias_p = (if (!hn.is_none()) { xa_bi_alias_p(hn) } else { None });
    let name = (if al_truthy(&(alias_p)) { xa_bi_name(hn) } else { hn });
    let lexical_p = if (!al_truthy(&(alias_p))) {
        (if (!name.is_none()) { xa_sb_has_p(name, env) } else { None })
    } else {
        None
    };
    let rc = if (al_truthy(&(alias_p)) || al_truthy(&(lexical_p)) || name.is_none()) {
        None
    } else {
        xa_air_l_retcnt_get(name, fn_ret_map)
    };
    if (!rc.is_none()) {
        rc
    } else if ((!al_truthy(&(lexical_p))) && (name == "ffi-f64-dot-norm-ptr")) {
        2
    } else if ((!al_truthy(&(lexical_p))) && ((name == "funcall") || (name == "apply"))) {
        if (pairp(args) && symbolp(head(args)) && (!head(args).is_none()) && (!(al_eq(head(args), true)))) {
            let tnm = symbol_to_string(head(args));
            let t_alias = xa_bi_alias_p(tnm);
            let t_base = (if al_truthy(&(t_alias)) { xa_bi_name(tnm) } else { tnm });
            if ((t_base == "funcall") || (t_base == "apply")) {
                -1
            } else if ((!al_truthy(&(t_alias))) && al_truthy(&(xa_sb_has_p(t_base, env)))) {
                -1
            } else if ((!al_truthy(&(t_alias))) && al_truthy(&(xa_air_l_retcnt_has_p(t_base, fn_ret_map)))) {
                xa_air_l_retcnt_get(t_base, fn_ret_map)
            } else if (t_base == "ffi-f64-dot-norm-ptr") {
                2
            } else if al_truthy(&(xa_air_l_builtin_sym_p(t_base))) {
                1
            } else {
                -1
            }
        } else {
            -1
        }
    } else if (name.is_none() || al_truthy(&(lexical_p))) {
        -1
    } else {
        1
    }
}

/// Worklist-driven analyzer inferring a function body's return arity (1, N, or -1 for callee-forwarded
/// dynamic arity).
pub fn xa_air_l_infer_retcnt_loop(stk: Val, fn_ret_map: Val, has_mv: Val, max_cnt: Val) -> Val {
    if stk.is_none() {
        if al_truthy(&(has_mv)) {
            max_cnt
        } else {
            1
        }
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let mode = nth(0, it);
        let e = nth(1, it);
        let env = nth(2, it);
        let in_catch = nth(3, it);
        if (!pairp(e)) {
            let nc = (if (al_eq(mode, sym("tail")) && (max_cnt < 1)) { 1 } else { max_cnt });
            xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, nc)
        } else if (!al_truthy(&(xa_air_proper_list_p(e)))) {
            xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
        } else if (!symbolp(head(e))) {
            if (al_eq(mode, sym("tail")) || al_truthy(&(in_catch))) {
                -1
            } else {
                xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
            }
        } else {
            let hn = symbol_to_string(head(e));
            let args = tail(e);
            if ((hn == "quote") || (hn == "lambda") || (hn == "__xa_vec_lit")) {
                let nc = (if (al_eq(mode, sym("tail")) && (max_cnt < 1)) { 1 } else { max_cnt });
                xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, nc)
            } else if ((hn == "__xa_while") ||
                (hn == "__xa_raw_f64_struct") ||
                (hn == "__xa_raw_f64_ref") ||
                (hn == "__xa_raw_i64_struct") ||
                (hn == "__xa_raw_i64_ref") ||
                (hn == "__xa_plain_vec_p") ||
                (hn == "__xa_raw_f64_struct_p") ||
                (hn == "__xa_raw_i64_struct_p") ||
                (hn == "__xa_lam_ret")) {
                let s1 = if al_truthy(&(in_catch)) {
                    xa_air_l_push_all_mode(args, sym("scan-ret"), env, true, rem)
                } else {
                    rem
                };
                let nc = (if (al_eq(mode, sym("tail")) && (max_cnt < 1)) { 1 } else { max_cnt });
                xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, nc)
            } else if (hn == "__xa_setq") {
                let s1 = if (al_truthy(&(in_catch)) && pairp(tail(args))) {
                    cons(vec![sym("scan-ret"), nth(1, args), env, true], rem)
                } else {
                    rem
                };
                let nc = (if (al_eq(mode, sym("tail")) && (max_cnt < 1)) { 1 } else { max_cnt });
                xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, nc)
            } else if (hn == "__xa_uniq") {
                if pairp(tail(args)) {
                    xa_air_l_infer_retcnt_loop(cons(vec![mode, nth(1, args), env, in_catch], rem), fn_ret_map, has_mv, max_cnt)
                } else {
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                }
            } else if (hn == "values") {
                let s1 = if al_truthy(&(in_catch)) {
                    xa_air_l_push_all_mode(args, sym("scan-ret"), env, true, rem)
                } else {
                    rem
                };
                if al_eq(mode, sym("tail")) {
                    let nv = xa_list_len(args);
                    xa_air_l_infer_retcnt_loop(s1, fn_ret_map, true, (if (nv > max_cnt) { nv } else { max_cnt }))
                } else {
                    xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, max_cnt)
                }
            } else if ((hn == "progn") || (hn == "with-arena")) {
                if args.is_none() {
                    let nc = (if (al_eq(mode, sym("tail")) && (max_cnt < 1)) { 1 } else { max_cnt });
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, nc)
                } else {
                    xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(args, mode, env, in_catch, rem), fn_ret_map, has_mv, max_cnt)
                }
            } else if (hn == "catch-return") {
                if al_eq(mode, sym("scan-ret")) {
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                } else if args.is_none() {
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, (if (max_cnt < 1) { 1 } else { max_cnt }))
                } else {
                    xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(args, sym("tail"), env, true, rem), fn_ret_map, has_mv, max_cnt)
                }
            } else if (hn == "return-val") {
                if al_truthy(&(in_catch)) {
                    if pairp(args) {
                        xa_air_l_infer_retcnt_loop(cons(vec![sym("tail"), head(args), env, true], rem), fn_ret_map, has_mv, max_cnt)
                    } else {
                        xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, (if (max_cnt < 1) { 1 } else { max_cnt }))
                    }
                } else {
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                }
            } else if ((hn == "let") || (hn == "let*")) {
                if (args.is_none() || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                } else {
                    let seq_p = (hn == "let*");
                    let pr = xa_air_l_push_let_binds(head(args), seq_p, sym("scan-ret"), env, in_catch, rem);
                    let nenv = (if al_truthy(&(seq_p)) { head(pr) } else { xa_air_l_bind_let_names(head(args), env) });
                    let s1 = tail(pr);
                    let bdy = tail(args);
                    if bdy.is_none() {
                        let nc = (if (al_eq(mode, sym("tail")) && (max_cnt < 1)) { 1 } else { max_cnt });
                        xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, nc)
                    } else {
                        xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(bdy, mode, nenv, in_catch, s1), fn_ret_map, has_mv, max_cnt)
                    }
                }
            } else if ((hn == "mv-let") || (hn == "bind")) {
                if (args.is_none() || tail(args).is_none() || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                } else {
                    let vars = head(args);
                    let prod = nth(1, args);
                    let bdy = tail(tail(args));
                    let nenv = xa_air_l_bind_sym_names(vars, env);
                    let s1 = (if al_truthy(&(in_catch)) { cons(vec![sym("scan-ret"), prod, env, true], rem) } else { rem });
                    if bdy.is_none() {
                        let nc = (if (al_eq(mode, sym("tail")) && (max_cnt < 1)) { 1 } else { max_cnt });
                        xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, nc)
                    } else {
                        xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(bdy, mode, nenv, in_catch, s1), fn_ret_map, has_mv, max_cnt)
                    }
                }
            } else if (hn == "if") {
                if tail(args).is_none() {
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                } else {
                    let s1 = if al_truthy(&(in_catch)) {
                        cons(vec![sym("scan-ret"), nth(0, args), env, true], rem)
                    } else {
                        rem
                    };
                    let s2 = cons(vec![mode, nth(1, args), env, in_catch], s1);
                    let has_els = pairp(tail(tail(args)));
                    let s3 = (if al_truthy(&(has_els)) { cons(vec![mode, nth(2, args), env, in_catch], s2) } else { s2 });
                    let nc = if ((!al_truthy(&(has_els))) && al_eq(mode, sym("tail")) && (max_cnt < 1)) {
                        1
                    } else {
                        max_cnt
                    };
                    xa_air_l_infer_retcnt_loop(s3, fn_ret_map, has_mv, nc)
                }
            } else if (hn == "cond") {
                if args.is_none() {
                    let nc = (if (al_eq(mode, sym("tail")) && (max_cnt < 1)) { 1 } else { max_cnt });
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, nc)
                } else {
                    xa_air_l_infer_retcnt_loop(xa_air_l_push_cond_clauses(args, mode, env, in_catch, rem), fn_ret_map, has_mv, max_cnt)
                }
            } else if (hn == "case") {
                if args.is_none() {
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                } else {
                    let s1 = if al_truthy(&(in_catch)) {
                        cons(vec![sym("scan-ret"), head(args), env, true], rem)
                    } else {
                        rem
                    };
                    let cr = xa_air_l_push_case_clauses(tail(args), mode, env, in_catch, s1, None);
                    let nc = if ((tail(args).is_none() || al_truthy(&(head(cr)))) && al_eq(mode, sym("tail")) && (max_cnt < 1)) {
                        1
                    } else {
                        max_cnt
                    };
                    xa_air_l_infer_retcnt_loop(tail(cr), fn_ret_map, has_mv, nc)
                }
            } else if ((hn == "and") || (hn == "or")) {
                if args.is_none() {
                    let nc = (if (al_eq(mode, sym("tail")) && (max_cnt < 1)) { 1 } else { max_cnt });
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, nc)
                } else {
                    xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(args, mode, env, in_catch, rem), fn_ret_map, has_mv, max_cnt)
                }
            } else if ((hn == "->>") && al_truthy(&(in_catch)) && pairp(tail(args))) {
                -1
            } else if (hn == "->>") {
                if args.is_none() {
                    xa_air_l_infer_retcnt_loop(rem, fn_ret_map, has_mv, max_cnt)
                } else {
                    let init = head(args);
                    let steps = tail(args);
                    if steps.is_none() {
                        xa_air_l_infer_retcnt_loop(cons(vec![mode, init, env, in_catch], rem), fn_ret_map, has_mv, max_cnt)
                    } else {
                        let s1 = (if al_truthy(&(in_catch)) { cons(vec![sym("scan-ret"), init, env, true], rem) } else { rem });
                        let s2 = (if al_truthy(&(in_catch)) { xa_air_l_push_thread_nonlast(steps, env, s1) } else { s1 });
                        let ls = head(reverse(steps));
                        let s3 = if (al_truthy(&(in_catch)) && pairp(ls) && al_truthy(&(xa_air_proper_list_p(ls)))) {
                            xa_air_l_push_all_mode(tail(ls), sym("scan-ret"), env, true, s2)
                        } else {
                            s2
                        };
                        let lhn = (if symbolp(ls) { symbol_to_string(ls) } else { (if (pairp(ls) && al_truthy(&(xa_air_proper_list_p(ls))) && symbolp(head(ls))) { symbol_to_string(head(ls)) } else { None }) });
                        if (!(al_eq(mode, sym("tail")))) {
                            xa_air_l_infer_retcnt_loop(s3, fn_ret_map, has_mv, max_cnt)
                        } else {
                            let rc = xa_air_l_infer_call_retcnt(lhn, env, fn_ret_map);
                            if (rc < 0) {
                                -1
                            } else if (rc == 1) {
                                xa_air_l_infer_retcnt_loop(s3, fn_ret_map, has_mv, (if (max_cnt < 1) { 1 } else { max_cnt }))
                            } else {
                                xa_air_l_infer_retcnt_loop(s3, fn_ret_map, true, (if (rc > max_cnt) { rc } else { max_cnt }))
                            }
                        }
                    }
                }
            } else {
                let s1 = if al_truthy(&(in_catch)) {
                    xa_air_l_push_all_mode(args, sym("scan-ret"), env, true, rem)
                } else {
                    rem
                };
                let rc = xa_air_l_infer_call_retcnt_args(hn, args, env, fn_ret_map);
                let bn = (if al_truthy(&(xa_bi_alias_p(hn))) { xa_bi_name(hn) } else { hn });
                if (al_truthy(&(in_catch)) &&
                    ((rc < 0) ||
                        al_truthy(&(xa_air_l_retcnt_has_p(hn, fn_ret_map))) ||
                        (bn == "funcall") ||
                        (bn == "apply"))) {
                    -1
                } else if (!(al_eq(mode, sym("tail")))) {
                    xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, max_cnt)
                } else if (rc < 0) {
                    -1
                } else if (rc == 1) {
                    xa_air_l_infer_retcnt_loop(s1, fn_ret_map, has_mv, (if (max_cnt < 1) { 1 } else { max_cnt }))
                } else {
                    xa_air_l_infer_retcnt_loop(s1, fn_ret_map, true, (if (rc > max_cnt) { rc } else { max_cnt }))
                }
            }
        }
    }
}

/// Seed a lexical shadowing set with parameter names from either string names or `(name ...)` descriptors.
pub fn xa_air_l_seed_param_names_set(params: Val, m: Val) -> Val {
    if params.is_none() {
        m
    } else {
        let it = head(params);
        xa_air_l_seed_param_names_set(tail(params), xa_sb_put((if stringp(it) { it } else { nth(0, it) }), true, m))
    }
}

/// Infer the return-value arity of a single expression in tail position.
pub fn xa_air_l_infer_expr_retcnt(expr: Val, env: Val, fn_ret_map: Val) -> Val {
    xa_air_l_infer_retcnt_loop(vec![vec![sym("tail"), expr, env, None]], fn_ret_map, None, 0)
}

/// Infer the return-value arity of a function or lambda from its tail body expression and parameter shadowing set.
pub fn xa_air_l_infer_fn_retcnt(body: Val, params: Val, fn_ret_map: Val) -> Val {
    let last_b = head(reverse(body));
    let env0 = xa_air_l_seed_param_names_set(params, HashMap::new());
    xa_air_l_infer_expr_retcnt(last_b, env0, fn_ret_map)
}

/// Initialize the function return-count map from parsed top-level definition records.
pub fn xa_air_l_fnsigs_to_retmap_defs(defs: Val, m: Val) -> Val {
    if defs.is_none() {
        m
    } else {
        let d = head(defs);
        xa_air_l_fnsigs_to_retmap_defs(tail(defs), xa_sb_put(nth(0, d), nth(2, d), m))
    }
}

/// The prefilter must admit every call the fixed-point pass could widen.
pub fn xa_air_l_call_can_mv_p(hn: Val, env: Val, mv_set: Val, fn_ret_map: Val) -> Val {
    if (!(xa_air_l_infer_call_retcnt(hn, env, fn_ret_map) == 1)) {
        true
    } else {
        if (!hn.is_none()) {
            (if (!al_truthy(&(xa_bi_alias_p(hn)))) { xa_sb_has_p(hn, mv_set) } else { None })
        } else {
            None
        }
    }
}

/// Prefilter helper checking whether a call (including `funcall`/`apply` of a candidate callee) may yield multiple values.
pub fn xa_air_l_call_can_mv_p_args(hn: Val, args: Val, env: Val, mv_set: Val, fn_ret_map: Val) -> Val {
    if (!(xa_air_l_infer_call_retcnt_args(hn, args, env, fn_ret_map) == 1)) {
        true
    } else {
        al_or(
            if (!hn.is_none()) {
                (if (!al_truthy(&(xa_bi_alias_p(hn)))) { xa_sb_has_p(hn, mv_set) } else { None })
            } else {
                None
            },
            || {
                let bn = (if ((!hn.is_none()) && al_truthy(&(xa_bi_alias_p(hn)))) { xa_bi_name(hn) } else { hn });
                if ((bn == "funcall") || (bn == "apply")) {
                    if pairp(args) {
                        if symbolp(head(args)) {
                            {
                                let tnm = symbol_to_string(head(args));
                                (if (!al_truthy(&(xa_bi_alias_p(tnm)))) { xa_sb_has_p(tnm, mv_set) } else { None })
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
        )
    }
}

/// Fast prefilter worklist checking whether an expression can return multiple values or forward a dynamic
/// multi-value tail call.
pub fn xa_air_l_expr_can_mv_loop(stk: Val, mv_set: Val, fn_ret_map: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let mode = nth(0, it);
        let e = nth(1, it);
        let env = nth(2, it);
        let in_catch = nth(3, it);
        if ((!pairp(e)) || (!al_truthy(&(xa_air_proper_list_p(e))))) {
            xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
        } else if (!symbolp(head(e))) {
            if al_eq(mode, sym("tail")) {
                true
            } else {
                if al_truthy(&(in_catch)) {
                    in_catch
                } else {
                    xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                }
            }
        } else {
            let hn = symbol_to_string(head(e));
            let args = tail(e);
            if ((hn == "quote") || (hn == "lambda") || (hn == "__xa_vec_lit")) {
                xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
            } else if ((hn == "__xa_while") ||
                (hn == "__xa_raw_f64_struct") ||
                (hn == "__xa_raw_f64_ref") ||
                (hn == "__xa_raw_i64_struct") ||
                (hn == "__xa_raw_i64_ref") ||
                (hn == "__xa_plain_vec_p") ||
                (hn == "__xa_raw_f64_struct_p") ||
                (hn == "__xa_raw_i64_struct_p") ||
                (hn == "__xa_lam_ret")) {
                xa_air_l_expr_can_mv_loop(if al_truthy(&(in_catch)) {
                    xa_air_l_push_all_mode(args, sym("scan-ret"), env, true, rem)
                } else {
                    rem
                }, mv_set, fn_ret_map)
            } else if (hn == "__xa_setq") {
                xa_air_l_expr_can_mv_loop(if (al_truthy(&(in_catch)) && pairp(tail(args))) {
                    cons(vec![sym("scan-ret"), nth(1, args), env, true], rem)
                } else {
                    rem
                }, mv_set, fn_ret_map)
            } else if (hn == "__xa_uniq") {
                xa_air_l_expr_can_mv_loop((if pairp(tail(args)) { cons(vec![mode, nth(1, args), env, in_catch], rem) } else { rem }), mv_set, fn_ret_map)
            } else if (hn == "values") {
                if (al_eq(mode, sym("tail")) && (!(xa_list_len(args) == 1))) {
                    true
                } else {
                    xa_air_l_expr_can_mv_loop(if al_truthy(&(in_catch)) {
                        xa_air_l_push_all_mode(args, sym("scan-ret"), env, true, rem)
                    } else {
                        rem
                    }, mv_set, fn_ret_map)
                }
            } else if ((hn == "progn") || (hn == "with-arena") || (hn == "and") || (hn == "or")) {
                xa_air_l_expr_can_mv_loop((if args.is_none() { rem } else { xa_air_l_push_seq_mode(args, mode, env, in_catch, rem) }), mv_set, fn_ret_map)
            } else if (hn == "catch-return") {
                if (al_eq(mode, sym("scan-ret")) || args.is_none()) {
                    xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                } else {
                    xa_air_l_expr_can_mv_loop(xa_air_l_push_seq_mode(args, sym("tail"), env, true, rem), mv_set, fn_ret_map)
                }
            } else if (hn == "return-val") {
                xa_air_l_expr_can_mv_loop(if (al_truthy(&(in_catch)) && pairp(args)) {
                    cons(vec![sym("tail"), head(args), env, true], rem)
                } else {
                    rem
                }, mv_set, fn_ret_map)
            } else if ((hn == "let") || (hn == "let*")) {
                if (args.is_none() || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                    xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                } else {
                    let seq_p = (hn == "let*");
                    let pr = xa_air_l_push_let_binds(head(args), seq_p, sym("scan-ret"), env, in_catch, rem);
                    let nenv = (if al_truthy(&(seq_p)) { head(pr) } else { xa_air_l_bind_let_names(head(args), env) });
                    let s1 = tail(pr);
                    let bdy = tail(args);
                    xa_air_l_expr_can_mv_loop((if bdy.is_none() { s1 } else { xa_air_l_push_seq_mode(bdy, mode, nenv, in_catch, s1) }), mv_set, fn_ret_map)
                }
            } else if ((hn == "mv-let") || (hn == "bind")) {
                if (args.is_none() || tail(args).is_none() || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                    xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                } else {
                    let nenv = xa_air_l_bind_sym_names(head(args), env);
                    let s1 = if al_truthy(&(in_catch)) {
                        cons(vec![sym("scan-ret"), nth(1, args), env, true], rem)
                    } else {
                        rem
                    };
                    let bdy = tail(tail(args));
                    xa_air_l_expr_can_mv_loop((if bdy.is_none() { s1 } else { xa_air_l_push_seq_mode(bdy, mode, nenv, in_catch, s1) }), mv_set, fn_ret_map)
                }
            } else if (hn == "if") {
                if tail(args).is_none() {
                    xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                } else {
                    let s1 = if al_truthy(&(in_catch)) {
                        cons(vec![sym("scan-ret"), nth(0, args), env, true], rem)
                    } else {
                        rem
                    };
                    let s2 = cons(vec![mode, nth(1, args), env, in_catch], s1);
                    let s3 = (if pairp(tail(tail(args))) { cons(vec![mode, nth(2, args), env, in_catch], s2) } else { s2 });
                    xa_air_l_expr_can_mv_loop(s3, mv_set, fn_ret_map)
                }
            } else if (hn == "cond") {
                xa_air_l_expr_can_mv_loop((if args.is_none() { rem } else { xa_air_l_push_cond_clauses(args, mode, env, in_catch, rem) }), mv_set, fn_ret_map)
            } else if (hn == "case") {
                if args.is_none() {
                    xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                } else {
                    let s1 = if al_truthy(&(in_catch)) {
                        cons(vec![sym("scan-ret"), head(args), env, true], rem)
                    } else {
                        rem
                    };
                    let cr = xa_air_l_push_case_clauses(tail(args), mode, env, in_catch, s1, None);
                    xa_air_l_expr_can_mv_loop(tail(cr), mv_set, fn_ret_map)
                }
            } else if (hn == "->>") {
                if args.is_none() {
                    xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                } else if tail(args).is_none() {
                    xa_air_l_expr_can_mv_loop(cons(vec![mode, head(args), env, in_catch], rem), mv_set, fn_ret_map)
                } else if al_truthy(&(in_catch)) {
                    true
                } else if al_eq(mode, sym("tail")) {
                    let step = head(reverse(tail(args)));
                    let head_2 = (if pairp(step) { head(step) } else { step });
                    let lhn = (if symbolp(head_2) { symbol_to_string(head_2) } else { None });
                    al_or(
                        xa_air_l_call_can_mv_p(lhn, env, mv_set, fn_ret_map),
                        || xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                    )
                } else {
                    xa_air_l_expr_can_mv_loop(rem, mv_set, fn_ret_map)
                }
            } else {
                let bn = (if al_truthy(&(xa_bi_alias_p(hn))) { xa_bi_name(hn) } else { hn });
                al_or(
                    if al_truthy(&((if al_truthy(&(in_catch)) { in_catch } else { al_eq(mode, sym("tail")) }))) {
                        xa_air_l_call_can_mv_p_args(hn, args, env, mv_set, fn_ret_map)
                    } else {
                        None
                    },
                    || al_or(
                        if al_truthy(&(in_catch)) {
                            al_or(xa_sb_has_p(hn, fn_ret_map), || ((bn == "funcall") || (bn == "apply")))
                        } else {
                            None
                        },
                        || xa_air_l_expr_can_mv_loop(if al_truthy(&(in_catch)) {
                            xa_air_l_push_all_mode(args, sym("scan-ret"), env, true, rem)
                        } else {
                            rem
                        }, mv_set, fn_ret_map)
                    )
                )
            }
        }
    }
}

/// Collect top-level functions lacking explicit return annotations as candidates for multi-value arity widening.
pub fn xa_air_l_build_mv_cand_set(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        xa_air_l_build_mv_cand_set(tail(defs), if (al_truthy(&(nth(5, d))) || al_truthy(&(nth(8, d)))) {
            acc
        } else {
            xa_sb_put(nth(0, d), true, acc)
        })
    }
}

/// Filter unannotated definitions down to those whose bodies can potentially return multiple values.
pub fn xa_air_l_filter_mv_defs(defs: Val, mv_set: Val, fn_ret_map: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else {
        let d = head(defs);
        let is_main = nth(5, d);
        let has_ret = nth(8, d);
        if (al_truthy(&(is_main)) || al_truthy(&(has_ret))) {
            xa_air_l_filter_mv_defs(tail(defs), mv_set, fn_ret_map, acc)
        } else {
            let last_b = head(reverse(nth(4, d)));
            let env0 = xa_air_l_seed_param_names_set(nth(9, d), HashMap::new());
            let keep = xa_air_l_expr_can_mv_loop(vec![vec![sym("tail"), last_b, env0, None]], mv_set, fn_ret_map);
            xa_air_l_filter_mv_defs(tail(defs), mv_set, fn_ret_map, (if al_truthy(&(keep)) { cons(d, acc) } else { acc }))
        }
    }
}

/// Run one fixpoint pass updating inferred return counts across candidate multi-value definitions.
pub fn xa_air_l_retcnt_fp_pass(defs: Val, fn_ret_map: Val, changed: Val) -> Val {
    if defs.is_none() {
        cons(fn_ret_map, changed)
    } else {
        let d = head(defs);
        let fname = nth(0, d);
        let params = nth(9, d);
        let body = nth(4, d);
        let is_main = nth(5, d);
        let has_ret = nth(8, d);
        if (al_truthy(&(is_main)) || al_truthy(&(has_ret))) {
            xa_air_l_retcnt_fp_pass(tail(defs), fn_ret_map, changed)
        } else {
            let old_rc = xa_sb_get_val(fname, fn_ret_map);
            let new_rc = xa_air_l_infer_fn_retcnt(body, params, fn_ret_map);
            if (old_rc == new_rc) {
                xa_air_l_retcnt_fp_pass(tail(defs), fn_ret_map, changed)
            } else {
                xa_air_l_retcnt_fp_pass(tail(defs), xa_sb_put(fname, new_rc, fn_ret_map), true)
            }
        }
    }
}

/// Iterate return-count inference until fixpoint or the iteration bound is reached.
pub fn xa_air_l_retcnt_fp_loop(defs: Val, fn_ret_map: Val, iters: Val) -> Val {
    if (iters <= 0) {
        fn_ret_map
    } else {
        let res = xa_air_l_retcnt_fp_pass(defs, fn_ret_map, None);
        if tail(res).is_none() {
            head(res)
        } else {
            xa_air_l_retcnt_fp_loop(defs, head(res), al_wrap((iters - 1)))
        }
    }
}

/// Write converged return counts back into parsed definition records and the module signature table; a sig's fifth
/// element marks callees that return exactly `rc` values on every path (see `xa-air-l-exact-mv-loop`).
pub fn xa_air_l_apply_retcnt_defs(defs: Val, fn_ret_map: Val, exact_m: Val, fn_sigs: Val, acc: Val) -> Val {
    if defs.is_none() {
        vec![fn_sigs, reverse(acc)]
    } else {
        let d = head(defs);
        let fname = nth(0, d);
        let params = nth(1, d);
        let rc = xa_sb_get_val(fname, fn_ret_map);
        let caps = nth(3, d);
        let fbip = (if (xa_list_len(d) > 10) { nth(10, d) } else { None });
        let nd = xa_append_fast(
            vec![
                fname,
                params,
                rc,
                caps,
                nth(4, d),
                nth(5, d),
                nth(6, d),
                nth(7, d),
                nth(8, d),
                nth(9, d),
                fbip
            ],
            xa_air_l_def_tail(d, 11)
        );
        let nsigs = xa_sb_put(
            fname,
            vec![xa_list_len(params), rc, caps, nth(7, d), xa_sb_get_val(fname, exact_m)],
            fn_sigs
        );
        xa_air_l_apply_retcnt_defs(tail(defs), fn_ret_map, exact_m, nsigs, cons(nd, acc))
    }
}

/// Optional trailing fields of a def record from index `k` on (`kst` at 11, struct guard info at 12), or nil.
pub fn xa_air_l_def_tail(d: Val, k: Val) -> Val {
    if d.is_none() {
        None
    } else if (k <= 0) {
        d
    } else {
        xa_air_l_def_tail(tail(d), al_wrap((k - 1)))
    }
}

/// Parse a top-level `def`/`defun` form into a normalized definition record with params, return guards,
/// caps, and stripped body.
pub fn xa_air_l_parse_def(form: Val) -> Val {
    if ((!al_truthy(&(xa_air_proper_list_p(form)))) || (xa_list_len(form) < 4)) {
        xa_air_err("air-lower: malformed def form")
    } else {
        let fname = xa_air_ident_str(nth(1, form));
        let pforms = nth(2, form);
        let rest = tail(tail(tail(form)));
        if fname.is_none() {
            xa_air_err("air-lower: def name must be non-empty symbol")
        } else if (!al_truthy(&(xa_air_proper_list_p(pforms)))) {
            xa_air_err("air-lower: def params must be proper list")
        } else {
            let pr = xa_air_l_parse_params_full(pforms);
            if al_truthy(&(xa_air_err_p(pr))) {
                pr
            } else {
                let pinfo = tail(pr);
                let params = nth(0, pinfo);
                let pguards = nth(1, pinfo);
                let raw_pnames = nth(2, pinfo);
                let has_ret = if pairp(rest) {
                    (if al_truthy(&(xa_air_l_sym_eq(head(rest), "->"))) { pairp(tail(rest)) } else { None })
                } else {
                    None
                };
                let rawret = (if al_truthy(&(has_ret)) { nth(1, rest) } else { None });
                let after_ret = (if al_truthy(&(has_ret)) { tail(tail(rest)) } else { rest });
                let has_cap = if pairp(after_ret) {
                    if pairp(tail(after_ret)) {
                        al_or(
                            xa_air_l_bang_sym_p(head(after_ret)),
                            || (if pairp(head(after_ret)) { xa_air_l_bang_sym_p(head(head(after_ret))) } else { None })
                        )
                    } else {
                        None
                    }
                } else {
                    None
                };
                let cr = (if al_truthy(&(has_cap)) { xa_air_l_parse_caps(head(after_ret)) } else { xa_air_ok(0) });
                let body0 = (if al_truthy(&(has_cap)) { tail(after_ret) } else { after_ret });
                let body = xa_air_l_strip_contracts(body0);
                if al_truthy(&(xa_air_err_p(cr))) {
                    cr
                } else if (xa_list_len(params) > 1030) {
                    xa_air_err(concat("air-lower: Too many function parameters (max 1030) in ", fname))
                } else if body.is_none() {
                    xa_air_err(concat("air-lower: empty body in ", fname))
                } else {
                    let retcnt = (if al_truthy(&(has_ret)) { xa_air_l_ret_count_from_type(rawret) } else { 1 });
                    let rguards = (if al_truthy(&(has_ret)) { xa_air_l_ret_guards_from_type(rawret) } else { None });
                    if (retcnt > 8) {
                        xa_air_err("values: more than 8 return values not supported")
                    } else {
                        xa_air_ok(vec![fname, params, retcnt, tail(cr), body, None, pguards, rguards, has_ret, raw_pnames])
                    }
                }
            }
        }
    }
}

/// Run the multi-value prefilter and fixpoint return-arity inference across all module definitions, then find the
/// exact multi-value functions. Imported signatures (`sigs0` entries no local def overrides, e.g. XAO externs whose
/// dynamic -1 count is unknown) seed the map so a local tail call to them widens the caller exactly as a funcall does.
pub fn xa_air_l_resolve_retcnts(defs0: Val, sigs0: Val) -> Val {
    let rm0 = xa_air_l_fnsigs_to_retmap_defs(defs0, xa_air_l_fnsigs_to_retmap(sigs0));
    let mv_set = xa_air_l_build_mv_cand_set(defs0, HashMap::new());
    let mv_defs = xa_air_l_filter_mv_defs(defs0, mv_set, rm0, None);
    let rm1 = if mv_defs.is_none() {
        rm0
    } else {
        xa_air_l_retcnt_fp_loop(mv_defs, rm0, al_wrap((xa_list_len(mv_defs) + 2)))
    };
    let ex0 = xa_air_l_exact_cands(mv_defs, rm1, HashMap::new());
    let ex1 = if (ex0.len() == 0) {
        ex0
    } else {
        xa_air_l_exact_fp_loop(mv_defs, rm1, sigs0, ex0, al_wrap((xa_list_len(mv_defs) + 2)))
    };
    xa_air_l_apply_retcnt_defs(defs0, rm1, ex1, sigs0, None)
}

/// Tail-position worklist: t when every path returns exactly `n` values (non-call tails pad to `n`; tail calls must hit an
/// exact local function of count `n`); nil for other user/imported, closure, funcall/apply, `->>` or catch tails.
pub fn xa_air_l_exact_mv_loop(stk: Val, n: Val, fn_ret_map: Val, sigs: Val, exact_m: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = nth(1, it);
        let env = nth(2, it);
        if (!pairp(e)) {
            xa_air_l_exact_mv_loop(rem, n, fn_ret_map, sigs, exact_m)
        } else if ((!al_truthy(&(xa_air_proper_list_p(e)))) || (!symbolp(head(e)))) {
            None
        } else {
            let hn = symbol_to_string(head(e));
            let args = tail(e);
            if ((hn == "quote") ||
                (hn == "lambda") ||
                (hn == "values") ||
                (hn == "__xa_vec_lit") ||
                (hn == "__xa_while") ||
                (hn == "__xa_setq") ||
                (hn == "__xa_raw_f64_struct") ||
                (hn == "__xa_raw_f64_ref") ||
                (hn == "__xa_raw_i64_struct") ||
                (hn == "__xa_raw_i64_ref") ||
                (hn == "__xa_plain_vec_p") ||
                (hn == "__xa_raw_f64_struct_p") ||
                (hn == "__xa_raw_i64_struct_p") ||
                (hn == "__xa_lam_ret")) {
                xa_air_l_exact_mv_loop(rem, n, fn_ret_map, sigs, exact_m)
            } else if (hn == "__xa_uniq") {
                xa_air_l_exact_mv_loop((if pairp(tail(args)) { cons(vec![sym("tail"), nth(1, args), env, None], rem) } else { rem }), n, fn_ret_map, sigs, exact_m)
            } else if ((hn == "catch-return") || (hn == "return-val") || (hn == "->>")) {
                None
            } else if ((hn == "progn") || (hn == "with-arena") || (hn == "and") || (hn == "or")) {
                xa_air_l_exact_mv_loop(xa_air_l_push_seq_mode(args, sym("tail"), env, None, rem), n, fn_ret_map, sigs, exact_m)
            } else if ((hn == "let") || (hn == "let*")) {
                if (args.is_none() || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                    None
                } else {
                    xa_air_l_exact_mv_loop(xa_air_l_push_seq_mode(tail(args), sym("tail"), xa_air_l_bind_let_names(head(args), env), None, rem), n, fn_ret_map, sigs, exact_m)
                }
            } else if ((hn == "mv-let") || (hn == "bind")) {
                if (args.is_none() || tail(args).is_none() || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                    None
                } else {
                    xa_air_l_exact_mv_loop(xa_air_l_push_seq_mode(tail(tail(args)), sym("tail"), xa_air_l_bind_sym_names(head(args), env), None, rem), n, fn_ret_map, sigs, exact_m)
                }
            } else if (hn == "if") {
                let s1 = (if pairp(tail(args)) { cons(vec![sym("tail"), nth(1, args), env, None], rem) } else { rem });
                let s2 = if (pairp(tail(args)) && pairp(tail(tail(args)))) {
                    cons(vec![sym("tail"), nth(2, args), env, None], s1)
                } else {
                    s1
                };
                xa_air_l_exact_mv_loop(s2, n, fn_ret_map, sigs, exact_m)
            } else if (hn == "cond") {
                xa_air_l_exact_mv_loop(xa_air_l_push_cond_clauses(args, sym("tail"), env, None, rem), n, fn_ret_map, sigs, exact_m)
            } else if (hn == "case") {
                if args.is_none() {
                    xa_air_l_exact_mv_loop(rem, n, fn_ret_map, sigs, exact_m)
                } else {
                    xa_air_l_exact_mv_loop(tail(xa_air_l_push_case_clauses(tail(args), sym("tail"), env, None, rem, None)), n, fn_ret_map, sigs, exact_m)
                }
            } else {
                let alias_p = xa_bi_alias_p(hn);
                let bn = (if al_truthy(&(alias_p)) { xa_bi_name(hn) } else { hn });
                if ((!al_truthy(&(alias_p))) && al_truthy(&(xa_sb_has_p(hn, env)))) {
                    None
                } else if ((!al_truthy(&(alias_p))) &&
                    (al_truthy(&(xa_sb_has_p(hn, fn_ret_map))) || al_truthy(&(xa_sb_has_p(hn, sigs))))) {
                    if (al_truthy(&(xa_sb_get_val(hn, exact_m))) && (xa_sb_get_val(hn, fn_ret_map) == n)) {
                        xa_air_l_exact_mv_loop(rem, n, fn_ret_map, sigs, exact_m)
                    } else {
                        None
                    }
                } else if ((bn == "funcall") || (bn == "apply")) {
                    None
                } else {
                    xa_air_l_exact_mv_loop(rem, n, fn_ret_map, sigs, exact_m)
                }
            }
        }
    }
}

/// Optimistic exact-MV candidates: unannotated non-entry definitions whose inferred return count is >= 2.
pub fn xa_air_l_exact_cands(defs: Val, fn_ret_map: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        let rc = xa_sb_get_val(nth(0, d), fn_ret_map);
        xa_air_l_exact_cands(tail(defs), fn_ret_map, if (numberp(rc) && (rc >= 2) && (!(al_truthy(&(nth(5, d))))) && (!(al_truthy(&(nth(8, d)))))) {
            xa_sb_put(nth(0, d), true, acc)
        } else {
            acc
        })
    }
}

/// One pass dropping candidates that have an inexact tail position under the current exact set.
pub fn xa_air_l_exact_fp_pass(defs: Val, fn_ret_map: Val, sigs: Val, exact_m: Val, changed: Val) -> Val {
    if defs.is_none() {
        cons(exact_m, changed)
    } else {
        let d = head(defs);
        let fname = nth(0, d);
        if (!(al_truthy(&(xa_sb_get_val(fname, exact_m))))) {
            xa_air_l_exact_fp_pass(tail(defs), fn_ret_map, sigs, exact_m, changed)
        } else {
            let n = xa_sb_get_val(fname, fn_ret_map);
            let env0 = xa_air_l_seed_param_names_set(nth(9, d), HashMap::new());
            let ok = xa_air_l_exact_mv_loop(vec![vec![sym("tail"), head(reverse(nth(4, d))), env0, None]], n, fn_ret_map, sigs, exact_m);
            if al_truthy(&(ok)) {
                xa_air_l_exact_fp_pass(tail(defs), fn_ret_map, sigs, exact_m, changed)
            } else {
                xa_air_l_exact_fp_pass(tail(defs), fn_ret_map, sigs, xa_sb_put(fname, None, exact_m), true)
            }
        }
    }
}

/// Iterate the exact-MV pass to its greatest fixpoint (a non-converged bound falls back to no exact functions).
pub fn xa_air_l_exact_fp_loop(defs: Val, fn_ret_map: Val, sigs: Val, exact_m: Val, iters: Val) -> Val {
    if (iters <= 0) {
        HashMap::new()
    } else {
        let res = xa_air_l_exact_fp_pass(defs, fn_ret_map, sigs, exact_m, None);
        if tail(res).is_none() {
            head(res)
        } else {
            xa_air_l_exact_fp_loop(defs, fn_ret_map, sigs, head(res), al_wrap((iters - 1)))
        }
    }
}

/// Partition top-level forms into function definitions and top-level statements, synthesizing the entry
/// function and resolving return arities.
pub fn xa_air_l_scan_top_loop(forms: Val, fn_sigs: Val, defs_rev: Val, tops_rev: Val, top_fn_name: Val) -> Val {
    if forms.is_none() {
        let tfn = (if (stringp(top_fn_name) && (top_fn_name.len() > 0)) { top_fn_name } else { "xa_main" });
        let base_res = (if tops_rev.is_none() { xa_air_ok(vec![fn_sigs, reverse(defs_rev)]) } else { (if al_truthy(&(xa_sb_has_p(tfn, fn_sigs))) { xa_air_err(concat("air-lower: top-level expressions conflict with existing ", concat(tfn, " definition"))) } else { {
            let main_def = vec![tfn, None, 1, 0, reverse(tops_rev), true, None, None, true, None];
            let nsigs = xa_sb_put(tfn, vec![0, 1, 0], fn_sigs);
            xa_air_ok(vec![nsigs, reverse(cons(main_def, defs_rev))])
        } }) });
        if al_truthy(&(xa_air_err_p(base_res))) {
            base_res
        } else {
            xa_air_ok(xa_air_l_resolve_retcnts(nth(1, tail(base_res)), nth(0, tail(base_res))))
        }
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if pairp(f) {
            let hn = xa_air_l_head_name(f);
            if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                let dr = xa_air_l_parse_def(f);
                if al_truthy(&(xa_air_err_p(dr))) {
                    dr
                } else {
                    let d = tail(dr);
                    let fnm = nth(0, d);
                    if al_truthy(&(xa_sb_has_p(fnm, fn_sigs))) {
                        xa_air_err(concat("air-lower: duplicate function ", fnm))
                    } else {
                        let nsigs = xa_sb_put(fnm, vec![xa_list_len(nth(1, d)), nth(2, d), nth(3, d), nth(7, d)], fn_sigs);
                        xa_air_l_scan_top_loop(rem, nsigs, cons(d, defs_rev), tops_rev, top_fn_name)
                    }
                }
            } else if (hn == "extern-c") {
                let d = xa_ffi_parse_extern(f);
                let anm = xa_ffi_ext_alien_name(d);
                let csym = xa_ffi_ext_c_sym(d);
                let ps = xa_ffi_ext_params(d);
                let rty = xa_ffi_ext_ret(d);
                if al_truthy(&(xa_sb_has_p(anm, fn_sigs))) {
                    xa_air_err(concat("air-lower: duplicate function ", anm))
                } else {
                    let nsigs = xa_sb_put(
                        anm,
                        vec![xa_ffi_list_len(ps), 1, 512, None, None, None, sym("extern-c"), csym, ps, rty],
                        fn_sigs
                    );
                    xa_air_l_scan_top_loop(rem, nsigs, defs_rev, tops_rev, top_fn_name)
                }
            } else if ((hn == "export") ||
                (hn == "export-c") ||
                (hn == "module") ||
                (hn == "import") ||
                (hn == "declare")) {
                xa_air_l_scan_top_loop(rem, fn_sigs, defs_rev, tops_rev, top_fn_name)
            } else {
                xa_air_l_scan_top_loop(rem, fn_sigs, defs_rev, cons(f, tops_rev), top_fn_name)
            }
        } else {
            xa_air_l_scan_top_loop(rem, fn_sigs, defs_rev, cons(f, tops_rev), top_fn_name)
        }
    }
}

/// Verify that every `->>` pipeline step is a callable symbol or proper list and not a special form.
pub fn xa_air_l_validate_thread_steps(steps: Val) -> Val {
    if steps.is_none() {
        xa_air_ok(true)
    } else {
        let s = head(steps);
        if (symbolp(s) && (!s.is_none()) && (!(al_eq(s, true)))) {
            if al_truthy(&(xa_air_l_special_form_p(symbol_to_string(s)))) {
                xa_air_err(concat("air-lower: special form not allowed as ->> step: ", symbol_to_string(s)))
            } else {
                xa_air_l_validate_thread_steps(tail(steps))
            }
        } else if (pairp(s) && al_truthy(&(xa_air_proper_list_p(s)))) {
            if (symbolp(head(s)) && al_truthy(&(xa_air_l_special_form_p(symbol_to_string(head(s)))))) {
                xa_air_err(concat("air-lower: special form not allowed as ->> step: ", symbol_to_string(head(s))))
            } else {
                xa_air_l_validate_thread_steps(tail(steps))
            }
        } else {
            xa_air_err("air-lower: invalid ->> step")
        }
    }
}

/// Lower a `quote` datum into an `h.const` immediate or interned module data reference.
pub fn xa_air_l_quote_eval(qval: Val, st: Val) -> Val {
    if qval.is_none() {
        xa_air_l_emit_nil(st)
    } else if al_eq(qval, true) {
        xa_air_l_emit_t(st)
    } else if numberp(qval) {
        xa_air_l_emit_int(qval, st)
    } else if f64p(qval) {
        xa_air_l_emit_f64(qval, st)
    } else if stringp(qval) {
        xa_air_l_emit_str_const(qval, st)
    } else if symbolp(qval) {
        xa_air_l_emit_sym(symbol_to_string(qval), st)
    } else if vecp(qval) {
        xa_air_l_emit_vec_data_src(qval, qval, st)
    } else if pairp(qval) {
        if (al_truthy(&(xa_air_proper_list_p(qval))) &&
            symbolp(head(qval)) &&
            al_truthy(&(xa_air_l_sym_eq(head(qval), "__xa_vec_lit")))) {
            xa_air_l_emit_vec_data_src(qval, xa_air_list_to_vec(tail(qval)), st)
        } else {
            xa_air_l_emit_pair_data_src(qval, qval, st)
        }
    } else {
        xa_air_l_emit_nil(st)
    }
}

/// Builtins the lowerer expands inline rather than via a runtime `rt_clo_*` symbol. `fixnump` is the whole list:
/// direct calls lower to one `h.is fix` tag test on x86-64 and AArch64, and value-position references synthesize
/// a zero-capture pure lambda `(lambda (__xa_fp_x) (__xa_b_fixnump __xa_fp_x))` so `(map fixnump xs)` and
/// Phase 19 builtin parity work without adding a runtime template entry.
pub fn xa_air_l_inline_only_builtin_p(bnm: Val) -> Val {
    (bnm == "fixnump")
}

/// Map a single-argument type predicate builtin (e.g. `pairp`, `f64p`) to its AIR `h.is` kind name. `fixnump`
/// and the compiler-synthesized `__xa_fixp` (user code cannot name `__xa_` operators) share the one-op `fix`
/// tag test, so `fixnump` needs no runtime routine and no x86-64 template entry of its own.
pub fn xa_air_l_pred_kind(hn: Val) -> Val {
    if (hn == "pairp") {
        "pair"
    } else if (hn == "stringp") {
        "string"
    } else if (hn == "symbolp") {
        "symbol"
    } else if (hn == "vecp") {
        "vec"
    } else if (hn == "f64p") {
        "f64"
    } else if (hn == "mapp") {
        "map"
    } else if (hn == "pidp") {
        "pid"
    } else if (hn == "slicep") {
        "slice"
    } else if (hn == "strbufp") {
        "strbuf"
    } else if (hn == "functionp") {
        "closure"
    } else if (hn == "i64-vecp") {
        "i64-vec"
    } else if (hn == "f64-vecp") {
        "f64-vec"
    } else if (hn == "f32-vecp") {
        "f32-vec"
    } else if (hn == "i32-vecp") {
        "i32-vec"
    } else if (hn == "u8-vecp") {
        "u8-vec"
    } else if (hn == "futurep") {
        "future"
    } else if ((hn == "fixnump") || (hn == "__xa_fixp")) {
        "fix"
    } else {
        None
    }
}

/// Map a binary comparison builtin (generic, fixnum, `eq`, `equal`) to its AIR-H `b1`-producing opcode.
pub fn xa_air_l_cmp_op(hn: String) -> Val {
    if (hn == "<") {
        "h.lt"
    } else if (hn == "<=") {
        "h.le"
    } else if (hn == ">") {
        "h.gt"
    } else if ((hn == ">=") || (hn == "__xa_contract_nonnegative")) {
        "h.ge"
    } else if (hn == "=") {
        "h.num.eq"
    } else if (hn == "fx<") {
        "h.fx.lt"
    } else if (hn == "fx<=") {
        "h.fx.le"
    } else if (hn == "fx>") {
        "h.fx.gt"
    } else if (hn == "fx>=") {
        "h.fx.ge"
    } else if (hn == "fx=") {
        "h.fx.eq"
    } else if (hn == "eq") {
        "h.eq"
    } else if (hn == "equal") {
        "h.equal"
    } else {
        None
    }
}

/// Map a unary structural builtin (`car`, `cdr`, `vec-len`, `string-length`) to its AIR-H opcode.
pub fn xa_air_l_unary_h_op(hn: String) -> Val {
    if (hn == "car") {
        "h.car"
    } else if (hn == "cdr") {
        "h.cdr"
    } else if (hn == "vec-len") {
        "h.vec.len"
    } else if (hn == "string-length") {
        "h.str.len"
    } else {
        None
    }
}

/// Expand 2-deep cons accessors (`cadr`, `cddr`, `caar`, `cdar`) into ordered pairs of `h.car`/`h.cdr` opcodes.
pub fn xa_air_l_compound_pair_ops(hn: String) -> Val {
    if (hn == "cadr") {
        cons("h.cdr", "h.car")
    } else if (hn == "cddr") {
        cons("h.cdr", "h.cdr")
    } else if (hn == "caar") {
        cons("h.car", "h.car")
    } else if (hn == "cdar") {
        cons("h.car", "h.cdr")
    } else {
        None
    }
}

/// Map a binary fixnum, pair, vector, string-byte, or map builtin to its AIR-H opcode.
pub fn xa_air_l_binary_h_op(hn: String) -> Val {
    if (hn == "fx+") {
        "h.fx.add"
    } else if (hn == "fx*") {
        "h.fx.mul"
    } else if (hn == "fx/") {
        "h.fx.div"
    } else if (hn == "fxmod") {
        "h.fx.mod"
    } else if (hn == "fxand") {
        "h.fx.and"
    } else if (hn == "fxor") {
        "h.fx.or"
    } else if (hn == "fxxor") {
        "h.fx.xor"
    } else if (hn == "fxshl") {
        "h.fx.shl"
    } else if (hn == "fxshr") {
        "h.fx.shr"
    } else if (hn == "cons") {
        "h.cons"
    } else if (hn == "mod") {
        "h.mod"
    } else if (hn == "vec-ref") {
        "h.vec.ref"
    } else if ((hn == "char-code-at") || (hn == "byte")) {
        "h.str.byte"
    } else if ((hn == "get") || (hn == "map-get")) {
        "h.map.get"
    } else {
        None
    }
}

/// Map a ternary container update builtin (`vec-set`, `map-put`) to its AIR-H opcode.
pub fn xa_air_l_ternary_h_op(hn: Val) -> Val {
    if (hn == "vec-set") {
        "h.vec.set"
    } else if (hn == "map-put") {
        "h.map.put"
    } else {
        None
    }
}

/// Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte `< 109` (`_`..`l`), else nil.
pub fn xa_air_l_rt_builtin_lo(hn: Val) -> Val {
    if (hn == "len") {
        vec![1, 1, "rt_b_len", None]
    } else if (hn == "length") {
        vec![1, 1, "rt_b_length", None]
    } else if (hn == "at") {
        vec![2, 2, "rt_b_at", None]
    } else if (hn == "elt") {
        vec![2, 2, "rt_b_elt", None]
    } else if (hn == "append") {
        vec![0, -1, "rt_b_append", None]
    } else if (hn == "assoc") {
        vec![2, 2, "rt_b_assoc", None]
    } else if (hn == "del") {
        vec![2, 2, "rt_b_map_del", None]
    } else if (hn == "has") {
        vec![2, 2, "rt_b_map_has", None]
    } else if (hn == "apply") {
        vec![2, -1, "rt_b_apply", "dyn"]
    } else if (hn == "funcall") {
        vec![1, -1, "rt_b_funcall", "dyn"]
    } else if (hn == "char-code") {
        vec![1, 1, "rt_b_char_code", None]
    } else if (hn == "int") {
        vec![1, 1, "rt_b_int", None]
    } else if (hn == "f64") {
        vec![1, 1, "rt_b_f64", None]
    } else if (hn == "f64->int") {
        vec![1, 1, "rt_b_f64_to_int", None]
    } else if (hn == "f64->str") {
        vec![1, 1, "rt_b_f64_to_str", None]
    } else if (hn == "f64+") {
        vec![2, 2, "rt_b_f64_add", None]
    } else if (hn == "f64-") {
        vec![2, 2, "rt_b_f64_sub", None]
    } else if (hn == "f64*") {
        vec![2, 2, "rt_b_f64_mul", None]
    } else if (hn == "f64/") {
        vec![2, 2, "rt_b_f64_div", None]
    } else if (hn == "f64sqrt") {
        vec![1, 1, "rt_b_f64_sqrt", None]
    } else if (hn == "f64<") {
        vec![2, 2, "rt_b_f64_lt", None]
    } else if (hn == "f64>") {
        vec![2, 2, "rt_b_f64_gt", None]
    } else if (hn == "f64=") {
        vec![2, 2, "rt_b_f64_eq", None]
    } else if (hn == "format-sexp") {
        vec![1, 1, "rt_b_format_sexp", None]
    } else if (hn == "ffi-ptr-add") {
        vec![2, 2, "rt_ffi_ptr_add", "ffi"]
    } else if (hn == "ffi-read-bytes") {
        vec![2, 2, "rt_ffi_read_bytes", "ffi"]
    } else if (hn == "ffi-write-bytes") {
        vec![3, 3, "rt_ffi_write_bytes", "ffi"]
    } else if (hn == "ffi-read-str") {
        vec![2, 2, "rt_ffi_read_str", "ffi"]
    } else if (hn == "ffi-read-cstr") {
        vec![2, 2, "rt_ffi_read_cstr", "ffi"]
    } else if (hn == "ffi-read-i64") {
        vec![2, 2, "rt_ffi_read_i64", "ffi"]
    } else if (hn == "ffi-write-i64") {
        vec![3, 3, "rt_ffi_write_i64", "ffi"]
    } else if (hn == "ffi-read-f64") {
        vec![2, 2, "rt_ffi_read_f64", "ffi"]
    } else if (hn == "ffi-write-f64") {
        vec![3, 3, "rt_ffi_write_f64", "ffi"]
    } else if (hn == "ffi-alloc-buf") {
        vec![1, 1, "rt_ffi_alloc_buf", "ffi"]
    } else if (hn == "ffi-free-buf") {
        vec![2, 2, "rt_ffi_free_buf", "ffi"]
    } else if (hn == "ffi-read-u8") {
        vec![2, 2, "rt_ffi_read_u8", "ffi"]
    } else if (hn == "ffi-write-u8") {
        vec![3, 3, "rt_ffi_write_u8", "ffi"]
    } else if (hn == "ffi-memcpy") {
        vec![3, 3, "rt_ffi_memcpy", "ffi"]
    } else if (hn == "ffi-memset") {
        vec![3, 3, "rt_ffi_memset", "ffi"]
    } else if (hn == "ffi-find-json-special") {
        vec![3, 3, "rt_ffi_find_json_special", "ffi"]
    } else if (hn == "ffi-skip-json-ws") {
        vec![3, 3, "rt_ffi_skip_json_ws", "ffi"]
    } else if (hn == "ffi-span-eq") {
        vec![3, 3, "rt_ffi_span_eq", "ffi"]
    } else if (hn == "ffi-copy-at") {
        vec![5, 5, "rt_ffi_copy_at", "ffi"]
    } else if (hn == "ffi-scan-copy-json-str") {
        vec![6, 6, "rt_ffi_scan_copy_json_str", "ffi"]
    } else if (hn == "ffi-parse-i64-to") {
        vec![5, 5, "rt_ffi_parse_i64_to", "ffi"]
    } else if (hn == "ffi-parse-f64-to") {
        vec![5, 5, "rt_ffi_parse_f64_to", "ffi"]
    } else if (hn == "ffi-read-f64-vec") {
        vec![2, 2, "rt_ffi_read_f64_vec", "ffi"]
    } else if (hn == "ffi-read-f64-vec-into!") {
        vec![3, 3, "rt_ffi_read_f64_vec_into", "ffi"]
    } else if (hn == "ffi-write-f64-vec") {
        vec![3, 3, "rt_ffi_write_f64_vec", "ffi"]
    } else if (hn == "ffi-read-i64-vec") {
        vec![2, 2, "rt_ffi_read_i64_vec", "ffi"]
    } else if (hn == "ffi-write-i64-vec") {
        vec![3, 3, "rt_ffi_write_i64_vec", "ffi"]
    } else if (hn == "ffi-f64-dot-ptr") {
        vec![3, 3, "rt_ffi_f64_dot_ptr", "ffi"]
    } else if (hn == "ffi-f64-dot-norm-ptr") {
        vec![3, 3, "rt_ffi_f64_dot_norm_ptr", "ffi"]
    } else if (hn == "cli-args") {
        vec![0, 0, "rt_b_cli_args", "io"]
    } else if (hn == "append-file") {
        vec![2, 2, "rt_b_append_file", "fs-rw"]
    } else if (hn == "fd-open") {
        vec![3, 3, "rt_b_fd_open", "fs-rw"]
    } else if (hn == "fd-close") {
        vec![1, 1, "rt_b_fd_close", "fs-rw"]
    } else if (hn == "fd-size") {
        vec![1, 1, "rt_b_fd_size", "fs-ro"]
    } else if (hn == "fd-pread") {
        vec![3, 3, "rt_b_fd_pread", "fs-ro"]
    } else if (hn == "fd-pwrite") {
        vec![3, 3, "rt_b_fd_pwrite", "fs-rw"]
    } else if (hn == "fd-write-append") {
        vec![2, 2, "rt_b_fd_write_append", "fs-rw"]
    } else if (hn == "fd-pread-u8") {
        vec![3, 3, "rt_b_fd_pread_u8", "fs-ro"]
    } else if (hn == "fd-pwrite-u8") {
        vec![5, 5, "rt_b_fd_pwrite_u8", "fs-rw"]
    } else if (hn == "fd-fdatasync") {
        vec![1, 1, "rt_b_fd_fdatasync", "fs-rw"]
    } else if (hn == "fd-ftruncate") {
        vec![2, 2, "rt_b_fd_ftruncate", "fs-rw"]
    } else if (hn == "fd-fsync-dir") {
        vec![1, 1, "rt_b_fd_fsync_dir", "fs-rw"]
    } else if (hn == "fd-flock") {
        vec![2, 2, "rt_b_fd_flock", "fs-rw"]
    } else if (hn == "fd-mmap-ro") {
        vec![3, 3, "rt_b_fd_mmap_ro", "fs-ro"]
    } else if (hn == "fd-munmap") {
        vec![1, 1, "rt_b_fd_munmap", "fs-ro"]
    } else if (hn == "fd-mmap-len") {
        vec![1, 1, "rt_b_fd_mmap_len", "fs-ro"]
    } else if (hn == "fd-mmap-read-u8") {
        vec![3, 3, "rt_b_fd_mmap_read_u8", "fs-ro"]
    } else if (hn == "fd-mmap-read-i64") {
        vec![2, 2, "rt_b_fd_mmap_read_i64", "fs-ro"]
    } else if (hn == "fd-mmap-read-i64-vec") {
        vec![3, 3, "rt_b_fd_mmap_read_i64_vec", "fs-ro"]
    } else if (hn == "fd-mmap-read-f64-vec") {
        vec![3, 3, "rt_b_fd_mmap_read_f64_vec", "fs-ro"]
    } else if (hn == "__xa_b_f64") {
        vec![1, 1, "rt_b_f64", None]
    } else if (hn == "__xa_slice_chk") {
        vec![3, 3, "rt_slice_chk", None]
    } else if (hn == "__xa_str_range_to_str") {
        vec![3, 3, "rt_str_range_to_str", None]
    } else if (hn == "__xa_str_range_to_sym") {
        vec![3, 3, "rt_str_range_to_sym", None]
    } else if (hn == "__xa_map_get_str_range") {
        vec![4, 4, "rt_map_get_str_range", None]
    } else if (hn == "__xa_str_range_eq") {
        vec![4, 4, "rt_str_range_eq", None]
    } else {
        None
    }
}

/// Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte in `109..114` (`m`..`r`), else nil.
pub fn xa_air_l_rt_builtin_mid(hn: Val) -> Val {
    if (hn == "nth") {
        vec![2, 2, "rt_b_nth", None]
    } else if (hn == "put") {
        vec![3, 3, "rt_b_put", None]
    } else if (hn == "reverse") {
        vec![1, 1, "rt_b_reverse", None]
    } else if (hn == "member") {
        vec![2, 2, "rt_b_member", None]
    } else if (hn == "make-map") {
        vec![0, 0, "rt_b_make_map", None]
    } else if (hn == "map-has") {
        vec![2, 2, "rt_b_map_has", None]
    } else if (hn == "map-del") {
        vec![2, 2, "rt_b_map_del", None]
    } else if (hn == "map-len") {
        vec![1, 1, "rt_b_map_len", None]
    } else if (hn == "map-keys") {
        vec![1, 1, "rt_b_map_keys", None]
    } else if (hn == "map-from-pairs") {
        vec![1, 1, "rt_b_map_from_pairs", None]
    } else if (hn == "map-merge") {
        vec![2, 2, "rt_b_map_merge", None]
    } else if (hn == "number-to-string") {
        vec![1, 1, "rt_b_number_to_string", None]
    } else if (hn == "numberp") {
        vec![1, 1, "rt_b_numberp", None]
    } else if (hn == "parse-lisp") {
        vec![1, 1, "rt_b_parse_lisp", None]
    } else if (hn == "print") {
        vec![0, -1, "rt_b_print", "io"]
    } else if (hn == "print-err") {
        vec![0, -1, "rt_b_print_err", "io"]
    } else if (hn == "read-line") {
        vec![0, 0, "rt_b_read_line", "io"]
    } else if (hn == "proc-spawn") {
        vec![1, 1, "rt_b_proc_spawn", "exec"]
    } else if (hn == "proc-write") {
        vec![2, 2, "rt_b_proc_write", "exec"]
    } else if (hn == "proc-read-line") {
        vec![1, 1, "rt_b_proc_read_line", "exec"]
    } else if (hn == "proc-wait") {
        vec![1, 1, "rt_b_proc_wait", "exec"]
    } else if (hn == "read-file") {
        vec![1, 1, "rt_b_read_file", "fs-ro"]
    } else {
        None
    }
}

/// Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte `>= 115` (`s`..`z`), else nil.
pub fn xa_air_l_rt_builtin_hi(hn: Val) -> Val {
    if (hn == "str") {
        vec![1, 1, "rt_b_str", None]
    } else if (hn == "sym") {
        vec![1, 1, "rt_b_sym", None]
    } else if ((hn == "sub") || (hn == "substring")) {
        vec![3, 3, "rt_b_substring", None]
    } else if (hn == "symbol-to-string") {
        vec![1, 1, "rt_b_symbol_to_string", None]
    } else if (hn == "string-downcase") {
        vec![1, 1, "rt_b_string_downcase", None]
    } else if (hn == "string-to-symbol") {
        vec![1, 1, "rt_b_string_to_symbol", None]
    } else if (hn == "string-to-number") {
        vec![1, 1, "rt_b_string_to_number", None]
    } else if (hn == "string-ref") {
        vec![2, 2, "rt_b_string_ref", None]
    } else if (hn == "string-find") {
        vec![3, 3, "rt_b_string_find", None]
    } else if (hn == "string-eq-at") {
        vec![3, 3, "rt_b_string_eq_at", None]
    } else if (hn == "string-join") {
        vec![2, 2, "rt_b_string_join", None]
    } else if (hn == "sha256") {
        vec![1, 1, "rt_b_sha256", None]
    } else if (hn == "sys-argv") {
        vec![0, 0, "rt_b_sys_argv", "io"]
    } else if (hn == "sys-time-ns") {
        vec![0, 0, "rt_b_sys_time_ns", "io"]
    } else if (hn == "sys-random-bytes") {
        vec![1, 1, "rt_b_sys_random_bytes", "fs-ro"]
    } else if (hn == "sys-fd-read-ptr") {
        vec![3, 3, "rt_b_sys_fd_read_ptr", "io+ffi"]
    } else if (hn == "sys-fd-read-exact-ptr") {
        vec![3, 3, "rt_b_sys_fd_read_exact_ptr", "io+ffi"]
    } else if (hn == "sys-fd-write-ptr") {
        vec![3, 3, "rt_b_sys_fd_write_ptr", "io+ffi"]
    } else if (hn == "sys-fd-read-bytes") {
        vec![2, 2, "rt_b_sys_fd_read_bytes", "io+fs-ro"]
    } else if (hn == "sys-fd-write-bytes") {
        vec![4, 4, "rt_b_sys_fd_write_bytes", "io+fs-rw"]
    } else if (hn == "write-file") {
        vec![2, 2, "rt_b_write_file", "fs-rw"]
    } else if (hn == "write-stdout") {
        vec![1, 1, "rt_b_write_stdout", "io"]
    } else if (hn == "xa-try") {
        vec![1, 1, "rt_b_xa_try", "try"]
    } else if (hn == "uring-probe") {
        vec![0, 0, "rt_b_uring_probe", "fs-ro"]
    } else if (hn == "uring-batch-pwrite-sync") {
        vec![4, 4, "rt_b_uring_batch_pwrite_sync", "fs-rw"]
    } else if (hn == "uring-batch-pread-u8") {
        vec![3, 3, "rt_b_uring_batch_pread_u8", "fs-ro"]
    } else {
        None
    }
}

/// Returns `(list min-args max-args rt-name cap-or-nil)` or nil, dispatched by first character before general fallback.
pub fn xa_air_l_rt_builtin(hn: Val) -> Val {
    let c0 = (if (stringp(hn) && (hn.len() > 0)) { al_at(hn, 0) } else { 0 });
    let hit = (if (c0 < 109) { xa_air_l_rt_builtin_lo(hn) } else { (if (c0 < 115) { xa_air_l_rt_builtin_mid(hn) } else { xa_air_l_rt_builtin_hi(hn) }) });
    if (!hit.is_none()) {
        hit
    } else {
        let bi = xa_builtin_info(hn);
        if bi.is_none() {
            None
        } else {
            let ar = nth(0, bi);
            let rt = nth(1, bi);
            let rng = xa_builtin_arity_range(hn, ar);
            let cap = xa_op_required_cap(hn);
            vec![head(rng), tail(rng), rt, cap]
        }
    }
}

/// Left-fold a variadic arithmetic operator over evaluated SSA operands using binary AIR-H instructions.
pub fn xa_air_l_fold_binop_loop(op: Val, acc: Val, vnames: Val, st: Val) -> Val {
    if vnames.is_none() {
        cons(acc, st)
    } else {
        let r = xa_air_l_emit1("v", "val", op, vec![vec![sym("var"), acc], vec![sym("var"), head(vnames)]], st);
        xa_air_l_fold_binop_loop(op, head(r), tail(vnames), tail(r))
    }
}

/// Fold the third and later operands of a direct +, - or * call, tagging each step `(attr vfold t)` so its cold path
/// (rt_add2_fold / rt_sub2_fold / rt_mul2_fold) raises alien-eval's f64-fold diagnostic for a non-f64 operand.
pub fn xa_air_l_fold_arith_loop(op: Val, acc: Val, vnames: Val, st: Val) -> Val {
    if vnames.is_none() {
        cons(acc, st)
    } else {
        let r = xa_air_l_emit1_attrs("v", "val", op, vec![vec![sym("var"), acc], vec![sym("var"), head(vnames)]], vec![vec!["vfold", true]], st);
        xa_air_l_fold_arith_loop(op, head(r), tail(vnames), tail(r))
    }
}

/// Left-fold a direct 2+ operand +, - or *: the first binary step is a plain AIR-H op (so (+ 1.5 2) still raises
/// "Expected integer") and every later step continues the fold through xa-air-l-fold-arith-loop.
pub fn xa_air_l_fold_arith(op: Val, vnames: Val, st: Val) -> Val {
    let r = xa_air_l_emit1("v", "val", op, vec![vec![sym("var"), head(vnames)], vec![sym("var"), head(tail(vnames))]], st);
    xa_air_l_fold_arith_loop(op, head(r), tail(tail(vnames)), tail(r))
}

/// Right-fold reversed evaluated element SSA values into a linked list via `h.cons` instructions.
pub fn xa_air_l_build_list_loop(rev_vs: Val, tail_v: Val, st: Val) -> Val {
    if rev_vs.is_none() {
        cons(tail_v, st)
    } else {
        let r = xa_air_l_emit1("p", "val", "h.cons", vec![vec![sym("var"), head(rev_vs)], vec![sym("var"), tail_v]], st);
        xa_air_l_build_list_loop(tail(rev_vs), head(r), tail(r))
    }
}

/// Sequentially insert evaluated key/value SSA pairs into a map via `h.map.put` instructions.
pub fn xa_air_l_build_map_loop(vs: Val, cur_m: Val, st: Val) -> Val {
    if vs.is_none() {
        cons(cur_m, st)
    } else {
        let k = head(vs);
        let v = nth(1, vs);
        let r = xa_air_l_emit1("m", "val", "h.map.put", vec![vec![sym("var"), cur_m], vec![sym("var"), k], vec![sym("var"), v]], st);
        xa_air_l_build_map_loop(tail(tail(vs)), head(r), tail(r))
    }
}

/// Validate parallel `let` bindings for syntactic well-formedness and duplicate variable names.
pub fn xa_air_l_check_let_binds(bs: Val, seen: Val) -> Val {
    if bs.is_none() {
        xa_air_ok(true)
    } else {
        let bn = xa_air_l_let_bind_name(head(bs));
        if bn.is_none() {
            xa_air_err("air-lower: malformed let binding")
        } else {
            let nm = head(bn);
            if al_truthy(&(xa_sb_has_p(nm, seen))) {
                xa_air_err(concat("air-lower: duplicate let binding ", nm))
            } else {
                xa_air_l_check_let_binds(tail(bs), xa_sb_put(nm, true, seen))
            }
        }
    }
}

/// Validate `mv-let`/`bind` target variable symbols, rejecting non-symbols and duplicates.
pub fn xa_air_l_check_mv_vars(vars: Val, seen: Val) -> Val {
    if vars.is_none() {
        xa_air_ok(true)
    } else {
        let v = head(vars);
        if (!symbolp(v)) {
            xa_air_err("air-lower: mv-let/bind target must be symbol")
        } else {
            let nm = xa_air_l_var_sym_str(v);
            if nm.is_none() {
                xa_air_err("air-lower: invalid mv-let/bind variable")
            } else if al_truthy(&(xa_sb_has_p(nm, seen))) {
                xa_air_err(concat("air-lower: duplicate mv-let/bind variable ", nm))
            } else {
                xa_air_l_check_mv_vars(tail(vars), xa_sb_put(nm, true, seen))
            }
        }
    }
}

/// Resolve an environment entry to its current SSA variable name, dereferencing `(mut key)` slots via state.
pub fn xa_air_l_lookup_var(vh: Val, st: Val) -> Val {
    if (pairp(vh) && al_eq(head(vh), sym("mut"))) {
        xa_sb_get_val(nth(1, vh), xa_air_l_st_mutvals(st))
    } else {
        vh
    }
}

/// Bind a lexical variable in the environment, allocating a threaded `(mut key)` slot when the name is
/// mutated by `__xa_setq`.
pub fn xa_air_l_bind_lex(nm: Val, ssa_var: Val, env: Val, st0: Val) -> Val {
    let st = (if xa_air_l_st_fbip(st0).is_none() { st0 } else { xa_air_l_uniq_bind(st0, nm, ssa_var) });
    let sq = xa_air_l_st_setqnames(st);
    if (sq.is_none() || (xa_sb_has_p(nm, sq)).is_none()) {
        cons(xa_sb_put(nm, ssa_var, env), st)
    } else {
        let mid = xa_air_l_st_mutid(st);
        let mkey = concat(nm, concat("@", number_to_string(mid)));
        let nenv = xa_sb_put(nm, vec![sym("mut"), mkey], env);
        let st1 = xa_air_l_st_set_mut(st, xa_append_fast(xa_air_l_st_mutkeys(st), vec![mkey]), xa_sb_put(mkey, ssa_var, xa_air_l_st_mutvals(st)), al_wrap((mid + 1)));
        cons(nenv, st1)
    }
}

/// Commit all evaluated parallel `let` bindings into the lexical environment and mutable-variable state.
pub fn xa_air_l_bind_parallel_env_st(pairs: Val, env: Val, st: Val) -> Val {
    if pairs.is_none() {
        cons(env, st)
    } else {
        let p = head(pairs);
        let br = xa_air_l_bind_lex(head(p), tail(p), env, st);
        xa_air_l_bind_parallel_env_st(tail(pairs), head(br), tail(br))
    }
}

/// Bind `mv-let`/`bind` target variables to produced SSA values, threading mutable slots for `setq`-assigned names.
pub fn xa_air_l_bind_mv_env_st(vars: Val, vnames: Val, env: Val, st: Val) -> Val {
    if vars.is_none() {
        cons(env, st)
    } else {
        let nm = xa_air_l_var_sym_str(head(vars));
        if nm.is_none() {
            xa_air_l_bind_mv_env_st(tail(vars), tail(vnames), env, st)
        } else {
            let br = xa_air_l_bind_lex(nm, head(vnames), env, st);
            xa_air_l_bind_mv_env_st(tail(vars), tail(vnames), head(br), tail(br))
        }
    }
}

/// Bind a list of `(name . ssa-var)` pairs directly into an immutable lexical environment.
pub fn xa_air_l_bind_parallel_env(pairs: Val, env: Val) -> Val {
    if pairs.is_none() {
        env
    } else {
        let p = head(pairs);
        xa_air_l_bind_parallel_env(tail(pairs), xa_sb_put(head(p), tail(p), env))
    }
}

/// Bind target variable symbols to SSA value names directly into an immutable lexical environment.
pub fn xa_air_l_bind_mv_env(vars: Val, vnames: Val, env: Val) -> Val {
    if vars.is_none() {
        env
    } else {
        let nm = xa_air_l_var_sym_str(head(vars));
        if nm.is_none() {
            xa_air_l_bind_mv_env(tail(vars), tail(vnames), env)
        } else {
            xa_air_l_bind_mv_env(tail(vars), tail(vnames), xa_sb_put(nm, head(vnames), env))
        }
    }
}

/// Collect `(var <ssa>)` branch arguments for an ordered list of active mutable-variable keys.
pub fn xa_air_l_mut_blk_args_keys(mkeys: Val, mvals: Val, acc: Val) -> Val {
    if mkeys.is_none() {
        reverse(acc)
    } else {
        let mv = xa_sb_get_val(head(mkeys), mvals);
        xa_air_l_mut_blk_args_keys(tail(mkeys), mvals, cons(vec![sym("var"), (if mv.is_none() { "" } else { mv })], acc))
    }
}

/// Collect implicit branch arguments for all currently active mutable variables in state.
pub fn xa_air_l_mut_blk_args(st: Val) -> Val {
    let mkeys = xa_air_l_st_mutkeys(st);
    if mkeys.is_none() {
        None
    } else {
        xa_air_l_mut_blk_args_keys(mkeys, xa_air_l_st_mutvals(st), None)
    }
}

/// Rebind active mutable-variable keys to the fresh SSA block parameters of a newly opened block.
pub fn xa_air_l_put_mut_params(mkeys: Val, mpnames: Val, mvals: Val) -> Val {
    if (mkeys.is_none() || mpnames.is_none()) {
        mvals
    } else {
        xa_air_l_put_mut_params(tail(mkeys), tail(mpnames), xa_sb_put(head(mkeys), head(mpnames), mvals))
    }
}

/// Open a basic block and append fresh SSA block parameters for all active mutable variables.
pub fn xa_air_l_open_blk_mut(bname: Val, bparams: Val, battrs: Val, st: Val) -> Val {
    let mkeys = xa_air_l_st_mutkeys(st);
    if mkeys.is_none() {
        xa_air_l_open_blk(bname, bparams, battrs, st)
    } else {
        let vr = xa_air_l_fresh_vals_loop("mv_", xa_list_len(mkeys), st, None);
        let mpnames = head(vr);
        let st1 = tail(vr);
        let mparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(mpnames, None), None);
        let nmvals = xa_air_l_put_mut_params(mkeys, mpnames, xa_air_l_st_mutvals(st1));
        let st2 = xa_air_l_st_set_mut(st1, mkeys, nmvals, xa_air_l_st_mutid(st1));
        xa_air_l_open_blk(bname, xa_append_fast(bparams, mparams), battrs, st2)
    }
}

/// Build an unconditional `jump` terminator forwarding explicit arguments plus all active
/// mutable-variable SSA values.
pub fn xa_air_l_jump_term(target: Val, arg_vars: Val, st: Val) -> Val {
    let vargs = xa_air_l_map_vars(arg_vars, None);
    let margs = xa_air_l_mut_blk_args(st);
    xa_air_mk_term(
        "jump",
        vec![vec![sym("blk-ref"), target, (if margs.is_none() { vargs } else { xa_append_fast(vargs, margs) })]],
        None,
        None
    )
}

/// Build a conditional `br` terminator forwarding all active mutable-variable SSA values along both branches.
pub fn xa_air_l_br_term(cvar: Val, t_blk: Val, f_blk: Val, st: Val) -> Val {
    let margs = xa_air_l_mut_blk_args(st);
    xa_air_mk_term(
        "br",
        vec![vec![sym("var"), cvar], vec![sym("blk-ref"), t_blk, margs], vec![sym("blk-ref"), f_blk, margs]],
        None,
        None
    )
}

/// Emit an `h.refine` flow-sensitive type narrowing instruction at a branch target and rebind the refined variable
/// (the fixnum kind is the bare `fix` fact; every other predicate kind is a `(kind K)` fact).
pub fn xa_air_l_apply_refine(bname: Val, ref_info: Val, env: Val, st: Val) -> Val {
    if ((!ref_info.is_none()) && (bname == nth(0, ref_info))) {
        let sym_2 = nth(1, ref_info);
        let orig_v = nth(2, ref_info);
        let kind = nth(3, ref_info);
        let rr = xa_air_l_emit1(concat(sym_2, "_r"), "val", "h.refine", vec![
            vec![sym("var"), orig_v],
            vec![sym("imm-fact"), (if (kind == "fix") { "fix" } else { vec!["kind", kind] })]
        ], st);
        cons(xa_sb_put(sym_2, head(rr), env), tail(rr))
    } else {
        cons(env, st)
    }
}

/// Emit `h.check` runtime guards for each non-nil parameter guard slot on a self-tail-call edge so
/// recursive iterations enforce declared scalar parameter types identically to function entry. A descriptor
/// with no single AIR kind (the `int` union) re-enforces through the same member chain function entry uses.
pub fn xa_air_l_apply_pguards_loop(vnames: Val, pguards: Val, st: Val, acc: Val) -> Val {
    if (vnames.is_none() || pguards.is_none()) {
        cons(xa_rev_prepend(acc, vnames), st)
    } else if head(pguards).is_none() {
        xa_air_l_apply_pguards_loop(tail(vnames), tail(pguards), st, cons(head(vnames), acc))
    } else if stringp(xa_air_l_gk_expand(head(pguards))) {
        let r = xa_air_l_emit1("pg", "val", "h.check", vec![vec![sym("imm-kind"), xa_air_l_gk_expand(head(pguards))], vec![sym("var"), head(vnames)]], st);
        xa_air_l_apply_pguards_loop(tail(vnames), tail(pguards), tail(r), cons(head(r), acc))
    } else {
        let r = xa_air_l_emit_one_retguard_nonopt(head(vnames), xa_air_l_gk_expand(head(pguards)), st);
        xa_air_l_apply_pguards_loop(tail(vnames), tail(pguards), tail(r), cons(head(r), acc))
    }
}

/// Build a plain conditional `br` terminator without mutable-variable block arguments for local guard checks.
pub fn xa_air_l_emit_br_plain(cvar: Val, t_blk: Val, f_blk: Val) -> Val {
    xa_air_mk_term(
        "br",
        vec![vec![sym("var"), cvar], vec![sym("blk-ref"), t_blk, None], vec![sym("blk-ref"), f_blk, None]],
        None,
        None
    )
}

/// Branch to `bok` iff `v` is a plain tag-5 boxed vector (subtag 104 only, rejecting raw structs 120/152), else `btr`.
/// The vec-family test goes through `h.is`, whose own header read is lowered in H->L (so no AIR-H kind window
/// applies), and the subtag read is taken through an `h.refine (kind vec)` justified by that test, keeping the
/// `-5` offset in bounds for `xa-air-verify-mod` even when `v` still carries a disjoint fact such as `(kind pair)`.
pub fn xa_air_l_emit_plain_vec_guard_br(v: Val, bok: Val, btr: Val, st: Val) -> Val {
    let kr = xa_air_l_emit1("pvk", "b1", "h.is", vec![vec![sym("imm-kind"), "vec"], vec![sym("var"), v]], st);
    let bh = xa_air_l_fresh_blk("pvh_", tail(kr));
    let st1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(kr), head(bh), btr), tail(bh));
    let st2 = xa_air_l_open_blk(head(bh), None, None, st1);
    let vvr = xa_air_l_emit1("pvv", "val", "h.refine", vec![vec![sym("var"), v], vec![sym("imm-fact"), vec!["kind", "vec"]]], st2);
    let hdr = xa_air_l_emit1("pvhd", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(vvr)], vec![sym("imm-i"), -5]], tail(vvr));
    let subr = xa_air_l_emit1("pvsb", "i64", "l.and", vec![vec![sym("var"), head(hdr)], vec![sym("imm-i"), 248]], tail(hdr));
    let i104 = xa_air_l_emit1("pv104", "b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), 104]], tail(subr));
    xa_air_l_close_blk(xa_air_l_emit_br_plain(head(i104), bok, btr), tail(i104))
}

/// Mint a guard's success block, reusing the caller's block when a union member supplies one.
pub fn xa_air_l_guard_ok_blk(pfx: Val, bok0: Val, st: Val) -> Val {
    if bok0.is_none() {
        xa_air_l_fresh_blk(pfx, st)
    } else {
        cons(bok0, st)
    }
}

/// Mint a guard's failure block: the caller's next-member block for a union member, else a private trap block.
pub fn xa_air_l_guard_fail_blk(pfx: Val, bfail: Val, st: Val) -> Val {
    if bfail.is_none() {
        xa_air_l_fresh_blk(pfx, st)
    } else {
        cons(bfail, st)
    }
}

/// Close a guard emitted in trapping mode by raising `Type error` on the cold failure block and opening the
/// success block; a union member (non-nil `bfail`) leaves both blocks to the chain that owns them.
pub fn xa_air_l_finish_guard_blks(bok: Val, btr: Val, bfail: Val, st: Val) -> Val {
    if bfail.is_none() {
        let __th_1 = st;
        let __th_2 = xa_air_l_open_blk(btr, None, vec!["cold"], __th_1);
        let __th_3 = xa_air_l_close_blk(xa_air_mk_term("trap", vec![vec![sym("imm-sym"), "type"]], None, None), __th_2);
        xa_air_l_open_blk(bok, None, None, __th_3)
    } else {
        st
    }
}

/// Emit a runtime return guard validating a `(tuple ...)` plain boxed vector (subtag 104) of exact length `n`.
/// `bok0`/`bfail` are nil for a standalone guard (own success block, trap on failure) and name the chain's
/// blocks when this is one member of a `(or ...)` union guard.
pub fn xa_air_l_emit_tup_retguard(v: Val, n: Val, bok0: Val, bfail: Val, st: Val) -> Val {
    let bl = xa_air_l_fresh_blk("tgl_", st);
    let okr = xa_air_l_guard_ok_blk("tgok_", bok0, tail(bl));
    let trr = xa_air_l_guard_fail_blk("tgtr_", bfail, tail(okr));
    let bok = head(okr);
    let btr = head(trr);
    if n.is_none() {
        let __th_1 = xa_air_l_emit_plain_vec_guard_br(v, bok, btr, tail(trr));
        let __th_2 = xa_air_l_finish_guard_blks(bok, btr, bfail, __th_1);
        cons(v, __th_2)
    } else {
        let st1 = xa_air_l_emit_plain_vec_guard_br(v, head(bl), btr, tail(trr));
        let st2 = xa_air_l_open_blk(head(bl), None, None, st1);
        let vvr = xa_air_l_emit1("tgv", "val", "h.refine", vec![vec![sym("var"), v], vec![sym("imm-fact"), vec!["kind", "vec"]]], st2);
        let lnr = xa_air_l_emit1("tgln", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(vvr)], vec![sym("imm-i"), 3]], tail(vvr));
        let lck = xa_air_l_emit1("tglk", "b1", "l.eq", vec![vec![sym("var"), head(lnr)], vec![sym("imm-i"), n]], tail(lnr));
        let __th_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(lck), bok, btr), tail(lck));
        let __th_2 = xa_air_l_finish_guard_blks(bok, btr, bfail, __th_1);
        cons(head(vvr), __th_2)
    }
}

/// Emit a runtime return guard validating a Wave-T9B length-indexed typed vector (`f64-vec` .. `u8-vec`) of
/// exact length `n`: the AIR kind test, then the element count the header stores at +3. The count load runs on
/// the refined value, so its offset stays inside that kind's layout window for `xa-air-verify-mod`.
/// `bok0`/`bfail` are nil for a standalone guard and name the chain's blocks inside a `(or ...)` union guard.
pub fn xa_air_l_emit_tvec_retguard(v: Val, kind: Val, n: Val, bok0: Val, bfail: Val, st: Val) -> Val {
    let bl = xa_air_l_fresh_blk("tvl_", st);
    let okr = xa_air_l_guard_ok_blk("tvok_", bok0, tail(bl));
    let trr = xa_air_l_guard_fail_blk("tvtr_", bfail, tail(okr));
    let bok = head(okr);
    let btr = head(trr);
    let kr = xa_air_l_emit1("tvk", "b1", "h.is", vec![vec![sym("imm-kind"), kind], vec![sym("var"), v]], tail(trr));
    let st1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(kr), head(bl), btr), tail(kr));
    let st2 = xa_air_l_open_blk(head(bl), None, None, st1);
    let vvr = xa_air_l_emit1("tvv", "val", "h.refine", vec![vec![sym("var"), v], vec![sym("imm-fact"), vec!["kind", kind]]], st2);
    let lnr = xa_air_l_emit1("tvln", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(vvr)], vec![sym("imm-i"), 3]], tail(vvr));
    let lck = xa_air_l_emit1("tvlk", "b1", "l.eq", vec![vec![sym("var"), head(lnr)], vec![sym("imm-i"), n]], tail(lnr));
    let __th_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(lck), bok, btr), tail(lck));
    let __th_2 = xa_air_l_finish_guard_blks(bok, btr, bfail, __th_1);
    cons(head(vvr), __th_2)
}

/// Emit a runtime guard validating an ADT value: a plain boxed vector whose slot-0 fixnum tag lies in
/// `[base, base + nvars)`. Returns the `vec`-refined value so field reads inside the guarded region stay in bounds.
pub fn xa_air_l_emit_adt_retguard(v: Val, base: Val, nvars: Val, bok0: Val, bfail: Val, st: Val) -> Val {
    let bl = xa_air_l_fresh_blk("agl_", st);
    let bt = xa_air_l_fresh_blk("agt_", tail(bl));
    let blo = xa_air_l_fresh_blk("aglo_", tail(bt));
    let bhi = xa_air_l_fresh_blk("aghi_", tail(blo));
    let okr = xa_air_l_guard_ok_blk("agok_", bok0, tail(bhi));
    let trr = xa_air_l_guard_fail_blk("agtr_", bfail, tail(okr));
    let bok = head(okr);
    let btr = head(trr);
    let st1 = xa_air_l_emit_plain_vec_guard_br(v, head(bl), btr, tail(trr));
    let st2 = xa_air_l_open_blk(head(bl), None, None, st1);
    let vvr = xa_air_l_emit1("agv", "val", "h.refine", vec![vec![sym("var"), v], vec![sym("imm-fact"), vec!["kind", "vec"]]], st2);
    let lnr = xa_air_l_emit1("agln", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(vvr)], vec![sym("imm-i"), 3]], tail(vvr));
    let lck = xa_air_l_emit1("aglk", "b1", "l.ge", vec![vec![sym("var"), head(lnr)], vec![sym("imm-i"), 1]], tail(lnr));
    let st3 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(lck), head(bt), btr), tail(lck));
    let st4 = xa_air_l_open_blk(head(bt), None, None, st3);
    let t0r = xa_air_l_emit1("agtg", "val", "l.load", vec![vec![sym("imm-type"), "val"], vec![sym("var"), head(vvr)], vec![sym("imm-i"), 11]], st4);
    let fkr = xa_air_l_emit1("agfk", "b1", "h.is", vec![vec![sym("imm-kind"), "fix"], vec![sym("var"), head(t0r)]], tail(t0r));
    let st5 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(fkr), head(blo), btr), tail(fkr));
    let st6 = xa_air_l_open_blk(head(blo), None, None, st5);
    let tfr = xa_air_l_emit1("agtf", "val", "h.refine", vec![vec![sym("var"), head(t0r)], vec![sym("imm-fact"), "fix"]], st6);
    let cbr = xa_air_l_emit_int(base, tail(tfr));
    let g1r = xa_air_l_emit1("agg1", "b1", "h.fx.ge", vec![vec![sym("var"), head(tfr)], vec![sym("var"), head(cbr)]], tail(cbr));
    let st7 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(g1r), head(bhi), btr), tail(g1r));
    let st8 = xa_air_l_open_blk(head(bhi), None, None, st7);
    let cer = xa_air_l_emit_int(al_wrap((base + nvars)), st8);
    let g2r = xa_air_l_emit1("agg2", "b1", "h.fx.lt", vec![vec![sym("var"), head(tfr)], vec![sym("var"), head(cer)]], tail(cer));
    let __th_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(g2r), bok, btr), tail(g2r));
    let __th_2 = xa_air_l_finish_guard_blks(bok, btr, bfail, __th_1);
    cons(head(vvr), __th_2)
}

/// Emit a runtime guard validating a boxed (`struct`) or raw (`raw-f64-struct` / `raw-i64-struct`) struct value:
/// its kind, its exact field count, and its slot-0 tag symbol. The field reads go through an `h.refine` justified
/// by the kind test just branched on, so the header and slot offsets stay in bounds for `xa-air-verify-mod` even
/// when `v` still carries a disjoint fact such as `(kind pair)` (a union member sees exactly that).
pub fn xa_air_l_emit_struct_retguard(v: Val, gk: Val, bok0: Val, bfail: Val, st: Val) -> Val {
    let is_boxed = al_eq(head(gk), sym("struct"));
    let kstr = (if al_eq(head(gk), sym("raw-f64-struct")) { "raw-f64-struct" } else { (if al_eq(head(gk), sym("raw-i64-struct")) { "raw-i64-struct" } else { "vec" }) });
    let nf = nth(1, gk);
    let tsym_str = nth(2, gk);
    let bl = xa_air_l_fresh_blk("sgl_", st);
    let bt = xa_air_l_fresh_blk("sgt_", tail(bl));
    let okr = xa_air_l_guard_ok_blk("sgok_", bok0, tail(bt));
    let trr = xa_air_l_guard_fail_blk("sgtr_", bfail, tail(okr));
    let bok = head(okr);
    let btr = head(trr);
    let st1 = if al_truthy(&(is_boxed)) {
        xa_air_l_emit_plain_vec_guard_br(v, head(bl), btr, tail(trr))
    } else {
        {
            let kr = xa_air_l_emit1("sgk", "b1", "h.is", vec![vec![sym("imm-kind"), kstr], vec![sym("var"), v]], tail(trr));
            xa_air_l_close_blk(xa_air_l_emit_br_plain(head(kr), head(bl), btr), tail(kr))
        }
    };
    let st2 = xa_air_l_open_blk(head(bl), None, None, st1);
    let vvr = xa_air_l_emit1("sgv", "val", "h.refine", vec![vec![sym("var"), v], vec![sym("imm-fact"), vec!["kind", kstr]]], st2);
    let sv = head(vvr);
    let raw_p = (!(al_eq(head(gk), sym("struct"))));
    let lck = if al_truthy(&(raw_p)) {
        {
            let hdr = xa_air_l_emit1("sghd", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), sv], vec![sym("imm-i"), -5]], tail(vvr));
            let szr = xa_air_l_emit1("sgsz", "i64", "l.shr", vec![vec![sym("var"), head(hdr)], vec![sym("imm-i"), 8]], tail(hdr));
            xa_air_l_emit1("sglk", "b1", "l.eq", vec![vec![sym("var"), head(szr)], vec![sym("imm-i"), al_wrap((8 * al_wrap((nf + 2))))]], tail(szr))
        }
    } else {
        {
            let lnr = xa_air_l_emit1("sgln", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), sv], vec![sym("imm-i"), 3]], tail(vvr));
            xa_air_l_emit1("sglk", "b1", "l.eq", vec![vec![sym("var"), head(lnr)], vec![sym("imm-i"), al_wrap((nf + 1))]], tail(lnr))
        }
    };
    let st3 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(lck), head(bt), btr), tail(lck));
    let st4 = xa_air_l_open_blk(head(bt), None, None, st3);
    let t0r = xa_air_l_emit1("sgt0", "val", "l.load", vec![
        vec![sym("imm-type"), "val"],
        vec![sym("var"), sv],
        vec![sym("imm-i"), (if al_truthy(&(raw_p)) { 3 } else { 11 })]
    ], st4);
    let tgr = xa_air_l_quote_eval(string_to_symbol(tsym_str), tail(t0r));
    let tck = xa_air_l_emit1("sgtk", "b1", "h.eq", vec![vec![sym("var"), head(t0r)], vec![sym("var"), head(tgr)]], tail(tgr));
    let __th_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(tck), bok, btr), tail(tck));
    let __th_2 = xa_air_l_finish_guard_blks(bok, btr, bfail, __th_1);
    cons(sv, __th_2)
}

/// Emit one non-optional return-type guard (scalar `h.check`, boxed/raw struct, ADT, `pvec`, `tup`, or `(or ...)`
/// union) on `v`; a nested `(opt ...)` descriptor goes back through the nullable wrapper.
pub fn xa_air_l_emit_one_retguard_nonopt(v: Val, gk0: Val, st: Val) -> Val {
    let gk = xa_air_l_gk_expand(gk0);
    if stringp(gk) {
        xa_air_l_emit1("rg", "val", "h.check", vec![vec![sym("imm-kind"), gk], vec![sym("var"), v]], st)
    } else if al_truthy(&(xa_air_l_gk_or_p(gk))) {
        xa_air_l_emit_or_retguard(v, tail(gk), st)
    } else if (pairp(gk) && al_eq(head(gk), sym("opt"))) {
        xa_air_l_emit_one_retguard(v, gk, st)
    } else if (pairp(gk) && al_eq(head(gk), sym("adt"))) {
        xa_air_l_emit_adt_retguard(v, nth(1, gk), nth(2, gk), None, None, st)
    } else if (pairp(gk) &&
        (al_eq(head(gk), sym("struct")) ||
            al_eq(head(gk), sym("raw-f64-struct")) ||
            al_eq(head(gk), sym("raw-i64-struct")))) {
        xa_air_l_emit_struct_retguard(v, gk, None, None, st)
    } else if (pairp(gk) && al_eq(head(gk), sym("pvec"))) {
        xa_air_l_emit_pvec_retguard(v, None, None, st)
    } else if (pairp(gk) && al_eq(head(gk), sym("tup"))) {
        xa_air_l_emit_tup_retguard(v, nth(1, gk), None, None, st)
    } else if al_truthy(&(xa_air_l_gk_tvec_p(gk))) {
        xa_air_l_emit_tvec_retguard(v, nth(1, gk), nth(2, gk), None, None, st)
    } else {
        cons(v, st)
    }
}

/// True for a union guard descriptor `(cons 'or members)`: the value must satisfy at least one member.
pub fn xa_air_l_gk_or_p(gk: Val) -> Val {
    (pairp(gk) && al_eq(head(gk), sym("or")))
}

/// True for the `int` guard descriptor (spelled `int` or `integer` in source): the Alien integer type, whose
/// values are the 61-bit tagged fixnums and the heap BigInts alike, never an `f64`. It is kept as a descriptor
/// string rather than an AIR kind because no single header kind covers both representations, so the closed-world
/// analysis can still reason about it while `xa-air-l-gk-expand` turns it into a test at every emission site.
pub fn xa_air_l_gk_int_p(gk: Val) -> Val {
    (stringp(gk) && ((gk == "int") || (gk == "integer")))
}

/// Expand a scalar guard descriptor into one an emitter can lower directly: `int` becomes the `(or fix bigint)`
/// union matching `integerp` (a BigInt argument must never trap), `num` the `number` kind matching `numberp`
/// (fixnum, BigInt or `f64`), and every other descriptor passes through untouched. Both expansions use only
/// kinds `h.is` already lowers, so x86-64 and AArch64, `-O1` and `-O2` enforce the identical test.
pub fn xa_air_l_gk_expand(gk: Val) -> Val {
    if al_truthy(&(xa_air_l_gk_int_p(gk))) {
        vec![sym("or"), "fix", "bigint"]
    } else if (stringp(gk) && (gk == "num")) {
        "number"
    } else {
        gk
    }
}

/// True for the kinds the `int` guard accepts: a tagged fixnum or a heap BigInt (never `f64`).
pub fn xa_air_l_int_kind_p(k: Val) -> Val {
    ((k == "fix") || (k == "bigint"))
}

/// True for the head symbol of a composite guard descriptor, so a descriptor carried as the cdr of a dotted
/// `(cons 'opt inner)` is recognized as the whole inner descriptor and never read as a one-element list.
pub fn xa_air_l_gk_head_p(h: Val) -> Val {
    (
        al_eq(h, sym("or")) ||
        (
            al_eq(h, sym("opt")) ||
            (
                al_eq(h, sym("pvec")) ||
                (
                    al_eq(h, sym("tup")) ||
                    (
                        al_eq(h, sym("adt")) ||
                        (
                            al_eq(h, sym("tvec")) ||
                            (
                                al_eq(h, sym("struct")) ||
                                (al_eq(h, sym("raw-f64-struct")) || al_eq(h, sym("raw-i64-struct")))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Inner descriptor of a nullable guard descriptor, accepting the canonical `(list 'opt inner)` spelling and the
/// dotted `(cons 'opt inner)` one a normalized `(? T)` type carries.
pub fn xa_air_l_gk_opt_inner(gk: Val) -> Val {
    let d = tail(gk);
    if (!pairp(d)) {
        d
    } else if al_truthy(&(xa_air_l_gk_head_p(head(d)))) {
        d
    } else if tail(d).is_none() {
        head(d)
    } else {
        d
    }
}

/// True for an AIR kind name `h.is` can test (exactly the names `xa-air-h2l-kind-spec` lowers); an unknown name
/// would lower to a constant-false test, so a guard naming one is elided instead of rejecting every value.
pub fn xa_air_l_kind_testable_p(k: Val) -> Val {
    (stringp(k) && (!xa_air_h2l_kind_spec(k).is_none()))
}

/// Emit an unconditional jump to `blk`, used when a guard descriptor carries no runtime check.
pub fn xa_air_l_emit_guard_jump(v: Val, blk: Val, st: Val) -> Val {
    cons(
        v,
        xa_air_l_close_blk(xa_air_mk_term("jump", vec![vec![sym("blk-ref"), blk, None]], None, None), st)
    )
}

/// Emit a scalar kind test on `v` branching to `bok` or `bfail` (the non-trapping `h.is` form of `h.check`).
pub fn xa_air_l_emit_kind_test_br(v: Val, k: Val, bok: Val, bfail: Val, st: Val) -> Val {
    if xa_air_l_kind_testable_p(k).is_none() {
        xa_air_l_emit_guard_jump(v, bok, st)
    } else {
        let kr = xa_air_l_emit1("mgk", "b1", "h.is", vec![vec![sym("imm-kind"), k], vec![sym("var"), v]], st);
        cons(v, xa_air_l_close_blk(xa_air_l_emit_br_plain(head(kr), bok, bfail), tail(kr)))
    }
}

/// Emit a nullable guard test: `nil` short-circuits to `bok`, any other value must satisfy `inner`.
pub fn xa_air_l_emit_opt_test_br(v: Val, inner: Val, bok: Val, bfail: Val, st: Val) -> Val {
    let knil = xa_air_l_emit1("ogn", "b1", "h.null?", vec![vec![sym("var"), v]], st);
    let bchk = xa_air_l_fresh_blk("ogc_", tail(knil));
    let st1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(knil), bok, head(bchk)), tail(bchk));
    xa_air_l_emit_guard_test_br(v, inner, bok, bfail, xa_air_l_open_blk(head(bchk), None, None, st1))
}

/// Emit one guard descriptor as a test on `v` branching to `bok` (passes) or `bfail` (fails), never trapping:
/// the building block union members chain through. An unrecognized descriptor jumps to `bok` (no check).
pub fn xa_air_l_emit_guard_test_br(v: Val, gk0: Val, bok: Val, bfail: Val, st: Val) -> Val {
    let gk = xa_air_l_gk_expand(gk0);
    if (gk == 1) {
        xa_air_l_emit_kind_test_br(v, "fix", bok, bfail, st)
    } else if stringp(gk) {
        xa_air_l_emit_kind_test_br(v, gk, bok, bfail, st)
    } else if (!pairp(gk)) {
        xa_air_l_emit_guard_jump(v, bok, st)
    } else if al_eq(head(gk), sym("or")) {
        xa_air_l_emit_or_members_br(v, tail(gk), bok, bfail, st)
    } else if al_eq(head(gk), sym("opt")) {
        xa_air_l_emit_opt_test_br(v, xa_air_l_gk_opt_inner(gk), bok, bfail, st)
    } else if al_eq(head(gk), sym("adt")) {
        xa_air_l_emit_adt_retguard(v, nth(1, gk), nth(2, gk), bok, bfail, st)
    } else if (al_eq(head(gk), sym("struct")) ||
        al_eq(head(gk), sym("raw-f64-struct")) ||
        al_eq(head(gk), sym("raw-i64-struct"))) {
        xa_air_l_emit_struct_retguard(v, gk, bok, bfail, st)
    } else if al_eq(head(gk), sym("pvec")) {
        xa_air_l_emit_pvec_retguard(v, bok, bfail, st)
    } else if al_eq(head(gk), sym("tup")) {
        xa_air_l_emit_tup_retguard(v, nth(1, gk), bok, bfail, st)
    } else if al_eq(head(gk), sym("tvec")) {
        xa_air_l_emit_tvec_retguard(v, nth(1, gk), nth(2, gk), bok, bfail, st)
    } else {
        xa_air_l_emit_guard_jump(v, bok, st)
    }
}

/// Emit a short-circuiting chain of union member tests: the first member that accepts `v` jumps to `bok`, and
/// the last member's failure falls through to `bfail`. An empty member list carries no check.
pub fn xa_air_l_emit_or_members_br(v: Val, ms: Val, bok: Val, bfail: Val, st: Val) -> Val {
    if ms.is_none() {
        xa_air_l_emit_guard_jump(v, bok, st)
    } else if tail(ms).is_none() {
        xa_air_l_emit_guard_test_br(v, head(ms), bok, bfail, st)
    } else {
        let bn = xa_air_l_fresh_blk("orn_", st);
        let r = xa_air_l_emit_guard_test_br(v, head(ms), bok, head(bn), tail(bn));
        xa_air_l_emit_or_members_br(v, tail(ms), bok, bfail, xa_air_l_open_blk(head(bn), None, None, tail(r)))
    }
}

/// Emit a union return guard: `v` must satisfy at least one member descriptor, else it raises `Type error`.
/// The result keeps the unrefined value because each member proves a different kind on its own edge.
pub fn xa_air_l_emit_or_retguard(v: Val, ms: Val, st: Val) -> Val {
    let bok = xa_air_l_fresh_blk("orok_", st);
    let btr = xa_air_l_fresh_blk("ortr_", tail(bok));
    let r = xa_air_l_emit_or_members_br(v, ms, head(bok), head(btr), tail(btr));
    let __th_1 = tail(r);
    let __th_2 = xa_air_l_open_blk(head(btr), None, vec!["cold"], __th_1);
    let __th_3 = xa_air_l_close_blk(xa_air_mk_term("trap", vec![vec![sym("imm-sym"), "type"]], None, None), __th_2);
    let __th_4 = xa_air_l_open_blk(head(bok), None, None, __th_3);
    cons(v, __th_4)
}

/// Emit one return-type guard on `v`, handling optional `(? T)` (`(opt inner-gk)`) by short-circuiting `nil`.
pub fn xa_air_l_emit_one_retguard(v: Val, gk: Val, st: Val) -> Val {
    if (pairp(gk) && al_eq(head(gk), sym("opt"))) {
        let knil = xa_air_l_emit1("ogn", "b1", "h.null?", vec![vec![sym("var"), v]], st);
        let bchk = xa_air_l_fresh_blk("ogc_", tail(knil));
        let bok = xa_air_l_fresh_blk("ogok_", tail(bchk));
        let st1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(knil), head(bok), head(bchk)), tail(bok));
        let st2 = xa_air_l_open_blk(head(bchk), None, None, st1);
        let ir = xa_air_l_emit_one_retguard_nonopt(v, xa_air_l_gk_opt_inner(gk), st2);
        let __th_1 = xa_air_l_close_blk(xa_air_mk_term("jump", vec![vec![sym("blk-ref"), head(bok), None]], None, None), tail(ir));
        let __th_2 = xa_air_l_open_blk(head(bok), None, None, __th_1);
        cons(v, __th_2)
    } else {
        xa_air_l_emit_one_retguard_nonopt(v, gk, st)
    }
}

/// Emit a full AIR-H return guard validating all `xa-pvec-ok-p` invariants (N-10) on value `v`:
/// 5-slot plain vec tagged `'__pvec`, fixnum `cnt >= 0`, fixnum `shift` in `{5,10,...,60}`,
/// 32-slot `tail` vec, and `nil` or 32-slot `root` vec. `bok0`/`bfail` name the chain's blocks when this is
/// one member of a `(or ...)` union guard, and are nil for a standalone trapping guard.
pub fn xa_air_l_emit_pvec_retguard(v: Val, bok0: Val, bfail: Val, st: Val) -> Val {
    let bl = xa_air_l_fresh_blk("pvl_", st);
    let bt = xa_air_l_fresh_blk("pvt_", tail(bl));
    let bc = xa_air_l_fresh_blk("pvc_", tail(bt));
    let bcg = xa_air_l_fresh_blk("pvcg_", tail(bc));
    let bs = xa_air_l_fresh_blk("pvs_", tail(bcg));
    let bsg = xa_air_l_fresh_blk("pvsg_", tail(bs));
    let bsl = xa_air_l_fresh_blk("pvsl_", tail(bsg));
    let bsm = xa_air_l_fresh_blk("pvsm_", tail(bsl));
    let btl = xa_air_l_fresh_blk("pvtl_", tail(bsm));
    let btll = xa_air_l_fresh_blk("pvtll_", tail(btl));
    let br = xa_air_l_fresh_blk("pvr_", tail(btll));
    let brv = xa_air_l_fresh_blk("pvrv_", tail(br));
    let brvl = xa_air_l_fresh_blk("pvrvl_", tail(brv));
    let okr = xa_air_l_guard_ok_blk("pvok_", bok0, tail(brvl));
    let trr = xa_air_l_guard_fail_blk("pvtr_", bfail, tail(okr));
    let bok = head(okr);
    let btr = head(trr);
    let st1 = xa_air_l_emit_plain_vec_guard_br(v, head(bl), btr, tail(trr));
    let st2 = xa_air_l_open_blk(head(bl), None, None, st1);
    let lnr = xa_air_l_emit1("pvln", "val", "h.vec.len", vec![vec![sym("var"), v]], st2);
    let c5 = xa_air_l_emit_int(5, tail(lnr));
    let lck = xa_air_l_emit1("pvlk", "b1", "h.fx.eq", vec![vec![sym("var"), head(lnr)], vec![sym("var"), head(c5)]], tail(c5));
    let st3 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(lck), head(bt), btr), tail(lck));
    let st4 = xa_air_l_open_blk(head(bt), None, None, st3);
    let c0 = xa_air_l_emit_int(0, st4);
    let t0r = xa_air_l_emit1("pvt0", "val", "h.vec.ref", vec![vec![sym("var"), v], vec![sym("var"), head(c0)]], tail(c0));
    let tgr = xa_air_l_quote_eval(sym("__pvec"), tail(t0r));
    let tck = xa_air_l_emit1("pvtk", "b1", "h.eq", vec![vec![sym("var"), head(t0r)], vec![sym("var"), head(tgr)]], tail(tgr));
    let st5 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(tck), head(bc), btr), tail(tck));
    let st6 = xa_air_l_open_blk(head(bc), None, None, st5);
    let c1 = xa_air_l_emit_int(1, st6);
    let cntr = xa_air_l_emit1("pvcnt", "val", "h.vec.ref", vec![vec![sym("var"), v], vec![sym("var"), head(c1)]], tail(c1));
    let cfix = xa_air_l_emit1("pvcf", "b1", "h.is", vec![vec![sym("imm-kind"), "fix"], vec![sym("var"), head(cntr)]], tail(cntr));
    let st7 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(cfix), head(bcg), btr), tail(cfix));
    let st8 = xa_air_l_open_blk(head(bcg), None, None, st7);
    let z0 = xa_air_l_emit_int(0, st8);
    let cge = xa_air_l_emit1("pvcg", "b1", "h.fx.ge", vec![vec![sym("var"), head(cntr)], vec![sym("var"), head(z0)]], tail(z0));
    let st9 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(cge), head(bs), btr), tail(cge));
    let st10 = xa_air_l_open_blk(head(bs), None, None, st9);
    let c2 = xa_air_l_emit_int(2, st10);
    let shfr = xa_air_l_emit1("pvshf", "val", "h.vec.ref", vec![vec![sym("var"), v], vec![sym("var"), head(c2)]], tail(c2));
    let sfix = xa_air_l_emit1("pvsf", "b1", "h.is", vec![vec![sym("imm-kind"), "fix"], vec![sym("var"), head(shfr)]], tail(shfr));
    let st11 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(sfix), head(bsg), btr), tail(sfix));
    let st12 = xa_air_l_open_blk(head(bsg), None, None, st11);
    let k5 = xa_air_l_emit_int(5, st12);
    let sge5 = xa_air_l_emit1("pvsg5", "b1", "h.fx.ge", vec![vec![sym("var"), head(shfr)], vec![sym("var"), head(k5)]], tail(k5));
    let st13 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(sge5), head(bsl), btr), tail(sge5));
    let st14 = xa_air_l_open_blk(head(bsl), None, None, st13);
    let k60 = xa_air_l_emit_int(60, st14);
    let sle60 = xa_air_l_emit1("pvsl60", "b1", "h.fx.le", vec![vec![sym("var"), head(shfr)], vec![sym("var"), head(k60)]], tail(k60));
    let st15 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(sle60), head(bsm), btr), tail(sle60));
    let st16 = xa_air_l_open_blk(head(bsm), None, None, st15);
    let k60b = xa_air_l_emit_int(60, st16);
    let seq60 = xa_air_l_emit1("pvse60", "b1", "h.fx.eq", vec![vec![sym("var"), head(shfr)], vec![sym("var"), head(k60b)]], tail(k60b));
    let bmask = xa_air_l_fresh_blk("pvmk_", tail(seq60));
    let st17 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(seq60), head(btl), head(bmask)), tail(bmask));
    let st18 = xa_air_l_open_blk(head(bmask), None, None, st17);
    let km = xa_air_l_emit_int(37191016277640224, st18);
    let k1 = xa_air_l_emit_int(1, tail(km));
    let shr1 = xa_air_l_emit1("pvshr", "val", "h.fx.shr", vec![vec![sym("var"), head(km)], vec![sym("var"), head(shfr)]], tail(k1));
    let and1 = xa_air_l_emit1("pvand", "val", "h.fx.and", vec![vec![sym("var"), head(shr1)], vec![sym("var"), head(k1)]], tail(shr1));
    let meq1 = xa_air_l_emit1("pvmeq", "b1", "h.fx.eq", vec![vec![sym("var"), head(and1)], vec![sym("var"), head(k1)]], tail(and1));
    let st19 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(meq1), head(btl), btr), tail(meq1));
    let st20 = xa_air_l_open_blk(head(btl), None, None, st19);
    let c4 = xa_air_l_emit_int(4, st20);
    let tlr = xa_air_l_emit1("pvtl", "val", "h.vec.ref", vec![vec![sym("var"), v], vec![sym("var"), head(c4)]], tail(c4));
    let tlvec = xa_air_l_emit1("pvtlv", "b1", "h.is", vec![vec![sym("imm-kind"), "vec"], vec![sym("var"), head(tlr)]], tail(tlr));
    let st21 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(tlvec), head(btll), btr), tail(tlvec));
    let st22 = xa_air_l_open_blk(head(btll), None, None, st21);
    let tlln = xa_air_l_emit1("pvtll", "val", "h.vec.len", vec![vec![sym("var"), head(tlr)]], st22);
    let k32a = xa_air_l_emit_int(32, tail(tlln));
    let tllck = xa_air_l_emit1("pvtlk", "b1", "h.fx.eq", vec![vec![sym("var"), head(tlln)], vec![sym("var"), head(k32a)]], tail(k32a));
    let st23 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(tllck), head(br), btr), tail(tllck));
    let st24 = xa_air_l_open_blk(head(br), None, None, st23);
    let c3 = xa_air_l_emit_int(3, st24);
    let rtr = xa_air_l_emit1("pvrt", "val", "h.vec.ref", vec![vec![sym("var"), v], vec![sym("var"), head(c3)]], tail(c3));
    let rtnil = xa_air_l_emit1("pvrn", "b1", "h.null?", vec![vec![sym("var"), head(rtr)]], tail(rtr));
    let st25 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(rtnil), bok, head(brv)), tail(rtnil));
    let st26 = xa_air_l_open_blk(head(brv), None, None, st25);
    let rtvec = xa_air_l_emit1("pvrv", "b1", "h.is", vec![vec![sym("imm-kind"), "vec"], vec![sym("var"), head(rtr)]], st26);
    let st27 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(rtvec), head(brvl), btr), tail(rtvec));
    let st28 = xa_air_l_open_blk(head(brvl), None, None, st27);
    let rtln = xa_air_l_emit1("pvrl", "val", "h.vec.len", vec![vec![sym("var"), head(rtr)]], st28);
    let k32b = xa_air_l_emit_int(32, tail(rtln));
    let rtlck = xa_air_l_emit1("pvrlk", "b1", "h.fx.eq", vec![vec![sym("var"), head(rtln)], vec![sym("var"), head(k32b)]], tail(k32b));
    let __th_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(rtlck), bok, btr), tail(rtlck));
    let __th_2 = xa_air_l_finish_guard_blks(bok, btr, bfail, __th_1);
    cons(v, __th_2)
}

/// Emit return type guards for each non-nil guard slot before a function returns.
pub fn xa_air_l_apply_retguards_loop(rvars: Val, rguards: Val, st: Val, acc: Val) -> Val {
    if (rvars.is_none() || rguards.is_none()) {
        cons(xa_rev_prepend(acc, rvars), st)
    } else if head(rguards).is_none() {
        xa_air_l_apply_retguards_loop(tail(rvars), tail(rguards), st, cons(head(rvars), acc))
    } else {
        let r = xa_air_l_emit_one_retguard(head(rvars), head(rguards), st);
        xa_air_l_apply_retguards_loop(tail(rvars), tail(rguards), tail(r), cons(head(r), acc))
    }
}

/// Classify the current function's tail-call return guard for `rt_tail_guard`: nil (var-results, direct tailcall),
/// `"any"` (MV truncation only), `"<kind>"` (primitive type guard + truncation, which `(pid M)` normalizes into),
/// or `'unsupported` (struct/ADT/`pvec`/tuple/union/MV, all composite checks that need a full post-call guard).
pub fn xa_air_l_tail_retguard_kind(st: Val) -> Val {
    let rcnt = xa_air_l_st_retcnt(st);
    let rguards = xa_air_l_st_retguards(st);
    if ((rcnt < 0) && rguards.is_none()) {
        None
    } else if (rcnt == 1) {
        if rguards.is_none() {
            "any"
        } else if tail(rguards).is_none() {
            let g0 = head(rguards);
            if g0.is_none() {
                "any"
            } else if (g0 == "strbuf") {
                sym("unsupported")
            } else if al_truthy(&(xa_air_l_gk_int_p(g0))) {
                sym("unsupported")
            } else if stringp(g0) {
                g0
            } else {
                sym("unsupported")
            }
        } else {
            sym("unsupported")
        }
    } else {
        sym("unsupported")
    }
}

/// Extract the static or dynamic (`"call"` / join / handler) result-count metadata carried by a lowered
/// value result.
pub fn xa_air_l_result_count(vres: Val) -> Val {
    let count = nth(3, vres);
    if (!count.is_none()) {
        count
    } else if al_eq(head(vres), sym("ok")) {
        1
    } else {
        xa_list_len(nth(1, vres))
    }
}

/// Emit `h.catch.exit` on normal or local-return exit from `catch-return`, attaching result-count
/// metadata for multi-value handlers.
pub fn xa_air_l_emit_catch_exit(handler: Val, vres: Val, st: Val) -> Val {
    if handler.is_none() {
        xa_air_l_emit_0("h.catch.exit", None, st)
    } else {
        let count = xa_air_l_result_count(vres);
        let args = (if (count == "call") { vec![vec![sym("var"), head(nth(1, vres))]] } else { None });
        let attrs = vec![vec!["catch-result-count", count]];
        xa_air_l_emit_inst(xa_air_mk_inst(None, "h.catch.exit", args, None, None, attrs), st)
    }
}

/// Coerce a lowered expression result to the caller's expected value arity, or emit return guards and
/// close the block with `ret` in tail position.
pub fn xa_air_l_finish_val(vres: Val, in_tail: Val, want_mv: Val, st: Val) -> Val {
    if (al_eq(head(vres), sym("err")) || al_eq(head(vres), sym("term"))) {
        cons(vres, st)
    } else if in_tail.is_none() {
        let tag = head(vres);
        if (al_eq(tag, sym("ok")) && (want_mv > 1)) {
            let pr = xa_air_l_pad_vals_loop(vec![nth(1, vres)], want_mv, st, None);
            cons(vec![sym("mv"), head(pr), None, 1], tail(pr))
        } else if (al_eq(tag, sym("mv")) && (want_mv == 1)) {
            let vs = nth(1, vres);
            if pairp(vs) {
                cons(vec![sym("ok"), head(vs)], st)
            } else {
                let nr = xa_air_l_emit_nil(st);
                cons(vec![sym("ok"), head(nr)], tail(nr))
            }
        } else {
            cons(vres, st)
        }
    } else {
        let rcnt = xa_air_l_st_retcnt(st);
        let vs = (if al_eq(head(vres), sym("ok")) { vec![nth(1, vres)] } else { nth(1, vres) });
        let pr = (if (rcnt < 0) { cons(vs, st) } else { (if (xa_list_len(vs) < rcnt) { xa_air_l_pad_vals_loop(vs, rcnt, st, None) } else { cons(xa_air_l_take_n(vs, rcnt, None), st) }) });
        let rguards = xa_air_l_st_retguards(st);
        let gr0 = if rguards.is_none() {
            pr
        } else {
            xa_air_l_apply_retguards_loop(head(pr), rguards, tail(pr), None)
        };
        let gr = if ((rcnt == 1) && pairp(head(gr0)) && (xa_air_l_rcc_cur_rty(tail(gr0)) == "f64")) {
            {
                let u = xa_air_l_emit1("ur", "f64", "h.f64.unbox", vec![vec![sym("var"), head(head(gr0))]], tail(gr0));
                cons(vec![head(u)], tail(u))
            }
        } else {
            gr0
        };
        let rvars = head(gr);
        let st1 = tail(gr);
        let attrs = if (rcnt < 0) {
            if (nth(3, vres)).is_none() {
                nth(2, vres)
            } else {
                vec![vec!["catch-result-count", nth(3, vres)]]
            }
        } else {
            None
        };
        let term = xa_air_mk_term("ret", xa_air_l_map_vars(rvars, None), None, attrs);
        cons(vec![sym("term")], xa_air_l_close_blk(term, st1))
    }
}

/// True when every non-nil caller return guard slot is implied by the callee's own (identical) declared guard,
/// i.e. a tail call may skip the caller's guard because the callee checks its result itself.
pub fn xa_air_l_ret_guards_covered_p(caller: Val, callee: Val) -> Val {
    if caller.is_none() {
        true
    } else if callee.is_none() {
        None
    } else if (head(caller).is_none() || (head(caller) == head(callee))) {
        xa_air_l_ret_guards_covered_p(tail(caller), tail(callee))
    } else {
        None
    }
}

/// Finalize a lowered expression value for the current tail/multi-value context and invoke the
/// continuation machine.
pub fn xa_air_l_return(vres: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    let fr = xa_air_l_finish_val(vres, in_tail, want_mv, st);
    xa_air_l_cont(head(fr), kstk, tail(fr))
}

/// Emit a `jump` to a control-flow join block, attaching `catch-result-count` when joining multi-value results.
pub fn xa_air_l_jump_result(jblk: Val, vals: Val, vres: Val, want_mv: Val, st: Val) -> Val {
    let jump = xa_air_l_jump_term(jblk, vals, st);
    if (want_mv <= 1) {
        jump
    } else {
        xa_air_mk_term(
            "jump",
            xa_air_term_args(jump),
            None,
            vec![vec!["catch-result-count", xa_air_l_result_count(vres)]]
        )
    }
}

/// Open a control-flow join block with fresh result parameters (plus mutable threads) and continue with
/// its merged value(s).
pub fn xa_air_l_open_join_return(jblk: Val, want_mv: Val, in_tail: Val, rem: Val, st: Val) -> Val {
    let vr = xa_air_l_fresh_vals_loop("mr_", want_mv, st, None);
    let pnames = head(vr);
    let jparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(pnames, None), None);
    let st1 = xa_air_l_open_blk_mut(jblk, jparams, None, tail(vr));
    xa_air_l_return(if (want_mv == 1) {
        vec![sym("ok"), head(pnames)]
    } else {
        vec![sym("mv"), pnames, None, vec!["join", jblk]]
    }, in_tail, want_mv, rem, st1)
}

/// Normalize an `(ok v)` or `(mv vs ...)` result to an exact list of `want-n` SSA variables, padding with
/// `nil` or truncating.
pub fn xa_air_l_res_to_vars(vres: Val, want_n: Val, st: Val) -> Val {
    let vs = (if al_eq(head(vres), sym("ok")) { vec![nth(1, vres)] } else { nth(1, vres) });
    let n = xa_list_len(vs);
    if (n == want_n) {
        cons(vs, st)
    } else if (n < want_n) {
        xa_air_l_pad_vals_loop(vs, want_n, st, None)
    } else {
        cons(xa_air_l_take_n(vs, want_n, None), st)
    }
}

/// Check whether indirect closure calls may be marked `pure`: the per-function declared caps lack `!dyn`
/// (bit 256) AND either the module-wide pure-clo flag is set or the capability checker already verified
/// this module (pureclop = `'caps-verified`), so per-function declared caps are authoritative.
pub fn xa_air_l_pure_clo_ok_p(st: Val) -> Val {
    ((!xa_air_l_st_pureclop(st).is_none()) && ((xa_air_l_st_fncaps(st) & 256) == 0))
}

/// Return `((pure t))` when closure calls are statically known pure, otherwise `nil`.
pub fn xa_air_l_clo_call_attrs(st: Val) -> Val {
    if al_truthy(&(xa_air_l_pure_clo_ok_p(st))) {
        vec![vec!["pure", true]]
    } else {
        None
    }
}

/// Recognize a `case` catch-all clause key (`t` or `else`).
pub fn xa_air_l_is_case_default_p(hd: Val) -> Val {
    (al_eq(hd, true) || (symbolp(hd) && (symbol_to_string(hd) == "else")))
}

/// Recognize an unshadowed `cond` default clause test (`t`, `else`, or `otherwise`).
pub fn xa_air_l_is_cond_default_p(tst: Val, env: Val, fn_sigs: Val) -> Val {
    al_or(
        (if al_eq(tst, true) { xa_air_l_kw_free_p("t", env, fn_sigs) } else { None }),
        || al_or(
            if symbolp(tst) {
                if (symbol_to_string(tst) == "else") {
                    xa_air_l_kw_free_p("else", env, fn_sigs)
                } else {
                    None
                }
            } else {
                None
            },
            || if symbolp(tst) {
                if (symbol_to_string(tst) == "otherwise") {
                    xa_air_l_kw_free_p("otherwise", env, fn_sigs)
                } else {
                    None
                }
            } else {
                None
            }
        )
    )
}

/// Emit `n` nested `h.arena.exit` instructions along a local `return-val` exit, promoting surviving
/// result values out of each arena.
pub fn xa_air_l_unwind_arenas_loop(n: Val, vars: Val, st: Val) -> Val {
    if (n <= 0) {
        cons(vars, st)
    } else if vars.is_none() {
        let nr = xa_air_l_emit_nil(st);
        let er = xa_air_l_emit1("ev", "val", "h.arena.exit", vec![vec![sym("var"), head(nr)]], tail(nr));
        xa_air_l_unwind_arenas_loop(al_wrap((n - 1)), None, tail(er))
    } else {
        let er = xa_air_l_emit_mv("ev", xa_list_len(vars), "h.arena.exit", xa_air_l_map_vars(vars, None), None, st);
        xa_air_l_unwind_arenas_loop(al_wrap((n - 1)), head(er), tail(er))
    }
}

/// Lower a sequential expression list (`progn`/body), discarding non-final results and forwarding tail/MV
/// context to the last form.
pub fn xa_air_l_eval_seq(exprs: Val, env: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    if exprs.is_none() {
        let nr = xa_air_l_emit_nil(st);
        xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
    } else if tail(exprs).is_none() {
        xa_air_l_eval(head(exprs), env, in_tail, want_mv, kstk, st)
    } else {
        xa_air_l_eval(head(exprs), env, None, 1, cons(vec![sym("seq"), tail(exprs), env, in_tail, want_mv], kstk), st)
    }
}

/// Check whether `args` of an `and` condition is the exact shadow-proof 61-bit fixnum guard pattern
/// `((__xa_b_numberp x) (__xa_b_not (__xa_b_f64p x)) (__xa_b_>= x -2^60) (__xa_b_<= x 2^60-1))`, returning `x` or nil.
pub fn xa_air_l_cond_fixnum_and_sym(args: Val) -> Val {
    if (!(xa_list_len(args) == 4)) {
        None
    } else {
        let c0 = nth(0, args);
        if (!(pairp(c0) &&
            al_truthy(&(xa_air_proper_list_p(c0))) &&
            (xa_list_len(c0) == 2) &&
            al_truthy(&(xa_air_l_sym_eq(head(c0), "__xa_b_numberp"))) &&
            symbolp(nth(1, c0)) &&
            (!(nth(1, c0)).is_none()) &&
            (!(al_eq(nth(1, c0), true))))) {
            None
        } else {
            let vs = nth(1, c0);
            let c_nf = nth(1, args);
            let c_lo = nth(2, args);
            let c_hi = nth(3, args);
            if (pairp(c_nf) &&
                al_truthy(&(xa_air_proper_list_p(c_nf))) &&
                (xa_list_len(c_nf) == 2) &&
                al_truthy(&(xa_air_l_sym_eq(head(c_nf), "__xa_b_not"))) &&
                al_truthy(&({
                    let nf1 = nth(1, c_nf);
                    if pairp(nf1) {
                        if al_truthy(&(xa_air_proper_list_p(nf1))) {
                            if (xa_list_len(nf1) == 2) {
                                if al_truthy(&(xa_air_l_sym_eq(head(nf1), "__xa_b_f64p"))) {
                                    al_eq(nth(1, nf1), vs)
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
                })) &&
                pairp(c_lo) &&
                al_truthy(&(xa_air_proper_list_p(c_lo))) &&
                (xa_list_len(c_lo) == 3) &&
                al_truthy(&(xa_air_l_sym_eq(head(c_lo), "__xa_b_>="))) &&
                al_eq(nth(1, c_lo), vs) &&
                (nth(2, c_lo) == -1152921504606846976) &&
                pairp(c_hi) &&
                al_truthy(&(xa_air_proper_list_p(c_hi))) &&
                (xa_list_len(c_hi) == 3) &&
                al_truthy(&(xa_air_l_sym_eq(head(c_hi), "__xa_b_<="))) &&
                al_eq(nth(1, c_hi), vs) &&
                (nth(2, c_hi) == 1152921504606846975)) {
                vs
            } else {
                None
            }
        }
    }
}

/// Return the immutable lexical variable name of symbol expression `e` when `allow` is true, else nil.
pub fn xa_air_l_cond_ref_sym(allow: Val, e: Val, env: Val) -> Val {
    if (al_truthy(&(allow)) && symbolp(e) && (!e.is_none()) && (!(al_eq(e, true)))) {
        let sn = symbol_to_string(e);
        let vh = xa_sb_get_val(sn, env);
        if stringp(vh) {
            sn
        } else {
            None
        }
    } else {
        None
    }
}

/// Return the proven non-nil refinement kind of an elided `opt:<inner>` parameter named by symbol `e`, else nil.
pub fn xa_air_l_known_opt_kind(e: Val, env: Val, st: Val) -> Val {
    let fb = xa_air_l_st_fbip(st);
    if ((!pairp(fb)) ||
        (!pairp(tail(fb))) ||
        (!pairp(tail(tail(fb)))) ||
        (!symbolp(e)) ||
        e.is_none() ||
        al_eq(e, true)) {
        None
    } else {
        let km = nth(2, fb);
        let vh = xa_sb_get_val(symbol_to_string(e), env);
        let hit = (if (stringp(vh) && (!km.is_none())) { xa_sb_get_val(vh, km) } else { None });
        if (pairp(hit) && al_eq(head(hit), sym("opt"))) {
            tail(hit)
        } else {
            None
        }
    }
}

/// Lower a boolean condition directly into control-flow branches
/// (`and`/`or`/`not`/`null`/comparisons/`h.is`/plain-vec/raw-struct) with type-refinement propagation.
pub fn xa_air_l_eval_cond(test: Val, env: Val, true_blk: Val, false_blk: Val, allow_t: Val, allow_f: Val, kstk: Val, st: Val) -> Val {
    if (!(pairp(test) && al_truthy(&(xa_air_proper_list_p(test))) && symbolp(head(test)))) {
        let okind = (if al_truthy(&(allow_t)) { xa_air_l_known_opt_kind(test, env, st) } else { None });
        let rsym = (if okind.is_none() { None } else { xa_air_l_cond_ref_sym(allow_t, test, env) });
        xa_air_l_eval(test, env, None, 1, cons(vec![sym("cond-val"), true_blk, false_blk, env, rsym, okind], kstk), st)
    } else {
        let hn0 = symbol_to_string(head(test));
        let is_alias = xa_bi_alias_p(hn0);
        let hn = (if al_truthy(&(is_alias)) { xa_bi_name(hn0) } else { hn0 });
        let args = tail(test);
        let fn_sigs = xa_air_l_st_fnsigs(st);
        if ((!al_truthy(&(is_alias))) && (hn == "and")) {
            let fx_sym = xa_air_l_cond_fixnum_and_sym(args);
            if (!fx_sym.is_none()) {
                let ref_sym = xa_air_l_cond_ref_sym(allow_t, fx_sym, env);
                xa_air_l_eval(fx_sym, env, None, 1, cons(vec![sym("cond-is"), "fix", ref_sym, true_blk, false_blk, env], kstk), st)
            } else if args.is_none() {
                let st1 = xa_air_l_close_blk(xa_air_l_jump_term(true_blk, None, st), st);
                xa_air_l_cont(vec![sym("cond-done"), None, true, None, env, env], kstk, st1)
            } else if tail(args).is_none() {
                xa_air_l_eval_cond(head(args), env, true_blk, false_blk, allow_t, allow_f, kstk, st)
            } else {
                let br = xa_air_l_fresh_blk("and_", st);
                let nxt = head(br);
                let st1 = tail(br);
                xa_air_l_eval_cond(head(args), env, nxt, false_blk, true, None, cons(vec![sym("cond-and-next"), nxt, tail(args), env, true_blk, false_blk, allow_t, allow_f], kstk), st1)
            }
        } else if ((!al_truthy(&(is_alias))) && (hn == "or")) {
            if args.is_none() {
                let st1 = xa_air_l_close_blk(xa_air_l_jump_term(false_blk, None, st), st);
                xa_air_l_cont(vec![sym("cond-done"), None, None, true, env, env], kstk, st1)
            } else if tail(args).is_none() {
                xa_air_l_eval_cond(head(args), env, true_blk, false_blk, allow_t, allow_f, kstk, st)
            } else {
                let br = xa_air_l_fresh_blk("or_", st);
                let nxt = head(br);
                let st1 = tail(br);
                xa_air_l_eval_cond(head(args), env, true_blk, nxt, None, true, cons(vec![sym("cond-or-next"), nxt, tail(args), env, true_blk, false_blk, allow_t, allow_f], kstk), st1)
            }
        } else if ((!al_truthy(&(is_alias))) && (hn == "progn")) {
            xa_air_l_eval_cond_body(args, env, true_blk, false_blk, allow_t, allow_f, None, kstk, st)
        } else if ((!al_truthy(&(is_alias))) &&
            ((hn == "let") || (hn == "let*")) &&
            al_truthy(&(xa_air_l_cond_let_ok_p((hn == "let*"), args, st)))) {
            xa_air_l_eval_cond_let((hn == "let*"), args, env, true_blk, false_blk, allow_t, allow_f, kstk, st)
        } else if ((!al_truthy(&(is_alias))) && (hn == "__xa_plain_vec_p") && (xa_list_len(args) == 1)) {
            let a0 = head(args);
            let ref_sym = xa_air_l_cond_ref_sym(allow_t, a0, env);
            xa_air_l_eval(a0, env, None, 1, cons(vec![sym("cond-plain-vec-p"), ref_sym, true_blk, false_blk, env], kstk), st)
        } else if ((!al_truthy(&(is_alias))) &&
            ((hn == "__xa_raw_f64_struct_p") || (hn == "__xa_raw_i64_struct_p")) &&
            (xa_list_len(args) == 3) &&
            al_truthy(&({
                let nf = nth(1, args);
                let tag_sym = xa_air_l_unwrap_tag_sym(nth(2, args));
                if numberp(nf) {
                    if (!f64p(nf)) {
                        if (nf >= 0) {
                            (if al_truthy(&(xa_air_l_fixnum_fits((nf + 1)))) { symbolp(tag_sym) } else { None })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            }))) {
            let sub = (if (hn == "__xa_raw_f64_struct_p") { 120 } else { 152 });
            let a0 = head(args);
            let nf = nth(1, args);
            let tag_sym = xa_air_l_unwrap_tag_sym(nth(2, args));
            let ref_sym = xa_air_l_cond_ref_sym(allow_t, a0, env);
            xa_air_l_eval(a0, env, None, 1, cons(vec![sym("cond-raw-struct-p"), sub, nf, tag_sym, ref_sym, true_blk, false_blk, env], kstk), st)
        } else if ((!al_truthy(&(is_alias))) && (!(al_truthy(&(xa_air_l_kw_free_p(hn, env, fn_sigs)))))) {
            xa_air_l_eval(test, env, None, 1, cons(vec![sym("cond-val"), true_blk, false_blk, env, None, None], kstk), st)
        } else if ((hn == "not") && (xa_list_len(args) == 1)) {
            xa_air_l_eval_cond(head(args), env, false_blk, true_blk, allow_f, allow_t, cons(vec![sym("cond-swap")], kstk), st)
        } else if ((hn == "null") && (xa_list_len(args) == 1)) {
            let a0 = head(args);
            let okind = (if al_truthy(&(allow_f)) { xa_air_l_known_opt_kind(a0, env, st) } else { None });
            let rsym = (if okind.is_none() { None } else { xa_air_l_cond_ref_sym(allow_f, a0, env) });
            xa_air_l_eval(a0, env, None, 1, cons(vec![sym("cond-null"), true_blk, false_blk, env, rsym, okind], kstk), st)
        } else if ((!xa_air_l_cmp_op(hn).is_none()) && (xa_list_len(args) == 2)) {
            let cop = xa_air_l_cmp_op(hn);
            xa_air_l_eval(head(args), env, None, 1, cons(vec![sym("cond-cmp-l"), cop, nth(1, args), env, true_blk, false_blk], kstk), st)
        } else if ((!xa_air_l_pred_kind(hn).is_none()) && (xa_list_len(args) == 1)) {
            let pk = xa_air_l_pred_kind(hn);
            let a0 = head(args);
            let ref_sym = (if (!(pk == "number")) { xa_air_l_cond_ref_sym(allow_t, a0, env) } else { None });
            xa_air_l_eval(a0, env, None, 1, cons(vec![sym("cond-is"), pk, ref_sym, true_blk, false_blk, env], kstk), st)
        } else {
            xa_air_l_eval(test, env, None, 1, cons(vec![sym("cond-val"), true_blk, false_blk, env, None, None], kstk), st)
        }
    }
}

/// Lower a `progn`/`let` body in test position: earlier forms as discarded values, the final form as the condition.
/// `outer-env` is nil when the body binds nothing (its branch scopes then stand), else the scope of the `let` itself:
/// the condition's scopes and refinement mention the `let` names, so the `cond-env-exit` frame reports `outer-env`.
pub fn xa_air_l_eval_cond_body(body: Val, env: Val, true_blk: Val, false_blk: Val, allow_t: Val, allow_f: Val, outer_env: Val, kstk: Val, st: Val) -> Val {
    if body.is_none() {
        let st1 = xa_air_l_close_blk(xa_air_l_jump_term(false_blk, None, st), st);
        let oe = (if outer_env.is_none() { env } else { outer_env });
        xa_air_l_cont(vec![sym("cond-done"), None, None, true, oe, oe], kstk, st1)
    } else if tail(body).is_none() {
        xa_air_l_eval_cond(head(body), env, true_blk, false_blk, allow_t, allow_f, (if outer_env.is_none() { kstk } else { cons(vec![sym("cond-env-exit"), outer_env], kstk) }), st)
    } else {
        xa_air_l_eval(head(body), env, None, 1, cons(vec![sym("cond-seq"), tail(body), env, true_blk, false_blk, allow_t, allow_f, outer_env], kstk), st)
    }
}

/// True for a well-formed `let`/`let*` (proper binding list, every binding parseable, no duplicate `let` names) that
/// binds no `__xa_setq`-assigned name (whose mutable slot would add block arguments to the condition's edges).
pub fn xa_air_l_cond_let_ok_p(seq_p: Val, args: Val, st: Val) -> Val {
    if pairp(args) {
        if al_truthy(&(xa_air_proper_list_p(head(args)))) {
            if al_truthy(&(xa_air_l_cond_let_binds_ok_p(head(args), xa_air_l_st_setqnames(st)))) {
                if al_truthy(&(seq_p)) {
                    seq_p
                } else {
                    (!(al_truthy(&(xa_air_err_p(xa_air_l_check_let_binds(head(args), HashMap::new()))))))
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

/// True when every binding parses and none of the bound names is in the setq name set `sq`.
pub fn xa_air_l_cond_let_binds_ok_p(bs: Val, sq: Val) -> Val {
    if bs.is_none() {
        true
    } else {
        let bn = xa_air_l_let_bind_name(head(bs));
        if (!bn.is_none()) {
            if (sq.is_none() || (xa_sb_has_p(head(bn), sq)).is_none()) {
                xa_air_l_cond_let_binds_ok_p(tail(bs), sq)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Lower a well-formed `let`/`let*` in test position: bindings evaluate exactly as in value position, then the body
/// runs in test position (`xa-air-l-eval-cond-body`) and the branch scopes revert to `env`.
pub fn xa_air_l_eval_cond_let(seq_p: Val, args: Val, env: Val, true_blk: Val, false_blk: Val, allow_t: Val, allow_f: Val, kstk: Val, st: Val) -> Val {
    let bs = head(args);
    let body = tail(args);
    if bs.is_none() {
        xa_air_l_eval_cond_body(body, env, true_blk, false_blk, allow_t, allow_f, None, kstk, st)
    } else {
        let b0 = xa_air_l_let_bind_name(head(bs));
        xa_air_l_eval(nth(1, b0), env, None, 1, cons(
            if al_truthy(&(seq_p)) {
                vec![
                    sym("cond-letstar-rhs"),
                    head(b0),
                    tail(bs),
                    body,
                    env,
                    true_blk,
                    false_blk,
                    allow_t,
                    allow_f,
                    env
                ]
            } else {
                vec![
                    sym("cond-let-rhs"),
                    head(b0),
                    tail(bs),
                    None,
                    body,
                    env,
                    true_blk,
                    false_blk,
                    allow_t,
                    allow_f
                ]
            },
            kstk
        ), st)
    }
}

/// Emit a chain of `h.null?`/`h.eq`/`h.equal` branches testing a `case` subject against one clause's literal keys.
pub fn xa_air_l_eval_case_keys(keys: Val, subj: Val, hit_blk: Val, next_blk: Val, env: Val, kstk: Val, st: Val) -> Val {
    if keys.is_none() {
        let st1 = xa_air_l_close_blk(xa_air_l_jump_term(next_blk, None, st), st);
        xa_air_l_cont(vec![sym("case-keys-done")], kstk, st1)
    } else {
        let k = head(keys);
        let rem = tail(keys);
        let kr = (if k.is_none() { xa_air_l_emit1("c", "b1", "h.null?", vec![vec![sym("var"), subj]], st) } else { (if al_eq(k, true) { {
            let r0 = xa_air_l_emit_t(st);
            let r1 = xa_air_l_emit1("c", "b1", "h.eq", vec![vec![sym("var"), subj], vec![sym("var"), head(r0)]], tail(r0));
            r1
        } } else { (if (numberp(k) && al_truthy(&(xa_air_l_fixnum_fits(k)))) { {
            let r0 = xa_air_l_emit_int(k, st);
            let r1 = xa_air_l_emit1("c", "b1", "h.eq", vec![vec![sym("var"), subj], vec![sym("var"), head(r0)]], tail(r0));
            r1
        } } else { (if symbolp(k) { {
            let r0 = xa_air_l_emit_sym(symbol_to_string(k), st);
            let r1 = xa_air_l_emit1("c", "b1", "h.eq", vec![vec![sym("var"), subj], vec![sym("var"), head(r0)]], tail(r0));
            r1
        } } else { {
            let r0 = xa_air_l_quote_eval(k, st);
            let r1 = xa_air_l_emit1("c", "b1", "h.equal", vec![vec![sym("var"), subj], vec![sym("var"), head(r0)]], tail(r0));
            r1
        } }) }) }) });
        let cvar = head(kr);
        let st1 = tail(kr);
        if rem.is_none() {
            let st2 = xa_air_l_close_blk(xa_air_l_br_term(cvar, hit_blk, next_blk, st1), st1);
            xa_air_l_cont(vec![sym("case-keys-done")], kstk, st2)
        } else {
            let br = xa_air_l_fresh_blk("ck_", st1);
            let nk = head(br);
            let __th_1 = br;
            let __th_2 = tail(__th_1);
            let __th_3 = xa_air_l_close_blk(xa_air_l_br_term(cvar, hit_blk, nk, tail(br)), __th_2);
            let __th_4 = xa_air_l_open_blk_mut(nk, None, None, __th_3);
            xa_air_l_eval_case_keys(rem, subj, hit_blk, next_blk, env, kstk, __th_4)
        }
    }
}

/// Advance lowering through `case` clauses one by one, dispatching key tests or default/fallback `nil` arms.
pub fn xa_air_l_step_case_clause(cls: Val, subj: Val, env: Val, in_tail: Val, want_mv: Val, jblk: Val, jcnt: Val, kstk: Val, st: Val) -> Val {
    if cls.is_none() {
        let nr = xa_air_l_emit_nil(st);
        xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, cons(vec![sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), tail(nr))
    } else {
        let cl = head(cls);
        let rem = tail(cls);
        if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            xa_air_l_cont(vec![sym("err"), "air-lower: malformed case clause"], kstk, st)
        } else {
            let hd = head(cl);
            let body = tail(cl);
            if al_truthy(&(xa_air_l_is_case_default_p(hd))) {
                xa_air_l_eval_seq(body, env, in_tail, want_mv, cons(vec![sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), st)
            } else if (pairp(hd) && (!al_truthy(&(xa_air_proper_list_p(hd))))) {
                xa_air_l_cont(vec![sym("err"), "air-lower: malformed case key list"], kstk, st)
            } else {
                let keys = (if hd.is_none() { None } else { (if pairp(hd) { hd } else { vec![hd] }) });
                if keys.is_none() {
                    xa_air_l_step_case_clause(rem, subj, env, in_tail, want_mv, jblk, jcnt, kstk, st)
                } else {
                    let brh = xa_air_l_fresh_blk("chit_", st);
                    let hit_b = head(brh);
                    let brn = xa_air_l_fresh_blk("cnxt_", tail(brh));
                    let nxt_b = head(brn);
                    let st1 = tail(brn);
                    xa_air_l_eval_case_keys(keys, subj, hit_b, nxt_b, env, cons(
                        vec![sym("case-after-keys"), hit_b, nxt_b, body, rem, subj, env, in_tail, want_mv, jblk, jcnt],
                        kstk
                    ), st1)
                }
            }
        }
    }
}

/// Advance lowering through `cond` clauses, handling default clauses, 1-element value-returning tests,
/// and guarded test/body arms.
pub fn xa_air_l_step_cond_clause(cls: Val, env: Val, in_tail: Val, want_mv: Val, jblk: Val, jcnt: Val, kstk: Val, st: Val) -> Val {
    if cls.is_none() {
        let nr = xa_air_l_emit_nil(st);
        xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, cons(vec![sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), tail(nr))
    } else {
        let cl = head(cls);
        let rem = tail(cls);
        if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            xa_air_l_cont(vec![sym("err"), "air-lower: malformed cond clause"], kstk, st)
        } else {
            let tst = head(cl);
            let body = tail(cl);
            if al_truthy(&(xa_air_l_is_cond_default_p(tst, env, xa_air_l_st_fnsigs(st)))) {
                if body.is_none() {
                    let tr = xa_air_l_emit_t(st);
                    xa_air_l_return(vec![sym("ok"), head(tr)], in_tail, want_mv, cons(vec![sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), tail(tr))
                } else {
                    xa_air_l_eval_seq(body, env, in_tail, want_mv, cons(vec![sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), st)
                }
            } else if ((!body.is_none()) && (numberp(tst) || stringp(tst))) {
                xa_air_l_eval_seq(body, env, in_tail, want_mv, cons(vec![sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), st)
            } else if body.is_none() {
                xa_air_l_eval(tst, env, None, 1, cons(vec![sym("cond-1test"), rem, env, in_tail, want_mv, jblk, jcnt], kstk), st)
            } else {
                let brt = xa_air_l_fresh_blk("cth_", st);
                let thn_b = head(brt);
                let bre = xa_air_l_fresh_blk("cel_", tail(brt));
                let els_b = head(bre);
                let st1 = tail(bre);
                xa_air_l_eval_cond(tst, env, thn_b, els_b, true, true, cons(vec![sym("cond-after-test"), thn_b, els_b, body, rem, env, in_tail, want_mv, jblk, jcnt], kstk), st1)
            }
        }
    }
}

/// Return t when `rt-name` is one of the 6 scalar FFI builtins lowered inline to AIR-L.
pub fn xa_air_l_ffi_inline_p(rt_name: Val) -> Val {
    (
        (rt_name == "rt_ffi_ptr_add") ||
        (
            (rt_name == "rt_ffi_read_i64") ||
            (
                (rt_name == "rt_ffi_write_i64") ||
                (
                    (rt_name == "rt_ffi_read_u8") ||
                    ((rt_name == "rt_ffi_write_u8") || (rt_name == "rt_ffi_write_f64"))
                )
            )
        )
    )
}

/// Shared helper: convert the fixnum-sum result `(sum . st)` from `xa-air-l-emit-ffi-addr-guard` into a
/// cap-ffi-tagged raw foreign pointer; returns `(ptr-var . st)` for the open fast block.
pub fn xa_air_l_emit_ffi_addr_ptr(gr: Val) -> Val {
    let addr = xa_air_l_emit1("ffa", "i64", "l.shr", vec![vec![sym("var"), head(gr)], vec![sym("imm-i"), 3]], tail(gr));
    xa_air_l_emit1_attrs("ffp", "ptr", "l.i64.to.ptr", vec![vec![sym("var"), head(addr)]], vec![vec!["cap", "ffi"]], tail(addr))
}

/// Guard inline scalar FFI base pointer and offset as fixnums with `wp > 0` and non-wrapping sum; branch to
/// `b-cold` on any edge case and leave the fast block open returning `(sum . st)`.
pub fn xa_air_l_emit_ffi_addr_guard(pv: Val, offv: Val, allow_zero_sum_p: Val, b_cold: Val, st: Val) -> Val {
    let wpr = xa_air_l_emit1("fpw", "i64", "l.val.bits", vec![vec![sym("var"), pv]], st);
    let wp = head(wpr);
    let ptg = xa_air_l_emit1("fpt", "i64", "l.and", vec![vec![sym("var"), wp], vec![sym("imm-i"), 7]], tail(wpr));
    let pfix = xa_air_l_emit1("fpf", "b1", "l.eq", vec![vec![sym("var"), head(ptg)], vec![sym("imm-i"), 0]], tail(ptg));
    let bp1 = xa_air_l_fresh_blk("ffp_", tail(pfix));
    let st1 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        vec![
            vec![sym("var"), head(pfix)],
            vec![sym("blk-ref"), head(bp1), None],
            vec![sym("blk-ref"), b_cold, None]
        ],
        None,
        None
    ), tail(bp1));
    let st1o = xa_air_l_open_blk(head(bp1), None, None, st1);
    let ppos = xa_air_l_emit1("fpp", "b1", "l.gt", vec![vec![sym("var"), wp], vec![sym("imm-i"), 0]], st1o);
    let bp2 = xa_air_l_fresh_blk("ffo_", tail(ppos));
    let st2 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        vec![
            vec![sym("var"), head(ppos)],
            vec![sym("blk-ref"), head(bp2), None],
            vec![sym("blk-ref"), b_cold, None]
        ],
        None,
        None
    ), tail(bp2));
    let st2o = xa_air_l_open_blk(head(bp2), None, None, st2);
    let wor = xa_air_l_emit1("fow", "i64", "l.val.bits", vec![vec![sym("var"), offv]], st2o);
    let wo = head(wor);
    let otg = xa_air_l_emit1("fot", "i64", "l.and", vec![vec![sym("var"), wo], vec![sym("imm-i"), 7]], tail(wor));
    let ofix = xa_air_l_emit1("fof", "b1", "l.eq", vec![vec![sym("var"), head(otg)], vec![sym("imm-i"), 0]], tail(otg));
    let bp3 = xa_air_l_fresh_blk("ffs_", tail(ofix));
    let st3 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        vec![
            vec![sym("var"), head(ofix)],
            vec![sym("blk-ref"), head(bp3), None],
            vec![sym("blk-ref"), b_cold, None]
        ],
        None,
        None
    ), tail(bp3));
    let st3o = xa_air_l_open_blk(head(bp3), None, None, st3);
    let sumr = xa_air_l_emit1("fsu", "i64", "l.add", vec![vec![sym("var"), wp], vec![sym("var"), wo]], st3o);
    let sum_2 = head(sumr);
    let sok = xa_air_l_emit1("fsk", "b1", (if al_truthy(&(allow_zero_sum_p)) { "l.ge" } else { "l.gt" }), vec![vec![sym("var"), sum_2], vec![sym("imm-i"), 0]], tail(sumr));
    let bfast = xa_air_l_fresh_blk("fff_", tail(sok));
    let st4 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        vec![
            vec![sym("var"), head(sok)],
            vec![sym("blk-ref"), head(bfast), None],
            vec![sym("blk-ref"), b_cold, None]
        ],
        None,
        None
    ), tail(bfast));
    cons(sum_2, xa_air_l_open_blk(head(bfast), None, None, st4))
}

/// Guard an inline FFI write value as a fixnum (and in `[0..255]` when `u8-p` is true), branching to
/// `b-cold` on failure and returning `(wv . st)` in the open fast block.
pub fn xa_air_l_emit_ffi_val_guard(vv: Val, u8_p: Val, b_cold: Val, st: Val) -> Val {
    let wvr = xa_air_l_emit1("fvw", "i64", "l.val.bits", vec![vec![sym("var"), vv]], st);
    let wv = head(wvr);
    let vtg = xa_air_l_emit1("fvt", "i64", "l.and", vec![vec![sym("var"), wv], vec![sym("imm-i"), 7]], tail(wvr));
    let vfix = xa_air_l_emit1("fvf", "b1", "l.eq", vec![vec![sym("var"), head(vtg)], vec![sym("imm-i"), 0]], tail(vtg));
    let bv1 = xa_air_l_fresh_blk("ffv_", tail(vfix));
    let st1 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        vec![
            vec![sym("var"), head(vfix)],
            vec![sym("blk-ref"), head(bv1), None],
            vec![sym("blk-ref"), b_cold, None]
        ],
        None,
        None
    ), tail(bv1));
    let st1o = xa_air_l_open_blk(head(bv1), None, None, st1);
    if u8_p.is_none() {
        cons(wv, st1o)
    } else {
        let vok = xa_air_l_emit1("fvu", "b1", "l.ule", vec![vec![sym("var"), wv], vec![sym("imm-i"), 2040]], st1o);
        let bv2 = xa_air_l_fresh_blk("ffb_", tail(vok));
        let st2 = xa_air_l_close_blk(xa_air_mk_term(
            "br",
            vec![
                vec![sym("var"), head(vok)],
                vec![sym("blk-ref"), head(bv2), None],
                vec![sym("blk-ref"), b_cold, None]
            ],
            None,
            None
        ), tail(bv2));
        cons(wv, xa_air_l_open_blk(head(bv2), None, None, st2))
    }
}

/// Emit the cold `call.rt` fallback block for an inline scalar FFI op and open `b-join` with its `val` result.
pub fn xa_air_l_emit_ffi_cold_join(rt_name: Val, vnames: Val, b_cold: Val, b_join: Val, st: Val) -> Val {
    let stc = xa_air_l_open_blk(b_cold, None, vec!["cold"], st);
    let cargs = cons(vec![sym("imm-sym"), rt_name], xa_air_l_map_vars(vnames, None));
    let cr = xa_air_l_emit1_attrs("ffc", "val", "call.rt", cargs, vec![vec!["cap", "ffi"]], stc);
    let st1 = xa_air_l_close_blk(xa_air_mk_term(
        "jump",
        vec![vec![sym("blk-ref"), b_join, vec![vec![sym("var"), head(cr)]]]],
        None,
        None
    ), tail(cr));
    let resr = xa_air_l_fresh_val("ffr_", st1);
    cons(head(resr), xa_air_l_open_blk(b_join, vec![vec![head(resr), "val", None]], None, tail(resr)))
}

/// Lower scalar FFI builtins (`ffi-ptr-add`, `ffi-read/write-i64`, `ffi-read/write-u8`) to inline AIR-L fast paths,
/// using `call.rt rt_ffi_*` on edge cases and, for memory accesses, in a Tier-1 sandbox (its entry gate refuses).
pub fn xa_air_l_emit_ffi_scalar(rt_name: Val, vnames: Val, st: Val) -> Val {
    let bc = xa_air_l_fresh_blk("ffcl_", st);
    let bj = xa_air_l_fresh_blk("ffjn_", tail(bc));
    let b_cold = head(bc);
    let b_join = head(bj);
    let st0 = (if (rt_name == "rt_ffi_ptr_add") { tail(bj) } else { xa_air_l_emit_sb2_br(b_cold, tail(bj)) });
    let pv = nth(0, vnames);
    let offv = nth(1, vnames);
    if (rt_name == "rt_ffi_ptr_add") {
        let gr = xa_air_l_emit_ffi_addr_guard(pv, offv, true, b_cold, st0);
        let fwr = xa_air_l_emit1_attrs("ffx", "val", "l.fix.word", vec![vec![sym("var"), head(gr)]], vec![vec!["tag0", true]], tail(gr));
        let stf = xa_air_l_close_blk(xa_air_mk_term(
            "jump",
            vec![vec![sym("blk-ref"), b_join, vec![vec![sym("var"), head(fwr)]]]],
            None,
            None
        ), tail(fwr));
        xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)
    } else if (rt_name == "rt_ffi_read_i64") {
        let gr = xa_air_l_emit_ffi_addr_guard(pv, offv, None, b_cold, st0);
        let ptr = xa_air_l_emit_ffi_addr_ptr(gr);
        let raw = xa_air_l_emit1("ffv", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(ptr)], vec![sym("imm-i"), 0]], tail(ptr));
        let sh = xa_air_l_emit1("ffh", "i64", "l.shl", vec![vec![sym("var"), head(raw)], vec![sym("imm-i"), 3]], tail(raw));
        let chk = xa_air_l_emit1("ffk", "i64", "l.sar", vec![vec![sym("var"), head(sh)], vec![sym("imm-i"), 3]], tail(sh));
        let fits = xa_air_l_emit1("ffq", "b1", "l.eq", vec![vec![sym("var"), head(chk)], vec![sym("var"), head(raw)]], tail(chk));
        let bok = xa_air_l_fresh_blk("ffok_", tail(fits));
        let st1 = xa_air_l_close_blk(xa_air_mk_term(
            "br",
            vec![
                vec![sym("var"), head(fits)],
                vec![sym("blk-ref"), head(bok), None],
                vec![sym("blk-ref"), b_cold, None]
            ],
            None,
            None
        ), tail(bok));
        let fwr = xa_air_l_emit1_attrs("ffx", "val", "l.fix.word", vec![vec![sym("var"), head(sh)]], vec![vec!["tag0", true]], xa_air_l_open_blk(head(bok), None, None, st1));
        let stf = xa_air_l_close_blk(xa_air_mk_term(
            "jump",
            vec![vec![sym("blk-ref"), b_join, vec![vec![sym("var"), head(fwr)]]]],
            None,
            None
        ), tail(fwr));
        xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)
    } else if (rt_name == "rt_ffi_write_i64") {
        let gr = xa_air_l_emit_ffi_addr_guard(pv, offv, None, b_cold, st0);
        let vr = xa_air_l_emit_ffi_val_guard(nth(2, vnames), None, b_cold, tail(gr));
        let ptr = xa_air_l_emit_ffi_addr_ptr(cons(head(gr), tail(vr)));
        let iv = xa_air_l_emit1("ffi", "i64", "l.sar", vec![vec![sym("var"), head(vr)], vec![sym("imm-i"), 3]], tail(ptr));
        let sts = xa_air_l_emit_0("l.store", vec![
            vec![sym("imm-type"), "i64"],
            vec![sym("var"), head(ptr)],
            vec![sym("imm-i"), 0],
            vec![sym("var"), head(iv)]
        ], tail(iv));
        let nr = xa_air_l_emit_nil(sts);
        let stf = xa_air_l_close_blk(xa_air_mk_term(
            "jump",
            vec![vec![sym("blk-ref"), b_join, vec![vec![sym("var"), head(nr)]]]],
            None,
            None
        ), tail(nr));
        xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)
    } else if (rt_name == "rt_ffi_read_u8") {
        let gr = xa_air_l_emit_ffi_addr_guard(pv, offv, None, b_cold, st0);
        let ptr = xa_air_l_emit_ffi_addr_ptr(gr);
        let br = xa_air_l_emit1("ffb", "i8", "l.load", vec![vec![sym("imm-type"), "i8"], vec![sym("var"), head(ptr)], vec![sym("imm-i"), 0]], tail(ptr));
        let zr = xa_air_l_emit1("ffz", "i64", "l.zext", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(br)]], tail(br));
        let sh = xa_air_l_emit1("ffh", "i64", "l.shl", vec![vec![sym("var"), head(zr)], vec![sym("imm-i"), 3]], tail(zr));
        let fwr = xa_air_l_emit1_attrs("ffx", "val", "l.fix.word", vec![vec![sym("var"), head(sh)]], vec![vec!["tag0", true]], tail(sh));
        let stf = xa_air_l_close_blk(xa_air_mk_term(
            "jump",
            vec![vec![sym("blk-ref"), b_join, vec![vec![sym("var"), head(fwr)]]]],
            None,
            None
        ), tail(fwr));
        xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)
    } else if (rt_name == "rt_ffi_write_f64") {
        let gr = xa_air_l_emit_ffi_addr_guard(pv, offv, None, b_cold, st0);
        let wvr = xa_air_l_emit1("fvw", "i64", "l.val.bits", vec![vec![sym("var"), nth(2, vnames)]], tail(gr));
        let vtg = xa_air_l_emit1("fvt", "i64", "l.and", vec![vec![sym("var"), head(wvr)], vec![sym("imm-i"), 7]], tail(wvr));
        let vok1 = xa_air_l_emit1("fv1", "b1", "l.eq", vec![vec![sym("var"), head(vtg)], vec![sym("imm-i"), 5]], tail(vtg));
        let bv1 = xa_air_l_fresh_blk("ffvf_", tail(vok1));
        let st1o = xa_air_l_open_blk(head(bv1), None, None, xa_air_l_close_blk(xa_air_mk_term(
            "br",
            vec![
                vec![sym("var"), head(vok1)],
                vec![sym("blk-ref"), head(bv1), None],
                vec![sym("blk-ref"), b_cold, None]
            ],
            None,
            None
        ), tail(bv1)));
        let hoff = xa_air_l_emit1("fvo", "i64", "l.sub", vec![vec![sym("var"), head(wvr)], vec![sym("imm-i"), 5]], st1o);
        let hp = xa_air_l_emit1_attrs("fvhp", "ptr", "l.i64.to.ptr", vec![vec![sym("var"), head(hoff)]], vec![vec!["cap", "ffi"]], tail(hoff));
        let hdr = xa_air_l_emit1("fvh", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(hp)], vec![sym("imm-i"), 0]], tail(hp));
        let sub = xa_air_l_emit1("fvs", "i64", "l.and", vec![vec![sym("var"), head(hdr)], vec![sym("imm-i"), 248]], tail(hdr));
        let vok2 = xa_air_l_emit1("fv2", "b1", "l.eq", vec![vec![sym("var"), head(sub)], vec![sym("imm-i"), 216]], tail(sub));
        let bv2 = xa_air_l_fresh_blk("ffvf2_", tail(vok2));
        let st2o = xa_air_l_open_blk(head(bv2), None, None, xa_air_l_close_blk(xa_air_mk_term(
            "br",
            vec![
                vec![sym("var"), head(vok2)],
                vec![sym("blk-ref"), head(bv2), None],
                vec![sym("blk-ref"), b_cold, None]
            ],
            None,
            None
        ), tail(bv2)));
        let payld = xa_air_l_emit1("fvf", "f64", "l.load", vec![vec![sym("imm-type"), "f64"], vec![sym("var"), head(hp)], vec![sym("imm-i"), 8]], st2o);
        let ptr = xa_air_l_emit_ffi_addr_ptr(cons(head(gr), tail(payld)));
        let sts = xa_air_l_emit_0("l.store", vec![
            vec![sym("imm-type"), "f64"],
            vec![sym("var"), head(ptr)],
            vec![sym("imm-i"), 0],
            vec![sym("var"), head(payld)]
        ], tail(ptr));
        let nr = xa_air_l_emit_nil(sts);
        let stf = xa_air_l_close_blk(xa_air_mk_term(
            "jump",
            vec![vec![sym("blk-ref"), b_join, vec![vec![sym("var"), head(nr)]]]],
            None,
            None
        ), tail(nr));
        xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)
    } else {
        let gr = xa_air_l_emit_ffi_addr_guard(pv, offv, None, b_cold, st0);
        let vr = xa_air_l_emit_ffi_val_guard(nth(2, vnames), true, b_cold, tail(gr));
        let ptr = xa_air_l_emit_ffi_addr_ptr(cons(head(gr), tail(vr)));
        let iv = xa_air_l_emit1("ffi", "i64", "l.shr", vec![vec![sym("var"), head(vr)], vec![sym("imm-i"), 3]], tail(ptr));
        let bv = xa_air_l_emit1("ffb", "i8", "l.trunc", vec![vec![sym("imm-type"), "i8"], vec![sym("var"), head(iv)]], tail(iv));
        let sts = xa_air_l_emit_0("l.store", vec![
            vec![sym("imm-type"), "i8"],
            vec![sym("var"), head(ptr)],
            vec![sym("imm-i"), 0],
            vec![sym("var"), head(bv)]
        ], tail(bv));
        let nr = xa_air_l_emit_nil(sts);
        let stf = xa_air_l_close_blk(xa_air_mk_term(
            "jump",
            vec![vec![sym("blk-ref"), b_join, vec![vec![sym("var"), head(nr)]]]],
            None,
            None
        ), tail(nr));
        xa_air_l_emit_ffi_cold_join(rt_name, vnames, b_cold, b_join, stf)
    }
}

/// Emit the AIR-H instruction or terminator for a planned primitive, raw-struct op, direct call, runtime
/// call, or closure call after all arguments are evaluated.
pub fn xa_air_l_finish_args(tag: Val, data: Val, vnames: Val, env: Val, kstk: Val, st: Val) -> Val {
    if al_eq(tag, sym("values")) {
        let in_tail = nth(0, data);
        let want_mv = nth(1, data);
        xa_air_l_return(vec![sym("mv"), vnames], in_tail, want_mv, kstk, st)
    } else if al_eq(tag, sym("prim-h")) {
        let r = xa_air_l_emit1("v", "val", nth(0, data), xa_air_l_map_vars(vnames, None), st);
        xa_air_l_return(vec![sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
    } else if al_eq(tag, sym("prim-pair2")) {
        let r1 = xa_air_l_emit1("v", "val", nth(0, data), vec![vec![sym("var"), head(vnames)]], st);
        let r2 = xa_air_l_emit1("v", "val", nth(1, data), vec![vec![sym("var"), head(r1)]], tail(r1));
        xa_air_l_return(vec![sym("ok"), head(r2)], nth(2, data), nth(3, data), kstk, tail(r2))
    } else if al_eq(tag, sym("prim-null")) {
        let rc = xa_air_l_emit1("c", "b1", "h.null?", vec![vec![sym("var"), head(vnames)]], st);
        let rb = xa_air_l_b1_to_val(head(rc), tail(rc));
        xa_air_l_return(vec![sym("ok"), head(rb)], nth(0, data), nth(1, data), kstk, tail(rb))
    } else if al_eq(tag, sym("prim-is")) {
        let rc = xa_air_l_emit1("c", "b1", "h.is", vec![vec![sym("imm-kind"), nth(0, data)], vec![sym("var"), head(vnames)]], st);
        let rb = xa_air_l_b1_to_val(head(rc), tail(rc));
        xa_air_l_return(vec![sym("ok"), head(rb)], nth(1, data), nth(2, data), kstk, tail(rb))
    } else if al_eq(tag, sym("val-cmp")) {
        let rc = xa_air_l_emit1("c", "b1", nth(0, data), xa_air_l_map_vars(vnames, None), st);
        let rb = xa_air_l_b1_to_val(head(rc), tail(rc));
        xa_air_l_return(vec![sym("ok"), head(rb)], nth(1, data), nth(2, data), kstk, tail(rb))
    } else if al_eq(tag, sym("prim-add")) {
        if vnames.is_none() {
            let r = xa_air_l_emit_int(0, st);
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        } else if tail(vnames).is_none() {
            let rz = xa_air_l_emit_int(0, st);
            let r = xa_air_l_emit1("v", "val", "h.add", vec![vec![sym("var"), head(vnames)], vec![sym("var"), head(rz)]], tail(rz));
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        } else {
            let r = xa_air_l_fold_arith("h.add", vnames, st);
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        }
    } else if al_eq(tag, sym("prim-sub")) {
        if tail(vnames).is_none() {
            let rz = xa_air_l_emit_int(0, st);
            let r = xa_air_l_emit1("v", "val", "h.sub", vec![vec![sym("var"), head(rz)], vec![sym("var"), head(vnames)]], tail(rz));
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        } else {
            let r = xa_air_l_fold_arith("h.sub", vnames, st);
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        }
    } else if al_eq(tag, sym("prim-mul")) {
        if vnames.is_none() {
            let r = xa_air_l_emit_int(1, st);
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        } else if tail(vnames).is_none() {
            let ro = xa_air_l_emit_int(1, st);
            let r = xa_air_l_emit1("v", "val", "h.mul", vec![vec![sym("var"), head(vnames)], vec![sym("var"), head(ro)]], tail(ro));
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        } else {
            let r = xa_air_l_fold_arith("h.mul", vnames, st);
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        }
    } else if al_eq(tag, sym("prim-div")) {
        let r = xa_air_l_fold_binop_loop("h.div", head(vnames), tail(vnames), st);
        xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
    } else if al_eq(tag, sym("prim-fxsub")) {
        if tail(vnames).is_none() {
            let rz = xa_air_l_emit_int(0, st);
            let r = xa_air_l_emit1("v", "val", "h.fx.sub", vec![vec![sym("var"), head(rz)], vec![sym("var"), head(vnames)]], tail(rz));
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        } else {
            let r = xa_air_l_emit1("v", "val", "h.fx.sub", xa_air_l_map_vars(vnames, None), st);
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        }
    } else if al_eq(tag, sym("prim-list")) {
        if vnames.is_none() {
            let rn = xa_air_l_emit_nil(st);
            xa_air_l_return(vec![sym("ok"), head(rn)], nth(0, data), nth(1, data), kstk, tail(rn))
        } else {
            let rn = xa_air_l_emit_nil(st);
            let rl = xa_air_l_build_list_loop(reverse(vnames), head(rn), tail(rn));
            xa_air_l_return(vec![sym("ok"), head(rl)], nth(0, data), nth(1, data), kstk, tail(rl))
        }
    } else if al_eq(tag, sym("prim-cat")) {
        if vnames.is_none() {
            let r = xa_air_l_emit_str_const("", st);
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        } else if tail(vnames).is_none() {
            let re = xa_air_l_emit_str_const("", st);
            let rc = xa_air_l_emit1("s", "val", "h.str.cat", vec![vec![sym("var"), head(vnames)], vec![sym("var"), head(re)]], tail(re));
            xa_air_l_return(vec![sym("ok"), head(rc)], nth(0, data), nth(1, data), kstk, tail(rc))
        } else {
            let r = xa_air_l_emit1("v", "val", "h.str.cat", xa_air_l_map_vars(vnames, None), st);
            xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
        }
    } else if al_eq(tag, sym("prim-map")) {
        let rm = xa_air_l_emit1("m", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_make_map"]], st);
        let rp = xa_air_l_build_map_loop(vnames, head(rm), tail(rm));
        xa_air_l_return(vec![sym("ok"), head(rp)], nth(0, data), nth(1, data), kstk, tail(rp))
    } else if al_eq(tag, sym("prim-call-rt")) {
        let rt_name = nth(0, data);
        let cap = nth(1, data);
        let in_tail = nth(2, data);
        let want_mv = nth(3, data);
        let xattrs = xa_air_l_nth_or_nil(data, 4);
        let attrs = (if cap.is_none() { xattrs } else { cons(vec!["cap", cap], xattrs) });
        let st1 = (if cap.is_none() { st } else { xa_air_l_st_add_cap(st, xa_air_cap_bit(cap)) });
        let mv_rt_p = (
            (rt_name == "rt_b_apply") ||
            ((rt_name == "rt_b_funcall") || (rt_name == "rt_ffi_f64_dot_norm_ptr"))
        );
        let rcnt = xa_air_l_st_retcnt(st1);
        let eff_mv0 = if (al_truthy(&(in_tail)) && (xa_air_l_retcnt_capacity(rcnt) > want_mv)) {
            xa_air_l_retcnt_capacity(rcnt)
        } else {
            want_mv
        };
        let eff_mv = (if ((rt_name == "rt_ffi_f64_dot_norm_ptr") && (eff_mv0 < 2)) { 2 } else { eff_mv0 });
        let call_args = cons(vec![sym("imm-sym"), rt_name], xa_air_l_map_vars(vnames, None));
        let tg = xa_air_l_tail_retguard_kind(st1);
        let tg_ok = (tg.is_none() || stringp(tg));
        if ((rt_name == "rt_b_funcall") && pairp(vnames) && (xa_list_len(tail(vnames)) > 1030)) {
            xa_air_l_cont(vec![sym("err"), "Too many call arguments (max 1030)"], kstk, st1)
        } else if ((rt_name == "rt_b_funcall") &&
            pairp(vnames) &&
            al_truthy(&(in_tail)) &&
            al_truthy(&(tg_ok)) &&
            (xa_air_l_st_adepth(st1) == 0) &&
            xa_air_l_st_cstack(st1).is_none()) {
            let a0 = (if cap.is_none() { vec![vec!["pure", true]] } else { None });
            let a1 = (if stringp(tg) { cons(vec!["ret-guard", tg], a0) } else { a0 });
            let st2 = xa_air_l_close_blk(xa_air_mk_term("tailcall.clo", xa_air_l_map_vars(vnames, None), None, a1), st1);
            xa_air_l_cont(vec![sym("term")], kstk, st2)
        } else if (al_truthy(&(mv_rt_p)) &&
            al_truthy(&(in_tail)) &&
            al_truthy(&(tg_ok)) &&
            (xa_air_l_st_adepth(st1) == 0) &&
            xa_air_l_st_cstack(st1).is_none()) {
            let a1 = (if stringp(tg) { cons(vec!["ret-guard", tg], attrs) } else { attrs });
            let st2 = xa_air_l_close_blk(xa_air_mk_term("tailcall.rt", call_args, None, a1), st1);
            xa_air_l_cont(vec![sym("term")], kstk, st2)
        } else if (al_truthy(&(mv_rt_p)) && (eff_mv > 8)) {
            xa_air_l_cont(vec![sym("err"), "air-lower: call.rt exceeds max 8 return values"], kstk, st1)
        } else if (al_truthy(&(mv_rt_p)) && (eff_mv > 1)) {
            let r = xa_air_l_emit_mv("r", eff_mv, "call.rt", call_args, attrs, st1);
            xa_air_l_return(vec![sym("mv"), head(r), None, "call"], in_tail, want_mv, kstk, tail(r))
        } else if al_truthy(&(xa_air_l_ffi_inline_p(rt_name))) {
            let r = xa_air_l_emit_ffi_scalar(rt_name, vnames, st1);
            xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        } else {
            let r = xa_air_l_emit1_attrs("r", "val", "call.rt", call_args, attrs, st1);
            xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        }
    } else if al_eq(tag, sym("prim-ffi-null-ptr")) {
        let r = xa_air_l_emit_int(0, st);
        xa_air_l_return(vec![sym("ok"), head(r)], nth(0, data), nth(1, data), kstk, tail(r))
    } else if al_eq(tag, sym("prim-ffi-ptr-null-p")) {
        let rz = xa_air_l_emit_int(0, st);
        let rc = xa_air_l_emit1("c", "b1", "h.eq", vec![vec![sym("var"), head(vnames)], vec![sym("var"), head(rz)]], tail(rz));
        let rb = xa_air_l_b1_to_val(head(rc), tail(rc));
        xa_air_l_return(vec![sym("ok"), head(rb)], nth(0, data), nth(1, data), kstk, tail(rb))
    } else if al_eq(tag, sym("call-ext")) {
        let csym = nth(0, data);
        let params = nth(1, data);
        let rty = nth(2, data);
        let in_tail = nth(3, data);
        let want_mv = nth(4, data);
        let st0 = xa_air_l_emit_ffi_sb_gate(xa_air_l_st_add_cap(st, 512));
        let mr = xa_air_l_ext_marshal_args(vnames, params, None, 0, st0);
        let raw_ops = nth(0, mr);
        let cstr_cnt = nth(1, mr);
        let st1 = nth(2, mr);
        let cargs = cons(vec![sym("imm-sym"), csym], cons(vec![sym("imm-i"), 0], raw_ops));
        let attrs = vec![vec!["cap", "ffi"]];
        let cr = xa_air_l_ext_emit_call(rty, cargs, attrs, st1);
        let raw_ret = head(cr);
        let st2 = xa_air_l_ext_emit_cleanups(cstr_cnt, tail(cr));
        let ur = xa_air_l_ext_unmarshal_ret(rty, raw_ret, st2);
        xa_air_l_return(vec![sym("ok"), head(ur)], in_tail, want_mv, kstk, tail(ur))
    } else if al_eq(tag, sym("prim-error")) {
        if vnames.is_none() {
            let rm = xa_air_l_emit_str_const("error", st);
            let st1 = xa_air_l_close_blk(xa_air_mk_term("trap", vec![vec![sym("imm-sym"), "user"], vec![sym("var"), head(rm)]], None, None), tail(rm));
            xa_air_l_cont(vec![sym("term")], kstk, st1)
        } else {
            let st1 = xa_air_l_close_blk(xa_air_mk_term(
                "trap",
                cons(vec![sym("imm-sym"), "user"], xa_air_l_map_vars(vnames, None)),
                None,
                None
            ), st);
            xa_air_l_cont(vec![sym("term")], kstk, st1)
        }
    } else if al_eq(tag, sym("raw-f64-struct")) {
        let r = xa_air_l_emit_raw_f64_struct(nth(0, data), vnames, st);
        xa_air_l_return(vec![sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
    } else if al_eq(tag, sym("raw-i64-struct")) {
        let r = xa_air_l_emit_raw_i64_struct(nth(0, data), vnames, st);
        xa_air_l_return(vec![sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
    } else if al_eq(tag, sym("raw-f64-ref")) {
        let ci = nth(0, data);
        if numberp(ci) {
            let r = if al_truthy(&(nth(3, data))) {
                xa_air_l_emit_raw_known_f64_ref(nth(0, vnames), ci, st)
            } else {
                xa_air_l_emit_raw_checked_ref(120, nth(0, vnames), ci, st)
            };
            xa_air_l_return(vec![sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
        } else {
            let r = xa_air_l_emit1("rr", "val", "call.rt", cons(vec![sym("imm-sym"), "rt_b_vec_ref"], xa_air_l_map_vars(vnames, None)), st);
            xa_air_l_return(vec![sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
        }
    } else if al_eq(tag, sym("raw-i64-ref")) {
        let ci = nth(0, data);
        if numberp(ci) {
            let r = if al_truthy(&(nth(3, data))) {
                xa_air_l_emit_raw_known_i64_ref(nth(0, vnames), ci, st)
            } else {
                xa_air_l_emit_raw_checked_ref(152, nth(0, vnames), ci, st)
            };
            xa_air_l_return(vec![sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
        } else {
            let r = xa_air_l_emit1("rr", "val", "call.rt", cons(vec![sym("imm-sym"), "rt_b_vec_ref"], xa_air_l_map_vars(vnames, None)), st);
            xa_air_l_return(vec![sym("ok"), head(r)], nth(1, data), nth(2, data), kstk, tail(r))
        }
    } else if al_eq(tag, sym("call-fn")) {
        let fname = nth(0, data);
        let retcnt = nth(1, data);
        let fcaps = nth(2, data);
        let in_tail = nth(3, data);
        let want_mv = nth(4, data);
        let callee_rg = nth(5, data);
        let rcc = nth(7, data);
        let st00 = xa_air_l_st_add_cap(st, fcaps);
        let eff_tail = if al_truthy(&(in_tail)) {
            ((xa_air_l_st_adepth(st00) == 0) && xa_air_l_st_cstack(st00).is_none())
        } else {
            None
        };
        let has_rg = (!(al_truthy(&(xa_air_l_ret_guards_covered_p(xa_air_l_st_retguards(st00), callee_rg)))));
        let self_tgt = xa_air_l_st_selftgt(st00);
        let self_p = if al_truthy(&(eff_tail)) {
            ((fname == xa_air_l_st_fn(st00)) && (xa_list_len(vnames) == xa_air_l_st_arity(st00)))
        } else {
            None
        };
        let cvr = if (rcc.is_none() || al_truthy(&(self_p))) {
            cons(xa_air_l_map_vars(vnames, None), st00)
        } else {
            xa_air_l_rcc_conv_args(vnames, head(rcc), st00, None)
        };
        let vargs = head(cvr);
        let st0 = tail(cvr);
        let callee_rty = (if rcc.is_none() { "val" } else { tail(rcc) });
        let rty_ok = (callee_rty == xa_air_l_rcc_cur_rty(st0));
        let tg = xa_air_l_tail_retguard_kind(st0);
        if (xa_list_len(vnames) > 1030) {
            xa_air_l_cont(vec![sym("err"), "Too many call arguments (max 1030)"], kstk, st0)
        } else if (retcnt > 8) {
            xa_air_l_cont(vec![sym("err"), concat("air-lower: call exceeds max 8 return values calling ", fname)], kstk, st0)
        } else if al_truthy(&(self_p)) {
            let pguards = xa_air_l_st_pguards(st0);
            let pgr = if pguards.is_none() {
                cons(vnames, st0)
            } else {
                xa_air_l_apply_pguards_loop(vnames, pguards, st0, None)
            };
            let sr = if rcc.is_none() {
                cons(xa_air_l_map_vars(head(pgr), None), tail(pgr))
            } else {
                xa_air_l_rcc_conv_args(head(pgr), head(rcc), tail(pgr), None)
            };
            let cvargs = head(sr);
            let __th_1 = tail(sr);
            let __th_2 = xa_air_l_st_set_loophdr(__th_1);
            let __th_3 = xa_air_l_close_blk(xa_air_mk_term("jump", vec![vec![sym("blk-ref"), self_tgt, cvargs]], None, None), __th_2);
            xa_air_l_cont(vec![sym("term")], kstk, __th_3)
        } else if (al_truthy(&(eff_tail)) &&
            (!al_truthy(&(has_rg))) &&
            al_truthy(&(rty_ok)) &&
            ((retcnt == xa_air_l_st_retcnt(st0)) ||
                ((retcnt >= 0) && ((xa_air_l_st_retcnt(st0) < 0) || (retcnt <= xa_air_l_st_retcnt(st0)))))) {
            let st1 = xa_air_l_close_blk(xa_air_mk_term("tailcall", cons(vec![sym("imm-sym"), fname], vargs), None, None), st0);
            xa_air_l_cont(vec![sym("term")], kstk, st1)
        } else if (al_truthy(&(eff_tail)) && stringp(tg) && al_truthy(&(rty_ok))) {
            let st1 = xa_air_l_close_blk(xa_air_mk_term(
                "tailcall",
                cons(vec![sym("imm-sym"), fname], vargs),
                None,
                vec![vec!["ret-guard", tg]]
            ), st0);
            xa_air_l_cont(vec![sym("term")], kstk, st1)
        } else if (retcnt == 0) {
            let st1 = xa_air_l_emit_0("call", cons(vec![sym("imm-sym"), fname], vargs), st0);
            xa_air_l_return(vec![sym("mv"), None], in_tail, want_mv, kstk, st1)
        } else if ((retcnt == 1) && (callee_rty == "f64")) {
            let r = xa_air_l_emit1("rf", "f64", "call", cons(vec![sym("imm-sym"), fname], vargs), st0);
            let b = xa_air_l_emit1_facts("r", "val", "h.f64.box", vec![vec![sym("var"), head(r)]], vec![vec!["kind", "f64"]], tail(r));
            xa_air_l_return(vec![sym("ok"), head(b)], in_tail, want_mv, kstk, tail(b))
        } else if (retcnt == 1) {
            let rg0 = (if (pairp(callee_rg) && tail(callee_rg).is_none()) { head(callee_rg) } else { None });
            let rfact = (if stringp(rg0) { (if (rg0 == "fix") { "fix" } else { (if al_truthy(&(xa_air_l_gk_int_p(rg0))) { None } else { (if (!xa_air_kind_info(rg0).is_none()) { vec!["kind", rg0] } else { None }) }) }) } else { (if pairp(rg0) { (if (al_eq(head(rg0), sym("tup")) ||
                al_eq(head(rg0), sym("struct")) ||
                al_eq(head(rg0), sym("adt")) ||
                al_eq(head(rg0), sym("pvec"))) { vec!["kind", "vec"] } else { (if al_eq(head(rg0), sym("tvec")) { vec!["kind", nth(1, rg0)] } else { (if al_eq(head(rg0), sym("raw-f64-struct")) { vec!["kind", "raw-f64-struct"] } else { (if al_eq(head(rg0), sym("raw-i64-struct")) { vec!["kind", "raw-i64-struct"] } else { None }) }) }) }) } else { None }) });
            let r = if rfact.is_none() {
                xa_air_l_emit1("r", "val", "call", cons(vec![sym("imm-sym"), fname], vargs), st0)
            } else {
                xa_air_l_emit1_facts("r", "val", "call", cons(vec![sym("imm-sym"), fname], vargs), vec![rfact], st0)
            };
            xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        } else {
            let r = xa_air_l_emit_mv("r", xa_air_l_retcnt_capacity(retcnt), "call", cons(vec![sym("imm-sym"), fname], vargs), if (al_truthy(&(nth(6, data))) && (retcnt >= 2)) {
                vec![vec!["mv-exact", true]]
            } else {
                None
            }, st0);
            xa_air_l_return(vec![sym("mv"), head(r), None, (if (retcnt < 0) { "call" } else { None })], in_tail, want_mv, kstk, tail(r))
        }
    } else {
        let in_tail = nth(0, data);
        let want_mv = nth(1, data);
        let pure_ok = xa_air_l_pure_clo_ok_p(st);
        let st0 = (if al_truthy(&(pure_ok)) { st } else { xa_air_l_st_add_cap(st, 256) });
        let eff_tail = if al_truthy(&(in_tail)) {
            ((xa_air_l_st_adepth(st0) == 0) && xa_air_l_st_cstack(st0).is_none())
        } else {
            None
        };
        let tg = xa_air_l_tail_retguard_kind(st0);
        let vargs = xa_air_l_map_vars(vnames, None);
        let cattrs = xa_air_l_clo_call_attrs(st0);
        if (pairp(vnames) && (xa_list_len(tail(vnames)) > 1030)) {
            xa_air_l_cont(vec![sym("err"), "Too many call arguments (max 1030)"], kstk, st0)
        } else if (want_mv > 8) {
            xa_air_l_cont(vec![sym("err"), "air-lower: h.mv.call exceeds max 8 return values"], kstk, st0)
        } else if (al_truthy(&(eff_tail)) && (tg.is_none() || stringp(tg))) {
            let tattrs = (if stringp(tg) { cons(vec!["ret-guard", tg], cattrs) } else { cattrs });
            let st1 = xa_air_l_close_blk(xa_air_mk_term("tailcall.clo", vargs, None, tattrs), st0);
            xa_air_l_cont(vec![sym("term")], kstk, st1)
        } else if (want_mv > 1) {
            let r = xa_air_l_emit_mv("r", want_mv, "h.mv.call", vargs, cattrs, st0);
            xa_air_l_return(vec![sym("mv"), head(r), None, "call"], in_tail, want_mv, kstk, tail(r))
        } else {
            let r = xa_air_l_emit1_attrs("r", "val", "call.clo", vargs, cattrs, st0);
            xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        }
    }
}

/// Evaluate call argument expressions left-to-right via the continuation stack and append pre-evaluated
/// trailing values (used by `->>`).
pub fn xa_air_l_eval_args_last(exprs: Val, last_vs: Val, env: Val, tag: Val, data: Val, kstk: Val, st: Val) -> Val {
    if exprs.is_none() {
        xa_air_l_finish_args(tag, data, last_vs, env, kstk, st)
    } else {
        xa_air_l_eval(head(exprs), env, None, 1, cons(vec![sym("args-next"), tail(exprs), env, None, tag, data, last_vs], kstk), st)
    }
}

/// Evaluate call argument expressions left-to-right before dispatching to `xa-air-l-finish-args`.
pub fn xa_air_l_eval_args(exprs: Val, env: Val, tag: Val, data: Val, kstk: Val, st: Val) -> Val {
    xa_air_l_eval_args_last(exprs, None, env, tag, data, kstk, st)
}

/// Check whether a symbol passed as the callee to `apply`/`funcall` resolves to a statically known user
/// function or non-higher-order builtin whose exact capabilities are verified directly on `h.clo.new`.
pub fn xa_air_l_direct_callee_sym_p(s: Val, env: Val, fn_sigs: Val) -> Val {
    if ((!symbolp(s)) || al_eq(s, true)) {
        None
    } else {
        let raw = symbol_to_string(s);
        let is_alias = xa_bi_alias_p(raw);
        let nm = (if al_truthy(&(is_alias)) { xa_bi_name(raw) } else { raw });
        if al_truthy(&(is_alias)) {
            (if al_truthy(&(xa_air_l_builtin_sym_p(nm))) { xa_fncap_ho_kind(nm).is_none() } else { None })
        } else if al_truthy(&(xa_sb_has_p(nm, env))) {
            None
        } else if al_truthy(&(xa_sb_has_p(nm, fn_sigs))) {
            true
        } else if al_truthy(&(xa_air_l_builtin_sym_p(nm))) {
            xa_fncap_ho_kind(nm).is_none()
        } else {
            None
        }
    }
}

/// Check whether a `funcall`/`apply` callee expression is a statically known non-HO symbol or unshadowed inline
/// `lambda` whose capabilities are checked directly on its `h.clo.new`.
pub fn xa_air_l_direct_callee_p(s: Val, env: Val, fn_sigs: Val) -> Val {
    al_or(
        xa_air_l_direct_callee_sym_p(s, env, fn_sigs),
        || if pairp(s) {
            if al_truthy(&(xa_air_proper_list_p(s))) {
                if al_truthy(&(xa_air_l_sym_eq(head(s), "lambda"))) {
                    (if pairp(tail(s)) { xa_air_l_kw_free_p("lambda", env, fn_sigs) } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    )
}

/// Format a compile-time call arity mismatch error.
pub fn xa_air_l_arity_err(name: Val, lo: Val, hi: Val, argc: Val) -> Val {
    xa_air_err(concat("Arity mismatch: ", concat(name, concat(" expects ", concat((if (lo == hi) { concat(number_to_string(lo), (if (lo == 1) { " argument" } else { " arguments" })) } else { (if (hi < 0) { concat("at least ", concat(number_to_string(lo), (if (lo == 1) { " argument" } else { " arguments" }))) } else { concat(number_to_string(lo), concat(" to ", concat(number_to_string(hi), " arguments"))) }) }), concat(", got ", number_to_string(argc)))))))
}

/// Validate arity and select the AIR-H lowering plan (tag + metadata) for a builtin or runtime primitive call.
pub fn xa_air_l_plan_builtin_opts(fn_name: Val, argc: Val, args: Val, env: Val, fn_sigs: Val, in_tail: Val, want_mv: Val, pure_clo_ok: Val) -> Val {
    if ((fn_name == "not") || (fn_name == "null")) {
        if (!(argc == 1)) {
            xa_air_l_arity_err(fn_name, 1, 1, argc)
        } else {
            xa_air_ok(vec![sym("prim-null"), vec![in_tail, want_mv]])
        }
    } else if (!xa_air_l_pred_kind(fn_name).is_none()) {
        if (!(argc == 1)) {
            xa_air_l_arity_err(fn_name, 1, 1, argc)
        } else {
            xa_air_ok(vec![sym("prim-is"), vec![xa_air_l_pred_kind(fn_name), in_tail, want_mv]])
        }
    } else if (!xa_air_l_cmp_op(fn_name).is_none()) {
        if (!(argc == 2)) {
            xa_air_l_arity_err(fn_name, 2, 2, argc)
        } else {
            xa_air_ok(vec![sym("val-cmp"), vec![xa_air_l_cmp_op(fn_name), in_tail, want_mv]])
        }
    } else if (fn_name == "+") {
        xa_air_ok(vec![sym("prim-add"), vec![in_tail, want_mv]])
    } else if (fn_name == "-") {
        if (argc == 0) {
            xa_air_l_arity_err(fn_name, 1, -1, argc)
        } else {
            xa_air_ok(vec![sym("prim-sub"), vec![in_tail, want_mv]])
        }
    } else if (fn_name == "*") {
        xa_air_ok(vec![sym("prim-mul"), vec![in_tail, want_mv]])
    } else if (fn_name == "/") {
        if (!(argc == 2)) {
            xa_air_l_arity_err(fn_name, 2, 2, argc)
        } else {
            xa_air_ok(vec![sym("prim-div"), vec![in_tail, want_mv]])
        }
    } else if (fn_name == "fx-") {
        if ((argc < 1) || (argc > 2)) {
            xa_air_l_arity_err(fn_name, 1, 2, argc)
        } else {
            xa_air_ok(vec![sym("prim-fxsub"), vec![in_tail, want_mv]])
        }
    } else if (!xa_air_l_unary_h_op(fn_name).is_none()) {
        if (!(argc == 1)) {
            xa_air_l_arity_err(fn_name, 1, 1, argc)
        } else {
            xa_air_ok(vec![sym("prim-h"), vec![xa_air_l_unary_h_op(fn_name), in_tail, want_mv]])
        }
    } else if (!xa_air_l_compound_pair_ops(fn_name).is_none()) {
        if (!(argc == 1)) {
            xa_air_l_arity_err(fn_name, 1, 1, argc)
        } else {
            let ops = xa_air_l_compound_pair_ops(fn_name);
            xa_air_ok(vec![sym("prim-pair2"), vec![head(ops), tail(ops), in_tail, want_mv]])
        }
    } else if (!xa_air_l_binary_h_op(fn_name).is_none()) {
        if (!(argc == 2)) {
            xa_air_l_arity_err(fn_name, 2, 2, argc)
        } else {
            xa_air_ok(vec![sym("prim-h"), vec![xa_air_l_binary_h_op(fn_name), in_tail, want_mv]])
        }
    } else if (!xa_air_l_ternary_h_op(fn_name).is_none()) {
        if (!(argc == 3)) {
            xa_air_l_arity_err(fn_name, 3, 3, argc)
        } else {
            xa_air_ok(vec![sym("prim-h"), vec![xa_air_l_ternary_h_op(fn_name), in_tail, want_mv]])
        }
    } else if (fn_name == "list") {
        xa_air_ok(vec![sym("prim-list"), vec![in_tail, want_mv]])
    } else if (fn_name == "vec") {
        xa_air_ok(vec![sym("prim-h"), vec!["h.vec.new", in_tail, want_mv]])
    } else if ((fn_name == "cat") || (fn_name == "string-append")) {
        xa_air_ok(vec![sym("prim-cat"), vec![in_tail, want_mv]])
    } else if (fn_name == "map") {
        if (!(al_mod(argc, 2) == 0)) {
            xa_air_err("air-lower: map literal requires even number of args")
        } else {
            xa_air_ok(vec![sym("prim-map"), vec![in_tail, want_mv]])
        }
    } else if (fn_name == "ffi-null-ptr") {
        if (!(argc == 0)) {
            xa_air_l_arity_err(fn_name, 0, 0, argc)
        } else {
            xa_air_ok(vec![sym("prim-ffi-null-ptr"), vec![in_tail, want_mv]])
        }
    } else if (fn_name == "ffi-ptr-null?") {
        if (!(argc == 1)) {
            xa_air_l_arity_err(fn_name, 1, 1, argc)
        } else {
            xa_air_ok(vec![sym("prim-ffi-ptr-null-p"), vec![in_tail, want_mv]])
        }
    } else if ((fn_name == "error") || (fn_name == "__xa_contract_fail")) {
        xa_air_ok(vec![sym("prim-error"), None])
    } else if (!xa_air_l_rt_builtin(fn_name).is_none()) {
        let bi = xa_air_l_rt_builtin(fn_name);
        let mn = nth(0, bi);
        let mx = nth(1, bi);
        let rtn = nth(2, bi);
        let cap0 = (if al_truthy(&(xa_op_stdio_fd_call_p(fn_name, args))) { "io" } else { nth(3, bi) });
        let cap = if ((cap0 == "dyn") &&
                (al_truthy(&(pure_clo_ok)) ||
                    (pairp(args) && al_truthy(&(xa_air_l_direct_callee_p(head(args), env, fn_sigs)))))) {
            None
        } else {
            cap0
        };
        if ((argc < mn) || ((mx >= 0) && (argc > mx))) {
            xa_air_l_arity_err(fn_name, mn, mx, argc)
        } else if ((rtn == "rt_b_funcall") && (al_wrap((argc - 1)) > 1030)) {
            xa_air_err("Too many call arguments (max 1030)")
        } else {
            xa_air_ok(vec![sym("prim-call-rt"), vec![rtn, cap, in_tail, want_mv]])
        }
    } else {
        if xa_builtin_info(fn_name).is_none() {
            xa_air_err(concat("Unbound variable: ", fn_name))
        } else {
            xa_air_err(concat("air-lower: unknown function ", fn_name))
        }
    }
}

/// Plan a builtin call with `pure-clo-ok` disabled.
pub fn xa_air_l_plan_builtin(fn_name: Val, argc: Val, args: Val, env: Val, fn_sigs: Val, in_tail: Val, want_mv: Val) -> Val {
    xa_air_l_plan_builtin_opts(fn_name, argc, args, env, fn_sigs, in_tail, want_mv, None)
}

/// Resolve a symbol call following Lisp-1 precedence: `__xa_b_` aliases, lexical bindings (closure call),
/// user functions, then builtins.
pub fn xa_air_l_plan_call_opts(fn_name: Val, argc: Val, args: Val, env: Val, fn_sigs: Val, in_tail: Val, want_mv: Val, pure_clo_ok: Val) -> Val {
    if al_truthy(&(xa_bi_alias_p(fn_name))) {
        xa_air_l_plan_builtin_opts(xa_bi_name(fn_name), argc, args, env, fn_sigs, in_tail, want_mv, pure_clo_ok)
    } else if al_truthy(&(xa_sb_has_p(fn_name, env))) {
        if (argc > 1030) {
            xa_air_err("Too many call arguments (max 1030)")
        } else {
            xa_air_ok(vec![sym("call-clo-sym"), vec![in_tail, want_mv]])
        }
    } else if al_truthy(&(xa_sb_has_p(fn_name, fn_sigs))) {
        let sig = xa_sb_get_val(fn_name, fn_sigs);
        let arity = nth(0, sig);
        let retcnt = nth(1, sig);
        let fcaps = nth(2, sig);
        if (!(argc == arity)) {
            xa_air_l_arity_err(fn_name, arity, arity, argc)
        } else if ((xa_list_len(sig) > 6) && al_eq(nth(6, sig), sym("extern-c"))) {
            xa_air_ok(vec![sym("call-ext"), vec![nth(7, sig), nth(8, sig), nth(9, sig), in_tail, want_mv]])
        } else if (argc > 1030) {
            xa_air_err("Too many call arguments (max 1030)")
        } else {
            xa_air_ok(
                vec![
                    sym("call-fn"),
                    vec![
                        fn_name,
                        retcnt,
                        fcaps,
                        in_tail,
                        want_mv,
                        nth(3, sig),
                        nth(4, sig),
                        (if (xa_list_len(sig) > 5) { nth(5, sig) } else { None })
                    ]
                ]
            )
        }
    } else if ((fn_name == "t") || (fn_name == "nil")) {
        if (argc > 1030) {
            xa_air_err("Too many call arguments (max 1030)")
        } else {
            xa_air_ok(vec![sym("call-clo-sym"), vec![in_tail, want_mv]])
        }
    } else {
        xa_air_l_plan_builtin_opts(fn_name, argc, args, env, fn_sigs, in_tail, want_mv, pure_clo_ok)
    }
}

/// Plan a symbol call with `pure-clo-ok` disabled.
pub fn xa_air_l_plan_call(fn_name: Val, argc: Val, args: Val, env: Val, fn_sigs: Val, in_tail: Val, want_mv: Val) -> Val {
    xa_air_l_plan_call_opts(fn_name, argc, args, env, fn_sigs, in_tail, want_mv, None)
}

/// Lower one `->>` pipeline step by planning the step callee with the threaded value appended as its
/// final argument.
pub fn xa_air_l_eval_thread_step(step: Val, last_v: Val, env: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    let hd = (if symbolp(step) { step } else { head(step) });
    let explicit_args = (if symbolp(step) { None } else { tail(step) });
    let argc = al_wrap((xa_list_len(explicit_args) + 1));
    if (!symbolp(hd)) {
        xa_air_l_eval_args_last(cons(hd, explicit_args), vec![last_v], env, sym("call-clo"), vec![in_tail, want_mv], kstk, st)
    } else {
        let fn_name = symbol_to_string(hd);
        let pr = xa_air_l_plan_call_opts(fn_name, argc, explicit_args, env, xa_air_l_st_fnsigs(st), in_tail, want_mv, xa_air_l_pure_clo_ok_p(st));
        if al_truthy(&(xa_air_err_p(pr))) {
            xa_air_l_cont(vec![sym("err"), tail(pr)], kstk, st)
        } else {
            let plan = tail(pr);
            let tag = nth(0, plan);
            let data = nth(1, plan);
            if al_eq(tag, sym("call-clo-sym")) {
                xa_air_l_eval_args_last(cons(hd, explicit_args), vec![last_v], env, sym("call-clo"), data, kstk, st)
            } else {
                xa_air_l_eval_args_last(explicit_args, vec![last_v], env, tag, data, kstk, st)
            }
        }
    }
}

/// Push all elements of a list onto an iterative AST scan worklist, optionally pairing each with an extra
/// tag/context.
pub fn xa_air_l_push_list_items(xs: Val, item_tag: Val, extra: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_air_l_push_list_items(tail(xs), item_tag, extra, cons((if item_tag.is_none() { head(xs) } else { vec![head(xs), extra] }), acc))
    }
}

/// Queue only potential assignment-containing children, preserving the scanner's visit order.
// local
fn xa_air_l_push_setq_forms(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let e = head(xs);
        xa_air_l_push_setq_forms(tail(xs), (if pairp(e) { cons(e, acc) } else { acc }))
    }
}

/// Queue all `cond` clause test and body forms onto the `__xa_setq` scanner worklist.
pub fn xa_air_l_push_cond_scan(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            xa_air_l_push_cond_scan(tail(cls), acc)
        } else {
            xa_air_l_push_cond_scan(tail(cls), xa_air_l_push_setq_forms(cl, acc))
        }
    }
}

/// Queue all `case` clause body forms onto the `__xa_setq` scanner worklist.
pub fn xa_air_l_push_case_scan(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            xa_air_l_push_case_scan(tail(cls), acc)
        } else {
            xa_air_l_push_case_scan(tail(cls), xa_air_l_push_setq_forms(tail(cl), acc))
        }
    }
}

/// Find `__xa_setq` targets without descending into quoted data or nested lambdas.
pub fn xa_air_l_scan_setq_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if (!(pairp(e) && al_truthy(&(xa_air_proper_list_p(e))))) {
            xa_air_l_scan_setq_loop(rem, acc)
        } else if (!symbolp(head(e))) {
            xa_air_l_scan_setq_loop(xa_air_l_push_setq_forms(e, rem), acc)
        } else {
            let hn = head(e);
            let args = tail(e);
            if (al_eq(hn, sym("quote")) || al_eq(hn, sym("lambda")) || al_eq(hn, sym("__xa_vec_lit"))) {
                xa_air_l_scan_setq_loop(rem, acc)
            } else if al_eq(hn, sym("__xa_setq")) {
                let nm = (if (pairp(args) && symbolp(head(args))) { symbol_to_string(head(args)) } else { None });
                let nacc = (if nm.is_none() { acc } else { xa_sb_put(nm, true, acc) });
                let rhs = nth(1, args);
                xa_air_l_scan_setq_loop((if pairp(rhs) { cons(rhs, rem) } else { rem }), nacc)
            } else if al_eq(hn, sym("case")) {
                let tail_2 = xa_air_l_push_case_scan(tail(args), rem);
                xa_air_l_scan_setq_loop((if pairp(head(args)) { cons(head(args), tail_2) } else { tail_2 }), acc)
            } else if al_eq(hn, sym("cond")) {
                xa_air_l_scan_setq_loop(xa_air_l_push_cond_scan(args, rem), acc)
            } else {
                xa_air_l_scan_setq_loop(xa_air_l_push_setq_forms(args, rem), acc)
            }
        }
    }
}

/// Pre-scan a function or lambda body (which may be entirely immutable) for `__xa_setq` targets.
pub fn xa_air_l_scan_setq_names(body: Val) -> Val {
    xa_air_l_scan_setq_loop(body, None)
}

/// Push every expression in a list onto a scope-aware AST worklist paired with the current bound-names set.
pub fn xa_air_l_push_bound_all(xs: Val, bnd: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_air_l_push_bound_all(tail(xs), bnd, cons(vec![head(xs), bnd], acc))
    }
}

/// Queue `let`/`let*` RHS expressions with their active bound-name set and return the extended sequential
/// binding set.
pub fn xa_air_l_push_let_bnd(bs: Val, seq_p: Val, bnd: Val, acc: Val) -> Val {
    if bs.is_none() {
        cons(bnd, acc)
    } else {
        let bn = xa_air_l_let_bind_name(head(bs));
        if bn.is_none() {
            xa_air_l_push_let_bnd(tail(bs), seq_p, bnd, acc)
        } else {
            let s1 = cons(vec![nth(1, bn), bnd], acc);
            let nb = (if al_truthy(&(seq_p)) { xa_sb_put(head(bn), true, bnd) } else { bnd });
            xa_air_l_push_let_bnd(tail(bs), seq_p, nb, s1)
        }
    }
}

/// Queue `cond` clause test and body forms paired with the current lexical bound-name set.
pub fn xa_air_l_push_cond_bnd(cls: Val, bnd: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            xa_air_l_push_cond_bnd(tail(cls), bnd, acc)
        } else {
            xa_air_l_push_cond_bnd(tail(cls), bnd, xa_air_l_push_bound_all(tail(cl), bnd, cons(vec![head(cl), bnd], acc)))
        }
    }
}

/// Queue `case` clause body forms paired with the current lexical bound-name set.
pub fn xa_air_l_push_case_bnd(cls: Val, bnd: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            xa_air_l_push_case_bnd(tail(cls), bnd, acc)
        } else {
            xa_air_l_push_case_bnd(tail(cls), bnd, xa_air_l_push_bound_all(tail(cl), bnd, acc))
        }
    }
}

/// Walk expressions tracking lexical shadowing to find outer mutable-variable keys written by `__xa_setq`.
pub fn xa_air_l_collect_mkeys_loop(stk: Val, env: Val, seen: Val, acc_rev: Val) -> Val {
    if stk.is_none() {
        reverse(acc_rev)
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = nth(0, it);
        let bnd = nth(1, it);
        if (!(pairp(e) && al_truthy(&(xa_air_proper_list_p(e))))) {
            xa_air_l_collect_mkeys_loop(rem, env, seen, acc_rev)
        } else if (!symbolp(head(e))) {
            xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(e, bnd, rem), env, seen, acc_rev)
        } else {
            let hn = symbol_to_string(head(e));
            let args = tail(e);
            if ((hn == "quote") || (hn == "lambda") || (hn == "__xa_vec_lit")) {
                xa_air_l_collect_mkeys_loop(rem, env, seen, acc_rev)
            } else if (hn == "__xa_setq") {
                let nm = (if (pairp(args) && symbolp(head(args))) { symbol_to_string(head(args)) } else { None });
                let vh = if ((!nm.is_none()) && (xa_sb_has_p(nm, bnd)).is_none()) {
                    xa_sb_get_val(nm, env)
                } else {
                    None
                };
                let mkey = (if (pairp(vh) && al_eq(head(vh), sym("mut"))) { nth(1, vh) } else { None });
                let add_p = ((!mkey.is_none()) && (xa_sb_has_p(mkey, seen)).is_none());
                let nseen = (if al_truthy(&(add_p)) { xa_sb_put(mkey, true, seen) } else { seen });
                let nacc = (if al_truthy(&(add_p)) { cons(mkey, acc_rev) } else { acc_rev });
                let nstk = (if pairp(tail(args)) { cons(vec![nth(1, args), bnd], rem) } else { rem });
                xa_air_l_collect_mkeys_loop(nstk, env, nseen, nacc)
            } else if ((hn == "let") || (hn == "let*")) {
                if (args.is_none() || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                    xa_air_l_collect_mkeys_loop(rem, env, seen, acc_rev)
                } else {
                    let seq_p = (hn == "let*");
                    let pr = xa_air_l_push_let_bnd(head(args), seq_p, bnd, rem);
                    let nbnd = (if al_truthy(&(seq_p)) { head(pr) } else { xa_air_l_bind_let_names(head(args), bnd) });
                    xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(tail(args), nbnd, tail(pr)), env, seen, acc_rev)
                }
            } else if ((hn == "mv-let") || (hn == "bind")) {
                if (args.is_none() || tail(args).is_none() || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                    xa_air_l_collect_mkeys_loop(rem, env, seen, acc_rev)
                } else {
                    let nbnd = xa_air_l_bind_sym_names(head(args), bnd);
                    let s1 = cons(vec![nth(1, args), bnd], rem);
                    xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(tail(tail(args)), nbnd, s1), env, seen, acc_rev)
                }
            } else if (hn == "case") {
                let nstk = if pairp(args) {
                    cons(vec![head(args), bnd], xa_air_l_push_case_bnd(tail(args), bnd, rem))
                } else {
                    rem
                };
                xa_air_l_collect_mkeys_loop(nstk, env, seen, acc_rev)
            } else if (hn == "cond") {
                xa_air_l_collect_mkeys_loop(xa_air_l_push_cond_bnd(args, bnd, rem), env, seen, acc_rev)
            } else {
                xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(args, bnd, rem), env, seen, acc_rev)
            }
        }
    }
}

/// Deduplicate and append mutable-variable keys while preserving first-seen order.
pub fn xa_air_l_union_mkeys_loop(xs: Val, seen: Val, acc_rev: Val) -> Val {
    if xs.is_none() {
        reverse(acc_rev)
    } else {
        let k = head(xs);
        if al_truthy(&(xa_sb_has_p(k, seen))) {
            xa_air_l_union_mkeys_loop(tail(xs), seen, acc_rev)
        } else {
            xa_air_l_union_mkeys_loop(tail(xs), xa_sb_put(k, true, seen), cons(k, acc_rev))
        }
    }
}

/// Collect the ordered union of outer mutable-variable keys and any keys mutated within a list of expressions.
pub fn xa_air_l_collect_setq_mkeys(exprs: Val, env: Val, outer_mkeys: Val) -> Val {
    let init_stk = xa_air_l_push_bound_all(exprs, HashMap::new(), None);
    let found = xa_air_l_collect_mkeys_loop(init_stk, env, HashMap::new(), None);
    xa_air_l_union_mkeys_loop(found, HashMap::new(), reverse(xa_air_l_union_mkeys_loop(outer_mkeys, HashMap::new(), None)))
}

/// Queue `->>` step symbols and subexpressions paired with the current lexical bound-name set for
/// free-variable analysis.
pub fn xa_air_l_push_thread_bnd(steps: Val, bnd: Val, acc: Val) -> Val {
    if steps.is_none() {
        acc
    } else {
        let s = head(steps);
        let s1 = (if symbolp(s) { cons(vec![s, bnd], acc) } else { (if (pairp(s) && al_truthy(&(xa_air_proper_list_p(s)))) { xa_air_l_push_bound_all(s, bnd, acc) } else { acc }) });
        xa_air_l_push_thread_bnd(tail(steps), bnd, s1)
    }
}

/// Compute the ordered list of captured `(name . outer-ssa)` free variables referenced inside a `lambda` body.
pub fn xa_air_l_free_vars_loop(stk: Val, env: Val, st: Val, seen: Val, acc_rev: Val) -> Val {
    if stk.is_none() {
        reverse(acc_rev)
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = nth(0, it);
        let bnd = nth(1, it);
        if symbolp(e) {
            let nm = symbol_to_string(e);
            if ((!al_truthy(&(xa_bi_alias_p(nm)))) &&
                (xa_sb_has_p(nm, bnd)).is_none() &&
                (xa_sb_has_p(nm, seen)).is_none()) {
                let ev = xa_sb_get_val(nm, env);
                if (!ev.is_none()) {
                    let ssa = xa_air_l_lookup_var(ev, st);
                    xa_air_l_free_vars_loop(rem, env, st, xa_sb_put(nm, true, seen), cons(cons(nm, ssa), acc_rev))
                } else {
                    xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
                }
            } else {
                xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
            }
        } else if (!(pairp(e) && al_truthy(&(xa_air_proper_list_p(e))))) {
            xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
        } else if (!symbolp(head(e))) {
            xa_air_l_free_vars_loop(xa_air_l_push_bound_all(e, bnd, rem), env, st, seen, acc_rev)
        } else {
            let hn = symbol_to_string(head(e));
            let args = tail(e);
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
            } else if (hn == "lambda") {
                if (args.is_none() || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                    xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
                } else {
                    let pr = xa_air_l_parse_params_full(head(args));
                    if al_truthy(&(xa_air_err_p(pr))) {
                        xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
                    } else {
                        let rns = nth(2, tail(pr));
                        let nbnd = xa_air_l_seed_param_names_set(rns, bnd);
                        xa_air_l_free_vars_loop(xa_air_l_push_bound_all(tail(args), nbnd, rem), env, st, seen, acc_rev)
                    }
                }
            } else if ((hn == "let") || (hn == "let*")) {
                if (args.is_none() || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                    xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
                } else {
                    let seq_p = (hn == "let*");
                    let pr = xa_air_l_push_let_bnd(head(args), seq_p, bnd, rem);
                    let nbnd = (if al_truthy(&(seq_p)) { head(pr) } else { xa_air_l_bind_let_names(head(args), bnd) });
                    xa_air_l_free_vars_loop(xa_air_l_push_bound_all(tail(args), nbnd, tail(pr)), env, st, seen, acc_rev)
                }
            } else if ((hn == "mv-let") || (hn == "bind")) {
                if (args.is_none() || tail(args).is_none() || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                    xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
                } else {
                    let nbnd = xa_air_l_bind_sym_names(head(args), bnd);
                    let s1 = cons(vec![nth(1, args), bnd], rem);
                    xa_air_l_free_vars_loop(xa_air_l_push_bound_all(tail(tail(args)), nbnd, s1), env, st, seen, acc_rev)
                }
            } else if (hn == "case") {
                let nstk = if pairp(args) {
                    cons(vec![head(args), bnd], xa_air_l_push_case_bnd(tail(args), bnd, rem))
                } else {
                    rem
                };
                xa_air_l_free_vars_loop(nstk, env, st, seen, acc_rev)
            } else if (hn == "cond") {
                xa_air_l_free_vars_loop(xa_air_l_push_cond_bnd(args, bnd, rem), env, st, seen, acc_rev)
            } else if (hn == "->>") {
                if args.is_none() {
                    xa_air_l_free_vars_loop(rem, env, st, seen, acc_rev)
                } else {
                    xa_air_l_free_vars_loop(cons(vec![head(args), bnd], xa_air_l_push_thread_bnd(tail(args), bnd, rem)), env, st, seen, acc_rev)
                }
            } else if (al_truthy(&(xa_air_l_special_form_p(hn))) || al_truthy(&(xa_bi_alias_p(hn)))) {
                xa_air_l_free_vars_loop(xa_air_l_push_bound_all(args, bnd, rem), env, st, seen, acc_rev)
            } else {
                xa_air_l_free_vars_loop(xa_air_l_push_bound_all(e, bnd, rem), env, st, seen, acc_rev)
            }
        }
    }
}

/// Seed a function or lambda entry environment from parameters, allocating mutable slots for any
/// parameter mutated by `__xa_setq`.
pub fn xa_air_l_seed_param_env_mut(params: Val, raw_pnames: Val, env: Val, used: Val, st: Val) -> Val {
    if params.is_none() {
        vec![env, used, st]
    } else {
        let ssa_nm = nth(0, head(params));
        let raw_nm = (if pairp(raw_pnames) { head(raw_pnames) } else { ssa_nm });
        let br = xa_air_l_bind_lex(raw_nm, ssa_nm, env, st);
        xa_air_l_seed_param_env_mut(tail(params), (if pairp(raw_pnames) { tail(raw_pnames) } else { None }), head(br), xa_sb_put(ssa_nm, true, used), tail(br))
    }
}

/// Bind post-guard `body_0` SSA block parameters back to source parameter names, creating mutable slots
/// where needed.
pub fn xa_air_l_bind_body_params_mut(raw_pnames: Val, bnames: Val, env: Val, bparams_acc: Val, st: Val) -> Val {
    if raw_pnames.is_none() {
        vec![env, reverse(bparams_acc), st]
    } else {
        let raw_nm = head(raw_pnames);
        let bnm = head(bnames);
        let br = xa_air_l_bind_lex(raw_nm, bnm, env, st);
        xa_air_l_bind_body_params_mut(tail(raw_pnames), tail(bnames), head(br), cons(vec![bnm, "val", None], bparams_acc), tail(br))
    }
}

/// Emit `l.load` instructions at offsets `36 + 8*i` from `l.clo.self` to unpack captured closure
/// variables into the lambda entry environment.
pub fn xa_air_l_emit_lam_caps_loop(caps: Val, self_clo: Val, idx: Val, env: Val, st: Val) -> Val {
    if caps.is_none() {
        cons(env, st)
    } else {
        let orig_nm = head(head(caps));
        let off = al_wrap((36 + al_wrap((8 * idx))));
        let lr = xa_air_l_emit1("cap", "val", "l.load", vec![vec![sym("imm-type"), "val"], vec![sym("var"), self_clo], vec![sym("imm-i"), off]], st);
        let br = xa_air_l_bind_lex(orig_nm, head(lr), env, tail(lr));
        xa_air_l_emit_lam_caps_loop(tail(caps), self_clo, al_wrap((idx + 1)), head(br), tail(br))
    }
}

/// Mint a unique lifted lambda function name `__air_lam_<root>_<id>` avoiding collisions with existing signatures.
pub fn xa_air_l_fresh_lam_name(root_fn: Val, lam_id: Val, fn_sigs: Val) -> Val {
    let cand = xa_cat4("__air_lam_", root_fn, "_", number_to_string(lam_id));
    if (xa_sb_has_p(cand, fn_sigs)).is_none() {
        cons(cand, al_wrap((lam_id + 1)))
    } else {
        xa_air_l_fresh_lam_name(root_fn, al_wrap((lam_id + 1)), fn_sigs)
    }
}

/// Extract `(var <ssa>)` operands for captured outer values to pass into `h.clo.new`.
pub fn xa_air_l_cap_vars_loop(caps: Val, acc: Val) -> Val {
    if caps.is_none() {
        reverse(acc)
    } else {
        xa_air_l_cap_vars_loop(tail(caps), cons(vec![sym("var"), tail(head(caps))], acc))
    }
}

/// Extract a compiler-injected leading `(__xa_lam_ret "<kind>")` return-guard directive from a lambda body,
/// returning `(cons kind-str remaining-body)` or `(cons nil body0)` when absent.
pub fn xa_air_l_extract_lam_ret(body0: Val) -> Val {
    if (pairp(body0) && pairp(tail(body0))) {
        let hd = head(body0);
        if (pairp(hd) &&
            al_truthy(&(xa_air_proper_list_p(hd))) &&
            (xa_list_len(hd) == 2) &&
            al_truthy(&(xa_air_l_sym_eq(head(hd), "__xa_lam_ret"))) &&
            stringp(nth(1, hd))) {
            cons(nth(1, hd), tail(body0))
        } else {
            cons(None, body0)
        }
    } else {
        cons(None, body0)
    }
}

/// Lambda-lift an anonymous `(lambda params body...)` into a top-level AIR function, record it in module
/// state, and emit `h.clo.new` with its captures.
pub fn xa_air_l_lower_lambda(pforms: Val, body0: Val, env: Val, st: Val) -> Val {
    if (!al_truthy(&(xa_air_proper_list_p(pforms)))) {
        cons(xa_air_err("air-lower: lambda params must be proper list"), st)
    } else {
        let pr = xa_air_l_parse_params_full(pforms);
        if al_truthy(&(xa_air_err_p(pr))) {
            cons(pr, st)
        } else {
            let pinfo = tail(pr);
            let params = nth(0, pinfo);
            let pguards = nth(1, pinfo);
            let raw_pnames = nth(2, pinfo);
            let lret = xa_air_l_extract_lam_ret(body0);
            let lam_ret_gk = head(lret);
            let body = xa_air_l_strip_contracts(tail(lret));
            if (xa_list_len(params) > 1030) {
                cons(xa_air_err("air-lower: Too many function parameters (max 1030)"), st)
            } else if body.is_none() {
                cons(xa_air_err("air-lower: empty lambda body"), st)
            } else {
                let bnd0 = xa_air_l_seed_param_names_set(raw_pnames, HashMap::new());
                let caps = xa_air_l_free_vars_loop(xa_air_l_push_bound_all(body, bnd0, None), env, st, HashMap::new(), None);
                let fn_sigs0 = xa_air_l_st_fnsigs(st);
                let root0 = {
                    let rf = xa_air_l_st_rootfn(st);
                    if (stringp(rf) && (rf.len() > 0)) {
                        rf
                    } else {
                        let cf = xa_air_l_st_fn(st);
                        if stringp(cf) {
                            cf
                        } else {
                            "fn"
                        }
                    }
                };
                let lnr = xa_air_l_fresh_lam_name(root0, xa_air_l_st_lamid(st), fn_sigs0);
                let lam_name = head(lnr);
                let nlam_id = tail(lnr);
                let retcnt = if (!lam_ret_gk.is_none()) {
                    1
                } else {
                    xa_air_l_infer_fn_retcnt(body, xa_append_fast(raw_pnames, caps), cons(fn_sigs0, true))
                };
                let rguards = if (lam_ret_gk.is_none() || (lam_ret_gk == "any")) {
                    None
                } else {
                    {
                        let gk = xa_air_l_guard_kind_sym(lam_ret_gk);
                        if gk.is_none() {
                            None
                        } else {
                            vec![gk]
                        }
                    }
                };
                if (retcnt > 8) {
                    cons(xa_air_err("values: more than 8 return values not supported"), st)
                } else {
                    let has_pguards = xa_air_l_has_nonnil_p(pguards);
                    let self_tgt = (if al_truthy(&(has_pguards)) { "body_0" } else { "entry" });
                    let sq = xa_air_l_scan_setq_names(body);
                    let eu = xa_air_l_seed_param_env(params, HashMap::new(), HashMap::new());
                    let used0 = tail(eu);
                    let st_lam1 = xa_air_l_st_mk_lam(st, lam_name, xa_list_len(params), retcnt, fn_sigs0, rguards, self_tgt, (if al_truthy(&(has_pguards)) { pguards } else { None }), nlam_id, sq, root0, used0);
                    let st_ent0 = xa_air_l_open_blk("entry", params, None, st_lam1);
                    let cap_res = if caps.is_none() {
                        cons(HashMap::new(), st_ent0)
                    } else {
                        {
                            let scr = xa_air_l_emit1("sclo", "val", "l.clo.self", None, st_ent0);
                            xa_air_l_emit_lam_caps_loop(caps, head(scr), 0, HashMap::new(), tail(scr))
                        }
                    };
                    let env1 = head(cap_res);
                    let st_ent1 = tail(cap_res);
                    let prep = if (!al_truthy(&(has_pguards))) {
                        {
                            let se = xa_air_l_seed_param_env_mut(params, raw_pnames, env1, used0, st_ent1);
                            cons(nth(0, se), nth(2, se))
                        }
                    } else {
                        {
                            let gr = xa_air_l_emit_param_guards_loop(params, pguards, st_ent1, None);
                            let gvars = head(gr);
                            let st1 = xa_air_l_close_blk(xa_air_l_jump_term("body_0", gvars, tail(gr)), tail(gr));
                            let bvr = xa_air_l_fresh_vals_loop("bp_", xa_list_len(params), st1, None);
                            let bpnames = head(bvr);
                            let bp_specs = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(bpnames, None), None);
                            let st2 = xa_air_l_open_blk_mut("body_0", bp_specs, None, tail(bvr));
                            let bb = xa_air_l_bind_body_params_mut(raw_pnames, bpnames, env1, None, st2);
                            cons(nth(0, bb), nth(2, bb))
                        }
                    };
                    let res = xa_air_l_eval_seq(body, head(prep), true, xa_air_l_retcnt_capacity(retcnt), None, tail(prep));
                    let vres = head(res);
                    let st_end = tail(res);
                    if al_eq(head(vres), sym("err")) {
                        cons(xa_air_err(nth(1, vres)), st)
                    } else {
                        let raw_blks = reverse(xa_air_l_st_fblks(st_end));
                        let bi = xa_air_l_build_blks_loop(raw_blks, 0, xa_air_l_st_loophdr(st_end), self_tgt, None, HashMap::new(), None, 0, HashMap::new());
                        let rets = xa_air_l_n_vals(xa_air_l_retcnt_capacity(retcnt), None);
                        let lam_caps = xa_air_l_st_rcaps(st_end);
                        let lam_fn = xa_air_mk_fn(
                            lam_name,
                            params,
                            rets,
                            0,
                            lam_caps,
                            xa_air_list_to_vec(nth(0, bi)),
                            nth(1, bi),
                            nth(2, bi),
                            nth(3, bi),
                            (if (retcnt < 0) { vec!["var-results"] } else { None })
                        );
                        let fn_sigs1 = xa_sb_put(
                            lam_name,
                            vec![xa_list_len(params), retcnt, lam_caps, rguards],
                            xa_air_l_st_fnsigs(st_end)
                        );
                        let nlifted = cons(lam_fn, xa_air_l_st_lifted(st_end));
                        let st_back = xa_air_l_st_restore_lam(st, st_end, fn_sigs1, nlifted);
                        let cattrs = xa_air_l_caps_attrs(lam_caps);
                        let st_cap = xa_air_l_st_add_cap(st_back, lam_caps);
                        let clo_args = cons(vec![sym("imm-sym"), lam_name], xa_air_l_cap_vars_loop(caps, None));
                        let cr = xa_air_l_emit1_attrs("clo", "val", "h.clo.new", clo_args, cattrs, st_cap);
                        cons(xa_air_ok(head(cr)), tail(cr))
                    }
                }
            }
        }
    }
}

/// Unbox raw-f64-struct constructor fields: an `h.check` of kind `f64` (trapping with `type` like a field type guard;
/// dropped when the field is proven f64) then `h.f64.unbox`, which reuses the raw register of a same-block f64 result
/// whose box H->L lowering then elides.
pub fn xa_air_l_unbox_f64_loop(vnames: Val, st: Val, acc: Val) -> Val {
    if vnames.is_none() {
        cons(reverse(acc), st)
    } else {
        let v = head(vnames);
        let cr = xa_air_l_emit1("fc", "val", "h.check", vec![vec![sym("imm-kind"), "f64"], vec![sym("var"), v]], st);
        let ur = xa_air_l_emit1("fu", "f64", "h.f64.unbox", vec![vec![sym("var"), head(cr)]], tail(cr));
        xa_air_l_unbox_f64_loop(tail(vnames), tail(ur), cons(head(ur), acc))
    }
}

/// Store unboxed `f64` or `i64` field values sequentially at byte offsets `16 + 8*i` of a freshly
/// allocated raw struct.
pub fn xa_air_l_store_raw_fields(mty: Val, p: Val, uvars: Val, idx: Val, st: Val) -> Val {
    if uvars.is_none() {
        st
    } else {
        let st1 = xa_air_l_emit_0("l.store", vec![
            vec![sym("imm-type"), mty],
            vec![sym("var"), p],
            vec![sym("imm-i"), al_wrap((16 + al_wrap((idx * 8))))],
            vec![sym("var"), head(uvars)]
        ], st);
        xa_air_l_store_raw_fields(mty, p, tail(uvars), al_wrap((idx + 1)), st1)
    }
}

/// Strip an outer `(quote sym)` wrapper from a raw-struct tag argument if present.
pub fn xa_air_l_unwrap_tag_sym(tag_q: Val) -> Val {
    if (pairp(tag_q) &&
        al_truthy(&(xa_air_proper_list_p(tag_q))) &&
        al_truthy(&(xa_air_l_sym_eq(head(tag_q), "quote"))) &&
        pairp(tail(tag_q))) {
        nth(1, tag_q)
    } else {
        tag_q
    }
}

/// Lower `__xa_raw_f64_struct`: unbox f64 fields, allocate a subtag-120 object, store its tag and unboxed
/// fields, and tag as pointer 5.
pub fn xa_air_l_emit_raw_f64_struct(tag_q: Val, vnames: Val, st: Val) -> Val {
    let ur = xa_air_l_unbox_f64_loop(vnames, st, None);
    let uvars = head(ur);
    let st1 = tail(ur);
    let tr = xa_air_l_quote_eval(xa_air_l_unwrap_tag_sym(tag_q), st1);
    let tag_v = head(tr);
    let st2 = tail(tr);
    let k = xa_list_len(uvars);
    let totb = al_wrap((16 + al_wrap((k * 8))));
    let hdr = al_wrap((al_wrap((totb * 256)) + 120));
    let pr = xa_air_l_emit1("rs", "ptr", "l.alloc", vec![vec![sym("imm-i"), totb], vec![sym("imm-i"), hdr]], st2);
    let p = head(pr);
    let __th_1 = xa_air_l_emit_0("l.store", vec![
        vec![sym("imm-type"), "val"],
        vec![sym("var"), p],
        vec![sym("imm-i"), 8],
        vec![sym("var"), tag_v]
    ], tail(pr));
    let __th_2 = xa_air_l_store_raw_fields("f64", p, uvars, 0, __th_1);
    xa_air_l_emit1("rfs", "val", "l.tag", vec![vec![sym("var"), p], vec![sym("imm-i"), 5]], __th_2)
}

/// Emit inline fixnum-shift fast paths plus bignum `rt_val_to_raw_i64` / `trap i64` slow paths to unbox
/// raw-i64-struct fields.
pub fn xa_air_l_unbox_i64_loop(vnames: Val, st: Val, acc: Val) -> Val {
    if vnames.is_none() {
        cons(reverse(acc), st)
    } else {
        let v = head(vnames);
        let wr = xa_air_l_emit1("iw", "i64", "l.val.bits", vec![vec![sym("var"), v]], st);
        let w = head(wr);
        let tgr = xa_air_l_emit1("itg", "i64", "l.and", vec![vec![sym("var"), w], vec![sym("imm-i"), 7]], tail(wr));
        let isf = xa_air_l_emit1("ifx", "b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 0]], tail(tgr));
        let bf = xa_air_l_fresh_blk("rif_", tail(isf));
        let bs = xa_air_l_fresh_blk("ris_", tail(bf));
        let bd = xa_air_l_fresh_blk("rid_", tail(bs));
        let bt = xa_air_l_fresh_blk("rit_", tail(bd));
        let bb = xa_air_l_fresh_blk("rib_", tail(bt));
        let st1 = xa_air_l_close_blk(xa_air_mk_term(
            "br",
            vec![
                vec![sym("var"), head(isf)],
                vec![sym("blk-ref"), head(bf), None],
                vec![sym("blk-ref"), head(bs), None]
            ],
            None,
            None
        ), tail(bb));
        let st2 = xa_air_l_open_blk(head(bf), None, None, st1);
        let rfr = xa_air_l_emit1("irf", "i64", "l.sar", vec![vec![sym("var"), w], vec![sym("imm-i"), 3]], st2);
        let st3 = xa_air_l_close_blk(xa_air_mk_term(
            "jump",
            vec![vec![sym("blk-ref"), head(bd), vec![vec![sym("var"), head(rfr)]]]],
            None,
            None
        ), tail(rfr));
        let st4 = xa_air_l_open_blk(head(bs), None, vec!["cold"], st3);
        let is6 = xa_air_l_emit1("ib6", "b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 6]], st4);
        let st4a = xa_air_l_close_blk(xa_air_mk_term(
            "br",
            vec![
                vec![sym("var"), head(is6)],
                vec![sym("blk-ref"), head(bb), None],
                vec![sym("blk-ref"), head(bt), None]
            ],
            None,
            None
        ), tail(is6));
        let st4b = xa_air_l_open_blk(head(bt), None, vec!["cold"], st4a);
        let st4c = xa_air_l_close_blk(xa_air_mk_term("trap", vec![vec![sym("imm-sym"), "i64"], vec![sym("var"), v]], None, None), st4b);
        let st4d = xa_air_l_open_blk(head(bb), None, vec!["cold"], st4c);
        let rsr = xa_air_l_emit1("irs", "i64", "call.rt", vec![vec![sym("imm-sym"), "rt_val_to_raw_i64"], vec![sym("var"), v]], st4d);
        let st5 = xa_air_l_close_blk(xa_air_mk_term(
            "jump",
            vec![vec![sym("blk-ref"), head(bd), vec![vec![sym("var"), head(rsr)]]]],
            None,
            None
        ), tail(rsr));
        let rvr = xa_air_l_fresh_val("iru_", st5);
        let st6 = xa_air_l_open_blk(head(bd), vec![vec![head(rvr), "i64", None]], None, tail(rvr));
        xa_air_l_unbox_i64_loop(tail(vnames), st6, cons(head(rvr), acc))
    }
}

/// Lower `__xa_raw_i64_struct`: unbox i64 fields, allocate a subtag-152 object, store its tag and unboxed
/// fields, and tag as pointer 5.
pub fn xa_air_l_emit_raw_i64_struct(tag_q: Val, vnames: Val, st: Val) -> Val {
    let ur = xa_air_l_unbox_i64_loop(vnames, st, None);
    let rvars = head(ur);
    let st1 = tail(ur);
    let tr = xa_air_l_quote_eval(xa_air_l_unwrap_tag_sym(tag_q), st1);
    let tag_v = head(tr);
    let st2 = tail(tr);
    let k = xa_list_len(rvars);
    let totb = al_wrap((16 + al_wrap((k * 8))));
    let hdr = al_wrap((al_wrap((totb * 256)) + 152));
    let pr = xa_air_l_emit1("rs", "ptr", "l.alloc", vec![vec![sym("imm-i"), totb], vec![sym("imm-i"), hdr]], st2);
    let p = head(pr);
    let __th_1 = xa_air_l_emit_0("l.store", vec![
        vec![sym("imm-type"), "val"],
        vec![sym("var"), p],
        vec![sym("imm-i"), 8],
        vec![sym("var"), tag_v]
    ], tail(pr));
    let __th_2 = xa_air_l_store_raw_fields("i64", p, rvars, 0, __th_1);
    xa_air_l_emit1("ris", "val", "l.tag", vec![vec![sym("var"), p], vec![sym("imm-i"), 5]], __th_2)
}

/// Lower constant-index `__xa_raw_f64_ref` on a raw f64 struct known to hold field `ci`: load the field and box it with
/// `h.f64.box` (elided by H->L lowering when only same-block f64 consumers use it).
pub fn xa_air_l_emit_raw_known_f64_ref(obj_v: Val, ci: Val, st: Val) -> Val {
    let fvr = xa_air_l_emit1("rfv", "f64", "l.load", vec![
        vec![sym("imm-type"), "f64"],
        vec![sym("var"), obj_v],
        vec![sym("imm-i"), al_wrap((11 + al_wrap((al_wrap((ci - 1)) * 8))))]
    ], st);
    xa_air_l_emit1("rfb", "val", "h.f64.box", vec![vec![sym("var"), head(fvr)]], tail(fvr))
}

/// Lower constant-index `__xa_raw_i64_ref` on a raw i64 struct known to hold field `ci`: load the field and box it as a
/// fixnum, or as a bignum through cold `rt_i64_to_val` when it does not fit.
pub fn xa_air_l_emit_raw_known_i64_ref(obj_v: Val, ci: Val, st: Val) -> Val {
    let rvr = xa_air_l_emit1("rrv", "i64", "l.load", vec![
        vec![sym("imm-type"), "i64"],
        vec![sym("var"), obj_v],
        vec![sym("imm-i"), al_wrap((11 + al_wrap((al_wrap((ci - 1)) * 8))))]
    ], st);
    let rv = head(rvr);
    let shr = xa_air_l_fresh_val("rsh_", tail(rvr));
    let ovfr = xa_air_l_fresh_val("rov_", tail(shr));
    let st1 = xa_air_l_emit_inst(xa_air_mk_inst(
        vec![vec![head(shr), "i64"], vec![head(ovfr), "b1"]],
        "l.mul.ovf",
        vec![vec![sym("var"), rv], vec![sym("imm-i"), 8]],
        None,
        None,
        None
    ), tail(ovfr));
    let bo = xa_air_l_fresh_blk("rso_", st1);
    let bv = xa_air_l_fresh_blk("rsv_", tail(bo));
    let bj = xa_air_l_fresh_blk("rsj_", tail(bv));
    let st2 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        vec![
            vec![sym("var"), head(ovfr)],
            vec![sym("blk-ref"), head(bv), None],
            vec![sym("blk-ref"), head(bo), None]
        ],
        None,
        None
    ), tail(bj));
    let fwr = xa_air_l_emit1("rfx", "val", "l.fix.word", vec![vec![sym("var"), head(shr)]], xa_air_l_open_blk(head(bo), None, None, st2));
    let st3 = xa_air_l_close_blk(xa_air_mk_term(
        "jump",
        vec![vec![sym("blk-ref"), head(bj), vec![vec![sym("var"), head(fwr)]]]],
        None,
        None
    ), tail(fwr));
    let bvr = xa_air_l_emit1("rbg", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_i64_to_val"], vec![sym("var"), rv]], xa_air_l_open_blk(head(bv), None, vec!["cold"], st3));
    let st4 = xa_air_l_close_blk(xa_air_mk_term(
        "jump",
        vec![vec![sym("blk-ref"), head(bj), vec![vec![sym("var"), head(bvr)]]]],
        None,
        None
    ), tail(bvr));
    let resr = xa_air_l_fresh_val("rr_", st4);
    cons(head(resr), xa_air_l_open_blk(head(bj), vec![vec![head(resr), "val", None]], None, tail(resr)))
}

/// Field count of the raw struct (subtag `sub`) that symbol `e` names in `env` when it is a struct parameter whose
/// guard dominates the whole body (or was elided as proven): the third table of the function's FBIP slot. Else nil.
pub fn xa_air_l_known_raw_struct_nf(sub: Val, e: Val, env: Val, st: Val) -> Val {
    let fb = xa_air_l_st_fbip(st);
    if ((!pairp(fb)) || (!pairp(tail(fb))) || (!pairp(tail(tail(fb)))) || (!symbolp(e))) {
        None
    } else {
        let km = nth(2, fb);
        let vh = xa_sb_get_val(symbol_to_string(e), env);
        let hit = (if (stringp(vh) && (!km.is_none())) { xa_sb_get_val(vh, km) } else { None });
        if (pairp(hit) && (head(hit) == sub)) {
            tail(hit)
        } else {
            None
        }
    }
}

/// Map `(pname sub nf)` struct/tuple and `(pname 'opt kind)` optional parameter entries through the entry
/// environment to SSA name -> `(sub . nf)` or `('opt . kind)`.
pub fn xa_air_l_known_struct_map(kst: Val, env: Val, acc: Val) -> Val {
    if kst.is_none() {
        acc
    } else {
        let it = head(kst);
        let vh = xa_sb_get_val(nth(0, it), env);
        let tag = nth(1, it);
        xa_air_l_known_struct_map(tail(kst), env, if (stringp(vh) && (numberp(tag) || al_eq(tag, sym("opt")))) {
            xa_sb_put(vh, cons(tag, nth(2, it)), acc)
        } else {
            acc
        })
    }
}

/// Map `(pname uniq base)` unique (`!T`) parameter entries through the entry environment to ownership entries at arena
/// depth 0 (the `__u:<param>` seeds).
pub fn xa_air_l_uniq_param_map(kst: Val, env: Val, acc: Val) -> Val {
    if kst.is_none() {
        acc
    } else {
        let vh = xa_sb_get_val(nth(0, head(kst)), env);
        xa_air_l_uniq_param_map(tail(kst), env, if (stringp(vh) && al_eq(nth(1, head(kst)), sym("uniq"))) {
            xa_sb_put(xa_air_l_uniq_key(nth(0, head(kst)), vh), cons(nth(2, head(kst)), 0), acc)
        } else {
            acc
        })
    }
}

/// Lower constant-index `__xa_raw_{f64,i64}_ref`: check tag/subtag via `h.is`, refine to the exact raw-struct kind
/// after the subtag check, verify header size, load and box the raw field (with overflow-to-bignum for i64), or
/// fall back to `rt_b_vec_ref`.
pub fn xa_air_l_emit_raw_checked_ref(sub: Val, obj_v: Val, ci: Val, st: Val) -> Val {
    let reqb = al_wrap((16 + al_wrap((ci * 8))));
    let off = al_wrap((11 + al_wrap((al_wrap((ci - 1)) * 8))));
    let kstr = (if (sub == 120) { "raw-f64-struct" } else { "raw-i64-struct" });
    let kr = xa_air_l_emit1("rsk", "b1", "h.is", vec![vec![sym("imm-kind"), kstr], vec![sym("var"), obj_v]], st);
    let bl = xa_air_l_fresh_blk("rsl_", tail(kr));
    let bf = xa_air_l_fresh_blk("rsf_", tail(bl));
    let bs = xa_air_l_fresh_blk("rss_", tail(bf));
    let bj = xa_air_l_fresh_blk("rsj_", tail(bs));
    let st1 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        vec![
            vec![sym("var"), head(kr)],
            vec![sym("blk-ref"), head(bl), None],
            vec![sym("blk-ref"), head(bs), None]
        ],
        None,
        None
    ), tail(bj));
    let st2 = xa_air_l_open_blk(head(bl), None, None, st1);
    let vrv = xa_air_l_emit1("rsr", "val", "h.refine", vec![vec![sym("var"), obj_v], vec![sym("imm-fact"), vec!["kind", kstr]]], st2);
    let rv = head(vrv);
    let hdrr = xa_air_l_emit1("rhdr", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), rv], vec![sym("imm-i"), -5]], tail(vrv));
    let szr = xa_air_l_emit1("rsz", "i64", "l.shr", vec![vec![sym("var"), head(hdrr)], vec![sym("imm-i"), 8]], tail(hdrr));
    let szok = xa_air_l_emit1("rlen", "b1", "l.uge", vec![vec![sym("var"), head(szr)], vec![sym("imm-i"), reqb]], tail(szr));
    let st3 = xa_air_l_close_blk(xa_air_mk_term(
        "br",
        vec![
            vec![sym("var"), head(szok)],
            vec![sym("blk-ref"), head(bf), None],
            vec![sym("blk-ref"), head(bs), None]
        ],
        None,
        None
    ), tail(szok));
    let st4 = xa_air_l_open_blk(head(bf), None, None, st3);
    let st5 = if (sub == 120) {
        {
            let fvr = xa_air_l_emit1("rfv", "f64", "l.load", vec![vec![sym("imm-type"), "f64"], vec![sym("var"), rv], vec![sym("imm-i"), off]], st4);
            let bpr = xa_air_l_emit1("fbp", "ptr", "l.alloc", vec![vec![sym("imm-i"), 16], vec![sym("imm-i"), 4312]], tail(fvr));
            let st4a = xa_air_l_emit_0("l.store", vec![
                vec![sym("imm-type"), "f64"],
                vec![sym("var"), head(bpr)],
                vec![sym("imm-i"), 8],
                vec![sym("var"), head(fvr)]
            ], tail(bpr));
            let bxr = xa_air_l_emit1("fbx", "val", "l.tag", vec![vec![sym("var"), head(bpr)], vec![sym("imm-i"), 5]], st4a);
            xa_air_l_close_blk(xa_air_mk_term(
                "jump",
                vec![vec![sym("blk-ref"), head(bj), vec![vec![sym("var"), head(bxr)]]]],
                None,
                None
            ), tail(bxr))
        }
    } else {
        {
            let rvr = xa_air_l_emit1("rrv", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), rv], vec![sym("imm-i"), off]], st4);
            let iv = head(rvr);
            let shr = xa_air_l_fresh_val("rsh_", tail(rvr));
            let ovfr = xa_air_l_fresh_val("rov_", tail(shr));
            let st4a = xa_air_l_emit_inst(xa_air_mk_inst(
                vec![vec![head(shr), "i64"], vec![head(ovfr), "b1"]],
                "l.mul.ovf",
                vec![vec![sym("var"), iv], vec![sym("imm-i"), 8]],
                None,
                None,
                None
            ), tail(ovfr));
            let bo = xa_air_l_fresh_blk("rso_", st4a);
            let bv = xa_air_l_fresh_blk("rsv_", tail(bo));
            let st4b = xa_air_l_close_blk(xa_air_mk_term(
                "br",
                vec![
                    vec![sym("var"), head(ovfr)],
                    vec![sym("blk-ref"), head(bv), None],
                    vec![sym("blk-ref"), head(bo), None]
                ],
                None,
                None
            ), tail(bv));
            let st4c = xa_air_l_open_blk(head(bo), None, None, st4b);
            let fwr = xa_air_l_emit1("rfx", "val", "l.fix.word", vec![vec![sym("var"), head(shr)]], st4c);
            let st4d = xa_air_l_close_blk(xa_air_mk_term(
                "jump",
                vec![vec![sym("blk-ref"), head(bj), vec![vec![sym("var"), head(fwr)]]]],
                None,
                None
            ), tail(fwr));
            let st4e = xa_air_l_open_blk(head(bv), None, vec!["cold"], st4d);
            let bvr = xa_air_l_emit1("rbg", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_i64_to_val"], vec![sym("var"), iv]], st4e);
            xa_air_l_close_blk(xa_air_mk_term(
                "jump",
                vec![vec![sym("blk-ref"), head(bj), vec![vec![sym("var"), head(bvr)]]]],
                None,
                None
            ), tail(bvr))
        }
    };
    let st6 = xa_air_l_open_blk(head(bs), None, vec!["cold"], st5);
    let cir = xa_air_l_emit_int(ci, st6);
    let svr = xa_air_l_emit1("rsv", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_vec_ref"], vec![sym("var"), obj_v], vec![sym("var"), head(cir)]], tail(cir));
    let st7 = xa_air_l_close_blk(xa_air_mk_term(
        "jump",
        vec![vec![sym("blk-ref"), head(bj), vec![vec![sym("var"), head(svr)]]]],
        None,
        None
    ), tail(svr));
    let resr = xa_air_l_fresh_val("rr_", st7);
    let st8 = xa_air_l_open_blk(head(bj), vec![vec![head(resr), "val", None]], None, tail(resr));
    cons(head(resr), st8)
}

/// Return true when every byte of `s` from index `i` through `n - 1` is 7-bit ASCII (< 128).
pub fn xa_air_l_symcase_ascii_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if (al_at(s, i) >= 128) {
        None
    } else {
        xa_air_l_symcase_ascii_p(s, al_wrap((i + 1)), n)
    }
}

/// Sample one discriminating byte from a symbol name (`>= 0` fixed offset, `-1` last, `-2` mid, `<= -100` clamped).
pub fn xa_air_l_symcase_byte_at(s: Val, sel: Val) -> Val {
    if (sel >= 0) {
        al_at(s, sel)
    } else if (sel == -1) {
        al_at(s, al_wrap((s.len() - 1)))
    } else if (sel <= -100) {
        let k = al_wrap((-100 - sel));
        let lst = al_wrap((s.len() - 1));
        al_at(s, (if (k < lst) { k } else { lst }))
    } else {
        al_at(s, (s.len() >> 1))
    }
}

/// Pack symbol length and up to two sampled bytes into a compact hash pre-key.
pub fn xa_air_l_symcase_key(s: Val, sel1: Val, sel2: Val) -> Val {
    let n = s.len();
    let b1 = (if sel1.is_none() { 0 } else { xa_air_l_symcase_byte_at(s, sel1) });
    let b2 = (if sel2.is_none() { 0 } else { xa_air_l_symcase_byte_at(s, sel2) });
    al_wrap((al_wrap((n << 16)) + al_wrap((al_wrap((b1 << 8)) + b2))))
}

/// Combine symbol length and three sampled bytes via shifts and XOR when two bytes cannot disambiguate all keys.
pub fn xa_air_l_symcase_key3(s: Val, sel1: Val, sel2: Val, sel3: Val) -> Val {
    let n = s.len();
    let b1 = xa_air_l_symcase_byte_at(s, sel1);
    let b2 = xa_air_l_symcase_byte_at(s, sel2);
    let b3 = xa_air_l_symcase_byte_at(s, sel3);
    (((al_wrap((n << 18)) ^ al_wrap((b1 << 11))) ^ al_wrap((b2 << 5))) ^ b3)
}

/// Build candidate byte-offset selectors `0..lim-1` plus `-1` (last byte) and `-2` (midpoint).
pub fn xa_air_l_symcase_cands_loop(cur: Val, lim: Val, acc: Val) -> Val {
    if (cur >= lim) {
        reverse(cons(-2, cons(-1, acc)))
    } else {
        xa_air_l_symcase_cands_loop(al_wrap((cur + 1)), lim, cons(cur, acc))
    }
}

/// Build clamped byte-offset selectors `-100 - k` for offsets `k` in `cur..lim-1` to distinguish mixed-length names.
pub fn xa_air_l_symcase_clamp_cands_loop(cur: Val, lim: Val, acc: Val) -> Val {
    if (cur >= lim) {
        reverse(acc)
    } else {
        xa_air_l_symcase_clamp_cands_loop(al_wrap((cur + 1)), lim, cons(al_wrap((-100 - cur)), acc))
    }
}

/// Take at most `n` leading elements of `xs` to bound the 3-byte selector triple search.
pub fn xa_air_l_symcase_take(xs: Val, n: Val, acc: Val) -> Val {
    if (xs.is_none() || (n <= 0)) {
        reverse(acc)
    } else {
        xa_air_l_symcase_take(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))
    }
}

/// Test whether a 0-, 1-, or 2-byte selector tuple assigns a unique pre-key to every symbol entry.
pub fn xa_air_l_symcase_pair_keys(syms: Val, sel1: Val, sel2: Val, seen: Val, acc: Val) -> Val {
    if syms.is_none() {
        reverse(acc)
    } else {
        let it = head(syms);
        let k = xa_air_l_symcase_key(head(it), sel1, sel2);
        if al_truthy(&(xa_sb_has_p(k, seen))) {
            None
        } else {
            xa_air_l_symcase_pair_keys(tail(syms), sel1, sel2, xa_sb_put(k, true, seen), cons(cons(k, it), acc))
        }
    }
}

/// Test whether a 3-byte selector triple assigns a unique pre-key to every symbol entry.
pub fn xa_air_l_symcase_pair_keys3(syms: Val, sel1: Val, sel2: Val, sel3: Val, seen: Val, acc: Val) -> Val {
    if syms.is_none() {
        reverse(acc)
    } else {
        let it = head(syms);
        let k = xa_air_l_symcase_key3(head(it), sel1, sel2, sel3);
        if al_truthy(&(xa_sb_has_p(k, seen))) {
            None
        } else {
            xa_air_l_symcase_pair_keys3(tail(syms), sel1, sel2, sel3, xa_sb_put(k, true, seen), cons(cons(k, it), acc))
        }
    }
}

/// Search pairs of byte-offset selectors for a collision-free symbol pre-key.
pub fn xa_air_l_symcase_find_sels2(syms: Val, c1: Val, rem2: Val, allc: Val) -> Val {
    if c1.is_none() {
        None
    } else if rem2.is_none() {
        let nx = tail(c1);
        if (nx.is_none() || tail(nx).is_none()) {
            None
        } else {
            xa_air_l_symcase_find_sels2(syms, nx, tail(nx), allc)
        }
    } else {
        let res = xa_air_l_symcase_pair_keys(syms, head(c1), head(rem2), None, None);
        if (!res.is_none()) {
            vec![head(c1), head(rem2), res]
        } else {
            xa_air_l_symcase_find_sels2(syms, c1, tail(rem2), allc)
        }
    }
}

/// Try single byte-offset selectors first before falling back to 2-byte selector pairs.
pub fn xa_air_l_symcase_find_sels1(syms: Val, cands: Val, allc: Val) -> Val {
    if cands.is_none() {
        xa_air_l_symcase_find_sels2(syms, allc, (if pairp(allc) { tail(allc) } else { None }), allc)
    } else {
        let res = xa_air_l_symcase_pair_keys(syms, head(cands), None, None, None);
        if (!res.is_none()) {
            vec![head(cands), None, res]
        } else {
            xa_air_l_symcase_find_sels1(syms, tail(cands), allc)
        }
    }
}

/// Search ordered selector triples from the candidate list for a collision-free 3-byte pre-key.
pub fn xa_air_l_symcase_find_sels3(syms: Val, c1: Val, c2: Val, c3: Val) -> Val {
    if c1.is_none() {
        None
    } else if (c2.is_none() || tail(c2).is_none()) {
        if tail(c1).is_none() {
            None
        } else {
            let n2 = tail(tail(c1));
            xa_air_l_symcase_find_sels3(syms, tail(c1), n2, (if pairp(n2) { tail(n2) } else { None }))
        }
    } else if c3.is_none() {
        xa_air_l_symcase_find_sels3(syms, c1, tail(c2), tail(tail(c2)))
    } else {
        let r = xa_air_l_symcase_pair_keys3(syms, head(c1), head(c2), head(c3), None, None);
        if (!r.is_none()) {
            vec![head(c1), head(c2), head(c3), r]
        } else {
            xa_air_l_symcase_find_sels3(syms, c1, c2, tail(c3))
        }
    }
}

/// Find the simplest collision-free byte-selector tuple (0, 1, 2, or 3 bytes) distinguishing all case symbols.
pub fn xa_air_l_symcase_find_sels(syms: Val, minlen: Val, maxlen: Val) -> Val {
    let res0 = xa_air_l_symcase_pair_keys(syms, None, None, None, None);
    if (!res0.is_none()) {
        vec![None, None, None, res0]
    } else {
        let lim = (if (minlen < 16) { minlen } else { 16 });
        let clim = (if (maxlen < 16) { maxlen } else { 16 });
        let cands = xa_append_fast(
            xa_air_l_symcase_cands_loop(0, lim, None),
            xa_air_l_symcase_clamp_cands_loop(lim, clim, None)
        );
        let r12 = xa_air_l_symcase_find_sels1(syms, cands, cands);
        if (!r12.is_none()) {
            vec![head(r12), nth(1, r12), None, nth(2, r12)]
        } else {
            let r3 = xa_air_l_symcase_pair_keys3(syms, 0, -2, -1, None, None);
            if (!r3.is_none()) {
                vec![0, -2, -1, r3]
            } else {
                let tc = xa_air_l_symcase_take(cands, 12, None);
                xa_air_l_symcase_find_sels3(syms, tc, (if pairp(tc) { tail(tc) } else { None }), (if (pairp(tc) && pairp(tail(tc))) { tail(tail(tc)) } else { None }))
            }
        }
    }
}

/// Round a symbol count up to the next power of two (minimum `p`) for perfect-hash table sizing.
pub fn xa_air_l_symcase_next_pow2(n: Val, p: Val) -> Val {
    if (p >= n) {
        p
    } else {
        xa_air_l_symcase_next_pow2(n, al_wrap((p * 2)))
    }
}

/// Test whether `((key * mult) >> sh) & mask` maps every symbol pre-key to a distinct table slot.
pub fn xa_air_l_symcase_try_slots(klist: Val, mask: Val, mult: Val, sh: Val, smap: Val) -> Val {
    if klist.is_none() {
        smap
    } else {
        let it = head(klist);
        let key = head(it);
        let slot = ((al_wrap((key * mult)) >> (sh & 63)) & mask);
        if al_truthy(&(xa_sb_has_p(slot, smap))) {
            None
        } else {
            xa_air_l_symcase_try_slots(tail(klist), mask, mult, sh, xa_sb_put(slot, tail(it), smap))
        }
    }
}

/// Search candidate right-shift amounts for a collision-free multiplicative perfect hash.
pub fn xa_air_l_symcase_try_shifts(klist: Val, mask: Val, mult: Val, shifts: Val) -> Val {
    if shifts.is_none() {
        None
    } else {
        let sh = head(shifts);
        let hit = xa_air_l_symcase_try_slots(klist, mask, mult, sh, None);
        if (!hit.is_none()) {
            cons(sh, hit)
        } else {
            xa_air_l_symcase_try_shifts(klist, mask, mult, tail(shifts))
        }
    }
}

/// Search candidate hash multipliers for a collision-free slot mapping.
pub fn xa_air_l_symcase_try_mults(klist: Val, mask: Val, mults: Val, shifts: Val) -> Val {
    if mults.is_none() {
        None
    } else {
        let mult = head(mults);
        let hit = xa_air_l_symcase_try_shifts(klist, mask, mult, shifts);
        if (!hit.is_none()) {
            cons(mult, hit)
        } else {
            xa_air_l_symcase_try_mults(klist, mask, tail(mults), shifts)
        }
    }
}

/// Search candidate power-of-two table sizes (up to 256) for a minimal collision-free perfect hash.
pub fn xa_air_l_symcase_try_ms(klist: Val, ms: Val, mults: Val, shifts: Val) -> Val {
    if ms.is_none() {
        None
    } else {
        let m = head(ms);
        let hit = xa_air_l_symcase_try_mults(klist, al_wrap((m - 1)), mults, shifts);
        if (!hit.is_none()) {
            vec![m, head(hit), head(tail(hit)), tail(tail(hit))]
        } else {
            xa_air_l_symcase_try_ms(klist, tail(ms), mults, shifts)
        }
    }
}

/// Solve an O(1) multiplicative perfect hash `(sel1 sel2 msz mult sh smap sel3)` for a symbol `case`, or nil.
pub fn xa_air_l_symcase_solve(syms: Val, cnt: Val, minlen: Val, maxlen: Val) -> Val {
    let sels = xa_air_l_symcase_find_sels(syms, minlen, maxlen);
    if sels.is_none() {
        None
    } else {
        let sel1 = head(sels);
        let sel2 = nth(1, sels);
        let sel3 = nth(2, sels);
        let klist = nth(3, sels);
        let m0 = xa_air_l_symcase_next_pow2(cnt, 4);
        let m1 = (if (al_wrap((m0 * 2)) < 256) { al_wrap((m0 * 2)) } else { 256 });
        let m2 = (if (al_wrap((m0 * 4)) < 256) { al_wrap((m0 * 4)) } else { 256 });
        let ms = (if (m0 > 256) { None } else { (if (m0 == 256) { vec![256] } else { (if (m1 == m2) { vec![m0, m1] } else { vec![m0, m1, m2] }) }) });
        let s1 = vec![16, 8, 0, 12, 4, 20, 24, 28, 22, 18, 14, 10, 6, 2, 26, 30, 32, 34, 36];
        let h1 = xa_air_l_symcase_try_ms(klist, ms, vec![1], vec![0, 8, 16, 1, 2, 4, 12, 20]);
        let sol = if (!h1.is_none()) {
            h1
        } else {
            xa_air_l_symcase_try_ms(klist, ms, vec![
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
        };
        if sol.is_none() {
            None
        } else {
            vec![sel1, sel2, head(sol), nth(1, sol), nth(2, sol), nth(3, sol), sel3]
        }
    }
}

/// Bucket canonical symbol names by first byte and length. Reject skewed tables rather than growing a linear search.
pub fn xa_air_l_symcase_prefix_slots(syms: Val, mask: Val, slots: Val) -> Val {
    if syms.is_none() {
        slots
    } else {
        let it = head(syms);
        let s = head(it);
        let k = (al_wrap((al_at(s, 0) + al_wrap((s.len() << 2)))) & mask);
        let bucket = xa_sb_get_val(k, slots);
        if (pairp(bucket) && pairp(tail(bucket)) && pairp(tail(tail(bucket)))) {
            None
        } else {
            xa_air_l_symcase_prefix_slots(tail(syms), mask, xa_sb_put(k, cons(tail(it), bucket), slots))
        }
    }
}

/// Prefer a cheap bounded prefix dispatch on medium-sized, well-distributed cases; keep the PHF for skewed names.
pub fn xa_air_l_symcase_prefix(syms: Val, cnt: Val) -> Val {
    if ((cnt >= 12) && (cnt <= 64)) {
        let n = xa_air_l_symcase_next_pow2(al_wrap((cnt * 2)), 32);
        let slots = xa_air_l_symcase_prefix_slots(syms, al_wrap((n - 1)), HashMap::new());
        if slots.is_none() {
            None
        } else {
            vec![sym("prefix"), n, slots]
        }
    } else {
        None
    }
}

/// Classify and deduplicate one `case` clause's keys (nil, t, PHF/non-PHF symbol, fixnum, other), keeping first match.
pub fn xa_air_l_case_scan_keys(keys: Val, arm_idx: Val, pst: Val, kept_p: Val) -> Val {
    if keys.is_none() {
        cons(kept_p, pst)
    } else {
        let k = head(keys);
        let rem = tail(keys);
        let seen_sym = nth(0, pst);
        let seen_fx = nth(1, pst);
        let seen_nil = nth(2, pst);
        let t_arm = nth(3, pst);
        let pi = nth(4, pst);
        let nonphf = nth(5, pst);
        let fi = nth(6, pst);
        let all_rev = nth(7, pst);
        if k.is_none() {
            if al_truthy(&(seen_nil)) {
                xa_air_l_case_scan_keys(rem, arm_idx, pst, kept_p)
            } else {
                xa_air_l_case_scan_keys(rem, arm_idx, vec![seen_sym, seen_fx, true, t_arm, pi, nonphf, fi, cons(vec![None, None, arm_idx], all_rev)], true)
            }
        } else if (al_eq(k, true) || (symbolp(k) && (string_downcase(symbol_to_string(k)) == "t"))) {
            if (!t_arm.is_none()) {
                xa_air_l_case_scan_keys(rem, arm_idx, pst, kept_p)
            } else {
                xa_air_l_case_scan_keys(rem, arm_idx, vec![seen_sym, seen_fx, seen_nil, arm_idx, pi, nonphf, fi, cons(vec![true, true, arm_idx], all_rev)], true)
            }
        } else if symbolp(k) {
            let orig = symbol_to_string(k);
            let low = string_downcase(orig);
            if al_truthy(&(xa_sb_has_p(low, seen_sym))) {
                xa_air_l_case_scan_keys(rem, arm_idx, pst, kept_p)
            } else {
                let nsym = xa_sb_put(low, true, seen_sym);
                let slen = low.len();
                if ((slen >= 1) && (slen < 256) && al_truthy(&(xa_air_l_symcase_ascii_p(low, 0, slen)))) {
                    let pc = nth(1, pi);
                    let nmin = (if (pc == 0) { slen } else { (if (slen < nth(2, pi)) { slen } else { nth(2, pi) }) });
                    let nmax = (if (pc == 0) { slen } else { (if (slen > nth(3, pi)) { slen } else { nth(3, pi) }) });
                    let npi = vec![cons(vec![low, orig, arm_idx], nth(0, pi)), al_wrap((pc + 1)), nmin, nmax];
                    xa_air_l_case_scan_keys(rem, arm_idx, vec![
                        nsym,
                        seen_fx,
                        seen_nil,
                        t_arm,
                        npi,
                        nonphf,
                        fi,
                        cons(vec![sym("phf-sym"), orig, arm_idx], all_rev)
                    ], true)
                } else {
                    xa_air_l_case_scan_keys(rem, arm_idx, vec![
                        nsym,
                        seen_fx,
                        seen_nil,
                        t_arm,
                        pi,
                        cons(vec![orig, arm_idx], nonphf),
                        fi,
                        cons(vec![sym("nonphf-sym"), orig, arm_idx], all_rev)
                    ], true)
                }
            }
        } else if (numberp(k) && (!f64p(k)) && al_truthy(&(xa_air_l_fixnum_fits(k)))) {
            if al_truthy(&(xa_sb_has_p(k, seen_fx))) {
                xa_air_l_case_scan_keys(rem, arm_idx, pst, kept_p)
            } else {
                let nfx = xa_sb_put(k, true, seen_fx);
                let fc = nth(1, fi);
                let nmin = (if (fc == 0) { k } else { (if (k < nth(2, fi)) { k } else { nth(2, fi) }) });
                let nmax = (if (fc == 0) { k } else { (if (k > nth(3, fi)) { k } else { nth(3, fi) }) });
                let nfi = vec![cons(cons(k, arm_idx), nth(0, fi)), al_wrap((fc + 1)), nmin, nmax];
                xa_air_l_case_scan_keys(rem, arm_idx, vec![seen_sym, nfx, seen_nil, t_arm, pi, nonphf, nfi, cons(vec![sym("fix"), k, arm_idx], all_rev)], true)
            }
        } else {
            xa_air_l_case_scan_keys(rem, arm_idx, vec![
                seen_sym,
                seen_fx,
                seen_nil,
                t_arm,
                pi,
                nonphf,
                fi,
                cons(vec![sym("other"), k, arm_idx], all_rev)
            ], true)
        }
    }
}

/// Scan `case` clauses up to the first default clause; return `(pst arms def-body)` or nil on malformed syntax.
pub fn xa_air_l_case_scan_clauses(cls: Val, pst: Val, arms_rev: Val, next_arm: Val) -> Val {
    if cls.is_none() {
        vec![pst, reverse(arms_rev), None]
    } else {
        let cl = head(cls);
        let rem = tail(cls);
        if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            None
        } else {
            let hd = head(cl);
            let body = tail(cl);
            if al_truthy(&(xa_air_l_is_case_default_p(hd))) {
                vec![pst, reverse(arms_rev), body]
            } else if (pairp(hd) && (!al_truthy(&(xa_air_proper_list_p(hd))))) {
                None
            } else {
                let keys = (if hd.is_none() { None } else { (if pairp(hd) { hd } else { vec![hd] }) });
                if keys.is_none() {
                    xa_air_l_case_scan_clauses(rem, pst, arms_rev, next_arm)
                } else {
                    let kr = xa_air_l_case_scan_keys(keys, next_arm, pst, None);
                    if al_truthy(&(head(kr))) {
                        xa_air_l_case_scan_clauses(rem, tail(kr), cons(cons(next_arm, body), arms_rev), al_wrap((next_arm + 1)))
                    } else {
                        xa_air_l_case_scan_clauses(rem, tail(kr), arms_rev, next_arm)
                    }
                }
            }
        }
    }
}

/// Keep only keys that can still match in the fallback chain after tag-partitioned symbol PHF and/or fixnum dispatch.
pub fn xa_air_l_case_filter_rem(items: Val, use_sym: Val, use_fx: Val, acc: Val) -> Val {
    if items.is_none() {
        reverse(acc)
    } else {
        let it = head(items);
        let kd = nth(0, it);
        let rem = tail(items);
        if (al_eq(kd, sym("phf-sym")) || al_eq(kd, sym("nonphf-sym"))) {
            if al_truthy(&(use_sym)) {
                xa_air_l_case_filter_rem(rem, use_sym, use_fx, acc)
            } else {
                xa_air_l_case_filter_rem(rem, use_sym, use_fx, cons(vec![sym("sym"), nth(1, it), nth(2, it)], acc))
            }
        } else if al_eq(kd, true) {
            if al_truthy(&(use_sym)) {
                xa_air_l_case_filter_rem(rem, use_sym, use_fx, acc)
            } else {
                xa_air_l_case_filter_rem(rem, use_sym, use_fx, cons(it, acc))
            }
        } else if al_eq(kd, sym("fix")) {
            if al_truthy(&(use_fx)) {
                xa_air_l_case_filter_rem(rem, use_sym, use_fx, acc)
            } else {
                xa_air_l_case_filter_rem(rem, use_sym, use_fx, cons(it, acc))
            }
        } else {
            xa_air_l_case_filter_rem(rem, use_sym, use_fx, cons(it, acc))
        }
    }
}

/// Plan fast-path `case` lowering (symbol PHF and/or fixnum switch/BST plus remaining chain), or nil to use the linear chain.
pub fn xa_air_l_case_plan(cls: Val) -> Val {
    let init_pst = vec![
        HashMap::new(),
        HashMap::new(),
        None,
        None,
        vec![None, 0, 0, 0],
        None,
        vec![None, 0, 0, 0],
        None
    ];
    let sc = xa_air_l_case_scan_clauses(cls, init_pst, None, 0);
    if sc.is_none() {
        None
    } else {
        let pst = nth(0, sc);
        let arms = nth(1, sc);
        let def_body = nth(2, sc);
        let t_arm = nth(3, pst);
        let pi = nth(4, pst);
        let phf_syms = reverse(nth(0, pi));
        let phf_cnt = nth(1, pi);
        let phf_min = nth(2, pi);
        let phf_max = nth(3, pi);
        let nonphf = reverse(nth(5, pst));
        let fi = nth(6, pst);
        let fx_items = reverse(nth(0, fi));
        let fx_cnt = nth(1, fi);
        let fx_min = nth(2, fi);
        let fx_max = nth(3, fi);
        let all_items = reverse(nth(7, pst));
        let prefix = xa_air_l_symcase_prefix(phf_syms, phf_cnt);
        let sol = (if al_truthy(&(prefix)) { prefix } else { (if ((phf_cnt >= 4) && (phf_cnt <= 256)) { xa_air_l_symcase_solve(phf_syms, phf_cnt, phf_min, phf_max) } else { None }) });
        let use_sym = (!sol.is_none());
        let use_fx = (fx_cnt >= 4);
        if ((!al_truthy(&(use_sym))) && (!al_truthy(&(use_fx)))) {
            None
        } else {
            let sym_spec = (if al_truthy(&(use_sym)) { vec![sol, phf_min, phf_max, t_arm, nonphf] } else { None });
            let fx_spec = (if al_truthy(&(use_fx)) { vec![fx_items, fx_cnt, fx_min, fx_max] } else { None });
            let rem_items = xa_air_l_case_filter_rem(all_items, use_sym, use_fx, None);
            vec![arms, def_body, sym_spec, fx_spec, rem_items]
        }
    }
}

/// Allocate one shared arm block per reachable `case` clause and return `(arm-blk-map arm-blks st)`.
pub fn xa_air_l_case_alloc_arms(arms: Val, ab_map: Val, ab_acc: Val, st: Val) -> Val {
    if arms.is_none() {
        vec![ab_map, reverse(ab_acc), st]
    } else {
        let a = head(arms);
        let br = xa_air_l_fresh_blk("csa_", st);
        let ab = head(br);
        xa_air_l_case_alloc_arms(tail(arms), xa_sb_put(head(a), ab, ab_map), cons(cons(ab, tail(a)), ab_acc), tail(br))
    }
}

/// Emit AIR-L instructions loading and zero-extending one discriminating byte from symbol name `nm` (length `ln`).
pub fn xa_air_l_symcase_emit_byte(nm: Val, ln: Val, lm1_opt: Val, sel: Val, st: Val) -> Val {
    if (sel >= 0) {
        let rb = xa_air_l_emit1("csb", "i8", "l.load", vec![vec![sym("imm-type"), "i8"], vec![sym("var"), nm], vec![sym("imm-i"), al_wrap((14 + sel))]], st);
        xa_air_l_emit1("csbz", "i64", "l.zext", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(rb)]], tail(rb))
    } else if (sel == -1) {
        let ri = if lm1_opt.is_none() {
            xa_air_l_emit1("csi", "i64", "l.sub", vec![vec![sym("var"), ln], vec![sym("imm-i"), 1]], st)
        } else {
            cons(lm1_opt, st)
        };
        let rb = xa_air_l_emit1("csb", "i8", "l.loadx", vec![
            vec![sym("imm-type"), "i8"],
            vec![sym("var"), nm],
            vec![sym("var"), head(ri)],
            vec![sym("imm-i"), 1],
            vec![sym("imm-i"), 14]
        ], tail(ri));
        xa_air_l_emit1("csbz", "i64", "l.zext", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(rb)]], tail(rb))
    } else if (sel <= -100) {
        let k = al_wrap((-100 - sel));
        let rl = if lm1_opt.is_none() {
            xa_air_l_emit1("csl", "i64", "l.sub", vec![vec![sym("var"), ln], vec![sym("imm-i"), 1]], st)
        } else {
            cons(lm1_opt, st)
        };
        let rc = xa_air_l_emit1("csc", "b1", "l.ult", vec![vec![sym("var"), head(rl)], vec![sym("imm-i"), k]], tail(rl));
        let ri = xa_air_l_emit1("csi", "i64", "l.select", vec![vec![sym("var"), head(rc)], vec![sym("var"), head(rl)], vec![sym("imm-i"), k]], tail(rc));
        let rb = xa_air_l_emit1("csb", "i8", "l.loadx", vec![
            vec![sym("imm-type"), "i8"],
            vec![sym("var"), nm],
            vec![sym("var"), head(ri)],
            vec![sym("imm-i"), 1],
            vec![sym("imm-i"), 14]
        ], tail(ri));
        xa_air_l_emit1("csbz", "i64", "l.zext", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(rb)]], tail(rb))
    } else {
        let ri = xa_air_l_emit1("csi", "i64", "l.shr", vec![vec![sym("var"), ln], vec![sym("imm-i"), 1]], st);
        let rb = xa_air_l_emit1("csb", "i8", "l.loadx", vec![
            vec![sym("imm-type"), "i8"],
            vec![sym("var"), nm],
            vec![sym("var"), head(ri)],
            vec![sym("imm-i"), 1],
            vec![sym("imm-i"), 14]
        ], tail(ri));
        xa_air_l_emit1("csbz", "i64", "l.zext", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(rb)]], tail(rb))
    }
}

/// Emit AIR-L instructions computing the packed length+bytes hash pre-key matching `xa-air-l-symcase-key`/`key3`.
pub fn xa_air_l_symcase_emit_key(nm: Val, ln: Val, lm1_opt: Val, sel1: Val, sel2: Val, sel3: Val, st: Val) -> Val {
    if (!sel3.is_none()) {
        let k0 = xa_air_l_emit1("csk", "i64", "l.shl", vec![vec![sym("var"), ln], vec![sym("imm-i"), 18]], st);
        let b1 = xa_air_l_symcase_emit_byte(nm, ln, lm1_opt, sel1, tail(k0));
        let s1 = xa_air_l_emit1("css", "i64", "l.shl", vec![vec![sym("var"), head(b1)], vec![sym("imm-i"), 11]], tail(b1));
        let k1 = xa_air_l_emit1("csk", "i64", "l.xor", vec![vec![sym("var"), head(k0)], vec![sym("var"), head(s1)]], tail(s1));
        let b2 = xa_air_l_symcase_emit_byte(nm, ln, lm1_opt, sel2, tail(k1));
        let s2 = xa_air_l_emit1("css", "i64", "l.shl", vec![vec![sym("var"), head(b2)], vec![sym("imm-i"), 5]], tail(b2));
        let k2 = xa_air_l_emit1("csk", "i64", "l.xor", vec![vec![sym("var"), head(k1)], vec![sym("var"), head(s2)]], tail(s2));
        let b3 = xa_air_l_symcase_emit_byte(nm, ln, lm1_opt, sel3, tail(k2));
        xa_air_l_emit1("csk", "i64", "l.xor", vec![vec![sym("var"), head(k2)], vec![sym("var"), head(b3)]], tail(b3))
    } else {
        let k0 = xa_air_l_emit1("csk", "i64", "l.shl", vec![vec![sym("var"), ln], vec![sym("imm-i"), 16]], st);
        let k1 = if sel1.is_none() {
            k0
        } else {
            {
                let b1 = xa_air_l_symcase_emit_byte(nm, ln, lm1_opt, sel1, tail(k0));
                let s1 = xa_air_l_emit1("css", "i64", "l.shl", vec![vec![sym("var"), head(b1)], vec![sym("imm-i"), 8]], tail(b1));
                xa_air_l_emit1("csk", "i64", "l.or", vec![vec![sym("var"), head(k0)], vec![sym("var"), head(s1)]], tail(s1))
            }
        };
        if sel2.is_none() {
            k1
        } else {
            let b2 = xa_air_l_symcase_emit_byte(nm, ln, lm1_opt, sel2, tail(k1));
            xa_air_l_emit1("csk", "i64", "l.or", vec![vec![sym("var"), head(k1)], vec![sym("var"), head(b2)]], tail(b2))
        }
    }
}

/// Build dense `sw-arm` entries for all `0..lim-1` PHF slots, allocating a verification block for each occupied slot.
pub fn xa_air_l_symcase_build_slots(idx: Val, lim: Val, smap: Val, ab_map: Val, miss_b: Val, margs: Val, sw_acc: Val, sb_acc: Val, st: Val) -> Val {
    if (idx >= lim) {
        vec![reverse(sw_acc), reverse(sb_acc), st]
    } else {
        let hit = xa_sb_get_val(idx, smap);
        if hit.is_none() {
            xa_air_l_symcase_build_slots(al_wrap((idx + 1)), lim, smap, ab_map, miss_b, margs, cons(vec![sym("sw-arm"), idx, vec![sym("blk-ref"), miss_b, margs]], sw_acc), sb_acc, st)
        } else {
            let br = xa_air_l_fresh_blk("css_", st);
            let sb = head(br);
            let ab = xa_sb_get_val(nth(2, hit), ab_map);
            xa_air_l_symcase_build_slots(al_wrap((idx + 1)), lim, smap, ab_map, miss_b, margs, cons(vec![sym("sw-arm"), idx, vec![sym("blk-ref"), sb, margs]], sw_acc), cons(vec![sb, nth(1, hit), ab], sb_acc), tail(br))
        }
    }
}

/// Emit exact `h.eq` symbol verification blocks for every occupied PHF slot.
pub fn xa_air_l_symcase_emit_slot_blks(sblks: Val, subj: Val, miss_b: Val, st: Val) -> Val {
    if sblks.is_none() {
        st
    } else {
        let it = head(sblks);
        let sb = nth(0, it);
        let orig = nth(1, it);
        let ab = nth(2, it);
        let st1 = xa_air_l_open_blk_mut(sb, None, None, st);
        let sr = xa_air_l_emit_sym(orig, st1);
        let er = xa_air_l_emit1("cse", "b1", "h.eq", vec![vec![sym("var"), subj], vec![sym("var"), head(sr)]], tail(sr));
        let st2 = xa_air_l_close_blk(xa_air_l_br_term(head(er), ab, miss_b, tail(er)), tail(er));
        xa_air_l_symcase_emit_slot_blks(tail(sblks), subj, miss_b, st2)
    }
}

/// Emit the linear `h.eq` tail chain for excluded non-PHF symbol keys (empty, >= 256 bytes, or non-ASCII).
pub fn xa_air_l_symcase_emit_nonphf(items: Val, subj: Val, ab_map: Val, def_b: Val, st: Val) -> Val {
    let it = head(items);
    let rem = tail(items);
    let ab = xa_sb_get_val(nth(1, it), ab_map);
    let sr = xa_air_l_emit_sym(nth(0, it), st);
    let er = xa_air_l_emit1("csne", "b1", "h.eq", vec![vec![sym("var"), subj], vec![sym("var"), head(sr)]], tail(sr));
    if rem.is_none() {
        xa_air_l_close_blk(xa_air_l_br_term(head(er), ab, def_b, tail(er)), tail(er))
    } else {
        let br = xa_air_l_fresh_blk("csnt_", tail(er));
        let nb = head(br);
        let __th_1 = br;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_air_l_close_blk(xa_air_l_br_term(head(er), ab, nb, tail(br)), __th_2);
        let __th_4 = xa_air_l_open_blk_mut(nb, None, None, __th_3);
        xa_air_l_symcase_emit_nonphf(rem, subj, ab_map, def_b, __th_4)
    }
}

/// Build a dense switch with one exact-match chain per nonempty bucket; misses keep the non-PHF fallback.
pub fn xa_air_l_symcase_prefix_arms(idx: Val, n: Val, slots: Val, miss_b: Val, margs: Val, arms: Val, checks: Val, st: Val) -> Val {
    if (idx >= n) {
        vec![reverse(arms), checks, st]
    } else {
        let bucket = xa_sb_get_val(idx, slots);
        let b = (if bucket.is_none() { cons(miss_b, st) } else { xa_air_l_fresh_blk("csp_", st) });
        xa_air_l_symcase_prefix_arms(al_wrap((idx + 1)), n, slots, miss_b, margs, cons(vec![sym("sw-arm"), idx, vec![sym("blk-ref"), head(b), margs]], arms), (if bucket.is_none() { checks } else { cons(cons(head(b), bucket), checks) }), tail(b))
    }
}

/// Compare the interned symbol, not just the hash, so an unlisted name can never select a case body.
pub fn xa_air_l_symcase_prefix_checks(checks: Val, subj: Val, ab_map: Val, miss_b: Val, st: Val) -> Val {
    if checks.is_none() {
        st
    } else {
        let entry = head(checks);
        let __th_1 = st;
        let __th_2 = xa_air_l_open_blk_mut(head(entry), None, None, __th_1);
        let __th_3 = xa_air_l_symcase_emit_nonphf(reverse(tail(entry)), subj, ab_map, miss_b, __th_2);
        xa_air_l_symcase_prefix_checks(tail(checks), subj, ab_map, miss_b, __th_3)
    }
}

/// Dispatch on a canonical name's first byte and length. Even an empty name has a NUL byte at offset zero.
pub fn xa_air_l_symcase_emit_prefix(nm: Val, ln: Val, subj: Val, sol: Val, ab_map: Val, miss_b: Val, st: Val) -> Val {
    let n = nth(1, sol);
    let br = xa_air_l_symcase_emit_byte(nm, ln, None, 0, st);
    let lr = xa_air_l_emit1("cspl", "i64", "l.shl", vec![vec![sym("var"), ln], vec![sym("imm-i"), 2]], tail(br));
    let kr = xa_air_l_emit1("cspk", "i64", "l.add", vec![vec![sym("var"), head(br)], vec![sym("var"), head(lr)]], tail(lr));
    let sr = xa_air_l_emit1("csps", "i64", "l.and", vec![vec![sym("var"), head(kr)], vec![sym("imm-i"), al_wrap((n - 1))]], tail(kr));
    let margs = xa_air_l_mut_blk_args(tail(sr));
    let ar = xa_air_l_symcase_prefix_arms(0, n, nth(2, sol), miss_b, margs, None, None, tail(sr));
    let sw = xa_air_mk_term(
        "switch",
        cons(
            vec![sym("var"), head(sr)],
            xa_append_fast(nth(0, ar), vec![vec![sym("blk-ref"), miss_b, margs]])
        ),
        None,
        None
    );
    let st1 = xa_air_l_close_blk(sw, nth(2, ar));
    xa_air_l_symcase_prefix_checks(nth(1, ar), subj, ab_map, miss_b, st1)
}

/// Emit the O(1) symbol dispatch subgraph and check its candidate names by identity.
pub fn xa_air_l_symcase_emit(sym_b: Val, subj: Val, sym_spec: Val, ab_map: Val, def_b: Val, st: Val) -> Val {
    let sol = nth(0, sym_spec);
    let t_arm = nth(3, sym_spec);
    let nonphf = nth(4, sym_spec);
    let mr = (if nonphf.is_none() { cons(def_b, st) } else { xa_air_l_fresh_blk("csnp_", st) });
    let miss_b = head(mr);
    let st0 = xa_air_l_open_blk_mut(sym_b, None, None, tail(mr));
    let st1 = if t_arm.is_none() {
        st0
    } else {
        {
            let tab = xa_sb_get_val(t_arm, ab_map);
            let tv = xa_air_l_emit_t(st0);
            let te = xa_air_l_emit1("cst", "b1", "h.eq", vec![vec![sym("var"), subj], vec![sym("var"), head(tv)]], tail(tv));
            let bp = xa_air_l_fresh_blk("csph_", tail(te));
            let __th_1 = bp;
            let __th_2 = tail(__th_1);
            let __th_3 = xa_air_l_close_blk(xa_air_l_br_term(head(te), tab, head(bp), tail(bp)), __th_2);
            xa_air_l_open_blk_mut(head(bp), None, None, __th_3)
        }
    };
    let subjr = xa_air_l_emit1("cssr", "val", "h.refine", vec![vec![sym("var"), subj], vec![sym("imm-fact"), vec!["kind", "symbol"]]], st1);
    let nmr = xa_air_l_emit1("csnm", "val", "l.load", vec![vec![sym("imm-type"), "val"], vec![sym("var"), head(subjr)], vec![sym("imm-i"), 5]], tail(subjr));
    let nm = head(nmr);
    let lnr = xa_air_l_emit1("csln", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), nm], vec![sym("imm-i"), 6]], tail(nmr));
    let ln = head(lnr);
    let st2 = if al_eq(head(sol), sym("prefix")) {
        xa_air_l_symcase_emit_prefix(nm, ln, subj, sol, ab_map, miss_b, tail(lnr))
    } else {
        xa_air_l_symcase_emit_phf(nm, ln, subj, sym_spec, ab_map, miss_b, tail(lnr))
    };
    if nonphf.is_none() {
        st2
    } else {
        xa_air_l_symcase_emit_nonphf(nonphf, subj, ab_map, def_b, xa_air_l_open_blk_mut(miss_b, None, None, st2))
    }
}

/// Emit the multiplicative PHF when the bounded prefix buckets are unsuitable.
pub fn xa_air_l_symcase_emit_phf(nm: Val, ln: Val, subj: Val, sym_spec: Val, ab_map: Val, miss_b: Val, st: Val) -> Val {
    let sol = nth(0, sym_spec);
    let minlen = nth(1, sym_spec);
    let maxlen = nth(2, sym_spec);
    let sel1 = nth(0, sol);
    let sel2 = nth(1, sol);
    let msz = nth(2, sol);
    let mult = nth(3, sol);
    let sh = nth(4, sol);
    let smap = nth(5, sol);
    let sel3 = nth(6, sol);
    let lres = if (minlen == maxlen) {
        {
            let r = xa_air_l_emit1("cslk", "b1", "l.eq", vec![vec![sym("var"), ln], vec![sym("imm-i"), minlen]], st);
            vec![None, head(r), tail(r)]
        }
    } else {
        {
            let dr = xa_air_l_emit1("csld", "i64", "l.sub", vec![vec![sym("var"), ln], vec![sym("imm-i"), minlen]], st);
            let r = xa_air_l_emit1("cslk", "b1", "l.ule", vec![vec![sym("var"), head(dr)], vec![sym("imm-i"), al_wrap((maxlen - minlen))]], tail(dr));
            vec![(if (minlen == 1) { head(dr) } else { None }), head(r), tail(r)]
        }
    };
    let lm1_opt = nth(0, lres);
    let lok_v = nth(1, lres);
    let bh = xa_air_l_fresh_blk("csh_", nth(2, lres));
    let st2 = {
        let __th_1 = bh;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_air_l_close_blk(xa_air_l_br_term(lok_v, head(bh), miss_b, tail(bh)), __th_2);
        xa_air_l_open_blk_mut(head(bh), None, None, __th_3)
    };
    let sr = if (sel1.is_none() && sel2.is_none() && sel3.is_none() && (mult == 1) && (sh == 16)) {
        cons(ln, st2)
    } else {
        {
            let kr = xa_air_l_symcase_emit_key(nm, ln, lm1_opt, sel1, sel2, sel3, st2);
            let pr = if (mult == 1) {
                kr
            } else {
                xa_air_l_emit1("csm", "i64", "l.mul", vec![vec![sym("var"), head(kr)], vec![sym("imm-i"), mult]], tail(kr))
            };
            if (sh == 0) {
                pr
            } else {
                xa_air_l_emit1("csh", "i64", "l.shr", vec![vec![sym("var"), head(pr)], vec![sym("imm-i"), sh]], tail(pr))
            }
        }
    };
    let slr = xa_air_l_emit1("cssl", "i64", "l.and", vec![vec![sym("var"), head(sr)], vec![sym("imm-i"), al_wrap((msz - 1))]], tail(sr));
    let margs = xa_air_l_mut_blk_args(tail(slr));
    let slb = xa_air_l_symcase_build_slots(0, msz, smap, ab_map, miss_b, margs, None, None, tail(slr));
    let sw_arms = nth(0, slb);
    let sblks = nth(1, slb);
    let sw_term = xa_air_mk_term(
        "switch",
        cons(
            vec![sym("var"), head(slr)],
            xa_append_fast(sw_arms, vec![vec![sym("blk-ref"), miss_b, margs]])
        ),
        None,
        None
    );
    let st3 = xa_air_l_close_blk(sw_term, nth(2, slb));
    xa_air_l_symcase_emit_slot_blks(sblks, subj, miss_b, st3)
}

/// Wrap each `(key . arm-idx)` pair into a singleton sorted run for bottom-up tail-recursive merge sort.
pub fn xa_air_l_case_fx_runs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_l_case_fx_runs(tail(xs), cons(vec![head(xs)], acc))
    }
}

/// Merge two sorted lists of `(key . arm-idx)` pairs by ascending fixnum key.
pub fn xa_air_l_case_fx_merge(a: Val, b: Val, acc: Val) -> Val {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else if (head(head(a)) < head(head(b))) {
        xa_air_l_case_fx_merge(tail(a), b, cons(head(a), acc))
    } else {
        xa_air_l_case_fx_merge(a, tail(b), cons(head(b), acc))
    }
}

/// Perform one pairwise merge pass over a list of sorted fixnum-key runs.
pub fn xa_air_l_case_fx_merge_pass(runs: Val, acc: Val) -> Val {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_air_l_case_fx_merge_pass(tail(tail(runs)), cons(xa_air_l_case_fx_merge(head(runs), head(tail(runs)), None), acc))
    }
}

/// Sort `(key . arm-idx)` runs to a single ascending list using bottom-up merge sort.
pub fn xa_air_l_case_fx_sort_loop(runs: Val) -> Val {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_air_l_case_fx_sort_loop(xa_air_l_case_fx_merge_pass(runs, None))
    }
}

/// Build `sw-arm` operands mapping each fixnum `(key . arm-idx)` entry to its shared arm block.
pub fn xa_air_l_case_fx_mk_arms(items: Val, ab_map: Val, margs: Val, acc: Val) -> Val {
    if items.is_none() {
        reverse(acc)
    } else {
        let it = head(items);
        let ab = xa_sb_get_val(tail(it), ab_map);
        xa_air_l_case_fx_mk_arms(tail(items), ab_map, margs, cons(vec![sym("sw-arm"), head(it), vec![sym("blk-ref"), ab, margs]], acc))
    }
}

/// Emit a balanced binary search tree of `l.lt`/`l.eq` compares over sorted vector `arr` using an explicit worklist.
pub fn xa_air_l_case_fx_emit_bst(work: Val, arr: Val, kv: Val, ab_map: Val, def_b: Val, st: Val) -> Val {
    if work.is_none() {
        st
    } else {
        let item = head(work);
        let rem = tail(work);
        let blk = nth(0, item);
        let lo = nth(1, item);
        let hi = nth(2, item);
        let open_p = nth(3, item);
        let n = al_wrap((hi - lo));
        let st0 = (if al_truthy(&(open_p)) { st } else { xa_air_l_open_blk_mut(blk, None, None, st) });
        if (n == 1) {
            let e0 = al_vec_ref(arr, lo);
            let ab0 = xa_sb_get_val(tail(e0), ab_map);
            let cr = xa_air_l_emit1("csbe", "b1", "l.eq", vec![vec![sym("var"), kv], vec![sym("imm-i"), head(e0)]], st0);
            let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(cr), ab0, def_b, tail(cr)), tail(cr));
            xa_air_l_case_fx_emit_bst(rem, arr, kv, ab_map, def_b, st1)
        } else if (n == 2) {
            let e0 = al_vec_ref(arr, lo);
            let ab0 = xa_sb_get_val(tail(e0), ab_map);
            let br1 = xa_air_l_fresh_blk("csb_", st0);
            let cr = xa_air_l_emit1("csbe", "b1", "l.eq", vec![vec![sym("var"), kv], vec![sym("imm-i"), head(e0)]], tail(br1));
            let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(cr), ab0, head(br1), tail(cr)), tail(cr));
            xa_air_l_case_fx_emit_bst(cons(vec![head(br1), al_wrap((lo + 1)), hi, None], rem), arr, kv, ab_map, def_b, st1)
        } else {
            let mid = al_wrap((lo + (n >> 1)));
            let piv = head(al_vec_ref(arr, mid));
            let brl = xa_air_l_fresh_blk("csbl_", st0);
            let brr = xa_air_l_fresh_blk("csbr_", tail(brl));
            let cr = xa_air_l_emit1("csbl", "b1", "l.lt", vec![vec![sym("var"), kv], vec![sym("imm-i"), piv]], tail(brr));
            let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(cr), head(brl), head(brr), tail(cr)), tail(cr));
            xa_air_l_case_fx_emit_bst(cons(vec![head(brl), lo, mid, None], cons(vec![head(brr), mid, hi, None], rem)), arr, kv, ab_map, def_b, st1)
        }
    }
}

/// Emit fixnum `case` dispatch inside `int-b`: unbox `k`, then emit a dense/small `switch` or O(log n) balanced BST.
pub fn xa_air_l_case_fx_emit(int_b: Val, subj: Val, bits_opt: Val, fx_spec: Val, ab_map: Val, def_b: Val, st: Val) -> Val {
    let fx_items = nth(0, fx_spec);
    let fx_cnt = nth(1, fx_spec);
    let fx_min = nth(2, fx_spec);
    let fx_max = nth(3, fx_spec);
    let span = ((fx_max - fx_min) + 1);
    let dense_p = ((span > 0) && ((span <= 256) && (span <= (al_wrap((2 * fx_cnt)) + 8))));
    let st0 = xa_air_l_open_blk_mut(int_b, None, None, st);
    let wr = if bits_opt.is_none() {
        xa_air_l_emit1("sww", "i64", "l.val.bits", vec![vec![sym("var"), subj]], st0)
    } else {
        cons(bits_opt, st0)
    };
    let kr = xa_air_l_emit1("swk", "i64", "l.sar", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 3]], tail(wr));
    if (al_truthy(&(dense_p)) || (fx_cnt < 8)) {
        let margs = xa_air_l_mut_blk_args(tail(kr));
        let sw_arms = xa_air_l_case_fx_mk_arms(fx_items, ab_map, margs, None);
        let sw_term = xa_air_mk_term(
            "switch",
            cons(vec![sym("var"), head(kr)], xa_append_fast(sw_arms, vec![vec![sym("blk-ref"), def_b, margs]])),
            None,
            None
        );
        xa_air_l_close_blk(sw_term, tail(kr))
    } else {
        let sorted = xa_air_l_case_fx_sort_loop(xa_air_l_case_fx_runs(fx_items, None));
        let arr = xa_air_list_to_vec(sorted);
        xa_air_l_case_fx_emit_bst(vec![vec![int_b, 0, fx_cnt, true]], arr, head(kr), ab_map, def_b, tail(kr))
    }
}

/// Emit one condition check (`h.null?`, `h.eq`, or `h.equal`) for a fallback-chain `case` key item.
pub fn xa_air_l_case_emit_rem_test(it: Val, subj: Val, st: Val) -> Val {
    let kd = nth(0, it);
    let k = nth(1, it);
    if al_eq(kd, None) {
        xa_air_l_emit1("c", "b1", "h.null?", vec![vec![sym("var"), subj]], st)
    } else if al_eq(kd, true) {
        let r0 = xa_air_l_emit_t(st);
        xa_air_l_emit1("c", "b1", "h.eq", vec![vec![sym("var"), subj], vec![sym("var"), head(r0)]], tail(r0))
    } else if al_eq(kd, sym("sym")) {
        let r0 = xa_air_l_emit_sym(k, st);
        xa_air_l_emit1("c", "b1", "h.eq", vec![vec![sym("var"), subj], vec![sym("var"), head(r0)]], tail(r0))
    } else if al_eq(kd, sym("fix")) {
        let r0 = xa_air_l_emit_int(k, st);
        xa_air_l_emit1("c", "b1", "h.eq", vec![vec![sym("var"), subj], vec![sym("var"), head(r0)]], tail(r0))
    } else {
        let r0 = xa_air_l_quote_eval(k, st);
        xa_air_l_emit1("c", "b1", "h.equal", vec![vec![sym("var"), subj], vec![sym("var"), head(r0)]], tail(r0))
    }
}

/// Emit the remaining linear chain over keys not handled by symbol PHF or fixnum dispatch, falling through to `def-b`.
pub fn xa_air_l_case_emit_rem_chain(items: Val, subj: Val, ab_map: Val, def_b: Val, st: Val) -> Val {
    let it = head(items);
    let rem = tail(items);
    let ab = xa_sb_get_val(nth(2, it), ab_map);
    let cr = xa_air_l_case_emit_rem_test(it, subj, st);
    if rem.is_none() {
        xa_air_l_close_blk(xa_air_l_br_term(head(cr), ab, def_b, tail(cr)), tail(cr))
    } else {
        let br = xa_air_l_fresh_blk("csr_", tail(cr));
        let nb = head(br);
        let __th_1 = br;
        let __th_2 = tail(__th_1);
        let __th_3 = xa_air_l_close_blk(xa_air_l_br_term(head(cr), ab, nb, tail(br)), __th_2);
        let __th_4 = xa_air_l_open_blk_mut(nb, None, None, __th_3);
        xa_air_l_case_emit_rem_chain(rem, subj, ab_map, def_b, __th_4)
    }
}

/// Lower each fast-path `case` arm block sequentially, finishing with the default block once all arms are emitted.
pub fn xa_air_l_step_sw_arm(arm_blks: Val, def_b: Val, def_body: Val, env: Val, in_tail: Val, want_mv: Val, jblk: Val, jcnt: Val, kstk: Val, st: Val) -> Val {
    if arm_blks.is_none() {
        let st1 = xa_air_l_open_blk_mut(def_b, None, None, st);
        if def_body.is_none() {
            let nr = xa_air_l_emit_nil(st1);
            xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, cons(vec![sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), tail(nr))
        } else {
            xa_air_l_eval_seq(def_body, env, in_tail, want_mv, cons(vec![sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], kstk), st1)
        }
    } else {
        let arm = head(arm_blks);
        let ab = head(arm);
        let body = tail(arm);
        let rem = tail(arm_blks);
        let st1 = xa_air_l_open_blk_mut(ab, None, None, st);
        if body.is_none() {
            let nr = xa_air_l_emit_nil(st1);
            xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, cons(vec![sym("switch-after-arm"), rem, def_b, def_body, env, in_tail, want_mv, jblk, jcnt], kstk), tail(nr))
        } else {
            xa_air_l_eval_seq(body, env, in_tail, want_mv, cons(vec![sym("switch-after-arm"), rem, def_b, def_body, env, in_tail, want_mv, jblk, jcnt], kstk), st1)
        }
    }
}

/// Lower a planned fast-path `case`: partition by scrutinee tag into symbol PHF, fixnum switch/BST, and remaining chain.
pub fn xa_air_l_emit_case_plan(subj: Val, plan: Val, env: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    let arms = nth(0, plan);
    let def_body = nth(1, plan);
    let sym_spec = nth(2, plan);
    let fx_spec = nth(3, plan);
    let rem_items = nth(4, plan);
    let has_sym = (!sym_spec.is_none());
    let has_fx = (!fx_spec.is_none());
    let has_rem = (!rem_items.is_none());
    let ar = xa_air_l_case_alloc_arms(arms, HashMap::new(), None, st);
    let ab_map = nth(0, ar);
    let arm_blks = nth(1, ar);
    let brd = xa_air_l_fresh_blk("csd_", nth(2, ar));
    let def_b = head(brd);
    let brj = xa_air_l_fresh_blk("csj_", tail(brd));
    let jblk = head(brj);
    let brn = if al_truthy(&(has_rem)) {
        xa_air_l_fresh_blk("csn_", tail(brj))
    } else {
        cons(def_b, tail(brj))
    };
    let next_b = head(brn);
    let brs = if al_truthy(&(has_sym)) {
        xa_air_l_fresh_blk("cssy_", tail(brn))
    } else {
        cons(None, tail(brn))
    };
    let sym_b = head(brs);
    let bri = if al_truthy(&(has_fx)) {
        xa_air_l_fresh_blk("csi_", tail(brs))
    } else {
        cons(None, tail(brs))
    };
    let int_b = head(bri);
    let st1 = tail(bri);
    let st2 = (if (al_truthy(&(has_sym)) && al_truthy(&(has_fx))) { {
        let brc = xa_air_l_fresh_blk("csci_", st1);
        let chk_b = head(brc);
        let wr = xa_air_l_emit1("csw", "i64", "l.val.bits", vec![vec![sym("var"), subj]], tail(brc));
        let tgr = xa_air_l_emit1("cstg", "i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
        let iss = xa_air_l_emit1("cssm", "b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 3]], tail(tgr));
        let sa = xa_air_l_close_blk(xa_air_l_br_term(head(iss), sym_b, chk_b, tail(iss)), tail(iss));
        let sb = xa_air_l_symcase_emit(sym_b, subj, sym_spec, ab_map, def_b, sa);
        let sc = xa_air_l_open_blk_mut(chk_b, None, None, sb);
        let isf = xa_air_l_emit1("csfx", "b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 0]], sc);
        let sd = xa_air_l_close_blk(xa_air_l_br_term(head(isf), int_b, next_b, tail(isf)), tail(isf));
        xa_air_l_case_fx_emit(int_b, subj, head(wr), fx_spec, ab_map, def_b, sd)
    } } else { (if al_truthy(&(has_sym)) { {
        let iss = xa_air_l_emit1("cssm", "b1", "h.is", vec![vec![sym("imm-kind"), "symbol"], vec![sym("var"), subj]], st1);
        let sa = xa_air_l_close_blk(xa_air_l_br_term(head(iss), sym_b, next_b, tail(iss)), tail(iss));
        xa_air_l_symcase_emit(sym_b, subj, sym_spec, ab_map, def_b, sa)
    } } else { {
        let isf = xa_air_l_emit1("csfx", "b1", "h.is", vec![vec![sym("imm-kind"), "fix"], vec![sym("var"), subj]], st1);
        let sa = xa_air_l_close_blk(xa_air_l_br_term(head(isf), int_b, next_b, tail(isf)), tail(isf));
        xa_air_l_case_fx_emit(int_b, subj, None, fx_spec, ab_map, def_b, sa)
    } }) });
    let st3 = if al_truthy(&(has_rem)) {
        xa_air_l_case_emit_rem_chain(rem_items, subj, ab_map, def_b, xa_air_l_open_blk_mut(next_b, None, None, st2))
    } else {
        st2
    };
    xa_air_l_step_sw_arm(arm_blks, def_b, def_body, env, in_tail, want_mv, jblk, 0, kstk, st3)
}

/// True when leading byte `c0` can begin a special form dispatched by `xa-air-l-eval-call`.
pub fn xa_air_l_special_c0_p(c0: Val) -> Val {
    (
        (c0 == 45) ||
        ((c0 >= 95) && ((c0 <= 119) && (((26174493 >> (al_wrap((c0 - 95)) & 63)) & 1) == 1)))
    )
}

/// Rewrite a closure call with more than 1030 arguments (past the register + 1024-qword call ABI) into
/// `(apply f (list a...))`, spelled with the shadow-proof `__xa_b_` builtin aliases.
pub fn xa_air_l_wide_call_form(fexpr: Val, args: Val) -> Val {
    vec![string_to_symbol("__xa_b_apply"), fexpr, cons(string_to_symbol("__xa_b_list"), args)]
}

/// Lower list expressions, sending special forms and ordinary calls through separate dispatchers.
pub fn xa_air_l_eval_call(expr: Val, env: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    if (!al_truthy(&(xa_air_proper_list_p(expr)))) {
        xa_air_l_cont(vec![sym("err"), "air-lower: improper list in call"], kstk, st)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if (!symbolp(hd)) {
            if (xa_list_len(args) > 1030) {
                xa_air_l_eval(xa_air_l_wide_call_form(hd, args), env, in_tail, want_mv, kstk, st)
            } else {
                xa_air_l_eval_args(cons(hd, args), env, sym("call-clo"), vec![in_tail, want_mv], kstk, st)
            }
        } else {
            let hn = symbol_to_string(hd);
            let argc = xa_list_len(args);
            let fn_sigs = xa_air_l_st_fnsigs(st);
            let c0 = (if (hn.len() > 0) { al_at(hn, 0) } else { 0 });
            if al_truthy(&(xa_air_l_special_c0_p(c0))) {
                xa_air_l_eval_call_literal(expr, hd, hn, argc, c0, args, env, fn_sigs, in_tail, want_mv, kstk, st)
            } else {
                xa_air_l_eval_call_planned(hd, hn, argc, args, env, fn_sigs, in_tail, want_mv, kstk, st)
            }
        }
    }
}

/// Lower literals, lambdas and internal forms before dispatching surface control forms.
pub fn xa_air_l_eval_call_literal(expr: Val, hd: Val, hn: Val, argc: Val, c0: Val, args: Val, env: Val, fn_sigs: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    if (hn == "quote") {
        if (!(argc == 1)) {
            xa_air_l_cont(vec![sym("err"), "air-lower: quote expects 1 arg"], kstk, st)
        } else {
            let qr = xa_air_l_quote_eval(head(args), st);
            xa_air_l_return(vec![sym("ok"), head(qr)], in_tail, want_mv, kstk, tail(qr))
        }
    } else if ((c0 == 95) && (hn == "__xa_vec_lit")) {
        let r = xa_air_l_emit_vec_data_src(expr, xa_air_list_to_vec(args), st);
        xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    } else if ((c0 == 95) && (hn == "__xa_ffi_cb")) {
        xa_air_l_lower_ffi_cb(expr, in_tail, want_mv, kstk, st)
    } else if ((c0 == 95) && (hn == "__xa_uniq")) {
        if (argc < 2) {
            xa_air_l_cont(vec![sym("err"), "air-lower: malformed __xa_uniq"], kstk, st)
        } else if (al_truthy(&(in_tail)) || (!(want_mv == 1)) || (!stringp(head(args)))) {
            xa_air_l_eval(nth(1, args), env, in_tail, want_mv, kstk, st)
        } else {
            xa_air_l_eval(nth(1, args), env, None, 1, cons(vec![sym("uniq-mark"), head(args)], kstk), st)
        }
    } else if (hn == "lambda") {
        if (argc < 2) {
            xa_air_l_cont(vec![sym("err"), "air-lower: lambda requires params and body"], kstk, st)
        } else {
            let lr = xa_air_l_lower_lambda(head(args), tail(args), env, st);
            if al_truthy(&(xa_air_err_p(head(lr)))) {
                xa_air_l_cont(vec![sym("err"), tail(head(lr))], kstk, tail(lr))
            } else {
                xa_air_l_return(vec![sym("ok"), tail(head(lr))], in_tail, want_mv, kstk, tail(lr))
            }
        }
    } else if ((c0 == 95) && (hn == "__xa_while")) {
        if (argc < 1) {
            xa_air_l_cont(vec![sym("err"), "air-lower: __xa_while requires condition"], kstk, st)
        } else {
            let brh = xa_air_l_fresh_blk("wh_", st);
            let hdr_b = head(brh);
            let brb = xa_air_l_fresh_blk("wb_", tail(brh));
            let body_b = head(brb);
            let brx = xa_air_l_fresh_blk("wx_", tail(brb));
            let exit_b = head(brx);
            let st1 = tail(brx);
            let __th_1 = st1;
            let __th_2 = xa_air_l_close_blk(xa_air_l_jump_term(hdr_b, None, st1), __th_1);
            let __th_3 = xa_air_l_open_blk_mut(hdr_b, None, vec!["loop-header"], __th_2);
            xa_air_l_eval_cond(head(args), env, body_b, exit_b, true, true, cons(vec![sym("while-after-cond"), body_b, exit_b, tail(args), env, in_tail, want_mv, hdr_b], kstk), __th_3)
        }
    } else if ((c0 == 95) && (hn == "__xa_setq")) {
        if (!((argc == 2) && symbolp(head(args)))) {
            xa_air_l_cont(vec![sym("err"), "air-lower: __xa_setq requires var and expr"], kstk, st)
        } else {
            let nm = symbol_to_string(head(args));
            let vh = xa_sb_get_val(nm, env);
            if (!(pairp(vh) && al_eq(head(vh), sym("mut")))) {
                xa_air_l_cont(vec![sym("err"), concat("air-lower: __xa_setq on non-mutable or unbound var ", nm)], kstk, st)
            } else {
                xa_air_l_eval(nth(1, args), env, None, 1, cons(vec![sym("setq-val"), nth(1, vh), in_tail, want_mv], kstk), st)
            }
        }
    } else if ((c0 == 95) && (hn == "__xa_raw_f64_struct")) {
        if (argc < 1) {
            xa_air_l_cont(vec![sym("err"), "air-lower: __xa_raw_f64_struct expects tag"], kstk, st)
        } else {
            xa_air_l_eval_args(tail(args), env, sym("raw-f64-struct"), vec![head(args), in_tail, want_mv], kstk, st)
        }
    } else if ((c0 == 95) && (hn == "__xa_raw_i64_struct")) {
        if (argc < 1) {
            xa_air_l_cont(vec![sym("err"), "air-lower: __xa_raw_i64_struct expects tag"], kstk, st)
        } else {
            xa_air_l_eval_args(tail(args), env, sym("raw-i64-struct"), vec![head(args), in_tail, want_mv], kstk, st)
        }
    } else if ((c0 == 95) && (hn == "__xa_raw_f64_ref")) {
        if (!(argc == 2)) {
            xa_air_l_cont(vec![sym("err"), "air-lower: __xa_raw_f64_ref expects 2 args"], kstk, st)
        } else {
            let idx_e = nth(1, args);
            let ci = (if (numberp(idx_e) && (idx_e >= 1) && (idx_e <= 6)) { idx_e } else { None });
            let knf = (if ci.is_none() { None } else { xa_air_l_known_raw_struct_nf(120, head(args), env, st) });
            let eval_list = (if ci.is_none() { args } else { vec![head(args)] });
            xa_air_l_eval_args(eval_list, env, sym("raw-f64-ref"), vec![ci, in_tail, want_mv, (numberp(knf) && (ci <= knf))], kstk, st)
        }
    } else if ((c0 == 95) && (hn == "__xa_raw_i64_ref")) {
        if (!(argc == 2)) {
            xa_air_l_cont(vec![sym("err"), "air-lower: __xa_raw_i64_ref expects 2 args"], kstk, st)
        } else {
            let idx_e = nth(1, args);
            let ci = (if (numberp(idx_e) && (idx_e >= 1) && (idx_e <= 6)) { idx_e } else { None });
            let knf = (if ci.is_none() { None } else { xa_air_l_known_raw_struct_nf(152, head(args), env, st) });
            let eval_list = (if ci.is_none() { args } else { vec![head(args)] });
            xa_air_l_eval_args(eval_list, env, sym("raw-i64-ref"), vec![ci, in_tail, want_mv, (numberp(knf) && (ci <= knf))], kstk, st)
        }
    } else if ((c0 == 95) && (hn == "__xa_lam_ret")) {
        let nr = xa_air_l_emit_nil(st);
        xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
    } else if ((c0 == 95) && (hn == "__xa_plain_vec_p")) {
        if (!(argc == 1)) {
            xa_air_l_cont(vec![sym("err"), "air-lower: __xa_plain_vec_p expects 1 arg"], kstk, st)
        } else {
            xa_air_l_eval(nth(0, args), env, None, 1, cons(vec![sym("plain-vec-p"), in_tail, want_mv], kstk), st)
        }
    } else if ((c0 == 95) && ((hn == "__xa_raw_f64_struct_p") || (hn == "__xa_raw_i64_struct_p"))) {
        let sub = (if (hn == "__xa_raw_f64_struct_p") { 120 } else { 152 });
        if (!(argc == 3)) {
            xa_air_l_cont(vec![sym("err"), concat("air-lower: ", concat(hn, " expects 3 args"))], kstk, st)
        } else {
            let nf = nth(1, args);
            let tag_sym = xa_air_l_unwrap_tag_sym(nth(2, args));
            if ((!numberp(nf)) || f64p(nf) || (nf < 0) || (!(al_truthy(&(xa_air_l_fixnum_fits((nf + 1))))))) {
                xa_air_l_cont(vec![sym("err"), concat("air-lower: ", concat(hn, " expects valid field count"))], kstk, st)
            } else if (!symbolp(tag_sym)) {
                xa_air_l_cont(vec![sym("err"), concat("air-lower: ", concat(hn, " expects quoted symbol tag"))], kstk, st)
            } else {
                xa_air_l_eval(nth(0, args), env, None, 1, cons(vec![sym("raw-struct-p"), sub, nf, tag_sym, in_tail, want_mv], kstk), st)
            }
        }
    } else {
        xa_air_l_eval_call_control(hd, hn, argc, args, env, fn_sigs, in_tail, want_mv, kstk, st)
    }
}

/// Lower lexical bindings, branches, sequencing and multiple-value forms.
pub fn xa_air_l_eval_call_control(hd: Val, hn: Val, argc: Val, args: Val, env: Val, fn_sigs: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    if (hn == "->>") {
        if (argc < 1) {
            xa_air_l_cont(vec![sym("err"), "air-lower: ->> requires at least 1 argument"], kstk, st)
        } else {
            let vr = xa_air_l_validate_thread_steps(tail(args));
            if al_truthy(&(xa_air_err_p(vr))) {
                xa_air_l_cont(vec![sym("err"), tail(vr)], kstk, st)
            } else if tail(args).is_none() {
                xa_air_l_eval(head(args), env, in_tail, want_mv, kstk, st)
            } else {
                xa_air_l_eval(head(args), env, None, 1, cons(vec![sym("thread-step"), tail(args), env, in_tail, want_mv], kstk), st)
            }
        }
    } else if (hn == "progn") {
        xa_air_l_eval_seq(args, env, in_tail, want_mv, kstk, st)
    } else if (hn == "let") {
        if (argc < 1) {
            xa_air_l_cont(vec![sym("err"), "air-lower: let requires bindings"], kstk, st)
        } else if (!al_truthy(&(xa_air_proper_list_p(head(args))))) {
            xa_air_l_cont(vec![sym("err"), "air-lower: let bindings must be proper list"], kstk, st)
        } else {
            let cr = xa_air_l_check_let_binds(head(args), HashMap::new());
            if al_truthy(&(xa_air_err_p(cr))) {
                xa_air_l_cont(vec![sym("err"), tail(cr)], kstk, st)
            } else if head(args).is_none() {
                xa_air_l_eval_seq(tail(args), env, in_tail, want_mv, kstk, st)
            } else {
                let b0 = xa_air_l_let_bind_name(head(head(args)));
                xa_air_l_eval(nth(1, b0), env, None, 1, cons(
                    vec![sym("let-rhs"), head(b0), tail(head(args)), None, tail(args), env, in_tail, want_mv],
                    kstk
                ), st)
            }
        }
    } else if (hn == "let*") {
        if (argc < 1) {
            xa_air_l_cont(vec![sym("err"), "air-lower: let* requires bindings"], kstk, st)
        } else if (!al_truthy(&(xa_air_proper_list_p(head(args))))) {
            xa_air_l_cont(vec![sym("err"), "air-lower: let* bindings must be proper list"], kstk, st)
        } else if head(args).is_none() {
            xa_air_l_eval_seq(tail(args), env, in_tail, want_mv, kstk, st)
        } else {
            let b0 = xa_air_l_let_bind_name(head(head(args)));
            if b0.is_none() {
                xa_air_l_cont(vec![sym("err"), "air-lower: malformed let* binding"], kstk, st)
            } else {
                let k1 = if xa_air_l_st_setqnames(st).is_none() {
                    kstk
                } else {
                    cons(vec![sym("restore-mkeys"), xa_air_l_st_mutkeys(st)], kstk)
                };
                xa_air_l_eval(nth(1, b0), env, None, 1, cons(vec![sym("letstar-rhs"), head(b0), tail(head(args)), tail(args), env, in_tail, want_mv], k1), st)
            }
        }
    } else if (hn == "if") {
        if ((argc < 2) || (argc > 3)) {
            xa_air_l_cont(vec![sym("err"), "air-lower: if expects 2 or 3 arguments"], kstk, st)
        } else {
            let tst = nth(0, args);
            let thn = nth(1, args);
            let els = (if (argc == 3) { nth(2, args) } else { None });
            let brt = xa_air_l_fresh_blk("thn_", st);
            let thn_b = head(brt);
            let bre = xa_air_l_fresh_blk("els_", tail(brt));
            let els_b = head(bre);
            let st1 = tail(bre);
            xa_air_l_eval_cond(tst, env, thn_b, els_b, true, true, cons(vec![sym("if-after-test"), thn_b, els_b, thn, els, env, in_tail, want_mv], kstk), st1)
        }
    } else if (hn == "cond") {
        if args.is_none() {
            let nr = xa_air_l_emit_nil(st);
            xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
        } else {
            let brj = xa_air_l_fresh_blk("cdj_", st);
            let jblk = head(brj);
            let st1 = tail(brj);
            xa_air_l_step_cond_clause(args, env, in_tail, want_mv, jblk, 0, kstk, st1)
        }
    } else if (hn == "case") {
        if (argc < 1) {
            xa_air_l_cont(vec![sym("err"), "air-lower: case expects subject"], kstk, st)
        } else {
            xa_air_l_eval(head(args), env, None, 1, cons(vec![sym("case-subj"), tail(args), env, in_tail, want_mv], kstk), st)
        }
    } else if (hn == "and") {
        if args.is_none() {
            let tr = xa_air_l_emit_t(st);
            xa_air_l_return(vec![sym("ok"), head(tr)], in_tail, want_mv, kstk, tail(tr))
        } else if tail(args).is_none() {
            xa_air_l_eval(head(args), env, in_tail, want_mv, kstk, st)
        } else {
            let brj = xa_air_l_fresh_blk("anj_", st);
            let jblk = head(brj);
            let st1 = tail(brj);
            xa_air_l_eval(head(args), env, None, 1, cons(vec![sym("and-next"), tail(args), env, in_tail, want_mv, jblk, 0], kstk), st1)
        }
    } else if (hn == "or") {
        if args.is_none() {
            let nr = xa_air_l_emit_nil(st);
            xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
        } else if tail(args).is_none() {
            xa_air_l_eval(head(args), env, in_tail, want_mv, kstk, st)
        } else {
            let brj = xa_air_l_fresh_blk("orj_", st);
            let jblk = head(brj);
            let st1 = tail(brj);
            xa_air_l_eval(head(args), env, None, 1, cons(vec![sym("or-next"), tail(args), env, in_tail, want_mv, jblk, 0], kstk), st1)
        }
    } else if (hn == "values") {
        if (argc > 8) {
            xa_air_l_cont(vec![sym("err"), "values: more than 8 return values not supported"], kstk, st)
        } else {
            xa_air_l_eval_args(args, env, sym("values"), vec![in_tail, want_mv], kstk, st)
        }
    } else if ((hn == "mv-let") || (hn == "bind")) {
        if ((argc < 2) || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
            xa_air_l_cont(vec![sym("err"), "air-lower: mv-let requires var list and producer"], kstk, st)
        } else {
            let vars = head(args);
            let vr = xa_air_l_check_mv_vars(vars, HashMap::new());
            if al_truthy(&(xa_air_err_p(vr))) {
                xa_air_l_cont(vec![sym("err"), tail(vr)], kstk, st)
            } else {
                let nv = xa_list_len(vars);
                let prod = nth(1, args);
                let body = tail(tail(args));
                xa_air_l_eval(prod, env, None, (if (nv > 8) { 8 } else { (if (nv > 0) { nv } else { 1 }) }), cons(vec![sym("mvlet-prod"), vars, nv, body, env, in_tail, want_mv], kstk), st)
            }
        }
    } else {
        xa_air_l_eval_call_region(hd, hn, argc, args, env, fn_sigs, in_tail, want_mv, kstk, st)
    }
}

/// Lower regions and nonlocal returns, preserving ordinary call precedence when no special form matches.
pub fn xa_air_l_eval_call_region(hd: Val, hn: Val, argc: Val, args: Val, env: Val, fn_sigs: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    if (hn == "with-arena") {
        if args.is_none() {
            let nr = xa_air_l_emit_nil(st);
            xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
        } else {
            let old_ad = xa_air_l_st_adepth(st);
            let st1 = xa_air_l_emit_0("h.arena.enter", None, st);
            let st2 = xa_air_l_st_set_adepth(st1, al_wrap((old_ad + 1)));
            let bmv = if al_truthy(&(in_tail)) {
                xa_air_l_retcnt_capacity(xa_air_l_st_retcnt(st2))
            } else {
                want_mv
            };
            xa_air_l_eval_seq(args, env, None, bmv, cons(vec![sym("arena-end"), old_ad, in_tail, want_mv], kstk), st2)
        }
    } else if (hn == "catch-return") {
        if args.is_none() {
            let nr = xa_air_l_emit_nil(st);
            xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, kstk, tail(nr))
        } else {
            let bmv = (if al_truthy(&(in_tail)) { xa_air_l_retcnt_capacity(xa_air_l_st_retcnt(st)) } else { want_mv });
            if (bmv > 8) {
                xa_air_l_cont(vec![sym("err"), "air-lower: catch-return exceeds max 8 values"], kstk, st)
            } else {
                let brh = xa_air_l_fresh_blk("ch_", st);
                let hblk = head(brh);
                let brj = xa_air_l_fresh_blk("cj_", tail(brh));
                let jblk = head(brj);
                let st1 = tail(brj);
                let old_cs = xa_air_l_st_cstack(st1);
                let cur_ad = xa_air_l_st_adepth(st1);
                let catch_mkeys = xa_air_l_st_mutkeys(st1);
                let pre_mvals = xa_air_l_st_mutvals(st1);
                let st2 = xa_air_l_emit_0("h.catch.enter", vec![vec![sym("blk-ref"), hblk, None]], st1);
                let handler = (if (bmv > 1) { hblk } else { None });
                let st3 = xa_air_l_st_set_cstack(st2, cons(vec![jblk, cur_ad, bmv, catch_mkeys, handler], old_cs));
                xa_air_l_eval_seq(args, env, None, bmv, cons(
                    vec![sym("catch-end"), hblk, jblk, bmv, old_cs, in_tail, want_mv, catch_mkeys, pre_mvals],
                    kstk
                ), st3)
            }
        }
    } else if (hn == "return-val") {
        let cs = xa_air_l_st_cstack(st);
        if (argc > 1) {
            xa_air_l_cont(vec![sym("err"), "air-lower: return-val expects at most 1 arg"], kstk, st)
        } else if args.is_none() {
            let nr = xa_air_l_emit_nil(st);
            xa_air_l_cont(vec![sym("ok"), head(nr)], cons(vec![sym("ret-val-done")], kstk), tail(nr))
        } else if (!cs.is_none()) {
            let cmv = nth(2, head(cs));
            xa_air_l_eval(head(args), env, None, cmv, cons(vec![sym("ret-val-done")], kstk), st)
        } else {
            let rmv = xa_air_l_retcnt_capacity(xa_air_l_infer_expr_retcnt(head(args), env, cons(fn_sigs, true)));
            if (rmv > 8) {
                xa_air_l_cont(vec![sym("err"), "air-lower: return-val exceeds max 8 return values"], kstk, st)
            } else {
                xa_air_l_eval(head(args), env, None, rmv, cons(vec![sym("ret-val-done")], kstk), st)
            }
        }
    } else {
        xa_air_l_eval_call_planned(hd, hn, argc, args, env, fn_sigs, in_tail, want_mv, kstk, st)
    }
}

/// Plan and lower a non-special-form symbol-headed call (direct function, builtin, FBIP, or closure).
pub fn xa_air_l_eval_call_planned(hd: Val, hn: Val, argc: Val, args: Val, env: Val, fn_sigs: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    if ((argc > 1030) && (!al_truthy(&(xa_bi_alias_p(hn)))) && al_truthy(&(xa_sb_has_p(hn, env)))) {
        xa_air_l_eval(xa_air_l_wide_call_form(hd, args), env, in_tail, want_mv, kstk, st)
    } else if ((argc > 1031) &&
        ((hn == "__xa_b_funcall") ||
            ((hn == "funcall") && (xa_sb_has_p(hn, env)).is_none() && (xa_sb_has_p(hn, fn_sigs)).is_none()))) {
        xa_air_l_eval(xa_air_l_wide_call_form(head(args), tail(args)), env, in_tail, want_mv, kstk, st)
    } else {
        let pr = xa_air_l_plan_call_opts(hn, argc, args, env, fn_sigs, in_tail, want_mv, xa_air_l_pure_clo_ok_p(st));
        if al_truthy(&(xa_air_err_p(pr))) {
            xa_air_l_cont(vec![sym("err"), tail(pr)], kstk, st)
        } else {
            let plan = tail(pr);
            let tag = nth(0, plan);
            let data = nth(1, plan);
            if al_eq(tag, sym("call-clo-sym")) {
                xa_air_l_eval_args(cons(hd, args), env, sym("call-clo"), data, kstk, st)
            } else if (al_eq(tag, sym("prim-call-rt")) &&
                (nth(0, data) == "rt_b_funcall") &&
                pairp(args) &&
                symbolp(head(args)) &&
                (!head(args).is_none()) &&
                (!(al_eq(head(args), true))) &&
                al_truthy(&({
                    let fnm = symbol_to_string(head(args));
                    let sig = if (al_truthy(&(xa_bi_alias_p(fnm))) || al_truthy(&(xa_sb_has_p(fnm, env)))) {
                        None
                    } else {
                        xa_sb_get_val(fnm, fn_sigs)
                    };
                    ((!sig.is_none()) && (xa_list_len(tail(args)) == nth(0, sig)))
                }))) {
                let fnm = symbol_to_string(head(args));
                let sig = xa_sb_get_val(fnm, fn_sigs);
                xa_air_l_eval_args(tail(args), env, sym("call-fn"), vec![fnm, nth(1, sig), nth(2, sig), in_tail, want_mv, nth(3, sig), nth(4, sig)], kstk, st)
            } else if (al_eq(tag, sym("prim-call-rt")) &&
                (nth(0, data) == "rt_b_apply") &&
                al_truthy(&(in_tail)) &&
                al_truthy(&(xa_air_l_apply_spread_p(args, env, fn_sigs)))) {
                xa_air_l_eval(cons(string_to_symbol("__xa_b_funcall"), xa_air_l_apply_spread_args(args, None)), env, in_tail, want_mv, kstk, st)
            } else if (al_eq(tag, sym("prim-call-rt")) &&
                (hn == "apply") &&
                al_truthy(&(in_tail)) &&
                pairp(args) &&
                pairp(tail(args)) &&
                al_truthy(&(xa_air_proper_list_p(args))) &&
                (xa_list_len(args) <= 7) &&
                (xa_air_l_st_adepth(st) == 0) &&
                xa_air_l_st_cstack(st).is_none() &&
                (al_truthy(&(xa_air_l_pure_clo_ok_p(st))) ||
                    (!(nth(1, data)).is_none()) ||
                    al_truthy(&(xa_air_l_direct_callee_sym_p(head(args), env, fn_sigs)))) &&
                al_truthy(&({
                    let tg = xa_air_l_tail_retguard_kind(st);
                    (tg.is_none() || stringp(tg))
                }))) {
                xa_air_l_eval(xa_air_l_apply_dispatch(args, env, fn_sigs), env, in_tail, want_mv, kstk, st)
            } else if (al_eq(tag, sym("prim-call-rt")) &&
                (nth(0, data) == "rt_b_f64") &&
                (argc == 1) &&
                al_truthy(&({
                    let a0 = head(args);
                    (if f64p(a0) { true } else { (if numberp(a0) { xa_air_l_fixnum_fits(a0) } else { None }) })
                }))) {
                let a0 = head(args);
                let r = xa_air_l_emit_f64((if f64p(a0) { a0 } else { f64(a0) }), st);
                xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
            } else if (al_eq(tag, sym("prim-h")) &&
                ((nth(0, data) == "h.fx.shl") || (nth(0, data) == "h.fx.shr")) &&
                (argc == 2) &&
                numberp(nth(1, args)) &&
                (!(f64p(nth(1, args)))) &&
                (!(nth(1, args) == al_mod(nth(1, args), 64)))) {
                xa_air_l_eval_args(vec![head(args), al_mod(nth(1, args), 64)], env, tag, data, kstk, st)
            } else if (al_eq(tag, sym("prim-call-rt")) &&
                (nth(0, data) == "rt_b_reverse") &&
                (argc == 1) &&
                al_truthy(&(xa_air_l_fbip_var_p(0, head(args), env, st)))) {
                xa_air_l_eval_args(args, env, sym("prim-call-rt"), vec!["rt_fbip_reverse", None, in_tail, want_mv], kstk, st)
            } else if (al_eq(tag, sym("prim-h")) &&
                (nth(0, data) == "h.map.put") &&
                (argc == 3) &&
                al_truthy(&(xa_air_l_fbip_var_p(1, head(args), env, st)))) {
                xa_air_l_eval_args(args, env, sym("prim-call-rt"), vec!["rt_fbip_map_put", None, in_tail, want_mv], kstk, st)
            } else if ((argc == 1) &&
                ((al_eq(tag, sym("prim-h")) && (nth(0, data) == "h.vec.len")) ||
                    (al_eq(tag, sym("prim-call-rt")) && (nth(0, data) == "rt_b_len"))) &&
                numberp(xa_air_l_known_raw_struct_nf(104, head(args), env, st))) {
                let r = xa_air_l_emit_int(xa_air_l_known_raw_struct_nf(104, head(args), env, st), st);
                xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
            } else if ((argc == 2) &&
                ((al_eq(tag, sym("prim-h")) && (nth(0, data) == "h.vec.ref")) ||
                    (al_eq(tag, sym("prim-call-rt")) && (nth(0, data) == "rt_b_at"))) &&
                numberp(nth(1, args)) &&
                (!(f64p(nth(1, args)))) &&
                al_truthy(&({
                    let kn = xa_air_l_known_raw_struct_nf(104, head(args), env, st);
                    let idx = nth(1, args);
                    let is_at = al_eq(tag, sym("prim-call-rt"));
                    if numberp(kn) {
                        if ((idx >= 0) && (idx < kn)) {
                            true
                        } else {
                            (if al_truthy(&(is_at)) { ((idx < 0) && ((kn + idx) >= 0)) } else { None })
                        }
                    } else {
                        None
                    }
                }))) {
                let kn = xa_air_l_known_raw_struct_nf(104, head(args), env, st);
                let idx = nth(1, args);
                let slot = (if (idx < 0) { al_wrap((kn + idx)) } else { idx });
                let vn = xa_sb_get_val(symbol_to_string(head(args)), env);
                let r = xa_air_l_emit1("tv", "val", "l.load", vec![
                    vec![sym("imm-type"), "val"],
                    vec![sym("var"), vn],
                    vec![sym("imm-i"), al_wrap((11 + al_wrap((8 * slot))))]
                ], st);
                xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
            } else if ((al_eq(tag, sym("prim-h")) || al_eq(tag, sym("prim-call-rt"))) &&
                ((argc == 3) || al_truthy(&(string_eq_at(xa_bi_name(hn), 0, "strbuf-")))) &&
                (!(xa_air_l_fbip_upd_lbl(hn, args, env, st)).is_none())) {
                xa_air_l_eval_args(args, env, sym("prim-call-rt"), vec![
                    xa_air_l_fbip_upd_lbl(hn, args, env, st),
                    (if al_eq(tag, sym("prim-call-rt")) { nth(1, data) } else { None }),
                    in_tail,
                    want_mv
                ], kstk, st)
            } else if (al_eq(tag, sym("prim-call-rt")) &&
                (nth(0, data) == "rt_b_send") &&
                (argc == 2) &&
                (!(xa_air_l_send_move_kind(nth(1, args), env, st)).is_none())) {
                xa_air_l_eval_args(args, env, sym("prim-call-rt"), vec![
                    "rt_b_send",
                    nth(1, data),
                    in_tail,
                    want_mv,
                    vec![vec!["send-move", xa_air_l_send_move_kind(nth(1, args), env, st)]]
                ], kstk, st)
            } else {
                xa_air_l_eval_args(args, env, tag, data, kstk, st)
            }
        }
    }
}

/// Packed vector kind ("i64-vec" or "f64-vec") of a uniquely owned `send` message, else nil. Only stock-inert
/// metadata: the `send-move` attr it yields is read solely by the opt-in ACR pass (`rt_acr_send_move`).
pub fn xa_air_l_send_move_kind(e: Val, env: Val, st: Val) -> Val {
    let ub = xa_air_l_uniq_expr_base(e, env, st);
    if ((ub == "i64-vec") || (ub == "f64-vec")) {
        ub
    } else {
        None
    }
}

/// Test whether symbol expression `arg-expr` resolves in `env` to an unshadowed FBIP linear-ownership parameter
/// in slot `kind-idx` (0=rlin, 1=mlin) of the current function's FBIP table.
pub fn xa_air_l_fbip_var_p(kind_idx: Val, arg_expr: Val, env: Val, st: Val) -> Val {
    let fb = xa_air_l_st_fbip(st);
    if (fb.is_none() || (!symbolp(arg_expr))) {
        None
    } else {
        let fm = nth(kind_idx, fb);
        if fm.is_none() {
            None
        } else {
            let vh = xa_sb_get_val(symbol_to_string(arg_expr), env);
            (if stringp(vh) { xa_sb_has_p(vh, fm) } else { None })
        }
    }
}

/// Element `i` of a list, or nil past its end.
pub fn xa_air_l_nth_or_nil(xs: Val, i: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if (i <= 0) {
        head(xs)
    } else {
        xa_air_l_nth_or_nil(tail(xs), al_wrap((i - 1)))
    }
}

/// The function's FBIP slot `(rlin-map mlin-map known-struct-map uniq-map uniq-pending)` with element `i` replaced.
pub fn xa_air_l_st_set_fbip_at(st: Val, i: Val, v: Val) -> Val {
    let fb = xa_air_l_st_fbip(st);
    xa_air_l_st_set_fbip(st, vec![
        (if (i == 0) { v } else { xa_air_l_nth_or_nil(fb, 0) }),
        (if (i == 1) { v } else { xa_air_l_nth_or_nil(fb, 1) }),
        (if (i == 2) { v } else { xa_air_l_nth_or_nil(fb, 2) }),
        (if (i == 3) { v } else { xa_air_l_nth_or_nil(fb, 3) }),
        (if (i == 4) { v } else { xa_air_l_nth_or_nil(fb, 4) })
    ])
}

/// Key of a uniquely owned binding: the variable name and the SSA value it is bound to (so an alias under another
/// name, or a rebinding, never inherits the ownership).
pub fn xa_air_l_uniq_key(nm: Val, v: Val) -> Val {
    concat(nm, concat(" ", v))
}

/// Record that the `__xa_uniq` (`!T` let initializer) result `v` owns a container of `base` at the current arena
/// depth; the binding that receives it (`xa-air-l-uniq-bind`) claims the ownership.
pub fn xa_air_l_uniq_pend(st: Val, v: Val, base: Val) -> Val {
    let pm = xa_air_l_nth_or_nil(xa_air_l_st_fbip(st), 4);
    xa_air_l_st_set_fbip_at(st, 4, xa_sb_put(v, cons(base, xa_air_l_st_adepth(st)), (if pm.is_none() { HashMap::new() } else { pm })))
}

/// Track unique ownership through a lexical binding of `nm` to `v`, mirroring the `__u:` entries: binding a
/// pending `__xa_uniq` result makes `nm` its owner; any other binding of `nm` to `v` drops a stale ownership.
pub fn xa_air_l_uniq_bind(st: Val, nm: Val, v: Val) -> Val {
    let fb = xa_air_l_st_fbip(st);
    let um = xa_air_l_nth_or_nil(fb, 3);
    let pm = xa_air_l_nth_or_nil(fb, 4);
    if (!stringp(v)) {
        st
    } else if ((!pm.is_none()) && al_truthy(&(xa_sb_has_p(v, pm)))) {
        xa_air_l_st_set_fbip_at(xa_air_l_st_set_fbip_at(st, 4, map_del(pm, v)), 3, xa_sb_put(
            xa_air_l_uniq_key(nm, v),
            xa_sb_get_val(v, pm),
            (if um.is_none() { HashMap::new() } else { um })
        ))
    } else if ((!um.is_none()) && al_truthy(&(xa_sb_has_p(xa_air_l_uniq_key(nm, v), um)))) {
        xa_air_l_st_set_fbip_at(st, 3, map_del(um, xa_air_l_uniq_key(nm, v)))
    } else {
        st
    }
}

/// Container kind owned by the immutable variable `e` names in `env`, when it was created at the current arena depth.
pub fn xa_air_l_uniq_sym_base(e: Val, env: Val, st: Val) -> Val {
    let um = xa_air_l_nth_or_nil(xa_air_l_st_fbip(st), 3);
    if (um.is_none() || (!symbolp(e)) || e.is_none() || al_eq(e, true)) {
        None
    } else {
        let nm = symbol_to_string(e);
        let vh = xa_sb_get_val(nm, env);
        let ent = (if stringp(vh) { xa_sb_get_val(xa_air_l_uniq_key(nm, vh), um) } else { None });
        if (pairp(ent) && (tail(ent) == xa_air_l_st_adepth(st))) {
            head(ent)
        } else {
            None
        }
    }
}

/// Builtins always allocating a fresh container, mapped to its kind, else nil.
pub fn xa_air_l_uniq_fresh_base(bn: Val, argc: Val) -> Val {
    if ((argc == 1) && (bn == "strbuf-new")) {
        "strbuf"
    } else if (bn == "vec") {
        "vec"
    } else if (((bn == "make-map") || (bn == "map")) && (argc == 0)) {
        "map"
    } else if (((argc == 2) && ((bn == "i64-vec-make") || (bn == "ffi-read-i64-vec"))) ||
        ((argc == 1) && (bn == "i64-vec-from-list"))) {
        "i64-vec"
    } else if (((argc == 1) && (bn == "f64-vec-from-list")) ||
        ((argc == 2) &&
            ((bn == "f64-vec-add") ||
                (bn == "f64-vec-mul") ||
                (bn == "f64-vec-scale") ||
                (bn == "ffi-read-f64-vec")))) {
        "f64-vec"
    } else if (((argc == 1) && (bn == "f32-vec-from-list")) ||
        ((argc == 2) && ((bn == "f32-vec-make") || (bn == "f32-vec-add") || (bn == "f32-vec-scale")))) {
        "f32-vec"
    } else if (((argc == 1) && (bn == "i32-vec-from-list")) ||
        ((argc == 2) && ((bn == "i32-vec-make") || (bn == "i32-vec-add")))) {
        "i32-vec"
    } else if (((argc == 1) && (bn == "u8-vec-from-list")) ||
        ((argc == 2) &&
            ((bn == "u8-vec-make") || (bn == "ffi-read-bytes") || (bn == "sys-fd-read-bytes")))) {
        "u8-vec"
    } else {
        None
    }
}

/// Argument index of the container an ownership-preserving update builtin returns, else -1.
pub fn xa_air_l_uniq_upd_idx(bn: Val, argc: Val) -> Val {
    if (al_truthy(&(xa_strbuf_update_p(bn, argc))) || ((argc == 1) && (bn == "strbuf-clear!"))) {
        0
    } else if ((argc == 3) && (bn == "f64-vec-axpy")) {
        2
    } else if ((argc == 3) &&
        ((bn == "put") ||
            (bn == "vec-set") ||
            (bn == "i64-vec-set") ||
            (bn == "f64-vec-set") ||
            (bn == "f32-vec-set") ||
            (bn == "i32-vec-set") ||
            (bn == "u8-vec-set") ||
            (bn == "u8-vec-copy-str") ||
            (bn == "map-put") ||
            (bn == "ffi-read-f64-vec-into!"))) {
        0
    } else {
        -1
    }
}

/// Container kind of a uniquely owned value an expression yields: an owning variable,
/// a `__xa_uniq` initializer, a fresh-container builtin, or an update chain on one; else nil.
pub fn xa_air_l_uniq_expr_base(e: Val, env: Val, st: Val) -> Val {
    if symbolp(e) {
        xa_air_l_uniq_sym_base(e, env, st)
    } else if (!(pairp(e) && symbolp(head(e)) && al_truthy(&(xa_air_proper_list_p(e))))) {
        None
    } else {
        let hn = symbol_to_string(head(e));
        let args = tail(e);
        let argc = xa_list_len(args);
        if (hn == "__xa_uniq") {
            if pairp(tail(args)) {
                xa_air_l_uniq_expr_base(nth(1, args), env, st)
            } else {
                None
            }
        } else if ((!al_truthy(&(xa_bi_alias_p(hn)))) &&
            (al_truthy(&(xa_sb_has_p(hn, env))) || al_truthy(&(xa_sb_has_p(hn, xa_air_l_st_fnsigs(st)))))) {
            None
        } else {
            let bn = xa_bi_name(hn);
            let fp = xa_air_l_uniq_fresh_base(bn, argc);
            let ui = (if fp.is_none() { xa_air_l_uniq_upd_idx(bn, argc) } else { -1 });
            if (!fp.is_none()) {
                fp
            } else if (ui >= 0) {
                xa_air_l_uniq_expr_base(nth(ui, args), env, st)
            } else {
                None
            }
        }
    }
}

/// In-place `rt_fbip_*` routine for an update on a uniquely owned container, else nil.
pub fn xa_air_l_fbip_upd_lbl(hn: Val, args: Val, env: Val, st: Val) -> Val {
    let bn = xa_bi_name(hn);
    if (al_truthy(&(string_eq_at(bn, 0, "strbuf-"))) &&
        (al_truthy(&(xa_strbuf_update_p(bn, xa_list_len(args)))) ||
            ((bn == "strbuf-clear!") && (xa_list_len(args) == 1)))) {
        if (xa_air_l_uniq_expr_base(head(args), env, st) == "strbuf") {
            concat("rt_fbip", (&(nth(1, xa_builtin_info(bn)))[4..(nth(1, xa_builtin_info(bn))).len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            None
        }
    } else if (bn == "put") {
        let ub = xa_air_l_uniq_expr_base(head(args), env, st);
        if (ub == "map") {
            "rt_fbip_map_put"
        } else if (ub == "i64-vec") {
            "rt_fbip_i64_vec_set"
        } else if (ub == "f64-vec") {
            "rt_fbip_f64_vec_set"
        } else if (ub == "f32-vec") {
            "rt_fbip_f32_vec_set"
        } else if (ub == "i32-vec") {
            "rt_fbip_i32_vec_set"
        } else if (ub == "u8-vec") {
            "rt_fbip_u8_vec_set"
        } else if (ub == "vec") {
            "rt_fbip_vec_set"
        } else {
            None
        }
    } else if (bn == "f64-vec-axpy") {
        if (xa_air_l_uniq_expr_base(nth(2, args), env, st)).is_none() {
            None
        } else {
            "rt_fbip_f64_vec_axpy"
        }
    } else if (bn == "u8-vec-copy-str") {
        if (xa_air_l_uniq_expr_base(head(args), env, st) == "u8-vec") {
            "rt_fbip_u8_vec_copy_str"
        } else {
            None
        }
    } else if (bn == "ffi-read-f64-vec-into!") {
        if (xa_air_l_uniq_expr_base(head(args), env, st) == "f64-vec") {
            "rt_fbip_ffi_read_f64_vec_into"
        } else {
            None
        }
    } else if (!((bn == "vec-set") ||
        (bn == "i64-vec-set") ||
        (bn == "f64-vec-set") ||
        (bn == "f32-vec-set") ||
        (bn == "i32-vec-set") ||
        (bn == "u8-vec-set") ||
        (bn == "map-put"))) {
        None
    } else if (xa_air_l_uniq_expr_base(head(args), env, st)).is_none() {
        None
    } else if (bn == "vec-set") {
        "rt_fbip_vec_set"
    } else if (bn == "map-put") {
        "rt_fbip_map_put"
    } else {
        concat("rt_fbip_", concat((&bn[0..al_wrap((bn.len() - 8))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "_vec_set"))
    }
}

/// Map a list of certified FBIP parameter names through the function's entry environment into SSA-name lookup maps.
pub fn xa_air_l_fbip_bind_map(pnames: Val, env: Val, acc: Val) -> Val {
    if pnames.is_none() {
        acc
    } else {
        let vh = xa_sb_get_val(head(pnames), env);
        xa_air_l_fbip_bind_map(tail(pnames), env, (if stringp(vh) { xa_sb_put(vh, true, acc) } else { acc }))
    }
}

/// Collect certified FBIP linear-ownership parameter names `(rlin-names mlin-names)` for `fname` from `-O2` `lintbl`.
pub fn xa_air_l_cmod_fbip_pnames_loop(fname: Val, pnames: Val, cmod: Val, r_acc: Val, m_acc: Val) -> Val {
    if pnames.is_none() {
        if (r_acc.is_none() && m_acc.is_none()) {
            None
        } else {
            vec![r_acc, m_acc]
        }
    } else {
        let pn = head(pnames);
        xa_air_l_cmod_fbip_pnames_loop(fname, tail(pnames), cmod, (if al_truthy(&(xa_o2_param_rlin_p(fname, pn, cmod))) { cons(pn, r_acc) } else { r_acc }), (if al_truthy(&(xa_o2_param_mlin_p(fname, pn, cmod))) { cons(pn, m_acc) } else { m_acc }))
    }
}

/// Desugar of a tail (apply f p1..pk L) with runtime list L. f/p/L are evaluated once, in order.
/// Synthesize a numbered temporary symbol (`pfx + i`) used in tail `apply` desugaring.
pub fn xa_air_l_ap_sym(pfx: Val, i: Val) -> Val {
    string_to_symbol(concat(pfx, number_to_string(i)))
}

/// Generate a list of `n` numbered temporary parameter symbols for tail `apply` prefix arguments.
pub fn xa_air_l_ap_names(pfx: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_air_l_ap_names(pfx, al_wrap((i + 1)), n, cons(xa_air_l_ap_sym(pfx, i), acc))
    }
}

/// Pair temporary symbols with prefix argument expressions into `let*` binding forms.
pub fn xa_air_l_ap_binds(names: Val, exprs: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        xa_air_l_ap_binds(tail(names), tail(exprs), cons(vec![head(names), head(exprs)], acc))
    }
}

/// (cdr^i lv)
/// Build nested `__xa_b_cdr` calls indexing the i-th tail of a runtime `apply` argument list.
pub fn xa_air_l_ap_tail_expr(lv: Val, i: Val) -> Val {
    if (i == 0) {
        lv
    } else {
        xa_air_l_ap_tail_expr(vec![string_to_symbol("__xa_b_cdr"), lv], al_wrap((i - 1)))
    }
}

/// Build `(__xa_b_car (cdr^i lv))` extraction forms for elements `0..n-1` of a runtime `apply` list.
pub fn xa_air_l_ap_elems(lv: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_air_l_ap_elems(lv, al_wrap((i + 1)), n, cons(vec![string_to_symbol("__xa_b_car"), xa_air_l_ap_tail_expr(lv, i)], acc))
    }
}

/// Build `(__xa_b_pairp (cdr^i lv))` guards verifying a runtime `apply` list has at least `n` cons cells.
pub fn xa_air_l_ap_pairs(lv: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_air_l_ap_pairs(lv, al_wrap((i + 1)), n, cons(vec![string_to_symbol("__xa_b_pairp"), xa_air_l_ap_tail_expr(lv, i)], acc))
    }
}

/// Construct one `cond` branch matching an exact `n`-element runtime list and tail-calling via `__xa_b_funcall`.
pub fn xa_air_l_ap_clause(fv: Val, pnames: Val, lv: Val, n: Val) -> Val {
    vec![
        cons(
            string_to_symbol("and"),
            append(
                xa_air_l_ap_pairs(lv, 0, n, None),
                vec![vec![string_to_symbol("__xa_b_null"), xa_air_l_ap_tail_expr(lv, n)]]
            )
        ),
        cons(
            string_to_symbol("__xa_b_funcall"),
            cons(fv, append(pnames, xa_air_l_ap_elems(lv, 0, n, None)))
        )
    ]
}

/// Generate `cond` dispatch clauses for runtime `apply` list lengths from `n` up to `max`.
pub fn xa_air_l_ap_clauses(fv: Val, pnames: Val, lv: Val, n: Val, max_2: Val, acc: Val) -> Val {
    if (n > max_2) {
        reverse(acc)
    } else {
        xa_air_l_ap_clauses(fv, pnames, lv, al_wrap((n + 1)), max_2, cons(xa_air_l_ap_clause(fv, pnames, lv, n), acc))
    }
}

/// Desugar a tail `(apply f p1..pk L)` into a `let*` + `cond` dispatching list lengths up to 6 total args
/// to guaranteed tail `__xa_b_funcall` calls.
pub fn xa_air_l_apply_dispatch(args: Val, env: Val, fn_sigs: Val) -> Val {
    let f = head(args);
    let k = al_wrap((xa_list_len(args) - 2));
    let ps = tail(reverse(tail(reverse(args))));
    let lexpr = head(reverse(args));
    let direct = xa_air_l_direct_callee_sym_p(f, env, fn_sigs);
    let fsym = string_to_symbol("__xa_ap_f");
    let fv = (if al_truthy(&(direct)) { f } else { fsym });
    let pnames = xa_air_l_ap_names("__xa_ap_a", 0, k, None);
    let lv = string_to_symbol("__xa_ap_l");
    let binds = append(
        (if al_truthy(&(direct)) { None } else { vec![vec![fsym, f]] }),
        append(xa_air_l_ap_binds(pnames, ps, None), vec![vec![lv, lexpr]])
    );
    let clauses = xa_air_l_ap_clauses(fv, pnames, lv, 0, al_wrap((6 - k)), None);
    let fallback = vec![1, cons(string_to_symbol("__xa_b_apply"), cons(fv, append(pnames, vec![lv])))];
    vec![
        string_to_symbol("let*"),
        binds,
        cons(string_to_symbol("cond"), append(clauses, vec![fallback]))
    ]
}

/// (apply f p... (list e...)) whose last argument is a literal (list ...) call of the builtin list
pub fn xa_air_l_apply_spread_p(args: Val, env: Val, fn_sigs: Val) -> Val {
    if pairp(args) {
        if pairp(tail(args)) {
            if al_truthy(&(xa_air_proper_list_p(args))) {
                {
                    let l = head(reverse(args));
                    if pairp(l) {
                        if al_truthy(&(xa_air_proper_list_p(l))) {
                            (
                                symbolp(head(l)) &&
                                (
                                    (symbol_to_string(head(l)) == "list") &&
                                    (
                                        (xa_sb_has_p("list", env)).is_none() &&
                                        (
                                            (xa_sb_has_p("list", fn_sigs)).is_none() &&
                                            (al_wrap((xa_list_len(args) + xa_list_len(tail(l)))) <= 1031)
                                        )
                                    )
                                )
                            )
                        } else {
                            None
                        }
                    } else {
                        None
                    }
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

/// Splice the trailing literal `(list ...)` elements directly into the preceding `apply` argument list.
pub fn xa_air_l_apply_spread_args(args: Val, acc: Val) -> Val {
    if tail(args).is_none() {
        append(reverse(acc), tail(head(args)))
    } else {
        xa_air_l_apply_spread_args(tail(args), cons(head(args), acc))
    }
}

/// Populate a `name -> retcnt` map by iterating over all keys of the module function signature table.
pub fn xa_air_l_fnsigs_retmap_keys(ks: Val, fn_sigs: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        let k = head(ks);
        let sig = xa_sb_get_val(k, fn_sigs);
        xa_air_l_fnsigs_retmap_keys(tail(ks), fn_sigs, xa_sb_put(k, nth(1, sig), m))
    }
}

/// Project the module `fn-sigs` table down to a `name -> retcnt` map for return-arity inference.
pub fn xa_air_l_fnsigs_to_retmap(fn_sigs: Val) -> Val {
    xa_air_l_fnsigs_retmap_keys(map_keys(fn_sigs), fn_sigs, HashMap::new())
}

/// Check whether a symbol name denotes any recognized builtin or primitive (used for first-class builtin
/// closure references and purity checks).
pub fn xa_air_l_builtin_sym_p(hn: Val) -> Val {
    (
        (!xa_air_l_pred_kind(hn).is_none()) ||
        (
            (!xa_air_l_cmp_op(hn).is_none()) ||
            (
                (!xa_air_l_unary_h_op(hn).is_none()) ||
                (
                    (!xa_air_l_compound_pair_ops(hn).is_none()) ||
                    (
                        (!xa_air_l_binary_h_op(hn).is_none()) ||
                        (
                            (!xa_air_l_ternary_h_op(hn).is_none()) ||
                            (
                                (!xa_air_l_rt_builtin(hn).is_none()) ||
                                (
                                    (hn == "+") ||
                                    (
                                        (hn == "-") ||
                                        (
                                            (hn == "*") ||
                                            (
                                                (hn == "/") ||
                                                (
                                                    (hn == "fx-") ||
                                                    (
                                                        (hn == "list") ||
                                                        (
                                                            (hn == "vec") ||
                                                            (
                                                                (hn == "map") ||
                                                                (
                                                                    (hn == "cat") ||
                                                                    (
                                                                        (hn == "string-append") ||
                                                                        ((hn == "not") || ((hn == "null") || ((hn == "error") || (hn == "__xa_contract_fail"))))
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
}

/// Main AST expression lowering entry: emit constants, resolve variables/functions/builtins as values, or
/// dispatch list forms to `xa-air-l-eval-call`.
pub fn xa_air_l_eval(expr: Val, env: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    if expr.is_none() {
        let r = xa_air_l_emit_nil(st);
        xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    } else if (al_eq(expr, true) && (xa_sb_has_p("t", env)).is_none()) {
        let r = xa_air_l_emit_t(st);
        xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    } else if numberp(expr) {
        let r = xa_air_l_emit_int(expr, st);
        xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    } else if f64p(expr) {
        let r = xa_air_l_emit_f64(expr, st);
        xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    } else if stringp(expr) {
        let r = xa_air_l_emit_str_const(expr, st);
        xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    } else if vecp(expr) {
        let r = xa_air_l_emit_vec_data(expr, st);
        xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
    } else if symbolp(expr) {
        let nm = symbol_to_string(expr);
        let is_alias = xa_bi_alias_p(nm);
        let bnm = (if al_truthy(&(is_alias)) { xa_bi_name(nm) } else { nm });
        let vh = (if al_truthy(&(is_alias)) { None } else { xa_sb_get_val(nm, env) });
        let fh = (if al_truthy(&(is_alias)) { None } else { xa_sb_get_val(nm, xa_air_l_st_fnsigs(st)) });
        if (!vh.is_none()) {
            xa_air_l_return(vec![sym("ok"), xa_air_l_lookup_var(vh, st)], in_tail, want_mv, kstk, st)
        } else if (!fh.is_none()) {
            let fcaps = nth(2, fh);
            let attrs = xa_air_l_caps_attrs(fcaps);
            let st0 = xa_air_l_st_add_cap(st, fcaps);
            let r = xa_air_l_emit1_attrs("clo", "val", "h.clo.new", vec![vec![sym("imm-sym"), nm]], attrs, st0);
            xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        } else if (al_truthy(&(xa_air_l_builtin_sym_p(bnm))) && al_truthy(&(xa_air_l_inline_only_builtin_p(bnm)))) {
            let lr = xa_air_l_lower_lambda(vec![sym("__xa_fp_x")], vec![vec![string_to_symbol(concat("__xa_b_", bnm)), sym("__xa_fp_x")]], None, st);
            if al_truthy(&(xa_air_err_p(head(lr)))) {
                xa_air_l_cont(vec![sym("err"), tail(head(lr))], kstk, tail(lr))
            } else {
                xa_air_l_return(vec![sym("ok"), tail(head(lr))], in_tail, want_mv, kstk, tail(lr))
            }
        } else if al_truthy(&(xa_air_l_builtin_sym_p(bnm))) {
            let bi = xa_air_l_rt_builtin(bnm);
            let cap0 = (if bi.is_none() { xa_op_required_cap(bnm) } else { nth(3, bi) });
            let cap = (if ((cap0 == "dyn") && al_truthy(&(xa_air_l_pure_clo_ok_p(st)))) { None } else { cap0 });
            let attrs = (if cap.is_none() { None } else { vec![vec!["cap", cap]] });
            let st0 = (if cap.is_none() { st } else { xa_air_l_st_add_cap(st, xa_air_cap_bit(cap)) });
            let r = xa_air_l_emit1_attrs("clo", "val", "h.clo.new", vec![vec![sym("imm-sym"), nm]], attrs, st0);
            xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        } else if (nm == "t") {
            let r = xa_air_l_emit_t(st);
            xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        } else if (nm == "nil") {
            let r = xa_air_l_emit_nil(st);
            xa_air_l_return(vec![sym("ok"), head(r)], in_tail, want_mv, kstk, tail(r))
        } else {
            xa_air_l_cont(vec![sym("err"), concat("Unbound variable: ", nm)], kstk, st)
        }
    } else if pairp(expr) {
        xa_air_l_eval_call(expr, env, in_tail, want_mv, kstk, st)
    } else {
        xa_air_l_cont(vec![sym("err"), "air-lower: unsupported expression form"], kstk, st)
    }
}

/// Identify continuation frame tags that simply propagate an already-terminated (`term`) control-flow
/// result upward without emitting dead code.
pub fn xa_air_l_cont_term_pass_p(tag: Val) -> Val {
    (
        al_eq(tag, sym("seq")) ||
        (
            al_eq(tag, sym("args-next")) ||
            (
                al_eq(tag, sym("thread-step")) ||
                (
                    al_eq(tag, sym("let-rhs")) ||
                    (
                        al_eq(tag, sym("letstar-rhs")) ||
                        (
                            al_eq(tag, sym("mvlet-prod")) ||
                            (
                                al_eq(tag, sym("setq-val")) ||
                                (
                                    al_eq(tag, sym("cond-val")) ||
                                    (
                                        al_eq(tag, sym("cond-null")) ||
                                        (
                                            al_eq(tag, sym("cond-cmp-l")) ||
                                            (
                                                al_eq(tag, sym("cond-cmp-r")) ||
                                                (
                                                    al_eq(tag, sym("cond-is")) ||
                                                    (
                                                        al_eq(tag, sym("cond-plain-vec-p")) ||
                                                        (
                                                            al_eq(tag, sym("cond-raw-struct-p")) ||
                                                            (
                                                                al_eq(tag, sym("cond-seq")) ||
                                                                (
                                                                    al_eq(tag, sym("cond-env-exit")) ||
                                                                    (
                                                                        al_eq(tag, sym("cond-let-rhs")) ||
                                                                        (
                                                                            al_eq(tag, sym("cond-letstar-rhs")) ||
                                                                            (
                                                                                al_eq(tag, sym("case-subj")) ||
                                                                                (
                                                                                    al_eq(tag, sym("ret-val-done")) ||
                                                                                    (
                                                                                        al_eq(tag, sym("val-null")) ||
                                                                                        (
                                                                                            al_eq(tag, sym("val-is")) ||
                                                                                            (
                                                                                                al_eq(tag, sym("val-cmp")) ||
                                                                                                (
                                                                                                    al_eq(tag, sym("bin-with-val")) ||
                                                                                                    (
                                                                                                        al_eq(tag, sym("pair2")) ||
                                                                                                        (al_eq(tag, sym("plain-vec-p")) || al_eq(tag, sym("raw-struct-p")))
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
}

/// Lower `__xa_plain_vec_p`: return `t` iff `v` is a tag-5 boxed vector with subtag 104 (excluding raw structs
/// 120/152). The vec-family test uses `h.is` and the subtag read goes through an `h.refine (kind vec)` justified
/// by it, so the `-5` header offset stays inside a verified AIR-H kind window.
pub fn xa_air_l_emit_plain_vec_p(v: Val, in_tail: Val, want_mv: Val, rem: Val, st: Val) -> Val {
    let kr = xa_air_l_emit1("pvk", "b1", "h.is", vec![vec![sym("imm-kind"), "vec"], vec![sym("var"), v]], st);
    let bh = xa_air_l_fresh_blk("pvh_", tail(kr));
    let bok = xa_air_l_fresh_blk("pvo_", tail(bh));
    let bf = xa_air_l_fresh_blk("pvf_", tail(bok));
    let bj = xa_air_l_fresh_blk("pvj_", tail(bf));
    let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(kr), head(bh), head(bf), tail(bj)), tail(bj));
    let st2 = xa_air_l_open_blk_mut(head(bh), None, None, st1);
    let vvr = xa_air_l_emit1("pvv", "val", "h.refine", vec![vec![sym("var"), v], vec![sym("imm-fact"), vec!["kind", "vec"]]], st2);
    let hdr = xa_air_l_emit1("pvhd", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(vvr)], vec![sym("imm-i"), -5]], tail(vvr));
    let subr = xa_air_l_emit1("pvsb", "i64", "l.and", vec![vec![sym("var"), head(hdr)], vec![sym("imm-i"), 248]], tail(hdr));
    let i104 = xa_air_l_emit1("pv104", "b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), 104]], tail(subr));
    let st3 = xa_air_l_close_blk(xa_air_l_br_term(head(i104), head(bok), head(bf), tail(i104)), tail(i104));
    let st4 = xa_air_l_open_blk_mut(head(bok), None, None, st3);
    let tvr = xa_air_l_emit_t(st4);
    let st5 = xa_air_l_close_blk(xa_air_l_jump_term(head(bj), vec![head(tvr)], tail(tvr)), tail(tvr));
    let st6 = xa_air_l_open_blk_mut(head(bf), None, None, st5);
    let nvr = xa_air_l_emit_nil(st6);
    let st7 = xa_air_l_close_blk(xa_air_l_jump_term(head(bj), vec![head(nvr)], tail(nvr)), tail(nvr));
    let vr = xa_air_l_fresh_vals_loop("mr_", 1, st7, None);
    let pnames = head(vr);
    let jparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(pnames, None), None);
    let st8 = xa_air_l_open_blk_mut(head(bj), jparams, None, tail(vr));
    xa_air_l_return(vec![sym("ok"), head(pnames)], in_tail, want_mv, rem, st8)
}

/// Lower `__xa_raw_{f64,i64}_struct_p`: emit short-circuiting kind (`h.is`, foldable by facts), exact header size
/// (`8 * (nf + 2)` bytes, i.e. `nf + 1` slots) and slot-0 tag checks, reading the object directly; returns `t` or `nil`.
/// The header and slot reads go through an `h.refine` justified by the kind test just branched on, so their negative
/// and positive offsets stay in bounds for `xa-air-verify-mod` even when `v` still carries a disjoint static kind.
pub fn xa_air_l_emit_raw_struct_p(v: Val, sub: Val, nf: Val, tag_sym: Val, in_tail: Val, want_mv: Val, rem: Val, st: Val) -> Val {
    let kind_str = (if (sub == 120) { "raw-f64-struct" } else { "raw-i64-struct" });
    let kr = xa_air_l_emit1("rk", "b1", "h.is", vec![vec![sym("imm-kind"), kind_str], vec![sym("var"), v]], st);
    let bl = xa_air_l_fresh_blk("rsl_", tail(kr));
    let bt = xa_air_l_fresh_blk("rst_", tail(bl));
    let bok = xa_air_l_fresh_blk("rso_", tail(bt));
    let bf = xa_air_l_fresh_blk("rsf_", tail(bok));
    let bj = xa_air_l_fresh_blk("rsj_", tail(bf));
    let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(kr), head(bl), head(bf), tail(bj)), tail(bj));
    let st2 = xa_air_l_open_blk_mut(head(bl), None, None, st1);
    let vvr = xa_air_l_emit1("rsv", "val", "h.refine", vec![vec![sym("var"), v], vec![sym("imm-fact"), vec!["kind", kind_str]]], st2);
    let sv = head(vvr);
    let hdr = xa_air_l_emit1("rhd", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), sv], vec![sym("imm-i"), -5]], tail(vvr));
    let szr = xa_air_l_emit1("rsz", "i64", "l.shr", vec![vec![sym("var"), head(hdr)], vec![sym("imm-i"), 8]], tail(hdr));
    let lck = xa_air_l_emit1("rlk", "b1", "l.eq", vec![vec![sym("var"), head(szr)], vec![sym("imm-i"), al_wrap((8 * al_wrap((nf + 2))))]], tail(szr));
    let st3 = xa_air_l_close_blk(xa_air_l_br_term(head(lck), head(bt), head(bf), tail(lck)), tail(lck));
    let st4 = xa_air_l_open_blk_mut(head(bt), None, None, st3);
    let t0r = xa_air_l_emit1("rt0_", "val", "l.load", vec![vec![sym("imm-type"), "val"], vec![sym("var"), sv], vec![sym("imm-i"), 3]], st4);
    let tgr = xa_air_l_quote_eval(tag_sym, tail(t0r));
    let tck = xa_air_l_emit1("rtk", "b1", "h.eq", vec![vec![sym("var"), head(t0r)], vec![sym("var"), head(tgr)]], tail(tgr));
    let st5 = xa_air_l_close_blk(xa_air_l_br_term(head(tck), head(bok), head(bf), tail(tck)), tail(tck));
    let st6 = xa_air_l_open_blk_mut(head(bok), None, None, st5);
    let tvr = xa_air_l_emit_t(st6);
    let st7 = xa_air_l_close_blk(xa_air_l_jump_term(head(bj), vec![head(tvr)], tail(tvr)), tail(tvr));
    let st8 = xa_air_l_open_blk_mut(head(bf), None, None, st7);
    let nvr = xa_air_l_emit_nil(st8);
    let st9 = xa_air_l_close_blk(xa_air_l_jump_term(head(bj), vec![head(nvr)], tail(nvr)), tail(nvr));
    let vr = xa_air_l_fresh_vals_loop("mr_", 1, st9, None);
    let pnames = head(vr);
    let jparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(pnames, None), None);
    let st10 = xa_air_l_open_blk_mut(head(bj), jparams, None, tail(vr));
    xa_air_l_return(vec![sym("ok"), head(pnames)], in_tail, want_mv, rem, st10)
}

/// Tail-recursive continuation-machine dispatcher resuming every suspended lowering step
/// (`seq`, args, `->>`, bindings, `setq`, `while`, conditionals, `with-arena`, `catch-return`).
pub fn xa_air_l_cont(vres: Val, kstk: Val, st: Val) -> Val {
    if kstk.is_none() {
        cons(vres, st)
    } else if al_eq(head(vres), sym("err")) {
        cons(vres, st)
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let tag = head(fr);
        if (al_eq(head(vres), sym("term")) && al_truthy(&(xa_air_l_cont_term_pass_p(tag)))) {
            xa_air_l_cont(vres, rem, st)
        } else if al_eq(tag, sym("restore-mkeys")) {
            let st1 = xa_air_l_st_set_mut(st, nth(1, fr), xa_air_l_st_mutvals(st), xa_air_l_st_mutid(st));
            xa_air_l_cont(vres, rem, st1)
        } else if al_eq(tag, sym("uniq-mark")) {
            xa_air_l_cont(vres, rem, if (al_eq(head(vres), sym("ok")) && stringp(nth(1, vres))) {
                xa_air_l_uniq_pend(st, nth(1, vres), nth(1, fr))
            } else {
                st
            })
        } else if al_eq(tag, sym("seq")) {
            xa_air_l_eval_seq(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), rem, st)
        } else if al_eq(tag, sym("args-next")) {
            let todo = nth(1, fr);
            let env = nth(2, fr);
            let done = cons(nth(1, vres), nth(3, fr));
            let ctag = nth(4, fr);
            let cdata = nth(5, fr);
            let last_vs = nth(6, fr);
            if todo.is_none() {
                xa_air_l_finish_args(ctag, cdata, xa_append_fast(reverse(done), last_vs), env, rem, st)
            } else {
                xa_air_l_eval(head(todo), env, None, 1, cons(vec![sym("args-next"), tail(todo), env, done, ctag, cdata, last_vs], rem), st)
            }
        } else if al_eq(tag, sym("thread-step")) {
            let steps = nth(1, fr);
            let env = nth(2, fr);
            let in_tail = nth(3, fr);
            let want_mv = nth(4, fr);
            let step = head(steps);
            let rsteps = tail(steps);
            if rsteps.is_none() {
                xa_air_l_eval_thread_step(step, nth(1, vres), env, in_tail, want_mv, rem, st)
            } else {
                xa_air_l_eval_thread_step(step, nth(1, vres), env, None, 1, cons(vec![sym("thread-step"), rsteps, env, in_tail, want_mv], rem), st)
            }
        } else if al_eq(tag, sym("let-rhs")) {
            let nm = nth(1, fr);
            let todo = nth(2, fr);
            let done = cons(cons(nm, nth(1, vres)), nth(3, fr));
            let body = nth(4, fr);
            let env = nth(5, fr);
            let in_tail = nth(6, fr);
            let want_mv = nth(7, fr);
            if todo.is_none() {
                let old_mkeys = xa_air_l_st_mutkeys(st);
                let br = xa_air_l_bind_parallel_env_st(reverse(done), env, st);
                let nenv = head(br);
                let st1 = tail(br);
                let rem1 = if (xa_list_len(xa_air_l_st_mutkeys(st1)) == xa_list_len(old_mkeys)) {
                    rem
                } else {
                    cons(vec![sym("restore-mkeys"), old_mkeys], rem)
                };
                xa_air_l_eval_seq(body, nenv, in_tail, want_mv, rem1, st1)
            } else {
                let bn = xa_air_l_let_bind_name(head(todo));
                xa_air_l_eval(nth(1, bn), env, None, 1, cons(vec![sym("let-rhs"), head(bn), tail(todo), done, body, env, in_tail, want_mv], rem), st)
            }
        } else if al_eq(tag, sym("letstar-rhs")) {
            let nm = nth(1, fr);
            let todo = nth(2, fr);
            let body = nth(3, fr);
            let br = xa_air_l_bind_lex(nm, nth(1, vres), nth(4, fr), st);
            let nenv = head(br);
            let st1 = tail(br);
            let in_tail = nth(5, fr);
            let want_mv = nth(6, fr);
            if todo.is_none() {
                xa_air_l_eval_seq(body, nenv, in_tail, want_mv, rem, st1)
            } else {
                let bn = xa_air_l_let_bind_name(head(todo));
                if bn.is_none() {
                    xa_air_l_cont(vec![sym("err"), "air-lower: malformed let* binding"], rem, st1)
                } else {
                    xa_air_l_eval(nth(1, bn), nenv, None, 1, cons(vec![sym("letstar-rhs"), head(bn), tail(todo), body, nenv, in_tail, want_mv], rem), st1)
                }
            }
        } else if al_eq(tag, sym("mvlet-prod")) {
            let vars = nth(1, fr);
            let nv = nth(2, fr);
            let body = nth(3, fr);
            let env = nth(4, fr);
            let in_tail = nth(5, fr);
            let want_mv = nth(6, fr);
            let pr = xa_air_l_res_to_vars(vres, nv, st);
            let old_mkeys = xa_air_l_st_mutkeys(tail(pr));
            let br = xa_air_l_bind_mv_env_st(vars, head(pr), env, tail(pr));
            let nenv = head(br);
            let st1 = tail(br);
            let rem1 = if (xa_list_len(xa_air_l_st_mutkeys(st1)) == xa_list_len(old_mkeys)) {
                rem
            } else {
                cons(vec![sym("restore-mkeys"), old_mkeys], rem)
            };
            xa_air_l_eval_seq(body, nenv, in_tail, want_mv, rem1, st1)
        } else if al_eq(tag, sym("setq-val")) {
            let mkey = nth(1, fr);
            let in_tail = nth(2, fr);
            let want_mv = nth(3, fr);
            let v = nth(1, vres);
            let st1 = xa_air_l_st_set_mut(st, xa_air_l_st_mutkeys(st), xa_sb_put(mkey, v, xa_air_l_st_mutvals(st)), xa_air_l_st_mutid(st));
            xa_air_l_return(vec![sym("ok"), v], in_tail, want_mv, rem, st1)
        } else if al_eq(tag, sym("while-after-cond")) {
            if al_eq(head(vres), sym("term")) {
                xa_air_l_cont(vres, rem, st)
            } else {
                let body_b = nth(1, fr);
                let exit_b = nth(2, fr);
                let body = nth(3, fr);
                let in_tail = nth(5, fr);
                let want_mv = nth(6, fr);
                let hdr_b = nth(7, fr);
                let rinfo = nth(1, vres);
                let ht = nth(2, vres);
                let hf = nth(3, vres);
                let tenv = nth(4, vres);
                let fenv = nth(5, vres);
                if al_truthy(&(ht)) {
                    let st1 = xa_air_l_open_blk_mut(body_b, None, None, st);
                    let ar = xa_air_l_apply_refine(body_b, rinfo, tenv, st1);
                    xa_air_l_eval_seq(body, head(ar), None, 1, cons(vec![sym("while-after-body"), hdr_b, exit_b, hf, in_tail, want_mv, fenv, rinfo], rem), tail(ar))
                } else if al_truthy(&(hf)) {
                    let st1 = xa_air_l_open_blk_mut(exit_b, None, None, st);
                    let ar = xa_air_l_apply_refine(exit_b, rinfo, fenv, st1);
                    let nr = xa_air_l_emit_nil(tail(ar));
                    xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, rem, tail(nr))
                } else {
                    xa_air_l_cont(vec![sym("term")], rem, st)
                }
            }
        } else if al_eq(tag, sym("while-after-body")) {
            let hdr_b = nth(1, fr);
            let exit_b = nth(2, fr);
            let hf = nth(3, fr);
            let in_tail = nth(4, fr);
            let want_mv = nth(5, fr);
            let st1 = if al_eq(head(vres), sym("term")) {
                st
            } else {
                xa_air_l_close_blk(xa_air_l_jump_term(hdr_b, None, st), st)
            };
            if hf.is_none() {
                xa_air_l_cont(vec![sym("term")], rem, st1)
            } else {
                let st2 = xa_air_l_open_blk_mut(exit_b, None, None, st1);
                let nr = xa_air_l_emit_nil(st2);
                xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, rem, tail(nr))
            }
        } else if al_eq(tag, sym("cond-swap")) {
            if al_eq(head(vres), sym("term")) {
                xa_air_l_cont(vres, rem, st)
            } else {
                xa_air_l_cont(vec![sym("cond-done"), nth(1, vres), nth(3, vres), nth(2, vres), nth(5, vres), nth(4, vres)], rem, st)
            }
        } else if al_eq(tag, sym("cond-val")) {
            let tv = nth(1, vres);
            let tb = nth(1, fr);
            let fb = nth(2, fr);
            let env = nth(3, fr);
            let rsym = (if (xa_list_len(fr) > 4) { nth(4, fr) } else { None });
            let okind = (if (xa_list_len(fr) > 5) { nth(5, fr) } else { None });
            let rc = xa_air_l_emit1("c", "b1", "h.null?", vec![vec![sym("var"), tv]], st);
            let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), fb, tb, tail(rc)), tail(rc));
            let rinfo = (if ((!rsym.is_none()) && (!okind.is_none())) { vec![tb, rsym, tv, okind] } else { None });
            xa_air_l_cont(vec![sym("cond-done"), rinfo, true, true, env, env], rem, st1)
        } else if al_eq(tag, sym("cond-null")) {
            let tv = nth(1, vres);
            let tb = nth(1, fr);
            let fb = nth(2, fr);
            let env = nth(3, fr);
            let rsym = (if (xa_list_len(fr) > 4) { nth(4, fr) } else { None });
            let okind = (if (xa_list_len(fr) > 5) { nth(5, fr) } else { None });
            let rc = xa_air_l_emit1("c", "b1", "h.null?", vec![vec![sym("var"), tv]], st);
            let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), tb, fb, tail(rc)), tail(rc));
            let rinfo = (if ((!rsym.is_none()) && (!okind.is_none())) { vec![fb, rsym, tv, okind] } else { None });
            xa_air_l_cont(vec![sym("cond-done"), rinfo, true, true, env, env], rem, st1)
        } else if al_eq(tag, sym("cond-plain-vec-p")) {
            let ref_sym = nth(1, fr);
            let tb = nth(2, fr);
            let fb = nth(3, fr);
            let env = nth(4, fr);
            let va = nth(1, vres);
            let kr = xa_air_l_emit1("pvk", "b1", "h.is", vec![vec![sym("imm-kind"), "vec"], vec![sym("var"), va]], st);
            let bh = xa_air_l_fresh_blk("pvh_", tail(kr));
            let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(kr), head(bh), fb, tail(bh)), tail(bh));
            let st2 = xa_air_l_open_blk_mut(head(bh), None, None, st1);
            let vvr = xa_air_l_emit1("pvv", "val", "h.refine", vec![vec![sym("var"), va], vec![sym("imm-fact"), vec!["kind", "vec"]]], st2);
            let hdr = xa_air_l_emit1("pvhd", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(vvr)], vec![sym("imm-i"), -5]], tail(vvr));
            let subr = xa_air_l_emit1("pvsb", "i64", "l.and", vec![vec![sym("var"), head(hdr)], vec![sym("imm-i"), 248]], tail(hdr));
            let i104 = xa_air_l_emit1("pv104", "b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), 104]], tail(subr));
            let st3 = xa_air_l_close_blk(xa_air_l_br_term(head(i104), tb, fb, tail(i104)), tail(i104));
            let rinfo = (if ref_sym.is_none() { None } else { vec![tb, ref_sym, va, "vec"] });
            xa_air_l_cont(vec![sym("cond-done"), rinfo, true, true, env, env], rem, st3)
        } else if al_eq(tag, sym("cond-raw-struct-p")) {
            let sub = nth(1, fr);
            let nf = nth(2, fr);
            let tag_sym = nth(3, fr);
            let ref_sym = nth(4, fr);
            let tb = nth(5, fr);
            let fb = nth(6, fr);
            let env = nth(7, fr);
            let va = nth(1, vres);
            let kind_str = (if (sub == 120) { "raw-f64-struct" } else { "raw-i64-struct" });
            let kr = xa_air_l_emit1("rk", "b1", "h.is", vec![vec![sym("imm-kind"), kind_str], vec![sym("var"), va]], st);
            let bl = xa_air_l_fresh_blk("rsl_", tail(kr));
            let bt = xa_air_l_fresh_blk("rst_", tail(bl));
            let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(kr), head(bl), fb, tail(bt)), tail(bt));
            let st2 = xa_air_l_open_blk_mut(head(bl), None, None, st1);
            let vvr = xa_air_l_emit1("rsv", "val", "h.refine", vec![vec![sym("var"), va], vec![sym("imm-fact"), vec!["kind", kind_str]]], st2);
            let sv = head(vvr);
            let hdr = xa_air_l_emit1("rhd", "i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), sv], vec![sym("imm-i"), -5]], tail(vvr));
            let szr = xa_air_l_emit1("rsz", "i64", "l.shr", vec![vec![sym("var"), head(hdr)], vec![sym("imm-i"), 8]], tail(hdr));
            let lck = xa_air_l_emit1("rlk", "b1", "l.eq", vec![vec![sym("var"), head(szr)], vec![sym("imm-i"), al_wrap((8 * al_wrap((nf + 2))))]], tail(szr));
            let st3 = xa_air_l_close_blk(xa_air_l_br_term(head(lck), head(bt), fb, tail(lck)), tail(lck));
            let st4 = xa_air_l_open_blk_mut(head(bt), None, None, st3);
            let t0r = xa_air_l_emit1("rt0_", "val", "l.load", vec![vec![sym("imm-type"), "val"], vec![sym("var"), sv], vec![sym("imm-i"), 3]], st4);
            let tgr = xa_air_l_quote_eval(tag_sym, tail(t0r));
            let tck = xa_air_l_emit1("rtk", "b1", "h.eq", vec![vec![sym("var"), head(t0r)], vec![sym("var"), head(tgr)]], tail(tgr));
            let st5 = xa_air_l_close_blk(xa_air_l_br_term(head(tck), tb, fb, tail(tck)), tail(tck));
            let rinfo = (if ref_sym.is_none() { None } else { vec![tb, ref_sym, va, kind_str] });
            xa_air_l_cont(vec![sym("cond-done"), rinfo, true, true, env, env], rem, st5)
        } else if al_eq(tag, sym("cond-cmp-l")) {
            let cop = nth(1, fr);
            let e2 = nth(2, fr);
            let env = nth(3, fr);
            let tb = nth(4, fr);
            let fb = nth(5, fr);
            xa_air_l_eval(e2, env, None, 1, cons(vec![sym("cond-cmp-r"), cop, nth(1, vres), tb, fb, env], rem), st)
        } else if al_eq(tag, sym("cond-cmp-r")) {
            let cop = nth(1, fr);
            let v1 = nth(2, fr);
            let v2 = nth(1, vres);
            let tb = nth(3, fr);
            let fb = nth(4, fr);
            let env = nth(5, fr);
            let rc = xa_air_l_emit1("c", "b1", cop, vec![vec![sym("var"), v1], vec![sym("var"), v2]], st);
            let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), tb, fb, tail(rc)), tail(rc));
            xa_air_l_cont(vec![sym("cond-done"), None, true, true, env, env], rem, st1)
        } else if al_eq(tag, sym("cond-is")) {
            let pk = nth(1, fr);
            let ref_sym = nth(2, fr);
            let tb = nth(3, fr);
            let fb = nth(4, fr);
            let env = nth(5, fr);
            let va = nth(1, vres);
            let rc = xa_air_l_emit1("c", "b1", "h.is", vec![vec![sym("imm-kind"), pk], vec![sym("var"), va]], st);
            let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), tb, fb, tail(rc)), tail(rc));
            let rinfo = (if ref_sym.is_none() { None } else { vec![tb, ref_sym, va, pk] });
            xa_air_l_cont(vec![sym("cond-done"), rinfo, true, true, env, env], rem, st1)
        } else if al_eq(tag, sym("cond-and-next")) {
            if al_eq(head(vres), sym("term")) {
                xa_air_l_cont(vres, rem, st)
            } else if (nth(2, vres)).is_none() {
                xa_air_l_cont(vec![sym("cond-done"), None, None, nth(3, vres), nth(3, fr), nth(3, fr)], rem, st)
            } else {
                let nxt = nth(1, fr);
                let args = nth(2, fr);
                let env = nth(3, fr);
                let tb = nth(4, fr);
                let fb = nth(5, fr);
                let at = nth(6, fr);
                let af = nth(7, fr);
                let rinfo = nth(1, vres);
                let had_f = nth(3, vres);
                let st1 = xa_air_l_open_blk_mut(nxt, None, None, st);
                let ar = xa_air_l_apply_refine(nxt, rinfo, nth(4, vres), st1);
                let env1 = head(ar);
                let st2 = tail(ar);
                if tail(args).is_none() {
                    xa_air_l_eval_cond(head(args), env1, tb, fb, at, None, cons(vec![sym("cond-join-hf"), had_f, env], rem), st2)
                } else {
                    let br = xa_air_l_fresh_blk("and_", st2);
                    let nxt2 = head(br);
                    xa_air_l_eval_cond(head(args), env1, nxt2, fb, true, None, cons(
                        vec![sym("cond-and-next"), nxt2, tail(args), env1, tb, fb, at, af],
                        cons(vec![sym("cond-join-hf"), had_f, env], rem)
                    ), tail(br))
                }
            }
        } else if al_eq(tag, sym("cond-or-next")) {
            if al_eq(head(vres), sym("term")) {
                xa_air_l_cont(vres, rem, st)
            } else if (nth(3, vres)).is_none() {
                xa_air_l_cont(vec![sym("cond-done"), None, nth(2, vres), None, nth(3, fr), nth(3, fr)], rem, st)
            } else {
                let nxt = nth(1, fr);
                let args = nth(2, fr);
                let env = nth(3, fr);
                let tb = nth(4, fr);
                let fb = nth(5, fr);
                let at = nth(6, fr);
                let af = nth(7, fr);
                let rinfo = nth(1, vres);
                let had_t = nth(2, vres);
                let st1 = xa_air_l_open_blk_mut(nxt, None, None, st);
                let ar = xa_air_l_apply_refine(nxt, rinfo, nth(5, vres), st1);
                let env1 = head(ar);
                let st2 = tail(ar);
                if tail(args).is_none() {
                    xa_air_l_eval_cond(head(args), env1, tb, fb, None, af, cons(vec![sym("cond-join-ht"), had_t, env], rem), st2)
                } else {
                    let br = xa_air_l_fresh_blk("or_", st2);
                    let nxt2 = head(br);
                    xa_air_l_eval_cond(head(args), env1, tb, nxt2, None, true, cons(
                        vec![sym("cond-or-next"), nxt2, tail(args), env1, tb, fb, at, af],
                        cons(vec![sym("cond-join-ht"), had_t, env], rem)
                    ), tail(br))
                }
            }
        } else if al_eq(tag, sym("cond-join-hf")) {
            let had_f = nth(1, fr);
            let orig_env = nth(2, fr);
            if al_eq(head(vres), sym("term")) {
                if al_truthy(&(had_f)) {
                    xa_air_l_cont(vec![sym("cond-done"), None, None, true, orig_env, orig_env], rem, st)
                } else {
                    xa_air_l_cont(vres, rem, st)
                }
            } else {
                xa_air_l_cont(vec![
                    sym("cond-done"),
                    nth(1, vres),
                    nth(2, vres),
                    (if al_truthy(&(had_f)) { had_f } else { nth(3, vres) }),
                    nth(4, vres),
                    orig_env
                ], rem, st)
            }
        } else if al_eq(tag, sym("cond-join-ht")) {
            let had_t = nth(1, fr);
            let orig_env = nth(2, fr);
            if al_eq(head(vres), sym("term")) {
                if al_truthy(&(had_t)) {
                    xa_air_l_cont(vec![sym("cond-done"), None, true, None, orig_env, orig_env], rem, st)
                } else {
                    xa_air_l_cont(vres, rem, st)
                }
            } else {
                xa_air_l_cont(vec![
                    sym("cond-done"),
                    nth(1, vres),
                    (if al_truthy(&(had_t)) { had_t } else { nth(2, vres) }),
                    nth(3, vres),
                    orig_env,
                    nth(5, vres)
                ], rem, st)
            }
        } else if al_eq(tag, sym("cond-seq")) {
            xa_air_l_eval_cond_body(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), nth(6, fr), nth(7, fr), rem, st)
        } else if al_eq(tag, sym("cond-env-exit")) {
            xa_air_l_cont(vec![sym("cond-done"), None, nth(2, vres), nth(3, vres), nth(1, fr), nth(1, fr)], rem, st)
        } else if al_eq(tag, sym("cond-let-rhs")) {
            let todo = nth(2, fr);
            let done = cons(cons(nth(1, fr), nth(1, vres)), nth(3, fr));
            let env = nth(5, fr);
            if todo.is_none() {
                let br = xa_air_l_bind_parallel_env_st(reverse(done), env, st);
                xa_air_l_eval_cond_body(nth(4, fr), head(br), nth(6, fr), nth(7, fr), nth(8, fr), nth(9, fr), env, rem, tail(br))
            } else {
                let bn = xa_air_l_let_bind_name(head(todo));
                xa_air_l_eval(nth(1, bn), env, None, 1, cons(
                    vec![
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
            }
        } else if al_eq(tag, sym("cond-letstar-rhs")) {
            let todo = nth(2, fr);
            let br = xa_air_l_bind_lex(nth(1, fr), nth(1, vres), nth(4, fr), st);
            let nenv = head(br);
            let st1 = tail(br);
            if todo.is_none() {
                xa_air_l_eval_cond_body(nth(3, fr), nenv, nth(5, fr), nth(6, fr), nth(7, fr), nth(8, fr), nth(9, fr), rem, st1)
            } else {
                let bn = xa_air_l_let_bind_name(head(todo));
                xa_air_l_eval(nth(1, bn), nenv, None, 1, cons(
                    vec![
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
            }
        } else if al_eq(tag, sym("if-after-test")) {
            if al_eq(head(vres), sym("term")) {
                xa_air_l_cont(vres, rem, st)
            } else {
                let thn_b = nth(1, fr);
                let els_b = nth(2, fr);
                let thn = nth(3, fr);
                let els = nth(4, fr);
                let in_tail = nth(6, fr);
                let want_mv = nth(7, fr);
                let rinfo = nth(1, vres);
                let ht = nth(2, vres);
                let hf = nth(3, vres);
                let tenv = nth(4, vres);
                let fenv = nth(5, vres);
                if (al_truthy(&(ht)) && al_truthy(&(hf))) {
                    let st1 = xa_air_l_open_blk_mut(thn_b, None, None, st);
                    let ar = xa_air_l_apply_refine(thn_b, rinfo, tenv, st1);
                    xa_air_l_eval(thn, head(ar), in_tail, want_mv, cons(vec![sym("if-after-then"), els_b, els, fenv, rinfo, in_tail, want_mv], rem), tail(ar))
                } else if al_truthy(&(ht)) {
                    let st1 = xa_air_l_open_blk_mut(thn_b, None, None, st);
                    let ar = xa_air_l_apply_refine(thn_b, rinfo, tenv, st1);
                    xa_air_l_eval(thn, head(ar), in_tail, want_mv, rem, tail(ar))
                } else if al_truthy(&(hf)) {
                    let st1 = xa_air_l_open_blk_mut(els_b, None, None, st);
                    let ar = xa_air_l_apply_refine(els_b, rinfo, fenv, st1);
                    xa_air_l_eval(els, head(ar), in_tail, want_mv, rem, tail(ar))
                } else {
                    xa_air_l_cont(vec![sym("term")], rem, st)
                }
            }
        } else if al_eq(tag, sym("if-after-then")) {
            let els_b = nth(1, fr);
            let els = nth(2, fr);
            let env = nth(3, fr);
            let rinfo = nth(4, fr);
            let in_tail = nth(5, fr);
            let want_mv = nth(6, fr);
            if (al_truthy(&(in_tail)) || al_eq(head(vres), sym("term"))) {
                let st1 = xa_air_l_open_blk_mut(els_b, None, None, st);
                let ar = xa_air_l_apply_refine(els_b, rinfo, env, st1);
                xa_air_l_eval(els, head(ar), in_tail, want_mv, cons(vec![sym("if-after-else"), None, None, want_mv], rem), tail(ar))
            } else {
                let brj = xa_air_l_fresh_blk("ifj_", st);
                let jblk = head(brj);
                let pr = xa_air_l_res_to_vars(vres, want_mv, tail(brj));
                let tvs = head(pr);
                let st1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, tvs, vres, want_mv, tail(pr)), tail(pr));
                let st2 = xa_air_l_open_blk_mut(els_b, None, None, st1);
                let ar = xa_air_l_apply_refine(els_b, rinfo, env, st2);
                xa_air_l_eval(els, head(ar), None, want_mv, cons(vec![sym("if-after-else"), jblk, true, want_mv], rem), tail(ar))
            }
        } else if al_eq(tag, sym("if-after-else")) {
            let jblk = nth(1, fr);
            let thn_joined = nth(2, fr);
            let want_mv = nth(3, fr);
            if thn_joined.is_none() {
                xa_air_l_cont(vres, rem, st)
            } else if al_eq(head(vres), sym("term")) {
                xa_air_l_open_join_return(jblk, want_mv, None, rem, st)
            } else {
                let pr = xa_air_l_res_to_vars(vres, want_mv, st);
                let evs = head(pr);
                let st1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, evs, vres, want_mv, tail(pr)), tail(pr));
                xa_air_l_open_join_return(jblk, want_mv, None, rem, st1)
            }
        } else if al_eq(tag, sym("cond-after-test")) {
            if al_eq(head(vres), sym("term")) {
                let in_tail = nth(6, fr);
                let want_mv = nth(7, fr);
                let jblk = nth(8, fr);
                let jcnt = nth(9, fr);
                if (in_tail.is_none() && (jcnt > 0)) {
                    xa_air_l_open_join_return(jblk, want_mv, None, rem, st)
                } else {
                    xa_air_l_cont(vres, rem, st)
                }
            } else {
                let thn_b = nth(1, fr);
                let els_b = nth(2, fr);
                let body = nth(3, fr);
                let remcls = nth(4, fr);
                let in_tail = nth(6, fr);
                let want_mv = nth(7, fr);
                let jblk = nth(8, fr);
                let jcnt = nth(9, fr);
                let rinfo = nth(1, vres);
                let ht = nth(2, vres);
                let hf = nth(3, vres);
                let tenv = nth(4, vres);
                let fenv = nth(5, vres);
                if (al_truthy(&(ht)) && al_truthy(&(hf))) {
                    let st1 = xa_air_l_open_blk_mut(thn_b, None, None, st);
                    let ar = xa_air_l_apply_refine(thn_b, rinfo, tenv, st1);
                    xa_air_l_eval_seq(body, head(ar), in_tail, want_mv, cons(vec![sym("cond-after-body"), els_b, remcls, fenv, rinfo, in_tail, want_mv, jblk, jcnt], rem), tail(ar))
                } else if al_truthy(&(ht)) {
                    let st1 = xa_air_l_open_blk_mut(thn_b, None, None, st);
                    let ar = xa_air_l_apply_refine(thn_b, rinfo, tenv, st1);
                    xa_air_l_eval_seq(body, head(ar), in_tail, want_mv, cons(vec![sym("cond-def-end"), in_tail, want_mv, jblk, jcnt], rem), tail(ar))
                } else if al_truthy(&(hf)) {
                    let st1 = xa_air_l_open_blk_mut(els_b, None, None, st);
                    let ar = xa_air_l_apply_refine(els_b, rinfo, fenv, st1);
                    xa_air_l_step_cond_clause(remcls, head(ar), in_tail, want_mv, jblk, jcnt, rem, tail(ar))
                } else {
                    xa_air_l_cont(vec![sym("term")], rem, st)
                }
            }
        } else if al_eq(tag, sym("cond-after-body")) {
            let els_b = nth(1, fr);
            let remcls = nth(2, fr);
            let env = nth(3, fr);
            let rinfo = nth(4, fr);
            let in_tail = nth(5, fr);
            let want_mv = nth(6, fr);
            let jblk = nth(7, fr);
            let jcnt = nth(8, fr);
            if (al_truthy(&(in_tail)) || al_eq(head(vres), sym("term"))) {
                let st1 = xa_air_l_open_blk_mut(els_b, None, None, st);
                let ar = xa_air_l_apply_refine(els_b, rinfo, env, st1);
                xa_air_l_step_cond_clause(remcls, head(ar), in_tail, want_mv, jblk, jcnt, rem, tail(ar))
            } else {
                let pr = xa_air_l_res_to_vars(vres, want_mv, st);
                let st1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), vres, want_mv, tail(pr)), tail(pr));
                let st2 = xa_air_l_open_blk_mut(els_b, None, None, st1);
                let ar = xa_air_l_apply_refine(els_b, rinfo, env, st2);
                xa_air_l_step_cond_clause(remcls, head(ar), None, want_mv, jblk, al_wrap((jcnt + 1)), rem, tail(ar))
            }
        } else if al_eq(tag, sym("cond-1test")) {
            let remcls = nth(1, fr);
            let env = nth(2, fr);
            let in_tail = nth(3, fr);
            let want_mv = nth(4, fr);
            let jblk = nth(5, fr);
            let jcnt = nth(6, fr);
            if al_eq(head(vres), sym("term")) {
                if (in_tail.is_none() && (jcnt > 0)) {
                    xa_air_l_open_join_return(jblk, want_mv, None, rem, st)
                } else {
                    xa_air_l_cont(vres, rem, st)
                }
            } else {
                let tv = nth(1, vres);
                let brh = xa_air_l_fresh_blk("ch1_", st);
                let hblk = head(brh);
                let brn = xa_air_l_fresh_blk("cn1_", tail(brh));
                let nblk = head(brn);
                let rc = xa_air_l_emit1("c", "b1", "h.null?", vec![vec![sym("var"), tv]], tail(brn));
                let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), nblk, hblk, tail(rc)), tail(rc));
                let st2 = xa_air_l_open_blk_mut(hblk, None, None, st1);
                if al_truthy(&(in_tail)) {
                    let __th_1 = st2;
                    let __th_2 = xa_air_l_finish_val(vec![sym("ok"), tv], true, want_mv, __th_1);
                    let __th_3 = tail(__th_2);
                    let __th_4 = xa_air_l_open_blk_mut(nblk, None, None, __th_3);
                    xa_air_l_step_cond_clause(remcls, env, true, want_mv, jblk, jcnt, rem, __th_4)
                } else {
                    let pr = xa_air_l_res_to_vars(vec![sym("ok"), tv], want_mv, st2);
                    let __th_1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), vec![sym("ok"), tv], want_mv, tail(pr)), tail(pr));
                    let __th_2 = xa_air_l_open_blk_mut(nblk, None, None, __th_1);
                    xa_air_l_step_cond_clause(remcls, env, None, want_mv, jblk, al_wrap((jcnt + 1)), rem, __th_2)
                }
            }
        } else if (al_eq(tag, sym("cond-arm-end")) ||
            al_eq(tag, sym("cond-def-end")) ||
            al_eq(tag, sym("case-arm-end"))) {
            let in_tail = (if al_eq(tag, sym("cond-arm-end")) { nth(3, fr) } else { nth(1, fr) });
            let want_mv = (if al_eq(tag, sym("cond-arm-end")) { nth(4, fr) } else { nth(2, fr) });
            let jblk = (if al_eq(tag, sym("cond-arm-end")) { nth(5, fr) } else { nth(3, fr) });
            let jcnt = (if al_eq(tag, sym("cond-arm-end")) { nth(6, fr) } else { nth(4, fr) });
            let res = (if al_eq(tag, sym("cond-arm-end")) { nth(1, fr) } else { vres });
            if al_eq(head(res), sym("term")) {
                if (jcnt == 0) {
                    xa_air_l_cont(res, rem, st)
                } else {
                    xa_air_l_open_join_return(jblk, want_mv, in_tail, rem, st)
                }
            } else if (jcnt == 0) {
                xa_air_l_return(res, in_tail, want_mv, rem, st)
            } else {
                let pr = xa_air_l_res_to_vars(res, want_mv, st);
                let st1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), res, want_mv, tail(pr)), tail(pr));
                xa_air_l_open_join_return(jblk, want_mv, in_tail, rem, st1)
            }
        } else if al_eq(tag, sym("case-subj")) {
            let cls = nth(1, fr);
            let env = nth(2, fr);
            let in_tail = nth(3, fr);
            let want_mv = nth(4, fr);
            let subj = nth(1, vres);
            if cls.is_none() {
                let nr = xa_air_l_emit_nil(st);
                xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, rem, tail(nr))
            } else {
                let plan = xa_air_l_case_plan(cls);
                if (!plan.is_none()) {
                    xa_air_l_emit_case_plan(subj, plan, env, in_tail, want_mv, rem, st)
                } else {
                    let brj = xa_air_l_fresh_blk("csj_", st);
                    xa_air_l_step_case_clause(cls, subj, env, in_tail, want_mv, head(brj), 0, rem, tail(brj))
                }
            }
        } else if al_eq(tag, sym("switch-after-arm")) {
            let rem_arms = nth(1, fr);
            let def_b = nth(2, fr);
            let def_body = nth(3, fr);
            let env = nth(4, fr);
            let in_tail = nth(5, fr);
            let want_mv = nth(6, fr);
            let jblk = nth(7, fr);
            let jcnt = nth(8, fr);
            if (al_truthy(&(in_tail)) || al_eq(head(vres), sym("term"))) {
                xa_air_l_step_sw_arm(rem_arms, def_b, def_body, env, in_tail, want_mv, jblk, jcnt, rem, st)
            } else {
                let pr = xa_air_l_res_to_vars(vres, want_mv, st);
                let st1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), vres, want_mv, tail(pr)), tail(pr));
                xa_air_l_step_sw_arm(rem_arms, def_b, def_body, env, None, want_mv, jblk, al_wrap((jcnt + 1)), rem, st1)
            }
        } else if al_eq(tag, sym("case-after-keys")) {
            let hit_b = nth(1, fr);
            let nxt_b = nth(2, fr);
            let body = nth(3, fr);
            let remcls = nth(4, fr);
            let subj = nth(5, fr);
            let env = nth(6, fr);
            let in_tail = nth(7, fr);
            let want_mv = nth(8, fr);
            let jblk = nth(9, fr);
            let jcnt = nth(10, fr);
            let st1 = xa_air_l_open_blk_mut(hit_b, None, None, st);
            if body.is_none() {
                let nr = xa_air_l_emit_nil(st1);
                xa_air_l_return(vec![sym("ok"), head(nr)], in_tail, want_mv, cons(vec![sym("case-after-body"), nxt_b, remcls, subj, env, in_tail, want_mv, jblk, jcnt], rem), tail(nr))
            } else {
                xa_air_l_eval_seq(body, env, in_tail, want_mv, cons(vec![sym("case-after-body"), nxt_b, remcls, subj, env, in_tail, want_mv, jblk, jcnt], rem), st1)
            }
        } else if al_eq(tag, sym("case-after-body")) {
            let nxt_b = nth(1, fr);
            let remcls = nth(2, fr);
            let subj = nth(3, fr);
            let env = nth(4, fr);
            let in_tail = nth(5, fr);
            let want_mv = nth(6, fr);
            let jblk = nth(7, fr);
            let jcnt = nth(8, fr);
            if (al_truthy(&(in_tail)) || al_eq(head(vres), sym("term"))) {
                let st1 = xa_air_l_open_blk_mut(nxt_b, None, None, st);
                xa_air_l_step_case_clause(remcls, subj, env, in_tail, want_mv, jblk, jcnt, rem, st1)
            } else {
                let pr = xa_air_l_res_to_vars(vres, want_mv, st);
                let __th_1 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), vres, want_mv, tail(pr)), tail(pr));
                let __th_2 = xa_air_l_open_blk_mut(nxt_b, None, None, __th_1);
                xa_air_l_step_case_clause(remcls, subj, env, None, want_mv, jblk, al_wrap((jcnt + 1)), rem, __th_2)
            }
        } else if al_eq(tag, sym("and-next")) {
            let todo = nth(1, fr);
            let env = nth(2, fr);
            let in_tail = nth(3, fr);
            let want_mv = nth(4, fr);
            let jblk = nth(5, fr);
            let jcnt = nth(6, fr);
            if al_eq(head(vres), sym("term")) {
                if (al_truthy(&(in_tail)) || (jcnt == 0)) {
                    xa_air_l_cont(vres, rem, st)
                } else {
                    xa_air_l_open_join_return(jblk, want_mv, None, rem, st)
                }
            } else {
                let v = nth(1, vres);
                let rc = xa_air_l_emit1("c", "b1", "h.null?", vec![vec![sym("var"), v]], st);
                let brf = xa_air_l_fresh_blk("af_", tail(rc));
                let fblk = head(brf);
                let brn = xa_air_l_fresh_blk("an_", tail(brf));
                let nblk = head(brn);
                let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), fblk, nblk, tail(brn)), tail(brn));
                let st2 = xa_air_l_open_blk_mut(fblk, None, None, st1);
                if al_truthy(&(in_tail)) {
                    let fr1 = xa_air_l_finish_val(vec![sym("ok"), v], true, want_mv, st2);
                    let st3 = xa_air_l_open_blk_mut(nblk, None, None, tail(fr1));
                    if tail(todo).is_none() {
                        xa_air_l_eval(head(todo), env, true, want_mv, rem, st3)
                    } else {
                        xa_air_l_eval(head(todo), env, None, 1, cons(vec![sym("and-next"), tail(todo), env, true, want_mv, jblk, jcnt], rem), st3)
                    }
                } else {
                    let pr = xa_air_l_res_to_vars(vec![sym("ok"), v], want_mv, st2);
                    let st3 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), vec![sym("ok"), v], want_mv, tail(pr)), tail(pr));
                    let st4 = xa_air_l_open_blk_mut(nblk, None, None, st3);
                    if tail(todo).is_none() {
                        xa_air_l_eval(head(todo), env, None, want_mv, cons(vec![sym("cond-def-end"), None, want_mv, jblk, al_wrap((jcnt + 1))], rem), st4)
                    } else {
                        xa_air_l_eval(head(todo), env, None, 1, cons(vec![sym("and-next"), tail(todo), env, None, want_mv, jblk, al_wrap((jcnt + 1))], rem), st4)
                    }
                }
            }
        } else if al_eq(tag, sym("or-next")) {
            let todo = nth(1, fr);
            let env = nth(2, fr);
            let in_tail = nth(3, fr);
            let want_mv = nth(4, fr);
            let jblk = nth(5, fr);
            let jcnt = nth(6, fr);
            if al_eq(head(vres), sym("term")) {
                if (al_truthy(&(in_tail)) || (jcnt == 0)) {
                    xa_air_l_cont(vres, rem, st)
                } else {
                    xa_air_l_open_join_return(jblk, want_mv, None, rem, st)
                }
            } else {
                let v = nth(1, vres);
                let rc = xa_air_l_emit1("c", "b1", "h.null?", vec![vec![sym("var"), v]], st);
                let brh = xa_air_l_fresh_blk("oh_", tail(rc));
                let hblk = head(brh);
                let brn = xa_air_l_fresh_blk("on_", tail(brh));
                let nblk = head(brn);
                let st1 = xa_air_l_close_blk(xa_air_l_br_term(head(rc), nblk, hblk, tail(brn)), tail(brn));
                let st2 = xa_air_l_open_blk_mut(hblk, None, None, st1);
                if al_truthy(&(in_tail)) {
                    let fr1 = xa_air_l_finish_val(vec![sym("ok"), v], true, want_mv, st2);
                    let st3 = xa_air_l_open_blk_mut(nblk, None, None, tail(fr1));
                    if tail(todo).is_none() {
                        xa_air_l_eval(head(todo), env, true, want_mv, rem, st3)
                    } else {
                        xa_air_l_eval(head(todo), env, None, 1, cons(vec![sym("or-next"), tail(todo), env, true, want_mv, jblk, jcnt], rem), st3)
                    }
                } else {
                    let pr = xa_air_l_res_to_vars(vec![sym("ok"), v], want_mv, st2);
                    let st3 = xa_air_l_close_blk(xa_air_l_jump_result(jblk, head(pr), vec![sym("ok"), v], want_mv, tail(pr)), tail(pr));
                    let st4 = xa_air_l_open_blk_mut(nblk, None, None, st3);
                    if tail(todo).is_none() {
                        xa_air_l_eval(head(todo), env, None, want_mv, cons(vec![sym("cond-def-end"), None, want_mv, jblk, al_wrap((jcnt + 1))], rem), st4)
                    } else {
                        xa_air_l_eval(head(todo), env, None, 1, cons(vec![sym("or-next"), tail(todo), env, None, want_mv, jblk, al_wrap((jcnt + 1))], rem), st4)
                    }
                }
            }
        } else if al_eq(tag, sym("arena-end")) {
            let old_ad = nth(1, fr);
            let in_tail = nth(2, fr);
            let want_mv = nth(3, fr);
            let st1 = xa_air_l_st_set_adepth(st, old_ad);
            if al_eq(head(vres), sym("term")) {
                xa_air_l_cont(vres, rem, st1)
            } else {
                let vs = (if al_eq(head(vres), sym("ok")) { vec![nth(1, vres)] } else { nth(1, vres) });
                let nvs = xa_list_len(vs);
                if (nvs == 0) {
                    let nr = xa_air_l_emit_nil(st1);
                    let er = xa_air_l_emit1("ev", "val", "h.arena.exit", vec![vec![sym("var"), head(nr)]], tail(nr));
                    xa_air_l_return(vec![sym("mv"), None], in_tail, want_mv, rem, tail(er))
                } else {
                    let attrs = (if (nvs > 1) { vec![vec!["catch-result-count", xa_air_l_result_count(vres)]] } else { None });
                    let er = xa_air_l_emit_mv("ev", nvs, "h.arena.exit", xa_air_l_map_vars(vs, None), attrs, st1);
                    xa_air_l_return(if (nvs == 1) {
                        vec![sym("ok"), head(head(er))]
                    } else {
                        vec![sym("mv"), head(er), None, "call"]
                    }, in_tail, want_mv, rem, tail(er))
                }
            }
        } else if al_eq(tag, sym("catch-end")) {
            let hblk = nth(1, fr);
            let jblk = nth(2, fr);
            let bmv = nth(3, fr);
            let old_cs = nth(4, fr);
            let in_tail = nth(5, fr);
            let want_mv = nth(6, fr);
            let catch_mkeys = nth(7, fr);
            let pre_mvals = nth(8, fr);
            let st1 = xa_air_l_st_set_cstack(st, old_cs);
            let st2 = if al_eq(head(vres), sym("term")) {
                st1
            } else {
                {
                    let pr = xa_air_l_res_to_vars(vres, bmv, st1);
                    let handler = (if (bmv > 1) { hblk } else { None });
                    let st_ex = xa_air_l_emit_catch_exit(handler, vres, tail(pr));
                    let vargs = xa_air_l_map_vars(head(pr), None);
                    let margs = if catch_mkeys.is_none() {
                        None
                    } else {
                        xa_air_l_mut_blk_args_keys(catch_mkeys, xa_air_l_st_mutvals(st_ex), None)
                    };
                    let jargs = (if margs.is_none() { vargs } else { xa_append_fast(vargs, margs) });
                    xa_air_l_close_blk(xa_air_mk_term("jump", vec![vec![sym("blk-ref"), jblk, jargs]], None, None), st_ex)
                }
            };
            let hvr = xa_air_l_fresh_vals_loop("ch_", bmv, st2, None);
            let hpnames = head(hvr);
            let hparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(hpnames, None), None);
            let st3 = xa_air_l_open_blk(hblk, hparams, vec!["handler"], tail(hvr));
            let hvargs = xa_air_l_map_vars(hpnames, None);
            let hmargs = if catch_mkeys.is_none() {
                None
            } else {
                xa_air_l_mut_blk_args_keys(catch_mkeys, pre_mvals, None)
            };
            let hjargs = (if hmargs.is_none() { hvargs } else { xa_append_fast(hvargs, hmargs) });
            let st4 = xa_air_l_close_blk(xa_air_mk_term("jump", vec![vec![sym("blk-ref"), jblk, hjargs]], None, None), st3);
            let st4m = xa_air_l_st_set_mut(st4, catch_mkeys, xa_air_l_st_mutvals(st4), xa_air_l_st_mutid(st4));
            let vr = xa_air_l_fresh_vals_loop("cr_", bmv, st4m, None);
            let pnames = head(vr);
            let jparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(pnames, None), None);
            let st5 = xa_air_l_open_blk_mut(jblk, jparams, None, tail(vr));
            xa_air_l_return(if (bmv == 1) {
                vec![sym("ok"), head(pnames)]
            } else {
                vec![sym("mv"), pnames, vec![vec!["catch-result-handler", hblk]], vec!["handler", hblk]]
            }, in_tail, want_mv, rem, st5)
        } else if al_eq(tag, sym("ret-val-done")) {
            let cs = xa_air_l_st_cstack(st);
            if cs.is_none() {
                let vs = (if al_eq(head(vres), sym("ok")) { vec![nth(1, vres)] } else { nth(1, vres) });
                if (xa_list_len(vs) > 8) {
                    xa_air_l_cont(vec![sym("err"), "air-lower: h.catch-ret exceeds max 8 return values"], rem, st)
                } else {
                    let st1 = xa_air_l_close_blk(xa_air_mk_term(
                        "h.catch-ret",
                        xa_air_l_map_vars(vs, None),
                        None,
                        (if (nth(3, vres)).is_none() { None } else { vec![vec!["catch-result-count", nth(3, vres)]] })
                    ), st);
                    xa_air_l_cont(vec![sym("term")], rem, st1)
                }
            } else {
                let cf = head(cs);
                let jblk = nth(0, cf);
                let catch_ad = nth(1, cf);
                let catch_mv = nth(2, cf);
                let catch_mkeys = nth(3, cf);
                let cur_ad = xa_air_l_st_adepth(st);
                let unwind_cnt = al_wrap((cur_ad - catch_ad));
                let pr = xa_air_l_res_to_vars(vres, catch_mv, st);
                let ur = xa_air_l_unwind_arenas_loop(unwind_cnt, head(pr), tail(pr));
                let st1 = xa_air_l_emit_catch_exit(nth(4, cf), vres, tail(ur));
                let vargs = xa_air_l_map_vars(head(ur), None);
                let margs = if catch_mkeys.is_none() {
                    None
                } else {
                    xa_air_l_mut_blk_args_keys(catch_mkeys, xa_air_l_st_mutvals(st1), None)
                };
                let jargs = (if margs.is_none() { vargs } else { xa_append_fast(vargs, margs) });
                let st2 = xa_air_l_close_blk(xa_air_mk_term("jump", vec![vec![sym("blk-ref"), jblk, jargs]], None, None), st1);
                xa_air_l_cont(vec![sym("term")], rem, st2)
            }
        } else if al_eq(tag, sym("plain-vec-p")) {
            xa_air_l_emit_plain_vec_p(nth(1, vres), nth(1, fr), nth(2, fr), rem, st)
        } else if al_eq(tag, sym("raw-struct-p")) {
            xa_air_l_emit_raw_struct_p(nth(1, vres), nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), rem, st)
        } else {
            xa_air_l_cont(vec![sym("err"), "air-lower: unknown continuation frame"], rem, st)
        }
    }
}

/// Upgrade `(name type)` destination specs into `(name type nil)` block-parameter triples with empty fact lists.
pub fn xa_air_l_params_add_nil_facts(dsts: Val, acc: Val) -> Val {
    if dsts.is_none() {
        reverse(acc)
    } else {
        let d = head(dsts);
        xa_air_l_params_add_nil_facts(tail(dsts), cons(vec![nth(0, d), nth(1, d), None], acc))
    }
}

/// Register a basic block's SSA parameters into the function value table (`valtbl`) and definition-order
/// list (`valord`).
pub fn xa_air_l_reg_params_vt(params: Val, blk_id: Val, valtbl: Val, valord_rev: Val, vid: Val) -> Val {
    if params.is_none() {
        vec![valtbl, valord_rev, vid]
    } else {
        let p = head(params);
        let pname = nth(0, p);
        let pty = nth(1, p);
        let pfacts = nth(2, p);
        xa_air_l_reg_params_vt(tail(params), blk_id, map_put(valtbl, pname, vec![vid, pty, pfacts, blk_id, -1, "param"]), cons(pname, valord_rev), al_wrap((vid + 1)))
    }
}

/// Register an instruction's SSA destinations into the function value table and definition-order list.
pub fn xa_air_l_reg_dsts_vt(dsts: Val, op: Val, facts: Val, blk_id: Val, idx: Val, valtbl: Val, valord_rev: Val, vid: Val) -> Val {
    if dsts.is_none() {
        vec![valtbl, valord_rev, vid]
    } else {
        let d = head(dsts);
        let dname = nth(0, d);
        let dty = nth(1, d);
        xa_air_l_reg_dsts_vt(tail(dsts), op, facts, blk_id, idx, map_put(valtbl, dname, vec![vid, dty, facts, blk_id, idx, op]), cons(dname, valord_rev), al_wrap((vid + 1)))
    }
}

/// Iterate over a block's instruction vector to populate `valtbl` and `valord`, inlining the common 0-dst and
/// 1-dst cases directly without tuple allocation and walking the air-inst spine once for dsts, op and facts.
pub fn xa_air_l_reg_insts_vt(insts: Val, i: Val, n: Val, blk_id: Val, valtbl: Val, valord_rev: Val, vid: Val) -> Val {
    if (i >= n) {
        vec![valtbl, valord_rev, vid]
    } else {
        let ins = al_vec_ref(insts, i);
        let ia = (if pairp(ins) { tail(ins) } else { None });
        let dsts = (if pairp(ia) { head(ia) } else { None });
        if dsts.is_none() {
            xa_air_l_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, valtbl, valord_rev, vid)
        } else {
            let ib = (if pairp(ia) { tail(ia) } else { None });
            let op = (if pairp(ib) { head(ib) } else { None });
            let ic = (if pairp(ib) { tail(ib) } else { None });
            let id = (if pairp(ic) { tail(ic) } else { None });
            let facts = (if pairp(id) { head(id) } else { None });
            if tail(dsts).is_none() {
                let d = head(dsts);
                let dname = head(d);
                xa_air_l_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, map_put(valtbl, dname, vec![vid, head(tail(d)), facts, blk_id, i, op]), cons(dname, valord_rev), al_wrap((vid + 1)))
            } else {
                let st = xa_air_l_reg_dsts_vt(dsts, op, facts, blk_id, i, valtbl, valord_rev, vid);
                xa_air_l_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, nth(0, st), nth(1, st), nth(2, st))
            }
        }
    }
}

/// Finalize raw lowered blocks into indexed AIR block records, attaching `loop-header` where needed and
/// building `valtbl`, `valord`, and `blkidx`.
pub fn xa_air_l_build_blks_loop(raw_blks: Val, blk_id: Val, loophdr: Val, self_tgt: Val, blk_acc: Val, valtbl: Val, valord_rev: Val, vid: Val, blkidx: Val) -> Val {
    if raw_blks.is_none() {
        vec![reverse(blk_acc), valtbl, reverse(valord_rev), blkidx]
    } else {
        let rb = head(raw_blks);
        let r1 = (if pairp(rb) { tail(rb) } else { None });
        let r2 = (if pairp(r1) { tail(r1) } else { None });
        let r3 = (if pairp(r2) { tail(r2) } else { None });
        let r4 = (if pairp(r3) { tail(r3) } else { None });
        let bname = (if pairp(rb) { head(rb) } else { None });
        let bparams = (if pairp(r1) { head(r1) } else { None });
        let insts_vec = xa_air_list_to_vec((if pairp(r2) { head(r2) } else { None }));
        let term = (if pairp(r3) { head(r3) } else { None });
        let battrs0 = head(r4);
        let battrs = if (al_truthy(&(loophdr)) && (bname == self_tgt)) {
            cons("loop-header", battrs0)
        } else {
            battrs0
        };
        let blk = xa_air_mk_blk(blk_id, bname, bparams, insts_vec, term, battrs);
        let nblkidx = map_put(blkidx, bname, blk_id);
        let inst_n = insts_vec.len();
        let sti = if bparams.is_none() {
            xa_air_l_reg_insts_vt(insts_vec, 0, inst_n, blk_id, valtbl, valord_rev, vid)
        } else {
            {
                let stp = xa_air_l_reg_params_vt(bparams, blk_id, valtbl, valord_rev, vid);
                xa_air_l_reg_insts_vt(insts_vec, 0, inst_n, blk_id, head(stp), head(tail(stp)), nth(2, stp))
            }
        };
        xa_air_l_build_blks_loop(tail(raw_blks), al_wrap((blk_id + 1)), loophdr, self_tgt, cons(blk, blk_acc), nth(0, sti), nth(1, sti), nth(2, sti), nblkidx)
    }
}

/// Populate an identity lexical environment and reserved-name set from a function's SSA parameter specs.
pub fn xa_air_l_seed_param_env(params: Val, env: Val, used: Val) -> Val {
    if params.is_none() {
        cons(env, used)
    } else {
        let nm = nth(0, head(params));
        xa_air_l_seed_param_env(tail(params), map_put(env, nm, nm), map_put(used, nm, true))
    }
}

/// Check whether a guard-kind list contains at least one non-nil runtime check.
pub fn xa_air_l_has_nonnil_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (!head(xs).is_none()) {
        true
    } else {
        xa_air_l_has_nonnil_p(tail(xs))
    }
}

/// Emit `h.check` instructions in the entry block for each typed parameter guard, passing checked SSA
/// values into `body_0`. A descriptor with no single AIR kind (the `int` union) lowers to the same
/// short-circuiting member chain a return guard uses, trapping `type` when no member accepts the value.
pub fn xa_air_l_emit_param_guards_loop(params: Val, pguards: Val, st: Val, arg_acc: Val) -> Val {
    if params.is_none() {
        cons(reverse(arg_acc), st)
    } else {
        let pnm = nth(0, head(params));
        let gk = xa_air_l_gk_expand(head(pguards));
        if gk.is_none() {
            xa_air_l_emit_param_guards_loop(tail(params), tail(pguards), st, cons(pnm, arg_acc))
        } else if stringp(gk) {
            let r = xa_air_l_emit1(concat(pnm, "_g"), "val", "h.check", vec![vec![sym("imm-kind"), gk], vec![sym("var"), pnm]], st);
            xa_air_l_emit_param_guards_loop(tail(params), tail(pguards), tail(r), cons(head(r), arg_acc))
        } else {
            let r = xa_air_l_emit_one_retguard_nonopt(pnm, gk, st);
            xa_air_l_emit_param_guards_loop(tail(params), tail(pguards), tail(r), cons(head(r), arg_acc))
        }
    }
}

/// Map original parameter names to post-guard `body_0` SSA parameter names and construct `body_0`'s
/// block-parameter specs.
pub fn xa_air_l_bind_body_params_loop(params: Val, bnames: Val, env: Val, bparams_acc: Val) -> Val {
    if params.is_none() {
        cons(env, reverse(bparams_acc))
    } else {
        let pnm = nth(0, head(params));
        let bnm = head(bnames);
        xa_air_l_bind_body_params_loop(tail(params), tail(bnames), xa_sb_put(pnm, bnm, env), cons(vec![bnm, "val", None], bparams_acc))
    }
}

/// True when some parameter carries an imported `f64` fact (a closed-world elided guard); such a function keeps a
/// separate `body_0` self-tail-call header so the loop-carried f64 stays an unboxable block parameter.
pub fn xa_air_l_params_have_facts_p(params: Val) -> Val {
    if params.is_none() {
        None
    } else if al_truthy(&(xa_air_v_in_list_p(vec!["kind", "f64"], nth(2, head(params))))) {
        true
    } else {
        xa_air_l_params_have_facts_p(tail(params))
    }
}

/// Copy each function parameter's imported facts (closed-world elided guards) onto the matching `body_0` parameter.
pub fn xa_air_l_copy_param_facts(bparams: Val, params: Val, acc: Val) -> Val {
    if bparams.is_none() {
        reverse(acc)
    } else {
        let bp = head(bparams);
        let pf = (if pairp(params) { nth(2, head(params)) } else { None });
        xa_air_l_copy_param_facts(tail(bparams), (if pairp(params) { tail(params) } else { None }), cons((if pf.is_none() { bp } else { vec![nth(0, bp), nth(1, bp), pf] }), acc))
    }
}

/// Parameter specs with each raw-`f64` position (per `ptys`) retyped `f64` (facts dropped: the value is raw).
pub fn xa_air_l_rcc_param_specs(params: Val, ptys: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        let p = head(params);
        xa_air_l_rcc_param_specs(tail(params), (if pairp(ptys) { tail(ptys) } else { None }), cons((if (pairp(ptys) && (head(ptys) == "f64")) { vec![nth(0, p), "f64", None] } else { p }), acc))
    }
}

/// `body_0` parameter specs under the original `bp_*` names (the bound names differ for raw positions).
pub fn xa_air_l_rcc_bp_specs(bpnames: Val, bspecs: Val, acc: Val) -> Val {
    if bpnames.is_none() {
        reverse(acc)
    } else {
        xa_air_l_rcc_bp_specs(tail(bpnames), (if pairp(bspecs) { tail(bspecs) } else { None }), cons(vec![head(bpnames), "val", (if pairp(bspecs) { nth(2, head(bspecs)) } else { None })], acc))
    }
}

/// Names the body binds to `body_0` parameters: a fresh `pb_*` box name for each raw-`f64` position, else the
/// parameter itself. Returns `(names . st)`.
pub fn xa_air_l_rcc_box_names(bpnames: Val, ptys: Val, st: Val, acc: Val) -> Val {
    if bpnames.is_none() {
        cons(reverse(acc), st)
    } else if (pairp(ptys) && (head(ptys) == "f64")) {
        let r = xa_air_l_fresh_val("pb_", st);
        xa_air_l_rcc_box_names(tail(bpnames), tail(ptys), tail(r), cons(head(r), acc))
    } else {
        xa_air_l_rcc_box_names(tail(bpnames), (if pairp(ptys) { tail(ptys) } else { None }), st, cons(head(bpnames), acc))
    }
}

/// Box each raw-`f64` `body_0` parameter into its bound name at the top of `body_0` (a known boxed f64).
pub fn xa_air_l_rcc_emit_boxes(bpnames: Val, bxnames: Val, ptys: Val, st: Val) -> Val {
    if bpnames.is_none() {
        st
    } else if (pairp(ptys) && (head(ptys) == "f64")) {
        xa_air_l_rcc_emit_boxes(tail(bpnames), tail(bxnames), tail(ptys), xa_air_l_emit_inst(xa_air_mk_inst(
            vec![vec![head(bxnames), "val"]],
            "h.f64.box",
            vec![vec![sym("var"), head(bpnames)]],
            vec![vec!["kind", "f64"]],
            None,
            None
        ), st))
    } else {
        xa_air_l_rcc_emit_boxes(tail(bpnames), tail(bxnames), (if pairp(ptys) { tail(ptys) } else { None }), st)
    }
}

/// Convert call arguments to a callee's representations: `h.f64.unbox` each raw-`f64` position. Returns
/// `(arg-operands . st)`.
pub fn xa_air_l_rcc_conv_args(vnames: Val, ptys: Val, st: Val, acc: Val) -> Val {
    if vnames.is_none() {
        cons(reverse(acc), st)
    } else if (pairp(ptys) && (head(ptys) == "f64")) {
        let r = xa_air_l_emit1("ua", "f64", "h.f64.unbox", vec![vec![sym("var"), head(vnames)]], st);
        xa_air_l_rcc_conv_args(tail(vnames), tail(ptys), tail(r), cons(vec![sym("var"), head(r)], acc))
    } else {
        xa_air_l_rcc_conv_args(tail(vnames), (if pairp(ptys) { tail(ptys) } else { None }), st, cons(vec![sym("var"), head(vnames)], acc))
    }
}

/// Return representation of the function being lowered ("f64" for a raw `f64` return, else "val").
pub fn xa_air_l_rcc_cur_rty(st: Val) -> Val {
    let rcc = xa_air_l_rcc_of(xa_air_l_st_fn(st), xa_air_l_st_fnsigs(st));
    if rcc.is_none() {
        "val"
    } else {
        tail(rcc)
    }
}

/// Lower one top-level function definition into a complete AIR-H function record, including parameter
/// guards, body lowering, and block finalization.
pub fn xa_air_l_lower_def(def_item: Val, st: Val) -> Val {
    let fname = nth(0, def_item);
    let params = nth(1, def_item);
    let retcnt = nth(2, def_item);
    let caps = nth(3, def_item);
    let body = nth(4, def_item);
    let is_main = nth(5, def_item);
    let pguards = nth(6, def_item);
    let rguards = nth(7, def_item);
    let raw_pnames = nth(9, def_item);
    let fbip_pnames = (if (xa_list_len(def_item) > 10) { nth(10, def_item) } else { None });
    let kst = (if (xa_list_len(def_item) > 11) { nth(11, def_item) } else { None });
    if (xa_list_len(params) > 1030) {
        cons(xa_air_err(concat("air-lower: Too many function parameters (max 1030) in ", fname)), st)
    } else if (retcnt > 8) {
        cons(xa_air_err("values: more than 8 return values not supported"), st)
    } else {
        let rcc = xa_air_l_rcc_of(fname, xa_air_l_st_fnsigs(st));
        let ptys = (if rcc.is_none() { None } else { head(rcc) });
        let raw_p = xa_air_l_rcc_any_f64_p(ptys);
        let eparams = (if al_truthy(&(raw_p)) { xa_air_l_rcc_param_specs(params, ptys, None) } else { params });
        let has_pguards = xa_air_l_has_nonnil_p(pguards);
        let use_body0 = if al_truthy(&(has_pguards)) {
            has_pguards
        } else {
            (if al_truthy(&(raw_p)) { raw_p } else { xa_air_l_params_have_facts_p(params) })
        };
        let self_tgt = (if al_truthy(&(use_body0)) { "body_0" } else { "entry" });
        let sq = xa_air_l_scan_setq_names(body);
        let eu0 = xa_air_l_seed_param_env(params, HashMap::new(), HashMap::new());
        let used0 = tail(eu0);
        let st0 = xa_air_l_st_reset_fn(st, fname, xa_list_len(params), retcnt, used0, caps, rguards, self_tgt, (if al_truthy(&(has_pguards)) { pguards } else { None }));
        let st0a = xa_air_l_st_set_opts(st0, xa_air_l_st_pureclop(st0), is_main, sq, fname);
        let st_ent = xa_air_l_open_blk("entry", eparams, None, st0a);
        let prep = if (!al_truthy(&(use_body0))) {
            {
                let eu = xa_air_l_seed_param_env_mut(params, raw_pnames, HashMap::new(), used0, st_ent);
                cons(nth(0, eu), nth(2, eu))
            }
        } else {
            {
                let gr = xa_air_l_emit_param_guards_loop(params, pguards, st_ent, None);
                let gvars = head(gr);
                let st1 = xa_air_l_close_blk(xa_air_mk_term(
                    "jump",
                    vec![vec![sym("blk-ref"), "body_0", xa_air_l_map_vars(gvars, None)]],
                    None,
                    None
                ), tail(gr));
                let bvr = xa_air_l_fresh_vals_loop("bp_", xa_list_len(params), st1, None);
                let bpnames = head(bvr);
                let bxr = if al_truthy(&(raw_p)) {
                    xa_air_l_rcc_box_names(bpnames, ptys, tail(bvr), None)
                } else {
                    cons(bpnames, tail(bvr))
                };
                let st2 = tail(bxr);
                let bb = xa_air_l_bind_body_params_mut(raw_pnames, head(bxr), HashMap::new(), None, st2);
                let bspecs = xa_air_l_copy_param_facts(nth(1, bb), params, None);
                let st3 = xa_air_l_open_blk("body_0", if al_truthy(&(raw_p)) {
                    xa_air_l_rcc_param_specs(xa_air_l_rcc_bp_specs(bpnames, bspecs, None), ptys, None)
                } else {
                    bspecs
                }, None, nth(2, bb));
                let st4 = (if al_truthy(&(raw_p)) { xa_air_l_rcc_emit_boxes(bpnames, head(bxr), ptys, st3) } else { st3 });
                cons(nth(0, bb), st4)
            }
        };
        let st_body = if (fbip_pnames.is_none() && kst.is_none()) {
            tail(prep)
        } else {
            {
                let env0 = head(prep);
                let rm = if (nth(0, fbip_pnames)).is_none() {
                    None
                } else {
                    xa_air_l_fbip_bind_map(nth(0, fbip_pnames), env0, HashMap::new())
                };
                let mm = if (nth(1, fbip_pnames)).is_none() {
                    None
                } else {
                    xa_air_l_fbip_bind_map(nth(1, fbip_pnames), env0, HashMap::new())
                };
                let km = (if kst.is_none() { None } else { xa_air_l_known_struct_map(kst, env0, HashMap::new()) });
                let um = (if kst.is_none() { None } else { xa_air_l_uniq_param_map(kst, env0, HashMap::new()) });
                xa_air_l_st_set_fbip(tail(prep), vec![rm, mm, km, um, None])
            }
        };
        let res = xa_air_l_eval_seq(body, head(prep), true, xa_air_l_retcnt_capacity(retcnt), None, st_body);
        let vres = head(res);
        let st2 = tail(res);
        if al_eq(head(vres), sym("err")) {
            cons(xa_air_err(nth(1, vres)), st2)
        } else {
            let raw_blks = reverse(xa_air_l_st_fblks(st2));
            let bi = xa_air_l_build_blks_loop(raw_blks, 0, xa_air_l_st_loophdr(st2), self_tgt, None, HashMap::new(), None, 0, HashMap::new());
            let rets = if ((!rcc.is_none()) && (tail(rcc) == "f64")) {
                vec!["f64"]
            } else {
                xa_air_l_n_vals(xa_air_l_retcnt_capacity(retcnt), None)
            };
            let final_caps = (if al_truthy(&(is_main)) { xa_air_l_st_rcaps(st2) } else { caps });
            let fn_ = xa_air_mk_fn(
                fname,
                eparams,
                rets,
                0,
                final_caps,
                xa_air_list_to_vec(nth(0, bi)),
                nth(1, bi),
                nth(2, bi),
                nth(3, bi),
                (if (retcnt < 0) { vec!["var-results"] } else { None })
            );
            cons(xa_air_ok(fn_), st2)
        }
    }
}

/// Lower all top-level module definitions in order, appending any lifted lambda functions and finalized
/// module data entries.
pub fn xa_air_l_lower_defs_loop(defs: Val, st: Val, acc: Val) -> Val {
    if defs.is_none() {
        let lifted = reverse(xa_air_l_st_lifted(st));
        let all_fns = xa_append_fast(reverse(acc), lifted);
        xa_air_ok(cons(all_fns, reverse(xa_air_l_st_datarev(st))))
    } else {
        let r = xa_air_l_lower_def(head(defs), st);
        let fres = head(r);
        let st1 = tail(r);
        if al_truthy(&(xa_air_err_p(fres))) {
            fres
        } else {
            xa_air_l_lower_defs_loop(tail(defs), st1, cons(tail(fres), acc))
        }
    }
}

/// Accumulate the local effect bitmask of one AIR op/terminator (including non-tail call trap bit 32 and
/// self-recursion divergence bit 64) and record intra-module callees.
/// Read the effect attribute once: `call.rt`/`tailcall.rt` honor an explicit override only when
/// `priv-p` is true, matching `xa-air-v-check-op-caps-eff`.
pub fn xa_air_l_op_local_eff(op: Val, args: Val, attrs: Val, fn_name: Val, fn_map: Val, priv_p: Val, acc_eff: Val, callees: Val) -> Val {
    let opstr = op.to_string();
    let info = xa_air_op_info(op);
    let op_eff = xa_air_v_op_eff(info);
    let ae = (if attrs.is_none() { cons(None, 0) } else { xa_air_v_attr_eff_mask(attrs, 0, None) });
    let attr_eff = tail(ae);
    let rg_attr = (if attrs.is_none() { None } else { xa_air_v_get_attr(attrs, "ret-guard") });
    let rg_trap = (if ((!rg_attr.is_none()) && (!(tail(rg_attr) == "any"))) { 32 } else { 0 });
    if al_truthy(&(xa_air_v_call_op_p(opstr))) {
        let cname = xa_air_v_callee_name(args);
        let is_nontail = ((opstr == "call") || (opstr == "call.u"));
        let call_trap = ((if al_truthy(&(is_nontail)) { 32 } else { 0 }) | rg_trap);
        let rec_div = (if (cname == fn_name) { 64 } else { 0 });
        let ch = (if cname.is_none() { None } else { xa_sb_has_p(cname, fn_map) });
        if ch.is_none() {
            cons((((acc_eff | op_eff) | attr_eff) | call_trap), callees)
        } else {
            cons((((acc_eff | attr_eff) | call_trap) | rec_div), cons(cname, callees))
        }
    } else if ((opstr == "call.rt") || (opstr == "tailcall.rt")) {
        let call_trap = ((if (opstr == "call.rt") { 32 } else { 0 }) | rg_trap);
        let use_eff = (if (al_truthy(&(priv_p)) && al_truthy(&(head(ae)))) { attr_eff } else { (op_eff | attr_eff) });
        cons(((acc_eff | use_eff) | call_trap), callees)
    } else if ((opstr == "call.clo") || (opstr == "h.mv.call")) {
        cons((((acc_eff | op_eff) | attr_eff) | 32), callees)
    } else {
        cons((((acc_eff | op_eff) | attr_eff) | rg_trap), callees)
    }
}

/// Scan a block's instruction vector to aggregate local effects and intra-module call targets.
pub fn xa_air_l_scan_insts_eff(insts: Val, i: Val, n: Val, fn_name: Val, fn_map: Val, priv_p: Val, eff: Val, callees: Val) -> Val {
    if (i >= n) {
        cons(eff, callees)
    } else {
        let ins = al_vec_ref(insts, i);
        let r = xa_air_l_op_local_eff(xa_air_inst_op(ins), xa_air_inst_args(ins), xa_air_inst_attrs(ins), fn_name, fn_map, priv_p, eff, callees);
        xa_air_l_scan_insts_eff(insts, al_wrap((i + 1)), n, fn_name, fn_map, priv_p, head(r), tail(r))
    }
}

/// Scan all blocks and terminators of a function to collect its local effect bitmask and intra-module callee list.
pub fn xa_air_l_scan_blks_eff(blocks: Val, b: Val, nb: Val, fn_name: Val, fn_map: Val, priv_p: Val, eff: Val, callees: Val) -> Val {
    if (b >= nb) {
        cons(eff, callees)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let r1 = xa_air_l_scan_insts_eff(insts, 0, insts.len(), fn_name, fn_map, priv_p, eff, callees);
        let term = xa_air_blk_term(blk);
        let r2 = if term.is_none() {
            r1
        } else {
            xa_air_l_op_local_eff(xa_air_term_op(term), xa_air_term_args(term), xa_air_term_attrs(term), fn_name, fn_map, priv_p, head(r1), tail(r1))
        };
        xa_air_l_scan_blks_eff(blocks, al_wrap((b + 1)), nb, fn_name, fn_map, priv_p, head(r2), tail(r2))
    }
}

/// Extract successor block indices referenced by `blk-ref` and `sw-arm` operands of a block terminator.
pub fn xa_air_l_term_succs(args: Val, blkidx: Val, acc: Val) -> Val {
    if args.is_none() {
        acc
    } else {
        let a = head(args);
        let tag = xa_air_v_op_tag(a);
        if al_eq(tag, sym("blk-ref")) {
            let b = xa_sb_get_val(xa_air_v_op_arg1(a), blkidx);
            xa_air_l_term_succs(tail(args), blkidx, (if b.is_none() { acc } else { cons(b, acc) }))
        } else if al_eq(tag, sym("sw-arm")) {
            let bref = xa_air_v_op_arg2(a);
            if al_eq(xa_air_v_op_tag(bref), sym("blk-ref")) {
                let b = xa_sb_get_val(xa_air_v_op_arg1(bref), blkidx);
                xa_air_l_term_succs(tail(args), blkidx, (if b.is_none() { acc } else { cons(b, acc) }))
            } else {
                xa_air_l_term_succs(tail(args), blkidx, acc)
            }
        } else {
            xa_air_l_term_succs(tail(args), blkidx, acc)
        }
    }
}

/// Extract exceptional CFG successors from `h.catch.enter` instructions in a block.
/// It is the only instruction that carries the catch-entry flag used by the opcode table.
pub fn xa_air_l_catch_succs(insts: Val, i: Val, n: Val, blkidx: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let inst = al_vec_ref(insts, i);
        let op = xa_air_inst_op(inst);
        if ((if stringp(op) { op } else { op.to_string() }) == "h.catch.enter") {
            let args = xa_air_inst_args(inst);
            let a0 = (if pairp(args) { head(args) } else { None });
            let b = if ((!a0.is_none()) && al_eq(xa_air_v_op_tag(a0), sym("blk-ref"))) {
                xa_sb_get_val(xa_air_v_op_arg1(a0), blkidx)
            } else {
                None
            };
            xa_air_l_catch_succs(insts, al_wrap((i + 1)), n, blkidx, (if b.is_none() { acc } else { cons(b, acc) }))
        } else {
            xa_air_l_catch_succs(insts, al_wrap((i + 1)), n, blkidx, acc)
        }
    }
}

/// Collect all CFG successor block indices of a block from both `h.catch.enter` handlers and its terminator.
pub fn xa_air_l_blk_succs(blk: Val, blkidx: Val) -> Val {
    let insts = xa_air_blk_insts(blk);
    let term = xa_air_blk_term(blk);
    let acc0 = xa_air_l_catch_succs(insts, 0, insts.len(), blkidx, None);
    if term.is_none() {
        acc0
    } else {
        xa_air_l_term_succs(xa_air_term_args(term), blkidx, acc0)
    }
}

/// Iterative DFS over a function's CFG detecting any cycle/back-edge (which implies potential divergence).
pub fn xa_air_l_has_back_edge_dfs(stk: Val, vis: Val, on_stk: Val, blocks: Val, blkidx: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let top = head(stk);
        let b = head(top);
        let rem = tail(top);
        if rem.is_none() {
            xa_air_l_has_back_edge_dfs(tail(stk), vis, map_del(on_stk, b), blocks, blkidx)
        } else {
            let s = head(rem);
            let nstk = cons(cons(b, tail(rem)), tail(stk));
            if al_truthy(&(xa_sb_has_p(s, on_stk))) {
                true
            } else if (xa_sb_has_p(s, vis)).is_none() {
                xa_air_l_has_back_edge_dfs(cons(cons(s, xa_air_l_blk_succs(al_vec_ref(blocks, s), blkidx)), nstk), xa_sb_put(s, true, vis), xa_sb_put(s, true, on_stk), blocks, blkidx)
            } else {
                xa_air_l_has_back_edge_dfs(nstk, vis, on_stk, blocks, blkidx)
            }
        }
    }
}

/// Test whether a function's CFG reachable from block 0 contains a loop back-edge.
pub fn xa_air_l_has_back_edge_fast_p(blocks: Val, blkidx: Val) -> Val {
    let s0 = xa_air_l_blk_succs(blocks[0], blkidx);
    if s0.is_none() {
        None
    } else {
        xa_air_l_has_back_edge_dfs(vec![cons(0, s0)], xa_sb_put(0, true, HashMap::new()), xa_sb_put(0, true, HashMap::new()), blocks, blkidx)
    }
}

/// Compute `(fn-name local-eff callees)` for one AIR function, adding divergence bit 64 when its CFG has
/// a back-edge.
pub fn xa_air_l_fn_local_info(fn_: Val, fn_map: Val, priv_p: Val) -> Val {
    let fname = xa_air_fn_name(fn_);
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let blkidx = xa_air_fn_blkidx(fn_);
    let r = xa_air_l_scan_blks_eff(blocks, 0, nb, fname, fn_map, priv_p, 0, None);
    let leff0 = head(r);
    let loop_div = (if ((nb <= 0) || (!((leff0 & 64) == 0))) { 0 } else { (if al_truthy(&(xa_air_l_has_back_edge_fast_p(blocks, blkidx))) { 64 } else { 0 }) });
    vec![fname, (leff0 | loop_div), tail(r)]
}

/// Index all AIR functions in a module by name for intra-module call lookup during effect analysis.
pub fn xa_air_l_build_fn_map(fns: Val, m: Val) -> Val {
    if fns.is_none() {
        m
    } else {
        let fn_ = head(fns);
        xa_air_l_build_fn_map(tail(fns), xa_sb_put(xa_air_fn_name(fn_), fn_, m))
    }
}

/// Compute local effect masks and callee lists for every function in the module.
pub fn xa_air_l_collect_local_infos(fns: Val, fn_map: Val, priv_p: Val, info_acc: Val) -> Val {
    if fns.is_none() {
        reverse(info_acc)
    } else {
        xa_air_l_collect_local_infos(tail(fns), fn_map, priv_p, cons(xa_air_l_fn_local_info(head(fns), fn_map, priv_p), info_acc))
    }
}

/// Split per-function local info records into separate `name -> local-eff` and call-graph adjacency maps.
pub fn xa_air_l_build_leff_adj(infos: Val, leff_m: Val, adj_m: Val) -> Val {
    if infos.is_none() {
        cons(leff_m, adj_m)
    } else {
        let info = head(infos);
        xa_air_l_build_leff_adj(tail(infos), xa_sb_put(nth(0, info), nth(1, info), leff_m), xa_sb_put(nth(0, info), nth(2, info), adj_m))
    }
}

/// Linear membership test for a string in a callee list (used to detect direct self-recursion cycles).
pub fn xa_air_l_has_str_p(xs: XaAirLStrList, target: String) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == target) {
        true
    } else {
        xa_air_l_has_str_p(tail(xs), target)
    }
}

/// Pop nodes off Tarjan's SCC stack down to the component root and remove them from the on-stack set.
pub fn xa_air_l_tarjan_pop_scc(scc_stk: XaAirLStrList, on_scc: XaAirLStrSet, root: String, scc_acc: XaAirLStrList) -> Vec<Val> {
    if scc_stk.is_none() {
        vec![scc_acc, None, on_scc]
    } else {
        let x = head(scc_stk);
        let rem_stk = tail(scc_stk);
        let on1 = map_del(on_scc, x);
        let acc1 = cons(x, scc_acc);
        if (x == root) {
            vec![acc1, rem_stk, on1]
        } else {
            xa_air_l_tarjan_pop_scc(rem_stk, on1, root, acc1)
        }
    }
}

/// Bitwise-OR the already-solved effect summaries of all outgoing callees from a node in an SCC.
pub fn xa_air_l_scc_callees_eff(callees: XaAirLStrList, eff_m: XaAirLEffMap, acc: i64) -> i64 {
    if callees.is_none() {
        acc
    } else {
        let e = xa_sb_get_val(head(callees), eff_m);
        xa_air_l_scc_callees_eff(tail(callees), eff_m, (if e.is_none() { acc } else { (acc | e) }))
    }
}

/// Compute the combined effect bitmask for an entire strongly connected component from its local effects
/// and outgoing callee summaries.
pub fn xa_air_l_scc_compute_eff(nodes: Val, leff_m: Val, adj_m: Val, eff_m: Val, acc: Val) -> Val {
    if nodes.is_none() {
        acc
    } else {
        let u = head(nodes);
        let le = xa_sb_get_val(u, leff_m);
        let ah = xa_sb_get(u, adj_m);
        let acc1 = (if le.is_none() { acc } else { (acc | le) });
        let acc2 = (if ah.is_none() { acc1 } else { xa_air_l_scc_callees_eff(tail(ah), eff_m, acc1) });
        xa_air_l_scc_compute_eff(tail(nodes), leff_m, adj_m, eff_m, acc2)
    }
}

/// Record the solved SCC effect summary for every function belonging to the component.
pub fn xa_air_l_scc_store_eff(nodes: Val, scc_eff: Val, eff_m: Val) -> Val {
    if nodes.is_none() {
        eff_m
    } else {
        xa_air_l_scc_store_eff(tail(nodes), scc_eff, xa_sb_put(head(nodes), scc_eff, eff_m))
    }
}

/// Iterative Tarjan's SCC traversal over the call graph, solving effect summaries bottom-up and marking
/// cyclic SCCs with divergence bit 64.
pub fn xa_air_l_tarjan_dfs(dfs_stk: Val, leff_m: Val, adj_m: Val, idx_m: Val, low_m: Val, next_idx: Val, scc_stk: Val, on_scc: Val, eff_m: Val) -> Val {
    if dfs_stk.is_none() {
        vec![idx_m, low_m, next_idx, scc_stk, on_scc, eff_m]
    } else {
        let top = head(dfs_stk);
        let u = nth(0, top);
        let rem = nth(1, top);
        if pairp(rem) {
            let v = head(rem);
            let dfs1 = cons(vec![u, tail(rem)], tail(dfs_stk));
            let v_idx = xa_sb_get_val(v, idx_m);
            if v_idx.is_none() {
                let ah = xa_sb_get(v, adj_m);
                let vc = (if ah.is_none() { None } else { tail(ah) });
                xa_air_l_tarjan_dfs(cons(vec![v, vc], dfs1), leff_m, adj_m, xa_sb_put(v, next_idx, idx_m), xa_sb_put(v, next_idx, low_m), al_wrap((next_idx + 1)), cons(v, scc_stk), xa_sb_put(v, true, on_scc), eff_m)
            } else if al_truthy(&(xa_sb_has_p(v, on_scc))) {
                let u_low = xa_sb_get_val(u, low_m);
                let low1 = (if (v_idx < u_low) { xa_sb_put(u, v_idx, low_m) } else { low_m });
                xa_air_l_tarjan_dfs(dfs1, leff_m, adj_m, idx_m, low1, next_idx, scc_stk, on_scc, eff_m)
            } else {
                xa_air_l_tarjan_dfs(dfs1, leff_m, adj_m, idx_m, low_m, next_idx, scc_stk, on_scc, eff_m)
            }
        } else {
            let rem_dfs = tail(dfs_stk);
            let u_idx = xa_sb_get_val(u, idx_m);
            let u_low = xa_sb_get_val(u, low_m);
            let low1 = if pairp(rem_dfs) {
                {
                    let p = nth(0, head(rem_dfs));
                    let p_low = xa_sb_get_val(p, low_m);
                    if (u_low < p_low) {
                        xa_sb_put(p, u_low, low_m)
                    } else {
                        low_m
                    }
                }
            } else {
                low_m
            };
            if (!(u_low == u_idx)) {
                xa_air_l_tarjan_dfs(rem_dfs, leff_m, adj_m, idx_m, low1, next_idx, scc_stk, on_scc, eff_m)
            } else {
                let pr = xa_air_l_tarjan_pop_scc(scc_stk, on_scc, u, None);
                let nodes = nth(0, pr);
                let scc_stk1 = nth(1, pr);
                let on_scc1 = nth(2, pr);
                let cyc_p = if pairp(tail(nodes)) {
                    true
                } else {
                    {
                        let ah = xa_sb_get(u, adj_m);
                        (if (!ah.is_none()) { xa_air_l_has_str_p(tail(ah), u) } else { None })
                    }
                };
                let base_eff = (if al_truthy(&(cyc_p)) { 64 } else { 0 });
                let scc_eff = xa_air_l_scc_compute_eff(nodes, leff_m, adj_m, eff_m, base_eff);
                let eff_m1 = xa_air_l_scc_store_eff(nodes, scc_eff, eff_m);
                xa_air_l_tarjan_dfs(rem_dfs, leff_m, adj_m, idx_m, low1, next_idx, scc_stk1, on_scc1, eff_m1)
            }
        }
    }
}

/// Drive Tarjan's SCC effect propagation across all unvisited functions in the module.
pub fn xa_air_l_tarjan_outer(infos: Val, leff_m: Val, adj_m: Val, idx_m: Val, low_m: Val, next_idx: Val, scc_stk: Val, on_scc: Val, eff_m: Val) -> Val {
    if infos.is_none() {
        eff_m
    } else {
        let u = nth(0, head(infos));
        if al_truthy(&(xa_sb_has_p(u, idx_m))) {
            xa_air_l_tarjan_outer(tail(infos), leff_m, adj_m, idx_m, low_m, next_idx, scc_stk, on_scc, eff_m)
        } else {
            let ah = xa_sb_get(u, adj_m);
            let uc = (if ah.is_none() { None } else { tail(ah) });
            let st = xa_air_l_tarjan_dfs(vec![vec![u, uc]], leff_m, adj_m, xa_sb_put(u, next_idx, idx_m), xa_sb_put(u, next_idx, low_m), al_wrap((next_idx + 1)), cons(u, scc_stk), xa_sb_put(u, true, on_scc), eff_m);
            xa_air_l_tarjan_outer(tail(infos), leff_m, adj_m, nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), nth(5, st))
        }
    }
}

/// Rebuild each AIR function record with its converged interprocedural effect summary bitmask.
pub fn xa_air_l_apply_effs(fns: Val, eff_m: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(fns);
        let fname = xa_air_fn_name(fn_);
        let eff = xa_sb_get_val(fname, eff_m);
        let nfn = xa_air_mk_fn(
            fname,
            xa_air_fn_params(fn_),
            xa_air_fn_rets(fn_),
            eff,
            xa_air_fn_caps(fn_),
            xa_air_fn_blocks(fn_),
            xa_air_fn_valtbl(fn_),
            xa_air_fn_valord(fn_),
            xa_air_fn_blkidx(fn_),
            xa_air_fn_attrs(fn_)
        );
        xa_air_l_apply_effs(tail(fns), eff_m, cons(nfn, acc))
    }
}

/// Run the call-graph SCC effect summary fixpoint pass with explicit privilege flag (`priv-p`).
pub fn xa_air_l_fix_effects_opts(fns: Val, priv_p: Val) -> Val {
    let fn_map = xa_air_l_build_fn_map(fns, HashMap::new());
    let infos = xa_air_l_collect_local_infos(fns, fn_map, priv_p, None);
    let maps = xa_air_l_build_leff_adj(infos, HashMap::new(), HashMap::new());
    let eff_m = xa_air_l_tarjan_outer(infos, head(maps), tail(maps), HashMap::new(), HashMap::new(), 0, None, HashMap::new(), HashMap::new());
    xa_air_l_apply_effs(fns, eff_m, None)
}

/// Run the call-graph SCC effect summary fixpoint pass (unprivileged default) and attach effect masks to all functions.
pub fn xa_air_l_fix_effects(fns: Val) -> Val {
    xa_air_l_fix_effects_opts(fns, None)
}

/// Marshal one evaluated Alien `val` argument into its raw C-ABI AIR scalar for `call.ext`.
pub fn xa_air_l_ext_marshal_one(v: Val, ty: Val, st: Val) -> Val {
    if (ty == "i64") {
        xa_air_l_emit1("fa", "i64", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_val_to_i64"], vec![sym("var"), v]], st)
    } else if ((ty == "u64") || (ty == "c-ptr")) {
        xa_air_l_emit1("fa", "i64", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_val_to_u64"], vec![sym("var"), v]], st)
    } else if (ty == "i32") {
        xa_air_l_emit1("fa", "i64", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_val_to_i32"], vec![sym("var"), v]], st)
    } else if (ty == "u32") {
        xa_air_l_emit1("fa", "i64", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_val_to_u32"], vec![sym("var"), v]], st)
    } else if (ty == "f64") {
        xa_air_l_emit1("fa", "f64", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_val_to_f64"], vec![sym("var"), v]], st)
    } else if (ty == "f32") {
        xa_air_l_emit1("fa", "f32", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_val_to_f32"], vec![sym("var"), v]], st)
    } else if (ty == "bool") {
        xa_air_l_emit1("fa", "i64", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_val_to_bool"], vec![sym("var"), v]], st)
    } else if (ty == "c-str") {
        xa_air_l_emit1("fa", "i64", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_val_to_cstr_buf"], vec![sym("var"), v]], st)
    } else if al_truthy(&(xa_ffi_c_fn_ty_p(ty))) {
        xa_air_l_emit1("fa", "i64", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_val_to_u64"], vec![sym("var"), v]], st)
    } else {
        xa_air_l_emit1("fa", "i64", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_val_to_i64"], vec![sym("var"), v]], st)
    }
}

/// Lower a canonical `(__xa_ffi_cb "afn" "names" "sig")` form, behind the Tier-1 gate, to the address of its static C-ABI
/// trampoline label (`l.sym.addr`, privileged) boxed as a `c-ptr` value; the label comes from the module callback table.
pub fn xa_air_l_lower_ffi_cb(expr: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    if (!al_truthy(&(xa_ffi_cb_canon_p(expr)))) {
        xa_air_l_cont(vec![sym("err"), "air-lower: malformed internal ffi-callback form"], kstk, st)
    } else {
        let cb = xa_ffi_cb_decode(expr);
        let lbl = xa_air_l_st_datatbl(st).get(concat("CB:", xa_ffi_cb_sig_key(nth(1, cb), nth(2, cb), nth(3, cb))));
        if (!stringp(lbl)) {
            xa_air_l_cont(vec![sym("err"), concat("air-lower: ffi-callback trampoline label not registered for ", nth(1, cb))], kstk, st)
        } else {
            let st0 = xa_air_l_emit_ffi_sb_gate(xa_air_l_st_add_cap(st, 512));
            let ra = xa_air_l_emit1("cba", "i64", "l.sym.addr", vec![vec![sym("imm-sym"), lbl]], st0);
            let rv = xa_air_l_emit1("cbv", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_u64_to_val"], vec![sym("var"), head(ra)]], tail(ra));
            xa_air_l_return(vec![sym("ok"), head(rv)], in_tail, want_mv, kstk, tail(rv))
        }
    }
}

/// Seed a lowering data table with `"CB:<sig-key>" -> "__alien_cb_<N>_<fn>"` entries from a callback key map.
pub fn xa_air_l_seed_cb_tbl(ks: Val, cb_map: Val, tbl: Val) -> Val {
    if ks.is_none() {
        tbl
    } else {
        xa_air_l_seed_cb_tbl(tail(ks), cb_map, map_put(tbl, concat("CB:", head(ks)), cb_map.get(head(ks))))
    }
}

/// Build the initial lowering data table holding the module's callback labels (empty map when there are none).
pub fn xa_air_l_cb_data_tbl(cb_map: Val) -> Val {
    if (cb_map.is_none() || (cb_map.len() == 0)) {
        HashMap::new()
    } else {
        xa_air_l_seed_cb_tbl(map_keys(cb_map), cb_map, HashMap::new())
    }
}

/// Tail-recursively marshal all evaluated Alien arguments of an `extern-c` call into raw AIR operands, counting `c-str` args.
pub fn xa_air_l_ext_marshal_args(vnames: Val, params: Val, acc: Val, cstr_cnt: Val, st: Val) -> Val {
    if (vnames.is_none() || params.is_none()) {
        vec![reverse(acc), cstr_cnt, st]
    } else {
        let ty = tail(head(params));
        let r = xa_air_l_ext_marshal_one(head(vnames), ty, st);
        let nc = (if (ty == "c-str") { al_wrap((cstr_cnt + 1)) } else { cstr_cnt });
        xa_air_l_ext_marshal_args(tail(vnames), tail(params), cons(vec![sym("var"), head(r)], acc), nc, tail(r))
    }
}

/// Emit the `call.ext` instruction with raw return type matching `rty` (or 0 dsts for `"void"`).
pub fn xa_air_l_ext_emit_call(rty: Val, cargs: Val, attrs: Val, st: Val) -> Val {
    if (rty == "void") {
        cons(None, xa_air_l_emit_inst(xa_air_mk_inst(None, "call.ext", cargs, None, None, attrs), st))
    } else if (rty == "f64") {
        xa_air_l_emit1_attrs("er", "f64", "call.ext", cargs, attrs, st)
    } else if (rty == "f32") {
        xa_air_l_emit1_attrs("er", "f32", "call.ext", cargs, attrs, st)
    } else {
        xa_air_l_emit1_attrs("er", "i64", "call.ext", cargs, attrs, st)
    }
}

/// Emit `cnt` calls to `rt_ffi_cleanup_pop_one` to unwind temporary `c-str` argument buffers after `call.ext`.
pub fn xa_air_l_ext_emit_cleanups(cnt: Val, st: Val) -> Val {
    if (cnt <= 0) {
        st
    } else {
        xa_air_l_ext_emit_cleanups(al_wrap((cnt - 1)), xa_air_l_emit_0("call.rt", vec![vec![sym("imm-sym"), "rt_ffi_cleanup_pop_one"]], st))
    }
}

/// Unmarshal the raw C-ABI return value of `call.ext` back into a tagged Alien `val` (a C `bool` keeps only its
/// ABI-defined low byte, so garbage above bit 7 in x0/rax never reads as true).
pub fn xa_air_l_ext_unmarshal_ret(rty: Val, raw_v: Val, st: Val) -> Val {
    if (rty == "void") {
        xa_air_l_emit_nil(st)
    } else if (rty == "i64") {
        xa_air_l_emit1("rv", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_i64_to_val"], vec![sym("var"), raw_v]], st)
    } else if ((rty == "u64") || (rty == "c-ptr")) {
        xa_air_l_emit1("rv", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_u64_to_val"], vec![sym("var"), raw_v]], st)
    } else if (rty == "i32") {
        let r1 = xa_air_l_emit1("s1", "i64", "l.shl", vec![vec![sym("var"), raw_v], vec![sym("imm-i"), 32]], st);
        let r2 = xa_air_l_emit1("s2", "i64", "l.sar", vec![vec![sym("var"), head(r1)], vec![sym("imm-i"), 32]], tail(r1));
        xa_air_l_emit1("rv", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_i64_to_val"], vec![sym("var"), head(r2)]], tail(r2))
    } else if (rty == "u32") {
        let r1 = xa_air_l_emit1("u1", "i64", "l.and", vec![vec![sym("var"), raw_v], vec![sym("imm-i"), 4294967295]], st);
        xa_air_l_emit1("rv", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_u64_to_val"], vec![sym("var"), head(r1)]], tail(r1))
    } else if (rty == "f64") {
        xa_air_l_emit1("rv", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_box_f64"], vec![sym("var"), raw_v]], st)
    } else if (rty == "f32") {
        let r1 = xa_air_l_emit1("fd", "f64", "l.cvt.f64.f32", vec![vec![sym("var"), raw_v]], st);
        xa_air_l_emit1("rv", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_box_f64"], vec![sym("var"), head(r1)]], tail(r1))
    } else if (rty == "bool") {
        let r1 = xa_air_l_emit1("b8", "i64", "l.and", vec![vec![sym("var"), raw_v], vec![sym("imm-i"), 255]], st);
        xa_air_l_emit1("rv", "val", "call.rt", vec![vec![sym("imm-sym"), "rt_ffi_bool_to_val"], vec![sym("var"), head(r1)]], tail(r1))
    } else {
        xa_air_l_emit_nil(st)
    }
}

/// Test whether any signature entry in `fn-sigs` represents an `(extern-c ...)` declaration.
pub fn xa_air_l_has_extern_c_sigs_loop(ks: Val, fn_sigs: Val) -> Val {
    if ks.is_none() {
        None
    } else {
        let sig = xa_sb_get_val(head(ks), fn_sigs);
        if (pairp(sig) && (xa_list_len(sig) > 6) && al_eq(nth(6, sig), sym("extern-c"))) {
            true
        } else {
            xa_air_l_has_extern_c_sigs_loop(tail(ks), fn_sigs)
        }
    }
}

/// Return true when `fn-sigs` contains at least one `(extern-c ...)` declaration.
pub fn xa_air_l_has_extern_c_sigs_p(fn_sigs: Val) -> Val {
    if fn_sigs.is_none() {
        None
    } else {
        xa_air_l_has_extern_c_sigs_loop(map_keys(fn_sigs), fn_sigs)
    }
}

/// Seed `fn-sigs` with `(extern-c ...)` declarations collected on `cmod`.
pub fn xa_air_l_cmod_add_externs(exts: Val, fn_sigs: Val) -> Val {
    if exts.is_none() {
        fn_sigs
    } else {
        let d = head(exts);
        let anm = xa_ffi_ext_alien_name(d);
        let csym = xa_ffi_ext_c_sym(d);
        let ps = xa_ffi_ext_params(d);
        let rty = xa_ffi_ext_ret(d);
        xa_air_l_cmod_add_externs(tail(exts), xa_sb_put(
            anm,
            vec![xa_ffi_list_len(ps), 1, 512, None, None, None, sym("extern-c"), csym, ps, rty],
            fn_sigs
        ))
    }
}

/// Lower a module's top-level S-expression forms into an AIR-H module, supporting custom entry name,
/// pure-closure flag, and external function signatures.
pub fn xa_air_lower_mod_forms_ext(mod_name: Val, forms0: Val, top_fn_name: Val, pure_clo_verified: Val, ext_sigs: Val) -> Val {
    let mn = {
        let s = xa_air_ident_str(mod_name);
        if stringp(s) {
            s
        } else {
            "module"
        }
    };
    let tfn = (if top_fn_name.is_none() { "xa_main" } else { (if (stringp(top_fn_name) && (top_fn_name.len() > 0)) { top_fn_name } else { {
        let ts = xa_air_ident_str(top_fn_name);
        if stringp(ts) {
            ts
        } else {
            "xa_main"
        }
    } }) });
    if (!al_truthy(&(xa_air_proper_list_p(forms0)))) {
        xa_air_err("air-lower: forms must be a proper list")
    } else {
        let forms = head(xa_ffi_cb_rewrite_body(forms0));
        let cb_map = tail(xa_ffi_collect_callbacks_forms(forms));
        let sr = xa_air_l_scan_top_loop(forms, (if ext_sigs.is_none() { HashMap::new() } else { ext_sigs }), None, None, tfn);
        if al_truthy(&(xa_air_err_p(sr))) {
            sr
        } else {
            let fn_sigs = nth(0, tail(sr));
            let defs = nth(1, tail(sr));
            let has_ext = al_or(xa_air_l_has_extern_c_sigs_p(fn_sigs), || (cb_map.len() > 0));
            let st0 = xa_air_l_mk_st(fn_sigs, xa_air_l_cb_data_tbl(cb_map), None, 0);
            let st0a = xa_air_l_st_set_opts(st0, pure_clo_verified, None, None, tfn);
            let lr = xa_air_l_lower_defs_loop(defs, st0a, None);
            if al_truthy(&(xa_air_err_p(lr))) {
                lr
            } else {
                let fns0 = head(tail(lr));
                let data = tail(tail(lr));
                let fns = xa_air_l_fix_effects_opts(fns0, has_ext);
                let mattrs = if al_truthy(&(has_ext)) {
                    vec!["target-independent", "privileged"]
                } else {
                    vec!["target-independent"]
                };
                xa_air_ok(xa_air_mk_mod(mn, data, fns, mattrs))
            }
        }
    }
}

/// Internal wrapper forwarding module-form lowering with no external signatures.
pub fn xa_air_l_lower_mod_forms_opts(mod_name: Val, forms: Val, top_fn_name: Val, pure_clo_verified: Val) -> Val {
    xa_air_lower_mod_forms_ext(mod_name, forms, top_fn_name, pure_clo_verified, None)
}

/// Test whether a string appears in a list of strings (used for reserved-name and capability-list checks).
pub fn xa_air_l_cmod_in_str_list_p(s: String, xs: XaAirLStrList) -> bool {
    if xs.is_none() {
        None
    } else if (s == head(xs)) {
        true
    } else {
        xa_air_l_cmod_in_str_list_p(s, tail(xs))
    }
}

/// Convert a compiler-module `struct:<name>` type string into its runtime tag symbol name `__struct_<name>`.
pub fn xa_air_l_cmod_tag_sym_name(pt: String) -> String {
    let low = string_downcase(pt);
    if ((low.len() >= 7) &&
        ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "struct:")) {
        concat("__struct_", (&low[7..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        concat("__struct_", low)
    }
}

/// Collapse a function body expression list into a single expression (wrapping multi-form bodies in `progn`).
pub fn xa_air_l_cmod_body_expr(body: Vec<Val>) -> Val {
    if body.is_none() {
        None
    } else if tail(body).is_none() {
        head(body)
    } else {
        cons(sym("progn"), body)
    }
}

/// Tail-recursively parse a non-empty unsigned decimal integer string, returning `nil` on invalid characters.
pub fn xa_air_l_parse_uint_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xa_air_l_parse_uint_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
        } else {
            None
        }
    }
}

/// Parse a non-empty unsigned decimal string into an integer, or `nil` if empty or non-decimal.
pub fn xa_air_l_parse_uint(s: Val) -> Val {
    if (stringp(s) && (s.len() > 0)) {
        xa_air_l_parse_uint_loop(s, 0, s.len(), 0)
    } else {
        None
    }
}

/// Strip one or more leading `"opt:"` prefixes from a normalized optional runtime type string.
pub fn xa_air_l_strip_opt_pfx(s: Val) -> Val {
    if (stringp(s) &&
        (s.len() >= 5) &&
        ((&s[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:")) {
        xa_air_l_strip_opt_pfx((&s[4..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        s
    }
}

/// True when string `s` starts with prefix `p` and carries at least one byte after it.
pub fn xa_air_l_vn_pfx_p(s: Val, p: Val) -> Val {
    (
        (s.len() > p.len()) &&
        ((&s[0..p.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == p)
    )
}

/// Pair a length-indexed descriptor's AIR kind with the fixed length parsed from its `<N>` suffix, or nil
/// when the suffix is not a decimal count.
pub fn xa_air_l_vn_mk(kind: Val, ns: Val) -> Val {
    if al_truthy(&(xa_vecn_sym_suffix_p(ns))) {
        cons(kind, None)
    } else {
        let n = xa_air_l_parse_uint(ns);
        if n.is_none() {
            None
        } else {
            cons(kind, n)
        }
    }
}

/// Split a Wave-T9B length-indexed vector descriptor (`"vecn:4"`, `"f64vn:16"`, `"i64vn:15"`, `"f32vn:8"`,
/// `"i32vn:4"`, `"u8vn:16"`) into `(air-kind . N)`; nil for every other normalized type code. `"vecn:<N>"` is a
/// plain boxed vector (subtag 104) of exactly `N` elements, exactly the shape `"tup:<N>"` already describes.
pub fn xa_air_l_vn_spec(pt: Val) -> Val {
    if (!stringp(pt)) {
        None
    } else if al_truthy(&(xa_air_l_vn_pfx_p(pt, "vecn:"))) {
        xa_air_l_vn_mk("vec", (&pt[5..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if al_truthy(&(xa_air_l_vn_pfx_p(pt, "f64vn:"))) {
        xa_air_l_vn_mk("f64-vec", (&pt[6..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if al_truthy(&(xa_air_l_vn_pfx_p(pt, "i64vn:"))) {
        xa_air_l_vn_mk("i64-vec", (&pt[6..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if al_truthy(&(xa_air_l_vn_pfx_p(pt, "f32vn:"))) {
        xa_air_l_vn_mk("f32-vec", (&pt[6..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if al_truthy(&(xa_air_l_vn_pfx_p(pt, "i32vn:"))) {
        xa_air_l_vn_mk("i32-vec", (&pt[6..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if al_truthy(&(xa_air_l_vn_pfx_p(pt, "u8vn:"))) {
        xa_air_l_vn_mk("u8-vec", (&pt[5..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        None
    }
}

/// True for a typed (non plain-vector) length-indexed guard descriptor `(tvec <air-kind> N)`.
pub fn xa_air_l_gk_tvec_p(gk: Val) -> Val {
    (pairp(gk) && al_eq(head(gk), sym("tvec")))
}

/// Synthesize an inline primitive predicate expression for the inner type of an `"opt:<inner>"` guard.
pub fn xa_air_l_cmod_prim_guard_expr(var_sym: Val, pt: Val) -> Val {
    if (pt == "i64") {
        vec![sym("__xa_fixp"), var_sym]
    } else if ((pt == "int") || (pt == "integer")) {
        vec![
            sym("and"),
            vec![sym("__xa_b_numberp"), var_sym],
            vec![sym("__xa_b_not"), vec![sym("__xa_b_f64p"), var_sym]]
        ]
    } else if ((pt == "num") || (pt == "number")) {
        vec![sym("or"), vec![sym("__xa_b_numberp"), var_sym], vec![sym("__xa_b_f64p"), var_sym]]
    } else if (pt == "f64") {
        vec![sym("__xa_b_f64p"), var_sym]
    } else if (pt == "str") {
        vec![sym("__xa_b_stringp"), var_sym]
    } else if (pt == "sym") {
        vec![sym("__xa_b_symbolp"), var_sym]
    } else if al_truthy(&(xa_sym_lit_p(pt))) {
        xa_sym_guard_ast(var_sym, xa_sym_lit_name(pt))
    } else if (pt == "pair") {
        vec![sym("__xa_b_pairp"), var_sym]
    } else if (pt == "list") {
        vec![sym("or"), vec![sym("__xa_b_null"), var_sym], vec![sym("__xa_b_pairp"), var_sym]]
    } else if (pt == "fn") {
        vec![sym("__xa_b_functionp"), var_sym]
    } else if (pt == "vec") {
        vec![sym("__xa_b_vecp"), var_sym]
    } else if (pt == "map") {
        vec![sym("__xa_b_mapp"), var_sym]
    } else if (pt == "slice") {
        vec![sym("__xa_b_slicep"), var_sym]
    } else if (pt == "strbuf") {
        vec![sym("__xa_b_strbufp"), var_sym]
    } else if (pt == "pid") {
        vec![sym("__xa_b_pidp"), var_sym]
    } else if (pt == "future") {
        vec![sym("__xa_b_futurep"), var_sym]
    } else if (pt == "i64-vec") {
        vec![sym("__xa_b_i64-vecp"), var_sym]
    } else if (pt == "f64-vec") {
        vec![sym("__xa_b_f64-vecp"), var_sym]
    } else if (pt == "f32-vec") {
        vec![sym("__xa_b_f32-vecp"), var_sym]
    } else if (pt == "i32-vec") {
        vec![sym("__xa_b_i32-vecp"), var_sym]
    } else if (pt == "u8-vec") {
        vec![sym("__xa_b_u8-vecp"), var_sym]
    } else {
        None
    }
}

/// Synthesize a source-level runtime guard expression for non-optional complex types (`pvec`, `tup:<N>`,
/// the Wave-T9B length-indexed vector descriptors, boxed/raw structs, and ADTs). `future` and `strbuf` use
/// scalar `h.check`, preserving the entry binding's ownership facts.
pub fn xa_air_l_cmod_struct_guard_nonopt(var_sym: Val, pt: Val, cmod: Val) -> Val {
    if (!stringp(pt)) {
        None
    } else if al_truthy(&(xa_sym_lit_p(pt))) {
        xa_sym_guard_ast(var_sym, xa_sym_lit_name(pt))
    } else if (!xa_air_l_vn_spec(pt).is_none()) {
        let sp = xa_air_l_vn_spec(pt);
        if (head(sp) == "vec") {
            xa_vecn_guard_and_len(
                vec![sym("__xa_plain_vec_p"), var_sym],
                vec![sym("__xa_b_vec-len"), var_sym],
                tail(sp)
            )
        } else {
            xa_vecn_guard_and_len(
                xa_air_l_cmod_prim_guard_expr(var_sym, head(sp)),
                vec![sym("__xa_b_len"), var_sym],
                tail(sp)
            )
        }
    } else if ((pt.len() >= 5) &&
        ((&pt[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "tup:")) {
        let n = xa_air_l_parse_uint((&pt[4..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if n.is_none() {
            None
        } else {
            vec![
                sym("and"),
                vec![sym("__xa_plain_vec_p"), var_sym],
                vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), var_sym], n]
            ]
        }
    } else if (pt == "pvec") {
        vec![
            sym("and"),
            vec![sym("__xa_plain_vec_p"), var_sym],
            vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), var_sym], 5],
            vec![sym("__xa_b_eq"), vec![sym("__xa_b_vec-ref"), var_sym, 0], vec![sym("quote"), sym("__pvec")]],
            vec![
                sym("let"),
                vec![
                    vec![sym("__air_pcnt"), vec![sym("__xa_b_vec-ref"), var_sym, 1]],
                    vec![sym("__air_pshf"), vec![sym("__xa_b_vec-ref"), var_sym, 2]],
                    vec![sym("__air_proot"), vec![sym("__xa_b_vec-ref"), var_sym, 3]],
                    vec![sym("__air_ptail"), vec![sym("__xa_b_vec-ref"), var_sym, 4]]
                ],
                vec![
                    sym("and"),
                    vec![sym("__xa_b_numberp"), sym("__air_pcnt")],
                    vec![sym("__xa_b_>="), sym("__air_pcnt"), 0],
                    vec![sym("__xa_b_<="), sym("__air_pcnt"), 1152921504606846975],
                    vec![sym("__xa_b_numberp"), sym("__air_pshf")],
                    vec![sym("__xa_b_>="), sym("__air_pshf"), 5],
                    vec![sym("__xa_b_<="), sym("__air_pshf"), 60],
                    vec![
                        sym("if"),
                        vec![sym("__xa_b_fx="), sym("__air_pshf"), 60],
                        true,
                        vec![
                            sym("__xa_b_fx="),
                            vec![sym("__xa_b_fxand"), vec![sym("__xa_b_fxshr"), 37191016277640224, sym("__air_pshf")], 1],
                            1
                        ]
                    ],
                    vec![sym("__xa_b_vecp"), sym("__air_ptail")],
                    vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), sym("__air_ptail")], 32],
                    vec![
                        sym("or"),
                        vec![sym("__xa_b_null"), sym("__air_proot")],
                        vec![
                            sym("and"),
                            vec![sym("__xa_b_vecp"), sym("__air_proot")],
                            vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), sym("__air_proot")], 32]
                        ]
                    ]
                ]
            ]
        ]
    } else {
        let nf = xa_typ_struct_nf(pt, cmod);
        if numberp(nf) {
            let tsym = string_to_symbol(xa_air_l_cmod_tag_sym_name(pt));
            if (al_truthy(&(xa_typ_struct_all_f64_p(pt, cmod))) && (nf >= 1)) {
                vec![sym("__xa_raw_f64_struct_p"), var_sym, nf, vec![sym("quote"), tsym]]
            } else if (al_truthy(&(xa_typ_struct_all_i64_p(pt, cmod))) && (nf >= 1)) {
                vec![sym("__xa_raw_i64_struct_p"), var_sym, nf, vec![sym("quote"), tsym]]
            } else {
                vec![
                    sym("and"),
                    vec![sym("__xa_plain_vec_p"), var_sym],
                    vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), var_sym], (nf + 1)],
                    vec![sym("__xa_b_eq"), vec![sym("__xa_b_vec-ref"), var_sym, 0], vec![sym("quote"), tsym]]
                ]
            }
        } else if ((!(xa_typ_data_rec(pt, cmod)).is_none()) ||
            ((pt.len() >= 4) &&
                ((&pt[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "adt:"))) {
            let dpt = if ((pt.len() >= 4) &&
                    ((&pt[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "adt:")) {
                concat("data:", (&pt[4..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            } else {
                pt
            };
            let drec = xa_typ_data_rec(dpt, cmod);
            if drec.is_none() {
                None
            } else {
                let base = head(drec);
                let nvars = xa_list_len(nth(1, drec));
                vec![
                    sym("and"),
                    vec![sym("__xa_plain_vec_p"), var_sym],
                    vec![sym("__xa_b_fx>="), vec![sym("__xa_b_vec-len"), var_sym], 1],
                    vec![
                        sym("let"),
                        vec![vec![sym("__air_tag"), vec![sym("__xa_b_vec-ref"), var_sym, 0]]],
                        vec![
                            sym("or"),
                            vec![
                                sym("and"),
                                vec![sym("__xa_fixp"), sym("__air_tag")],
                                vec![sym("__xa_b_fx>="), sym("__air_tag"), base],
                                vec![sym("__xa_b_fx<"), sym("__air_tag"), (base + nvars)]
                            ],
                            vec![
                                sym("and"),
                                vec![sym("__xa_b_numberp"), sym("__air_tag")],
                                vec![sym("__xa_b_>="), sym("__air_tag"), base],
                                vec![sym("__xa_b_<"), sym("__air_tag"), (base + nvars)]
                            ]
                        ]
                    ]
                ]
            }
        } else {
            None
        }
    }
}

/// True for a normalized union type `(cons 'or members)`: a value satisfying any member satisfies the union.
pub fn xa_air_l_ty_or_p(pt: Val) -> Val {
    (pairp(pt) && al_eq(head(pt), sym("or")))
}

/// True for a normalized nullable type `(cons 'opt inner)`.
pub fn xa_air_l_ty_opt_p(pt: Val) -> Val {
    (pairp(pt) && al_eq(head(pt), sym("opt")))
}

/// Inner type of a normalized nullable type, accepting both the dotted `(cons 'opt inner)` spelling and the
/// `(list 'opt inner)` one.
pub fn xa_air_l_ty_opt_inner(pt: Val) -> Val {
    let d = tail(pt);
    if (!pairp(d)) {
        d
    } else if (al_eq(head(d), sym("or")) || al_eq(head(d), sym("opt"))) {
        d
    } else if tail(d).is_none() {
        head(d)
    } else {
        d
    }
}

/// Worklist flattening of a normalized union or nullable type into `(nullable . member-types)`: nested
/// `(or ...)` members collapse into one list and every `(opt ...)` or `"opt:<inner>"` member contributes a
/// single `nil` short-circuit, so one guard chain covers the whole type.
pub fn xa_air_l_ty_flatten_loop(stk: Val, nullable: Val, acc: Val) -> Val {
    if stk.is_none() {
        cons(nullable, reverse(acc))
    } else if al_truthy(&(xa_air_l_ty_or_p(head(stk)))) {
        let ms = tail(head(stk));
        if al_truthy(&(xa_air_proper_list_p(ms))) {
            xa_air_l_ty_flatten_loop(xa_append_fast(ms, tail(stk)), nullable, acc)
        } else {
            xa_air_l_ty_flatten_loop(tail(stk), nullable, cons(0, acc))
        }
    } else if al_truthy(&(xa_air_l_ty_opt_p(head(stk)))) {
        xa_air_l_ty_flatten_loop(cons(xa_air_l_ty_opt_inner(head(stk)), tail(stk)), true, acc)
    } else if (stringp(head(stk)) &&
        (head(stk).len() >= 5) &&
        ((&head(stk)[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:")) {
        xa_air_l_ty_flatten_loop(cons(xa_air_l_strip_opt_pfx(head(stk)), tail(stk)), true, acc)
    } else {
        xa_air_l_ty_flatten_loop(tail(stk), nullable, cons(head(stk), acc))
    }
}

/// Flatten a normalized union or nullable type into `(nullable . member-types)`.
pub fn xa_air_l_ty_flatten(pt: Val) -> Val {
    xa_air_l_ty_flatten_loop(vec![pt], None, None)
}

/// Source-level guard expression for one flattened union member: `1` is a fixnum, a primitive type its own
/// predicate (a `!T` unique annotation guards as its base type), and anything else its struct, ADT, `pvec` or
/// tuple shape check (nil when it has no guard).
pub fn xa_air_l_cmod_member_guard_expr(var_sym: Val, m: Val, cmod: Val) -> Val {
    if (m == 1) {
        vec![sym("__xa_fixp"), var_sym]
    } else if (!stringp(m)) {
        None
    } else {
        let b = if ((m.len() > 1) && (al_at(m, 0) == 33)) {
            (&m[1..m.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            m
        };
        al_or(
            xa_air_l_cmod_prim_guard_expr(var_sym, b),
            || xa_air_l_cmod_struct_guard_nonopt(var_sym, b, cmod)
        )
    }
}

/// Guard expressions of all union members in order, or nil as soon as one member has no synthesizable guard:
/// an unguardable member makes the union unconstrained, so no guard may be emitted for it at all.
pub fn xa_air_l_cmod_or_guard_loop(var_sym: Val, ms: Val, cmod: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else {
        let g = xa_air_l_cmod_member_guard_expr(var_sym, head(ms), cmod);
        if g.is_none() {
            None
        } else {
            xa_air_l_cmod_or_guard_loop(var_sym, tail(ms), cmod, cons(g, acc))
        }
    }
}

/// Synthesize a source-level runtime guard expression for a normalized string type code (`opt:<inner>`,
/// `tup:<N>`, `pvec`, struct or ADT).
pub fn xa_air_l_cmod_str_guard_expr(var_sym: Val, pt: Val, cmod: Val) -> Val {
    if ((pt.len() >= 5) &&
        ((&pt[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:")) {
        let inner = xa_air_l_strip_opt_pfx(pt);
        let ig = al_or(
            xa_air_l_cmod_prim_guard_expr(var_sym, inner),
            || xa_air_l_cmod_struct_guard_nonopt(var_sym, inner, cmod)
        );
        if ig.is_none() {
            None
        } else {
            vec![sym("or"), vec![sym("__xa_b_null"), var_sym], ig]
        }
    } else {
        xa_air_l_cmod_struct_guard_nonopt(var_sym, pt, cmod)
    }
}

/// Synthesize a source-level runtime guard expression validating a struct, ADT, `pvec`, `future`,
/// `tup:<N>`, `opt:<inner>`, `(or ...)` union, or `(opt ...)` nullable value.
pub fn xa_air_l_cmod_struct_guard_expr(var_sym: Val, pt: Val, cmod: Val) -> Val {
    if stringp(pt) {
        xa_air_l_cmod_str_guard_expr(var_sym, pt, cmod)
    } else if (al_truthy(&(xa_air_l_ty_or_p(pt))) || al_truthy(&(xa_air_l_ty_opt_p(pt)))) {
        let fl = xa_air_l_ty_flatten(pt);
        let gs = xa_air_l_cmod_or_guard_loop(var_sym, tail(fl), cmod, None);
        if gs.is_none() {
            None
        } else if head(fl).is_none() {
            if tail(gs).is_none() {
                head(gs)
            } else {
                cons(sym("or"), gs)
            }
        } else {
            cons(sym("or"), cons(vec![sym("__xa_b_null"), var_sym], gs))
        }
    } else {
        None
    }
}

/// Wrap a compiler-module function body in a `let` checking its struct/ADT return guard before returning.
pub fn xa_air_l_cmod_wrap_ret_guard(body: Val, rtype: Val, cmod: Val) -> Val {
    let g = xa_air_l_cmod_struct_guard_expr(sym("__air_ret"), rtype, cmod);
    if g.is_none() {
        body
    } else {
        vec![
            vec![
                sym("let"),
                vec![vec![sym("__air_ret"), xa_air_l_cmod_body_expr(body)]],
                vec![sym("if"), g, sym("__air_ret"), vec![sym("__xa_b_error"), "Runtime type error\n"]]
            ]
        ]
    }
}

/// Check whether any parameter in a compiler-module function signature requires a synthesized struct/ADT/union
/// runtime guard.
pub fn xa_air_l_cmod_has_struct_param_p(ptypes: Val, cmod: Val) -> Val {
    if ptypes.is_none() {
        None
    } else {
        let pt = head(ptypes);
        if (!(xa_air_l_cmod_struct_guard_expr(sym("p"), pt, cmod)).is_none()) {
            true
        } else {
            xa_air_l_cmod_has_struct_param_p(tail(ptypes), cmod)
        }
    }
}

/// Zip parameter symbols with their declared types in reverse order for inside-out guard wrapping.
pub fn xa_air_l_cmod_rev_param_types(params: Vec<Val>, ptypes: Vec<Val>, pacc: Vec<Val>, tacc: Vec<Val>) -> (Vec<Val>, Vec<Val>) {
    if params.is_none() {
        cons(pacc, tacc)
    } else {
        let pt = (if pairp(ptypes) { head(ptypes) } else { 0 });
        let npt = (if pairp(ptypes) { tail(ptypes) } else { None });
        xa_air_l_cmod_rev_param_types(tail(params), npt, cons(head(params), pacc), cons(pt, tacc))
    }
}

/// Wrap a function body in nested `if` runtime struct/ADT parameter guards preserving left-to-right check order.
pub fn xa_air_l_cmod_wrap_param_guards_rev(rparams: Vec<Val>, rptypes: Vec<Val>, body: Vec<Val>, cmod: Val) -> Vec<Val> {
    if (rparams.is_none() || rptypes.is_none()) {
        body
    } else {
        let p = head(rparams);
        let pt = head(rptypes);
        let g0 = xa_air_l_cmod_struct_guard_expr(p, pt, cmod);
        let g = xa_vecn_join_guard(g0, xa_vecn_param_len_guard(p, pt, tail(rparams), tail(rptypes)));
        let nbody = if g.is_none() {
            body
        } else {
            vec![vec![sym("if"), g, xa_air_l_cmod_body_expr(body), vec![sym("__xa_b_error"), "Runtime type error\n"]]]
        };
        xa_air_l_cmod_wrap_param_guards_rev(tail(rparams), tail(rptypes), nbody, cmod)
    }
}

/// The struct/ADT guards are emitted as source calls to `__xa_b_*` aliases and special forms (and bind
/// `__air_ret`/`__air_tag`). A user parameter with one of these names would capture them, so such params
/// are alpha-renamed first.
pub fn xa_air_l_cmod_guard_reserved_names() -> XaAirLStrList {
    vec![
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
}

/// Check whether any parameter name collides with the builtins/temporaries referenced by synthesized
/// struct/ADT guards.
pub fn xa_air_l_cmod_any_reserved_param_p(params: Vec<Val>) -> bool {
    if params.is_none() {
        None
    } else if (symbolp(head(params)) &&
        al_truthy(&(xa_air_l_cmod_in_str_list_p(head(params).to_string(), xa_air_l_cmod_guard_reserved_names())))) {
        true
    } else {
        xa_air_l_cmod_any_reserved_param_p(tail(params))
    }
}

/// Generate fresh `__xa_gp<idx>` alpha-renamed parameter symbols so guard expressions cannot be shadowed
/// by user parameters.
pub fn xa_air_l_cmod_guard_fresh_params(params: Vec<Val>, idx: i64, acc: XaAirLSymList) -> XaAirLSymList {
    if params.is_none() {
        reverse(acc)
    } else {
        xa_air_l_cmod_guard_fresh_params(tail(params), (idx + 1), cons(string_to_symbol(concat("__xa_gp", idx.to_string())), acc))
    }
}

/// Recognize a genuine pre-`-O2` generated `__xa_raw_i64_ref` field accessor (whose i64 result can be a bignum,
/// skipping a fixnum-only return guard).
pub fn xa_air_l_cmod_raw_i64_ref_p(fname: String, body: Vec<Val>, cmod: Val) -> bool {
    let tt = xa_cmod_typtbl(cmod);
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    xa_typ_stypes_has_ri64_ref_p(fname, body, st)
}

/// Recognize a genuine pre-`-O2` generated raw-i64-struct constructor or single-field `vec-set` updater whose `i64`
/// parameters accept bignums within 64-bit range.
pub fn xa_air_l_cmod_raw_i64_ctor_p(fname: String, rtype: Val, body: Val, cmod: Val) -> Val {
    if (xa_typ_struct_all_i64_p(rtype, cmod)).is_none() {
        None
    } else {
        let tt = xa_cmod_typtbl(cmod);
        let st = (if tt.is_none() { None } else { head(tail(tt)) });
        xa_typ_stypes_has_ri64_ctor_p(fname, body, st)
    }
}

/// Map a compiler-module type code (`1` -> `i64`, primitive type string) to a scalar AIR guard name,
/// excluding `any`/`bool`/struct/ADT/`pvec`/`tup:`/`opt:`/length-indexed types (`future` uses scalar `h.check`).
pub fn xa_air_l_cmod_type_sym_name(tc: Val, allowbig: Val) -> Val {
    if (al_truthy(&(allowbig)) && (tc == 1)) {
        None
    } else if (tc.is_none() || (tc == 0) || (tc == "bool") || (tc == "pvec")) {
        None
    } else if (tc == 1) {
        "i64"
    } else if (!xa_air_l_vn_spec(tc).is_none()) {
        None
    } else if al_truthy(&(xa_sym_lit_p(tc))) {
        None
    } else if stringp(tc) {
        if (((tc.len() >= 7) &&
                ((&tc[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "struct:")) ||
            ((tc.len() >= 4) &&
                ((&tc[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "adt:")) ||
            ((tc.len() >= 5) &&
                ((&tc[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "tup:")) ||
            ((tc.len() >= 5) &&
                ((&tc[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:"))) {
            None
        } else {
            tc
        }
    } else {
        None
    }
}

/// Map a type string (stripping any leading `!`) to its canonical AIR guard kind.
pub fn xa_air_l_cmod_guard_kind_str(s: Val) -> Val {
    if ((s.len() > 1) && (al_at(s, 0) == 33)) {
        xa_air_l_guard_kind_sym((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        xa_air_l_guard_kind_sym(s)
    }
}

/// Validate compiler-module function parameters and pair each name with its scalar AIR guard kind.
pub fn xa_air_l_cmod_collect_params(ps: Val, ptypes: Val, allowbig: Val, seen: Val, raws_rev: Val) -> Val {
    if ps.is_none() {
        xa_air_ok(cons(reverse(raws_rev), seen))
    } else {
        let p = head(ps);
        if (!symbolp(p)) {
            xa_air_err("air-lower: malformed parameter")
        } else {
            let nm = xa_air_l_var_sym_str(p);
            if nm.is_none() {
                xa_air_err("air-lower: invalid parameter name")
            } else if al_truthy(&(xa_sb_has_p(nm, seen))) {
                xa_air_err(concat("air-lower: duplicate parameter ", nm))
            } else {
                let pt = (if pairp(ptypes) { head(ptypes) } else { 0 });
                let npt = (if pairp(ptypes) { tail(ptypes) } else { None });
                let ts = xa_air_l_cmod_type_sym_name(pt, allowbig);
                let gk = (if ts.is_none() { None } else { xa_air_l_cmod_guard_kind_str(ts) });
                xa_air_l_cmod_collect_params(tail(ps), npt, allowbig, xa_sb_put(nm, true, seen), cons(cons(nm, gk), raws_rev))
            }
        }
    }
}

/// Convert a compiler-module function's list of declared capability strings into an AIR capability bitmask.
pub fn xa_air_l_cmod_caps_mask(dcaps: Val, mask: Val) -> Val {
    if dcaps.is_none() {
        xa_air_ok(mask)
    } else {
        let raw = head(dcaps);
        let low = string_downcase(raw);
        let bit = xa_air_cap_bit(low);
        if (low == "pure") {
            xa_air_err("air-lower: !pure is removed; functions are pure by default")
        } else if (bit == 0) {
            xa_air_err(concat("air-lower: unknown capability !", raw))
        } else {
            xa_air_l_cmod_caps_mask(tail(dcaps), (mask | bit))
        }
    }
}

/// Build a non-optional structured return-guard descriptor for structs, `pvec`, `future`, `tup:<N>`, the
/// Wave-T9B length-indexed vector descriptors, or ADTs.
pub fn xa_air_l_cmod_struct_ret_guard_nonopt(pt: Val, cmod: Val) -> Val {
    if (!stringp(pt)) {
        None
    } else if (pt == "pvec") {
        vec![sym("pvec")]
    } else if (pt == "future") {
        "future"
    } else if (!xa_air_l_vn_spec(pt).is_none()) {
        let sp = xa_air_l_vn_spec(pt);
        if (head(sp) == "vec") {
            vec![sym("tup"), tail(sp)]
        } else if tail(sp).is_none() {
            xa_air_l_cmod_guard_kind_str(head(sp))
        } else {
            vec![sym("tvec"), head(sp), tail(sp)]
        }
    } else if ((pt.len() >= 5) &&
        ((&pt[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "tup:")) {
        let n = xa_air_l_parse_uint((&pt[4..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if n.is_none() {
            None
        } else {
            vec![sym("tup"), n]
        }
    } else {
        let nf = xa_typ_struct_nf(pt, cmod);
        if numberp(nf) {
            let tsym = xa_air_l_cmod_tag_sym_name(pt);
            if (al_truthy(&(xa_typ_struct_all_f64_p(pt, cmod))) && (nf >= 1)) {
                vec![sym("raw-f64-struct"), nf, tsym]
            } else if (al_truthy(&(xa_typ_struct_all_i64_p(pt, cmod))) && (nf >= 1)) {
                vec![sym("raw-i64-struct"), nf, tsym]
            } else {
                vec![sym("struct"), nf, tsym]
            }
        } else if ((!(xa_typ_data_rec(pt, cmod)).is_none()) ||
            ((pt.len() >= 4) &&
                ((&pt[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "adt:"))) {
            let dpt = if ((pt.len() >= 4) &&
                    ((&pt[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "adt:")) {
                concat("data:", (&pt[4..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            } else {
                pt
            };
            let drec = xa_typ_data_rec(dpt, cmod);
            if drec.is_none() {
                None
            } else {
                vec![sym("adt"), head(drec), xa_list_len(nth(1, drec))]
            }
        } else {
            None
        }
    }
}

/// Structured guard descriptor for one flattened union member: a scalar AIR kind name, or the composite
/// descriptor of a struct, ADT, `pvec` or tuple member (nil when the member has no runtime guard).
pub fn xa_air_l_cmod_member_ret_guard(m: Val, cmod: Val) -> Val {
    if (m == 1) {
        "fix"
    } else if (!stringp(m)) {
        None
    } else {
        al_or(xa_air_l_cmod_struct_ret_guard_nonopt(m, cmod), || xa_air_l_cmod_guard_kind_str(m))
    }
}

/// Member descriptors of a union in order, or nil as soon as one member has no guard (which leaves the union
/// unconstrained, so no guard may be emitted for it).
pub fn xa_air_l_cmod_or_ret_guard_loop(ms: Val, cmod: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else {
        let d = xa_air_l_cmod_member_ret_guard(head(ms), cmod);
        if d.is_none() {
            None
        } else {
            xa_air_l_cmod_or_ret_guard_loop(tail(ms), cmod, cons(d, acc))
        }
    }
}

/// Build a structured return-guard descriptor for a struct, `pvec`, `future`, `tup:<N>`, `opt:<inner>`, ADT,
/// `(or ...)` union, or `(opt ...)` nullable return type.
pub fn xa_air_l_cmod_struct_ret_guard(pt: Val, cmod: Val) -> Val {
    if (al_truthy(&(xa_air_l_ty_or_p(pt))) || al_truthy(&(xa_air_l_ty_opt_p(pt)))) {
        let fl = xa_air_l_ty_flatten(pt);
        let ds = xa_air_l_cmod_or_ret_guard_loop(tail(fl), cmod, None);
        if ds.is_none() {
            None
        } else if head(fl).is_none() {
            if tail(ds).is_none() {
                head(ds)
            } else {
                cons(sym("or"), ds)
            }
        } else {
            vec![sym("opt"), (if tail(ds).is_none() { head(ds) } else { cons(sym("or"), ds) })]
        }
    } else if (!stringp(pt)) {
        None
    } else if ((pt.len() >= 5) &&
        ((&pt[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:")) {
        let inner = xa_air_l_strip_opt_pfx(pt);
        let ig = al_or(xa_air_l_cmod_struct_ret_guard_nonopt(inner, cmod), || xa_air_l_guard_kind_sym(inner));
        if ig.is_none() {
            None
        } else {
            vec![sym("opt"), ig]
        }
    } else {
        xa_air_l_cmod_struct_ret_guard_nonopt(pt, cmod)
    }
}

/// Convert one compiled-module (`cmod`) function record into an AIR-lowerable def record with struct/ADT
/// guards, tracing, and caps.
pub fn xa_air_l_cmod_build_def(fname: Val, frec: Val, cmod: Val, ftypes: Val, fncaps: Val, tfn: Val) -> Val {
    if (fname == "xa-std-lparen") {
        xa_air_ok(vec!["xa-std-lparen", None, 1, 0, vec![xa_std_lparen()], None, None, None, None, None])
    } else if (fname == "xa-std-rparen") {
        xa_air_ok(vec!["xa-std-rparen", None, 1, 0, vec![xa_std_rparen()], None, None, None, None, None])
    } else {
        let oparams0 = nth(2, frec);
        let body0 = nth(3, frec);
        let obody1 = (if body0.is_none() { vec![None] } else { body0 });
        let fthit = (if ftypes.is_none() { None } else { xa_sb_get(fname, ftypes) });
        let ptypes = (if fthit.is_none() { None } else { head(tail(fthit)) });
        let rtype = (if fthit.is_none() { 0 } else { tail(tail(fthit)) });
        let sguard = xa_air_l_cmod_struct_ret_guard(rtype, cmod);
        let symret = if sguard.is_none() {
            xa_air_l_cmod_struct_guard_expr(sym("__air_ret"), rtype, cmod)
        } else {
            None
        };
        let guard_p = (if (!symret.is_none()) { true } else { xa_air_l_cmod_has_struct_param_p(ptypes, cmod) });
        let rename_p = (if al_truthy(&(guard_p)) { xa_air_l_cmod_any_reserved_param_p(oparams0) } else { None });
        let params0 = if al_truthy(&(rename_p)) {
            xa_air_l_cmod_guard_fresh_params(oparams0, 0, None)
        } else {
            oparams0
        };
        let body1 = if al_truthy(&(rename_p)) {
            vec![cons(sym("let"), cons(xa_trace_param_bnds(oparams0, params0, None), obody1))]
        } else {
            obody1
        };
        let traced_p = (if (!tfn.is_none()) { xa_trace_matches_p(tfn, fname) } else { None });
        let tr = if al_truthy(&(traced_p)) {
            xa_maybe_trace_fn(fname, params0, body1, cmod)
        } else {
            cons(params0, body1)
        };
        let use_params = head(tr);
        let body3 = tail(tr);
        let body3r = xa_vecn_wrap_ret_guards(body3, rtype, symret, use_params, ptypes, cmod);
        let body4 = if (!al_truthy(&(guard_p))) {
            body3r
        } else {
            {
                let rp = xa_air_l_cmod_rev_param_types(use_params, ptypes, None, None);
                xa_air_l_cmod_wrap_param_guards_rev(head(rp), tail(rp), body3r, cmod)
            }
        };
        let body = xa_air_l_strip_contracts(body4);
        let allowbig = xa_air_l_cmod_raw_i64_ctor_p(fname, rtype, obody1, cmod);
        let pr = xa_air_l_cmod_collect_params(use_params, ptypes, allowbig, HashMap::new(), None);
        if al_truthy(&(xa_air_err_p(pr))) {
            pr
        } else if (xa_list_len(use_params) > 1030) {
            xa_air_err(concat("air-lower: Too many function parameters (max 1030) in ", fname))
        } else if body.is_none() {
            xa_air_err(concat("air-lower: empty body in ", fname))
        } else {
            let chit = (if fncaps.is_none() { None } else { xa_sb_get(fname, fncaps) });
            let cspec = (if (chit.is_none() || tail(chit).is_none()) { None } else { tail(chit) });
            let dcaps0 = (if cspec.is_none() { None } else { head(cspec) });
            let need_io = if (!tfn.is_none()) {
                (if al_truthy(&(traced_p)) { traced_p } else { (!al_truthy(&(xa_trace_std_helper_p(fname)))) })
            } else {
                None
            };
            let dcaps = if (al_truthy(&(need_io)) && (xa_air_l_cmod_in_str_list_p("io", dcaps0)).is_none()) {
                cons("io", dcaps0)
            } else {
                dcaps0
            };
            let cr = (if dcaps.is_none() { xa_air_ok(0) } else { xa_air_l_cmod_caps_mask(dcaps, 0) });
            if al_truthy(&(xa_air_err_p(cr))) {
                cr
            } else {
                let pinfo = xa_air_l_finalize_params_loop(head(tail(pr)), tail(tail(pr)), 0, None, None, None);
                let rsym_str = (if (!sguard.is_none()) { None } else { (if ((rtype == 1) && al_truthy(&(xa_air_l_cmod_raw_i64_ref_p(fname, obody1, cmod)))) { None } else { (if (((rtype == 0) ||
                        (rtype == "bool") ||
                        al_truthy(&(xa_air_l_ty_or_p(rtype))) ||
                        al_truthy(&(xa_air_l_ty_opt_p(rtype)))) &&
                    (xa_cmod_declared_retcnt(fname, cmod) == 1)) { "any" } else { xa_air_l_cmod_type_sym_name(rtype, None) }) }) });
                let has_ret = ((!sguard.is_none()) || (!rsym_str.is_none()));
                let rgk = (if (!sguard.is_none()) { sguard } else { (if al_truthy(&(has_ret)) { xa_air_l_cmod_guard_kind_str(rsym_str) } else { None }) });
                let rguards = (if rgk.is_none() { None } else { vec![rgk] });
                let fbip_pn = if al_truthy(&(xa_cmod_o2_p(cmod))) {
                    xa_air_l_cmod_fbip_pnames_loop(fname, nth(2, pinfo), cmod, None, None)
                } else {
                    None
                };
                let kst = xa_append_fast(
                    if al_truthy(&(guard_p)) {
                        xa_air_l_cmod_raw_struct_params(use_params, ptypes, cmod, None)
                    } else {
                        None
                    },
                    xa_air_l_cmod_uniq_params(fname, use_params, cmod)
                );
                let sgi = if (al_truthy(&(guard_p)) && (!al_truthy(&(traced_p)))) {
                    vec![body3r, use_params, ptypes, xa_air_l_cmod_param_descs(use_params, ptypes, cmod, None)]
                } else {
                    None
                };
                xa_air_ok(
                    vec![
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
            }
        }
    }
}

/// Unique (`!T`) parameters `(pname uniq base)` of a definition from the uniqueness table (whose checker guarantees
/// affine use), for in-place updates (`xa-air-l-fbip-upd-lbl`).
pub fn xa_air_l_cmod_uniq_params(fname: Val, params: Val, cmod: Val) -> Val {
    let uhit = xa_uq_utbl_get(fname, xa_cmod_utbl(cmod));
    if (uhit.is_none() || (!pairp(tail(uhit)))) {
        None
    } else {
        xa_air_l_cmod_uniq_params_loop(params, head(tail(uhit)), None)
    }
}

/// Zip parameter names with their unique container kinds.
pub fn xa_air_l_cmod_uniq_params_loop(params: Val, puniqs: Val, acc: Val) -> Val {
    if (params.is_none() || (!pairp(puniqs))) {
        reverse(acc)
    } else {
        let pn = (if symbolp(head(params)) { symbol_to_string(head(params)) } else { head(params) });
        xa_air_l_cmod_uniq_params_loop(tail(params), tail(puniqs), if (stringp(pn) && stringp(head(puniqs))) {
            cons(vec![pn, sym("uniq"), head(puniqs)], acc)
        } else {
            acc
        })
    }
}

/// Struct guard descriptor (`xa-air-l-cmod-struct-ret-guard`) of each parameter's type, nil for the unguarded ones.
pub fn xa_air_l_cmod_param_descs(params: Val, ptypes: Val, cmod: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        xa_air_l_cmod_param_descs(tail(params), (if pairp(ptypes) { tail(ptypes) } else { None }), cmod, cons((if pairp(ptypes) { xa_air_l_cmod_struct_ret_guard(head(ptypes), cmod) } else { None }), acc))
    }
}

/// Raw f64/i64 struct parameters `(pname sub nf)` of a definition: each one's struct guard wraps the whole body, so its
/// fields can be read unchecked inside it (see `xa-air-l-known-raw-struct-nf`).
pub fn xa_air_l_cmod_raw_struct_params(params: Val, ptypes: Val, cmod: Val, acc: Val) -> Val {
    if (params.is_none() || (!pairp(ptypes))) {
        reverse(acc)
    } else {
        let d = xa_air_l_cmod_struct_ret_guard(head(ptypes), cmod);
        let pn = (if symbolp(head(params)) { symbol_to_string(head(params)) } else { head(params) });
        xa_air_l_cmod_raw_struct_params(tail(params), tail(ptypes), cmod, (if (!(pairp(d) && stringp(pn))) { acc } else { (if al_eq(head(d), sym("raw-f64-struct")) { cons(vec![pn, 120, nth(1, d)], acc) } else { (if al_eq(head(d), sym("raw-i64-struct")) { cons(vec![pn, 152, nth(1, d)], acc) } else { acc }) }) }))
    }
}

/// Iterate over a compiler module's ordered function names to build normalized AIR def records and
/// signature entries.
pub fn xa_air_l_cmod_scan_defs_loop(names: Val, funs: Val, cmod: Val, ftypes: Val, fncaps: Val, tfn: Val, fn_sigs: Val, defs_rev: Val) -> Val {
    if names.is_none() {
        xa_air_ok(cons(fn_sigs, defs_rev))
    } else {
        let fname = head(names);
        let fhit = xa_sb_get(fname, funs);
        if fhit.is_none() {
            xa_air_l_cmod_scan_defs_loop(tail(names), funs, cmod, ftypes, fncaps, tfn, fn_sigs, defs_rev)
        } else if al_truthy(&(xa_sb_has_p(fname, fn_sigs))) {
            xa_air_err(concat("air-lower: duplicate function ", fname))
        } else {
            let dr = xa_air_l_cmod_build_def(fname, tail(fhit), cmod, ftypes, fncaps, tfn);
            if al_truthy(&(xa_air_err_p(dr))) {
                dr
            } else {
                let d = tail(dr);
                let nsigs = xa_sb_put(fname, vec![xa_list_len(nth(1, d)), nth(2, d), nth(3, d), nth(7, d)], fn_sigs);
                xa_air_l_cmod_scan_defs_loop(tail(names), funs, cmod, ftypes, fncaps, tfn, nsigs, cons(d, defs_rev))
            }
        }
    }
}

/// Parse keyword-style `cmod` lowering options (`mod-name`, `pure-clo`, `ext-sigs`) from a property list.
pub fn xa_air_l_cmod_parse_plist(xs: Val, mn: Val, pc: Val, es: Val) -> Val {
    if (xs.is_none() || tail(xs).is_none()) {
        vec![mn, pc, es]
    } else {
        let k = string_downcase(head(xs).to_string());
        let v = head(tail(xs));
        if ((k == "mod-name") || (k == ":mod-name")) {
            xa_air_l_cmod_parse_plist(tail(tail(xs)), (if stringp(v) { v } else { mn }), pc, es)
        } else if ((k == "pure-clo") ||
            (k == ":pure-clo") ||
            (k == "pure-clo-verified") ||
            (k == ":pure-clo-verified")) {
            xa_air_l_cmod_parse_plist(tail(tail(xs)), mn, v, es)
        } else if ((k == "ext-sigs") || (k == ":ext-sigs")) {
            xa_air_l_cmod_parse_plist(tail(tail(xs)), mn, pc, v)
        } else {
            xa_air_l_cmod_parse_plist(tail(tail(xs)), mn, pc, es)
        }
    }
}

/// Normalize flexible `cmod` lowering options (nil, bool, map, plist, or positional list) into `(mod-name
/// pure-clo ext-sigs)`.
pub fn xa_air_l_cmod_parse_opts(opts: Val) -> Val {
    if opts.is_none() {
        vec!["module", None, None]
    } else if al_eq(opts, true) {
        vec!["module", true, None]
    } else if mapp(opts) {
        let mn = opts.get("mod-name");
        vec![(if stringp(mn) { mn } else { "module" }), opts.get("pure-clo"), opts.get("ext-sigs")]
    } else if pairp(opts) {
        if symbolp(head(opts)) {
            xa_air_l_cmod_parse_plist(opts, "module", None, None)
        } else {
            let mn = nth(0, opts);
            vec![
                (if stringp(mn) { mn } else { "module" }),
                (if pairp(tail(opts)) { nth(1, opts) } else { None }),
                (if (pairp(tail(opts)) && pairp(tail(tail(opts)))) { nth(2, opts) } else { None })
            ]
        }
    } else {
        vec!["module", (!opts.is_none()), None]
    }
}

/// True for the kinds a `list` guard accepts (`pair`, `nil`, or the `list` union itself).
pub fn xa_air_l_cw_list_k_p(k: Val) -> Val {
    ((k == "pair") || ((k == "nil") || (k == "list")))
}

/// True for the kinds a `number` guard accepts (fixnum, bigint, boxed `f64`, or the `number` union itself).
pub fn xa_air_l_cw_num_k_p(k: Val) -> Val {
    ((k == "fix") || ((k == "bigint") || ((k == "f64") || (k == "number"))))
}

/// True for a struct/tuple kind: `(S . desc)` for a value passing guard descriptor `desc` (`(raw-f64-struct nf tag)`,
/// `(raw-i64-struct nf tag)`, `(struct nf tag)`, `(adt base nvars)`, `(pvec)`, or `(tup n)`), or `(R lo hi [len])`
/// for a plain vector whose slot 0 is a fixnum ADT tag in `[lo, hi]` with optional exact length `len`.
pub fn xa_air_l_cw_st_p(k: Val) -> Val {
    (pairp(k) && (al_eq(head(k), sym("s")) || al_eq(head(k), sym("r"))))
}

/// True for an optional nullable kind `(O . inner)`.
pub fn xa_air_l_cw_opt_p(k: Val) -> Val {
    (pairp(k) && al_eq(head(k), sym("o")))
}

/// Exact plain boxed vector (subtag 104) length of a struct/tuple kind, or nil when unknown or raw-struct.
pub fn xa_air_l_cw_st_plain_len(k: Val) -> Val {
    if (!al_truthy(&(xa_air_l_cw_st_p(k)))) {
        None
    } else if al_eq(head(k), sym("s")) {
        let t1 = nth(1, k);
        if al_eq(t1, sym("tup")) {
            nth(2, k)
        } else if al_eq(t1, sym("struct")) {
            al_wrap((nth(2, k) + 1))
        } else if al_eq(t1, sym("pvec")) {
            5
        } else {
            None
        }
    } else if (xa_list_len(k) > 3) {
        nth(3, k)
    } else {
        None
    }
}

/// AIR kind every value of struct/tuple kind `k` has: raw structs and length-indexed typed vectors keep their
/// own subtag kind, the others are plain vectors.
pub fn xa_air_l_cw_st_base(k: Val) -> Val {
    if (al_eq(head(k), sym("s")) && al_eq(nth(1, k), sym("raw-f64-struct"))) {
        "raw-f64-struct"
    } else if (al_eq(head(k), sym("s")) && al_eq(nth(1, k), sym("raw-i64-struct"))) {
        "raw-i64-struct"
    } else if (al_eq(head(k), sym("s")) && al_eq(nth(1, k), sym("tvec"))) {
        nth(2, k)
    } else {
        "vec"
    }
}

/// Closed-world kind of a non-optional structured guard descriptor (`struct`, `raw-*`, `adt`, `pvec`, `tup`,
/// `tvec`), else `'none`. A `(or ...)` union admits values of several kinds at once, so it is deliberately
/// unknown here: no caller may read one concrete kind out of it, and no guard of it is ever proven redundant.
pub fn xa_air_l_cw_desc_kind_nonopt(d: Val) -> Val {
    if stringp(d) {
        d
    } else if al_truthy(&(xa_air_l_gk_or_p(d))) {
        sym("none")
    } else if (pairp(d) &&
        (al_eq(head(d), sym("raw-f64-struct")) ||
            al_eq(head(d), sym("raw-i64-struct")) ||
            al_eq(head(d), sym("struct")) ||
            al_eq(head(d), sym("adt")) ||
            al_eq(head(d), sym("pvec")) ||
            al_eq(head(d), sym("tup")) ||
            al_eq(head(d), sym("tvec")))) {
        cons(sym("s"), d)
    } else {
        sym("none")
    }
}

/// Closed-world kind of a structured guard descriptor (`struct`, `raw-*`, `adt`, `pvec`, `tup`, `tvec`, `opt`),
/// else `'none`.
pub fn xa_air_l_cw_desc_kind(d: Val) -> Val {
    if (pairp(d) && al_eq(head(d), sym("opt"))) {
        let ik = xa_air_l_cw_desc_kind_nonopt(xa_air_l_gk_opt_inner(d));
        if (al_eq(ik, sym("none")) || (ik == "nil")) {
            sym("none")
        } else {
            cons(sym("o"), ik)
        }
    } else {
        xa_air_l_cw_desc_kind_nonopt(d)
    }
}

/// True when every value of struct/tuple kind `k` passes the guard of struct/tuple kind `g`: equal kinds, an ADT tag
/// range inside `[base, base + nvars)`, or a plain-vec kind with exact length matching `(S tup n)`.
pub fn xa_air_l_cw_st_sat_p(k: Val, g: Val) -> Val {
    if (k == g) {
        true
    } else if (pairp(k) &&
        al_eq(head(k), sym("r")) &&
        al_eq(head(g), sym("s")) &&
        al_eq(nth(1, g), sym("adt"))) {
        ((nth(1, k) >= nth(2, g)) && (nth(2, k) < (nth(2, g) + nth(3, g))))
    } else if (al_eq(head(g), sym("s")) && al_eq(nth(1, g), sym("tup"))) {
        let kl = xa_air_l_cw_st_plain_len(k);
        (numberp(kl) && (kl == nth(2, g)))
    } else {
        None
    }
}

/// Join of two struct/tuple kinds: equal kind, hull of two ADT tag ranges (preserving equal length), ADT guard covering
/// a range, common exact plain-vec length `(S tup n)`, else join of their AIR kinds.
pub fn xa_air_l_cw_st_join(a: Val, b: Val) -> Val {
    if (a == b) {
        a
    } else if (al_eq(head(a), sym("r")) && al_eq(head(b), sym("r"))) {
        let la = xa_air_l_cw_st_plain_len(a);
        let lb = xa_air_l_cw_st_plain_len(b);
        let lo = (if (nth(1, a) < nth(1, b)) { nth(1, a) } else { nth(1, b) });
        let hi = (if (nth(2, a) > nth(2, b)) { nth(2, a) } else { nth(2, b) });
        if (numberp(la) && (la == lb)) {
            vec![sym("r"), lo, hi, la]
        } else {
            vec![sym("r"), lo, hi]
        }
    } else if (al_eq(head(a), sym("r")) &&
        al_eq(head(b), sym("s")) &&
        al_truthy(&(xa_air_l_cw_st_sat_p(a, b)))) {
        b
    } else if (al_eq(head(b), sym("r")) &&
        al_eq(head(a), sym("s")) &&
        al_truthy(&(xa_air_l_cw_st_sat_p(b, a)))) {
        a
    } else {
        let la = xa_air_l_cw_st_plain_len(a);
        let lb = xa_air_l_cw_st_plain_len(b);
        if (numberp(la) && (la == lb)) {
            vec![sym("s"), sym("tup"), la]
        } else {
            xa_air_l_cw_join(xa_air_l_cw_st_base(a), xa_air_l_cw_st_base(b))
        }
    }
}

/// True for the members of the AIR `vec` family a `vec` guard accepts (plain vectors, raw f64/i64 structs and the
/// struct kinds). A length-indexed typed vector (`(S tvec "f64-vec" N)`) is NOT one: `f64-vec` .. `u8-vec` carry
/// their own header subtags and fail a plain `vec` check.
pub fn xa_air_l_cw_vec_k_p(k: Val) -> Val {
    if (k == "vec") {
        true
    } else {
        if (k == "raw-f64-struct") {
            true
        } else {
            if (k == "raw-i64-struct") {
                true
            } else {
                if al_truthy(&(xa_air_l_cw_st_p(k))) {
                    (!(al_eq(head(k), sym("s")) && al_eq(nth(1, k), sym("tvec"))))
                } else {
                    None
                }
            }
        }
    }
}

/// True for a multiple-value kind `(mv k0 k1 ...)`.
pub fn xa_air_l_cw_mv_p(k: Val) -> Val {
    (pairp(k) && al_eq(head(k), sym("mv")))
}

/// Single-value view of a kind: slot 0 of a multiple-value kind (`nil` for zero values), else the kind itself.
pub fn xa_air_l_cw_k1(k: Val) -> Val {
    if (!al_truthy(&(xa_air_l_cw_mv_p(k)))) {
        k
    } else if pairp(tail(k)) {
        nth(1, k)
    } else {
        "nil"
    }
}

/// Non-nil projection of a single-value kind (used for short-circuiting non-final `or` operands).
pub fn xa_air_l_cw_nonnil(k: Val) -> Val {
    let k1 = xa_air_l_cw_k1(k);
    if (k1 == "nil") {
        sym("bot")
    } else if al_truthy(&(xa_air_l_cw_opt_p(k1))) {
        tail(k1)
    } else if (k1 == "list") {
        "pair"
    } else {
        k1
    }
}

/// Slotwise join of two multiple-value slot lists; a slot only one side has becomes `'none` (it may be padded).
pub fn xa_air_l_cw_join_slots(as_: Val, bs: Val, acc: Val) -> Val {
    if (as_.is_none() && bs.is_none()) {
        cons(sym("mv"), reverse(acc))
    } else if (as_.is_none() || bs.is_none()) {
        xa_air_l_cw_join_slots((if pairp(as_) { tail(as_) } else { None }), (if pairp(bs) { tail(bs) } else { None }), cons(sym("none"), acc))
    } else {
        xa_air_l_cw_join_slots(tail(as_), tail(bs), cons(xa_air_l_cw_join(head(as_), head(bs)), acc))
    }
}

/// Wrap a non-nil joined kind into `(O . j)` unless it is already unknown, multi-value, `nil`, or `list`.
pub fn xa_air_l_cw_wrap_opt(j: Val) -> Val {
    if (al_eq(j, sym("none")) || al_truthy(&(xa_air_l_cw_mv_p(j)))) {
        sym("none")
    } else if al_eq(j, sym("bot")) {
        "nil"
    } else if ((j == "nil") || (j == "list") || al_truthy(&(xa_air_l_cw_opt_p(j)))) {
        j
    } else if (j == "pair") {
        "list"
    } else {
        cons(sym("o"), j)
    }
}

/// Least upper bound of two non-optional, non-nil, single-value closed-world kinds.
pub fn xa_air_l_cw_join_nonopt(a: Val, b: Val) -> Val {
    if al_eq(a, sym("bot")) {
        b
    } else if al_eq(b, sym("bot")) {
        a
    } else if (al_eq(a, sym("none")) || al_eq(b, sym("none"))) {
        sym("none")
    } else if (a == b) {
        a
    } else if (al_truthy(&(xa_air_l_cw_st_p(a))) && al_truthy(&(xa_air_l_cw_st_p(b)))) {
        xa_air_l_cw_st_join(a, b)
    } else if al_truthy(&(xa_air_l_cw_st_p(a))) {
        if stringp(b) {
            xa_air_l_cw_join_nonopt(xa_air_l_cw_st_base(a), b)
        } else {
            sym("none")
        }
    } else if al_truthy(&(xa_air_l_cw_st_p(b))) {
        if stringp(a) {
            xa_air_l_cw_join_nonopt(a, xa_air_l_cw_st_base(b))
        } else {
            sym("none")
        }
    } else if ((!stringp(a)) || (!stringp(b))) {
        sym("none")
    } else if (al_truthy(&(xa_air_l_cw_list_k_p(a))) && al_truthy(&(xa_air_l_cw_list_k_p(b)))) {
        "list"
    } else if (al_truthy(&(xa_air_l_cw_num_k_p(a))) && al_truthy(&(xa_air_l_cw_num_k_p(b)))) {
        "number"
    } else if (al_truthy(&(xa_air_l_cw_vec_k_p(a))) && al_truthy(&(xa_air_l_cw_vec_k_p(b)))) {
        "vec"
    } else {
        sym("none")
    }
}

/// Least upper bound of two closed-world kinds: `'bot` is the identity, `'none` absorbs, multiple-value kinds join
/// slotwise (a single value counting as one slot), `nil` joins with concrete kinds to `(O . k)` (or `list` for `pair`),
/// and mixed list, number or vec family kinds widen to their AIR union.
pub fn xa_air_l_cw_join(a: Val, b: Val) -> Val {
    if al_eq(a, sym("bot")) {
        b
    } else if al_eq(b, sym("bot")) {
        a
    } else if (al_eq(a, sym("none")) || al_eq(b, sym("none"))) {
        sym("none")
    } else if (al_truthy(&(xa_air_l_cw_mv_p(a))) || al_truthy(&(xa_air_l_cw_mv_p(b)))) {
        xa_air_l_cw_join_slots((if al_truthy(&(xa_air_l_cw_mv_p(a))) { tail(a) } else { vec![a] }), (if al_truthy(&(xa_air_l_cw_mv_p(b))) { tail(b) } else { vec![b] }), None)
    } else if (a == b) {
        a
    } else if (a == "nil") {
        xa_air_l_cw_wrap_opt(b)
    } else if (b == "nil") {
        xa_air_l_cw_wrap_opt(a)
    } else if (al_truthy(&(xa_air_l_cw_opt_p(a))) && al_truthy(&(xa_air_l_cw_opt_p(b)))) {
        xa_air_l_cw_wrap_opt(xa_air_l_cw_join_nonopt(tail(a), tail(b)))
    } else if al_truthy(&(xa_air_l_cw_opt_p(a))) {
        xa_air_l_cw_wrap_opt(xa_air_l_cw_join_nonopt(tail(a), b))
    } else if al_truthy(&(xa_air_l_cw_opt_p(b))) {
        xa_air_l_cw_wrap_opt(xa_air_l_cw_join_nonopt(a, tail(b)))
    } else {
        xa_air_l_cw_join_nonopt(a, b)
    }
}

/// True when every value of kind `k` passes the runtime check of guard kind `g`: an `h.check` kind, a struct/tuple
/// guard kind, or an optional `(O . inner)` guard kind (`'bot` passes vacuously).
pub fn xa_air_l_cw_sat_p(k: Val, g: Val) -> Val {
    if al_eq(k, sym("bot")) {
        true
    } else if al_truthy(&(xa_air_l_cw_opt_p(g))) {
        if (k == "nil") {
            true
        } else if al_truthy(&(xa_air_l_cw_opt_p(k))) {
            xa_air_l_cw_sat_p(tail(k), tail(g))
        } else {
            xa_air_l_cw_sat_p(k, tail(g))
        }
    } else if al_truthy(&(xa_air_l_cw_opt_p(k))) {
        (if (g == "list") { xa_air_l_cw_sat_p(tail(k), "list") } else { None })
    } else if al_truthy(&(xa_air_l_cw_st_p(g))) {
        xa_air_l_cw_st_sat_p(k, g)
    } else if (al_truthy(&(xa_air_l_cw_st_p(k))) && stringp(g)) {
        xa_air_l_cw_sat_p(xa_air_l_cw_st_base(k), g)
    } else if ((!stringp(k)) || (!stringp(g))) {
        None
    } else if (k == g) {
        true
    } else if (g == "list") {
        xa_air_l_cw_list_k_p(k)
    } else if (g == "int") {
        xa_air_l_int_kind_p(k)
    } else if (g == "number") {
        xa_air_l_cw_num_k_p(k)
    } else if (g == "vec") {
        xa_air_l_cw_vec_k_p(k)
    } else {
        None
    }
}

/// Runtime kind of a quoted or self-evaluating datum (quoted vectors are plain subtag-104 tuples of known length).
/// A quoted vector literal reaches the walk as the reader's `(__xa_vec_lit e ...)` marker list, never as a `vecp`,
/// so it must be classified as a tuple before the `pairp` arm (matching `xa-air-l-emit-quoted`); misreading it as
/// `"pair"` would elide a `pair` guard on a value that is really a boxed vector.
pub fn xa_air_l_cw_datum_kind(d: Val) -> Val {
    if d.is_none() {
        "nil"
    } else if f64p(d) {
        "f64"
    } else if numberp(d) {
        if al_truthy(&(xa_air_l_fixnum_fits(d))) {
            "fix"
        } else {
            "bigint"
        }
    } else if stringp(d) {
        "string"
    } else if symbolp(d) {
        "symbol"
    } else if (al_truthy(&(xa_air_l_vec_lit_head_p(d))) && al_truthy(&(xa_air_proper_list_p(d)))) {
        vec![sym("s"), sym("tup"), xa_list_len(tail(d))]
    } else if pairp(d) {
        "pair"
    } else if vecp(d) {
        vec![sym("s"), sym("tup"), d.len()]
    } else {
        sym("none")
    }
}

/// Kind proven by an AIR result fact (`fix`, `(kind K)` or `(tag 7)`), else `'none`.
pub fn xa_air_l_cw_fact_kind(f: Val) -> Val {
    if (f == "fix") {
        "fix"
    } else if (pairp(f) && (head(f) == "kind") && pairp(tail(f)) && stringp(nth(1, f))) {
        nth(1, f)
    } else if (pairp(f) && (head(f) == "tag") && pairp(tail(f)) && (nth(1, f) == 7)) {
        "nil"
    } else {
        sym("none")
    }
}

/// Result kind of builtin `bn` applied to argument kinds `kinds` (`argc` of them): the AIR-H proven result fact of the
/// op or runtime routine `xa-air-l-plan-builtin-opts` lowers it to, refined for kind-preserving `put` and string `at`
/// (`'bot` for `error`, `'none` when unknown).
pub fn xa_air_l_cw_bi_kind(bn: Val, argc: Val, kinds: Val) -> Val {
    let hop = (if (!xa_air_l_unary_h_op(bn).is_none()) { xa_air_l_unary_h_op(bn) } else { (if (!xa_air_l_binary_h_op(bn).is_none()) { xa_air_l_binary_h_op(bn) } else { (if (!xa_air_l_ternary_h_op(bn).is_none()) { xa_air_l_ternary_h_op(bn) } else { None }) }) });
    if ((bn == "error") || (bn == "__xa_contract_fail")) {
        sym("bot")
    } else if ((bn == "not") ||
        (bn == "null") ||
        (!xa_air_l_pred_kind(bn).is_none()) ||
        (!xa_air_l_cmp_op(bn).is_none())) {
        sym("none")
    } else if (bn == "fx-") {
        "fix"
    } else if (bn == "__xa_future") {
        "future"
    } else if (bn == "vec-set") {
        let k0 = (if pairp(kinds) { head(kinds) } else { sym("none") });
        let pl = xa_air_l_cw_st_plain_len(k0);
        if al_eq(k0, sym("bot")) {
            sym("bot")
        } else if numberp(pl) {
            vec![sym("s"), sym("tup"), pl]
        } else {
            "vec"
        }
    } else if (!hop.is_none()) {
        xa_air_l_cw_fact_kind(xa_air_opt_h_def_proven_fact(hop, None))
    } else if (bn == "list") {
        if (argc == 0) {
            "nil"
        } else {
            "pair"
        }
    } else if (bn == "vec") {
        vec![sym("s"), sym("tup"), argc]
    } else if ((bn == "cat") || (bn == "string-append")) {
        "string"
    } else if (bn == "map") {
        "map"
    } else if (bn == "put") {
        let k0 = (if pairp(kinds) { head(kinds) } else { sym("none") });
        if al_eq(k0, sym("bot")) {
            sym("bot")
        } else if numberp(xa_air_l_cw_st_plain_len(k0)) {
            vec![sym("s"), sym("tup"), xa_air_l_cw_st_plain_len(k0)]
        } else if (al_truthy(&(xa_air_l_cw_st_p(k0))) &&
            al_eq(head(k0), sym("s")) &&
            al_eq(nth(1, k0), sym("tvec"))) {
            k0
        } else if al_truthy(&(xa_air_l_cw_vec_k_p(k0))) {
            "vec"
        } else if ((k0 == "map") ||
            (k0 == "i64-vec") ||
            (k0 == "f64-vec") ||
            (k0 == "f32-vec") ||
            (k0 == "i32-vec") ||
            (k0 == "u8-vec")) {
            k0
        } else {
            sym("none")
        }
    } else if (bn == "at") {
        if (!pairp(kinds)) {
            sym("none")
        } else if al_eq(head(kinds), sym("bot")) {
            sym("bot")
        } else if (head(kinds) == "string") {
            "fix"
        } else {
            sym("none")
        }
    } else {
        let bi = xa_air_l_rt_builtin(bn);
        if bi.is_none() {
            sym("none")
        } else {
            xa_air_l_cw_fact_kind(xa_air_opt_h_rt_proven_fact(nth(2, bi)))
        }
    }
}

/// Struct kind of a raw struct constructor `(__xa_raw_{f64,i64}_struct 'tag f1 ... fn)`: its `n` fields and tag are
/// exactly what the struct guard checks (the plain raw kind when the tag is not a symbol).
pub fn xa_air_l_cw_raw_ctor_kind(f64_p: Val, args: Val, argc: Val) -> Val {
    let tg = (if pairp(args) { xa_air_l_unwrap_tag_sym(head(args)) } else { None });
    if (symbolp(tg) && (!tg.is_none()) && (argc >= 2)) {
        vec![
            sym("s"),
            (if al_truthy(&(f64_p)) { sym("raw-f64-struct") } else { sym("raw-i64-struct") }),
            al_wrap((argc - 1)),
            symbol_to_string(tg)
        ]
    } else if al_truthy(&(f64_p)) {
        "raw-f64-struct"
    } else {
        "raw-i64-struct"
    }
}

/// Struct/tuple kind of a builtin `(vec x0 ...)` call: boxed struct when `x0` is a quoted non-nil symbol, ADT tag range
/// with exact length when `x0` is a fixnum literal, else plain tuple `(S tup argc)`.
pub fn xa_air_l_cw_vec_lit_kind(args: Val, argc: Val) -> Val {
    let a0 = (if pairp(args) { head(args) } else { None });
    if (argc < 1) {
        vec![sym("s"), sym("tup"), 0]
    } else if (pairp(a0) &&
        al_truthy(&(xa_air_proper_list_p(a0))) &&
        (xa_list_len(a0) == 2) &&
        al_truthy(&(xa_air_l_sym_eq(head(a0), "quote"))) &&
        symbolp(nth(1, a0)) &&
        (!(nth(1, a0)).is_none())) {
        vec![sym("s"), sym("struct"), al_wrap((argc - 1)), symbol_to_string(nth(1, a0))]
    } else if (numberp(a0) && (!f64p(a0)) && al_truthy(&(xa_air_l_fixnum_fits(a0)))) {
        vec![sym("r"), a0, a0, argc]
    } else {
        vec![sym("s"), sym("tup"), argc]
    }
}

/// Result kind of a direct call to `nm`: the kind of a single-value scalar return guard (which the callee checks on
/// every value it returns), else the kind inferred for an unguarded body (`ret-kinds`), else unknown.
pub fn xa_air_l_cw_ret_kind(nm: Val, ctx: Val) -> Val {
    xa_air_l_cw_ret_kind_rk(xa_sb_get_val(nm, ctx[1]), xa_sb_get_val(nm, ctx[4]))
}

/// xa-air-l-cw-ret-kind for a callee whose signature `sig` and `ret-kinds` entry `rk` (nil when absent) the call site
/// already read. Signatures are lists and inferred kinds are never nil, so each read decides membership too.
pub fn xa_air_l_cw_ret_kind_rk(sig: Val, rk: Val) -> Val {
    let rg = if (pairp(sig) && pairp(tail(sig)) && pairp(tail(tail(sig))) && pairp(tail(tail(tail(sig))))) {
        head(tail(tail(tail(sig))))
    } else {
        None
    };
    if pairp(rg) {
        if (!(tail(rg).is_none() && (nth(1, sig) == 1))) {
            sym("none")
        } else if stringp(head(rg)) {
            head(rg)
        } else {
            xa_air_l_cw_desc_kind(head(rg))
        }
    } else if rk.is_none() {
        sym("none")
    } else {
        rk
    }
}

/// Replace slot `i` of the closed-world context `#(cands fn-sigs proofs escaped ret-kinds callers cur-fn log bi-kinds)`,
/// where `log` is nil or, while a fixpoint walk records its escape and call events, `('log . events-newest-first)`, and
/// `bi-kinds` memoizes the builtin result kinds that depend on the builtin's name alone (xa-air-l-cw-bi-memo).
pub fn xa_air_l_cw_ctx_set(ctx: Val, i: Val, v: Val) -> Val {
    vec![
        (if (i == 0) { v } else { ctx[0] }),
        (if (i == 1) { v } else { ctx[1] }),
        (if (i == 2) { v } else { ctx[2] }),
        (if (i == 3) { v } else { ctx[3] }),
        (if (i == 4) { v } else { ctx[4] }),
        (if (i == 5) { v } else { ctx[5] }),
        (if (i == 6) { v } else { ctx[6] }),
        (if (i == 7) { v } else { ctx[7] }),
        (if (i == 8) { v } else { ctx[8] })
    ]
}

/// Replace slot `i` (2 or 3) of the closed-world context with `v`, appending event `ev` to its event log when one is
/// being recorded.
pub fn xa_air_l_cw_ctx_set_logged(ctx: Val, i: Val, v: Val, ev: Val) -> Val {
    let lg = ctx[7];
    vec![
        ctx[0],
        ctx[1],
        (if (i == 2) { v } else { ctx[2] }),
        (if (i == 3) { v } else { ctx[3] }),
        ctx[4],
        ctx[5],
        ctx[6],
        (if lg.is_none() { None } else { cons(sym("log"), cons(ev, tail(lg))) }),
        ctx[8]
    ]
}

/// Mark candidate `nm` as escaped (used as a value, shadowed, or called with a mismatched arity).
pub fn xa_air_l_cw_escape(nm: Val, ctx: Val) -> Val {
    if al_truthy(&(xa_sb_has_p(nm, ctx[0]))) {
        xa_air_l_cw_ctx_set_logged(ctx, 3, xa_sb_put(nm, true, ctx[3]), cons(sym("esc"), nm))
    } else {
        ctx
    }
}

/// While inferring return kinds (`cur-fn` set), remember that the current function calls `nm` so a change of `nm`'s
/// inferred kind re-queues it.
pub fn xa_air_l_cw_note_call(nm: Val, ctx: Val) -> Val {
    xa_air_l_cw_note_call_rk(nm, xa_sb_has_p(nm, ctx[4]), ctx)
}

/// xa-air-l-cw-note-call given whether `nm` has an inferred kind (`in-rk`).
pub fn xa_air_l_cw_note_call_rk(nm: Val, in_rk: Val, ctx: Val) -> Val {
    let cur = ctx[6];
    if ((!stringp(cur)) || (!al_truthy(&(in_rk)))) {
        ctx
    } else {
        let cs = xa_sb_get_val(nm, ctx[5]);
        if ((!cs.is_none()) && al_truthy(&(xa_sb_has_p(cur, cs)))) {
            ctx
        } else {
            xa_air_l_cw_ctx_set(ctx, 5, xa_sb_put(nm, xa_sb_put(cur, true, (if cs.is_none() { HashMap::new() } else { cs })), ctx[5]))
        }
    }
}

/// Bind `nm` to kind `k` in a closed-world scope `(vars . setq-set)` (unknown when the scope reassigns it); binding a
/// candidate's name shadows the function, so the candidate is conservatively escaped. Returns `(env . ctx)`.
pub fn xa_air_l_cw_bind(nm: Val, k: Val, env: Val, ctx: Val) -> Val {
    let sq = tail(env);
    cons(
        cons(
            xa_sb_put(
                nm,
                if ((!sq.is_none()) && al_truthy(&(xa_sb_has_p(nm, sq)))) {
                    sym("none")
                } else {
                    xa_air_l_cw_k1(k)
                },
                head(env)
            ),
            sq
        ),
        xa_air_l_cw_escape(nm, ctx)
    )
}

/// Bind a name list to a kind list in order (parallel `let`), returning `(env . ctx)`.
pub fn xa_air_l_cw_bind_all(names: Val, kinds: Val, env: Val, ctx: Val) -> Val {
    if names.is_none() {
        cons(env, ctx)
    } else {
        let br = xa_air_l_cw_bind(head(names), (if pairp(kinds) { head(kinds) } else { sym("none") }), env, ctx);
        xa_air_l_cw_bind_all(tail(names), (if pairp(kinds) { tail(kinds) } else { None }), head(br), tail(br))
    }
}

/// Bind `lambda` or `mv-let` names (bare symbols or typed `(x T)` forms) as unknown kinds, returning `(env . ctx)`.
pub fn xa_air_l_cw_bind_unknown(ps: Val, env: Val, ctx: Val) -> Val {
    if (!pairp(ps)) {
        cons(env, ctx)
    } else {
        let p = head(ps);
        let nm = (if symbolp(p) { symbol_to_string(p) } else { (if (pairp(p) && symbolp(head(p))) { symbol_to_string(head(p)) } else { None }) });
        if nm.is_none() {
            xa_air_l_cw_bind_unknown(tail(ps), env, ctx)
        } else {
            let br = xa_air_l_cw_bind(nm, sym("none"), env, ctx);
            xa_air_l_cw_bind_unknown(tail(ps), head(br), tail(br))
        }
    }
}

/// Bind `mv-let`/`bind` names to the slots of producer kind `p`: per-slot kinds of a multiple-value kind, a single
/// value's kind for the first name, `'bot` for all when `p` yields nothing, and unknown otherwise. Returns `(env . ctx)`.
pub fn xa_air_l_cw_bind_mv(vars: Val, p: Val, env: Val, ctx: Val) -> Val {
    if (!pairp(vars)) {
        cons(env, ctx)
    } else {
        let v = head(vars);
        let nm = (if symbolp(v) { symbol_to_string(v) } else { None });
        let k = (if al_eq(p, sym("bot")) { sym("bot") } else { (if al_truthy(&(xa_air_l_cw_mv_p(p))) { (if pairp(tail(p)) { nth(1, p) } else { sym("none") }) } else { p }) });
        let np = (if al_eq(p, sym("bot")) { sym("bot") } else { (if al_truthy(&(xa_air_l_cw_mv_p(p))) { (if pairp(tail(p)) { cons(sym("mv"), tail(tail(p))) } else { sym("none") }) } else { sym("none") }) });
        let br = (if nm.is_none() { cons(env, ctx) } else { xa_air_l_cw_bind(nm, k, env, ctx) });
        xa_air_l_cw_bind_mv(tail(vars), np, head(br), tail(br))
    }
}

/// Make the bound names among `names` unknown (variables a `lambda` body reassigns; captures are by value, so every
/// other captured variable keeps its kind).
pub fn xa_air_l_cw_forget(names: Val, vm: Val) -> Val {
    if names.is_none() {
        vm
    } else if al_truthy(&(xa_sb_has_p(head(names), vm))) {
        xa_air_l_cw_forget(tail(names), xa_sb_put(head(names), sym("none"), vm))
    } else {
        xa_air_l_cw_forget(tail(names), vm)
    }
}

/// Kind of a symbol reference resolved like `xa-air-l-eval`; a candidate used as a value escapes. Returns `(k . ctx)`.
/// Scope kinds are never nil, so one lookup both finds a bound name and reads its kind.
pub fn xa_air_l_cw_sym_kind(e: Val, env: Val, ctx: Val) -> Val {
    let nm = symbol_to_string(e);
    let alias = xa_bi_alias_p(nm);
    let vk = (if al_truthy(&(alias)) { None } else { xa_sb_get_val(nm, head(env)) });
    if al_truthy(&(alias)) {
        cons("closure", ctx)
    } else if (!vk.is_none()) {
        cons(vk, ctx)
    } else if al_eq(e, true) {
        cons("symbol", ctx)
    } else if al_truthy(&(xa_sb_has_p(nm, ctx[0]))) {
        cons("closure", xa_air_l_cw_escape(nm, ctx))
    } else if al_truthy(&(xa_sb_has_p(nm, ctx[1]))) {
        cons("closure", ctx)
    } else if (nm == "nil") {
        cons("nil", ctx)
    } else if (nm == "t") {
        cons("symbol", ctx)
    } else {
        cons(sym("none"), ctx)
    }
}

/// Prepend a lazy `(evs exprs . env)` frame evaluating `exprs` left to right (xa-air-l-cw-run evaluates the first and
/// re-queues the rest), leaving one kind per expression on the kind stack.
pub fn xa_air_l_cw_push_args(exprs: Val, env: Val, ks: Val) -> Val {
    if pairp(exprs) {
        cons(cons(sym("evs"), cons(exprs, env)), ks)
    } else {
        ks
    }
}

/// Prepend frames evaluating a body sequence (each non-final value popped) so only its last kind remains; an empty
/// body yields `nil`.
pub fn xa_air_l_cw_push_seq(body: Val, env: Val, ks: Val) -> Val {
    if body.is_none() {
        cons(vec![sym("push"), "nil"], ks)
    } else {
        xa_air_l_cw_push_seq_rev(reverse(body), env, ks, true)
    }
}

/// Prepend the frames of a reversed body sequence; `last-p` marks the final expression, whose kind is kept.
pub fn xa_air_l_cw_push_seq_rev(rbody: Val, env: Val, ks: Val, last_p: Val) -> Val {
    if rbody.is_none() {
        ks
    } else {
        xa_air_l_cw_push_seq_rev(tail(rbody), env, if al_truthy(&(last_p)) {
            cons(vec![sym("ev"), head(rbody), env], ks)
        } else {
            cons(vec![sym("ev"), head(rbody), env], cons(vec![sym("pop")], ks))
        }, None)
    }
}

/// Pop `n` kinds, returning `(kinds-in-push-order . rest)`.
pub fn xa_air_l_cw_take(vs: Val, n: Val, acc: Val) -> Val {
    if ((n <= 0) || vs.is_none()) {
        cons(acc, vs)
    } else {
        xa_air_l_cw_take(tail(vs), al_wrap((n - 1)), cons(head(vs), acc))
    }
}

/// Drop `n` kinds from the kind stack.
pub fn xa_air_l_cw_drop(vs: Val, n: Val) -> Val {
    if ((n <= 0) || vs.is_none()) {
        vs
    } else {
        xa_air_l_cw_drop(tail(vs), al_wrap((n - 1)))
    }
}

/// Pop `n` kinds and push their join.
pub fn xa_air_l_cw_pop_join(vs: Val, n: Val, acc: Val) -> Val {
    if ((n <= 0) || vs.is_none()) {
        cons(acc, vs)
    } else {
        xa_air_l_cw_pop_join(tail(vs), al_wrap((n - 1)), xa_air_l_cw_join(acc, head(vs)))
    }
}

/// Builtin a call head resolves to (an `__xa_b_` alias, else a name no local or user function shadows), or nil.
pub fn xa_air_l_cw_bi_head(hd: Val, env: Val, ctx: Val) -> Val {
    if (hd.is_none() || (!symbolp(hd))) {
        None
    } else {
        let hn = symbol_to_string(hd);
        if al_truthy(&(xa_bi_alias_p(hn))) {
            xa_bi_name(hn)
        } else if (al_truthy(&(xa_sb_has_p(hn, head(env)))) || al_truthy(&(xa_sb_has_p(hn, ctx[1])))) {
            None
        } else {
            hn
        }
    }
}

/// Narrow variable `x` to kind `k` in a branch scope, keeping an already more precise kind and leaving reassigned
/// (`__xa_setq`) or unbound names alone.
pub fn xa_air_l_cw_narrow(x: Val, k: Val, env: Val) -> Val {
    let nm = symbol_to_string(x);
    let vm = head(env);
    let sq = tail(env);
    if ((!(al_truthy(&(xa_sb_has_p(nm, vm))))) ||
        ((!sq.is_none()) && al_truthy(&(xa_sb_has_p(nm, sq)))) ||
        al_truthy(&(xa_air_l_cw_sat_p(xa_sb_get_val(nm, vm), k)))) {
        env
    } else {
        cons(xa_sb_put(nm, k, vm), sq)
    }
}

/// Branch scopes `(then-env . else-env)` of an atomic test: a builtin type predicate applied to a variable, or a bare
/// `list`-kinded variable (non-nil means `pair`); any other test refines nothing.
pub fn xa_air_l_cw_refine_atom(tst: Val, env: Val, ctx: Val) -> Val {
    if (pairp(tst) &&
        symbolp(head(tst)) &&
        al_truthy(&(xa_air_proper_list_p(tst))) &&
        (xa_list_len(tst) == 4) &&
        ((head(tst).to_string() == "__xa_raw_f64_struct_p") ||
            (head(tst).to_string() == "__xa_raw_i64_struct_p")) &&
        symbolp(nth(1, tst)) &&
        (!(nth(1, tst)).is_none()) &&
        (!(al_eq(nth(1, tst), true))) &&
        numberp(nth(2, tst)) &&
        (!(f64p(nth(2, tst)))) &&
        al_truthy(&(xa_air_l_fixnum_fits(nth(2, tst)))) &&
        (nth(2, tst) >= 1) &&
        symbolp(xa_air_l_unwrap_tag_sym(nth(3, tst))) &&
        (!(xa_air_l_unwrap_tag_sym(nth(3, tst))).is_none())) {
        cons(
            xa_air_l_cw_narrow(nth(1, tst), vec![
                sym("s"),
                if (head(tst).to_string() == "__xa_raw_f64_struct_p") {
                    sym("raw-f64-struct")
                } else {
                    sym("raw-i64-struct")
                },
                nth(2, tst),
                symbol_to_string(xa_air_l_unwrap_tag_sym(nth(3, tst)))
            ], env),
            env
        )
    } else if (pairp(tst) &&
        symbolp(head(tst)) &&
        al_truthy(&(xa_air_proper_list_p(tst))) &&
        (xa_list_len(tst) == 2) &&
        (head(tst).to_string() == "__xa_plain_vec_p") &&
        symbolp(nth(1, tst)) &&
        (!(nth(1, tst)).is_none()) &&
        (!(al_eq(nth(1, tst), true)))) {
        cons(xa_air_l_cw_narrow(nth(1, tst), "vec", env), env)
    } else if (symbolp(tst) &&
        (!tst.is_none()) &&
        (!(al_eq(tst, true))) &&
        al_truthy(&({
            let vk = xa_sb_get_val(symbol_to_string(tst), head(env));
            (if (vk == "list") { true } else { xa_air_l_cw_opt_p(vk) })
        }))) {
        let vk = xa_sb_get_val(symbol_to_string(tst), head(env));
        if (vk == "list") {
            cons(xa_air_l_cw_narrow(tst, "pair", env), xa_air_l_cw_narrow(tst, "nil", env))
        } else {
            cons(xa_air_l_cw_narrow(tst, tail(vk), env), xa_air_l_cw_narrow(tst, "nil", env))
        }
    } else if (pairp(tst) &&
        pairp(tail(tst)) &&
        tail(tail(tst)).is_none() &&
        symbolp(nth(1, tst)) &&
        (!(nth(1, tst)).is_none()) &&
        (!(al_eq(nth(1, tst), true)))) {
        let bn = xa_air_l_cw_bi_head(head(tst), env, ctx);
        let k = (if bn.is_none() { None } else { xa_air_l_pred_kind(bn) });
        if k.is_none() {
            cons(env, env)
        } else {
            cons(xa_air_l_cw_narrow(nth(1, tst), k, env), env)
        }
    } else {
        cons(env, env)
    }
}

/// Then-scope of an `and` of tests: each atomic conjunct narrows the scope seen by the rest.
pub fn xa_air_l_cw_refine_and(conj: Val, env: Val, ctx: Val) -> Val {
    if (!pairp(conj)) {
        env
    } else {
        xa_air_l_cw_refine_and(tail(conj), head(xa_air_l_cw_refine_atom(head(conj), env, ctx)), ctx)
    }
}

/// Branch scopes of a test: an atomic test, its builtin `null`/`not` negation (scopes swapped), or an `and` form.
pub fn xa_air_l_cw_refine(tst: Val, env: Val, ctx: Val) -> Val {
    let bn = if (pairp(tst) && al_truthy(&(xa_air_proper_list_p(tst)))) {
        xa_air_l_cw_bi_head(head(tst), env, ctx)
    } else {
        None
    };
    if (((bn == "null") || (bn == "not")) && pairp(tail(tst)) && tail(tail(tst)).is_none()) {
        let r = xa_air_l_cw_refine_atom(nth(1, tst), env, ctx);
        cons(tail(r), head(r))
    } else if (bn == "and") {
        cons(xa_air_l_cw_refine_and(tail(tst), env, ctx), env)
    } else {
        xa_air_l_cw_refine_atom(tst, env, ctx)
    }
}

/// Pair each `and` operand with its scope (narrowed by the atomic tests before it), in reverse order.
pub fn xa_air_l_cw_and_scopes(args: Val, env: Val, ctx: Val, acc: Val) -> Val {
    if (!pairp(args)) {
        acc
    } else {
        xa_air_l_cw_and_scopes(tail(args), head(xa_air_l_cw_refine_atom(head(args), env, ctx)), ctx, cons(cons(head(args), env), acc))
    }
}

/// Prepend frames for reversed `(expr . scope)` pairs, popping every value but the last.
pub fn xa_air_l_cw_push_scoped_rev(rpairs: Val, ks: Val, last_p: Val) -> Val {
    if rpairs.is_none() {
        ks
    } else {
        xa_air_l_cw_push_scoped_rev(tail(rpairs), if al_truthy(&(last_p)) {
            cons(vec![sym("ev"), head(head(rpairs)), tail(head(rpairs))], ks)
        } else {
            cons(vec![sym("ev"), head(head(rpairs)), tail(head(rpairs))], cons(vec![sym("pop")], ks))
        }, None)
    }
}

/// Prepend frames for reversed `or` operands, projecting each non-final result to its non-nil slot-0 kind.
pub fn xa_air_l_cw_push_or_rev(rargs: Val, env: Val, ks: Val, last_p: Val) -> Val {
    if rargs.is_none() {
        ks
    } else {
        xa_air_l_cw_push_or_rev(tail(rargs), env, cons(
            vec![sym("ev"), head(rargs), env],
            (if al_truthy(&(last_p)) { ks } else { cons(vec![sym("one-nonnil")], ks) })
        ), None)
    }
}

/// True when some `cond` clause always matches (an unshadowed `t`/`else`/`otherwise` test, or a literal test with a body).
pub fn xa_air_l_cw_cond_has_def(cls: Val, env: Val, fn_sigs: Val) -> Val {
    if cls.is_none() {
        None
    } else if (pairp(head(cls)) &&
        al_truthy(&({
            let tst = head(head(cls));
            al_or(
                xa_air_l_is_cond_default_p(tst, head(env), fn_sigs),
                || (pairp(tail(head(cls))) && (numberp(tst) || stringp(tst)))
            )
        }))) {
        true
    } else {
        xa_air_l_cw_cond_has_def(tail(cls), env, fn_sigs)
    }
}

/// Prepend the frames of reversed `cond` clauses: a default yields its body (or `t`), a 1-element clause its test value,
/// any other clause its body (in the test's then-scope) after the popped test. Malformed clauses yield `'none`.
pub fn xa_air_l_cw_push_cond_rev(rcls: Val, env: Val, ctx: Val, ks: Val) -> Val {
    if rcls.is_none() {
        ks
    } else {
        let cl = head(rcls);
        let fn_sigs = ctx[1];
        xa_air_l_cw_push_cond_rev(tail(rcls), env, ctx, if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            cons(vec![sym("push"), sym("none")], ks)
        } else {
            {
                let tst = head(cl);
                let body = tail(cl);
                let dflt = al_or(
                    xa_air_l_is_cond_default_p(tst, head(env), fn_sigs),
                    || ((!body.is_none()) && (numberp(tst) || stringp(tst)))
                );
                if (al_truthy(&(dflt)) && body.is_none()) {
                    cons(vec![sym("push"), "symbol"], ks)
                } else if al_truthy(&(dflt)) {
                    xa_air_l_cw_push_seq(body, env, ks)
                } else if body.is_none() {
                    cons(vec![sym("ev"), tst, env], cons(vec![sym("one")], ks))
                } else {
                    cons(
                        vec![sym("ev"), tst, env],
                        cons(vec![sym("pop")], xa_air_l_cw_push_seq(body, head(xa_air_l_cw_refine(tst, env, ctx)), ks))
                    )
                }
            }
        })
    }
}

/// Prepend the frames of reversed `case` clauses (keys are literal data; empty bodies yield `nil`).
pub fn xa_air_l_cw_push_case_rev(rcls: Val, env: Val, ks: Val) -> Val {
    if rcls.is_none() {
        ks
    } else {
        let cl = head(rcls);
        xa_air_l_cw_push_case_rev(tail(rcls), env, if (!(pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))))) {
            cons(vec![sym("push"), sym("none")], ks)
        } else {
            xa_air_l_cw_push_seq(tail(cl), env, ks)
        })
    }
}

/// True when some `case` clause is a `t`/`else` default.
pub fn xa_air_l_cw_case_has_def(cls: Val) -> Val {
    if cls.is_none() {
        None
    } else if (pairp(head(cls)) && al_truthy(&(xa_air_l_is_case_default_p(head(head(cls)))))) {
        true
    } else {
        xa_air_l_cw_case_has_def(tail(cls))
    }
}

/// Collect `(name rhs)` pairs of a `let` binding list via `xa-air-l-let-bind-name`, or `'bad` for a malformed binding.
pub fn xa_air_l_cw_let_pairs(bs: Val, acc: Val) -> Val {
    if bs.is_none() {
        reverse(acc)
    } else if (!pairp(bs)) {
        sym("bad")
    } else {
        let b0 = xa_air_l_let_bind_name(head(bs));
        if b0.is_none() {
            sym("bad")
        } else {
            xa_air_l_cw_let_pairs(tail(bs), cons(b0, acc))
        }
    }
}

/// Project the names (`which` = 0) or right-hand sides (`which` = 1) of `(name rhs)` binding pairs.
pub fn xa_air_l_cw_pair_col(ps: Val, which: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        xa_air_l_cw_pair_col(tail(ps), which, cons(nth(which, head(ps)), acc))
    }
}

/// Evaluate the next `let*` binding's right-hand side (bound by a `lets` frame), or queue the body once all are bound.
pub fn xa_air_l_cw_lets_step(bs: Val, body: Val, env: Val, ks: Val, vs: Val, ctx: Val) -> Val {
    if bs.is_none() {
        xa_air_l_cw_run(xa_air_l_cw_push_seq(body, env, ks), vs, ctx)
    } else {
        let b0 = (if pairp(bs) { xa_air_l_let_bind_name(head(bs)) } else { None });
        if b0.is_none() {
            xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
        } else {
            xa_air_l_cw_ev(nth(1, b0), env, cons(vec![sym("lets"), head(b0), tail(bs), body, env], ks), vs, ctx)
        }
    }
}

/// Queue the next `->>` step as a call whose last argument is the threaded value already on the kind stack, resolving
/// the step head like `xa-air-l-eval-thread-step`.
pub fn xa_air_l_cw_thread(steps: Val, env: Val, ks: Val, vs: Val, ctx: Val) -> Val {
    if steps.is_none() {
        xa_air_l_cw_run(ks, vs, ctx)
    } else {
        let step = head(steps);
        if (pairp(step) && (!al_truthy(&(xa_air_proper_list_p(step))))) {
            xa_air_l_cw_run(ks, cons(sym("none"), xa_air_l_cw_drop(vs, 1)), ctx)
        } else {
            let hd = (if pairp(step) { head(step) } else { step });
            let eargs = (if pairp(step) { tail(step) } else { None });
            let argc = al_wrap((xa_list_len(eargs) + 1));
            let k1 = cons(vec![sym("thread"), tail(steps), env], ks);
            if (hd.is_none() || (!symbolp(hd))) {
                xa_air_l_cw_run(xa_air_l_cw_push_args(cons(hd, eargs), env, cons(vec![sym("popn"), al_wrap((argc + 1)), sym("none")], k1)), vs, ctx)
            } else {
                let hn = symbol_to_string(hd);
                if al_truthy(&(xa_bi_alias_p(hn))) {
                    xa_air_l_cw_run(xa_air_l_cw_push_args(eargs, env, cons(vec![sym("bit"), xa_bi_name(hn), argc], k1)), vs, ctx)
                } else if al_truthy(&(xa_sb_has_p(hn, head(env)))) {
                    xa_air_l_cw_run(xa_air_l_cw_push_args(eargs, env, cons(vec![sym("popn"), argc, sym("none")], k1)), vs, ctx)
                } else if al_truthy(&(xa_sb_has_p(hn, ctx[1]))) {
                    if (argc == nth(0, xa_sb_get_val(hn, ctx[1]))) {
                        xa_air_l_cw_run(xa_air_l_cw_push_args(eargs, env, cons(vec![sym("callt"), hn, argc], k1)), vs, ctx)
                    } else {
                        xa_air_l_cw_run(xa_air_l_cw_push_args(eargs, env, cons(vec![sym("popn"), argc, sym("none")], k1)), vs, xa_air_l_cw_escape(hn, ctx))
                    }
                } else {
                    xa_air_l_cw_run(xa_air_l_cw_push_args(eargs, env, cons(vec![sym("bit"), hn, argc], k1)), vs, ctx)
                }
            }
        }
    }
}

/// Queue a call whose head symbol resolves like `xa-air-l-plan-call-opts`: `__xa_b_` alias, lexical closure, user
/// function (a direct call site, or an escape on an arity mismatch), then builtin.
pub fn xa_air_l_cw_ev_call(hn: Val, args: Val, argc: Val, env: Val, ks: Val, vs: Val, ctx: Val) -> Val {
    if (((hn == "vec") || (hn == "__xa_b_vec")) &&
        (!(al_truthy(&(xa_sb_has_p(hn, head(env)))))) &&
        (al_truthy(&(xa_bi_alias_p(hn))) || (!(al_truthy(&(xa_sb_has_p(hn, ctx[1])))))) &&
        (!(xa_air_l_cw_vec_lit_kind(args, argc)).is_none())) {
        xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons(vec![sym("popn"), argc, xa_air_l_cw_vec_lit_kind(args, argc)], ks)), vs, ctx)
    } else if al_truthy(&(xa_bi_alias_p(hn))) {
        xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons(vec![sym("bi"), xa_bi_name(hn), argc], ks)), vs, ctx)
    } else if al_truthy(&(xa_sb_has_p(hn, head(env)))) {
        xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons(vec![sym("popn"), argc, sym("none")], ks)), vs, ctx)
    } else {
        let sig = xa_sb_get_val(hn, ctx[1]);
        if sig.is_none() {
            xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons(vec![sym("bi"), hn, argc], ks)), vs, ctx)
        } else if (argc == nth(0, sig)) {
            xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons(vec![sym("call"), hn, argc, sig], ks)), vs, ctx)
        } else {
            xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons(vec![sym("popn"), argc, sym("none")], ks)), vs, xa_air_l_cw_escape(hn, ctx))
        }
    }
}

/// True when leading byte `c0` can begin a special form dispatched by `xa-air-l-cw-ev-list`.
pub fn xa_air_l_cw_special_c0_p(c0: Val) -> Val {
    (
        (c0 == 45) ||
        ((c0 >= 95) && ((c0 <= 119) && (((26174589 >> (al_wrap((c0 - 95)) & 63)) & 1) == 1)))
    )
}

/// Element count of a proper list, or -1 for an improper one (xa-air-proper-list-p and xa-list-len in one pass).
pub fn xa_air_l_cw_plen(xs: Val, n: i64) -> i64 {
    if xs.is_none() {
        n
    } else if pairp(xs) {
        xa_air_l_cw_plen(tail(xs), al_wrap((n + 1)))
    } else {
        -1
    }
}

/// Dispatch a list form, mirroring the special forms of `xa-air-l-eval-call` (anything malformed yields `'none`, since
/// lowering rejects it anyway). `e` is a pair, so it is a proper list exactly when its argument list is.
pub fn xa_air_l_cw_ev_list(e: Val, env: Val, ks: Val, vs: Val, ctx: Val) -> Val {
    xa_air_l_cw_ev_form(e, xa_air_l_cw_plen(tail(e), 0), env, ks, vs, ctx)
}

/// xa-air-l-cw-ev-list for a form with argument count `argc` (-1 for an improper list).
pub fn xa_air_l_cw_ev_form(e: Val, argc: Val, env: Val, ks: Val, vs: Val, ctx: Val) -> Val {
    if (argc < 0) {
        xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
    } else {
        let hd = head(e);
        let args = tail(e);
        let hn = (if symbolp(hd) { symbol_to_string(hd) } else { "" });
        let c0 = (if (hn.len() > 0) { al_at(hn, 0) } else { 0 });
        if (!symbolp(hd)) {
            xa_air_l_cw_run(xa_air_l_cw_push_args(e, env, cons(vec![sym("popn"), al_wrap((argc + 1)), sym("none")], ks)), vs, ctx)
        } else if (!al_truthy(&(xa_air_l_cw_special_c0_p(c0)))) {
            xa_air_l_cw_ev_call(hn, args, argc, env, ks, vs, ctx)
        } else if (hn == "quote") {
            xa_air_l_cw_run(ks, cons((if (argc == 1) { xa_air_l_cw_datum_kind(head(args)) } else { sym("none") }), vs), ctx)
        } else if ((c0 == 95) && (hn == "__xa_vec_lit")) {
            let k = if ((argc >= 1) &&
                    numberp(head(args)) &&
                    (!f64p(head(args))) &&
                    al_truthy(&(xa_air_l_fixnum_fits(head(args))))) {
                vec![sym("r"), head(args), head(args), argc]
            } else {
                vec![sym("s"), sym("tup"), argc]
            };
            xa_air_l_cw_run(ks, cons(k, vs), ctx)
        } else if ((c0 == 95) && (hn == "__xa_uniq")) {
            if (argc >= 2) {
                xa_air_l_cw_ev(nth(1, args), env, ks, vs, ctx)
            } else {
                xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            }
        } else if (hn == "lambda") {
            if ((argc < 2) || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            } else {
                let lsq = xa_air_l_scan_setq_names(tail(args));
                let lvm = (if lsq.is_none() { head(env) } else { xa_air_l_cw_forget(map_keys(lsq), head(env)) });
                let br = xa_air_l_cw_bind_unknown(head(args), cons(lvm, lsq), ctx);
                xa_air_l_cw_run(xa_air_l_cw_push_seq(tail(args), head(br), cons(vec![sym("popn"), 1, "closure"], ks)), vs, tail(br))
            }
        } else if ((c0 == 95) && (hn == "__xa_while")) {
            xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons(vec![sym("popn"), argc, sym("none")], ks)), vs, ctx)
        } else if (hn == "values") {
            xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons(vec![sym("values"), argc], ks)), vs, ctx)
        } else if ((c0 == 95) && (hn == "__xa_setq")) {
            if (argc == 2) {
                xa_air_l_cw_ev(nth(1, args), env, cons(vec![sym("popn"), 1, sym("none")], ks), vs, ctx)
            } else {
                xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            }
        } else if ((c0 == 95) && ((hn == "__xa_raw_f64_struct") || (hn == "__xa_raw_i64_struct"))) {
            if (argc < 1) {
                xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            } else {
                xa_air_l_cw_run(xa_air_l_cw_push_args(tail(args), env, cons(
                    vec![
                        sym("popn"),
                        al_wrap((argc - 1)),
                        xa_air_l_cw_raw_ctor_kind((hn == "__xa_raw_f64_struct"), args, argc)
                    ],
                    ks
                )), vs, ctx)
            }
        } else if ((c0 == 95) && (hn == "__xa_raw_f64_ref")) {
            if (argc == 2) {
                xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons(vec![sym("rawref"), nth(1, args)], ks)), vs, ctx)
            } else {
                xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            }
        } else if ((c0 == 95) &&
            ((hn == "__xa_raw_i64_ref") ||
                (hn == "__xa_plain_vec_p") ||
                (hn == "__xa_raw_f64_struct_p") ||
                (hn == "__xa_raw_i64_struct_p") ||
                (hn == "__xa_lam_ret"))) {
            xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons(vec![sym("popn"), argc, sym("none")], ks)), vs, ctx)
        } else if (hn == "->>") {
            if (argc < 1) {
                xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            } else {
                xa_air_l_cw_ev(head(args), env, cons(vec![sym("thread"), tail(args), env], ks), vs, ctx)
            }
        } else if ((hn == "progn") || (hn == "with-arena")) {
            xa_air_l_cw_run(xa_air_l_cw_push_seq(args, env, ks), vs, ctx)
        } else if (hn == "let") {
            let ps = if (pairp(args) && al_truthy(&(xa_air_proper_list_p(head(args))))) {
                xa_air_l_cw_let_pairs(head(args), None)
            } else {
                sym("bad")
            };
            if al_eq(ps, sym("bad")) {
                xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            } else {
                xa_air_l_cw_run(xa_air_l_cw_push_args(xa_air_l_cw_pair_col(ps, 1, None), env, cons(vec![sym("letb"), xa_air_l_cw_pair_col(ps, 0, None), tail(args), env], ks)), vs, ctx)
            }
        } else if (hn == "let*") {
            if (pairp(args) && al_truthy(&(xa_air_proper_list_p(head(args))))) {
                xa_air_l_cw_lets_step(head(args), tail(args), env, ks, vs, ctx)
            } else {
                xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            }
        } else if (hn == "if") {
            if ((argc < 2) || (argc > 3)) {
                xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            } else {
                let rf = xa_air_l_cw_refine(nth(0, args), env, ctx);
                xa_air_l_cw_ev(nth(0, args), env, cons(
                    vec![sym("pop")],
                    cons(
                        vec![sym("ev"), nth(1, args), head(rf)],
                        cons(
                            (if (argc == 3) { vec![sym("ev"), nth(2, args), tail(rf)] } else { vec![sym("push"), "nil"] }),
                            cons(vec![sym("join"), 2], ks)
                        )
                    )
                ), vs, ctx)
            }
        } else if (hn == "cond") {
            let hasdef = xa_air_l_cw_cond_has_def(args, env, ctx[1]);
            let tail_2 = if al_truthy(&(hasdef)) {
                cons(vec![sym("join"), argc], ks)
            } else {
                cons(vec![sym("push"), "nil"], cons(vec![sym("join"), al_wrap((argc + 1))], ks))
            };
            xa_air_l_cw_run(xa_air_l_cw_push_cond_rev(reverse(args), env, ctx, tail_2), vs, ctx)
        } else if (hn == "case") {
            if (argc < 1) {
                xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            } else {
                let cls = tail(args);
                let ncl = xa_list_len(cls);
                let tail_2 = if al_truthy(&(xa_air_l_cw_case_has_def(cls))) {
                    cons(vec![sym("join"), ncl], ks)
                } else {
                    cons(vec![sym("push"), "nil"], cons(vec![sym("join"), al_wrap((ncl + 1))], ks))
                };
                xa_air_l_cw_ev(head(args), env, cons(vec![sym("pop")], xa_air_l_cw_push_case_rev(reverse(cls), env, tail_2)), vs, ctx)
            }
        } else if (hn == "and") {
            if args.is_none() {
                xa_air_l_cw_run(ks, cons("symbol", vs), ctx)
            } else if tail(args).is_none() {
                xa_air_l_cw_ev(head(args), env, ks, vs, ctx)
            } else {
                xa_air_l_cw_run(xa_air_l_cw_push_scoped_rev(xa_air_l_cw_and_scopes(args, env, ctx, None), cons(vec![sym("push"), "nil"], cons(vec![sym("join"), 2], ks)), true), vs, ctx)
            }
        } else if (hn == "or") {
            if args.is_none() {
                xa_air_l_cw_run(ks, cons("nil", vs), ctx)
            } else {
                xa_air_l_cw_run(xa_air_l_cw_push_or_rev(reverse(args), env, cons(vec![sym("join"), argc], ks), true), vs, ctx)
            }
        } else if ((hn == "mv-let") || (hn == "bind")) {
            if ((argc < 2) || (!al_truthy(&(xa_air_proper_list_p(head(args)))))) {
                xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
            } else {
                xa_air_l_cw_ev(nth(1, args), env, cons(vec![sym("mvbind"), head(args), tail(tail(args)), env], ks), vs, ctx)
            }
        } else if (hn == "catch-return") {
            xa_air_l_cw_run(xa_air_l_cw_push_seq(args, env, cons(vec![sym("popn"), 1, sym("none")], ks)), vs, ctx)
        } else if (hn == "return-val") {
            xa_air_l_cw_run(xa_air_l_cw_push_args(args, env, cons(vec![sym("popn"), argc, sym("bot")], ks)), vs, ctx)
        } else if ((hn == "def") ||
            (hn == "def-") ||
            (hn == "defun") ||
            (hn == "defun-local") ||
            (hn == "export")) {
            xa_air_l_cw_run(ks, cons(sym("none"), vs), ctx)
        } else {
            xa_air_l_cw_ev_call(hn, args, argc, env, ks, vs, ctx)
        }
    }
}

/// Evaluate one AST expression of the closed-world walk: push its kind, or the frames computing it, and resume.
pub fn xa_air_l_cw_ev(e: Val, env: Val, ks: Val, vs: Val, ctx: Val) -> Val {
    if e.is_none() {
        xa_air_l_cw_run(ks, cons("nil", vs), ctx)
    } else if symbolp(e) {
        let nm = symbol_to_string(e);
        let vk = (if al_truthy(&(xa_bi_alias_p(nm))) { None } else { xa_sb_get_val(nm, head(env)) });
        if (!vk.is_none()) {
            xa_air_l_cw_run(ks, cons(vk, vs), ctx)
        } else {
            let r = xa_air_l_cw_sym_kind(e, env, ctx);
            xa_air_l_cw_run(ks, cons(head(r), vs), tail(r))
        }
    } else if pairp(e) {
        xa_air_l_cw_ev_list(e, env, ks, vs, ctx)
    } else {
        xa_air_l_cw_run(ks, cons(xa_air_l_cw_datum_kind(e), vs), ctx)
    }
}

/// Elementwise AND of a candidate's guard proofs with whether each argument kind satisfies its parameter's guard.
pub fn xa_air_l_cw_and_proofs(pg: Val, kinds: Val, old: Val, acc: Val) -> Val {
    if pg.is_none() {
        reverse(acc)
    } else {
        let ok = if pairp(old) {
            if al_truthy(&(head(old))) {
                if head(pg).is_none() {
                    true
                } else {
                    xa_air_l_cw_sat_p((if pairp(kinds) { xa_air_l_cw_k1(head(kinds)) } else { sym("none") }), head(pg))
                }
            } else {
                None
            }
        } else {
            None
        };
        xa_air_l_cw_and_proofs(tail(pg), (if pairp(kinds) { tail(kinds) } else { None }), (if pairp(old) { tail(old) } else { None }), cons((if al_truthy(&(ok)) { true } else { None }), acc))
    }
}

/// Record one direct call of `nm` with argument kinds `kinds` (in order) against its guard proofs.
pub fn xa_air_l_cw_record(nm: Val, kinds: Val, ctx: Val) -> Val {
    let pg = xa_sb_get_val(nm, ctx[0]);
    if pg.is_none() {
        ctx
    } else if al_truthy(&(xa_sb_has_p(nm, ctx[3]))) {
        if ctx[7].is_none() {
            ctx
        } else {
            xa_air_l_cw_ctx_set_logged(ctx, 2, ctx[2], cons(sym("rec"), cons(nm, kinds)))
        }
    } else {
        xa_air_l_cw_ctx_set_logged(ctx, 2, xa_sb_put(nm, xa_air_l_cw_and_proofs(pg, kinds, xa_sb_get_val(nm, ctx[2]), None), ctx[2]), cons(sym("rec"), cons(nm, kinds)))
    }
}

/// Single-value views of a kind list (builtin arguments).
pub fn xa_air_l_cw_k1_all(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        xa_air_l_cw_k1_all(tail(ks), cons(xa_air_l_cw_k1(head(ks)), acc))
    }
}

/// True for the builtins whose xa-air-l-cw-bi-kind result reads their argument kinds (`vec-set`, `put`, `at`) or count
/// (`list`, `vec`); every other builtin's result kind depends on its name alone.
pub fn xa_air_l_cw_bi_dep_p(bn: Val) -> Val {
    ((bn == "put") || ((bn == "at") || ((bn == "list") || ((bn == "vec") || (bn == "vec-set")))))
}

/// Result kind of a builtin outside xa-air-l-cw-bi-dep-p through the context's per-module memo (result kinds are never
/// nil, so a nil read is a miss). Returns `(kind . ctx)`.
pub fn xa_air_l_cw_bi_memo(bn: Val, ctx: Val) -> Val {
    let hit = xa_sb_get_val(bn, ctx[8]);
    if (!hit.is_none()) {
        cons(hit, ctx)
    } else {
        let k = xa_air_l_cw_bi_kind(bn, 0, None);
        cons(k, xa_air_l_cw_ctx_set(ctx, 8, xa_sb_put(bn, k, ctx[8])))
    }
}

/// Frame interpreter of the closed-world walk over the continuation stack `ks` and kind stack `vs`, returning the final
/// `(vs . ctx)`; `ctx` is the closed-world context of xa-air-l-cw-ctx-set.
pub fn xa_air_l_cw_run(ks: Val, vs: Val, ctx: Val) -> Val {
    if ks.is_none() {
        cons(vs, ctx)
    } else {
        let fr = head(ks);
        let rem = tail(ks);
        let tag = head(fr);
        if al_eq(tag, sym("ev")) {
            let d = tail(fr);
            xa_air_l_cw_ev(head(d), head(tail(d)), rem, vs, ctx)
        } else if al_eq(tag, sym("evs")) {
            let d = tail(fr);
            let xs = head(d);
            let env = tail(d);
            xa_air_l_cw_ev(head(xs), env, (if pairp(tail(xs)) { cons(cons(sym("evs"), cons(tail(xs), env)), rem) } else { rem }), vs, ctx)
        } else if al_eq(tag, sym("pop")) {
            xa_air_l_cw_run(rem, tail(vs), ctx)
        } else if al_eq(tag, sym("push")) {
            xa_air_l_cw_run(rem, cons(head(tail(fr)), vs), ctx)
        } else if al_eq(tag, sym("one")) {
            xa_air_l_cw_run(rem, cons(xa_air_l_cw_k1(head(vs)), tail(vs)), ctx)
        } else if al_eq(tag, sym("one-nonnil")) {
            xa_air_l_cw_run(rem, cons(xa_air_l_cw_nonnil(head(vs)), tail(vs)), ctx)
        } else if al_eq(tag, sym("popn")) {
            let d = tail(fr);
            xa_air_l_cw_run(rem, cons(head(tail(d)), xa_air_l_cw_drop(vs, head(d))), ctx)
        } else if al_eq(tag, sym("join")) {
            let pr = xa_air_l_cw_pop_join(vs, head(tail(fr)), sym("bot"));
            xa_air_l_cw_run(rem, cons(head(pr), tail(pr)), ctx)
        } else if al_eq(tag, sym("bi")) {
            let d = tail(fr);
            let bn = head(d);
            let n = head(tail(d));
            if al_truthy(&(xa_air_l_cw_bi_dep_p(bn))) {
                let pr = xa_air_l_cw_take(vs, n, None);
                xa_air_l_cw_run(rem, cons(xa_air_l_cw_bi_kind(bn, n, xa_air_l_cw_k1_all(head(pr), None)), tail(pr)), ctx)
            } else {
                let mk = xa_air_l_cw_bi_memo(bn, ctx);
                xa_air_l_cw_run(rem, cons(head(mk), xa_air_l_cw_drop(vs, n)), tail(mk))
            }
        } else if al_eq(tag, sym("bit")) {
            if al_truthy(&(xa_air_l_cw_bi_dep_p(nth(1, fr)))) {
                let pr = xa_air_l_cw_take(vs, al_wrap((nth(2, fr) - 1)), None);
                let prev = (if pairp(tail(pr)) { head(tail(pr)) } else { sym("none") });
                xa_air_l_cw_run(rem, cons(
                    xa_air_l_cw_bi_kind(nth(1, fr), nth(2, fr), xa_air_l_cw_k1_all(xa_append_fast(head(pr), vec![prev]), None)),
                    xa_air_l_cw_drop(tail(pr), 1)
                ), ctx)
            } else {
                let mk = xa_air_l_cw_bi_memo(nth(1, fr), ctx);
                xa_air_l_cw_run(rem, cons(head(mk), xa_air_l_cw_drop(vs, nth(2, fr))), tail(mk))
            }
        } else if al_eq(tag, sym("call")) {
            let d = tail(fr);
            let nm = head(d);
            let pr = xa_air_l_cw_take(vs, head(tail(d)), None);
            let rk = xa_sb_get_val(nm, ctx[4]);
            xa_air_l_cw_run(rem, cons(xa_air_l_cw_ret_kind_rk(head(tail(tail(d))), rk), tail(pr)), xa_air_l_cw_note_call_rk(nm, (!rk.is_none()), xa_air_l_cw_record(nm, head(pr), ctx)))
        } else if al_eq(tag, sym("callt")) {
            let pr = xa_air_l_cw_take(vs, al_wrap((nth(2, fr) - 1)), None);
            let prev = (if pairp(tail(pr)) { head(tail(pr)) } else { sym("none") });
            xa_air_l_cw_run(rem, cons(xa_air_l_cw_ret_kind(nth(1, fr), ctx), xa_air_l_cw_drop(tail(pr), 1)), xa_air_l_cw_note_call(nth(1, fr), xa_air_l_cw_record(nth(1, fr), xa_append_fast(head(pr), vec![prev]), ctx)))
        } else if al_eq(tag, sym("values")) {
            let pr = xa_air_l_cw_take(vs, nth(1, fr), None);
            xa_air_l_cw_run(rem, cons(cons(sym("mv"), xa_air_l_cw_k1_all(head(pr), None)), tail(pr)), ctx)
        } else if al_eq(tag, sym("rawref")) {
            let obj = xa_air_l_cw_k1(nth(1, vs));
            let idx = nth(1, fr);
            xa_air_l_cw_run(rem, cons(
                (if al_eq(obj, sym("bot")) { sym("bot") } else { (if (!(numberp(idx) && (!f64p(idx)) && al_truthy(&(xa_air_l_fixnum_fits(idx))) && (idx >= 1))) { sym("none") } else { (if ((obj == "raw-f64-struct") ||
                    (al_truthy(&(xa_air_l_cw_st_p(obj))) && (xa_air_l_cw_st_base(obj) == "raw-f64-struct"))) { "f64" } else { sym("none") }) }) }),
                xa_air_l_cw_drop(vs, 2)
            ), ctx)
        } else if al_eq(tag, sym("letb")) {
            let names = nth(1, fr);
            let pr = xa_air_l_cw_take(vs, xa_list_len(names), None);
            let br = xa_air_l_cw_bind_all(names, head(pr), nth(3, fr), ctx);
            xa_air_l_cw_run(xa_air_l_cw_push_seq(nth(2, fr), head(br), rem), tail(pr), tail(br))
        } else if al_eq(tag, sym("lets")) {
            let br = xa_air_l_cw_bind(nth(1, fr), head(vs), nth(4, fr), ctx);
            xa_air_l_cw_lets_step(nth(2, fr), nth(3, fr), head(br), rem, tail(vs), tail(br))
        } else if al_eq(tag, sym("mvbind")) {
            let br = xa_air_l_cw_bind_mv(nth(1, fr), head(vs), nth(3, fr), ctx);
            xa_air_l_cw_run(xa_air_l_cw_push_seq(nth(2, fr), head(br), rem), tail(vs), tail(br))
        } else if al_eq(tag, sym("thread")) {
            xa_air_l_cw_thread(nth(1, fr), nth(2, fr), rem, vs, ctx)
        } else {
            xa_air_l_cw_run(rem, vs, ctx)
        }
    }
}

/// Map each parameter's source name to its runtime guard kind (unknown when unguarded or reassigned by `__xa_setq`).
pub fn xa_air_l_cw_param_env(rnames: Val, pguards: Val, sq: Val, vm: Val) -> Val {
    if (!pairp(rnames)) {
        vm
    } else {
        let nm = head(rnames);
        let g = (if pairp(pguards) { head(pguards) } else { None });
        let k = if (g.is_none() || ((!sq.is_none()) && al_truthy(&(xa_sb_has_p(nm, sq))))) {
            sym("none")
        } else {
            g
        };
        xa_air_l_cw_param_env(tail(rnames), (if pairp(pguards) { tail(pguards) } else { None }), sq, xa_sb_put(nm, k, vm))
    }
}

/// Mark candidates shadowed by a definition's parameter names as escaped.
pub fn xa_air_l_cw_mark_names(rnames: Val, ctx: Val) -> Val {
    if (!pairp(rnames)) {
        ctx
    } else {
        xa_air_l_cw_mark_names(tail(rnames), (if stringp(head(rnames)) { xa_air_l_cw_escape(head(rnames), ctx) } else { ctx }))
    }
}

/// Walk one definition body with its parameters' guard kinds in scope, returning `(body-kind . ctx)`. `sq` is the
/// body's `__xa_setq` name set (xa-air-l-scan-setq-names), computed once so repeated fixpoint walks reuse it.
pub fn xa_air_l_cw_walk_def_sq(d: Val, sq: Val, ctx: Val) -> Val {
    let body = nth(4, d);
    let rnames = nth(9, d);
    let env = cons(xa_air_l_cw_param_env(rnames, xa_air_l_cw_guards(d), sq, HashMap::new()), sq);
    let r = xa_air_l_cw_run(xa_air_l_cw_push_seq(body, env, None), None, xa_air_l_cw_mark_names(rnames, ctx));
    cons((if pairp(head(r)) { head(head(r)) } else { sym("none") }), tail(r))
}

/// Record every definition's direct calls and escapes (the final pass, with converged return kinds); returns
/// `(ctx . body-kinds)` (a name defined twice gets the unknown kind). `sqs` lists each definition's setq name set.
pub fn xa_air_l_cw_scan_defs(defs: Val, sqs: Val, ctx: Val, bks: Val) -> Val {
    if defs.is_none() {
        cons(ctx, bks)
    } else {
        let r = xa_air_l_cw_walk_def_sq(head(defs), head(sqs), ctx);
        let nm = nth(0, head(defs));
        xa_air_l_cw_scan_defs(tail(defs), tail(sqs), tail(r), (if (!stringp(nm)) { bks } else { (if al_truthy(&(xa_sb_has_p(nm, bks))) { xa_sb_put(nm, sym("none"), bks) } else { xa_sb_put(nm, head(r), bks) }) }))
    }
}

/// The setq name set (xa-air-l-scan-setq-names) of every definition body, in definition order.
pub fn xa_air_l_cw_setq_sets(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else {
        xa_air_l_cw_setq_sets(tail(defs), cons(xa_air_l_scan_setq_names(nth(4, head(defs))), acc))
    }
}

/// Def records with optional field 12 (struct guard info, used only by this analysis) dropped.
pub fn xa_air_l_cw_strip_defs(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else {
        xa_air_l_cw_strip_defs(tail(defs), cons(xa_air_l_cw_first_n(head(defs), 12, None), acc))
    }
}

/// Definitions whose call results are inferred from their bodies: neither the entry function nor return-guarded.
/// Maps each such name to `(def . setq-set)` (`sqs` lists the setq sets of `defs`).
pub fn xa_air_l_cw_infer_defs(defs: Val, sqs: Val, dm: Val, acc: Val) -> Val {
    if defs.is_none() {
        cons(dm, reverse(acc))
    } else {
        let d = head(defs);
        if ((!(nth(5, d)).is_none()) ||
            pairp(nth(7, d)) ||
            (!(stringp(nth(0, d)))) ||
            al_truthy(&(xa_sb_has_p(nth(0, d), dm)))) {
            xa_air_l_cw_infer_defs(tail(defs), tail(sqs), dm, acc)
        } else {
            xa_air_l_cw_infer_defs(tail(defs), tail(sqs), xa_sb_put(nth(0, d), cons(d, head(sqs)), dm), cons(nth(0, d), acc))
        }
    }
}

/// Seed every inferred definition's return kind to `'bot` (least fixpoint start).
pub fn xa_air_l_cw_bot_kinds(names: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_air_l_cw_bot_kinds(tail(names), xa_sb_put(head(names), sym("bot"), acc))
    }
}

/// Push the forms of a body sequence onto the tail-self worklist as `(form . tail-p)` items: the last proper element
/// with flag `tl`, every other element (an improper tail atom included) non-tail.
pub fn xa_air_l_cw_tself_seq(forms: Val, tl: Val, stk: Val) -> Val {
    if forms.is_none() {
        stk
    } else if (!pairp(forms)) {
        cons(cons(forms, None), stk)
    } else if tail(forms).is_none() {
        cons(cons(head(forms), tl), stk)
    } else {
        xa_air_l_cw_tself_seq(tail(forms), tl, cons(cons(head(forms), None), stk))
    }
}

/// Push every element of a (possibly improper) list onto the tail-self worklist as non-tail.
pub fn xa_air_l_cw_tself_all(xs: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if (!pairp(xs)) {
        cons(cons(xs, None), stk)
    } else {
        xa_air_l_cw_tself_all(tail(xs), cons(cons(head(xs), None), stk))
    }
}

/// Push the clauses of a `cond` (test non-tail, body tail `tl`; a test-only or malformed clause wholly non-tail).
pub fn xa_air_l_cw_tself_cond(cls: Val, tl: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        xa_air_l_cw_tself_all(cls, stk)
    } else {
        let cl = head(cls);
        xa_air_l_cw_tself_cond(tail(cls), tl, if (pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl))) && pairp(tail(cl))) {
            cons(cons(head(cl), None), xa_air_l_cw_tself_seq(tail(cl), tl, stk))
        } else {
            cons(cons(cl, None), stk)
        })
    }
}

/// Push the clauses of a `case` (literal keys skipped, body tail `tl`; a malformed clause wholly non-tail).
pub fn xa_air_l_cw_tself_case(cls: Val, tl: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        xa_air_l_cw_tself_all(cls, stk)
    } else {
        let cl = head(cls);
        xa_air_l_cw_tself_case(tail(cls), tl, if (pairp(cl) && al_truthy(&(xa_air_proper_list_p(cl)))) {
            xa_air_l_cw_tself_seq(tail(cl), tl, stk)
        } else {
            cons(cons(cl, None), stk)
        })
    }
}

/// Worklist of xa-air-l-cw-tail-self-p over `(form . tail-p)` items; nil at the first use of `self` that is not the head
/// of a tail-position call.
pub fn xa_air_l_cw_tself_loop(stk: Val, self_: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let it = head(stk);
        let e = head(it);
        let tl = tail(it);
        let rem = tail(stk);
        if al_eq(e, self_) {
            None
        } else if (!pairp(e)) {
            xa_air_l_cw_tself_loop(rem, self_)
        } else if (!al_truthy(&(xa_air_proper_list_p(e)))) {
            xa_air_l_cw_tself_loop(xa_air_l_cw_tself_all(e, rem), self_)
        } else {
            let hd = head(e);
            let args = tail(e);
            let argc = xa_list_len(tail(e));
            if al_eq(hd, self_) {
                if al_truthy(&(tl)) {
                    xa_air_l_cw_tself_loop(xa_air_l_cw_tself_all(args, rem), self_)
                } else {
                    None
                }
            } else if al_eq(hd, sym("quote")) {
                xa_air_l_cw_tself_loop(rem, self_)
            } else if (al_eq(hd, sym("if")) && ((argc == 2) || (argc == 3))) {
                xa_air_l_cw_tself_loop(cons(cons(head(args), None), xa_air_l_cw_tself_seq_all(tail(args), tl, rem)), self_)
            } else if al_eq(hd, sym("cond")) {
                xa_air_l_cw_tself_loop(xa_air_l_cw_tself_cond(args, tl, rem), self_)
            } else if (al_eq(hd, sym("case")) && (argc >= 1)) {
                xa_air_l_cw_tself_loop(cons(cons(head(args), None), xa_air_l_cw_tself_case(tail(args), tl, rem)), self_)
            } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("let*"))) && (argc >= 1)) {
                xa_air_l_cw_tself_loop(xa_air_l_cw_tself_binds(head(args), xa_air_l_cw_tself_seq(tail(args), tl, rem)), self_)
            } else if ((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) && (argc >= 2)) {
                xa_air_l_cw_tself_loop(xa_air_l_cw_tself_all(head(args), cons(cons(nth(1, args), None), xa_air_l_cw_tself_seq(tail(tail(args)), tl, rem))), self_)
            } else if (al_eq(hd, sym("progn")) ||
                al_eq(hd, sym("with-arena")) ||
                al_eq(hd, sym("and")) ||
                al_eq(hd, sym("or"))) {
                xa_air_l_cw_tself_loop(xa_air_l_cw_tself_seq(args, tl, rem), self_)
            } else {
                xa_air_l_cw_tself_loop(xa_air_l_cw_tself_all(e, rem), self_)
            }
        }
    }
}

/// Push every element of each `let` binding (name, type and right-hand side alike) onto the tail-self worklist as
/// non-tail, so a binding is never mistaken for a form headed by its name.
pub fn xa_air_l_cw_tself_binds(bs: Val, stk: Val) -> Val {
    if (!pairp(bs)) {
        if bs.is_none() {
            stk
        } else {
            cons(cons(bs, None), stk)
        }
    } else if pairp(head(bs)) {
        xa_air_l_cw_tself_binds(tail(bs), xa_air_l_cw_tself_all(head(bs), stk))
    } else {
        xa_air_l_cw_tself_binds(tail(bs), cons(cons(head(bs), None), stk))
    }
}

/// Push every element of a list onto the tail-self worklist with flag `tl` (both `if` branches).
pub fn xa_air_l_cw_tself_seq_all(xs: Val, tl: Val, stk: Val) -> Val {
    if pairp(xs) {
        xa_air_l_cw_tself_seq_all(tail(xs), tl, cons(cons(head(xs), tl), stk))
    } else {
        stk
    }
}

/// True when every occurrence of definition `nm`'s name in its body heads a call in tail position. The walk then joins
/// the definition's own kind into the body kind and nowhere else (no argument, binding or test sees it), so when the
/// new kind `nk` is single-valued (every joined kind then is: an `mv` operand keeps a join `mv` unless `'none` absorbs
/// it) the semilattice laws give `F(nk) = F(old) = nk`: a re-walk caused only by that change logs the same body kind
/// and events and changes nothing, so xa-air-l-cw-fix skips it.
pub fn xa_air_l_cw_tail_self_p(nm: Val, body: Val) -> Val {
    xa_air_l_cw_tself_loop(xa_air_l_cw_tself_seq(body, true, None), string_to_symbol(nm))
}

/// Copy of a name list without `nm`.
pub fn xa_air_l_cw_drop_name(names: Val, nm: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else if (head(names) == nm) {
        xa_air_l_cw_drop_name(tail(names), nm, acc)
    } else {
        xa_air_l_cw_drop_name(tail(names), nm, cons(head(names), acc))
    }
}

/// Queue each caller in a caller set that is not already queued; returns `(queue . queued-set)`.
pub fn xa_air_l_cw_enqueue(names: Val, q: Val, qs: Val) -> Val {
    if names.is_none() {
        cons(q, qs)
    } else if al_truthy(&(xa_sb_has_p(head(names), qs))) {
        xa_air_l_cw_enqueue(tail(names), q, qs)
    } else {
        xa_air_l_cw_enqueue(tail(names), cons(head(names), q), xa_sb_put(head(names), true, qs))
    }
}

/// Worklist least fixpoint of the inferred return kinds: re-walk a queued definition, join its body kind into its
/// return kind, and re-queue its callers when that grows. `fuel` bounds the walks; on exhaustion every inferred kind
/// becomes unknown (sound). Returns `(ctx . logs)`: `logs` maps each walked name to `(body-kind . events)` of its last
/// walk (escape and call events in walk order), or is nil when the fuel ran out.
pub fn xa_air_l_cw_fix(q: Val, qs: Val, dm: Val, ctx: Val, fuel: Val, logs: Val) -> Val {
    if q.is_none() {
        cons(ctx, logs)
    } else if (fuel <= 0) {
        cons(xa_air_l_cw_ctx_set(ctx, 4, xa_air_l_cw_none_kinds(map_keys(ctx[4]), ctx[4])), None)
    } else {
        let nm = head(q);
        let qs1 = map_del(qs, nm);
        let de = xa_sb_get_val(nm, dm);
        let r = xa_air_l_cw_walk_def_sq(head(de), tail(de), xa_air_l_cw_ctx_set(xa_air_l_cw_ctx_set(ctx, 6, nm), 7, vec![sym("log")]));
        let ctx1 = xa_air_l_cw_ctx_set(tail(r), 7, None);
        let nlogs = xa_sb_put(nm, cons(head(r), reverse(tail(tail(r)[7]))), logs);
        let old = xa_sb_get_val(nm, ctx1[4]);
        let nk = xa_air_l_cw_join(old, head(r));
        if (nk == old) {
            xa_air_l_cw_fix(tail(q), qs1, dm, ctx1, al_wrap((fuel - 1)), nlogs)
        } else {
            let ctx2 = xa_air_l_cw_ctx_set(ctx1, 4, xa_sb_put(nm, nk, ctx1[4]));
            let cs = xa_sb_get_val(nm, ctx2[5]);
            let ks = (if cs.is_none() { None } else { map_keys(cs) });
            let eq1 = xa_air_l_cw_enqueue(if (al_truthy(&(xa_sb_has_p(nm, cs))) &&
                    (!al_truthy(&(xa_air_l_cw_mv_p(nk)))) &&
                    al_truthy(&(xa_air_l_cw_tail_self_p(nm, nth(4, head(de)))))) {
                xa_air_l_cw_drop_name(ks, nm, None)
            } else {
                ks
            }, tail(q), qs1);
            xa_air_l_cw_fix(head(eq1), tail(eq1), dm, ctx2, al_wrap((fuel - 1)), nlogs)
        }
    }
}

/// Replays one walk's escape and call events (xa-air-l-cw-escape / xa-air-l-cw-record, in walk order) into `ctx`.
pub fn xa_air_l_cw_replay(evs: Val, ctx: Val) -> Val {
    if evs.is_none() {
        ctx
    } else if al_eq(head(head(evs)), sym("esc")) {
        xa_air_l_cw_replay(tail(evs), xa_air_l_cw_escape(tail(head(evs)), ctx))
    } else {
        xa_air_l_cw_replay(tail(evs), xa_air_l_cw_record(head(tail(head(evs))), tail(tail(head(evs))), ctx))
    }
}

/// xa-air-l-cw-scan-defs reusing the fixpoint: when the worklist drains, the last walk of every inferred definition
/// already saw the final return kinds (any later change would have re-queued it), so its body kind and its escape and
/// call events equal those of a fresh walk, and replaying the events in definition order reproduces the scan. Other
/// definitions (entry, return-guarded, a repeated name) are walked as before.
pub fn xa_air_l_cw_scan_logged(defs: Val, sqs: Val, dm: Val, logs: Val, ctx: Val, bks: Val) -> Val {
    if defs.is_none() {
        cons(ctx, bks)
    } else {
        let d = head(defs);
        let nm = nth(0, d);
        let lg = (if stringp(nm) { xa_sb_get_val(nm, logs) } else { None });
        let de = (if lg.is_none() { None } else { xa_sb_get_val(nm, dm) });
        let r = if (pairp(de) && al_eq(head(de), d)) {
            cons(head(lg), xa_air_l_cw_replay(tail(lg), ctx))
        } else {
            xa_air_l_cw_walk_def_sq(d, head(sqs), ctx)
        };
        xa_air_l_cw_scan_logged(tail(defs), tail(sqs), dm, logs, tail(r), (if (!stringp(nm)) { bks } else { (if al_truthy(&(xa_sb_has_p(nm, bks))) { xa_sb_put(nm, sym("none"), bks) } else { xa_sb_put(nm, head(r), bks) }) }))
    }
}

/// Map every inferred return kind to unknown.
pub fn xa_air_l_cw_none_kinds(names: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_air_l_cw_none_kinds(tail(names), xa_sb_put(head(names), sym("none"), acc))
    }
}

/// Names the runtime or toolchain may invoke directly (stdlib hooks, `pvec` helpers, the CLI entry, `__xa_b_` aliases).
pub fn xa_air_l_cw_hook_name_p(nm: String) -> bool {
    al_or(
        xa_bi_alias_p(nm),
        || (
            (
                (nm.len() >= 7) &&
                ((&nm[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")
            ) ||
            (
                (
                    (nm.len() >= 4) &&
                    ((&nm[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "pvec")
                ) ||
                (nm == "xa-cli-main")
            )
        )
    )
}

/// A definition's parameter guard kinds: scalar `h.check` kinds, plus struct kinds for parameters whose struct guard
/// wraps the body (def field 12, `(body3r use-params ptypes sdescs)`, present only for struct-guarded definitions).
pub fn xa_air_l_cw_guards(d: Val) -> Val {
    let sg = (if (xa_list_len(d) > 12) { nth(12, d) } else { None });
    if sg.is_none() {
        nth(6, d)
    } else {
        xa_air_l_cw_guards_loop(nth(6, d), nth(3, sg), None)
    }
}

/// Zip scalar parameter guards with struct guard descriptors (a scalar guard wins; there is never both).
pub fn xa_air_l_cw_guards_loop(pg: Val, sd: Val, acc: Val) -> Val {
    if (pg.is_none() && sd.is_none()) {
        reverse(acc)
    } else {
        let g = (if pairp(pg) { head(pg) } else { None });
        let d = (if pairp(sd) { head(sd) } else { None });
        let k = (if (!g.is_none()) { g } else { (if d.is_none() { None } else { {
            let dk = xa_air_l_cw_desc_kind(d);
            if al_eq(dk, sym("none")) {
                None
            } else {
                dk
            }
        } }) });
        xa_air_l_cw_guards_loop((if pairp(pg) { tail(pg) } else { None }), (if pairp(sd) { tail(sd) } else { None }), cons(k, acc))
    }
}

/// Candidates: non-entry `def-` functions (never hook names, never named by an explicit `(export ...)`, which makes
/// them resolvable by `--call`) with at least one scalar or struct parameter guard, mapped to their guard kind lists.
pub fn xa_air_l_cw_cands(defs: Val, locals: Val, exports: Val, tfn: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        let nm = nth(0, d);
        let local_p = (if stringp(nm) { xa_sb_get_val(nm, locals) } else { None });
        let keep = if al_truthy(&(local_p)) {
            (
                (nth(5, d)).is_none() &&
                (
                    (!(nm == tfn)) &&
                    (
                        (!al_truthy(&(xa_air_l_cw_hook_name_p(nm)))) &&
                        ((!(al_truthy(&(xa_sb_has_p(nm, exports))))) && (!(al_truthy(&(xa_sb_has_p(nm, acc))))))
                    )
                )
            )
        } else {
            None
        };
        let guards = (if al_truthy(&(keep)) { xa_air_l_cw_guards(d) } else { None });
        xa_air_l_cw_cands(tail(defs), locals, exports, tfn, if (al_truthy(&(keep)) && (al_truthy(&(xa_air_l_has_nonnil_p(guards))) || pairp(nth(7, d)))) {
            xa_sb_put(nm, guards, acc)
        } else {
            acc
        })
    }
}

/// Set of the explicitly exported function names (`(export ...)` entries, as strings).
pub fn xa_air_l_cw_export_set(names: Val, acc: Val) -> Val {
    if (!pairp(names)) {
        acc
    } else if stringp(head(names)) {
        xa_air_l_cw_export_set(tail(names), xa_sb_put(head(names), true, acc))
    } else if (symbolp(head(names)) && (!head(names).is_none())) {
        xa_air_l_cw_export_set(tail(names), xa_sb_put(symbol_to_string(head(names)), true, acc))
    } else {
        xa_air_l_cw_export_set(tail(names), acc)
    }
}

/// Seed every candidate's guard proofs to all-true (one slot per parameter).
pub fn xa_air_l_cw_init_proofs(names: Val, cands: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_air_l_cw_init_proofs(tail(names), cands, xa_sb_put(head(names), xa_air_l_cw_trues(xa_sb_get_val(head(names), cands), None), acc))
    }
}

/// One `t` per element of `xs`.
pub fn xa_air_l_cw_trues(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_air_l_cw_trues(tail(xs), cons(true, acc))
    }
}

/// Imported fact for guard kind `g`: `fix`, `(kind K)` for a concrete AIR kind, or nil for the `int`/`list`/`number`
/// unions, whose values span several kinds (a fixnum-only `fix` fact on an `int` would let a BigInt be read as one).
pub fn xa_air_l_cw_kind_fact(g: Val) -> Val {
    if (g == "fix") {
        "fix"
    } else if al_truthy(&(xa_air_l_gk_int_p(g))) {
        None
    } else if (!xa_air_kind_info(g).is_none()) {
        vec!["kind", g]
    } else {
        None
    }
}

/// Drop each proven guard of the guard kinds `cg` (a nil slot in the scalar guards `pg`; a struct/tuple/opt guard is
/// dropped by `xa-air-l-cw-rewrap-body`) and move its AIR kind onto the parameter spec as a fact (none for nullable `O`);
/// returns `(params . pguards)`.
pub fn xa_air_l_cw_rewrite_params(ps: Val, cg: Val, pg: Val, proofs: Val, pacc: Val, gacc: Val) -> Val {
    if ps.is_none() {
        cons(reverse(pacc), reverse(gacc))
    } else {
        let p = head(ps);
        let g = (if pairp(cg) { head(cg) } else { None });
        let ok = (if (!g.is_none()) { (if pairp(proofs) { head(proofs) } else { None }) } else { None });
        let f = (if (!al_truthy(&(ok))) { None } else { (if stringp(g) { xa_air_l_cw_kind_fact(g) } else { (if al_truthy(&(xa_air_l_cw_opt_p(g))) { None } else { xa_air_l_cw_kind_fact(xa_air_l_cw_st_base(g)) }) }) });
        xa_air_l_cw_rewrite_params(tail(ps), (if pairp(cg) { tail(cg) } else { None }), (if pairp(pg) { tail(pg) } else { None }), (if pairp(proofs) { tail(proofs) } else { None }), cons((if f.is_none() { p } else { vec![nth(0, p), nth(1, p), vec![f]] }), pacc), cons((if (al_truthy(&(ok)) || (!pairp(pg))) { None } else { head(pg) }), gacc))
    }
}

/// Per-parameter flags: a struct/tuple/opt guard kind proven at every call site (its body-wrapping guard is dropped).
pub fn xa_air_l_cw_st_drops(cg: Val, proofs: Val, acc: Val) -> Val {
    if cg.is_none() {
        reverse(acc)
    } else {
        xa_air_l_cw_st_drops(tail(cg), (if pairp(proofs) { tail(proofs) } else { None }), cons(
            if al_truthy(&(al_or(xa_air_l_cw_st_p(head(cg)), || xa_air_l_cw_opt_p(head(cg))))) {
                (if pairp(proofs) { (if al_truthy(&(head(proofs))) { true } else { None }) } else { None })
            } else {
                None
            },
            acc
        ))
    }
}

/// AIR refinement kind string for the inner type of a dropped `(O . inner)` parameter, or nil for unions
/// (the `int` union included: no single kind covers both a fixnum and a BigInt).
pub fn xa_air_l_cw_opt_refine_kind(inner: Val) -> Val {
    if (inner == "fix") {
        "fix"
    } else if al_truthy(&(xa_air_l_gk_int_p(inner))) {
        None
    } else if stringp(inner) {
        if (!xa_air_kind_info(inner).is_none()) {
            inner
        } else {
            None
        }
    } else if al_truthy(&(xa_air_l_cw_st_p(inner))) {
        xa_air_l_cw_st_base(inner)
    } else {
        None
    }
}

/// Build extra `kst` entries for CW-dropped plain-vec (`(pn 104 len)`) and optional (`(pn 'opt kind)`) parameters.
pub fn xa_air_l_cw_dropped_kst(rnames: Val, cg: Val, proofs: Val, acc: Val) -> Val {
    if (rnames.is_none() || cg.is_none()) {
        acc
    } else {
        let pn = head(rnames);
        let g = head(cg);
        let ok = (if stringp(pn) { (if pairp(proofs) { head(proofs) } else { None }) } else { None });
        let pl = (if al_truthy(&(ok)) { xa_air_l_cw_st_plain_len(g) } else { None });
        let oknd = if (al_truthy(&(ok)) && al_truthy(&(xa_air_l_cw_opt_p(g)))) {
            xa_air_l_cw_opt_refine_kind(tail(g))
        } else {
            None
        };
        let nacc = (if numberp(pl) { cons(vec![pn, 104, pl], acc) } else { (if (!oknd.is_none()) { cons(vec![pn, sym("opt"), oknd], acc) } else { acc }) });
        xa_air_l_cw_dropped_kst(tail(rnames), tail(cg), (if pairp(proofs) { tail(proofs) } else { None }), nacc)
    }
}

/// Rebuild a body from struct guard info `(body3r use-params ptypes sdescs)` exactly as `xa-air-l-cmod-build-def` does,
/// leaving out the struct guards of the dropped parameters.
pub fn xa_air_l_cw_rewrap_body(sgi: Val, drops: Val, cmod: Val) -> Val {
    let rp = xa_air_l_cmod_rev_param_types(nth(1, sgi), xa_vecn_cw_drop_types(nth(2, sgi), drops, None), None, None);
    xa_air_l_strip_contracts(xa_air_l_cmod_wrap_param_guards_rev(head(rp), tail(rp), nth(0, sgi), cmod))
}

/// True when single return guard list `rg` of a one-value definition is satisfied by its body kind `bk`.
pub fn xa_air_l_cw_ret_proven_p(rg: Val, rc: Val, bk: Val) -> Val {
    if pairp(rg) {
        if tail(rg).is_none() {
            if (rc == 1) {
                if (!bk.is_none()) {
                    xa_air_l_cw_sat_p(bk, (if stringp(head(rg)) { head(rg) } else { xa_air_l_cw_desc_kind(head(rg)) }))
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

/// First `n` elements of a list.
pub fn xa_air_l_cw_first_n(xs: Val, n: Val, acc: Val) -> Val {
    if (xs.is_none() || (n <= 0)) {
        reverse(acc)
    } else {
        xa_air_l_cw_first_n(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))
    }
}

/// Append extra `kst` entries onto a 10..12-element def tail `(fbip-pn [kst])`.
pub fn xa_air_l_cw_append_kst(tail_2: Val, extra: Val) -> Val {
    if extra.is_none() {
        tail_2
    } else if tail_2.is_none() {
        vec![None, extra]
    } else if tail(tail_2).is_none() {
        vec![head(tail_2), extra]
    } else {
        vec![head(tail_2), xa_append_fast(nth(1, tail_2), extra)]
    }
}

/// Rewrite non-escaped `def-` candidates (eliding proven scalar/struct/tuple/opt parameter guards and adding dropped
/// plain-vec/opt `kst` hints) and elide proven single return guards on all non-entry definitions; drops field 12.
pub fn xa_air_l_cw_rewrite_defs(defs: Val, ctx: Val, bks: Val, cmod: Val, tfn: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else {
        let d = head(defs);
        let nm = nth(0, d);
        let live = if al_truthy(&(xa_sb_has_p(nm, ctx[0]))) {
            (!(al_truthy(&(xa_sb_has_p(nm, ctx[3])))))
        } else {
            None
        };
        let pf = (if al_truthy(&(live)) { xa_sb_get_val(nm, ctx[2]) } else { None });
        let d12 = xa_air_l_cw_first_n(d, 12, None);
        let rg_elide = if (nth(5, d)).is_none() {
            if (!(nm == tfn)) {
                xa_air_l_cw_ret_proven_p(nth(7, d), nth(2, d), xa_sb_get_val(nm, bks))
            } else {
                None
            }
        } else {
            None
        };
        let rg = (if al_truthy(&(rg_elide)) { None } else { nth(7, d) });
        let nd = (if al_truthy(&(live)) { {
            let cg = xa_air_l_cw_guards(d);
            let pr = xa_air_l_cw_rewrite_params(nth(1, d), cg, nth(6, d), pf, None, None);
            let sgi = (if (xa_list_len(d) > 12) { nth(12, d) } else { None });
            let drops = xa_air_l_cw_st_drops(cg, pf, None);
            let body = if ((!sgi.is_none()) && al_truthy(&(xa_air_l_has_nonnil_p(drops)))) {
                xa_air_l_cw_rewrap_body(sgi, drops, cmod)
            } else {
                nth(4, d)
            };
            let ekst = xa_air_l_cw_dropped_kst(nth(9, d), cg, pf, None);
            xa_append_fast(
                vec![nth(0, d), head(pr), nth(2, d), nth(3, d), body, nth(5, d), tail(pr), rg, nth(8, d), nth(9, d)],
                xa_air_l_cw_append_kst(xa_air_l_def_tail(d12, 10), ekst)
            )
        } } else { (if al_truthy(&(rg_elide)) { xa_append_fast(
            vec![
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
        ) } else { d12 }) });
        xa_air_l_cw_rewrite_defs(tail(defs), ctx, bks, cmod, tfn, cons(nd, acc))
    }
}

/// True when an AST body contains a form the raw-return lowering does not handle (`catch-return`, `return-val`,
/// `with-arena`, `__xa_setq`, `__xa_while`) anywhere (worklist walk).
pub fn xa_air_l_rcc_body_bad_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else if (!pairp(head(stk))) {
        xa_air_l_rcc_body_bad_p(tail(stk))
    } else {
        let e = head(stk);
        let hd = head(e);
        if (symbolp(hd) &&
            al_truthy(&({
                let hn = symbol_to_string(hd);
                (
                    (hn == "catch-return") ||
                    (
                        (hn == "return-val") ||
                        ((hn == "with-arena") || ((hn == "__xa_setq") || (hn == "__xa_while")))
                    )
                )
            }))) {
            true
        } else {
            xa_air_l_rcc_body_bad_p(xa_air_l_rcc_push_items(e, tail(stk)))
        }
    }
}

/// Push the elements of a (possibly improper) list onto a worklist.
pub fn xa_air_l_rcc_push_items(e: Val, stk: Val) -> Val {
    if pairp(e) {
        xa_air_l_rcc_push_items(tail(e), cons(head(e), stk))
    } else {
        stk
    }
}

/// Possibly-tail positions of an expression list body: push its last form.
pub fn xa_air_l_rcc_push_last(body: Val, stk: Val) -> Val {
    if pairp(body) {
        cons(head(reverse(body)), stk)
    } else {
        stk
    }
}

/// Push the last body form of each `cond`/`case` clause (clauses with a body only).
pub fn xa_air_l_rcc_push_clauses(cls: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        stk
    } else if (pairp(head(cls)) && pairp(tail(head(cls)))) {
        xa_air_l_rcc_push_clauses(tail(cls), xa_air_l_rcc_push_last(tail(head(cls)), stk))
    } else {
        xa_air_l_rcc_push_clauses(tail(cls), stk)
    }
}

/// Over-approximate the user functions an expression calls in tail position (`fn-sigs` names, shadowing ignored):
/// walks `if` branches, `cond`/`case` clause bodies, the last form of `let`/`let*`/`progn`/`bind`/`mv-let`/`and`/`or`/
/// `__xa_uniq`/`with-arena`/`catch-return` and the last `->>` step. Returns the name set.
pub fn xa_air_l_rcc_tails(stk: Val, fn_sigs: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if (!pairp(e)) {
            xa_air_l_rcc_tails(rem, fn_sigs, acc)
        } else if (!symbolp(head(e))) {
            xa_air_l_rcc_tails(rem, fn_sigs, acc)
        } else {
            let hn = symbol_to_string(head(e));
            let args = tail(e);
            if (hn == "if") {
                xa_air_l_rcc_tails((if pairp(args) { xa_air_l_rcc_push_items(tail(args), rem) } else { rem }), fn_sigs, acc)
            } else if ((hn == "cond") || (hn == "case")) {
                xa_air_l_rcc_tails(xa_air_l_rcc_push_clauses((if (hn == "case") { (if pairp(args) { tail(args) } else { None }) } else { args }), rem), fn_sigs, acc)
            } else if ((hn == "let") || (hn == "let*") || (hn == "bind") || (hn == "mv-let")) {
                xa_air_l_rcc_tails((if pairp(args) { xa_air_l_rcc_push_last(tail(args), rem) } else { rem }), fn_sigs, acc)
            } else if ((hn == "progn") ||
                (hn == "and") ||
                (hn == "or") ||
                (hn == "with-arena") ||
                (hn == "catch-return") ||
                (hn == "__xa_uniq")) {
                xa_air_l_rcc_tails(xa_air_l_rcc_push_last(args, rem), fn_sigs, acc)
            } else if (hn == "->>") {
                let ls = (if (pairp(args) && pairp(tail(args))) { head(reverse(args)) } else { None });
                let lh = (if symbolp(ls) { ls } else { (if (pairp(ls) && symbolp(head(ls))) { head(ls) } else { None }) });
                xa_air_l_rcc_tails(rem, fn_sigs, if ((!lh.is_none()) && al_truthy(&(xa_sb_has_p(symbol_to_string(lh), fn_sigs)))) {
                    xa_sb_put(symbol_to_string(lh), true, acc)
                } else {
                    acc
                })
            } else if al_truthy(&(xa_sb_has_p(hn, fn_sigs))) {
                xa_air_l_rcc_tails(rem, fn_sigs, xa_sb_put(hn, true, acc))
            } else {
                xa_air_l_rcc_tails(rem, fn_sigs, acc)
            }
        }
    }
}

/// Every `lambda` form inside an AST (worklist walk), as a list.
pub fn xa_air_l_rcc_lambdas(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if (!pairp(head(stk))) {
        xa_air_l_rcc_lambdas(tail(stk), acc)
    } else {
        let e = head(stk);
        xa_air_l_rcc_lambdas(xa_air_l_rcc_push_items(e, tail(stk)), (if (symbolp(head(e)) && (symbol_to_string(head(e)) == "lambda")) { cons(e, acc) } else { acc }))
    }
}

/// Tail-call map `callee -> (caller-set)` over all definitions; lambda bodies count as the caller "" (never raw).
pub fn xa_air_l_rcc_tail_map(defs: Val, fn_sigs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        let nm = nth(0, d);
        let body = nth(4, d);
        let t1 = xa_air_l_rcc_tails(xa_air_l_rcc_push_last(body, None), fn_sigs, HashMap::new());
        let acc1 = xa_air_l_rcc_add_callers((if t1.is_none() { None } else { map_keys(t1) }), (if stringp(nm) { nm } else { "" }), acc);
        let lams = xa_air_l_rcc_lambdas(vec![body], None);
        xa_air_l_rcc_tail_map(tail(defs), fn_sigs, xa_air_l_rcc_lam_tails(lams, fn_sigs, acc1))
    }
}

/// Record each lambda body's tail callees with caller "".
pub fn xa_air_l_rcc_lam_tails(lams: Val, fn_sigs: Val, acc: Val) -> Val {
    if lams.is_none() {
        acc
    } else {
        let lm = head(lams);
        let body = (if (pairp(tail(lm)) && pairp(tail(tail(lm)))) { tail(tail(lm)) } else { None });
        let t1 = xa_air_l_rcc_tails(xa_air_l_rcc_push_last(body, None), fn_sigs, HashMap::new());
        xa_air_l_rcc_lam_tails(tail(lams), fn_sigs, xa_air_l_rcc_add_callers((if t1.is_none() { None } else { map_keys(t1) }), "", acc))
    }
}

/// Add `caller` to the caller set of every callee in `callees`.
pub fn xa_air_l_rcc_add_callers(callees: Val, caller: Val, acc: Val) -> Val {
    if callees.is_none() {
        acc
    } else {
        let cs = xa_sb_get_val(head(callees), acc);
        xa_air_l_rcc_add_callers(tail(callees), caller, xa_sb_put(
            head(callees),
            xa_sb_put(caller, true, (if cs.is_none() { HashMap::new() } else { cs })),
            acc
        ))
    }
}

/// True when some caller in `callers` other than `self` is outside the raw-return set `rset`.
pub fn xa_air_l_rcc_bad_caller_p(callers: Val, self_: Val, rset: Val) -> Val {
    if callers.is_none() {
        None
    } else if ((!(head(callers) == self_)) && (!(al_truthy(&(xa_sb_has_p(head(callers), rset)))))) {
        true
    } else {
        xa_air_l_rcc_bad_caller_p(tail(callers), self_, rset)
    }
}

/// One pass removing raw-return functions tail-called from outside the set; returns `(rset . changed)`.
pub fn xa_air_l_rcc_ret_pass(names: Val, tmap: Val, rset: Val, changed: Val) -> Val {
    if names.is_none() {
        cons(rset, changed)
    } else {
        let nm = head(names);
        let cs = xa_sb_get_val(nm, tmap);
        if ((!cs.is_none()) && al_truthy(&(xa_air_l_rcc_bad_caller_p(map_keys(cs), nm, rset)))) {
            xa_air_l_rcc_ret_pass(tail(names), tmap, map_del(rset, nm), true)
        } else {
            xa_air_l_rcc_ret_pass(tail(names), tmap, rset, changed)
        }
    }
}

/// Greatest fixpoint of the raw-return set (bounded; on exhaustion no function returns raw).
pub fn xa_air_l_rcc_ret_fix(tmap: Val, rset: Val, iters: Val) -> Val {
    if (rset.len() == 0) {
        rset
    } else if (iters <= 0) {
        HashMap::new()
    } else {
        let r = xa_air_l_rcc_ret_pass(map_keys(rset), tmap, rset, None);
        if al_truthy(&(tail(r))) {
            xa_air_l_rcc_ret_fix(tmap, head(r), al_wrap((iters - 1)))
        } else {
            head(r)
        }
    }
}

/// Parameter representation list of a live candidate: "f64" where its `f64` guard is proven at every call site and
/// the body never reassigns the parameter, else "val".
pub fn xa_air_l_rcc_ptys(cg: Val, proofs: Val, rnames: Val, sq: Val, acc: Val) -> Val {
    if cg.is_none() {
        reverse(acc)
    } else {
        let ok = if (head(cg) == "f64") {
            if pairp(proofs) {
                if al_truthy(&(head(proofs))) {
                    (
                        pairp(rnames) &&
                        (stringp(head(rnames)) && (!((!sq.is_none()) && al_truthy(&(xa_sb_has_p(head(rnames), sq))))))
                    )
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xa_air_l_rcc_ptys(tail(cg), (if pairp(proofs) { tail(proofs) } else { None }), (if pairp(rnames) { tail(rnames) } else { None }), sq, cons((if al_truthy(&(ok)) { "f64" } else { "val" }), acc))
    }
}

/// True when a representation list holds an "f64".
pub fn xa_air_l_rcc_any_f64_p(ptys: Val) -> Val {
    if ptys.is_none() {
        None
    } else if (head(ptys) == "f64") {
        true
    } else {
        xa_air_l_rcc_any_f64_p(tail(ptys))
    }
}

/// First pass over the original definitions: parameter representations of live candidates with at most six
/// parameters, and the raw-return seed set (single `f64` return guard, one result, a body the lowering supports).
/// Returns `(ptys-map . rset)`.
pub fn xa_air_l_rcc_seed(defs: Val, ctx: Val, pm: Val, rset: Val) -> Val {
    if defs.is_none() {
        cons(pm, rset)
    } else {
        let d = head(defs);
        let nm = nth(0, d);
        let live = if stringp(nm) {
            if al_truthy(&(xa_sb_has_p(nm, ctx[0]))) {
                ((!(al_truthy(&(xa_sb_has_p(nm, ctx[3]))))) && (xa_list_len(nth(1, d)) <= 6))
            } else {
                None
            }
        } else {
            None
        };
        let ptys = if al_truthy(&(live)) {
            xa_air_l_rcc_ptys(xa_air_l_cw_guards(d), xa_sb_get_val(nm, ctx[2]), nth(9, d), xa_air_l_scan_setq_names(nth(4, d)), None)
        } else {
            None
        };
        let rg = nth(7, d);
        let rraw = if al_truthy(&(live)) {
            (
                (nth(2, d) == 1) &&
                (
                    pairp(rg) &&
                    (
                        tail(rg).is_none() &&
                        ((head(rg) == "f64") && (!(al_truthy(&(xa_air_l_rcc_body_bad_p(nth(4, d)))))))
                    )
                )
            )
        } else {
            None
        };
        xa_air_l_rcc_seed(tail(defs), ctx, if (al_truthy(&(live)) && al_truthy(&(xa_air_l_rcc_any_f64_p(ptys)))) {
            xa_sb_put(nm, ptys, pm)
        } else {
            pm
        }, (if al_truthy(&(rraw)) { xa_sb_put(nm, true, rset) } else { rset }))
    }
}

/// Canonical builtin name of a call head (`__xa_b_` alias prefix stripped), or nil when the head is not a symbol.
pub fn xa_air_l_rcc_head(e: Val) -> Val {
    if (pairp(e) && symbolp(head(e))) {
        xa_bi_name(symbol_to_string(head(e)))
    } else {
        None
    }
}

/// 2 for a binary f64 builtin H->L lowering consumes unboxed (arithmetic, comparison), 1 for a unary one
/// (`f64sqrt`, `f64->str`), else 0 (user functions shadow builtins).
pub fn xa_air_l_rcc_f64_op_class(hn: Val, fn_sigs: Val) -> Val {
    if al_truthy(&(xa_sb_has_p(hn, fn_sigs))) {
        0
    } else if ((hn == "f64+") ||
        (hn == "f64-") ||
        (hn == "f64*") ||
        (hn == "f64/") ||
        (hn == "f64<") ||
        (hn == "f64>") ||
        (hn == "f64=")) {
        2
    } else if ((hn == "f64sqrt") || (hn == "f64->str")) {
        1
    } else {
        0
    }
}

/// True when an expression is statically an f64: a literal, a proven-f64 parameter (`fpar`), an f64 builtin result, or
/// a call to a function with a single `f64` return guard.
pub fn xa_air_l_rcc_known_f64_p(e: Val, fpar: Val, fn_sigs: Val) -> Val {
    if f64p(e) {
        true
    } else if symbolp(e) {
        xa_sb_has_p(symbol_to_string(e), fpar)
    } else {
        let hn = xa_air_l_rcc_head(e);
        if hn.is_none() {
            None
        } else if (hn == "quote") {
            (pairp(tail(e)) && f64p(head(tail(e))))
        } else if al_truthy(&(xa_sb_has_p(hn, fn_sigs))) {
            let rg = nth(3, xa_sb_get_val(hn, fn_sigs));
            (pairp(rg) && (tail(rg).is_none() && (head(rg) == "f64")))
        } else {
            (
                (hn == "f64+") ||
                ((hn == "f64-") || ((hn == "f64*") || ((hn == "f64/") || ((hn == "f64sqrt") || (hn == "f64")))))
            )
        }
    }
}

/// Push each form of a body: the last with context `ctx`, the others with 'none.
pub fn xa_air_l_rcc_push_body(forms: Val, ctx: Val, stk: Val) -> Val {
    if (!pairp(forms)) {
        stk
    } else if (!pairp(tail(forms))) {
        cons(cons(head(forms), ctx), stk)
    } else {
        xa_air_l_rcc_push_body(tail(forms), ctx, cons(cons(head(forms), sym("none")), stk))
    }
}

/// Push every element of a (possibly improper) list with context 'none.
pub fn xa_air_l_rcc_push_none(xs: Val, stk: Val) -> Val {
    if pairp(xs) {
        xa_air_l_rcc_push_none(tail(xs), cons(cons(head(xs), sym("none")), stk))
    } else {
        stk
    }
}

/// Push the bodies of `cond` clauses (tests 'none, bodies per `xa-air-l-rcc-push-body`), or of `case` clauses when
/// `case-p` (keys are data).
pub fn xa_air_l_rcc_push_clauses_ctx(cls: Val, ctx: Val, case_p: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        stk
    } else if (!pairp(head(cls))) {
        xa_air_l_rcc_push_clauses_ctx(tail(cls), ctx, case_p, stk)
    } else {
        let c = head(cls);
        let s1 = (if al_truthy(&(case_p)) { stk } else { cons(cons(head(c), sym("none")), stk) });
        xa_air_l_rcc_push_clauses_ctx(tail(cls), ctx, case_p, xa_air_l_rcc_push_body(tail(c), ctx, s1))
    }
}

/// Push the arguments of a binary/unary f64 builtin, skipping a `p` operand the builtin consumes unboxed (a binary
/// operand needs the other operand statically f64).
pub fn xa_air_l_rcc_push_f64_args(args: Val, p: Val, cls: Val, fpar: Val, fn_sigs: Val, stk: Val) -> Val {
    if ((cls == 2) && pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
        let a = head(args);
        let b = head(tail(args));
        let ap = (symbolp(a) && (symbol_to_string(a) == p));
        let bp = (symbolp(b) && (symbol_to_string(b) == p));
        let s1 = if (al_truthy(&(ap)) && al_truthy(&(xa_air_l_rcc_known_f64_p(b, fpar, fn_sigs)))) {
            stk
        } else {
            cons(cons(a, sym("none")), stk)
        };
        if (al_truthy(&(bp)) && al_truthy(&(xa_air_l_rcc_known_f64_p(a, fpar, fn_sigs)))) {
            s1
        } else {
            cons(cons(b, sym("none")), s1)
        }
    } else if ((cls == 1) &&
        pairp(args) &&
        tail(args).is_none() &&
        symbolp(head(args)) &&
        (symbol_to_string(head(args)) == p)) {
        stk
    } else {
        xa_air_l_rcc_push_none(args, stk)
    }
}

/// Push the arguments of a raw-convention call, skipping a `p` argument at a raw-`f64` position.
pub fn xa_air_l_rcc_push_call_args(args: Val, ptys: Val, p: Val, stk: Val) -> Val {
    if (!pairp(args)) {
        stk
    } else {
        xa_air_l_rcc_push_call_args(tail(args), (if pairp(ptys) { tail(ptys) } else { None }), p, if (pairp(ptys) &&
                (head(ptys) == "f64") &&
                symbolp(head(args)) &&
                (symbol_to_string(head(args)) == p)) {
            stk
        } else {
            cons(cons(head(args), sym("none")), stk)
        })
    }
}

/// Profitability check for a raw `f64` parameter `p`: true when every occurrence in the body is consumed unboxed (an f64
/// builtin operand, a raw-position argument of a raw-convention call in `pm`, or a tail result of a raw-return
/// function when `rraw`), so the callee never needs to box it. Worklist items are `(expr . ctx)`, ctx 'tail or 'none.
/// Correctness does not depend on this (H->L lowering boxes whenever a use needs the box).
pub fn xa_air_l_rcc_uses_ok_p(stk: Val, p: Val, rraw: Val, fpar: Val, pm: Val, fn_sigs: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let it = head(stk);
        let e = head(it);
        let tl = tail(it);
        let rem = tail(stk);
        if symbolp(e) {
            if ((symbol_to_string(e) == p) && (!(al_truthy(&(rraw)) && al_eq(tl, sym("tail"))))) {
                None
            } else {
                xa_air_l_rcc_uses_ok_p(rem, p, rraw, fpar, pm, fn_sigs)
            }
        } else if (!pairp(e)) {
            xa_air_l_rcc_uses_ok_p(rem, p, rraw, fpar, pm, fn_sigs)
        } else if (!symbolp(head(e))) {
            xa_air_l_rcc_uses_ok_p(xa_air_l_rcc_push_none(e, rem), p, rraw, fpar, pm, fn_sigs)
        } else {
            let hn0 = symbol_to_string(head(e));
            let hn = xa_bi_name(hn0);
            let args = tail(e);
            let cls = xa_air_l_rcc_f64_op_class(hn, fn_sigs);
            xa_air_l_rcc_uses_ok_p((if ((hn0 == "quote") || (hn0 == "__xa_vec_lit")) { rem } else { (if (hn0 == "if") { if pairp(args) {
                cons(cons(head(args), sym("none")), xa_air_l_rcc_push_none_ctx(tail(args), tl, rem))
            } else {
                rem
            } } else { (if (hn0 == "cond") { xa_air_l_rcc_push_clauses_ctx(args, tl, None, rem) } else { (if (hn0 == "case") { if pairp(args) {
                cons(cons(head(args), sym("none")), xa_air_l_rcc_push_clauses_ctx(tail(args), tl, true, rem))
            } else {
                rem
            } } else { (if ((hn0 == "let") || (hn0 == "let*") || (hn0 == "bind") || (hn0 == "mv-let")) { if pairp(args) {
                cons(cons(head(args), sym("none")), xa_air_l_rcc_push_body(tail(args), tl, rem))
            } else {
                rem
            } } else { (if ((hn0 == "progn") || (hn0 == "and") || (hn0 == "or")) { xa_air_l_rcc_push_body(args, tl, rem) } else { (if (hn0 == "lambda") { xa_air_l_rcc_push_none(args, rem) } else { (if (cls > 0) { xa_air_l_rcc_push_f64_args(args, p, cls, fpar, fn_sigs, rem) } else { (if al_truthy(&(xa_sb_has_p(hn0, pm))) { xa_air_l_rcc_push_call_args(args, xa_sb_get_val(hn0, pm), p, rem) } else { xa_air_l_rcc_push_none(args, rem) }) }) }) }) }) }) }) }) }), p, rraw, fpar, pm, fn_sigs)
        }
    }
}

/// Push every element of a list with context `ctx` (the branches of an `if`).
pub fn xa_air_l_rcc_push_none_ctx(xs: Val, ctx: Val, stk: Val) -> Val {
    if pairp(xs) {
        xa_air_l_rcc_push_none_ctx(tail(xs), ctx, cons(cons(head(xs), ctx), stk))
    } else {
        stk
    }
}

/// Proven-f64 parameter names of a function: the source names at the `f64` positions of `ptys`.
pub fn xa_air_l_rcc_fpar(names: Val, ptys: Val, acc: Val) -> Val {
    if (names.is_none() || ptys.is_none()) {
        acc
    } else {
        xa_air_l_rcc_fpar(tail(names), tail(ptys), if ((head(ptys) == "f64") && stringp(head(names))) {
            xa_sb_put(head(names), true, acc)
        } else {
            acc
        })
    }
}

/// Re-check each raw position of one function's representation list; returns the new list.
pub fn xa_air_l_rcc_recheck(names: Val, ptys: Val, body: Val, rraw: Val, fpar: Val, pm: Val, fn_sigs: Val, acc: Val) -> Val {
    if ptys.is_none() {
        reverse(acc)
    } else {
        let ok = if (!(head(ptys) == "f64")) {
            true
        } else {
            xa_air_l_rcc_uses_ok_p(xa_air_l_rcc_push_body(body, sym("tail"), None), head(names), rraw, fpar, pm, fn_sigs)
        };
        xa_air_l_rcc_recheck(tail(names), tail(ptys), body, rraw, fpar, pm, fn_sigs, cons((if al_truthy(&(ok)) { head(ptys) } else { "val" }), acc))
    }
}

/// One pass of the raw-parameter profitability fixpoint over `defs`; returns `(pm . changed)`.
pub fn xa_air_l_rcc_param_pass(defs: Val, pm0: Val, pm: Val, rset: Val, fpars: Val, fn_sigs: Val, changed: Val) -> Val {
    if defs.is_none() {
        cons(pm, changed)
    } else {
        let d = head(defs);
        let nm = nth(0, d);
        let ptys = (if stringp(nm) { xa_sb_get_val(nm, pm) } else { None });
        if ptys.is_none() {
            xa_air_l_rcc_param_pass(tail(defs), pm0, pm, rset, fpars, fn_sigs, changed)
        } else {
            let np = xa_air_l_rcc_recheck(nth(9, d), ptys, nth(4, d), xa_sb_has_p(nm, rset), xa_sb_get_val(nm, fpars), pm, fn_sigs, None);
            let same = (np == ptys);
            xa_air_l_rcc_param_pass(tail(defs), pm0, (if al_truthy(&(same)) { pm } else { (if al_truthy(&(xa_air_l_rcc_any_f64_p(np))) { xa_sb_put(nm, np, pm) } else { map_del(pm, nm) }) }), rset, fpars, fn_sigs, (if al_truthy(&(changed)) { changed } else { (!al_truthy(&(same))) }))
        }
    }
}

/// Greatest fixpoint of raw parameter positions (bounded; on exhaustion no parameter is raw).
pub fn xa_air_l_rcc_param_fix(defs: Val, pm: Val, rset: Val, fpars: Val, fn_sigs: Val, iters: Val) -> Val {
    if (pm.len() == 0) {
        pm
    } else if (iters <= 0) {
        HashMap::new()
    } else {
        let r = xa_air_l_rcc_param_pass(defs, pm, pm, rset, fpars, fn_sigs, None);
        if al_truthy(&(tail(r))) {
            xa_air_l_rcc_param_fix(defs, head(r), rset, fpars, fn_sigs, al_wrap((iters - 1)))
        } else {
            head(r)
        }
    }
}

/// Proven-f64 parameter name sets of every function in `pm`.
pub fn xa_air_l_rcc_fpars(defs: Val, pm: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        let nm = nth(0, d);
        let ptys = (if stringp(nm) { xa_sb_get_val(nm, pm) } else { None });
        xa_air_l_rcc_fpars(tail(defs), pm, if ptys.is_none() {
            acc
        } else {
            xa_sb_put(nm, xa_air_l_rcc_fpar(nth(9, d), ptys, HashMap::new()), acc)
        })
    }
}

/// Attach `(ptys . rty)` to the signature of every function with a raw parameter or a raw return.
pub fn xa_air_l_rcc_attach(names: Val, pm: Val, rset: Val, arities: Val, fn_sigs: Val) -> Val {
    if names.is_none() {
        fn_sigs
    } else {
        let nm = head(names);
        let sig = xa_sb_get_val(nm, fn_sigs);
        let ptys0 = xa_sb_get_val(nm, pm);
        let ptys = (if ptys0.is_none() { xa_air_l_n_vals(xa_sb_get_val(nm, arities), None) } else { ptys0 });
        let rty = (if al_truthy(&(xa_sb_has_p(nm, rset))) { "f64" } else { "val" });
        xa_air_l_rcc_attach(tail(names), pm, rset, arities, if ((!pairp(sig)) || (xa_list_len(sig) < 5)) {
            fn_sigs
        } else {
            xa_sb_put(
                nm,
                vec![nth(0, sig), nth(1, sig), nth(2, sig), nth(3, sig), nth(4, sig), cons(ptys, rty)],
                fn_sigs
            )
        })
    }
}

/// Arity map of definitions.
pub fn xa_air_l_rcc_arities(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        xa_air_l_rcc_arities(tail(defs), if stringp(nth(0, head(defs))) {
            xa_sb_put(nth(0, head(defs)), xa_list_len(nth(1, head(defs))), acc)
        } else {
            acc
        })
    }
}

/// Choose the unboxed-f64 representations (original definitions `defs`, final closed-world context `ctx`) and return
/// the updated signature table.
pub fn xa_air_l_rcc_apply(defs: Val, ctx: Val, fn_sigs: Val) -> Val {
    let sr = xa_air_l_rcc_seed(defs, ctx, HashMap::new(), HashMap::new());
    let pm0 = head(sr);
    let rset0 = tail(sr);
    let rset = if (rset0.len() == 0) {
        rset0
    } else {
        xa_air_l_rcc_ret_fix(xa_air_l_rcc_tail_map(defs, fn_sigs, HashMap::new()), rset0, al_wrap((rset0.len() + 2)))
    };
    let pm = if (pm0.len() == 0) {
        pm0
    } else {
        xa_air_l_rcc_param_fix(defs, pm0, rset, xa_air_l_rcc_fpars(defs, pm0, HashMap::new()), fn_sigs, al_wrap((pm0.len() + 8)))
    };
    let names = xa_air_l_rcc_union(map_keys(pm), rset);
    if names.is_none() {
        fn_sigs
    } else {
        xa_air_l_rcc_attach(names, pm, rset, xa_air_l_rcc_arities(defs, HashMap::new()), fn_sigs)
    }
}

/// Names of `xs` plus the keys of `m` not already in `xs`.
pub fn xa_air_l_rcc_union(xs: Val, m: Val) -> Val {
    xa_air_l_rcc_union_loop(map_keys(m), xa_air_l_rcc_name_set(xs, HashMap::new()), xs)
}

/// Set of names.
pub fn xa_air_l_rcc_name_set(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_air_l_rcc_name_set(tail(xs), xa_sb_put(head(xs), true, acc))
    }
}

/// Append the names not in `seen`.
pub fn xa_air_l_rcc_union_loop(ks: Val, seen: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else if al_truthy(&(xa_sb_has_p(head(ks), seen))) {
        xa_air_l_rcc_union_loop(tail(ks), seen, acc)
    } else {
        xa_air_l_rcc_union_loop(tail(ks), xa_sb_put(head(ks), true, seen), cons(head(ks), acc))
    }
}

/// The `(ptys . rty)` representation of function `nm` in `fn-sigs`, or nil for the boxed convention.
pub fn xa_air_l_rcc_of(nm: Val, fn_sigs: Val) -> Val {
    let sig = (if stringp(nm) { xa_sb_get_val(nm, fn_sigs) } else { None });
    if (pairp(sig) && (xa_list_len(sig) > 5)) {
        nth(5, sig)
    } else {
        None
    }
}

/// True when at least one non-entry definition carries a single-value return guard eligible for return-guard elision.
pub fn xa_air_l_cw_any_retguard_p(defs: Val, tfn: Val) -> Val {
    if defs.is_none() {
        None
    } else if al_truthy(&({
        let d = head(defs);
        (
            (nth(5, d)).is_none() &&
            (
                (!(nth(0, d) == tfn)) &&
                ((nth(2, d) == 1) && (pairp(nth(7, d)) && (tail(nth(7, d))).is_none()))
            )
        )
    })) {
        true
    } else {
        xa_air_l_cw_any_retguard_p(tail(defs), tfn)
    }
}

/// Closed-world guard elision over resolved `(fn-sigs defs)`: disabled under `--trace` and `--no-typecheck`.
pub fn xa_air_l_cw_apply(sd: Val, cmod: Val, tfn: Val) -> Val {
    let fn_sigs = nth(0, sd);
    let defs = nth(1, sd);
    if ((!xa_cmod_trace_fn(cmod).is_none()) || al_truthy(&(xa_cmod_no_typecheck_p(cmod)))) {
        vec![fn_sigs, xa_air_l_cw_strip_defs(defs, None)]
    } else {
        let cands = xa_air_l_cw_cands(defs, xa_cmod_xcmlocals(cmod), xa_air_l_cw_export_set(xa_cmod_xcmexports(cmod), HashMap::new()), tfn, HashMap::new());
        if ((cands.len() == 0) && (!(al_truthy(&(xa_air_l_cw_any_retguard_p(defs, tfn)))))) {
            vec![fn_sigs, xa_air_l_cw_strip_defs(defs, None)]
        } else {
            let sqs = xa_air_l_cw_setq_sets(defs, None);
            let ir = xa_air_l_cw_infer_defs(defs, sqs, HashMap::new(), None);
            let names = tail(ir);
            let bottoms = xa_air_l_cw_bot_kinds(names, HashMap::new());
            let ctx0 = vec![
                cands,
                fn_sigs,
                HashMap::new(),
                HashMap::new(),
                bottoms,
                HashMap::new(),
                None,
                None,
                HashMap::new()
            ];
            let fx = xa_air_l_cw_fix(names, bottoms, head(ir), ctx0, al_wrap((al_wrap((8 * xa_list_len(names))) + 64)), HashMap::new());
            let ctx1 = head(fx);
            let sctx = vec![
                cands,
                fn_sigs,
                xa_air_l_cw_init_proofs(map_keys(cands), cands, HashMap::new()),
                HashMap::new(),
                ctx1[4],
                HashMap::new(),
                None,
                None,
                ctx1[8]
            ];
            let sr = if tail(fx).is_none() {
                xa_air_l_cw_scan_defs(defs, sqs, sctx, HashMap::new())
            } else {
                xa_air_l_cw_scan_logged(defs, sqs, head(ir), tail(fx), sctx, HashMap::new())
            };
            vec![
                xa_air_l_rcc_apply(defs, head(sr), fn_sigs),
                xa_air_l_cw_rewrite_defs(defs, head(sr), tail(sr), cmod, tfn, None)
            ]
        }
    }
}

/// Extract function definitions and top-level forms from a compiler module (`cmod`), append `xa_main`,
/// and resolve return arities.
pub fn xa_air_l_scan_cmod(cmod0: Val, top_fn: Val, ext_sigs: Val) -> Val {
    let cmod = xa_rstl_lower_cmod(cmod0);
    let tfn = (if top_fn.is_none() { "xa_main" } else { (if (stringp(top_fn) && (top_fn.len() > 0)) { top_fn } else { {
        let ts = xa_air_ident_str(top_fn);
        if stringp(ts) {
            ts
        } else {
            "xa_main"
        }
    } }) });
    let tt = xa_cmod_typtbl(cmod);
    let ftypes = (if tt.is_none() { None } else { head(tt) });
    let ffi = xa_cmod_ffi(cmod);
    let exts = (if pairp(ffi) { head(ffi) } else { None });
    let sigs_seed = xa_air_l_cmod_add_externs(exts, (if ext_sigs.is_none() { HashMap::new() } else { ext_sigs }));
    let dr = xa_air_l_cmod_scan_defs_loop(xa_cmod_xcmfunord(cmod), xa_cmod_xcmfuns(cmod), cmod, ftypes, xa_cmod_fncaps(cmod), xa_cmod_trace_fn(cmod), sigs_seed, None);
    if al_truthy(&(xa_air_err_p(dr))) {
        dr
    } else {
        let fn_sigs0 = head(tail(dr));
        let defs_rev = tail(tail(dr));
        let tops = xa_cmod_xcmtops(cmod);
        let sr = if tops.is_none() {
            xa_air_ok(xa_air_l_resolve_retcnts(reverse(defs_rev), fn_sigs0))
        } else {
            xa_air_l_scan_top_loop(tops, fn_sigs0, defs_rev, None, tfn)
        };
        if al_truthy(&(xa_air_err_p(sr))) {
            sr
        } else {
            xa_air_ok(xa_air_l_cw_apply(tail(sr), cmod, tfn))
        }
    }
}

/// Determine module-wide `pureclop` for `cmod` lowering: true when requested because the capability
/// checker (`xa-check-fn-caps-mod`) already validated per-function `!dyn` requirements, so the
/// per-function declared-caps test in `xa-air-l-pure-clo-ok-p` is authoritative even when the
/// module has escaping effectful closures (`" ?xe " = 1`).
pub fn xa_air_l_cmod_pure_clo_p(cmod: Val, pure_clo_verified: Val) -> Val {
    (!pure_clo_verified.is_none())
}

/// Lower an entire compiler module (`cmod`) into a target-independent AIR-H module with converged
/// interprocedural effects.
pub fn xa_air_l_lower_mod_cmod_opts(cmod: Val, top_fn: Val, opts: Val) -> Val {
    let op = xa_air_l_cmod_parse_opts(opts);
    let mod_name = nth(0, op);
    let pure_clo_verified = xa_air_l_cmod_pure_clo_p(cmod, nth(1, op));
    let ext_sigs = nth(2, op);
    let mn = {
        let s = xa_air_ident_str(mod_name);
        if stringp(s) {
            s
        } else {
            "module"
        }
    };
    let tfn = (if top_fn.is_none() { "xa_main" } else { (if (stringp(top_fn) && (top_fn.len() > 0)) { top_fn } else { {
        let ts = xa_air_ident_str(top_fn);
        if stringp(ts) {
            ts
        } else {
            "xa_main"
        }
    } }) });
    let sr = xa_air_l_scan_cmod(cmod, tfn, ext_sigs);
    if al_truthy(&(xa_air_err_p(sr))) {
        sr
    } else {
        let fn_sigs = nth(0, tail(sr));
        let defs = nth(1, tail(sr));
        let cb_map = xa_ffi_collect_callback_map(cmod);
        let has_cb = ((!cb_map.is_none()) && (cb_map.len() > 0));
        let has_ext = al_or(xa_air_l_has_extern_c_sigs_p(fn_sigs), || has_cb);
        let st0 = xa_air_l_mk_st(fn_sigs, xa_air_l_cb_data_tbl(cb_map), None, 0);
        let st0a = xa_air_l_st_set_opts(st0, pure_clo_verified, None, None, tfn);
        let lr = xa_air_l_lower_defs_loop(defs, st0a, None);
        if al_truthy(&(xa_air_err_p(lr))) {
            lr
        } else {
            let fns0 = head(tail(lr));
            let data = tail(tail(lr));
            let fns = xa_air_l_fix_effects_opts(fns0, has_ext);
            let mattrs = if al_truthy(&(has_ext)) {
                vec!["target-independent", "privileged"]
            } else {
                vec!["target-independent"]
            };
            xa_air_ok(xa_air_mk_mod(mn, data, fns, mattrs))
        }
    }
}

/// Public API: lower module forms to AIR-H with a custom entry function name and pure-closure verification flag.
pub fn xa_air_lower_mod_forms_opts(mod_name: Val, forms: Val, top_fn_name: Val, pure_clo_verified: Val) -> Val {
    xa_air_lower_mod_forms_ext(mod_name, forms, top_fn_name, pure_clo_verified, None)
}

/// Public API: lower module forms to AIR-H with a custom entry function name.
pub fn xa_air_lower_mod_forms(mod_name: Val, forms: Val, top_fn_name: Val) -> Val {
    xa_air_lower_mod_forms_opts(mod_name, forms, top_fn_name, None)
}

/// Public API: lower module forms to AIR-H using the default `xa_main` entry function name.
pub fn xa_air_lower_forms(mod_name: Val, forms: Val) -> Val {
    xa_air_lower_mod_forms(mod_name, forms, "xa_main")
}

/// Public API: parse an ALIEN source string and lower it into an AIR-H module.
pub fn xa_air_lower_str(mod_name: Val, src: Val) -> Val {
    if (!stringp(src)) {
        xa_air_err("air-lower: expected string source")
    } else {
        let forms = xa_std_parse_lisp(src);
        xa_air_lower_forms(mod_name, forms)
    }
}

/// Public API: parse, lower to AIR-H, verify, and pretty-print the module as AIR text.
pub fn xa_air_lower_to_text(mod_name: Val, src: Val) -> Val {
    let lr = xa_air_lower_str(mod_name, src);
    if al_truthy(&(xa_air_err_p(lr))) {
        lr
    } else {
        let mod_ = tail(lr);
        let priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(mod_), "privileged");
        let vr = xa_air_verify_mod_opts(mod_, priv_p);
        if head(vr).is_none() {
            xa_air_err(xa_air_l_join_errs(nth(1, vr), ""))
        } else {
            xa_air_ok(xa_air_print_mod(mod_))
        }
    }
}

/// State vector: 6-slot hot (vec vid insts-rev fblks-rev bid blk-hdr cold) + 11-slot cold
/// Hot slots:
///  0: next-vid       1: cur-binsts-rev  2: fblks-rev       3: next-bid
///  4: blk-hdr (nil or (vec bname bparams battrs))           5: cold (11 slots)
/// Cold slots:
///  0: used-vals      1: used-blks       2: subst           3: cur-src
///  4: kind-map       5: data-kind-map   6: f64-unbox-map   7: elide-box-set
///  8: trap-type (nil or (cons bid src))
///  9: vector shape facts (nil or 9-slot vec, see xa-air-h2l-vs-*)
/// 10: block-local `h.f64.unbox` results (used only in their defining block; renamed instead of copied)
pub fn xa_air_h2l_mk_st(used_vals: Val, used_blks: Val, subst: Val) -> Val {
    vec![
        0,
        None,
        None,
        0,
        None,
        vec![
            used_vals,
            used_blks,
            subst,
            None,
            HashMap::new(),
            HashMap::new(),
            HashMap::new(),
            HashMap::new(),
            None,
            None,
            None
        ]
    ]
}

/// Read the next SSA value counter for fresh `l_*` AIR-L virtual registers.
pub fn xa_air_h2l_st_vid(st: Val) -> Val {
    st[0]
}

/// Read the reversed instruction list accumulated in the currently open AIR-L block.
pub fn xa_air_h2l_st_insts(st: Val) -> Val {
    st[1]
}

/// Read the reversed list of finalized raw AIR-L basic blocks for the current function.
pub fn xa_air_h2l_st_fblks(st: Val) -> Val {
    st[2]
}

/// Read the next basic-block counter for fresh `lb_*` AIR-L block labels.
pub fn xa_air_h2l_st_bid(st: Val) -> Val {
    st[3]
}

/// Read the set of pre-existing SSA value names in the function that fresh `l_*` names must skip.
pub fn xa_air_h2l_st_uvals(st: Val) -> Val {
    st[5][0]
}

/// Read the set of pre-existing basic-block labels in the function that fresh `lb_*` names must skip.
pub fn xa_air_h2l_st_ublks(st: Val) -> Val {
    st[5][1]
}

/// Read the variable substitution map collapsing eliminated `h.refine`/`h.check` results to their source
/// SSA values.
pub fn xa_air_h2l_st_subst(st: Val) -> Val {
    st[5][2]
}

/// Read the source-location metadata attached to the AIR-H instruction currently being lowered.
pub fn xa_air_h2l_st_src(st: Val) -> Val {
    st[5][3]
}

/// Read the SSA value-to-kind map used to elide redundant tag checks during H->L lowering.
pub fn xa_air_h2l_st_kmap(st: Val) -> Val {
    st[5][4]
}

/// Read the module data-label-to-kind map used to infer constant kinds from `imm-data` operands.
pub fn xa_air_h2l_st_dkmap(st: Val) -> Val {
    st[5][5]
}

/// Read the per-block map from boxed `val` f64 destinations to their live unboxed `f64` SSA counterparts.
pub fn xa_air_h2l_st_f64map(st: Val) -> Val {
    st[5][6]
}

/// Read the set of f64-producing SSA destinations whose heap box allocation can be elided safely.
pub fn xa_air_h2l_st_elidebox(st: Val) -> Val {
    st[5][7]
}

/// Read the shared per-function trap-block alist `(kind bid . src)`, or `'no-share` inside arena/catch regions.
pub fn xa_air_h2l_st_traptype(st: Val) -> Val {
    st[5][8]
}

/// Rebuild the hot 6-slot H->L state vector with a replacement cold state vector.
pub fn xa_air_h2l_st_with_cold(st: Val, ncold: Val) -> Val {
    vec![st[0], st[1], st[2], st[3], st[4], ncold]
}

/// Advance the hot `l_*` SSA value counter in the H->L state.
pub fn xa_air_h2l_st_set_vid(st: Val, vid: Val) -> Val {
    vec![vid, st[1], st[2], st[3], st[4], st[5]]
}

/// Atomically advance the `l_*` SSA value counter and prepend an emitted AIR-L instruction.
pub fn xa_air_h2l_st_set_vid_inst(st: Val, vid: Val, ins: Val) -> Val {
    vec![vid, cons(ins, st[1]), st[2], st[3], st[4], st[5]]
}

/// Prepend a lowered AIR-L instruction onto the currently open block's reversed instruction list.
pub fn xa_air_h2l_st_push_inst(st: Val, ins: Val) -> Val {
    vec_set(st, 1, cons(ins, st[1]))
}

/// Update the next `lb_*` basic-block ID counter in the hot H->L state.
pub fn xa_air_h2l_st_set_bid(st: Val, bid: Val) -> Val {
    vec![st[0], st[1], st[2], bid, st[4], st[5]]
}

/// Replace the currently open AIR-L block header and instruction list.
pub fn xa_air_h2l_st_set_blk(st: Val, bname: Val, bparams: Val, binsts: Val, battrs: Val) -> Val {
    let hdr = if (bname.is_none() && bparams.is_none() && battrs.is_none()) {
        None
    } else {
        vec![bname, bparams, battrs]
    };
    vec![st[0], binsts, st[2], st[3], hdr, st[5]]
}

/// Append a closed raw AIR-L block to the finished list and clear the open block header and instructions.
pub fn xa_air_h2l_st_add_fblk(st: Val, fblk: Val) -> Val {
    vec![st[0], None, cons(fblk, st[2]), st[3], None, st[5]]
}

/// Set the current source-location tag propagated to all AIR-L instructions emitted for the active H instruction.
pub fn xa_air_h2l_st_set_src(st: Val, src: Val) -> Val {
    let c = st[5];
    if al_eq(c[3], src) {
        st
    } else {
        xa_air_h2l_st_with_cold(st, vec_set(c, 3, src))
    }
}

/// Install the precomputed SSA `kind-map` and module `data-kind-map` into the H->L state.
pub fn xa_air_h2l_st_set_kinds(st: Val, kind_map: Val, data_map: Val) -> Val {
    let c = st[5];
    xa_air_h2l_st_with_cold(st, vec![c[0], c[1], c[2], c[3], kind_map, data_map, c[6], c[7], c[8], c[9], c[10]])
}

/// Replace the intra-block boxed-to-unboxed `f64` tracking map (reset at block boundaries).
pub fn xa_air_h2l_st_set_f64map(st: Val, f64map: Val) -> Val {
    let c = st[5];
    if al_eq(c[6], f64map) {
        st
    } else {
        xa_air_h2l_st_with_cold(st, vec_set(c, 6, f64map))
    }
}

/// Install the precomputed set of f64 destinations whose heap boxing can be elided.
pub fn xa_air_h2l_st_set_elidebox(st: Val, elidebox: Val) -> Val {
    let c = st[5];
    xa_air_h2l_st_with_cold(st, vec_set(c, 7, elidebox))
}

/// Update the shared trap-block registry (or set `'no-share` for functions containing regions).
pub fn xa_air_h2l_st_set_traptype(st: Val, tt: Val) -> Val {
    let c = st[5];
    xa_air_h2l_st_with_cold(st, vec_set(c, 8, tt))
}

/// Read the set of block-local `h.f64.unbox` results.
pub fn xa_air_h2l_st_localf(st: Val) -> Val {
    st[5][10]
}

/// Install the set of block-local `h.f64.unbox` results.
pub fn xa_air_h2l_st_set_localf(st: Val, m: Val) -> Val {
    let c = st[5];
    xa_air_h2l_st_with_cold(st, vec_set(c, 10, m))
}

/// Replace the substitution map (block-local renames are added and dropped around one block).
pub fn xa_air_h2l_st_set_subst(st: Val, subst: Val) -> Val {
    let c = st[5];
    if al_eq(c[2], subst) {
        st
    } else {
        xa_air_h2l_st_with_cold(st, vec_set(c, 2, subst))
    }
}

/// Read the per-function vector shape facts (`xa-air-h2l-vs-analyze`), or nil when disabled.
pub fn xa_air_h2l_st_vs(st: Val) -> Val {
    st[5][9]
}

/// Replace the vector shape facts.
pub fn xa_air_h2l_st_set_vs(st: Val, vs: Val) -> Val {
    let c = st[5];
    xa_air_h2l_st_with_cold(st, vec_set(c, 9, vs))
}

/// Allocate a fresh `l_*` SSA variable name avoiding all pre-existing value names in the function.
pub fn xa_air_h2l_fresh_val(st: Val) -> Val {
    let r = xa_air_l_fresh_val_loop("l_", xa_air_h2l_st_vid(st), xa_air_h2l_st_uvals(st));
    cons(head(r), xa_air_h2l_st_set_vid(st, tail(r)))
}

/// Allocate a fresh `lb_*` basic-block label avoiding all pre-existing block labels in the function.
pub fn xa_air_h2l_fresh_blk(st: Val) -> Val {
    let r = xa_air_l_fresh_val_loop("lb_", xa_air_h2l_st_bid(st), xa_air_h2l_st_ublks(st));
    cons(head(r), xa_air_h2l_st_set_bid(st, tail(r)))
}

/// Look up an existing shared trap block entry by trap kind in the function's trap alist.
pub fn xa_air_h2l_trap_find(kind: Val, lst: Val) -> Val {
    if lst.is_none() {
        None
    } else if (head(head(lst)) == kind) {
        head(lst)
    } else {
        xa_air_h2l_trap_find(kind, tail(lst))
    }
}

/// Shared per-function trap blocks, one per trap kind (an alist of (kind bid . src)); 'no-share inside regions.
pub fn xa_air_h2l_ensure_type_trap_blk(kind: Val, src: Val, st: Val) -> Val {
    let cur = xa_air_h2l_st_traptype(st);
    let ent = (if pairp(cur) { xa_air_h2l_trap_find(kind, cur) } else { None });
    if pairp(ent) {
        cons(head(tail(ent)), st)
    } else if al_eq(cur, sym("no-share")) {
        xa_air_h2l_fresh_blk(st)
    } else {
        let brt = xa_air_h2l_fresh_blk(st);
        let tblk = head(brt);
        cons(tblk, xa_air_h2l_st_set_traptype(tail(brt), cons(cons(kind, cons(tblk, src)), cur)))
    }
}

/// Emit a local cold trap block immediately when trap-block sharing is disabled (`'no-share`); no-op when shared.
pub fn xa_air_h2l_finish_local_trap_blk(kind: Val, tblk: Val, src: Val, st: Val) -> Val {
    if al_eq(xa_air_h2l_st_traptype(st), sym("no-share")) {
        xa_air_h2l_emit_trap_blk(tblk, kind, src, st)
    } else {
        st
    }
}

/// Trap block carrying the offending value (kind "i64": typed-i64 guard failure needs the value's type for the message).
/// Always emitted locally (the value is only in scope here), right after the branch that targets it.
pub fn xa_air_h2l_emit_trap_blk_val(bname: Val, trap_kind: Val, vop: Val, src: Val, st: Val) -> Val {
    let __th_1 = st;
    let __th_2 = xa_air_h2l_open_blk(bname, None, vec!["cold"], __th_1);
    xa_air_h2l_close_blk(xa_air_mk_term("trap", vec![vec![sym("imm-sym"), trap_kind], vop], src, None), __th_2)
}

/// Open an AIR-L basic block with empty instructions, explicit parameters, and attributes.
pub fn xa_air_h2l_open_blk(bname: Val, bparams: Val, battrs: Val, st: Val) -> Val {
    xa_air_h2l_st_set_blk(st, bname, bparams, None, battrs)
}

/// Append a pre-constructed AIR-L instruction to the currently open block.
pub fn xa_air_h2l_emit_inst(ins: Val, st: Val) -> Val {
    xa_air_h2l_st_push_inst(st, ins)
}

/// Record a raw block in lowering order, unpacking the shared header only once.
pub fn xa_air_h2l_close_blk(term: Val, st: Val) -> Val {
    let hdr = st[4];
    let insts = reverse(xa_air_h2l_st_insts(st));
    let fblk = if hdr.is_none() {
        vec![None, None, insts, term, None]
    } else {
        vec![hdr[0], hdr[1], insts, term, hdr[2]]
    };
    xa_air_h2l_st_add_fblk(st, fblk)
}

/// Emit an AIR-L instruction carrying the current source location and empty fact list.
pub fn xa_air_h2l_emit(dsts: Val, op: Val, args: Val, attrs: Val, st: Val) -> Val {
    xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, op, args, None, xa_air_h2l_st_src(st), attrs), st)
}

/// Emit an AIR-L instruction preserving explicit type/aliasing facts and attributes.
pub fn xa_air_h2l_emit_facts(dsts: Val, op: Val, args: Val, facts: Val, attrs: Val, st: Val) -> Val {
    xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, op, args, facts, xa_air_h2l_st_src(st), attrs), st)
}

/// Emit a single-destination AIR-L instruction writing into an already-named SSA variable.
pub fn xa_air_h2l_emit_dst(dname: Val, ty: Val, op: Val, args: Val, attrs: Val, st: Val) -> Val {
    xa_air_h2l_emit(vec![vec![dname, ty]], op, args, attrs, st)
}

/// Emit a single-destination AIR-L instruction into a fresh `l_*` SSA variable with no attributes.
pub fn xa_air_h2l_emit_fresh(ty: Val, op: Val, args: Val, st: Val) -> Val {
    let vr = xa_air_l_fresh_val_loop("l_", xa_air_h2l_st_vid(st), xa_air_h2l_st_uvals(st));
    let vn = head(vr);
    let ins = xa_air_mk_inst(vec![vec![vn, ty]], op, args, None, xa_air_h2l_st_src(st), None);
    cons(vn, xa_air_h2l_st_set_vid_inst(st, tail(vr), ins))
}

/// Emit a single-destination AIR-L instruction into a fresh `l_*` SSA variable with explicit attributes.
pub fn xa_air_h2l_emit_fresh_attrs(ty: Val, op: Val, args: Val, attrs: Val, st: Val) -> Val {
    let vr = xa_air_l_fresh_val_loop("l_", xa_air_h2l_st_vid(st), xa_air_h2l_st_uvals(st));
    let vn = head(vr);
    let ins = xa_air_mk_inst(vec![vec![vn, ty]], op, args, None, xa_air_h2l_st_src(st), attrs);
    cons(vn, xa_air_h2l_st_set_vid_inst(st, tail(vr), ins))
}

/// Construct an unconditional AIR-L `jump` terminator forwarding SSA variable arguments.
pub fn xa_air_h2l_jump_term(target: Val, arg_vars: Val, src: Val) -> Val {
    xa_air_mk_term(
        "jump",
        vec![vec![sym("blk-ref"), target, xa_air_l_map_vars(arg_vars, None)]],
        src,
        None
    )
}

/// Construct a conditional AIR-L `br` terminator forwarding branch arguments to both target blocks.
pub fn xa_air_h2l_br_term(cond_v: Val, t_blk: Val, t_args: Val, f_blk: Val, f_args: Val, src: Val) -> Val {
    xa_air_mk_term(
        "br",
        vec![
            vec![sym("var"), cond_v],
            vec![sym("blk-ref"), t_blk, xa_air_l_map_vars(t_args, None)],
            vec![sym("blk-ref"), f_blk, xa_air_l_map_vars(f_args, None)]
        ],
        src,
        None
    )
}

/// Emit a standalone cold basic block terminating immediately with `(trap <kind>)`.
pub fn xa_air_h2l_emit_trap_blk(bname: Val, trap_kind: Val, src: Val, st: Val) -> Val {
    let __th_1 = st;
    let __th_2 = xa_air_h2l_open_blk(bname, None, vec!["cold"], __th_1);
    xa_air_h2l_close_blk(xa_air_mk_term("trap", vec![vec![sym("imm-sym"), trap_kind]], src, None), __th_2)
}

/// Fact / kind helpers for H->L
/// Map each module data label to its runtime kind string (`string`, `f64`, `vec`, `pair`, `bigint`); a string
/// payload of at most 32 bytes is also kept under "$s:<label>" for `xa-air-h2l-short-str-const`.
pub fn xa_air_h2l_build_data_kinds(data: Val, acc: Val) -> Val {
    if data.is_none() {
        acc
    } else {
        let d = head(data);
        xa_air_h2l_build_data_kinds(tail(data), if (pairp(d) && pairp(tail(d)) && stringp(nth(0, d))) {
            {
                let acc1 = xa_sb_put(nth(0, d), (nth(1, d)).to_string(), acc);
                if (((nth(1, d)).to_string() == "string") &&
                    pairp(tail(tail(d))) &&
                    stringp(nth(2, d)) &&
                    ((nth(2, d)).len() <= 32)) {
                    xa_sb_put(concat("$s:", nth(0, d)), nth(2, d), acc1)
                } else {
                    acc1
                }
            }
        } else {
            acc
        })
    }
}

/// Extract the first recognized runtime kind name from an AIR fact list (`"pair"`, `("kind" "pair")`, or the
/// fixnum fact `"fix"`, which maps to kind "fix").
pub fn xa_air_h2l_extract_fact_kind(facts: Val) -> Val {
    if facts.is_none() {
        None
    } else {
        let f = head(facts);
        if stringp(f) {
            if ((f == "fix") || (!xa_air_kind_info(f).is_none())) {
                f
            } else {
                xa_air_h2l_extract_fact_kind(tail(facts))
            }
        } else if (pairp(f) && (head(f).to_string() == "kind") && pairp(tail(f))) {
            (nth(1, f)).to_string()
        } else {
            xa_air_h2l_extract_fact_kind(tail(facts))
        }
    }
}

/// Check whether a variable operand is recorded as having `target-kind` in the function's kind map.
pub fn xa_air_h2l_op_is_kind_p(orig_op: Val, kind_map: Val, target_kind: Val) -> Val {
    (
        al_eq(xa_air_v_op_tag(orig_op), sym("var")) &&
        (xa_sb_get_val(xa_air_v_op_arg1(orig_op), kind_map) == target_kind)
    )
}

/// Normalize short kind aliases (`str`/`sym`/`clo`/`struct`) before kind-disjointness checks.
pub fn xa_air_h2l_norm_kind(k: Val) -> Val {
    if (k == "str") {
        "string"
    } else if (k == "sym") {
        "symbol"
    } else if (k == "clo") {
        "closure"
    } else if (k == "struct") {
        "vec"
    } else {
        k
    }
}

/// Return the known static kind string of a variable operand from `kind-map` or the verifier fact chain, else nil.
pub fn xa_air_h2l_op_known_kind(op: Val, kind_map: Val, valtbl: Val, blocks: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(op), sym("var")))) {
        None
    } else {
        let vn = xa_air_v_op_arg1(op);
        let km = xa_sb_get_val(vn, kind_map);
        if stringp(km) {
            km
        } else if (valtbl.is_none() || blocks.is_none()) {
            None
        } else {
            let kf = xa_air_v_chain_get_fact_loop(vn, "kind", valtbl, blocks, HashMap::new(), 0);
            if kf.is_none() {
                None
            } else {
                tail(kf).to_string()
            }
        }
    }
}

/// Test whether a value statically known to have kind `known` (or nil if unknown) can possibly match `target`.
pub fn xa_air_h2l_kind_may_be_p(known: Val, target: Val) -> Val {
    if known.is_none() {
        true
    } else {
        let kk = xa_air_h2l_norm_kind(known);
        let tk = xa_air_h2l_norm_kind(target);
        if (kk == tk) {
            true
        } else if (tk == "vec") {
            ((kk == "raw-f64-struct") || (kk == "raw-i64-struct"))
        } else if ((tk == "raw-f64-struct") || (tk == "raw-i64-struct")) {
            (kk == "vec")
        } else if (tk == "pair") {
            (kk == "list")
        } else if (tk == "nil") {
            (kk == "list")
        } else if (tk == "list") {
            ((kk == "pair") || (kk == "nil"))
        } else if (tk == "number") {
            ((kk == "fix") || ((kk == "bigint") || (kk == "f64")))
        } else if ((tk == "fix") || (tk == "bigint") || (tk == "f64")) {
            (kk == "number")
        } else {
            None
        }
    }
}

/// Test whether `op` can possibly have runtime kind `target`, avoiding dead tagged loads on conflicting `(kind ...)` facts.
pub fn xa_air_h2l_op_may_be_kind_p(op: Val, kind_map: Val, valtbl: Val, blocks: Val, target: Val) -> Val {
    xa_air_h2l_kind_may_be_p(xa_air_h2l_op_known_kind(op, kind_map, valtbl, blocks), target)
}

/// Infer the static runtime kind produced by an AIR-H instruction from its facts, opcode, constant
/// payload, or runtime callee.
pub fn xa_air_h2l_inst_kind(op: Val, args: Val, facts: Val, kind_map: Val, data_map: Val) -> Val {
    let fk = xa_air_h2l_extract_fact_kind(facts);
    if (!fk.is_none()) {
        fk
    } else if (op == "h.const") {
        if args.is_none() {
            None
        } else {
            let tg = xa_air_v_op_tag(head(args));
            if al_eq(tg, sym("imm-i")) {
                "fix"
            } else if al_eq(tg, sym("imm-nil")) {
                "nil"
            } else if al_eq(tg, sym("imm-sym")) {
                "symbol"
            } else if al_eq(tg, sym("imm-str")) {
                "string"
            } else if al_eq(tg, sym("imm-data")) {
                xa_sb_get_val(xa_air_v_op_arg1(head(args)).to_string(), data_map)
            } else {
                None
            }
        }
    } else if (op == "l.fix.word") {
        "fix"
    } else if al_truthy(&(string_eq_at(op, 0, "l."))) {
        None
    } else if (op == "h.refine") {
        let f1 = (if pairp(tail(args)) { xa_air_v_op_arg1(nth(1, args)) } else { None });
        let rk = (if f1.is_none() { None } else { xa_air_h2l_extract_fact_kind(vec![f1]) });
        if (!rk.is_none()) {
            rk
        } else if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("var"))) {
            xa_sb_get_val(xa_air_v_op_arg1(head(args)), kind_map)
        } else {
            None
        }
    } else if (op == "h.check") {
        if pairp(args) {
            xa_air_v_op_arg1(head(args)).to_string()
        } else {
            None
        }
    } else if (op == "h.cons") {
        "pair"
    } else if (op == "h.vec.new") {
        "vec"
    } else if (op == "h.f64.box") {
        "f64"
    } else if ((op == "h.map.put") || (op == "h.map.put.reuse")) {
        "map"
    } else if ((al_truthy(&(string_eq_at(op, 0, "h.fx."))) &&
            ((!xa_air_h2l_fx_bin_l_op(op).is_none()) ||
                (op == "h.fx.mul") ||
                (op == "h.fx.shl") ||
                (op == "h.fx.shr") ||
                (op == "h.fx.div") ||
                (op == "h.fx.mod"))) ||
        (op == "h.vec.len") ||
        (op == "h.str.len") ||
        (op == "h.str.byte")) {
        "fix"
    } else if (op == "call.rt") {
        let rtn = if (pairp(args) && al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym"))) {
            (xa_air_v_op_arg1(nth(0, args))).to_string()
        } else {
            None
        };
        if ((rtn == "rt_b_f64_add") ||
            (rtn == "rt_b_f64_sub") ||
            (rtn == "rt_b_f64_mul") ||
            (rtn == "rt_b_f64_div") ||
            (rtn == "rt_b_f64_sqrt") ||
            (rtn == "rt_b_f64")) {
            "f64"
        } else if ((rtn == "rt_b_make_map") ||
            (rtn == "rt_b_map_put") ||
            (rtn == "rt_fbip_map_put") ||
            (rtn == "rt_b_map_from_pairs") ||
            (rtn == "rt_b_map_merge") ||
            (rtn == "rt_b_map_del")) {
            "map"
        } else if ((rtn == "rt_b_sym") || (rtn == "rt_b_string_to_symbol") || (rtn == "rt_str_range_to_sym")) {
            "symbol"
        } else if ((rtn == "rt_b_f64_to_str") ||
            (rtn == "rt_b_str") ||
            (rtn == "rt_str_append2") ||
            (rtn == "rt_b_string_append") ||
            (rtn == "rt_b_number_to_string") ||
            (rtn == "rt_b_symbol_to_string") ||
            (rtn == "rt_b_mmap_file") ||
            (rtn == "rt_b_read_file") ||
            (rtn == "rt_b_bytes_concat") ||
            (rtn == "rt_b_strbuf_to_str")) {
            "string"
        } else if ((rtn == "rt_b_vec") || (rtn == "rt_b_vec_set") || (rtn == "rt_fbip_vec_set")) {
            "vec"
        } else if ((rtn == "rt_b_f64_vec_ref") ||
            (rtn == "rt_b_f32_vec_ref") ||
            ((rtn == "rt_b_at") &&
                (xa_list_len(args) == 3) &&
                (al_truthy(&(xa_air_h2l_op_is_kind_p(nth(1, args), kind_map, "f64-vec"))) ||
                    al_truthy(&(xa_air_h2l_op_is_kind_p(nth(1, args), kind_map, "f32-vec")))))) {
            "f64"
        } else if ((rtn == "rt_b_i64_vec_make") ||
            (rtn == "rt_b_i64_vec_from_list") ||
            (rtn == "rt_b_i64_vec_set") ||
            (rtn == "rt_fbip_i64_vec_set")) {
            "i64-vec"
        } else if ((rtn == "rt_b_f64_vec_from_list") ||
            (rtn == "rt_b_f64_vec_set") ||
            (rtn == "rt_fbip_f64_vec_set")) {
            "f64-vec"
        } else if ((rtn == "rt_b_i32_vec_make") ||
            (rtn == "rt_b_i32_vec_from_list") ||
            (rtn == "rt_b_i32_vec_set") ||
            (rtn == "rt_fbip_i32_vec_set")) {
            "i32-vec"
        } else if ((rtn == "rt_b_f32_vec_make") ||
            (rtn == "rt_b_f32_vec_from_list") ||
            (rtn == "rt_b_f32_vec_set") ||
            (rtn == "rt_fbip_f32_vec_set")) {
            "f32-vec"
        } else if ((rtn == "rt_b_u8_vec_make") ||
            (rtn == "rt_b_u8_vec_from_list") ||
            (rtn == "rt_b_u8_vec_set") ||
            (rtn == "rt_fbip_u8_vec_set")) {
            "u8-vec"
        } else if (rtn == "rt_b_future") {
            "future"
        } else if ((rtn == "rt_b_len") ||
            (rtn == "rt_b_length") ||
            (rtn == "rt_b_i64_vec_len") ||
            (rtn == "rt_b_f64_vec_len") ||
            (rtn == "rt_b_i32_vec_len") ||
            (rtn == "rt_b_f32_vec_len") ||
            (rtn == "rt_b_u8_vec_len") ||
            (rtn == "rt_b_i32_vec_ref") ||
            (rtn == "rt_b_u8_vec_ref") ||
            (rtn == "rt_b_vec_len") ||
            (rtn == "rt_b_string_length") ||
            (rtn == "rt_b_bytes_skip_ws") ||
            (rtn == "rt_b_bytes_scan_atom") ||
            (rtn == "rt_b_bytes_find_byte") ||
            (rtn == "rt_b_bytes_u32_at") ||
            (rtn == "rt_b_bytes_find_byte_in") ||
            (rtn == "rt_b_bytes_find_json_special") ||
            (rtn == "rt_b_bytes_skip_json_ws") ||
            (rtn == "rt_b_strbuf_len")) {
            "fix"
        } else {
            None
        }
    } else {
        None
    }
}

/// True when an `h.refine` re-proves a heap kind contradicting the static kind its input already carries, so
/// collapsing the refinement into that input would strip the justification a guarded header or field read at a
/// negative offset needs to pass `xa-air-verify-mod` on the AIR-L module. Such a refinement is lowered as a
/// real AIR-L instruction (both backend kits emit it as a move) instead of being substituted away.
pub fn xa_air_h2l_refine_narrows_p(args: Val, kind_map: Val) -> Val {
    if ((!pairp(args)) || (!pairp(tail(args))) || (!(al_eq(xa_air_v_op_tag(head(args)), sym("var"))))) {
        None
    } else {
        let f1 = xa_air_v_op_arg1(nth(1, args));
        let rk = (if f1.is_none() { None } else { xa_air_h2l_extract_fact_kind(vec![f1]) });
        let pk = xa_sb_get_val(xa_air_v_op_arg1(head(args)), kind_map);
        ((!rk.is_none()) && ((!pk.is_none()) && (!(rk == pk))))
    }
}

/// Seed the kind map from function and block parameter facts, in lowering order.
// local
fn xa_air_h2l_seed_params(ps: Val, kind_map: Val) -> Val {
    if ps.is_none() {
        kind_map
    } else {
        let p = head(ps);
        let pk = xa_air_h2l_extract_fact_kind(nth(2, p));
        xa_air_h2l_seed_params(tail(ps), (if pk.is_none() { kind_map } else { map_put(kind_map, head(p), pk) }))
    }
}

/// Keep function-signature names reserved even in parsed AIR where only block parameters are indexed.
// local
fn xa_air_h2l_reserve_params(ps: Val, used: Val) -> Val {
    if ps.is_none() {
        used
    } else {
        let name = head(head(ps));
        xa_air_h2l_reserve_params(tail(ps), (if used.contains_key(name) { used } else { xa_sb_put(name, true, used) }))
    }
}

/// Shortlist box producers before edge kind propagation. An immediate runtime callee cannot change under SSA substitution.
// local
fn xa_air_h2l_f64_site_p(op: Val, args: Val) -> Val {
    if (op == "h.f64.box") {
        true
    } else {
        if (op == "call.rt") {
            if pairp(args) {
                if al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) {
                    {
                        let callee = xa_air_v_op_arg1(head(args)).to_string();
                        if (callee == "rt_b_at") {
                            true
                        } else {
                            (if (callee == "rt_b_f32_vec_ref") { true } else { string_eq_at(callee, 0, "rt_b_f64") })
                        }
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
}

/// Seed a block's aliases and kinds, and collect only potential box producers and raw unbox definitions.
/// Candidate classification waits until edge kinds and vector-read substitutions are complete.
// local
fn xa_air_h2l_seed_insts(insts: Val, i: Val, n: Val, b: Val, subst: Val, kind_map: Val, sites: Val, localf: Val, data_map: Val) -> Val {
    if (i >= n) {
        vec![subst, kind_map, sites, localf]
    } else {
        let ins = al_vec_ref(insts, i);
        let dsts = xa_air_inst_dsts(ins);
        if (dsts.is_none() || (!tail(dsts).is_none())) {
            xa_air_h2l_seed_insts(insts, al_wrap((i + 1)), n, b, subst, kind_map, sites, localf, data_map)
        } else {
            let dnm = head(head(dsts));
            let op0 = xa_air_inst_op(ins);
            let op = (if stringp(op0) { op0 } else { op0.to_string() });
            let args = xa_air_inst_args(ins);
            let ns = (if ((op == "h.refine") && pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("var"))) { if al_truthy(&(xa_air_h2l_refine_narrows_p(args, kind_map))) {
                subst
            } else {
                map_put(subst, dnm, xa_air_v_op_arg1(head(args)))
            } } else { (if ((op == "h.check") && pairp(tail(args)) && al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))) { map_put(subst, dnm, xa_air_v_op_arg1(nth(1, args))) } else { subst }) });
            let ik = xa_air_h2l_inst_kind(op, args, xa_air_inst_facts(ins), kind_map, data_map);
            let nkm = (if ik.is_none() { kind_map } else { map_put(kind_map, dnm, ik) });
            let nl = (if (op == "h.f64.unbox") { map_put(localf, dnm, b) } else { localf });
            let nsites = (if al_truthy(&(xa_air_h2l_f64_site_p(op, args))) { cons(cons(b, ins), sites) } else { sites });
            xa_air_h2l_seed_insts(insts, al_wrap((i + 1)), n, b, ns, nkm, nsites, nl, data_map)
        }
    }
}

/// Seed H-to-L metadata in block order, reusing the AIR function's existing name indices for fresh-name checks.
// local
fn xa_air_h2l_seed_blks(blocks: Val, b: Val, nb: Val, subst: Val, kind_map: Val, sites: Val, localf: Val, data_map: Val) -> Val {
    if (b >= nb) {
        vec![subst, kind_map, sites, localf]
    } else {
        let blk = al_vec_ref(blocks, b);
        let km = xa_air_h2l_seed_params(xa_air_blk_params(blk), kind_map);
        let insts = xa_air_blk_insts(blk);
        let r = xa_air_h2l_seed_insts(insts, 0, insts.len(), b, subst, km, sites, localf, data_map);
        xa_air_h2l_seed_blks(blocks, al_wrap((b + 1)), nb, head(r), nth(1, r), nth(2, r), nth(3, r), data_map)
    }
}

/// Propagate known kinds (fixnum immediates or typed variables) from a single predecessor's branch
/// arguments to target block parameters.
pub fn xa_air_h2l_prop_param_kinds(params: Val, args: Val, kind_map: Val) -> Val {
    if (params.is_none() || args.is_none()) {
        kind_map
    } else {
        let pnm = nth(0, head(params));
        let a = head(args);
        let ak = (if al_eq(xa_air_v_op_tag(a), sym("imm-i")) { "fix" } else { (if al_eq(xa_air_v_op_tag(a), sym("var")) { xa_sb_get_val(xa_air_v_op_arg1(a), kind_map) } else { None }) });
        let nkm = if ((!ak.is_none()) && (xa_sb_has_p(pnm, kind_map)).is_none()) {
            xa_sb_put(pnm, ak, kind_map)
        } else {
            kind_map
        };
        xa_air_h2l_prop_param_kinds(tail(params), tail(args), nkm)
    }
}

/// Propagate kinds along a non-handler block's only forward edge. Instruction-level targets may have extra edges.
// local
fn xa_air_h2l_prop_single_pred(blocks: Val, b: Val, nb: Val, emap: Val, irefs: Val, kind_map: Val) -> Val {
    if (b >= nb) {
        kind_map
    } else {
        let blk = al_vec_ref(blocks, b);
        let ps = xa_air_blk_params(blk);
        let bname = xa_air_blk_name(blk);
        let edges = (if pairp(ps) { emap.get(bname) } else { None });
        let edge = (if (pairp(edges) && tail(edges).is_none()) { head(edges) } else { None });
        let nkm = if (pairp(edge) &&
                (head(edge) < b) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))))) &&
                (!irefs.contains_key(bname)) &&
                (xa_list_len(ps) == xa_list_len(tail(edge)))) {
            xa_air_h2l_prop_param_kinds(ps, tail(edge), kind_map)
        } else {
            kind_map
        };
        xa_air_h2l_prop_single_pred(blocks, al_wrap((b + 1)), nb, emap, irefs, nkm)
    }
}

/// Record terminator edges as target -> list of (source index . arguments), including repeated switch targets.
// local
fn xa_air_h2l_rec_edge_args(ops: Val, b: Val, emap: Val) -> Val {
    if ops.is_none() {
        emap
    } else {
        let opnd = head(ops);
        if al_eq(xa_air_v_op_tag(opnd), sym("blk-ref")) {
            let tname = nth(1, opnd);
            xa_air_h2l_rec_edge_args(tail(ops), b, map_put(emap, tname, cons(cons(b, nth(2, opnd)), emap.get(tname))))
        } else if (pairp(opnd) && al_eq(head(opnd), sym("sw-arm"))) {
            xa_air_h2l_rec_edge_args(cons(nth(2, opnd), tail(ops)), b, emap)
        } else {
            xa_air_h2l_rec_edge_args(tail(ops), b, emap)
        }
    }
}

/// Add the blocks named by blk-ref operands (bare or inside sw-arm groups) of one non-terminator instruction (catch
/// handlers, h.case arms) to `acc`.
pub fn xa_air_h2l_mark_inst_blkrefs(ops: Val, acc: Val) -> Val {
    if ops.is_none() {
        acc
    } else {
        let o = head(ops);
        let tag = (if pairp(o) { head(o) } else { None });
        if al_eq(tag, sym("blk-ref")) {
            xa_air_h2l_mark_inst_blkrefs(tail(ops), xa_sb_put(head(tail(o)), true, acc))
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_h2l_mark_inst_blkrefs(cons(nth(2, o), tail(ops)), acc)
        } else {
            xa_air_h2l_mark_inst_blkrefs(tail(ops), acc)
        }
    }
}

/// Collect instruction-level edges, region barriers and vector-shape eligibility in one walk.
/// Once an instruction names a block or opens/closes a region, vector analysis is disabled.
// local
fn xa_air_h2l_scan_inst_meta(insts: Val, i: Val, n: Val, subst: Val, valtbl: Val, blocks: Val, irefs: Val, region: Val, cls: Val) -> Val {
    if (i >= n) {
        vec![irefs, region, cls]
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let args = xa_air_inst_args(ins);
        let next_refs = xa_air_h2l_mark_inst_blkrefs(args, irefs);
        let next_region = if al_truthy(&(region)) {
            region
        } else {
            (
                (op == "h.arena.enter") ||
                ((op == "h.arena.exit") || ((op == "h.catch.enter") || (op == "h.catch.exit")))
            )
        };
        let next_cls = (if (al_truthy(&(next_region)) || (!next_refs.is_none())) { sym("none") } else { (if al_eq(cls, sym("fbip")) { cls } else { (if al_truthy(&(xa_air_h2l_vs_fbip_p(op, args))) { sym("fbip") } else { (if (al_eq(cls, sym("none")) && (!(xa_air_h2l_vs_desc(op, ins, subst, valtbl, blocks)).is_none())) { sym("ok") } else { cls }) }) }) });
        xa_air_h2l_scan_inst_meta(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, next_refs, next_region, next_cls)
    }
}

/// Compute ((terminator edges . instruction edges) region? vector-class) for one AIR-H function.
// local
fn xa_air_h2l_scan_meta(blocks: Val, b: Val, nb: Val, subst: Val, valtbl: Val, emap: Val, irefs: Val, region: Val, cls: Val) -> Val {
    if (b >= nb) {
        vec![cons(emap, (if irefs.is_none() { HashMap::new() } else { irefs })), region, cls]
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let insts = xa_air_blk_insts(blk);
        let nemap = (if term.is_none() { emap } else { xa_air_h2l_rec_edge_args(xa_air_term_args(term), b, emap) });
        let meta = xa_air_h2l_scan_inst_meta(insts, 0, insts.len(), subst, valtbl, blocks, irefs, if al_truthy(&(region)) {
            region
        } else {
            xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")
        }, cls);
        xa_air_h2l_scan_meta(blocks, al_wrap((b + 1)), nb, subst, valtbl, nemap, head(meta), nth(1, meta), nth(2, meta))
    }
}

/// True iff every recorded edge passes exactly np arguments.
pub fn xa_air_h2l_mp_edges_arity_p(edges: Val, np: Val) -> Val {
    if edges.is_none() {
        true
    } else if (xa_list_len(tail(head(edges))) == np) {
        xa_air_h2l_mp_edges_arity_p(tail(edges), np)
    } else {
        None
    }
}

/// Param blocks eligible for edge-based kind inference: (bname params edges) for each non-entry, non-handler block
/// that no instruction operand names and whose recorded edges all pass one argument per param.
pub fn xa_air_h2l_mp_cands(blocks: Val, b: Val, nb: Val, emap: Val, irefs: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let blk = al_vec_ref(blocks, b);
        let bname = xa_air_blk_name(blk);
        let ps = xa_air_blk_params(blk);
        let edges = xa_sb_get_val(bname, emap);
        let ok = if pairp(ps) {
            if pairp(edges) {
                if (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))))) {
                    if (xa_sb_get_val(bname, irefs)).is_none() {
                        xa_air_h2l_mp_edges_arity_p(edges, xa_list_len(ps))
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
        };
        xa_air_h2l_mp_cands(blocks, al_wrap((b + 1)), nb, emap, irefs, (if al_truthy(&(ok)) { cons(vec![bname, ps, edges], acc) } else { acc }))
    }
}

/// Add the val-typed params of one candidate block that have no kind yet to the candidate set.
pub fn xa_air_h2l_mp_cset_params(ps: Val, kind_map: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else {
        let pnm = nth(0, head(ps));
        xa_air_h2l_mp_cset_params(tail(ps), kind_map, if (al_truthy(&(xa_sb_has_p(pnm, kind_map))) || (!((nth(1, head(ps))).to_string() == "val"))) {
            acc
        } else {
            xa_sb_put(pnm, true, acc)
        })
    }
}

/// Set of all not-yet-kinded params of the candidate blocks.
pub fn xa_air_h2l_mp_cset(cands: Val, kind_map: Val, acc: Val) -> Val {
    if cands.is_none() {
        acc
    } else {
        xa_air_h2l_mp_cset(tail(cands), kind_map, xa_air_h2l_mp_cset_params(nth(1, head(cands)), kind_map, acc))
    }
}

/// Canonical name of a kind that edge-based param inference propagates (fixnums, the list family, the vector family,
/// strings, symbols, maps and typed vectors; the `str`/`sym` kind aliases of `h.check` canonicalize), else nil. Boxed
/// `f64` stays out: an `f64` param kind selects the unboxed-loop rewrite.
pub fn xa_air_h2l_mp_kind(k: Val) -> Val {
    if (k == "str") {
        "string"
    } else if (k == "sym") {
        "symbol"
    } else if ((k == "fix") ||
        (k == "pair") ||
        (k == "nil") ||
        (k == "list") ||
        (k == "vec") ||
        (k == "struct") ||
        (k == "raw-f64-struct") ||
        (k == "raw-i64-struct") ||
        (k == "string") ||
        (k == "symbol") ||
        (k == "map") ||
        (k == "future") ||
        (k == "i64-vec") ||
        (k == "f64-vec") ||
        (k == "f32-vec") ||
        (k == "i32-vec") ||
        (k == "u8-vec")) {
        k
    } else {
        None
    }
}

/// True for the members of the list family (`pair`, `nil`, `list`).
pub fn xa_air_h2l_mp_list_fam_p(k: Val) -> Val {
    ((k == "pair") || ((k == "nil") || (k == "list")))
}

/// True for the members of the vector family (every one a tag-5 object with subtag 104, 120 or 152).
pub fn xa_air_h2l_mp_vec_fam_p(k: Val) -> Val {
    ((k == "vec") || ((k == "struct") || ((k == "raw-f64-struct") || (k == "raw-i64-struct"))))
}

/// Kind of one edge argument under the current assumption: a propagated kind (`xa-air-h2l-mp-kind`; fixnum literals
/// count as "fix"), 'top (undecided candidate param) or 'none.
pub fn xa_air_h2l_mp_arg_kind(a: Val, kind_map: Val, cset: Val, pk: Val) -> Val {
    let tg = xa_air_v_op_tag(a);
    if al_eq(tg, sym("imm-i")) {
        if al_truthy(&(xa_air_l_fixnum_fits(xa_air_v_op_arg1(a)))) {
            "fix"
        } else {
            sym("none")
        }
    } else if al_eq(tg, sym("imm-nil")) {
        "nil"
    } else if al_eq(tg, sym("var")) {
        let vn = xa_air_v_op_arg1(a);
        let k = xa_sb_get_val(vn, kind_map);
        if (!k.is_none()) {
            let ck = xa_air_h2l_mp_kind(k);
            if ck.is_none() {
                sym("none")
            } else {
                ck
            }
        } else if al_truthy(&(xa_sb_has_p(vn, pk))) {
            xa_sb_get_val(vn, pk)
        } else if al_truthy(&(xa_sb_has_p(vn, cset))) {
            sym("top")
        } else {
            sym("none")
        }
    } else {
        sym("none")
    }
}

/// Lattice join of edge kinds: 'top is the identity, 'none absorbs, equal kinds stay, two members of the list or vector
/// family widen to `list` or `vec`, and any other pair is 'none.
pub fn xa_air_h2l_mp_meet(acc: Val, k: Val) -> Val {
    if al_eq(k, sym("top")) {
        acc
    } else if al_eq(acc, sym("top")) {
        k
    } else if (al_eq(acc, sym("none")) || al_eq(k, sym("none"))) {
        sym("none")
    } else if (acc == k) {
        acc
    } else if (al_truthy(&(xa_air_h2l_mp_list_fam_p(acc))) && al_truthy(&(xa_air_h2l_mp_list_fam_p(k)))) {
        "list"
    } else if (al_truthy(&(xa_air_h2l_mp_vec_fam_p(acc))) && al_truthy(&(xa_air_h2l_mp_vec_fam_p(k)))) {
        "vec"
    } else {
        sym("none")
    }
}

/// Meet of argument j over every edge.
pub fn xa_air_h2l_mp_edges_meet(edges: Val, j: Val, kind_map: Val, cset: Val, pk: Val, acc: Val) -> Val {
    if (edges.is_none() || al_eq(acc, sym("none"))) {
        acc
    } else {
        xa_air_h2l_mp_edges_meet(tail(edges), j, kind_map, cset, pk, xa_air_h2l_mp_meet(acc, xa_air_h2l_mp_arg_kind(nth(j, tail(head(edges))), kind_map, cset, pk)))
    }
}

/// Re-evaluate the candidate params of one block; returns (pk . changed). States only descend (top -> kind -> family
/// kind -> none).
pub fn xa_air_h2l_mp_update_params(ps: Val, j: Val, edges: Val, kind_map: Val, cset: Val, pk: Val, changed: Val) -> Val {
    if ps.is_none() {
        cons(pk, changed)
    } else {
        let pnm = nth(0, head(ps));
        if (!(al_truthy(&(xa_sb_has_p(pnm, cset))))) {
            xa_air_h2l_mp_update_params(tail(ps), al_wrap((j + 1)), edges, kind_map, cset, pk, changed)
        } else {
            let cur = (if al_truthy(&(xa_sb_has_p(pnm, pk))) { xa_sb_get_val(pnm, pk) } else { sym("top") });
            let nk = xa_air_h2l_mp_edges_meet(edges, j, kind_map, cset, pk, sym("top"));
            if (al_eq(nk, sym("top")) || (nk == cur)) {
                xa_air_h2l_mp_update_params(tail(ps), al_wrap((j + 1)), edges, kind_map, cset, pk, changed)
            } else {
                xa_air_h2l_mp_update_params(tail(ps), al_wrap((j + 1)), edges, kind_map, cset, xa_sb_put(pnm, nk, pk), true)
            }
        }
    }
}

/// One pass over all candidate blocks; returns (pk . changed).
pub fn xa_air_h2l_mp_pass(cands: Val, kind_map: Val, cset: Val, pk: Val, changed: Val) -> Val {
    if cands.is_none() {
        cons(pk, changed)
    } else {
        let c = head(cands);
        let r = xa_air_h2l_mp_update_params(nth(1, c), 0, nth(2, c), kind_map, cset, pk, changed);
        xa_air_h2l_mp_pass(tail(cands), kind_map, cset, head(r), tail(r))
    }
}

/// Iterate passes to the greatest fixpoint; a run that has not converged within `iters` passes infers nothing.
pub fn xa_air_h2l_mp_fix(cands: Val, kind_map: Val, cset: Val, pk: Val, iters: Val) -> Val {
    let r = xa_air_h2l_mp_pass(cands, kind_map, cset, pk, None);
    if tail(r).is_none() {
        head(r)
    } else if (iters <= 0) {
        HashMap::new()
    } else {
        xa_air_h2l_mp_fix(cands, kind_map, cset, head(r), al_wrap((iters - 1)))
    }
}

/// Copy the params that settled on a concrete kind into the kind map.
pub fn xa_air_h2l_mp_merge(ks: Val, pk: Val, kind_map: Val) -> Val {
    if ks.is_none() {
        kind_map
    } else {
        let k = xa_sb_get_val(head(ks), pk);
        xa_air_h2l_mp_merge(tail(ks), pk, (if stringp(k) { xa_sb_put(head(ks), k, kind_map) } else { kind_map }))
    }
}

/// Edge-based kinds for params of multi-predecessor blocks (loop headers, joins): a param gets the join of the kinds
/// every incoming terminator edge passes, with params passed around a cycle optimistically assumed to agree until some
/// edge disagrees (`sc` is the edge pair from xa-air-h2l-scan-meta). Lets h2l drop tag checks on loop-carried typed counters,
/// accumulators and lists (a `list` param tested non-nil is a pair).
pub fn xa_air_h2l_prop_multi_pred(blocks: Val, nb: Val, sc: Val, kind_map: Val) -> Val {
    let cands = xa_air_h2l_mp_cands(blocks, 1, nb, head(sc), tail(sc), None);
    let cset = xa_air_h2l_mp_cset(cands, kind_map, HashMap::new());
    if (cset.len() == 0) {
        kind_map
    } else {
        let pk = xa_air_h2l_mp_fix(cands, kind_map, cset, HashMap::new(), al_wrap((al_wrap((3 * cset.len())) + 3)));
        xa_air_h2l_mp_merge(map_keys(pk), pk, kind_map)
    }
}

/// Chase the `h.refine`/`h.check` substitution map up to 64 hops to find the underlying SSA value name.
pub fn xa_air_h2l_resolve_var(vn: Val, subst: Val, steps: Val) -> Val {
    if (steps >= 64) {
        vn
    } else {
        let nv = xa_sb_get_val(vn, subst);
        if nv.is_none() {
            vn
        } else {
            xa_air_h2l_resolve_var(nv, subst, al_wrap((steps + 1)))
        }
    }
}

/// Rewrite SSA variable arguments inside a `blk-ref` operand through the substitution map.
pub fn xa_air_h2l_subst_blkref(opnd: Val, subst: Val) -> Val {
    if (pairp(opnd) && al_eq(head(opnd), sym("blk-ref"))) {
        let args = nth(2, opnd);
        let next = xa_air_h2l_subst_ops(args, subst);
        if al_eq(args, next) {
            opnd
        } else {
            vec![sym("blk-ref"), nth(1, opnd), next]
        }
    } else {
        opnd
    }
}

/// Rewrite a single AIR operand, keeping the original record when an alias does not change it.
pub fn xa_air_h2l_subst_op(opnd: Val, subst: Val) -> Val {
    if (!pairp(opnd)) {
        opnd
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("var")) {
            let v = head(tail(opnd));
            let root = xa_air_h2l_resolve_var(v, subst, 0);
            if al_eq(v, root) {
                opnd
            } else {
                vec![sym("var"), root]
            }
        } else if al_eq(tag, sym("blk-ref")) {
            xa_air_h2l_subst_blkref(opnd, subst)
        } else if al_eq(tag, sym("sw-arm")) {
            let ref_ = nth(2, opnd);
            let next = xa_air_h2l_subst_blkref(ref_, subst);
            if al_eq(ref_, next) {
                opnd
            } else {
                vec![sym("sw-arm"), nth(1, opnd), next]
            }
        } else {
            opnd
        }
    }
}

/// Copy the checked prefix only after finding a changed operand.
// local
fn xa_air_h2l_subst_prefix(ops: Val, stop: Val, acc: Val) -> Val {
    if al_eq(ops, stop) {
        acc
    } else {
        xa_air_h2l_subst_prefix(tail(ops), stop, cons(head(ops), acc))
    }
}

/// Rewrite the suffix once the first alias is found.
// local
fn xa_air_h2l_subst_tail(ops: Val, subst: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        xa_air_h2l_subst_tail(tail(ops), subst, cons(xa_air_h2l_subst_op(head(ops), subst), acc))
    }
}

/// Find the first changed operand, returning the input list without allocation if nothing changes.
// local
fn xa_air_h2l_subst_scan(ops: Val, orig: Val, subst: Val) -> Val {
    if ops.is_none() {
        orig
    } else {
        let next = xa_air_h2l_subst_op(head(ops), subst);
        if al_eq(next, head(ops)) {
            xa_air_h2l_subst_scan(tail(ops), orig, subst)
        } else {
            xa_air_h2l_subst_tail(tail(ops), subst, cons(next, xa_air_h2l_subst_prefix(orig, ops, None)))
        }
    }
}

/// Reuse the original operand list unless the refine/check map actually rewrites it.
pub fn xa_air_h2l_subst_ops(ops: Val, subst: Val) -> Val {
    if (ops.is_none() || (subst.len() == 0)) {
        ops
    } else {
        xa_air_h2l_subst_scan(ops, ops, subst)
    }
}

/// Kind classification for h.is / h.check
/// Classify an AIR kind name into its low-level representation test: exact word (`nil`), 3-bit low tag,
/// heap header subtag list, `list`, or `number`.
pub fn xa_air_h2l_kind_spec(k: Val) -> Val {
    if (k == "nil") {
        cons(sym("word"), 7)
    } else if (k == "fix") {
        cons(sym("tag"), 0)
    } else if (k == "pair") {
        cons(sym("tag"), 1)
    } else if ((k == "string") || (k == "str")) {
        cons(sym("tag"), 2)
    } else if ((k == "symbol") || (k == "sym")) {
        cons(sym("tag"), 3)
    } else if ((k == "closure") || (k == "clo")) {
        cons(sym("tag"), 4)
    } else if (k == "bigint") {
        cons(sym("tag"), 6)
    } else if (k == "number") {
        cons(sym("number"), None)
    } else if (k == "list") {
        cons(sym("list"), None)
    } else if (k == "cell") {
        cons(sym("subtags"), vec![40])
    } else if (k == "f64-vec") {
        cons(sym("subtags"), vec![56])
    } else if (k == "pid") {
        cons(sym("subtags"), vec![72])
    } else if (k == "f32-vec") {
        cons(sym("subtags"), vec![88])
    } else if ((k == "vec") || (k == "struct")) {
        cons(sym("subtags"), vec![104, 120, 152])
    } else if (k == "raw-f64-struct") {
        cons(sym("subtags"), vec![120])
    } else if (k == "i64-vec") {
        cons(sym("subtags"), vec![136])
    } else if (k == "raw-i64-struct") {
        cons(sym("subtags"), vec![152])
    } else if (k == "map") {
        cons(sym("subtags"), vec![168])
    } else if (k == "future") {
        cons(sym("subtags"), vec![176])
    } else if (k == "i32-vec") {
        cons(sym("subtags"), vec![184])
    } else if (k == "slice") {
        cons(sym("subtags"), vec![200])
    } else if (k == "strbuf") {
        cons(sym("subtags"), vec![208])
    } else if (k == "f64") {
        cons(sym("subtags"), vec![216])
    } else if (k == "hnode") {
        cons(sym("subtags"), vec![232])
    } else if (k == "u8-vec") {
        cons(sym("subtags"), vec![248])
    } else {
        None
    }
}

/// Refine a value on the edge where its 3-bit pointer tag was just proven to be 5, so the header read at `-5`
/// stays inside the window `xa-air-verify-mod` checks even when the value still carries a disjoint static kind
/// fact. A union member guard reaches exactly that: `(or f64 str)` tests the `f64` subtag on a value the
/// compiler already knows is a string. Non-variable operands carry no facts and pass through unchanged.
pub fn xa_air_h2l_refine_tag5(x_op: Val, st: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(x_op), sym("var")))) {
        cons(x_op, st)
    } else {
        let rr = xa_air_h2l_emit_fresh("val", "h.refine", vec![x_op, vec![sym("imm-fact"), vec!["tag", 5]]], st);
        cons(vec![sym("var"), head(rr)], tail(rr))
    }
}

/// Emit a short-circuiting chain of `l.eq` branches checking an object's masked header subtag against one
/// or more valid subtag codes.
pub fn xa_air_h2l_emit_subtag_loop(subv: Val, subtags: Val, jblk: Val, src: Val, st: Val) -> Val {
    let st1 = head(subtags);
    let rem = tail(subtags);
    if rem.is_none() {
        let cr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), subv], vec![sym("imm-i"), st1]], st);
        let st2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(cr)], src), tail(cr));
        st2
    } else {
        let cr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), subv], vec![sym("imm-i"), st1]], st);
        let brn = xa_air_h2l_fresh_blk(tail(cr));
        let nblk = head(brn);
        let __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), jblk, vec![head(cr)], nblk, None, src), tail(brn));
        let __th_2 = xa_air_h2l_open_blk(nblk, None, None, __th_1);
        xa_air_h2l_emit_subtag_loop(subv, rem, jblk, src, __th_2)
    }
}

/// Choose the destination `b1` SSA variable name for a multi-block `h.is` join block (reusing `dst-opt`
/// or allocating fresh).
pub fn xa_air_h2l_emit_is_join_res(dst_opt: Val, st: Val) -> Val {
    if dst_opt.is_none() {
        xa_air_h2l_fresh_val(st)
    } else {
        cons(dst_opt, st)
    }
}

/// Lower an `h.is` / `h.check` runtime kind test into AIR-L low-tag, word, or tag-5 header subtag comparisons.
pub fn xa_air_h2l_emit_is(kind: Val, x_op: Val, dst_opt: Val, st: Val) -> Val {
    let spec = xa_air_h2l_kind_spec(kind);
    let known = xa_air_h2l_op_known_kind(x_op, xa_air_h2l_st_kmap(st), None, None);
    let src = xa_air_h2l_st_src(st);
    if (spec.is_none() || (!(al_truthy(&(xa_air_h2l_kind_may_be_p(known, kind)))))) {
        if dst_opt.is_none() {
            xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 1]], st)
        } else {
            cons(
                dst_opt,
                xa_air_h2l_emit_dst(dst_opt, "b1", "l.eq", vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 1]], None, st)
            )
        }
    } else if (al_eq(head(spec), sym("number")) &&
        ((known == "fix") || (known == "bigint") || (known == "f64") || (known == "number"))) {
        if dst_opt.is_none() {
            xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]], st)
        } else {
            cons(
                dst_opt,
                xa_air_h2l_emit_dst(dst_opt, "b1", "l.eq", vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]], None, st)
            )
        }
    } else {
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], st);
        let wv = head(wr);
        let st1 = tail(wr);
        if al_eq(head(spec), sym("word")) {
            if dst_opt.is_none() {
                xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), wv], vec![sym("imm-i"), tail(spec)]], st1)
            } else {
                cons(
                    dst_opt,
                    xa_air_h2l_emit_dst(dst_opt, "b1", "l.eq", vec![vec![sym("var"), wv], vec![sym("imm-i"), tail(spec)]], None, st1)
                )
            }
        } else if al_eq(head(spec), sym("tag")) {
            let tr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), wv], vec![sym("imm-i"), 7]], st1);
            let tv = head(tr);
            let st2 = tail(tr);
            if dst_opt.is_none() {
                xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), tv], vec![sym("imm-i"), tail(spec)]], st2)
            } else {
                cons(
                    dst_opt,
                    xa_air_h2l_emit_dst(dst_opt, "b1", "l.eq", vec![vec![sym("var"), tv], vec![sym("imm-i"), tail(spec)]], None, st2)
                )
            }
        } else if al_eq(head(spec), sym("list")) {
            let nr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), wv], vec![sym("imm-i"), 7]], st1);
            let is_nil = head(nr);
            let brp = xa_air_h2l_fresh_blk(tail(nr));
            let pblk = head(brp);
            let brj = xa_air_h2l_fresh_blk(tail(brp));
            let jblk = head(brj);
            let st2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(is_nil, jblk, vec![is_nil], pblk, None, src), tail(brj));
            let st3 = xa_air_h2l_open_blk(pblk, None, None, st2);
            let tr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), wv], vec![sym("imm-i"), 7]], st3);
            let pr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tr)], vec![sym("imm-i"), 1]], tail(tr));
            let st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(pr)], src), tail(pr));
            let rr = xa_air_h2l_emit_is_join_res(dst_opt, st4);
            let rv = head(rr);
            cons(rv, xa_air_h2l_open_blk(jblk, vec![vec![rv, "b1", None]], None, tail(rr)))
        } else if al_eq(head(spec), sym("subtags")) {
            let tr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), wv], vec![sym("imm-i"), 7]], st1);
            let t5r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tr)], vec![sym("imm-i"), 5]], tail(tr));
            let is_t5 = head(t5r);
            let brh = xa_air_h2l_fresh_blk(tail(t5r));
            let hblk = head(brh);
            let brj = xa_air_h2l_fresh_blk(tail(brh));
            let jblk = head(brj);
            let st2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(is_t5, hblk, None, jblk, vec![is_t5], src), tail(brj));
            let st3 = xa_air_h2l_open_blk(hblk, None, None, st2);
            let rfr = xa_air_h2l_refine_tag5(x_op, st3);
            let hr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], head(rfr), vec![sym("imm-i"), -5]], tail(rfr));
            let sr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(hr)], vec![sym("imm-i"), 248]], tail(hr));
            let st4 = xa_air_h2l_emit_subtag_loop(head(sr), tail(spec), jblk, src, tail(sr));
            let rr = xa_air_h2l_emit_is_join_res(dst_opt, st4);
            let rv = head(rr);
            cons(rv, xa_air_h2l_open_blk(jblk, vec![vec![rv, "b1", None]], None, tail(rr)))
        } else {
            let tr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), wv], vec![sym("imm-i"), 7]], st1);
            let tg = head(tr);
            let fr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), tg], vec![sym("imm-i"), 0]], tail(tr));
            let is_fix = head(fr);
            let brb = xa_air_h2l_fresh_blk(tail(fr));
            let bblk = head(brb);
            let br5 = xa_air_h2l_fresh_blk(tail(brb));
            let t5blk = head(br5);
            let brh = xa_air_h2l_fresh_blk(tail(br5));
            let hblk = head(brh);
            let brj = xa_air_h2l_fresh_blk(tail(brh));
            let jblk = head(brj);
            let st2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(is_fix, jblk, vec![is_fix], bblk, None, src), tail(brj));
            let st3 = xa_air_h2l_open_blk(bblk, None, None, st2);
            let bir = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), tg], vec![sym("imm-i"), 6]], st3);
            let st4 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bir), jblk, vec![head(bir)], t5blk, None, src), tail(bir));
            let st5 = xa_air_h2l_open_blk(t5blk, None, None, st4);
            let t5r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), tg], vec![sym("imm-i"), 5]], st5);
            let st6 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(t5r), hblk, None, jblk, vec![head(t5r)], src), tail(t5r));
            let st7 = xa_air_h2l_open_blk(hblk, None, None, st6);
            let rfr = xa_air_h2l_refine_tag5(x_op, st7);
            let hr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], head(rfr), vec![sym("imm-i"), -5]], tail(rfr));
            let sr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(hr)], vec![sym("imm-i"), 248]], tail(hr));
            let f64r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(sr)], vec![sym("imm-i"), 216]], tail(sr));
            let st8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(f64r)], src), tail(f64r));
            let rr = xa_air_h2l_emit_is_join_res(dst_opt, st8);
            let rv = head(rr);
            cons(rv, xa_air_h2l_open_blk(jblk, vec![vec![rv, "b1", None]], None, tail(rr)))
        }
    }
}

/// Constant fixnum, known-fixnum, and power-of-2 helpers
/// Resolve an SSA operand back to its compile-time 61-bit fixnum immediate `(t . n)` if defined by
/// `h.const`, else nil.
pub fn xa_air_h2l_const_fixnum(opnd: Val, valtbl: Val, blocks: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) {
        None
    } else {
        let ve = xa_air_v_val_entry(xa_air_v_op_arg1(opnd), valtbl);
        if ve.is_none() {
            None
        } else {
            let def_site = tail(tail(tail(ve)));
            let def_inst = tail(def_site);
            let op0 = head(tail(def_inst));
            if (!((if stringp(op0) { op0 } else { op0.to_string() }) == "h.const")) {
                None
            } else {
                let b = head(def_site);
                let i = head(def_inst);
                if ((b >= 0) && (i >= 0)) {
                    let blk = xa_air_v_blk_at(blocks, b);
                    let inst = xa_air_v_inst_at(xa_air_blk_insts(blk), i);
                    let iargs = xa_air_inst_args(inst);
                    if (pairp(iargs) && al_eq(xa_air_v_op_tag(head(iargs)), sym("imm-i"))) {
                        let n = xa_air_v_op_arg1(head(iargs));
                        if (numberp(n) && (!f64p(n)) && al_truthy(&(xa_air_l_fixnum_fits(n)))) {
                            cons(true, n)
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
        }
    }
}

/// Check whether an operand is statically known to hold a tagged fixnum via immediate, `fix` fact chain,
/// or `h.const`.
pub fn xa_air_h2l_op_known_fix_p(opnd: Val, valtbl: Val, blocks: Val) -> Val {
    let tg = xa_air_v_op_tag(opnd);
    if al_eq(tg, sym("imm-i")) {
        xa_air_l_fixnum_fits(xa_air_v_op_arg1(opnd))
    } else if al_eq(tg, sym("var")) {
        let vn = xa_air_v_op_arg1(opnd);
        al_or(
            xa_air_v_chain_has_fact_loop(vn, "fix", valtbl, blocks, HashMap::new(), 0),
            || (!(xa_air_h2l_const_fixnum(opnd, valtbl, blocks)).is_none())
        )
    } else {
        None
    }
}

/// Check whether an SSA operand is directly produced by `h.vec.new` (guaranteeing standard boxed vector
/// layout, subtag 104).
pub fn xa_air_h2l_known_vec_new_p(opnd: Val, valtbl: Val) -> Val {
    if al_eq(xa_air_v_op_tag(opnd), sym("var")) {
        {
            let ve = xa_air_v_val_entry(xa_air_v_op_arg1(opnd), valtbl);
            ((!ve.is_none()) && ((nth(5, ve)).to_string() == "h.vec.new"))
        }
    } else {
        None
    }
}

/// Repeatedly divide by 2 to find the exponent `k` (<= 59) of a power-of-two integer, or return -1.
pub fn xa_air_h2l_pow2_exp_loop(n: Val, k: i64) -> i64 {
    if (k > 59) {
        -1
    } else if (n == 1) {
        k
    } else if (!(al_mod(n, 2) == 0)) {
        -1
    } else {
        xa_air_h2l_pow2_exp_loop(al_div(n, 2), al_wrap((k + 1)))
    }
}

/// Return `k >= 1` when `n` is a positive integer power of two (`2^k`), or -1 otherwise.
pub fn xa_air_h2l_pow2_exp(n: Val) -> i64 {
    if ((!numberp(n)) || f64p(n) || (n <= 1)) {
        -1
    } else {
        xa_air_h2l_pow2_exp_loop(n, 0)
    }
}

/// Compute `2^k` iteratively for building power-of-two modulo bitmasks.
pub fn xa_air_h2l_pow2_val_loop(k: i64, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else {
        xa_air_h2l_pow2_val_loop(al_wrap((k - 1)), (acc * 2))
    }
}

/// Extract a tagged fixnum operand's 64-bit bit pattern (folded to `n * 8` when constant, or via `l.val.bits`).
pub fn xa_air_h2l_fx_unbox(opnd: Val, cnst: Val, st: Val) -> Val {
    if (!cnst.is_none()) {
        cons(vec![sym("imm-i"), (tail(cnst) * 8)], st)
    } else {
        let r = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![opnd], st);
        cons(vec![sym("var"), head(r)], tail(r))
    }
}

/// Emit the minimal low-3-bit tag-zero check covering only operands not statically proven to be fixnums.
pub fn xa_air_h2l_fx_tag_cond(wa_op: Val, wb_op: Val, a_fix: Val, b_fix: Val, st: Val) -> Val {
    if (al_truthy(&(a_fix)) && al_truthy(&(b_fix))) {
        cons(None, st)
    } else if al_truthy(&(a_fix)) {
        let andr = xa_air_h2l_emit_fresh("i64", "l.and", vec![wb_op, vec![sym("imm-i"), 7]], st);
        let okr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(andr)], vec![sym("imm-i"), 0]], tail(andr));
        cons(head(okr), tail(okr))
    } else if al_truthy(&(b_fix)) {
        let andr = xa_air_h2l_emit_fresh("i64", "l.and", vec![wa_op, vec![sym("imm-i"), 7]], st);
        let okr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(andr)], vec![sym("imm-i"), 0]], tail(andr));
        cons(head(okr), tail(okr))
    } else {
        let orr = xa_air_h2l_emit_fresh("i64", "l.or", vec![wa_op, wb_op], st);
        let andr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(orr)], vec![sym("imm-i"), 7]], tail(orr));
        let okr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(andr)], vec![sym("imm-i"), 0]], tail(andr));
        cons(head(okr), tail(okr))
    }
}

/// Fixnum guard + op lowering for h.fx.*
/// Unbox two `h.fx.*` operands and emit a branch to an `int` type-trap block if either operand lacks a
/// static fixnum proof.
pub fn xa_air_h2l_guard_fx2(a_op: Val, b_op: Val, a_fix: Val, b_fix: Val, a_const: Val, b_const: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let ar = xa_air_h2l_fx_unbox(a_op, a_const, st);
    let wa_op = head(ar);
    let br = xa_air_h2l_fx_unbox(b_op, b_const, tail(ar));
    let wb_op = head(br);
    let cr = xa_air_h2l_fx_tag_cond(wa_op, wb_op, a_fix, b_fix, tail(br));
    let ok_v = head(cr);
    let st1 = tail(cr);
    if ok_v.is_none() {
        vec![wa_op, wb_op, st1]
    } else {
        let bro = xa_air_h2l_fresh_blk(st1);
        let oblk = head(bro);
        let brt = xa_air_h2l_ensure_type_trap_blk("int", src, tail(bro));
        let tblk = head(brt);
        let __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(ok_v, oblk, None, tblk, None, src), tail(brt));
        let __th_2 = xa_air_h2l_finish_local_trap_blk("int", tblk, src, __th_1);
        let __th_3 = xa_air_h2l_open_blk(oblk, None, None, __th_2);
        vec![wa_op, wb_op, __th_3]
    }
}

/// Map fixnum arithmetic/bitwise AIR-H opcodes whose tagged-word representations operate directly (`add`,
/// `sub`, `and`, `or`, `xor`) to AIR-L ops.
pub fn xa_air_h2l_fx_bin_l_op(op: Val) -> Val {
    if (op == "h.fx.add") {
        "l.add"
    } else if (op == "h.fx.sub") {
        "l.sub"
    } else if (op == "h.fx.and") {
        "l.and"
    } else if (op == "h.fx.or") {
        "l.or"
    } else if (op == "h.fx.xor") {
        "l.xor"
    } else {
        None
    }
}

/// Map fixnum comparison AIR-H opcodes (`h.fx.eq`/`lt`/`le`/`gt`/`ge`) to signed AIR-L integer comparisons.
pub fn xa_air_h2l_fx_cmp_l_op(op: Val) -> Val {
    if (op == "h.fx.eq") {
        "l.eq"
    } else if (op == "h.fx.lt") {
        "l.lt"
    } else if (op == "h.fx.le") {
        "l.le"
    } else if (op == "h.fx.gt") {
        "l.gt"
    } else if (op == "h.fx.ge") {
        "l.ge"
    } else {
        None
    }
}

/// Emit strength-reduced floored division (`sar k` + mask `-8`) or modulo (`and (2^k - 1)*8`) on tagged
/// fixnum words for power-of-two divisors.
pub fn xa_air_h2l_emit_pow2_divmod_body(is_div: Val, wa_op: Val, k: Val, dst_opt: Val, attrs: Val, st: Val) -> Val {
    let rr = if al_truthy(&(is_div)) {
        {
            let sr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![wa_op, vec![sym("imm-i"), k]], st);
            xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(sr)], vec![sym("imm-i"), -8]], tail(sr))
        }
    } else {
        {
            let mask = ((xa_air_h2l_pow2_val_loop(k, 1) - 1) * 8);
            xa_air_h2l_emit_fresh("i64", "l.and", vec![wa_op, vec![sym("imm-i"), mask]], st)
        }
    };
    let fattrs = if al_truthy(&(xa_air_v_has_attr_p(attrs, "tag0"))) {
        attrs
    } else {
        cons(vec!["tag0", true], attrs)
    };
    if dst_opt.is_none() {
        xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), head(rr)]], fattrs, tail(rr))
    } else {
        xa_air_h2l_emit_dst(dst_opt, "val", "l.fix.word", vec![vec![sym("var"), head(rr)]], fattrs, tail(rr))
    }
}

/// Produce -1 when the truncated remainder must be adjusted for a variable divisor, else 0.
/// A fixnum remainder cannot be INT64_MIN: xor/sub can select rem or -rem before testing its sign.
pub fn xa_air_h2l_floor_adjust_mask(rem: Val, bu_op: Val, st: Val) -> Val {
    let sign = xa_air_h2l_emit_fresh("i64", "l.sar", vec![bu_op, vec![sym("imm-i"), 63]], st);
    let sop = vec![sym("var"), head(sign)];
    let flip = xa_air_h2l_emit_fresh("i64", "l.xor", vec![vec![sym("var"), rem], sop], tail(sign));
    let dir = xa_air_h2l_emit_fresh("i64", "l.sub", vec![vec![sym("var"), head(flip)], sop], tail(flip));
    xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(dir)], vec![sym("imm-i"), 63]], tail(dir))
}

/// Branch-free floor fix for a constant divisor d != 0: m = (d > 0 ? rem : -rem) >> 63 is -1 iff rem's sign opposes d
/// (|rem| < |d|, no overflow); the floored result is q + m or rem + (m & d). Returns (i64-var . st).
pub fn xa_air_h2l_floor_adjust_const(is_div: Val, q: Val, rem: Val, d: Val, st: Val) -> Val {
    let tr = if (d > 0) {
        cons(rem, st)
    } else {
        xa_air_h2l_emit_fresh("i64", "l.sub", vec![vec![sym("imm-i"), 0], vec![sym("var"), rem]], st)
    };
    let mr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(tr)], vec![sym("imm-i"), 63]], tail(tr));
    if al_truthy(&(is_div)) {
        xa_air_h2l_emit_fresh("i64", "l.add", vec![vec![sym("var"), q], vec![sym("var"), head(mr)]], tail(mr))
    } else {
        let ar = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(mr)], vec![sym("imm-i"), d]], tail(mr));
        xa_air_h2l_emit_fresh("i64", "l.add", vec![vec![sym("var"), rem], vec![sym("var"), head(ar)]], tail(ar))
    }
}

/// Lower general fixnum floored division or modulo using signed `l.sdiv`/`l.srem` with branchless
/// sign-mismatch floor adjustment.
pub fn xa_air_h2l_emit_floored_divmod_body(is_div: Val, wa_op: Val, wb_op: Val, a_const: Val, b_const: Val, dst_opt: Val, attrs: Val, st: Val) -> Val {
    let aur = if (!a_const.is_none()) {
        cons(vec![sym("imm-i"), tail(a_const)], st)
    } else {
        {
            let r = xa_air_h2l_emit_fresh("i64", "l.sar", vec![wa_op, vec![sym("imm-i"), 3]], st);
            cons(vec![sym("var"), head(r)], tail(r))
        }
    };
    let au_op = head(aur);
    let bur = if (!b_const.is_none()) {
        cons(vec![sym("imm-i"), tail(b_const)], tail(aur))
    } else {
        {
            let r = xa_air_h2l_emit_fresh("i64", "l.sar", vec![wb_op, vec![sym("imm-i"), 3]], tail(aur));
            cons(vec![sym("var"), head(r)], tail(r))
        }
    };
    let bu_op = head(bur);
    let qrr = if al_truthy(&(is_div)) {
        {
            let qr = xa_air_h2l_emit_fresh("i64", "l.sdiv", vec![au_op, bu_op], tail(bur));
            let qv = head(qr);
            let pr = xa_air_h2l_emit_fresh("i64", "l.mul", vec![vec![sym("var"), qv], bu_op], tail(qr));
            let rr = xa_air_h2l_emit_fresh("i64", "l.sub", vec![au_op, vec![sym("var"), head(pr)]], tail(pr));
            vec![qv, head(rr), tail(rr)]
        }
    } else {
        {
            let rr = xa_air_h2l_emit_fresh("i64", "l.srem", vec![au_op, bu_op], tail(bur));
            vec![None, head(rr), tail(rr)]
        }
    };
    let q = nth(0, qrr);
    let rem = nth(1, qrr);
    let selr = if ((!b_const.is_none()) && (!(tail(b_const) == 0))) {
        xa_air_h2l_floor_adjust_const(is_div, q, rem, tail(b_const), nth(2, qrr))
    } else {
        {
            let mr = xa_air_h2l_floor_adjust_mask(rem, bu_op, nth(2, qrr));
            let mask = vec![sym("var"), head(mr)];
            if al_truthy(&(is_div)) {
                xa_air_h2l_emit_fresh("i64", "l.add", vec![vec![sym("var"), q], mask], tail(mr))
            } else {
                let ar = xa_air_h2l_emit_fresh("i64", "l.and", vec![mask, bu_op], tail(mr));
                xa_air_h2l_emit_fresh("i64", "l.add", vec![vec![sym("var"), rem], vec![sym("var"), head(ar)]], tail(ar))
            }
        }
    };
    let shr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(selr)], vec![sym("imm-i"), 3]], tail(selr));
    let fattrs = if al_truthy(&(xa_air_v_has_attr_p(attrs, "tag0"))) {
        attrs
    } else {
        cons(vec!["tag0", true], attrs)
    };
    if dst_opt.is_none() {
        xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), head(shr)]], fattrs, tail(shr))
    } else {
        xa_air_h2l_emit_dst(dst_opt, "val", "l.fix.word", vec![vec![sym("var"), head(shr)]], fattrs, tail(shr))
    }
}

/// Lower `h.fx.div`/`h.fx.mod` with a zero-divisor `div0` trap check (skipped for non-zero constants) and
/// power-of-two fast path.
pub fn xa_air_h2l_emit_fx_divmod(is_div: Val, wa_op: Val, wb_op: Val, a_const: Val, b_const: Val, dst: Val, attrs: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let nb = (if b_const.is_none() { None } else { tail(b_const) });
    let p2k = (if nb.is_none() { -1 } else { xa_air_h2l_pow2_exp(nb) });
    let is_pow2_fast = (if (p2k >= 1) { (if al_truthy(&(is_div)) { is_div } else { (p2k <= 28) }) } else { None });
    let st_body = if ((!nb.is_none()) && (!(nb == 0))) {
        st
    } else {
        {
            let nzr = xa_air_h2l_emit_fresh("b1", "l.ne", vec![wb_op, vec![sym("imm-i"), 0]], st);
            let brd = xa_air_h2l_fresh_blk(tail(nzr));
            let dblk = head(brd);
            let br0 = xa_air_h2l_fresh_blk(tail(brd));
            let zblk = head(br0);
            let __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nzr), dblk, None, zblk, None, src), tail(br0));
            let __th_2 = xa_air_h2l_emit_trap_blk(zblk, "div0", src, __th_1);
            xa_air_h2l_open_blk(dblk, None, None, __th_2)
        }
    };
    if al_truthy(&(is_pow2_fast)) {
        xa_air_h2l_emit_pow2_divmod_body(is_div, wa_op, p2k, dst, attrs, st_body)
    } else {
        xa_air_h2l_emit_floored_divmod_body(is_div, wa_op, wb_op, a_const, b_const, dst, attrs, st_body)
    }
}

/// Split a positive integer into `(s . q)` with `n = 2^s * q` and `q` odd.
pub fn xa_air_h2l_odd_split(n: Val, s: i64) -> Val {
    if (al_mod(n, 2) == 0) {
        xa_air_h2l_odd_split(al_div(n, 2), al_wrap((s + 1)))
    } else {
        cons(s, n)
    }
}

/// One Newton step `x * (2 - q*x) mod 2^64` per call (operands kept non-negative), doubling the correct low
/// bits of the inverse of odd `q`; the seed `q` is right to 3 bits, so 5 steps reach 64.
pub fn xa_air_h2l_u64_inv_loop(q: Val, x: Val, k: i64) -> Val {
    if (k <= 0) {
        x
    } else {
        let w = 18446744073709551616i128;
        let qx = al_mod((q * x), w);
        let f = al_mod(((w + 2) - qx), w);
        xa_air_h2l_u64_inv_loop(q, al_mod((x * f), w), al_wrap((k - 1)))
    }
}

/// The inverse of odd `q` modulo 2^64, in signed i64 form for an `imm-i` operand.
pub fn xa_air_h2l_u64_inv(q: Val) -> Val {
    let x = xa_air_h2l_u64_inv_loop(q, q, 5);
    if (x >= 9223372036854775808i128) {
        (x - 18446744073709551616i128)
    } else {
        x
    }
}

/// `(x . d)` when operand `m` (unsubstituted, so it still names the dividend's `h.fx.mod`) is the result of
/// `(h.fx.mod x C)` for a variable dividend `x` (after substitution) and a constant C whose |C| = d has an odd
/// factor of at least 3 (powers of two keep their cheaper mask lowering), else nil.
pub fn xa_air_h2l_fxmod_def(m_orig: Val, m_op: Val, valtbl: Val, blocks: Val, subst: Val) -> Val {
    if ((!(al_eq(xa_air_v_op_tag(m_orig), sym("var")))) || (!(m_orig == m_op))) {
        None
    } else {
        let ve = xa_air_v_val_entry(xa_air_v_op_arg1(m_orig), valtbl);
        if (ve.is_none() ||
            (!((nth(5, ve)).to_string() == "h.fx.mod")) ||
            (nth(3, ve) < 0) ||
            (nth(4, ve) < 0)) {
            None
        } else {
            let iargs = xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(xa_air_v_blk_at(blocks, nth(3, ve))), nth(4, ve)));
            if (!(pairp(iargs) && pairp(tail(iargs)))) {
                None
            } else {
                let c = xa_air_h2l_const_fixnum(head(tail(iargs)), valtbl, blocks);
                let cv = (if c.is_none() { 0 } else { tail(c) });
                let d = (if (cv < 0) { (0 - cv) } else { cv });
                let x = head(xa_air_h2l_subst_ops(vec![head(iargs)], subst));
                if ((d > 2) && al_eq(xa_air_v_op_tag(x), sym("var")) && (tail(xa_air_h2l_odd_split(d, 0)) > 1)) {
                    cons(x, d)
                } else {
                    None
                }
            }
        }
    }
}

/// `(x . d)` when an `h.fx.eq` compares a qualifying `(h.fx.mod x C)` result (xa-air-h2l-fxmod-def) with the
/// constant 0, on either side, else nil.
pub fn xa_air_h2l_fx_eq0_mod(orig_args: Val, args: Val, a_const: Val, b_const: Val, valtbl: Val, blocks: Val, subst: Val) -> Val {
    if (!(pairp(args) && pairp(tail(args)) && pairp(orig_args) && pairp(tail(orig_args)))) {
        None
    } else if ((!b_const.is_none()) && (tail(b_const) == 0) && a_const.is_none()) {
        xa_air_h2l_fxmod_def(head(orig_args), head(args), valtbl, blocks, subst)
    } else if ((!a_const.is_none()) && (tail(a_const) == 0) && b_const.is_none()) {
        xa_air_h2l_fxmod_def(head(tail(orig_args)), head(tail(args)), valtbl, blocks, subst)
    } else {
        None
    }
}

/// Lower `(fx= (fxmod x C) 0)` to a multiply divisibility test on the dividend (the `h.fx.mod`, which dominates the
/// compare, already checked x's fixnum tag; its value goes dead when the compare was its only use). With |C| = d =
/// 2^s * q, q odd: x' = x + K*d (K*d = ceil(2^60/d)*d) is a non-negative u64 below 2^62 and d | x iff d | x', and
/// d | x' iff rotr64(x' * q^-1 mod 2^64, s) <=u floor((2^64 - 1) / d).
pub fn xa_air_h2l_emit_fx_divisible(x: Val, d: Val, dst: Val, st: Val) -> Val {
    let sq = xa_air_h2l_odd_split(d, 0);
    let s = head(sq);
    let kd = (al_div((1152921504606846975 + d), d) * d);
    let xb = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x], st);
    let xu = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(xb)], vec![sym("imm-i"), 3]], tail(xb));
    let xp = xa_air_h2l_emit_fresh("i64", "l.add", vec![vec![sym("var"), head(xu)], vec![sym("imm-i"), kd]], tail(xu));
    let pr = xa_air_h2l_emit_fresh("i64", "l.mul", vec![vec![sym("var"), head(xp)], vec![sym("imm-i"), xa_air_h2l_u64_inv(tail(sq))]], tail(xp));
    let rr = if (s == 0) {
        pr
    } else {
        {
            let lo = xa_air_h2l_emit_fresh("i64", "l.shr", vec![vec![sym("var"), head(pr)], vec![sym("imm-i"), s]], tail(pr));
            let hi = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(pr)], vec![sym("imm-i"), al_wrap((64 - s))]], tail(lo));
            xa_air_h2l_emit_fresh("i64", "l.or", vec![vec![sym("var"), head(lo)], vec![sym("var"), head(hi)]], tail(hi))
        }
    };
    xa_air_h2l_emit_dst(dst, "b1", "l.ule", vec![vec![sym("var"), head(rr)], vec![sym("imm-i"), al_div(18446744073709551615i128, d)]], None, tail(rr))
}

/// Lower any `h.fx.*` arithmetic, bitwise, shift, comparison, or divmod instruction into guarded AIR-L
/// integer operations.
pub fn xa_air_h2l_emit_fx(op: Val, a_op: Val, b_op: Val, dst: Val, attrs: Val, a_fix: Val, b_fix: Val, a_const: Val, b_const: Val, st: Val) -> Val {
    let gr = xa_air_h2l_guard_fx2(a_op, b_op, a_fix, b_fix, a_const, b_const, st);
    let wa_op = nth(0, gr);
    let wb_op = nth(1, gr);
    let st1 = nth(2, gr);
    let binop = xa_air_h2l_fx_bin_l_op(op);
    let cmpop = xa_air_h2l_fx_cmp_l_op(op);
    let t0_attrs = if al_truthy(&(xa_air_v_has_attr_p(attrs, "tag0"))) {
        attrs
    } else {
        cons(vec!["tag0", true], attrs)
    };
    if (!binop.is_none()) {
        let rr = xa_air_h2l_emit_fresh("i64", binop, vec![wa_op, wb_op], st1);
        xa_air_h2l_emit_dst(dst, "val", "l.fix.word", vec![vec![sym("var"), head(rr)]], t0_attrs, tail(rr))
    } else if (!cmpop.is_none()) {
        xa_air_h2l_emit_dst(dst, "b1", cmpop, vec![wa_op, wb_op], attrs, st1)
    } else if (op == "h.fx.mul") {
        let rr = (if (!a_const.is_none()) { xa_air_h2l_emit_fresh("i64", "l.mul", vec![vec![sym("imm-i"), tail(a_const)], wb_op], st1) } else { (if (!b_const.is_none()) { xa_air_h2l_emit_fresh("i64", "l.mul", vec![wa_op, vec![sym("imm-i"), tail(b_const)]], st1) } else { {
            let aur = xa_air_h2l_emit_fresh("i64", "l.sar", vec![wa_op, vec![sym("imm-i"), 3]], st1);
            xa_air_h2l_emit_fresh("i64", "l.mul", vec![vec![sym("var"), head(aur)], wb_op], tail(aur))
        } }) });
        xa_air_h2l_emit_dst(dst, "val", "l.fix.word", vec![vec![sym("var"), head(rr)]], t0_attrs, tail(rr))
    } else if (op == "h.fx.shl") {
        let sr = if (!b_const.is_none()) {
            cons(vec![sym("imm-i"), tail(b_const)], st1)
        } else {
            {
                let r = xa_air_h2l_emit_fresh("i64", "l.sar", vec![wb_op, vec![sym("imm-i"), 3]], st1);
                cons(vec![sym("var"), head(r)], tail(r))
            }
        };
        let rr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![wa_op, head(sr)], tail(sr));
        xa_air_h2l_emit_dst(dst, "val", "l.fix.word", vec![vec![sym("var"), head(rr)]], t0_attrs, tail(rr))
    } else if (op == "h.fx.shr") {
        let aur = if (!a_const.is_none()) {
            cons(vec![sym("imm-i"), tail(a_const)], st1)
        } else {
            {
                let r = xa_air_h2l_emit_fresh("i64", "l.sar", vec![wa_op, vec![sym("imm-i"), 3]], st1);
                cons(vec![sym("var"), head(r)], tail(r))
            }
        };
        let sr = if (!b_const.is_none()) {
            cons(vec![sym("imm-i"), tail(b_const)], tail(aur))
        } else {
            {
                let r = xa_air_h2l_emit_fresh("i64", "l.sar", vec![wb_op, vec![sym("imm-i"), 3]], tail(aur));
                cons(vec![sym("var"), head(r)], tail(r))
            }
        };
        let rur = xa_air_h2l_emit_fresh("i64", "l.sar", vec![head(aur), head(sr)], tail(sr));
        let rr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(rur)], vec![sym("imm-i"), 3]], tail(rur));
        xa_air_h2l_emit_dst(dst, "val", "l.fix.word", vec![vec![sym("var"), head(rr)]], t0_attrs, tail(rr))
    } else {
        xa_air_h2l_emit_fx_divmod((op == "h.fx.div"), wa_op, wb_op, a_const, b_const, dst, attrs, st1)
    }
}

/// Generic arithmetic (h.add / h.sub / h.mul) and comparisons (h.lt / h.le / h.gt / h.ge / h.num.eq)
/// Map generic `h.add`/`h.sub`/`h.mul` to `(overflow-l-op runtime-fallback is-mul)` descriptors.
pub fn xa_air_h2l_gen_arith_info(op: Val) -> Val {
    if (op == "h.add") {
        vec!["l.add.ovf", "rt_add2", None]
    } else if (op == "h.sub") {
        vec!["l.sub.ovf", "rt_sub2", None]
    } else if (op == "h.mul") {
        vec!["l.mul.ovf", "rt_mul2", true]
    } else {
        None
    }
}

/// Like xa-air-h2l-gen-arith-info, but a later step of a direct n-ary fold (`(attr vfold t)`) falls back to the
/// rt_*2_fold routine, which raises the f64-fold diagnostic when the accumulator is f64 and the operand is not.
pub fn xa_air_h2l_gen_arith_info_attrs(op: Val, attrs: Val) -> Val {
    if (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "vfold"))))) {
        xa_air_h2l_gen_arith_info(op)
    } else if (op == "h.add") {
        vec!["l.add.ovf", "rt_add2_fold", None]
    } else if (op == "h.sub") {
        vec!["l.sub.ovf", "rt_sub2_fold", None]
    } else if (op == "h.mul") {
        vec!["l.mul.ovf", "rt_mul2_fold", true]
    } else {
        None
    }
}

/// Map generic numeric comparisons (`h.lt`/`le`/`gt`/`ge`/`h.num.eq`) to `(l-cmp-op runtime-fallback)` descriptors.
pub fn xa_air_h2l_gen_cmp_info(op: Val) -> Val {
    if (op == "h.lt") {
        vec!["l.lt", "rt_b_lt"]
    } else if (op == "h.le") {
        vec!["l.le", "rt_b_le"]
    } else if (op == "h.gt") {
        vec!["l.gt", "rt_b_gt"]
    } else if (op == "h.ge") {
        vec!["l.ge", "rt_b_ge"]
    } else if (op == "h.num.eq") {
        vec!["l.eq", "rt_b_num_eq"]
    } else {
        None
    }
}

/// True when a generic `h.mul` fast path by fixnum constant `c` must untag its variable operand `w-op` first. The
/// tagged word times the untagged `c` is tag-correct only for a proven fixnum, and a fact-trusted operand (`trusted`:
/// no tag check was emitted, as for a typed call result or a closed-world `def-` parameter) carries no proof that
/// alien-ir-verify can see, so its product would be raw (R1) whenever it stays live across a GC call.
pub fn xa_air_h2l_mul_untag_p(w_op: Val, c: Val, trusted: Val) -> Val {
    if al_truthy(&(trusted)) {
        (al_eq(head(w_op), sym("var")) && (!(al_mod(c, 8) == 0)))
    } else {
        None
    }
}

/// Emit the fixnum fast-path overflow-checked arithmetic op (`l.add/sub/mul.ovf`) branching to the slow
/// path on signed overflow. A constant multiplier against a fact-trusted operand (xa-air-h2l-mul-untag-p) multiplies
/// `(w >> 3)` by the tagged constant `8c` like the variable-multiplier path: the same product and overflow flag for
/// every fixnum `w`, with the low 3 bits zero whatever `w` holds, so the result is a fixnum word by construction.
pub fn xa_air_h2l_emit_gen_arith_body(ovf_op: Val, is_mul: Val, wa_op: Val, wb_op: Val, a_const: Val, b_const: Val, trusted: Val, oblk: Val, sblk: Val, src: Val, st: Val) -> Val {
    let lr = (if (!al_truthy(&(is_mul))) { vec![wa_op, wb_op, st] } else { (if ((!a_const.is_none()) && al_truthy(&(xa_air_h2l_mul_untag_p(wb_op, tail(a_const), trusted)))) { {
        let sr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![wb_op, vec![sym("imm-i"), 3]], st);
        vec![vec![sym("imm-i"), (tail(a_const) * 8)], vec![sym("var"), head(sr)], tail(sr)]
    } } else { (if (!a_const.is_none()) { vec![vec![sym("imm-i"), tail(a_const)], wb_op, st] } else { (if ((!b_const.is_none()) && al_truthy(&(xa_air_h2l_mul_untag_p(wa_op, tail(b_const), trusted)))) { {
        let sr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![wa_op, vec![sym("imm-i"), 3]], st);
        vec![vec![sym("var"), head(sr)], vec![sym("imm-i"), (tail(b_const) * 8)], tail(sr)]
    } } else { (if (!b_const.is_none()) { vec![wa_op, vec![sym("imm-i"), tail(b_const)], st] } else { {
        let sr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![wa_op, vec![sym("imm-i"), 3]], st);
        vec![vec![sym("var"), head(sr)], wb_op, tail(sr)]
    } }) }) }) }) });
    let lhs = nth(0, lr);
    let rhs = nth(1, lr);
    let st1 = nth(2, lr);
    let rwr = xa_air_h2l_fresh_val(st1);
    let rw = head(rwr);
    let ovfr = xa_air_h2l_fresh_val(tail(rwr));
    let ovf = head(ovfr);
    let __th_1 = xa_air_h2l_emit(vec![vec![rw, "i64"], vec![ovf, "b1"]], ovf_op, vec![lhs, rhs], None, tail(ovfr));
    let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(ovf, sblk, None, oblk, None, src), __th_1);
    cons(rw, __th_2)
}

/// Lower generic `h.add`/`h.sub`/`h.mul` into an inline fixnum fast path with overflow check and cold
/// runtime fallback (`rt_add2`/`sub2`/`mul2`).
pub fn xa_air_h2l_emit_gen_arith(info: Val, a_op: Val, b_op: Val, dst: Val, a_fix: Val, b_fix: Val, a_const: Val, b_const: Val, st: Val) -> Val {
    let ovf_op = nth(0, info);
    let rt_lbl = nth(1, info);
    let is_mul = nth(2, info);
    let src = xa_air_h2l_st_src(st);
    let ar = xa_air_h2l_fx_unbox(a_op, a_const, st);
    let wa_op = head(ar);
    let br = xa_air_h2l_fx_unbox(b_op, b_const, tail(ar));
    let wb_op = head(br);
    let cr = xa_air_h2l_fx_tag_cond(wa_op, wb_op, a_fix, b_fix, tail(br));
    let ok_v = head(cr);
    let st1 = tail(cr);
    let bro = xa_air_h2l_fresh_blk(st1);
    let oblk = head(bro);
    let brs = xa_air_h2l_fresh_blk(tail(bro));
    let sblk = head(brs);
    let brj = xa_air_h2l_fresh_blk(tail(brs));
    let jblk = head(brj);
    let st2 = if ok_v.is_none() {
        tail(brj)
    } else {
        {
            let brf = xa_air_h2l_fresh_blk(tail(brj));
            let fblk = head(brf);
            let s0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(ok_v, fblk, None, sblk, None, src), tail(brf));
            xa_air_h2l_open_blk(fblk, None, None, s0)
        }
    };
    let bdr = xa_air_h2l_emit_gen_arith_body(ovf_op, is_mul, wa_op, wb_op, a_const, b_const, ok_v.is_none(), oblk, sblk, src, st2);
    let rw = head(bdr);
    let st5 = tail(bdr);
    let st6 = xa_air_h2l_open_blk(oblk, None, None, st5);
    let fvr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), rw]], vec![vec!["tag0", true]], st6);
    let st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fvr)], src), tail(fvr));
    let st8 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st7);
    let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rt_lbl], a_op, b_op], st8);
    let st9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
    xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st9)
}

/// Lower generic numeric comparisons into an inline fixnum comparison fast path with cold runtime
/// fallback for bignums/f64.
pub fn xa_air_h2l_emit_gen_cmp(info: Val, a_op: Val, b_op: Val, dst: Val, a_fix: Val, b_fix: Val, a_const: Val, b_const: Val, st: Val) -> Val {
    let lcmp = nth(0, info);
    let rt_lbl = nth(1, info);
    let src = xa_air_h2l_st_src(st);
    let ar = xa_air_h2l_fx_unbox(a_op, a_const, st);
    let wa_op = head(ar);
    let br = xa_air_h2l_fx_unbox(b_op, b_const, tail(ar));
    let wb_op = head(br);
    let cr = xa_air_h2l_fx_tag_cond(wa_op, wb_op, a_fix, b_fix, tail(br));
    let ok_v = head(cr);
    let st1 = tail(cr);
    if ok_v.is_none() {
        xa_air_h2l_emit_dst(dst, "b1", lcmp, vec![wa_op, wb_op], None, st1)
    } else {
        let brf = xa_air_h2l_fresh_blk(st1);
        let fblk = head(brf);
        let brs = xa_air_h2l_fresh_blk(tail(brf));
        let sblk = head(brs);
        let brj = xa_air_h2l_fresh_blk(tail(brs));
        let jblk = head(brj);
        let st2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(ok_v, fblk, None, sblk, None, src), tail(brj));
        let st3 = xa_air_h2l_open_blk(fblk, None, None, st2);
        let fcr = xa_air_h2l_emit_fresh("b1", lcmp, vec![wa_op, wb_op], st3);
        let st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fcr)], src), tail(fcr));
        let st5 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st4);
        let srr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rt_lbl], a_op, b_op], st5);
        let swr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![vec![sym("var"), head(srr)]], tail(srr));
        let scr = xa_air_h2l_emit_fresh("b1", "l.ne", vec![vec![sym("var"), head(swr)], vec![sym("imm-i"), 7]], tail(swr));
        let st6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(scr)], src), tail(scr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "b1", None]], None, st6)
    }
}

/// Emit the chained fast-path guards (fixnum tags, non-zero divisor, and `INT_MIN / -1` overflow) routing
/// edge cases to the runtime fallback.
pub fn xa_air_h2l_emit_gen_divmod_guards(wa_op: Val, wb_op: Val, a_fix: Val, b_fix: Val, a_const: Val, nb: Val, need_tag: Val, need_nz: Val, need_ovf: Val, fblk: Val, sblk: Val, src: Val, st: Val) -> Val {
    let st1 = if (!al_truthy(&(need_tag))) {
        st
    } else {
        {
            let cr = xa_air_h2l_fx_tag_cond(wa_op, wb_op, a_fix, b_fix, st);
            let ok_v = head(cr);
            if (al_truthy(&(need_nz)) || al_truthy(&(need_ovf))) {
                let br = xa_air_h2l_fresh_blk(tail(cr));
                let nxblk = head(br);
                let s0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(ok_v, nxblk, None, sblk, None, src), tail(br));
                xa_air_h2l_open_blk(nxblk, None, None, s0)
            } else {
                xa_air_h2l_close_blk(xa_air_h2l_br_term(ok_v, fblk, None, sblk, None, src), tail(cr))
            }
        }
    };
    let st2 = if (!al_truthy(&(need_nz))) {
        st1
    } else {
        {
            let nzr = xa_air_h2l_emit_fresh("b1", "l.ne", vec![wb_op, vec![sym("imm-i"), 0]], st1);
            if al_truthy(&(need_ovf)) {
                let br = xa_air_h2l_fresh_blk(tail(nzr));
                let ovblk = head(br);
                let s0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nzr), ovblk, None, sblk, None, src), tail(br));
                xa_air_h2l_open_blk(ovblk, None, None, s0)
            } else {
                xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nzr), fblk, None, sblk, None, src), tail(nzr))
            }
        }
    };
    if (!al_truthy(&(need_ovf))) {
        st2
    } else if ((!nb.is_none()) && (nb == -1)) {
        let nminr = xa_air_h2l_emit_fresh("b1", "l.ne", vec![wa_op, vec![sym("imm-i"), -9223372036854775808]], st2);
        xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nminr), fblk, None, sblk, None, src), tail(nminr))
    } else {
        let ism1r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![wb_op, vec![sym("imm-i"), -8]], st2);
        let brm = xa_air_h2l_fresh_blk(tail(ism1r));
        let m1blk = head(brm);
        let s0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ism1r), m1blk, None, fblk, None, src), tail(brm));
        let s1 = xa_air_h2l_open_blk(m1blk, None, vec!["cold"], s0);
        let nminr = xa_air_h2l_emit_fresh("b1", "l.ne", vec![wa_op, vec![sym("imm-i"), -9223372036854775808]], s1);
        xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nminr), fblk, None, sblk, None, src), tail(nminr))
    }
}

/// Lower generic `h.div`/`h.mod` using power-of-two or floored fixnum fast paths with cold
/// `rt_div2`/`rt_mod2` fallback for bignums, zero, or overflow.
pub fn xa_air_h2l_emit_gen_divmod(is_div: Val, a_op: Val, b_op: Val, dst: Val, a_fix: Val, b_fix: Val, a_const: Val, b_const: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let rt_lbl = (if al_truthy(&(is_div)) { "rt_div2" } else { "rt_mod2" });
    let nb = (if b_const.is_none() { None } else { tail(b_const) });
    let p2k = (if nb.is_none() { -1 } else { xa_air_h2l_pow2_exp(nb) });
    let is_pow2_fast = (if (p2k >= 1) { (if al_truthy(&(is_div)) { is_div } else { (p2k <= 28) }) } else { None });
    if ((!nb.is_none()) && (nb == 0)) {
        xa_air_h2l_emit_dst(dst, "val", "call.rt", vec![vec![sym("imm-sym"), rt_lbl], a_op, b_op], None, st)
    } else if al_truthy(&(is_pow2_fast)) {
        let ar = xa_air_h2l_fx_unbox(a_op, a_const, st);
        let wa_op = head(ar);
        let st1 = tail(ar);
        if al_truthy(&(a_fix)) {
            xa_air_h2l_emit_pow2_divmod_body(is_div, wa_op, p2k, dst, None, st1)
        } else {
            let andr = xa_air_h2l_emit_fresh("i64", "l.and", vec![wa_op, vec![sym("imm-i"), 7]], st1);
            let fxr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(andr)], vec![sym("imm-i"), 0]], tail(andr));
            let brf = xa_air_h2l_fresh_blk(tail(fxr));
            let fblk = head(brf);
            let brs = xa_air_h2l_fresh_blk(tail(brf));
            let sblk = head(brs);
            let brj = xa_air_h2l_fresh_blk(tail(brs));
            let jblk = head(brj);
            let st2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(fxr), fblk, None, sblk, None, src), tail(brj));
            let st3 = xa_air_h2l_open_blk(fblk, None, None, st2);
            let rr = xa_air_h2l_emit_pow2_divmod_body(is_div, wa_op, p2k, None, None, st3);
            let st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(rr)], src), tail(rr));
            let st5 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st4);
            let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rt_lbl], a_op, b_op], st5);
            let st6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
            xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st6)
        }
    } else {
        let ar = xa_air_h2l_fx_unbox(a_op, a_const, st);
        let wa_op = head(ar);
        let br = xa_air_h2l_fx_unbox(b_op, b_const, tail(ar));
        let wb_op = head(br);
        let st1 = tail(br);
        let need_tag = (!(al_truthy(&(a_fix)) && al_truthy(&(b_fix))));
        let need_nz = nb.is_none();
        let need_ovf = ((nb.is_none() || (nb == -1)) && (a_const.is_none() || (tail(a_const) == -1152921504606846976)));
        if ((!al_truthy(&(need_tag))) && (!al_truthy(&(need_nz))) && (!al_truthy(&(need_ovf)))) {
            xa_air_h2l_emit_floored_divmod_body(is_div, wa_op, wb_op, a_const, b_const, dst, None, st1)
        } else {
            let brf = xa_air_h2l_fresh_blk(st1);
            let fblk = head(brf);
            let brs = xa_air_h2l_fresh_blk(tail(brf));
            let sblk = head(brs);
            let brj = xa_air_h2l_fresh_blk(tail(brs));
            let jblk = head(brj);
            let st2 = xa_air_h2l_emit_gen_divmod_guards(wa_op, wb_op, a_fix, b_fix, a_const, nb, need_tag, need_nz, need_ovf, fblk, sblk, src, tail(brj));
            let st3 = xa_air_h2l_open_blk(fblk, None, None, st2);
            let rr = xa_air_h2l_emit_floored_divmod_body(is_div, wa_op, wb_op, a_const, b_const, None, None, st3);
            let st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(rr)], src), tail(rr));
            let st5 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st4);
            let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rt_lbl], a_op, b_op], st5);
            let st6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
            xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st6)
        }
    }
}

/// Direct runtime-mapped H ops (fallback for larger vec.new or ops without inline fast paths)
pub fn xa_air_h2l_rt_op_name(op: Val, args: Val) -> Val {
    if (op == "h.div") {
        "rt_div2"
    } else if (op == "h.mod") {
        "rt_mod2"
    } else if (op == "h.vec.len") {
        "rt_b_vec_len"
    } else if (op == "h.vec.new") {
        "rt_b_vec"
    } else if (op == "h.vec.ref") {
        "rt_b_vec_ref"
    } else if (op == "h.vec.set") {
        "rt_b_vec_set"
    } else if (op == "h.vec.set.reuse") {
        "rt_fbip_vec_set"
    } else if (op == "h.str.len") {
        "rt_b_string_length"
    } else if (op == "h.str.byte") {
        "rt_b_char_code_at"
    } else if (op == "h.str.cat") {
        if (xa_list_len(args) == 2) {
            "rt_str_append2"
        } else {
            "rt_b_string_append"
        }
    } else if (op == "h.map.get") {
        "rt_b_map_get"
    } else if (op == "h.map.put") {
        "rt_b_map_put"
    } else if (op == "h.map.put.reuse") {
        "rt_fbip_map_put"
    } else if (op == "h.rev.reuse") {
        "rt_fbip_reverse"
    } else if (op == "h.f64.box") {
        "rt_f64_box"
    } else if (op == "h.f64.unbox") {
        "rt_f64_unbox"
    } else if (op == "h.fuel") {
        "rt_sandbox_tick"
    } else {
        None
    }
}

/// Pair alloc / car / cdr
/// Lower `h.cons` into a 24-byte `l.alloc` (header 6152), car/cdr stores at offsets 8 and 16, and tag-1
/// pointer tagging.
pub fn xa_air_h2l_emit_cons(a_op: Val, b_op: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    let pr = xa_air_h2l_emit_fresh("ptr", "l.alloc", vec![vec![sym("imm-i"), 24], vec![sym("imm-i"), 6152]], st);
    let p = head(pr);
    let __th_1 = xa_air_h2l_emit(None, "l.store", vec![vec![sym("imm-type"), "val"], vec![sym("var"), p], vec![sym("imm-i"), 8], a_op], None, tail(pr));
    let __th_2 = xa_air_h2l_emit(None, "l.store", vec![vec![sym("imm-type"), "val"], vec![sym("var"), p], vec![sym("imm-i"), 16], b_op], None, __th_1);
    xa_air_h2l_emit_facts(vec![vec![dst, "val"]], "l.tag", vec![vec![sym("var"), p], vec![sym("imm-i"), 1]], facts, attrs, __th_2)
}

/// Lower `h.car`/`h.cdr` into a direct `l.load` when known-pair, a tag-1 trap-pair check when proven
/// non-nil, otherwise check tag 1, return `nil` on `nil` (word 7), or trap `pair`.
pub fn xa_air_h2l_emit_car_cdr(off: Val, x_op: Val, dst: Val, known_pair: Val, non_nil_p: Val, st: Val) -> Val {
    if al_truthy(&(known_pair)) {
        xa_air_h2l_emit_dst(dst, "val", "l.load", vec![vec![sym("imm-type"), "val"], x_op, vec![sym("imm-i"), off]], None, st)
    } else if al_truthy(&(non_nil_p)) {
        let src = xa_air_h2l_st_src(st);
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], st);
        let tgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
        let ipr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 1]], tail(tgr));
        let brp = xa_air_h2l_fresh_blk(tail(ipr));
        let pblk = head(brp);
        let brt = xa_air_h2l_ensure_type_trap_blk("pair", src, tail(brp));
        let tblk = head(brt);
        let __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ipr), pblk, None, tblk, None, src), tail(brt));
        let __th_2 = xa_air_h2l_finish_local_trap_blk("pair", tblk, src, __th_1);
        let __th_3 = xa_air_h2l_open_blk(pblk, None, None, __th_2);
        xa_air_h2l_emit_dst(dst, "val", "l.load", vec![vec![sym("imm-type"), "val"], x_op, vec![sym("imm-i"), off]], None, __th_3)
    } else {
        let src = xa_air_h2l_st_src(st);
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], st);
        let w = head(wr);
        let tgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), w], vec![sym("imm-i"), 7]], tail(wr));
        let ipr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 1]], tail(tgr));
        let brp = xa_air_h2l_fresh_blk(tail(ipr));
        let pblk = head(brp);
        let brc = xa_air_h2l_fresh_blk(tail(brp));
        let cblk = head(brc);
        let brn = xa_air_h2l_fresh_blk(tail(brc));
        let nblk = head(brn);
        let brt = xa_air_h2l_ensure_type_trap_blk("pair", src, tail(brn));
        let tblk = head(brt);
        let brj = xa_air_h2l_fresh_blk(tail(brt));
        let jblk = head(brj);
        let st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ipr), pblk, None, cblk, None, src), tail(brj));
        let st2 = xa_air_h2l_open_blk(pblk, None, None, st1);
        let lr = xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], x_op, vec![sym("imm-i"), off]], st2);
        let st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(lr)], src), tail(lr));
        let st4 = xa_air_h2l_open_blk(cblk, None, vec!["cold"], st3);
        let inr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), w], vec![sym("imm-i"), 7]], st4);
        let st5 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(inr), nblk, None, tblk, None, src), tail(inr));
        let st5b = xa_air_h2l_finish_local_trap_blk("pair", tblk, src, st5);
        let st6 = xa_air_h2l_open_blk(nblk, None, vec!["cold"], st5b);
        let rnr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-nil")]], st6);
        let __th_1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(rnr)], src), tail(rnr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, __th_1)
    }
}

/// For a proven pair-or-nil, branch on nil alone and retain the nil result without touching memory.
pub fn xa_air_h2l_emit_list_field(off: Val, x_op: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], st);
    let nr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
    let p = xa_air_h2l_fresh_blk(tail(nr));
    let n = xa_air_h2l_fresh_blk(tail(p));
    let j = xa_air_h2l_fresh_blk(tail(n));
    let ps = {
        let __th_1 = tail(j);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(nr), head(n), None, head(p), None, src), __th_1);
        xa_air_h2l_open_blk(head(p), None, None, __th_2)
    };
    let lr = xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], x_op, vec![sym("imm-i"), off]], ps);
    let ns = {
        let __th_1 = tail(lr);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(j), vec![head(lr)], src), __th_1);
        xa_air_h2l_open_blk(head(n), None, vec!["cold"], __th_2)
    };
    let nv = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-nil")]], ns);
    let __th_1 = tail(nv);
    let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(j), vec![head(nv)], src), __th_1);
    xa_air_h2l_open_blk(head(j), vec![vec![dst, "val", None]], None, __th_2)
}

/// Lower pair access without computing arithmetic metadata, selecting the weakest check needed by the operand facts.
pub fn xa_air_h2l_lower_car_cdr(op: Val, dsts: Val, orig_args: Val, args: Val, attrs: Val, valtbl: Val, blocks: Val, st: Val) -> Val {
    let x = head(args);
    let o = head(orig_args);
    let kmap = xa_air_h2l_st_kmap(st);
    let k = xa_air_v_get_attr(attrs, "k0");
    let nn = (!(xa_air_v_get_attr(attrs, "non-nil")).is_none());
    let dst = (if pairp(dsts) { head(head(dsts)) } else { None });
    let off = (if (op == "h.car") { 7 } else { 15 });
    let xk = xa_air_h2l_op_known_kind(x, kmap, valtbl, blocks);
    let kp = if (tail(k) == "pair") {
        true
    } else {
        al_or(xa_air_h2l_op_is_kind_p(o, kmap, "pair"), || xa_air_h2l_op_is_kind_p(x, kmap, "pair"))
    };
    let kl = if (!al_truthy(&(kp))) {
        if (tail(k) == "list") {
            true
        } else {
            al_or(xa_air_h2l_op_is_kind_p(o, kmap, "list"), || xa_air_h2l_op_is_kind_p(x, kmap, "list"))
        }
    } else {
        None
    };
    if ((!al_truthy(&(kp))) &&
        (!al_truthy(&(kl))) &&
        (!(al_truthy(&(xa_air_h2l_kind_may_be_p(xk, "pair")))))) {
        if (xk == "nil") {
            xa_air_h2l_emit_dst(dst, "val", "h.const", vec![vec![sym("imm-nil")]], None, st)
        } else {
            xa_air_h2l_emit_facts(dsts, "call.rt", vec![vec![sym("imm-sym"), (if (op == "h.car") { "rt_b_car" } else { "rt_b_cdr" })], x], None, attrs, st)
        }
    } else if (al_truthy(&(kl)) && (!al_truthy(&(nn)))) {
        xa_air_h2l_emit_list_field(off, x, dst, st)
    } else {
        xa_air_h2l_emit_car_cdr(off, x, dst, (if al_truthy(&(kp)) { kp } else { (if al_truthy(&(kl)) { nn } else { None }) }), nn, st)
    }
}

/// Lower `(at x i)` of unknown kind: a plain vector (tag 5, subtag 104) with a fixnum 0 <= i < len loads inline; any
/// other value or index takes a cold `rt_b_at` call, so results and errors are unchanged.
pub fn xa_air_h2l_emit_at_fast(x_op: Val, i_op: Val, const_k: Val, known_fix: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let brs = xa_air_h2l_fresh_blk(st);
    let sblk = head(brs);
    let brj = xa_air_h2l_fresh_blk(tail(brs));
    let jblk = head(brj);
    let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], tail(brj));
    let tgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
    let i5r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 5]], tail(tgr));
    let brh = xa_air_h2l_fresh_blk(tail(i5r));
    let st1 = {
        let __th_1 = tail(brh);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i5r), head(brh), None, sblk, None, src), __th_1);
        xa_air_h2l_open_blk(head(brh), None, None, __th_2)
    };
    let hdrr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), -5]], st1);
    let subr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(hdrr)], vec![sym("imm-i"), 248]], tail(hdrr));
    let isr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), 104]], tail(subr));
    let brl = xa_air_h2l_fresh_blk(tail(isr));
    let st2 = {
        let __th_1 = tail(brl);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), head(brl), None, sblk, None, src), __th_1);
        xa_air_h2l_open_blk(head(brl), None, None, __th_2)
    };
    let st3 = if ((!const_k.is_none()) || al_truthy(&(known_fix))) {
        st2
    } else {
        {
            let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![i_op], st2);
            let itr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 7]], tail(wir));
            let ifr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(itr)], vec![sym("imm-i"), 0]], tail(itr));
            let bri = xa_air_h2l_fresh_blk(tail(ifr));
            let __th_1 = tail(bri);
            let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), head(bri), None, sblk, None, src), __th_1);
            xa_air_h2l_open_blk(head(bri), None, None, __th_2)
        }
    };
    let uir = if (!const_k.is_none()) {
        cons(vec![sym("imm-i"), const_k], st3)
    } else {
        {
            let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![i_op], st3);
            let sr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 3]], tail(wir));
            cons(vec![sym("var"), head(sr)], tail(sr))
        }
    };
    let ui_op = head(uir);
    let lr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), 3]], tail(uir));
    let bndr = xa_air_h2l_emit_fresh("b1", "l.ult", vec![ui_op, vec![sym("var"), head(lr)]], tail(lr));
    let brf = xa_air_h2l_fresh_blk(tail(bndr));
    let st4 = {
        let __th_1 = tail(brf);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), head(brf), None, sblk, None, src), __th_1);
        xa_air_h2l_open_blk(head(brf), None, None, __th_2)
    };
    let er = if (!const_k.is_none()) {
        xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], x_op, vec![sym("imm-i"), (11 + (8 * const_k))]], st4)
    } else {
        xa_air_h2l_emit_fresh("val", "l.loadx", vec![vec![sym("imm-type"), "val"], x_op, ui_op, vec![sym("imm-i"), 8], vec![sym("imm-i"), 11]], st4)
    };
    let st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(er)], src), tail(er));
    let st6 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st5);
    let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_at"], x_op, i_op], st6);
    let st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
    xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st7)
}

/// Emit the tag-5 and header-subtag `sub` checks on `x-op`, branching to `fail-blk` on a mismatch; returns the state
/// positioned in the block where both checks passed.
pub fn xa_air_h2l_emit_subtag_guard(x_op: Val, sub: Val, fail_blk: Val, src: Val, st: Val) -> Val {
    let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], st);
    let tgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
    let i5r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 5]], tail(tgr));
    let brh = xa_air_h2l_fresh_blk(tail(i5r));
    let st1 = {
        let __th_1 = tail(brh);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i5r), head(brh), None, fail_blk, None, src), __th_1);
        xa_air_h2l_open_blk(head(brh), None, None, __th_2)
    };
    let hdrr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), -5]], st1);
    let subr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(hdrr)], vec![sym("imm-i"), 248]], tail(hdrr));
    let isr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), sub]], tail(subr));
    let brl = xa_air_h2l_fresh_blk(tail(isr));
    let __th_1 = tail(brl);
    let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), head(brl), None, fail_blk, None, src), __th_1);
    xa_air_h2l_open_blk(head(brl), None, None, __th_2)
}

/// Emit the fixnum-tag check on `i-op`, branching to `fail-blk` otherwise; returns the state positioned in the block
/// where it passed.
pub fn xa_air_h2l_emit_fix_guard(i_op: Val, fail_blk: Val, src: Val, st: Val) -> Val {
    let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![i_op], st);
    let itr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 7]], tail(wir));
    let ifr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(itr)], vec![sym("imm-i"), 0]], tail(itr));
    let bri = xa_air_h2l_fresh_blk(tail(ifr));
    let __th_1 = tail(bri);
    let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), head(bri), None, fail_blk, None, src), __th_1);
    xa_air_h2l_open_blk(head(bri), None, None, __th_2)
}

/// Continue in a fresh block after a successful runtime guard, or branch to the shared fallback.
// local
fn xa_air_h2l_guard(cmp: Val, args: Val, fail: Val, src: Val, st: Val) -> Val {
    let test = xa_air_h2l_emit_fresh("b1", cmp, args, st);
    let next = xa_air_h2l_fresh_blk(tail(test));
    let __th_1 = tail(next);
    let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(test), head(next), None, fail, None, src), __th_1);
    xa_air_h2l_open_blk(head(next), None, None, __th_2)
}

/// Inline certified affine `strbuf-push-byte!` updates for nursery-resident builders with spare capacity.
/// Old-space, full, sandboxed, and ill-typed calls branch to the cold `rt_fbip_strbuf_push_byte` slow path.
// local
fn xa_air_h2l_emit_strbuf_push_byte(args: Val, kf: Val, dst: Val, st: Val) -> Val {
    let sb_op = nth(1, args);
    let b_op = nth(2, args);
    let src = xa_air_h2l_st_src(st);
    let slow = xa_air_h2l_fresh_blk(st);
    let fail = head(slow);
    let join = xa_air_h2l_fresh_blk(tail(slow));
    let sbm = xa_air_h2l_emit_fresh("i64", "l.tc.load", vec![vec![sym("imm-type"), "i64"], vec![sym("imm-sym"), "sandbox"]], tail(join));
    let s0 = xa_air_h2l_guard("l.ne", vec![vec![sym("var"), head(sbm)], vec![sym("imm-i"), 2]], fail, src, tail(sbm));
    let s1 = xa_air_h2l_emit_subtag_guard(sb_op, 208, fail, src, s0);
    let s2 = (if al_truthy(&(kf)) { s1 } else { xa_air_h2l_emit_fix_guard(b_op, fail, src, s1) });
    let vw = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![sb_op], s2);
    let obj = xa_air_h2l_emit_fresh("i64", "l.sub", vec![vec![sym("var"), head(vw)], vec![sym("imm-i"), 5]], tail(vw));
    let owner = xa_air_h2l_emit_fresh("i64", "call.rt", vec![vec![sym("imm-sym"), "rt_w1d_in_nursery"], vec![sym("var"), head(obj)]], tail(obj));
    let s3 = xa_air_h2l_guard("l.ne", vec![vec![sym("var"), head(owner)], vec![sym("imm-i"), 0]], fail, src, tail(owner));
    let nr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], sb_op, vec![sym("imm-i"), 3]], s3);
    let capr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], sb_op, vec![sym("imm-i"), 11]], tail(nr));
    let s4 = xa_air_h2l_guard("l.ult", vec![vec![sym("var"), head(nr)], vec![sym("var"), head(capr)]], fail, src, tail(capr));
    let bw = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![b_op], s4);
    let raw = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(bw)], vec![sym("imm-i"), 3]], tail(bw));
    let b8 = xa_air_h2l_emit_fresh("i8", "l.trunc", vec![vec![sym("imm-type"), "i8"], vec![sym("var"), head(raw)]], tail(raw));
    let s5 = xa_air_h2l_emit_facts(None, "l.storex", vec![
        vec![sym("imm-type"), "i8"],
        sb_op,
        vec![sym("var"), head(nr)],
        vec![sym("imm-i"), 1],
        vec![sym("imm-i"), 19],
        vec![sym("var"), head(b8)]
    ], None, None, tail(b8));
    let n1 = xa_air_h2l_emit_fresh("i64", "l.add", vec![vec![sym("var"), head(nr)], vec![sym("imm-i"), 1]], s5);
    let s6 = xa_air_h2l_emit_facts(None, "l.store", vec![vec![sym("imm-type"), "i64"], sb_op, vec![sym("imm-i"), 3], vec![sym("var"), head(n1)]], None, None, tail(n1));
    let s7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), vec![xa_air_v_op_arg1(sb_op)], src), s6);
    let s8 = xa_air_h2l_open_blk(fail, None, vec!["cold"], s7);
    let ret = xa_air_h2l_emit_fresh("val", "call.rt", args, s8);
    let s9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), vec![head(ret)], src), tail(ret));
    xa_air_h2l_open_blk(head(join), vec![vec![dst, "val", None]], None, s9)
}

/// Lower a length read whose exact value a dominating fact proved (a `len == N` guard edge, or an
/// `h.vec.new` of `N` elements) as that fixnum constant: no header load at all. Alien vectors never change
/// length, so the fact holds for every later read of the same value.
pub fn xa_air_h2l_emit_const_len(nlen: Val, dst: Val, st: Val) -> Val {
    xa_air_h2l_emit_dst(dst, "val", "h.const", vec![vec![sym("imm-i"), nlen]], None, st)
}

/// Lower the length of a typed vector or map (`rt_b_len` on a known one, `rt_b_i64_vec_len`, `rt_b_f64_vec_len`) inline
/// as the element count at +3, the runtime's own formula. Unless `known`, the tag-5/subtag-`sub` check comes first and a
/// mismatch calls `rtn` (cold) for its result or error.
pub fn xa_air_h2l_emit_tvec_len(x_op: Val, sub: Val, known: Val, rtn: Val, dst: Val, st: Val) -> Val {
    if al_truthy(&(known)) {
        let lr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), 3]], st);
        let shr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(lr)], vec![sym("imm-i"), 3]], tail(lr));
        xa_air_h2l_emit_dst(dst, "val", "l.fix.word", vec![vec![sym("var"), head(shr)]], vec![vec!["tag0", true]], tail(shr))
    } else {
        let src = xa_air_h2l_st_src(st);
        let brs = xa_air_h2l_fresh_blk(st);
        let sblk = head(brs);
        let brj = xa_air_h2l_fresh_blk(tail(brs));
        let jblk = head(brj);
        let st1 = xa_air_h2l_emit_subtag_guard(x_op, sub, sblk, src, tail(brj));
        let lr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), 3]], st1);
        let shr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(lr)], vec![sym("imm-i"), 3]], tail(lr));
        let fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), head(shr)]], vec![vec!["tag0", true]], tail(shr));
        let st2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr)], src), tail(fwr));
        let st3 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st2);
        let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rtn], x_op], st3);
        let st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st4)
    }
}

/// True when argument `j` of an instruction is known to have `kind`: its `kJ` attribute value `ak`, or the kind map
/// entry of the operand before or after substitution.
pub fn xa_air_h2l_arg_kind_p(j: Val, ak: Val, orig_args: Val, args: Val, kmap: Val, kind: Val) -> Val {
    if (ak == kind) {
        true
    } else {
        al_or(
            if (j < xa_list_len(orig_args)) {
                xa_air_h2l_op_is_kind_p(nth(j, orig_args), kmap, kind)
            } else {
                None
            },
            || (if (j < xa_list_len(args)) { xa_air_h2l_op_is_kind_p(nth(j, args), kmap, kind) } else { None })
        )
    }
}

/// Header subtag of a typed vector or map kind whose length `rt_b_len` reads at +3, else nil.
pub fn xa_air_h2l_tlen_subtag(k: Val) -> Val {
    if (k == "i64-vec") {
        136
    } else if (k == "f64-vec") {
        56
    } else if (k == "f32-vec") {
        88
    } else if (k == "i32-vec") {
        184
    } else if (k == "u8-vec") {
        248
    } else if (k == "map") {
        168
    } else {
        None
    }
}

/// Proven typed vector or map kind (`xa-air-h2l-tlen-subtag`) of argument `j`, else nil.
pub fn xa_air_h2l_arg_tlen_kind(j: Val, ak: Val, orig_args: Val, args: Val, kmap: Val) -> Val {
    let oa = (if (j < xa_list_len(orig_args)) { nth(j, orig_args) } else { None });
    let a = (if (j < xa_list_len(args)) { nth(j, args) } else { None });
    let ko = if ((!oa.is_none()) && al_eq(xa_air_v_op_tag(oa), sym("var"))) {
        xa_sb_get_val(xa_air_v_op_arg1(oa), kmap)
    } else {
        None
    };
    let ka = if ((!a.is_none()) && al_eq(xa_air_v_op_tag(a), sym("var"))) {
        xa_sb_get_val(xa_air_v_op_arg1(a), kmap)
    } else {
        None
    };
    if (!xa_air_h2l_tlen_subtag(ak).is_none()) {
        ak
    } else if (!xa_air_h2l_tlen_subtag(ko).is_none()) {
        ko
    } else if (!xa_air_h2l_tlen_subtag(ka).is_none()) {
        ka
    } else {
        None
    }
}

/// Lower `(nth k lst)` for a constant 0 <= k <= 3 inline: k pair-guarded cdr steps then a pair-guarded car, any
/// non-pair yielding nil, exactly rt_b_nth's walk for a non-negative fixnum index; no allocation or call.
pub fn xa_air_h2l_emit_nth(k: Val, lst_op: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let brn = xa_air_h2l_fresh_blk(st);
    let nblk = head(brn);
    let brj = xa_air_h2l_fresh_blk(tail(brn));
    let jblk = head(brj);
    let r = xa_air_h2l_nth_steps(k, lst_op, nblk, src, tail(brj));
    let lr = xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], head(r), vec![sym("imm-i"), 7]], tail(r));
    let st1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(lr)], src), tail(lr));
    let st2 = xa_air_h2l_open_blk(nblk, None, None, st1);
    let rnr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-nil")]], st2);
    let __th_1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(rnr)], src), tail(rnr));
    xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, __th_1)
}

/// Emit the pair guard on `cur-op` (a non-pair jumps to `nblk`) and, while `k` > 0, a cdr step; returns the operand
/// known to be a pair, with the state positioned after its guard.
pub fn xa_air_h2l_nth_steps(k: Val, cur_op: Val, nblk: Val, src: Val, st: Val) -> Val {
    let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![cur_op], st);
    let tgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
    let ipr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 1]], tail(tgr));
    let brp = xa_air_h2l_fresh_blk(tail(ipr));
    let st1 = {
        let __th_1 = tail(brp);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ipr), head(brp), None, nblk, None, src), __th_1);
        xa_air_h2l_open_blk(head(brp), None, None, __th_2)
    };
    if (k == 0) {
        cons(cur_op, st1)
    } else {
        let dr = xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], cur_op, vec![sym("imm-i"), 15]], st1);
        xa_air_h2l_nth_steps(al_wrap((k - 1)), vec![sym("var"), head(dr)], nblk, src, tail(dr))
    }
}

/// Inline vec.new / vec.len / vec.ref / str.len / str.byte
/// Emit sequential `l.store` instructions writing vector element operands at byte offsets `16 + 8*i`.
pub fn xa_air_h2l_store_vec_elems(p: Val, elems: Val, idx: Val, st: Val) -> Val {
    if elems.is_none() {
        st
    } else {
        let st1 = xa_air_h2l_emit(None, "l.store", vec![
            vec![sym("imm-type"), "val"],
            vec![sym("var"), p],
            vec![sym("imm-i"), al_wrap((16 + al_wrap((idx * 8))))],
            head(elems)
        ], None, st);
        xa_air_h2l_store_vec_elems(p, tail(elems), al_wrap((idx + 1)), st1)
    }
}

/// Lower small `h.vec.new` (<= 12 elems) inline via `l.alloc` (subtag 104), length store at offset 8,
/// element stores, and tag 5.
pub fn xa_air_h2l_emit_vec_new(args: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    let n = xa_list_len(args);
    let totb = al_wrap((16 + al_wrap((n * 8))));
    let hdr = al_wrap((al_wrap((totb * 256)) + 104));
    let pr = xa_air_h2l_emit_fresh("ptr", "l.alloc", vec![vec![sym("imm-i"), totb], vec![sym("imm-i"), hdr]], st);
    let p = head(pr);
    let __th_1 = xa_air_h2l_emit(None, "l.store", vec![
        vec![sym("imm-type"), "i64"],
        vec![sym("var"), p],
        vec![sym("imm-i"), 8],
        vec![sym("imm-i"), n]
    ], None, tail(pr));
    let __th_2 = xa_air_h2l_store_vec_elems(p, args, 0, __th_1);
    xa_air_h2l_emit_facts(vec![vec![dst, "val"]], "l.tag", vec![vec![sym("var"), p], vec![sym("imm-i"), 5]], facts, attrs, __th_2)
}

/// Lower `rt_b_numberp` inline as `(tag == 0 || tag == 6)` (fixnum or bigint, excluding f64) into a
/// boolean `val` via `l.select` so AIR-L jump-threading eliminates the select in branch positions.
pub fn xa_air_h2l_emit_numberp(x_op: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], st);
    let tr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
    let tg = head(tr);
    let f0r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), tg], vec![sym("imm-i"), 0]], tail(tr));
    let is0 = head(f0r);
    let br6 = xa_air_h2l_fresh_blk(tail(f0r));
    let b6 = head(br6);
    let brj = xa_air_h2l_fresh_blk(tail(br6));
    let jblk = head(brj);
    let st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(is0, jblk, vec![is0], b6, None, src), tail(brj));
    let st2 = xa_air_h2l_open_blk(b6, None, None, st1);
    let f6r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), tg], vec![sym("imm-i"), 6]], st2);
    let st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(f6r)], src), tail(f6r));
    let vr = xa_air_h2l_fresh_val(st3);
    let rv = head(vr);
    let st4 = xa_air_h2l_open_blk(jblk, vec![vec![rv, "b1", None]], None, tail(vr));
    let tvr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-t")]], st4);
    let nvr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-nil")]], tail(tvr));
    xa_air_h2l_emit_dst(dst, "val", "l.select", vec![vec![sym("var"), rv], vec![sym("var"), head(tvr)], vec![sym("var"), head(nvr)]], None, tail(nvr))
}

/// Lower `h.vec.len` inline for known `h.vec.new` (direct load), known `vec` (subtag 104 vs raw-struct
/// 120/152 with zero runtime fallback), or general values falling back to `rt_b_vec_len`.
pub fn xa_air_h2l_emit_vec_len(v_op: Val, dst: Val, known_vec_new: Val, known_vec: Val, st: Val) -> Val {
    if al_truthy(&(known_vec_new)) {
        let lr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], v_op, vec![sym("imm-i"), 3]], st);
        let shr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(lr)], vec![sym("imm-i"), 3]], tail(lr));
        xa_air_h2l_emit_dst(dst, "val", "l.fix.word", vec![vec![sym("var"), head(shr)]], vec![vec!["tag0", true]], tail(shr))
    } else if al_truthy(&(known_vec)) {
        let src = xa_air_h2l_st_src(st);
        let hr = xa_air_h2l_vs_hdr(v_op, st);
        let isr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(hr)], vec![sym("imm-i"), 104]], tail(hr));
        let brf = xa_air_h2l_fresh_blk(tail(isr));
        let fblk = head(brf);
        let brrb = xa_air_h2l_fresh_blk(tail(brf));
        let rblk = head(brrb);
        let brj = xa_air_h2l_fresh_blk(tail(brrb));
        let jblk = head(brj);
        let st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), fblk, None, rblk, None, src), tail(brj));
        let st2 = xa_air_h2l_open_blk(fblk, None, None, st1);
        let lr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], v_op, vec![sym("imm-i"), 3]], st2);
        let shr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(lr)], vec![sym("imm-i"), 3]], tail(lr));
        let fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), head(shr)]], vec![vec!["tag0", true]], tail(shr));
        let st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr)], src), tail(fwr));
        let st4 = xa_air_h2l_open_blk(rblk, None, vec!["cold"], st3);
        let hdrr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], v_op, vec![sym("imm-i"), -5]], st4);
        let szr = xa_air_h2l_emit_fresh("i64", "l.shr", vec![vec![sym("var"), head(hdrr)], vec![sym("imm-i"), 8]], tail(hdrr));
        let sub8 = xa_air_h2l_emit_fresh("i64", "l.sub", vec![vec![sym("var"), head(szr)], vec![sym("imm-i"), 8]], tail(szr));
        let fwr0 = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), head(sub8)]], vec![vec!["tag0", true]], tail(sub8));
        let st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr0)], src), tail(fwr0));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st5)
    } else {
        let src = xa_air_h2l_st_src(st);
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![v_op], st);
        let tgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
        let i5r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 5]], tail(tgr));
        let brh = xa_air_h2l_fresh_blk(tail(i5r));
        let hblk = head(brh);
        let brr = xa_air_h2l_fresh_blk(tail(brh));
        let rcblk = head(brr);
        let brr2 = xa_air_h2l_fresh_blk(tail(brr));
        let rc2blk = head(brr2);
        let brrb = xa_air_h2l_fresh_blk(tail(brr2));
        let rblk = head(brrb);
        let brf = xa_air_h2l_fresh_blk(tail(brrb));
        let fblk = head(brf);
        let brs = xa_air_h2l_fresh_blk(tail(brf));
        let sblk = head(brs);
        let brj = xa_air_h2l_fresh_blk(tail(brs));
        let jblk = head(brj);
        let st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i5r), hblk, None, sblk, None, src), tail(brj));
        let st2 = xa_air_h2l_open_blk(hblk, None, None, st1);
        let hdrr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], v_op, vec![sym("imm-i"), -5]], st2);
        let subr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(hdrr)], vec![sym("imm-i"), 248]], tail(hdrr));
        let isr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), 104]], tail(subr));
        let st2a = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), fblk, None, rcblk, None, src), tail(isr));
        let st2b = xa_air_h2l_open_blk(rcblk, None, None, st2a);
        let i120r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), 120]], st2b);
        let st2b2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i120r), rblk, None, rc2blk, None, src), tail(i120r));
        let st2b3 = xa_air_h2l_open_blk(rc2blk, None, None, st2b2);
        let i152r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), 152]], st2b3);
        let st2c = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i152r), rblk, None, sblk, None, src), tail(i152r));
        let st2d = xa_air_h2l_open_blk(rblk, None, None, st2c);
        let szr = xa_air_h2l_emit_fresh("i64", "l.shr", vec![vec![sym("var"), head(hdrr)], vec![sym("imm-i"), 8]], st2d);
        let sub8 = xa_air_h2l_emit_fresh("i64", "l.sub", vec![vec![sym("var"), head(szr)], vec![sym("imm-i"), 8]], tail(szr));
        let fwr0 = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), head(sub8)]], vec![vec!["tag0", true]], tail(sub8));
        let st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr0)], src), tail(fwr0));
        let st4 = xa_air_h2l_open_blk(fblk, None, None, st3);
        let lr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], v_op, vec![sym("imm-i"), 3]], st4);
        let shr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(lr)], vec![sym("imm-i"), 3]], tail(lr));
        let fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), head(shr)]], vec![vec!["tag0", true]], tail(shr));
        let st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr)], src), tail(fwr));
        let st6 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st5);
        let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_vec_len"], v_op], st6);
        let st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st7)
    }
}

/// Re-box an unboxed `i64` index operand as a tagged fixnum `val` for slow-path runtime calls, clamping
/// overflowing indices out of bounds.
pub fn xa_air_h2l_box_i64_idx(idx_op: Val, st: Val) -> Val {
    if al_eq(xa_air_v_op_tag(idx_op), sym("imm-i")) {
        let n = xa_air_v_op_arg1(idx_op);
        let sn = if (numberp(n) && (!f64p(n)) && al_truthy(&(xa_air_l_fixnum_fits(n)))) {
            n
        } else {
            1152921504606846975
        };
        let cr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-i"), sn]], st);
        cons(vec![sym("var"), head(cr)], tail(cr))
    } else {
        let shvr = xa_air_h2l_fresh_val(st);
        let ovvr = xa_air_h2l_fresh_val(tail(shvr));
        let st1 = xa_air_h2l_emit(vec![vec![head(shvr), "i64"], vec![head(ovvr), "b1"]], "l.mul.ovf", vec![idx_op, vec![sym("imm-i"), 8]], None, tail(ovvr));
        let selr = xa_air_h2l_emit_fresh("i64", "l.select", vec![
            vec![sym("var"), head(ovvr)],
            vec![sym("imm-i"), 9223372036854775800],
            vec![sym("var"), head(shvr)]
        ], st1);
        let fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), head(selr)]], vec![vec!["tag0", true]], tail(selr));
        cons(vec![sym("var"), head(fwr)], tail(fwr))
    }
}

/// Lower `h.vec.ref` into inline tag/subtag/bounds checks and `l.load`/`l.loadx` (emitting a single `l.load`
/// with zero extra blocks when known plain subtag-104 vec + proven in-bounds constant index, skipping tag-5
/// checks when `known-vec`, trapping `bounds` directly for known-nonneg constant OOB, and omitting cold
/// `rt_b_vec_ref` when unreachable).
pub fn xa_air_h2l_emit_vec_ref(v_op: Val, idx_op: Val, is_i64_idx: Val, known_fix_idx: Val, known_vec_new: Val, known_vec: Val, const_k: Val, dst: Val, st: Val) -> Val {
    let inb = (if (!const_k.is_none()) { xa_air_h2l_vs_inb_p(dst, st) } else { None });
    if (al_truthy(&(known_vec_new)) && al_truthy(&(inb))) {
        xa_air_h2l_emit_dst(dst, "val", "l.load", vec![vec![sym("imm-type"), "val"], v_op, vec![sym("imm-i"), (11 + (8 * const_k))]], None, st)
    } else {
        let src = xa_air_h2l_st_src(st);
        let has_const_k = (!const_k.is_none());
        let idx_known = if al_truthy(&(is_i64_idx)) {
            is_i64_idx
        } else {
            (if al_truthy(&(known_fix_idx)) { known_fix_idx } else { has_const_k })
        };
        let no_sblk = al_or(
            (if al_truthy(&(known_vec_new)) { has_const_k } else { None }),
            || if al_truthy(&(known_vec)) {
                (if al_truthy(&(has_const_k)) { (const_k == 0) } else { None })
            } else {
                None
            }
        );
        let brf = xa_air_h2l_fresh_blk(st);
        let fblk = head(brf);
        let brs = (if al_truthy(&(no_sblk)) { cons(None, tail(brf)) } else { xa_air_h2l_fresh_blk(tail(brf)) });
        let sblk = head(brs);
        let brj = xa_air_h2l_fresh_blk(tail(brs));
        let jblk = head(brj);
        let st1 = tail(brj);
        let st4 = (if al_truthy(&(known_vec_new)) { if al_truthy(&(idx_known)) {
            st1
        } else {
            {
                let brl = xa_air_h2l_fresh_blk(st1);
                let lblk = head(brl);
                let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx_op], tail(brl));
                let itr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 7]], tail(wir));
                let ifr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(itr)], vec![sym("imm-i"), 0]], tail(itr));
                let s0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr));
                xa_air_h2l_open_blk(lblk, None, None, s0)
            }
        } } else { (if al_truthy(&(known_vec)) { {
            let brl = xa_air_h2l_fresh_blk(st1);
            let lblk = head(brl);
            let hr = xa_air_h2l_vs_hdr(v_op, tail(brl));
            let isr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(hr)], vec![sym("imm-i"), 104]], tail(hr));
            let s2 = (if (al_truthy(&(has_const_k)) && (const_k == 0)) { {
                let br0 = xa_air_h2l_fresh_blk(tail(isr));
                let r0blk = head(br0);
                let s2a = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), lblk, None, r0blk, None, src), tail(br0));
                let s2d = xa_air_h2l_open_blk(r0blk, None, vec!["cold"], s2a);
                let er0 = xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], v_op, vec![sym("imm-i"), 3]], s2d);
                xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(er0)], src), tail(er0))
            } } else { (if al_truthy(&(idx_known)) { xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), lblk, None, sblk, None, src), tail(isr)) } else { {
                let brix = xa_air_h2l_fresh_blk(tail(isr));
                let ixblk = head(brix);
                let s2a = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), ixblk, None, sblk, None, src), tail(brix));
                let s2b = xa_air_h2l_open_blk(ixblk, None, None, s2a);
                let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx_op], s2b);
                let itr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 7]], tail(wir));
                let ifr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(itr)], vec![sym("imm-i"), 0]], tail(itr));
                xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr))
            } }) });
            xa_air_h2l_open_blk(lblk, None, None, s2)
        } } else { {
            let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![v_op], st1);
            let tgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
            let i5r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 5]], tail(tgr));
            let brh = xa_air_h2l_fresh_blk(tail(i5r));
            let hblk = head(brh);
            let brl = xa_air_h2l_fresh_blk(tail(brh));
            let lblk = head(brl);
            let s0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i5r), hblk, None, sblk, None, src), tail(brl));
            let s1 = xa_air_h2l_open_blk(hblk, None, None, s0);
            let hdrr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], v_op, vec![sym("imm-i"), -5]], s1);
            let subr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(hdrr)], vec![sym("imm-i"), 248]], tail(hdrr));
            let isr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), 104]], tail(subr));
            let s2 = (if (al_truthy(&(has_const_k)) && (const_k == 0)) { {
                let brr = xa_air_h2l_fresh_blk(tail(isr));
                let rchk_blk = head(brr);
                let brr2 = xa_air_h2l_fresh_blk(tail(brr));
                let rchk2_blk = head(brr2);
                let br0 = xa_air_h2l_fresh_blk(tail(brr2));
                let r0blk = head(br0);
                let s2a = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), lblk, None, rchk_blk, None, src), tail(br0));
                let s2b = xa_air_h2l_open_blk(rchk_blk, None, None, s2a);
                let i120r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), 120]], s2b);
                let s2b2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i120r), r0blk, None, rchk2_blk, None, src), tail(i120r));
                let s2b3 = xa_air_h2l_open_blk(rchk2_blk, None, None, s2b2);
                let i152r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), 152]], s2b3);
                let s2c = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i152r), r0blk, None, sblk, None, src), tail(i152r));
                let s2d = xa_air_h2l_open_blk(r0blk, None, None, s2c);
                let er0 = xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], v_op, vec![sym("imm-i"), 3]], s2d);
                xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(er0)], src), tail(er0))
            } } else { (if al_truthy(&(idx_known)) { xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), lblk, None, sblk, None, src), tail(isr)) } else { {
                let brix = xa_air_h2l_fresh_blk(tail(isr));
                let ixblk = head(brix);
                let s2a = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), ixblk, None, sblk, None, src), tail(brix));
                let s2b = xa_air_h2l_open_blk(ixblk, None, None, s2a);
                let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx_op], s2b);
                let itr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 7]], tail(wir));
                let ifr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(itr)], vec![sym("imm-i"), 0]], tail(itr));
                xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr))
            } }) });
            xa_air_h2l_open_blk(lblk, None, None, s2)
        } }) });
        let uir = (if al_truthy(&(has_const_k)) { cons(vec![sym("imm-i"), const_k], st4) } else { (if al_truthy(&(is_i64_idx)) { cons(idx_op, st4) } else { {
            let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx_op], st4);
            let sr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 3]], tail(wir));
            cons(vec![sym("var"), head(sr)], tail(sr))
        } }) });
        let ui_op = head(uir);
        let st6 = if al_truthy(&(inb)) {
            tail(uir)
        } else {
            {
                let lr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], v_op, vec![sym("imm-i"), 3]], tail(uir));
                let bndr = xa_air_h2l_emit_fresh("b1", "l.ult", vec![ui_op, vec![sym("var"), head(lr)]], tail(lr));
                let st5 = if al_truthy(&(has_const_k)) {
                    {
                        let brt = xa_air_h2l_ensure_type_trap_blk("bounds", src, tail(bndr));
                        let tblk = head(brt);
                        let __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), fblk, None, tblk, None, src), tail(brt));
                        xa_air_h2l_finish_local_trap_blk("bounds", tblk, src, __th_1)
                    }
                } else {
                    xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), fblk, None, sblk, None, src), tail(bndr))
                };
                xa_air_h2l_open_blk(fblk, None, None, st5)
            }
        };
        let er = if al_truthy(&(has_const_k)) {
            xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], v_op, vec![sym("imm-i"), (11 + (8 * const_k))]], st6)
        } else {
            xa_air_h2l_emit_fresh("val", "l.loadx", vec![vec![sym("imm-type"), "val"], v_op, ui_op, vec![sym("imm-i"), 8], vec![sym("imm-i"), 11]], st6)
        };
        let st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(er)], src), tail(er));
        let st9 = if al_truthy(&(no_sblk)) {
            st7
        } else {
            {
                let st8 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st7);
                let boxr = (if al_truthy(&(is_i64_idx)) { xa_air_h2l_box_i64_idx(idx_op, st8) } else { cons(idx_op, st8) });
                let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_vec_ref"], v_op, head(boxr)], tail(boxr));
                xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr))
            }
        };
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st9)
    }
}

/// Lower `h.str.len` into a direct offset-6 length load shifted to fixnum when known-string, or tag-2
/// check with cold `rt_b_string_length` fallback.
pub fn xa_air_h2l_emit_str_len(s_op: Val, dst: Val, known_str: Val, st: Val) -> Val {
    if al_truthy(&(known_str)) {
        let lr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], s_op, vec![sym("imm-i"), 6]], st);
        let shr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(lr)], vec![sym("imm-i"), 3]], tail(lr));
        xa_air_h2l_emit_dst(dst, "val", "l.fix.word", vec![vec![sym("var"), head(shr)]], vec![vec!["tag0", true]], tail(shr))
    } else {
        let src = xa_air_h2l_st_src(st);
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![s_op], st);
        let tgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
        let i2r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 2]], tail(tgr));
        let brf = xa_air_h2l_fresh_blk(tail(i2r));
        let fblk = head(brf);
        let brs = xa_air_h2l_fresh_blk(tail(brf));
        let sblk = head(brs);
        let brj = xa_air_h2l_fresh_blk(tail(brs));
        let jblk = head(brj);
        let st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i2r), fblk, None, sblk, None, src), tail(brj));
        let st2 = xa_air_h2l_open_blk(fblk, None, None, st1);
        let lr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], s_op, vec![sym("imm-i"), 6]], st2);
        let shr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(lr)], vec![sym("imm-i"), 3]], tail(lr));
        let fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), head(shr)]], vec![vec!["tag0", true]], tail(shr));
        let st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr)], src), tail(fwr));
        let st4 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st3);
        let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_string_length"], s_op], st4);
        let st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st5)
    }
}

/// Inline a checked byte read, preserving char-code-at as the cold fallback.
pub fn xa_air_h2l_emit_str_byte(s_op: Val, idx_op: Val, is_i64_idx: Val, known_str: Val, known_fix_idx: Val, const_k: Val, dst: Val, st: Val) -> Val {
    xa_air_h2l_emit_str_word(s_op, idx_op, is_i64_idx, known_str, known_fix_idx, const_k, "i8", "rt_b_char_code_at", dst, st)
}

/// Share tag and index guards between byte reads and unaligned little-endian u32 reads.
pub fn xa_air_h2l_emit_str_word(s_op: Val, idx_op: Val, is_i64_idx: Val, known_str: Val, known_fix_idx: Val, const_k: Val, ty: Val, rtn: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let has_const_k = (!const_k.is_none());
    let idx_known = if al_truthy(&(is_i64_idx)) {
        is_i64_idx
    } else {
        (if al_truthy(&(known_fix_idx)) { known_fix_idx } else { has_const_k })
    };
    let brf = xa_air_h2l_fresh_blk(st);
    let fblk = head(brf);
    let brs = xa_air_h2l_fresh_blk(tail(brf));
    let sblk = head(brs);
    let brj = xa_air_h2l_fresh_blk(tail(brs));
    let jblk = head(brj);
    let st1 = tail(brj);
    let st4 = (if (al_truthy(&(known_str)) && al_truthy(&(idx_known))) { st1 } else { (if al_truthy(&(known_str)) { {
        let brl = xa_air_h2l_fresh_blk(st1);
        let lblk = head(brl);
        let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx_op], tail(brl));
        let itr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 7]], tail(wir));
        let ifr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(itr)], vec![sym("imm-i"), 0]], tail(itr));
        let s0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr));
        xa_air_h2l_open_blk(lblk, None, None, s0)
    } } else { {
        let brl = xa_air_h2l_fresh_blk(st1);
        let lblk = head(brl);
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![s_op], tail(brl));
        let tgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
        let i2r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 2]], tail(tgr));
        let s0 = if al_truthy(&(idx_known)) {
            xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i2r), lblk, None, sblk, None, src), tail(i2r))
        } else {
            {
                let brix = xa_air_h2l_fresh_blk(tail(i2r));
                let ixblk = head(brix);
                let s0a = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i2r), ixblk, None, sblk, None, src), tail(brix));
                let s0b = xa_air_h2l_open_blk(ixblk, None, None, s0a);
                let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx_op], s0b);
                let itr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 7]], tail(wir));
                let ifr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(itr)], vec![sym("imm-i"), 0]], tail(itr));
                xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr))
            }
        };
        xa_air_h2l_open_blk(lblk, None, None, s0)
    } }) });
    let uir = (if al_truthy(&(has_const_k)) { cons(vec![sym("imm-i"), const_k], st4) } else { (if al_truthy(&(is_i64_idx)) { cons(idx_op, st4) } else { {
        let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx_op], st4);
        let sr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 3]], tail(wir));
        cons(vec![sym("var"), head(sr)], tail(sr))
    } }) });
    let ui_op = head(uir);
    let lr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], s_op, vec![sym("imm-i"), 6]], tail(uir));
    let bndr = if (ty == "i8") {
        xa_air_h2l_emit_fresh("b1", "l.ult", vec![ui_op, vec![sym("var"), head(lr)]], tail(lr))
    } else {
        {
            let first = xa_air_h2l_emit_fresh("b1", "l.ult", vec![ui_op, vec![sym("var"), head(lr)]], tail(lr));
            let more = xa_air_h2l_fresh_blk(tail(first));
            let sb = {
                let __th_1 = tail(more);
                let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(first), head(more), None, sblk, None, src), __th_1);
                xa_air_h2l_open_blk(head(more), None, None, __th_2)
            };
            let last = xa_air_h2l_emit_fresh("i64", "l.add", vec![ui_op, vec![sym("imm-i"), 3]], sb);
            xa_air_h2l_emit_fresh("b1", "l.ult", vec![vec![sym("var"), head(last)], vec![sym("var"), head(lr)]], tail(last))
        }
    };
    let st5 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), fblk, None, sblk, None, src), tail(bndr));
    let st6 = xa_air_h2l_open_blk(fblk, None, None, st5);
    let b8r = if al_truthy(&(has_const_k)) {
        xa_air_h2l_emit_fresh(ty, "l.load", vec![vec![sym("imm-type"), ty], s_op, vec![sym("imm-i"), (14 + const_k)]], st6)
    } else {
        xa_air_h2l_emit_fresh(ty, "l.loadx", vec![vec![sym("imm-type"), ty], s_op, ui_op, vec![sym("imm-i"), 1], vec![sym("imm-i"), 14]], st6)
    };
    let zr = xa_air_h2l_emit_fresh("i64", "l.zext", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(b8r)]], tail(b8r));
    let shr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("var"), head(zr)], vec![sym("imm-i"), 3]], tail(zr));
    let fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), head(shr)]], vec![vec!["tag0", true]], tail(shr));
    let st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr)], src), tail(fwr));
    let st8 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st7);
    let boxr = (if al_truthy(&(is_i64_idx)) { xa_air_h2l_box_i64_idx(idx_op, st8) } else { cons(idx_op, st8) });
    let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rtn], s_op, head(boxr)], tail(boxr));
    let st9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
    xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st9)
}

/// Tagged bits of an `h.const` fixnum or nil operand, or nil: `equal` against such a value is word identity, since
/// rt_equal_bool treats equal words as equal for these kinds and differing words (any tag) as unequal.
pub fn xa_air_h2l_eqv_imm_bits(opnd: Val, valtbl: Val, blocks: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) {
        None
    } else {
        let c = xa_air_h2l_const_fixnum(opnd, valtbl, blocks);
        if pairp(c) {
            (tail(c) * 8)
        } else {
            let ve = xa_air_v_val_entry(xa_air_v_op_arg1(opnd), valtbl);
            if (ve.is_none() ||
                (!((nth(5, ve)).to_string() == "h.const")) ||
                (!(numberp(nth(3, ve)))) ||
                (!(numberp(nth(4, ve)))) ||
                (nth(3, ve) < 0) ||
                (nth(4, ve) < 0)) {
                None
            } else {
                let iargs = xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(xa_air_v_blk_at(blocks, nth(3, ve))), nth(4, ve)));
                if (pairp(iargs) && al_eq(xa_air_v_op_tag(head(iargs)), sym("imm-nil"))) {
                    7
                } else {
                    None
                }
            }
        }
    }
}

/// The payload of a short ASCII string constant operand (a var defined by `h.const` of string data kept in the
/// data-kind map, see xa-air-h2l-build-data-kinds), or nil.
pub fn xa_air_h2l_short_str_const(opnd: Val, valtbl: Val, blocks: Val, dkmap: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) {
        None
    } else {
        let ve = xa_air_v_val_entry(xa_air_v_op_arg1(opnd), valtbl);
        if (ve.is_none() ||
            (!((nth(5, ve)).to_string() == "h.const")) ||
            (!(numberp(nth(3, ve)))) ||
            (!(numberp(nth(4, ve)))) ||
            (nth(3, ve) < 0) ||
            (nth(4, ve) < 0)) {
            None
        } else {
            let inst = xa_air_v_inst_at(xa_air_blk_insts(xa_air_v_blk_at(blocks, nth(3, ve))), nth(4, ve));
            let iargs = xa_air_inst_args(inst);
            let s = if (pairp(iargs) && al_eq(xa_air_v_op_tag(head(iargs)), sym("imm-data"))) {
                xa_sb_get_val(concat("$s:", xa_air_v_op_arg1(head(iargs)).to_string()), dkmap)
            } else {
                None
            };
            if (stringp(s) && al_truthy(&(xa_air_h2l_ascii_p(s, 0, s.len())))) {
                s
            } else {
                None
            }
        }
    }
}

/// True when every byte of `s` from index `i` is 7-bit ASCII.
pub fn xa_air_h2l_ascii_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if (al_at(s, i) >= 128) {
        None
    } else {
        xa_air_h2l_ascii_p(s, al_wrap((i + 1)), n)
    }
}

/// Little-endian word of the bytes of `s` from `off` (at most 8, fewer at the end; `mul` = 256^k); ASCII keeps it
/// below 2^63.
pub fn xa_air_h2l_str_word(s: Val, off: Val, k: Val, n: Val, mul: Val, acc: Val) -> Val {
    if ((k >= 8) || (al_wrap((off + k)) >= n)) {
        acc
    } else {
        xa_air_h2l_str_word(s, off, al_wrap((k + 1)), n, (mul * 256), (acc + (al_at(s, al_wrap((off + k))) * mul)))
    }
}

/// Lower `(equal x "lit")` (short ASCII literal) inline as rt_equal_bool's string case: tag 2, equal length, equal data
/// words (last one masked); each failing check passes its false condition to the join. No allocation or call.
pub fn xa_air_h2l_emit_equal_str(x_op: Val, s: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let brj = xa_air_h2l_fresh_blk(st);
    let jblk = head(brj);
    let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], tail(brj));
    let tr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
    let cr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tr)], vec![sym("imm-i"), 2]], tail(tr));
    let brl = xa_air_h2l_fresh_blk(tail(cr));
    let st1 = {
        let __th_1 = tail(brl);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), head(brl), None, jblk, vec![head(cr)], src), __th_1);
        xa_air_h2l_open_blk(head(brl), None, None, __th_2)
    };
    let lr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), 6]], st1);
    let n = s.len();
    let er = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(lr)], vec![sym("imm-i"), n]], tail(lr));
    let st2 = xa_air_h2l_equal_str_words(x_op, s, 0, n, head(er), jblk, src, tail(er));
    xa_air_h2l_open_blk(jblk, vec![vec![dst, "b1", None]], None, st2)
}

/// Emit the word compares of xa-air-h2l-emit-equal-str from byte `off`; `cv` is the previous check's condition.
pub fn xa_air_h2l_equal_str_words(x_op: Val, s: Val, off: Val, n: Val, cv: Val, jblk: Val, src: Val, st: Val) -> Val {
    if (off >= n) {
        xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![cv], src), st)
    } else {
        let brw = xa_air_h2l_fresh_blk(st);
        let st1 = {
            let __th_1 = tail(brw);
            let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(cv, head(brw), None, jblk, vec![cv], src), __th_1);
            xa_air_h2l_open_blk(head(brw), None, None, __th_2)
        };
        let rem = al_wrap((n - off));
        let wr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), al_wrap((14 + off))]], st1);
        let mr = if (rem >= 8) {
            wr
        } else {
            xa_air_h2l_emit_fresh("i64", "l.and", vec![
                vec![sym("var"), head(wr)],
                vec![sym("imm-i"), al_wrap((al_wrap((1 << (al_wrap((8 * rem)) & 63))) - 1))]
            ], tail(wr))
        };
        let er = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(mr)], vec![sym("imm-i"), xa_air_h2l_str_word(s, off, 0, n, 1, 0)]], tail(mr));
        xa_air_h2l_equal_str_words(x_op, s, al_wrap((off + 8)), n, head(er), jblk, src, tail(er))
    }
}

/// Lower `bytes-skip-ws` inline for token boundaries (byte at idx > 32 -> idx; one space then > 32 -> idx + 1).
/// In sandbox mode 2 use the cold runtime call even at a token boundary; it accounts for fuel as well as scanning.
pub fn xa_air_h2l_emit_skip_ws(s_op: Val, i_op: Val, known_str: Val, known_fix: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let i_nm = xa_air_v_op_arg1(i_op);
    let brs = xa_air_h2l_fresh_blk(st);
    let sblk = head(brs);
    let brj = xa_air_h2l_fresh_blk(tail(brs));
    let jblk = head(brj);
    let brf = xa_air_h2l_fresh_blk(tail(brj));
    let fblk = head(brf);
    let sbr = xa_air_h2l_emit_fresh("i64", "l.tc.load", vec![vec![sym("imm-type"), "i64"], vec![sym("imm-sym"), "sandbox"]], tail(brf));
    let scr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(sbr)], vec![sym("imm-i"), 2]], tail(sbr));
    let stf = {
        let __th_1 = tail(scr);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(scr), sblk, None, fblk, None, src), __th_1);
        xa_air_h2l_open_blk(fblk, None, None, __th_2)
    };
    let st1 = if al_truthy(&(known_str)) {
        stf
    } else {
        {
            let brn = xa_air_h2l_fresh_blk(stf);
            let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![s_op], tail(brn));
            let tr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
            let cr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tr)], vec![sym("imm-i"), 2]], tail(tr));
            let __th_1 = tail(cr);
            let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), head(brn), None, sblk, None, src), __th_1);
            xa_air_h2l_open_blk(head(brn), None, None, __th_2)
        }
    };
    let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![i_op], st1);
    let wi_op = vec![sym("var"), head(wir)];
    let st2 = if al_truthy(&(known_fix)) {
        tail(wir)
    } else {
        {
            let brn = xa_air_h2l_fresh_blk(tail(wir));
            let tr = xa_air_h2l_emit_fresh("i64", "l.and", vec![wi_op, vec![sym("imm-i"), 7]], tail(brn));
            let cr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tr)], vec![sym("imm-i"), 0]], tail(tr));
            let __th_1 = tail(cr);
            let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), head(brn), None, sblk, None, src), __th_1);
            xa_air_h2l_open_blk(head(brn), None, None, __th_2)
        }
    };
    let posr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![wi_op, vec![sym("imm-i"), 3]], st2);
    let pos_op = vec![sym("var"), head(posr)];
    let lenr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], s_op, vec![sym("imm-i"), 6]], tail(posr));
    let len_op = vec![sym("var"), head(lenr)];
    let in0r = xa_air_h2l_emit_fresh("b1", "l.ult", vec![pos_op, len_op], tail(lenr));
    let br0 = xa_air_h2l_fresh_blk(tail(in0r));
    let b0blk = head(br0);
    let st3 = {
        let __th_1 = tail(br0);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(in0r), b0blk, None, sblk, None, src), __th_1);
        xa_air_h2l_open_blk(b0blk, None, None, __th_2)
    };
    let c0r = xa_air_h2l_emit_fresh("i8", "l.loadx", vec![vec![sym("imm-type"), "i8"], s_op, pos_op, vec![sym("imm-i"), 1], vec![sym("imm-i"), 14]], st3);
    let z0r = xa_air_h2l_emit_fresh("i64", "l.zext", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(c0r)]], tail(c0r));
    let z0_op = vec![sym("var"), head(z0r)];
    let g0r = xa_air_h2l_emit_fresh("b1", "l.gt", vec![z0_op, vec![sym("imm-i"), 32]], tail(z0r));
    let brsp = xa_air_h2l_fresh_blk(tail(g0r));
    let spblk = head(brsp);
    let st4 = {
        let __th_1 = tail(brsp);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(g0r), jblk, vec![i_nm], spblk, None, src), __th_1);
        xa_air_h2l_open_blk(spblk, None, None, __th_2)
    };
    let e0r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![z0_op, vec![sym("imm-i"), 32]], st4);
    let brn1 = xa_air_h2l_fresh_blk(tail(e0r));
    let n1blk = head(brn1);
    let st5 = {
        let __th_1 = tail(brn1);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(e0r), n1blk, None, sblk, None, src), __th_1);
        xa_air_h2l_open_blk(n1blk, None, None, __th_2)
    };
    let p1r = xa_air_h2l_emit_fresh("i64", "l.add", vec![pos_op, vec![sym("imm-i"), 1]], st5);
    let p1_op = vec![sym("var"), head(p1r)];
    let in1r = xa_air_h2l_emit_fresh("b1", "l.ult", vec![p1_op, len_op], tail(p1r));
    let br1 = xa_air_h2l_fresh_blk(tail(in1r));
    let b1blk = head(br1);
    let st6 = {
        let __th_1 = tail(br1);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(in1r), b1blk, None, sblk, None, src), __th_1);
        xa_air_h2l_open_blk(b1blk, None, None, __th_2)
    };
    let c1r = xa_air_h2l_emit_fresh("i8", "l.loadx", vec![vec![sym("imm-type"), "i8"], s_op, p1_op, vec![sym("imm-i"), 1], vec![sym("imm-i"), 14]], st6);
    let z1r = xa_air_h2l_emit_fresh("i64", "l.zext", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(c1r)]], tail(c1r));
    let g1r = xa_air_h2l_emit_fresh("b1", "l.gt", vec![vec![sym("var"), head(z1r)], vec![sym("imm-i"), 32]], tail(z1r));
    let bra = xa_air_h2l_fresh_blk(tail(g1r));
    let ablk = head(bra);
    let st7 = {
        let __th_1 = tail(bra);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(g1r), ablk, None, sblk, None, src), __th_1);
        xa_air_h2l_open_blk(ablk, None, None, __th_2)
    };
    let w8r = xa_air_h2l_emit_fresh("i64", "l.add", vec![wi_op, vec![sym("imm-i"), 8]], st7);
    let fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", vec![vec![sym("var"), head(w8r)]], vec![vec!["tag0", true]], tail(w8r));
    let st8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr)], src), tail(fwr));
    let st9 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st8);
    let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_bytes_skip_ws"], s_op, i_op], st9);
    let st10 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
    xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st10)
}

/// Inline empty-root fast path for h.map.get when map kind is known and key is statically known non-symbol.
pub fn xa_air_h2l_emit_map_get_raw(m_op: Val, k_op: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let bre = xa_air_h2l_fresh_blk(st);
    let eblk = head(bre);
    let brs = xa_air_h2l_fresh_blk(tail(bre));
    let sblk = head(brs);
    let brj = xa_air_h2l_fresh_blk(tail(brs));
    let jblk = head(brj);
    let rootr = xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], m_op, vec![sym("imm-i"), 11]], tail(brj));
    let rwr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![vec![sym("var"), head(rootr)]], tail(rootr));
    let ier = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(rwr)], vec![sym("imm-i"), 7]], tail(rwr));
    let st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ier), eblk, None, sblk, None, src), tail(ier));
    let st2 = xa_air_h2l_open_blk(eblk, None, None, st1);
    let nilr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-nil")]], st2);
    let st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(nilr)], src), tail(nilr));
    let st4 = xa_air_h2l_open_blk(sblk, None, None, st3);
    let rvr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_map_get_raw"], m_op, k_op], st4);
    let st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(rvr)], src), tail(rvr));
    xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st5)
}

/// Inline 1-level HAMT root lookup for h.map.get when map kind is known
pub fn xa_air_h2l_emit_map_get(m_op: Val, k_op: Val, known_sym: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let bre = xa_air_h2l_fresh_blk(st);
    let eblk = head(bre);
    let brh = xa_air_h2l_fresh_blk(tail(bre));
    let hblk = head(brh);
    let brm = xa_air_h2l_fresh_blk(tail(brh));
    let mblk = head(brm);
    let brsl = xa_air_h2l_fresh_blk(tail(brm));
    let slotblk = head(brsl);
    let brp = xa_air_h2l_fresh_blk(tail(brsl));
    let pairblk = head(brp);
    let brv = xa_air_h2l_fresh_blk(tail(brp));
    let valblk = head(brv);
    let brss = xa_air_h2l_fresh_blk(tail(brv));
    let sblk_sym = head(brss);
    let brj = xa_air_h2l_fresh_blk(tail(brss));
    let jblk = head(brj);
    let rootr = xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], m_op, vec![sym("imm-i"), 11]], tail(brj));
    let root = head(rootr);
    let rwr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![vec![sym("var"), root]], tail(rootr));
    let ier = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(rwr)], vec![sym("imm-i"), 7]], tail(rwr));
    let st1 = if al_truthy(&(known_sym)) {
        xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ier), eblk, None, hblk, None, src), tail(ier))
    } else {
        {
            let brc = xa_air_h2l_fresh_blk(tail(ier));
            let cblk = head(brc);
            let brsr = xa_air_h2l_fresh_blk(tail(brc));
            let sblk_raw = head(brsr);
            let s0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ier), eblk, None, cblk, None, src), tail(brsr));
            let s1 = xa_air_h2l_open_blk(cblk, None, None, s0);
            let kwr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![k_op], s1);
            let ktgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(kwr)], vec![sym("imm-i"), 7]], tail(kwr));
            let isr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(ktgr)], vec![sym("imm-i"), 3]], tail(ktgr));
            let s2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), hblk, None, sblk_raw, None, src), tail(isr));
            let s3 = xa_air_h2l_open_blk(sblk_raw, None, vec!["cold"], s2);
            let rvr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_map_get_raw"], m_op, k_op], s3);
            xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(rvr)], src), tail(rvr))
        }
    };
    let st2 = xa_air_h2l_open_blk(hblk, None, None, st1);
    let hr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], k_op, vec![sym("imm-i"), 13]], st2);
    let bmr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), root], vec![sym("imm-i"), 3]], tail(hr));
    let colr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(bmr)], vec![sym("imm-i"), 4294967296]], tail(bmr));
    let ncr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(colr)], vec![sym("imm-i"), 0]], tail(colr));
    let st3 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ncr), mblk, None, sblk_sym, None, src), tail(ncr));
    let st4 = xa_air_h2l_open_blk(mblk, None, None, st3);
    let idx5r = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(hr)], vec![sym("imm-i"), 31]], st4);
    let bitr = xa_air_h2l_emit_fresh("i64", "l.shl", vec![vec![sym("imm-i"), 1], vec![sym("var"), head(idx5r)]], tail(idx5r));
    let presr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(bmr)], vec![sym("var"), head(bitr)]], tail(bitr));
    let hasr = xa_air_h2l_emit_fresh("b1", "l.ne", vec![vec![sym("var"), head(presr)], vec![sym("imm-i"), 0]], tail(presr));
    let st5 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(hasr), slotblk, None, eblk, None, src), tail(hasr));
    let st6 = xa_air_h2l_open_blk(slotblk, None, None, st5);
    let maskr = xa_air_h2l_emit_fresh("i64", "l.sub", vec![vec![sym("var"), head(bitr)], vec![sym("imm-i"), 1]], st6);
    let maskedr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(bmr)], vec![sym("var"), head(maskr)]], tail(maskr));
    let slotr = xa_air_h2l_emit_fresh("i64", "l.popcnt", vec![vec![sym("var"), head(maskedr)]], tail(maskedr));
    let entr = xa_air_h2l_emit_fresh("val", "l.loadx", vec![
        vec![sym("imm-type"), "val"],
        vec![sym("var"), root],
        vec![sym("var"), head(slotr)],
        vec![sym("imm-i"), 8],
        vec![sym("imm-i"), 11]
    ], tail(slotr));
    let ewr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![vec![sym("var"), head(entr)]], tail(entr));
    let etgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(ewr)], vec![sym("imm-i"), 7]], tail(ewr));
    let ispr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(etgr)], vec![sym("imm-i"), 1]], tail(etgr));
    let st7 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ispr), pairblk, None, sblk_sym, None, src), tail(ispr));
    let st8 = xa_air_h2l_open_blk(pairblk, None, None, st7);
    let ekr = xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], vec![sym("var"), head(entr)], vec![sym("imm-i"), 7]], st8);
    let ekwr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![vec![sym("var"), head(ekr)]], tail(ekr));
    let kwr2 = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![k_op], tail(ekwr));
    let kmr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(ekwr)], vec![sym("var"), head(kwr2)]], tail(kwr2));
    let st9 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(kmr), valblk, None, eblk, None, src), tail(kmr));
    let st10 = xa_air_h2l_open_blk(valblk, None, None, st9);
    let vr = xa_air_h2l_emit_fresh("val", "l.load", vec![vec![sym("imm-type"), "val"], vec![sym("var"), head(entr)], vec![sym("imm-i"), 15]], st10);
    let st11 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(vr)], src), tail(vr));
    let st12 = xa_air_h2l_open_blk(eblk, None, None, st11);
    let nilr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-nil")]], st12);
    let st13 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(nilr)], src), tail(nilr));
    let st14 = xa_air_h2l_open_blk(sblk_sym, None, vec!["cold"], st13);
    let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_map_get_sym_raw"], m_op, k_op], st14);
    let st15 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
    xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st15)
}

/// Inline f64 math, comparisons & box/unbox
/// Map binary f64 runtime builtin names (`rt_b_f64_{add,sub,mul,div}`) to their AIR-L floating-point opcodes.
pub fn xa_air_h2l_f64_bin_lop(rtn: Val) -> Val {
    if (rtn == "rt_b_f64_add") {
        "l.fadd"
    } else if (rtn == "rt_b_f64_sub") {
        "l.fsub"
    } else if (rtn == "rt_b_f64_mul") {
        "l.fmul"
    } else if (rtn == "rt_b_f64_div") {
        "l.fdiv"
    } else {
        None
    }
}

/// Map f64 comparison runtime builtin names (`rt_b_f64_{lt,gt,eq}`) to ordered `l.fcmp` predicates
/// (`olt`/`ogt`/`oeq`).
pub fn xa_air_h2l_f64_cmp_pred(rtn: Val) -> Val {
    if (rtn == "rt_b_f64_lt") {
        "olt"
    } else if (rtn == "rt_b_f64_gt") {
        "ogt"
    } else if (rtn == "rt_b_f64_eq") {
        "oeq"
    } else {
        None
    }
}

/// Look up whether a boxed `val` operand has an already-live unboxed `f64` SSA register in the current
/// block's `f64-unbox-map`.
pub fn xa_air_h2l_lookup_unboxed_f64(x_op: Val, st: Val) -> Val {
    if al_eq(xa_air_v_op_tag(x_op), sym("var")) {
        xa_sb_get_val(xa_air_v_op_arg1(x_op), xa_air_h2l_st_f64map(st))
    } else {
        None
    }
}

/// Obtain an unboxed `f64` SSA value by reusing `f64-unbox-map`, directly loading offset 3 if known-f64,
/// or checking tag 5 / subtag 216 before loading.
pub fn xa_air_h2l_unbox_f64_chk(x_op: Val, known_f64: Val, fail_blk: Val, src: Val, st: Val) -> Val {
    let uv = xa_air_h2l_lookup_unboxed_f64(x_op, st);
    if (!uv.is_none()) {
        cons(uv, st)
    } else if al_truthy(&(known_f64)) {
        xa_air_h2l_emit_fresh("f64", "l.load", vec![vec![sym("imm-type"), "f64"], x_op, vec![sym("imm-i"), 3]], st)
    } else {
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], st);
        let tgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
        let i5r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 5]], tail(tgr));
        let brh = xa_air_h2l_fresh_blk(tail(i5r));
        let hblk = head(brh);
        let bro = xa_air_h2l_fresh_blk(tail(brh));
        let oblk = head(bro);
        let st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i5r), hblk, None, fail_blk, None, src), tail(bro));
        let st2 = xa_air_h2l_open_blk(hblk, None, None, st1);
        let hdrr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), -5]], st2);
        let subr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(hdrr)], vec![sym("imm-i"), 248]], tail(hdrr));
        let isr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(subr)], vec![sym("imm-i"), 216]], tail(subr));
        let __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(isr), oblk, None, fail_blk, None, src), tail(isr));
        let __th_2 = xa_air_h2l_open_blk(oblk, None, None, __th_1);
        xa_air_h2l_emit_fresh("f64", "l.load", vec![vec![sym("imm-type"), "f64"], x_op, vec![sym("imm-i"), 3]], __th_2)
    }
}

/// Box an `f64` SSA value into a 16-byte tag-5/header-4312 heap object, recording it in `f64-unbox-map`
/// and skipping allocation when in `elide-box-set`.
pub fn xa_air_h2l_box_f64_to(fvar: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    if dst.is_none() {
        let pr = xa_air_h2l_emit_fresh("ptr", "l.alloc", vec![vec![sym("imm-i"), 16], vec![sym("imm-i"), 4312]], st);
        let p = head(pr);
        let st1 = xa_air_h2l_emit(None, "l.store", vec![
            vec![sym("imm-type"), "f64"],
            vec![sym("var"), p],
            vec![sym("imm-i"), 8],
            vec![sym("var"), fvar]
        ], None, tail(pr));
        xa_air_h2l_emit_fresh("val", "l.tag", vec![vec![sym("var"), p], vec![sym("imm-i"), 5]], st1)
    } else {
        let st_rec = xa_air_h2l_st_set_f64map(st, xa_sb_put(dst, fvar, xa_air_h2l_st_f64map(st)));
        if al_truthy(&(xa_sb_has_p(dst, xa_air_h2l_st_elidebox(st_rec)))) {
            cons(dst, st_rec)
        } else {
            let pr = xa_air_h2l_emit_fresh("ptr", "l.alloc", vec![vec![sym("imm-i"), 16], vec![sym("imm-i"), 4312]], st_rec);
            let p = head(pr);
            let st1 = xa_air_h2l_emit(None, "l.store", vec![
                vec![sym("imm-type"), "f64"],
                vec![sym("var"), p],
                vec![sym("imm-i"), 8],
                vec![sym("var"), fvar]
            ], None, tail(pr));
            cons(
                dst,
                xa_air_h2l_emit_facts(vec![vec![dst, "val"]], "l.tag", vec![vec![sym("var"), p], vec![sym("imm-i"), 5]], facts, attrs, st1)
            )
        }
    }
}

/// Lower `(f64 x)` on a known fixnum via `l.cvt.f64.i64` followed by (potentially elided) f64 boxing.
pub fn xa_air_h2l_emit_f64_from_fix(x_op: Val, a_const: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    let fr = if (!a_const.is_none()) {
        xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", vec![vec![sym("imm-i"), tail(a_const)]], st)
    } else {
        {
            let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], st);
            let sr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 3]], tail(wr));
            xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", vec![vec![sym("var"), head(sr)]], tail(sr))
        }
    };
    tail(xa_air_h2l_box_f64_to(head(fr), dst, facts, attrs, tail(fr)))
}

/// Lower an elided-box `(f64 x)` on a dynamic value directly into an unboxed `f64` join value (inline
/// fixnum convert or cold `rt_b_f64` + unbox).
pub fn xa_air_h2l_emit_f64_dyn_unboxed(num_op: Val, dst: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![num_op], st);
    let w = head(wr);
    let tgr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), w], vec![sym("imm-i"), 7]], tail(wr));
    let ifr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tgr)], vec![sym("imm-i"), 0]], tail(tgr));
    let brf = xa_air_h2l_fresh_blk(tail(ifr));
    let fblk = head(brf);
    let brs = xa_air_h2l_fresh_blk(tail(brf));
    let sblk = head(brs);
    let brj = xa_air_h2l_fresh_blk(tail(brs));
    let jblk = head(brj);
    let fvr = xa_air_h2l_fresh_val(tail(brj));
    let f_res = head(fvr);
    let st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), fblk, None, sblk, None, src), tail(fvr));
    let st2 = xa_air_h2l_open_blk(fblk, None, None, st1);
    let sr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), w], vec![sym("imm-i"), 3]], st2);
    let cvr = xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", vec![vec![sym("var"), head(sr)]], tail(sr));
    let st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(cvr)], src), tail(cvr));
    let st4 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st3);
    let bvr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_f64"], num_op], st4);
    let uvr = xa_air_h2l_emit_fresh("f64", "call.rt", vec![vec![sym("imm-sym"), "rt_f64_unbox"], vec![sym("var"), head(bvr)]], tail(bvr));
    let st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(uvr)], src), tail(uvr));
    let st6 = xa_air_h2l_open_blk(jblk, vec![vec![f_res, "f64", None]], None, st5);
    xa_air_h2l_st_set_f64map(st6, xa_sb_put(dst, f_res, xa_air_h2l_st_f64map(st6)))
}

/// Lower `rt_b_f64_{add,sub,mul,div}` into inline unbox + `l.fadd/fsub/fmul/fdiv` + box (eliding
/// guards/boxing when proven safe), with cold runtime fallback.
pub fn xa_air_h2l_emit_f64_bin(lop: Val, rtn: Val, a_op: Val, b_op: Val, ka: Val, kb: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    let ka1 = (if al_truthy(&(ka)) { ka } else { (!(xa_air_h2l_lookup_unboxed_f64(a_op, st)).is_none()) });
    let kb1 = (if al_truthy(&(kb)) { kb } else { (!(xa_air_h2l_lookup_unboxed_f64(b_op, st)).is_none()) });
    if (al_truthy(&(ka1)) && al_truthy(&(kb1))) {
        let src = xa_air_h2l_st_src(st);
        let ar = xa_air_h2l_unbox_f64_chk(a_op, true, None, src, st);
        let br = xa_air_h2l_unbox_f64_chk(b_op, true, None, src, tail(ar));
        let vr = xa_air_h2l_emit_fresh("f64", lop, vec![vec![sym("var"), head(ar)], vec![sym("var"), head(br)]], tail(br));
        tail(xa_air_h2l_box_f64_to(head(vr), dst, facts, attrs, tail(vr)))
    } else {
        let src = xa_air_h2l_st_src(st);
        let brs = xa_air_h2l_fresh_blk(st);
        let sblk = head(brs);
        let brj = xa_air_h2l_fresh_blk(tail(brs));
        let jblk = head(brj);
        let ar = xa_air_h2l_unbox_f64_chk(a_op, ka1, sblk, src, tail(brj));
        let br = xa_air_h2l_unbox_f64_chk(b_op, kb1, sblk, src, tail(ar));
        let vr = xa_air_h2l_emit_fresh("f64", lop, vec![vec![sym("var"), head(ar)], vec![sym("var"), head(br)]], tail(br));
        let bxr = xa_air_h2l_box_f64_to(head(vr), None, None, None, tail(vr));
        let st1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(bxr)], src), tail(bxr));
        let st2 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st1);
        let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rtn], a_op, b_op], st2);
        let st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st3)
    }
}

/// Lower `rt_b_f64_sqrt` into inline unbox + `l.fsqrt` + box, falling back to the runtime call if the
/// operand is not known f64.
pub fn xa_air_h2l_emit_f64_sqrt(a_op: Val, ka: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    let ka1 = (if al_truthy(&(ka)) { ka } else { (!(xa_air_h2l_lookup_unboxed_f64(a_op, st)).is_none()) });
    if al_truthy(&(ka1)) {
        let ar = xa_air_h2l_unbox_f64_chk(a_op, true, None, xa_air_h2l_st_src(st), st);
        let vr = xa_air_h2l_emit_fresh("f64", "l.fsqrt", vec![vec![sym("var"), head(ar)]], tail(ar));
        tail(xa_air_h2l_box_f64_to(head(vr), dst, facts, attrs, tail(vr)))
    } else {
        let src = xa_air_h2l_st_src(st);
        let brs = xa_air_h2l_fresh_blk(st);
        let sblk = head(brs);
        let brj = xa_air_h2l_fresh_blk(tail(brs));
        let jblk = head(brj);
        let ar = xa_air_h2l_unbox_f64_chk(a_op, None, sblk, src, tail(brj));
        let vr = xa_air_h2l_emit_fresh("f64", "l.fsqrt", vec![vec![sym("var"), head(ar)]], tail(ar));
        let bxr = xa_air_h2l_box_f64_to(head(vr), None, None, None, tail(vr));
        let st1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(bxr)], src), tail(bxr));
        let st2 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st1);
        let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), "rt_b_f64_sqrt"], a_op], st2);
        let st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st3)
    }
}

/// Lower `rt_b_f64_{lt,gt,eq}` into inline unbox + `l.fcmp` + `l.select` of `t`/`nil`, with cold runtime
/// fallback on non-f64 inputs.
pub fn xa_air_h2l_emit_f64_cmp(pred: Val, rtn: Val, a_op: Val, b_op: Val, ka: Val, kb: Val, dst: Val, st: Val) -> Val {
    let ka1 = (if al_truthy(&(ka)) { ka } else { (!(xa_air_h2l_lookup_unboxed_f64(a_op, st)).is_none()) });
    let kb1 = (if al_truthy(&(kb)) { kb } else { (!(xa_air_h2l_lookup_unboxed_f64(b_op, st)).is_none()) });
    if (al_truthy(&(ka1)) && al_truthy(&(kb1))) {
        let src = xa_air_h2l_st_src(st);
        let ar = xa_air_h2l_unbox_f64_chk(a_op, true, None, src, st);
        let br = xa_air_h2l_unbox_f64_chk(b_op, true, None, src, tail(ar));
        let cr = xa_air_h2l_emit_fresh("b1", "l.fcmp", vec![vec![sym("imm-sym"), pred], vec![sym("var"), head(ar)], vec![sym("var"), head(br)]], tail(br));
        let tvr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-t")]], tail(cr));
        let nvr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-nil")]], tail(tvr));
        xa_air_h2l_emit_dst(dst, "val", "l.select", vec![vec![sym("var"), head(cr)], vec![sym("var"), head(tvr)], vec![sym("var"), head(nvr)]], None, tail(nvr))
    } else {
        let src = xa_air_h2l_st_src(st);
        let brs = xa_air_h2l_fresh_blk(st);
        let sblk = head(brs);
        let brj = xa_air_h2l_fresh_blk(tail(brs));
        let jblk = head(brj);
        let ar = xa_air_h2l_unbox_f64_chk(a_op, ka1, sblk, src, tail(brj));
        let br = xa_air_h2l_unbox_f64_chk(b_op, kb1, sblk, src, tail(ar));
        let cr = xa_air_h2l_emit_fresh("b1", "l.fcmp", vec![vec![sym("imm-sym"), pred], vec![sym("var"), head(ar)], vec![sym("var"), head(br)]], tail(br));
        let tvr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-t")]], tail(cr));
        let nvr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-nil")]], tail(tvr));
        let selr = xa_air_h2l_emit_fresh("val", "l.select", vec![vec![sym("var"), head(cr)], vec![sym("var"), head(tvr)], vec![sym("var"), head(nvr)]], tail(nvr));
        let st1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(selr)], src), tail(selr));
        let st2 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st1);
        let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rtn], a_op, b_op], st2);
        let st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st3)
    }
}

/// Lower `h.f64.unbox` by forwarding a cached unboxed `f64`, loading offset 3 for known f64, or guarding
/// with cold `rt_f64_unbox` fallback.
pub fn xa_air_h2l_emit_f64_unbox(x_op: Val, known_f64: Val, dst: Val, st: Val) -> Val {
    let uv = xa_air_h2l_lookup_unboxed_f64(x_op, st);
    if ((!uv.is_none()) &&
        (!dst.is_none()) &&
        al_truthy(&(xa_sb_has_p(dst, xa_air_h2l_st_localf(st))))) {
        xa_air_h2l_st_set_subst(st, xa_sb_put(dst, uv, xa_air_h2l_st_subst(st)))
    } else if (!uv.is_none()) {
        xa_air_h2l_emit_dst(dst, "f64", "l.fsub", vec![vec![sym("var"), uv], vec![sym("imm-f"), "0.0"]], None, st)
    } else if al_truthy(&(known_f64)) {
        xa_air_h2l_emit_dst(dst, "f64", "l.load", vec![vec![sym("imm-type"), "f64"], x_op, vec![sym("imm-i"), 3]], None, st)
    } else {
        let src = xa_air_h2l_st_src(st);
        let brs = xa_air_h2l_fresh_blk(st);
        let sblk = head(brs);
        let brj = xa_air_h2l_fresh_blk(tail(brs));
        let jblk = head(brj);
        let fr = xa_air_h2l_unbox_f64_chk(x_op, None, sblk, src, tail(brj));
        let st1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fr)], src), tail(fr));
        let st2 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st1);
        let svr = xa_air_h2l_emit_fresh("f64", "call.rt", vec![vec![sym("imm-sym"), "rt_f64_unbox"], x_op], st2);
        let st3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "f64", None]], None, st3)
    }
}

/// Re-box an `i64` index operand back to `val` before lowering container ops (`h.vec.ref`/`set`,
/// `h.str.byte`) to runtime fallback calls.
pub fn xa_air_h2l_box_i64_idx_op(op: Val, args: Val, valtbl: Val, st: Val) -> Val {
    if (((op == "h.vec.ref") ||
            (op == "h.vec.set") ||
            (op == "h.vec.set.reuse") ||
            (op == "h.str.byte")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        (xa_air_v_op_type(nth(1, args), valtbl) == "i64")) {
        let br = xa_air_h2l_box_i64_idx(nth(1, args), st);
        let vop = head(br);
        let nargs = if pairp(tail(tail(args))) {
            cons(nth(0, args), cons(vop, tail(tail(args))))
        } else {
            vec![nth(0, args), vop]
        };
        cons(nargs, tail(br))
    } else {
        cons(args, st)
    }
}

/// Ensure FBIP in-place reuse ops (`*.reuse`) retain a `("reuse" t)` attribute when lowered to `call.rt`.
pub fn xa_air_h2l_reuse_attrs(op: Val, attrs: Val) -> Val {
    if (((op == "h.vec.set.reuse") || (op == "h.map.put.reuse") || (op == "h.rev.reuse")) &&
        (xa_air_v_get_attr(attrs, "reuse")).is_none() &&
        (!(al_truthy(&(xa_air_v_in_list_p("reuse", attrs)))))) {
        cons(vec!["reuse", true], attrs)
    } else {
        attrs
    }
}

/// Extract a compile-time non-negative index within `[0, max-k]` from an `i64` immediate or constant
/// fixnum for direct-offset loads.
pub fn xa_air_h2l_const_nonneg_idx(idx_op: Val, is_i64: Val, b_const: Val, max_k: Val) -> Val {
    if al_truthy(&(is_i64)) {
        if al_eq(xa_air_v_op_tag(idx_op), sym("imm-i")) {
            let k = xa_air_v_op_arg1(idx_op);
            if (numberp(k) && (!f64p(k)) && (k >= 0) && (k <= max_k)) {
                k
            } else {
                None
            }
        } else {
            None
        }
    } else if ((!b_const.is_none()) && (tail(b_const) >= 0) && (tail(b_const) <= max_k)) {
        tail(b_const)
    } else {
        None
    }
}

/// Lower `rt_b_f64_to_str` to `rt_f64_to_str_raw` when the input is an unboxed/known f64 or known fixnum,
/// avoiding intermediate boxing.
pub fn xa_air_h2l_emit_f64_to_str(ins: Val, args: Val, orig_args: Val, dsts: Val, facts: Val, attrs: Val, kmap: Val, kfix1: Val, b_const: Val, src: Val, st: Val) -> Val {
    let a0 = nth(1, args);
    let oa0 = (if (pairp(orig_args) && pairp(tail(orig_args))) { nth(1, orig_args) } else { a0 });
    let uv = xa_air_h2l_lookup_unboxed_f64(a0, st);
    let kf = al_or(xa_air_h2l_op_is_kind_p(oa0, kmap, "f64"), || xa_air_h2l_op_is_kind_p(a0, kmap, "f64"));
    if (!uv.is_none()) {
        xa_air_h2l_emit_facts(dsts, "call.rt", vec![vec![sym("imm-sym"), "rt_f64_to_str_raw"], vec![sym("var"), uv]], facts, attrs, st)
    } else if al_truthy(&(kf)) {
        let fr = xa_air_h2l_emit_fresh("f64", "l.load", vec![vec![sym("imm-type"), "f64"], a0, vec![sym("imm-i"), 3]], st);
        xa_air_h2l_emit_facts(dsts, "call.rt", vec![vec![sym("imm-sym"), "rt_f64_to_str_raw"], vec![sym("var"), head(fr)]], facts, attrs, tail(fr))
    } else if al_truthy(&(kfix1)) {
        let fr = if (!b_const.is_none()) {
            xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", vec![vec![sym("imm-i"), tail(b_const)]], st)
        } else {
            {
                let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![a0], st);
                let sr = xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 3]], tail(wr));
                xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", vec![vec![sym("var"), head(sr)]], tail(sr))
            }
        };
        xa_air_h2l_emit_facts(dsts, "call.rt", vec![vec![sym("imm-sym"), "rt_f64_to_str_raw"], vec![sym("var"), head(fr)]], facts, attrs, tail(fr))
    } else {
        xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs), st)
    }
}

/// Dispatch one AIR-H instruction. Walk the fixed record spine once, and do not unpack
/// facts or attributes when an unchanged instruction can be forwarded verbatim.
pub fn xa_air_h2l_inst(ins: Val, valtbl: Val, blocks: Val, st: Val) -> Val {
    let fields = tail(ins);
    let op_args = tail(fields);
    let arg_meta = tail(op_args);
    let meta = tail(arg_meta);
    let op0 = head(op_args);
    let op = (if stringp(op0) { op0 } else { op0.to_string() });
    let dsts = head(fields);
    let src = head(tail(meta));
    let st0 = xa_air_h2l_st_set_src(st, src);
    let action = xa_air_h2l_vs_action(dsts, xa_air_h2l_st_vs(st0));
    if al_eq(action, sym("skip")) {
        st0
    } else if (!action.is_none()) {
        xa_air_h2l_emit_dst(head(head(dsts)), "b1", "l.eq", vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), (if al_eq(action, true) { 0 } else { 1 })]], None, st0)
    } else {
        let orig_args = head(arg_meta);
        let subst = xa_air_h2l_st_subst(st0);
        let args = if (orig_args.is_none() || (subst.len() == 0)) {
            orig_args
        } else {
            xa_air_h2l_subst_scan(orig_args, orig_args, subst)
        };
        if (al_truthy(&(string_eq_at(op, 0, "l."))) ||
            (op == "h.const") ||
            (op == "call") ||
            (op == "call.clo")) {
            xa_air_h2l_emit_inst(if al_eq(args, orig_args) {
                ins
            } else {
                xa_air_mk_inst(dsts, op0, args, head(meta), src, nth(2, meta))
            }, st0)
        } else {
            xa_air_h2l_inst_h(ins, op0, op, dsts, orig_args, args, head(meta), src, nth(2, meta), subst, valtbl, blocks, st0)
        }
    }
}

/// Lower simple H-ops before handing arithmetic and runtime specializations to the slow dispatch.
// local
fn xa_air_h2l_inst_h(ins: Val, op0: Val, op: Val, dsts: Val, orig_args: Val, args: Val, facts: Val, src: Val, attrs: Val, subst: Val, valtbl: Val, blocks: Val, st0: Val) -> Val {
    if (op == "h.refine") {
        let a0 = nth(0, args);
        if (al_eq(xa_air_v_op_tag(a0), sym("var")) &&
            pairp(dsts) &&
            (xa_sb_get_val(head(head(dsts)), subst)).is_none()) {
            xa_air_h2l_emit_inst((if al_eq(args, orig_args) { ins } else { xa_air_mk_inst(dsts, op0, args, facts, src, attrs) }), st0)
        } else if al_eq(xa_air_v_op_tag(a0), sym("var")) {
            st0
        } else {
            let d0ty = (if pairp(dsts) { xa_air_v_dst_type(head(dsts)) } else { None });
            let ty = (if d0ty.is_none() { "val" } else { d0ty });
            if (ty == "i64") {
                xa_air_h2l_emit_facts(dsts, "l.add", vec![a0, vec![sym("imm-i"), 0]], facts, attrs, st0)
            } else {
                xa_air_h2l_emit_facts(dsts, "h.const", vec![a0], facts, attrs, st0)
            }
        }
    } else if (op == "h.check") {
        let kind = xa_air_v_op_arg1(nth(0, args));
        let x_op = nth(1, args);
        let is_var = al_eq(xa_air_v_op_tag(x_op), sym("var"));
        let imr = if al_truthy(&(is_var)) {
            cons(None, st0)
        } else {
            xa_air_h2l_emit_fresh("val", "h.const", vec![x_op], st0)
        };
        let chk_op = (if al_truthy(&(is_var)) { x_op } else { vec![sym("var"), head(imr)] });
        let ir = xa_air_h2l_emit_is(kind, chk_op, None, tail(imr));
        let cvar = head(ir);
        let bro = xa_air_h2l_fresh_blk(tail(ir));
        let oblk = head(bro);
        let i64_p = (kind == "fix");
        let brt = if al_truthy(&(i64_p)) {
            xa_air_h2l_fresh_blk(tail(bro))
        } else {
            xa_air_h2l_ensure_type_trap_blk("type", src, tail(bro))
        };
        let tblk = head(brt);
        let st1 = if al_truthy(&(i64_p)) {
            {
                let __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(cvar, oblk, None, tblk, None, src), tail(brt));
                let __th_2 = xa_air_h2l_emit_trap_blk_val(tblk, "i64", chk_op, src, __th_1);
                xa_air_h2l_open_blk(oblk, None, None, __th_2)
            }
        } else {
            {
                let __th_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(cvar, oblk, None, tblk, None, src), tail(brt));
                let __th_2 = xa_air_h2l_finish_local_trap_blk("type", tblk, src, __th_1);
                xa_air_h2l_open_blk(oblk, None, None, __th_2)
            }
        };
        if al_truthy(&(is_var)) {
            st1
        } else {
            xa_air_h2l_emit_facts(dsts, "h.const", vec![x_op], facts, attrs, st1)
        }
    } else if (op == "h.null?") {
        let dst = (if pairp(dsts) { nth(0, head(dsts)) } else { None });
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![nth(0, args)], st0);
        xa_air_h2l_emit_dst(dst, "b1", "l.eq", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], attrs, tail(wr))
    } else if ((op == "h.eq") || (op == "h.ne")) {
        let dst = (if pairp(dsts) { nth(0, head(dsts)) } else { None });
        let lcmp = (if (op == "h.eq") { "l.eq" } else { "l.ne" });
        let ar = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![nth(0, args)], st0);
        let br = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![nth(1, args)], tail(ar));
        xa_air_h2l_emit_dst(dst, "b1", lcmp, vec![vec![sym("var"), head(ar)], vec![sym("var"), head(br)]], attrs, tail(br))
    } else if (op == "h.is") {
        let dst = (if pairp(dsts) { nth(0, head(dsts)) } else { None });
        let kind = xa_air_v_op_arg1(nth(0, args));
        let x_op = nth(1, args);
        tail(xa_air_h2l_emit_is(kind, x_op, dst, st0))
    } else if (op == "h.cons") {
        xa_air_h2l_emit_cons(nth(0, args), nth(1, args), (if pairp(dsts) { nth(0, head(dsts)) } else { None }), facts, attrs, st0)
    } else if (op == "h.equal") {
        let dst = (if pairp(dsts) { nth(0, head(dsts)) } else { None });
        let has_a0 = pairp(args);
        let has_a1 = (if al_truthy(&(has_a0)) { pairp(tail(args)) } else { None });
        let dkm = xa_air_h2l_st_dkmap(st0);
        let kb1 = if al_truthy(&(has_a1)) {
            xa_air_h2l_eqv_imm_bits(nth(1, args), valtbl, blocks)
        } else {
            None
        };
        let kb0 = if (kb1.is_none() && al_truthy(&(has_a0))) {
            xa_air_h2l_eqv_imm_bits(nth(0, args), valtbl, blocks)
        } else {
            None
        };
        let s1 = if al_truthy(&(has_a1)) {
            xa_air_h2l_short_str_const(nth(1, args), valtbl, blocks, dkm)
        } else {
            None
        };
        let s0 = if (s1.is_none() && al_truthy(&(has_a0))) {
            xa_air_h2l_short_str_const(nth(0, args), valtbl, blocks, dkm)
        } else {
            None
        };
        if ((!kb1.is_none()) && al_truthy(&(has_a0)) && al_eq(xa_air_v_op_tag(nth(0, args)), sym("var"))) {
            let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![nth(0, args)], st0);
            xa_air_h2l_emit_dst(dst, "b1", "l.eq", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), kb1]], attrs, tail(wr))
        } else if ((!kb0.is_none()) && al_truthy(&(has_a1)) && al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))) {
            let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![nth(1, args)], st0);
            xa_air_h2l_emit_dst(dst, "b1", "l.eq", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), kb0]], attrs, tail(wr))
        } else if ((!s1.is_none()) &&
            al_truthy(&(has_a0)) &&
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) &&
            al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(0, args), xa_air_h2l_st_kmap(st0), valtbl, blocks, "string")))) {
            xa_air_h2l_emit_equal_str(nth(0, args), s1, dst, st0)
        } else if ((!s0.is_none()) &&
            al_truthy(&(has_a1)) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
            al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(1, args), xa_air_h2l_st_kmap(st0), valtbl, blocks, "string")))) {
            xa_air_h2l_emit_equal_str(nth(1, args), s0, dst, st0)
        } else {
            let srr = xa_air_h2l_emit_fresh("val", "call.rt", cons(vec![sym("imm-sym"), "rt_b_equal"], args), st0);
            let swr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![vec![sym("var"), head(srr)]], tail(srr));
            xa_air_h2l_emit_dst(dst, "b1", "l.ne", vec![vec![sym("var"), head(swr)], vec![sym("imm-i"), 7]], attrs, tail(swr))
        }
    } else if ((op == "h.car") || (op == "h.cdr")) {
        xa_air_h2l_lower_car_cdr(op, dsts, orig_args, args, attrs, valtbl, blocks, st0)
    } else if ((op == "h.vec.new") && (xa_list_len(args) <= 12)) {
        xa_air_h2l_emit_vec_new(args, (if pairp(dsts) { nth(0, head(dsts)) } else { None }), facts, attrs, st0)
    } else {
        xa_air_h2l_inst_slow(ins, op, dsts, orig_args, args, facts, src, attrs, valtbl, blocks, st0)
    }
}

/// Check the kind attribute and the operand's aliases before looking up its defining AIR instruction.
pub fn xa_air_h2l_arg_fix_p(j: Val, ak: Val, orig_args: Val, args: Val, kmap: Val, valtbl: Val, blocks: Val) -> Val {
    if (ak == "fix") {
        true
    } else {
        al_or(
            xa_air_h2l_op_is_kind_p(nth(j, orig_args), kmap, "fix"),
            || {
                let a = nth(j, args);
                al_or(xa_air_h2l_op_is_kind_p(a, kmap, "fix"), || xa_air_h2l_op_known_fix_p(a, valtbl, blocks))
            }
        )
    }
}

/// Lower arithmetic, comparison, container-access, f64, and `call.rt` AIR-H ops requiring kind/constant analysis.
/// Dispatches non-arithmetic ops (`h.car`/`h.cdr`, `h.vec.*`, `h.str.*`, `h.map.get`, `h.f64.*`, `call.rt`) before
/// computing fixnum-pair metadata needed only by arithmetic and comparison ops.
pub fn xa_air_h2l_inst_slow(ins: Val, op: Val, dsts: Val, orig_args: Val, args: Val, facts: Val, src: Val, attrs: Val, valtbl: Val, blocks: Val, st0: Val) -> Val {
    let kmap = xa_air_h2l_st_kmap(st0);
    let dst = (if pairp(dsts) { nth(0, head(dsts)) } else { None });
    let d0ty = (if pairp(dsts) { xa_air_v_dst_type(head(dsts)) } else { None });
    let has_a0 = pairp(args);
    let has_a1 = (if al_truthy(&(has_a0)) { pairp(tail(args)) } else { None });
    let ak0 = (if attrs.is_none() { None } else { tail(xa_air_v_get_attr(attrs, "k0")) });
    let ak1 = (if attrs.is_none() { None } else { tail(xa_air_v_get_attr(attrs, "k1")) });
    let ak2 = (if attrs.is_none() { None } else { tail(xa_air_v_get_attr(attrs, "k2")) });
    if ((op == "h.vec.len") && (!(xa_air_h2l_vs_len_known(dst, st0)).is_none())) {
        xa_air_h2l_emit_const_len(xa_air_h2l_vs_len_known(dst, st0), dst, st0)
    } else if ((op == "h.vec.len") &&
        al_truthy(&(has_a0)) &&
        al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(0, args), kmap, valtbl, blocks, "vec")))) {
        let kvn = al_or(xa_air_h2l_known_vec_new_p(nth(0, args), valtbl), || xa_air_h2l_vs_plain_p(dst, st0));
        let kv = if al_truthy(&(kvn)) {
            kvn
        } else {
            if (ak0 == "vec") {
                true
            } else {
                al_or(
                    (if pairp(orig_args) { xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "vec") } else { None }),
                    || al_or(
                        (if al_truthy(&(has_a0)) { xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "vec") } else { None }),
                        || if al_truthy(&(has_a0)) {
                            (!(xa_air_h2l_vs_hdr_get(nth(0, args), st0)).is_none())
                        } else {
                            None
                        }
                    )
                )
            }
        };
        xa_air_h2l_emit_vec_len(nth(0, args), dst, kvn, kv, st0)
    } else if ((op == "h.vec.ref") &&
        al_truthy(&(has_a0)) &&
        al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(0, args), kmap, valtbl, blocks, "vec")))) {
        let is_i64 = (xa_air_v_op_type(nth(1, args), valtbl) == "i64");
        let b_const = if al_truthy(&(is_i64)) {
            None
        } else {
            xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks)
        };
        let kfix1 = if (!b_const.is_none()) {
            true
        } else {
            xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
        };
        let kvn = al_or(xa_air_h2l_known_vec_new_p(nth(0, args), valtbl), || xa_air_h2l_vs_plain_p(dst, st0));
        let kv = if al_truthy(&(kvn)) {
            kvn
        } else {
            if (ak0 == "vec") {
                true
            } else {
                al_or(
                    (if pairp(orig_args) { xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "vec") } else { None }),
                    || al_or(
                        (if al_truthy(&(has_a0)) { xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "vec") } else { None }),
                        || if al_truthy(&(has_a0)) {
                            (!(xa_air_h2l_vs_hdr_get(nth(0, args), st0)).is_none())
                        } else {
                            None
                        }
                    )
                )
            }
        };
        let ck0 = xa_air_h2l_const_nonneg_idx(nth(1, args), is_i64, b_const, 268435454);
        let ck = (if ck0.is_none() { xa_air_h2l_vs_negk(dst, st0) } else { ck0 });
        xa_air_h2l_emit_vec_ref(nth(0, args), nth(1, args), is_i64, kfix1, kvn, kv, ck, dst, st0)
    } else if ((op == "h.str.len") &&
        al_truthy(&(has_a0)) &&
        al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(0, args), kmap, valtbl, blocks, "string")))) {
        let ks = if (ak0 == "string") {
            true
        } else {
            al_or(
                if pairp(orig_args) {
                    xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "string")
                } else {
                    None
                },
                || if al_truthy(&(has_a0)) {
                    xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "string")
                } else {
                    None
                }
            )
        };
        xa_air_h2l_emit_str_len(nth(0, args), dst, ks, st0)
    } else if ((op == "h.str.byte") &&
        al_truthy(&(has_a0)) &&
        al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(0, args), kmap, valtbl, blocks, "string")))) {
        let ks = if (ak0 == "string") {
            true
        } else {
            al_or(
                if pairp(orig_args) {
                    xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "string")
                } else {
                    None
                },
                || if al_truthy(&(has_a0)) {
                    xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "string")
                } else {
                    None
                }
            )
        };
        let is_i64 = (xa_air_v_op_type(nth(1, args), valtbl) == "i64");
        let b_const = if al_truthy(&(is_i64)) {
            None
        } else {
            xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks)
        };
        let kfix1 = if (!b_const.is_none()) {
            true
        } else {
            xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
        };
        let ck = xa_air_h2l_const_nonneg_idx(nth(1, args), is_i64, b_const, 2147483600);
        xa_air_h2l_emit_str_byte(nth(0, args), nth(1, args), is_i64, ks, kfix1, ck, dst, st0)
    } else if ((op == "h.map.get") &&
        ((ak0 == "map") ||
            (pairp(orig_args) && al_truthy(&(xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "map")))) ||
            (al_truthy(&(has_a0)) && al_truthy(&(xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "map")))))) {
        let ksym = if (ak1 == "symbol") {
            true
        } else {
            al_or(
                if pairp(orig_args) {
                    if pairp(tail(orig_args)) {
                        al_or(
                            xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "symbol"),
                            || xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "sym")
                        )
                    } else {
                        None
                    }
                } else {
                    None
                },
                || if al_truthy(&(has_a1)) {
                    al_or(
                        xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "symbol"),
                        || xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "sym")
                    )
                } else {
                    None
                }
            )
        };
        let may_sym = if (!al_truthy(&(has_a1))) {
            true
        } else {
            xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, "symbol")
        };
        if (al_truthy(&(ksym)) || al_truthy(&(may_sym))) {
            xa_air_h2l_emit_map_get(nth(0, args), nth(1, args), ksym, dst, st0)
        } else {
            xa_air_h2l_emit_map_get_raw(nth(0, args), nth(1, args), dst, st0)
        }
    } else if ((op == "h.f64.box") &&
        (xa_list_len(args) == 1) &&
        (xa_air_v_op_type(nth(0, args), valtbl) == "f64") &&
        (d0ty.is_none() || (d0ty == "val"))) {
        let fv = if al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) {
            xa_air_v_op_arg1(nth(0, args))
        } else {
            None
        };
        if fv.is_none() {
            xa_air_h2l_emit_facts(dsts, "call.rt", cons(vec![sym("imm-sym"), "rt_f64_box"], args), facts, attrs, st0)
        } else {
            tail(xa_air_h2l_box_f64_to(fv, dst, facts, attrs, st0))
        }
    } else if ((op == "h.f64.unbox") &&
        (xa_list_len(args) == 1) &&
        (xa_air_v_op_type(nth(0, args), valtbl) == "val") &&
        (d0ty == "f64") &&
        al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(0, args), kmap, valtbl, blocks, "f64")))) {
        let kf = if (ak0 == "f64") {
            true
        } else {
            al_or(
                (if pairp(orig_args) { xa_air_h2l_op_is_kind_p(nth(0, orig_args), kmap, "f64") } else { None }),
                || (if al_truthy(&(has_a0)) { xa_air_h2l_op_is_kind_p(nth(0, args), kmap, "f64") } else { None })
            )
        };
        xa_air_h2l_emit_f64_unbox(nth(0, args), kf, dst, st0)
    } else if ((op == "call.rt") &&
        pairp(dsts) &&
        tail(dsts).is_none() &&
        (d0ty.is_none() || (d0ty == "val")) &&
        (xa_air_v_get_attr(attrs, "cap")).is_none() &&
        pairp(args) &&
        al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym"))) {
        let cname = (xa_air_v_op_arg1(nth(0, args))).to_string();
        let f64_name = string_eq_at(cname, 0, "rt_b_f64_");
        let blop = (if al_truthy(&(f64_name)) { xa_air_h2l_f64_bin_lop(cname) } else { None });
        let cpred = (if al_truthy(&(f64_name)) { xa_air_h2l_f64_cmp_pred(cname) } else { None });
        let tvk0 = xa_air_h2l_tvec_ref_kind(cname, args, orig_args, dsts, attrs, kmap, valtbl);
        let tvk = if (tvk0.is_none() &&
                (!dst.is_none()) &&
                (xa_list_len(args) == 3) &&
                ((cname == "rt_b_at") || (cname == "rt_b_f64_vec_ref")) &&
                al_truthy(&(xa_sb_has_p(dst, xa_air_h2l_st_elidebox(st0))))) {
            sym("f64")
        } else {
            tvk0
        };
        if ((cname == "rt_b_numberp") &&
            (xa_list_len(args) == 2) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val")) {
            if al_truthy(&(xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks))) {
                xa_air_h2l_emit_dst(dst, "val", "h.const", vec![vec![sym("imm-t")]], None, st0)
            } else {
                xa_air_h2l_emit_numberp(nth(1, args), dst, st0)
            }
        } else if ((!dst.is_none()) &&
            (!(xa_air_h2l_vs_len_known(dst, st0)).is_none()) &&
            (al_truthy(&(xa_air_h2l_vs_tlen_rt_p(cname))) || (cname == "rt_b_len")) &&
            (xa_list_len(args) == 2)) {
            xa_air_h2l_emit_const_len(xa_air_h2l_vs_len_known(dst, st0), dst, st0)
        } else if ((!xa_air_h2l_tvec_len_kind(cname).is_none()) &&
            (xa_list_len(args) == 2) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
            (!dst.is_none()) &&
            al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, xa_air_h2l_tvec_len_kind(cname))))) {
            let kd = xa_air_h2l_tvec_len_kind(cname);
            xa_air_h2l_emit_tvec_len(nth(1, args), xa_air_h2l_tlen_subtag(kd), xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, kd), cname, dst, st0)
        } else if ((!tvk.is_none()) &&
            (((!dst.is_none()) && al_truthy(&(xa_sb_has_p(dst, xa_air_h2l_st_elidebox(st0))))) ||
                al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, xa_air_h2l_tvec_kind_str(tvk)))))) {
            let a1 = nth(2, args);
            let c2 = xa_air_h2l_const_fixnum(a1, valtbl, blocks);
            let kf2 = if (ak2 == "fix") {
                true
            } else {
                if (!c2.is_none()) {
                    true
                } else {
                    al_or(
                        xa_air_h2l_op_is_kind_p(a1, kmap, "fix"),
                        || xa_air_h2l_op_known_fix_p(a1, valtbl, blocks)
                    )
                }
            };
            let ck1 = xa_air_h2l_const_nonneg_idx(a1, None, c2, 268435454);
            let ck = (if ck1.is_none() { xa_air_h2l_vs_negk(dst, st0) } else { ck1 });
            let known = if (cname == "rt_b_at") {
                (!tvk0.is_none())
            } else {
                xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, xa_air_h2l_tvec_kind_str(tvk))
            };
            let inb = (if (!ck.is_none()) { xa_air_h2l_vs_inb_p(dst, st0) } else { None });
            xa_air_h2l_emit_tvec_ref(tvk, cname, nth(1, args), a1, known, ck, kf2, inb, dst, facts, attrs, st0)
        } else if ((cname == "rt_b_len") &&
            (xa_list_len(args) == 2) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val")) {
            let a0 = nth(1, args);
            let oa0 = (if (pairp(orig_args) && pairp(tail(orig_args))) { nth(1, orig_args) } else { a0 });
            let ks = if (ak1 == "string") {
                true
            } else {
                al_or(
                    xa_air_h2l_op_is_kind_p(oa0, kmap, "string"),
                    || al_or(
                        xa_air_h2l_op_is_kind_p(oa0, kmap, "str"),
                        || al_or(xa_air_h2l_op_is_kind_p(a0, kmap, "string"), || xa_air_h2l_op_is_kind_p(a0, kmap, "str"))
                    )
                )
            };
            let kvn = al_or(xa_air_h2l_known_vec_new_p(a0, valtbl), || xa_air_h2l_vs_plain_p(dst, st0));
            let kv = if al_truthy(&(kvn)) {
                kvn
            } else {
                if (ak1 == "vec") {
                    true
                } else {
                    al_or(
                        xa_air_h2l_op_is_kind_p(oa0, kmap, "vec"),
                        || al_or(
                            xa_air_h2l_op_is_kind_p(a0, kmap, "vec"),
                            || (!(xa_air_h2l_vs_hdr_get(a0, st0)).is_none())
                        )
                    )
                }
            };
            let tl = xa_air_h2l_arg_tlen_kind(1, ak1, orig_args, args, kmap);
            if al_truthy(&(ks)) {
                xa_air_h2l_emit_str_len(a0, dst, true, st0)
            } else if al_truthy(&(kv)) {
                xa_air_h2l_emit_vec_len(a0, dst, kvn, true, st0)
            } else if ((!tl.is_none()) && (!dst.is_none())) {
                xa_air_h2l_emit_tvec_len(a0, xa_air_h2l_tlen_subtag(tl), true, cname, dst, st0)
            } else {
                xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs), st0)
            }
        } else if ((cname == "rt_b_nth") &&
            (xa_list_len(args) == 3) &&
            al_eq(xa_air_v_op_tag(nth(2, args)), sym("var")) &&
            (xa_air_v_op_type(nth(2, args), valtbl) == "val") &&
            al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(2, args), kmap, valtbl, blocks, "pair"))) &&
            al_truthy(&({
                let c = xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks);
                (pairp(c) && ((tail(c) >= 0) && (tail(c) <= 3)))
            }))) {
            xa_air_h2l_emit_nth(tail(xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks)), nth(2, args), dst, st0)
        } else if ((cname == "rt_b_at") &&
            (xa_list_len(args) == 3) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
            (xa_air_v_op_type(nth(2, args), valtbl) == "val")) {
            let a0 = nth(1, args);
            let a1 = nth(2, args);
            let oa0 = (if (pairp(orig_args) && pairp(tail(orig_args))) { nth(1, orig_args) } else { a0 });
            let ks = if (ak1 == "string") {
                true
            } else {
                al_or(
                    xa_air_h2l_op_is_kind_p(oa0, kmap, "string"),
                    || al_or(
                        xa_air_h2l_op_is_kind_p(oa0, kmap, "str"),
                        || al_or(xa_air_h2l_op_is_kind_p(a0, kmap, "string"), || xa_air_h2l_op_is_kind_p(a0, kmap, "str"))
                    )
                )
            };
            let kvn = al_or(xa_air_h2l_known_vec_new_p(a0, valtbl), || xa_air_h2l_vs_plain_p(dst, st0));
            let kv = if al_truthy(&(kvn)) {
                kvn
            } else {
                if (ak1 == "vec") {
                    true
                } else {
                    al_or(
                        xa_air_h2l_op_is_kind_p(oa0, kmap, "vec"),
                        || al_or(
                            xa_air_h2l_op_is_kind_p(a0, kmap, "vec"),
                            || (!(xa_air_h2l_vs_hdr_get(a0, st0)).is_none())
                        )
                    )
                }
            };
            let c2 = xa_air_h2l_const_fixnum(a1, valtbl, blocks);
            let kf2 = if (ak2 == "fix") {
                true
            } else {
                if (!c2.is_none()) {
                    true
                } else {
                    al_or(
                        xa_air_h2l_op_is_kind_p(a1, kmap, "fix"),
                        || xa_air_h2l_op_known_fix_p(a1, valtbl, blocks)
                    )
                }
            };
            let ck = xa_air_h2l_const_nonneg_idx(a1, None, c2, 268435454);
            if al_truthy(&(ks)) {
                xa_air_h2l_emit_str_byte(a0, a1, None, true, kf2, ck, dst, st0)
            } else if al_truthy(&(kv)) {
                xa_air_h2l_emit_vec_ref(a0, a1, None, kf2, kvn, true, ck, dst, st0)
            } else if (al_eq(xa_air_v_op_tag(a0), sym("var")) &&
                al_eq(xa_air_v_op_tag(a1), sym("var")) &&
                (!dst.is_none()) &&
                al_truthy(&(xa_air_h2l_op_may_be_kind_p(a0, kmap, valtbl, blocks, "vec")))) {
                xa_air_h2l_emit_at_fast(a0, a1, ck, kf2, dst, st0)
            } else {
                xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs), st0)
            }
        } else if ((!dst.is_none()) &&
            (!xa_air_h2l_packed_set_kind(cname).is_none()) &&
            (xa_list_len(args) == 4) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
            (xa_air_v_op_type(nth(2, args), valtbl) == "val") &&
            (xa_air_v_op_type(nth(3, args), valtbl) == "val")) {
            let ek = xa_air_h2l_packed_set_kind(cname);
            let kv = xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, xa_air_h2l_tvec_kind_str(ek));
            let ki = xa_air_h2l_arg_fix_p(2, ak2, orig_args, args, kmap, valtbl, blocks);
            let kx = if al_truthy(&(xa_air_h2l_tvec_float_p(ek))) {
                xa_air_h2l_arg_kind_p(3, None, orig_args, args, kmap, "f64")
            } else {
                xa_air_h2l_arg_fix_p(3, None, orig_args, args, kmap, valtbl, blocks)
            };
            xa_air_h2l_emit_packed_set(ek, args, kv, ki, kx, dst, st0)
        } else if ((cname == "rt_fbip_strbuf_push_byte") &&
            (!dst.is_none()) &&
            (xa_list_len(args) == 3) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
            (xa_air_v_op_type(nth(2, args), valtbl) == "val")) {
            let b_op = nth(2, args);
            let kf = if (ak2 == "fix") {
                true
            } else {
                al_or(
                    xa_air_h2l_op_is_kind_p(b_op, kmap, "fix"),
                    || xa_air_h2l_op_known_fix_p(b_op, valtbl, blocks)
                )
            };
            xa_air_h2l_emit_strbuf_push_byte(args, kf, dst, st0)
        } else if ((cname == "rt_b_bytes_u32_at") &&
            (xa_list_len(args) == 3) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
            (xa_air_v_op_type(nth(2, args), valtbl) == "val") &&
            al_truthy(&(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "string")))) {
            let idx = nth(2, args);
            let c = xa_air_h2l_const_fixnum(idx, valtbl, blocks);
            let ck = xa_air_h2l_const_nonneg_idx(idx, None, c, 268435450);
            let kf = (if (ak2 == "fix") { true } else { xa_air_h2l_op_known_fix_p(idx, valtbl, blocks) });
            xa_air_h2l_emit_str_word(nth(1, args), idx, None, true, kf, ck, "i32", cname, dst, st0)
        } else if ((cname == "rt_b_bytes_skip_ws") &&
            (xa_list_len(args) == 3) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(2, args)), sym("var")) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
            (xa_air_v_op_type(nth(2, args), valtbl) == "val") &&
            al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, "string")))) {
            let a0 = nth(1, args);
            let a1 = nth(2, args);
            let oa0 = (if (pairp(orig_args) && pairp(tail(orig_args))) { nth(1, orig_args) } else { a0 });
            let oa1 = if (pairp(orig_args) && pairp(tail(orig_args)) && pairp(tail(tail(orig_args)))) {
                nth(2, orig_args)
            } else {
                a1
            };
            let ks = if (ak1 == "string") {
                true
            } else {
                al_or(
                    xa_air_h2l_op_is_kind_p(oa0, kmap, "string"),
                    || al_or(
                        xa_air_h2l_op_is_kind_p(oa0, kmap, "str"),
                        || al_or(xa_air_h2l_op_is_kind_p(a0, kmap, "string"), || xa_air_h2l_op_is_kind_p(a0, kmap, "str"))
                    )
                )
            };
            let kf = if (ak2 == "fix") {
                true
            } else {
                al_or(
                    xa_air_h2l_op_is_kind_p(oa1, kmap, "fix"),
                    || al_or(
                        xa_air_h2l_op_is_kind_p(a1, kmap, "fix"),
                        || xa_air_h2l_op_known_fix_p(a1, valtbl, blocks)
                    )
                )
            };
            xa_air_h2l_emit_skip_ws(a0, a1, ks, kf, dst, st0)
        } else if ((cname == "rt_b_f64") &&
            (xa_list_len(args) == 2) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val")) {
            let b_const = xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks);
            let kfix1 = if (!b_const.is_none()) {
                true
            } else {
                xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
            };
            if al_truthy(&(kfix1)) {
                xa_air_h2l_emit_f64_from_fix(nth(1, args), b_const, dst, facts, attrs, st0)
            } else if ((!dst.is_none()) && al_truthy(&(xa_sb_has_p(dst, xa_air_h2l_st_elidebox(st0))))) {
                xa_air_h2l_emit_f64_dyn_unboxed(nth(1, args), dst, st0)
            } else {
                xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs), st0)
            }
        } else if ((cname == "rt_b_f64_to_str") &&
            (xa_list_len(args) == 2) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val")) {
            let b_const = xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks);
            let kfix1 = if (!b_const.is_none()) {
                true
            } else {
                xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
            };
            xa_air_h2l_emit_f64_to_str(ins, args, orig_args, dsts, facts, attrs, kmap, kfix1, b_const, src, st0)
        } else if ((!blop.is_none()) &&
            (xa_list_len(args) == 3) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
            (xa_air_v_op_type(nth(2, args), valtbl) == "val") &&
            al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, "f64"))) &&
            al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(2, args), kmap, valtbl, blocks, "f64")))) {
            let ka = al_or(
                xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "f64"),
                || xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "f64")
            );
            let kb = al_or(
                xa_air_h2l_op_is_kind_p(nth(2, orig_args), kmap, "f64"),
                || xa_air_h2l_op_is_kind_p(nth(2, args), kmap, "f64")
            );
            xa_air_h2l_emit_f64_bin(blop, cname, nth(1, args), nth(2, args), ka, kb, dst, facts, attrs, st0)
        } else if ((cname == "rt_b_f64_sqrt") &&
            (xa_list_len(args) == 2) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
            al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, "f64")))) {
            let ka = al_or(
                xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "f64"),
                || xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "f64")
            );
            xa_air_h2l_emit_f64_sqrt(nth(1, args), ka, dst, facts, attrs, st0)
        } else if ((!cpred.is_none()) &&
            (xa_list_len(args) == 3) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
            (xa_air_v_op_type(nth(2, args), valtbl) == "val") &&
            al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(1, args), kmap, valtbl, blocks, "f64"))) &&
            al_truthy(&(xa_air_h2l_op_may_be_kind_p(nth(2, args), kmap, valtbl, blocks, "f64")))) {
            let ka = al_or(
                xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "f64"),
                || xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "f64")
            );
            let kb = al_or(
                xa_air_h2l_op_is_kind_p(nth(2, orig_args), kmap, "f64"),
                || xa_air_h2l_op_is_kind_p(nth(2, args), kmap, "f64")
            );
            xa_air_h2l_emit_f64_cmp(cpred, cname, nth(1, args), nth(2, args), ka, kb, dst, st0)
        } else {
            xa_air_h2l_emit_inst(xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs), st0)
        }
    } else {
        let fx_p = string_eq_at(op, 0, "h.fx.");
        let gai = (if al_truthy(&(fx_p)) { None } else { xa_air_h2l_gen_arith_info_attrs(op, attrs) });
        let gci = (if al_truthy(&(fx_p)) { None } else { xa_air_h2l_gen_cmp_info(op) });
        if ((al_truthy(&(fx_p)) &&
                ((!xa_air_h2l_fx_bin_l_op(op).is_none()) ||
                    (!xa_air_h2l_fx_cmp_l_op(op).is_none()) ||
                    (op == "h.fx.mul") ||
                    (op == "h.fx.shl") ||
                    (op == "h.fx.shr") ||
                    (op == "h.fx.div") ||
                    (op == "h.fx.mod"))) ||
            (!gai.is_none()) ||
            (!gci.is_none()) ||
            (op == "h.div") ||
            (op == "h.mod")) {
            let a_const = if al_truthy(&(has_a0)) {
                xa_air_h2l_const_fixnum(nth(0, args), valtbl, blocks)
            } else {
                None
            };
            let b_const = if al_truthy(&(has_a1)) {
                xa_air_h2l_const_fixnum(nth(1, args), valtbl, blocks)
            } else {
                None
            };
            let kfix0 = if (!a_const.is_none()) {
                true
            } else {
                xa_air_h2l_arg_fix_p(0, ak0, orig_args, args, kmap, valtbl, blocks)
            };
            let kfix1 = if (!b_const.is_none()) {
                true
            } else {
                xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
            };
            let dvp = if ((op == "h.fx.eq") && (!dst.is_none())) {
                xa_air_h2l_fx_eq0_mod(orig_args, args, a_const, b_const, valtbl, blocks, xa_air_h2l_st_subst(st0))
            } else {
                None
            };
            if (!dvp.is_none()) {
                xa_air_h2l_emit_fx_divisible(head(dvp), tail(dvp), dst, st0)
            } else if (!gai.is_none()) {
                xa_air_h2l_emit_gen_arith(gai, nth(0, args), nth(1, args), dst, kfix0, kfix1, a_const, b_const, st0)
            } else if (!gci.is_none()) {
                xa_air_h2l_emit_gen_cmp(gci, nth(0, args), nth(1, args), dst, kfix0, kfix1, a_const, b_const, st0)
            } else if ((op == "h.div") || (op == "h.mod")) {
                xa_air_h2l_emit_gen_divmod((op == "h.div"), nth(0, args), nth(1, args), dst, kfix0, kfix1, a_const, b_const, st0)
            } else {
                xa_air_h2l_emit_fx(op, nth(0, args), nth(1, args), dst, attrs, kfix0, kfix1, a_const, b_const, st0)
            }
        } else {
            let rtn = xa_air_h2l_rt_op_name(op, args);
            if rtn.is_none() {
                xa_air_h2l_emit_inst(if al_eq(args, orig_args) {
                    ins
                } else {
                    xa_air_mk_inst(dsts, xa_air_inst_op(ins), args, facts, src, attrs)
                }, st0)
            } else {
                let br = xa_air_h2l_box_i64_idx_op(op, args, valtbl, st0);
                let rargs = head(br);
                let st1 = tail(br);
                let rattrs = xa_air_h2l_reuse_attrs(op, attrs);
                xa_air_h2l_emit_facts(dsts, "call.rt", cons(vec![sym("imm-sym"), rtn], rargs), facts, rattrs, st1)
            }
        }
    }
}

/// Classify an instruction as an inline unboxed-f64 consumer (`'unbox`, `'sqrt`, `'f64-to-str`, or
/// `'bin`) that can read `f64-unbox-map` directly.
pub fn xa_air_h2l_is_f64_consumer_op_p(op: Val, args: Val, dsts: Val, attrs: Val, valtbl: Val) -> Val {
    if ((op == "h.f64.unbox") &&
        (xa_list_len(args) == 1) &&
        pairp(dsts) &&
        tail(dsts).is_none() &&
        (xa_air_v_op_type(nth(0, args), valtbl) == "val") &&
        (xa_air_v_dst_type(head(dsts)) == "f64")) {
        sym("unbox")
    } else if ((op == "call.rt") &&
        pairp(dsts) &&
        tail(dsts).is_none() &&
        al_truthy(&({
            let d0ty = xa_air_v_dst_type(head(dsts));
            (d0ty.is_none() || (d0ty == "val"))
        })) &&
        (xa_air_v_get_attr(attrs, "cap")).is_none() &&
        pairp(args) &&
        al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym"))) {
        let cname = (xa_air_v_op_arg1(nth(0, args))).to_string();
        if ((cname == "rt_b_f64_sqrt") &&
            (xa_list_len(args) == 2) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val")) {
            sym("sqrt")
        } else if ((cname == "rt_b_f64_to_str") &&
            (xa_list_len(args) == 2) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val")) {
            sym("f64-to-str")
        } else if (((cname == "rt_fbip_f64_vec_set") || (cname == "rt_fbip_f32_vec_set")) &&
            (xa_list_len(args) == 4) &&
            (!(nth(0, head(dsts))).is_none()) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
            (xa_air_v_op_type(nth(2, args), valtbl) == "val") &&
            (xa_air_v_op_type(nth(3, args), valtbl) == "val")) {
            sym("f64-set")
        } else if (((!xa_air_h2l_f64_bin_lop(cname).is_none()) || (!xa_air_h2l_f64_cmp_pred(cname).is_none())) &&
            (xa_list_len(args) == 3) &&
            (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
            (xa_air_v_op_type(nth(2, args), valtbl) == "val")) {
            sym("bin")
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether an instruction produces a boxed `f64` (`h.f64.box`, known-f64 `f64` math/sqrt, `rt_b_f64`, or a
/// typed `f64-vec` element read) eligible for box elision.
pub fn xa_air_h2l_is_f64_box_cand_p(op: Val, args: Val, orig_args: Val, dsts: Val, attrs: Val, valtbl: Val, blocks: Val, kmap: Val) -> Val {
    if (!(pairp(dsts) && tail(dsts).is_none())) {
        None
    } else {
        let d0ty = xa_air_v_dst_type(head(dsts));
        if ((op == "h.f64.box") &&
            (xa_list_len(args) == 1) &&
            (xa_air_v_op_type(nth(0, args), valtbl) == "f64") &&
            (d0ty.is_none() || (d0ty == "val")) &&
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("var"))) {
            true
        } else if ((op == "call.rt") &&
            (d0ty.is_none() || (d0ty == "val")) &&
            (xa_air_v_get_attr(attrs, "cap")).is_none() &&
            pairp(args) &&
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym"))) {
            let cname = (xa_air_v_op_arg1(nth(0, args))).to_string();
            if ((!xa_air_h2l_f64_bin_lop(cname).is_none()) &&
                (xa_list_len(args) == 3) &&
                (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
                (xa_air_v_op_type(nth(2, args), valtbl) == "val")) {
                if al_truthy(&(al_or(
                        xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "f64"),
                        || xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "f64")
                    ))) {
                    al_or(
                        xa_air_h2l_op_is_kind_p(nth(2, orig_args), kmap, "f64"),
                        || xa_air_h2l_op_is_kind_p(nth(2, args), kmap, "f64")
                    )
                } else {
                    None
                }
            } else if ((cname == "rt_b_f64_sqrt") &&
                (xa_list_len(args) == 2) &&
                (xa_air_v_op_type(nth(1, args), valtbl) == "val")) {
                al_or(
                    xa_air_h2l_op_is_kind_p(nth(1, orig_args), kmap, "f64"),
                    || xa_air_h2l_op_is_kind_p(nth(1, args), kmap, "f64")
                )
            } else if ((cname == "rt_b_f64") &&
                (xa_list_len(args) == 2) &&
                (xa_air_v_op_type(nth(1, args), valtbl) == "val")) {
                true
            } else if al_truthy(&(xa_air_h2l_tvec_float_p(xa_air_h2l_tvec_ref_kind(cname, args, orig_args, dsts, attrs, kmap, valtbl)))) {
                true
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Boxes of raw f64 parameters may unbox from their dominating parameter in every block.
// local
fn xa_air_h2l_pbox_add(op: Val, dst: Val, args: Val, valtbl: Val, pbox: Val) -> Val {
    if ((op == "h.f64.box") &&
        pairp(args) &&
        tail(args).is_none() &&
        al_eq(xa_air_v_op_tag(head(args)), sym("var"))) {
        let name = xa_air_v_op_arg1(head(args));
        let ve = xa_air_v_val_entry(name, valtbl);
        if ((!ve.is_none()) &&
            ((nth(1, ve)).to_string() == "f64") &&
            ((nth(5, ve)).to_string() == "param")) {
            map_put(pbox, dst, name)
        } else {
            pbox
        }
    } else {
        pbox
    }
}

/// Confirm post-propagation box-elision candidates and collect raw parameter boxes from the same shortlist.
// local
fn xa_air_h2l_f64_sites(sites: Val, valtbl: Val, blocks: Val, subst: Val, kmap: Val, def_blk: Val, cands: Val, pbox: Val) -> Val {
    if sites.is_none() {
        vec![def_blk, cands, pbox]
    } else {
        let site = head(sites);
        let ins = tail(site);
        let dsts = xa_air_inst_dsts(ins);
        let dst = head(head(dsts));
        let op = xa_air_inst_op(ins).to_string();
        let orig_args = xa_air_inst_args(ins);
        let args = xa_air_h2l_subst_ops(orig_args, subst);
        let cand = xa_air_h2l_is_f64_box_cand_p(op, args, orig_args, dsts, xa_air_inst_attrs(ins), valtbl, blocks, kmap);
        xa_air_h2l_f64_sites(tail(sites), valtbl, blocks, subst, kmap, (if al_truthy(&(cand)) { map_put(def_blk, dst, head(site)) } else { def_blk }), (if al_truthy(&(cand)) { cons(dst, cands) } else { cands }), xa_air_h2l_pbox_add(op, dst, orig_args, valtbl, pbox))
    }
}

/// Mark every SSA variable (and its substitution root) referenced in arbitrary operands or terminators as
/// requiring a boxed representation.
pub fn xa_air_h2l_mark_vars_stk(stk: Val, subst: Val, must_box: Val) -> Val {
    if stk.is_none() {
        must_box
    } else {
        let opnd = head(stk);
        let rem = tail(stk);
        if (!pairp(opnd)) {
            xa_air_h2l_mark_vars_stk(rem, subst, must_box)
        } else {
            let tag = head(opnd);
            if al_eq(tag, sym("var")) {
                let vn = nth(1, opnd);
                let rv = xa_air_h2l_resolve_var(vn, subst, 0);
                let mb1 = xa_sb_put(vn, true, must_box);
                xa_air_h2l_mark_vars_stk(rem, subst, (if (rv == vn) { mb1 } else { xa_sb_put(rv, true, mb1) }))
            } else if al_eq(tag, sym("blk-ref")) {
                xa_air_h2l_mark_vars_stk(xa_append_fast(nth(2, opnd), rem), subst, must_box)
            } else if al_eq(tag, sym("sw-arm")) {
                xa_air_h2l_mark_vars_stk(cons(nth(2, opnd), rem), subst, must_box)
            } else {
                xa_air_h2l_mark_vars_stk(rem, subst, must_box)
            }
        }
    }
}

/// Mark an f64 consumer operand as `must-box` if it crosses a basic-block boundary, differs from its
/// substitution alias, or pairs with a non-f64 sibling.
pub fn xa_air_h2l_mark_f64_arg(opnd: Val, orig_opnd: Val, b: Val, other_op: Val, other_orig_op: Val, is_bin: Val, def_blk: Val, kmap: Val, pbox: Val, must_box: Val) -> Val {
    let mb0 = if (al_eq(xa_air_v_op_tag(orig_opnd), sym("var")) &&
            ((!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) ||
                (!(xa_air_v_op_arg1(orig_opnd) == xa_air_v_op_arg1(opnd))))) {
        xa_sb_put(xa_air_v_op_arg1(orig_opnd), true, must_box)
    } else {
        must_box
    };
    if (!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) {
        mb0
    } else {
        let vn = xa_air_v_op_arg1(opnd);
        let db = xa_sb_get_val(vn, def_blk);
        if ((db.is_none() || (!(db == b))) && (!(al_truthy(&(xa_sb_has_p(vn, pbox)))))) {
            xa_sb_put(vn, true, mb0)
        } else if (al_truthy(&(is_bin)) &&
            (!(al_truthy(&(xa_air_h2l_op_is_kind_p(other_orig_op, kmap, "f64"))) ||
                al_truthy(&(xa_air_h2l_op_is_kind_p(other_op, kmap, "f64")))))) {
            xa_sb_put(vn, true, mb0)
        } else {
            mb0
        }
    }
}

/// Scan a block's instructions to mark every SSA value that escapes an intra-block unboxed f64 consumer
/// as `must-box`.
pub fn xa_air_h2l_scan_f64_uses_insts(insts: Val, i: Val, n: Val, b: Val, valtbl: Val, subst: Val, def_blk: Val, kmap: Val, pbox: Val, must_box: Val) -> Val {
    if (i >= n) {
        must_box
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let dsts = xa_air_inst_dsts(ins);
        let orig_args = xa_air_inst_args(ins);
        let args = xa_air_h2l_subst_ops(orig_args, subst);
        let ckind = xa_air_h2l_is_f64_consumer_op_p(op, args, dsts, xa_air_inst_attrs(ins), valtbl);
        let nmb = (if al_eq(ckind, sym("unbox")) { xa_air_h2l_mark_f64_arg(nth(0, args), nth(0, orig_args), b, None, None, None, def_blk, kmap, pbox, must_box) } else { (if al_eq(ckind, sym("sqrt")) { xa_air_h2l_mark_f64_arg(nth(1, args), nth(1, orig_args), b, None, None, None, def_blk, kmap, pbox, must_box) } else { (if al_eq(ckind, sym("f64-to-str")) { xa_air_h2l_mark_f64_arg(nth(1, args), nth(1, orig_args), b, None, None, None, def_blk, kmap, pbox, must_box) } else { (if al_eq(ckind, sym("f64-set")) { {
            let mb1 = xa_air_h2l_mark_vars_stk(vec![nth(1, orig_args), nth(2, orig_args)], subst, must_box);
            xa_air_h2l_mark_f64_arg(nth(3, args), nth(3, orig_args), b, None, None, None, def_blk, kmap, pbox, mb1)
        } } else { (if al_eq(ckind, sym("bin")) { {
            let mb1 = xa_air_h2l_mark_f64_arg(nth(1, args), nth(1, orig_args), b, nth(2, args), nth(2, orig_args), true, def_blk, kmap, pbox, must_box);
            xa_air_h2l_mark_f64_arg(nth(2, args), nth(2, orig_args), b, nth(1, args), nth(1, orig_args), true, def_blk, kmap, pbox, mb1)
        } } else { xa_air_h2l_mark_vars_stk(orig_args, subst, must_box) }) }) }) }) });
        xa_air_h2l_scan_f64_uses_insts(insts, al_wrap((i + 1)), n, b, valtbl, subst, def_blk, kmap, pbox, nmb)
    }
}

/// Mark the edge arguments of one `blk-ref` as `must-box`, except an argument defined in this block `b` that flows into
/// an unboxed f64 parameter (`conv`): its raw value is still in the block's `f64-unbox-map` at the terminator.
pub fn xa_air_h2l_fp_mark_edge_args(args: Val, qs: Val, b: Val, subst: Val, def_blk: Val, conv: Val, must_box: Val) -> Val {
    if args.is_none() {
        must_box
    } else {
        let a = head(args);
        let q = (if pairp(qs) { head(qs) } else { None });
        let rv = if al_eq(xa_air_v_op_tag(a), sym("var")) {
            xa_air_h2l_resolve_var(xa_air_v_op_arg1(a), subst, 0)
        } else {
            None
        };
        let keep = if (!rv.is_none()) {
            if pairp(q) {
                if al_truthy(&(xa_sb_has_p(nth(0, q), conv))) {
                    (xa_sb_get_val(rv, def_blk) == b)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xa_air_h2l_fp_mark_edge_args(tail(args), (if pairp(qs) { tail(qs) } else { None }), b, subst, def_blk, conv, (if al_truthy(&(keep)) { must_box } else { xa_air_h2l_mark_vars_stk(vec![a], subst, must_box) }))
    }
}

/// Mark terminator operands as `must-box` (see `xa-air-h2l-fp-mark-edge-args` for edges into unboxed f64 params).
pub fn xa_air_h2l_fp_mark_term(ops: Val, b: Val, subst: Val, def_blk: Val, conv: Val, bpm: Val, must_box: Val) -> Val {
    if ops.is_none() {
        must_box
    } else {
        let o = head(ops);
        if (pairp(o) && al_eq(head(o), sym("blk-ref"))) {
            xa_air_h2l_fp_mark_term(tail(ops), b, subst, def_blk, conv, bpm, xa_air_h2l_fp_mark_edge_args(nth(2, o), xa_sb_get_val(nth(1, o), bpm), b, subst, def_blk, conv, must_box))
        } else if (pairp(o) && al_eq(head(o), sym("sw-arm"))) {
            xa_air_h2l_fp_mark_term(cons(nth(2, o), tail(ops)), b, subst, def_blk, conv, bpm, must_box)
        } else {
            xa_air_h2l_fp_mark_term(tail(ops), b, subst, def_blk, conv, bpm, xa_air_h2l_mark_vars_stk(vec![o], subst, must_box))
        }
    }
}

/// Scan all instructions and terminators of a function to compute the complete `must-box` set for f64
/// box-elision analysis.
pub fn xa_air_h2l_scan_f64_uses_blks(blocks: Val, b: Val, nb: Val, valtbl: Val, subst: Val, def_blk: Val, kmap: Val, conv: Val, bpm: Val, pbox: Val, must_box: Val) -> Val {
    if (b >= nb) {
        must_box
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let mb1 = xa_air_h2l_scan_f64_uses_insts(insts, 0, insts.len(), b, valtbl, subst, def_blk, kmap, pbox, must_box);
        let term = xa_air_blk_term(blk);
        let mb2 = (if term.is_none() { mb1 } else { (if (conv.len() == 0) { xa_air_h2l_mark_vars_stk(xa_air_term_args(term), subst, mb1) } else { xa_air_h2l_fp_mark_term(xa_air_term_args(term), b, subst, def_blk, conv, bpm, mb1) }) });
        xa_air_h2l_scan_f64_uses_blks(blocks, al_wrap((b + 1)), nb, valtbl, subst, def_blk, kmap, conv, bpm, pbox, mb2)
    }
}

/// Subtract `must-box` variables from box-elision candidates to form the final `elide-box-set`.
pub fn xa_air_h2l_build_elide_set(cands: XaAirLStrList, must_box: XaAirLStrSet, acc: XaAirLStrSet) -> XaAirLStrSet {
    if cands.is_none() {
        acc
    } else {
        let v = head(cands);
        xa_air_h2l_build_elide_set(tail(cands), must_box, (if must_box.contains_key(v) { acc } else { map_put(acc, v, true) }))
    }
}

/// For converted loop edges, preserve the same-block test even when substitution roots are not box candidates.
// local
fn xa_air_h2l_single_def_blocks(blocks: Val, b: Val, nb: Val, insts: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i < n) {
        let ds = xa_air_inst_dsts(al_vec_ref(insts, i));
        xa_air_h2l_single_def_blocks(blocks, b, nb, insts, al_wrap((i + 1)), n, if (pairp(ds) && tail(ds).is_none()) {
            map_put(acc, head(head(ds)), al_wrap((b - 1)))
        } else {
            acc
        })
    } else if (b >= nb) {
        acc
    } else {
        let v = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_h2l_single_def_blocks(blocks, al_wrap((b + 1)), nb, v, 0, v.len(), acc)
    }
}

/// Compute the subset of box candidates whose uses can consume their unboxed representations.
// local
fn xa_air_h2l_f64_elide_set(blocks: Val, nb: Val, valtbl: Val, subst: Val, kmap: Val, conv: Val, bpm: Val, info: Val) -> Val {
    let cands = nth(1, info);
    if cands.is_none() {
        HashMap::new()
    } else {
        let defs = if (conv.len() == 0) {
            head(info)
        } else {
            xa_air_h2l_single_def_blocks(blocks, 0, nb, None, 0, 0, HashMap::new())
        };
        let mb = xa_air_h2l_scan_f64_uses_blks(blocks, 0, nb, valtbl, subst, defs, kmap, conv, bpm, nth(2, info), HashMap::new());
        xa_air_h2l_build_elide_set(cands, mb, HashMap::new())
    }
}

/// Drop candidates used by an instruction or terminator of another block.
pub fn xa_air_h2l_localf_prune(blocks: Val, b: Val, nb: Val, cands: Val) -> Val {
    if (b >= nb) {
        cands
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let c1 = xa_air_h2l_localf_prune_insts(xa_air_blk_insts(blk), 0, b, cands);
        xa_air_h2l_localf_prune(blocks, al_wrap((b + 1)), nb, (if term.is_none() { c1 } else { xa_air_h2l_localf_prune_ops(xa_air_term_args(term), b, c1) }))
    }
}

/// Prune over one block's instruction operands.
pub fn xa_air_h2l_localf_prune_insts(insts: Val, i: Val, b: Val, cands: Val) -> Val {
    if (i >= insts.len()) {
        cands
    } else {
        xa_air_h2l_localf_prune_insts(insts, al_wrap((i + 1)), b, xa_air_h2l_localf_prune_ops(xa_air_inst_args(al_vec_ref(insts, i)), b, cands))
    }
}

/// Prune over an operand list (nested `blk-ref`/`sw-arm` arguments included).
pub fn xa_air_h2l_localf_prune_ops(ops: Val, b: Val, cands: Val) -> Val {
    if ops.is_none() {
        cands
    } else {
        let o = head(ops);
        if (!pairp(o)) {
            xa_air_h2l_localf_prune_ops(tail(ops), b, cands)
        } else if al_eq(head(o), sym("var")) {
            let db = xa_sb_get_val(nth(1, o), cands);
            xa_air_h2l_localf_prune_ops(tail(ops), b, (if (db.is_none() || (db == b)) { cands } else { map_del(cands, nth(1, o)) }))
        } else if al_eq(head(o), sym("blk-ref")) {
            xa_air_h2l_localf_prune_ops(xa_append_fast(nth(2, o), tail(ops)), b, cands)
        } else if al_eq(head(o), sym("sw-arm")) {
            xa_air_h2l_localf_prune_ops(cons(nth(2, o), tail(ops)), b, cands)
        } else {
            xa_air_h2l_localf_prune_ops(tail(ops), b, cands)
        }
    }
}

/// Union of two `name -> raw` maps (entries of `b` win).
pub fn xa_air_h2l_merge_maps(ks: Val, b: Val, a: Val) -> Val {
    if ks.is_none() {
        a
    } else {
        xa_air_h2l_merge_maps(tail(ks), b, xa_sb_put(head(ks), xa_sb_get_val(head(ks), b), a))
    }
}

/// Map block names to their AIR-H parameter lists (edge positions -> target parameters).
pub fn xa_air_h2l_fp_bparams(blocks: Val, b: Val, nb: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let blk = al_vec_ref(blocks, b);
        xa_air_h2l_fp_bparams(blocks, al_wrap((b + 1)), nb, xa_sb_put(xa_air_blk_name(blk), xa_air_blk_params(blk), acc))
    }
}

/// True when an operand list holds only SSA variables.
pub fn xa_air_h2l_fp_all_vars_p(ops: Val) -> Val {
    if ops.is_none() {
        true
    } else if al_eq(xa_air_v_op_tag(head(ops)), sym("var")) {
        xa_air_h2l_fp_all_vars_p(tail(ops))
    } else {
        None
    }
}

/// Unbox only arguments of unconditional jumps; a load on a conditional edge could execute on its untaken path.
// local
fn xa_air_h2l_fp_edges_ok_p(edges: Val, nps: Val, blocks: Val) -> Val {
    if edges.is_none() {
        true
    } else {
        let edge = head(edges);
        let args = tail(edge);
        let term = xa_air_blk_term(al_vec_ref(blocks, head(edge)));
        if (xa_air_term_op(term).to_string() == "jump") {
            if (xa_list_len(args) == nps) {
                if al_truthy(&(xa_air_h2l_fp_all_vars_p(args))) {
                    xa_air_h2l_fp_edges_ok_p(tail(edges), nps, blocks)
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
}

/// Add a block's `val` parameters whose kind is `f64` to the candidate set.
pub fn xa_air_h2l_fp_cand_params(ps: Val, kmap: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else {
        let p = head(ps);
        xa_air_h2l_fp_cand_params(tail(ps), kmap, if (((nth(1, p)).to_string() == "val") && (xa_sb_get_val(nth(0, p), kmap) == "f64")) {
            xa_sb_put(nth(0, p), true, acc)
        } else {
            acc
        })
    }
}

/// Candidate parameters of non-entry, non-handler `loop-header` blocks that no instruction operand names, that only
/// unconditional `jump`s enter, and whose incoming edges all pass one variable per parameter.
// local
fn xa_air_h2l_fp_cands(blocks: Val, b: Val, nb: Val, emap: Val, irefs: Val, kmap: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let blk = al_vec_ref(blocks, b);
        let bname = xa_air_blk_name(blk);
        let ps = xa_air_blk_params(blk);
        let attrs = xa_air_blk_attrs(blk);
        let edges = xa_sb_get_val(bname, emap);
        let ok = if pairp(ps) {
            if pairp(edges) {
                if al_truthy(&(xa_air_v_has_attr_p(attrs, "loop-header"))) {
                    if (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "handler"))))) {
                        if (xa_sb_get_val(bname, irefs)).is_none() {
                            xa_air_h2l_fp_edges_ok_p(edges, xa_list_len(ps), blocks)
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
        } else {
            None
        };
        xa_air_h2l_fp_cands(blocks, al_wrap((b + 1)), nb, emap, irefs, kmap, (if al_truthy(&(ok)) { xa_air_h2l_fp_cand_params(ps, kmap, acc) } else { acc }))
    }
}

/// Mark every candidate variable occurring anywhere in an operand stack (nested `blk-ref`/`sw-arm` included) as bad.
pub fn xa_air_h2l_fp_bad_ops(stk: Val, cands: Val, bad: Val) -> Val {
    if stk.is_none() {
        bad
    } else {
        let o = head(stk);
        let rem = tail(stk);
        if (!pairp(o)) {
            xa_air_h2l_fp_bad_ops(rem, cands, bad)
        } else if al_eq(head(o), sym("var")) {
            xa_air_h2l_fp_bad_ops(rem, cands, if al_truthy(&(xa_sb_has_p(nth(1, o), cands))) {
                xa_sb_put(nth(1, o), true, bad)
            } else {
                bad
            })
        } else if al_eq(head(o), sym("blk-ref")) {
            xa_air_h2l_fp_bad_ops(xa_append_fast(nth(2, o), rem), cands, bad)
        } else if al_eq(head(o), sym("sw-arm")) {
            xa_air_h2l_fp_bad_ops(cons(nth(2, o), rem), cands, bad)
        } else {
            xa_air_h2l_fp_bad_ops(rem, cands, bad)
        }
    }
}

/// A candidate operand of a binary f64 op stays raw only when the other operand is known f64 (else the op's cold
/// runtime fallback would need the box).
pub fn xa_air_h2l_fp_bin_opnd(opnd: Val, other: Val, other_orig: Val, cands: Val, kmap: Val, bad: Val) -> Val {
    if (al_eq(xa_air_v_op_tag(opnd), sym("var")) &&
        al_truthy(&(xa_sb_has_p(xa_air_v_op_arg1(opnd), cands))) &&
        (!(al_truthy(&(xa_air_h2l_op_is_kind_p(other, kmap, "f64"))) ||
            al_truthy(&(xa_air_h2l_op_is_kind_p(other_orig, kmap, "f64")))))) {
        xa_sb_put(xa_air_v_op_arg1(opnd), true, bad)
    } else {
        bad
    }
}

/// Scan one block's instructions: candidates are fine as inline f64 consumer operands, bad anywhere else.
pub fn xa_air_h2l_fp_scan_insts(insts: Val, i: Val, n: Val, subst: Val, valtbl: Val, cands: Val, kmap: Val, bad: Val) -> Val {
    if (i >= n) {
        bad
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let orig_args = xa_air_inst_args(ins);
        let args = xa_air_h2l_subst_ops(orig_args, subst);
        let ck = if (op == "h.refine") {
            sym("skip")
        } else {
            xa_air_h2l_is_f64_consumer_op_p(op, args, xa_air_inst_dsts(ins), xa_air_inst_attrs(ins), valtbl)
        };
        let nbad = (if (al_eq(ck, sym("skip")) ||
            al_eq(ck, sym("unbox")) ||
            al_eq(ck, sym("sqrt")) ||
            al_eq(ck, sym("f64-to-str"))) { bad } else { (if al_eq(ck, sym("bin")) { xa_air_h2l_fp_bin_opnd(nth(2, args), nth(1, args), nth(1, orig_args), cands, kmap, xa_air_h2l_fp_bin_opnd(nth(1, args), nth(2, args), nth(2, orig_args), cands, kmap, bad)) } else { xa_air_h2l_fp_bad_ops(args, cands, bad) }) });
        xa_air_h2l_fp_scan_insts(insts, al_wrap((i + 1)), n, subst, valtbl, cands, kmap, nbad)
    }
}

/// Record the edge uses of one `blk-ref`: a candidate passed to a candidate parameter depends on it, to anything
/// else it is bad. Returns `(bad . deps)`.
pub fn xa_air_h2l_fp_edge_uses(args: Val, qs: Val, cands: Val, bad: Val, deps: Val) -> Val {
    if args.is_none() {
        cons(bad, deps)
    } else {
        let a = head(args);
        let q = (if pairp(qs) { head(qs) } else { None });
        let v = (if al_eq(xa_air_v_op_tag(a), sym("var")) { xa_air_v_op_arg1(a) } else { None });
        if (v.is_none() || (!(al_truthy(&(xa_sb_has_p(v, cands)))))) {
            xa_air_h2l_fp_edge_uses(tail(args), (if pairp(qs) { tail(qs) } else { None }), cands, bad, deps)
        } else if (pairp(q) && al_truthy(&(xa_sb_has_p(nth(0, q), cands)))) {
            xa_air_h2l_fp_edge_uses(tail(args), tail(qs), cands, bad, xa_sb_put(v, cons(nth(0, q), xa_sb_get_val(v, deps)), deps))
        } else {
            xa_air_h2l_fp_edge_uses(tail(args), (if pairp(qs) { tail(qs) } else { None }), cands, xa_sb_put(v, true, bad), deps)
        }
    }
}

/// Scan terminator operands: edges via `xa-air-h2l-fp-edge-uses`, a lone candidate under `ret` is fine, anything else
/// bad. Returns `(bad . deps)`.
pub fn xa_air_h2l_fp_scan_term(ops: Val, cands: Val, bpm: Val, bad: Val, deps: Val) -> Val {
    if ops.is_none() {
        cons(bad, deps)
    } else {
        let o = head(ops);
        if (pairp(o) && al_eq(head(o), sym("blk-ref"))) {
            let r = xa_air_h2l_fp_edge_uses(nth(2, o), xa_sb_get_val(nth(1, o), bpm), cands, bad, deps);
            xa_air_h2l_fp_scan_term(tail(ops), cands, bpm, head(r), tail(r))
        } else if (pairp(o) && al_eq(head(o), sym("sw-arm"))) {
            xa_air_h2l_fp_scan_term(cons(nth(2, o), tail(ops)), cands, bpm, bad, deps)
        } else {
            xa_air_h2l_fp_scan_term(tail(ops), cands, bpm, xa_air_h2l_fp_bad_ops(vec![o], cands, bad), deps)
        }
    }
}

/// Scan every block for candidate uses, returning `((bad . deps) . rets)` where `rets` holds the candidates a
/// single-value `ret` returns.
pub fn xa_air_h2l_fp_scan_blks(blocks: Val, b: Val, nb: Val, subst: Val, valtbl: Val, cands: Val, kmap: Val, bpm: Val, bad: Val, deps: Val, rets: Val) -> Val {
    if (b >= nb) {
        cons(cons(bad, deps), rets)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let bad1 = xa_air_h2l_fp_scan_insts(insts, 0, insts.len(), subst, valtbl, cands, kmap, bad);
        let term = xa_air_blk_term(blk);
        let targs = (if term.is_none() { None } else { xa_air_h2l_subst_ops(xa_air_term_args(term), subst) });
        let top = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        let ret1 = (
            (top == "ret") &&
            (pairp(targs) && (tail(targs).is_none() && al_eq(xa_air_v_op_tag(head(targs)), sym("var"))))
        );
        let r = (if term.is_none() { cons(bad1, deps) } else { (if al_truthy(&(ret1)) { cons(bad1, deps) } else { (if ((top == "jump") || (top == "br") || (top == "switch")) { xa_air_h2l_fp_scan_term(targs, cands, bpm, bad1, deps) } else { cons(xa_air_h2l_fp_bad_ops(targs, cands, bad1), deps) }) }) });
        xa_air_h2l_fp_scan_blks(blocks, al_wrap((b + 1)), nb, subst, valtbl, cands, kmap, bpm, head(r), tail(r), (if al_truthy(&(ret1)) { xa_sb_put(xa_air_v_op_arg1(head(targs)), true, rets) } else { rets }))
    }
}

/// Candidates that are neither bad nor (transitively) passed to a dropped candidate parameter.
pub fn xa_air_h2l_fp_keep(names: Val, bad: Val, deps: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_air_h2l_fp_keep(tail(names), bad, deps, if al_truthy(&(xa_sb_has_p(head(names), bad))) {
            acc
        } else {
            xa_sb_put(head(names), true, acc)
        })
    }
}

/// Drop every kept candidate with a dependency outside the kept set; returns `(set . changed)`.
pub fn xa_air_h2l_fp_prune(names: Val, deps: Val, keep: Val, changed: Val) -> Val {
    if names.is_none() {
        cons(keep, changed)
    } else {
        let v = head(names);
        let ds = xa_sb_get_val(v, deps);
        let ok = xa_air_h2l_fp_all_in_p(ds, keep);
        if (al_truthy(&(ok)) || (!(al_truthy(&(xa_sb_has_p(v, keep)))))) {
            xa_air_h2l_fp_prune(tail(names), deps, keep, changed)
        } else {
            xa_air_h2l_fp_prune(tail(names), deps, map_del(keep, v), true)
        }
    }
}

/// True when every name of a list is in set `m`.
pub fn xa_air_h2l_fp_all_in_p(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(&(xa_sb_has_p(head(xs), m))) {
        xa_air_h2l_fp_all_in_p(tail(xs), m)
    } else {
        None
    }
}

/// Iterate `xa-air-h2l-fp-prune` to its fixpoint (each pass removes at least one name, so it terminates).
pub fn xa_air_h2l_fp_prune_fix(deps: Val, keep: Val) -> Val {
    let r = xa_air_h2l_fp_prune(map_keys(keep), deps, keep, None);
    if al_truthy(&(tail(r))) {
        xa_air_h2l_fp_prune_fix(deps, head(r))
    } else {
        head(r)
    }
}

/// Selected parameters that need a memo: those returned by a `ret`, and (transitively) those passed to one that does.
pub fn xa_air_h2l_fp_memo_fix(names: Val, deps: Val, keep: Val, memo: Val) -> Val {
    let r = xa_air_h2l_fp_memo_pass(names, deps, keep, memo, None);
    if al_truthy(&(tail(r))) {
        xa_air_h2l_fp_memo_fix(names, deps, keep, head(r))
    } else {
        head(r)
    }
}

/// One propagation pass of `xa-air-h2l-fp-memo-fix`; returns `(memo . changed)`.
pub fn xa_air_h2l_fp_memo_pass(names: Val, deps: Val, keep: Val, memo: Val, changed: Val) -> Val {
    if names.is_none() {
        cons(memo, changed)
    } else {
        let v = head(names);
        if (al_truthy(&(xa_sb_has_p(v, memo))) ||
            (!(al_truthy(&(xa_sb_has_p(v, keep))))) ||
            (!(al_truthy(&(xa_air_h2l_fp_any_in_p(xa_sb_get_val(v, deps), memo)))))) {
            xa_air_h2l_fp_memo_pass(tail(names), deps, keep, memo, changed)
        } else {
            xa_air_h2l_fp_memo_pass(tail(names), deps, keep, xa_sb_put(v, true, memo), true)
        }
    }
}

/// True when some name of a list is in set `m`.
pub fn xa_air_h2l_fp_any_in_p(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(&(xa_sb_has_p(head(xs), m))) {
        true
    } else {
        xa_air_h2l_fp_any_in_p(tail(xs), m)
    }
}

/// Kept members of a candidate set.
pub fn xa_air_h2l_fp_only_kept(names: Val, keep: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_air_h2l_fp_only_kept(tail(names), keep, if al_truthy(&(xa_sb_has_p(head(names), keep))) {
            xa_sb_put(head(names), true, acc)
        } else {
            acc
        })
    }
}

/// The loop-carried f64 parameters to unbox and the subset needing a memo. Build the block-parameter index only
/// when at least one candidate needs edge-use analysis.
// local
fn xa_air_h2l_fp_select(blocks: Val, nb: Val, escan: Val, kmap: Val, subst: Val, valtbl: Val) -> Val {
    let cands = xa_air_h2l_fp_cands(blocks, 1, nb, head(escan), tail(escan), kmap, HashMap::new());
    if (cands.len() == 0) {
        vec![cands, HashMap::new(), None]
    } else {
        let bpm = xa_air_h2l_fp_bparams(blocks, 0, nb, HashMap::new());
        let r = xa_air_h2l_fp_scan_blks(blocks, 0, nb, subst, valtbl, cands, kmap, bpm, HashMap::new(), HashMap::new(), HashMap::new());
        let deps = tail(head(r));
        let keep = xa_air_h2l_fp_prune_fix(deps, xa_air_h2l_fp_keep(map_keys(cands), head(head(r)), deps, HashMap::new()));
        let names = map_keys(keep);
        vec![
            keep,
            xa_air_h2l_fp_memo_fix(names, deps, keep, xa_air_h2l_fp_only_kept(map_keys(tail(r)), keep, HashMap::new())),
            bpm
        ]
    }
}

/// Assign fresh raw `f64` names (and memo `val` names where `memo` asks) to each selected parameter: returns
/// `((conv . seed) . st)` with `conv`: name -> (raw . memo-or-nil) and `seed`: name -> raw (the `f64-unbox-map` every
/// block starts with).
pub fn xa_air_h2l_fp_names(names: Val, memo: Val, conv: Val, seed: Val, st: Val) -> Val {
    if names.is_none() {
        cons(cons(conv, seed), st)
    } else {
        let rr = xa_air_h2l_fresh_val(st);
        let mr = if al_truthy(&(xa_sb_has_p(head(names), memo))) {
            xa_air_h2l_fresh_val(tail(rr))
        } else {
            cons(None, tail(rr))
        };
        xa_air_h2l_fp_names(tail(names), memo, xa_sb_put(head(names), cons(head(rr), head(mr)), conv), xa_sb_put(head(names), head(rr), seed), tail(mr))
    }
}

/// Rewrite a block's parameters: each selected one becomes its raw `f64` parameter, and the memo `val` parameters are
/// appended in order.
pub fn xa_air_h2l_fp_block_params(ps: Val, conv: Val, pacc: Val, macc: Val) -> Val {
    if ps.is_none() {
        xa_append_fast(reverse(pacc), reverse(macc))
    } else {
        let p = head(ps);
        let c = xa_sb_get_val(nth(0, p), conv);
        if c.is_none() {
            xa_air_h2l_fp_block_params(tail(ps), conv, cons(p, pacc), macc)
        } else {
            xa_air_h2l_fp_block_params(tail(ps), conv, cons(vec![head(c), "f64", None], pacc), (if tail(c).is_none() { macc } else { cons(vec![tail(c), "val", None], macc) }))
        }
    }
}

/// Raw f64 operand and (when `want-memo`) memo operand for edge argument `a` into a selected parameter: a selected
/// parameter forwards its own pair; a value with a live unboxed register passes it (memo `nil` when its box was elided,
/// else the box); any other (known f64) value is loaded. Returns `((raw . memo) . st)`.
pub fn xa_air_h2l_fp_edge_arg(a: Val, conv: Val, want_memo: Val, st: Val) -> Val {
    let v = xa_air_v_op_arg1(a);
    let c = xa_sb_get_val(v, conv);
    let uv = xa_sb_get_val(v, xa_air_h2l_st_f64map(st));
    if (!c.is_none()) {
        cons(
            cons(
                vec![sym("var"), head(c)],
                (if al_truthy(&(want_memo)) { vec![sym("var"), tail(c)] } else { None })
            ),
            st
        )
    } else if ((!uv.is_none()) && al_truthy(&(xa_sb_has_p(v, xa_air_h2l_st_elidebox(st))))) {
        if al_truthy(&(want_memo)) {
            let nr = xa_air_h2l_emit_fresh("val", "h.const", vec![vec![sym("imm-nil")]], st);
            cons(cons(vec![sym("var"), uv], vec![sym("var"), head(nr)]), tail(nr))
        } else {
            cons(cons(vec![sym("var"), uv], None), st)
        }
    } else if (!uv.is_none()) {
        cons(cons(vec![sym("var"), uv], a), st)
    } else {
        let lr = xa_air_h2l_emit_fresh("f64", "l.load", vec![vec![sym("imm-type"), "f64"], a, vec![sym("imm-i"), 3]], st);
        cons(cons(vec![sym("var"), head(lr)], a), tail(lr))
    }
}

/// Rewrite the arguments of one edge into a block with selected parameters (memo arguments appended in order).
/// Returns `(args . st)`.
pub fn xa_air_h2l_fp_edge_args(args: Val, qs: Val, conv: Val, racc: Val, macc: Val, st: Val) -> Val {
    if args.is_none() {
        cons(xa_append_fast(reverse(racc), reverse(macc)), st)
    } else {
        let a = head(args);
        let q = (if pairp(qs) { head(qs) } else { None });
        if (pairp(q) && al_truthy(&(xa_sb_has_p(nth(0, q), conv)))) {
            let wm = (!(tail(xa_sb_get_val(nth(0, q), conv))).is_none());
            let r = xa_air_h2l_fp_edge_arg(a, conv, wm, st);
            xa_air_h2l_fp_edge_args(tail(args), tail(qs), conv, cons(head(head(r)), racc), (if al_truthy(&(wm)) { cons(tail(head(r)), macc) } else { macc }), tail(r))
        } else {
            xa_air_h2l_fp_edge_args(tail(args), (if pairp(qs) { tail(qs) } else { None }), conv, cons(a, racc), macc, st)
        }
    }
}

/// Rewrite the `blk-ref`/`sw-arm` operands of a terminator for targets with selected parameters. Returns `(ops . st)`.
pub fn xa_air_h2l_fp_term_ops(ops: Val, conv: Val, bpm: Val, acc: Val, st: Val) -> Val {
    if ops.is_none() {
        cons(reverse(acc), st)
    } else {
        let o = head(ops);
        if (pairp(o) && al_eq(head(o), sym("blk-ref"))) {
            let r = xa_air_h2l_fp_edge_args(nth(2, o), xa_sb_get_val(nth(1, o), bpm), conv, None, None, st);
            xa_air_h2l_fp_term_ops(tail(ops), conv, bpm, cons(vec![sym("blk-ref"), nth(1, o), head(r)], acc), tail(r))
        } else if (pairp(o) &&
            al_eq(head(o), sym("sw-arm")) &&
            pairp(nth(2, o)) &&
            al_eq(head(nth(2, o)), sym("blk-ref"))) {
            let b = nth(2, o);
            let r = xa_air_h2l_fp_edge_args(nth(2, b), xa_sb_get_val(nth(1, b), bpm), conv, None, None, st);
            xa_air_h2l_fp_term_ops(tail(ops), conv, bpm, cons(vec![sym("sw-arm"), nth(1, o), vec![sym("blk-ref"), nth(1, b), head(r)]], acc), tail(r))
        } else {
            xa_air_h2l_fp_term_ops(tail(ops), conv, bpm, cons(o, acc), st)
        }
    }
}

/// Close the current block with a (substituted) terminator, unboxing edges into selected parameters; a `ret` of a
/// selected parameter returns its memo box when present and boxes the raw value otherwise.
pub fn xa_air_h2l_fp_close(term: Val, conv: Val, bpm: Val, st: Val) -> Val {
    let top = xa_air_term_op(term).to_string();
    let targs = xa_air_term_args(term);
    let src = xa_air_term_src(term);
    let tattrs = xa_air_term_attrs(term);
    let c = if ((top == "ret") &&
            pairp(targs) &&
            tail(targs).is_none() &&
            al_eq(xa_air_v_op_tag(head(targs)), sym("var"))) {
        xa_sb_get_val(xa_air_v_op_arg1(head(targs)), conv)
    } else {
        None
    };
    if (!c.is_none()) {
        let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![vec![sym("var"), tail(c)]], st);
        let cr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
        let brb = xa_air_h2l_fresh_blk(tail(cr));
        let brr = xa_air_h2l_fresh_blk(tail(brb));
        let st1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), head(brb), None, head(brr), None, src), tail(brr));
        let st2 = xa_air_h2l_close_blk(xa_air_mk_term("ret", vec![vec![sym("var"), tail(c)]], src, tattrs), xa_air_h2l_open_blk(head(brr), None, None, st1));
        let bxr = xa_air_h2l_box_f64_to(head(c), None, None, None, xa_air_h2l_open_blk(head(brb), None, None, st2));
        xa_air_h2l_close_blk(xa_air_mk_term("ret", vec![vec![sym("var"), head(bxr)]], src, tattrs), tail(bxr))
    } else if ((top == "jump") || (top == "br") || (top == "switch")) {
        let r = xa_air_h2l_fp_term_ops(targs, conv, bpm, None, st);
        xa_air_h2l_close_blk(xa_air_mk_term(xa_air_term_op(term), head(r), src, tattrs), tail(r))
    } else {
        xa_air_h2l_close_blk(term, st)
    }
}

/// Lower all AIR-H instructions in a block's instruction vector sequentially into AIR-L.
pub fn xa_air_h2l_insts_loop(insts: Val, i: Val, n: Val, valtbl: Val, blocks: Val, st: Val) -> Val {
    if (i >= n) {
        st
    } else {
        xa_air_h2l_insts_loop(insts, al_wrap((i + 1)), n, valtbl, blocks, xa_air_h2l_inst(al_vec_ref(insts, i), valtbl, blocks, st))
    }
}

/// Lower every basic block of a function from AIR-H to AIR-L, resetting `f64-unbox-map` per block (to the raw
/// registers of unboxed f64 parameters, `fp` = `(conv seed bpm)` or nil) and substituting terminator operands.
pub fn xa_air_h2l_blks_loop(blocks: Val, b: Val, nb: Val, valtbl: Val, fp: Val, seed: Val, st: Val) -> Val {
    if (b >= nb) {
        st
    } else {
        let blk = al_vec_ref(blocks, b);
        let bname = xa_air_blk_name(blk);
        let bparams0 = xa_air_blk_params(blk);
        let bparams = if fp.is_none() {
            bparams0
        } else {
            xa_air_h2l_fp_block_params(bparams0, nth(0, fp), None, None)
        };
        let battrs = xa_air_blk_attrs(blk);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let st1 = xa_air_h2l_st_set_f64map(xa_air_h2l_open_blk(bname, bparams, battrs, xa_air_h2l_vs_enter(b, st)), seed);
        let vs1 = xa_air_h2l_st_vs(st1);
        let fz = (if vs1.is_none() { None } else { xa_sb_get_val(b, vs1[7]) });
        if (!fz.is_none()) {
            xa_air_h2l_blks_loop(blocks, al_wrap((b + 1)), nb, valtbl, fp, seed, xa_air_h2l_st_set_subst(xa_air_h2l_emit_is_br(fz, xa_air_h2l_vs_leave(b, xa_air_h2l_insts_loop(insts, 0, al_wrap((insts.len() - 1)), valtbl, blocks, st1))), xa_air_h2l_st_subst(st)))
        } else {
            xa_air_h2l_blks_loop_term(blocks, b, nb, valtbl, fp, seed, insts, term, st1, st)
        }
    }
}

/// Lower block `b`'s instructions and its own terminator (the unfused path of `xa-air-h2l-blks-loop`), then continue.
pub fn xa_air_h2l_blks_loop_term(blocks: Val, b: Val, nb: Val, valtbl: Val, fp: Val, seed: Val, insts: Val, term: Val, st1: Val, st: Val) -> Val {
    let st2 = xa_air_h2l_vs_leave(b, xa_air_h2l_insts_loop(insts, 0, insts.len(), valtbl, blocks, st1));
    let nterm = if term.is_none() {
        None
    } else {
        xa_air_mk_term(
            xa_air_term_op(term),
            xa_air_h2l_subst_ops(xa_air_term_args(term), xa_air_h2l_st_subst(st2)),
            xa_air_term_src(term),
            xa_air_term_attrs(term)
        )
    };
    xa_air_h2l_blks_loop(blocks, al_wrap((b + 1)), nb, valtbl, fp, seed, xa_air_h2l_st_set_subst(if (fp.is_none() || nterm.is_none()) {
        xa_air_h2l_close_blk(nterm, st2)
    } else {
        xa_air_h2l_fp_close(nterm, nth(0, fp), nth(2, fp), st2)
    }, xa_air_h2l_st_subst(st)))
}

/// Append all deferred per-function shared cold trap blocks at the end of the lowered function.
pub fn xa_air_h2l_emit_shared_trap_blks(ents: Val, st: Val) -> Val {
    if ents.is_none() {
        st
    } else {
        let e = head(ents);
        xa_air_h2l_emit_shared_trap_blks(tail(ents), xa_air_h2l_emit_trap_blk(head(tail(e)), head(e), tail(tail(e)), st))
    }
}

/// Root SSA name of a `var` operand through the refine/check substitution map, else nil.
pub fn xa_air_h2l_vs_root(op: Val, subst: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_air_h2l_resolve_var(xa_air_v_op_arg1(op), subst, 0)
    } else {
        None
    }
}

/// Constant non-negative index `k` of an element-read index operand (a raw `i64` immediate or a constant fixnum).
pub fn xa_air_h2l_vs_const_idx(io: Val, valtbl: Val, blocks: Val) -> Val {
    let is_i64 = (xa_air_v_op_type(io, valtbl) == "i64");
    xa_air_h2l_const_nonneg_idx(io, is_i64, (if al_truthy(&(is_i64)) { None } else { xa_air_h2l_const_fixnum(io, valtbl, blocks) }), 268435454)
}

/// True for the runtime length routines of a vector family whose result is the element count the header stores at
/// +3: exactly the quantity `vec-len`/`len` return and every element bounds check compares against.
pub fn xa_air_h2l_vs_tlen_rt_p(cn: Val) -> Val {
    (
        (cn == "rt_b_vec_len") ||
        (
            (cn == "rt_b_f64_vec_len") ||
            (
                (cn == "rt_b_i64_vec_len") ||
                ((cn == "rt_b_f32_vec_len") || ((cn == "rt_b_i32_vec_len") || (cn == "rt_b_u8_vec_len")))
            )
        )
    )
}

/// Kind a length routine verifies before returning the count, as the short tag the length keys carry: "gen" for
/// polymorphic `len` (which accepts strings, lists and maps and verifies no vector kind at all) and one tag per
/// vector family. Nil for anything that is not a length routine. Keys are partitioned by this tag so a length a
/// dominating read produced under one kind never stands in for a read that must still verify a different one.
pub fn xa_air_h2l_vs_len_kt(cn: Val) -> Val {
    if (cn == "rt_b_len") {
        "gen"
    } else if (cn == "rt_b_vec_len") {
        "vec"
    } else if (cn == "rt_b_f64_vec_len") {
        "f64v"
    } else if (cn == "rt_b_i64_vec_len") {
        "i64v"
    } else if (cn == "rt_b_f32_vec_len") {
        "f32v"
    } else if (cn == "rt_b_i32_vec_len") {
        "i32v"
    } else if (cn == "rt_b_u8_vec_len") {
        "u8v"
    } else {
        None
    }
}

/// Verified kind of a length-read descriptor tag, else nil for the element-read and `h.vec.new` tags. `h.vec.len`
/// ("L") verifies the plain vector kind exactly as `rt_b_vec_len` ("Nvec") does, so both carry "vec".
pub fn xa_air_h2l_vs_tag_kt(tag: Val) -> Val {
    if (tag == "L") {
        "vec"
    } else if (tag == "Ngen") {
        "gen"
    } else if (tag == "Nvec") {
        "vec"
    } else if (tag == "Nf64v") {
        "f64v"
    } else if (tag == "Ni64v") {
        "i64v"
    } else if (tag == "Nf32v") {
        "f32v"
    } else if (tag == "Ni32v") {
        "i32v"
    } else if (tag == "Nu8v") {
        "u8v"
    } else {
        None
    }
}

/// Kind tags of the typed length families, in key order: the facts a polymorphic `len` may soundly reuse, since
/// each one was established by a routine that proved its vector kind before returning the element count.
pub fn xa_air_h2l_vs_kind_tags() -> Val {
    vec!["vec", "f64v", "i64v", "f32v", "i32v", "u8v"]
}

/// True for the runtime element-read routines of a typed vector: a completed read proves the stored count
/// exceeds the index (unlike `rt_b_at` on a list, which yields nil past the end).
pub fn xa_air_h2l_vs_tref_rt_p(cn: Val) -> Val {
    (
        (cn == "rt_b_f64_vec_ref") ||
        (
            (cn == "rt_b_i64_vec_ref") ||
            ((cn == "rt_b_f32_vec_ref") || ((cn == "rt_b_i32_vec_ref") || (cn == "rt_b_u8_vec_ref")))
        )
    )
}

/// Constant negative index `k` (`-1` = last element) of an element-read index operand, else nil. Only `vec-ref`
/// and the typed `*-vec-ref` routines resolve a negative index against the length, so only they use this.
pub fn xa_air_h2l_vs_neg_idx(io: Val, valtbl: Val, blocks: Val) -> Val {
    let is_i64 = (xa_air_v_op_type(io, valtbl) == "i64");
    let k = (if (al_truthy(&(is_i64)) && al_eq(xa_air_v_op_tag(io), sym("imm-i"))) { xa_air_v_op_arg1(io) } else { (if al_truthy(&(is_i64)) { None } else { {
        let c = xa_air_h2l_const_fixnum(io, valtbl, blocks);
        if pairp(c) {
            tail(c)
        } else {
            None
        }
    } }) });
    if (numberp(k) && f64p(k).is_none() && (k < 0) && (k > -268435454)) {
        k
    } else {
        None
    }
}

/// Vector-read descriptor `(tag root k)` of a single-destination AIR-H instruction: "L" `h.vec.len`, "N<kind>" a
/// length routine tagged with the kind it verifies ("Ngen" polymorphic `rt_b_len`, "Nvec", "Nf64v", "Ni64v",
/// "Nf32v", "Ni32v", "Nu8v"), "R" constant-index `h.vec.ref`, "A" constant-index `rt_b_at`, "T" constant-index
/// typed `rt_b_*_vec_ref`, "G" negative constant-index `vec-ref` / typed `*-vec-ref`, "V" `h.vec.new`
/// (root = its result, k = its length).
pub fn xa_air_h2l_vs_desc(op: Val, ins: Val, subst: Val, valtbl: Val, blocks: Val) -> Val {
    if (!((op == "call.rt") || al_truthy(&(string_eq_at(op, 0, "h.vec."))))) {
        None
    } else {
        let args = xa_air_inst_args(ins);
        let dsts = xa_air_inst_dsts(ins);
        if ((!pairp(dsts)) || pairp(tail(dsts)) || (!(xa_air_v_dst_type(head(dsts)) == "val"))) {
            None
        } else if (op == "h.vec.len") {
            let r = (if pairp(args) { xa_air_h2l_vs_root(head(args), subst) } else { None });
            if r.is_none() {
                None
            } else {
                vec!["L", r, None]
            }
        } else if (op == "h.vec.ref") {
            if (pairp(args) && pairp(tail(args))) {
                let r = xa_air_h2l_vs_root(head(args), subst);
                let k = xa_air_h2l_vs_const_idx(nth(1, args), valtbl, blocks);
                if r.is_none() {
                    None
                } else if (!k.is_none()) {
                    vec!["R", r, k]
                } else {
                    let nk = xa_air_h2l_vs_neg_idx(nth(1, args), valtbl, blocks);
                    if nk.is_none() {
                        None
                    } else {
                        vec!["G", r, nk]
                    }
                }
            } else {
                None
            }
        } else if (op == "h.vec.new") {
            vec!["V", head(head(dsts)), xa_list_len(args)]
        } else if ((op == "call.rt") && pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
            let cn = xa_air_v_op_arg1(head(args)).to_string();
            if ((!xa_air_h2l_vs_len_kt(cn).is_none()) && (xa_list_len(args) == 2)) {
                let r = xa_air_h2l_vs_root(nth(1, args), subst);
                if r.is_none() {
                    None
                } else {
                    vec![concat("N", xa_air_h2l_vs_len_kt(cn)), r, None]
                }
            } else if ((cn == "rt_b_at") && (xa_list_len(args) == 3)) {
                let r = xa_air_h2l_vs_root(nth(1, args), subst);
                let k = xa_air_h2l_vs_const_idx(nth(2, args), valtbl, blocks);
                if (r.is_none() || k.is_none()) {
                    None
                } else {
                    vec!["A", r, k]
                }
            } else if (al_truthy(&(xa_air_h2l_vs_tref_rt_p(cn))) && (xa_list_len(args) == 3)) {
                let r = xa_air_h2l_vs_root(nth(1, args), subst);
                let k = xa_air_h2l_vs_const_idx(nth(2, args), valtbl, blocks);
                if r.is_none() {
                    None
                } else if (!k.is_none()) {
                    vec!["T", r, k]
                } else {
                    let nk = xa_air_h2l_vs_neg_idx(nth(2, args), valtbl, blocks);
                    if nk.is_none() {
                        None
                    } else {
                        vec!["G", r, nk]
                    }
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// In-place FBIP updates disable vector read reuse, but not length facts or header-subtag checks.
pub fn xa_air_h2l_vs_fbip_p(op: Val, args: Val) -> Val {
    al_or(
        (if (op.len() >= 6) { string_eq_at(op, al_wrap((op.len() - 6)), ".reuse") } else { None }),
        || if (op == "call.rt") {
            if pairp(args) {
                if al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) {
                    string_eq_at(xa_air_v_op_arg1(head(args)).to_string(), 0, "rt_fbip_")
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    )
}

/// Read-key string of descriptor tag `tag` on `root` (with constant index `k` for element reads).
pub fn xa_air_h2l_vs_key(tag: Val, root: Val, k: Val) -> Val {
    if k.is_none() {
        xa_cat3(tag, "|", root)
    } else {
        xa_cat5(tag, "|", root, "|", k.to_string())
    }
}

/// Defining AIR-H instruction of SSA value `vn` (via the value table), or nil for parameters and unknown values.
pub fn xa_air_h2l_vs_def_inst(vn: Val, valtbl: Val, blocks: Val) -> Val {
    let ve = xa_air_v_val_entry(vn, valtbl);
    let vb = (if pairp(ve) { nth(3, ve) } else { None });
    let vi = (if pairp(ve) { head(tail(tail(tail(tail(ve))))) } else { None });
    if (ve.is_none() ||
        (!numberp(vb)) ||
        (!numberp(vi)) ||
        (vb < 0) ||
        (vi < 0) ||
        (vb >= blocks.len())) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, vb));
        if (vi >= insts.len()) {
            None
        } else {
            al_vec_ref(insts, vi)
        }
    }
}

/// Relation of a comparison opcode on fixnums as 'ge/'gt/'le/'lt/'eq, else nil.
pub fn xa_air_h2l_vs_rel(op: Val) -> Val {
    if ((op == "h.fx.ge") || (op == "h.ge")) {
        sym("ge")
    } else if ((op == "h.fx.gt") || (op == "h.gt")) {
        sym("gt")
    } else if ((op == "h.fx.le") || (op == "h.le")) {
        sym("le")
    } else if ((op == "h.fx.lt") || (op == "h.lt")) {
        sym("lt")
    } else if ((op == "h.fx.eq") || (op == "h.num.eq") || (op == "h.eq")) {
        sym("eq")
    } else {
        None
    }
}

/// Relation with its operands swapped.
pub fn xa_air_h2l_vs_flip(rel: Val) -> Val {
    if al_eq(rel, sym("ge")) {
        sym("le")
    } else if al_eq(rel, sym("gt")) {
        sym("lt")
    } else if al_eq(rel, sym("le")) {
        sym("ge")
    } else if al_eq(rel, sym("lt")) {
        sym("gt")
    } else {
        rel
    }
}

/// Raise the proven minimum length of `root` in `ml` to `n` (bounds below 1 prove nothing).
pub fn xa_air_h2l_vs_raise(root: Val, n: Val, ml: Val) -> Val {
    let old = xa_sb_get_val(root, ml);
    if ((n < 1) || ((!old.is_none()) && (old >= n))) {
        ml
    } else {
        xa_sb_put(root, n, ml)
    }
}

/// Key of the exact-length fact of `root` under verified kind `kt` in the length-fact map (`E|<kt>|<root>`): the
/// length read of `root` on this edge is exactly `N`, not merely at least `N`, and the routine that proved it
/// verified kind `kt`. Partitioning by kind keeps a fact a polymorphic `len` (or one vector family) established
/// from folding a read that must still verify a different kind. `P|` and `A|` (`at` reads) share the same map.
pub fn xa_air_h2l_vs_exact_key(root: Val, kt: Val) -> Val {
    xa_cat4("E|", kt, "|", root)
}

/// Record `length(root) == n` as verified under kind `kt` (a `len == N` branch edge, or the exact size of an
/// `h.vec.new`). A later contradictory fact of the same kind simply replaces this one: it dominates, and two
/// different exact lengths of one value make the code holding both unreachable.
pub fn xa_air_h2l_vs_set_exact(root: Val, kt: Val, n: Val, ml: Val) -> Val {
    if (root.is_none() || kt.is_none() || (n < 0)) {
        ml
    } else {
        xa_sb_put(xa_air_h2l_vs_exact_key(root, kt), n, ml)
    }
}

/// Exact length proven for `root` under verified kind `kt`, else nil.
pub fn xa_air_h2l_vs_exact_get(root: Val, kt: Val, ml: Val) -> Val {
    if (root.is_none() || kt.is_none()) {
        None
    } else {
        xa_sb_get_val(xa_air_h2l_vs_exact_key(root, kt), ml)
    }
}

/// Exact length proven for `root` under any kind in `kts`, else nil. Only a read whose own verification is implied
/// by the fact's kind may use this: a fact of any vector family proves both the kind and the element count a
/// polymorphic `len` would return, and every negative constant index resolves against that same count once the
/// read's own kind check has passed.
pub fn xa_air_h2l_vs_exact_any(root: Val, kts: Val, ml: Val) -> Val {
    if (root.is_none() || kts.is_none()) {
        None
    } else {
        let v = xa_air_h2l_vs_exact_get(root, head(kts), ml);
        if v.is_none() {
            xa_air_h2l_vs_exact_any(root, tail(kts), ml)
        } else {
            v
        }
    }
}

/// Exact length of `root` proven under any kind: the polymorphic fact first, then each vector family's. Only a read
/// whose own verification the fact's kind implies may use it: every family's fact proves both the kind and the
/// element count `len` returns, and a negative constant index resolves against that count once the read's own kind
/// check has passed.
pub fn xa_air_h2l_vs_exact_any_kind(root: Val, ml: Val) -> Val {
    let g = xa_air_h2l_vs_exact_get(root, "gen", ml);
    if g.is_none() {
        xa_air_h2l_vs_exact_any(root, xa_air_h2l_vs_kind_tags(), ml)
    } else {
        g
    }
}

/// Minimum length implied by `len REL k` having truth value `truth` (nil when it bounds nothing from below).
pub fn xa_air_h2l_vs_bound(rel: Val, truth: Val, k: Val) -> Val {
    if (al_truthy(&(truth)) && (al_eq(rel, sym("ge")) || al_eq(rel, sym("eq")))) {
        k
    } else if (al_truthy(&(truth)) && al_eq(rel, sym("gt"))) {
        al_wrap((k + 1))
    } else if ((!al_truthy(&(truth))) && al_eq(rel, sym("lt"))) {
        k
    } else if ((!al_truthy(&(truth))) && al_eq(rel, sym("le"))) {
        al_wrap((k + 1))
    } else {
        None
    }
}

/// Add the length facts of branch condition `c-op` taking value `truth`: a comparison of a length read (`lenof` maps
/// length-read results to `(root . kind)`, the value read and the kind that read verified) with a fixnum constant
/// raises the minimum length, and a true `len == N` edge also pins the exact length under that kind (which folds
/// later length reads verifying the same kind, and proves constant indices in bounds).
pub fn xa_air_h2l_vs_cond_fact(c_op: Val, truth: Val, valtbl: Val, blocks: Val, lenof: Val, ml: Val) -> Val {
    let ins = if al_eq(xa_air_v_op_tag(c_op), sym("var")) {
        xa_air_h2l_vs_def_inst(xa_air_v_op_arg1(c_op), valtbl, blocks)
    } else {
        None
    };
    if ins.is_none() {
        ml
    } else {
        let rel = xa_air_h2l_vs_rel(xa_air_inst_op(ins).to_string());
        let args = xa_air_inst_args(ins);
        if (rel.is_none() || (!(xa_list_len(args) == 2))) {
            ml
        } else {
            let a = nth(0, args);
            let b = nth(1, args);
            let ra = if al_eq(xa_air_v_op_tag(a), sym("var")) {
                xa_sb_get_val(xa_air_v_op_arg1(a), lenof)
            } else {
                None
            };
            let rb = if al_eq(xa_air_v_op_tag(b), sym("var")) {
                xa_sb_get_val(xa_air_v_op_arg1(b), lenof)
            } else {
                None
            };
            let kb = (if ra.is_none() { None } else { xa_air_h2l_const_fixnum(b, valtbl, blocks) });
            let ka = if ((!ra.is_none()) || rb.is_none()) {
                None
            } else {
                xa_air_h2l_const_fixnum(a, valtbl, blocks)
            };
            let rp = (if kb.is_none() { rb } else { ra });
            let root = (if rp.is_none() { None } else { head(rp) });
            let kt = (if rp.is_none() { None } else { tail(rp) });
            let rel2 = (if kb.is_none() { xa_air_h2l_vs_flip(rel) } else { rel });
            let kc = (if kb.is_none() { ka } else { kb });
            let k = (if kc.is_none() { None } else { tail(kc) });
            let n = (if k.is_none() { None } else { xa_air_h2l_vs_bound(rel2, truth, k) });
            let ml1 = (if (n.is_none() || root.is_none()) { ml } else { xa_air_h2l_vs_raise(root, n, ml) });
            if (al_truthy(&(truth)) && al_eq(rel2, sym("eq")) && (!k.is_none()) && (k >= 0)) {
                xa_air_h2l_vs_set_exact(root, kt, k, ml1)
            } else {
                ml1
            }
        }
    }
}

/// Length facts on entry to block `b` from its single predecessor `p`'s `br` terminator.
pub fn xa_air_h2l_vs_edge_fact(p: Val, b: Val, blocks: Val, valtbl: Val, lenof: Val, ml: Val) -> Val {
    let term = xa_air_blk_term(al_vec_ref(blocks, p));
    let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
    if (term.is_none() ||
        (!(xa_air_term_op(term).to_string() == "br")) ||
        (!(xa_list_len(targs) == 3)) ||
        (!(al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")))) ||
        (!(al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref"))))) {
        ml
    } else {
        let bname = xa_air_blk_name(al_vec_ref(blocks, b));
        let tn = nth(1, nth(1, targs));
        let fname = nth(1, nth(2, targs));
        if ((tn == bname) && (!(fname == bname))) {
            xa_air_h2l_vs_cond_fact(nth(0, targs), true, valtbl, blocks, lenof, ml)
        } else if ((fname == bname) && (!(tn == bname))) {
            xa_air_h2l_vs_cond_fact(nth(0, targs), None, valtbl, blocks, lenof, ml)
        } else {
            ml
        }
    }
}

/// Truth of comparison `ins` (a length read against a fixnum constant, either operand order) implied by the proven
/// minimum lengths `ml` (lengths are never negative): 't, 'f, or nil when undecided. Only plain `ml` keys count: the
/// `A|` keys that `at` reads raise do not bound list lengths (`at` past a list's end yields nil).
pub fn xa_air_h2l_vs_cmp_truth(op: Val, ins: Val, valtbl: Val, blocks: Val, lenof: Val, ml: Val) -> Val {
    let rel = xa_air_h2l_vs_rel(op);
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    if (rel.is_none() ||
        (!(xa_list_len(args) == 2)) ||
        (!pairp(dsts)) ||
        pairp(tail(dsts)) ||
        (!(xa_air_v_dst_type(head(dsts)) == "b1"))) {
        None
    } else {
        let a = nth(0, args);
        let b = nth(1, args);
        let ra = if al_eq(xa_air_v_op_tag(a), sym("var")) {
            xa_sb_get_val(xa_air_v_op_arg1(a), lenof)
        } else {
            None
        };
        let rb = if (ra.is_none() && al_eq(xa_air_v_op_tag(b), sym("var"))) {
            xa_sb_get_val(xa_air_v_op_arg1(b), lenof)
        } else {
            None
        };
        let kc = (if (!ra.is_none()) { xa_air_h2l_const_fixnum(b, valtbl, blocks) } else { (if (!rb.is_none()) { xa_air_h2l_const_fixnum(a, valtbl, blocks) } else { None }) });
        if kc.is_none() {
            None
        } else {
            let r = (if ra.is_none() { xa_air_h2l_vs_flip(rel) } else { rel });
            let m0 = xa_sb_get_val(head((if ra.is_none() { rb } else { ra })), ml);
            let m = (if m0.is_none() { 0 } else { m0 });
            let k = tail(kc);
            if (al_eq(r, sym("ge")) && (m >= k)) {
                true
            } else if (al_eq(r, sym("gt")) && (m > k)) {
                true
            } else if (al_eq(r, sym("lt")) && (m >= k)) {
                sym("f")
            } else if (al_eq(r, sym("le")) && (m > k)) {
                sym("f")
            } else if (al_eq(r, sym("eq")) && (m > k)) {
                sym("f")
            } else {
                None
            }
        }
    }
}

/// Extract the `var` operand when `c-op` is `l.eq (l.and (l.load i64 v -5) 248) 104`, proving `v` is a plain
/// tag-5 boxed vector (subtag 104); returns its resolved root name or nil.
pub fn xa_air_h2l_vs_plain_cond_root(c_op: Val, subst: Val, valtbl: Val, blocks: Val) -> Val {
    let cins = if al_eq(xa_air_v_op_tag(c_op), sym("var")) {
        xa_air_h2l_vs_def_inst(xa_air_v_op_arg1(c_op), valtbl, blocks)
    } else {
        None
    };
    if (cins.is_none() ||
        (!(xa_air_inst_op(cins).to_string() == "l.eq")) ||
        (!(xa_list_len(xa_air_inst_args(cins)) == 2))) {
        None
    } else {
        let ca = xa_air_inst_args(cins);
        let sub_op = (if (al_eq(xa_air_v_op_tag(nth(1, ca)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, ca)) == 104)) { nth(0, ca) } else { (if (al_eq(xa_air_v_op_tag(nth(0, ca)), sym("imm-i")) && (xa_air_v_op_arg1(nth(0, ca)) == 104)) { nth(1, ca) } else { None }) });
        let sins = if ((!sub_op.is_none()) && al_eq(xa_air_v_op_tag(sub_op), sym("var"))) {
            xa_air_h2l_vs_def_inst(xa_air_v_op_arg1(sub_op), valtbl, blocks)
        } else {
            None
        };
        if (sins.is_none() ||
            (!(xa_air_inst_op(sins).to_string() == "l.and")) ||
            (!(xa_list_len(xa_air_inst_args(sins)) == 2))) {
            None
        } else {
            let sa = xa_air_inst_args(sins);
            let hdr_op = (if (al_eq(xa_air_v_op_tag(nth(1, sa)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, sa)) == 248)) { nth(0, sa) } else { (if (al_eq(xa_air_v_op_tag(nth(0, sa)), sym("imm-i")) && (xa_air_v_op_arg1(nth(0, sa)) == 248)) { nth(1, sa) } else { None }) });
            let hins = if ((!hdr_op.is_none()) && al_eq(xa_air_v_op_tag(hdr_op), sym("var"))) {
                xa_air_h2l_vs_def_inst(xa_air_v_op_arg1(hdr_op), valtbl, blocks)
            } else {
                None
            };
            if ((!hins.is_none()) &&
                (xa_air_inst_op(hins).to_string() == "l.load") &&
                (xa_list_len(xa_air_inst_args(hins)) == 3) &&
                al_truthy(&({
                    let ha = xa_air_inst_args(hins);
                    (
                        al_eq(xa_air_v_op_tag(nth(0, ha)), sym("imm-type")) &&
                        (
                            ((xa_air_v_op_arg1(nth(0, ha))).to_string() == "i64") &&
                            (al_eq(xa_air_v_op_tag(nth(2, ha)), sym("imm-i")) && (xa_air_v_op_arg1(nth(2, ha)) == -5))
                        )
                    )
                }))) {
                xa_air_h2l_vs_root(nth(1, xa_air_inst_args(hins)), subst)
            } else {
                None
            }
        }
    }
}

/// Plain-vector (`subtag 104`) edge facts on entry to block `b` from its single predecessor `p`'s `br` terminator.
pub fn xa_air_h2l_vs_edge_plain(p: Val, b: Val, blocks: Val, subst: Val, valtbl: Val, plain: Val) -> Val {
    let term = xa_air_blk_term(al_vec_ref(blocks, p));
    let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
    if (term.is_none() ||
        (!(xa_air_term_op(term).to_string() == "br")) ||
        (!(xa_list_len(targs) == 3)) ||
        (!(al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")))) ||
        (!(al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref"))))) {
        plain
    } else {
        let bname = xa_air_blk_name(al_vec_ref(blocks, b));
        let tn = nth(1, nth(1, targs));
        let fname = nth(1, nth(2, targs));
        if ((tn == bname) && (!(fname == bname))) {
            let pr = xa_air_h2l_vs_plain_cond_root(nth(0, targs), subst, valtbl, blocks);
            if pr.is_none() {
                plain
            } else {
                xa_sb_put(pr, true, plain)
            }
        } else {
            plain
        }
    }
}

/// Extract vector root for dynamic-index `h.vec.ref` / `rt_b_at` (for recording plain-vec reads).
pub fn xa_air_h2l_vs_dyn_vec_root(ins: Val, subst: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let op = (if stringp(op0) { op0 } else { op0.to_string() });
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    if ((!pairp(dsts)) || pairp(tail(dsts)) || (!(xa_air_v_dst_type(head(dsts)) == "val"))) {
        None
    } else if ((op == "h.vec.ref") && pairp(args)) {
        xa_air_h2l_vs_root(head(args), subst)
    } else if ((op == "call.rt") &&
        (xa_list_len(args) == 3) &&
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) &&
        (xa_air_v_op_arg1(head(args)).to_string() == "rt_b_at")) {
        xa_air_h2l_vs_root(nth(1, args), subst)
    } else {
        None
    }
}

/// Collect resolved SSA variable names of `h.vec.new` arguments (<= 12 elements, all `'var`), or nil.
pub fn xa_air_h2l_vs_vn_args(args: Val, subst: Val, cse: Val, acc: Val) -> Val {
    if args.is_none() {
        xa_air_list_to_vec(reverse(acc))
    } else if (!(al_eq(xa_air_v_op_tag(head(args)), sym("var")))) {
        None
    } else {
        let r0 = xa_air_h2l_resolve_var(xa_air_v_op_arg1(head(args)), subst, 0);
        let r1 = xa_air_h2l_resolve_var(r0, cse, 0);
        xa_air_h2l_vs_vn_args(tail(args), subst, cse, cons(r1, acc))
    }
}

/// Recognize `(l.load (imm-type "val") v (imm-i off))` at a plain-vector element slot (`off = 11 + 8*k`, `k >= 0`),
/// returning `(root . k)` or nil.
pub fn xa_air_h2l_vs_vload_slot(ins: Val, subst: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let op = (if stringp(op0) { op0 } else { op0.to_string() });
    let dsts = xa_air_inst_dsts(ins);
    let args = xa_air_inst_args(ins);
    if ((op == "l.load") &&
        pairp(dsts) &&
        tail(dsts).is_none() &&
        (xa_air_v_dst_type(head(dsts)) == "val") &&
        (xa_list_len(args) == 3) &&
        al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-type")) &&
        ((xa_air_v_op_arg1(nth(0, args))).to_string() == "val") &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(2, args)), sym("imm-i"))) {
        let off = xa_air_v_op_arg1(nth(2, args));
        if (numberp(off) && (!f64p(off)) && (off >= 11) && ((al_wrap((off - 11)) & 7) == 0)) {
            cons(xa_air_h2l_vs_root(nth(1, args), subst), (al_wrap((off - 11)) >> 3))
        } else {
            None
        }
    } else {
        None
    }
}

/// True when `ins` is a call or raw store that could potentially mutate a heap vector (all `call`/`call.clo`/`call.u`/
/// `h.mv.call`, `l.store*`, and `call.rt` other than pure read-only accessors), requiring `vne` forwarding to reset.
pub fn xa_air_h2l_vs_call_clobbers_p(ins: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let op = (if stringp(op0) { op0 } else { op0.to_string() });
    if ((op == "call") ||
        (op == "call.clo") ||
        (op == "call.u") ||
        (op == "h.mv.call") ||
        (op == "l.store") ||
        (op == "l.storex") ||
        (op == "l.store.rel") ||
        (op == "l.store.sc") ||
        (op == "l.store.wb")) {
        true
    } else if (op == "call.rt") {
        let args = xa_air_inst_args(ins);
        let cn = if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
            xa_air_v_op_arg1(head(args)).to_string()
        } else {
            ""
        };
        (!((cn == "rt_b_at") ||
            (cn == "rt_b_len") ||
            (cn == "rt_b_vec_len") ||
            (cn == "rt_b_vec_ref") ||
            (cn == "rt_b_string_length") ||
            (cn == "rt_b_char_code_at")))
    } else {
        None
    }
}

/// Look up an intra-block forwarded element variable from `vne` (`root -> elem-vec`) for slot `k`, else nil.
pub fn xa_air_h2l_vs_vne_get(root: Val, k: Val, vne: Val) -> Val {
    if ((vne.len() == 0) || root.is_none() || k.is_none() || (k < 0)) {
        None
    } else {
        let ev = xa_sb_get_val(root, vne);
        if ((!ev.is_none()) && (k < ev.len())) {
            al_vec_ref(ev, k)
        } else {
            None
        }
    }
}

/// Walk one block's instructions with the reads available (`avail`: key -> result), length bounds (`ml`),
/// proven plain-vector (`subtag 104`) set (`plain`), and intra-block `h.vec.new` elements (`vne`).
/// `acc` is `(vec cse inb lenof cmpk plain-insts)`. Returns `((list avail ml plain) . acc)`.
/// True when element read `tag` on `root` may stand in for a dominated identical read: never for `at` ("A": each read
/// of a packed float or wide i64 element boxes afresh), and for `h.vec.ref` ("R") only on a vector this function built
/// with `h.vec.new` (marked `P|root` in `ml`: its slots hold values, whereas a raw f64 struct field boxes afresh).
pub fn xa_air_h2l_vs_reuse_p(tag: Val, root: Val, ml: Val) -> Val {
    ((tag == "R") && (!(xa_sb_get_val(concat("P|", root), ml)).is_none()))
}

/// Result of a dominating length read of `root` that a polymorphic `len` read may stand down for: any typed
/// family's read, which verified its kind and returned the same element count `len` would. The reverse never
/// holds, so a typed read only ever reuses its own kind's key.
pub fn xa_air_h2l_vs_gen_prev(root: Val, kts: Val, avail: Val) -> Val {
    if kts.is_none() {
        None
    } else {
        let v = xa_sb_get_val(xa_air_h2l_vs_key(concat("N", head(kts)), root, None), avail);
        if v.is_none() {
            xa_air_h2l_vs_gen_prev(root, tail(kts), avail)
        } else {
            v
        }
    }
}

pub fn xa_air_h2l_vs_insts(insts: Val, i: Val, n: Val, subst: Val, valtbl: Val, blocks: Val, data_map: Val, cse_ok: Val, avail: Val, ml: Val, plain: Val, vne: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(vec![avail, ml, plain], acc)
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let d = xa_air_h2l_vs_desc(op, ins, subst, valtbl, blocks);
        if d.is_none() {
            let vl = if (al_truthy(&(cse_ok)) && (vne.len() > 0)) {
                xa_air_h2l_vs_vload_slot(ins, subst)
            } else {
                None
            };
            let fwd = (if vl.is_none() { None } else { xa_air_h2l_vs_vne_get(head(vl), tail(vl), vne) });
            if (!fwd.is_none()) {
                xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, avail, ml, plain, vne, vec![
                    xa_sb_put(head(head(xa_air_inst_dsts(ins))), fwd, acc[0]),
                    acc[1],
                    acc[2],
                    acc[3],
                    acc[4],
                    acc[5],
                    acc[6]
                ])
            } else {
                let lenof = acc[2];
                let ct = if (lenof.len() == 0) {
                    None
                } else {
                    xa_air_h2l_vs_cmp_truth(op, ins, valtbl, blocks, lenof, ml)
                };
                let dsts = xa_air_inst_dsts(ins);
                let args = xa_air_inst_args(ins);
                let is_const_vec = (
                    (op == "h.const") &&
                    (
                        pairp(dsts) &&
                        (
                            tail(dsts).is_none() &&
                            (
                                pairp(args) &&
                                (
                                    al_eq(xa_air_v_op_tag(head(args)), sym("imm-data")) &&
                                    (xa_sb_get_val(xa_air_v_op_arg1(head(args)).to_string(), data_map) == "vec")
                                )
                            )
                        )
                    )
                );
                let nplain = (if al_truthy(&(is_const_vec)) { xa_sb_put(head(head(dsts)), true, plain) } else { plain });
                let nvne = if ((vne.len() > 0) && al_truthy(&(xa_air_h2l_vs_call_clobbers_p(ins)))) {
                    HashMap::new()
                } else {
                    vne
                };
                let dr = (if (nplain.len() == 0) { None } else { xa_air_h2l_vs_dyn_vec_root(ins, subst) });
                let pi = if ((!dr.is_none()) && al_truthy(&(xa_sb_has_p(dr, nplain)))) {
                    xa_sb_put(head(head(dsts)), true, acc[4])
                } else {
                    acc[4]
                };
                let nacc = if (ct.is_none() && al_eq(pi, acc[4])) {
                    acc
                } else {
                    vec![
                        acc[0],
                        acc[1],
                        acc[2],
                        (if ct.is_none() { acc[3] } else { xa_sb_put(head(head(dsts)), ct, acc[3]) }),
                        pi,
                        acc[5],
                        acc[6]
                    ]
                };
                xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, avail, ml, nplain, nvne, nacc)
            }
        } else {
            let tag = nth(0, d);
            let root = nth(1, d);
            let k = nth(2, d);
            let kt = xa_air_h2l_vs_tag_kt(tag);
            let dst = head(head(xa_air_inst_dsts(ins)));
            let key = xa_air_h2l_vs_key(tag, root, k);
            let fwd = if (al_truthy(&(cse_ok)) && ((tag == "R") || (tag == "A"))) {
                xa_air_h2l_vs_vne_get(root, k, vne)
            } else {
                None
            };
            let prev = (if (!fwd.is_none()) { fwd } else { (if ((!al_truthy(&(cse_ok))) ||
                (tag == "V") ||
                (tag == "A") ||
                (tag == "T") ||
                (tag == "G") ||
                ((tag == "R") && (!(al_truthy(&(xa_air_h2l_vs_reuse_p(tag, root, ml))))))) { None } else { (if (!(xa_sb_get_val(key, avail)).is_none()) { xa_sb_get_val(key, avail) } else { (if (tag == "Ngen") { xa_air_h2l_vs_gen_prev(root, xa_air_h2l_vs_kind_tags(), avail) } else { None }) }) }) });
            let lenof = (if kt.is_none() { acc[2] } else { xa_sb_put(dst, cons(root, kt), acc[2]) });
            let pi = if ((!(tag == "V")) && al_truthy(&(xa_sb_has_p(root, plain)))) {
                xa_sb_put(dst, true, acc[4])
            } else {
                acc[4]
            };
            if (tag == "V") {
                let vargs = xa_air_inst_args(ins);
                let ev = if (al_truthy(&(cse_ok)) && (k <= 12)) {
                    xa_air_h2l_vs_vn_args(vargs, subst, acc[0], None)
                } else {
                    None
                };
                let nvne = (if ev.is_none() { vne } else { xa_sb_put(root, ev, vne) });
                xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, avail, xa_sb_put(
                    concat("P|", root),
                    1,
                    xa_air_h2l_vs_set_exact(root, "vec", k, xa_air_h2l_vs_raise(root, k, ml))
                ), xa_sb_put(root, true, plain), nvne, acc)
            } else if (!prev.is_none()) {
                xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, avail, ml, plain, vne, vec![xa_sb_put(dst, prev, acc[0]), acc[1], lenof, acc[3], pi, acc[5], acc[6]])
            } else if (!kt.is_none()) {
                let ex = if (kt == "gen") {
                    xa_air_h2l_vs_exact_any_kind(root, ml)
                } else {
                    xa_air_h2l_vs_exact_get(root, kt, ml)
                };
                let lenk = (if ex.is_none() { acc[5] } else { xa_sb_put(dst, ex, acc[5]) });
                xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, (if al_truthy(&(cse_ok)) { xa_sb_put(key, dst, avail) } else { avail }), ml, plain, vne, vec![acc[0], acc[1], lenof, acc[3], pi, lenk, acc[6]])
            } else if (tag == "G") {
                let ex = xa_air_h2l_vs_exact_any_kind(root, ml);
                let nk = (if ex.is_none() { None } else { al_wrap((ex + k)) });
                let ok = ((!nk.is_none()) && (nk >= 0));
                let inb = (if al_truthy(&(ok)) { xa_sb_put(dst, true, acc[1]) } else { acc[1] });
                let negk = (if al_truthy(&(ok)) { xa_sb_put(dst, nk, acc[6]) } else { acc[6] });
                xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, avail, ml, plain, vne, vec![acc[0], inb, lenof, acc[3], pi, acc[5], negk])
            } else {
                let akey = concat("A|", root);
                let h0 = xa_sb_get_val(root, ml);
                let h1 = xa_sb_get_val(akey, ml);
                let have = (if h1.is_none() { h0 } else { (if h0.is_none() { h1 } else { (if (h1 > h0) { h1 } else { h0 }) }) });
                let inb = (if ((!have.is_none()) && (have > k)) { xa_sb_put(dst, true, acc[1]) } else { acc[1] });
                xa_air_h2l_vs_insts(insts, al_wrap((i + 1)), n, subst, valtbl, blocks, data_map, cse_ok, if (al_truthy(&(cse_ok)) && al_truthy(&(xa_air_h2l_vs_reuse_p(tag, root, ml)))) {
                    xa_sb_put(key, dst, avail)
                } else {
                    avail
                }, xa_air_h2l_vs_raise((if (tag == "A") { akey } else { root }), al_wrap((k + 1)), ml), plain, vne, vec![acc[0], inb, lenof, acc[3], pi, acc[5], acc[6]])
            }
        }
    }
}

/// Walk the reachable blocks in reverse postorder, starting each from the facts at the end of its immediate dominator
/// plus its single-predecessor edge facts (the entry block starts empty). Returns `acc`.
pub fn xa_air_h2l_vs_walk(rpo: Val, blocks: Val, idom: Val, preds_m: Val, subst: Val, valtbl: Val, data_map: Val, cse_ok: Val, ends: Val, acc: Val) -> Val {
    if rpo.is_none() {
        acc
    } else {
        let b = head(rpo);
        let d = (if (b == 0) { None } else { xa_sb_get_val(b, idom) });
        let base = (if d.is_none() { None } else { xa_sb_get_val(d, ends) });
        let avail0 = (if base.is_none() { HashMap::new() } else { nth(0, base) });
        let ml0 = (if base.is_none() { HashMap::new() } else { nth(1, base) });
        let plain0 = (if base.is_none() { HashMap::new() } else { nth(2, base) });
        let ps = (if base.is_none() { None } else { xa_sb_get_val(b, preds_m) });
        let single_p = (pairp(ps) && (tail(ps).is_none() && (head(ps) == d)));
        let ml1 = if al_truthy(&(single_p)) {
            xa_air_h2l_vs_edge_fact(d, b, blocks, valtbl, acc[2], ml0)
        } else {
            ml0
        };
        let plain1 = if al_truthy(&(single_p)) {
            xa_air_h2l_vs_edge_plain(d, b, blocks, subst, valtbl, plain0)
        } else {
            plain0
        };
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        let r = xa_air_h2l_vs_insts(insts, 0, insts.len(), subst, valtbl, blocks, data_map, cse_ok, avail0, ml1, plain1, HashMap::new(), acc);
        xa_air_h2l_vs_walk(tail(rpo), blocks, idom, preds_m, subst, valtbl, data_map, cse_ok, xa_sb_put(b, head(r), ends), tail(r))
    }
}

/// Vector shape facts of a region-free AIR-H function: `(cse . vs)` where `cse` maps each skipped read's result to the
/// reused one (merged into the substitution map) and `vs` is the 9-slot H->L state vector
/// `(vec skip inb hdr-cur hdr-ends idom cmpk edge-hdrs fuse plain-insts)`; nil when the function has no vector reads.
pub fn xa_air_h2l_vs_analyze(fn_: Val, subst: Val, valtbl: Val, data_map: Val, cls: Val) -> Val {
    if al_eq(cls, sym("none")) {
        None
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let cr = xa_air_opt_blks_pri(blocks, xa_air_fn_blkidx(fn_));
        let preds_m = nth(0, cr);
        let idom = nth(2, cr);
        let acc = xa_air_h2l_vs_walk(nth(1, cr), blocks, idom, preds_m, subst, valtbl, data_map, al_eq(cls, sym("ok")), HashMap::new(), vec![
            HashMap::new(),
            HashMap::new(),
            HashMap::new(),
            HashMap::new(),
            HashMap::new(),
            HashMap::new(),
            HashMap::new()
        ]);
        let cse = acc[0];
        cons(
            cse,
            vec![
                cse,
                acc[1],
                HashMap::new(),
                HashMap::new(),
                idom,
                acc[3],
                HashMap::new(),
                HashMap::new(),
                acc[4],
                acc[5],
                acc[6]
            ]
        )
    }
}

/// True when vector read `dst` operates on a value proven to be a plain subtag-104 boxed vector.
pub fn xa_air_h2l_vs_plain_p(dst: Val, st: Val) -> Val {
    let vs = xa_air_h2l_st_vs(st);
    if (!vs.is_none()) {
        (if (!dst.is_none()) { xa_sb_has_p(dst, vs[8]) } else { None })
    } else {
        None
    }
}

/// Published header subtag of vector root `v-op` visible in the current block, or nil.
pub fn xa_air_h2l_vs_hdr_get(v_op: Val, st: Val) -> Val {
    let vs = xa_air_h2l_st_vs(st);
    if (vs.is_none() || (!(al_eq(xa_air_v_op_tag(v_op), sym("var"))))) {
        None
    } else {
        xa_sb_get_val(xa_air_v_op_arg1(v_op), vs[2])
    }
}

/// Header subtag of known vector `v-op`: the published subtag, else a fresh header load and mask whose subtag is
/// published for the reads this one dominates (only the masked subtag, so the full header word never stays live
/// across later safepoints). Returns `(sub . st)`.
pub fn xa_air_h2l_vs_hdr(v_op: Val, st: Val) -> Val {
    let hit = xa_air_h2l_vs_hdr_get(v_op, st);
    if (!hit.is_none()) {
        cons(hit, st)
    } else {
        let hdrr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], v_op, vec![sym("imm-i"), -5]], st);
        let subr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(hdrr)], vec![sym("imm-i"), 248]], tail(hdrr));
        let vs = xa_air_h2l_st_vs(tail(subr));
        cons(
            head(subr),
            if (vs.is_none() || (!(al_eq(xa_air_v_op_tag(v_op), sym("var"))))) {
                tail(subr)
            } else {
                xa_air_h2l_st_set_vs(tail(subr), xa_air_h2l_vs_with(vs, 2, xa_sb_put(xa_air_v_op_arg1(v_op), head(subr), vs[2])))
            }
        )
    }
}

/// Exact constant length a dominating fact proved for the vector whose length read produced `dst`, else nil:
/// the length folds to that constant instead of reloading the header count.
pub fn xa_air_h2l_vs_len_known(dst: Val, st: Val) -> Val {
    let vs = xa_air_h2l_st_vs(st);
    if (vs.is_none() || dst.is_none()) {
        None
    } else {
        xa_sb_get_val(dst, vs[9])
    }
}

/// Non-negative index a negative constant index normalized to (`E + k` for a value of proven exact length
/// `E`), else nil: the read lowers as that constant index, with no runtime index resolution.
pub fn xa_air_h2l_vs_negk(dst: Val, st: Val) -> Val {
    let vs = xa_air_h2l_st_vs(st);
    if (vs.is_none() || dst.is_none()) {
        None
    } else {
        xa_sb_get_val(dst, vs[10])
    }
}

/// True when element read `dst` was proven in bounds of the plain-vector length.
pub fn xa_air_h2l_vs_inb_p(dst: Val, st: Val) -> Val {
    let vs = xa_air_h2l_st_vs(st);
    if (!vs.is_none()) {
        (if (!dst.is_none()) { xa_sb_has_p(dst, vs[1]) } else { None })
    } else {
        None
    }
}

/// Skip a read replaced by a dominating one, fold a decided length comparison ('t / 'f), or lower normally (nil).
// local
fn xa_air_h2l_vs_action(dsts: Val, vs: Val) -> Val {
    if ((!vs.is_none()) && pairp(dsts) && tail(dsts).is_none()) {
        let dst = head(head(dsts));
        if al_truthy(&(xa_sb_has_p(dst, vs[0]))) {
            sym("skip")
        } else {
            xa_sb_get_val(dst, vs[5])
        }
    } else {
        None
    }
}

/// Start lowering block `b`: the published headers are those at the end of its immediate dominator when that block
/// was already lowered (blocks lower in index order), else none; plus the subtag a fused vector test published for its
/// true edge into `b` (`xa-air-h2l-emit-is-br`).
pub fn xa_air_h2l_vs_enter(b: Val, st: Val) -> Val {
    let vs = xa_air_h2l_st_vs(st);
    if vs.is_none() {
        st
    } else {
        let d = (if (b == 0) { None } else { xa_sb_get_val(b, vs[4]) });
        let cur0 = (if d.is_none() { None } else { xa_sb_get_val(d, vs[3]) });
        let cur1 = (if cur0.is_none() { HashMap::new() } else { cur0 });
        let eh = xa_sb_get_val(b, vs[6]);
        xa_air_h2l_st_set_vs(st, xa_air_h2l_vs_with(vs, 2, (if eh.is_none() { cur1 } else { xa_sb_put(head(eh), tail(eh), cur1) })))
    }
}

/// Blocks whose `br` terminator only tests the vector-family `h.is` the block computes last: block index ->
/// `(cvar x-op subtags t-name f-name t-idx src)`. The test result has no other use, neither target takes arguments, and the
/// true target has no other predecessor (nor an instruction operand naming it), so the subtag the fused test loads
/// dominates that target (`xa-air-h2l-emit-is-br`).
pub fn xa_air_h2l_fuse_blocks(blocks: Val, nb: Val, blkidx: Val, emap: Val, irefs: Val) -> Val {
    let cands = xa_air_h2l_fuse_cands(blocks, 0, nb, blkidx, emap, irefs, HashMap::new());
    if (cands.len() == 0) {
        cands
    } else {
        let ks = map_keys(cands);
        let uses = xa_air_h2l_fuse_uses(blocks, 0, nb, xa_air_h2l_fuse_cvars(ks, cands, HashMap::new()), HashMap::new());
        xa_air_h2l_fuse_keep(ks, cands, uses, HashMap::new())
    }
}

/// Collect `xa-air-h2l-fuse-cand` entries of blocks `b..nb-1` into `acc`.
pub fn xa_air_h2l_fuse_cands(blocks: Val, b: Val, nb: Val, blkidx: Val, emap: Val, irefs: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let c = xa_air_h2l_fuse_cand(al_vec_ref(blocks, b), blkidx, emap, irefs);
        xa_air_h2l_fuse_cands(blocks, al_wrap((b + 1)), nb, blkidx, emap, irefs, (if c.is_none() { acc } else { xa_sb_put(b, c, acc) }))
    }
}

/// Fusion entry of one block (see `xa-air-h2l-fuse-blocks`; the single-use check comes later), else nil.
pub fn xa_air_h2l_fuse_cand(blk: Val, blkidx: Val, emap: Val, irefs: Val) -> Val {
    let term = xa_air_blk_term(blk);
    let insts = xa_air_blk_insts(blk);
    let n = insts.len();
    let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
    if (term.is_none() ||
        (n == 0) ||
        (!(xa_air_term_op(term).to_string() == "br")) ||
        (!(xa_list_len(targs) == 3))) {
        None
    } else {
        let cop = nth(0, targs);
        let tref = nth(1, targs);
        let fref = nth(2, targs);
        let ins = al_vec_ref(insts, al_wrap((n - 1)));
        let dsts = xa_air_inst_dsts(ins);
        let iargs = xa_air_inst_args(ins);
        let kd = if ((xa_list_len(iargs) == 2) && al_eq(xa_air_v_op_tag(nth(0, iargs)), sym("imm-kind"))) {
            (xa_air_v_op_arg1(nth(0, iargs))).to_string()
        } else {
            None
        };
        if (al_eq(xa_air_v_op_tag(cop), sym("var")) &&
            al_eq(xa_air_v_op_tag(tref), sym("blk-ref")) &&
            al_eq(xa_air_v_op_tag(fref), sym("blk-ref")) &&
            (nth(2, tref)).is_none() &&
            (nth(2, fref)).is_none() &&
            (!(nth(1, tref) == nth(1, fref))) &&
            pairp(dsts) &&
            tail(dsts).is_none() &&
            (head(head(dsts)) == xa_air_v_op_arg1(cop)) &&
            (xa_air_inst_op(ins).to_string() == "h.is") &&
            (!kd.is_none()) &&
            al_truthy(&(xa_air_h2l_mp_vec_fam_p(kd))) &&
            al_eq(xa_air_v_op_tag(nth(1, iargs)), sym("var")) &&
            al_truthy(&({
                let edges = emap.get(nth(1, tref));
                (pairp(edges) && tail(edges).is_none())
            })) &&
            (xa_sb_get_val(nth(1, tref), irefs)).is_none() &&
            al_truthy(&(xa_sb_has_p(nth(1, tref), blkidx)))) {
            vec![
                xa_air_v_op_arg1(cop),
                nth(1, iargs),
                tail(xa_air_h2l_kind_spec(kd)),
                nth(1, tref),
                nth(1, fref),
                xa_sb_get_val(nth(1, tref), blkidx),
                xa_air_inst_src(ins)
            ]
        } else {
            None
        }
    }
}

/// Set of the candidates' test result names.
pub fn xa_air_h2l_fuse_cvars(ks: Val, cands: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_air_h2l_fuse_cvars(tail(ks), cands, xa_sb_put(head(xa_sb_get_val(head(ks), cands)), true, acc))
    }
}

/// Count the operand uses of the names in `cset` across every instruction and terminator of blocks `b..nb-1`.
pub fn xa_air_h2l_fuse_uses(blocks: Val, b: Val, nb: Val, cset: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let a1 = xa_air_h2l_fuse_uses_insts(insts, 0, insts.len(), cset, acc);
        xa_air_h2l_fuse_uses(blocks, al_wrap((b + 1)), nb, cset, (if term.is_none() { a1 } else { xa_air_h2l_fuse_count_ops(xa_air_term_args(term), cset, a1) }))
    }
}

/// Count candidate uses in the operands of instructions `i..n-1`.
pub fn xa_air_h2l_fuse_uses_insts(insts: Val, i: Val, n: Val, cset: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_h2l_fuse_uses_insts(insts, al_wrap((i + 1)), n, cset, xa_air_h2l_fuse_count_ops(xa_air_inst_args(al_vec_ref(insts, i)), cset, acc))
    }
}

/// Count candidate `var` operands, including those inside `blk-ref` argument lists and `sw-arm` groups.
pub fn xa_air_h2l_fuse_count_ops(ops: Val, cset: Val, acc: Val) -> Val {
    if ops.is_none() {
        acc
    } else {
        let o = head(ops);
        if (!pairp(o)) {
            xa_air_h2l_fuse_count_ops(tail(ops), cset, acc)
        } else if al_eq(head(o), sym("var")) {
            let nm = nth(1, o);
            xa_air_h2l_fuse_count_ops(tail(ops), cset, if al_truthy(&(xa_sb_has_p(nm, cset))) {
                xa_sb_put(
                    nm,
                    al_wrap((1 + (if al_truthy(&(xa_sb_has_p(nm, acc))) { xa_sb_get_val(nm, acc) } else { 0 }))),
                    acc
                )
            } else {
                acc
            })
        } else if al_eq(head(o), sym("blk-ref")) {
            xa_air_h2l_fuse_count_ops(xa_append_fast(nth(2, o), tail(ops)), cset, acc)
        } else if al_eq(head(o), sym("sw-arm")) {
            xa_air_h2l_fuse_count_ops(cons(nth(2, o), tail(ops)), cset, acc)
        } else {
            xa_air_h2l_fuse_count_ops(tail(ops), cset, acc)
        }
    }
}

/// Keep the candidates whose test result is used exactly once (by their own `br`).
pub fn xa_air_h2l_fuse_keep(ks: Val, cands: Val, uses: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let c = xa_sb_get_val(head(ks), cands);
        xa_air_h2l_fuse_keep(tail(ks), cands, uses, (if (xa_sb_get_val(head(c), uses) == 1) { xa_sb_put(head(ks), c, acc) } else { acc }))
    }
}

/// Lower a fused vector-family test and `br` (`xa-air-h2l-fuse-blocks` entry `fz`) into tag-5 and header-subtag
/// branches straight to the targets, publishing the loaded subtag for the true target, whose only predecessor this
/// test is: its first vector read reuses the subtag instead of reloading the header.
pub fn xa_air_h2l_emit_is_br(fz: Val, st: Val) -> Val {
    let x_op = xa_air_h2l_subst_op(nth(1, fz), xa_air_h2l_st_subst(st));
    let subtags = nth(2, fz);
    let tblk = nth(3, fz);
    let fblk = nth(4, fz);
    let src = nth(6, fz);
    let st0 = xa_air_h2l_st_set_src(st, src);
    let wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x_op], st0);
    let tr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(wr)], vec![sym("imm-i"), 7]], tail(wr));
    let t5r = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), head(tr)], vec![sym("imm-i"), 5]], tail(tr));
    let brh = xa_air_h2l_fresh_blk(tail(t5r));
    let hblk = head(brh);
    let st1 = {
        let __th_1 = tail(brh);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(t5r), hblk, None, fblk, None, src), __th_1);
        xa_air_h2l_open_blk(hblk, None, None, __th_2)
    };
    let hr = xa_air_h2l_emit_fresh("i64", "l.load", vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), -5]], st1);
    let sr = xa_air_h2l_emit_fresh("i64", "l.and", vec![vec![sym("var"), head(hr)], vec![sym("imm-i"), 248]], tail(hr));
    let st2 = xa_air_h2l_emit_subtag_br(head(sr), subtags, tblk, fblk, src, tail(sr));
    let vs = xa_air_h2l_st_vs(st2);
    if (vs.is_none() || (!(al_eq(xa_air_v_op_tag(x_op), sym("var"))))) {
        st2
    } else {
        xa_air_h2l_st_set_vs(st2, xa_air_h2l_vs_with(vs, 6, xa_sb_put(nth(5, fz), cons(xa_air_v_op_arg1(x_op), head(sr)), vs[6])))
    }
}

/// Branch on masked subtag `subv`: each listed subtag jumps to `tblk`, and a mismatch of the last one to `fblk`.
pub fn xa_air_h2l_emit_subtag_br(subv: Val, subtags: Val, tblk: Val, fblk: Val, src: Val, st: Val) -> Val {
    let cr = xa_air_h2l_emit_fresh("b1", "l.eq", vec![vec![sym("var"), subv], vec![sym("imm-i"), head(subtags)]], st);
    if tail(subtags).is_none() {
        xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), tblk, None, fblk, None, src), tail(cr))
    } else {
        let brn = xa_air_h2l_fresh_blk(tail(cr));
        let __th_1 = tail(brn);
        let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), tblk, None, head(brn), None, src), __th_1);
        let __th_3 = xa_air_h2l_open_blk(head(brn), None, None, __th_2);
        xa_air_h2l_emit_subtag_br(subv, tail(subtags), tblk, fblk, src, __th_3)
    }
}

/// Copy of the 9-slot vector shape state `vs` with slot `i` replaced by `v`.
pub fn xa_air_h2l_vs_with(vs: Val, i: Val, v: Val) -> Val {
    vec![
        (if (i == 0) { v } else { vs[0] }),
        (if (i == 1) { v } else { vs[1] }),
        (if (i == 2) { v } else { vs[2] }),
        (if (i == 3) { v } else { vs[3] }),
        (if (i == 4) { v } else { vs[4] }),
        (if (i == 5) { v } else { vs[5] }),
        (if (i == 6) { v } else { vs[6] }),
        (if (i == 7) { v } else { vs[7] }),
        (if (i == 8) { v } else { vs[8] }),
        (if (i == 9) { v } else { vs[9] }),
        (if (i == 10) { v } else { vs[10] })
    ]
}

/// Add each skipped read's `result -> reused result` pair to the refine/check substitution map.
pub fn xa_air_h2l_vs_merge_subst(ks: Val, cse: Val, subst: Val) -> Val {
    if ks.is_none() {
        subst
    } else {
        xa_air_h2l_vs_merge_subst(tail(ks), cse, xa_sb_put(head(ks), xa_sb_get_val(head(ks), cse), subst))
    }
}

/// Finish lowering block `b`: remember its published headers for the blocks it dominates.
pub fn xa_air_h2l_vs_leave(b: Val, st: Val) -> Val {
    let vs = xa_air_h2l_st_vs(st);
    if vs.is_none() {
        st
    } else {
        xa_air_h2l_st_set_vs(st, xa_air_h2l_vs_with(vs, 3, xa_sb_put(b, vs[2], vs[3])))
    }
}

/// Legalize one AIR-H function into AIR-L using module data kinds: seed kinds/substs, compute f64 box
/// elision, lower all blocks, and rebuild indices.
pub fn xa_air_h2l_fn_with_data(fn_: Val, data_map: Val) -> Val {
    let fparams = xa_air_fn_params(fn_);
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let valtbl = xa_air_fn_valtbl(fn_);
    let blkidx = xa_air_fn_blkidx(fn_);
    let sr = xa_air_h2l_seed_blks(blocks, 0, nb, HashMap::new(), xa_air_h2l_seed_params(fparams, HashMap::new()), None, HashMap::new(), data_map);
    let meta = xa_air_h2l_scan_meta(blocks, 0, nb, head(sr), valtbl, HashMap::new(), None, None, sym("none"));
    let escan = head(meta);
    let kmap1 = xa_air_h2l_prop_multi_pred(blocks, nb, escan, xa_air_h2l_prop_single_pred(blocks, 1, nb, head(escan), tail(escan), nth(1, sr)));
    let has_reg = nth(1, meta);
    let vsr = if (al_truthy(&(has_reg)) || (tail(escan).len() > 0)) {
        None
    } else {
        xa_air_h2l_vs_analyze(fn_, head(sr), valtbl, data_map, nth(2, meta))
    };
    let subst0 = if vsr.is_none() {
        head(sr)
    } else {
        xa_air_h2l_vs_merge_subst(map_keys(head(vsr)), head(vsr), head(sr))
    };
    let fsel = if al_truthy(&(has_reg)) {
        vec![HashMap::new(), HashMap::new(), None]
    } else {
        xa_air_h2l_fp_select(blocks, nb, escan, kmap1, subst0, valtbl)
    };
    let conv0 = head(fsel);
    let bpm = nth(2, fsel);
    let finfo = xa_air_h2l_f64_sites(reverse(nth(2, sr)), valtbl, blocks, subst0, kmap1, HashMap::new(), None, HashMap::new());
    let pbox = nth(2, finfo);
    let elide_m = xa_air_h2l_f64_elide_set(blocks, nb, valtbl, subst0, kmap1, conv0, bpm, finfo);
    let st0a = xa_air_h2l_st_set_elidebox(xa_air_h2l_st_set_kinds(xa_air_h2l_mk_st(xa_air_h2l_reserve_params(fparams, valtbl), blkidx, subst0), kmap1, data_map), elide_m);
    let lc = nth(3, sr);
    let st0l = xa_air_h2l_st_set_localf(st0a, (if (lc.len() == 0) { lc } else { xa_air_h2l_localf_prune(blocks, 0, nb, lc) }));
    let st0v = if vsr.is_none() {
        st0l
    } else {
        xa_air_h2l_st_set_vs(st0l, xa_air_h2l_vs_with(tail(vsr), 7, xa_air_h2l_fuse_blocks(blocks, nb, blkidx, head(escan), tail(escan))))
    };
    let st0b = (if al_truthy(&(has_reg)) { xa_air_h2l_st_set_traptype(st0v, sym("no-share")) } else { st0v });
    let fpn = if (conv0.len() == 0) {
        None
    } else {
        xa_air_h2l_fp_names(map_keys(conv0), nth(1, fsel), HashMap::new(), HashMap::new(), st0b)
    };
    let fp = (if fpn.is_none() { None } else { vec![head(head(fpn)), tail(head(fpn)), bpm] });
    let st0 = (if fpn.is_none() { st0b } else { tail(fpn) });
    let seed = (if (pbox.len() == 0) { (if fp.is_none() { HashMap::new() } else { nth(1, fp) }) } else { (if fp.is_none() { pbox } else { xa_air_h2l_merge_maps(map_keys(pbox), pbox, nth(1, fp)) }) });
    let st1 = xa_air_h2l_blks_loop(blocks, 0, nb, valtbl, fp, seed, st0);
    let tt = xa_air_h2l_st_traptype(st1);
    let st2 = (if pairp(tt) { xa_air_h2l_emit_shared_trap_blks(tt, st1) } else { st1 });
    let raw_blks = reverse(xa_air_h2l_st_fblks(st2));
    let bi = xa_air_l_build_blks_loop(raw_blks, 0, None, None, None, HashMap::new(), None, 0, HashMap::new());
    xa_air_mk_fn(
        xa_air_fn_name(fn_),
        fparams,
        xa_air_fn_rets(fn_),
        xa_air_fn_effects(fn_),
        xa_air_fn_caps(fn_),
        xa_air_list_to_vec(nth(0, bi)),
        nth(1, bi),
        nth(2, bi),
        nth(3, bi),
        xa_air_fn_attrs(fn_)
    )
}

/// Legalize a standalone AIR-H function into AIR-L with an empty module data-kind map.
pub fn xa_air_h2l_fn(fn_: Val) -> Val {
    xa_air_h2l_fn_with_data(fn_, HashMap::new())
}

/// Legalize every function in a module from AIR-H to AIR-L in order.
pub fn xa_air_h2l_fns_loop(fns: Val, data_map: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_h2l_fns_loop(tail(fns), data_map, cons(xa_air_h2l_fn_with_data(head(fns), data_map), acc))
    }
}

/// Legalize an entire AIR-H module into AIR-L and recompute exact interprocedural effect summaries on the
/// lowered functions.
pub fn xa_air_h2l_mod(hmod: Val) -> Val {
    let data_map = xa_air_h2l_build_data_kinds(xa_air_mod_data(hmod), HashMap::new());
    let fns1 = xa_air_h2l_fns_loop(xa_air_mod_funcs(hmod), data_map, None);
    let priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(hmod), "privileged");
    let fns = xa_air_l_fix_effects_opts(fns1, priv_p);
    xa_air_ok(xa_air_mk_mod(xa_air_mod_name(hmod), xa_air_mod_data(hmod), fns, xa_air_mod_attrs(hmod)))
}

/// Public API: lower module forms to AIR-H, verify, legalize to AIR-L, and verify the resulting AIR-L module.
pub fn xa_air_lower_to_l_mod_forms(mod_name: Val, forms: Val, top_fn_name: Val) -> Val {
    let hr = xa_air_lower_mod_forms(mod_name, forms, top_fn_name);
    if al_truthy(&(xa_air_err_p(hr))) {
        hr
    } else {
        let hmod = tail(hr);
        let priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(hmod), "privileged");
        let vr1 = xa_air_verify_mod_opts(hmod, priv_p);
        if head(vr1).is_none() {
            xa_air_err(xa_air_l_join_errs(nth(1, vr1), ""))
        } else {
            let lr = xa_air_h2l_mod(hmod);
            if al_truthy(&(xa_air_err_p(lr))) {
                lr
            } else {
                let lmod = tail(lr);
                let vr2 = xa_air_verify_mod_opts(lmod, priv_p);
                if head(vr2).is_none() {
                    xa_air_err(xa_air_l_join_errs(nth(1, vr2), ""))
                } else {
                    xa_air_ok(lmod)
                }
            }
        }
    }
}

/// Public API: lower module forms to verified AIR-L using the default `xa_main` entry function name.
pub fn xa_air_lower_to_l_forms(mod_name: Val, forms: Val) -> Val {
    xa_air_lower_to_l_mod_forms(mod_name, forms, "xa_main")
}

/// Public API: parse an ALIEN source string, lower and verify to AIR-L, and pretty-print as AIR text.
pub fn xa_air_lower_to_l_text(mod_name: Val, src: Val) -> Val {
    if (!stringp(src)) {
        xa_air_err("air-lower: expected string source")
    } else {
        let forms = xa_std_parse_lisp(src);
        let lr = xa_air_lower_to_l_forms(mod_name, forms);
        if al_truthy(&(xa_air_err_p(lr))) {
            lr
        } else {
            xa_air_ok(xa_air_print_mod(tail(lr)))
        }
    }
}

/// Test TC `sandbox` == 2, the Tier-1 mode in which AOT code runs for a host closure handed to `xa-jit-sandbox`;
/// no sandbox holds `ffi`, so foreign code must not run there. Returns `(b1-var . st)`.
pub fn xa_air_l_emit_sb2_test(st: Val) -> Val {
    let sr = xa_air_l_emit1("sbm", "i64", "l.tc.load", vec![vec![sym("imm-type"), "i64"], vec![sym("imm-sym"), "sandbox"]], st);
    xa_air_l_emit1("sbc", "b1", "l.eq", vec![vec![sym("var"), head(sr)], vec![sym("imm-i"), 2]], tail(sr))
}

/// Emit the Tier-1 gate ahead of an `extern-c` call or an `ffi-callback` address: under a Tier-1 sandbox a cold block
/// traps "Capability violation" (trap kind `cap`). The normal path is one TC load, a compare and a not-taken branch;
/// returns the state positioned in the passing block.
pub fn xa_air_l_emit_ffi_sb_gate(st: Val) -> Val {
    let cr = xa_air_l_emit_sb2_test(st);
    let bt = xa_air_l_fresh_blk("sbt_", tail(cr));
    let bo = xa_air_l_fresh_blk("sbo_", tail(bt));
    let __th_1 = tail(bo);
    let __th_2 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(cr), head(bt), head(bo)), __th_1);
    let __th_3 = xa_air_l_open_blk(head(bt), None, vec!["cold"], __th_2);
    let __th_4 = xa_air_l_close_blk(xa_air_mk_term("trap", vec![vec![sym("imm-sym"), "cap"]], None, None), __th_3);
    xa_air_l_open_blk(head(bo), None, None, __th_4)
}

/// Under a Tier-1 sandbox, branch to block `b-tier1` (an inline FFI op's cold `call.rt` path, whose runtime entry gate
/// raises "Capability violation"); returns the state positioned in a fresh fall-through block.
pub fn xa_air_l_emit_sb2_br(b_tier1: Val, st: Val) -> Val {
    let cr = xa_air_l_emit_sb2_test(st);
    let bo = xa_air_l_fresh_blk("sbo_", tail(cr));
    let __th_1 = tail(bo);
    let __th_2 = xa_air_l_close_blk(xa_air_l_emit_br_plain(head(cr), b_tier1, head(bo)), __th_1);
    xa_air_l_open_blk(head(bo), None, None, __th_2)
}

