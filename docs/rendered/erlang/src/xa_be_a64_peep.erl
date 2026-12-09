% [Alien pure view (erlang) | 56 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_a64_fmov_imm8/1, xa_be_a64_imm_f_bits/1, xa_be_a64_emit_f64_bits_fpr/4, xa_be_a64_load_const_fpr/5, xa_be_a64_f64_imm_to_fpr_p/2, xa_be_a64_emit_f64_imm_to_fpr/3, xa_be_a64_rt_nhr_p/1, xa_be_a64_nhr_l_op_ok_p/1, xa_be_a64_nhr_call_deps/4, xa_be_a64_nhr_inst_deps/4, xa_be_a64_nhr_blk_deps/4, xa_be_a64_nhr_fn_deps/1, xa_be_a64_nhr_init/3, xa_be_a64_compute_nhr_fns/1, xa_be_a64_nhr_all_self_p/2, xa_be_a64_fn_local_nhr_p/1, xa_be_a64_nhr_resolve/4, xa_be_a64_user_nhr_fns/2, xa_be_a64_par_tasks_add_nhr/4, xa_be_a64_nhr_demote_call/5, xa_be_a64_peep_cset_neutral_p/2, xa_be_a64_peep_cset_sink_scan/4, xa_be_a64_peep_pre_loop/2, xa_be_a64_peep_has_op_p/2, xa_be_a64_peep_pre/1, xa_be_a64_peep_frame_base_p/1, xa_be_a64_peep_st_ld_rep/2, xa_be_a64_peep_dead_mov_p/2, xa_be_a64_peep_cmp0_br/4, xa_be_a64_peep_post_loop/3, xa_be_a64_peep_has_cmp0_br_p/1, xa_be_a64_peep_has_mov_st_p/1, xa_be_a64_peep_post/1, xa_be_a64_peep_fold_csel_op/2, xa_be_a64_elide_pure_leaf_frame/5, xa_be_a64_nhr_st_src/0, xa_be_a64_nhr_selftest/0, xa_be_a64_nhr_st_find/2, xa_be_a64_fconst_selftest/0, xa_be_a64_post_peep_selftest/0, xa_be_a64_p9_peep_selftest/0, xa_be_a64_hoist_loop_consts/1]).

%% Encode an f64 bit pattern as the 8-bit VFP immediate of `fmov Dd, #imm`, or return -1 when it is not representable
%% (the low 48 bits must be zero and the exponent must be `!b:bbbbbbbb:cd`).
xa_be_a64_fmov_imm8(Bits) ->
    Cs = xa_be_a64_u64_chunks(Bits),
    W3 = al_nth(3, Cs),
    case (not ((al_nth(0, Cs) =:= 0) andalso (al_nth(1, Cs) =:= 0) andalso (al_nth(2, Cs) =:= 0))) of
        true -> -1;
        false ->
            B = ((W3 bsr 13) band 1),
            Mid = ((W3 bsr 6) band 255),
            Nb = ((W3 bsr 14) band 1),
            case ((Mid =:= case (B =:= 1) of
                    true -> 255;
                    false -> 0
                end) andalso
                (Nb =:= al_wrap((1 - B)))) of
                true -> (al_wrap(((W3 bsr 15) bsl 7)) bor (al_wrap((B bsl 6)) bor (al_wrap((((W3 bsr 4) band 3) bsl 4)) bor (W3 band 15))));
                false -> -1
            end
    end.

%% Decode the raw IEEE-754 bit pattern of an `imm-f` AIR operand payload (special names, `#x` hex, or decimal).
xa_be_a64_imm_f_bits(A1) ->
    Spbits = xa_be_a64_float_special_bits(A1),
    case (not (Spbits =:= nil orelse Spbits =:= [])) of
        true -> Spbits;
        false -> case al_truthy(xa_air_hex_imm_p(A1)) of
            true -> xa_be_a64_parse_hex_i64(A1);
            false -> xa_be_a64_f64_to_bits(al_f64(A1))
        end
    end.

%% Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 8B `xba_dfk_` pool entry matching `bits`.
% local
xa_be_a64_find_f64_pool_lbl(Xs, Bits, Lim) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Lim =< 0)) of
        true -> nil;
        false ->
            D0 = al_car(Xs),
            R1 = al_cdr(Xs),
            case ((is_list(D0) andalso D0 =/= []) andalso
                (al_car(D0) =:= 46) andalso
                (al_car(al_cdr(D0)) =:= Bits) andalso
                (is_list(R1) andalso R1 =/= []) andalso
                al_pairp(al_car(R1)) andalso
                (al_car(al_car(R1)) =:= 0) andalso
                is_list(al_car(al_cdr(al_car(R1)))) andalso
                al_truthy(begin
                    P = string_find(al_car(al_cdr(al_car(R1))), "xba_dfk_", 0),
                    (is_number(P) andalso (P >= 0))
                end) andalso
                al_pairp(al_cdr(R1)) andalso
                (al_car(al_cdr(R1)) =:= [50])) of
                true -> al_car(al_cdr(al_car(R1)));
                false -> xa_be_a64_find_f64_pool_lbl(R1, Bits, al_wrap((Lim - 1)))
            end
    end.

%% Materialize f64 bits into FPR `freg` with the shortest sequence: `movi` for +0.0, one `fmov #imm8`, a deduplicated
%% data-pool `adrp`+`add`+`ldr d` through GPR `tmp` when move-wide needs >= 3 insns, else move-wide + `fmov`.
xa_be_a64_emit_f64_bits_fpr(Bits, Freg, Tmp, St) ->
    Imm8 = xa_be_a64_fmov_imm8(Bits),
    case (Bits =:= 0) of
        true -> xa_be_a64_emit(['v-movi0', Freg], St);
        false -> case (Imm8 >= 0) of
            true -> xa_be_a64_emit(['fmov-di', Freg, Imm8], St);
            false -> case (xa_list_len(xa_be_a64_emit_imm64_onto(Tmp, Bits, nil)) >= 3) of
                true -> Hit = xa_be_a64_find_f64_pool_lbl(xa_cmod_xcmdata(al_nth(2, St)), Bits, 512),
                case (not (Hit =:= nil orelse Hit =:= [])) of
                    true ->
                        _Th1 = St,
                        _Th2 = xa_be_a64_emit(['adr-lbl', Tmp, Hit], _Th1),
                        xa_be_a64_emit_load_off(d, Freg, Tmp, 0, 17, _Th2);
                    false ->
                        Lp = xa_be_a64_new_data_lbl("xba_dfk_", St),
                        Lbl = al_car(Lp),
                        St1 = al_cdr(Lp),
                        Cm1 = begin
                            _Th1_1 = al_nth(2, St1),
                            _Th2_1 = xa_cmod_emit_data([50], _Th1_1),
                            _Th3 = xa_cmod_emit_data([0, Lbl], _Th2_1),
                            xa_cmod_emit_data([46, Bits], _Th3)
                        end,
                        _Th1_2 = [al_nth(0, St1), al_nth(1, St1), Cm1],
                        _Th2_2 = xa_be_a64_emit(['adr-lbl', Tmp, Lbl], _Th1_2),
                        xa_be_a64_emit_load_off(d, Freg, Tmp, 0, 17, _Th2_2)
                end;
                false -> _Th1_3 = St,
                _Th2_3 = xa_be_a64_emit_imm64(Tmp, Bits, _Th1_3),
                xa_be_a64_emit(['fmov-dx', Freg, Tmp], _Th2_3)
            end
        end
    end.

%% Load a constant AIR operand into FPR `freg`: `imm-f` payloads use `xa-be-a64-emit-f64-bits-fpr`, every other constant
%% keeps the GPR staging through `tmp` + `fmov`.
xa_be_a64_load_const_fpr(Op, Freg, Tmp, DataMap, St) ->
    case (xa_air_v_op_tag(Op) =:= 'imm-f') of
        true -> xa_be_a64_emit_f64_bits_fpr(xa_be_a64_imm_f_bits(xa_air_v_op_arg1(Op)), Freg, Tmp, St);
        false ->
            _Th1 = St,
            _Th2 = xa_be_a64_load_const_reg(Op, Tmp, nil, DataMap, _Th1),
            xa_be_a64_emit(['fmov-dx', Freg, Tmp], _Th2)
    end.

%% True when `l.bitcast` of constant `op` into f64 location `xloc` can use the FPR constant forms: the destination is an
%% FPR and the operand is raw integer bits (`imm-i`) or an `imm-f` literal.
xa_be_a64_f64_imm_to_fpr_p(Xloc, Op) ->
    Tag = xa_air_v_op_tag(Op),
    A1 = xa_air_v_op_arg1(Op),
    ((xa_be_a64_op_fpr_id(Xloc) >= 0) andalso
        (((Tag =:= 'imm-i') andalso is_number(A1) andalso (not is_float(A1))) orelse (Tag =:= 'imm-f'))).

%% Materialize the constant f64 operand `op` straight into the FPR named by `xloc` (staging through `x16` if needed).
xa_be_a64_emit_f64_imm_to_fpr(Xloc, Op, St) ->
    A1 = xa_air_v_op_arg1(Op),
    Bits = case (xa_air_v_op_tag(Op) =:= 'imm-f') of
        true -> xa_be_a64_imm_f_bits(A1);
        false -> A1
    end,
    xa_be_a64_emit_f64_bits_fpr(Bits, xa_be_a64_op_fpr_id(Xloc), 16, St).

%% Audited runtime leaves allowed inside NHR code: GC-free per `xa-be-a64-rt-nogc-p`, never arena entry/exit, never the
%% variadic argv-staging ABI, and none of the helpers that read `hp`/`hl` or touch GC metadata.
xa_be_a64_rt_nhr_p(Callee) ->
    case is_list(Callee) of
        true ->
            case al_truthy(xa_be_a64_rt_nogc_p(Callee)) of
                true ->
                    ((not al_truthy(string_eq_at(Callee, 0, "rt_arena_"))) andalso
                        (not al_truthy(xa_be_a64_rt_variadic_p(Callee))) andalso
                        (not (Callee =:= "rt_rem_slot")) andalso
                        (not (Callee =:= "rt_b_recv_stash_put")) andalso
                        (not (Callee =:= "rt_ffi_memset")) andalso
                        (not (Callee =:= "rt_fatal_str")) andalso
                        (not (Callee =:= "rt_w1d_in_nursery")) andalso
                        (not (Callee =:= "rt_w1d_vec_writable")) andalso
                        (not (Callee =:= "rt_w1d_strbuf_writable")) andalso
                        (not (Callee =:= "rt_b_fx_add")) andalso
                        (not (Callee =:= "rt_b_fx_sub")) andalso
                        (not (Callee =:= "rt_b_fx_mul")) andalso
                        (not (Callee =:= "rt_b_fx_div")) andalso
                        (not (Callee =:= "rt_b_fx_mod")));
                false -> nil
            end;
        false -> nil
    end.

%% True for AIR-L `l.*` opcodes that may appear in NHR code (rejects allocation, GC polls, write barriers, syscalls,
%% frame/heap/limit register access, thread-context slots and any `l.arena*` op).
xa_be_a64_nhr_l_op_ok_p(Op) ->
    (not ((Op =:= "l.alloc") orelse
    (Op =:= "l.alloc.fill") orelse
    (Op =:= "l.gc.poll") orelse
    (Op =:= "l.sys") orelse
    (Op =:= "l.store.wb") orelse
    (Op =:= "l.fp.get") orelse
    (Op =:= "l.hp.get") orelse
    (Op =:= "l.hp.set") orelse
    (Op =:= "l.hl.get") orelse
    (Op =:= "l.hl.set") orelse
    (Op =:= "l.tc.load") orelse
    (Op =:= "l.tc.store") orelse
    al_truthy(string_eq_at(Op, 0, "l.arena")))).

%% Classify one call for NHR analysis: `deps` (t = none yet, list = module callees) or nil when the call is not provable.
xa_be_a64_nhr_call_deps(Op, Args, Attrs, Deps) ->
    Callee = xa_air_v_callee_name(Args),
    case ((Callee =:= nil orelse Callee =:= []) orelse
        ((is_list(Attrs) andalso Attrs =/= []) andalso
            al_truthy(xa_air_v_has_attr_p(Attrs, "safepoint")))) of
        true -> nil;
        false -> case al_truthy(xa_air_v_call_op_p(Op)) of
            true -> al_cons(Callee, case (Deps =:= true) of
    true -> nil;
    false -> Deps
end);
            false -> case al_truthy(xa_be_a64_rt_nhr_p(Callee)) of
                true -> Deps;
                false -> nil
            end
        end
    end.

%% Scan one block's instructions for NHR eligibility, threading the dependency state (nil stops the scan).
xa_be_a64_nhr_inst_deps(Insts, I, N, Deps) ->
    case ((Deps =:= nil orelse Deps =:= []) orelse (I >= N)) of
        true -> Deps;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            D1 = case (al_truthy(xa_air_v_call_op_p(Op)) orelse (Op =:= "call.rt")) of
                true -> xa_be_a64_nhr_call_deps(Op, xa_air_inst_args(Ins), xa_air_inst_attrs(Ins), Deps);
                false -> case ((Op =:= "h.const") orelse (Op =:= "h.refine")) of
                    true -> Deps;
                    false -> case al_truthy(string_eq_at(Op, 0, "v.")) of
                        true -> Deps;
                        false -> case (al_truthy(string_eq_at(Op, 0, "l.")) andalso al_truthy(xa_be_a64_nhr_l_op_ok_p(Op))) of
                            true -> Deps;
                            false -> nil
                        end
                    end
                end
            end,
            xa_be_a64_nhr_inst_deps(Insts, al_wrap((I + 1)), N, D1)
    end.

%% Scan every block (handler blocks and user traps disqualify; tail calls count as call-graph edges).
xa_be_a64_nhr_blk_deps(Blocks, I, N, Deps) ->
    case ((Deps =:= nil orelse Deps =:= []) orelse (I >= N)) of
        true -> Deps;
        false ->
            Blk = xa_air_v_blk_at(Blocks, I),
            Tm = xa_air_blk_term(Blk),
            Op = al_str(xa_air_term_op(Tm)),
            Args = xa_air_term_args(Tm),
            D1 = case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) of
                true -> nil;
                false -> case (al_truthy(xa_air_v_call_op_p(Op)) orelse (Op =:= "tailcall.rt")) of
                    true -> xa_be_a64_nhr_call_deps(Op, Args, xa_air_term_attrs(Tm), Deps);
                    false -> case ((Op =:= "ret") orelse
                        (Op =:= "jump") orelse
                        (Op =:= "br") orelse
                        (Op =:= "switch") orelse
                        (Op =:= "unreachable")) of
                        true -> Deps;
                        false -> case ((Op =:= "trap") andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            (not (al_str(xa_air_v_op_arg1(al_car(Args))) =:= "user"))) of
                            true -> Deps;
                            false -> nil
                        end
                    end
                end
            end,
            xa_be_a64_nhr_blk_deps(
                Blocks,
                al_wrap((I + 1)),
                N,
                xa_be_a64_nhr_inst_deps(xa_air_blk_insts(Blk), 0, xa_air_v_ninsts(xa_air_blk_insts(Blk)), D1)
            )
    end.

%% Dependency state of one AIR-L function: t (leaf-like), a callee name list, or nil (not NHR).
xa_be_a64_nhr_fn_deps(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    xa_be_a64_nhr_blk_deps(Blocks, 0, xa_air_v_nblks(Blocks), true).

%% Collect optimistic NHR candidates and their call-graph edges for greatest-fixpoint pruning.
xa_be_a64_nhr_init(Funcs, Candidates, Edges) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(Candidates, Edges);
        false ->
            Fn = al_car(Funcs),
            Nm = xa_air_fn_name(Fn),
            Deps = xa_be_a64_nhr_fn_deps(Fn),
            xa_be_a64_nhr_init(
                al_cdr(Funcs),
                case al_truthy(Deps) of
                    true -> al_put(Candidates, Nm, true);
                    false -> Candidates
                end,
                case (is_list(Deps) andalso Deps =/= []) of
                    true -> al_cons(al_cons(Nm, Deps), Edges);
                    false -> Edges
                end
            )
    end.

%% Prove transitive NHR over `funcs` (closed recursive cycles survive, calls leaving the set are pruned); returns the
%% name map or nil when no function qualifies.
xa_be_a64_compute_nhr_fns(Funcs) ->
    Init = xa_be_a64_nhr_init(Funcs, #{}, nil),
    M = xa_be_a64_sv_fixpoint(al_cdr(Init), al_car(Init)),
    case (al_len(M) =:= 0) of
        true -> nil;
        false -> M
    end.

%% True when every callee in `deps` is `self-nm` (self-recursion is the only call-graph edge a local check can close).
xa_be_a64_nhr_all_self_p(Deps, SelfNm) ->
    case (Deps =:= nil orelse Deps =:= []) of
        true -> true;
        false -> case (al_car(Deps) =:= SelfNm) of
            true -> xa_be_a64_nhr_all_self_p(al_cdr(Deps), SelfNm);
            false -> nil
        end
    end.

%% Single-function NHR check used without module facts: leaf, NHR-runtime-only, or purely self-recursive functions.
xa_be_a64_fn_local_nhr_p(AirFn) ->
    Deps = xa_be_a64_nhr_fn_deps(AirFn),
    case (Deps =:= nil orelse Deps =:= []) of
        true -> nil;
        false -> case (Deps =:= true) of
            true -> true;
            false -> xa_be_a64_nhr_all_self_p(Deps, xa_air_fn_name(AirFn))
        end
    end.

%% Resolve the NHR callee map for compiling `air-fn`: nil when disabled (fast RA, sandbox), a module map as given, or for
%% `'local` the singleton self map when the function passes the local check.
xa_be_a64_nhr_resolve(Nhr, AirFn, Cmod, FastRaP) ->
    case ((Nhr =:= nil orelse Nhr =:= []) orelse
        al_truthy(FastRaP) orelse
        al_truthy(xa_cmod_sandbox_p(Cmod))) of
        true -> nil;
        false -> case (Nhr =:= local) of
            true -> case al_truthy(xa_be_a64_fn_local_nhr_p(AirFn)) of
                true -> al_put(#{}, xa_air_fn_name(AirFn), true);
                false -> nil
            end;
            false -> Nhr
        end
    end.

%% Module NHR map for user code compiled into `cmod` (nil for sandboxed modules, which keep every call a safepoint).
xa_be_a64_user_nhr_fns(Funcs, Cmod) ->
    case al_truthy(xa_cmod_sandbox_p(Cmod)) of
        true -> nil;
        false -> xa_be_a64_compute_nhr_fns(Funcs)
    end.

%% Append no-heap-regs facts `nhr` as element 8 of each packed worker task list in vector `tasks` (unchanged when nil).
xa_be_a64_par_tasks_add_nhr(Tasks, I, N, Nhr) ->
    case ((Nhr =:= nil orelse Nhr =:= []) orelse (I >= N)) of
        true -> Tasks;
        false ->
            xa_be_a64_par_tasks_add_nhr(
                al_put(Tasks, I, xa_append_fast(al_at(Tasks, I), [Nhr])),
                al_wrap((I + 1)),
                N,
                Nhr
            )
    end.

%% Clear the safepoint bit of a direct `call`/`call.u` MIR instruction whose callee is in `nhr-m` (no GC can run in the
%% callee, so live roots need no GC-visible home across it); every other instruction is returned unchanged.
xa_be_a64_nhr_demote_call(Mi, Ins, Op, C0, NhrM) ->
    case ((NhrM =:= nil orelse NhrM =:= []) orelse
        (not (C0 =:= 99)) orelse
        ((xa_air_ra_minst_flags(Mi) band 1) =:= 0) orelse
        (not ((Op =:= "call") orelse (Op =:= "call.u")))) of
        true -> Mi;
        false ->
            Attrs = xa_air_inst_attrs(Ins),
            Callee = xa_air_v_callee_name(xa_air_inst_args(Ins)),
            case ((not (Callee =:= nil orelse Callee =:= [])) andalso
                maps:is_key(Callee, NhrM) andalso
                (not ((is_list(Attrs) andalso Attrs =/= []) andalso
                    al_truthy(xa_air_v_has_attr_p(Attrs, "safepoint"))))) of
                true -> al_put(Mi, 4, al_wrap((xa_air_ra_minst_flags(Mi) - 1)));
                false -> Mi
            end
    end.

%% True when `ins` neither reads nor writes NZCV nor touches GPR `r`, so a `cset r` may move across it.
xa_be_a64_peep_cset_neutral_p(Ins, R) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= movn; AlCase_1 =:= movk; AlCase_1 =:= 'adr-ldr-x'; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add' -> (not (al_nth(1, Ins) =:= R));
        AlCase_2 when AlCase_2 =:= 'mov-rr'; AlCase_2 =:= 'add-i'; AlCase_2 =:= 'sub-i'; AlCase_2 =:= 'neg-r'; AlCase_2 =:= 'mvn-r' -> ((not (al_nth(1, Ins) =:= R)) andalso (not (al_nth(2, Ins) =:= R)));
        _ -> nil
    end.

%% Scan up to `fuel` neutral insns after `cset r`; returns `(mids-rev . rest)` when `rest` starts with `cmp-i r 0`.
xa_be_a64_peep_cset_sink_scan(Xs, R, Fuel, MidsRev) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Ins = al_car(Xs),
            ((al_car(Ins) =:= 'cmp-i') andalso (al_nth(1, Ins) =:= R) andalso (al_nth(2, Ins) =:= 0))
        end) of
            true -> case (MidsRev =:= nil orelse MidsRev =:= []) of
                true -> nil;
                false -> al_cons(MidsRev, Xs)
            end;
            false -> case (Fuel =< 0) of
                true -> nil;
                false -> case al_truthy(xa_be_a64_peep_cset_neutral_p(al_car(Xs), R)) of
                    true -> xa_be_a64_peep_cset_sink_scan(al_cdr(Xs), R, al_wrap((Fuel - 1)), al_cons(al_car(Xs), MidsRev));
                    false -> nil
                end
            end
        end
    end.

%% Forward loop sinking each `cset r cc` past flag/`r`-neutral moves so it lands next to its `cmp-i r 0` test.
xa_be_a64_peep_pre_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            case ((al_car(Ins) =:= cset) andalso al_pairp(al_cdr(Xs))) of
                true ->
                    M = xa_be_a64_peep_cset_sink_scan(al_cdr(Xs), al_nth(1, Ins), 4, nil),
                    case (M =:= nil orelse M =:= []) of
                        true -> xa_be_a64_peep_pre_loop(al_cdr(Xs), al_cons(Ins, Acc));
                        false -> xa_be_a64_peep_pre_loop(al_cdr(M), al_cons(Ins, xa_append_fast(al_car(M), Acc)))
                    end;
                false -> xa_be_a64_peep_pre_loop(al_cdr(Xs), al_cons(Ins, Acc))
            end
    end.

%% True when `xs` contains an instruction with opcode `op` (zero-alloc prescan).
xa_be_a64_peep_has_op_p(Xs, Op) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= Op) of
            true -> true;
            false -> xa_be_a64_peep_has_op_p(al_cdr(Xs), Op)
        end
    end.

%% Pre-peephole pass: sinks `cset` next to its `cmp-i #0` so the backward fusion folds `cset; cmp; csel/b.cc` (bool
%% boxing of `fcmp` results). Returns `ir` itself when it contains no `cset`.
xa_be_a64_peep_pre(Ir) ->
    case al_truthy(xa_be_a64_peep_has_op_p(Ir, cset)) of
        true -> xa_be_a64_peep_pre_loop(Ir, nil);
        false -> Ir
    end.

%% True for the frame base registers whose slots are thread-private and never device memory (`x29`, `sp`).
xa_be_a64_peep_frame_base_p(B) ->
    ((B =:= 29) orelse (B =:= 31)).

%% Rewrite for `str/stur xR, [fb, off]; ldr/ldur xR2, [fb, off]`: `'drop` (R2 = R), a `mov-rr R2 R`, or nil (no match).
xa_be_a64_peep_st_ld_rep(Ins, Ins1) ->
    Op = al_car(Ins),
    Op1 = al_car(Ins1),
    case (((Op =:= 'str-x') orelse (Op =:= 'stur-x')) andalso
        ((Op1 =:= 'ldr-x') orelse (Op1 =:= 'ldur-x')) andalso
        al_truthy(xa_be_a64_peep_frame_base_p(al_nth(2, Ins))) andalso
        (al_nth(2, Ins) =:= al_nth(2, Ins1)) andalso
        (al_nth(3, Ins) =:= al_nth(3, Ins1)) andalso
        is_number(al_nth(1, Ins)) andalso
        is_number(al_nth(1, Ins1)) andalso
        (al_nth(1, Ins) < 29) andalso
        (al_nth(1, Ins1) < 29)) of
        true ->
            case (al_nth(1, Ins) =:= al_nth(1, Ins1)) of
                true -> drop;
                false -> ['mov-rr', al_nth(1, Ins1), al_nth(1, Ins)]
            end;
        false -> nil
    end.

%% True when `mov-rr d s` is dead because the very next instruction overwrites all of `d` without reading it.
xa_be_a64_peep_dead_mov_p(Ins, Ins1) ->
    D = al_nth(1, Ins),
    S = al_nth(2, Ins),
    case is_number(D) of
        true ->
            case is_number(S) of
                true ->
                    case (D < 29) of
                        true ->
                            case (S < 31) of true -> xa_be_a64_peep_kills_gpr_p(Ins1, D); false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Rewrite `cmp-i r 0; b.eq/b.ne L` to `cbz/cbnz r L` (flags must be dead on fallthrough and at `L`), or return nil.
xa_be_a64_peep_cmp0_br(Ins, Ins1, Rest, FlagM) ->
    case ((al_car(Ins) =:= 'cmp-i') andalso
        (al_nth(2, Ins) =:= 0) andalso
        is_number(al_nth(1, Ins)) andalso
        (al_nth(1, Ins) < 31) andalso
        (al_car(Ins1) =:= bcond) andalso
        ((al_nth(1, Ins1) =:= "eq") orelse (al_nth(1, Ins1) =:= "ne")) andalso
        al_truthy(xa_be_a64_peep_flags_dead_both_p(Rest, al_nth(2, Ins1), FlagM))) of
        true ->
            [
                case (al_nth(1, Ins1) =:= "eq") of
                    true -> cbz;
                    false -> cbnz
                end,
                al_nth(1, Ins),
                al_nth(2, Ins1)
            ];
        false -> nil
    end.

%% Forward post-RA rewrite loop over the final IR (self/dead moves, frame reload forwarding, cbz/cbnz fusion).
xa_be_a64_peep_post_loop(Xs, FlagM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            Rest = al_cdr(Xs),
            Ins1 = case (is_list(Rest) andalso Rest =/= []) of
                true -> al_car(Rest);
                false -> nil
            end,
            case ((Op =:= 'mov-rr') andalso (al_nth(1, Ins) =:= al_nth(2, Ins))) of
                true -> xa_be_a64_peep_post_loop(Rest, FlagM, Acc);
                false -> case ((Op =:= 'mov-rr') andalso
                    (is_list(Ins1) andalso Ins1 =/= []) andalso
                    al_truthy(xa_be_a64_peep_dead_mov_p(Ins, Ins1))) of
                    true -> xa_be_a64_peep_post_loop(Rest, FlagM, Acc);
                    false -> case (Ins1 =:= nil orelse Ins1 =:= []) of
                        true -> xa_be_a64_peep_post_loop(Rest, FlagM, al_cons(Ins, Acc));
                        false -> case ((Op =:= 'str-x') orelse (Op =:= 'stur-x')) of
                            true -> Rep = xa_be_a64_peep_st_ld_rep(Ins, Ins1),
                            case (Rep =:= nil orelse Rep =:= []) of
                                true -> xa_be_a64_peep_post_loop(Rest, FlagM, al_cons(Ins, Acc));
                                false -> case (Rep =:= drop) of
                                    true -> xa_be_a64_peep_post_loop(al_cdr(Rest), FlagM, al_cons(Ins, Acc));
                                    false -> xa_be_a64_peep_post_loop(al_cdr(Rest), FlagM, [Rep | al_cons(Ins, Acc)])
                                end
                            end;
                            false -> case ((Op =:= 'cmp-i') andalso (not (FlagM =:= nil orelse FlagM =:= []))) of
                                true -> Fz = xa_be_a64_peep_cmp0_br(Ins, Ins1, al_cdr(Rest), FlagM),
                                case (Fz =:= nil orelse Fz =:= []) of
                                    true -> xa_be_a64_peep_post_loop(Rest, FlagM, al_cons(Ins, Acc));
                                    false -> xa_be_a64_peep_post_loop(al_cdr(Rest), FlagM, al_cons(Fz, Acc))
                                end;
                                false -> xa_be_a64_peep_post_loop(Rest, FlagM, al_cons(Ins, Acc))
                            end
                        end
                    end
                end
            end
    end.

%% True when `xs` holds any `cmp-i r 0` immediately followed by `b.eq`/`b.ne` (gates the label-info pass).
xa_be_a64_peep_has_cmp0_br_p(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> nil;
        false -> case al_truthy(begin
            Ins = al_car(Xs),
            Ins1 = al_car(al_cdr(Xs)),
            ((al_car(Ins) =:= 'cmp-i') andalso
                (al_nth(2, Ins) =:= 0) andalso
                (al_car(Ins1) =:= bcond) andalso
                ((al_nth(1, Ins1) =:= "eq") orelse (al_nth(1, Ins1) =:= "ne")))
        end) of
            true -> true;
            false -> xa_be_a64_peep_has_cmp0_br_p(al_cdr(Xs))
        end
    end.

%% True when `xs` holds a self move, a dead move, or an adjacent frame store/reload pair (zero-alloc prescan).
xa_be_a64_peep_has_mov_st_p(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> nil;
        false -> case al_truthy(begin
            Ins = al_car(Xs),
            Ins1 = al_car(al_cdr(Xs)),
            Op = al_car(Ins),
            case (Op =:= 'mov-rr') of
                true -> case (al_nth(1, Ins) =:= al_nth(2, Ins)) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xa_be_a64_peep_dead_mov_p(Ins, Ins1)
                end;
                false -> case ((Op =:= 'str-x') orelse (Op =:= 'stur-x')) of
                    true -> (not al_null(xa_be_a64_peep_st_ld_rep(Ins, Ins1)));
                    false -> nil
                end
            end
        end) of
            true -> true;
            false -> xa_be_a64_peep_has_mov_st_p(al_cdr(Xs))
        end
    end.

%% Post-RA AArch64 peephole on a finished function IR list, run before LDP/STP pairing so new adjacencies pair:
%% drops `mov xA, xA` and dead moves, forwards `str xR,[fp/sp,#o]; ldr xR2,[fp/sp,#o]` and fuses flag-dead
%% `cmp xR, #0; b.eq/b.ne` into `cbz`/`cbnz`. Returns `ir` itself when nothing applies.
xa_be_a64_peep_post(Ir) ->
    BrP = xa_be_a64_peep_has_cmp0_br_p(Ir),
    case ((not al_truthy(BrP)) andalso (not al_truthy(xa_be_a64_peep_has_mov_st_p(Ir)))) of
        true -> Ir;
        false ->
            FlagM = case al_truthy(BrP) of
                true -> al_nth(1, xa_be_a64_peep_label_info(Ir, #{}, #{}, #{}));
                false -> nil
            end,
            xa_be_a64_peep_post_loop(Ir, FlagM, nil)
    end.

%% True when any integer operand in `args` equals `29` (x29) or `30` (x30), conservatively guarding leaf frame elision.
% local
xa_be_a64_peep_args_has_fp_lr_p(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false -> case ((al_car(Args) =:= 29) orelse (al_car(Args) =:= 30)) of
            true -> true;
            false -> xa_be_a64_peep_args_has_fp_lr_p(al_cdr(Args))
        end
    end.

%% True when `ins` reads or writes `x29`, `x30`, or `sp` (register `31` in SP-bearing operand positions), or is a call/indirect jump.
% local
xa_be_a64_peep_leaf_unsafe_p(Ins) ->
    Op = al_car(Ins),
    case al_truthy(case Op of
        AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= ret; AlCase_1 =:= brk; AlCase_1 =:= nop; AlCase_1 =:= 'dmb-ish' -> true;
        _ -> nil
    end) of
        true -> nil;
        false -> case al_truthy(case Op of
            AlCase_2 when AlCase_2 =:= bl; AlCase_2 =:= blr; AlCase_2 =:= svc; AlCase_2 =:= br -> true;
            _ -> nil
        end) of
            true -> true;
            false -> case al_truthy(xa_be_a64_chk_neg_fp_p(Ins)) of
                true -> true;
                false -> case al_truthy(case Op of
                    AlCase_3 when AlCase_3 =:= 'sub-i'; AlCase_3 =:= 'add-i'; AlCase_3 =:= 'sub-i12'; AlCase_3 =:= 'add-i12' -> ((al_nth(1, Ins) =:= 31) orelse (al_nth(2, Ins) =:= 31));
                    AlCase_4 when AlCase_4 =:= 'ldr-x'; AlCase_4 =:= 'ldur-x'; AlCase_4 =:= 'str-x'; AlCase_4 =:= 'stur-x'; AlCase_4 =:= 'ldr-w'; AlCase_4 =:= 'ldur-w'; AlCase_4 =:= 'str-w'; AlCase_4 =:= 'stur-w'; AlCase_4 =:= 'ldr-h'; AlCase_4 =:= 'ldur-h'; AlCase_4 =:= 'str-h'; AlCase_4 =:= 'stur-h'; AlCase_4 =:= 'ldr-b'; AlCase_4 =:= 'ldur-b'; AlCase_4 =:= 'str-b'; AlCase_4 =:= 'stur-b'; AlCase_4 =:= 'ldr-d'; AlCase_4 =:= 'ldur-d'; AlCase_4 =:= 'str-d'; AlCase_4 =:= 'stur-d'; AlCase_4 =:= 'ldr-s'; AlCase_4 =:= 'ldur-s'; AlCase_4 =:= 'str-s'; AlCase_4 =:= 'stur-s'; AlCase_4 =:= 'ldr-q'; AlCase_4 =:= 'ldur-q'; AlCase_4 =:= 'str-q'; AlCase_4 =:= 'stur-q' -> (al_nth(2, Ins) =:= 31);
                    AlCase_5 when AlCase_5 =:= 'stp-off'; AlCase_5 =:= 'ldp-off'; AlCase_5 =:= 'stp-pre'; AlCase_5 =:= 'ldp-post'; AlCase_5 =:= 'stp-d-off'; AlCase_5 =:= 'ldp-d-off'; AlCase_5 =:= 'stp-q-off'; AlCase_5 =:= 'ldp-q-off' -> (al_nth(3, Ins) =:= 31);
                    'mov-rr' -> ((al_nth(1, Ins) =:= 31) orelse (al_nth(2, Ins) =:= 31));
                    _ -> nil
                end) of
                    true -> true;
                    false -> case Op of
                        AlCase_6 when AlCase_6 =:= movz; AlCase_6 =:= movn; AlCase_6 =:= movk; AlCase_6 =:= 'add-i'; AlCase_6 =:= 'sub-i'; AlCase_6 =:= 'add-i12'; AlCase_6 =:= 'sub-i12'; AlCase_6 =:= 'adds-i'; AlCase_6 =:= 'subs-i'; AlCase_6 =:= 'adds-i12'; AlCase_6 =:= 'subs-i12'; AlCase_6 =:= 'cmp-i'; AlCase_6 =:= 'cmn-i'; AlCase_6 =:= 'cmp-i12'; AlCase_6 =:= 'cmn-i12'; AlCase_6 =:= ubfm; AlCase_6 =:= sbfm; AlCase_6 =:= 'and-bm'; AlCase_6 =:= 'and-bm0'; AlCase_6 =:= 'orr-bm'; AlCase_6 =:= 'orr-bm0'; AlCase_6 =:= 'eor-bm'; AlCase_6 =:= 'eor-bm0'; AlCase_6 =:= 'tst-bm'; AlCase_6 =:= 'tst-bm0'; AlCase_6 =:= 'ror-i32'; AlCase_6 =:= 'ror-i64'; AlCase_6 =:= 'add-r-lsl'; AlCase_6 =:= 'add-r-lsr'; AlCase_6 =:= 'add-r-asr'; AlCase_6 =:= 'sub-r-lsl'; AlCase_6 =:= 'sub-r-lsr'; AlCase_6 =:= 'sub-r-asr'; AlCase_6 =:= 'and-r-lsl'; AlCase_6 =:= 'and-r-lsr'; AlCase_6 =:= 'and-r-asr'; AlCase_6 =:= 'orr-r-lsl'; AlCase_6 =:= 'orr-r-lsr'; AlCase_6 =:= 'orr-r-asr'; AlCase_6 =:= 'eor-r-lsl'; AlCase_6 =:= 'eor-r-lsr'; AlCase_6 =:= 'eor-r-asr'; AlCase_6 =:= 'cmp-r-lsl'; AlCase_6 =:= 'cmp-r-lsr'; AlCase_6 =:= 'cmp-r-asr'; AlCase_6 =:= 'tst-r-lsl'; AlCase_6 =:= 'tst-r-lsr'; AlCase_6 =:= 'tst-r-asr'; AlCase_6 =:= tbz; AlCase_6 =:= tbnz; AlCase_6 =:= 'ldr-x'; AlCase_6 =:= 'ldur-x'; AlCase_6 =:= 'str-x'; AlCase_6 =:= 'stur-x'; AlCase_6 =:= 'ldr-w'; AlCase_6 =:= 'ldur-w'; AlCase_6 =:= 'str-w'; AlCase_6 =:= 'stur-w'; AlCase_6 =:= 'ldr-h'; AlCase_6 =:= 'ldur-h'; AlCase_6 =:= 'str-h'; AlCase_6 =:= 'stur-h'; AlCase_6 =:= 'ldr-b'; AlCase_6 =:= 'ldur-b'; AlCase_6 =:= 'str-b'; AlCase_6 =:= 'stur-b'; AlCase_6 =:= 'ldrsw-x'; AlCase_6 =:= 'ldursw-x'; AlCase_6 =:= 'ldrsh-x'; AlCase_6 =:= 'ldursh-x'; AlCase_6 =:= 'ldrsb-x'; AlCase_6 =:= 'ldursb-x'; AlCase_6 =:= 'ldr-rx'; AlCase_6 =:= 'ldr-rw'; AlCase_6 =:= 'ldrsw-rx'; AlCase_6 =:= 'ldr-rh'; AlCase_6 =:= 'ldrsh-rx'; AlCase_6 =:= 'ldr-rb'; AlCase_6 =:= 'ldrsb-rx'; AlCase_6 =:= 'str-rx'; AlCase_6 =:= 'str-rw'; AlCase_6 =:= 'str-rh'; AlCase_6 =:= 'str-rb'; AlCase_6 =:= 'ldr-rd'; AlCase_6 =:= 'ldr-rs'; AlCase_6 =:= 'ldr-rq'; AlCase_6 =:= 'str-rd'; AlCase_6 =:= 'str-rs'; AlCase_6 =:= 'str-rq' -> R1 = al_nth(1, Ins),
                        R2 = case al_pairp(al_cdr(al_cdr(Ins))) of
                            true -> al_nth(2, Ins);
                            false -> nil
                        end,
                        R3 = case al_pairp(al_cdr(al_cdr(al_cdr(Ins)))) of
                            true -> al_nth(3, Ins);
                            false -> nil
                        end,
                        case ((not al_truthy(case Op of
                                AlCase_7 when AlCase_7 =:= 'ldr-rd'; AlCase_7 =:= 'ldr-rs'; AlCase_7 =:= 'ldr-rq'; AlCase_7 =:= 'str-rd'; AlCase_7 =:= 'str-rs'; AlCase_7 =:= 'str-rq' -> true;
                                _ -> nil
                            end)) andalso
                            ((R1 =:= 29) orelse (R1 =:= 30))) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case ((not al_truthy(case Op of
                                        AlCase_8 when AlCase_8 =:= movz; AlCase_8 =:= movn; AlCase_8 =:= movk; AlCase_8 =:= tbz; AlCase_8 =:= tbnz; AlCase_8 =:= 'cmp-i'; AlCase_8 =:= 'cmn-i'; AlCase_8 =:= 'cmp-i12'; AlCase_8 =:= 'cmn-i12' -> true;
                                        _ -> nil
                                    end)) andalso
                                    ((R2 =:= 29) orelse (R2 =:= 30))) of
                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                    _ ->
                                        case al_truthy(case Op of
                                            AlCase_9 when AlCase_9 =:= 'add-r-lsl'; AlCase_9 =:= 'add-r-lsr'; AlCase_9 =:= 'add-r-asr'; AlCase_9 =:= 'sub-r-lsl'; AlCase_9 =:= 'sub-r-lsr'; AlCase_9 =:= 'sub-r-asr'; AlCase_9 =:= 'and-r-lsl'; AlCase_9 =:= 'and-r-lsr'; AlCase_9 =:= 'and-r-asr'; AlCase_9 =:= 'orr-r-lsl'; AlCase_9 =:= 'orr-r-lsr'; AlCase_9 =:= 'orr-r-asr'; AlCase_9 =:= 'eor-r-lsl'; AlCase_9 =:= 'eor-r-lsr'; AlCase_9 =:= 'eor-r-asr'; AlCase_9 =:= 'ldr-rx'; AlCase_9 =:= 'ldr-rw'; AlCase_9 =:= 'ldrsw-rx'; AlCase_9 =:= 'ldr-rh'; AlCase_9 =:= 'ldrsh-rx'; AlCase_9 =:= 'ldr-rb'; AlCase_9 =:= 'ldrsb-rx'; AlCase_9 =:= 'str-rx'; AlCase_9 =:= 'str-rw'; AlCase_9 =:= 'str-rh'; AlCase_9 =:= 'str-rb'; AlCase_9 =:= 'ldr-rd'; AlCase_9 =:= 'ldr-rs'; AlCase_9 =:= 'ldr-rq'; AlCase_9 =:= 'str-rd'; AlCase_9 =:= 'str-rs'; AlCase_9 =:= 'str-rq' -> true;
                                            _ -> nil
                                        end) of
                                            true ->
                                                ((R3 =:= 29) orelse (R3 =:= 30));
                                            false -> nil
                                        end
                                end
                        end;
                        AlCase_10 when AlCase_10 =:= 'fmov-di'; AlCase_10 =:= 'v-movi0'; AlCase_10 =:= 'fadd-d'; AlCase_10 =:= 'fsub-d'; AlCase_10 =:= 'fmul-d'; AlCase_10 =:= 'fdiv-d'; AlCase_10 =:= 'fsqrt-d'; AlCase_10 =:= 'fmadd-d'; AlCase_10 =:= 'fmsub-d'; AlCase_10 =:= 'fcmp-d'; AlCase_10 =:= 'fcsel-d'; AlCase_10 =:= 'fmov-dd'; AlCase_10 =:= 'fadd-s'; AlCase_10 =:= 'fsub-s'; AlCase_10 =:= 'fmul-s'; AlCase_10 =:= 'fdiv-s'; AlCase_10 =:= 'fsqrt-s'; AlCase_10 =:= 'fmadd-s'; AlCase_10 =:= 'fmsub-s'; AlCase_10 =:= 'fcmp-s'; AlCase_10 =:= 'fmov-ss'; AlCase_10 =:= 'fcvt-ds'; AlCase_10 =:= 'fcvt-sd'; AlCase_10 =:= 'fcvt-sh'; AlCase_10 =:= 'fcvt-hs' -> nil;
                        AlCase_11 when AlCase_11 =:= 'ldr-d'; AlCase_11 =:= 'ldur-d'; AlCase_11 =:= 'str-d'; AlCase_11 =:= 'stur-d'; AlCase_11 =:= 'ldr-s'; AlCase_11 =:= 'ldur-s'; AlCase_11 =:= 'str-s'; AlCase_11 =:= 'stur-s'; AlCase_11 =:= 'ldr-q'; AlCase_11 =:= 'ldur-q'; AlCase_11 =:= 'str-q'; AlCase_11 =:= 'stur-q' -> ((al_nth(2, Ins) =:= 29) orelse (al_nth(2, Ins) =:= 30));
                        AlCase_12 when AlCase_12 =:= 'fmov-dx'; AlCase_12 =:= 'fmov-sx'; AlCase_12 =:= 'scvtf-dx' -> ((al_nth(2, Ins) =:= 29) orelse (al_nth(2, Ins) =:= 30));
                        AlCase_13 when AlCase_13 =:= 'fmov-xd'; AlCase_13 =:= 'fmov-xs'; AlCase_13 =:= 'fcvtzs-xd' -> ((al_nth(1, Ins) =:= 29) orelse (al_nth(1, Ins) =:= 30));
                        _ -> xa_be_a64_peep_args_has_fp_lr_p(al_cdr(Ins))
                    end
                end
            end
        end
    end.

%% Scan `xs` for pure zero-call leaf frame elision: exactly one `stp x29,x30; mov x29,sp` prologue (with optional
%% empty 16B `sub sp,#16; stur xzr,[x29,#-8]`), matching `ldp x29,x30` epilogue(s), and zero calls or fp/lr/sp uses.
% local
xa_be_a64_pure_leaf_scan(Xs, ProCnt) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> (ProCnt =:= 1);
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            case ((Ins =:= ['stp-pre', 29, 30, 31, -2]) andalso
                (is_list(R1) andalso R1 =/= []) andalso
                (al_car(R1) =:= ['mov-rr', 29, 31])) of
                true -> case (ProCnt =:= 0) of
                    true ->
                        R2 = al_cdr(R1),
                        case ((is_list(R2) andalso R2 =/= []) andalso
                            (al_car(R2) =:= ['sub-i', 31, 31, 16]) andalso
                            al_pairp(al_cdr(R2)) andalso
                            (al_car(al_cdr(R2)) =:= ['stur-x', 31, 29, -8])) of
                            true -> xa_be_a64_pure_leaf_scan(al_cdr(al_cdr(R2)), 1);
                            false -> xa_be_a64_pure_leaf_scan(R2, 1)
                        end;
                    false -> nil
                end;
                false -> case ((Ins =:= ['mov-rr', 31, 29]) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    (al_car(R1) =:= ['ldp-post', 29, 30, 31, 2])) of
                    true -> case (ProCnt =:= 1) of
                        true -> xa_be_a64_pure_leaf_scan(al_cdr(R1), ProCnt);
                        false -> nil
                    end;
                    false -> case (Ins =:= ['ldp-post', 29, 30, 31, 2]) of
                        true -> case (ProCnt =:= 1) of
                            true -> xa_be_a64_pure_leaf_scan(R1, ProCnt);
                            false -> nil
                        end;
                        false -> case al_truthy(xa_be_a64_peep_leaf_unsafe_p(Ins)) of
                            true -> nil;
                            false -> xa_be_a64_pure_leaf_scan(R1, ProCnt)
                        end
                    end
                end
            end
    end.

%% Strip the validated pure zero-call leaf frame (`stp-pre`/`mov-rr 29 31`/optional empty 16B slot and `ldp-post`).
% local
xa_be_a64_pure_leaf_strip(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            case ((Ins =:= ['stp-pre', 29, 30, 31, -2]) andalso
                (is_list(R1) andalso R1 =/= []) andalso
                (al_car(R1) =:= ['mov-rr', 29, 31])) of
                true -> R2 = al_cdr(R1),
                case ((is_list(R2) andalso R2 =/= []) andalso
                    (al_car(R2) =:= ['sub-i', 31, 31, 16]) andalso
                    al_pairp(al_cdr(R2)) andalso
                    (al_car(al_cdr(R2)) =:= ['stur-x', 31, 29, -8])) of
                    true -> xa_be_a64_pure_leaf_strip(al_cdr(al_cdr(R2)), Acc);
                    false -> xa_be_a64_pure_leaf_strip(R2, Acc)
                end;
                false -> case ((Ins =:= ['mov-rr', 31, 29]) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    (al_car(R1) =:= ['ldp-post', 29, 30, 31, 2])) of
                    true -> xa_be_a64_pure_leaf_strip(al_cdr(R1), Acc);
                    false -> case (Ins =:= ['ldp-post', 29, 30, 31, 2]) of
                        true -> xa_be_a64_pure_leaf_strip(R1, Acc);
                        false -> xa_be_a64_pure_leaf_strip(R1, al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% Fold `(add-i d s 1)` / `(neg-r d s)` / `(mvn-r d s)` + `(csel dst a b cc)` into one `csinc`/`csneg`/`csinv`
%% (caller verifies `d == dst` or `d` is dead after `csel`). Returns the fused instruction or nil.
xa_be_a64_peep_fold_csel_op(Ins, Ins1) ->
    Op = al_car(Ins),
    case (not ((al_car(Ins1) =:= csel) andalso (xa_be_a64_cc_code(al_nth(4, Ins1)) < 14))) of
        true -> nil;
        false ->
            Cop = case ((Op =:= 'add-i') andalso (al_nth(3, Ins) =:= 1)) of
                true -> csinc;
                false -> case (Op =:= 'neg-r') of
                    true -> csneg;
                    false -> case (Op =:= 'mvn-r') of
                        true -> csinv;
                        false -> nil
                    end
                end
            end,
            case ((Cop =:= nil orelse Cop =:= []) orelse (not (al_nth(2, Ins) < 31))) of
                true -> nil;
                false ->
                    D = al_nth(1, Ins),
                    S = al_nth(2, Ins),
                    Dst = al_nth(1, Ins1),
                    A = al_nth(2, Ins1),
                    B = al_nth(3, Ins1),
                    Cc = al_nth(4, Ins1),
                    case ((A =:= D) andalso (not (B =:= D)) andalso (B < 31)) of
                        true -> [Cop, Dst, B, S, xa_be_a64_invert_cc(Cc)];
                        false -> case ((B =:= D) andalso (not (A =:= D)) andalso (A < 31)) of
                            true -> [Cop, Dst, A, S, Cc];
                            false -> nil
                        end
                    end
            end
    end.

%% Elide unused `x29`/`x30` prologue/epilogue in pure zero-call `no-tc`+`noguard`+non-counted+non-fp-get leaves;
%% returns `ir` unchanged whenever any call, trap, or `x29`/`x30`/`sp` use exists (preserving all user backtraces).
xa_be_a64_elide_pure_leaf_frame(Ir, NoTcP, NoguardP, CountedP, HasFp) ->
    case (al_truthy(NoTcP) andalso
        al_truthy(NoguardP) andalso
        (not al_truthy(CountedP)) andalso
        (not al_truthy(HasFp)) andalso
        (not al_truthy(xa_be_a64_tier2_in_p(Ir))) andalso
        al_truthy(xa_be_a64_pure_leaf_scan(Ir, 0))) of
        true -> xa_be_a64_pure_leaf_strip(Ir, nil);
        false -> Ir
    end.

%% AIR-L fixture for the NHR analysis: a leaf, a self-recursive fn, a caller of the leaf, an `hp` reader and its caller.
xa_be_a64_nhr_st_src() ->
    "(air-module nhr_st (attrs privileged)\n    (func leaf ((a i64)) -> (i64) (attrs (effects) (caps))\n      (block entry ((a i64)) (= (r i64) (l.add a (i 1))) (ret r)))\n    (func rec ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym rec) a)) (ret r)))\n    (func mid ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym leaf) a)) (ret r)))\n    (func hpr ((a i64)) -> (i64) (attrs (effects hp) (caps) noguard)\n      (block entry ((a i64)) (= (h i64) (l.hp.get)) (ret h)))\n    (func up ((a i64)) -> (i64) (attrs (effects trap hp) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym hpr) a)) (ret r))))".

%% NHR analysis checks: transitive membership, pruning through an `hp` reader, and the local self-recursion check.
xa_be_a64_nhr_selftest() ->
    Pr = xa_air_parse_str(xa_be_a64_nhr_st_src()),
    Funcs = case al_truthy(al_car(Pr)) of
        true -> xa_air_mod_funcs(al_cdr(Pr));
        false -> nil
    end,
    M = xa_be_a64_compute_nhr_fns(Funcs),
    ByName = xa_be_a64_nhr_st_find(Funcs, "rec"),
    MidFn = xa_be_a64_nhr_st_find(Funcs, "mid"),
    case (not (M =:= nil orelse M =:= [])) of
        true ->
            case maps:is_key("leaf", M) of
                true ->
                    case maps:is_key("rec", M) of
                        true ->
                            case maps:is_key("mid", M) of
                                true ->
                                    case (not maps:is_key("hpr", M)) of
                                        true ->
                                            case (not maps:is_key("up", M)) of
                                                true ->
                                                    case al_truthy(xa_be_a64_fn_local_nhr_p(ByName)) of
                                                        true ->
                                                            case (not al_truthy(xa_be_a64_fn_local_nhr_p(MidFn))) of
                                                                true ->
                                                                    case al_truthy(xa_be_a64_rt_nhr_p("rt_b_len")) of
                                                                        true ->
                                                                            ((not al_truthy(xa_be_a64_rt_nhr_p("rt_arena_enter"))) andalso
                                                                                (not al_truthy(xa_be_a64_rt_nhr_p("rt_w1d_in_nursery"))) andalso
                                                                                (not al_truthy(xa_be_a64_rt_nhr_p("rt_alloc"))));
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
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

%% Find the AIR function named `nm` in `funcs` (nil when absent).
xa_be_a64_nhr_st_find(Funcs, Nm) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> nil;
        false -> case (al_str(xa_air_fn_name(al_car(Funcs))) =:= Nm) of
            true -> al_car(Funcs);
            false -> xa_be_a64_nhr_st_find(al_cdr(Funcs), Nm)
        end
    end.

%% f64 constant checks: VFP imm8 encodability (incl. the 2^-3..31 range edges) and the exact `fmov-di` encoding.
xa_be_a64_fconst_selftest() ->
    ((xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(1.0)) =:= 112) andalso
        (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(3.0)) =:= 8) andalso
        (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(-2.5))) =:= 132) andalso
        (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(0.125))) =:= 64) andalso
        (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(31.0)) =:= 63) andalso
        (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(32.0)) =:= -1) andalso
        (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(0.0625))) =:= -1) andalso
        (xa_be_a64_fmov_imm8(0) =:= -1) andalso
        (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(0.1))) =:= -1) andalso
        (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64("inf"))) =:= -1) andalso
        (xa_be_a64_fmov_imm8(xa_be_a64_u64_to_i64(9223372036854775808)) =:= -1) andalso
        (xa_be_a64_inst_word(['fmov-di', 1, 112], 0, nil) =:= 510529537) andalso
        (xa_be_a64_inst_word(['fmov-di', 31, 132], 0, nil) =:= 510693407)).

%% Post-RA peephole checks: self/dead moves, frame reload forwarding (and non-frame refusal), cbz/cbnz fusion only with
%% dead flags on both paths, and `cset` sinking that stops at labels and `r` writers.
xa_be_a64_post_peep_selftest() ->
    ((xa_be_a64_peep_post([['mov-rr', 3, 3], [ret]]) =:= [[ret]]) andalso
        (xa_be_a64_peep_post([['mov-rr', 4, 5], [movz, 4, 1, 0], [ret]]) =:= [[movz, 4, 1, 0], [ret]]) andalso
        (xa_be_a64_peep_post([['mov-rr', 4, 5], ['add-i', 4, 4, 1], [ret]]) =:= [['mov-rr', 4, 5], ['add-i', 4, 4, 1], [ret]]) andalso
        (xa_be_a64_peep_post([['stur-x', 5, 29, -24], ['ldur-x', 5, 29, -24], [ret]]) =:= [['stur-x', 5, 29, -24], [ret]]) andalso
        (xa_be_a64_peep_post([['str-x', 5, 31, 16], ['ldr-x', 6, 31, 16], [ret]]) =:= [['str-x', 5, 31, 16], ['mov-rr', 6, 5], [ret]]) andalso
        (xa_be_a64_peep_post([['stur-x', 5, 0, 8], ['ldur-x', 6, 0, 8], [ret]]) =:= [['stur-x', 5, 0, 8], ['ldur-x', 6, 0, 8], [ret]]) andalso
        (xa_be_a64_peep_post([['stur-x', 5, 29, -8], ['ldur-x', 6, 29, -16], [ret]]) =:= [['stur-x', 5, 29, -8], ['ldur-x', 6, 29, -16], [ret]]) andalso
        (xa_be_a64_peep_post([['cmp-i', 3, 0], [bcond, "eq", 7], [movz, 0, 1, 0], [ret], [lbl, 7], [movz, 0, 2, 0], [ret]]) =:= [[cbz, 3, 7], [movz, 0, 1, 0], [ret], [lbl, 7], [movz, 0, 2, 0], [ret]]) andalso
        (xa_be_a64_peep_post([['cmp-i', 3, 0], [bcond, "ne", 7], [ret], [lbl, 7], [movz, 0, 2, 0], [ret]]) =:= [[cbnz, 3, 7], [ret], [lbl, 7], [movz, 0, 2, 0], [ret]]) andalso
        (xa_be_a64_peep_post([['cmp-i', 3, 0], [bcond, "eq", 7], [ret], [lbl, 7], [cset, 0, "eq"], [ret]]) =:= [['cmp-i', 3, 0], [bcond, "eq", 7], [ret], [lbl, 7], [cset, 0, "eq"], [ret]]) andalso
        (xa_be_a64_peep_post([['cmp-i', 3, 0], [bcond, "ne", 7], [cset, 0, "eq"], [ret], [lbl, 7], [ret]]) =:= [['cmp-i', 3, 0], [bcond, "ne", 7], [cset, 0, "eq"], [ret], [lbl, 7], [ret]]) andalso
        (xa_be_a64_peep_post([['cmp-i', 3, 0], [bcond, "lt", 7], [ret], [lbl, 7], [ret]]) =:= [['cmp-i', 3, 0], [bcond, "lt", 7], [ret], [lbl, 7], [ret]]) andalso
        (xa_be_a64_peep_pre(
            [
                ['fcmp-d', 0, 1],
                [cset, 0, "mi"],
                ['adr-ldr-x', 1, "rt_val_t"],
                [movz, 2, 7, 0],
                ['cmp-i', 0, 0],
                [csel, 0, 1, 2, "ne"]
            ]
        ) =:= [
            ['fcmp-d', 0, 1],
            ['adr-ldr-x', 1, "rt_val_t"],
            [movz, 2, 7, 0],
            [cset, 0, "mi"],
            ['cmp-i', 0, 0],
            [csel, 0, 1, 2, "ne"]
        ]) andalso
        (xa_be_a64_peep_pre([[cset, 0, "mi"], [lbl, 9], [movz, 2, 7, 0], ['cmp-i', 0, 0]]) =:= [[cset, 0, "mi"], [lbl, 9], [movz, 2, 7, 0], ['cmp-i', 0, 0]]) andalso
        (xa_be_a64_peep_pre([[cset, 0, "mi"], [movz, 0, 7, 0], ['cmp-i', 0, 0]]) =:= [[cset, 0, "mi"], [movz, 0, 7, 0], ['cmp-i', 0, 0]]) andalso
        (xa_be_a64_peep_pre([[cset, 0, "eq"], ['add-i', 2, 1, 1], ['cmp-i', 0, 0], [csel, 0, 2, 1, "ne"]]) =:= [['add-i', 2, 1, 1], [cset, 0, "eq"], ['cmp-i', 0, 0], [csel, 0, 2, 1, "ne"]]) andalso
        (xa_be_a64_peep_pre([[cset, 0, "eq"], ['neg-r', 2, 1], ['cmp-i', 0, 0], [csel, 0, 2, 1, "ne"]]) =:= [['neg-r', 2, 1], [cset, 0, "eq"], ['cmp-i', 0, 0], [csel, 0, 2, 1, "ne"]]) andalso
        (xa_be_a64_elide_pure_leaf_frame(
            [
                [lbl, "f"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 16],
                ['stur-x', 31, 29, -8],
                ['add-i', 0, 0, 1],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ],
            true,
            true,
            nil,
            nil
        ) =:= [[lbl, "f"], ['add-i', 0, 0, 1], [ret]]) andalso
        (xa_be_a64_elide_pure_leaf_frame(
            [
                [lbl, "f"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                [bl, "g"],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ],
            true,
            true,
            nil,
            nil
        ) =:= [
            [lbl, "f"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            [bl, "g"],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ]) andalso
        (xa_be_a64_elide_pure_leaf_frame(
            [
                [lbl, "f"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['add-i', 0, 0, 1],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ],
            nil,
            true,
            nil,
            nil
        ) =:= [
            [lbl, "f"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['add-i', 0, 0, 1],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ]) andalso
        (xa_be_a64_peep_pair_ldst([['ldur-x', 1, 29, -16], ['ldur-x', 2, 29, -8], [ret]], nil) =:= [['ldp-off', 1, 2, 29, -2], [ret]]) andalso
        (xa_be_a64_peep_pair_ldst([['str-d', 0, 31, 16], ['str-d', 1, 31, 24], [ret]], nil) =:= [['stp-d-off', 0, 1, 31, 2], [ret]]) andalso
        (xa_be_a64_peep_pair_ldst([['ldr-x', 0, 0, 0], ['ldr-x', 1, 0, 8], [ret]], nil) =:= [['ldr-x', 0, 0, 0], ['ldr-x', 1, 0, 8], [ret]]) andalso
        (xa_be_a64_peep_pair_ldst([['ldr-x', 1, 0, 0], ['ldr-x', 1, 0, 8], [ret]], nil) =:= [['ldr-x', 1, 0, 0], ['ldr-x', 1, 0, 8], [ret]]) andalso
        (xa_be_a64_peep_pair_ldst([['ldr-x', 1, 0, 512], ['ldr-x', 2, 0, 520], [ret]], nil) =:= [['ldr-x', 1, 0, 512], ['ldr-x', 2, 0, 520], [ret]])).

%% Combined P9 AArch64 peephole/NHR/f64-constant selftest returning t, or raising with the failing group's name.
xa_be_a64_p9_peep_selftest() ->
    case (not al_truthy(xa_be_a64_fconst_selftest())) of
        true -> error("a64 P9 f64 constant selftest failed");
        false -> case (not al_truthy(xa_be_a64_post_peep_selftest())) of
            true -> error("a64 P9 post-RA peephole selftest failed");
            false -> case (not al_truthy(xa_be_a64_nhr_selftest())) of
                true -> error("a64 P9 NHR selftest failed");
                false -> true
            end
        end
    end.

% local
% -spec xa_be_a64_hc_imm_weight(any(), any(), any()) -> integer().
xa_be_a64_hc_imm_weight(Op, Idx, C) ->
    case ((not is_number(C)) orelse is_float(C)) of
        true -> 0;
        false -> case (((Op =:= "l.mul") orelse (Op =:= "l.umulh") orelse (Op =:= "l.mulh")) andalso (Idx =:= 1)) of
            true -> case ((C < 0) orelse (C > 65535)) of
                true -> 8;
                false -> case (C > 1) of
                    true -> 3;
                    false -> 0
                end
            end;
            false -> case (((Op =:= "l.udiv") orelse (Op =:= "l.sdiv")) andalso (Idx =:= 0)) of
                true -> case ((C < 0) orelse (C > 65535)) of
                    true -> 6;
                    false -> 0
                end;
                false -> case ((Op =:= "l.add") orelse
                    (Op =:= "l.sub") orelse
                    (Op =:= "l.lt") orelse
                    (Op =:= "l.le") orelse
                    (Op =:= "l.gt") orelse
                    (Op =:= "l.ge") orelse
                    (Op =:= "l.eq") orelse
                    (Op =:= "l.ne")) of
                    true -> case ((C >= 0) andalso (C =< 4095)) of
                        true -> 0;
                        false -> case ((C < 0) orelse (C > 65535)) of
                            true -> 6;
                            false -> 2
                        end
                    end;
                    false -> 0
                end
            end
        end
    end.

% local
% -spec xa_be_a64_hc_add_cnt(any(), integer(), any(), any()) -> any().
xa_be_a64_hc_add_cnt(C, W, CntM, Ks) ->
    case (W =< 0) of
        true -> al_cons(CntM, Ks);
        false ->
            Prev = case maps:is_key(C, CntM) of
                true -> maps:get(C, CntM, nil);
                false -> 0
            end,
            Nks = case (Prev =:= 0) of
                true -> al_cons(C, Ks);
                false -> Ks
            end,
            al_cons(al_put(CntM, C, al_wrap((Prev + W))), Nks)
    end.

% local
% -spec xa_be_a64_hc_count_insts(list(), integer(), integer(), any(), any(), any()) -> any().
xa_be_a64_hc_count_insts(Insts, I, N, Valtbl, CntM, Ks) ->
    case (I >= N) of
        true -> al_cons(CntM, Ks);
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            Dsts = xa_air_inst_dsts(Ins),
            I64Ok = ((is_list(Dsts) andalso Dsts =/= []) andalso
                ((al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") orelse
                    ((al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "b1") andalso
                        (is_list(Args) andalso Args =/= []) andalso
                        al_pairp(al_cdr(Args)) andalso
                        (al_str(xa_air_v_op_type(al_nth(0, Args), Valtbl)) =:= "i64") andalso
                        (al_str(xa_air_v_op_type(al_nth(1, Args), Valtbl)) =:= "i64")))),
            case ((not al_truthy(I64Ok)) orelse
                (not (is_list(Args) andalso Args =/= [])) orelse
                (not al_pairp(al_cdr(Args))) orelse
                ((Op =:= "l.add") andalso (al_nth(1, Args) =:= ['imm-i', 0]))) of
                true -> xa_be_a64_hc_count_insts(Insts, al_wrap((I + 1)), N, Valtbl, CntM, Ks);
                false ->
                    A0 = al_nth(0, Args),
                    A1 = al_nth(1, Args),
                    R0 = case (xa_air_v_op_tag(A0) =:= 'imm-i') of
                        true ->
                            xa_be_a64_hc_add_cnt(
                                xa_air_v_op_arg1(A0),
                                xa_be_a64_hc_imm_weight(Op, 0, xa_air_v_op_arg1(A0)),
                                CntM,
                                Ks
                            );
                        false -> al_cons(CntM, Ks)
                    end,
                    R1 = case (xa_air_v_op_tag(A1) =:= 'imm-i') of
                        true ->
                            xa_be_a64_hc_add_cnt(
                                xa_air_v_op_arg1(A1),
                                xa_be_a64_hc_imm_weight(Op, 1, xa_air_v_op_arg1(A1)),
                                al_car(R0),
                                al_cdr(R0)
                            );
                        false -> R0
                    end,
                    xa_be_a64_hc_count_insts(Insts, al_wrap((I + 1)), N, Valtbl, al_car(R1), al_cdr(R1))
            end
    end.

% local
xa_be_a64_hc_count_blks(Bids, Bm, Valtbl, CntM, Ks) ->
    case (Bids =:= nil orelse Bids =:= []) of
        true -> al_cons(CntM, Ks);
        false ->
            Iv = maps:get(al_car(Bids), Bm, nil),
            R = xa_be_a64_hc_count_insts(Iv, 0, al_len(Iv), Valtbl, CntM, Ks),
            xa_be_a64_hc_count_blks(al_cdr(Bids), Bm, Valtbl, al_car(R), al_cdr(R))
    end.

% local
% -spec xa_be_a64_hc_pick_best(any(), any(), any(), any(), integer()) -> any().
xa_be_a64_hc_pick_best(Ks, CntM, Taken, BestK, BestW) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> BestK;
        false ->
            K = al_car(Ks),
            W = maps:get(K, CntM, nil),
            case ((not maps:is_key(K, Taken)) andalso (W > BestW)) of
                true -> xa_be_a64_hc_pick_best(al_cdr(Ks), CntM, Taken, K, W);
                false -> xa_be_a64_hc_pick_best(al_cdr(Ks), CntM, Taken, BestK, BestW)
            end
    end.

% local
% -spec xa_be_a64_hc_pick_n(any(), any(), any(), integer(), integer(), any(), any()) -> any().
xa_be_a64_hc_pick_n(Ks, CntM, Valtbl, Rem, Id, Km, InsAcc) ->
    case (Rem =< 0) of
        true -> [Km, lists:reverse(InsAcc), Id];
        false ->
            Bk = xa_be_a64_hc_pick_best(Ks, CntM, Km, nil, 3),
            case (Bk =:= nil orelse Bk =:= []) of
                true -> [Km, lists:reverse(InsAcc), Id];
                false ->
                    Fr = xa_air_opt_fresh_var("_a64k_", Id, Valtbl),
                    Vn = al_car(Fr),
                    Mi = xa_air_mk_inst([[Vn, "i64"]], "l.add", [['imm-i', Bk], ['imm-i', 0]], nil, nil, nil),
                    xa_be_a64_hc_pick_n(
                        Ks,
                        CntM,
                        Valtbl,
                        al_wrap((Rem - 1)),
                        al_cdr(Fr),
                        al_put(Km, Bk, Vn),
                        al_cons(Mi, InsAcc)
                    )
            end
    end.

% local
% -spec xa_be_a64_hc_rw_insts(list(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_be_a64_hc_rw_insts(Insts, I, N, Valtbl, Km, Acc, Chg) ->
    case (I >= N) of
        true ->
            case al_truthy(Chg) of
                true -> xa_air_list_to_vec(lists:reverse(Acc));
                false -> nil
            end;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            Dsts = xa_air_inst_dsts(Ins),
            I64Ok = ((is_list(Dsts) andalso Dsts =/= []) andalso
                ((al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") orelse
                    ((al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "b1") andalso
                        (is_list(Args) andalso Args =/= []) andalso
                        al_pairp(al_cdr(Args)) andalso
                        (al_str(xa_air_v_op_type(al_nth(0, Args), Valtbl)) =:= "i64") andalso
                        (al_str(xa_air_v_op_type(al_nth(1, Args), Valtbl)) =:= "i64")))),
            case ((not al_truthy(I64Ok)) orelse
                (not (is_list(Args) andalso Args =/= [])) orelse
                (not al_pairp(al_cdr(Args))) orelse
                ((Op =:= "l.add") andalso (al_nth(1, Args) =:= ['imm-i', 0]))) of
                true -> xa_be_a64_hc_rw_insts(Insts, al_wrap((I + 1)), N, Valtbl, Km, al_cons(Ins, Acc), Chg);
                false ->
                    A0 = al_nth(0, Args),
                    A1 = al_nth(1, Args),
                    H0 = ((xa_air_v_op_tag(A0) =:= 'imm-i') andalso
                        (xa_be_a64_hc_imm_weight(Op, 0, xa_air_v_op_arg1(A0)) > 0) andalso
                        maps:is_key(xa_air_v_op_arg1(A0), Km)),
                    H1 = ((xa_air_v_op_tag(A1) =:= 'imm-i') andalso
                        (xa_be_a64_hc_imm_weight(Op, 1, xa_air_v_op_arg1(A1)) > 0) andalso
                        maps:is_key(xa_air_v_op_arg1(A1), Km)),
                    case (al_truthy(H0) orelse al_truthy(H1)) of
                        true ->
                            Na0 = case al_truthy(H0) of
                                true -> [var, maps:get(xa_air_v_op_arg1(A0), Km, nil)];
                                false -> A0
                            end,
                            Na1 = case al_truthy(H1) of
                                true -> [var, maps:get(xa_air_v_op_arg1(A1), Km, nil)];
                                false -> A1
                            end,
                            Nins = xa_air_mk_inst(
                                Dsts,
                                xa_air_inst_op(Ins),
                                [Na0 | al_cons(Na1, al_cdr(al_cdr(Args)))],
                                xa_air_inst_facts(Ins),
                                xa_air_inst_src(Ins),
                                xa_air_inst_attrs(Ins)
                            ),
                            xa_be_a64_hc_rw_insts(Insts, al_wrap((I + 1)), N, Valtbl, Km, al_cons(Nins, Acc), true);
                        false -> xa_be_a64_hc_rw_insts(Insts, al_wrap((I + 1)), N, Valtbl, Km, al_cons(Ins, Acc), Chg)
                    end
            end
    end.

% local
xa_be_a64_hc_rw_blks(Bids, Bm, Valtbl, Km) ->
    case (Bids =:= nil orelse Bids =:= []) of
        true -> Bm;
        false ->
            B = al_car(Bids),
            Iv = maps:get(B, Bm, nil),
            Nv = xa_be_a64_hc_rw_insts(Iv, 0, al_len(Iv), Valtbl, Km, nil, nil),
            xa_be_a64_hc_rw_blks(
                al_cdr(Bids),
                case (Nv =:= nil orelse Nv =:= []) of
                    true -> Bm;
                    false -> al_put(Bm, B, Nv)
                end,
                Valtbl,
                Km
            )
    end.

% local
% -spec xa_be_a64_hc_loops(any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_be_a64_hc_loops(Hdrs, Hm, PredsM, Rn, Rpo, Blocks, Blkidx, Valtbl, Bm, EntryIns, Id, Chg) ->
    case (Hdrs =:= nil orelse Hdrs =:= []) of
        true -> [Bm, EntryIns, Id, Chg];
        false ->
            H = al_car(Hdrs),
            Li = xa_air_opt_licm_loop_info(H, Hm, PredsM, Rn, Rpo, Bm, Blocks, Blkidx, Valtbl),
            Bids = al_nth(1, Li),
            Pre = al_nth(2, Li),
            case ((Pre =:= nil orelse Pre =:= []) orelse (not al_truthy(xa_air_opt_lh_loop_safe_p(Bids, Bm)))) of
                true -> xa_be_a64_hc_loops(al_cdr(Hdrs), Hm, PredsM, Rn, Rpo, Blocks, Blkidx, Valtbl, Bm, EntryIns, Id, Chg);
                false ->
                    Cr = xa_be_a64_hc_count_blks(Bids, Bm, Valtbl, #{}, nil),
                    Pr = xa_be_a64_hc_pick_n(al_cdr(Cr), al_car(Cr), Valtbl, 6, Id, #{}, nil),
                    Km = al_nth(0, Pr),
                    Pins = al_nth(1, Pr),
                    case (Pins =:= nil orelse Pins =:= []) of
                        true ->
                            xa_be_a64_hc_loops(
                                al_cdr(Hdrs),
                                Hm,
                                PredsM,
                                Rn,
                                Rpo,
                                Blocks,
                                Blkidx,
                                Valtbl,
                                Bm,
                                EntryIns,
                                al_nth(2, Pr),
                                Chg
                            );
                        false ->
                            Bm1 = xa_be_a64_hc_rw_blks(Bids, Bm, Valtbl, Km),
                            case (Pre =:= entry) of
                                true ->
                                    xa_be_a64_hc_loops(
                                        al_cdr(Hdrs),
                                        Hm,
                                        PredsM,
                                        Rn,
                                        Rpo,
                                        Blocks,
                                        Blkidx,
                                        Valtbl,
                                        Bm1,
                                        xa_append_fast(EntryIns, Pins),
                                        al_nth(2, Pr),
                                        true
                                    );
                                false ->
                                    Pv = maps:get(Pre, Bm1, nil),
                                    Npv = xa_air_opt_licm_vec_append(Pv, 0, al_len(Pv), Pins, nil),
                                    xa_be_a64_hc_loops(
                                        al_cdr(Hdrs),
                                        Hm,
                                        PredsM,
                                        Rn,
                                        Rpo,
                                        Blocks,
                                        Blkidx,
                                        Valtbl,
                                        al_put(Bm1, Pre, Npv),
                                        EntryIns,
                                        al_nth(2, Pr),
                                        true
                                    )
                            end
                    end
            end
    end.

%% Hoist up to 6 multi-instruction / >12-bit immediates out of call-free natural loops on AArch64.
xa_be_a64_hoist_loop_consts(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> 0
    end,
    Blkidx = xa_air_fn_blkidx(Fn),
    case ((Nb =< 1) orelse
        (Blkidx =:= nil orelse Blkidx =:= []) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "isr")) orelse
        (not al_truthy(xa_air_opt_licm_has_retreat_p(Blocks, 0, Nb, Blkidx))) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb)) orelse
        al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, Nb, nil), Blocks))) of
        true -> Fn;
        false ->
            Valtbl = xa_air_fn_valtbl(Fn),
            Pri = xa_air_opt_blks_pri(Blocks, Blkidx),
            PredsM = al_nth(0, Pri),
            Rpo = al_nth(1, Pri),
            Idom = al_nth(2, Pri),
            Hm = xa_air_opt_licm_backedges(Rpo, Blocks, Blkidx, Idom, #{}),
            case (al_len(Hm) =:= 0) of
                true -> Fn;
                false ->
                    Rn = xa_air_opt_build_rpo_num(Rpo, 0, #{}),
                    Bm0 = xa_air_opt_licm_bm_init(Blocks, 0, Nb, #{}),
                    Hdrs = xa_air_opt_licm_headers(Rpo, Hm, nil),
                    Res = xa_be_a64_hc_loops(Hdrs, Hm, PredsM, Rn, Rpo, Blocks, Blkidx, Valtbl, Bm0, nil, 0, nil),
                    case (not al_truthy(al_nth(3, Res))) of
                        true -> Fn;
                        false ->
                            Blks = xa_air_opt_licm_blks_from_bm(Blocks, 0, Nb, al_nth(0, Res), nil),
                            Blks2 = case al_null(al_nth(1, Res)) of
                                true -> Blks;
                                false -> xa_air_opt_licm_entry_pre(Blks, al_nth(1, Res), Blkidx, Valtbl)
                            end,
                            xa_air_opt_rebuild_fn(Fn, xa_air_list_to_vec(Blks2))
                    end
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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

