# [Alien pure view (python) | 60 fns, 0 structs | 0 effectful]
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

# Construct a normalized extern-c declaration record: (extern-c alien-name c-sym params-typed ret-type).
def xa_ffi_mk_extern(alien_name, c_sym, params_typed, ret_type):
    return [sym("extern-c"), alien_name, c_sym, params_typed, ret_type]

# Construct a normalized export-c declaration record: (export-c c-sym alien-fn params-typed ret-type).
def xa_ffi_mk_export(c_sym, alien_fn, params_typed, ret_type):
    return [sym("export-c"), c_sym, alien_fn, params_typed, ret_type]

# Return the Alien-side binding name of an extern-c declaration.
def xa_ffi_ext_alien_name(d):
    return nth(1, d)

# Return the logical C linker symbol name of an extern-c declaration.
def xa_ffi_ext_c_sym(d):
    return nth(2, d)

# Return the typed parameter list ((name . ffi-ty) ...) of an extern-c declaration.
def xa_ffi_ext_params(d):
    return nth(3, d)

# Return the FFI return type string of an extern-c declaration.
def xa_ffi_ext_ret(d):
    return nth(4, d)

# Return the logical C linker symbol name of an export-c declaration.
def xa_ffi_exp_c_sym(d):
    return nth(1, d)

# Return the target Alien function name of an export-c declaration.
def xa_ffi_exp_alien_fn(d):
    return nth(2, d)

# Return the typed parameter list ((name . ffi-ty) ...) of an export-c declaration.
def xa_ffi_exp_params(d):
    return nth(3, d)

# Return the FFI return type string of an export-c declaration.
def xa_ffi_exp_ret(d):
    return nth(4, d)

# Check whether an ASCII byte code is a valid C identifier leading character (`A-Z`, `a-z`, `_`).
def xa_ffi_c_ident_start_p(c):
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        ((al_bool((c >= 97)) and al_bool((c <= 122))) or al_bool(al_num_eq(c, 95)))
    )

# Check whether an ASCII byte code is a valid C identifier continuation character (`A-Z`, `a-z`, `0-9`, `_`).
def xa_ffi_c_ident_cont_p(c):
    return al_or(xa_ffi_c_ident_start_p(c), lambda: (al_bool((c >= 48)) and al_bool((c <= 57))))

# Tail-recursively verify every character in `s` from index `i` to `n` is a valid C identifier continuation.
def xa_ffi_c_ident_loop(s, i, n):
    if (i >= n):
        return True
    elif al_truthy(xa_ffi_c_ident_cont_p(al_at(s, i))):
        return xa_ffi_c_ident_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Return true when `s` is a non-empty string matching `^[A-Za-z_][A-Za-z0-9_]*$`.
def xa_ffi_c_ident_p(s):
    if ((stringp(s) is None) or al_num_eq(al_len(s), 0)):
        return None
    elif al_truthy(xa_ffi_c_ident_start_p(al_at(s, 0))):
        return xa_ffi_c_ident_loop(s, 1, al_len(s))
    else:
        return None

# Return true when `--lib-prefix` is empty or a valid C identifier.
def xa_ffi_lib_prefix_valid_p(pfx):
    return ((True if al_num_eq(al_len(pfx), 0) else xa_ffi_c_ident_p(pfx)) if stringp(pfx) else None)

# Tail-recursively compute the length of a proper list, returning -1 for improper lists.
def xa_ffi_list_len_loop(xs, n):
    if (xs is None):
        return n
    elif pairp(xs):
        return xa_ffi_list_len_loop(tail(xs), al_wrap((n + 1)))
    else:
        return -1

# Return the length of proper list `xs`, or -1 if `xs` is improper.
def xa_ffi_list_len(xs):
    return xa_ffi_list_len_loop(xs, 0)

# Test whether string `s` appears in string list `xs`.
def xa_ffi_str_in_p(s, xs):
    if (xs is None):
        return None
    elif al_equal(s, head(xs)):
        return True
    else:
        return xa_ffi_str_in_p(s, tail(xs))

# Normalize an FFI type token (symbol or string) to a lowercase string, or nil if invalid.
def xa_ffi_type_tok(x):
    if symbolp(x):
        return string_downcase(str(x))
    elif stringp(x):
        return string_downcase(x)
    else:
        return None

# Return true when `ty` is in the v1 closed FFI parameter type subset (excludes `void`).
def xa_ffi_param_type_valid_p(ty):
    return (
        stringp(ty) and
        (
            al_equal(ty, "i64") or
            (
                al_equal(ty, "u64") or
                (
                    al_equal(ty, "i32") or
                    (
                        al_equal(ty, "u32") or
                        (
                            al_equal(ty, "f64") or
                            (
                                al_equal(ty, "f32") or
                                (al_equal(ty, "bool") or (al_equal(ty, "c-ptr") or al_equal(ty, "c-str")))
                            )
                        )
                    )
                )
            )
        )
    )

# Return true when `ty` is in the v1 closed FFI return type subset (excludes `c-str`).
def xa_ffi_ret_type_valid_p(ty):
    return (
        stringp(ty) and
        (
            al_equal(ty, "i64") or
            (
                al_equal(ty, "u64") or
                (
                    al_equal(ty, "i32") or
                    (
                        al_equal(ty, "u32") or
                        (
                            al_equal(ty, "f64") or
                            (
                                al_equal(ty, "f32") or
                                (al_equal(ty, "bool") or (al_equal(ty, "c-ptr") or al_equal(ty, "void")))
                            )
                        )
                    )
                )
            )
        )
    )

# Return true when FFI type `ty` is passed/returned in a floating-point register (`f64` or `f32`).
def xa_ffi_type_is_fpr_p(ty):
    return (al_equal(ty, "f64") or al_equal(ty, "f32"))

# Map an FFI boundary type string to its gradual-type normal form (`1`=int/i64, `"f64"`, `"bool"`, `"str"`, `0`=any).
def xa_ffi_type_to_alien_norm(ty):
    if (al_equal(ty, "i64") or
        al_equal(ty, "u64") or
        al_equal(ty, "i32") or
        al_equal(ty, "u32") or
        al_equal(ty, "c-ptr")):
        return 1
    elif (al_equal(ty, "f64") or al_equal(ty, "f32")):
        return "f64"
    elif al_equal(ty, "bool"):
        return "bool"
    elif al_equal(ty, "c-str"):
        return "str"
    else:
        return 0

# Extract the lowercased atomic raw type symbol string from `raw-ty`, or nil if absent/compound.
def xa_ffi_raw_type_atom(raw_ty):
    if (raw_ty is None):
        return None
    elif symbolp(raw_ty):
        return string_downcase(str(raw_ty))
    elif stringp(raw_ty):
        return string_downcase(raw_ty)
    else:
        return None

# Check exact §3.2 Alien type compatibility between an FFI boundary type and an Alien param/return annotation.
def xa_ffi_alien_type_compat_p(ffi_ty, norm_ty, raw_ty, is_ret_p):
    ratom = xa_ffi_raw_type_atom(raw_ty)
    if (al_truthy(is_ret_p) and al_equal(ffi_ty, "void")):
        return True
    elif (al_equal(norm_ty, 0) and ((ratom is None) or al_equal(ratom, "any"))):
        return True
    elif al_equal(ffi_ty, "i64"):
        return (
            al_equal(norm_ty, 1) and
            (
                al_bool((ratom is None)) or
                (al_equal(ratom, "int") or (al_equal(ratom, "i64") or al_equal(ratom, "fixnum")))
            )
        )
    elif (al_equal(ffi_ty, "u64") or al_equal(ffi_ty, "c-ptr")):
        return (al_equal(norm_ty, 1) and (al_bool((ratom is None)) or al_equal(ratom, "int")))
    elif (al_equal(ffi_ty, "i32") or al_equal(ffi_ty, "u32")):
        return (
            al_equal(norm_ty, 1) and
            (
                al_bool((ratom is None)) or
                (al_equal(ratom, "i64") or (al_equal(ratom, "int") or al_equal(ratom, "fixnum")))
            )
        )
    elif (al_equal(ffi_ty, "f64") or al_equal(ffi_ty, "f32")):
        return al_equal(norm_ty, "f64")
    elif al_equal(ffi_ty, "bool"):
        return al_equal(norm_ty, "bool")
    elif al_equal(ffi_ty, "c-str"):
        return al_equal(norm_ty, "str")
    else:
        return None

# Parse and validate a typed FFI parameter list `((p0 ty0) ...)` into `((name . ffi-ty) ...)`.
def xa_ffi_parse_params_loop(ps, seen, acc, ctx):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        if ((pairp(p) is None) or (not al_num_eq(xa_ffi_list_len(p), 2)) or (symbolp(head(p)) is None)):
            raise RuntimeError(("FFI error in " + (ctx + ": parameter must be (name type)")))
        else:
            pnm = str(head(p))
            ty = xa_ffi_type_tok(nth(1, p))
            if al_truthy(xa_ffi_str_in_p(pnm, seen)):
                raise RuntimeError(("FFI error in " + (ctx + (": duplicate parameter name " + pnm))))
            elif al_equal(ty, "void"):
                raise RuntimeError(("FFI error in " + (ctx + ": void is only allowed as a return type")))
            elif (xa_ffi_param_type_valid_p(ty) is None):
                raise RuntimeError(("FFI error in " + (ctx + (": invalid FFI parameter type " + str(nth(1, p))))))
            else:
                return xa_ffi_parse_params_loop(tail(ps), cons(pnm, seen), cons(cons(pnm, ty), acc), ctx)

# Parse and validate a top-level `(extern-c alien-name "c_sym" ((p0 ty0) ...) -> ret-ty)` form.
def xa_ffi_parse_extern(form):
    if ((pairp(form) is None) or (not al_num_eq(xa_ffi_list_len(form), 6))):
        raise RuntimeError("FFI error: extern-c requires (extern-c alien-name \"c_sym\" ((p0 ty0) ...) -> ret-ty)")
    else:
        aname_sym = nth(1, form)
        c_sym = nth(2, form)
        raw_ps = nth(3, form)
        arrow = nth(4, form)
        raw_ret = nth(5, form)
        if ((symbolp(aname_sym) is None) or (aname_sym is None) or al_eq(aname_sym, True)):
            raise RuntimeError("FFI error: extern-c alien-name must be a non-reserved symbol")
        elif al_truthy((
            lambda low:
                (al_bool((al_len(low) >= 5)) and al_equal(al_sub(low, 0, 5), "__xa_"))
        )(string_downcase(str(aname_sym)))):
            raise RuntimeError(("FFI error: extern-c alien-name cannot start with __xa_: " + str(aname_sym)))
        elif (xa_ffi_c_ident_p(c_sym) is None):
            raise RuntimeError(("FFI error: extern-c C symbol must be a valid C identifier: " + str(c_sym)))
        elif (xa_ffi_list_len(raw_ps) < 0):
            raise RuntimeError(("FFI error in extern-c " + (str(aname_sym) + ": parameter list must be a proper list")))
        elif ((symbolp(arrow) is None) or (not al_equal(str(arrow), "->"))):
            raise RuntimeError(("FFI error in extern-c " + (str(aname_sym) + ": expected -> before return type")))
        else:
            ctx = ("extern-c " + str(aname_sym))
            params = xa_ffi_parse_params_loop(raw_ps, None, None, ctx)
            rty = xa_ffi_type_tok(raw_ret)
            if al_equal(rty, "c-str"):
                raise RuntimeError(("FFI error in " + (ctx + ": c-str is param-only and disallowed as return type in v1")))
            elif (xa_ffi_ret_type_valid_p(rty) is None):
                raise RuntimeError(("FFI error in " + (ctx + (": invalid FFI return type " + str(raw_ret)))))
            else:
                return xa_ffi_mk_extern(str(aname_sym), c_sym, params, rty)

# Parse and validate a top-level `(export-c "c_sym" alien-fn ((p0 ty0) ...) -> ret-ty)` form.
def xa_ffi_parse_export(form):
    if ((pairp(form) is None) or (not al_num_eq(xa_ffi_list_len(form), 6))):
        raise RuntimeError("FFI error: export-c requires (export-c \"c_sym\" alien-fn ((p0 ty0) ...) -> ret-ty)")
    else:
        c_sym = nth(1, form)
        afn_sym = nth(2, form)
        raw_ps = nth(3, form)
        arrow = nth(4, form)
        raw_ret = nth(5, form)
        if (xa_ffi_c_ident_p(c_sym) is None):
            raise RuntimeError(("FFI error: export-c C symbol must be a valid C identifier: " + str(c_sym)))
        elif ((symbolp(afn_sym) is None) or (afn_sym is None) or al_eq(afn_sym, True)):
            raise RuntimeError("FFI error: export-c target function must be a non-reserved symbol")
        elif (xa_ffi_list_len(raw_ps) < 0):
            raise RuntimeError(("FFI error in export-c " + (c_sym + ": parameter list must be a proper list")))
        elif ((symbolp(arrow) is None) or (not al_equal(str(arrow), "->"))):
            raise RuntimeError(("FFI error in export-c " + (c_sym + ": expected -> before return type")))
        else:
            ctx = ("export-c " + c_sym)
            params = xa_ffi_parse_params_loop(raw_ps, None, None, ctx)
            rty = xa_ffi_type_tok(raw_ret)
            if al_equal(rty, "c-str"):
                raise RuntimeError(("FFI error in " + (ctx + ": c-str is param-only and disallowed as return type in v1")))
            elif (xa_ffi_ret_type_valid_p(rty) is None):
                raise RuntimeError(("FFI error in " + (ctx + (": invalid FFI return type " + str(raw_ret)))))
            else:
                return xa_ffi_mk_export(c_sym, str(afn_sym), params, rty)

# Tail-recursively count GPR and FPR arguments in a typed FFI parameter list.
def xa_ffi_count_regs_loop(params, gpr, fpr):
    if (params is None):
        return cons(gpr, fpr)
    else:
        ty = tail(head(params))
        if al_truthy(xa_ffi_type_is_fpr_p(ty)):
            return xa_ffi_count_regs_loop(tail(params), gpr, al_wrap((fpr + 1)))
        else:
            return xa_ffi_count_regs_loop(tail(params), al_wrap((gpr + 1)), fpr)

# Enforce v1 register-only C ABI parameter limits (6 GPR + 8 FPR on x86-64; 8 GPR + 8 FPR on AArch64).
def xa_ffi_check_abi_regs(params, isa, ctx):
    rc = xa_ffi_count_regs_loop(params, 0, 0)
    gpr = head(rc)
    fpr = tail(rc)
    max_gpr = (8 if al_equal(isa, "aarch64") else 6)
    if (gpr > max_gpr):
        raise RuntimeError(("FFI error in " + (ctx + (": too many integer/pointer params (" + (str(gpr) + (", max " + (str(max_gpr) + (" on " + (isa + ")")))))))))
    elif (fpr > 8):
        raise RuntimeError(("FFI error in " + (ctx + (": too many floating-point params (" + (str(fpr) + ", max 8)")))))
    else:
        return True

# Return the 5 logical C lifecycle export names with `--lib-prefix` applied.
def xa_ffi_lifecycle_names(lib_pfx):
    return [
        (lib_pfx + "alien_abi_version"),
        (lib_pfx + "alien_lib_init"),
        (lib_pfx + "alien_lib_thread_detach"),
        (lib_pfx + "alien_lib_shutdown"),
        (lib_pfx + "alien_last_error")
    ]

# Normalize a logical C symbol name to its target linker symbol name by prepending `sym-pfx`.
def xa_ffi_norm_sym(sym_pfx, c_name):
    return (sym_pfx + c_name)

# Compare two FFI parameter lists for identical boundary type sequences.
def xa_ffi_param_types_eq_p(p1, p2):
    if ((p1 is None) and (p2 is None)):
        return True
    elif ((p1 is None) or (p2 is None)):
        return None
    elif al_equal(tail(head(p1)), tail(head(p2))):
        return xa_ffi_param_types_eq_p(tail(p1), tail(p2))
    else:
        return None

# Return true when two FFI declarations have identical C parameter types and return type.
def xa_ffi_sigs_equal_p(p1, r1, p2, r2):
    return (xa_ffi_param_types_eq_p(p1, p2) if al_equal(r1, r2) else None)

# Return the internal runtime namespace prefix ("rt_", "xa_" or "acr_") that C symbol s starts with, or nil:
# the compiled object defines its runtime routines, trampolines and globals under these prefixes.
def xa_ffi_internal_prefix(s):
    if ((al_len(s) >= 3) and al_equal(al_sub(s, 0, 3), "rt_")):
        return "rt_"
    elif ((al_len(s) >= 3) and al_equal(al_sub(s, 0, 3), "xa_")):
        return "xa_"
    elif ((al_len(s) >= 4) and al_equal(al_sub(s, 0, 4), "acr_")):
        return "acr_"
    else:
        return None

# Test whether s is a core libc/libm/loader symbol that a library export must never interpose process-wide.
def xa_ffi_libc_reserved_p(s):
    return xa_ffi_str_in_p(s, [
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

# Explain why an export-c C symbol is reserved (internal runtime namespace, C-reserved identifier, the pthread or
# runtime-import namespace, or a core libc name whose global definition would interpose the host process), or nil.
def xa_ffi_export_reserved_why(s, pal_imports):
    ip = xa_ffi_internal_prefix(s)
    if (not (ip is None)):
        return ("the internal runtime namespace " + ip)
    elif ((al_len(s) >= 2) and al_equal(al_sub(s, 0, 2), "__")):
        return "a reserved C identifier (leading __)"
    elif ((al_len(s) >= 2) and
        al_num_eq(al_at(s, 0), 95) and
        (al_at(s, 1) >= 65) and
        (al_at(s, 1) <= 90)):
        return "a reserved C identifier (leading _ and an uppercase letter)"
    elif ((al_len(s) >= 8) and al_equal(al_sub(s, 0, 8), "pthread_")):
        return "the pthread namespace the runtime imports"
    elif al_truthy(xa_ffi_str_in_p(s, pal_imports)):
        return "a libc/libSystem symbol the Alien runtime imports"
    elif al_truthy(xa_ffi_libc_reserved_p(s)):
        return "a core libc/loader symbol (a global definition would interpose it)"
    else:
        return None

# Return the first reserved-name explanation (`<symbol> is reserved: <why>`) among the generated lifecycle symbol
# names, or nil.
def xa_ffi_lifecycle_reserved_loop(names):
    if (names is None):
        return None
    else:
        why = xa_ffi_export_reserved_why(head(names), None)
        if (why is None):
            return xa_ffi_lifecycle_reserved_loop(tail(names))
        else:
            return (head(names) + (" is reserved: " + why))

# Explain why `--lib-prefix` pfx is reserved, or nil: a leading underscore is reserved for C file-scope identifiers
# (and turns into a double underscore in Apple Mach-O names), and every generated lifecycle symbol (pfx +
# alien_lib_init, ...) must pass the export-c reserved-name rules (runtime rt_/xa_/acr_ namespaces, __, _[A-Z],
# pthread_).
def xa_ffi_lib_prefix_reserved_why(pfx):
    if ((not stringp(pfx)) or al_num_eq(al_len(pfx), 0)):
        return None
    elif al_num_eq(al_at(pfx, 0), 95):
        return "a leading underscore is reserved for C file-scope identifiers"
    else:
        return xa_ffi_lifecycle_reserved_loop(xa_ffi_lifecycle_names(pfx))

# Seed a symbol collision map with a list of normalized reserved/lifecycle symbol names.
def xa_ffi_seed_sym_map(names, sym_pfx, tag, tbl):
    if (names is None):
        return tbl
    else:
        nsym = xa_ffi_norm_sym(sym_pfx, head(names))
        hit = xa_sb_get_val(nsym, tbl)
        if (not (hit is None)):
            raise RuntimeError(("FFI error: linker symbol collision on " + nsym))
        else:
            return xa_ffi_seed_sym_map(tail(names), sym_pfx, tag, xa_sb_put(nsym, cons(tag, head(names)), tbl))

# Validate all `(extern-c ...)` declarations for ABI limits, internal runtime namespaces (an rt_/xa_/acr_ import
# would bind to the object's own routine with the C ABI), duplicate or function-shadowing Alien bindings, and linker
# symbol collisions.
def xa_ffi_validate_externs_loop(exts, isa, sym_pfx, funs, tbl):
    if (exts is None):
        return tbl
    else:
        d = head(exts)
        anm = xa_ffi_ext_alien_name(d)
        csym = xa_ffi_ext_c_sym(d)
        ps = xa_ffi_ext_params(d)
        rty = xa_ffi_ext_ret(d)
        nsym = xa_ffi_norm_sym(sym_pfx, csym)
        akey = (" ?extern-c-binding:" + string_downcase(anm))
        ahit = xa_sb_get_val(akey, tbl)
        ip = xa_ffi_internal_prefix(csym)
        _rok = xa_ffi_check_abi_regs(ps, isa, ("extern-c " + anm))
        hit = xa_sb_get_val(nsym, tbl)
        if (not (ip is None)):
            raise RuntimeError(("FFI error: extern-c symbol " + (csym + (" uses the internal runtime namespace " + ip))))
        elif ((not (ahit is None)) and
            (not (al_equal(head(ahit), csym) and
                al_truthy(xa_ffi_sigs_equal_p(ps, rty, nth(1, ahit), nth(2, ahit)))))):
            raise RuntimeError(("FFI error: duplicate extern-c binding " + (anm + " with a different C symbol or signature")))
        elif ((not (funs is None)) and (not (xa_sb_get_val(string_downcase(anm), funs) is None))):
            raise RuntimeError(("FFI error: extern-c binding " + (anm + " collides with a defined function")))
        elif (hit is None):
            return xa_ffi_validate_externs_loop(tail(exts), isa, sym_pfx, funs, xa_sb_put(akey, [csym, ps, rty], xa_sb_put(nsym, [sym("extern-c"), ps, rty, anm], tbl)))
        elif al_eq(head(hit), sym("extern-c")):
            if al_truthy(xa_ffi_sigs_equal_p(ps, rty, nth(1, hit), nth(2, hit))):
                return xa_ffi_validate_externs_loop(tail(exts), isa, sym_pfx, funs, xa_sb_put(akey, [csym, ps, rty], tbl))
            else:
                raise RuntimeError(("FFI error: conflicting extern-c signatures for C symbol " + csym))
        else:
            raise RuntimeError(("FFI error: extern-c symbol collides with " + (str(head(hit)) + (" symbol " + nsym))))

# Check every `(export-c ...)` parameter type against the target Alien function's normalized and raw types.
def xa_ffi_check_exp_params_loop(ffi_ps, norm_ps, raw_ps, idx, csym, afn):
    if (ffi_ps is None):
        return True
    else:
        fty = tail(head(ffi_ps))
        nty = (head(norm_ps) if pairp(norm_ps) else 0)
        rty = (head(raw_ps) if pairp(raw_ps) else None)
        if al_truthy(xa_ffi_alien_type_compat_p(fty, nty, rty, None)):
            return xa_ffi_check_exp_params_loop(tail(ffi_ps), (tail(norm_ps) if pairp(norm_ps) else None), (tail(raw_ps) if pairp(raw_ps) else None), al_wrap((idx + 1)), csym, afn)
        else:
            raise RuntimeError(("FFI error in export-c " + (csym + (": parameter " + (str(idx) + (" of " + (afn + (" is incompatible with FFI type " + fty))))))))

# Validate all `(export-c ...)` declarations against target functions, ABI limits, reserved names (internal runtime
# namespaces, C-reserved identifiers, pthread/runtime imports and core libc symbols), and linker symbol uniqueness.
def xa_ffi_validate_exports_loop(exps, mod, isa, sym_pfx, funs, ftypes, stypes, utbl, pal_imports, tbl):
    if (exps is None):
        return tbl
    else:
        d = head(exps)
        csym = xa_ffi_exp_c_sym(d)
        afn = xa_ffi_exp_alien_fn(d)
        ps = xa_ffi_exp_params(d)
        rty = xa_ffi_exp_ret(d)
        nsym = xa_ffi_norm_sym(sym_pfx, csym)
        why = xa_ffi_export_reserved_why(csym, pal_imports)
        _why = (
            True
            if (why is None)
            else raise_err(("FFI error: export-c symbol " + (csym + (" is reserved: " + why))))
        )
        _rok = xa_ffi_check_abi_regs(ps, isa, ("export-c " + csym))
        hit = xa_sb_get_val(nsym, tbl)
        if (not (hit is None)):
            raise RuntimeError(("FFI error: export-c symbol collides with " + (str(head(hit)) + (" symbol " + nsym))))
        else:
            frec = xa_sb_get_val(afn, funs)
            if (frec is None):
                raise RuntimeError(("FFI error in export-c " + (csym + (": undefined target function " + afn))))
            elif ((not (xa_sb_get_val((" ?gfntp:" + afn), stypes) is None)) or
                (not (xa_sb_get_val((" ?gfneff:" + afn), stypes) is None))):
                raise RuntimeError(("FFI error in export-c " + (csym + (": target function " + (afn + " cannot be generic")))))
            elif al_truthy((
                lambda rc:
                    (numberp(rc) and al_bool((not al_num_eq(rc, 1))))
            )(xa_cmod_declared_retcnt(afn, mod))):
                raise RuntimeError(("FFI error in export-c " + (csym + (": target function " + (afn + " cannot return multiple values")))))
            elif (not al_num_eq(nth(1, frec), xa_ffi_list_len(ps))):
                raise RuntimeError(("FFI error in export-c " + (csym + (": arity mismatch for " + (afn + (" (expected " + (str(nth(1, frec)) + (", got " + (str(xa_ffi_list_len(ps)) + ")")))))))))
            elif (not (xa_sb_get_val(afn, utbl) is None)):
                raise RuntimeError(("FFI error in export-c " + (csym + (": target function " + (afn + " cannot use affine !T types")))))
            else:
                ft = (None if (ftypes is None) else xa_sb_get_val(afn, ftypes))
                norm_ps = (head(ft) if pairp(ft) else None)
                norm_ret = (tail(ft) if pairp(ft) else 0)
                raw_rec = (None if (stypes is None) else xa_sb_get_val((" ?ffi_raw:" + afn), stypes))
                raw_ps = (head(raw_rec) if pairp(raw_rec) else None)
                raw_ret = (tail(raw_rec) if pairp(raw_rec) else None)
                _pok = xa_ffi_check_exp_params_loop(ps, norm_ps, raw_ps, 0, csym, afn)
                if (xa_ffi_alien_type_compat_p(rty, norm_ret, raw_ret, True) is None):
                    raise RuntimeError(("FFI error in export-c " + (csym + (": return type of " + (afn + (" is incompatible with FFI type " + rty))))))
                else:
                    return xa_ffi_validate_exports_loop(tail(exps), mod, isa, sym_pfx, funs, ftypes, stypes, utbl, pal_imports, xa_sb_put(nsym, [sym("export-c"), ps, rty, afn], tbl))

# Reject any function whose declared capabilities intersect deny-mask (the target's denied set, plus ffi on builds
# that are not --out-obj); sound because functions are pure by default (declared caps cover every inferred use).
def xa_ffi_check_denied_caps_loop(names, fncaps, deny_mask):
    if (names is None):
        return True
    else:
        fn = head(names)
        cs = xa_sb_get_val(fn, fncaps)
        caps = (head(cs) if pairp(cs) else None)
        cmask = xa_caps_to_mask(caps)
        bad = (cmask & deny_mask)
        if (not al_num_eq(bad, 0)):
            raise RuntimeError(("Target error in " + (fn + (": capability not supported on target: " + head(xa_mask_to_caps(bad))))))
        else:
            return xa_ffi_check_denied_caps_loop(tail(names), fncaps, deny_mask)

# Run full §2.1 and §3.3 static validation for FFI declarations, `--lib-prefix`, target-denied caps, and `--out-elf` gates.
def xa_ffi_validate_mod(mod):
    td = xa_cmod_target_desc(mod)
    isa = xa_tgt_isa(td)
    sym_pfx = xa_tgt_sym_pfx(td)
    out_obj_p = xa_cmod_out_obj_p(mod)
    lib_p = xa_cmod_lib_mode_p(mod)
    lib_pfx = xa_cmod_lib_prefix(mod)
    ffi = xa_cmod_ffi(mod)
    exts = (head(ffi) if pairp(ffi) else None)
    exps = (tail(ffi) if pairp(ffi) else None)
    if (xa_ffi_lib_prefix_valid_p(lib_pfx) is None):
        raise RuntimeError(("FFI error: invalid --lib-prefix identifier: " + str(lib_pfx)))
    elif (al_truthy(lib_p) and (not (xa_ffi_lib_prefix_reserved_why(lib_pfx) is None))):
        raise RuntimeError(("FFI error: --lib-prefix " + (lib_pfx + (" is reserved: " + xa_ffi_lib_prefix_reserved_why(lib_pfx)))))
    elif (al_truthy(lib_p) and (not al_truthy(out_obj_p))):
        raise RuntimeError("Target error: --lib requires --out-obj <path.o>")
    elif (al_truthy(lib_p) and (not (xa_cmod_xcmglobord(mod) is None))):
        raise RuntimeError("FFI error: --lib mode forbids mutable defvar globals")
    elif ((not al_truthy(out_obj_p)) and (not (exts is None))):
        raise RuntimeError("FFI error: extern-c requires --out-obj <path.o> (not supported in static --out-elf mode)")
    elif ((not al_truthy(lib_p)) and (not (exps is None))):
        raise RuntimeError("FFI error: export-c requires --lib (C-callable exports run on the library lifecycle; use --out-obj <path.o> --lib)")
    else:
        eff_deny = xa_caps_eff_deny_mask(mod)
        _dok = (
            True
            if al_num_eq(eff_deny, 0)
            else xa_ffi_check_denied_caps_loop(xa_cmod_xcmfunord(mod), xa_cmod_fncaps(mod), eff_deny)
        )
        has_ffi = (True if (not (exts is None)) else (True if (not (exps is None)) else lib_p))
        if (has_ffi is None):
            return mod
        else:
            t0 = xa_ffi_seed_sym_map(["main", "_start"], sym_pfx, sym("reserved"), {})
            t1 = xa_ffi_seed_sym_map(xa_ffi_lifecycle_names(lib_pfx), sym_pfx, sym("lifecycle"), t0)
            t2 = xa_ffi_validate_externs_loop(exts, isa, sym_pfx, xa_cmod_xcmfuns(mod), t1)
            tt = xa_cmod_typtbl(mod)
            ftypes = (None if (tt is None) else head(tt))
            stypes = (None if (tt is None) else head(tail(tt)))
            pal_imports = (None if (exps is None) else xa_air_rt_pal_import_names())
            _t3 = xa_ffi_validate_exports_loop(exps, mod, isa, sym_pfx, xa_cmod_xcmfuns(mod), ftypes, stypes, xa_cmod_utbl(mod), pal_imports, t2)
            return mod

# Tail-recursively collect and parse `(extern-c ...)` and `(export-c ...)` forms from a top-level form list.
def xa_ffi_collect_decls_loop(forms, exts, exps):
    if (forms is None):
        return cons(reverse(exts), reverse(exps))
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "extern-c"):
                return xa_ffi_collect_decls_loop(rem, cons(xa_ffi_parse_extern(f), exts), exps)
            elif al_equal(hn, "export-c"):
                return xa_ffi_collect_decls_loop(rem, exts, cons(xa_ffi_parse_export(f), exps))
            else:
                return xa_ffi_collect_decls_loop(rem, exts, exps)
        else:
            return xa_ffi_collect_decls_loop(rem, exts, exps)

# Collect and parse all `(extern-c ...)` and `(export-c ...)` declarations from `forms`, returning `(externs . exports)`.
def xa_ffi_collect_decls(forms):
    return xa_ffi_collect_decls_loop(forms, None, None)

# Convert an ASCII string to uppercase for deterministic C header include guards.
def xa_ffi_upper_ascii_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        ch = (
            al_sub("ABCDEFGHIJKLMNOPQRSTUVWXYZ", al_wrap((c - 97)), al_wrap((c - 96)))
            if ((c >= 97) and (c <= 122))
            else al_sub(s, i, al_wrap((i + 1)))
        )
        return xa_ffi_upper_ascii_loop(s, al_wrap((i + 1)), n, (acc + ch))

# Return the uppercase ASCII version of string `s`.
def xa_ffi_upper_ascii(s):
    return xa_ffi_upper_ascii_loop(s, 0, al_len(s), "")

# Map an FFI boundary type string to its C99 type spelling for `--emit-header`.
def xa_ffi_type_to_c99(ty):
    if al_equal(ty, "i64"):
        return "int64_t"
    elif al_equal(ty, "u64"):
        return "uint64_t"
    elif al_equal(ty, "i32"):
        return "int32_t"
    elif al_equal(ty, "u32"):
        return "uint32_t"
    elif al_equal(ty, "f64"):
        return "double"
    elif al_equal(ty, "f32"):
        return "float"
    elif al_equal(ty, "bool"):
        return "bool"
    elif al_equal(ty, "c-ptr"):
        return "void *"
    elif al_equal(ty, "c-str"):
        return "const char *"
    elif al_equal(ty, "void"):
        return "void"
    else:
        raise RuntimeError(("FFI error: unknown FFI type for C99 header: " + str(ty)))

# Test whether `s` is a C99 or C++ keyword that cannot be used bare as a parameter name in a header.
def xa_ffi_c_keyword_p(s):
    return xa_ffi_str_in_p(s, [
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

# Replace non-C-identifier characters in parameter name `s` with `_` for clean C99/C++ prototypes.
def xa_ffi_sanitize_param_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        ch = (al_sub(s, i, al_wrap((i + 1))) if al_truthy(xa_ffi_c_ident_cont_p(c)) else "_")
        return xa_ffi_sanitize_param_loop(s, al_wrap((i + 1)), n, (acc + ch))

# Produce a valid, non-keyword C99/C++ parameter identifier from an Alien parameter name and index.
def xa_ffi_c_param_name(raw, idx):
    s0 = (
        xa_ffi_sanitize_param_loop(raw, 0, al_len(raw), "")
        if (stringp(raw) and (al_len(raw) > 0))
        else ("arg" + str(idx))
    )
    s1 = (s0 if al_truthy(xa_ffi_c_ident_start_p(al_at(s0, 0))) else ("p_" + s0))
    if al_truthy(xa_ffi_c_keyword_p(s1)):
        return ("p_" + s1)
    else:
        return s1

# Format a C99 declaration pair (`type` + `name`) without a redundant space after `*`.
def xa_ffi_c99_decl(cty, name):
    n = al_len(cty)
    if ((n > 0) and al_num_eq(al_at(cty, al_wrap((n - 1))), 42)):
        return (cty + name)
    else:
        return (cty + (" " + name))

# Suffix a colliding C99 parameter candidate with _<k> until unique in seen.
def xa_ffi_c99_dedup_param_k(cand, k, seen):
    nm = (cand + ("_" + str(k)))
    if (not (nm in seen)):
        return nm
    else:
        return xa_ffi_c99_dedup_param_k(cand, al_wrap((k + 1)), seen)

# Resolve a sanitized C99 parameter name against seen names, appending _<idx> on collision.
def xa_ffi_c99_dedup_param(base, idx, seen):
    if (not (base in seen)):
        return base
    else:
        cand = (base + ("_" + str(idx)))
        if (not (cand in seen)):
            return cand
        else:
            return xa_ffi_c99_dedup_param_k(cand, 1, seen)

# Format a typed FFI parameter list into a C99 parameter list string (emitting `"void"` when empty).
def xa_ffi_c99_params_loop(ps, idx, seen, acc):
    if (ps is None):
        if al_num_eq(idx, 0):
            return "void"
        else:
            return acc
    else:
        p = head(ps)
        pnm0 = xa_ffi_c_param_name(head(p), idx)
        pnm = xa_ffi_c99_dedup_param(pnm0, idx, seen)
        nseen = map_put(seen, pnm, True)
        cty = xa_ffi_type_to_c99(tail(p))
        decl = xa_ffi_c99_decl(cty, pnm)
        nacc = (decl if al_num_eq(idx, 0) else (acc + (", " + decl)))
        return xa_ffi_c99_params_loop(tail(ps), al_wrap((idx + 1)), nseen, nacc)

# Format all `(export-c ...)` entries into C99 function prototype lines.
def xa_ffi_emit_exports_loop(exps, acc):
    if (exps is None):
        return acc
    else:
        d = head(exps)
        csym = xa_ffi_exp_c_sym(d)
        ps = xa_ffi_exp_params(d)
        rty = xa_ffi_exp_ret(d)
        ret_c = xa_ffi_type_to_c99(rty)
        ps_c = xa_ffi_c99_params_loop(ps, 0, {}, "")
        line = (xa_ffi_c99_decl(ret_c, csym) + ("(" + (ps_c + ");\n")))
        return xa_ffi_emit_exports_loop(tail(exps), (acc + line))

# Concatenate a list of strings in order into a single string.
def xa_ffi_join_strs(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_ffi_join_strs(tail(xs), (acc + head(xs)))

# Emit a deterministic, C99/C++-compatible header declaring the 5 lifecycle exports and every `(export-c ...)` entry.
def xa_ffi_emit_header(exports, lib_pfx):
    pfx = ("" if (lib_pfx is None) else lib_pfx)
    if (xa_ffi_lib_prefix_valid_p(pfx) is None):
        raise RuntimeError(("FFI error: invalid --lib-prefix identifier: " + str(pfx)))
    else:
        guard = (
            ("ALIEN_FFI_" + (xa_ffi_upper_ascii(pfx) + "_EXPORTS_H"))
            if (al_len(pfx) > 0)
            else "ALIEN_FFI_EXPORTS_H"
        )
        hdr = xa_ffi_join_strs([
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
        ], "")
        incs = ("#include <stdint.h>\n#include <stddef.h>\n#include <stdbool.h>\n\n" + "#ifdef __cplusplus\nextern \"C\" {\n#endif\n\n")
        life = xa_ffi_join_strs([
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
        ], "")
        body = (
            ""
            if (exports is None)
            else ("/* User-exported Alien functions (export-c) */\n" + (xa_ffi_emit_exports_loop(exports, "") + "\n"))
        )
        ftr = ("#ifdef __cplusplus\n}\n#endif\n\n#endif /* " + (guard + " */\n"))
        return xa_ffi_join_strs([hdr, incs, life, body, ftr], "")

