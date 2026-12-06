// [Alien pure view (rust) | 889 fns, 0 structs | 0 effectful]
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

/// List of strings used in compiler-analysis symbol and binding passes.
pub type XaCompAnaStrList = Vec<String>;

/// Pair of strings used in compiler-analysis rename and alias maps.
pub type XaCompAnaStrPair = (String, String);

/// Generic list of `(a . b)` pairs for compiler-analysis association tables.
pub type XaCompAnaPairList<A, B> = Vec<(A, B)>;

/// Constructs the 26-field compiler module state (hot/cold code streams, label counter, and 23-slot metadata vector).
pub fn make_xa_cmod(xcmcode: Val, xcmcold: Val, xcmid: Val, xcmfuns: Val, xcmfunord: Val, xcmglobs: Val, xcmglobord: Val, xcmtops: Val, xcmlams: Val, xcmsyms: Val, xcmsymord: Val, xcmstrs: Val, xcmstrord: Val, xcmbigs: Val, xcmbigord: Val, xcmquos: Val, xcmdata: Val, xcminline: Val, xcmlocals: Val, xcmexports: Val, xcmfixparams: Val, xcmprof: Val, xcmobjpfx: Val, xcmpure: Val, xcmo2: Val, xcmqlbls: Val) -> Val {
    cons(
        xcmcode,
        cons(
            xcmcold,
            cons(
                xcmid,
                vec![
                    xcmfuns,
                    xcmfunord,
                    xcmglobs,
                    xcmglobord,
                    xcmtops,
                    xcmlams,
                    xcmsyms,
                    xcmsymord,
                    xcmstrs,
                    xcmstrord,
                    xcmbigs,
                    xcmbigord,
                    xcmquos,
                    xcmdata,
                    xcminline,
                    xcmlocals,
                    xcmexports,
                    xcmfixparams,
                    xcmprof,
                    xcmobjpfx,
                    xcmpure,
                    xcmo2,
                    xcmqlbls
                ]
            )
        )
    )
}

/// Functionally replaces the 23-slot metadata vector of an xa-cmod while keeping its hot/cold code lists and id counter.
pub fn xa_cmod_with_v(mod_: Val, nv: Val) -> Val {
    let r1 = tail(mod_);
    let r2 = tail(r1);
    cons(head(mod_), cons(head(r1), cons(head(r2), nv)))
}

/// Returns the module's hot IR instruction stream (stored in reverse emission order).
pub fn xa_cmod_xcmcode(item: Val) -> Val {
    head(item)
}

/// Returns the module's cold IR instruction stream for slow paths and runtime error traps.
pub fn xa_cmod_xcmcold(item: Val) -> Val {
    head(tail(item))
}

/// Returns the module's next monotonic numeric id for labels, symbols, strings, and quoted data.
pub fn xa_cmod_xcmid(item: Val) -> Val {
    head(tail(tail(item)))
}

/// Returns the module's compiled function table mapping function names to metadata.
pub fn xa_cmod_xcmfuns(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 0)
}

/// Returns the deterministic emission order list of compiled functions in the module.
pub fn xa_cmod_xcmfunord(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 1)
}

/// Returns the module's global variable table.
pub fn xa_cmod_xcmglobs(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 2)
}

/// Returns the deterministic declaration order list of module globals.
pub fn xa_cmod_xcmglobord(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 3)
}

/// Returns the list of top-level initialization expressions to emit into the module entry point.
pub fn xa_cmod_xcmtops(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 4)
}

/// Returns the table of closure-lifted anonymous lambda definitions in the module.
pub fn xa_cmod_xcmlams(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 5)
}

/// Returns the interned symbol lookup map (lowercased name -> numeric symbol id).
pub fn xa_cmod_xcmsyms(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 6)
}

/// Returns the deterministic registration order of interned symbols for static data emission.
pub fn xa_cmod_xcmsymord(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 7)
}

/// Returns the interned string literal map (string -> numeric string id).
pub fn xa_cmod_xcmstrs(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 8)
}

/// Returns the deterministic registration order of interned string literals.
pub fn xa_cmod_xcmstrord(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 9)
}

/// Returns the interned bigint literal map (decimal string -> numeric bigint id).
pub fn xa_cmod_xcmbigs(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 10)
}

/// Returns the deterministic registration order of interned bigint literals.
pub fn xa_cmod_xcmbigord(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 11)
}

/// Returns the list of registered quoted-datum constants awaiting static/init construction.
pub fn xa_cmod_xcmquos(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 12)
}

/// Returns the module's static data segment entries.
pub fn xa_cmod_xcmdata(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 13)
}

/// Returns the inline-candidate table populated for direct function inlining.
pub fn xa_cmod_xcminline(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 14)
}

/// Returns the set of module-local (`defun-local`/`def-`) function names.
pub fn xa_cmod_xcmlocals(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 15)
}

/// Returns the module's explicit export list for cross-module visibility and tree shaking.
pub fn xa_cmod_xcmexports(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 16)
}

/// Returns the fixnum-parameter analysis table recording parameters proven to hold tagged fixnums.
pub fn xa_cmod_xcmfixparams(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 17)
}

/// Returns whether compiler profiling instrumentation is enabled for the module.
pub fn xa_cmod_xcmprof(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 18)
}

/// Returns the symbol/label prefix used when compiling separate `.xao` object files.
pub fn xa_cmod_xcmobjpfx(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 19)
}

/// Returns whether `--pure` immutability semantics are enforced on the module.
pub fn xa_cmod_xcmpure(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 20)
}

/// Returns the `-O2` flag or extended analysis tuple `(o2-p lintbl typtbl cflags retguard extra)`.
pub fn xa_cmod_xcmo2(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 21)
}

/// Reports whether `-O2` optimization mode is enabled, handling both bare boolean and tuple `xcmo2` forms.
pub fn xa_cmod_o2_p(mod_: Val) -> Val {
    let o2 = xa_cmod_xcmo2(mod_);
    if pairp(o2) {
        head(o2)
    } else {
        (!o2.is_none())
    }
}

/// Extracts the FBIP linear-ownership table from slot 1 of the module's `xcmo2` tuple.
pub fn xa_cmod_lintbl(mod_: Val) -> Val {
    let o2 = xa_cmod_xcmo2(mod_);
    if pairp(o2) {
        let r1 = tail(o2);
        if pairp(r1) {
            head(r1)
        } else {
            r1
        }
    } else {
        None
    }
}

/// Extracts the gradual type-checker table `(fntypes . stypes)` from slot 2 of `xcmo2`.
pub fn xa_cmod_typtbl(mod_: Val) -> Val {
    let o2 = xa_cmod_xcmo2(mod_);
    if (pairp(o2) && pairp(tail(o2)) && pairp(tail(tail(o2)))) {
        nth(2, o2)
    } else {
        None
    }
}

/// Extracts the compiler-flags tuple `(contracts caps sandbox trace-fn)` from slot 3 of `xcmo2`.
pub fn xa_cmod_cflags(mod_: Val) -> Val {
    let o2 = xa_cmod_xcmo2(mod_);
    if (pairp(o2) && pairp(tail(o2)) && pairp(tail(tail(o2))) && pairp(tail(tail(tail(o2))))) {
        nth(3, o2)
    } else {
        None
    }
}

/// Reports whether runtime `requires`/`ensures`/`decreases` contract checking is active.
pub fn xa_cmod_contracts_p(mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    if pairp(cf) {
        (!head(cf).is_none())
    } else {
        None
    }
}

/// Extracts the static `--caps` capability allowlist from the module's compiler flags.
pub fn xa_cmod_caps(mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    if (pairp(cf) && pairp(tail(cf))) {
        nth(1, cf)
    } else {
        None
    }
}

/// Reports whether sandbox compilation mode is enabled (disallowing JIT and capability escapes).
pub fn xa_cmod_sandbox_p(mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    if (pairp(cf) && pairp(tail(cf)) && pairp(tail(tail(cf)))) {
        (!(nth(2, cf)).is_none())
    } else {
        None
    }
}

/// Extracts the optional `--trace` target function pattern from the module's compiler flags.
pub fn xa_cmod_trace_fn(mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    if (pairp(cf) && pairp(tail(cf)) && pairp(tail(tail(cf))) && pairp(tail(tail(tail(cf))))) {
        nth(3, cf)
    } else {
        None
    }
}

/// Returns t when `fname` is an internal embedded stdlib helper excluded from `--trace "*"` (preventing recursive
/// tracing when the tracer calls `xa-std-json-str` -> `xa-json-*` escapers, or traced key sorts reach `xa-u32-cmp`).
pub fn xa_trace_std_helper_p(fname: String) -> bool {
    let n = fname.len();
    (
        (
            (n >= 7) &&
            ((&fname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")
        ) ||
        (
            (
                (n >= 8) &&
                ((&fname[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-json-")
            ) ||
            (
                (
                    (n >= 7) &&
                    ((&fname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-u32-")
                ) ||
                (
                    (
                        (n >= 8) &&
                        ((&fname[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-kcmp-")
                    ) ||
                    (
                        (n >= 8) &&
                        ((&fname[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-pvec-")
                    )
                )
            )
        )
    )
}

/// Tests whether a function name matches the `--trace` filter; wildcard `*` excludes internal stdlib helpers.
pub fn xa_trace_matches_p(tfn: Val, fname: String) -> bool {
    if (tfn.is_none() || (tfn.len() == 0) || (fname.len() == 0)) {
        None
    } else if (tfn == "*") {
        (!al_truthy(&(xa_trace_std_helper_p(fname))))
    } else {
        (tfn == fname)
    }
}

/// Bounds-safe list indexing helper for reading optional trailing slots of versioned metadata tuples.
pub fn xa_nth_safe(n: Val, xs: Val) -> Val {
    if pairp(xs).is_none() {
        None
    } else if (n == 0) {
        head(xs)
    } else {
        xa_nth_safe((n - 1), tail(xs))
    }
}

/// Rejects incompatible `--strict-types` and `--no-typecheck` flags when both `cflags` slots 6 and 8 are set.
pub fn xa_check_strict_notc_conflict(mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    if ((!(xa_nth_safe(6, cf)).is_none()) && (!(xa_nth_safe(8, cf)).is_none())) {
        panic!("{}", "CLI error: --strict-types cannot be combined with --no-typecheck");
    } else {
        true
    }
}

/// Extracts the return-guard analysis table from slot 4 of the module's `xcmo2` tuple.
pub fn xa_cmod_retguard(mod_: Val) -> Val {
    let o2 = xa_cmod_xcmo2(mod_);
    if pairp(o2) {
        xa_nth_safe(4, o2)
    } else {
        None
    }
}

/// Extracts the extended analysis pair `(utbl fncaps)` from slot 5 of `xcmo2`.
pub fn xa_cmod_extra(mod_: Val) -> Val {
    let o2 = xa_cmod_xcmo2(mod_);
    if pairp(o2) {
        xa_nth_safe(5, o2)
    } else {
        None
    }
}

/// Functionally replaces slot 21 (`xcmo2`) inside the module's metadata vector.
pub fn xa_cmod_set_o2(mod_: Val, o2val: Val) -> Val {
    xa_cmod_with_v(mod_, map_put(tail(tail(tail(mod_))), 21, o2val))
}

/// Updates the FBIP linear-ownership table inside `xcmo2` while preserving all sibling slots.
pub fn xa_cmod_set_lintbl(mod_: Val, lintbl: Val) -> Val {
    xa_cmod_set_o2(mod_, vec![
        xa_cmod_o2_p(mod_),
        lintbl,
        xa_cmod_typtbl(mod_),
        xa_cmod_cflags(mod_),
        xa_cmod_retguard(mod_),
        xa_cmod_extra(mod_)
    ])
}

/// Updates the gradual type table inside `xcmo2` while preserving all sibling slots.
pub fn xa_cmod_set_typtbl(mod_: Val, typtbl: Val) -> Val {
    xa_cmod_set_o2(mod_, vec![
        xa_cmod_o2_p(mod_),
        xa_cmod_lintbl(mod_),
        typtbl,
        xa_cmod_cflags(mod_),
        xa_cmod_retguard(mod_),
        xa_cmod_extra(mod_)
    ])
}

/// Updates the compiler-flags tuple inside `xcmo2` while preserving all sibling slots.
pub fn xa_cmod_set_cflags(mod_: Val, cflags: Val) -> Val {
    xa_cmod_set_o2(mod_, vec![
        xa_cmod_o2_p(mod_),
        xa_cmod_lintbl(mod_),
        xa_cmod_typtbl(mod_),
        cflags,
        xa_cmod_retguard(mod_),
        xa_cmod_extra(mod_)
    ])
}

/// Updates the extended analysis tuple `(utbl fncaps)` in slot 5 of `xcmo2`.
pub fn xa_cmod_set_extra(mod_: Val, extra: Val) -> Val {
    xa_cmod_set_o2(mod_, vec![
        xa_cmod_o2_p(mod_),
        xa_cmod_lintbl(mod_),
        xa_cmod_typtbl(mod_),
        xa_cmod_cflags(mod_),
        xa_cmod_retguard(mod_),
        extra
    ])
}

/// Extracts the affine/linear uniqueness (`!T`) ownership table from the module's extra payload.
pub fn xa_cmod_utbl(mod_: Val) -> Val {
    let ex = xa_cmod_extra(mod_);
    if pairp(ex) {
        head(ex)
    } else {
        None
    }
}

/// Updates the uniqueness-ownership table in the module's extra payload while keeping `fncaps` and `ffi`.
pub fn xa_cmod_set_utbl(mod_: Val, utbl: Val) -> Val {
    xa_cmod_set_extra(mod_, vec![utbl, xa_cmod_fncaps(mod_), xa_cmod_ffi(mod_)])
}

/// Extracts the per-function capability table from slot 1 of the module's extra payload.
pub fn xa_cmod_fncaps(mod_: Val) -> Val {
    let ex = xa_cmod_extra(mod_);
    if (pairp(ex) && pairp(tail(ex))) {
        head(tail(ex))
    } else {
        None
    }
}

/// Updates the per-function capability table in the module's extra payload while keeping `utbl` and `ffi`.
pub fn xa_cmod_set_fncaps(mod_: Val, fncaps: Val) -> Val {
    xa_cmod_set_extra(mod_, vec![xa_cmod_utbl(mod_), fncaps, xa_cmod_ffi(mod_)])
}

/// Extracts the FFI declarations pair `(externs . exports)` from slot 2 of the module's extra payload.
pub fn xa_cmod_ffi(mod_: Val) -> Val {
    let ex = xa_cmod_extra(mod_);
    if (pairp(ex) && pairp(tail(ex)) && pairp(tail(tail(ex)))) {
        head(tail(tail(ex)))
    } else {
        None
    }
}

/// Updates the FFI declarations pair `(externs . exports)` in the module's extra payload while keeping `utbl` and `fncaps`.
pub fn xa_cmod_set_ffi(mod_: Val, ffi: Val) -> Val {
    xa_cmod_set_extra(mod_, vec![xa_cmod_utbl(mod_), xa_cmod_fncaps(mod_), ffi])
}

/// Constructs the 14-slot per-function codegen context tracking stack layout, lexical env, TCO/leaf state, and regs.
pub fn make_xa_fnctx(xfcfn: Val, xfcbodylbl: Val, xfcenv: Val, xfcparlocs: Val, xfcslot: Val, xfcmaxslot: Val, xfcboxed: Val, xfccapt: Val, xfcparams: Val, xfcmut: Val, xfcleaf: Val, xfcfreeregs: Val, xfcinlinedepth: Val, xfcfix: Val) -> Val {
    vec![
        xfcfn,
        xfcbodylbl,
        xfcenv,
        xfcparlocs,
        xfcslot,
        xfcmaxslot,
        xfcboxed,
        xfccapt,
        xfcparams,
        xfcmut,
        xfcleaf,
        xfcfreeregs,
        xfcinlinedepth,
        xfcfix
    ]
}

/// Returns the name of the function currently being compiled.
pub fn xa_fnctx_xfcfn(item: Val) -> Val {
    al_at(item, 0)
}

/// Returns the loop-entry label used by self-tail-call optimization (self-TCO).
pub fn xa_fnctx_xfcbodylbl(item: Val) -> Val {
    al_at(item, 1)
}

/// Returns the lexical variable-to-location environment for the current function.
pub fn xa_fnctx_xfcenv(item: Val) -> Val {
    al_at(item, 2)
}

/// Returns the ordered parameter storage locations used to reload arguments on self-TCO jumps.
pub fn xa_fnctx_xfcparlocs(item: Val) -> Val {
    al_at(item, 3)
}

/// Returns the next available stack-frame spill slot index.
pub fn xa_fnctx_xfcslot(item: Val) -> Val {
    al_at(item, 4)
}

/// Returns the high-water mark of stack slots allocated in the current function frame.
pub fn xa_fnctx_xfcmaxslot(item: Val) -> Val {
    al_at(item, 5)
}

/// Returns the set of mutable captured variables allocated in heap boxes.
pub fn xa_fnctx_xfcboxed(item: Val) -> Val {
    al_at(item, 6)
}

/// Returns the closure capture list for the current lambda or function.
pub fn xa_fnctx_xfccapt(item: Val) -> Val {
    al_at(item, 7)
}

/// Returns the current function's formal parameter list.
pub fn xa_fnctx_xfcparams(item: Val) -> Val {
    al_at(item, 8)
}

/// Returns the set of variables mutated via assignment inside the current function.
pub fn xa_fnctx_xfcmut(item: Val) -> Val {
    al_at(item, 9)
}

/// Returns whether the current function is a zero-call leaf eligible for frameless/fast codegen.
pub fn xa_fnctx_xfcleaf(item: Val) -> Val {
    al_at(item, 10)
}

/// Returns the list of currently unallocated callee-saved registers available for local bindings.
pub fn xa_fnctx_xfcfreeregs(item: Val) -> Val {
    al_at(item, 11)
}

/// Returns the current direct-inlining recursion depth to bound code growth.
pub fn xa_fnctx_xfcinlinedepth(item: Val) -> Val {
    al_at(item, 12)
}

/// Returns the set of variables statically known to hold tagged fixnums in the current function.
pub fn xa_fnctx_xfcfix(item: Val) -> Val {
    al_at(item, 13)
}

/// Linear string-key alist lookup used by the `xa-cmod-upd` and `xa-fnctx-upd` record-update macros.
pub fn xa_upd_assoc_get(k: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (k == head(head(al))) {
        head(al)
    } else {
        xa_upd_assoc_get(k, tail(al))
    }
}

/// Validates keyword/value pairs for record-update macros, rejecting odd counts, unknown fields, and duplicates.
pub fn xa_upd_parse_kvs(kvs: Val, fields: Val, seen: Val) -> Val {
    if kvs.is_none() {
        seen
    } else if pairp(tail(kvs)).is_none() {
        panic!("{}", "xa-upd: odd number of keyword/value arguments");
    } else if symbolp(head(kvs)).is_none() {
        panic!("{}", "xa-upd: expected keyword symbol");
    } else {
        let kn = string_downcase(head(kvs).to_string());
        if (xa_upd_assoc_get(kn, fields)).is_none() {
            panic!("{}", concat("xa-upd: unknown field ", kn));
        } else if (!(xa_upd_assoc_get(kn, seen)).is_none()) {
            panic!("{}", concat("xa-upd: duplicate field ", kn));
        } else {
            xa_upd_parse_kvs(tail(tail(kvs)), fields, cons(cons(kn, head(tail(kvs))), seen))
        }
    }
}

/// Builds the positional constructor argument list for a record-update macro, keeping unchanged fields via getters.
pub fn xa_upd_build_args(fields: Val, mvar: Val, kvmap: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let f = head(fields);
        let hit = xa_upd_assoc_get(head(f), kvmap);
        let expr = (if hit.is_none() { vec![tail(f), mvar] } else { tail(hit) });
        xa_upd_build_args(tail(fields), mvar, kvmap, cons(expr, acc))
    }
}

/// Canonical ordered keyword-to-accessor table for all 26 `xa-cmod` fields, driving `xa-cmod-upd`.
pub fn xa_cmod_fields_alist() -> Val {
    vec![
        cons(":code", sym("xa-cmod-xcmcode")),
        cons(":cold", sym("xa-cmod-xcmcold")),
        cons(":id", sym("xa-cmod-xcmid")),
        cons(":funs", sym("xa-cmod-xcmfuns")),
        cons(":funord", sym("xa-cmod-xcmfunord")),
        cons(":globs", sym("xa-cmod-xcmglobs")),
        cons(":globord", sym("xa-cmod-xcmglobord")),
        cons(":tops", sym("xa-cmod-xcmtops")),
        cons(":lams", sym("xa-cmod-xcmlams")),
        cons(":syms", sym("xa-cmod-xcmsyms")),
        cons(":symord", sym("xa-cmod-xcmsymord")),
        cons(":strs", sym("xa-cmod-xcmstrs")),
        cons(":strord", sym("xa-cmod-xcmstrord")),
        cons(":bigs", sym("xa-cmod-xcmbigs")),
        cons(":bigord", sym("xa-cmod-xcmbigord")),
        cons(":quos", sym("xa-cmod-xcmquos")),
        cons(":data", sym("xa-cmod-xcmdata")),
        cons(":inline", sym("xa-cmod-xcminline")),
        cons(":locals", sym("xa-cmod-xcmlocals")),
        cons(":exports", sym("xa-cmod-xcmexports")),
        cons(":fixparams", sym("xa-cmod-xcmfixparams")),
        cons(":prof", sym("xa-cmod-xcmprof")),
        cons(":objpfx", sym("xa-cmod-xcmobjpfx")),
        cons(":pure", sym("xa-cmod-xcmpure")),
        cons(":o2", sym("xa-cmod-xcmo2")),
        cons(":qlbls", sym("xa-cmod-xcmqlbls"))
    ]
}

/// Canonical ordered keyword-to-accessor table for all 14 `xa-fnctx` fields, driving `xa-fnctx-upd`.
pub fn xa_fnctx_fields_alist() -> Val {
    vec![
        cons(":fn", sym("xa-fnctx-xfcfn")),
        cons(":bodylbl", sym("xa-fnctx-xfcbodylbl")),
        cons(":env", sym("xa-fnctx-xfcenv")),
        cons(":parlocs", sym("xa-fnctx-xfcparlocs")),
        cons(":slot", sym("xa-fnctx-xfcslot")),
        cons(":maxslot", sym("xa-fnctx-xfcmaxslot")),
        cons(":boxed", sym("xa-fnctx-xfcboxed")),
        cons(":capt", sym("xa-fnctx-xfccapt")),
        cons(":params", sym("xa-fnctx-xfcparams")),
        cons(":mut", sym("xa-fnctx-xfcmut")),
        cons(":leaf", sym("xa-fnctx-xfcleaf")),
        cons(":freeregs", sym("xa-fnctx-xfcfreeregs")),
        cons(":inlinedepth", sym("xa-fnctx-xfcinlinedepth")),
        cons(":fix", sym("xa-fnctx-xfcfix"))
    ]
}

/// Functional record-update macro for `xa-cmod`; binds non-symbol targets once to avoid duplicate evaluation.
// macro
pub fn xa_cmod_upd(mod_: Val, kvs: Val) -> Val {
    let fields = xa_cmod_fields_alist();
    let kvmap = xa_upd_parse_kvs(kvs, fields, None);
    if symbolp(mod_) {
        cons(sym("make-xa-cmod"), xa_upd_build_args(fields, mod_, kvmap, None))
    } else {
        let mv = sym("m#");
        vec![sym("let"), vec![vec![mv, mod_]], cons(sym("make-xa-cmod"), xa_upd_build_args(fields, mv, kvmap, None))]
    }
}

/// Functional record-update macro for `xa-fnctx`; binds non-symbol targets once to avoid duplicate evaluation.
// macro
pub fn xa_fnctx_upd(ctx: Val, kvs: Val) -> Val {
    let fields = xa_fnctx_fields_alist();
    let kvmap = xa_upd_parse_kvs(kvs, fields, None);
    if symbolp(ctx) {
        cons(sym("make-xa-fnctx"), xa_upd_build_args(fields, ctx, kvmap, None))
    } else {
        let cv = sym("c#");
        vec![sym("let"), vec![vec![cv, ctx]], cons(sym("make-xa-fnctx"), xa_upd_build_args(fields, cv, kvmap, None))]
    }
}

/// Expands a list of string keys into `(equal v ...)` test forms for `xa-str-in` and `xa-str-case`.
// local
fn xa_str_eq_list(v: Val, ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else if (pairp(ks) && stringp(head(ks))) {
        xa_str_eq_list(v, tail(ks), cons(vec![sym("equal"), v, head(ks)], acc))
    } else {
        panic!("{}", "xa-str-case: invalid key pattern");
    }
}

/// Lowers `xa-str-case` branches into `cond` clauses, validating string/list keys and requiring `else`/`t` last.
// local
fn xa_str_case_clauses(v: Val, cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || tail(cl).is_none()) {
            panic!("{}", "xa-str-case: malformed clause");
        } else {
            let pat = head(cl);
            let body = tail(cl);
            if (symbolp(pat) && (al_eq(pat, true) || (string_downcase(pat.to_string()) == "else"))) {
                if (!tail(cls).is_none()) {
                    panic!("{}", "xa-str-case: else/t clause must be last");
                } else {
                    xa_str_case_clauses(v, tail(cls), cons(cons(true, body), acc))
                }
            } else if stringp(pat) {
                xa_str_case_clauses(v, tail(cls), cons(cons(vec![sym("equal"), v, pat], body), acc))
            } else if (pairp(pat) && tail(pat).is_none() && stringp(head(pat))) {
                xa_str_case_clauses(v, tail(cls), cons(cons(vec![sym("equal"), v, head(pat)], body), acc))
            } else if pairp(pat) {
                xa_str_case_clauses(v, tail(cls), cons(cons(cons(sym("or"), xa_str_eq_list(v, pat, None)), body), acc))
            } else {
                panic!("{}", "xa-str-case: invalid key pattern");
            }
        }
    }
}

/// Stage-0 string membership macro expanding to `equal` tests while evaluating non-atomic scrutinees once.
// macro
pub fn xa_str_in(v: Val, ks: Val) -> Val {
    if ks.is_none() {
        if (symbolp(v) || stringp(v) || numberp(v)) {
            None
        } else {
            vec![sym("progn"), v, None]
        }
    } else if tail(ks).is_none() {
        vec![sym("equal"), v, head(ks)]
    } else if (symbolp(v) && (!v.is_none()) && (!(al_eq(v, true)))) {
        cons(sym("or"), xa_str_eq_list(v, ks, None))
    } else {
        let sv = sym("v#");
        vec![sym("let"), vec![vec![sv, v]], cons(sym("or"), xa_str_eq_list(sv, ks, None))]
    }
}

/// Stage-0 string dispatch macro expanding to `cond` over `equal` tests with single scrutinee evaluation.
// macro
pub fn xa_str_case(v: Val, clauses: Val) -> Val {
    if clauses.is_none() {
        if (symbolp(v) || stringp(v) || numberp(v)) {
            None
        } else {
            vec![sym("progn"), v, None]
        }
    } else if (symbolp(v) && (!v.is_none()) && (!(al_eq(v, true)))) {
        cons(sym("cond"), xa_str_case_clauses(v, clauses, None))
    } else {
        let sv = sym("v#");
        vec![sym("let"), vec![vec![sv, v]], cons(sym("cond"), xa_str_case_clauses(sv, clauses, None))]
    }
}

/// Initializes a fresh empty `xa-cmod` with label counter 1, `--pure` enabled by default, and empty tables.
pub fn xa_cmod_new() -> Val {
    make_xa_cmod(None, None, 1, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, "", true, None, None)
}

/// Allocates the next monotonic integer id from `xa-cmod` in O(1) without copying the 23-slot metadata vector.
pub fn xa_cmod_next_id(mod_: Val) -> Val {
    let r1 = tail(mod_);
    let r2 = tail(r1);
    let nid = head(r2);
    let __th_1 = cons(al_wrap((nid + 1)), tail(r2));
    let __th_2 = cons(head(r1), __th_1);
    let __th_3 = cons(head(mod_), __th_2);
    cons(nid, __th_3)
}

/// Allocates a fresh numeric code label id on the module.
pub fn xa_cmod_label(pfx: Val, mod_: Val) -> Val {
    xa_cmod_next_id(mod_)
}

/// Prepends one IR instruction to the module's hot code stream in O(1).
pub fn xa_cmod_emit(ins: Val, mod_: Val) -> Val {
    cons(cons(ins, head(mod_)), tail(mod_))
}

/// Prepends one static data item to the module's data segment (metadata slot 13).
pub fn xa_cmod_emit_data(ins: Val, mod_: Val) -> Val {
    let v = tail(tail(tail(mod_)));
    xa_cmod_with_v(mod_, map_put(v, 13, cons(ins, al_at(v, 13))))
}

/// Case-insensitively interns a symbol in the module table, assigning a deterministic id and recording emission order.
pub fn xa_cmod_intern_sym(sname: Val, mod_: Val) -> Val {
    let low = string_downcase(sname);
    let hit = xa_sb_get_val(low, xa_cmod_xcmsyms(mod_));
    if (!hit.is_none()) {
        cons(hit, mod_)
    } else {
        let pair = xa_cmod_next_id(mod_);
        let sid = head(pair);
        let mod2 = tail(pair);
        let v = tail(tail(tail(mod2)));
        let ntbl = xa_sb_put(low, sid, al_at(v, 6));
        let __th_1 = cons(cons(sid, low), al_at(v, 7));
        let __th_2 = map_put(map_put(v, 6, ntbl), 7, __th_1);
        let __th_3 = xa_cmod_with_v(mod2, __th_2);
        cons(sid, __th_3)
    }
}

/// Interns a string literal in the module pool, deduplicating static data while preserving emission order.
pub fn xa_cmod_intern_str(sval: Val, mod_: Val) -> Val {
    let hit = xa_sb_get_val(sval, xa_cmod_xcmstrs(mod_));
    if (!hit.is_none()) {
        cons(hit, mod_)
    } else {
        let pair = xa_cmod_next_id(mod_);
        let sid = head(pair);
        let mod2 = tail(pair);
        let v = tail(tail(tail(mod2)));
        let ntbl = xa_sb_put(sval, sid, al_at(v, 8));
        let __th_1 = cons(cons(sid, sval), al_at(v, 9));
        let __th_2 = map_put(map_put(v, 8, ntbl), 9, __th_1);
        let __th_3 = xa_cmod_with_v(mod2, __th_2);
        cons(sid, __th_3)
    }
}

/// Interns a decimal bigint literal string in the module pool for static initialization.
pub fn xa_cmod_intern_big(decstr: Val, mod_: Val) -> Val {
    let hit = xa_sb_get_val(decstr, xa_cmod_xcmbigs(mod_));
    if (!hit.is_none()) {
        cons(hit, mod_)
    } else {
        let pair = xa_cmod_next_id(mod_);
        let bid = head(pair);
        let mod2 = tail(pair);
        let v = tail(tail(tail(mod2)));
        let ntbl = xa_sb_put(decstr, bid, al_at(v, 10));
        let __th_1 = cons(cons(bid, decstr), al_at(v, 11));
        let __th_2 = map_put(map_put(v, 10, ntbl), 11, __th_1);
        let __th_3 = xa_cmod_with_v(mod2, __th_2);
        cons(bid, __th_3)
    }
}

/// Registers a quoted datum in the module's quote table under a fresh id.
pub fn xa_cmod_add_quote(qval: Val, mod_: Val) -> Val {
    let pair = xa_cmod_next_id(mod_);
    let qid = head(pair);
    let mod2 = tail(pair);
    let v = tail(tail(tail(mod2)));
    let nq = cons(cons(qid, qval), al_at(v, 12));
    cons(qid, xa_cmod_with_v(mod2, map_put(v, 12, nq)))
}

/// Checks whether a non-f64 integer fits in Alien's 61-bit signed tagged fixnum range `[-2^60, 2^60 - 1]`.
pub fn xa_fixnum_fits(n: Val) -> Val {
    ((!f64p(n)) && ((n >= -1152921504606846976) && (n <= 1152921504606846975)))
}

/// Builtin table partition (`a*`): maps name to `(arity direct-rt-label closure-rt-label)`.
pub fn xa_builtin_info_a(name: Val) -> Val {
    if (name == "at") {
        vec![2, "rt_b_at", "rt_clo_at"]
    } else if (name == "append") {
        vec![-1, "rt_b_append", "rt_clo_append"]
    } else if (name == "append-file") {
        vec![2, "rt_b_append_file", "rt_clo_append_file"]
    } else if (name == "assoc") {
        vec![2, "rt_b_assoc", "rt_clo_assoc"]
    } else if (name == "apply") {
        vec![-1, "rt_b_apply", "rt_clo_apply"]
    } else {
        None
    }
}

/// Builtin table partition (`b*`): byte/bytes primitives mapped to `(arity direct-rt-label closure-rt-label)`.
pub fn xa_builtin_info_b(name: Val) -> Val {
    if (name == "byte") {
        vec![2, "rt_b_char_code_at", "rt_clo_char_code_at"]
    } else if (name == "bytes-byte") {
        vec![1, "rt_b_bytes_byte", "rt_clo_bytes_byte"]
    } else if (name == "bytes-u32") {
        vec![1, "rt_b_bytes_u32", "rt_clo_bytes_u32"]
    } else if (name == "bytes-u64") {
        vec![1, "rt_b_bytes_u64", "rt_clo_bytes_u64"]
    } else if (name == "bytes-concat") {
        vec![1, "rt_b_bytes_concat", "rt_clo_bytes_concat"]
    } else if (name == "bytes-patch-u32") {
        vec![3, "rt_b_bytes_patch_u32", "rt_clo_bytes_patch_u32"]
    } else if (name == "bytes-write-file") {
        vec![3, "rt_b_bytes_write_file", "rt_clo_bytes_write_file"]
    } else if (name == "bytes-u32-at") {
        vec![2, "rt_b_bytes_u32_at", "rt_clo_bytes_u32_at"]
    } else if (name == "bytes-u64-at") {
        vec![2, "rt_b_bytes_u64_at", "rt_clo_bytes_u64_at"]
    } else if (name == "bytes-skip-ws") {
        vec![2, "rt_b_bytes_skip_ws", "rt_clo_bytes_skip_ws"]
    } else if (name == "bytes-scan-atom") {
        vec![2, "rt_b_bytes_scan_atom", "rt_clo_bytes_scan_atom"]
    } else if (name == "bytes-find-byte") {
        vec![3, "rt_b_bytes_find_byte", "rt_clo_bytes_find_byte"]
    } else if (name == "bytes-find-non-ascii") {
        vec![2, "rt_b_bytes_find_non_ascii", "rt_clo_bytes_find_non_ascii"]
    } else if (name == "bytes-find-byte-in") {
        vec![4, "rt_b_bytes_find_byte_in", "rt_clo_bytes_find_byte_in"]
    } else if (name == "bytes-find-json-special") {
        vec![3, "rt_b_bytes_find_json_special", "rt_clo_bytes_find_json_special"]
    } else if (name == "bytes-skip-json-ws") {
        vec![3, "rt_b_bytes_skip_json_ws", "rt_clo_bytes_skip_json_ws"]
    } else if (name == "bytes-span-eq") {
        vec![3, "rt_b_string_eq_at", "rt_clo_string_eq_at"]
    } else if (name == "bytes-i64-at") {
        vec![2, "rt_b_bytes_i64_at", "rt_clo_bytes_i64_at"]
    } else {
        None
    }
}

/// Builtin table partition (`c*`): cons/list/char/cli primitives mapped to `(arity direct-rt-label closure-rt-label)`.
pub fn xa_builtin_info_c(name: Val) -> Val {
    if (name == "cat") {
        vec![-1, "rt_b_string_append", "rt_clo_string_append"]
    } else if (name == "cons") {
        vec![2, "rt_b_cons", "rt_clo_cons"]
    } else if (name == "car") {
        vec![1, "rt_b_car", "rt_clo_car"]
    } else if (name == "cdr") {
        vec![1, "rt_b_cdr", "rt_clo_cdr"]
    } else if (name == "cadr") {
        vec![1, "rt_b_cadr", "rt_clo_cadr"]
    } else if (name == "cddr") {
        vec![1, "rt_b_cddr", "rt_clo_cddr"]
    } else if (name == "caar") {
        vec![1, "rt_b_caar", "rt_clo_caar"]
    } else if (name == "cdar") {
        vec![1, "rt_b_cdar", "rt_clo_cdar"]
    } else if (name == "char-code") {
        vec![1, "rt_b_char_code", "rt_clo_char_code"]
    } else if (name == "char-code-at") {
        vec![2, "rt_b_char_code_at", "rt_clo_char_code_at"]
    } else if (name == "cli-args") {
        vec![0, "rt_b_cli_args", "rt_clo_cli_args"]
    } else {
        None
    }
}

/// Builtin table partition (`e*`): equality, element access, and error mapped to runtime labels.
pub fn xa_builtin_info_e(name: Val) -> Val {
    if (name == "eq") {
        vec![2, "rt_b_eq", "rt_clo_eq"]
    } else if (name == "equal") {
        vec![2, "rt_b_equal", "rt_clo_equal"]
    } else if (name == "elt") {
        vec![2, "rt_b_elt", "rt_clo_elt"]
    } else if (name == "error") {
        vec![-1, "rt_b_error", "rt_clo_error"]
    } else {
        None
    }
}

/// Builtin table partition (`fx*`): tagged fixnum arithmetic, comparisons, and bitwise ops.
pub fn xa_builtin_info_fx(name: Val) -> Val {
    if (name == "fx+") {
        vec![2, "rt_b_fx_add", "rt_clo_fx_add"]
    } else if (name == "fx-") {
        vec![-1, "rt_b_fx_sub_v", "rt_clo_fx_sub"]
    } else if (name == "fx*") {
        vec![2, "rt_b_fx_mul", "rt_clo_fx_mul"]
    } else if (name == "fx/") {
        vec![2, "rt_b_fx_div", "rt_clo_fx_div"]
    } else if (name == "fxmod") {
        vec![2, "rt_b_fx_mod", "rt_clo_fx_mod"]
    } else if (name == "fx<") {
        vec![2, "rt_b_fx_lt", "rt_clo_fx_lt"]
    } else if (name == "fx>") {
        vec![2, "rt_b_fx_gt", "rt_clo_fx_gt"]
    } else if (name == "fx<=") {
        vec![2, "rt_b_fx_le", "rt_clo_fx_le"]
    } else if (name == "fx>=") {
        vec![2, "rt_b_fx_ge", "rt_clo_fx_ge"]
    } else if (name == "fx=") {
        vec![2, "rt_b_fx_eq", "rt_clo_fx_eq"]
    } else if (name == "fxand") {
        vec![2, "rt_b_fxand", "rt_clo_fxand"]
    } else if (name == "fxor") {
        vec![2, "rt_b_fxor", "rt_clo_fxor"]
    } else if (name == "fxxor") {
        vec![2, "rt_b_fxxor", "rt_clo_fxxor"]
    } else if (name == "fxshl") {
        vec![2, "rt_b_fxshl", "rt_clo_fxshl"]
    } else if (name == "fxshr") {
        vec![2, "rt_b_fxshr", "rt_clo_fxshr"]
    } else {
        None
    }
}

/// Builtin table partition (`f64*`): scalar f64 math and unboxed f64-vec SIMD/vector ops.
pub fn xa_builtin_info_f64(name: Val) -> Val {
    if (name == "f64-vec-from-list") {
        vec![1, "rt_b_f64_vec_from_list", "rt_clo_f64_vec_from_list"]
    } else if (name == "f64-vec-len") {
        vec![1, "rt_b_f64_vec_len", "rt_clo_f64_vec_len"]
    } else if (name == "f64-vec-ref") {
        vec![2, "rt_b_f64_vec_ref", "rt_clo_f64_vec_ref"]
    } else if (name == "f64-vec-dot") {
        vec![2, "rt_b_f64_vec_dot", "rt_clo_f64_vec_dot"]
    } else if (name == "f64-vec-add") {
        vec![2, "rt_b_f64_vec_add", "rt_clo_f64_vec_add"]
    } else if (name == "f64-vec-mul") {
        vec![2, "rt_b_f64_vec_mul", "rt_clo_f64_vec_mul"]
    } else if (name == "f64-vec-scale") {
        vec![2, "rt_b_f64_vec_scale", "rt_clo_f64_vec_scale"]
    } else if (name == "f64-vec-sum") {
        vec![1, "rt_b_f64_vec_sum", "rt_clo_f64_vec_sum"]
    } else if (name == "f64") {
        vec![1, "rt_b_f64", "rt_clo_f64"]
    } else if (name == "f64->int") {
        vec![1, "rt_b_f64_to_int", "rt_clo_f64_to_int"]
    } else if (name == "f64->str") {
        vec![1, "rt_b_f64_to_str", "rt_clo_f64_to_str"]
    } else if (name == "f64p") {
        vec![1, "rt_b_f64p", "rt_clo_f64p"]
    } else if (name == "f64+") {
        vec![2, "rt_b_f64_add", "rt_clo_f64_add"]
    } else if (name == "f64-") {
        vec![2, "rt_b_f64_sub", "rt_clo_f64_sub"]
    } else if (name == "f64*") {
        vec![2, "rt_b_f64_mul", "rt_clo_f64_mul"]
    } else if (name == "f64/") {
        vec![2, "rt_b_f64_div", "rt_clo_f64_div"]
    } else if (name == "f64sqrt") {
        vec![1, "rt_b_f64_sqrt", "rt_clo_f64_sqrt"]
    } else if (name == "f64<") {
        vec![2, "rt_b_f64_lt", "rt_clo_f64_lt"]
    } else if (name == "f64>") {
        vec![2, "rt_b_f64_gt", "rt_clo_f64_gt"]
    } else if (name == "f64=") {
        vec![2, "rt_b_f64_eq", "rt_clo_f64_eq"]
    } else if (name == "f64-vec-axpy") {
        vec![3, "rt_b_f64_vec_axpy", "rt_clo_f64_vec_axpy"]
    } else if (name == "f64-vec-set") {
        vec![3, "rt_b_f64_vec_set", "rt_clo_f64_vec_set"]
    } else if (name == "f64-vecp") {
        vec![1, "rt_b_f64_vecp", "rt_clo_f64_vecp"]
    } else {
        None
    }
}

/// Builtin table partition (`f32*`): unboxed f32-vec constructors, element ops, and reductions.
pub fn xa_builtin_info_f32(name: Val) -> Val {
    if (name == "f32-vec-make") {
        vec![2, "rt_b_f32_vec_make", "rt_clo_f32_vec_make"]
    } else if (name == "f32-vec-from-list") {
        vec![1, "rt_b_f32_vec_from_list", "rt_clo_f32_vec_from_list"]
    } else if (name == "f32-vecp") {
        vec![1, "rt_b_f32_vecp", "rt_clo_f32_vecp"]
    } else if (name == "f32-vec-len") {
        vec![1, "rt_b_f32_vec_len", "rt_clo_f32_vec_len"]
    } else if (name == "f32-vec-ref") {
        vec![2, "rt_b_f32_vec_ref", "rt_clo_f32_vec_ref"]
    } else if (name == "f32-vec-set") {
        vec![3, "rt_b_f32_vec_set", "rt_clo_f32_vec_set"]
    } else if (name == "f32-vec-dot") {
        vec![2, "rt_b_f32_vec_dot", "rt_clo_f32_vec_dot"]
    } else if (name == "f32-vec-add") {
        vec![2, "rt_b_f32_vec_add", "rt_clo_f32_vec_add"]
    } else if (name == "f32-vec-scale") {
        vec![2, "rt_b_f32_vec_scale", "rt_clo_f32_vec_scale"]
    } else if (name == "f32-vec-sum") {
        vec![1, "rt_b_f32_vec_sum", "rt_clo_f32_vec_sum"]
    } else {
        None
    }
}

/// Builtin table partition (`ffi-*`): foreign memory and null-pointer primitives.
pub fn xa_builtin_info_ffi(name: Val) -> Val {
    if (name == "ffi-null-ptr") {
        vec![0, "rt_ffi_null_ptr", "rt_clo_ffi_null_ptr"]
    } else if (name == "ffi-ptr-null?") {
        vec![1, "rt_ffi_ptr_null_p", "rt_clo_ffi_ptr_null_p"]
    } else if (name == "ffi-ptr-add") {
        vec![2, "rt_ffi_ptr_add", "rt_clo_ffi_ptr_add"]
    } else if (name == "ffi-read-bytes") {
        vec![2, "rt_ffi_read_bytes", "rt_clo_ffi_read_bytes"]
    } else if (name == "ffi-write-bytes") {
        vec![3, "rt_ffi_write_bytes", "rt_clo_ffi_write_bytes"]
    } else if (name == "ffi-read-str") {
        vec![2, "rt_ffi_read_str", "rt_clo_ffi_read_str"]
    } else if (name == "ffi-read-cstr") {
        vec![2, "rt_ffi_read_cstr", "rt_clo_ffi_read_cstr"]
    } else if (name == "ffi-read-i64") {
        vec![2, "rt_ffi_read_i64", "rt_clo_ffi_read_i64"]
    } else if (name == "ffi-write-i64") {
        vec![3, "rt_ffi_write_i64", "rt_clo_ffi_write_i64"]
    } else if (name == "ffi-read-f64") {
        vec![2, "rt_ffi_read_f64", "rt_clo_ffi_read_f64"]
    } else if (name == "ffi-write-f64") {
        vec![3, "rt_ffi_write_f64", "rt_clo_ffi_write_f64"]
    } else if (name == "ffi-alloc-buf") {
        vec![1, "rt_ffi_alloc_buf", "rt_clo_ffi_alloc_buf"]
    } else if (name == "ffi-free-buf") {
        vec![2, "rt_ffi_free_buf", "rt_clo_ffi_free_buf"]
    } else if (name == "ffi-read-u8") {
        vec![2, "rt_ffi_read_u8", "rt_clo_ffi_read_u8"]
    } else if (name == "ffi-write-u8") {
        vec![3, "rt_ffi_write_u8", "rt_clo_ffi_write_u8"]
    } else if (name == "ffi-memcpy") {
        vec![3, "rt_ffi_memcpy", "rt_clo_ffi_memcpy"]
    } else if (name == "ffi-find-json-special") {
        vec![3, "rt_ffi_find_json_special", "rt_clo_ffi_find_json_special"]
    } else if (name == "ffi-skip-json-ws") {
        vec![3, "rt_ffi_skip_json_ws", "rt_clo_ffi_skip_json_ws"]
    } else if (name == "ffi-memset") {
        vec![3, "rt_ffi_memset", "rt_clo_ffi_memset"]
    } else if (name == "ffi-span-eq") {
        vec![3, "rt_ffi_span_eq", "rt_clo_ffi_span_eq"]
    } else if (name == "ffi-copy-at") {
        vec![5, "rt_ffi_copy_at", "rt_clo_ffi_copy_at"]
    } else if (name == "ffi-scan-copy-json-str") {
        vec![6, "rt_ffi_scan_copy_json_str", "rt_clo_ffi_scan_copy_json_str"]
    } else if (name == "ffi-parse-i64-to") {
        vec![5, "rt_ffi_parse_i64_to", "rt_clo_ffi_parse_i64_to"]
    } else if (name == "ffi-parse-f64-to") {
        vec![5, "rt_ffi_parse_f64_to", "rt_clo_ffi_parse_f64_to"]
    } else if (name == "ffi-read-f64-vec") {
        vec![2, "rt_ffi_read_f64_vec", "rt_clo_ffi_read_f64_vec"]
    } else if (name == "ffi-read-f64-vec-into!") {
        vec![3, "rt_ffi_read_f64_vec_into", "rt_clo_ffi_read_f64_vec_into"]
    } else if (name == "ffi-write-f64-vec") {
        vec![3, "rt_ffi_write_f64_vec", "rt_clo_ffi_write_f64_vec"]
    } else if (name == "ffi-read-i64-vec") {
        vec![2, "rt_ffi_read_i64_vec", "rt_clo_ffi_read_i64_vec"]
    } else if (name == "ffi-write-i64-vec") {
        vec![3, "rt_ffi_write_i64_vec", "rt_clo_ffi_write_i64_vec"]
    } else if (name == "ffi-f64-dot-ptr") {
        vec![3, "rt_ffi_f64_dot_ptr", "rt_clo_ffi_f64_dot_ptr"]
    } else if (name == "ffi-f64-dot-norm-ptr") {
        vec![3, "rt_ffi_f64_dot_norm_ptr", "rt_clo_ffi_f64_dot_norm_ptr"]
    } else {
        None
    }
}

/// Second-char dispatcher for `f*` builtins (`fx*`, `f64*`, `f32*`, `ffi-*`, function/future/format/force).
pub fn xa_builtin_info_f(name: Val) -> Val {
    if (name.len() < 2) {
        None
    } else {
        match al_at(name, 1) {
            102 => {
                xa_builtin_info_ffi(name)
            }
            120 => {
                xa_builtin_info_fx(name)
            }
            54 => {
                xa_builtin_info_f64(name)
            }
            51 => {
                xa_builtin_info_f32(name)
            }
            117 => {
                if (name == "functionp") {
                    vec![1, "rt_b_functionp", "rt_clo_functionp"]
                } else if (name == "funcall") {
                    vec![-1, "rt_b_funcall", "rt_clo_funcall"]
                } else if (name == "futurep") {
                    vec![1, "rt_b_futurep", "rt_clo_futurep"]
                } else {
                    None
                }
            }
            100 => {
                xa_builtin_info_fd(name)
            }
            105 => {
                if (name == "fixnump") {
                    vec![1, "rt_b_fixnump", "rt_clo_fixnump"]
                } else {
                    None
                }
            }
            111 => {
                if (name == "format-sexp") {
                    vec![1, "rt_b_format_sexp", "rt_clo_format_sexp"]
                } else if (name == "format-program") {
                    vec![1, "rt_b_format_program", "rt_clo_format_program"]
                } else if (name == "force") {
                    vec![1, "rt_b_force", "rt_clo_force"]
                } else {
                    None
                }
            }
            _ => {
                None
            }
        }
    }
}

/// Builtin table partition for `fd-*` file descriptor I/O builtins.
pub fn xa_builtin_info_fd(name: Val) -> Val {
    if (name == "fd-open") {
        vec![3, "rt_b_fd_open", "rt_clo_fd_open"]
    } else if (name == "fd-close") {
        vec![1, "rt_b_fd_close", "rt_clo_fd_close"]
    } else if (name == "fd-size") {
        vec![1, "rt_b_fd_size", "rt_clo_fd_size"]
    } else if (name == "fd-pread") {
        vec![3, "rt_b_fd_pread", "rt_clo_fd_pread"]
    } else if (name == "fd-pwrite") {
        vec![3, "rt_b_fd_pwrite", "rt_clo_fd_pwrite"]
    } else if (name == "fd-write-append") {
        vec![2, "rt_b_fd_write_append", "rt_clo_fd_write_append"]
    } else if (name == "fd-pread-u8") {
        vec![3, "rt_b_fd_pread_u8", "rt_clo_fd_pread_u8"]
    } else if (name == "fd-pwrite-u8") {
        vec![5, "rt_b_fd_pwrite_u8", "rt_clo_fd_pwrite_u8"]
    } else if (name == "fd-fdatasync") {
        vec![1, "rt_b_fd_fdatasync", "rt_clo_fd_fdatasync"]
    } else if (name == "fd-ftruncate") {
        vec![2, "rt_b_fd_ftruncate", "rt_clo_fd_ftruncate"]
    } else if (name == "fd-fsync-dir") {
        vec![1, "rt_b_fd_fsync_dir", "rt_clo_fd_fsync_dir"]
    } else if (name == "fd-flock") {
        vec![2, "rt_b_fd_flock", "rt_clo_fd_flock"]
    } else if (name == "fd-mmap-ro") {
        vec![3, "rt_b_fd_mmap_ro", "rt_clo_fd_mmap_ro"]
    } else if (name == "fd-munmap") {
        vec![1, "rt_b_fd_munmap", "rt_clo_fd_munmap"]
    } else if (name == "fd-mmap-len") {
        vec![1, "rt_b_fd_mmap_len", "rt_clo_fd_mmap_len"]
    } else if (name == "fd-mmap-read-u8") {
        vec![3, "rt_b_fd_mmap_read_u8", "rt_clo_fd_mmap_read_u8"]
    } else if (name == "fd-mmap-read-i64") {
        vec![2, "rt_b_fd_mmap_read_i64", "rt_clo_fd_mmap_read_i64"]
    } else if (name == "fd-mmap-read-i64-vec") {
        vec![3, "rt_b_fd_mmap_read_i64_vec", "rt_clo_fd_mmap_read_i64_vec"]
    } else if (name == "fd-mmap-read-f64-vec") {
        vec![3, "rt_b_fd_mmap_read_f64_vec", "rt_clo_fd_mmap_read_f64_vec"]
    } else {
        None
    }
}

/// Builtin table partition (`m*`): HAMT map, actor monitor, mmap, and list member ops.
pub fn xa_builtin_info_m(name: Val) -> Val {
    if (name == "mod") {
        vec![2, "rt_mod2", "rt_clo_mod"]
    } else if (name == "member") {
        vec![2, "rt_b_member", "rt_clo_member"]
    } else if (name == "make-map") {
        vec![0, "rt_b_make_map", "rt_clo_make_map"]
    } else if (name == "map") {
        vec![-1, "rt_b_map_new", "rt_clo_map"]
    } else if (name == "make-pid") {
        vec![2, "rt_b_make_pid", "rt_clo_make_pid"]
    } else if (name == "map-get") {
        vec![2, "rt_b_map_get", "rt_clo_map_get"]
    } else if (name == "map-put") {
        vec![3, "rt_b_map_put", "rt_clo_map_put"]
    } else if (name == "map-has") {
        vec![2, "rt_b_map_has", "rt_clo_map_has"]
    } else if (name == "map-del") {
        vec![2, "rt_b_map_del", "rt_clo_map_del"]
    } else if (name == "map-len") {
        vec![1, "rt_b_map_len", "rt_clo_map_len"]
    } else if (name == "map-keys") {
        vec![1, "rt_b_map_keys", "rt_clo_map_keys"]
    } else if (name == "mapp") {
        vec![1, "rt_b_mapp", "rt_clo_mapp"]
    } else if (name == "map-from-pairs") {
        vec![1, "rt_b_map_from_pairs", "rt_clo_map_from_pairs"]
    } else if (name == "map-merge") {
        vec![2, "rt_b_map_merge", "rt_clo_map_merge"]
    } else if (name == "monitor") {
        vec![1, "rt_b_monitor", "rt_clo_monitor"]
    } else if (name == "mmap-file") {
        vec![1, "rt_b_mmap_file", "rt_clo_mmap_file"]
    } else {
        None
    }
}

/// Builtin table partition (`n*`): null/not/number predicates, nth, and distributed node ops.
pub fn xa_builtin_info_n(name: Val) -> Val {
    if (name == "null") {
        vec![1, "rt_b_null", "rt_clo_null"]
    } else if (name == "not") {
        vec![1, "rt_b_not", "rt_clo_not"]
    } else if (name == "numberp") {
        vec![1, "rt_b_numberp", "rt_clo_numberp"]
    } else if (name == "nth") {
        vec![2, "rt_b_nth", "rt_clo_nth"]
    } else if (name == "number-to-string") {
        vec![1, "rt_b_number_to_string", "rt_clo_number_to_string"]
    } else if (name == "node-listen") {
        vec![2, "rt_b_node_listen", "rt_clo_node_listen"]
    } else if (name == "node-connect") {
        vec![3, "rt_b_node_connect", "rt_clo_node_connect"]
    } else {
        None
    }
}

/// Builtin table partition (`p*`): pair/pid predicates, I/O print, parallel map/fold, and Lisp parser.
pub fn xa_builtin_info_p(name: Val) -> Val {
    if (name == "put") {
        vec![3, "rt_b_put", "rt_clo_put"]
    } else if (name == "pairp") {
        vec![1, "rt_b_pairp", "rt_clo_pairp"]
    } else if (name == "print") {
        vec![-1, "rt_b_print", "rt_clo_print"]
    } else if (name == "print-err") {
        vec![-1, "rt_b_print_err", "rt_clo_print_err"]
    } else if (name == "pidp") {
        vec![1, "rt_b_pidp", "rt_clo_pidp"]
    } else if (name == "pmap") {
        vec![2, "rt_b_pmap", "rt_clo_pmap"]
    } else if (name == "pmap-vec") {
        vec![2, "rt_b_pmap_vec", "rt_clo_pmap_vec"]
    } else if (name == "pfold") {
        vec![4, "rt_b_pfold", "rt_clo_pfold"]
    } else if (name == "parse-lisp") {
        vec![1, "rt_b_parse_lisp", "rt_clo_parse_lisp"]
    } else if (name == "proc-spawn") {
        vec![1, "rt_b_proc_spawn", "rt_clo_proc_spawn"]
    } else if (name == "proc-write") {
        vec![2, "rt_b_proc_write", "rt_clo_proc_write"]
    } else if (name == "proc-read-line") {
        vec![1, "rt_b_proc_read_line", "rt_clo_proc_read_line"]
    } else if (name == "proc-wait") {
        vec![1, "rt_b_proc_wait", "rt_clo_proc_wait"]
    } else {
        None
    }
}

/// Builtin table partition (`r*`): list reverse, file/stdin reads, and actor mailbox recv.
pub fn xa_builtin_info_r(name: Val) -> Val {
    if (name == "reverse") {
        vec![1, "rt_b_reverse", "rt_clo_reverse"]
    } else if (name == "read-file") {
        vec![1, "rt_b_read_file", "rt_clo_read_file"]
    } else if (name == "read-line") {
        vec![0, "rt_b_read_line", "rt_clo_read_line"]
    } else if (name == "recv") {
        vec![0, "rt_b_recv", "rt_clo_recv"]
    } else if (name == "recv-timeout") {
        vec![1, "rt_b_recv_timeout", "rt_clo_recv_timeout"]
    } else {
        None
    }
}

/// Builtin table partition (`st*`): string inspection, search, join, and conversion primitives.
pub fn xa_builtin_info_st(name: Val) -> Val {
    if (name == "strbuf-new") {
        vec![1, "rt_b_strbuf_new", "rt_clo_strbuf_new"]
    } else if (name == "strbufp") {
        vec![1, "rt_b_strbufp", "rt_clo_strbufp"]
    } else if (name == "strbuf-len") {
        vec![1, "rt_b_strbuf_len", "rt_clo_strbuf_len"]
    } else if (name == "strbuf-push-byte!") {
        vec![2, "rt_b_strbuf_push_byte", "rt_clo_strbuf_push_byte"]
    } else if (name == "strbuf-push-str!") {
        vec![2, "rt_b_strbuf_push_str", "rt_clo_strbuf_push_str"]
    } else if (name == "strbuf-push-slice!") {
        vec![4, "rt_b_strbuf_push_slice", "rt_clo_strbuf_push_slice"]
    } else if (name == "strbuf-push-backref!") {
        vec![3, "rt_b_strbuf_push_backref", "rt_clo_strbuf_push_backref"]
    } else if (name == "strbuf-push-i64!") {
        vec![2, "rt_b_strbuf_push_i64", "rt_clo_strbuf_push_i64"]
    } else if (name == "strbuf-to-str") {
        vec![1, "rt_b_strbuf_to_str", "rt_clo_strbuf_to_str"]
    } else if (name == "strbuf-clear!") {
        vec![1, "rt_b_strbuf_clear", "rt_clo_strbuf_clear"]
    } else if (name == "str") {
        vec![1, "rt_b_str", "rt_clo_str"]
    } else if (name == "stringp") {
        vec![1, "rt_b_stringp", "rt_clo_stringp"]
    } else if (name == "string-length") {
        vec![1, "rt_b_string_length", "rt_clo_string_length"]
    } else if (name == "string-ref") {
        vec![2, "rt_b_string_ref", "rt_clo_string_ref"]
    } else if (name == "string-append") {
        vec![-1, "rt_b_string_append", "rt_clo_string_append"]
    } else if (name == "string-downcase") {
        vec![1, "rt_b_string_downcase", "rt_clo_string_downcase"]
    } else if (name == "string-to-symbol") {
        vec![1, "rt_b_string_to_symbol", "rt_clo_string_to_symbol"]
    } else if (name == "string-to-number") {
        vec![1, "rt_b_string_to_number", "rt_clo_string_to_number"]
    } else if (name == "string-eq-at") {
        vec![3, "rt_b_string_eq_at", "rt_clo_string_eq_at"]
    } else if (name == "string-find") {
        vec![3, "rt_b_string_find", "rt_clo_string_find"]
    } else if (name == "string-join") {
        vec![2, "rt_b_string_join", "rt_clo_string_join"]
    } else {
        None
    }
}

/// Builtin table partition (`sy*`): symbol conversions and Linux filesystem/process syscalls.
pub fn xa_builtin_info_sy(name: Val) -> Val {
    if (name == "sym") {
        vec![1, "rt_b_sym", "rt_clo_sym"]
    } else if (name == "symbolp") {
        vec![1, "rt_b_symbolp", "rt_clo_symbolp"]
    } else if (name == "symbol-to-string") {
        vec![1, "rt_b_symbol_to_string", "rt_clo_symbol_to_string"]
    } else if (name == "sys-argv") {
        vec![0, "rt_b_sys_argv", "rt_clo_sys_argv"]
    } else if (name == "sys-stat") {
        vec![1, "rt_b_sys_stat", "rt_clo_sys_stat"]
    } else if (name == "sys-random-bytes") {
        vec![1, "rt_b_sys_random_bytes", "rt_clo_sys_random_bytes"]
    } else if (name == "sys-lstat") {
        vec![1, "rt_b_sys_lstat", "rt_clo_sys_lstat"]
    } else if (name == "sys-readlink") {
        vec![1, "rt_b_sys_readlink", "rt_clo_sys_readlink"]
    } else if (name == "sys-getcwd") {
        vec![0, "rt_b_sys_getcwd", "rt_clo_sys_getcwd"]
    } else if (name == "sys-mkdir") {
        vec![1, "rt_b_sys_mkdir", "rt_clo_sys_mkdir"]
    } else if (name == "sys-rename") {
        vec![2, "rt_b_sys_rename", "rt_clo_sys_rename"]
    } else if (name == "sys-unlink") {
        vec![1, "rt_b_sys_unlink", "rt_clo_sys_unlink"]
    } else if (name == "sys-time-ns") {
        vec![0, "rt_b_sys_time_ns", "rt_clo_sys_time_ns"]
    } else if (name == "sys-readdir") {
        vec![1, "rt_b_sys_readdir", "rt_clo_sys_readdir"]
    } else if (name == "sys-exec") {
        vec![2, "rt_b_sys_exec", "rt_clo_sys_exec"]
    } else if (name == "sys-fd-read-ptr") {
        vec![3, "rt_b_sys_fd_read_ptr", "rt_clo_sys_fd_read_ptr"]
    } else if (name == "sys-fd-read-exact-ptr") {
        vec![3, "rt_b_sys_fd_read_exact_ptr", "rt_clo_sys_fd_read_exact_ptr"]
    } else if (name == "sys-fd-write-ptr") {
        vec![3, "rt_b_sys_fd_write_ptr", "rt_clo_sys_fd_write_ptr"]
    } else if (name == "sys-fd-read-bytes") {
        vec![2, "rt_b_sys_fd_read_bytes", "rt_clo_sys_fd_read_bytes"]
    } else if (name == "sys-fd-write-bytes") {
        vec![4, "rt_b_sys_fd_write_bytes", "rt_clo_sys_fd_write_bytes"]
    } else {
        None
    }
}

/// Builtin table partition (`sl*`): zero-copy string slice primitives.
pub fn xa_builtin_info_sl(name: Val) -> Val {
    if (name == "slice") {
        vec![3, "rt_b_slice", "rt_clo_slice"]
    } else if (name == "slicep") {
        vec![1, "rt_b_slicep", "rt_clo_slicep"]
    } else if (name == "slice-len") {
        vec![1, "rt_b_slice_len", "rt_clo_slice_len"]
    } else if (name == "slice-ref") {
        vec![2, "rt_b_slice_ref", "rt_clo_slice_ref"]
    } else if (name == "slice-to-string") {
        vec![1, "rt_b_slice_to_string", "rt_clo_slice_to_string"]
    } else if (name == "slice-to-symbol") {
        vec![1, "rt_b_slice_to_symbol", "rt_clo_slice_to_symbol"]
    } else if (name == "slice-eq") {
        vec![2, "rt_b_slice_eq", "rt_clo_slice_eq"]
    } else {
        None
    }
}

/// Second-char dispatcher for `s*` builtins (`st*`, `sy*`, `sl*`, `sha256`, `shm-ring-*`, `sub`, `spawn`, `self`, `send`).
pub fn xa_builtin_info_s(name: Val) -> Val {
    if (name.len() < 2) {
        None
    } else {
        match al_at(name, 1) {
            116 => {
                xa_builtin_info_st(name)
            }
            104 => {
                if (name == "sha256") {
                    vec![1, "rt_b_sha256", "rt_clo_sha256"]
                } else if (name == "shm-ring-attach") {
                    vec![1, "rt_b_shm_ring_attach", "rt_clo_shm_ring_attach"]
                } else if (name == "shm-ring-call") {
                    vec![3, "rt_b_shm_ring_call", "rt_clo_shm_ring_call"]
                } else if (name == "shm-ring-close") {
                    vec![1, "rt_b_shm_ring_close", "rt_clo_shm_ring_close"]
                } else {
                    None
                }
            }
            121 => {
                xa_builtin_info_sy(name)
            }
            108 => {
                xa_builtin_info_sl(name)
            }
            117 => {
                if ((name == "substring") || (name == "sub")) {
                    vec![3, "rt_b_substring", "rt_clo_substring"]
                } else {
                    None
                }
            }
            112 => {
                if (name == "spawn") {
                    vec![2, "rt_b_spawn", "rt_clo_spawn"]
                } else {
                    None
                }
            }
            101 => {
                if (name == "self") {
                    vec![0, "rt_b_self", "rt_clo_self"]
                } else if (name == "send") {
                    vec![2, "rt_b_send", "rt_clo_send"]
                } else {
                    None
                }
            }
            _ => {
                None
            }
        }
    }
}

/// Builtin table partition (`v*`): boxed polymorphic vector primitives.
pub fn xa_builtin_info_v(name: Val) -> Val {
    if (name == "vec") {
        vec![-1, "rt_b_vec", "rt_clo_vec"]
    } else if (name == "vec-ref") {
        vec![2, "rt_b_vec_ref", "rt_clo_vec_ref"]
    } else if (name == "vec-set") {
        vec![3, "rt_b_vec_set", "rt_clo_vec_set"]
    } else if (name == "vec-len") {
        vec![1, "rt_b_vec_len", "rt_clo_vec_len"]
    } else if (name == "vecp") {
        vec![1, "rt_b_vecp", "rt_clo_vecp"]
    } else {
        None
    }
}

/// Builtin table partition (`i32*`): unboxed i32-vec constructors, element ops, and reductions.
pub fn xa_builtin_info_i32(name: Val) -> Val {
    if (name == "i32-vec-make") {
        vec![2, "rt_b_i32_vec_make", "rt_clo_i32_vec_make"]
    } else if (name == "i32-vec-from-list") {
        vec![1, "rt_b_i32_vec_from_list", "rt_clo_i32_vec_from_list"]
    } else if (name == "i32-vecp") {
        vec![1, "rt_b_i32_vecp", "rt_clo_i32_vecp"]
    } else if (name == "i32-vec-len") {
        vec![1, "rt_b_i32_vec_len", "rt_clo_i32_vec_len"]
    } else if (name == "i32-vec-ref") {
        vec![2, "rt_b_i32_vec_ref", "rt_clo_i32_vec_ref"]
    } else if (name == "i32-vec-set") {
        vec![3, "rt_b_i32_vec_set", "rt_clo_i32_vec_set"]
    } else if (name == "i32-vec-add") {
        vec![2, "rt_b_i32_vec_add", "rt_clo_i32_vec_add"]
    } else if (name == "i32-vec-dot") {
        vec![2, "rt_b_i32_vec_dot", "rt_clo_i32_vec_dot"]
    } else if (name == "i32-vec-sum") {
        vec![1, "rt_b_i32_vec_sum", "rt_clo_i32_vec_sum"]
    } else {
        None
    }
}

/// Builtin table partition (`i*`): `int` conversion, the exact-integer predicate, unboxed `i64-vec*`, and fallback to `i32-vec*`.
pub fn xa_builtin_info_i(name: Val) -> Val {
    if (name == "int") {
        vec![1, "rt_b_int", "rt_clo_int"]
    } else if (name == "integerp") {
        vec![1, "rt_b_numberp", "rt_clo_numberp"]
    } else if (name == "i64-vec-make") {
        vec![2, "rt_b_i64_vec_make", "rt_clo_i64_vec_make"]
    } else if (name == "i64-vec-from-list") {
        vec![1, "rt_b_i64_vec_from_list", "rt_clo_i64_vec_from_list"]
    } else if (name == "i64-vec-len") {
        vec![1, "rt_b_i64_vec_len", "rt_clo_i64_vec_len"]
    } else if (name == "i64-vec-ref") {
        vec![2, "rt_b_i64_vec_ref", "rt_clo_i64_vec_ref"]
    } else if (name == "i64-vec-set") {
        vec![3, "rt_b_i64_vec_set", "rt_clo_i64_vec_set"]
    } else if (name == "i64-vec-sum") {
        vec![1, "rt_b_i64_vec_sum", "rt_clo_i64_vec_sum"]
    } else if (name == "i64-vecp") {
        vec![1, "rt_b_i64_vecp", "rt_clo_i64_vecp"]
    } else {
        xa_builtin_info_i32(name)
    }
}

/// Builtin table partition (`u8*`): unboxed byte-vector (`u8-vec`) constructors, indexing, find, and sum.
pub fn xa_builtin_info_u8(name: Val) -> Val {
    if (name == "u8-vec-make") {
        vec![2, "rt_b_u8_vec_make", "rt_clo_u8_vec_make"]
    } else if (name == "u8-vec-from-list") {
        vec![1, "rt_b_u8_vec_from_list", "rt_clo_u8_vec_from_list"]
    } else if (name == "u8-vecp") {
        vec![1, "rt_b_u8_vecp", "rt_clo_u8_vecp"]
    } else if (name == "u8-vec-len") {
        vec![1, "rt_b_u8_vec_len", "rt_clo_u8_vec_len"]
    } else if (name == "u8-vec-ref") {
        vec![2, "rt_b_u8_vec_ref", "rt_clo_u8_vec_ref"]
    } else if (name == "u8-vec-set") {
        vec![3, "rt_b_u8_vec_set", "rt_clo_u8_vec_set"]
    } else if (name == "u8-vec-copy-str") {
        vec![3, "rt_b_u8_vec_copy_str", "rt_clo_u8_vec_copy_str"]
    } else if (name == "u8-vec-find") {
        vec![3, "rt_b_u8_vec_find", "rt_clo_u8_vec_find"]
    } else if (name == "u8-vec-sum") {
        vec![1, "rt_b_u8_vec_sum", "rt_clo_u8_vec_sum"]
    } else {
        None
    }
}

/// Builtin table partition (`u*`): Unix-domain socket I/O primitives with fallback to `u8-vec*`.
pub fn xa_builtin_info_u(name: Val) -> Val {
    if (name == "unix-listen") {
        vec![1, "rt_b_unix_listen", "rt_clo_unix_listen"]
    } else if (name == "unix-accept") {
        vec![1, "rt_b_unix_accept", "rt_clo_unix_accept"]
    } else if (name == "unix-connect") {
        vec![1, "rt_b_unix_connect", "rt_clo_unix_connect"]
    } else if (name == "unix-read-line") {
        vec![1, "rt_b_unix_read_line", "rt_clo_unix_read_line"]
    } else if (name == "unix-read-line-bounded") {
        vec![3, "rt_b_unix_read_line_bounded", "rt_clo_unix_read_line_bounded"]
    } else if (name == "unix-write") {
        vec![2, "rt_b_unix_write", "rt_clo_unix_write"]
    } else if (name == "unix-write-bounded") {
        vec![3, "rt_b_unix_write_bounded", "rt_clo_unix_write_bounded"]
    } else if (name == "unix-close") {
        vec![1, "rt_b_unix_close", "rt_clo_unix_close"]
    } else if (name == "uring-probe") {
        vec![0, "rt_b_uring_probe", "rt_clo_uring_probe"]
    } else if (name == "uring-batch-pwrite-sync") {
        vec![4, "rt_b_uring_batch_pwrite_sync", "rt_clo_uring_batch_pwrite_sync"]
    } else if (name == "uring-batch-pread-u8") {
        vec![3, "rt_b_uring_batch_pread_u8", "rt_clo_uring_batch_pread_u8"]
    } else {
        xa_builtin_info_u8(name)
    }
}

/// Builtin table partition (`__*`): internal compiler runtime hooks for `recv-match`, `par-let`, and `future`.
pub fn xa_builtin_info_under(name: Val) -> Val {
    if (name == "__xa_recv_stash_take") {
        vec![0, "rt_b_recv_stash_take", "rt_clo_recv_stash_take"]
    } else if (name == "__xa_recv_stash_put") {
        vec![1, "rt_b_recv_stash_put", "rt_clo_recv_stash_put"]
    } else if (name == "__xa_recv_deadline") {
        vec![1, "rt_b_recv_deadline", "rt_clo_recv_deadline"]
    } else if (name == "__xa_recv_mbox_raw") {
        vec![1, "rt_b_recv_mbox_raw", "rt_clo_recv_mbox_raw"]
    } else if (name == "__xa_par_run") {
        vec![1, "rt_b_par_run", "rt_clo_par_run"]
    } else if (name == "__xa_par_vec") {
        vec![-1, "rt_b_vec", "rt_clo_vec"]
    } else if (name == "__xa_par_ref") {
        vec![2, "rt_b_vec_ref", "rt_clo_vec_ref"]
    } else if (name == "__xa_future") {
        vec![1, "rt_b_future", "rt_clo_future"]
    } else {
        None
    }
}

/// First-character indexed lookup for the 142+ runtime builtins returning `(arity direct-label closure-label)` or nil.
pub fn xa_builtin_info(name: Val) -> Val {
    if (name.len() == 0) {
        None
    } else {
        match al_at(name, 0) {
            42 => {
                if (name == "*") {
                    vec![-1, "rt_b_mul", "rt_clo_mul"]
                } else {
                    None
                }
            }
            43 => {
                if (name == "+") {
                    vec![-1, "rt_b_add", "rt_clo_add"]
                } else {
                    None
                }
            }
            45 => {
                if (name == "-") {
                    vec![-1, "rt_b_sub", "rt_clo_sub"]
                } else {
                    None
                }
            }
            47 => {
                if (name == "/") {
                    vec![2, "rt_div2", "rt_clo_div"]
                } else {
                    None
                }
            }
            60 => {
                if (name == "<") {
                    vec![2, "rt_b_lt", "rt_clo_lt"]
                } else if (name == "<=") {
                    vec![2, "rt_b_le", "rt_clo_le"]
                } else {
                    None
                }
            }
            61 => {
                if (name == "=") {
                    vec![2, "rt_b_num_eq", "rt_clo_num_eq"]
                } else {
                    None
                }
            }
            62 => {
                if (name == ">") {
                    vec![2, "rt_b_gt", "rt_clo_gt"]
                } else if (name == ">=") {
                    vec![2, "rt_b_ge", "rt_clo_ge"]
                } else {
                    None
                }
            }
            95 => {
                xa_builtin_info_under(name)
            }
            97 => {
                xa_builtin_info_a(name)
            }
            98 => {
                xa_builtin_info_b(name)
            }
            99 => {
                xa_builtin_info_c(name)
            }
            100 => {
                if (name == "del") {
                    vec![2, "rt_b_map_del", "rt_clo_map_del"]
                } else {
                    None
                }
            }
            101 => {
                xa_builtin_info_e(name)
            }
            102 => {
                xa_builtin_info_f(name)
            }
            103 => {
                if (name == "get") {
                    vec![2, "rt_b_map_get", "rt_clo_map_get"]
                } else {
                    None
                }
            }
            105 => {
                xa_builtin_info_i(name)
            }
            104 => {
                if (name == "has") {
                    vec![2, "rt_b_map_has", "rt_clo_map_has"]
                } else if (name == "hmac-sha256") {
                    vec![2, "rt_b_hmac_sha256", "rt_clo_hmac_sha256"]
                } else {
                    None
                }
            }
            108 => {
                if (name == "len") {
                    vec![1, "rt_b_len", "rt_clo_len"]
                } else if (name == "list") {
                    vec![-1, "rt_b_list", "rt_clo_list"]
                } else if (name == "length") {
                    vec![1, "rt_b_length", "rt_clo_length"]
                } else {
                    None
                }
            }
            109 => {
                xa_builtin_info_m(name)
            }
            110 => {
                xa_builtin_info_n(name)
            }
            112 => {
                xa_builtin_info_p(name)
            }
            114 => {
                xa_builtin_info_r(name)
            }
            115 => {
                xa_builtin_info_s(name)
            }
            117 => {
                xa_builtin_info_u(name)
            }
            118 => {
                xa_builtin_info_v(name)
            }
            119 => {
                if (name == "write-file") {
                    vec![2, "rt_b_write_file", "rt_clo_write_file"]
                } else if (name == "write-stdout") {
                    vec![1, "rt_b_write_stdout", "rt_clo_write_stdout"]
                } else {
                    None
                }
            }
            120 => {
                if (name == "xa-jit-call") {
                    vec![3, "rt_b_xa_jit_call", "rt_clo_xa_jit_call"]
                } else if (name == "xa-jit-sandbox") {
                    vec![-1, "rt_b_xa_jit_sandbox", "rt_clo_xa_jit_sandbox"]
                } else if (name == "xa-jit-sandbox-stats") {
                    vec![-1, "rt_b_xa_jit_sandbox_stats", "rt_clo_xa_jit_sandbox_stats"]
                } else if (name == "xa-jit-sandbox-isolated") {
                    vec![-1, "rt_b_xa_jit_sandbox_isolated", "rt_clo_xa_jit_sandbox_isolated"]
                } else if (name == "xa-write-elf-raw") {
                    vec![2, "rt_b_write_elf_raw", "rt_clo_write_elf_raw"]
                } else if (name == "xa-try") {
                    vec![1, "rt_b_xa_try", "rt_clo_xa_try"]
                } else {
                    None
                }
            }
            _ => {
                None
            }
        }
    }
}

/// Accepted argument-count range (min . max, max -1 = unbounded) of a builtin. Fixed-arity entries accept exactly
/// their table arity; the variadic (-1) entries are listed here from their runtime implementations.
pub fn xa_builtin_arity_range(name: Val, arity: Val) -> Val {
    if (arity >= 0) {
        cons(arity, arity)
    } else if (name == "-") {
        cons(1, -1)
    } else if (name == "apply") {
        cons(2, -1)
    } else if (name == "funcall") {
        cons(1, -1)
    } else if (name == "fx-") {
        cons(1, 2)
    } else if ((name == "xa-jit-sandbox") || (name == "xa-jit-sandbox-stats")) {
        cons(6, 6)
    } else if (name == "xa-jit-sandbox-isolated") {
        cons(6, 7)
    } else {
        cons(0, -1)
    }
}

/// Formats and raises a compile-time arity mismatch error from an `(min . max)` range and actual count.
pub fn xa_arity_error(name: Val, rng: Val, argc: Val) -> Val {
    panic!("{}", concat("Arity mismatch: ", concat(name, concat(" expects ", concat((if (head(rng) == tail(rng)) { concat(head(rng).to_string(), (if (head(rng) == 1) { " argument" } else { " arguments" })) } else { (if (tail(rng) < 0) { concat("at least ", concat(head(rng).to_string(), (if (head(rng) == 1) { " argument" } else { " arguments" }))) } else { concat(head(rng).to_string(), concat(" to ", concat(tail(rng).to_string(), " arguments"))) }) }), concat(", got ", argc.to_string()))))));
}

/// Verifies an argument count satisfies an `(min . max)` range (negative max = unbounded), failing on mismatch.
pub fn xa_arity_check(name: Val, rng: Val, argc: Val) -> Val {
    if ((argc >= head(rng)) && ((tail(rng) < 0) || (argc <= tail(rng)))) {
        true
    } else {
        xa_arity_error(name, rng, argc)
    }
}

/// Recognizes container base types eligible for `!T` affine uniqueness ownership and FBIP in-place updates.
pub fn xa_type_fbip_base_p(s: Val) -> Val {
    (
        (s == "strbuf") ||
        (
            (s == "vec") ||
            (
                (s == "map") ||
                (
                    (s == "i64-vec") ||
                    ((s == "f64-vec") || ((s == "f32-vec") || ((s == "i32-vec") || (s == "u8-vec"))))
                )
            )
        )
    )
}

/// Recognizes the five packed length-indexed vector constructors, whose element type is fixed by the kind
/// itself so `(f64-vec N)` takes only the compile-time length.
pub fn xa_vecn_packed_kind_p(s: Val) -> Val {
    (
        (s == "f64-vec") ||
        ((s == "i64-vec") || ((s == "f32-vec") || ((s == "i32-vec") || (s == "u8-vec"))))
    )
}

/// Upper bound on a compile-time vector length index; it keeps `(vec T N)` lengths inside the fixnum range
/// every static length computation (index bounds, descriptor strings) assumes.
pub fn xa_vecn_max_len() -> Val {
    1048576
}

/// Tests whether `n` is a usable compile-time vector length literal (a non-negative fixnum within the budget).
pub fn xa_vecn_len_ok_p(n: Val) -> Val {
    (numberp(n) && (f64p(n).is_none() && ((n >= 0) && (n <= xa_vecn_max_len()))))
}

/// Element type term of a packed length-indexed vector kind (`f64`-valued vs `i64`-valued lanes).
pub fn xa_vecn_packed_elem(kind: Val) -> Val {
    if ((kind == "f64-vec") || (kind == "f32-vec")) {
        "f64"
    } else {
        "i64"
    }
}

/// Runtime descriptor prefix of a length-indexed vector kind, the locked `xa-norm-type` contract shared with
/// the AIR lowering and evaluator guards (`(f64-vec 16)` -> `"f64vn:16"`).
pub fn xa_vecn_desc_pfx(kind: Val) -> Val {
    if (kind == "vec") {
        "vecn:"
    } else if (kind == "f64-vec") {
        "f64vn:"
    } else if (kind == "i64-vec") {
        "i64vn:"
    } else if (kind == "f32-vec") {
        "f32vn:"
    } else if (kind == "i32-vec") {
        "i32vn:"
    } else {
        "u8vn:"
    }
}

/// Builds the runtime descriptor string of a length-indexed vector type.
pub fn xa_vecn_desc(kind: Val, n: Val) -> Val {
    concat(xa_vecn_desc_pfx(kind), n.to_string())
}

/// Recovers the vector kind of a length-indexed runtime descriptor string, or `nil` for any other type code.
pub fn xa_typ_vecn_kind(tp: Val) -> Val {
    if (stringp(tp).is_none() || (tp.len() < 6)) {
        None
    } else if ((&tp[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "vecn:") {
        "vec"
    } else if ((&tp[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "f64vn:") {
        "f64-vec"
    } else if ((&tp[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "i64vn:") {
        "i64-vec"
    } else if ((&tp[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "f32vn:") {
        "f32-vec"
    } else if ((&tp[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "i32vn:") {
        "i32-vec"
    } else if ((&tp[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "u8vn:") {
        "u8-vec"
    } else {
        None
    }
}

/// Tests whether a runtime descriptor string is length-indexed.
pub fn xa_typ_is_vecn_p(tp: Val) -> Val {
    (!xa_typ_vecn_kind(tp).is_none())
}

/// Parses the declared length out of a length-indexed runtime descriptor string.
pub fn xa_typ_vecn_len(tp: Val) -> Val {
    let k = xa_typ_vecn_kind(tp);
    if k.is_none() {
        None
    } else {
        xa_parse_uint_str(
            (&tp[xa_vecn_desc_pfx(k).len()..tp.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            0,
            0
        )
    }
}

/// Recognizes the generic-unifier term of a length-indexed vector, `("vn" kind elem N)`.
pub fn xa_gtyp_vn_p(tp: Val) -> Val {
    (pairp(tp) && (head(tp) == "vn"))
}

/// Constructs the generic-unifier term of a length-indexed vector type.
pub fn xa_gtyp_mk_vn(kind: Val, elem: Val, n: Val) -> Val {
    vec!["vn", kind, elem, n]
}

/// Constructs a length-indexed vector term keeping the `'inf` marker of an INFERRED length (a `*-make`
/// call), which constant-index bounds rejection must not treat as a programmer-declared length.
pub fn xa_gtyp_mk_vn_k(kind: Val, elem: Val, n: Val, inf: Val) -> Val {
    if inf.is_none() {
        vec!["vn", kind, elem, n]
    } else {
        vec!["vn", kind, elem, n, inf]
    }
}

/// Tests whether a length-indexed vector term's length was inferred from a constructor rather than declared.
pub fn xa_gtyp_vn_inferred_p(tp: Val) -> Val {
    (!(xa_nth_safe(4, tp)).is_none())
}

/// Predicate testing whether a type symbol or string carries the `!` uniqueness-ownership prefix.
pub fn xa_type_is_unique_p(typ: Val) -> Val {
    if (symbolp(typ) || stringp(typ)) {
        let s = (if stringp(typ) { typ } else { typ.to_string() });
        ((s.len() > 0) && (al_at(s, 0) == 33))
    } else if (pairp(typ) && symbolp(head(typ))) {
        let s = head(typ).to_string();
        ((s.len() > 0) && (al_at(s, 0) == 33))
    } else {
        None
    }
}

/// Recognizes a length-indexed vector type expression (`(vec T N)`, `(!vec T N)`, `(f64-vec N)`, `(!u8-vec N)`),
/// returning `(kind elem-raw raw-N)` with the length argument still unvalidated, else `nil`.
pub fn xa_vecn_parse(typ: Val) -> Val {
    if (pairp(typ).is_none() || symbolp(head(typ)).is_none() || xa_proper_list_p(typ).is_none()) {
        None
    } else {
        let raw = string_downcase(head(typ).to_string());
        let kind = if ((raw.len() > 1) && (al_at(raw, 0) == 33)) {
            (&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            raw
        };
        let args = tail(typ);
        let argc = xa_list_len(args);
        if ((kind == "vec") && (argc == 2) && al_truthy(&(xa_vecn_int_lit_p(nth(1, args))))) {
            vec![kind, nth(0, args), nth(1, args)]
        } else if (al_truthy(&(xa_vecn_packed_kind_p(kind))) &&
            (argc == 1) &&
            al_truthy(&(xa_vecn_int_lit_p(nth(0, args))))) {
            vec![kind, None, nth(0, args)]
        } else {
            None
        }
    }
}

/// Tests whether a type argument is an integer literal, the only shape that turns `(vec T x)` into a
/// length-indexed vector instead of the historical wrong-arity diagnostic.
pub fn xa_vecn_int_lit_p(n: Val) -> Val {
    (numberp(n) && f64p(n).is_none())
}

/// Validates the length argument of a parsed length-indexed vector type, raising a compile-time error for a
/// negative or over-budget `N`.
pub fn xa_vecn_check_len(pr: Val, typ: Val) -> Val {
    let n = nth(2, pr);
    if al_truthy(&(xa_vecn_len_ok_p(n))) {
        n
    } else {
        panic!("{}", concat("Type error: ", concat(nth(0, pr), concat(" length must be a non-negative integer literal <= 1048576, got ", (nth(2, pr)).to_string()))));
    }
}

/// Strips the `!` prefix and enforces that only FBIP-capable container types carry uniqueness annotations.
pub fn xa_type_unique_base(typ: Val) -> Val {
    if (symbolp(typ) || stringp(typ)) {
        let s = (if stringp(typ) { typ } else { typ.to_string() });
        let base = if (s.len() > 1) {
            string_downcase((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            ""
        };
        if al_truthy(&(xa_type_fbip_base_p(base))) {
            base
        } else {
            panic!("{}", "Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec");
        }
    } else if (pairp(typ) && symbolp(head(typ))) {
        if xa_proper_list_p(typ).is_none() {
            panic!("{}", concat("Type error: invalid unique parameterized type ", typ.to_string()));
        } else {
            let s = head(typ).to_string();
            let base = if (s.len() > 1) {
                string_downcase((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            } else {
                ""
            };
            let argc = xa_list_len(tail(typ));
            if (base == "vec") {
                if (argc == 1) {
                    "vec"
                } else if ((argc == 2) && (!xa_vecn_parse(typ).is_none())) {
                    "vec"
                } else {
                    panic!("{}", concat("Type error: Type !vec expects 1 type argument, got ", argc.to_string()));
                }
            } else if (base == "map") {
                if (argc == 2) {
                    "map"
                } else {
                    panic!("{}", concat("Type error: Type !map expects 2 type arguments, got ", argc.to_string()));
                }
            } else if (al_truthy(&(xa_vecn_packed_kind_p(base))) && (argc == 1) && (!xa_vecn_parse(typ).is_none())) {
                base
            } else {
                panic!("{}", concat("Uniqueness annotation ! parameterized form only supported on (!vec T), (!vec T N), (!map K V) and (!f64-vec N), got ", s));
            }
        }
    } else {
        panic!("{}", "Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec");
    }
}

/// Recognizes built-in parameterized type constructors (`vec`, `list`, `pvec`, `map`, `pair`, `values`, `fn`, `struct`, `?`, `tuple`, `future`, `pid`, `or`).
pub fn xa_builtin_type_ctor_p(s: Val) -> Val {
    (
        (s == "vec") ||
        (
            (s == "list") ||
            (
                (s == "pvec") ||
                (
                    (s == "map") ||
                    (
                        (s == "pair") ||
                        (
                            (s == "values") ||
                            (
                                (s == "fn") ||
                                (
                                    (s == "struct") ||
                                    ((s == "?") || ((s == "tuple") || ((s == "future") || ((s == "pid") || (s == "or")))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Recognizes the Wave-T11 numeric type names `num` / `number`. They are ordinary built-in types that any
/// declaration may still shadow (a pre-existing `(trait (Num a) ...)` or `(type num i64)` keeps working), so
/// they stay out of the reserved-name list and are recognized as atomic type arguments here instead.
pub fn xa_numeric_type_name_p(s: Val) -> Val {
    ((s == "num") || (s == "number"))
}

/// Recognizes reserved built-in type names so generic declarations reject them as type parameter names.
pub fn xa_builtin_type_name_p(s: Val) -> Val {
    xa_str_in(s, "any", "t", "nil", "_", "i64", "int", "fixnum", "f64", "float", "bool", "boolean", "str", "string", "sym", "symbol", "slice", "strbuf", "f64-vec", "i64-vec", "f32-vec", "i32-vec", "u8-vec", "vec", "vector", "pvec", "map", "pid", "pair", "list", "fn", "function", "values", "struct", "data", "type", "module", "import", "?", "tuple", "future", "or")
}

/// True for the two Wave-T11 numeric-tower spellings. They name the `num` primitive in every signature, but a
/// user program may still declare a `Num` struct, ADT, alias or trait that shadows them, so they are kept out
/// of `xa-builtin-type-name-p`, which is what guards declaration names.
pub fn xa_num_prim_name_p(s: Val) -> Val {
    ((s == "num") || (s == "number"))
}

/// True for every name a type annotation resolves to a primitive: the builtin type names plus `num` and
/// `number`. This is the predicate a type-parameter name is rejected against, so `(trait (Ord num) ...)`,
/// `(def (pick (num Ord)) ...)` and `(impl ((num Show)) ...)` are refused exactly as `alien-eval` and
/// `alien-verify` refuse them.
pub fn xa_prim_type_name_p(s: Val) -> Val {
    al_or(xa_builtin_type_name_p(s), || xa_num_prim_name_p(s))
}

/// True when the program declares a struct, ADT or type alias named `s`. The normalizer is handed two shapes
/// of declaration table: the `__typ_decl:` map macro expansion builds, and the `struct:` / `data:` /
/// ` ?typmeta:` keys of the struct-type table the later passes carry. Only `num` and `number` ever need this
/// question asked, so both shapes are consulted rather than threading a flag through every caller.
pub fn xa_tdecl_any_p(s: Val, stbl: Val) -> Val {
    (
        (!stbl.is_none()) &&
        (
            (!(xa_avl_get(concat("__typ_decl:", s), stbl)).is_none()) ||
            (
                (!(xa_sb_get_val(concat(" ?typmeta:", s), stbl)).is_none()) ||
                (
                    (!(xa_sb_has_p(concat("data:", s), stbl)).is_none()) ||
                    (!(xa_sb_has_p(concat("struct:", s), stbl)).is_none())
                )
            )
        )
    )
}

/// True when `s` names a primitive *here*: as `xa-prim-type-name-p`, except that a `num` or `number` the
/// program declares a struct, ADT or alias for resolves to that declaration instead. Recognition sites ask
/// this one so a user `(struct Num (v i64))` shadows the primitive cleanly.
pub fn xa_prim_type_name_in_p(s: Val, stbl: Val, isstypes: Val) -> Val {
    al_or(
        xa_builtin_type_name_p(s),
        || if al_truthy(&(xa_num_prim_name_p(s))) {
            ((xa_lookup_tdecl_info(s, stbl, isstypes)).is_none() && (xa_tdecl_any_p(s, stbl)).is_none())
        } else {
            None
        }
    )
}

/// Tail-recursive scan locating the final `/` in a qualified name to separate module prefix from local name.
pub fn xa_split_mod_prefix_loop(s: String, i: i64, last: i64) -> XaCompAnaStrPair {
    if (i >= s.len()) {
        if (last < 0) {
            cons("", s)
        } else {
            cons(
                (&s[0..(last + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&s[(last + 1)..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        }
    } else {
        xa_split_mod_prefix_loop(s, (i + 1), (if (al_at(s, i) == 47) { i } else { last }))
    }
}

/// Splits a qualified name into `(mod-prefix-with-slash . base-name)` so generated helpers preserve module scope.
pub fn xa_split_mod_prefix(s: String) -> XaCompAnaStrPair {
    xa_split_mod_prefix_loop(s, 0, -1)
}

/// Builds an AVL membership set from a list of strings for O(log n) type-parameter and name lookups.
pub fn xa_str_list_to_avl(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_str_list_to_avl(tail(xs), xa_avl_put(head(xs), true, acc))
    }
}

/// Tail-recursively checks that a list is nil-terminated (rejecting improper dotted lists).
pub fn xa_proper_list_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xa_proper_list_p(tail(xs))
    } else {
        None
    }
}

/// Validates generic type parameters on `struct`/`data` headers, rejecting non-symbols, `!`, `/`, builtins, and dups.
pub fn xa_parse_tparams_loop(ps: Val, nstr: Val, seen: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        if symbolp(p).is_none() {
            panic!("{}", concat("Type error: invalid type parameter ", concat(p.to_string(), concat(" in ", nstr))));
        } else {
            let raw = p.to_string();
            let low = string_downcase(raw);
            if ((raw.len() == 0) ||
                (al_at(raw, 0) == 33) ||
                (string_find(raw, "/", 0) >= 0) ||
                al_truthy(&(xa_prim_type_name_p(low)))) {
                panic!("{}", concat("Type error: invalid type parameter ", concat(raw, concat(" in ", nstr))));
            } else if (!(xa_sb_has_p(low, seen)).is_none()) {
                panic!("{}", concat("Type error: duplicate type parameter ", concat(low, concat(" in ", nstr))));
            } else {
                xa_parse_tparams_loop(tail(ps), nstr, xa_avl_put(low, true, seen), cons(low, acc))
            }
        }
    }
}

/// Validates the parameters of a `struct`/`data`/`type` header in declaration order, accepting generic type
/// parameters and `!e` effect parameters (kept with their `!` prefix) while rejecting `/`-qualified names,
/// builtin type names, concrete capabilities such as `!io` as binders, and duplicates in either namespace.
pub fn xa_parse_tparams_ord_loop(ps: Val, nstr: Val, seen_tp: Val, seen_eff: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        if symbolp(p).is_none() {
            panic!("{}", concat("Type error: invalid type parameter ", concat(p.to_string(), concat(" in ", nstr))));
        } else {
            let raw = p.to_string();
            let low = string_downcase(raw);
            if ((raw.len() == 0) || (string_find(raw, "/", 0) >= 0)) {
                panic!("{}", concat("Type error: invalid type parameter ", concat(raw, concat(" in ", nstr))));
            } else if (al_at(raw, 0) == 33) {
                let ename = if (low.len() > 1) {
                    (&low[1..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    ""
                };
                if ((ename.len() == 0) ||
                    (ename == "pure") ||
                    (ename == "unique") ||
                    al_truthy(&(xa_cap_name_valid_p(ename))) ||
                    al_truthy(&(xa_type_fbip_base_p(ename)))) {
                    panic!("{}", concat("Type error: invalid effect parameter ", concat(raw, concat(" in ", nstr))));
                } else if (!(xa_sb_has_p(ename, seen_eff)).is_none()) {
                    panic!("{}", concat("Type error: duplicate effect parameter ", concat(raw, concat(" in ", nstr))));
                } else {
                    xa_parse_tparams_ord_loop(tail(ps), nstr, seen_tp, xa_avl_put(ename, true, seen_eff), cons(low, acc))
                }
            } else if al_truthy(&(xa_prim_type_name_p(low))) {
                panic!("{}", concat("Type error: invalid type parameter ", concat(raw, concat(" in ", nstr))));
            } else if (!(xa_sb_has_p(low, seen_tp)).is_none()) {
                panic!("{}", concat("Type error: duplicate type parameter ", concat(low, concat(" in ", nstr))));
            } else {
                xa_parse_tparams_ord_loop(tail(ps), nstr, xa_avl_put(low, true, seen_tp), seen_eff, cons(low, acc))
            }
        }
    }
}

/// Keeps only the generic type parameters of an ordered header parameter list.
pub fn xa_hdr_tparams_only(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if (al_at(head(ps), 0) == 33) {
        xa_hdr_tparams_only(tail(ps), acc)
    } else {
        xa_hdr_tparams_only(tail(ps), cons(head(ps), acc))
    }
}

/// Keeps only the effect parameters of an ordered header parameter list, without their `!` prefix.
pub fn xa_hdr_effparams_only(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if (al_at(head(ps), 0) == 33) {
        xa_hdr_effparams_only(tail(ps), cons(
            (&head(ps)[1..head(ps).len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            acc
        ))
    } else {
        xa_hdr_effparams_only(tail(ps), acc)
    }
}

/// Parses a plain or generic `(Name T1 ... !e ...)` type header into
/// `(name arity ordered-params effparams)`; `ordered-params` keeps declaration order with effect parameters
/// marked by their `!` prefix, so arity checks and positional type-argument binding stay uniform.
pub fn xa_parse_type_hdr(hdr: Val, errpfx: Val) -> Val {
    if symbolp(hdr) {
        vec![string_downcase(hdr.to_string()), 0, None, None]
    } else if (pairp(hdr) && al_truthy(&(xa_proper_list_p(hdr))) && symbolp(head(hdr))) {
        let nstr = string_downcase(head(hdr).to_string());
        if pairp(tail(hdr)).is_none() {
            panic!("{}", concat("Type error: generic ", concat(nstr, " expects at least 1 type parameter")));
        } else {
            let tps = xa_parse_tparams_ord_loop(tail(hdr), nstr, None, None, None);
            vec![nstr, xa_list_len(tps), tps, xa_hdr_effparams_only(tps, None)]
        }
    } else {
        panic!("{}", concat(errpfx, ": expected type name"));
    }
}

/// Tests whether a `(a Trait1 Trait2)` constraint list names only plain trait symbols.
pub fn xa_tr_cnames_ok_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs).is_none() {
        None
    } else if (symbolp(head(xs)) && head(xs).is_none().is_none() && xa_sym_bang_p(head(xs)).is_none()) {
        xa_tr_cnames_ok_p(tail(xs))
    } else {
        None
    }
}

/// Unwraps a trait-constrained header parameter `(a Ord)` to its bare type-parameter symbol so every
/// existing header consumer keeps seeing a plain parameter list; plain parameters pass through.
pub fn xa_tr_hdr_param_sym(p: Val, nstr: Val) -> Val {
    if pairp(p).is_none() {
        p
    } else if (al_truthy(&(xa_proper_list_p(p))) &&
        symbolp(head(p)) &&
        head(p).is_none().is_none() &&
        xa_sym_bang_p(head(p)).is_none() &&
        pairp(tail(p)) &&
        al_truthy(&(xa_tr_cnames_ok_p(tail(p))))) {
        head(p)
    } else {
        panic!("{}", concat("Type error: invalid type parameter ", concat(format_sexp(p), concat(" in ", nstr))));
    }
}

/// Validates generic type parameters and `!e` effect parameters on a `def`/`defun` header, separating them into `(tparams effparams)`.
pub fn xa_parse_fn_tparams_loop(ps: Val, nstr: Val, seen_tp: Val, seen_eff: Val, tp_acc: Val, eff_acc: Val) -> Val {
    if ps.is_none() {
        vec![reverse(tp_acc), reverse(eff_acc)]
    } else {
        let p = xa_tr_hdr_param_sym(head(ps), nstr);
        if symbolp(p).is_none() {
            panic!("{}", concat("Type error: invalid type parameter ", concat(p.to_string(), concat(" in ", nstr))));
        } else {
            let raw = p.to_string();
            let low = string_downcase(raw);
            if ((raw.len() == 0) || (string_find(raw, "/", 0) >= 0)) {
                panic!("{}", concat("Type error: invalid type parameter ", concat(raw, concat(" in ", nstr))));
            } else if (al_at(raw, 0) == 33) {
                let ename = if (low.len() > 1) {
                    (&low[1..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    ""
                };
                if ((ename.len() == 0) ||
                    (ename == "pure") ||
                    (ename == "unique") ||
                    al_truthy(&(xa_cap_name_valid_p(ename))) ||
                    al_truthy(&(xa_type_fbip_base_p(ename)))) {
                    panic!("{}", concat("Type error: invalid effect parameter ", concat(raw, concat(" in ", nstr))));
                } else if (!(xa_sb_has_p(ename, seen_eff)).is_none()) {
                    panic!("{}", concat("Type error: duplicate effect parameter ", concat(raw, concat(" in ", nstr))));
                } else {
                    xa_parse_fn_tparams_loop(tail(ps), nstr, seen_tp, xa_avl_put(ename, true, seen_eff), tp_acc, cons(ename, eff_acc))
                }
            } else if al_truthy(&(xa_prim_type_name_p(low))) {
                panic!("{}", concat("Type error: invalid type parameter ", concat(raw, concat(" in ", nstr))));
            } else if (!(xa_sb_has_p(low, seen_tp)).is_none()) {
                panic!("{}", concat("Type error: duplicate type parameter ", concat(low, concat(" in ", nstr))));
            } else {
                xa_parse_fn_tparams_loop(tail(ps), nstr, xa_avl_put(low, true, seen_tp), seen_eff, cons(low, tp_acc), eff_acc)
            }
        }
    }
}

/// Parses a plain or generic `(Name T1 ... !e ...)` function header into `(name ntparams tparams effparams)`.
pub fn xa_parse_fn_hdr(hdr: Val, errpfx: Val) -> Val {
    if symbolp(hdr) {
        vec![string_downcase(hdr.to_string()), 0, None, None]
    } else if (pairp(hdr) && al_truthy(&(xa_proper_list_p(hdr))) && symbolp(head(hdr))) {
        let nstr = string_downcase(head(hdr).to_string());
        if pairp(tail(hdr)).is_none() {
            panic!("{}", concat("Type error: generic ", concat(nstr, " expects at least 1 type parameter")));
        } else {
            let res = xa_parse_fn_tparams_loop(tail(hdr), nstr, None, None, None, None);
            let tps = nth(0, res);
            let eps = nth(1, res);
            vec![nstr, xa_list_len(tps), tps, eps]
        }
    } else {
        panic!("{}", concat(errpfx, ": expected function name"));
    }
}

/// Checks whether every element of an effect-spec list `(!c1 !e1 ...)` is a syntactically valid capability or effect var.
pub fn xa_fn_eff_list_syntax_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs).is_none() {
        None
    } else if symbolp(head(xs)) {
        let raw = head(xs).to_string();
        let low = if (raw.len() > 1) {
            string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            ""
        };
        if ((raw.len() > 1) &&
            (al_at(raw, 0) == 33) &&
            (string_find(raw, "/", 0) < 0) &&
            (!(low == "pure")) &&
            (al_truthy(&(xa_cap_name_valid_p(low))) || xa_type_fbip_base_p(low).is_none())) {
            xa_fn_eff_list_syntax_p(tail(xs))
        } else {
            None
        }
    } else {
        None
    }
}

/// Classifies a bare `!x` symbol appearing in type position: `'cap` for a concrete capability or `!pure`,
/// the lowercase variable name for an effect variable, and `nil` for a uniqueness annotation (`!vec`,
/// `!map`, `!f64-vec`, ...) or anything that is not an effect token at all.
pub fn xa_eff_token_name(x: Val) -> Val {
    if symbolp(x).is_none() {
        None
    } else {
        let raw = x.to_string();
        if ((raw.len() < 2) || (al_at(raw, 0) == 33).is_none() || (string_find(raw, "/", 0) >= 0)) {
            None
        } else {
            let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if (low == "pure") {
                sym("cap")
            } else if al_truthy(&(xa_cap_name_valid_p(low))) {
                sym("cap")
            } else if al_truthy(&(xa_type_fbip_base_p(low))) {
                None
            } else {
                low
            }
        }
    }
}

/// Predicate testing syntactic validity of a `(fn (A ...) R eff)` effect argument (`()`, `!pure`, `!cap`, `!e`, or `(!c ...)`).
pub fn xa_fn_eff_syntax_p(eff: Val) -> Val {
    if eff.is_none() {
        true
    } else if symbolp(eff) {
        let raw = eff.to_string();
        let low = if (raw.len() > 1) {
            string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            ""
        };
        if (raw.len() > 1) {
            if (al_at(raw, 0) == 33) {
                if (string_find(raw, "/", 0) < 0) {
                    if (low == "pure") {
                        true
                    } else {
                        al_or(xa_cap_name_valid_p(low), || xa_type_fbip_base_p(low).is_none())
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
    } else if (pairp(eff) && al_truthy(&(xa_proper_list_p(eff)))) {
        xa_fn_eff_list_syntax_p(eff)
    } else {
        None
    }
}

/// Parses a non-empty list of `!cap`/`!e` items inside `(fn (A ...) R (!c ...))` into `("eff" mask evars)`.
pub fn xa_parse_fn_type_eff_list(xs: Val, effset: Val, check_scope: Val, mask: Val, seen: Val, evs: Val) -> Val {
    if xs.is_none() {
        vec!["eff", mask, reverse(evs)]
    } else {
        let it = head(xs);
        if symbolp(it).is_none() {
            panic!("{}", concat("Type error: invalid fn effect specifier ", it.to_string()));
        } else {
            let raw = it.to_string();
            if ((raw.len() < 2) || (!(al_at(raw, 0) == 33)) || (string_find(raw, "/", 0) >= 0)) {
                panic!("{}", concat("Type error: invalid fn effect specifier ", raw));
            } else {
                let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                if (low == "pure") {
                    panic!("{}", "Type error: !pure cannot be combined inside an effect list");
                } else if al_truthy(&(xa_cap_name_valid_p(low))) {
                    xa_parse_fn_type_eff_list(tail(xs), effset, check_scope, (mask | xa_cap_one_mask(low)), seen, evs)
                } else if al_truthy(&(xa_type_fbip_base_p(low))) {
                    panic!("{}", concat("Type error: invalid fn effect specifier ", raw));
                } else if (al_truthy(&(check_scope)) && (effset.is_none() || (xa_sb_has_p(low, effset)).is_none())) {
                    panic!("{}", concat("Capability error: undeclared effect variable ", raw));
                } else if al_truthy(&(xa_sb_has_p(low, seen))) {
                    xa_parse_fn_type_eff_list(tail(xs), effset, check_scope, mask, seen, evs)
                } else {
                    xa_parse_fn_type_eff_list(tail(xs), effset, check_scope, mask, xa_avl_put(low, true, seen), cons(low, evs))
                }
            }
        }
    }
}

/// Parses and validates the optional 3rd effect argument of `(fn (A ...) R eff)` into `("eff" mask evars)`.
pub fn xa_parse_fn_type_eff(eff: Val, effset: Val, check_scope: Val) -> Val {
    if eff.is_none() {
        vec!["eff", 0, None]
    } else if symbolp(eff) {
        let raw = eff.to_string();
        if ((raw.len() < 2) || (!(al_at(raw, 0) == 33)) || (string_find(raw, "/", 0) >= 0)) {
            panic!("{}", concat("Type error: invalid fn effect specifier ", raw));
        } else {
            let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if (low == "pure") {
                vec!["eff", 0, None]
            } else if al_truthy(&(xa_cap_name_valid_p(low))) {
                vec!["eff", xa_cap_one_mask(low), None]
            } else if al_truthy(&(xa_type_fbip_base_p(low))) {
                panic!("{}", concat("Type error: invalid fn effect specifier ", raw));
            } else if (al_truthy(&(check_scope)) && (effset.is_none() || (xa_sb_has_p(low, effset)).is_none())) {
                panic!("{}", concat("Capability error: undeclared effect variable ", raw));
            } else {
                vec!["eff", 0, vec![low]]
            }
        }
    } else if (pairp(eff) && al_truthy(&(xa_proper_list_p(eff)))) {
        xa_parse_fn_type_eff_list(eff, effset, check_scope, 0, None, None)
    } else {
        panic!("{}", concat("Type error: invalid fn effect specifier ", eff.to_string()));
    }
}

/// Queries declared type existence and generic arity from either the typechecker's `stypes` or macro AVL table.
pub fn xa_lookup_tdecl_info(nm: Val, stbl: Val, isstypes: Val) -> Val {
    if stbl.is_none() {
        None
    } else if al_truthy(&(isstypes)) {
        let tm = xa_sb_get_val(concat(" ?typmeta:", nm), stbl);
        if (!tm.is_none()) {
            vec![true, head(tm)]
        } else if al_truthy(&(xa_sb_has_p(concat("data:", nm), stbl))) {
            vec![true, 0]
        } else if al_truthy(&(xa_sb_has_p(concat("struct:", nm), stbl))) {
            vec![true, 0]
        } else {
            None
        }
    } else {
        let th = xa_avl_get(concat("__typ_decl:", nm), stbl);
        if th.is_none().is_none() {
            vec![true, nth(1, tail(th))]
        } else {
            None
        }
    }
}

/// Non-nil members of a closed union's member list, in order. A `nil` member spells nullability, so
/// `(or nil T ...)` is exactly `(? (or T ...))`; only the other members are type arguments.
pub fn xa_or_nonnil_args(xs: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        reverse(acc)
    } else if head(xs).is_none() {
        xa_or_nonnil_args(tail(xs), acc)
    } else {
        xa_or_nonnil_args(tail(xs), cons(head(xs), acc))
    }
}

/// Maps every `nil` member of a closed union's member list to the `"nil"` type the canonicalizer hoists into
/// the surrounding `(? ...)`, so a raw `(or nil T)` infers as `(? T)` instead of being poisoned to `any`.
pub fn xa_or_nil_members_as_type(xs: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        reverse(acc)
    } else if head(xs).is_none() {
        xa_or_nil_members_as_type(tail(xs), cons("nil", acc))
    } else {
        xa_or_nil_members_as_type(tail(xs), cons(head(xs), acc))
    }
}

/// Checks whether a name appears in the module-wide set of declared generic type parameter names.
pub fn xa_all_tparams_has_p(low: Val, stbl: Val, isstypes: Val) -> Val {
    if stbl.is_none() {
        None
    } else if al_truthy(&(isstypes)) {
        let hit = xa_sb_get(" ?all_tparams", stbl);
        if hit.is_none() {
            None
        } else {
            (!(xa_sb_has_p(low, tail(hit))).is_none())
        }
    } else {
        let hit = xa_avl_get("__all_tparams", stbl);
        if hit.is_none() {
            None
        } else {
            (!(xa_sb_has_p(low, tail(hit))).is_none())
        }
    }
}

/// Pushes type arguments onto an explicit validation worklist tagged with `intarg` context.
pub fn xa_push_targs_tag(xs: Val, tag: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_push_targs_tag(tail(xs), tag, cons(cons(head(xs), tag), stk))
    }
}

/// Explicit-stack walk checking whether an expression contains an unquoted reference to `result`.
pub fn xa_ret_mentions_result_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if symbolp(expr) {
            if (string_downcase(expr.to_string()) == "result") {
                true
            } else {
                xa_ret_mentions_result_loop(rem)
            }
        } else if pairp(expr) {
            let hd = head(expr);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "quote") || (hd.to_string() == "__xa_vec_lit"))) {
                xa_ret_mentions_result_loop(rem)
            } else {
                xa_ret_mentions_result_loop(cons(head(expr), cons(tail(expr), rem)))
            }
        } else {
            xa_ret_mentions_result_loop(rem)
        }
    }
}

/// Detects whether a return-annotation subform mentions `result`, distinguishing refinement predicates from type args.
pub fn xa_ret_mentions_result_p(expr: Val) -> Val {
    xa_ret_mentions_result_loop(vec![expr])
}

/// Recognizes the list spelling of an effect type argument, `(!io !actors)`, so an effect-parameterized struct,
/// ADT or alias takes several effects where a bare `!io` token supplies one; `(!vec i64)` stays a uniqueness
/// annotation because its head is an FBIP base, not a capability or effect variable.
pub fn xa_eff_list_targ_p(expr: Val) -> Val {
    if pairp(expr) {
        if al_truthy(&(xa_proper_list_p(expr))) {
            (if symbolp(head(expr)) { xa_fn_eff_list_syntax_p(expr) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Explicit-stack predicate verifying syntactic well-formedness and arity of a gradual/generic type expression.
pub fn xa_is_type_expr_loop(stk: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val, strict: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let expr = head(head(stk));
        let intarg = tail(head(stk));
        let rem = tail(stk);
        if symbolp(expr) {
            let s = string_downcase(expr.to_string());
            if ((s.len() > 1) && (al_at(s, 0) == 33)) {
                if (!xa_eff_token_name(expr).is_none()) {
                    xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                } else if (intarg.is_none() &&
                    al_truthy(&(xa_type_fbip_base_p((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))) {
                    xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                } else {
                    None
                }
            } else if al_truthy(&(xa_prim_type_name_in_p(s, stbl, isstypes))) {
                if ((s == "values") ||
                    (s == "struct") ||
                    (s == "data") ||
                    (s == "type") ||
                    (s == "module") ||
                    (s == "import") ||
                    (s == "t") ||
                    (s == "nil") ||
                    (s == "_") ||
                    (s == "?") ||
                    (s == "or") ||
                    (s == "tuple")) {
                    None
                } else {
                    xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                }
            } else if ((!tpset.is_none()) && (!(xa_sb_has_p(s, tpset)).is_none())) {
                xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
            } else if (al_truthy(&(allow_alltp)) && al_truthy(&(xa_all_tparams_has_p(s, stbl, isstypes)))) {
                xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
            } else {
                let td = xa_lookup_tdecl_info(s, stbl, isstypes);
                if td.is_none() {
                    if (al_truthy(&(strict)) || al_truthy(&(intarg))) {
                        None
                    } else {
                        xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                    }
                } else if (nth(1, td) > 0) {
                    None
                } else {
                    xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                }
            }
        } else if (pairp(expr) && al_truthy(&(xa_proper_list_p(expr))) && symbolp(head(expr))) {
            let s = string_downcase(head(expr).to_string());
            let args = tail(expr);
            let argc = xa_list_len(args);
            let td = xa_lookup_tdecl_info(s, stbl, isstypes);
            if ((!intarg.is_none()) && al_truthy(&(xa_eff_list_targ_p(expr)))) {
                xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
            } else if ((!td.is_none()) && (nth(1, td) > 0)) {
                if (nth(1, td) == argc) {
                    xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                } else {
                    None
                }
            } else if (!xa_vecn_parse(expr).is_none()) {
                let pr = xa_vecn_parse(expr);
                if (xa_vecn_len_ok_p(nth(2, pr))).is_none() {
                    None
                } else if ((al_at(s, 0) == 33) && (!intarg.is_none())) {
                    None
                } else if (nth(0, pr) == "vec") {
                    xa_is_type_expr_loop(cons(cons(nth(1, pr), true), rem), stbl, isstypes, tpset, allow_alltp, strict)
                } else {
                    xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                }
            } else if (s == "!vec") {
                if (intarg.is_none() && (argc == 1)) {
                    xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                } else {
                    None
                }
            } else if (s == "!map") {
                if (intarg.is_none() && (argc == 2)) {
                    xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                } else {
                    None
                }
            } else if al_truthy(&(xa_builtin_type_ctor_p(s))) {
                if (s == "struct") {
                    if ((argc == 1) && symbolp(head(args))) {
                        xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                    } else {
                        None
                    }
                } else if ((s == "vec") ||
                    (s == "list") ||
                    (s == "pvec") ||
                    (s == "?") ||
                    (s == "future") ||
                    (s == "pid")) {
                    if (argc == 1) {
                        xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    } else {
                        None
                    }
                } else if (s == "or") {
                    let nn = xa_or_nonnil_args(args, None);
                    if ((argc >= 2) && pairp(nn)) {
                        xa_is_type_expr_loop(xa_push_targs_tag(reverse(nn), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    } else {
                        None
                    }
                } else if ((s == "map") || (s == "pair")) {
                    if (argc == 2) {
                        xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    } else {
                        None
                    }
                } else if ((s == "values") || (s == "tuple")) {
                    if (argc >= 1) {
                        xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    } else {
                        None
                    }
                } else if (((argc == 2) || ((argc == 3) && al_truthy(&(xa_fn_eff_syntax_p(nth(2, args)))))) &&
                    al_truthy(&(xa_proper_list_p(head(args))))) {
                    xa_is_type_expr_loop(xa_push_targs_tag(reverse(head(args)), true, cons(cons(nth(1, args), true), rem)), stbl, isstypes, tpset, allow_alltp, strict)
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

/// Validates a type expression, leaving a field provisional only in isolated XIF discovery.
pub fn xa_norm_type_validate_loop(stk: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val) -> Val {
    xa_norm_type_validate_core(stk, stbl, isstypes, tpset, allow_alltp, (isstypes.is_none() && (!(xa_avl_get("__xif_partial_fields", stbl)).is_none())), None)
}

/// Explicit-stack validation; returns nil if a Phase-1 field refers to any unresolved external type argument. A nested
/// `(values ...)` is rejected except in a `(fn (A ...) R)` return slot (tagged `'fnret`); it is only a return type.
pub fn xa_norm_type_validate_core(stk: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val, partial: Val, pending: Val) -> Val {
    if stk.is_none() {
        pending.is_none()
    } else {
        let expr = head(head(stk));
        let intarg = tail(head(stk));
        let rem = tail(stk);
        if (expr.is_none() || (expr == 0) || (expr == 1)) {
            if al_truthy(&(intarg)) {
                panic!("{}", concat("Type error: invalid type argument ", expr.to_string()));
            } else {
                xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
            }
        } else if stringp(expr) {
            if al_truthy(&(intarg)) {
                panic!("{}", concat("Type error: invalid type argument ", expr));
            } else {
                xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
            }
        } else if symbolp(expr) {
            let s = string_downcase(expr.to_string());
            if ((s.len() > 0) && (al_at(s, 0) == 33)) {
                if (!xa_eff_token_name(expr).is_none()) {
                    xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                } else if al_truthy(&(intarg)) {
                    panic!("{}", "Type error: uniqueness annotation ! is only allowed at top level");
                } else {
                    let _ub = xa_type_unique_base(s);
                    xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                }
            } else if al_truthy(&(xa_prim_type_name_in_p(s, stbl, isstypes))) {
                if (s == "?") {
                    panic!("{}", "Type error: Type ? expects 1 type argument, got 0");
                } else if (s == "or") {
                    panic!("{}", "Type error: Type or expects at least 2 type arguments, got 0");
                } else if (s == "tuple") {
                    panic!("{}", "Type error: tuple expects at least 1 type argument");
                } else if (intarg.is_none() && (s == "values")) {
                    panic!("{}", "Type error: invalid type expression values");
                } else if ((s == "values") ||
                    (s == "struct") ||
                    (s == "data") ||
                    (s == "type") ||
                    (s == "module") ||
                    (s == "import") ||
                    (s == "_")) {
                    panic!("{}", concat(if al_truthy(&(intarg)) {
    "Type error: invalid type argument "
} else {
    "Type error: invalid type "
}, s));
                } else if (al_truthy(&(intarg)) && ((s == "t") || (s == "nil"))) {
                    panic!("{}", concat("Type error: invalid type argument ", s));
                } else {
                    xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                }
            } else if (((!tpset.is_none()) && (!(xa_sb_has_p(s, tpset)).is_none())) ||
                (al_truthy(&(allow_alltp)) && al_truthy(&(xa_all_tparams_has_p(s, stbl, isstypes))))) {
                xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
            } else {
                let td = xa_lookup_tdecl_info(s, stbl, isstypes);
                if ((!td.is_none()) && (nth(1, td) > 0)) {
                    panic!("{}", concat("Type error: Type ", concat(s, concat(" expects ", concat((nth(1, td)).to_string(), concat((if (nth(1, td) == 1) { " type argument" } else { " type arguments" }), ", got 0"))))));
                } else if (td.is_none() && al_truthy(&(intarg)) && al_truthy(&(xa_numeric_type_name_p(s)))) {
                    xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                } else if (td.is_none() && al_truthy(&(intarg))) {
                    if al_truthy(&(partial)) {
                        xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, true)
                    } else {
                        panic!("{}", concat("Type error: unknown type argument ", s));
                    }
                } else {
                    xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                }
            }
        } else if (pairp(expr) && al_truthy(&(xa_proper_list_p(expr))) && symbolp(head(expr))) {
            let hs = string_downcase(head(expr).to_string());
            let args = tail(expr);
            let td = xa_lookup_tdecl_info(hs, stbl, isstypes);
            let got = xa_list_len(args);
            if (!xa_vecn_parse(expr).is_none()) {
                let pr = xa_vecn_parse(expr);
                let _n = xa_vecn_check_len(pr, expr);
                if ((al_at(hs, 0) == 33) && (!intarg.is_none())) {
                    panic!("{}", "Type error: uniqueness annotation ! is only allowed at top level");
                } else if (nth(0, pr) == "vec") {
                    xa_norm_type_validate_core(cons(cons(nth(1, pr), true), rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                } else {
                    xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                }
            } else if ((hs.len() > 0) && (al_at(hs, 0) == 33)) {
                if ((!intarg.is_none()) && al_truthy(&(xa_eff_list_targ_p(expr)))) {
                    xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                } else if al_truthy(&(intarg)) {
                    panic!("{}", "Type error: uniqueness annotation ! is only allowed at top level");
                } else {
                    let _ub = xa_type_unique_base(expr);
                    xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                }
            } else if ((!td.is_none()) && (nth(1, td) > 0)) {
                let want = nth(1, td);
                if (!(want == got)) {
                    panic!("{}", concat("Type error: Type ", concat(hs, concat(" expects ", concat(want.to_string(), concat((if (want == 1) { " type argument, got " } else { " type arguments, got " }), got.to_string()))))));
                } else {
                    xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                }
            } else if al_truthy(&(xa_builtin_type_ctor_p(hs))) {
                if (hs == "struct") {
                    if ((!(got == 1)) || symbolp(head(args)).is_none()) {
                        panic!("{}", "Type error: invalid struct type specifier");
                    } else {
                        xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                    }
                } else if ((hs == "vec") ||
                    (hs == "list") ||
                    (hs == "pvec") ||
                    (hs == "?") ||
                    (hs == "future") ||
                    (hs == "pid")) {
                    if (!(got == 1)) {
                        panic!("{}", concat("Type error: Type ", concat(hs, concat(" expects 1 type argument, got ", got.to_string()))));
                    } else {
                        xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                    }
                } else if (hs == "or") {
                    let nn = xa_or_nonnil_args(args, None);
                    if (got < 2) {
                        panic!("{}", concat("Type error: Type or expects at least 2 type arguments, got ", got.to_string()));
                    } else if nn.is_none() {
                        panic!("{}", "Type error: union type or cannot contain only nil");
                    } else {
                        xa_norm_type_validate_core(xa_push_targs_tag(reverse(nn), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                    }
                } else if ((hs == "map") || (hs == "pair")) {
                    if (!(got == 2)) {
                        panic!("{}", concat("Type error: Type ", concat(hs, concat(" expects 2 type arguments, got ", got.to_string()))));
                    } else {
                        xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                    }
                } else if (hs == "values") {
                    if (got < 1) {
                        panic!("{}", "Type error: Type values expects at least 1 type argument, got 0");
                    } else if (al_truthy(&(intarg)) && (!(al_eq(intarg, sym("fnret"))))) {
                        panic!("{}", concat("Type error: (values ...) is only allowed as a return type, got ", format_sexp(expr)));
                    } else {
                        xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                    }
                } else if (hs == "tuple") {
                    if (got < 1) {
                        panic!("{}", "Type error: tuple expects at least 1 type argument");
                    } else {
                        xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                    }
                } else if (hs == "fn") {
                    if (((!(got == 2)) && (!(got == 3))) || xa_proper_list_p(head(args)).is_none()) {
                        panic!("{}", "Type error: invalid fn type specifier");
                    } else {
                        let _eff = (if (got == 3) { xa_parse_fn_type_eff(nth(2, args), None, None) } else { None });
                        xa_norm_type_validate_core(xa_push_targs_tag(reverse(head(args)), true, cons(cons(nth(1, args), sym("fnret")), rem)), stbl, isstypes, tpset, allow_alltp, partial, pending)
                    }
                } else {
                    panic!("{}", concat("Type error: invalid type expression ", expr.to_string()));
                }
            } else if td.is_none() {
                if al_truthy(&(xa_prim_type_name_p(hs))) {
                    panic!("{}", concat("Type error: Type ", concat(hs, concat(" expects 0 type arguments, got ", got.to_string()))));
                } else if al_truthy(&(partial)) {
                    xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, true)
                } else {
                    panic!("{}", concat("Type error: unknown parameterized type ", hs));
                }
            } else {
                let want = nth(1, td);
                if (!(want == got)) {
                    panic!("{}", concat("Type error: Type ", concat(hs, concat(" expects ", concat(want.to_string(), concat((if (want == 1) { " type argument, got " } else { " type arguments, got " }), got.to_string()))))));
                } else {
                    xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                }
            }
        } else {
            panic!("{}", concat("Type error: invalid type expression ", expr.to_string()));
        }
    }
}

/// Validates a surface type expression against declared types and normalizes it to internal gradual-type form.
pub fn xa_norm_type_val_in(typ: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val) -> Val {
    let _v = xa_norm_type_validate_loop(vec![cons(typ, None)], stbl, isstypes, tpset, allow_alltp);
    xa_norm_type_in(typ, stbl, isstypes, tpset, allow_alltp)
}

/// Peels one or more `(? ...)` nullable wrappers and normalizes the inner type to its runtime guard code.
pub fn xa_norm_opt_type_in(inner: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val) -> Val {
    if (pairp(inner) &&
        symbolp(head(inner)) &&
        (string_downcase(head(inner).to_string()) == "?") &&
        pairp(tail(inner))) {
        xa_norm_opt_type_in(nth(1, inner), stbl, isstypes, tpset, allow_alltp)
    } else {
        let c = xa_norm_type_in(inner, stbl, isstypes, tpset, allow_alltp);
        if ((c == 0) || (c == "bool") || (c == "list")) {
            c
        } else if (c == 1) {
            "opt:i64"
        } else if (stringp(c) &&
            (c.len() >= 4) &&
            ((&c[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:")) {
            c
        } else if stringp(c) {
            concat("opt:", c)
        } else if (pairp(c) && al_eq(head(c), sym("opt"))) {
            c
        } else if al_truthy(&(xa_norm_or_desc_p(c))) {
            cons(sym("opt"), c)
        } else {
            0
        }
    }
}

/// Tests whether a normalized runtime type descriptor is the closed-union form `(or m1 m2 ...)`.
pub fn xa_norm_or_desc_p(c: Val) -> Val {
    (pairp(c) && al_eq(head(c), sym("or")))
}

/// Tests whether a normalized runtime type descriptor carries no runtime information (`any`-like), so a
/// union containing it degrades to the unguarded `0` descriptor.
pub fn xa_norm_or_trivial_p(c: Val) -> Val {
    ((c == 0) || ((c == "any") || (c == "bool")))
}

/// Tail-recursive membership test deduplicating normalized union members by structural equality.
pub fn xa_norm_desc_member_p(c: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == c) {
        true
    } else {
        xa_norm_desc_member_p(c, tail(xs))
    }
}

/// Prepends one normalized member to a union accumulator `(reversed-members . nullable-flag)`, flattening
/// nested `(or ...)` / `(opt ...)` descriptors, hoisting `"opt:<inner>"` nullability, and skipping duplicates.
pub fn xa_norm_or_add(c: Val, acc: Val) -> Val {
    if al_truthy(&(xa_norm_or_desc_p(c))) {
        xa_norm_or_add_list(tail(c), acc)
    } else if (pairp(c) && al_eq(head(c), sym("opt"))) {
        xa_norm_or_add(tail(c), cons(head(acc), true))
    } else if (stringp(c) && al_truthy(&(xa_typ_is_opt_p(c)))) {
        xa_norm_or_add(xa_typ_opt_inner(c), cons(head(acc), true))
    } else if al_truthy(&(xa_norm_desc_member_p(c, head(acc)))) {
        acc
    } else {
        cons(cons(c, head(acc)), tail(acc))
    }
}

/// Folds a member list into a deduplicated union accumulator.
pub fn xa_norm_or_add_list(ms: Val, acc: Val) -> Val {
    if ms.is_none() {
        acc
    } else {
        xa_norm_or_add_list(tail(ms), xa_norm_or_add(head(ms), acc))
    }
}

/// Finalizes normalized union members into a runtime descriptor, keeping the legacy `"opt:<inner>"` string
/// form for a single nullable member so existing guard emitters stay unchanged.
pub fn xa_norm_or_fin(rs: Val, optp: Val) -> Val {
    if rs.is_none() {
        0
    } else if (tail(rs).is_none() && optp.is_none()) {
        head(rs)
    } else if tail(rs).is_none() {
        let m = head(rs);
        if (m == 1) {
            "opt:i64"
        } else if stringp(m) {
            concat("opt:", m)
        } else {
            cons(sym("opt"), m)
        }
    } else if al_truthy(&(optp)) {
        cons(sym("opt"), cons(sym("or"), rs))
    } else {
        cons(sym("or"), rs)
    }
}

/// Normalizes `(or T1 T2 ...)` to its runtime descriptor: `0` when any member is trivial (`any`/`bool`),
/// otherwise the deduplicated, nullability-hoisted `(or ...)` / `(opt or ...)` descriptor (a `nil` member
/// only marks the union nullable).
pub fn xa_norm_or_members(ms: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val, acc: Val) -> Val {
    if ms.is_none() {
        xa_norm_or_fin(reverse(head(acc)), tail(acc))
    } else if head(ms).is_none() {
        xa_norm_or_members(tail(ms), stbl, isstypes, tpset, allow_alltp, cons(head(acc), true))
    } else {
        let c = xa_norm_type_in(head(ms), stbl, isstypes, tpset, allow_alltp);
        if al_truthy(&(xa_norm_or_trivial_p(c))) {
            0
        } else {
            xa_norm_or_members(tail(ms), stbl, isstypes, tpset, allow_alltp, xa_norm_or_add(c, acc))
        }
    }
}

/// Normalizes a closed union type expression's member list to one runtime descriptor.
pub fn xa_norm_or_type_in(ms: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val) -> Val {
    xa_norm_or_members(ms, stbl, isstypes, tpset, allow_alltp, cons(None, None))
}

/// Normalizes a type annotation to internal representation (`0`=any, `1`=i64, or canonical string), erasing type vars.
pub fn xa_norm_type_in(typ: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val) -> Val {
    let resolved = if stbl.is_none() {
        true
    } else {
        xa_norm_type_validate_loop(vec![cons(typ, None)], stbl, isstypes, tpset, allow_alltp)
    };
    if (resolved.is_none() || typ.is_none()) {
        0
    } else if ((typ == 0) || (typ == 1)) {
        typ
    } else if (!xa_vecn_parse(typ).is_none()) {
        let pr = xa_vecn_parse(typ);
        xa_vecn_desc(nth(0, pr), xa_vecn_check_len(pr, typ))
    } else if al_truthy(&(xa_type_is_unique_p(typ))) {
        xa_type_unique_base(typ)
    } else if stringp(typ) {
        if (typ == "any") {
            0
        } else if ((typ == "i64") || (typ == "fixnum")) {
            1
        } else if (typ == "int") {
            "int"
        } else if ((typ == "num") || (typ == "number")) {
            "num"
        } else {
            typ
        }
    } else if symbolp(typ) {
        let s = string_downcase(typ.to_string());
        if (((!tpset.is_none()) && (!(xa_sb_has_p(s, tpset)).is_none())) ||
            (al_truthy(&(allow_alltp)) && al_truthy(&(xa_all_tparams_has_p(s, stbl, isstypes))))) {
            0
        } else if (al_truthy(&(xa_num_prim_name_p(s))) &&
            ((!(xa_lookup_tdecl_info(s, stbl, isstypes)).is_none()) ||
                al_truthy(&(xa_tdecl_any_p(s, stbl))))) {
            concat("struct:", s)
        } else {
            xa_norm_sym_type(s)
        }
    } else if (pairp(typ) && symbolp(head(typ))) {
        let hs = string_downcase(head(typ).to_string());
        let td = xa_lookup_tdecl_info(hs, stbl, isstypes);
        if ((!td.is_none()) && (nth(1, td) > 0)) {
            concat("struct:", hs)
        } else if (hs == "vec") {
            "vec"
        } else if (hs == "list") {
            "list"
        } else if (hs == "pvec") {
            "pvec"
        } else if (hs == "map") {
            "map"
        } else if (hs == "pair") {
            "pair"
        } else if (hs == "values") {
            0
        } else if (hs == "fn") {
            "fn"
        } else if (hs == "future") {
            "future"
        } else if (hs == "pid") {
            "pid"
        } else if (hs == "or") {
            xa_norm_or_type_in(tail(typ), stbl, isstypes, tpset, allow_alltp)
        } else if (hs == "tuple") {
            concat("tup:", xa_list_len(tail(typ)).to_string())
        } else if (hs == "?") {
            xa_norm_opt_type_in(nth(1, typ), stbl, isstypes, tpset, allow_alltp)
        } else if ((hs == "struct") && pairp(tail(typ)) && symbolp(nth(1, typ))) {
            concat("struct:", string_downcase((nth(1, typ)).to_string()))
        } else {
            concat("struct:", hs)
        }
    } else {
        0
    }
}

/// Maps a lowercased atomic type symbol to `0` (`any`), `1` (`i64`), a primitive tag, or `"struct:<name>"`.
pub fn xa_norm_sym_type(s: Val) -> Val {
    if ((s == "any") || (s == "t") || (s == "nil")) {
        0
    } else if ((s == "i64") || (s == "fixnum")) {
        1
    } else if (s == "int") {
        "int"
    } else if ((s == "num") || (s == "number")) {
        "num"
    } else if ((s == "f64") || (s == "float")) {
        "f64"
    } else if ((s == "bool") || (s == "boolean")) {
        "bool"
    } else if ((s == "str") || (s == "string")) {
        "str"
    } else if ((s == "sym") || (s == "symbol")) {
        "sym"
    } else if (s == "slice") {
        "slice"
    } else if (s == "strbuf") {
        "strbuf"
    } else if ((s == "f64-vec") ||
        (s == "i64-vec") ||
        (s == "f32-vec") ||
        (s == "i32-vec") ||
        (s == "u8-vec")) {
        s
    } else if ((s == "vec") || (s == "vector")) {
        "vec"
    } else if (s == "pvec") {
        "pvec"
    } else if (s == "map") {
        "map"
    } else if (s == "pid") {
        "pid"
    } else if (s == "pair") {
        "pair"
    } else if (s == "list") {
        "list"
    } else if ((s == "fn") || (s == "function")) {
        "fn"
    } else if (s == "future") {
        "future"
    } else {
        concat("struct:", s)
    }
}

/// Formats an internal gradual-type tag (`0`, `1`, string, or `(or ...)` / `(opt ...)` descriptor) back into a displayable name for error messages.
pub fn xa_typ_name(typ: Val) -> Val {
    if (typ == 0) {
        "any"
    } else if (typ == 1) {
        "i64"
    } else if stringp(typ) {
        typ
    } else if pairp(typ) {
        xa_typ_desc_name(typ)
    } else {
        "any"
    }
}

/// Formats a compound runtime type descriptor (`(or m ...)`, `(opt . inner)`) for diagnostics.
pub fn xa_typ_desc_name(typ: Val) -> Val {
    if al_eq(head(typ), sym("or")) {
        concat("(or", concat(xa_typ_name_join(tail(typ), ""), ")"))
    } else if al_eq(head(typ), sym("opt")) {
        concat("(? ", concat(xa_typ_name(tail(typ)), ")"))
    } else {
        "any"
    }
}

/// Appends space-separated displayable names of every union member onto `acc`.
pub fn xa_typ_name_join(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_typ_name_join(tail(xs), concat(acc, concat(" ", xa_typ_name(head(xs)))))
    }
}

/// Tests whether an internal gradual type represents a user-defined struct or ADT (`"struct:..."`).
pub fn xa_typ_is_struct_p(tp: Val) -> Val {
    (
        stringp(tp) &&
        (
            (tp.len() >= 7) &&
            ((&tp[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "struct:")
        )
    )
}

/// Tests whether an internal gradual type represents a nullable wrapper (`"opt:..."`).
pub fn xa_typ_is_opt_p(tp: Val) -> Val {
    (
        stringp(tp) &&
        (
            (tp.len() >= 4) &&
            ((&tp[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:")
        )
    )
}

/// Unwraps an `"opt:..."` internal gradual type to its underlying non-nullable code (`"opt:i64"` -> `1`).
pub fn xa_typ_opt_inner(tp: Val) -> Val {
    let s = (&tp[4..tp.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    if (s == "i64") {
        1
    } else {
        s
    }
}

/// Tests whether an internal gradual type represents a fixed-arity tuple (`"tup:..."`).
pub fn xa_typ_is_tup_p(tp: Val) -> Val {
    (
        stringp(tp) &&
        (
            (tp.len() >= 4) &&
            ((&tp[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "tup:")
        )
    )
}

/// Coarse mono-pass compatibility between a length-indexed vector descriptor and another type code: a
/// length-indexed vector interoperates with its own unindexed kind (and `vec` with tuples/structs), while
/// precise length agreement is enforced by the generic checker.
pub fn xa_typ_vecn_compat_p(t1: Val, t2: Val) -> Val {
    let k1 = xa_typ_vecn_kind(t1);
    let k2 = xa_typ_vecn_kind(t2);
    if ((!k1.is_none()) && (!k2.is_none())) {
        (k1 == k2)
    } else if (!k1.is_none()) {
        if (t2 == k1) {
            true
        } else {
            (if (k1 == "vec") { al_or(xa_typ_is_tup_p(t2), || xa_typ_is_struct_p(t2)) } else { None })
        }
    } else {
        if (t1 == k2) {
            true
        } else {
            (if (k2 == "vec") { al_or(xa_typ_is_tup_p(t1), || xa_typ_is_struct_p(t1)) } else { None })
        }
    }
}

/// Exact-integer and numeric widening of the mono pass's descriptors: `i64 <: int <: num` and `f64 <: num`
/// hold one way only, so a `num` or `int` actual never satisfies a narrower `i64`/`f64` slot and only a
/// predicate refinement (`fixnump`, `integerp`, `f64p`) can recover the narrower type.
pub fn xa_typ_num_widen_ok_p(t1: Val, t2: Val) -> Val {
    if (t2 == "num") {
        ((t1 == 1) || ((t1 == "int") || ((t1 == "f64") || (t1 == "num"))))
    } else if (t2 == "int") {
        ((t1 == 1) || (t1 == "int"))
    } else {
        None
    }
}

/// Gradual type compatibility predicate for non-optional base types: `any` matches all, structs/tuples match `vec`, and `list`/`pair` interoperate.
pub fn xa_typ_compat_core_p(t1: Val, t2: Val) -> Val {
    if ((t1 == 0) || (t2 == 0)) {
        true
    } else if (t1 == t2) {
        true
    } else if al_truthy(&(xa_typ_num_widen_ok_p(t1, t2))) {
        true
    } else if (al_truthy(&(xa_typ_is_vecn_p(t1))) || al_truthy(&(xa_typ_is_vecn_p(t2)))) {
        xa_typ_vecn_compat_p(t1, t2)
    } else if (al_truthy(&(xa_typ_is_struct_p(t1))) && (t2 == "vec")) {
        true
    } else if (al_truthy(&(xa_typ_is_tup_p(t1))) && (t2 == "vec")) {
        true
    } else if ((t1 == "vec") && al_truthy(&(xa_typ_is_tup_p(t2)))) {
        true
    } else {
        (((t1 == "list") && (t2 == "pair")) || ((t1 == "pair") && (t2 == "list")))
    }
}

/// Tests whether `nil` inhabits some member of a mono union descriptor (`nil`, `bool`, `list`, or a
/// nullable `opt:` member), so `nil` may flow into `(or (list i64) str)` and `(or bool i64)`.
pub fn xa_typ_nil_ok_some_p(ms: Val) -> Val {
    if ms.is_none() {
        None
    } else if ((head(ms) == "nil") ||
        (head(ms) == "bool") ||
        (head(ms) == "list") ||
        al_truthy(&(xa_typ_is_opt_p(head(ms)))) ||
        (pairp(head(ms)) && al_eq(head(head(ms)), sym("opt")))) {
        true
    } else {
        xa_typ_nil_ok_some_p(tail(ms))
    }
}

/// Coarse gradual type compatibility predicate for the legacy mono pass: enforces `"nil"` vs non-nullable
/// types while unwrapping `opt:` so flow-sensitive narrowing is enforced by `xa-gtyp-check-mod-lim`. Closed-union
/// descriptors stay permissive here (one matching member suffices); `xa-gtyp-check-mod-lim` applies the precise rule.
pub fn xa_typ_compat_p(t1: Val, t2: Val) -> Val {
    if ((t1 == 0) || (t2 == 0)) {
        true
    } else if ((t1 == "nil") && al_truthy(&(xa_norm_or_desc_p(t2)))) {
        xa_typ_nil_ok_some_p(tail(t2))
    } else if al_truthy(&(xa_norm_or_desc_p(t2))) {
        xa_typ_compat_into_some_p(tail(t2), t1)
    } else if al_truthy(&(xa_norm_or_desc_p(t1))) {
        xa_typ_compat_some_p(tail(t1), t2)
    } else if (pairp(t2) && al_eq(head(t2), sym("opt"))) {
        (if (t1 == "nil") { true } else { xa_typ_compat_p(t1, tail(t2)) })
    } else if (pairp(t1) && al_eq(head(t1), sym("opt"))) {
        xa_typ_compat_p(tail(t1), t2)
    } else if (t1 == "nil") {
        if (t2 == "nil") {
            true
        } else {
            (if (t2 == "bool") { true } else { (if (t2 == "list") { true } else { xa_typ_is_opt_p(t2) }) })
        }
    } else if (t2 == "nil") {
        None
    } else if (t1 == t2) {
        true
    } else if (al_truthy(&(xa_typ_is_opt_p(t1))) || al_truthy(&(xa_typ_is_opt_p(t2)))) {
        xa_typ_compat_core_p((if al_truthy(&(xa_typ_is_opt_p(t1))) { xa_typ_opt_inner(t1) } else { t1 }), (if al_truthy(&(xa_typ_is_opt_p(t2))) { xa_typ_opt_inner(t2) } else { t2 }))
    } else {
        xa_typ_compat_core_p(t1, t2)
    }
}

/// Tests whether actual type `ta` is mono-compatible with some member of an expected union descriptor,
/// keeping the widening direction (`i64` flows into `(or int str)`, `int` does not flow into `(or i64 str)`).
pub fn xa_typ_compat_into_some_p(ms: Val, ta: Val) -> Val {
    if ms.is_none() {
        None
    } else if al_truthy(&(xa_typ_compat_p(ta, head(ms)))) {
        true
    } else {
        xa_typ_compat_into_some_p(tail(ms), ta)
    }
}

/// Tests whether any member of a union descriptor is mono-compatible with `tk`.
pub fn xa_typ_compat_some_p(ms: Val, tk: Val) -> Val {
    if ms.is_none() {
        None
    } else if al_truthy(&(xa_typ_compat_p(head(ms), tk))) {
        true
    } else {
        xa_typ_compat_some_p(tail(ms), tk)
    }
}

/// Looks up a struct's `(field-count . field-types)` entry in `stypes`, adding `"struct:"` prefix if bare.
pub fn xa_typ_struct_rec(sname: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    if tt.is_none() {
        None
    } else {
        let st = head(tail(tt));
        if st.is_none() {
            None
        } else {
            let hit = xa_sb_get_val(sname, st);
            if (!hit.is_none()) {
                hit
            } else if ((sname.len() >= 7) &&
                ((&sname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "struct:")) {
                None
            } else {
                xa_sb_get_val(concat("struct:", string_downcase(sname)), st)
            }
        }
    }
}

/// Looks up an ADT's metadata entry in `stypes`, normalizing bare or `"struct:"` keys to `"data:<name>"`.
pub fn xa_typ_data_rec(dname: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    if tt.is_none() {
        None
    } else {
        let st = head(tail(tt));
        if st.is_none() {
            None
        } else {
            let low = string_downcase(dname);
            let key = (if ((low.len() >= 5) &&
                ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "data:")) { low } else { (if ((low.len() >= 7) &&
                ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "struct:")) { concat("data:", (&low[7..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) } else { concat("data:", low) }) });
            xa_sb_get_val(key, st)
        }
    }
}

/// Returns a struct's field count from `stypes`, or nil for unknown or negative-tagged ADT records.
pub fn xa_typ_struct_nf(sname: Val, mod_: Val) -> Val {
    let rec = xa_typ_struct_rec(sname, mod_);
    if rec.is_none() {
        None
    } else if (head(rec) < 0) {
        None
    } else {
        head(rec)
    }
}

/// Verifies a struct has 1–6 fields and all are `f64`, qualifying it for unboxed raw-f64 layout.
pub fn xa_typ_all_f64_fields_loop(ftypes: Val, cnt: Val) -> Val {
    if ftypes.is_none() {
        ((cnt > 0) && (cnt <= 6))
    } else if (head(ftypes) == "f64") {
        if (cnt >= 6) {
            None
        } else {
            xa_typ_all_f64_fields_loop(tail(ftypes), (cnt + 1))
        }
    } else {
        None
    }
}

/// Tests whether a field-type list qualifies for unboxed raw-f64 struct representation (1–6 `f64` fields).
pub fn xa_typ_all_f64_fields_p(ftypes: Val) -> Val {
    xa_typ_all_f64_fields_loop(ftypes, 0)
}

/// Checks `" ?typmeta:"` in `stypes` to see if a struct/ADT is generic (generic types stay boxed).
pub fn xa_typ_stypes_generic_p(sname: Val, stypes: Val) -> Val {
    if (stringp(sname).is_none() || stypes.is_none()) {
        None
    } else {
        let base = if ((sname.len() >= 7) &&
                ((&sname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "struct:")) {
            (&sname[7..sname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            string_downcase(sname)
        };
        let hit = xa_sb_get_val(concat(" ?typmeta:", base), stypes);
        ((!hit.is_none()) && (head(hit) > 0))
    }
}

/// Reports whether a named struct/ADT in the module is parameterized, blocking raw unboxed struct lowering.
pub fn xa_typ_struct_generic_p(sname: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    if tt.is_none() {
        None
    } else {
        xa_typ_stypes_generic_p(sname, head(tail(tt)))
    }
}

/// Reports whether a non-generic struct uses the unboxed raw-f64 struct representation.
pub fn xa_typ_struct_all_f64_p(st: Val, mod_: Val) -> Val {
    if (stringp(st).is_none() || al_truthy(&(xa_typ_struct_generic_p(st, mod_)))) {
        None
    } else {
        let rec = xa_typ_struct_rec(st, mod_);
        if rec.is_none() {
            None
        } else if (head(rec) < 0) {
            None
        } else {
            xa_typ_all_f64_fields_p(tail(rec))
        }
    }
}

/// Verifies a struct has 1–6 fields and all are `i64`, qualifying it for unboxed raw-i64 layout.
pub fn xa_typ_all_i64_fields_loop(ftypes: Val, cnt: Val) -> Val {
    if ftypes.is_none() {
        ((cnt > 0) && (cnt <= 6))
    } else if ((head(ftypes) == 1) || (head(ftypes) == "i64")) {
        if (cnt >= 6) {
            None
        } else {
            xa_typ_all_i64_fields_loop(tail(ftypes), (cnt + 1))
        }
    } else {
        None
    }
}

/// Tests whether a field-type list qualifies for unboxed raw-i64 struct representation (1–6 `i64` fields).
pub fn xa_typ_all_i64_fields_p(ftypes: Val) -> Val {
    xa_typ_all_i64_fields_loop(ftypes, 0)
}

/// Reports whether a non-generic struct uses the unboxed raw-i64 struct representation.
pub fn xa_typ_struct_all_i64_p(st: Val, mod_: Val) -> Val {
    if (stringp(st).is_none() || al_truthy(&(xa_typ_struct_generic_p(st, mod_)))) {
        None
    } else {
        let rec = xa_typ_struct_rec(st, mod_);
        if rec.is_none() {
            None
        } else if (head(rec) < 0) {
            None
        } else {
            xa_typ_all_i64_fields_p(tail(rec))
        }
    }
}

/// Builtin gradual-type return table partition for tagged-fixnum (`1`) returning primitives by arity.
pub fn xa_typ_builtin_ret_fix(hname: Val, argc: Val) -> Val {
    if (argc == 0) {
        if (hname == "ffi-null-ptr") {
            1
        } else {
            0
        }
    } else if (argc == 1) {
        if al_truthy(&(xa_str_in(hname, "fx-", "string-length", "char-code", "length", "vec-len", "len", "map-len", "pvec-len", "slice-len", "f64-vec-len", "i64-vec-len", "f32-vec-len", "i32-vec-len", "u8-vec-len", "u8-vec-sum", "strbuf-len", "ffi-alloc-buf"))) {
            1
        } else {
            0
        }
    } else if (argc == 2) {
        if al_truthy(&(xa_str_in(hname, "fx-", "fx+", "fx*", "fx/", "fxmod", "fxand", "fxor", "fxxor", "fxshl", "fxshr", "char-code-at", "byte", "bytes-skip-ws", "bytes-scan-atom", "slice-ref", "i32-vec-ref", "u8-vec-ref", "ffi-ptr-add", "ffi-read-i64", "ffi-read-u8"))) {
            1
        } else {
            0
        }
    } else if (argc == 3) {
        if al_truthy(&(xa_str_in(hname, "string-find", "bytes-find-byte", "u8-vec-find", "ffi-write-bytes", "bytes-find-json-special", "bytes-skip-json-ws", "ffi-find-json-special", "ffi-skip-json-ws", "sys-fd-read-ptr", "sys-fd-read-exact-ptr", "sys-fd-write-ptr", "ffi-memcpy", "ffi-memset", "ffi-write-f64-vec", "ffi-write-i64-vec"))) {
            1
        } else {
            0
        }
    } else if (argc == 4) {
        if al_truthy(&(xa_str_in(hname, "bytes-find-byte-in", "sys-fd-write-bytes"))) {
            1
        } else {
            0
        }
    } else if ((argc == 5) &&
        al_truthy(&(xa_str_in(hname, "ffi-copy-at", "ffi-parse-i64-to", "ffi-parse-f64-to")))) {
        1
    } else if ((argc == 6) && (hname == "ffi-scan-copy-json-str")) {
        1
    } else {
        0
    }
}

/// Builtin gradual-type return table partition for boolean (`"bool"`) predicates and comparisons by arity.
pub fn xa_typ_builtin_ret_bool(hname: Val, argc: Val) -> Val {
    if ((argc == 3) && al_truthy(&(xa_str_in(hname, "bytes-span-eq", "ffi-span-eq")))) {
        "bool"
    } else if (argc == 1) {
        if al_truthy(&(xa_str_in(hname, "null", "not", "pairp", "numberp", "integerp", "fixnump", "stringp", "symbolp", "vecp", "pvecp", "mapp", "pidp", "slicep", "f64p", "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp", "strbufp", "functionp", "futurep", "unix-close", "ffi-ptr-null?", "shm-ring-close"))) {
            "bool"
        } else {
            0
        }
    } else if (argc == 2) {
        if al_truthy(&(xa_str_in(hname, "eq", "equal", "map-has", "has", "slice-eq", "unix-write", "fx<", "fx>", "fx<=", "fx>=", "fx=", "f64<", "f64>", "f64=", "<", ">", "<=", ">=", "="))) {
            "bool"
        } else {
            0
        }
    } else {
        0
    }
}

/// Builtin gradual-type return table partition for string (`"str"`) primitives by arity.
pub fn xa_typ_builtin_ret_str(hname: Val, argc: Val) -> Val {
    if al_truthy(&(xa_str_in(hname, "string-append", "cat"))) {
        "str"
    } else if (argc == 1) {
        if al_truthy(&(xa_str_in(hname, "string-downcase", "number-to-string", "sha256", "symbol-to-string", "slice-to-string", "f64->str", "bytes-concat", "str", "mmap-file", "strbuf-to-str"))) {
            "str"
        } else {
            0
        }
    } else if (argc == 2) {
        if al_truthy(&(xa_str_in(hname, "hmac-sha256", "string-ref", "ffi-read-str"))) {
            "str"
        } else {
            0
        }
    } else if (argc == 3) {
        if al_truthy(&(xa_str_in(hname, "substring", "sub"))) {
            "str"
        } else {
            0
        }
    } else {
        0
    }
}

/// Infers the gradual return type of a builtin call at a given arity across scalar, typed-vec, map, slice, and pid ops.
pub fn xa_typ_builtin_ret(hname: Val, argc: Val) -> Val {
    let fx = xa_typ_builtin_ret_fix(hname, argc);
    if (!(fx == 0)) {
        fx
    } else {
        let bl = xa_typ_builtin_ret_bool(hname, argc);
        if (!(bl == 0)) {
            bl
        } else {
            let sr = xa_typ_builtin_ret_str(hname, argc);
            if (!(sr == 0)) {
                sr
            } else if (((argc == 1) && al_truthy(&(xa_str_in(hname, "strbuf-new", "strbuf-clear!")))) ||
                al_truthy(&(xa_strbuf_update_p(hname, argc)))) {
                "strbuf"
            } else if (((argc == 1) && al_truthy(&(xa_str_in(hname, "f64", "f64sqrt", "f64-vec-sum", "f32-vec-sum")))) ||
                ((argc == 2) &&
                    al_truthy(&(xa_str_in(hname, "f64+", "f64-", "f64*", "f64/", "f64-vec-ref", "f64-vec-dot", "f32-vec-ref", "f32-vec-dot", "ffi-read-f64")))) ||
                ((argc == 3) && (hname == "ffi-f64-dot-ptr"))) {
                "f64"
            } else if (((argc == 1) && (hname == "f64-vec-from-list")) ||
                ((argc == 2) && al_truthy(&(xa_str_in(hname, "f64-vec-add", "f64-vec-mul", "f64-vec-scale")))) ||
                ((argc == 2) && (hname == "ffi-read-f64-vec")) ||
                ((argc == 3) &&
                    al_truthy(&(xa_str_in(hname, "f64-vec-axpy", "f64-vec-set", "ffi-read-f64-vec-into!"))))) {
                "f64-vec"
            } else if (((argc == 1) && (hname == "f32-vec-from-list")) ||
                ((argc == 2) && al_truthy(&(xa_str_in(hname, "f32-vec-make", "f32-vec-add", "f32-vec-scale")))) ||
                ((argc == 3) && (hname == "f32-vec-set"))) {
                "f32-vec"
            } else if (((argc == 2) && (hname == "i64-vec-make")) ||
                ((argc == 1) && (hname == "i64-vec-from-list")) ||
                ((argc == 2) && (hname == "ffi-read-i64-vec")) ||
                ((argc == 3) && (hname == "i64-vec-set"))) {
                "i64-vec"
            } else if (((argc == 1) && (hname == "i32-vec-from-list")) ||
                ((argc == 2) && al_truthy(&(xa_str_in(hname, "i32-vec-make", "i32-vec-add")))) ||
                ((argc == 3) && (hname == "i32-vec-set"))) {
                "i32-vec"
            } else if (((argc == 1) && (hname == "u8-vec-from-list")) ||
                ((argc == 2) &&
                    al_truthy(&(xa_str_in(hname, "u8-vec-make", "ffi-read-bytes", "sys-fd-read-bytes")))) ||
                ((argc == 3) && (hname == "u8-vec-set"))) {
                "u8-vec"
            } else if ((argc == 2) && (hname == "ffi-read-cstr")) {
                "opt:str"
            } else if ((argc == 1) && al_truthy(&(xa_str_in(hname, "string-to-symbol", "slice-to-symbol", "sym")))) {
                "sym"
            } else if ((argc == 3) && (hname == "slice")) {
                "slice"
            } else if (((argc == 0) && (hname == "make-map")) ||
                ((argc == 1) && (hname == "map-from-pairs")) ||
                ((argc == 2) && al_truthy(&(xa_str_in(hname, "map-del", "del", "map-merge")))) ||
                ((argc == 3) && (hname == "map-put"))) {
                "map"
            } else if (((argc == 0) && (hname == "pvec-empty")) ||
                ((argc == 2) && (hname == "pvec-push")) ||
                ((argc == 3) && (hname == "pvec-set"))) {
                "pvec"
            } else if (al_truthy(&(xa_str_in(hname, "vec", "__xa_par_vec", "xa-jit-sandbox", "xa-jit-sandbox-stats", "xa-jit-sandbox-isolated"))) ||
                ((argc == 1) && (hname == "try-parse-lisp")) ||
                ((argc == 2) && (hname == "pmap-vec")) ||
                ((argc == 1) && (hname == "__xa_par_run")) ||
                ((argc == 3) && (hname == "vec-set"))) {
                "vec"
            } else if (((argc == 0) && (hname == "self")) ||
                ((argc == 2) && al_truthy(&(xa_str_in(hname, "spawn", "make-pid"))))) {
                "pid"
            } else {
                0
            }
        }
    }
}

/// Scans a string slice for any ASCII uppercase byte (`A`–`Z`) so frontend and macro scanners can skip
/// `string-downcase` on already-lowercase identifiers.
pub fn xa_str_has_upper_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let c = al_at(s, i);
        if ((c >= 65) && (c <= 90)) {
            true
        } else {
            xa_str_has_upper_p(s, al_wrap((i + 1)), n)
        }
    }
}

/// Records any `__xm_`, `__pl_`, or `__th_` symbol (case-insensitively) into the used-name AVL set so
/// macro gensyms never collide with user identifiers.
pub fn xa_mac_used_sym(item: Val, names: Val) -> Val {
    let raw = item.to_string();
    let n = raw.len();
    if ((n >= 5) && (al_at(raw, 0) == 95) && (al_at(raw, 1) == 95) && (al_at(raw, 4) == 95)) {
        let name = string_downcase(raw);
        let pfx = (&name[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if ((pfx == "__xm_") || (pfx == "__pl_") || (pfx == "__th_")) {
            xa_avl_put(name, true, names)
        } else {
            names
        }
    } else {
        names
    }
}

/// Inner list-walking step of `xa-mac-used-names` that checks the 5-char `__*_` prefix inline before calling `xa-mac-used-sym`.
pub fn xa_mac_used_list(xs: Val, rest: Val, names: Val) -> Val {
    if pairp(xs) {
        let hd = head(xs);
        let tl = tail(xs);
        if symbolp(hd) {
            let raw = hd.to_string();
            if ((raw.len() >= 5) && (al_at(raw, 0) == 95) && (al_at(raw, 1) == 95) && (al_at(raw, 4) == 95)) {
                xa_mac_used_list(tl, rest, xa_mac_used_sym(hd, names))
            } else {
                xa_mac_used_list(tl, rest, names)
            }
        } else if pairp(hd) {
            xa_mac_used_list(tl, cons(hd, rest), names)
        } else {
            xa_mac_used_list(tl, rest, names)
        }
    } else if symbolp(xs) {
        let raw = xs.to_string();
        if ((raw.len() >= 5) && (al_at(raw, 0) == 95) && (al_at(raw, 1) == 95) && (al_at(raw, 4) == 95)) {
            xa_mac_used_names(rest, xa_mac_used_sym(xs, names))
        } else {
            xa_mac_used_names(rest, names)
        }
    } else {
        xa_mac_used_names(rest, names)
    }
}

/// Explicit-stack scan recording existing `__xm_`/`__pl_`/`__th_` user symbols so macro gensyms never collide.
pub fn xa_mac_used_names(stk: Val, names: Val) -> Val {
    if stk.is_none() {
        names
    } else {
        let item = head(stk);
        let rest = tail(stk);
        if pairp(item) {
            xa_mac_used_list(item, rest, names)
        } else if symbolp(item) {
            let raw = item.to_string();
            if ((raw.len() >= 5) && (al_at(raw, 0) == 95) && (al_at(raw, 1) == 95) && (al_at(raw, 4) == 95)) {
                xa_mac_used_names(rest, xa_mac_used_sym(item, names))
            } else {
                xa_mac_used_names(rest, names)
            }
        } else {
            xa_mac_used_names(rest, names)
        }
    }
}

/// Generates a hygienic macro symbol with the requested prefix, realizing a lazy used-name set on first gensym.
pub fn xa_mac_gensym_pfx(pfx: Val, gid: Val) -> Val {
    let u0 = tail(gid);
    let used = if (pairp(u0) && al_eq(head(u0), sym("lazy"))) {
        xa_mac_used_names(tail(u0), None)
    } else {
        u0
    };
    let name = concat(pfx, head(gid).to_string());
    let next = cons((head(gid) + 1), used);
    if al_truthy(&(xa_avl_get(name, used))) {
        xa_mac_gensym_pfx(pfx, next)
    } else {
        cons(string_to_symbol(name), next)
    }
}

/// Generates a fresh `__xm_<n>` hygienic macro temporary symbol.
pub fn xa_mac_gensym(gid: Val) -> Val {
    xa_mac_gensym_pfx("__xm_", gid)
}

/// Checks whether a `let`/`let*` binding list contains any typed `((x T) init)` binder needing desugaring.
pub fn xa_mac_bnds_typed_p(bnds: Val) -> Val {
    if pairp(bnds).is_none() {
        None
    } else if (pairp(head(bnds)) && pairp(head(head(bnds)))) {
        true
    } else {
        xa_mac_bnds_typed_p(tail(bnds))
    }
}

/// Extracts the variable symbol from a plain `(x init)` or typed `((x T) init)` binding entry.
pub fn xa_mac_bnd_var(b: Val) -> Val {
    let v = head(b);
    if pairp(v) {
        head(v)
    } else {
        v
    }
}

/// Tests even list length to recognize `(map k1 v1 ...)` map-literal sugar.
pub fn xa_mac_even_len_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs).is_none() {
        None
    } else if pairp(tail(xs)).is_none() {
        None
    } else {
        xa_mac_even_len_p(tail(tail(xs)))
    }
}

/// Reverses elements of `xs` onto `acc`, tolerating improper dotted tails without crashing.
pub fn xa_rev_prepend_safe(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xa_rev_prepend_safe(tail(xs), cons(head(xs), acc))
    } else {
        cons(xs, acc)
    }
}

/// Desugars alternating key/value pairs from `(map ...)` into nested `(map-put ...)` calls.
pub fn xa_mac_build_map_put(kvs: Val, acc: Val) -> Val {
    if (kvs.is_none() || tail(kvs).is_none()) {
        acc
    } else {
        xa_mac_build_map_put(tail(tail(kvs)), vec![sym("map-put"), acc, head(kvs), head(tail(kvs))])
    }
}

/// Case-normalized fallback for `xa-mac-has-match-loop` that detects macro-expandable forms on mixed-case
/// or `_`-prefixed heads and resumes the worklist scan.
pub fn xa_mac_has_match_str(hn: Val, args: Val, rem: Val) -> Val {
    if ((hn == "match") ||
        (hn == "bind") ||
        (hn == "recv-match") ||
        (hn == "par-let") ||
        (hn == "future") ||
        (hn == "->>") ||
        (hn == "quasiquote") ||
        (hn == "unquote") ||
        (hn == "unquote-splicing")) {
        true
    } else if ((hn == "quote") || (hn == "__xa_vec_lit")) {
        xa_mac_has_match_loop(rem)
    } else if ((hn == "map") && al_truthy(&(xa_mac_even_len_p(args)))) {
        true
    } else if ((hn == "let") || (hn == "let*")) {
        if pairp(args).is_none() {
            xa_mac_has_match_loop(rem)
        } else if al_truthy(&(xa_mac_bnds_typed_p(head(args)))) {
            true
        } else {
            xa_mac_has_match_loop(xa_rev_prepend_safe(tail(args), xa_push_mc_rhss_safe(head(args), rem)))
        }
    } else if (hn == "mv-let") {
        if pairp(args).is_none() {
            xa_mac_has_match_loop(rem)
        } else {
            xa_mac_has_match_loop(xa_rev_prepend_safe(tail(args), rem))
        }
    } else if (hn == "lambda") {
        if pairp(args).is_none() {
            xa_mac_has_match_loop(rem)
        } else {
            xa_mac_has_match_loop(xa_rev_prepend_safe(nth(4, xa_parse_lambda_hdr(args)), rem))
        }
    } else if (hn == "case") {
        if pairp(args).is_none() {
            xa_mac_has_match_loop(rem)
        } else {
            xa_mac_has_match_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)))
        }
    } else if (hn == "cond") {
        xa_mac_has_match_loop(xa_leaf_cond_push(args, rem))
    } else if (hn == "__xa_setq") {
        if (pairp(args) && pairp(tail(args))) {
            xa_mac_has_match_loop(cons(nth(1, args), rem))
        } else {
            xa_mac_has_match_loop(rem)
        }
    } else {
        xa_mac_has_match_loop(xa_rev_prepend_safe(args, rem))
    }
}

/// Fast-path scan detecting whether an AST contains sugar forms (`match`, `bind`, `->>`, quasiquote, typed `let`, etc.).
pub fn xa_mac_has_match_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if pairp(expr).is_none() {
            xa_mac_has_match_loop(rem)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_mac_has_match_loop(xa_rev_prepend_safe(expr, rem))
            } else {
                let __xar_case_k = hd;
                if __xar_case_k == sym("match") || __xar_case_k == sym("bind") || __xar_case_k == sym("recv-match") || __xar_case_k == sym("par-let") || __xar_case_k == sym("future") || __xar_case_k == sym("->>") || __xar_case_k == sym("quasiquote") || __xar_case_k == sym("unquote") || __xar_case_k == sym("unquote-splicing") {
                    true
                } else if __xar_case_k == sym("quote") {
                    xa_mac_has_match_loop(rem)
                } else if __xar_case_k == sym("map") {
                    if al_truthy(&(xa_mac_even_len_p(args))) {
                        true
                    } else {
                        xa_mac_has_match_loop(xa_rev_prepend_safe(args, rem))
                    }
                } else if __xar_case_k == sym("let") || __xar_case_k == sym("let*") {
                    if pairp(args).is_none() {
                        xa_mac_has_match_loop(rem)
                    } else if al_truthy(&(xa_mac_bnds_typed_p(head(args)))) {
                        true
                    } else {
                        xa_mac_has_match_loop(xa_rev_prepend_safe(tail(args), xa_push_mc_rhss_safe(head(args), rem)))
                    }
                } else if __xar_case_k == sym("mv-let") {
                    if pairp(args).is_none() {
                        xa_mac_has_match_loop(rem)
                    } else {
                        xa_mac_has_match_loop(xa_rev_prepend_safe(tail(args), rem))
                    }
                } else if __xar_case_k == sym("lambda") {
                    if pairp(args).is_none() {
                        xa_mac_has_match_loop(rem)
                    } else {
                        xa_mac_has_match_loop(xa_rev_prepend_safe(nth(4, xa_parse_lambda_hdr(args)), rem))
                    }
                } else if __xar_case_k == sym("case") {
                    if pairp(args).is_none() {
                        xa_mac_has_match_loop(rem)
                    } else {
                        xa_mac_has_match_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)))
                    }
                } else if __xar_case_k == sym("cond") {
                    xa_mac_has_match_loop(xa_leaf_cond_push(args, rem))
                } else {
                    let raw = hd.to_string();
                    let n = raw.len();
                    if ((n < 3) || (n > 16)) {
                        xa_mac_has_match_loop(xa_rev_prepend_safe(args, rem))
                    } else {
                        match al_at(raw, 0) {
                            95 | 66 | 67 | 70 | 76 | 77 | 80 | 81 | 82 | 85 => {
                                xa_mac_has_match_str(string_downcase(raw), args, rem)
                            }
                            98 | 99 | 102 | 108 | 109 | 112 | 113 | 114 | 117 => {
                                if al_truthy(&(xa_str_has_upper_p(raw, 1, n))) {
                                    xa_mac_has_match_str(string_downcase(raw), args, rem)
                                } else {
                                    xa_mac_has_match_loop(xa_rev_prepend_safe(args, rem))
                                }
                            }
                            _ => {
                                xa_mac_has_match_loop(xa_rev_prepend_safe(args, rem))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Checks whether a `defun` signature tail begins with `-> <ret-type>` followed by body forms.
pub fn xa_defun_has_ret_p(rest: Val) -> Val {
    (
        pairp(rest) &&
        (
            symbolp(head(rest)) &&
            ((head(rest).to_string() == "->") && (pairp(tail(rest)) && pairp(tail(tail(rest)))))
        )
    )
}

/// Parses a `lambda` argument tail `(params [-> RetType] body...)` into `(rawps pnames hasret rawret body)`.
pub fn xa_parse_lambda_hdr(args: Val) -> Val {
    if pairp(args).is_none() {
        vec![None, None, None, None, None]
    } else {
        let rawps = head(args);
        let pnames = xa_pure_param_names(rawps, None);
        let rest = tail(args);
        let hasret = xa_defun_has_ret_p(rest);
        let rawret = (if al_truthy(&(hasret)) { nth(1, rest) } else { None });
        let body = (if al_truthy(&(hasret)) { tail(tail(rest)) } else { rest });
        vec![rawps, pnames, hasret, rawret, body]
    }
}

/// Tests whether a datum is a `!`-prefixed annotation symbol (capability or uniqueness).
pub fn xa_sym_bang_p(x: Val) -> Val {
    if symbolp(x) {
        {
            let s = x.to_string();
            ((s.len() > 0) && (al_at(s, 0) == 33))
        }
    } else {
        None
    }
}

/// Separates an optional `!cap` or `(!c1 !c2)` capability annotation from a `defun` body.
pub fn xa_defun_split_cap(rest: Val) -> Val {
    if (pairp(rest) && pairp(tail(rest))) {
        let c0 = head(rest);
        if al_truthy(&(xa_sym_bang_p(c0))) {
            vec![true, c0, tail(rest)]
        } else if (pairp(c0) && al_truthy(&(xa_sym_bang_p(head(c0))))) {
            vec![true, c0, tail(rest)]
        } else {
            vec![None, None, rest]
        }
    } else {
        vec![None, None, rest]
    }
}

/// Parses a `defun` tail after its parameter list into `(has-ret raw-ret has-cap raw-cap body)`.
pub fn xa_split_defun_sig(rest: Val) -> Val {
    let hasret = xa_defun_has_ret_p(rest);
    let rawret = (if al_truthy(&(hasret)) { nth(1, rest) } else { None });
    let afterret = (if al_truthy(&(hasret)) { tail(tail(rest)) } else { rest });
    let cr = xa_defun_split_cap(afterret);
    vec![hasret, rawret, head(cr), nth(1, cr), nth(2, cr)]
}

/// Names a refinement predicate head (`(= result 1)`, `(and ...)`): the vocabulary that tells a refinement
/// apart from a nested type argument in a 2-element return spec.
pub fn xa_ret_pred_head_sym_p(hd: Val) -> Val {
    if symbolp(hd) {
        if (!hd.is_none()) {
            xa_str_in(string_downcase(hd.to_string()), "=", "<", ">", "<=", ">=", "fx=", "fx<", "fx>", "fx<=", "fx>=", "f64=", "f64<", "f64>", "and", "or", "not", "eq", "equal", "null", "pairp", "vecp", "pvecp", "mapp", "numberp", "stringp", "symbolp", "futurep")
        } else {
            None
        }
    } else {
        None
    }
}

/// Tests whether `hd` names a declared parameterized user type (a generic struct, ADT, or type alias) in the
/// caller's declaration context `ctx`: `(tbl stbl isstypes)` for the scanner's type table, `(env env)` for
/// module and template rewriting, `(ta sdmap tamap)` for the alias pass, or `nil` (no user types known).
/// The reader folds symbol case, so only the declarations can tell `(Box i64)` from a predicate call.
pub fn xa_ret_user_type_head_p(hd: Val, ctx: Val) -> Val {
    if (ctx.is_none() || hd.is_none() || symbolp(hd).is_none()) {
        None
    } else {
        let nm = string_downcase(hd.to_string());
        let k = head(ctx);
        if al_eq(k, sym("tbl")) {
            let td = xa_lookup_tdecl_info(nm, nth(1, ctx), nth(2, ctx));
            ((!td.is_none()) && (numberp(nth(1, td)) && (nth(1, td) > 0)))
        } else if al_eq(k, sym("env")) {
            let ar = xa_mod_type_arity(hd, nth(1, ctx));
            (numberp(ar) && (ar > 0))
        } else if al_eq(k, sym("ta")) {
            let sh = xa_avl_get(nm, nth(1, ctx));
            let ah = xa_avl_get(nm, nth(2, ctx));
            (
                ((!sh.is_none()) && (numberp(tail(sh)) && (tail(sh) > 0))) ||
                ((!ah.is_none()) && (pairp(tail(ah)) && (numberp(nth(0, tail(ah))) && (nth(0, tail(ah)) > 0))))
            )
        } else {
            None
        }
    }
}

/// Recognizes the shape of a closed union form `(or T1 T2 ...)`: a proper list with at least two arguments.
pub fn xa_ret_or_union_shape_p(p0: Val) -> Val {
    if pairp(p0) {
        if symbolp(head(p0)) {
            if (!head(p0).is_none()) {
                if (string_downcase(head(p0).to_string()) == "or") {
                    (if al_truthy(&(xa_proper_list_p(p0))) { (xa_list_len(tail(p0)) >= 2) } else { None })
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

/// Explicit-stack check that every pending `(or ...)` argument reads as a type rather than as a predicate call: a bare
/// symbol (`i64`), the nullable `nil` member, a builtin container application, an application of a user type declared
/// in `ctx` (see `xa-ret-user-type-head-p`), or a nested closed union, whose own arguments are pushed in turn.
pub fn xa_ret_or_type_args_loop(stk: Val, ctx: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let a = head(stk);
        let rem = tail(stk);
        if (a.is_none() || symbolp(a)) {
            xa_ret_or_type_args_loop(rem, ctx)
        } else if pairp(a).is_none() {
            None
        } else if symbolp(head(a)).is_none() {
            None
        } else if al_truthy(&(xa_ret_or_union_shape_p(a))) {
            xa_ret_or_type_args_loop(xa_rev_prepend_safe(tail(a), rem), ctx)
        } else if al_truthy(&(xa_ret_pred_head_sym_p(head(a)))) {
            None
        } else if (al_truthy(&(xa_ret_user_type_head_p(head(a), ctx))) ||
            al_truthy(&(xa_str_in(string_downcase(head(a).to_string()), "list", "vec", "pvec", "!vec", "map", "!map", "pair", "tuple", "fn", "?", "pid", "future", "slice", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec", "!i64-vec", "!f64-vec", "!f32-vec", "!i32-vec", "!u8-vec")))) {
            xa_ret_or_type_args_loop(rem, ctx)
        } else {
            None
        }
    }
}

/// Recognizes a closed union TYPE argument `(or T1 T2 ...)` (nested unions and `nil` members included), so the `or`
/// refinement head never swallows the element type of `-> (<container> (or ...))`.
pub fn xa_ret_or_type_union_p(p0: Val, ctx: Val) -> Val {
    if al_truthy(&(xa_ret_or_union_shape_p(p0))) {
        xa_ret_or_type_args_loop(tail(p0), ctx)
    } else {
        None
    }
}

/// Tests whether a 2-element return spec's second item starts with a known refinement predicate head,
/// distinguishing `(list (= x 999))` refinements from nested type arguments like `(list (or i64 str))` and
/// `(list (or (Box i64) str))` (whose user type `ctx` declares; see `xa-ret-user-type-head-p`).
pub fn xa_ret_pred_head_ctx_p(p0: Val, ctx: Val) -> Val {
    if pairp(p0) {
        if al_truthy(&(xa_ret_pred_head_sym_p(head(p0)))) {
            (xa_ret_or_type_union_p(p0, ctx)).is_none()
        } else {
            None
        }
    } else {
        None
    }
}

/// Context-free `xa-ret-pred-head-ctx-p`, for callers that know no user type declarations.
pub fn xa_ret_pred_head_p(p0: Val) -> Val {
    xa_ret_pred_head_ctx_p(p0, None)
}

/// Splits a return refinement `(T (pred result ...))` under optional local `tpset` while leaving generic return types intact.
pub fn xa_split_ret_refinement_tp(rawret: Val, stbl: Val, isstypes: Val, tpset: Val) -> Val {
    if (pairp(rawret) &&
        al_truthy(&(xa_proper_list_p(rawret))) &&
        pairp(tail(rawret)) &&
        tail(tail(rawret)).is_none()) {
        let t0 = head(rawret);
        let p0 = nth(1, rawret);
        let res_is_tp = ((!tpset.is_none()) && (!(xa_sb_has_p("result", tpset)).is_none()));
        let ment_res = (if res_is_tp.is_none() { xa_ret_mentions_result_p(p0) } else { None });
        if pairp(p0).is_none() {
            cons(rawret, None)
        } else if symbolp(t0) {
            let ts = string_downcase(t0.to_string());
            if ((ts == "values") || (ts == "fn") || (ts == "struct") || (ts == "?") || (ts == "tuple")) {
                cons(rawret, None)
            } else {
                let td = xa_lookup_tdecl_info(ts, stbl, isstypes);
                if ((!td.is_none()) && (nth(1, td) > 0)) {
                    if ((nth(1, td) == 1) &&
                        ment_res.is_none() &&
                        al_truthy(&(xa_is_type_expr_loop(vec![cons(p0, true)], stbl, isstypes, tpset, true, true)))) {
                        cons(rawret, None)
                    } else if al_truthy(&(ment_res)) {
                        cons(t0, p0)
                    } else {
                        cons(rawret, None)
                    }
                } else if ((ts == "list") ||
                    (ts == "vec") ||
                    (ts == "pvec") ||
                    (ts == "!vec") ||
                    (ts == "future") ||
                    (ts == "pid")) {
                    if (al_truthy(&(ment_res)) ||
                        al_truthy(&(xa_ret_pred_head_ctx_p(p0, vec![sym("tbl"), stbl, isstypes])))) {
                        cons(t0, p0)
                    } else {
                        cons(rawret, None)
                    }
                } else {
                    cons(t0, p0)
                }
            }
        } else {
            cons(t0, p0)
        }
    } else {
        cons(rawret, None)
    }
}

/// Splits a return refinement `(T (pred result ...))` while leaving generic return types like `(list T)` intact.
pub fn xa_split_ret_refinement_in(rawret: Val, stbl: Val, isstypes: Val) -> Val {
    xa_split_ret_refinement_tp(rawret, stbl, isstypes, None)
}

/// Whitelist of valid capability annotation names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`, `actors`,
/// `jit`, `try`, `dyn`, `ffi`).
pub fn xa_cap_name_valid_p(low: Val) -> Val {
    (
        (low == "io") ||
        (
            (low == "fs-ro") ||
            (
                (low == "fs-rw") ||
                (
                    (low == "fs") ||
                    (
                        (low == "net") ||
                        (
                            (low == "exec") ||
                            (
                                (low == "actors") ||
                                ((low == "jit") || ((low == "try") || ((low == "dyn") || (low == "ffi"))))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Formats a list of capability symbols into `(!c1 !c2)` syntax for diagnostics and metadata.
pub fn xa_fmt_cap_list_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        concat(acc, ")")
    } else {
        let sep = (if (acc.len() == 1) { "" } else { " " });
        xa_fmt_cap_list_loop(tail(xs), concat(acc, concat(sep, head(xs).to_string())))
    }
}

/// Validates one `!cap` or declared `!e` effect variable annotation against `effset`, returning `('cap . low)` or `('evar . low)`.
pub fn xa_parse_one_cap_in(sym_2: Val, effset: Val) -> Val {
    if symbolp(sym_2).is_none() {
        panic!("{}", concat("Unknown capability annotation: ", sym_2.to_string()));
    } else {
        let raw = sym_2.to_string();
        if ((raw.len() < 2) || (!(al_at(raw, 0) == 33))) {
            panic!("{}", concat("Unknown capability annotation: ", raw));
        } else {
            let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if (low == "pure") {
                panic!("{}", "Capability error: functions are pure by default; !pure is removed");
            } else if al_truthy(&(xa_cap_name_valid_p(low))) {
                cons(sym("cap"), low)
            } else if ((!effset.is_none()) && al_truthy(&(xa_sb_has_p(low, effset)))) {
                cons(sym("evar"), low)
            } else {
                panic!("{}", concat("Unknown capability annotation: ", raw));
            }
        }
    }
}

/// Validates a list of `!cap`/`!e` capability annotations against `effset`, partitioning them into `(caps evars)`.
pub fn xa_parse_cap_list_in(xs: Val, effset: Val, caps: Val, evs: Val) -> Val {
    if xs.is_none() {
        vec![reverse(caps), reverse(evs)]
    } else if pairp(xs).is_none() {
        panic!("{}", "Unknown capability annotation: invalid capability list");
    } else {
        let pr = xa_parse_one_cap_in(head(xs), effset);
        if al_eq(head(pr), sym("evar")) {
            xa_parse_cap_list_in(tail(xs), effset, caps, cons(tail(pr), evs))
        } else {
            xa_parse_cap_list_in(tail(xs), effset, cons(tail(pr), caps), evs)
        }
    }
}

/// Parses a `defun` capability annotation allowing declared effect variables in `effset`, returning `(list (cons caps rawstr) evars)`.
pub fn xa_parse_fn_cap_spec_in(c0: Val, effset: Val) -> Val {
    if symbolp(c0) {
        let pr = xa_parse_one_cap_in(c0, effset);
        if al_eq(head(pr), sym("evar")) {
            vec![cons(None, c0.to_string()), vec![tail(pr)]]
        } else {
            vec![cons(vec![tail(pr)], c0.to_string()), None]
        }
    } else if pairp(c0) {
        let res = xa_parse_cap_list_in(c0, effset, None, None);
        let caps = nth(0, res);
        let evs = nth(1, res);
        if (caps.is_none() && evs.is_none()) {
            panic!("{}", "Unknown capability annotation: empty capability list");
        } else {
            vec![cons(caps, xa_fmt_cap_list_loop(c0, "(")), evs]
        }
    } else {
        panic!("{}", "Unknown capability annotation: invalid capability spec");
    }
}

/// Peels leading `requires`, `ensures`, and `decreases` contract clauses off a function body.
pub fn xa_split_defun_contracts(body: Val, reqs: Val, enss: Val, decs: Val) -> Val {
    if (pairp(body) && pairp(tail(body))) {
        let form = head(body);
        if (pairp(form) && symbolp(head(form))) {
            let hn = string_downcase(head(form).to_string());
            if (hn == "requires") {
                xa_split_defun_contracts(tail(body), xa_append_fast(reqs, tail(form)), enss, decs)
            } else if (hn == "ensures") {
                xa_split_defun_contracts(tail(body), reqs, xa_append_fast(enss, tail(form)), decs)
            } else if (hn == "decreases") {
                xa_split_defun_contracts(tail(body), reqs, enss, xa_append_fast(decs, tail(form)))
            } else {
                vec![reqs, enss, decs, body]
            }
        } else {
            vec![reqs, enss, decs, body]
        }
    } else {
        vec![reqs, enss, decs, body]
    }
}

/// Wraps a return expression in runtime `ensures` checks triggering `__xa_contract_fail` on failure.
pub fn xa_wrap_ensures_loop(revs: Val, fname: Val, acc: Val) -> Val {
    if revs.is_none() {
        acc
    } else {
        let msg = concat("Contract violation: ensures in ", fname);
        let nacc = vec![sym("if"), head(revs), acc, vec![sym("__xa_contract_fail"), msg]];
        xa_wrap_ensures_loop(tail(revs), fname, nacc)
    }
}

/// Wraps a function body in runtime `requires` precondition checks triggering `__xa_contract_fail`.
pub fn xa_wrap_requires_loop(revs: Val, fname: Val, acc: Val) -> Val {
    if revs.is_none() {
        acc
    } else {
        let msg = concat("Contract violation: requires in ", fname);
        let nacc = vec![sym("if"), head(revs), acc, vec![sym("__xa_contract_fail"), msg]];
        xa_wrap_requires_loop(tail(revs), fname, nacc)
    }
}

/// Wraps a function body in runtime non-negativity checks for `decreases` termination measures.
pub fn xa_wrap_decreases_loop(revs: Val, fname: Val, acc: Val) -> Val {
    if revs.is_none() {
        acc
    } else {
        let msg = concat("Contract violation: decreases < 0 in ", fname);
        let nacc = vec![
            sym("if"),
            vec![sym("__xa_contract_nonnegative"), head(revs), 0],
            acc,
            vec![sym("__xa_contract_fail"), msg]
        ];
        xa_wrap_decreases_loop(tail(revs), fname, nacc)
    }
}

/// Generates `(result __xa_cr1 ... __xa_cr<N-1>)` binder names for multi-value `ensures` contract checks.
pub fn xa_contract_result_names(n: Val, idx: Val, acc: Val) -> Val {
    if (idx >= n) {
        reverse(acc)
    } else {
        xa_contract_result_names(n, al_wrap((idx + 1)), cons(
            (if (idx == 0) { sym("result") } else { string_to_symbol(concat("__xa_cr", idx.to_string())) }),
            acc
        ))
    }
}

/// Emits a persistent vector update through the builtin closure, never the FBIP updater.
/// The predicate and nonempty guard make the same-element update total on valid input.
pub fn xa_cc_copy_vec(v: Val, base: Val) -> Val {
    let pred = string_to_symbol(concat("__xa_b_", concat(base, "p")));
    let lenop = string_to_symbol(concat("__xa_b_", concat(base, "-len")));
    let refop = string_to_symbol(concat("__xa_b_", concat(base, "-ref")));
    let setop = string_to_symbol(concat("__xa_b_", concat(base, "-set")));
    let idx = if (base == "vec") {
        vec![sym("if"), vec![sym("__xa_b_fx>"), vec![lenop, v], 1], 1, 0]
    } else {
        0
    };
    vec![
        sym("if"),
        vec![sym("and"), vec![pred, v], vec![sym("__xa_b_fx>"), vec![lenop, v], 0]],
        vec![sym("__xa_b_funcall"), setop, v, idx, vec![refop, v, idx]],
        v
    ]
}

/// Copy the body input, leaving the original handle in scope for `ensures`. Persistent insertion and
/// deletion of a fresh identity key give the body a new HAMT header; its older shared nodes are not FBIP-owned.
pub fn xa_cc_copy_map(v: Val) -> Val {
    let key = sym("__xa_cc_key");
    vec![
        sym("if"),
        vec![sym("__xa_b_mapp"), v],
        vec![
            sym("let"),
            vec![vec![key, vec![sym("lambda"), None, None]]],
            vec![sym("__xa_b_map-del"), vec![sym("__xa_b_funcall"), sym("__xa_b_map-put"), v, key, None], key]
        ],
        v
    ]
}

/// Recognizes a contract snapshot wrapper tag `(cc-copy <param-sym>)` carrying the original parameter symbol.
pub fn xa_cc_copy_tag_p(tag: Val) -> Val {
    (pairp(tag) && (al_eq(head(tag), sym("cc-copy")) && (pairp(tail(tag)) && symbolp(nth(1, tag)))))
}

/// Tests whether parameter name `s` is already in a small provenance list `xs`.
pub fn xa_cc_str_mem_p(s: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (s == head(xs)) {
        true
    } else {
        xa_cc_str_mem_p(s, tail(xs))
    }
}

/// Unions two parameter-provenance string lists without duplicates.
pub fn xa_cc_pset_union(a: Val, b: Val) -> Val {
    if a.is_none() {
        b
    } else if b.is_none() {
        a
    } else if al_truthy(&(xa_cc_str_mem_p(head(a), b))) {
        xa_cc_pset_union(tail(a), b)
    } else {
        xa_cc_pset_union(tail(a), cons(head(a), b))
    }
}

/// Marks every parameter name in provenance list `ps` as potentially mutated in AVL set `mut`.
pub fn xa_cc_mut_mark(ps: Val, mut_: Val) -> Val {
    if ps.is_none() {
        mut_
    } else {
        xa_cc_mut_mark(tail(ps), xa_avl_put(head(ps), true, mut_))
    }
}

/// Initializes provenance env mapping each `!T` parameter name to `(name)` and non-unique params to `nil`.
pub fn xa_cc_mut_init_env(params: Val, pu: Val, env: Val) -> Val {
    if params.is_none() {
        env
    } else {
        let nm = head(params).to_string();
        let u = (if pairp(pu) { head(pu) } else { None });
        let rpu = (if pairp(pu) { tail(pu) } else { None });
        xa_cc_mut_init_env(tail(params), rpu, xa_avl_put(nm, (if al_truthy(&(u)) { vec![nm] } else { None }), env))
    }
}

/// Shadows a list of local binder symbols in provenance `env` by mapping each to `nil`.
pub fn xa_cc_mut_shadow_syms(syms: Val, env: Val) -> Val {
    if syms.is_none() {
        env
    } else {
        xa_cc_mut_shadow_syms(tail(syms), xa_avl_put(head(syms).to_string(), None, env))
    }
}

/// Marks parameter provenances for every argument passed to a callee's `!T` parameter slot.
pub fn xa_cc_mut_mark_call(pvals: Val, pu: Val, mut_: Val) -> Val {
    if (pvals.is_none() || pu.is_none()) {
        mut_
    } else {
        let mut1 = (if al_truthy(&(head(pu))) { xa_cc_mut_mark(head(pvals), mut_) } else { mut_ });
        xa_cc_mut_mark_call(tail(pvals), tail(pu), mut1)
    }
}

/// Evaluates a sequence of forms in the contract mutation-provenance scan, forwarding only the final provenance.
pub fn xa_cc_mut_seq(forms: Val, env: Val, mut_: Val, kstk: Val, state: Val) -> Val {
    if forms.is_none() {
        xa_cc_mut_cont(None, mut_, kstk, state)
    } else if tail(forms).is_none() {
        xa_cc_mut_eval(head(forms), env, mut_, kstk, state)
    } else {
        xa_cc_mut_eval(head(forms), env, mut_, cons(vec![sym("seq"), tail(forms), env], kstk), state)
    }
}

/// Starts parallel `let` provenance evaluation, binding all evaluated RHS provenances before scanning `body`.
pub fn xa_cc_mut_eval_let(bnds: Val, body: Val, oenv: Val, cenv: Val, mut_: Val, kstk: Val, state: Val) -> Val {
    if bnds.is_none() {
        xa_cc_mut_seq(body, cenv, mut_, kstk, state)
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() || pairp(tail(b0)).is_none()) {
            xa_cc_mut_eval_let(tail(bnds), body, oenv, cenv, mut_, kstk, state)
        } else {
            xa_cc_mut_eval(nth(1, b0), oenv, mut_, cons(vec![sym("let-bnd"), xa_mac_bnd_var(b0).to_string(), tail(bnds), body, oenv, cenv], kstk), state)
        }
    }
}

/// Starts sequential `let*` provenance evaluation, extending `cenv` after each binding RHS.
pub fn xa_cc_mut_eval_letstar(bnds: Val, body: Val, cenv: Val, mut_: Val, kstk: Val, state: Val) -> Val {
    if bnds.is_none() {
        xa_cc_mut_seq(body, cenv, mut_, kstk, state)
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() || pairp(tail(b0)).is_none()) {
            xa_cc_mut_eval_letstar(tail(bnds), body, cenv, mut_, kstk, state)
        } else {
            xa_cc_mut_eval(nth(1, b0), cenv, mut_, cons(vec![sym("letstar-bnd"), xa_mac_bnd_var(b0).to_string(), tail(bnds), body, cenv], kstk), state)
        }
    }
}

/// Evaluates `cond` clauses in the mutation-provenance scan, unioning all arm provenances.
pub fn xa_cc_mut_eval_cond(cls: Val, env: Val, acc: Val, mut_: Val, kstk: Val, state: Val) -> Val {
    if cls.is_none() {
        xa_cc_mut_cont(acc, mut_, kstk, state)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_cc_mut_eval_cond(tail(cls), env, acc, mut_, kstk, state)
        } else {
            xa_cc_mut_eval(head(cl), env, mut_, cons(vec![sym("cond-tst"), cl, tail(cls), env, acc], kstk), state)
        }
    }
}

/// Evaluates `case` clauses in the mutation-provenance scan, unioning all arm provenances.
pub fn xa_cc_mut_eval_case(cls: Val, env: Val, acc: Val, mut_: Val, kstk: Val, state: Val) -> Val {
    if cls.is_none() {
        xa_cc_mut_cont(acc, mut_, kstk, state)
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || pairp(tail(cl)).is_none()) {
            xa_cc_mut_eval_case(tail(cls), env, acc, mut_, kstk, state)
        } else {
            xa_cc_mut_seq(tail(cl), env, mut_, cons(vec![sym("case-cl"), tail(cls), env, acc], kstk), state)
        }
    }
}

/// Evaluates `or` operands left-to-right in the mutation-provenance scan, unioning their provenances.
pub fn xa_cc_mut_eval_or(args: Val, env: Val, acc: Val, mut_: Val, kstk: Val, state: Val) -> Val {
    if args.is_none() {
        xa_cc_mut_cont(acc, mut_, kstk, state)
    } else {
        xa_cc_mut_eval(head(args), env, mut_, cons(vec![sym("or-arg"), tail(args), env, acc], kstk), state)
    }
}

/// Applies callee `!T` parameter and FBIP updater mutation effects once all call arguments are evaluated.
pub fn xa_cc_mut_finish_call(hn: Val, pvals: Val, env: Val, mut_: Val, kstk: Val, state: Val) -> Val {
    let is_bi = xa_bi_alias_p(hn);
    let bhn = (if al_truthy(&(is_bi)) { xa_bi_name(hn) } else { hn });
    let funs = nth(0, state);
    if (is_bi.is_none() && (!(xa_sb_has_p(hn, env)).is_none())) {
        xa_cc_mut_cont(None, mut_, kstk, state)
    } else {
        let frec = if al_truthy(&(is_bi)) {
            None
        } else {
            {
                let fh0 = xa_sb_get_val(hn, funs);
                if fh0.is_none() {
                    xa_sb_get_val(string_downcase(hn), funs)
                } else {
                    fh0
                }
            }
        };
        if (!frec.is_none()) {
            let utbl = nth(1, state);
            let uhit = xa_uq_utbl_get(hn, utbl);
            let pu = (if (uhit.is_none() || tail(uhit).is_none()) { None } else { head(tail(uhit)) });
            let mut1 = xa_cc_mut_mark_call(pvals, pu, mut_);
            xa_cc_mut_cont(None, mut1, kstk, state)
        } else {
            let tidx = xa_uq_upd_target_idx(bhn, xa_list_len(pvals));
            if (tidx >= 0) {
                let tp = nth(tidx, pvals);
                xa_cc_mut_cont(tp, xa_cc_mut_mark(tp, mut_), kstk, state)
            } else if ((bhn == "send") && (xa_list_len(pvals) == 2)) {
                xa_cc_mut_cont(None, xa_cc_mut_mark(nth(1, pvals), mut_), kstk, state)
            } else {
                xa_cc_mut_cont(None, mut_, kstk, state)
            }
        }
    }
}

/// Explicit-stack provenance evaluator tracking which `!T` parameters reach an FBIP updater or `!T` callee slot.
pub fn xa_cc_mut_eval(expr: Val, env: Val, mut_: Val, kstk: Val, state: Val) -> Val {
    if (expr.is_none() || numberp(expr) || stringp(expr) || al_eq(expr, true)) {
        xa_cc_mut_cont(None, mut_, kstk, state)
    } else if symbolp(expr) {
        xa_cc_mut_cont(xa_sb_get_val(expr.to_string(), env), mut_, kstk, state)
    } else if pairp(expr).is_none() {
        xa_cc_mut_cont(None, mut_, kstk, state)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_cc_mut_seq(expr, env, mut_, cons(vec![sym("discard-nil")], kstk), state)
        } else {
            let hn = hd.to_string();
            if ((hn == "quote") || (hn == "__xa_vec_lit") || (hn == "function")) {
                xa_cc_mut_cont(None, mut_, kstk, state)
            } else if (hn == "__xa_uniq") {
                if pairp(tail(args)) {
                    xa_cc_mut_eval(nth(1, args), env, mut_, kstk, state)
                } else {
                    xa_cc_mut_cont(None, mut_, kstk, state)
                }
            } else if ((hn == "progn") || (hn == "with-arena") || (hn == "and")) {
                xa_cc_mut_seq(args, env, mut_, kstk, state)
            } else if (hn == "or") {
                xa_cc_mut_eval_or(args, env, None, mut_, kstk, state)
            } else if (hn == "let") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    xa_cc_mut_cont(None, mut_, kstk, state)
                } else {
                    xa_cc_mut_eval_let(head(args), tail(args), env, env, mut_, kstk, state)
                }
            } else if (hn == "let*") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    xa_cc_mut_cont(None, mut_, kstk, state)
                } else {
                    xa_cc_mut_eval_letstar(head(args), tail(args), env, mut_, kstk, state)
                }
            } else if (hn == "mv-let") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none() || pairp(tail(tail(args))).is_none()) {
                    xa_cc_mut_cont(None, mut_, kstk, state)
                } else {
                    xa_cc_mut_eval(nth(1, args), env, mut_, cons(vec![sym("mvlet"), head(args), tail(tail(args)), env], kstk), state)
                }
            } else if (hn == "lambda") {
                if pairp(args).is_none() {
                    xa_cc_mut_cont(None, mut_, kstk, state)
                } else {
                    let lh = xa_parse_lambda_hdr(args);
                    let lenv = xa_cc_mut_shadow_syms(nth(1, lh), env);
                    xa_cc_mut_seq(nth(4, lh), lenv, mut_, cons(vec![sym("discard-nil")], kstk), state)
                }
            } else if (hn == "__xa_while") {
                xa_cc_mut_seq(args, env, mut_, cons(vec![sym("discard-nil")], kstk), state)
            } else if (hn == "__xa_setq") {
                if pairp(tail(args)) {
                    xa_cc_mut_eval(nth(1, args), env, mut_, kstk, state)
                } else {
                    xa_cc_mut_cont(None, mut_, kstk, state)
                }
            } else if (hn == "if") {
                let argc = xa_list_len(args);
                if ((argc < 2) || (argc > 3)) {
                    xa_cc_mut_seq(args, env, mut_, cons(vec![sym("discard-nil")], kstk), state)
                } else {
                    xa_cc_mut_eval(head(args), env, mut_, cons(
                        vec![sym("if-thn"), nth(1, args), (if (argc == 3) { nth(2, args) } else { None }), (argc == 3), env],
                        kstk
                    ), state)
                }
            } else if (hn == "cond") {
                xa_cc_mut_eval_cond(args, env, None, mut_, kstk, state)
            } else if (hn == "case") {
                if pairp(args).is_none() {
                    xa_cc_mut_cont(None, mut_, kstk, state)
                } else {
                    xa_cc_mut_eval(head(args), env, mut_, cons(vec![sym("case-key"), tail(args), env], kstk), state)
                }
            } else if ((hn == "catch-return") ||
                (hn == "return-val") ||
                (hn == "values") ||
                (hn == "__xa_par_run") ||
                (hn == "__xa_future") ||
                (hn == "__xa_par_vec") ||
                (hn == "__xa_par_ref")) {
                xa_cc_mut_seq(args, env, mut_, cons(vec![sym("discard-nil")], kstk), state)
            } else if args.is_none() {
                xa_cc_mut_finish_call(hn, None, env, mut_, kstk, state)
            } else {
                xa_cc_mut_eval(head(args), env, mut_, cons(vec![sym("call-arg"), hn, None, tail(args), env], kstk), state)
            }
        }
    }
}

/// Continuation machine for `xa-cc-mut-eval`, returning `(provenance . mutated-param-set)` when `kstk` empties.
pub fn xa_cc_mut_cont(pval: Val, mut_: Val, kstk: Val, state: Val) -> Val {
    if kstk.is_none() {
        cons(pval, mut_)
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if al_eq(kind, sym("seq")) {
            xa_cc_mut_seq(nth(1, fr), nth(2, fr), mut_, rem, state)
        } else if al_eq(kind, sym("discard-nil")) {
            xa_cc_mut_cont(None, mut_, rem, state)
        } else if al_eq(kind, sym("let-bnd")) {
            let nenv = xa_avl_put(nth(1, fr), pval, nth(5, fr));
            xa_cc_mut_eval_let(nth(2, fr), nth(3, fr), nth(4, fr), nenv, mut_, rem, state)
        } else if al_eq(kind, sym("letstar-bnd")) {
            let nenv = xa_avl_put(nth(1, fr), pval, nth(4, fr));
            xa_cc_mut_eval_letstar(nth(2, fr), nth(3, fr), nenv, mut_, rem, state)
        } else if al_eq(kind, sym("mvlet")) {
            let nenv = xa_cc_mut_shadow_syms(nth(1, fr), nth(3, fr));
            xa_cc_mut_seq(nth(2, fr), nenv, mut_, rem, state)
        } else if al_eq(kind, sym("if-thn")) {
            xa_cc_mut_eval(nth(1, fr), nth(4, fr), mut_, cons(vec![sym("if-els"), nth(2, fr), nth(3, fr), nth(4, fr)], rem), state)
        } else if al_eq(kind, sym("if-els")) {
            if al_truthy(&(nth(2, fr))) {
                xa_cc_mut_eval(nth(1, fr), nth(3, fr), mut_, cons(vec![sym("if-done"), pval], rem), state)
            } else {
                xa_cc_mut_cont(pval, mut_, rem, state)
            }
        } else if al_eq(kind, sym("if-done")) {
            xa_cc_mut_cont(xa_cc_pset_union(nth(1, fr), pval), mut_, rem, state)
        } else if al_eq(kind, sym("cond-tst")) {
            let cl = nth(1, fr);
            if pairp(tail(cl)) {
                xa_cc_mut_seq(tail(cl), nth(3, fr), mut_, cons(vec![sym("cond-arm"), nth(2, fr), nth(3, fr), nth(4, fr)], rem), state)
            } else {
                xa_cc_mut_eval_cond(nth(2, fr), nth(3, fr), xa_cc_pset_union(nth(4, fr), pval), mut_, rem, state)
            }
        } else if al_eq(kind, sym("cond-arm")) {
            xa_cc_mut_eval_cond(nth(1, fr), nth(2, fr), xa_cc_pset_union(nth(3, fr), pval), mut_, rem, state)
        } else if al_eq(kind, sym("case-key")) {
            xa_cc_mut_eval_case(nth(1, fr), nth(2, fr), None, mut_, rem, state)
        } else if al_eq(kind, sym("case-cl")) {
            xa_cc_mut_eval_case(nth(1, fr), nth(2, fr), xa_cc_pset_union(nth(3, fr), pval), mut_, rem, state)
        } else if al_eq(kind, sym("or-arg")) {
            xa_cc_mut_eval_or(nth(1, fr), nth(2, fr), xa_cc_pset_union(nth(3, fr), pval), mut_, rem, state)
        } else {
            let ndone = cons(pval, nth(2, fr));
            let todo = nth(3, fr);
            let env = nth(4, fr);
            if todo.is_none() {
                xa_cc_mut_finish_call(nth(1, fr), reverse(ndone), env, mut_, rem, state)
            } else {
                xa_cc_mut_eval(head(todo), env, mut_, cons(vec![sym("call-arg"), nth(1, fr), ndone, tail(todo), env], rem), state)
            }
        }
    }
}

/// Checks whether any unique parameter appearing free in `ensures` was consumed in the body.
pub fn xa_cc_any_consumed_free_p(params: Val, pu: Val, dead: Val, free: Val, uid: Val) -> Val {
    if (params.is_none() || pu.is_none()) {
        None
    } else if (al_truthy(&(head(pu))) &&
        al_truthy(&(xa_uq_dead_has_p(uid, dead))) &&
        al_truthy(&(xa_sb_has_p(head(params).to_string(), free)))) {
        true
    } else {
        xa_cc_any_consumed_free_p(tail(params), tail(pu), dead, free, al_wrap((uid + 1)))
    }
}

/// Give the body a private input when it may mutate a handle, keeping the original alive for `ensures`.
/// Non-mutating moves only rebind ownership so pointer identity `(eq result p)` is preserved.
pub fn xa_cc_copy_bind(p: Val, base: Val, copy_p: Val) -> Val {
    let v = sym("__xa_cc_input");
    let borrow = vec![sym("__xa_uniq"), None, p, sym("cc-borrow")];
    let input = if al_truthy(&(copy_p)) {
        vec![
            sym("let"),
            vec![vec![v, borrow]],
            (if (base == "map") { xa_cc_copy_map(v) } else { xa_cc_copy_vec(v, base) })
        ]
    } else {
        borrow
    };
    vec![p, vec![sym("__xa_uniq"), base, input, vec![sym("cc-copy"), p]]]
}

/// Rebind postcondition inputs as shared. Even an update in a predicate must not mutate the original
/// handle or any HAMT nodes the body retained from it.
pub fn xa_cc_shared_binds(copies: Val, acc: Val) -> Val {
    if copies.is_none() {
        reverse(acc)
    } else {
        let p = head(head(copies));
        xa_cc_shared_binds(tail(copies), cons(vec![p, vec![sym("__xa_uniq"), None, p, sym("cc-borrow")]], acc))
    }
}

/// Copies only array/map values that may be mutated in place; non-mutating moves and direct returns only rebind ownership.
/// Postconditions still see the entry value and run after the body, in their original order.
pub fn xa_cc_copy_binds_loop(params: Val, pu: Val, dead: Val, val: Val, free: Val, mut_: Val, uid: Val, acc: Val) -> Val {
    if (params.is_none() || pu.is_none()) {
        reverse(acc)
    } else {
        let p = head(params);
        let base = head(pu);
        let ps = p.to_string();
        let consumed = xa_uq_dead_has_p(uid, dead);
        let returned = (pairp(val) && (al_eq(head(val), sym("uvar")) && (uid == nth(2, val))));
        let copy_p = (!(xa_sb_has_p(ps, mut_)).is_none());
        let next = if (al_truthy(&(base)) &&
                (al_truthy(&(consumed)) || al_truthy(&(returned))) &&
                al_truthy(&(xa_sb_has_p(ps, free)))) {
            cons(xa_cc_copy_bind(p, base, copy_p), acc)
        } else {
            acc
        };
        xa_cc_copy_binds_loop(tail(params), tail(pu), dead, val, free, mut_, al_wrap((uid + 1)), next)
    }
}

/// Reuse the affine checker (including lexical shadowing and callee ownership) to detect moves and
/// potential in-place mutations in the body.
pub fn xa_cc_copy_binds(fname: Val, params: Val, pu: Val, enss: Val, body: Val, results: Val, state: Val) -> Val {
    if pu.is_none() {
        None
    } else {
        let pset = xa_o2_uniq_param_names(params, pu, None);
        let bnd = xa_sym_set_add_list(results, None);
        let free = head(xa_free_vars_loop(xa_push_exprs_with(bnd, None, enss), pset, None, None));
        if (xa_cc_any_free_p(params, pu, free)).is_none() {
            None
        } else {
            let bp = xa_uq_bind_params(params, pu, None, 1);
            let env = vec![head(bp), 0, 0, 0];
            let r = xa_uq_eval_seq(
                body,
                env,
                cons(None, None),
                tail(bp),
                None,
                vec![nth(0, state), nth(1, state), nth(2, state), fname, nth(3, state)]
            );
            let dead = nth(1, r);
            let mut_ = if al_truthy(&(xa_cc_any_consumed_free_p(params, pu, dead, free, 1))) {
                tail(xa_cc_mut_seq(body, xa_cc_mut_init_env(params, pu, None), None, None, state))
            } else {
                None
            };
            xa_cc_copy_binds_loop(params, pu, dead, head(r), free, mut_, 1, None)
        }
    }
}

/// Skip the ownership walk when no unique parameter appears free in a postcondition.
pub fn xa_cc_any_free_p(params: Val, pu: Val, free: Val) -> Val {
    if (params.is_none() || pu.is_none()) {
        None
    } else if (al_truthy(&(head(pu))) && al_truthy(&(xa_sb_has_p(head(params).to_string(), free)))) {
        true
    } else {
        xa_cc_any_free_p(tail(params), tail(pu), free)
    }
}

/// Lower runtime checks without moving postcondition evaluation across the body, guards, or earlier clauses.
pub fn xa_wrap_contracts_mv_uq(fname: Val, reqs: Val, enss: Val, decs: Val, body: Val, retcnt: Val, copies: Val, runiq: Val) -> Val {
    let body1 = if enss.is_none() {
        body
    } else {
        {
            let bexpr0 = (if tail(body).is_none() { head(body) } else { cons(sym("let"), cons(None, body)) });
            let ncap = (if (retcnt > 8) { 8 } else { retcnt });
            let results = (if (ncap <= 1) { None } else { xa_contract_result_names(ncap, 0, None) });
            let input = (if copies.is_none() { bexpr0 } else { vec![sym("let"), copies, bexpr0] });
            let bexpr = (if ((ncap <= 1) && (!runiq.is_none())) { vec![sym("__xa_uniq"), runiq, input] } else { input });
            let ret_expr = (if (ncap <= 1) { sym("result") } else { cons(sym("values"), results) });
            let checks0 = xa_wrap_ensures_loop(reverse(enss), fname, ret_expr);
            let checks = if copies.is_none() {
                checks0
            } else {
                vec![sym("let"), xa_cc_shared_binds(copies, None), checks0]
            };
            if (ncap <= 1) {
                vec![vec![sym("let"), vec![vec![sym("result"), bexpr]], checks]]
            } else {
                vec![vec![sym("mv-let"), results, bexpr, checks]]
            }
        }
    };
    let body2 = if decs.is_none() {
        body1
    } else {
        {
            let inner1 = (if tail(body1).is_none() { head(body1) } else { cons(sym("let"), cons(None, body1)) });
            vec![xa_wrap_decreases_loop(reverse(decs), fname, inner1)]
        }
    };
    if reqs.is_none() {
        body2
    } else {
        let inner2 = (if tail(body2).is_none() { head(body2) } else { cons(sym("let"), cons(None, body2)) });
        vec![xa_wrap_requires_loop(reverse(reqs), fname, inner2)]
    }
}

/// Checks whether any typed parameter default expression contains macro/sugar forms needing expansion.
pub fn xa_mac_params_need_p(ps: Val) -> Val {
    if ps.is_none() {
        None
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            if al_truthy(&(xa_mac_has_match_loop(vec![nth(2, p)]))) {
                true
            } else {
                xa_mac_params_need_p(tail(ps))
            }
        } else {
            xa_mac_params_need_p(tail(ps))
        }
    }
}

/// Checks whether a compound return-type or refinement expression contains sugar forms needing expansion.
pub fn xa_mac_ret_needs_p(hasret: Val, rawret: Val) -> Val {
    if hasret.is_none() {
        None
    } else if pairp(rawret) {
        xa_mac_has_match_loop(vec![rawret])
    } else {
        None
    }
}

/// Whole-program fast path deciding whether the struct/data/match/sugar expansion pass can be skipped.
pub fn xa_mac_top_needs_p(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "defstruct") ||
                (hn == "struct") ||
                (hn == "data") ||
                (hn == "type") ||
                (hn == "trait") ||
                (hn == "impl") ||
                (hn == "def") ||
                (hn == "def-") ||
                (hn == "__xa_mod_priv_meta") ||
                (hn == "__xa_mod_top")) {
                true
            } else if ((hn == "export") ||
                (hn == "extern-c") ||
                (hn == "export-c") ||
                (hn == "__xa_type_meta") ||
                (hn == "__xa_struct_meta") ||
                (hn == "__xa_data_meta")) {
                xa_mac_top_needs_p(tail(forms))
            } else if ((hn == "defun") || (hn == "defun-local")) {
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                if (pairp(nth(1, f)) ||
                    al_truthy(&(xa_mac_has_match_loop(nth(4, sig)))) ||
                    al_truthy(&(nth(2, sig))) ||
                    al_truthy(&(xa_mac_params_need_p(nth(2, f)))) ||
                    al_truthy(&(xa_mac_ret_needs_p(head(sig), nth(1, sig))))) {
                    true
                } else {
                    xa_mac_top_needs_p(tail(forms))
                }
            } else if al_truthy(&(xa_mac_has_match_loop(vec![f]))) {
                true
            } else {
                xa_mac_top_needs_p(tail(forms))
            }
        } else if al_truthy(&(xa_mac_has_match_loop(vec![f]))) {
            true
        } else {
            xa_mac_top_needs_p(tail(forms))
        }
    }
}

/// Extracts the field name symbol from a bare `f` or typed `(f T)` struct/variant field specification.
pub fn xa_mac_field_name(spec: Val) -> Val {
    if pairp(spec) {
        head(spec)
    } else {
        spec
    }
}

/// Extracts and normalizes a field's optional type annotation within the active type and generic scope.
pub fn xa_mac_field_type_in(spec: Val, stbl: Val, tpset: Val) -> Val {
    if (pairp(spec) && pairp(tail(spec))) {
        let _vchk = xa_chk_not_values_type(nth(1, spec));
        xa_norm_type_in(nth(1, spec), stbl, None, tpset, None)
    } else {
        0
    }
}

/// Rejects a `(values ...)` annotation on a parameter, binder or field: it is only valid as a function return type.
pub fn xa_chk_not_values_type(rawt: Val) -> Val {
    if (pairp(rawt) && symbolp(head(rawt)) && (string_downcase(head(rawt).to_string()) == "values")) {
        panic!("{}", concat("Type error: (values ...) is only allowed as a return type, got ", format_sexp(rawt)));
    } else {
        true
    }
}

/// Heuristic identifying type expressions in 2-element lists to disambiguate `(defstruct S (x T))` vs
/// `(defstruct S (x y))`.
pub fn xa_mac_field_texpr_p_in(texpr: Val, stbl: Val, tpset: Val) -> Val {
    if al_truthy(&(xa_is_type_expr_loop(vec![cons(texpr, None)], stbl, None, tpset, None, true))) {
        true
    } else if (pairp(texpr) && al_truthy(&(xa_proper_list_p(texpr))) && symbolp(head(texpr))) {
        true
    } else if symbolp(texpr) {
        let nm = string_downcase(texpr.to_string());
        if (string_find(nm, "/", 0) >= 0) {
            true
        } else if (!stbl.is_none()) {
            (
                (!(xa_sb_has_p(nm, stbl)).is_none()) ||
                (
                    (!(xa_sb_has_p(concat("__data_type:", nm), stbl)).is_none()) ||
                    (!(xa_sb_has_p(concat("__typ_decl:", nm), stbl)).is_none())
                )
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Extracts field specs from either `(defstruct S (f1 f2))` or `(defstruct S (f1 T1) (f2 T2))` syntax.
pub fn xa_mac_struct_fields_in_with(form: Val, stbl: Val, tpset: Val) -> Val {
    let r2 = tail(tail(form));
    if r2.is_none() {
        None
    } else {
        let f0 = head(r2);
        if tail(r2).is_none() {
            if f0.is_none() {
                None
            } else if pairp(f0) {
                if (symbolp(head(f0)) &&
                    pairp(tail(f0)) &&
                    tail(tail(f0)).is_none() &&
                    al_truthy(&(xa_mac_field_texpr_p_in(nth(1, f0), stbl, tpset)))) {
                    r2
                } else {
                    f0
                }
            } else {
                r2
            }
        } else {
            r2
        }
    }
}

/// Deterministic polynomial hash (mod 100000) seeding an ADT's variant discriminant base tag.
pub fn xa_data_str_hash(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_data_str_hash(s, (i + 1), n, al_mod(((acc * 31) + al_at(s, i)), 100000))
    }
}

/// Linear-probing allocator assigning each ADT a collision-free 64-tag discriminant range starting at 1000.
pub fn xa_data_alloc_base_loop(h: Val, cnt: Val, stbl: Val) -> Val {
    if (cnt >= 100000) {
        panic!("{}", "Data error: exhausted ADT tag space");
    } else {
        let base = (1000 + (h * 64));
        if (xa_sb_has_p(concat("__data_base:", base.to_string()), stbl)).is_none() {
            base
        } else {
            xa_data_alloc_base_loop(al_mod((h + 1), 100000), (cnt + 1), stbl)
        }
    }
}

/// Allocates a unique base integer tag for an ADT from its lowercased name. Under separate compilation the linker pins
/// the base (`__data_base_pin:<name>`, seeded from `__xa_data_base`) to the whole-program allocation, failing closed if
/// another type already holds that base in this unit.
pub fn xa_data_alloc_base_tag(tname: Val, stbl: Val) -> Val {
    let low = string_downcase(tname);
    let pin = xa_avl_get(concat("__data_base_pin:", low), stbl);
    if pin.is_none() {
        xa_data_alloc_base_loop(xa_data_str_hash(low, 0, low.len(), 7), 0, stbl)
    } else {
        let owner = xa_avl_get(concat("__data_base:", tail(pin).to_string()), stbl);
        if owner.is_none() {
            tail(pin)
        } else {
            panic!("{}", concat("Data error: pinned ADT tag base ", concat(tail(pin).to_string(), concat(" of ", concat(low, concat(" is taken by ", tail(owner)))))));
        }
    }
}

/// Collects and validates normalized field types for a struct or ADT variant.
pub fn xa_mac_struct_ftypes_in(fields: Val, stbl: Val, tpset: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        xa_mac_struct_ftypes_in(tail(fields), stbl, tpset, cons(xa_mac_field_type_in(head(fields), stbl, tpset), acc))
    }
}

/// Collects raw surface field type expressions for generic instantiation and static typechecking.
pub fn xa_mac_struct_rawftypes(fields: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let sp = head(fields);
        let rt = (if (pairp(sp) && pairp(tail(sp))) { nth(1, sp) } else { 0 });
        xa_mac_struct_rawftypes(tail(fields), cons(rt, acc))
    }
}

/// Validates that every struct/variant field spec is either a bare symbol or a 2-element
/// proper list `(field type)` with a symbol name, rejecting malformed or duplicate fields.
pub fn xa_mac_validate_fields(fields: Val, pfx: Val, ctx: Val, seen: Val) -> Val {
    if fields.is_none() {
        true
    } else if (!pairp(fields)) {
        panic!("{}", concat(pfx, concat(": malformed field list in ", ctx)));
    } else {
        let sp = head(fields);
        if (!(symbolp(sp) || (pairp(sp) && symbolp(head(sp)) && pairp(tail(sp)) && tail(tail(sp)).is_none()))) {
            panic!("{}", concat(pfx, concat(": invalid field specification in ", ctx)));
        } else {
            let fnm = string_downcase((if pairp(sp) { head(sp) } else { sp }).to_string());
            if (!(xa_sb_has_p(fnm, seen)).is_none()) {
                panic!("{}", concat(pfx, concat(": duplicate field name ", concat(fnm, concat(" in ", ctx)))));
            } else {
                xa_mac_validate_fields(tail(fields), pfx, ctx, xa_sb_put(fnm, true, seen))
            }
        }
    }
}

/// Validates up to 64 ADT variants (forbidding `nil`/`t`/`_`) and constructs variant tag and field metadata.
pub fn xa_mac_data_build_vmeta_in(tname: Val, vars: Val, base: Val, idx: Val, acc: Val, racc: Val, stbl: Val, tpset: Val) -> Val {
    if vars.is_none() {
        cons(reverse(acc), reverse(racc))
    } else if (!pairp(vars)) {
        panic!("{}", concat("Data error: malformed data declaration in ", tname));
    } else if (idx >= 64) {
        panic!("{}", concat("Data error: too many variants (max 64) in ", tname));
    } else {
        let v = head(vars);
        if (!(symbolp(v) || (pairp(v) && al_truthy(&(xa_proper_list_p(v))) && symbolp(head(v))))) {
            panic!("{}", concat("Data error: invalid variant spec in ", tname));
        } else {
            let vname = (if symbolp(v) { string_downcase(v.to_string()) } else { string_downcase(head(v).to_string()) });
            if ((vname == "nil") || (vname == "t") || (vname == "_")) {
                panic!("{}", concat("Data error: reserved variant name ", vname));
            } else {
                let fspecs = (if pairp(v) { tail(v) } else { None });
                let _fchk = xa_mac_validate_fields(fspecs, "Data error", concat(tname, concat("/", vname)), None);
                let fnames = xa_mac_struct_fnames(fspecs, None);
                let ftypes = xa_mac_struct_ftypes_in(fspecs, stbl, tpset, None);
                let rawftypes = xa_mac_struct_rawftypes(fspecs, None);
                let entry = vec![vname, (base + idx), fnames, ftypes];
                xa_mac_data_build_vmeta_in(tname, tail(vars), base, (idx + 1), cons(entry, acc), cons(cons(vname, rawftypes), racc), stbl, tpset)
            }
        }
    }
}

/// Registers every ADT variant in the macro table under `"__data_var:<vname>"`, rejecting duplicate variant names.
pub fn xa_mac_data_put_vars(vmeta: Val, tname: Val, base: Val, allv: Val, stbl: Val) -> Val {
    if vmeta.is_none() {
        stbl
    } else {
        let ent = head(vmeta);
        let vname = head(ent);
        let vkey = concat("__data_var:", vname);
        if (!(xa_sb_has_p(vkey, stbl)).is_none()) {
            panic!("{}", concat("Data error: duplicate variant name ", vname));
        } else {
            let tagk = nth(1, ent);
            let fnames = nth(2, ent);
            let ftypes = nth(3, ent);
            let vrec = vec![tname, base, tagk, fnames, ftypes, allv];
            xa_mac_data_put_vars(tail(vmeta), tname, base, allv, xa_avl_put(vkey, vrec, stbl))
        }
    }
}

/// Rejects a user `struct`/`data` name that is empty, starts with `!`, or is a builtin type name, which annotations
/// would never resolve to (`i64` stays the builtin) yet generated constructors and guards would silently use.
pub fn xa_chk_user_type_name(nm: Val, pfx: Val) -> Val {
    if ((nm.len() == 0) || (al_at(nm, 0) == 33) || al_truthy(&(xa_builtin_type_name_p(nm)))) {
        panic!("{}", concat(pfx, concat(": cannot redefine builtin type ", nm)));
    } else {
        true
    }
}

/// Recognizes builtin names used in compiler-generated struct/ADT helpers that must switch to `__xa_b_*` if shadowed.
pub fn xa_mac_shad_bi_p(nm: Val) -> Val {
    xa_str_in(nm, "vec", "vecp", "vec-len", "vec-ref", "vec-set", "eq", "fx=", "numberp", ">=", "<", "error")
}

/// Marks a shadowed builtin name inside `stbl` so generated struct/ADT helpers emit its unshadowable `__xa_b_` alias.
pub fn xa_mac_mark_shad_bi(nm: Val, stbl: Val) -> Val {
    if ((!nm.is_none()) && al_truthy(&(xa_mac_shad_bi_p(nm)))) {
        xa_avl_put(concat("__shad_bi:", nm), true, stbl)
    } else {
        stbl
    }
}

/// Records accessor and updater names that can shadow builtins in generated helpers.
pub fn xa_mac_mark_field_shad(owner: Val, fields: Val, isstruct: Val, stbl: Val) -> Val {
    if pairp(fields).is_none() {
        stbl
    } else {
        let field = xa_mac_field_name(head(fields));
        let name = (if symbolp(field) { string_downcase(field.to_string()) } else { None });
        let s1 = if name.is_none() {
            stbl
        } else {
            xa_mac_mark_shad_bi(concat(owner, concat("-", name)), stbl)
        };
        let s2 = if (al_truthy(&(isstruct)) && al_truthy(&(name))) {
            xa_mac_mark_shad_bi(concat(owner, concat("-with-", name)), s1)
        } else {
            s1
        };
        xa_mac_mark_field_shad(owner, tail(fields), isstruct, s2)
    }
}

/// Records variant constructor, predicate and accessor names that shadow generated helper builtins.
pub fn xa_mac_mark_data_shad(vars: Val, stbl: Val) -> Val {
    if pairp(vars).is_none() {
        stbl
    } else {
        let v = head(vars);
        let vs = (if symbolp(v) { string_downcase(v.to_string()) } else { (if (pairp(v) && symbolp(head(v))) { string_downcase(head(v).to_string()) } else { None }) });
        let s1 = xa_mac_mark_shad_bi(vs, stbl);
        let s2 = (if vs.is_none() { s1 } else { xa_mac_mark_shad_bi(concat(vs, "-p"), s1) });
        let s3 = if (al_truthy(&(vs)) && pairp(v)) {
            xa_mac_mark_field_shad(vs, tail(v), None, s2)
        } else {
            s2
        };
        xa_mac_mark_data_shad(tail(vars), s3)
    }
}

/// Returns the builtin symbol `nm`, or its unshadowable `__xa_b_<nm>` alias whenever user code shadows `nm`.
pub fn xa_mac_bi_sym(nm: Val, stbl: Val) -> Val {
    if (!(xa_sb_has_p(concat("__shad_bi:", nm), stbl)).is_none()) {
        string_to_symbol(concat("__xa_b_", nm))
    } else {
        string_to_symbol(nm)
    }
}

/// Pass 1 of type collection: registers struct/data headers, cross-module metas, and generic type params for
/// mutual recursion.
pub fn xa_mac_collect_hdrs(forms: Val, stbl: Val, alltp: Val) -> Val {
    if forms.is_none() {
        xa_avl_put("__all_tparams", alltp, stbl)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = head(f).to_string();
            if ((hn == "defstruct") || (hn == "struct")) {
                if pairp(tail(f)).is_none() {
                    panic!("{}", "Struct error: expected struct name");
                } else {
                    let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                    let nstr = nth(0, hinfo);
                    let _bchk = xa_chk_user_type_name(nstr, "Struct error");
                    let _dupchk = (if (!(xa_sb_has_p(concat("__data_type:", nstr), stbl)).is_none()) { panic!("{}", concat("Struct error: type ", concat(nstr, " conflicts with existing data type"))) } else { (if (!(xa_sb_has_p(concat("__typ_decl:", nstr), stbl)).is_none()) { panic!("{}", concat("Struct error: duplicate struct type ", nstr)) } else { true }) });
                    let ntparams = nth(1, hinfo);
                    let tparams = nth(2, hinfo);
                    let st1 = xa_avl_put(concat("__typ_decl:", nstr), vec![None, ntparams, tparams], stbl);
                    xa_mac_collect_hdrs(tail(forms), st1, xa_str_list_to_avl(tparams, alltp))
                }
            } else if (hn == "data") {
                if pairp(tail(f)).is_none() {
                    panic!("{}", "Data error: expected type name");
                } else {
                    let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                    let tname = nth(0, hinfo);
                    let _bchk = xa_chk_user_type_name(tname, "Data error");
                    let ntparams = nth(1, hinfo);
                    let tparams = nth(2, hinfo);
                    if (!(xa_sb_has_p(concat("__data_type:", tname), stbl)).is_none()) {
                        panic!("{}", concat("Data error: duplicate data type ", tname));
                    } else if (!(xa_sb_has_p(concat("__typ_decl:", tname), stbl)).is_none()) {
                        panic!("{}", concat("Data error: type ", concat(tname, " conflicts with existing struct type")));
                    } else {
                        let base = xa_data_alloc_base_tag(tname, stbl);
                        let st0 = xa_avl_put(concat("__data_base:", base.to_string()), tname, stbl);
                        let st1 = xa_avl_put(concat("__data_type:", tname), vec![tname, base, None, ntparams, tparams, None], st0);
                        let st2 = xa_avl_put(concat("__typ_decl:", tname), vec![true, ntparams, tparams], st1);
                        let st3 = xa_mac_mark_data_shad(tail(tail(f)), st2);
                        xa_mac_collect_hdrs(tail(forms), st3, xa_str_list_to_avl(tparams, alltp))
                    }
                }
            } else if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
                let fnm = (if pairp(tail(f)) { xa_def_hdr_name(nth(1, f)) } else { None });
                let st1 = (if fnm.is_none() { stbl } else { xa_mac_mark_shad_bi(string_downcase(fnm.to_string()), stbl) });
                xa_mac_collect_hdrs(tail(forms), st1, alltp)
            } else if (hn == "__xa_struct_meta") {
                let nstr = nth(1, f);
                let ntparams = (if (pairp(tail(tail(tail(tail(f))))) && numberp(nth(4, f))) { nth(4, f) } else { 0 });
                let tparams = (if pairp(tail(tail(tail(tail(tail(tail(f))))))) { nth(6, f) } else { None });
                let st1 = xa_avl_put(concat("__typ_decl:", nstr), vec![None, ntparams, tparams], stbl);
                xa_mac_collect_hdrs(tail(forms), st1, xa_str_list_to_avl(tparams, alltp))
            } else if (hn == "__xa_data_meta") {
                let tname = nth(1, f);
                let ntparams = (if (pairp(tail(tail(tail(tail(f))))) && numberp(nth(4, f))) { nth(4, f) } else { 0 });
                let tparams = (if pairp(tail(tail(tail(tail(tail(f)))))) { nth(5, f) } else { None });
                let st1 = xa_avl_put(concat("__typ_decl:", tname), vec![true, ntparams, tparams], stbl);
                xa_mac_collect_hdrs(tail(forms), st1, xa_str_list_to_avl(tparams, alltp))
            } else {
                xa_mac_collect_hdrs(tail(forms), stbl, alltp)
            }
        } else {
            xa_mac_collect_hdrs(tail(forms), stbl, alltp)
        }
    }
}

/// Pass 2 of type collection: validates struct fields and ADT variants against all headers and fills the macro table.
pub fn xa_mac_collect_bodies(forms: Val, stbl: Val) -> Val {
    if forms.is_none() {
        stbl
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = head(f).to_string();
            if ((hn == "defstruct") || (hn == "struct")) {
                let _pchk = if (al_truthy(&(xa_proper_list_p(f))) && pairp(tail(f))) {
                    true
                } else {
                    panic!("{}", "Struct error: malformed struct form")
                };
                let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                let nstr = nth(0, hinfo);
                let ntparams = nth(1, hinfo);
                let tparams = nth(2, hinfo);
                let tpset = xa_str_list_to_avl(tparams, None);
                let fields = xa_mac_struct_fields_in_with(f, stbl, tpset);
                let _fchk = xa_mac_validate_fields(fields, "Struct error", nstr, None);
                let ftypes = xa_mac_struct_ftypes_in(fields, stbl, tpset, None);
                let isf64raw = (if (ntparams == 0) { xa_typ_all_f64_fields_p(ftypes) } else { None });
                let isi64raw = if al_truthy(&(isf64raw)) {
                    None
                } else {
                    (if (ntparams == 0) { xa_typ_all_i64_fields_p(ftypes) } else { None })
                };
                let rk = (if al_truthy(&(isf64raw)) { sym("f64") } else { (if al_truthy(&(isi64raw)) { sym("i64") } else { None }) });
                let tag = string_to_symbol(concat("__struct_", nstr));
                let nf = xa_list_len(fields);
                let st1 = xa_mac_mark_field_shad(nstr, fields, true, stbl);
                let st2 = (if rk.is_none() { st1 } else { xa_avl_put(concat("__struct_raw:", nstr), rk, st1) });
                xa_mac_collect_bodies(tail(forms), xa_avl_put(nstr, cons(tag, nf), st2))
            } else if (hn == "data") {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                let tname = nth(0, hinfo);
                let ntparams = nth(1, hinfo);
                let tparams = nth(2, hinfo);
                let tpset = xa_str_list_to_avl(tparams, None);
                let drec = tail(xa_avl_get(concat("__data_type:", tname), stbl));
                let base = nth(1, drec);
                let vres = xa_mac_data_build_vmeta_in(tname, tail(tail(f)), base, 0, None, None, stbl, tpset);
                let vmeta = head(vres);
                let rawvars = tail(vres);
                let __th_1 = stbl;
                let __th_2 = xa_avl_put(
                    concat("__data_type:", tname),
                    vec![tname, base, vmeta, ntparams, tparams, rawvars],
                    __th_1
                );
                let __th_3 = xa_mac_data_put_vars(vmeta, tname, base, vmeta, __th_2);
                xa_mac_collect_bodies(tail(forms), __th_3)
            } else {
                xa_mac_collect_bodies(tail(forms), stbl)
            }
        } else {
            xa_mac_collect_bodies(tail(forms), stbl)
        }
    }
}

/// Two-pass entry point collecting all `defstruct`/`struct`/`data` declarations before macro expansion.
pub fn xa_mac_collect_structs(forms: Val, stbl: Val) -> Val {
    let st1 = xa_mac_collect_hdrs(forms, stbl, None);
    xa_mac_collect_bodies(forms, st1)
}

/// Extracts the ordered list of field name symbols from a struct or variant field-spec list.
pub fn xa_mac_struct_fnames(fields: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        xa_mac_struct_fnames(tail(fields), cons(xa_mac_field_name(head(fields)), acc))
    }
}

/// Converts struct/variant field specs into typed formal parameters for the generated constructor.
pub fn xa_mac_struct_mk_params(fields: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let sp = head(fields);
        let item = if (pairp(sp) && pairp(tail(sp))) {
            vec![head(sp), nth(1, sp)]
        } else {
            xa_mac_field_name(sp)
        };
        xa_mac_struct_mk_params(tail(fields), cons(item, acc))
    }
}

/// Rebuilds a raw-i64 struct around one replacement so updaters use the constructor's signed-range checks.
pub fn xa_mac_raw_i64_update_fields(i: Val, count: Val, updated: Val, acc: Val) -> Val {
    if (i > count) {
        reverse(acc)
    } else {
        xa_mac_raw_i64_update_fields((i + 1), count, updated, cons((if (i == updated) { sym("nv") } else { vec![sym("__xa_raw_i64_ref"), sym("v"), i] }), acc))
    }
}

/// Wraps a generated struct/ADT function name with generic type parameters when `tpsyms` is non-empty.
pub fn xa_mac_gen_hdr(sym0: Val, tpsyms: Val) -> Val {
    if tpsyms.is_none() {
        sym0
    } else {
        cons(sym0, tpsyms)
    }
}

/// Collects the `!e` effect-parameter symbols of a generated type header, in declaration order.
pub fn xa_mac_gen_eff_syms(tpsyms: Val, acc: Val) -> Val {
    if tpsyms.is_none() {
        reverse(acc)
    } else {
        xa_mac_gen_eff_syms(tail(tpsyms), (if stringp(xa_eff_token_name(head(tpsyms))) { cons(head(tpsyms), acc) } else { acc }))
    }
}

/// Capability annotation a generated struct/ADT helper carries: the type's own effect parameters, so an
/// effect-carrying field may be constructed, read, or updated without `!dyn`; `nil` when there are none.
pub fn xa_mac_gen_caps(tpsyms: Val) -> Val {
    let es = xa_mac_gen_eff_syms(tpsyms, None);
    if es.is_none() {
        None
    } else if tail(es).is_none() {
        head(es)
    } else {
        es
    }
}

/// Builds one generated struct/ADT helper `defun` with a return type, inserting the effect-parameter
/// capability annotation only when the type declares effect parameters. Used for the helpers that BIND an
/// effect-carrying field value (constructors and updaters), whose parameter would otherwise escape into the
/// built value without a declared effect variable.
pub fn xa_mac_gen_defun(sym0: Val, tpsyms: Val, params: Val, rett: Val, body: Val) -> Val {
    let caps = xa_mac_gen_caps(tpsyms);
    if caps.is_none() {
        vec![sym("defun"), xa_mac_gen_hdr(sym0, tpsyms), params, sym("->"), rett, body]
    } else {
        vec![sym("defun"), xa_mac_gen_hdr(sym0, tpsyms), params, sym("->"), rett, caps, body]
    }
}

/// Builds one generated struct/ADT READER `defun` (a field accessor) with a return type and no capability
/// annotation: reading a field is pure even when the type carries effect parameters, so
/// `(def get-name ((r (Router !io))) -> str (Router-name r))` stays a pure function. The `!e` parameters stay
/// in the header so the field type may still name them, which keeps CALLING the extracted callback checked.
pub fn xa_mac_gen_defun_pure(sym0: Val, tpsyms: Val, params: Val, rett: Val, body: Val) -> Val {
    vec![sym("defun"), xa_mac_gen_hdr(sym0, tpsyms), params, sym("->"), rett, body]
}

/// Generates typed `<struct>-<field>` accessor and `<struct>-with-<field>` updater `defun`s using raw or boxed ops.
pub fn xa_mac_struct_field_fns(nstr: Val, ptsym: Val, tpsyms: Val, fields: Val, idx: Val, accop: Val, setop: Val, tag: Val, nf: Val, acc: Val) -> Val {
    if fields.is_none() {
        acc
    } else {
        let sp = head(fields);
        let fstr = string_downcase(xa_mac_field_name(sp).to_string());
        let accsym = string_to_symbol(concat(nstr, concat("-", fstr)));
        let updsym = string_to_symbol(concat(nstr, concat("-with-", fstr)));
        let hastyp = (pairp(sp) && pairp(tail(sp)));
        let accfn = if al_truthy(&(hastyp)) {
            xa_mac_gen_defun_pure(accsym, tpsyms, vec![vec![sym("v"), ptsym]], nth(1, sp), vec![accop, sym("v"), idx])
        } else {
            vec![
                sym("defun"),
                xa_mac_gen_hdr(accsym, tpsyms),
                vec![vec![sym("v"), ptsym]],
                vec![accop, sym("v"), idx]
            ]
        };
        let upd_body = if al_eq(accop, sym("__xa_raw_i64_ref")) {
            cons(
                sym("__xa_raw_i64_struct"),
                cons(vec![sym("quote"), tag], xa_mac_raw_i64_update_fields(1, nf, idx, None))
            )
        } else {
            vec![setop, sym("v"), idx, sym("nv")]
        };
        let updfn = if al_truthy(&(hastyp)) {
            xa_mac_gen_defun(updsym, tpsyms, vec![vec![sym("v"), ptsym], vec![sym("nv"), nth(1, sp)]], ptsym, upd_body)
        } else {
            vec![
                sym("defun"),
                xa_mac_gen_hdr(updsym, tpsyms),
                vec![vec![sym("v"), ptsym], sym("nv")],
                sym("->"),
                ptsym,
                upd_body
            ]
        };
        xa_mac_struct_field_fns(nstr, ptsym, tpsyms, tail(fields), (idx + 1), accop, setop, tag, nf, cons(updfn, cons(accfn, acc)))
    }
}

/// Expands `defstruct`/`struct` into `__xa_struct_meta`, constructor (raw-f64/raw-i64 when eligible),
/// predicate, and accessors.
pub fn xa_mac_expand_defstruct(form: Val, stbl: Val, acc: Val) -> Val {
    let hdr = nth(1, form);
    let hinfo = xa_parse_type_hdr(hdr, "Struct error");
    let nstr = nth(0, hinfo);
    let ntparams = nth(1, hinfo);
    let tparams = nth(2, hinfo);
    let tpsyms = (if pairp(hdr) { tail(hdr) } else { None });
    let tpset = xa_str_list_to_avl(tparams, None);
    let fields = xa_mac_struct_fields_in_with(form, stbl, tpset);
    let tag = string_to_symbol(concat("__struct_", nstr));
    let nf = xa_list_len(fields);
    let fnames = xa_mac_struct_fnames(fields, None);
    let ftypes = xa_mac_struct_ftypes_in(fields, stbl, tpset, None);
    let rawftypes = xa_mac_struct_rawftypes(fields, None);
    let ptsym = hdr;
    let isf64raw = (if (ntparams == 0) { xa_typ_all_f64_fields_p(ftypes) } else { None });
    let isi64raw = if al_truthy(&(isf64raw)) {
        None
    } else {
        (if (ntparams == 0) { xa_typ_all_i64_fields_p(ftypes) } else { None })
    };
    let vrefop = xa_mac_bi_sym("vec-ref", stbl);
    let vsetop = xa_mac_bi_sym("vec-set", stbl);
    let accop = (if al_truthy(&(isf64raw)) { sym("__xa_raw_f64_ref") } else { (if al_truthy(&(isi64raw)) { sym("__xa_raw_i64_ref") } else { vrefop }) });
    let mkop = (if al_truthy(&(isf64raw)) { sym("__xa_raw_f64_struct") } else { (if al_truthy(&(isi64raw)) { sym("__xa_raw_i64_struct") } else { xa_mac_bi_sym("vec", stbl) }) });
    let metafn = vec![sym("__xa_struct_meta"), nstr, nf, ftypes, ntparams, rawftypes, tparams];
    let mp = xa_split_mod_prefix(nstr);
    let mksym = string_to_symbol(concat(head(mp), concat("make-", tail(mp))));
    let predsym = string_to_symbol(concat(nstr, "-p"));
    let mkparams = xa_mac_struct_mk_params(fields, None);
    let mkbody = cons(mkop, cons(vec![sym("quote"), tag], fnames));
    let mkfn = xa_mac_gen_defun(mksym, tpsyms, mkparams, ptsym, mkbody);
    let predbody = (if al_truthy(&(isf64raw)) { vec![sym("__xa_raw_f64_struct_p"), sym("v"), nf, vec![sym("quote"), tag]] } else { (if al_truthy(&(isi64raw)) { vec![sym("__xa_raw_i64_struct_p"), sym("v"), nf, vec![sym("quote"), tag]] } else { vec![
        sym("and"),
        vec![sym("__xa_plain_vec_p"), sym("v")],
        vec![
            sym("and"),
            vec![xa_mac_bi_sym("fx=", stbl), vec![xa_mac_bi_sym("vec-len", stbl), sym("v")], (nf + 1)],
            vec![xa_mac_bi_sym("eq", stbl), vec![vrefop, sym("v"), 0], vec![sym("quote"), tag]]
        ]
    ] }) });
    let predfn = vec![sym("defun"), predsym, vec![sym("v")], sym("->"), sym("bool"), predbody];
    xa_mac_struct_field_fns(nstr, ptsym, tpsyms, fields, 1, accop, vsetop, tag, nf, cons(predfn, cons(mkfn, cons(metafn, acc))))
}

/// Generates tag-and-length-checked `<variant>-<field>` accessor `defun`s for each field of an ADT variant.
pub fn xa_mac_data_field_fns(vname: Val, tsym: Val, tpsyms: Val, tagk: Val, nf: Val, fspecs: Val, idx: Val, tpset: Val, stbl: Val, acc: Val) -> Val {
    if fspecs.is_none() {
        acc
    } else {
        let sp = head(fspecs);
        let fstr = string_downcase(xa_mac_field_name(sp).to_string());
        let accsym = string_to_symbol(concat(vname, concat("-", fstr)));
        let ftyp = xa_mac_field_type_in(sp, None, tpset);
        let rawt = (if (pairp(sp) && pairp(tail(sp))) { nth(1, sp) } else { None });
        let istv = (
            (!tpset.is_none()) &&
            (symbolp(rawt) && (!(xa_sb_has_p(string_downcase(rawt.to_string()), tpset)).is_none()))
        );
        let hastyp = if pairp(sp) {
            if pairp(tail(sp)) {
                (if (!(ftyp == 0)) { true } else { (if al_truthy(&(istv)) { istv } else { pairp(rawt) }) })
            } else {
                None
            }
        } else {
            None
        };
        let vrefop = xa_mac_bi_sym("vec-ref", stbl);
        let chk = vec![
            sym("if"),
            vec![
                sym("and"),
                vec![xa_mac_bi_sym("vecp", stbl), sym("x")],
                vec![
                    sym("and"),
                    vec![xa_mac_bi_sym("fx=", stbl), vec![xa_mac_bi_sym("vec-len", stbl), sym("x")], (nf + 1)],
                    vec![xa_mac_bi_sym("eq", stbl), vec![vrefop, sym("x"), 0], tagk]
                ]
            ],
            vec![vrefop, sym("x"), idx],
            vec![sym("__xa_b_error"), concat("ADT accessor tag mismatch: ", concat(vname, concat("-", fstr)))]
        ];
        let accfn = if al_truthy(&(hastyp)) {
            xa_mac_gen_defun_pure(accsym, tpsyms, vec![vec![sym("x"), tsym]], rawt, chk)
        } else {
            vec![sym("defun"), xa_mac_gen_hdr(accsym, tpsyms), vec![vec![sym("x"), tsym]], chk]
        };
        xa_mac_data_field_fns(vname, tsym, tpsyms, tagk, nf, tail(fspecs), (idx + 1), tpset, stbl, cons(accfn, acc))
    }
}

/// Generates variant constructors, `<variant>-p` predicates, and field accessors for all variants of an ADT.
pub fn xa_mac_data_expand_vars(vars: Val, tsym: Val, tpsyms: Val, base: Val, idx: Val, tpset: Val, stbl: Val, acc: Val) -> Val {
    if vars.is_none() {
        acc
    } else {
        let v = head(vars);
        let vname = (if symbolp(v) { string_downcase(v.to_string()) } else { string_downcase(head(v).to_string()) });
        let fspecs = (if symbolp(v) { None } else { tail(v) });
        let tagk = (base + idx);
        let m = xa_list_len(fspecs);
        let fnames = xa_mac_struct_fnames(fspecs, None);
        let mkparams = xa_mac_struct_mk_params(fspecs, None);
        let vsym = string_to_symbol(vname);
        let vpredsym = string_to_symbol(concat(vname, "-p"));
        let mkbody = if (m == 0) {
            vec![sym("__xa_vec_lit"), tagk]
        } else {
            cons(xa_mac_bi_sym("vec", stbl), cons(tagk, fnames))
        };
        let mkfn = xa_mac_gen_defun(vsym, tpsyms, mkparams, tsym, mkbody);
        let vpredfn = vec![
            sym("defun"),
            vpredsym,
            vec![sym("x")],
            sym("->"),
            sym("bool"),
            vec![
                sym("if"),
                vec![xa_mac_bi_sym("vecp", stbl), sym("x")],
                vec![
                    sym("if"),
                    vec![xa_mac_bi_sym("fx=", stbl), vec![xa_mac_bi_sym("vec-len", stbl), sym("x")], (m + 1)],
                    vec![xa_mac_bi_sym("eq", stbl), vec![xa_mac_bi_sym("vec-ref", stbl), sym("x"), 0], tagk],
                    None
                ],
                None
            ]
        ];
        let acc1 = xa_mac_data_field_fns(vname, tsym, tpsyms, tagk, m, fspecs, 1, tpset, stbl, cons(vpredfn, cons(mkfn, acc)));
        xa_mac_data_expand_vars(tail(vars), tsym, tpsyms, base, (idx + 1), tpset, stbl, acc1)
    }
}

/// Expands a `data` ADT declaration into `__xa_data_meta`, tag-range predicate `<type>-p`, and all variant helpers.
pub fn xa_mac_expand_data(form: Val, stbl: Val, acc: Val) -> Val {
    let hdr = nth(1, form);
    let hinfo = xa_parse_type_hdr(hdr, "Data error");
    let tname = nth(0, hinfo);
    let dhit = xa_avl_get(concat("__data_type:", tname), stbl);
    let drec = tail(dhit);
    let base = nth(1, drec);
    let vmeta = nth(2, drec);
    let ntparams = nth(3, drec);
    let tparams = nth(4, drec);
    let tpsyms = (if pairp(hdr) { tail(hdr) } else { None });
    let rawvars = nth(5, drec);
    let tpset = xa_str_list_to_avl(tparams, None);
    let nvars = xa_list_len(vmeta);
    let tsym = hdr;
    let predsym = string_to_symbol(concat(tname, "-p"));
    let metafn = vec![sym("__xa_data_meta"), tname, base, vmeta, ntparams, tparams, rawvars];
    let geop = xa_mac_bi_sym(">=", stbl);
    let predfn = vec![
        sym("defun"),
        predsym,
        vec![sym("x")],
        sym("->"),
        sym("bool"),
        vec![
            sym("if"),
            vec![xa_mac_bi_sym("vecp", stbl), sym("x")],
            vec![
                sym("if"),
                vec![geop, vec![xa_mac_bi_sym("vec-len", stbl), sym("x")], 1],
                vec![
                    sym("let"),
                    vec![vec![sym("__dt"), vec![xa_mac_bi_sym("vec-ref", stbl), sym("x"), 0]]],
                    vec![
                        sym("if"),
                        vec![xa_mac_bi_sym("numberp", stbl), sym("__dt")],
                        vec![
                            sym("if"),
                            vec![geop, sym("__dt"), base],
                            vec![xa_mac_bi_sym("<", stbl), sym("__dt"), (base + nvars)],
                            None
                        ],
                        None
                    ]
                ],
                None
            ],
            None
        ]
    ];
    xa_mac_data_expand_vars(tail(tail(form)), tsym, tpsyms, base, 0, tpset, stbl, cons(predfn, cons(metafn, acc)))
}

/// Wraps multiple forms in `progn`, returning `nil` or the single form directly when no wrapper is needed.
pub fn xa_mac_mk_progn(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if tail(xs).is_none() {
        head(xs)
    } else {
        cons(sym("progn"), xs)
    }
}

/// Right-folds a reversed list of test expressions into nested binary `(and ...)` forms.
pub fn xa_mac_mk_and_loop(rxs: Val, acc: Val) -> Val {
    if rxs.is_none() {
        acc
    } else {
        xa_mac_mk_and_loop(tail(rxs), vec![sym("and"), head(rxs), acc])
    }
}

/// Conjoins pattern test expressions into nested `and` forms (`t` when empty).
pub fn xa_mac_mk_and(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if tail(xs).is_none() {
        head(xs)
    } else {
        let rxs = reverse(xs);
        xa_mac_mk_and_loop(tail(rxs), head(rxs))
    }
}

/// Checks whether any disjunct is constant `t` so `xa-mac-mk-or` can collapse the whole disjunction to `t`.
pub fn xa_mac_has_true_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_eq(head(xs), true) {
        true
    } else {
        xa_mac_has_true_p(tail(xs))
    }
}

/// Right-folds a reversed list of test expressions into nested binary `(or ...)` forms.
pub fn xa_mac_mk_or_loop(rxs: Val, acc: Val) -> Val {
    if rxs.is_none() {
        acc
    } else {
        xa_mac_mk_or_loop(tail(rxs), vec![sym("or"), head(rxs), acc])
    }
}

/// Disjoins pattern test expressions into nested `or` forms, collapsing to `t` if any branch is trivially true.
pub fn xa_mac_mk_or(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(&(xa_mac_has_true_p(xs))) {
        true
    } else if tail(xs).is_none() {
        head(xs)
    } else {
        let rxs = reverse(xs);
        xa_mac_mk_or_loop(tail(rxs), head(rxs))
    }
}

/// Right-folds reversed `(list ...)` pattern elements into nested `(cons ... nil)` patterns.
pub fn xa_mac_desugar_list_loop(rpats: Val, acc: Val) -> Val {
    if rpats.is_none() {
        acc
    } else {
        xa_mac_desugar_list_loop(tail(rpats), vec![sym("cons"), head(rpats), acc])
    }
}

/// Lowers a `(list p1 ... pn)` match pattern into nested `cons` patterns.
pub fn xa_mac_desugar_list(pats: Val) -> Val {
    xa_mac_desugar_list_loop(reverse(pats), None)
}

/// Tests whether a pattern atom is a binding variable (excluding wildcard `_` and literals `nil`, `t`); `else`
/// binds like any name, only a bare top-level `else` clause head is a catch-all (`xa-mac-norm-top-else`).
pub fn xa_mac_pat_is_var_p(pat: Val) -> Val {
    if symbolp(pat).is_none() {
        None
    } else {
        let nm = string_downcase(pat.to_string());
        ((!(nm == "_")) && ((!(nm == "nil")) && (!(nm == "t"))))
    }
}

/// Explicit-stack walk testing whether a pattern contains any binding variables outside quoted literals.
pub fn xa_mac_pat_has_vars_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if al_truthy(&(xa_mac_pat_is_var_p(p))) {
            true
        } else if pairp(p).is_none() {
            xa_mac_pat_has_vars_loop(rem)
        } else {
            let hd = head(p);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "quote") || (hd.to_string() == "__xa_vec_lit"))) {
                xa_mac_pat_has_vars_loop(rem)
            } else {
                xa_mac_pat_has_vars_loop(xa_rev_prepend(tail(p), rem))
            }
        }
    }
}

/// Predicate reporting whether a match pattern binds at least one variable.
pub fn xa_mac_pat_has_vars_p(pat: Val) -> Val {
    xa_mac_pat_has_vars_loop(vec![pat])
}

/// The user-form preflight reserves __xa_ binders before match expansion.
/// Generated tests and projections can therefore call __xa_b_ aliases directly.
/// Pairs each vector, struct, or ADT subpattern with its `__xa_b_vec-ref` projection expression.
pub fn xa_mac_pt_vec_items(args: Val, vs: Val, idx: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        xa_mac_pt_vec_items(tail(args), vs, (idx + 1), cons(cons(head(args), vec![sym("__xa_b_vec-ref"), vs, idx]), acc))
    }
}

/// Pairs every alternative of an `or`-pattern with the same scrutinee symbol for test compilation.
pub fn xa_mac_pt_or_items(args: Val, vs: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        xa_mac_pt_or_items(tail(args), vs, cons(cons(head(args), vs), acc))
    }
}

/// Emits the tightest equality test (`__xa_b_null`, `__xa_b_eq` for symbols/fixnums, else `__xa_b_equal`)
/// for a quote pattern.
pub fn xa_mac_pt_quote(pat: Val, qv: Val, vexpr: Val) -> Val {
    if qv.is_none() {
        vec![sym("__xa_b_null"), vexpr]
    } else if (symbolp(qv) || (numberp(qv) && al_truthy(&(xa_fixnum_fits(qv))))) {
        vec![sym("__xa_b_eq"), vexpr, pat]
    } else {
        vec![sym("__xa_b_equal"), vexpr, pat]
    }
}

/// Explicit-stack continuation compiler lowering a `match` pattern to a boolean predicate over a scrutinee.
pub fn xa_mac_pt_eval(pat: Val, vexpr: Val, allow_adt: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if pat.is_none() {
        xa_mac_pt_cont(vec![sym("__xa_b_null"), vexpr], allow_adt, kstk, stbl, gid)
    } else if al_eq(pat, true) {
        xa_mac_pt_cont(vec![sym("__xa_b_eq"), vexpr, vec![sym("quote"), true]], allow_adt, kstk, stbl, gid)
    } else if numberp(pat) {
        if al_truthy(&(xa_fixnum_fits(pat))) {
            xa_mac_pt_cont(vec![sym("__xa_b_eq"), vexpr, pat], allow_adt, kstk, stbl, gid)
        } else {
            xa_mac_pt_cont(vec![sym("__xa_b_equal"), vexpr, pat], allow_adt, kstk, stbl, gid)
        }
    } else if stringp(pat) {
        xa_mac_pt_cont(vec![sym("__xa_b_equal"), vexpr, pat], allow_adt, kstk, stbl, gid)
    } else if symbolp(pat) {
        let nm = string_downcase(pat.to_string());
        if (nm == "nil") {
            xa_mac_pt_cont(vec![sym("__xa_b_null"), vexpr], allow_adt, kstk, stbl, gid)
        } else if (nm == "t") {
            xa_mac_pt_cont(vec![sym("__xa_b_eq"), vexpr, vec![sym("quote"), true]], allow_adt, kstk, stbl, gid)
        } else {
            let vhit = (if al_truthy(&(allow_adt)) { xa_avl_get(concat("__data_var:", nm), stbl) } else { None });
            if vhit.is_none() {
                xa_mac_pt_cont(true, allow_adt, kstk, stbl, gid)
            } else {
                let vrec = tail(vhit);
                let nf = xa_list_len(nth(3, vrec));
                if (!(nf == 0)) {
                    panic!("{}", concat("Match error: variant ", concat(nm, concat(" expects ", concat(nf.to_string(), " fields, got 0")))));
                } else {
                    let tagk = nth(2, vrec);
                    if symbolp(vexpr) {
                        xa_mac_pt_cont(vec![
                            sym("and"),
                            vec![sym("__xa_b_vecp"), vexpr],
                            vec![
                                sym("and"),
                                vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), vexpr], 1],
                                vec![sym("__xa_b_eq"), vec![sym("__xa_b_vec-ref"), vexpr, 0], tagk]
                            ]
                        ], allow_adt, kstk, stbl, gid)
                    } else {
                        let gp = xa_mac_gensym(gid);
                        let vs = head(gp);
                        let gid1 = tail(gp);
                        let hdr = vec![
                            sym("and"),
                            vec![sym("__xa_b_vecp"), vs],
                            vec![
                                sym("and"),
                                vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), vs], 1],
                                vec![sym("__xa_b_eq"), vec![sym("__xa_b_vec-ref"), vs, 0], tagk]
                            ]
                        ];
                        xa_mac_pt_cont(hdr, allow_adt, cons(vec![2, vs, vexpr], kstk), stbl, gid1)
                    }
                }
            }
        }
    } else if pairp(pat).is_none() {
        xa_mac_pt_cont(vec![sym("__xa_b_equal"), vexpr, pat], allow_adt, kstk, stbl, gid)
    } else {
        let hd = head(pat);
        let args = tail(pat);
        if symbolp(hd).is_none() {
            panic!("{}", "match: invalid pattern");
        } else {
            let hn = string_downcase(hd.to_string());
            if (hn == "quote") {
                xa_mac_pt_cont(xa_mac_pt_quote(pat, head(args), vexpr), allow_adt, kstk, stbl, gid)
            } else if (hn == "__xa_vec_lit") {
                xa_mac_pt_cont(vec![sym("__xa_b_equal"), vexpr, pat], allow_adt, kstk, stbl, gid)
            } else if (hn == "list") {
                xa_mac_pt_eval(xa_mac_desugar_list(args), vexpr, allow_adt, kstk, stbl, gid)
            } else {
                xa_mac_pt_compound(hn, args, vexpr, allow_adt, kstk, stbl, gid)
            }
        }
    }
}

/// Hoists a non-symbol scrutinee into a fresh gensym before compiling compound pattern tests so it evaluates once.
pub fn xa_mac_pt_compound(hn: Val, args: Val, vexpr: Val, allow_adt: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if symbolp(vexpr) {
        xa_mac_pt_compound_sym(hn, args, vexpr, allow_adt, kstk, stbl, gid)
    } else {
        let gp = xa_mac_gensym(gid);
        let vs = head(gp);
        let gid1 = tail(gp);
        xa_mac_pt_compound_sym(hn, args, vs, allow_adt, cons(vec![2, vs, vexpr], kstk), stbl, gid1)
    }
}

/// Compiles structural predicates for `cons`, `vec`, `or`, struct, and ADT variant patterns with arity checking.
pub fn xa_mac_pt_compound_sym(hn: Val, args: Val, vs: Val, allow_adt: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if (hn == "cons") {
        if (!(xa_list_len(args) == 2)) {
            panic!("{}", "match: cons pattern expects 2 args");
        } else {
            let p1 = head(args);
            let p2 = nth(1, args);
            let fr = vec![0, vec![vec![sym("__xa_b_pairp"), vs]], vec![cons(p2, vec![sym("__xa_b_cdr"), vs])]];
            xa_mac_pt_eval(p1, vec![sym("__xa_b_car"), vs], allow_adt, cons(fr, kstk), stbl, gid)
        }
    } else if (hn == "vec") {
        let k = xa_list_len(args);
        let hdr = vec![
            sym("and"),
            vec![sym("__xa_b_vecp"), vs],
            vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), vs], k]
        ];
        if args.is_none() {
            xa_mac_pt_cont(hdr, allow_adt, kstk, stbl, gid)
        } else {
            let items = xa_mac_pt_vec_items(args, vs, 0, None);
            let fr = vec![0, vec![hdr], tail(items)];
            xa_mac_pt_eval(head(head(items)), tail(head(items)), allow_adt, cons(fr, kstk), stbl, gid)
        }
    } else if (hn == "or") {
        if args.is_none() {
            xa_mac_pt_cont(None, allow_adt, kstk, stbl, gid)
        } else {
            let items = xa_mac_pt_or_items(args, vs, None);
            let fr = vec![1, None, tail(items)];
            xa_mac_pt_eval(head(head(items)), tail(head(items)), allow_adt, cons(fr, kstk), stbl, gid)
        }
    } else {
        let shit = xa_avl_get(string_downcase(hn), stbl);
        if shit.is_none() {
            let vhit = xa_avl_get(concat("__data_var:", string_downcase(hn)), stbl);
            if vhit.is_none() {
                panic!("{}", concat("match: unknown pattern head: ", hn));
            } else {
                let vrec = tail(vhit);
                let tagk = nth(2, vrec);
                let nf = xa_list_len(nth(3, vrec));
                if (!(xa_list_len(args) == nf)) {
                    panic!("{}", concat("Match error: variant ", concat(string_downcase(hn), concat(" expects ", concat(nf.to_string(), concat(" fields, got ", xa_list_len(args).to_string()))))));
                } else {
                    let hdr = vec![
                        sym("and"),
                        vec![sym("__xa_plain_vec_p"), vs],
                        vec![
                            sym("and"),
                            vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), vs], (nf + 1)],
                            vec![sym("__xa_b_eq"), vec![sym("__xa_b_vec-ref"), vs, 0], tagk]
                        ]
                    ];
                    if args.is_none() {
                        xa_mac_pt_cont(hdr, allow_adt, kstk, stbl, gid)
                    } else {
                        let items = xa_mac_pt_vec_items(args, vs, 1, None);
                        let fr = vec![0, vec![hdr], tail(items)];
                        xa_mac_pt_eval(head(head(items)), tail(head(items)), allow_adt, cons(fr, kstk), stbl, gid)
                    }
                }
            }
        } else {
            let tag = head(tail(shit));
            let nf = tail(tail(shit));
            let rhit = xa_avl_get(concat("__struct_raw:", string_downcase(hn)), stbl);
            let rk = (if rhit.is_none() { None } else { tail(rhit) });
            if (!(xa_list_len(args) == nf)) {
                panic!("{}", concat("match: wrong arity for struct ", hn));
            } else {
                let hdr = (if al_eq(rk, sym("f64")) { vec![sym("__xa_raw_f64_struct_p"), vs, nf, vec![sym("quote"), tag]] } else { (if al_eq(rk, sym("i64")) { vec![sym("__xa_raw_i64_struct_p"), vs, nf, vec![sym("quote"), tag]] } else { vec![
                    sym("and"),
                    vec![sym("__xa_plain_vec_p"), vs],
                    vec![
                        sym("and"),
                        vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), vs], (nf + 1)],
                        vec![sym("__xa_b_eq"), vec![sym("__xa_b_vec-ref"), vs, 0], vec![sym("quote"), tag]]
                    ]
                ] }) });
                if args.is_none() {
                    xa_mac_pt_cont(hdr, allow_adt, kstk, stbl, gid)
                } else {
                    let items = xa_mac_pt_vec_items(args, vs, 1, None);
                    let fr = vec![0, vec![hdr], tail(items)];
                    xa_mac_pt_eval(head(head(items)), tail(head(items)), allow_adt, cons(fr, kstk), stbl, gid)
                }
            }
        }
    }
}

/// Continuation handler for `xa-mac-pt-eval` combining tests with `and`, `or`, or hoisted scrutinee `let` bindings.
pub fn xa_mac_pt_cont(val: Val, allow_adt: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if kstk.is_none() {
        cons(val, gid)
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let done = nth(1, fr);
            let todo = nth(2, fr);
            let ndone = (if al_eq(val, true) { done } else { cons(val, done) });
            if todo.is_none() {
                xa_mac_pt_cont(xa_mac_mk_and(reverse(ndone)), allow_adt, rem, stbl, gid)
            } else {
                let nxt = head(todo);
                xa_mac_pt_eval(head(nxt), tail(nxt), allow_adt, cons(vec![0, ndone, tail(todo)], rem), stbl, gid)
            }
        } else if (kind == 1) {
            let done = nth(1, fr);
            let todo = nth(2, fr);
            let ndone = cons(val, done);
            if todo.is_none() {
                xa_mac_pt_cont(xa_mac_mk_or(reverse(ndone)), allow_adt, rem, stbl, gid)
            } else {
                let nxt = head(todo);
                xa_mac_pt_eval(head(nxt), tail(nxt), allow_adt, cons(vec![1, ndone, tail(todo)], rem), stbl, gid)
            }
        } else {
            let vs = nth(1, fr);
            let vexpr = nth(2, fr);
            let wrapped = (if al_eq(val, true) { true } else { vec![sym("let"), vec![vec![vs, vexpr]], val] });
            xa_mac_pt_cont(wrapped, allow_adt, rem, stbl, gid)
        }
    }
}

/// Pushes variable-bearing vector/struct/variant subpatterns onto the binding worklist with `__xa_b_vec-ref`
/// projections.
pub fn xa_mac_pb_push_vec(pats: Val, vs: Val, idx: Val, stk: Val) -> Val {
    if pats.is_none() {
        stk
    } else {
        let p = head(pats);
        let nstk = if al_truthy(&(xa_mac_pat_has_vars_p(p))) {
            cons(cons(p, vec![sym("__xa_b_vec-ref"), vs, idx]), stk)
        } else {
            stk
        };
        xa_mac_pb_push_vec(tail(pats), vs, (idx - 1), nstk)
    }
}

/// Explicit-stack extractor producing `let*` variable bindings from a matched pattern without re-testing structure.
pub fn xa_mac_pb_loop(stk: Val, allow_adt: Val, bnds: Val, stbl: Val, gid: Val) -> Val {
    if stk.is_none() {
        cons(reverse(bnds), gid)
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let p = head(top);
        let ve = tail(top);
        if al_truthy(&(if al_truthy(&(xa_mac_pat_is_var_p(p))) {
            (
                allow_adt.is_none() ||
                (xa_sb_has_p(concat("__data_var:", string_downcase(p.to_string())), stbl)).is_none()
            )
        } else {
            None
        })) {
            xa_mac_pb_loop(rem, allow_adt, cons(vec![p, ve], bnds), stbl, gid)
        } else if pairp(p).is_none() {
            xa_mac_pb_loop(rem, allow_adt, bnds, stbl, gid)
        } else {
            let hd = head(p);
            let args = tail(p);
            if symbolp(hd).is_none() {
                xa_mac_pb_loop(rem, allow_adt, bnds, stbl, gid)
            } else {
                let hn = string_downcase(hd.to_string());
                if ((hn == "quote") || (hn == "__xa_vec_lit") || (hn == "or")) {
                    xa_mac_pb_loop(rem, allow_adt, bnds, stbl, gid)
                } else if (hn == "list") {
                    xa_mac_pb_loop(cons(cons(xa_mac_desugar_list(args), ve), rem), allow_adt, bnds, stbl, gid)
                } else if xa_mac_pat_has_vars_p(p).is_none() {
                    xa_mac_pb_loop(rem, allow_adt, bnds, stbl, gid)
                } else {
                    xa_mac_pb_compound(hn, args, ve, rem, allow_adt, bnds, stbl, gid)
                }
            }
        }
    }
}

/// Binds a non-symbol projection expression to a gensym before destructuring its subpatterns.
pub fn xa_mac_pb_compound(hn: Val, args: Val, ve: Val, rem: Val, allow_adt: Val, bnds: Val, stbl: Val, gid: Val) -> Val {
    if symbolp(ve) {
        xa_mac_pb_compound_sym(hn, args, ve, rem, allow_adt, bnds, stbl, gid)
    } else {
        let gp = xa_mac_gensym(gid);
        let vs = head(gp);
        let gid1 = tail(gp);
        xa_mac_pb_compound_sym(hn, args, vs, rem, allow_adt, cons(vec![vs, ve], bnds), stbl, gid1)
    }
}

/// Dispatches subpattern binding extraction for `cons`, `vec`, struct, and ADT variant patterns.
pub fn xa_mac_pb_compound_sym(hn: Val, args: Val, vs: Val, rem: Val, allow_adt: Val, bnds: Val, stbl: Val, gid: Val) -> Val {
    if (hn == "cons") {
        let p1 = head(args);
        let p2 = nth(1, args);
        let s1 = if al_truthy(&(xa_mac_pat_has_vars_p(p2))) {
            cons(cons(p2, vec![sym("__xa_b_cdr"), vs]), rem)
        } else {
            rem
        };
        let s2 = if al_truthy(&(xa_mac_pat_has_vars_p(p1))) {
            cons(cons(p1, vec![sym("__xa_b_car"), vs]), s1)
        } else {
            s1
        };
        xa_mac_pb_loop(s2, allow_adt, bnds, stbl, gid)
    } else if (hn == "vec") {
        let k = xa_list_len(args);
        let s1 = xa_mac_pb_push_vec(reverse(args), vs, (k - 1), rem);
        xa_mac_pb_loop(s1, allow_adt, bnds, stbl, gid)
    } else {
        let shit = xa_avl_get(string_downcase(hn), stbl);
        if shit.is_none() {
            let vhit = xa_avl_get(concat("__data_var:", string_downcase(hn)), stbl);
            if vhit.is_none() {
                xa_mac_pb_loop(rem, allow_adt, bnds, stbl, gid)
            } else {
                let nf = xa_list_len(nth(3, tail(vhit)));
                let s1 = xa_mac_pb_push_vec(reverse(args), vs, nf, rem);
                xa_mac_pb_loop(s1, allow_adt, bnds, stbl, gid)
            }
        } else {
            let nf = tail(tail(shit));
            let s1 = xa_mac_pb_push_vec(reverse(args), vs, nf, rem);
            xa_mac_pb_loop(s1, allow_adt, bnds, stbl, gid)
        }
    }
}

/// Wraps a match arm body in a `let*` for all bindings of an `or`-free pattern (no-op when no variables are bound).
pub fn xa_mac_bind_simple(pat: Val, vsym: Val, allow_adt: Val, body: Val, stbl: Val, gid: Val) -> Val {
    if xa_mac_pat_has_vars_p(pat).is_none() {
        cons(body, gid)
    } else {
        let res = xa_mac_pb_loop(vec![cons(pat, vsym)], allow_adt, None, stbl, gid);
        let bnds = head(res);
        let gid1 = tail(res);
        if bnds.is_none() {
            cons(body, gid1)
        } else {
            cons(vec![sym("let*"), bnds, body], gid1)
        }
    }
}

/// Rewrites a bare top-level `else` clause head to the non-binding wildcard `_` (in every `match` and
/// `recv-match`); an `else` nested inside a pattern stays an ordinary binding variable.
pub fn xa_mac_norm_top_else(pat: Val) -> Val {
    if (symbolp(pat) && (!pat.is_none()) && (string_downcase(pat.to_string()) == "else")) {
        sym("_")
    } else {
        pat
    }
}

/// Splits a `match` clause `(pat [:when guard] body...)` into `(pat has-guard guard body)` and validates its shape.
pub fn xa_mac_split_match_clause(cl: Val) -> Val {
    if (pairp(cl).is_none() || xa_mac_proper_list_p(cl).is_none()) {
        panic!("{}", "Match error: invalid match clause");
    } else {
        let pat = xa_mac_norm_top_else(head(cl));
        let crest = tail(cl);
        if (pairp(crest) && symbolp(head(crest)) && (string_downcase(head(crest).to_string()) == ":when")) {
            if pairp(tail(crest)).is_none() {
                panic!("{}", "Match error: :when expects guard expression");
            } else if pairp(tail(tail(crest))).is_none() {
                panic!("{}", "Match error: missing body after :when guard");
            } else {
                vec![pat, true, nth(1, crest), tail(tail(crest))]
            }
        } else {
            vec![pat, None, true, crest]
        }
    }
}

/// Checks whether every key in a list is present in an AVL set for `or`-pattern binder equality verification.
pub fn xa_mac_avl_subset_p(ks: Val, b: Val) -> Val {
    if ks.is_none() {
        true
    } else if (xa_sb_has_p(head(ks), b)).is_none() {
        None
    } else {
        xa_mac_avl_subset_p(tail(ks), b)
    }
}

/// Tests whether two AVL variable sets contain identical keys.
pub fn xa_mac_avl_set_eq_p(a: Val, b: Val) -> Val {
    let la = (if a.is_none() { 0 } else { a.len() });
    let lb = (if b.is_none() { 0 } else { b.len() });
    if (!(la == lb)) {
        None
    } else if (la == 0) {
        true
    } else {
        xa_mac_avl_subset_p(map_keys(a), b)
    }
}

/// Distinguishes a pattern binding variable from a nullary ADT variant constructor name.
pub fn xa_mac_pat_var_sym_p(p: Val, allow_adt: Val, stbl: Val) -> Val {
    if al_truthy(&(xa_mac_pat_is_var_p(p))) {
        if al_truthy(&(allow_adt)) {
            (xa_sb_has_p(concat("__data_var:", string_downcase(p.to_string())), stbl)).is_none()
        } else {
            true
        }
    } else {
        None
    }
}

/// Collects the AVL set of variables bound by a pattern (sampling the first alternative of each `or`-pattern).
pub fn xa_mac_pat_flat_vars_loop(stk: Val, allow_adt: Val, stbl: Val, vset: Val) -> Val {
    if stk.is_none() {
        vset
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if al_truthy(&(xa_mac_pat_var_sym_p(p, allow_adt, stbl))) {
            xa_mac_pat_flat_vars_loop(rem, allow_adt, stbl, xa_avl_put(string_downcase(p.to_string()), p.to_string(), vset))
        } else if pairp(p).is_none() {
            xa_mac_pat_flat_vars_loop(rem, allow_adt, stbl, vset)
        } else {
            let hd = head(p);
            if symbolp(hd).is_none() {
                xa_mac_pat_flat_vars_loop(rem, allow_adt, stbl, vset)
            } else {
                let hn = string_downcase(hd.to_string());
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_mac_pat_flat_vars_loop(rem, allow_adt, stbl, vset)
                } else if (hn == "or") {
                    if pairp(tail(p)) {
                        xa_mac_pat_flat_vars_loop(cons(head(tail(p)), rem), allow_adt, stbl, vset)
                    } else {
                        xa_mac_pat_flat_vars_loop(rem, allow_adt, stbl, vset)
                    }
                } else {
                    xa_mac_pat_flat_vars_loop(xa_rev_prepend(tail(p), rem), allow_adt, stbl, vset)
                }
            }
        }
    }
}

/// Prepends all values for the given key list from a map/tree onto the accumulator for `xa-mac-avl-vals-stk`.
pub fn xa_mac_avl_vals_collect(ks: Val, tr: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_mac_avl_vals_collect(tail(ks), tr, cons(tr.get(head(ks)), acc))
    }
}

/// Explicit-stack traversal returning all values stored in an AVL tree.
pub fn xa_mac_avl_vals_stk(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let tr = head(stk);
        let rem = tail(stk);
        if tr.is_none() {
            xa_mac_avl_vals_stk(rem, acc)
        } else {
            xa_mac_avl_vals_stk(rem, xa_mac_avl_vals_collect(map_keys(tr), tr, acc))
        }
    }
}

/// Explicit-stack scan collecting the alternative lists of every `or`-subpattern for binder consistency checks.
pub fn xa_mac_collect_ors_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if (pairp(p).is_none() || symbolp(head(p)).is_none()) {
            xa_mac_collect_ors_loop(rem, acc)
        } else {
            let hn = string_downcase(head(p).to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_mac_collect_ors_loop(rem, acc)
            } else {
                let nacc = (if (hn == "or") { cons(tail(p), acc) } else { acc });
                xa_mac_collect_ors_loop(xa_rev_prepend(tail(p), rem), nacc)
            }
        }
    }
}

/// Verifies every remaining alternative of an `or`-pattern binds the exact same variable set as the first.
pub fn xa_mac_check_or_alts_loop(alts: Val, ref_: Val, allow_adt: Val, stbl: Val) -> Val {
    if alts.is_none() {
        true
    } else {
        let vi = xa_mac_pat_flat_vars_loop(vec![head(alts)], allow_adt, stbl, None);
        if al_truthy(&(xa_mac_avl_set_eq_p(ref_, vi))) {
            xa_mac_check_or_alts_loop(tail(alts), ref_, allow_adt, stbl)
        } else {
            panic!("{}", "Match error: or-pattern alternatives must bind identical variables");
        }
    }
}

/// Validates one `or`-pattern is a non-empty proper list whose alternatives all bind identical variables.
pub fn xa_mac_check_one_or(args: Val, allow_adt: Val, stbl: Val) -> Val {
    if (xa_mac_proper_list_p(args).is_none() || args.is_none()) {
        panic!("{}", "Match error: invalid or-pattern");
    } else {
        let ref_ = xa_mac_pat_flat_vars_loop(vec![head(args)], allow_adt, stbl, None);
        xa_mac_check_or_alts_loop(tail(args), ref_, allow_adt, stbl)
    }
}

/// Iteratively validates all `or`-subpatterns collected from a match arm.
pub fn xa_mac_check_or_list_loop(ors: Val, allow_adt: Val, stbl: Val) -> Val {
    if ors.is_none() {
        true
    } else {
        let _ok = xa_mac_check_one_or(head(ors), allow_adt, stbl);
        xa_mac_check_or_list_loop(tail(ors), allow_adt, stbl)
    }
}

/// Enforces the invariant that all alternatives of every `or`-pattern in a clause bind the same variables.
pub fn xa_mac_check_or_vars_pat(pat: Val, allow_adt: Val, stbl: Val) -> Val {
    xa_mac_check_or_list_loop(xa_mac_collect_ors_loop(vec![pat], None), allow_adt, stbl)
}

/// Explicit-stack scan detecting whether any `or`-subpattern binds variables.
pub fn xa_mac_pat_has_or_vars_loop(stk: Val, allow_adt: Val, stbl: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if (pairp(p).is_none() || symbolp(head(p)).is_none()) {
            xa_mac_pat_has_or_vars_loop(rem, allow_adt, stbl)
        } else {
            let hn = string_downcase(head(p).to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_mac_pat_has_or_vars_loop(rem, allow_adt, stbl)
            } else if (hn == "or") {
                if (!(xa_mac_pat_flat_vars_loop(vec![p], allow_adt, stbl, None)).is_none()) {
                    true
                } else {
                    xa_mac_pat_has_or_vars_loop(rem, allow_adt, stbl)
                }
            } else {
                xa_mac_pat_has_or_vars_loop(xa_rev_prepend(tail(p), rem), allow_adt, stbl)
            }
        }
    }
}

/// Predicate deciding whether a pattern needs `or`-pattern binding distribution.
pub fn xa_mac_pat_has_or_vars_p(pat: Val, allow_adt: Val, stbl: Val) -> Val {
    xa_mac_pat_has_or_vars_loop(vec![pat], allow_adt, stbl)
}

/// Substitutes each alternative of a located `or`-subpattern back into its surrounding zipper context.
pub fn xa_mac_pat_plug_or_alts(alts: Val, ctx: Val, acc: Val) -> Val {
    if alts.is_none() {
        reverse(acc)
    } else {
        xa_mac_pat_plug_or_alts(tail(alts), ctx, cons(xa_mac_pat_plug_ctx(head(alts), ctx), acc))
    }
}

/// Rebuilds a pattern by zipping a replacement subpattern back through its enclosing list frames.
pub fn xa_mac_pat_plug_ctx(val: Val, ctx: Val) -> Val {
    if ctx.is_none() {
        val
    } else {
        let fr = head(ctx);
        let done = nth(0, fr);
        let todo = nth(1, fr);
        xa_mac_pat_plug_ctx(xa_rev_prepend(done, cons(val, todo)), tail(ctx))
    }
}

/// Explicit-zipper search finding the leftmost `or`-subpattern and returning its one-step distributed expansion.
pub fn xa_mac_pat_find_or(cur: Val, ctx: Val, stk: Val) -> Val {
    if pairp(cur) {
        let hd = head(cur);
        if (symbolp(hd) &&
            ((string_downcase(hd.to_string()) == "quote") || (hd.to_string() == "__xa_vec_lit"))) {
            xa_mac_pat_find_or_cont(cur, ctx, stk)
        } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "or")) {
            xa_mac_pat_plug_or_alts(tail(cur), ctx, None)
        } else {
            xa_mac_pat_find_or(head(cur), cons(vec![None, tail(cur)], ctx), stk)
        }
    } else {
        xa_mac_pat_find_or_cont(cur, ctx, stk)
    }
}

/// Continuation step of `xa-mac-pat-find-or` moving across sibling pattern elements and ascending zipper frames.
pub fn xa_mac_pat_find_or_cont(val: Val, ctx: Val, stk: Val) -> Val {
    if ctx.is_none() {
        None
    } else {
        let fr = head(ctx);
        let ndone = cons(val, nth(0, fr));
        let todo = nth(1, fr);
        if pairp(todo) {
            xa_mac_pat_find_or(head(todo), cons(vec![ndone, tail(todo)], tail(ctx)), stk)
        } else {
            xa_mac_pat_find_or_cont(reverse(ndone), tail(ctx), stk)
        }
    }
}

/// Distributes nested `or`-patterns into a flat disjunct list, rejecting expansions exceeding 128 branches.
pub fn xa_mac_pat_dist_ors(todo: Val, done: Val, cnt: Val) -> Val {
    if todo.is_none() {
        reverse(done)
    } else {
        let p = head(todo);
        let expanded = xa_mac_pat_find_or(p, None, None);
        if expanded.is_none() {
            xa_mac_pat_dist_ors(tail(todo), cons(p, done), cnt)
        } else {
            let nc = (cnt + xa_list_len(expanded));
            if (nc > 128) {
                panic!("{}", "Match error: or-pattern expansion exceeds 128 branches");
            } else {
                xa_mac_pat_dist_ors(xa_append_fast(expanded, tail(todo)), done, nc)
            }
        }
    }
}

/// Converts a list of variable-name strings into symbols for multi-value `or`-pattern bindings.
pub fn xa_mac_strs_to_syms(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_mac_strs_to_syms(tail(xs), cons(string_to_symbol(head(xs)), acc))
    }
}

/// Constructs a list of `n` `nil` values used as failure defaults in `mv-let` `or`-pattern matching.
pub fn xa_mac_mk_nils(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_mac_mk_nils((n - 1), cons(None, acc))
    }
}

/// Builds `let` bindings unpacking matched `or`-pattern variables from a boxed vector when > 7 variables are bound.
pub fn xa_mac_vec_pack_bnds(vsyms: Val, pkgsym: Val, idx: Val, acc: Val) -> Val {
    if vsyms.is_none() {
        reverse(acc)
    } else {
        xa_mac_vec_pack_bnds(tail(vsyms), pkgsym, (idx + 1), cons(vec![head(vsyms), vec![sym("__xa_b_vec-ref"), pkgsym, idx]], acc))
    }
}

/// Generates an `if` cascade testing each `or` disjunct and returning bound variables on the first match.
pub fn xa_mac_or_vals_loop(rdisjs: Val, vsym: Val, allow_adt: Val, succ_vals: Val, stbl: Val, gid: Val, acc: Val) -> Val {
    if rdisjs.is_none() {
        cons(acc, gid)
    } else {
        let dj = head(rdisjs);
        let tr = xa_mac_pt_eval(dj, vsym, allow_adt, None, stbl, gid);
        let tst = head(tr);
        let gid1 = tail(tr);
        let br = xa_mac_bind_simple(dj, vsym, allow_adt, succ_vals, stbl, gid1);
        let bexpr = head(br);
        let gid2 = tail(br);
        let nacc = (if al_eq(tst, true) { bexpr } else { vec![sym("if"), tst, bexpr, acc] });
        xa_mac_or_vals_loop(tail(rdisjs), vsym, allow_adt, succ_vals, stbl, gid2, nacc)
    }
}

/// Compiles a disjunction of variable-free ADT variant field tests into a single boolean predicate.
pub fn xa_mac_adt_or_tests(disjs: Val, vsym: Val, stbl: Val, gid: Val, acc: Val) -> Val {
    if disjs.is_none() {
        cons(xa_mac_mk_or(reverse(acc)), gid)
    } else {
        let fr = xa_mac_adt_fields_eval(head(disjs), vsym, 1, stbl, gid, None);
        xa_mac_adt_or_tests(tail(disjs), vsym, stbl, tail(fr), cons(head(fr), acc))
    }
}

/// Gives each selected pattern value a hidden slot so fallthrough retains the enclosing lexical scope.
pub fn xa_mac_or_mv_slots(vars: Val, gid: Val, slots: Val, bnds: Val) -> Val {
    if vars.is_none() {
        vec![reverse(slots), reverse(bnds), gid]
    } else {
        let gp = xa_mac_gensym(gid);
        xa_mac_or_mv_slots(tail(vars), tail(gp), cons(head(gp), slots), cons(vec![head(vars), head(gp)], bnds))
    }
}

/// Projects the immutable bindings for the guard and accepted body while keeping both continuations in tail position.
pub fn xa_mac_or_selected_arm(ok: Val, bnds: Val, hasg: Val, guard: Val, body: Val, fallback: Val) -> Val {
    let test = (if al_truthy(&(hasg)) { vec![sym("if"), ok, vec![sym("let"), bnds, guard], None] } else { ok });
    vec![sym("if"), test, vec![sym("let"), bnds, body], fallback]
}

/// Compiles a variable-bearing `or`-pattern without duplicating the arm body (`mv-let` for <= 7 vars, packed vec above).
pub fn xa_mac_or_bind_once(disjs: Val, vsym: Val, allow_adt: Val, vnames: Val, hasg: Val, guard: Val, body: Val, next_acc: Val, stbl: Val, gid: Val, isadt: Val) -> Val {
    let vsyms = xa_mac_strs_to_syms(vnames, None);
    if vsyms.is_none() {
        let tr = if al_truthy(&(isadt)) {
            xa_mac_adt_or_tests(disjs, vsym, stbl, gid, None)
        } else {
            xa_mac_pt_eval((if tail(disjs).is_none() { head(disjs) } else { cons(sym("or"), disjs) }), vsym, allow_adt, None, stbl, gid)
        };
        let tst = head(tr);
        let gid1 = tail(tr);
        let ft = if al_truthy(&(hasg)) {
            (if al_eq(tst, true) { guard } else { vec![sym("and"), tst, guard] })
        } else {
            tst
        };
        cons((if al_eq(ft, true) { body } else { vec![sym("if"), ft, body, next_acc] }), gid1)
    } else if (xa_list_len(vsyms) <= 7) {
        let gp = xa_mac_gensym(gid);
        let oksym = head(gp);
        let gid1 = tail(gp);
        let defvals = cons(sym("values"), xa_mac_mk_nils((xa_list_len(vsyms) + 1), None));
        let succvals = cons(sym("values"), cons(vec![sym("quote"), true], vsyms));
        let mr = if al_truthy(&(isadt)) {
            xa_mac_adt_sub_or_vals(reverse(disjs), vsym, succvals, stbl, gid1, defvals)
        } else {
            xa_mac_or_vals_loop(reverse(disjs), vsym, allow_adt, succvals, stbl, gid1, defvals)
        };
        let slots = xa_mac_or_mv_slots(vsyms, tail(mr), None, None);
        let arm = xa_mac_or_selected_arm(oksym, nth(1, slots), hasg, guard, body, next_acc);
        cons(vec![sym("mv-let"), cons(oksym, head(slots)), head(mr), arm], nth(2, slots))
    } else {
        let gp = xa_mac_gensym(gid);
        let pkgsym = head(gp);
        let gid1 = tail(gp);
        let succpkg = cons(sym("__xa_b_vec"), cons(vec![sym("quote"), true], vsyms));
        let mr = if al_truthy(&(isadt)) {
            xa_mac_adt_sub_or_vals(reverse(disjs), vsym, succpkg, stbl, gid1, None)
        } else {
            xa_mac_or_vals_loop(reverse(disjs), vsym, allow_adt, succpkg, stbl, gid1, None)
        };
        let bnds = xa_mac_vec_pack_bnds(vsyms, pkgsym, 1, None);
        cons(
            vec![
                sym("let"),
                vec![vec![pkgsym, head(mr)]],
                xa_mac_or_selected_arm(pkgsym, bnds, hasg, guard, body, next_acc)
            ],
            tail(mr)
        )
    }
}

/// Top-level pattern binder for `bind` and match arms, routing variable-bearing `or`-patterns through
/// `xa-mac-or-bind-once`.
pub fn xa_mac_pat_bind(pat: Val, vsym: Val, allow_adt: Val, body: Val, stbl: Val, gid: Val) -> Val {
    if xa_mac_pat_has_vars_p(pat).is_none() {
        cons(body, gid)
    } else if al_truthy(&(xa_mac_pat_has_or_vars_p(pat, allow_adt, stbl))) {
        let disjs = xa_mac_pat_dist_ors(vec![pat], None, 0);
        let vnames = reverse(xa_mac_avl_vals_stk(vec![xa_mac_pat_flat_vars_loop(vec![pat], allow_adt, stbl, None)], None));
        xa_mac_or_bind_once(disjs, vsym, allow_adt, vnames, None, true, body, None, stbl, gid, None)
    } else {
        xa_mac_bind_simple(pat, vsym, allow_adt, body, stbl, gid)
    }
}

/// Compiles one `match` arm (plain, `:when`-guarded, or variable-bearing `or`-pattern) into an `if`/`let*` branch.
pub fn xa_mac_match_clause_one(pat: Val, hasg: Val, guard: Val, body: Val, vsym: Val, allow_adt: Val, stbl: Val, gid: Val, next_acc: Val) -> Val {
    if (xa_mac_pat_has_or_vars_p(pat, allow_adt, stbl)).is_none() {
        let tr = xa_mac_pt_eval(pat, vsym, allow_adt, None, stbl, gid);
        let tst = head(tr);
        let gid1 = tail(tr);
        if hasg.is_none() {
            let br = xa_mac_pat_bind(pat, vsym, allow_adt, body, stbl, gid1);
            let bexpr = head(br);
            let gid2 = tail(br);
            cons((if al_eq(tst, true) { bexpr } else { vec![sym("if"), tst, bexpr, next_acc] }), gid2)
        } else {
            let res = xa_mac_pb_loop(vec![cons(pat, vsym)], allow_adt, None, stbl, gid1);
            let bnds = head(res);
            let gid2 = tail(res);
            if bnds.is_none() {
                let ft = (if al_eq(tst, true) { guard } else { vec![sym("and"), tst, guard] });
                cons(vec![sym("if"), ft, body, next_acc], gid2)
            } else {
                let gc = vec![sym("let*"), bnds, vec![sym("if"), guard, true, None]];
                let ft = (if al_eq(tst, true) { gc } else { vec![sym("if"), tst, gc, None] });
                let tb = vec![sym("let*"), bnds, body];
                cons(vec![sym("if"), ft, tb, next_acc], gid2)
            }
        }
    } else {
        let disjs = xa_mac_pat_dist_ors(vec![pat], None, 0);
        let vnames = reverse(xa_mac_avl_vals_stk(vec![xa_mac_pat_flat_vars_loop(vec![pat], allow_adt, stbl, None)], None));
        xa_mac_or_bind_once(disjs, vsym, allow_adt, vnames, hasg, guard, body, next_acc, stbl, gid, None)
    }
}

/// Right-folds reversed split `match` clauses into an `if` chain while enforcing sandbox AST size caps per arm.
pub fn xa_mac_match_scls_loop(rscls: Val, vsym: Val, allow_adt: Val, stbl: Val, gid: Val, acc: Val) -> Val {
    if rscls.is_none() {
        cons(acc, gid)
    } else {
        let scl = head(rscls);
        let pat = nth(0, scl);
        let hasg = nth(1, scl);
        let guard = nth(2, scl);
        let body = xa_mac_mk_progn(nth(3, scl));
        let mr = xa_mac_match_clause_one(pat, hasg, guard, body, vsym, allow_adt, stbl, gid, acc);
        let _chk = xa_mac_sbx_chk(head(mr), stbl);
        xa_mac_match_scls_loop(tail(rscls), vsym, allow_adt, stbl, tail(mr), head(mr))
    }
}

/// Pre-parses all raw `match` clauses into `(pat has-guard guard body)` tuples.
pub fn xa_mac_split_all_clauses(clauses: Val, acc: Val) -> Val {
    if clauses.is_none() {
        reverse(acc)
    } else {
        xa_mac_split_all_clauses(tail(clauses), cons(xa_mac_split_match_clause(head(clauses)), acc))
    }
}

/// Tail-recursive proper-list predicate used across `match` and ADT pattern validation.
pub fn xa_mac_proper_list_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xa_mac_proper_list_p(tail(xs))
    } else {
        None
    }
}

/// Explicit-stack scan finding whether a top-level pattern (including `or` branches) names an ADT variant.
pub fn xa_mac_adt_detect_pat(stk: Val, stbl: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let pat = head(stk);
        let rem = tail(stk);
        if (pairp(pat) && symbolp(head(pat))) {
            let hn = string_downcase(head(pat).to_string());
            if (hn == "or") {
                xa_mac_adt_detect_pat(xa_append_fast((if al_truthy(&(xa_mac_proper_list_p(tail(pat)))) { tail(pat) } else { None }), rem), stbl)
            } else {
                let vhit = xa_avl_get(concat("__data_var:", hn), stbl);
                if vhit.is_none() {
                    xa_mac_adt_detect_pat(rem, stbl)
                } else {
                    let vrec = tail(vhit);
                    vec![head(vrec), nth(5, vrec)]
                }
            }
        } else if symbolp(pat) {
            let sn = string_downcase(pat.to_string());
            if ((sn == "_") || (sn == "else") || (sn == "t") || (sn == "nil")) {
                xa_mac_adt_detect_pat(rem, stbl)
            } else {
                let vhit = xa_avl_get(concat("__data_var:", sn), stbl);
                if vhit.is_none() {
                    xa_mac_adt_detect_pat(rem, stbl)
                } else {
                    let vrec = tail(vhit);
                    vec![head(vrec), nth(5, vrec)]
                }
            }
        } else {
            xa_mac_adt_detect_pat(rem, stbl)
        }
    }
}

/// Detects whether a `match` targets an ADT so exhaustiveness checking and `case` jump-table lowering can run.
pub fn xa_mac_adt_detect(clauses: Val, stbl: Val) -> Val {
    if clauses.is_none() {
        None
    } else {
        let cl = head(clauses);
        let hit = (if pairp(cl) { xa_mac_adt_detect_pat(vec![head(cl)], stbl) } else { None });
        if hit.is_none() {
            xa_mac_adt_detect(tail(clauses), stbl)
        } else {
            hit
        }
    }
}

/// Explicit-stack scan checking whether an ADT variant appears at any depth inside a pattern.
pub fn xa_mac_has_any_adt_pat(stk: Val, stbl: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let pat = head(stk);
        let rem = tail(stk);
        if (pairp(pat) && symbolp(head(pat))) {
            let hn = string_downcase(head(pat).to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_mac_has_any_adt_pat(rem, stbl)
            } else if (!(xa_sb_has_p(concat("__data_var:", hn), stbl)).is_none()) {
                true
            } else {
                xa_mac_has_any_adt_pat(xa_append_fast((if al_truthy(&(xa_mac_proper_list_p(tail(pat)))) { tail(pat) } else { None }), rem), stbl)
            }
        } else if symbolp(pat) {
            let sn = string_downcase(pat.to_string());
            if ((sn == "_") || (sn == "else") || (sn == "t") || (sn == "nil")) {
                xa_mac_has_any_adt_pat(rem, stbl)
            } else if (!(xa_sb_has_p(concat("__data_var:", sn), stbl)).is_none()) {
                true
            } else {
                xa_mac_has_any_adt_pat(rem, stbl)
            }
        } else {
            xa_mac_has_any_adt_pat(rem, stbl)
        }
    }
}

/// Reports whether any clause in a `match` mentions an ADT variant anywhere inside its pattern.
pub fn xa_mac_has_any_adt_p(clauses: Val, stbl: Val) -> Val {
    if clauses.is_none() {
        None
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(&(xa_mac_has_any_adt_pat(vec![head(cl)], stbl)))) {
            true
        } else {
            xa_mac_has_any_adt_p(tail(clauses), stbl)
        }
    }
}

/// Reports whether any parsed `recv-match` clause mentions an ADT variant anywhere inside its pattern.
pub fn xa_mac_has_any_adt_recv(pcls: Val, stbl: Val) -> Val {
    if pcls.is_none() {
        None
    } else {
        let cl = head(pcls);
        if (pairp(cl) &&
            pairp(head(cl)) &&
            al_truthy(&(xa_mac_has_any_adt_pat(vec![head(head(cl))], stbl)))) {
            true
        } else {
            xa_mac_has_any_adt_recv(tail(pcls), stbl)
        }
    }
}

/// Structural equality check detecting duplicate unguarded ADT variant patterns in earlier match arms.
pub fn xa_mac_adt_pat_in_list_p(p: Val, ps: Val) -> Val {
    if ps.is_none() {
        None
    } else if (p == head(ps)) {
        true
    } else {
        xa_mac_adt_pat_in_list_p(p, tail(ps))
    }
}

/// Checks whether an ADT variant pattern's fields are all plain variables/wildcards (no literals or nested
/// constructors).
pub fn xa_mac_adt_simple_fields_p(pats: Val, stbl: Val) -> Val {
    if pats.is_none() {
        true
    } else {
        let p = head(pats);
        if symbolp(p) {
            let nm = string_downcase(p.to_string());
            if ((nm == "nil") || (nm == "t")) {
                None
            } else if (!(xa_sb_has_p(concat("__data_var:", nm), stbl)).is_none()) {
                None
            } else {
                xa_mac_adt_simple_fields_p(tail(pats), stbl)
            }
        } else {
            None
        }
    }
}

/// Normalizes top-level `t`/`else` catch-all patterns in an ADT `match` to `_` before validation and
/// exhaustiveness checks.
pub fn xa_mac_adt_norm_scls(scls: Val, acc: Val) -> Val {
    if scls.is_none() {
        reverse(acc)
    } else {
        let scl = head(scls);
        let pat = nth(0, scl);
        let npat = if (symbolp(pat) &&
                ((string_downcase(pat.to_string()) == "t") || (string_downcase(pat.to_string()) == "else"))) {
            sym("_")
        } else {
            pat
        };
        xa_mac_adt_norm_scls(tail(scls), cons(vec![npat, nth(1, scl), nth(2, scl), nth(3, scl)], acc))
    }
}

/// Generates `let` bindings projecting each non-wildcard field of a simple ADT variant pattern via `__xa_b_vec-ref`.
pub fn xa_mac_adt_build_bnds(pats: Val, vsym: Val, idx: Val, acc: Val) -> Val {
    if pats.is_none() {
        reverse(acc)
    } else {
        let p = head(pats);
        let nacc = if (p.to_string() == "_") {
            acc
        } else {
            cons(vec![p, vec![sym("__xa_b_vec-ref"), vsym, idx]], acc)
        };
        xa_mac_adt_build_bnds(tail(pats), vsym, (idx + 1), nacc)
    }
}

/// Tests whether a Maranget pattern-matrix cell is a wildcard/binding variable rather than a literal or nullary variant.
pub fn xa_mac_mat_is_wild_p(p: Val, stbl: Val) -> Val {
    if symbolp(p) {
        let sn = string_downcase(p.to_string());
        if (sn == "_") {
            true
        } else if ((sn == "nil") || (sn == "t")) {
            None
        } else {
            (xa_sb_has_p(concat("__data_var:", sn), stbl)).is_none()
        }
    } else {
        None
    }
}

/// Checks whether every cell in a pattern-matrix row is a wildcard, making that row unconditionally matching.
pub fn xa_mac_mat_row_wild_p(row: Val, stbl: Val) -> Val {
    if row.is_none() {
        true
    } else if al_truthy(&(xa_mac_mat_is_wild_p(head(row), stbl))) {
        xa_mac_mat_row_wild_p(tail(row), stbl)
    } else {
        None
    }
}

/// Reports whether a pattern matrix contains an all-wildcard row that satisfies exhaustiveness.
pub fn xa_mac_mat_any_wild_row_p(rows: Val, stbl: Val) -> Val {
    if rows.is_none() {
        None
    } else if al_truthy(&(xa_mac_mat_row_wild_p(head(rows), stbl))) {
        true
    } else {
        xa_mac_mat_any_wild_row_p(tail(rows), stbl)
    }
}

/// Builds `n` `_` wildcards used when specializing a wildcard cell for an `n`-ary ADT constructor.
pub fn xa_mac_mat_mk_wilds(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_mac_mat_mk_wilds((n - 1), cons(sym("_"), acc))
    }
}

/// Replaces column `c` in a pattern-matrix row with a subpattern list during specialization or `or` expansion.
pub fn xa_mac_mat_replace_col(row: Val, c: Val, sub: Val, acc: Val) -> Val {
    if row.is_none() {
        reverse(acc)
    } else if (c == 0) {
        xa_mac_mat_replace_col(tail(row), (c - 1), sub, xa_rev_prepend(sub, acc))
    } else {
        xa_mac_mat_replace_col(tail(row), (c - 1), sub, cons(head(row), acc))
    }
}

/// Flattens nested `(or ...)` patterns in a matrix cell into a flat list of alternatives.
pub fn xa_mac_mat_flat_ors(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        reverse(acc)
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if (pairp(p) && symbolp(head(p)) && (string_downcase(head(p).to_string()) == "or")) {
            xa_mac_mat_flat_ors(xa_append_fast(tail(p), rem), acc)
        } else {
            xa_mac_mat_flat_ors(rem, cons(p, acc))
        }
    }
}

/// Duplicates a pattern-matrix row once per flattened `or`-alternative at column `c`.
pub fn xa_mac_mat_expand_col_alts(row: Val, c: Val, alts: Val, acc: Val) -> Val {
    if alts.is_none() {
        acc
    } else {
        xa_mac_mat_expand_col_alts(row, c, tail(alts), cons(xa_mac_mat_replace_col(row, c, vec![head(alts)], None), acc))
    }
}

/// Expands all `or`-patterns in column `c` across a pattern matrix prior to constructor specialization.
pub fn xa_mac_mat_expand_col_rows(rows: Val, c: Val, acc: Val) -> Val {
    if rows.is_none() {
        reverse(acc)
    } else {
        let row = head(rows);
        let pc = nth(c, row);
        if (pairp(pc) && symbolp(head(pc)) && (string_downcase(head(pc).to_string()) == "or")) {
            let alts = xa_mac_mat_flat_ors(tail(pc), None);
            xa_mac_mat_expand_col_rows(tail(rows), c, xa_mac_mat_expand_col_alts(row, c, reverse(alts), acc))
        } else {
            xa_mac_mat_expand_col_rows(tail(rows), c, cons(row, acc))
        }
    }
}

/// Checks whether column `c` of a pattern matrix contains at least one non-wildcard constructor.
pub fn xa_mac_mat_col_has_nonwild_p(rows: Val, c: Val, stbl: Val) -> Val {
    if rows.is_none() {
        None
    } else if al_truthy(&(xa_mac_mat_is_wild_p(nth(c, head(rows)), stbl))) {
        xa_mac_mat_col_has_nonwild_p(tail(rows), c, stbl)
    } else {
        true
    }
}

/// Picks the leftmost column with a non-wildcard pattern for Maranget matrix splitting (or `-1` if all wild).
pub fn xa_mac_mat_find_col(rows: Val, c: Val, ncols: Val, stbl: Val) -> Val {
    if (c >= ncols) {
        -1
    } else if al_truthy(&(xa_mac_mat_col_has_nonwild_p(rows, c, stbl))) {
        c
    } else {
        xa_mac_mat_find_col(rows, (c + 1), ncols, stbl)
    }
}

/// Tests whether a name is an explicit type parameter of the enclosing function (`(def (name tp ...) ...)`), recorded
/// under "__fn_tparams" in the definition-scoped macro table.
pub fn xa_mac_fn_tparam_p(s: Val, stbl: Val) -> Val {
    let h = (if stbl.is_none() { None } else { xa_avl_get("__fn_tparams", stbl) });
    if h.is_none() {
        None
    } else {
        (!(xa_sb_has_p(s, tail(h))).is_none())
    }
}

/// Resolves an instantiated raw (or normalized "struct:") column type to `(data-record . type-args)` for a declared
/// ADT; type variables, builtins, structs and unknown instantiations (0) yield nil, an open domain.
pub fn xa_mac_mat_resolve(rt: Val, stbl: Val) -> Val {
    if rt.is_none() {
        None
    } else if symbolp(rt) {
        let s = string_downcase(rt.to_string());
        if (al_truthy(&(xa_all_tparams_has_p(s, stbl, None))) || al_truthy(&(xa_mac_fn_tparam_p(s, stbl)))) {
            None
        } else {
            let d = xa_sb_get_val(concat("__data_type:", s), stbl);
            if d.is_none() {
                None
            } else {
                cons(d, None)
            }
        }
    } else if (pairp(rt) && symbolp(head(rt)) && (!head(rt).is_none()) && al_truthy(&(xa_proper_list_p(rt)))) {
        let d = xa_sb_get_val(concat("__data_type:", string_downcase(head(rt).to_string())), stbl);
        if d.is_none() {
            None
        } else {
            cons(d, tail(rt))
        }
    } else if al_truthy(&(xa_typ_is_struct_p(rt))) {
        let d = xa_sb_get_val(
            concat("__data_type:", (&rt[7..rt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
            stbl
        );
        if d.is_none() {
            None
        } else {
            cons(d, None)
        }
    } else {
        None
    }
}

/// Returns the type argument bound to the ADT type parameter `s` (0 when the instantiation is unknown), or
/// `rt` unchanged when `s` is not one of the ADT's parameters.
pub fn xa_mac_mat_targ_for(s: Val, rt: Val, tps: Val, targs: Val) -> Val {
    if tps.is_none() {
        rt
    } else if (s == head(tps)) {
        if pairp(targs) {
            head(targs)
        } else {
            0
        }
    } else {
        xa_mac_mat_targ_for(s, rt, tail(tps), (if pairp(targs) { tail(targs) } else { None }))
    }
}

/// Explicit-stack substitution of an ADT's type parameters inside a raw field type, so nested generic fields
/// carry the scrutinee's instantiation (an unknown parameter becomes 0, an open domain).
pub fn xa_mac_mat_subst_eval(rt: Val, tps: Val, targs: Val, kstk: Val) -> Val {
    if (symbolp(rt) && (!rt.is_none())) {
        xa_mac_mat_subst_cont(xa_mac_mat_targ_for(string_downcase(rt.to_string()), rt, tps, targs), tps, targs, kstk)
    } else if (pairp(rt) && pairp(tail(rt)) && al_truthy(&(xa_proper_list_p(rt)))) {
        xa_mac_mat_subst_eval(head(tail(rt)), tps, targs, cons(vec![head(rt), None, tail(tail(rt))], kstk))
    } else {
        xa_mac_mat_subst_cont(rt, tps, targs, kstk)
    }
}

/// Continuation step of `xa-mac-mat-subst-eval` rebuilding substituted `(Head arg...)` type applications.
pub fn xa_mac_mat_subst_cont(val: Val, tps: Val, targs: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let ndone = cons(val, nth(1, fr));
        let todo = nth(2, fr);
        if todo.is_none() {
            xa_mac_mat_subst_cont(cons(nth(0, fr), reverse(ndone)), tps, targs, tail(kstk))
        } else {
            xa_mac_mat_subst_eval(head(todo), tps, targs, cons(vec![nth(0, fr), ndone, tail(todo)], tail(kstk)))
        }
    }
}

/// Instantiates a variant's field domains for the exhaustiveness matrix from its raw field types under the
/// column's type arguments, falling back to the normalized field type when no raw type was recorded.
pub fn xa_mac_mat_field_domains(types: Val, raw: Val, tps: Val, targs: Val, acc: Val) -> Val {
    if types.is_none() {
        reverse(acc)
    } else {
        xa_mac_mat_field_domains(tail(types), (if pairp(raw) { tail(raw) } else { None }), tps, targs, cons(
            (if pairp(raw) { xa_mac_mat_subst_eval(head(raw), tps, targs, None) } else { head(types) }),
            acc
        ))
    }
}

/// Specializes a pattern matrix on column `c` for one ADT variant, keeping matching rows and expanding wildcards.
pub fn xa_mac_mat_spec_rows(rows: Val, c: Val, vname: Val, varity: Val, stbl: Val, acc: Val) -> Val {
    if rows.is_none() {
        reverse(acc)
    } else {
        let row = head(rows);
        let pc = nth(c, row);
        if al_truthy(&(xa_mac_mat_is_wild_p(pc, stbl))) {
            let nr = xa_mac_mat_replace_col(row, c, xa_mac_mat_mk_wilds(varity, None), None);
            xa_mac_mat_spec_rows(tail(rows), c, vname, varity, stbl, cons(nr, acc))
        } else if (al_truthy(&(vname)) &&
            pairp(pc) &&
            symbolp(head(pc)) &&
            (string_downcase(head(pc).to_string()) == vname) &&
            (xa_list_len(tail(pc)) == varity)) {
            let nr = xa_mac_mat_replace_col(row, c, tail(pc), None);
            xa_mac_mat_spec_rows(tail(rows), c, vname, varity, stbl, cons(nr, acc))
        } else if (al_truthy(&(vname)) &&
            symbolp(pc) &&
            (string_downcase(pc.to_string()) == vname) &&
            (varity == 0)) {
            let nr = xa_mac_mat_replace_col(row, c, None, None);
            xa_mac_mat_spec_rows(tail(rows), c, vname, varity, stbl, cons(nr, acc))
        } else {
            xa_mac_mat_spec_rows(tail(rows), c, vname, varity, stbl, acc)
        }
    }
}

/// Pushes each constructor's specialized rows with the corresponding field types.
pub fn xa_mac_mat_push_vmeta(vmeta: Val, drec: Val, targs: Val, rows: Val, types: Val, c: Val, stbl: Val, work: Val) -> Val {
    if vmeta.is_none() {
        work
    } else {
        let vent = head(vmeta);
        let raw = tail(assoc(head(vent), nth(5, drec)));
        let fields = xa_mac_mat_field_domains(nth(3, vent), raw, nth(4, drec), targs, None);
        let srows = xa_mac_mat_spec_rows(rows, c, head(vent), xa_list_len(fields), stbl, None);
        let stypes = xa_mac_mat_replace_col(types, c, fields, None);
        xa_mac_mat_push_vmeta(tail(vmeta), drec, targs, rows, types, c, stbl, cons(cons(srows, stypes), work))
    }
}

/// Proves nested ADT coverage over declared field domains using a pattern-matrix worklist.
pub fn xa_mac_mat_exhaust_loop(work: Val, stbl: Val) -> Val {
    if work.is_none() {
        true
    } else {
        let rows = head(head(work));
        let types = tail(head(work));
        let rem = tail(work);
        if rows.is_none() {
            None
        } else if al_truthy(&(xa_mac_mat_any_wild_row_p(rows, stbl))) {
            xa_mac_mat_exhaust_loop(rem, stbl)
        } else {
            let c = xa_mac_mat_find_col(rows, 0, xa_list_len(types), stbl);
            let erows = xa_mac_mat_expand_col_rows(rows, c, None);
            let dr = xa_mac_mat_resolve(nth(c, types), stbl);
            if al_truthy(&(dr)) {
                xa_mac_mat_exhaust_loop(xa_mac_mat_push_vmeta(nth(2, head(dr)), head(dr), tail(dr), erows, types, c, stbl, rem), stbl)
            } else {
                let defaults = xa_mac_mat_spec_rows(erows, c, None, 0, stbl, None);
                let stypes = xa_mac_mat_replace_col(types, c, None, None);
                xa_mac_mat_exhaust_loop(cons(cons(defaults, stypes), rem), stbl)
            }
        }
    }
}

/// Gathers unguarded field-pattern rows for one ADT variant to prove exhaustiveness of nested subpatterns.
pub fn xa_mac_adt_ung_vrows(scls: Val, vn: Val, acc: Val) -> Val {
    if scls.is_none() {
        reverse(acc)
    } else {
        let scl = head(scls);
        if al_truthy(&(nth(1, scl))) {
            xa_mac_adt_ung_vrows(tail(scls), vn, acc)
        } else {
            let subs = xa_mac_adt_collect_subs(vec![scl], vn, None);
            xa_mac_adt_ung_vrows(tail(scls), vn, xa_mac_adt_ung_subs_rows(subs, acc))
        }
    }
}

/// Extracts field-pattern lists from collected unguarded variant sub-clauses into pattern-matrix rows.
pub fn xa_mac_adt_ung_subs_rows(subs: Val, acc: Val) -> Val {
    if subs.is_none() {
        acc
    } else {
        xa_mac_adt_ung_subs_rows(tail(subs), cons(nth(0, head(subs)), acc))
    }
}

/// Finds the declared type arguments of a scrutinee naming a typed, never-rebound parameter of the enclosing
/// definition (see `xa-mac-def-scope-stbl`) whose type is the matched ADT; nil leaves type parameters open.
pub fn xa_mac_scrut_targs(scrut: Val, tname: Val, stbl: Val) -> Val {
    let pm = (if (symbolp(scrut) && (!scrut.is_none())) { xa_sb_get_val(" ?mtparams", stbl) } else { None });
    if pm.is_none() {
        None
    } else {
        let rt = xa_sb_get_val(string_downcase(scrut.to_string()), pm);
        if (pairp(rt) &&
            symbolp(head(rt)) &&
            (!head(rt).is_none()) &&
            (string_downcase(head(rt).to_string()) == tname)) {
            tail(rt)
        } else {
            None
        }
    }
}

/// Enforces ADT match exhaustiveness across all declared variants via direct hits or Maranget matrix solving.
/// `targs` are the scrutinee's declared type arguments (nil when unknown, leaving type-parameter fields open).
pub fn xa_mac_adt_check_exhaust(vmeta: Val, seen: Val, tname: Val, scls: Val, targs: Val, stbl: Val) -> Val {
    if vmeta.is_none() {
        true
    } else {
        let vn = head(head(vmeta));
        if (!(xa_sb_has_p(vn, seen)).is_none()) {
            xa_mac_adt_check_exhaust(tail(vmeta), seen, tname, scls, targs, stbl)
        } else {
            let rows = xa_mac_adt_ung_vrows(scls, vn, None);
            let drec = xa_sb_get_val(concat("__data_type:", tname), stbl);
            let raw = tail(assoc(vn, nth(5, drec)));
            let types = xa_mac_mat_field_domains(nth(3, head(vmeta)), raw, nth(4, drec), targs, None);
            if ((!rows.is_none()) && al_truthy(&(xa_mac_mat_exhaust_loop(vec![cons(rows, types)], stbl)))) {
                xa_mac_adt_check_exhaust(tail(vmeta), seen, tname, scls, targs, stbl)
            } else {
                panic!("{}", concat("Non-exhaustive match on ", concat(tname, concat(": missing variant ", vn))));
            }
        }
    }
}

/// Validates ADT `or`-pattern branches for variant membership, field arity, duplicates, and wildcard mixing.
pub fn xa_mac_adt_or_check2(stk: Val, tname: Val, stbl: Val, hasg: Val, preseen: Val, seen: Val, seenpats: Val, owild: Val, ohasvar: Val) -> Val {
    if stk.is_none() {
        vec![seen, seenpats, owild, ohasvar]
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if (p.is_none() || (symbolp(p) && (string_downcase(p.to_string()) == "nil"))) {
            panic!("{}", "Match error: invalid nil pattern in data match");
        } else if (pairp(p) && symbolp(head(p))) {
            let hn = string_downcase(head(p).to_string());
            let fargs = tail(p);
            if xa_mac_proper_list_p(fargs).is_none() {
                panic!("{}", "Match error: invalid pattern list in data match");
            } else if (hn == "or") {
                if fargs.is_none() {
                    panic!("{}", "Match error: empty or-pattern in data match");
                } else {
                    xa_mac_adt_or_check2(xa_append_fast(fargs, rem), tname, stbl, hasg, preseen, seen, seenpats, owild, ohasvar)
                }
            } else {
                let vhit = xa_avl_get(concat("__data_var:", hn), stbl);
                if vhit.is_none() {
                    panic!("{}", concat("Match error: unknown variant ", hn));
                } else {
                    let vrec = tail(vhit);
                    let vtname = head(vrec);
                    if (!(vtname == tname)) {
                        panic!("{}", concat("Match error: variant ", concat(hn, concat(" does not belong to data type ", tname))));
                    } else {
                        let exp = xa_list_len(nth(3, vrec));
                        let got = xa_list_len(fargs);
                        if (!(got == exp)) {
                            panic!("{}", concat("Match error: variant ", concat(hn, concat(" expects ", concat(exp.to_string(), concat(" fields, got ", got.to_string()))))));
                        } else if (!(xa_sb_has_p(hn, preseen)).is_none()) {
                            panic!("{}", concat("Match error: duplicate pattern for variant ", hn));
                        } else if (hasg.is_none() && al_truthy(&(xa_mac_adt_pat_in_list_p(p, seenpats)))) {
                            panic!("{}", concat("Match error: duplicate pattern for variant ", hn));
                        } else {
                            let nseen = if (hasg.is_none() && al_truthy(&(xa_mac_adt_simple_fields_p(fargs, stbl)))) {
                                xa_avl_put(hn, true, seen)
                            } else {
                                seen
                            };
                            let nspats = (if al_truthy(&(hasg)) { seenpats } else { cons(p, seenpats) });
                            xa_mac_adt_or_check2(rem, tname, stbl, hasg, preseen, nseen, nspats, owild, true)
                        }
                    }
                }
            }
        } else if symbolp(p) {
            let sn = string_downcase(p.to_string());
            if (sn == "t") {
                xa_mac_adt_or_check2(rem, tname, stbl, hasg, preseen, seen, seenpats, owild, ohasvar)
            } else {
                let vhit = xa_avl_get(concat("__data_var:", sn), stbl);
                if vhit.is_none() {
                    xa_mac_adt_or_check2(rem, tname, stbl, hasg, preseen, seen, seenpats, true, ohasvar)
                } else {
                    let vrec = tail(vhit);
                    let vtname = head(vrec);
                    if (!(vtname == tname)) {
                        panic!("{}", concat("Match error: variant ", concat(sn, concat(" does not belong to data type ", tname))));
                    } else {
                        let exp = xa_list_len(nth(3, vrec));
                        if (!(exp == 0)) {
                            panic!("{}", concat("Match error: variant ", concat(sn, concat(" expects ", concat(exp.to_string(), " fields, got 0")))));
                        } else if (!(xa_sb_has_p(sn, preseen)).is_none()) {
                            panic!("{}", concat("Match error: duplicate pattern for variant ", sn));
                        } else if (hasg.is_none() && al_truthy(&(xa_mac_adt_pat_in_list_p(p, seenpats)))) {
                            panic!("{}", concat("Match error: duplicate pattern for variant ", sn));
                        } else {
                            let nseen = (if al_truthy(&(hasg)) { seen } else { xa_avl_put(sn, true, seen) });
                            let nspats = (if al_truthy(&(hasg)) { seenpats } else { cons(p, seenpats) });
                            xa_mac_adt_or_check2(rem, tname, stbl, hasg, preseen, nseen, nspats, owild, true)
                        }
                    }
                }
            }
        } else {
            panic!("{}", "Match error: invalid pattern in data match");
        }
    }
}

/// Validates ADT `match` clauses (forbidding `nil`, foreign variants, duplicates, unreachable arms) and
/// jump-table eligibility.
pub fn xa_mac_adt_validate_scls(scls: Val, tname: Val, stbl: Val, seen: Val, seenpats: Val, haswild: Val, sawgwild: Val, canjtbl: Val) -> Val {
    if scls.is_none() {
        vec![seen, haswild, canjtbl]
    } else if al_truthy(&(haswild)) {
        panic!("{}", "Match error: unreachable arm after wildcard");
    } else {
        let scl = head(scls);
        let pat = nth(0, scl);
        let hasg = nth(1, scl);
        if (pat.is_none() || (symbolp(pat) && (string_downcase(pat.to_string()) == "nil"))) {
            panic!("{}", "Match error: invalid nil pattern in data match");
        } else if (pairp(pat) && symbolp(head(pat))) {
            let hn = string_downcase(head(pat).to_string());
            let fargs = tail(pat);
            if xa_mac_proper_list_p(fargs).is_none() {
                panic!("{}", "Match error: invalid pattern list in data match");
            } else if (hn == "or") {
                if fargs.is_none() {
                    panic!("{}", "Match error: empty or-pattern in data match");
                } else {
                    let ores = xa_mac_adt_or_check2(fargs, tname, stbl, hasg, seen, seen, seenpats, None, None);
                    let nseen = nth(0, ores);
                    let nseenpats = nth(1, ores);
                    let owild = nth(2, ores);
                    let ohasvar = nth(3, ores);
                    let nj = if (al_truthy(&(sawgwild)) || (al_truthy(&(owild)) && al_truthy(&(ohasvar)))) {
                        None
                    } else {
                        canjtbl
                    };
                    let nsgw = if al_truthy(&(sawgwild)) {
                        sawgwild
                    } else {
                        (if al_truthy(&(hasg)) { owild } else { None })
                    };
                    let nhw = (if (hasg.is_none() && al_truthy(&(owild))) { true } else { haswild });
                    xa_mac_adt_validate_scls(tail(scls), tname, stbl, nseen, nseenpats, nhw, nsgw, nj)
                }
            } else {
                let vhit = xa_avl_get(concat("__data_var:", hn), stbl);
                if vhit.is_none() {
                    panic!("{}", concat("Match error: unknown variant ", hn));
                } else {
                    let vrec = tail(vhit);
                    let vtname = head(vrec);
                    if (!(vtname == tname)) {
                        panic!("{}", concat("Match error: variant ", concat(hn, concat(" does not belong to data type ", tname))));
                    } else {
                        let exp = xa_list_len(nth(3, vrec));
                        let got = xa_list_len(fargs);
                        if (!(got == exp)) {
                            panic!("{}", concat("Match error: variant ", concat(hn, concat(" expects ", concat(exp.to_string(), concat(" fields, got ", got.to_string()))))));
                        } else if (!(xa_sb_has_p(hn, seen)).is_none()) {
                            panic!("{}", concat("Match error: duplicate pattern for variant ", hn));
                        } else if (hasg.is_none() && al_truthy(&(xa_mac_adt_pat_in_list_p(pat, seenpats)))) {
                            panic!("{}", concat("Match error: duplicate pattern for variant ", hn));
                        } else {
                            let nj = (if al_truthy(&(sawgwild)) { None } else { canjtbl });
                            let nseen = if (hasg.is_none() && al_truthy(&(xa_mac_adt_simple_fields_p(fargs, stbl)))) {
                                xa_avl_put(hn, true, seen)
                            } else {
                                seen
                            };
                            let nspats = (if al_truthy(&(hasg)) { seenpats } else { cons(pat, seenpats) });
                            xa_mac_adt_validate_scls(tail(scls), tname, stbl, nseen, nspats, haswild, sawgwild, nj)
                        }
                    }
                }
            }
        } else if symbolp(pat) {
            let sn = string_downcase(pat.to_string());
            if ((sn == "_") || (sn == "else") || (sn == "t")) {
                if al_truthy(&(hasg)) {
                    xa_mac_adt_validate_scls(tail(scls), tname, stbl, seen, seenpats, haswild, true, canjtbl)
                } else {
                    xa_mac_adt_validate_scls(tail(scls), tname, stbl, seen, seenpats, true, sawgwild, canjtbl)
                }
            } else {
                let vhit = xa_avl_get(concat("__data_var:", sn), stbl);
                if vhit.is_none() {
                    if al_truthy(&(hasg)) {
                        xa_mac_adt_validate_scls(tail(scls), tname, stbl, seen, seenpats, haswild, true, canjtbl)
                    } else {
                        xa_mac_adt_validate_scls(tail(scls), tname, stbl, seen, seenpats, true, sawgwild, canjtbl)
                    }
                } else {
                    let vrec = tail(vhit);
                    let vtname = head(vrec);
                    if (!(vtname == tname)) {
                        panic!("{}", concat("Match error: variant ", concat(sn, concat(" does not belong to data type ", tname))));
                    } else {
                        let exp = xa_list_len(nth(3, vrec));
                        if (!(exp == 0)) {
                            panic!("{}", concat("Match error: variant ", concat(sn, concat(" expects ", concat(exp.to_string(), " fields, got 0")))));
                        } else if (!(xa_sb_has_p(sn, seen)).is_none()) {
                            panic!("{}", concat("Match error: duplicate pattern for variant ", sn));
                        } else if (hasg.is_none() && al_truthy(&(xa_mac_adt_pat_in_list_p(pat, seenpats)))) {
                            panic!("{}", concat("Match error: duplicate pattern for variant ", sn));
                        } else {
                            let nj = (if al_truthy(&(sawgwild)) { None } else { canjtbl });
                            let nseen = (if al_truthy(&(hasg)) { seen } else { xa_avl_put(sn, true, seen) });
                            let nspats = (if al_truthy(&(hasg)) { seenpats } else { cons(pat, seenpats) });
                            xa_mac_adt_validate_scls(tail(scls), tname, stbl, nseen, nspats, haswild, sawgwild, nj)
                        }
                    }
                }
            }
        } else {
            panic!("{}", "Match error: invalid pattern in data match");
        }
    }
}

/// Checks whether a top-level ADT pattern (or any `or` branch inside it) acts as a wildcard catch-all.
pub fn xa_mac_adt_pat_has_wild_loop(stk: Val, stbl: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if symbolp(p) {
            let sn = string_downcase(p.to_string());
            if ((sn == "_") ||
                (sn == "else") ||
                (sn == "t") ||
                (xa_sb_has_p(concat("__data_var:", sn), stbl)).is_none()) {
                true
            } else {
                xa_mac_adt_pat_has_wild_loop(rem, stbl)
            }
        } else if (pairp(p) && symbolp(head(p)) && (string_downcase(head(p).to_string()) == "or")) {
            xa_mac_adt_pat_has_wild_loop(xa_append_fast(tail(p), rem), stbl)
        } else {
            xa_mac_adt_pat_has_wild_loop(rem, stbl)
        }
    }
}

/// Splits ADT `match` clauses at the first wildcard into leading variant arms (for `case`) and trailing fallbacks.
pub fn xa_mac_adt_split_wilds(scls: Val, stbl: Val, vacc: Val) -> Val {
    if scls.is_none() {
        cons(reverse(vacc), None)
    } else {
        let scl = head(scls);
        if al_truthy(&(xa_mac_adt_pat_has_wild_loop(vec![nth(0, scl)], stbl))) {
            cons(reverse(vacc), scls)
        } else {
            xa_mac_adt_split_wilds(tail(scls), stbl, cons(scl, vacc))
        }
    }
}

/// Flattens an `or`-pattern in an ADT arm and extracts field sub-clauses belonging to one variant.
pub fn xa_mac_adt_collect_sub_or(alts: Val, vname: Val, hasg: Val, guard: Val, body: Val, acc: Val) -> Val {
    if alts.is_none() {
        acc
    } else {
        let p = head(alts);
        if (pairp(p) && symbolp(head(p)) && (string_downcase(head(p).to_string()) == "or")) {
            xa_mac_adt_collect_sub_or(xa_append_fast(tail(p), tail(alts)), vname, hasg, guard, body, acc)
        } else if (pairp(p) && symbolp(head(p)) && (string_downcase(head(p).to_string()) == vname)) {
            xa_mac_adt_collect_sub_or(tail(alts), vname, hasg, guard, body, cons(vec![tail(p), hasg, guard, body], acc))
        } else if (symbolp(p) && (string_downcase(p.to_string()) == vname)) {
            xa_mac_adt_collect_sub_or(tail(alts), vname, hasg, guard, body, cons(vec![None, hasg, guard, body], acc))
        } else {
            xa_mac_adt_collect_sub_or(tail(alts), vname, hasg, guard, body, acc)
        }
    }
}

/// Collects all variant-prefix sub-clauses matching a specific ADT variant name.
pub fn xa_mac_adt_collect_subs(vcls: Val, vname: Val, acc: Val) -> Val {
    if vcls.is_none() {
        reverse(acc)
    } else {
        let scl = head(vcls);
        let pat = nth(0, scl);
        let hasg = nth(1, scl);
        let guard = nth(2, scl);
        let body = nth(3, scl);
        if (pairp(pat) && symbolp(head(pat))) {
            let hn = string_downcase(head(pat).to_string());
            if (hn == "or") {
                xa_mac_adt_collect_subs(tail(vcls), vname, xa_mac_adt_collect_sub_or(tail(pat), vname, hasg, guard, body, acc))
            } else if (hn == vname) {
                xa_mac_adt_collect_subs(tail(vcls), vname, cons(vec![tail(pat), hasg, guard, body], acc))
            } else {
                xa_mac_adt_collect_subs(tail(vcls), vname, acc)
            }
        } else if (symbolp(pat) && (string_downcase(pat.to_string()) == vname)) {
            xa_mac_adt_collect_subs(tail(vcls), vname, cons(vec![None, hasg, guard, body], acc))
        } else {
            xa_mac_adt_collect_subs(tail(vcls), vname, acc)
        }
    }
}

/// Compiles conjunctive field-pattern predicates for an ADT variant arm over `__xa_b_vec-ref` slots starting at 1.
pub fn xa_mac_adt_fields_eval(fargs: Val, vsym: Val, idx: Val, stbl: Val, gid: Val, tests: Val) -> Val {
    if fargs.is_none() {
        cons(xa_mac_mk_and(reverse(tests)), gid)
    } else {
        let tr = xa_mac_pt_eval(head(fargs), vec![sym("__xa_b_vec-ref"), vsym, idx], true, None, stbl, gid);
        let ntests = (if al_eq(head(tr), true) { tests } else { cons(head(tr), tests) });
        xa_mac_adt_fields_eval(tail(fargs), vsym, (idx + 1), stbl, tail(tr), ntests)
    }
}

/// Pushes variable-bearing ADT field subpatterns onto the binding worklist paired with `__xa_b_vec-ref` projections.
pub fn xa_mac_adt_fields_push(fargs: Val, vsym: Val, idx: Val, stk: Val) -> Val {
    if fargs.is_none() {
        stk
    } else {
        let fa = head(fargs);
        let nstk = if al_truthy(&(xa_mac_pat_has_vars_p(fa))) {
            cons(cons(fa, vec![sym("__xa_b_vec-ref"), vsym, idx]), stk)
        } else {
            stk
        };
        xa_mac_adt_fields_push(tail(fargs), vsym, (idx + 1), nstk)
    }
}

/// Extracts `let*` variable bindings for all fields of a matched ADT variant.
pub fn xa_mac_adt_fields_bnds(fargs: Val, vsym: Val, stbl: Val, gid: Val) -> Val {
    let stk = reverse(xa_mac_adt_fields_push(fargs, vsym, 1, None));
    if stk.is_none() {
        cons(None, gid)
    } else {
        xa_mac_pb_loop(stk, true, None, stbl, gid)
    }
}

/// Checks whether any field pattern of an ADT variant arm contains a variable-bearing `or`-pattern.
pub fn xa_mac_adt_fields_has_or_vars_p(fargs: Val, stbl: Val) -> Val {
    if fargs.is_none() {
        None
    } else if al_truthy(&(xa_mac_pat_has_or_vars_p(head(fargs), true, stbl))) {
        true
    } else {
        xa_mac_adt_fields_has_or_vars_p(tail(fargs), stbl)
    }
}

/// Compiles one `or`-free ADT variant sub-clause (with optional `:when` guard) into a conditional branch.
pub fn xa_mac_adt_sub_one_flat(fargs: Val, hasg: Val, guard: Val, body: Val, vsym: Val, stbl: Val, gid: Val, next_acc: Val) -> Val {
    let fr = xa_mac_adt_fields_eval(fargs, vsym, 1, stbl, gid, None);
    let tst = head(fr);
    let gid1 = tail(fr);
    let br = xa_mac_adt_fields_bnds(fargs, vsym, stbl, gid1);
    let bnds = head(br);
    let gid2 = tail(br);
    if hasg.is_none() {
        let bexpr = (if bnds.is_none() { body } else { vec![sym("let*"), bnds, body] });
        cons((if al_eq(tst, true) { bexpr } else { vec![sym("if"), tst, bexpr, next_acc] }), gid2)
    } else if bnds.is_none() {
        let ft = (if al_eq(tst, true) { guard } else { vec![sym("and"), tst, guard] });
        cons(vec![sym("if"), ft, body, next_acc], gid2)
    } else {
        let gc = vec![sym("let*"), bnds, vec![sym("if"), guard, true, None]];
        let ft = (if al_eq(tst, true) { gc } else { vec![sym("if"), tst, gc, None] });
        let tb = vec![sym("let*"), bnds, body];
        cons(vec![sym("if"), ft, tb, next_acc], gid2)
    }
}

/// Builds an `if` cascade over distributed ADT field-pattern disjuncts returning matched bindings on first hit.
pub fn xa_mac_adt_sub_or_vals(rfpats: Val, vsym: Val, succ_vals: Val, stbl: Val, gid: Val, acc: Val) -> Val {
    if rfpats.is_none() {
        cons(acc, gid)
    } else {
        let fa = head(rfpats);
        let fr = xa_mac_adt_fields_eval(fa, vsym, 1, stbl, gid, None);
        let tst = head(fr);
        let gid1 = tail(fr);
        let br = xa_mac_adt_fields_bnds(fa, vsym, stbl, gid1);
        let bnds = head(br);
        let gid2 = tail(br);
        let bexpr = (if bnds.is_none() { succ_vals } else { vec![sym("let*"), bnds, succ_vals] });
        let nacc = (if al_eq(tst, true) { bexpr } else { vec![sym("if"), tst, bexpr, acc] });
        xa_mac_adt_sub_or_vals(tail(rfpats), vsym, succ_vals, stbl, gid2, nacc)
    }
}

/// Strips the temporary `__xa_flds` wrapper symbol from distributed ADT field-list disjuncts.
pub fn xa_mac_adt_sub_disj_args(fdisjs: Val, acc: Val) -> Val {
    if fdisjs.is_none() {
        reverse(acc)
    } else {
        xa_mac_adt_sub_disj_args(tail(fdisjs), cons(tail(head(fdisjs)), acc))
    }
}

/// Lowers one ADT variant sub-clause, routing variable-bearing field `or`-patterns through `xa-mac-or-bind-once`.
pub fn xa_mac_adt_sub_one(fargs: Val, hasg: Val, guard: Val, body: Val, vsym: Val, stbl: Val, gid: Val, next_acc: Val) -> Val {
    if (xa_mac_adt_fields_has_or_vars_p(fargs, stbl)).is_none() {
        xa_mac_adt_sub_one_flat(fargs, hasg, guard, body, vsym, stbl, gid, next_acc)
    } else {
        let fpat = cons(sym("__xa_flds"), fargs);
        let fdisjs = xa_mac_adt_sub_disj_args(xa_mac_pat_dist_ors(vec![fpat], None, 0), None);
        let vnames = reverse(xa_mac_avl_vals_stk(vec![xa_mac_pat_flat_vars_loop(fargs, true, stbl, None)], None));
        xa_mac_or_bind_once(fdisjs, vsym, true, vnames, hasg, guard, body, next_acc, stbl, gid, true)
    }
}

/// Bounded AST node counter. Walk each cdr spine directly and queue only nested pair heads.
pub fn xa_mac_count_nodes_spine(e: Val, stk: Val, cnt: Val, maxcnt: Val) -> Val {
    if (cnt > maxcnt) {
        cnt
    } else if (!pairp(e)) {
        xa_mac_count_nodes_lim(stk, (cnt + 1), maxcnt)
    } else if pairp(head(e)) {
        xa_mac_count_nodes_spine(tail(e), cons(head(e), stk), (cnt + 1), maxcnt)
    } else {
        xa_mac_count_nodes_spine(tail(e), stk, (cnt + 2), maxcnt)
    }
}

/// Bounded explicit-stack AST node counter used to short-circuit sandbox size checks.
pub fn xa_mac_count_nodes_lim(stk: Val, cnt: Val, maxcnt: Val) -> Val {
    if stk.is_none() {
        cnt
    } else if (cnt > maxcnt) {
        cnt
    } else {
        xa_mac_count_nodes_spine(head(stk), tail(stk), cnt, maxcnt)
    }
}

/// Enforces the sandbox expansion size limit (`__sbx_nodelim`) to block exponential macro-expansion bombs.
pub fn xa_mac_sbx_chk(expr: Val, stbl: Val) -> Val {
    let hit = xa_avl_get("__sbx_nodelim", stbl);
    if hit.is_none() {
        true
    } else {
        let lim = tail(hit);
        if (xa_mac_count_nodes_lim(vec![expr], 0, lim) > lim) {
            panic!("{}", "Sandbox error: expanded expression too large");
        } else {
            true
        }
    }
}

/// Right-folds multiple sub-clauses for the same ADT variant into a fallback chain ending at `elsebody`.
pub fn xa_mac_adt_subchain_loop(rsubs: Val, vsym: Val, stbl: Val, gid: Val, acc: Val) -> Val {
    if rsubs.is_none() {
        cons(acc, gid)
    } else {
        let sc = head(rsubs);
        let fargs = nth(0, sc);
        let hasg = nth(1, sc);
        let guard = nth(2, sc);
        let body = xa_mac_mk_progn(nth(3, sc));
        let sr = xa_mac_adt_sub_one(fargs, hasg, guard, body, vsym, stbl, gid, acc);
        let _chk = xa_mac_sbx_chk(head(sr), stbl);
        xa_mac_adt_subchain_loop(tail(rsubs), vsym, stbl, tail(sr), head(sr))
    }
}

/// Emits `case` jump-table arms per ADT variant with runtime arity-corruption guards and fast direct `let` bindings.
pub fn xa_mac_adt_build_arms(vmeta: Val, vcls: Val, vsym: Val, stbl: Val, elsebody: Val, gid: Val, arms: Val) -> Val {
    if vmeta.is_none() {
        cons(reverse(arms), gid)
    } else {
        let vent = head(vmeta);
        let vname = nth(0, vent);
        let tagk = nth(1, vent);
        let exp = xa_list_len(nth(2, vent));
        let subs = xa_mac_adt_collect_subs(vcls, vname, None);
        if subs.is_none() {
            xa_mac_adt_build_arms(tail(vmeta), vcls, vsym, stbl, elsebody, gid, arms)
        } else {
            let s0 = head(subs);
            if (tail(subs).is_none() &&
                (nth(1, s0)).is_none() &&
                al_truthy(&(xa_mac_adt_simple_fields_p(nth(0, s0), stbl)))) {
                let bnds = xa_mac_adt_build_bnds(nth(0, s0), vsym, 1, None);
                let bexpr = xa_mac_mk_progn(nth(3, s0));
                let armbody0 = (if bnds.is_none() { bexpr } else { vec![sym("let"), bnds, bexpr] });
                let armbody = vec![
                    sym("if"),
                    vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), vsym], (exp + 1)],
                    armbody0,
                    vec![sym("__xa_b_error"), "Match error: corrupted ADT arity"]
                ];
                let arm = vec![vec![tagk], armbody];
                xa_mac_adt_build_arms(tail(vmeta), vcls, vsym, stbl, elsebody, gid, cons(arm, arms))
            } else {
                let cr = xa_mac_adt_subchain_loop(reverse(subs), vsym, stbl, gid, elsebody);
                let armbody = vec![
                    sym("if"),
                    vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), vsym], (exp + 1)],
                    head(cr),
                    vec![sym("__xa_b_error"), "Match error: corrupted ADT arity"]
                ];
                let arm = vec![vec![tagk], armbody];
                xa_mac_adt_build_arms(tail(vmeta), vcls, vsym, stbl, elsebody, tail(cr), cons(arm, arms))
            }
        }
    }
}

/// Pushes `or`-pattern alternatives onto the duplicate-variable checker worklist, capping expansion at 64 branches.
pub fn xa_mac_pat_dup_push_or(args: Val, rem: Val, seen: Val, alts: Val, brcnt: Val) -> Val {
    if args.is_none() {
        cons(alts, brcnt)
    } else {
        let nb = (brcnt + 1);
        if (nb > 64) {
            panic!("{}", "Match error: pattern or-expansion limit exceeded");
        } else {
            xa_mac_pat_dup_push_or(tail(args), rem, seen, cons(cons(cons(head(args), rem), seen), alts), nb)
        }
    }
}

/// Explicit-stack checker verifying no match pattern binds the same variable twice along any `or` path.
pub fn xa_mac_pat_dup_loop(stk: Val, seen: Val, alts: Val, allow_adt: Val, stbl: Val, brcnt: Val, orsteps: Val, steps: Val) -> Val {
    if (steps > 65536) {
        panic!("{}", "Match pattern complexity limit exceeded");
    } else {
        let nsteps = (steps + 1);
        if stk.is_none() {
            if alts.is_none() {
                true
            } else {
                let nx = head(alts);
                xa_mac_pat_dup_loop(head(nx), tail(nx), tail(alts), allow_adt, stbl, brcnt, orsteps, nsteps)
            }
        } else {
            let p = head(stk);
            let rem = tail(stk);
            if al_truthy(&(if al_truthy(&(xa_mac_pat_is_var_p(p))) {
                if al_truthy(&(allow_adt)) {
                    (xa_sb_has_p(concat("__data_var:", string_downcase(p.to_string())), stbl)).is_none()
                } else {
                    true
                }
            } else {
                None
            })) {
                let nm = p.to_string();
                let low = string_downcase(nm);
                if (!(xa_sb_has_p(low, seen)).is_none()) {
                    panic!("{}", concat("Match error: duplicate pattern variable ", nm));
                } else {
                    xa_mac_pat_dup_loop(rem, xa_avl_put(low, true, seen), alts, allow_adt, stbl, brcnt, orsteps, nsteps)
                }
            } else if pairp(p).is_none() {
                xa_mac_pat_dup_loop(rem, seen, alts, allow_adt, stbl, brcnt, orsteps, nsteps)
            } else {
                let hd = head(p);
                if symbolp(hd).is_none() {
                    xa_mac_pat_dup_loop(rem, seen, alts, allow_adt, stbl, brcnt, orsteps, nsteps)
                } else {
                    let hn = string_downcase(hd.to_string());
                    if xa_proper_list_p(tail(p)).is_none() {
                        panic!("{}", (if (hn == "or") { "match: invalid or pattern" } else { "match: invalid pattern list" }));
                    } else if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                        xa_mac_pat_dup_loop(rem, seen, alts, allow_adt, stbl, brcnt, orsteps, nsteps)
                    } else if (hn == "or") {
                        let nos = (orsteps + 1);
                        if (nos > 512) {
                            panic!("{}", "Match error: pattern or-expansion limit exceeded");
                        } else if tail(p).is_none() {
                            xa_mac_pat_dup_loop(rem, seen, alts, allow_adt, stbl, brcnt, nos, nsteps)
                        } else {
                            let pr = xa_mac_pat_dup_push_or(tail(tail(p)), rem, seen, alts, brcnt);
                            xa_mac_pat_dup_loop(cons(head(tail(p)), rem), seen, head(pr), allow_adt, stbl, tail(pr), nos, nsteps)
                        }
                    } else {
                        xa_mac_pat_dup_loop(xa_rev_prepend(tail(p), rem), seen, alts, allow_adt, stbl, brcnt, orsteps, nsteps)
                    }
                }
            }
        }
    }
}

/// Enforces duplicate-variable and `or`-variable-consistency invariants across every clause of a `match`.
pub fn xa_mac_check_clause_dups(scls: Val, allow_adt: Val, stbl: Val) -> Val {
    if scls.is_none() {
        true
    } else {
        let cl = head(scls);
        let _ok = if pairp(cl) {
            xa_mac_pat_dup_loop(vec![head(cl)], None, None, allow_adt, stbl, 1, 0, 0)
        } else {
            true
        };
        let _orok = (if pairp(cl) { xa_mac_check_or_vars_pat(head(cl), allow_adt, stbl) } else { true });
        xa_mac_check_clause_dups(tail(scls), allow_adt, stbl)
    }
}

/// Tests whether an ADT `or`-pattern spans more than one variant, disabling single-variant `case` grouping.
pub fn xa_mac_adt_or_multi_p(alts: Val, seen: Val) -> Val {
    if alts.is_none() {
        None
    } else {
        let p = head(alts);
        if (pairp(p) && symbolp(head(p))) {
            let hn = string_downcase(head(p).to_string());
            if (hn == "or") {
                xa_mac_adt_or_multi_p(xa_append_fast(tail(p), tail(alts)), seen)
            } else if seen.is_none() {
                xa_mac_adt_or_multi_p(tail(alts), hn)
            } else if (hn == seen) {
                xa_mac_adt_or_multi_p(tail(alts), seen)
            } else {
                true
            }
        } else if symbolp(p) {
            let sn = string_downcase(p.to_string());
            if seen.is_none() {
                xa_mac_adt_or_multi_p(tail(alts), sn)
            } else if (sn == seen) {
                xa_mac_adt_or_multi_p(tail(alts), seen)
            } else {
                true
            }
        } else {
            true
        }
    }
}

/// Forces sequential lowering when grouping an OR arm by tag could change its guard or alternative order.
pub fn xa_mac_adt_needs_sequential_or_p(vcls: Val, stbl: Val) -> Val {
    if vcls.is_none() {
        None
    } else {
        let pat = nth(0, head(vcls));
        if (pairp(pat) && symbolp(head(pat)) && (string_downcase(head(pat).to_string()) == "or")) {
            if (al_truthy(&(nth(1, head(vcls)))) || al_truthy(&(xa_mac_adt_or_multi_p(tail(pat), None)))) {
                true
            } else {
                xa_mac_adt_needs_sequential_or_p(tail(vcls), stbl)
            }
        } else {
            xa_mac_adt_needs_sequential_or_p(tail(vcls), stbl)
        }
    }
}

/// Counts unquoted occurrences of a placeholder symbol to check whether `case` arms fall back to the `else` expression.
pub fn xa_mac_count_sym_loop(stk: Val, target: Val, cnt: Val) -> Val {
    if stk.is_none() {
        cnt
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if al_eq(e, target) {
            xa_mac_count_sym_loop(rem, target, (cnt + 1))
        } else if pairp(e) {
            let hd = head(e);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "quote") || (hd.to_string() == "__xa_vec_lit"))) {
                xa_mac_count_sym_loop(rem, target, cnt)
            } else {
                xa_mac_count_sym_loop(cons(head(e), cons(tail(e), rem)), target, cnt)
            }
        } else {
            xa_mac_count_sym_loop(rem, target, cnt)
        }
    }
}

/// Explicit-stack rewriter substituting the `else` placeholder symbol inside generated ADT `case` arms.
pub fn xa_mac_subst_sym_eval(expr: Val, target: Val, rep: Val, kstk: Val) -> Val {
    if al_eq(expr, target) {
        xa_mac_subst_sym_cont(rep, target, rep, kstk)
    } else if pairp(expr) {
        let hd = head(expr);
        if (symbolp(hd) &&
            ((string_downcase(hd.to_string()) == "quote") || (hd.to_string() == "__xa_vec_lit"))) {
            xa_mac_subst_sym_cont(expr, target, rep, kstk)
        } else {
            xa_mac_subst_sym_eval(hd, target, rep, cons(vec![0, tail(expr)], kstk))
        }
    } else {
        xa_mac_subst_sym_cont(expr, target, rep, kstk)
    }
}

/// Continuation step of `xa-mac-subst-sym-eval` rebuilding cons cells bottom-up.
pub fn xa_mac_subst_sym_cont(val: Val, target: Val, rep: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        if (head(fr) == 0) {
            xa_mac_subst_sym_eval(nth(1, fr), target, rep, cons(vec![1, val], rem))
        } else {
            xa_mac_subst_sym_cont(cons(nth(1, fr), val), target, rep, rem)
        }
    }
}

/// Main `match` macro expander: validates patterns, checks ADT exhaustiveness, and emits a tag `case` table
/// or `if` chain.
pub fn xa_mac_expand_match(scrut: Val, clauses: Val, stbl: Val, gid: Val) -> Val {
    let scls0 = xa_mac_split_all_clauses(clauses, None);
    let adt = xa_mac_adt_detect(clauses, stbl);
    let allow_adt = (if (!adt.is_none()) { true } else { xa_mac_has_any_adt_p(clauses, stbl) });
    let _dup = xa_mac_check_clause_dups(scls0, allow_adt, stbl);
    let gp = xa_mac_gensym(gid);
    let vsym = head(gp);
    let gid1 = tail(gp);
    let res = if adt.is_none() {
        {
            let cr = xa_mac_match_scls_loop(reverse(scls0), vsym, allow_adt, stbl, gid1, None);
            cons(vec![sym("let"), vec![vec![vsym, scrut]], head(cr)], tail(cr))
        }
    } else {
        {
            let tname = head(adt);
            let vmeta = nth(1, adt);
            let scls = xa_mac_adt_norm_scls(scls0, None);
            let vres = xa_mac_adt_validate_scls(scls, tname, stbl, None, None, None, None, true);
            let seen = nth(0, vres);
            let haswild = nth(1, vres);
            let canjtbl = nth(2, vres);
            let targs = xa_mac_scrut_targs(scrut, tname, stbl);
            let _ok = if haswild.is_none() {
                xa_mac_adt_check_exhaust(vmeta, seen, tname, scls, targs, stbl)
            } else {
                true
            };
            let sp = (if al_truthy(&(canjtbl)) { xa_mac_adt_split_wilds(scls, stbl, None) } else { None });
            if (canjtbl.is_none() || al_truthy(&(xa_mac_adt_needs_sequential_or_p(head(sp), stbl)))) {
                let cr = xa_mac_match_scls_loop(reverse(scls), vsym, true, stbl, gid1, (if al_truthy(&(haswild)) { None } else { vec![sym("__xa_b_error"), "Match failure"] }));
                cons(vec![sym("let"), vec![vec![vsym, scrut]], head(cr)], tail(cr))
            } else {
                let vcls = head(sp);
                let wcls = tail(sp);
                let egp = xa_mac_gensym(gid1);
                let esym = head(egp);
                let ar = xa_mac_adt_build_arms(vmeta, vcls, vsym, stbl, esym, tail(egp), None);
                let scnt = xa_mac_count_sym_loop(vec![head(ar)], esym, 0);
                if ((scnt > 0) && (!wcls.is_none())) {
                    let cr = xa_mac_match_scls_loop(reverse(scls), vsym, true, stbl, tail(egp), (if al_truthy(&(haswild)) { None } else { vec![sym("__xa_b_error"), "Match failure"] }));
                    cons(vec![sym("let"), vec![vec![vsym, scrut]], head(cr)], tail(cr))
                } else {
                    let er = if wcls.is_none() {
                        cons(vec![sym("__xa_b_error"), "Match failure"], tail(ar))
                    } else {
                        xa_mac_match_scls_loop(reverse(wcls), vsym, true, stbl, tail(ar), (if al_truthy(&(haswild)) { None } else { vec![sym("__xa_b_error"), "Match failure"] }))
                    };
                    let elsebody = head(er);
                    let arms2 = (if (scnt == 0) { head(ar) } else { xa_mac_subst_sym_eval(head(ar), esym, elsebody, None) });
                    let tagexpr = vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("__xa_b_vecp"), vsym],
                            vec![sym("__xa_b_fx>="), vec![sym("__xa_b_vec-len"), vsym], 1]
                        ],
                        vec![sym("__xa_b_vec-ref"), vsym, 0],
                        -1
                    ];
                    let caseexpr = cons(sym("case"), cons(tagexpr, xa_append_fast(arms2, vec![vec![sym("else"), elsebody]])));
                    cons(vec![sym("let"), vec![vec![vsym, scrut]], caseexpr], tail(er))
                }
            }
        }
    };
    let _chk = xa_mac_sbx_chk(head(res), stbl);
    res
}

/// Explicit-stack continuation helper recursively macro-expanding every element of a list.
pub fn xa_mac_rw_list(xs: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if xs.is_none() {
        xa_mac_rw_cont(None, kstk, stbl, gid)
    } else {
        xa_mac_rw_eval(head(xs), cons(vec![0, None, tail(xs)], kstk), stbl, gid)
    }
}

/// Explicit-stack continuation helper macro-expanding `case` clause bodies while leaving key datums intact.
pub fn xa_mac_rw_clauses(cls: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if cls.is_none() {
        xa_mac_rw_cont(None, kstk, stbl, gid)
    } else {
        let cl0 = head(cls);
        xa_mac_rw_list(tail(cl0), cons(vec![4, None, tail(cls), head(cl0)], kstk), stbl, gid)
    }
}

/// Validates a typed `let`/`let*` binder `((x T) init)` and returns `(unique-base . raw-type)` so macro
/// expansion preserves the declared type for `xa-gtyp-*` checking.
pub fn xa_mac_rw_bnd_type_in(b: Val, stbl: Val) -> Val {
    if (pairp(b) && pairp(head(b))) {
        let lhs = head(b);
        if (symbolp(head(lhs)).is_none() || pairp(tail(lhs)).is_none() || (!tail(tail(lhs)).is_none())) {
            panic!("{}", "Invalid typed binding in let/let*");
        } else {
            let rawt = nth(1, lhs);
            let _vchk = xa_chk_not_values_type(rawt);
            let fntp = if stbl.is_none() {
                None
            } else {
                {
                    let h = xa_avl_get("__fn_tparams", stbl);
                    if h.is_none() {
                        None
                    } else {
                        tail(h)
                    }
                }
            };
            let _chk = xa_norm_type_val_in(rawt, stbl, None, fntp, true);
            let utyp = (if al_truthy(&(xa_type_is_unique_p(rawt))) { xa_type_unique_base(rawt) } else { None });
            cons(utyp, rawt)
        }
    } else {
        None
    }
}

/// Validates a typed `let`/`let*` binder `((x T) init)` and returns the base container name when `T` is `!T`.
pub fn xa_mac_rw_bnd_unique_in(b: Val, stbl: Val) -> Val {
    let ti = xa_mac_rw_bnd_type_in(b, stbl);
    if ti.is_none() {
        None
    } else {
        head(ti)
    }
}

/// Explicit-stack macro rewriter for `let`/`let*` that strips/checks binder types and tags `!T` bindings
/// with `__xa_uniq`.
pub fn xa_mac_rw_let(hd: Val, args: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    if bnds.is_none() {
        xa_mac_rw_list(body, cons(vec![1, vec![hd, None]], kstk), stbl, gid)
    } else {
        let b0 = head(bnds);
        xa_mac_rw_eval(nth(1, b0), cons(vec![2, hd, None, tail(bnds), body, xa_mac_bnd_var(b0), xa_mac_rw_bnd_type_in(b0, stbl)], kstk), stbl, gid)
    }
}

/// Explicit-stack macro rewriter expanding all test and body expressions of a `cond` form.
pub fn xa_mac_rw_cond(hd: Val, args: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if args.is_none() {
        xa_mac_rw_cont(vec![hd], kstk, stbl, gid)
    } else {
        let k1 = cons(vec![1, vec![hd]], kstk);
        xa_mac_rw_list(head(args), cons(vec![3, None, tail(args)], k1), stbl, gid)
    }
}

/// Parses `recv-match` clauses (patterns, `:when` guards, and final `((:after ms) ...)` timeout) with syntax checks.
pub fn xa_mac_parse_recv_raw(clauses: Val, seen_after: Val, pcls: Val, after_spec: Val) -> Val {
    if clauses.is_none() {
        if (pcls.is_none() && seen_after.is_none()) {
            panic!("{}", "recv-match: expected at least one clause");
        } else {
            vec![reverse(pcls), seen_after, after_spec]
        }
    } else if pairp(clauses).is_none() {
        panic!("{}", "Malformed recv-match: improper argument list");
    } else {
        let cl = head(clauses);
        if (pairp(cl).is_none() || xa_proper_list_p(cl).is_none()) {
            panic!("{}", "recv-match: invalid clause");
        } else if al_truthy(&(seen_after)) {
            panic!("{}", "recv-match: :after clause must be last");
        } else {
            let c0 = head(cl);
            if (symbolp(c0) && (string_downcase(c0.to_string()) == ":after")) {
                panic!("{}", "recv-match: :after clause must be ((:after timeout-ms) body...)");
            } else if (pairp(c0) && symbolp(head(c0)) && (string_downcase(head(c0).to_string()) == ":after")) {
                if (pairp(tail(c0)).is_none() || (!tail(tail(c0)).is_none())) {
                    panic!("{}", "recv-match: :after expects 1 timeout expression");
                } else {
                    xa_mac_parse_recv_raw(tail(clauses), true, pcls, cons(nth(1, c0), tail(cl)))
                }
            } else {
                let crest = tail(cl);
                if (pairp(crest) && symbolp(head(crest)) && (string_downcase(head(crest).to_string()) == ":when")) {
                    if pairp(tail(crest)).is_none() {
                        panic!("{}", "recv-match: :when expects guard expression");
                    } else {
                        let item = vec![xa_mac_norm_top_else(c0), true, nth(1, crest), tail(tail(crest))];
                        xa_mac_parse_recv_raw(tail(clauses), None, cons(item, pcls), after_spec)
                    }
                } else {
                    let item = vec![xa_mac_norm_top_else(c0), None, true, crest];
                    xa_mac_parse_recv_raw(tail(clauses), None, cons(item, pcls), after_spec)
                }
            }
        }
    }
}

/// Encodes parsed `recv-match` clauses as pseudo-clauses so `xa-mac-rw-clauses` expands guards and bodies uniformly.
pub fn xa_mac_recv_to_clauses_loop(pcls: Val, acc: Val) -> Val {
    if pcls.is_none() {
        reverse(acc)
    } else {
        let cl = head(pcls);
        let enc = cons(vec![head(cl), nth(1, cl)], cons(nth(2, cl), nth(3, cl)));
        xa_mac_recv_to_clauses_loop(tail(pcls), cons(enc, acc))
    }
}

/// Appends any `:after` timeout arm under `__xa_after_tag` onto the encoded `recv-match` clause list.
pub fn xa_mac_recv_to_clauses(parsed: Val) -> Val {
    let base = xa_mac_recv_to_clauses_loop(head(parsed), None);
    if al_truthy(&(nth(1, parsed))) {
        xa_append_fast(base, vec![cons(vec![sym("__xa_after_tag")], nth(2, parsed))])
    } else {
        base
    }
}

/// Scans `recv-match` pattern heads for ADT variants to enable ADT pattern matching on mailbox messages.
pub fn xa_mac_adt_detect_recv(pcls: Val, stbl: Val) -> Val {
    if pcls.is_none() {
        None
    } else {
        let cl = head(pcls);
        let hit = xa_mac_adt_detect_pat(vec![head(head(cl))], stbl);
        if hit.is_none() {
            xa_mac_adt_detect_recv(tail(pcls), stbl)
        } else {
            hit
        }
    }
}

/// Separates expanded `recv-match` pattern clauses from the optional `__xa_after_tag` timeout arm.
pub fn xa_mac_recv_split_after(rws: Val, pacc: Val) -> Val {
    if rws.is_none() {
        vec![reverse(pacc), None, None]
    } else {
        let cl = head(rws);
        if (head(head(cl)) == sym("__xa_after_tag")) {
            vec![reverse(pacc), true, tail(cl)]
        } else {
            xa_mac_recv_split_after(tail(rws), cons(cl, pacc))
        }
    }
}

/// Emits the AST loop restoring skipped message envelopes to the actor stash in original arrival order.
pub fn xa_mac_recv_stash_expr(qsym: Val, sksym: Val) -> Val {
    vec![
        sym("progn"),
        vec![
            sym("__xa_while"),
            vec![sym("__xa_b_pairp"), sksym],
            vec![
                sym("progn"),
                vec![sym("__xa_setq"), qsym, vec![sym("__xa_b_cons"), vec![sym("__xa_b_car"), sksym], qsym]],
                vec![sym("__xa_setq"), sksym, vec![sym("__xa_b_cdr"), sksym]]
            ]
        ],
        vec![sym("__xa_recv_stash_put"), qsym]
    ]
}

/// Wraps a `recv-match` `:when` guard: installs the skipped, peeked and remaining stash envelopes in `TLS[65480]` FIFO
/// order (enveloping an MPSC message once), then reconciles the post-guard stash purely by envelope identity. The
/// installed view is cached in the view symbol (rsyms 10) and reused while it stays exact (skipping a message keeps
/// its content), so a scan of N messages whose guards all run builds the view once instead of N times.
pub fn xa_mac_recv_guard_wrap(rguard: Val, rsyms: Val, gid: Val) -> Val {
    let mgsym = nth(0, rsyms);
    let qsym = nth(1, rsyms);
    let sksym = nth(2, rsyms);
    let stlsym = nth(5, rsyms);
    let q0oksym = nth(7, rsyms);
    let mesym = nth(9, rsyms);
    let vwsym = nth(10, rsyms);
    let g0 = xa_mac_gensym(gid);
    let accsym = head(g0);
    let g1 = xa_mac_gensym(tail(g0));
    let tmpsym = head(g1);
    let g2 = xa_mac_gensym(tail(g1));
    let savedsym = head(g2);
    let g3 = xa_mac_gensym(tail(g2));
    let gvsym = head(g3);
    let g4 = xa_mac_gensym(tail(g3));
    let postsym = head(g4);
    let g5 = xa_mac_gensym(tail(g4));
    let sfsym = head(g5);
    let g6 = xa_mac_gensym(tail(g5));
    let cursym = head(g6);
    let g7 = xa_mac_gensym(tail(g6));
    let nsksym = head(g7);
    let build_saved = vec![
        sym("let"),
        vec![vec![accsym, vec![sym("__xa_b_cons"), mesym, qsym]], vec![tmpsym, sksym]],
        vec![
            sym("__xa_while"),
            vec![sym("__xa_b_pairp"), tmpsym],
            vec![
                sym("progn"),
                vec![sym("__xa_setq"), accsym, vec![sym("__xa_b_cons"), vec![sym("__xa_b_car"), tmpsym], accsym]],
                vec![sym("__xa_setq"), tmpsym, vec![sym("__xa_b_cdr"), tmpsym]]
            ]
        ],
        accsym
    ];
    let reconcile = vec![
        sym("let"),
        vec![vec![sfsym, savedsym], vec![cursym, postsym], vec![nsksym, None]],
        vec![sym("__xa_setq"), q0oksym, None],
        vec![sym("__xa_setq"), vwsym, None],
        vec![
            sym("__xa_while"),
            vec![
                sym("and"),
                vec![sym("__xa_b_pairp"), cursym],
                vec![sym("__xa_b_not"), vec![sym("__xa_b_eq"), vec![sym("__xa_b_car"), sfsym], mesym]]
            ],
            vec![
                sym("if"),
                vec![sym("__xa_b_eq"), vec![sym("__xa_b_car"), cursym], vec![sym("__xa_b_car"), sfsym]],
                vec![
                    sym("progn"),
                    vec![sym("__xa_setq"), nsksym, vec![sym("__xa_b_cons"), vec![sym("__xa_b_car"), cursym], nsksym]],
                    vec![sym("__xa_setq"), cursym, vec![sym("__xa_b_cdr"), cursym]],
                    vec![sym("__xa_setq"), sfsym, vec![sym("__xa_b_cdr"), sfsym]]
                ],
                vec![sym("__xa_setq"), sfsym, vec![sym("__xa_b_cdr"), sfsym]]
            ]
        ],
        vec![sym("__xa_setq"), sksym, nsksym],
        vec![
            sym("if"),
            vec![
                sym("and"),
                vec![sym("__xa_b_pairp"), cursym],
                vec![sym("__xa_b_eq"), vec![sym("__xa_b_car"), cursym], mesym]
            ],
            vec![sym("__xa_setq"), qsym, vec![sym("__xa_b_cdr"), cursym]],
            vec![sym("progn"), vec![sym("__xa_setq"), stlsym, true], vec![sym("__xa_setq"), qsym, cursym]]
        ]
    ];
    let wrapped = vec![
        sym("progn"),
        vec![sym("if"), mesym, None, vec![sym("__xa_setq"), mesym, vec![sym("__xa_b_cons"), mgsym, None]]],
        vec![
            sym("let"),
            vec![
                vec![
                    savedsym,
                    vec![sym("progn"), vec![sym("if"), vwsym, None, vec![sym("__xa_setq"), vwsym, build_saved]], vwsym]
                ]
            ],
            vec![sym("__xa_recv_stash_put"), savedsym],
            vec![
                sym("let"),
                vec![vec![gvsym, rguard]],
                vec![
                    sym("let"),
                    vec![vec![postsym, vec![sym("__xa_recv_stash_take")]]],
                    vec![sym("if"), vec![sym("__xa_b_eq"), postsym, savedsym], None, reconcile]
                ],
                gvsym
            ]
        ]
    ];
    cons(wrapped, tail(g7))
}

/// Checks whether any parsed `recv-match` pattern clause carries a `:when` guard.
pub fn xa_mac_recv_has_guard_p(pcls: Val) -> Val {
    if pcls.is_none() {
        None
    } else if al_truthy(&(nth(1, head(head(pcls))))) {
        true
    } else {
        xa_mac_recv_has_guard_p(tail(pcls))
    }
}

/// Returns list of pattern variable symbols for a `recv-match` pattern.
pub fn xa_mac_recv_pvars(pat: Val, allow_adt: Val, stbl: Val) -> Val {
    xa_mac_strs_to_syms(reverse(xa_mac_avl_vals_stk(vec![xa_mac_pat_flat_vars_loop(vec![pat], allow_adt, stbl, None)], None)), None)
}

/// Generates gensym capture temporaries for each pattern variable.
pub fn xa_mac_recv_gen_caps(pvars: Val, gid: Val, acc: Val) -> Val {
    if pvars.is_none() {
        cons(reverse(acc), gid)
    } else {
        let g = xa_mac_gensym(gid);
        xa_mac_recv_gen_caps(tail(pvars), tail(g), cons(head(g), acc))
    }
}

/// Builds `__xa_setq` capture chain copying pattern variables into their capture temps.
pub fn xa_mac_recv_cap_setqs(pvars: Val, caps: Val, acc: Val) -> Val {
    if pvars.is_none() {
        reverse(acc)
    } else {
        xa_mac_recv_cap_setqs(tail(pvars), tail(caps), cons(vec![sym("__xa_setq"), head(caps), head(pvars)], acc))
    }
}

/// Accumulates `(cap nil)` let-bindings for capture temporaries.
pub fn xa_mac_recv_acc_capbnds(caps: Val, acc: Val) -> Val {
    if caps.is_none() {
        acc
    } else {
        xa_mac_recv_acc_capbnds(tail(caps), cons(vec![head(caps), None], acc))
    }
}

/// Zips pattern variable symbols and capture temps into `((v1 cap1) ...)` let-bindings.
pub fn xa_mac_recv_zip_bnds(pvars: Val, caps: Val, acc: Val) -> Val {
    if pvars.is_none() {
        reverse(acc)
    } else {
        xa_mac_recv_zip_bnds(tail(pvars), tail(caps), cons(vec![head(pvars), head(caps)], acc))
    }
}

/// Wraps a clause body in a `let` rebinding pattern variables from their capture temporaries.
pub fn xa_mac_recv_rebind_body(pvars: Val, caps: Val, bexpr: Val) -> Val {
    if pvars.is_none() {
        bexpr
    } else {
        vec![sym("let"), xa_mac_recv_zip_bnds(pvars, caps, None), bexpr]
    }
}

/// Tail-recursively folds reversed dispatch entries into an `if`-chain dispatching on `armsym`.
pub fn xa_mac_recv_build_dispatch_loop(rdinfo: Val, armsym: Val, acc: Val) -> Val {
    if rdinfo.is_none() {
        acc
    } else {
        let entry = head(rdinfo);
        let aidx = head(entry);
        let pvars = nth(1, entry);
        let caps = nth(2, entry);
        let bexpr = nth(3, entry);
        let rbody = xa_mac_recv_rebind_body(pvars, caps, bexpr);
        xa_mac_recv_build_dispatch_loop(tail(rdinfo), armsym, vec![sym("if"), vec![sym("__xa_b_eq"), armsym, aidx], rbody, acc])
    }
}

/// Builds an `if`-chain dispatching on `armsym` to evaluate each clause body in tail position.
/// When `has-fb` is nil, the last arm becomes the unconditional else branch (no dead-nil residual).
pub fn xa_mac_recv_build_dispatch(dinfo: Val, armsym: Val, has_fb: Val, fallback: Val) -> Val {
    if dinfo.is_none() {
        fallback
    } else {
        let rd = reverse(dinfo);
        if al_truthy(&(has_fb)) {
            xa_mac_recv_build_dispatch_loop(rd, armsym, fallback)
        } else {
            let last_e = head(rd);
            let last_body = xa_mac_recv_rebind_body(nth(1, last_e), nth(2, last_e), nth(3, last_e));
            xa_mac_recv_build_dispatch_loop(tail(rd), armsym, last_body)
        }
    }
}

/// Compiles `recv-match` arms with TCO: pattern tests capture variables and set an arm index inside the loop,
/// then clause bodies execute in tail position after the loop via dispatch on the arm index.
pub fn xa_mac_recv_clauses_loop(rcls: Val, rsyms: Val, any_g: Val, allow_adt: Val, stbl: Val, gid: Val, acc: Val, aidx: Val, dacc: Val, capbnds: Val) -> Val {
    if rcls.is_none() {
        let mexpr = (if acc.is_none() { None } else { (if tail(acc).is_none() { head(acc) } else { cons(sym("or"), acc) }) });
        vec![mexpr, gid, reverse(dacc), reverse(capbnds)]
    } else {
        let mgsym = nth(0, rsyms);
        let qsym = nth(1, rsyms);
        let sksym = nth(2, rsyms);
        let rssym = nth(3, rsyms);
        let dnsym = nth(4, rsyms);
        let stlsym = nth(5, rsyms);
        let q0sym = nth(6, rsyms);
        let q0oksym = nth(7, rsyms);
        let fromqsym = nth(8, rsyms);
        let cl = head(rcls);
        let hdr = head(cl);
        let pat = head(hdr);
        let hasg = nth(1, hdr);
        let rguard0 = head(tail(cl));
        let rbody = tail(tail(cl));
        let _dup = xa_mac_pat_dup_loop(vec![pat], None, None, allow_adt, stbl, 1, 0, 0);
        let _orok = xa_mac_check_or_vars_pat(pat, allow_adt, stbl);
        let bexpr0 = xa_mac_mk_progn(rbody);
        let pvars = xa_mac_recv_pvars(pat, allow_adt, stbl);
        let gc = xa_mac_recv_gen_caps(pvars, gid, None);
        let caps = head(gc);
        let gid1 = tail(gc);
        let cap_setqs = xa_mac_recv_cap_setqs(pvars, caps, None);
        let act = cons(
            sym("progn"),
            cons(
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("__xa_b_not"), fromqsym], q0oksym],
                    vec![sym("__xa_recv_stash_put"), q0sym],
                    xa_mac_recv_stash_expr(qsym, sksym)
                ],
                xa_append_fast(
                    cap_setqs,
                    vec![vec![sym("__xa_setq"), rssym, aidx], vec![sym("__xa_setq"), dnsym, true], true]
                )
            )
        );
        let gw = if al_truthy(&(hasg)) {
            xa_mac_recv_guard_wrap(rguard0, rsyms, gid1)
        } else {
            cons(rguard0, gid1)
        };
        let mr = xa_mac_match_clause_one(pat, hasg, head(gw), act, mgsym, allow_adt, stbl, tail(gw), None);
        let cl_expr = (if al_truthy(&(any_g)) { vec![sym("if"), stlsym, None, head(mr)] } else { head(mr) });
        let dentry = vec![aidx, pvars, caps, bexpr0];
        let new_capbnds = xa_mac_recv_acc_capbnds(caps, capbnds);
        xa_mac_recv_clauses_loop(tail(rcls), rsyms, any_g, allow_adt, stbl, tail(mr), cons(cl_expr, acc), (aidx + 1), cons(dentry, dacc), new_capbnds)
    }
}

/// Emits the guarded `recv-match` mailbox drain run after each blocking pull: it invalidates the cached guard view and
/// moves up to 64 + (messages drained so far) further already-queued messages into the scan queue as envelopes, so the
/// view is rebuilt once per batch rather than once per message. Draining stops at an empty mailbox (never blocks).
pub fn xa_mac_recv_drain_exprs(qsym: Val, q0oksym: Val, vwsym: Val, dtsym: Val, dasym: Val, dcsym: Val, dmsym: Val, dgsym: Val) -> Val {
    vec![
        vec![sym("__xa_setq"), vwsym, None],
        vec![
            sym("let"),
            vec![vec![dasym, None], vec![dcsym, 0], vec![dmsym, true]],
            vec![
                sym("__xa_while"),
                dmsym,
                vec![
                    sym("if"),
                    vec![sym("__xa_b_fx<"), dcsym, vec![sym("__xa_b_fx+"), dtsym, 64]],
                    vec![
                        sym("let"),
                        vec![vec![dgsym, vec![sym("__xa_recv_mbox_raw"), 0]]],
                        vec![
                            sym("if"),
                            vec![sym("__xa_b_null"), dgsym],
                            vec![sym("__xa_setq"), dmsym, None],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("__xa_setq"),
                                    dasym,
                                    vec![sym("__xa_b_cons"), vec![sym("__xa_b_cons"), vec![sym("__xa_b_cdr"), dgsym], None], dasym]
                                ],
                                vec![sym("__xa_setq"), dcsym, vec![sym("__xa_b_fx+"), dcsym, 1]]
                            ]
                        ]
                    ],
                    vec![sym("__xa_setq"), dmsym, None]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("__xa_b_null"), dasym],
                None,
                vec![
                    sym("progn"),
                    vec![sym("__xa_setq"), qsym, vec![sym("__xa_b_reverse"), dasym]],
                    vec![sym("__xa_setq"), q0oksym, None],
                    vec![sym("__xa_setq"), dtsym, vec![sym("__xa_b_fx+"), dtsym, dcsym]]
                ]
            ]
        ]
    ]
}

/// Lowers `recv-match` into an actor mailbox-scanning `__xa_while` loop with TCO: clause bodies execute in tail
/// position after the loop via arm-index dispatch, enabling self-recursive actor loops without stack overflow.
pub fn xa_mac_expand_recv_match(rws: Val, stbl: Val, gid: Val) -> Val {
    let sp = xa_mac_recv_split_after(rws, None);
    let pcls = head(sp);
    let hasafter = nth(1, sp);
    let aspec = nth(2, sp);
    let any_g = xa_mac_recv_has_guard_p(pcls);
    let allow_adt = if (!(xa_mac_adt_detect_recv(pcls, stbl)).is_none()) {
        true
    } else {
        xa_mac_has_any_adt_recv(pcls, stbl)
    };
    let g0 = xa_mac_gensym(gid);
    let dlsym = head(g0);
    let g1 = xa_mac_gensym(tail(g0));
    let q0sym = head(g1);
    let g2 = xa_mac_gensym(tail(g1));
    let qsym = head(g2);
    let g3 = xa_mac_gensym(tail(g2));
    let q0oksym = head(g3);
    let g4 = xa_mac_gensym(tail(g3));
    let fromqsym = head(g4);
    let g5 = xa_mac_gensym(tail(g4));
    let sksym = head(g5);
    let g6 = xa_mac_gensym(tail(g5));
    let rssym = head(g6);
    let g7 = xa_mac_gensym(tail(g6));
    let dnsym = head(g7);
    let g8 = xa_mac_gensym(tail(g7));
    let hvsym = head(g8);
    let g9 = xa_mac_gensym(tail(g8));
    let mgsym = head(g9);
    let g10 = xa_mac_gensym(tail(g9));
    let gotsym = head(g10);
    let g11 = xa_mac_gensym(tail(g10));
    let stlsym = head(g11);
    let g12 = xa_mac_gensym(tail(g11));
    let mesym = head(g12);
    let g13 = (if al_truthy(&(any_g)) { xa_mac_gensym(tail(g12)) } else { g12 });
    let vwsym = (if al_truthy(&(any_g)) { head(g13) } else { None });
    let rsyms = vec![mgsym, qsym, sksym, rssym, dnsym, stlsym, q0sym, q0oksym, fromqsym, mesym, vwsym];
    let cr = xa_mac_recv_clauses_loop(reverse(pcls), rsyms, any_g, allow_adt, stbl, tail(g13), None, 1, None, None);
    let match_expr = head(cr);
    let gd0 = (if al_truthy(&(any_g)) { xa_mac_gensym(nth(1, cr)) } else { None });
    let dtsym = (if al_truthy(&(any_g)) { head(gd0) } else { None });
    let gd1 = (if al_truthy(&(any_g)) { xa_mac_gensym(tail(gd0)) } else { None });
    let dasym = (if al_truthy(&(any_g)) { head(gd1) } else { None });
    let gd2 = (if al_truthy(&(any_g)) { xa_mac_gensym(tail(gd1)) } else { None });
    let dcsym = (if al_truthy(&(any_g)) { head(gd2) } else { None });
    let gd3 = (if al_truthy(&(any_g)) { xa_mac_gensym(tail(gd2)) } else { None });
    let dmsym = (if al_truthy(&(any_g)) { head(gd3) } else { None });
    let gd4 = (if al_truthy(&(any_g)) { xa_mac_gensym(tail(gd3)) } else { None });
    let dgsym = (if al_truthy(&(any_g)) { head(gd4) } else { None });
    let gid_f = (if al_truthy(&(any_g)) { tail(gd4) } else { nth(1, cr) });
    let dispatch_info = nth(2, cr);
    let capture_bnds = nth(3, cr);
    let ams = (if al_truthy(&(hasafter)) { head(aspec) } else { None });
    let abody = (if al_truthy(&(hasafter)) { xa_mac_mk_progn(tail(aspec)) } else { None });
    let after_fallback = (if al_truthy(&(hasafter)) { abody } else { None });
    let dispatch = xa_mac_recv_build_dispatch(dispatch_info, rssym, hasafter, after_fallback);
    let to_act = vec![
        sym("progn"),
        vec![
            sym("__xa_recv_stash_put"),
            vec![
                sym("if"),
                q0oksym,
                q0sym,
                vec![sym("if"), vec![sym("__xa_b_null"), sksym], None, vec![sym("__xa_b_reverse"), sksym]]
            ]
        ],
        vec![sym("__xa_setq"), rssym, 0],
        vec![sym("__xa_setq"), hvsym, None],
        vec![sym("__xa_setq"), dnsym, true]
    ];
    let pop_or_wait = vec![
        sym("if"),
        vec![sym("__xa_b_pairp"), qsym],
        vec![
            sym("progn"),
            vec![sym("__xa_setq"), mesym, vec![sym("__xa_b_car"), qsym]],
            vec![sym("__xa_setq"), mgsym, vec![sym("__xa_b_car"), mesym]],
            vec![sym("__xa_setq"), qsym, vec![sym("__xa_b_cdr"), qsym]],
            vec![sym("__xa_setq"), fromqsym, true],
            vec![sym("__xa_setq"), stlsym, None],
            vec![sym("__xa_setq"), hvsym, true]
        ],
        vec![
            sym("let"),
            vec![vec![gotsym, vec![sym("__xa_recv_mbox_raw"), dlsym]]],
            vec![
                sym("if"),
                vec![sym("__xa_b_null"), gotsym],
                to_act,
                xa_append_fast(
                    vec![
                        sym("progn"),
                        vec![sym("__xa_setq"), mgsym, vec![sym("__xa_b_cdr"), gotsym]],
                        vec![sym("__xa_setq"), mesym, None],
                        vec![sym("__xa_setq"), fromqsym, None],
                        vec![sym("__xa_setq"), stlsym, None],
                        vec![sym("__xa_setq"), hvsym, true]
                    ],
                    if al_truthy(&(any_g)) {
                        xa_mac_recv_drain_exprs(qsym, q0oksym, vwsym, dtsym, dasym, dcsym, dmsym, dgsym)
                    } else {
                        None
                    }
                )
            ]
        ]
    ];
    let skip_act = vec![
        sym("progn"),
        vec![sym("if"), fromqsym, None, vec![sym("__xa_setq"), q0oksym, None]],
        vec![
            sym("__xa_setq"),
            sksym,
            vec![
                sym("__xa_b_cons"),
                vec![sym("if"), mesym, mesym, vec![sym("__xa_b_cons"), mgsym, None]],
                sksym
            ]
        ]
    ];
    let disp = if match_expr.is_none() {
        skip_act
    } else {
        vec![
            sym("if"),
            match_expr,
            None,
            (if al_truthy(&(any_g)) { vec![sym("if"), stlsym, None, skip_act] } else { skip_act })
        ]
    };
    let wloop = vec![
        sym("__xa_while"),
        vec![sym("__xa_b_not"), dnsym],
        vec![sym("progn"), pop_or_wait, vec![sym("if"), hvsym, disp, None]]
    ];
    let form = vec![
        sym("let"),
        vec![
            vec![dlsym, vec![sym("__xa_recv_deadline"), ams]],
            vec![q0sym, vec![sym("__xa_recv_stash_take")]]
        ],
        vec![
            sym("let"),
            xa_append_fast(
                vec![
                    vec![qsym, q0sym],
                    vec![q0oksym, true],
                    vec![fromqsym, None],
                    vec![sksym, None],
                    vec![dnsym, None],
                    vec![rssym, None],
                    vec![hvsym, None],
                    vec![mgsym, None],
                    vec![mesym, None],
                    vec![stlsym, None]
                ],
                xa_append_fast(
                    (if al_truthy(&(any_g)) { vec![vec![vwsym, q0sym], vec![dtsym, 0]] } else { None }),
                    capture_bnds
                )
            ),
            wloop,
            dispatch
        ]
    ];
    let _chk = xa_mac_sbx_chk(form, stbl);
    cons(form, gid_f)
}

/// Validates `par-let` binding list shapes and any typed/`!T` binder annotations before thunk generation.
pub fn xa_mac_par_validate_bnds(bnds: Val, stbl: Val) -> Val {
    if bnds.is_none() {
        true
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() ||
            xa_proper_list_p(b).is_none() ||
            pairp(tail(b)).is_none() ||
            (!tail(tail(b)).is_none())) {
            panic!("{}", "par-let: expected bindings and body");
        } else {
            let lhs = head(b);
            if symbolp(lhs) {
                xa_mac_par_validate_bnds(tail(bnds), stbl)
            } else if pairp(lhs) {
                let _chk = xa_mac_rw_bnd_unique_in(b, stbl);
                xa_mac_par_validate_bnds(tail(bnds), stbl)
            } else {
                panic!("{}", "par-let: expected bindings and body");
            }
        }
    }
}

/// Wraps each `par-let` initializer in a zero-arg lambda thunk (preserving `__xa_uniq` wrappers) for `__xa_par_run`.
pub fn xa_mac_par_build_thunks(lhss: Val, vals: Val, stbl: Val, acc: Val) -> Val {
    if lhss.is_none() {
        reverse(acc)
    } else {
        let lhs = head(lhss);
        let val0 = head(vals);
        let tinfo = xa_mac_rw_bnd_type_in(vec![lhs, None], stbl);
        let tbody = if tinfo.is_none() {
            val0
        } else {
            vec![sym("__xa_uniq"), head(tinfo), val0, vec![sym("quote"), tail(tinfo)]]
        };
        xa_mac_par_build_thunks(tail(lhss), tail(vals), stbl, cons(vec![sym("lambda"), None, tbody], acc))
    }
}

/// Builds `let` bindings extracting each `par-let` result via `__xa_par_ref` and re-applying `__xa_uniq` tags.
pub fn xa_mac_par_build_extracts(lhss: Val, gsym: Val, idx: Val, stbl: Val, acc: Val) -> Val {
    if lhss.is_none() {
        reverse(acc)
    } else {
        let lhs = head(lhss);
        let rawrhs = vec![sym("__xa_par_ref"), gsym, idx];
        let tinfo = xa_mac_rw_bnd_type_in(vec![lhs, None], stbl);
        let bvar = xa_mac_bnd_var(vec![lhs, None]);
        let vrhs = if tinfo.is_none() {
            rawrhs
        } else {
            vec![sym("__xa_uniq"), head(tinfo), rawrhs, vec![sym("quote"), tail(tinfo)]]
        };
        xa_mac_par_build_extracts(tail(lhss), gsym, (idx + 1), stbl, cons(vec![bvar, vrhs], acc))
    }
}

/// Explicit-stack macro rewriter lowering `par-let` into parallel thunk execution via `__xa_par_run`.
pub fn xa_mac_rw_par_let(args: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if (pairp(args).is_none() ||
        xa_proper_list_p(args).is_none() ||
        pairp(tail(args)).is_none() ||
        xa_proper_list_p(head(args)).is_none()) {
        panic!("{}", "par-let: expected bindings and body");
    } else {
        let bnds = head(args);
        let body = tail(args);
        let _ok = xa_mac_par_validate_bnds(bnds, stbl);
        if bnds.is_none() {
            xa_mac_rw_list(body, cons(vec![12, None, None], kstk), stbl, gid)
        } else {
            let b0 = head(bnds);
            xa_mac_rw_eval(nth(1, b0), cons(vec![11, None, tail(bnds), vec![head(b0)], body], kstk), stbl, gid)
        }
    }
}

/// Explicit-stack macro rewriter validating 1-arg `(future e)` and lowering it to `(__xa_future (lambda () e))`.
pub fn xa_mac_rw_future(args: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if (pairp(args).is_none() || xa_proper_list_p(args).is_none() || (!tail(args).is_none())) {
        panic!("{}", "future expects 1 argument");
    } else {
        xa_mac_rw_eval(head(args), cons(vec![10], kstk), stbl, gid)
    }
}

/// Rejects special forms and macro/definition heads as `->>` pipeline steps (preserving One Reader parity).
pub fn xa_mac_thread_bad_head_p(hn: Val) -> Val {
    xa_str_in(hn, "quote", "__xa_vec_lit", "if", "cond", "case", "match", "recv-match", "let", "let*", "par-let", "mv-let", "bind", "lambda", "progn", "and", "or", "def", "defun", "def-", "defun-local", "struct", "defstruct", "data", "module", "import", "export", "setq", "defvar", "while", "with-arena", "catch-return", "return-val", "values", "future", "map", "->>", "quasiquote", "unquote", "unquote-splicing", "defmacro")
}

/// Validates every `->>` pipeline step is a callable symbol or proper list with a non-special-form head.
pub fn xa_chk_shape_thread_steps(steps: Val) -> Val {
    if steps.is_none() {
        true
    } else {
        let st = head(steps);
        if symbolp(st) {
            if (st.is_none() || al_truthy(&(xa_mac_thread_bad_head_p(string_downcase(st.to_string()))))) {
                panic!("{}", concat("Invalid ->> step: ", format_sexp(st)));
            } else {
                xa_chk_shape_thread_steps(tail(steps))
            }
        } else if (pairp(st) && (xa_chk_plen(st, 0) > 0)) {
            let shd = head(st);
            if (pairp(shd) ||
                (symbolp(shd) && xa_mac_thread_bad_head_p(string_downcase(shd.to_string())).is_none())) {
                xa_chk_shape_thread_steps(tail(steps))
            } else {
                panic!("{}", concat("Invalid ->> step: ", format_sexp(st)));
            }
        } else {
            panic!("{}", concat("Invalid ->> step: ", format_sexp(st)));
        }
    }
}

/// Appends the threaded temp after the shape pass has validated every pipeline step.
pub fn xa_mac_thread_apply(step: Val, tsym: Val) -> Val {
    if symbolp(step) {
        vec![step, tsym]
    } else {
        xa_append_fast(step, vec![tsym])
    }
}

/// Builds the `let*` chain threading a single hygienic `__th_` variable left-to-right through `->>` steps.
pub fn xa_mac_thread_build(steps: Val, tsym: Val, acc: Val) -> Val {
    if tail(steps).is_none() {
        vec![sym("let*"), reverse(acc), xa_mac_thread_apply(head(steps), tsym)]
    } else {
        xa_mac_thread_build(tail(steps), tsym, cons(vec![tsym, xa_mac_thread_apply(head(steps), tsym)], acc))
    }
}

/// Expands `->>` thread-last pipelines with sandbox size checks and recursively expands the result.
pub fn xa_mac_rw_thread(args: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if (pairp(args).is_none() || xa_proper_list_p(args).is_none()) {
        panic!("{}", "Syntax error: ->> requires at least 1 argument");
    } else {
        let _chk = xa_chk_shape_thread_steps(tail(args));
        if tail(args).is_none() {
            xa_mac_rw_eval(head(args), kstk, stbl, gid)
        } else {
            let gs = xa_mac_gensym_pfx("__th_", gid);
            let tsym = head(gs);
            let gid1 = tail(gs);
            let form = xa_mac_thread_build(tail(args), tsym, vec![vec![tsym, head(args)]]);
            let _sbx = xa_mac_sbx_chk(form, stbl);
            xa_mac_rw_eval(form, kstk, stbl, gid1)
        }
    }
}

/// Tests whether a quasiquote-lowered expression is a compile-time constant eligible for `quote` folding.
pub fn xa_qq_const_p(e: Val) -> Val {
    (
        e.is_none() ||
        (
            al_eq(e, true) ||
            (
                numberp(e) ||
                (
                    stringp(e) ||
                    (pairp(e) && (al_eq(head(e), sym("quote")) && (pairp(tail(e)) && tail(tail(e)).is_none())))
                )
            )
        )
    )
}

/// Extracts the runtime datum from a `quote` form or self-evaluating literal during quasiquote folding.
pub fn xa_qq_const_val(e: Val) -> Val {
    if (pairp(e) && al_eq(head(e), sym("quote"))) {
        nth(1, e)
    } else {
        e
    }
}

/// Smart quasiquote list constructor folding constant pairs into `quote` and coalescing into `list` (<=64
/// args) or `append`.
pub fn xa_qq_mk_cons(a: Val, b: Val) -> Val {
    if (al_truthy(&(xa_qq_const_p(a))) && al_truthy(&(xa_qq_const_p(b)))) {
        vec![sym("quote"), cons(xa_qq_const_val(a), xa_qq_const_val(b))]
    } else if b.is_none() {
        vec![sym("list"), a]
    } else if (pairp(b) && al_eq(head(b), sym("list")) && (xa_list_len(tail(b)) < 64)) {
        cons(sym("list"), cons(a, tail(b)))
    } else if (pairp(b) && al_eq(head(b), sym("list"))) {
        vec![sym("append"), vec![sym("list"), a], b]
    } else if (pairp(b) &&
        al_eq(head(b), sym("append")) &&
        pairp(tail(b)) &&
        pairp(tail(tail(b))) &&
        tail(tail(tail(b))).is_none() &&
        pairp(nth(1, b)) &&
        al_eq(head(nth(1, b)), sym("list"))) {
        if (xa_list_len(tail(nth(1, b))) < 64) {
            vec![sym("append"), cons(sym("list"), cons(a, tail(nth(1, b)))), nth(2, b)]
        } else {
            vec![sym("append"), vec![sym("list"), a], b]
        }
    } else if (pairp(b) && al_eq(head(b), sym("append"))) {
        vec![sym("append"), vec![sym("list"), a], b]
    } else if (pairp(b) &&
        al_eq(head(b), sym("quote")) &&
        pairp(tail(b)) &&
        tail(tail(b)).is_none() &&
        al_truthy(&(xa_proper_list_p(nth(1, b))))) {
        vec![sym("append"), vec![sym("list"), a], b]
    } else {
        vec![sym("cons"), a, b]
    }
}

/// Checks that `quasiquote`, `unquote`, or `unquote-splicing` carries exactly one operand.
pub fn xa_qq_one_arg_p(tl: Val) -> Val {
    (pairp(tl) && tail(tl).is_none())
}

/// Converts a raw vector into a list of its elements for quasiquote lowering.
pub fn xa_qq_vec_to_list(v: Val, i: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        xa_qq_vec_to_list(v, (i - 1), cons(al_vec_ref(v, i), acc))
    }
}

/// Explicit-stack quasiquote element walker for `__xa_vec_lit` templates; handles depth-0 `,@` splicing
/// element-by-element without misinterpreting tail sublists as dotted unquote/quasiquote forms.
pub fn xa_qq_vec_eval(elems: Val, depth: Val, kstk: Val) -> Val {
    if elems.is_none() {
        xa_qq_cont(None, kstk)
    } else {
        let el = head(elems);
        let rest = tail(elems);
        if ((depth == 0) &&
            pairp(el) &&
            symbolp(head(el)) &&
            (string_downcase(head(el).to_string()) == "unquote-splicing")) {
            if xa_qq_one_arg_p(tail(el)).is_none() {
                panic!("{}", "Malformed unquote-splicing: expects 1 argument");
            } else {
                xa_qq_vec_eval(rest, 0, cons(vec![2, nth(1, el)], kstk))
            }
        } else {
            xa_qq_eval(el, depth, cons(vec![5, rest, depth], kstk))
        }
    }
}

/// Explicit-stack quasiquote compiler tracking nesting depth and lowering `,`, `,@`, and `__xa_vec_lit` templates.
pub fn xa_qq_eval(form: Val, depth: Val, kstk: Val) -> Val {
    if vecp(form) {
        xa_qq_vec_eval(xa_qq_vec_to_list(form, (form.len() - 1), None), depth, cons(vec![4, None], kstk))
    } else if pairp(form).is_none() {
        let lit = if (form.is_none() || al_eq(form, true) || numberp(form) || stringp(form)) {
            form
        } else {
            vec![sym("quote"), form]
        };
        xa_qq_cont(lit, kstk)
    } else {
        let hd = head(form);
        let tl = tail(form);
        if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
            if xa_proper_list_p(tl).is_none() {
                panic!("{}", "Malformed vector literal");
            } else {
                xa_qq_vec_eval(tl, depth, cons(vec![4, None], kstk))
            }
        } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "unquote")) {
            if xa_qq_one_arg_p(tl).is_none() {
                panic!("{}", "Malformed unquote: expects 1 argument");
            } else if (depth == 0) {
                xa_qq_cont(head(tl), kstk)
            } else {
                xa_qq_eval(head(tl), (depth - 1), cons(vec![3, sym("unquote")], kstk))
            }
        } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "unquote-splicing")) {
            if xa_qq_one_arg_p(tl).is_none() {
                panic!("{}", "Malformed unquote-splicing: expects 1 argument");
            } else if (depth == 0) {
                panic!("{}", "unquote-splicing (,@) only valid inside list quasiquote");
            } else {
                xa_qq_eval(head(tl), (depth - 1), cons(vec![3, sym("unquote-splicing")], kstk))
            }
        } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "quasiquote")) {
            if xa_qq_one_arg_p(tl).is_none() {
                panic!("{}", "Malformed quasiquote: expects 1 argument");
            } else {
                xa_qq_eval(head(tl), (depth + 1), cons(vec![3, sym("quasiquote")], kstk))
            }
        } else if ((depth == 0) &&
            pairp(hd) &&
            symbolp(head(hd)) &&
            (string_downcase(head(hd).to_string()) == "unquote-splicing")) {
            if xa_qq_one_arg_p(tail(hd)).is_none() {
                panic!("{}", "Malformed unquote-splicing: expects 1 argument");
            } else {
                xa_qq_eval(tl, 0, cons(vec![2, nth(1, hd)], kstk))
            }
        } else {
            xa_qq_eval(hd, depth, cons(vec![0, tl, depth], kstk))
        }
    }
}

/// Continuation handler for `xa-qq-eval` assembling folded cons/list/append trees, splice checks, and vector builds.
pub fn xa_qq_cont(val: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            xa_qq_eval(nth(1, fr), nth(2, fr), cons(vec![1, val], rem))
        } else if (kind == 1) {
            xa_qq_cont(xa_qq_mk_cons(nth(1, fr), val), rem)
        } else if (kind == 2) {
            let spl = xa_qq_splice_chk(nth(1, fr));
            xa_qq_cont((if val.is_none() { spl } else { vec![sym("append"), spl, val] }), rem)
        } else if (kind == 4) {
            let vres = if al_truthy(&(xa_qq_const_p(val))) {
                cons(sym("__xa_vec_lit"), xa_qq_const_val(val))
            } else {
                vec![sym("apply"), sym("vec"), val]
            };
            xa_qq_cont(vres, rem)
        } else if (kind == 5) {
            xa_qq_vec_eval(nth(1, fr), nth(2, fr), cons(vec![1, val], rem))
        } else {
            xa_qq_cont(xa_qq_mk_cons(vec![sym("quote"), nth(1, fr)], xa_qq_mk_cons(val, None)), rem)
        }
    }
}

/// run-time check of a ,@ operand: one non-allocating pass over the list (xa-std-proper-list-p), same error text as alien-eval
pub fn xa_qq_splice_chk(x: Val) -> Val {
    vec![
        sym("let"),
        vec![vec![sym("__xa_qs"), x]],
        vec![
            sym("if"),
            vec![sym("xa-std-proper-list-p"), sym("__xa_qs")],
            sym("__xa_qs"),
            vec![
                sym("error"),
                vec![
                    sym("cat"),
                    "unquote-splicing: expected proper list, got ",
                    vec![sym("format-sexp"), sym("__xa_qs")]
                ]
            ]
        ]
    ]
}

/// Entry point validating 1-arg `quasiquote` and lowering its template via `xa-qq-eval`.
pub fn xa_qq_expand_args(args: Val) -> Val {
    if xa_qq_one_arg_p(args).is_none() {
        panic!("{}", "Malformed quasiquote: expects 1 argument");
    } else {
        xa_qq_eval(head(args), 0, None)
    }
}

/// Expands a `quasiquote` form, checks sandbox size limits, and recursively macro-expands the lowered AST.
pub fn xa_mac_rw_qq(args: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    let form = xa_qq_expand_args(args);
    let _sbx = xa_mac_sbx_chk(form, stbl);
    xa_mac_rw_eval(form, kstk, stbl, gid)
}

/// Main explicit-stack macro-expansion evaluator dispatching special forms, `match`, `recv-match`,
/// `par-let`, `->>`, and `map`.
pub fn xa_mac_rw_eval(expr: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if pairp(expr).is_none() {
        xa_mac_rw_cont(expr, kstk, stbl, gid)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_mac_rw_list(expr, kstk, stbl, gid)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_mac_rw_cont(expr, kstk, stbl, gid)
            } else if ((hn == "let") || (hn == "let*")) {
                xa_mac_rw_let(hd, args, kstk, stbl, gid)
            } else if (hn == "par-let") {
                xa_mac_rw_par_let(args, kstk, stbl, gid)
            } else if (hn == "future") {
                xa_mac_rw_future(args, kstk, stbl, gid)
            } else if (hn == "->>") {
                xa_mac_rw_thread(args, kstk, stbl, gid)
            } else if (hn == "quasiquote") {
                xa_mac_rw_qq(args, kstk, stbl, gid)
            } else if (hn == "unquote") {
                panic!("{}", "Syntax error: unquote outside quasiquote");
            } else if (hn == "unquote-splicing") {
                panic!("{}", "Syntax error: unquote-splicing outside quasiquote");
            } else if (hn == "cond") {
                xa_mac_rw_cond(hd, args, kstk, stbl, gid)
            } else if (hn == "lambda") {
                let lh = xa_parse_lambda_hdr(args);
                let pfx = if al_truthy(&(nth(2, lh))) {
                    vec![hd, nth(0, lh), sym("->"), nth(3, lh)]
                } else {
                    vec![hd, nth(0, lh)]
                };
                xa_mac_rw_list(nth(4, lh), cons(vec![1, pfx], kstk), stbl, gid)
            } else if ((hn == "mv-let") || (hn == "bind")) {
                let nhd = (if (hn == "bind") { sym("mv-let") } else { hd });
                xa_mac_rw_list(tail(args), cons(vec![1, vec![nhd, head(args)]], kstk), stbl, gid)
            } else if (hn == "__xa_setq") {
                xa_mac_rw_list(tail(args), cons(vec![1, vec![hd, head(args)]], kstk), stbl, gid)
            } else if (hn == "case") {
                xa_mac_rw_eval(head(args), cons(vec![5, hd, tail(args)], kstk), stbl, gid)
            } else if (hn == "match") {
                xa_mac_rw_eval(head(args), cons(vec![6, tail(args)], kstk), stbl, gid)
            } else if (hn == "recv-match") {
                let parsed = xa_mac_parse_recv_raw(args, None, None, None);
                xa_mac_rw_clauses(xa_mac_recv_to_clauses(parsed), cons(vec![9], kstk), stbl, gid)
            } else if ((hn == "map") && al_truthy(&(xa_mac_even_len_p(args)))) {
                if args.is_none() {
                    xa_mac_rw_cont(vec![sym("make-map")], kstk, stbl, gid)
                } else {
                    xa_mac_rw_list(args, cons(vec![8], kstk), stbl, gid)
                }
            } else {
                xa_mac_rw_list(args, cons(vec![1, vec![hd]], kstk), stbl, gid)
            }
        }
    }
}

/// Continuation machine for `xa-mac-rw-eval` rebuilding rewritten forms, `__xa_uniq` tags, match trees, and
/// parallel thunks.
pub fn xa_mac_rw_cont(val: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if kstk.is_none() {
        cons(val, gid)
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            } else {
                xa_mac_rw_eval(head(todo), cons(vec![0, ndone, tail(todo)], rem), stbl, gid)
            }
        } else if (kind == 1) {
            xa_mac_rw_cont(xa_append_fast(nth(1, fr), val), rem, stbl, gid)
        } else if (kind == 2) {
            let hd = nth(1, fr);
            let tinfo = nth(6, fr);
            let bval = if tinfo.is_none() {
                val
            } else {
                vec![sym("__xa_uniq"), head(tinfo), val, vec![sym("quote"), tail(tinfo)]]
            };
            let ndone = cons(vec![nth(5, fr), bval], nth(2, fr));
            let btodo = nth(3, fr);
            let body = nth(4, fr);
            if btodo.is_none() {
                xa_mac_rw_list(body, cons(vec![1, vec![hd, reverse(ndone)]], rem), stbl, gid)
            } else {
                let bn = head(btodo);
                xa_mac_rw_eval(nth(1, bn), cons(
                    vec![2, hd, ndone, tail(btodo), body, xa_mac_bnd_var(bn), xa_mac_rw_bnd_type_in(bn, stbl)],
                    rem
                ), stbl, gid)
            }
        } else if (kind == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            } else {
                xa_mac_rw_list(head(todo), cons(vec![3, ndone, tail(todo)], rem), stbl, gid)
            }
        } else if (kind == 4) {
            let ncl = cons(nth(3, fr), val);
            let ndone = cons(ncl, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            } else {
                let nxt = head(todo);
                xa_mac_rw_list(tail(nxt), cons(vec![4, ndone, tail(todo), head(nxt)], rem), stbl, gid)
            }
        } else if (kind == 5) {
            xa_mac_rw_clauses(nth(2, fr), cons(vec![1, vec![nth(1, fr), val]], rem), stbl, gid)
        } else if (kind == 6) {
            xa_mac_rw_clauses(nth(1, fr), cons(vec![7, val], rem), stbl, gid)
        } else if (kind == 7) {
            let mr = xa_mac_expand_match(nth(1, fr), val, stbl, gid);
            xa_mac_rw_cont(head(mr), rem, stbl, tail(mr))
        } else if (kind == 8) {
            xa_mac_rw_cont(xa_mac_build_map_put(val, vec![sym("make-map")]), rem, stbl, gid)
        } else if (kind == 9) {
            let mr = xa_mac_expand_recv_match(val, stbl, gid);
            xa_mac_rw_cont(head(mr), rem, stbl, tail(mr))
        } else if (kind == 10) {
            let form = vec![sym("__xa_future"), vec![sym("lambda"), None, val]];
            let _chk = xa_mac_sbx_chk(form, stbl);
            xa_mac_rw_cont(form, rem, stbl, gid)
        } else if (kind == 11) {
            let ndone = cons(val, nth(1, fr));
            let btodo = nth(2, fr);
            let lhss = nth(3, fr);
            let body = nth(4, fr);
            if btodo.is_none() {
                xa_mac_rw_list(body, cons(vec![12, reverse(lhss), reverse(ndone)], rem), stbl, gid)
            } else {
                let bn = head(btodo);
                xa_mac_rw_eval(nth(1, bn), cons(vec![11, ndone, tail(btodo), cons(head(bn), lhss), body], rem), stbl, gid)
            }
        } else {
            let lhss = nth(1, fr);
            let vals = nth(2, fr);
            if lhss.is_none() {
                let form = cons(sym("let"), cons(None, val));
                let _chk = xa_mac_sbx_chk(form, stbl);
                xa_mac_rw_cont(form, rem, stbl, gid)
            } else {
                let gs = xa_mac_gensym_pfx("__pl_", gid);
                let gsym = head(gs);
                let gid1 = tail(gs);
                let thunks = xa_mac_par_build_thunks(lhss, vals, stbl, None);
                let extbnds = xa_mac_par_build_extracts(lhss, gsym, 0, stbl, None);
                let inner = cons(sym("let"), cons(extbnds, val));
                let form = vec![
                    sym("let"),
                    vec![vec![gsym, vec![sym("__xa_par_run"), cons(sym("__xa_par_vec"), thunks)]]],
                    inner
                ];
                let _chk = xa_mac_sbx_chk(form, stbl);
                xa_mac_rw_cont(form, rem, stbl, gid1)
            }
        }
    }
}

/// Macro-expands any refinement predicate expressions attached to typed `defun` parameters.
pub fn xa_mac_rw_param_preds(ps: Val, stbl: Val, gid: Val, acc: Val) -> Val {
    if ps.is_none() {
        cons(reverse(acc), gid)
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            let pred = nth(2, p);
            if al_truthy(&(xa_mac_has_match_loop(vec![pred]))) {
                let rw = xa_mac_rw_eval(pred, None, stbl, gid);
                xa_mac_rw_param_preds(tail(ps), stbl, tail(rw), cons(vec![nth(0, p), nth(1, p), head(rw)], acc))
            } else {
                xa_mac_rw_param_preds(tail(ps), stbl, gid, cons(p, acc))
            }
        } else {
            xa_mac_rw_param_preds(tail(ps), stbl, gid, cons(p, acc))
        }
    }
}

/// Macro-expands an optional return-type refinement predicate while leaving plain/generic return types untouched.
pub fn xa_mac_rw_ret_pred(hasret: Val, rawret: Val, stbl: Val, gid: Val) -> Val {
    if hasret.is_none() {
        cons(rawret, gid)
    } else {
        let fntp = if stbl.is_none() {
            None
        } else {
            {
                let h = xa_avl_get("__fn_tparams", stbl);
                if h.is_none() {
                    None
                } else {
                    tail(h)
                }
            }
        };
        let sp = xa_split_ret_refinement_tp(rawret, stbl, None, fntp);
        if tail(sp).is_none() {
            cons(rawret, gid)
        } else if al_truthy(&(xa_mac_has_match_loop(vec![tail(sp)]))) {
            let rw = xa_mac_rw_eval(tail(sp), None, stbl, gid);
            cons(vec![head(sp), head(rw)], tail(rw))
        } else {
            cons(rawret, gid)
        }
    }
}

/// Adds the names bound by a parameter list (bare symbols and `(name T ...)` entries) to an AVL set.
pub fn xa_mac_param_names_avl(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        if (symbolp(ps) && (!ps.is_none())) {
            xa_avl_put(string_downcase(ps.to_string()), true, acc)
        } else {
            acc
        }
    } else {
        let p = head(ps);
        xa_mac_param_names_avl(tail(ps), (if (symbolp(p) && (!p.is_none())) { xa_avl_put(string_downcase(p.to_string()), true, acc) } else { (if (pairp(p) && symbolp(head(p)) && (!head(p).is_none())) { xa_avl_put(string_downcase(head(p).to_string()), true, acc) } else { acc }) }))
    }
}

/// Adds the binder names of a `let`/`let*`/`par-let` binding list (plain or typed binders) to an AVL set.
pub fn xa_mac_bnd_names_avl(bnds: Val, acc: Val) -> Val {
    if pairp(bnds).is_none() {
        acc
    } else {
        let b = head(bnds);
        let v = (if symbolp(b) { b } else { (if pairp(b) { xa_mac_bnd_var(b) } else { None }) });
        xa_mac_bnd_names_avl(tail(bnds), if (symbolp(v) && (!v.is_none())) {
            xa_avl_put(string_downcase(v.to_string()), true, acc)
        } else {
            acc
        })
    }
}

/// Adds every symbol of a pattern (any of them may be a pattern variable) to an AVL set.
pub fn xa_mac_pat_syms_avl(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let p = head(stk);
        if pairp(p) {
            xa_mac_pat_syms_avl(cons(head(p), cons(tail(p), tail(stk))), acc)
        } else if (symbolp(p) && (!p.is_none())) {
            xa_mac_pat_syms_avl(tail(stk), xa_avl_put(string_downcase(p.to_string()), true, acc))
        } else {
            xa_mac_pat_syms_avl(tail(stk), acc)
        }
    }
}

/// Adds the pattern symbols of every `match`/`recv-match` clause to an AVL set.
pub fn xa_mac_cls_pat_syms_avl(cls: Val, acc: Val) -> Val {
    if pairp(cls).is_none() {
        acc
    } else if pairp(head(cls)) {
        xa_mac_cls_pat_syms_avl(tail(cls), xa_mac_pat_syms_avl(vec![head(head(cls))], acc))
    } else {
        xa_mac_cls_pat_syms_avl(tail(cls), acc)
    }
}

/// Explicit-stack scan collecting every name a definition body may rebind or assign: let/lambda/bind binders,
/// nested definition names and parameters, match/recv-match pattern symbols, and setq/defvar targets.
pub fn xa_mac_body_binders(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if pairp(e).is_none() {
            xa_mac_body_binders(rem, acc)
        } else {
            let hd = head(e);
            let args = tail(e);
            let hn = (if (symbolp(hd) && (!hd.is_none())) { string_downcase(hd.to_string()) } else { "" });
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_mac_body_binders(rem, acc)
            } else {
                let nacc = (if pairp(args).is_none() { acc } else { (if ((hn == "let") || (hn == "let*") || (hn == "par-let")) { xa_mac_bnd_names_avl(head(args), acc) } else { (if ((hn == "lambda") || (hn == "mv-let") || (hn == "bind")) { xa_mac_param_names_avl(head(args), acc) } else { (if ((hn == "def") ||
                    (hn == "defun") ||
                    (hn == "def-") ||
                    (hn == "defun-local") ||
                    (hn == "defmacro")) { xa_mac_param_names_avl((if pairp(tail(args)) { nth(1, args) } else { None }), xa_mac_param_names_avl(vec![head(args)], acc)) } else { (if ((hn == "setq") || (hn == "defvar")) { xa_mac_param_names_avl(vec![head(args)], acc) } else { (if (hn == "match") { xa_mac_cls_pat_syms_avl(tail(args), acc) } else { (if (hn == "recv-match") { xa_mac_cls_pat_syms_avl(args, acc) } else { acc }) }) }) }) }) }) });
                xa_mac_body_binders(xa_mod_push_any(e, rem), nacc)
            }
        }
    }
}

/// Collects `name -> raw type` for the typed parameters `(name T ...)` that the body never rebinds.
pub fn xa_mac_typed_params(params: Val, rebound: Val, acc: Val) -> Val {
    if pairp(params).is_none() {
        acc
    } else {
        let p = head(params);
        let nacc = if (pairp(p) &&
                symbolp(head(p)) &&
                (!head(p).is_none()) &&
                pairp(tail(p)) &&
                (xa_sb_has_p(string_downcase(head(p).to_string()), rebound)).is_none()) {
            xa_avl_put(string_downcase(head(p).to_string()), nth(1, p), acc)
        } else {
            acc
        };
        xa_mac_typed_params(tail(params), rebound, nacc)
    }
}

/// Scopes a definition body's macro table with typed parameters that are never rebound. Untyped definitions
/// cannot contribute an ADT type argument, so they do not need a whole-body binder scan.
pub fn xa_mac_def_scope_stbl(params: Val, body: Val, stbl: Val) -> Val {
    let typed = xa_mac_typed_params(params, None, None);
    let scoped = if typed.is_none() {
        None
    } else {
        {
            let rebound = xa_mac_body_binders(body, None);
            if rebound.is_none() {
                typed
            } else {
                xa_mac_typed_params(params, rebound, None)
            }
        }
    };
    xa_avl_put(" ?mtparams", scoped, stbl)
}

/// Count only the new output spine cells and their forms. Its unchanged suffix is already counted.
pub fn xa_mac_top_count_new(acc: Val, prev: Val, cnt: Val, lim: Val) -> Val {
    if (cnt > lim) {
        panic!("{}", "Sandbox error: expanded expression too large");
    } else if al_eq(acc, prev) {
        cnt
    } else {
        xa_mac_top_count_new(tail(acc), prev, xa_mac_count_nodes_spine(head(acc), None, (cnt + 1), lim), lim)
    }
}

/// Check the size of newly emitted forms before expanding the next top-level form.
pub fn xa_mac_top_next(forms: Val, stbl: Val, gid: Val, acc: Val, prev: Val, lim: Val, cnt: Val) -> Val {
    let n = (if lim.is_none() { cnt } else { xa_mac_top_count_new(acc, prev, cnt, lim) });
    xa_mac_expand_top_counted(forms, stbl, gid, acc, lim, n)
}

/// Iterate the top-level expansion, retaining the sandbox node count across steps.
pub fn xa_mac_expand_top_counted(forms: Val, stbl: Val, gid: Val, acc: Val, lim: Val, cnt: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = head(f).to_string();
            if ((hn == "defstruct") || (hn == "struct")) {
                xa_mac_top_next(rem, stbl, gid, xa_mac_expand_defstruct(f, stbl, acc), acc, lim, cnt)
            } else if (hn == "data") {
                xa_mac_top_next(rem, stbl, gid, xa_mac_expand_data(f, stbl, acc), acc, lim, cnt)
            } else if ((hn == "export") ||
                (hn == "extern-c") ||
                (hn == "export-c") ||
                (hn == "__xa_mod_priv_meta") ||
                (hn == "__xa_struct_meta") ||
                (hn == "__xa_data_meta") ||
                (hn == "__xa_type_meta")) {
                xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
            } else if (hn == "__xa_mod_top") {
                let inner = nth(2, f);
                if xa_mac_has_match_loop(vec![inner]).is_none() {
                    xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
                } else {
                    let rw = xa_mac_rw_eval(inner, None, stbl, gid);
                    xa_mac_top_next(rem, stbl, tail(rw), cons(vec![sym("__xa_mod_top"), nth(1, f), head(rw)], acc), acc, lim, cnt)
                }
            } else if ((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) {
                let normhd = (if ((hn == "def") || (hn == "defun")) { sym("defun") } else { sym("defun-local") });
                let hdr = nth(1, f);
                let fnstbl = if pairp(hdr) {
                    {
                        let hi = xa_parse_fn_hdr(hdr, "Function error");
                        xa_avl_put("__fn_tparams", xa_str_list_to_avl(nth(2, hi), None), stbl)
                    }
                } else {
                    stbl
                };
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                let hasret = nth(0, sig);
                let rawret = nth(1, sig);
                let hascap = nth(2, sig);
                let rawcap = nth(3, sig);
                let body = nth(4, sig);
                let body_needs = xa_mac_has_match_loop(body);
                if (body_needs.is_none() &&
                    (xa_mac_params_need_p(nth(2, f))).is_none() &&
                    (xa_mac_ret_needs_p(hasret, rawret)).is_none()) {
                    let nf = (if ((hn == "def") || (hn == "def-")) { cons(normhd, tail(f)) } else { f });
                    xa_mac_top_next(rem, stbl, gid, cons(nf, acc), acc, lim, cnt)
                } else {
                    let rwp = xa_mac_rw_param_preds(nth(2, f), fnstbl, gid, None);
                    let rwr = xa_mac_rw_ret_pred(hasret, rawret, fnstbl, tail(rwp));
                    let rw = if al_truthy(&(body_needs)) {
                        xa_mac_rw_list(body, None, xa_mac_def_scope_stbl(nth(2, f), body, fnstbl), tail(rwr))
                    } else {
                        cons(body, tail(rwr))
                    };
                    let withcap = (if al_truthy(&(hascap)) { cons(rawcap, head(rw)) } else { head(rw) });
                    let nrest = (if al_truthy(&(hasret)) { cons(sym("->"), cons(head(rwr), withcap)) } else { withcap });
                    let nf = cons(normhd, cons(hdr, cons(head(rwp), nrest)));
                    xa_mac_top_next(rem, stbl, tail(rw), cons(nf, acc), acc, lim, cnt)
                }
            } else if xa_mac_has_match_loop(vec![f]).is_none() {
                xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
            } else {
                let rw = xa_mac_rw_eval(f, None, stbl, gid);
                xa_mac_top_next(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt)
            }
        } else if xa_mac_has_match_loop(vec![f]).is_none() {
            xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
        } else {
            let rw = xa_mac_rw_eval(f, None, stbl, gid);
            xa_mac_top_next(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt)
        }
    }
}

/// Lower top-level sugar and enforce the same size bound after each step, without rescanning prior output.
pub fn xa_mac_expand_top_loop(forms: Val, stbl: Val, gid: Val, acc: Val) -> Val {
    let hit = xa_avl_get("__sbx_nodelim", stbl);
    let lim = tail(hit);
    let cnt = (if hit.is_none() { 0 } else { xa_mac_count_nodes_spine(acc, None, 0, lim) });
    if (al_truthy(&(hit)) && (cnt > lim)) {
        panic!("{}", "Sandbox error: expanded expression too large");
    } else {
        xa_mac_expand_top_counted(forms, stbl, gid, acc, lim, cnt)
    }
}

/// Whitelist of compiler-synthesized `__xa_*` internal ops forbidden in raw user source code.
pub fn xa_internal_op_name_p(hn: Val) -> Val {
    xa_str_in(hn, "__xa_raw_f64_struct", "__xa_raw_f64_ref", "__xa_raw_i64_struct", "__xa_raw_i64_ref", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p", "__xa_plain_vec_p", "__xa_lam_ret", "__xa_recv_stash_take", "__xa_recv_stash_put", "__xa_recv_deadline", "__xa_recv_mbox_raw", "__xa_uniq", "__xa_while", "__xa_setq", "__xa_str_range_to_sym", "__xa_map_get_str_range", "__xa_mod_priv_meta", "__xa_mod_meta", "__xa_mod_top", "__xa_contract_fail", "__xa_contract_nonnegative", "__xa_str_range_eq", "__xa_str_range_to_str", "__xa_slice_chk", "__xa_struct_meta", "__xa_data_meta", "__xa_type_meta", "__xa_par_run", "__xa_future", "__xa_par_vec", "__xa_par_ref", "__xa_ffi_cb")
}

/// Tests whether an identifier uses the `__xa_licm_` prefix exempted for compiler-hoisted LICM bindings.
pub fn xa_chk_licm_pfx_p(s: Val) -> Val {
    (
        (s.len() >= 10) &&
        (
            (al_at(s, 0) == 95) &&
            (
                (al_at(s, 1) == 95) &&
                ((&string_downcase(s)[0..10] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_licm_")
            )
        )
    )
}

/// Rejects binding `quote`, `__xa_vec_lit`, internal compiler ops, or reserved `__xa_` names (optionally
/// allowing `__xa_licm_`).
pub fn xa_chk_bad_bind_p(s: Val, allow_licm: Val) -> Val {
    let n = s.len();
    if (n < 5) {
        None
    } else {
        let c0 = al_at(s, 0);
        if (c0 == 95) {
            if (al_at(s, 1) == 95) {
                let low = string_downcase(s);
                if (low == "__xa_vec_lit") {
                    true
                } else if al_truthy(&(xa_internal_op_name_p(low))) {
                    true
                } else if ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_") {
                    if al_truthy(&(allow_licm)) {
                        xa_chk_licm_pfx_p(low).is_none()
                    } else {
                        true
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else if ((n == 5) && ((c0 == 113) || (c0 == 81))) {
            (string_downcase(s) == "quote")
        } else {
            None
        }
    }
}

/// Rejects value-position references to internal compiler ops or reserved `__xa_` symbols outside LICM temps.
pub fn xa_chk_bad_val_sym_p(s: Val) -> Val {
    if ((s.len() >= 5) && (al_at(s, 0) == 95) && (al_at(s, 1) == 95)) {
        let low = string_downcase(s);
        if ((low == "__xa_vec_lit") || al_truthy(&(xa_internal_op_name_p(low)))) {
            true
        } else {
            (
                ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_") &&
                xa_chk_licm_pfx_p(low).is_none()
            )
        }
    } else {
        None
    }
}

/// Recognizes unshadowable control/effectful builtins that module macro templates shield via `__xa_b_*`
/// aliases (`error` plus every non-internal capability-bearing builtin in `xa-op-required-cap`).
pub fn xa_mtp_shielded_bi_p(nm: Val) -> Val {
    (
        (nm == "error") ||
        (
            (!((nm.len() >= 5) &&
                ((&nm[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_"))) &&
            (!xa_op_required_cap(nm).is_none())
        )
    )
}

/// Rejects call-head uses of internal compiler ops or reserved `__xa_` symbols (allowing reader-generated
/// `__xa_vec_lit`, shielded hygienic macro builtin aliases, and stash hooks only in trusted evaluator builds).
pub fn xa_chk_bad_op_head_opts(s: Val, allow_stash: Val) -> Val {
    if ((s.len() >= 5) && (al_at(s, 0) == 95) && (al_at(s, 1) == 95)) {
        let low = string_downcase(s);
        if (al_truthy(&(allow_stash)) &&
            ((low == "__xa_recv_stash_take") || (low == "__xa_recv_stash_put"))) {
            None
        } else if al_truthy(&(xa_internal_op_name_p(low))) {
            true
        } else if (low == "__xa_vec_lit") {
            None
        } else if ((low.len() > 7) &&
            ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_") &&
            al_truthy(&(xa_mtp_shielded_bi_p((&low[7..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))) {
            None
        } else {
            ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
        }
    } else {
        None
    }
}

/// Pushes all elements (including any improper dotted tail) of a list onto an explicit validation worklist.
pub fn xa_chk_push_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xa_chk_push_list(tail(xs), cons(head(xs), acc))
    } else {
        cons(xs, acc)
    }
}

/// Pushes expressions tagged with top-level flag onto the internal-op preflight validation stack.
pub fn xa_chk_push_exprs(xs: Val, istop: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xa_chk_push_exprs(tail(xs), istop, cons(cons(head(xs), istop), acc))
    } else {
        cons(cons(xs, istop), acc)
    }
}

/// Pushes all elements of a proper expression list onto the validation worklist, rejecting dotted tails.
pub fn xa_chk_push_proper_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xa_chk_push_proper_list(tail(xs), cons(head(xs), acc))
    } else {
        panic!("{}", "Malformed expression: improper argument list");
    }
}

/// Pushes expressions of a proper list tagged with top-level flag onto the validation stack, rejecting dotted tails.
pub fn xa_chk_push_proper_exprs(xs: Val, istop: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xa_chk_push_proper_exprs(tail(xs), istop, cons(cons(head(xs), istop), acc))
    } else {
        panic!("{}", "Malformed expression: improper argument list");
    }
}

/// Explicit-stack check ensuring struct/data/type declarations contain no forbidden internal compiler symbols.
pub fn xa_chk_decl_loop(dstk: Val) -> Val {
    if dstk.is_none() {
        true
    } else {
        let d = head(dstk);
        let rem = tail(dstk);
        if symbolp(d) {
            let dn = d.to_string();
            if al_truthy(&(xa_chk_bad_bind_p(dn, None))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", dn));
            } else {
                xa_chk_decl_loop(rem)
            }
        } else if pairp(d) {
            xa_chk_decl_loop(xa_chk_push_list(d, rem))
        } else {
            xa_chk_decl_loop(rem)
        }
    }
}

/// Validates `let`/`let*`/`par-let` binding names and type specs against reserved internal ops while
/// queueing RHS expressions.
pub fn xa_chk_let_bnds(bnds: Val, acc: Val) -> Val {
    if bnds.is_none() {
        acc
    } else if pairp(bnds).is_none() {
        cons(cons(bnds, None), acc)
    } else {
        let b = head(bnds);
        if pairp(b) {
            let v = head(b);
            let _ok = (if symbolp(v) { if al_truthy(&(xa_chk_bad_bind_p(v.to_string(), true))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", v.to_string()))
            } else {
                true
            } } else { (if pairp(v) { {
                let vn = head(v);
                if symbolp(vn) {
                    let _vok = if al_truthy(&(xa_chk_bad_bind_p(vn.to_string(), true))) {
                        panic!("{}", concat("Forbidden internal compiler op in user code: ", vn.to_string()))
                    } else {
                        true
                    };
                    xa_chk_decl_loop(xa_chk_push_list(tail(v), None))
                } else {
                    xa_chk_decl_loop(vec![v])
                }
            } } else { true }) });
            xa_chk_let_bnds(tail(bnds), xa_chk_push_exprs(tail(b), None, acc))
        } else {
            let _ok = if (symbolp(b) && al_truthy(&(xa_chk_bad_bind_p(b.to_string(), true)))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", b.to_string()))
            } else {
                true
            };
            xa_chk_let_bnds(tail(bnds), acc)
        }
    }
}

/// Queues all test and body subexpressions of `cond` clauses for internal-op and shape validation.
pub fn xa_chk_cond_cls(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else if pairp(cls).is_none() {
        cons(cons(cls, None), acc)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_chk_cond_cls(tail(cls), xa_chk_push_exprs(cl, None, acc))
        } else {
            xa_chk_cond_cls(tail(cls), cons(cons(cl, None), acc))
        }
    }
}

/// Queues `case` clause bodies for validation while skipping literal datum key lists.
pub fn xa_chk_case_cls(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else if pairp(cls).is_none() {
        cons(cons(cls, None), acc)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_chk_case_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, acc))
        } else {
            xa_chk_case_cls(tail(cls), cons(cons(cl, None), acc))
        }
    }
}

/// Explicit-stack validator rejecting forbidden `__xa_*` binders or op heads inside `match`/`recv-match` patterns.
pub fn xa_chk_pat_loop(pstk: Val) -> Val {
    if pstk.is_none() {
        true
    } else {
        let p = head(pstk);
        let rem = tail(pstk);
        if symbolp(p) {
            let pn = p.to_string();
            if al_truthy(&(xa_chk_bad_bind_p(pn, None))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", pn));
            } else {
                xa_chk_pat_loop(rem)
            }
        } else if pairp(p).is_none() {
            xa_chk_pat_loop(rem)
        } else {
            let hd = head(p);
            if symbolp(hd) {
                let hn = string_downcase(hd.to_string());
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_chk_pat_loop(rem)
                } else if al_truthy(&(xa_chk_bad_bind_p(hn, None))) {
                    panic!("{}", concat("Forbidden internal compiler op in user code: ", hd.to_string()));
                } else {
                    xa_chk_pat_loop(xa_chk_push_list(tail(p), rem))
                }
            } else {
                xa_chk_pat_loop(xa_chk_push_list(p, rem))
            }
        }
    }
}

/// Validates patterns and queues guard/body expressions for every clause of a `match` form.
pub fn xa_chk_match_cls(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else if pairp(cls).is_none() {
        cons(cons(cls, None), acc)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            let _pok = xa_chk_pat_loop(vec![head(cl)]);
            xa_chk_match_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, acc))
        } else {
            xa_chk_match_cls(tail(cls), cons(cons(cl, None), acc))
        }
    }
}

/// Validates `recv-match` patterns, `:when` guards, bodies, and `:after` timeout clauses against internal compiler ops.
pub fn xa_chk_recv_cls(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else if pairp(cls).is_none() {
        cons(cons(cls, None), acc)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_chk_recv_cls(tail(cls), cons(cons(cl, None), acc))
        } else {
            let pat = head(cl);
            if (pairp(pat) && symbolp(head(pat)) && (string_downcase(head(pat).to_string()) == ":after")) {
                xa_chk_recv_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, xa_chk_push_exprs(tail(pat), None, acc)))
            } else {
                let _pok = xa_chk_pat_loop(vec![pat]);
                let rest = tail(cl);
                let exprs = if (pairp(rest) && symbolp(head(rest)) && (string_downcase(head(rest).to_string()) == ":when")) {
                    tail(rest)
                } else {
                    rest
                };
                xa_chk_recv_cls(tail(cls), xa_chk_push_exprs(exprs, None, acc))
            }
        }
    }
}

/// Validates symbol elements as non-internal binders and queues any compound elements for expression checking.
pub fn xa_chk_syms_or_exprs(xs: Val, allow_licm: Val, rem: Val) -> Val {
    if xs.is_none() {
        rem
    } else if pairp(xs).is_none() {
        if symbolp(xs) {
            if al_truthy(&(xa_chk_bad_bind_p(xs.to_string(), allow_licm))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", xs.to_string()));
            } else {
                rem
            }
        } else {
            cons(cons(xs, None), rem)
        }
    } else {
        let x = head(xs);
        if symbolp(x) {
            if al_truthy(&(xa_chk_bad_bind_p(x.to_string(), allow_licm))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", x.to_string()));
            } else {
                xa_chk_syms_or_exprs(tail(xs), allow_licm, rem)
            }
        } else {
            xa_chk_syms_or_exprs(tail(xs), allow_licm, cons(cons(x, None), rem))
        }
    }
}

/// Checks whether a `defun` parameter list consists exclusively of symbols or `(name type ...)` specs
/// (an inline refinement spec `(x i64 (> x 0))` included), so parameter and `&rest` validation still runs
/// on a signature whose earlier parameters carry refinements.
pub fn xa_chk_param_list_p(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        None
    } else {
        let p = head(ps);
        if symbolp(p) {
            xa_chk_param_list_p(tail(ps))
        } else if (pairp(p) && symbolp(head(p)) && al_truthy(&(xa_proper_list_p(p))) && pairp(tail(p))) {
            xa_chk_param_list_p(tail(ps))
        } else {
            None
        }
    }
}

/// Recognizes the `&rest` variadic marker in a `defun`/`lambda` parameter list. Every reader and
/// `string-to-symbol` fold ASCII case on interning, so `&REST` and `|&Rest|` are this very symbol and one
/// identity test replaces the per-symbol string copies the whole-program `&rest` scans used to pay.
pub fn xa_rest_marker_p(p: Val) -> Val {
    al_eq(p, sym("&rest"))
}

/// Returns the 0-based position of the `&rest` marker in a parameter list (names or specs), or `-1`.
pub fn xa_rest_marker_idx(ps: Val, i: Val) -> Val {
    if pairp(ps).is_none() {
        -1
    } else if al_truthy(&(xa_rest_marker_p(head(ps)))) {
        i
    } else {
        xa_rest_marker_idx(tail(ps), (i + 1))
    }
}

/// Tests whether a raw `&rest` annotation denotes a list type (`list` or `(list T)`); a missing annotation
/// stays gradual and is accepted.
pub fn xa_rest_list_type_p(rawt: Val) -> Val {
    if rawt.is_none() {
        true
    } else if symbolp(rawt) {
        (string_downcase(rawt.to_string()) == "list")
    } else if (pairp(rawt) && symbolp(head(rawt))) {
        (string_downcase(head(rawt).to_string()) == "list")
    } else {
        None
    }
}

/// Validates a `&rest` annotation that has already been through type-alias expansion: a list type is
/// required and `!unique` is rejected.
pub fn xa_chk_rest_type(rawt: Val) -> Val {
    if al_truthy(&(xa_type_is_unique_p(rawt))) {
        panic!("{}", "Type error: &rest parameter cannot be unique");
    } else if al_truthy(&(xa_rest_list_type_p(rawt))) {
        true
    } else {
        panic!("{}", "Type error: &rest parameter annotation must be a list type");
    }
}

/// Validates the raw annotation of the rest parameter following a `&rest` marker, if any.
pub fn xa_chk_rest_tail_type(rest: Val) -> Val {
    if (pairp(rest) && pairp(head(rest)) && pairp(tail(head(rest)))) {
        xa_chk_rest_type(nth(1, head(rest)))
    } else {
        true
    }
}

/// Validates the shape of a parameter list after `&rest`: exactly one rest parameter, bare or `(name T)`,
/// and never `!unique` (the list-type requirement is enforced after type-alias expansion).
pub fn xa_chk_rest_tail(rest: Val) -> Val {
    if pairp(rest).is_none() {
        panic!("{}", "Type error: &rest must be followed by a rest parameter");
    } else if (!tail(rest).is_none()) {
        panic!("{}", "Type error: no parameters may follow &rest");
    } else if symbolp(head(rest)) {
        if al_truthy(&(xa_chk_bad_bind_p(head(rest).to_string(), None))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", head(rest).to_string()));
        } else {
            true
        }
    } else if (pairp(head(rest)) &&
        al_truthy(&(xa_proper_list_p(head(rest)))) &&
        symbolp(head(head(rest))) &&
        pairp(tail(head(rest))) &&
        tail(tail(head(rest))).is_none()) {
        if al_truthy(&(xa_chk_bad_bind_p(head(head(rest)).to_string(), None))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", head(head(rest)).to_string()));
        } else if al_truthy(&(xa_type_is_unique_p(nth(1, head(rest))))) {
            panic!("{}", "Type error: &rest parameter cannot be unique");
        } else {
            xa_chk_decl_loop(vec![head(rest)])
        }
    } else {
        panic!("{}", "Type error: invalid &rest parameter specification");
    }
}

/// Validates typed `defun`/`lambda` parameter specs, rejecting internal compiler ops and malformed `&rest` tails.
pub fn xa_chk_typed_params(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        if (symbolp(ps) && al_truthy(&(xa_chk_bad_bind_p(ps.to_string(), None)))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", ps.to_string()));
        } else {
            true
        }
    } else {
        let p = head(ps);
        if al_truthy(&(xa_rest_marker_p(p))) {
            xa_chk_rest_tail(tail(ps))
        } else if symbolp(p) {
            if al_truthy(&(xa_chk_bad_bind_p(p.to_string(), None))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", p.to_string()));
            } else {
                xa_chk_typed_params(tail(ps))
            }
        } else if pairp(p) {
            let _ok = xa_chk_decl_loop(vec![p]);
            xa_chk_typed_params(tail(ps))
        } else {
            xa_chk_typed_params(tail(ps))
        }
    }
}

/// Duplicate binder / case-key checks (run on the raw user forms before expansion).
/// Extracts the bound symbol from a bare binder or typed `(name ...)` binder spec for duplicate checking.
pub fn xa_chk_binder_name(b: Val) -> Val {
    if symbolp(b) {
        b
    } else if (pairp(b) && symbolp(head(b))) {
        head(b)
    } else {
        None
    }
}

/// Rejects case-insensitive duplicate parameter or variable names in `defun`, `lambda`, `bind`, and `mv-let`.
pub fn xa_chk_dup_binders(xs: Val, seen: Val, what: Val, ctx: Val) -> Val {
    if pairp(xs).is_none() {
        true
    } else {
        let nm = xa_chk_binder_name(head(xs));
        if nm.is_none() {
            xa_chk_dup_binders(tail(xs), seen, what, ctx)
        } else {
            let key = string_downcase(nm.to_string());
            if (xa_sb_has_p(key, seen)).is_none().is_none() {
                panic!("{}", concat("Duplicate ", concat(what, concat(" ", concat(nm.to_string(), concat(" in ", ctx))))));
            } else {
                xa_chk_dup_binders(tail(xs), xa_avl_put(key, true, seen), what, ctx)
            }
        }
    }
}

/// Rejects duplicate variable bindings within parallel `let` and `par-let` binding lists.
pub fn xa_chk_dup_let_bnds(bnds: Val, seen: Val, hn: Val) -> Val {
    if pairp(bnds).is_none() {
        true
    } else {
        let b = head(bnds);
        let nm = (if pairp(b) { xa_chk_binder_name(head(b)) } else { xa_chk_binder_name(b) });
        if nm.is_none() {
            xa_chk_dup_let_bnds(tail(bnds), seen, hn)
        } else {
            let key = string_downcase(nm.to_string());
            if (xa_sb_has_p(key, seen)).is_none().is_none() {
                panic!("{}", concat("Duplicate binding ", concat(nm.to_string(), concat(" in ", hn))));
            } else {
                xa_chk_dup_let_bnds(tail(bnds), xa_avl_put(key, true, seen), hn)
            }
        }
    }
}

/// Encodes a `case` key datum with a type prefix (`y:`, `n:`, `s:`, `o:`) so distinct types never falsely collide.
pub fn xa_chk_case_key_tag(k: Val) -> Val {
    if k.is_none() {
        "o:nil"
    } else if symbolp(k) {
        concat("y:", string_downcase(k.to_string()))
    } else if numberp(k) {
        concat("n:", k.to_string())
    } else if stringp(k) {
        concat("s:", k)
    } else {
        concat("o:", k.to_string())
    }
}

/// Inserts `case` clause keys into an AVL set and raises on any duplicate key across arms.
pub fn xa_chk_case_keys(ks: Val, seen: Val) -> Val {
    if pairp(ks).is_none() {
        seen
    } else {
        let tag = xa_chk_case_key_tag(head(ks));
        if (xa_sb_has_p(tag, seen)).is_none().is_none() {
            panic!("{}", concat("Duplicate case key ", (if head(ks).is_none() { "nil" } else { head(ks).to_string() })));
        } else {
            xa_chk_case_keys(tail(ks), xa_avl_put(tag, true, seen))
        }
    }
}

/// Walks all non-default `case` arms to enforce uniqueness of every match key before lowering.
pub fn xa_chk_case_dups(cls: Val, seen: Val) -> Val {
    if pairp(cls).is_none() {
        true
    } else {
        let cl = head(cls);
        if (pairp(cl) && xa_case_is_def_head_p(head(cl)).is_none()) {
            let hd = head(cl);
            xa_chk_case_dups(tail(cls), xa_chk_case_keys((if pairp(hd) { hd } else { (if hd.is_none() { None } else { vec![hd] }) }), seen))
        } else {
            xa_chk_case_dups(tail(cls), seen)
        }
    }
}

/// Dispatches pre-expansion duplicate-binder and duplicate-case-key checks by special-form head.
pub fn xa_chk_dup_form(hn: Val, args: Val) -> Val {
    if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
        let fn0 = (if pairp(args) { xa_def_hdr_name(head(args)) } else { None });
        if ((!fn0.is_none()) && pairp(tail(args))) {
            xa_chk_dup_binders(nth(1, args), None, "parameter", fn0.to_string())
        } else {
            true
        }
    } else if (hn == "lambda") {
        if pairp(args) {
            xa_chk_dup_binders(head(args), None, "parameter", "lambda")
        } else {
            true
        }
    } else if ((hn == "bind") || (hn == "mv-let")) {
        if pairp(args) {
            xa_chk_dup_binders(head(args), None, "variable", hn)
        } else {
            true
        }
    } else if ((hn == "let") || (hn == "par-let")) {
        if pairp(args) {
            xa_chk_dup_let_bnds(head(args), None, hn)
        } else {
            true
        }
    } else if ((hn == "case") && pairp(args)) {
        xa_chk_case_dups(tail(args), None)
    } else {
        true
    }
}

/// Special-form shape checks (run on the raw user forms, so every pipeline -- AOT, JIT, sandbox, --eval-fast -- rejects
/// malformed special forms with a clear message instead of silently compiling them to nil / the first argument).
/// The messages mirror the reference evaluator's.
/// Computes the length of a proper list or returns `-1` if the list is improper (dotted).
pub fn xa_chk_plen(xs: Val, n: Val) -> Val {
    if pairp(xs) {
        xa_chk_plen(tail(xs), (n + 1))
    } else if xs.is_none() {
        n
    } else {
        -1
    }
}

/// Identifies special forms whose argument list shape and arity are strictly checked before expansion.
pub fn xa_chk_shape_special_p(hn: Val) -> Val {
    xa_str_in(hn, "if", "let", "par-let", "let*", "quote", "setq", "while", "lambda", "bind", "mv-let", "case", "cond", "defvar", "match", "recv-match", "def", "defun", "def-", "defun-local", "return-val", "progn", "and", "or", "with-arena", "catch-return", "values", "future", "->>", "quasiquote", "unquote", "unquote-splicing")
}

/// Validates that a `let`/`let*`/`par-let` binding list is a proper list of 2-element `(binder init)` pairs.
pub fn xa_chk_shape_let_bnds(bnds: Val, hn: Val) -> Val {
    if bnds.is_none() {
        true
    } else if pairp(bnds).is_none() {
        panic!("{}", concat("Malformed ", concat(hn, " bindings list")));
    } else {
        let b = head(bnds);
        let n = (if pairp(b) { xa_chk_plen(b, 0) } else { -1 });
        if ((n == 2) &&
            head(b).is_none().is_none() &&
            (symbolp(head(b)) || (pairp(head(b)) && symbolp(head(head(b)))))) {
            xa_chk_shape_let_bnds(tail(bnds), hn)
        } else {
            panic!("{}", concat("Invalid ", concat(hn, concat(" binding: ", format_sexp(b)))));
        }
    }
}

/// Validates that a parameter list is a proper list of non-nil symbols or `(symbol ...)` typed specs.
pub fn xa_chk_shape_params(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        panic!("{}", "Malformed argument list");
    } else {
        let p = head(ps);
        if ((symbolp(p) && p.is_none().is_none()) || (pairp(p) && symbolp(head(p)))) {
            xa_chk_shape_params(tail(ps))
        } else {
            panic!("{}", "Malformed argument list");
        }
    }
}

/// Validates that a `lambda`/`bind`/`mv-let` parameter list contains only non-nil symbols or 2-element `(sym Type)` pairs without `!` unique types.
pub fn xa_chk_shape_lam_bind_params(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        panic!("{}", "Malformed argument list");
    } else {
        let p = head(ps);
        if (symbolp(p) && p.is_none().is_none()) {
            xa_chk_shape_lam_bind_params(tail(ps))
        } else if (pairp(p) && (xa_chk_plen(p, 0) == 2) && symbolp(head(p)) && head(p).is_none().is_none()) {
            if al_truthy(&(xa_type_is_unique_p(nth(1, p)))) {
                panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
            } else {
                xa_chk_shape_lam_bind_params(tail(ps))
            }
        } else {
            panic!("{}", "Malformed argument list");
        }
    }
}

/// Validates `case` clause syntax, rejecting improper datum lists and duplicate `else`/`t` default arms.
pub fn xa_chk_shape_case_cls(cls: Val, seen: Val) -> Val {
    if cls.is_none() {
        true
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            panic!("{}", "Malformed case clauses");
        } else if (xa_chk_plen(cl, 0) < 1) {
            panic!("{}", "Malformed case clauses");
        } else if (pairp(head(cl)) && (xa_chk_plen(head(cl), 0) < 0)) {
            panic!("{}", "Malformed case datum list");
        } else if al_truthy(&(xa_case_is_def_head_p(head(cl)))) {
            if al_truthy(&(seen)) {
                panic!("{}", "Duplicate else clause in case");
            } else {
                xa_chk_shape_case_cls(tail(cls), true)
            }
        } else {
            xa_chk_shape_case_cls(tail(cls), seen)
        }
    }
}

/// Validates that every `cond` clause is a non-empty proper list.
pub fn xa_chk_shape_cond_cls(cls: Val) -> Val {
    if cls.is_none() {
        true
    } else {
        let cl = head(cls);
        if cl.is_none() {
            panic!("{}", "Empty cond clause");
        } else if (xa_chk_plen(cl, 0) < 1) {
            panic!("{}", "Malformed cond clauses");
        } else {
            xa_chk_shape_cond_cls(tail(cls))
        }
    }
}

/// Validates that every `match` clause is a non-empty proper list.
pub fn xa_chk_shape_match_cls(cls: Val) -> Val {
    if cls.is_none() {
        true
    } else {
        let cl = head(cls);
        if (xa_chk_plen(cl, 0) < 1) {
            panic!("{}", "Malformed match clauses");
        } else {
            xa_chk_shape_match_cls(tail(cls))
        }
    }
}

/// Second half of special-form shape validation covering `case`, `cond`, `defvar`, `match`, `def*`,
/// `return-val`, `future`, and `->>`.
pub fn xa_chk_shape_form_b(hn: Val, args: Val, n: Val) -> Val {
    if (hn == "case") {
        if (n < 1) {
            panic!("{}", "case requires a key expression");
        } else {
            xa_chk_shape_case_cls(tail(args), None)
        }
    } else if (hn == "cond") {
        xa_chk_shape_cond_cls(args)
    } else if (hn == "defvar") {
        if ((n == 2) && symbolp(head(args)) && head(args).is_none().is_none()) {
            true
        } else {
            panic!("{}", "defvar requires name and value");
        }
    } else if (hn == "match") {
        if (n < 1) {
            panic!("{}", "match requires a scrutinee expression");
        } else {
            xa_chk_shape_match_cls(tail(args))
        }
    } else if (hn == "recv-match") {
        if (n < 1) {
            panic!("{}", "recv-match: expected at least one clause");
        } else {
            xa_chk_shape_match_cls(args)
        }
    } else if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
        if ((n >= 3) && symbolp(head(args)) && head(args).is_none().is_none()) {
            xa_chk_shape_params(nth(1, args))
        } else if ((n >= 3) &&
            pairp(head(args)) &&
            al_truthy(&(xa_proper_list_p(head(args)))) &&
            symbolp(head(head(args))) &&
            head(head(args)).is_none().is_none()) {
            let _hi = xa_parse_fn_hdr(head(args), "Function error");
            xa_chk_shape_params(nth(1, args))
        } else {
            panic!("{}", "defun requires name, params, and body");
        }
    } else if (hn == "return-val") {
        if (n > 1) {
            panic!("{}", "return-val expects at most 1 arg");
        } else {
            true
        }
    } else if (hn == "future") {
        if (n == 1) {
            true
        } else {
            panic!("{}", "future expects 1 arg");
        }
    } else if (hn == "->>") {
        if (n < 1) {
            panic!("{}", "Syntax error: ->> requires at least 1 argument");
        } else {
            xa_chk_shape_thread_steps(tail(args))
        }
    } else {
        true
    }
}

/// Reports whether a lambda return type (or any slot of `(values ...)`) contains an unsupported `!` uniqueness annotation;
/// a dotted `(values i64 . str)` tail is no slot, so it is left to type validation's clean error.
pub fn xa_lam_ret_has_uniq_list_p(xs: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xa_type_is_unique_p(head(xs)))) {
        true
    } else {
        xa_lam_ret_has_uniq_list_p(tail(xs))
    }
}

/// Reports whether a lambda `-> RetType` annotation uses `!` uniqueness (including inside `(values ...)`).
pub fn xa_lam_ret_has_uniq_p(rt: Val) -> Val {
    if al_truthy(&(xa_type_is_unique_p(rt))) {
        true
    } else if (pairp(rt) &&
        symbolp(head(rt)) &&
        (string_downcase(head(rt).to_string()) == "values") &&
        pairp(tail(rt))) {
        xa_lam_ret_has_uniq_list_p(tail(rt))
    } else {
        None
    }
}

/// First half of special-form shape validation covering `if`, `let*`, quote/quasiquote forms, `setq`,
/// `while`, `lambda`, and `mv-let`.
pub fn xa_chk_shape_form_a(hn: Val, args: Val, n: Val) -> Val {
    if (hn == "if") {
        if ((n < 2) || (n > 3)) {
            panic!("{}", "Malformed if");
        } else {
            true
        }
    } else if ((hn == "let") || (hn == "par-let") || (hn == "let*")) {
        if (n < 2) {
            panic!("{}", concat("Malformed ", hn));
        } else {
            xa_chk_shape_let_bnds(head(args), hn)
        }
    } else if (hn == "quote") {
        if (n == 1) {
            true
        } else {
            panic!("{}", "quote expects 1 arg");
        }
    } else if (hn == "quasiquote") {
        if (n == 1) {
            true
        } else {
            panic!("{}", "quasiquote expects 1 arg");
        }
    } else if (hn == "unquote") {
        if (n == 1) {
            true
        } else {
            panic!("{}", "unquote expects 1 arg");
        }
    } else if (hn == "unquote-splicing") {
        if (n == 1) {
            true
        } else {
            panic!("{}", "unquote-splicing expects 1 arg");
        }
    } else if (hn == "setq") {
        if (n == 2).is_none() {
            panic!("{}", "Malformed setq");
        } else if (symbolp(head(args)) && head(args).is_none().is_none()) {
            true
        } else {
            panic!("{}", concat("setq target must be symbol: ", format_sexp(head(args))));
        }
    } else if (hn == "while") {
        if (n < 1) {
            panic!("{}", "Malformed while");
        } else {
            true
        }
    } else if (hn == "lambda") {
        if (n < 2) {
            panic!("{}", "lambda requires params and body");
        } else if (pairp(tail(args)) && symbolp(nth(1, args)) && ((nth(1, args)).to_string() == "->") && (n < 4)) {
            panic!("{}", "Malformed lambda: -> return type requires a body");
        } else if (pairp(tail(args)) &&
            symbolp(nth(1, args)) &&
            ((nth(1, args)).to_string() == "->") &&
            al_truthy(&(xa_lam_ret_has_uniq_p(nth(2, args))))) {
            panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda return type");
        } else {
            xa_chk_shape_lam_bind_params(head(args))
        }
    } else if ((hn == "bind") || (hn == "mv-let")) {
        if (n < 3) {
            panic!("{}", "mv-let requires vars, producer, and body");
        } else {
            xa_chk_shape_lam_bind_params(head(args))
        }
    } else {
        xa_chk_shape_form_b(hn, args, n)
    }
}

/// Enforces proper argument list and arity/shape invariants for all recognized special forms before expansion.
pub fn xa_chk_shape_form(hn: Val, args: Val) -> Val {
    if al_truthy(&(xa_chk_shape_special_p(hn))) {
        let n = xa_chk_plen(args, 0);
        if (n < 0) {
            panic!("{}", concat("Malformed ", concat(hn, ": improper argument list")));
        } else {
            xa_chk_shape_form_a(hn, args, n)
        }
    } else {
        true
    }
}

/// Runs shape, duplicate-binder, and internal-op checks on a compound user form before macro expansion.
pub fn xa_chk_internal_form(hd: Val, hn: Val, args: Val, istop: Val, rem: Val, allow_stash: Val) -> Val {
    let _shape = xa_chk_shape_form(hn, args);
    if (hn == "quote") {
        xa_check_internal_loop(rem, allow_stash)
    } else if (hn == "__xa_vec_lit") {
        if (xa_chk_plen(args, 0) < 0) {
            panic!("{}", "Malformed vector literal: improper argument list");
        } else {
            xa_check_internal_loop(rem, allow_stash)
        }
    } else {
        let _dup = xa_chk_dup_form(hn, args);
        xa_chk_internal_form_b(hd, hn, args, istop, rem, allow_stash)
    }
}

/// Pushes each element of a quasiquoted vector's element list onto a `(expr . depth)` worklist.
pub fn xa_chk_push_qq_list(xs: Val, d: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xa_chk_push_qq_list(tail(xs), d, cons(cons(head(xs), d), stk))
    } else {
        cons(cons(xs, d), stk)
    }
}

/// Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto the top-level-tagged
/// check stack.
pub fn xa_chk_push_qq_unq(stk: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let d = tail(it);
        if pairp(e).is_none() {
            xa_chk_push_qq_unq(rem, out)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
                xa_chk_push_qq_unq(xa_chk_push_qq_list(tl, d, rem), out)
            } else if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "unquote") ||
                    (string_downcase(hd.to_string()) == "unquote-splicing")) &&
                pairp(tl) &&
                tail(tl).is_none()) {
                if (d == 0) {
                    xa_chk_push_qq_unq(rem, cons(cons(head(tl), None), out))
                } else {
                    xa_chk_push_qq_unq(cons(cons(head(tl), (d - 1)), rem), out)
                }
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tl) &&
                tail(tl).is_none()) {
                xa_chk_push_qq_unq(cons(cons(head(tl), (d + 1)), rem), out)
            } else {
                xa_chk_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), out)
            }
        }
    }
}

/// Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto a flat symbol-check stack.
pub fn xa_chk_push_qq_unq_raw(stk: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let d = tail(it);
        if pairp(e).is_none() {
            xa_chk_push_qq_unq_raw(rem, out)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
                xa_chk_push_qq_unq_raw(xa_chk_push_qq_list(tl, d, rem), out)
            } else if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "unquote") ||
                    (string_downcase(hd.to_string()) == "unquote-splicing")) &&
                pairp(tl) &&
                tail(tl).is_none()) {
                if (d == 0) {
                    xa_chk_push_qq_unq_raw(rem, cons(head(tl), out))
                } else {
                    xa_chk_push_qq_unq_raw(cons(cons(head(tl), (d - 1)), rem), out)
                }
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tl) &&
                tail(tl).is_none()) {
                xa_chk_push_qq_unq_raw(cons(cons(head(tl), (d + 1)), rem), out)
            } else {
                xa_chk_push_qq_unq_raw(cons(cons(hd, d), cons(cons(tl, d), rem)), out)
            }
        }
    }
}

/// Validates `defmacro` parameter lists (including dotted rest params) against forbidden internal compiler names.
pub fn xa_chk_defmacro_params_bad(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if symbolp(ps) {
        if al_truthy(&(xa_chk_bad_bind_p(ps.to_string(), None))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", ps.to_string()));
        } else {
            true
        }
    } else if pairp(ps) {
        let p = head(ps);
        let _ok = if (symbolp(p) && al_truthy(&(xa_chk_bad_bind_p(p.to_string(), None)))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", p.to_string()))
        } else {
            true
        };
        xa_chk_defmacro_params_bad(tail(ps))
    } else {
        true
    }
}

/// Dispatches per-special-form traversal rules for the pre-expansion internal-op security and hygiene check; a top-level
/// `module` body is walked as top-level forms (as in the frontend scan), so its definitions get definition rules.
pub fn xa_chk_internal_form_b(hd: Val, hn: Val, args: Val, istop: Val, rem: Val, allow_stash: Val) -> Val {
    if ((hn == "quote") || (hn == "__xa_vec_lit")) {
        xa_check_internal_loop(rem, allow_stash)
    } else if (hn == "quasiquote") {
        if (pairp(args) && tail(args).is_none()) {
            xa_check_internal_loop(xa_chk_push_qq_unq(vec![cons(head(args), 0)], rem), allow_stash)
        } else {
            xa_check_internal_loop(rem, allow_stash)
        }
    } else if (al_truthy(&(istop)) && (hn == "defmacro")) {
        if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
            let _mok = if (symbolp(head(args)) && al_truthy(&(xa_chk_bad_bind_p(head(args).to_string(), None)))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", head(args).to_string()))
            } else {
                true
            };
            let _pok = xa_chk_defmacro_params_bad(nth(1, args));
            xa_check_internal_loop(xa_chk_push_exprs(tail(tail(args)), None, rem), allow_stash)
        } else {
            xa_check_internal_loop(rem, allow_stash)
        }
    } else if al_truthy(&(xa_chk_bad_op_head_opts(hn, allow_stash))) {
        panic!("{}", concat("Forbidden internal compiler op in user code: ", hd.to_string()));
    } else if (al_truthy(&(istop)) && (hn == "trait")) {
        xa_check_internal_loop(xa_chk_trait_args(args, rem), allow_stash)
    } else if (al_truthy(&(istop)) && (hn == "impl")) {
        if pairp(args) {
            let _dok = xa_chk_decl_loop(vec![head(args)]);
            xa_check_internal_loop(xa_chk_push_exprs(tail(args), true, rem), allow_stash)
        } else {
            xa_check_internal_loop(rem, allow_stash)
        }
    } else if ((hn == "let") || (hn == "par-let") || (hn == "let*")) {
        if pairp(args) {
            xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, xa_chk_let_bnds(head(args), rem)), allow_stash)
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if (hn == "cond") {
        xa_check_internal_loop(xa_chk_cond_cls(args, rem), allow_stash)
    } else if (hn == "case") {
        if pairp(args) {
            xa_check_internal_loop(cons(cons(head(args), None), xa_chk_case_cls(tail(args), rem)), allow_stash)
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if (hn == "match") {
        if pairp(args) {
            xa_check_internal_loop(cons(cons(head(args), None), xa_chk_match_cls(tail(args), rem)), allow_stash)
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if (hn == "recv-match") {
        xa_check_internal_loop(xa_chk_recv_cls(args, rem), allow_stash)
    } else if (hn == "lambda") {
        if pairp(args) {
            let _pok = xa_chk_typed_params(head(args));
            let lh = xa_parse_lambda_hdr(args);
            let _rok = (if al_truthy(&(nth(2, lh))) { xa_chk_decl_loop(vec![nth(3, lh)]) } else { true });
            xa_check_internal_loop(xa_chk_push_exprs(nth(4, lh), None, rem), allow_stash)
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if ((hn == "mv-let") || (hn == "bind")) {
        if pairp(args) {
            let _pok = xa_chk_typed_params(head(args));
            xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, rem), allow_stash)
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if ((hn == "setq") || (hn == "defvar")) {
        if pairp(args) {
            let vn = head(args);
            if symbolp(vn) {
                if al_truthy(&(xa_chk_bad_bind_p(vn.to_string(), (hn == "setq")))) {
                    panic!("{}", concat("Forbidden internal compiler op in user code: ", vn.to_string()));
                } else {
                    xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, rem), allow_stash)
                }
            } else {
                xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
            }
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if (al_truthy(&(istop)) &&
        ((hn == "defun") || (hn == "def") || (hn == "def-") || (hn == "defun-local"))) {
        let fn_ = (if pairp(args) { xa_def_hdr_name(head(args)) } else { None });
        if ((!fn_.is_none()) && pairp(tail(args)) && al_truthy(&(xa_chk_param_list_p(nth(1, args))))) {
            let _fnok = if al_truthy(&(xa_chk_bad_bind_p(fn_.to_string(), None))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", fn_.to_string()))
            } else {
                true
            };
            let _hdok = (if pairp(head(args)) { xa_chk_decl_loop(vec![head(args)]) } else { true });
            let _pok = xa_chk_typed_params(nth(1, args));
            let rest = tail(tail(args));
            if al_truthy(&(xa_defun_has_ret_p(rest))) {
                let _rok = xa_chk_decl_loop(vec![nth(1, rest)]);
                xa_check_internal_loop(xa_chk_push_exprs(tail(tail(rest)), None, rem), allow_stash)
            } else {
                xa_check_internal_loop(xa_chk_push_exprs(rest, None, rem), allow_stash)
            }
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if (al_truthy(&(istop)) &&
        ((hn == "defstruct") || (hn == "struct") || (hn == "data") || (hn == "type"))) {
        let _dok = xa_chk_decl_loop(xa_chk_push_list(args, None));
        xa_check_internal_loop(rem, allow_stash)
    } else if (al_truthy(&(istop)) && (hn == "export")) {
        xa_check_internal_loop(xa_chk_syms_or_exprs(args, None, rem), allow_stash)
    } else if (al_truthy(&(istop)) && ((hn == "extern-c") || (hn == "export-c"))) {
        let _dok = xa_chk_decl_loop(xa_chk_push_list(args, None));
        xa_check_internal_loop(rem, allow_stash)
    } else if (al_truthy(&(istop)) && (hn == "module") && pairp(args) && al_truthy(&(xa_proper_list_p(args)))) {
        xa_check_internal_loop(cons(cons(head(args), None), xa_chk_push_exprs(tail(args), true, rem)), allow_stash)
    } else {
        xa_check_internal_loop(xa_chk_push_proper_exprs(args, None, rem), allow_stash)
    }
}

/// Explicit-stack driver checking all user forms for malformed special forms, duplicate binders, and
/// forbidden `__xa_*` ops.
pub fn xa_check_internal_loop(stk: Val, allow_stash: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let istop = tail(top);
        if symbolp(expr) {
            let sn = expr.to_string();
            if al_truthy(&(xa_chk_bad_val_sym_p(sn))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", sn));
            } else {
                xa_check_internal_loop(rem, allow_stash)
            }
        } else if pairp(expr).is_none() {
            xa_check_internal_loop(rem, allow_stash)
        } else {
            let hd = head(expr);
            if symbolp(hd) {
                xa_chk_internal_form(hd, string_downcase(hd.to_string()), tail(expr), istop, rem, allow_stash)
            } else {
                xa_check_internal_loop(xa_chk_push_proper_exprs(expr, None, rem), allow_stash)
            }
        }
    }
}

/// Preflight gate ensuring forms contain no malformed special forms, duplicate binders, or internal ops
/// (optionally allowing host stash ops in trusted evaluator builds).
pub fn xa_check_no_internal_ops_opts(forms: Val, allow_stash: Val) -> Val {
    xa_check_internal_loop(xa_chk_push_exprs(forms, true, None), allow_stash)
}

/// Preflight gate ensuring raw user code contains no malformed special forms, duplicate binders, or internal
/// `__xa_*` ops.
pub fn xa_check_no_internal_ops(forms: Val) -> Val {
    xa_check_no_internal_ops_opts(forms, None)
}

/// Lightweight explicit-stack scan rejecting forbidden `__xa_*` symbols without re-running full special-form
/// shape checks.
pub fn xa_chk_int_syms_loop(stk: Val, allow_stash: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            let sn = e.to_string();
            if al_truthy(&(xa_chk_bad_val_sym_p(sn))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", sn));
            } else {
                xa_chk_int_syms_loop(rem, allow_stash)
            }
        } else if pairp(e).is_none() {
            xa_chk_int_syms_loop(rem, allow_stash)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if symbolp(hd) {
                let hn = string_downcase(hd.to_string());
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_chk_int_syms_loop(rem, allow_stash)
                } else if (hn == "quasiquote") {
                    if (pairp(tl) && tail(tl).is_none()) {
                        xa_chk_int_syms_loop(xa_chk_push_qq_unq_raw(vec![cons(head(tl), 0)], rem), allow_stash)
                    } else {
                        xa_chk_int_syms_loop(rem, allow_stash)
                    }
                } else if al_truthy(&(xa_chk_bad_op_head_opts(hn, allow_stash))) {
                    panic!("{}", concat("Forbidden internal compiler op in user code: ", hd.to_string()));
                } else {
                    xa_chk_int_syms_loop(xa_chk_push_list(tl, rem), allow_stash)
                }
            } else {
                xa_chk_int_syms_loop(xa_chk_push_list(e, rem), allow_stash)
            }
        }
    }
}

/// Post-module/macro guard ensuring expanded code introduces no forbidden `__xa_*` references
/// (optionally allowing host stash ops in trusted evaluator builds).
pub fn xa_check_no_internal_syms_only_opts(forms: Val, allow_stash: Val) -> Val {
    xa_chk_int_syms_loop(xa_chk_push_list(forms, None), allow_stash)
}

/// Post-module/macro guard ensuring expanded code introduces no forbidden user-facing `__xa_*` symbol references.
pub fn xa_check_no_internal_syms_only(forms: Val) -> Val {
    xa_check_no_internal_syms_only_opts(forms, None)
}

/// Recognizes reserved `xa-std-*`, `xa-pvec-*`, and `__xa_*` internal names that sandboxed code may not redefine.
pub fn xa_sb_std_or_int_name_p(s: Val) -> Val {
    let low = string_downcase(s);
    (
        (
            (low.len() >= 7) &&
            ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")
        ) ||
        (
            (
                (low.len() >= 8) &&
                ((&low[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-pvec-")
            ) ||
            (
                (low.len() >= 5) &&
                ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
            )
        )
    )
}

/// Sandbox preflight rejecting top-level definitions that attempt to shadow `xa-std-*` or `__xa_*` names.
pub fn xa_sb_check_no_std_redef(forms: Val) -> Val {
    if forms.is_none() {
        true
    } else {
        let f0 = head(forms);
        let f = if (pairp(f0) && (head(f0) == sym("__xa_mod_top")) && pairp(tail(tail(f0)))) {
            nth(2, f0)
        } else {
            f0
        };
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "defun") ||
                (hn == "defun-local") ||
                (hn == "def") ||
                (hn == "def-") ||
                (hn == "defvar")) {
                let nm = (if pairp(tail(f)) { xa_def_hdr_name(nth(1, f)) } else { None });
                if ((!nm.is_none()) && al_truthy(&(xa_sb_std_or_int_name_p(nm.to_string())))) {
                    panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
                } else {
                    xa_sb_check_no_std_redef(tail(forms))
                }
            } else {
                xa_sb_check_no_std_redef(tail(forms))
            }
        } else {
            xa_sb_check_no_std_redef(tail(forms))
        }
    }
}

/// Verifies a list is proper and bounded by `lim` elements under sandbox AST resource limits.
pub fn xa_sb_check_proper_list(xs: Val, lim: Val) -> Val {
    if xs.is_none() {
        true
    } else if (lim <= 0) {
        panic!("{}", "Sandbox quoted literal too large");
    } else if pairp(xs) {
        xa_sb_check_proper_list(tail(xs), (lim - 1))
    } else {
        panic!("{}", "Sandbox improper list in code position");
    }
}

/// Explicit-stack quota checker bounding quoted-datum size (<=4096 conses) and nesting depth (<=128) in sandbox mode.
pub fn xa_sb_check_quoted_loop(qstk: Val, qcnt: Val) -> Val {
    if (qcnt > 4096) {
        panic!("{}", "Sandbox quoted literal too large");
    } else if qstk.is_none() {
        qcnt
    } else {
        let top = head(qstk);
        let rem = tail(qstk);
        let val = head(top);
        let d = tail(top);
        if (d > 128) {
            panic!("{}", "Sandbox AST depth limit exceeded");
        } else if pairp(val) {
            let s1 = cons(cons(tail(val), d), rem);
            xa_sb_check_quoted_loop(cons(cons(head(val), (d + 1)), s1), (qcnt + 1))
        } else {
            xa_sb_check_quoted_loop(rem, qcnt)
        }
    }
}

/// Validates a quoted literal against sandbox depth/size caps and charges its nodes to the 32,768 total AST budget.
pub fn xa_sb_check_quoted(datum: Val, depth: Val, nodes: Val) -> Val {
    let qcnt = xa_sb_check_quoted_loop(vec![cons(datum, depth)], 0);
    let nn = (nodes + (qcnt + 1));
    if (nn > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else {
        nn
    }
}

/// Walks a quasiquoted `__xa_vec_lit` element list under sandbox quotas, queueing depth-0 `,@` splices as code
/// and other elements individually without treating tail sublists as dotted unquote/quasiquote forms.
pub fn xa_sb_check_qq_vec(xs: Val, d: Val, qqd: Val, qstk: Val, astk: Val, nodes: Val, qcnt: Val) -> Val {
    if (qcnt > 4096) {
        panic!("{}", "Sandbox quoted literal too large");
    } else if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if xs.is_none() {
        xa_sb_check_qq_loop(qstk, astk, nodes, qcnt)
    } else if pairp(xs).is_none() {
        panic!("{}", "Malformed vector literal");
    } else {
        let el = head(xs);
        let rest = tail(xs);
        if ((qqd == 0) &&
            pairp(el) &&
            symbolp(head(el)) &&
            (string_downcase(head(el).to_string()) == "unquote-splicing")) {
            if xa_qq_one_arg_p(tail(el)).is_none() {
                panic!("{}", "Sandbox improper list in code position");
            } else {
                xa_sb_check_qq_vec(rest, d, qqd, qstk, cons(cons(nth(1, el), (d + 1)), astk), (nodes + 2), (qcnt + 1))
            }
        } else {
            xa_sb_check_qq_vec(rest, d, qqd, cons(vec![el, (d + 1), qqd], qstk), astk, (nodes + 1), (qcnt + 1))
        }
    }
}

/// Sandbox AST quota validator for `quasiquote` templates that bounds literal nodes while queueing depth-0 unquotes.
pub fn xa_sb_check_qq_loop(qstk: Val, astk: Val, nodes: Val, qcnt: Val) -> Val {
    if (qcnt > 4096) {
        panic!("{}", "Sandbox quoted literal too large");
    } else if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if qstk.is_none() {
        cons(astk, nodes)
    } else {
        let top = head(qstk);
        let rem = tail(qstk);
        let val = nth(0, top);
        let d = nth(1, top);
        let qqd = nth(2, top);
        if (d > 128) {
            panic!("{}", "Sandbox AST depth limit exceeded");
        } else if pairp(val).is_none() {
            xa_sb_check_qq_loop(rem, astk, (nodes + 1), qcnt)
        } else {
            let hd = head(val);
            let tl = tail(val);
            if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
                xa_sb_check_qq_vec(tl, d, qqd, rem, astk, (nodes + 1), (qcnt + 1))
            } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "unquote")) {
                if xa_qq_one_arg_p(tl).is_none() {
                    panic!("{}", "Sandbox improper list in code position");
                } else if (qqd == 0) {
                    xa_sb_check_qq_loop(rem, cons(cons(head(tl), (d + 1)), astk), (nodes + 2), qcnt)
                } else {
                    xa_sb_check_qq_loop(cons(vec![head(tl), (d + 1), (qqd - 1)], rem), astk, (nodes + 1), (qcnt + 1))
                }
            } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "unquote-splicing")) {
                if xa_qq_one_arg_p(tl).is_none() {
                    panic!("{}", "Sandbox improper list in code position");
                } else if (qqd == 0) {
                    panic!("{}", "unquote-splicing (,@) only valid inside list quasiquote");
                } else {
                    xa_sb_check_qq_loop(cons(vec![head(tl), (d + 1), (qqd - 1)], rem), astk, (nodes + 1), (qcnt + 1))
                }
            } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "quasiquote")) {
                if xa_qq_one_arg_p(tl).is_none() {
                    panic!("{}", "Sandbox improper list in code position");
                } else {
                    xa_sb_check_qq_loop(cons(vec![head(tl), (d + 1), (qqd + 1)], rem), astk, (nodes + 1), (qcnt + 1))
                }
            } else if ((qqd == 0) &&
                pairp(hd) &&
                symbolp(head(hd)) &&
                (string_downcase(head(hd).to_string()) == "unquote-splicing")) {
                if xa_qq_one_arg_p(tail(hd)).is_none() {
                    panic!("{}", "Sandbox improper list in code position");
                } else {
                    xa_sb_check_qq_loop(cons(vec![tl, d, 0], rem), cons(cons(nth(1, hd), (d + 1)), astk), (nodes + 2), (qcnt + 1))
                }
            } else {
                let s1 = cons(vec![tl, d, qqd], rem);
                xa_sb_check_qq_loop(cons(vec![hd, (d + 1), qqd], s1), astk, (nodes + 1), (qcnt + 1))
            }
        }
    }
}

/// Pushes a proper list's elements onto the sandbox AST check stack while enforcing the 32,768-node budget.
pub fn xa_sb_push_list_checked(xs: Val, depth: Val, stk: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if xs.is_none() {
        cons(stk, nodes)
    } else if pairp(xs).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        xa_sb_push_list_checked(tail(xs), depth, cons(cons(head(xs), depth), stk), (nodes + 1))
    }
}

/// Validates type/struct declaration subtrees against sandbox proper-list, depth (<=128), and total node limits.
pub fn xa_sb_check_decl_loop(dstk: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if dstk.is_none() {
        nodes
    } else {
        let top = head(dstk);
        let rem = tail(dstk);
        let node = head(top);
        let d = tail(top);
        if (d > 128) {
            panic!("{}", "Sandbox AST depth limit exceeded");
        } else if pairp(node).is_none() {
            xa_sb_check_decl_loop(rem, (nodes + 1))
        } else {
            let pr = xa_sb_push_list_checked(node, (d + 1), rem, (nodes + 1));
            xa_sb_check_decl_loop(head(pr), tail(pr))
        }
    }
}

/// Validates `let`/`let*` bindings and optional type annotations under sandbox AST depth and node caps.
pub fn xa_sb_check_let_bnds(bnds: Val, depth: Val, stk: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if bnds.is_none() {
        cons(stk, nodes)
    } else if pairp(bnds).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || pairp(tail(b)).is_none() || (!tail(tail(b)).is_none())) {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let lhs = head(b);
            let rhs = nth(1, b);
            if symbolp(lhs) {
                xa_sb_check_let_bnds(tail(bnds), depth, cons(cons(rhs, (depth + 2)), stk), (nodes + 2))
            } else if (pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && tail(tail(lhs)).is_none()) {
                let nn = xa_sb_check_decl_loop(vec![cons(nth(1, lhs), (depth + 2))], (nodes + 2));
                xa_sb_check_let_bnds(tail(bnds), depth, cons(cons(rhs, (depth + 2)), stk), nn)
            } else {
                panic!("{}", "Sandbox improper list in code position");
            }
        }
    }
}

/// Validates `cond` clause shapes and charges their subexpressions to the sandbox AST node budget.
pub fn xa_sb_check_cond_cls(cls: Val, depth: Val, stk: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if cls.is_none() {
        cons(stk, nodes)
    } else if pairp(cls).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let pr = xa_sb_push_list_checked(cl, (depth + 2), stk, (nodes + 1));
            xa_sb_check_cond_cls(tail(cls), depth, head(pr), tail(pr))
        }
    }
}

/// Validates `case` key datums as quoted literals and queues clause bodies under sandbox AST caps.
pub fn xa_sb_check_case_cls(cls: Val, depth: Val, stk: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if cls.is_none() {
        cons(stk, nodes)
    } else if pairp(cls).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let nn = xa_sb_check_quoted(head(cl), (depth + 2), (nodes + 1));
            let pr = xa_sb_push_list_checked(tail(cl), (depth + 2), stk, nn);
            xa_sb_check_case_cls(tail(cls), depth, head(pr), tail(pr))
        }
    }
}

/// Pushes pattern constructor arguments onto the sandbox pattern-complexity stack while counting `or` arity.
pub fn xa_sb_push_pat_args(xs: Val, depth: Val, ordepth: Val, pstk: Val, nodes: Val, arms: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if xs.is_none() {
        vec![pstk, nodes, arms]
    } else if pairp(xs).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        xa_sb_push_pat_args(tail(xs), depth, ordepth, cons(vec![head(xs), depth, ordepth], pstk), (nodes + 1), (arms + 1))
    }
}

/// Enforces sandbox limits on match patterns: depth <=128, `or` arity <=16, `or` nesting <=4, and Cartesian
/// product <=64.
pub fn xa_sb_check_pat_loop(pstk: Val, nodes: Val, orprod: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if pstk.is_none() {
        cons(nodes, orprod)
    } else {
        let top = head(pstk);
        let rem = tail(pstk);
        let pat = nth(0, top);
        let d = nth(1, top);
        let od = nth(2, top);
        if (d > 128) {
            panic!("{}", "Sandbox AST depth limit exceeded");
        } else if pairp(pat).is_none() {
            xa_sb_check_pat_loop(rem, (nodes + 1), orprod)
        } else {
            let hd = head(pat);
            if symbolp(hd) {
                let hn = string_downcase(hd.to_string());
                if (hn == "quote") {
                    if (pairp(tail(pat)).is_none() || (!tail(tail(pat)).is_none())) {
                        panic!("{}", "Sandbox improper list in code position");
                    } else {
                        let nn = xa_sb_check_quoted(nth(1, pat), (d + 1), (nodes + 1));
                        xa_sb_check_pat_loop(rem, nn, orprod)
                    }
                } else if (hn == "__xa_vec_lit") {
                    let _ok = xa_sb_check_proper_list(tail(pat), 4096);
                    let nn = xa_sb_check_quoted(tail(pat), (d + 1), (nodes + 1));
                    xa_sb_check_pat_loop(rem, nn, orprod)
                } else if (hn == "or") {
                    let nod = (od + 1);
                    let pr = xa_sb_push_pat_args(tail(pat), (d + 1), nod, rem, (nodes + 1), 0);
                    let arms = nth(2, pr);
                    let mult = (if (arms > 1) { arms } else { 1 });
                    let nprod = (orprod * mult);
                    if ((arms > 16) || (nod > 4) || (nprod > 64)) {
                        panic!("{}", "Sandbox match complexity limit exceeded: pattern or-expansion limit exceeded");
                    } else {
                        xa_sb_check_pat_loop(head(pr), nth(1, pr), nprod)
                    }
                } else {
                    let pr = xa_sb_push_pat_args(tail(pat), (d + 1), od, rem, (nodes + 1), 0);
                    xa_sb_check_pat_loop(head(pr), nth(1, pr), orprod)
                }
            } else {
                let pr = xa_sb_push_pat_args(pat, (d + 1), od, rem, (nodes + 1), 0);
                xa_sb_check_pat_loop(head(pr), nth(1, pr), orprod)
            }
        }
    }
}

/// Validates all `match` clauses under sandbox pattern-expansion (total product <=256) and AST node caps.
pub fn xa_sb_check_match_cls(cls: Val, depth: Val, stk: Val, nodes: Val, ormult: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if cls.is_none() {
        vec![stk, nodes, ormult]
    } else if pairp(cls).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let ppr = xa_sb_check_pat_loop(vec![vec![head(cl), (depth + 2), 0]], (nodes + 1), 1);
            let nn = head(ppr);
            let nm = (if (tail(ppr) > 1) { (ormult + tail(ppr)) } else { ormult });
            if (nm > 256) {
                panic!("{}", "Sandbox match complexity limit exceeded");
            } else {
                let pr = xa_sb_push_list_checked(tail(cl), (depth + 2), stk, nn);
                xa_sb_check_match_cls(tail(cls), depth, head(pr), tail(pr), nm)
            }
        }
    }
}

/// Validates `recv-match` patterns, `:when` guards, bodies, and `:after` arms under sandbox complexity limits.
pub fn xa_sb_check_recv_cls(cls: Val, depth: Val, stk: Val, nodes: Val, ormult: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if cls.is_none() {
        vec![stk, nodes, ormult]
    } else if pairp(cls).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let pat = head(cl);
            if (pairp(pat) && symbolp(head(pat)) && (string_downcase(head(pat).to_string()) == ":after")) {
                let pr1 = xa_sb_push_list_checked(tail(pat), (depth + 2), stk, (nodes + 1));
                let pr2 = xa_sb_push_list_checked(tail(cl), (depth + 2), head(pr1), tail(pr1));
                xa_sb_check_recv_cls(tail(cls), depth, head(pr2), tail(pr2), ormult)
            } else {
                let ppr = xa_sb_check_pat_loop(vec![vec![pat, (depth + 2), 0]], (nodes + 1), 1);
                let nn = head(ppr);
                let nm = (if (tail(ppr) > 1) { (ormult + tail(ppr)) } else { ormult });
                if (nm > 256) {
                    panic!("{}", "Sandbox match complexity limit exceeded");
                } else {
                    let rest = tail(cl);
                    let exprs = if (pairp(rest) && symbolp(head(rest)) && (string_downcase(head(rest).to_string()) == ":when")) {
                        tail(rest)
                    } else {
                        rest
                    };
                    let pr = xa_sb_push_list_checked(exprs, (depth + 2), stk, nn);
                    xa_sb_check_recv_cls(tail(cls), depth, head(pr), tail(pr), nm)
                }
            }
        }
    }
}

/// Validates typed `lambda`/`bind`/`mv-let` binders (bare symbols or 2-element `(sym Type)` pairs) under sandbox AST limits.
pub fn xa_sb_check_lam_params(ps: Val, depth: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if ps.is_none() {
        nodes
    } else if pairp(ps).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let p = head(ps);
        if symbolp(p) {
            xa_sb_check_lam_params(tail(ps), depth, (nodes + 1))
        } else if (pairp(p) && symbolp(head(p)) && pairp(tail(p)) && tail(tail(p)).is_none()) {
            let nn = xa_sb_check_decl_loop(vec![cons(nth(1, p), (depth + 2))], (nodes + 1));
            xa_sb_check_lam_params(tail(ps), depth, nn)
        } else {
            panic!("{}", "Sandbox improper list in code position");
        }
    }
}

/// Validates typed `defun` parameters (including optional type expressions and refinement predicates) under
/// sandbox caps.
pub fn xa_sb_check_typed_params(ps: Val, depth: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if ps.is_none() {
        nodes
    } else if pairp(ps).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let p = head(ps);
        if symbolp(p) {
            xa_sb_check_typed_params(tail(ps), depth, (nodes + 1))
        } else if (pairp(p) && symbolp(head(p)) && pairp(tail(p))) {
            if tail(tail(p)).is_none() {
                let nn = xa_sb_check_decl_loop(vec![cons(nth(1, p), (depth + 2))], (nodes + 1));
                xa_sb_check_typed_params(tail(ps), depth, nn)
            } else if tail(tail(tail(p))).is_none() {
                let nn = xa_sb_check_decl_loop(vec![cons(nth(1, p), (depth + 2))], (nodes + 1));
                let nn2 = xa_sb_ast_loop(vec![cons(nth(2, p), (depth + 2))], nn, 0);
                xa_sb_check_typed_params(tail(ps), depth, nn2)
            } else {
                panic!("{}", "Sandbox improper list in code position");
            }
        } else {
            panic!("{}", "Sandbox improper list in code position");
        }
    }
}

/// Ensures sandboxed `data` declarations do not define ADT variants shadowing `xa-std-*` or `__xa_*` names.
pub fn xa_sb_check_data_vars(vs: Val) -> Val {
    if vs.is_none() {
        true
    } else if pairp(vs).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let v = head(vs);
        let vn = (if symbolp(v) { v.to_string() } else { (if (pairp(v) && symbolp(head(v))) { head(v).to_string() } else { "" }) });
        if ((vn.len() > 0) && al_truthy(&(xa_sb_std_or_int_name_p(vn)))) {
            panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
        } else {
            xa_sb_check_data_vars(tail(vs))
        }
    }
}

/// Per-special-form sandbox AST validator checking proper-list shapes, stdlib redefinition bans, and complexity caps.
pub fn xa_sb_ast_form(hd: Val, hn: Val, args: Val, depth: Val, rem: Val, nodes: Val, ormult: Val) -> Val {
    if (hn == "quote") {
        if (pairp(args).is_none() || (!tail(args).is_none())) {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let nn = xa_sb_check_quoted(head(args), (depth + 1), nodes);
            xa_sb_ast_loop(rem, nn, ormult)
        }
    } else if (hn == "quasiquote") {
        if (pairp(args).is_none() || (!tail(args).is_none())) {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let qpr = xa_sb_check_qq_loop(vec![vec![head(args), (depth + 1), 0]], rem, (nodes + 1), 0);
            xa_sb_ast_loop(head(qpr), tail(qpr), ormult)
        }
    } else if (hn == "__xa_vec_lit") {
        let _ok = xa_sb_check_proper_list(args, 4096);
        let nn = xa_sb_check_quoted(args, (depth + 1), nodes);
        xa_sb_ast_loop(rem, nn, ormult)
    } else if ((hn == "let") || (hn == "let*")) {
        if pairp(args).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let bpr = xa_sb_check_let_bnds(head(args), depth, rem, nodes);
            let pr = xa_sb_push_list_checked(tail(args), (depth + 1), head(bpr), tail(bpr));
            xa_sb_ast_loop(head(pr), tail(pr), ormult)
        }
    } else if (hn == "cond") {
        let pr = xa_sb_check_cond_cls(args, depth, rem, nodes);
        xa_sb_ast_loop(head(pr), tail(pr), ormult)
    } else if (hn == "case") {
        if pairp(args).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let cpr = xa_sb_check_case_cls(tail(args), depth, cons(cons(head(args), (depth + 1)), rem), (nodes + 1));
            xa_sb_ast_loop(head(cpr), tail(cpr), ormult)
        }
    } else if (hn == "match") {
        if pairp(args).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let mpr = xa_sb_check_match_cls(tail(args), depth, cons(cons(head(args), (depth + 1)), rem), (nodes + 1), ormult);
            xa_sb_ast_loop(nth(0, mpr), nth(1, mpr), nth(2, mpr))
        }
    } else if (hn == "recv-match") {
        let rpr = xa_sb_check_recv_cls(args, depth, rem, (nodes + 1), ormult);
        xa_sb_ast_loop(nth(0, rpr), nth(1, rpr), nth(2, rpr))
    } else if (hn == "lambda") {
        if pairp(args).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let nn = xa_sb_check_lam_params(head(args), depth, nodes);
            let lh = xa_parse_lambda_hdr(args);
            let rn = if al_truthy(&(nth(2, lh))) {
                xa_sb_check_decl_loop(vec![cons(nth(3, lh), (depth + 1))], nn)
            } else {
                nn
            };
            let pr = xa_sb_push_list_checked(nth(4, lh), (depth + 1), rem, rn);
            xa_sb_ast_loop(head(pr), tail(pr), ormult)
        }
    } else if ((hn == "mv-let") || (hn == "bind")) {
        if pairp(args).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let nn = xa_sb_check_lam_params(head(args), depth, nodes);
            let pr = xa_sb_push_list_checked(tail(args), (depth + 1), rem, nn);
            xa_sb_ast_loop(head(pr), tail(pr), ormult)
        }
    } else if ((hn == "defun") || (hn == "def") || (hn == "def-") || (hn == "defun-local")) {
        let fn0 = (if pairp(args) { xa_def_hdr_name(head(args)) } else { None });
        if (pairp(args).is_none() || fn0.is_none() || pairp(tail(args)).is_none()) {
            panic!("{}", "Sandbox improper list in code position");
        } else if al_truthy(&(xa_sb_std_or_int_name_p(fn0.to_string()))) {
            panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
        } else {
            let hn0 = if pairp(head(args)) {
                xa_sb_check_decl_loop(vec![cons(head(args), (depth + 1))], (nodes + 1))
            } else {
                (nodes + 1)
            };
            let pn = xa_sb_check_typed_params(nth(1, args), depth, hn0);
            let rest = tail(tail(args));
            if al_truthy(&(xa_defun_has_ret_p(rest))) {
                let rn = xa_sb_check_decl_loop(vec![cons(nth(1, rest), (depth + 1))], pn);
                let pr = xa_sb_push_list_checked(tail(tail(rest)), (depth + 1), rem, rn);
                xa_sb_ast_loop(head(pr), tail(pr), ormult)
            } else {
                let pr = xa_sb_push_list_checked(rest, (depth + 1), rem, pn);
                xa_sb_ast_loop(head(pr), tail(pr), ormult)
            }
        }
    } else if (hn == "defvar") {
        if (pairp(args).is_none() || symbolp(head(args)).is_none()) {
            panic!("{}", "Sandbox improper list in code position");
        } else if al_truthy(&(xa_sb_std_or_int_name_p(head(args).to_string()))) {
            panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
        } else {
            let pr = xa_sb_push_list_checked(tail(args), (depth + 1), rem, (nodes + 1));
            xa_sb_ast_loop(head(pr), tail(pr), ormult)
        }
    } else if ((hn == "defstruct") || (hn == "struct") || (hn == "data") || (hn == "type")) {
        if (pairp(args).is_none() ||
            (symbolp(head(args)).is_none() && (!(pairp(head(args)) && symbolp(head(head(args))))))) {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let tn0 = (if symbolp(head(args)) { head(args) } else { head(head(args)) });
            if al_truthy(&(xa_sb_std_or_int_name_p(tn0.to_string()))) {
                panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
            } else {
                let _dok = (if (hn == "data") { xa_sb_check_data_vars(tail(args)) } else { true });
                let dpr = xa_sb_push_list_checked((if pairp(head(args)) { args } else { tail(args) }), (depth + 1), None, (nodes + 1));
                let nn = xa_sb_check_decl_loop(head(dpr), tail(dpr));
                xa_sb_ast_loop(rem, nn, ormult)
            }
        }
    } else {
        let pr = xa_sb_push_list_checked(args, (depth + 1), rem, nodes);
        xa_sb_ast_loop(head(pr), tail(pr), ormult)
    }
}

/// Explicit-stack sandbox AST validation driver enforcing max depth (128), max nodes (32,768), and match expansion caps.
pub fn xa_sb_ast_loop(stk: Val, nodes: Val, ormult: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if stk.is_none() {
        nodes
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let node = head(top);
        let depth = tail(top);
        if (depth > 128) {
            panic!("{}", "Sandbox AST depth limit exceeded");
        } else if pairp(node).is_none() {
            xa_sb_ast_loop(rem, nodes, ormult)
        } else {
            let hd = head(node);
            if symbolp(hd) {
                xa_sb_ast_form(hd, string_downcase(hd.to_string()), tail(node), depth, rem, nodes, ormult)
            } else {
                let pr = xa_sb_push_list_checked(node, (depth + 1), rem, nodes);
                xa_sb_ast_loop(head(pr), tail(pr), ormult)
            }
        }
    }
}

/// Entry point validating raw user forms against all sandbox AST resource and redefinition invariants.
pub fn xa_sb_validate_ast(forms: Val) -> Val {
    let init = xa_sb_push_list_checked(forms, 0, None, 0);
    xa_sb_ast_loop(head(init), tail(init), 0)
}

/// Pushes expressions tagged with lexical bound-var set and top-level flag onto the `--pure` syntax check stack.
pub fn xa_pure_push_items(xs: Val, bnd: Val, istop: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_pure_push_items(tail(xs), bnd, istop, cons(vec![head(xs), bnd, istop], stk))
    }
}

/// Extracts parameter symbol names (from bare or typed specs) to extend lexical scope during `--pure` checking.
pub fn xa_pure_param_names(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        let sym0 = (if pairp(p) { head(p) } else { p });
        let nacc = (if symbolp(sym0) { cons(sym0, acc) } else { acc });
        xa_pure_param_names(tail(ps), nacc)
    }
}

/// Queues parameter refinement predicates onto the `--pure` syntax check stack under the function's parameter scope.
pub fn xa_pure_push_param_preds(ps: Val, bnd: Val, stk: Val) -> Val {
    if ps.is_none() {
        stk
    } else {
        let p = head(ps);
        let ns = if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            cons(vec![nth(2, p), bnd, None], stk)
        } else {
            stk
        };
        xa_pure_push_param_preds(tail(ps), bnd, ns)
    }
}

/// Queues `let`/`par-let` initializer RHSs under outer scope and body forms under the extended lexical scope.
pub fn xa_pure_push_let(bnds: Val, bnd: Val, body: Val, stk: Val, acc: Val) -> Val {
    if bnds.is_none() {
        xa_pure_push_items(body, xa_sym_set_add_list(acc, bnd), None, stk)
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b))) {
            let bv = xa_mac_bnd_var(b);
            let nacc = (if symbolp(bv) { cons(bv, acc) } else { acc });
            xa_pure_push_let(tail(bnds), bnd, body, cons(vec![nth(1, b), bnd, None], stk), nacc)
        } else {
            xa_pure_push_let(tail(bnds), bnd, body, stk, acc)
        }
    }
}

/// Queues `let*` initializer RHSs sequentially with incrementally extended lexical scope before checking the body.
pub fn xa_pure_push_letstar(bnds: Val, bnd: Val, body: Val, stk: Val) -> Val {
    if bnds.is_none() {
        xa_pure_push_items(body, bnd, None, stk)
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b))) {
            let bv = xa_mac_bnd_var(b);
            let nbnd = (if symbolp(bv) { xa_avl_put(bv.to_string(), true, bnd) } else { bnd });
            xa_pure_push_letstar(tail(bnds), nbnd, body, cons(vec![nth(1, b), bnd, None], stk))
        } else {
            xa_pure_push_letstar(tail(bnds), bnd, body, stk)
        }
    }
}

/// Queues all test and body subforms of `cond` clauses onto the `--pure` syntax check stack.
pub fn xa_pure_push_cond(cls: Val, bnd: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        let ns = (if pairp(cl) { xa_pure_push_items(cl, bnd, None, stk) } else { stk });
        xa_pure_push_cond(tail(cls), bnd, ns)
    }
}

/// Queues `case` clause body expressions for `--pure` syntax checking while skipping datum keys.
pub fn xa_pure_push_case(cls: Val, bnd: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        let ns = (if pairp(cl) { xa_pure_push_items(tail(cl), bnd, None, stk) } else { stk });
        xa_pure_push_case(tail(cls), bnd, ns)
    }
}

/// Queues `match`/`recv-match` clause guards, bodies, and `:after` timeouts with pattern-bound variables in scope.
pub fn xa_pure_push_match(cls: Val, bnd: Val, isrecv: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_pure_push_match(tail(cls), bnd, isrecv, stk)
        } else {
            let pat = head(cl);
            let crest = tail(cl);
            if (al_truthy(&(isrecv)) &&
                pairp(pat) &&
                symbolp(head(pat)) &&
                (string_downcase(head(pat).to_string()) == ":after")) {
                let s1 = (if pairp(tail(pat)) { cons(vec![nth(1, pat), bnd, None], stk) } else { stk });
                xa_pure_push_match(tail(cls), bnd, isrecv, xa_pure_push_items(crest, bnd, None, s1))
            } else {
                let pvs = xa_mac_avl_vals_stk(vec![xa_mac_pat_flat_vars_loop(vec![pat], None, None, None)], None);
                let pbnd = xa_sym_set_add_list(pvs, bnd);
                let exprs = if (pairp(crest) && symbolp(head(crest)) && (string_downcase(head(crest).to_string()) == ":when")) {
                    tail(crest)
                } else {
                    crest
                };
                xa_pure_push_match(tail(cls), bnd, isrecv, xa_pure_push_items(exprs, pbnd, None, stk))
            }
        }
    }
}

/// Recognizes declarative top-level forms (`import`, `export`, `struct`, `data`, internal metas) skipped by
/// `--pure` checking.
pub fn xa_pure_top_skip_p(hn: Val) -> Val {
    (
        (hn == "import") ||
        (
            (hn == "export") ||
            (
                (hn == "extern-c") ||
                (
                    (hn == "export-c") ||
                    (
                        (hn == "defstruct") ||
                        (
                            (hn == "struct") ||
                            (
                                (hn == "data") ||
                                (
                                    (hn == "type") ||
                                    (
                                        (hn == "__xa_struct_meta") ||
                                        ((hn == "__xa_data_meta") || ((hn == "__xa_type_meta") || (hn == "__xa_mod_priv_meta")))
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

/// Explicit-stack `--pure` syntax gate rejecting imperative forms (`defvar`, `setq`, `while`) and typed
/// `lambda`/`bind` params.
pub fn xa_pure_syntax_loop(stk: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let expr = nth(0, it);
        let bnd = nth(1, it);
        let istop = nth(2, it);
        if pairp(expr).is_none() {
            xa_pure_syntax_loop(rem)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_pure_syntax_loop(xa_pure_push_items(expr, bnd, None, rem))
            } else {
                let raw = hd.to_string();
                let hn = string_downcase(raw);
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_pure_syntax_loop(rem)
                } else if (hn == "quasiquote") {
                    if (pairp(args) && tail(args).is_none()) {
                        xa_pure_syntax_loop(cons(vec![xa_qq_expand_args(args), bnd, None], rem))
                    } else {
                        xa_pure_syntax_loop(rem)
                    }
                } else if (al_truthy(&(istop)) && (hn == "defmacro")) {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none() || pairp(tail(tail(args))).is_none()) {
                        xa_pure_syntax_loop(rem)
                    } else {
                        xa_pure_syntax_loop(xa_pure_push_items(tail(tail(args)), bnd, None, rem))
                    }
                } else if (al_truthy(&(istop)) && (hn == "module")) {
                    if (pairp(args) && pairp(tail(args))) {
                        xa_pure_syntax_loop(xa_pure_push_items(tail(args), bnd, true, rem))
                    } else {
                        xa_pure_syntax_loop(rem)
                    }
                } else if (al_truthy(&(istop)) && (hn == "__xa_mod_top")) {
                    if (pairp(args) && pairp(tail(args))) {
                        xa_pure_syntax_loop(cons(vec![nth(1, args), bnd, true], rem))
                    } else {
                        xa_pure_syntax_loop(rem)
                    }
                } else if (al_truthy(&(istop)) && al_truthy(&(xa_pure_top_skip_p(hn)))) {
                    xa_pure_syntax_loop(rem)
                } else if (hn == "defvar") {
                    panic!("{}", "Pure error: Alien is strictly pure; defvar is not supported");
                } else if (hn == "setq") {
                    panic!("{}", "Pure error: Alien is strictly pure; setq is not supported");
                } else if (hn == "while") {
                    panic!("{}", "Pure error: Alien is strictly pure; while is not supported");
                } else if ((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none() || pairp(tail(tail(args))).is_none()) {
                        xa_pure_syntax_loop(rem)
                    } else {
                        let ps = nth(1, args);
                        let fntps = if pairp(head(args)) {
                            xa_str_list_to_avl(nth(2, xa_parse_fn_hdr(head(args), "Function error")), None)
                        } else {
                            None
                        };
                        let nbnd = xa_sym_set_add_list(xa_pure_param_names(ps, None), bnd);
                        let sig = xa_split_defun_sig(tail(tail(args)));
                        let s1 = xa_pure_push_items(nth(4, sig), nbnd, None, xa_pure_push_param_preds(ps, nbnd, rem));
                        let sp = if (al_truthy(&(head(sig))) && pairp(nth(1, sig))) {
                            xa_split_ret_refinement_tp(nth(1, sig), None, None, fntps)
                        } else {
                            cons(None, None)
                        };
                        let s2 = if tail(sp).is_none() {
                            s1
                        } else {
                            cons(vec![tail(sp), xa_avl_put("result", true, nbnd), None], s1)
                        };
                        xa_pure_syntax_loop(s2)
                    }
                } else if ((hn == "let") || (hn == "par-let")) {
                    if pairp(args).is_none() {
                        xa_pure_syntax_loop(rem)
                    } else if al_truthy(&(xa_proper_list_p(head(args)))) {
                        xa_pure_syntax_loop(xa_pure_push_let(head(args), bnd, tail(args), rem, None))
                    } else {
                        xa_pure_syntax_loop(xa_pure_push_items(args, bnd, None, rem))
                    }
                } else if (hn == "let*") {
                    if pairp(args).is_none() {
                        xa_pure_syntax_loop(rem)
                    } else {
                        xa_pure_syntax_loop(xa_pure_push_letstar(head(args), bnd, tail(args), rem))
                    }
                } else if ((hn == "mv-let") || (hn == "bind")) {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        xa_pure_syntax_loop(rem)
                    } else {
                        let nbnd = xa_sym_set_add_list(xa_pure_param_names(xa_pure_id_chk(head(args)), None), bnd);
                        xa_pure_syntax_loop(cons(vec![nth(1, args), bnd, None], xa_pure_push_items(tail(tail(args)), nbnd, None, rem)))
                    }
                } else if (hn == "lambda") {
                    if pairp(args).is_none() {
                        xa_pure_syntax_loop(rem)
                    } else {
                        let _idok = xa_pure_id_chk(head(args));
                        let lh = xa_parse_lambda_hdr(args);
                        let _retok = if (al_truthy(&(nth(2, lh))) && al_truthy(&(xa_lam_ret_has_uniq_p(nth(3, lh))))) {
                            panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda return type")
                        } else {
                            true
                        };
                        let nbnd = xa_sym_set_add_list(nth(1, lh), bnd);
                        xa_pure_syntax_loop(xa_pure_push_items(nth(4, lh), nbnd, None, rem))
                    }
                } else if (hn == "cond") {
                    xa_pure_syntax_loop(xa_pure_push_cond(args, bnd, rem))
                } else if (hn == "case") {
                    if pairp(args).is_none() {
                        xa_pure_syntax_loop(rem)
                    } else {
                        xa_pure_syntax_loop(cons(vec![head(args), bnd, None], xa_pure_push_case(tail(args), bnd, rem)))
                    }
                } else if (hn == "match") {
                    if pairp(args).is_none() {
                        xa_pure_syntax_loop(rem)
                    } else {
                        xa_pure_syntax_loop(cons(vec![head(args), bnd, None], xa_pure_push_match(tail(args), bnd, None, rem)))
                    }
                } else if (hn == "recv-match") {
                    xa_pure_syntax_loop(xa_pure_push_match(args, bnd, true, rem))
                } else {
                    xa_pure_syntax_loop(xa_pure_push_items(args, bnd, None, rem))
                }
            }
        }
    }
}

/// Reports whether any binder in a `lambda`/`bind`/`mv-let` binder list carries a `(var Type)` annotation.
pub fn xa_pure_typed_binder_p(ps: Val) -> Val {
    if pairp(ps) {
        if pairp(head(ps)) {
            true
        } else {
            xa_pure_typed_binder_p(tail(ps))
        }
    } else {
        None
    }
}

/// Tail-recursive validator for `lambda`/`bind`/`mv-let` binder lists accepting bare non-nil symbols or 2-elem `(sym Type)` without `!` unique types.
pub fn xa_pure_id_chk_loop(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        panic!("{}", "Malformed lambda/bind parameter specification");
    } else {
        let p = head(ps);
        if (symbolp(p) && p.is_none().is_none()) {
            xa_pure_id_chk_loop(tail(ps))
        } else if (pairp(p) &&
            al_truthy(&(xa_proper_list_p(p))) &&
            symbolp(head(p)) &&
            head(p).is_none().is_none() &&
            pairp(tail(p)) &&
            tail(tail(p)).is_none()) {
            if al_truthy(&(xa_type_is_unique_p(nth(1, p)))) {
                panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
            } else {
                xa_pure_id_chk_loop(tail(ps))
            }
        } else {
            panic!("{}", "Malformed lambda/bind parameter specification");
        }
    }
}

/// Validates `lambda`/`bind`/`mv-let` binder lists, allowing optional 2-elem `(var Type)` annotations while rejecting `!` unique types and malformed binders.
pub fn xa_pure_id_chk(ps: Val) -> Val {
    let _ok = xa_pure_id_chk_loop(ps);
    ps
}

/// Post-alias-expansion twin of the `!` check in `xa-pure-id-chk-loop` for `lambda`/`bind`/`mv-let` binders, so a binder
/// typed through `(type UV (!vec i64))` is rejected at every optimization level (and on every target) with the same message.
pub fn xa_chk_binder_uniq_loop(ps: Val) -> Val {
    if pairp(ps).is_none() {
        true
    } else if (pairp(head(ps)) &&
        pairp(tail(head(ps))) &&
        al_truthy(&(xa_type_is_unique_p(nth(1, head(ps)))))) {
        panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
    } else {
        xa_chk_binder_uniq_loop(tail(ps))
    }
}

/// Post-alias-expansion check rejecting `(values ...)` annotations on `lambda`/`bind`/`mv-let` binders even under
/// `--no-typecheck`.
pub fn xa_chk_binder_not_values_loop(ps: Val) -> Val {
    if pairp(ps).is_none() {
        true
    } else if (pairp(head(ps)) && pairp(tail(head(ps)))) {
        let _ok = xa_chk_not_values_type(nth(1, head(ps)));
        xa_chk_binder_not_values_loop(tail(ps))
    } else {
        xa_chk_binder_not_values_loop(tail(ps))
    }
}

/// Post-alias-expansion validation for `lambda` headers: rejects `!` unique parameter or return annotations and
/// `(values ...)` parameter annotations uniformly across optimization levels and `--no-typecheck`.
pub fn xa_chk_lam_hdr_types(lh: Val) -> Val {
    let ps = nth(0, lh);
    let _uq = xa_chk_binder_uniq_loop(ps);
    let _nv = xa_chk_binder_not_values_loop(ps);
    if (al_truthy(&(nth(2, lh))) && al_truthy(&(xa_lam_ret_has_uniq_p(nth(3, lh))))) {
        panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda/bind");
    } else {
        true
    }
}

/// Entry point verifying that all user forms obey Alien's pure-functional syntax subset (`--pure`).
pub fn xa_check_pure_syntax(forms: Val) -> Val {
    xa_pure_syntax_loop(xa_pure_push_items(forms, None, true, None))
}

/// Tests whether an ASCII byte is a valid leading character for a module name segment (`A-Z`, `a-z`, `_`).
pub fn xa_mod_alpha_p(c: Val) -> Val {
    (((c >= 65) && (c <= 90)) || (((c >= 97) && (c <= 122)) || (c == 95)))
}

/// Tests whether an ASCII byte is valid after the first character of a module name segment (alphanumeric, `_`, `-`).
pub fn xa_mod_rest_p(c: Val) -> Val {
    al_or(xa_mod_alpha_p(c), || (((c >= 48) && (c <= 57)) || (c == 45)))
}

/// Tail-recursive character check over positions `1..n-1` of a single module name or alias segment.
pub fn xa_mod_valid_seg_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if al_truthy(&(xa_mod_rest_p(al_at(s, i)))) {
        xa_mod_valid_seg_loop(s, (i + 1), n)
    } else {
        None
    }
}

/// Validates a single module alias segment (1–64 chars, leading alpha/underscore, rest alphanumeric/`_`/`-`).
pub fn xa_mod_valid_seg_p(s: Val) -> Val {
    if stringp(s) {
        if (s.len() >= 1) {
            if (s.len() <= 64) {
                if al_truthy(&(xa_mod_alpha_p(al_at(s, 0)))) {
                    xa_mod_valid_seg_loop(s, 1, s.len())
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

/// Tail-recursive validator for dotted module names ensuring 1–8 non-empty valid segments separated by `.`.
pub fn xa_mod_valid_name_loop(s: Val, i: Val, n: Val, dotstart: Val, seg_cnt: Val) -> Val {
    if (i >= n) {
        ((i > dotstart) && (seg_cnt <= 8))
    } else {
        let c = al_at(s, i);
        if (c == 46) {
            if ((i == dotstart) || (seg_cnt >= 8)) {
                None
            } else {
                xa_mod_valid_name_loop(s, (i + 1), n, (i + 1), (seg_cnt + 1))
            }
        } else if (i == dotstart) {
            if al_truthy(&(xa_mod_alpha_p(c))) {
                xa_mod_valid_name_loop(s, (i + 1), n, dotstart, seg_cnt)
            } else {
                None
            }
        } else if al_truthy(&(xa_mod_rest_p(c))) {
            xa_mod_valid_name_loop(s, (i + 1), n, dotstart, seg_cnt)
        } else {
            None
        }
    }
}

/// Validates a module name string (1–64 chars, 1–8 dot-separated identifier segments).
pub fn xa_mod_valid_name_p(s: Val) -> Val {
    if stringp(s) {
        if (s.len() >= 1) {
            (if (s.len() <= 64) { xa_mod_valid_name_loop(s, 0, s.len(), 0, 1) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Tail-recursively locates the last `/` byte index in a symbol name (or `-1` if unqualified).
pub fn xa_mod_last_slash(s: Val, i: Val, last: Val) -> Val {
    if (i >= s.len()) {
        last
    } else {
        xa_mod_last_slash(s, (i + 1), (if (al_at(s, i) == 47) { i } else { last }))
    }
}

/// Fast-path scan checking whether top-level forms contain any `module` or `import` declarations.
pub fn xa_mod_has_forms_p(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "module") || (hn == "import")) {
                true
            } else {
                xa_mod_has_forms_p(tail(forms))
            }
        } else {
            xa_mod_has_forms_p(tail(forms))
        }
    }
}

/// Validates that a declared or exported identifier is a symbol without `/` and returns its lowercased name.
pub fn xa_mod_check_no_slash_sym(sym_2: Val, what: Val) -> Val {
    if symbolp(sym_2).is_none() {
        panic!("{}", concat("Module error: expected identifier for ", what));
    } else {
        let s = sym_2.to_string();
        if (string_find(s, "/", 0) >= 0) {
            panic!("{}", concat("Module error: identifier cannot contain '/': ", s));
        } else {
            string_downcase(s)
        }
    }
}

/// Lowercase name of a `(trait (Name a) ...)` declaration inside a module, rejecting a hand-written `/`.
pub fn xa_mod_trait_decl_name(f: Val, mname: Val) -> Val {
    let hdr = (if pairp(tail(f)) { nth(1, f) } else { None });
    if (pairp(hdr) && symbolp(head(hdr))) {
        xa_mod_check_no_slash_sym(head(hdr), concat("trait in module ", mname))
    } else {
        panic!("{}", concat("Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...) in module ", mname));
    }
}

/// Recognizes a Wave-T11 default method entry of a trait body, `(def le ((x a) (y a)) -> bool ...)` (also
/// spelled `defun`), whose member name is its second element and not its head. A trait method is always a
/// member of the trait, so the private `def-` and `defun-local` heads are not default method entries and
/// `xa-tr-chk-trait-entry` rejects a trait that uses one.
pub fn xa_mod_trait_def_entry_p(m: Val) -> Val {
    if pairp(m) {
        if symbolp(head(m)) {
            if (!head(m).is_none()) {
                if al_truthy(&(xa_tr_trait_def_head_p(string_downcase(head(m).to_string())))) {
                    (pairp(tail(m)) && (symbolp(nth(1, m)) && (!(nth(1, m)).is_none())))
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

/// Lowercase method names a module trait declares, each a member of the module callable as `m/<method>`; a
/// default method contributes its own name (`le`), never the `def` head that introduces it, so a defaulted
/// method is exported, kept private and imported exactly as a declared one is. The `:super` clause and its
/// operand name no method and are skipped; a malformed method is left for the trait validator to report.
pub fn xa_mod_trait_method_names(ms: Val, mname: Val, acc: Val) -> Val {
    if pairp(ms).is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_tr_super_kw_p(head(ms)))) {
        xa_mod_trait_method_names((if pairp(tail(ms)) { tail(tail(ms)) } else { None }), mname, acc)
    } else {
        let m = head(ms);
        let _pv = xa_tr_chk_trait_entry(m, concat("in module ", mname));
        let mh = (if al_truthy(&(xa_mod_trait_def_entry_p(m))) { nth(1, m) } else { (if pairp(m) { head(m) } else { None }) });
        xa_mod_trait_method_names(tail(ms), mname, if (symbolp(mh) && (!mh.is_none())) {
            cons(xa_mod_check_no_slash_sym(mh, concat("trait method in module ", mname)), acc)
        } else {
            acc
        })
    }
}

/// Registers a module trait and its methods in the module definition table, so they are qualified, exported,
/// kept private and imported exactly as the module's functions and types are.
pub fn xa_mod_add_trait_defs(names: Val, defmap: Val) -> Val {
    if names.is_none() {
        defmap
    } else {
        xa_mod_add_trait_defs(tail(names), xa_avl_put(head(names), true, defmap))
    }
}

/// Maps each trait a module declares to its method names, so `(export Ord)` exports the trait's methods with it.
pub fn xa_mod_trait_exp_map(body: Val, mname: Val, acc: Val) -> Val {
    if body.is_none() {
        acc
    } else {
        let f = head(body);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "trait") &&
            pairp(tail(f))) {
            xa_mod_trait_exp_map(tail(body), mname, xa_avl_put(
                xa_mod_trait_decl_name(f, mname),
                xa_mod_trait_method_names(tail(tail(f)), mname, None),
                acc
            ))
        } else {
            xa_mod_trait_exp_map(tail(body), mname, acc)
        }
    }
}

/// Extends an export list with the methods of every exported trait: exporting a trait exports the interface it
/// declares, while an unexported trait and its methods stay private to the module.
pub fn xa_mod_add_trait_exports(exps: Val, tmap: Val, acc: Val) -> Val {
    if exps.is_none() {
        reverse(acc)
    } else {
        let e = head(exps);
        let hit = xa_avl_get(e, tmap);
        let nacc = (if hit.is_none() { cons(e, acc) } else { xa_rev_prepend(tail(hit), cons(e, acc)) });
        xa_mod_add_trait_exports(tail(exps), tmap, nacc)
    }
}

/// Registers generated `<struct>-<field>` and `<struct>-with-<field>` names in a module's definition table, stopping
/// at an improper tail so the field validator (not a car of a non-pair) reports a malformed field list.
pub fn xa_mod_add_struct_defs(nstr: Val, fields: Val, defmap: Val) -> Val {
    if (!pairp(fields)) {
        defmap
    } else {
        let fnm = string_downcase(xa_mac_field_name(head(fields)).to_string());
        let __th_1 = defmap;
        let __th_2 = xa_avl_put(concat(nstr, concat("-", fnm)), true, __th_1);
        let __th_3 = xa_avl_put(concat(nstr, concat("-with-", fnm)), true, __th_2);
        xa_mod_add_struct_defs(nstr, tail(fields), __th_3)
    }
}

/// Registers generated `<variant>-<field>` accessor names in a module's definition table, stopping at an improper
/// tail so the post-expansion variant validator reports the malformed spec.
pub fn xa_mod_add_data_var_defs(vname: Val, fspecs: Val, defmap: Val) -> Val {
    if (!pairp(fspecs)) {
        defmap
    } else {
        let fnm = string_downcase(xa_mac_field_name(head(fspecs)).to_string());
        xa_mod_add_data_var_defs(vname, tail(fspecs), xa_avl_put(concat(vname, concat("-", fnm)), true, defmap))
    }
}

/// Registers ADT variant constructors, `<variant>-p` predicates, field accessors, and nullary/ctor tags for a module
/// (an improper variant list is left to the post-expansion `data` validator).
pub fn xa_mod_add_data_vars(tname: Val, vars: Val, defmap: Val, adtset: Val, mname: Val) -> Val {
    if (!pairp(vars)) {
        cons(defmap, adtset)
    } else {
        let v = head(vars);
        let vsym = (if symbolp(v) { v } else { (if pairp(v) { head(v) } else { None }) });
        let vn = xa_mod_check_no_slash_sym(vsym, concat("variant of ", tname));
        let fspecs = (if symbolp(v) { None } else { tail(v) });
        let d1 = xa_avl_put(vn, true, xa_avl_put(concat(vn, "-p"), true, defmap));
        let d2 = xa_mod_add_data_var_defs(vn, fspecs, d1);
        let a1 = xa_avl_put(vn, (if fspecs.is_none() { sym("nullary") } else { sym("ctor") }), adtset);
        xa_mod_add_data_vars(tname, tail(vars), d2, a1, mname)
    }
}

/// Collects and validates bare symbol names from an `(export ...)` declaration inside a module.
pub fn xa_mod_add_exports_loop(syms: Val, mname: Val, exps: Val) -> Val {
    if syms.is_none() {
        exps
    } else {
        let nm = xa_mod_check_no_slash_sym(head(syms), concat("export in module ", mname));
        xa_mod_add_exports_loop(tail(syms), mname, cons(nm, exps))
    }
}

/// Prescans a module body to seed `typmap` with all declared struct, data, and type alias arities so single-field structs resolve forward type references.
pub fn xa_mod_prescan_types(body: Val, acc: Val) -> Val {
    if body.is_none() {
        acc
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Type error");
                let tn = nth(0, hinfo);
                xa_mod_prescan_types(tail(body), xa_avl_put(tn, nth(1, hinfo), acc))
            } else {
                xa_mod_prescan_types(tail(body), acc)
            }
        } else {
            xa_mod_prescan_types(tail(body), acc)
        }
    }
}

/// Rejects a module-level `type`/`struct`/`data` name that is empty, starts with `!`, or is a builtin type name
/// (`i64`, `str`, `t`, `any`, ...): flattening would rebind it to `<mod>/<name>` in every importer's annotations.
pub fn xa_mod_chk_type_name(tname: Val, mname: Val) -> Val {
    if ((tname.len() == 0) || (al_at(tname, 0) == 33) || al_truthy(&(xa_builtin_type_name_p(tname)))) {
        panic!("{}", concat("Module error: cannot define builtin type name ", concat(tname, concat(" in module ", mname))));
    } else {
        true
    }
}

/// Counts elements of a type-parameter list when every element is a symbol, returning -1 otherwise.
pub fn xa_mod_sym_list_len(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if (pairp(xs) && symbolp(head(xs)) && (!head(xs).is_none()) && (!(al_eq(head(xs), true)))) {
        xa_mod_sym_list_len(tail(xs), (acc + 1))
    } else {
        -1
    }
}

/// Non-throwing parser for a type header (`Name` or `(Name T ...)`) returning `(name . arity)` or nil.
pub fn xa_mod_try_type_hdr(hdr: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none()) && (!(al_eq(hdr, true)))) {
        cons(string_downcase(hdr.to_string()), 0)
    } else if (pairp(hdr) && symbolp(head(hdr)) && (!head(hdr).is_none()) && (!(al_eq(head(hdr), true)))) {
        let n = xa_mod_sym_list_len(tail(hdr), 0);
        if (n >= 0) {
            cons(string_downcase(head(hdr).to_string()), n)
        } else {
            None
        }
    } else {
        None
    }
}

/// Non-throwing prescan of declared struct/data/type arities in a module body for cross-module import hints.
pub fn xa_mod_prescan_types_safe(body: Val, acc: Val) -> Val {
    if body.is_none() {
        acc
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) {
                let hi = xa_mod_try_type_hdr(nth(1, f));
                if hi.is_none() {
                    xa_mod_prescan_types_safe(tail(body), acc)
                } else {
                    xa_mod_prescan_types_safe(tail(body), xa_avl_put(head(hi), tail(hi), acc))
                }
            } else {
                xa_mod_prescan_types_safe(tail(body), acc)
            }
        } else {
            xa_mod_prescan_types_safe(tail(body), acc)
        }
    }
}

/// Collects raw exported symbol names from one `(export ...)` clause without throwing on malformed items.
pub fn xa_mod_prescan_exp_syms(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else if (pairp(syms) && symbolp(head(syms))) {
        xa_mod_prescan_exp_syms(tail(syms), xa_avl_put(string_downcase(head(syms).to_string()), true, acc))
    } else if pairp(syms) {
        xa_mod_prescan_exp_syms(tail(syms), acc)
    } else {
        acc
    }
}

/// Walks a module body collecting all declared export names into an AVL set.
pub fn xa_mod_prescan_mod_exports(body: Val, acc: Val) -> Val {
    if body.is_none() {
        acc
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "export")) {
            xa_mod_prescan_mod_exports(tail(body), xa_mod_prescan_exp_syms(tail(f), acc))
        } else {
            xa_mod_prescan_mod_exports(tail(body), acc)
        }
    }
}

/// Restricts a module's prescanned type arity map to the type names listed in its `(export ...)` clauses.
pub fn xa_mod_filter_exp_types(ks: Val, typmap: Val, expset: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        if (!(xa_sb_has_p(k, expset)).is_none()) {
            xa_mod_filter_exp_types(tail(ks), typmap, expset, xa_avl_put(k, tail(xa_avl_get(k, typmap)), acc))
        } else {
            xa_mod_filter_exp_types(tail(ks), typmap, expset, acc)
        }
    }
}

/// Pre-indexes every module's exported type names/arities so sibling `(import ...)` forms disambiguate 1-field structs.
pub fn xa_mod_prescan_mod_exptyps(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f)) &&
            symbolp(nth(1, f)) &&
            al_truthy(&(xa_proper_list_p(f)))) {
            let mname = string_downcase((nth(1, f)).to_string());
            if (al_truthy(&(xa_mod_valid_name_p(mname))) && (xa_avl_get(mname, acc)).is_none()) {
                let body = tail(tail(f));
                let typs = xa_mod_prescan_types_safe(body, None);
                let exps = xa_mod_prescan_mod_exports(body, None);
                let exptyps = xa_mod_filter_exp_types(xa_avl_keys_stk(vec![typs], None), typs, exps, None);
                xa_mod_prescan_mod_exptyps(tail(forms), xa_avl_put(mname, exptyps, acc))
            } else {
                xa_mod_prescan_mod_exptyps(tail(forms), acc)
            }
        } else {
            xa_mod_prescan_mod_exptyps(tail(forms), acc)
        }
    }
}

/// Non-throwing option scan for `(import mod ...)` returning `(has-as has-only onlyset)` for field-type hints.
pub fn xa_mod_scan_imp_opts(opts: Val, hasas: Val, hasonly: Val, onlyset: Val) -> Val {
    if pairp(opts).is_none() {
        vec![hasas, hasonly, onlyset]
    } else {
        let kw = head(opts);
        if (!symbolp(kw)) {
            vec![true, None, None]
        } else {
            let ks = string_downcase(kw.to_string());
            if (ks == ":as") {
                if pairp(tail(opts)) {
                    xa_mod_scan_imp_opts(tail(tail(opts)), true, hasonly, onlyset)
                } else {
                    vec![true, None, None]
                }
            } else if (ks == ":only") {
                if (pairp(tail(opts)) && al_truthy(&(xa_proper_list_p(nth(1, opts))))) {
                    xa_mod_scan_imp_opts(tail(tail(opts)), hasas, true, xa_mod_prescan_exp_syms(nth(1, opts), onlyset))
                } else {
                    vec![true, None, None]
                }
            } else {
                vec![true, None, None]
            }
        }
    }
}

/// Copies exported type declarations from an unqualified imported module (optionally filtered by `:only`) into `stbl`.
pub fn xa_mod_put_imp_tdecls(ks: Val, typmap: Val, hasonly: Val, onlyset: Val, stbl: Val) -> Val {
    if ks.is_none() {
        stbl
    } else {
        let k = head(ks);
        if (al_truthy(&(hasonly)) && (xa_sb_has_p(k, onlyset)).is_none()) {
            xa_mod_put_imp_tdecls(tail(ks), typmap, hasonly, onlyset, stbl)
        } else {
            let ar = tail(xa_avl_get(k, typmap));
            xa_mod_put_imp_tdecls(tail(ks), typmap, hasonly, onlyset, xa_avl_put(concat("__typ_decl:", k), vec![true, ar, None], stbl))
        }
    }
}

/// Updates a module body's field-type declaration table when an unqualified `(import mod ...)` brings types in scope.
pub fn xa_mod_scan_imp_decls(impform: Val, mod_exptyps: Val, decls: Val) -> Val {
    if (al_truthy(&(xa_proper_list_p(impform))) && pairp(tail(impform)) && symbolp(nth(1, impform))) {
        let tname = string_downcase((nth(1, impform)).to_string());
        let mhit = xa_avl_get(tname, mod_exptyps);
        if mhit.is_none() {
            decls
        } else {
            let opts = xa_mod_scan_imp_opts(tail(tail(impform)), None, None, None);
            let hasas = nth(0, opts);
            let hasonly = nth(1, opts);
            let onlyset = nth(2, opts);
            let exptyps = tail(mhit);
            if al_truthy(&(hasas)) {
                decls
            } else {
                xa_mod_put_imp_tdecls(xa_avl_keys_stk(vec![exptyps], None), exptyps, hasonly, onlyset, decls)
            }
        }
    } else {
        decls
    }
}

/// Scans a `module` body to collect exports, local defs, type arities, and ADT constructors while forbidding
/// nested modules.
pub fn xa_mod_scan_body(body: Val, mname: Val, exps: Val, defmap: Val, typmap: Val, adtset: Val, field_decls: Val, mod_exptyps: Val) -> Val {
    if body.is_none() {
        vec![reverse(exps), defmap, typmap, adtset]
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "module") {
                panic!("{}", "Module error: nested modules are not allowed");
            } else if (hn == "import") {
                xa_mod_scan_body(tail(body), mname, exps, defmap, typmap, adtset, xa_mod_scan_imp_decls(f, mod_exptyps, field_decls), mod_exptyps)
            } else if (hn == "export") {
                if xa_proper_list_p(f).is_none() {
                    panic!("{}", concat("Module error: invalid export form in module ", mname));
                } else {
                    xa_mod_scan_body(tail(body), mname, xa_mod_add_exports_loop(tail(f), mname, exps), defmap, typmap, adtset, field_decls, mod_exptyps)
                }
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                let hdr = nth(1, f);
                let nm = if pairp(hdr) {
                    {
                        let hi = xa_parse_fn_hdr(hdr, "Function error");
                        xa_mod_check_no_slash_sym(head(hdr), concat(hn, " in module ", mname))
                    }
                } else {
                    xa_mod_check_no_slash_sym(hdr, concat(hn, " in module ", mname))
                };
                xa_mod_scan_body(tail(body), mname, exps, xa_avl_put(nm, true, defmap), typmap, adtset, field_decls, mod_exptyps)
            } else if (hn == "defmacro") {
                let nm = xa_mod_check_no_slash_sym(nth(1, f), concat(hn, " in module ", mname));
                xa_mod_scan_body(tail(body), mname, exps, xa_avl_put(nm, true, defmap), typmap, adtset, field_decls, mod_exptyps)
            } else if ((hn == "struct") || (hn == "defstruct")) {
                if pairp(tail(f)).is_none() {
                    panic!("{}", concat("Module error: invalid struct in module ", mname));
                } else {
                    let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                    let sname = nth(0, hinfo);
                    let _chk = if (string_find(sname, "/", 0) >= 0) {
                        panic!("{}", concat("Module error: struct name cannot contain '/': ", sname))
                    } else {
                        true
                    };
                    let _bchk = xa_mod_chk_type_name(sname, mname);
                    let _pchk = if al_truthy(&(xa_proper_list_p(f))) {
                        true
                    } else {
                        panic!("{}", "Struct error: malformed struct form")
                    };
                    let mp = xa_split_mod_prefix(sname);
                    let tpset = xa_str_list_to_avl(nth(2, hinfo), None);
                    let stbl = xa_mod_put_tdecls(xa_avl_keys_stk(vec![typmap], None), typmap, field_decls);
                    let fields = xa_mac_struct_fields_in_with(f, stbl, tpset);
                    let d0 = xa_avl_put(
                        sname,
                        true,
                        xa_avl_put(concat("make-", sname), true, xa_avl_put(concat(sname, "-p"), true, defmap))
                    );
                    let d1 = xa_mod_add_struct_defs(sname, fields, d0);
                    xa_mod_scan_body(tail(body), mname, exps, d1, xa_avl_put(sname, nth(1, hinfo), typmap), adtset, field_decls, mod_exptyps)
                }
            } else if (hn == "data") {
                if pairp(tail(f)).is_none() {
                    panic!("{}", concat("Module error: invalid data type in module ", mname));
                } else {
                    let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                    let tname = nth(0, hinfo);
                    let _chk = if (string_find(tname, "/", 0) >= 0) {
                        panic!("{}", concat("Module error: data name cannot contain '/': ", tname))
                    } else {
                        true
                    };
                    let _bchk = xa_mod_chk_type_name(tname, mname);
                    let d0 = xa_avl_put(tname, true, xa_avl_put(concat(tname, "-p"), true, defmap));
                    let res = xa_mod_add_data_vars(tname, tail(tail(f)), d0, adtset, mname);
                    xa_mod_scan_body(tail(body), mname, exps, head(res), xa_avl_put(tname, nth(1, hinfo), typmap), tail(res), field_decls, mod_exptyps)
                }
            } else if (hn == "type") {
                if (xa_proper_list_p(f).is_none() || (!(xa_list_len(f) == 3))) {
                    panic!("{}", "Type error: expected (type Name Target)");
                } else {
                    let hinfo = xa_parse_type_hdr(nth(1, f), "Type error");
                    let tname = nth(0, hinfo);
                    let _chk = if (string_find(tname, "/", 0) >= 0) {
                        panic!("{}", concat("Module error: type alias name cannot contain '/': ", tname))
                    } else {
                        true
                    };
                    let _bchk = xa_mod_chk_type_name(tname, mname);
                    xa_mod_scan_body(tail(body), mname, exps, xa_avl_put(tname, true, defmap), xa_avl_put(tname, nth(1, hinfo), typmap), adtset, field_decls, mod_exptyps)
                }
            } else if (hn == "trait") {
                xa_mod_scan_body(tail(body), mname, exps, xa_mod_add_trait_defs(cons(xa_mod_trait_decl_name(f, mname), xa_mod_trait_method_names(tail(tail(f)), mname, None)), defmap), typmap, adtset, field_decls, mod_exptyps)
            } else {
                xa_mod_scan_body(tail(body), mname, exps, defmap, typmap, adtset, field_decls, mod_exptyps)
            }
        } else {
            xa_mod_scan_body(tail(body), mname, exps, defmap, typmap, adtset, field_decls, mod_exptyps)
        }
    }
}

/// Verifies every symbol listed in `(export ...)` is actually defined in the module and builds its export AVL set.
pub fn xa_mod_verify_exports(exps: Val, defmap: Val, mname: Val, acc: Val) -> Val {
    if exps.is_none() {
        acc
    } else {
        let e = head(exps);
        if (xa_sb_has_p(e, defmap)).is_none() {
            panic!("{}", concat("Module error: exported symbol ", concat(e, concat(" is not defined in module ", mname))));
        } else {
            xa_mod_verify_exports(tail(exps), defmap, mname, xa_avl_put(e, true, acc))
        }
    }
}

/// Collects the set of `defmacro` names defined inside a module body for import-clash and hygiene checks.
pub fn xa_mod_macro_names(body: Val, acc: Val) -> Val {
    if body.is_none() {
        acc
    } else {
        let f = head(body);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "defmacro") &&
            pairp(tail(f)) &&
            symbolp(nth(1, f))) {
            xa_mod_macro_names(tail(body), xa_avl_put(string_downcase((nth(1, f)).to_string()), true, acc))
        } else {
            xa_mod_macro_names(tail(body), acc)
        }
    }
}

/// Pass 1 of module expansion: registers all module interfaces (exports/defs/types/ADTs/macros) and top-level symbols.
pub fn xa_mod_collect_loop(forms: Val, modmap: Val, topdefs: Val, toptypes: Val, topadt: Val, global_decls: Val, mod_exptyps: Val) -> Val {
    if forms.is_none() {
        vec![modmap, topdefs, toptypes, topadt]
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "module") {
                if (xa_proper_list_p(f).is_none() || pairp(tail(f)).is_none() || (symbolp(nth(1, f))).is_none()) {
                    panic!("{}", "Module error: expected (module name ...)");
                } else {
                    let mname = string_downcase((nth(1, f)).to_string());
                    if xa_mod_valid_name_p(mname).is_none() {
                        panic!("{}", concat("Module error: invalid module name ", (nth(1, f)).to_string()));
                    } else if (!(xa_sb_has_p(mname, modmap)).is_none()) {
                        panic!("{}", concat("Module error: duplicate module ", mname));
                    } else {
                        let pretyps = xa_mod_prescan_types(tail(tail(f)), None);
                        let sc = xa_mod_scan_body(tail(tail(f)), mname, None, None, pretyps, None, global_decls, mod_exptyps);
                        let exps = xa_mod_add_trait_exports(nth(0, sc), xa_mod_trait_exp_map(tail(tail(f)), mname, None), None);
                        let defmap = nth(1, sc);
                        let typmap = nth(2, sc);
                        let adtset = nth(3, sc);
                        let expmap = xa_mod_verify_exports(exps, defmap, mname, None);
                        let mrec = vec![expmap, defmap, typmap, adtset, xa_mod_macro_names(tail(tail(f)), None)];
                        xa_mod_collect_loop(tail(forms), xa_avl_put(mname, mrec, modmap), topdefs, toptypes, topadt, global_decls, mod_exptyps)
                    }
                }
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                let hdr = nth(1, f);
                let nm = if pairp(hdr) {
                    {
                        let hi = xa_parse_fn_hdr(hdr, "Function error");
                        xa_mod_check_no_slash_sym(head(hdr), hn)
                    }
                } else {
                    xa_mod_check_no_slash_sym(hdr, hn)
                };
                xa_mod_collect_loop(tail(forms), modmap, xa_avl_put(nm, true, topdefs), toptypes, topadt, global_decls, mod_exptyps)
            } else if (hn == "defmacro") {
                let nm = xa_mod_check_no_slash_sym(nth(1, f), hn);
                xa_mod_collect_loop(tail(forms), modmap, xa_avl_put(nm, true, topdefs), toptypes, topadt, global_decls, mod_exptyps)
            } else if ((hn == "struct") || (hn == "defstruct")) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                let sname = nth(0, hinfo);
                let _chk = if (string_find(sname, "/", 0) >= 0) {
                    panic!("{}", concat("Module error: identifier cannot contain '/': ", sname))
                } else {
                    true
                };
                xa_mod_collect_loop(tail(forms), modmap, topdefs, xa_avl_put(sname, nth(1, hinfo), toptypes), topadt, global_decls, mod_exptyps)
            } else if (hn == "data") {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                let tname = nth(0, hinfo);
                let _chk = if (string_find(tname, "/", 0) >= 0) {
                    panic!("{}", concat("Module error: identifier cannot contain '/': ", tname))
                } else {
                    true
                };
                let res = xa_mod_add_data_vars(tname, tail(tail(f)), topdefs, topadt, "");
                xa_mod_collect_loop(tail(forms), modmap, head(res), xa_avl_put(tname, nth(1, hinfo), toptypes), tail(res), global_decls, mod_exptyps)
            } else if (hn == "type") {
                if (xa_proper_list_p(f).is_none() || (!(xa_list_len(f) == 3))) {
                    panic!("{}", "Type error: expected (type Name Target)");
                } else {
                    let hinfo = xa_parse_type_hdr(nth(1, f), "Type error");
                    let tname = nth(0, hinfo);
                    let _chk = if (string_find(tname, "/", 0) >= 0) {
                        panic!("{}", concat("Module error: identifier cannot contain '/': ", tname))
                    } else {
                        true
                    };
                    xa_mod_collect_loop(tail(forms), modmap, topdefs, xa_avl_put(tname, nth(1, hinfo), toptypes), topadt, global_decls, mod_exptyps)
                }
            } else {
                xa_mod_collect_loop(tail(forms), modmap, topdefs, toptypes, topadt, global_decls, mod_exptyps)
            }
        } else {
            xa_mod_collect_loop(tail(forms), modmap, topdefs, toptypes, topadt, global_decls, mod_exptyps)
        }
    }
}

/// Validates an `:only (...)` import list against the target module's export table.
pub fn xa_mod_parse_only_list(syms: Val, tname: Val, expmap: Val, onlyset: Val) -> Val {
    if syms.is_none() {
        onlyset
    } else {
        let s = xa_mod_check_no_slash_sym(head(syms), concat(":only import of ", tname));
        if (xa_sb_has_p(s, expmap)).is_none() {
            panic!("{}", concat("Module error: symbol ", concat(s, concat(" is not exported by module ", tname))));
        } else {
            xa_mod_parse_only_list(tail(syms), tname, expmap, xa_avl_put(s, true, onlyset))
        }
    }
}

/// Parses `:as <alias>` and `:only (...)` clauses on an `(import ...)` declaration, rejecting duplicates or
/// unknown options.
pub fn xa_mod_parse_imp_opts(opts: Val, tname: Val, expmap: Val, alias: Val, onlyset: Val, hasonly: Val) -> Val {
    if opts.is_none() {
        vec![alias, onlyset, hasonly]
    } else {
        let kw = head(opts);
        if symbolp(kw).is_none() {
            panic!("{}", concat("Module error: invalid import option in import of ", tname));
        } else {
            let ks = string_downcase(kw.to_string());
            if (ks == ":as") {
                if (!alias.is_none()) {
                    panic!("{}", concat("Module error: duplicate :as option in import of ", tname));
                } else if (pairp(tail(opts)).is_none() || (symbolp(nth(1, opts))).is_none()) {
                    panic!("{}", concat("Module error: invalid :as option in import of ", tname));
                } else {
                    let al = string_downcase((nth(1, opts)).to_string());
                    if xa_mod_valid_seg_p(al).is_none() {
                        panic!("{}", concat("Module error: invalid import alias ", (nth(1, opts)).to_string()));
                    } else {
                        xa_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, al, onlyset, hasonly)
                    }
                }
            } else if (ks == ":only") {
                if (al_truthy(&(hasonly)) ||
                    pairp(tail(opts)).is_none() ||
                    (xa_proper_list_p(nth(1, opts))).is_none()) {
                    panic!("{}", concat("Module error: invalid :only option in import of ", tname));
                } else {
                    let os = xa_mod_parse_only_list(nth(1, opts), tname, expmap, None);
                    xa_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, alias, os, true)
                }
            } else {
                panic!("{}", concat("Module error: unknown import option ", ks));
            }
        }
    }
}

/// Binds unqualified imported names, rejecting conflicts with module-local or top-level definitions (deferred in
/// isolated Phase-1 XIF discovery where an unknown sibling type may still be provisional), imported macros, or
/// other imports.
pub fn xa_mod_bind_unqual_keys(keys: Val, tname: Val, curmod: Val, localdefs: Val, unqual: Val, macset: Val, partial: Val) -> Val {
    if keys.is_none() {
        unqual
    } else {
        let k = head(keys);
        if (partial.is_none() && (!curmod.is_none()) && (!(xa_sb_has_p(k, localdefs)).is_none())) {
            panic!("{}", concat("Module error: ambiguous import of ", concat(k, concat(" conflicts with local definition in ", curmod))));
        } else {
            let _mclash = (if ((!partial.is_none()) || (!curmod.is_none()) || (xa_sb_has_p(k, localdefs)).is_none()) { true } else { (if (!(xa_sb_has_p(k, macset)).is_none()) { panic!("{}", concat("Module error: local definition of ", concat(k, concat(" conflicts with imported macro ", concat(tname, concat("/", k)))))) } else { panic!("{}", concat("Module error: top-level definition of ", concat(k, concat(" conflicts with imported ", concat(tname, concat("/", k)))))) }) });
            let prev = xa_avl_get(k, unqual);
            let nq = concat(tname, concat("/", k));
            if ((!prev.is_none()) && (!(tail(tail(prev)) == nq))) {
                panic!("{}", concat("Module error: ambiguous unqualified import of ", concat(k, concat(" from ", concat(head(tail(prev)), concat(" and ", tname))))));
            } else {
                xa_mod_bind_unqual_keys(tail(keys), tname, curmod, localdefs, xa_avl_put(k, cons(tname, nq), unqual), macset, partial)
            }
        }
    }
}

/// Copies all keys from an AVL set `ks` into `dst` (used to union repeated `:as` `:only` import sets).
pub fn xa_mod_avl_union(ks: Val, dst: Val) -> Val {
    if ks.is_none() {
        dst
    } else {
        xa_mod_avl_union(tail(ks), xa_avl_put(head(ks), true, dst))
    }
}

/// Parses `:as <alias>` and `:only (...)` options on a deferred Phase-1 sibling `(import ...)` without validating export membership yet.
pub fn xa_mod_parse_deferred_imp_opts(opts: Val, tname: Val, alias: Val, hasonly: Val) -> Val {
    if opts.is_none() {
        alias
    } else {
        let kw = head(opts);
        if symbolp(kw).is_none() {
            panic!("{}", concat("Module error: invalid import option in import of ", tname));
        } else {
            let ks = string_downcase(kw.to_string());
            if (ks == ":as") {
                if (!alias.is_none()) {
                    panic!("{}", concat("Module error: duplicate :as option in import of ", tname));
                } else if (pairp(tail(opts)).is_none() || (symbolp(nth(1, opts))).is_none()) {
                    panic!("{}", concat("Module error: invalid :as option in import of ", tname));
                } else {
                    let al = string_downcase((nth(1, opts)).to_string());
                    if xa_mod_valid_seg_p(al).is_none() {
                        panic!("{}", concat("Module error: invalid import alias ", (nth(1, opts)).to_string()));
                    } else {
                        xa_mod_parse_deferred_imp_opts(tail(tail(opts)), tname, al, hasonly)
                    }
                }
            } else if (ks == ":only") {
                if (al_truthy(&(hasonly)) ||
                    pairp(tail(opts)).is_none() ||
                    (xa_proper_list_p(nth(1, opts))).is_none()) {
                    panic!("{}", concat("Module error: invalid :only option in import of ", tname));
                } else {
                    xa_mod_parse_deferred_imp_opts(tail(tail(opts)), tname, alias, true)
                }
            } else {
                panic!("{}", concat("Module error: unknown import option ", ks));
            }
        }
    }
}

/// Processes one `(import mod [:as alias] [:only ...])` form, validating module existence and updating
/// alias/unqualified maps.
pub fn xa_mod_process_import(impform: Val, curmod: Val, localdefs: Val, unqual: Val, aliases: Val, modmap: Val, partial: Val) -> Val {
    if (xa_proper_list_p(impform).is_none() ||
        pairp(tail(impform)).is_none() ||
        (symbolp(nth(1, impform))).is_none()) {
        panic!("{}", "Module error: invalid import declaration");
    } else {
        let tname = string_downcase((nth(1, impform)).to_string());
        if xa_mod_valid_name_p(tname).is_none() {
            panic!("{}", concat("Module error: invalid module name ", (nth(1, impform)).to_string()));
        } else if ((!curmod.is_none()) && (tname == curmod)) {
            panic!("{}", concat("Module error: module cannot import itself: ", curmod));
        } else {
            let mhit = xa_avl_get(tname, modmap);
            if mhit.is_none() {
                if partial.is_none() {
                    panic!("{}", concat("Module error: unknown module ", tname));
                } else {
                    let alias = xa_mod_parse_deferred_imp_opts(tail(tail(impform)), tname, None, None);
                    let apfx = (if alias.is_none() { tname } else { alias });
                    let aprev = xa_avl_get(apfx, aliases);
                    if ((!aprev.is_none()) && (!(head(tail(aprev)) == tname))) {
                        panic!("{}", concat("Module error: duplicate import alias ", apfx));
                    } else {
                        cons(unqual, xa_avl_put(apfx, vec![tname, None, None, true], aliases))
                    }
                }
            } else {
                let mrec = tail(mhit);
                let expmap = nth(0, mrec);
                let opts = xa_mod_parse_imp_opts(tail(tail(impform)), tname, expmap, None, None, None);
                let alias = nth(0, opts);
                let onlyset = nth(1, opts);
                let hasonly = nth(2, opts);
                let allowed = (if al_truthy(&(hasonly)) { onlyset } else { expmap });
                let qallowed = (if alias.is_none() { expmap } else { allowed });
                let apfx = (if alias.is_none() { tname } else { alias });
                let aprev = xa_avl_get(apfx, aliases);
                if ((!aprev.is_none()) && (!(head(tail(aprev)) == tname))) {
                    panic!("{}", concat("Module error: duplicate import alias ", apfx));
                } else {
                    let mqallowed = if aprev.is_none() {
                        qallowed
                    } else {
                        xa_mod_avl_union(xa_avl_keys_stk(vec![nth(1, tail(aprev))], None), qallowed)
                    };
                    let naliases = xa_avl_put(apfx, vec![tname, mqallowed, expmap], aliases);
                    if alias.is_none() {
                        let keys = xa_avl_keys_stk(vec![allowed], None);
                        let nunqual = xa_mod_bind_unqual_keys(keys, tname, curmod, localdefs, unqual, nth(4, mrec), partial);
                        cons(nunqual, naliases)
                    } else {
                        cons(unqual, naliases)
                    }
                }
            }
        }
    }
}

/// Tests whether a module exports a declared `struct` or `data` type of the given name.
pub fn xa_mod_is_exported_type_p(tmod: Val, nm: Val, modmap: Val) -> Val {
    let mhit = xa_avl_get(tmod, modmap);
    if mhit.is_none() {
        None
    } else {
        let mrec = tail(mhit);
        ((!(xa_sb_has_p(nm, nth(0, mrec))).is_none()) && (!(xa_sb_has_p(nm, nth(2, mrec))).is_none()))
    }
}

/// Looks up the generic type-parameter arity of an exported type in another module, or nil if not exported.
pub fn xa_mod_exported_type_arity(tmod: Val, nm: Val, modmap: Val) -> Val {
    let mhit = xa_avl_get(tmod, modmap);
    if mhit.is_none() {
        None
    } else {
        let mrec = tail(mhit);
        if (xa_sb_has_p(nm, nth(0, mrec))).is_none() {
            None
        } else {
            let thit = xa_avl_get(nm, nth(2, mrec));
            if thit.is_none() {
                None
            } else {
                tail(thit)
            }
        }
    }
}

/// Tests whether a name is recorded as a nullary ADT variant constructor in an `adtset` table.
pub fn xa_mod_is_nullary_adt_p(nm: Val, adtset: Val) -> Val {
    let hit = xa_avl_get(nm, adtset);
    ((!hit.is_none()) && al_eq(tail(hit), sym("nullary")))
}

/// Checks whether an unqualified name resolves to a local or imported nullary ADT variant (rather than a
/// pattern variable).
pub fn xa_mod_is_adt_ctor_p(nm: Val, unqual: Val, env: Val) -> Val {
    let curmod = nth(0, env);
    let adtset = nth(3, env);
    let modmap = nth(6, env);
    if ((!curmod.is_none()) && al_truthy(&(xa_mod_is_nullary_adt_p(nm, adtset)))) {
        true
    } else {
        let uhit = xa_avl_get(nm, unqual);
        if uhit.is_none() {
            None
        } else {
            let tmod = head(tail(uhit));
            let mhit = xa_avl_get(tmod, modmap);
            if mhit.is_none() {
                None
            } else {
                let mrec = tail(mhit);
                if (!(xa_sb_has_p(nm, nth(0, mrec))).is_none()) {
                    xa_mod_is_nullary_adt_p(nm, nth(3, mrec))
                } else {
                    None
                }
            }
        }
    }
}

/// Resolves and qualifies a symbol reference (value or type) against lexical scope, aliases, local defs, and imports.
pub fn xa_mod_rw_sym(s: Val, lex: Val, istype: Val, env: Val) -> Val {
    if symbolp(s).is_none() {
        s
    } else {
        let nm = string_downcase(s.to_string());
        if ((nm == "/") || (nm == "fx/") || (nm == "f64/")) {
            s
        } else if (istype.is_none() && (!(xa_sb_has_p(nm, lex)).is_none())) {
            s
        } else if (al_truthy(&(istype)) && (!(xa_sb_has_p(nm, lex)).is_none())) {
            s
        } else {
            let curmod = nth(0, env);
            let defmap = nth(1, env);
            let typmap = nth(2, env);
            let unqual = nth(4, env);
            let aliases = nth(5, env);
            let modmap = nth(6, env);
            let sl = xa_mod_last_slash(nm, 0, -1);
            if (sl >= 0) {
                let pfx = (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let mem = (&nm[(sl + 1)..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if ((pfx.len() == 0) || (mem.len() == 0)) {
                    panic!("{}", concat("Module error: invalid qualified symbol ", nm));
                } else {
                    let ahit = xa_avl_get(pfx, aliases);
                    if ahit.is_none() {
                        let mhit = xa_avl_get(pfx, modmap);
                        if mhit.is_none() {
                            panic!("{}", concat("Module error: undefined alias ", concat(pfx, concat(" in ", nm))));
                        } else if (xa_sb_has_p(mem, nth(0, tail(mhit)))).is_none() {
                            panic!("{}", concat("Module error: symbol ", concat(mem, concat(" is not exported by module ", pfx))));
                        } else {
                            panic!("{}", concat("Module error: module ", concat(pfx, concat(" is not imported for ", nm))));
                        }
                    } else {
                        let rec = tail(ahit);
                        let tm = nth(0, rec);
                        if (pairp(tail(tail(tail(rec)))) && al_truthy(&(nth(3, rec)))) {
                            string_to_symbol(concat(tm, concat("/", mem)))
                        } else if (xa_sb_has_p(mem, nth(2, rec))).is_none() {
                            panic!("{}", concat("Module error: symbol ", concat(mem, concat(" is not exported by module ", tm))));
                        } else if (xa_sb_has_p(mem, nth(1, rec))).is_none() {
                            panic!("{}", concat("Module error: symbol ", concat(mem, concat(" is not imported from module ", tm))));
                        } else {
                            string_to_symbol(concat(tm, concat("/", mem)))
                        }
                    }
                }
            } else if al_truthy(&(istype)) {
                if ((!curmod.is_none()) && (!(xa_sb_has_p(nm, typmap)).is_none())) {
                    string_to_symbol(concat(curmod, concat("/", nm)))
                } else {
                    let uhit = xa_avl_get(nm, unqual);
                    if ((!uhit.is_none()) && al_truthy(&(xa_mod_is_exported_type_p(head(tail(uhit)), nm, modmap)))) {
                        string_to_symbol(tail(tail(uhit)))
                    } else {
                        s
                    }
                }
            } else if ((!curmod.is_none()) && (!(xa_sb_has_p(nm, defmap)).is_none())) {
                string_to_symbol(concat(curmod, concat("/", nm)))
            } else {
                let uhit = xa_avl_get(nm, unqual);
                if (!uhit.is_none()) {
                    string_to_symbol(tail(tail(uhit)))
                } else {
                    s
                }
            }
        }
    }
}

/// Explicit-stack helper qualifying all sub-expressions inside a compound type annotation during module rewriting.
pub fn xa_mod_rw_type_list(xs: Val, tpset: Val, env: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xa_mod_rw_type_cont(None, tpset, env, kstk)
    } else {
        xa_mod_rw_type_eval(head(xs), tpset, env, cons(vec![0, None, tail(xs)], kstk))
    }
}

/// Qualifies user-defined type names inside a type expression while preserving `!T` unique annotations and
/// type parameters.
pub fn xa_mod_rw_type_eval(texpr: Val, tpset: Val, env: Val, kstk: Val) -> Val {
    if symbolp(texpr) {
        let s = texpr.to_string();
        if ((s.len() > 0) && (al_at(s, 0) == 33)) {
            xa_mod_rw_type_cont(texpr, tpset, env, kstk)
        } else {
            xa_mod_rw_type_cont(xa_mod_rw_sym(texpr, tpset, true, env), tpset, env, kstk)
        }
    } else if (pairp(texpr) && al_truthy(&(xa_proper_list_p(texpr)))) {
        xa_mod_rw_type_list(texpr, tpset, env, kstk)
    } else {
        xa_mod_rw_type_cont(texpr, tpset, env, kstk)
    }
}

/// Continuation step of `xa-mod-rw-type-eval` rebuilding rewritten compound type lists.
pub fn xa_mod_rw_type_cont(val: Val, tpset: Val, env: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let ndone = cons(val, nth(1, fr));
        let todo = nth(2, fr);
        if todo.is_none() {
            xa_mod_rw_type_cont(reverse(ndone), tpset, env, rem)
        } else {
            xa_mod_rw_type_eval(head(todo), tpset, env, cons(vec![0, ndone, tail(todo)], rem))
        }
    }
}

/// Entry point qualifying module-scoped type references in a surface type annotation.
pub fn xa_mod_rw_type(texpr: Val, tpset: Val, env: Val) -> Val {
    xa_mod_rw_type_eval(texpr, tpset, env, None)
}

/// Explicit-stack pattern rewriter qualifying struct/ADT heads and nullary variants while collecting bound
/// pattern variables (a bare top-level `else` head binds nothing; a nested `else` is a variable).
pub fn xa_mod_pat_eval(pat: Val, headp: Val, env: Val, pvars: Val, kstk: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        xa_mod_pat_cont(pat, pvars, env, kstk)
    } else if symbolp(pat) {
        let sn = string_downcase(pat.to_string());
        if ((sn == "_") || (sn == "nil") || (sn == "t") || ((sn == "else") && kstk.is_none())) {
            xa_mod_pat_cont(pat, pvars, env, kstk)
        } else if al_truthy(&(headp)) {
            xa_mod_pat_cont(xa_mod_rw_sym(pat, None, None, env), pvars, env, kstk)
        } else if ((xa_mod_last_slash(sn, 0, -1) >= 0) ||
            al_truthy(&(xa_mod_is_adt_ctor_p(sn, nth(4, env), env)))) {
            xa_mod_pat_cont(xa_mod_rw_sym(pat, None, None, env), pvars, env, kstk)
        } else if ((xa_mod_is_nullary_adt_p(sn, nth(3, env))).is_none() &&
            (xa_avl_get(sn, nth(4, env))).is_none() &&
            al_truthy(&(xa_mod_is_nullary_adt_p(sn, xa_nth_safe(13, env))))) {
            xa_mod_pat_cont(pat, pvars, env, kstk)
        } else {
            xa_mod_pat_cont(pat, xa_avl_put(sn, true, pvars), env, kstk)
        }
    } else if pairp(pat).is_none() {
        xa_mod_pat_cont(pat, pvars, env, kstk)
    } else {
        let hd = head(pat);
        if symbolp(hd).is_none() {
            xa_mod_pat_cont(pat, pvars, env, kstk)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_mod_pat_cont(pat, pvars, env, kstk)
            } else if xa_proper_list_p(tail(pat)).is_none() {
                panic!("{}", (if (hn == "or") { "match: invalid or pattern" } else { "match: invalid pattern list" }));
            } else {
                let nhd = if ((hn == "cons") || (hn == "vec") || (hn == "list") || (hn == "or")) {
                    hd
                } else {
                    xa_mod_rw_sym(hd, None, None, env)
                };
                xa_mod_pat_list(tail(pat), env, pvars, cons(vec![0, vec![nhd]], kstk))
            }
        }
    }
}

/// Explicit-stack helper rewriting subpattern lists inside compound `match` patterns during module expansion.
pub fn xa_mod_pat_list(xs: Val, env: Val, pvars: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xa_mod_pat_cont(None, pvars, env, kstk)
    } else {
        xa_mod_pat_eval(head(xs), None, env, pvars, cons(vec![1, None, tail(xs)], kstk))
    }
}

/// Continuation step of `xa-mod-pat-eval` reconstructing rewritten patterns and threading collected pattern variables.
pub fn xa_mod_pat_cont(val: Val, pvars: Val, env: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        cons(val, pvars)
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        if (head(fr) == 0) {
            xa_mod_pat_cont(xa_append_fast(nth(1, fr), val), pvars, env, rem)
        } else {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mod_pat_cont(reverse(ndone), pvars, env, rem)
            } else {
                xa_mod_pat_eval(head(todo), None, env, pvars, cons(vec![1, ndone, tail(todo)], rem))
            }
        }
    }
}

/// Qualifies the type annotation on a typed `let` binder `((x T) init)` while leaving the bound variable name bare; a
/// malformed binder (no type, extra elements, or a dotted tail) keeps its shape so `xa-mac-rw-bnd-type-in` rejects it.
pub fn xa_mod_rw_bnd_pair(b: Val, lex: Val, tpset: Val, env: Val) -> Val {
    if pairp(b) {
        let lhs = head(b);
        if (pairp(lhs) && pairp(tail(lhs))) {
            let tps = (if tpset.is_none() { xa_nth_safe(11, env) } else { tpset });
            cons(head(lhs), cons(xa_mod_rw_type(nth(1, lhs), tps, env), tail(tail(lhs))))
        } else {
            lhs
        }
    } else {
        b
    }
}

/// Explicit-stack helper rewriting a list of module expressions under the same lexical scope.
pub fn xa_mod_rw_expr_list(xs: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xa_mod_rw_expr_cont(None, lex, env, kstk)
    } else {
        xa_mod_rw_expr_eval(head(xs), lex, env, cons(vec![0, None, tail(xs), lex], kstk))
    }
}

/// Extends a module-rewriting lexical scope AVL set with all variables bound by a `let`/`let*` binding list.
pub fn xa_mod_lex_add_bnds(bnds: Val, set_2: Val) -> Val {
    if bnds.is_none() {
        set_2
    } else {
        let b = head(bnds);
        let nm = if pairp(b) {
            string_downcase(xa_mac_bnd_var(b).to_string())
        } else {
            string_downcase(b.to_string())
        };
        xa_mod_lex_add_bnds(tail(bnds), xa_avl_put(nm, true, set_2))
    }
}

/// Tests whether a `let` binding list consists strictly of 2-element `(lhs rhs)` pairs before module rewriting.
pub fn xa_mod_bnds_pair_list_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs).is_none() {
        None
    } else {
        let b = head(xs);
        if (pairp(b) && pairp(tail(b)) && tail(tail(b)).is_none()) {
            xa_mod_bnds_pair_list_p(tail(xs))
        } else {
            None
        }
    }
}

/// Tests whether `xs` is a proper (nil-terminated) list before module rewriting.
pub fn xa_mod_proper_list_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs).is_none() {
        None
    } else {
        xa_mod_proper_list_p(tail(xs))
    }
}

/// Tests whether `xs` is a proper list whose every element is a non-empty proper list (for cond/case/match clauses).
pub fn xa_mod_all_proper_pairs_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs).is_none() {
        None
    } else if (pairp(head(xs)) && al_truthy(&(xa_mod_proper_list_p(tail(head(xs)))))) {
        xa_mod_all_proper_pairs_p(tail(xs))
    } else {
        None
    }
}

/// ---- flow analysis: which quasiquote nodes / quoted symbols of a module's macros (and of the helper functions
/// whose result reaches a macro result) can become part of an expansion ----
/// fl is t when the value of the expression may reach the macro result (the default for anything the analysis does
/// not positively know to be consumed as data). The only constructs that stop the flow are listed in
/// xa-mfl-consume-p (comparisons, predicates, arithmetic, string builders), conditions of if/cond, case keys and
/// the key/probe arguments of lookups (assoc/member/map-get/get). acc collects the nodes (pairs) that are
/// templates and, as strings, the names of variables and functions that were seen in a flowing position (fv, the
/// set of those names from the previous pass, makes let-bound variables and helper results flow: fixpoint).
/// Builtins that consume arguments as data (predicates, comparisons, arithmetic, string builders), stopping
/// macro-template flow.
pub fn xa_mfl_consume_p(hn: Val) -> Val {
    (
        (hn == "equal") ||
        (
            (hn == "eq") ||
            (
                (hn == "null") ||
                (
                    (hn == "not") ||
                    (
                        (hn == "pairp") ||
                        (
                            (hn == "symbolp") ||
                            (
                                (hn == "numberp") ||
                                (
                                    (hn == "stringp") ||
                                    (
                                        (hn == "atom") ||
                                        (
                                            (hn == "length") ||
                                            (
                                                (hn == "len") ||
                                                (
                                                    (hn == "has") ||
                                                    (
                                                        (hn == "map-has") ||
                                                        (
                                                            (hn == "str") ||
                                                            (
                                                                (hn == "cat") ||
                                                                (
                                                                    (hn == "format-sexp") ||
                                                                    (
                                                                        (hn == "error") ||
                                                                        (
                                                                            (hn == "=") ||
                                                                            (
                                                                                (hn == "<") ||
                                                                                (
                                                                                    (hn == ">") ||
                                                                                    (
                                                                                        (hn == "<=") ||
                                                                                        (
                                                                                            (hn == ">=") ||
                                                                                            (
                                                                                                (hn == "+") ||
                                                                                                (
                                                                                                    (hn == "-") ||
                                                                                                    (
                                                                                                        (hn == "*") ||
                                                                                                        (
                                                                                                            (hn == "/") ||
                                                                                                            (
                                                                                                                (hn == "mod") ||
                                                                                                                (
                                                                                                                    (hn == "fx=") ||
                                                                                                                    (
                                                                                                                        (hn == "fx<") ||
                                                                                                                        ((hn == "fx>") || ((hn == "fx<=") || ((hn == "fx>=") || ((hn == "fx+") || (hn == "fx-")))))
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

/// results are (parts of) their arguments: the arguments flow when the call's value does
pub fn xa_mfl_derive_p(hn: Val) -> Val {
    (
        (hn == "car") ||
        (
            (hn == "cdr") ||
            (
                (hn == "cadr") ||
                (
                    (hn == "cddr") ||
                    (
                        (hn == "caar") ||
                        (
                            (hn == "nth") ||
                            (
                                (hn == "first") ||
                                ((hn == "second") || ((hn == "third") || ((hn == "rest") || (hn == "last"))))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Table-lookup primitives (`assoc`, `member`, `map-get`, `get`) whose quoted key probes do not flow into macro output.
pub fn xa_mfl_lookup_p(hn: Val) -> Val {
    ((hn == "assoc") || ((hn == "member") || ((hn == "map-get") || (hn == "get"))))
}

/// Pointer-identity (`eq`) list membership check matching AST cons nodes collected by macro-hygiene flow analysis.
pub fn xa_mfl_memq(x: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_eq(x, head(xs)) {
        true
    } else {
        xa_mfl_memq(x, tail(xs))
    }
}

/// Checks whether a symbol appears in the current flowing-names AVL set `fv` during macro-hygiene fixpoint iteration.
pub fn xa_mfl_name_in_p(v: Val, fv: Val) -> Val {
    (
        symbolp(v) &&
        ((!v.is_none()) && (!(xa_sb_has_p(string_downcase(v.to_string()), fv)).is_none()))
    )
}

/// Tests whether any variable in a `bind`/`mv-let` binder list is in the flowing-names set `fv`.
pub fn xa_mfl_names_in_p(vs: Val, fv: Val) -> Val {
    if pairp(vs).is_none() {
        None
    } else if al_truthy(&(xa_mfl_name_in_p(head(vs), fv))) {
        true
    } else {
        xa_mfl_names_in_p(tail(vs), fv)
    }
}

/// Recognizes `(quote ...)` forms during macro-hygiene flow analysis.
pub fn xa_mfl_quote_form_p(x: Val) -> Val {
    (
        pairp(x) &&
        (symbolp(head(x)) && ((string_downcase(head(x).to_string()) == "quote") && pairp(tail(x))))
    )
}

/// Recognizes quoted definition heads (`'def`, `'defun`, `'def-`, `'defun-local`, `'defmacro`) in `(list ...)` builders.
pub fn xa_mfl_definer_quote_p(x: Val) -> Val {
    if al_truthy(&(xa_mfl_quote_form_p(x))) {
        if symbolp(nth(1, x)) {
            {
                let s = string_downcase((nth(1, x)).to_string());
                (
                    (s == "def") ||
                    ((s == "defun") || ((s == "def-") || ((s == "defun-local") || (s == "defmacro"))))
                )
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Thin recursive dispatch helper invoking `xa-mfl-expr` on a subexpression during macro-hygiene flow analysis.
pub fn xa_mfl_sub(e: Val, fl: Val, fv: Val, acc: Val) -> Val {
    xa_mfl_expr(e, fl, fv, acc)
}

/// Folds `xa-mfl-sub` across an expression list under a uniform flow flag `fl`.
pub fn xa_mfl_list(xs: Val, fl: Val, fv: Val, acc: Val) -> Val {
    if pairp(xs) {
        xa_mfl_list(tail(xs), fl, fv, xa_mfl_sub(head(xs), fl, fv, acc))
    } else {
        acc
    }
}

/// lookup arguments: quoted probes are only compared, the other arguments (the table) flow with the call
/// a table that is itself computed (a call) and probed with a quoted key is data: its quoted keys must keep matching the
/// plain probe, so it is not a template and the helpers building it keep their run-time values
/// Recognizes non-quote call expressions so computed lookup tables probed by quoted keys stay unrewritten data.
pub fn xa_mfl_call_form_p(x: Val) -> Val {
    (pairp(x) && (symbolp(head(x)) && (!al_truthy(&(xa_mfl_quote_form_p(x))))))
}

/// Checks whether any argument to a lookup call is a quoted probe literal.
pub fn xa_mfl_any_quote_p(xs: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xa_mfl_quote_form_p(head(xs)))) {
        true
    } else {
        xa_mfl_any_quote_p(tail(xs))
    }
}

/// Propagates macro-hygiene flow to lookup table arguments while excluding quoted probes and computed tables
/// probed by quotes.
pub fn xa_mfl_lookup_args_in(xs: Val, fl: Val, qp: Val, fv: Val, acc: Val) -> Val {
    if pairp(xs) {
        xa_mfl_lookup_args_in(tail(xs), fl, qp, fv, xa_mfl_sub(head(xs), if al_truthy(&(fl)) {
            (
                (!al_truthy(&(xa_mfl_quote_form_p(head(xs))))) &&
                (!(al_truthy(&(qp)) && al_truthy(&(xa_mfl_call_form_p(head(xs))))))
            )
        } else {
            None
        }, fv, acc))
    } else {
        acc
    }
}

/// Entry point propagating macro-hygiene flow across `assoc`/`member`/`map-get`/`get` call arguments.
pub fn xa_mfl_lookup_args(xs: Val, fl: Val, fv: Val, acc: Val) -> Val {
    xa_mfl_lookup_args_in(xs, fl, xa_mfl_any_quote_p(xs), fv, acc)
}

/// (list 'def 'name ...) builds a definition: the quoted name belongs to the use site
pub fn xa_mfl_list_args(xs: Val, fv: Val, acc: Val) -> Val {
    if (pairp(xs) && al_truthy(&(xa_mfl_definer_quote_p(head(xs)))) && pairp(tail(xs))) {
        xa_mfl_list(tail(tail(xs)), true, fv, xa_mfl_sub(nth(1, xs), (!(al_truthy(&(xa_mfl_quote_form_p(nth(1, xs)))))), fv, acc))
    } else {
        xa_mfl_list(xs, true, fv, acc)
    }
}

/// Explicit-stack walk over a `quasiquote` body propagating macro-hygiene flow to depth-0 unquotes (except
/// quoted `',x` data).
pub fn xa_mfl_qq_loop(stk: Val, fl: Val, fv: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let top = head(stk);
        let q = head(top);
        let depth = tail(top);
        let rem = tail(stk);
        if pairp(q).is_none() {
            xa_mfl_qq_loop(rem, fl, fv, acc)
        } else {
            let hd = head(q);
            let tl = tail(q);
            if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
                xa_mfl_qq_loop(xa_chk_push_qq_list(tl, depth, rem), fl, fv, acc)
            } else if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "unquote") ||
                    (string_downcase(hd.to_string()) == "unquote-splicing")) &&
                pairp(tl) &&
                tail(tl).is_none()) {
                if (depth == 0) {
                    xa_mfl_qq_loop(rem, fl, fv, xa_mfl_sub(head(tl), fl, fv, acc))
                } else {
                    xa_mfl_qq_loop(cons(cons(head(tl), (depth - 1)), rem), fl, fv, acc)
                }
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tl) &&
                tail(tl).is_none()) {
                xa_mfl_qq_loop(cons(cons(head(tl), (depth + 1)), rem), fl, fv, acc)
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quote") &&
                (depth == 0) &&
                pairp(tl) &&
                tail(tl).is_none() &&
                al_truthy(&(xa_mtp_hole_p(head(tl))))) {
                xa_mfl_qq_loop(rem, fl, fv, xa_mfl_sub(nth(1, head(tl)), None, fv, acc))
            } else {
                xa_mfl_qq_loop(cons(cons(hd, depth), cons(cons(tl, depth), rem)), fl, fv, acc)
            }
        }
    }
}

/// Propagates macro-hygiene flow across `cond` clauses, treating tests as non-flowing data and bodies as flowing.
pub fn xa_mfl_clauses(cls: Val, fl: Val, fv: Val, acc: Val) -> Val {
    if pairp(cls).is_none() {
        acc
    } else {
        let cl = head(cls);
        xa_mfl_clauses(tail(cls), fl, fv, (if pairp(cl).is_none() { acc } else { (if pairp(tail(cl)).is_none() { xa_mfl_sub(head(cl), fl, fv, acc) } else { xa_mfl_list(tail(cl), fl, fv, xa_mfl_sub(head(cl), None, fv, acc)) }) }))
    }
}

/// Propagates macro-hygiene flow across `case`/`match`/`recv-match` clause bodies while skipping keys/patterns.
pub fn xa_mfl_body_clauses(cls: Val, fl: Val, fv: Val, acc: Val) -> Val {
    if pairp(cls).is_none() {
        acc
    } else {
        let cl = head(cls);
        xa_mfl_body_clauses(tail(cls), fl, fv, (if pairp(cl) { xa_mfl_list(tail(cl), fl, fv, acc) } else { acc }))
    }
}

/// Propagates macro-hygiene flow into `let`/`let*` initializers only when their bound variable name is in `fv`.
pub fn xa_mfl_let_bnds(bnds: Val, fv: Val, acc: Val) -> Val {
    if pairp(bnds).is_none() {
        acc
    } else {
        let b = head(bnds);
        xa_mfl_let_bnds(tail(bnds), fv, if (pairp(b) && pairp(tail(b))) {
            xa_mfl_sub(nth(1, b), xa_mfl_name_in_p((if pairp(head(b)) { head(head(b)) } else { head(b) }), fv), fv, acc)
        } else {
            acc
        })
    }
}

/// Records flowing call nodes/callees and dispatches argument flow rules for consumer, derive, lookup,
/// `list`, and general calls.
pub fn xa_mfl_call(e: Val, hd: Val, hn: Val, tl: Val, fl: Val, fv: Val, acc: Val) -> Val {
    let acc1 = (if (al_truthy(&(fl)) && (!hd.is_none())) { cons(e, cons(hn, acc)) } else { acc });
    if al_truthy(&(xa_mfl_consume_p(hn))) {
        xa_mfl_list(tl, None, fv, acc1)
    } else if al_truthy(&(xa_mfl_derive_p(hn))) {
        xa_mfl_list(tl, fl, fv, acc1)
    } else if al_truthy(&(xa_mfl_lookup_p(hn))) {
        xa_mfl_lookup_args(tl, fl, fv, acc1)
    } else if ((hn == "map-get-or") || (hn == "get-or")) {
        if (pairp(tl) && pairp(tail(tl))) {
            let acc2 = xa_mfl_lookup_args(vec![head(tl), nth(1, tl)], fl, fv, acc1);
            xa_mfl_list(tail(tail(tl)), fl, fv, acc2)
        } else {
            xa_mfl_list(tl, fl, fv, acc1)
        }
    } else if (hn == "list") {
        xa_mfl_list_args(tl, fv, acc1)
    } else {
        xa_mfl_list(tl, true, fv, acc1)
    }
}

/// Core macro-hygiene flow walker collecting template quasiquotes, flowing quoted symbols, and flowing
/// variable/helper names.
pub fn xa_mfl_expr(e: Val, fl: Val, fv: Val, acc: Val) -> Val {
    if symbolp(e) {
        if (al_truthy(&(fl)) && (!e.is_none())) {
            cons(string_downcase(e.to_string()), acc)
        } else {
            acc
        }
    } else if pairp(e).is_none() {
        acc
    } else {
        let hd = head(e);
        let tl = tail(e);
        if symbolp(hd).is_none() {
            xa_mfl_list(e, true, fv, acc)
        } else {
            let hn = string_downcase(hd.to_string());
            if (hn == "__xa_vec_lit") {
                acc
            } else if (hn == "quote") {
                if (al_truthy(&(fl)) && pairp(tl) && symbolp(head(tl)) && (!head(tl).is_none())) {
                    cons(e, acc)
                } else {
                    acc
                }
            } else if (hn == "quasiquote") {
                if (pairp(tl) && tail(tl).is_none()) {
                    xa_mfl_qq_loop(vec![cons(head(tl), 0)], fl, fv, (if al_truthy(&(fl)) { cons(e, acc) } else { acc }))
                } else {
                    acc
                }
            } else if (hn == "if") {
                if pairp(tl) {
                    xa_mfl_list(tail(tl), fl, fv, xa_mfl_sub(head(tl), None, fv, acc))
                } else {
                    acc
                }
            } else if (hn == "cond") {
                xa_mfl_clauses(tl, fl, fv, acc)
            } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
                if pairp(tl) {
                    xa_mfl_list(tail(tl), fl, fv, xa_mfl_let_bnds(head(tl), fv, acc))
                } else {
                    acc
                }
            } else if ((hn == "bind") || (hn == "mv-let")) {
                if (pairp(tl) && pairp(tail(tl))) {
                    xa_mfl_list(tail(tail(tl)), fl, fv, xa_mfl_sub(nth(1, tl), xa_mfl_names_in_p(head(tl), fv), fv, acc))
                } else {
                    acc
                }
            } else if (hn == "lambda") {
                if pairp(tl) {
                    xa_mfl_list(tail(tl), fl, fv, acc)
                } else {
                    acc
                }
            } else if (hn == "case") {
                if pairp(tl) {
                    xa_mfl_body_clauses(tail(tl), fl, fv, xa_mfl_sub(head(tl), None, fv, acc))
                } else {
                    acc
                }
            } else if (hn == "match") {
                if pairp(tl) {
                    xa_mfl_body_clauses(tail(tl), fl, fv, xa_mfl_sub(head(tl), true, fv, acc))
                } else {
                    acc
                }
            } else if (hn == "recv-match") {
                xa_mfl_body_clauses(tl, fl, fv, acc)
            } else if ((hn == "and") ||
                (hn == "or") ||
                (hn == "progn") ||
                (hn == "values") ||
                (hn == "catch-return") ||
                (hn == "return-val") ||
                (hn == "with-arena") ||
                (hn == "future") ||
                (hn == "->>")) {
                xa_mfl_list(tl, fl, fv, acc)
            } else {
                xa_mfl_call(e, hd, hn, tl, fl, fv, acc)
            }
        }
    }
}

/// Walks a function/macro body sequence so only the final tail expression inherits return flow `t`.
pub fn xa_mfl_body_loop(xs: Val, fv: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        acc
    } else if pairp(tail(xs)).is_none() {
        xa_mfl_sub(head(xs), true, fv, acc)
    } else {
        xa_mfl_body_loop(tail(xs), fv, xa_mfl_sub(head(xs), None, fv, acc))
    }
}

/// the analysable functions of a module: (macro-p name body-forms); macros always return their body's value,
/// helper functions only when some flowing position names them (name in fv)
pub fn xa_mfl_specs(forms: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        xa_mfl_specs(tail(forms), if (pairp(f) && symbolp(head(f)) && pairp(tail(f)) && pairp(tail(tail(f)))) {
            {
                let hn = string_downcase(head(f).to_string());
                if ((hn == "defmacro") && symbolp(nth(1, f))) {
                    cons(vec![true, "", tail(tail(tail(f)))], acc)
                } else if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                    (!(xa_def_hdr_name(nth(1, f))).is_none())) {
                    cons(
                        vec![
                            None,
                            string_downcase((xa_def_hdr_name(nth(1, f))).to_string()),
                            nth(4, xa_split_defun_sig(tail(tail(tail(f)))))
                        ],
                        acc
                    )
                } else {
                    acc
                }
            }
        } else {
            acc
        })
    }
}

/// Fast-path check reporting whether a module defines at least one `defmacro` needing hygiene flow analysis.
pub fn xa_mfl_has_macro_p(specs: Val) -> Val {
    if specs.is_none() {
        None
    } else if al_truthy(&(head(head(specs)))) {
        true
    } else {
        xa_mfl_has_macro_p(tail(specs))
    }
}

/// Runs one flow-analysis sweep over all module macros plus any helper functions currently in `fv`.
pub fn xa_mfl_pass(specs: Val, fv: Val, acc: Val) -> Val {
    if specs.is_none() {
        acc
    } else {
        let sp = head(specs);
        xa_mfl_pass(tail(specs), fv, if (al_truthy(&(nth(0, sp))) || (!(xa_sb_has_p(nth(1, sp), fv)).is_none())) {
            xa_mfl_body_loop(nth(2, sp), fv, acc)
        } else {
            acc
        })
    }
}

/// Adds newly discovered flowing variable and helper names from a pass accumulator into the `fv` AVL set.
pub fn xa_mfl_grow(acc: Val, fv: Val) -> Val {
    if acc.is_none() {
        fv
    } else if (stringp(head(acc)) && (xa_sb_has_p(head(acc), fv)).is_none()) {
        xa_mfl_grow(tail(acc), xa_avl_put(head(acc), true, fv))
    } else {
        xa_mfl_grow(tail(acc), fv)
    }
}

/// Filters the pass accumulator down to AST pair nodes proven to flow into macro expansions.
pub fn xa_mfl_nodes(acc: Val, out: Val) -> Val {
    if acc.is_none() {
        out
    } else if pairp(head(acc)) {
        xa_mfl_nodes(tail(acc), cons(head(acc), out))
    } else {
        xa_mfl_nodes(tail(acc), out)
    }
}

/// Iterates `xa-mfl-pass` to a fixpoint over `fv`, returning `(flowing-names . template-nodes)` for the module.
pub fn xa_mfl_fix(specs: Val, fv: Val) -> Val {
    let acc = xa_mfl_pass(specs, fv, None);
    let nf = xa_mfl_grow(acc, fv);
    if al_eq(nf, fv) {
        cons(fv, xa_mfl_nodes(acc, None))
    } else {
        xa_mfl_fix(specs, nf)
    }
}

/// (flowing-names . template-nodes) of a module body (list of forms)
pub fn xa_mfl_module(forms: Val) -> Val {
    let specs = xa_mfl_specs(forms, None);
    if al_truthy(&(xa_mfl_has_macro_p(specs))) {
        xa_mfl_fix(specs, None)
    } else {
        cons(None, None)
    }
}

/// ---- scope-aware template walker ----
/// Recognizes 1-argument `unquote` or `unquote-splicing` template holes inside a quasiquote.
pub fn xa_mtp_hole_p(x: Val) -> Val {
    if pairp(x) {
        if symbolp(head(x)) {
            if pairp(tail(x)) {
                if tail(tail(x)).is_none() {
                    {
                        let hn = string_downcase(head(x).to_string());
                        ((hn == "unquote") || (hn == "unquote-splicing"))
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
    }
}

/// Rewrites the expression inside a macro-template `,x` or `,@x` hole in the defining macro's lexical environment.
pub fn xa_mtp_hole(x: Val, mlex: Val, env: Val) -> Val {
    vec![head(x), xa_mod_rw_expr(nth(1, x), mlex, env)]
}

/// template data / unsupported shapes: nothing is renamed, only unquote holes are processed
pub fn xa_mtp_opaque(f: Val, mlex: Val, env: Val) -> Val {
    xa_mod_rw_qq_eval(f, 0, mlex, env, None)
}

/// Qualifies a free symbol inside a macro template while leaving unrecognized pre-qualified `other/name`
/// symbols untouched.
pub fn xa_mtp_sym(s: Val, sc: Val, env: Val) -> Val {
    let nm = string_downcase(s.to_string());
    let sl = xa_mod_last_slash(nm, 0, -1);
    if ((sl >= 0) &&
        ((sl <= 0) ||
            (xa_sb_has_p(
                (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                nth(5, env)
            )).is_none())) {
        s
    } else {
        xa_mod_rw_sym(s, sc, None, env)
    }
}

/// Adds a parameter or binder symbol (ignoring `&rest` and holes) to the template walker's local scope set.
pub fn xa_mtp_bind(x: Val, sc: Val) -> Val {
    let s = (if (pairp(x) && xa_mtp_hole_p(x).is_none()) { head(x) } else { x });
    if (symbolp(s) && (!s.is_none()) && (!(string_downcase(s.to_string()) == "&rest"))) {
        xa_avl_put(string_downcase(s.to_string()), true, sc)
    } else {
        sc
    }
}

/// Reverses accumulated prefix elements onto a dotted or unquoted tail during template list rewriting.
pub fn xa_mtp_rev_onto(acc: Val, tail_2: Val) -> Val {
    if acc.is_none() {
        tail_2
    } else {
        xa_mtp_rev_onto(tail(acc), cons(head(acc), tail_2))
    }
}

/// Thin dispatch helper invoking `xa-mtp-expr-tp` on a template subform with the active type-parameter set.
pub fn xa_mtp_sub(f: Val, sc: Val, mlex: Val, env: Val, tpset: Val) -> Val {
    xa_mtp_expr_tp(f, sc, mlex, env, tpset)
}

/// Rewrites a template list element-by-element while preserving improper tails and unquote-tail holes.
pub fn xa_mtp_list_loop(xs: Val, sc: Val, mlex: Val, env: Val, tpset: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs).is_none() {
        xa_mtp_rev_onto(acc, xs)
    } else if al_truthy(&(xa_mtp_hole_p(xs))) {
        xa_mtp_rev_onto(acc, xa_mtp_hole(xs, mlex, env))
    } else {
        xa_mtp_list_loop(tail(xs), sc, mlex, env, tpset, cons(xa_mtp_sub(head(xs), sc, mlex, env, tpset), acc))
    }
}

/// Entry point rewriting all elements of a code list inside a macro quasiquote template.
pub fn xa_mtp_list(xs: Val, sc: Val, mlex: Val, env: Val, tpset: Val) -> Val {
    xa_mtp_list_loop(xs, sc, mlex, env, tpset, None)
}

/// names a (proper) parameter / variable list binds; nil when the shape is not a plain list of symbols,
/// typed pairs (name type [default]) and unquote holes
pub fn xa_mtp_params_ok(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        None
    } else if al_truthy(&(xa_mtp_hole_p(ps))) {
        true
    } else {
        let p = head(ps);
        if (symbolp(p) ||
            al_truthy(&(xa_mtp_hole_p(p))) ||
            (pairp(p) &&
                (symbolp(head(p)) || al_truthy(&(xa_mtp_hole_p(head(p))))) &&
                pairp(tail(p)) &&
                al_truthy(&(xa_proper_list_p(p))) &&
                (xa_list_len(p) <= 3))) {
            xa_mtp_params_ok(tail(ps))
        } else {
            None
        }
    }
}

/// Qualifies a non-hole type symbol inside a macro template while keeping `!T` unique annotations, `tpset` type
/// parameters, and unrecognized pre-qualified `other/T` symbols unprefixed.
pub fn xa_mtp_type_sym(s: Val, tpset: Val, env: Val) -> Val {
    let raw = s.to_string();
    if ((raw.len() > 0) && (al_at(raw, 0) == 33)) {
        s
    } else {
        let nm = string_downcase(raw);
        let sl = xa_mod_last_slash(nm, 0, -1);
        if ((sl >= 0) &&
            ((sl <= 0) ||
                (xa_sb_has_p(
                    (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    nth(5, env)
                )).is_none())) {
            s
        } else {
            xa_mod_rw_sym(s, tpset, true, env)
        }
    }
}

/// Explicit-stack evaluator qualifying compound template type annotations while routing unquote holes at any depth
/// through `xa-mtp-hole` in the macro's lexical environment.
pub fn xa_mtp_type_eval(texpr: Val, tpset: Val, mlex: Val, env: Val, kstk: Val) -> Val {
    if al_truthy(&(xa_mtp_hole_p(texpr))) {
        xa_mtp_type_cont(xa_mtp_hole(texpr, mlex, env), tpset, mlex, env, kstk)
    } else if (symbolp(texpr) && (!texpr.is_none())) {
        xa_mtp_type_cont(xa_mtp_type_sym(texpr, tpset, env), tpset, mlex, env, kstk)
    } else if pairp(texpr) {
        xa_mtp_type_eval(head(texpr), tpset, mlex, env, cons(vec![0, None, tail(texpr)], kstk))
    } else {
        xa_mtp_type_cont(texpr, tpset, mlex, env, kstk)
    }
}

/// Continuation step of `xa-mtp-type-eval` rebuilding rewritten compound template type lists and unquote tails.
pub fn xa_mtp_type_cont(val: Val, tpset: Val, mlex: Val, env: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let ndone = cons(val, nth(1, fr));
        let todo = nth(2, fr);
        if todo.is_none() {
            xa_mtp_type_cont(reverse(ndone), tpset, mlex, env, rem)
        } else if al_truthy(&(xa_mtp_hole_p(todo))) {
            xa_mtp_type_cont(xa_mtp_rev_onto(ndone, xa_mtp_hole(todo, mlex, env)), tpset, mlex, env, rem)
        } else if pairp(todo).is_none() {
            xa_mtp_type_cont(xa_mtp_rev_onto(ndone, todo), tpset, mlex, env, rem)
        } else {
            xa_mtp_type_eval(head(todo), tpset, mlex, env, cons(vec![0, ndone, tail(todo)], rem))
        }
    }
}

/// Rewrites a template type annotation recursively so unquote holes at any depth run in the macro's lexical
/// environment while non-hole type names are module-qualified with `tpset` left unprefixed.
pub fn xa_mtp_type(texpr: Val, tpset: Val, mlex: Val, env: Val) -> Val {
    xa_mtp_type_eval(texpr, tpset, mlex, env, None)
}

/// Collects literal parameter binders before any refinement is rewritten, leaving unquote holes opaque.
pub fn xa_mtp_params_scope(ps: Val, sc: Val) -> Val {
    if (pairp(ps).is_none() || al_truthy(&(xa_mtp_hole_p(ps)))) {
        sc
    } else {
        xa_mtp_params_scope(tail(ps), xa_mtp_bind(head(ps), sc))
    }
}

/// Rewrites parameter type annotations and refinements using the full parameter scope for predicates.
pub fn xa_mtp_params_loop(ps: Val, sc: Val, mlex: Val, env: Val, tpset: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if pairp(ps).is_none() {
        xa_mtp_rev_onto(acc, ps)
    } else if al_truthy(&(xa_mtp_hole_p(ps))) {
        xa_mtp_rev_onto(acc, xa_mtp_hole(ps, mlex, env))
    } else {
        let p = head(ps);
        xa_mtp_params_loop(tail(ps), sc, mlex, env, tpset, cons(
            (if al_truthy(&(xa_mtp_hole_p(p))) { xa_mtp_hole(p, mlex, env) } else { (if pairp(p) { {
                let pn = (if al_truthy(&(xa_mtp_hole_p(head(p)))) { xa_mtp_hole(head(p), mlex, env) } else { head(p) });
                if pairp(tail(tail(p))) {
                    vec![pn, xa_mtp_type(nth(1, p), tpset, mlex, env), xa_mtp_sub(nth(2, p), sc, mlex, env, tpset)]
                } else {
                    vec![pn, xa_mtp_type(nth(1, p), tpset, mlex, env)]
                }
            } } else { p }) }),
            acc
        ))
    }
}

/// Returns the rewritten binder list and its full lexical scope for the template's body and contracts.
pub fn xa_mtp_params(ps: Val, sc: Val, mlex: Val, env: Val, tpset: Val) -> Val {
    let psc = xa_mtp_params_scope(ps, sc);
    cons(xa_mtp_params_loop(ps, psc, mlex, env, tpset, None), psc)
}

/// Rewrites a `(lambda params [-> ret] body...)` form inside a macro template with parameter scoping, falling back to
/// opaque on exotic shapes.
pub fn xa_mtp_lambda(f: Val, sc: Val, mlex: Val, env: Val, tpset: Val) -> Val {
    if (pairp(tail(f)) && al_truthy(&(xa_mtp_params_ok(nth(1, f))))) {
        let pr = xa_mtp_params(nth(1, f), sc, mlex, env, tpset);
        let rest = tail(tail(f));
        if al_truthy(&(xa_defun_has_ret_p(rest))) {
            cons(
                head(f),
                cons(
                    head(pr),
                    cons(
                        sym("->"),
                        cons(
                            xa_mtp_type(nth(1, rest), tpset, mlex, env),
                            xa_mtp_list(tail(tail(rest)), tail(pr), mlex, env, tpset)
                        )
                    )
                )
            )
        } else {
            cons(head(f), cons(head(pr), xa_mtp_list(rest, tail(pr), mlex, env, tpset)))
        }
    } else {
        xa_mtp_opaque(f, mlex, env)
    }
}

/// Validates a template def header: a symbol, a hole, or a generic `(name tp...)` whose head is a symbol or hole
/// and whose type parameters are plain symbols.
pub fn xa_mtp_def_hdr_ok(hdr: Val) -> Val {
    if symbolp(hdr) {
        (!hdr.is_none())
    } else if al_truthy(&(xa_mtp_hole_p(hdr))) {
        true
    } else if (pairp(hdr) &&
        al_truthy(&(xa_proper_list_p(hdr))) &&
        pairp(tail(hdr)) &&
        ((symbolp(head(hdr)) && (!head(hdr).is_none())) || al_truthy(&(xa_mtp_hole_p(head(hdr)))))) {
        xa_mtp_syms_p(tail(hdr))
    } else {
        None
    }
}

/// Tests that every element of a proper list is a non-nil symbol (template generic type parameters).
pub fn xa_mtp_syms_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (symbolp(head(xs)) && (!head(xs).is_none())) {
        xa_mtp_syms_p(tail(xs))
    } else {
        None
    }
}

/// Explicit-stack predicate detecting whether a template return-annotation subform mentions `result` outside
/// quoted data and unquote holes.
pub fn xa_mtp_mentions_result_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if al_truthy(&(xa_mtp_hole_p(expr))) {
            xa_mtp_mentions_result_p(rem)
        } else if symbolp(expr) {
            if (string_downcase(expr.to_string()) == "result") {
                true
            } else {
                xa_mtp_mentions_result_p(rem)
            }
        } else if pairp(expr) {
            let hd = head(expr);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "quote") || (hd.to_string() == "__xa_vec_lit"))) {
                xa_mtp_mentions_result_p(rem)
            } else {
                xa_mtp_mentions_result_p(cons(head(expr), cons(tail(expr), rem)))
            }
        } else {
            xa_mtp_mentions_result_p(rem)
        }
    }
}

/// Mirrors `xa-mod-rw-ret-sig`: decides whether a 2-element `(T P)` template return spec is a refinement
/// `(Type (pred result ...))` rather than a generic type application, handling unquote holes cleanly.
pub fn xa_mtp_ret_refined_p(rawret: Val, env: Val, tpset: Val) -> Val {
    let t0 = head(rawret);
    let p0 = nth(1, rawret);
    let res_is_tp = ((!tpset.is_none()) && (!(xa_sb_has_p("result", tpset)).is_none()));
    let ment_res = (if res_is_tp.is_none() { xa_mtp_mentions_result_p(vec![p0]) } else { None });
    if (pairp(p0).is_none() || al_truthy(&(xa_mtp_hole_p(p0)))) {
        None
    } else if al_truthy(&(xa_mtp_hole_p(t0))) {
        if al_truthy(&(ment_res)) {
            ment_res
        } else {
            xa_ret_pred_head_ctx_p(p0, vec![sym("env"), env])
        }
    } else if symbolp(t0) {
        let ts = string_downcase(t0.to_string());
        if ((ts == "values") || (ts == "fn") || (ts == "struct") || (ts == "?") || (ts == "tuple")) {
            None
        } else if ((xa_mod_type_arity(t0, env) == 1) && ment_res.is_none()) {
            None
        } else if (((ts == "list") ||
                (ts == "vec") ||
                (ts == "pvec") ||
                (ts == "!vec") ||
                (ts == "future") ||
                (ts == "pid")) &&
            ment_res.is_none() &&
            (xa_ret_pred_head_ctx_p(p0, vec![sym("env"), env])).is_none()) {
            None
        } else {
            true
        }
    } else {
        true
    }
}

/// Rewrites a template def's `->` return spec: a hole in the macro's lexical environment, a refinement as a
/// rewritten type plus a predicate scoped over params and `result`, otherwise a rewritten compound type.
pub fn xa_mtp_ret(rawret: Val, sc: Val, mlex: Val, env: Val, tpset: Val) -> Val {
    if al_truthy(&(xa_mtp_hole_p(rawret))) {
        xa_mtp_hole(rawret, mlex, env)
    } else if (pairp(rawret) &&
        al_truthy(&(xa_proper_list_p(rawret))) &&
        pairp(tail(rawret)) &&
        tail(tail(rawret)).is_none() &&
        al_truthy(&(xa_mtp_ret_refined_p(rawret, env, tpset)))) {
        vec![
            xa_mtp_type(head(rawret), tpset, mlex, env),
            xa_mtp_expr_tp(nth(1, rawret), xa_avl_put("result", true, sc), mlex, env, tpset)
        ]
    } else {
        xa_mtp_type(rawret, tpset, mlex, env)
    }
}

/// Rewrites leading `requires`/`ensures`/`decreases` clauses of a template `def` body (putting `result` in scope
/// only inside `ensures`), then rewrites the remaining body forms without `result` in scope.
pub fn xa_mtp_contracts_body(xs: Val, sc: Val, mlex: Val, env: Val, tpset: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs).is_none() {
        xa_mtp_rev_onto(acc, xs)
    } else if al_truthy(&(xa_mtp_hole_p(xs))) {
        xa_mtp_rev_onto(acc, xa_mtp_hole(xs, mlex, env))
    } else {
        let f = head(xs);
        if al_truthy(&(xa_mtp_hole_p(f))) {
            xa_mtp_contracts_body(tail(xs), sc, mlex, env, tpset, cons(xa_mtp_hole(f, mlex, env), acc))
        } else if ((!tail(xs).is_none()) && pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "ensures") {
                xa_mtp_contracts_body(tail(xs), sc, mlex, env, tpset, cons(cons(head(f), xa_mtp_list(tail(f), xa_avl_put("result", true, sc), mlex, env, tpset)), acc))
            } else if ((hn == "requires") || (hn == "decreases")) {
                xa_mtp_contracts_body(tail(xs), sc, mlex, env, tpset, cons(cons(head(f), xa_mtp_list(tail(f), sc, mlex, env, tpset)), acc))
            } else {
                xa_mtp_list_loop(xs, sc, mlex, env, tpset, acc)
            }
        } else {
            xa_mtp_list_loop(xs, sc, mlex, env, tpset, acc)
        }
    }
}

/// (def name params [-> ret] [caps] body...) emitted by a template, with a plain, hole, or generic `(name tp...)`
/// header (a nested `defmacro` keeps its plain body): the name belongs to the use site, params scope contracts and
/// body (`result` only in return refinements and `ensures`), and parameter/return/body types thread `tpset`.
pub fn xa_mtp_def(f: Val, sc: Val, mlex: Val, env: Val, tpset: Val) -> Val {
    let hdr = (if pairp(tail(f)) { nth(1, f) } else { None });
    let shape_ok = if pairp(tail(f)) {
        if pairp(tail(tail(f))) {
            if al_truthy(&(xa_mtp_def_hdr_ok(hdr))) {
                if al_truthy(&(if symbolp(hdr) {
                        true
                    } else {
                        al_or(xa_mtp_hole_p(hdr), || (string_downcase(head(f).to_string()) == "defmacro").is_none())
                    })) {
                    xa_mtp_params_ok(nth(2, f))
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
    let isdm = (string_downcase(head(f).to_string()) == "defmacro");
    let sig = (if shape_ok.is_none() { None } else { (if al_truthy(&(isdm)) { vec![None, None, None, None, tail(tail(tail(f)))] } else { xa_split_defun_sig(tail(tail(tail(f)))) }) });
    if al_truthy(&(shape_ok)) {
        let genp = (pairp(hdr) && xa_mtp_hole_p(hdr).is_none());
        let tpset1 = if al_truthy(&(genp)) {
            xa_str_list_to_avl(xa_mtp_tparam_names(tail(hdr), None), tpset)
        } else {
            tpset
        };
        let pr = xa_mtp_params(nth(2, f), sc, mlex, env, tpset1);
        let bsc = tail(pr);
        let nhdr = (if al_truthy(&(xa_mtp_hole_p(hdr))) { xa_mtp_hole(hdr, mlex, env) } else { (if (al_truthy(&(genp)) && al_truthy(&(xa_mtp_hole_p(head(hdr))))) { cons(xa_mtp_hole(head(hdr), mlex, env), tail(hdr)) } else { hdr }) });
        let nret = (if al_truthy(&(nth(0, sig))) { xa_mtp_ret(nth(1, sig), bsc, mlex, env, tpset1) } else { None });
        let nbody = if al_truthy(&(isdm)) {
            xa_mtp_list(nth(4, sig), bsc, mlex, env, tpset1)
        } else {
            xa_mtp_contracts_body(nth(4, sig), bsc, mlex, env, tpset1, None)
        };
        let withcap = if al_truthy(&(nth(2, sig))) {
            cons(xa_mtp_opaque(nth(3, sig), mlex, env), nbody)
        } else {
            nbody
        };
        cons(
            head(f),
            cons(
                nhdr,
                cons(
                    head(pr),
                    (if al_truthy(&(nth(0, sig))) { cons(sym("->"), cons(nret, withcap)) } else { withcap })
                )
            )
        )
    } else {
        xa_mtp_opaque(f, mlex, env)
    }
}

/// Lowercase names of a template def's generic type parameter symbols.
pub fn xa_mtp_tparam_names(tps: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else {
        xa_mtp_tparam_names(tail(tps), cons(string_downcase(head(tps).to_string()), acc))
    }
}

/// Validates that a template `let`/`let*`/`par-let` binding list has recognizable binder shapes before
/// scope-aware rewriting.
pub fn xa_mtp_bnds_ok(bnds: Val) -> Val {
    if bnds.is_none() {
        true
    } else if pairp(bnds).is_none() {
        None
    } else {
        let b = head(bnds);
        if ((symbolp(b) && (!b.is_none())) ||
            al_truthy(&(xa_mtp_hole_p(b))) ||
            (pairp(b) &&
                al_truthy(&(xa_proper_list_p(b))) &&
                pairp(tail(b)) &&
                tail(tail(b)).is_none() &&
                (symbolp(head(b)) ||
                    al_truthy(&(xa_mtp_hole_p(head(b)))) ||
                    (pairp(head(b)) &&
                        (symbolp(head(head(b))) || al_truthy(&(xa_mtp_hole_p(head(head(b)))))) &&
                        pairp(tail(head(b))) &&
                        tail(tail(head(b))).is_none())))) {
            xa_mtp_bnds_ok(tail(bnds))
        } else {
            None
        }
    }
}

/// rewrite the inits of a let-style binding list; returns (rewritten-bindings . scope-for-body)
pub fn xa_mtp_bnds_loop(bnds: Val, sc: Val, isstar: Val, nsc: Val, mlex: Val, env: Val, tpset: Val, acc: Val) -> Val {
    if pairp(bnds).is_none() {
        cons(reverse(acc), nsc)
    } else {
        let b = head(bnds);
        if al_truthy(&(xa_mtp_hole_p(b))) {
            xa_mtp_bnds_loop(tail(bnds), sc, isstar, nsc, mlex, env, tpset, cons(xa_mtp_hole(b, mlex, env), acc))
        } else if pairp(b) {
            let lhs = head(b);
            let init = xa_mtp_sub(nth(1, b), (if al_truthy(&(isstar)) { nsc } else { sc }), mlex, env, tpset);
            let nlhs = (if al_truthy(&(xa_mtp_hole_p(lhs))) { xa_mtp_hole(lhs, mlex, env) } else { (if pairp(lhs) { vec![
                if al_truthy(&(xa_mtp_hole_p(head(lhs)))) {
                    xa_mtp_hole(head(lhs), mlex, env)
                } else {
                    head(lhs)
                },
                xa_mtp_type(nth(1, lhs), tpset, mlex, env)
            ] } else { lhs }) });
            xa_mtp_bnds_loop(tail(bnds), sc, isstar, xa_mtp_bind(lhs, nsc), mlex, env, tpset, cons(vec![nlhs, init], acc))
        } else {
            xa_mtp_bnds_loop(tail(bnds), sc, isstar, xa_mtp_bind(b, nsc), mlex, env, tpset, cons(b, acc))
        }
    }
}

/// Rewrites a template `let`/`let*`/`par-let` with proper parallel/sequential scoping, falling back to
/// opaque on exotic shapes.
pub fn xa_mtp_let(f: Val, sc: Val, mlex: Val, env: Val, tpset: Val) -> Val {
    let bnds = nth(1, f);
    if pairp(tail(f)).is_none() {
        xa_mtp_opaque(f, mlex, env)
    } else if al_truthy(&(xa_mtp_hole_p(bnds))) {
        cons(head(f), cons(xa_mtp_hole(bnds, mlex, env), xa_mtp_list(tail(tail(f)), sc, mlex, env, tpset)))
    } else if al_truthy(&(xa_mtp_bnds_ok(bnds))) {
        let isstar = (string_downcase(head(f).to_string()) == "let*");
        let br = xa_mtp_bnds_loop(bnds, sc, isstar, sc, mlex, env, tpset, None);
        cons(head(f), cons(head(br), xa_mtp_list(tail(tail(f)), tail(br), mlex, env, tpset)))
    } else {
        xa_mtp_opaque(f, mlex, env)
    }
}

/// Rewrites a template `bind`/`mv-let` form, qualifying the producer in outer scope and body in extended binder scope.
pub fn xa_mtp_bind_form(f: Val, sc: Val, mlex: Val, env: Val, tpset: Val) -> Val {
    if (pairp(tail(f)) && pairp(tail(tail(f))) && al_truthy(&(xa_mtp_params_ok(nth(1, f))))) {
        let pr = xa_mtp_params(nth(1, f), sc, mlex, env, tpset);
        cons(
            head(f),
            cons(
                head(pr),
                cons(
                    xa_mtp_sub(nth(2, f), sc, mlex, env, tpset),
                    xa_mtp_list(tail(tail(tail(f))), tail(pr), mlex, env, tpset)
                )
            )
        )
    } else {
        xa_mtp_opaque(f, mlex, env)
    }
}

/// Rewrites all `cond` clauses inside a macro template while preserving unquote-hole clauses and dotted tails.
pub fn xa_mtp_cond_cls(cls: Val, sc: Val, mlex: Val, env: Val, tpset: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else if pairp(cls).is_none() {
        xa_mtp_rev_onto(acc, cls)
    } else if al_truthy(&(xa_mtp_hole_p(cls))) {
        xa_mtp_rev_onto(acc, xa_mtp_hole(cls, mlex, env))
    } else {
        let cl = head(cls);
        xa_mtp_cond_cls(tail(cls), sc, mlex, env, tpset, cons(
            if al_truthy(&(xa_mtp_hole_p(cl))) {
                xa_mtp_hole(cl, mlex, env)
            } else {
                xa_mtp_list(cl, sc, mlex, env, tpset)
            },
            acc
        ))
    }
}

/// Rewrites `case` clause bodies inside a macro template while keeping key datums opaque (only expanding unquote holes).
pub fn xa_mtp_case_cls(cls: Val, sc: Val, mlex: Val, env: Val, tpset: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else if pairp(cls).is_none() {
        xa_mtp_rev_onto(acc, cls)
    } else if al_truthy(&(xa_mtp_hole_p(cls))) {
        xa_mtp_rev_onto(acc, xa_mtp_hole(cls, mlex, env))
    } else {
        let cl = head(cls);
        xa_mtp_case_cls(tail(cls), sc, mlex, env, tpset, cons(
            (if al_truthy(&(xa_mtp_hole_p(cl))) { xa_mtp_hole(cl, mlex, env) } else { (if pairp(cl) { cons(xa_mtp_opaque(head(cl), mlex, env), xa_mtp_list(tail(cl), sc, mlex, env, tpset)) } else { cl }) }),
            acc
        ))
    }
}

/// Explicit-stack check detecting whether a template match pattern contains any `,` or `,@` unquote holes.
pub fn xa_mtp_pat_has_hole(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else if al_truthy(&(xa_mtp_hole_p(head(stk)))) {
        true
    } else if pairp(head(stk)) {
        xa_mtp_pat_has_hole(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))))
    } else {
        xa_mtp_pat_has_hole(tail(stk))
    }
}

/// variables an opaque (hole-carrying) pattern may bind: every symbol except list heads, quoted data, _ and t
pub fn xa_mtp_pat_syms(stk: Val, sc: Val) -> Val {
    if stk.is_none() {
        sc
    } else if symbolp(head(stk)) {
        let s = string_downcase(head(stk).to_string());
        if (head(stk).is_none() || (s == "_") || (s == "t")) {
            xa_mtp_pat_syms(tail(stk), sc)
        } else {
            xa_mtp_pat_syms(tail(stk), xa_avl_put(s, true, sc))
        }
    } else if pairp(head(stk)) {
        let p = head(stk);
        if (symbolp(head(p)) &&
            ((string_downcase(head(p).to_string()) == "quote") ||
                (string_downcase(head(p).to_string()) == "__xa_vec_lit"))) {
            xa_mtp_pat_syms(tail(stk), sc)
        } else {
            xa_mtp_pat_syms(cons(
                (if symbolp(head(p)) { tail(p) } else { head(p) }),
                cons((if symbolp(head(p)) { None } else { tail(p) }), tail(stk))
            ), sc)
        }
    } else {
        xa_mtp_pat_syms(tail(stk), sc)
    }
}

/// Rewrites `match`/`recv-match` clauses in a macro template with pattern-bound variables shadowing module bindings.
pub fn xa_mtp_match_cls(cls: Val, isrecv: Val, sc: Val, mlex: Val, env: Val, tpset: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else if pairp(cls).is_none() {
        xa_mtp_rev_onto(acc, cls)
    } else if al_truthy(&(xa_mtp_hole_p(cls))) {
        xa_mtp_rev_onto(acc, xa_mtp_hole(cls, mlex, env))
    } else {
        let cl = head(cls);
        xa_mtp_match_cls(tail(cls), isrecv, sc, mlex, env, tpset, cons(
            (if al_truthy(&(xa_mtp_hole_p(cl))) { xa_mtp_hole(cl, mlex, env) } else { (if pairp(cl).is_none() { cl } else { (if (al_truthy(&(isrecv)) &&
                pairp(head(cl)) &&
                symbolp(head(head(cl))) &&
                (string_downcase(head(head(cl)).to_string()) == ":after") &&
                pairp(tail(head(cl)))) { cons(
                vec![head(head(cl)), xa_mtp_sub(nth(1, head(cl)), sc, mlex, env, tpset)],
                xa_mtp_list(tail(cl), sc, mlex, env, tpset)
            ) } else { (if al_truthy(&(xa_mtp_pat_has_hole(vec![head(cl)]))) { cons(
                xa_mtp_opaque(head(cl), mlex, env),
                xa_mtp_list(tail(cl), xa_mtp_pat_syms(vec![head(cl)], sc), mlex, env, tpset)
            ) } else { {
                let pr = xa_mod_pat_eval(head(cl), None, env, sc, None);
                cons(head(pr), xa_mtp_list(tail(cl), tail(pr), mlex, env, tpset))
            } }) }) }) }),
            acc
        ))
    }
}

/// Qualifies a macro-template call head, rewriting unshadowed control/effectful builtins to unshadowable `__xa_b_*` aliases.
pub fn xa_mtp_call_head(s: Val, sc: Val, env: Val) -> Val {
    let r = xa_mtp_sym(s, sc, env);
    if (symbolp(r) && al_eq(r, s) && (!s.is_none())) {
        let nm = string_downcase(s.to_string());
        if ((xa_sb_has_p(nm, sc)).is_none() && al_truthy(&(xa_mtp_shielded_bi_p(nm)))) {
            string_to_symbol(concat("__xa_b_", nm))
        } else {
            r
        }
    } else {
        r
    }
}

/// Core scope-aware macro-template walker qualifying free module symbols while threading `tpset` into nested
/// type annotations and leaving binders, quotes, and decls intact.
pub fn xa_mtp_expr_tp(f: Val, sc: Val, mlex: Val, env: Val, tpset: Val) -> Val {
    if pairp(f).is_none() {
        if (symbolp(f) && (!f.is_none())) {
            xa_mtp_sym(f, sc, env)
        } else {
            f
        }
    } else if al_truthy(&(xa_mtp_hole_p(f))) {
        xa_mtp_hole(f, mlex, env)
    } else if xa_proper_list_p(f).is_none() {
        xa_mtp_opaque(f, mlex, env)
    } else if symbolp(head(f)).is_none() {
        xa_mtp_list(f, sc, mlex, env, tpset)
    } else {
        let hn = string_downcase(head(f).to_string());
        if ((hn == "quote") ||
            (hn == "__xa_vec_lit") ||
            (hn == "quasiquote") ||
            (hn == "unquote") ||
            (hn == "unquote-splicing") ||
            (hn == "struct") ||
            (hn == "defstruct") ||
            (hn == "data") ||
            (hn == "type") ||
            (hn == "module") ||
            (hn == "import") ||
            (hn == "export")) {
            xa_mtp_opaque(f, mlex, env)
        } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
            xa_mtp_let(f, sc, mlex, env, tpset)
        } else if (hn == "lambda") {
            xa_mtp_lambda(f, sc, mlex, env, tpset)
        } else if ((hn == "bind") || (hn == "mv-let")) {
            xa_mtp_bind_form(f, sc, mlex, env, tpset)
        } else if ((hn == "def") ||
            (hn == "defun") ||
            (hn == "def-") ||
            (hn == "defun-local") ||
            (hn == "defmacro")) {
            xa_mtp_def(f, sc, mlex, env, tpset)
        } else if (hn == "cond") {
            cons(head(f), xa_mtp_cond_cls(tail(f), sc, mlex, env, tpset, None))
        } else if (hn == "case") {
            if pairp(tail(f)) {
                cons(
                    head(f),
                    cons(
                        xa_mtp_sub(nth(1, f), sc, mlex, env, tpset),
                        xa_mtp_case_cls(tail(tail(f)), sc, mlex, env, tpset, None)
                    )
                )
            } else {
                f
            }
        } else if (hn == "match") {
            if pairp(tail(f)) {
                cons(
                    head(f),
                    cons(
                        xa_mtp_sub(nth(1, f), sc, mlex, env, tpset),
                        xa_mtp_match_cls(tail(tail(f)), None, sc, mlex, env, tpset, None)
                    )
                )
            } else {
                f
            }
        } else if (hn == "recv-match") {
            cons(head(f), xa_mtp_match_cls(tail(f), true, sc, mlex, env, tpset, None))
        } else if ((hn == "if") ||
            (hn == "and") ||
            (hn == "or") ||
            (hn == "progn") ||
            (hn == "__xa_while") ||
            (hn == "catch-return") ||
            (hn == "return-val") ||
            (hn == "values") ||
            (hn == "with-arena") ||
            (hn == "future") ||
            (hn == "->>")) {
            cons(head(f), xa_mtp_list(tail(f), sc, mlex, env, tpset))
        } else {
            cons(xa_mtp_call_head(head(f), sc, env), xa_mtp_list(tail(f), sc, mlex, env, tpset))
        }
    }
}

/// Entry point for scope-aware macro-template expression walking with an initially empty type-parameter set.
pub fn xa_mtp_expr(f: Val, sc: Val, mlex: Val, env: Val) -> Val {
    xa_mtp_expr_tp(f, sc, mlex, env, None)
}

/// names a template defines itself (def/defun/defmacro heads at any depth): they belong to the use site
pub fn xa_mtp_def_names(stk: Val, sc: Val) -> Val {
    if stk.is_none() {
        sc
    } else if pairp(head(stk)).is_none() {
        xa_mtp_def_names(tail(stk), sc)
    } else {
        let x = head(stk);
        let hd = head(x);
        let hn = (if symbolp(hd) { string_downcase(hd.to_string()) } else { "" });
        let sc2 = if (((hn == "def") ||
                    (hn == "defun") ||
                    (hn == "def-") ||
                    (hn == "defun-local") ||
                    (hn == "defmacro")) &&
                pairp(tail(x)) &&
                (!(xa_def_hdr_name(nth(1, x))).is_none())) {
            xa_avl_put(string_downcase((xa_def_hdr_name(nth(1, x))).to_string()), true, sc)
        } else {
            sc
        };
        xa_mtp_def_names(cons(head(x), cons(tail(x), tail(stk))), sc2)
    }
}

/// Entry point for template hygiene rewriting; pre-seeds scope with names defined by the template so they
/// stay use-site local.
pub fn xa_mod_tpl_root(form: Val, mlex: Val, env: Val) -> Val {
    xa_mtp_expr(form, xa_mtp_def_names(vec![form], None), mlex, env)
}

/// Element-by-element quasiquote rewriter for `__xa_vec_lit` bodies so literal `unquote`/`quasiquote` symbols
/// inside vectors never hijack the tail spine.
pub fn xa_mod_rw_qq_vec(xs: Val, depth: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if pairp(xs).is_none() {
        xa_mod_rw_qq_cont(xs, lex, env, kstk)
    } else {
        xa_mod_rw_qq_eval(head(xs), depth, lex, env, cons(vec![3, tail(xs), depth], kstk))
    }
}

/// Explicit-stack quasiquote rewriter for non-template data: leaves template structure untouched and
/// qualifies depth-0 unquotes.
pub fn xa_mod_rw_qq_eval(form: Val, depth: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if pairp(form).is_none() {
        xa_mod_rw_qq_cont(form, lex, env, kstk)
    } else {
        let hd = head(form);
        let tl = tail(form);
        if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
            xa_mod_rw_qq_vec(tl, depth, lex, env, cons(vec![1, hd], kstk))
        } else if (symbolp(hd) &&
            ((string_downcase(hd.to_string()) == "unquote") ||
                (string_downcase(hd.to_string()) == "unquote-splicing")) &&
            pairp(tl) &&
            tail(tl).is_none()) {
            if (depth == 0) {
                xa_mod_rw_qq_cont(vec![hd, xa_mod_rw_expr(head(tl), lex, env)], lex, env, kstk)
            } else {
                xa_mod_rw_qq_eval(head(tl), (depth - 1), lex, env, cons(vec![2, hd], kstk))
            }
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            xa_mod_rw_qq_eval(head(tl), (depth + 1), lex, env, cons(vec![2, hd], kstk))
        } else {
            xa_mod_rw_qq_eval(hd, depth, lex, env, cons(vec![0, tl, depth], kstk))
        }
    }
}

/// Continuation step of `xa-mod-rw-qq-eval` rebuilding rewritten quasiquote cons trees and nested unquote wrappers.
pub fn xa_mod_rw_qq_cont(val: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            xa_mod_rw_qq_eval(nth(1, fr), nth(2, fr), lex, env, cons(vec![1, val], rem))
        } else if (kind == 1) {
            xa_mod_rw_qq_cont(cons(nth(1, fr), val), lex, env, rem)
        } else if (kind == 3) {
            xa_mod_rw_qq_vec(nth(1, fr), nth(2, fr), lex, env, cons(vec![1, val], rem))
        } else {
            xa_mod_rw_qq_cont(vec![nth(1, fr), val], lex, env, rem)
        }
    }
}

/// macro-time code (a defmacro body, a macro-time helper copy) calls a flowing module helper through its
/// macro-time copy `<mod>/__xa_mh_<name>`; the helper's own run-time definition is never altered
pub fn xa_mod_rw_csym(s: Val, lex: Val, env: Val, callp: Val) -> Val {
    let r = xa_mod_rw_sym(s, lex, None, env);
    if (al_truthy(&(callp)) &&
        (!(nth(7, env)).is_none()) &&
        (!(nth(0, env)).is_none()) &&
        symbolp(s) &&
        (!s.is_none()) &&
        (!(nth(10, env)).is_none())) {
        let nm = string_downcase(s.to_string());
        if ((xa_sb_has_p(nm, lex)).is_none() &&
            (!(xa_sb_has_p(nm, nth(10, env))).is_none()) &&
            (string_downcase(r.to_string()) == concat(nth(0, env), concat("/", nm)))) {
            string_to_symbol(concat(nth(0, env), concat("/__xa_mh_", nm)))
        } else {
            r
        }
    } else {
        r
    }
}

/// Main explicit-stack module-expression rewriter resolving imports, aliases, local defs, and hygienic
/// macro-time templates.
pub fn xa_mod_rw_expr_eval(expr: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if pairp(expr).is_none() {
        if symbolp(expr) {
            xa_mod_rw_expr_cont(xa_mod_rw_csym(expr, lex, env, true), lex, env, kstk)
        } else {
            xa_mod_rw_expr_cont(expr, lex, env, kstk)
        }
    } else if xa_mod_proper_list_p(tail(expr)).is_none() {
        xa_mod_rw_expr_cont(expr, lex, env, kstk)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_mod_rw_expr_list(expr, lex, env, kstk)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_mod_rw_expr_cont(if ((hn == "quote") &&
                        (!(nth(7, env)).is_none()) &&
                        pairp(args) &&
                        al_truthy(&(xa_mfl_memq(expr, nth(8, env))))) {
                    vec![hd, xa_mtp_sym(head(args), None, env)]
                } else {
                    expr
                }, lex, env, kstk)
            } else if (hn == "quasiquote") {
                if (pairp(args) && tail(args).is_none()) {
                    xa_mod_rw_expr_cont(vec![
                        hd,
                        if ((!(nth(7, env)).is_none()) && al_truthy(&(xa_mfl_memq(expr, nth(8, env))))) {
                            xa_mod_tpl_root(head(args), lex, env)
                        } else {
                            xa_mod_rw_qq_eval(head(args), 0, lex, env, None)
                        }
                    ], lex, env, kstk)
                } else {
                    panic!("{}", "Malformed quasiquote: expects 1 argument");
                }
            } else if (hn == "module") {
                panic!("{}", "Module error: module must be at top level");
            } else if (hn == "import") {
                panic!("{}", "Module error: (import ...) is only allowed at top level or inside (module ...)");
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
                pairp(args) &&
                al_truthy(&(xa_mod_bnds_pair_list_p(head(args))))) {
                let bnds = head(args);
                let body = tail(args);
                if bnds.is_none() {
                    xa_mod_rw_expr_list(body, lex, env, cons(vec![1, vec![hd, None]], kstk))
                } else {
                    let b0 = head(bnds);
                    let nlhs = xa_mod_rw_bnd_pair(b0, lex, None, env);
                    xa_mod_rw_expr_eval(nth(1, b0), lex, env, cons(vec![2, hd, None, tail(bnds), body, nlhs, lex, (hn == "let*"), lex], kstk))
                }
            } else if (((hn == "mv-let") || (hn == "bind")) &&
                pairp(args) &&
                pairp(tail(args)) &&
                al_truthy(&(xa_mod_proper_list_p(head(args))))) {
                let pr = xa_mod_rw_params(head(args), lex, env);
                xa_mod_rw_expr_eval(nth(1, args), lex, env, cons(vec![3, hd, nth(0, pr), tail(tail(args)), nth(1, pr)], kstk))
            } else if ((hn == "lambda") && pairp(args) && al_truthy(&(xa_mod_proper_list_p(head(args))))) {
                let lh = xa_parse_lambda_hdr(args);
                let pr = xa_mod_rw_params(nth(0, lh), lex, env);
                let pfx = if al_truthy(&(nth(2, lh))) {
                    vec![hd, nth(0, pr), sym("->"), xa_mod_rw_type(nth(3, lh), xa_nth_safe(11, env), env)]
                } else {
                    vec![hd, nth(0, pr)]
                };
                xa_mod_rw_expr_list(nth(4, lh), nth(1, pr), env, cons(vec![1, pfx], kstk))
            } else if ((hn == "case") && pairp(args) && al_truthy(&(xa_mod_all_proper_pairs_p(tail(args))))) {
                xa_mod_rw_expr_eval(head(args), lex, env, cons(vec![4, hd, tail(args), lex], kstk))
            } else if ((hn == "cond") && al_truthy(&(xa_mod_all_proper_pairs_p(args)))) {
                xa_mod_rw_expr_cond(args, lex, env, kstk)
            } else if ((hn == "match") && pairp(args) && al_truthy(&(xa_mod_all_proper_pairs_p(tail(args))))) {
                xa_mod_rw_expr_eval(head(args), lex, env, cons(vec![6, hd, tail(args), lex], kstk))
            } else if ((hn == "recv-match") && al_truthy(&(xa_mod_all_proper_pairs_p(args)))) {
                xa_mod_rw_expr_matchcls(args, true, lex, env, cons(vec![1, vec![hd]], kstk))
            } else if ((hn == "if") ||
                (hn == "and") ||
                (hn == "or") ||
                (hn == "progn") ||
                (hn == "__xa_while") ||
                (hn == "catch-return") ||
                (hn == "return-val") ||
                (hn == "values") ||
                (hn == "with-arena") ||
                (hn == "let") ||
                (hn == "let*") ||
                (hn == "par-let") ||
                (hn == "mv-let") ||
                (hn == "bind") ||
                (hn == "lambda") ||
                (hn == "case") ||
                (hn == "cond") ||
                (hn == "match") ||
                (hn == "recv-match") ||
                (hn == "future") ||
                (hn == "->>")) {
                xa_mod_rw_expr_list(args, lex, env, cons(vec![1, vec![hd]], kstk))
            } else if (hn == "__xa_setq") {
                let v = xa_mod_rw_sym(head(args), lex, None, env);
                xa_mod_rw_expr_list(tail(args), lex, env, cons(vec![1, vec![hd, v]], kstk))
            } else {
                let nhd = xa_mod_rw_csym(hd, lex, env, xa_mfl_memq(expr, nth(8, env)));
                xa_mod_rw_expr_list(args, lex, env, cons(vec![1, vec![nhd]], kstk))
            }
        }
    }
}

/// Explicit-stack helper rewriting every test and body expression of a `cond` form during module qualification.
pub fn xa_mod_rw_expr_cond(cls: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xa_mod_rw_expr_cont(vec![sym("cond")], lex, env, kstk)
    } else {
        xa_mod_rw_expr_list(head(cls), lex, env, cons(vec![5, None, tail(cls), lex], cons(vec![1, vec![sym("cond")]], kstk)))
    }
}

/// Explicit-stack helper rewriting `case` clause bodies during module qualification while keeping key datums literal.
pub fn xa_mod_rw_expr_casecls(cls: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xa_mod_rw_expr_cont(None, lex, env, kstk)
    } else {
        let cl0 = head(cls);
        xa_mod_rw_expr_list(tail(cl0), lex, env, cons(vec![7, None, tail(cls), head(cl0), lex], kstk))
    }
}

/// Explicit-stack helper qualifying `match`/`recv-match` patterns, `:after` timeouts, and arm bodies with pattern scope.
pub fn xa_mod_rw_expr_matchcls(cls: Val, isrecv: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xa_mod_rw_expr_cont(None, lex, env, kstk)
    } else {
        let cl0 = head(cls);
        if (al_truthy(&(isrecv)) &&
            pairp(head(cl0)) &&
            symbolp(head(head(cl0))) &&
            (string_downcase(head(head(cl0)).to_string()) == ":after")) {
            let a0 = head(cl0);
            xa_mod_rw_expr_eval(nth(1, a0), lex, env, cons(vec![9, None, tail(cls), tail(cl0), isrecv, lex], kstk))
        } else {
            let pr = xa_mod_pat_eval(head(cl0), None, env, lex, None);
            let npat = head(pr);
            let clex = tail(pr);
            xa_mod_rw_expr_list(tail(cl0), clex, env, cons(vec![8, None, tail(cls), npat, isrecv, lex], kstk))
        }
    }
}

/// Continuation machine for `xa-mod-rw-expr-eval` reconstructing qualified `let*`, `mv-let`, `case`, `cond`,
/// and `match` forms.
pub fn xa_mod_rw_expr_cont(val: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mod_rw_expr_cont(reverse(ndone), lex, env, rem)
            } else {
                xa_mod_rw_expr_eval(head(todo), nth(3, fr), env, cons(vec![0, ndone, tail(todo), nth(3, fr)], rem))
            }
        } else if (kind == 1) {
            xa_mod_rw_expr_cont(xa_append_fast(nth(1, fr), val), lex, env, rem)
        } else if (kind == 2) {
            let hd = nth(1, fr);
            let ndone = cons(vec![nth(5, fr), val], nth(2, fr));
            let btodo = nth(3, fr);
            let body = nth(4, fr);
            let curlex = nth(6, fr);
            let isstar = nth(7, fr);
            let baselex = nth(8, fr);
            let vn = string_downcase((xa_mac_bnd_var(vec![nth(5, fr), None])).to_string());
            let nextlex = (if al_truthy(&(isstar)) { xa_avl_put(vn, true, curlex) } else { curlex });
            if btodo.is_none() {
                let rbnds = reverse(ndone);
                let f_lex = (if al_truthy(&(isstar)) { nextlex } else { xa_mod_lex_add_bnds(rbnds, baselex) });
                xa_mod_rw_expr_list(body, f_lex, env, cons(vec![1, vec![hd, rbnds]], rem))
            } else {
                let bn = head(btodo);
                let nlhs = xa_mod_rw_bnd_pair(bn, nextlex, None, env);
                xa_mod_rw_expr_eval(nth(1, bn), nextlex, env, cons(vec![2, hd, ndone, tail(btodo), body, nlhs, nextlex, isstar, baselex], rem))
            }
        } else if (kind == 3) {
            xa_mod_rw_expr_list(nth(3, fr), nth(4, fr), env, cons(vec![1, vec![nth(1, fr), nth(2, fr), val]], rem))
        } else if (kind == 4) {
            xa_mod_rw_expr_casecls(nth(2, fr), nth(3, fr), env, cons(vec![1, vec![nth(1, fr), val]], rem))
        } else if (kind == 5) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mod_rw_expr_cont(reverse(ndone), lex, env, rem)
            } else {
                xa_mod_rw_expr_list(head(todo), nth(3, fr), env, cons(vec![5, ndone, tail(todo), nth(3, fr)], rem))
            }
        } else if (kind == 6) {
            xa_mod_rw_expr_matchcls(nth(2, fr), None, nth(3, fr), env, cons(vec![1, vec![nth(1, fr), val]], rem))
        } else if (kind == 7) {
            let ncl = cons(nth(3, fr), val);
            let ndone = cons(ncl, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mod_rw_expr_cont(reverse(ndone), lex, env, rem)
            } else {
                let nxt = head(todo);
                xa_mod_rw_expr_list(tail(nxt), nth(4, fr), env, cons(vec![7, ndone, tail(todo), head(nxt), nth(4, fr)], rem))
            }
        } else if (kind == 8) {
            let ncl = cons(nth(3, fr), val);
            let ndone = cons(ncl, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mod_rw_expr_cont(reverse(ndone), lex, env, rem)
            } else {
                let nxt = head(todo);
                if (al_truthy(&(nth(4, fr))) &&
                    pairp(head(nxt)) &&
                    symbolp(head(head(nxt))) &&
                    (string_downcase(head(head(nxt)).to_string()) == ":after")) {
                    xa_mod_rw_expr_eval(nth(1, head(nxt)), nth(5, fr), env, cons(vec![9, ndone, tail(todo), tail(nxt), true, nth(5, fr)], rem))
                } else {
                    let pr = xa_mod_pat_eval(head(nxt), None, env, nth(5, fr), None);
                    xa_mod_rw_expr_list(tail(nxt), tail(pr), env, cons(vec![8, ndone, tail(todo), head(pr), nth(4, fr), nth(5, fr)], rem))
                }
            }
        } else {
            let abody = xa_mod_rw_exprs(nth(3, fr), nth(5, fr), env);
            let ncl = cons(vec![sym(":after"), val], abody);
            let ndone = cons(ncl, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mod_rw_expr_cont(reverse(ndone), lex, env, rem)
            } else {
                let nxt = head(todo);
                let pr = xa_mod_pat_eval(head(nxt), None, env, nth(5, fr), None);
                xa_mod_rw_expr_list(tail(nxt), tail(pr), env, cons(vec![8, ndone, tail(todo), head(pr), true, nth(5, fr)], rem))
            }
        }
    }
}

/// Entry point qualifying all module-scoped references in an expression under a given lexical scope.
pub fn xa_mod_rw_expr(expr: Val, lex: Val, env: Val) -> Val {
    xa_mod_rw_expr_eval(expr, lex, env, None)
}

/// Qualifies a list of expressions under a shared lexical scope during module expansion.
pub fn xa_mod_rw_exprs(xs: Val, lex: Val, env: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        xa_mod_rw_exprs_loop(xs, lex, env, None)
    }
}

/// Tail-recursive driver applying `xa-mod-rw-expr` across a list of expressions.
pub fn xa_mod_rw_exprs_loop(xs: Val, lex: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_mod_rw_exprs_loop(tail(xs), lex, env, cons(xa_mod_rw_expr(head(xs), lex, env), acc))
    }
}

/// Adds all parameter names of a `defun`/`lambda` to the lexical scope AVL set before rewriting predicates and bodies
/// (stopping at a bare-symbol or dotted parameter tail, which the post-expansion shape check rejects).
pub fn xa_mod_param_lex_loop(ps: Val, lex: Val) -> Val {
    if (!pairp(ps)) {
        lex
    } else {
        let p = head(ps);
        let nm = string_downcase((if pairp(p) { head(p).to_string() } else { p.to_string() }));
        xa_mod_param_lex_loop(tail(ps), xa_avl_put(nm, true, lex))
    }
}

/// Qualifies parameter type annotations and optional refinement predicates while building the rewritten parameter list;
/// a bare-symbol or dotted parameter tail is kept verbatim so the post-expansion shape check still reports it.
pub fn xa_mod_rw_params_loop(ps: Val, lex: Val, env: Val, acc: Val) -> Val {
    if ps.is_none() {
        vec![reverse(acc), lex]
    } else if (!pairp(ps)) {
        vec![xa_rev_prepend(acc, ps), lex]
    } else {
        xa_mod_rw_params_loop(tail(ps), lex, env, cons(xa_mod_rw_param_spec(head(ps), lex, env), acc))
    }
}

/// Qualifies one `(x T [pred])` parameter's type and refinement predicate, keeping any other shape verbatim (`(x)`,
/// `(x . T)`, extra elements, a dotted tail) so the post-expansion checks reject it exactly as in a module-free program.
pub fn xa_mod_rw_param_spec(p: Val, lex: Val, env: Val) -> Val {
    if (pairp(p) && pairp(tail(p))) {
        let nt = xa_mod_rw_type(nth(1, p), xa_nth_safe(11, env), env);
        let tl = tail(tail(p));
        if pairp(tl) {
            cons(head(p), cons(nt, cons(xa_mod_rw_expr(head(tl), lex, env), tail(tl))))
        } else {
            cons(head(p), cons(nt, tl))
        }
    } else {
        p
    }
}

/// Qualifies a parameter list and returns `(rewritten-params extended-lex-scope)` with parameters in scope
/// for predicates.
pub fn xa_mod_rw_params(ps: Val, lex: Val, env: Val) -> Val {
    let nlex = xa_mod_param_lex_loop(ps, lex);
    xa_mod_rw_params_loop(ps, nlex, env, None)
}

/// Qualifies leading `requires`/`ensures`/`decreases` clauses (adding `result` to scope for `ensures`) and
/// the function body.
pub fn xa_mod_rw_contracts_body(xs: Val, lex: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let f = head(xs);
        if ((!tail(xs).is_none()) && pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "ensures") {
                let elex = xa_avl_put("result", true, lex);
                xa_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), xa_mod_rw_exprs(tail(f), elex, env)), acc))
            } else if ((hn == "requires") || (hn == "decreases")) {
                xa_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), xa_mod_rw_exprs(tail(f), lex, env)), acc))
            } else {
                xa_mod_rw_exprs_rev(xs, lex, env, acc)
            }
        } else {
            xa_mod_rw_exprs_rev(xs, lex, env, acc)
        }
    }
}

/// Tail-recursively qualifies remaining body forms onto an existing reversed accumulator.
pub fn xa_mod_rw_exprs_rev(xs: Val, lex: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_mod_rw_exprs_rev(tail(xs), lex, env, cons(xa_mod_rw_expr(head(xs), lex, env), acc))
    }
}

/// Merges local module type arities with unqualified imported exported types into one lookup map.
pub fn xa_mod_all_types_env(env: Val) -> Val {
    let typmap = nth(2, env);
    let unqual = nth(4, env);
    let modmap = nth(6, env);
    xa_mod_collect_typs_unqual(xa_avl_keys_stk(vec![unqual], None), unqual, modmap, typmap)
}

/// Populates an AVL map with generic arities of all unqualified imported exported types.
pub fn xa_mod_collect_typs_unqual(ks: Val, unqual: Val, modmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let tmod = head(tail(xa_avl_get(k, unqual)));
        let ar = xa_mod_exported_type_arity(tmod, k, modmap);
        if (!ar.is_none()) {
            xa_mod_collect_typs_unqual(tail(ks), unqual, modmap, xa_avl_put(k, ar, acc))
        } else {
            xa_mod_collect_typs_unqual(tail(ks), unqual, modmap, acc)
        }
    }
}

/// Resolves the declared generic type-parameter arity of a bare or alias-qualified type symbol in the
/// current module env.
pub fn xa_mod_type_arity(t0: Val, env: Val) -> Val {
    if symbolp(t0).is_none() {
        None
    } else {
        let nm = string_downcase(t0.to_string());
        let sl = xa_mod_last_slash(nm, 0, -1);
        if (sl < 0) {
            let typmap = xa_mod_all_types_env(env);
            let thit = xa_avl_get(nm, typmap);
            if (!thit.is_none()) {
                tail(thit)
            } else {
                let tophit = xa_avl_get(nm, xa_nth_safe(12, env));
                if tophit.is_none() {
                    None
                } else {
                    tail(tophit)
                }
            }
        } else {
            let pfx = (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&nm[(sl + 1)..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let ahit = xa_avl_get(pfx, nth(5, env));
            if ahit.is_none() {
                None
            } else {
                let rec = tail(ahit);
                let tm = nth(0, rec);
                if ((xa_sb_has_p(mem, nth(2, rec))).is_none() || (xa_sb_has_p(mem, nth(1, rec))).is_none()) {
                    None
                } else {
                    xa_mod_exported_type_arity(tm, mem, nth(6, env))
                }
            }
        }
    }
}

/// Qualifies a `->` return annotation, distinguishing generic type args from `(Type (pred result ...))` refinements.
pub fn xa_mod_rw_ret_sig(rawret: Val, lex: Val, env: Val) -> Val {
    let typmap = xa_mod_all_types_env(env);
    let fntps = xa_nth_safe(11, env);
    if (pairp(rawret) &&
        al_truthy(&(xa_proper_list_p(rawret))) &&
        pairp(tail(rawret)) &&
        tail(tail(rawret)).is_none()) {
        let t0 = head(rawret);
        let p0 = nth(1, rawret);
        let res_is_tp = ((!fntps.is_none()) && (!(xa_sb_has_p("result", fntps)).is_none()));
        let ment_res = (if res_is_tp.is_none() { xa_ret_mentions_result_p(p0) } else { None });
        if pairp(p0).is_none() {
            xa_mod_rw_type(rawret, fntps, env)
        } else if symbolp(t0) {
            let ts = string_downcase(t0.to_string());
            if ((ts == "values") || (ts == "fn") || (ts == "struct") || (ts == "?") || (ts == "tuple")) {
                xa_mod_rw_type(rawret, fntps, env)
            } else {
                let ar = xa_mod_type_arity(t0, env);
                if (((!ar.is_none()) && (ar == 1) && ment_res.is_none()) ||
                    (((ts == "list") ||
                            (ts == "vec") ||
                            (ts == "pvec") ||
                            (ts == "!vec") ||
                            (ts == "future") ||
                            (ts == "pid")) &&
                        ment_res.is_none() &&
                        (xa_ret_pred_head_ctx_p(p0, vec![sym("env"), env])).is_none())) {
                    xa_mod_rw_type(rawret, fntps, env)
                } else {
                    vec![xa_mod_rw_type(t0, fntps, env), xa_mod_rw_expr(p0, xa_avl_put("result", true, lex), env)]
                }
            }
        } else {
            vec![xa_mod_rw_type(t0, fntps, env), xa_mod_rw_expr(p0, xa_avl_put("result", true, lex), env)]
        }
    } else {
        xa_mod_rw_type(rawret, fntps, env)
    }
}

/// Qualifies field type annotations on a `struct`/`defstruct` or ADT variant while preserving generic type parameters.
/// Extra spec elements and an improper tail are kept verbatim, so the field validator still rejects them after expansion.
pub fn xa_mod_rw_struct_fields(fields: Val, tpset: Val, env: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else if (!pairp(fields)) {
        xa_rev_prepend(acc, fields)
    } else {
        let sp = head(fields);
        if (pairp(sp) && pairp(tail(sp))) {
            xa_mod_rw_struct_fields(tail(fields), tpset, env, cons(cons(head(sp), cons(xa_mod_rw_type(nth(1, sp), tpset, env), tail(tail(sp)))), acc))
        } else {
            xa_mod_rw_struct_fields(tail(fields), tpset, env, cons(sp, acc))
        }
    }
}

/// Qualifies ADT variant constructor names with the current module prefix and qualifies each variant's field types,
/// keeping malformed variants and an improper variant tail verbatim for the post-expansion `data` validator.
pub fn xa_mod_rw_data_vars(vars: Val, curmod: Val, tpset: Val, env: Val, acc: Val) -> Val {
    if vars.is_none() {
        reverse(acc)
    } else if (!pairp(vars)) {
        xa_rev_prepend(acc, vars)
    } else {
        let v = head(vars);
        if symbolp(v) {
            let vn = string_downcase(v.to_string());
            let nv = (if curmod.is_none() { v } else { string_to_symbol(concat(curmod, concat("/", vn))) });
            xa_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(nv, acc))
        } else if pairp(v) {
            let vn = string_downcase(head(v).to_string());
            let nv = (if curmod.is_none() { head(v) } else { string_to_symbol(concat(curmod, concat("/", vn))) });
            let rfs = xa_mod_rw_struct_fields(tail(v), tpset, env, None);
            xa_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(cons(nv, rfs), acc))
        } else {
            xa_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(v, acc))
        }
    }
}

/// Qualifies a top-level `struct`/`data` header symbol (or generic `(Name T...)` head) with the current module prefix.
pub fn xa_mod_rw_top_hdr(hdr: Val, curmod: Val) -> Val {
    if curmod.is_none() {
        hdr
    } else if symbolp(hdr) {
        string_to_symbol(concat(curmod, concat("/", string_downcase(hdr.to_string()))))
    } else {
        cons(
            string_to_symbol(concat(curmod, concat("/", string_downcase(head(hdr).to_string())))),
            tail(hdr)
        )
    }
}

/// Attaches a function-scoped type-parameter set to slot 11 of a module rewrite environment so `tparams` stay unprefixed.
pub fn xa_mod_env_with_tpset(env: Val, tpset: Val) -> Val {
    vec![
        xa_nth_safe(0, env),
        xa_nth_safe(1, env),
        xa_nth_safe(2, env),
        xa_nth_safe(3, env),
        xa_nth_safe(4, env),
        xa_nth_safe(5, env),
        xa_nth_safe(6, env),
        xa_nth_safe(7, env),
        xa_nth_safe(8, env),
        xa_nth_safe(9, env),
        xa_nth_safe(10, env),
        tpset,
        xa_nth_safe(12, env),
        xa_nth_safe(13, env)
    ]
}

/// Resolves the trait names of one `(a Ord ...)` constrained type parameter of a `def` header in the module's
/// scope, so a generic constrained by a module trait names the one canonical trait `m/Ord`.
pub fn xa_mod_rw_hdr_tnames(ts: Val, env: Val, acc: Val) -> Val {
    if ts.is_none() {
        reverse(acc)
    } else if (!pairp(ts)) {
        xa_rev_prepend(acc, ts)
    } else {
        xa_mod_rw_hdr_tnames(tail(ts), env, cons((if symbolp(head(ts)) { xa_mod_rw_sym(head(ts), None, None, env) } else { head(ts) }), acc))
    }
}

/// Resolves the trait constraints of one header type parameter, leaving a plain or malformed one untouched.
pub fn xa_mod_rw_hdr_tcon(p: Val, env: Val) -> Val {
    if (pairp(p) && al_truthy(&(xa_proper_list_p(p))) && symbolp(head(p)) && pairp(tail(p))) {
        cons(head(p), xa_mod_rw_hdr_tnames(tail(p), env, None))
    } else {
        p
    }
}

/// Resolves every trait constraint of a `(f (a Ord) !e)` generic header; a plain `f` header has none.
pub fn xa_mod_rw_hdr_tcons(ps: Val, env: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if (!pairp(ps)) {
        xa_rev_prepend(acc, ps)
    } else {
        xa_mod_rw_hdr_tcons(tail(ps), env, cons(xa_mod_rw_hdr_tcon(head(ps), env), acc))
    }
}

/// Resolves the trait constraints of a definition header before it is qualified.
pub fn xa_mod_rw_def_hdr_cons(hdr: Val, env: Val) -> Val {
    if (pairp(hdr) && al_truthy(&(xa_proper_list_p(hdr))) && symbolp(head(hdr))) {
        cons(head(hdr), xa_mod_rw_hdr_tcons(tail(hdr), env, None))
    } else {
        hdr
    }
}

/// Rewrites a `def`/`defun` form: qualifies its name, marks non-exported module defs `defun-local`, and
/// qualifies signature/body.
pub fn xa_mod_rw_def_form(f: Val, env: Val) -> Val {
    let curmod = nth(0, env);
    let hn = string_downcase(head(f).to_string());
    let hdr = nth(1, f);
    let isgen = pairp(hdr);
    let hinfo = (if al_truthy(&(isgen)) { xa_parse_fn_hdr(hdr, "Function error") } else { None });
    let lowfn = (if al_truthy(&(isgen)) { nth(0, hinfo) } else { string_downcase(hdr.to_string()) });
    let nhdr = xa_mod_rw_top_hdr(xa_mod_rw_def_hdr_cons(hdr, env), curmod);
    let env1 = if al_truthy(&(isgen)) {
        xa_mod_env_with_tpset(env, xa_str_list_to_avl(nth(2, hinfo), None))
    } else {
        env
    };
    let expmap = (if curmod.is_none() { None } else { nth(0, tail(xa_avl_get(curmod, nth(6, env)))) });
    let isloc = (
        (hn == "def-") ||
        ((hn == "defun-local") || ((!curmod.is_none()) && (xa_sb_has_p(lowfn, expmap)).is_none()))
    );
    let outhd = (if al_truthy(&(isloc)) { sym("defun-local") } else { sym("defun") });
    let pr = xa_mod_rw_params(nth(2, f), None, env1);
    let nparams = nth(0, pr);
    let lex0 = nth(1, pr);
    let sig = xa_split_defun_sig(tail(tail(tail(f))));
    let hasret = nth(0, sig);
    let nret = (if al_truthy(&(hasret)) { xa_mod_rw_ret_sig(nth(1, sig), lex0, env1) } else { None });
    let hascap = nth(2, sig);
    let rawcap = nth(3, sig);
    let nbody = xa_mod_rw_contracts_body(nth(4, sig), lex0, env1, None);
    let withcap = (if al_truthy(&(hascap)) { cons(rawcap, nbody) } else { nbody });
    let nrest = (if al_truthy(&(hasret)) { cons(sym("->"), cons(nret, withcap)) } else { withcap });
    cons(outhd, cons(nhdr, cons(nparams, nrest)))
}

/// Copies module type-arity entries into a temporary `__typ_decl:` AVL table for `xa-mac-struct-fields-in-with`.
pub fn xa_mod_put_tdecls(ks: Val, typmap: Val, stbl: Val) -> Val {
    if ks.is_none() {
        stbl
    } else {
        let k = head(ks);
        let thit = xa_avl_get(k, typmap);
        let ar = (if thit.is_none() { 0 } else { tail(thit) });
        xa_mod_put_tdecls(tail(ks), typmap, xa_avl_put(concat("__typ_decl:", k), vec![true, ar, None], stbl))
    }
}

/// Collects `defmacro` parameter names (including dotted rest args, ignoring `&rest`) into the macro's lexical scope.
pub fn xa_mod_mac_param_lex(ps: Val, lex: Val) -> Val {
    if ps.is_none() {
        lex
    } else if symbolp(ps) {
        xa_avl_put(string_downcase(ps.to_string()), true, lex)
    } else if pairp(ps) {
        let p = head(ps);
        if (symbolp(p) && (string_downcase(p.to_string()) == "&rest").is_none()) {
            xa_mod_mac_param_lex(tail(ps), xa_avl_put(string_downcase(p.to_string()), true, lex))
        } else {
            xa_mod_mac_param_lex(tail(ps), lex)
        }
    } else {
        lex
    }
}

/// the same environment in macro-time mode: templates are qualified and flowing helpers are called through their copies
pub fn xa_mod_env_mt(env: Val) -> Val {
    vec![
        nth(0, env),
        nth(1, env),
        nth(2, env),
        nth(3, env),
        nth(4, env),
        nth(5, env),
        nth(6, env),
        true,
        nth(8, env),
        nth(9, env),
        nth(10, env),
        xa_nth_safe(11, env),
        xa_nth_safe(12, env),
        xa_nth_safe(13, env)
    ]
}

/// names of the module's function definitions that some flowing position names (they get a macro-time copy)
pub fn xa_mfl_copyset(forms: Val, fv: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        acc
    } else {
        let f = head(forms);
        let fn0 = (if (pairp(f) && pairp(tail(f))) { xa_def_hdr_name(nth(1, f)) } else { None });
        xa_mfl_copyset(tail(forms), fv, if (pairp(f) &&
                symbolp(head(f)) &&
                (!fn0.is_none()) &&
                pairp(tail(tail(f))) &&
                al_truthy(&({
                    let hn = string_downcase(head(f).to_string());
                    ((hn == "def") || ((hn == "defun") || ((hn == "def-") || (hn == "defun-local"))))
                })) &&
                (!(xa_sb_has_p(string_downcase(fn0.to_string()), fv)).is_none())) {
            xa_avl_put(string_downcase(fn0.to_string()), true, acc)
        } else {
            acc
        })
    }
}

/// the macro-time copy of a flowing helper definition: same source, qualified templates, copy-calling, fresh name
pub fn xa_mod_rw_def_copy(f: Val, env: Val) -> Val {
    let curmod = nth(0, env);
    let hdr = nth(1, f);
    let fn0 = xa_def_hdr_name(hdr);
    let lowfn = (if fn0.is_none() { "" } else { string_downcase(fn0.to_string()) });
    if ((!curmod.is_none()) && (!fn0.is_none()) && (!(xa_sb_has_p(lowfn, nth(10, env))).is_none())) {
        let mhsym = string_to_symbol(concat("__xa_mh_", lowfn));
        let mhhdr = (if pairp(hdr) { cons(mhsym, tail(hdr)) } else { mhsym });
        let cf = xa_mod_rw_def_form(cons(head(f), cons(mhhdr, tail(tail(f)))), xa_mod_env_mt(env));
        cons(sym("defun-local"), tail(cf))
    } else {
        None
    }
}

/// Qualifies a `defmacro` name and rewrites its body in macro-time hygiene mode (`xa-mod-env-mt`).
pub fn xa_mod_rw_defmacro_form(f: Val, env: Val) -> Val {
    if (xa_proper_list_p(f).is_none() || (xa_list_len(f) < 4) || (symbolp(nth(1, f))).is_none()) {
        panic!("{}", "Malformed defmacro: expected (defmacro name (params...) body...)");
    } else {
        let curmod = nth(0, env);
        let fnm = nth(1, f);
        let lowfn = string_downcase(fnm.to_string());
        let nfnm = (if curmod.is_none() { fnm } else { string_to_symbol(concat(curmod, concat("/", lowfn))) });
        let ps = nth(2, f);
        let lex0 = xa_mod_mac_param_lex(ps, None);
        let env2 = if (curmod.is_none() && (nth(4, env)).is_none() && (nth(5, env)).is_none()) {
            env
        } else {
            xa_mod_env_mt(env)
        };
        let nbody = xa_mod_rw_exprs_rev(tail(tail(tail(f))), lex0, env2, None);
        cons(sym("defmacro"), cons(nfnm, cons(ps, nbody)))
    }
}

/// Qualifies the name a `trait` declaration binds inside a module (`Ord` -> `m/Ord`). A declared name is a
/// binder, never a reference, so a `/` written by hand is rejected with the trait pass's own diagnostic: a
/// qualified binder would otherwise claim a name another module owns.
pub fn xa_mod_rw_trait_name(s: Val, curmod: Val) -> Val {
    let nm = string_downcase(s.to_string());
    if (string_find(nm, "/", 0) >= 0) {
        panic!("{}", concat("Trait error: invalid trait name ", nm));
    } else if curmod.is_none() {
        string_to_symbol(nm)
    } else {
        string_to_symbol(concat(curmod, concat("/", nm)))
    }
}

/// Qualifies a method name a `trait` or `impl` block declares inside a module (`cmp` -> `m/cmp`). An impl of
/// another module's trait defines its methods under the module writing it, which is what keeps each impl body
/// with the privacy of its own module; a `/` written by hand is rejected as in a trait declaration.
pub fn xa_mod_rw_method_name(s: Val, curmod: Val, tdisp: Val) -> Val {
    let nm = string_downcase(s.to_string());
    if (string_find(nm, "/", 0) >= 0) {
        panic!("{}", concat("Trait error: invalid method name ", concat(nm, concat(" in trait ", tdisp))));
    } else if curmod.is_none() {
        string_to_symbol(nm)
    } else {
        string_to_symbol(concat(curmod, concat("/", nm)))
    }
}

/// Collects the type-parameter names of a `(Name a)` trait header into a lexical set, so the trait's own type
/// parameter stays unqualified in every method signature.
pub fn xa_mod_tp_set(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        acc
    } else {
        xa_mod_tp_set(tail(ps), if symbolp(head(ps)) {
            xa_avl_put(string_downcase(head(ps).to_string()), true, acc)
        } else {
            acc
        })
    }
}

/// Qualifies the `requires` / `ensures` / `decreases` clauses that may follow a trait method's signature (no body
/// follows them, so unlike a function's contracts every remaining clause is one).
pub fn xa_mod_rw_trait_ctrs(cs: Val, lex: Val, env: Val, acc: Val) -> Val {
    if pairp(cs).is_none() {
        reverse(acc)
    } else {
        let c = head(cs);
        if (pairp(c) && symbolp(head(c)) && al_truthy(&(xa_proper_list_p(c)))) {
            let elex = if (string_downcase(head(c).to_string()) == "ensures") {
                xa_avl_put("result", true, lex)
            } else {
                lex
            };
            xa_mod_rw_trait_ctrs(tail(cs), lex, env, cons(cons(head(c), xa_mod_rw_exprs(tail(c), elex, env)), acc))
        } else {
            xa_mod_rw_trait_ctrs(tail(cs), lex, env, cons(c, acc))
        }
    }
}

/// Qualifies the `-> R [!eff] [contracts ...]` tail of one trait method signature, leaving a malformed tail for
/// the trait validator to report.
pub fn xa_mod_rw_trait_msig(rest: Val, lex: Val, env: Val) -> Val {
    if (
        pairp(rest) &&
        (symbolp(head(rest)) && ((head(rest).to_string() == "->") && pairp(tail(rest))))
    ).is_none() {
        rest
    } else {
        let nret = xa_mod_rw_type(nth(1, rest), xa_nth_safe(11, env), env);
        let tail_2 = tail(tail(rest));
        let has = (if pairp(tail_2) { xa_tr_cap_spec_p(head(tail_2)) } else { None });
        let ctrs = xa_mod_rw_trait_ctrs((if al_truthy(&(has)) { tail(tail_2) } else { tail_2 }), lex, env, None);
        let wcap = (if al_truthy(&(has)) { cons(head(tail_2), ctrs) } else { ctrs });
        cons(head(rest), cons(nret, wcap))
    }
}

/// Qualifies one `(m ((x a) ...) -> R ...)` trait method declaration: its name becomes a member of the enclosing
/// module and every type and contract expression is resolved in the module's scope. A Wave-T11 default method
/// `(def le ((x a) (y a)) -> bool ...)` is qualified like an impl method, so the module prefix lands on the
/// method name (`m/le`, a real exported member) and never on the `def` keyword that heads the entry.
pub fn xa_mod_rw_trait_method(m: Val, curmod: Val, tpset: Val, env: Val, tdisp: Val) -> Val {
    if (xa_tr_chk_trait_entry(m, tdisp)).is_none() {
        m
    } else if al_truthy(&(xa_mod_trait_def_entry_p(m))) {
        xa_mod_rw_impl_method(m, curmod, xa_mod_env_with_tpset(env, tpset), tdisp)
    } else if (if pairp(m) {
        if symbolp(head(m)) {
            if (!head(m).is_none()) {
                (if al_truthy(&(xa_proper_list_p(m))) { pairp(tail(m)) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }).is_none() {
        m
    } else {
        let nm = xa_mod_rw_method_name(head(m), curmod, tdisp);
        let env1 = xa_mod_env_with_tpset(env, tpset);
        let pr = xa_mod_rw_params(nth(1, m), None, env1);
        let nsig = xa_mod_rw_trait_msig(tail(tail(m)), nth(1, pr), env1);
        cons(nm, cons(nth(0, pr), nsig))
    }
}

/// Qualifies every method declaration of one trait, parsing an optional `:super <spec>` clause rather than
/// mistaking the keyword's spec for a method declaration. The spec's trait names resolve in the module's own
/// scope, so `:super (Eq a)` written inside `(module m ...)` becomes `:super (m/Eq a)` and `:super (m1/Eq a)`
/// keeps the one canonical identity of the imported trait; `((Eq a) (Show a))` resolves each entry. Neither the
/// `:super` keyword nor any entry of its spec is ever qualified as a trait method.
pub fn xa_mod_rw_trait_methods(ms: Val, curmod: Val, tpset: Val, env: Val, tdisp: Val, acc: Val) -> Val {
    if pairp(ms).is_none() {
        reverse(acc)
    } else if (al_truthy(&(xa_tr_super_kw_p(head(ms)))) && pairp(tail(ms))) {
        xa_mod_rw_trait_methods(tail(tail(ms)), curmod, tpset, env, tdisp, cons(xa_mod_rw_super_spec(nth(1, ms), env), cons(head(ms), acc)))
    } else {
        xa_mod_rw_trait_methods(tail(ms), curmod, tpset, env, tdisp, cons(xa_mod_rw_trait_method(head(ms), curmod, tpset, env, tdisp), acc))
    }
}

/// Resolves the trait names of a `:super` clause spec in the module's scope. A single `(Eq a)` entry and the
/// `((Eq a) (Show a))` list of several are told apart exactly as `xa-tr-split-super` tells them apart, by
/// whether the spec's first element is the trait name or a nested entry; a malformed spec is left for the
/// trait validator to report.
pub fn xa_mod_rw_super_spec(spec: Val, env: Val) -> Val {
    if (if pairp(spec) { xa_proper_list_p(spec) } else { None }).is_none() {
        spec
    } else if symbolp(head(spec)) {
        xa_mod_rw_super_entry(spec, env)
    } else {
        xa_mod_rw_super_list(spec, env, None)
    }
}

/// Resolves each entry of a multi-supertrait `:super` spec.
pub fn xa_mod_rw_super_list(es: Val, env: Val, acc: Val) -> Val {
    if es.is_none() {
        reverse(acc)
    } else if (!pairp(es)) {
        xa_rev_prepend(acc, es)
    } else {
        xa_mod_rw_super_list(tail(es), env, cons(xa_mod_rw_super_entry(head(es), env), acc))
    }
}

/// Resolves one `(Super a)` entry of a `:super` clause: only the trait name is qualified, the declaring trait's
/// own type parameter stays exactly as written.
pub fn xa_mod_rw_super_entry(e: Val, env: Val) -> Val {
    if (pairp(e) && al_truthy(&(xa_proper_list_p(e))) && symbolp(head(e)) && (!head(e).is_none())) {
        cons(xa_mod_rw_sym(head(e), None, None, env), tail(e))
    } else {
        e
    }
}

/// Qualifies a `(trait (Name a) ...)` declaration written inside `(module m ...)`: the trait becomes `m/Name` and
/// each method `m/<method>`, the names an importer of `m` reaches them by, so a trait is exported, kept private
/// and aliased exactly as a struct or a function of the same module is.
pub fn xa_mod_rw_trait_form(f: Val, env: Val) -> Val {
    let curmod = nth(0, env);
    let hdr = (if pairp(tail(f)) { nth(1, f) } else { None });
    let _sh = if (al_truthy(&(xa_proper_list_p(f))) &&
            pairp(hdr) &&
            al_truthy(&(xa_proper_list_p(hdr))) &&
            symbolp(head(hdr))) {
        true
    } else {
        panic!("{}", "Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...)")
    };
    let tdisp = string_downcase(head(hdr).to_string());
    let nname = xa_mod_rw_trait_name(head(hdr), curmod);
    let tpset = xa_mod_tp_set(tail(hdr), None);
    let nms = xa_mod_rw_trait_methods(tail(tail(f)), curmod, tpset, env, tdisp, None);
    cons(head(f), cons(cons(nname, tail(hdr)), nms))
}

/// Qualifies one `(def method ((x T) ...) -> R body)` of an impl block: the method name is qualified by the
/// module writing the impl, and its signature, contracts and body are resolved in that module's scope.
pub fn xa_mod_rw_impl_method(d: Val, curmod: Val, env: Val, tdisp: Val) -> Val {
    if (if pairp(d) {
        if symbolp(head(d)) {
            if al_truthy(&(xa_proper_list_p(d))) {
                if al_truthy(&(xa_str_in(string_downcase(head(d).to_string()), "def", "defun"))) {
                    (pairp(tail(d)) && (symbolp(nth(1, d)) && ((!(nth(1, d)).is_none()) && pairp(tail(tail(d))))))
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
    }).is_none() {
        d
    } else {
        let nm = xa_mod_rw_method_name(nth(1, d), curmod, tdisp);
        let pr = xa_mod_rw_params(nth(2, d), None, env);
        let lex = nth(1, pr);
        let sig = xa_split_defun_sig(tail(tail(tail(d))));
        let hasret = nth(0, sig);
        let nret = (if al_truthy(&(hasret)) { xa_mod_rw_ret_sig(nth(1, sig), lex, env) } else { None });
        let hascap = nth(2, sig);
        let nbody = xa_mod_rw_contracts_body(nth(4, sig), lex, env, None);
        let withcap = (if al_truthy(&(hascap)) { cons(nth(3, sig), nbody) } else { nbody });
        let nrest = (if al_truthy(&(hasret)) { cons(sym("->"), cons(nret, withcap)) } else { withcap });
        cons(head(d), cons(nm, cons(nth(0, pr), nrest)))
    }
}

/// Qualifies every method of one impl block.
pub fn xa_mod_rw_impl_methods(ds: Val, curmod: Val, env: Val, tdisp: Val, acc: Val) -> Val {
    if pairp(ds).is_none() {
        reverse(acc)
    } else {
        xa_mod_rw_impl_methods(tail(ds), curmod, env, tdisp, cons(xa_mod_rw_impl_method(head(ds), curmod, env, tdisp), acc))
    }
}

/// Qualifies an `(impl ...)` declaration, concrete or parameterized. The two spellings are told apart by the
/// one shared predicate Pass A uses (`xa-tr-pimpl-form-p`), so module flattening and trait lowering can never
/// disagree about which shape a form has.
pub fn xa_mod_rw_impl_form(f: Val, env: Val) -> Val {
    if al_truthy(&(xa_tr_pimpl_form_p(f))) {
        xa_mod_rw_pimpl_form(f, env)
    } else {
        xa_mod_rw_cimpl_form(f, env)
    }
}

/// Qualifies a concrete `(impl (Trait Type) ...)` declaration: the trait name resolves through the module's own
/// declarations and imports to the one canonical identity `m/Trait` (rejecting a trait module `m` keeps private),
/// and the target type through the same type scope every signature uses, so one `(trait, type)` pair names one
/// impl across the whole program wherever either side was declared.
pub fn xa_mod_rw_cimpl_form(f: Val, env: Val) -> Val {
    let curmod = nth(0, env);
    let hdr = (if pairp(tail(f)) { nth(1, f) } else { None });
    let _sh = if (al_truthy(&(xa_proper_list_p(f))) &&
            pairp(hdr) &&
            al_truthy(&(xa_proper_list_p(hdr))) &&
            symbolp(head(hdr)) &&
            pairp(tail(hdr)) &&
            tail(tail(hdr)).is_none()) {
        true
    } else {
        panic!("{}", "Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)")
    };
    let tdisp = string_downcase(head(hdr).to_string());
    let ntr = xa_mod_rw_sym(head(hdr), None, None, env);
    let nty = xa_mod_rw_type(nth(1, hdr), None, env);
    let nds = xa_mod_rw_impl_methods(tail(tail(f)), curmod, env, tdisp, None);
    cons(head(f), cons(vec![ntr, nty], nds))
}

/// Qualifies a parameterized `(impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)` declaration, the
/// bare `(impl (a) ...)` spelling of an unconstrained parameter included. The impl's own type parameters are
/// put in scope first, so they stay unqualified in the target type and in every method signature, while each
/// constraint trait, the header trait and the target constructor resolve exactly as in a concrete impl. Before
/// Wave-T11 this form fell into the concrete shape check and failed any program that declared a module.
pub fn xa_mod_rw_pimpl_form(f: Val, env: Val) -> Val {
    let curmod = nth(0, env);
    let tpsraw = nth(1, f);
    let hdr = nth(2, f);
    let _sh = if (al_truthy(&(xa_proper_list_p(f))) &&
            al_truthy(&(xa_proper_list_p(tpsraw))) &&
            al_truthy(&(xa_proper_list_p(hdr))) &&
            symbolp(head(hdr)) &&
            pairp(tail(hdr)) &&
            tail(tail(hdr)).is_none()) {
        true
    } else {
        panic!("{}", "Impl error: expected (impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)")
    };
    let tpset = xa_mod_pimpl_tp_set(tpsraw, xa_nth_safe(11, env));
    let env1 = xa_mod_env_with_tpset(env, tpset);
    let tdisp = string_downcase(head(hdr).to_string());
    let ntps = xa_mod_rw_pimpl_tps(tpsraw, env, None);
    let ntr = xa_mod_rw_sym(head(hdr), None, None, env);
    let nty = xa_mod_rw_type(nth(1, hdr), tpset, env1);
    let nds = xa_mod_rw_impl_methods(tail(tail(tail(f))), curmod, env1, tdisp, None);
    cons(head(f), cons(ntps, cons(vec![ntr, nty], nds)))
}

/// Collects the type-parameter names a parameterized impl declares, the bare `a` and the constrained
/// `(a Trait ...)` spellings alike, onto the enclosing type-parameter scope.
pub fn xa_mod_pimpl_tp_set(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        acc
    } else {
        xa_mod_pimpl_tp_set(tail(ps), {
            let p = head(ps);
            if (symbolp(p) && (!p.is_none())) {
                xa_avl_put(string_downcase(p.to_string()), true, acc)
            } else if (pairp(p) && symbolp(head(p)) && (!head(p).is_none())) {
                xa_avl_put(string_downcase(head(p).to_string()), true, acc)
            } else {
                acc
            }
        })
    }
}

/// Resolves the trait names constraining each type parameter of a parameterized impl through the module's
/// scope, leaving a bare or malformed parameter for the trait validator to report.
pub fn xa_mod_rw_pimpl_tps(ps: Val, env: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if (!pairp(ps)) {
        xa_rev_prepend(acc, ps)
    } else {
        xa_mod_rw_pimpl_tps(tail(ps), env, cons(xa_mod_rw_hdr_tcon(head(ps), env), acc))
    }
}

/// Explicit-stack Pass 2 of module expansion returning `(rewritten-forms . top-unqual)`: flattens `module` bodies,
/// processes `import`s, emits helper copies, and qualifies forms while preserving top-level unqualified imports.
pub fn xa_mod_rw_top_list_u(global_decls: Val, partial: Val, forms: Val, env: Val, stk: Val, acc: Val) -> Val {
    if forms.is_none() {
        if stk.is_none() {
            cons(reverse(acc), nth(4, env))
        } else {
            let top = head(stk);
            xa_mod_rw_top_list_u(global_decls, partial, tail(top), head(top), tail(stk), acc)
        }
    } else {
        let f = head(forms);
        let curmod = nth(0, env);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "module") {
                let mname = string_downcase((nth(1, f)).to_string());
                let mrec = tail(xa_avl_get(mname, nth(6, env)));
                let mfl = xa_mfl_module(tail(tail(f)));
                let menv = vec![
                    mname,
                    nth(1, mrec),
                    nth(2, mrec),
                    nth(3, mrec),
                    None,
                    None,
                    nth(6, env),
                    None,
                    tail(mfl),
                    head(mfl),
                    (if head(mfl).is_none() { None } else { xa_mfl_copyset(tail(tail(f)), head(mfl), None) }),
                    None,
                    xa_nth_safe(12, env),
                    xa_nth_safe(13, env)
                ];
                xa_mod_rw_top_list_u(global_decls, partial, tail(tail(f)), menv, cons(cons(env, tail(forms)), stk), acc)
            } else if (hn == "import") {
                let res = xa_mod_process_import(f, curmod, nth(1, env), nth(4, env), nth(5, env), nth(6, env), partial);
                let nenv = vec![
                    curmod,
                    nth(1, env),
                    nth(2, env),
                    nth(3, env),
                    head(res),
                    tail(res),
                    nth(6, env),
                    None,
                    nth(8, env),
                    nth(9, env),
                    nth(10, env),
                    xa_nth_safe(11, env),
                    xa_nth_safe(12, env),
                    xa_nth_safe(13, env)
                ];
                xa_mod_rw_top_list_u(global_decls, partial, tail(forms), nenv, stk, acc)
            } else if (hn == "export") {
                if curmod.is_none() {
                    xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(f, acc))
                } else {
                    xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, acc)
                }
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                let cp = xa_mod_rw_def_copy(f, env);
                xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, if cp.is_none() {
                    cons(xa_mod_rw_def_form(f, env), acc)
                } else {
                    cons(cp, cons(xa_mod_rw_def_form(f, env), acc))
                })
            } else if (hn == "trait") {
                xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(xa_mod_rw_trait_form(f, env), acc))
            } else if (hn == "impl") {
                xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(xa_mod_rw_impl_form(f, env), acc))
            } else if (hn == "defmacro") {
                xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(xa_mod_rw_defmacro_form(f, env), acc))
            } else if ((hn == "struct") || (hn == "defstruct")) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                let _pchk = if al_truthy(&(xa_proper_list_p(f))) {
                    true
                } else {
                    panic!("{}", "Struct error: malformed struct form")
                };
                let tpset = xa_str_list_to_avl(nth(2, hinfo), None);
                let alltypmap = xa_mod_all_types_env(env);
                let alltyps = xa_mod_put_tdecls(xa_avl_keys_stk(vec![alltypmap], None), alltypmap, xa_avl_put("__all_tparams", tpset, global_decls));
                let fields = xa_mac_struct_fields_in_with(f, alltyps, tpset);
                let qname = (if curmod.is_none() { nth(0, hinfo) } else { concat(curmod, concat("/", nth(0, hinfo))) });
                let _fchk = xa_mac_validate_fields(fields, "Struct error", qname, None);
                let nhdr = xa_mod_rw_top_hdr(nth(1, f), curmod);
                let nfs = xa_mod_rw_struct_fields(fields, tpset, env, None);
                xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(cons(head(f), cons(nhdr, nfs)), acc))
            } else if (hn == "data") {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                let tpset = xa_str_list_to_avl(nth(2, hinfo), None);
                let nhdr = xa_mod_rw_top_hdr(nth(1, f), curmod);
                let nvs = xa_mod_rw_data_vars(tail(tail(f)), curmod, tpset, env, None);
                xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(cons(sym("data"), cons(nhdr, nvs)), acc))
            } else if (hn == "type") {
                if (xa_proper_list_p(f).is_none() || (!(xa_list_len(f) == 3))) {
                    panic!("{}", "Type error: expected (type Name Target)");
                } else {
                    let hinfo = xa_parse_type_hdr(nth(1, f), "Type error");
                    let tpset = xa_str_list_to_avl(nth(2, hinfo), None);
                    let nhdr = xa_mod_rw_top_hdr(nth(1, f), curmod);
                    let ntgt = xa_mod_rw_type(nth(2, f), tpset, env);
                    xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(vec![sym("type"), nhdr, ntgt], acc))
                }
            } else {
                let nf = xa_mod_rw_expr(f, None, env);
                let outf = (if curmod.is_none() { nf } else { vec![sym("__xa_mod_top"), curmod, nf] });
                xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(outf, acc))
            }
        } else {
            let nf = xa_mod_rw_expr(f, None, env);
            let outf = (if curmod.is_none() { nf } else { vec![sym("__xa_mod_top"), curmod, nf] });
            xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(outf, acc))
        }
    }
}

/// Explicit-stack Pass 2 of module expansion returning only the rewritten forms.
pub fn xa_mod_rw_top_list(global_decls: Val, partial: Val, forms: Val, env: Val, stk: Val, acc: Val) -> Val {
    head(xa_mod_rw_top_list_u(global_decls, partial, forms, env, stk, acc))
}

/// Records every non-exported `mod/name` symbol of one module into the module-privacy map.
pub fn xa_mod_priv_keys_loop(ks: Val, mname: Val, expmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let d = head(ks);
        let nacc = if (xa_sb_has_p(d, expmap)).is_none() {
            xa_avl_put(concat(mname, concat("/", d)), mname, acc)
        } else {
            acc
        };
        xa_mod_priv_keys_loop(tail(ks), mname, expmap, nacc)
    }
}

/// Builds the whole-program privacy map (`mod/name -> owning-mod`) across all declared modules.
pub fn xa_mod_build_privmap_loop(mnames: Val, modmap: Val, acc: Val) -> Val {
    if mnames.is_none() {
        acc
    } else {
        let mname = head(mnames);
        let mrec = tail(xa_avl_get(mname, modmap));
        let expmap = nth(0, mrec);
        let defmap = nth(1, mrec);
        let nacc = xa_mod_priv_keys_loop(xa_avl_keys_stk(vec![defmap], None), mname, expmap, acc);
        xa_mod_build_privmap_loop(tail(mnames), modmap, nacc)
    }
}

/// Increments the authorized definition count for a module-qualified `fn:`/`mac:`/`typ:` key.
pub fn xa_mod_ac_inc(key: Val, acc: Val) -> Val {
    let hit = xa_avl_get(key, acc);
    xa_avl_put(key, (if hit.is_none() { 1 } else { (tail(hit) + 1) }), acc)
}

/// Increments authorized definition counts for a list of generated symbol keys.
pub fn xa_mod_ac_inc_list(keys: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        xa_mod_ac_inc_list(tail(keys), xa_mod_ac_inc(head(keys), acc))
    }
}

/// Consumes one authorized slot for a module-qualified definition, failing if user/macro code forged an
/// unauthorized `mod/name` def.
pub fn xa_mod_ac_consume(key: Val, acc: Val) -> Val {
    let hit = xa_avl_get(key, acc);
    if (hit.is_none() || (tail(hit) <= 0)) {
        cons(None, acc)
    } else {
        cons(true, xa_avl_put(key, (tail(hit) - 1), acc))
    }
}

/// Generates authorized `fn:` keys for a module-qualified struct's `<name>-<field>` and `<name>-with-<field>` functions
/// (an improper tail is skipped: the expanded declaration is rejected later by the field validator).
pub fn xa_mod_struct_field_keys(sname: Val, fields: Val, acc: Val) -> Val {
    if (!pairp(fields)) {
        acc
    } else {
        let fnm = string_downcase(xa_mac_field_name(head(fields)).to_string());
        xa_mod_struct_field_keys(sname, tail(fields), cons(
            concat("fn:", concat(sname, concat("-", fnm))),
            cons(concat("fn:", concat(sname, concat("-with-", fnm))), acc)
        ))
    }
}

/// Generates the complete list of authorized `fn:` keys (`make-*`, `*-p`, accessors/updaters) for a module struct.
pub fn xa_mod_struct_gen_keys(sname: Val, fields: Val) -> Val {
    let mp = xa_split_mod_prefix(sname);
    let mk = concat("fn:", concat(head(mp), concat("make-", tail(mp))));
    let pr = concat("fn:", concat(sname, "-p"));
    xa_mod_struct_field_keys(sname, fields, vec![mk, pr])
}

/// Generates authorized `fn:` keys for an ADT variant's `<variant>-<field>` accessors, skipping an improper tail that the
/// expanded `data` validator rejects.
pub fn xa_mod_data_field_keys(vname: Val, fspecs: Val, acc: Val) -> Val {
    if (!pairp(fspecs)) {
        acc
    } else {
        let fnm = string_downcase(xa_mac_field_name(head(fspecs)).to_string());
        xa_mod_data_field_keys(vname, tail(fspecs), cons(concat("fn:", concat(vname, concat("-", fnm))), acc))
    }
}

/// Generates authorized `fn:` keys for every ADT variant's constructor, `-p` predicate, and field accessors, tolerating
/// malformed variants (rejected later by the expanded `data` validator).
pub fn xa_mod_data_var_keys(vars: Val, acc: Val) -> Val {
    if (!pairp(vars)) {
        acc
    } else {
        let v = head(vars);
        let vname = string_downcase((if pairp(v) { head(v) } else { v }).to_string());
        let fspecs = (if symbolp(v) { None } else { tail(v) });
        let a1 = cons(concat("fn:", vname), cons(concat("fn:", concat(vname, "-p")), acc));
        xa_mod_data_var_keys(tail(vars), xa_mod_data_field_keys(vname, fspecs, a1))
    }
}

/// Generates the complete list of authorized `fn:` keys for a module-qualified `data` declaration.
pub fn xa_mod_data_gen_keys(tname: Val, vars: Val) -> Val {
    xa_mod_data_var_keys(vars, vec![concat("fn:", concat(tname, "-p"))])
}

/// Associates a module-qualified struct/data type with its expansion-authorized `fn:` keys under `"exp:<tname>"`.
pub fn xa_mod_put_exp_keys(tname: Val, gkeys: Val, acc: Val) -> Val {
    let ehit = xa_avl_get(concat("exp:", tname), acc);
    let prev = (if ehit.is_none() { None } else { tail(ehit) });
    xa_avl_put(concat("exp:", tname), xa_append_fast(gkeys, prev), acc)
}

/// Tallies every legitimate module-qualified function, macro, struct, and ADT emitted by `xa-expand-modules`
/// to block forged `/` defs.
pub fn xa_mod_build_authcounts(stbl: Val, forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) &&
                (!(xa_def_hdr_name(nth(1, f))).is_none())) {
                let low = string_downcase((xa_def_hdr_name(nth(1, f))).to_string());
                if (string_find(low, "/", 0) >= 0) {
                    xa_mod_build_authcounts(stbl, tail(forms), xa_mod_ac_inc(concat("fn:", low), acc))
                } else {
                    xa_mod_build_authcounts(stbl, tail(forms), acc)
                }
            } else if ((hn == "defmacro") && symbolp(nth(1, f))) {
                let low = string_downcase((nth(1, f)).to_string());
                if (string_find(low, "/", 0) >= 0) {
                    xa_mod_build_authcounts(stbl, tail(forms), xa_mod_ac_inc(concat("mac:", low), acc))
                } else {
                    xa_mod_build_authcounts(stbl, tail(forms), acc)
                }
            } else if ((hn == "struct") || (hn == "defstruct")) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                let sname = nth(0, hinfo);
                if (string_find(sname, "/", 0) >= 0) {
                    let tpset = xa_str_list_to_avl(nth(2, hinfo), None);
                    let fields = xa_mac_struct_fields_in_with(f, stbl, tpset);
                    let gkeys = xa_mod_struct_gen_keys(sname, fields);
                    let __th_1 = acc;
                    let __th_2 = xa_mod_ac_inc(concat("typ:", sname), __th_1);
                    let __th_3 = xa_mod_put_exp_keys(sname, gkeys, __th_2);
                    xa_mod_build_authcounts(stbl, tail(forms), __th_3)
                } else {
                    xa_mod_build_authcounts(stbl, tail(forms), acc)
                }
            } else if (hn == "data") {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                let tname = nth(0, hinfo);
                if (string_find(tname, "/", 0) >= 0) {
                    let gkeys = xa_mod_data_gen_keys(tname, tail(tail(f)));
                    let __th_1 = acc;
                    let __th_2 = xa_mod_ac_inc(concat("typ:", tname), __th_1);
                    let __th_3 = xa_mod_put_exp_keys(tname, gkeys, __th_2);
                    xa_mod_build_authcounts(stbl, tail(forms), __th_3)
                } else {
                    xa_mod_build_authcounts(stbl, tail(forms), acc)
                }
            } else if (hn == "type") {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Type error");
                let tname = nth(0, hinfo);
                if (string_find(tname, "/", 0) >= 0) {
                    xa_mod_build_authcounts(stbl, tail(forms), xa_mod_ac_inc(concat("typ:", tname), acc))
                } else {
                    xa_mod_build_authcounts(stbl, tail(forms), acc)
                }
            } else {
                xa_mod_build_authcounts(stbl, tail(forms), acc)
            }
        } else {
            xa_mod_build_authcounts(stbl, tail(forms), acc)
        }
    }
}

/// Collects lowercase symbol names from a top-level import's `:only` list without throwing on malformed input.
pub fn xa_mod_imp_only_set(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        cons(true, acc)
    } else if (pairp(syms) && symbolp(head(syms)) && (!head(syms).is_none())) {
        xa_mod_imp_only_set(tail(syms), xa_avl_put(string_downcase(head(syms).to_string()), true, acc))
    } else {
        None
    }
}

/// Parses top-level import options to detect unqualified imports (`:as` absent) and any `:only` filter without throwing.
pub fn xa_mod_imp_unqual_opts(opts: Val, hasonly: Val, onlyset: Val) -> Val {
    if opts.is_none() {
        vec![true, hasonly, onlyset]
    } else if symbolp(head(opts)).is_none() {
        None
    } else {
        let ks = string_downcase(head(opts).to_string());
        if (ks == ":as") {
            None
        } else if (ks == ":only") {
            if (al_truthy(&(hasonly)) ||
                pairp(tail(opts)).is_none() ||
                (xa_proper_list_p(nth(1, opts))).is_none()) {
                None
            } else {
                let os = xa_mod_imp_only_set(nth(1, opts), None);
                if os.is_none() {
                    None
                } else {
                    xa_mod_imp_unqual_opts(tail(tail(opts)), true, tail(os))
                }
            }
        } else {
            None
        }
    }
}

/// Adds unqualified-imported exported type declarations from one module into `stbl` for top-level struct parsing.
pub fn xa_mod_imp_add_types(ks: Val, expmap: Val, typmap: Val, hasonly: Val, onlyset: Val, stbl: Val) -> Val {
    if ks.is_none() {
        stbl
    } else {
        let k = head(ks);
        if ((!(xa_sb_has_p(k, expmap)).is_none()) &&
            (hasonly.is_none() || (!(xa_sb_has_p(k, onlyset)).is_none()))) {
            let thit = xa_avl_get(k, typmap);
            let ar = (if thit.is_none() { 0 } else { tail(thit) });
            xa_mod_imp_add_types(tail(ks), expmap, typmap, hasonly, onlyset, xa_avl_put(concat("__typ_decl:", k), vec![true, ar, None], stbl))
        } else {
            xa_mod_imp_add_types(tail(ks), expmap, typmap, hasonly, onlyset, stbl)
        }
    }
}

/// Extends `stbl` with exported type declarations brought into scope by an unqualified top-level `(import ...)`.
pub fn xa_mod_imp_types_step(impform: Val, modmap: Val, stbl: Val) -> Val {
    if (xa_proper_list_p(impform).is_none() ||
        pairp(tail(impform)).is_none() ||
        (symbolp(nth(1, impform))).is_none()) {
        stbl
    } else {
        let mhit = xa_avl_get(string_downcase((nth(1, impform)).to_string()), modmap);
        if mhit.is_none() {
            stbl
        } else {
            let opts = xa_mod_imp_unqual_opts(tail(tail(impform)), None, None);
            if opts.is_none() {
                stbl
            } else {
                let mrec = tail(mhit);
                let typmap = nth(2, mrec);
                xa_mod_imp_add_types(xa_avl_keys_stk(vec![typmap], None), nth(0, mrec), typmap, nth(1, opts), nth(2, opts), stbl)
            }
        }
    }
}

/// Adds the names a top-level `struct`/`data`/`type`/`trait` declaration defines (type or trait name, constructor,
/// predicate, field accessors and updaters) to the top-level definition set, tracking unqualified imported types in
/// source order so single-field structs referencing imported types parse accurately before collision checks.
pub fn xa_mod_top_decl_defs(forms: Val, modmap: Val, stbl: Val, defs: Val) -> Val {
    if forms.is_none() {
        defs
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "import") {
                xa_mod_top_decl_defs(tail(forms), modmap, xa_mod_imp_types_step(f, modmap, stbl), defs)
            } else if ((hn == "struct") || (hn == "defstruct")) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                let sname = nth(0, hinfo);
                let d0 = xa_avl_put(
                    sname,
                    true,
                    xa_avl_put(concat("make-", sname), true, xa_avl_put(concat(sname, "-p"), true, defs))
                );
                let d1 = if al_truthy(&(xa_proper_list_p(f))) {
                    {
                        let fields = xa_mac_struct_fields_in_with(f, stbl, xa_str_list_to_avl(nth(2, hinfo), None));
                        if al_truthy(&(xa_proper_list_p(fields))) {
                            xa_mod_add_struct_defs(sname, fields, d0)
                        } else {
                            d0
                        }
                    }
                } else {
                    d0
                };
                xa_mod_top_decl_defs(tail(forms), modmap, stbl, d1)
            } else if (hn == "data") {
                let tname = nth(0, xa_parse_type_hdr(nth(1, f), "Data error"));
                xa_mod_top_decl_defs(tail(forms), modmap, stbl, xa_avl_put(tname, true, xa_avl_put(concat(tname, "-p"), true, defs)))
            } else if (hn == "type") {
                let tname = nth(0, xa_parse_type_hdr(nth(1, f), "Type error"));
                xa_mod_top_decl_defs(tail(forms), modmap, stbl, xa_avl_put(tname, true, defs))
            } else if ((hn == "trait") &&
                pairp(nth(1, f)) &&
                symbolp(head(nth(1, f))) &&
                (!(head(nth(1, f))).is_none())) {
                xa_mod_top_decl_defs(tail(forms), modmap, stbl, xa_avl_put(string_downcase((head(nth(1, f))).to_string()), true, defs))
            } else {
                xa_mod_top_decl_defs(tail(forms), modmap, stbl, defs)
            }
        } else {
            xa_mod_top_decl_defs(tail(forms), modmap, stbl, defs)
        }
    }
}

/// Checks whether `xs` is a proper list of non-empty strings (for validating `__xa_mod_meta` lists).
pub fn xa_mod_valid_str_list_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs).is_none() {
        None
    } else if (stringp(head(xs)) && (head(xs).len() > 0)) {
        xa_mod_valid_str_list_p(tail(xs))
    } else {
        None
    }
}

/// Checks whether `xs` is a proper list of `(name . arity)` pairs with non-empty string names and non-negative fixnum arities.
pub fn xa_mod_valid_typ_list_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs).is_none() {
        None
    } else {
        let e = head(xs);
        if (pairp(e) &&
            stringp(head(e)) &&
            (head(e).len() > 0) &&
            numberp(tail(e)) &&
            al_truthy(&(xa_fixnum_fits(tail(e)))) &&
            (tail(e) >= 0)) {
            xa_mod_valid_typ_list_p(tail(xs))
        } else {
            None
        }
    }
}

/// Validates the shape and invariants of an `(__xa_mod_meta name exps typs nullaries macs)` XIF record.
pub fn xa_mod_valid_meta_p(m: Val) -> Val {
    if pairp(m) {
        if al_truthy(&(xa_proper_list_p(m))) {
            if (xa_list_len(m) == 6) {
                if symbolp(head(m)) {
                    if (string_downcase(head(m).to_string()) == "__xa_mod_meta") {
                        if stringp(nth(1, m)) {
                            if al_truthy(&(xa_mod_valid_name_p(string_downcase(nth(1, m))))) {
                                if al_truthy(&(xa_mod_valid_str_list_p(nth(2, m)))) {
                                    if al_truthy(&(xa_mod_valid_typ_list_p(nth(3, m)))) {
                                        if al_truthy(&(xa_mod_valid_str_list_p(nth(4, m)))) {
                                            xa_mod_valid_str_list_p(nth(5, m))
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
        }
    } else {
        None
    }
}

/// Inserts every lowercased string in `xs` into an AVL map bound to `val`.
pub fn xa_mod_avl_from_strs(xs: Val, val: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_mod_avl_from_strs(tail(xs), val, xa_avl_put(string_downcase(head(xs)), val, acc))
    }
}

/// Inserts every `(name . arity)` entry in `xs` into a type-arity AVL map.
pub fn xa_mod_avl_from_typs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let e = head(xs);
        xa_mod_avl_from_typs(tail(xs), xa_avl_put(string_downcase(head(e)), tail(e), acc))
    }
}

/// Extracts sibling `(__xa_mod_meta ...)` records from XIF metadata into an initial `modmap` for cross-unit imports.
pub fn xa_mod_ifm_mods(ifm: Val, acc: Val) -> Val {
    if ifm.is_none() {
        acc
    } else {
        let m = head(ifm);
        if (pairp(m) && symbolp(head(m)) && (string_downcase(head(m).to_string()) == "__xa_mod_meta")) {
            if xa_mod_valid_meta_p(m).is_none() {
                panic!("{}", "Module error: malformed __xa_mod_meta record");
            } else {
                let mnm = string_downcase(nth(1, m));
                let expmap = xa_mod_avl_from_strs(nth(2, m), true, None);
                let typmap = xa_mod_avl_from_typs(nth(3, m), None);
                let adtset = xa_mod_avl_from_strs(nth(4, m), sym("nullary"), None);
                let macset = xa_mod_avl_from_strs(nth(5, m), true, None);
                let mrec = vec![expmap, expmap, typmap, adtset, macset];
                xa_mod_ifm_mods(tail(ifm), xa_avl_put(mnm, mrec, acc))
            }
        } else {
            xa_mod_ifm_mods(tail(ifm), acc)
        }
    }
}

/// Seeds `mod-exptyps` (module -> exported type-arity AVL map) from pre-seeded sibling module interfaces.
pub fn xa_mod_seed_exptyps(ks: Val, modmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let mrec = tail(xa_avl_get(k, modmap));
        let expmap = nth(0, mrec);
        let typmap = nth(2, mrec);
        let exptyps = xa_mod_filter_exp_types(xa_avl_keys_stk(vec![typmap], None), typmap, expmap, None);
        xa_mod_seed_exptyps(tail(ks), modmap, xa_avl_put(k, exptyps, acc))
    }
}

/// Collects exported `(name . arity)` pairs from a module's `typmap` and `expmap`.
pub fn xa_mod_exported_typ_pairs(ks: Val, typmap: Val, expmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        let k = head(ks);
        if (!(xa_sb_has_p(k, expmap)).is_none()) {
            xa_mod_exported_typ_pairs(tail(ks), typmap, expmap, cons(cons(k, tail(xa_avl_get(k, typmap))), acc))
        } else {
            xa_mod_exported_typ_pairs(tail(ks), typmap, expmap, acc)
        }
    }
}

/// Collects exported nullary ADT variant names from a module's `adtset` and `expmap`.
pub fn xa_mod_exported_nullaries(ks: Val, adtset: Val, expmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        let k = head(ks);
        if ((!(xa_sb_has_p(k, expmap)).is_none()) && al_truthy(&(xa_mod_is_nullary_adt_p(k, adtset)))) {
            xa_mod_exported_nullaries(tail(ks), adtset, expmap, cons(k, acc))
        } else {
            xa_mod_exported_nullaries(tail(ks), adtset, expmap, acc)
        }
    }
}

/// Collects exported `defmacro` names from a module's `macset` and `expmap`.
pub fn xa_mod_exported_macs(ks: Val, expmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        let k = head(ks);
        if (!(xa_sb_has_p(k, expmap)).is_none()) {
            xa_mod_exported_macs(tail(ks), expmap, cons(k, acc))
        } else {
            xa_mod_exported_macs(tail(ks), expmap, acc)
        }
    }
}

/// Serializes one module's collected interface `mrec` into an XIF `(__xa_mod_meta ...)` form.
pub fn xa_mod_mrec_to_meta(mname: Val, mrec: Val) -> Val {
    let expmap = nth(0, mrec);
    let typmap = nth(2, mrec);
    let adtset = nth(3, mrec);
    let macset = nth(4, mrec);
    let exps = xa_avl_keys_stk(vec![expmap], None);
    let typs = xa_mod_exported_typ_pairs(xa_avl_keys_stk(vec![typmap], None), typmap, expmap, None);
    let nullaries = xa_mod_exported_nullaries(xa_avl_keys_stk(vec![adtset], None), adtset, expmap, None);
    let macs = xa_mod_exported_macs(xa_avl_keys_stk(vec![macset], None), expmap, None);
    vec![sym("__xa_mod_meta"), mname, exps, typs, nullaries, macs]
}

/// Extracts `(__xa_mod_meta ...)` forms and local module names for all `(module ...)` blocks declared in `forms`.
pub fn xa_mod_extract_metas_loop(forms: Val, modmap: Val, macc: Val, nacc: Val) -> Val {
    if forms.is_none() {
        cons(reverse(macc), reverse(nacc))
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f)) &&
            symbolp(nth(1, f))) {
            let mname = string_downcase((nth(1, f)).to_string());
            let mhit = xa_avl_get(mname, modmap);
            if mhit.is_none() {
                xa_mod_extract_metas_loop(tail(forms), modmap, macc, nacc)
            } else {
                xa_mod_extract_metas_loop(tail(forms), modmap, cons(xa_mod_mrec_to_meta(mname, tail(mhit)), macc), cons(mname, nacc))
            }
        } else {
            xa_mod_extract_metas_loop(tail(forms), modmap, macc, nacc)
        }
    }
}

/// Computes `(mod-metas . privmap)` for all `(module ...)` blocks declared in a compilation unit, seeded by sibling `ifm`.
pub fn xa_mod_unit_iface(forms: Val, ifm: Val) -> Val {
    let outer_types = xa_mod_ifm_types(ifm, None);
    let seed_mods = xa_mod_ifm_mods(ifm, None);
    let global_types = xa_mod_prescan_types(forms, outer_types);
    let global_decls = xa_mod_put_tdecls(xa_avl_keys_stk(vec![global_types], None), global_types, None);
    let mod_exptyps = xa_mod_prescan_mod_exptyps(forms, xa_mod_seed_exptyps(xa_avl_keys_stk(vec![seed_mods], None), seed_mods, None));
    let col = xa_mod_collect_loop(forms, seed_mods, None, None, None, global_decls, mod_exptyps);
    let modmap = nth(0, col);
    let ex = xa_mod_extract_metas_loop(forms, modmap, None, None);
    let privmap = xa_mod_build_privmap_loop(tail(ex), modmap, None);
    cons(head(ex), privmap)
}

/// Rewrites generated `defun`/`def` forms that `xa-mod-priv-hit` finds private in `privmap` to `defun-local` so private
/// module struct/data helpers, impl helpers of private traits and specializations of private generics stay unexported.
pub fn xa_mod_localize_priv_defs(forms: Val, privmap: Val, acc: Val) -> Val {
    if privmap.is_none() {
        forms
    } else if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        let nf = if (pairp(f) &&
                symbolp(head(f)) &&
                pairp(tail(f)) &&
                al_truthy(&({
                    let hn = string_downcase(head(f).to_string());
                    ((hn == "defun") || (hn == "def"))
                }))) {
            {
                let fn0 = xa_def_hdr_name(nth(1, f));
                if ((!fn0.is_none()) && (!(xa_mod_priv_hit(string_downcase(fn0.to_string()), privmap)).is_none())) {
                    cons(sym("defun-local"), tail(f))
                } else {
                    f
                }
            }
        } else {
            f
        };
        xa_mod_localize_priv_defs(tail(forms), privmap, cons(nf, acc))
    }
}

/// Filters a list of generated `defun` forms to only those `xa-mod-priv-hit` does not find module-private in
/// `privmap` (impl helpers of private traits and specializations of private generics included), returning
/// `(pub-defs . pub-name-set)`.
pub fn xa_mod_filter_pub_defs(defs: Val, privmap: Val, dacc: Val, nset: Val) -> Val {
    if defs.is_none() {
        cons(reverse(dacc), nset)
    } else {
        let f = head(defs);
        let fn0 = (if (pairp(f) && pairp(tail(f))) { xa_def_hdr_name(nth(1, f)) } else { None });
        let low = (if fn0.is_none() { "" } else { string_downcase(fn0.to_string()) });
        if ((!privmap.is_none()) && (!fn0.is_none()) && (!(xa_mod_priv_hit(low, privmap)).is_none())) {
            xa_mod_filter_pub_defs(tail(defs), privmap, dacc, nset)
        } else {
            xa_mod_filter_pub_defs(tail(defs), privmap, cons(f, dacc), (if fn0.is_none() { nset } else { xa_avl_put(low, true, nset) }))
        }
    }
}

/// Checks whether any public generated function name in `ks` has prefix `pfx` (`"<struct>-"`).
pub fn xa_mod_any_key_prefix_p(ks: Val, pfx: Val, plen: Val) -> Val {
    if ks.is_none() {
        None
    } else if ((head(ks).len() >= plen) &&
        ((&head(ks)[0..plen] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pfx)) {
        true
    } else {
        xa_mod_any_key_prefix_p(tail(ks), pfx, plen)
    }
}

/// Checks whether any variant constructor, predicate, or field accessor of a `data` meta is publicly exported in `pub-set`.
pub fn xa_mod_any_vmeta_pub_p(vmeta: Val, pub_set: Val, pub_keys: Val) -> Val {
    if vmeta.is_none() {
        None
    } else {
        let vname = string_downcase(head(head(vmeta)));
        let vpfx = concat(vname, "-");
        if ((!(xa_sb_has_p(vname, pub_set)).is_none()) ||
            (!(xa_sb_has_p(concat(vname, "-p"), pub_set)).is_none()) ||
            al_truthy(&(xa_mod_any_key_prefix_p(pub_keys, vpfx, vpfx.len())))) {
            true
        } else {
            xa_mod_any_vmeta_pub_p(tail(vmeta), pub_set, pub_keys)
        }
    }
}

/// Filters XIF1 metas to omit completely private module types unless referenced in an exported function's signature (`sig-types`),
/// keeping `(__xa_data_base name base)` reservations for private `data` ADTs so whole-program tag-base allocation never collides.
pub fn xa_mod_filter_pub_metas(metas: Val, privmap: Val, pub_set: Val, pub_keys: Val, sig_types: Val, acc: Val) -> Val {
    if privmap.is_none() {
        metas
    } else if metas.is_none() {
        reverse(acc)
    } else {
        let m = head(metas);
        let mh = (if (pairp(m) && symbolp(head(m))) { string_downcase(head(m).to_string()) } else { "" });
        let nm = if (pairp(m) && pairp(tail(m)) && stringp(nth(1, m))) {
            string_downcase(nth(1, m))
        } else {
            ""
        };
        let in_sig = ((!sig_types.is_none()) && (!(xa_sb_has_p(nm, sig_types)).is_none()));
        let keep = (if (mh == "__xa_type_meta") { (if (xa_sb_has_p(nm, privmap)).is_none() { true } else { in_sig }) } else { (if (mh == "__xa_struct_meta") { if ((xa_sb_has_p(nm, privmap)).is_none() || al_truthy(&(in_sig))) {
            true
        } else {
            {
                let mp = xa_split_mod_prefix(nm);
                let mk = concat(head(mp), concat("make-", tail(mp)));
                let spfx = concat(nm, "-");
                if (!(xa_sb_has_p(mk, pub_set)).is_none()) {
                    true
                } else {
                    if (!(xa_sb_has_p(concat(nm, "-p"), pub_set)).is_none()) {
                        true
                    } else {
                        xa_mod_any_key_prefix_p(pub_keys, spfx, spfx.len())
                    }
                }
            }
        } } else { (if (mh == "__xa_data_meta") { if ((xa_sb_has_p(nm, privmap)).is_none() || al_truthy(&(in_sig))) {
            true
        } else {
            if (!(xa_sb_has_p(concat(nm, "-p"), pub_set)).is_none()) {
                true
            } else {
                if pairp(tail(tail(tail(m)))) {
                    xa_mod_any_vmeta_pub_p(nth(3, m), pub_set, pub_keys)
                } else {
                    None
                }
            }
        } } else { true }) }) });
        let acc1 = (if al_truthy(&(keep)) { cons(m, acc) } else { (if ((mh == "__xa_data_meta") && pairp(tail(tail(m)))) { cons(vec![sym("__xa_data_base"), nm, nth(2, m)], acc) } else { acc }) });
        xa_mod_filter_pub_metas(tail(metas), privmap, pub_set, pub_keys, sig_types, acc1)
    }
}

/// Collects XIF type names for field parsing without treating them as local module members.
pub fn xa_mod_ifm_types(ifm: Val, acc: Val) -> Val {
    if ifm.is_none() {
        acc
    } else {
        let m = head(ifm);
        let hn = (if (pairp(m) && symbolp(head(m))) { head(m) } else { None });
        if (hn.is_none() || (hn == sym("__xa_mod_meta")) || (hn == sym("__xa_data_base"))) {
            xa_mod_ifm_types(tail(ifm), acc)
        } else {
            let nm = string_downcase(nth(1, m));
            let arity = (if (hn == sym("__xa_type_meta")) { nth(2, m) } else { (if (pairp(tail(tail(tail(tail(m))))) && numberp(nth(4, m))) { nth(4, m) } else { 0 }) });
            xa_mod_ifm_types(tail(ifm), xa_avl_put(nm, arity, acc))
        }
    }
}

/// Module-system expander returning `(expanded-forms . top-unqual)` with optional sibling metadata and trait checks.
pub fn xa_expand_modules_if_ext(forms: Val, ifm: Val) -> Val {
    xa_expand_modules_with_mods_ext(forms, xa_mod_ifm_types(ifm, None), xa_mod_ifm_mods(ifm, None), ifm, None)
}

/// Module-system expander with optional sibling type and module metadata and Phase-1 XIF partial-discovery flag.
pub fn xa_expand_modules_if_opt(forms: Val, ifm: Val, partial: Val) -> Val {
    head(xa_expand_modules_with_mods_ext(forms, xa_mod_ifm_types(ifm, None), xa_mod_ifm_mods(ifm, None), ifm, partial))
}

/// Module-system expander with optional sibling type and module metadata for XAO builds.
pub fn xa_expand_modules_if(forms: Val, ifm: Val) -> Val {
    xa_expand_modules_if_opt(forms, ifm, None)
}

/// Flatten modules with outer types and pre-seeded sibling interfaces, rejecting unqualified imports (and module-body
/// bindings, `xa-mod-chk-scope-traits`) that collide with trait methods in `forms` or `tr-ifm`; returns
/// `(expanded-forms . top-unqual)` for macro-wave and XAO checks.
pub fn xa_expand_modules_with_mods_ext(forms: Val, outer_types: Val, seed_mods: Val, tr_ifm: Val, partial: Val) -> Val {
    let global_types = xa_mod_prescan_types(forms, outer_types);
    let global_decls = xa_mod_put_tdecls(xa_avl_keys_stk(vec![global_types], None), global_types, None);
    let seed_exptyps = if seed_mods.is_none() {
        None
    } else {
        xa_mod_seed_exptyps(xa_avl_keys_stk(vec![seed_mods], None), seed_mods, None)
    };
    let mod_exptyps = xa_mod_prescan_mod_exptyps(forms, seed_exptyps);
    let col = xa_mod_collect_loop(forms, seed_mods, None, None, None, global_decls, mod_exptyps);
    let modmap = nth(0, col);
    let toptypes = nth(2, col);
    let topadt = nth(3, col);
    let topdefs = xa_mod_top_decl_defs(forms, modmap, global_decls, nth(1, col));
    let topmfl = (if modmap.is_none() { cons(None, None) } else { xa_mfl_module(forms) });
    let env0 = vec![
        None,
        topdefs,
        toptypes,
        topadt,
        None,
        None,
        modmap,
        None,
        tail(topmfl),
        head(topmfl),
        None,
        None,
        toptypes,
        topadt
    ];
    let rwp = xa_mod_rw_top_list_u(global_decls, partial, forms, env0, None, None);
    let rws = head(rwp);
    let top_unqual = tail(rwp);
    let _tic = xa_tr_chk_unqual_imports(forms, tr_ifm, top_unqual);
    let _msc = xa_mod_chk_scope_traits(forms, tr_ifm, modmap);
    let out = if modmap.is_none() {
        rws
    } else {
        {
            let privmap = xa_mod_build_privmap_loop(xa_avl_keys_stk(vec![modmap], None), modmap, None);
            let authcounts = xa_mod_build_authcounts(global_decls, rws, None);
            cons(vec![sym("__xa_mod_priv_meta"), privmap, authcounts], rws)
        }
    };
    cons(out, top_unqual)
}

/// Flatten modules with outer types and pre-seeded sibling module interfaces available; `partial` defers unknown
/// sibling imports and local/import collisions only during isolated Phase-1 XIF discovery before sibling metas arrive.
pub fn xa_expand_modules_with_mods_opt(forms: Val, outer_types: Val, seed_mods: Val, partial: Val) -> Val {
    head(xa_expand_modules_with_mods_ext(forms, outer_types, seed_mods, None, partial))
}

/// Flatten modules with outer and imported types available for field syntax; `partial` defers local/import
/// collisions only during isolated Phase-1 XIF discovery before sibling types arrive.
pub fn xa_expand_modules_with_types_opt(forms: Val, outer_types: Val, partial: Val) -> Val {
    xa_expand_modules_with_mods_opt(forms, outer_types, None, partial)
}

/// Flatten modules with the outer type namespace available for field syntax, not member qualification.
pub fn xa_expand_modules_with_types(forms: Val, outer_types: Val) -> Val {
    xa_expand_modules_with_types_opt(forms, outer_types, None)
}

/// Standalone module expansion has no sibling XIF metadata.
pub fn xa_expand_modules(forms: Val) -> Val {
    xa_expand_modules_if(forms, None)
}

/// Pushes parameter refinement predicates onto a worklist for nested-module or privacy validation (a non-list or dotted
/// parameter list stops the walk, leaving its diagnostic to the frontend shape check).
pub fn xa_mod_push_param_preds(ps: Val, stk: Val) -> Val {
    if (!pairp(ps)) {
        stk
    } else {
        let p = head(ps);
        let ns = (if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) { cons(nth(2, p), stk) } else { stk });
        xa_mod_push_param_preds(tail(ps), ns)
    }
}

/// Pushes `case`/`match`/`recv-match` clause bodies onto a validation stack while skipping keys/patterns.
pub fn xa_mod_push_clause_bodies(cls: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        let ns = (if pairp(cl) { xa_rev_prepend(tail(cl), stk) } else { stk });
        xa_mod_push_clause_bodies(tail(cls), ns)
    }
}

/// Pushes all elements (including improper tails) of a list onto a module-validation stack.
pub fn xa_mod_push_any(xs: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xa_mod_push_any(tail(xs), cons(head(xs), stk))
    } else {
        cons(xs, stk)
    }
}

/// Pushes only compound `pairp` elements of a list onto a module-validation stack, skipping atoms inline.
pub fn xa_mod_push_pairs(xs: Val, stk: Val) -> Val {
    if pairp(xs) {
        let el = head(xs);
        xa_mod_push_pairs(tail(xs), (if pairp(el) { cons(el, stk) } else { stk }))
    } else {
        stk
    }
}

/// Case-folded fallback step of `xa-mod-chk-expr-loop` for heads containing uppercase letters or internal `__xa_` prefixes.
pub fn xa_mod_chk_expr_slow(hn: Val, args: Val, rem: Val) -> Val {
    if ((hn == "quote") || (hn == "__xa_vec_lit")) {
        xa_mod_chk_expr_loop(rem)
    } else if (hn == "quasiquote") {
        xa_mod_chk_expr_loop(xa_chk_push_qq_unq_raw((if pairp(args) { vec![cons(head(args), 0)] } else { None }), rem))
    } else if (hn == "defmacro") {
        let mbody = (if (pairp(args) && pairp(tail(args))) { tail(tail(args)) } else { None });
        xa_mod_chk_expr_loop(xa_mod_push_pairs(mbody, rem))
    } else if (hn == "module") {
        panic!("{}", "Module error: module must be at top level");
    } else if (hn == "import") {
        panic!("{}", "Module error: (import ...) is only allowed at top level or inside (module ...)");
    } else if ((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) {
        if (pairp(args) && pairp(tail(args))) {
            xa_mod_chk_expr_loop(xa_mod_push_param_preds(nth(1, args), xa_mod_push_pairs(tail(tail(args)), rem)))
        } else {
            xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))
        }
    } else if ((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) {
        xa_mod_chk_expr_loop(rem)
    } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
        if pairp(args) {
            xa_mod_chk_expr_loop(xa_mod_push_pairs(tail(args), xa_push_mc_rhss_safe(head(args), rem)))
        } else {
            xa_mod_chk_expr_loop(rem)
        }
    } else if (hn == "lambda") {
        if pairp(args) {
            xa_mod_chk_expr_loop(xa_mod_push_pairs(nth(4, xa_parse_lambda_hdr(args)), rem))
        } else {
            xa_mod_chk_expr_loop(rem)
        }
    } else if ((hn == "mv-let") || (hn == "bind")) {
        if (pairp(args) && pairp(tail(args))) {
            xa_mod_chk_expr_loop(cons(nth(1, args), xa_mod_push_pairs(tail(tail(args)), rem)))
        } else {
            xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))
        }
    } else if (hn == "__xa_setq") {
        if (pairp(args) && pairp(tail(args))) {
            xa_mod_chk_expr_loop(cons(nth(1, args), rem))
        } else {
            xa_mod_chk_expr_loop(rem)
        }
    } else if ((hn == "match") || (hn == "case")) {
        if pairp(args) {
            xa_mod_chk_expr_loop(cons(head(args), xa_mod_push_clause_bodies(tail(args), rem)))
        } else {
            xa_mod_chk_expr_loop(rem)
        }
    } else if (hn == "recv-match") {
        xa_mod_chk_expr_loop(xa_mod_push_clause_bodies(args, rem))
    } else {
        xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))
    }
}

/// Explicit-stack check ensuring `(module ...)` and `(import ...)` never appear nested inside expressions or
/// definitions.
pub fn xa_mod_chk_expr_loop(stk: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if pairp(e).is_none() {
            xa_mod_chk_expr_loop(rem)
        } else {
            let hd = head(e);
            let args = tail(e);
            if symbolp(hd).is_none() {
                xa_mod_chk_expr_loop(xa_mod_push_pairs(e, rem))
            } else {
                let __xar_case_k = hd;
                if __xar_case_k == sym("quote") {
                    xa_mod_chk_expr_loop(rem)
                } else if __xar_case_k == sym("quasiquote") {
                    xa_mod_chk_expr_loop(xa_chk_push_qq_unq_raw((if pairp(args) { vec![cons(head(args), 0)] } else { None }), rem))
                } else if __xar_case_k == sym("defmacro") {
                    let mbody = (if (pairp(args) && pairp(tail(args))) { tail(tail(args)) } else { None });
                    xa_mod_chk_expr_loop(xa_mod_push_pairs(mbody, rem))
                } else if __xar_case_k == sym("module") {
                    panic!("{}", "Module error: module must be at top level");
                } else if __xar_case_k == sym("import") {
                    panic!("{}", "Module error: (import ...) is only allowed at top level or inside (module ...)");
                } else if __xar_case_k == sym("defun") || __xar_case_k == sym("defun-local") || __xar_case_k == sym("def") || __xar_case_k == sym("def-") {
                    if (pairp(args) && pairp(tail(args))) {
                        xa_mod_chk_expr_loop(xa_mod_push_param_preds(nth(1, args), xa_mod_push_pairs(tail(tail(args)), rem)))
                    } else {
                        xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))
                    }
                } else if __xar_case_k == sym("struct") || __xar_case_k == sym("defstruct") || __xar_case_k == sym("data") || __xar_case_k == sym("type") {
                    xa_mod_chk_expr_loop(rem)
                } else if __xar_case_k == sym("let") || __xar_case_k == sym("let*") || __xar_case_k == sym("par-let") {
                    if pairp(args) {
                        xa_mod_chk_expr_loop(xa_mod_push_pairs(tail(args), xa_push_mc_rhss_safe(head(args), rem)))
                    } else {
                        xa_mod_chk_expr_loop(rem)
                    }
                } else if __xar_case_k == sym("lambda") {
                    if pairp(args) {
                        xa_mod_chk_expr_loop(xa_mod_push_pairs(nth(4, xa_parse_lambda_hdr(args)), rem))
                    } else {
                        xa_mod_chk_expr_loop(rem)
                    }
                } else if __xar_case_k == sym("mv-let") || __xar_case_k == sym("bind") {
                    if (pairp(args) && pairp(tail(args))) {
                        xa_mod_chk_expr_loop(cons(nth(1, args), xa_mod_push_pairs(tail(tail(args)), rem)))
                    } else {
                        xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))
                    }
                } else if __xar_case_k == sym("match") || __xar_case_k == sym("case") {
                    if pairp(args) {
                        xa_mod_chk_expr_loop(cons(head(args), xa_mod_push_clause_bodies(tail(args), rem)))
                    } else {
                        xa_mod_chk_expr_loop(rem)
                    }
                } else if __xar_case_k == sym("recv-match") {
                    xa_mod_chk_expr_loop(xa_mod_push_clause_bodies(args, rem))
                } else {
                    let raw = hd.to_string();
                    let n = raw.len();
                    if ((n > 0) && (!(al_at(raw, 0) == 95)) && (xa_str_has_upper_p(raw, 0, n)).is_none()) {
                        xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))
                    } else {
                        xa_mod_chk_expr_slow(string_downcase(raw), args, rem)
                    }
                }
            }
        }
    }
}

/// Pushes non-`import` forms of a top-level `module` body onto the nested-module/import check stack.
pub fn xa_mod_chk_modbody(body: Val, stk: Val) -> Val {
    if body.is_none() {
        stk
    } else {
        let f = head(body);
        let ns = if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "import")) {
            stk
        } else {
            cons(f, stk)
        };
        xa_mod_chk_modbody(tail(body), ns)
    }
}

/// Pushes top-level forms (unwrapping top-level `module` bodies and allowing top-level `import`) for nesting validation.
pub fn xa_mod_chk_top_push(forms: Val, stk: Val) -> Val {
    if forms.is_none() {
        stk
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "module") {
                xa_mod_chk_top_push(tail(forms), xa_mod_chk_modbody(tail(tail(f)), stk))
            } else if (hn == "import") {
                xa_mod_chk_top_push(tail(forms), stk)
            } else {
                xa_mod_chk_top_push(tail(forms), cons(f, stk))
            }
        } else {
            xa_mod_chk_top_push(tail(forms), cons(f, stk))
        }
    }
}

/// Preflight gate rejecting misplaced `(module ...)` or `(import ...)` forms anywhere outside top level.
pub fn xa_mod_chk_nested_modimp(forms: Val) -> Val {
    xa_mod_chk_expr_loop(xa_mod_chk_top_push(forms, None))
}

/// Extracts the owning module name before the final `/` of a qualified function name (or nil if top-level).
pub fn xa_mod_priv_of_fn(fnm: Val) -> Val {
    let low = string_downcase(fnm);
    let sl = xa_mod_last_slash(low, 0, -1);
    if (sl < 0) {
        None
    } else {
        (&low[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Walks quoted/quasiquoted data to ensure macro expansions cannot smuggle private `mod/sym` references across modules.
pub fn xa_mod_chk_priv_quote(stk: Val, privmap: Val, ownmod: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let stk0 = (if pairp(stk) { stk } else { vec![stk] });
        let q = head(stk0);
        let rem = tail(stk0);
        if symbolp(q) {
            let _ok = xa_mod_priv_fail(string_downcase(q.to_string()), privmap, ownmod);
            xa_mod_chk_priv_quote(rem, privmap, ownmod)
        } else if pairp(q) {
            xa_mod_chk_priv_quote(cons(head(q), cons(tail(q), rem)), privmap, ownmod)
        } else {
            xa_mod_chk_priv_quote(rem, privmap, ownmod)
        }
    }
}

/// Collects type expressions from typed `(var Type ...)` parameter or `bind`/`mv-let` binder entries.
pub fn xa_mod_push_param_types(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        acc
    } else {
        let p = head(ps);
        xa_mod_push_param_types(tail(ps), (if (pairp(p) && pairp(tail(p))) { cons(nth(1, p), acc) } else { acc }))
    }
}

/// Collects type expressions from typed `((var Type) init)` bindings in `let`/`let*`/`par-let`.
pub fn xa_mod_push_let_lhs_types(bnds: Val, acc: Val) -> Val {
    if pairp(bnds).is_none() {
        acc
    } else {
        let b = head(bnds);
        xa_mod_push_let_lhs_types(tail(bnds), if (pairp(b) && pairp(head(b)) && pairp(tail(head(b)))) {
            cons(nth(1, head(b)), acc)
        } else {
            acc
        })
    }
}

/// Explicit-stack post-expansion privacy enforcer ensuring no code outside a module references its non-exported symbols
/// (checking inline `let`/`lambda`/`bind` type annotations too when `chk-types-p` is non-nil; a dotted tail such as an
/// improper field spec is walked as one more element, leaving its diagnostic to the validators).
pub fn xa_mod_chk_priv_loop_ex(stk: Val, privmap: Val, ownmod: Val, chk_types_p: Val) -> Val {
    if (privmap.is_none() || stk.is_none()) {
        true
    } else {
        let stk0 = (if pairp(stk) { stk } else { vec![stk] });
        let e = head(stk0);
        let rem = tail(stk0);
        if symbolp(e) {
            let _ok = xa_mod_priv_fail(string_downcase(e.to_string()), privmap, ownmod);
            xa_mod_chk_priv_loop_ex(rem, privmap, ownmod, chk_types_p)
        } else if pairp(e).is_none() {
            xa_mod_chk_priv_loop_ex(rem, privmap, ownmod, chk_types_p)
        } else {
            let hd = head(e);
            let args = tail(e);
            if symbolp(hd) {
                let hn = string_downcase(hd.to_string());
                if ((hn == "__xa_vec_lit") || (hn == "quote") || (hn == "quasiquote")) {
                    let _qok = xa_mod_chk_priv_quote(args, privmap, ownmod);
                    xa_mod_chk_priv_loop_ex(rem, privmap, ownmod, chk_types_p)
                } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
                    let _tok = if (al_truthy(&(chk_types_p)) && pairp(args)) {
                        xa_mod_chk_priv_quote(xa_mod_push_let_lhs_types(head(args), None), privmap, ownmod)
                    } else {
                        true
                    };
                    xa_mod_chk_priv_loop_ex(xa_rev_prepend_safe(tail(args), xa_push_mc_rhss_safe(head(args), rem)), privmap, ownmod, chk_types_p)
                } else if (hn == "lambda") {
                    let lh = xa_parse_lambda_hdr(args);
                    let _tok = if al_truthy(&(chk_types_p)) {
                        {
                            let ts0 = xa_mod_push_param_types(nth(0, lh), None);
                            let ts1 = (if al_truthy(&(nth(2, lh))) { cons(nth(3, lh), ts0) } else { ts0 });
                            xa_mod_chk_priv_quote(ts1, privmap, ownmod)
                        }
                    } else {
                        true
                    };
                    xa_mod_chk_priv_loop_ex(xa_rev_prepend_safe(nth(4, lh), rem), privmap, ownmod, chk_types_p)
                } else if ((hn == "mv-let") || (hn == "bind")) {
                    let _tok = if (al_truthy(&(chk_types_p)) && pairp(args)) {
                        xa_mod_chk_priv_quote(xa_mod_push_param_types(head(args), None), privmap, ownmod)
                    } else {
                        true
                    };
                    xa_mod_chk_priv_loop_ex(cons(nth(1, args), xa_rev_prepend_safe(tail(tail(args)), rem)), privmap, ownmod, chk_types_p)
                } else if (hn == "case") {
                    xa_mod_chk_priv_loop_ex(cons(head(args), xa_mod_push_clause_bodies(tail(args), rem)), privmap, ownmod, chk_types_p)
                } else if (hn == "__xa_setq") {
                    xa_mod_chk_priv_loop_ex(cons(head(args), cons(nth(1, args), rem)), privmap, ownmod, chk_types_p)
                } else {
                    xa_mod_chk_priv_loop_ex(cons(hd, xa_rev_prepend_safe(args, rem)), privmap, ownmod, chk_types_p)
                }
            } else {
                xa_mod_chk_priv_loop_ex(cons(hd, xa_rev_prepend_safe(args, rem)), privmap, ownmod, chk_types_p)
            }
        }
    }
}

/// Wrapper for `xa-mod-chk-priv-loop-ex` with type-annotation privacy enforcement enabled.
pub fn xa_mod_chk_priv_loop(stk: Val, privmap: Val, ownmod: Val) -> Val {
    xa_mod_chk_priv_loop_ex(stk, privmap, ownmod, true)
}

/// Rejects top-level `(export ...)` declarations that try to re-export a private module-qualified symbol (impl helpers
/// and specializations included, through `xa-mod-priv-hit`).
pub fn xa_mod_chk_export_priv(syms: Val, privmap: Val) -> Val {
    if syms.is_none() {
        true
    } else {
        let s = head(syms);
        let _ok = if symbolp(s) {
            {
                let low = string_downcase(s.to_string());
                if (!(xa_mod_priv_hit(low, privmap)).is_none()) {
                    panic!("{}", concat("Module error: cannot export private module symbol ", s.to_string()));
                } else {
                    true
                }
            }
        } else {
            true
        };
        xa_mod_chk_export_priv(tail(syms), privmap)
    }
}

/// Enforces module privacy across a `defun`'s parameter types/predicates, return type/refinement, and body under `ownmod`.
pub fn xa_mod_chk_defun_priv_in_ex(f: Val, privmap: Val, ownmod: Val, chk_types_p: Val) -> Val {
    let fntps = if pairp(nth(1, f)) {
        xa_str_list_to_avl(nth(2, xa_parse_fn_hdr(nth(1, f), "Function error")), None)
    } else {
        None
    };
    let s0 = xa_mod_push_param_preds(nth(2, f), None);
    let sig = xa_split_defun_sig(tail(tail(tail(f))));
    let sp = if al_truthy(&(head(sig))) {
        xa_split_ret_refinement_tp(nth(1, sig), None, None, fntps)
    } else {
        cons(None, None)
    };
    let _tok = if al_truthy(&(chk_types_p)) {
        {
            let ts0 = xa_mod_push_param_types(nth(2, f), None);
            let ts1 = (if (al_truthy(&(head(sig))) && (!head(sp).is_none())) { cons(head(sp), ts0) } else { ts0 });
            xa_mod_chk_priv_quote(ts1, privmap, ownmod)
        }
    } else {
        true
    };
    let s1 = (if (!tail(sp).is_none()) { cons(tail(sp), s0) } else { s0 });
    let s2 = xa_rev_prepend_safe(nth(4, sig), s1);
    xa_mod_chk_priv_loop_ex(s2, privmap, ownmod, chk_types_p)
}

/// Wrapper for `xa-mod-chk-defun-priv-in-ex` with type-annotation privacy enforcement enabled.
pub fn xa_mod_chk_defun_priv_in(f: Val, privmap: Val, ownmod: Val) -> Val {
    xa_mod_chk_defun_priv_in_ex(f, privmap, ownmod, true)
}

/// Scans expanded forms for `__xa_mod_priv_meta` and `__xa_mod_top` markers to recover `privmap` and `authcounts`.
pub fn xa_mod_find_privmeta(forms: Val, hasmeta: Val, privmap: Val, hasauth: Val, authcounts: Val) -> Val {
    if forms.is_none() {
        vec![hasmeta, privmap, hasauth, authcounts]
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "__xa_mod_priv_meta") {
                let npm = (if privmap.is_none() { nth(1, f) } else { privmap });
                let nha = (if al_truthy(&(hasauth)) { hasauth } else { pairp(tail(tail(f))) });
                let nac = (if (authcounts.is_none() && pairp(tail(tail(f)))) { nth(2, f) } else { authcounts });
                xa_mod_find_privmeta(tail(forms), true, npm, nha, nac)
            } else if (hn == "__xa_mod_top") {
                xa_mod_find_privmeta(tail(forms), true, privmap, hasauth, authcounts)
            } else {
                xa_mod_find_privmeta(tail(forms), hasmeta, privmap, hasauth, authcounts)
            }
        } else {
            xa_mod_find_privmeta(tail(forms), hasmeta, privmap, hasauth, authcounts)
        }
    }
}

/// Rejects definitions emitted inside `__xa_mod_top` whose names contain `/` (forged cross-module definitions).
pub fn xa_mod_chk_mtop_inner_def(inner: Val) -> Val {
    if (pairp(inner) && symbolp(head(inner)) && pairp(tail(inner))) {
        let hn = string_downcase(head(inner).to_string());
        if ((hn == "defun") ||
            (hn == "defun-local") ||
            (hn == "def") ||
            (hn == "def-") ||
            (hn == "defmacro")) {
            let fn0 = xa_def_hdr_name(nth(1, inner));
            if (!fn0.is_none()) {
                xa_mod_check_no_slash_sym(fn0, hn)
            } else {
                true
            }
        } else if ((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) {
            let hinfo = xa_parse_type_hdr(nth(1, inner), (if (hn == "data") { "Data error" } else { (if (hn == "type") { "Type error" } else { "Struct error" }) }));
            let tname = nth(0, hinfo);
            if (string_find(tname, "/", 0) >= 0) {
                panic!("{}", concat("Module error: identifier cannot contain '/': ", tname));
            } else {
                true
            }
        } else {
            true
        }
    } else {
        true
    }
}

/// Reports whether `nm` is a generated XAO prelude-mangled name `__xam_p<digits>_...`, whose embedded `/` is
/// internal mangling rather than a module qualifier.
pub fn xa_mod_xam_mangled_p(nm: Val) -> Val {
    if (nm.len() >= 8) {
        if ((&nm[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_p") {
            {
                let c = al_at(nm, 7);
                ((c >= 48) && (c <= 57))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Owning module of a definition the enforcement pass walks: the module prefix of a `mod/name` definition, or,
/// for an impl helper the trait lowering generated under the shared global naming contract, the module whose
/// `(impl ...)` wrote it, recorded by Pass B under `__xat_own:<helper>`.
pub fn xa_mod_own_of_def(lowfn: Val, hassl: Val, privmap: Val) -> Val {
    if al_truthy(&(hassl)) {
        xa_mod_priv_of_fn(lowfn)
    } else {
        let hit = if al_truthy(&(xa_tr_impl_helper_p(lowfn))) {
            xa_avl_get(concat("__xat_own:", lowfn), privmap)
        } else {
            None
        };
        if hit.is_none() {
            None
        } else {
            tail(hit)
        }
    }
}

/// Tests whether a name is one of the `__xat_impl_` helpers the trait lowering owns.
pub fn xa_tr_impl_helper_p(nm: Val) -> Val {
    (
        stringp(nm) &&
        (
            (nm.len() >= 11) &&
            ((&nm[0..11] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xat_impl_")
        )
    )
}

/// Module that wrote one surface `(trait ...)` or `(impl ...)` block, read from the names module flattening
/// qualified: a trait declares itself under its module, and an impl defines its methods under the module that
/// wrote it, whichever module declared the trait. A top-level declaration is owned by no module.
pub fn xa_mod_decl_own(f: Val) -> Val {
    let hn = string_downcase(head(f).to_string());
    if (hn == "trait") {
        let hdr = (if pairp(tail(f)) { nth(1, f) } else { None });
        if (pairp(hdr) && symbolp(head(hdr))) {
            xa_tr_name_mod(string_downcase(head(hdr).to_string()))
        } else {
            None
        }
    } else {
        xa_tr_impl_owner(f)
    }
}

/// Post-expansion module security pass stripping `__xa_mod_*` wrappers, enforcing privacy, and verifying
/// authorized `/` defs (`chk-types-p` enables type-annotation privacy checks before type-alias expansion).
pub fn xa_mod_enforce_loop(forms: Val, privmap: Val, hasauth: Val, authcounts: Val, chk_types_p: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "__xa_mod_priv_meta") {
                xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, acc)
            } else if (hn == "__xa_type_meta") {
                xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
            } else if (hn == "__xa_mod_top") {
                let ownmod = nth(1, f);
                let inner = nth(2, f);
                let _ns = xa_mod_chk_mtop_inner_def(inner);
                let _ok = xa_mod_chk_priv_loop_ex(vec![inner], privmap, ownmod, chk_types_p);
                xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(inner, acc))
            } else if ((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) {
                let fn0 = (if pairp(tail(f)) { xa_def_hdr_name(nth(1, f)) } else { None });
                if ((!fn0.is_none()) && pairp(tail(tail(f)))) {
                    let lowfn = string_downcase(fn0.to_string());
                    let is_xamp = xa_mod_xam_mangled_p(lowfn);
                    let hassl = ((!al_truthy(&(is_xamp))) && (string_find(lowfn, "/", 0) >= 0));
                    let cr = if (al_truthy(&(hassl)) && al_truthy(&(hasauth))) {
                        xa_mod_ac_consume(concat("fn:", lowfn), authcounts)
                    } else {
                        cons(true, authcounts)
                    };
                    let _auth = if head(cr).is_none() {
                        panic!("{}", concat("Module error: identifier cannot contain '/': ", fn0.to_string()))
                    } else {
                        true
                    };
                    let ownmod = xa_mod_own_of_def(lowfn, hassl, privmap);
                    let _ok = xa_mod_chk_defun_priv_in_ex(f, privmap, ownmod, chk_types_p);
                    let nf = if (((hn == "defun") || (hn == "def")) && (!(xa_mod_priv_hit(lowfn, privmap)).is_none())) {
                        cons(sym("defun-local"), tail(f))
                    } else {
                        f
                    };
                    xa_mod_enforce_loop(tail(forms), privmap, hasauth, tail(cr), chk_types_p, cons(nf, acc))
                } else {
                    let _ok = xa_mod_chk_priv_loop_ex(vec![f], privmap, None, chk_types_p);
                    xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
                }
            } else if (hn == "defmacro") {
                if (pairp(tail(f)) && symbolp(nth(1, f))) {
                    let lowfn = string_downcase((nth(1, f)).to_string());
                    let is_xamp = xa_mod_xam_mangled_p(lowfn);
                    let hassl = ((!al_truthy(&(is_xamp))) && (string_find(lowfn, "/", 0) >= 0));
                    let cr = if (al_truthy(&(hassl)) && al_truthy(&(hasauth))) {
                        xa_mod_ac_consume(concat("mac:", lowfn), authcounts)
                    } else {
                        cons(true, authcounts)
                    };
                    let _auth = if head(cr).is_none() {
                        panic!("{}", concat("Module error: identifier cannot contain '/': ", (nth(1, f)).to_string()))
                    } else {
                        true
                    };
                    let ownmod = (if al_truthy(&(hassl)) { xa_mod_priv_of_fn(lowfn) } else { None });
                    let _ok = xa_mod_chk_priv_loop_ex(tail(tail(tail(f))), privmap, ownmod, chk_types_p);
                    xa_mod_enforce_loop(tail(forms), privmap, hasauth, tail(cr), chk_types_p, cons(f, acc))
                } else {
                    let _ok = xa_mod_chk_priv_loop_ex(vec![f], privmap, None, chk_types_p);
                    xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
                }
            } else if ((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) {
                if pairp(tail(f)) {
                    let hinfo = xa_parse_type_hdr(nth(1, f), (if (hn == "data") { "Data error" } else { (if (hn == "type") { "Type error" } else { "Struct error" }) }));
                    let tname = nth(0, hinfo);
                    let hassl = (string_find(tname, "/", 0) >= 0);
                    let cr = if (al_truthy(&(hassl)) && al_truthy(&(hasauth))) {
                        xa_mod_ac_consume(concat("typ:", tname), authcounts)
                    } else {
                        cons(true, authcounts)
                    };
                    let _auth = if head(cr).is_none() {
                        panic!("{}", concat("Module error: identifier cannot contain '/': ", tname))
                    } else {
                        true
                    };
                    let ownmod = (if al_truthy(&(hassl)) { xa_mod_priv_of_fn(tname) } else { None });
                    let _ok = xa_mod_chk_priv_loop_ex(tail(tail(f)), privmap, ownmod, chk_types_p);
                    xa_mod_enforce_loop(tail(forms), privmap, hasauth, tail(cr), chk_types_p, cons(f, acc))
                } else {
                    let _ok = xa_mod_chk_priv_loop_ex(vec![f], privmap, None, chk_types_p);
                    xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
                }
            } else if (hn == "export") {
                let _ok = xa_mod_chk_export_priv(tail(f), privmap);
                xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
            } else if ((hn == "trait") || (hn == "impl")) {
                let _ok = xa_mod_chk_priv_loop_ex(vec![f], privmap, xa_mod_decl_own(f), chk_types_p);
                xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
            } else if ((hn == "__xa_struct_meta") || (hn == "__xa_data_meta")) {
                if (al_truthy(&(hasauth)) && pairp(tail(f)) && stringp(nth(1, f))) {
                    let tname = nth(1, f);
                    if (string_find(tname, "/", 0) >= 0) {
                        let cr = xa_mod_ac_consume(concat("typ:", tname), authcounts);
                        let _auth = if head(cr).is_none() {
                            panic!("{}", concat("Module error: identifier cannot contain '/': ", tname))
                        } else {
                            true
                        };
                        let ehit = xa_avl_get(concat("exp:", tname), tail(cr));
                        let ac2 = (if ehit.is_none() { tail(cr) } else { xa_mod_ac_inc_list(tail(ehit), tail(cr)) });
                        xa_mod_enforce_loop(tail(forms), privmap, hasauth, ac2, chk_types_p, cons(f, acc))
                    } else {
                        xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
                    }
                } else {
                    xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
                }
            } else {
                let _ok = xa_mod_chk_priv_loop_ex(vec![f], privmap, None, chk_types_p);
                xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
            }
        } else {
            let _ok = xa_mod_chk_priv_loop_ex(vec![f], privmap, None, chk_types_p);
            xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
        }
    }
}

/// Entry point running post-expansion module privacy and authorization enforcement with explicit `chk-types-p`.
pub fn xa_mod_enforce_privs_opts(forms: Val, chk_types_p: Val) -> Val {
    let mr = xa_mod_find_privmeta(forms, None, None, None, None);
    if (nth(0, mr)).is_none() {
        forms
    } else {
        xa_mod_enforce_loop(forms, nth(1, mr), nth(2, mr), nth(3, mr), chk_types_p, None)
    }
}

/// Non-stripping pre-pass checking module privacy and `authcounts` before alias expansion or between macro waves.
pub fn xa_mod_chk_privs_pre(forms: Val) -> Val {
    let mr = xa_mod_find_privmeta(forms, None, None, None, None);
    if (nth(0, mr)).is_none() {
        true
    } else {
        let _ok = xa_mod_enforce_loop(forms, nth(1, mr), nth(2, mr), nth(3, mr), true, None);
        true
    }
}

/// Entry point running post-expansion module privacy and authorization enforcement whenever module metadata is present.
pub fn xa_mod_enforce_privs(forms: Val) -> Val {
    xa_mod_enforce_privs_opts(forms, true)
}

/// Extracts the function name symbol from either a plain symbol or a generic `(name tp1 ...)` header.
pub fn xa_def_hdr_name(hdr: Val) -> Val {
    if symbolp(hdr) {
        hdr
    } else if (pairp(hdr) && symbolp(head(hdr))) {
        head(hdr)
    } else {
        None
    }
}

/// Fast-path scan checking whether top-level forms or XIF metas contain any `(type ...)` alias definitions.
pub fn xa_ta_has_alias_p(forms: Val, ifm: Val) -> Val {
    if pairp(forms) {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "type")) {
            true
        } else {
            xa_ta_has_alias_p(tail(forms), ifm)
        }
    } else if pairp(ifm) {
        let m = head(ifm);
        if (pairp(m) && symbolp(head(m)) && (string_downcase(head(m).to_string()) == "__xa_type_meta")) {
            true
        } else {
            xa_ta_has_alias_p(None, tail(ifm))
        }
    } else {
        None
    }
}

/// Collects lowercased `struct`/`defstruct`/`data` and XIF meta type names with arities to detect alias collisions.
pub fn xa_ta_collect_sd_loop(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "struct") || (hn == "defstruct") || (hn == "data")) {
                let hinfo = xa_parse_type_hdr(nth(1, f), (if (hn == "data") { "Data error" } else { "Struct error" }));
                xa_ta_collect_sd_loop(tail(forms), xa_avl_put(nth(0, hinfo), nth(1, hinfo), acc))
            } else if ((hn == "__xa_struct_meta") || (hn == "__xa_data_meta")) {
                let nt = (if (pairp(tail(tail(tail(tail(f))))) && numberp(nth(4, f))) { nth(4, f) } else { 0 });
                xa_ta_collect_sd_loop(tail(forms), xa_avl_put(nth(1, f), nt, acc))
            } else {
                xa_ta_collect_sd_loop(tail(forms), acc)
            }
        } else {
            xa_ta_collect_sd_loop(tail(forms), acc)
        }
    }
}

/// Validates that a `__xa_type_meta` type-parameter list is a proper list of distinct non-reserved strings.
/// An `!e` entry is an EFFECT parameter and is accepted under the same rules a `(type (Handler !e) ...)`
/// header parses, so a cross-unit effect-parameterized alias survives XIF/XAO interface validation.
pub fn xa_ta_valid_tparams_p(tps: Val, seen: Val) -> Val {
    if tps.is_none() {
        true
    } else if pairp(tps).is_none() {
        None
    } else {
        let p = head(tps);
        if stringp(p).is_none() {
            None
        } else {
            let low = string_downcase(p);
            if ((p.len() == 0) || (string_find(p, "/", 0) >= 0)) {
                None
            } else if (al_at(p, 0) == 33) {
                let en = if (low.len() > 1) {
                    (&low[1..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    ""
                };
                if ((en.len() == 0) ||
                    (en == "pure") ||
                    al_truthy(&(xa_cap_name_valid_p(en))) ||
                    al_truthy(&(xa_type_fbip_base_p(en))) ||
                    (!(xa_sb_has_p(low, seen)).is_none())) {
                    None
                } else {
                    xa_ta_valid_tparams_p(tail(tps), xa_avl_put(low, true, seen))
                }
            } else if al_truthy(&(xa_prim_type_name_p(low))) {
                None
            } else if (!(xa_sb_has_p(low, seen)).is_none()) {
                None
            } else {
                xa_ta_valid_tparams_p(tail(tps), xa_avl_put(low, true, seen))
            }
        }
    }
}

/// Validates the shape and invariants of an `(__xa_type_meta name arity tparams target)` XIF record.
pub fn xa_ta_valid_meta_p(m: Val) -> Val {
    if pairp(m) {
        if al_truthy(&(xa_proper_list_p(m))) {
            if (xa_list_len(m) == 5) {
                if symbolp(head(m)) {
                    if (string_downcase(head(m).to_string()) == "__xa_type_meta") {
                        {
                            let nm = nth(1, m);
                            let ar = nth(2, m);
                            let tps = nth(3, m);
                            if stringp(nm) {
                                if (nm.len() > 0) {
                                    if (!(al_at(nm, 0) == 33)) {
                                        if xa_builtin_type_name_p(string_downcase(nm)).is_none() {
                                            if numberp(ar) {
                                                if al_truthy(&(xa_fixnum_fits(ar))) {
                                                    if (ar >= 0) {
                                                        (if al_truthy(&(xa_ta_valid_tparams_p(tps, None))) { (xa_list_len(tps) == ar) } else { None })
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
                                    }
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Seeds the type-alias table from sibling-module `(__xa_type_meta name arity tparams target)` XIF records,
/// rejecting malformed records, builtin hijacks, and struct/data collisions.
pub fn xa_ta_seed_metas(ifm: Val, sdmap: Val, tamap: Val) -> Val {
    if ifm.is_none() {
        tamap
    } else {
        let m = head(ifm);
        if (pairp(m) && symbolp(head(m)) && (string_downcase(head(m).to_string()) == "__xa_type_meta")) {
            if xa_ta_valid_meta_p(m).is_none() {
                panic!("{}", "Type error: malformed __xa_type_meta record");
            } else {
                let nm = string_downcase(nth(1, m));
                let ent = vec![nth(2, m), nth(3, m), nth(4, m)];
                let prev = xa_avl_get(nm, tamap);
                if (!(xa_sb_has_p(nm, sdmap)).is_none()) {
                    panic!("{}", concat("Type error: type alias ", concat(nm, " conflicts with struct/data definition")));
                } else if ((!prev.is_none()) && (!(tail(prev) == ent))) {
                    panic!("{}", concat("Type error: duplicate type alias ", nm));
                } else {
                    xa_ta_seed_metas(tail(ifm), sdmap, xa_avl_put(nm, ent, tamap))
                }
            }
        } else {
            xa_ta_seed_metas(tail(ifm), sdmap, tamap)
        }
    }
}

/// Collects and validates top-level `(type hdr target)` definitions, rejecting builtins, duplicates, and struct/data collisions.
pub fn xa_ta_collect_aliases(forms: Val, sdmap: Val, tamap: Val, order: Val) -> Val {
    if forms.is_none() {
        cons(tamap, reverse(order))
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "type")) {
            if (xa_proper_list_p(f).is_none() || (!(xa_list_len(f) == 3))) {
                panic!("{}", "Type error: expected (type Name Target)");
            } else {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Type error");
                let tname = nth(0, hinfo);
                let ar = nth(1, hinfo);
                let tps = nth(2, hinfo);
                let tgt = nth(2, f);
                let _effok = xa_validate_tdecl_effs(vec![tgt], xa_hdr_effparams_only(tps, None));
                if ((tname.len() == 0) || (al_at(tname, 0) == 33)) {
                    panic!("{}", concat("Type error: invalid type alias name ", tname));
                } else if al_truthy(&(xa_builtin_type_name_p(tname))) {
                    panic!("{}", concat("Type error: cannot redefine builtin type ", tname));
                } else if (!(xa_sb_has_p(tname, tamap)).is_none()) {
                    panic!("{}", concat("Type error: duplicate type alias ", tname));
                } else if (!(xa_sb_has_p(tname, sdmap)).is_none()) {
                    panic!("{}", concat("Type error: type alias ", concat(tname, " conflicts with struct/data definition")));
                } else {
                    xa_ta_collect_aliases(tail(forms), sdmap, xa_avl_put(tname, vec![ar, tps, tgt], tamap), cons(tname, order))
                }
            }
        } else {
            xa_ta_collect_aliases(tail(forms), sdmap, tamap, order)
        }
    }
}

/// Builds an identity substitution map for enclosing generic type parameters so they shadow top-level type aliases.
pub fn xa_ta_tpset_submap(tps: Val, acc: Val) -> Val {
    if tps.is_none() {
        acc
    } else {
        xa_ta_tpset_submap(tail(tps), xa_avl_put(head(tps), string_to_symbol(head(tps)), acc))
    }
}

/// Zips formal type-alias parameters with already-expanded argument types into a fresh capture-avoiding substitution map.
pub fn xa_ta_bind_submap(tps: Val, vals: Val, acc: Val) -> Val {
    if (tps.is_none() || vals.is_none()) {
        acc
    } else {
        xa_ta_bind_submap(tail(tps), tail(vals), xa_avl_put(head(tps), head(vals), acc))
    }
}

/// Resolves one `!e` token of an alias body against the substitution map, returning the effect argument the
/// instantiation bound to it, or the token unchanged when the alias does not parameterize it.
pub fn xa_ta_sub_eff_tok(x: Val, submap: Val) -> Val {
    if symbolp(x).is_none() {
        x
    } else {
        let hit = xa_avl_get(string_downcase(x.to_string()), submap);
        if hit.is_none() {
            x
        } else {
            tail(hit)
        }
    }
}

/// Substitutes effect arguments into every item of an `(!c1 !e ...)` effect list, splicing a list-valued
/// argument in place and dropping `!pure` (the empty effect), which may not appear inside an effect list.
pub fn xa_ta_sub_eff_list(xs: Val, submap: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        reverse(acc)
    } else {
        let v = xa_ta_sub_eff_tok(head(xs), submap);
        if v.is_none() {
            xa_ta_sub_eff_list(tail(xs), submap, acc)
        } else if (symbolp(v) && (string_downcase(v.to_string()) == "!pure")) {
            xa_ta_sub_eff_list(tail(xs), submap, acc)
        } else if (pairp(v) && al_truthy(&(xa_proper_list_p(v)))) {
            xa_ta_sub_eff_list(tail(xs), submap, xa_rev_prepend(v, acc))
        } else {
            xa_ta_sub_eff_list(tail(xs), submap, cons(v, acc))
        }
    }
}

/// Substitutes the instantiated effect arguments into the `eff` slot of a `(fn (A ...) R eff)` inside a type
/// alias body, so `(type (Handler !e) (fn (i64) i64 !e))` expands to `(fn (i64) i64 !pure)` at `(Handler !pure)`
/// and to `(fn (i64) i64 !io)` at `(Handler !io)`. Without it the alias leaves an out-of-scope `!e` behind,
/// which both rejects legitimate parameters and silently casts an effectful callback to a pure one.
pub fn xa_ta_sub_eff(eff: Val, submap: Val) -> Val {
    if submap.is_none() {
        eff
    } else {
        let r = (if symbolp(eff) { xa_ta_sub_eff_tok(eff, submap) } else { (if (pairp(eff) && al_truthy(&(xa_proper_list_p(eff)))) { {
            let l = xa_ta_sub_eff_list(eff, submap, None);
            if l.is_none() {
                sym("!pure")
            } else {
                l
            }
        } } else { eff }) });
        if al_truthy(&(xa_fn_eff_syntax_p(r))) {
            r
        } else {
            panic!("{}", "Type error: a type alias effect parameter needs an effect argument");
        }
    }
}

/// Explicit-stack type-alias expander enforcing arity, capture-avoiding substitution (wrapping bare 0-arity
/// struct/data names inside alias bodies as `(struct Name)`), cycle detection, and a work bound: `steps0` starts at
/// minus the budget and every visited node (plus every alias application) counts one step until it passes 0.
pub fn xa_ta_exp_eval(texpr: Val, submap: Val, vis: Val, sdmap: Val, tamap: Val, kstk: Val, steps0: Val) -> Val {
    let steps = (steps0 + 1);
    xa_ta_exp_eval_at(texpr, submap, vis, sdmap, tamap, kstk, steps)
}

/// Dispatch body of `xa-ta-exp-eval` for one node once its visit has been charged to `steps`.
pub fn xa_ta_exp_eval_at(texpr: Val, submap: Val, vis: Val, sdmap: Val, tamap: Val, kstk: Val, steps: Val) -> Val {
    if (steps > 0) {
        panic!("{}", "Type error: type alias expansion limit exceeded");
    } else if symbolp(texpr) {
        let low = string_downcase(texpr.to_string());
        let shit = xa_avl_get(low, submap);
        if (!shit.is_none()) {
            xa_ta_exp_cont(tail(shit), sdmap, tamap, kstk, steps)
        } else {
            let ent = xa_sb_get_val(low, tamap);
            if ent.is_none() {
                let arity = (if al_truthy(&(vis)) { xa_sb_get_val(low, sdmap) } else { None });
                if (arity == 0) {
                    xa_ta_exp_cont(vec![sym("struct"), texpr], sdmap, tamap, kstk, steps)
                } else {
                    xa_ta_exp_cont(texpr, sdmap, tamap, kstk, steps)
                }
            } else {
                let ar = head(ent);
                let tgt = nth(2, ent);
                if (ar > 0) {
                    panic!("{}", concat("Type error: Type alias ", concat(low, concat(" expects ", concat(ar.to_string(), (if (ar == 1) { " type argument, got 0" } else { " type arguments, got 0" }))))));
                } else if (!(xa_sb_has_p(low, vis)).is_none()) {
                    panic!("{}", concat("Type error: cyclic type alias ", low));
                } else {
                    xa_ta_exp_eval(tgt, None, xa_avl_put(low, true, vis), sdmap, tamap, kstk, (steps + 1))
                }
            }
        }
    } else if (pairp(texpr) && al_truthy(&(xa_proper_list_p(texpr))) && symbolp(head(texpr))) {
        let hd = head(texpr);
        let hs = string_downcase(hd.to_string());
        let args = tail(texpr);
        if (hs == "struct") {
            xa_ta_exp_cont(texpr, sdmap, tamap, kstk, steps)
        } else if (hs == "fn") {
            let alen = xa_list_len(args);
            if (((alen == 2) || (alen == 3)) && al_truthy(&(xa_proper_list_p(head(args))))) {
                let fps = head(args);
                let fret = nth(1, args);
                let haseff = (alen == 3);
                let feff = (if (alen == 3) { xa_ta_sub_eff(nth(2, args), submap) } else { None });
                if fps.is_none() {
                    xa_ta_exp_eval(fret, submap, vis, sdmap, tamap, cons(vec![2, hd, None, haseff, feff], kstk), steps)
                } else {
                    xa_ta_exp_eval(head(fps), submap, vis, sdmap, tamap, cons(vec![1, hd, None, tail(fps), fret, submap, vis, haseff, feff], kstk), steps)
                }
            } else {
                xa_ta_exp_cont(texpr, sdmap, tamap, kstk, steps)
            }
        } else {
            let ent = xa_sb_get_val(hs, tamap);
            if al_truthy(&(ent)) {
                let ar = head(ent);
                let tps = nth(1, ent);
                let tgt = nth(2, ent);
                let got = xa_list_len(args);
                if (!(ar == got)) {
                    panic!("{}", concat("Type error: Type alias ", concat(hs, concat(" expects ", concat(ar.to_string(), concat((if (ar == 1) { " type argument, got " } else { " type arguments, got " }), got.to_string()))))));
                } else if (!(xa_sb_has_p(hs, vis)).is_none()) {
                    panic!("{}", concat("Type error: cyclic type alias ", hs));
                } else if args.is_none() {
                    xa_ta_exp_eval(tgt, None, xa_avl_put(hs, true, vis), sdmap, tamap, kstk, (steps + 1))
                } else {
                    xa_ta_exp_eval(head(args), submap, vis, sdmap, tamap, cons(vec![3, hs, tps, tgt, None, tail(args), submap, vis], kstk), (steps + 1))
                }
            } else if args.is_none() {
                xa_ta_exp_cont(texpr, sdmap, tamap, kstk, steps)
            } else {
                xa_ta_exp_eval(head(args), submap, vis, sdmap, tamap, cons(vec![0, hd, None, tail(args), submap, vis], kstk), steps)
            }
        }
    } else {
        xa_ta_exp_cont(texpr, sdmap, tamap, kstk, steps)
    }
}

/// Continuation machine for `xa-ta-exp-eval` rebuilding expanded type constructors, `fn` signatures, and alias instantiations
/// (a bottom `(4)` frame returns `(value . steps)` so callers can charge the work to a shared budget).
pub fn xa_ta_exp_cont(val: Val, sdmap: Val, tamap: Val, kstk: Val, steps: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(2, fr));
            let todo = nth(3, fr);
            if todo.is_none() {
                xa_ta_exp_cont(cons(nth(1, fr), reverse(ndone)), sdmap, tamap, rem, steps)
            } else {
                xa_ta_exp_eval(head(todo), nth(4, fr), nth(5, fr), sdmap, tamap, cons(vec![0, nth(1, fr), ndone, tail(todo), nth(4, fr), nth(5, fr)], rem), steps)
            }
        } else if (kind == 1) {
            let ndone = cons(val, nth(2, fr));
            let todo = nth(3, fr);
            if todo.is_none() {
                xa_ta_exp_eval(nth(4, fr), nth(5, fr), nth(6, fr), sdmap, tamap, cons(vec![2, nth(1, fr), reverse(ndone), nth(7, fr), nth(8, fr)], rem), steps)
            } else {
                xa_ta_exp_eval(head(todo), nth(5, fr), nth(6, fr), sdmap, tamap, cons(
                    vec![1, nth(1, fr), ndone, tail(todo), nth(4, fr), nth(5, fr), nth(6, fr), nth(7, fr), nth(8, fr)],
                    rem
                ), steps)
            }
        } else if (kind == 2) {
            if al_truthy(&(nth(3, fr))) {
                xa_ta_exp_cont(vec![nth(1, fr), nth(2, fr), val, nth(4, fr)], sdmap, tamap, rem, steps)
            } else {
                xa_ta_exp_cont(vec![nth(1, fr), nth(2, fr), val], sdmap, tamap, rem, steps)
            }
        } else if (kind == 4) {
            cons(val, steps)
        } else {
            let ndone = cons(val, nth(4, fr));
            let todo = nth(5, fr);
            if todo.is_none() {
                let sub1 = xa_ta_bind_submap(nth(2, fr), reverse(ndone), None);
                xa_ta_exp_eval(nth(3, fr), sub1, xa_avl_put(nth(1, fr), true, nth(7, fr)), sdmap, tamap, rem, (steps + 1))
            } else {
                xa_ta_exp_eval(head(todo), nth(6, fr), nth(7, fr), sdmap, tamap, cons(vec![3, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(todo), nth(6, fr), nth(7, fr)], rem), steps)
            }
        }
    }
}

/// Per-expansion type size/work cap (`tlim`): 2048 nodes in the Tier-1 sandbox (`nodelim` > 0), 100000 otherwise.
pub fn xa_ta_type_lim(nodelim: Val) -> Val {
    if (nodelim > 0) {
        2048
    } else {
        100000
    }
}

/// Total budget for eagerly expanding every declared alias (used or not): the sandbox node limit, else 1000000.
pub fn xa_ta_total_lim(nodelim: Val) -> Val {
    if (nodelim > 0) {
        nodelim
    } else {
        1000000
    }
}

/// Rejects an expanded type whose tree size (shared alias arguments counted once per occurrence) exceeds `lim`
/// nodes, so every later tree walk over it stays bounded; returns the node count otherwise.
pub fn xa_ta_chk_size(etgt: Val, lim: Val) -> Val {
    let n = (if pairp(etgt) { xa_mac_count_nodes_lim(vec![etgt], 0, lim) } else { 1 });
    if (n > lim) {
        panic!("{}", "Type error: type alias expansion exceeds the type size budget");
    } else {
        n
    }
}

/// Expands all type aliases inside a single surface type expression under active type-parameter shadowing `submap`,
/// bounding both the expansion work and the expanded tree size by `tlim`.
pub fn xa_ta_rw_type(texpr: Val, submap: Val, sdmap: Val, tamap: Val, tlim: Val) -> Val {
    let et = xa_ta_exp_eval(texpr, submap, None, sdmap, tamap, None, (0 - tlim));
    let _n = xa_ta_chk_size(et, tlim);
    et
}

/// Validates a fully expanded type-alias target expression against declared types and the alias's own `tpset`.
pub fn xa_ta_check_target(etgt: Val, declstbl: Val, tpset: Val) -> Val {
    let _v = xa_norm_type_validate_loop(vec![cons(etgt, None)], declstbl, None, tpset, None);
    if symbolp(etgt) {
        let s = string_downcase(etgt.to_string());
        if ((s.len() > 0) && (al_at(s, 0) == 33)) {
            true
        } else if al_truthy(&(xa_prim_type_name_in_p(s, declstbl, None))) {
            if ((s == "values") ||
                (s == "struct") ||
                (s == "data") ||
                (s == "type") ||
                (s == "module") ||
                (s == "import") ||
                (s == "t") ||
                (s == "nil") ||
                (s == "_") ||
                (s == "?") ||
                (s == "tuple")) {
                panic!("{}", concat("Type error: invalid type alias target ", s));
            } else {
                true
            }
        } else if ((!tpset.is_none()) && (!(xa_sb_has_p(s, tpset)).is_none())) {
            true
        } else if (!(xa_lookup_tdecl_info(s, declstbl, None)).is_none()) {
            true
        } else {
            panic!("{}", concat("Type error: unknown type ", s));
        }
    } else if pairp(etgt) {
        true
    } else {
        panic!("{}", concat("Type error: invalid type alias target ", etgt.to_string()));
    }
}

/// Eagerly expands every declared alias body to catch unused cycles/arity/unknown-type errors and builds `__xa_type_meta`
/// records. Expansion work plus expanded size of all aliases share one `budget` (each also capped by `tlim`), so even
/// unused declarations (`(type (D1 a) (D0 (D0 a)))` chains) fail fast before any tree walk over their targets.
pub fn xa_ta_validate_all(order: Val, sdmap: Val, declstbl: Val, tamap: Val, strict: Val, tlim: Val, budget: Val, acc: Val) -> Val {
    if order.is_none() {
        reverse(acc)
    } else {
        let nm = head(order);
        let ent = xa_sb_get_val(nm, tamap);
        let ar = nth(0, ent);
        let tps = nth(1, ent);
        let tgt = nth(2, ent);
        let tpset = xa_str_list_to_avl(tps, None);
        let sub0 = xa_ta_tpset_submap(tps, None);
        let vis0 = xa_avl_put(nm, true, None);
        let cap = (if (budget < tlim) { budget } else { tlim });
        let r = xa_ta_exp_eval(tgt, sub0, vis0, sdmap, tamap, vec![vec![4]], (0 - cap));
        let etgt = head(r);
        let used = (cap + tail(r));
        let rest = (budget - used);
        let n = xa_ta_chk_size(etgt, (if (rest < tlim) { rest } else { tlim }));
        let _chk = (if al_truthy(&(strict)) { xa_ta_check_target(etgt, declstbl, tpset) } else { true });
        xa_ta_validate_all(tail(order), sdmap, declstbl, tamap, strict, tlim, (rest - n), cons(vec![sym("__xa_type_meta"), nm, ar, tps, etgt], acc))
    }
}

/// Explicit-stack helper expanding alias types inside a list of expressions.
pub fn xa_ta_rw_expr_list(xs: Val, submap: Val, sdmap: Val, tamap: Val, tlim: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xa_ta_rw_expr_cont(None, submap, sdmap, tamap, tlim, kstk)
    } else {
        xa_ta_rw_expr_eval(head(xs), submap, sdmap, tamap, tlim, cons(vec![0, None, tail(xs)], kstk))
    }
}

/// Explicit-stack helper expanding alias types inside `case`/`match`/`recv-match` clause bodies while keeping keys/patterns intact.
pub fn xa_ta_rw_expr_clauses(cls: Val, isrecv: Val, submap: Val, sdmap: Val, tamap: Val, tlim: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xa_ta_rw_expr_cont(None, submap, sdmap, tamap, tlim, kstk)
    } else {
        let cl0 = head(cls);
        if pairp(cl0).is_none() {
            xa_ta_rw_expr_clauses(tail(cls), isrecv, submap, sdmap, tamap, tlim, kstk)
        } else if (al_truthy(&(isrecv)) &&
            pairp(head(cl0)) &&
            symbolp(head(head(cl0))) &&
            (string_downcase(head(head(cl0)).to_string()) == ":after") &&
            pairp(tail(head(cl0)))) {
            xa_ta_rw_expr_eval(nth(1, head(cl0)), submap, sdmap, tamap, tlim, cons(vec![5, None, tail(cls), tail(cl0), isrecv], kstk))
        } else {
            xa_ta_rw_expr_list(tail(cl0), submap, sdmap, tamap, tlim, cons(vec![4, None, tail(cls), head(cl0), isrecv], kstk))
        }
    }
}

/// Rewrites a single `let`/`let*`/`par-let` binding LHS to expand any type alias in `((x T) init)`; a malformed typed
/// binder keeps its extra elements or dotted tail so `xa-mac-rw-bnd-type-in` still rejects it.
pub fn xa_ta_rw_bnd_lhs(b: Val, submap: Val, sdmap: Val, tamap: Val, tlim: Val) -> Val {
    if (pairp(b) && pairp(head(b)) && pairp(tail(head(b)))) {
        cons(
            head(head(b)),
            cons(xa_ta_rw_type(nth(1, head(b)), submap, sdmap, tamap, tlim), tail(tail(head(b))))
        )
    } else if pairp(b) {
        head(b)
    } else {
        b
    }
}

/// Tests whether a binding list holds only proper untyped `(name init)` pairs, which `xa-ta-rw-expr-eval` rebuilds
/// unchanged (a typed `((x T) init)` binder or any other shape may be rewritten or rejected).
pub fn xa_ta_rw_bnds_plain_p(bnds: Val) -> Val {
    if bnds.is_none() {
        true
    } else if pairp(bnds).is_none() {
        None
    } else {
        let b = head(bnds);
        if (pairp(b) &&
            pairp(tail(b)) &&
            tail(tail(b)).is_none() &&
            (!(pairp(head(b)) && pairp(tail(head(b)))))) {
            xa_ta_rw_bnds_plain_p(tail(bnds))
        } else {
            None
        }
    }
}

/// Compound-expression step of `xa-rw-need-loop` mode 1, dispatching on the head exactly as `xa-ta-rw-expr-eval` does
/// (symbols are interned case-folded); every form that can carry a type (typed binders, `lambda`, `mv-let`, `bind`,
/// `recv-match`) counts as needing the rewrite.
pub fn xa_ta_rw_need_expr(x: Val, kind: Val, rest: Val, stk: Val) -> Val {
    let hd = head(x);
    let args = tail(x);
    if symbolp(hd).is_none() {
        xa_rw_need_loop(0, x, xa_rw_need_push(kind, rest, stk), 1)
    } else {
        let __xar_case_k = hd;
        if __xar_case_k == sym("quote") || __xar_case_k == sym("quasiquote") {
            xa_rw_need_loop(kind, rest, stk, 1)
        } else if __xar_case_k == sym("let") || __xar_case_k == sym("let*") {
            xa_ta_rw_need_let(args, kind, rest, stk)
        } else if __xar_case_k == sym("par-let") {
            if (pairp(args) && al_truthy(&(xa_mod_bnds_pair_list_p(head(args))))) {
                xa_ta_rw_need_let(args, kind, rest, stk)
            } else {
                xa_rw_need_loop(0, args, xa_rw_need_push(kind, rest, stk), 1)
            }
        } else if __xar_case_k == sym("lambda") || __xar_case_k == sym("mv-let") || __xar_case_k == sym("bind") {
            if pairp(args) {
                true
            } else {
                xa_rw_need_loop(kind, rest, stk, 1)
            }
        } else if __xar_case_k == sym("cond") {
            if args.is_none() {
                xa_rw_need_loop(kind, rest, stk, 1)
            } else {
                xa_rw_need_loop(2, args, xa_rw_need_push(kind, rest, stk), 1)
            }
        } else if __xar_case_k == sym("case") || __xar_case_k == sym("match") {
            if pairp(args) {
                xa_rw_need_loop(4, args, xa_rw_need_push(kind, rest, stk), 1)
            } else {
                xa_rw_need_loop(kind, rest, stk, 1)
            }
        } else if __xar_case_k == sym("recv-match") {
            true
        } else {
            let hn = hd.to_string();
            if (hn == "__xa_vec_lit") {
                xa_rw_need_loop(kind, rest, stk, 1)
            } else if (hn == "__xa_setq") {
                if pairp(args) {
                    xa_rw_need_loop(0, tail(args), xa_rw_need_push(kind, rest, stk), 1)
                } else {
                    xa_rw_need_loop(kind, rest, stk, 1)
                }
            } else {
                xa_rw_need_loop(0, args, xa_rw_need_push(kind, rest, stk), 1)
            }
        }
    }
}

/// `let`/`let*`/`par-let` step of `xa-ta-rw-need-expr`: plain bindings are scanned (initializers, then the body),
/// anything else needs the rewrite.
pub fn xa_ta_rw_need_let(args: Val, kind: Val, rest: Val, stk: Val) -> Val {
    if (pairp(args) && al_truthy(&(xa_ta_rw_bnds_plain_p(head(args))))) {
        xa_rw_need_loop(1, head(args), xa_rw_need_push(0, tail(args), xa_rw_need_push(kind, rest, stk)), 1)
    } else {
        true
    }
}

/// Explicit-stack expression walker expanding type aliases in typed `let`/`let*`/`par-let` bindings across function bodies.
pub fn xa_ta_rw_expr_eval(expr: Val, submap: Val, sdmap: Val, tamap: Val, tlim: Val, kstk: Val) -> Val {
    if pairp(expr).is_none() {
        xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_ta_rw_expr_list(expr, submap, sdmap, tamap, tlim, kstk)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit") || (hn == "quasiquote")) {
                xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
            } else if ((hn == "let") ||
                (hn == "let*") ||
                ((hn == "par-let") && pairp(args) && al_truthy(&(xa_mod_bnds_pair_list_p(head(args)))))) {
                let bnds = head(args);
                let body = tail(args);
                if bnds.is_none() {
                    xa_ta_rw_expr_list(body, submap, sdmap, tamap, tlim, cons(vec![1, vec![hd, None]], kstk))
                } else {
                    let b0 = head(bnds);
                    let nlhs = xa_ta_rw_bnd_lhs(b0, submap, sdmap, tamap, tlim);
                    xa_ta_rw_expr_eval(nth(1, b0), submap, sdmap, tamap, tlim, cons(vec![2, hd, None, tail(bnds), body, nlhs], kstk))
                }
            } else if (hn == "lambda") {
                if pairp(args) {
                    let lh = xa_parse_lambda_hdr(args);
                    let nps = xa_ta_rw_params(nth(0, lh), submap, sdmap, tamap, tlim, None);
                    let pfx = if al_truthy(&(nth(2, lh))) {
                        vec![hd, nps, sym("->"), xa_ta_rw_type(nth(3, lh), submap, sdmap, tamap, tlim)]
                    } else {
                        vec![hd, nps]
                    };
                    xa_ta_rw_expr_list(nth(4, lh), submap, sdmap, tamap, tlim, cons(vec![1, pfx], kstk))
                } else {
                    xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
                }
            } else if ((hn == "mv-let") || (hn == "bind")) {
                if pairp(args) {
                    let nps = xa_ta_rw_params(head(args), submap, sdmap, tamap, tlim, None);
                    xa_ta_rw_expr_list(tail(args), submap, sdmap, tamap, tlim, cons(vec![1, vec![hd, nps]], kstk))
                } else {
                    xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
                }
            } else if (hn == "__xa_setq") {
                if pairp(args) {
                    xa_ta_rw_expr_list(tail(args), submap, sdmap, tamap, tlim, cons(vec![1, vec![hd, head(args)]], kstk))
                } else {
                    xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
                }
            } else if (hn == "cond") {
                if args.is_none() {
                    xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
                } else {
                    xa_ta_rw_expr_list(head(args), submap, sdmap, tamap, tlim, cons(vec![3, None, tail(args)], cons(vec![1, vec![hd]], kstk)))
                }
            } else if ((hn == "case") || (hn == "match")) {
                if pairp(args) {
                    xa_ta_rw_expr_eval(head(args), submap, sdmap, tamap, tlim, cons(vec![6, hd, tail(args)], kstk))
                } else {
                    xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
                }
            } else if (hn == "recv-match") {
                xa_ta_rw_expr_clauses(args, true, submap, sdmap, tamap, tlim, cons(vec![1, vec![hd]], kstk))
            } else {
                xa_ta_rw_expr_list(args, submap, sdmap, tamap, tlim, cons(vec![1, vec![hd]], kstk))
            }
        }
    }
}

/// Continuation machine for `xa-ta-rw-expr-eval` reconstructing rewritten expression trees.
pub fn xa_ta_rw_expr_cont(val: Val, submap: Val, sdmap: Val, tamap: Val, tlim: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_ta_rw_expr_cont(reverse(ndone), submap, sdmap, tamap, tlim, rem)
            } else {
                xa_ta_rw_expr_eval(head(todo), submap, sdmap, tamap, tlim, cons(vec![0, ndone, tail(todo)], rem))
            }
        } else if (kind == 1) {
            xa_ta_rw_expr_cont(xa_append_fast(nth(1, fr), val), submap, sdmap, tamap, tlim, rem)
        } else if (kind == 2) {
            let hd = nth(1, fr);
            let ndone = cons(vec![nth(5, fr), val], nth(2, fr));
            let btodo = nth(3, fr);
            let body = nth(4, fr);
            if btodo.is_none() {
                xa_ta_rw_expr_list(body, submap, sdmap, tamap, tlim, cons(vec![1, vec![hd, reverse(ndone)]], rem))
            } else {
                let bn = head(btodo);
                let nlhs = xa_ta_rw_bnd_lhs(bn, submap, sdmap, tamap, tlim);
                xa_ta_rw_expr_eval(nth(1, bn), submap, sdmap, tamap, tlim, cons(vec![2, hd, ndone, tail(btodo), body, nlhs], rem))
            }
        } else if (kind == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_ta_rw_expr_cont(reverse(ndone), submap, sdmap, tamap, tlim, rem)
            } else {
                xa_ta_rw_expr_list(head(todo), submap, sdmap, tamap, tlim, cons(vec![3, ndone, tail(todo)], rem))
            }
        } else if (kind == 4) {
            let ndone = cons(cons(nth(3, fr), val), nth(1, fr));
            let todo = nth(2, fr);
            let isrecv = nth(4, fr);
            if todo.is_none() {
                xa_ta_rw_expr_cont(reverse(ndone), submap, sdmap, tamap, tlim, rem)
            } else {
                let nxt = head(todo);
                if (al_truthy(&(isrecv)) &&
                    pairp(head(nxt)) &&
                    symbolp(head(head(nxt))) &&
                    (string_downcase(head(head(nxt)).to_string()) == ":after") &&
                    pairp(tail(head(nxt)))) {
                    xa_ta_rw_expr_eval(nth(1, head(nxt)), submap, sdmap, tamap, tlim, cons(vec![5, ndone, tail(todo), tail(nxt), isrecv], rem))
                } else {
                    xa_ta_rw_expr_list(tail(nxt), submap, sdmap, tamap, tlim, cons(vec![4, ndone, tail(todo), head(nxt), isrecv], rem))
                }
            }
        } else if (kind == 5) {
            xa_ta_rw_expr_list(nth(3, fr), submap, sdmap, tamap, tlim, cons(vec![4, nth(1, fr), nth(2, fr), vec![sym(":after"), val], nth(4, fr)], rem))
        } else {
            xa_ta_rw_expr_clauses(nth(2, fr), None, submap, sdmap, tamap, tlim, cons(vec![1, vec![nth(1, fr), val]], rem))
        }
    }
}

/// Expands type aliases across a function's formal parameter types and any inline refinement predicates; any other
/// shape (extra elements, a dotted entry, a bare-symbol or dotted list tail) is kept verbatim for the later checks.
pub fn xa_ta_rw_params(ps: Val, submap: Val, sdmap: Val, tamap: Val, tlim: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if (!pairp(ps)) {
        xa_rev_prepend(acc, ps)
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p))) {
            let nt = xa_ta_rw_type(nth(1, p), submap, sdmap, tamap, tlim);
            let tl = tail(tail(p));
            xa_ta_rw_params(tail(ps), submap, sdmap, tamap, tlim, cons(
                if pairp(tl) {
                    cons(
                        head(p),
                        cons(nt, cons(xa_ta_rw_expr_eval(head(tl), submap, sdmap, tamap, tlim, None), tail(tl)))
                    )
                } else {
                    cons(head(p), cons(nt, tl))
                },
                acc
            ))
        } else {
            xa_ta_rw_params(tail(ps), submap, sdmap, tamap, tlim, cons(p, acc))
        }
    }
}

/// Expands type aliases in a `->` return annotation, separating `(Type (pred result ...))` refinements from parameterized types.
pub fn xa_ta_rw_ret(rawret: Val, submap: Val, sdmap: Val, tamap: Val, tlim: Val) -> Val {
    if (pairp(rawret) &&
        al_truthy(&(xa_proper_list_p(rawret))) &&
        pairp(tail(rawret)) &&
        tail(tail(rawret)).is_none() &&
        pairp(nth(1, rawret))) {
        let t0 = head(rawret);
        let p0 = nth(1, rawret);
        let res_is_tp = ((!submap.is_none()) && (!(xa_sb_has_p("result", submap)).is_none()));
        let ment_res = (if res_is_tp.is_none() { xa_ret_mentions_result_p(p0) } else { None });
        if symbolp(t0) {
            let ts = string_downcase(t0.to_string());
            if ((ts == "values") || (ts == "fn") || (ts == "struct") || (ts == "?") || (ts == "tuple")) {
                xa_ta_rw_type(rawret, submap, sdmap, tamap, tlim)
            } else if (!(xa_avl_get(ts, tamap)).is_none()) {
                let ar = nth(0, tail(xa_avl_get(ts, tamap)));
                if ((ar == 1) && ment_res.is_none()) {
                    xa_ta_rw_type(rawret, submap, sdmap, tamap, tlim)
                } else {
                    vec![
                        xa_ta_rw_type(t0, submap, sdmap, tamap, tlim),
                        xa_ta_rw_expr_eval(p0, submap, sdmap, tamap, tlim, None)
                    ]
                }
            } else if (!(xa_avl_get(ts, sdmap)).is_none()) {
                let ar = tail(xa_avl_get(ts, sdmap));
                if ((ar == 1) && ment_res.is_none()) {
                    xa_ta_rw_type(rawret, submap, sdmap, tamap, tlim)
                } else {
                    vec![
                        xa_ta_rw_type(t0, submap, sdmap, tamap, tlim),
                        xa_ta_rw_expr_eval(p0, submap, sdmap, tamap, tlim, None)
                    ]
                }
            } else if ((ts == "list") ||
                (ts == "vec") ||
                (ts == "pvec") ||
                (ts == "!vec") ||
                (ts == "future") ||
                (ts == "pid")) {
                if (al_truthy(&(ment_res)) ||
                    al_truthy(&(xa_ret_pred_head_ctx_p(p0, vec![sym("ta"), sdmap, tamap])))) {
                    vec![
                        xa_ta_rw_type(t0, submap, sdmap, tamap, tlim),
                        xa_ta_rw_expr_eval(p0, submap, sdmap, tamap, tlim, None)
                    ]
                } else {
                    xa_ta_rw_type(rawret, submap, sdmap, tamap, tlim)
                }
            } else {
                vec![
                    xa_ta_rw_type(t0, submap, sdmap, tamap, tlim),
                    xa_ta_rw_expr_eval(p0, submap, sdmap, tamap, tlim, None)
                ]
            }
        } else {
            vec![
                xa_ta_rw_type(t0, submap, sdmap, tamap, tlim),
                xa_ta_rw_expr_eval(p0, submap, sdmap, tamap, tlim, None)
            ]
        }
    } else {
        xa_ta_rw_type(rawret, submap, sdmap, tamap, tlim)
    }
}

/// Expands type aliases across `struct`/`defstruct` or ADT variant field type annotations, keeping extra spec elements and
/// an improper tail verbatim so `xa-mac-validate-fields` still rejects them after this pass.
pub fn xa_ta_rw_struct_fields(fields: Val, submap: Val, sdmap: Val, tamap: Val, tlim: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else if (!pairp(fields)) {
        xa_rev_prepend(acc, fields)
    } else {
        let sp = head(fields);
        if (pairp(sp) && pairp(tail(sp))) {
            xa_ta_rw_struct_fields(tail(fields), submap, sdmap, tamap, tlim, cons(
                cons(head(sp), cons(xa_ta_rw_type(nth(1, sp), submap, sdmap, tamap, tlim), tail(tail(sp)))),
                acc
            ))
        } else {
            xa_ta_rw_struct_fields(tail(fields), submap, sdmap, tamap, tlim, cons(sp, acc))
        }
    }
}

/// Expands type aliases across all variant field lists of a `data` declaration (an improper variant tail is kept).
pub fn xa_ta_rw_data_vars(vars: Val, submap: Val, sdmap: Val, tamap: Val, tlim: Val, acc: Val) -> Val {
    if vars.is_none() {
        reverse(acc)
    } else if (!pairp(vars)) {
        xa_rev_prepend(acc, vars)
    } else {
        let v = head(vars);
        if pairp(v) {
            xa_ta_rw_data_vars(tail(vars), submap, sdmap, tamap, tlim, cons(cons(head(v), xa_ta_rw_struct_fields(tail(v), submap, sdmap, tamap, tlim, None)), acc))
        } else {
            xa_ta_rw_data_vars(tail(vars), submap, sdmap, tamap, tlim, cons(v, acc))
        }
    }
}

/// Populates a temporary `__typ_decl:` lookup table from struct/data/alias maps for single-field struct parsing.
pub fn xa_ta_put_decls(ks: Val, src: Val, ista: Val, stbl: Val) -> Val {
    if ks.is_none() {
        stbl
    } else {
        let k = head(ks);
        let v = tail(xa_avl_get(k, src));
        let ar = (if al_truthy(&(ista)) { nth(0, v) } else { v });
        xa_ta_put_decls(tail(ks), src, ista, xa_avl_put(concat("__typ_decl:", k), vec![true, ar, None], stbl))
    }
}

/// Top-level type-alias expansion driver: strips `(type ...)` forms and expands aliases in all type positions.
pub fn xa_ta_rw_top_loop(forms: Val, sdmap: Val, declstbl: Val, tamap: Val, tlim: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "type") {
                xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, acc)
            } else if ((hn == "export") ||
                (hn == "extern-c") ||
                (hn == "export-c") ||
                (hn == "__xa_mod_priv_meta") ||
                (hn == "__xa_struct_meta") ||
                (hn == "__xa_data_meta") ||
                (hn == "__xa_type_meta")) {
                xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(f, acc))
            } else if (hn == "__xa_mod_top") {
                let ni = xa_ta_rw_expr_eval(nth(2, f), None, sdmap, tamap, tlim, None);
                xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(vec![sym("__xa_mod_top"), nth(1, f), ni], acc))
            } else if ((hn == "struct") || (hn == "defstruct")) {
                let hdr = nth(1, f);
                let hinfo = xa_parse_type_hdr(hdr, "Struct error");
                let tps = nth(2, hinfo);
                let tpset = xa_str_list_to_avl(tps, None);
                let sub0 = xa_ta_tpset_submap(tps, None);
                let fields = xa_mac_struct_fields_in_with(f, declstbl, tpset);
                let nfields = xa_ta_rw_struct_fields(fields, sub0, sdmap, tamap, tlim, None);
                xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(cons(head(f), cons(hdr, nfields)), acc))
            } else if (hn == "data") {
                let hdr = nth(1, f);
                let hinfo = xa_parse_type_hdr(hdr, "Data error");
                let sub0 = xa_ta_tpset_submap(nth(2, hinfo), None);
                let nvs = xa_ta_rw_data_vars(tail(tail(f)), sub0, sdmap, tamap, tlim, None);
                xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(cons(head(f), cons(hdr, nvs)), acc))
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                let hdr = nth(1, f);
                let tps = (if pairp(hdr) { nth(2, xa_parse_fn_hdr(hdr, "Function error")) } else { None });
                let sub0 = xa_ta_tpset_submap(tps, None);
                let nps = xa_ta_rw_params(nth(2, f), sub0, sdmap, tamap, tlim, None);
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                let hasret = nth(0, sig);
                let nret = (if al_truthy(&(hasret)) { xa_ta_rw_ret(nth(1, sig), sub0, sdmap, tamap, tlim) } else { None });
                let hascap = nth(2, sig);
                let rawcap = nth(3, sig);
                let body = nth(4, sig);
                let nbody = if al_truthy(&(xa_rw_need_loop(0, body, None, 1))) {
                    xa_ta_rw_expr_list(body, sub0, sdmap, tamap, tlim, None)
                } else {
                    body
                };
                let withcap = (if al_truthy(&(hascap)) { cons(rawcap, nbody) } else { nbody });
                let nrest = (if al_truthy(&(hasret)) { cons(sym("->"), cons(nret, withcap)) } else { withcap });
                xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(cons(head(f), cons(hdr, cons(nps, nrest))), acc))
            } else {
                xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(xa_ta_rw_expr_eval(f, None, sdmap, tamap, tlim, None), acc))
            }
        } else {
            xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(f, acc))
        }
    }
}

/// Expands all local and XIF-seeded type aliases across `forms` before struct/data collection and macro expansion.
pub fn xa_expand_type_aliases_if(forms: Val, ifm: Val) -> Val {
    xa_expand_type_aliases_lim(forms, ifm, 0)
}

/// Alias expansion under the size/work budgets selected by `nodelim` (> 0 in the Tier-1 sandbox, 0 for trusted builds).
pub fn xa_expand_type_aliases_lim(forms: Val, ifm: Val, nodelim: Val) -> Val {
    if (xa_ta_has_alias_p(forms, ifm)).is_none() {
        forms
    } else {
        let sdmap = xa_ta_collect_sd_loop(ifm, xa_ta_collect_sd_loop(forms, None));
        let ta0 = xa_ta_seed_metas(ifm, sdmap, None);
        let col = xa_ta_collect_aliases(forms, sdmap, ta0, None);
        let tamap = head(col);
        let order = tail(col);
        let tlim = xa_ta_type_lim(nodelim);
        let dst0 = xa_ta_put_decls(xa_avl_keys_stk(vec![sdmap], None), sdmap, None, None);
        let dst1 = xa_ta_put_decls(xa_avl_keys_stk(vec![tamap], None), tamap, true, dst0);
        let tmetas = xa_ta_validate_all(order, sdmap, dst0, tamap, true, tlim, xa_ta_total_lim(nodelim), None);
        xa_append_fast(tmetas, xa_ta_rw_top_loop(forms, sdmap, dst1, tamap, tlim, None))
    }
}

/// The unit's own `(type ...)` aliases as validated `__xa_type_meta` records (expanded through sibling metas `ifm`),
/// or nil, without rewriting the forms: sibling signature stubs that name a caller-defined alias expand with them.
pub fn xa_ta_own_metas(forms: Val, ifm: Val) -> Val {
    if (xa_ta_has_alias_p(forms, None)).is_none() {
        None
    } else {
        let sdmap = xa_ta_collect_sd_loop(ifm, xa_ta_collect_sd_loop(forms, None));
        let col = xa_ta_collect_aliases(forms, sdmap, xa_ta_seed_metas(ifm, sdmap, None), None);
        let tamap = head(col);
        let dst0 = xa_ta_put_decls(xa_avl_keys_stk(vec![sdmap], None), sdmap, None, None);
        xa_ta_validate_all(tail(col), sdmap, dst0, tamap, None, xa_ta_type_lim(0), xa_ta_total_lim(0), None)
    }
}

/// `xa-ta-xif-expand-if` seeded with sibling XIF metas `ifm` (interface phase 2): foreign aliases and struct/data names
/// take part in expansion and single-field struct parsing, while only the unit's own aliases are returned as metas.
pub fn xa_ta_xif_expand_if(forms: Val, ifm: Val) -> Val {
    if (xa_ta_has_alias_p(forms, ifm)).is_none() {
        cons(forms, None)
    } else {
        let sdmap = xa_ta_collect_sd_loop(ifm, xa_ta_collect_sd_loop(forms, None));
        let col = xa_ta_collect_aliases(forms, sdmap, xa_ta_seed_metas(ifm, sdmap, None), None);
        let tamap = head(col);
        let order = tail(col);
        let tlim = xa_ta_type_lim(0);
        let dst0 = xa_ta_put_decls(xa_avl_keys_stk(vec![sdmap], None), sdmap, None, None);
        let dst1 = xa_ta_put_decls(xa_avl_keys_stk(vec![tamap], None), tamap, true, dst0);
        let tmetas = xa_ta_validate_all(order, sdmap, dst0, tamap, None, tlim, xa_ta_total_lim(0), None);
        cons(xa_ta_rw_top_loop(forms, sdmap, dst1, tamap, tlim, None), tmetas)
    }
}

/// Collects structs/ADTs, expands all top-level sugar/match/struct forms under an optional node budget, and
/// enforces privacy.
pub fn xa_expand_macros_body(forms0: Val, nodelim: Val) -> Val {
    let _pre = xa_mod_chk_privs_pre(forms0);
    let need = xa_tr_needs_p(forms0);
    let pa = (if al_truthy(&(need)) { xa_tr_pass_a(forms0, None) } else { None });
    let forms = xa_expand_type_aliases_lim((if al_truthy(&(need)) { head(pa) } else { forms0 }), None, nodelim);
    let stbl0 = xa_mac_collect_structs(forms, None);
    let stbl = (if (nodelim > 0) { xa_avl_put("__sbx_nodelim", nodelim, stbl0) } else { stbl0 });
    let res0 = xa_mac_expand_top_loop(forms, stbl, cons(1, cons(sym("lazy"), forms)), None);
    let res = (if al_truthy(&(need)) { xa_tr_pass_b(res0, tail(pa)) } else { res0 });
    let _chk = (if (nodelim > 0) { xa_mac_sbx_chk(res, stbl) } else { true });
    xa_mod_enforce_privs_opts(res, None)
}

/// Bounded macro-expansion entry point that skips the pass only when `xa-mac-top-needs-p` finds no expandable forms
/// and `xa-tr-needs-p` finds neither trait syntax nor a binder taking the reserved `__xat_` namespace: a unit of
/// plain `defun` / `defun-local` / `extern-c` forms still reaches Pass A's reserved-name check, so it can never
/// define an impl helper or specialization name another unit links against.
pub fn xa_expand_macros_lim(forms: Val, nodelim: Val) -> Val {
    if (xa_mac_top_needs_p(forms).is_none() && xa_tr_needs_p(forms).is_none()) {
        forms
    } else {
        xa_expand_macros_body(forms, nodelim)
    }
}

/// Unbounded macro-expansion entry point used by whole-program AOT and JIT compilation.
pub fn xa_expand_macros(forms: Val) -> Val {
    xa_expand_macros_lim(forms, 0)
}

/// Returns the module's AIR quote-label table (metadata slot 22): `vec` data label -> list of `(payload . quote-id)`.
pub fn xa_cmod_xcmqlbls(item: Val) -> Val {
    al_at(tail(tail(tail(item))), 22)
}

/// Finds the quote id recorded for the data entry whose payload object is `payload` (identity, not contents).
pub fn xa_cmod_qlbl_find(ents: Val, payload: Val) -> Val {
    if ents.is_none() {
        None
    } else if al_eq(head(head(ents)), payload) {
        tail(head(ents))
    } else {
        xa_cmod_qlbl_find(tail(ents), payload)
    }
}

/// Quote id already registered for `vec` data label `lbl` with this payload, or nil; matching the payload object too
/// keeps two data namespaces that reuse one label name inside a module apart.
pub fn xa_cmod_quote_lbl_get(lbl: Val, payload: Val, mod_: Val) -> Val {
    let tbl = xa_cmod_xcmqlbls(mod_);
    if tbl.is_none() {
        None
    } else {
        xa_cmod_qlbl_find(xa_sb_get_val(lbl.to_string(), tbl), payload)
    }
}

/// Registers normalized datum `qval` of `vec` data label `lbl` once per module, returning `(quote-id . mod)`: inlined
/// copies, the out-of-line copy and other functions' references to the label share one `xq_` object, so `eq` holds.
pub fn xa_cmod_add_quote_lbl(lbl: Val, payload: Val, qval: Val, mod_: Val) -> Val {
    let hit = xa_cmod_quote_lbl_get(lbl, payload, mod_);
    if (!hit.is_none()) {
        cons(hit, mod_)
    } else {
        let key = lbl.to_string();
        let pr = xa_cmod_add_quote(qval, mod_);
        let mod2 = tail(pr);
        let v = tail(tail(tail(mod2)));
        let tbl = al_at(v, 22);
        cons(
            head(pr),
            xa_cmod_with_v(mod2, map_put(v, 22, xa_sb_put(key, cons(cons(payload, head(pr)), xa_sb_get_val(key, tbl)), tbl)))
        )
    }
}

/// Pre-registers the quote of one `vec` data entry (both backends normalize data identically); other kinds and labels
/// already registered leave `mod` unchanged.
pub fn xa_cmod_prereg_quote(lbl: Val, kind: Val, payload: Val, mod_: Val) -> Val {
    if ((kind == "vec") && (xa_cmod_quote_lbl_get(lbl, payload, mod_)).is_none()) {
        tail(xa_cmod_add_quote_lbl(lbl, payload, xa_be_x64_norm_qval(payload), mod_))
    } else {
        mod_
    }
}

/// `xa-cmod-prereg-quote` for one AIR module data item `(label kind payload)`, run on the parent module before
/// parallel codegen workers fork so every worker resolves the label to the parent's single quote.
pub fn xa_cmod_prereg_quote_item(it: Val, mod_: Val) -> Val {
    xa_cmod_prereg_quote(nth(0, it), (nth(1, it)).to_string(), nth(2, it), mod_)
}

/// Pre-registers the `vec` entries among labels `ks` of `data-map` (label -> `(kind payload)`) in list order.
pub fn xa_cmod_prereg_quote_keys(ks: Val, data_map: Val, mod_: Val) -> Val {
    if ks.is_none() {
        mod_
    } else {
        let e = data_map.get(head(ks));
        xa_cmod_prereg_quote_keys(tail(ks), data_map, if pairp(e) {
            xa_cmod_prereg_quote(head(ks), (nth(0, e)).to_string(), nth(1, e), mod_)
        } else {
            mod_
        })
    }
}

/// Data-map form of `xa-cmod-prereg-quote-item` (canonical `map-keys` order) for parallel codegen paths whose caller
/// holds no module data list.
pub fn xa_cmod_prereg_quote_dm(data_map: Val, mod_: Val) -> Val {
    if data_map.is_none() {
        mod_
    } else {
        xa_cmod_prereg_quote_keys(map_keys(data_map), data_map, mod_)
    }
}

