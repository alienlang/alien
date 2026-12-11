% [Alien pure view (erlang) | 265 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_a64_csp_noreturn_p/1, xav_a64_csp_pro_p/4, xav_a64_csp_pro_end/5, xav_a64_csp_frame/1, xav_a64_csp_prep/3, xav_a64_csp_prep_form/4, xav_a64_csp_strict_tbls/1, xav_a64_csp_raw_lmod/1, xav_a64_csp_legacy_tbls/1, xav_a64_csp_legacy_p/1, xav_a64_csp_air_fn/1, xav_a64_csp_live_across/4, xav_a64_csp_air_sp/2, xav_a64_csp_eligible_p/4, xav_a64_csp_recognize/4, xav_a64_csp_check_ev/4, xav_a64_csp_check/4]).

%% Symbol or string name of evidence head `x` ("" for anything else).
% local
% -spec xav_a64_csp_head(any()) -> string().
xav_a64_csp_head(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            H = al_car(X),
            case (is_atom(H) orelse is_list(H)) of
                true -> al_str(H);
                false -> ""
            end;
        false -> ""
    end.

%% Name of an atom (symbol or string), else "".
% local
% -spec xav_a64_csp_atom(any()) -> string().
xav_a64_csp_atom(X) ->
    case (is_atom(X) orelse is_list(X)) of
        true -> al_str(X);
        false -> ""
    end.

%% The unique `(csp-v1 ...)` section of evidence sections `secs`, or a diagnostic string (unknown or duplicate section).
% local
% -spec xav_a64_csp_find_sec(any(), any()) -> any().
xav_a64_csp_find_sec(Secs, Found) ->
    case (Secs =:= nil orelse Secs =:= []) of
        true -> case (Found =:= nil orelse Found =:= []) of
            true -> "evidence lacks its (csp-v1 ...) section";
            false -> Found
        end;
        false -> case (not (is_list(Secs) andalso Secs =/= [])) of
            true -> "malformed evidence section list";
            false -> case (xav_a64_csp_head(al_car(Secs)) =:= "csp-v1") of
                true -> case (Found =:= nil orelse Found =:= []) of
                    true -> xav_a64_csp_find_sec(al_cdr(Secs), al_car(Secs));
                    false -> "duplicate (csp-v1 ...) evidence section"
                end;
                false -> case al_truthy(begin
                    H = xav_a64_csp_head(al_car(Secs)),
                    ((H =:= "tier2-v1") orelse (H =:= "air-fn") orelse (H =:= "rodata"))
                end) of
                    true -> xav_a64_csp_find_sec(al_cdr(Secs), Found);
                    false -> ("unknown evidence section: " ++ xav_a64_csp_head(al_car(Secs)))
                end
            end
        end
    end.

%% Canonical path name of an imap / def / origin path form: "main", "fast", "slow", "rt-cold", "dup" (`(dup K)`, the
%% K-th duplicate of an instruction's hot code a pass copied, K >= 1) or "pro" (`(pro)`, a shrink-wrapped frame push
%% between a prefix and the body), else "".
% local
% -spec xav_a64_csp_path(any()) -> string().
xav_a64_csp_path(P) ->
    S = case (is_list(P) andalso P =/= []) of
        true -> xav_a64_csp_head(P);
        false -> xav_a64_csp_atom(P)
    end,
    case ((is_list(P) andalso P =/= []) andalso
        (S =:= "rt-cold") andalso
        (xav_list_len(P) =:= 2) andalso
        al_truthy(fixnump(al_nth(1, P)))) of
        true -> "rt-cold";
        false -> case ((is_list(P) andalso P =/= []) andalso
            (S =:= "dup") andalso
            (xav_list_len(P) =:= 2) andalso
            al_truthy(fixnump(al_nth(1, P))) andalso
            (al_nth(1, P) >= 1)) of
            true -> "dup";
            false -> case ((is_list(P) andalso P =/= []) andalso (S =:= "pro") andalso al_null(al_cdr(P))) of
                true -> "pro";
                false -> case (is_list(P) andalso P =/= []) of
                    true -> "";
                    false -> case ((S =:= "main") orelse (S =:= "fast") orelse (S =:= "slow")) of
                        true -> S;
                        false -> ""
                    end
                end
            end
        end
    end.

%% True for a fixnum list of length `k`.
% local
% -spec xav_a64_csp_fx_list_p(any(), integer()) -> boolean().
xav_a64_csp_fx_list_p(Xs, K) ->
    case (K =:= 0) of
        true -> (Xs =:= nil orelse Xs =:= []);
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case (not al_truthy(fixnump(al_car(Xs)))) of
                true -> nil;
                false -> xav_a64_csp_fx_list_p(al_cdr(Xs), al_wrap((K - 1)))
            end
        end
    end.

%% Diagnostic for a malformed `(BLK IDX PATH START END)` imap entry list, or nil.
% local
% -spec xav_a64_csp_imap_shape_err(any()) -> string() | nil.
xav_a64_csp_imap_shape_err(Es) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> nil;
        false -> case (not (is_list(Es) andalso Es =/= [])) of
            true -> "malformed (imap ...) section";
            false -> case al_truthy(begin
                E = al_car(Es),
                (not ((is_list(E) andalso E =/= []) andalso
                (xav_list_len(E) =:= 5) andalso
                al_truthy(fixnump(al_nth(0, E))) andalso
                al_truthy(fixnump(al_nth(1, E))) andalso
                (not (xav_a64_csp_path(al_nth(2, E)) =:= "")) andalso
                al_truthy(fixnump(al_nth(3, E))) andalso
                al_truthy(fixnump(al_nth(4, E)))))
            end) of
                true -> ("malformed imap range: " ++ al_str(al_car(Es)));
                false -> xav_a64_csp_imap_shape_err(al_cdr(Es))
            end
        end
    end.

%% True when `as` is a non-empty list of `(PATH MACH-IDX RES-POS)` anchors.
% local
% -spec xav_a64_csp_anchors_p(any()) -> boolean().
xav_a64_csp_anchors_p(As) ->
    case (is_list(As) andalso As =/= []) of
        true ->
            xav_list_fold(
                fun(Ok, A) -> case al_truthy(Ok) of
                        true ->
                            case (is_list(A) andalso A =/= []) of
                                true ->
                                    case (((xav_list_len(A) =:= 3) andalso (not (xav_a64_csp_path(al_nth(0, A)) =:= ""))) orelse
                                        ((xav_list_len(A) =:= 4) andalso
                                            al_truthy(xav_a64_csp_dup_anchor_p(A)) andalso
                                            is_list(al_nth(3, A)))) of
                                        true ->
                                            case al_truthy(fixnump(al_nth(1, A))) of true -> fixnump(al_nth(2, A)); false -> nil end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end end,
                true,
                As
            );
        false -> nil
    end.

%% True for a duplicate-range anchor `(dup J POS LOC)` (the value computed again by a copy of its position's code, in
%% register LOC of its own).
% local
% -spec xav_a64_csp_dup_anchor_p(any()) -> boolean().
xav_a64_csp_dup_anchor_p(A) ->
    ((is_list(A) andalso A =/= []) andalso
        (xav_list_len(A) =:= 4) andalso
        (xav_a64_csp_atom(al_nth(0, A)) =:= "dup")).

%% Location of anchor `a` of a def record of location `loc`: its own for a duplicate-range anchor.
% local
% -spec xav_a64_csp_anchor_loc(list(), string()) -> string().
xav_a64_csp_anchor_loc(A, Loc) ->
    case al_truthy(xav_a64_csp_dup_anchor_p(A)) of
        true -> al_nth(3, A);
        false -> Loc
    end.

%% Diagnostic for a malformed `(VID ((PATH J RES) | (dup J RES LOC) ...) LOC)` def list, or nil.
% local
% -spec xav_a64_csp_def_shape_err(any()) -> string() | nil.
xav_a64_csp_def_shape_err(Ds) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> nil;
        false -> case (not (is_list(Ds) andalso Ds =/= [])) of
            true -> "malformed (def ...) section";
            false -> case al_truthy(begin
                D = al_car(Ds),
                (not ((is_list(D) andalso D =/= []) andalso
                (xav_list_len(D) =:= 3) andalso
                is_list(al_nth(0, D)) andalso
                al_truthy(xav_a64_csp_anchors_p(al_nth(1, D))) andalso
                is_list(al_nth(2, D))))
            end) of
                true -> ("malformed def record: " ++ al_str(al_car(Ds)));
                false -> xav_a64_csp_def_shape_err(al_cdr(Ds))
            end
        end
    end.

%% Diagnostic for a malformed `(IDX ORIGIN SP)` call record list, or nil.
% local
% -spec xav_a64_csp_calls_shape_err(any()) -> string() | nil.
xav_a64_csp_calls_shape_err(Recs) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> nil;
        false -> case (not (is_list(Recs) andalso Recs =/= [])) of
            true -> "malformed (calls ...) section";
            false -> case al_truthy(begin
                R = al_car(Recs),
                (not ((is_list(R) andalso R =/= []) andalso
                (xav_list_len(R) =:= 3) andalso
                al_truthy(fixnump(al_nth(0, R))) andalso
                al_pairp(al_nth(1, R)) andalso
                al_truthy(fixnump(al_nth(2, R)))))
            end) of
                true -> ("malformed call record: " ++ al_str(al_car(Recs)));
                false -> xav_a64_csp_calls_shape_err(al_cdr(Recs))
            end
        end
    end.

%% Diagnostic for a malformed `(site IDX (plan (REG CLASS OFF) ...))` record list, or nil (an empty plan is legal: a
%% converted call with nothing live in caller-saved registers).
% local
% -spec xav_a64_csp_sites_shape_err(any()) -> string() | nil.
xav_a64_csp_sites_shape_err(Sites) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> nil;
        false -> case (not (is_list(Sites) andalso Sites =/= [])) of
            true -> "malformed site list";
            false -> case al_truthy(begin
                S = al_car(Sites),
                (not ((xav_a64_csp_head(S) =:= "site") andalso
                (xav_list_len(S) =:= 3) andalso
                al_truthy(fixnump(al_nth(1, S))) andalso
                (xav_a64_csp_head(al_nth(2, S)) =:= "plan") andalso
                al_truthy(xav_a64_csp_plan_shape_p(al_cdr(al_nth(2, S))))))
            end) of
                true -> ("malformed site record: " ++ al_str(al_car(Sites)));
                false -> xav_a64_csp_sites_shape_err(al_cdr(Sites))
            end
        end
    end.

%% True when every plan entry is `("xN"|"dN" val|raw|fp OFF)`.
% local
% -spec xav_a64_csp_plan_shape_p(any()) -> boolean().
xav_a64_csp_plan_shape_p(Ents) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> true;
        false -> case (not (is_list(Ents) andalso Ents =/= [])) of
            true -> nil;
            false -> case al_truthy(begin
                E = al_car(Ents),
                case (is_list(E) andalso E =/= []) of
                    true ->
                        case (xav_list_len(E) =:= 3) of
                            true ->
                                case is_list(al_nth(0, E)) of
                                    true ->
                                        case al_truthy(fixnump(al_nth(2, E))) of
                                            true ->
                                                begin
                                                    C = xav_a64_csp_atom(al_nth(1, E)),
                                                    ((C =:= "val") orelse (C =:= "raw") orelse (C =:= "fp"))
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end) of
                true -> xav_a64_csp_plan_shape_p(al_cdr(Ents));
                false -> nil
            end
        end
    end.

%% `xs` without its first `k` elements.
% local
% -spec xav_a64_csp_drop(any(), integer()) -> any().
xav_a64_csp_drop(Xs, K) ->
    case ((K =< 0) orelse (not (is_list(Xs) andalso Xs =/= []))) of
        true -> Xs;
        false -> xav_a64_csp_drop(al_cdr(Xs), al_wrap((K - 1)))
    end.

%% True for an instruction that ends a straight-line run: a label, branch, call, return or trap.
% local
% -spec xav_a64_csp_cut_p(list()) -> boolean().
xav_a64_csp_cut_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= brk -> true;
        _ -> nil
    end.

%% True for a branch or return that ends a machine basic block (calls do not).
% local
% -spec xav_a64_csp_br_p(list()) -> boolean().
xav_a64_csp_br_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
        _ -> nil
    end.

%% True for an unconditional transfer (no fallthrough successor).
% local
% -spec xav_a64_csp_uncond_p(list()) -> boolean().
xav_a64_csp_uncond_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
        _ -> nil
    end.

%% Branch target label of `ins` (the last label-like operand of a branch), or nil.
% local
% -spec xav_a64_csp_br_tgt(list()) -> any().
xav_a64_csp_br_tgt(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far' -> xav_i1(Ins);
        AlCase_2 when AlCase_2 =:= bcond; AlCase_2 =:= 'bcond-far'; AlCase_2 =:= cbz; AlCase_2 =:= 'cbz-far'; AlCase_2 =:= cbnz; AlCase_2 =:= 'cbnz-far' -> xav_i2(Ins);
        AlCase_3 when AlCase_3 =:= tbz; AlCase_3 =:= 'tbz-far'; AlCase_3 =:= tbnz; AlCase_3 =:= 'tbnz-far' -> xav_i3(Ins);
        _ -> nil
    end.

%% Verifier noreturn routine set (`bl` of one is followed by `brk #0`): every `rt_err_*`, the bounds, divide, stack,
%% fuel, capability and out-of-memory traps.
% -spec xav_a64_csp_noreturn_p(any()) -> boolean().
xav_a64_csp_noreturn_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case xav_str_starts_with_p(Lbl, "rt_err_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((Lbl =:= "rt_prim_oob") orelse
                        (Lbl =:= "rt_prim_oob_val") orelse
                        (Lbl =:= "rt_div_zero") orelse
                        (Lbl =:= "rt_sb_stack_err") orelse
                        (Lbl =:= "rt_sandbox_fuel_err") orelse
                        (Lbl =:= "rt_sb_cap_err") orelse
                        (Lbl =:= "rt_gc_oom") orelse
                        (Lbl =:= "rt_fatal_str"))
            end;
        false -> nil
    end.

%% GPR read mask of `ins`: value sources plus the base (and index) register of every memory access.
% local
% -spec xav_a64_csp_gpr_reads(list()) -> integer().
xav_a64_csp_gpr_reads(Ins) ->
    Base = case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'ldur-s'; AlCase_1 =:= 'ldr-s'; AlCase_1 =:= 'ldur-q'; AlCase_1 =:= 'ldr-q'; AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'stur-w'; AlCase_1 =:= 'str-w'; AlCase_1 =:= 'stur-h'; AlCase_1 =:= 'str-h'; AlCase_1 =:= 'stur-b'; AlCase_1 =:= 'str-b'; AlCase_1 =:= 'stur-d'; AlCase_1 =:= 'str-d'; AlCase_1 =:= 'stur-s'; AlCase_1 =:= 'str-s'; AlCase_1 =:= 'stur-q'; AlCase_1 =:= 'str-q'; AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'ldr-rd'; AlCase_1 =:= 'str-rx'; AlCase_1 =:= 'str-rd'; AlCase_1 =:= 'ldar-x'; AlCase_1 =:= 'ldar-w'; AlCase_1 =:= 'ldaxr-x'; AlCase_1 =:= 'ldaxr-w' -> xav_i2(Ins);
        AlCase_2 when AlCase_2 =:= 'ldp-off'; AlCase_2 =:= 'ldp-d-off'; AlCase_2 =:= 'ldp-q-off'; AlCase_2 =:= 'stp-off'; AlCase_2 =:= 'stp-d-off'; AlCase_2 =:= 'stp-q-off'; AlCase_2 =:= 'ldp-post'; AlCase_2 =:= 'stp-pre' -> xav_i3(Ins);
        _ -> -1
    end,
    Dyn = xav_a64_dyn_index(Ins),
    ((xav_a64_gpr_val_read_mask(Ins) bor case (al_truthy(fixnump(Base)) andalso (Base >= 0) andalso (Base < 31)) of
    true -> xav_bit(Base);
    false -> 0
end) bor case (al_truthy(fixnump(Dyn)) andalso (Dyn >= 0) andalso (Dyn < 31) andalso (not (Dyn =:= Base))) of
    true -> xav_bit(Dyn);
    false -> 0
end).

%% FP/SIMD read mask of `ins`: compute sources plus the stored registers of FP and Q stores.
% local
% -spec xav_a64_csp_fp_reads(list()) -> integer().
xav_a64_csp_fp_reads(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 'stur-d'; AlCase_1 =:= 'str-d'; AlCase_1 =:= 'stur-s'; AlCase_1 =:= 'str-s'; AlCase_1 =:= 'stur-q'; AlCase_1 =:= 'str-q'; AlCase_1 =:= 'str-rd' -> xav_a64_vbit(xav_i1(Ins));
        AlCase_2 when AlCase_2 =:= 'stp-d-off'; AlCase_2 =:= 'stp-q-off' -> (xav_a64_vbit(xav_i1(Ins)) bor xav_a64_vbit(xav_i2(Ins)));
        _ -> xav_a64_fp_src_mask(Ins)
    end.

%% `(base . (lo . hi))` of a store to `[base + off]` (single, pair, partial or FP), or nil.
% local
% -spec xav_a64_csp_store_span(list()) -> any().
xav_a64_csp_store_span(Ins) ->
    {values, IsSt, Base, Lo, Hi} = xav_a64_store_span(Ins),
    case (al_truthy(IsSt) andalso (not (al_car(Ins) =:= 'stp-pre'))) of
        true -> [Base | al_cons(Lo, Hi)];
        false -> nil
    end.

%% `(base . (lo . width))` of an immediate-offset load (single or pair), or nil.
% local
% -spec xav_a64_csp_load_span(list()) -> any().
xav_a64_csp_load_span(Ins) ->
    Op = al_car(Ins),
    W = xav_a64_load_width(Op),
    PairP = member(Op, ['ldp-off', 'ldp-d-off', 'ldp-q-off']),
    case ((W =:= 0) orelse (Op =:= 'ldp-post') orelse (xav_a64_dyn_index(Ins) >= 0)) of
        true -> nil;
        false ->
            [case al_truthy(PairP) of
    true -> xav_i3(Ins);
    false -> xav_i2(Ins)
end | al_cons(xav_a64_load_off(Ins), W)]
    end.

%% True when op stores a full 8-byte X register word (single or pair).
% local
% -spec xav_a64_csp_xstore_p(any()) -> boolean().
xav_a64_csp_xstore_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'stp-off' -> true;
        _ -> nil
    end.

%% Constant held by GPR `r` at index `k` from a `movz`/`movk` chain in v[i, k), or -1 when unknown (xzr counts as 0).
% local
% -spec xav_a64_csp_const(list(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_csp_const(V, I, K, R, Acc) ->
    case (R =:= 31) of
        true -> 0;
        false -> case (I >= K) of
            true -> Acc;
            false -> Ins = al_at(V, I),
            xav_a64_csp_const(
                V,
                al_wrap((I + 1)),
                K,
                R,
                case ((al_car(Ins) =:= movz) andalso (xav_i1(Ins) =:= R)) of
                    true -> al_wrap((xav_i2(Ins) bsl (al_wrap((16 * xav_i3(Ins))) band 63)));
                    false -> case ((al_car(Ins) =:= movk) andalso (xav_i1(Ins) =:= R) andalso (Acc >= 0)) of
                        true -> (al_wrap((Acc - (Acc band al_wrap((65535 bsl (al_wrap((16 * xav_i3(Ins))) band 63)))))) bor al_wrap((xav_i2(Ins) bsl (al_wrap((16 * xav_i3(Ins))) band 63))));
                        false -> case (not ((xav_a64_gpr_write_mask(Ins) band xav_bit(R)) =:= 0)) of
                            true -> -1;
                            false -> Acc
                        end
                    end
                end
            )
        end
    end.

%% First index of the frame push `(stp-pre 29 30 31 -2)` in v[i, n), or -1.
% local
% -spec xav_a64_csp_push(list(), integer(), integer()) -> integer().
xav_a64_csp_push(V, I, N) ->
    case (I >= N) of
        true -> -1;
        false -> case (al_at(V, I) =:= ['stp-pre', 29, 30, 31, -2]) of
            true -> I;
            false -> xav_a64_csp_push(V, al_wrap((I + 1)), N)
        end
    end.

%% Association lookup of `k` in alist `xs`, or nil.
% local
% -spec xav_a64_csp_alist(any(), any()) -> any().
xav_a64_csp_alist(K, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= K) of
            true -> al_car(Xs);
            false -> xav_a64_csp_alist(K, al_cdr(Xs))
        end
    end.

%% `xb` without register `r` when the write mask `wm` (-1: unconditionally) covers it.
% local
% -spec xav_a64_csp_xb_drop(integer(), any(), integer()) -> any().
xav_a64_csp_xb_drop(R, Xb, Wm) ->
    case ((Wm band xav_bit(R)) =:= 0) of
        true -> Xb;
        false ->
            xav_list_fold(
                fun(Acc, E) -> case (al_car(E) =:= R) of
                        true -> Acc;
                        false -> (Acc ++ [E])
                    end end,
                nil,
                Xb
            )
    end.

%% Straight-line x29-relative address registers `xb` (`(reg . off)`, `off` nil when x29-derived with an unknown
%% offset) after `ins`, over every GPR: moves, `add`/`sub` immediates (`i12` forms shifted by 12) and register adds of
%% a known `movz` constant (`kb`: constant registers) keep exact offsets; any other write of an x29-derived source makes
%% the destination unknown; other writes drop the register.
% local
% -spec xav_a64_csp_xb_step(list(), any(), any()) -> any().
xav_a64_csp_xb_step(Ins, Xb, Kb) ->
    Op = al_car(Ins),
    Wm = xav_a64_gpr_write_mask(Ins),
    D = xav_i1(Ins),
    Src = xav_a64_gpr_val_read_mask(Ins),
    B2 = xav_a64_csp_fb(xav_i2(Ins), Xb),
    B3 = xav_a64_csp_fb(xav_i3(Ins), Xb),
    SubP = member(Op, ['sub-i', 'sub-i12', 'sub-r']),
    Off = case Op of
        'mov-rr' -> B2;
        AlCase_1 when AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12' -> case al_truthy(fixnump(B2)) of
            true ->
                K = case al_truthy(member(Op, ['add-i12', 'sub-i12'])) of
                    true -> al_wrap((xav_i3(Ins) * 4096));
                    false -> xav_i3(Ins)
                end,
                case al_truthy(SubP) of
                    true -> al_wrap((B2 - K));
                    false -> al_wrap((B2 + K))
                end;
            false -> B2
        end;
        AlCase_2 when AlCase_2 =:= 'add-r'; AlCase_2 =:= 'sub-r' -> C3 = xav_a64_csp_alist(xav_i3(Ins), Kb),
        case (al_truthy(fixnump(B2)) andalso (is_list(C3) andalso C3 =/= [])) of
            true -> case al_truthy(SubP) of
                true -> al_wrap((B2 - al_cdr(C3)));
                false -> al_wrap((B2 + al_cdr(C3)))
            end;
            false -> case ((not (B2 =:= nil orelse B2 =:= [])) orelse (not (B3 =:= nil orelse B3 =:= []))) of
                true -> unk;
                false -> nil
            end
        end;
        _ -> case al_truthy(xav_a64_csp_any_fb_p(Src, Xb)) of
            true -> unk;
            false -> nil
        end
    end,
    case ((Op =:= bl) orelse (Op =:= blr)) of
        true -> xav_a64_csp_xb_drop_mask(Xb, Wm);
        false -> case ((Wm =:= 0) orelse (not al_truthy(fixnump(D))) orelse (D >= 31)) of
            true -> Xb;
            false -> case (Off =:= nil orelse Off =:= []) of
                true -> xav_a64_csp_xb_drop(D, Xb, -1);
                false -> al_cons(al_cons(D, case (Off =:= unk) of
    true -> nil;
    false -> Off
end), xav_a64_csp_xb_drop(D, Xb, -1))
            end
        end
    end.

%% x29 offset of address register `r` under `xb`: 0 for x29 itself, the recorded offset, `unk` for an x29-derived
%% register of unknown offset, else nil.
% local
% -spec xav_a64_csp_fb(any(), any()) -> any().
xav_a64_csp_fb(R, Xb) ->
    case (R =:= 29) of
        true -> 0;
        false -> case (not al_truthy(fixnump(R))) of
            true -> nil;
            false -> case al_pairp(xav_a64_csp_alist(R, Xb)) of
                true -> O = al_cdr(xav_a64_csp_alist(R, Xb)),
                case (O =:= nil orelse O =:= []) of
                    true -> unk;
                    false -> O
                end;
                false -> nil
            end
        end
    end.

%% True when a register of read mask `m` is x29 or x29-derived under `xb`.
% local
% -spec xav_a64_csp_any_fb_p(integer(), any()) -> boolean().
xav_a64_csp_any_fb_p(M, Xb) ->
    case (not ((M band xav_bit(29)) =:= 0)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xav_list_fold(
                fun(Acc, E) -> case Acc of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            (not ((M band xav_bit(al_car(E))) =:= 0))
                    end end,
                nil,
                Xb
            )
    end.

%% `xb` without the registers of write mask `wm`.
% local
% -spec xav_a64_csp_xb_drop_mask(any(), integer()) -> any().
xav_a64_csp_xb_drop_mask(Xb, Wm) ->
    xav_list_fold(
        fun(Acc, E) -> case ((Wm band xav_bit(al_car(E))) =:= 0) of
                true -> (Acc ++ [E]);
                false -> Acc
            end end,
        nil,
        Xb
    ).

%% Constant registers `kb` (`(reg . value)`) after `ins`: `movz` defines, `movk` updates, any other write drops.
% local
% -spec xav_a64_csp_kb_step(list(), any()) -> any().
xav_a64_csp_kb_step(Ins, Kb) ->
    Op = al_car(Ins),
    D = xav_i1(Ins),
    Wm = xav_a64_gpr_write_mask(Ins),
    Old = case al_truthy(fixnump(D)) of
        true -> xav_a64_csp_alist(D, Kb);
        false -> nil
    end,
    Kb1 = xav_a64_csp_xb_drop_mask(Kb, Wm),
    case (Op =:= movz) of
        true -> al_cons(al_cons(D, al_wrap((xav_i2(Ins) bsl (al_wrap((16 * xav_i3(Ins))) band 63)))), Kb1);
        false -> case ((Op =:= movk) andalso (is_list(Old) andalso Old =/= [])) of
            true -> Acc = al_cdr(Old),
            al_cons(al_cons(D, (al_wrap((Acc - (Acc band al_wrap((65535 bsl (al_wrap((16 * xav_i3(Ins))) band 63)))))) bor al_wrap((xav_i2(Ins) bsl (al_wrap((16 * xav_i3(Ins))) band 63))))), Kb1);
            false -> Kb1
        end
    end.

%% `(lo . hi)` x29-relative byte span of store `ins` under the address registers `xb`, `unk` for a store through an
%% x29-derived register of unknown offset, or nil for a non-frame store.
% local
% -spec xav_a64_csp_fspan(list(), any()) -> any().
xav_a64_csp_fspan(Ins, Xb) ->
    Sp = xav_a64_csp_store_span(Ins),
    Adj = case (is_list(Sp) andalso Sp =/= []) of
        true -> xav_a64_csp_fb(al_car(Sp), Xb);
        false -> nil
    end,
    case (Adj =:= nil orelse Adj =:= []) of
        true -> nil;
        false -> case (Adj =:= unk) of
            true -> unk;
            false -> al_cons(al_wrap((Adj + al_car(al_cdr(Sp)))), al_wrap((Adj + al_cdr(al_cdr(Sp)))))
        end
    end.

%% True when vector register `r` holds a nil vector at `j`: its last write in v(p, j] is `v-dup-gpr` of a GPR holding 7.
% local
% -spec xav_a64_csp_vnil_p(list(), integer(), integer(), any()) -> boolean().
xav_a64_csp_vnil_p(V, P, J, R) ->
    case (J =< P) of
        true -> nil;
        false -> case (not ((xav_a64_fp_dest_mask(al_at(V, J)) band xav_a64_vbit(R)) =:= 0)) of
            true -> Ins = al_at(V, J),
            ((al_car(Ins) =:= 'v-dup-gpr') andalso
                (xav_a64_csp_const(V, al_wrap((P + 1)), J, xav_i3(Ins), -1) =:= 7));
            false -> xav_a64_csp_vnil_p(V, P, al_wrap((J - 1)), R)
        end
    end.

%% True when GPR `r` may source the prologue word at x29 offset `woff` (nil when unknown) at index `i` (push at `p`):
%% `xzr`, a callee-saved GPR `x19..x25`, or `x16`/`x17` holding nil (7), or any known constant for the header word.
%% The GC footprint words are restricted further by xav-a64-csp-pro-store-err.
% local
% -spec xav_a64_csp_pro_src_ok(list(), integer(), integer(), any(), any()) -> boolean().
xav_a64_csp_pro_src_ok(V, P, I, R, Woff) ->
    case (not al_truthy(fixnump(R))) of
        true -> nil;
        false -> case ((R =:= 31) orelse ((R >= 19) andalso (R =< 25))) of
            true -> true;
            false -> case ((R =:= 16) orelse (R =:= 17)) of
                true -> C = xav_a64_csp_const(V, al_wrap((P + 1)), I, R, -1),
                case (Woff =:= -8) of
                    true -> (C >= 0);
                    false -> (C =:= 7)
                end;
                false -> nil
            end
        end
    end.

%% True for the instruction at `i` of the frame-setup sequence after the push at `p` (`xb`: x29-derived address
%% registers): frame pointer and stack adjustments, `x16`/`x17` constants and frame addresses, the nil vector, stores of
%% prologue sources (xav-a64-csp-pro-src-ok, `d8..d15`, nil vectors) and the uncounted `stp Rt, xzr, [x29, #-16]` raw
%% save with its zero count. The first other instruction ends it.
% -spec xav_a64_csp_pro_p(list(), integer(), integer(), any()) -> boolean().
xav_a64_csp_pro_p(V, P, I, Xb) ->
    Ins = al_at(V, I),
    Op = al_car(Ins),
    Fs = xav_a64_csp_fspan(Ins, Xb),
    W0 = case (is_list(Fs) andalso Fs =/= []) of
        true -> al_car(Fs);
        false -> nil
    end,
    W1 = case (is_list(Fs) andalso Fs =/= []) of
        true -> al_wrap((al_car(Fs) + 8));
        false -> nil
    end,
    case Op of
        'mov-rr' -> (Ins =:= ['mov-rr', 29, 31]);
        AlCase_1 when AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'sub-i12' -> (((xav_i1(Ins) =:= 31) andalso (xav_i2(Ins) =:= 31)) orelse
            (((xav_i1(Ins) =:= 16) orelse (xav_i1(Ins) =:= 17)) andalso (xav_i2(Ins) =:= 29)));
        'add-i' -> (((xav_i1(Ins) =:= 16) orelse (xav_i1(Ins) =:= 17)) andalso (xav_i2(Ins) =:= 29));
        'sub-ext' -> ((xav_i1(Ins) =:= 31) andalso (xav_i2(Ins) =:= 31));
        AlCase_2 when AlCase_2 =:= movz; AlCase_2 =:= movk -> ((xav_i1(Ins) =:= 16) orelse (xav_i1(Ins) =:= 17));
        'v-dup-gpr' -> ((xav_i3(Ins) =:= 16) orelse (xav_i3(Ins) =:= 17));
        AlCase_3 when AlCase_3 =:= 'stur-x'; AlCase_3 =:= 'str-x' -> case (is_list(Fs) andalso Fs =/= []) of
            true ->
                xav_a64_csp_pro_src_ok(V, P, I, xav_i1(Ins), W0);
            false -> nil
        end;
        'stp-off' -> case (is_list(Fs) andalso Fs =/= []) of
            true ->
                case ((xav_i2(Ins) =:= 31) andalso (xav_i3(Ins) =:= 29) andalso (xav_i4(Ins) =:= -2)) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case al_truthy(xav_a64_csp_pro_src_ok(V, P, I, xav_i1(Ins), W0)) of
                            true ->
                                xav_a64_csp_pro_src_ok(V, P, I, xav_i2(Ins), W1);
                            false -> nil
                        end
                end;
            false -> nil
        end;
        AlCase_4 when AlCase_4 =:= 'stur-d'; AlCase_4 =:= 'str-d' -> case (is_list(Fs) andalso Fs =/= []) of
            true ->
                case al_truthy(fixnump(xav_i1(Ins))) of
                    true ->
                        ((xav_i1(Ins) >= 8) andalso (xav_i1(Ins) =< 15));
                    false -> nil
                end;
            false -> nil
        end;
        'stp-d-off' -> case (is_list(Fs) andalso Fs =/= []) of
            true ->
                case al_truthy(fixnump(xav_i1(Ins))) of
                    true ->
                        case (xav_i1(Ins) >= 8) of
                            true ->
                                case (xav_i1(Ins) =< 15) of
                                    true ->
                                        case al_truthy(fixnump(xav_i2(Ins))) of
                                            true ->
                                                ((xav_i2(Ins) >= 8) andalso (xav_i2(Ins) =< 15));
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
        AlCase_5 when AlCase_5 =:= 'stur-q'; AlCase_5 =:= 'str-q' -> case (is_list(Fs) andalso Fs =/= []) of
            true ->
                xav_a64_csp_vnil_p(V, P, al_wrap((I - 1)), xav_i1(Ins));
            false -> nil
        end;
        'stp-q-off' -> case (is_list(Fs) andalso Fs =/= []) of
            true ->
                case al_truthy(xav_a64_csp_vnil_p(V, P, al_wrap((I - 1)), xav_i1(Ins))) of
                    true ->
                        xav_a64_csp_vnil_p(V, P, al_wrap((I - 1)), xav_i2(Ins));
                    false -> nil
                end;
            false -> nil
        end;
        _ -> nil
    end.

%% First index at or after `i` outside the prologue region of the push at `p`, or n.
% -spec xav_a64_csp_pro_end(list(), integer(), integer(), integer(), any()) -> integer().
xav_a64_csp_pro_end(V, P, I, N, Xb) ->
    case (I >= N) of
        true -> N;
        false -> case al_truthy(xav_a64_csp_pro_p(V, P, I, Xb)) of
            true -> xav_a64_csp_pro_end(V, P, al_wrap((I + 1)), N, xav_a64_csp_xb_step(al_at(V, I), Xb, nil));
            false -> I
        end
    end.

%% Index of the count-header store (span covering `[x29 - 8, x29)`) in the region v[i, e), or -1.
% local
% -spec xav_a64_csp_hdr(list(), integer(), integer(), any()) -> integer().
xav_a64_csp_hdr(V, I, E, Xb) ->
    case (I >= E) of
        true -> -1;
        false ->
            Fs = xav_a64_csp_fspan(al_at(V, I), Xb),
            case ((is_list(Fs) andalso Fs =/= []) andalso (al_car(Fs) < 0) andalso (al_cdr(Fs) > -8)) of
                true -> I;
                false -> xav_a64_csp_hdr(V, al_wrap((I + 1)), E, xav_a64_csp_xb_step(al_at(V, I), Xb, nil))
            end
    end.

%% Last index in the region v[i, e) of a store overlapping `[x29 - 8*(N+1), x29)`, at least `last`.
% local
% -spec xav_a64_csp_last_fp_store(list(), integer(), integer(), integer(), integer(), any()) -> integer().
xav_a64_csp_last_fp_store(V, I, E, Nn, Last, Xb) ->
    case (I >= E) of
        true -> Last;
        false ->
            Fs = xav_a64_csp_fspan(al_at(V, I), Xb),
            xav_a64_csp_last_fp_store(
                V,
                al_wrap((I + 1)),
                E,
                Nn,
                case ((is_list(Fs) andalso Fs =/= []) andalso
                    (al_car(Fs) < 0) andalso
                    (al_cdr(Fs) > al_wrap((-8 * al_wrap((Nn + 1)))))) of
                    true -> I;
                    false -> Last
                end,
                xav_a64_csp_xb_step(al_at(V, I), Xb, nil)
            )
    end.

%% Slot count written by the header store `h` of the region of the push at `p`: the constant of `Rt2` of
%% `stp Rt1, Rt2, [x29, #-16]` or of `Rt` of `stur Rt, [x29, #-8]`; 0 for any other shape.
% local
% -spec xav_a64_csp_hdr_count(list(), integer(), integer()) -> integer().
xav_a64_csp_hdr_count(V, P, H) ->
    Ins = al_at(V, H),
    case ((al_car(Ins) =:= 'stp-off') andalso (xav_i3(Ins) =:= 29) andalso (xav_i4(Ins) =:= -2)) of
        true -> xav_a64_csp_const(V, al_wrap((P + 1)), H, xav_i2(Ins), -1);
        false -> case ((al_car(Ins) =:= 'stur-x') andalso (xav_i2(Ins) =:= 29) andalso (xav_i3(Ins) =:= -8)) of
            true -> xav_a64_csp_const(V, al_wrap((P + 1)), H, xav_i1(Ins), -1);
            false -> 0
        end
    end.

%% `(N . PEND)` of the first counted prologue region of v[i, n): the count its header writes and the index of its last
%% footprint store, or `(0 . -1)` when no frame-push region writes a count (frameless, uncounted, bare trap pads).
% local
% -spec xav_a64_csp_frame_from(list(), integer(), integer()) -> any().
xav_a64_csp_frame_from(V, I, N) ->
    P = xav_a64_csp_push(V, I, N),
    E = case (P < 0) of
        true -> -1;
        false -> xav_a64_csp_pro_end(V, P, al_wrap((P + 1)), N, nil)
    end,
    H = case (P < 0) of
        true -> -1;
        false -> xav_a64_csp_hdr(V, al_wrap((P + 1)), E, nil)
    end,
    Nn = case (H < 0) of
        true -> 0;
        false -> xav_a64_csp_hdr_count(V, P, H)
    end,
    case (P < 0) of
        true -> al_cons(0, -1);
        false -> case (Nn > 0) of
            true -> al_cons(Nn, xav_a64_csp_last_fp_store(V, al_wrap((P + 1)), E, Nn, H, nil));
            false -> xav_a64_csp_frame_from(V, al_wrap((P + 1)), N)
        end
    end.

%% `(N . PEND)` re-derived from the prologue regions of `v` (xav-a64-csp-frame-from).
% -spec xav_a64_csp_frame(list()) -> any().
xav_a64_csp_frame(V) ->
    xav_a64_csp_frame_from(V, 0, al_len(V)).

%% Prologue-region map of `v`: a vector holding, at every index inside a frame-push region, the index of its push
%% (-1 elsewhere).
% local
% -spec xav_a64_csp_pro_map(list(), integer(), integer(), list(), integer(), integer()) -> list().
xav_a64_csp_pro_map(V, I, N, Acc, P, Pe) ->
    case (I >= N) of
        true -> al_apply(vec, lists:reverse(Acc));
        false ->
            PushP = (al_at(V, I) =:= ['stp-pre', 29, 30, 31, -2]),
            P1 = case al_truthy(PushP) of
                true -> I;
                false -> P
            end,
            Pe1 = case al_truthy(PushP) of
                true -> xav_a64_csp_pro_end(V, I, al_wrap((I + 1)), N, nil);
                false -> case (I >= Pe) of
                    true -> -1;
                    false -> Pe
                end
            end,
            xav_a64_csp_pro_map(
                V,
                al_wrap((I + 1)),
                N,
                al_cons(case ((not al_truthy(PushP)) andalso (Pe1 >= 0) andalso (I < Pe1)) of
                    true -> P1;
                    false -> -1
                end, Acc),
                P1,
                Pe1
            )
    end.

%% True when GPR `r` holds `7` at index `i` (region from `p`) or is a root register `x19..x22`.
% local
% -spec xav_a64_csp_root_or_nil_p(list(), integer(), integer(), any()) -> boolean().
xav_a64_csp_root_or_nil_p(V, P, I, R) ->
    case al_truthy(fixnump(R)) of
        true ->
            (((R >= 19) andalso (R =< 22)) orelse (xav_a64_csp_const(V, al_wrap((P + 1)), I, R, -1) =:= 7));
        false -> nil
    end.

%% Diagnostic for a prologue-region store `ins` at `i` writing the count header (count `nn`, push at `p`), or nil:
%% `stp Rt1, Rt2, [x29, #-16]` with `Rt2` the count and `Rt1` nil or a root register, `stur Rt, [x29, #-8]` with the
%% count, or a zero count in an uncounted frame.
% local
% -spec xav_a64_csp_pro_hdr_err(list(), integer(), integer(), integer(), list()) -> string() | nil.
xav_a64_csp_pro_hdr_err(V, P, I, Nn, Ins) ->
    StpP = ((al_car(Ins) =:= 'stp-off') andalso (xav_i3(Ins) =:= 29) andalso (xav_i4(Ins) =:= -2)),
    SturP = ((al_car(Ins) =:= 'stur-x') andalso (xav_i2(Ins) =:= 29) andalso (xav_i3(Ins) =:= -8)),
    case (not (al_truthy(StpP) orelse al_truthy(SturP))) of
        true -> ("@" ++ al_str(I) ++ ": count header written by a store that is no counted header shape");
        false -> case (not (xav_a64_csp_hdr_count(V, P, I) =:= Nn)) of
            true -> ("@" ++ al_str(I) ++ ": prologue count header does not store the slot count " ++ al_str(Nn));
            false -> case (al_truthy(StpP) andalso
                (Nn > 0) andalso
                (not al_truthy(xav_a64_csp_root_or_nil_p(V, P, I, xav_i1(Ins))))) of
                true -> ("@" ++ al_str(I) ++ ": counted prologue stp slot 0 holds neither nil nor a root register");
                false -> nil
            end
        end
    end.

%% True when the word at x29 offset `w` lies in the GC slot footprint `[x29 - 8*(N+1), x29 - 8)`.
% local
% -spec xav_a64_csp_in_fp_p(integer(), integer()) -> boolean().
xav_a64_csp_in_fp_p(W, Nn) ->
    ((Nn > 0) andalso (W < -8) andalso (W >= al_wrap((-8 * al_wrap((Nn + 1)))))).

%% Diagnostic for one prologue-region store at `i` (fs its x29 span, count `nn`, push at `p`), or nil: a header store
%% must have a counted header shape (xav-a64-csp-pro-hdr-err); every GC slot word is written by an aligned 8-byte X
%% store of nil or a root register `x19..x22` (never a D register, a raw callee-saved `x23..x25` or `xzr`) or by a
%% nil Q vector.
% local
% -spec xav_a64_csp_pro_store_err(list(), integer(), integer(), integer(), any()) -> string() | nil.
xav_a64_csp_pro_store_err(V, P, I, Nn, Fs) ->
    Ins = al_at(V, I),
    Op = al_car(Ins),
    W0 = case (is_list(Fs) andalso Fs =/= []) of
        true -> al_car(Fs);
        false -> 0
    end,
    case (not ((is_list(Fs) andalso Fs =/= []) andalso
        (al_car(Fs) < 0) andalso
        (al_cdr(Fs) > al_wrap((-8 * al_wrap((Nn + 1))))))) of
        true -> nil;
        false -> case (al_cdr(Fs) > -8) of
            true -> xav_a64_csp_pro_hdr_err(V, P, I, Nn, Ins);
            false -> case (not ((al_wrap((0 - W0)) band 7) =:= 0)) of
                true -> ("@" ++ al_str(I) ++ ": prologue stores a misaligned word into a GC slot");
                false -> case al_truthy(case Op of
                    AlCase_1 when AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'str-x' -> xav_a64_csp_pro_word_ok_p(V, P, I, Nn, xav_i1(Ins), W0);
                    'stp-off' -> case al_truthy(xav_a64_csp_pro_word_ok_p(V, P, I, Nn, xav_i1(Ins), W0)) of
                        true ->
                            xav_a64_csp_pro_word_ok_p(V, P, I, Nn, xav_i2(Ins), al_wrap((W0 + 8)));
                        false -> nil
                    end;
                    AlCase_2 when AlCase_2 =:= 'stur-q'; AlCase_2 =:= 'str-q' -> true;
                    'stp-q-off' -> true;
                    _ -> nil
                end) of
                    true -> nil;
                    false -> ("@" ++ al_str(I) ++ ": prologue " ++ al_str(Op) ++ " writes a raw, FP or non-root word into the GC slot footprint")
                end
            end
        end
    end.

%% True when GPR `r` may source the prologue word at x29 offset `w`: any prologue source outside the GC footprint, nil or
%% a root register `x19..x22` inside it.
% local
% -spec xav_a64_csp_pro_word_ok_p(list(), integer(), integer(), integer(), any(), integer()) -> boolean().
xav_a64_csp_pro_word_ok_p(V, P, I, Nn, R, W) ->
    case (not al_truthy(xav_a64_csp_in_fp_p(W, Nn))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xav_a64_csp_root_or_nil_p(V, P, I, R)
    end.

%% Runtime routines the compiler lowers as non-safepoint `call.rt` (the verifier's copy of xa-be-a64-rt-nogc-p, its word
%% builtins and the portable FFI helpers).
% local
% -spec xav_a64_csp_rt_nogc_names() -> list().
xav_a64_csp_rt_nogc_names() ->
    [
        "rt_cmp",
        "rt_b_eq",
        "rt_b_lt",
        "rt_b_gt",
        "rt_b_le",
        "rt_b_ge",
        "rt_b_not",
        "rt_cmp_i",
        "rt_b_len",
        "rt_b_nth",
        "rt_b_fxor",
        "rt_b_null",
        "rt_b_vecp",
        "rt_b_mapp",
        "rt_b_pidp",
        "rt_b_f64p",
        "rt_b_fx_lt",
        "rt_b_fx_gt",
        "rt_b_fx_le",
        "rt_b_fx_ge",
        "rt_b_fx_eq",
        "rt_b_fxand",
        "rt_b_fxxor",
        "rt_b_fxshl",
        "rt_b_fxshr",
        "rt_b_pairp",
        "rt_b_equal",
        "rt_el_core",
        "rt_b_fx_add",
        "rt_b_fx_sub",
        "rt_b_fx_mul",
        "rt_b_fx_div",
        "rt_b_fx_mod",
        "rt_b_slicep",
        "rt_b_length",
        "rt_b_f64_lt",
        "rt_b_f64_gt",
        "rt_b_f64_eq",
        "rt_rem_slot",
        "rt_b_num_eq",
        "rt_f64_both",
        "rt_b_symbolp",
        "rt_b_stringp",
        "rt_b_numberp",
        "rt_b_futurep",
        "rt_b_u8_vecp",
        "rt_b_vec_len",
        "rt_b_map_len",
        "rt_slice_chk",
        "rt_b_map_has",
        "rt_b_map_get",
        "rt_f64_unbox",
        "rt_crc32c_hw",
        "rt_b_fx_sub_v",
        "rt_b_f64_vecp",
        "rt_b_i64_vecp",
        "rt_b_f32_vecp",
        "rt_b_i32_vecp",
        "rt_equal_bool",
        "rt_b_slice_eq",
        "rt_val_to_i64",
        "rt_ryu_ent_mv",
        "rt_ryu_format",
        "rt_err_u8_rng",
        "rt_err_i32_rng",
        "rt_b_functionp",
        "rt_b_slice_len",
        "rt_b_char_code",
        "rt_b_slice_ref",
        "rt_arena_enter",
        "rt_big_cmp_abs",
        "rt_b_u8_vec_len",
        "rt_b_u8_vec_ref",
        "rt_b_u8_vec_sum",
        "rt_str_range_eq",
        "rt_b_bytes_byte",
        "rt_b_unix_close",
        "rt_b_f64_vec_len",
        "rt_b_i64_vec_len",
        "rt_b_f32_vec_len",
        "rt_b_i32_vec_len",
        "rt_b_string_find",
        "rt_b_i32_vec_ref",
        "rt_b_u8_vec_find",
        "rt_b_map_get_raw",
        "rt_b_map_has_raw",
        "rt_arena_exit_mv",
        "rt_b_char_code_at",
        "rt_b_string_eq_at",
        "rt_b_bytes_u32_at",
        "rt_val_to_raw_i64",
        "rt_w1d_in_nursery",
        "rt_b_string_length",
        "rt_b_bytes_skip_ws",
        "rt_arena_unwind_to",
        "rt_b_recv_deadline",
        "rt_b_f64_vec_sum_u",
        "rt_b_f64_vec_dot_u",
        "rt_b_recv_stash_put",
        "rt_b_shm_ring_close",
        "rt_w1d_vec_writable",
        "rt_w1d_hash_seed",
        "rt_map_get_str_range",
        "rt_b_map_get_sym_raw",
        "rt_b_map_has_sym_raw",
        "rt_b_map_get_id_sub",
        "rt_b_map_get_str_sub",
        "rt_b_bytes_find_byte",
        "rt_b_recv_stash_take",
        "rt_b_shm_ring_attach",
        "rt_sha1_blocks_shani",
        "rt_sha256_blocks_shani",
        "rt_arena_unwind_to_depth",
        "rt_b_bytes_find_non_ascii",
        "rt_b_bytes_find_html_special",
        "rt_b_i64_popcnt",
        "rt_b_i64_ctz",
        "rt_b_i64_clz",
        "rt_b_bytes_u16_at",
        "rt_b_bytes_u56_at",
        "rt_b_bytes_u16be_at",
        "rt_b_bytes_u32be_at",
        "rt_b_u8_vec_u16_at",
        "rt_b_u8_vec_u32_at",
        "rt_b_u8_vec_u56_at",
        "rt_b_fxmulhi",
        "rt_b_i64_bit_raw",
        "rt_w1d_strbuf_writable",
        "rt_aead_hw_probe",
        "rt_w1d_val_to_low_u64",
        "rt_b_u64_add_carry",
        "rt_b_u64_sub_borrow",
        "rt_b_u64_eq",
        "rt_b_u64_lt",
        "rt_b_u64_le",
        "rt_b_u64_gt",
        "rt_b_u64_ge",
        "rt_aead_aes128_ecb_hw",
        "rt_aead_aes128_gcm_hw",
        "rt_aead_aes256_gcm_hw",
        "rt_aead_chacha20_avx2",
        "rt_aead_chacha20_avx512",
        "rt_aead_aes256_gcm_siv_hw",
        "rt_argon2_fill_block_avx512",
        "rt_argon2_fill_block_avx2",
        "rt_media_hw_probe",
        "rt_crc32_ieee_hw",
        "rt_adler32_hw",
        "rt_r4_byte_op_hw",
        "rt_r4_swizzle4_hw",
        "rt_r4_deinterleave_hw",
        "rt_r4_interleave_hw",
        "rt_r4_macc_u8_hw",
        "rt_r4_resample_h_hw",
        "rt_r4_resample_v16_hw",
        "rt_b_crc32_ieee_str",
        "rt_b_crc32_ieee_u8_vec",
        "rt_b_adler32_update",
        "rt_b_adler32_combine",
        "rt_ext_bytes_len",
        "rt_ext_bytes_u8_at",
        "rt_ext_bytes_u16_at",
        "rt_ext_bytes_u32_at",
        "rt_ext_bytes_eq",
        "rt_ext_bytes_eq_str_at",
        "rt_ext_bytes_cmp_str_range",
        "rt_ext_bytes_crc32c",
        "rt_ffi_find_json_special",
        "rt_ffi_skip_json_ws",
        "rt_ffi_span_eq",
        "rt_ffi_memeq",
        "rt_ffi_copy_at",
        "rt_ffi_memcpy",
        "rt_ffi_memset",
        "rt_ffi_read_u8",
        "rt_ffi_write_u8",
        "rt_ffi_read_i64_fx",
        "rt_ffi_read_i32",
        "rt_ffi_read_u32",
        "rt_ffi_write_i32",
        "rt_ffi_write_i64",
        "rt_ffi_write_f64",
        "rt_ffi_write_f32",
        "rt_ffi_read_u32_be",
        "rt_ffi_write_u32_be",
        "rt_ffi_write_u64_be",
        "rt_ffi_f64_dot_ptr_u",
        "rt_ffi_scan_copy_json_str",
        "rt_ffi_parse_i64_to",
        "rt_ffi_parse_f64_to",
        "rt_ffi_read_leb128_to",
        "rt_ffi_read_zigzag_to",
        "rt_ffi_read_zigzag_array",
        "rt_ffi_write_leb128",
        "rt_ffi_write_zigzag",
        "rt_ffi_write_zigzag_from",
        "rt_ffi_write_zigzag_array",
        "rt_ffi_write_bytes",
        "rt_ffi_write_i64_dec"
    ].

%% nogc runtime routines that are still no no-heap-regs callees (arena, variadic argv, GC metadata and the fixnum
%% helpers that may promote), the verifier's copy of xa-be-a64-rt-nhr-p's exclusions.
% local
% -spec xav_a64_csp_rt_nhr_excl_p(string()) -> boolean().
xav_a64_csp_rt_nhr_excl_p(C) ->
    case xav_str_starts_with_p(C, "rt_arena_") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            member(
                C,
                [
                    "rt_b_vec",
                    "rt_b_add",
                    "rt_b_sub",
                    "rt_b_mul",
                    "rt_b_list",
                    "rt_b_print",
                    "rt_b_apply",
                    "rt_b_error",
                    "rt_b_append",
                    "rt_b_funcall",
                    "rt_b_map_new",
                    "rt_b_fx_sub_v",
                    "rt_b_print_err",
                    "rt_b_string_append",
                    "rt_b_xa_jit_sandbox",
                    "rt_b_xa_jit_sandbox_stats",
                    "rt_b_xa_jit_sandbox_isolated",
                    "rt_rem_slot",
                    "rt_b_recv_stash_put",
                    "rt_ffi_memset",
                    "rt_fatal_str",
                    "rt_w1d_in_nursery",
                    "rt_w1d_vec_writable",
                    "rt_w1d_hash_seed",
                    "rt_w1d_strbuf_writable",
                    "rt_b_fx_add",
                    "rt_b_fx_sub",
                    "rt_b_fx_mul",
                    "rt_b_fx_div",
                    "rt_b_fx_mod"
                ]
            )
    end.

%% AIR-L `l.*` opcodes no no-heap-regs function may contain (allocation, polls, syscalls, barriers, heap and
%% thread-context registers, arenas).
% local
% -spec xav_a64_csp_nhr_l_bad_p(string()) -> boolean().
xav_a64_csp_nhr_l_bad_p(Op) ->
    case member(
        Op,
        [
            "l.alloc",
            "l.alloc.fill",
            "l.gc.poll",
            "l.sys",
            "l.store.wb",
            "l.fp.get",
            "l.hp.get",
            "l.hp.set",
            "l.hl.get",
            "l.hl.set",
            "l.tc.load",
            "l.tc.store"
        ]
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xav_str_starts_with_p(Op, "l.arena")
    end.

%% Callee name of a call's operands (`(sym NAME)`, a string or a symbol first operand), or "".
% local
% -spec xav_a64_csp_callee(any()) -> string().
xav_a64_csp_callee(Args) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> "";
        false ->
            A0 = al_car(Args),
            case ((is_list(A0) andalso A0 =/= []) andalso
                al_truthy(member(xav_a64_csp_head(A0), ["sym", "str"])) andalso
                al_pairp(al_cdr(A0))) of
                true -> xav_a64_csp_atom(al_nth(1, A0));
                false -> xav_a64_csp_atom(A0)
            end
    end.

%% No-heap-regs dependency state after one call (the verifier's copy of xa-be-a64-nhr-call-deps): `deps` (t: none yet,
%% a list: module callees) or nil when the call is not provably heap-register free.
% local
% -spec xav_a64_csp_nhr_call(string(), any(), any(), any(), map()) -> any().
xav_a64_csp_nhr_call(Op, Args, Cls, Deps, Nogc) ->
    C = xav_a64_csp_callee(Args),
    case ((C =:= "") orelse al_truthy(xav_air_clauses_has_attr_p(Cls, "safepoint"))) of
        true -> nil;
        false -> case al_truthy(member(Op, ["call", "call.u", "tailcall", "tailcall.u"])) of
            true -> al_cons(C, case (Deps =:= true) of
    true -> nil;
    false -> Deps
end);
            false -> case (maps:is_key(C, Nogc) andalso (not al_truthy(xav_a64_csp_rt_nhr_excl_p(C)))) of
                true -> Deps;
                false -> nil
            end
        end
    end.

%% Dependency state of one parsed instruction `pi` = `(dsts op args clauses)`.
% local
% -spec xav_a64_csp_nhr_inst(list(), any(), map()) -> any().
xav_a64_csp_nhr_inst(Pi, Deps, Nogc) ->
    Op = al_nth(1, Pi),
    case (Deps =:= nil orelse Deps =:= []) of
        true -> nil;
        false -> case (al_truthy(member(Op, ["call", "call.u", "tailcall", "tailcall.u"])) orelse
            (Op =:= "call.rt") orelse
            (Op =:= "tailcall.rt")) of
            true -> xav_a64_csp_nhr_call(Op, al_nth(2, Pi), al_nth(3, Pi), Deps, Nogc);
            false -> case ((Op =:= "h.const") orelse
                (Op =:= "h.refine") orelse
                al_truthy(xav_str_starts_with_p(Op, "v."))) of
                true -> Deps;
                false -> case (al_truthy(xav_str_starts_with_p(Op, "l.")) andalso
                    (not al_truthy(xav_a64_csp_nhr_l_bad_p(Op)))) of
                    true -> Deps;
                    false -> case al_truthy(member(Op, ["ret", "jump", "br", "switch", "unreachable"])) of
                        true -> Deps;
                        false -> case ((Op =:= "trap") andalso (not (xav_a64_csp_callee(al_nth(2, Pi)) =:= "user"))) of
                            true -> Deps;
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% No-heap-regs dependency state of the parsed AIR function model `af` (xav-a64-csp-air-fn).
% local
% -spec xav_a64_csp_nhr_fn_deps(list(), map()) -> any().
xav_a64_csp_nhr_fn_deps(Af, Nogc) ->
    case al_truthy(al_at(Af, 9)) of
        true -> nil;
        false ->
            xav_list_fold(
                fun(Deps, B) -> xav_a64_csp_nhr_inst(
                        al_at(B, 4),
                        xav_list_fold(fun(D, Pi) -> xav_a64_csp_nhr_inst(Pi, D, Nogc) end, Deps, al_at(B, 3)),
                        Nogc
                    ) end,
                true,
                al_at(Af, 1)
            )
    end.

%% Greatest no-heap-regs fixpoint over `cands` (name -> deps): drop every candidate with a callee outside the set.
% local
% -spec xav_a64_csp_nhr_fix(map()) -> map().
xav_a64_csp_nhr_fix(Cands) ->
    Next = al_map_fold(fun(Acc, K, Deps) -> case ((is_list(Deps) andalso Deps =/= []) andalso
        (not al_truthy(xav_list_fold(
            fun(Ok, C) -> case al_truthy(Ok) of true -> maps:is_key(C, Cands); false -> nil end end,
            true,
            Deps
        )))) of
        true -> Acc;
        false -> al_put(Acc, K, Deps)
    end end, #{}, Cands),
    case (al_len(Next) =:= al_len(Cands)) of
        true -> Cands;
        false -> xav_a64_csp_nhr_fix(Next)
    end.

%% Prepared module of a dump for the csp shard: `(vec 'csp-prep lmod fns nhr legacy-p labels nogc)` with `fns` the parsed
%% AIR function models by name, `nhr` the no-heap-regs function set, `labels` AIR name -> entry label from the entries'
%% `(imap (fn NAME))` claims. A nil `lmod` prepares an AIR-free dump.
% -spec xav_a64_csp_prep(any(), any(), list()) -> list().
xav_a64_csp_prep(Lmod, MirFns, RtTbls) ->
    Nogc = xav_list_fold(fun(M, S) -> al_put(M, S, true) end, #{}, xav_a64_csp_rt_nogc_names()),
    Items = case ((is_list(Lmod) andalso Lmod =/= []) andalso al_pairp(al_cdr(Lmod))) of
        true -> al_cdr(al_cdr(Lmod));
        false -> nil
    end,
    Fns = xav_list_fold(
        fun(M_1, It) -> case ((is_list(It) andalso It =/= []) andalso
                (xav_a64_csp_head(It) =:= "func") andalso
                (xav_list_len(It) >= 6)) of
                true ->
                    Af = xav_a64_csp_air_fn(It),
                    case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
                        true -> al_put(M_1, al_at(Af, 0), Af);
                        false -> M_1
                    end;
                false -> M_1
            end end,
        #{},
        case (xav_list_len(Items) >= 0) of
            true -> Items;
            false -> nil
        end
    ),
    Cands = al_map_fold(fun(M_2, K, Af_1) -> D = xav_a64_csp_nhr_fn_deps(Af_1, Nogc),
    case (D =:= nil orelse D =:= []) of
        true -> M_2;
        false -> al_put(M_2, K, D)
    end end, #{}, Fns),
    al_vec([
        'csp-prep',
        Lmod,
        Fns,
        xav_a64_csp_nhr_fix(Cands),
        xav_a64_csp_legacy_p(RtTbls),
        xav_a64_csp_labels(MirFns, #{}),
        Nogc
    ]).

%% Like xav-a64-csp-prep, recording whether `form` uses a historical `-v1` root under `--legacy-dump`.
% -spec xav_a64_csp_prep_form(any(), any(), any(), list()) -> list().
xav_a64_csp_prep_form(Form, Lmod, MirFns, RtTbls) ->
    P = xav_a64_csp_prep(Lmod, MirFns, RtTbls),
    al_put(P, 4, case al_truthy(al_at(P, 4)) of
    true ->
        (al_nth(1, xav_mir_dump_root_of(Form, "a64")) =:= 1);
    false -> nil
end).

%% `rt-tbls` for `--strict-binding`, kept for command-line compatibility: every binding inconsistency is fatal by default.
% -spec xav_a64_csp_strict_tbls(list()) -> list().
xav_a64_csp_strict_tbls(RtTbls) ->
    RtTbls.

%% AIR name -> entry label map of the entries `fents` (their `(imap (fn NAME) ...)` claims).
% local
% -spec xav_a64_csp_labels(any(), map()) -> map().
xav_a64_csp_labels(Fents, M) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> M;
        false ->
            Fe = al_car(Fents),
            Sec = case ((is_list(Fe) andalso Fe =/= []) andalso
                (xav_list_len(Fe) =:= 7) andalso
                al_pairp(al_nth(6, Fe))) of
                true -> xav_a64_csp_find_sec(al_cdr(al_cdr(al_nth(6, Fe))), nil);
                false -> nil
            end,
            Im = case ((is_list(Sec) andalso Sec =/= []) andalso (xav_list_len(Sec) >= 4)) of
                true -> al_nth(3, Sec);
                false -> nil
            end,
            Fnf = case ((is_list(Im) andalso Im =/= []) andalso al_pairp(al_cdr(Im))) of
                true -> al_nth(1, Im);
                false -> nil
            end,
            xav_a64_csp_labels(
                al_cdr(Fents),
                case ((is_list(Fnf) andalso Fnf =/= []) andalso
                    (xav_a64_csp_head(Fnf) =:= "fn") andalso
                    al_pairp(al_cdr(Fnf)) andalso
                    is_list(al_nth(0, Fe))) of
                    true -> al_put(M, xav_a64_csp_atom(al_nth(1, Fnf)), al_nth(0, Fe));
                    false -> M
                end
            )
    end.

%% The raw AIR-L module behind a prepared module (or `x` itself), for shards that read the dump's own AIR-L.
% -spec xav_a64_csp_raw_lmod(any()) -> any().
xav_a64_csp_raw_lmod(X) ->
    case ((is_tuple(X) andalso element(1, X) =:= al_vec) andalso
        (al_len(X) > 1) andalso
        (al_at(X, 0) =:= 'csp-prep')) of
        true -> al_at(X, 1);
        false -> X
    end.

%% `rt-tbls` marked to accept historical `-v1` dump roots (`--legacy-dump`).
% -spec xav_a64_csp_legacy_tbls(list()) -> list().
xav_a64_csp_legacy_tbls(RtTbls) ->
    (RtTbls ++ ['legacy-dump']).

%% True when `rt-tbls` carries the `--legacy-dump` mark.
% -spec xav_a64_csp_legacy_p(list()) -> boolean().
xav_a64_csp_legacy_p(RtTbls) ->
    xav_list_fold(
        fun(Acc, X) -> case Acc of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (X =:= 'legacy-dump')
            end end,
        nil,
        RtTbls
    ).

%% Raw `(attrs ...)` clause list of a raw block form (its 4th element when it is an attrs form), else nil.
% local
% -spec xav_a64_csp_battrs(any()) -> any().
xav_a64_csp_battrs(Bf) ->
    B0 = xav_a64_csp_drop(Bf, 3),
    case ((is_list(B0) andalso B0 =/= []) andalso
        al_pairp(al_car(B0)) andalso
        (xav_a64_csp_head(al_car(B0)) =:= "attrs")) of
        true -> al_cdr(al_car(B0));
        false -> nil
    end.

%% Parsed model of a `(func NAME PARAMS -> RETS [attrs] blocks...)` form, or a diagnostic string:
%% `(vec name blocks b2i val-ty fparams fattrs nblk succs fn-ok handler-p bvec fix-names)` with each block
%% `(vec bid bname bparams insts term battrs insts-vec cold-p)` (instructions parsed `(dsts op args clauses)`).
% -spec xav_a64_csp_air_fn(any()) -> any().
xav_a64_csp_air_fn(Form) ->
    Name = xav_a64_csp_atom(al_nth(1, Form)),
    Body0 = xav_a64_csp_drop(Form, 5),
    HasA = ((is_list(Body0) andalso Body0 =/= []) andalso
        al_pairp(al_car(Body0)) andalso
        (xav_a64_csp_head(al_car(Body0)) =:= "attrs")),
    Bforms = case al_truthy(HasA) of
        true -> al_cdr(Body0);
        false -> Body0
    end,
    {values, OkP, Fparams, ErrP} = case al_null(al_nth(2, Form)) of
        true -> {values, true, nil, nil};
        false -> xav_air_parse_params_loop(al_nth(2, Form), nil)
    end,
    {values, OkB, Blks, B2i, B2a, B2h, ErrB} = case al_truthy(OkP) of
        true -> xav_air_parse_blocks_loop(Bforms, 0, nil, #{}, #{}, #{}, Name);
        false -> {values, nil, nil, nil, nil, nil, ErrP}
    end,
    case (not al_truthy(OkB)) of
        true -> ("unparsable AIR-L function " ++ Name ++ ": " ++ al_str(ErrB));
        false ->
            xav_a64_csp_air_fn_mk(
                Name,
                Blks,
                Bforms,
                B2i,
                Fparams,
                case al_truthy(HasA) of
                    true -> al_cdr(al_car(Body0));
                    false -> nil
                end,
                xav_a64_csp_fix_names(Form, #{})
            )
    end.

%% Set of the value names form `x` (a raw AIR-L function) declares fixnums: a parameter `(NAME val (... fix ...))` and the
%% single destination of an instruction carrying `(facts ... fix ...)` (the facts the register allocator keeps a value
%% out of the roots by: a fixnum is no heap pointer).
% local
% -spec xav_a64_csp_fix_names(any(), map()) -> map().
xav_a64_csp_fix_names(X, M) ->
    case (not (is_list(X) andalso X =/= [])) of
        true -> M;
        false -> case ((xav_list_len(X) =:= 3) andalso
            (is_atom(al_nth(0, X)) orelse is_list(al_nth(0, X))) andalso
            (xav_a64_csp_atom(al_nth(1, X)) =:= "val") andalso
            al_pairp(al_nth(2, X)) andalso
            al_truthy(xav_list_fold(
                fun(A, F) -> case A of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            (xav_a64_csp_atom(F) =:= "fix")
                    end end,
                nil,
                al_nth(2, X)
            ))) of
            true -> al_put(M, xav_a64_csp_atom(al_nth(0, X)), true);
            false -> case ((xav_a64_csp_head(X) =:= "=") andalso
                al_pairp(al_cdr(X)) andalso
                al_pairp(al_nth(1, X)) andalso
                (xav_list_len(al_nth(1, X)) =:= 2) andalso
                al_truthy(xav_list_fold(
                    fun(Acc, C) -> case Acc of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                case (is_list(C) andalso C =/= []) of
                                    true ->
                                        case (xav_a64_csp_head(C) =:= "facts") of
                                            true ->
                                                xav_list_fold(
                                                    fun(A_1, F_1) -> case A_1 of
                                                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                            _ ->
                                                                (xav_a64_csp_atom(F_1) =:= "fix")
                                                        end end,
                                                    nil,
                                                    al_cdr(C)
                                                );
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                        end end,
                    nil,
                    xav_a64_csp_drop(X, 3)
                ))) of
                true -> al_put(M, xav_a64_csp_atom(al_nth(0, al_nth(1, X))), true);
                false -> xav_list_fold(fun(Acc_1, Y) -> xav_a64_csp_fix_names(Y, Acc_1) end, M, X)
            end
        end
    end.

%% Assemble the model of xav-a64-csp-air-fn from its parsed blocks.
% local
% -spec xav_a64_csp_air_fn_mk(string(), list(), list(), map(), list(), any(), map()) -> list().
xav_a64_csp_air_fn_mk(Name, Blks, Bforms, B2i, Fparams, Fattrs, Fixm) ->
    Bl = xav_a64_csp_blk_models(Blks, Bforms, nil),
    Vt = xav_list_fold(
        fun(M, B) -> xav_a64_csp_blk_types(B, M) end,
        xav_list_fold(fun(M_1, P) -> al_put(M_1, al_car(P), al_cdr(P)) end, #{}, Fparams),
        Bl
    ),
    Hp = xav_list_fold(
        fun(Acc, B_1) -> case Acc of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xav_air_list_has_id_p(al_at(B_1, 5), "handler")
            end end,
        nil,
        Bl
    ),
    Bad = xav_list_fold(
        fun(Acc_1, B_2) -> case Acc_1 of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xav_list_fold(
                        fun(A, Pi) -> case A of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    member(al_nth(1, Pi), ["h.catch.enter", "h.arena.enter", "h.arena.exit"])
                            end end,
                        nil,
                        al_at(B_2, 3)
                    )
            end end,
        nil,
        Bl
    ),
    Ok = ((not al_truthy(Hp)) andalso
        (not al_truthy(Bad)) andalso
        (not al_truthy(xav_air_list_has_id_p(Fattrs, "isr"))) andalso
        (not al_truthy(xav_air_list_has_id_p(Fattrs, "acr-preempt")))),
    al_vec([
        Name,
        Bl,
        B2i,
        Vt,
        Fparams,
        Fattrs,
        xav_list_len(Bl),
        xav_a64_csp_succs(Bl, B2i),
        Ok,
        Hp,
        al_apply(vec, Bl),
        Fixm
    ]).

%% Block models of the parsed blocks `blks` with their raw forms `bfs`, on `acc`.
% local
% -spec xav_a64_csp_blk_models(list(), list(), list()) -> list().
xav_a64_csp_blk_models(Blks, Bfs, Acc) ->
    case ((Blks =:= nil orelse Blks =:= []) orelse (not (is_list(Bfs) andalso Bfs =/= []))) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Blks),
            Ba = xav_a64_csp_battrs(al_car(Bfs)),
            xav_a64_csp_blk_models(
                al_cdr(Blks),
                al_cdr(Bfs),
                al_cons(al_vec([
                    al_nth(0, B),
                    al_nth(1, B),
                    al_nth(2, B),
                    al_nth(3, B),
                    al_nth(4, B),
                    Ba,
                    al_apply(vec, al_nth(3, B)),
                    xav_air_list_has_id_p(Ba, "cold")
                ]), Acc)
            )
    end.

%% `val-ty` extended with the types of block model `b`'s parameters and destinations.
% local
% -spec xav_a64_csp_blk_types(list(), map()) -> map().
xav_a64_csp_blk_types(B, M) ->
    xav_list_fold(
        fun(Acc, Pi) -> xav_list_fold(fun(A, D) -> al_put(A, al_car(D), al_cdr(D)) end, Acc, al_nth(0, Pi)) end,
        xav_list_fold(fun(Acc_1, P) -> al_put(Acc_1, al_car(P), al_cdr(P)) end, M, al_at(B, 2)),
        al_at(B, 3)
    ).

%% Successor vector of the block models `bl`: per block the `(target-bid . args)` edges of its terminator and of the
%% `(blk ...)` operands of its instructions.
% local
% -spec xav_a64_csp_succs(list(), map()) -> list().
xav_a64_csp_succs(Bl, B2i) ->
    al_apply(vec, xav_a64_csp_rev_fold(
    fun(Acc, B) -> {values, Ok, Tg, Vs, Er} = xav_air_term_info(al_at(B, 4)),
        Edges = (case al_truthy(Ok) of
        true -> Tg;
        false -> nil
    end ++ xav_list_fold(
        fun(A, Pi) -> (A ++ xav_air_collect_blk_opnds_loop(al_nth(2, Pi), nil)) end,
        nil,
        al_at(B, 3)
    )),
        al_cons(lists:reverse(xav_list_fold(
        fun(A_1, E) -> case maps:is_key(al_car(E), B2i) of
                true -> al_cons(al_cons(maps:get(al_car(E), B2i, nil), al_cdr(E)), A_1);
                false -> A_1
            end end,
        nil,
        Edges
    )), Acc) end,
    nil,
    Bl
)).

%% Value names an instruction or terminator `pi` reads (its operands, edge arguments included).
% local
% -spec xav_a64_csp_uses(list(), boolean()) -> list().
xav_a64_csp_uses(Pi, TermP) ->
    case al_truthy(TermP) of
        true ->
            {values, Ok, Tg, Vs, Er} = xav_air_term_info(Pi),
            case al_truthy(Ok) of
                true -> Vs;
                false -> xav_air_opnds_vars_loop(al_nth(2, Pi), nil)
            end;
        false -> xav_air_opnds_vars_loop(al_nth(2, Pi), nil)
    end.

%% `fold` of `f` over `xs` consing onto a list, reversed at the end (linear in the length of `xs`).
% local
% -spec xav_a64_csp_rev_fold(any(), list(), list()) -> list().
xav_a64_csp_rev_fold(F, Acc, Xs) ->
    lists:reverse(xav_list_fold(F, Acc, Xs)).

%% Live-in sets (vector of maps) of the AIR blocks of `af`, each block's live parameters included: backward SSA
%% liveness to a fixpoint (an edge argument is a use of the predecessor's terminator when its target parameter is live,
%% block parameters are definitions of the successor). The sweeps keep the sets in a `bid -> set` map, so one sweep is
%% linear in the function size.
% local
% -spec xav_a64_csp_live_in(list()) -> list().
xav_a64_csp_live_in(Af) ->
    M = xav_a64_csp_live_iter(Af, #{}, 0),
    al_apply(vec, xav_a64_csp_map_list(M, al_wrap((al_at(Af, 6) - 1)), #{}, nil)).

%% Values of map `m` at keys 0 .. `i` in order (`dflt` for an absent key), onto `acc`.
% local
% -spec xav_a64_csp_map_list(map(), integer(), any(), list()) -> list().
xav_a64_csp_map_list(M, I, Dflt, Acc) ->
    case (I < 0) of
        true -> Acc;
        false -> xav_a64_csp_map_list(M, al_wrap((I - 1)), Dflt, al_cons(al_map_get_or(M, I, Dflt), Acc))
    end.

%% One backward sweep of xav-a64-csp-live-in, repeated until no set grows (bounded by the block count plus 2).
% local
% -spec xav_a64_csp_live_iter(list(), map(), integer()) -> map().
xav_a64_csp_live_iter(Af, Li, It) ->
    Nl = xav_a64_csp_live_sweep(Af, Li, al_wrap((al_at(Af, 6) - 1))),
    case ((It > al_wrap((al_at(Af, 6) + 2))) orelse
        al_truthy(xav_a64_csp_live_same_p(Nl, Li, al_wrap((al_at(Af, 6) - 1))))) of
        true -> Nl;
        false -> xav_a64_csp_live_iter(Af, Nl, al_wrap((It + 1)))
    end.

%% True when the live-in maps `a` and `b` hold sets of equal sizes for blocks `i` down to 0 (sets only grow).
% local
% -spec xav_a64_csp_live_same_p(map(), map(), integer()) -> boolean().
xav_a64_csp_live_same_p(A, B, I) ->
    case (I < 0) of
        true -> true;
        false -> case (not (al_len(al_map_get_or(A, I, #{})) =:= al_len(al_map_get_or(B, I, #{})))) of
            true -> nil;
            false -> xav_a64_csp_live_same_p(A, B, al_wrap((I - 1)))
        end
    end.

%% Backward sweep over blocks `i` down to 0 updating their live-in sets.
% local
% -spec xav_a64_csp_live_sweep(list(), map(), integer()) -> map().
xav_a64_csp_live_sweep(Af, Li, I) ->
    case (I < 0) of
        true -> Li;
        false -> xav_a64_csp_live_sweep(Af, al_put(Li, I, xav_a64_csp_live_entry(Af, Li, I)), al_wrap((I - 1)))
    end.

%% Values live at the entry of block `bid`, its live parameters included.
% local
% -spec xav_a64_csp_live_entry(list(), any(), integer()) -> map().
xav_a64_csp_live_entry(Af, Li, Bid) ->
    Iv = al_at(al_at(al_at(Af, 10), Bid), 6),
    xav_a64_csp_live_back(Iv, al_wrap((al_len(Iv) - 1)), -1, xav_a64_csp_live_term(Af, Li, Bid)).

%% Values live just before the terminator of block `bid`: its live-out set and the terminator's reads.
% local
% -spec xav_a64_csp_live_term(list(), any(), integer()) -> map().
xav_a64_csp_live_term(Af, Li, Bid) ->
    xav_list_fold(
        fun(M, U) -> al_put(M, U, true) end,
        xav_a64_csp_live_out(Af, Li, Bid),
        xav_a64_csp_term_uses(Af, Li, al_at(al_at(al_at(Af, 10), Bid), 4))
    ).

%% Value names terminator `term` reads under the live-in sets `li`: its operands outside its edges and every edge
%% argument whose target parameter is live (an argument of a dead parameter is no use, the register allocator drops it).
% local
% -spec xav_a64_csp_term_uses(list(), any(), list()) -> list().
xav_a64_csp_term_uses(Af, Li, Term) ->
    {values, Ok, Tg, Vs, Er} = xav_air_term_info(Term),
    case (not al_truthy(Ok)) of
        true -> xav_air_opnds_vars_loop(al_nth(2, Term), nil);
        false ->
            xav_list_fold(
                fun(Acc, E) -> Sb = al_map_get_or(al_at(Af, 2), al_car(E), -1),
                    Ps = case (Sb >= 0) of
                        true -> al_at(al_at(al_at(Af, 10), Sb), 2);
                        false -> nil
                    end,
                    Lv = case (Sb >= 0) of
                        true -> xav_a64_csp_li_at(Li, Sb);
                        false -> #{}
                    end,
                    xav_a64_csp_edge_uses(al_cdr(E), Ps, Lv, (Sb < 0), Acc) end,
                xav_list_fold(
                    fun(Acc_1, E_1) -> xav_a64_csp_msub(Acc_1, xav_air_opnds_vars_loop(al_cdr(E_1), nil)) end,
                    Vs,
                    Tg
                ),
                Tg
            )
    end.

%% `acc` with the variables of the edge arguments `as` whose parameter of `ps` is live in `lv` (all when `all-p`).
% local
% -spec xav_a64_csp_edge_uses(any(), list(), map(), boolean(), list()) -> list().
xav_a64_csp_edge_uses(As, Ps, Lv, AllP, Acc) ->
    case (not (is_list(As) andalso As =/= [])) of
        true -> Acc;
        false ->
            xav_a64_csp_edge_uses(
                al_cdr(As),
                case (is_list(Ps) andalso Ps =/= []) of
                    true -> al_cdr(Ps);
                    false -> nil
                end,
                Lv,
                AllP,
                case (al_truthy(AllP) orelse
                    (not (is_list(Ps) andalso Ps =/= [])) orelse
                    maps:is_key(al_car(al_car(Ps)), Lv)) of
                    true -> (xav_air_opnd_vars(al_car(As), nil) ++ Acc);
                    false -> Acc
                end
            )
    end.

%% `xs` without one occurrence of each element of `ys`.
% local
% -spec xav_a64_csp_msub(list(), list()) -> list().
xav_a64_csp_msub(Xs, Ys) ->
    case (Ys =:= nil orelse Ys =:= []) of
        true -> Xs;
        false -> xav_a64_csp_msub(xav_a64_csp_del1(Xs, al_car(Ys)), al_cdr(Ys))
    end.

%% `xs` without its first occurrence of `y`.
% local
% -spec xav_a64_csp_del1(list(), any()) -> list().
xav_a64_csp_del1(Xs, Y) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= Y) of
            true -> al_cdr(Xs);
            false -> al_cons(al_car(Xs), xav_a64_csp_del1(al_cdr(Xs), Y))
        end
    end.

%% Live-in set of block `i` from the live-in sets `li` (the final vector, or the sweep's map).
% local
% -spec xav_a64_csp_li_at(any(), integer()) -> map().
xav_a64_csp_li_at(Li, I) ->
    case (is_tuple(Li) andalso element(1, Li) =:= al_vec) of
        true -> al_at(Li, I);
        false -> al_map_get_or(Li, I, #{})
    end.

%% Live-out set of block `bid`: the union of its successors' live-in sets without their parameters.
% local
% -spec xav_a64_csp_live_out(list(), any(), integer()) -> map().
xav_a64_csp_live_out(Af, Li, Bid) ->
    xav_list_fold(
        fun(M, E) -> Ps = al_at(al_at(al_at(Af, 10), al_car(E)), 2),
            al_map_fold(fun(A, K, V) -> case al_truthy(xav_a64_csp_alist(K, Ps)) of
                true -> A;
                false -> al_put(A, K, true)
            end end, M, xav_a64_csp_li_at(Li, al_car(E))) end,
        #{},
        al_at(al_at(Af, 7), Bid)
    ).

%% Values live just after instruction `idx` of block `bid` (-1: the block entry, block parameters removed).
% local
% -spec xav_a64_csp_live_before(list(), any(), integer(), integer()) -> map().
xav_a64_csp_live_before(Af, Li, Bid, Idx) ->
    B = al_at(al_at(Af, 10), Bid),
    Iv = al_at(B, 6),
    L0 = xav_a64_csp_live_term(Af, Li, Bid),
    L1 = xav_a64_csp_live_back(Iv, al_wrap((al_len(Iv) - 1)), Idx, L0),
    case (Idx < 0) of
        true -> xav_list_fold(fun(M, P) -> maps:remove(al_car(P), M) end, L1, al_at(B, 2));
        false -> L1
    end.

%% Backward liveness over instructions iv[k] down to (excluding) `stop`.
% local
% -spec xav_a64_csp_live_back(list(), integer(), integer(), map()) -> map().
xav_a64_csp_live_back(Iv, K, Stop, Live) ->
    case (K =< Stop) of
        true -> Live;
        false ->
            Pi = al_at(Iv, K),
            L1 = xav_list_fold(fun(M, D) -> maps:remove(al_car(D), M) end, Live, al_nth(0, Pi)),
            xav_a64_csp_live_back(
                Iv,
                al_wrap((K - 1)),
                Stop,
                xav_list_fold(fun(M_1, U) -> al_put(M_1, U, true) end, L1, xav_a64_csp_uses(Pi, nil))
            )
    end.

%% `L(c)`: names of the values live across instruction `idx` of block `bid` (live after it, its own results removed).
% -spec xav_a64_csp_live_across(list(), list(), integer(), integer()) -> list().
xav_a64_csp_live_across(Af, Li, Bid, Idx) ->
    case ((Bid < 0) orelse (Idx < 0) orelse (Idx >= al_len(al_at(al_at(al_at(Af, 10), Bid), 6)))) of
        true -> nil;
        false -> xav_a64_csp_live_across_ins(Af, Li, Bid, Idx)
    end.

%% xav-a64-csp-live-across of an instruction (not a terminator) position.
% local
% -spec xav_a64_csp_live_across_ins(list(), list(), integer(), integer()) -> list().
xav_a64_csp_live_across_ins(Af, Li, Bid, Idx) ->
    B = al_at(al_at(Af, 10), Bid),
    Pi = al_at(al_at(B, 6), Idx),
    L = xav_list_fold(
        fun(M, D) -> maps:remove(al_car(D), M) end,
        xav_a64_csp_live_before(Af, Li, Bid, Idx),
        al_nth(0, Pi)
    ),
    maps:keys(L).

%% Parsed AIR instruction `idx` of block `bid` (the terminator when `idx` is the instruction count), or nil.
% local
% -spec xav_a64_csp_air_ins(list(), integer(), integer()) -> any().
xav_a64_csp_air_ins(Af, Bid, Idx) ->
    case ((Bid < 0) orelse (Bid >= al_at(Af, 6))) of
        true -> nil;
        false ->
            B = al_at(al_at(Af, 10), Bid),
            case (Idx < 0) of
                true -> nil;
                false -> case (Idx < al_len(al_at(B, 6))) of
                    true -> al_at(al_at(B, 6), Idx);
                    false -> case (Idx =:= al_len(al_at(B, 6))) of
                        true -> al_at(B, 4);
                        false -> nil
                    end
                end
            end
    end.

%% True for the AIR call opcodes with a machine call per lowering path.
% local
% -spec xav_a64_csp_call_op_p(any()) -> boolean().
xav_a64_csp_call_op_p(Op) ->
    member(Op, ["call", "call.u", "call.rt", "call.clo", "call.ext", "call.ext.raw"]).

%% Recomputed safepoint bit of AIR call `pi` (the verifier's copy of the MIR rules): `call.ext*` none; `call.rt` none
%% for a nogc routine or a pure `(nogc ...)` attribute without `safepoint`; `call` / `call.u` none for a no-heap-regs
%% callee without `safepoint`; every other call one.
% -spec xav_a64_csp_air_sp(list(), list()) -> integer().
xav_a64_csp_air_sp(Prep, Pi) ->
    Op = al_nth(1, Pi),
    C = xav_a64_csp_callee(al_nth(2, Pi)),
    SpAttr = xav_air_clauses_has_attr_p(al_nth(3, Pi), "safepoint"),
    case al_truthy(member(Op, ["call.ext", "call.ext.raw"])) of
        true -> 0;
        false -> case (Op =:= "call.rt") of
            true -> case ((not al_truthy(SpAttr)) andalso
                (maps:is_key(C, al_at(Prep, 6)) orelse al_truthy(xav_a64_csp_pure_nogc_p(al_nth(3, Pi))))) of
                true -> 0;
                false -> 1
            end;
            false -> case al_truthy(member(Op, ["call", "call.u"])) of
                true -> case ((not al_truthy(SpAttr)) andalso maps:is_key(C, al_at(Prep, 3))) of
                    true -> 0;
                    false -> 1
                end;
                false -> 1
            end
        end
    end.

%% True when the instruction clauses `cls` carry a non-empty `(attr nogc ...)` whose effect masks clear alloc, move
%% and hp (bits 4, 8 and 16, as xa-air-v-attr-eff-mask reads them).
% local
% -spec xav_a64_csp_pure_nogc_p(any()) -> boolean().
xav_a64_csp_pure_nogc_p(Cls) ->
    Ng = xav_list_fold(
        fun(Acc, C) -> case ((Acc =:= nil orelse Acc =:= []) andalso
                (is_list(C) andalso C =/= []) andalso
                (xav_a64_csp_head(C) =:= "attr") andalso
                al_pairp(al_cdr(C)) andalso
                (xav_a64_csp_atom(al_nth(1, C)) =:= "nogc") andalso
                al_pairp(al_cdr(al_cdr(C)))) of
                true -> al_cdr(al_cdr(C));
                false -> Acc
            end end,
        nil,
        case (is_list(Cls) andalso Cls =/= []) of
            true -> Cls;
            false -> nil
        end
    ),
    ((is_list(Ng) andalso Ng =/= []) andalso
        (not al_null(al_car(Ng))) andalso
        ((xav_a64_csp_eff_mask(Cls, 0) band 28) =:= 0)).

%% Union of the numeric effect masks of an attribute list: `(eff N)` / `(effects N)` and `(attr eff N)` clauses.
% local
% -spec xav_a64_csp_eff_mask(any(), integer()) -> integer().
xav_a64_csp_eff_mask(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false -> case al_truthy(begin
            C = al_car(Xs),
            case (is_list(C) andalso C =/= []) of
                true ->
                    case al_truthy(member(xav_a64_csp_head(C), ["eff", "effects"])) of
                        true ->
                            case al_pairp(al_cdr(C)) of true -> fixnump(al_nth(1, C)); false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> xav_a64_csp_eff_mask(al_cdr(Xs), (Acc bor al_nth(1, al_car(Xs))));
            false -> case al_truthy(begin
                C_1 = al_car(Xs),
                case (is_list(C_1) andalso C_1 =/= []) of
                    true ->
                        case (xav_a64_csp_head(C_1) =:= "attr") of
                            true ->
                                case (xav_list_len(C_1) =:= 3) of
                                    true ->
                                        case al_truthy(member(xav_a64_csp_atom(al_nth(1, C_1)), ["eff", "effects"])) of
                                            true ->
                                                fixnump(al_nth(2, C_1));
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end) of
                true -> xav_a64_csp_eff_mask(al_cdr(Xs), (Acc bor al_nth(2, al_car(Xs))));
                false -> xav_a64_csp_eff_mask(al_cdr(Xs), Acc)
            end
        end
    end.

%% True when AIR instruction `(bid, idx)` of `af` is an eligible A1 cold safepoint call: `call`, `call.u` or `call.rt`
%% with a recomputed safepoint, in a cold block of a function without handler, catch or arena region (or `isr` /
%% `acr-preempt` attribute).
% -spec xav_a64_csp_eligible_p(list(), list(), integer(), integer()) -> boolean().
xav_a64_csp_eligible_p(Prep, Af, Bid, Idx) ->
    Pi = xav_a64_csp_air_ins(Af, Bid, Idx),
    case al_truthy(al_at(Af, 8)) of
        true ->
            case (is_list(Pi) andalso Pi =/= []) of
                true ->
                    case (Idx < al_len(al_at(al_at(al_at(Af, 10), Bid), 6))) of
                        true ->
                            case al_truthy(member(al_nth(1, Pi), ["call", "call.u", "call.rt"])) of
                                true ->
                                    case al_truthy(al_at(al_at(al_at(Af, 10), Bid), 7)) of
                                        true ->
                                            (xav_a64_csp_air_sp(Prep, Pi) =:= 1);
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

%% True for a frame address token `(f . OFF)` or `fpu`.
% local
% -spec xav_a64_csp_frame_tok_p(any()) -> boolean().
xav_a64_csp_frame_tok_p(X) ->
    ((X =:= fpu) orelse ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= f))).

%% Join of two tokens: equal tokens stay, two value tokens keep the names they share (weak unless both are strong), `clob` and
%% `undef` dominate, mixing a frame address with anything else gives `fpu` (a store through it fails closed), two
%% different words no path makes a heap pointer (xav-a64-csp-fxk-p) join to `fxk`, two other GC-safe words
%% (xav-a64-csp-gc-safe-p over the GC-safe value names `gcs`) join to `gcok` (a word the
%% collector may scan, of no known value), any other mix `unk`.
% local
% -spec xav_a64_csp_tjoin(any(), any(), map()) -> any().
xav_a64_csp_tjoin(A, B, Gcs) ->
    case (A =:= B) of
        true -> A;
        false -> case (al_pairp(xav_a64_csp_tnames(A)) andalso
            al_pairp(xav_a64_csp_tnames(B)) andalso
            al_pairp(xav_a64_csp_tinter(xav_a64_csp_tnames(A), xav_a64_csp_tnames(B)))) of
            true -> xav_a64_csp_tmk(
                case ((al_car(A) =:= f0) andalso (al_car(B) =:= f0)) of
                    true -> f0;
                    false -> case ((al_car(A) =:= v) andalso (al_car(B) =:= v)) of
                        true -> v;
                        false -> w
                    end
                end,
                xav_a64_csp_tinter(xav_a64_csp_tnames(A), xav_a64_csp_tnames(B))
            );
            false -> case ((A =:= clob) orelse (B =:= clob)) of
                true -> clob;
                false -> case ((A =:= stale) orelse (B =:= stale)) of
                    true -> stale;
                    false -> case ((A =:= undef) orelse (B =:= undef)) of
                        true -> undef;
                        false -> case (al_truthy(xav_a64_csp_frame_tok_p(A)) orelse al_truthy(xav_a64_csp_frame_tok_p(B))) of
                            true -> fpu;
                            false -> case (al_truthy(xav_a64_csp_tc_tok_p(A)) orelse al_truthy(xav_a64_csp_tc_tok_p(B))) of
                                true -> tcu;
                                false -> case (al_truthy(xav_a64_csp_tag0_p(A, Gcs)) andalso al_truthy(xav_a64_csp_tag0_p(B, Gcs))) of
                                    true -> tag0;
                                    false -> case (al_truthy(xav_a64_csp_fxk_p(A, Gcs)) andalso al_truthy(xav_a64_csp_fxk_p(B, Gcs))) of
                                        true -> fxk;
                                        false -> case (al_truthy(xav_a64_csp_gc_safe_p(A, Gcs)) andalso al_truthy(xav_a64_csp_gc_safe_p(B, Gcs))) of
                                            true -> gcok;
                                            false -> case ((al_truthy(xav_a64_csp_gc_safe_p(A, Gcs)) orelse
                                                    (A =:= eroot) orelse
                                                    ((is_list(A) andalso A =/= []) andalso
                                                        (al_car(A) =:= e) andalso
                                                        (al_cdr(A) >= 19) andalso
                                                        (al_cdr(A) =< 22))) andalso
                                                (al_truthy(xav_a64_csp_gc_safe_p(B, Gcs)) orelse
                                                    (B =:= eroot) orelse
                                                    ((is_list(B) andalso B =/= []) andalso
                                                        (al_car(B) =:= e) andalso
                                                        (al_cdr(B) >= 19) andalso
                                                        (al_cdr(B) =< 22)))) of
                                                true -> eroot;
                                                false -> case (al_truthy(xav_a64_csp_dp_join_p(A, Gcs)) orelse al_truthy(xav_a64_csp_dp_join_p(B, Gcs))) of
                                                    true -> dp;
                                                    false -> unk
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

%% True for a word no path makes a heap pointer: nil, t, a fixnum constant, a `b1` value or tag-0 fixnum (`gcs` maps
%% their names to `b1`/`tag0`, xav-a64-csp-gc-names), `tag0`, or `fxk` (a join of such words).
% local
% -spec xav_a64_csp_fxk_p(any(), map()) -> boolean().
xav_a64_csp_fxk_p(X, Gcs) ->
    case ((X =:= fxk) orelse (X =:= tag0)) of
        true -> true;
        false -> case (not (is_list(X) andalso X =/= [])) of
            true -> nil;
            false -> case (al_car(X) =:= f0) of
                true -> true;
                false -> case (al_car(X) =:= csel) of
                    true -> case al_truthy(xav_a64_csp_fxk_p(al_nth(1, X), Gcs)) of
                        true ->
                            xav_a64_csp_fxk_p(al_nth(2, X), Gcs);
                        false -> nil
                    end;
                    false -> case (al_car(X) =:= k) of
                        true -> ((al_cdr(X) =:= 7) orelse (al_cdr(X) =:= 15) orelse ((al_cdr(X) band 7) =:= 0));
                        false -> case al_truthy(member(al_car(X), [v, w])) of
                            true -> case al_pairp(xav_a64_csp_tnames(X)) of
                                true ->
                                    xav_list_fold(
                                        fun(Acc, Nm) -> case al_truthy(Acc) of
                                                true ->
                                                    (not al_null(member(al_map_get_or(Gcs, Nm, nil), [b1, tag0])));
                                                false -> nil
                                            end end,
                                        true,
                                        xav_a64_csp_tnames(X)
                                    );
                                false -> nil
                            end;
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% True for a token a GC slot may hold: nil or a fixnum constant, `gcok`, `fxk`, `tag0`, or a value whose name is in `gcs`
%% (`val`, `b1`, and `tag0` values by identity class, xav-a64-csp-gc-names).
% local
% -spec xav_a64_csp_gc_safe_p(any(), map()) -> boolean().
xav_a64_csp_gc_safe_p(X, Gcs) ->
    case ((X =:= gcok) orelse (X =:= fxk) orelse (X =:= tag0)) of
        true -> true;
        false -> case (not (is_list(X) andalso X =/= [])) of
            true -> nil;
            false -> case (al_car(X) =:= f0) of
                true -> true;
                false -> case (al_car(X) =:= csel) of
                    true -> case al_truthy(xav_a64_csp_gc_safe_p(al_nth(1, X), Gcs)) of
                        true ->
                            xav_a64_csp_gc_safe_p(al_nth(2, X), Gcs);
                        false -> nil
                    end;
                    false -> case (al_car(X) =:= k) of
                        true -> ((al_cdr(X) =:= 7) orelse (al_cdr(X) =:= 15) orelse ((al_cdr(X) band 7) =:= 0));
                        false -> case al_truthy(member(al_car(X), [v, w])) of
                            true -> xav_list_fold(
                                fun(Acc, Nm) -> case Acc of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            maps:is_key(Nm, Gcs)
                                    end end,
                                nil,
                                xav_a64_csp_tnames(X)
                            );
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Value names of a value token: `(v . NAME)` / `(w . NAME)` / `(f0 . NAME)` (strong / weak / tag-000), or
%% `(kind . (NAME ...))` for the several SSA values whose bits one word holds; nil for any other token.
% local
% -spec xav_a64_csp_tnames(any()) -> list().
xav_a64_csp_tnames(X) ->
    case (not ((is_list(X) andalso X =/= []) andalso
        ((al_car(X) =:= v) orelse (al_car(X) =:= w) orelse (al_car(X) =:= f0)))) of
        true -> nil;
        false -> case is_list(al_cdr(X)) of
            true -> [al_cdr(X)];
            false -> al_cdr(X)
        end
    end.

%% Value token of kind `kind` over the names `ns` (deduplicated and sorted, so equal sets are equal tokens), `unk` when
%% empty.
% local
% -spec xav_a64_csp_tmk(any(), list()) -> any().
xav_a64_csp_tmk(Kind, Ns) ->
    Ss = xav_list_fold(fun(Acc, Nm) -> xav_a64_csp_sins(Acc, Nm) end, nil, Ns),
    case (Ss =:= nil orelse Ss =:= []) of
        true -> unk;
        false -> case al_null(al_cdr(Ss)) of
            true -> al_cons(Kind, al_car(Ss));
            false -> al_cons(Kind, Ss)
        end
    end.

%% Sorted string list `xs` with `nm` inserted once.
% local
% -spec xav_a64_csp_sins(list(), any()) -> list().
xav_a64_csp_sins(Xs, Nm) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [Nm];
        false -> case (al_car(Xs) =:= Nm) of
            true -> Xs;
            false -> case al_truthy(xav_a64_csp_str_lt(Nm, al_car(Xs), 0)) of
                true -> al_cons(Nm, Xs);
                false -> al_cons(al_car(Xs), xav_a64_csp_sins(al_cdr(Xs), Nm))
            end
        end
    end.

%% True when string `a` sorts before `b` (bytewise from `i`, a prefix first).
% local
% -spec xav_a64_csp_str_lt(string(), string(), integer()) -> boolean().
xav_a64_csp_str_lt(A, B, I) ->
    case (I >= al_len(B)) of
        true -> nil;
        false -> case (I >= al_len(A)) of
            true -> true;
            false -> case (al_at(A, I) < al_at(B, I)) of
                true -> true;
                false -> case (al_at(A, I) > al_at(B, I)) of
                    true -> nil;
                    false -> xav_a64_csp_str_lt(A, B, al_wrap((I + 1)))
                end
            end
        end
    end.

%% Names of `a` also in `b`.
% local
% -spec xav_a64_csp_tinter(list(), list()) -> list().
xav_a64_csp_tinter(A, B) ->
    xav_list_fold(
        fun(Acc, Nm) -> case al_truthy(member(Nm, B)) of
                true -> al_cons(Nm, Acc);
                false -> Acc
            end end,
        nil,
        A
    ).

%% True when value token `x` names `nm`.
% local
% -spec xav_a64_csp_tok_has_p(any(), any()) -> boolean().
xav_a64_csp_tok_has_p(X, Nm) ->
    (not al_null(member(Nm, xav_a64_csp_tnames(X)))).

%% Entry state of a function: registers hold their entry values, x28 the TC base, x29 the frame base, frame unwritten.
% local
% -spec xav_a64_csp_st_entry() -> list().
xav_a64_csp_st_entry() ->
    xav_a64_csp_st_fill(
        0,
        [#{}, undef],
        fun(R) -> case (R =:= 29) of
                true -> al_cons(f, 0);
                false -> case (R =:= 28) of
                    true -> al_cons(tc, 0);
                    false -> case (R =:= 31) of
                        true -> unk;
                        false -> al_cons(e, R)
                    end
                end
            end end
    ).

%% State of a block reached only by the unwinder or an address (no CFG predecessor): every token unknown.
% local
% -spec xav_a64_csp_st_unknown() -> list().
xav_a64_csp_st_unknown() ->
    xav_a64_csp_st_fill(
        0,
        [#{}, unk],
        fun(R) -> case (R =:= 29) of
                true -> al_cons(f, 0);
                false -> case (R =:= 28) of
                    true -> al_cons(tc, 0);
                    false -> unk
                end
            end end
    ).

%% 66-slot state with register `r < 64` set by `f` and the two frame slots `tail`, built from index `r`.
% local
% -spec xav_a64_csp_st_fill(integer(), list(), fun((integer()) -> any())) -> list().
xav_a64_csp_st_fill(R, Tail, F) ->
    al_apply(vec, (xav_a64_csp_st_regs(63, F, nil) ++ Tail)).

%% Register tokens `f(0) .. f(r)` as a list.
% local
% -spec xav_a64_csp_st_regs(integer(), fun((integer()) -> any()), list()) -> list().
xav_a64_csp_st_regs(R, F, Acc) ->
    case (R < 0) of
        true -> Acc;
        false -> xav_a64_csp_st_regs(al_wrap((R - 1)), F, al_cons(F(R), Acc))
    end.

%% Join of two states (slot by slot; frame words absent on one side read as its absent-word token).
% local
% -spec xav_a64_csp_st_join(list(), list(), map()) -> list().
xav_a64_csp_st_join(A, B, Gcs) ->
    Da = al_at(A, 65),
    Db = al_at(B, 65),
    Fa = al_at(A, 64),
    Fb = al_at(B, 64),
    Tda = al_map_get_or(Fa, 1000000, unk),
    Tdb = al_map_get_or(Fb, 1000000, unk),
    Fm = case ((Fa =:= Fb) andalso (Da =:= Db)) of
        true -> Fa;
        false -> al_map_fold(fun(M, K, T1) -> case maps:is_key(K, Fb) of
        true -> M;
        false ->
            J1 = xav_a64_csp_tjoin(
                T1,
                case (K >= 1000000) of
                    true -> Tdb;
                    false -> Db
                end,
                Gcs
            ),
            case (J1 =:= T1) of
                true -> M;
                false -> al_put(M, K, J1)
            end
    end end, al_map_fold(fun(M_1, K_1, T2) -> T1_1 = al_map_get_or(Fa, K_1, case (K_1 >= 1000000) of
    true -> Tda;
    false -> Da
end),
    J1_1 = xav_a64_csp_tjoin(T1_1, T2, Gcs),
    case (maps:is_key(K_1, Fa) andalso (J1_1 =:= T1_1)) of
        true -> M_1;
        false -> al_put(M_1, K_1, J1_1)
    end end, Fa, Fb), Fa)
    end,
    al_put(al_put(xav_a64_csp_reg_join(A, B, 0, A, Gcs), 64, Fm), 65, xav_a64_csp_tjoin(Da, Db, Gcs)).

%% `acc` with registers [r, 64) joined from `a` and `b`.
% local
% -spec xav_a64_csp_reg_join(list(), list(), integer(), list(), map()) -> list().
xav_a64_csp_reg_join(A, B, R, Acc, Gcs) ->
    case (R >= 64) of
        true -> Acc;
        false -> case (al_at(A, R) =:= al_at(B, R)) of
            true -> xav_a64_csp_reg_join(A, B, al_wrap((R + 1)), Acc, Gcs);
            false -> xav_a64_csp_reg_join(
                A,
                B,
                al_wrap((R + 1)),
                al_put(Acc, R, xav_a64_csp_tjoin(al_at(A, R), al_at(B, R), Gcs)),
                Gcs
            )
        end
    end.

%% True when states `a` and `b` are equal.
% local
% -spec xav_a64_csp_st_eq_p(list(), list()) -> boolean().
xav_a64_csp_st_eq_p(A, B) ->
    case al_truthy(xav_a64_csp_reg_eq_p(A, B, 0)) of
        true ->
            case (al_at(A, 65) =:= al_at(B, 65)) of
                true ->
                    case (al_len(al_at(A, 64)) =:= al_len(al_at(B, 64))) of
                        true ->
                            al_map_fold(fun(Ok, K, T1) -> case al_truthy(Ok) of true -> (T1 =:= al_map_get_or(al_at(B, 64), K, none)); false -> nil end end, true, al_at(A, 64));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when the register slots [r, 64) of `a` and `b` are equal.
% local
% -spec xav_a64_csp_reg_eq_p(list(), list(), integer()) -> boolean().
xav_a64_csp_reg_eq_p(A, B, R) ->
    case (R >= 64) of
        true -> true;
        false -> case (not (al_at(A, R) =:= al_at(B, R))) of
            true -> nil;
            false -> xav_a64_csp_reg_eq_p(A, B, al_wrap((R + 1)))
        end
    end.

%% State `st` renamed by the alist `pairs`, all at once. A `(from . to)` entry of value tokens adds the name of `to` to
%% every word holding `from`'s name (the edge argument keeps its own: it may still be live); a token entry (`(e . r)`,
%% the entry registers) replaces the token. A `(slot from . to)` entry names only register `slot`, when it holds
%% `from`'s name or, for `from` = `(c . gc-names)` (a constant `val` argument, which the allocator may take from any
%% register known to hold it), any GC-safe word, or, for `(sel . 0)`, a fresh word (the branchless select of two edges);
%% else, the parameter not in its register, it acts like a plain entry. Every parameter name is first dropped from
%% every word (it is redefined on this edge).
% local
% -spec xav_a64_csp_rename(list(), list(), map()) -> list().
xav_a64_csp_rename(St, Pairs, Gcs) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> St;
        false ->
            Tn = fun(Pr) -> case al_truthy(fixnump(al_car(Pr))) of
                    true -> al_cdr(al_cdr(al_cdr(Pr)));
                    false -> al_cdr(al_cdr(Pr))
                end end,
            Hits = xav_list_fold(
                fun(M, Pr_1) -> X = case (not al_truthy(fixnump(al_car(Pr_1)))) of
                        true -> nil;
                        false -> case (al_car(Pr_1) >= 0) of
                            true -> al_at(St, al_car(Pr_1));
                            false -> al_map_get_or(al_at(St, 64), al_car(Pr_1), al_at(St, 65))
                        end
                    end,
                    Fr = case al_truthy(fixnump(al_car(Pr_1))) of
                        true -> al_car(al_cdr(Pr_1));
                        false -> nil
                    end,
                    case (not al_truthy(fixnump(al_car(Pr_1)))) of
                        true -> M;
                        false -> case (al_pairp(xav_a64_csp_tnames(Fr)) andalso
                            al_truthy(xav_a64_csp_tok_has_p(X, al_car(xav_a64_csp_tnames(Fr))))) of
                            true -> al_put(M, al_car(Pr_1), Tn(Pr_1));
                            false -> case ((is_list(Fr) andalso Fr =/= []) andalso
                                (al_car(Fr) =:= c) andalso
                                al_truthy(xav_a64_csp_gc_safe_p(X, al_cdr(Fr)))) of
                                true -> al_put(M, al_car(Pr_1), Tn(Pr_1));
                                false -> case ((is_list(Fr) andalso Fr =/= []) andalso
                                    (al_car(Fr) =:= sel) andalso
                                    al_truthy(xav_a64_csp_sel_match_p(X, al_cdr(Fr), Gcs))) of
                                    true -> al_put(M, al_car(Pr_1), Tn(Pr_1));
                                    false -> M
                                end
                            end
                        end
                    end end,
                #{},
                Pairs
            ),
            Ph = al_map_fold(fun(M_1, K, X_1) -> al_put(M_1, X_1, true) end, #{}, Hits),
            Ent = xav_list_fold(
                fun(Acc, Pr_2) -> Fr_1 = case al_truthy(fixnump(al_car(Pr_2))) of
                        true -> al_car(al_cdr(Pr_2));
                        false -> al_car(Pr_2)
                    end,
                    To = case al_truthy(fixnump(al_car(Pr_2))) of
                        true -> al_cdr(al_cdr(Pr_2));
                        false -> al_cdr(Pr_2)
                    end,
                    Fn = xav_a64_csp_tnames(Fr_1),
                    case ((not al_truthy(fixnump(al_car(Pr_2)))) andalso
                        (is_list(Fr_1) andalso Fr_1 =/= []) andalso
                        al_truthy(member(al_car(Fr_1), [e, k]))) of
                        true -> al_vec([al_at(Acc, 0), al_put(al_at(Acc, 1), Fr_1, To), al_at(Acc, 2)]);
                        false -> case (Fn =:= nil orelse Fn =:= []) of
                            true -> al_vec([
                                al_at(Acc, 0),
                                al_at(Acc, 1),
                                case (is_list(To) andalso To =/= []) of
                                    true -> al_put(al_at(Acc, 2), al_cdr(To), true);
                                    false -> al_at(Acc, 2)
                                end
                            ]);
                            false -> case (al_truthy(fixnump(al_car(Pr_2))) andalso maps:is_key(al_cdr(To), Ph)) of
                                true -> al_vec([al_at(Acc, 0), al_at(Acc, 1), al_put(al_at(Acc, 2), al_cdr(To), true)]);
                                false -> al_vec([
                                    al_put(al_at(Acc, 0), al_car(Fn), xav_a64_csp_sins(al_map_get_or(al_at(Acc, 0), al_car(Fn), nil), al_cdr(To))),
                                    al_at(Acc, 1),
                                    al_put(al_at(Acc, 2), al_cdr(To), true)
                                ])
                            end
                        end
                    end end,
                al_vec([#{}, #{}, #{}]),
                Pairs
            ),
            Rn = fun(X_2) -> xav_a64_csp_ren_tok(X_2, al_at(Ent, 0), al_at(Ent, 1), al_at(Ent, 2), Gcs) end,
            S1 = al_put(xav_a64_csp_st_map_regs(St, 0, Rn), 64, al_map_fold(fun(M_2, K_1, T1) -> al_put(M_2, K_1, Rn(T1)) end, #{}, al_at(St, 64))),
            al_map_fold(fun(S2, K_2, Nm) -> case (K_2 >= 0) of
        true -> al_put(S2, K_2, xav_a64_csp_tok_add(al_at(S2, K_2), Nm));
        false -> al_put(S2, 64, al_put(al_at(S2, 64), K_2, xav_a64_csp_tok_add(al_map_get_or(al_at(S2, 64), K_2, unk), Nm)))
    end end, S1, Hits)
    end.

%% Token `x` renamed (xav-a64-csp-rename): a replaced entry token, or a value token without the redefined names `tos`
%% and with every name `gm` maps one of its names to (preserving `fxk`/`gcok` if the last name of a GC-safe word is
%% dropped); any other token unchanged.
% local
% -spec xav_a64_csp_ren_tok(any(), map(), map(), map(), map()) -> any().
xav_a64_csp_ren_tok(X, Gm, Tm, Tos, Gcs) ->
    Ns = xav_a64_csp_tnames(X),
    case ((is_list(X) andalso X =/= []) andalso maps:is_key(X, Tm)) of
        true -> maps:get(X, Tm, nil);
        false -> case (Ns =:= nil orelse Ns =:= []) of
            true -> X;
            false -> R = xav_a64_csp_tmk(
                al_car(X),
                xav_list_fold(
                    fun(Acc, Nm) -> (al_map_get_or(Gm, Nm, nil) ++ case maps:is_key(Nm, Tos) of
                        true -> Acc;
                        false -> al_cons(Nm, Acc)
                    end) end,
                    nil,
                    Ns
                )
            ),
            case (not (R =:= unk)) of
                true -> R;
                false -> case al_truthy(xav_a64_csp_gc_safe_p(X, Gcs)) of
                    true -> gcok;
                    false -> unk
                end
            end
        end
    end.

%% Token `x` with the name `nm` added (a weak token of `nm` when `x` names no value).
% local
% -spec xav_a64_csp_tok_add(any(), any()) -> any().
xav_a64_csp_tok_add(X, Nm) ->
    case al_pairp(xav_a64_csp_tnames(X)) of
        true -> xav_a64_csp_tmk(al_car(X), al_cons(Nm, xav_a64_csp_tnames(X)));
        false -> al_cons(w, Nm)
    end.

%% True when tokens `a` and `b` share a value name.
% local
% -spec xav_a64_csp_same_val_p(any(), any()) -> boolean().
xav_a64_csp_same_val_p(A, B) ->
    al_pairp(xav_a64_csp_tinter(xav_a64_csp_tnames(A), xav_a64_csp_tnames(B))).

%% `st` with every register token [r, 64) mapped through `f`, skipping vector copy when unchanged.
% local
% -spec xav_a64_csp_st_map_regs(list(), integer(), fun((any()) -> any())) -> list().
xav_a64_csp_st_map_regs(St, R, F) ->
    case (R >= 64) of
        true -> St;
        false ->
            V = al_at(St, R),
            Nv = F(V),
            xav_a64_csp_st_map_regs(
                case (Nv =:= V) of
                    true -> St;
                    false -> al_put(St, R, Nv)
                end,
                al_wrap((R + 1)),
                F
            )
    end.

%% Token of GPR operand `r` (`sp-p`: register 31 is sp, else the zero register).
% local
% -spec xav_a64_csp_gtok(list(), any(), boolean()) -> any().
xav_a64_csp_gtok(St, R, SpP) ->
    case (not al_truthy(fixnump(R))) of
        true -> unk;
        false -> case (R =:= 31) of
            true -> case al_truthy(SpP) of
                true -> al_at(St, 31);
                false -> al_cons(k, 0)
            end;
            false -> case (R < 0) of
                true -> unk;
                false -> al_at(St, R)
            end
        end
    end.

%% `st` with GPR `r` set to `x` (writes to register 31 as the zero register are dropped).
% local
% -spec xav_a64_csp_gset(list(), any(), any()) -> list().
xav_a64_csp_gset(St, R, X) ->
    case (al_truthy(fixnump(R)) andalso (R >= 0) andalso (R < 31)) of
        true -> al_put(St, R, X);
        false -> St
    end.

%% Token of `a + k` for a token `a`: frame addresses and constants offset exactly, `fpu` stays, tag-000 words plus a
%% multiple of 8 stay `tag0`, others become fresh.
% local
% -spec xav_a64_csp_tadd(any(), integer(), any()) -> any().
xav_a64_csp_tadd(A, K, Fresh) ->
    case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= f)) of
        true -> al_cons(f, al_wrap((al_cdr(A) + K)));
        false -> case (A =:= fpu) of
            true -> fpu;
            false -> case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= tc)) of
                true -> al_cons(tc, al_wrap((al_cdr(A) + K)));
                false -> case (A =:= tcu) of
                    true -> tcu;
                    false -> case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= k)) of
                        true -> al_cons(k, al_wrap((al_cdr(A) + K)));
                        false -> case ((A =:= tag0) andalso ((K band 7) =:= 0)) of
                            true -> tag0;
                            false -> Fresh
                        end
                    end
                end
            end
        end
    end.

%% Token of a register add / subtract of tokens `a` and `b`: frame/TC address plus constant exact, any other mix with a
%% frame/TC address `fpu`/`tcu`, two constants folded, two tag-000 words stay `tag0`, anything else fresh.
% local
% -spec xav_a64_csp_tadd_r(any(), any(), boolean(), any(), map()) -> any().
xav_a64_csp_tadd_r(A, B, SubP, Fresh, Gcs) ->
    Kc = fun(X) -> ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= k)) end,
    case (al_truthy(Kc(B)) andalso (not al_truthy(Kc(A)))) of
        true -> xav_a64_csp_tadd(
            A,
            case al_truthy(SubP) of
                true -> al_wrap((0 - al_cdr(B)));
                false -> al_cdr(B)
            end,
            case al_truthy(xav_a64_csp_frame_tok_p(A)) of
                true -> fpu;
                false -> case al_truthy(xav_a64_csp_tc_tok_p(A)) of
                    true -> tcu;
                    false -> Fresh
                end
            end
        );
        false -> case (al_truthy(Kc(A)) andalso
            (not al_truthy(SubP)) andalso
            (al_truthy(xav_a64_csp_frame_tok_p(B)) orelse al_truthy(xav_a64_csp_tc_tok_p(B)))) of
            true -> xav_a64_csp_tadd(
                B,
                al_cdr(A),
                case al_truthy(xav_a64_csp_frame_tok_p(B)) of
                    true -> fpu;
                    false -> tcu
                end
            );
            false -> case (al_truthy(Kc(A)) andalso al_truthy(Kc(B))) of
                true -> al_cons(k, case al_truthy(SubP) of
    true -> al_wrap((al_cdr(A) - al_cdr(B)));
    false -> al_wrap((al_cdr(A) + al_cdr(B)))
end);
                false -> case (al_truthy(xav_a64_csp_frame_tok_p(A)) orelse al_truthy(xav_a64_csp_frame_tok_p(B))) of
                    true -> fpu;
                    false -> case (al_truthy(xav_a64_csp_tc_tok_p(A)) orelse al_truthy(xav_a64_csp_tc_tok_p(B))) of
                        true -> tcu;
                        false -> case (al_truthy(xav_a64_csp_tag0_p(A, Gcs)) andalso al_truthy(xav_a64_csp_tag0_p(B, Gcs))) of
                            true -> tag0;
                            false -> Fresh
                        end
                    end
                end
            end
        end
    end.

%% State after a fresh write of every GPR of mask `wm` and FP register of mask `fm` by instruction `j`, fresh tokens
%% becoming `fpu`/`tcu` when a source operand (`src` GPR mask) is a frame/TC address or `(dp . j)` when `dp-p` holds.
% local
% -spec xav_a64_csp_write_fresh(list(), integer(), integer(), integer(), integer(), boolean()) -> list().
xav_a64_csp_write_fresh(St, Wm, Fm, J, Src, DpP) ->
    X = case al_truthy(xav_a64_csp_mask_frame_p(St, Src, 0)) of
        true -> fpu;
        false -> case al_truthy(xav_a64_csp_mask_tc_p(St, Src, 0)) of
            true -> tcu;
            false -> case al_truthy(DpP) of
                true -> al_cons(dp, J);
                false -> al_cons(i, J)
            end
        end
    end,
    xav_a64_csp_fresh_loop(
        xav_a64_csp_fresh_loop(St, Wm, 0, 31, 0, X),
        Fm,
        0,
        32,
        32,
        case al_truthy(DpP) of
            true -> al_cons(dp, J);
            false -> al_cons(i, J)
        end
    ).

%% True when a GPR of mask `m` (from `r`) holds a frame address token.
% local
% -spec xav_a64_csp_mask_frame_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_mask_frame_p(St, M, R) ->
    case (R >= 31) of
        true -> nil;
        false -> case ((not ((M band xav_bit(R)) =:= 0)) andalso al_truthy(xav_a64_csp_frame_tok_p(al_at(St, R)))) of
            true -> true;
            false -> xav_a64_csp_mask_frame_p(St, M, al_wrap((R + 1)))
        end
    end.

%% `st` with slot `base + r` set to `x` for every bit `r < lim` of mask `m` (a fresh `(i . J)` / `(dp . J)` made
%% distinct per slot, `(tag . 64 J + slot)`, since the written registers hold different words).
% local
% -spec xav_a64_csp_fresh_loop(list(), integer(), integer(), integer(), integer(), any()) -> list().
xav_a64_csp_fresh_loop(St, M, R, Lim, Base, X) ->
    case ((R >= Lim) orelse (M =:= 0)) of
        true -> St;
        false -> case ((M band xav_bit(R)) =:= 0) of
            true -> xav_a64_csp_fresh_loop(St, M, al_wrap((R + 1)), Lim, Base, X);
            false -> xav_a64_csp_fresh_loop(
                al_put(St, al_wrap((Base + R)), case ((is_list(X) andalso X =/= []) andalso ((al_car(X) =:= i) orelse (al_car(X) =:= dp))) of
                    true -> al_cons(al_car(X), al_wrap((al_wrap((al_cdr(X) * 64)) + al_wrap((Base + R)))));
                    false -> X
                end),
                al_wrap((M - xav_bit(R))),
                al_wrap((R + 1)),
                Lim,
                Base,
                X
            )
        end
    end.

%% Frame word map `fm` after a store of bytes [lo, hi): every overlapped word dropped, then the aligned 8-byte words
%% of `ws` (`(off . token)`) written.
% local
% -spec xav_a64_csp_fm_store(map(), integer(), integer(), list()) -> map().
xav_a64_csp_fm_store(Fm, Lo, Hi, Ws) ->
    M1 = case (al_len(Fm) < al_wrap((Hi - Lo))) of
        true ->
            al_map_fold(fun(M, K, T1) -> case ((K < Hi) andalso (al_wrap((K + 8)) > Lo)) of
        true -> M;
        false -> al_put(M, K, T1)
    end end, #{}, Fm);
        false -> xav_a64_csp_fm_del(Fm, al_wrap((Lo - 7)), Hi)
    end,
    xav_list_fold(fun(M_1, W) -> al_put(M_1, al_car(W), al_cdr(W)) end, M1, Ws).

%% `m` without the word keys [k, hi) (the words a store of [k + 7, hi) overlaps).
% local
% -spec xav_a64_csp_fm_del(map(), integer(), integer()) -> map().
xav_a64_csp_fm_del(M, K, Hi) ->
    case (K >= Hi) of
        true -> M;
        false ->
            xav_a64_csp_fm_del(
                case maps:is_key(K, M) of
                    true -> maps:remove(K, M);
                    false -> M
                end,
                al_wrap((K + 1)),
                Hi
            )
    end.

%% State after store `ins` at `j` through a frame base of offset `o` (its span from xav-a64-csp-store-span): 8-byte X
%% and D words take their source tokens, nil-vector Q words the vector's constant, partial and other words fresh.
% local
% -spec xav_a64_csp_step_store(list(), list(), integer(), integer(), list()) -> list().
xav_a64_csp_step_store(St, Ins, J, O, Cx) ->
    Sp = xav_a64_csp_store_span(Ins),
    Lo = al_wrap((O + al_car(al_cdr(Sp)))),
    Hi = al_wrap((O + al_cdr(al_cdr(Sp)))),
    Op = al_car(Ins),
    Fr = al_cons(i, al_wrap((al_wrap((J * 64)) + 62))),
    Ws = case Op of
        AlCase_1 when AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'str-x' -> [al_cons(Lo, xav_a64_csp_gtok(St, xav_i1(Ins), nil))];
        AlCase_2 when AlCase_2 =:= 'stur-d'; AlCase_2 =:= 'str-d' -> [al_cons(Lo, al_at(St, al_wrap((32 + xav_i1(Ins)))))];
        'stp-off' -> [
            al_cons(Lo, xav_a64_csp_gtok(St, xav_i1(Ins), nil)),
            al_cons(al_wrap((Lo + 8)), xav_a64_csp_gtok(St, xav_i2(Ins), nil))
        ];
        'stp-d-off' -> [
            al_cons(Lo, al_at(St, al_wrap((32 + xav_i1(Ins))))),
            al_cons(al_wrap((Lo + 8)), al_at(St, al_wrap((32 + xav_i2(Ins)))))
        ];
        AlCase_3 when AlCase_3 =:= 'stur-q'; AlCase_3 =:= 'str-q' -> Q = xav_a64_csp_qtok(al_at(St, al_wrap((32 + xav_i1(Ins)))), Fr, al_at(Cx, 2), al_at(Cx, 6)),
        [al_cons(Lo, Q), al_cons(al_wrap((Lo + 8)), Q)];
        'stp-q-off' -> Q1 = xav_a64_csp_qtok(al_at(St, al_wrap((32 + xav_i1(Ins)))), Fr, al_at(Cx, 2), al_at(Cx, 6)),
        Q2 = xav_a64_csp_qtok(al_at(St, al_wrap((32 + xav_i2(Ins)))), Fr, al_at(Cx, 2), al_at(Cx, 6)),
        [
            al_cons(Lo, Q1),
            al_cons(al_wrap((Lo + 8)), Q1),
            al_cons(al_wrap((Lo + 16)), Q2),
            al_cons(al_wrap((Lo + 24)), Q2)
        ];
        _ -> xav_a64_csp_fresh_words(Lo, Hi, Fr)
    end,
    al_put(St, 64, xav_a64_csp_fm_store(al_at(St, 64), Lo, Hi, Ws)).

%% Fresh tokens for the aligned words of a partial store of [lo, hi) that lie fully inside it (none for a sub-word).
% local
% -spec xav_a64_csp_fresh_words(integer(), integer(), any()) -> list().
xav_a64_csp_fresh_words(Lo, Hi, Fr) ->
    case (((al_wrap((0 - Lo)) band 7) =:= 0) andalso (al_wrap((Hi - Lo)) >= 8)) of
        true -> [al_cons(Lo, Fr)];
        false -> nil
    end.

%% State after a call at `j`: the result registers `x0 .. x(g-1)` and `d0 .. d(f-1)` fresh, every other caller-saved
%% register (`x0..x18`, `x30`, `d0..d7`, `d16..d31`) clobbered; at a safepoint (`sp-p`) every `val` token outside the
%% root registers and the GC footprint (`nn` slots) turns stale.
% local
% -spec xav_a64_csp_step_call(list(), integer(), integer(), integer(), boolean(), any(), integer(), map()) -> list().
xav_a64_csp_step_call(St, J, G, F, SpP, Vt, Nn, Raw) ->
    S1 = xav_a64_csp_clob_range(St, 0, 19, G, J),
    S2a = al_put(xav_a64_csp_clob_range(xav_a64_csp_clob_range(S1, 32, 40, al_wrap((32 + F)), J), 48, 64, 0, J), 30, clob),
    Td = case (al_truthy(SpP) andalso is_map(Vt)) of
        true -> stale;
        false -> clob
    end,
    S2 = al_put(S2a, 64, al_put(al_map_fold(fun(M, K, T1) -> al_put(M, K, case (K >= 1000000) of
    true -> Td;
    false -> T1
end) end, #{}, al_at(S2a, 64)), 1000000, Td)),
    case (al_truthy(SpP) andalso is_map(Vt)) of
        true -> xav_a64_csp_stale(S2, Vt, Nn, Raw);
        false -> S2
    end.

%% `st` with slots [r, e) clobbered, except the slots below `keep`, which become fresh results of `j` (one distinct
%% token per result register).
% local
% -spec xav_a64_csp_clob_range(list(), integer(), integer(), integer(), integer()) -> list().
xav_a64_csp_clob_range(St, R, E, Keep, J) ->
    case (R >= E) of
        true -> St;
        false ->
            xav_a64_csp_clob_range(
                al_put(St, R, case (R < Keep) of
                    true -> al_cons(i, al_wrap((al_wrap((J * 64)) + R)));
                    false -> clob
                end),
                al_wrap((R + 1)),
                E,
                Keep,
                J
            )
    end.

%% True for a value token naming a value whose AIR type (`vt`) is `val`, unless a name of it is in `raw` (an identity
%% class only raw members of which, `l.val.bits` copies, live across the call, or a pointer-free one: the token's bits,
%% which all its names share, stay a raw word).
% local
% -spec xav_a64_csp_val_tok_p(any(), map(), map()) -> boolean().
xav_a64_csp_val_tok_p(X, Vt, Raw) ->
    case (not ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= f0))) of
        true ->
            case al_truthy(xav_list_fold(
                fun(Acc, Nm) -> case Acc of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            (al_map_get_or(Vt, Nm, "val") =:= "val")
                    end end,
                nil,
                xav_a64_csp_tnames(X)
            )) of
                true ->
                    (not al_truthy(xav_list_fold(
    fun(Acc_1, Nm_1) -> case Acc_1 of
            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
            _ ->
                maps:is_key(Nm_1, Raw)
        end end,
    nil,
    xav_a64_csp_tnames(X)
)));
                false -> nil
            end;
        false -> nil
    end.

%% Safepoint invalidation: `val` tokens and GC-safe words of unknown value (`gcok`, a `val` a join lost the name of) in
%% `x23..x25`, FP registers and frame words outside the GC footprint become `stale` (the collector moves the object and
%% updates only roots and GC slots); reading a stale word is rejected like a clobbered one (xav-a64-csp-clob-read-err).
% local
% -spec xav_a64_csp_stale(list(), map(), integer(), map()) -> list().
xav_a64_csp_stale(St, Vt, Nn, Raw) ->
    S1 = xav_a64_csp_stale_regs(St, Vt, 23, 26, Raw),
    S2 = xav_a64_csp_stale_dp_regs(xav_a64_csp_stale_regs(S1, Vt, 32, 64, Raw), 19, 23),
    al_put(S2, 64, al_map_fold(fun(M, K, T1) -> al_put(M, K, case (al_truthy(xav_a64_csp_stale_tok_p(T1, Vt, Raw)) andalso
    (not al_truthy(xav_a64_csp_in_fp_p(K, Nn))) andalso
    (K < 1000000)) of
    true -> stale;
    false -> T1
end) end, #{}, al_at(S2, 64))).

%% `st` with the `val`, `gcok`, and entry-root tokens of slots [r, e) stale.
% local
% -spec xav_a64_csp_stale_regs(list(), map(), integer(), integer(), map()) -> list().
xav_a64_csp_stale_regs(St, Vt, R, E, Raw) ->
    case (R >= E) of
        true -> St;
        false -> case al_truthy(xav_a64_csp_stale_tok_p(al_at(St, R), Vt, Raw)) of
            true -> xav_a64_csp_stale_regs(al_put(St, R, stale), Vt, al_wrap((R + 1)), E, Raw);
            false -> xav_a64_csp_stale_regs(St, Vt, al_wrap((R + 1)), E, Raw)
        end
    end.

%% State after instruction `ins` at `j` (`cx` = `(vec defs calls vt nn names raw)`: def anchors `j -> ((name . slot)
%% ...)`, call facts `j -> (g f sp-p)`, fresh-word names of xav-a64-csp-move-names, the raw roots of each safepoint call,
%% xav-a64-csp-raw-roots), before its def anchors are applied (xav-a64-csp-step).
% local
% -spec xav_a64_csp_step_raw(list(), list(), integer(), list()) -> list().
xav_a64_csp_step_raw(St, Ins, J, Cx) ->
    Op = al_car(Ins),
    D = xav_i1(Ins),
    Fr = al_cons(i, al_wrap((al_wrap((J * 64)) + 63))),
    case Op of
        lbl -> case al_null(al_at(Cx, 2)) of
            true -> St;
            false -> al_put(al_put(St, 16, clob), 17, clob)
        end;
        'mov-rr' -> case ((D =:= 29) andalso (xav_i2(Ins) =:= 31)) of
            true -> al_put(al_put(St, 29, al_cons(f, 0)), 31, al_cons(f, 0));
            false -> case (D =:= 31) of
                true -> al_put(St, 31, xav_a64_csp_gtok(St, xav_i2(Ins), true));
                false -> xav_a64_csp_gset(St, D, xav_a64_csp_gtok(St, xav_i2(Ins), true))
            end
        end;
        AlCase_1 when AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'adds-i'; AlCase_1 =:= 'subs-i' -> K = case al_truthy(member(Op, ['add-i12', 'sub-i12'])) of
            true -> al_wrap((xav_i3(Ins) * 4096));
            false -> xav_i3(Ins)
        end,
        Src = xav_a64_csp_gtok(St, xav_i2(Ins), true),
        X0 = xav_a64_csp_tadd(
            Src,
            case al_truthy(member(Op, ['sub-i', 'sub-i12', 'subs-i'])) of
                true -> al_wrap((0 - K));
                false -> K
            end,
            Fr
        ),
        X = case ((X0 =:= Fr) andalso
            ((K band 7) =:= 0) andalso
            al_truthy(xav_a64_csp_tag0_p(Src, al_at(Cx, 6)))) of
            true -> tag0;
            false -> case ((X0 =:= Fr) andalso al_truthy(xav_a64_csp_ptr_src_p(Src, al_at(Cx, 2), al_at(Cx, 6)))) of
                true -> al_cons(dp, al_cdr(Fr));
                false -> X0
            end
        end,
        case (D =:= 31) of
            true -> al_put(St, 31, X);
            false -> xav_a64_csp_gset(St, D, X)
        end;
        AlCase_2 when AlCase_2 =:= 'add-r'; AlCase_2 =:= 'sub-r'; AlCase_2 =:= 'adds-r'; AlCase_2 =:= 'subs-r' -> A = xav_a64_csp_gtok(St, xav_i2(Ins), nil),
        B = xav_a64_csp_gtok(St, xav_i3(Ins), nil),
        X0_1 = xav_a64_csp_tadd_r(A, B, member(Op, ['sub-r', 'subs-r']), Fr, al_at(Cx, 6)),
        X_1 = case ((X0_1 =:= Fr) andalso
            (al_truthy(xav_a64_csp_ptr_src_p(A, al_at(Cx, 2), al_at(Cx, 6))) orelse
                al_truthy(xav_a64_csp_ptr_src_p(B, al_at(Cx, 2), al_at(Cx, 6))))) of
            true -> al_cons(dp, al_cdr(Fr));
            false -> X0_1
        end,
        xav_a64_csp_gset(St, D, X_1);
        mul -> A_1 = xav_a64_csp_gtok(St, xav_i2(Ins), nil),
        B_1 = xav_a64_csp_gtok(St, xav_i3(Ins), nil),
        case ((not al_truthy(xav_a64_csp_frame_tok_p(A_1))) andalso
            (not al_truthy(xav_a64_csp_frame_tok_p(B_1))) andalso
            (not al_truthy(xav_a64_csp_tc_tok_p(A_1))) andalso
            (not al_truthy(xav_a64_csp_tc_tok_p(B_1))) andalso
            (not al_truthy(xav_a64_csp_ptr_src_p(A_1, al_at(Cx, 2), al_at(Cx, 6)))) andalso
            (not al_truthy(xav_a64_csp_ptr_src_p(B_1, al_at(Cx, 2), al_at(Cx, 6)))) andalso
            (al_truthy(xav_a64_csp_tag0_p(A_1, al_at(Cx, 6))) orelse
                al_truthy(xav_a64_csp_tag0_p(B_1, al_at(Cx, 6))))) of
            true -> xav_a64_csp_gset(St, D, tag0);
            false -> xav_a64_csp_step_mem(St, Ins, J, Cx)
        end;
        'adr-ldr-x' -> Sym = xav_i2(Ins),
        case (Sym =:= "rt_val_t") of
            true -> xav_a64_csp_gset(St, D, al_cons(k, 15));
            false -> case (is_list(Sym) andalso
                ((Sym =:= "rt_val_empty_str") orelse
                    al_truthy(xav_str_starts_with_p(Sym, "xsym_")) orelse
                    al_truthy(xav_str_starts_with_p(Sym, "xq_")) orelse
                    al_truthy(xav_str_starts_with_p(Sym, "xbig_")))) of
                true -> xav_a64_csp_gset(St, D, gcok);
                false -> xav_a64_csp_step_mem(St, Ins, J, Cx)
            end
        end;
        'adr-lbl-add' -> Sym_1 = xav_i2(Ins),
        case (is_list(Sym_1) andalso
            al_truthy(xav_str_starts_with_p(Sym_1, "xstr_")) andalso
            (xav_i3(Ins) =:= 2)) of
            true -> xav_a64_csp_gset(St, D, gcok);
            false -> xav_a64_csp_step_mem(St, Ins, J, Cx)
        end;
        movz -> xav_a64_csp_gset(
            St,
            D,
            al_cons(k, al_wrap((xav_i2(Ins) bsl (al_wrap((16 * xav_i3(Ins))) band 63))))
        );
        movn -> xav_a64_csp_gset(
            St,
            D,
            al_cons(k, al_wrap((-1 - al_wrap((xav_i2(Ins) bsl (al_wrap((16 * xav_i3(Ins))) band 63))))))
        );
        ubfm -> C = xav_a64_csp_gtok(St, xav_i2(Ins), nil),
        case ((not al_truthy(xav_a64_csp_frame_tok_p(C))) andalso
            (not al_truthy(xav_a64_csp_tc_tok_p(C))) andalso
            (not al_truthy(xav_a64_csp_ptr_src_p(C, al_at(Cx, 2), al_at(Cx, 6)))) andalso
            al_truthy(fixnump(xav_i3(Ins))) andalso
            al_truthy(fixnump(xav_i4(Ins))) andalso
            (xav_i3(Ins) =:= al_wrap((xav_i4(Ins) + 1))) andalso
            (xav_i4(Ins) =< 60)) of
            true -> xav_a64_csp_gset(St, D, tag0);
            false -> xav_a64_csp_step_mem(St, Ins, J, Cx)
        end;
        csel -> xav_a64_csp_gset(
            St,
            D,
            xav_a64_csp_csel_tok(
                xav_a64_csp_gtok(St, xav_i2(Ins), nil),
                xav_a64_csp_gtok(St, xav_i3(Ins), nil),
                al_at(Cx, 6)
            )
        );
        csneg -> A_2 = xav_a64_csp_gtok(St, xav_i2(Ins), nil),
        B_2 = xav_a64_csp_gtok(St, xav_i3(Ins), nil),
        case ((not al_truthy(xav_a64_csp_frame_tok_p(B_2))) andalso
            (not al_truthy(xav_a64_csp_tc_tok_p(B_2))) andalso
            (not al_truthy(xav_a64_csp_ptr_src_p(B_2, al_at(Cx, 2), al_at(Cx, 6)))) andalso
            al_truthy(xav_a64_csp_tag0_p(B_2, al_at(Cx, 6)))) of
            true -> xav_a64_csp_gset(St, D, xav_a64_csp_csel_tok(A_2, tag0, al_at(Cx, 6)));
            false -> xav_a64_csp_step_mem(St, Ins, J, Cx)
        end;
        AlCase_3 when AlCase_3 =:= 'orr-r-lsl'; AlCase_3 =:= 'add-r-lsl'; AlCase_3 =:= 'sub-r-lsl'; AlCase_3 =:= 'eor-r-lsl'; AlCase_3 =:= 'and-r-lsl' -> A_3 = xav_a64_csp_gtok(St, xav_i2(Ins), nil),
        B_3 = xav_a64_csp_gtok(St, xav_i3(Ins), nil),
        Sh = xav_i4(Ins),
        case ((not al_truthy(xav_a64_csp_frame_tok_p(A_3))) andalso
            (not al_truthy(xav_a64_csp_frame_tok_p(B_3))) andalso
            (not al_truthy(xav_a64_csp_tc_tok_p(A_3))) andalso
            (not al_truthy(xav_a64_csp_tc_tok_p(B_3))) andalso
            (not al_truthy(xav_a64_csp_ptr_src_p(A_3, al_at(Cx, 2), al_at(Cx, 6)))) andalso
            (not al_truthy(xav_a64_csp_ptr_src_p(B_3, al_at(Cx, 2), al_at(Cx, 6)))) andalso
            al_truthy(fixnump(Sh)) andalso
            (Sh >= 0) andalso
            (Sh < 64)) of
            true ->
                case (((Op =:= 'add-r-lsl') orelse (Op =:= 'sub-r-lsl')) andalso
                    (is_list(A_3) andalso A_3 =/= []) andalso
                    (al_car(A_3) =:= k) andalso
                    (is_list(B_3) andalso B_3 =/= []) andalso
                    (al_car(B_3) =:= k) andalso
                    (Sh < 60)) of
                    true -> xav_a64_csp_gset(
                        St,
                        D,
                        al_cons(k, case (Op =:= 'add-r-lsl') of
                            true -> al_wrap((al_cdr(A_3) + al_wrap((al_cdr(B_3) bsl (Sh band 63)))));
                            false -> al_wrap((al_cdr(A_3) - al_wrap((al_cdr(B_3) bsl (Sh band 63)))))
                        end)
                    );
                    false -> case (((Sh >= 3) orelse al_truthy(xav_a64_csp_tag0_p(B_3, al_at(Cx, 6)))) andalso
                        ((Op =:= 'and-r-lsl') orelse al_truthy(xav_a64_csp_tag0_p(A_3, al_at(Cx, 6))))) of
                        true -> xav_a64_csp_gset(St, D, tag0);
                        false -> xav_a64_csp_step_mem(St, Ins, J, Cx)
                    end
                end;
            false -> xav_a64_csp_step_mem(St, Ins, J, Cx)
        end;
        AlCase_4 when AlCase_4 =:= 'and-bm'; AlCase_4 =:= 'orr-bm'; AlCase_4 =:= 'eor-bm' -> C_1 = xav_a64_csp_gtok(St, xav_i2(Ins), nil),
        case ((Op =:= 'and-bm') andalso
            (not al_truthy(xav_a64_csp_frame_tok_p(C_1))) andalso
            (not al_truthy(xav_a64_csp_tc_tok_p(C_1))) andalso
            (not al_truthy(xav_a64_csp_ptr_src_p(C_1, al_at(Cx, 2), al_at(Cx, 6)))) andalso
            al_truthy(fixnump(xav_i3(Ins))) andalso
            al_truthy(fixnump(xav_i4(Ins))) andalso
            (xav_i3(Ins) > 0) andalso
            (xav_i3(Ins) =< 61) andalso
            (xav_i4(Ins) < xav_i3(Ins))) of
            true -> xav_a64_csp_gset(St, D, tag0);
            false -> case ((is_list(C_1) andalso C_1 =/= []) andalso
                (al_car(C_1) =:= k) andalso
                (xav_i3(Ins) =:= 0) andalso
                al_truthy(fixnump(xav_i4(Ins))) andalso
                (xav_i4(Ins) >= 0) andalso
                (xav_i4(Ins) < 60)) of
                true -> M = al_wrap((al_wrap((1 bsl (al_wrap((xav_i4(Ins) + 1)) band 63))) - 1)),
                xav_a64_csp_gset(
                    St,
                    D,
                    al_cons(k, case Op of
                        'and-bm' -> (al_cdr(C_1) band M);
                        'orr-bm' -> ((al_cdr(C_1) band al_wrap((-1 - M))) bor M);
                        _ -> (al_cdr(C_1) bxor M)
                    end)
                );
                false -> xav_a64_csp_step_mem(St, Ins, J, Cx)
            end
        end;
        AlCase_5 when AlCase_5 =:= 'orr-r'; AlCase_5 =:= 'eor-r'; AlCase_5 =:= 'and-r'; AlCase_5 =:= madd; AlCase_5 =:= msub; AlCase_5 =:= 'neg-r'; AlCase_5 =:= lslv -> S1 = xav_a64_csp_step_tag0(St, Ins, D, al_at(Cx, 2), al_at(Cx, 6)),
        case (S1 =:= nil orelse S1 =:= []) of
            true -> xav_a64_csp_step_mem(St, Ins, J, Cx);
            false -> S1
        end;
        movk -> C_2 = xav_a64_csp_gtok(St, D, nil),
        xav_a64_csp_gset(
            St,
            D,
            case ((is_list(C_2) andalso C_2 =/= []) andalso (al_car(C_2) =:= k)) of
                true -> al_cons(k, (al_wrap((al_cdr(C_2) - (al_cdr(C_2) band al_wrap((65535 bsl (al_wrap((16 * xav_i3(Ins))) band 63)))))) bor al_wrap((xav_i2(Ins) bsl (al_wrap((16 * xav_i3(Ins))) band 63)))));
                false -> case al_truthy(xav_a64_csp_frame_tok_p(C_2)) of
                    true -> fpu;
                    false -> case al_truthy(xav_a64_csp_tc_tok_p(C_2)) of
                        true -> tcu;
                        false -> case al_truthy(xav_a64_csp_ptr_src_p(C_2, al_at(Cx, 2), al_at(Cx, 6))) of
                            true -> al_cons(dp, al_cdr(Fr));
                            false -> Fr
                        end
                    end
                end
            end
        );
        'fmov-dd' -> al_put(St, al_wrap((32 + D)), al_at(St, al_wrap((32 + xav_i2(Ins)))));
        'fmov-xd' -> xav_a64_csp_gset(St, D, al_at(St, al_wrap((32 + xav_i2(Ins)))));
        'fmov-dx' -> al_put(St, al_wrap((32 + D)), xav_a64_csp_gtok(St, xav_i2(Ins), nil));
        'v-dup-gpr' -> al_put(St, al_wrap((32 + xav_i2(Ins))), begin
    C_3 = xav_a64_csp_gtok(St, xav_i3(Ins), nil),
    case ((is_list(C_3) andalso C_3 =/= []) andalso (al_car(C_3) =:= k)) of
        true -> C_3;
        false -> case al_truthy(xav_a64_csp_frame_tok_p(C_3)) of
            true -> fpu;
            false -> case al_truthy(xav_a64_csp_tc_tok_p(C_3)) of
                true -> tcu;
                false -> case al_truthy(xav_a64_csp_ptr_src_p(C_3, al_at(Cx, 2), al_at(Cx, 6))) of
                    true -> al_cons(dp, al_cdr(Fr));
                    false -> Fr
                end
            end
        end
    end
end);
        AlCase_6 when AlCase_6 =:= bl; AlCase_6 =:= blr -> Ci = al_map_get_or(al_at(Cx, 1), J, [8, 8, true]),
        S3 = xav_a64_csp_step_call(
            St,
            J,
            al_nth(0, Ci),
            al_nth(1, Ci),
            al_nth(2, Ci),
            al_at(Cx, 2),
            al_at(Cx, 3),
            al_map_get_or(al_at(Cx, 5), J, #{})
        ),
        case ((Op =:= bl) andalso al_truthy(xav_a64_csp_rt_val_ret_p(xav_i1(Ins)))) of
            true -> al_put(S3, 0, gcok);
            false -> S3
        end;
        'stp-pre' -> xav_a64_csp_step_stp_pre(St, Ins);
        'ldp-post' -> xav_a64_csp_step_ldp_post(St, Ins, J, Cx);
        AlCase_7 when AlCase_7 =:= 'add-ext'; AlCase_7 =:= 'sub-ext' -> case (D =:= 31) of
            true ->
                al_put(St, 31, xav_a64_csp_tadd_r(
    xav_a64_csp_gtok(St, xav_i2(Ins), true),
    xav_a64_csp_gtok(St, xav_i3(Ins), nil),
    (Op =:= 'sub-ext'),
    unk,
    al_at(Cx, 6)
));
            false ->
                Src_1 = xav_a64_gpr_val_read_mask(Ins),
                xav_a64_csp_write_fresh(
                    St,
                    xav_a64_gpr_write_mask(Ins),
                    0,
                    J,
                    Src_1,
                    xav_a64_csp_mask_ptr_p(St, Src_1, 0, al_at(Cx, 2), al_at(Cx, 6))
                )
        end;
        _ -> xav_a64_csp_step_mem(St, Ins, J, Cx)
    end.

%% State after instruction `ins` at `j` with its checked def anchors applied: each `(token slot . root-p)` writes the token
%% into the slot (the anchor of an identity-class root first drops the name from every older copy).
%% An anchor on a register move or frame reload (xav-a64-csp-copy-src) also names the copied bits: when the source held a fresh word `(i . J)`, every copy of
%% that word takes the value's token (a pass may compute a value into a scratch register and move it to the RA's
%% register later, keeping a copy); when the source holds another AIR value, the move copies that value and the anchor
%% claim is dropped (conservative: the claimed value is then just not held there).
% local
% -spec xav_a64_csp_step(list(), list(), integer(), list()) -> list().
xav_a64_csp_step(St, Ins, J, Cx) ->
    S0 = xav_a64_csp_step_raw(St, Ins, J, Cx),
    Nm = al_map_get_or(al_at(Cx, 4), J, nil),
    S1 = case (Nm =:= nil orelse Nm =:= []) of
        true -> S0;
        false ->
            xav_list_fold(
                fun(S, Pr) -> xav_a64_csp_subst_tok(xav_a64_csp_kill(S, al_cdr(al_cdr(Pr)), al_at(Cx, 6)), al_car(Pr), al_cdr(Pr)) end,
                S0,
                Nm
            )
    end,
    xav_list_fold(
        fun(S_1, D) -> Sl = al_car(al_cdr(D)),
            Src = xav_a64_csp_copy_src(St, Ins, Sl),
            Tk = case (al_truthy(xav_a64_csp_tag0_p(al_at(S0, Sl), al_at(Cx, 6))) andalso
                al_pairp(al_car(D)) andalso
                al_truthy(member(al_car(al_car(D)), [v, w]))) of
                true -> al_cons(f0, al_cdr(al_car(D)));
                false -> al_car(D)
            end,
            case (al_truthy(xav_a64_csp_frame_tok_p(al_at(S0, Sl))) orelse
                al_truthy(xav_a64_csp_tc_tok_p(al_at(S0, Sl)))) of
                true -> S_1;
                false -> case al_pairp(xav_a64_csp_tnames(Src)) of
                    true -> S_1;
                    false -> case ((is_list(Src) andalso Src =/= []) andalso (al_car(Src) =:= i)) of
                        true -> xav_a64_csp_subst_tok(
                            al_put(xav_a64_csp_kill_if(S_1, al_cdr(al_car(D)), al_cdr(al_cdr(D)), al_at(Cx, 6)), Sl, Tk),
                            Src,
                            Tk
                        );
                        false -> al_put(xav_a64_csp_kill_if(S_1, al_cdr(al_car(D)), al_cdr(al_cdr(D)), al_at(Cx, 6)), Sl, Tk)
                    end
                end
            end end,
        S1,
        al_map_get_or(al_at(Cx, 0), J, nil)
    ).

%% `st` with the value name `nm` dropped from every word (a def anchor of `nm` redefines it: older copies hold an older
%% instance's bits, preserving `fxk`/`gcok` GC-safety when the last name of a GC-safe token is dropped).
% local
% -spec xav_a64_csp_kill(list(), any(), map()) -> list().
xav_a64_csp_kill(St, Nm, Gcs) ->
    Rn = fun(X) -> case al_truthy(xav_a64_csp_tok_has_p(X, Nm)) of
            true ->
                R = xav_a64_csp_tmk(
                    al_car(X),
                    xav_list_fold(
                        fun(A, N) -> case (N =:= Nm) of
                                true -> A;
                                false -> al_cons(N, A)
                            end end,
                        nil,
                        xav_a64_csp_tnames(X)
                    )
                ),
                case (not (R =:= unk)) of
                    true -> R;
                    false -> case al_truthy(xav_a64_csp_gc_safe_p(X, Gcs)) of
                        true -> gcok;
                        false -> unk
                    end
                end;
            false -> X
        end end,
    S1 = xav_a64_csp_st_map_regs(St, 0, Rn),
    M0 = al_at(S1, 64),
    M1 = al_map_fold(fun(M, K, T1) -> T2 = Rn(T1),
    case (T2 =:= T1) of
        true -> M;
        false -> al_put(M, K, T2)
    end end, M0, M0),
    case (M1 =:= M0) of
        true -> S1;
        false -> al_put(S1, 64, M1)
    end.

%% `st` with `nm` dropped (xav-a64-csp-kill) when `kill-p` (an anchor of the identity class's root itself; a copy's
%% anchor names the same bits).
% local
% -spec xav_a64_csp_kill_if(list(), any(), any(), map()) -> list().
xav_a64_csp_kill_if(St, Nm, KillP, Gcs) ->
    case al_truthy(KillP) of
        true -> xav_a64_csp_kill(St, Nm, Gcs);
        false -> St
    end.

%% `st` with every word holding token `from` set to `to`.
% local
% -spec xav_a64_csp_subst_tok(list(), any(), any()) -> list().
xav_a64_csp_subst_tok(St, From, To) ->
    Rn = fun(X) -> case (X =:= From) of
            true -> To;
            false -> X
        end end,
    S1 = xav_a64_csp_st_map_regs(St, 0, Rn),
    M0 = al_at(S1, 64),
    M1 = al_map_fold(fun(M, K, T1) -> T2 = Rn(T1),
    case (T2 =:= T1) of
        true -> M;
        false -> al_put(M, K, T2)
    end end, M0, M0),
    case (M1 =:= M0) of
        true -> S1;
        false -> al_put(S1, 64, M1)
    end.

%% Token a copying instruction `ins` copies in state `st`: the source of a register move, or the frame word of an 8-byte
%% load through a frame address (a reload); nil for any other instruction.
% local
% -spec xav_a64_csp_copy_src(list(), list(), integer()) -> any().
xav_a64_csp_copy_src(St, Ins, Sl) ->
    case al_car(Ins) of
        'mov-rr' -> xav_a64_csp_gtok(St, xav_i2(Ins), true);
        AlCase_1 when AlCase_1 =:= 'fmov-xd'; AlCase_1 =:= 'fmov-dd' -> al_at(St, al_wrap((32 + xav_i2(Ins))));
        'fmov-dx' -> xav_a64_csp_gtok(St, xav_i2(Ins), nil);
        AlCase_2 when AlCase_2 =:= 'ldur-x'; AlCase_2 =:= 'ldr-x'; AlCase_2 =:= 'ldur-d'; AlCase_2 =:= 'ldr-d' -> B = xav_a64_csp_gtok(St, xav_i2(Ins), true),
        case ((is_list(B) andalso B =/= []) andalso
            (al_car(B) =:= f) andalso
            al_truthy(fixnump(xav_i3(Ins)))) of
            true -> al_map_get_or(al_at(St, 64), al_wrap((al_cdr(B) + al_car(al_cdr(xav_a64_csp_load_span(Ins))))), al_at(St, 65));
            false -> nil
        end;
        'ldp-off' -> B_1 = xav_a64_csp_gtok(St, xav_i3(Ins), true),
        case ((is_list(B_1) andalso B_1 =/= []) andalso
            (al_car(B_1) =:= f) andalso
            al_truthy(fixnump(xav_i4(Ins)))) of
            true ->
                Lo = al_wrap((al_cdr(B_1) + al_car(al_cdr(xav_a64_csp_load_span(Ins))))),
                case (Sl =:= xav_i1(Ins)) of
                    true -> al_map_get_or(al_at(St, 64), Lo, al_at(St, 65));
                    false -> case (Sl =:= xav_i2(Ins)) of
                        true -> al_map_get_or(al_at(St, 64), al_wrap((Lo + 8)), al_at(St, 65));
                        false -> nil
                    end
                end;
            false -> nil
        end;
        _ -> nil
    end.

%% Leader flags of v[i, n): index 0, every label and every instruction after a branch, return or trap.
% local
% -spec xav_a64_csp_leaders(list(), integer(), integer(), boolean(), list()) -> list().
xav_a64_csp_leaders(V, I, N, PrevBr, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ld = case (I =:= 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case PrevBr of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            (al_car(al_at(V, I)) =:= lbl)
                    end
            end,
            xav_a64_csp_leaders(
                V,
                al_wrap((I + 1)),
                N,
                xav_a64_csp_br_p(al_at(V, I)),
                case al_truthy(Ld) of
                    true -> al_cons(I, Acc);
                    false -> Acc
                end
            )
    end.

%% Machine CFG of `v`: `(vec starts ends block-of-index succs preds refs)` over the basic blocks starting at the leaders
%% (successors: fallthrough, local branch targets, and for `br` the arm labels of its jump table among the entry's
%% manifests `jl`, xav-a64-csp-br-table); `refs` is the set of every atom an instruction operand or a jump table names
%% (the labels a block without predecessors may still be entered through).
% local
% -spec xav_a64_csp_cfg(list(), any()) -> list().
xav_a64_csp_cfg(V, Jl) ->
    N = al_len(V),
    Sv = al_apply(vec, xav_a64_csp_leaders(V, 0, N, nil, nil)),
    Nb = al_len(Sv),
    Ev = al_apply(vec, xav_a64_csp_ends(Sv, 1, Nb, N, nil)),
    Bo = xav_a64_csp_range_vec(xav_a64_csp_blk_ranges(Sv, Ev, al_wrap((Nb - 1)), nil), N),
    Lm = xav_a64_csp_lbl_map(V, 0, N, #{}),
    Su = al_apply(vec, xav_a64_csp_succ_list(V, Sv, Ev, Bo, Lm, Jl, 0, Nb, nil)),
    al_vec([
        Sv,
        Ev,
        Bo,
        Su,
        al_apply(vec, xav_a64_csp_map_list(xav_a64_csp_preds(Su, 0, Nb, #{}), al_wrap((Nb - 1)), nil, nil)),
        xav_a64_csp_atoms(Jl, xav_a64_csp_op_atoms(V, 0, N, #{}))
    ]).

%% `m` with every atom of the operands of the non-label instructions of v[i, n).
% local
% -spec xav_a64_csp_op_atoms(list(), integer(), integer(), map()) -> map().
xav_a64_csp_op_atoms(V, I, N, M) ->
    case (I >= N) of
        true -> M;
        false -> case (al_car(al_at(V, I)) =:= lbl) of
            true -> xav_a64_csp_op_atoms(V, al_wrap((I + 1)), N, M);
            false -> xav_a64_csp_op_atoms(V, al_wrap((I + 1)), N, xav_a64_csp_atoms(al_cdr(al_at(V, I)), M))
        end
    end.

%% `m` with every string and fixnum atom of the tree `x`.
% local
% -spec xav_a64_csp_atoms(any(), map()) -> map().
xav_a64_csp_atoms(X, M) ->
    case (is_list(X) orelse al_truthy(fixnump(X))) of
        true -> al_put(M, X, true);
        false -> case (is_list(X) andalso X =/= []) of
            true -> xav_a64_csp_atoms(al_cdr(X), xav_a64_csp_atoms(al_car(X), M));
            false -> M
        end
    end.

%% Block end indices (exclusive): the next leader, `n` for the last block.
% local
% -spec xav_a64_csp_ends(list(), integer(), integer(), integer(), list()) -> list().
xav_a64_csp_ends(Sv, I, Nb, N, Acc) ->
    case (I > Nb) of
        true -> lists:reverse(Acc);
        false ->
            xav_a64_csp_ends(
                Sv,
                al_wrap((I + 1)),
                Nb,
                N,
                al_cons(case (I < Nb) of
                    true -> al_at(Sv, I);
                    false -> N
                end, Acc)
            )
    end.

%% Ascending `(start end bid)` ranges of the blocks 0 .. `b`, onto `acc` (for the block-of-index vector).
% local
% -spec xav_a64_csp_blk_ranges(list(), list(), integer(), list()) -> list().
xav_a64_csp_blk_ranges(Sv, Ev, B, Acc) ->
    case (B < 0) of
        true -> Acc;
        false -> xav_a64_csp_blk_ranges(Sv, Ev, al_wrap((B - 1)), al_cons([al_at(Sv, B), al_at(Ev, B), B], Acc))
    end.

%% Successor lists of blocks [b, nb).
% local
% -spec xav_a64_csp_succ_list(list(), list(), list(), list(), map(), any(), integer(), integer(), list()) -> list().
xav_a64_csp_succ_list(V, Sv, Ev, Bo, Lm, Jl, B, Nb, Acc) ->
    case (B >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Li = al_at(V, al_wrap((al_at(Ev, B) - 1))),
            Tgt = xav_a64_csp_br_tgt(Li),
            Ti = case (Tgt =:= nil orelse Tgt =:= []) of
                true -> -1;
                false -> al_map_get_or(Lm, Tgt, -1)
            end,
            S1 = case (al_truthy(xav_a64_csp_uncond_p(Li)) orelse (al_wrap((B + 1)) >= Nb)) of
                true -> nil;
                false -> [al_wrap((B + 1))]
            end,
            S2 = case (Ti >= 0) of
                true -> al_cons(al_at(Bo, Ti), S1);
                false -> S1
            end,
            S3 = case (al_car(Li) =:= br) of
                true ->
                    xav_list_fold(
                        fun(A, L) -> case maps:is_key(L, Lm) of
                                true -> al_cons(al_at(Bo, maps:get(L, Lm, nil)), A);
                                false -> A
                            end end,
                        S2,
                        xav_a64_csp_br_table(V, al_wrap((al_at(Ev, B) - 2)), al_at(Sv, B), Jl)
                    );
                false -> S2
            end,
            xav_a64_csp_succ_list(V, Sv, Ev, Bo, Lm, Jl, al_wrap((B + 1)), Nb, al_cons(S3, Acc))
    end.

%% Arm labels of the jump table a `br` dispatches through: the table named by the nearest `adr-lbl` of a jump-table
%% label in its block (v[j] back to the block start `s`), every label of every table `jl` when none is found.
% local
% -spec xav_a64_csp_br_table(list(), integer(), integer(), any()) -> list().
xav_a64_csp_br_table(V, J, S, Jl) ->
    case (J < S) of
        true -> xav_a64_csp_jt_lbls(Jl, nil);
        false -> case (al_truthy(member(al_car(al_at(V, J)), ['adr-lbl', 'adr-lbl-add'])) andalso
            is_list(xav_i2(al_at(V, J)))) of
            true -> T1 = xav_list_fold(
                fun(Acc, Tb) -> case ((Acc =:= nil orelse Acc =:= []) andalso
                        (is_list(Tb) andalso Tb =/= []) andalso
                        (al_car(Tb) =:= xav_i2(al_at(V, J)))) of
                        true -> Tb;
                        false -> Acc
                    end end,
                nil,
                case (is_list(Jl) andalso Jl =/= []) of
                    true -> Jl;
                    false -> nil
                end
            ),
            case (is_list(T1) andalso T1 =/= []) of
                true -> xav_a64_csp_jt_lbls(al_cdr(T1), nil);
                false -> xav_a64_csp_jt_lbls(Jl, nil)
            end;
            false -> xav_a64_csp_br_table(V, al_wrap((J - 1)), S, Jl)
        end
    end.

%% Predecessor lists (a `bid -> list` map) from the successor lists.
% local
% -spec xav_a64_csp_preds(list(), integer(), integer(), map()) -> map().
xav_a64_csp_preds(Su, B, Nb, Pm) ->
    case (B >= Nb) of
        true -> Pm;
        false ->
            xav_a64_csp_preds(
                Su,
                al_wrap((B + 1)),
                Nb,
                xav_list_fold(fun(P, S) -> al_put(P, S, al_cons(B, al_map_get_or(P, S, nil))) end, Pm, al_at(Su, B))
            )
    end.

%% Local labels named by the entry's jump-table manifests (any string inside them).
% local
% -spec xav_a64_csp_jt_lbls(any(), list()) -> list().
xav_a64_csp_jt_lbls(X, Acc) ->
    case is_list(X) of
        true -> al_cons(X, Acc);
        false -> case (is_list(X) andalso X =/= []) of
            true -> xav_a64_csp_jt_lbls(al_cdr(X), xav_a64_csp_jt_lbls(al_car(X), Acc));
            false -> Acc
        end
    end.

%% Rename alists, in application order, for the CFG edge ending at index `j - 1` (owner `o`) into the start of AIR block
%% `bid` (`ax` = `(vec af fparams-layout owners aliases hot-map machine-vector param-registers tc-params gc-names consts)`): the edge
%% arguments of the owner block's edge to `bid`
%% become the block's parameters when the owner is its terminator or the last of its instructions with code, through a
%% chain of codeless blocks when the owner block reaches `bid` only through them (their code fused away, so the machine
%% edge skips them). When the owner block reaches `bid` by no such path but has a single successor and the edge leaves the
%% owner's range (target owner `tw`), the edge goes to that successor (a pass may own its entry label by another block,
%% such as a shrink-wrapped loop header). From the prologue into the entry block the function parameters' entry
%% registers become the parameters.
% local
% -spec xav_a64_csp_edge_ren(list(), any(), integer(), any()) -> list().
xav_a64_csp_edge_ren(Ax, O, Bid, Tw) ->
    Af = al_at(Ax, 0),
    case ((O =:= nil orelse O =:= []) andalso (Bid =:= 0)) of
        true -> [al_at(Ax, 1)];
        false -> case (O =:= nil orelse O =:= []) of
            true -> Ch = xav_a64_csp_edge_path(Ax, 0, Bid, 4),
            case (Ch =:= none) of
                true -> nil;
                false -> Ch
            end;
            false -> case (not ((is_tuple(O) andalso element(1, O) =:= al_vec) andalso
                (not al_truthy(al_at(O, 3))) andalso
                al_truthy(begin
                    Ni = al_len(al_at(al_at(al_at(Af, 10), al_at(O, 0)), 6)),
                    case (not (al_at(O, 0) =:= Bid)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (al_at(O, 1) =:= Ni) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xav_a64_csp_empty_between_p(
                                        al_at(Ax, 4),
                                        al_at(O, 0),
                                        al_wrap((al_at(O, 1) + 1)),
                                        al_wrap((Ni + 1))
                                    )
                            end
                    end
                end))) of
                true -> nil;
                false -> Ch_1 = xav_a64_csp_edge_path(Ax, al_at(O, 0), Bid, 4),
                Es = al_at(al_at(Af, 7), al_at(O, 0)),
                One = ((Ch_1 =:= none) andalso
                    (is_list(Es) andalso Es =/= []) andalso
                    al_null(al_cdr(Es)) andalso
                    (not (Tw =:= O))),
                case (not (Ch_1 =:= none)) of
                    true -> Ch_1;
                    false -> case al_truthy(One) of
                        true -> C2 = xav_a64_csp_edge_path(Ax, al_at(O, 0), al_car(al_car(Es)), 4),
                        case (C2 =:= none) of
                            true -> nil;
                            false -> C2
                        end;
                        false -> xav_a64_csp_pred_edge_ren(Ax, al_at(O, 0), Bid)
                    end
                end
            end
        end
    end.

%% Rename alists of the AIR path from block `x` to block `bid`: the direct edge, else the shortest path through codeless
%% blocks (breadth first, each block once), or `none`.
% local
% -spec xav_a64_csp_edge_path(list(), integer(), integer(), integer()) -> any().
xav_a64_csp_edge_path(Ax, X, Bid, Fuel) ->
    xav_a64_csp_edge_paths(Ax, X, Bid).

%% Breadth-first search of xav-a64-csp-edge-path over the frontier `cur` (next frontier `nxt`, `par` mapping each reached
%% block to `(parent . edge-args)`, `k` blocks visited).
% local
% -spec xav_a64_csp_edge_bfs(list(), integer(), list(), list(), map(), integer()) -> any().
xav_a64_csp_edge_bfs(Ax, Bid, Cur, Nxt, Par, K) ->
    case ((Cur =:= nil orelse Cur =:= []) andalso (Nxt =:= nil orelse Nxt =:= [])) of
        true -> none;
        false -> case (Cur =:= nil orelse Cur =:= []) of
            true -> xav_a64_csp_edge_bfs(Ax, Bid, lists:reverse(Nxt), nil, Par, K);
            false -> case (K > 256) of
                true -> none;
                false -> Af = al_at(Ax, 0),
                U = al_car(Cur),
                Es = al_at(al_at(Af, 7), U),
                Hit = xav_a64_csp_alist(Bid, Es),
                case (is_list(Hit) andalso Hit =/= []) of
                    true -> xav_a64_csp_edge_chain(Ax, Par, U, [xav_a64_csp_edges_ren(Ax, Es, Bid)]);
                    false ->
                        R = xav_list_fold(
                            fun(Acc, E2) -> case (maps:is_key(al_car(E2), al_car(Acc)) orelse
                                    (not al_truthy(xav_a64_csp_codeless_p(Ax, al_car(E2), 0)))) of
                                    true -> Acc;
                                    false -> [al_put(al_car(Acc), al_car(E2), al_cons(U, al_cdr(E2))) | al_cons(al_car(E2), al_cdr(Acc))]
                                end end,
                            al_cons(Par, Nxt),
                            Es
                        ),
                        xav_a64_csp_edge_bfs(Ax, Bid, al_cdr(Cur), al_cdr(R), al_car(R), al_wrap((K + 1)))
                end
            end
        end
    end.

%% True when the hot ranges of block `bid` from position `i` through its terminator hold labels and unconditional
%% branches only (`ax` slot 5: the machine vector): a block whose code a pass threaded or fused away, or whose only code
%% is the jump a threaded branch skips (no data effect lies on the skipped path).
% local
% -spec xav_a64_csp_codeless_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_codeless_p(Ax, Bid, I) ->
    Ni = al_len(al_at(al_at(al_at(al_at(Ax, 0), 10), Bid), 6)),
    H = al_map_get_or(al_at(Ax, 4), xav_a64_csp_pk(Bid, I), nil),
    case (I > Ni) of
        true -> true;
        false -> case ((is_list(H) andalso H =/= []) andalso
            (not al_truthy(xav_a64_csp_lbls_only_p(al_at(Ax, 5), al_nth(0, H), al_nth(1, H))))) of
            true -> nil;
            false -> xav_a64_csp_codeless_p(Ax, Bid, al_wrap((I + 1)))
        end
    end.

%% True when v[s, e) holds labels and unconditional `b` branches only.
% local
% -spec xav_a64_csp_lbls_only_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_lbls_only_p(V, S, E) ->
    case (S >= E) of
        true -> true;
        false -> case (not al_truthy(member(al_car(al_at(V, S)), [lbl, b]))) of
            true -> nil;
            false -> xav_a64_csp_lbls_only_p(V, al_wrap((S + 1)), E)
        end
    end.

%% Rename alist of the edges `es` into block `bid`: the first edge's, plus the register-specific pairs of every further
%% edge to `bid` (a two-way branch into one block with different arguments: the register holding an argument decides, or
%% a fresh word there, the branchless select of the two, `(sel . 0)`).
% local
% -spec xav_a64_csp_edges_ren(list(), list(), integer()) -> list().
xav_a64_csp_edges_ren(Ax, Es, Bid) ->
    Ps = al_at(al_at(al_at(al_at(Ax, 0), 10), Bid), 2),
    N = xav_a64_csp_edges_to(Es, Bid, 0),
    Al = al_car(xav_list_fold(
    fun(Acc, E) -> case (not (al_car(E) =:= Bid)) of
            true -> Acc;
            false -> case (not al_truthy(al_cdr(Acc))) of
                true -> al_cons(xav_a64_csp_arg_ren(al_cdr(E), Ps, al_car(Acc), Ax, (N =:= 1)), true);
                false -> al_cons(xav_a64_csp_arg_ren(al_cdr(E), Ps, al_car(Acc), Ax, nil), true)
            end
        end end,
    [nil],
    Es
)),
    case (N > 1) of
        true -> xav_a64_csp_add_sel_pairs(Al);
        false -> Al
    end.

%% Number of the edges of `es` into block `bid`, plus `k`.
% local
% -spec xav_a64_csp_edges_to(list(), integer(), integer()) -> integer().
xav_a64_csp_edges_to(Es, Bid, K) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> K;
        false -> case (al_car(al_car(Es)) =:= Bid) of
            true -> xav_a64_csp_edges_to(al_cdr(Es), Bid, al_wrap((K + 1)));
            false -> xav_a64_csp_edges_to(al_cdr(Es), Bid, K)
        end
    end.

%% Rename chain from the search root to block `u` (parents `par`), followed by the alists `tail`.
% local
% -spec xav_a64_csp_edge_chain(list(), map(), integer(), list()) -> list().
xav_a64_csp_edge_chain(Ax, Par, U, Tail) ->
    P = al_map_get_or(Par, U, [-1]),
    case (al_car(P) < 0) of
        true -> Tail;
        false ->
            xav_a64_csp_edge_chain(
                Ax,
                Par,
                al_car(P),
                al_cons(xav_a64_csp_edges_ren(Ax, al_at(al_at(al_at(Ax, 0), 7), al_car(P)), U), Tail)
            )
    end.

%% `st` renamed by each alist of `chain` in turn (xav-a64-csp-rename).
% local
% -spec xav_a64_csp_rename_chain(list(), list(), map()) -> list().
xav_a64_csp_rename_chain(St, Chain, Gcs) ->
    xav_list_fold(fun(S1, Pairs) -> xav_a64_csp_rename(S1, Pairs, Gcs) end, St, Chain).

%% `((v . arg) . (v . param))` pairs of edge arguments `as` and block parameters `ps` (variable arguments only, each
%% argument through the alias map, `ax` slot 3), as `(slot . pair)` for a parameter whose entry register the binding
%% records (`ax` slot 6, xav-a64-csp-param-locs): that register takes the parameter's name, and every other copy of the
%% argument too when the edge is the only one from its block into the target (`uniq`; of a two-way branch into one
%% block with different arguments only the register can tell which edge ran); a constant argument (`ax` slot 9) of a
%% GC-safe parameter (slot 8) also matches a register holding any GC-safe word.
% local
% -spec xav_a64_csp_arg_ren(any(), list(), list(), list(), boolean()) -> list().
xav_a64_csp_arg_ren(As, Ps, Acc, Ax, Uniq) ->
    case ((not (is_list(As) andalso As =/= [])) orelse (Ps =:= nil orelse Ps =:= [])) of
        true -> Acc;
        false ->
            xav_a64_csp_arg_ren(
                al_cdr(As),
                al_cdr(Ps),
                case is_atom(al_car(As)) of
                    true ->
                        Al = al_at(Ax, 3),
                        Fa = xav_a64_csp_root(Al, al_str(al_car(As)), 16),
                        Tp = xav_a64_csp_root(Al, al_car(al_car(Ps)), 16),
                        Sl = al_map_get_or(al_at(Ax, 6), al_car(al_car(Ps)), -1),
                        Kw = al_map_get_or(al_at(Ax, 9), Fa, nil),
                        Acc0 = case al_truthy(fixnump(Kw)) of
                            true -> al_cons([al_cons(k, Kw) | al_cons(w, Tp)], Acc);
                            false -> Acc
                        end,
                        case ((not (Sl =:= -1)) andalso maps:is_key(Tp, al_at(Ax, 8))) of
                            true -> A1 = [[Sl | [al_cons(c, al_at(Ax, 8)) | al_cons(w, Tp)]] | [[Sl | [al_cons(v, Fa) | al_cons(v, Tp)]] | al_cons([Sl | [al_cons(w, Fa) | al_cons(w, Tp)]], Acc0)]],
                            case al_truthy(Uniq) of
                                true -> [[al_cons(v, Fa) | al_cons(v, Tp)] | al_cons([al_cons(w, Fa) | al_cons(w, Tp)], A1)];
                                false -> A1
                            end;
                            false -> case (not (Sl =:= -1)) of
                                true -> A1_1 = [[Sl | [al_cons(v, Fa) | al_cons(v, Tp)]] | al_cons([Sl | [al_cons(w, Fa) | al_cons(w, Tp)]], Acc0)],
                                case al_truthy(Uniq) of
                                    true -> [[al_cons(v, Fa) | al_cons(v, Tp)] | al_cons([al_cons(w, Fa) | al_cons(w, Tp)], A1_1)];
                                    false -> A1_1
                                end;
                                false -> [[al_cons(v, Fa) | al_cons(v, Tp)] | al_cons([al_cons(w, Fa) | al_cons(w, Tp)], Acc0)]
                            end
                        end;
                    false -> Acc
                end,
                Ax,
                Uniq
            )
    end.

%% Entry rename of the function parameters `fparams`: GPR-class parameters arrive in `x0..x7`, `f64`/`f32` ones in
%% `d0..d7` (0..7) and `d16..d23` (8..15, raw-f64-v2 ABI), in order (others stay unbound or on the caller stack).
% local
% -spec xav_a64_csp_param_ren(list(), integer(), integer(), list(), map()) -> list().
xav_a64_csp_param_ren(Ps, G, F, Acc, Eqv) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            Ty = al_cdr(al_car(Ps)),
            FpP = member(Ty, ["f64", "f32"]),
            VecP = (Ty =:= "vec"),
            Slot = case al_truthy(VecP) of
                true -> -1;
                false -> case al_truthy(FpP) of
                    true -> case (F < 8) of
                        true -> al_wrap((32 + F));
                        false -> case (F < 16) of
                            true -> al_wrap((40 + F));
                            false -> -1
                        end
                    end;
                    false -> case (G < 8) of
                        true -> G;
                        false -> -1
                    end
                end
            end,
            xav_a64_csp_param_ren(
                al_cdr(Ps),
                case (al_truthy(FpP) orelse al_truthy(VecP)) of
                    true -> G;
                    false -> al_wrap((G + 1))
                end,
                case (al_truthy(FpP) orelse al_truthy(VecP)) of
                    true -> al_wrap((F + 1));
                    false -> F
                end,
                case (Slot >= 0) of
                    true -> al_cons([al_cons(e, Slot) | al_cons(v, xav_a64_csp_root(Eqv, al_car(al_car(Ps)), 16))], Acc);
                    false -> Acc
                end,
                Eqv
            )
    end.

%% Thread-context and Tier-2 stack words `(key . token)` of the overflow parameters `ps`: GPR parameters past the eighth
%% travel in `[x28 + 512 + 8 eidx]` (xav-a64-csp-tc-key); `f64`/`f32` parameters past the sixteenth travel on the caller
%% stack at `[x29 + 16 + 8*(f - 16)]`.
% local
% -spec xav_a64_csp_param_tc(list(), integer(), integer(), integer(), list(), map()) -> list().
xav_a64_csp_param_tc(Ps, G, F, E, Acc, Eqv) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            Ty = al_cdr(al_car(Ps)),
            FpP = member(Ty, ["f64", "f32"]),
            VecP = (Ty =:= "vec"),
            Fpv = case FpP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> VecP end,
            OverTc = case al_truthy(FpP) of
                true -> nil;
                false -> case al_truthy(VecP) of
                    true -> (F >= 8);
                    false -> (G >= 8)
                end
            end,
            Tk = al_cons(v, xav_a64_csp_root(Eqv, al_car(al_car(Ps)), 16)),
            Acc1 = case (al_truthy(FpP) andalso (F >= 16)) of
                true -> al_cons(al_cons(al_wrap((16 + al_wrap((8 * al_wrap((F - 16)))))), Tk), Acc);
                false -> case (al_truthy(OverTc) andalso (not al_truthy(VecP))) of
                    true -> al_cons(al_cons(xav_a64_csp_tc_key(al_wrap((512 + al_wrap((8 * E))))), Tk), Acc);
                    false -> Acc
                end
            end,
            xav_a64_csp_param_tc(
                al_cdr(Ps),
                case al_truthy(Fpv) of
                    true -> G;
                    false -> al_wrap((G + 1))
                end,
                case al_truthy(Fpv) of
                    true -> al_wrap((F + 1));
                    false -> F
                end,
                case al_truthy(OverTc) of
                    true ->
                        al_wrap((E + case al_truthy(VecP) of
                    true -> 2;
                    false -> 1
                end));
                    false -> E
                end,
                Acc1,
                Eqv
            )
    end.

%% The thread-context and caller incoming stack-argument words of frame map `fm` (a frame push or pop starts a new frame,
%% while the thread context and caller Tier-2 stack-argument window `[x29 + 16 ..)` stay).
% local
% -spec xav_a64_csp_tc_words(map()) -> map().
xav_a64_csp_tc_words(Fm) ->
    al_map_fold(fun(M, K, T1) -> case ((K >= 1000000) orelse (K >= 16)) of
        true -> al_put(M, K, T1);
        false -> M
    end end, #{}, Fm).

%% Frame-map key of the thread-context word `[x28 + off]` of the extra-argument area (offsets 512 up to 8704; a call
%% clobbers them), or -1.
% local
% -spec xav_a64_csp_tc_key(integer()) -> integer().
xav_a64_csp_tc_key(Off) ->
    case ((Off >= 512) andalso (Off < 8704) andalso ((Off band 7) =:= 0)) of
        true -> al_wrap((1000000 + Off));
        false -> -1
    end.

%% In-state of machine block `b`: the join of its predecessors' out-states (each renamed on an edge into the AIR block
%% that `b` starts or lies in, xav-a64-csp-edge-ren: a pass may place a block's entry label, such as a shrink-wrapped
%% loop header, inside its range), the entry state for block 0 (its parameter registers already holding the parameters' tokens,
%% so a prologue spill of a parameter stores its token), nil while no predecessor has a state.
% local
% -spec xav_a64_csp_in_state(integer(), list(), map(), list(), map(), list()) -> any().
xav_a64_csp_in_state(B, Cfg, Outs, Ax, Bstart, V) ->
    S = al_at(al_at(Cfg, 0), B),
    E = al_at(al_at(Cfg, 1), B),
    Ov = al_at(Ax, 2),
    Tw = al_at(Ov, S),
    Bid = case maps:is_key(S, Bstart) of
        true -> maps:get(S, Bstart, nil);
        false -> case ((E =:= al_wrap((S + 1))) andalso (al_car(al_at(V, S)) =:= lbl) andalso maps:is_key(E, Bstart)) of
            true -> maps:get(E, Bstart, nil);
            false -> case (is_tuple(Tw) andalso element(1, Tw) =:= al_vec) of
                true -> al_at(Tw, 0);
                false -> -1
            end
        end
    end,
    xav_list_fold(
        fun(Acc, P) -> O = al_map_get_or(Outs, P, nil),
            case (O =:= nil orelse O =:= []) of
                true -> Acc;
                false ->
                    O1 = xav_a64_csp_edge_refine(O, V, Cfg, P, B, Ax, Bid),
                    Ps = al_at(al_at(Cfg, 0), P),
                    Pe = al_at(al_at(Cfg, 1), P),
                    DupLbl = (maps:is_key(S, Bstart) andalso
                        (not maps:is_key(Ps, Bstart)) andalso
                        (Pe =:= S) andalso
                        (Pe =:= al_wrap((Ps + 1))) andalso
                        (al_car(al_at(V, Ps)) =:= lbl)),
                    Ch = case ((Bid >= 0) andalso (not al_truthy(DupLbl))) of
                        true -> xav_a64_csp_edge_ren(Ax, xav_a64_csp_edge_owner(Cfg, Ov, P, 4), Bid, Tw);
                        false -> nil
                    end,
                    R0 = case (is_list(Ch) andalso Ch =/= []) of
                        true ->
                            xav_a64_csp_bad_sel_clob(
                                O1,
                                xav_a64_csp_rename_chain(O1, Ch, al_at(Ax, 8)),
                                V,
                                Cfg,
                                P,
                                Ch,
                                al_at(Ax, 8)
                            );
                        false -> O1
                    end,
                    R = case (Bid >= 0) of
                        true -> xav_a64_csp_edge_mov_sync(R0, V, Cfg, P);
                        false -> R0
                    end,
                    case (Acc =:= nil orelse Acc =:= []) of
                        true -> R;
                        false -> xav_a64_csp_st_join(Acc, R, al_at(Ax, 8))
                    end
            end end,
        case (B =:= 0) of
            true ->
                S0 = xav_a64_csp_rename(xav_a64_csp_st_entry(), al_at(Ax, 1), al_at(Ax, 8)),
                al_put(S0, 64, xav_list_fold(fun(M, Kt) -> al_put(M, al_car(Kt), al_cdr(Kt)) end, al_at(S0, 64), al_at(Ax, 7)));
            false -> nil
        end,
        al_at(al_at(Cfg, 4), B)
    ).

%% AIR owner of the edge leaving machine block `p`: the owner of its last instruction with one, else (a block of prologue
%% code only, such as a shrink-wrap bridge pushing the frame) the edge owner of its single predecessor (`k` such steps at
%% most), else nil (the prologue).
% local
% -spec xav_a64_csp_edge_owner(list(), list(), integer(), integer()) -> any().
xav_a64_csp_edge_owner(Cfg, Ov, P, K) ->
    O = xav_a64_csp_last_owner(Ov, al_wrap((al_at(al_at(Cfg, 1), P) - 1)), al_at(al_at(Cfg, 0), P)),
    Ps = al_at(al_at(Cfg, 4), P),
    case (is_tuple(O) andalso element(1, O) =:= al_vec) of
        true -> O;
        false -> case ((K > 0) andalso (is_list(Ps) andalso Ps =/= []) andalso al_null(al_cdr(Ps))) of
            true -> xav_a64_csp_edge_owner(Cfg, Ov, al_car(Ps), al_wrap((K - 1)));
            false -> nil
        end
    end.

%% The owner of the last instruction of ov[s, j] with an AIR owner, or nil.
% local
% -spec xav_a64_csp_last_owner(list(), integer(), integer()) -> any().
xav_a64_csp_last_owner(Ov, J, S) ->
    case (J < S) of
        true -> nil;
        false -> case al_vecp(al_at(Ov, J)) of
            true -> al_at(Ov, J);
            false -> xav_a64_csp_last_owner(Ov, al_wrap((J - 1)), S)
        end
    end.

%% Apply a mid-block AIR edge rename from `j - 1` into AIR block `bid` at `j`, clobbering any wrong-operand `csel`.
% local
% -spec xav_a64_csp_mid_ren(list(), list(), integer(), integer(), list()) -> list().
xav_a64_csp_mid_ren(St, V, J, Bid, Ax) ->
    Ch = xav_a64_csp_edge_ren(Ax, al_at(al_at(Ax, 2), al_wrap((J - 1))), Bid, al_at(al_at(Ax, 2), J)),
    case (is_list(Ch) andalso Ch =/= []) of
        true ->
            xav_a64_csp_bad_sel_clob_ins(
                St,
                xav_a64_csp_rename_chain(St, Ch, al_at(Ax, 8)),
                al_at(V, al_wrap((J - 1))),
                Ch,
                al_at(Ax, 8)
            );
        false -> St
    end.

%% Out-state of block `b` from in-state `st` (mid-block AIR block starts renamed from the previous owner, a wrong-operand
%% `csel` before the start clobbered on both arms, including the `csneg` arm that renames after its step).
% local
% -spec xav_a64_csp_run_blk(list(), integer(), integer(), list(), list(), list(), map(), integer()) -> list().
xav_a64_csp_run_blk(V, J, E, St, Cx, Ax, Bstart, S) ->
    case (J >= E) of
        true -> St;
        false ->
            Bid = case (J > S) of
                true -> al_map_get_or(Bstart, J, -1);
                false -> -1
            end,
            Ins = al_at(V, J),
            case ((Bid >= 0) andalso (al_car(Ins) =:= csneg)) of
                true ->
                    St1 = xav_a64_csp_step(St, Ins, J, Cx),
                    Ch = xav_a64_csp_edge_ren(Ax, al_at(al_at(Ax, 2), al_wrap((J - 1))), Bid, al_at(al_at(Ax, 2), J)),
                    St2 = xav_a64_csp_rename_chain(St1, Ch, al_at(Ax, 8)),
                    St3 = case (is_list(Ch) andalso Ch =/= []) of
                        true -> xav_a64_csp_bad_sel_clob_ins(St1, St2, al_at(V, al_wrap((J - 1))), Ch, al_at(Ax, 8));
                        false -> St2
                    end,
                    xav_a64_csp_run_blk(V, al_wrap((J + 1)), E, St3, Cx, Ax, Bstart, S);
                false ->
                    St1_1 = case (Bid >= 0) of
                        true -> xav_a64_csp_mid_ren(St, V, J, Bid, Ax);
                        false -> St
                    end,
                    xav_a64_csp_run_blk(V, al_wrap((J + 1)), E, xav_a64_csp_step(St1_1, Ins, J, Cx), Cx, Ax, Bstart, S)
            end
    end.

%% Sweep budget of the token fixpoint: far above the loop nesting depth plus the lattice height that bound the sweeps
%% of a monotone run.
% local
% -spec xav_a64_csp_fix_sweeps() -> integer().
xav_a64_csp_fix_sweeps() ->
    4096.

%% Worklist fixpoint of block in/out states: `(vec ins outs)` (vectors over the blocks), nil when it needs more than
%% `fuel` sweeps; blocks without a reaching predecessor get the unknown state (handler and address-taken entries) once
%% the worklist drains. The states live in `bid -> state` maps and the pending blocks in a set swept in block order
%% (the emission order, close to a reverse postorder), so each step costs no copy of the block table.
% local
% -spec xav_a64_csp_fix(list(), list(), list(), list(), map(), list(), map(), map(), integer()) -> any().
xav_a64_csp_fix(V, Cfg, Cx, Ax, Bstart, Wl, Ins, Outs, Fuel) ->
    Nb = al_len(al_at(Cfg, 0)),
    xav_a64_csp_fix_run(V, Cfg, Cx, Ax, Bstart, xav_a64_csp_set_of(Wl), 0, Ins, Outs, Fuel, Nb, 0).

%% Set of the elements of `xs`.
% local
% -spec xav_a64_csp_set_of(list()) -> map().
xav_a64_csp_set_of(Xs) ->
    xav_list_fold(fun(M, X) -> al_put(M, X, true) end, #{}, Xs).

%% First pending block of `pend` in [b, nb), or -1.
% local
% -spec xav_a64_csp_next_pend(map(), integer(), integer()) -> integer().
xav_a64_csp_next_pend(Pend, B, Nb) ->
    case (B >= Nb) of
        true -> -1;
        false -> case maps:is_key(B, Pend) of
            true -> B;
            false -> xav_a64_csp_next_pend(Pend, al_wrap((B + 1)), Nb)
        end
    end.

%% Sweep loop of xav-a64-csp-fix from block `c` over the pending set `pend`; `u0` is the first block that may still
%% lack an in-state, `fuel` the sweeps left.
% local
% -spec xav_a64_csp_fix_run(list(), list(), list(), list(), map(), map(), integer(), map(), map(), integer(), integer(), integer()) -> any().
xav_a64_csp_fix_run(V, Cfg, Cx, Ax, Bstart, Pend, C, Ins, Outs, Fuel, Nb, U0) ->
    B = case (al_len(Pend) =:= 0) of
        true -> -1;
        false -> xav_a64_csp_next_pend(Pend, C, Nb)
    end,
    case (Fuel =< 0) of
        true -> nil;
        false -> case ((B < 0) andalso (al_len(Pend) > 0)) of
            true -> xav_a64_csp_fix_run(V, Cfg, Cx, Ax, Bstart, Pend, 0, Ins, Outs, al_wrap((Fuel - 1)), Nb, U0);
            false -> case (B < 0) of
                true -> U = xav_a64_csp_first_null(Ins, U0, Nb, V, Cfg),
                case (U < 0) of
                    true ->
                        al_vec([
                            al_apply(vec, xav_a64_csp_map_list(Ins, al_wrap((Nb - 1)), nil, nil)),
                            al_apply(vec, xav_a64_csp_map_list(Outs, al_wrap((Nb - 1)), nil, nil))
                        ]);
                    false ->
                        xav_a64_csp_fix_run(
                            V,
                            Cfg,
                            Cx,
                            Ax,
                            Bstart,
                            al_put(#{}, U, true),
                            U,
                            al_put(Ins, U, xav_a64_csp_st_unknown()),
                            Outs,
                            Fuel,
                            Nb,
                            al_wrap((U + 1))
                        )
                end;
                false -> Rest = maps:remove(B, Pend),
                In0 = case ((B > 0) andalso al_null(al_at(al_at(Cfg, 4), B))) of
                    true -> al_map_get_or(Ins, B, nil);
                    false -> xav_a64_csp_in_state(B, Cfg, Outs, Ax, Bstart, V)
                end,
                case (In0 =:= nil orelse In0 =:= []) of
                    true -> xav_a64_csp_fix_run(V, Cfg, Cx, Ax, Bstart, Rest, B, Ins, Outs, Fuel, Nb, U0);
                    false ->
                        O1 = xav_a64_csp_run_blk(
                            V,
                            al_at(al_at(Cfg, 0), B),
                            al_at(al_at(Cfg, 1), B),
                            In0,
                            Cx,
                            Ax,
                            Bstart,
                            al_at(al_at(Cfg, 0), B)
                        ),
                        O0 = al_map_get_or(Outs, B, nil),
                        O = case (O0 =:= nil orelse O0 =:= []) of
                            true -> O1;
                            false -> xav_a64_csp_st_join(O0, O1, al_at(Ax, 8))
                        end,
                        case ((not (O0 =:= nil orelse O0 =:= [])) andalso al_truthy(xav_a64_csp_st_eq_p(O, O0))) of
                            true -> xav_a64_csp_fix_run(V, Cfg, Cx, Ax, Bstart, Rest, B, al_put(Ins, B, In0), Outs, Fuel, Nb, U0);
                            false ->
                                xav_a64_csp_fix_run(
                                    V,
                                    Cfg,
                                    Cx,
                                    Ax,
                                    Bstart,
                                    xav_list_fold(fun(M, S) -> al_put(M, S, true) end, Rest, al_at(al_at(Cfg, 3), B)),
                                    B,
                                    al_put(Ins, B, In0),
                                    al_put(Outs, B, O),
                                    Fuel,
                                    Nb,
                                    U0
                                )
                        end
                end
            end
        end
    end.

%% First block in [i, nb) of `ins` without an in-state that may still be entered (it begins with a label some operand or
%% jump table names), or -1: a block nothing reaches (code a pass left behind an unconditional branch) gets no state
%% and is never checked, since it never runs.
% local
% -spec xav_a64_csp_first_null(map(), integer(), integer(), list(), list()) -> integer().
xav_a64_csp_first_null(Ins, I, Nb, V, Cfg) ->
    case (I >= Nb) of
        true -> -1;
        false -> case ((not maps:is_key(I, Ins)) andalso
            al_null(al_at(al_at(Cfg, 4), I)) andalso
            al_truthy(begin
                L0 = al_at(V, al_at(al_at(Cfg, 0), I)),
                ((al_car(L0) =:= lbl) andalso
                    is_list(xav_i1(L0)) andalso
                    maps:is_key(xav_i1(L0), al_at(Cfg, 5)))
            end)) of
            true -> I;
            false -> xav_a64_csp_first_null(Ins, al_wrap((I + 1)), Nb, V, Cfg)
        end
    end.

%% Slot of a register location name ("x3" -> 3, "d5" -> 37), or -1.
% local
% -spec xav_a64_csp_loc_slot(string()) -> integer().
xav_a64_csp_loc_slot(S) ->
    Rg = xav_a64_csp_reg(S),
    case (Rg =:= nil orelse Rg =:= []) of
        true -> -1;
        false -> case (al_car(Rg) =:= "x") of
            true -> case (al_cdr(Rg) < 31) of
                true -> al_cdr(Rg);
                false -> -1
            end;
            false -> al_wrap((32 + al_cdr(Rg)))
        end
    end.

%% `(kind . num)` of a register name ("x3" -> (x . 3), "d16" -> (d . 16)), or nil.
% local
% -spec xav_a64_csp_reg(string()) -> any().
xav_a64_csp_reg(S) ->
    case (al_len(S) < 2) of
        true -> nil;
        false ->
            K = al_sub(S, 0, 1),
            Ds = al_sub(S, 1, al_len(S)),
            case (((K =:= "x") orelse (K =:= "d")) andalso
                (al_len(Ds) =< 2) andalso
                al_truthy(xav_a64_csp_digits_p(Ds, 0))) of
                true -> al_cons(K, al_int(Ds));
                false -> nil
            end
    end.

%% True when `s` from `i` holds only decimal digits.
% local
% -spec xav_a64_csp_digits_p(string(), integer()) -> boolean().
xav_a64_csp_digits_p(S, I) ->
    case (I >= al_len(S)) of
        true -> true;
        false -> case ((al_at(S, I) >= 48) andalso (al_at(S, I) =< 57)) of
            true -> xav_a64_csp_digits_p(S, al_wrap((I + 1)));
            false -> nil
        end
    end.

%% Diagnostic for a store outside every prologue region at `i` (frame span `fs`, count `nn`) whose bytes touch the count
%% header or the GC footprint, or nil: no store writes the header; a footprint store is an aligned 8-byte X store whose
%% every footprint word receives nil, a `val` token or a value of unknown provenance, never a raw AIR value, a frame
%% address or a clobbered register.
% local
% -spec xav_a64_csp_body_store_err(list(), list(), integer(), integer(), any(), any(), map()) -> string() | nil.
xav_a64_csp_body_store_err(St, Ins, I, Nn, Fs, Vt, Vr) ->
    Op = al_car(Ins),
    case ((al_car(Fs) < 0) andalso (al_cdr(Fs) > -8)) of
        true -> ("@" ++ al_str(I) ++ ": store to the count header [x29 - 8] outside the prologue");
        false -> case (not ((Nn > 0) andalso (al_car(Fs) < -8) andalso (al_cdr(Fs) > al_wrap((-8 * al_wrap((Nn + 1))))))) of
            true -> nil;
            false -> case (not (al_truthy(xav_a64_csp_xstore_p(Op)) andalso ((al_wrap((0 - al_car(Fs))) band 7) =:= 0))) of
                true -> ("@" ++ al_str(I) ++ ": " ++ al_str(Op) ++ " writes a raw, partial or misaligned word into the GC slot footprint");
                false -> Bad = xav_list_fold(
                    fun(Acc, W) -> case ((not (Acc =:= nil orelse Acc =:= [])) orelse
                            (not al_truthy(xav_a64_csp_in_fp_p(al_car(W), Nn)))) of
                            true -> Acc;
                            false -> xav_a64_csp_gc_word_bad(al_cdr(W), Vt, Vr)
                        end end,
                    nil,
                    xav_a64_csp_xstore_words(St, Ins, al_car(Fs))
                ),
                case (Bad =:= nil orelse Bad =:= []) of
                    true -> nil;
                    false -> ("@" ++ al_str(I) ++ ": " ++ al_str(Op) ++ " stores " ++ Bad ++ " into a GC slot")
                end
            end
        end
    end.

%% `(off . token)` words an aligned X store `ins` of span start `lo` writes.
% local
% -spec xav_a64_csp_xstore_words(list(), list(), integer()) -> list().
xav_a64_csp_xstore_words(St, Ins, Lo) ->
    case (al_car(Ins) =:= 'stp-off') of
        true ->
            [
                al_cons(Lo, xav_a64_csp_gtok(St, xav_i1(Ins), nil)),
                al_cons(al_wrap((Lo + 8)), xav_a64_csp_gtok(St, xav_i2(Ins), nil))
            ];
        false -> [al_cons(Lo, xav_a64_csp_gtok(St, xav_i1(Ins), nil))]
    end.

%% Description of a token no GC slot may hold, or nil. A GC slot word is nil or a fixnum constant (low 3 bits clear),
%% the token of a `val` value (strong or weak, by its identity class, xav-a64-csp-val-roots), or a `b1` value (0, or 1,
%% whose tag-1 word points into page 0, outside every heap, so the collector skips it); any other token (a raw `i64`,
%% `ptr`, `f64` or vector value, a frame address, a fresh or unknown word, an entry or clobbered register, a raw
%% constant) is rejected. An AIR-free dump (`vt` nil) has no value tokens: only constants, frame addresses and
%% clobbered registers are judged.
% local
% -spec xav_a64_csp_gc_word_bad(any(), any(), map()) -> string() | nil.
xav_a64_csp_gc_word_bad(X, Vt, Vr) ->
    Ty = case (al_pairp(xav_a64_csp_tnames(X)) andalso is_map(Vt)) of
        true -> al_map_get_or(Vt, al_car(xav_a64_csp_tnames(X)), "?");
        false -> ""
    end,
    case al_truthy(xav_a64_csp_frame_tok_p(X)) of
        true -> "a frame address";
        false -> case (X =:= clob) of
            true -> "a clobbered register";
            false -> case ((X =:= gcok) orelse (X =:= fxk) orelse (X =:= tag0) orelse (X =:= eroot)) of
                true -> nil;
                false -> case ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= f0)) of
                    true -> nil;
                    false -> case ((is_list(X) andalso X =/= []) andalso
                        (al_car(X) =:= e) andalso
                        (al_cdr(X) >= 19) andalso
                        (al_cdr(X) =< 22)) of
                        true -> nil;
                        false -> case ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= csel)) of
                            true -> case xav_a64_csp_gc_word_bad(al_nth(1, X), Vt, Vr) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xav_a64_csp_gc_word_bad(al_nth(2, X), Vt, Vr)
                            end;
                            false -> case ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= k)) of
                                true -> case ((al_cdr(X) =:= 7) orelse (al_cdr(X) =:= 15) orelse ((al_cdr(X) band 7) =:= 0)) of
                                    true -> nil;
                                    false -> ("the raw constant " ++ al_str(al_cdr(X)))
                                end;
                                false -> case (not is_map(Vt)) of
                                    true -> nil;
                                    false -> case al_pairp(xav_a64_csp_tnames(X)) of
                                        true -> case al_truthy(xav_list_fold(
                                            fun(Acc, Nm) -> case Acc of
                                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                    _ ->
                                                        case member(al_map_get_or(Vt, Nm, "?"), ["val", "b1"]) of
                                                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                            _ ->
                                                                maps:is_key(Nm, Vr)
                                                        end
                                                end end,
                                            nil,
                                            xav_a64_csp_tnames(X)
                                        )) of
                                            true -> nil;
                                            false -> ("the raw " ++ Ty ++ " value " ++ al_car(xav_a64_csp_tnames(X)))
                                        end;
                                        false -> ("a word of unproven type " ++ al_str(X))
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% True when a register of `regs` or a frame word of `st` admitted by `ok-w` holds a token naming `name`.
% local
% -spec xav_a64_csp_held_p(list(), string(), list(), fun((integer()) -> boolean())) -> boolean().
xav_a64_csp_held_p(St, Name, Regs, OkW) ->
    case xav_list_fold(
        fun(Acc, R) -> case Acc of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xav_a64_csp_tok_has_p(al_at(St, R), Name)
            end end,
        nil,
        Regs
    ) of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            al_map_fold(fun(Acc_1, K, T1) -> case Acc_1 of
        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
        _ ->
            case al_truthy(xav_a64_csp_tok_has_p(T1, Name)) of true -> OkW(K); false -> nil end
    end end, nil, al_at(St, 64))
    end.

%% Register slot lists of xav-a64-csp-held-p: every slot, the root registers, the raw callee-saved ones.
% local
% -spec xav_a64_csp_all_slots(integer(), list()) -> list().
xav_a64_csp_all_slots(R, Acc) ->
    case (R < 0) of
        true -> Acc;
        false ->
            xav_a64_csp_all_slots(
                al_wrap((R - 1)),
                case (R =:= 31) of
                    true -> Acc;
                    false -> al_cons(R, Acc)
                end
            )
    end.

%% A-CSP-2/3: diagnostic for the values `L(c)` (`(name . type)`) at a safepoint call `j` (pre-state `st`), or nil: no
%% `ptr` or vector is live across it (P1); every `val` of `L(c)` that some location holds by name is held in a root
%% register `x19..x22` or a counted GC slot (never only in a raw callee-saved register, a raw slot or a caller-saved
%% register). The call's token semantics then make every other copy, and every GC-relevant word of unknown name outside
%% the roots (`gcok`), stale, so no later instruction may read them (xav-a64-csp-stale).
% local
% -spec xav_a64_csp_r1_err(list(), integer(), list(), integer(), map(), map(), map()) -> string() | nil.
xav_a64_csp_r1_err(St, J, Lc, Nn, Pl, Gcs, Fp) ->
    case xav_list_fold(
        fun(Acc, Nt) -> Sl = al_map_get_or(Pl, al_car(Nt), -1),
            case (not (Acc =:= nil orelse Acc =:= [])) of
                true -> Acc;
                false -> case al_truthy(member(al_cdr(Nt), ["ptr", "vec"])) of
                    true -> ("@" ++ al_str(J) ++ ": " ++ al_cdr(Nt) ++ " value " ++ al_car(Nt) ++ " is live across a cold safepoint");
                    false -> case ((al_cdr(Nt) =:= "val") andalso
                        (al_truthy(xav_a64_csp_held_p(St, al_car(Nt), xav_a64_csp_all_slots(63, nil), fun(K) -> true end)) orelse
                            (maps:is_key(al_car(Nt), Fp) andalso
                                (Sl >= 19) andalso
                                (Sl =< 22) andalso
                                (not al_truthy(xav_a64_csp_gc_safe_p(al_at(St, Sl), Gcs))))) andalso
                        (not al_truthy(xav_a64_csp_held_p(St, al_car(Nt), [19, 20, 21, 22], fun(K_1) -> xav_a64_csp_in_fp_p(K_1, Nn) end)))) of
                        true -> ("@" ++ al_str(J) ++ ": val " ++ al_car(Nt) ++ " live across a cold safepoint is in no root register or GC slot");
                        false -> nil
                    end
                end
            end end,
        nil,
        Lc
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            nil
    end.

%% A-CSP-5: diagnostic for a value of `names` whose token no register or frame word holds at `j`, or nil.
% local
% -spec xav_a64_csp_avail_err(list(), integer(), list()) -> string() | nil.
xav_a64_csp_avail_err(St, J, Names) ->
    xav_list_fold(
        fun(Acc, Nm) -> case (not (Acc =:= nil orelse Acc =:= [])) of
                true -> Acc;
                false -> case al_truthy(xav_a64_csp_held_p(St, Nm, xav_a64_csp_all_slots(63, nil), fun(K) -> true end)) of
                    true -> nil;
                    false -> ("@" ++ al_str(J) ++ ": AIR value " ++ Nm ++ " used after a cold safepoint is no longer held anywhere (missing or wrong" ++ " reload)")
                end
            end end,
        nil,
        Names
    ).

%% Address-index mask of a frame store `ins` (the stored registers themselves may hold anything: a store of a clobbered
%% register into the frame is caught where its word is used, the GC footprint rejecting it outright).
% local
% -spec xav_a64_csp_store_src_mask(list()) -> integer().
xav_a64_csp_store_src_mask(Ins) ->
    D = xav_a64_dyn_index(Ins),
    case (al_truthy(fixnump(D)) andalso (D >= 0) andalso (D < 31)) of
        true -> xav_bit(D);
        false -> 0
    end.

%% Diagnostic for a read of a clobbered or stale register by `ins` at `j` (pre-state `st`), or nil: a value source of a
%% computation, compare, branch or call, an address base, or the stored register of any store outside the x29 frame
%% (only a frame store's token travels into a word the checks follow). A push through `sp` of a clobbered scratch
%% register (the Typed Alien-S `l.cas` lowering) is exempt only in an AIR-free dump (`air-p` nil).
% local
% -spec xav_a64_csp_clob_read_err(list(), list(), integer(), boolean(), list()) -> string() | nil.
xav_a64_csp_clob_read_err(St, Ins, J, AirP, V) ->
    Ss = xav_a64_csp_store_span(Ins),
    FrameP = ((is_list(Ss) andalso Ss =/= []) andalso
        al_pairp(xav_a64_csp_gtok(St, al_car(Ss), true)) andalso
        (al_car(xav_a64_csp_gtok(St, al_car(Ss), true)) =:= f)),
    Gm0 = (xav_a64_csp_gpr_reads(Ins) bor case (al_car(Ins) =:= ret) of
    true -> (xav_bit(30) bor al_wrap((127 bsl 19)));
    false -> 0
end),
    Gm = case al_truthy(FrameP) of
        true -> (xav_a64_csp_store_src_mask(Ins) bor case (al_car(Ss) < 31) of
    true -> xav_bit(al_car(Ss));
    false -> 0
end);
        false -> case ((not al_truthy(AirP)) andalso al_truthy(xav_a64_csp_sp_push_p(Ins))) of
            true -> 0;
            false -> case al_truthy(xav_a64_csp_far_x16_save_p(V, J)) of
                true -> 0;
                false -> Gm0
            end
        end
    end,
    Fm = case al_truthy(FrameP) of
        true -> 0;
        false -> xav_a64_csp_fp_reads(Ins)
    end,
    G = xav_a64_csp_first_clob(St, Gm, 0, 31, 0),
    F = xav_a64_csp_first_clob(St, Fm, 0, 32, 32),
    case (G >= 0) of
        true -> ("@" ++ al_str(J) ++ ": x" ++ al_str(G) ++ " read after a call clobbered it (live across the call or a label)");
        false -> case (F >= 0) of
            true -> ("@" ++ al_str(J) ++ ": d" ++ al_str(F) ++ " read after a call clobbered it");
            false -> case (xav_a64_csp_first_stale(St, Gm, 0, 31, 0) >= 0) of
                true -> ("@" ++ al_str(J) ++ ": x" ++ al_str(xav_a64_csp_first_stale(St, Gm, 0, 31, 0)) ++ " read after a safepoint left it stale (a GC word outside the roots)");
                false -> case (xav_a64_csp_first_stale(St, Fm, 0, 32, 32) >= 0) of
                    true -> ("@" ++ al_str(J) ++ ": d" ++ al_str(xav_a64_csp_first_stale(St, Fm, 0, 32, 32)) ++ " read after a safepoint left it stale (a GC word outside the roots)");
                    false -> nil
                end
            end
        end
    end.

%% True for an X store or pair store through `sp` (a register push below the frame, as the Typed Alien-S `l.cas`
%% lowering saves its scratch registers): the pushed registers' values travel into the stack, not into a computation.
% local
% -spec xav_a64_csp_sp_push_p(list()) -> boolean().
xav_a64_csp_sp_push_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 'stp-pre'; AlCase_1 =:= 'stp-off' -> (xav_i3(Ins) =:= 31);
        AlCase_2 when AlCase_2 =:= 'str-x'; AlCase_2 =:= 'stur-x'; AlCase_2 =:= 'str-pre' -> (xav_i2(Ins) =:= 31);
        _ -> nil
    end.

%% First register `r < lim` of mask `m` whose slot `base + r` is stale (a GC word a safepoint left outside the roots),
%% or -1.
% local
% -spec xav_a64_csp_first_stale(list(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_csp_first_stale(St, M, R, Lim, Base) ->
    case ((R >= Lim) orelse (M =:= 0)) of
        true -> -1;
        false -> case ((not ((M band xav_bit(R)) =:= 0)) andalso (al_at(St, al_wrap((Base + R))) =:= stale)) of
            true -> R;
            false -> xav_a64_csp_first_stale(St, M, al_wrap((R + 1)), Lim, Base)
        end
    end.

%% First register `r < lim` of mask `m` whose slot `base + r` is clobbered, or -1.
% local
% -spec xav_a64_csp_first_clob(list(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_csp_first_clob(St, M, R, Lim, Base) ->
    case ((R >= Lim) orelse (M =:= 0)) of
        true -> -1;
        false -> case ((not ((M band xav_bit(R)) =:= 0)) andalso (al_at(St, al_wrap((Base + R))) =:= clob)) of
            true -> R;
            false -> xav_a64_csp_first_clob(St, M, al_wrap((R + 1)), Lim, Base)
        end
    end.

%% Diagnostic for instruction `ins` at `j` in pre-state `st`, or nil (`k` = `(vec nn pro-map v vt watch gc-names)`, `vt`
%% nil for an AIR-free dump): clobbered reads, stores through an unknown x29-derived address, prologue and body
%% footprint stores, loads of a frame word below x29 that no path to the load wrote (GC or raw slot), and the root and
%% availability watches of the safepoint calls.
% local
% -spec xav_a64_csp_ins_err(list(), list(), integer(), list()) -> string() | nil.
xav_a64_csp_ins_err(St, Ins, J, K) ->
    Nn = al_at(K, 0),
    Ss = xav_a64_csp_store_span(Ins),
    Bt = case (is_list(Ss) andalso Ss =/= []) of
        true -> xav_a64_csp_gtok(St, al_car(Ss), true);
        false -> nil
    end,
    Fs = case ((is_list(Bt) andalso Bt =/= []) andalso (al_car(Bt) =:= f)) of
        true -> al_cons(al_wrap((al_cdr(Bt) + al_car(al_cdr(Ss)))), al_wrap((al_cdr(Bt) + al_cdr(al_cdr(Ss)))));
        false -> nil
    end,
    Ls = case (is_list(Ss) andalso Ss =/= []) of
        true -> nil;
        false -> xav_a64_csp_load_span(Ins)
    end,
    Lt = case (is_list(Ls) andalso Ls =/= []) of
        true -> xav_a64_csp_gtok(St, al_car(Ls), true);
        false -> nil
    end,
    Lw = case ((is_list(Lt) andalso Lt =/= []) andalso (al_car(Lt) =:= f)) of
        true -> al_wrap((al_cdr(Lt) + al_car(al_cdr(Ls))));
        false -> nil
    end,
    Pro = al_at(al_at(K, 1), J),
    case xav_a64_csp_clob_read_err(St, Ins, J, (not al_null(al_at(K, 3))), al_at(K, 2)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xav_a64_csp_dyn_addr_err(St, Ins, J) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xav_a64_csp_pp_err(St, Ins, J, Nn) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case case ((Bt =:= fpu) andalso (not al_truthy(xav_a64_csp_far_x16_save_p(al_at(K, 2), J)))) of
                                true -> ("@" ++ al_str(J) ++ ": store through an x29-derived register of unknown offset");
                                false -> case ((Lt =:= fpu) andalso (not al_truthy(xav_a64_csp_far_x16_reload_p(al_at(K, 2), J)))) of
                                    true -> ("@" ++ al_str(J) ++ ": load through an x29-derived register of unknown offset");
                                    false -> case (Lt =:= tcu) of
                                        true -> ("@" ++ al_str(J) ++ ": load through a thread-context register of unknown offset");
                                        false -> case ((is_list(Fs) andalso Fs =/= []) andalso (Pro >= 0)) of
                                            true -> xav_a64_csp_pro_store_err(al_at(K, 2), Pro, J, Nn, Fs);
                                            false -> case (is_list(Fs) andalso Fs =/= []) of
                                                true -> xav_a64_csp_body_store_err(St, Ins, J, Nn, Fs, al_at(K, 3), al_at(K, 5));
                                                false -> case (al_truthy(fixnump(Lw)) andalso
                                                    (Lw < 0) andalso
                                                    (al_map_get_or(al_at(St, 64), Lw, al_at(St, 65)) =:= undef)) of
                                                    true -> ("@" ++ al_str(J) ++ ": load of " ++ case al_truthy(xav_a64_csp_in_fp_p(Lw, Nn)) of
    true -> "a GC";
    false -> "a raw"
end ++ " frame slot [x29 - " ++ al_str(al_wrap((0 - Lw))) ++ "] that no store on some path to it writes");
                                                    false -> nil
                                                end
                                            end
                                        end
                                    end
                                end
                            end of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xav_list_fold(
                                        fun(Acc, W) -> case (not (Acc =:= nil orelse Acc =:= [])) of
                                                true -> Acc;
                                                false -> case (al_car(W) =:= r1) of
                                                    true -> xav_a64_csp_r1_err(St, J, al_cdr(W), Nn, al_at(K, 6), al_at(K, 5), al_at(K, 7));
                                                    false -> xav_a64_csp_avail_err(St, J, al_cdr(W))
                                                end
                                            end end,
                                        nil,
                                        al_map_get_or(al_at(K, 4), J, nil)
                                    )
                            end
                    end
            end
    end.

%% Check pass over blocks [b, nb) from their fixpoint in-states: the first diagnostic, or nil; records the x29 frame
%% span of every store and load on `spans` (`j -> (lo . hi)` / `j -> (lo . w)`).
% local
% -spec xav_a64_csp_check_blks(list(), list(), list(), list(), list(), map(), list(), integer(), integer()) -> string() | nil.
xav_a64_csp_check_blks(V, Cfg, InsV, Cx, Ax, Bstart, K, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            St = al_at(InsV, B),
            case (St =:= nil orelse St =:= []) of
                true -> xav_a64_csp_check_blks(V, Cfg, InsV, Cx, Ax, Bstart, K, al_wrap((B + 1)), Nb);
                false ->
                    E = xav_a64_csp_check_run(
                        V,
                        al_at(al_at(Cfg, 0), B),
                        al_at(al_at(Cfg, 1), B),
                        St,
                        Cx,
                        Ax,
                        Bstart,
                        K,
                        al_at(al_at(Cfg, 0), B)
                    ),
                    case (not (E =:= nil orelse E =:= [])) of
                        true -> E;
                        false -> xav_a64_csp_check_blks(V, Cfg, InsV, Cx, Ax, Bstart, K, al_wrap((B + 1)), Nb)
                    end
            end
    end.

%% xav-a64-csp-check-blks over one block's instructions v[j, e) (block start `s`): each instruction's pre-state checks,
%% then the post-instruction availability watches of xav-a64-csp-watches on its post-state.
% local
% -spec xav_a64_csp_check_run(list(), integer(), integer(), list(), list(), list(), map(), list(), integer()) -> string() | nil.
xav_a64_csp_check_run(V, J, E, St, Cx, Ax, Bstart, K, S) ->
    case (J >= E) of
        true -> nil;
        false ->
            Bid = case (J > S) of
                true -> al_map_get_or(Bstart, J, -1);
                false -> -1
            end,
            St1 = case (Bid >= 0) of
                true -> xav_a64_csp_mid_ren(St, V, J, Bid, Ax);
                false -> St
            end,
            Err = xav_a64_csp_ins_err(St1, al_at(V, J), J, K),
            St2 = case (Err =:= nil orelse Err =:= []) of
                true -> xav_a64_csp_step(St1, al_at(V, J), J, Cx);
                false -> St1
            end,
            Pw = case (Err =:= nil orelse Err =:= []) of
                true -> al_map_get_or(al_at(K, 4), al_wrap((-2 - J)), nil);
                false -> nil
            end,
            Err2 = case (Pw =:= nil orelse Pw =:= []) of
                true -> nil;
                false ->
                    xav_list_fold(
                        fun(Acc, W) -> case (Acc =:= nil orelse Acc =:= []) of
                                true -> xav_a64_csp_avail_err(St2, J, al_cdr(W));
                                false -> Acc
                            end end,
                        nil,
                        Pw
                    )
            end,
            case (not (Err =:= nil orelse Err =:= [])) of
                true -> Err;
                false -> case (not (Err2 =:= nil orelse Err2 =:= [])) of
                    true -> Err2;
                    false -> xav_a64_csp_check_run(V, al_wrap((J + 1)), E, St2, Cx, Ax, Bstart, K, S)
                end
            end
    end.

%% Straight-line x29 span vectors of `v`: `(vec stores loads)` with `stores[j] = (lo . hi)` and `loads[j] = (lo . w)`
%% for frame accesses through x29 or an adjacent x29-derived address register (xav-a64-csp-xb-step, reset at labels).
% local
% -spec xav_a64_csp_spans(list(), integer(), integer(), any(), any(), list(), list()) -> list().
xav_a64_csp_spans(V, J, N, Xb, Kb, Sa, La) ->
    case (J >= N) of
        true -> al_vec([al_apply(vec, lists:reverse(Sa)), al_apply(vec, lists:reverse(La))]);
        false ->
            Ins = al_at(V, J),
            Fs = xav_a64_csp_fspan(Ins, Xb),
            Ls = xav_a64_csp_load_span(Ins),
            Lb = case (is_list(Ls) andalso Ls =/= []) of
                true -> xav_a64_csp_fb(al_car(Ls), Xb);
                false -> nil
            end,
            Lsp = case al_truthy(fixnump(Lb)) of
                true -> al_cons(al_wrap((Lb + al_car(al_cdr(Ls)))), al_cdr(al_cdr(Ls)));
                false -> nil
            end,
            LblP = (al_car(Ins) =:= lbl),
            xav_a64_csp_spans(
                V,
                al_wrap((J + 1)),
                N,
                case al_truthy(LblP) of
                    true -> nil;
                    false -> xav_a64_csp_xb_step(Ins, Xb, Kb)
                end,
                case al_truthy(LblP) of
                    true -> nil;
                    false -> xav_a64_csp_kb_step(Ins, Kb)
                end,
                al_cons(case (is_list(Fs) andalso Fs =/= []) of
                    true -> Fs;
                    false -> nil
                end, Sa),
                al_cons(Lsp, La)
            )
    end.

%% True for a multi-value receiver label or branch (`.Lmvsng_`, `.Lmvdon_`, `.Lmv8n_`), which a site scan walks across.
% local
% -spec xav_a64_csp_mv_cut_p(list()) -> boolean().
xav_a64_csp_mv_cut_p(Ins) ->
    L = case (al_car(Ins) =:= lbl) of
        true -> xav_i1(Ins);
        false -> xav_a64_csp_br_tgt(Ins)
    end,
    case is_list(L) of
        true ->
            case xav_str_starts_with_p(L, ".Lmvsng_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xav_str_starts_with_p(L, ".Lmvdon_") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xav_str_starts_with_p(L, ".Lmv8n_")
                    end
            end;
        false -> nil
    end.

%% True for an instruction that ends a site scan: a cut other than a multi-value receiver label or branch, or an
%% epilogue callee-saved restore `(ldp-off 20 19 29 -3)`.
% local
% -spec xav_a64_csp_site_cut_p(list()) -> boolean().
xav_a64_csp_site_cut_p(Ins) ->
    case case al_truthy(xav_a64_csp_cut_p(Ins)) of
        true ->
            (not al_truthy(xav_a64_csp_mv_cut_p(Ins)));
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (Ins =:= ['ldp-off', 20, 19, 29, -3])
    end.

%% True for a caller-saved register a cold-safepoint plan may hold (`x0..x15`, `d0..d7`, `d16..d31`).
% local
% -spec xav_a64_csp_cs_reg_p(any()) -> boolean().
xav_a64_csp_cs_reg_p(Rg) ->
    case (is_list(Rg) andalso Rg =/= []) of
        true ->
            case al_truthy(fixnump(al_cdr(Rg))) of
                true ->
                    case (al_cdr(Rg) >= 0) of
                        true ->
                            case (al_car(Rg) =:= "x") of
                                true -> (al_cdr(Rg) =< 15);
                                false -> ((al_cdr(Rg) =< 31) andalso ((al_cdr(Rg) =< 7) orelse (al_cdr(Rg) >= 16)))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% `(rg off)` entries of the 8-byte caller-saved register frame access at `j` (`ld-p`: loads, else stores), from the
%% span vectors `sp`.
% local
% -spec xav_a64_csp_acc_ents(list(), list(), integer(), boolean()) -> list().
xav_a64_csp_acc_ents(V, Sp, J, LdP) ->
    Ins = al_at(V, J),
    Op = al_car(Ins),
    S = case al_truthy(LdP) of
        true -> al_at(al_at(Sp, 1), J);
        false -> al_at(al_at(Sp, 0), J)
    end,
    Lo = case (is_list(S) andalso S =/= []) of
        true -> al_car(S);
        false -> 0
    end,
    Raw = case (not (is_list(S) andalso S =/= [])) of
        true -> nil;
        false -> case al_truthy(member(
            Op,
            case al_truthy(LdP) of
                true -> ['ldur-x', 'ldr-x'];
                false -> ['stur-x', 'str-x']
            end
        )) of
            true -> [[al_cons("x", xav_i1(Ins)), Lo]];
            false -> case al_truthy(member(
                Op,
                case al_truthy(LdP) of
                    true -> ['ldur-d', 'ldr-d'];
                    false -> ['stur-d', 'str-d']
                end
            )) of
                true -> [[al_cons("d", xav_i1(Ins)), Lo]];
                false -> case (Op =:= case al_truthy(LdP) of
                    true -> 'ldp-off';
                    false -> 'stp-off'
                end) of
                    true -> [[al_cons("x", xav_i1(Ins)), Lo], [al_cons("x", xav_i2(Ins)), al_wrap((Lo + 8))]];
                    false -> case (Op =:= case al_truthy(LdP) of
                        true -> 'ldp-d-off';
                        false -> 'stp-d-off'
                    end) of
                        true -> [[al_cons("d", xav_i1(Ins)), Lo], [al_cons("d", xav_i2(Ins)), al_wrap((Lo + 8))]];
                        false -> nil
                    end
                end
            end
        end
    end,
    xav_list_fold(
        fun(Acc, E) -> case al_truthy(xav_a64_csp_cs_reg_p(al_nth(0, E))) of
                true -> al_cons(E, Acc);
                false -> Acc
            end end,
        nil,
        Raw
    ).

%% First index of the run containing `k` (just after the previous site cut).
% local
% -spec xav_a64_csp_run_start(list(), integer()) -> integer().
xav_a64_csp_run_start(V, K) ->
    case ((K < 0) orelse al_truthy(xav_a64_csp_site_cut_p(al_at(V, K)))) of
        true -> al_wrap((K + 1));
        false -> xav_a64_csp_run_start(V, al_wrap((K - 1)))
    end.

%% First index at or after `i` ending the site scan (a site cut), or `n`.
% local
% -spec xav_a64_csp_run_end(list(), integer(), integer()) -> integer().
xav_a64_csp_run_end(V, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case al_truthy(xav_a64_csp_site_cut_p(al_at(V, I))) of
            true -> I;
            false -> xav_a64_csp_run_end(V, al_wrap((I + 1)), N)
        end
    end.

%% True when the span `s` (`(lo . hi)` or `(lo . w)` when `w-p`) overlaps the word `[off, off + 8)`.
% local
% -spec xav_a64_csp_span_hits_p(any(), integer(), boolean()) -> boolean().
xav_a64_csp_span_hits_p(S, Off, WP) ->
    ((is_list(S) andalso S =/= []) andalso
        (al_car(S) < al_wrap((Off + 8))) andalso
        (case al_truthy(WP) of
            true -> al_wrap((al_car(S) + al_cdr(S)));
            false -> al_cdr(S)
        end > Off)).

%% Index of the last store to the word `off` in v[s, j], or -1 (scanning back from `j`).
% local
% -spec xav_a64_csp_last_store(list(), integer(), integer(), integer()) -> integer().
xav_a64_csp_last_store(Sp, J, S, Off) ->
    case (J < S) of
        true -> -1;
        false -> case al_truthy(xav_a64_csp_span_hits_p(al_at(al_at(Sp, 0), J), Off, nil)) of
            true -> J;
            false -> xav_a64_csp_last_store(Sp, al_wrap((J - 1)), S, Off)
        end
    end.

%% True when no load in v(i, k) reads the word `off`.
% local
% -spec xav_a64_csp_no_load_p(list(), integer(), integer(), integer()) -> boolean().
xav_a64_csp_no_load_p(Sp, I, K, Off) ->
    case (I >= K) of
        true -> true;
        false -> case al_truthy(xav_a64_csp_span_hits_p(al_at(al_at(Sp, 1), I), Off, true)) of
            true -> nil;
            false -> xav_a64_csp_no_load_p(Sp, al_wrap((I + 1)), K, Off)
        end
    end.

%% Index of the first instruction from `j` in its site scan that loads (`any-p`) or stores the word `off`, or -1.
% local
% -spec xav_a64_csp_first_touch(list(), list(), integer(), integer(), integer(), boolean()) -> integer().
xav_a64_csp_first_touch(V, Sp, J, N, Off, AnyP) ->
    case ((J >= N) orelse al_truthy(xav_a64_csp_site_cut_p(al_at(V, J)))) of
        true -> -1;
        false -> case ((al_truthy(AnyP) andalso al_truthy(xav_a64_csp_span_hits_p(al_at(al_at(Sp, 1), J), Off, true))) orelse
            al_truthy(xav_a64_csp_span_hits_p(al_at(al_at(Sp, 0), J), Off, nil))) of
            true -> J;
            false -> xav_a64_csp_first_touch(V, Sp, al_wrap((J + 1)), N, Off, AnyP)
        end
    end.

%% Register stored to the frame word `off` by the X store at `j` (single or either half of a pair), or -1.
% local
% -spec xav_a64_csp_word_src(list(), list(), integer(), integer()) -> integer().
xav_a64_csp_word_src(V, Sp, J, Off) ->
    Ins = al_at(V, J),
    S = al_at(al_at(Sp, 0), J),
    case (not (is_list(S) andalso S =/= [])) of
        true -> -1;
        false -> case (al_truthy(member(al_car(Ins), ['stur-x', 'str-x'])) andalso (al_car(S) =:= Off)) of
            true -> xav_i1(Ins);
            false -> case ((al_car(Ins) =:= 'stp-off') andalso (al_car(S) =:= Off)) of
                true -> xav_i1(Ins);
                false -> case ((al_car(Ins) =:= 'stp-off') andalso (al_wrap((al_car(S) + 8)) =:= Off)) of
                    true -> xav_i2(Ins);
                    false -> -1
                end
            end
        end
    end.

%% True when GPR `r` holds nil at the scrub store after `lo`: scanning back from `j`, a `(movz r 7 0)` comes before any
%% instruction other than a store or a frame address computation that names `r`.
% local
% -spec xav_a64_csp_nil_src_p(list(), integer(), integer(), integer()) -> boolean().
xav_a64_csp_nil_src_p(V, J, Lo, R) ->
    case (J =< Lo) of
        true -> nil;
        false -> case (al_at(V, J) =:= [movz, R, 7, 0]) of
            true -> true;
            false -> case al_pairp(xav_a64_csp_store_span(al_at(V, J))) of
                true -> xav_a64_csp_nil_src_p(V, al_wrap((J - 1)), Lo, R);
                false -> case (not ((xav_a64_gpr_write_mask(al_at(V, J)) band xav_bit(R)) =:= 0)) of
                    true -> nil;
                    false -> xav_a64_csp_nil_src_p(V, al_wrap((J - 1)), Lo, R)
                end
            end
        end
    end.

%% Reload index of save entry `e` = `(rg off)` of the `bl` at `k` (run start `s`), or -1 when it is no save/reload pair:
%% the word's last store before the call is the save of `rg` and no load reads it before the call, and the first access
%% after the call is the reload of `rg`.
% local
% -spec xav_a64_csp_save_reload(list(), list(), integer(), integer(), list()) -> integer().
xav_a64_csp_save_reload(V, Sp, K, S, E) ->
    Off = al_nth(1, E),
    Si = xav_a64_csp_last_store(Sp, al_wrap((K - 1)), S, Off),
    Ri = case ((Si >= 0) andalso
        (not al_null(member(E, xav_a64_csp_acc_ents(V, Sp, Si, nil)))) andalso
        al_truthy(xav_a64_csp_no_load_p(Sp, al_wrap((Si + 1)), K, Off))) of
        true -> xav_a64_csp_first_touch(V, Sp, al_wrap((K + 1)), al_len(V), Off, true);
        false -> -1
    end,
    case ((Ri >= 0) andalso (not al_null(member(E, xav_a64_csp_acc_ents(V, Sp, Ri, true))))) of
        true -> Ri;
        false -> -1
    end.

%% True when the GC slot `off` reloaded at `ri` is next stored with the nil scrub from `x16` / `x17` (set to nil after the
%% call at `k`).
% local
% -spec xav_a64_csp_scrubbed_p(list(), list(), integer(), integer(), integer()) -> boolean().
xav_a64_csp_scrubbed_p(V, Sp, Ri, Off, K) ->
    Sc = xav_a64_csp_first_touch(V, Sp, al_wrap((Ri + 1)), al_len(V), Off, nil),
    case (Sc >= 0) of
        true ->
            begin
                R = xav_a64_csp_word_src(V, Sp, Sc, Off),
                case ((R =:= 16) orelse (R =:= 17)) of
                    true ->
                        xav_a64_csp_nil_src_p(V, al_wrap((Sc - 1)), K, R);
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Class of a plan entry: `fp` for a D register, `val` for a GC slot, `raw` otherwise.
% local
% -spec xav_a64_csp_class(any(), integer(), integer()) -> string().
xav_a64_csp_class(Rg, Off, Nn) ->
    case (al_car(Rg) =:= "d") of
        true -> "fp";
        false -> case al_truthy(xav_a64_csp_in_fp_p(Off, Nn)) of
            true -> "val";
            false -> "raw"
        end
    end.

%% `(plan . unscrubbed)` of the `bl` at `k`: the save/reload pairs of caller-saved registers in its run (GC slots
%% only when scrubbed with nil after the reload) as `(rg class off)`, and the GC slot pairs left unscrubbed.
% -spec xav_a64_csp_recognize(list(), list(), integer(), integer()) -> any().
xav_a64_csp_recognize(V, Sp, K, Nn) ->
    S = xav_a64_csp_run_start(V, al_wrap((K - 1))),
    Ss = xav_list_fold(
        fun(Acc, J) -> (xav_a64_csp_acc_ents(V, Sp, J, nil) ++ Acc) end,
        nil,
        xav_a64_csp_range(S, K, nil)
    ),
    xav_list_fold(
        fun(Acc_1, E) -> Cls = xav_a64_csp_class(al_nth(0, E), al_nth(1, E), Nn),
            Ent = [al_nth(0, E), Cls, al_nth(1, E)],
            Ri = case al_truthy(member(Ent, al_car(Acc_1))) of
                true -> -1;
                false -> xav_a64_csp_save_reload(V, Sp, K, S, E)
            end,
            case (Ri < 0) of
                true -> Acc_1;
                false -> case ((not (Cls =:= "val")) orelse al_truthy(xav_a64_csp_scrubbed_p(V, Sp, Ri, al_nth(1, E), K))) of
                    true -> al_cons(al_cons(Ent, al_car(Acc_1)), al_cdr(Acc_1));
                    false -> [al_car(Acc_1) | al_cons(Ent, al_cdr(Acc_1))]
                end
            end end,
        [nil],
        Ss
    ).

%% Indices [s, e) as a list.
% local
% -spec xav_a64_csp_range(integer(), integer(), list()) -> list().
xav_a64_csp_range(S, E, Acc) ->
    case (S >= E) of
        true -> lists:reverse(Acc);
        false -> xav_a64_csp_range(al_wrap((S + 1)), E, al_cons(S, Acc))
    end.

%% True when the entry lists `a` and `b` hold the same members.
% local
% -spec xav_a64_csp_set_eq_p(list(), list()) -> boolean().
xav_a64_csp_set_eq_p(A, B) ->
    case (xav_list_len(A) =:= xav_list_len(B)) of
        true ->
            xav_list_fold(
                fun(Ok, X) -> case al_truthy(Ok) of true -> (not al_null(member(X, B))); false -> nil end end,
                true,
                A
            );
        false -> nil
    end.

%% True when `ins` writes plan register `rg`.
% local
% -spec xav_a64_csp_writes_p(list(), any()) -> boolean().
xav_a64_csp_writes_p(Ins, Rg) ->
    case (al_car(Rg) =:= "x") of
        true -> (not ((xav_a64_gpr_write_mask(Ins) band xav_bit(al_cdr(Rg))) =:= 0));
        false ->
            case member(al_car(Ins), [bl, blr]) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not ((xav_a64_fp_dest_mask(Ins) band xav_bit(al_cdr(Rg))) =:= 0))
            end
    end.

%% A-CSP-5: between the call at `k` and the reload at `ri`, a saved register (an ABI result register `x0..x7` / `d0..d7`
%% included: a result is captured by reading it, never by writing the saved register) is never written, except by the
%% far-offset address `sub Xr, x29, #k` of its own `ldr Xr, [Xr]` reload.
% local
% -spec xav_a64_csp_reload_err(list(), integer(), integer(), any()) -> string() | nil.
xav_a64_csp_reload_err(V, J, Ri, Rg) ->
    case (J >= Ri) of
        true -> nil;
        false -> case ((al_car(Rg) =:= "x") andalso
            (xav_i2(al_at(V, Ri)) =:= al_cdr(Rg)) andalso
            al_truthy(xav_a64_csp_addr_chain_p(V, J, Ri, al_cdr(Rg)))) of
            true -> nil;
            false -> case ((al_car(Rg) =:= "x") andalso
                (al_cdr(Rg) >= 1) andalso
                (al_cdr(Rg) =< 7) andalso
                (al_at(V, J) =:= [csel, al_cdr(Rg), al_cdr(Rg), 16, "gt"]) andalso
                (J > 0) andalso
                (al_car(al_at(V, al_wrap((J - 1)))) =:= 'ccmp-i')) of
                true -> xav_a64_csp_reload_err(V, al_wrap((J + 1)), Ri, Rg);
                false -> case al_truthy(xav_a64_csp_writes_p(al_at(V, J), Rg)) of
                    true -> ("@" ++ al_str(J) ++ ": saved " ++ al_car(Rg) ++ al_str(al_cdr(Rg)) ++ " written between the call and its reload");
                    false -> xav_a64_csp_reload_err(V, al_wrap((J + 1)), Ri, Rg)
                end
            end
        end
    end.

%% True when v[j, ri) is the far-offset address chain of register `r` for its reload at `ri`: immediate adds and
%% subtracts into `r`, the first from x29, the others from `r`.
% local
% -spec xav_a64_csp_addr_chain_p(list(), integer(), integer(), integer()) -> boolean().
xav_a64_csp_addr_chain_p(V, J, Ri, R) ->
    case (J >= Ri) of
        true -> true;
        false -> case al_truthy(begin
            Ins = al_at(V, J),
            case al_truthy(member(al_car(Ins), ['sub-i', 'sub-i12', 'add-i', 'add-i12'])) of
                true ->
                    ((xav_i1(Ins) =:= R) andalso ((xav_i2(Ins) =:= 29) orelse (xav_i2(Ins) =:= R)));
                false -> nil
            end
        end) of
            true -> xav_a64_csp_addr_chain_p(V, al_wrap((J + 1)), Ri, R);
            false -> nil
        end
    end.

%% All per-entry site rules for the plan `ents` of the `bl` at `k` (`nn` the counted slot count): the save area matches
%% the class and no saved register is overwritten before its reload.
% local
% -spec xav_a64_csp_site_ents_err(list(), list(), integer(), list(), integer()) -> string() | nil.
xav_a64_csp_site_ents_err(V, Sp, K, Ents, Nn) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> nil;
        false ->
            E = al_car(Ents),
            Off = al_nth(2, E),
            ValP = (al_nth(1, E) =:= "val"),
            S = xav_a64_csp_run_start(V, al_wrap((K - 1))),
            Ri = xav_a64_csp_save_reload(V, Sp, K, S, [al_nth(0, E), Off]),
            AreaOk = case al_truthy(ValP) of
                true -> xav_a64_csp_in_fp_p(Off, Nn);
                false -> (al_wrap((Off + 8)) =< al_wrap((-8 * al_wrap((Nn + 1)))))
            end,
            Re = case (al_truthy(AreaOk) andalso (Ri >= 0)) of
                true -> xav_a64_csp_reload_err(V, al_wrap((K + 1)), Ri, al_nth(0, E));
                false -> nil
            end,
            case (not al_truthy(AreaOk)) of
                true -> ("plan entry " ++ al_str(E) ++ " save slot does not match its class");
                false -> case (Ri < 0) of
                    true -> ("plan entry " ++ al_str(E) ++ " is not saved and reloaded around its call");
                    false -> case (not (Re =:= nil orelse Re =:= [])) of
                        true -> Re;
                        false -> xav_a64_csp_site_ents_err(V, Sp, K, al_cdr(Ents), Nn)
                    end
                end
            end
    end.

%% Normalized `(rg class off)` of a parsed plan entry, or nil when its register name is invalid.
% local
% -spec xav_a64_csp_norm_ent(list()) -> any().
xav_a64_csp_norm_ent(E) ->
    Rg = xav_a64_csp_reg(al_nth(0, E)),
    case (Rg =:= nil orelse Rg =:= []) of
        true -> nil;
        false -> [Rg, xav_a64_csp_atom(al_nth(1, E)), al_nth(2, E)]
    end.

%% Map `idx -> normalized plan` of the claimed sites, or a diagnostic (duplicate index, bad register name).
% local
% -spec xav_a64_csp_sites_map(any(), map()) -> any().
xav_a64_csp_sites_map(Sites, M) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> M;
        false ->
            S = al_car(Sites),
            Pl = xav_list_fold(
                fun(Acc, E) -> case (is_list(Acc) orelse al_null(xav_a64_csp_norm_ent(E))) of
                        true -> "bad";
                        false -> al_cons(xav_a64_csp_norm_ent(E), Acc)
                    end end,
                nil,
                al_cdr(al_nth(2, S))
            ),
            case maps:is_key(al_nth(1, S), M) of
                true -> ("duplicate site record at " ++ al_str(al_nth(1, S)));
                false -> case is_list(Pl) of
                    true -> ("site " ++ al_str(al_nth(1, S)) ++ " names an invalid plan register");
                    false -> xav_a64_csp_sites_map(
                        al_cdr(Sites),
                        al_put(M, al_nth(1, S), case (Pl =:= nil orelse Pl =:= []) of
                            true -> empty;
                            false -> Pl
                        end)
                    )
                end
            end
    end.

%% True for a call origin whose cold path may carry a cold-safepoint save plan: an allocation slow path `(rt alloc)` or
%% an unbound origin (a hot backend call such as a write-barrier `rt_rem_slot` keeps its spilled values in GC slots,
%% which are roots, and needs no scrub).
% local
% -spec xav_a64_csp_cold_capable_p(any()) -> boolean().
xav_a64_csp_cold_capable_p(O) ->
    H = xav_a64_csp_head(O),
    ((H =:= "none") orelse
        ((H =:= "rt") andalso al_pairp(al_cdr(O)) andalso (xav_a64_csp_atom(al_nth(1, O)) =:= "alloc"))).

% local
% -spec xav_a64_csp_sites_loop(list(), list(), integer(), integer(), integer(), map(), integer(), map(), map()) -> string() | nil.
xav_a64_csp_sites_loop(V, Sp, I, N, Nn, Sm, K, Cm, Skip) ->
    case (I >= N) of
        true -> case (K =:= al_len(Sm)) of
            true -> nil;
            false -> "site record names an instruction that is no bl"
        end;
        false -> case ((not (al_car(al_at(V, I)) =:= bl)) orelse
            (maps:is_key(I, Skip) andalso (not maps:is_key(I, Sm)))) of
            true -> xav_a64_csp_sites_loop(V, Sp, al_wrap((I + 1)), N, Nn, Sm, K, Cm, Skip);
            false -> Rr = xav_a64_csp_recognize(V, Sp, I, Nn),
            Rec = al_car(Rr),
            Cl0 = al_map_get_or(Sm, I, nil),
            Cl = case (Cl0 =:= empty) of
                true -> nil;
                false -> Cl0
            end,
            case (al_pairp(al_cdr(Rr)) andalso
                (al_nth(2, al_map_get_or(Cm, I, [I, [none], 1])) =:= 1) andalso
                ((not (Cl0 =:= nil orelse Cl0 =:= [])) orelse
                    al_truthy(xav_a64_csp_cold_capable_p(al_nth(1, al_map_get_or(Cm, I, [I, [none], 1])))))) of
                true -> ("@" ++ al_str(I) ++ ": GC slot saved and reloaded around the call without a nil scrub: " ++ al_str(al_cdr(Rr)));
                false -> case ((Rec =:= nil orelse Rec =:= []) andalso (Cl0 =:= nil orelse Cl0 =:= [])) of
                    true -> xav_a64_csp_sites_loop(V, Sp, al_wrap((I + 1)), N, Nn, Sm, K, Cm, Skip);
                    false -> case (Cl0 =:= nil orelse Cl0 =:= []) of
                        true -> ("@" ++ al_str(I) ++ ": bl saves and reloads caller-saved registers but has no site record");
                        false -> case (al_cdr(xav_a64_csp_origin(V, I, N)) =:= 0) of
                            true -> ("@" ++ al_str(I) ++ ": site record on a noreturn trap call");
                            false -> case (not al_truthy(xav_a64_csp_set_eq_p(Cl, Rec))) of
                                true -> ("@" ++ al_str(I) ++ ": site plan " ++ al_str(Cl) ++ " differs from the machine saves and reloads " ++ al_str(Rec));
                                false -> Ee = xav_a64_csp_site_ents_err(V, Sp, I, Cl, Nn),
                                case is_list(Ee) of
                                    true -> ("@" ++ al_str(I) ++ ": " ++ Ee);
                                    false -> xav_a64_csp_sites_loop(V, Sp, al_wrap((I + 1)), N, Nn, Sm, al_wrap((K + 1)), Cm, Skip)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Set of the call indices whose record is an `(air ...)` origin of an AIR call that is no eligible cold safepoint: an
%% ordinary call, whose frame stores and loads around it are spills, not a save plan.
% local
% -spec xav_a64_csp_ordinary(list(), any(), map()) -> map().
xav_a64_csp_ordinary(Prep, Af, Cm) ->
    case (not (is_tuple(Af) andalso element(1, Af) =:= al_vec)) of
        true -> #{};
        false ->
            al_map_fold(fun(M, J, R) -> O = al_nth(1, R),
    case ((xav_a64_csp_head(O) =:= "air") andalso
        (xav_list_len(O) =:= 4) andalso
        al_truthy(fixnump(al_nth(1, O))) andalso
        al_truthy(fixnump(al_nth(2, O))) andalso
        (not al_truthy(xav_a64_csp_eligible_p(Prep, Af, al_nth(1, O), al_nth(2, O))))) of
        true -> al_put(M, J, true);
        false -> M
    end end, #{}, Cm)
    end.

%% A-CSP-1 eligibility in both directions: a site record on an AIR call is on the main-path call of an eligible one (a
%% backend call of an AIR instruction's lowering, such as an `(rt alloc)` slow path, keeps its machine-checked save
%% plan), and every eligible AIR call's machine call has a site record.
% local
% -spec xav_a64_csp_elig_err(list(), list(), map(), map(), map(), list()) -> string() | nil.
xav_a64_csp_elig_err(Prep, Af, Cm, Sm, Bound, Ov) ->
    case al_map_fold(fun(Acc, J, Pl) -> case (not (Acc =:= nil orelse Acc =:= [])) of
        true -> Acc;
        false ->
            Rec = al_map_get_or(Cm, J, nil),
            O = case (is_list(Rec) andalso Rec =/= []) of
                true -> al_nth(1, Rec);
                false -> nil
            end,
            Ow = case (J < al_len(Ov)) of
                true -> al_at(Ov, J);
                false -> nil
            end,
            case ((xav_a64_csp_head(O) =:= "air") andalso
                (xav_a64_csp_path(al_nth(3, O)) =:= "main") andalso
                al_truthy(xav_a64_csp_eligible_p(Prep, Af, al_nth(1, O), al_nth(2, O)))) of
                true -> nil;
                false -> case (xav_a64_csp_head(O) =:= "air") of
                    true -> ("@" ++ al_str(J) ++ ": site record on a call that is no eligible cold safepoint");
                    false -> case ((is_tuple(Ow) andalso element(1, Ow) =:= al_vec) orelse (Ow =:= any)) of
                        true -> nil;
                        false -> ("@" ++ al_str(J) ++ ": site record on a call outside every AIR instruction")
                    end
                end
            end
    end end, nil, Sm) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            al_map_fold(fun(Acc_1, Key, Cs) -> case (not (Acc_1 =:= nil orelse Acc_1 =:= [])) of
        true -> Acc_1;
        false ->
            Bid = al_wrap(((Key bsr 16) - 1)),
            Idx = al_wrap(((Key band 65535) - 1)),
            M = xav_a64_csp_alist_v("main", Cs),
            case ((is_list(M) andalso M =/= []) andalso
                al_truthy(xav_a64_csp_eligible_p(Prep, Af, Bid, Idx)) andalso
                (not maps:is_key(al_car(M), Sm))) of
                true -> ("@" ++ al_str(al_car(M)) ++ ": eligible cold safepoint call (" ++ al_str(Bid) ++ " " ++ al_str(Idx) ++ ") has no site record");
                false -> nil
            end
    end end, nil, Bound)
    end.

%% Map `value name -> (bid idx pos)` of every instruction destination of `af`.
% local
% -spec xav_a64_csp_def_sites(list()) -> map().
xav_a64_csp_def_sites(Af) ->
    xav_list_fold(
        fun(M, B) -> al_car(xav_list_fold(
            fun(Acc, Pi) -> al_cons(al_car(xav_list_fold(
                fun(A, D) -> al_cons(al_put(al_car(A), al_car(D), [al_at(B, 0), al_cdr(Acc), al_cdr(A)]), al_wrap((al_cdr(A) + 1))) end,
                al_cons(al_car(Acc), 0),
                al_nth(0, Pi)
            )), al_wrap((al_cdr(Acc) + 1))) end,
            al_cons(M, 0),
            al_at(B, 3)
        )) end,
        #{},
        al_at(Af, 1)
    ).

%% Diagnostic for one def anchor `(path j res)` of value `nm` at `(bid idx pos)` with location `loc`, or nil: the
%% anchor lies in the instruction's range for its path, carries the value's result position, and writes the location
%% in a role of the op: an AIR call's result is written by its bound machine call (`x0`, `d0` for an `f64` / `f32`),
%% any other result by an instruction writing the register (a backend runtime call of the op's lowering: its `x0`),
%% never by the machine call of another AIR call.
% local
% -spec xav_a64_csp_anchor_err(list(), list(), list(), map(), list(), string(), list(), list(), string(), map(), map()) -> string() | nil.
xav_a64_csp_anchor_err(Af, V, Ov, Bound, Sp, Nm, Ds, A, Loc, Hm, Cm) ->
    case al_truthy(xav_a64_csp_dup_anchor_p(A)) of
        true -> xav_a64_csp_dup_anchor_err(Af, V, Ov, Nm, Ds, A);
        false -> xav_a64_csp_main_anchor_err(Af, V, Ov, Bound, Sp, Nm, Ds, A, Loc, Hm, Cm)
    end.

%% Diagnostic for a duplicate-range anchor `(dup J POS LOC)` of value `nm` at `(bid idx pos)`, or nil: index J lies in
%% a duplicate range of the value's AIR instruction, which is no call or identity copy, result position 0, and writes
%% register LOC.
% local
% -spec xav_a64_csp_dup_anchor_err(list(), list(), list(), string(), list(), list()) -> string() | nil.
xav_a64_csp_dup_anchor_err(Af, V, Ov, Nm, Ds, A) ->
    J = al_nth(1, A),
    Ow = case ((J >= 0) andalso (J < al_len(V))) of
        true -> al_at(Ov, J);
        false -> nil
    end,
    Pi = xav_a64_csp_air_ins(Af, al_nth(0, Ds), al_nth(1, Ds)),
    Slot = xav_a64_csp_loc_slot(al_nth(3, A)),
    case (not ((is_tuple(Ow) andalso element(1, Ow) =:= al_vec) andalso
        (al_at(Ow, 2) =:= "dup") andalso
        (al_at(Ow, 0) =:= al_nth(0, Ds)) andalso
        (al_at(Ow, 1) =:= al_nth(1, Ds)))) of
        true -> ("duplicate def anchor of " ++ Nm ++ " lies outside the duplicates of its AIR instruction");
        false -> case ((Pi =:= nil orelse Pi =:= []) orelse
            al_truthy(xav_a64_csp_call_op_p(al_nth(1, Pi))) orelse
            al_truthy(xav_a64_csp_copy_op_p(al_nth(1, Pi))) orelse
            (not (al_nth(2, A) =:= 0)) orelse
            (not (al_nth(2, Ds) =:= 0))) of
            true -> ("duplicate def anchor of " ++ Nm ++ " on no computed result");
            false -> case (Slot < 0) of
                true -> ("def location " ++ al_nth(3, A) ++ " of " ++ Nm ++ " is no register");
                false -> case al_truthy(case (Slot < 32) of
                    true -> ((xav_a64_gpr_write_mask(al_at(V, J)) band xav_bit(Slot)) =:= 0);
                    false -> ((xav_a64_fp_dest_mask(al_at(V, J)) band xav_bit(al_wrap((Slot - 32)))) =:= 0)
                end) of
                    true -> ("duplicate def anchor of " ++ Nm ++ " does not write " ++ al_nth(3, A));
                    false -> nil
                end
            end
        end
    end.

%% xav-a64-csp-anchor-err of a main, fast, slow or cold path anchor.
% local
% -spec xav_a64_csp_main_anchor_err(list(), list(), list(), map(), list(), string(), list(), list(), string(), map(), map()) -> string() | nil.
xav_a64_csp_main_anchor_err(Af, V, Ov, Bound, Sp, Nm, Ds, A, Loc, Hm, Cm) ->
    Path = xav_a64_csp_path(al_nth(0, A)),
    J = al_nth(1, A),
    Pi = xav_a64_csp_air_ins(Af, al_nth(0, Ds), al_nth(1, Ds)),
    Op = al_nth(1, Pi),
    Slot = xav_a64_csp_loc_slot(Loc),
    Ow = case ((J >= 0) andalso (J < al_len(V))) of
        true -> al_at(Ov, J);
        false -> nil
    end,
    Ins = case (is_tuple(Ow) andalso element(1, Ow) =:= al_vec) of
        true -> al_at(V, J);
        false -> nil
    end,
    FpP = member(al_map_get_or(al_at(Af, 3), Nm, "val"), ["f64", "f32"]),
    case al_truthy(xav_str_starts_with_p(Loc, "=")) of
        true -> xav_a64_csp_alias_err(Af, V, Hm, Nm, Ds, A, al_sub(Loc, 1, al_len(Loc)));
        false -> case (not ((is_tuple(Ow) andalso element(1, Ow) =:= al_vec) andalso
            (al_at(Ow, 0) =:= al_nth(0, Ds)) andalso
            (al_at(Ow, 2) =:= Path) andalso
            ((al_at(Ow, 1) =:= al_nth(1, Ds)) orelse
                al_truthy(xav_a64_csp_fused_into_p(Hm, V, al_nth(0, Ds), al_nth(1, Ds), al_at(Ow, 1)))))) of
            true -> ("def anchor of " ++ Nm ++ " lies outside the " ++ Path ++ " range of its AIR instruction");
            false -> case (not (al_nth(2, A) =:= al_nth(2, Ds))) of
                true -> ("def anchor of " ++ Nm ++ " names result position " ++ al_str(al_nth(2, A)));
                false -> case (Slot < 0) of
                    true -> ("def location " ++ Loc ++ " of " ++ Nm ++ " is no register");
                    false -> case (al_truthy(xav_a64_csp_call_op_p(Op)) andalso (al_nth(2, Ds) =:= 0)) of
                        true -> case ((xav_a64_csp_alist_v(Path, al_map_get_or(Bound, xav_a64_csp_pk(al_nth(0, Ds), al_nth(1, Ds)), nil)) =:= al_cons(J, Path)) andalso
                            (Loc =:= case al_truthy(FpP) of
                                true -> "d0";
                                false -> "x0"
                            end)) of
                            true -> nil;
                            false ->
                                ("def of call result " ++ Nm ++ " is not its machine call writing " ++ case al_truthy(FpP) of
    true -> "d0";
    false -> "x0"
end)
                        end;
                        false -> case (al_truthy(xav_a64_csp_call_op_p(Op)) andalso
                            (xav_a64_csp_alist_v(Path, al_map_get_or(Bound, xav_a64_csp_pk(al_nth(0, Ds), al_nth(1, Ds)), nil)) =:= al_cons(J, Path))) of
                            true -> case (Loc =:= xav_a64_csp_abi_res(al_nth(0, Pi), al_nth(2, Ds), 0, 0, 0)) of
                                true -> nil;
                                false -> ("def of call result " ++ Nm ++ " at its call is not its ABI result register")
                            end;
                            false -> case (al_truthy(member(al_car(Ins), [bl, blr])) andalso
                                (xav_a64_csp_head(al_nth(1, al_map_get_or(Cm, J, [J, [air], 0]))) =:= "air")) of
                                true -> ("def of " ++ Nm ++ " is bound to the call of another AIR instruction");
                                false -> case (al_truthy(member(al_car(Ins), [bl, blr])) andalso (not (Loc =:= "x0"))) of
                                    true -> ("def of " ++ Nm ++ " at a backend call is not its result x0");
                                    false -> case al_truthy(case (Slot < 32) of
                                        true -> ((xav_a64_gpr_write_mask(Ins) band xav_bit(Slot)) =:= 0);
                                        false -> ((xav_a64_fp_dest_mask(Ins) band xav_bit(al_wrap((Slot - 32)))) =:= 0)
                                    end) of
                                        true -> ("def anchor of " ++ Nm ++ " does not write " ++ Loc);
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

%% ABI register of result `pos` of the destinations `ds` (`(name . type)`) of a multi-result call: `x<g>` / `d<f>` with
%% `g` / `f` the GPR and FP results before it (from position `i`), "" past the eighth of its class.
% local
% -spec xav_a64_csp_abi_res(list(), integer(), integer(), integer(), integer()) -> string().
xav_a64_csp_abi_res(Ds, Pos, I, G, F) ->
    FpP = case (is_list(Ds) andalso Ds =/= []) of
        true ->
            member(al_cdr(al_car(Ds)), ["f64", "f32"]);
        false -> nil
    end,
    case (Ds =:= nil orelse Ds =:= []) of
        true -> "";
        false -> case (I =:= Pos) of
            true -> case (case al_truthy(FpP) of
                true -> F;
                false -> G
            end >= 8) of
                true -> "";
                false -> case al_truthy(FpP) of
                    true -> ("d" ++ al_str(F));
                    false -> ("x" ++ al_str(G))
                end
            end;
            false -> xav_a64_csp_abi_res(
                al_cdr(Ds),
                Pos,
                al_wrap((I + 1)),
                case al_truthy(FpP) of
                    true -> G;
                    false -> al_wrap((G + 1))
                end,
                case al_truthy(FpP) of
                    true -> al_wrap((F + 1));
                    false -> F
                end
            )
        end
    end.

%% True for the one-operand AIR-L identity ops (same-width bit reinterpretations, moves and refinements), whose result
%% holds its operand's bits (a load is no identity: it reads memory at its operand).
% local
% -spec xav_a64_csp_copy_op_p(string()) -> boolean().
xav_a64_csp_copy_op_p(Op) ->
    member(Op, ["l.val.bits", "l.bits.val", "l.bitcast", "l.mov", "h.refine", "l.ptr.val", "l.val.ptr"]).

%% True when no instruction of v[s, e) writes a register other than the scratch `x16` / `x17` (stores and compares
%% only: RA glue of a copy).
% local
% -spec xav_a64_csp_no_reg_write_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_no_reg_write_p(V, S, E) ->
    case (S >= E) of
        true -> true;
        false -> case (al_at(V, S) =:= ['mov-rr', 29, 31]) of
            true -> xav_a64_csp_no_reg_write_p(V, al_wrap((S + 1)), E);
            false -> case (not ((xav_a64_gpr_write_mask(al_at(V, S)) band al_wrap((al_wrap((2147483647 - 65536)) - 131072))) =:= 0)) of
                true -> nil;
                false -> case (not (xav_a64_fp_dest_mask(al_at(V, S)) =:= 0)) of
                    true -> nil;
                    false -> xav_a64_csp_no_reg_write_p(V, al_wrap((S + 1)), E)
                end
            end
        end
    end.

%% Diagnostic for a copy binding `(main -1 0)` / `=SRC` of value `nm` at `(bid idx pos)`, or nil: an identity AIR
%% instruction (xav-a64-csp-copy-op-p, or `l.fix.word` of a tag-0 word) whose range writes no register and whose only
%% operand is `src` (the result shares its operand's token).
% local
% -spec xav_a64_csp_alias_err(list(), list(), map(), string(), list(), list(), string()) -> string() | nil.
xav_a64_csp_alias_err(Af, V, Hm, Nm, Ds, A, Src) ->
    Pi = xav_a64_csp_air_ins(Af, al_nth(0, Ds), al_nth(1, Ds)),
    H = al_map_get_or(Hm, xav_a64_csp_pk(al_nth(0, Ds), al_nth(1, Ds)), nil),
    Op = al_nth(1, Pi),
    case ((al_nth(1, A) =:= -1) andalso
        (al_nth(2, A) =:= 0) andalso
        (is_list(H) andalso H =/= []) andalso
        al_truthy(xav_a64_csp_no_reg_write_p(V, al_nth(0, H), al_nth(1, H))) andalso
        (xav_a64_csp_uses(Pi, nil) =:= [Src]) andalso
        (al_truthy(xav_a64_csp_copy_op_p(Op)) orelse
            ((Op =:= "l.fix.word") andalso al_truthy(xav_air_clauses_has_attr_p(al_nth(3, Pi), "tag0"))))) of
        true -> nil;
        false -> ("copy binding of " ++ Nm ++ " to " ++ Src ++ " is no codeless identity instruction")
    end.

%% True when AIR instruction `(bid, idx)` has a hot range of no code (empty, or its block's label only) and `i2` is the
%% nearest instruction of its block with code after it or before it (the neighbour its lowering was merged into).
% local
% -spec xav_a64_csp_fused_into_p(map(), list(), integer(), integer(), integer()) -> boolean().
xav_a64_csp_fused_into_p(Hm, V, Bid, Idx, I2) ->
    H = al_map_get_or(Hm, xav_a64_csp_pk(Bid, Idx), nil),
    case (is_list(H) andalso H =/= []) of
        true ->
            case al_truthy(xav_a64_csp_nocode_p(V, al_nth(0, H), al_nth(1, H))) of
                true ->
                    case case (I2 > Idx) of
                        true ->
                            xav_a64_csp_nocode_between_p(Hm, V, Bid, al_wrap((Idx + 1)), I2);
                        false -> nil
                    end of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (I2 < Idx) of
                                true ->
                                    xav_a64_csp_nocode_between_p(Hm, V, Bid, al_wrap((I2 + 1)), Idx);
                                false -> nil
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when v[s, e) holds no instruction but labels.
% local
% -spec xav_a64_csp_nocode_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_nocode_p(V, S, E) ->
    case (S >= E) of
        true -> true;
        false -> case (not (al_car(al_at(V, S)) =:= lbl)) of
            true -> nil;
            false -> xav_a64_csp_nocode_p(V, al_wrap((S + 1)), E)
        end
    end.

%% True when the hot ranges of instructions [i, k) of block `bid` hold no code (xav-a64-csp-nocode-p).
% local
% -spec xav_a64_csp_nocode_between_p(map(), list(), integer(), integer(), integer()) -> boolean().
xav_a64_csp_nocode_between_p(Hm, V, Bid, I, K) ->
    case (I >= K) of
        true -> true;
        false -> case al_truthy(begin
            H = al_map_get_or(Hm, xav_a64_csp_pk(Bid, I), nil),
            ((is_list(H) andalso H =/= []) andalso
                (not al_truthy(xav_a64_csp_nocode_p(V, al_nth(0, H), al_nth(1, H)))))
        end) of
            true -> nil;
            false -> xav_a64_csp_nocode_between_p(Hm, V, Bid, al_wrap((I + 1)), K)
        end
    end.

%% True when the hot ranges of instructions [i, k) of block `bid` are all empty.
% local
% -spec xav_a64_csp_empty_between_p(map(), integer(), integer(), integer()) -> boolean().
xav_a64_csp_empty_between_p(Hm, Bid, I, K) ->
    case (I >= K) of
        true -> true;
        false -> case al_truthy(begin
            H = al_map_get_or(Hm, xav_a64_csp_pk(Bid, I), nil),
            ((is_list(H) andalso H =/= []) andalso (al_nth(0, H) < al_nth(1, H)))
        end) of
            true -> nil;
            false -> xav_a64_csp_empty_between_p(Hm, Bid, al_wrap((I + 1)), K)
        end
    end.

%% A-CSP-0 def check: `(values err defmap aliases)` with `defmap` mapping each anchor index to its `(name . slot)` writes
%% (and -2 to the parameter register map of xav-a64-csp-param-locs); every record names an AIR value once, every anchor
%% checks (xav-a64-csp-anchor-err) and no two values share an anchor.
% local
% -spec xav_a64_csp_defs_check(list(), list(), list(), map(), list(), list(), map(), map()) -> {string() | nil, map(), map()}.
xav_a64_csp_defs_check(Af, V, Ov, Bound, Sp, Ds0, Hm, Cm) ->
    Dsites = xav_a64_csp_def_sites(Af),
    PrmP = fun(D) -> (al_nth(1, D) =:= [[main, -2, 0]]) end,
    Ds = xav_list_fold(
        fun(A, D_1) -> case al_truthy(PrmP(D_1)) of
                true -> A;
                false -> (A ++ [D_1])
            end end,
        nil,
        Ds0
    ),
    Pl = xav_a64_csp_param_locs(
        Af,
        xav_list_fold(
            fun(A_1, D_2) -> case al_truthy(PrmP(D_2)) of
                    true -> al_cons(D_2, A_1);
                    false -> A_1
                end end,
            nil,
            Ds0
        )
    ),
    R = case is_list(Pl) of
        true -> [Pl, #{}];
        false -> xav_a64_csp_defs_fold(Af, V, Ov, Bound, Sp, Ds, Dsites, Hm, Cm)
    end,
    {values, al_nth(0, R), case is_list(Pl) of
    true -> al_nth(1, R);
    false -> al_put(al_nth(1, R), -2, Pl)
end, xav_list_fold(
    fun(M, D_3) -> case al_truthy(xav_str_starts_with_p(al_nth(2, D_3), "=")) of
            true -> al_put(M, al_nth(0, D_3), al_sub(al_nth(2, D_3), 1, al_len(al_nth(2, D_3))));
            false -> M
        end end,
    #{},
    Ds
)}.

%% Map `parameter -> register slot` of the block-parameter records `ps` (`(NAME ((main -2 0)) LOC)`: the register a block
%% parameter takes at its block's entry), or a diagnostic (no block parameter of `af`, a duplicate, no register).
% local
% -spec xav_a64_csp_param_locs(list(), list()) -> any().
xav_a64_csp_param_locs(Af, Ps) ->
    All = xav_list_fold(
        fun(M, B) -> xav_list_fold(fun(M2, P) -> al_put(M2, al_car(P), true) end, M, al_at(B, 2)) end,
        #{},
        al_at(Af, 1)
    ),
    xav_list_fold(
        fun(Acc, D) -> case is_list(Acc) of
                true -> Acc;
                false -> case (not maps:is_key(al_nth(0, D), All)) of
                    true -> ("parameter record names no block parameter: " ++ al_nth(0, D));
                    false -> case maps:is_key(al_nth(0, D), Acc) of
                        true -> ("duplicate parameter record of " ++ al_nth(0, D));
                        false -> case (xav_a64_csp_param_loc_slot(al_nth(2, D)) =:= -1) of
                            true -> ("parameter location " ++ al_nth(2, D) ++ " of " ++ al_nth(0, D) ++ " is no register");
                            false -> al_put(Acc, al_nth(0, D), xav_a64_csp_param_loc_slot(al_nth(2, D)))
                        end
                    end
                end
            end end,
        #{},
        Ps
    ).

%% Fold of xav-a64-csp-defs-check over the def records `ds`: `(err defmap seen)`.
% local
% -spec xav_a64_csp_defs_fold(list(), list(), list(), map(), list(), list(), map(), map(), map()) -> list().
xav_a64_csp_defs_fold(Af, V, Ov, Bound, Sp, Ds, Dsites, Hm, Cm) ->
    xav_list_fold(
        fun(Acc, D) -> Err = al_nth(0, Acc),
            Dm = al_nth(1, Acc),
            Seen = al_nth(2, Acc),
            case (not (Err =:= nil orelse Err =:= [])) of
                true -> Acc;
                false -> case maps:is_key(al_nth(0, D), Seen) of
                    true -> [("duplicate def record of " ++ al_nth(0, D)), Dm, Seen];
                    false -> case (not maps:is_key(al_nth(0, D), Dsites)) of
                        true -> [("def record names no AIR-L value: " ++ al_nth(0, D)), Dm, Seen];
                        false -> Ae = xav_list_fold(
                            fun(E, A) -> case (E =:= nil orelse E =:= []) of
                                    true ->
                                        xav_a64_csp_anchor_err(
                                            Af,
                                            V,
                                            Ov,
                                            Bound,
                                            Sp,
                                            al_nth(0, D),
                                            maps:get(al_nth(0, D), Dsites, nil),
                                            A,
                                            al_nth(2, D),
                                            Hm,
                                            Cm
                                        );
                                    false -> E
                                end end,
                            nil,
                            al_nth(1, D)
                        ),
                        case (not (Ae =:= nil orelse Ae =:= [])) of
                            true -> [Ae, Dm, Seen];
                            false -> case ((not al_truthy(xav_str_starts_with_p(al_nth(2, D), "="))) andalso
                                al_truthy(xav_list_fold(
                                    fun(Acc2, A_1) -> case Acc2 of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                xav_list_fold(
                                                    fun(X, W) -> case X of
                                                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                            _ ->
                                                                (al_nth(1, W) =:= xav_a64_csp_loc_slot(xav_a64_csp_anchor_loc(A_1, al_nth(2, D))))
                                                        end end,
                                                    nil,
                                                    al_map_get_or(Dm, al_nth(1, A_1), nil)
                                                )
                                        end end,
                                    nil,
                                    al_nth(1, D)
                                ))) of
                                true -> [("two values share the def anchor of " ++ al_nth(0, D)), Dm, Seen];
                                false -> [
                                    nil,
                                    case al_truthy(xav_str_starts_with_p(al_nth(2, D), "=")) of
                                        true -> Dm;
                                        false ->
                                            xav_list_fold(
                                                fun(M, A_2) -> al_put(M, al_nth(1, A_2), al_cons([
                                                    al_nth(0, D),
                                                    xav_a64_csp_loc_slot(xav_a64_csp_anchor_loc(A_2, al_nth(2, D))),
                                                    case xav_a64_csp_dup_anchor_p(A_2) of
                                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                        _ ->
                                                            xav_a64_csp_in_own_p(Hm, maps:get(al_nth(0, D), Dsites, nil), al_nth(1, A_2))
                                                    end
                                                ], al_map_get_or(M, al_nth(1, A_2), nil))) end,
                                                Dm,
                                                al_nth(1, D)
                                            )
                                    end,
                                    al_put(Seen, al_nth(0, D), true)
                                ]
                            end
                        end
                    end
                end
            end end,
        [nil, #{}, #{}],
        Ds
    ).

%% AIR positions `(bid . idx)` of `af` reading value `nm` (operands, and terminator reads under the live-in sets `li`).
% local
% -spec xav_a64_csp_use_pos(list(), any(), string()) -> list().
xav_a64_csp_use_pos(Af, Li, Nm) ->
    xav_list_fold(
        fun(Acc, B) -> Iv = al_at(B, 6),
            A1 = xav_list_fold(
                fun(A, I) -> case al_truthy(member(Nm, xav_a64_csp_uses(al_at(Iv, I), nil))) of
                        true -> al_cons(al_cons(al_at(B, 0), I), A);
                        false -> A
                    end end,
                Acc,
                xav_a64_csp_range(0, al_len(Iv), nil)
            ),
            case al_truthy(member(Nm, xav_a64_csp_term_uses(Af, Li, al_at(B, 4)))) of
                true -> al_cons(al_cons(al_at(B, 0), al_len(Iv)), A1);
                false -> A1
            end end,
        nil,
        al_at(Af, 1)
    ).

%% Watch map `j -> ((r1 . names) | (avail . names) ...)` of the site calls `sites` (`(j bid idx held)`, `held` the names
%% some register or frame word holds just before the call): no `ptr` or vector live across the call and every `val` of
%% `L(c)` rooted (xav-a64-csp-r1-err), and every value of `L(c)` held before the call and every result of the call still
%% available after the call, at every later instruction of the call's block that reads it and,
%% when it is live out, where the call's straight-line run ends or at the block's terminator, or after the block's last
%% instruction when the terminator has no code of its own (key `-2 - j`, checked once instruction `j` ran) (A-CSP-5: a
%% missing or wrong reload, or a reload overwriting a result before its capture, loses a token).
% local
% -spec xav_a64_csp_watches(list(), list(), map(), map(), list(), map(), map(), list(), map(), map()) -> map().
xav_a64_csp_watches(Af, Li, Hm, CmCold, Sites, W, Al, V, Cs, Gcs) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> W;
        false ->
            S = al_car(Sites),
            J = al_nth(0, S),
            Bid = al_nth(1, S),
            Idx = al_nth(2, S),
            La = xav_a64_csp_live_across(Af, Li, Bid, Idx),
            Lc0 = xav_list_fold(
                fun(A, Nm) -> case maps:is_key(Nm, Cs) of
                        true -> A;
                        false -> al_cons(xav_a64_csp_root(Al, Nm, 16), A)
                    end end,
                nil,
                La
            ),
            Lty = xav_list_fold(
                fun(M, Nm_1) -> case maps:is_key(Nm_1, Cs) of
                        true -> M;
                        false ->
                            R = xav_a64_csp_root(Al, Nm_1, 16),
                            Ty = case al_truthy(member(al_map_get_or(Gcs, R, nil), [b1, tag0])) of
                                true -> "i64";
                                false -> al_map_get_or(al_at(Af, 3), Nm_1, "val")
                            end,
                            case (al_map_get_or(M, R, "") =:= "val") of
                                true -> M;
                                false -> al_put(M, R, Ty)
                            end
                    end end,
                #{},
                La
            ),
            Lc = xav_list_fold(
                fun(A_1, Nm_2) -> case maps:is_key(Nm_2, al_nth(3, S)) of
                        true -> al_cons(Nm_2, A_1);
                        false -> A_1
                    end end,
                nil,
                Lc0
            ),
            Pi = xav_a64_csp_air_ins(Af, Bid, Idx),
            Res = case al_truthy(xav_a64_csp_call_op_p(al_nth(1, Pi))) of
                true ->
                    xav_list_fold(
                        fun(A_2, D) -> al_cons(xav_a64_csp_root(Al, al_car(D), 16), A_2) end,
                        nil,
                        al_nth(0, Pi)
                    );
                false -> nil
            end,
            Ni = al_len(al_at(al_at(al_at(Af, 10), Bid), 6)),
            W1 = al_put(W, J, al_cons(al_cons(r1, al_map_fold(fun(A_3, Nm_3, Ty_1) -> al_cons(al_cons(Nm_3, Ty_1), A_3) end, nil, Lty)), al_map_get_or(W, J, nil))),
            Tr = al_map_get_or(Hm, xav_a64_csp_pk(Bid, Ni), nil),
            Lt = xav_a64_csp_live_before(Af, Li, Bid, al_wrap((Ni - 1))),
            Lco = xav_list_fold(
                fun(A_4, Nm_4) -> case al_truthy(xav_a64_csp_live_root_p(Lt, Al, Nm_4)) of
                        true -> al_cons(Nm_4, A_4);
                        false -> A_4
                    end end,
                nil,
                (Res ++ Lc)
            ),
            Tj0 = case (not (is_list(Tr) andalso Tr =/= [])) of
                true -> -1;
                false -> case (al_nth(0, Tr) < al_nth(1, Tr)) of
                    true -> al_nth(0, Tr);
                    false -> al_wrap((xav_a64_csp_blk_last_end(Hm, Bid, Ni, -1) - 1))
                end
            end,
            Cut = xav_a64_csp_first_cut(V, al_wrap((J + 1)), Tj0),
            LblCutP = (((Cut >= 0) andalso (al_car(al_at(V, Cut)) =:= lbl)) orelse
                ((Cut < 0) andalso (Tj0 > J) andalso (al_car(al_at(V, Tj0)) =:= lbl))),
            Tj = case ((Cut >= 0) andalso (al_car(al_at(V, Cut)) =:= lbl)) of
                true -> al_wrap((Cut - 1));
                false -> case (Cut >= 0) of
                    true -> Cut;
                    false -> case al_truthy(LblCutP) of
                        true -> al_wrap((Tj0 - 1));
                        false -> Tj0
                    end
                end
            end,
            PostP = case LblCutP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((Cut < 0) andalso (is_list(Tr) andalso Tr =/= []) andalso (al_nth(0, Tr) >= al_nth(1, Tr)))
            end,
            Wk = case al_truthy(PostP) of
                true -> al_wrap((-2 - Tj));
                false -> Tj
            end,
            W2 = case ((Tj > J) orelse (al_truthy(PostP) andalso (Tj =:= J))) of
                true -> al_put(W1, Wk, al_cons(al_cons(avail, Lco), al_map_get_or(W1, Wk, nil)));
                false -> W1
            end,
            Iv = al_at(al_at(al_at(Af, 10), Bid), 6),
            W3 = xav_a64_csp_cold_watch(V, CmCold, Bid, Idx, J, Lc, Res, Lco, Iv, Ni, Al, W2),
            xav_a64_csp_watches(
                Af,
                Li,
                Hm,
                CmCold,
                al_cdr(Sites),
                xav_a64_csp_blk_watches(
                    Iv,
                    al_wrap((Idx + 1)),
                    Ni,
                    Hm,
                    Bid,
                    Idx,
                    J,
                    Al,
                    xav_a64_csp_set_of((Res ++ Lc)),
                    W3
                ),
                Al,
                V,
                Cs,
                Gcs
            )
    end.

%% Watch point of a use at position `u` of block `bid` (hot range start `s0`) after the call at `j` (position `idx`):
%% `s0` when the use's range has code, else the start of the nearest earlier position's non-empty range after `j` (its
%% lowering merged into that code, which may read the value first), else `s0`.
% local
% -spec xav_a64_csp_use_point(map(), integer(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_csp_use_point(Hm, Bid, U, Idx, J, S0) ->
    H = al_map_get_or(Hm, xav_a64_csp_pk(Bid, U), nil),
    case ((is_list(H) andalso H =/= []) andalso (al_nth(0, H) < al_nth(1, H))) of
        true -> case (al_nth(0, H) > J) of
            true -> al_nth(0, H);
            false -> S0
        end;
        false -> case (U =< al_wrap((Idx + 1))) of
            true -> S0;
            false -> P = xav_a64_csp_use_point(Hm, Bid, al_wrap((U - 1)), Idx, J, S0),
            case (P > J) of
                true -> P;
                false -> S0
            end
        end
    end.

%% Set of the constant values of `af`: `h.const` results and the one-operand identities of no variable (a constant `f64`
%% bit pattern), whose words the collector never moves, so they need no root and the register allocator rebuilds them at
%% their uses.
% local
% -spec xav_a64_csp_consts(list()) -> map().
xav_a64_csp_consts(Af) ->
    xav_list_fold(
        fun(M, B) -> xav_list_fold(
                fun(M2, Pi) -> Ds = al_nth(0, Pi),
                    case ((is_list(Ds) andalso Ds =/= []) andalso
                        al_null(al_cdr(Ds)) andalso
                        al_pairp(al_car(Ds)) andalso
                        al_null(xav_a64_csp_uses(Pi, nil)) andalso
                        ((al_nth(1, Pi) =:= "h.const") orelse al_truthy(xav_a64_csp_copy_op_p(al_nth(1, Pi))))) of
                        true -> al_put(M2, al_car(al_car(Ds)), xav_a64_csp_const_word(Pi));
                        false -> M2
                    end end,
                M,
                al_at(B, 3)
            ) end,
        #{},
        al_at(Af, 1)
    ).

%% Set of the value names state `st` holds (a register or frame word with its strong or weak token), nil: none.
% local
% -spec xav_a64_csp_held_names(any()) -> map().
xav_a64_csp_held_names(St) ->
    case (not (is_tuple(St) andalso element(1, St) =:= al_vec)) of
        true -> #{};
        false ->
            Add = fun(M, X) -> xav_list_fold(fun(M2, Nm) -> al_put(M2, Nm, true) end, M, xav_a64_csp_tnames(X)) end,
            al_map_fold(fun(M_1, K, X_1) -> Add(M_1, X_1) end, xav_list_fold(fun(M_2, R) -> Add(M_2, al_at(St, R)) end, #{}, xav_a64_csp_all_slots(63, nil)), al_at(St, 64))
    end.

%% Index of the first instruction of v[i, e) that ends a site scan (xav-a64-csp-site-cut-p), or -1: where the straight
%% line after a site call leaves it (code a pass duplicated after the call stays inside its owner's range).
% local
% -spec xav_a64_csp_first_cut(list(), integer(), integer()) -> integer().
xav_a64_csp_first_cut(V, I, E) ->
    case (I >= E) of
        true -> -1;
        false -> case al_truthy(xav_a64_csp_site_cut_p(al_at(V, I))) of
            true -> I;
            false -> xav_a64_csp_first_cut(V, al_wrap((I + 1)), E)
        end
    end.

%% End of the last non-empty hot range of block `bid` among its positions [0, i] (`best`: the largest so far), or -1.
% local
% -spec xav_a64_csp_blk_last_end(map(), integer(), integer(), integer()) -> integer().
xav_a64_csp_blk_last_end(Hm, Bid, I, Best) ->
    case (I < 0) of
        true -> Best;
        false ->
            H = al_map_get_or(Hm, xav_a64_csp_pk(Bid, I), nil),
            xav_a64_csp_blk_last_end(
                Hm,
                Bid,
                al_wrap((I - 1)),
                case ((is_list(H) andalso H =/= []) andalso
                    (al_nth(0, H) < al_nth(1, H)) andalso
                    (al_nth(1, H) > Best)) of
                    true -> al_nth(1, H);
                    false -> Best
                end
            )
    end.

%% AIR positions reading a value of identity class `nm` (xav-a64-csp-use-pos over the class members).
% local
% -spec xav_a64_csp_use_pos_root(list(), any(), string(), map()) -> list().
xav_a64_csp_use_pos_root(Af, Li, Nm, Al) ->
    al_map_fold(fun(Acc, K, Ty) -> case (xav_a64_csp_root(Al, K, 16) =:= Nm) of
        true -> (xav_a64_csp_use_pos(Af, Li, K) ++ Acc);
        false -> Acc
    end end, xav_a64_csp_use_pos(Af, Li, Nm), al_at(Af, 3)).

%% `(vec af ranges)` of the imap section `im` under prepared module `prep`: the bound AIR function (nil for an AIR-free
%% dump or an `a64-aead-hw` leaf) and the range entries, or a diagnostic string.
% local
% -spec xav_a64_csp_bind_fn(list(), any(), any()) -> any().
xav_a64_csp_bind_fn(Prep, Im, Ds) ->
    Fnf = case al_pairp(al_cdr(Im)) of
        true -> al_nth(1, Im);
        false -> nil
    end,
    Named = ((is_list(Fnf) andalso Fnf =/= []) andalso
        (xav_a64_csp_head(Fnf) =:= "fn") andalso
        (xav_list_len(Fnf) =:= 2)),
    Nm = case al_truthy(Named) of
        true -> xav_a64_csp_atom(al_nth(1, Fnf));
        false -> ""
    end,
    Af = case al_truthy(Named) of
        true -> al_map_get_or(al_at(Prep, 2), Nm, nil);
        false -> nil
    end,
    case al_null(al_at(Prep, 1)) of
        true -> case (al_null(al_cdr(Im)) andalso (Ds =:= nil orelse Ds =:= [])) of
            true -> al_vec([nil, nil]);
            false -> "imap/def bindings in a dump without AIR-L"
        end;
        false -> case (not al_truthy(Named)) of
            true -> "csp-v1 imap does not name its AIR-L function";
            false -> case (Af =:= nil orelse Af =:= []) of
                true -> ("csp-v1 imap names no AIR-L function of the dump: " ++ Nm);
                false -> case al_truthy(xav_air_list_has_id_p(al_at(Af, 5), "a64-aead-hw")) of
                    true -> case (al_null(al_cdr(al_cdr(Im))) andalso (Ds =:= nil orelse Ds =:= [])) of
                        true -> al_vec([nil, nil]);
                        false -> "an a64-aead-hw leaf carries no AIR binding"
                    end;
                    false -> al_vec([Af, al_cdr(al_cdr(Im))])
                end
            end
        end
    end.

%% Diagnostic for the `(ev 1 ...)` element `ev` of entry `fent` over machine vector `v` (prepared module `prep`), or nil
%% when every csp-v1 record checks.
% -spec xav_a64_csp_check_ev(list(), list(), any(), list()) -> string() | nil.
xav_a64_csp_check_ev(Prep, Fent, Ev, V) ->
    Sec = case ((is_list(Ev) andalso Ev =/= []) andalso (xav_list_len(Ev) >= 3)) of
        true -> xav_a64_csp_find_sec(al_cdr(al_cdr(Ev)), nil);
        false -> "malformed evidence"
    end,
    OkShape = case (is_list(Sec) andalso Sec =/= []) of
        true ->
            case (xav_list_len(Sec) >= 7) of
                true ->
                    case al_truthy(fixnump(al_nth(1, Sec))) of
                        true ->
                            case al_truthy(fixnump(al_nth(2, Sec))) of
                                true ->
                                    ((al_nth(1, Sec) >= 0) andalso
                                        (al_nth(2, Sec) >= -1) andalso
                                        (xav_a64_csp_head(al_nth(3, Sec)) =:= "imap") andalso
                                        (xav_a64_csp_head(al_nth(4, Sec)) =:= "def") andalso
                                        (al_nth(5, Sec) =:= [use]) andalso
                                        (xav_a64_csp_head(al_nth(6, Sec)) =:= "calls"));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    case is_list(Sec) of
        true -> Sec;
        false -> case (not al_truthy(OkShape)) of
            true -> "malformed (csp-v1 N PEND (imap ...) (def ...) (use) (calls ...) site ...) section";
            false -> case (not al_null(xav_a64_csp_calls_shape_err(al_cdr(al_nth(6, Sec))))) of
                true -> xav_a64_csp_calls_shape_err(al_cdr(al_nth(6, Sec)));
                false -> case (not al_null(xav_a64_csp_sites_shape_err(xav_a64_csp_drop(Sec, 7)))) of
                    true -> xav_a64_csp_sites_shape_err(xav_a64_csp_drop(Sec, 7));
                    false -> case (not al_null(xav_a64_csp_def_shape_err(al_cdr(al_nth(4, Sec))))) of
                        true -> xav_a64_csp_def_shape_err(al_cdr(al_nth(4, Sec)));
                        false -> Bf = xav_a64_csp_bind_fn(Prep, al_nth(3, Sec), al_cdr(al_nth(4, Sec))),
                        case is_list(Bf) of
                            true -> Bf;
                            false -> case (not al_null(xav_a64_csp_imap_shape_err(al_at(Bf, 1)))) of
                                true -> xav_a64_csp_imap_shape_err(al_at(Bf, 1));
                                false -> xav_a64_csp_check_body(Prep, Fent, Sec, al_at(Bf, 0), al_at(Bf, 1), V)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Frame, binding and call checks of a well-formed csp-v1 section `sec` bound to `af` (nil: AIR-free).
% local
% -spec xav_a64_csp_check_body(list(), list(), list(), any(), list(), list()) -> string() | nil.
xav_a64_csp_check_body(Prep, Fent, Sec, Af, Es, V) ->
    N = al_len(V),
    Nn = al_nth(1, Sec),
    Fr = xav_a64_csp_frame(V),
    Cm = xav_a64_csp_calls_map(al_cdr(al_nth(6, Sec)), #{}),
    Sm = xav_a64_csp_sites_map(xav_a64_csp_drop(Sec, 7), #{}),
    case (not ((al_car(Fr) =:= Nn) andalso (al_cdr(Fr) =:= al_nth(2, Sec)))) of
        true -> ("csp-v1 frame (N " ++ al_str(Nn) ++ ", PEND " ++ al_str(al_nth(2, Sec)) ++ ") differs from the prologue (N " ++ al_str(al_car(Fr)) ++ ", PEND " ++ al_str(al_cdr(Fr)) ++ ")");
        false -> case ((Nn > 0) andalso (not (al_nth(1, Fent) =:= Nn))) of
            true -> ("csp-v1 N " ++ al_str(Nn) ++ " differs from the entry's counted slots " ++ al_str(al_nth(1, Fent)));
            false -> case is_list(Cm) of
                true -> Cm;
                false -> case is_list(Sm) of
                    true -> Sm;
                    false -> case (Af =:= nil orelse Af =:= []) of
                        true -> xav_a64_csp_check_full(Prep, nil, V, Cm, Sm, nil, al_cdr(al_nth(4, Sec)), Nn, Fent);
                        false -> {values, E1, B} = xav_a64_csp_imap_check(Es, Af, V),
                        case (not (E1 =:= nil orelse E1 =:= [])) of
                            true -> E1;
                            false -> xav_a64_csp_check_full(Prep, Af, V, Cm, Sm, B, al_cdr(al_nth(4, Sec)), Nn, Fent)
                        end
                    end
                end
            end
        end
    end.

%% Call inventory, eligibility, def anchors and the site and token checks of an entry (`af` nil: AIR-free). Every
%% AIR-bearing function takes the full binding (no binding-free fallback): an imap, call or def record the machine code
%% does not match is a rejection.
% local
% -spec xav_a64_csp_check_full(list(), any(), list(), map(), map(), any(), list(), integer(), list()) -> string() | nil.
xav_a64_csp_check_full(Prep, Af, V, Cm, Sm, B, Ds, Nn, Fent) ->
    N = al_len(V),
    Ov = case (is_tuple(B) andalso element(1, B) =:= al_vec) of
        true -> al_at(B, 0);
        false -> al_apply(vec, xav_a64_csp_nils(N, nil))
    end,
    {values, E2, Bound} = xav_a64_csp_calls_loop(Prep, Af, V, 0, N, Cm, Ov, 0, #{}),
    Sp = xav_a64_csp_spans(V, 0, N, nil, nil, nil, nil),
    E2m = case ((E2 =:= nil orelse E2 =:= []) andalso (is_tuple(Af) andalso element(1, Af) =:= al_vec)) of
        true -> xav_a64_csp_missing_calls(Prep, Af, V, al_at(B, 1), al_at(B, 2), Bound, 0);
        false -> nil
    end,
    case (not (E2 =:= nil orelse E2 =:= [])) of
        true -> E2;
        false -> case (not (E2m =:= nil orelse E2m =:= [])) of
            true -> E2m;
            false -> case ((is_tuple(Af) andalso element(1, Af) =:= al_vec) andalso
                al_truthy(xav_a64_csp_elig_err(Prep, Af, Cm, Sm, Bound, Ov))) of
                true -> xav_a64_csp_elig_err(Prep, Af, Cm, Sm, Bound, Ov);
                false -> case al_truthy(xav_a64_csp_sites_loop(V, Sp, 0, N, Nn, Sm, 0, Cm, xav_a64_csp_ordinary(Prep, Af, Cm))) of
                    true -> xav_a64_csp_sites_loop(V, Sp, 0, N, Nn, Sm, 0, Cm, xav_a64_csp_ordinary(Prep, Af, Cm));
                    false -> case (Af =:= nil orelse Af =:= []) of
                        true -> xav_a64_csp_tokens(Prep, nil, V, Cm, Sm, nil, #{}, #{}, Nn, Fent, Sp, #{});
                        false -> {values, E3, Dm, Al} = xav_a64_csp_defs_check(Af, V, Ov, Bound, Sp, Ds, al_at(B, 1), Cm),
                        case (not (E3 =:= nil orelse E3 =:= [])) of
                            true -> E3;
                            false -> xav_a64_csp_tokens(Prep, Af, V, Cm, Sm, B, Bound, Dm, Nn, Fent, Sp, Al)
                        end
                    end
                end
            end
        end
    end.

%% Map `j -> raw roots` over the safepoint calls of `cm` with an AIR owner in `ov`: the identity-class roots (`eqv`)
%% whose members live across the owner's instruction are all raw (an `l.val.bits` copy of a `val`, no `val` member) or
%% whose class is pointer-free anywhere (a `b1` or a fixnum, mapped to `b1` in the GC names `gcs`): the call leaves
%% their words alone (xav-a64-csp-stale).
% local
% -spec xav_a64_csp_raw_roots(list(), map(), list(), map(), map()) -> map().
xav_a64_csp_raw_roots(Af, Cm, Ov, Eqv, Gcs) ->
    Li = xav_a64_csp_live_in(Af),
    Pf = al_map_fold(fun(A, Nm, Ty) -> case al_truthy(member(al_map_get_or(Gcs, xav_a64_csp_root(Eqv, Nm, 16), nil), [b1, tag0])) of
        true -> al_put(A, Nm, true);
        false -> A
    end end, #{}, al_at(Af, 3)),
    al_map_fold(fun(M, J, R) -> Ow = case ((J >= 0) andalso (J < al_len(Ov))) of
        true -> al_at(Ov, J);
        false -> nil
    end,
    case ((is_tuple(Ow) andalso element(1, Ow) =:= al_vec) andalso (al_nth(2, R) =:= 1)) of
        true ->
            Ty_1 = xav_list_fold(
                fun(T1, Nm_1) -> Rt = xav_a64_csp_root(Eqv, Nm_1, 16),
                    case (al_map_get_or(T1, Rt, "") =:= "val") of
                        true -> T1;
                        false -> al_put(T1, Rt, al_map_get_or(al_at(Af, 3), Nm_1, "val"))
                    end end,
                #{},
                xav_a64_csp_live_across(Af, Li, al_at(Ow, 0), al_at(Ow, 1))
            ),
            al_put(M, J, al_map_fold(fun(A_1, Rt_1, T2) -> case ((T2 =:= "val") andalso (not al_truthy(member(al_map_get_or(Gcs, Rt_1, nil), [b1, tag0])))) of
        true -> A_1;
        false -> al_put(A_1, Rt_1, true)
    end end, Pf, Ty_1));
        false -> M
    end end, #{}, Cm).

%% The token abstract interpretation and its check pass (A-CSP-2..6) for one entry.
% local
% -spec xav_a64_csp_tokens(list(), any(), list(), map(), map(), any(), map(), map(), integer(), list(), list(), map()) -> string() | nil.
xav_a64_csp_tokens(Prep, Af, V, Cm, Sm, B, Bound, Dm, Nn, Fent, Sp, Al) ->
    N = al_len(V),
    Ov = case (is_tuple(B) andalso element(1, B) =:= al_vec) of
        true -> al_at(B, 0);
        false -> al_apply(vec, xav_a64_csp_nils(N, nil))
    end,
    Cfg = xav_a64_csp_cfg(
        V,
        case (xav_list_len(Fent) >= 6) of
            true -> al_nth(5, Fent);
            false -> nil
        end
    ),
    Nb = al_len(al_at(Cfg, 0)),
    Facts = al_map_fold(fun(M, J, R) -> al_put(M, J, xav_a64_csp_call_fact(Af, R)) end, #{}, Cm),
    Eqv = xav_a64_csp_eqv(Af, Al),
    Gcs = xav_a64_csp_gc_names(Eqv, Af),
    Cdm0 = xav_a64_csp_canon_defs(
        case maps:is_key(-2, Dm) of
            true -> maps:remove(-2, Dm);
            false -> Dm
        end,
        Eqv
    ),
    Cdm = case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
        true -> xav_a64_csp_dup_val_defs(Af, V, Ov, Eqv, Cdm0, 0, N);
        false -> Cdm0
    end,
    Cx0 = al_vec([
        Cdm,
        Facts,
        case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
            true -> al_at(Af, 3);
            false -> nil
        end,
        Nn,
        #{},
        case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
            true -> xav_a64_csp_raw_roots(Af, Cm, Ov, Eqv, Gcs);
            false -> #{}
        end,
        Gcs
    ]),
    Li = case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
        true -> xav_a64_csp_live_in(Af);
        false -> nil
    end,
    Ax = al_vec([
        Af,
        case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
            true -> xav_a64_csp_param_ren(al_at(Af, 4), 0, 0, nil, Eqv);
            false -> nil
        end,
        Ov,
        Eqv,
        case (is_tuple(B) andalso element(1, B) =:= al_vec) of
            true -> al_at(B, 1);
            false -> #{}
        end,
        V,
        al_map_get_or(Dm, -2, #{}),
        case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
            true -> xav_a64_csp_param_tc(al_at(Af, 4), 0, 0, 0, nil, Eqv);
            false -> nil
        end,
        Gcs,
        case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
            true -> xav_a64_csp_consts(Af);
            false -> #{}
        end,
        Li
    ]),
    Bstart = case (is_tuple(B) andalso element(1, B) =:= al_vec) of
        true -> xav_a64_csp_dup_starts(Ov, 1, N, xav_a64_csp_bstarts(Af, al_at(B, 1)));
        false -> #{}
    end,
    Fx0 = xav_a64_csp_fix(V, Cfg, Cx0, Ax, Bstart, [0], #{}, #{}, xav_a64_csp_fix_sweeps()),
    Sg = case (is_tuple(Fx0) andalso element(1, Fx0) =:= al_vec) of
        true -> xav_a64_csp_move_names(V, Cfg, al_at(Fx0, 0), Cx0, Ax, Bstart);
        false -> #{}
    end,
    Cx = case (al_len(Sg) =:= 0) of
        true -> Cx0;
        false -> al_put(Cx0, 4, Sg)
    end,
    Fx = case (al_len(Sg) =:= 0) of
        true -> Fx0;
        false -> xav_a64_csp_fix(V, Cfg, Cx, Ax, Bstart, [0], #{}, #{}, xav_a64_csp_fix_sweeps())
    end,
    Sites = case (is_tuple(Fx) andalso element(1, Fx) =:= al_vec) of
        true ->
            al_map_fold(fun(Acc, J_1, R_1) -> Ow = al_at(Ov, J_1),
    case ((is_tuple(Ow) andalso element(1, Ow) =:= al_vec) andalso (al_nth(2, R_1) =:= 1)) of
        true ->
            al_cons([
    J_1,
    al_at(Ow, 0),
    al_at(Ow, 1),
    xav_a64_csp_held_names(xav_a64_csp_state_at(V, Cfg, al_at(Fx, 0), Cx, Ax, Bstart, J_1))
], Acc);
        false -> Acc
    end end, nil, Cm);
        false -> nil
    end,
    Watch = case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
        true -> xav_a64_csp_watches(Af, Li, al_at(B, 1), al_at(B, 2), Sites, #{}, Eqv, V, al_at(Ax, 9), Gcs);
        false -> #{}
    end,
    K = al_vec([Nn, xav_a64_csp_pro_map(V, 0, N, nil, -1, -1), V, Cx, Watch]),
    case (not (is_tuple(Fx) andalso element(1, Fx) =:= al_vec)) of
        true -> "the token fixpoint does not converge";
        false ->
            xav_a64_csp_check_blks(
                V,
                Cfg,
                al_at(Fx, 0),
                Cx,
                Ax,
                Bstart,
                al_vec([
                    Nn,
                    al_at(K, 1),
                    V,
                    al_at(Cx, 2),
                    Watch,
                    case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
                        true -> al_at(Ax, 8);
                        false -> #{}
                    end,
                    al_at(Ax, 6),
                    case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
                        true ->
                            xav_list_fold(
                                fun(M_1, P) -> al_put(M_1, xav_a64_csp_root(Eqv, al_car(P), 16), true) end,
                                #{},
                                al_at(Af, 4)
                            );
                        false -> #{}
                    end
                ]),
                0,
                Nb
            )
    end.

%% Fresh-word names `J -> ((fresh . token) ...)` from the def anchors on register moves and frame reloads (first
%% fixpoint `ins`): the fresh word `(i . n)` an anchored copy copies is the anchored value's word wherever it flows (its instruction `J = n / 64`
%% computes it), so the second fixpoint names it where `J` writes it (xav-a64-csp-step).
% local
% -spec xav_a64_csp_move_names(list(), list(), list(), list(), list(), map()) -> map().
xav_a64_csp_move_names(V, Cfg, Ins, Cx, Ax, Bstart) ->
    al_map_fold(fun(M, J, Ws) -> Op = al_car(al_at(V, J)),
    St = case al_truthy(member(Op, ['mov-rr', 'fmov-dd', 'fmov-xd', 'fmov-dx', 'ldur-x', 'ldr-x', 'ldur-d', 'ldr-d'])) of
        true -> xav_a64_csp_state_at(V, Cfg, Ins, Cx, Ax, Bstart, J);
        false -> nil
    end,
    T0 = case (St =:= nil orelse St =:= []) of
        true -> nil;
        false ->
            xav_a64_csp_copy_src(
                St,
                al_at(V, J),
                case (is_list(Ws) andalso Ws =/= []) of
                    true -> al_car(al_cdr(al_car(Ws)));
                    false -> -1
                end
            )
    end,
    case ((is_list(T0) andalso T0 =/= []) andalso
        (al_car(T0) =:= i) andalso
        (is_list(Ws) andalso Ws =/= [])) of
        true ->
            Jj = (al_cdr(T0) bsr 6),
            al_put(M, Jj, al_cons(al_cons(T0, al_car(al_car(Ws))), al_map_get_or(M, Jj, nil)));
        false -> M
    end end, #{}, al_at(Cx, 0)).

%% The state just before instruction `j` (its block's fixpoint in-state run up to `j`), or nil when unreached.
% local
% -spec xav_a64_csp_state_at(list(), list(), list(), list(), list(), map(), integer()) -> any().
xav_a64_csp_state_at(V, Cfg, Ins, Cx, Ax, Bstart, J) ->
    B = al_at(al_at(Cfg, 2), J),
    S0 = case (B =:= nil orelse B =:= []) of
        true -> nil;
        false -> al_at(Ins, B)
    end,
    case (S0 =:= nil orelse S0 =:= []) of
        true -> nil;
        false -> xav_a64_csp_run_blk(V, al_at(al_at(Cfg, 0), B), J, S0, Cx, Ax, Bstart, al_at(al_at(Cfg, 0), B))
    end.

%% GC-safe value names of xav-a64-csp-gc-safe-p: the `val` identity-class roots (xav-a64-csp-val-roots), every `b1`
%% value (0, or 1: a tag-1 word into page 0, outside every heap; mapped to `b1`) and the root of every class holding an
%% `l.fix.word` of a tag-0 word or a value declared a fixnum (xav-a64-csp-fix-names): no heap pointer, mapped to `b1`
%% too (xav-a64-csp-fxk-p).
% local
% -spec xav_a64_csp_gc_names(map(), any()) -> map().
xav_a64_csp_gc_names(Eqv, Af) ->
    case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
        true ->
            xav_a64_csp_tag0_prop(
                Af,
                Eqv,
                xav_a64_csp_entry_fix_names(
                    Af,
                    Eqv,
                    0,
                    16,
                    xav_list_fold(
                        fun(M, B) -> xav_list_fold(
                                fun(M2, Pi) -> case (al_pairp(al_nth(0, Pi)) andalso
                                        al_pairp(al_car(al_nth(0, Pi))) andalso
                                        (((al_nth(1, Pi) =:= "l.fix.word") andalso
                                                al_truthy(xav_air_clauses_has_attr_p(al_nth(3, Pi), "tag0"))) orelse
                                            al_truthy(xav_a64_csp_air_tag0_p(Pi)))) of
                                        true -> al_put(M2, xav_a64_csp_root(Eqv, al_car(al_car(al_nth(0, Pi))), 16), tag0);
                                        false -> M2
                                    end end,
                                M,
                                al_at(B, 3)
                            ) end,
                        al_map_fold(fun(M_1, Nm, X) -> al_put(M_1, xav_a64_csp_root(Eqv, Nm, 16), tag0) end, al_map_fold(fun(M_2, Nm_1, Ty) -> case (Ty =:= "b1") of
                                true -> al_put(M_2, Nm_1, b1);
                                false -> M_2
                            end end, xav_a64_csp_val_roots(Eqv, al_at(Af, 3)), al_at(Af, 3)), al_at(Af, 11)),
                        al_at(Af, 1)
                    )
                ),
                3
            );
        false -> #{}
    end.

%% Token names a GC slot may hold: the identity-class root (xav-a64-csp-eqv) of every `val`-typed value (an
%% `l.fix.word` of a tag-0 word or a re-typing copy reuses its operand's bits).
% local
% -spec xav_a64_csp_val_roots(map(), any()) -> map().
xav_a64_csp_val_roots(Eqv, Vt) ->
    case is_map(Vt) of
        true ->
            al_map_fold(fun(M, Nm, Ty) -> case (Ty =:= "val") of
        true -> al_put(M, xav_a64_csp_root(Eqv, Nm, 16), true);
        false -> M
    end end, #{}, Vt);
        false -> #{}
    end.

%% Identity classes of `af`: every destination of a one-operand identity instruction (xav-a64-csp-copy-op-p, or
%% `l.fix.word` of a tag-0 word) maps to its operand, extended with the producer's copy bindings `al`; a value's
%% class root (xav-a64-csp-root) names its token.
% local
% -spec xav_a64_csp_eqv(any(), map()) -> map().
xav_a64_csp_eqv(Af, Al) ->
    case (not (is_tuple(Af) andalso element(1, Af) =:= al_vec)) of
        true -> Al;
        false ->
            xav_list_fold(
                fun(M, B) -> xav_list_fold(
                        fun(M2, Pi) -> Vs = xav_a64_csp_uses(Pi, nil),
                            case (al_pairp(al_nth(0, Pi)) andalso
                                al_null(al_cdr(al_nth(0, Pi))) andalso
                                (xav_list_len(Vs) =:= 1) andalso
                                (al_truthy(xav_a64_csp_copy_op_p(al_nth(1, Pi))) orelse
                                    ((al_nth(1, Pi) =:= "l.fix.word") andalso
                                        al_truthy(xav_air_clauses_has_attr_p(al_nth(3, Pi), "tag0"))))) of
                                true -> al_put(M2, al_car(al_car(al_nth(0, Pi))), al_car(Vs));
                                false -> M2
                            end end,
                        M,
                        al_at(B, 3)
                    ) end,
                Al,
                al_at(Af, 1)
            )
    end.

%% Def map `dm` (`j -> ((name slot strong-p) ...)`) as the token writes `j -> ((token slot . root-p) ...)`: `(v . ROOT)` for an
%% anchor inside its instruction's own range, the weak `(w . ROOT)` for one in a neighbour its lowering merged into (a
%% weak token proves availability but carries no type), ROOT the name's identity-class root.
% local
% -spec xav_a64_csp_canon_defs(map(), map()) -> map().
xav_a64_csp_canon_defs(Dm, Eqv) ->
    al_map_fold(fun(M, J, Ws) -> al_put(M, J, xav_list_fold(
    fun(A, W) -> al_cons([al_cons(case al_truthy(al_nth(2, W)) of
        true -> v;
        false -> w
    end, xav_a64_csp_root(Eqv, al_nth(0, W), 16)) | al_cons(al_nth(1, W), (xav_a64_csp_root(Eqv, al_nth(0, W), 16) =:= al_nth(0, W)))], A) end,
    nil,
    Ws
)) end, #{}, Dm).

%% True when anchor index `j` lies inside the own hot range of the AIR position `ds` = `(bid idx pos)` and the next
%% position of the block has code of its own (an empty next range means a two-instruction fusion whose code, owned by
%% this position, computes the next instruction's result: the binding is then weak).
% local
% -spec xav_a64_csp_in_own_p(map(), list(), integer()) -> boolean().
xav_a64_csp_in_own_p(Hm, Ds, J) ->
    H = al_map_get_or(Hm, xav_a64_csp_pk(al_nth(0, Ds), al_nth(1, Ds)), nil),
    H2 = al_map_get_or(Hm, xav_a64_csp_pk(al_nth(0, Ds), al_wrap((al_nth(1, Ds) + 1))), nil),
    ((is_list(H) andalso H =/= []) andalso
        (J >= al_nth(0, H)) andalso
        (J < al_nth(1, H)) andalso
        (not ((is_list(H2) andalso H2 =/= []) andalso (al_nth(0, H2) =:= al_nth(1, H2))))).

%% True when some value of the live set `live` has `nm` as its alias root.
% local
% -spec xav_a64_csp_live_root_p(map(), map(), string()) -> boolean().
xav_a64_csp_live_root_p(Live, Al, Nm) ->
    al_map_fold(fun(Acc, K, X) -> case Acc of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (xav_a64_csp_root(Al, K, 16) =:= Nm)
    end end, nil, Live).

%% `(g f sp-p)` call fact of call record `r`: result registers kept fresh (one GPR and one FP result for a single-result
%% AIR call, all eight of each otherwise) and whether the call is a safepoint.
% local
% -spec xav_a64_csp_call_fact(any(), list()) -> list().
xav_a64_csp_call_fact(Af, R) ->
    O = al_nth(1, R),
    case ((is_tuple(Af) andalso element(1, Af) =:= al_vec) andalso (xav_a64_csp_head(O) =:= "air")) of
        true ->
            Pi = xav_a64_csp_air_ins(Af, al_nth(1, O), al_nth(2, O)),
            case ((is_list(Pi) andalso Pi =/= []) andalso (xav_list_len(al_nth(0, Pi)) =< 1)) of
                true -> [1, 1, (al_nth(2, R) =:= 1)];
                false -> [8, 8, (al_nth(2, R) =:= 1)]
            end;
        false -> [8, 8, (al_nth(2, R) =:= 1)]
    end.

%% Root of value name `nm` through the alias map `al` (at most 16 steps).
% local
% -spec xav_a64_csp_root(map(), string(), integer()) -> string().
xav_a64_csp_root(Al, Nm, K) ->
    case ((K =< 0) orelse (not maps:is_key(Nm, Al))) of
        true -> Nm;
        false -> xav_a64_csp_root(Al, maps:get(Nm, Al, nil), al_wrap((K - 1)))
    end.

%% `m` with the start of every duplicate run of the owners ov[j, n) (an instruction owned by a `dup` range whose
%% predecessor is no duplicate of the same block) mapped to its block: control entering the copy enters that block (its
%% edge renames apply there, a pass placed the copy after other code without a label).
% local
% -spec xav_a64_csp_dup_starts(list(), integer(), integer(), map()) -> map().
xav_a64_csp_dup_starts(Ov, J, N, M) ->
    case (J >= N) of
        true -> M;
        false ->
            O = al_at(Ov, J),
            P = al_at(Ov, al_wrap((J - 1))),
            xav_a64_csp_dup_starts(
                Ov,
                al_wrap((J + 1)),
                N,
                case ((is_tuple(O) andalso element(1, O) =:= al_vec) andalso
                    (al_at(O, 2) =:= "dup") andalso
                    (not ((is_tuple(P) andalso element(1, P) =:= al_vec) andalso
                        (al_at(P, 2) =:= "dup") andalso
                        (al_at(P, 0) =:= al_at(O, 0)))) andalso
                    (not maps:is_key(J, M))) of
                    true -> al_put(M, J, al_at(O, 0));
                    false -> M
                end
            )
    end.

%% Map `index -> bid` of the start of every AIR block whose hot ranges hold code (the rename points of the token pass).
% local
% -spec xav_a64_csp_bstarts(list(), map()) -> map().
xav_a64_csp_bstarts(Af, Hm) ->
    xav_list_fold(
        fun(M, B) -> Bid = al_at(B, 0),
            H0 = al_map_get_or(Hm, xav_a64_csp_pk(Bid, 0), nil),
            Ht = al_map_get_or(Hm, xav_a64_csp_pk(Bid, al_len(al_at(B, 6))), nil),
            case ((is_list(H0) andalso H0 =/= []) andalso
                (is_list(Ht) andalso Ht =/= []) andalso
                (al_nth(0, H0) < al_nth(1, Ht)) andalso
                (not maps:is_key(al_nth(0, H0), M))) of
                true -> al_put(M, al_nth(0, H0), Bid);
                false -> M
            end end,
        #{},
        al_at(Af, 1)
    ).

%% Check one verified AArch64 MIR entry `fent` (instruction vector `imap`, liveness CFG `cfg` or nil) against the cold
%% safepoint rules under the prepared dump module `lmod` (xav-a64-csp-prep): (values ok msg). A `-v2` dump rejects an
%% entry without its 7th evidence element before this shard runs, and a `-v1` dump reaches it only with `--legacy-dump`.
% -spec xav_a64_csp_check(list(), any(), any(), any()) -> {boolean(), string()}.
xav_a64_csp_check(Fent, Imap, Cfg, Lmod) ->
    case (not (xav_list_len(Fent) =:= 7)) of
        true -> {values, true, "OK"};
        false ->
            Prep = case ((is_tuple(Lmod) andalso element(1, Lmod) =:= al_vec) andalso
                (al_len(Lmod) > 1) andalso
                (al_at(Lmod, 0) =:= 'csp-prep')) of
                true -> Lmod;
                false -> xav_a64_csp_prep(Lmod, nil, nil)
            end,
            Ev = al_nth(6, Fent),
            case (al_truthy(al_at(Prep, 4)) andalso
                (is_list(Ev) andalso Ev =/= []) andalso
                (xav_list_len(Ev) >= 3) andalso
                (xav_a64_csp_find_sec(al_cdr(al_cdr(Ev)), nil) =:= "evidence lacks its (csp-v1 ...) section")) of
                true -> {values, true, "OK"};
                false ->
                    Err = xav_a64_csp_check_ev(
                        Prep,
                        Fent,
                        Ev,
                        case (is_tuple(Imap) andalso element(1, Imap) =:= al_vec) of
                            true -> Imap;
                            false -> al_apply(vec, al_nth(4, Fent))
                        end
                    ),
                    case (Err =:= nil orelse Err =:= []) of
                        true -> {values, true, "OK"};
                        false -> {values, nil, (al_str(al_nth(0, Fent)) ++ ": [A-CSP] " ++ Err)}
                    end
            end
    end.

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_map_fold(Fn, Init, M) when is_function(Fn, 3), is_map(M) ->
    maps:fold(fun(K, V, Acc) -> Fn(Acc, K, V) end, Init, M);
al_map_fold(_, _, _) -> erlang:error(badarg).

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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

al_vecp({al_vec, _}) -> true;
al_vecp(_) -> false.

