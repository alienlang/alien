// [Alien pure view (rust) | 194 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// List of strings used in compiler-analysis symbol and binding passes.
pub type XaCompAnaStrList = Vec<String>;

/// Pair of strings used in compiler-analysis rename and alias maps.
pub type XaCompAnaStrPair = (String, String);

/// Generic list of `(a . b)` pairs for compiler-analysis association tables.
pub type XaCompAnaPairList<A, B> = Vec<(A, B)>;

/// Constructs the 27-field compiler module state (hot/cold code streams, label counter, and 24-slot metadata vector).
pub fn make_xa_cmod(xcmcode: Val, xcmcold: Val, xcmid: Val, xcmfuns: Val, xcmfunord: Val, xcmglobs: Val, xcmglobord: Val, xcmtops: Val, xcmlams: Val, xcmsyms: Val, xcmsymord: Val, xcmstrs: Val, xcmstrord: Val, xcmbigs: Val, xcmbigord: Val, xcmquos: Val, xcmdata: Val, xcminline: Val, xcmlocals: Val, xcmexports: Val, xcmfixparams: Val, xcmprof: Val, xcmobjpfx: Val, xcmpure: Val, xcmo2: Val, xcmqlbls: Val, xcmdbg: Val) -> Val {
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
                    xcmqlbls,
                    xcmdbg
                ]
            )
        )
    )
}

/// Functionally replaces the 24-slot metadata vector of an xa-cmod while keeping its hot/cold code lists and id counter.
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

/// Reports whether `-O2` optimization mode is enabled, handling both bare boolean, `'size` (`-Os`), and tuple `xcmo2` forms.
pub fn xa_cmod_o2_p(mod_: Val) -> Val {
    let o2 = xa_cmod_xcmo2(mod_);
    if pairp(o2) {
        head(o2)
    } else {
        (!o2.is_none())
    }
}

/// Reports whether `-Os` size-aware optimization mode (`'size`) is enabled on `mod`.
pub fn xa_cmod_opt_size_p(mod_: Val) -> Val {
    let o2 = xa_cmod_xcmo2(mod_);
    al_eq((if pairp(o2) { head(o2) } else { o2 }), sym("size"))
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
        (!((nth(2, cf)).is_none()))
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
pub fn xa_nth_safe(n: i64, xs: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if (n == 0) {
        head(xs)
    } else if (!pairp(tail(xs))) {
        None
    } else if (n == 1) {
        head(tail(xs))
    } else {
        xa_nth_safe(al_wrap((n - 2)), tail(tail(xs)))
    }
}

/// Rejects incompatible `--strict-types` and `--no-typecheck` flags when both `cflags` slots 6 and 8 are set.
pub fn xa_check_strict_notc_conflict(mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    if ((!((xa_nth_safe(6, cf)).is_none())) && (!((xa_nth_safe(8, cf)).is_none()))) {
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
        } else if (!((xa_upd_assoc_get(kn, seen)).is_none())) {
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

/// Canonical ordered keyword-to-accessor table for all 27 `xa-cmod` fields, driving `xa-cmod-upd`.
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
        cons(":qlbls", sym("xa-cmod-xcmqlbls")),
        cons(":dbg", sym("xa-cmod-xcmdbg"))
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
    make_xa_cmod(None, None, 1, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, "", true, None, None, None)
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
/// Zero-allocation flat-table 1-byte value-code lookup returning the ASCII code right after ` k:`, or 0 if absent.
pub fn xa_kv_code(k: Val, tbl: Val) -> i64 {
    if ((!stringp(k)) ||
        (k.len() == 0) ||
        (string_find(k, " ", 0) >= 0) ||
        (string_find(k, ":", 0) >= 0)) {
        0
    } else {
        let p0 = xa_tbl_find(tbl, k, k.len(), 1);
        if (p0 < 0) {
            0
        } else {
            al_at(tbl, p0)
        }
    }
}

/// Shared flat-table lookup for `xa-builtin-info-*`: entries are `name:arity`, `name:arity:stem`, or `name:arity:rt:clo`.
// local
fn xa_bi_tbl(name: Val, tbl: Val) -> Val {
    if ((!stringp(name)) ||
        (name.len() == 0) ||
        (string_find(name, " ", 0) >= 0) ||
        (string_find(name, ":", 0) >= 0)) {
        None
    } else {
        let p0 = xa_tbl_find(tbl, name, name.len(), 1);
        if (p0 < 0) {
            None
        } else {
            let sp = string_find(tbl, " ", p0);
            let c1 = string_find(tbl, ":", p0);
            if ((c1 < 0) || (c1 > sp)) {
                let ar = xa_bi_parse_int(tbl, p0, sp, 0, 0);
                let st = xa_bi_stem_u(name, 0, name.len(), None);
                vec![ar, concat("rt_b_", st), concat("rt_clo_", st)]
            } else {
                let ar = xa_bi_parse_int(tbl, p0, c1, 0, 0);
                let p1 = al_wrap((c1 + 1));
                let c2 = string_find(tbl, ":", p1);
                if ((c2 < 0) || (c2 > sp)) {
                    let st = (&tbl[p1..sp] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    vec![ar, concat("rt_b_", st), concat("rt_clo_", st)]
                } else {
                    vec![
                        ar,
                        (&tbl[p1..c2] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        (&tbl[al_wrap((c2 + 1))..sp] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    ]
                }
            }
        }
    }
}

pub fn xa_builtin_info_a(name: Val) -> Val {
    al_or(
        xa_bi_tbl(name, " at:2 append:-1 append-file:2 assoc:2 apply:-1 adler32-update:4 adler32-combine:3 "),
        || xa_word_builtin_info(name)
    )
}

/// Builtin table partition (`b*`): byte/bytes primitives mapped to `(arity direct-rt-label closure-rt-label)`.
pub fn xa_builtin_info_b(name: Val) -> Val {
    al_or(
        xa_bi_tbl(name, " byte:2:char_code_at bytes-byte:1 bytes-u32:1 bytes-u64:1 bytes-concat:1 bytes-patch-u32:3 bytes-write-file:3 bytes-u32-at:2 bytes-u64-at:2 bytes-skip-ws:2 bytes-scan-atom:2 bytes-find-byte:3 bytes-find-non-ascii:2 bytes-find-html-special:2 bytes-find-byte-in:4 bytes-find-json-special:3 bytes-skip-json-ws:3 bytes-span-eq:3:string_eq_at bytes-crc32c:3 bytes-to-i64-vec:3 bytes-to-f64-vec:3 bytes-to-i32-vec:3 bytes-to-f32-vec:3 bytes-from-tvec:3 bytes-i64-at:2 "),
        || xa_word_builtin_info(name)
    )
}

/// Builtin table partition (`c*`): cons/list/char/cli primitives mapped to `(arity direct-rt-label closure-rt-label)`.
pub fn xa_builtin_info_c(name: Val) -> Val {
    al_or(
        xa_bi_tbl(name, " cat:-1:string_append cons:2 car:1 cdr:1 cadr:1 cddr:1 caar:1 cdar:1 char-code:1 char-code-at:2 cli-args:0 crc32c-u8-vec:4 crc32c-str:4 crc32-ieee-u8-vec:4 crc32-ieee-str:4 "),
        || xa_word_builtin_info(name)
    )
}

/// Builtin table partition (`e*`): equality, element access, and error mapped to runtime labels.
pub fn xa_builtin_info_e(name: Val) -> Val {
    xa_bi_tbl(name, " eq:2 equal:2 elt:2 error:-1 ext-bytes-p:1:rt_ext_bytes_p:rt_clo_ext_bytes_p ext-bytes-from-str:1:rt_ext_bytes_from_str:rt_clo_ext_bytes_from_str ext-bytes-len:1:rt_ext_bytes_len:rt_clo_ext_bytes_len ext-bytes-u8-at:2:rt_ext_bytes_u8_at:rt_clo_ext_bytes_u8_at ext-bytes-u16-at:2:rt_ext_bytes_u16_at:rt_clo_ext_bytes_u16_at ext-bytes-u32-at:2:rt_ext_bytes_u32_at:rt_clo_ext_bytes_u32_at ext-bytes-i64-at:2:rt_ext_bytes_i64_at:rt_clo_ext_bytes_i64_at ext-bytes-u64-at:2:rt_ext_bytes_u64_at:rt_clo_ext_bytes_u64_at ext-bytes-slice:3:rt_ext_bytes_slice:rt_clo_ext_bytes_slice ext-bytes-to-str:3:rt_ext_bytes_to_str:rt_clo_ext_bytes_to_str ext-bytes-crc32c:4:rt_ext_bytes_crc32c:rt_clo_ext_bytes_crc32c ext-bytes-eq:2:rt_ext_bytes_eq:rt_clo_ext_bytes_eq ext-bytes-eq-str-at:3:rt_ext_bytes_eq_str_at:rt_clo_ext_bytes_eq_str_at ext-bytes-cmp-str-range:4:rt_ext_bytes_cmp_str_range:rt_clo_ext_bytes_cmp_str_range ext-bytes-f32-dot-at:4:rt_ext_bytes_f32_dot_at:rt_clo_ext_bytes_f32_dot_at ext-bytes-f32-l2-at:4:rt_ext_bytes_f32_l2_at:rt_clo_ext_bytes_f32_l2_at ext-bytes-f32-dot-batch:9 ext-bytes-f32-certify-slab:5 ext-bytes-f32-beam-search:4 ")
}

/// Builtin table partition (`fx*`): tagged fixnum arithmetic, comparisons, and bitwise ops.
pub fn xa_builtin_info_fx(name: Val) -> Val {
    al_or(
        xa_bi_tbl(name, " fx+:2:fx_add fx-:-1:rt_b_fx_sub_v:rt_clo_fx_sub fx*:2:fx_mul fx/:2:fx_div fxmod:2:fx_mod fx<:2:fx_lt fx>:2:fx_gt fx<=:2:fx_le fx>=:2:fx_ge fx=:2:fx_eq fxand:2 fxor:2 fxxor:2 fxshl:2 fxshr:2 "),
        || xa_word_builtin_info(name)
    )
}

/// Builtin table partition (`f64*`): scalar f64 math and unboxed f64-vec SIMD/vector ops.
pub fn xa_builtin_info_f64(name: Val) -> Val {
    al_or(
        xa_bi_tbl(name, " f64-vec-from-list:1 f64-vec-len:1 f64-vec-ref:2 f64-vec-dot:2 f64-vec-add:2 f64-vec-mul:2 f64-vec-scale:2 f64-vec-sum:1 f64:1 f64->int:1 f64->str:1 f64p:1 f64+:2:f64_add f64-:2:f64_sub f64*:2:f64_mul f64/:2:f64_div f64sqrt:1:f64_sqrt f64-floor:1 f64-ceil:1 f64-trunc:1 f64-fma:3 f64<:2:f64_lt f64>:2:f64_gt f64=:2:f64_eq f64-vec-axpy:3 f64-vec-set:3 f64-vecp:1 f64-vec-filter-sel:5 f64-vec-scatter-add:5 f64-vec-mul-add1:3 f64-vec-scatter-add2:6 f64-vec-dot-sel:3 f64-vec-mask-filter:6 f64-vec-mask-dot:4 f64-beam-reset:4 f64-beam-merge:7 f64-beam-pop:2 f64-beam-sort:3 "),
        || xa_word_builtin_info(name)
    )
}

/// Builtin table partition (`f32*`): binary32 arithmetic and unboxed vector operations.
pub fn xa_builtin_info_f32(name: Val) -> Val {
    al_or(
        xa_bi_tbl(name, " f32-fma:3 f32-vec-make:2 f32-vec-from-list:1 f32-vecp:1 f32-vec-len:1 f32-vec-ref:2 f32-vec-set:3 f32-vec-dot:2 f32-vec-add:2 f32-vec-scale:2 f32-vec-sum:1 f32-vec-dot-batch:8 f32-vec-dot-rows:7 f32-vec-dot-at:5 f32-beam-step:10 f32-beam-search:10 f32-vec-rng-select:10 "),
        || xa_word_builtin_info(name)
    )
}

/// Builtin table partition (`ffi-*`): foreign memory and null-pointer primitives.
pub fn xa_builtin_info_ffi(name: Val) -> Val {
    if ((!stringp(name)) ||
        (name.len() < 5) ||
        (!(al_truthy(&(string_eq_at(name, 0, "ffi-"))))) ||
        (string_find(name, " ", 0) >= 0) ||
        (string_find(name, ":", 0) >= 0)) {
        None
    } else {
        let tbl = " null-ptr:0 ptr-null?:1 ptr-add:2 read-bytes:2 read-bytes-into!:3 write-bytes:3 crc32c:2 xxh64:3 find-byte:4 read-str:2 read-cstr:2 read-i64:2 read-i64-fx:2 write-i64:3 read-i32:2 read-u32:2 write-i32:3 read-f64:2 write-f64:3 read-f32:2 write-f32:3 read-u32-be:2 write-u32-be:3 read-u64-be:2 write-u64-be:3 alloc-buf:1 free-buf:2 state-get:0 state-set:1 handle-new:1 handle-get:1 handle-set:2 handle-take:1 handle-put:2 handle-poison:1 handle-free:1 handle-valid-p:1 ext-bytes-wrap:1 secret-alloc:1 zeroize!:2 read-u8:2 write-u8:3 memcpy:3 find-json-special:3 skip-json-ws:3 memset:3 span-eq:3 copy-at:5 scan-copy-json-str:6 parse-i64-to:5 parse-f64-to:5 memeq:5 read-leb128-to:5 read-zigzag-to:5 read-zigzag-array:5 write-leb128:4 write-zigzag:4 write-i64-dec:4 write-zigzag-from:5 write-zigzag-array:5 read-f64-vec:2 read-f64-vec-into!:3 write-f64-vec:3 read-i64-vec:2 write-i64-vec:3 read-i32-vec:2 read-i32-vec-into!:3 write-i32-vec:3 f64-dot-ptr:3 f64-dot-norm-ptr:3 ";
        let pat = concat(" ", concat((&name[4..name.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ":"));
        let pos = string_find(tbl, pat, 0);
        if (pos < 0) {
            None
        } else {
            let ar = al_wrap((al_at(tbl, al_wrap((pos + pat.len()))) - 48));
            let st = xa_bi_stem_u(name, 4, name.len(), None);
            vec![ar, concat("rt_ffi_", st), concat("rt_clo_ffi_", st)]
        }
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
            49 => {
                xa_word_builtin_info(name)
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
    xa_bi_tbl(name, " fd-open:3 fd-close:1 fd-size:1 fd-pread:3 fd-pwrite:3 fd-write-append:2 fd-pread-u8:3 fd-pwrite-u8:5 fd-pwrite-u8-slice:5:rt_b_fd_pwrite_u8:rt_clo_fd_pwrite_u8_slice fd-fdatasync:1 fd-ftruncate:2 fd-fallocate:3 fd-fallocate-keep-size:3 fd-fsync-dir:1 fd-flock:2 fd-mmap-ro:3 fd-munmap:1 fd-mmap-len:1 fd-mmap-read-u8:3 fd-mmap-read-i64:2 fd-mmap-read-i64-vec:3 fd-mmap-read-f64-vec:3 fd-mmap-read-i32-vec:3 fd-mmap-read-f32-vec:3 ")
}

/// Builtin table partition (`m*`): HAMT map, actor monitor, mmap, and list member ops.
pub fn xa_builtin_info_m(name: Val) -> Val {
    xa_bi_tbl(name, " mod:2:rt_mod2:rt_clo_mod member:2 make-map:0 map:-1:rt_b_map_new:rt_clo_map make-pid:2 map-get:2 map-put:3 map-has:2 map-del:2 map-len:1 mut-bytes-p:1:rt_mut_bytes_p:rt_clo_mut_bytes_p mut-bytes-len:1:rt_mut_bytes_len:rt_clo_mut_bytes_len mut-bytes-u8-at:2:rt_mut_bytes_u8_at:rt_clo_mut_bytes_u8_at mut-bytes-u16-at:2:rt_mut_bytes_u16_at:rt_clo_mut_bytes_u16_at mut-bytes-u32-at:2:rt_mut_bytes_u32_at:rt_clo_mut_bytes_u32_at mut-bytes-i64-at:2:rt_mut_bytes_i64_at:rt_clo_mut_bytes_i64_at mut-bytes-set-u8!:3:rt_mut_bytes_set_u8:rt_clo_mut_bytes_set_u8 mut-bytes-set-u16!:3:rt_mut_bytes_set_u16:rt_clo_mut_bytes_set_u16 mut-bytes-set-u32!:3:rt_mut_bytes_set_u32:rt_clo_mut_bytes_set_u32 mut-bytes-set-i64!:3:rt_mut_bytes_set_i64:rt_clo_mut_bytes_set_i64 mut-bytes-fill!:4:rt_mut_bytes_fill:rt_clo_mut_bytes_fill mut-bytes-copy-from!:5:rt_mut_bytes_copy_from:rt_clo_mut_bytes_copy_from mut-bytes-swizzle4!:6:rt_mut_bytes_swizzle4:rt_clo_mut_bytes_swizzle4 mut-bytes-color-conv!:9:rt_mut_bytes_color_conv:rt_clo_mut_bytes_color_conv mut-bytes-png-unfilter-row!:9:rt_mut_bytes_png_unfilter:rt_clo_mut_bytes_png_unfilter mut-bytes-yuv420-to-rgba!:9:rt_mut_bytes_yuv420_to_rgba:rt_clo_mut_bytes_yuv420_to_rgba map-keys:1 mapp:1 map-from-pairs:1 map-merge:2 map-fold:3 monitor:1 mmap-file:1 ")
}

/// Builtin table partition (`n*`): null/not/number predicates, nth, and distributed node ops.
pub fn xa_builtin_info_n(name: Val) -> Val {
    xa_bi_tbl(name, " null:1 not:1 numberp:1 nth:2 number-to-string:1 node-listen:2 node-connect:3 ")
}

/// Builtin table partition (`p*`): pair/pid predicates, I/O print, parallel map/fold, and Lisp parser.
pub fn xa_builtin_info_p(name: Val) -> Val {
    xa_bi_tbl(name, " put:3 pairp:1 print:-1 print-err:-1 pidp:1 pmap:2 pmap-vec:2 pfold:4 parse-lisp:1 proc-spawn:1 proc-write:2 proc-read-line:1 proc-wait:1 ")
}

/// Builtin table partition (`r*`): list reverse, file/stdin reads, and actor mailbox recv.
pub fn xa_builtin_info_r(name: Val) -> Val {
    xa_bi_tbl(name, " reverse:1 read-file:1 read-line:0 recv:0 recv-timeout:1 ")
}

/// Builtin table partition (`st*`): string inspection, search, join, and conversion primitives.
pub fn xa_builtin_info_st(name: Val) -> Val {
    al_or(
        xa_bi_tbl(name, " strbuf-new:1 strbufp:1 strbuf-len:1 strbuf-push-byte!:2 strbuf-push-str!:2 strbuf-push-slice!:4 strbuf-push-backref!:3 strbuf-push-i64!:2 strbuf-to-str:1 strbuf-clear!:1 str:1 stringp:1 string-length:1 string-ref:2 string-append:-1 string-downcase:1 string-to-symbol:1 string-to-number:1 string-eq-at:3 string-find:3 string-join:2 "),
        || xa_word_builtin_info(name)
    )
}

/// Builtin table partition (`sy*`): symbol conversions and Linux filesystem/process syscalls.
pub fn xa_builtin_info_sy(name: Val) -> Val {
    xa_bi_tbl(name, " sym:1 symbolp:1 symbol-to-string:1 sys-argv:0 sys-stat:1 sys-random-bytes:1 sys-lstat:1 sys-readlink:1 sys-getcwd:0 sys-mkdir:1 sys-rename:2 sys-unlink:1 sys-time-ns:0 sys-wall-seconds:0 sys-readdir:1 sys-exec:2 sys-fd-read-ptr:3 sys-fd-read-exact-ptr:3 sys-fd-write-ptr:3 sys-fd-read-bytes:2 sys-fd-write-bytes:4 ")
}

/// Builtin table partition (`sl*`): zero-copy string slice primitives.
pub fn xa_builtin_info_sl(name: Val) -> Val {
    xa_bi_tbl(name, " slice:3 slicep:1 slice-len:1 slice-ref:2 slice-to-string:1 slice-to-symbol:1 slice-eq:2 ")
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
                    xa_word_builtin_info(name)
                }
            }
            _ => {
                None
            }
        }
    }
}

/// Builtin table partition (`v*`): boxed polymorphic vector primitives and family-polymorphic vector ops.
pub fn xa_builtin_info_v(name: Val) -> Val {
    al_or(
        xa_bi_tbl(name, " vec:-1 vec-ref:2 vec-set:3 vec-len:1 vecp:1 vec-append:2:vecx_append vec-push:2:vecx_push vec-sub:3:vecx_sub vec-take:2:vecx_take vec-drop:2:vecx_drop vec-tail:1:vecx_tail "),
        || xa_word_builtin_info(name)
    )
}

/// Builtin table partition (`i32*`): unboxed i32-vec constructors, element ops, and reductions.
pub fn xa_builtin_info_i32(name: Val) -> Val {
    xa_bi_tbl(name, " i32-vec-make:2 i32-vec-from-list:1 i32-vecp:1 i32-vec-len:1 i32-vec-ref:2 i32-vec-set:3 i32-vec-add:2 i32-vec-dot:2 i32-vec-sum:1 i32-vec-filter-range:5 i32-vec-hist:4 i32-vec-pack-cond:7 i32-vec-filter-sel:4 i32-vec-mask-range:5 i32-vec-argon2-fill-block:7 i32-vec-vp8l-xform:6 i32-vec-jpeg-idct8x8:5 ")
}

/// Builtin table partition (`i*`): `int` conversion, the exact-integer predicate, unboxed `i64-vec*`, and fallback to `i32-vec*`.
pub fn xa_builtin_info_i(name: Val) -> Val {
    al_or(
        xa_bi_tbl(name, " int:1 integerp:1:numberp i64-vec-make:2 i64-vec-from-list:1 i64-vec-len:1 i64-vec-ref:2 i64-vec-set:3 i64-vec-sum:1 i64-vecp:1 i64-vec-radix-part8:4 i64-vec-count-distinct-sel:2 i64-vec-hash-sum:4 i64-vec-ntt:4 i64-vec-pqmul:4 i64-vec-ecc:4 i64-vec-jpeg-fdct8x8:7 i64-popcnt:1 i64-ctz:1 i64-clz:1 "),
        || xa_builtin_info_i32(name)
    )
}

/// Builtin table partition (`u8*`): unboxed byte-vector (`u8-vec`) constructors, indexing, byte and 2D rectangle
/// copies, find, sum, and the compact-code row scans.
pub fn xa_builtin_info_u8(name: Val) -> Val {
    al_or(
        xa_bi_tbl(name, " u8-vec-make:2 u8-vec-from-list:1 u8-vecp:1 u8-vec-len:1 u8-vec-ref:2 u8-vec-set:3 u8-vec-copy-str:3 u8-vec-copy-str-2d:5 u8-vec-blit-2d:8 u8-vec-u16-at:2 u8-vec-u32-at:2 u8-vec-u56-at:2 u8-vec-set-u16:3 u8-vec-set-u32:3 u8-vec-set-u56:3 u8-vec-copy:5 u8-vec-fill:4 u8-vec-eq-range:5 u8-vec-byte-op:8 u8-vec-lut256:6 u8-vec-swizzle4:6 u8-vec-deinterleave:7 u8-vec-interleave:7 u8-vec-macc-u8:8 u8-vec-resample-h:8 u8-vec-resample-v16:8 u8-vec-png-unfilter-row:9 u8-vec-vp8-lpf:6 u8-vec-find:3 u8-vec-sum:1 u8-vec-hamming-rows:6 u8-vec-adc-rows:6 "),
        || xa_word_builtin_info(name)
    )
}

/// Builtin table partition (`u*`): Unix-domain socket I/O primitives with fallback to `u8-vec*`.
pub fn xa_builtin_info_u(name: Val) -> Val {
    al_or(
        xa_bi_tbl(name, " unix-listen:1 unix-accept:1 unix-connect:1 unix-read-line:1 unix-read-line-bounded:3 unix-write:2 unix-write-bounded:3 unix-close:1 uring-probe:0 uring-batch-pwrite-sync:4 uring-batch-pread-u8:3 uring-open:1 uring-close:1 uring-ring-pwrite-sync:5 uring-ring-pread-u8:4 "),
        || xa_builtin_info_u8(name)
    )
}

/// Builtin table partition (`__*`): internal compiler runtime hooks for `recv-match`, `par-let`, and `future`.
pub fn xa_builtin_info_under(name: Val) -> Val {
    xa_bi_tbl(name, " __xa_recv_stash_take:0:recv_stash_take __xa_recv_stash_put:1:recv_stash_put __xa_recv_deadline:1:recv_deadline __xa_recv_mbox_raw:1:recv_mbox_raw __xa_par_run:1:par_run __xa_par_vec:-1:vec __xa_par_ref:2:vec_ref __xa_future:1:future ")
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

/// Predicate testing whether a type symbol or string carries the `!` uniqueness-ownership prefix.
pub fn xa_type_is_unique_p(typ: Val) -> Val {
    if al_truthy(&(xa_nt_ntu_p(typ))) {
        true
    } else if (symbolp(typ) || stringp(typ)) {
        let s = (if stringp(typ) { typ } else { typ.to_string() });
        ((s.len() > 0) && (al_at(s, 0) == 33))
    } else if (pairp(typ) && symbolp(head(typ))) {
        let s = head(typ).to_string();
        ((s.len() > 0) && (al_at(s, 0) == 33))
    } else {
        None
    }
}

/// Strips the `!` prefix and enforces that only FBIP-capable container types carry uniqueness annotations.
pub fn xa_type_unique_base(typ: Val) -> Val {
    if al_truthy(&(xa_nt_ntu_p(typ))) {
        xa_type_unique_base(nth(2, typ))
    } else if (symbolp(typ) || stringp(typ)) {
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
        if xa_asm_proper_list_p(typ).is_none() {
            panic!("{}", concat("Type error: invalid unique parameterized type ", typ.to_string()));
        } else {
            let s = head(typ).to_string();
            let base = if (s.len() > 1) {
                string_downcase((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            } else {
                ""
            };
            let argc = xa_list_len(tail(typ));
            if (base == "record") {
                "map"
            } else if (base == "vec") {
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
    xa_str_in(s, "any", "t", "nil", "_", "i64", "int", "fixnum", "f64", "float", "bool", "boolean", "str", "string", "sym", "symbol", "slice", "strbuf", "ext-bytes", "mut-bytes", "f64-vec", "i64-vec", "f32-vec", "i32-vec", "u8-vec", "vec", "vector", "pvec", "map", "pid", "pair", "list", "fn", "function", "values", "struct", "data", "type", "module", "import", "?", "tuple", "future", "or", "record", "dyn")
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
            (!((xa_avl_get(concat("__typ_decl:", s), stbl)).is_none())) ||
            (
                (!((xa_sb_get_val(concat(" ?typmeta:", s), stbl)).is_none())) ||
                (
                    (!((xa_sb_has_p(concat("data:", s), stbl)).is_none())) ||
                    (!((xa_sb_has_p(concat("struct:", s), stbl)).is_none()))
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
            if ((raw.len() == 0) || (string_find(raw, "/", 0) >= 0) || (al_at(raw, 0) == 32)) {
                panic!("{}", concat("Type error: invalid type parameter ", concat(raw, concat(" in ", nstr))));
            } else if (al_at(raw, 0) == 58) {
                panic!("{}", concat("Type error: keyword ", concat(raw, " is not a type parameter")));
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
                } else if (!((xa_sb_has_p(ename, seen_eff)).is_none())) {
                    panic!("{}", concat("Type error: duplicate effect parameter ", concat(raw, concat(" in ", nstr))));
                } else {
                    xa_parse_tparams_ord_loop(tail(ps), nstr, seen_tp, xa_avl_put(ename, true, seen_eff), cons(low, acc))
                }
            } else if al_truthy(&(xa_prim_type_name_p(low))) {
                panic!("{}", concat("Type error: invalid type parameter ", concat(raw, concat(" in ", nstr))));
            } else if (!((xa_sb_has_p(low, seen_tp)).is_none())) {
                panic!("{}", concat("Type error: duplicate type parameter ", concat(low, concat(" in ", nstr))));
            } else {
                xa_parse_tparams_ord_loop(tail(ps), nstr, xa_avl_put(low, true, seen_tp), seen_eff, cons(low, acc))
            }
        }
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

/// Wave-T15 hardening of a declared type, trait or associated type name: a keyword (`:foo`) or a name starting
/// with a space (spellable only as `| x|`) is rejected, so no declaration can collide with a keyword marker or with
/// the reserved space-led encodings of the checker.
pub fn xa_decl_name_bad_p(x: Val) -> Val {
    (
        symbolp(x) &&
        (
            (!x.is_none()) &&
            (
                (x.to_string().len() > 0) &&
                ((al_at(x.to_string(), 0) == 58) || (al_at(x.to_string(), 0) == 32))
            )
        )
    )
}

/// Parses a plain or generic `(Name T1 ... !e ...)` type header (a space-led name fails with the reserved-name
/// diagnostic of `xa-rec-chk-decl-name`, a keyword name as an invalid type name) into
/// `(name arity ordered-params effparams)`; `ordered-params` keeps declaration order with effect parameters
/// marked by their `!` prefix, so arity checks and positional type-argument binding stay uniform.
pub fn xa_parse_type_hdr(hdr: Val, errpfx: Val) -> Val {
    if al_truthy(&(xa_decl_name_bad_p((if pairp(hdr) { head(hdr) } else { hdr })))) {
        let _sp = xa_rec_chk_decl_name((if pairp(hdr) { head(hdr) } else { hdr }).to_string());
        panic!("{}", concat("Type error: invalid type name ", (if pairp(hdr) { head(hdr) } else { hdr }).to_string()));
    } else if symbolp(hdr) {
        vec![string_downcase(hdr.to_string()), 0, None, None]
    } else if (pairp(hdr) && al_truthy(&(xa_asm_proper_list_p(hdr))) && symbolp(head(hdr))) {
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
    } else if (al_truthy(&(xa_asm_proper_list_p(p))) &&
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

/// Wave-T15 keyword hardening of one header element: nil for an ordinary element, `'where` for the `:where` marker
/// that starts a non-empty constraint tail, and an error for an empty `:where` or any other keyword, which is never a
/// type parameter (zero uses in the repository).
pub fn xa_hdr_kw_class(ps: Val) -> Val {
    let p = head(ps);
    if (
        symbolp(p) &&
        ((!p.is_none()) && ((p.to_string().len() > 0) && (al_at(p.to_string(), 0) == 58)))
    ).is_none() {
        None
    } else if (string_downcase(p.to_string()) == ":where").is_none() {
        panic!("{}", concat("Type error: keyword ", concat(p.to_string(), " is not a type parameter")));
    } else if pairp(tail(ps)).is_none() {
        panic!("{}", "Type error: :where needs at least one constraint");
    } else {
        sym("where")
    }
}

/// Validates generic type parameters and `!e` effect parameters on a `def`/`defun` header, separating them into `(tparams effparams)`.
/// A Wave-T15 `:where` tail ends the parameter list; its constraints are read by the trait passes.
pub fn xa_parse_fn_tparams_loop(ps: Val, nstr: Val, seen_tp: Val, seen_eff: Val, tp_acc: Val, eff_acc: Val) -> Val {
    if (ps.is_none() || (pairp(ps) && al_truthy(&(xa_hdr_kw_class(ps))))) {
        vec![reverse(tp_acc), reverse(eff_acc)]
    } else {
        let p = xa_tr_hdr_param_sym(head(ps), nstr);
        if symbolp(p).is_none() {
            panic!("{}", concat("Type error: invalid type parameter ", concat(p.to_string(), concat(" in ", nstr))));
        } else {
            let raw = p.to_string();
            let low = string_downcase(raw);
            if ((raw.len() == 0) || (string_find(raw, "/", 0) >= 0) || (al_at(raw, 0) == 32)) {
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
                } else if (!((xa_sb_has_p(ename, seen_eff)).is_none())) {
                    panic!("{}", concat("Type error: duplicate effect parameter ", concat(raw, concat(" in ", nstr))));
                } else {
                    xa_parse_fn_tparams_loop(tail(ps), nstr, seen_tp, xa_avl_put(ename, true, seen_eff), tp_acc, cons(ename, eff_acc))
                }
            } else if al_truthy(&(xa_prim_type_name_p(low))) {
                panic!("{}", concat("Type error: invalid type parameter ", concat(raw, concat(" in ", nstr))));
            } else if (!((xa_sb_has_p(low, seen_tp)).is_none())) {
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
    } else if (pairp(hdr) && al_truthy(&(xa_asm_proper_list_p(hdr))) && symbolp(head(hdr))) {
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
    } else if (pairp(eff) && al_truthy(&(xa_asm_proper_list_p(eff)))) {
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
    } else if (pairp(eff) && al_truthy(&(xa_asm_proper_list_p(eff)))) {
        xa_parse_fn_type_eff_list(eff, effset, check_scope, 0, None, None)
    } else {
        panic!("{}", concat("Type error: invalid fn effect specifier ", eff.to_string()));
    }
}

/// Trait arity of an associated type name `hs` in macro-expansion `stbl` (before Pass B), or nil.
/// Always nil when `isstypes` is true so post-Pass-B typechecking never defers unnormalized projections.
pub fn xa_mac_assoc_arity(hs: Val, stbl: Val, isstypes: Val) -> Val {
    if (al_truthy(&(isstypes)) || stbl.is_none()) {
        None
    } else {
        let at = xa_avl_get("__assoc_types", stbl);
        if at.is_none() {
            None
        } else {
            let h = xa_avl_get(hs, tail(at));
            if h.is_none() {
                None
            } else {
                tail(h)
            }
        }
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
            (!((xa_sb_has_p(low, tail(hit))).is_none()))
        }
    } else {
        let hit = xa_avl_get("__all_tparams", stbl);
        if hit.is_none() {
            None
        } else {
            (!((xa_sb_has_p(low, tail(hit))).is_none()))
        }
    }
}

/// Tests whether a lowercase name is a struct, ADT or newtype the unit declares with no type parameters, so a bare
/// mention of it in a type position is that declared type.
pub fn xa_tparam_shadowed_p(low: Val, stbl: Val, isstypes: Val) -> Val {
    let td = xa_lookup_tdecl_info(low, stbl, isstypes);
    ((!td.is_none()) && (nth(1, td) == 0))
}

/// `xa-all-tparams-has-p` for a type-name position: a generic declaration's header parameter is implicitly in scope
/// outside its own header, but never over a declared nullary type of the same name (`(struct Foo ...)` next to
/// `(struct (Box foo) ...)` keeps `Foo` meaning the struct); callers consult the enclosing header's own scope first.
pub fn xa_all_tparams_type_p(low: Val, stbl: Val, isstypes: Val) -> Val {
    if al_truthy(&(xa_all_tparams_has_p(low, stbl, isstypes))) {
        (xa_tparam_shadowed_p(low, stbl, isstypes)).is_none()
    } else {
        None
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
        if al_truthy(&(xa_asm_proper_list_p(expr))) {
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
        if (intarg.is_none() && (al_truthy(&(xa_nt_ntu_p(expr))) || al_truthy(&(xa_nt_marker_p(expr))))) {
            xa_is_type_expr_loop(cons(cons(nth(1, expr), None), rem), stbl, isstypes, tpset, allow_alltp, strict)
        } else if (intarg.is_none() && al_truthy(&(xa_bor_type_p(expr)))) {
            xa_is_type_expr_loop(cons(cons(xa_bor_erase(expr), None), rem), stbl, isstypes, tpset, allow_alltp, strict)
        } else if symbolp(expr) {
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
            } else if ((!tpset.is_none()) && (!((xa_sb_has_p(s, tpset)).is_none()))) {
                xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
            } else if (al_truthy(&(allow_alltp)) && al_truthy(&(xa_all_tparams_type_p(s, stbl, isstypes)))) {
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
        } else if (pairp(expr) && al_truthy(&(xa_asm_proper_list_p(expr))) && symbolp(head(expr))) {
            let s = string_downcase(head(expr).to_string());
            let args = tail(expr);
            let argc = xa_list_len(args);
            let td = xa_lookup_tdecl_info(s, stbl, isstypes);
            if al_truthy(&(xa_rec_type_p(expr))) {
                if ((!intarg.is_none()) && al_truthy(&(xa_rec_unique_p(expr)))) {
                    None
                } else {
                    xa_is_type_expr_loop(xa_air_opt_kd_add_ref_aliases(reverse(xa_rec_raw_field_types(expr)), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                }
            } else if al_truthy(&(xa_sym_type_quote_p(expr))) {
                if xa_sym_quote_expr_name(expr).is_none() {
                    None
                } else {
                    xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                }
            } else if ((!intarg.is_none()) && al_truthy(&(xa_eff_list_targ_p(expr)))) {
                xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
            } else if ((!td.is_none()) && (nth(1, td) > 0)) {
                if (nth(1, td) == argc) {
                    xa_is_type_expr_loop(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                } else {
                    None
                }
            } else if (!xa_vecn_parse(expr).is_none()) {
                let pr = xa_vecn_parse(expr);
                if (xa_vecn_len_arg_ok_p(nth(2, pr), stbl, isstypes, tpset, allow_alltp)).is_none() {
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
                    xa_is_type_expr_loop(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                } else {
                    None
                }
            } else if (s == "!map") {
                if (intarg.is_none() && (argc == 2)) {
                    xa_is_type_expr_loop(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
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
                        xa_is_type_expr_loop(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    } else {
                        None
                    }
                } else if (s == "or") {
                    let nn = xa_or_nonnil_args(args, None);
                    if ((argc >= 2) && pairp(nn)) {
                        xa_is_type_expr_loop(xa_air_opt_kd_add_ref_aliases(reverse(nn), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    } else {
                        None
                    }
                } else if ((s == "map") || (s == "pair")) {
                    if (argc == 2) {
                        xa_is_type_expr_loop(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    } else {
                        None
                    }
                } else if ((s == "values") || (s == "tuple")) {
                    if (argc >= 1) {
                        xa_is_type_expr_loop(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    } else {
                        None
                    }
                } else if (((argc == 2) || ((argc == 3) && al_truthy(&(xa_fn_eff_syntax_p(nth(2, args)))))) &&
                    al_truthy(&(xa_asm_proper_list_p(head(args))))) {
                    xa_is_type_expr_loop(xa_air_opt_kd_add_ref_aliases(reverse(head(args)), true, cons(cons(nth(1, args), true), rem)), stbl, isstypes, tpset, allow_alltp, strict)
                } else {
                    None
                }
            } else if al_truthy(&({
                let aar = xa_mac_assoc_arity(s, stbl, isstypes);
                (if al_truthy(&(aar)) { (aar == argc) } else { None })
            })) {
                xa_is_type_expr_loop(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict)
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
    xa_norm_type_validate_core(stk, stbl, isstypes, tpset, allow_alltp, (isstypes.is_none() && (!((xa_avl_get("__xif_partial_fields", stbl)).is_none()))), None)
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
            if al_truthy(&(xa_bor_head_p(s))) {
                let _bb = (if al_truthy(&(intarg)) { panic!("{}", xa_bor_pos_msg()) } else { xa_bor_base(expr) });
                xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
            } else if ((s.len() > 0) && (al_at(s, 0) == 33)) {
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
            } else if (((!tpset.is_none()) && (!((xa_sb_has_p(s, tpset)).is_none()))) ||
                (al_truthy(&(allow_alltp)) && al_truthy(&(xa_all_tparams_type_p(s, stbl, isstypes))))) {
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
        } else if (pairp(expr) && al_truthy(&(xa_asm_proper_list_p(expr))) && symbolp(head(expr))) {
            xa_norm_type_validate_app(expr, intarg, rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
        } else {
            panic!("{}", concat("Type error: invalid type expression ", expr.to_string()));
        }
    }
}

/// Pair arm of `xa-norm-type-validate-core`: validates one parameterized application `(head args ...)` (records,
/// singleton quotes, length-indexed vectors, unique containers, declared generics and builtin constructors) and
/// continues the worklist. Split out so the core walker stays under the function size cap.
pub fn xa_norm_type_validate_app(expr: Val, intarg: Val, rem: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val, partial: Val, pending: Val) -> Val {
    let hs = string_downcase(head(expr).to_string());
    let args = tail(expr);
    let td = xa_lookup_tdecl_info(hs, stbl, isstypes);
    let got = xa_list_len(args);
    if (hs == "__xa_ntbase") {
        xa_norm_type_validate_core(cons(cons(head(args), None), rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
    } else if (al_truthy(&(intarg)) && al_truthy(&(xa_str_in(hs, "__xa_ntu", "__xa_ntb")))) {
        panic!("{}", if (hs == "__xa_ntb") {
    xa_bor_pos_msg()
} else {
    "Type error: uniqueness annotation ! is only allowed at top level"
});
    } else if al_truthy(&(xa_str_in(hs, "__xa_ntu", "__xa_ntb"))) {
        xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
    } else if al_truthy(&(xa_bor_type_p(expr))) {
        let _bb = (if al_truthy(&(intarg)) { panic!("{}", xa_bor_pos_msg()) } else { xa_bor_base(expr) });
        xa_norm_type_validate_core(cons(cons(xa_bor_erase(expr), None), rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
    } else if al_truthy(&(xa_rec_type_p(expr))) {
        xa_norm_type_validate_rec(expr, intarg, rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
    } else if al_truthy(&(xa_sym_type_quote_p(expr))) {
        let _qn = xa_sym_type_quote_name(expr);
        xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
    } else if (!xa_vecn_parse(expr).is_none()) {
        let pr = xa_vecn_parse(expr);
        let _n = xa_vecn_norm_len(pr, expr, stbl, isstypes, tpset, allow_alltp);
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
            xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
        }
    } else if ((!td.is_none()) && (nth(1, td) > 0)) {
        let want = nth(1, td);
        if (!(want == got)) {
            panic!("{}", concat("Type error: Type ", concat(hs, concat(" expects ", concat(want.to_string(), concat((if (want == 1) { " type argument, got " } else { " type arguments, got " }), got.to_string()))))));
        } else {
            xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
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
                xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
            }
        } else if (hs == "or") {
            let nn = xa_or_nonnil_args(args, None);
            if (got < 2) {
                panic!("{}", concat("Type error: Type or expects at least 2 type arguments, got ", got.to_string()));
            } else if nn.is_none() {
                panic!("{}", "Type error: union type or cannot contain only nil");
            } else {
                xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(reverse(nn), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
            }
        } else if ((hs == "map") || (hs == "pair")) {
            if (!(got == 2)) {
                panic!("{}", concat("Type error: Type ", concat(hs, concat(" expects 2 type arguments, got ", got.to_string()))));
            } else {
                xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
            }
        } else if (hs == "values") {
            if (got < 1) {
                panic!("{}", "Type error: Type values expects at least 1 type argument, got 0");
            } else if (al_truthy(&(intarg)) && (!(al_eq(intarg, sym("fnret"))))) {
                panic!("{}", concat("Type error: (values ...) is only allowed as a return type, got ", format_sexp(expr)));
            } else {
                xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
            }
        } else if (hs == "tuple") {
            if (got < 1) {
                panic!("{}", "Type error: tuple expects at least 1 type argument");
            } else {
                xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
            }
        } else if (hs == "fn") {
            if (((!(got == 2)) && (!(got == 3))) || xa_asm_proper_list_p(head(args)).is_none()) {
                panic!("{}", "Type error: invalid fn type specifier");
            } else {
                let _eff = (if (got == 3) { xa_parse_fn_type_eff(nth(2, args), None, None) } else { None });
                xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(
                    reverse(head(args)),
                    true,
                    cons(cons(nth(1, args), sym("fnret")), rem)
                ), stbl, isstypes, tpset, allow_alltp, partial, pending)
            }
        } else {
            panic!("{}", concat("Type error: invalid type expression ", expr.to_string()));
        }
    } else if td.is_none() {
        let aar = xa_mac_assoc_arity(hs, stbl, isstypes);
        if (!aar.is_none()) {
            if (!(aar == got)) {
                panic!("{}", concat("Type error: associated type ", concat(hs, concat(" expects ", concat(aar.to_string(), concat((if (aar == 1) { " type argument, got " } else { " type arguments, got " }), got.to_string()))))));
            } else {
                xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
            }
        } else if al_truthy(&(xa_prim_type_name_p(hs))) {
            panic!("{}", concat("Type error: Type ", concat(hs, concat(" expects 0 type arguments, got ", got.to_string()))));
        } else if al_truthy(&(partial)) {
            xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, true)
        } else {
            panic!("{}", concat("Type error: unknown parameterized type ", hs));
        }
    } else {
        let want = nth(1, td);
        if (!(want == got)) {
            panic!("{}", concat("Type error: Type ", concat(hs, concat(" expects ", concat(want.to_string(), concat((if (want == 1) { " type argument, got " } else { " type arguments, got " }), got.to_string()))))));
        } else {
            xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
        }
    }
}

/// Record arm of `xa-norm-type-validate-app`: parses the field grammar (keys, duplicates, `&open` placement),
/// rejects `!record` below the top level and an undeclared row variable, and queues every field type as a type
/// argument.
pub fn xa_norm_type_validate_rec(expr: Val, intarg: Val, rem: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val, partial: Val, pending: Val) -> Val {
    let pr = xa_rec_parse(expr);
    let rv = xa_rec_p_row(pr);
    let _l = xa_vlin_check_record_fields(xa_rec_raw_field_types(expr));
    if ((!intarg.is_none()) && al_truthy(&(xa_rec_unique_p(expr)))) {
        panic!("{}", "Type error: uniqueness annotation ! is only allowed at top level");
    } else if ((!rv.is_none()) &&
        (!stbl.is_none()) &&
        (if (!tpset.is_none()) { xa_sb_has_p(rv, tpset) } else { None }).is_none() &&
        (if al_truthy(&(allow_alltp)) { xa_all_tparams_has_p(rv, stbl, isstypes) } else { None }).is_none()) {
        panic!("{}", concat("Type error: row variable ", concat(rv, " is not declared in the header")));
    } else {
        xa_norm_type_validate_core(xa_air_opt_kd_add_ref_aliases(reverse(xa_rec_raw_field_types(expr)), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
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

/// Tests whether a normalized runtime type descriptor is the closed-union form `(or m1 m2 ...)`
/// (or the flow-narrowed `(or-inf m1 m2 ...)` variant the mono pass builds on false branches).
pub fn xa_norm_or_desc_p(c: Val) -> Val {
    (pairp(c) && (al_eq(head(c), sym("or")) || al_eq(head(c), sym("or-inf"))))
}

/// Tests whether a normalized runtime type descriptor carries no runtime information (`any`-like), so a
/// union containing it degrades to the unguarded `0` descriptor.
pub fn xa_norm_or_trivial_p(c: Val) -> Val {
    ((c == 0) || ((c == "any") || (c == "bool")))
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
    } else if al_truthy(&(xa_air_h2l_bce_mem_p(c, head(acc)))) {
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

/// Normalizes a closed union type expression's member list to one runtime descriptor, rejecting a repeated
/// singleton symbol member first so an unreachable arm never reaches `case` exhaustiveness.
pub fn xa_norm_or_type_in(ms: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val) -> Val {
    let _d = xa_sym_chk_union_dups(ms);
    xa_norm_or_members(ms, stbl, isstypes, tpset, allow_alltp, cons(None, None))
}

/// Tests whether a raw type is a bare symbol naming one of the enclosing header's own type parameters, which a
/// same-named newtype must not capture inside that header's scope.
pub fn xa_norm_own_tparam_p(typ: Val, tpset: Val) -> Val {
    (
        symbolp(typ) &&
        (
            (!typ.is_none()) &&
            ((!tpset.is_none()) && (!((xa_sb_has_p(string_downcase(typ.to_string()), tpset)).is_none())))
        )
    )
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
    } else if al_truthy(&(xa_nt_marker_p(typ))) {
        xa_norm_type_in(nth(1, typ), stbl, isstypes, tpset, allow_alltp)
    } else if (al_truthy(&(xa_nt_ntu_p(typ))) || al_truthy(&(xa_nt_ntb_p(typ)))) {
        xa_norm_type_in(nth(1, typ), stbl, isstypes, tpset, allow_alltp)
    } else if ((!((xa_nt_code_of_raw(typ, stbl)).is_none())) && (xa_norm_own_tparam_p(typ, tpset)).is_none()) {
        xa_nt_norm_code(typ, stbl)
    } else if al_truthy(&(xa_bor_type_p(typ))) {
        xa_norm_type_in(xa_bor_erase(typ), stbl, isstypes, tpset, allow_alltp)
    } else if (!xa_vecn_parse(typ).is_none()) {
        let pr = xa_vecn_parse(typ);
        xa_vecn_desc(nth(0, pr), xa_vecn_norm_len(pr, typ, stbl, isstypes, tpset, allow_alltp))
    } else if al_truthy(&(xa_rec_type_p(typ))) {
        let _l = xa_vlin_check_record_fields(xa_rec_raw_field_types(typ));
        xa_rec_code(typ, vec![stbl, isstypes, tpset, allow_alltp])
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
        if (((!tpset.is_none()) && (!((xa_sb_has_p(s, tpset)).is_none()))) ||
            (al_truthy(&(allow_alltp)) && al_truthy(&(xa_all_tparams_type_p(s, stbl, isstypes))))) {
            0
        } else if (al_truthy(&(xa_num_prim_name_p(s))) &&
            ((!((xa_lookup_tdecl_info(s, stbl, isstypes)).is_none())) ||
                al_truthy(&(xa_tdecl_any_p(s, stbl))))) {
            concat("struct:", s)
        } else {
            xa_norm_sym_type(s)
        }
    } else if (pairp(typ) && symbolp(head(typ))) {
        let hs = string_downcase(head(typ).to_string());
        let td = xa_lookup_tdecl_info(hs, stbl, isstypes);
        if al_truthy(&(xa_sym_type_quote_p(typ))) {
            xa_sym_type_quote_norm(typ)
        } else if ((!td.is_none()) && (nth(1, td) > 0)) {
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
    } else if (s == "ext-bytes") {
        "ext-bytes"
    } else if (s == "mut-bytes") {
        "mut-bytes"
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
    } else if (typ == "i64b") {
        "int"
    } else if al_truthy(&(xa_nt_code_p(typ))) {
        xa_nt_code_name(typ)
    } else if stringp(typ) {
        if al_truthy(&(xa_sym_lit_p(typ))) {
            xa_sym_disp(typ)
        } else {
            typ
        }
    } else if pairp(typ) {
        xa_typ_desc_name(typ)
    } else {
        "any"
    }
}

/// Formats a compound runtime type descriptor (`(or m ...)`, `(or-inf m ...)`, `(opt . inner)`) for diagnostics.
pub fn xa_typ_desc_name(typ: Val) -> Val {
    if (al_eq(head(typ), sym("or")) || al_eq(head(typ), sym("or-inf"))) {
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

/// Exact-integer and numeric widening of the mono pass's descriptors: `i64 <: int <: num` and `f64 <: num`
/// hold one way only; signed 62..64-bit integer literals (`"i64b"`) widen to `i64`, `int`, and `num` (matching
/// the `allowbig` codegen path) without matching non-numeric types or nominal newtypes.
pub fn xa_typ_num_widen_ok_p(t1: Val, t2: Val) -> Val {
    if (t2 == "num") {
        ((t1 == 1) || ((t1 == "i64b") || ((t1 == "int") || ((t1 == "f64") || (t1 == "num")))))
    } else if (t2 == "int") {
        ((t1 == 1) || ((t1 == "i64b") || (t1 == "int")))
    } else if (t2 == 1) {
        (t1 == "i64b")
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
    } else if al_truthy(&(xa_sym_widen_ok_p(t1, t2))) {
        true
    } else if (al_truthy(&(xa_typ_rec_code_p(t1))) || al_truthy(&(xa_typ_rec_code_p(t2)))) {
        (if al_truthy(&(xa_typ_map_like_p(t1))) { xa_typ_map_like_p(t2) } else { None })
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
    } else if ((head(ftypes) == "f64") ||
        (al_truthy(&(xa_nt_code_p(head(ftypes)))) && (xa_nt_code_cls(head(ftypes)) == "f"))) {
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
    } else if ((head(ftypes) == 1) ||
        (head(ftypes) == "i64") ||
        (al_truthy(&(xa_nt_code_p(head(ftypes)))) && (xa_nt_code_cls(head(ftypes)) == "i"))) {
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
        if ((hname == "ffi-null-ptr") || (hname == "sys-wall-seconds")) {
            1
        } else {
            0
        }
    } else if (argc == 1) {
        if al_truthy(&(xa_str_in(hname, "fx-", "string-length", "char-code", "length", "vec-len", "len", "map-len", "pvec-len", "slice-len", "f64-vec-len", "i64-vec-len", "f32-vec-len", "i32-vec-len", "u8-vec-len", "u8-vec-sum", "strbuf-len", "ffi-alloc-buf", "ffi-secret-alloc", "ffi-handle-new", "ffi-handle-poison", "ffi-handle-free", "ffi-handle-valid-p", "ext-bytes-len", "mut-bytes-len", "i64-popcnt", "i64-ctz", "i64-clz"))) {
            1
        } else {
            0
        }
    } else if (argc == 2) {
        if (al_truthy(&(xa_word_pure2_p(hname))) ||
            al_truthy(&(xa_str_in(hname, "fx-", "fx+", "fx*", "fx/", "fxmod", "fxand", "fxor", "fxxor", "fxshl", "fxshr", "char-code-at", "byte", "bytes-skip-ws", "bytes-scan-atom", "bytes-find-html-special", "slice-ref", "i32-vec-ref", "u8-vec-ref", "i64-vec-count-distinct-sel", "ffi-ptr-add", "ffi-read-i64", "ffi-read-i64-fx", "ffi-read-i32", "ffi-read-u32", "ffi-read-u32-be", "ffi-read-u8", "ffi-crc32c", "ffi-zeroize!", "ffi-handle-set", "ffi-handle-put", "ext-bytes-u8-at", "ext-bytes-u16-at", "ext-bytes-u32-at", "mut-bytes-u8-at", "mut-bytes-u16-at", "mut-bytes-u32-at")))) {
            1
        } else {
            0
        }
    } else if (argc == 3) {
        if al_truthy(&(xa_str_in(hname, "string-find", "bytes-find-byte", "bytes-crc32c", "u8-vec-find", "ffi-write-bytes", "adler32-combine", "bytes-find-json-special", "bytes-skip-json-ws", "ffi-find-json-special", "ffi-skip-json-ws", "sys-fd-read-ptr", "sys-fd-read-exact-ptr", "sys-fd-write-ptr", "ffi-memcpy", "ffi-memset", "ffi-write-f64-vec", "ffi-write-i64-vec", "ffi-write-i32-vec"))) {
            1
        } else {
            0
        }
    } else if (argc == 4) {
        if al_truthy(&(xa_str_in(hname, "bytes-find-byte-in", "sys-fd-write-bytes", "crc32c-u8-vec", "crc32c-str", "crc32-ieee-u8-vec", "crc32-ieee-str", "adler32-update", "ffi-write-leb128", "ffi-write-zigzag", "ffi-write-i64-dec", "ffi-find-byte", "ext-bytes-crc32c", "ext-bytes-cmp-str-range"))) {
            1
        } else {
            0
        }
    } else if ((argc == 5) &&
        al_truthy(&(xa_str_in(hname, "ffi-copy-at", "ffi-parse-i64-to", "ffi-parse-f64-to", "ffi-read-leb128-to", "ffi-read-zigzag-to", "ffi-read-zigzag-array", "ffi-write-zigzag-from", "ffi-write-zigzag-array")))) {
        1
    } else if ((argc == 6) && (hname == "ffi-scan-copy-json-str")) {
        1
    } else {
        0
    }
}

/// Builtin gradual-type return table partition for boolean (`"bool"`) predicates and comparisons by arity.
pub fn xa_typ_builtin_ret_bool(hname: Val, argc: Val) -> Val {
    if ((argc == 3) &&
        al_truthy(&(xa_str_in(hname, "bytes-span-eq", "ffi-span-eq", "ext-bytes-eq-str-at")))) {
        "bool"
    } else if ((argc == 5) && al_truthy(&(xa_str_in(hname, "ffi-memeq", "ext-bytes-f32-certify-slab")))) {
        "bool"
    } else if (argc == 1) {
        if al_truthy(&(xa_str_in(hname, "null", "not", "pairp", "numberp", "integerp", "fixnump", "stringp", "symbolp", "vecp", "pvecp", "mapp", "pidp", "slicep", "f64p", "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp", "strbufp", "ext-bytes-p", "mut-bytes-p", "functionp", "futurep", "unix-close", "ffi-ptr-null?", "shm-ring-close", "secret-slot-live-p"))) {
            "bool"
        } else {
            0
        }
    } else if (argc == 2) {
        if al_truthy(&(xa_str_in(hname, "eq", "equal", "map-has", "has", "slice-eq", "ext-bytes-eq", "unix-write", "fx<", "fx>", "fx<=", "fx>=", "fx=", "f64<", "f64>", "f64=", "<", ">", "<=", ">=", "="))) {
            "bool"
        } else {
            0
        }
    } else if ((argc == 5) && (hname == "u8-vec-eq-range")) {
        "bool"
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
        if al_truthy(&(xa_str_in(hname, "substring", "sub", "bytes-from-tvec", "ext-bytes-to-str"))) {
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
            } else if (((argc == 2) &&
                    al_truthy(&(xa_str_in(hname, "ffi-read-u64-be", "ext-bytes-i64-at", "ext-bytes-u64-at", "mut-bytes-i64-at")))) ||
                ((argc == 3) && (hname == "ffi-xxh64"))) {
                "int"
            } else if (((argc == 1) && al_truthy(&(xa_str_in(hname, "ext-bytes-from-str", "ffi-ext-bytes-wrap")))) ||
                ((argc == 3) && (hname == "ext-bytes-slice"))) {
                "ext-bytes"
            } else if (((argc == 3) &&
                    al_truthy(&(xa_str_in(hname, "mut-bytes-set-u8!", "mut-bytes-set-u16!", "mut-bytes-set-u32!", "mut-bytes-set-i64!")))) ||
                ((argc == 4) && (hname == "mut-bytes-fill!")) ||
                ((argc == 5) && (hname == "mut-bytes-copy-from!")) ||
                ((argc == 6) && (hname == "mut-bytes-swizzle4!")) ||
                ((argc == 9) &&
                    al_truthy(&(xa_str_in(hname, "mut-bytes-color-conv!", "mut-bytes-png-unfilter-row!", "mut-bytes-yuv420-to-rgba!"))))) {
                "mut-bytes"
            } else if (((argc == 1) && al_truthy(&(xa_str_in(hname, "strbuf-new", "strbuf-clear!")))) ||
                al_truthy(&(xa_strbuf_update_p(hname, argc)))) {
                "strbuf"
            } else if (((argc == 1) &&
                    al_truthy(&(xa_str_in(hname, "f64", "f64sqrt", "f64-floor", "f64-ceil", "f64-trunc", "f64-vec-sum", "f32-vec-sum")))) ||
                ((argc == 2) &&
                    al_truthy(&(xa_str_in(hname, "f64+", "f64-", "f64*", "f64/", "f64-vec-ref", "f64-vec-dot", "f32-vec-ref", "f32-vec-dot", "ffi-read-f64", "ffi-read-f32")))) ||
                ((argc == 3) && al_truthy(&(xa_str_in(hname, "ffi-f64-dot-ptr", "f64-vec-dot-sel")))) ||
                ((argc == 4) &&
                    al_truthy(&(xa_str_in(hname, "f64-vec-mask-dot", "ext-bytes-f32-dot-at", "ext-bytes-f32-l2-at")))) ||
                ((argc == 5) && (hname == "f32-vec-dot-at"))) {
                "f64"
            } else if (((argc == 1) && (hname == "f64-vec-from-list")) ||
                ((argc == 2) && al_truthy(&(xa_str_in(hname, "f64-vec-add", "f64-vec-mul", "f64-vec-scale")))) ||
                ((argc == 2) && (hname == "ffi-read-f64-vec")) ||
                ((argc == 3) &&
                    al_truthy(&(xa_str_in(hname, "f64-vec-axpy", "f64-vec-set", "f64-vec-mul-add1", "ffi-read-f64-vec-into!", "fd-mmap-read-f64-vec", "bytes-to-f64-vec")))) ||
                ((argc == 5) && (hname == "f64-vec-scatter-add")) ||
                ((argc == 8) && (hname == "f32-vec-dot-batch")) ||
                ((argc == 9) && (hname == "ext-bytes-f32-dot-batch")) ||
                ((argc == 7) && al_truthy(&(xa_str_in(hname, "f32-vec-dot-rows", "f64-beam-merge")))) ||
                ((argc == 10) && al_truthy(&(xa_str_in(hname, "f32-beam-step", "f32-beam-search")))) ||
                ((argc == 6) && al_truthy(&(xa_str_in(hname, "u8-vec-hamming-rows", "u8-vec-adc-rows")))) ||
                ((argc == 4) && al_truthy(&(xa_str_in(hname, "f64-beam-reset", "ext-bytes-f32-beam-search")))) ||
                ((argc == 2) && (hname == "f64-beam-pop")) ||
                ((argc == 3) && (hname == "f64-beam-sort"))) {
                "f64-vec"
            } else if (((argc == 1) && (hname == "f32-vec-from-list")) ||
                ((argc == 2) && al_truthy(&(xa_str_in(hname, "f32-vec-make", "f32-vec-add", "f32-vec-scale")))) ||
                ((argc == 3) &&
                    al_truthy(&(xa_str_in(hname, "f32-vec-set", "fd-mmap-read-f32-vec", "bytes-to-f32-vec"))))) {
                "f32-vec"
            } else if (((argc == 2) && (hname == "i64-vec-make")) ||
                ((argc == 1) && (hname == "i64-vec-from-list")) ||
                ((argc == 2) && (hname == "ffi-read-i64-vec")) ||
                ((argc == 3) &&
                    al_truthy(&(xa_str_in(hname, "i64-vec-set", "fd-mmap-read-i64-vec", "bytes-to-i64-vec")))) ||
                ((argc == 4) &&
                    al_truthy(&(xa_str_in(hname, "i32-vec-hist", "i64-vec-ntt", "i64-vec-pqmul", "i64-vec-ecc")))) ||
                ((argc == 7) && (hname == "i64-vec-jpeg-fdct8x8"))) {
                "i64-vec"
            } else if (((argc == 1) && (hname == "i32-vec-from-list")) ||
                ((argc == 2) &&
                    al_truthy(&(xa_str_in(hname, "i32-vec-make", "i32-vec-add", "ffi-read-i32-vec")))) ||
                ((argc == 3) &&
                    al_truthy(&(xa_str_in(hname, "i32-vec-set", "ffi-read-i32-vec-into!", "fd-mmap-read-i32-vec", "bytes-to-i32-vec")))) ||
                ((argc == 4) && (hname == "i32-vec-filter-sel")) ||
                ((argc == 5) &&
                    al_truthy(&(xa_str_in(hname, "i32-vec-filter-range", "f64-vec-filter-sel", "i32-vec-jpeg-idct8x8")))) ||
                ((argc == 6) && (hname == "i32-vec-vp8l-xform")) ||
                ((argc == 7) &&
                    al_truthy(&(xa_str_in(hname, "i32-vec-pack-cond", "i32-vec-argon2-fill-block")))) ||
                ((argc == 8) && (hname == "u8-vec-resample-h")) ||
                ((argc == 10) && (hname == "f32-vec-rng-select"))) {
                "i32-vec"
            } else if (((argc == 1) && (hname == "u8-vec-from-list")) ||
                ((argc == 2) &&
                    al_truthy(&(xa_str_in(hname, "u8-vec-make", "ffi-read-bytes", "sys-fd-read-bytes")))) ||
                ((argc == 3) &&
                    al_truthy(&(xa_str_in(hname, "u8-vec-set", "u8-vec-set-u16", "u8-vec-set-u32", "u8-vec-set-u56", "ffi-read-bytes-into!", "fd-mmap-read-u8")))) ||
                ((argc == 4) && (hname == "u8-vec-fill")) ||
                ((argc == 5) &&
                    al_truthy(&(xa_str_in(hname, "i32-vec-mask-range", "u8-vec-copy-str-2d", "u8-vec-copy")))) ||
                ((argc == 6) &&
                    al_truthy(&(xa_str_in(hname, "f64-vec-mask-filter", "u8-vec-lut256", "u8-vec-swizzle4", "u8-vec-vp8-lpf")))) ||
                ((argc == 7) && al_truthy(&(xa_str_in(hname, "u8-vec-deinterleave", "u8-vec-interleave")))) ||
                ((argc == 8) &&
                    al_truthy(&(xa_str_in(hname, "u8-vec-blit-2d", "u8-vec-byte-op", "u8-vec-macc-u8", "u8-vec-resample-v16")))) ||
                ((argc == 9) && (hname == "u8-vec-png-unfilter-row"))) {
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
                xa_word_ret_type(hname, argc)
            }
        }
    }
}

