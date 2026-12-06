% [Alien pure view (erlang) | 86 fns, 0 structs | 4 effectful]
-module(alien_mod).
-export([xav_a64_priv_op_p/1, xav_a64_check_inst_op/4, xav_a64_local_lbl_p/1, xav_a64_trap_lbl_p/1, xav_a64_target_policy_err/5, xav_a64_verify_fn/3, xav_a64_verify_form_rt/2, xav_a64_verify_air_file_rt/2, xav_a64_verify_lisp_rt/6, xav_a64_verify_s_lisp_rt/5, xav_a64_run_file_mode/3]).

%% Return true when `x` is a fixnum integer (not a float or BigInt).
% local
% -spec xav_a64_fx_p(any()) -> boolean().
xav_a64_fx_p(X) ->
    fixnump(X).

%% Return true when `r` is a valid AArch64 register index in `0..31`.
% local
% -spec xav_a64_reg31_p(any()) -> boolean().
xav_a64_reg31_p(R) ->
    case al_truthy(fixnump(R)) of true -> ((R >= 0) andalso (R =< 31)); false -> nil end.

%% Return true when `r` is a valid non-SP/XZR GPR index in `0..30`.
% local
% -spec xav_a64_gpr30_p(any()) -> boolean().
xav_a64_gpr30_p(R) ->
    case al_truthy(fixnump(R)) of true -> ((R >= 0) andalso (R =< 30)); false -> nil end.

%% Return true when `cc` is a valid ARMv8 condition code string.
% local
% -spec xav_a64_cc_p(any()) -> boolean().
xav_a64_cc_p(Cc) ->
    (is_list(Cc) andalso
        ((Cc =:= "eq") orelse
            (Cc =:= "e") orelse
            (Cc =:= "ne") orelse
            (Cc =:= "cs") orelse
            (Cc =:= "hs") orelse
            (Cc =:= "ae") orelse
            (Cc =:= "cc") orelse
            (Cc =:= "lo") orelse
            (Cc =:= "b") orelse
            (Cc =:= "mi") orelse
            (Cc =:= "s") orelse
            (Cc =:= "pl") orelse
            (Cc =:= "ns") orelse
            (Cc =:= "vs") orelse
            (Cc =:= "o") orelse
            (Cc =:= "vc") orelse
            (Cc =:= "no") orelse
            (Cc =:= "hi") orelse
            (Cc =:= "a") orelse
            (Cc =:= "ls") orelse
            (Cc =:= "be") orelse
            (Cc =:= "ge") orelse
            (Cc =:= "lt") orelse
            (Cc =:= "l") orelse
            (Cc =:= "gt") orelse
            (Cc =:= "g") orelse
            (Cc =:= "le") orelse
            (Cc =:= "al"))).

%% Return true when `op` is a forbidden privileged, exception, system-register, PAC/BTI, or cache-maintenance mnemonic.
% -spec xav_a64_priv_op_p(any()) -> boolean().
xav_a64_priv_op_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= svc; AlCase_1 =:= hvc; AlCase_1 =:= smc; AlCase_1 =:= eret; AlCase_1 =:= msr; AlCase_1 =:= mrs; AlCase_1 =:= 'msr-tpidr'; AlCase_1 =:= 'mrs-tpidr'; AlCase_1 =:= 'mrs-ctr-el0'; AlCase_1 =:= 'mrs-cntvct'; AlCase_1 =:= 'dc-cvau'; AlCase_1 =:= 'dc-zva'; AlCase_1 =:= 'dc-civac'; AlCase_1 =:= 'dc-cvac'; AlCase_1 =:= 'ic-ivau'; AlCase_1 =:= 'ic-iallu'; AlCase_1 =:= sys; AlCase_1 =:= sysl; AlCase_1 =:= at; AlCase_1 =:= tlbi; AlCase_1 =:= paciasp; AlCase_1 =:= autiasp; AlCase_1 =:= pacibsp; AlCase_1 =:= autibsp; AlCase_1 =:= pacia; AlCase_1 =:= autia; AlCase_1 =:= pacib; AlCase_1 =:= autib; AlCase_1 =:= bti; AlCase_1 =:= retaa; AlCase_1 =:= retab; AlCase_1 =:= braa; AlCase_1 =:= brab; AlCase_1 =:= blraa; AlCase_1 =:= blrab; AlCase_1 =:= xpaclri -> true;
        _ -> nil
    end.

%% Return true when `arr` is an encodable NEON arrangement for vector opcode `op`.
% local
% -spec xav_a64_v_arr_p(any(), any()) -> boolean().
xav_a64_v_arr_p(Op, Arr) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'v-fadd'; AlCase_1 =:= 'v-fmul'; AlCase_1 =:= 'v-fmla'; AlCase_1 =:= 'v-fcmeq'; AlCase_1 =:= 'v-fcmgt' -> ((Arr =:= s2) orelse (Arr =:= s4) orelse (Arr =:= d2));
        AlCase_2 when AlCase_2 =:= 'v-mul'; AlCase_2 =:= 'v-mla' -> ((Arr =:= b8) orelse
            (Arr =:= b16) orelse
            (Arr =:= h4) orelse
            (Arr =:= h8) orelse
            (Arr =:= s2) orelse
            (Arr =:= s4));
        AlCase_3 when AlCase_3 =:= 'v-addv'; AlCase_3 =:= 'v-sminv'; AlCase_3 =:= 'v-smaxv' -> ((Arr =:= b8) orelse (Arr =:= b16) orelse (Arr =:= h4) orelse (Arr =:= h8) orelse (Arr =:= s4));
        'v-orr' -> ((Arr =:= b8) orelse (Arr =:= b16));
        _ -> ((Arr =:= b8) orelse
            (Arr =:= b16) orelse
            (Arr =:= h4) orelse
            (Arr =:= h8) orelse
            (Arr =:= s2) orelse
            (Arr =:= s4) orelse
            (Arr =:= d2))
    end.

%% Return the element bit-width for a NEON arrangement symbol, or 0 if invalid.
% local
% -spec xav_a64_v_ebits(any()) -> integer().
xav_a64_v_ebits(Arr) ->
    case Arr of
        AlCase_1 when AlCase_1 =:= b8; AlCase_1 =:= b16 -> 8;
        AlCase_2 when AlCase_2 =:= h4; AlCase_2 =:= h8 -> 16;
        AlCase_3 when AlCase_3 =:= s2; AlCase_3 =:= s4 -> 32;
        d2 -> 64;
        _ -> 0
    end.

%% Return true when `idx` is a valid lane index for `ebits`-bit elements inside a 128-bit NEON register.
% local
% -spec xav_a64_v_lane_p(integer(), any()) -> boolean().
xav_a64_v_lane_p(Ebits, Idx) ->
    case al_truthy(fixnump(Idx)) of
        true ->
            ((Idx >= 0) andalso
                (Idx =< case Ebits of
                    8 -> 15;
                    16 -> 7;
                    32 -> 3;
                    64 -> 1;
                    _ -> -1
                end));
        false -> nil
    end.

%% Return scaled byte alignment for a scaled AArch64 load/store mnemonic.
% local
% -spec xav_a64_mem_scale(any()) -> integer().
xav_a64_mem_scale(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'str-d' -> 8;
        AlCase_2 when AlCase_2 =:= 'ldr-w'; AlCase_2 =:= 'str-w'; AlCase_2 =:= 'ldrsw-x'; AlCase_2 =:= 'ldr-s'; AlCase_2 =:= 'str-s' -> 4;
        AlCase_3 when AlCase_3 =:= 'ldr-h'; AlCase_3 =:= 'str-h'; AlCase_3 =:= 'ldrsh-x' -> 2;
        AlCase_4 when AlCase_4 =:= 'ldr-q'; AlCase_4 =:= 'str-q' -> 16;
        _ -> 1
    end.

%% Validate operands for AArch64 instruction group 1 (ALU, bitfield, select, scalar/vector memory).
% local
% -spec xav_a64_chk_inst_g1(list(), string(), integer(), any()) -> string().
xav_a64_chk_inst_g1(Ins, FnName, Idx, Op) ->
    N = xav_list_len(Ins),
    case Op of
        lbl -> case ((N =:= 2) andalso (not al_null(al_nth(1, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid lbl")
        end;
        AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= movk; AlCase_1 =:= movn -> case ((N =:= 4) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(2, Ins))) andalso
            (al_nth(2, Ins) >= 0) andalso
            (al_nth(2, Ins) =< 65535) andalso
            al_truthy(xav_a64_fx_p(al_nth(3, Ins))) andalso
            (al_nth(3, Ins) >= 0) andalso
            (al_nth(3, Ins) =< 3)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid movw operand")
        end;
        AlCase_2 when AlCase_2 =:= 'mov-rr'; AlCase_2 =:= 'mvn-r'; AlCase_2 =:= 'neg-r'; AlCase_2 =:= clz; AlCase_2 =:= rbit; AlCase_2 =:= rev; AlCase_2 =:= rev32; AlCase_2 =:= 'fsqrt-d'; AlCase_2 =:= 'fmov-dd'; AlCase_2 =:= 'fmov-dx'; AlCase_2 =:= 'fmov-xd'; AlCase_2 =:= 'scvtf-dx'; AlCase_2 =:= 'fcvtzs-xd'; AlCase_2 =:= 'fsqrt-s'; AlCase_2 =:= 'fmov-ss'; AlCase_2 =:= 'fmov-sx'; AlCase_2 =:= 'fmov-xs'; AlCase_2 =:= 'fcvt-ds'; AlCase_2 =:= 'fcvt-sd'; AlCase_2 =:= 'cnt-8b'; AlCase_2 =:= 'addv-8b'; AlCase_2 =:= 'ldar-x'; AlCase_2 =:= 'stlr-x'; AlCase_2 =:= 'ldar-w'; AlCase_2 =:= 'stlr-w'; AlCase_2 =:= 'ldar-h'; AlCase_2 =:= 'stlr-h'; AlCase_2 =:= 'ldar-b'; AlCase_2 =:= 'stlr-b'; AlCase_2 =:= 'ldaxr-x'; AlCase_2 =:= 'ldaxr-w'; AlCase_2 =:= 'ldaxr-h'; AlCase_2 =:= 'ldaxr-b'; AlCase_2 =:= 'fcmp-d'; AlCase_2 =:= 'fcmp-s'; AlCase_2 =:= 'cmp-r'; AlCase_2 =:= 'cmp-sp'; AlCase_2 =:= 'cmp-r-asr63'; AlCase_2 =:= 'tst-r' -> case ((N =:= 3) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid 2-reg operand")
        end;
        AlCase_3 when AlCase_3 =:= 'stlxr-x'; AlCase_3 =:= 'stlxr-w'; AlCase_3 =:= 'stlxr-h'; AlCase_3 =:= 'stlxr-b' -> case ((N =:= 4) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            (not (al_nth(1, Ins) =:= al_nth(2, Ins))) andalso
            (not (al_nth(1, Ins) =:= al_nth(3, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid stlxr operand")
        end;
        AlCase_4 when AlCase_4 =:= 'add-r'; AlCase_4 =:= 'adds-r'; AlCase_4 =:= 'sub-r'; AlCase_4 =:= 'subs-r'; AlCase_4 =:= 'add-ext'; AlCase_4 =:= 'sub-ext'; AlCase_4 =:= 'and-r'; AlCase_4 =:= 'bic-r'; AlCase_4 =:= 'orr-r'; AlCase_4 =:= 'eor-r'; AlCase_4 =:= 'orn-r'; AlCase_4 =:= mul; AlCase_4 =:= smulh; AlCase_4 =:= umulh; AlCase_4 =:= sdiv; AlCase_4 =:= udiv; AlCase_4 =:= lslv; AlCase_4 =:= lsrv; AlCase_4 =:= asrv; AlCase_4 =:= rorv; AlCase_4 =:= rorv32; AlCase_4 =:= 'fadd-d'; AlCase_4 =:= 'fsub-d'; AlCase_4 =:= 'fmul-d'; AlCase_4 =:= 'fdiv-d'; AlCase_4 =:= 'fadd-s'; AlCase_4 =:= 'fsub-s'; AlCase_4 =:= 'fmul-s'; AlCase_4 =:= 'fdiv-s'; AlCase_4 =:= crc32cb; AlCase_4 =:= crc32ch; AlCase_4 =:= crc32cw; AlCase_4 =:= crc32cx; AlCase_4 =:= 'v-sha256h'; AlCase_4 =:= 'v-sha256h2'; AlCase_4 =:= 'v-sha256su1'; AlCase_4 =:= 'casal-x'; AlCase_4 =:= 'casal-w'; AlCase_4 =:= 'casal-h'; AlCase_4 =:= 'casal-b'; AlCase_4 =:= 'ldaddal-x'; AlCase_4 =:= 'ldaddal-w'; AlCase_4 =:= 'ldaddal-h'; AlCase_4 =:= 'ldaddal-b'; AlCase_4 =:= 'swpal-x'; AlCase_4 =:= 'swpal-w'; AlCase_4 =:= 'swpal-h'; AlCase_4 =:= 'swpal-b'; AlCase_4 =:= 'ldsetal-x'; AlCase_4 =:= 'ldsetal-w'; AlCase_4 =:= 'ldclral-x'; AlCase_4 =:= 'ldclral-w' -> case ((N =:= 4) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid 3-reg operand")
        end;
        AlCase_5 when AlCase_5 =:= 'add-r-lsl'; AlCase_5 =:= 'add-r-lsr'; AlCase_5 =:= 'add-r-asr'; AlCase_5 =:= 'sub-r-lsl'; AlCase_5 =:= 'sub-r-lsr'; AlCase_5 =:= 'sub-r-asr'; AlCase_5 =:= 'and-r-lsl'; AlCase_5 =:= 'and-r-lsr'; AlCase_5 =:= 'and-r-asr'; AlCase_5 =:= 'orr-r-lsl'; AlCase_5 =:= 'orr-r-lsr'; AlCase_5 =:= 'orr-r-asr'; AlCase_5 =:= 'eor-r-lsl'; AlCase_5 =:= 'eor-r-lsr'; AlCase_5 =:= 'eor-r-asr' -> case ((N =:= 5) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(4, Ins))) andalso
            (al_nth(4, Ins) >= 0) andalso
            (al_nth(4, Ins) =< 63)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid shifted 3-reg operand")
        end;
        AlCase_6 when AlCase_6 =:= 'cmp-r-lsl'; AlCase_6 =:= 'cmp-r-lsr'; AlCase_6 =:= 'cmp-r-asr'; AlCase_6 =:= 'tst-r-lsl'; AlCase_6 =:= 'tst-r-lsr'; AlCase_6 =:= 'tst-r-asr' -> case ((N =:= 4) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(3, Ins))) andalso
            (al_nth(3, Ins) >= 0) andalso
            (al_nth(3, Ins) =< 63)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid shifted cmp/tst operand")
        end;
        AlCase_7 when AlCase_7 =:= msub; AlCase_7 =:= madd; AlCase_7 =:= 'fmadd-d'; AlCase_7 =:= 'fmadd-s'; AlCase_7 =:= 'fmsub-d'; AlCase_7 =:= 'fmsub-s' -> case ((N =:= 5) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(4, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid 4-reg operand")
        end;
        AlCase_8 when AlCase_8 =:= 'add-i'; AlCase_8 =:= 'add-i12'; AlCase_8 =:= 'sub-i'; AlCase_8 =:= 'sub-i12'; AlCase_8 =:= 'adds-i'; AlCase_8 =:= 'adds-i12'; AlCase_8 =:= 'subs-i'; AlCase_8 =:= 'subs-i12' -> case ((N =:= 4) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(3, Ins))) andalso
            (al_nth(3, Ins) >= 0) andalso
            (al_nth(3, Ins) =< 4095)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid imm12 operand")
        end;
        AlCase_9 when AlCase_9 =:= 'cmp-i'; AlCase_9 =:= 'cmp-i12'; AlCase_9 =:= 'cmn-i'; AlCase_9 =:= 'cmn-i12' -> case ((N =:= 3) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(2, Ins))) andalso
            (al_nth(2, Ins) >= 0) andalso
            (al_nth(2, Ins) =< 4095)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid cmp-i operand")
        end;
        'ccmp-i' -> case ((N =:= 5) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(2, Ins))) andalso
            (al_nth(2, Ins) >= 0) andalso
            (al_nth(2, Ins) =< 31) andalso
            al_truthy(xav_a64_fx_p(al_nth(3, Ins))) andalso
            (al_nth(3, Ins) >= 0) andalso
            (al_nth(3, Ins) =< 15) andalso
            al_truthy(xav_a64_cc_p(al_nth(4, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid ccmp-i operand")
        end;
        AlCase_10 when AlCase_10 =:= 'ror-i32'; AlCase_10 =:= 'ror-i64' -> Lim = case (Op =:= 'ror-i32') of
            true -> 31;
            false -> 63
        end,
        case ((N =:= 4) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(3, Ins))) andalso
            (al_nth(3, Ins) >= 0) andalso
            (al_nth(3, Ins) =< Lim)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid rotate operand")
        end;
        AlCase_11 when AlCase_11 =:= 'and-bm'; AlCase_11 =:= 'orr-bm'; AlCase_11 =:= 'eor-bm'; AlCase_11 =:= 'and-bm0'; AlCase_11 =:= 'orr-bm0'; AlCase_11 =:= 'eor-bm0' -> case ((N =:= 5) andalso
            al_truthy(xav_a64_gpr30_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(3, Ins))) andalso
            (al_nth(3, Ins) >= 0) andalso
            (al_nth(3, Ins) =< 63) andalso
            al_truthy(xav_a64_fx_p(al_nth(4, Ins))) andalso
            (al_nth(4, Ins) >= 0) andalso
            (al_nth(4, Ins) =< 63)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid logical bitmask operand (rd=31 writes sp)")
        end;
        AlCase_12 when AlCase_12 =:= ubfm; AlCase_12 =:= sbfm -> case ((N =:= 5) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(3, Ins))) andalso
            (al_nth(3, Ins) >= 0) andalso
            (al_nth(3, Ins) =< 63) andalso
            al_truthy(xav_a64_fx_p(al_nth(4, Ins))) andalso
            (al_nth(4, Ins) >= 0) andalso
            (al_nth(4, Ins) =< 63)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid bitfield operand")
        end;
        AlCase_13 when AlCase_13 =:= 'tst-bm'; AlCase_13 =:= 'tst-bm0' -> case ((N =:= 4) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(2, Ins))) andalso
            (al_nth(2, Ins) >= 0) andalso
            (al_nth(2, Ins) =< 63) andalso
            al_truthy(xav_a64_fx_p(al_nth(3, Ins))) andalso
            (al_nth(3, Ins) >= 0) andalso
            (al_nth(3, Ins) =< 63)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid tst-bm operand")
        end;
        AlCase_14 when AlCase_14 =:= csel; AlCase_14 =:= csinc; AlCase_14 =:= csinv; AlCase_14 =:= csneg; AlCase_14 =:= 'fcsel-d' -> case ((N =:= 5) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            al_truthy(xav_a64_cc_p(al_nth(4, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid csel operand")
        end;
        cset -> case ((N =:= 3) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_cc_p(al_nth(2, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid cset operand")
        end;
        _ -> xav_a64_chk_inst_g2(Ins, FnName, Idx, Op, N)
    end.

%% Validate operands for AArch64 instruction group 2 (loads/stores, pairs, branches, barriers, NEON).
% local
% -spec xav_a64_chk_inst_g2(list(), string(), integer(), any(), integer()) -> string().
xav_a64_chk_inst_g2(Ins, FnName, Idx, Op, N) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'stur-w'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'stur-h'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'stur-b'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'stur-d'; AlCase_1 =:= 'ldur-s'; AlCase_1 =:= 'stur-s'; AlCase_1 =:= 'ldur-q'; AlCase_1 =:= 'stur-q' -> case ((N =:= 4) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(3, Ins))) andalso
            (al_nth(3, Ins) >= -256) andalso
            (al_nth(3, Ins) =< 255)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid unscaled mem simm9 operand")
        end;
        AlCase_2 when AlCase_2 =:= 'ldr-x'; AlCase_2 =:= 'str-x'; AlCase_2 =:= 'ldr-w'; AlCase_2 =:= 'str-w'; AlCase_2 =:= 'ldrsw-x'; AlCase_2 =:= 'ldr-h'; AlCase_2 =:= 'str-h'; AlCase_2 =:= 'ldrsh-x'; AlCase_2 =:= 'ldr-b'; AlCase_2 =:= 'str-b'; AlCase_2 =:= 'ldrsb-x'; AlCase_2 =:= 'ldr-d'; AlCase_2 =:= 'str-d'; AlCase_2 =:= 'ldr-s'; AlCase_2 =:= 'str-s'; AlCase_2 =:= 'ldr-q'; AlCase_2 =:= 'str-q' -> Sc = xav_a64_mem_scale(Op),
        case ((N =:= 4) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(3, Ins))) andalso
            (al_nth(3, Ins) >= 0) andalso
            (al_nth(3, Ins) =< al_wrap((4095 * Sc))) andalso
            (al_mod(al_nth(3, Ins), Sc) =:= 0)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid scaled mem operand")
        end;
        AlCase_3 when AlCase_3 =:= 'ldr-rx'; AlCase_3 =:= 'str-rx'; AlCase_3 =:= 'ldr-rw'; AlCase_3 =:= 'str-rw'; AlCase_3 =:= 'ldrsw-rx'; AlCase_3 =:= 'ldr-rh'; AlCase_3 =:= 'str-rh'; AlCase_3 =:= 'ldrsh-rx'; AlCase_3 =:= 'ldr-rb'; AlCase_3 =:= 'str-rb'; AlCase_3 =:= 'ldrsb-rx'; AlCase_3 =:= 'ldr-rd'; AlCase_3 =:= 'str-rd'; AlCase_3 =:= 'ldr-rs'; AlCase_3 =:= 'str-rs'; AlCase_3 =:= 'ldr-rq'; AlCase_3 =:= 'str-rq' -> case ((N =:= 5) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(4, Ins))) andalso
            ((al_nth(4, Ins) =:= 0) orelse (al_nth(4, Ins) =:= 1))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid reg-offset mem operand")
        end;
        'stp-pre' -> case (not ((N =:= 5) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(4, Ins))) andalso
            (al_nth(4, Ins) >= -64) andalso
            (al_nth(4, Ins) =< 63))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid stp-pre operand");
            false -> case (not (al_nth(3, Ins) =:= 31)) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden stp-pre writeback on non-sp base x" ++ al_str(al_nth(3, Ins)));
                false -> ""
            end
        end;
        AlCase_4 when AlCase_4 =:= 'stp-off'; AlCase_4 =:= 'stp-d-off'; AlCase_4 =:= 'stp-q-off' -> case ((N =:= 5) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(4, Ins))) andalso
            (al_nth(4, Ins) >= -64) andalso
            (al_nth(4, Ins) =< 63)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid stp pair operand")
        end;
        'ldp-post' -> case (not ((N =:= 5) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            (not (al_nth(1, Ins) =:= al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(4, Ins))) andalso
            (al_nth(4, Ins) >= -64) andalso
            (al_nth(4, Ins) =< 63))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid ldp-post operand");
            false -> case (not (al_nth(3, Ins) =:= 31)) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden ldp-post writeback on non-sp base x" ++ al_str(al_nth(3, Ins)));
                false -> ""
            end
        end;
        AlCase_5 when AlCase_5 =:= 'ldp-off'; AlCase_5 =:= 'ldp-d-off'; AlCase_5 =:= 'ldp-q-off' -> case ((N =:= 5) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            (not (al_nth(1, Ins) =:= al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(4, Ins))) andalso
            (al_nth(4, Ins) >= -64) andalso
            (al_nth(4, Ins) =< 63)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid ldp pair operand")
        end;
        AlCase_6 when AlCase_6 =:= b; AlCase_6 =:= bl -> case ((N =:= 2) andalso (not al_null(al_nth(1, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": missing branch target")
        end;
        bcond -> case ((N =:= 3) andalso
            al_truthy(xav_a64_cc_p(al_nth(1, Ins))) andalso
            (not al_null(al_nth(2, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid bcond operand")
        end;
        AlCase_7 when AlCase_7 =:= cbz; AlCase_7 =:= cbnz -> case ((N =:= 3) andalso
            al_truthy(xav_a64_gpr30_p(al_nth(1, Ins))) andalso
            (not al_null(al_nth(2, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid cbz/cbnz operand")
        end;
        AlCase_8 when AlCase_8 =:= tbz; AlCase_8 =:= tbnz -> case ((N =:= 4) andalso
            al_truthy(xav_a64_gpr30_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(2, Ins))) andalso
            (al_nth(2, Ins) >= 0) andalso
            (al_nth(2, Ins) =< 63) andalso
            (not al_null(al_nth(3, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid tbz/tbnz operand")
        end;
        'adr-lbl' -> case ((N =:= 3) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            (not al_null(al_nth(2, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid adr-lbl operand")
        end;
        'adr-lbl-add' -> case ((N =:= 4) andalso
            al_truthy(xav_a64_gpr30_p(al_nth(1, Ins))) andalso
            (not al_null(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(3, Ins))) andalso
            (al_nth(3, Ins) >= 0) andalso
            (al_nth(3, Ins) =< 7)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid adr-lbl-add operand")
        end;
        'adr-ldr-x' -> case ((N =:= 3) andalso
            al_truthy(xav_a64_gpr30_p(al_nth(1, Ins))) andalso
            (not al_null(al_nth(2, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid adr-ldr-x operand")
        end;
        'adr-str-x' -> case ((N =:= 4) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_gpr30_p(al_nth(2, Ins))) andalso
            (not (al_nth(1, Ins) =:= al_nth(2, Ins))) andalso
            (not al_null(al_nth(3, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid adr-str-x operand")
        end;
        AlCase_9 when AlCase_9 =:= br; AlCase_9 =:= blr -> case ((N =:= 2) andalso al_truthy(xav_a64_gpr30_p(al_nth(1, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid indirect branch operand")
        end;
        AlCase_10 when AlCase_10 =:= ret; AlCase_10 =:= nop; AlCase_10 =:= 'dmb-ish'; AlCase_10 =:= 'dmb-oshld'; AlCase_10 =:= 'dmb-osh'; AlCase_10 =:= 'dsb-ish'; AlCase_10 =:= 'dsb-sy'; AlCase_10 =:= isb; AlCase_10 =:= yield; AlCase_10 =:= clrex -> case (N =:= 1) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": unexpected operand on nullary op")
        end;
        align32 -> case ((N =:= 1) andalso (Idx =:= 0)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": align32 is only allowed at function entry (index 0)")
        end;
        brk -> case ((N =:= 2) andalso al_truthy(xav_a64_fx_p(al_nth(1, Ins))) andalso (al_nth(1, Ins) =:= 0)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid brk immediate")
        end;
        AlCase_11 when AlCase_11 =:= 'v-add'; AlCase_11 =:= 'v-mul'; AlCase_11 =:= 'v-mla'; AlCase_11 =:= 'v-cmeq'; AlCase_11 =:= 'v-cmgt'; AlCase_11 =:= 'v-fadd'; AlCase_11 =:= 'v-fmul'; AlCase_11 =:= 'v-fmla'; AlCase_11 =:= 'v-fcmeq'; AlCase_11 =:= 'v-fcmgt'; AlCase_11 =:= 'v-orr' -> case ((N =:= 5) andalso
            al_truthy(xav_a64_v_arr_p(Op, al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(4, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid NEON 3-reg operand")
        end;
        AlCase_12 when AlCase_12 =:= 'v-mov'; AlCase_12 =:= 'v-fcvtl'; AlCase_12 =:= 'v-fcvtl2'; AlCase_12 =:= 'v-sxtl'; AlCase_12 =:= 'v-addp-d'; AlCase_12 =:= 'v-faddp-d'; AlCase_12 =:= 'v-rev32'; AlCase_12 =:= 'v-sha256su0' -> case ((N =:= 3) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid NEON 2-reg operand")
        end;
        AlCase_13 when AlCase_13 =:= 'v-addv'; AlCase_13 =:= 'v-sminv'; AlCase_13 =:= 'v-smaxv'; AlCase_13 =:= 'v-dup-gpr' -> case ((N =:= 4) andalso
            al_truthy(xav_a64_v_arr_p(Op, al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid NEON 2-reg-arr operand")
        end;
        AlCase_14 when AlCase_14 =:= 'v-ushr'; AlCase_14 =:= 'v-usra' -> case ((N =:= 5) andalso
            al_truthy(xav_a64_v_arr_p(Op, al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(4, Ins))) andalso
            (al_nth(4, Ins) >= 1) andalso
            (al_nth(4, Ins) =< xav_a64_v_ebits(al_nth(1, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid NEON shift operand")
        end;
        'v-dup-elt' -> case ((N =:= 5) andalso
            al_truthy(xav_a64_v_arr_p(Op, al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(3, Ins))) andalso
            al_truthy(xav_a64_v_lane_p(xav_a64_v_ebits(al_nth(1, Ins)), al_nth(4, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid NEON dup-elt operand")
        end;
        AlCase_15 when AlCase_15 =:= 'v-dup-s'; AlCase_15 =:= 'v-dup-d'; AlCase_15 =:= 'v-umov-b'; AlCase_15 =:= 'v-umov-h'; AlCase_15 =:= 'v-umov-s'; AlCase_15 =:= 'v-umov-d'; AlCase_15 =:= 'v-smov-b'; AlCase_15 =:= 'v-smov-h'; AlCase_15 =:= 'v-smov-s' -> Eb = case Op of
            AlCase_16 when AlCase_16 =:= 'v-umov-b'; AlCase_16 =:= 'v-smov-b' -> 8;
            AlCase_17 when AlCase_17 =:= 'v-umov-h'; AlCase_17 =:= 'v-smov-h' -> 16;
            AlCase_18 when AlCase_18 =:= 'v-dup-s'; AlCase_18 =:= 'v-umov-s'; AlCase_18 =:= 'v-smov-s' -> 32;
            _ -> 64
        end,
        case ((N =:= 4) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_reg31_p(al_nth(2, Ins))) andalso
            al_truthy(xav_a64_v_lane_p(Eb, al_nth(3, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid NEON lane operand")
        end;
        'v-movi0' -> case ((N =:= 2) andalso al_truthy(xav_a64_reg31_p(al_nth(1, Ins)))) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid NEON movi0 operand")
        end;
        'fmov-di' -> case ((N =:= 3) andalso
            al_truthy(xav_a64_reg31_p(al_nth(1, Ins))) andalso
            al_truthy(xav_a64_fx_p(al_nth(2, Ins))) andalso
            (al_nth(2, Ins) >= 0) andalso
            (al_nth(2, Ins) =< 255)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid fmov immediate operand")
        end;
        _ -> (FnName ++ "@" ++ al_str(Idx) ++ ": unknown or disallowed AArch64 opcode: " ++ al_str(Op))
    end.

%% Validate one symbolic AArch64 instruction for privileged opcodes, standalone `brk`, and operand legality.
% -spec xav_a64_check_inst_op(any(), string(), integer(), boolean()) -> string().
xav_a64_check_inst_op(Ins, FnName, Idx, PrevTrapBl) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": non-list AArch64 instruction");
        false -> case al_truthy(xav_a64_priv_op_p(al_car(Ins))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden privileged/system instruction: " ++ al_str(al_car(Ins)));
            false -> case ((al_car(Ins) =:= brk) andalso (not al_truthy(PrevTrapBl))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden standalone brk instruction outside trap stub");
                false -> xav_a64_chk_inst_g1(Ins, FnName, Idx, al_car(Ins))
            end
        end
    end.

%% Return true when `lbl` names an intra-function local block or trampoline label.
% -spec xav_a64_local_lbl_p(any()) -> boolean().
xav_a64_local_lbl_p(Lbl) ->
    case al_truthy(fixnump(Lbl)) of
        true -> true;
        false -> case (not is_list(Lbl)) of
            true -> nil;
            false -> case ((al_len(Lbl) >= 2) andalso al_truthy(string_eq_at(Lbl, 0, ".L"))) of
                true -> true;
                false -> case ((al_len(Lbl) >= 5) andalso
                    (al_truthy(string_eq_at(Lbl, 0, "xjta_")) orelse
                        al_truthy(string_eq_at(Lbl, 0, "xjtd_")) orelse
                        al_truthy(string_eq_at(Lbl, 0, "xjtb_")))) of
                    true -> true;
                    false -> nil
                end
            end
        end
    end.

%% Return true when `lbl` names a static data/table/closure object that must never be jumped or called directly.
% local
% -spec xav_a64_data_lbl_p(any()) -> boolean().
xav_a64_data_lbl_p(Lbl) ->
    case (not is_list(Lbl)) of
        true -> nil;
        false ->
            case xav_str_starts_with_p(Lbl, "xjtbl_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xav_str_starts_with_p(Lbl, "xstr_") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xav_str_starts_with_p(Lbl, "xraw_") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case xav_str_starts_with_p(Lbl, "xglb_") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case xav_str_starts_with_p(Lbl, "xbig_") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case xav_str_starts_with_p(Lbl, "xsym_") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case xav_str_starts_with_p(Lbl, "xquo_") of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    case xav_str_starts_with_p(Lbl, "xf64_") of
                                                                        AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                        _ ->
                                                                            case xav_str_starts_with_p(Lbl, "xclo_") of
                                                                                AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                                _ ->
                                                                                    case xav_str_starts_with_p(Lbl, "xrt_") of
                                                                                        AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                        _ ->
                                                                                            case xav_str_starts_with_p(Lbl, "rt_clo_") of
                                                                                                AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                                _ ->
                                                                                                    xav_str_starts_with_p(Lbl, "rt_acr_clo_")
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

%% Return true when `lbl` is a noreturn runtime trap or unwind label (never wildcarding `rt_sb_`, since
%% `rt_sandbox_tick` and `rt_sb_chk_cap` return normally).
% -spec xav_a64_trap_lbl_p(any()) -> boolean().
xav_a64_trap_lbl_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case xav_trap_label_p(Lbl) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xav_str_starts_with_p(Lbl, "rt_err_") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            ((Lbl =:= "rt_sb_stack_err") orelse
                                (Lbl =:= "rt_sb_cap_err") orelse
                                (Lbl =:= "rt_sandbox_fuel_err") orelse
                                (Lbl =:= "rt_prim_oob") orelse
                                (Lbl =:= "rt_div_zero") orelse
                                (Lbl =:= "rt_fx_ovf") orelse
                                (Lbl =:= "rt_type_err") orelse
                                (Lbl =:= "rt_gc_oom") orelse
                                (Lbl =:= "rt_fatal_str") orelse
                                (Lbl =:= "rt_bad_ret") orelse
                                (Lbl =:= "rt_error") orelse
                                (Lbl =:= "rt_b_error") orelse
                                (Lbl =:= "rt_unwind_return"))
                    end
            end;
        false -> nil
    end.

%% Check call/tail-branch target `tgt` against Tier A and Tier B (`--strict-unpriv`) runtime/module policies.
% -spec xav_a64_target_policy_err(any(), xai_str_set(), boolean(), string(), integer()) -> string().
xav_a64_target_policy_err(Tgt, FnEntries, StrictP, FnName, Idx) ->
    case (not is_list(Tgt)) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid non-string external target: " ++ al_str(Tgt));
        false -> case al_truthy(xav_a64_data_lbl_p(Tgt)) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden transfer to data/closure label: " ++ Tgt);
            false -> case al_truthy(xav_str_starts_with_p(Tgt, "rt_")) of
                true -> case (not al_truthy(xav_amir_rt_callable_p(Tgt))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": non-user-callable runtime routine: " ++ Tgt);
                    false -> case (al_truthy(StrictP) andalso (not al_truthy(xav_amir_rt_strict_unpriv_p(Tgt)))) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden effectful runtime routine under --strict-unpriv: " ++ Tgt);
                        false -> ""
                    end
                end;
                false -> case (al_truthy(StrictP) andalso (not maps:is_key(Tgt, FnEntries))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden cross-unit call/jump under --strict-unpriv: " ++ Tgt);
                    false -> ""
                end
            end
        end
    end.

%% Check `adr-lbl` / `adr-lbl-add` target `lbl` against Tier B `--strict-unpriv` closure and cross-unit policies.
% local
% -spec xav_a64_adr_policy_err(any(), xai_str_set(), xai_str_set(), boolean(), string(), integer()) -> string().
xav_a64_adr_policy_err(Lbl, FnEntries, LocalLbls, StrictP, FnName, Idx) ->
    case (not is_list(Lbl)) of
        true -> case (al_truthy(fixnump(Lbl)) andalso maps:is_key(xav_lbl_key(Lbl), LocalLbls)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": adr-lbl references undefined local label: " ++ al_str(Lbl))
        end;
        false -> case al_truthy(xav_a64_local_lbl_p(Lbl)) of
            true -> case maps:is_key(Lbl, LocalLbls) of
                true -> "";
                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": adr-lbl references undefined local label: " ++ Lbl)
            end;
            false -> case (al_truthy(StrictP) andalso (not al_truthy(xav_amir_clo_strict_unpriv_p(Lbl)))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden adr-lbl of effectful builtin closure under --strict-unpriv: " ++ Lbl);
                false -> case (al_truthy(StrictP) andalso
                    (al_truthy(xav_str_starts_with_p(Lbl, "xfn_")) orelse
                        al_truthy(xav_str_starts_with_p(Lbl, "std_xfn:"))) andalso
                    (not maps:is_key(Lbl, FnEntries))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden cross-unit code address under --strict-unpriv: " ++ Lbl);
                    false -> ""
                end
            end
        end
    end.

%% Return the bitmask of GPRs `0..30` written by `ins` (excluding `sp=31`, including `stp-pre`/`ldp-post` base
%% writeback and `bl`/`blr` caller-saved `x0..x17` + `x30`).
% local
% -spec xav_a64_gpr_write_mask(list()) -> integer().
xav_a64_gpr_write_mask(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= nop; AlCase_1 =:= align32; AlCase_1 =:= 'dmb-ish'; AlCase_1 =:= 'dmb-oshld'; AlCase_1 =:= 'dmb-osh'; AlCase_1 =:= 'dsb-ish'; AlCase_1 =:= 'dsb-sy'; AlCase_1 =:= isb; AlCase_1 =:= yield; AlCase_1 =:= clrex; AlCase_1 =:= brk; AlCase_1 =:= 'cmp-r'; AlCase_1 =:= 'cmp-sp'; AlCase_1 =:= 'cmp-r-asr63'; AlCase_1 =:= 'cmp-r-lsl'; AlCase_1 =:= 'cmp-r-lsr'; AlCase_1 =:= 'cmp-r-asr'; AlCase_1 =:= 'cmp-i'; AlCase_1 =:= 'cmp-i12'; AlCase_1 =:= 'cmn-i'; AlCase_1 =:= 'cmn-i12'; AlCase_1 =:= 'ccmp-i'; AlCase_1 =:= 'tst-r'; AlCase_1 =:= 'tst-r-lsl'; AlCase_1 =:= 'tst-r-lsr'; AlCase_1 =:= 'tst-r-asr'; AlCase_1 =:= 'tst-bm'; AlCase_1 =:= 'tst-bm0'; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'str-w'; AlCase_1 =:= 'str-h'; AlCase_1 =:= 'str-b'; AlCase_1 =:= 'str-d'; AlCase_1 =:= 'str-s'; AlCase_1 =:= 'str-q'; AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'stur-w'; AlCase_1 =:= 'stur-h'; AlCase_1 =:= 'stur-b'; AlCase_1 =:= 'stur-d'; AlCase_1 =:= 'stur-s'; AlCase_1 =:= 'stur-q'; AlCase_1 =:= 'str-rx'; AlCase_1 =:= 'str-rw'; AlCase_1 =:= 'str-rh'; AlCase_1 =:= 'str-rb'; AlCase_1 =:= 'str-rd'; AlCase_1 =:= 'str-rs'; AlCase_1 =:= 'str-rq'; AlCase_1 =:= 'stp-off'; AlCase_1 =:= 'stp-d-off'; AlCase_1 =:= 'stp-q-off'; AlCase_1 =:= 'stlr-x'; AlCase_1 =:= 'stlr-w'; AlCase_1 =:= 'stlr-h'; AlCase_1 =:= 'stlr-b'; AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'ldr-s'; AlCase_1 =:= 'ldr-q'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'ldur-s'; AlCase_1 =:= 'ldur-q'; AlCase_1 =:= 'ldr-rd'; AlCase_1 =:= 'ldr-rs'; AlCase_1 =:= 'ldr-rq'; AlCase_1 =:= 'ldp-d-off'; AlCase_1 =:= 'ldp-q-off'; AlCase_1 =:= 'fadd-d'; AlCase_1 =:= 'fsub-d'; AlCase_1 =:= 'fmul-d'; AlCase_1 =:= 'fdiv-d'; AlCase_1 =:= 'fsqrt-d'; AlCase_1 =:= 'fmadd-d'; AlCase_1 =:= 'fmsub-d'; AlCase_1 =:= 'fcmp-d'; AlCase_1 =:= 'fcsel-d'; AlCase_1 =:= 'fmov-dd'; AlCase_1 =:= 'fmov-dx'; AlCase_1 =:= 'scvtf-dx'; AlCase_1 =:= 'fadd-s'; AlCase_1 =:= 'fsub-s'; AlCase_1 =:= 'fmul-s'; AlCase_1 =:= 'fdiv-s'; AlCase_1 =:= 'fsqrt-s'; AlCase_1 =:= 'fmadd-s'; AlCase_1 =:= 'fmsub-s'; AlCase_1 =:= 'fcmp-s'; AlCase_1 =:= 'fmov-ss'; AlCase_1 =:= 'fmov-sx'; AlCase_1 =:= 'fcvt-ds'; AlCase_1 =:= 'fcvt-sd'; AlCase_1 =:= 'cnt-8b'; AlCase_1 =:= 'addv-8b'; AlCase_1 =:= 'v-add'; AlCase_1 =:= 'v-mul'; AlCase_1 =:= 'v-mla'; AlCase_1 =:= 'v-cmeq'; AlCase_1 =:= 'v-cmgt'; AlCase_1 =:= 'v-fadd'; AlCase_1 =:= 'v-fmul'; AlCase_1 =:= 'v-fmla'; AlCase_1 =:= 'v-fcmeq'; AlCase_1 =:= 'v-fcmgt'; AlCase_1 =:= 'v-orr'; AlCase_1 =:= 'v-mov'; AlCase_1 =:= 'v-fcvtl'; AlCase_1 =:= 'v-fcvtl2'; AlCase_1 =:= 'v-sxtl'; AlCase_1 =:= 'v-ushr'; AlCase_1 =:= 'v-usra'; AlCase_1 =:= 'v-addv'; AlCase_1 =:= 'v-sminv'; AlCase_1 =:= 'v-smaxv'; AlCase_1 =:= 'v-addp-d'; AlCase_1 =:= 'v-faddp-d'; AlCase_1 =:= 'v-dup-gpr'; AlCase_1 =:= 'v-dup-elt'; AlCase_1 =:= 'v-dup-s'; AlCase_1 =:= 'v-dup-d'; AlCase_1 =:= 'v-movi0'; AlCase_1 =:= 'fmov-di'; AlCase_1 =:= 'v-rev32'; AlCase_1 =:= 'v-sha256h'; AlCase_1 =:= 'v-sha256h2'; AlCase_1 =:= 'v-sha256su0'; AlCase_1 =:= 'v-sha256su1' -> 0;
        AlCase_2 when AlCase_2 =:= bl; AlCase_2 =:= blr -> (262143 bor xav_bit(30));
        'stp-pre' -> Rb = al_nth(3, Ins),
        case (Rb < 31) of
            true -> xav_bit(Rb);
            false -> 0
        end;
        'ldp-post' -> R1 = al_nth(1, Ins),
        R2 = al_nth(2, Ins),
        Rb_1 = al_nth(3, Ins),
        (case (R1 < 31) of
    true -> xav_bit(R1);
    false -> 0
end bor (case (R2 < 31) of
    true -> xav_bit(R2);
    false -> 0
end bor case (Rb_1 < 31) of
    true -> xav_bit(Rb_1);
    false -> 0
end));
        'ldp-off' -> R1_1 = al_nth(1, Ins),
        R2_1 = al_nth(2, Ins),
        (case (R1_1 < 31) of
    true -> xav_bit(R1_1);
    false -> 0
end bor case (R2_1 < 31) of
    true -> xav_bit(R2_1);
    false -> 0
end);
        'adr-str-x' -> R2_2 = al_nth(2, Ins),
        case (R2_2 < 31) of
            true -> xav_bit(R2_2);
            false -> 0
        end;
        AlCase_3 when AlCase_3 =:= 'casal-x'; AlCase_3 =:= 'casal-w'; AlCase_3 =:= 'casal-h'; AlCase_3 =:= 'casal-b' -> Rs = al_nth(1, Ins),
        case (Rs < 31) of
            true -> xav_bit(Rs);
            false -> 0
        end;
        AlCase_4 when AlCase_4 =:= 'ldaddal-x'; AlCase_4 =:= 'ldaddal-w'; AlCase_4 =:= 'ldaddal-h'; AlCase_4 =:= 'ldaddal-b'; AlCase_4 =:= 'swpal-x'; AlCase_4 =:= 'swpal-w'; AlCase_4 =:= 'swpal-h'; AlCase_4 =:= 'swpal-b'; AlCase_4 =:= 'ldsetal-x'; AlCase_4 =:= 'ldsetal-w'; AlCase_4 =:= 'ldclral-x'; AlCase_4 =:= 'ldclral-w' -> Rt = al_nth(2, Ins),
        case (Rt < 31) of
            true -> xav_bit(Rt);
            false -> 0
        end;
        _ -> R1_2 = al_nth(1, Ins),
        case (al_truthy(fixnump(R1_2)) andalso (R1_2 >= 0) andalso (R1_2 < 31)) of
            true -> xav_bit(R1_2);
            false -> 0
        end
    end.

%% Return bitmask `(1 << r)` for GPR `r`, including bit 31 only when `sp-p` is true (`reg 31` is SP, not XZR).
% local
% -spec xav_a64_reg_bit(integer(), boolean()) -> integer().
xav_a64_reg_bit(R, SpP) ->
    case ((R < 0) orelse (R > 31)) of
        true -> 0;
        false -> case (R =:= 31) of
            true -> case al_truthy(SpP) of
                true -> xav_bit(31);
                false -> 0
            end;
            false -> xav_bit(R)
        end
    end.

%% Return the bitmask of GPR value-source operands read by `ins` (excluding memory base registers on loads/stores,
%% and distinguishing `reg 31` = SP vs XZR per opcode matching `xa-be-a64-inst-word`).
% local
% -spec xav_a64_gpr_val_read_mask(list()) -> integer().
xav_a64_gpr_val_read_mask(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= bl; AlCase_1 =:= bcond; AlCase_1 =:= ret; AlCase_1 =:= nop; AlCase_1 =:= align32; AlCase_1 =:= 'dmb-ish'; AlCase_1 =:= 'dmb-oshld'; AlCase_1 =:= 'dmb-osh'; AlCase_1 =:= 'dsb-ish'; AlCase_1 =:= 'dsb-sy'; AlCase_1 =:= isb; AlCase_1 =:= yield; AlCase_1 =:= clrex; AlCase_1 =:= brk; AlCase_1 =:= movz; AlCase_1 =:= movn; AlCase_1 =:= cset; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add'; AlCase_1 =:= 'adr-ldr-x'; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'ldr-s'; AlCase_1 =:= 'ldr-q'; AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'ldur-s'; AlCase_1 =:= 'ldur-q'; AlCase_1 =:= 'ldp-post'; AlCase_1 =:= 'ldp-off'; AlCase_1 =:= 'ldp-d-off'; AlCase_1 =:= 'ldp-q-off'; AlCase_1 =:= 'ldar-x'; AlCase_1 =:= 'ldar-w'; AlCase_1 =:= 'ldar-h'; AlCase_1 =:= 'ldar-b'; AlCase_1 =:= 'ldaxr-x'; AlCase_1 =:= 'ldaxr-w'; AlCase_1 =:= 'ldaxr-h'; AlCase_1 =:= 'ldaxr-b'; AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'ldr-rw'; AlCase_1 =:= 'ldrsw-rx'; AlCase_1 =:= 'ldr-rh'; AlCase_1 =:= 'ldrsh-rx'; AlCase_1 =:= 'ldr-rb'; AlCase_1 =:= 'ldrsb-rx'; AlCase_1 =:= 'ldr-rd'; AlCase_1 =:= 'ldr-rs'; AlCase_1 =:= 'ldr-rq'; AlCase_1 =:= 'fadd-d'; AlCase_1 =:= 'fsub-d'; AlCase_1 =:= 'fmul-d'; AlCase_1 =:= 'fdiv-d'; AlCase_1 =:= 'fsqrt-d'; AlCase_1 =:= 'fmadd-d'; AlCase_1 =:= 'fmsub-d'; AlCase_1 =:= 'fcmp-d'; AlCase_1 =:= 'fcsel-d'; AlCase_1 =:= 'fmov-dd'; AlCase_1 =:= 'fmov-xd'; AlCase_1 =:= 'fcvtzs-xd'; AlCase_1 =:= 'fadd-s'; AlCase_1 =:= 'fsub-s'; AlCase_1 =:= 'fmul-s'; AlCase_1 =:= 'fdiv-s'; AlCase_1 =:= 'fsqrt-s'; AlCase_1 =:= 'fmadd-s'; AlCase_1 =:= 'fmsub-s'; AlCase_1 =:= 'fcmp-s'; AlCase_1 =:= 'fmov-ss'; AlCase_1 =:= 'fmov-xs'; AlCase_1 =:= 'fcvt-ds'; AlCase_1 =:= 'fcvt-sd'; AlCase_1 =:= 'cnt-8b'; AlCase_1 =:= 'addv-8b'; AlCase_1 =:= 'v-add'; AlCase_1 =:= 'v-mul'; AlCase_1 =:= 'v-mla'; AlCase_1 =:= 'v-cmeq'; AlCase_1 =:= 'v-cmgt'; AlCase_1 =:= 'v-fadd'; AlCase_1 =:= 'v-fmul'; AlCase_1 =:= 'v-fmla'; AlCase_1 =:= 'v-fcmeq'; AlCase_1 =:= 'v-fcmgt'; AlCase_1 =:= 'v-orr'; AlCase_1 =:= 'v-mov'; AlCase_1 =:= 'v-fcvtl'; AlCase_1 =:= 'v-fcvtl2'; AlCase_1 =:= 'v-sxtl'; AlCase_1 =:= 'v-ushr'; AlCase_1 =:= 'v-usra'; AlCase_1 =:= 'v-addv'; AlCase_1 =:= 'v-sminv'; AlCase_1 =:= 'v-smaxv'; AlCase_1 =:= 'v-addp-d'; AlCase_1 =:= 'v-faddp-d'; AlCase_1 =:= 'v-dup-elt'; AlCase_1 =:= 'v-dup-s'; AlCase_1 =:= 'v-dup-d'; AlCase_1 =:= 'v-movi0'; AlCase_1 =:= 'fmov-di'; AlCase_1 =:= 'v-umov-b'; AlCase_1 =:= 'v-umov-h'; AlCase_1 =:= 'v-umov-s'; AlCase_1 =:= 'v-umov-d'; AlCase_1 =:= 'v-smov-b'; AlCase_1 =:= 'v-smov-h'; AlCase_1 =:= 'v-smov-s'; AlCase_1 =:= 'v-rev32'; AlCase_1 =:= 'v-sha256h'; AlCase_1 =:= 'v-sha256h2'; AlCase_1 =:= 'v-sha256su0'; AlCase_1 =:= 'v-sha256su1' -> 0;
        movk -> xav_a64_reg_bit(al_nth(1, Ins), nil);
        AlCase_2 when AlCase_2 =:= 'mov-rr'; AlCase_2 =:= 'add-i'; AlCase_2 =:= 'add-i12'; AlCase_2 =:= 'sub-i'; AlCase_2 =:= 'sub-i12'; AlCase_2 =:= 'adds-i'; AlCase_2 =:= 'adds-i12'; AlCase_2 =:= 'subs-i'; AlCase_2 =:= 'subs-i12' -> xav_a64_reg_bit(al_nth(2, Ins), true);
        AlCase_3 when AlCase_3 =:= 'add-ext'; AlCase_3 =:= 'sub-ext' -> (xav_a64_reg_bit(al_nth(2, Ins), true) bor xav_a64_reg_bit(al_nth(3, Ins), nil));
        AlCase_4 when AlCase_4 =:= 'cmp-i'; AlCase_4 =:= 'cmp-i12'; AlCase_4 =:= 'cmn-i'; AlCase_4 =:= 'cmn-i12' -> xav_a64_reg_bit(al_nth(1, Ins), true);
        'cmp-sp' -> (xav_a64_reg_bit(al_nth(1, Ins), true) bor xav_a64_reg_bit(al_nth(2, Ins), nil));
        AlCase_5 when AlCase_5 =:= 'mvn-r'; AlCase_5 =:= 'neg-r'; AlCase_5 =:= clz; AlCase_5 =:= rbit; AlCase_5 =:= rev; AlCase_5 =:= rev32; AlCase_5 =:= 'fmov-dx'; AlCase_5 =:= 'fmov-sx'; AlCase_5 =:= 'scvtf-dx'; AlCase_5 =:= 'ror-i32'; AlCase_5 =:= 'ror-i64'; AlCase_5 =:= 'and-bm'; AlCase_5 =:= 'orr-bm'; AlCase_5 =:= 'eor-bm'; AlCase_5 =:= 'and-bm0'; AlCase_5 =:= 'orr-bm0'; AlCase_5 =:= 'eor-bm0'; AlCase_5 =:= ubfm; AlCase_5 =:= sbfm -> xav_a64_reg_bit(al_nth(2, Ins), nil);
        'v-dup-gpr' -> xav_a64_reg_bit(al_nth(3, Ins), nil);
        AlCase_6 when AlCase_6 =:= 'add-r'; AlCase_6 =:= 'adds-r'; AlCase_6 =:= 'sub-r'; AlCase_6 =:= 'subs-r'; AlCase_6 =:= 'add-r-lsl'; AlCase_6 =:= 'add-r-lsr'; AlCase_6 =:= 'add-r-asr'; AlCase_6 =:= 'sub-r-lsl'; AlCase_6 =:= 'sub-r-lsr'; AlCase_6 =:= 'sub-r-asr'; AlCase_6 =:= 'and-r'; AlCase_6 =:= 'bic-r'; AlCase_6 =:= 'orr-r'; AlCase_6 =:= 'eor-r'; AlCase_6 =:= 'orn-r'; AlCase_6 =:= 'and-r-lsl'; AlCase_6 =:= 'and-r-lsr'; AlCase_6 =:= 'and-r-asr'; AlCase_6 =:= 'orr-r-lsl'; AlCase_6 =:= 'orr-r-lsr'; AlCase_6 =:= 'orr-r-asr'; AlCase_6 =:= 'eor-r-lsl'; AlCase_6 =:= 'eor-r-lsr'; AlCase_6 =:= 'eor-r-asr'; AlCase_6 =:= mul; AlCase_6 =:= smulh; AlCase_6 =:= umulh; AlCase_6 =:= sdiv; AlCase_6 =:= udiv; AlCase_6 =:= lslv; AlCase_6 =:= lsrv; AlCase_6 =:= asrv; AlCase_6 =:= rorv; AlCase_6 =:= rorv32; AlCase_6 =:= crc32cb; AlCase_6 =:= crc32ch; AlCase_6 =:= crc32cw; AlCase_6 =:= crc32cx; AlCase_6 =:= csel; AlCase_6 =:= csinc; AlCase_6 =:= csinv; AlCase_6 =:= csneg -> (xav_a64_reg_bit(al_nth(2, Ins), nil) bor xav_a64_reg_bit(al_nth(3, Ins), nil));
        AlCase_7 when AlCase_7 =:= madd; AlCase_7 =:= msub -> (xav_a64_reg_bit(al_nth(2, Ins), nil) bor (xav_a64_reg_bit(al_nth(3, Ins), nil) bor xav_a64_reg_bit(al_nth(4, Ins), nil)));
        AlCase_8 when AlCase_8 =:= 'cmp-r'; AlCase_8 =:= 'cmp-r-asr63'; AlCase_8 =:= 'cmp-r-lsl'; AlCase_8 =:= 'cmp-r-lsr'; AlCase_8 =:= 'cmp-r-asr'; AlCase_8 =:= 'tst-r'; AlCase_8 =:= 'tst-r-lsl'; AlCase_8 =:= 'tst-r-lsr'; AlCase_8 =:= 'tst-r-asr' -> (xav_a64_reg_bit(al_nth(1, Ins), nil) bor xav_a64_reg_bit(al_nth(2, Ins), nil));
        AlCase_9 when AlCase_9 =:= 'ccmp-i'; AlCase_9 =:= 'tst-bm'; AlCase_9 =:= 'tst-bm0'; AlCase_9 =:= cbz; AlCase_9 =:= cbnz; AlCase_9 =:= tbz; AlCase_9 =:= tbnz; AlCase_9 =:= br; AlCase_9 =:= blr; AlCase_9 =:= 'adr-str-x'; AlCase_9 =:= 'str-x'; AlCase_9 =:= 'str-w'; AlCase_9 =:= 'str-h'; AlCase_9 =:= 'str-b'; AlCase_9 =:= 'stur-x'; AlCase_9 =:= 'stur-w'; AlCase_9 =:= 'stur-h'; AlCase_9 =:= 'stur-b'; AlCase_9 =:= 'stlr-x'; AlCase_9 =:= 'stlr-w'; AlCase_9 =:= 'stlr-h'; AlCase_9 =:= 'stlr-b'; AlCase_9 =:= 'str-rx'; AlCase_9 =:= 'str-rw'; AlCase_9 =:= 'str-rh'; AlCase_9 =:= 'str-rb' -> xav_a64_reg_bit(al_nth(1, Ins), nil);
        AlCase_10 when AlCase_10 =:= 'stp-pre'; AlCase_10 =:= 'stp-off' -> (xav_a64_reg_bit(al_nth(1, Ins), nil) bor xav_a64_reg_bit(al_nth(2, Ins), nil));
        AlCase_11 when AlCase_11 =:= 'stlxr-x'; AlCase_11 =:= 'stlxr-w'; AlCase_11 =:= 'stlxr-h'; AlCase_11 =:= 'stlxr-b' -> xav_a64_reg_bit(al_nth(2, Ins), nil);
        AlCase_12 when AlCase_12 =:= 'casal-x'; AlCase_12 =:= 'casal-w'; AlCase_12 =:= 'casal-h'; AlCase_12 =:= 'casal-b' -> (xav_a64_reg_bit(al_nth(1, Ins), nil) bor xav_a64_reg_bit(al_nth(2, Ins), nil));
        AlCase_13 when AlCase_13 =:= 'ldaddal-x'; AlCase_13 =:= 'ldaddal-w'; AlCase_13 =:= 'ldaddal-h'; AlCase_13 =:= 'ldaddal-b'; AlCase_13 =:= 'swpal-x'; AlCase_13 =:= 'swpal-w'; AlCase_13 =:= 'swpal-h'; AlCase_13 =:= 'swpal-b'; AlCase_13 =:= 'ldsetal-x'; AlCase_13 =:= 'ldsetal-w'; AlCase_13 =:= 'ldclral-x'; AlCase_13 =:= 'ldclral-w' -> xav_a64_reg_bit(al_nth(1, Ins), nil);
        _ -> 0
    end.

%% Construct a 22-slot AArch64 abstract state vector:
%%   0:sp-off 1:framed 2:fp-saved 3:fp-off 4:cs-dirty 5:cs-saves
%%   6:ubnds 7:um 8:hp-pre 9:hp-cand 10:hp-rem 11:clo-m 12:clofn-m
%%   13:consts 14:tc-ptrs 15:stk-ptrs 16:unk-m 17:ctop-m 18:ccand-m 19:crec-m
%%   20:flags 21:x9-save-sp (0 when unsaved, else exact negative sp-off of saved x9)
% local
% -spec xav_a64_mk_st(integer(), any(), any(), integer(), integer(), xai_int_int_map(), xai_int_int_map(), integer(), xai_int_int_map(), integer(), integer(), integer(), integer(), xai_int_int_map(), xai_int_int_map(), xai_int_int_map(), integer(), integer(), integer(), integer(), integer(), integer()) -> list().
xav_a64_mk_st(SpOff, Framed, FpSaved, FpOff, CsDirty, CsSaves, Ubnds, Um, HpPre, HpCand, HpRem, CloM, ClofnM, Consts, TcPtrs, StkPtrs, UnkM, CtopM, CcandM, CrecM, Flags, X9SaveSp) ->
    al_vec([
        SpOff,
        Framed,
        FpSaved,
        FpOff,
        CsDirty,
        CsSaves,
        Ubnds,
        Um,
        HpPre,
        HpCand,
        HpRem,
        CloM,
        ClofnM,
        Consts,
        TcPtrs,
        StkPtrs,
        UnkM,
        CtopM,
        CcandM,
        CrecM,
        Flags,
        X9SaveSp
    ]).

%% Return the initial AArch64 entry state (sp-off=0, unframed, all callee-saved clean, x28 -> TC+0).
% local
% -spec xav_a64_entry_st() -> list().
xav_a64_entry_st() ->
    xav_a64_mk_st(
        0,
        nil,
        nil,
        0,
        0,
        #{},
        #{},
        0,
        #{},
        0,
        0,
        0,
        0,
        #{},
        al_put(#{}, 28, 0),
        #{},
        0,
        0,
        0,
        0,
        0,
        0
    ).

%% Intersect two `int -> int` maps keeping only keys mapped to the exact same value on both sides.
% local
% -spec xav_a64_map_eq_inter_loop(xai_int_list(), xai_int_int_map(), xai_int_int_map(), xai_int_int_map()) -> xai_int_int_map().
xav_a64_map_eq_inter_loop(Ks, A, B, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            case (maps:is_key(K, B) andalso (maps:get(K, A, nil) =:= maps:get(K, B, nil))) of
                true -> xav_a64_map_eq_inter_loop(al_cdr(Ks), A, B, al_put(Acc, K, maps:get(K, A, nil)));
                false -> xav_a64_map_eq_inter_loop(al_cdr(Ks), A, B, Acc)
            end
    end.

%% Exact equality check for two small `int -> int` maps.
% local
% -spec xav_a64_map_eq_loop(xai_int_list(), xai_int_int_map(), xai_int_int_map()) -> boolean().
xav_a64_map_eq_loop(Ks, A, B) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false -> case (maps:is_key(al_car(Ks), B) andalso
            (maps:get(al_car(Ks), A, nil) =:= maps:get(al_car(Ks), B, nil))) of
            true -> xav_a64_map_eq_loop(al_cdr(Ks), A, B);
            false -> nil
        end
    end.

%% Compare two `int -> int` maps by pointer identity, length, then entries.
% local
% -spec xav_a64_imap_eq_p(xai_int_int_map(), xai_int_int_map()) -> boolean().
xav_a64_imap_eq_p(A, B) ->
    case (A =:= B) of
        true -> true;
        false -> case (not (al_len(A) =:= al_len(B))) of
            true -> nil;
            false -> case (al_len(A) =:= 0) of
                true -> true;
                false -> xav_a64_map_eq_loop(maps:keys(A), A, B)
            end
        end
    end.

%% Merge two AArch64 unsigned upper-bound maps (`r in 0..30`, bitmask `um`), keeping `max` on common regs.
% local
% -spec xav_a64_ubnd_merge_loop(xai_int_list(), xai_int_int_map(), xai_int_int_map(), xai_int_int_map(), integer()) -> {xai_int_int_map(), integer()}.
xav_a64_ubnd_merge_loop(Ks, U1, U2, Acc, Am) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> {values, Acc, Am};
        false ->
            R = al_car(Ks),
            case maps:is_key(R, U2) of
                true ->
                    V1 = maps:get(R, U1, nil),
                    V2 = maps:get(R, U2, nil),
                    xav_a64_ubnd_merge_loop(
                        al_cdr(Ks),
                        U1,
                        U2,
                        al_put(Acc, R, case (V2 > V1) of
                            true -> V2;
                            false -> V1
                        end),
                        (Am bor xav_bit(R))
                    );
                false -> xav_a64_ubnd_merge_loop(al_cdr(Ks), U1, U2, Acc, Am)
            end
    end.

%% Delete every GPR in 31-bit mask `kill` from an `int -> int` map.
% local
% -spec xav_a64_del_mask_loop(xai_int_int_map(), integer(), integer()) -> xai_int_int_map().
xav_a64_del_mask_loop(M, Kill, R) ->
    case ((Kill =:= 0) orelse (al_len(M) =:= 0)) of
        true -> M;
        false -> case ((Kill band 1) =:= 0) of
            true -> xav_a64_del_mask_loop(M, (Kill bsr 1), al_wrap((R + 1)));
            false -> xav_a64_del_mask_loop(maps:remove(R, M), (Kill bsr 1), al_wrap((R + 1)))
        end
    end.

%% Clear bitmask `kill` from `(ubnds, um)` for GPRs `0..30`.
% local
% -spec xav_a64_ubnd_kill(xai_int_int_map(), integer(), integer()) -> {xai_int_int_map(), integer()}.
xav_a64_ubnd_kill(Ubnds, Um, Kill) ->
    K = (Um band Kill),
    case (K =:= 0) of
        true -> {values, Ubnds, Um};
        false -> {values, xav_a64_del_mask_loop(Ubnds, K, 0), (Um band (K bxor 2147483647))}
    end.

%% Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`).
% local
% -spec xav_a64_ubnd_tighten(xai_int_int_map(), integer(), integer(), integer()) -> {xai_int_int_map(), integer()}.
xav_a64_ubnd_tighten(Ubnds, Um, R, U) ->
    case ((R < 0) orelse (R >= 31) orelse (U =< 0)) of
        true -> {values, Ubnds, Um};
        false ->
            Bit = xav_bit(R),
            case (not ((Um band Bit) =:= 0)) of
                true ->
                    case (U < maps:get(R, Ubnds, nil)) of
                        true -> {values, al_put(Ubnds, R, U), Um};
                        false -> {values, Ubnds, Um}
                    end;
                false -> {values, al_put(Ubnds, R, U), (Um bor Bit)}
            end
    end.

%% Exact structural equality of two AArch64 abstract states.
% local
% -spec xav_a64_st_eq_p(list(), list()) -> boolean().
xav_a64_st_eq_p(A, B) ->
    case (al_at(A, 0) =:= al_at(B, 0)) of
        true ->
            case (al_at(A, 1) =:= al_at(B, 1)) of
                true ->
                    case (al_at(A, 2) =:= al_at(B, 2)) of
                        true ->
                            case (al_at(A, 3) =:= al_at(B, 3)) of
                                true ->
                                    case (al_at(A, 4) =:= al_at(B, 4)) of
                                        true ->
                                            case (al_at(A, 7) =:= al_at(B, 7)) of
                                                true ->
                                                    case (al_at(A, 9) =:= al_at(B, 9)) of
                                                        true ->
                                                            case (al_at(A, 10) =:= al_at(B, 10)) of
                                                                true ->
                                                                    case (al_at(A, 11) =:= al_at(B, 11)) of
                                                                        true ->
                                                                            case (al_at(A, 12) =:= al_at(B, 12)) of
                                                                                true ->
                                                                                    case (al_at(A, 16) =:= al_at(B, 16)) of
                                                                                        true ->
                                                                                            case (al_at(A, 17) =:= al_at(B, 17)) of
                                                                                                true ->
                                                                                                    case (al_at(A, 18) =:= al_at(B, 18)) of
                                                                                                        true ->
                                                                                                            case (al_at(A, 19) =:= al_at(B, 19)) of
                                                                                                                true ->
                                                                                                                    case (al_at(A, 20) =:= al_at(B, 20)) of
                                                                                                                        true ->
                                                                                                                            case (al_at(A, 21) =:= al_at(B, 21)) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xav_a64_imap_eq_p(al_at(A, 5), al_at(B, 5))) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xav_a64_imap_eq_p(al_at(A, 6), al_at(B, 6))) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xav_a64_imap_eq_p(al_at(A, 8), al_at(B, 8))) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xav_a64_imap_eq_p(al_at(A, 13), al_at(B, 13))) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xav_a64_imap_eq_p(al_at(A, 14), al_at(B, 14))) of
                                                                                                                                                                        true ->
                                                                                                                                                                            xav_a64_imap_eq_p(al_at(A, 15), al_at(B, 15));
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
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Collect bitmask of keys in `ks` that are missing from `other`, for union tainting at CFG merge.
% local
% -spec xav_a64_ptr_only_b_loop(xai_int_list(), xai_int_int_map(), integer()) -> integer().
xav_a64_ptr_only_b_loop(Ks, Other, Unk) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Unk;
        false ->
            K = al_car(Ks),
            xav_a64_ptr_only_b_loop(
                al_cdr(Ks),
                Other,
                case maps:is_key(K, Other) of
                    true -> Unk;
                    false -> (Unk bor xav_bit(K))
                end
            )
    end.

%% Merge two `tc-ptrs` or `stk-ptrs` maps over their key UNION: identical offsets stay exact; one-sided or
%% disagreeing keys are tainted into `unk` (with `crec-keep` masking registers proven valid catch records on both edges).
% local
% -spec xav_a64_ptr_merge_a(xai_int_list(), xai_int_int_map(), xai_int_int_map(), integer(), xai_int_int_map(), integer()) -> {xai_int_int_map(), integer()}.
xav_a64_ptr_merge_a(Ks, A, B, CrecKeep, Acc, Unk) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> {values, Acc, Unk};
        false ->
            K = al_car(Ks),
            case (maps:is_key(K, B) andalso (maps:get(K, A, nil) =:= maps:get(K, B, nil))) of
                true -> xav_a64_ptr_merge_a(al_cdr(Ks), A, B, CrecKeep, al_put(Acc, K, maps:get(K, A, nil)), Unk);
                false -> case (not ((CrecKeep band xav_bit(K)) =:= 0)) of
                    true -> xav_a64_ptr_merge_a(al_cdr(Ks), A, B, CrecKeep, Acc, Unk);
                    false -> xav_a64_ptr_merge_a(al_cdr(Ks), A, B, CrecKeep, Acc, (Unk bor xav_bit(K)))
                end
            end
    end.

%% Collect bitmask of GPRs mapped to exact catch-record base offset `8704` in `tc-ptrs`.
% local
% -spec xav_a64_tc_crec_mask(xai_int_list(), xai_int_int_map(), integer()) -> integer().
xav_a64_tc_crec_mask(Ks, Tc, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            xav_a64_tc_crec_mask(
                al_cdr(Ks),
                Tc,
                case (maps:get(K, Tc, nil) =:= 8704) of
                    true -> (Acc bor xav_bit(K));
                    false -> Acc
                end
            )
    end.

%% Merge two AArch64 abstract states at a CFG join; fails closed when stack depth or frame status disagrees.
% local
% -spec xav_a64_st_merge(list(), list(), string(), integer()) -> {boolean(), list(), string()}.
xav_a64_st_merge(A, B, FnName, Blk) ->
    case (not ((al_at(A, 0) =:= al_at(B, 0)) andalso
        (al_at(A, 1) =:= al_at(B, 1)) andalso
        (al_at(A, 2) =:= al_at(B, 2)) andalso
        (al_at(A, 3) =:= al_at(B, 3)))) of
        true -> {values, nil, A, (FnName ++ "@B" ++ al_str(Blk) ++ ": stack/frame mismatch at CFG merge (sp=" ++ al_str(al_at(A, 0)) ++ " vs " ++ al_str(al_at(B, 0)) ++ ", framed=" ++ al_str(al_at(A, 1)) ++ " vs " ++ al_str(al_at(B, 1)) ++ ")")};
        false -> case al_truthy(xav_a64_st_eq_p(A, B)) of
            true -> {values, true, A, ""};
            false -> {values, Nu, Num} = case ((al_at(A, 7) band al_at(B, 7)) =:= 0) of
                true -> {values, #{}, 0};
                false -> xav_a64_ubnd_merge_loop(maps:keys(al_at(A, 6)), al_at(A, 6), al_at(B, 6), #{}, 0)
            end,
            CrecA = (al_at(A, 19) bor xav_a64_tc_crec_mask(maps:keys(al_at(A, 14)), al_at(A, 14), 0)),
            CrecB = (al_at(B, 19) bor xav_a64_tc_crec_mask(maps:keys(al_at(B, 14)), al_at(B, 14), 0)),
            Ncrec = (CrecA band CrecB),
            NotCrec = (Ncrec bxor 2147483647),
            DiffBm = (((al_at(A, 17) bxor al_at(B, 17)) bor ((al_at(A, 18) bxor al_at(B, 18)) bor (CrecA bxor CrecB))) band NotCrec),
            Unk0 = (((al_at(A, 16) bor al_at(B, 16)) band NotCrec) bor DiffBm),
            {values, Ntc, Unk1} = xav_a64_ptr_merge_a(maps:keys(al_at(A, 14)), al_at(A, 14), al_at(B, 14), Ncrec, #{}, Unk0),
            Unk1b = (xav_a64_ptr_only_b_loop(maps:keys(al_at(B, 14)), al_at(A, 14), Unk1) band NotCrec),
            {values, Nstk, Unk2} = xav_a64_ptr_merge_a(maps:keys(al_at(A, 15)), al_at(A, 15), al_at(B, 15), 0, #{}, Unk1b),
            Unk3 = xav_a64_ptr_only_b_loop(maps:keys(al_at(B, 15)), al_at(A, 15), Unk2),
            CsSaves = case ((al_len(al_at(A, 5)) =:= 0) orelse (al_len(al_at(B, 5)) =:= 0)) of
                true -> #{};
                false -> xav_a64_map_eq_inter_loop(maps:keys(al_at(A, 5)), al_at(A, 5), al_at(B, 5), #{})
            end,
            HpPre = case ((al_len(al_at(A, 8)) =:= 0) orelse (al_len(al_at(B, 8)) =:= 0)) of
                true -> #{};
                false -> xav_a64_map_eq_inter_loop(maps:keys(al_at(A, 8)), al_at(A, 8), al_at(B, 8), #{})
            end,
            Consts = case ((al_len(al_at(A, 13)) =:= 0) orelse (al_len(al_at(B, 13)) =:= 0)) of
                true -> #{};
                false -> xav_a64_map_eq_inter_loop(maps:keys(al_at(A, 13)), al_at(A, 13), al_at(B, 13), #{})
            end,
            HpRem = case (al_at(A, 10) < al_at(B, 10)) of
                true -> al_at(A, 10);
                false -> al_at(B, 10)
            end,
            SameX9s = ((al_at(A, 21) < 0) andalso (al_at(A, 21) =:= al_at(B, 21))),
            Nx9s = case al_truthy(SameX9s) of
                true -> al_at(A, 21);
                false -> 0
            end,
            Nflags = begin
                Fm = (al_at(A, 20) band al_at(B, 20)),
                case al_truthy(SameX9s) of
                    true -> Fm;
                    false -> (Fm band (4 bxor 63))
                end
            end,
            {values, true, xav_a64_mk_st(
    al_at(A, 0),
    al_at(A, 1),
    al_at(A, 2),
    al_at(A, 3),
    (al_at(A, 4) bor al_at(B, 4)),
    CsSaves,
    Nu,
    Num,
    HpPre,
    (al_at(A, 9) band al_at(B, 9)),
    HpRem,
    (al_at(A, 11) band al_at(B, 11)),
    (al_at(A, 12) band al_at(B, 12)),
    Consts,
    Ntc,
    Nstk,
    Unk3,
    (al_at(A, 17) band al_at(B, 17)),
    (al_at(A, 18) band al_at(B, 18)),
    Ncrec,
    Nflags,
    Nx9s
), ""}
        end
    end.

%% Return true when byte span `[elo, ehi)` is completely contained within audited public writable Thread-Context
%% (`x28`) slots (Appendix B of docs/AIR.md: 200=extra-argc, 208=catch-top, 216=mv-count, 224=mv-marker,
%% 232..263=mv-roots, 328=sandbox-fuel, 512..8703=extra-args [zero control/cap fields], 8704..8735=initial
%% catch frame; FFI slots 70016/70024/70056 forbidden under --strict-unpriv). Rejects wide stores spilling out.
% local
% -spec xav_a64_tc_store_span_ok_p(integer(), integer(), boolean()) -> boolean().
xav_a64_tc_store_span_ok_p(Elo, Ehi, StrictP) ->
    W = al_wrap((Ehi - Elo)),
    (((W =:= 8) andalso
            ((Elo =:= 200) orelse
                (Elo =:= 208) orelse
                (Elo =:= 216) orelse
                (Elo =:= 224) orelse
                (Elo =:= 328) orelse
                ((not al_truthy(StrictP)) andalso
                    ((Elo =:= 70016) orelse (Elo =:= 70024) orelse (Elo =:= 70056))))) orelse
        ((Elo >= 232) andalso (Ehi =< 264) andalso ((Elo band 7) =:= 0)) orelse
        ((Elo >= 512) andalso (Ehi =< 8704) andalso ((Elo band 7) =:= 0)) orelse
        ((Elo >= 8704) andalso (Ehi =< 8736) andalso ((Elo band 7) =:= 0))).

%% Return true when byte offset `off` is a plain-data/GC-value Thread-Context (`x28`) load slot
%% (any other TC load such as 0=base, 208=catch-top, 224=mv-marker, 504=stack-limit, 63424=arena-stack
%% yields an internal pointer and must taint the loaded register into `unk-m`).
% local
% -spec xav_a64_tc_plain_load_off_p(integer()) -> boolean().
xav_a64_tc_plain_load_off_p(Off) ->
    ((Off =:= 144) orelse
        (Off =:= 152) orelse
        (Off =:= 160) orelse
        (Off =:= 168) orelse
        (Off =:= 200) orelse
        (Off =:= 216) orelse
        ((Off >= 232) andalso (Off =< 256)) orelse
        ((Off >= 320) andalso (Off < 400)) orelse
        (Off =:= 496) orelse
        ((Off >= 512) andalso (Off < 8704)) orelse
        (Off =:= 65496)).

%% Compute `[lo, hi)` byte bounds of a memory store relative to its base register, or `(values nil -1 0 0)`.
% local
% -spec xav_a64_store_span(list()) -> {boolean(), integer(), integer(), integer()}.
xav_a64_store_span(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'stur-d'; AlCase_1 =:= 'str-d' -> O = al_nth(3, Ins),
        {values, true, al_nth(2, Ins), O, al_wrap((O + 8))};
        AlCase_2 when AlCase_2 =:= 'stur-w'; AlCase_2 =:= 'str-w'; AlCase_2 =:= 'stur-s'; AlCase_2 =:= 'str-s' -> O_1 = al_nth(3, Ins),
        {values, true, al_nth(2, Ins), O_1, al_wrap((O_1 + 4))};
        AlCase_3 when AlCase_3 =:= 'stur-h'; AlCase_3 =:= 'str-h' -> O_2 = al_nth(3, Ins),
        {values, true, al_nth(2, Ins), O_2, al_wrap((O_2 + 2))};
        AlCase_4 when AlCase_4 =:= 'stur-b'; AlCase_4 =:= 'str-b' -> O_3 = al_nth(3, Ins),
        {values, true, al_nth(2, Ins), O_3, al_wrap((O_3 + 1))};
        AlCase_5 when AlCase_5 =:= 'stur-q'; AlCase_5 =:= 'str-q' -> O_4 = al_nth(3, Ins),
        {values, true, al_nth(2, Ins), O_4, al_wrap((O_4 + 16))};
        AlCase_6 when AlCase_6 =:= 'stp-off'; AlCase_6 =:= 'stp-d-off' -> O_5 = al_wrap((8 * al_nth(4, Ins))),
        {values, true, al_nth(3, Ins), O_5, al_wrap((O_5 + 16))};
        'stp-q-off' -> O_6 = al_wrap((16 * al_nth(4, Ins))),
        {values, true, al_nth(3, Ins), O_6, al_wrap((O_6 + 32))};
        'stp-pre' -> O_7 = al_wrap((8 * al_nth(4, Ins))),
        {values, true, al_nth(3, Ins), O_7, al_wrap((O_7 + 16))};
        _ -> {values, nil, -1, 0, 0}
    end.

%% Return base register for an indexed or atomic store (`str-r*`, `stlr-*`, `stlxr-*`, LSE atomics), or -1.
% local
% -spec xav_a64_dyn_store_base(list()) -> integer().
xav_a64_dyn_store_base(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 'str-rx'; AlCase_1 =:= 'str-rw'; AlCase_1 =:= 'str-rh'; AlCase_1 =:= 'str-rb'; AlCase_1 =:= 'str-rd'; AlCase_1 =:= 'str-rs'; AlCase_1 =:= 'str-rq'; AlCase_1 =:= 'stlr-x'; AlCase_1 =:= 'stlr-w'; AlCase_1 =:= 'stlr-h'; AlCase_1 =:= 'stlr-b' -> al_nth(2, Ins);
        AlCase_2 when AlCase_2 =:= 'stlxr-x'; AlCase_2 =:= 'stlxr-w'; AlCase_2 =:= 'stlxr-h'; AlCase_2 =:= 'stlxr-b'; AlCase_2 =:= 'casal-x'; AlCase_2 =:= 'casal-w'; AlCase_2 =:= 'casal-h'; AlCase_2 =:= 'casal-b'; AlCase_2 =:= 'ldaddal-x'; AlCase_2 =:= 'ldaddal-w'; AlCase_2 =:= 'ldaddal-h'; AlCase_2 =:= 'ldaddal-b'; AlCase_2 =:= 'swpal-x'; AlCase_2 =:= 'swpal-w'; AlCase_2 =:= 'swpal-h'; AlCase_2 =:= 'swpal-b'; AlCase_2 =:= 'ldsetal-x'; AlCase_2 =:= 'ldsetal-w'; AlCase_2 =:= 'ldclral-x'; AlCase_2 =:= 'ldclral-w' -> al_nth(3, Ins);
        _ -> -1
    end.

%% Return the bitmask of all GPRs (bits 0..30) currently holding TC/stack/catch/unknown pointer provenance.
% local
% -spec xav_a64_map_bitmask_loop(xai_int_list(), integer()) -> integer().
xav_a64_map_bitmask_loop(Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            R = al_car(Ks),
            xav_a64_map_bitmask_loop(
                al_cdr(Ks),
                case ((R >= 0) andalso (R < 31)) of
                    true -> (Acc bor xav_bit(R));
                    false -> Acc
                end
            )
    end.

%% Return the bitmask of all GPRs (0..30) holding tracked or unknown TC/frame/stack/catch pointer provenance.
% local
% -spec xav_a64_all_ptr_mask(list()) -> integer().
xav_a64_all_ptr_mask(St) ->
    (xav_bit(28) bor (xav_bit(29) bor (al_at(St, 16) bor (al_at(St, 17) bor (al_at(St, 18) bor (al_at(St, 19) bor (xav_a64_map_bitmask_loop(maps:keys(al_at(St, 14)), 0) bor xav_a64_map_bitmask_loop(maps:keys(al_at(St, 15)), 0)))))))).

%% Check whether a memory store attempts to leak a tracked TC/frame/stack/catch pointer into unchecked memory.
% local
% -spec xav_a64_check_ptr_escape(list(), list(), integer(), integer(), string(), integer()) -> string().
xav_a64_check_ptr_escape(Ins, St, Base, Lo, FnName, Idx) ->
    Op = al_car(Ins),
    Vrm = case Op of
        AlCase_1 when AlCase_1 =:= 'casal-x'; AlCase_1 =:= 'casal-w'; AlCase_1 =:= 'casal-h'; AlCase_1 =:= 'casal-b' -> xav_a64_reg_bit(al_nth(2, Ins), nil);
        _ -> xav_a64_gpr_val_read_mask(Ins)
    end,
    Pm = xav_a64_all_ptr_mask(St),
    Esc = (Vrm band Pm),
    case (Esc =:= 0) of
        true -> "";
        false ->
            TcPtrs = al_at(St, 14),
            CrecM = al_at(St, 19),
            IsTc = ((Base =:= 28) orelse maps:is_key(Base, TcPtrs)),
            TcOff = case al_truthy(IsTc) of
                true ->
                    al_wrap((case (Base =:= 28) of
    true -> 0;
    false -> maps:get(Base, TcPtrs, nil)
end + Lo));
                false -> -1
            end,
            IsCrec = case ((Base < 31) andalso (not ((CrecM band xav_bit(Base)) =:= 0))) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(IsTc) of true -> ((TcOff >= 8704) andalso (TcOff =< 8728)); false -> nil end
            end,
            case (Ins =:= ['stp-pre', 29, 30, 31, -2]) of
                true -> "";
                false -> case ((Ins =:= ['stp-pre', 9, 30, 31, -2]) andalso (not ((al_at(St, 20) band 2) =:= 0))) of
                    true -> "";
                    false -> case ((Op =:= 'str-x') andalso
                        al_truthy(IsTc) andalso
                        (TcOff =:= 224) andalso
                        (maps:is_key(al_nth(1, Ins), al_at(St, 15)) orelse (al_nth(1, Ins) =:= 29))) of
                        true -> "";
                        false -> case ((Op =:= 'str-x') andalso
                            al_truthy(IsTc) andalso
                            (TcOff =:= 208) andalso
                            ((not (((CrecM bor al_at(St, 17)) band xav_bit(al_nth(1, Ins))) =:= 0)) orelse
                                (maps:is_key(al_nth(1, Ins), TcPtrs) andalso (maps:get(al_nth(1, Ins), TcPtrs, nil) =:= 8704)))) of
                            true -> "";
                            false -> case ((Op =:= 'str-x') andalso
                                al_truthy(IsCrec) andalso
                                (((Lo =:= 0) andalso (not ((al_at(St, 17) band xav_bit(al_nth(1, Ins))) =:= 0))) orelse
                                    ((Lo =:= 8) andalso (al_nth(1, Ins) =:= 29)) orelse
                                    ((Lo =:= 16) andalso maps:is_key(al_nth(1, Ins), al_at(St, 15))))) of
                                true -> "";
                                false -> case ((Op =:= 'stp-off') andalso
                                    al_truthy(IsCrec) andalso
                                    (Lo =:= 0) andalso
                                    (al_nth(2, Ins) =:= 29) andalso
                                    (not ((al_at(St, 17) band xav_bit(al_nth(1, Ins))) =:= 0))) of
                                    true -> "";
                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden store escaping TC/frame/stack pointer to memory")
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Resolve a stack base register (`31`=SP, `29`=FP when framed, or `stk-ptrs`) to its entry-SP-relative offset.
% local
% -spec xav_a64_stk_base_off(integer(), list()) -> {boolean(), integer()}.
xav_a64_stk_base_off(Base, St) ->
    case (Base =:= 31) of
        true -> {values, true, al_at(St, 0)};
        false -> case ((Base =:= 29) andalso al_truthy(al_at(St, 1))) of
            true -> {values, true, al_at(St, 3)};
            false -> case maps:is_key(Base, al_at(St, 15)) of
                true -> {values, true, maps:get(Base, al_at(St, 15), nil)};
                false -> {values, nil, 0}
            end
        end
    end.

%% Marker value in `consts` (slot 13) of a register holding a local code label address from `adr-lbl` (a catch
%% handler); a far-negative fixnum, so arithmetic with it never yields an accepted offset or size.
% local
% -spec xav_a64_code_lbl_mark() -> integer().
xav_a64_code_lbl_mark() ->
    -1152921504606846975.

%% True when register rt may be stored into catch record field f (byte offset): 0 the previous catch top (catch-top
%% provenance), 8 the frame pointer x29, 16 a stack pointer, 24 a local code label (the handler).
% local
% -spec xav_a64_crec_field_ok_p(integer(), integer(), list()) -> boolean().
xav_a64_crec_field_ok_p(Rt, F, St) ->
    case (F =:= 0) of
        true -> ((Rt < 31) andalso (not ((al_at(St, 17) band xav_bit(Rt)) =:= 0)));
        false -> case (F =:= 8) of
            true -> (Rt =:= 29);
            false -> case (F =:= 16) of
                true -> maps:is_key(Rt, al_at(St, 15));
                false -> case (F =:= 24) of
                    true -> (maps:is_key(Rt, al_at(St, 13)) andalso
                        (maps:get(Rt, al_at(St, 13), nil) =:= xav_a64_code_lbl_mark()));
                    false -> nil
                end
            end
        end
    end.

%% True when store ins writes catch record fields from field offset f only with verified values: one `str-x` field,
%% or the `stp-off` {previous top, x29} head at field 0.
% local
% -spec xav_a64_crec_store_ok_p(list(), integer(), list()) -> boolean().
xav_a64_crec_store_ok_p(Ins, F, St) ->
    case (al_car(Ins) =:= 'str-x') of
        true -> xav_a64_crec_field_ok_p(al_nth(1, Ins), F, St);
        false -> case (al_car(Ins) =:= 'stp-off') of
            true -> case (F =:= 0) of
                true ->
                    case al_truthy(xav_a64_crec_field_ok_p(al_nth(1, Ins), 0, St)) of
                        true ->
                            xav_a64_crec_field_ok_p(al_nth(2, Ins), 8, St);
                        false -> nil
                    end;
                false -> nil
            end;
            false -> nil
        end
    end.

%% True when a store to the catch top [x28 + 208] installs a verified catch record, restores a previous catch top or
%% installs the TC initial catch frame (x28 + 8704).
% local
% -spec xav_a64_catch_top_src_ok_p(list(), list()) -> boolean().
xav_a64_catch_top_src_ok_p(Ins, St) ->
    Rt = al_nth(1, Ins),
    ((al_car(Ins) =:= 'str-x') andalso
        (Rt < 31) andalso
        ((not (((al_at(St, 17) bor al_at(St, 19)) band xav_bit(Rt)) =:= 0)) orelse
            (maps:is_key(Rt, al_at(St, 14)) andalso (maps:get(Rt, al_at(St, 14), nil) =:= 8704)))).

%% Check a store through `sp` (31), `x29` (29), `x28` (28), `stk-ptrs`, `tc-ptrs`, `crec-m`, or `unk-m`
%% for below-SP writes, saved FP/LR/caller-frame clobber, private TC writes, and pointer escape.
% local
% -spec xav_a64_check_store(list(), list(), boolean(), string(), integer()) -> string().
xav_a64_check_store(Ins, St, StrictP, FnName, Idx) ->
    Op = al_car(Ins),
    TcPtrs = al_at(St, 14),
    StkPtrs = al_at(St, 15),
    UnkM = al_at(St, 16),
    CrecM = al_at(St, 19),
    Dbase = xav_a64_dyn_store_base(Ins),
    case (Dbase >= 0) of
        true -> case ((Dbase =:= 28) orelse
            (Dbase =:= 29) orelse
            (Dbase =:= 31) orelse
            maps:is_key(Dbase, TcPtrs) orelse
            maps:is_key(Dbase, StkPtrs) orelse
            ((Dbase < 31) andalso
                (not (((UnkM bor (al_at(St, 17) bor (al_at(St, 18) bor CrecM))) band xav_bit(Dbase)) =:= 0)))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indexed/atomic store through frame/stack/TC base x" ++ al_str(Dbase));
            false -> xav_a64_check_ptr_escape(Ins, St, Dbase, 0, FnName, Idx)
        end;
        false -> {values, IsSt, Base, Lo, Hi} = xav_a64_store_span(Ins),
        case (not al_truthy(IsSt)) of
            true -> "";
            false ->
                EEsc = xav_a64_check_ptr_escape(Ins, St, Base, Lo, FnName, Idx),
                case (not (EEsc =:= "")) of
                    true -> EEsc;
                    false -> case (Ins =:= ['stp-pre', 29, 30, 31, -2]) of
                        true -> "";
                        false -> case ((Op =:= 'stp-pre') andalso (Base =:= 31)) of
                            true -> Nsp = al_wrap((al_at(St, 0) + Lo)),
                            Lim = case (al_truthy(al_at(St, 1)) orelse al_truthy(al_at(St, 2))) of
                                true -> al_at(St, 3);
                                false -> 0
                            end,
                            case ((Lo < 0) andalso ((Nsp band 15) =:= 0) andalso (al_wrap((Nsp + 16)) =< Lim)) of
                                true -> "";
                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": unbalanced or out-of-frame stp-pre on sp")
                            end;
                            false -> case ((Base =:= 31) orelse (Base =:= 29) orelse maps:is_key(Base, StkPtrs)) of
                                true -> case ((Base =:= 29) andalso (not al_truthy(al_at(St, 1)))) of
                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": store through x29 in unframed function");
                                    false ->
                                        {values, Okb, Boff} = xav_a64_stk_base_off(Base, St),
                                        Elo = al_wrap((Boff + Lo)),
                                        Ehi = al_wrap((Boff + Hi)),
                                        Lim_1 = case (al_truthy(al_at(St, 1)) orelse al_truthy(al_at(St, 2))) of
                                            true -> al_at(St, 3);
                                            false -> 0
                                        end,
                                        case ((Base =:= 31) andalso (not ((al_at(St, 0) band 15) =:= 0))) of
                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned stack pointer sp on sp-relative store");
                                            false -> case (Elo < al_at(St, 0)) of
                                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": write below stack pointer sp at offset " ++ al_str(Elo));
                                                false -> case (Ehi > Lim_1) of
                                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": store overwrites saved x29/x30 or caller frame");
                                                    false -> ""
                                                end
                                            end
                                        end
                                end;
                                false -> case ((Base =:= 28) orelse maps:is_key(Base, TcPtrs)) of
                                    true -> Boff_1 = case (Base =:= 28) of
                                        true -> 0;
                                        false -> maps:get(Base, TcPtrs, nil)
                                    end,
                                    Elo_1 = al_wrap((Boff_1 + Lo)),
                                    Ehi_1 = al_wrap((Boff_1 + Hi)),
                                    case (not al_truthy(xav_a64_tc_store_span_ok_p(Elo_1, Ehi_1, StrictP))) of
                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden write to private TC slot [x28 + " ++ al_str(Elo_1) ++ "]");
                                        false -> case ((Elo_1 < 8736) andalso
                                            (Ehi_1 > 8704) andalso
                                            (not al_truthy(xav_a64_crec_store_ok_p(Ins, al_wrap((Elo_1 - 8704)), St)))) of
                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": unverified catch record field store at [x28 + " ++ al_str(Elo_1) ++ "]");
                                            false -> case ((Elo_1 < 216) andalso
                                                (Ehi_1 > 208) andalso
                                                ((not (Elo_1 =:= 208)) orelse
                                                    (not (Ehi_1 =:= 216)) orelse
                                                    (not al_truthy(xav_a64_catch_top_src_ok_p(Ins, St))))) of
                                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": catch top [x28 + 208] set to an unverified catch record");
                                                false -> ""
                                            end
                                        end
                                    end;
                                    false -> case ((Base < 31) andalso (not ((CrecM band xav_bit(Base)) =:= 0))) of
                                        true -> case al_truthy(xav_a64_crec_store_ok_p(Ins, Lo, St)) of
                                            true -> "";
                                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": unverified catch record field store at offset " ++ al_str(Lo))
                                        end;
                                        false -> case ((Base < 31) andalso
                                            (not (((UnkM bor (al_at(St, 17) bor al_at(St, 18))) band xav_bit(Base)) =:= 0))) of
                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": store through unknown-offset frame/TC pointer x" ++ al_str(Base));
                                            false -> ""
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
        end
    end.

%% Invalidate any callee-saved slot entry in `cs-saves` whose 8-byte slot overlaps `[lo, hi)` (except `keep1`/`keep2`).
% local
% -spec xav_a64_inval_cs_slots(xai_int_list(), xai_int_int_map(), integer(), integer(), integer(), integer()) -> xai_int_int_map().
xav_a64_inval_cs_slots(Ks, Cs, Lo, Hi, Keep1, Keep2) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Cs;
        false ->
            R = al_car(Ks),
            Off = maps:get(R, Cs, nil),
            case ((not (R =:= Keep1)) andalso
                (not (R =:= Keep2)) andalso
                (Off < Hi) andalso
                (al_wrap((Off + 8)) > Lo)) of
                true -> xav_a64_inval_cs_slots(al_cdr(Ks), maps:remove(R, Cs), Lo, Hi, Keep1, Keep2);
                false -> xav_a64_inval_cs_slots(al_cdr(Ks), Cs, Lo, Hi, Keep1, Keep2)
            end
    end.

%% Update callee-saved `(cs-dirty, cs-saves)` across one instruction in unified entry-SP-relative coordinates
%% (covering `x29`, `sp`, and derived `stk-ptrs` saves, reloads, and clobbering stores).
% local
% -spec xav_a64_step_cs(list(), list(), integer()) -> {integer(), xai_int_int_map()}.
xav_a64_step_cs(Ins, St, Wmask) ->
    Op = al_car(Ins),
    Dirty = al_at(St, 4),
    Saves = al_at(St, 5),
    case ((Op =:= 'stur-x') orelse (Op =:= 'str-x')) of
        true -> {values, IsStk, Boff} = xav_a64_stk_base_off(al_nth(2, Ins), St),
        case (not al_truthy(IsStk)) of
            true -> {values, Dirty, Saves};
            false ->
                Rt = al_nth(1, Ins),
                Off = al_wrap((Boff + al_nth(3, Ins))),
                IsSave = ((Rt >= 19) andalso (Rt =< 25) andalso ((Dirty band xav_bit(al_wrap((Rt - 19)))) =:= 0)),
                S1 = xav_a64_inval_cs_slots(
                    maps:keys(Saves),
                    Saves,
                    Off,
                    al_wrap((Off + 8)),
                    case al_truthy(IsSave) of
                        true -> Rt;
                        false -> -1
                    end,
                    -1
                ),
                {values, Dirty, case al_truthy(IsSave) of
    true -> al_put(S1, Rt, Off);
    false -> S1
end}
        end;
        false -> case (Op =:= 'stp-off') of
            true -> {values, IsStk_1, Boff_1} = xav_a64_stk_base_off(al_nth(3, Ins), St),
            case (not al_truthy(IsStk_1)) of
                true -> {values, Dirty, Saves};
                false ->
                    R1 = al_nth(1, Ins),
                    R2 = al_nth(2, Ins),
                    Off_1 = al_wrap((Boff_1 + al_wrap((8 * al_nth(4, Ins))))),
                    S1Ok = ((R1 >= 19) andalso (R1 =< 25) andalso ((Dirty band xav_bit(al_wrap((R1 - 19)))) =:= 0)),
                    S2Ok = ((R2 >= 19) andalso (R2 =< 25) andalso ((Dirty band xav_bit(al_wrap((R2 - 19)))) =:= 0)),
                    S0 = xav_a64_inval_cs_slots(
                        maps:keys(Saves),
                        Saves,
                        Off_1,
                        al_wrap((Off_1 + 16)),
                        case al_truthy(S1Ok) of
                            true -> R1;
                            false -> -1
                        end,
                        case al_truthy(S2Ok) of
                            true -> R2;
                            false -> -1
                        end
                    ),
                    S1_1 = case al_truthy(S1Ok) of
                        true -> al_put(S0, R1, Off_1);
                        false -> S0
                    end,
                    S2 = case al_truthy(S2Ok) of
                        true -> al_put(S1_1, R2, al_wrap((Off_1 + 8)));
                        false -> S1_1
                    end,
                    {values, Dirty, S2}
            end;
            false -> case ((Op =:= 'ldur-x') orelse (Op =:= 'ldr-x')) of
                true -> Rt_1 = al_nth(1, Ins),
                {values, IsStk_2, Boff_2} = xav_a64_stk_base_off(al_nth(2, Ins), St),
                case (al_truthy(IsStk_2) andalso (Rt_1 >= 19) andalso (Rt_1 =< 25)) of
                    true ->
                        B = xav_bit(al_wrap((Rt_1 - 19))),
                        Off_2 = al_wrap((Boff_2 + al_nth(3, Ins))),
                        case (maps:is_key(Rt_1, Saves) andalso (maps:get(Rt_1, Saves, nil) =:= Off_2)) of
                            true -> {values, (Dirty band (B bxor 127)), Saves};
                            false -> {values, (Dirty bor B), Saves}
                        end;
                    false -> {values, (Dirty bor ((Wmask bsr 19) band 127)), Saves}
                end;
                false -> case (Op =:= 'ldp-off') of
                    true -> {values, IsStk_3, Boff_3} = xav_a64_stk_base_off(al_nth(3, Ins), St),
                    case (not al_truthy(IsStk_3)) of
                        true -> {values, (Dirty bor ((Wmask bsr 19) band 127)), Saves};
                        false ->
                            R1_1 = al_nth(1, Ins),
                            R2_1 = al_nth(2, Ins),
                            Off_3 = al_wrap((Boff_3 + al_wrap((8 * al_nth(4, Ins))))),
                            D1 = case ((R1_1 >= 19) andalso (R1_1 =< 25)) of
                                true ->
                                    B_1 = xav_bit(al_wrap((R1_1 - 19))),
                                    case (maps:is_key(R1_1, Saves) andalso (maps:get(R1_1, Saves, nil) =:= Off_3)) of
                                        true -> (Dirty band (B_1 bxor 127));
                                        false -> (Dirty bor B_1)
                                    end;
                                false -> Dirty
                            end,
                            D2 = case ((R2_1 >= 19) andalso (R2_1 =< 25)) of
                                true ->
                                    B_2 = xav_bit(al_wrap((R2_1 - 19))),
                                    case (maps:is_key(R2_1, Saves) andalso (maps:get(R2_1, Saves, nil) =:= al_wrap((Off_3 + 8)))) of
                                        true -> (D1 band (B_2 bxor 127));
                                        false -> (D1 bor B_2)
                                    end;
                                false -> D1
                            end,
                            {values, D2, Saves}
                    end;
                    false -> {values, IsSt, Base, Lo, Hi} = xav_a64_store_span(Ins),
                    {values, IsStk_4, Boff_4} = case al_truthy(IsSt) of
                        true -> xav_a64_stk_base_off(Base, St);
                        false -> {values, nil, 0}
                    end,
                    S1_2 = case al_truthy(IsStk_4) of
                        true ->
                            xav_a64_inval_cs_slots(
                                maps:keys(Saves),
                                Saves,
                                al_wrap((Boff_4 + Lo)),
                                al_wrap((Boff_4 + Hi)),
                                -1,
                                -1
                            );
                        false -> Saves
                    end,
                    CsW = ((Wmask bsr 19) band 127),
                    {values, (Dirty bor CsW), S1_2}
                end
            end
        end
    end.

%% Resolve a base register to its exact `x28` TC offset if it is `x28` or in `tc-ptrs`, else `(values nil 0)`.
% local
% -spec xav_a64_tc_base_off(integer(), xai_int_int_map()) -> {boolean(), integer()}.
xav_a64_tc_base_off(Base, TcPtrs) ->
    case (Base =:= 28) of
        true -> {values, true, 0};
        false -> case maps:is_key(Base, TcPtrs) of
            true -> {values, true, maps:get(Base, TcPtrs, nil)};
            false -> {values, nil, 0}
        end
    end.

%% Verify heap/TC register (`x26`, `x27`, `x28`) and platform register (`x18`) write legality, returning
%% `(values err new-hp-rem)` where every bump of `x27` must prove `x27' <= x26` via `hp-cand` or `hp-rem`.
% local
% -spec xav_a64_check_reserved_writes(list(), list(), integer(), boolean(), string(), integer()) -> {string(), integer()}.
xav_a64_check_reserved_writes(Ins, St, Wmask, StrictP, FnName, Idx) ->
    Op = al_car(Ins),
    HpRem = al_at(St, 10),
    Consts = al_at(St, 13),
    TcPtrs = al_at(St, 14),
    Flags = al_at(St, 20),
    case (not ((Wmask band xav_bit(18)) =:= 0)) of
        true -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden write to platform register x18"), 0};
        false -> case (not ((Wmask band xav_bit(28)) =:= 0)) of
            true -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden modification of TC register x28"), 0};
            false -> case (not ((Wmask band xav_bit(26)) =:= 0)) of
                true -> case ((not al_truthy(StrictP)) andalso
                    ((Op =:= 'ldr-x') orelse (Op =:= 'ldur-x')) andalso
                    (al_nth(1, Ins) =:= 26)) of
                    true ->
                        {values, IsTc, Toff} = xav_a64_tc_base_off(al_nth(2, Ins), TcPtrs),
                        case (al_truthy(IsTc) andalso (al_wrap((Toff + al_nth(3, Ins))) =:= 70024)) of
                            true -> {values, "", 0};
                            false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden modification of heap-limit register x26"), 0}
                        end;
                    false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden modification of heap-limit register x26"), 0}
                end;
                false -> case (not ((Wmask band xav_bit(27)) =:= 0)) of
                    true -> case (((Op =:= 'add-i') orelse (Op =:= 'add-i12')) andalso
                        (al_nth(1, Ins) =:= 27) andalso
                        (al_nth(2, Ins) =:= 27)) of
                        true -> Step = case (Op =:= 'add-i12') of
                            true -> al_wrap((al_nth(3, Ins) * 4096));
                            false -> al_nth(3, Ins)
                        end,
                        case ((Step =< 0) orelse (not ((Step band 7) =:= 0))) of
                            true -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned or non-positive heap pointer bump on x27"), 0};
                            false -> case (Step > HpRem) of
                                true -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": unchecked heap pointer bump on x27 without x26 limit proof"), 0};
                                false -> {values, "", al_wrap((HpRem - Step))}
                            end
                        end;
                        false -> case (((Op =:= 'add-r') orelse (Op =:= 'add-ext')) andalso
                            (al_nth(1, Ins) =:= 27) andalso
                            (al_nth(2, Ins) =:= 27) andalso
                            maps:is_key(al_nth(3, Ins), Consts)) of
                            true -> Step_1 = maps:get(al_nth(3, Ins), Consts, nil),
                            case ((Step_1 > 0) andalso ((Step_1 band 7) =:= 0) andalso (Step_1 =< HpRem)) of
                                true -> {values, "", al_wrap((HpRem - Step_1))};
                                false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": unchecked heap pointer bump on x27 without x26 limit proof"), 0}
                            end;
                            false -> case ((Op =:= 'mov-rr') andalso
                                (al_nth(1, Ins) =:= 27) andalso
                                (al_nth(2, Ins) < 31) andalso
                                (not ((al_at(St, 9) band xav_bit(al_nth(2, Ins))) =:= 0))) of
                                true -> {values, "", 0};
                                false -> case (((Op =:= 'add-i') orelse (Op =:= 'add-i12')) andalso
                                    (al_nth(1, Ins) =:= 27) andalso
                                    (al_nth(2, Ins) =:= 0) andalso
                                    (not ((Flags band 1) =:= 0))) of
                                    true -> Step_2 = case (Op =:= 'add-i12') of
                                        true -> al_wrap((al_nth(3, Ins) * 4096));
                                        false -> al_nth(3, Ins)
                                    end,
                                    case ((Step_2 > 0) andalso ((Step_2 band 7) =:= 0) andalso (Step_2 =< HpRem)) of
                                        true -> {values, "", al_wrap((HpRem - Step_2))};
                                        false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0}
                                    end;
                                    false -> case ((Op =:= 'add-r') andalso
                                        (al_nth(1, Ins) =:= 27) andalso
                                        (al_nth(2, Ins) =:= 0) andalso
                                        (not ((Flags band 1) =:= 0)) andalso
                                        maps:is_key(al_nth(3, Ins), Consts)) of
                                        true -> Step_3 = maps:get(al_nth(3, Ins), Consts, nil),
                                        case ((Step_3 > 0) andalso ((Step_3 band 7) =:= 0) andalso (Step_3 =< HpRem)) of
                                            true -> {values, "", al_wrap((HpRem - Step_3))};
                                            false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0}
                                        end;
                                        false -> case ((not al_truthy(StrictP)) andalso
                                            ((Op =:= 'ldr-x') orelse (Op =:= 'ldur-x')) andalso
                                            (al_nth(1, Ins) =:= 27)) of
                                            true -> {values, IsTc_1, Toff_1} = xav_a64_tc_base_off(al_nth(2, Ins), TcPtrs),
                                            case (al_truthy(IsTc_1) andalso (al_wrap((Toff_1 + al_nth(3, Ins))) =:= 70016)) of
                                                true -> {values, "", 0};
                                                false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": corrupted heap pointer x27"), 0}
                                            end;
                                            false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": corrupted heap pointer x27"), 0}
                                        end
                                    end
                                end
                            end
                        end
                    end;
                    false -> case ((Op =:= bl) andalso (al_nth(1, Ins) =:= "rt_alloc")) of
                        true -> {values, "", case (maps:is_key(0, Consts) andalso (maps:get(0, Consts, nil) > 0)) of
    true -> maps:get(0, Consts, nil);
    false -> 0
end};
                        false -> case ((Op =:= bl) orelse (Op =:= blr)) of
                            true -> {values, "", 0};
                            false -> {values, "", HpRem}
                        end
                    end
                end
            end
        end
    end.

%% Advance per-GPR unsigned upper bounds `(ubnds, um)` across one AArch64 instruction.
% local
% -spec xav_a64_step_ubnds(list(), xai_int_int_map(), integer(), integer()) -> {xai_int_int_map(), integer()}.
xav_a64_step_ubnds(Ins, Ubnds, Um, Wmask) ->
    Op = al_car(Ins),
    case Op of
        movz -> Rd = al_nth(1, Ins),
        Imm = al_nth(2, Ins),
        Hw = al_nth(3, Ins),
        case ((Rd < 31) andalso (Hw =:= 0)) of
            true -> {values, al_put(Ubnds, Rd, al_wrap((Imm + 1))), (Um bor xav_bit(Rd))};
            false -> xav_a64_ubnd_kill(Ubnds, Um, Wmask)
        end;
        'mov-rr' -> Rd_1 = al_nth(1, Ins),
        Rn = al_nth(2, Ins),
        case ((Rd_1 < 31) andalso (Rn < 31) andalso (not ((Um band xav_bit(Rn)) =:= 0))) of
            true -> {values, al_put(Ubnds, Rd_1, maps:get(Rn, Ubnds, nil)), (Um bor xav_bit(Rd_1))};
            false -> xav_a64_ubnd_kill(Ubnds, Um, Wmask)
        end;
        'and-bm' -> Rd_2 = al_nth(1, Ins),
        Immr = al_nth(3, Ins),
        Imms = al_nth(4, Ins),
        case ((Rd_2 < 31) andalso (Immr =:= 0) andalso (Imms >= 0) andalso (Imms =< 30)) of
            true -> {values, al_put(Ubnds, Rd_2, al_wrap((1 bsl (al_wrap((Imms + 1)) band 63)))), (Um bor xav_bit(Rd_2))};
            false -> xav_a64_ubnd_kill(Ubnds, Um, Wmask)
        end;
        ubfm -> Rd_3 = al_nth(1, Ins),
        Immr_1 = al_nth(3, Ins),
        Imms_1 = al_nth(4, Ins),
        case ((Rd_3 < 31) andalso (Imms_1 =:= 63) andalso (Immr_1 >= 33)) of
            true -> {values, al_put(Ubnds, Rd_3, al_wrap((1 bsl (al_wrap((64 - Immr_1)) band 63)))), (Um bor xav_bit(Rd_3))};
            false -> case ((Rd_3 < 31) andalso (Imms_1 >= Immr_1) andalso (al_wrap((Imms_1 - Immr_1)) =< 30)) of
                true -> {values, al_put(Ubnds, Rd_3, al_wrap((1 bsl (al_wrap((al_wrap((Imms_1 - Immr_1)) + 1)) band 63)))), (Um bor xav_bit(Rd_3))};
                false -> xav_a64_ubnd_kill(Ubnds, Um, Wmask)
            end
        end;
        AlCase_1 when AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldr-rb' -> Rd_4 = al_nth(1, Ins),
        case (Rd_4 < 31) of
            true -> {values, al_put(Ubnds, Rd_4, 256), (Um bor xav_bit(Rd_4))};
            false -> {values, Ubnds, Um}
        end;
        AlCase_2 when AlCase_2 =:= 'ldr-h'; AlCase_2 =:= 'ldur-h'; AlCase_2 =:= 'ldr-rh' -> Rd_5 = al_nth(1, Ins),
        case (Rd_5 < 31) of
            true -> {values, al_put(Ubnds, Rd_5, 65536), (Um bor xav_bit(Rd_5))};
            false -> {values, Ubnds, Um}
        end;
        cset -> Rd_6 = al_nth(1, Ins),
        case (Rd_6 < 31) of
            true -> {values, al_put(Ubnds, Rd_6, 2), (Um bor xav_bit(Rd_6))};
            false -> {values, Ubnds, Um}
        end;
        _ -> xav_a64_ubnd_kill(Ubnds, Um, Wmask)
    end.

%% Advance tracked small GPR constants `consts` (used for large `sub-ext sp` and `add-r x27` checks).
% local
% -spec xav_a64_step_consts(list(), xai_int_int_map(), integer()) -> xai_int_int_map().
xav_a64_step_consts(Ins, Consts, Wmask) ->
    Op = al_car(Ins),
    case ((Op =:= 'adr-lbl') andalso
        (al_nth(1, Ins) < 31) andalso
        al_truthy(xav_a64_local_lbl_p(al_nth(2, Ins)))) of
        true -> al_put(Consts, al_nth(1, Ins), xav_a64_code_lbl_mark());
        false -> case ((Op =:= movz) andalso (al_nth(1, Ins) < 31)) of
            true -> Rd = al_nth(1, Ins),
            Imm = al_nth(2, Ins),
            Hw = al_nth(3, Ins),
            case (Hw =< 2) of
                true -> al_put(Consts, Rd, al_wrap((Imm bsl (al_wrap((Hw * 16)) band 63))));
                false -> maps:remove(Rd, Consts)
            end;
            false -> case ((Op =:= movk) andalso
                (al_nth(1, Ins) < 31) andalso
                maps:is_key(al_nth(1, Ins), Consts) andalso
                (al_nth(3, Ins) =< 2)) of
                true -> Rd_1 = al_nth(1, Ins),
                Imm_1 = al_nth(2, Ins),
                Sh = al_wrap((al_nth(3, Ins) * 16)),
                Old = maps:get(Rd_1, Consts, nil),
                Cleared = (Old band (al_wrap((65535 bsl (Sh band 63))) bxor 281474976710655)),
                al_put(Consts, Rd_1, (Cleared bor al_wrap((Imm_1 bsl (Sh band 63)))));
                false -> case ((Op =:= 'mov-rr') andalso
                    (al_nth(1, Ins) < 31) andalso
                    (al_nth(2, Ins) < 31) andalso
                    maps:is_key(al_nth(2, Ins), Consts)) of
                    true -> al_put(Consts, al_nth(1, Ins), maps:get(al_nth(2, Ins), Consts, nil));
                    false -> xav_a64_del_mask_loop(Consts, Wmask, 0)
                end
            end
        end
    end.

%% Advance stack/frame fields `(sp-off framed fp-saved fp-off)` and check `x29`/`x30`/`sp` invariants.
% local
% -spec xav_a64_step_frame(list(), list(), integer(), string(), integer(), boolean()) -> {boolean(), integer(), boolean(), boolean(), integer(), string()}.
xav_a64_step_frame(Ins, St, Wmask, FnName, Idx, NextBrk) ->
    Op = al_car(Ins),
    Sp = al_at(St, 0),
    Fr = al_at(St, 1),
    Fps = al_at(St, 2),
    Fpo = al_at(St, 3),
    Consts = al_at(St, 13),
    case (Ins =:= ['stp-pre', 29, 30, 31, -2]) of
        true -> case (al_truthy(Fr) orelse al_truthy(Fps)) of
            true -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": nested stp-pre x29/x30 while frame is active")};
            false -> {values, true, al_wrap((Sp - 16)), nil, true, al_wrap((Sp - 16)), ""}
        end;
        false -> case ((Op =:= 'stp-pre') andalso (al_nth(3, Ins) =:= 31)) of
            true -> D = al_wrap((8 * al_nth(4, Ins))),
            case ((D < 0) andalso ((D band 15) =:= 0)) of
                true -> {values, true, al_wrap((Sp + D)), Fr, Fps, Fpo, ""};
                false -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned or non-negative stp-pre on sp")}
            end;
            false -> case (Ins =:= ['ldp-post', 29, 30, 31, 2]) of
                true -> case (al_truthy(Fps) andalso (Sp =:= Fpo)) of
                    true -> {values, true, al_wrap((Sp + 16)), nil, nil, 0, ""};
                    false -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": unbalanced ldp-post x29/x30 (fps=" ++ al_str(Fps) ++ " sp=" ++ al_str(Sp) ++ " fp=" ++ al_str(Fpo) ++ ")")}
                end;
                false -> case ((Op =:= 'ldp-post') andalso (al_nth(3, Ins) =:= 31)) of
                    true -> D_1 = al_wrap((8 * al_nth(4, Ins))),
                    Nsp = al_wrap((Sp + D_1)),
                    case ((not ((Wmask band (xav_bit(29) bor xav_bit(30))) =:= 0)) andalso
                        (not ((Ins =:= ['ldp-post', 9, 30, 31, 2]) andalso
                            (not ((al_at(St, 20) band 4) =:= 0)) andalso
                            (al_at(St, 21) < 0) andalso
                            (Sp =:= al_at(St, 21))))) of
                        true -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": ldp-post reloads x29/x30 from an unverified stack slot")};
                        false -> case ((D_1 > 0) andalso
                            ((D_1 band 15) =:= 0) andalso
                            (Nsp =< case (al_truthy(Fr) orelse al_truthy(Fps)) of
                                true -> Fpo;
                                false -> 0
                            end)) of
                            true -> {values, true, Nsp, Fr, Fps, Fpo, ""};
                            false -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": unbalanced ldp-post on sp")}
                        end
                    end;
                    false -> case (Ins =:= ['mov-rr', 29, 31]) of
                        true -> case (al_truthy(Fps) andalso (not al_truthy(Fr)) andalso (Sp =:= Fpo)) of
                            true -> {values, true, Sp, true, true, Fpo, ""};
                            false -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": corrupted frame pointer x29 setup")}
                        end;
                        false -> case (Ins =:= ['mov-rr', 31, 29]) of
                            true -> case al_truthy(Fr) of
                                true -> {values, true, Fpo, Fr, Fps, Fpo, ""};
                                false -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": mov sp, x29 without active frame")}
                            end;
                            false -> case ((Op =:= 'mov-rr') andalso (al_nth(1, Ins) =:= 31)) of
                                true -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": untracked modification of sp")};
                                false -> case (((Op =:= 'sub-i') orelse (Op =:= 'sub-i12') orelse (Op =:= 'add-i') orelse (Op =:= 'add-i12')) andalso
                                    (al_nth(1, Ins) =:= 31)) of
                                    true -> case (not (al_nth(2, Ins) =:= 31)) of
                                        true -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": sp set from non-sp base register")};
                                        false ->
                                            Mag = case ((Op =:= 'sub-i12') orelse (Op =:= 'add-i12')) of
                                                true -> al_wrap((al_nth(3, Ins) * 4096));
                                                false -> al_nth(3, Ins)
                                            end,
                                            Nsp_1 = case ((Op =:= 'sub-i') orelse (Op =:= 'sub-i12')) of
                                                true -> al_wrap((Sp - Mag));
                                                false -> al_wrap((Sp + Mag))
                                            end,
                                            case (not ((Nsp_1 band 15) =:= 0)) of
                                                true -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned stack pointer sp (" ++ al_str(Nsp_1) ++ ")")};
                                                false -> case (Nsp_1 > case (al_truthy(Fr) orelse al_truthy(Fps)) of
                                                    true -> Fpo;
                                                    false -> 0
                                                end) of
                                                    true -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": stack pointer sp raised above frame base")};
                                                    false -> {values, true, Nsp_1, Fr, Fps, Fpo, ""}
                                                end
                                            end
                                    end;
                                    false -> case (((Op =:= 'sub-ext') orelse (Op =:= 'add-ext')) andalso (al_nth(1, Ins) =:= 31)) of
                                        true -> case ((al_nth(2, Ins) =:= 31) andalso maps:is_key(al_nth(3, Ins), Consts)) of
                                            true ->
                                                Mag_1 = maps:get(al_nth(3, Ins), Consts, nil),
                                                Nsp_2 = case (Op =:= 'sub-ext') of
                                                    true -> al_wrap((Sp - Mag_1));
                                                    false -> al_wrap((Sp + Mag_1))
                                                end,
                                                case ((Mag_1 > 0) andalso
                                                    ((Nsp_2 band 15) =:= 0) andalso
                                                    (Nsp_2 =< case (al_truthy(Fr) orelse al_truthy(Fps)) of
                                                        true -> Fpo;
                                                        false -> 0
                                                    end)) of
                                                    true -> {values, true, Nsp_2, Fr, Fps, Fpo, ""};
                                                    false -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned or out-of-range sp ext adjustment")}
                                                end;
                                            false -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": unknown dynamic sp adjustment")}
                                        end;
                                        false -> case (not ((Wmask band xav_bit(29)) =:= 0)) of
                                            true -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": corrupted frame pointer x29")};
                                            false -> case ((Op =:= bl) orelse (Op =:= blr)) of
                                                true -> NoreturnTrap = case (Op =:= bl) of
                                                    true ->
                                                        case al_truthy(xav_a64_trap_lbl_p(al_nth(1, Ins))) of true -> NextBrk; false -> nil end;
                                                    false -> nil
                                                end,
                                                case (not ((Sp band 15) =:= 0)) of
                                                    true -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned stack pointer sp at call")};
                                                    false -> case ((not al_truthy(Fps)) andalso (not al_truthy(NoreturnTrap))) of
                                                        true -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": call clobbers unsaved link register x30")};
                                                        false -> {values, true, Sp, Fr, Fps, Fpo, ""}
                                                    end
                                                end;
                                                false -> case (not ((Wmask band xav_bit(30)) =:= 0)) of
                                                    true -> {values, nil, Sp, Fr, Fps, Fpo, (FnName ++ "@" ++ al_str(Idx) ++ ": corrupted link register x30")};
                                                    false -> {values, true, Sp, Fr, Fps, Fpo, ""}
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

%% Check function exit invariants at `ret`, non-trap tail-`b`, or closure tail-`br`.
% local
% -spec xav_a64_check_exit(list(), string(), integer(), string()) -> string().
xav_a64_check_exit(St, FnName, Idx, What) ->
    case (al_truthy(al_at(St, 1)) orelse al_truthy(al_at(St, 2))) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ What ++ " with unbalanced x29/x30 frame still active");
        false -> case (not (al_at(St, 0) =:= 0)) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ What ++ " with unbalanced stack pointer sp (" ++ al_str(al_at(St, 0)) ++ ")");
            false -> case (not (al_at(St, 4) =:= 0)) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ What ++ " with unrestored callee-saved register(s) mask=" ++ al_str(al_at(St, 4)));
                false -> ""
            end
        end
    end.

%% Advance exact `tc-ptrs`, `stk-ptrs` (unified entry-SP-relative, framed or unframed), `unk-m`, and catch-record
%% provenance `(ctop-m, ccand-m, crec-m)` using a strict whitelist: ANY non-whitelisted op reading a pointer value
%% taints its written GPRs into `unk-m`, and non-plain TC loads taint their destination into `unk-m`.
% local
% -spec xav_a64_step_ptrs(list(), list(), integer(), boolean(), integer(), integer()) -> {xai_int_int_map(), xai_int_int_map(), integer(), integer(), integer(), integer()}.
xav_a64_step_ptrs(Ins, St, Wmask, Framed, SpOff, FpOff) ->
    Op = al_car(Ins),
    Keep = (Wmask bxor 2147483647),
    TcIn = al_at(St, 14),
    StkIn = al_at(St, 15),
    UnkIn = al_at(St, 16),
    CtopIn = al_at(St, 17),
    CcandIn = al_at(St, 18),
    CrecIn = al_at(St, 19),
    Tc0 = al_put(xav_a64_del_mask_loop(TcIn, Wmask, 0), 28, 0),
    Stk0 = xav_a64_del_mask_loop(StkIn, Wmask, 0),
    Unk0 = (UnkIn band Keep),
    Ctop0 = (CtopIn band Keep),
    Ccand0 = (CcandIn band Keep),
    Crec0 = (CrecIn band Keep),
    Consts = al_at(St, 13),
    Rd = case (al_pairp(al_cdr(Ins)) andalso al_truthy(fixnump(al_nth(1, Ins)))) of
        true -> al_nth(1, Ins);
        false -> -1
    end,
    Rbit = case ((Rd >= 0) andalso (Rd < 31)) of
        true -> xav_bit(Rd);
        false -> 0
    end,
    case ((Ins =:= ['ldp-post', 9, 30, 31, 2]) andalso
        (not ((al_at(St, 20) band 4) =:= 0)) andalso
        (al_at(St, 21) < 0) andalso
        (al_at(St, 0) =:= al_at(St, 21))) of
        true -> {values, Tc0, Stk0, (Unk0 bor xav_bit(9)), (Ctop0 bor xav_bit(9)), Ccand0, Crec0};
        false -> case (((Op =:= 'ldr-x') orelse
                (Op =:= 'ldur-x') orelse
                (Op =:= 'ldr-w') orelse
                (Op =:= 'ldur-w') orelse
                (Op =:= 'ldrsw-x') orelse
                (Op =:= 'ldursw-x') orelse
                (Op =:= 'ldr-h') orelse
                (Op =:= 'ldur-h') orelse
                (Op =:= 'ldrsh-x') orelse
                (Op =:= 'ldursh-x') orelse
                (Op =:= 'ldr-b') orelse
                (Op =:= 'ldur-b') orelse
                (Op =:= 'ldrsb-x') orelse
                (Op =:= 'ldursb-x')) andalso
            (Rbit > 0)) of
            true -> {values, IsTc, Toff} = xav_a64_tc_base_off(al_nth(2, Ins), TcIn),
            case ((not al_truthy(IsTc)) andalso
                (Op =:= 'ldr-x') andalso
                (al_nth(3, Ins) =:= 0) andalso
                (al_nth(2, Ins) < 31) andalso
                (not (((CtopIn bor CrecIn) band xav_bit(al_nth(2, Ins))) =:= 0))) of
                true -> {values, Tc0, Stk0, (Unk0 bor Rbit), (Ctop0 bor Rbit), Ccand0, Crec0};
                false -> case (not al_truthy(IsTc)) of
                    true -> {values, Tc0, Stk0, Unk0, Ctop0, Ccand0, Crec0};
                    false -> case ((Op =:= 'ldr-x') andalso (al_wrap((Toff + al_nth(3, Ins))) =:= 208)) of
                        true -> {values, Tc0, Stk0, (Unk0 bor Rbit), (Ctop0 bor Rbit), Ccand0, Crec0};
                        false -> case al_truthy(xav_a64_tc_plain_load_off_p(al_wrap((Toff + al_nth(3, Ins))))) of
                            true -> {values, Tc0, Stk0, Unk0, Ctop0, Ccand0, Crec0};
                            false -> {values, Tc0, Stk0, (Unk0 bor Rbit), Ctop0, Ccand0, Crec0}
                        end
                    end
                end
            end;
            false -> case (((Op =:= 'ldp-off') orelse (Op =:= 'ldp-post')) andalso
                ((al_nth(3, Ins) =:= 28) orelse maps:is_key(al_nth(3, Ins), TcIn))) of
                true -> {values, Tc0, Stk0, (Unk0 bor Wmask), Ctop0, Ccand0, Crec0};
                false -> case ((Wmask band 2147483647) =:= 0) of
                    true -> {values, Tc0, Stk0, Unk0, Ctop0, Ccand0, Crec0};
                    false -> case ((Op =:= 'mov-rr') andalso (Rbit > 0)) of
                        true -> Rn = al_nth(2, Ins),
                        case (Rn =:= 28) of
                            true -> {values, al_put(Tc0, Rd, 0), Stk0, Unk0, Ctop0, Ccand0, Crec0};
                            false -> case maps:is_key(Rn, TcIn) of
                                true -> {values, al_put(Tc0, Rd, maps:get(Rn, TcIn, nil)), Stk0, Unk0, Ctop0, Ccand0, Crec0};
                                false -> case (al_truthy(Framed) andalso (Rn =:= 29)) of
                                    true -> {values, Tc0, al_put(Stk0, Rd, FpOff), Unk0, Ctop0, Ccand0, Crec0};
                                    false -> case (Rn =:= 29) of
                                        true -> {values, Tc0, Stk0, (Unk0 bor Rbit), Ctop0, Ccand0, Crec0};
                                        false -> case (Rn =:= 31) of
                                            true -> {values, Tc0, al_put(Stk0, Rd, SpOff), Unk0, Ctop0, Ccand0, Crec0};
                                            false -> case maps:is_key(Rn, StkIn) of
                                                true -> {values, Tc0, al_put(Stk0, Rd, maps:get(Rn, StkIn, nil)), Unk0, Ctop0, Ccand0, Crec0};
                                                false -> case ((Rn < 31) andalso (not ((CrecIn band xav_bit(Rn)) =:= 0))) of
                                                    true -> {values, Tc0, Stk0, Unk0, Ctop0, Ccand0, (Crec0 bor Rbit)};
                                                    false -> case ((Rn < 31) andalso (not ((CtopIn band xav_bit(Rn)) =:= 0))) of
                                                        true -> {values, Tc0, Stk0, (Unk0 bor Rbit), (Ctop0 bor Rbit), Ccand0, Crec0};
                                                        false -> case ((Rn < 31) andalso (not ((CcandIn band xav_bit(Rn)) =:= 0))) of
                                                            true -> {values, Tc0, Stk0, (Unk0 bor Rbit), Ctop0, (Ccand0 bor Rbit), Crec0};
                                                            false -> case ((Rn < 31) andalso (not ((UnkIn band xav_bit(Rn)) =:= 0))) of
                                                                true -> {values, Tc0, Stk0, (Unk0 bor Rbit), Ctop0, Ccand0, Crec0};
                                                                false -> {values, Tc0, Stk0, Unk0, Ctop0, Ccand0, Crec0}
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end;
                        false -> case (((Op =:= 'add-i') orelse (Op =:= 'add-i12') orelse (Op =:= 'sub-i') orelse (Op =:= 'sub-i12')) andalso
                            (Rbit > 0)) of
                            true -> Rn_1 = al_nth(2, Ins),
                            Mag = case ((Op =:= 'add-i12') orelse (Op =:= 'sub-i12')) of
                                true -> al_wrap((al_nth(3, Ins) * 4096));
                                false -> al_nth(3, Ins)
                            end,
                            Delta = case ((Op =:= 'sub-i') orelse (Op =:= 'sub-i12')) of
                                true -> al_wrap((0 - Mag));
                                false -> Mag
                            end,
                            case ((Rn_1 =:= 28) orelse maps:is_key(Rn_1, TcIn)) of
                                true -> {values, al_put(Tc0, Rd, al_wrap((case (Rn_1 =:= 28) of
    true -> 0;
    false -> maps:get(Rn_1, TcIn, nil)
end + Delta))), Stk0, Unk0, Ctop0, Ccand0, Crec0};
                                false -> case ((al_truthy(Framed) andalso (Rn_1 =:= 29)) orelse (Rn_1 =:= 31) orelse maps:is_key(Rn_1, StkIn)) of
                                    true -> Bo = case (Rn_1 =:= 29) of
                                        true -> FpOff;
                                        false -> case (Rn_1 =:= 31) of
                                            true -> SpOff;
                                            false -> maps:get(Rn_1, StkIn, nil)
                                        end
                                    end,
                                    {values, Tc0, al_put(Stk0, Rd, al_wrap((Bo + Delta))), Unk0, Ctop0, Ccand0, Crec0};
                                    false -> case ((Op =:= 'add-i') andalso
                                        (Delta =:= 32) andalso
                                        (Rn_1 < 31) andalso
                                        (not ((CtopIn band xav_bit(Rn_1)) =:= 0))) of
                                        true -> {values, Tc0, Stk0, (Unk0 bor Rbit), Ctop0, (Ccand0 bor Rbit), Crec0};
                                        false -> case ((Rn_1 =:= 29) orelse
                                            ((Rn_1 < 31) andalso
                                                (not (((UnkIn bor (CtopIn bor (CcandIn bor CrecIn))) band xav_bit(Rn_1)) =:= 0)))) of
                                            true -> {values, Tc0, Stk0, (Unk0 bor Rbit), Ctop0, Ccand0, Crec0};
                                            false -> {values, Tc0, Stk0, Unk0, Ctop0, Ccand0, Crec0}
                                        end
                                    end
                                end
                            end;
                            false -> case (((Op =:= 'add-r') orelse (Op =:= 'sub-r') orelse (Op =:= 'add-ext') orelse (Op =:= 'sub-ext')) andalso
                                (Rbit > 0)) of
                                true -> Rn_2 = al_nth(2, Ins),
                                Rm = al_nth(3, Ins),
                                IsSub = ((Op =:= 'sub-r') orelse (Op =:= 'sub-ext')),
                                HasC = maps:is_key(Rm, Consts),
                                Delta_1 = case al_truthy(HasC) of
                                    true ->
                                        case al_truthy(IsSub) of
                                            true -> al_wrap((0 - maps:get(Rm, Consts, nil)));
                                            false -> maps:get(Rm, Consts, nil)
                                        end;
                                    false -> 0
                                end,
                                Pm = (xav_a64_all_ptr_mask(St) bor case ((Op =:= 'add-ext') orelse (Op =:= 'sub-ext')) of
    true -> xav_bit(31);
    false -> 0
end),
                                RmPtr = ((Rm < 31) andalso (not ((Pm band xav_bit(Rm)) =:= 0))),
                                case ((not al_truthy(RmPtr)) andalso ((Rn_2 =:= 28) orelse maps:is_key(Rn_2, TcIn))) of
                                    true -> case al_truthy(HasC) of
                                        true ->
                                            {values, al_put(Tc0, Rd, al_wrap((case (Rn_2 =:= 28) of
    true -> 0;
    false -> maps:get(Rn_2, TcIn, nil)
end + Delta_1))), Stk0, Unk0, Ctop0, Ccand0, Crec0};
                                        false -> {values, Tc0, Stk0, (Unk0 bor Rbit), Ctop0, Ccand0, Crec0}
                                    end;
                                    false -> case ((not al_truthy(RmPtr)) andalso
                                        ((al_truthy(Framed) andalso (Rn_2 =:= 29)) orelse
                                            (((Op =:= 'add-ext') orelse (Op =:= 'sub-ext')) andalso (Rn_2 =:= 31)) orelse
                                            maps:is_key(Rn_2, StkIn))) of
                                        true -> case al_truthy(HasC) of
                                            true ->
                                                Bo_1 = case (Rn_2 =:= 29) of
                                                    true -> FpOff;
                                                    false -> case (Rn_2 =:= 31) of
                                                        true -> SpOff;
                                                        false -> maps:get(Rn_2, StkIn, nil)
                                                    end
                                                end,
                                                {values, Tc0, al_put(Stk0, Rd, al_wrap((Bo_1 + Delta_1))), Unk0, Ctop0, Ccand0, Crec0};
                                            false -> {values, Tc0, Stk0, (Unk0 bor Rbit), Ctop0, Ccand0, Crec0}
                                        end;
                                        false -> case (not ((xav_a64_gpr_val_read_mask(Ins) band Pm) =:= 0)) of
                                            true -> {values, Tc0, Stk0, (Unk0 bor Rbit), Ctop0, Ccand0, Crec0};
                                            false -> {values, Tc0, Stk0, Unk0, Ctop0, Ccand0, Crec0}
                                        end
                                    end
                                end;
                                false -> Pm_1 = (xav_a64_all_ptr_mask(St) bor xav_bit(31)),
                                ReadsPtr = (not ((xav_a64_gpr_val_read_mask(Ins) band Pm_1) =:= 0)),
                                {values, Tc0, Stk0, case al_truthy(ReadsPtr) of
    true -> (Unk0 bor (Wmask band 2147483647));
    false -> Unk0
end, Ctop0, Ccand0, Crec0}
                            end
                        end
                    end
                end
            end
        end
    end.

%% Advance `hp-pre` (`r -> exact positive byte delta above x27`, or `-1` for dynamic size); clears completely
%% whenever `x27` or `x26` is modified so stale pre-bump sums cannot re-lift `hp-rem`.
% local
% -spec xav_a64_step_hp_pre(list(), xai_int_int_map(), xai_int_int_map(), integer()) -> xai_int_int_map().
xav_a64_step_hp_pre(Ins, HpPre, Consts, Wmask) ->
    case (not ((Wmask band (xav_bit(27) bor xav_bit(26))) =:= 0)) of
        true -> #{};
        false ->
            Op = al_car(Ins),
            Hp0 = xav_a64_del_mask_loop(HpPre, Wmask, 0),
            Rd = case (al_pairp(al_cdr(Ins)) andalso al_truthy(fixnump(al_nth(1, Ins)))) of
                true -> al_nth(1, Ins);
                false -> -1
            end,
            case ((Rd < 0) orelse (Rd >= 31)) of
                true -> Hp0;
                false -> case (((Op =:= 'add-i') orelse (Op =:= 'add-i12')) andalso (al_nth(2, Ins) =:= 27)) of
                    true -> D = case (Op =:= 'add-i12') of
                        true -> al_wrap((al_nth(3, Ins) * 4096));
                        false -> al_nth(3, Ins)
                    end,
                    case (D > 0) of
                        true -> al_put(Hp0, Rd, D);
                        false -> Hp0
                    end;
                    false -> case (((Op =:= 'add-i') orelse (Op =:= 'add-i12')) andalso maps:is_key(al_nth(2, Ins), HpPre)) of
                        true -> B = maps:get(al_nth(2, Ins), HpPre, nil),
                        D_1 = case (Op =:= 'add-i12') of
                            true -> al_wrap((al_nth(3, Ins) * 4096));
                            false -> al_nth(3, Ins)
                        end,
                        case ((B > 0) andalso (D_1 > 0)) of
                            true -> al_put(Hp0, Rd, al_wrap((B + D_1)));
                            false -> al_put(Hp0, Rd, -1)
                        end;
                        false -> case (((Op =:= 'add-r') orelse (Op =:= 'add-ext')) andalso (al_nth(2, Ins) =:= 27)) of
                            true -> Rm = al_nth(3, Ins),
                            case (maps:is_key(Rm, Consts) andalso (maps:get(Rm, Consts, nil) > 0)) of
                                true -> al_put(Hp0, Rd, maps:get(Rm, Consts, nil));
                                false -> al_put(Hp0, Rd, -1)
                            end;
                            false -> Hp0
                        end
                    end
                end
            end
    end.

%% Check per-instruction policy rules (calls, indirect calls, `adr-lbl`/`adr-str-x`, and FP/SIMD pointer escape).
% local
% -spec xav_a64_check_inst_policy(list(), list(), xai_str_set(), xai_str_set(), boolean(), string(), integer()) -> string().
xav_a64_check_inst_policy(Ins, St, FnEntries, LocalLbls, StrictP, FnName, Idx) ->
    Op = al_car(Ins),
    case (Op =:= bl) of
        true -> xav_a64_target_policy_err(al_nth(1, Ins), FnEntries, StrictP, FnName, Idx);
        false -> case (Op =:= blr) of
            true -> case (not ((al_at(St, 12) band xav_bit(al_nth(1, Ins))) =:= 0)) of
                true -> "";
                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": unvalidated indirect call blr x" ++ al_str(al_nth(1, Ins)))
            end;
            false -> case ((Op =:= 'adr-lbl') orelse (Op =:= 'adr-lbl-add')) of
                true -> xav_a64_adr_policy_err(al_nth(2, Ins), FnEntries, LocalLbls, StrictP, FnName, Idx);
                false -> case (Op =:= 'adr-str-x') of
                    true -> Glbl = al_nth(3, Ins),
                    case (not (is_list(Glbl) andalso
                        (al_truthy(xav_str_starts_with_p(Glbl, "xglb_")) orelse
                            al_truthy(xav_str_starts_with_p(Glbl, "xpc_"))))) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden adr-str-x to non-global/counter label: " ++ al_str(Glbl));
                        false -> case (not ((xav_a64_gpr_val_read_mask(Ins) band xav_a64_all_ptr_mask(St)) =:= 0)) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden adr-str-x escaping TC/frame/stack pointer to global: " ++ Glbl);
                            false -> ""
                        end
                    end;
                    false -> case ((Op =:= 'fmov-dx') orelse
                        (Op =:= 'fmov-sx') orelse
                        (Op =:= 'scvtf-dx') orelse
                        (Op =:= 'v-dup-gpr')) of
                        true -> case (not ((xav_a64_gpr_val_read_mask(Ins) band xav_a64_all_ptr_mask(St)) =:= 0)) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden move of TC/frame/stack pointer into FP/SIMD register");
                            false -> ""
                        end;
                        false -> ""
                    end
                end
            end
        end
    end.

%% Update saved catch-top spill tracking `(flags, x9-save-sp)` across one instruction, invalidating `x9-save-sp`
%% if any stack store overlaps `[x9-save-sp, x9-save-sp + 16)` or if `sp` rises above it.
% local
% -spec xav_a64_step_x9_save(list(), list(), integer(), integer(), integer()) -> {integer(), integer()}.
xav_a64_step_x9_save(Ins, St, Wmask, Nsp, F1) ->
    X9s = al_at(St, 21),
    case ((Ins =:= ['stp-pre', 9, 30, 31, -2]) andalso (not ((F1 band 2) =:= 0))) of
        true -> {values, (F1 bor 4), Nsp};
        false -> case ((Ins =:= ['ldp-post', 9, 30, 31, 2]) andalso
            (not ((F1 band 4) =:= 0)) andalso
            (X9s < 0) andalso
            (al_at(St, 0) =:= X9s)) of
            true -> {values, ((F1 band (4 bxor 63)) bor 2), 0};
            false -> FW9 = case (not ((Wmask band xav_bit(9)) =:= 0)) of
                true -> (F1 band (2 bxor 63));
                false -> F1
            end,
            Clob = case (X9s >= 0) of
                true -> nil;
                false ->
                    case (Nsp > X9s) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            begin
                                {values, IsSt, Base, Lo, Hi} = xav_a64_store_span(Ins),
                                case (not al_truthy(IsSt)) of
                                    true -> nil;
                                    false ->
                                        {values, IsStk, Boff} = xav_a64_stk_base_off(Base, St),
                                        case al_truthy(IsStk) of
                                            true ->
                                                ((al_wrap((Boff + Lo)) < al_wrap((X9s + 16))) andalso (al_wrap((Boff + Hi)) > X9s));
                                            false -> nil
                                        end
                                end
                            end
                    end
            end,
            case al_truthy(Clob) of
                true -> {values, (FW9 band (4 bxor 63)), 0};
                false -> {values, FW9, X9s}
            end
        end
    end.

%% Step one non-branch AArch64 instruction (including `bl`/`blr`), returning `(values ok next-st err)`.
% local
% -spec xav_a64_step_inst(list(), list(), xai_str_set(), xai_str_set(), boolean(), string(), integer(), boolean()) -> {boolean(), list(), string()}.
xav_a64_step_inst(Ins, St, FnEntries, LocalLbls, StrictP, FnName, Idx, NextBrk) ->
    Op = al_car(Ins),
    Wmask = xav_a64_gpr_write_mask(Ins),
    ESt = xav_a64_check_store(Ins, St, StrictP, FnName, Idx),
    case (not (ESt =:= "")) of
        true -> {values, nil, St, ESt};
        false ->
            {values, ERes, NhpRem} = xav_a64_check_reserved_writes(Ins, St, Wmask, StrictP, FnName, Idx),
            EPol = case (ERes =:= "") of
                true -> xav_a64_check_inst_policy(Ins, St, FnEntries, LocalLbls, StrictP, FnName, Idx);
                false -> ERes
            end,
            case (not (EPol =:= "")) of
                true -> {values, nil, St, EPol};
                false ->
                    {values, Okf, Nsp, Nfr, Nfps, Nfpo, Ef} = xav_a64_step_frame(Ins, St, Wmask, FnName, Idx, NextBrk),
                    case (not al_truthy(Okf)) of
                        true -> {values, nil, St, Ef};
                        false ->
                            {values, Ndirty, Nsaves0} = xav_a64_step_cs(Ins, St, Wmask),
                            Nsaves = case (al_truthy(al_at(St, 2)) andalso (not al_truthy(Nfps))) of
                                true -> #{};
                                false -> Nsaves0
                            end,
                            {values, Nub, Num} = xav_a64_step_ubnds(Ins, al_at(St, 6), al_at(St, 7), Wmask),
                            {values, Ntc, Nstk, Nunk, Nctop, Nccand, Ncrec} = xav_a64_step_ptrs(Ins, St, Wmask, Nfr, Nsp, Nfpo),
                            Nconsts = xav_a64_step_consts(Ins, al_at(St, 13), Wmask),
                            NhpPre = xav_a64_step_hp_pre(Ins, al_at(St, 8), al_at(St, 13), Wmask),
                            Keep = (Wmask bxor 2147483647),
                            HpCand = case (not ((Wmask band (xav_bit(27) bor xav_bit(26))) =:= 0)) of
                                true -> 0;
                                false -> (al_at(St, 9) band Keep)
                            end,
                            Clo0 = (al_at(St, 11) band Keep),
                            CloM = case ((Op =:= 'mov-rr') andalso
                                (al_nth(1, Ins) < 31) andalso
                                (al_nth(2, Ins) < 31) andalso
                                (not ((al_at(St, 11) band xav_bit(al_nth(2, Ins))) =:= 0))) of
                                true -> (Clo0 bor xav_bit(al_nth(1, Ins)));
                                false -> Clo0
                            end,
                            Clofn0 = (al_at(St, 12) band Keep),
                            ClofnM = case ((Op =:= 'ldur-x') andalso
                                (al_nth(1, Ins) < 31) andalso
                                (al_nth(3, Ins) =:= 4) andalso
                                (not ((al_at(St, 11) band xav_bit(al_nth(2, Ins))) =:= 0)) andalso
                                ((xav_a64_all_ptr_mask(St) band xav_bit(al_nth(2, Ins))) =:= 0)) of
                                true -> (Clofn0 bor xav_bit(al_nth(1, Ins)));
                                false -> Clofn0
                            end,
                            F0 = (al_at(St, 20) band (1 bxor 63)),
                            F1 = case ((Op =:= bl) andalso (al_nth(1, Ins) =:= "rt_alloc")) of
                                true -> (F0 bor 1);
                                false -> F0
                            end,
                            {values, F2, Nx9s} = xav_a64_step_x9_save(Ins, St, Wmask, Nsp, F1),
                            {values, true, xav_a64_mk_st(
    Nsp,
    Nfr,
    Nfps,
    Nfpo,
    Ndirty,
    Nsaves,
    Nub,
    Num,
    NhpPre,
    HpCand,
    NhpRem,
    CloM,
    ClofnM,
    Nconsts,
    Ntc,
    Nstk,
    Nunk,
    Nctop,
    Nccand,
    Ncrec,
    F2,
    Nx9s
), ""}
                    end
            end
    end.

%% Return true when AArch64 opcode `op` terminates a basic block.
% local
% -spec xav_a64_term_op_p(any()) -> boolean().
xav_a64_term_op_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz; AlCase_1 =:= brk -> true;
        _ -> nil
    end.

%% Build `(imap bmap l2b local-lbls)` for one AArch64 function's instruction list.
% local
% -spec xav_a64_index_loop(list(), integer(), integer(), integer(), boolean(), list(), xai_str_int_map(), xai_str_set()) -> list().
xav_a64_index_loop(Insts, Idx, CurS, Nb, PrevTerm, BlksRev, L2b, Llbls) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true ->
            B2 = case (Idx > CurS) of
                true -> al_cons(al_cons(CurS, Idx), BlksRev);
                false -> BlksRev
            end,
            [lists:reverse(B2), L2b, Llbls];
        false ->
            Ins = al_car(Insts),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> nil
            end,
            IsLbl = (Op =:= lbl),
            Split = case (Idx > CurS) of
                true ->
                    case IsLbl of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> PrevTerm end;
                false -> nil
            end,
            Blks1 = case al_truthy(Split) of
                true -> al_cons(al_cons(CurS, Idx), BlksRev);
                false -> BlksRev
            end,
            Ns = case al_truthy(Split) of
                true -> Idx;
                false -> CurS
            end,
            Nb1 = case al_truthy(Split) of
                true -> al_wrap((Nb + 1));
                false -> Nb
            end,
            Lk = case al_truthy(IsLbl) of
                true -> xav_lbl_key(al_nth(1, Ins));
                false -> nil
            end,
            L2b1 = case al_truthy(IsLbl) of
                true -> al_put(L2b, Lk, Nb1);
                false -> L2b
            end,
            Ll1 = case al_truthy(IsLbl) of
                true -> al_put(Llbls, Lk, true);
                false -> Llbls
            end,
            xav_a64_index_loop(
                al_cdr(Insts),
                al_wrap((Idx + 1)),
                Ns,
                Nb1,
                xav_a64_term_op_p(Op),
                Blks1,
                L2b1,
                Ll1
            )
    end.

%% Validate all instructions in `imap` linearly (opcode legality, operand bounds, `brk` placement, no dup labels).
% local
% -spec xav_a64_precheck_loop(list(), integer(), integer(), boolean(), string()) -> string().
xav_a64_precheck_loop(Imap, I, N, PrevTrapBl, FnName) ->
    case (I >= N) of
        true -> "";
        false ->
            Ins = al_at(Imap, I),
            E = xav_a64_check_inst_op(Ins, FnName, I, PrevTrapBl),
            case (not (E =:= "")) of
                true -> E;
                false ->
                    IsTrapBl = case (is_list(Ins) andalso Ins =/= []) of
                        true ->
                            case (al_car(Ins) =:= bl) of true -> xav_a64_trap_lbl_p(al_nth(1, Ins)); false -> nil end;
                        false -> nil
                    end,
                    xav_a64_precheck_loop(Imap, al_wrap((I + 1)), N, IsTrapBl, FnName)
            end
    end.

%% Clone an AArch64 22-slot abstract state vector for an edge refinement.
% local
% -spec xav_a64_st_clone(list()) -> list().
xav_a64_st_clone(St) ->
    al_vec([
        al_at(St, 0),
        al_at(St, 1),
        al_at(St, 2),
        al_at(St, 3),
        al_at(St, 4),
        al_at(St, 5),
        al_at(St, 6),
        al_at(St, 7),
        al_at(St, 8),
        al_at(St, 9),
        al_at(St, 10),
        al_at(St, 11),
        al_at(St, 12),
        al_at(St, 13),
        al_at(St, 14),
        al_at(St, 15),
        al_at(St, 16),
        al_at(St, 17),
        al_at(St, 18),
        al_at(St, 19),
        al_at(St, 20),
        al_at(St, 21)
    ]).

%% Apply an unsigned upper-bound refinement `(r < u)` onto an AArch64 abstract state.
% local
% -spec xav_a64_st_with_ubnd(list(), integer(), integer()) -> list().
xav_a64_st_with_ubnd(St, R, U) ->
    {values, Nu, Nm} = xav_a64_ubnd_tighten(al_at(St, 6), al_at(St, 7), R, U),
    Nv = xav_a64_st_clone(St),
    al_put(al_put(Nv, 6, Nu), 7, Nm).

%% Set bit `bit` on slot `slot` of an AArch64 abstract state (for `hp-cand`, `clo-m`, `flags` edge refinements).
% local
% -spec xav_a64_st_set_bit(list(), integer(), integer()) -> list().
xav_a64_st_set_bit(St, Slot, Bit) ->
    Nv = xav_a64_st_clone(St),
    al_put(Nv, Slot, (al_at(St, Slot) bor Bit)).

%% Promote `r` to verified catch-record `crec-m` (clearing `unk-m` and `ccand-m` bits) on a proven `< x28+63392` edge.
% local
% -spec xav_a64_st_promote_crec(list(), integer()) -> list().
xav_a64_st_promote_crec(St, R) ->
    B = xav_bit(R),
    Clr = (B bxor 2147483647),
    Nv = xav_a64_st_clone(St),
    al_put(al_put(al_put(Nv, 16, (al_at(St, 16) band Clr)), 18, (al_at(St, 18) band Clr)), 19, (al_at(St, 19) bor B)).

%% Record a proven nursery limit check (`r <= x26`): set `hp-cand` bit and lift `hp-rem` if `hp-pre[r] > 0`.
% local
% -spec xav_a64_st_prove_hp(list(), integer()) -> list().
xav_a64_st_prove_hp(St, R) ->
    Nv = xav_a64_st_set_bit(St, 9, xav_bit(R)),
    D = al_map_get_or(al_at(St, 8), R, 0),
    case (D > al_at(St, 10)) of
        true -> al_put(Nv, 10, D);
        false -> Nv
    end.

%% Compute taken and fallthrough refined states for a conditional branch ending block `[s, e)`.
% local
% -spec xav_a64_refine_branch(list(), integer(), integer(), list()) -> {list(), list()}.
xav_a64_refine_branch(Imap, S, E, St) ->
    I0 = al_wrap((E - 1)),
    Ins0 = al_at(Imap, I0),
    Op0 = al_car(Ins0),
    case (Op0 =:= cbz) of
        true -> R = al_nth(1, Ins0),
        StT = xav_a64_st_with_ubnd(St, R, 1),
        IsCatch = ((R =:= 9) andalso (not ((al_at(St, 17) band xav_bit(9)) =:= 0))),
        StF = case al_truthy(IsCatch) of
            true -> xav_a64_st_set_bit(St, 20, 2);
            false -> St
        end,
        {values, StT, StF};
        false -> case (Op0 =:= bcond) of
            true -> Cc = al_nth(1, Ins0),
            case (I0 < al_wrap((S + 1))) of
                true -> {values, St, St};
                false ->
                    Ins1 = al_at(Imap, al_wrap((I0 - 1))),
                    Op1 = al_car(Ins1),
                    case ((Op1 =:= 'cmp-i') andalso (al_nth(1, Ins1) < 31)) of
                        true -> R_1 = al_nth(1, Ins1),
                        K = al_nth(2, Ins1),
                        CloSrc = case ((K =:= 4) andalso (I0 >= al_wrap((S + 2)))) of
                            true ->
                                Ins2 = al_at(Imap, al_wrap((I0 - 2))),
                                case ((al_car(Ins2) =:= 'and-bm') andalso
                                    (al_nth(1, Ins2) =:= R_1) andalso
                                    (al_nth(2, Ins2) < 31) andalso
                                    (not (al_nth(2, Ins2) =:= R_1)) andalso
                                    (al_nth(3, Ins2) =:= 0) andalso
                                    (al_nth(4, Ins2) =:= 2)) of
                                    true -> al_nth(2, Ins2);
                                    false -> -1
                                end;
                            false -> -1
                        end,
                        case (((Cc =:= "cs") orelse (Cc =:= "hs") orelse (Cc =:= "ae")) andalso (K >= 1)) of
                            true -> {values, St, xav_a64_st_with_ubnd(St, R_1, K)};
                            false -> case ((Cc =:= "hi") orelse (Cc =:= "a")) of
                                true -> {values, St, xav_a64_st_with_ubnd(St, R_1, al_wrap((K + 1)))};
                                false -> case (((Cc =:= "cc") orelse (Cc =:= "lo") orelse (Cc =:= "b")) andalso (K >= 1)) of
                                    true -> {values, xav_a64_st_with_ubnd(St, R_1, K), St};
                                    false -> case ((Cc =:= "ls") orelse (Cc =:= "be")) of
                                        true -> {values, xav_a64_st_with_ubnd(St, R_1, al_wrap((K + 1))), St};
                                        false -> case ((Cc =:= "eq") orelse (Cc =:= "e")) of
                                            true -> StT1 = xav_a64_st_with_ubnd(St, R_1, al_wrap((K + 1))),
                                            {values, case (CloSrc >= 0) of
    true -> xav_a64_st_set_bit(StT1, 11, xav_bit(CloSrc));
    false -> StT1
end, St};
                                            false -> case ((Cc =:= "ne") andalso (CloSrc >= 0)) of
                                                true -> {values, St, xav_a64_st_set_bit(St, 11, xav_bit(CloSrc))};
                                                false -> {values, St, St}
                                            end
                                        end
                                    end
                                end
                            end
                        end;
                        false -> case ((Op1 =:= 'cmp-r') andalso
                            (al_nth(2, Ins1) =:= 26) andalso
                            (al_nth(1, Ins1) < 31) andalso
                            maps:is_key(al_nth(1, Ins1), al_at(St, 8))) of
                            true -> R_2 = al_nth(1, Ins1),
                            case ((Cc =:= "hi") orelse (Cc =:= "a")) of
                                true -> {values, St, xav_a64_st_prove_hp(St, R_2)};
                                false -> case ((Cc =:= "ls") orelse (Cc =:= "be")) of
                                    true -> {values, xav_a64_st_prove_hp(St, R_2), St};
                                    false -> {values, St, St}
                                end
                            end;
                            false -> case ((Op1 =:= 'cmp-r') andalso
                                (al_nth(1, Ins1) < 31) andalso
                                (not ((al_at(St, 18) band xav_bit(al_nth(1, Ins1))) =:= 0)) andalso
                                maps:is_key(al_nth(2, Ins1), al_at(St, 14)) andalso
                                (maps:get(al_nth(2, Ins1), al_at(St, 14), nil) =:= 63392)) of
                                true -> R_3 = al_nth(1, Ins1),
                                case ((Cc =:= "cs") orelse (Cc =:= "hs") orelse (Cc =:= "ae")) of
                                    true -> {values, St, xav_a64_st_promote_crec(St, R_3)};
                                    false -> case ((Cc =:= "cc") orelse (Cc =:= "lo") orelse (Cc =:= "b")) of
                                        true -> {values, xav_a64_st_promote_crec(St, R_3), St};
                                        false -> {values, St, St}
                                    end
                                end;
                                false -> {values, St, St}
                            end
                        end
                    end
            end;
            false -> {values, St, St}
        end
    end.

%% Match a jump-table dispatch ending at `(br dst)` (`adr-lbl base xjtbl_*` -> `ldr-rx dst base idx 1` -> `br dst`),
%% returning `(values t jtbl-lbl idx-reg)` or `(values nil nil -1)`.
% local
% -spec xav_a64_match_jtbl_br(list(), integer(), integer(), integer()) -> {boolean(), string(), integer()}.
xav_a64_match_jtbl_br(Imap, S, I0, Dst) ->
    case (I0 < al_wrap((S + 2))) of
        true -> {values, nil, "", -1};
        false ->
            Ld = al_at(Imap, al_wrap((I0 - 1))),
            Ad = al_at(Imap, al_wrap((I0 - 2))),
            case ((al_car(Ld) =:= 'ldr-rx') andalso
                (al_nth(1, Ld) =:= Dst) andalso
                (al_nth(4, Ld) =:= 1) andalso
                (al_nth(3, Ld) < 31) andalso
                (not (al_nth(2, Ld) =:= al_nth(3, Ld))) andalso
                (al_car(Ad) =:= 'adr-lbl') andalso
                (al_nth(1, Ad) =:= al_nth(2, Ld)) andalso
                is_list(al_nth(2, Ad)) andalso
                al_truthy(xav_str_starts_with_p(al_nth(2, Ad), "xjtbl_"))) of
                true -> {values, true, al_nth(2, Ad), al_nth(3, Ld)};
                false -> {values, nil, "", -1}
            end
    end.

%% Return true when the final 5 instructions `[e-5, e)` of a block form the exact atomic `h.catch-ret`
%% unwind tail: `ldr-x 29 9 8; ldr-x 16 9 16; mov-rr 31 16; ldr-x 16 9 24; br 16`.
% local
% -spec xav_a64_match_catch_unwind_p(list(), integer(), integer()) -> boolean().
xav_a64_match_catch_unwind_p(Imap, S, E) ->
    ((al_wrap((E - S)) >= 5) andalso
        (al_at(Imap, al_wrap((E - 5))) =:= ['ldr-x', 29, 9, 8]) andalso
        (al_at(Imap, al_wrap((E - 4))) =:= ['ldr-x', 16, 9, 16]) andalso
        (al_at(Imap, al_wrap((E - 3))) =:= ['mov-rr', 31, 16]) andalso
        (al_at(Imap, al_wrap((E - 2))) =:= ['ldr-x', 16, 9, 24]) andalso
        (al_at(Imap, al_wrap((E - 1))) =:= [br, 16])).

%% Resolve every slot target in a jump-table manifest to its local block index, rejecting any non-local/undefined slot.
% local
% -spec xav_a64_jtbl_targets(list(), xai_str_int_map(), list(), string(), string(), integer(), list()) -> {boolean(), list(), string()}.
xav_a64_jtbl_targets(Slots, L2b, St, Tlbl, FnName, Idx, Acc) ->
    case (Slots =:= nil orelse Slots =:= []) of
        true -> {values, true, Acc, ""};
        false ->
            T0 = al_car(Slots),
            Tk = xav_lbl_key(T0),
            case (not maps:is_key(Tk, L2b)) of
                true -> {values, nil, nil, (FnName ++ "@" ++ al_str(Idx) ++ ": jump-table " ++ Tlbl ++ " target " ++ al_str(T0) ++ " is not a local label")};
                false ->
                    xav_a64_jtbl_targets(
                        al_cdr(Slots),
                        L2b,
                        St,
                        Tlbl,
                        FnName,
                        Idx,
                        al_cons(al_cons(maps:get(Tk, L2b, nil), St), Acc)
                    )
            end
    end.

%% Step all non-terminator instructions in block `[s, end-nonterm)`, returning `(values ok st err)`.
% local
% -spec xav_a64_step_blk_body(list(), integer(), integer(), list(), xai_str_set(), xai_str_set(), boolean(), string()) -> {boolean(), list(), string()}.
xav_a64_step_blk_body(Imap, I, Lim, St, FnEntries, LocalLbls, StrictP, FnName) ->
    case (I >= Lim) of
        true -> {values, true, St, ""};
        false ->
            Ins = al_at(Imap, I),
            NextBrk = ((al_wrap((I + 1)) < al_len(Imap)) andalso (al_at(Imap, al_wrap((I + 1))) =:= [brk, 0])),
            {values, Ok, Nst, Err} = xav_a64_step_inst(Ins, St, FnEntries, LocalLbls, StrictP, FnName, I, NextBrk),
            case (not al_truthy(Ok)) of
                true -> {values, nil, St, Err};
                false -> xav_a64_step_blk_body(Imap, al_wrap((I + 1)), Lim, Nst, FnEntries, LocalLbls, StrictP, FnName)
            end
    end.

%% Validate a block terminator and return its outgoing `(dst-blk . dst-st)` edge list.
% local
% -spec xav_a64_step_term(list(), integer(), integer(), integer(), integer(), list(), xai_str_int_map(), #{string() => list()}, xai_str_set(), boolean(), string()) -> {boolean(), list(), string()}.
xav_a64_step_term(Imap, B, Nb, S, E, St, L2b, JtblM, FnEntries, StrictP, FnName) ->
    I0 = al_wrap((E - 1)),
    Ins0 = al_at(Imap, I0),
    Op0 = al_car(Ins0),
    case Op0 of
        ret -> Ee = xav_a64_check_exit(St, FnName, I0, "ret"),
        case (Ee =:= "") of
            true -> {values, true, nil, ""};
            false -> {values, nil, nil, Ee}
        end;
        brk -> {values, true, nil, ""};
        b -> Tgt = al_nth(1, Ins0),
        Tk = xav_lbl_key(Tgt),
        case maps:is_key(Tk, L2b) of
            true -> {values, true, [al_cons(maps:get(Tk, L2b, nil), St)], ""};
            false -> case al_truthy(xav_a64_local_lbl_p(Tgt)) of
                true -> {values, nil, nil, (FnName ++ "@" ++ al_str(I0) ++ ": branch to undefined local label: " ++ al_str(Tgt))};
                false -> Pe = xav_a64_target_policy_err(Tgt, FnEntries, StrictP, FnName, I0),
                case (not (Pe =:= "")) of
                    true -> {values, nil, nil, Pe};
                    false -> case al_truthy(xav_a64_trap_lbl_p(Tgt)) of
                        true -> {values, true, nil, ""};
                        false -> Ee_1 = xav_a64_check_exit(St, FnName, I0, ("tail branch to " ++ al_str(Tgt))),
                        case (Ee_1 =:= "") of
                            true -> {values, true, nil, ""};
                            false -> {values, nil, nil, Ee_1}
                        end
                    end
                end
            end
        end;
        AlCase_1 when AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz -> case (al_wrap((B + 1)) >= Nb) of
            true -> {values, nil, nil, (FnName ++ "@" ++ al_str(I0) ++ ": conditional branch falls off end of function")};
            false ->
                Tgt_1 = case ((Op0 =:= tbz) orelse (Op0 =:= tbnz)) of
                    true -> al_nth(3, Ins0);
                    false -> al_nth(2, Ins0)
                end,
                Tk_1 = xav_lbl_key(Tgt_1),
                {values, StT, StF} = xav_a64_refine_branch(Imap, S, E, St),
                case maps:is_key(Tk_1, L2b) of
                    true -> {values, true, [al_cons(maps:get(Tk_1, L2b, nil), StT), al_cons(al_wrap((B + 1)), StF)], ""};
                    false -> case al_truthy(xav_a64_local_lbl_p(Tgt_1)) of
                        true -> {values, nil, nil, (FnName ++ "@" ++ al_str(I0) ++ ": conditional branch to undefined local label: " ++ al_str(Tgt_1))};
                        false -> Pe_1 = xav_a64_target_policy_err(Tgt_1, FnEntries, StrictP, FnName, I0),
                        case (not (Pe_1 =:= "")) of
                            true -> {values, nil, nil, Pe_1};
                            false -> case al_truthy(xav_a64_trap_lbl_p(Tgt_1)) of
                                true -> {values, true, [al_cons(al_wrap((B + 1)), StF)], ""};
                                false -> Ee_2 = xav_a64_check_exit(StT, FnName, I0, ("conditional tail branch to " ++ al_str(Tgt_1))),
                                case (Ee_2 =:= "") of
                                    true -> {values, true, [al_cons(al_wrap((B + 1)), StF)], ""};
                                    false -> {values, nil, nil, Ee_2}
                                end
                            end
                        end
                    end
                end
        end;
        br -> R = al_nth(1, Ins0),
        {values, IsJt, Tlbl, Ireg} = xav_a64_match_jtbl_br(Imap, S, I0, R),
        case al_truthy(IsJt) of
            true -> Slots = al_map_get_or(JtblM, Tlbl, nil),
            case (not (is_list(Slots) andalso Slots =/= [])) of
                true -> {values, nil, nil, (FnName ++ "@" ++ al_str(I0) ++ ": missing jump-table metadata for " ++ al_str(Tlbl))};
                false ->
                    Span = xav_list_len(Slots),
                    Ubnds = al_at(St, 6),
                    Um = al_at(St, 7),
                    case ((Um band xav_bit(Ireg)) =:= 0) of
                        true -> {values, nil, nil, (FnName ++ "@" ++ al_str(I0) ++ ": jump-table " ++ al_str(Tlbl) ++ " index x" ++ al_str(Ireg) ++ " not proven in [0, " ++ al_str(Span) ++ ")")};
                        false -> case (maps:get(Ireg, Ubnds, nil) > Span) of
                            true -> {values, nil, nil, (FnName ++ "@" ++ al_str(I0) ++ ": jump-table " ++ al_str(Tlbl) ++ " index x" ++ al_str(Ireg) ++ " bound " ++ al_str(maps:get(Ireg, Ubnds, nil)) ++ " exceeds table span " ++ al_str(Span))};
                            false -> xav_a64_jtbl_targets(Slots, L2b, St, Tlbl, FnName, I0, nil)
                        end
                    end
            end;
            false -> case (not ((al_at(St, 12) band xav_bit(R)) =:= 0)) of
                true -> Ee_3 = xav_a64_check_exit(St, FnName, I0, "closure tail br"),
                case (Ee_3 =:= "") of
                    true -> {values, true, nil, ""};
                    false -> {values, nil, nil, Ee_3}
                end;
                false -> {values, nil, nil, (FnName ++ "@" ++ al_str(I0) ++ ": unvalidated indirect branch br x" ++ al_str(R))}
            end
        end;
        _ -> case (al_wrap((B + 1)) >= Nb) of
            true -> {values, nil, nil, (FnName ++ "@" ++ al_str(I0) ++ ": control falls off end of function")};
            false -> {values, true, [al_cons(al_wrap((B + 1)), St)], ""}
        end
    end.

%% Push outgoing CFG edges into the worklist, merging states at already-visited blocks.
% local
% -spec xav_a64_push_edges(list(), #{integer() => list()}, list(), string()) -> {boolean(), #{integer() => list()}, list(), string()}.
xav_a64_push_edges(Edges, InMap, Wl, FnName) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> {values, true, InMap, Wl, ""};
        false ->
            Ed = al_car(Edges),
            Dst = al_car(Ed),
            Nst = al_cdr(Ed),
            case (not maps:is_key(Dst, InMap)) of
                true -> xav_a64_push_edges(al_cdr(Edges), al_put(InMap, Dst, Nst), al_cons(Dst, Wl), FnName);
                false ->
                    Old = maps:get(Dst, InMap, nil),
                    {values, Okm, Mst, Em} = xav_a64_st_merge(Old, Nst, FnName, Dst),
                    case (not al_truthy(Okm)) of
                        true -> {values, nil, InMap, nil, Em};
                        false -> case al_truthy(xav_a64_st_eq_p(Old, Mst)) of
                            true -> xav_a64_push_edges(al_cdr(Edges), InMap, Wl, FnName);
                            false -> xav_a64_push_edges(al_cdr(Edges), al_put(InMap, Dst, Mst), al_cons(Dst, Wl), FnName)
                        end
                    end
            end
    end.

%% Run worklist fixpoint dataflow verification over all reachable AArch64 basic blocks.
% local
% -spec xav_a64_wl_loop(list(), #{integer() => list()}, list(), list(), xai_str_int_map(), xai_str_set(), #{string() => list()}, xai_str_set(), boolean(), string(), integer(), integer()) -> {boolean(), string()}.
xav_a64_wl_loop(Wl, InMap, Bmap, Imap, L2b, Llbls, JtblM, FnEntries, StrictP, FnName, Steps, MaxSteps) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> {values, true, "OK"};
        false -> case (Steps > MaxSteps) of
            true -> {values, nil, (FnName ++ ": AArch64 CFG dataflow exceeded step budget")};
            false -> B = al_car(Wl),
            Nb = al_len(Bmap),
            Rng = al_at(Bmap, B),
            S = al_car(Rng),
            E = al_cdr(Rng),
            St0 = maps:get(B, InMap, nil),
            IsCatchTail = xav_a64_match_catch_unwind_p(Imap, S, E),
            LastOp = al_car(al_at(Imap, al_wrap((E - 1)))),
            BodyEnd = case al_truthy(IsCatchTail) of
                true -> al_wrap((E - 5));
                false -> case al_truthy(xav_a64_term_op_p(LastOp)) of
                    true -> al_wrap((E - 1));
                    false -> E
                end
            end,
            {values, Okb, St1, Eb} = xav_a64_step_blk_body(Imap, S, BodyEnd, St0, FnEntries, Llbls, StrictP, FnName),
            case (not al_truthy(Okb)) of
                true -> {values, nil, Eb};
                false -> case al_truthy(IsCatchTail) of
                    true -> case ((not ((al_at(St1, 20) band 2) =:= 0)) andalso (not ((al_at(St1, 17) band xav_bit(9)) =:= 0))) of
                        true ->
                            xav_a64_wl_loop(
                                al_cdr(Wl),
                                InMap,
                                Bmap,
                                Imap,
                                L2b,
                                Llbls,
                                JtblM,
                                FnEntries,
                                StrictP,
                                FnName,
                                al_wrap((Steps + 1)),
                                MaxSteps
                            );
                        false -> {values, nil, (FnName ++ "@" ++ al_str(al_wrap((E - 5))) ++ ": catch unwind tail without verified non-null catch-top in x9")}
                    end;
                    false -> {values, Okt, Edges, Et} = xav_a64_step_term(Imap, B, Nb, S, E, St1, L2b, JtblM, FnEntries, StrictP, FnName),
                    case (not al_truthy(Okt)) of
                        true -> {values, nil, Et};
                        false ->
                            {values, Okp, Nim, Nwl, Ep} = xav_a64_push_edges(Edges, InMap, al_cdr(Wl), FnName),
                            case (not al_truthy(Okp)) of
                                true -> {values, nil, Ep};
                                false ->
                                    xav_a64_wl_loop(
                                        Nwl,
                                        Nim,
                                        Bmap,
                                        Imap,
                                        L2b,
                                        Llbls,
                                        JtblM,
                                        FnEntries,
                                        StrictP,
                                        FnName,
                                        al_wrap((Steps + 1)),
                                        MaxSteps
                                    )
                            end
                    end
                end
            end
        end
    end.

%% Build a map `xjtbl-lbl -> ordered slot target list` from a function's 6th-element jump-table manifest.
% local
% -spec xav_a64_build_jtbl_map(any(), #{string() => list()}) -> #{string() => list()}.
xav_a64_build_jtbl_map(Jtbls, Acc) ->
    case (not (is_list(Jtbls) andalso Jtbls =/= [])) of
        true -> Acc;
        false ->
            Jt = al_car(Jtbls),
            case ((is_list(Jt) andalso Jt =/= []) andalso is_list(al_car(Jt))) of
                true -> xav_a64_build_jtbl_map(al_cdr(Jtbls), al_put(Acc, al_car(Jt), al_cdr(Jt)));
                false -> xav_a64_build_jtbl_map(al_cdr(Jtbls), Acc)
            end
    end.

%% Collect all declared function entry labels from an AArch64 MIR function list.
% local
% -spec xav_a64_collect_entries(any(), xai_str_set()) -> xai_str_set().
xav_a64_collect_entries(Fents, M) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> M;
        false ->
            Fe = al_car(Fents),
            case ((is_list(Fe) andalso Fe =/= []) andalso is_list(al_car(Fe))) of
                true -> xav_a64_collect_entries(al_cdr(Fents), al_put(M, al_car(Fe), true));
                false -> xav_a64_collect_entries(al_cdr(Fents), M)
            end
    end.

%% Check for duplicate function entry labels in an AArch64 MIR dump.
% local
% -spec xav_a64_dup_entry_err(any(), xai_str_set()) -> string() | nil.
xav_a64_dup_entry_err(Fents, Seen) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> nil;
        false ->
            Fe = al_car(Fents),
            case (not ((is_list(Fe) andalso Fe =/= []) andalso is_list(al_car(Fe)))) of
                true -> "malformed AArch64 MIR function entry";
                false -> case maps:is_key(al_car(Fe), Seen) of
                    true -> ("duplicate AArch64 MIR function label: " ++ al_car(Fe));
                    false -> xav_a64_dup_entry_err(al_cdr(Fents), al_put(Seen, al_car(Fe), true))
                end
            end
    end.

%% Verify one AArch64 MIR function entry `(fn-lbl n-gc tot-bytes noguard insts [jtbls])`.
% -spec xav_a64_verify_fn(list(), xai_str_set(), boolean()) -> {boolean(), string(), integer()}.
xav_a64_verify_fn(Fent, FnEntries, StrictP) ->
    Flen = xav_list_len(Fent),
    case (not (((Flen =:= 5) orelse (Flen =:= 6)) andalso
        is_list(al_nth(0, Fent)) andalso
        al_truthy(fixnump(al_nth(1, Fent))) andalso
        al_truthy(fixnump(al_nth(2, Fent))) andalso
        al_pairp(al_nth(4, Fent)))) of
        true -> {values, nil, "malformed AArch64 MIR function entry shape", 0};
        false ->
            FnName = al_nth(0, Fent),
            Insts = al_nth(4, Fent),
            Jtbls = case (Flen =:= 6) of
                true -> al_nth(5, Fent);
                false -> nil
            end,
            N = xav_list_len(Insts),
            case (N =< 0) of
                true -> {values, nil, (FnName ++ ": empty or dotted AArch64 instruction list"), 0};
                false ->
                    Imap = al_apply(vec, Insts),
                    I0 = al_at(Imap, 0),
                    HasAlign = ((is_list(I0) andalso I0 =/= []) andalso (al_car(I0) =:= align32) andalso (N > 1)),
                    EntryIns = case al_truthy(HasAlign) of
                        true -> al_at(Imap, 1);
                        false -> I0
                    end,
                    case (not ((is_list(EntryIns) andalso EntryIns =/= []) andalso
                        (al_car(EntryIns) =:= lbl) andalso
                        (al_nth(1, EntryIns) =:= FnName))) of
                        true -> {values, nil, (FnName ++ ": AArch64 function must start with (lbl \"" ++ FnName ++ "\")"), 0};
                        false ->
                            Pe = xav_a64_precheck_loop(Imap, 0, N, nil, FnName),
                            case (not (Pe =:= "")) of
                                true -> {values, nil, Pe, 0};
                                false ->
                                    Ix = xav_a64_index_loop(Insts, 0, 0, 0, nil, nil, #{}, #{}),
                                    Bmap = al_apply(vec, al_nth(0, Ix)),
                                    L2b = al_nth(1, Ix),
                                    Llbls = al_nth(2, Ix),
                                    Nb = al_len(Bmap),
                                    JtblM = xav_a64_build_jtbl_map(Jtbls, #{}),
                                    InMap = al_put(#{}, 0, xav_a64_entry_st()),
                                    {values, Ok, Msg} = xav_a64_wl_loop(
                                        [0],
                                        InMap,
                                        Bmap,
                                        Imap,
                                        L2b,
                                        Llbls,
                                        JtblM,
                                        FnEntries,
                                        StrictP,
                                        FnName,
                                        0,
                                        al_wrap((256 + al_wrap((Nb * 32))))
                                    ),
                                    {values, Ok, Msg, N}
                            end
                    end
            end
    end.

%% Verify all AArch64 MIR functions in a dump sequentially, totaling verified instruction count.
% local
% -spec xav_a64_verify_fns_loop(any(), xai_str_set(), boolean(), integer(), integer()) -> {boolean(), string(), integer(), integer()}.
xav_a64_verify_fns_loop(Fents, FnEntries, StrictP, Nf, Ni) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> {values, true, "OK", Nf, Ni};
        false ->
            {values, Ok, Msg, Cnt} = xav_a64_verify_fn(al_car(Fents), FnEntries, StrictP),
            case (not al_truthy(Ok)) of
                true -> {values, nil, Msg, Nf, Ni};
                false -> xav_a64_verify_fns_loop(al_cdr(Fents), FnEntries, StrictP, al_wrap((Nf + 1)), al_wrap((Ni + Cnt)))
            end
    end.

%% Verify a `(xa-air-a64-mir-dump <mode> <air-h> <air-l> <mir-fns>)` S-expression form.
% -spec xav_a64_verify_form_rt(any(), list()) -> {boolean(), string(), integer(), integer(), integer()}.
xav_a64_verify_form_rt(Form, RtTbls) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        (xav_list_len(Form) =:= 5) andalso
        (xav_air_id(al_car(Form)) =:= "xa-air-a64-mir-dump") andalso
        is_list(al_nth(1, Form)))) of
        true -> {values, nil, "malformed xa-air-a64-mir-dump root form", 0, 0, 0};
        false -> case (al_null(al_nth(2, Form)) andalso al_null(al_nth(3, Form)) andalso al_null(al_nth(4, Form))) of
            true -> {values, nil, "empty xa-air-a64-mir-dump (no AIR or AArch64 MIR input)", 0, 0, 0};
            false -> Mode = al_nth(1, Form),
            Hmod = al_nth(2, Form),
            Lmod = al_nth(3, Form),
            MirFns = al_nth(4, Form),
            StrictP = xav_rt_strict_unpriv_p(RtTbls),
            {values, OkH, MsgH, NfH} = case (Hmod =:= nil orelse Hmod =:= []) of
                true -> {values, true, "OK", 0};
                false -> xav_air_verify_mod_opts(Hmod, (MirFns =:= nil orelse MirFns =:= []))
            end,
            case (OkH =:= nil orelse OkH =:= []) of
                true -> {values, nil, ("[" ++ Mode ++ " AIR-H] " ++ MsgH), 0, 0, 0};
                false ->
                    {values, OkL, MsgL, NfL} = case (Lmod =:= nil orelse Lmod =:= []) of
                        true -> {values, true, "OK", 0};
                        false -> xav_air_verify_mod_opts(Lmod, (MirFns =:= nil orelse MirFns =:= []))
                    end,
                    case (OkL =:= nil orelse OkL =:= []) of
                        true -> {values, nil, ("[" ++ Mode ++ " AIR-L] " ++ MsgL), NfH, 0, 0};
                        false -> case ((not (MirFns =:= nil orelse MirFns =:= [])) andalso (xav_list_len(MirFns) < 0)) of
                            true -> {values, nil, ("[" ++ Mode ++ " A64-MIR] malformed mir-fns list"), al_wrap((NfH + NfL)), 0, 0};
                            false -> case (MirFns =:= nil orelse MirFns =:= []) of
                                true -> {values, true, "OK", al_wrap((NfH + NfL)), 0, 0};
                                false -> Dup = xav_a64_dup_entry_err(MirFns, #{}),
                                case (not (Dup =:= nil orelse Dup =:= [])) of
                                    true -> {values, nil, ("[" ++ Mode ++ " A64-MIR] " ++ Dup), al_wrap((NfH + NfL)), 0, 0};
                                    false ->
                                        Entries = xav_a64_collect_entries(MirFns, #{}),
                                        {values, OkM, MsgM, Mf, Mi} = xav_a64_verify_fns_loop(MirFns, Entries, StrictP, 0, 0),
                                        case (not al_truthy(OkM)) of
                                            true -> {values, nil, ("[" ++ Mode ++ " A64-MIR] " ++ MsgM), al_wrap((NfH + NfL)), Mf, Mi};
                                            false -> {values, true, "OK", al_wrap((NfH + NfL)), Mf, Mi}
                                        end
                                end
                            end
                        end
                    end
            end
        end
    end.

%% Verify a parsed dump file containing either an AArch64 MIR dump or a standard AIR/x86-64 MIR dump.
% !caps: (!fs-ro !try)
% -spec xav_a64_verify_air_file_rt(string(), list()) -> {boolean(), string(), integer(), integer(), integer()}.
xav_a64_verify_air_file_rt(AirPath, RtTbls) ->
    case (not al_truthy(xav_file_exists_p(AirPath))) of
        true -> {values, nil, ("AIR file not found: " ++ AirPath), 0, 0, 0};
        false ->
            Rf = al_try(fun() -> read_file(AirPath) end),
            case (not ((is_tuple(Rf) andalso element(1, Rf) =:= al_vec) andalso (al_at(Rf, 0) =:= ok))) of
                true -> {values, nil, ("AIR read error in " ++ AirPath ++ ": " ++ al_str(al_at(Rf, 1))), 0, 0, 0};
                false ->
                    Pr = al_try(fun() -> parse_lisp(al_at(Rf, 1)) end),
                    case (not ((is_tuple(Pr) andalso element(1, Pr) =:= al_vec) andalso (al_at(Pr, 0) =:= ok))) of
                        true -> {values, nil, ("AIR parse error in " ++ AirPath ++ ": " ++ al_str(al_at(Pr, 1))), 0, 0, 0};
                        false ->
                            Forms = al_at(Pr, 1),
                            case (Forms =:= nil orelse Forms =:= []) of
                                true -> {values, nil, ("empty AIR file: " ++ AirPath), 0, 0, 0};
                                false -> case (not al_null(al_cdr(Forms))) of
                                    true -> {values, nil, ("unexpected top-level forms after the AIR dump in " ++ AirPath), 0, 0, 0};
                                    false -> case (al_pairp(al_car(Forms)) andalso (xav_air_id(al_car(al_car(Forms))) =:= "xa-air-a64-mir-dump")) of
                                        true -> xav_a64_verify_form_rt(al_car(Forms), RtTbls);
                                        false -> xav_verify_air_forms_rt(Forms, RtTbls, AirPath)
                                    end
                                end
                            end
                    end
            end
    end.

%% Dump and verify a `.aln` source file through AArch64 MIR at `-O1` or `-O2`.
% !caps: (!fs-ro !exec !try)
% -spec xav_a64_verify_lisp_rt(string(), string(), string(), string(), boolean(), list()) -> {boolean(), string(), integer(), integer(), integer()}.
xav_a64_verify_lisp_rt(Comp, LispPath, Td, Tag, O2, RtTbls) ->
    Ap = xav_path_join(Td, (Tag ++ ".a64dump")),
    FnName = case al_truthy(O2) of
        true -> "xa-dump-air-a64-mir-o2-to";
        false -> "xa-dump-air-a64-mir-to"
    end,
    {values, OkD, MsgD} = xav_run_cmd([Comp, "--call", FnName, "--aln-file-arg", LispPath, "--arg", Ap], ("dump-a64 " ++ Tag)),
    case (OkD =:= nil orelse OkD =:= []) of
        true -> {values, nil, MsgD, 0, 0, 0};
        false -> xav_a64_verify_air_file_rt(Ap, RtTbls)
    end.

%% Dump and verify a Typed Alien-S `.aln` module file through AArch64 MIR.
% !caps: (!fs-ro !exec !try)
% -spec xav_a64_verify_s_lisp_rt(string(), string(), string(), string(), list()) -> {boolean(), string(), integer(), integer(), integer()}.
xav_a64_verify_s_lisp_rt(Comp, SPath, Td, Tag, RtTbls) ->
    Ap = xav_path_join(Td, (Tag ++ ".a64sdump")),
    {values, OkD, MsgD} = xav_run_cmd(
        [Comp, "--call", "xa-dump-air-a64-s-mir-to", "--aln-file-arg", SPath, "--arg", Ap],
        ("dump-a64-s " ++ Tag)
    ),
    case (OkD =:= nil orelse OkD =:= []) of
        true -> {values, nil, MsgD, 0, 0, 0};
        false -> xav_a64_verify_air_file_rt(Ap, RtTbls)
    end.

%% CLI `--arch aarch64 --file <aln>` mode: verify AArch64 MIR at both `-O1` and `-O2`.
% !caps: (!io !fs-ro !exec !try)
% -spec xav_a64_run_file_mode(xai_cfg_map(), string(), any()) -> integer().
xav_a64_run_file_mode(Cfg, Td, T0) ->
    Comp = maps:get("compiler", Cfg, nil),
    Lp = maps:get("file", Cfg, nil),
    case (not al_truthy(xav_file_exists_p(Lp))) of
        true -> xav_finish(Td, T0, nil, ("source file not found: " ++ Lp));
        false ->
            RtTbls = xav_make_rt_tables_opts(maps:get("strict-unpriv", Cfg, nil)),
            {values, Ok1, M1, Af1, Mf1, Mi1} = xav_a64_verify_lisp_rt(Comp, Lp, Td, "file_a64_o1", nil, RtTbls),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> xav_finish(Td, T0, nil, (Lp ++ " (AArch64 -O1): " ++ M1));
                false ->
                    {values, Ok2, M2, Af2, Mf2, Mi2} = xav_a64_verify_lisp_rt(Comp, Lp, Td, "file_a64_o2", true, RtTbls),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> xav_finish(Td, T0, nil, (Lp ++ " (AArch64 -O2): " ++ M2));
                        false ->
                            xav_finish(
                                Td,
                                T0,
                                true,
                                ("file=" ++ Lp ++ " a64-o1(air_fns=" ++ al_str(Af1) ++ ",mir_fns=" ++ al_str(Mf1) ++ ",mir_insts=" ++ al_str(Mi1) ++ ")" ++ " a64-o2(air_fns=" ++ al_str(Af2) ++ ",mir_fns=" ++ al_str(Mf2) ++ ",mir_insts=" ++ al_str(Mi2) ++ ")")
                            )
                    end
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

