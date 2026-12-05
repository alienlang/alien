% [Alien pure view (erlang) | 60 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_ffi_mk_extern/4, xa_ffi_mk_export/4, xa_ffi_ext_alien_name/1, xa_ffi_ext_c_sym/1, xa_ffi_ext_params/1, xa_ffi_ext_ret/1, xa_ffi_exp_c_sym/1, xa_ffi_exp_alien_fn/1, xa_ffi_exp_params/1, xa_ffi_exp_ret/1, xa_ffi_c_ident_start_p/1, xa_ffi_c_ident_cont_p/1, xa_ffi_c_ident_loop/3, xa_ffi_c_ident_p/1, xa_ffi_lib_prefix_valid_p/1, xa_ffi_list_len_loop/2, xa_ffi_list_len/1, xa_ffi_str_in_p/2, xa_ffi_type_tok/1, xa_ffi_param_type_valid_p/1, xa_ffi_ret_type_valid_p/1, xa_ffi_type_is_fpr_p/1, xa_ffi_type_to_alien_norm/1, xa_ffi_raw_type_atom/1, xa_ffi_alien_type_compat_p/4, xa_ffi_parse_params_loop/4, xa_ffi_parse_extern/1, xa_ffi_parse_export/1, xa_ffi_count_regs_loop/3, xa_ffi_check_abi_regs/3, xa_ffi_lifecycle_names/1, xa_ffi_norm_sym/2, xa_ffi_param_types_eq_p/2, xa_ffi_sigs_equal_p/4, xa_ffi_internal_prefix/1, xa_ffi_libc_reserved_p/1, xa_ffi_export_reserved_why/2, xa_ffi_lifecycle_reserved_loop/1, xa_ffi_lib_prefix_reserved_why/1, xa_ffi_seed_sym_map/4, xa_ffi_validate_externs_loop/5, xa_ffi_check_exp_params_loop/6, xa_ffi_validate_exports_loop/10, xa_ffi_check_denied_caps_loop/3, xa_ffi_validate_mod/1, xa_ffi_collect_decls_loop/3, xa_ffi_collect_decls/1, xa_ffi_upper_ascii_loop/4, xa_ffi_upper_ascii/1, xa_ffi_type_to_c99/1, xa_ffi_c_keyword_p/1, xa_ffi_sanitize_param_loop/4, xa_ffi_c_param_name/2, xa_ffi_c99_decl/2, xa_ffi_c99_dedup_param_k/3, xa_ffi_c99_dedup_param/3, xa_ffi_c99_params_loop/4, xa_ffi_emit_exports_loop/2, xa_ffi_join_strs/2, xa_ffi_emit_header/2]).

%% Construct a normalized extern-c declaration record: (extern-c alien-name c-sym params-typed ret-type).
xa_ffi_mk_extern(AlienName, CSym, ParamsTyped, RetType) ->
    ['extern-c', AlienName, CSym, ParamsTyped, RetType].

%% Construct a normalized export-c declaration record: (export-c c-sym alien-fn params-typed ret-type).
xa_ffi_mk_export(CSym, AlienFn, ParamsTyped, RetType) ->
    ['export-c', CSym, AlienFn, ParamsTyped, RetType].

%% Return the Alien-side binding name of an extern-c declaration.
xa_ffi_ext_alien_name(D) ->
    al_nth(1, D).

%% Return the logical C linker symbol name of an extern-c declaration.
xa_ffi_ext_c_sym(D) ->
    al_nth(2, D).

%% Return the typed parameter list ((name . ffi-ty) ...) of an extern-c declaration.
xa_ffi_ext_params(D) ->
    al_nth(3, D).

%% Return the FFI return type string of an extern-c declaration.
xa_ffi_ext_ret(D) ->
    al_nth(4, D).

%% Return the logical C linker symbol name of an export-c declaration.
xa_ffi_exp_c_sym(D) ->
    al_nth(1, D).

%% Return the target Alien function name of an export-c declaration.
xa_ffi_exp_alien_fn(D) ->
    al_nth(2, D).

%% Return the typed parameter list ((name . ffi-ty) ...) of an export-c declaration.
xa_ffi_exp_params(D) ->
    al_nth(3, D).

%% Return the FFI return type string of an export-c declaration.
xa_ffi_exp_ret(D) ->
    al_nth(4, D).

%% Check whether an ASCII byte code is a valid C identifier leading character (`A-Z`, `a-z`, `_`).
xa_ffi_c_ident_start_p(C) ->
    (((C >= 65) andalso (C =< 90)) orelse ((C >= 97) andalso (C =< 122)) orelse (C =:= 95)).

%% Check whether an ASCII byte code is a valid C identifier continuation character (`A-Z`, `a-z`, `0-9`, `_`).
xa_ffi_c_ident_cont_p(C) ->
    case xa_ffi_c_ident_start_p(C) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((C >= 48) andalso (C =< 57))
    end.

%% Tail-recursively verify every character in `s` from index `i` to `n` is a valid C identifier continuation.
xa_ffi_c_ident_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(xa_ffi_c_ident_cont_p(al_at(S, I))) of
            true -> xa_ffi_c_ident_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Return true when `s` is a non-empty string matching `^[A-Za-z_][A-Za-z0-9_]*$`.
xa_ffi_c_ident_p(S) ->
    case (al_null(is_list(S)) orelse (al_len(S) =:= 0)) of
        true -> nil;
        false -> case al_truthy(xa_ffi_c_ident_start_p(al_at(S, 0))) of
            true -> xa_ffi_c_ident_loop(S, 1, al_len(S));
            false -> nil
        end
    end.

%% Return true when `--lib-prefix` is empty or a valid C identifier.
xa_ffi_lib_prefix_valid_p(Pfx) ->
    case is_list(Pfx) of
        true ->
            case (al_len(Pfx) =:= 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_ffi_c_ident_p(Pfx)
            end;
        false -> nil
    end.

%% Tail-recursively compute the length of a proper list, returning -1 for improper lists.
xa_ffi_list_len_loop(Xs, N) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> N;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_ffi_list_len_loop(al_cdr(Xs), al_wrap((N + 1)));
            false -> -1
        end
    end.

%% Return the length of proper list `xs`, or -1 if `xs` is improper.
xa_ffi_list_len(Xs) ->
    xa_ffi_list_len_loop(Xs, 0).

%% Test whether string `s` appears in string list `xs`.
xa_ffi_str_in_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (S =:= al_car(Xs)) of
            true -> true;
            false -> xa_ffi_str_in_p(S, al_cdr(Xs))
        end
    end.

%% Normalize an FFI type token (symbol or string) to a lowercase string, or nil if invalid.
xa_ffi_type_tok(X) ->
    case is_atom(X) of
        true -> string:lowercase(al_str(X));
        false -> case is_list(X) of
            true -> string:lowercase(X);
            false -> nil
        end
    end.

%% Return true when `ty` is in the v1 closed FFI parameter type subset (excludes `void`).
xa_ffi_param_type_valid_p(Ty) ->
    (is_list(Ty) andalso
        ((Ty =:= "i64") orelse
            (Ty =:= "u64") orelse
            (Ty =:= "i32") orelse
            (Ty =:= "u32") orelse
            (Ty =:= "f64") orelse
            (Ty =:= "f32") orelse
            (Ty =:= "bool") orelse
            (Ty =:= "c-ptr") orelse
            (Ty =:= "c-str"))).

%% Return true when `ty` is in the v1 closed FFI return type subset (excludes `c-str`).
xa_ffi_ret_type_valid_p(Ty) ->
    (is_list(Ty) andalso
        ((Ty =:= "i64") orelse
            (Ty =:= "u64") orelse
            (Ty =:= "i32") orelse
            (Ty =:= "u32") orelse
            (Ty =:= "f64") orelse
            (Ty =:= "f32") orelse
            (Ty =:= "bool") orelse
            (Ty =:= "c-ptr") orelse
            (Ty =:= "void"))).

%% Return true when FFI type `ty` is passed/returned in a floating-point register (`f64` or `f32`).
xa_ffi_type_is_fpr_p(Ty) ->
    ((Ty =:= "f64") orelse (Ty =:= "f32")).

%% Map an FFI boundary type string to its gradual-type normal form (`1`=int/i64, `"f64"`, `"bool"`, `"str"`, `0`=any).
xa_ffi_type_to_alien_norm(Ty) ->
    case ((Ty =:= "i64") orelse
        (Ty =:= "u64") orelse
        (Ty =:= "i32") orelse
        (Ty =:= "u32") orelse
        (Ty =:= "c-ptr")) of
        true -> 1;
        false -> case ((Ty =:= "f64") orelse (Ty =:= "f32")) of
            true -> "f64";
            false -> case (Ty =:= "bool") of
                true -> "bool";
                false -> case (Ty =:= "c-str") of
                    true -> "str";
                    false -> 0
                end
            end
        end
    end.

%% Extract the lowercased atomic raw type symbol string from `raw-ty`, or nil if absent/compound.
xa_ffi_raw_type_atom(RawTy) ->
    case (RawTy =:= nil orelse RawTy =:= []) of
        true -> nil;
        false -> case is_atom(RawTy) of
            true -> string:lowercase(al_str(RawTy));
            false -> case is_list(RawTy) of
                true -> string:lowercase(RawTy);
                false -> nil
            end
        end
    end.

%% Check exact §3.2 Alien type compatibility between an FFI boundary type and an Alien param/return annotation.
xa_ffi_alien_type_compat_p(FfiTy, NormTy, RawTy, IsRetP) ->
    Ratom = xa_ffi_raw_type_atom(RawTy),
    case (al_truthy(IsRetP) andalso (FfiTy =:= "void")) of
        true -> true;
        false -> case ((NormTy =:= 0) andalso ((Ratom =:= nil orelse Ratom =:= []) orelse (Ratom =:= "any"))) of
            true -> true;
            false -> case (FfiTy =:= "i64") of
                true -> ((NormTy =:= 1) andalso
                    ((Ratom =:= nil orelse Ratom =:= []) orelse
                        (Ratom =:= "int") orelse
                        (Ratom =:= "i64") orelse
                        (Ratom =:= "fixnum")));
                false -> case ((FfiTy =:= "u64") orelse (FfiTy =:= "c-ptr")) of
                    true -> ((NormTy =:= 1) andalso ((Ratom =:= nil orelse Ratom =:= []) orelse (Ratom =:= "int")));
                    false -> case ((FfiTy =:= "i32") orelse (FfiTy =:= "u32")) of
                        true -> ((NormTy =:= 1) andalso
                            ((Ratom =:= nil orelse Ratom =:= []) orelse
                                (Ratom =:= "i64") orelse
                                (Ratom =:= "int") orelse
                                (Ratom =:= "fixnum")));
                        false -> case ((FfiTy =:= "f64") orelse (FfiTy =:= "f32")) of
                            true -> (NormTy =:= "f64");
                            false -> case (FfiTy =:= "bool") of
                                true -> (NormTy =:= "bool");
                                false -> case (FfiTy =:= "c-str") of
                                    true -> (NormTy =:= "str");
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Parse and validate a typed FFI parameter list `((p0 ty0) ...)` into `((name . ffi-ty) ...)`.
xa_ffi_parse_params_loop(Ps, Seen, Acc, Ctx) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            case (al_null((is_list(P) andalso P =/= [])) orelse
                (not (xa_ffi_list_len(P) =:= 2)) orelse
                al_null(is_atom(al_car(P)))) of
                true -> error(("FFI error in " ++ (Ctx ++ ": parameter must be (name type)")));
                false ->
                    Pnm = al_str(al_car(P)),
                    Ty = xa_ffi_type_tok(al_nth(1, P)),
                    case al_truthy(xa_ffi_str_in_p(Pnm, Seen)) of
                        true -> error(("FFI error in " ++ (Ctx ++ (": duplicate parameter name " ++ Pnm))));
                        false -> case (Ty =:= "void") of
                            true -> error(("FFI error in " ++ (Ctx ++ ": void is only allowed as a return type")));
                            false -> case al_null(xa_ffi_param_type_valid_p(Ty)) of
                                true -> error(("FFI error in " ++ (Ctx ++ (": invalid FFI parameter type " ++ al_str(al_nth(1, P))))));
                                false -> xa_ffi_parse_params_loop(al_cdr(Ps), al_cons(Pnm, Seen), al_cons(al_cons(Pnm, Ty), Acc), Ctx)
                            end
                        end
                    end
            end
    end.

%% Parse and validate a top-level `(extern-c alien-name "c_sym" ((p0 ty0) ...) -> ret-ty)` form.
xa_ffi_parse_extern(Form) ->
    case (al_null((is_list(Form) andalso Form =/= [])) orelse (not (xa_ffi_list_len(Form) =:= 6))) of
        true -> error("FFI error: extern-c requires (extern-c alien-name \"c_sym\" ((p0 ty0) ...) -> ret-ty)");
        false ->
            AnameSym = al_nth(1, Form),
            CSym = al_nth(2, Form),
            RawPs = al_nth(3, Form),
            Arrow = al_nth(4, Form),
            RawRet = al_nth(5, Form),
            case (al_null(is_atom(AnameSym)) orelse
                (AnameSym =:= nil orelse AnameSym =:= []) orelse
                (AnameSym =:= true)) of
                true -> error("FFI error: extern-c alien-name must be a non-reserved symbol");
                false -> case al_truthy(begin
                    Low = string:lowercase(al_str(AnameSym)),
                    ((al_len(Low) >= 5) andalso (al_sub(Low, 0, 5) =:= "__xa_"))
                end) of
                    true -> error(("FFI error: extern-c alien-name cannot start with __xa_: " ++ al_str(AnameSym)));
                    false -> case al_null(xa_ffi_c_ident_p(CSym)) of
                        true -> error(("FFI error: extern-c C symbol must be a valid C identifier: " ++ al_str(CSym)));
                        false -> case (xa_ffi_list_len(RawPs) < 0) of
                            true -> error(("FFI error in extern-c " ++ (al_str(AnameSym) ++ ": parameter list must be a proper list")));
                            false -> case (al_null(is_atom(Arrow)) orelse (not (al_str(Arrow) =:= "->"))) of
                                true -> error(("FFI error in extern-c " ++ (al_str(AnameSym) ++ ": expected -> before return type")));
                                false -> Ctx = ("extern-c " ++ al_str(AnameSym)),
                                Params = xa_ffi_parse_params_loop(RawPs, nil, nil, Ctx),
                                Rty = xa_ffi_type_tok(RawRet),
                                case (Rty =:= "c-str") of
                                    true -> error(("FFI error in " ++ (Ctx ++ ": c-str is param-only and disallowed as return type in v1")));
                                    false -> case al_null(xa_ffi_ret_type_valid_p(Rty)) of
                                        true -> error(("FFI error in " ++ (Ctx ++ (": invalid FFI return type " ++ al_str(RawRet)))));
                                        false -> xa_ffi_mk_extern(al_str(AnameSym), CSym, Params, Rty)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Parse and validate a top-level `(export-c "c_sym" alien-fn ((p0 ty0) ...) -> ret-ty)` form.
xa_ffi_parse_export(Form) ->
    case (al_null((is_list(Form) andalso Form =/= [])) orelse (not (xa_ffi_list_len(Form) =:= 6))) of
        true -> error("FFI error: export-c requires (export-c \"c_sym\" alien-fn ((p0 ty0) ...) -> ret-ty)");
        false ->
            CSym = al_nth(1, Form),
            AfnSym = al_nth(2, Form),
            RawPs = al_nth(3, Form),
            Arrow = al_nth(4, Form),
            RawRet = al_nth(5, Form),
            case al_null(xa_ffi_c_ident_p(CSym)) of
                true -> error(("FFI error: export-c C symbol must be a valid C identifier: " ++ al_str(CSym)));
                false -> case (al_null(is_atom(AfnSym)) orelse (AfnSym =:= nil orelse AfnSym =:= []) orelse (AfnSym =:= true)) of
                    true -> error("FFI error: export-c target function must be a non-reserved symbol");
                    false -> case (xa_ffi_list_len(RawPs) < 0) of
                        true -> error(("FFI error in export-c " ++ (CSym ++ ": parameter list must be a proper list")));
                        false -> case (al_null(is_atom(Arrow)) orelse (not (al_str(Arrow) =:= "->"))) of
                            true -> error(("FFI error in export-c " ++ (CSym ++ ": expected -> before return type")));
                            false -> Ctx = ("export-c " ++ CSym),
                            Params = xa_ffi_parse_params_loop(RawPs, nil, nil, Ctx),
                            Rty = xa_ffi_type_tok(RawRet),
                            case (Rty =:= "c-str") of
                                true -> error(("FFI error in " ++ (Ctx ++ ": c-str is param-only and disallowed as return type in v1")));
                                false -> case al_null(xa_ffi_ret_type_valid_p(Rty)) of
                                    true -> error(("FFI error in " ++ (Ctx ++ (": invalid FFI return type " ++ al_str(RawRet)))));
                                    false -> xa_ffi_mk_export(CSym, al_str(AfnSym), Params, Rty)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Tail-recursively count GPR and FPR arguments in a typed FFI parameter list.
xa_ffi_count_regs_loop(Params, Gpr, Fpr) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> al_cons(Gpr, Fpr);
        false ->
            Ty = al_cdr(al_car(Params)),
            case al_truthy(xa_ffi_type_is_fpr_p(Ty)) of
                true -> xa_ffi_count_regs_loop(al_cdr(Params), Gpr, al_wrap((Fpr + 1)));
                false -> xa_ffi_count_regs_loop(al_cdr(Params), al_wrap((Gpr + 1)), Fpr)
            end
    end.

%% Enforce v1 register-only C ABI parameter limits (6 GPR + 8 FPR on x86-64; 8 GPR + 8 FPR on AArch64).
xa_ffi_check_abi_regs(Params, Isa, Ctx) ->
    Rc = xa_ffi_count_regs_loop(Params, 0, 0),
    Gpr = al_car(Rc),
    Fpr = al_cdr(Rc),
    MaxGpr = case (Isa =:= "aarch64") of
        true -> 8;
        false -> 6
    end,
    case (Gpr > MaxGpr) of
        true -> error(("FFI error in " ++ (Ctx ++ (": too many integer/pointer params (" ++ (al_str(Gpr) ++ (", max " ++ (al_str(MaxGpr) ++ (" on " ++ (Isa ++ ")")))))))));
        false -> case (Fpr > 8) of
            true -> error(("FFI error in " ++ (Ctx ++ (": too many floating-point params (" ++ (al_str(Fpr) ++ ", max 8)")))));
            false -> true
        end
    end.

%% Return the 5 logical C lifecycle export names with `--lib-prefix` applied.
xa_ffi_lifecycle_names(LibPfx) ->
    [
        (LibPfx ++ "alien_abi_version"),
        (LibPfx ++ "alien_lib_init"),
        (LibPfx ++ "alien_lib_thread_detach"),
        (LibPfx ++ "alien_lib_shutdown"),
        (LibPfx ++ "alien_last_error")
    ].

%% Normalize a logical C symbol name to its target linker symbol name by prepending `sym-pfx`.
xa_ffi_norm_sym(SymPfx, CName) ->
    (SymPfx ++ CName).

%% Compare two FFI parameter lists for identical boundary type sequences.
xa_ffi_param_types_eq_p(P1, P2) ->
    case ((P1 =:= nil orelse P1 =:= []) andalso (P2 =:= nil orelse P2 =:= [])) of
        true -> true;
        false -> case ((P1 =:= nil orelse P1 =:= []) orelse (P2 =:= nil orelse P2 =:= [])) of
            true -> nil;
            false -> case (al_cdr(al_car(P1)) =:= al_cdr(al_car(P2))) of
                true -> xa_ffi_param_types_eq_p(al_cdr(P1), al_cdr(P2));
                false -> nil
            end
        end
    end.

%% Return true when two FFI declarations have identical C parameter types and return type.
xa_ffi_sigs_equal_p(P1, R1, P2, R2) ->
    case (R1 =:= R2) of true -> xa_ffi_param_types_eq_p(P1, P2); false -> nil end.

%% Return the internal runtime namespace prefix ("rt_", "xa_" or "acr_") that C symbol s starts with, or nil:
%% the compiled object defines its runtime routines, trampolines and globals under these prefixes.
xa_ffi_internal_prefix(S) ->
    case ((al_len(S) >= 3) andalso (al_sub(S, 0, 3) =:= "rt_")) of
        true -> "rt_";
        false -> case ((al_len(S) >= 3) andalso (al_sub(S, 0, 3) =:= "xa_")) of
            true -> "xa_";
            false -> case ((al_len(S) >= 4) andalso (al_sub(S, 0, 4) =:= "acr_")) of
                true -> "acr_";
                false -> nil
            end
        end
    end.

%% Test whether s is a core libc/libm/loader symbol that a library export must never interpose process-wide.
xa_ffi_libc_reserved_p(S) ->
    xa_ffi_str_in_p(
        S,
        [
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
        ]
    ).

%% Explain why an export-c C symbol is reserved (internal runtime namespace, C-reserved identifier, the pthread or
%% runtime-import namespace, or a core libc name whose global definition would interpose the host process), or nil.
xa_ffi_export_reserved_why(S, PalImports) ->
    Ip = xa_ffi_internal_prefix(S),
    case (not (Ip =:= nil orelse Ip =:= [])) of
        true -> ("the internal runtime namespace " ++ Ip);
        false -> case ((al_len(S) >= 2) andalso (al_sub(S, 0, 2) =:= "__")) of
            true -> "a reserved C identifier (leading __)";
            false -> case ((al_len(S) >= 2) andalso
                (al_at(S, 0) =:= 95) andalso
                (al_at(S, 1) >= 65) andalso
                (al_at(S, 1) =< 90)) of
                true -> "a reserved C identifier (leading _ and an uppercase letter)";
                false -> case ((al_len(S) >= 8) andalso (al_sub(S, 0, 8) =:= "pthread_")) of
                    true -> "the pthread namespace the runtime imports";
                    false -> case al_truthy(xa_ffi_str_in_p(S, PalImports)) of
                        true -> "a libc/libSystem symbol the Alien runtime imports";
                        false -> case al_truthy(xa_ffi_libc_reserved_p(S)) of
                            true -> "a core libc/loader symbol (a global definition would interpose it)";
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Return the first reserved-name explanation (`<symbol> is reserved: <why>`) among the generated lifecycle symbol
%% names, or nil.
xa_ffi_lifecycle_reserved_loop(Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            Why = xa_ffi_export_reserved_why(al_car(Names), nil),
            case (Why =:= nil orelse Why =:= []) of
                true -> xa_ffi_lifecycle_reserved_loop(al_cdr(Names));
                false -> (al_car(Names) ++ (" is reserved: " ++ Why))
            end
    end.

%% Explain why `--lib-prefix` pfx is reserved, or nil: a leading underscore is reserved for C file-scope identifiers
%% (and turns into a double underscore in Apple Mach-O names), and every generated lifecycle symbol (pfx +
%% alien_lib_init, ...) must pass the export-c reserved-name rules (runtime rt_/xa_/acr_ namespaces, __, _[A-Z],
%% pthread_).
xa_ffi_lib_prefix_reserved_why(Pfx) ->
    case ((not is_list(Pfx)) orelse (al_len(Pfx) =:= 0)) of
        true -> nil;
        false -> case (al_at(Pfx, 0) =:= 95) of
            true -> "a leading underscore is reserved for C file-scope identifiers";
            false -> xa_ffi_lifecycle_reserved_loop(xa_ffi_lifecycle_names(Pfx))
        end
    end.

%% Seed a symbol collision map with a list of normalized reserved/lifecycle symbol names.
xa_ffi_seed_sym_map(Names, SymPfx, Tag, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Nsym = xa_ffi_norm_sym(SymPfx, al_car(Names)),
            Hit = xa_sb_get_val(Nsym, Tbl),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> error(("FFI error: linker symbol collision on " ++ Nsym));
                false -> xa_ffi_seed_sym_map(al_cdr(Names), SymPfx, Tag, xa_sb_put(Nsym, al_cons(Tag, al_car(Names)), Tbl))
            end
    end.

%% Validate all `(extern-c ...)` declarations for ABI limits, internal runtime namespaces (an rt_/xa_/acr_ import
%% would bind to the object's own routine with the C ABI), duplicate or function-shadowing Alien bindings, and linker
%% symbol collisions.
xa_ffi_validate_externs_loop(Exts, Isa, SymPfx, Funs, Tbl) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> Tbl;
        false ->
            D = al_car(Exts),
            Anm = xa_ffi_ext_alien_name(D),
            Csym = xa_ffi_ext_c_sym(D),
            Ps = xa_ffi_ext_params(D),
            Rty = xa_ffi_ext_ret(D),
            Nsym = xa_ffi_norm_sym(SymPfx, Csym),
            Akey = (" ?extern-c-binding:" ++ string:lowercase(Anm)),
            Ahit = xa_sb_get_val(Akey, Tbl),
            Ip = xa_ffi_internal_prefix(Csym),
            _Rok = xa_ffi_check_abi_regs(Ps, Isa, ("extern-c " ++ Anm)),
            Hit = xa_sb_get_val(Nsym, Tbl),
            case (not (Ip =:= nil orelse Ip =:= [])) of
                true -> error(("FFI error: extern-c symbol " ++ (Csym ++ (" uses the internal runtime namespace " ++ Ip))));
                false -> case ((not (Ahit =:= nil orelse Ahit =:= [])) andalso
                    (not ((al_car(Ahit) =:= Csym) andalso
                        al_truthy(xa_ffi_sigs_equal_p(Ps, Rty, al_nth(1, Ahit), al_nth(2, Ahit)))))) of
                    true -> error(("FFI error: duplicate extern-c binding " ++ (Anm ++ " with a different C symbol or signature")));
                    false -> case ((not (Funs =:= nil orelse Funs =:= [])) andalso
                        (not al_null(xa_sb_get_val(string:lowercase(Anm), Funs)))) of
                        true -> error(("FFI error: extern-c binding " ++ (Anm ++ " collides with a defined function")));
                        false -> case (Hit =:= nil orelse Hit =:= []) of
                            true -> xa_ffi_validate_externs_loop(
                                al_cdr(Exts),
                                Isa,
                                SymPfx,
                                Funs,
                                xa_sb_put(Akey, [Csym, Ps, Rty], xa_sb_put(Nsym, ['extern-c', Ps, Rty, Anm], Tbl))
                            );
                            false -> case (al_car(Hit) =:= 'extern-c') of
                                true -> case al_truthy(xa_ffi_sigs_equal_p(Ps, Rty, al_nth(1, Hit), al_nth(2, Hit))) of
                                    true -> xa_ffi_validate_externs_loop(al_cdr(Exts), Isa, SymPfx, Funs, xa_sb_put(Akey, [Csym, Ps, Rty], Tbl));
                                    false -> error(("FFI error: conflicting extern-c signatures for C symbol " ++ Csym))
                                end;
                                false -> error(("FFI error: extern-c symbol collides with " ++ (al_str(al_car(Hit)) ++ (" symbol " ++ Nsym))))
                            end
                        end
                    end
                end
            end
    end.

%% Check every `(export-c ...)` parameter type against the target Alien function's normalized and raw types.
xa_ffi_check_exp_params_loop(FfiPs, NormPs, RawPs, Idx, Csym, Afn) ->
    case (FfiPs =:= nil orelse FfiPs =:= []) of
        true -> true;
        false ->
            Fty = al_cdr(al_car(FfiPs)),
            Nty = case (is_list(NormPs) andalso NormPs =/= []) of
                true -> al_car(NormPs);
                false -> 0
            end,
            Rty = case (is_list(RawPs) andalso RawPs =/= []) of
                true -> al_car(RawPs);
                false -> nil
            end,
            case al_truthy(xa_ffi_alien_type_compat_p(Fty, Nty, Rty, nil)) of
                true ->
                    xa_ffi_check_exp_params_loop(
                        al_cdr(FfiPs),
                        case (is_list(NormPs) andalso NormPs =/= []) of
                            true -> al_cdr(NormPs);
                            false -> nil
                        end,
                        case (is_list(RawPs) andalso RawPs =/= []) of
                            true -> al_cdr(RawPs);
                            false -> nil
                        end,
                        al_wrap((Idx + 1)),
                        Csym,
                        Afn
                    );
                false -> error(("FFI error in export-c " ++ (Csym ++ (": parameter " ++ (al_str(Idx) ++ (" of " ++ (Afn ++ (" is incompatible with FFI type " ++ Fty))))))))
            end
    end.

%% Validate all `(export-c ...)` declarations against target functions, ABI limits, reserved names (internal runtime
%% namespaces, C-reserved identifiers, pthread/runtime imports and core libc symbols), and linker symbol uniqueness.
xa_ffi_validate_exports_loop(Exps, Mod, Isa, SymPfx, Funs, Ftypes, Stypes, Utbl, PalImports, Tbl) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> Tbl;
        false ->
            D = al_car(Exps),
            Csym = xa_ffi_exp_c_sym(D),
            Afn = xa_ffi_exp_alien_fn(D),
            Ps = xa_ffi_exp_params(D),
            Rty = xa_ffi_exp_ret(D),
            Nsym = xa_ffi_norm_sym(SymPfx, Csym),
            Why = xa_ffi_export_reserved_why(Csym, PalImports),
            _Why = case (Why =:= nil orelse Why =:= []) of
                true -> true;
                false -> error(("FFI error: export-c symbol " ++ (Csym ++ (" is reserved: " ++ Why))))
            end,
            _Rok = xa_ffi_check_abi_regs(Ps, Isa, ("export-c " ++ Csym)),
            Hit = xa_sb_get_val(Nsym, Tbl),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> error(("FFI error: export-c symbol collides with " ++ (al_str(al_car(Hit)) ++ (" symbol " ++ Nsym))));
                false ->
                    Frec = xa_sb_get_val(Afn, Funs),
                    case (Frec =:= nil orelse Frec =:= []) of
                        true -> error(("FFI error in export-c " ++ (Csym ++ (": undefined target function " ++ Afn))));
                        false -> case ((not al_null(xa_sb_get_val((" ?gfntp:" ++ Afn), Stypes))) orelse
                            (not al_null(xa_sb_get_val((" ?gfneff:" ++ Afn), Stypes)))) of
                            true -> error(("FFI error in export-c " ++ (Csym ++ (": target function " ++ (Afn ++ " cannot be generic")))));
                            false -> case al_truthy(begin
                                Rc = xa_cmod_declared_retcnt(Afn, Mod),
                                (is_number(Rc) andalso (not (Rc =:= 1)))
                            end) of
                                true -> error(("FFI error in export-c " ++ (Csym ++ (": target function " ++ (Afn ++ " cannot return multiple values")))));
                                false -> case (not (al_nth(1, Frec) =:= xa_ffi_list_len(Ps))) of
                                    true -> error(("FFI error in export-c " ++ (Csym ++ (": arity mismatch for " ++ (Afn ++ (" (expected " ++ (al_str(al_nth(1, Frec)) ++ (", got " ++ (al_str(xa_ffi_list_len(Ps)) ++ ")")))))))));
                                    false -> case (not al_null(xa_sb_get_val(Afn, Utbl))) of
                                        true -> error(("FFI error in export-c " ++ (Csym ++ (": target function " ++ (Afn ++ " cannot use affine !T types")))));
                                        false -> Ft = case (Ftypes =:= nil orelse Ftypes =:= []) of
                                            true -> nil;
                                            false -> xa_sb_get_val(Afn, Ftypes)
                                        end,
                                        NormPs = case (is_list(Ft) andalso Ft =/= []) of
                                            true -> al_car(Ft);
                                            false -> nil
                                        end,
                                        NormRet = case (is_list(Ft) andalso Ft =/= []) of
                                            true -> al_cdr(Ft);
                                            false -> 0
                                        end,
                                        RawRec = case (Stypes =:= nil orelse Stypes =:= []) of
                                            true -> nil;
                                            false -> xa_sb_get_val((" ?ffi_raw:" ++ Afn), Stypes)
                                        end,
                                        RawPs = case (is_list(RawRec) andalso RawRec =/= []) of
                                            true -> al_car(RawRec);
                                            false -> nil
                                        end,
                                        RawRet = case (is_list(RawRec) andalso RawRec =/= []) of
                                            true -> al_cdr(RawRec);
                                            false -> nil
                                        end,
                                        _Pok = xa_ffi_check_exp_params_loop(Ps, NormPs, RawPs, 0, Csym, Afn),
                                        case al_null(xa_ffi_alien_type_compat_p(Rty, NormRet, RawRet, true)) of
                                            true -> error(("FFI error in export-c " ++ (Csym ++ (": return type of " ++ (Afn ++ (" is incompatible with FFI type " ++ Rty))))));
                                            false ->
                                                xa_ffi_validate_exports_loop(
                                                    al_cdr(Exps),
                                                    Mod,
                                                    Isa,
                                                    SymPfx,
                                                    Funs,
                                                    Ftypes,
                                                    Stypes,
                                                    Utbl,
                                                    PalImports,
                                                    xa_sb_put(Nsym, ['export-c', Ps, Rty, Afn], Tbl)
                                                )
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Reject any function whose declared capabilities intersect deny-mask (the target's denied set, plus ffi on builds
%% that are not --out-obj); sound because functions are pure by default (declared caps cover every inferred use).
xa_ffi_check_denied_caps_loop(Names, Fncaps, DenyMask) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false ->
            Fn = al_car(Names),
            Cs = xa_sb_get_val(Fn, Fncaps),
            Caps = case (is_list(Cs) andalso Cs =/= []) of
                true -> al_car(Cs);
                false -> nil
            end,
            Cmask = xa_caps_to_mask(Caps),
            Bad = (Cmask band DenyMask),
            case (not (Bad =:= 0)) of
                true -> error(("Target error in " ++ (Fn ++ (": capability not supported on target: " ++ al_car(xa_mask_to_caps(Bad))))));
                false -> xa_ffi_check_denied_caps_loop(al_cdr(Names), Fncaps, DenyMask)
            end
    end.

%% Run full §2.1 and §3.3 static validation for FFI declarations, `--lib-prefix`, target-denied caps, and `--out-elf` gates.
xa_ffi_validate_mod(Mod) ->
    Td = xa_cmod_target_desc(Mod),
    Isa = xa_tgt_isa(Td),
    SymPfx = xa_tgt_sym_pfx(Td),
    OutObjP = xa_cmod_out_obj_p(Mod),
    LibP = xa_cmod_lib_mode_p(Mod),
    LibPfx = xa_cmod_lib_prefix(Mod),
    Ffi = xa_cmod_ffi(Mod),
    Exts = case (is_list(Ffi) andalso Ffi =/= []) of
        true -> al_car(Ffi);
        false -> nil
    end,
    Exps = case (is_list(Ffi) andalso Ffi =/= []) of
        true -> al_cdr(Ffi);
        false -> nil
    end,
    case al_null(xa_ffi_lib_prefix_valid_p(LibPfx)) of
        true -> error(("FFI error: invalid --lib-prefix identifier: " ++ al_str(LibPfx)));
        false -> case (al_truthy(LibP) andalso (not al_null(xa_ffi_lib_prefix_reserved_why(LibPfx)))) of
            true -> error(("FFI error: --lib-prefix " ++ (LibPfx ++ (" is reserved: " ++ xa_ffi_lib_prefix_reserved_why(LibPfx)))));
            false -> case (al_truthy(LibP) andalso (not al_truthy(OutObjP))) of
                true -> error("Target error: --lib requires --out-obj <path.o>");
                false -> case (al_truthy(LibP) andalso (not al_null(xa_cmod_xcmglobord(Mod)))) of
                    true -> error("FFI error: --lib mode forbids mutable defvar globals");
                    false -> case ((not al_truthy(OutObjP)) andalso (not (Exts =:= nil orelse Exts =:= []))) of
                        true -> error("FFI error: extern-c requires --out-obj <path.o> (not supported in static --out-elf mode)");
                        false -> case ((not al_truthy(LibP)) andalso (not (Exps =:= nil orelse Exps =:= []))) of
                            true -> error("FFI error: export-c requires --lib (C-callable exports run on the library lifecycle; use --out-obj <path.o> --lib)");
                            false -> EffDeny = xa_caps_eff_deny_mask(Mod),
                            _Dok = case (EffDeny =:= 0) of
                                true -> true;
                                false -> xa_ffi_check_denied_caps_loop(xa_cmod_xcmfunord(Mod), xa_cmod_fncaps(Mod), EffDeny)
                            end,
                            HasFfi = case (not (Exts =:= nil orelse Exts =:= [])) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case (not (Exps =:= nil orelse Exps =:= [])) of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            LibP
                                    end
                            end,
                            case (HasFfi =:= nil orelse HasFfi =:= []) of
                                true -> Mod;
                                false ->
                                    T0 = xa_ffi_seed_sym_map(["main", "_start"], SymPfx, reserved, #{}),
                                    T1 = xa_ffi_seed_sym_map(xa_ffi_lifecycle_names(LibPfx), SymPfx, lifecycle, T0),
                                    T2 = xa_ffi_validate_externs_loop(Exts, Isa, SymPfx, xa_cmod_xcmfuns(Mod), T1),
                                    Tt = xa_cmod_typtbl(Mod),
                                    Ftypes = case (Tt =:= nil orelse Tt =:= []) of
                                        true -> nil;
                                        false -> al_car(Tt)
                                    end,
                                    Stypes = case (Tt =:= nil orelse Tt =:= []) of
                                        true -> nil;
                                        false -> al_car(al_cdr(Tt))
                                    end,
                                    PalImports = case (Exps =:= nil orelse Exps =:= []) of
                                        true -> nil;
                                        false -> xa_air_rt_pal_import_names()
                                    end,
                                    _T3 = xa_ffi_validate_exports_loop(
                                        Exps,
                                        Mod,
                                        Isa,
                                        SymPfx,
                                        xa_cmod_xcmfuns(Mod),
                                        Ftypes,
                                        Stypes,
                                        xa_cmod_utbl(Mod),
                                        PalImports,
                                        T2
                                    ),
                                    Mod
                            end
                        end
                    end
                end
            end
        end
    end.

%% Tail-recursively collect and parse `(extern-c ...)` and `(export-c ...)` forms from a top-level form list.
xa_ffi_collect_decls_loop(Forms, Exts, Exps) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(lists:reverse(Exts), lists:reverse(Exps));
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (Hn =:= "extern-c") of
                        true -> xa_ffi_collect_decls_loop(Rem, al_cons(xa_ffi_parse_extern(F), Exts), Exps);
                        false -> case (Hn =:= "export-c") of
                            true -> xa_ffi_collect_decls_loop(Rem, Exts, al_cons(xa_ffi_parse_export(F), Exps));
                            false -> xa_ffi_collect_decls_loop(Rem, Exts, Exps)
                        end
                    end;
                false -> xa_ffi_collect_decls_loop(Rem, Exts, Exps)
            end
    end.

%% Collect and parse all `(extern-c ...)` and `(export-c ...)` declarations from `forms`, returning `(externs . exports)`.
xa_ffi_collect_decls(Forms) ->
    xa_ffi_collect_decls_loop(Forms, nil, nil).

%% Convert an ASCII string to uppercase for deterministic C header include guards.
xa_ffi_upper_ascii_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            Ch = case ((C >= 97) andalso (C =< 122)) of
                true -> al_sub("ABCDEFGHIJKLMNOPQRSTUVWXYZ", al_wrap((C - 97)), al_wrap((C - 96)));
                false -> al_sub(S, I, al_wrap((I + 1)))
            end,
            xa_ffi_upper_ascii_loop(S, al_wrap((I + 1)), N, (Acc ++ Ch))
    end.

%% Return the uppercase ASCII version of string `s`.
xa_ffi_upper_ascii(S) ->
    xa_ffi_upper_ascii_loop(S, 0, al_len(S), "").

%% Map an FFI boundary type string to its C99 type spelling for `--emit-header`.
xa_ffi_type_to_c99(Ty) ->
    case (Ty =:= "i64") of
        true -> "int64_t";
        false -> case (Ty =:= "u64") of
            true -> "uint64_t";
            false -> case (Ty =:= "i32") of
                true -> "int32_t";
                false -> case (Ty =:= "u32") of
                    true -> "uint32_t";
                    false -> case (Ty =:= "f64") of
                        true -> "double";
                        false -> case (Ty =:= "f32") of
                            true -> "float";
                            false -> case (Ty =:= "bool") of
                                true -> "bool";
                                false -> case (Ty =:= "c-ptr") of
                                    true -> "void *";
                                    false -> case (Ty =:= "c-str") of
                                        true -> "const char *";
                                        false -> case (Ty =:= "void") of
                                            true -> "void";
                                            false -> error(("FFI error: unknown FFI type for C99 header: " ++ al_str(Ty)))
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Test whether `s` is a C99 or C++ keyword that cannot be used bare as a parameter name in a header.
xa_ffi_c_keyword_p(S) ->
    xa_ffi_str_in_p(
        S,
        [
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
        ]
    ).

%% Replace non-C-identifier characters in parameter name `s` with `_` for clean C99/C++ prototypes.
xa_ffi_sanitize_param_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            Ch = case al_truthy(xa_ffi_c_ident_cont_p(C)) of
                true -> al_sub(S, I, al_wrap((I + 1)));
                false -> "_"
            end,
            xa_ffi_sanitize_param_loop(S, al_wrap((I + 1)), N, (Acc ++ Ch))
    end.

%% Produce a valid, non-keyword C99/C++ parameter identifier from an Alien parameter name and index.
xa_ffi_c_param_name(Raw, Idx) ->
    S0 = case (is_list(Raw) andalso (al_len(Raw) > 0)) of
        true -> xa_ffi_sanitize_param_loop(Raw, 0, al_len(Raw), "");
        false -> ("arg" ++ al_str(Idx))
    end,
    S1 = case al_truthy(xa_ffi_c_ident_start_p(al_at(S0, 0))) of
        true -> S0;
        false -> ("p_" ++ S0)
    end,
    case al_truthy(xa_ffi_c_keyword_p(S1)) of
        true -> ("p_" ++ S1);
        false -> S1
    end.

%% Format a C99 declaration pair (`type` + `name`) without a redundant space after `*`.
xa_ffi_c99_decl(Cty, Name) ->
    N = al_len(Cty),
    case ((N > 0) andalso (al_at(Cty, al_wrap((N - 1))) =:= 42)) of
        true -> (Cty ++ Name);
        false -> (Cty ++ (" " ++ Name))
    end.

%% Suffix a colliding C99 parameter candidate with _<k> until unique in seen.
xa_ffi_c99_dedup_param_k(Cand, K, Seen) ->
    Nm = (Cand ++ ("_" ++ al_str(K))),
    case (not maps:is_key(Nm, Seen)) of
        true -> Nm;
        false -> xa_ffi_c99_dedup_param_k(Cand, al_wrap((K + 1)), Seen)
    end.

%% Resolve a sanitized C99 parameter name against seen names, appending _<idx> on collision.
xa_ffi_c99_dedup_param(Base, Idx, Seen) ->
    case (not maps:is_key(Base, Seen)) of
        true -> Base;
        false ->
            Cand = (Base ++ ("_" ++ al_str(Idx))),
            case (not maps:is_key(Cand, Seen)) of
                true -> Cand;
                false -> xa_ffi_c99_dedup_param_k(Cand, 1, Seen)
            end
    end.

%% Format a typed FFI parameter list into a C99 parameter list string (emitting `"void"` when empty).
xa_ffi_c99_params_loop(Ps, Idx, Seen, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true ->
            case (Idx =:= 0) of
                true -> "void";
                false -> Acc
            end;
        false ->
            P = al_car(Ps),
            Pnm0 = xa_ffi_c_param_name(al_car(P), Idx),
            Pnm = xa_ffi_c99_dedup_param(Pnm0, Idx, Seen),
            Nseen = al_put(Seen, Pnm, true),
            Cty = xa_ffi_type_to_c99(al_cdr(P)),
            Decl = xa_ffi_c99_decl(Cty, Pnm),
            Nacc = case (Idx =:= 0) of
                true -> Decl;
                false -> (Acc ++ (", " ++ Decl))
            end,
            xa_ffi_c99_params_loop(al_cdr(Ps), al_wrap((Idx + 1)), Nseen, Nacc)
    end.

%% Format all `(export-c ...)` entries into C99 function prototype lines.
xa_ffi_emit_exports_loop(Exps, Acc) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> Acc;
        false ->
            D = al_car(Exps),
            Csym = xa_ffi_exp_c_sym(D),
            Ps = xa_ffi_exp_params(D),
            Rty = xa_ffi_exp_ret(D),
            RetC = xa_ffi_type_to_c99(Rty),
            PsC = xa_ffi_c99_params_loop(Ps, 0, #{}, ""),
            Line = (xa_ffi_c99_decl(RetC, Csym) ++ ("(" ++ (PsC ++ ");\n"))),
            xa_ffi_emit_exports_loop(al_cdr(Exps), (Acc ++ Line))
    end.

%% Concatenate a list of strings in order into a single string.
xa_ffi_join_strs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_ffi_join_strs(al_cdr(Xs), (Acc ++ al_car(Xs)))
    end.

%% Emit a deterministic, C99/C++-compatible header declaring the 5 lifecycle exports and every `(export-c ...)` entry.
xa_ffi_emit_header(Exports, LibPfx) ->
    Pfx = case (LibPfx =:= nil orelse LibPfx =:= []) of
        true -> "";
        false -> LibPfx
    end,
    case al_null(xa_ffi_lib_prefix_valid_p(Pfx)) of
        true -> error(("FFI error: invalid --lib-prefix identifier: " ++ al_str(Pfx)));
        false ->
            Guard = case (al_len(Pfx) > 0) of
                true -> ("ALIEN_FFI_" ++ (xa_ffi_upper_ascii(Pfx) ++ "_EXPORTS_H"));
                false -> "ALIEN_FFI_EXPORTS_H"
            end,
            Hdr = xa_ffi_join_strs(
                [
                    "/* Auto-generated by Alien (--emit-header). Do not edit by hand.\n",
                    " *\n",
                    " * Safety and ABI Contract (v1):\n",
                    " * - c-str is param-only in v1 (disallowed as return values).\n",
                    " * - ",
                    Pfx,
                    "alien_last_error() returns a thread-local NUL-terminated UTF-8\n",
                    " *   error string (or NULL) valid until the next Alien call or thread\n",
                    " *   detach on the same thread.\n",
                    " * - Throwing C++ exceptions, calling longjmp(), or POSIX thread\n",
                    " *   cancellation across active Alien frames is Undefined Behavior.\n",
                    " * - The host must quiesce all concurrent calls into this library and\n",
                    " *   detach or join all worker threads before calling\n",
                    " *   ",
                    Pfx,
                    "alien_lib_shutdown() or dlclose().\n",
                    " */\n#ifndef ",
                    Guard,
                    "\n#define ",
                    Guard,
                    "\n\n"
                ],
                ""
            ),
            Incs = ("#include <stdint.h>\n#include <stddef.h>\n#include <stdbool.h>\n\n" ++ "#ifdef __cplusplus\nextern \"C\" {\n#endif\n\n"),
            Life = xa_ffi_join_strs(
                [
                    "/* Alien library lifecycle and error-reporting exports */\n",
                    "uint32_t ",
                    Pfx,
                    "alien_abi_version(void);\n",
                    "int32_t ",
                    Pfx,
                    "alien_lib_init(void);\n",
                    "int32_t ",
                    Pfx,
                    "alien_lib_thread_detach(void);\n",
                    "int32_t ",
                    Pfx,
                    "alien_lib_shutdown(void);\n",
                    "const char *",
                    Pfx,
                    "alien_last_error(void);\n\n"
                ],
                ""
            ),
            Body = case (Exports =:= nil orelse Exports =:= []) of
                true -> "";
                false -> ("/* User-exported Alien functions (export-c) */\n" ++ (xa_ffi_emit_exports_loop(Exports, "") ++ "\n"))
            end,
            Ftr = ("#ifdef __cplusplus\n}\n#endif\n\n#endif /* " ++ (Guard ++ " */\n")),
            xa_ffi_join_strs([Hdr, Incs, Life, Body, Ftr], "")
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

