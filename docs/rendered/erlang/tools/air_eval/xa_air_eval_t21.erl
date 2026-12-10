% [Alien pure view (erlang) | 24 fns, 0 structs | 3 effectful]
-module(alien_mod).
-export([xaire_rt_vecx/3, xaire_tests_20_t21/1]).

%% Classifies a dereferenced value into one of the six supported vector families, or nil otherwise.
% local
% -spec xaire_vecx_fam(any()) -> atom() | nil.
xaire_vecx_fam(V) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> vec;
        false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
            true -> i64;
            false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                true -> f64;
                false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                    true -> f32;
                    false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                        true -> i32;
                        false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                            true -> u8;
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Returns the element count of a classified vector value.
% local
% -spec xaire_vecx_len(atom(), any()) -> integer().
xaire_vecx_len(Fam, V) ->
    case Fam of
        vec -> al_len(V);
        i64 -> al_len(V);
        f64 -> al_len(V);
        f32 -> al_len(V);
        i32 -> al_len(V);
        _ -> al_len(V)
    end.

%% Returns the runtime maximum element count enforced for a vector family.
% local
% -spec xaire_vecx_max(atom()) -> integer().
xaire_vecx_max(Fam) ->
    case Fam of
        AlCase_1 when AlCase_1 =:= vec; AlCase_1 =:= i64; AlCase_1 =:= f64 -> 33554432;
        AlCase_2 when AlCase_2 =:= f32; AlCase_2 =:= i32 -> 134217724;
        _ -> 268435456
    end.

%% Returns a native-style type name for a value (virtual wrapper or host value) in f64 conversion errors.
% local
% -spec xaire_vecx_type_name(any(), xaae_mem_map()) -> string().
xaire_vecx_type_name(V, Mem) ->
    Vn = xaire_virtual_type_name(V, Mem),
    case (not (Vn =:= nil orelse Vn =:= [])) of
        true -> Vn;
        false -> case (V =:= nil orelse V =:= []) of
            true -> "nil";
            false -> case (V =:= true) of
                true -> "bool";
                false -> case is_atom(V) of
                    true -> "symbol";
                    false -> case is_list(V) of
                        true -> "string";
                        false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                            true -> "vec";
                            false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                true -> "i64-vec";
                                false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                    true -> "f64-vec";
                                    false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                        true -> "f32-vec";
                                        false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                            true -> "i32-vec";
                                            false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                                true -> "u8-vec";
                                                false -> case is_map(V) of
                                                    true -> "map";
                                                    false -> case (is_list(V) andalso V =/= []) of
                                                        true -> "pair";
                                                        false -> case al_truthy(slicep(V)) of
                                                            true -> "slice";
                                                            false -> case is_pid(V) of
                                                                true -> "pid";
                                                                false -> case al_truthy(functionp(V)) of
                                                                    true -> "function";
                                                                    false -> "object"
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

%% Tail-recursively copies `cnt` boxed vector slots from `src[s-off..]` into unique `dst[d-off..]`.
% local
% !unique: Dst: !vec, -> !vec
% -spec xaire_vecx_copy_vec(list(), list(), integer(), integer(), integer()) -> list().
xaire_vecx_copy_vec(Dst, Src, SOff, DOff, Cnt) ->
    case (Cnt =< 0) of
        true -> Dst;
        false ->
            xaire_vecx_copy_vec(
                vec_set(Dst, DOff, al_at(Src, SOff)),
                Src,
                al_wrap((SOff + 1)),
                al_wrap((DOff + 1)),
                al_wrap((Cnt - 1))
            )
    end.

%% Tail-recursively copies `cnt` i64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
% local
% !unique: Dst: !i64-vec, -> !i64-vec
% -spec xaire_vecx_copy_i64(list(integer()), list(integer()), integer(), integer(), integer()) -> list(integer()).
xaire_vecx_copy_i64(Dst, Src, SOff, DOff, Cnt) ->
    case (Cnt =< 0) of
        true -> Dst;
        false ->
            xaire_vecx_copy_i64(
                i64_vec_set(Dst, DOff, al_at(Src, SOff)),
                Src,
                al_wrap((SOff + 1)),
                al_wrap((DOff + 1)),
                al_wrap((Cnt - 1))
            )
    end.

%% Tail-recursively copies `cnt` f64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
% local
% !unique: Dst: !f64-vec, -> !f64-vec
% -spec xaire_vecx_copy_f64(list(float()), list(float()), integer(), integer(), integer()) -> list(float()).
xaire_vecx_copy_f64(Dst, Src, SOff, DOff, Cnt) ->
    case (Cnt =< 0) of
        true -> Dst;
        false ->
            xaire_vecx_copy_f64(
                f64_vec_set(Dst, DOff, al_at(Src, SOff)),
                Src,
                al_wrap((SOff + 1)),
                al_wrap((DOff + 1)),
                al_wrap((Cnt - 1))
            )
    end.

%% Tail-recursively copies `cnt` f32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
% local
% !unique: Dst: !f32-vec, -> !f32-vec
% -spec xaire_vecx_copy_f32(list(float()), list(float()), integer(), integer(), integer()) -> list(float()).
xaire_vecx_copy_f32(Dst, Src, SOff, DOff, Cnt) ->
    case (Cnt =< 0) of
        true -> Dst;
        false ->
            xaire_vecx_copy_f32(
                f32_vec_set(Dst, DOff, al_at(Src, SOff)),
                Src,
                al_wrap((SOff + 1)),
                al_wrap((DOff + 1)),
                al_wrap((Cnt - 1))
            )
    end.

%% Tail-recursively copies `cnt` i32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
% local
% !unique: Dst: !i32-vec, -> !i32-vec
% -spec xaire_vecx_copy_i32(list(integer()), list(integer()), integer(), integer(), integer()) -> list(integer()).
xaire_vecx_copy_i32(Dst, Src, SOff, DOff, Cnt) ->
    case (Cnt =< 0) of
        true -> Dst;
        false ->
            xaire_vecx_copy_i32(
                i32_vec_set(Dst, DOff, al_at(Src, SOff)),
                Src,
                al_wrap((SOff + 1)),
                al_wrap((DOff + 1)),
                al_wrap((Cnt - 1))
            )
    end.

%% Tail-recursively copies `cnt` u8-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
% local
% !unique: Dst: !u8-vec, -> !u8-vec
% -spec xaire_vecx_copy_u8(list(integer()), list(integer()), integer(), integer(), integer()) -> list(integer()).
xaire_vecx_copy_u8(Dst, Src, SOff, DOff, Cnt) ->
    case (Cnt =< 0) of
        true -> Dst;
        false ->
            xaire_vecx_copy_u8(
                u8_vec_set(Dst, DOff, al_at(Src, SOff)),
                Src,
                al_wrap((SOff + 1)),
                al_wrap((DOff + 1)),
                al_wrap((Cnt - 1))
            )
    end.

%% Allocates a fresh vector of `fam` containing `a[0..na)` followed by `b[0..nb)`.
% local
% -spec xaire_vecx_append_fam(atom(), any(), any(), integer(), integer()) -> any().
xaire_vecx_append_fam(Fam, A, B, Na, Nb) ->
    Tot = al_wrap((Na + Nb)),
    case Fam of
        vec -> xaire_vecx_copy_vec(
            xaire_vecx_copy_vec(al_vec(lists:duplicate(Tot, nil)), A, 0, 0, Na),
            B,
            0,
            Na,
            Nb
        );
        i64 -> xaire_vecx_copy_i64(xaire_vecx_copy_i64(al_vec(lists:duplicate(Tot, 0)), A, 0, 0, Na), B, 0, Na, Nb);
        f64 -> xaire_vecx_copy_f64(
            xaire_vecx_copy_f64(al_vec(lists:duplicate(Tot, 0.0)), A, 0, 0, Na),
            B,
            0,
            Na,
            Nb
        );
        f32 -> xaire_vecx_copy_f32(
            xaire_vecx_copy_f32(al_vec(lists:duplicate(Tot, 0.0)), A, 0, 0, Na),
            B,
            0,
            Na,
            Nb
        );
        i32 -> xaire_vecx_copy_i32(xaire_vecx_copy_i32(al_vec(lists:duplicate(Tot, 0)), A, 0, 0, Na), B, 0, Na, Nb);
        _ -> xaire_vecx_copy_u8(xaire_vecx_copy_u8(al_vec(lists:duplicate(Tot, 0)), A, 0, 0, Na), B, 0, Na, Nb)
    end.

%% Allocates a fresh vector of `fam` containing `v[0..n)` followed by validated element `x`.
% local
% -spec xaire_vecx_push_fam(atom(), any(), integer(), any()) -> any().
xaire_vecx_push_fam(Fam, V, N, X) ->
    Tot = al_wrap((N + 1)),
    case Fam of
        vec -> vec_set(xaire_vecx_copy_vec(al_vec(lists:duplicate(Tot, nil)), V, 0, 0, N), N, X);
        i64 -> i64_vec_set(xaire_vecx_copy_i64(al_vec(lists:duplicate(Tot, 0)), V, 0, 0, N), N, X);
        f64 -> f64_vec_set(xaire_vecx_copy_f64(al_vec(lists:duplicate(Tot, 0.0)), V, 0, 0, N), N, X);
        f32 -> f32_vec_set(xaire_vecx_copy_f32(al_vec(lists:duplicate(Tot, 0.0)), V, 0, 0, N), N, X);
        i32 -> i32_vec_set(xaire_vecx_copy_i32(al_vec(lists:duplicate(Tot, 0)), V, 0, 0, N), N, X);
        _ -> u8_vec_set(xaire_vecx_copy_u8(al_vec(lists:duplicate(Tot, 0)), V, 0, 0, N), N, X)
    end.

%% Allocates a fresh vector of `fam` containing the slice `v[lo..lo+cnt)`.
% local
% -spec xaire_vecx_sub_fam(atom(), any(), integer(), integer()) -> any().
xaire_vecx_sub_fam(Fam, V, Lo, Cnt) ->
    case Fam of
        vec -> xaire_vecx_copy_vec(al_vec(lists:duplicate(Cnt, nil)), V, Lo, 0, Cnt);
        i64 -> xaire_vecx_copy_i64(al_vec(lists:duplicate(Cnt, 0)), V, Lo, 0, Cnt);
        f64 -> xaire_vecx_copy_f64(al_vec(lists:duplicate(Cnt, 0.0)), V, Lo, 0, Cnt);
        f32 -> xaire_vecx_copy_f32(al_vec(lists:duplicate(Cnt, 0.0)), V, Lo, 0, Cnt);
        i32 -> xaire_vecx_copy_i32(al_vec(lists:duplicate(Cnt, 0)), V, Lo, 0, Cnt);
        _ -> xaire_vecx_copy_u8(al_vec(lists:duplicate(Cnt, 0)), V, Lo, 0, Cnt)
    end.

%% Validates an element for `vec-push` according to the family's exact `<k>-set` conversion rules.
% local
% -spec xaire_vecx_chk_elem(atom(), any(), xaae_gen_set(), xaae_int_map(), xaae_mem_map()) -> any().
xaire_vecx_chk_elem(Fam, RawX, Dgen, Agen, Mem) ->
    case (Fam =:= vec) of
        true -> {values, true, RawX};
        false ->
            xaire_ok_star_(
                (x(xaire_packed_deref(RawX, Dgen, Agen, Mem)))(),
                case Fam of
                    i64 -> case ((not al_truthy(xaire_raw_p(x))) andalso
                        is_number(x) andalso
                        (not is_float(x)) andalso
                        (x >= -9223372036854775808) andalso
                        (x =< 9223372036854775807)) of
                        true -> {values, true, x};
                        false -> xaire_trap("type", "Expected integer")
                    end;
                    f64 -> case ((not al_truthy(xaire_raw_p(x))) andalso (is_float(x) orelse is_number(x))) of
                        true -> {values, true, x};
                        false -> xaire_trap("type", ("expected an f64 value, got " ++ xaire_vecx_type_name(x, Mem)))
                    end;
                    f32 -> case ((not al_truthy(xaire_raw_p(x))) andalso (is_float(x) orelse is_number(x))) of
                        true -> {values, true, x};
                        false -> xaire_trap("type", "Expected integer")
                    end;
                    i32 -> case (al_truthy(xaire_raw_p(x)) orelse (not is_number(x)) orelse is_float(x)) of
                        true -> xaire_trap("type", "Expected integer");
                        false -> case ((x < -2147483648) orelse (x > 2147483647)) of
                            true -> xaire_trap("type", "i32 element out of range (expected -2147483648..2147483647)");
                            false -> {values, true, x}
                        end
                    end;
                    _ -> case (al_truthy(xaire_raw_p(x)) orelse (not is_number(x)) orelse is_float(x)) of
                        true -> xaire_trap("type", "Expected integer");
                        false -> case ((x < 0) orelse (x > 255)) of
                            true -> xaire_trap("type", "u8 element out of range (expected 0..255)");
                            false -> {values, true, x}
                        end
                    end
                end
            )
    end.

%% Requires a tagged 61-bit fixnum index for slicing forms, trapping with Runtime type error otherwise.
% local
% -spec xaire_vecx_req_fx(any(), xaae_gen_set(), xaae_int_map(), xaae_mem_map()) -> any().
xaire_vecx_req_fx(V, Dgen, Agen, Mem) ->
    xaire_ok_star_(
        (dv(xaire_packed_deref(V, Dgen, Agen, Mem)))(),
        case ((not al_truthy(xaire_raw_p(dv))) andalso
            (not is_float(dv)) andalso
            al_truthy(xaire_fixnum_p(dv))) of
            true -> {values, true, dv};
            false -> xaire_trap("type", "Runtime type error")
        end
    ).

%% Executes `rt_b_vecx_append`: checks arg0 kind, arg1 matching family, and family size limit before copying.
% local
% -spec xaire_rt_vecx_append(xaae_any_list(), xaae_state()) -> any().
xaire_rt_vecx_append(Vals, St) ->
    xaire_with_rt_ctx(
        xaire_req_arity(
            2,
            "rt_b_vecx_append",
            Vals,
            xaire_ok_star_(
                (a(xaire_packed_deref(al_nth(0, Vals), dgen, agen, mem)))(),
                begin
                    Fa = xaire_vecx_fam(a),
                    case (Fa =:= nil orelse Fa =:= []) of
                        true -> xaire_trap("type", "Runtime type error");
                        false ->
                            xaire_ok_star_(
                                (b(xaire_packed_deref(al_nth(1, Vals), dgen, agen, mem)))(),
                                begin
                                    Fb = xaire_vecx_fam(b),
                                    case (not (Fa =:= Fb)) of
                                        true -> xaire_trap("type", "Runtime type error");
                                        false ->
                                            Na = xaire_vecx_len(Fa, a),
                                            Nb = xaire_vecx_len(Fa, b),
                                            case ((Na + Nb) > xaire_vecx_max(Fa)) of
                                                true -> xaire_trap("bounds", "Index out of bounds");
                                                false -> {values, true, [xaire_wrap_arena(xaire_vecx_append_fam(Fa, a, b, Na, Nb), astk)]}
                                            end
                                    end
                                end
                            )
                    end
                end
            )
        )
    ).

%% Executes `rt_b_vecx_push`: checks arg0 kind, element conversion, and family size limit before copying.
% local
% -spec xaire_rt_vecx_push(xaae_any_list(), xaae_state()) -> any().
xaire_rt_vecx_push(Vals, St) ->
    xaire_with_rt_ctx(
        xaire_req_arity(
            2,
            "rt_b_vecx_push",
            Vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(al_nth(0, Vals), dgen, agen, mem)))(),
                begin
                    Fam = xaire_vecx_fam(v),
                    case (Fam =:= nil orelse Fam =:= []) of
                        true -> xaire_trap("type", "Runtime type error");
                        false ->
                            xaire_ok_star_(
                                (x(xaire_vecx_chk_elem(Fam, al_nth(1, Vals), dgen, agen, mem)))(),
                                begin
                                    N = xaire_vecx_len(Fam, v),
                                    case ((N + 1) > xaire_vecx_max(Fam)) of
                                        true -> xaire_trap("bounds", "Index out of bounds");
                                        false -> {values, true, [xaire_wrap_arena(xaire_vecx_push_fam(Fam, v, N, x), astk)]}
                                    end
                                end
                            )
                    end
                end
            )
        )
    ).

%% Executes `rt_b_vecx_sub`: checks arg0 kind, fixnum lo/hi, and 0 <= lo <= hi <= len before copying.
% local
% -spec xaire_rt_vecx_sub(xaae_any_list(), xaae_state()) -> any().
xaire_rt_vecx_sub(Vals, St) ->
    xaire_with_rt_ctx(
        xaire_req_arity(
            3,
            "rt_b_vecx_sub",
            Vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(al_nth(0, Vals), dgen, agen, mem)))(),
                begin
                    Fam = xaire_vecx_fam(v),
                    case (Fam =:= nil orelse Fam =:= []) of
                        true -> xaire_trap("type", "Runtime type error");
                        false ->
                            xaire_ok_star_(
                                (lo(xaire_vecx_req_fx(al_nth(1, Vals), dgen, agen, mem)))(hi(xaire_vecx_req_fx(al_nth(2, Vals), dgen, agen, mem))),
                                begin
                                    N = xaire_vecx_len(Fam, v),
                                    case ((lo < 0) orelse (hi < lo) orelse (hi > N)) of
                                        true -> xaire_trap("bounds", "Index out of bounds");
                                        false -> {values, true, [xaire_wrap_arena(xaire_vecx_sub_fam(Fam, v, lo, al_wrap((hi - lo))), astk)]}
                                    end
                                end
                            )
                    end
                end
            )
        )
    ).

%% Executes `rt_b_vecx_take` or `rt_b_vecx_drop`: checks arg0 kind, fixnum k, and 0 <= k <= len before slicing.
% local
% -spec xaire_rt_vecx_take_drop(boolean(), string(), xaae_any_list(), xaae_state()) -> any().
xaire_rt_vecx_take_drop(IsTake, Rname, Vals, St) ->
    xaire_with_rt_ctx(
        xaire_req_arity(
            2,
            Rname,
            Vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(al_nth(0, Vals), dgen, agen, mem)))(),
                begin
                    Fam = xaire_vecx_fam(v),
                    case (Fam =:= nil orelse Fam =:= []) of
                        true -> xaire_trap("type", "Runtime type error");
                        false ->
                            xaire_ok_star_(
                                (k(xaire_vecx_req_fx(al_nth(1, Vals), dgen, agen, mem)))(),
                                begin
                                    N = xaire_vecx_len(Fam, v),
                                    case ((k < 0) orelse (k > N)) of
                                        true -> xaire_trap("bounds", "Index out of bounds");
                                        false ->
                                            Lo = case al_truthy(IsTake) of
                                                true -> 0;
                                                false -> k
                                            end,
                                            Cnt = case al_truthy(IsTake) of
                                                true -> k;
                                                false -> al_wrap((N - k))
                                            end,
                                            {values, true, [xaire_wrap_arena(xaire_vecx_sub_fam(Fam, v, Lo, Cnt), astk)]}
                                    end
                                end
                            )
                    end
                end
            )
        )
    ).

%% Executes `rt_b_vecx_tail`: checks arg0 kind and 1 <= len before returning slice [1, len).
% local
% -spec xaire_rt_vecx_tail(xaae_any_list(), xaae_state()) -> any().
xaire_rt_vecx_tail(Vals, St) ->
    xaire_with_rt_ctx(
        xaire_req_arity(
            1,
            "rt_b_vecx_tail",
            Vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(al_nth(0, Vals), dgen, agen, mem)))(),
                begin
                    Fam = xaire_vecx_fam(v),
                    case (Fam =:= nil orelse Fam =:= []) of
                        true -> xaire_trap("type", "Runtime type error");
                        false ->
                            N = xaire_vecx_len(Fam, v),
                            case (N < 1) of
                                true -> xaire_trap("bounds", "Index out of bounds");
                                false -> {values, true, [xaire_wrap_arena(xaire_vecx_sub_fam(Fam, v, 1, al_wrap((N - 1))), astk)]}
                            end
                    end
                end
            )
        )
    ).

%% Dispatches the six Wave-T21 Pillar C vector runtime labels for direct and first-class calls.
% -spec xaire_rt_vecx(string(), xaae_any_list(), xaae_state()) -> any().
xaire_rt_vecx(Rname, Vals, St) ->
    case Rname of
        "rt_b_vecx_append" -> xaire_rt_vecx_append(Vals, St);
        "rt_b_vecx_push" -> xaire_rt_vecx_push(Vals, St);
        "rt_b_vecx_sub" -> xaire_rt_vecx_sub(Vals, St);
        "rt_b_vecx_take" -> xaire_rt_vecx_take_drop(true, Rname, Vals, St);
        "rt_b_vecx_drop" -> xaire_rt_vecx_take_drop(nil, Rname, Vals, St);
        "rt_b_vecx_tail" -> xaire_rt_vecx_tail(Vals, St);
        _ -> xaire_trap("user", ("unknown runtime routine: " ++ Rname))
    end.

%% Self-test group 20a: six-family value parity, fresh empty results, tailcall.rt, and first-class closures.
% local
% !caps: (!io !try)
% -spec xaire_tests_20a_values(xaae_st_list()) -> xaae_st_list().
xaire_tests_20a_values(Acc) ->
    MVec = "(air-module m_t21a\n                   (func tail_wrap ((v val)) -> (val)\n                     (block entry ((v val))\n                       (tailcall.rt (sym rt_b_vecx_tail) v)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3)) (= c4 (h.const 4))\n                       (= c0 (h.const 0))\n                       (= va (call.rt (sym rt_b_vec) c1 c2))\n                       (= vb (call.rt (sym rt_b_vec) c3))\n                       (= ap (call.rt (sym rt_b_vecx_append) va vb))\n                       (= pu (call.rt (sym rt_b_vecx_push) ap c4))\n                       (= su (call.rt (sym rt_b_vecx_sub) pu c1 c3))\n                       (= tk (call.rt (sym rt_b_vecx_take) pu c2))\n                       (= dr (call.rt (sym rt_b_vecx_drop) pu c2))\n                       (= tl (call tail_wrap pu))\n                       (= e1 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= e2 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= clo_ap (h.clo.new __xa_b_vec-append))\n                       (= ap2 (call.clo clo_ap va vb))\n                       (= clo_pu (h.clo.new vec-push))\n                       (= pu2 (call.clo clo_pu ap2 c4))\n                       (= clo_eq (h.clo.new __xa_b_eq))\n                       (= fresh (call.clo clo_eq e1 e2))\n                       (= r (call.rt (sym rt_b_vec) ap pu su tk dr tl pu2 fresh))\n                       (ret r))))",
    MPackedOk = "(air-module m_t21b\n                         (func xa_main () -> (val)\n                           (block entry ()\n                             (= c0 (h.const 0)) (= c1 (h.const 1)) (= c2 (h.const 2))\n                             (= c10 (h.const 10)) (= c20 (h.const 20)) (= c255 (h.const 255))\n                             (= f1 (call.rt (sym rt_b_f64) c1)) (= f2 (call.rt (sym rt_b_f64) c2))\n                             (= i64a (call.rt (sym rt_b_i64_vec_make) c1 c10))\n                             (= i64p (call.rt (sym rt_b_vecx_push) i64a c20))\n                             (= i64t (call.rt (sym rt_b_vecx_tail) i64p))\n                             (= f64a (call.rt (sym rt_b_f64_vec_make) c1 f1))\n                             (= f64b (call.rt (sym rt_b_vecx_append) f64a f64a))\n                             (= f64p (call.rt (sym rt_b_vecx_push) f64b f2))\n                             (= f32a (call.rt (sym rt_b_f32_vec_make) c1 f1))\n                             (= f32p (call.rt (sym rt_b_vecx_push) f32a f2))\n                             (= i32a (call.rt (sym rt_b_i32_vec_make) c1 c10))\n                             (= i32p (call.rt (sym rt_b_vecx_push) i32a c20))\n                             (= u8a (call.rt (sym rt_b_u8_vec_make) c1 c10))\n                             (= u8p (call.rt (sym rt_b_vecx_push) u8a c255))\n                             (= clo_tk (h.clo.new __xa_b_vec-take))\n                             (= u8tk (call.clo clo_tk u8p c1))\n                             (= clo_dr (h.clo.new __xa_b_vec-drop))\n                             (= u8dr (call.clo clo_dr u8p c1))\n                             (= clo_su (h.clo.new __xa_b_vec-sub))\n                             (= i32su (call.clo clo_su i32p c1 c2))\n                             (= clo_tl (h.clo.new __xa_b_vec-tail))\n                             (= f32tl (call.clo clo_tl f32p))\n                             (= i64_v (call.rt (sym rt_b_i64_vec_ref) i64t c0))\n                             (= f64_v (call.rt (sym rt_b_f64_vec_ref) f64p c2))\n                             (= f32_v (call.rt (sym rt_b_f32_vec_ref) f32tl c0))\n                             (= i32_v (call.rt (sym rt_b_i32_vec_ref) i32su c0))\n                             (= u8_0 (call.rt (sym rt_b_u8_vec_ref) u8tk c0))\n                             (= u8_1 (call.rt (sym rt_b_u8_vec_ref) u8dr c0))\n                             (= r (call.rt (sym rt_b_vec) i64_v f64_v f32_v i32_v u8_0 u8_1))\n                             (ret r))))",
    _Th1 = Acc,
    _Th2 = xaire_st_check(
        "65a.t21c_vecx_vec_ops_and_fresh",
        MVec,
        "xa_main",
        nil,
        20000,
        nil,
        done,
        "#(#(1 2 3) #(1 2 3 4) #(2 3) #(1 2) #(3 4) #(2 3 4) #(1 2 3 4) nil)",
        _Th1
    ),
    xaire_st_check(
        "65b.t21c_vecx_packed_six_families",
        MPackedOk,
        "xa_main",
        nil,
        20000,
        nil,
        done,
        "#(20 2.0 2.0 20 10 255)",
        _Th2
    ).

%% Self-test group 20b: exact signed 64-bit i64-vec lane bounds and all five error precedence levels.
% local
% !caps: (!io !try)
% -spec xaire_tests_20b_signed64_and_errors(xaae_st_list()) -> xaae_st_list().
xaire_tests_20b_signed64_and_errors(Acc) ->
    MS64 = "(air-module m_t21c\n                   (func th_hi () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= hi (call.rt (sym rt_b_string_to_number) (str \"9223372036854775808\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv hi)) (ret r)))\n                   (func th_lo () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= lo (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775809\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv lo)) (ret r)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= c1 (h.const 1))\n                       (= iv0 (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= mx (call.rt (sym rt_b_string_to_number) (str \"9223372036854775807\")))\n                       (= mn (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775808\")))\n                       (= iv1 (call.rt (sym rt_b_vecx_push) iv0 mx))\n                       (= iv2 (call.rt (sym rt_b_vecx_push) iv1 mn))\n                       (= v0 (call.rt (sym rt_b_i64_vec_ref) iv2 c0))\n                       (= v1 (call.rt (sym rt_b_i64_vec_ref) iv2 c1))\n                       (= c_hi (h.clo.new th_hi)) (= e_hi (call.rt (sym rt_b_xa_try) c_hi))\n                       (= c_lo (h.clo.new th_lo)) (= e_lo (call.rt (sym rt_b_xa_try) c_lo))\n                       (= r (call.rt (sym rt_b_vec) v0 v1 e_hi e_lo))\n                       (ret r))))",
    MPrec = "(air-module m_t21d\n                    (func th_kind () -> (val)\n                      (block entry () (= c1 (h.const 1)) (= r (call.rt (sym rt_b_vecx_append) c1 c1)) (ret r)))\n                    (func th_fam () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_append) v iv)) (ret r)))\n                    (func th_sub_prec () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1)) (= s (h.const (str \"bad\")))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 s)) (ret r)))\n                    (func th_take_big () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= v (call.rt (sym rt_b_vec) c1))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"1152921504606846976\")))\n                        (= r (call.rt (sym rt_b_vecx_take) v big)) (ret r)))\n                    (func th_oob () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 c1)) (ret r)))\n                    (func th_tail_empty () -> (val)\n                      (block entry ()\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= r (call.rt (sym rt_b_vecx_tail) v)) (ret r)))\n                    (func th_u8_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= c256 (h.const 256))\n                        (= v (call.rt (sym rt_b_u8_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v c256)) (ret r)))\n                    (func th_i32_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"2147483648\")))\n                        (= v (call.rt (sym rt_b_i32_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v big)) (ret r)))\n                    (func th_f64_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f64_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func th_f32_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f32_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func xa_main () -> (val)\n                      (block entry ()\n                        (= t0 (h.clo.new th_kind)) (= r0 (call.rt (sym rt_b_xa_try) t0))\n                        (= t1 (h.clo.new th_fam)) (= r1 (call.rt (sym rt_b_xa_try) t1))\n                        (= t2 (h.clo.new th_sub_prec)) (= r2 (call.rt (sym rt_b_xa_try) t2))\n                        (= t3 (h.clo.new th_take_big)) (= r3 (call.rt (sym rt_b_xa_try) t3))\n                        (= t4 (h.clo.new th_oob)) (= r4 (call.rt (sym rt_b_xa_try) t4))\n                        (= t5 (h.clo.new th_tail_empty)) (= r5 (call.rt (sym rt_b_xa_try) t5))\n                        (= t6 (h.clo.new th_u8_rng)) (= r6 (call.rt (sym rt_b_xa_try) t6))\n                        (= t7 (h.clo.new th_i32_rng)) (= r7 (call.rt (sym rt_b_xa_try) t7))\n                        (= t8 (h.clo.new th_f64_conv)) (= r8 (call.rt (sym rt_b_xa_try) t8))\n                        (= t9 (h.clo.new th_f32_conv)) (= r9 (call.rt (sym rt_b_xa_try) t9))\n                        (= out (call.rt (sym rt_b_vec) r0 r1 r2 r3 r4 r5 r6 r7 r8 r9))\n                        (ret out))))",
    _Th1 = Acc,
    _Th2 = xaire_st_check(
        "65c.t21c_vecx_signed64_exact",
        MS64,
        "xa_main",
        nil,
        20000,
        nil,
        done,
        "#(9223372036854775807 -9223372036854775808 #(err \"Expected integer\") #(err \"Expected integer\"))",
        _Th1
    ),
    xaire_st_check(
        "65d.t21c_vecx_error_precedence",
        MPrec,
        "xa_main",
        nil,
        30000,
        nil,
        done,
        "#(#(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Index out of bounds\") #(err \"Index out of bounds\") #(err \"u8 element out of range (expected 0..255)\") #(err \"i32 element out of range (expected -2147483648..2147483647)\") #(err \"expected an f64 value, got string\") #(err \"Expected integer\"))",
        _Th2
    ).

%% Runs the Wave-T21 Pillar C AIR-eval self-test group (part 20).
% !caps: (!io !try)
% -spec xaire_tests_20_t21(xaae_st_list()) -> xaae_st_list().
xaire_tests_20_t21(Acc) ->
    _Th1 = Acc,
    _Th2 = xaire_tests_20a_values(_Th1),
    xaire_tests_20b_signed64_and_errors(_Th2).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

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

