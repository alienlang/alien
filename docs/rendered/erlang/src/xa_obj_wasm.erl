% [Alien pure view (erlang) | 84 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xa_obj_wasm_i32/0, xa_obj_wasm_i64/0, xa_obj_wasm_f32/0, xa_obj_wasm_f64/0, xa_obj_wasm_bt_void/0, xa_obj_wasm_b/2, xa_obj_wasm_bs/2, xa_obj_wasm_uleb/2, xa_obj_wasm_uleb_loop/2, xa_obj_wasm_sleb/2, xa_obj_wasm_norm_i64/1, xa_obj_wasm_norm_i32/1, xa_obj_wasm_le/3, xa_obj_wasm_name/2, xa_obj_wasm_str_bytes/4, xa_obj_wasm_fwd/2, xa_obj_wasm_len/1, xa_obj_wasm_len_loop/2, xa_obj_wasm_rev/1, xa_obj_wasm_op/2, xa_obj_wasm_op_u/3, xa_obj_wasm_op_uu/4, xa_obj_wasm_i32_const/2, xa_obj_wasm_i64_const/2, xa_obj_wasm_f64_const_bits/2, xa_obj_wasm_f32_const_bits/2, xa_obj_wasm_local_get/2, xa_obj_wasm_local_set/2, xa_obj_wasm_local_tee/2, xa_obj_wasm_global_get/2, xa_obj_wasm_global_set/2, xa_obj_wasm_call/2, xa_obj_wasm_return_call/2, xa_obj_wasm_call_indirect/2, xa_obj_wasm_return_call_indirect/2, xa_obj_wasm_br/2, xa_obj_wasm_br_if/2, xa_obj_wasm_br_table/3, xa_obj_wasm_br_table_loop/2, xa_obj_wasm_block/2, xa_obj_wasm_loop/2, xa_obj_wasm_if/2, xa_obj_wasm_else/1, xa_obj_wasm_end/1, xa_obj_wasm_return/1, xa_obj_wasm_unreachable/1, xa_obj_wasm_drop/1, xa_obj_wasm_select/1, xa_obj_wasm_mem/4, xa_obj_wasm_memory_size/1, xa_obj_wasm_memory_grow/1, xa_obj_wasm_fc/2, xa_obj_wasm_memory_copy/1, xa_obj_wasm_memory_fill/1, xa_obj_wasm_try/2, xa_obj_wasm_catch/2, xa_obj_wasm_catch_all/1, xa_obj_wasm_throw/2, xa_obj_wasm_rethrow/2, xa_obj_wasm_spec_get/2, xa_obj_wasm_valtypes/2, xa_obj_wasm_enc_types/2, xa_obj_wasm_enc_imports/2, xa_obj_wasm_enc_funcsec/2, xa_obj_wasm_limits/3, xa_obj_wasm_enc_globals/2, xa_obj_wasm_check_exports/2, xa_obj_wasm_enc_exports/2, xa_obj_wasm_idx_vec/2, xa_obj_wasm_idx_loop/2, xa_obj_wasm_enc_elems/2, xa_obj_wasm_enc_datas/2, xa_obj_wasm_local_runs/4, xa_obj_wasm_enc_local_runs/2, xa_obj_wasm_enc_body/2, xa_obj_wasm_enc_code/2, xa_obj_wasm_enc_fnames/3, xa_obj_wasm_section/4, xa_obj_wasm_emit/1, xa_obj_wasm_enc_customs/2, xa_obj_wasm_enc_tags/2, xa_obj_wasm_selftest_spec/0, xa_obj_wasm_selftest_bytes/0, xa_obj_wasm_selftest_cli/0]).

%% Valtype byte for i32 values.
xa_obj_wasm_i32() ->
    127.

%% Valtype byte for i64 values.
xa_obj_wasm_i64() ->
    126.

%% Valtype byte for f32 values.
xa_obj_wasm_f32() ->
    125.

%% Valtype byte for f64 values.
xa_obj_wasm_f64() ->
    124.

%% Block type byte for an empty (void) structured block.
xa_obj_wasm_bt_void() ->
    64.

%% Prepend one byte (masked to 0..255) onto a reversed accumulator.
xa_obj_wasm_b(X, Acc) ->
    al_cons((X band 255), Acc).

%% Prepend a list of literal bytes (in forward order) onto a reversed accumulator.
xa_obj_wasm_bs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_obj_wasm_bs(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Prepend an unsigned LEB128 integer (any non-negative magnitude, BigInt-safe) onto a reversed accumulator.
xa_obj_wasm_uleb(V, Acc) ->
    case (V < 0) of
        true -> error("xa-obj-wasm: negative unsigned LEB128 immediate");
        false -> xa_obj_wasm_uleb_loop(V, Acc)
    end.

%% Emit the remaining groups after checking the unsigned LEB128 input.
xa_obj_wasm_uleb_loop(V, Acc) ->
    Byte = al_mod(V, 128),
    Rest = al_div((V - Byte), 128),
    case (Rest == 0) of
        true -> al_cons(Byte, Acc);
        false -> xa_obj_wasm_uleb_loop(Rest, al_cons((Byte + 128), Acc))
    end.

%% Prepend a signed LEB128 integer (BigInt-safe, floored arithmetic) onto a reversed accumulator.
xa_obj_wasm_sleb(V, Acc) ->
    Byte = al_mod(V, 128),
    Rest = al_div((V - Byte), 128),
    Sign = (Byte band 64),
    case (((Rest == 0) andalso (Sign =:= 0)) orelse ((Rest == -1) andalso (Sign =:= 64))) of
        true -> al_cons(Byte, Acc);
        false -> xa_obj_wasm_sleb(Rest, al_cons((Byte + 128), Acc))
    end.

%% Normalize a raw 64-bit bit pattern for the signed LEB128 representation.
xa_obj_wasm_norm_i64(V) ->
    case ((V >= -9223372036854775808) andalso (V < 9223372036854775808)) of
        true -> V;
        false -> M = al_mod(V, 18446744073709551616),
        case (M >= 9223372036854775808) of
            true -> (M - 18446744073709551616);
            false -> M
        end
    end.

%% Normalize an integer into the signed 32-bit range.
xa_obj_wasm_norm_i32(V) ->
    M = al_mod(V, 4294967296),
    case (M >= 2147483648) of
        true -> (M - 4294967296);
        false -> M
    end.

%% Prepend a little-endian fixed-width unsigned integer of `n` bytes onto a reversed accumulator.
xa_obj_wasm_le(V, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            Byte = al_mod(V, 256),
            xa_obj_wasm_le(al_div((V - Byte), 256), al_wrap((N - 1)), al_cons(Byte, Acc))
    end.

%% Prepend the raw bytes of a string (length-prefixed as a wasm `name`) onto a reversed accumulator.
xa_obj_wasm_name(S, Acc) ->
    xa_obj_wasm_str_bytes(S, 0, al_len(S), xa_obj_wasm_uleb(al_len(S), Acc)).

%% Prepend the bytes of `s[i..n)` onto a reversed accumulator.
xa_obj_wasm_str_bytes(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xa_obj_wasm_str_bytes(S, al_wrap((I + 1)), N, al_cons(al_at(S, I), Acc))
    end.

%% Prepend a forward byte list onto a reversed accumulator (alias of xa-obj-wasm-bs for clarity at call sites).
xa_obj_wasm_fwd(Xs, Acc) ->
    xa_obj_wasm_bs(Xs, Acc).

%% Return the length of a list without Stage-0 recursion.
xa_obj_wasm_len(Xs) ->
    xa_obj_wasm_len_loop(Xs, 0).

%% Tail-recursive list length counter.
xa_obj_wasm_len_loop(Xs, N) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> N;
        false -> xa_obj_wasm_len_loop(al_cdr(Xs), al_wrap((N + 1)))
    end.

%% Reverse a list (forward bytes from a reversed accumulator).
xa_obj_wasm_rev(Xs) ->
    lists:reverse(Xs).

%% Emit a one-byte opcode.
xa_obj_wasm_op(Code, Acc) ->
    al_cons(Code, Acc).

%% Emit an opcode followed by one unsigned LEB immediate (local/global/func/label indices).
xa_obj_wasm_op_u(Code, X, Acc) ->
    xa_obj_wasm_uleb(X, al_cons(Code, Acc)).

%% Emit an opcode followed by two unsigned LEB immediates (call_indirect, memarg).
xa_obj_wasm_op_uu(Code, X, Y, Acc) ->
    xa_obj_wasm_uleb(Y, xa_obj_wasm_uleb(X, al_cons(Code, Acc))).

%% Emit `i32.const v`.
xa_obj_wasm_i32_const(V, Acc) ->
    xa_obj_wasm_sleb(xa_obj_wasm_norm_i32(V), al_cons(65, Acc)).

%% Emit `i64.const v`.
xa_obj_wasm_i64_const(V, Acc) ->
    xa_obj_wasm_sleb(xa_obj_wasm_norm_i64(V), al_cons(66, Acc)).

%% Emit `f64.const` from a raw 64-bit IEEE bit pattern (any integer; normalized to u64 little-endian).
xa_obj_wasm_f64_const_bits(Bits, Acc) ->
    xa_obj_wasm_le(al_mod(Bits, 18446744073709551616), 8, al_cons(68, Acc)).

%% Emit `f32.const` from a raw 32-bit IEEE bit pattern.
xa_obj_wasm_f32_const_bits(Bits, Acc) ->
    xa_obj_wasm_le(al_mod(Bits, 4294967296), 4, al_cons(67, Acc)).

%% Emit `local.get i`.
xa_obj_wasm_local_get(I, Acc) ->
    xa_obj_wasm_uleb(I, al_cons(32, Acc)).

%% Emit `local.set i`.
xa_obj_wasm_local_set(I, Acc) ->
    xa_obj_wasm_uleb(I, al_cons(33, Acc)).

%% Emit `local.tee i`.
xa_obj_wasm_local_tee(I, Acc) ->
    xa_obj_wasm_uleb(I, al_cons(34, Acc)).

%% Emit `global.get i`.
xa_obj_wasm_global_get(I, Acc) ->
    xa_obj_wasm_uleb(I, al_cons(35, Acc)).

%% Emit `global.set i`.
xa_obj_wasm_global_set(I, Acc) ->
    xa_obj_wasm_uleb(I, al_cons(36, Acc)).

%% Emit `call f`.
xa_obj_wasm_call(F, Acc) ->
    xa_obj_wasm_uleb(F, al_cons(16, Acc)).

%% Emit `return_call f` (tail-call proposal).
xa_obj_wasm_return_call(F, Acc) ->
    xa_obj_wasm_uleb(F, al_cons(18, Acc)).

%% Emit `call_indirect type table0`.
xa_obj_wasm_call_indirect(Ty, Acc) ->
    al_cons(0, xa_obj_wasm_uleb(Ty, al_cons(17, Acc))).

%% Emit `return_call_indirect type table0` (tail-call proposal).
xa_obj_wasm_return_call_indirect(Ty, Acc) ->
    al_cons(0, xa_obj_wasm_uleb(Ty, al_cons(19, Acc))).

%% Emit `br depth`.
xa_obj_wasm_br(D, Acc) ->
    xa_obj_wasm_uleb(D, al_cons(12, Acc)).

%% Emit `br_if depth`.
xa_obj_wasm_br_if(D, Acc) ->
    xa_obj_wasm_uleb(D, al_cons(13, Acc)).

%% Emit `br_table` with a forward list of label depths and a default depth.
xa_obj_wasm_br_table(Depths, Dflt, Acc) ->
    xa_obj_wasm_uleb(
        Dflt,
        xa_obj_wasm_br_table_loop(Depths, xa_obj_wasm_uleb(xa_obj_wasm_len(Depths), al_cons(14, Acc)))
    ).

%% Emit each br_table target depth.
xa_obj_wasm_br_table_loop(Ds, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Acc;
        false -> xa_obj_wasm_br_table_loop(al_cdr(Ds), xa_obj_wasm_uleb(al_car(Ds), Acc))
    end.

%% Emit `block` with a block type byte (64 = void, or a valtype byte).
xa_obj_wasm_block(Bt, Acc) ->
    [Bt | al_cons(2, Acc)].

%% Emit `loop` with a block type byte.
xa_obj_wasm_loop(Bt, Acc) ->
    [Bt | al_cons(3, Acc)].

%% Emit `if` with a block type byte.
xa_obj_wasm_if(Bt, Acc) ->
    [Bt | al_cons(4, Acc)].

%% Emit `else`.
xa_obj_wasm_else(Acc) ->
    al_cons(5, Acc).

%% Emit `end`.
xa_obj_wasm_end(Acc) ->
    al_cons(11, Acc).

%% Emit `return`.
xa_obj_wasm_return(Acc) ->
    al_cons(15, Acc).

%% Emit `unreachable`.
xa_obj_wasm_unreachable(Acc) ->
    al_cons(0, Acc).

%% Emit `drop`.
xa_obj_wasm_drop(Acc) ->
    al_cons(26, Acc).

%% Emit `select` (numeric operands).
xa_obj_wasm_select(Acc) ->
    al_cons(27, Acc).

%% Emit a load/store opcode with memarg (align log2, offset).
xa_obj_wasm_mem(Code, Align, Off, Acc) ->
    xa_obj_wasm_uleb(Off, xa_obj_wasm_uleb(Align, al_cons(Code, Acc))).

%% Emit `memory.size 0`.
xa_obj_wasm_memory_size(Acc) ->
    [0 | al_cons(63, Acc)].

%% Emit `memory.grow 0`.
xa_obj_wasm_memory_grow(Acc) ->
    [0 | al_cons(64, Acc)].

%% Emit a 0xFC-prefixed opcode (saturating truncation and bulk memory) with sub-opcode `sub`.
xa_obj_wasm_fc(Sub, Acc) ->
    xa_obj_wasm_uleb(Sub, al_cons(252, Acc)).

%% Emit `memory.copy 0 0`.
xa_obj_wasm_memory_copy(Acc) ->
    [0 | al_cons(0, xa_obj_wasm_fc(10, Acc))].

%% Emit `memory.fill 0`.
xa_obj_wasm_memory_fill(Acc) ->
    al_cons(0, xa_obj_wasm_fc(11, Acc)).

%% Emit legacy-EH `try` with a block type.
xa_obj_wasm_try(Bt, Acc) ->
    [Bt | al_cons(6, Acc)].

%% Emit legacy-EH `catch tag`.
xa_obj_wasm_catch(Tag, Acc) ->
    xa_obj_wasm_uleb(Tag, al_cons(7, Acc)).

%% Emit legacy-EH `catch_all`.
xa_obj_wasm_catch_all(Acc) ->
    al_cons(25, Acc).

%% Emit legacy-EH `throw tag`.
xa_obj_wasm_throw(Tag, Acc) ->
    xa_obj_wasm_uleb(Tag, al_cons(8, Acc)).

%% Emit legacy-EH `rethrow depth`.
xa_obj_wasm_rethrow(D, Acc) ->
    xa_obj_wasm_uleb(D, al_cons(9, Acc)).

%% Fetch an alist entry value from a module spec, or nil.
xa_obj_wasm_spec_get(Spec, K) ->
    case (Spec =:= nil orelse Spec =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Spec)) =:= K) of
            true -> al_cdr(al_car(Spec));
            false -> xa_obj_wasm_spec_get(al_cdr(Spec), K)
        end
    end.

%% Prepend a vector of valtypes (length-prefixed) onto a reversed accumulator.
xa_obj_wasm_valtypes(Vs, Acc) ->
    xa_obj_wasm_bs(Vs, xa_obj_wasm_uleb(xa_obj_wasm_len(Vs), Acc)).

%% Encode the type section entries.
xa_obj_wasm_enc_types(Ts, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> Acc;
        false ->
            T0 = al_car(Ts),
            xa_obj_wasm_enc_types(
                al_cdr(Ts),
                xa_obj_wasm_valtypes(al_nth(1, T0), xa_obj_wasm_valtypes(al_nth(0, T0), al_cons(96, Acc)))
            )
    end.

%% Encode function import entries.
xa_obj_wasm_enc_imports(Is, Acc) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> Acc;
        false ->
            I0 = al_car(Is),
            xa_obj_wasm_enc_imports(
                al_cdr(Is),
                xa_obj_wasm_uleb(
                    al_nth(2, I0),
                    al_cons(0, xa_obj_wasm_name(al_nth(1, I0), xa_obj_wasm_name(al_nth(0, I0), Acc)))
                )
            )
    end.

%% Encode the function section (type index per defined function).
xa_obj_wasm_enc_funcsec(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false -> xa_obj_wasm_enc_funcsec(al_cdr(Fs), xa_obj_wasm_uleb(al_nth(0, al_car(Fs)), Acc))
    end.

%% Encode resizable limits (min, optional max).
xa_obj_wasm_limits(Mn, Mx, Acc) ->
    case (Mx =:= nil orelse Mx =:= []) of
        true -> xa_obj_wasm_uleb(Mn, al_cons(0, Acc));
        false -> xa_obj_wasm_uleb(Mx, xa_obj_wasm_uleb(Mn, al_cons(1, Acc)))
    end.

%% Encode global entries.
xa_obj_wasm_enc_globals(Gs, Acc) ->
    case (Gs =:= nil orelse Gs =:= []) of
        true -> Acc;
        false ->
            G = al_car(Gs),
            xa_obj_wasm_enc_globals(
                al_cdr(Gs),
                al_cons(11, xa_obj_wasm_bs(
                    al_nth(2, G),
                    [case al_truthy(al_nth(1, G)) of
                        true -> 1;
                        false -> 0
                    end | al_cons(al_nth(0, G), Acc)]
                ))
            )
    end.

%% Reject duplicate names across all export kinds before producing an invalid module.
xa_obj_wasm_check_exports(Es, Seen) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> true;
        false ->
            Name = al_nth(0, al_car(Es)),
            case maps:is_key(Name, Seen) of
                true -> error(("unsupported on wasm32: duplicate export name " ++ Name));
                false -> xa_obj_wasm_check_exports(al_cdr(Es), al_put(Seen, Name, true))
            end
    end.

%% Encode export entries.
xa_obj_wasm_enc_exports(Es, Acc) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Acc;
        false ->
            E = al_car(Es),
            xa_obj_wasm_enc_exports(
                al_cdr(Es),
                xa_obj_wasm_uleb(al_nth(2, E), al_cons(al_nth(1, E), xa_obj_wasm_name(al_nth(0, E), Acc)))
            )
    end.

%% Encode a list of unsigned indices (length-prefixed).
xa_obj_wasm_idx_vec(Xs, Acc) ->
    xa_obj_wasm_idx_loop(Xs, xa_obj_wasm_uleb(xa_obj_wasm_len(Xs), Acc)).

%% Encode each index of an index vector.
xa_obj_wasm_idx_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_obj_wasm_idx_loop(al_cdr(Xs), xa_obj_wasm_uleb(al_car(Xs), Acc))
    end.

%% Encode active element segments for table 0 (flags 0, i32.const offset).
xa_obj_wasm_enc_elems(Es, Acc) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Acc;
        false ->
            E = al_car(Es),
            xa_obj_wasm_enc_elems(
                al_cdr(Es),
                xa_obj_wasm_idx_vec(al_nth(1, E), al_cons(11, xa_obj_wasm_i32_const(al_nth(0, E), al_cons(0, Acc))))
            )
    end.

%% Encode active data segments for memory 0 (flags 0, i32.const offset).
xa_obj_wasm_enc_datas(Ds, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Acc;
        false ->
            D = al_car(Ds),
            Bs = al_nth(1, D),
            xa_obj_wasm_enc_datas(
                al_cdr(Ds),
                xa_obj_wasm_bs(
                    Bs,
                    xa_obj_wasm_uleb(
                        xa_obj_wasm_len(Bs),
                        al_cons(11, xa_obj_wasm_i32_const(al_nth(0, D), al_cons(0, Acc)))
                    )
                )
            )
    end.

%% Compress a list of local valtypes into (count type) runs (reversed run list).
xa_obj_wasm_local_runs(Ls, Cur, Cnt, Acc) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> case (Cnt > 0) of
            true -> al_cons([Cnt, Cur], Acc);
            false -> Acc
        end;
        false -> case ((Cnt > 0) andalso (al_car(Ls) =:= Cur)) of
            true -> xa_obj_wasm_local_runs(al_cdr(Ls), Cur, al_wrap((Cnt + 1)), Acc);
            false -> xa_obj_wasm_local_runs(
                al_cdr(Ls),
                al_car(Ls),
                1,
                case (Cnt > 0) of
                    true -> al_cons([Cnt, Cur], Acc);
                    false -> Acc
                end
            )
        end
    end.

%% Encode local declaration runs (already in forward order).
xa_obj_wasm_enc_local_runs(Rs, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> Acc;
        false ->
            xa_obj_wasm_enc_local_runs(
                al_cdr(Rs),
                al_cons(al_nth(1, al_car(Rs)), xa_obj_wasm_uleb(al_nth(0, al_car(Rs)), Acc))
            )
    end.

%% Encode one function body (locals + instructions + end) as a size-prefixed entry.
xa_obj_wasm_enc_body(F, Acc) ->
    Runs = lists:reverse(xa_obj_wasm_local_runs(al_nth(1, F), 0, 0, nil)),
    Hdr = xa_obj_wasm_enc_local_runs(Runs, xa_obj_wasm_uleb(xa_obj_wasm_len(Runs), nil)),
    Body = al_nth(2, F),
    Sz = al_wrap((al_wrap((xa_obj_wasm_len(Hdr) + xa_obj_wasm_len(Body))) + 1)),
    al_cons(11, xa_obj_wasm_bs(Body, xa_obj_wasm_bs(lists:reverse(Hdr), xa_obj_wasm_uleb(Sz, Acc)))).

%% Encode all function bodies of the code section.
xa_obj_wasm_enc_code(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false -> xa_obj_wasm_enc_code(al_cdr(Fs), xa_obj_wasm_enc_body(al_car(Fs), Acc))
    end.

%% Encode the function-name subsection entries (index, name).
xa_obj_wasm_enc_fnames(Ns, I, Acc) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Acc;
        false ->
            xa_obj_wasm_enc_fnames(
                al_cdr(Ns),
                al_wrap((I + 1)),
                xa_obj_wasm_name(al_car(Ns), xa_obj_wasm_uleb(I, Acc))
            )
    end.

%% Append a section `(id size content)` given its REVERSED content accumulator; skipped when `emit-p` is nil.
xa_obj_wasm_section(Id, ContentRev, EmitP, Acc) ->
    case (not al_truthy(EmitP)) of
        true -> Acc;
        false ->
            xa_obj_wasm_bs(
                lists:reverse(ContentRev),
                xa_obj_wasm_uleb(xa_obj_wasm_len(ContentRev), al_cons(Id, Acc))
            )
    end.

%% Encode a module spec alist into the forward byte list of a binary .wasm module.
xa_obj_wasm_emit(Spec) ->
    Types = xa_obj_wasm_spec_get(Spec, types),
    Imports = xa_obj_wasm_spec_get(Spec, imports),
    Funcs = xa_obj_wasm_spec_get(Spec, funcs),
    Table = xa_obj_wasm_spec_get(Spec, table),
    Memory = xa_obj_wasm_spec_get(Spec, memory),
    Tags = xa_obj_wasm_spec_get(Spec, tags),
    Globals = xa_obj_wasm_spec_get(Spec, globals),
    Exports = xa_obj_wasm_spec_get(Spec, exports),
    _ = xa_obj_wasm_check_exports(Exports, #{}),
    Start = xa_obj_wasm_spec_get(Spec, start),
    Elems = xa_obj_wasm_spec_get(Spec, elems),
    Datas = xa_obj_wasm_spec_get(Spec, datas),
    Names = xa_obj_wasm_spec_get(Spec, names),
    Customs = xa_obj_wasm_spec_get(Spec, customs),
    A0 = xa_obj_wasm_bs([0, 97, 115, 109, 1, 0, 0, 0], nil),
    A1 = xa_obj_wasm_section(
        1,
        xa_obj_wasm_enc_types(Types, xa_obj_wasm_uleb(xa_obj_wasm_len(Types), nil)),
        (not (Types =:= nil orelse Types =:= [])),
        A0
    ),
    A2 = xa_obj_wasm_section(
        2,
        xa_obj_wasm_enc_imports(Imports, xa_obj_wasm_uleb(xa_obj_wasm_len(Imports), nil)),
        (not (Imports =:= nil orelse Imports =:= [])),
        A1
    ),
    A3 = xa_obj_wasm_section(
        3,
        xa_obj_wasm_enc_funcsec(Funcs, xa_obj_wasm_uleb(xa_obj_wasm_len(Funcs), nil)),
        (not (Funcs =:= nil orelse Funcs =:= [])),
        A2
    ),
    A4 = xa_obj_wasm_section(
        4,
        case (Table =:= nil orelse Table =:= []) of
            true -> nil;
            false -> xa_obj_wasm_limits(al_nth(0, Table), al_nth(1, Table), [112, 1])
        end,
        (not (Table =:= nil orelse Table =:= [])),
        A3
    ),
    A5 = xa_obj_wasm_section(
        5,
        case (Memory =:= nil orelse Memory =:= []) of
            true -> nil;
            false -> xa_obj_wasm_limits(al_nth(0, Memory), al_nth(1, Memory), [1])
        end,
        (not (Memory =:= nil orelse Memory =:= [])),
        A4
    ),
    A5t = xa_obj_wasm_section(
        13,
        xa_obj_wasm_enc_tags(Tags, xa_obj_wasm_uleb(xa_obj_wasm_len(Tags), nil)),
        (not (Tags =:= nil orelse Tags =:= [])),
        A5
    ),
    A6 = xa_obj_wasm_section(
        6,
        xa_obj_wasm_enc_globals(Globals, xa_obj_wasm_uleb(xa_obj_wasm_len(Globals), nil)),
        (not (Globals =:= nil orelse Globals =:= [])),
        A5t
    ),
    A7 = xa_obj_wasm_section(
        7,
        xa_obj_wasm_enc_exports(Exports, xa_obj_wasm_uleb(xa_obj_wasm_len(Exports), nil)),
        (not (Exports =:= nil orelse Exports =:= [])),
        A6
    ),
    A8 = xa_obj_wasm_section(
        8,
        case (Start =:= nil orelse Start =:= []) of
            true -> nil;
            false -> xa_obj_wasm_uleb(Start, nil)
        end,
        (not (Start =:= nil orelse Start =:= [])),
        A7
    ),
    A9 = xa_obj_wasm_section(
        9,
        xa_obj_wasm_enc_elems(Elems, xa_obj_wasm_uleb(xa_obj_wasm_len(Elems), nil)),
        (not (Elems =:= nil orelse Elems =:= [])),
        A8
    ),
    A10 = xa_obj_wasm_section(
        10,
        xa_obj_wasm_enc_code(Funcs, xa_obj_wasm_uleb(xa_obj_wasm_len(Funcs), nil)),
        (not (Funcs =:= nil orelse Funcs =:= [])),
        A9
    ),
    A11 = xa_obj_wasm_section(
        11,
        xa_obj_wasm_enc_datas(Datas, xa_obj_wasm_uleb(xa_obj_wasm_len(Datas), nil)),
        (not (Datas =:= nil orelse Datas =:= [])),
        A10
    ),
    _Th1 = case (Names =:= nil orelse Names =:= []) of
        true -> A11;
        false ->
            Sub = xa_obj_wasm_enc_fnames(Names, 0, xa_obj_wasm_uleb(xa_obj_wasm_len(Names), nil)),
            Sub1 = xa_obj_wasm_bs(lists:reverse(Sub), xa_obj_wasm_uleb(xa_obj_wasm_len(Sub), [1])),
            Content = xa_obj_wasm_name("name", nil),
            xa_obj_wasm_section(0, xa_obj_wasm_bs(lists:reverse(Sub1), Content), true, A11)
    end,
    _Th2 = xa_obj_wasm_enc_customs(Customs, _Th1),
    lists:reverse(_Th2).

%% Append custom sections (name, raw string payload).
xa_obj_wasm_enc_customs(Cs, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Acc;
        false ->
            C = al_car(Cs),
            xa_obj_wasm_enc_customs(
                al_cdr(Cs),
                xa_obj_wasm_section(
                    0,
                    xa_obj_wasm_str_bytes(al_nth(1, C), 0, al_len(al_nth(1, C)), xa_obj_wasm_name(al_nth(0, C), nil)),
                    true,
                    Acc
                )
            )
    end.

%% Encode exception tag entries (attribute 0 = exception, function type index).
xa_obj_wasm_enc_tags(Ts, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> Acc;
        false -> xa_obj_wasm_enc_tags(al_cdr(Ts), xa_obj_wasm_uleb(al_car(Ts), al_cons(0, Acc)))
    end.

%% Build a small module exercising every section and the tail-call, br_table, memory and EH encoders.
xa_obj_wasm_selftest_spec() ->
    I64 = xa_obj_wasm_i64(),
    I32 = xa_obj_wasm_i32(),
    B0 = begin
        _Th1 = nil,
        _Th2 = xa_obj_wasm_i64_const(0, _Th1),
        _Th3 = xa_obj_wasm_local_set(1, _Th2),
        _Th4 = xa_obj_wasm_block(64, _Th3),
        _Th5 = xa_obj_wasm_loop(64, _Th4),
        _Th6 = xa_obj_wasm_local_get(0, _Th5),
        _Th7 = xa_obj_wasm_op(80, _Th6),
        _Th8 = xa_obj_wasm_br_if(1, _Th7),
        _Th9 = xa_obj_wasm_block(64, _Th8),
        _Th10 = xa_obj_wasm_i32_const(0, _Th9),
        _Th11 = xa_obj_wasm_br_table([0, 0], 0, _Th10),
        _Th12 = xa_obj_wasm_end(_Th11),
        _Th13 = xa_obj_wasm_local_get(1, _Th12),
        _Th14 = xa_obj_wasm_local_get(0, _Th13),
        _Th15 = xa_obj_wasm_op(124, _Th14),
        _Th16 = xa_obj_wasm_local_set(1, _Th15),
        _Th17 = xa_obj_wasm_local_get(0, _Th16),
        _Th18 = xa_obj_wasm_i64_const(1, _Th17),
        _Th19 = xa_obj_wasm_op(125, _Th18),
        _Th20 = xa_obj_wasm_local_set(0, _Th19),
        _Th21 = xa_obj_wasm_br(0, _Th20),
        _Th22 = xa_obj_wasm_end(_Th21),
        _Th23 = xa_obj_wasm_end(_Th22),
        _Th24 = xa_obj_wasm_local_get(1, _Th23),
        xa_obj_wasm_return_call(2, _Th24)
    end,
    B1 = begin
        _Th1_1 = nil,
        _Th2_1 = xa_obj_wasm_i32_const(4096, _Th1_1),
        _Th3_1 = xa_obj_wasm_local_get(0, _Th2_1),
        _Th4_1 = xa_obj_wasm_mem(55, 3, 0, _Th3_1),
        _Th5_1 = xa_obj_wasm_i32_const(4096, _Th4_1),
        _Th6_1 = xa_obj_wasm_mem(41, 3, 0, _Th5_1),
        _Th7_1 = xa_obj_wasm_memory_size(_Th6_1),
        xa_obj_wasm_drop(_Th7_1)
    end,
    B2 = begin
        _Th1_2 = nil,
        _Th2_2 = xa_obj_wasm_try(64, _Th1_2),
        _Th3_2 = xa_obj_wasm_throw(0, _Th2_2),
        _Th4_2 = xa_obj_wasm_catch(0, _Th3_2),
        _Th5_2 = xa_obj_wasm_end(_Th4_2),
        _Th6_2 = xa_obj_wasm_i64_const(-7046029254386353131, _Th5_2),
        _Th7_2 = xa_obj_wasm_drop(_Th6_2),
        _Th8_1 = xa_obj_wasm_i64_const(5, _Th7_2),
        _Th9_1 = xa_obj_wasm_i32_const(0, _Th8_1),
        xa_obj_wasm_return_call_indirect(0, _Th9_1)
    end,
    B3 = begin
        _Th1_3 = nil,
        _Th2_3 = xa_obj_wasm_call(0, _Th1_3),
        _Th3_3 = xa_obj_wasm_i64_const(9223372036854775808, _Th2_3),
        _Th4_3 = xa_obj_wasm_op(133, _Th3_3),
        _Th5_3 = xa_obj_wasm_global_set(0, _Th4_3),
        _Th6_3 = xa_obj_wasm_i32_const(1, _Th5_3),
        _Th7_3 = xa_obj_wasm_memory_grow(_Th6_3),
        xa_obj_wasm_drop(_Th7_3)
    end,
    [
        [types | [[[I64], [I64]], [nil, [I64]], [nil, nil]]],
        [imports | [["fixture", "init", 1]]],
        [funcs | [
            [0, [I64], lists:reverse(B0)],
            [0, nil, lists:reverse(B1)],
            [1, nil, lists:reverse(B2)],
            [2, nil, lists:reverse(B3)]
        ]],
        [table | [1, 1]],
        [memory | [1, 16]],
        [tags | [2]],
        [globals | [[I64, true, lists:reverse(xa_obj_wasm_i64_const(0, nil))]]],
        [exports | [["sum", 0, 1], ["eh", 0, 3], ["memory", 2, 0], ["g0", 3, 0]]],
        al_cons(start, 4),
        [elems | [[0, [2]]]],
        [datas | [[8192, [104, 105]]]],
        [names | ["fixture_init", "sum", "mem_rt", "eh", "fixture_start"]],
        [customs | [["alien.fixture", "encoder"]]]
    ].

%% Encode the self-test module (validated live by tests/multi_target/wasm32_e2e_test.aln under node/bun).
xa_obj_wasm_selftest_bytes() ->
    xa_obj_wasm_emit(xa_obj_wasm_selftest_spec()).

%% CLI entry (`alien-compiler --call xa-obj-wasm-selftest-cli -- <out.wasm>`) writing the encoder self-test module.
% !caps: (!io !fs)
xa_obj_wasm_selftest_cli() ->
    Av = xa_obj_cli_after_dd(sys_argv()),
    Out = case (is_list(Av) andalso Av =/= []) of
        true -> al_car(Av);
        false -> "selftest.wasm"
    end,
    xa_obj_write_file(Out, xa_obj_wasm_selftest_bytes()),
    0.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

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

