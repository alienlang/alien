% [Alien pure view (erlang) | 69 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xal_t12_symlit_name/1, xal_t12_max_union_arms/0, xal_t12_max_preds/0, xal_t12_symset_kind/1, xal_t12_symset_kind_p/1, xal_t12_symset_members/1, xal_t12_member_p/2, xal_t12_symset_subset_p/2, xal_t12_symset_flow_ok_p/2, xal_t12_symset_join/2, xal_t12_symtype_error/1, xal_t12_nested_symlit_p/2, xal_t12_nested_symlit_top_list/1, xal_t12_nested_symlit_list/1, xal_t12_binder_hygiene_error/3, xal_t12_pred_cap_error/1, xal_t12_builtin_base_p/1, xal_t12_refine_form_p/2, xal_t12_all_pairs_p/1, xal_t12_refine_zero_pred_p/2, xal_t12_syms_loop/2, xal_t12_pred_closed_p/2, xal_t12_pred_closed_list/2, xal_t12_refine_open_error/1, xal_t12_subst/3, xal_t12_subst_list/4, xal_t12_conj/1, xal_t12_vec_family/1, xal_t12_family_lenop/1, xal_t12_vec_type_parts/1, xal_t12_vec_elem_type/1, xal_t12_type_lenvar/2, xal_t12_free_lenvar/2, xal_t12_ty_nonlen_mentions_p/2, xal_t12_ty_nonlen_list/2, xal_t12_len_slot_of/1, xal_t12_len_term/2, xal_t12_len_sym_p/1, xal_t12_vlen_slot_ok_p/2, xal_t12_symish_p/1, xal_t12_sym_cmp_ok_p/2, xal_t12_drop_member/3, xal_t12_vt_narrow_sym_eq/4, xal_t12_case_exhaustive_else/2]).

%% Byte-wise `<` on two strings, used to canonicalize symbol-union member lists so
%% two spellings of one closed union produce the identical internal kind.
% local
% -spec xal_t12_str_lt_loop(string(), string(), integer(), integer(), integer()) -> boolean().
xal_t12_str_lt_loop(A, B, I, Na, Nb) ->
    case (I >= Na) of
        true -> (Nb > Na);
        false -> case (I >= Nb) of
            true -> nil;
            false -> Ca = al_at(A, I),
            Cb = al_at(B, I),
            case (Ca < Cb) of
                true -> true;
                false -> case (Ca > Cb) of
                    true -> nil;
                    false -> xal_t12_str_lt_loop(A, B, al_wrap((I + 1)), Na, Nb)
                end
            end
        end
    end.

%% Total order on member names; `xal-t12-sort-strs` relies on it for a canonical kind.
% local
% -spec xal_t12_str_lt_p(string(), string()) -> boolean().
xal_t12_str_lt_p(A, B) ->
    xal_t12_str_lt_loop(A, B, 0, al_len(A), al_len(B)).

%% Inserts one name into an already sorted list, keeping the ascending order.
% local
% -spec xal_t12_insert_str(string(), list(string()), list(string())) -> list(string()).
xal_t12_insert_str(X, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xal_rev_append(Acc, [X]);
        false -> case al_truthy(xal_t12_str_lt_p(X, al_car(Xs))) of
            true -> xal_rev_append(Acc, al_cons(X, Xs));
            false -> xal_t12_insert_str(X, al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Insertion-sorts member names; unions are tiny, so the quadratic cost is irrelevant.
% local
% -spec xal_t12_sort_strs(list(string()), list(string())) -> list(string()).
xal_t12_sort_strs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xal_t12_sort_strs(al_cdr(Xs), xal_t12_insert_str(al_car(Xs), Acc, nil))
    end.

%% Reports the first name repeated in a sorted list, so a duplicate union arm is rejected
%% instead of being silently de-duplicated.
% local
% -spec xal_t12_sorted_dup(list(string())) -> string() | nil.
xal_t12_sorted_dup(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Xs)) of
            true -> nil;
            false -> case (al_car(Xs) =:= al_car(al_cdr(Xs))) of
                true -> al_car(Xs);
                false -> xal_t12_sorted_dup(al_cdr(Xs))
            end
        end
    end.

%% A singleton symbol literal names a REAL symbol: `'nil`, `'t` and an empty name are not types.
% local
% -spec xal_t12_sym_ok_p(any()) -> boolean().
xal_t12_sym_ok_p(S) ->
    (is_atom(S) andalso
        (not (S =:= nil orelse S =:= [])) andalso
        (not (S =:= true)) andalso
        (al_len(al_str(S)) > 0)).

%% Recognizes the reader form of `'x`, whatever the quoted datum turns out to be.
% local
% -spec xal_t12_quote_form_p(any()) -> boolean().
xal_t12_quote_form_p(Ty) ->
    case (is_list(Ty) andalso Ty =/= []) of
        true ->
            case al_truthy(xal_proper_list_p(Ty)) of
                true ->
                    ((xal_proper_list_len(Ty) =:= 2) andalso (al_car(Ty) =:= quote));
                false -> nil
            end;
        false -> nil
    end.

%% Interned name of a valid singleton symbol literal type, or nil when the quoted datum is
%% not a real symbol (`'nil`, `'t`, `'(a b)`, `'"s"`, `'3` all yield nil).
% -spec xal_t12_symlit_name(any()) -> string() | nil.
xal_t12_symlit_name(Ty) ->
    case (al_truthy(xal_t12_quote_form_p(Ty)) andalso al_truthy(xal_t12_sym_ok_p(al_car(al_cdr(Ty))))) of
        true -> al_str(al_car(al_cdr(Ty)));
        false -> nil
    end.

%% Collects member names of a union whose arms are ALL singleton symbol literals;
%% nil as soon as one arm is an ordinary type, which marks the union as mixed, not closed.
% local
% -spec xal_t12_union_names(any(), list(string())) -> list(string()) | nil.
xal_t12_union_names(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> Nm = xal_t12_symlit_name(al_car(Xs)),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> nil;
                false -> xal_t12_union_names(al_cdr(Xs), al_cons(Nm, Acc))
            end
        end
    end.

%% Is this type expression an `(or ...)` head, under any accepted spelling?
% local
% -spec xal_t12_or_head_p(any()) -> boolean().
xal_t12_or_head_p(Ty) ->
    case (is_list(Ty) andalso Ty =/= []) of
        true ->
            case al_truthy(xal_proper_list_p(Ty)) of
                true ->
                    (is_atom(al_car(Ty)) andalso
                        (not al_null(al_car(Ty))) andalso
                        (not (al_car(Ty) =:= true)) andalso
                        (string:lowercase(al_str(al_car(Ty))) =:= "or"));
                false -> nil
            end;
        false -> nil
    end.

%% Raw (unsorted, possibly duplicated) member names of a closed singleton symbol union,
%% covering both the one-member spelling `'ok` and `(or 'get 'post)`.
% local
% -spec xal_t12_raw_symset(any()) -> list(string()) | nil.
xal_t12_raw_symset(Ty) ->
    One = xal_t12_symlit_name(Ty),
    case (not (One =:= nil orelse One =:= [])) of
        true -> [One];
        false -> case al_truthy(xal_t12_or_head_p(Ty)) of
            true -> xal_t12_union_names(al_cdr(Ty), nil);
            false -> nil
        end
    end.

%% Drops repeated names from an already sorted list, so the canonical kind really is duplicate
%% free (the duplicate-preserving sort is what `xal-t12-symtype-error` needs to REPORT them).
% local
% -spec xal_t12_dedup_sorted(list(string()), list(string())) -> list(string()).
xal_t12_dedup_sorted(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((is_list(Acc) andalso Acc =/= []) andalso (al_car(Xs) =:= al_car(Acc))) of
            true -> xal_t12_dedup_sorted(al_cdr(Xs), Acc);
            false -> xal_t12_dedup_sorted(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Cross-tool parity caps from the shared SPEC: at most 512 arms in a closed symbol union and at
%% most 64 predicates in a refinement, so no tool can be driven past another's limit.
% -spec xal_t12_max_union_arms() -> integer().
xal_t12_max_union_arms() ->
    512.

%% Predicate-count cap of one refinement, shared with `alien-verify` and `alien-opt`.
% -spec xal_t12_max_preds() -> integer().
xal_t12_max_preds() ->
    64.

%% Canonical internal kind `(symset "a" "b" ...)` of a closed singleton symbol union, with
%% members sorted and de-duplicated; nil for every other type expression (a mixed union
%% included, since only a closed union drives `case` exhaustiveness).
% -spec xal_t12_symset_kind(any()) -> any().
xal_t12_symset_kind(Ty) ->
    Raw = xal_t12_raw_symset(Ty),
    case (Raw =:= nil orelse Raw =:= []) of
        true -> nil;
        false -> al_cons(symset, xal_t12_dedup_sorted(xal_t12_sort_strs(Raw, nil), nil))
    end.

%% Does this internal kind descriptor carry a closed singleton symbol union?
% -spec xal_t12_symset_kind_p(any()) -> boolean().
xal_t12_symset_kind_p(K) ->
    case (is_list(K) andalso K =/= []) of
        true ->
            case al_truthy(xal_proper_list_p(K)) of
                true ->
                    ((al_car(K) =:= symset) andalso al_pairp(al_cdr(K)));
                false -> nil
            end;
        false -> nil
    end.

%% Member name list of a `(symset ...)` kind.
% -spec xal_t12_symset_members(any()) -> list(string()).
xal_t12_symset_members(K) ->
    case al_truthy(xal_t12_symset_kind_p(K)) of
        true -> al_cdr(K);
        false -> nil
    end.

%% Is `x` one of the member names? Membership drives both `case` reachability and subkinding.
% -spec xal_t12_member_p(string(), list(string())) -> boolean().
xal_t12_member_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xal_t12_member_p(X, al_cdr(Xs))
        end
    end.

%% `(symset A)` flows into `(symset B)` exactly when A is a subset of B; plain `sym` never does.
% -spec xal_t12_symset_subset_p(list(string()), list(string())) -> boolean().
xal_t12_symset_subset_p(A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> true;
        false -> case al_truthy(xal_t12_member_p(al_car(A), B)) of
            true -> xal_t12_symset_subset_p(al_cdr(A), B);
            false -> nil
        end
    end.

%% Keeps a typed call site that passes a symbol literal (or a branch over several) to a
%% closed-symbol-union position on the typed lane instead of dropping the caller to the AVal
%% model. Every receiving position of a closed union carries its membership as a kernel-checked
%% obligation (a parameter as `_h_reqN`, a return or a constructor field as a `_spec` conjunct),
%% so a member argument is discharged and a non-member such as `'delete` is REFUTED by the Lean
%% kernel rather than silently skipped. Membership is deliberately not pre-filtered here: the
%% kernel, not this classifier, is what decides it.
% -spec xal_t12_symset_flow_ok_p(any(), any()) -> boolean().
xal_t12_symset_flow_ok_p(Actual, Expected) ->
    case al_truthy(xal_t12_symset_kind_p(Actual)) of
        true ->
            xal_t12_symset_kind_p(Expected);
        false -> nil
    end.

%% Least upper bound of two closed-symbol-union kinds at a control-flow merge, so
%% `(if c 'get 'post)` is kinded `(symset "get" "post")` rather than failing to join two
%% one-member kinds; members stay sorted and de-duplicated to keep kinds comparable with `equal`.
% -spec xal_t12_symset_join(any(), any()) -> any().
xal_t12_symset_join(A, B) ->
    case (not (al_truthy(xal_t12_symset_kind_p(A)) andalso al_truthy(xal_t12_symset_kind_p(B)))) of
        true -> nil;
        false ->
            al_cons(symset, xal_t12_dedup_sorted(
    xal_t12_sort_strs(xal_append_fast(xal_t12_symset_members(A), xal_t12_symset_members(B)), nil),
    nil
))
    end.

%% Rejects the malformed singleton-symbol spellings with a precise message; nil when the type
%% expression is either a well-formed closed union or simply not a symbol-literal type at all.
% -spec xal_t12_symtype_error(any()) -> string() | nil.
xal_t12_symtype_error(Ty) ->
    case (al_truthy(xal_t12_quote_form_p(Ty)) andalso al_null(xal_t12_symlit_name(Ty))) of
        true -> ("Type error: singleton symbol literal type must quote a real symbol, not " ++ format_sexp(al_car(al_cdr(Ty))));
        false -> case (al_truthy(xal_t12_or_head_p(Ty)) andalso
            (xal_proper_list_len(al_cdr(Ty)) > xal_t12_max_union_arms())) of
            true -> ("Type error: singleton symbol union exceeds the " ++ al_str(xal_t12_max_union_arms()) ++ " arm cap");
            false -> case (not al_truthy(xal_t12_or_head_p(Ty))) of
                true -> nil;
                false -> case (al_truthy(xal_t12_union_has_nested_or_p(al_cdr(Ty))) andalso
                    al_truthy(xal_t12_mentions_symlit_p(Ty))) of
                    true -> ("Type error: nested union " ++ format_sexp(Ty) ++ " may not carry singleton symbol literals; write one flat (or ...)");
                    false -> case (not al_null(xal_t12_union_dup_error(Ty))) of
                        true -> xal_t12_union_dup_error(Ty);
                        false -> Raw = xal_t12_raw_symset(Ty),
                        case (Raw =:= nil orelse Raw =:= []) of
                            true -> nil;
                            false -> case (xal_proper_list_len(Raw) =:= 1) of
                                true -> ("Type error: one-arm singleton symbol union " ++ format_sexp(Ty) ++ " is not a union; write " ++ format_sexp(al_car(al_cdr(Ty))));
                                false -> Dup = xal_t12_sorted_dup(xal_t12_sort_strs(Raw, nil)),
                                case (Dup =:= nil orelse Dup =:= []) of
                                    true -> nil;
                                    false -> ("Type error: duplicate member '" ++ Dup ++ " in singleton symbol union " ++ format_sexp(Ty))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Message naming a symbol-literal arm repeated in a union, whether or not the union is closed.
% local
% -spec xal_t12_union_dup_error(any()) -> string() | nil.
xal_t12_union_dup_error(Ty) ->
    Dup = xal_t12_sorted_dup(xal_t12_sort_strs(xal_t12_union_symlits(al_cdr(Ty), nil), nil)),
    case (Dup =:= nil orelse Dup =:= []) of
        true -> nil;
        false -> ("Type error: duplicate member '" ++ Dup ++ " in singleton symbol union " ++ format_sexp(Ty))
    end.

%% Member names of the singleton symbol arms of a union, ordinary type arms skipped.  A duplicate
%% among them is rejected whether or not the union is closed.
% local
% -spec xal_t12_union_symlits(any(), list(string())) -> list(string()).
xal_t12_union_symlits(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            Nm = xal_t12_symlit_name(al_car(Xs)),
            xal_t12_union_symlits(
                al_cdr(Xs),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Acc;
                    false -> al_cons(Nm, Acc)
                end
            )
    end.

%% Is one of this union's arms itself an `(or ...)`?  A nested union carrying symbol literals is
%% rejected rather than flattened, so both tools read one flat member list.
% local
% -spec xal_t12_union_has_nested_or_p(any()) -> boolean().
xal_t12_union_has_nested_or_p(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_truthy(xal_t12_or_head_p(al_car(Xs))) of
            true -> true;
            false -> xal_t12_union_has_nested_or_p(al_cdr(Xs))
        end
    end.

%% Does a type expression mention a singleton symbol literal anywhere?
% local
% -spec xal_t12_mentions_symlit_p(any()) -> boolean().
xal_t12_mentions_symlit_p(Ty) ->
    case (not al_null(xal_t12_symlit_name(Ty))) of
        true -> true;
        false -> case (not (is_list(Ty) andalso Ty =/= [])) of
            true -> nil;
            false -> case (not al_truthy(xal_proper_list_p(Ty))) of
                true -> nil;
                false -> xal_t12_mentions_symlit_list(al_cdr(Ty))
            end
        end
    end.

%% Scans a type-argument list for a singleton symbol literal.
% local
% -spec xal_t12_mentions_symlit_list(any()) -> boolean().
xal_t12_mentions_symlit_list(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_truthy(xal_t12_mentions_symlit_p(al_car(Xs))) of
            true -> true;
            false -> xal_t12_mentions_symlit_list(al_cdr(Xs))
        end
    end.

%% Does any nested position of a type expression hold a quoted symbol? A singleton symbol type
%% is only valid in parameter, return, field and alias-target position, so a nested one is rejected.
% -spec xal_t12_nested_symlit_p(any(), boolean()) -> boolean().
xal_t12_nested_symlit_p(Ty, TopP) ->
    case al_truthy(xal_t12_quote_form_p(Ty)) of
        true -> (not al_truthy(TopP));
        false -> case (not (is_list(Ty) andalso Ty =/= [])) of
            true -> nil;
            false -> case (not al_truthy(xal_proper_list_p(Ty))) of
                true -> nil;
                false -> case (al_truthy(TopP) andalso al_truthy(xal_t12_or_head_p(Ty))) of
                    true -> xal_t12_nested_symlit_top_list(al_cdr(Ty));
                    false -> xal_t12_nested_symlit_list(al_cdr(Ty))
                end
            end
        end
    end.

%% Applies the nested-position test to union arms, which inherit the union's own position.
% -spec xal_t12_nested_symlit_top_list(any()) -> boolean().
xal_t12_nested_symlit_top_list(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_truthy(xal_t12_nested_symlit_p(al_car(Xs), true)) of
            true -> true;
            false -> xal_t12_nested_symlit_top_list(al_cdr(Xs))
        end
    end.

%% Scans a type-argument list for a quoted symbol in a position nothing can discharge.
% -spec xal_t12_nested_symlit_list(any()) -> boolean().
xal_t12_nested_symlit_list(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_truthy(xal_t12_nested_symlit_p(al_car(Xs), nil)) of
            true -> true;
            false -> xal_t12_nested_symlit_list(al_cdr(Xs))
        end
    end.

%% A binder must be a real symbol that is not a builtin type name.  It deliberately does NOT have
%% to differ from a declared type name: Alien folds symbol case, so `(type P (i64 p ...))` reads as
%% `(type p (i64 p ...))`, and there the binder SHADOWS the alias inside the predicate.  The base is
%% constrained separately by `xal-t12-atomic-base-p`, so nothing is confused by allowing this.
% local
% -spec xal_t12_binder_ok_p(any(), any()) -> boolean().
xal_t12_binder_ok_p(B, Tmap) ->
    (is_atom(B) andalso
        (not (B =:= nil orelse B =:= [])) andalso
        (not (B =:= true)) andalso
        (not (B =:= '_')) andalso
        (al_len(al_str(B)) > 0) andalso
        (not al_truthy(xal_known_type_sym_p(B))) andalso
        (true orelse (Tmap =:= nil orelse Tmap =:= []))).

%% Binder hygiene: a refinement binder may not shadow a declared type, struct, ADT or variant name,
%% nor a builtin operation.  The alias's OWN name is the one exemption, because Alien folds symbol
%% case and module flattening qualifies a binder and its alias to the same symbol, so
%% `(type P (i64 p (>= p 1)))` is a legitimate shadow of the alias inside its own predicate.
% -spec xal_t12_binder_hygiene_error(any(), #{any() => boolean()}, any()) -> string() | nil.
xal_t12_binder_hygiene_error(B, Blocked, Self) ->
    case ((not (Self =:= nil orelse Self =:= [])) andalso (B =:= Self)) of
        true -> nil;
        false -> case maps:is_key(B, Blocked) of
            true -> ("Type error: refinement binder " ++ al_str(B) ++ " shadows a declared type, struct, ADT or variant name");
            false -> case (al_truthy(xal_pure_builtin_p(B)) orelse al_truthy(xal_impure_op_p(B))) of
                true -> ("Type error: refinement binder " ++ al_str(B) ++ " shadows the builtin operation " ++ al_str(B));
                false -> nil
            end
        end
    end.

%% Reports a refinement that declares more predicates than the shared cross-tool cap allows.
% -spec xal_t12_pred_cap_error(any()) -> string() | nil.
xal_t12_pred_cap_error(Ty) ->
    case (xal_proper_list_len(al_cdr(al_cdr(Ty))) =< xal_t12_max_preds()) of
        true -> nil;
        false -> ("Type error: refinement " ++ format_sexp(al_car(Ty)) ++ " exceeds the " ++ al_str(xal_t12_max_preds()) ++ " predicate cap")
    end.

%% The builtin scalar bases an INLINE refinement may refine.  An inline refinement may not chain on
%% another refinement alias: `alien-verify` does not model that shape, so both tools require a named
%% `(type ...)` chain instead and reject the inline spelling fail closed.
% -spec xal_t12_builtin_base_p(any()) -> boolean().
xal_t12_builtin_base_p(B) ->
    case (not (is_atom(B) andalso (not (B =:= nil orelse B =:= [])) andalso (not (B =:= true)))) of
        true -> nil;
        false ->
            S = string:lowercase(al_str(B)),
            ((S =:= "i64") orelse
                (S =:= "int") orelse
                (S =:= "integer") orelse
                (S =:= "fixnum") orelse
                (S =:= "f64") orelse
                (S =:= "float") orelse
                (S =:= "bool") orelse
                (S =:= "boolean") orelse
                (S =:= "str") orelse
                (S =:= "string") orelse
                (S =:= "sym") orelse
                (S =:= "symbol") orelse
                (S =:= "num") orelse
                (S =:= "number"))
    end.

%% A refinement base must name an ATOMIC type: a builtin scalar, or a declared 0-arity user type or
%% refinement alias.  Container and length-indexed heads are excluded, so `(i64-vec N)` and
%% `(map a (> a 1))` keep their ordinary readings instead of being parsed as refinements.
% local
% -spec xal_t12_atomic_base_p(any(), any()) -> boolean().
xal_t12_atomic_base_p(B, Tmap) ->
    case (not (is_atom(B) andalso (not (B =:= nil orelse B =:= [])) andalso (not (B =:= true)))) of
        true -> nil;
        false ->
            S = string:lowercase(al_str(B)),
            case (S =:= "i64") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (S =:= "int") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (S =:= "integer") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (S =:= "fixnum") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case (S =:= "f64") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case (S =:= "float") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case (S =:= "bool") of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    case (S =:= "boolean") of
                                                                        AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                        _ ->
                                                                            case (S =:= "str") of
                                                                                AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                                _ ->
                                                                                    case (S =:= "string") of
                                                                                        AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                        _ ->
                                                                                            case (S =:= "sym") of
                                                                                                AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                                _ ->
                                                                                                    case (S =:= "symbol") of
                                                                                                        AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                        _ ->
                                                                                                            case (S =:= "num") of
                                                                                                                AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                                _ ->
                                                                                                                    case (S =:= "number") of
                                                                                                                        AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                        _ ->
                                                                                                                            case (not al_truthy(xal_known_type_sym_p(B))) of
                                                                                                                                true ->
                                                                                                                                    case (not (Tmap =:= nil orelse Tmap =:= [])) of
                                                                                                                                        true ->
                                                                                                                                            case maps:is_key(B, Tmap) of
                                                                                                                                                true ->
                                                                                                                                                    xal_tmap_entry_is_zero_p(maps:get(B, Tmap, nil));
                                                                                                                                                false -> nil
                                                                                                                                            end;
                                                                                                                                        false -> nil
                                                                                                                                    end;
                                                                                                                                false -> nil
                                                                                                                            end
                                                                                                                    end
                                                                                                            end
                                                                                                    end
                                                                                            end
                                                                                    end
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

%% Recognizes the GRAMMAR-LOCKed refinement shape: a proper list of length >= 3 whose head is a
%% symbol naming a base type, whose second element is a fresh binder and whose remaining
%% elements are all pairs (pure boolean contract expressions over the binder).
% -spec xal_t12_refine_form_p(any(), any()) -> boolean().
xal_t12_refine_form_p(Ty, Tmap) ->
    case (is_list(Ty) andalso Ty =/= []) of
        true ->
            case al_truthy(xal_proper_list_p(Ty)) of
                true ->
                    case (xal_proper_list_len(Ty) >= 3) of
                        true ->
                            case al_truthy(xal_t12_atomic_base_p(al_car(Ty), Tmap)) of
                                true ->
                                    case al_truthy(xal_t12_binder_ok_p(al_car(al_cdr(Ty)), Tmap)) of
                                        true ->
                                            xal_t12_all_pairs_p(al_cdr(al_cdr(Ty)));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Every predicate of a refinement must be a compound form; a bare symbol or literal is not one.
% -spec xal_t12_all_pairs_p(any()) -> boolean().
xal_t12_all_pairs_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case (not al_pairp(al_car(Xs))) of
                true -> nil;
                false -> xal_t12_all_pairs_p(al_cdr(Xs))
            end
        end
    end.

%% Flags the length-2 spelling `(i64 p)`, which carries no predicate and is therefore rejected
%% rather than silently treated as an ordinary alias with a stray binder.
% -spec xal_t12_refine_zero_pred_p(any(), any()) -> boolean().
xal_t12_refine_zero_pred_p(Ty, Tmap) ->
    case (is_list(Ty) andalso Ty =/= []) of
        true ->
            case al_truthy(xal_proper_list_p(Ty)) of
                true ->
                    case (xal_proper_list_len(Ty) =:= 2) of
                        true ->
                            case al_truthy(xal_t12_atomic_base_p(al_car(Ty), Tmap)) of
                                true ->
                                    xal_t12_binder_ok_p(al_car(al_cdr(Ty)), Tmap);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Collects every symbol occurring anywhere in a form, used to build the parameter and
%% lexically-bound name sets the pass compares against.
% -spec xal_t12_syms_loop(list(any()), #{any() => boolean()}) -> #{any() => boolean()}.
xal_t12_syms_loop(Work, Acc) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> Acc;
        false ->
            E = al_car(Work),
            Rem = al_cdr(Work),
            case (is_atom(E) andalso (not (E =:= nil orelse E =:= [])) andalso (not (E =:= true))) of
                true -> xal_t12_syms_loop(Rem, al_put(Acc, E, true));
                false -> case (is_list(E) andalso E =/= []) of
                    true -> xal_t12_syms_loop([al_car(E) | al_cons(al_cdr(E), Rem)], Acc);
                    false -> xal_t12_syms_loop(Rem, Acc)
                end
            end
    end.

%% Is every value position of a refinement predicate either the binder itself or a literal?  A
%% predicate that mentions ANY other name is REJECTED: substituting the subject for the binder
%% would otherwise capture that name at the use site and yield a vacuous hypothesis such as
%% `x < x`, from which the kernel proves anything.  Operator heads are not value positions.
% -spec xal_t12_pred_closed_p(any(), any()) -> boolean().
xal_t12_pred_closed_p(E, Binder) ->
    case al_truthy(xal_t12_quote_form_p(E)) of
        true -> true;
        false -> case (is_atom(E) andalso (not (E =:= nil orelse E =:= [])) andalso (not (E =:= true))) of
            true -> (E =:= Binder);
            false -> case (not (is_list(E) andalso E =/= [])) of
                true -> true;
                false -> case (not al_truthy(xal_proper_list_p(E))) of
                    true -> nil;
                    false -> case (is_atom(al_car(E)) andalso (not al_null(al_car(E))) andalso (not (al_car(E) =:= true))) of
                        true -> xal_t12_pred_closed_list(al_cdr(E), Binder);
                        false -> nil
                    end
                end
            end
        end
    end.

%% Applies the closed-predicate test across an argument or predicate list.
% -spec xal_t12_pred_closed_list(any(), any()) -> boolean().
xal_t12_pred_closed_list(Xs, Binder) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> true;
        false -> case al_truthy(xal_t12_pred_closed_p(al_car(Xs), Binder)) of
            true -> xal_t12_pred_closed_list(al_cdr(Xs), Binder);
            false -> nil
        end
    end.

%% Reports the refinement whose predicates are not closed over their own binder, naming the
%% offending type so the author can see which predicate leaks a free name.
% -spec xal_t12_refine_open_error(any()) -> string() | nil.
xal_t12_refine_open_error(Ty) ->
    case al_truthy(xal_t12_pred_closed_list(al_cdr(al_cdr(Ty)), al_car(al_cdr(Ty)))) of
        true -> nil;
        false -> ("Type error: refinement predicate in " ++ format_sexp(Ty) ++ " mentions a name other than its " ++ "binder " ++ al_str(al_car(al_cdr(Ty))) ++ "; a refinement predicate must be closed over its binder")
    end.

%% Rewrites every occurrence of the refinement binder to the concrete subject expression.
%% Quoted data is rewritten too only when it is not a `quote` form, so `'p` keeps its meaning.
% -spec xal_t12_subst(any(), any(), any()) -> any().
xal_t12_subst(E, From, To) ->
    case (E =:= From) of
        true -> To;
        false -> case al_truthy(xal_t12_quote_form_p(E)) of
            true -> E;
            false -> case (is_list(E) andalso E =/= []) of
                true -> al_cons(xal_t12_subst(al_car(E), From, To), xal_t12_subst(al_cdr(E), From, To));
                false -> E
            end
        end
    end.

%% Substitutes the binder across a whole predicate list.
% -spec xal_t12_subst_list(any(), any(), any(), list(any())) -> list(any()).
xal_t12_subst_list(Xs, From, To, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false -> xal_t12_subst_list(al_cdr(Xs), From, To, al_cons(xal_t12_subst(al_car(Xs), From, To), Acc))
    end.

%% Folds a predicate list into one contract expression: a single predicate stays as written and
%% several become the implicit conjunction the grammar lock prescribes.
% -spec xal_t12_conj(any()) -> any().
xal_t12_conj(Preds) ->
    case (not (is_list(Preds) andalso Preds =/= [])) of
        true -> nil;
        false -> case al_null(al_cdr(Preds)) of
            true -> al_car(Preds);
            false -> al_cons('and', Preds)
        end
    end.

%% The six Wave-T9B length-indexed families and nothing else: `(vec T N)` plus the five packed
%% lanes.  Returns the canonical family name for a type head, or nil.
% -spec xal_t12_vec_family(any()) -> string() | nil.
xal_t12_vec_family(Hd) ->
    case (not is_atom(Hd)) of
        true -> nil;
        false ->
            S = xal_unbang_type_str(Hd),
            case ((S =:= "vec") orelse (S =:= "vector")) of
                true -> "vec";
                false -> case (S =:= "i64-vec") of
                    true -> "i64-vec";
                    false -> case (S =:= "i32-vec") of
                        true -> "i32-vec";
                        false -> case (S =:= "u8-vec") of
                            true -> "u8-vec";
                            false -> case (S =:= "f32-vec") of
                                true -> "f32-vec";
                                false -> case (S =:= "f64-vec") of
                                    true -> "f64-vec";
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Length operator the verifier MODELS for a family; nil for the two float lanes, whose length
%% is unmodelled and therefore contributes neither an assumption nor an obligation.
% -spec xal_t12_family_lenop(string()) -> atom() | nil.
xal_t12_family_lenop(Fam) ->
    case (Fam =:= "vec") of
        true -> 'vec-len';
        false -> case (Fam =:= "i64-vec") of
            true -> 'i64-vec-len';
            false -> case (Fam =:= "i32-vec") of
                true -> 'i32-vec-len';
                false -> case (Fam =:= "u8-vec") of
                    true -> 'u8-vec-len';
                    false -> nil
                end
            end
        end
    end.

%% Index position of the length slot for a family: `(vec T N)` carries it second, the packed
%% lanes first.  Returns -1 when the arity does not match a length-indexed spelling.
% local
% -spec xal_t12_len_slot(string(), integer()) -> integer().
xal_t12_len_slot(Fam, Nargs) ->
    case ((Fam =:= "vec") andalso (Nargs =:= 2)) of
        true -> 1;
        false -> case ((not (Fam =:= "vec")) andalso (Nargs =:= 1)) of
            true -> 0;
            false -> -1
        end
    end.

%% Splits a top-level length-indexed vector type into `(family . length-expression)`, or nil when
%% the type is not one of the six families applied with a length slot.
% -spec xal_t12_vec_type_parts(any()) -> any().
xal_t12_vec_type_parts(Ty) ->
    case (not ((is_list(Ty) andalso Ty =/= []) andalso
        al_truthy(xal_proper_list_p(Ty)) andalso
        is_atom(al_car(Ty)))) of
        true -> nil;
        false ->
            Fam = xal_t12_vec_family(al_car(Ty)),
            Args = al_cdr(Ty),
            N = xal_proper_list_len(Args),
            case (Fam =:= nil orelse Fam =:= []) of
                true -> nil;
                false ->
                    Slot = xal_t12_len_slot(Fam, N),
                    case (Slot < 0) of
                        true -> nil;
                        false -> al_cons(Fam, al_nth(Slot, Args))
                    end
            end
    end.

%% The element type of a `(vec T N)`, needed to reject `N` used as length AND element variable.
% -spec xal_t12_vec_elem_type(any()) -> any().
xal_t12_vec_elem_type(Ty) ->
    case ((is_list(Ty) andalso Ty =/= []) andalso
        al_truthy(xal_proper_list_p(Ty)) andalso
        is_atom(al_car(Ty)) andalso
        (xal_t12_vec_family(al_car(Ty)) =:= "vec") andalso
        (xal_proper_list_len(al_cdr(Ty)) =:= 2)) of
        true -> al_car(al_cdr(Ty));
        false -> nil
    end.

%% Length variable carried at the top level of a type, when that symbol is bound by the enclosing
%% generic header.  A literal length, an unbound symbol and a non-vector type all yield nil.
% -spec xal_t12_type_lenvar(any(), any()) -> atom() | nil.
xal_t12_type_lenvar(Ty, Tparams) ->
    Parts = xal_t12_vec_type_parts(Ty),
    case (Parts =:= nil orelse Parts =:= []) of
        true -> nil;
        false ->
            Lv = al_cdr(Parts),
            case (is_atom(Lv) andalso
                (not (Lv =:= nil orelse Lv =:= [])) andalso
                (not (Lv =:= true)) andalso
                (not al_null(member(Lv, Tparams)))) of
                true -> Lv;
                false -> nil
            end
    end.

%% A length slot holding a symbol the enclosing header does NOT bind is a free length variable and
%% must be rejected fail closed rather than read as an element type or ignored.
% -spec xal_t12_free_lenvar(any(), any()) -> atom() | nil.
xal_t12_free_lenvar(Ty, Tparams) ->
    Parts = xal_t12_vec_type_parts(Ty),
    case (Parts =:= nil orelse Parts =:= []) of
        true -> nil;
        false ->
            Lv = al_cdr(Parts),
            case (is_atom(Lv) andalso
                (not (Lv =:= nil orelse Lv =:= [])) andalso
                (not (Lv =:= true)) andalso
                (not (Lv =:= '_')) andalso
                al_null(member(Lv, Tparams)) andalso
                al_null(xal_vec_len_lit_p(Lv))) of
                true -> Lv;
                false -> nil
            end
    end.

%% Type arguments of a length-indexed type with its LENGTH slot removed, so a length variable can
%% be looked for in every other position of the same type.
% local
% -spec xal_t12_vec_nonlen_args(any(), integer(), integer(), list(any())) -> list(any()).
xal_t12_vec_nonlen_args(Ty, Idx, Slot, Acc) ->
    case (not (is_list(Ty) andalso Ty =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            xal_t12_vec_nonlen_args(
                al_cdr(Ty),
                al_wrap((Idx + 1)),
                Slot,
                case (Idx =:= Slot) of
                    true -> Acc;
                    false -> al_cons(al_car(Ty), Acc)
                end
            )
    end.

%% Does a type mention `lv` anywhere OTHER than in its own top-level length slot?  A header
%% parameter is either a length variable or an element type variable, never both, so any such
%% mention is a clash and is rejected fail closed.
% -spec xal_t12_ty_nonlen_mentions_p(any(), any()) -> boolean().
xal_t12_ty_nonlen_mentions_p(Ty, Lv) ->
    case (Ty =:= Lv) of
        true -> true;
        false -> case (not (is_list(Ty) andalso Ty =/= [])) of
            true -> nil;
            false -> case (not al_truthy(xal_proper_list_p(Ty))) of
                true -> nil;
                false -> Parts = xal_t12_vec_type_parts(Ty),
                case (Parts =:= nil orelse Parts =:= []) of
                    true -> xal_t12_ty_nonlen_list(al_cdr(Ty), Lv);
                    false -> xal_t12_ty_nonlen_list(xal_t12_vec_nonlen_args(al_cdr(Ty), 0, xal_t12_len_slot_of(Ty), nil), Lv)
                end
            end
        end
    end.

%% Scans a type-argument list for a non-length mention of a length variable.
% -spec xal_t12_ty_nonlen_list(any(), any()) -> boolean().
xal_t12_ty_nonlen_list(Xs, Lv) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_truthy(xal_t12_ty_nonlen_mentions_p(al_car(Xs), Lv)) of
            true -> true;
            false -> xal_t12_ty_nonlen_list(al_cdr(Xs), Lv)
        end
    end.

%% Argument index of the length slot of a length-indexed type (`-1` when it has none).
% -spec xal_t12_len_slot_of(any()) -> integer().
xal_t12_len_slot_of(Ty) ->
    case (not ((is_list(Ty) andalso Ty =/= []) andalso
        al_truthy(xal_proper_list_p(Ty)) andalso
        is_atom(al_car(Ty)))) of
        true -> -1;
        false ->
            Fam = xal_t12_vec_family(al_car(Ty)),
            case (Fam =:= nil orelse Fam =:= []) of
                true -> -1;
                false -> xal_t12_len_slot(Fam, xal_proper_list_len(al_cdr(Ty)))
            end
    end.

%% Builds the modelled length term `(<lenop> subject)` for a length-indexed type, or nil on an
%% unmodelled float lane.
% -spec xal_t12_len_term(any(), any()) -> any().
xal_t12_len_term(Ty, Subject) ->
    Parts = xal_t12_vec_type_parts(Ty),
    case (Parts =:= nil orelse Parts =:= []) of
        true -> nil;
        false ->
            Op = xal_t12_family_lenop(al_car(Parts)),
            case (Op =:= nil orelse Op =:= []) of
                true -> nil;
                false -> [Op, Subject]
            end
    end.

%% Could this length slot hold a symbolic length variable? Used where the enclosing header is not
%% available; the signature audit still rejects a symbol the header does not bind.
% -spec xal_t12_len_sym_p(any()) -> boolean().
xal_t12_len_sym_p(N) ->
    (is_atom(N) andalso
        (not (N =:= nil orelse N =:= [])) andalso
        (not (N =:= true)) andalso
        (not (N =:= '_')) andalso
        (not al_truthy(xal_known_type_sym_p(N)))).

%% Accepts a length slot that is either a literal within the existing cap or a symbol the type
%% environment binds as a 0-arity parameter, so a genuinely free symbol stays rejected.
% -spec xal_t12_vlen_slot_ok_p(any(), any()) -> boolean().
xal_t12_vlen_slot_ok_p(N, Tmap) ->
    case (not al_null(xal_vec_len_lit_p(N))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(xal_t12_len_sym_p(N)) of
                true ->
                    case (not (Tmap =:= nil orelse Tmap =:= [])) of
                        true ->
                            case maps:is_key(N, Tmap) of
                                true ->
                                    xal_tmap_entry_is_zero_p(maps:get(N, Tmap, nil));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Is this internal kind a symbol-valued one? Both plain `sym` and a closed `(symset ...)` are
%% `AVal` in Lean, so equality between them is ordinary AVal equality.
% -spec xal_t12_symish_p(any()) -> boolean().
xal_t12_symish_p(K) ->
    case (K =:= sym) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xal_t12_symset_kind_p(K)
    end.

%% Are two operand kinds admissible for `eq` / `equal` as symbol values? `AVal` has decidable
%% equality in the prelude and the runtime compares interned symbols by value, so the model agrees.
% -spec xal_t12_sym_cmp_ok_p(any(), any()) -> boolean().
xal_t12_sym_cmp_ok_p(A, B) ->
    case al_truthy(xal_t12_symish_p(A)) of true -> xal_t12_symish_p(B); false -> nil end.

%% Every bare-symbol key of one `case` arm, or nil when the arm carries a key the closed-union
%% translation cannot turn into an `AVal.sym` test.
% local
% -spec xal_t12_arm_key_names(any(), list(string())) -> list(string()) | nil.
xal_t12_arm_key_names(Ks, Acc) ->
    case (not (is_list(Ks) andalso Ks =/= [])) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xal_t12_sym_ok_p(al_car(Ks))) of
            true -> xal_t12_arm_key_names(al_cdr(Ks), al_cons(al_str(al_car(Ks)), Acc));
            false -> nil
        end
    end.

%% Accumulates the member names an arm list covers; nil as soon as an arm is a catch-all or carries
%% a key that is not a bare symbol, since neither case needs the last-arm rewrite.
% local
% -spec xal_t12_cover_loop(any(), #{string() => boolean()}) -> #{string() => boolean()} | nil.
xal_t12_cover_loop(Cls, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Acc;
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_pairp(al_cdr(Cl)))) of
                true -> nil;
                false -> case ((al_car(Cl) =:= true) orelse (al_car(Cl) =:= 'else')) of
                    true -> nil;
                    false -> Keys = al_car(Cl),
                    Nms = xal_t12_arm_key_names(
                        case ((is_list(Keys) andalso Keys =/= []) andalso al_truthy(xal_proper_list_p(Keys))) of
                            true -> Keys;
                            false -> [Keys]
                        end,
                        nil
                    ),
                    case (Nms =:= nil orelse Nms =:= []) of
                        true -> nil;
                        false -> xal_t12_cover_loop(al_cdr(Cls), xal_t12_put_names(Nms, Acc))
                    end
                end
            end
    end.

%% Adds a list of covered member names to the coverage set.
% local
% -spec xal_t12_put_names(list(string()), #{string() => boolean()}) -> #{string() => boolean()}.
xal_t12_put_names(Nms, Acc) ->
    case (Nms =:= nil orelse Nms =:= []) of
        true -> Acc;
        false -> xal_t12_put_names(al_cdr(Nms), al_put(Acc, al_car(Nms), true))
    end.

%% Is every member of the closed union covered by the accumulated arm keys?
% local
% -spec xal_t12_covers_all_p(list(string()), #{string() => boolean()}) -> boolean().
xal_t12_covers_all_p(Members, Seen) ->
    case (Members =:= nil orelse Members =:= []) of
        true -> true;
        false -> case maps:is_key(al_car(Members), Seen) of
            true -> xal_t12_covers_all_p(al_cdr(Members), Seen);
            false -> nil
        end
    end.

%% Replaces the key list of the final clause with `else`.
% local
% -spec xal_t12_last_as_else(any(), list(any())) -> any().
xal_t12_last_as_else(Cls, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Cls)) of
            true -> xal_rev_append(Acc, [al_cons('else', al_cdr(al_car(Cls)))]);
            false -> xal_t12_last_as_else(al_cdr(Cls), al_cons(al_car(Cls), Acc))
        end
    end.

%% Drops one member name from a sorted singleton-symbol member list, used by false-branch `(eq x 's)` narrowing.
% -spec xal_t12_drop_member(string(), list(string()), list(string())) -> list(string()).
xal_t12_drop_member(Nm, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Xs) =:= Nm) of
            true -> xal_t12_drop_member(Nm, al_cdr(Xs), Acc);
            false -> xal_t12_drop_member(Nm, al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Narrows a `(symset ...)` or `sym` variable in `vt` under an `(eq x 's)` / `(equal 's x)` test and polarity.
% -spec xal_t12_vt_narrow_sym_eq(any(), any(), boolean(), #{any() => any()}) -> #{any() => any()}.
xal_t12_vt_narrow_sym_eq(A, B, Truth, Vt) ->
    An = xal_t12_symlit_name(A),
    Bn = xal_t12_symlit_name(B),
    V = case (is_atom(A) andalso (not (Bn =:= nil orelse Bn =:= []))) of
        true -> A;
        false -> case (is_atom(B) andalso (not (An =:= nil orelse An =:= []))) of
            true -> B;
            false -> nil
        end
    end,
    Nm = case (An =:= nil orelse An =:= []) of
        true -> Bn;
        false -> An
    end,
    case ((V =:= nil orelse V =:= []) orelse
        (Nm =:= nil orelse Nm =:= []) orelse
        (not maps:is_key(V, Vt))) of
        true -> Vt;
        false ->
            K = maps:get(V, Vt, nil),
            case al_truthy(xal_t12_symset_kind_p(K)) of
                true -> Ms = xal_t12_symset_members(K),
                case al_truthy(Truth) of
                    true ->
                        case al_truthy(xal_t12_member_p(Nm, Ms)) of
                            true -> al_put(Vt, V, [symset, Nm]);
                            false -> Vt
                        end;
                    false ->
                        Rest = xal_t12_drop_member(Nm, Ms, nil),
                        case (Rest =:= nil orelse Rest =:= []) of
                            true -> Vt;
                            false -> al_put(Vt, V, al_cons(symset, Rest))
                        end
                end;
                false -> case (al_truthy(Truth) andalso (K =:= sym)) of
                    true -> al_put(Vt, V, [symset, Nm]);
                    false -> Vt
                end
            end
    end.

%% Turns the LAST arm of a `case` that is exhaustive over a closed singleton symbol union into the
%% final `else` branch.  Sound only because the audit pass statically enforces exhaustiveness and
%% the entry membership disjunction is a hypothesis on every theorem about the definition; the
%% clause list is returned unchanged whenever either condition is not met, which fails closed.
% -spec xal_t12_case_exhaustive_else(any(), any()) -> any().
xal_t12_case_exhaustive_else(Clauses, Sk) ->
    case (not al_truthy(xal_t12_symset_kind_p(Sk))) of
        true -> Clauses;
        false ->
            Seen = xal_t12_cover_loop(Clauses, #{}),
            case ((not (Seen =:= nil orelse Seen =:= [])) andalso
                al_truthy(xal_t12_covers_all_p(xal_t12_symset_members(Sk), Seen))) of
                true -> xal_t12_last_as_else(Clauses, nil);
                false -> Clauses
            end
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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

