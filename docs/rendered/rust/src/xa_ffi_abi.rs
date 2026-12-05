// [Alien pure view (rust) | 60 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Construct a normalized extern-c declaration record: (extern-c alien-name c-sym params-typed ret-type).
pub fn xa_ffi_mk_extern(alien_name: Val, c_sym: Val, params_typed: Val, ret_type: Val) -> Val {
    vec![sym("extern-c"), alien_name, c_sym, params_typed, ret_type]
}

/// Construct a normalized export-c declaration record: (export-c c-sym alien-fn params-typed ret-type).
pub fn xa_ffi_mk_export(c_sym: Val, alien_fn: Val, params_typed: Val, ret_type: Val) -> Val {
    vec![sym("export-c"), c_sym, alien_fn, params_typed, ret_type]
}

/// Return the Alien-side binding name of an extern-c declaration.
pub fn xa_ffi_ext_alien_name(d: Val) -> Val {
    nth(1, d)
}

/// Return the logical C linker symbol name of an extern-c declaration.
pub fn xa_ffi_ext_c_sym(d: Val) -> Val {
    nth(2, d)
}

/// Return the typed parameter list ((name . ffi-ty) ...) of an extern-c declaration.
pub fn xa_ffi_ext_params(d: Val) -> Val {
    nth(3, d)
}

/// Return the FFI return type string of an extern-c declaration.
pub fn xa_ffi_ext_ret(d: Val) -> Val {
    nth(4, d)
}

/// Return the logical C linker symbol name of an export-c declaration.
pub fn xa_ffi_exp_c_sym(d: Val) -> Val {
    nth(1, d)
}

/// Return the target Alien function name of an export-c declaration.
pub fn xa_ffi_exp_alien_fn(d: Val) -> Val {
    nth(2, d)
}

/// Return the typed parameter list ((name . ffi-ty) ...) of an export-c declaration.
pub fn xa_ffi_exp_params(d: Val) -> Val {
    nth(3, d)
}

/// Return the FFI return type string of an export-c declaration.
pub fn xa_ffi_exp_ret(d: Val) -> Val {
    nth(4, d)
}

/// Check whether an ASCII byte code is a valid C identifier leading character (`A-Z`, `a-z`, `_`).
pub fn xa_ffi_c_ident_start_p(c: Val) -> Val {
    (((c >= 65) && (c <= 90)) || (((c >= 97) && (c <= 122)) || (c == 95)))
}

/// Check whether an ASCII byte code is a valid C identifier continuation character (`A-Z`, `a-z`, `0-9`, `_`).
pub fn xa_ffi_c_ident_cont_p(c: Val) -> Val {
    al_or(xa_ffi_c_ident_start_p(c), || ((c >= 48) && (c <= 57)))
}

/// Tail-recursively verify every character in `s` from index `i` to `n` is a valid C identifier continuation.
pub fn xa_ffi_c_ident_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if al_truthy(xa_ffi_c_ident_cont_p(al_at(s, i))) {
        xa_ffi_c_ident_loop(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Return true when `s` is a non-empty string matching `^[A-Za-z_][A-Za-z0-9_]*$`.
pub fn xa_ffi_c_ident_p(s: Val) -> Val {
    if (stringp(s).is_none() || (s.len() == 0)) {
        None
    } else if al_truthy(xa_ffi_c_ident_start_p(al_at(s, 0))) {
        xa_ffi_c_ident_loop(s, 1, s.len())
    } else {
        None
    }
}

/// Return true when `--lib-prefix` is empty or a valid C identifier.
pub fn xa_ffi_lib_prefix_valid_p(pfx: Val) -> Val {
    if stringp(pfx) {
        (if (pfx.len() == 0) { true } else { xa_ffi_c_ident_p(pfx) })
    } else {
        None
    }
}

/// Tail-recursively compute the length of a proper list, returning -1 for improper lists.
pub fn xa_ffi_list_len_loop(xs: Val, n: Val) -> Val {
    if xs.is_none() {
        n
    } else if pairp(xs) {
        xa_ffi_list_len_loop(tail(xs), al_wrap((n + 1)))
    } else {
        -1
    }
}

/// Return the length of proper list `xs`, or -1 if `xs` is improper.
pub fn xa_ffi_list_len(xs: Val) -> Val {
    xa_ffi_list_len_loop(xs, 0)
}

/// Test whether string `s` appears in string list `xs`.
pub fn xa_ffi_str_in_p(s: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (s == head(xs)) {
        true
    } else {
        xa_ffi_str_in_p(s, tail(xs))
    }
}

/// Normalize an FFI type token (symbol or string) to a lowercase string, or nil if invalid.
pub fn xa_ffi_type_tok(x: Val) -> Val {
    if symbolp(x) {
        string_downcase(x.to_string())
    } else if stringp(x) {
        string_downcase(x)
    } else {
        None
    }
}

/// Return true when `ty` is in the v1 closed FFI parameter type subset (excludes `void`).
pub fn xa_ffi_param_type_valid_p(ty: Val) -> Val {
    (
        stringp(ty) &&
        (
            (ty == "i64") ||
            (
                (ty == "u64") ||
                (
                    (ty == "i32") ||
                    (
                        (ty == "u32") ||
                        ((ty == "f64") || ((ty == "f32") || ((ty == "bool") || ((ty == "c-ptr") || (ty == "c-str")))))
                    )
                )
            )
        )
    )
}

/// Return true when `ty` is in the v1 closed FFI return type subset (excludes `c-str`).
pub fn xa_ffi_ret_type_valid_p(ty: Val) -> Val {
    (
        stringp(ty) &&
        (
            (ty == "i64") ||
            (
                (ty == "u64") ||
                (
                    (ty == "i32") ||
                    (
                        (ty == "u32") ||
                        ((ty == "f64") || ((ty == "f32") || ((ty == "bool") || ((ty == "c-ptr") || (ty == "void")))))
                    )
                )
            )
        )
    )
}

/// Return true when FFI type `ty` is passed/returned in a floating-point register (`f64` or `f32`).
pub fn xa_ffi_type_is_fpr_p(ty: Val) -> Val {
    ((ty == "f64") || (ty == "f32"))
}

/// Map an FFI boundary type string to its gradual-type normal form (`1`=int/i64, `"f64"`, `"bool"`, `"str"`, `0`=any).
pub fn xa_ffi_type_to_alien_norm(ty: Val) -> Val {
    if ((ty == "i64") || (ty == "u64") || (ty == "i32") || (ty == "u32") || (ty == "c-ptr")) {
        1
    } else if ((ty == "f64") || (ty == "f32")) {
        "f64"
    } else if (ty == "bool") {
        "bool"
    } else if (ty == "c-str") {
        "str"
    } else {
        0
    }
}

/// Extract the lowercased atomic raw type symbol string from `raw-ty`, or nil if absent/compound.
pub fn xa_ffi_raw_type_atom(raw_ty: Val) -> Val {
    if raw_ty.is_none() {
        None
    } else if symbolp(raw_ty) {
        string_downcase(raw_ty.to_string())
    } else if stringp(raw_ty) {
        string_downcase(raw_ty)
    } else {
        None
    }
}

/// Check exact §3.2 Alien type compatibility between an FFI boundary type and an Alien param/return annotation.
pub fn xa_ffi_alien_type_compat_p(ffi_ty: Val, norm_ty: Val, raw_ty: Val, is_ret_p: Val) -> Val {
    let ratom = xa_ffi_raw_type_atom(raw_ty);
    if (al_truthy(is_ret_p) && (ffi_ty == "void")) {
        true
    } else if ((norm_ty == 0) && (ratom.is_none() || (ratom == "any"))) {
        true
    } else if (ffi_ty == "i64") {
        (
            (norm_ty == 1) &&
            (ratom.is_none() || ((ratom == "int") || ((ratom == "i64") || (ratom == "fixnum"))))
        )
    } else if ((ffi_ty == "u64") || (ffi_ty == "c-ptr")) {
        ((norm_ty == 1) && (ratom.is_none() || (ratom == "int")))
    } else if ((ffi_ty == "i32") || (ffi_ty == "u32")) {
        (
            (norm_ty == 1) &&
            (ratom.is_none() || ((ratom == "i64") || ((ratom == "int") || (ratom == "fixnum"))))
        )
    } else if ((ffi_ty == "f64") || (ffi_ty == "f32")) {
        (norm_ty == "f64")
    } else if (ffi_ty == "bool") {
        (norm_ty == "bool")
    } else if (ffi_ty == "c-str") {
        (norm_ty == "str")
    } else {
        None
    }
}

/// Parse and validate a typed FFI parameter list `((p0 ty0) ...)` into `((name . ffi-ty) ...)`.
pub fn xa_ffi_parse_params_loop(ps: Val, seen: Val, acc: Val, ctx: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        if (pairp(p).is_none() || (!(xa_ffi_list_len(p) == 2)) || symbolp(head(p)).is_none()) {
            panic!("{}", concat("FFI error in ", concat(ctx, ": parameter must be (name type)")));
        } else {
            let pnm = head(p).to_string();
            let ty = xa_ffi_type_tok(nth(1, p));
            if al_truthy(xa_ffi_str_in_p(pnm, seen)) {
                panic!("{}", concat("FFI error in ", concat(ctx, concat(": duplicate parameter name ", pnm))));
            } else if (ty == "void") {
                panic!("{}", concat("FFI error in ", concat(ctx, ": void is only allowed as a return type")));
            } else if xa_ffi_param_type_valid_p(ty).is_none() {
                panic!("{}", concat("FFI error in ", concat(ctx, concat(": invalid FFI parameter type ", (nth(1, p)).to_string()))));
            } else {
                xa_ffi_parse_params_loop(tail(ps), cons(pnm, seen), cons(cons(pnm, ty), acc), ctx)
            }
        }
    }
}

/// Parse and validate a top-level `(extern-c alien-name "c_sym" ((p0 ty0) ...) -> ret-ty)` form.
pub fn xa_ffi_parse_extern(form: Val) -> Val {
    if (pairp(form).is_none() || (!(xa_ffi_list_len(form) == 6))) {
        panic!("{}", "FFI error: extern-c requires (extern-c alien-name \"c_sym\" ((p0 ty0) ...) -> ret-ty)");
    } else {
        let aname_sym = nth(1, form);
        let c_sym = nth(2, form);
        let raw_ps = nth(3, form);
        let arrow = nth(4, form);
        let raw_ret = nth(5, form);
        if (symbolp(aname_sym).is_none() || aname_sym.is_none() || al_eq(aname_sym, true)) {
            panic!("{}", "FFI error: extern-c alien-name must be a non-reserved symbol");
        } else if al_truthy({
            let low = string_downcase(aname_sym.to_string());
            (
                (low.len() >= 5) &&
                ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
            )
        }) {
            panic!("{}", concat("FFI error: extern-c alien-name cannot start with __xa_: ", aname_sym.to_string()));
        } else if xa_ffi_c_ident_p(c_sym).is_none() {
            panic!("{}", concat("FFI error: extern-c C symbol must be a valid C identifier: ", c_sym.to_string()));
        } else if (xa_ffi_list_len(raw_ps) < 0) {
            panic!("{}", concat("FFI error in extern-c ", concat(aname_sym.to_string(), ": parameter list must be a proper list")));
        } else if (symbolp(arrow).is_none() || (!(arrow.to_string() == "->"))) {
            panic!("{}", concat("FFI error in extern-c ", concat(aname_sym.to_string(), ": expected -> before return type")));
        } else {
            let ctx = concat("extern-c ", aname_sym.to_string());
            let params = xa_ffi_parse_params_loop(raw_ps, None, None, ctx);
            let rty = xa_ffi_type_tok(raw_ret);
            if (rty == "c-str") {
                panic!("{}", concat("FFI error in ", concat(ctx, ": c-str is param-only and disallowed as return type in v1")));
            } else if xa_ffi_ret_type_valid_p(rty).is_none() {
                panic!("{}", concat("FFI error in ", concat(ctx, concat(": invalid FFI return type ", raw_ret.to_string()))));
            } else {
                xa_ffi_mk_extern(aname_sym.to_string(), c_sym, params, rty)
            }
        }
    }
}

/// Parse and validate a top-level `(export-c "c_sym" alien-fn ((p0 ty0) ...) -> ret-ty)` form.
pub fn xa_ffi_parse_export(form: Val) -> Val {
    if (pairp(form).is_none() || (!(xa_ffi_list_len(form) == 6))) {
        panic!("{}", "FFI error: export-c requires (export-c \"c_sym\" alien-fn ((p0 ty0) ...) -> ret-ty)");
    } else {
        let c_sym = nth(1, form);
        let afn_sym = nth(2, form);
        let raw_ps = nth(3, form);
        let arrow = nth(4, form);
        let raw_ret = nth(5, form);
        if xa_ffi_c_ident_p(c_sym).is_none() {
            panic!("{}", concat("FFI error: export-c C symbol must be a valid C identifier: ", c_sym.to_string()));
        } else if (symbolp(afn_sym).is_none() || afn_sym.is_none() || al_eq(afn_sym, true)) {
            panic!("{}", "FFI error: export-c target function must be a non-reserved symbol");
        } else if (xa_ffi_list_len(raw_ps) < 0) {
            panic!("{}", concat("FFI error in export-c ", concat(c_sym, ": parameter list must be a proper list")));
        } else if (symbolp(arrow).is_none() || (!(arrow.to_string() == "->"))) {
            panic!("{}", concat("FFI error in export-c ", concat(c_sym, ": expected -> before return type")));
        } else {
            let ctx = concat("export-c ", c_sym);
            let params = xa_ffi_parse_params_loop(raw_ps, None, None, ctx);
            let rty = xa_ffi_type_tok(raw_ret);
            if (rty == "c-str") {
                panic!("{}", concat("FFI error in ", concat(ctx, ": c-str is param-only and disallowed as return type in v1")));
            } else if xa_ffi_ret_type_valid_p(rty).is_none() {
                panic!("{}", concat("FFI error in ", concat(ctx, concat(": invalid FFI return type ", raw_ret.to_string()))));
            } else {
                xa_ffi_mk_export(c_sym, afn_sym.to_string(), params, rty)
            }
        }
    }
}

/// Tail-recursively count GPR and FPR arguments in a typed FFI parameter list.
pub fn xa_ffi_count_regs_loop(params: Val, gpr: Val, fpr: Val) -> Val {
    if params.is_none() {
        cons(gpr, fpr)
    } else {
        let ty = tail(head(params));
        if al_truthy(xa_ffi_type_is_fpr_p(ty)) {
            xa_ffi_count_regs_loop(tail(params), gpr, al_wrap((fpr + 1)))
        } else {
            xa_ffi_count_regs_loop(tail(params), al_wrap((gpr + 1)), fpr)
        }
    }
}

/// Enforce v1 register-only C ABI parameter limits (6 GPR + 8 FPR on x86-64; 8 GPR + 8 FPR on AArch64).
pub fn xa_ffi_check_abi_regs(params: Val, isa: Val, ctx: Val) -> Val {
    let rc = xa_ffi_count_regs_loop(params, 0, 0);
    let gpr = head(rc);
    let fpr = tail(rc);
    let max_gpr = (if (isa == "aarch64") { 8 } else { 6 });
    if (gpr > max_gpr) {
        panic!("{}", concat("FFI error in ", concat(ctx, concat(": too many integer/pointer params (", concat(gpr.to_string(), concat(", max ", concat(max_gpr.to_string(), concat(" on ", concat(isa, ")")))))))));
    } else if (fpr > 8) {
        panic!("{}", concat("FFI error in ", concat(ctx, concat(": too many floating-point params (", concat(fpr.to_string(), ", max 8)")))));
    } else {
        true
    }
}

/// Return the 5 logical C lifecycle export names with `--lib-prefix` applied.
pub fn xa_ffi_lifecycle_names(lib_pfx: Val) -> Val {
    vec![
        concat(lib_pfx, "alien_abi_version"),
        concat(lib_pfx, "alien_lib_init"),
        concat(lib_pfx, "alien_lib_thread_detach"),
        concat(lib_pfx, "alien_lib_shutdown"),
        concat(lib_pfx, "alien_last_error")
    ]
}

/// Normalize a logical C symbol name to its target linker symbol name by prepending `sym-pfx`.
pub fn xa_ffi_norm_sym(sym_pfx: Val, c_name: Val) -> Val {
    concat(sym_pfx, c_name)
}

/// Compare two FFI parameter lists for identical boundary type sequences.
pub fn xa_ffi_param_types_eq_p(p1: Val, p2: Val) -> Val {
    if (p1.is_none() && p2.is_none()) {
        true
    } else if (p1.is_none() || p2.is_none()) {
        None
    } else if (tail(head(p1)) == tail(head(p2))) {
        xa_ffi_param_types_eq_p(tail(p1), tail(p2))
    } else {
        None
    }
}

/// Return true when two FFI declarations have identical C parameter types and return type.
pub fn xa_ffi_sigs_equal_p(p1: Val, r1: Val, p2: Val, r2: Val) -> Val {
    (if (r1 == r2) { xa_ffi_param_types_eq_p(p1, p2) } else { None })
}

/// Return the internal runtime namespace prefix ("rt_", "xa_" or "acr_") that C symbol s starts with, or nil:
/// the compiled object defines its runtime routines, trampolines and globals under these prefixes.
pub fn xa_ffi_internal_prefix(s: Val) -> Val {
    if ((s.len() >= 3) &&
        ((&s[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_")) {
        "rt_"
    } else if ((s.len() >= 3) &&
        ((&s[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa_")) {
        "xa_"
    } else if ((s.len() >= 4) &&
        ((&s[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "acr_")) {
        "acr_"
    } else {
        None
    }
}

/// Test whether s is a core libc/libm/loader symbol that a library export must never interpose process-wide.
pub fn xa_ffi_libc_reserved_p(s: Val) -> Val {
    xa_ffi_str_in_p(s, vec![
        "malloc",
        "free",
        "calloc",
        "realloc",
        "reallocarray",
        "posix_memalign",
        "aligned_alloc",
        "memalign",
        "valloc",
        "pvalloc",
        "malloc_usable_size",
        "memcpy",
        "memmove",
        "memset",
        "memcmp",
        "memchr",
        "strlen",
        "strnlen",
        "strcmp",
        "strncmp",
        "strcpy",
        "strncpy",
        "strcat",
        "strdup",
        "strndup",
        "strchr",
        "strrchr",
        "strstr",
        "abort",
        "exit",
        "_exit",
        "_Exit",
        "atexit",
        "at_quick_exit",
        "quick_exit",
        "errno",
        "environ",
        "getauxval",
        "dlopen",
        "dlsym",
        "dlclose",
        "dlerror",
        "dladdr",
        "signal",
        "sigaction",
        "sigprocmask",
        "raise",
        "fork",
        "vfork",
        "execve",
        "execvp",
        "system",
        "getpid",
        "gettid",
        "syscall",
        "setjmp",
        "longjmp",
        "sigsetjmp",
        "siglongjmp",
        "printf",
        "fprintf",
        "sprintf",
        "snprintf",
        "puts",
        "fputs",
        "fwrite",
        "fread",
        "fflush",
        "fopen",
        "fclose",
        "stdin",
        "stdout",
        "stderr",
        "_init",
        "_fini"
    ])
}

/// Explain why an export-c C symbol is reserved (internal runtime namespace, C-reserved identifier, the pthread or
/// runtime-import namespace, or a core libc name whose global definition would interpose the host process), or nil.
pub fn xa_ffi_export_reserved_why(s: Val, pal_imports: Val) -> Val {
    let ip = xa_ffi_internal_prefix(s);
    if (!ip.is_none()) {
        concat("the internal runtime namespace ", ip)
    } else if ((s.len() >= 2) &&
        ((&s[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__")) {
        "a reserved C identifier (leading __)"
    } else if ((s.len() >= 2) && (al_at(s, 0) == 95) && (al_at(s, 1) >= 65) && (al_at(s, 1) <= 90)) {
        "a reserved C identifier (leading _ and an uppercase letter)"
    } else if ((s.len() >= 8) &&
        ((&s[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "pthread_")) {
        "the pthread namespace the runtime imports"
    } else if al_truthy(xa_ffi_str_in_p(s, pal_imports)) {
        "a libc/libSystem symbol the Alien runtime imports"
    } else if al_truthy(xa_ffi_libc_reserved_p(s)) {
        "a core libc/loader symbol (a global definition would interpose it)"
    } else {
        None
    }
}

/// Return the first reserved-name explanation (`<symbol> is reserved: <why>`) among the generated lifecycle symbol
/// names, or nil.
pub fn xa_ffi_lifecycle_reserved_loop(names: Val) -> Val {
    if names.is_none() {
        None
    } else {
        let why = xa_ffi_export_reserved_why(head(names), None);
        if why.is_none() {
            xa_ffi_lifecycle_reserved_loop(tail(names))
        } else {
            concat(head(names), concat(" is reserved: ", why))
        }
    }
}

/// Explain why `--lib-prefix` pfx is reserved, or nil: a leading underscore is reserved for C file-scope identifiers
/// (and turns into a double underscore in Apple Mach-O names), and every generated lifecycle symbol (pfx +
/// alien_lib_init, ...) must pass the export-c reserved-name rules (runtime rt_/xa_/acr_ namespaces, __, _[A-Z],
/// pthread_).
pub fn xa_ffi_lib_prefix_reserved_why(pfx: Val) -> Val {
    if ((!stringp(pfx)) || (pfx.len() == 0)) {
        None
    } else if (al_at(pfx, 0) == 95) {
        "a leading underscore is reserved for C file-scope identifiers"
    } else {
        xa_ffi_lifecycle_reserved_loop(xa_ffi_lifecycle_names(pfx))
    }
}

/// Seed a symbol collision map with a list of normalized reserved/lifecycle symbol names.
pub fn xa_ffi_seed_sym_map(names: Val, sym_pfx: Val, tag: Val, tbl: Val) -> Val {
    if names.is_none() {
        tbl
    } else {
        let nsym = xa_ffi_norm_sym(sym_pfx, head(names));
        let hit = xa_sb_get_val(nsym, tbl);
        if (!hit.is_none()) {
            panic!("{}", concat("FFI error: linker symbol collision on ", nsym));
        } else {
            xa_ffi_seed_sym_map(tail(names), sym_pfx, tag, xa_sb_put(nsym, cons(tag, head(names)), tbl))
        }
    }
}

/// Validate all `(extern-c ...)` declarations for ABI limits, internal runtime namespaces (an rt_/xa_/acr_ import
/// would bind to the object's own routine with the C ABI), duplicate or function-shadowing Alien bindings, and linker
/// symbol collisions.
pub fn xa_ffi_validate_externs_loop(exts: Val, isa: Val, sym_pfx: Val, funs: Val, tbl: Val) -> Val {
    if exts.is_none() {
        tbl
    } else {
        let d = head(exts);
        let anm = xa_ffi_ext_alien_name(d);
        let csym = xa_ffi_ext_c_sym(d);
        let ps = xa_ffi_ext_params(d);
        let rty = xa_ffi_ext_ret(d);
        let nsym = xa_ffi_norm_sym(sym_pfx, csym);
        let akey = concat(" ?extern-c-binding:", string_downcase(anm));
        let ahit = xa_sb_get_val(akey, tbl);
        let ip = xa_ffi_internal_prefix(csym);
        let _rok = xa_ffi_check_abi_regs(ps, isa, concat("extern-c ", anm));
        let hit = xa_sb_get_val(nsym, tbl);
        if (!ip.is_none()) {
            panic!("{}", concat("FFI error: extern-c symbol ", concat(csym, concat(" uses the internal runtime namespace ", ip))));
        } else if ((!ahit.is_none()) &&
            (!((head(ahit) == csym) && al_truthy(xa_ffi_sigs_equal_p(ps, rty, nth(1, ahit), nth(2, ahit)))))) {
            panic!("{}", concat("FFI error: duplicate extern-c binding ", concat(anm, " with a different C symbol or signature")));
        } else if ((!funs.is_none()) && (!(xa_sb_get_val(string_downcase(anm), funs)).is_none())) {
            panic!("{}", concat("FFI error: extern-c binding ", concat(anm, " collides with a defined function")));
        } else if hit.is_none() {
            xa_ffi_validate_externs_loop(tail(exts), isa, sym_pfx, funs, xa_sb_put(akey, vec![csym, ps, rty], xa_sb_put(nsym, vec![sym("extern-c"), ps, rty, anm], tbl)))
        } else if al_eq(head(hit), sym("extern-c")) {
            if al_truthy(xa_ffi_sigs_equal_p(ps, rty, nth(1, hit), nth(2, hit))) {
                xa_ffi_validate_externs_loop(tail(exts), isa, sym_pfx, funs, xa_sb_put(akey, vec![csym, ps, rty], tbl))
            } else {
                panic!("{}", concat("FFI error: conflicting extern-c signatures for C symbol ", csym));
            }
        } else {
            panic!("{}", concat("FFI error: extern-c symbol collides with ", concat(head(hit).to_string(), concat(" symbol ", nsym))));
        }
    }
}

/// Check every `(export-c ...)` parameter type against the target Alien function's normalized and raw types.
pub fn xa_ffi_check_exp_params_loop(ffi_ps: Val, norm_ps: Val, raw_ps: Val, idx: Val, csym: Val, afn: Val) -> Val {
    if ffi_ps.is_none() {
        true
    } else {
        let fty = tail(head(ffi_ps));
        let nty = (if pairp(norm_ps) { head(norm_ps) } else { 0 });
        let rty = (if pairp(raw_ps) { head(raw_ps) } else { None });
        if al_truthy(xa_ffi_alien_type_compat_p(fty, nty, rty, None)) {
            xa_ffi_check_exp_params_loop(tail(ffi_ps), (if pairp(norm_ps) { tail(norm_ps) } else { None }), (if pairp(raw_ps) { tail(raw_ps) } else { None }), al_wrap((idx + 1)), csym, afn)
        } else {
            panic!("{}", concat("FFI error in export-c ", concat(csym, concat(": parameter ", concat(idx.to_string(), concat(" of ", concat(afn, concat(" is incompatible with FFI type ", fty))))))));
        }
    }
}

/// Validate all `(export-c ...)` declarations against target functions, ABI limits, reserved names (internal runtime
/// namespaces, C-reserved identifiers, pthread/runtime imports and core libc symbols), and linker symbol uniqueness.
pub fn xa_ffi_validate_exports_loop(exps: Val, mod_: Val, isa: Val, sym_pfx: Val, funs: Val, ftypes: Val, stypes: Val, utbl: Val, pal_imports: Val, tbl: Val) -> Val {
    if exps.is_none() {
        tbl
    } else {
        let d = head(exps);
        let csym = xa_ffi_exp_c_sym(d);
        let afn = xa_ffi_exp_alien_fn(d);
        let ps = xa_ffi_exp_params(d);
        let rty = xa_ffi_exp_ret(d);
        let nsym = xa_ffi_norm_sym(sym_pfx, csym);
        let why = xa_ffi_export_reserved_why(csym, pal_imports);
        let _why = if why.is_none() {
            true
        } else {
            panic!("{}", concat("FFI error: export-c symbol ", concat(csym, concat(" is reserved: ", why))))
        };
        let _rok = xa_ffi_check_abi_regs(ps, isa, concat("export-c ", csym));
        let hit = xa_sb_get_val(nsym, tbl);
        if (!hit.is_none()) {
            panic!("{}", concat("FFI error: export-c symbol collides with ", concat(head(hit).to_string(), concat(" symbol ", nsym))));
        } else {
            let frec = xa_sb_get_val(afn, funs);
            if frec.is_none() {
                panic!("{}", concat("FFI error in export-c ", concat(csym, concat(": undefined target function ", afn))));
            } else if ((!(xa_sb_get_val(concat(" ?gfntp:", afn), stypes)).is_none()) ||
                (!(xa_sb_get_val(concat(" ?gfneff:", afn), stypes)).is_none())) {
                panic!("{}", concat("FFI error in export-c ", concat(csym, concat(": target function ", concat(afn, " cannot be generic")))));
            } else if al_truthy({
                let rc = xa_cmod_declared_retcnt(afn, mod_);
                (numberp(rc) && (!(rc == 1)))
            }) {
                panic!("{}", concat("FFI error in export-c ", concat(csym, concat(": target function ", concat(afn, " cannot return multiple values")))));
            } else if (!(nth(1, frec) == xa_ffi_list_len(ps))) {
                panic!("{}", concat("FFI error in export-c ", concat(csym, concat(": arity mismatch for ", concat(afn, concat(" (expected ", concat((nth(1, frec)).to_string(), concat(", got ", concat(xa_ffi_list_len(ps).to_string(), ")")))))))));
            } else if (!(xa_sb_get_val(afn, utbl)).is_none()) {
                panic!("{}", concat("FFI error in export-c ", concat(csym, concat(": target function ", concat(afn, " cannot use affine !T types")))));
            } else {
                let ft = (if ftypes.is_none() { None } else { xa_sb_get_val(afn, ftypes) });
                let norm_ps = (if pairp(ft) { head(ft) } else { None });
                let norm_ret = (if pairp(ft) { tail(ft) } else { 0 });
                let raw_rec = (if stypes.is_none() { None } else { xa_sb_get_val(concat(" ?ffi_raw:", afn), stypes) });
                let raw_ps = (if pairp(raw_rec) { head(raw_rec) } else { None });
                let raw_ret = (if pairp(raw_rec) { tail(raw_rec) } else { None });
                let _pok = xa_ffi_check_exp_params_loop(ps, norm_ps, raw_ps, 0, csym, afn);
                if (xa_ffi_alien_type_compat_p(rty, norm_ret, raw_ret, true)).is_none() {
                    panic!("{}", concat("FFI error in export-c ", concat(csym, concat(": return type of ", concat(afn, concat(" is incompatible with FFI type ", rty))))));
                } else {
                    xa_ffi_validate_exports_loop(tail(exps), mod_, isa, sym_pfx, funs, ftypes, stypes, utbl, pal_imports, xa_sb_put(nsym, vec![sym("export-c"), ps, rty, afn], tbl))
                }
            }
        }
    }
}

/// Reject any function whose declared capabilities intersect deny-mask (the target's denied set, plus ffi on builds
/// that are not --out-obj); sound because functions are pure by default (declared caps cover every inferred use).
pub fn xa_ffi_check_denied_caps_loop(names: Val, fncaps: Val, deny_mask: Val) -> Val {
    if names.is_none() {
        true
    } else {
        let fn_ = head(names);
        let cs = xa_sb_get_val(fn_, fncaps);
        let caps = (if pairp(cs) { head(cs) } else { None });
        let cmask = xa_caps_to_mask(caps);
        let bad = (cmask & deny_mask);
        if (!(bad == 0)) {
            panic!("{}", concat("Target error in ", concat(fn_, concat(": capability not supported on target: ", head(xa_mask_to_caps(bad))))));
        } else {
            xa_ffi_check_denied_caps_loop(tail(names), fncaps, deny_mask)
        }
    }
}

/// Run full §2.1 and §3.3 static validation for FFI declarations, `--lib-prefix`, target-denied caps, and `--out-elf` gates.
pub fn xa_ffi_validate_mod(mod_: Val) -> Val {
    let td = xa_cmod_target_desc(mod_);
    let isa = xa_tgt_isa(td);
    let sym_pfx = xa_tgt_sym_pfx(td);
    let out_obj_p = xa_cmod_out_obj_p(mod_);
    let lib_p = xa_cmod_lib_mode_p(mod_);
    let lib_pfx = xa_cmod_lib_prefix(mod_);
    let ffi = xa_cmod_ffi(mod_);
    let exts = (if pairp(ffi) { head(ffi) } else { None });
    let exps = (if pairp(ffi) { tail(ffi) } else { None });
    if xa_ffi_lib_prefix_valid_p(lib_pfx).is_none() {
        panic!("{}", concat("FFI error: invalid --lib-prefix identifier: ", lib_pfx.to_string()));
    } else if (al_truthy(lib_p) && (!xa_ffi_lib_prefix_reserved_why(lib_pfx).is_none())) {
        panic!("{}", concat("FFI error: --lib-prefix ", concat(lib_pfx, concat(" is reserved: ", xa_ffi_lib_prefix_reserved_why(lib_pfx)))));
    } else if (al_truthy(lib_p) && (!al_truthy(out_obj_p))) {
        panic!("{}", "Target error: --lib requires --out-obj <path.o>");
    } else if (al_truthy(lib_p) && (!xa_cmod_xcmglobord(mod_).is_none())) {
        panic!("{}", "FFI error: --lib mode forbids mutable defvar globals");
    } else if ((!al_truthy(out_obj_p)) && (!exts.is_none())) {
        panic!("{}", "FFI error: extern-c requires --out-obj <path.o> (not supported in static --out-elf mode)");
    } else if ((!al_truthy(lib_p)) && (!exps.is_none())) {
        panic!("{}", "FFI error: export-c requires --lib (C-callable exports run on the library lifecycle; use --out-obj <path.o> --lib)");
    } else {
        let eff_deny = xa_caps_eff_deny_mask(mod_);
        let _dok = if (eff_deny == 0) {
            true
        } else {
            xa_ffi_check_denied_caps_loop(xa_cmod_xcmfunord(mod_), xa_cmod_fncaps(mod_), eff_deny)
        };
        let has_ffi = (if (!exts.is_none()) { true } else { (if (!exps.is_none()) { true } else { lib_p }) });
        if has_ffi.is_none() {
            mod_
        } else {
            let t0 = xa_ffi_seed_sym_map(vec!["main", "_start"], sym_pfx, sym("reserved"), HashMap::new());
            let t1 = xa_ffi_seed_sym_map(xa_ffi_lifecycle_names(lib_pfx), sym_pfx, sym("lifecycle"), t0);
            let t2 = xa_ffi_validate_externs_loop(exts, isa, sym_pfx, xa_cmod_xcmfuns(mod_), t1);
            let tt = xa_cmod_typtbl(mod_);
            let ftypes = (if tt.is_none() { None } else { head(tt) });
            let stypes = (if tt.is_none() { None } else { head(tail(tt)) });
            let pal_imports = (if exps.is_none() { None } else { xa_air_rt_pal_import_names() });
            let _t3 = xa_ffi_validate_exports_loop(exps, mod_, isa, sym_pfx, xa_cmod_xcmfuns(mod_), ftypes, stypes, xa_cmod_utbl(mod_), pal_imports, t2);
            mod_
        }
    }
}

/// Tail-recursively collect and parse `(extern-c ...)` and `(export-c ...)` forms from a top-level form list.
pub fn xa_ffi_collect_decls_loop(forms: Val, exts: Val, exps: Val) -> Val {
    if forms.is_none() {
        cons(reverse(exts), reverse(exps))
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "extern-c") {
                xa_ffi_collect_decls_loop(rem, cons(xa_ffi_parse_extern(f), exts), exps)
            } else if (hn == "export-c") {
                xa_ffi_collect_decls_loop(rem, exts, cons(xa_ffi_parse_export(f), exps))
            } else {
                xa_ffi_collect_decls_loop(rem, exts, exps)
            }
        } else {
            xa_ffi_collect_decls_loop(rem, exts, exps)
        }
    }
}

/// Collect and parse all `(extern-c ...)` and `(export-c ...)` declarations from `forms`, returning `(externs . exports)`.
pub fn xa_ffi_collect_decls(forms: Val) -> Val {
    xa_ffi_collect_decls_loop(forms, None, None)
}

/// Convert an ASCII string to uppercase for deterministic C header include guards.
pub fn xa_ffi_upper_ascii_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let c = al_at(s, i);
        let ch = if ((c >= 97) && (c <= 122)) {
            (&"ABCDEFGHIJKLMNOPQRSTUVWXYZ"[al_wrap((c - 97))..al_wrap((c - 96))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            (&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        xa_ffi_upper_ascii_loop(s, al_wrap((i + 1)), n, concat(acc, ch))
    }
}

/// Return the uppercase ASCII version of string `s`.
pub fn xa_ffi_upper_ascii(s: Val) -> Val {
    xa_ffi_upper_ascii_loop(s, 0, s.len(), "")
}

/// Map an FFI boundary type string to its C99 type spelling for `--emit-header`.
pub fn xa_ffi_type_to_c99(ty: Val) -> Val {
    if (ty == "i64") {
        "int64_t"
    } else if (ty == "u64") {
        "uint64_t"
    } else if (ty == "i32") {
        "int32_t"
    } else if (ty == "u32") {
        "uint32_t"
    } else if (ty == "f64") {
        "double"
    } else if (ty == "f32") {
        "float"
    } else if (ty == "bool") {
        "bool"
    } else if (ty == "c-ptr") {
        "void *"
    } else if (ty == "c-str") {
        "const char *"
    } else if (ty == "void") {
        "void"
    } else {
        panic!("{}", concat("FFI error: unknown FFI type for C99 header: ", ty.to_string()));
    }
}

/// Test whether `s` is a C99 or C++ keyword that cannot be used bare as a parameter name in a header.
pub fn xa_ffi_c_keyword_p(s: Val) -> Val {
    xa_ffi_str_in_p(s, vec![
        "auto",
        "break",
        "case",
        "char",
        "const",
        "continue",
        "default",
        "do",
        "double",
        "else",
        "enum",
        "extern",
        "float",
        "for",
        "goto",
        "if",
        "inline",
        "int",
        "long",
        "register",
        "restrict",
        "return",
        "short",
        "signed",
        "sizeof",
        "static",
        "struct",
        "switch",
        "typedef",
        "union",
        "unsigned",
        "void",
        "volatile",
        "while",
        "bool",
        "true",
        "false",
        "class",
        "namespace",
        "template",
        "typename",
        "new",
        "delete",
        "operator",
        "private",
        "protected",
        "public",
        "virtual",
        "this",
        "try",
        "catch",
        "throw",
        "using",
        "nullptr"
    ])
}

/// Replace non-C-identifier characters in parameter name `s` with `_` for clean C99/C++ prototypes.
pub fn xa_ffi_sanitize_param_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let c = al_at(s, i);
        let ch = if al_truthy(xa_ffi_c_ident_cont_p(c)) {
            (&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            "_"
        };
        xa_ffi_sanitize_param_loop(s, al_wrap((i + 1)), n, concat(acc, ch))
    }
}

/// Produce a valid, non-keyword C99/C++ parameter identifier from an Alien parameter name and index.
pub fn xa_ffi_c_param_name(raw: Val, idx: Val) -> Val {
    let s0 = if (stringp(raw) && (raw.len() > 0)) {
        xa_ffi_sanitize_param_loop(raw, 0, raw.len(), "")
    } else {
        concat("arg", idx.to_string())
    };
    let s1 = (if al_truthy(xa_ffi_c_ident_start_p(al_at(s0, 0))) { s0 } else { concat("p_", s0) });
    if al_truthy(xa_ffi_c_keyword_p(s1)) {
        concat("p_", s1)
    } else {
        s1
    }
}

/// Format a C99 declaration pair (`type` + `name`) without a redundant space after `*`.
pub fn xa_ffi_c99_decl(cty: Val, name: Val) -> Val {
    let n = cty.len();
    if ((n > 0) && (al_at(cty, al_wrap((n - 1))) == 42)) {
        concat(cty, name)
    } else {
        concat(cty, concat(" ", name))
    }
}

/// Suffix a colliding C99 parameter candidate with _<k> until unique in seen.
pub fn xa_ffi_c99_dedup_param_k(cand: Val, k: Val, seen: Val) -> Val {
    let nm = concat(cand, concat("_", k.to_string()));
    if (!seen.contains_key(nm)) {
        nm
    } else {
        xa_ffi_c99_dedup_param_k(cand, al_wrap((k + 1)), seen)
    }
}

/// Resolve a sanitized C99 parameter name against seen names, appending _<idx> on collision.
pub fn xa_ffi_c99_dedup_param(base: Val, idx: Val, seen: Val) -> Val {
    if (!seen.contains_key(base)) {
        base
    } else {
        let cand = concat(base, concat("_", idx.to_string()));
        if (!seen.contains_key(cand)) {
            cand
        } else {
            xa_ffi_c99_dedup_param_k(cand, 1, seen)
        }
    }
}

/// Format a typed FFI parameter list into a C99 parameter list string (emitting `"void"` when empty).
pub fn xa_ffi_c99_params_loop(ps: Val, idx: Val, seen: Val, acc: Val) -> Val {
    if ps.is_none() {
        if (idx == 0) {
            "void"
        } else {
            acc
        }
    } else {
        let p = head(ps);
        let pnm0 = xa_ffi_c_param_name(head(p), idx);
        let pnm = xa_ffi_c99_dedup_param(pnm0, idx, seen);
        let nseen = map_put(seen, pnm, true);
        let cty = xa_ffi_type_to_c99(tail(p));
        let decl = xa_ffi_c99_decl(cty, pnm);
        let nacc = (if (idx == 0) { decl } else { concat(acc, concat(", ", decl)) });
        xa_ffi_c99_params_loop(tail(ps), al_wrap((idx + 1)), nseen, nacc)
    }
}

/// Format all `(export-c ...)` entries into C99 function prototype lines.
pub fn xa_ffi_emit_exports_loop(exps: Val, acc: Val) -> Val {
    if exps.is_none() {
        acc
    } else {
        let d = head(exps);
        let csym = xa_ffi_exp_c_sym(d);
        let ps = xa_ffi_exp_params(d);
        let rty = xa_ffi_exp_ret(d);
        let ret_c = xa_ffi_type_to_c99(rty);
        let ps_c = xa_ffi_c99_params_loop(ps, 0, HashMap::new(), "");
        let line = concat(xa_ffi_c99_decl(ret_c, csym), concat("(", concat(ps_c, ");\n")));
        xa_ffi_emit_exports_loop(tail(exps), concat(acc, line))
    }
}

/// Concatenate a list of strings in order into a single string.
pub fn xa_ffi_join_strs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_ffi_join_strs(tail(xs), concat(acc, head(xs)))
    }
}

/// Emit a deterministic, C99/C++-compatible header declaring the 5 lifecycle exports and every `(export-c ...)` entry.
pub fn xa_ffi_emit_header(exports: Val, lib_pfx: Val) -> Val {
    let pfx = (if lib_pfx.is_none() { "" } else { lib_pfx });
    if xa_ffi_lib_prefix_valid_p(pfx).is_none() {
        panic!("{}", concat("FFI error: invalid --lib-prefix identifier: ", pfx.to_string()));
    } else {
        let guard = if (pfx.len() > 0) {
            concat("ALIEN_FFI_", concat(xa_ffi_upper_ascii(pfx), "_EXPORTS_H"))
        } else {
            "ALIEN_FFI_EXPORTS_H"
        };
        let hdr = xa_ffi_join_strs(vec![
            "/* Auto-generated by Alien (--emit-header). Do not edit by hand.\n",
            " *\n",
            " * Safety and ABI Contract (v1):\n",
            " * - c-str is param-only in v1 (disallowed as return values).\n",
            " * - ",
            pfx,
            "alien_last_error() returns a thread-local NUL-terminated UTF-8\n",
            " *   error string (or NULL) valid until the next Alien call or thread\n",
            " *   detach on the same thread.\n",
            " * - Throwing C++ exceptions, calling longjmp(), or POSIX thread\n",
            " *   cancellation across active Alien frames is Undefined Behavior.\n",
            " * - The host must quiesce all concurrent calls into this library and\n",
            " *   detach or join all worker threads before calling\n",
            " *   ",
            pfx,
            "alien_lib_shutdown() or dlclose().\n",
            " */\n#ifndef ",
            guard,
            "\n#define ",
            guard,
            "\n\n"
        ], "");
        let incs = concat("#include <stdint.h>\n#include <stddef.h>\n#include <stdbool.h>\n\n", "#ifdef __cplusplus\nextern \"C\" {\n#endif\n\n");
        let life = xa_ffi_join_strs(vec![
            "/* Alien library lifecycle and error-reporting exports */\n",
            "uint32_t ",
            pfx,
            "alien_abi_version(void);\n",
            "int32_t ",
            pfx,
            "alien_lib_init(void);\n",
            "int32_t ",
            pfx,
            "alien_lib_thread_detach(void);\n",
            "int32_t ",
            pfx,
            "alien_lib_shutdown(void);\n",
            "const char *",
            pfx,
            "alien_last_error(void);\n\n"
        ], "");
        let body = if exports.is_none() {
            ""
        } else {
            concat("/* User-exported Alien functions (export-c) */\n", concat(xa_ffi_emit_exports_loop(exports, ""), "\n"))
        };
        let ftr = concat("#ifdef __cplusplus\n}\n#endif\n\n#endif /* ", concat(guard, " */\n"));
        xa_ffi_join_strs(vec![hdr, incs, life, body, ftr], "")
    }
}

