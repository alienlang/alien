% [Alien pure view (erlang) | 19 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_word_builtin_info/1, xa_word_push_p/1, xa_word_pure2_p/1, xa_word_rt_fix_p/1, xa_word_rt_nogc_p/1, xa_word_rt_arity2_p/1, xa_word_push_rt_width/1, xa_word_load_rt_kind/1, xa_air_h2l_word_p/7, xa_air_h2l_word_emit/10, xa_air_h2l_word_emit_mulhi/8, xa_air_h2l_word_guard/5, xa_air_h2l_word_push_store/5, xa_air_h2l_word_emit_push/5, xa_air_h2l_word_span/1, xa_air_h2l_word_mem/1, xa_air_h2l_word_value/4, xa_air_h2l_word_str_guards/7, xa_air_h2l_emit_str_word/10]).

%% Builtin table partition for the word builtins, consulted by xa-builtin-info-b, -fx and -st after their own
%% entries: `(arity direct-rt-label closure-rt-label)`, or nil for any other name.
xa_word_builtin_info(Name) ->
    case (Name =:= "bytes-u16-at") of
        true -> [2, "rt_b_bytes_u16_at", "rt_clo_bytes_u16_at"];
        false -> case (Name =:= "bytes-u56-at") of
            true -> [2, "rt_b_bytes_u56_at", "rt_clo_bytes_u56_at"];
            false -> case (Name =:= "bytes-u16be-at") of
                true -> [2, "rt_b_bytes_u16be_at", "rt_clo_bytes_u16be_at"];
                false -> case (Name =:= "bytes-u32be-at") of
                    true -> [2, "rt_b_bytes_u32be_at", "rt_clo_bytes_u32be_at"];
                    false -> case (Name =:= "fxmulhi") of
                        true -> [2, "rt_b_fxmulhi", "rt_clo_fxmulhi"];
                        false -> case (Name =:= "strbuf-push-u16!") of
                            true -> [2, "rt_b_strbuf_push_u16", "rt_clo_strbuf_push_u16"];
                            false -> case (Name =:= "strbuf-push-u32!") of
                                true -> [2, "rt_b_strbuf_push_u32", "rt_clo_strbuf_push_u32"];
                                false -> case (Name =:= "strbuf-push-u56!") of
                                    true -> [2, "rt_b_strbuf_push_u56", "rt_clo_strbuf_push_u56"];
                                    false -> case (Name =:= "strbuf-push-u64!") of
                                        true -> [2, "rt_b_strbuf_push_u64", "rt_clo_strbuf_push_u64"];
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% The strbuf integer appends: two arguments, builder first, returning the builder (an affine update for FBIP).
xa_word_push_p(Hn) ->
    xa_str_in(Hn, "strbuf-push-u16!", "strbuf-push-u32!", "strbuf-push-u56!", "strbuf-push-u64!").

%% Pure two-argument word builtins (the existing `bytes-u32-at` included) that never allocate and always return a
%% fixnum (static type `i64`).
xa_word_pure2_p(Hn) ->
    xa_str_in(
        Hn,
        "bytes-u16-at",
        "bytes-u32-at",
        "bytes-u56-at",
        "bytes-u16be-at",
        "bytes-u32be-at",
        "fxmulhi"
    ).

%% Runtime labels of the pure word builtins: they return a fixnum, never allocate and never reach a safepoint.
xa_word_rt_fix_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_b_bytes_u16_at",
        "rt_b_bytes_u32_at",
        "rt_b_bytes_u56_at",
        "rt_b_bytes_u16be_at",
        "rt_b_bytes_u32be_at",
        "rt_b_fxmulhi"
    ).

%% Runtime calls the word lowering emits that never allocate or reach a safepoint: the pure word builtins and the
%% in-place writability probe of the inline appends (both backend kits omit their GC frame bookkeeping).
xa_word_rt_nogc_p(Rtn) ->
    case xa_word_rt_fix_p(Rtn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (Rtn =:= "rt_w1d_strbuf_writable")
    end.

%% Runtime labels of the word builtins and their affine appends, all of fixed arity two (AArch64 ABI descriptor).
xa_word_rt_arity2_p(Rtn) ->
    case xa_word_rt_fix_p(Rtn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (xa_word_push_rt_width(Rtn) > 0)
    end.

%% Byte width of an append routine (`rt_b_` or `rt_fbip_strbuf_push_uN`), or 0 for any other label.
xa_word_push_rt_width(Rtn) ->
    case al_truthy(xa_str_in(Rtn, "rt_b_strbuf_push_u16", "rt_fbip_strbuf_push_u16")) of
        true -> 2;
        false -> case al_truthy(xa_str_in(Rtn, "rt_b_strbuf_push_u32", "rt_fbip_strbuf_push_u32")) of
            true -> 4;
            false -> case al_truthy(xa_str_in(Rtn, "rt_b_strbuf_push_u56", "rt_fbip_strbuf_push_u56")) of
                true -> 7;
                false -> case al_truthy(xa_str_in(Rtn, "rt_b_strbuf_push_u64", "rt_fbip_strbuf_push_u64")) of
                    true -> 8;
                    false -> 0
                end
            end
        end
    end.

%% Load kind of a string word read routine for xa-air-h2l-emit-str-word, or nil for any other label.
xa_word_load_rt_kind(Rtn) ->
    case (Rtn =:= "rt_b_bytes_u32_at") of
        true -> "i32";
        false -> case (Rtn =:= "rt_b_bytes_u16_at") of
            true -> "i16";
            false -> case (Rtn =:= "rt_b_bytes_u56_at") of
                true -> "u56";
                false -> case (Rtn =:= "rt_b_bytes_u16be_at") of
                    true -> "be16";
                    false -> case (Rtn =:= "rt_b_bytes_u32be_at") of
                        true -> "be32";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Selects the word builtin `call.rt` sites lowered inline by xa-air-h2l-word-emit: a word load on a proven string,
%% an affine append (`rt_fbip_strbuf_push_uN`) and `fxmulhi`, each with two tagged `val` arguments.
xa_air_h2l_word_p(Cname, Args, OrigArgs, Ak1, Kmap, Valtbl, Dst) ->
    case (xa_list_len(Args) =:= 3) of
        true ->
            case (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") of
                true ->
                    case (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val") of
                        true ->
                            case (not al_null(xa_word_load_rt_kind(Cname))) of
                                true -> xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "string");
                                false -> case (Cname =:= "rt_b_fxmulhi") of
                                    true -> (not (Dst =:= nil orelse Dst =:= []));
                                    false -> case (xa_word_push_rt_width(Cname) > 0) of
                                        true -> case al_truthy(string_eq_at(Cname, 0, "rt_fbip_")) of
                                            true ->
                                                ((not (Dst =:= nil orelse Dst =:= [])) andalso (xa_air_v_op_tag(al_nth(1, Args)) =:= var));
                                            false -> nil
                                        end;
                                        false -> nil
                                    end
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Lowers a call accepted by xa-air-h2l-word-p. A constant or proven-fixnum operand drops its tag check.
xa_air_h2l_word_emit(Cname, Args, OrigArgs, Ak1, Ak2, Kmap, Valtbl, Blocks, Dst, St) ->
    A1 = al_nth(1, Args),
    A2 = al_nth(2, Args),
    C2 = xa_air_h2l_const_fixnum(A2, Valtbl, Blocks),
    Kf2 = case (Ak2 =:= "fix") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_air_h2l_op_is_kind_p(A2, Kmap, "fix") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_air_h2l_op_known_fix_p(A2, Valtbl, Blocks)
            end
    end,
    Lk = xa_word_load_rt_kind(Cname),
    case (not (Lk =:= nil orelse Lk =:= [])) of
        true -> Ck = xa_air_h2l_const_nonneg_idx(A2, nil, C2, 268435450),
        xa_air_h2l_emit_str_word(A1, A2, nil, true, Kf2, Ck, Lk, Cname, Dst, St);
        false -> case (Cname =:= "rt_b_fxmulhi") of
            true -> C1 = xa_air_h2l_const_fixnum(A1, Valtbl, Blocks),
            xa_air_h2l_word_emit_mulhi(
                A1,
                A2,
                case (not (C1 =:= nil orelse C1 =:= [])) of
                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                    _ ->
                        xa_air_h2l_arg_fix_p(1, Ak1, OrigArgs, Args, Kmap, Valtbl, Blocks)
                end,
                case (not (C2 =:= nil orelse C2 =:= [])) of
                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                    _ ->
                        Kf2
                end,
                C1,
                C2,
                Dst,
                St
            );
            false -> xa_air_h2l_word_emit_push(Args, xa_word_push_rt_width(Cname), Kf2, Dst, St)
        end
    end.

%% `fxmulhi`: the signed high word of the tagged product is floor(a * b / 2^58); doubling it and clearing the low
%% three bits gives the tagged floor(a * b / 2^60), wrapping only for a = b = -2^60. The final `and -8` (not the
%% equal `(H & -4) << 1`) lets alien-ir-verify prove a tagged fixnum live across safepoints. Non-fixnums trap.
xa_air_h2l_word_emit_mulhi(AOp, BOp, AFix, BFix, AConst, BConst, Dst, St) ->
    Gr = xa_air_h2l_guard_fx2(AOp, BOp, AFix, BFix, AConst, BConst, St),
    Hr = xa_air_h2l_emit_fresh("i64", "l.mulh", [al_nth(0, Gr), al_nth(1, Gr)], al_nth(2, Gr)),
    Sr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Hr)], ['imm-i', 1]], al_cdr(Hr)),
    Mr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Sr)], ['imm-i', -8]], al_cdr(Sr)),
    xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Mr)]], [["tag0", true]], al_cdr(Mr)).

%% Continue in a fresh block when the `b1` comparison `cmp` holds, else branch to `fail`.
xa_air_h2l_word_guard(Cmp, Args, Fail, Src, St) ->
    Test = xa_air_h2l_emit_fresh("b1", Cmp, Args, St),
    Next = xa_air_h2l_fresh_blk(al_cdr(Test)),
    _Th1 = al_cdr(Next),
    _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Test), al_car(Next), nil, Fail, nil, Src), _Th1),
    xa_air_h2l_open_blk(al_car(Next), nil, nil, _Th2).

%% Store the low `k` bytes of raw word `raw` at the builder's length `n`: one exact-width store for 2, 4 or 8 bytes,
%% one 8-byte store for 7 (the guard reserved 8 bytes; the extra byte lies past the new length and is never read).
xa_air_h2l_word_push_store(SbOp, NOp, RawOp, K, St) ->
    Sty = case (K =:= 2) of
        true -> "i16";
        false -> case (K =:= 4) of
            true -> "i32";
            false -> "i64"
        end
    end,
    Vr = case (Sty =:= "i64") of
        true -> al_cons(RawOp, St);
        false ->
            Tr = xa_air_h2l_emit_fresh(Sty, "l.trunc", [['imm-type', Sty], RawOp], St),
            al_cons([var, al_car(Tr)], al_cdr(Tr))
    end,
    xa_air_h2l_emit_facts(
        nil,
        "l.storex",
        [['imm-type', Sty], SbOp, NOp, ['imm-i', 1], ['imm-i', 19], al_car(Vr)],
        nil,
        nil,
        al_cdr(Vr)
    ).

%% Inline an affine strbuf integer append into a writable builder with room for the store (rt_w1d_strbuf_writable:
%% the nursery or current arena, or old space outside arenas, so large builders stay inline): length and capacity
%% loads, the store and a length bump. Sandbox mode 2, a non-builder, a frozen or short builder and a non-fixnum
%% value (BigInts included) branch to the cold `rt_fbip_strbuf_push_uN` routine, which owns those cases.
xa_air_h2l_word_emit_push(Args, K, Kf, Dst, St) ->
    SbOp = al_nth(1, Args),
    XOp = al_nth(2, Args),
    Src = xa_air_h2l_st_src(St),
    Slow = xa_air_h2l_fresh_blk(St),
    Fail = al_car(Slow),
    Join = xa_air_h2l_fresh_blk(al_cdr(Slow)),
    Sbm = xa_air_h2l_emit_fresh(
        "i64",
        "l.tc.load",
        [['imm-type', "i64"], ['imm-sym', "sandbox"]],
        al_cdr(Join)
    ),
    S0 = xa_air_h2l_word_guard("l.ne", [[var, al_car(Sbm)], ['imm-i', 2]], Fail, Src, al_cdr(Sbm)),
    S1 = xa_air_h2l_emit_subtag_guard(SbOp, 208, Fail, Src, S0),
    S2 = case al_truthy(Kf) of
        true -> S1;
        false -> xa_air_h2l_emit_fix_guard(XOp, Fail, Src, S1)
    end,
    Owner = xa_air_h2l_emit_fresh("i64", "call.rt", [['imm-sym', "rt_w1d_strbuf_writable"], SbOp], S2),
    S3 = xa_air_h2l_word_guard("l.ne", [[var, al_car(Owner)], ['imm-i', 0]], Fail, Src, al_cdr(Owner)),
    Nr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SbOp, ['imm-i', 3]], S3),
    Capr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SbOp, ['imm-i', 11]], al_cdr(Nr)),
    Endr = xa_air_h2l_emit_fresh(
        "i64",
        "l.add",
        [
            [var, al_car(Nr)],
            [
                'imm-i',
                case (K =:= 7) of
                    true -> 8;
                    false -> K
                end
            ]
        ],
        al_cdr(Capr)
    ),
    S4 = xa_air_h2l_word_guard("l.ule", [[var, al_car(Endr)], [var, al_car(Capr)]], Fail, Src, al_cdr(Endr)),
    Xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], S4),
    Raw = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Xw)], ['imm-i', 3]], al_cdr(Xw)),
    S5 = xa_air_h2l_word_push_store(SbOp, [var, al_car(Nr)], [var, al_car(Raw)], K, al_cdr(Raw)),
    N1 = xa_air_h2l_emit_fresh("i64", "l.add", [[var, al_car(Nr)], ['imm-i', K]], S5),
    S6 = xa_air_h2l_emit_facts(
        nil,
        "l.store",
        [['imm-type', "i64"], SbOp, ['imm-i', 3], [var, al_car(N1)]],
        nil,
        nil,
        al_cdr(N1)
    ),
    S7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Join), [xa_air_v_op_arg1(SbOp)], Src), S6),
    S8 = xa_air_h2l_open_blk(Fail, nil, ["cold"], S7),
    Ret = xa_air_h2l_emit_fresh("val", "call.rt", Args, S8),
    S9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Join), [al_car(Ret)], Src), al_cdr(Ret)),
    xa_air_h2l_open_blk(al_car(Join), [[Dst, "val", nil]], nil, S9).

%% Bytes spanned by a string word load kind (see xa-air-h2l-emit-str-word).
xa_air_h2l_word_span(Ty) ->
    case (Ty =:= "i8") of
        true -> 1;
        false -> case al_truthy(xa_str_in(Ty, "i16", "be16")) of
            true -> 2;
            false -> case (Ty =:= "u56") of
                true -> 7;
                false -> 4
            end
        end
    end.

%% `(memory-type . payload-displacement)` of a string word load kind. The payload starts at +14 from the tagged
%% pointer; `be16` reads the 32-bit word ending at offset + 2 and `u56` the 64-bit word ending at offset + 7, so
%% neither touches a byte past the string (both stay inside the length word at offset 0).
xa_air_h2l_word_mem(Ty) ->
    case (Ty =:= "u56") of
        true -> al_cons("i64", 13);
        false -> case (Ty =:= "be16") of
            true -> al_cons("i32", 12);
            false -> case (Ty =:= "be32") of
                true -> al_cons("i32", 14);
                false -> al_cons(Ty, 14)
            end
        end
    end.

%% Turn the loaded `mty` word `wv` into the zero-extended unsigned value of load kind `ty`: `(var . state)`.
xa_air_h2l_word_value(Ty, Mty, Wv, St) ->
    case (Ty =:= "u56") of
        true -> xa_air_h2l_emit_fresh("i64", "l.shr", [[var, Wv], ['imm-i', 8]], St);
        false -> case al_truthy(xa_str_in(Ty, "be16", "be32")) of
            true -> Sw = xa_air_h2l_emit_fresh(Mty, "l.bswap", [[var, Wv]], St),
            Zr = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(Sw)]], al_cdr(Sw)),
            case (Ty =:= "be32") of
                true -> Zr;
                false -> xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Zr)], ['imm-i', 65535]], al_cdr(Zr))
            end;
            false -> xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, Wv]], St)
        end
    end.

%% Emit the string tag and fixnum index checks of a word load (each skipped when proven) and return the state
%% positioned in the block where both passed; a failed check branches to `sblk`.
xa_air_h2l_word_str_guards(SOp, IdxOp, KnownStr, IdxKnown, Sblk, Src, St1) ->
    case (al_truthy(KnownStr) andalso al_truthy(IdxKnown)) of
        true -> St1;
        false -> case al_truthy(KnownStr) of
            true -> Brl = xa_air_h2l_fresh_blk(St1),
            Lblk = al_car(Brl),
            Wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], al_cdr(Brl)),
            Itr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wir)], ['imm-i', 7]], al_cdr(Wir)),
            Ifr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Itr)], ['imm-i', 0]], al_cdr(Itr)),
            S0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ifr), Lblk, nil, Sblk, nil, Src), al_cdr(Ifr)),
            xa_air_h2l_open_blk(Lblk, nil, nil, S0);
            false -> Brl_1 = xa_air_h2l_fresh_blk(St1),
            Lblk_1 = al_car(Brl_1),
            Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [SOp], al_cdr(Brl_1)),
            Tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
            I2r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 2]], al_cdr(Tgr)),
            S0_1 = case al_truthy(IdxKnown) of
                true -> xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I2r), Lblk_1, nil, Sblk, nil, Src), al_cdr(I2r));
                false ->
                    Brix = xa_air_h2l_fresh_blk(al_cdr(I2r)),
                    Ixblk = al_car(Brix),
                    S0a = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I2r), Ixblk, nil, Sblk, nil, Src), al_cdr(Brix)),
                    S0b = xa_air_h2l_open_blk(Ixblk, nil, nil, S0a),
                    Wir_1 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], S0b),
                    Itr_1 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wir_1)], ['imm-i', 7]], al_cdr(Wir_1)),
                    Ifr_1 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Itr_1)], ['imm-i', 0]], al_cdr(Itr_1)),
                    xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ifr_1), Lblk_1, nil, Sblk, nil, Src), al_cdr(Ifr_1))
            end,
            xa_air_h2l_open_blk(Lblk_1, nil, nil, S0_1)
        end
    end.

%% Checked inline string read shared by `byte`/`char-code-at` (`ty` "i8") and the word loads ("i16", "i32", "u56",
%% "be16", "be32"): tag and index guards, an unsigned bounds check on the first and last byte (adding span - 1 to an
%% index below the length cannot wrap), one load and the fixnum result. Failures call `rtn` (cold) for the error.
xa_air_h2l_emit_str_word(SOp, IdxOp, IsI64Idx, KnownStr, KnownFixIdx, ConstK, Ty, Rtn, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    HasConstK = (not (ConstK =:= nil orelse ConstK =:= [])),
    Span = xa_air_h2l_word_span(Ty),
    Mem = xa_air_h2l_word_mem(Ty),
    Brf = xa_air_h2l_fresh_blk(St),
    Fblk = al_car(Brf),
    Brs = xa_air_h2l_fresh_blk(al_cdr(Brf)),
    Sblk = al_car(Brs),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
    Jblk = al_car(Brj),
    St4 = xa_air_h2l_word_str_guards(
        SOp,
        IdxOp,
        KnownStr,
        case IsI64Idx of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case KnownFixIdx of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> HasConstK end
        end,
        Sblk,
        Src,
        al_cdr(Brj)
    ),
    Uir = case al_truthy(HasConstK) of
        true -> al_cons(['imm-i', ConstK], St4);
        false -> case al_truthy(IsI64Idx) of
            true -> al_cons(IdxOp, St4);
            false -> Wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], St4),
            Sr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wir)], ['imm-i', 3]], al_cdr(Wir)),
            al_cons([var, al_car(Sr)], al_cdr(Sr))
        end
    end,
    UiOp = al_car(Uir),
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SOp, ['imm-i', 6]], al_cdr(Uir)),
    Bndr = case (Span =:= 1) of
        true -> xa_air_h2l_emit_fresh("b1", "l.ult", [UiOp, [var, al_car(Lr)]], al_cdr(Lr));
        false ->
            First = xa_air_h2l_emit_fresh("b1", "l.ult", [UiOp, [var, al_car(Lr)]], al_cdr(Lr)),
            More = xa_air_h2l_fresh_blk(al_cdr(First)),
            Sb = begin
                _Th1 = al_cdr(More),
                _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(First), al_car(More), nil, Sblk, nil, Src), _Th1),
                xa_air_h2l_open_blk(al_car(More), nil, nil, _Th2)
            end,
            Last = xa_air_h2l_emit_fresh("i64", "l.add", [UiOp, ['imm-i', al_wrap((Span - 1))]], Sb),
            xa_air_h2l_emit_fresh("b1", "l.ult", [[var, al_car(Last)], [var, al_car(Lr)]], al_cdr(Last))
    end,
    St6 = begin
        _Th1_1 = al_cdr(Bndr),
        _Th2_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Bndr), Fblk, nil, Sblk, nil, Src), _Th1_1),
        xa_air_h2l_open_blk(Fblk, nil, nil, _Th2_1)
    end,
    B8r = case al_truthy(HasConstK) of
        true ->
            xa_air_h2l_emit_fresh(
                al_car(Mem),
                "l.load",
                [['imm-type', al_car(Mem)], SOp, ['imm-i', (al_cdr(Mem) + ConstK)]],
                St6
            );
        false ->
            xa_air_h2l_emit_fresh(
                al_car(Mem),
                "l.loadx",
                [['imm-type', al_car(Mem)], SOp, UiOp, ['imm-i', 1], ['imm-i', al_cdr(Mem)]],
                St6
            )
    end,
    Zr = xa_air_h2l_word_value(Ty, al_car(Mem), al_car(B8r), al_cdr(B8r)),
    Shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Zr)], ['imm-i', 3]], al_cdr(Zr)),
    Fwr = xa_air_h2l_emit_fresh_attrs(
        "val",
        "l.fix.word",
        [[var, al_car(Shr)]],
        [["tag0", true]],
        al_cdr(Shr)
    ),
    St7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr)], Src), al_cdr(Fwr)),
    St8 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St7),
    Boxr = case al_truthy(IsI64Idx) of
        true -> xa_air_h2l_box_i64_idx(IdxOp, St8);
        false -> al_cons(IdxOp, St8)
    end,
    Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', Rtn], SOp, al_car(Boxr)], al_cdr(Boxr)),
    St9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr)),
    xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St9).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

