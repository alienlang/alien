% [Alien pure view (erlang) | 131 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_a64_csp_origin/3]).

%% Key of AIR position `(bid, idx)`.
% local
% -spec xav_a64_csp_pk(integer(), integer()) -> integer().
xav_a64_csp_pk(Bid, Idx) ->
    al_wrap((al_wrap((al_wrap((Bid + 1)) * 65536)) + al_wrap((Idx + 1)))).

%% True when `call.clo` instruction `pi` (val-ty `vt`) takes the two-path lowering of xa-be-a64-emit-call-clo-ex: at
%% most 8 arguments after the closure, at most one destination and only GPR arguments.
% local
% -spec xav_a64_csp_clo_two_p(list(), map()) -> boolean().
xav_a64_csp_clo_two_p(Pi, Vt) ->
    Args = case al_pairp(al_nth(2, Pi)) of
        true -> al_cdr(al_nth(2, Pi));
        false -> nil
    end,
    case (xav_list_len(Args) =< 8) of
        true ->
            case (xav_list_len(al_nth(0, Pi)) =< 1) of
                true ->
                    xav_list_fold(
                        fun(Ok, A) -> case al_truthy(Ok) of
                                true ->
                                    begin
                                        Ty = case is_atom(A) of
                                            true -> al_map_get_or(Vt, al_str(A), "val");
                                            false -> "val"
                                        end,
                                        (not al_truthy(member(Ty, ["f64", "f32", "vec"])))
                                    end;
                                false -> nil
                            end end,
                        true,
                        Args
                    );
                false -> nil
            end;
        false -> nil
    end.

%% Expected hot path of AIR instruction `pi`: "fast" for a two-path `call.clo`, else "main".
% local
% -spec xav_a64_csp_hot_path(any(), map()) -> string().
xav_a64_csp_hot_path(Pi, Vt) ->
    case ((is_list(Pi) andalso Pi =/= []) andalso
        (al_nth(1, Pi) =:= "call.clo") andalso
        al_truthy(xav_a64_csp_clo_two_p(Pi, Vt))) of
        true -> "fast";
        false -> "main"
    end.

%% Total number of AIR positions (instructions and terminators) of `af`.
% local
% -spec xav_a64_csp_npos(list()) -> integer().
xav_a64_csp_npos(Af) ->
    xav_list_fold(
        fun(Acc, B) -> al_wrap((Acc + al_wrap((al_len(al_at(B, 6)) + 1)))) end,
        0,
        al_at(Af, 1)
    ).

%% Walk of A-CSP-0 over the imap entries `es` in order: `(values err S0 hot-map cold-map)`. The ranges are contiguous from
%% the first start to `n` (hot, cold and duplicate ranges may interleave: a pass can place out-of-line code between hot
%% blocks or copy a block's code elsewhere); each AIR position has one hot range on its lowering's hot path, each
%% block's hot ranges come in instruction order from 0 to its terminator as one group among the hot ranges, each cold
%% range has an owner with a hot range (or the prologue, `(-1 -1)`), at most one per owner, on `slow` exactly for a
%% two-path `call.clo`, and any number of duplicate ranges may name a hot position (xav-a64-csp-dup-ent-err; `dg` maps
%% `(bid . K)` to the next position of copy `K`). `cur` is
%% `(bid . next-idx)` of the open hot block, `seen` the finished blocks; the duplicate ranges are kept in the cold map
%% under xav-a64-csp-dup-key.
% local
% -spec xav_a64_csp_imap_walk(list(), list(), integer(), any(), map(), integer(), integer(), map(), map(), integer(), map()) -> {string() | nil, integer(), map(), map()}.
xav_a64_csp_imap_walk(Es, Af, N, Cur, Seen, S0, Pe, Hm, Cm, K, Dg) ->
    case (Es =:= nil orelse Es =:= []) of
        true ->
            case (not (Pe =:= N)) of
                true -> {values, "imap ranges do not reach the end of the function", S0, Hm, Cm};
                false -> case (not (K =:= xav_a64_csp_npos(Af))) of
                    true -> {values, "imap does not hold one hot range per AIR instruction", S0, Hm, Cm};
                    false -> case ((is_list(Cur) andalso Cur =/= []) andalso
                        (not (al_cdr(Cur) =:= al_wrap((al_len(al_at(al_at(al_at(Af, 10), al_car(Cur)), 6)) + 1))))) of
                        true -> {values, ("imap block " ++ al_str(al_car(Cur)) ++ " ends before its terminator"), S0, Hm, Cm};
                        false -> xav_a64_csp_cold_owners_err(Af, Hm, Cm, S0)
                    end
                end
            end;
        false ->
            E = al_car(Es),
            Path = xav_a64_csp_path(al_nth(2, E)),
            Cold = ((Path =:= "slow") orelse (Path =:= "rt-cold")),
            Dup = (Path =:= "dup"),
            Pro = (Path =:= "pro"),
            Err = case (not ((al_nth(3, E) =< al_nth(4, E)) andalso (al_nth(4, E) =< N))) of
                true -> ("imap range out of order: " ++ al_str(E));
                false -> case ((Pe >= 0) andalso (not (al_nth(3, E) =:= Pe))) of
                    true -> ("imap ranges leave a gap or overlap at " ++ al_str(E));
                    false -> case al_truthy(Cold) of
                        true -> xav_a64_csp_cold_ent_err(Af, E, Cm);
                        false -> case al_truthy(Dup) of
                            true -> xav_a64_csp_dup_ent_err(Af, E, Dg);
                            false -> case al_truthy(Pro) of
                                true -> case ((al_nth(0, E) =:= -1) andalso (al_nth(1, E) =:= -1) andalso (al_nth(3, E) < al_nth(4, E))) of
                                    true -> nil;
                                    false -> ("malformed imap prologue range: " ++ al_str(E))
                                end;
                                false -> xav_a64_csp_hot_ent_err(Af, E, Cur, Seen)
                            end
                        end
                    end
                end
            end,
            case (not (Err =:= nil orelse Err =:= [])) of
                true -> {values, Err, S0, Hm, Cm};
                false -> case al_truthy(Pro) of
                    true -> xav_a64_csp_imap_walk(
                        al_cdr(Es),
                        Af,
                        N,
                        Cur,
                        Seen,
                        case (S0 < 0) of
                            true -> al_nth(3, E);
                            false -> S0
                        end,
                        al_nth(4, E),
                        Hm,
                        al_put(Cm, al_wrap((-1099511627776 - al_nth(3, E))), [al_nth(3, E), al_nth(4, E)]),
                        K,
                        Dg
                    );
                    false -> case al_truthy(Cold) of
                        true -> xav_a64_csp_imap_walk(
                            al_cdr(Es),
                            Af,
                            N,
                            Cur,
                            Seen,
                            case (S0 < 0) of
                                true -> al_nth(3, E);
                                false -> S0
                            end,
                            al_nth(4, E),
                            Hm,
                            begin
                                Ck = case ((al_nth(0, E) =:= -1) andalso (al_nth(1, E) =:= -1)) of
                                    true -> al_wrap((-2199023255552 - al_nth(3, E)));
                                    false -> xav_a64_csp_pk(al_nth(0, E), al_nth(1, E))
                                end,
                                al_put(Cm, Ck, [al_nth(3, E), al_nth(4, E), al_nth(2, E)])
                            end,
                            K,
                            Dg
                        );
                        false -> case al_truthy(Dup) of
                            true -> xav_a64_csp_imap_walk(
                                al_cdr(Es),
                                Af,
                                N,
                                Cur,
                                Seen,
                                case (S0 < 0) of
                                    true -> al_nth(3, E);
                                    false -> S0
                                end,
                                al_nth(4, E),
                                Hm,
                                begin
                                    Dk = xav_a64_csp_dup_key(al_nth(0, E), al_nth(1, E)),
                                    al_put(Cm, Dk, al_cons([al_nth(3, E), al_nth(4, E), al_nth(1, al_nth(2, E))], al_map_get_or(Cm, Dk, nil)))
                                end,
                                K,
                                al_put(Dg, al_cons(al_nth(0, E), al_nth(1, al_nth(2, E))), al_wrap((al_nth(1, E) + 1)))
                            );
                            false -> Newb = ((Cur =:= nil orelse Cur =:= []) orelse (not (al_car(Cur) =:= al_nth(0, E)))),
                            xav_a64_csp_imap_walk(
                                al_cdr(Es),
                                Af,
                                N,
                                al_cons(al_nth(0, E), al_wrap((al_nth(1, E) + 1))),
                                case (al_truthy(Newb) andalso (is_list(Cur) andalso Cur =/= [])) of
                                    true -> al_put(Seen, al_car(Cur), true);
                                    false -> Seen
                                end,
                                case (S0 < 0) of
                                    true -> al_nth(3, E);
                                    false -> S0
                                end,
                                al_nth(4, E),
                                al_put(Hm, xav_a64_csp_pk(al_nth(0, E), al_nth(1, E)), [al_nth(3, E), al_nth(4, E), al_nth(2, E)]),
                                Cm,
                                al_wrap((K + 1)),
                                Dg
                            )
                        end
                    end
                end
            end
    end.

%% Cold-map key of the duplicate ranges `((s e K) ...)` of AIR position `(bid, idx)` (negative: no cold range key).
% local
% -spec xav_a64_csp_dup_key(integer(), integer()) -> integer().
xav_a64_csp_dup_key(Bid, Idx) ->
    al_wrap((-1 - xav_a64_csp_pk(Bid, Idx))).

%% Diagnostic for the duplicate imap entry `e` = `(bid idx (dup K) s e)`, or nil: an AIR position on the lowering's
%% `main` hot path (no two-path `call.clo`). A duplicate carries no call (xav-a64-csp-dup-call-err) and no def anchor
%% (its owner path `dup` matches none), so its code only moves and computes words; the edges leaving it rename like its
%% position's (xav-a64-csp-edge-ren).
% local
% -spec xav_a64_csp_dup_ent_err(list(), list(), map()) -> string() | nil.
xav_a64_csp_dup_ent_err(Af, E, Dg) ->
    Pi = xav_a64_csp_air_ins(Af, al_nth(0, E), al_nth(1, E)),
    case (Pi =:= nil orelse Pi =:= []) of
        true -> ("imap names no AIR instruction: " ++ al_str(E));
        false -> case (not (xav_a64_csp_hot_path(Pi, al_at(Af, 3)) =:= "main")) of
            true -> ("imap duplicate of a two-path instruction: " ++ al_str(E));
            false -> nil
        end
    end.

%% Diagnostic for the hot imap entry `e` under the open block `cur` and the finished blocks `seen`, or nil.
% local
% -spec xav_a64_csp_hot_ent_err(list(), list(), any(), map()) -> string() | nil.
xav_a64_csp_hot_ent_err(Af, E, Cur, Seen) ->
    Bid = al_nth(0, E),
    Idx = al_nth(1, E),
    Pi = xav_a64_csp_air_ins(Af, Bid, Idx),
    Newb = ((Cur =:= nil orelse Cur =:= []) orelse (not (al_car(Cur) =:= Bid))),
    case (Pi =:= nil orelse Pi =:= []) of
        true -> ("imap names no AIR instruction: " ++ al_str(E));
        false -> case (not (xav_a64_csp_path(al_nth(2, E)) =:= xav_a64_csp_hot_path(Pi, al_at(Af, 3)))) of
            true -> ("imap hot path of " ++ al_str(E) ++ " is not the lowering path of " ++ al_nth(1, Pi));
            false -> case (al_truthy(Newb) andalso
                (is_list(Cur) andalso Cur =/= []) andalso
                (not (al_cdr(Cur) =:= al_wrap((al_len(al_at(al_at(al_at(Af, 10), al_car(Cur)), 6)) + 1))))) of
                true -> ("imap block " ++ al_str(al_car(Cur)) ++ " ends before its terminator");
                false -> case (al_truthy(Newb) andalso maps:is_key(Bid, Seen)) of
                    true -> ("imap block " ++ al_str(Bid) ++ " is not contiguous");
                    false -> case (not (Idx =:= case al_truthy(Newb) of
                        true -> 0;
                        false -> al_cdr(Cur)
                    end)) of
                        true -> ("imap ranges of block " ++ al_str(Bid) ++ " are not in AIR order at " ++ al_str(E));
                        false -> nil
                    end
                end
            end
        end
    end.

%% Diagnostic for the cold imap entry `e` (cold ranges so far `cm`), or nil: a non-empty range, at most one per owner, on
%% the `slow` path exactly for a two-path `call.clo`.
% local
% -spec xav_a64_csp_cold_ent_err(list(), list(), map()) -> string() | nil.
xav_a64_csp_cold_ent_err(Af, E, Cm) ->
    Pi = xav_a64_csp_air_ins(Af, al_nth(0, E), al_nth(1, E)),
    Two = case (is_list(Pi) andalso Pi =/= []) of
        true ->
            case (al_nth(1, Pi) =:= "call.clo") of
                true ->
                    xav_a64_csp_clo_two_p(Pi, al_at(Af, 3));
                false -> nil
            end;
        false -> nil
    end,
    case (not (al_nth(3, E) < al_nth(4, E))) of
        true -> ("imap cold range is empty: " ++ al_str(E));
        false -> case ((not ((al_nth(0, E) =:= -1) andalso (al_nth(1, E) =:= -1))) andalso
            maps:is_key(xav_a64_csp_pk(al_nth(0, E), al_nth(1, E)), Cm)) of
            true -> ("imap owner has two cold ranges: " ++ al_str(E));
            false -> case (not ((xav_a64_csp_path(al_nth(2, E)) =:= "slow") =:= Two)) of
                true -> ("imap cold path of " ++ al_str(E) ++ " does not match its lowering");
                false -> nil
            end
        end
    end.

%% Final A-CSP-0 walk result: every cold range's owner has a hot range (or is the prologue).
% local
% -spec xav_a64_csp_cold_owners_err(list(), map(), map(), integer()) -> {string() | nil, integer(), map(), map()}.
xav_a64_csp_cold_owners_err(Af, Hm, Cm, S0) ->
    Bad = al_map_fold(fun(Acc, Key, R) -> case ((not (Acc =:= nil orelse Acc =:= [])) orelse
        (Key < 0) orelse
        maps:is_key(Key, Hm) orelse
        (Key =:= xav_a64_csp_pk(-1, -1))) of
        true -> Acc;
        false -> ("imap cold range has no owner: " ++ al_str(R))
    end end, nil, Cm),
    {values, Bad, S0, Hm, Cm}.

%% Map `label -> defining index` of `v`.
% local
% -spec xav_a64_csp_lbl_map(list(), integer(), integer(), map()) -> map().
xav_a64_csp_lbl_map(V, I, N, M) ->
    case (I >= N) of
        true -> M;
        false -> case (al_car(al_at(V, I)) =:= lbl) of
            true -> xav_a64_csp_lbl_map(V, al_wrap((I + 1)), N, al_put(M, xav_i1(al_at(V, I)), I));
            false -> xav_a64_csp_lbl_map(V, al_wrap((I + 1)), N, M)
        end
    end.

%% Diagnostic for a cold range `(s e)` of owner hot range `(hs he)`: its first instruction is a label targeted from the
%% owner's hot range and from nowhere outside the two ranges, and it ends in `b` back into the owner's hot range (or a
%% direct AIR successor block of its owner when jump-threading folded a trivial jump), or in a noreturn trap (`brk #0`),
%% or (`falls-p`) falls through into a duplicate of code after its owner.
%% True when v[j, e) contains only straight-line non-branching non-label ops (and calls only to noreturn traps).
% local
% -spec xav_a64_csp_pure_trap_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_pure_trap_p(V, J, E) ->
    case (J >= E) of
        true -> true;
        false -> Ins = al_at(V, J),
        case ((al_car(Ins) =:= lbl) orelse
            (al_car(Ins) =:= ret) orelse
            (al_car(Ins) =:= br) orelse
            (al_car(Ins) =:= blr) orelse
            al_truthy(xav_a64_csp_br_p(Ins))) of
            true -> nil;
            false -> case ((al_car(Ins) =:= bl) andalso (not al_truthy(xav_a64_trap_lbl_p(xav_i1(Ins))))) of
                true -> nil;
                false -> xav_a64_csp_pure_trap_p(V, al_wrap((J + 1)), E)
            end
        end
    end.

% local
% -spec xav_a64_csp_cold_shape_err(list(), list(), integer(), integer(), integer(), integer(), map(), boolean(), integer(), map()) -> string() | nil.
xav_a64_csp_cold_shape_err(Af, V, S, E, Hs, He, Lm, FallsP, Ok, Hm) ->
    L0 = al_at(V, S),
    Lbl = case (al_car(L0) =:= lbl) of
        true -> xav_i1(L0);
        false -> nil
    end,
    Last = al_at(V, al_wrap((E - 1))),
    Tgt = xav_a64_csp_br_tgt(Last),
    Ti = case (Tgt =:= nil orelse Tgt =:= []) of
        true -> -1;
        false -> al_map_get_or(Lm, Tgt, -1)
    end,
    Refs = xav_a64_csp_lbl_refs(V, 0, al_len(V), Lbl, nil),
    case (Lbl =:= nil orelse Lbl =:= []) of
        true -> ("@" ++ al_str(S) ++ ": cold range does not begin with a label");
        false -> case (not al_truthy(xav_list_fold(
            fun(Acc, J) -> case Acc of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        ((J >= Hs) andalso (J < He))
                end end,
            nil,
            Refs
        ))) of
            true -> ("@" ++ al_str(S) ++ ": cold range is not entered from its owner's hot range");
            false -> case ((not ((al_car(Last) =:= brk) andalso
                    (al_wrap((E - S)) =< 7) andalso
                    al_truthy(xav_a64_csp_pure_trap_p(V, al_wrap((S + 1)), al_wrap((E - 1)))))) andalso
                (not al_truthy(xav_list_fold(
                    fun(Ok2, J_1) -> case al_truthy(Ok2) of
                            true ->
                                (((J_1 >= Hs) andalso (J_1 < He)) orelse ((J_1 >= S) andalso (J_1 < E)));
                            false -> nil
                        end end,
                    true,
                    Refs
                )))) of
                true -> ("@" ++ al_str(S) ++ ": cold range is entered from outside its owner");
                false -> case (al_car(Last) =:= brk) of
                    true -> nil;
                    false -> case (al_truthy(member(al_car(Last), [b, 'b-far'])) andalso (Ti >= Hs) andalso (Ti < He)) of
                        true -> nil;
                        false -> case (al_truthy(member(al_car(Last), [b, 'b-far'])) andalso
                            (Ti >= 0) andalso
                            al_truthy(xav_a64_csp_cold_rejoin_succ_p(Af, V, Hm, Ti, Ok))) of
                            true -> nil;
                            false -> case (al_truthy(FallsP) andalso (not al_truthy(xav_a64_csp_br_p(Last)))) of
                                true -> nil;
                                false -> ("@" ++ al_str(al_wrap((E - 1))) ++ ": cold range neither rejoins its owner's hot range nor ends in a noreturn trap")
                            end
                        end
                    end
                end
            end
        end
    end.

%% True when branch target index `ti` is at the start (ignoring leading labels) of a direct AIR successor block of the
%% owner block encoded in `ok`.
% local
% -spec xav_a64_csp_cold_rejoin_succ_p(list(), list(), map(), integer(), integer()) -> boolean().
xav_a64_csp_cold_rejoin_succ_p(Af, V, Hm, Ti, Ok) ->
    Ob = al_wrap(((Ok bsr 16) - 1)),
    case ((Ob < 0) orelse (Ob >= al_at(Af, 6))) of
        true -> nil;
        false ->
            xav_list_fold(
                fun(Hit, E) -> case al_truthy(Hit) of
                        true -> true;
                        false ->
                            H = al_map_get_or(Hm, xav_a64_csp_pk(al_car(E), 0), nil),
                            case (is_list(H) andalso H =/= []) of
                                true ->
                                    case (Ti >= al_nth(0, H)) of
                                        true ->
                                            case (Ti =< al_nth(1, H)) of true -> xav_a64_csp_nocode_p(V, al_nth(0, H), Ti); false -> nil end;
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end end,
                nil,
                al_at(al_at(Af, 7), Ob)
            )
    end.

%% Diagnostic for a prologue-owned cold range v[s, e) (stack-guard, fuel and shrink-wrap stub code), or nil: it holds
%% no call other than a noreturn trap.
% local
% -spec xav_a64_csp_stub_err(list(), integer(), integer()) -> string() | nil.
xav_a64_csp_stub_err(V, S, E) ->
    case (S >= E) of
        true -> nil;
        false -> case (al_truthy(member(al_car(al_at(V, S)), [bl, blr])) andalso
            (not (al_truthy(xav_a64_csp_noreturn_p(xav_i1(al_at(V, S)))) andalso
                (al_wrap((S + 1)) < E) andalso
                (al_car(al_at(V, al_wrap((S + 1)))) =:= brk)))) of
            true -> ("@" ++ al_str(S) ++ ": call in a prologue-owned cold range");
            false -> xav_a64_csp_stub_err(V, al_wrap((S + 1)), E)
        end
    end.

%% Indices of the branches of v[i, n) targeting `lbl`, on `acc`.
% local
% -spec xav_a64_csp_lbl_refs(list(), integer(), integer(), any(), list()) -> list().
xav_a64_csp_lbl_refs(V, I, N, Lbl, Acc) ->
    case ((I >= N) orelse (Lbl =:= nil orelse Lbl =:= [])) of
        true -> Acc;
        false -> case (xav_a64_csp_br_tgt(al_at(V, I)) =:= Lbl) of
            true -> xav_a64_csp_lbl_refs(V, al_wrap((I + 1)), N, Lbl, al_cons(I, Acc));
            false -> xav_a64_csp_lbl_refs(V, al_wrap((I + 1)), N, Lbl, Acc)
        end
    end.

%% Owner vector of `n` instructions: `(vec bid idx path cold-p)` for every index of a hot, cold or duplicate range, nil in
%% the prologue region and a `(pro)` range.
% local
% -spec xav_a64_csp_owners(list(), integer()) -> list().
xav_a64_csp_owners(Es, N) ->
    xav_a64_csp_range_vec(
        lists:reverse(xav_list_fold(
            fun(A, E) -> al_cons([
                al_nth(3, E),
                al_nth(4, E),
                case (xav_a64_csp_path(al_nth(2, E)) =:= "pro") of
                    true -> nil;
                    false ->
                        al_vec([
                            al_nth(0, E),
                            al_nth(1, E),
                            xav_a64_csp_path(al_nth(2, E)),
                            member(xav_a64_csp_path(al_nth(2, E)), ["slow", "rt-cold"])
                        ])
                end
            ], A) end,
            nil,
            Es
        )),
        N
    ).

%% `k` nils on `acc`.
% local
% -spec xav_a64_csp_nils(integer(), list()) -> list().
xav_a64_csp_nils(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xav_a64_csp_nils(al_wrap((K - 1)), al_cons(nil, Acc))
    end.

%% Vector of `n` entries holding `o` at every index of each `(s e o)` of the ascending disjoint ranges `rs`, nil
%% elsewhere (built as one list, linear in `n`).
% local
% -spec xav_a64_csp_range_vec(list(), integer()) -> list().
xav_a64_csp_range_vec(Rs, N) ->
    al_apply(vec, xav_a64_csp_range_list(lists:reverse(Rs), N, nil)).

%% Entries [0, p) of xav-a64-csp-range-vec for the descending ranges `rs`, onto `acc`.
% local
% -spec xav_a64_csp_range_list(list(), integer(), list()) -> list().
xav_a64_csp_range_list(Rs, P, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> xav_a64_csp_reps(al_wrap((P - 0)), nil, Acc);
        false ->
            R = al_car(Rs),
            S = al_nth(0, R),
            E = case (al_nth(1, R) < P) of
                true -> al_nth(1, R);
                false -> P
            end,
            xav_a64_csp_range_list(
                al_cdr(Rs),
                case (S < P) of
                    true -> S;
                    false -> P
                end,
                xav_a64_csp_reps(
                    al_wrap((E - case (S < E) of
                        true -> S;
                        false -> E
                    end)),
                    al_nth(2, R),
                    xav_a64_csp_reps(al_wrap((P - E)), nil, Acc)
                )
            )
    end.

%% `k` copies of `x` on `acc`.
% local
% -spec xav_a64_csp_reps(integer(), any(), list()) -> list().
xav_a64_csp_reps(K, X, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xav_a64_csp_reps(al_wrap((K - 1)), X, al_cons(X, Acc))
    end.

%% A-CSP-0 imap check of entry ranges `es` against `af`: `(values err bind)` with
%% `bind = (vec owners hot-map cold-map S0 H)` (S0 the body start, H the hot end).
% local
% -spec xav_a64_csp_imap_check(list(), list(), list()) -> {string() | nil, any()}.
xav_a64_csp_imap_check(Es, Af, V) ->
    N = al_len(V),
    {values, E1, S0, Hm, Cm0} = xav_a64_csp_imap_walk(Es, Af, N, nil, #{}, -1, -1, #{}, #{}, 0, #{}),
    case (not (E1 =:= nil orelse E1 =:= [])) of
        true -> {values, E1, nil};
        false ->
            Cm = al_map_fold(fun(M, K, R) -> case ((K < 0) andalso (K > -2199023255552)) of
        true -> M;
        false -> al_put(M, K, R)
    end end, #{}, Cm0),
            Dm = al_map_fold(fun(M_1, K_1, R_1) -> case ((K_1 < 0) andalso (K_1 > -1099511627776)) of
        true -> al_put(M_1, al_wrap((-1 - K_1)), R_1);
        false -> M_1
    end end, #{}, Cm0),
            Pm = xav_a64_csp_pro_map(V, 0, N, nil, -1, -1),
            E5 = al_map_fold(fun(Acc, K_2, R_2) -> case ((not (Acc =:= nil orelse Acc =:= [])) orelse
        (K_2 > -1099511627776) orelse
        (K_2 =< -2199023255552)) of
        true -> Acc;
        false -> xav_a64_csp_pro_rng_err(V, Pm, al_nth(0, R_2), al_nth(1, R_2))
    end end, nil, Cm0),
            Ds = al_map_fold(fun(M_2, K_3, Rs) -> xav_list_fold(fun(M2, R_3) -> al_put(M2, al_nth(0, R_3), K_3) end, M_2, Rs) end, #{}, Dm),
            Lm = xav_a64_csp_lbl_map(V, 0, N, #{}),
            E3 = al_map_fold(fun(Acc_1, K_4, R_4) -> case (not (Acc_1 =:= nil orelse Acc_1 =:= [])) of
        true -> Acc_1;
        false -> case ((K_4 =< -2199023255552) orelse (K_4 =:= xav_a64_csp_pk(-1, -1))) of
            true -> xav_a64_csp_stub_err(V, al_nth(0, R_4), al_nth(1, R_4));
            false -> Hr = al_map_get_or(Hm, K_4, [0, S0, "main"]),
            xav_a64_csp_cold_shape_err(
                Af,
                V,
                al_nth(0, R_4),
                al_nth(1, R_4),
                al_nth(0, Hr),
                al_nth(1, Hr),
                Lm,
                xav_a64_csp_dup_falls_p(Af, Ds, al_nth(1, R_4), K_4),
                K_4,
                Hm
            )
        end
    end end, nil, Cm),
            E4 = al_map_fold(fun(Acc_2, K_5, Rs_1) -> case (Acc_2 =:= nil orelse Acc_2 =:= []) of
        true ->
            xav_list_fold(
                fun(A, R_5) -> case (not (A =:= nil orelse A =:= [])) of
                        true -> A;
                        false -> case al_truthy(xav_a64_csp_dup_call_err(V, al_nth(0, R_5), al_nth(1, R_5))) of
                            true -> xav_a64_csp_dup_call_err(V, al_nth(0, R_5), al_nth(1, R_5));
                            false -> xav_a64_csp_dup_shape_err(V, al_nth(0, R_5), al_nth(1, R_5), al_map_get_or(Hm, K_5, nil))
                        end
                    end end,
                nil,
                Rs_1
            );
        false -> Acc_2
    end end, nil, Dm),
            case (not (E5 =:= nil orelse E5 =:= [])) of
                true -> {values, E5, nil};
                false -> case (not (E3 =:= nil orelse E3 =:= [])) of
                    true -> {values, E3, nil};
                    false -> case (not (E4 =:= nil orelse E4 =:= [])) of
                        true -> {values, E4, nil};
                        false -> case al_truthy(al_map_fold(fun(Acc_3, K_6, R_6) -> case Acc_3 of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    ((xav_a64_csp_path(al_nth(2, R_6)) =:= "fast") andalso (not maps:is_key(K_6, Cm)))
                            end end, nil, Hm)) of
                            true -> {values, "imap: a two-path call.clo has no slow cold range", nil};
                            false -> {values, nil, al_vec([xav_a64_csp_owners(Es, N), Hm, Cm, S0, N, Dm])}
                        end
                    end
                end
            end
    end.

%% Diagnostic for a `(pro)` range v[s, e), or nil: code of no AIR owner (the frame push of a shrink-wrapped path into
%% the body, glue a pass placed in a shrink-wrapped prefix) holding no call. It binds no def anchor and renames on no
%% edge (its values are fresh words), while every token rule (stores, clobbers, frame words) still checks it.
% local
% -spec xav_a64_csp_pro_rng_err(list(), list(), integer(), integer()) -> string() | nil.
xav_a64_csp_pro_rng_err(V, Pm, S, E) ->
    case al_truthy(xav_a64_csp_pro_rng_ok_p(V, S, E)) of
        true -> nil;
        false -> ("@" ++ al_str(S) ++ ": imap prologue range holds a call")
    end.

%% True when v[j, e) holds no call.
% local
% -spec xav_a64_csp_pro_rng_ok_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_pro_rng_ok_p(V, J, E) ->
    case (J >= E) of
        true -> true;
        false -> case al_truthy(member(al_car(al_at(V, J)), [bl, blr])) of
            true -> nil;
            false -> xav_a64_csp_pro_rng_ok_p(V, al_wrap((J + 1)), E)
        end
    end.

%% True when index `e` (the end of a cold range of owner key `ok`) starts a duplicate range (`ds`: start -> position key)
%% of a later position of the owner's block or of a direct AIR successor block of the owner's block.
% local
% -spec xav_a64_csp_dup_falls_p(list(), map(), integer(), integer()) -> boolean().
xav_a64_csp_dup_falls_p(Af, Ds, E, Ok) ->
    Dk = al_map_get_or(Ds, E, -1),
    case (Dk < 0) of
        true -> nil;
        false ->
            Ob = al_wrap(((Ok bsr 16) - 1)),
            Db = al_wrap(((Dk bsr 16) - 1)),
            (((Db =:= Ob) andalso ((Dk band 65535) > (Ok band 65535))) orelse
                ((Ob >= 0) andalso
                    (Ob < al_at(Af, 6)) andalso
                    al_pairp(xav_a64_csp_alist(Db, al_at(al_at(Af, 7), Ob)))))
    end.

%% Diagnostic for the duplicate range v[s, e) of a position with hot range `h` = `(hs he path)`, or nil: its
%% instructions but labels, branches and register moves have, in order, the opcodes of the first ones of the hot range
%% (a copy of the start of the position's code: registers may be renamed and moved, branches retargeted, inverted or
%% added), and a duplicate holding a branch copies some computation (its edges are its position's).
% local
% -spec xav_a64_csp_dup_shape_err(list(), integer(), integer(), any()) -> string() | nil.
xav_a64_csp_dup_shape_err(V, S, E, H) ->
    D = lists:reverse(xav_a64_csp_ops_of(V, S, E, nil)),
    M = case (is_list(H) andalso H =/= []) of
        true -> lists:reverse(xav_a64_csp_ops_of(V, al_nth(0, H), al_nth(1, H), nil));
        false -> nil
    end,
    case ((is_list(H) andalso H =/= []) andalso
        al_truthy(xav_a64_csp_prefix_p(D, M)) andalso
        ((is_list(D) andalso D =/= []) orelse (not al_truthy(xav_a64_csp_has_br_p(V, S, E))))) of
        true -> nil;
        false -> ("@" ++ al_str(S) ++ ": duplicate range is no copy of its instruction's hot range")
    end.

%% True when list `a` is a prefix of list `b` (`equal` elements).
% local
% -spec xav_a64_csp_prefix_p(list(), list()) -> boolean().
xav_a64_csp_prefix_p(A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> true;
        false -> case (B =:= nil orelse B =:= []) of
            true -> nil;
            false -> case (al_car(A) =:= al_car(B)) of
                true -> xav_a64_csp_prefix_p(al_cdr(A), al_cdr(B));
                false -> nil
            end
        end
    end.

%% True when v[s, e) holds a branch.
% local
% -spec xav_a64_csp_has_br_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_has_br_p(V, S, E) ->
    case (S >= E) of
        true -> nil;
        false -> case al_truthy(xav_a64_csp_br_p(al_at(V, S))) of
            true -> true;
            false -> xav_a64_csp_has_br_p(V, al_wrap((S + 1)), E)
        end
    end.

%% Opcodes of v[s, e) but labels, branches and register moves, in order (reversed on `acc`).
% local
% -spec xav_a64_csp_ops_of(list(), integer(), integer(), list()) -> list().
xav_a64_csp_ops_of(V, S, E, Acc) ->
    case (S >= E) of
        true -> Acc;
        false -> case (al_truthy(member(al_car(al_at(V, S)), [lbl, 'mov-rr', 'fmov-dd'])) orelse
            al_truthy(xav_a64_csp_br_p(al_at(V, S)))) of
            true -> xav_a64_csp_ops_of(V, al_wrap((S + 1)), E, Acc);
            false -> xav_a64_csp_ops_of(V, al_wrap((S + 1)), E, al_cons(al_car(al_at(V, S)), Acc))
        end
    end.

%% Diagnostic for a call in the duplicate range v[s, e), or nil (a copy of a call would break the call bijection).
% local
% -spec xav_a64_csp_dup_call_err(list(), integer(), integer()) -> string() | nil.
xav_a64_csp_dup_call_err(V, S, E) ->
    case (S >= E) of
        true -> nil;
        false -> case al_truthy(member(al_car(al_at(V, S)), [bl, blr])) of
            true -> ("@" ++ al_str(S) ++ ": call in a duplicate range");
            false -> xav_a64_csp_dup_call_err(V, al_wrap((S + 1)), E)
        end
    end.

%% Index after the stage-slot scrub that follows `bl rt_b_error` at `k - 1`: `movz x16, #7`, X stores of x16 to frame
%% words (single, pair, or the far-offset `sub x17, x29, #k` address and its store).
% local
% -spec xav_a64_csp_scrub_end(list(), integer(), integer()) -> integer().
xav_a64_csp_scrub_end(V, K, N) ->
    case (K >= N) of
        true -> K;
        false ->
            Ins = al_at(V, K),
            case (Ins =:= [movz, 16, 7, 0]) of
                true -> xav_a64_csp_scrub_end(V, al_wrap((K + 1)), N);
                false -> case (al_truthy(member(al_car(Ins), ['stur-x', 'str-x'])) andalso
                    (xav_i1(Ins) =:= 16) andalso
                    (xav_i2(Ins) =:= 29)) of
                    true -> xav_a64_csp_scrub_end(V, al_wrap((K + 1)), N);
                    false -> case ((al_car(Ins) =:= 'stp-off') andalso
                        (xav_i1(Ins) =:= 16) andalso
                        (xav_i2(Ins) =:= 16) andalso
                        (xav_i3(Ins) =:= 29)) of
                        true -> xav_a64_csp_scrub_end(V, al_wrap((K + 1)), N);
                        false -> case (al_truthy(member(al_car(Ins), ['sub-i', 'sub-i12'])) andalso
                            (xav_i1(Ins) =:= 17) andalso
                            (xav_i2(Ins) =:= 29) andalso
                            (al_wrap((K + 1)) < N) andalso
                            al_truthy(begin
                                Nx = al_at(V, al_wrap((K + 1))),
                                case al_truthy(member(al_car(Nx), ['stur-x', 'str-x'])) of
                                    true ->
                                        ((xav_i1(Nx) =:= 16) andalso (xav_i2(Nx) =:= 17));
                                    false -> nil
                                end
                            end)) of
                            true -> xav_a64_csp_scrub_end(V, al_wrap((K + 2)), N);
                            false -> K
                        end
                    end
                end
            end
    end.

%% True when the instructions after a `bl rt_b_error` at `k - 1` are the stage scrub and the exact forwarding epilogue
%% of xa-be-a64-emit-mv-fwd-epilogue: `ldr x16, [x28, #224]`, `cmp x16, x29`, `b.ne L`, the marker forward
%% `ldr x16, [x29]` / `str x16, [x28, #224]`, `L:` and straight-line code to `ret` (no call, trap, branch or label).
% local
% -spec xav_a64_csp_fwd_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_fwd_p(V, K, N) ->
    J = xav_a64_csp_scrub_end(V, K, N),
    case (al_wrap((J + 5)) < N) of
        true ->
            case (al_at(V, J) =:= ['ldr-x', 16, 28, 224]) of
                true ->
                    case (al_at(V, al_wrap((J + 1))) =:= ['cmp-r', 16, 29]) of
                        true ->
                            case (al_car(al_at(V, al_wrap((J + 2)))) =:= bcond) of
                                true ->
                                    case (xav_i1(al_at(V, al_wrap((J + 2)))) =:= "ne") of
                                        true ->
                                            case (al_at(V, al_wrap((J + 3))) =:= ['ldr-x', 16, 29, 0]) of
                                                true ->
                                                    case (al_at(V, al_wrap((J + 4))) =:= ['str-x', 16, 28, 224]) of
                                                        true ->
                                                            case (al_at(V, al_wrap((J + 5))) =:= [lbl, xav_i2(al_at(V, al_wrap((J + 2))))]) of
                                                                true ->
                                                                    xav_a64_csp_ret_ahead_p(V, al_wrap((J + 6)), N);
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

%% True when v[i, ...) reaches `ret` through straight-line code with no call, trap, branch or label.
% local
% -spec xav_a64_csp_ret_ahead_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_ret_ahead_p(V, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case (al_car(al_at(V, I)) =:= ret) of
            true -> true;
            false -> case al_truthy(xav_a64_csp_cut_p(al_at(V, I))) of
                true -> nil;
                false -> xav_a64_csp_ret_ahead_p(V, al_wrap((I + 1)), N)
            end
        end
    end.

%% Expected `(origin-text . sp)` of the call at `k`, re-derived from its machine shape.
% -spec xav_a64_csp_origin(list(), integer(), integer()) -> any().
xav_a64_csp_origin(V, K, N) ->
    Ins = al_at(V, K),
    Tgt = xav_i1(Ins),
    case (al_car(Ins) =:= blr) of
        true -> al_cons("(icall)", 1);
        false -> case (al_truthy(xav_a64_csp_noreturn_p(Tgt)) andalso
            (al_wrap((K + 1)) < N) andalso
            (al_car(al_at(V, al_wrap((K + 1)))) =:= brk)) of
            true -> al_cons("(rt trap)", 0);
            false -> case ((Tgt =:= "rt_b_error") andalso al_truthy(xav_a64_csp_fwd_p(V, al_wrap((K + 1)), N))) of
                true -> al_cons("(rt trap-user)", 0);
                false -> case (Tgt =:= "rt_alloc") of
                    true -> al_cons("(rt alloc)", 1);
                    false -> case is_list(Tgt) of
                        true -> al_cons(("(call \"" ++ Tgt ++ "\")"), 1);
                        false -> al_cons("(icall)", 1)
                    end
                end
            end
        end
    end.

%% Canonical text of a parsed origin form.
% local
% -spec xav_a64_csp_origin_text(any()) -> string().
xav_a64_csp_origin_text(O) ->
    H = xav_a64_csp_head(O),
    case ((H =:= "call") andalso (xav_list_len(O) =:= 2) andalso is_list(al_nth(1, O))) of
        true -> ("(call \"" ++ al_nth(1, O) ++ "\")");
        false -> case ((H =:= "rt") andalso (xav_list_len(O) =:= 2)) of
            true -> ("(rt " ++ xav_a64_csp_atom(al_nth(1, O)) ++ ")");
            false -> case ((H =:= "icall") andalso (xav_list_len(O) =:= 1)) of
                true -> "(icall)";
                false -> ("?" ++ al_str(O))
            end
        end
    end.

%% Map `idx -> record` of call records, or a diagnostic for a duplicate index.
% local
% -spec xav_a64_csp_calls_map(any(), map()) -> any().
xav_a64_csp_calls_map(Recs, M) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> M;
        false -> case maps:is_key(al_nth(0, al_car(Recs)), M) of
            true -> ("duplicate call record at " ++ al_str(al_nth(0, al_car(Recs))));
            false -> xav_a64_csp_calls_map(al_cdr(Recs), al_put(M, al_nth(0, al_car(Recs)), al_car(Recs)))
        end
    end.

%% Diagnostic for the machine call `m` at `j` claimed as path `path` of AIR call `pi`, or nil: `call` / `call.u` is a
%% `bl` to the callee's entry label, `call.rt` a `bl` to its runtime routine, `call.clo` `bl rt_call_clo` on its slow
%% path and a `blr` or `bl rt_call_clo` on its hot path, `call.ext*` any `bl` / `blr`.
% local
% -spec xav_a64_csp_air_tgt_err(list(), list(), list(), string(), integer()) -> string() | nil.
xav_a64_csp_air_tgt_err(Prep, Pi, M, Path, J) ->
    Op = al_nth(1, Pi),
    C = xav_a64_csp_callee(al_nth(2, Pi)),
    Lbl = al_map_get_or(al_at(Prep, 5), C, nil),
    Ok = case al_truthy(member(Op, ["call", "call.u"])) of
        true -> ((al_car(M) =:= bl) andalso
            is_list(xav_i1(M)) andalso
            ((Lbl =:= nil orelse Lbl =:= []) orelse (xav_i1(M) =:= Lbl)) andalso
            (not al_truthy(xav_str_starts_with_p(xav_i1(M), "rt_"))));
        false -> case (Op =:= "call.rt") of
            true -> ((al_car(M) =:= bl) andalso (xav_i1(M) =:= C));
            false -> case (Op =:= "call.clo") of
                true -> case (Path =:= "slow") of
                    true -> ((al_car(M) =:= bl) andalso (xav_i1(M) =:= "rt_call_clo"));
                    false -> ((al_car(M) =:= blr) orelse ((al_car(M) =:= bl) andalso (xav_i1(M) =:= "rt_call_clo")))
                end;
                false -> case al_truthy(member(Op, ["call.ext", "call.ext.raw"])) of
                    true -> true;
                    false -> nil
                end
            end
        end
    end,
    case al_truthy(Ok) of
        true -> nil;
        false -> ("@" ++ al_str(J) ++ ": " ++ al_str(al_car(M)) ++ " " ++ al_str(xav_i1(M)) ++ " is not the " ++ Path ++ " call of AIR " ++ Op ++ " " ++ C)
    end.

%% Diagnostic for an `(air BLK IDX PATH)` record `rec` of the call at `j` (owner vector `ov`), or nil.
% local
% -spec xav_a64_csp_air_rec_err(list(), any(), list(), integer(), list(), list()) -> string() | nil.
xav_a64_csp_air_rec_err(Prep, Af, V, J, Rec, Ov) ->
    O = al_nth(1, Rec),
    OkShape = case (xav_list_len(O) =:= 4) of
        true ->
            case al_truthy(fixnump(al_nth(1, O))) of
                true ->
                    case al_truthy(fixnump(al_nth(2, O))) of
                        true ->
                            (not (xav_a64_csp_path(al_nth(3, O)) =:= ""));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Path = case al_truthy(OkShape) of
        true -> xav_a64_csp_path(al_nth(3, O));
        false -> ""
    end,
    Pi = case (al_truthy(OkShape) andalso (is_tuple(Af) andalso element(1, Af) =:= al_vec)) of
        true -> xav_a64_csp_air_ins(Af, al_nth(1, O), al_nth(2, O));
        false -> nil
    end,
    Ow = al_at(Ov, J),
    case (not (is_tuple(Af) andalso element(1, Af) =:= al_vec)) of
        true -> ("@" ++ al_str(J) ++ ": (air ...) call origin in a dump without AIR-L");
        false -> case (not al_truthy(OkShape)) of
            true -> ("@" ++ al_str(J) ++ ": malformed (air BLK IDX PATH) origin");
            false -> case (Pi =:= nil orelse Pi =:= []) of
                true -> ("@" ++ al_str(J) ++ ": call origin names no AIR instruction");
                false -> case (not al_truthy(xav_a64_csp_call_op_p(al_nth(1, Pi)))) of
                    true -> ("@" ++ al_str(J) ++ ": call origin names AIR " ++ al_nth(1, Pi) ++ ", which is no call");
                    false -> case ((not (Ow =:= any)) andalso
                        (not ((is_tuple(Ow) andalso element(1, Ow) =:= al_vec) andalso
                            (al_at(Ow, 0) =:= al_nth(1, O)) andalso
                            (al_at(Ow, 1) =:= al_nth(2, O)) andalso
                            (al_at(Ow, 2) =:= Path)))) of
                        true -> ("@" ++ al_str(J) ++ ": call lies outside the " ++ Path ++ " range of its AIR call");
                        false -> case (not al_null(xav_a64_csp_air_tgt_err(Prep, Pi, al_at(V, J), Path, J))) of
                            true -> xav_a64_csp_air_tgt_err(Prep, Pi, al_at(V, J), Path, J);
                            false -> case (not (al_nth(2, Rec) =:= xav_a64_csp_air_sp(Prep, Pi))) of
                                true -> ("@" ++ al_str(J) ++ ": recorded safepoint bit " ++ al_str(al_nth(2, Rec)) ++ " differs from the recomputed " ++ al_str(xav_a64_csp_air_sp(Prep, Pi)));
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% True when `v[j+1, min(j+8, n))` holds `(bl "rt_tail_guard_chk")` (the slow path of a guarded `tailcall.clo`).
% local
% -spec xav_a64_csp_tail_guard_chk_p(list(), integer(), integer(), integer()) -> boolean().
xav_a64_csp_tail_guard_chk_p(V, J, N, K) ->
    case ((J >= N) orelse (K =< 0)) of
        true -> nil;
        false -> case ((al_car(al_at(V, J)) =:= bl) andalso (xav_i1(al_at(V, J)) =:= "rt_tail_guard_chk")) of
            true -> true;
            false -> xav_a64_csp_tail_guard_chk_p(V, al_wrap((J + 1)), N, al_wrap((K - 1)))
        end
    end.

%% Diagnostic for a backend-origin record `rec` of the call at `j`, or nil: its origin and safepoint bit are the ones
%% its machine shape re-derives; with AIR-L, `(rt trap-user)` belongs to the hot range of a `trap user` terminator and
%% the machine call of an AIR call may not carry a backend origin.
% local
% -spec xav_a64_csp_rt_rec_err(list(), any(), list(), integer(), integer(), list(), list()) -> string() | nil.
xav_a64_csp_rt_rec_err(Prep, Af, V, J, N, Rec, Ov) ->
    Exp = xav_a64_csp_origin(V, J, N),
    Txt = xav_a64_csp_origin_text(al_nth(1, Rec)),
    Ow = case (is_tuple(Af) andalso element(1, Af) =:= al_vec) of
        true -> al_at(Ov, J);
        false -> nil
    end,
    Pi = case (is_tuple(Ow) andalso element(1, Ow) =:= al_vec) of
        true -> xav_a64_csp_air_ins(Af, al_at(Ow, 0), al_at(Ow, 1));
        false -> nil
    end,
    Op = case (is_list(Pi) andalso Pi =/= []) of
        true -> al_nth(1, Pi);
        false -> ""
    end,
    case (not (Txt =:= al_car(Exp))) of
        true -> ("@" ++ al_str(J) ++ ": call origin " ++ Txt ++ " does not match its machine shape " ++ al_car(Exp));
        false -> case (not (al_nth(2, Rec) =:= al_cdr(Exp))) of
            true -> ("@" ++ al_str(J) ++ ": recorded safepoint bit " ++ al_str(al_nth(2, Rec)) ++ " differs from the recomputed " ++ al_str(al_cdr(Exp)));
            false -> case (not (is_tuple(Af) andalso element(1, Af) =:= al_vec)) of
                true -> nil;
                false -> case ((Txt =:= "(rt trap-user)") andalso
                    (is_tuple(Ow) andalso element(1, Ow) =:= al_vec) andalso
                    (not ((Op =:= "trap") andalso
                        (xav_a64_csp_callee(al_nth(2, Pi)) =:= "user") andalso
                        (not al_truthy(al_at(Ow, 3)))))) of
                    true -> ("@" ++ al_str(J) ++ ": (rt trap-user) call outside the hot range of a trap user terminator");
                    false -> case ((is_list(Pi) andalso Pi =/= []) andalso
                        al_truthy(xav_a64_csp_call_op_p(Op)) andalso
                        al_null(xav_a64_csp_air_tgt_err(Prep, Pi, al_at(V, J), al_at(Ow, 2), J)) andalso
                        (not ((Txt =:= "(call \"rt_call_clo\")") andalso
                            al_truthy(xav_a64_csp_tail_guard_chk_p(V, al_wrap((J + 1)), N, 8))))) of
                        true -> ("@" ++ al_str(J) ++ ": the machine call of AIR " ++ Op ++ " carries the backend origin " ++ Txt);
                        false -> case (al_truthy(xav_str_starts_with_p(Txt, "(call ")) andalso
                            (not al_truthy(xav_str_starts_with_p(Txt, "(call \"rt_"))) andalso
                            (is_tuple(Ow) andalso element(1, Ow) =:= al_vec)) of
                            true -> ("@" ++ al_str(J) ++ ": direct call " ++ Txt ++ " has no AIR origin");
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% A-CSP-1 over v[i, n): every `bl`/`blr` has its record (AIR or backend origin checked) and no record names any other
%% instruction; returns `(values err bound)` with `bound` mapping an AIR position key to its `(j . path)` calls.
% local
% -spec xav_a64_csp_calls_loop(list(), any(), list(), integer(), integer(), map(), list(), integer(), map()) -> {string() | nil, map()}.
xav_a64_csp_calls_loop(Prep, Af, V, I, N, Cm, Ov, K, Bound) ->
    case (I >= N) of
        true ->
            {values, case (K =:= al_len(Cm)) of
    true -> nil;
    false -> "call record names an instruction that is no bl or blr"
end, Bound};
        false ->
            Op = al_car(al_at(V, I)),
            case (not ((Op =:= bl) orelse (Op =:= blr))) of
                true -> xav_a64_csp_calls_loop(Prep, Af, V, al_wrap((I + 1)), N, Cm, Ov, K, Bound);
                false ->
                    Rec = al_map_get_or(Cm, I, nil),
                    AirP = ((is_list(Rec) andalso Rec =/= []) andalso (xav_a64_csp_head(al_nth(1, Rec)) =:= "air")),
                    Err = case (Rec =:= nil orelse Rec =:= []) of
                        true -> ("@" ++ al_str(I) ++ ": " ++ al_str(Op) ++ " has no call record (expected " ++ al_car(xav_a64_csp_origin(V, I, N)) ++ ")");
                        false -> case al_truthy(AirP) of
                            true -> xav_a64_csp_air_rec_err(Prep, Af, V, I, Rec, Ov);
                            false -> xav_a64_csp_rt_rec_err(Prep, Af, V, I, N, Rec, Ov)
                        end
                    end,
                    Key = case al_truthy(AirP) of
                        true -> xav_a64_csp_pk(al_nth(1, al_nth(1, Rec)), al_nth(2, al_nth(1, Rec)));
                        false -> 0
                    end,
                    Path = case al_truthy(AirP) of
                        true -> xav_a64_csp_path(al_nth(3, al_nth(1, Rec)));
                        false -> ""
                    end,
                    Prev = al_map_get_or(Bound, Key, nil),
                    case (not (Err =:= nil orelse Err =:= [])) of
                        true -> {values, Err, Bound};
                        false -> case (al_truthy(AirP) andalso al_pairp(xav_a64_csp_alist_v(Path, Prev))) of
                            true -> {values, ("@" ++ al_str(I) ++ ": second " ++ Path ++ " call record of one AIR call"), Bound};
                            false -> xav_a64_csp_calls_loop(
                                Prep,
                                Af,
                                V,
                                al_wrap((I + 1)),
                                N,
                                Cm,
                                Ov,
                                al_wrap((K + 1)),
                                case al_truthy(AirP) of
                                    true -> al_put(Bound, Key, al_cons(al_cons(I, Path), Prev));
                                    false -> Bound
                                end
                            )
                        end
                    end
            end
    end.

%% Entry of `(j . path)` list `xs` whose path is `p`, or nil.
% local
% -spec xav_a64_csp_alist_v(string(), any()) -> any().
xav_a64_csp_alist_v(P, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_cdr(al_car(Xs)) =:= P) of
            true -> al_car(Xs);
            false -> xav_a64_csp_alist_v(P, al_cdr(Xs))
        end
    end.

%% End of block `bi`'s terminator hot range (its last position `ni`), or `dflt`.
% local
% -spec xav_a64_csp_blk_end(map(), integer(), integer(), integer()) -> integer().
xav_a64_csp_blk_end(Hm, Bi, Ni, Dflt) ->
    H = al_map_get_or(Hm, xav_a64_csp_pk(Bi, Ni), nil),
    case (is_list(H) andalso H =/= []) of
        true -> al_nth(1, H);
        false -> Dflt
    end.

%% True when the hot range `(s e)` holds a sibling tail call (`b` / `b-far` to a function label).
% local
% -spec xav_a64_csp_tail_in_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_tail_in_p(V, S, E) ->
    case (S >= E) of
        true -> nil;
        false -> case (al_truthy(member(al_car(al_at(V, S)), [b, 'b-far'])) andalso
            is_list(xav_i1(al_at(V, S))) andalso
            (not al_truthy(xav_str_starts_with_p(xav_i1(al_at(V, S)), ".L")))) of
            true -> true;
            false -> xav_a64_csp_tail_in_p(V, al_wrap((S + 1)), E)
        end
    end.

%% Bijection rest of A-CSP-1: every eligible AIR call with a non-empty hot range has its machine call on every path its
%% lowering requires (a sibling tail call excused), from block `bi`.
% local
% -spec xav_a64_csp_missing_calls(list(), list(), list(), map(), map(), map(), integer()) -> string() | nil.
xav_a64_csp_missing_calls(Prep, Af, V, Hm, CmCold, Bound, Bi) ->
    case (Bi >= al_at(Af, 6)) of
        true -> nil;
        false ->
            B = al_at(al_at(Af, 10), Bi),
            Err = xav_a64_csp_missing_blk(Prep, Af, V, Hm, CmCold, Bound, Bi, al_at(B, 6), 0),
            case (not (Err =:= nil orelse Err =:= [])) of
                true -> Err;
                false -> xav_a64_csp_missing_calls(Prep, Af, V, Hm, CmCold, Bound, al_wrap((Bi + 1)))
            end
    end.

%% xav-a64-csp-missing-calls over the instructions iv[i, ...) of block `bi`.
% local
% -spec xav_a64_csp_missing_blk(list(), list(), list(), map(), map(), map(), integer(), list(), integer()) -> string() | nil.
xav_a64_csp_missing_blk(Prep, Af, V, Hm, CmCold, Bound, Bi, Iv, I) ->
    case (I >= al_len(Iv)) of
        true -> nil;
        false ->
            Pi = al_at(Iv, I),
            Key = xav_a64_csp_pk(Bi, I),
            Hr = al_map_get_or(Hm, Key, nil),
            Bs = al_map_get_or(Bound, Key, nil),
            Hp = xav_a64_csp_hot_path(Pi, al_at(Af, 3)),
            Miss = case (not al_truthy(xav_a64_csp_eligible_p(Prep, Af, Bi, I))) of
                true -> nil;
                false -> case ((Hr =:= nil orelse Hr =:= []) orelse (al_nth(0, Hr) >= al_nth(1, Hr))) of
                    true -> nil;
                    false -> case (al_null(xav_a64_csp_alist_v(Hp, Bs)) andalso
                        (not al_truthy(xav_a64_csp_tail_in_p(V, al_nth(0, Hr), xav_a64_csp_blk_end(Hm, Bi, al_len(Iv), al_nth(1, Hr)))))) of
                        true -> Hp;
                        false -> case ((Hp =:= "fast") andalso al_null(xav_a64_csp_alist_v("slow", Bs))) of
                            true -> "slow";
                            false -> nil
                        end
                    end
                end
            end,
            case (Miss =:= nil orelse Miss =:= []) of
                true -> xav_a64_csp_missing_blk(Prep, Af, V, Hm, CmCold, Bound, Bi, Iv, al_wrap((I + 1)));
                false -> ("AIR " ++ al_nth(1, Pi) ++ " at (" ++ al_str(Bi) ++ " " ++ al_str(I) ++ ") has no " ++ Miss ++ " call record")
            end
    end.

%% True when `x` is a proven tag-000 word (`tag0`, `(f0 . ns)`, fixnum constant with low 3 bits clear, `csel` of two
%% tag-000 words, or a value token whose names all map to `tag0` in `gcs`).
% local
% -spec xav_a64_csp_tag0_p(any(), map()) -> boolean().
xav_a64_csp_tag0_p(X, Gcs) ->
    case (X =:= tag0) of
        true -> true;
        false -> case (not (is_list(X) andalso X =/= [])) of
            true -> nil;
            false -> case (al_car(X) =:= f0) of
                true -> true;
                false -> case (al_car(X) =:= k) of
                    true -> ((al_cdr(X) band 7) =:= 0);
                    false -> case (al_car(X) =:= csel) of
                        true -> case al_truthy(xav_a64_csp_tag0_p(al_nth(1, X), Gcs)) of
                            true ->
                                xav_a64_csp_tag0_p(al_nth(2, X), Gcs);
                            false -> nil
                        end;
                        false -> case al_truthy(member(al_car(X), [v, w])) of
                            true -> case al_pairp(xav_a64_csp_tnames(X)) of
                                true ->
                                    xav_list_fold(
                                        fun(Acc, Nm) -> case al_truthy(Acc) of true -> (al_map_get_or(Gcs, Nm, nil) =:= tag0); false -> nil end end,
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

%% Step pure tag-000-preserving bitwise/multiply-add ops (`orr-r`, `eor-r`, `and-r`, `madd`, `msub`, `neg-r`, `lslv`)
%% into `tag0` when operands mathematically guarantee low 3 bits == 000 and none holds a pointer-bearing token, else nil.
% local
% -spec xav_a64_csp_step_tag0(list(), list(), any(), any(), map()) -> any().
xav_a64_csp_step_tag0(St, Ins, D, Vt, Gcs) ->
    Op = al_car(Ins),
    A = xav_a64_csp_gtok(St, xav_i2(Ins), nil),
    B = case (Op =:= 'neg-r') of
        true -> al_cons(k, 0);
        false -> xav_a64_csp_gtok(St, xav_i3(Ins), nil)
    end,
    case (al_truthy(xav_a64_csp_frame_tok_p(A)) orelse
        al_truthy(xav_a64_csp_frame_tok_p(B)) orelse
        al_truthy(xav_a64_csp_tc_tok_p(A)) orelse
        al_truthy(xav_a64_csp_tc_tok_p(B)) orelse
        al_truthy(xav_a64_csp_ptr_src_p(A, Vt, Gcs)) orelse
        al_truthy(xav_a64_csp_ptr_src_p(B, Vt, Gcs))) of
        true -> nil;
        false -> case al_truthy(member(Op, ['orr-r', 'eor-r'])) of
            true -> case (al_truthy(xav_a64_csp_tag0_p(A, Gcs)) andalso al_truthy(xav_a64_csp_tag0_p(B, Gcs))) of
                true -> xav_a64_csp_gset(St, D, tag0);
                false -> nil
            end;
            false -> case (Op =:= 'and-r') of
                true -> case (al_truthy(xav_a64_csp_tag0_p(A, Gcs)) orelse al_truthy(xav_a64_csp_tag0_p(B, Gcs))) of
                    true -> xav_a64_csp_gset(St, D, tag0);
                    false -> nil
                end;
                false -> case al_truthy(member(Op, ['neg-r', lslv])) of
                    true -> case al_truthy(xav_a64_csp_tag0_p(A, Gcs)) of
                        true -> xav_a64_csp_gset(St, D, tag0);
                        false -> nil
                    end;
                    false -> case al_truthy(member(Op, [madd, msub])) of
                        true -> C = xav_a64_csp_gtok(St, xav_i4(Ins), nil),
                        case ((not al_truthy(xav_a64_csp_frame_tok_p(C))) andalso
                            (not al_truthy(xav_a64_csp_tc_tok_p(C))) andalso
                            (not al_truthy(xav_a64_csp_ptr_src_p(C, Vt, Gcs))) andalso
                            al_truthy(xav_a64_csp_tag0_p(C, Gcs)) andalso
                            (al_truthy(xav_a64_csp_tag0_p(A, Gcs)) orelse al_truthy(xav_a64_csp_tag0_p(B, Gcs)))) of
                            true -> xav_a64_csp_gset(St, D, tag0);
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Propagate edge-renamed SSA names from `dst` back to `src` when predecessor block `p` ends with `(mov-rr dst src)`
%% (right before fallthrough or branch): both registers hold the exact same machine word on exit from `p`.
% local
% -spec xav_a64_csp_edge_mov_sync(list(), list(), list(), integer()) -> list().
xav_a64_csp_edge_mov_sync(St, V, Cfg, P) ->
    Ps = al_at(al_at(Cfg, 0), P),
    Pe = al_at(al_at(Cfg, 1), P),
    K = case ((Pe > Ps) andalso al_truthy(xav_a64_csp_br_p(al_at(V, al_wrap((Pe - 1)))))) of
        true -> al_wrap((Pe - 2));
        false -> al_wrap((Pe - 1))
    end,
    Ins = case (K >= Ps) of
        true -> al_at(V, K);
        false -> nil
    end,
    case ((is_list(Ins) andalso Ins =/= []) andalso
        (al_car(Ins) =:= 'mov-rr') andalso
        al_truthy(fixnump(xav_i1(Ins))) andalso
        al_truthy(fixnump(xav_i2(Ins)))) of
        true ->
            Dst = xav_i1(Ins),
            Src = xav_i2(Ins),
            case ((Dst >= 0) andalso
                (Dst < 31) andalso
                (Src >= 0) andalso
                (Src < 31) andalso
                (not (Dst =:= Src))) of
                true ->
                    Dt = al_at(St, Dst),
                    Srct = al_at(St, Src),
                    case (al_pairp(xav_a64_csp_tnames(Dt)) andalso
                        (not (al_truthy(xav_a64_csp_frame_tok_p(Srct)) orelse (Srct =:= clob) orelse (Srct =:= stale)))) of
                        true -> al_put(St, Src, xav_list_fold(fun(T1, Nm) -> xav_a64_csp_tok_add(T1, Nm) end, Srct, xav_a64_csp_tnames(Dt)));
                        false -> St
                    end;
                false -> St
            end;
        false -> St
    end.

%% Refine GPR `r` in `st` to a proven tag-000 word: named tokens upgrade losslessly to `(f0 . ns)` across every GPR
%% holding the exact same token, unnamed non-frame non-clob/stale tokens become `tag0`.
% local
% -spec xav_a64_csp_refine_tag0(list(), integer(), map()) -> list().
xav_a64_csp_refine_tag0(St, R, Gcs) ->
    case ((R < 0) orelse (R >= 31)) of
        true -> St;
        false ->
            Cur = al_at(St, R),
            case (al_truthy(xav_a64_csp_frame_tok_p(Cur)) orelse (Cur =:= clob) orelse (Cur =:= stale)) of
                true -> St;
                false -> case al_pairp(xav_a64_csp_tnames(Cur)) of
                    true -> Nw = al_cons(f0, al_cdr(Cur)),
                    xav_a64_csp_st_map_regs(
                        St,
                        0,
                        fun(X) -> case (X =:= Cur) of
                                true -> Nw;
                                false -> X
                            end end
                    );
                    false -> case al_truthy(xav_a64_csp_tag0_p(Cur, Gcs)) of
                        true -> St;
                        false -> al_put(St, R, tag0)
                    end
                end
            end
    end.

%% True when none of the SSA names in `cur` are live-in to AIR block `bid` (checked via `ax` slot 10 `li` and slot 3 `eqv`).
% local
% -spec xav_a64_csp_tok_dead_at_p(any(), list(), integer()) -> boolean().
xav_a64_csp_tok_dead_at_p(Cur, Ax, Bid) ->
    Li = al_at(Ax, 10),
    Eqv = al_at(Ax, 3),
    Ns = xav_a64_csp_tnames(Cur),
    case (Ns =:= nil orelse Ns =:= []) of
        true -> true;
        false -> case ((Li =:= nil orelse Li =:= []) orelse (Bid < 0) orelse (Bid >= al_len(Li))) of
            true -> nil;
            false -> Lv = al_at(Li, Bid),
            (not al_truthy(al_map_fold(fun(Hit, Nm, _V) -> case Hit of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_null(member(xav_a64_csp_root(Eqv, Nm, 16), Ns)))
    end end, nil, Lv)))
        end
    end.

%% Add in-block post-call availability watches for block `bid` instructions `iv[p, ni)` after call at `(j, idx)`:
%% for every operand whose canonical root `rt` is in `want`, watch `rt` at `xav-a64-csp-use-point`.
% local
% -spec xav_a64_csp_blk_watches(list(), integer(), integer(), map(), integer(), integer(), integer(), map(), map(), map()) -> map().
xav_a64_csp_blk_watches(Iv, P, Ni, Hm, Bid, Idx, J, Al, Want, M) ->
    case (P >= Ni) of
        true -> M;
        false ->
            Hr = al_map_get_or(Hm, xav_a64_csp_pk(Bid, P), nil),
            Wp = case (is_list(Hr) andalso Hr =/= []) of
                true -> xav_a64_csp_use_point(Hm, Bid, P, Idx, J, al_nth(0, Hr));
                false -> -1
            end,
            M1 = case ((is_list(Hr) andalso Hr =/= []) andalso (Wp > J)) of
                true ->
                    xav_list_fold(
                        fun(M2, Nm) -> Rt = xav_a64_csp_root(Al, Nm, 16),
                            case maps:is_key(Rt, Want) of
                                true -> al_put(M2, Wp, al_cons([avail, Rt], al_map_get_or(M2, Wp, nil)));
                                false -> M2
                            end end,
                        M,
                        xav_a64_csp_uses(al_at(Iv, P), nil)
                    );
                false -> M
            end,
            xav_a64_csp_blk_watches(Iv, al_wrap((P + 1)), Ni, Hm, Bid, Idx, J, Al, Want, M1)
    end.

%% Slot of a parameter location name: register `0..63` via xav-a64-csp-loc-slot, or GC frame slot `"g-OFF"` (`OFF >= 16`,
%% 8-byte aligned) returning `-OFF`, else `-1`.
% local
% -spec xav_a64_csp_param_loc_slot(string()) -> integer().
xav_a64_csp_param_loc_slot(S) ->
    R = xav_a64_csp_loc_slot(S),
    case (R >= 0) of
        true -> R;
        false -> case ((al_len(S) >= 4) andalso (al_sub(S, 0, 2) =:= "g-")) of
            true -> Ds = al_sub(S, 2, al_len(S)),
            case al_truthy(xav_a64_csp_digits_p(Ds, 0)) of
                true ->
                    Off = al_int(Ds),
                    case ((Off >= 16) andalso ((Off band 7) =:= 0)) of
                        true -> al_wrap((0 - Off));
                        false -> -1
                    end;
                false -> -1
            end;
            false -> -1
        end
    end.

%% True when `ins` is a closure-env capture load `(ldur-x 16 base off)` from the entry closure pointer `(e . 9)` at a
%% valid GC-traced closure-env slot offset (`off >= 36` and `(off - 36) % 8 == 0`).
% local
% -spec xav_a64_csp_clo_env_load_p(list(), list()) -> boolean().
xav_a64_csp_clo_env_load_p(St, Ins) ->
    case (al_car(Ins) =:= 'ldur-x') of
        true ->
            case (xav_i1(Ins) =:= 16) of
                true ->
                    case al_truthy(fixnump(xav_i2(Ins))) of
                        true ->
                            case al_truthy(fixnump(xav_i3(Ins))) of
                                true ->
                                    ((xav_i3(Ins) >= 36) andalso
                                        ((al_wrap((xav_i3(Ins) - 36)) band 7) =:= 0) andalso
                                        (xav_a64_csp_gtok(St, xav_i2(Ins), nil) =:= [e | 9]));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when runtime helper `sym` is in the exact allowlist of routines whose declared return type in `src/xa_air_rt*.aln`
%% is `(val)` in `x0` (excludes raw `i64`/`f64`/`ptr`/`void` helpers such as `rt_b_i64_bit_raw`, `rt_b_f64_vec_sum_u`,
%% `rt_b_f64_vec_dot_u`, `rt_b_error`, and `rt_alloc`).
% local
% -spec xav_a64_csp_rt_val_ret_p(any()) -> boolean().
xav_a64_csp_rt_val_ret_p(Sym) ->
    (is_list(Sym) andalso
        (not al_null(member(
            Sym,
            [
                "rt_add2",
                "rt_alloc_clo",
                "rt_b_add",
                "rt_b_append",
                "rt_b_append_file",
                "rt_b_apply",
                "rt_b_assoc",
                "rt_b_at",
                "rt_b_bits_to_f64",
                "rt_b_bytes_aes128_ecb_block",
                "rt_b_bytes_aes128_gcm_open",
                "rt_b_bytes_aes128_gcm_seal",
                "rt_b_bytes_aes256_gcm_open",
                "rt_b_bytes_aes256_gcm_seal",
                "rt_b_bytes_ascii_downcase",
                "rt_b_bytes_ascii_upcase",
                "rt_b_bytes_byte",
                "rt_b_bytes_chacha20_poly1305_open",
                "rt_b_bytes_chacha20_poly1305_seal",
                "rt_b_bytes_concat",
                "rt_b_bytes_crc32c",
                "rt_b_bytes_f32_at",
                "rt_b_bytes_f64_at",
                "rt_b_bytes_f64be_at",
                "rt_b_bytes_find_byte",
                "rt_b_bytes_find_byte_in",
                "rt_b_bytes_find_json_special",
                "rt_b_bytes_find_non_ascii",
                "rt_b_bytes_from_tvec",
                "rt_b_bytes_i64_at",
                "rt_b_bytes_keccak_absorb",
                "rt_b_bytes_keccak_f1600",
                "rt_b_bytes_keccak_f1600_4x",
                "rt_b_bytes_keccak_sponge",
                "rt_b_bytes_keccak_xof4x",
                "rt_b_bytes_patch_u32",
                "rt_b_bytes_scan_atom",
                "rt_b_bytes_sha384",
                "rt_b_bytes_sha512",
                "rt_b_bytes_skip_json_ws",
                "rt_b_bytes_skip_ws",
                "rt_b_bytes_to_f32_vec",
                "rt_b_bytes_to_f64_vec",
                "rt_b_bytes_to_i32_vec",
                "rt_b_bytes_to_i64_vec",
                "rt_b_bytes_u16_at",
                "rt_b_bytes_u16be_at",
                "rt_b_bytes_u32",
                "rt_b_bytes_u32_at",
                "rt_b_bytes_u32be_at",
                "rt_b_bytes_u56_at",
                "rt_b_bytes_u64",
                "rt_b_bytes_u64_at",
                "rt_b_bytes_write_file",
                "rt_b_bytes_xxh32",
                "rt_b_bytes_xxh64",
                "rt_b_bytes_xxh64_low",
                "rt_b_caar",
                "rt_b_cadr",
                "rt_b_car",
                "rt_b_cdar",
                "rt_b_cddr",
                "rt_b_cdr",
                "rt_b_char_code",
                "rt_b_char_code_at",
                "rt_b_cli_args",
                "rt_b_cons",
                "rt_b_crc32c_str",
                "rt_b_crc32c_u8_vec",
                "rt_b_elt",
                "rt_b_eq",
                "rt_b_equal",
                "rt_b_f32_beam_search",
                "rt_b_f32_beam_step",
                "rt_b_f32_vec_add",
                "rt_b_f32_vec_dot",
                "rt_b_f32_vec_dot_at",
                "rt_b_f32_vec_dot_batch",
                "rt_b_f32_vec_dot_rows",
                "rt_b_f32_vec_from_list",
                "rt_b_f32_vec_len",
                "rt_b_f32_vec_make",
                "rt_b_f32_vec_ref",
                "rt_b_f32_vec_rng_select",
                "rt_b_f32_vec_scale",
                "rt_b_f32_vec_set",
                "rt_b_f32_vec_sum",
                "rt_b_f32_vecp",
                "rt_b_f64",
                "rt_b_f64_add",
                "rt_b_f64_beam_merge",
                "rt_b_f64_beam_pop",
                "rt_b_f64_beam_reset",
                "rt_b_f64_beam_sort",
                "rt_b_f64_div",
                "rt_b_f64_eq",
                "rt_b_f64_gt",
                "rt_b_f64_lt",
                "rt_b_f64_mul",
                "rt_b_f64_sqrt",
                "rt_b_f64_sub",
                "rt_b_f64_to_bits",
                "rt_b_f64_to_int",
                "rt_b_f64_to_str",
                "rt_b_f64_vec_add",
                "rt_b_f64_vec_axpy",
                "rt_b_f64_vec_axpy_u",
                "rt_b_f64_vec_dot",
                "rt_b_f64_vec_dot_sel",
                "rt_b_f64_vec_filter_sel",
                "rt_b_f64_vec_from_list",
                "rt_b_f64_vec_len",
                "rt_b_f64_vec_make",
                "rt_b_f64_vec_mask_dot",
                "rt_b_f64_vec_mask_filter",
                "rt_b_f64_vec_mul",
                "rt_b_f64_vec_mul_add1",
                "rt_b_f64_vec_ref",
                "rt_b_f64_vec_scale",
                "rt_b_f64_vec_scale_u",
                "rt_b_f64_vec_scatter_add",
                "rt_b_f64_vec_scatter_add2",
                "rt_b_f64_vec_set",
                "rt_b_f64_vec_sum",
                "rt_b_f64_vecp",
                "rt_b_f64p",
                "rt_b_fd_close",
                "rt_b_fd_fallocate",
                "rt_b_fd_fallocate_keep_size",
                "rt_b_fd_fdatasync",
                "rt_b_fd_flock",
                "rt_b_fd_fsync_dir",
                "rt_b_fd_ftruncate",
                "rt_b_fd_mmap_len",
                "rt_b_fd_mmap_read_f32_vec",
                "rt_b_fd_mmap_read_f64_vec",
                "rt_b_fd_mmap_read_i32_vec",
                "rt_b_fd_mmap_read_i64",
                "rt_b_fd_mmap_read_i64_vec",
                "rt_b_fd_mmap_read_u8",
                "rt_b_fd_mmap_ro",
                "rt_b_fd_munmap",
                "rt_b_fd_open",
                "rt_b_fd_pread",
                "rt_b_fd_pread_u8",
                "rt_b_fd_pwrite",
                "rt_b_fd_pwrite_u8",
                "rt_b_fd_size",
                "rt_b_fd_write_append",
                "rt_b_force",
                "rt_b_format_program",
                "rt_b_format_sexp",
                "rt_b_funcall",
                "rt_b_functionp",
                "rt_b_future",
                "rt_b_futurep",
                "rt_b_fx_add",
                "rt_b_fx_div",
                "rt_b_fx_eq",
                "rt_b_fx_ge",
                "rt_b_fx_gt",
                "rt_b_fx_le",
                "rt_b_fx_lt",
                "rt_b_fx_mod",
                "rt_b_fx_mul",
                "rt_b_fx_sub",
                "rt_b_fx_sub_v",
                "rt_b_fxand",
                "rt_b_fxmulhi",
                "rt_b_fxor",
                "rt_b_fxshl",
                "rt_b_fxshr",
                "rt_b_fxxor",
                "rt_b_ge",
                "rt_b_gt",
                "rt_b_hmac_sha256",
                "rt_b_i32_vec_add",
                "rt_b_i32_vec_dot",
                "rt_b_i32_vec_filter_range",
                "rt_b_i32_vec_filter_sel",
                "rt_b_i32_vec_from_list",
                "rt_b_i32_vec_hist",
                "rt_b_i32_vec_len",
                "rt_b_i32_vec_make",
                "rt_b_i32_vec_mask_range",
                "rt_b_i32_vec_pack_cond",
                "rt_b_i32_vec_ref",
                "rt_b_i32_vec_set",
                "rt_b_i32_vec_sum",
                "rt_b_i32_vecp",
                "rt_b_i64_clz",
                "rt_b_i64_ctz",
                "rt_b_i64_popcnt",
                "rt_b_i64_vec_count_distinct_sel",
                "rt_b_i64_vec_ecc",
                "rt_b_i64_vec_from_list",
                "rt_b_i64_vec_hash_sum",
                "rt_b_i64_vec_len",
                "rt_b_i64_vec_make",
                "rt_b_i64_vec_ntt",
                "rt_b_i64_vec_pqmul",
                "rt_b_i64_vec_radix_part8",
                "rt_b_i64_vec_ref",
                "rt_b_i64_vec_set",
                "rt_b_i64_vec_sum",
                "rt_b_i64_vecp",
                "rt_b_int",
                "rt_b_le",
                "rt_b_len",
                "rt_b_length",
                "rt_b_list",
                "rt_b_list_to_vec",
                "rt_b_lt",
                "rt_b_make_map",
                "rt_b_make_pid",
                "rt_b_map_del",
                "rt_b_map_fold",
                "rt_b_map_from_pairs",
                "rt_b_map_get",
                "rt_b_map_get_raw",
                "rt_b_map_get_sym_raw",
                "rt_b_map_has",
                "rt_b_map_has_raw",
                "rt_b_map_has_sym_raw",
                "rt_b_map_keys",
                "rt_b_map_len",
                "rt_b_map_merge",
                "rt_b_map_new",
                "rt_b_map_put",
                "rt_b_mapp",
                "rt_b_member",
                "rt_b_mmap_file",
                "rt_b_monitor",
                "rt_b_mul",
                "rt_b_node_connect",
                "rt_b_node_listen",
                "rt_b_not",
                "rt_b_nth",
                "rt_b_null",
                "rt_b_num_eq",
                "rt_b_number_to_string",
                "rt_b_numberp",
                "rt_b_pairp",
                "rt_b_par_run",
                "rt_b_parse_lisp",
                "rt_b_pfold",
                "rt_b_pidp",
                "rt_b_pmap",
                "rt_b_pmap_vec",
                "rt_b_print",
                "rt_b_print_err",
                "rt_b_print_str",
                "rt_b_print_err_str",
                "rt_b_proc_read_line",
                "rt_b_proc_spawn",
                "rt_b_proc_wait",
                "rt_b_proc_write",
                "rt_b_put",
                "rt_b_read_file",
                "rt_b_read_line",
                "rt_b_recv",
                "rt_b_recv_deadline",
                "rt_b_recv_mbox_raw",
                "rt_b_recv_stash_put",
                "rt_b_recv_stash_take",
                "rt_b_recv_timeout",
                "rt_b_reverse",
                "rt_b_self",
                "rt_b_send",
                "rt_b_sha256",
                "rt_b_shm_ring_attach",
                "rt_b_shm_ring_call",
                "rt_b_shm_ring_close",
                "rt_b_slice",
                "rt_b_slice_eq",
                "rt_b_slice_len",
                "rt_b_slice_ref",
                "rt_b_slice_to_string",
                "rt_b_slice_to_symbol",
                "rt_b_slicep",
                "rt_b_spawn",
                "rt_b_str",
                "rt_b_strbuf_clear",
                "rt_b_strbuf_len",
                "rt_b_strbuf_new",
                "rt_b_strbuf_push_backref",
                "rt_b_strbuf_push_byte",
                "rt_b_strbuf_push_f32",
                "rt_b_strbuf_push_f64",
                "rt_b_strbuf_push_i64",
                "rt_b_strbuf_push_slice",
                "rt_b_strbuf_push_str",
                "rt_b_strbuf_push_u16",
                "rt_b_strbuf_push_u32",
                "rt_b_strbuf_push_u56",
                "rt_b_strbuf_push_u64",
                "rt_b_strbuf_to_str",
                "rt_b_strbufp",
                "rt_b_string_append",
                "rt_b_string_downcase",
                "rt_b_string_eq_at",
                "rt_b_string_find",
                "rt_b_string_join",
                "rt_b_string_length",
                "rt_b_string_ref",
                "rt_b_string_to_number",
                "rt_b_string_to_symbol",
                "rt_b_stringp",
                "rt_b_sub",
                "rt_b_substring",
                "rt_b_sym",
                "rt_b_symbol_to_string",
                "rt_b_symbolp",
                "rt_b_sys_argv",
                "rt_b_sys_exec",
                "rt_b_sys_fd_read_bytes",
                "rt_b_sys_fd_read_exact_ptr",
                "rt_b_sys_fd_read_ptr",
                "rt_b_sys_fd_write_bytes",
                "rt_b_sys_fd_write_ptr",
                "rt_b_sys_getcwd",
                "rt_b_sys_lstat",
                "rt_b_sys_mkdir",
                "rt_b_sys_random_bytes",
                "rt_b_sys_readdir",
                "rt_b_sys_readlink",
                "rt_b_sys_rename",
                "rt_b_sys_stat",
                "rt_b_sys_time_ns",
                "rt_b_sys_unlink",
                "rt_b_sys_wall_seconds",
                "rt_b_u8_vec_adc_rows",
                "rt_b_u8_vec_copy_str",
                "rt_b_u8_vec_find",
                "rt_b_u8_vec_from_list",
                "rt_b_u8_vec_hamming_rows",
                "rt_b_u8_vec_len",
                "rt_b_u8_vec_make",
                "rt_b_u8_vec_ref",
                "rt_b_u8_vec_set",
                "rt_b_u8_vec_sum",
                "rt_b_u8_vecp",
                "rt_b_unix_accept",
                "rt_b_unix_close",
                "rt_b_unix_connect",
                "rt_b_unix_listen",
                "rt_b_unix_read_line",
                "rt_b_unix_read_line_bounded",
                "rt_b_unix_write",
                "rt_b_unix_write_bounded",
                "rt_b_uring_batch_pread_u8",
                "rt_b_uring_batch_pwrite_sync",
                "rt_b_uring_close",
                "rt_b_uring_open",
                "rt_b_uring_probe",
                "rt_b_uring_ring_pread_u8",
                "rt_b_uring_ring_pwrite_sync",
                "rt_b_vec",
                "rt_b_vec_len",
                "rt_b_vec_make",
                "rt_b_vec_ref",
                "rt_b_vec_set",
                "rt_b_vecp",
                "rt_b_vecx_append",
                "rt_b_vecx_drop",
                "rt_b_vecx_push",
                "rt_b_vecx_sub",
                "rt_b_vecx_tail",
                "rt_b_vecx_take",
                "rt_b_write_elf_raw",
                "rt_b_write_file",
                "rt_b_write_stdout",
                "rt_b_xa_jit_call",
                "rt_b_xa_jit_sandbox",
                "rt_b_xa_jit_sandbox_isolated",
                "rt_b_xa_jit_sandbox_stats",
                "rt_b_xa_try",
                "rt_call_clo",
                "rt_div2",
                "rt_i64_to_val",
                "rt_mod2",
                "rt_mul2",
                "rt_neg",
                "rt_sub2"
            ]
        )))).

%% True when `r` is caller-saved (`< 19`) and every SSA name in `ns` is also held in a root register (`x19..x22`) of `st`
%% (so refining `r` to constant nil/t cannot lose any live root).
% local
% -spec xav_a64_csp_held_elsewhere_p(list(), integer(), list()) -> boolean().
xav_a64_csp_held_elsewhere_p(St, R, Ns) ->
    case (R < 19) of
        true ->
            xav_list_fold(
                fun(Ok, Nm) -> case al_truthy(Ok) of true -> xav_a64_csp_reg_has_other_p(St, 19, 23, -1, Nm); false -> nil end end,
                true,
                Ns
            );
        false -> nil
    end.

%% True when any GPR in `[i, e)` other than `skip` holds SSA name `nm`.
% local
% -spec xav_a64_csp_reg_has_other_p(list(), integer(), integer(), integer(), any()) -> boolean().
xav_a64_csp_reg_has_other_p(St, I, E, Skip, Nm) ->
    case (I >= E) of
        true -> nil;
        false -> case ((not (I =:= Skip)) andalso al_truthy(xav_a64_csp_tok_has_p(al_at(St, I), Nm))) of
            true -> true;
            false -> xav_a64_csp_reg_has_other_p(St, al_wrap((I + 1)), E, Skip, Nm)
        end
    end.

%% True when machine block `b` is a short edge-store/trampoline block (`<= 3` instructions ending in unconditional `b`).
% local
% -spec xav_a64_csp_edge_blk_p(list(), list(), integer()) -> boolean().
xav_a64_csp_edge_blk_p(V, Cfg, B) ->
    Bs = al_at(al_at(Cfg, 0), B),
    Be = al_at(al_at(Cfg, 1), B),
    ((Be > Bs) andalso
        (al_wrap((Be - Bs)) =< 3) andalso
        (al_car(al_at(V, al_wrap((Be - 1)))) =:= b)).

%% Refine GPR `r` in `st` to constant `(k . k)` along a proven equality edge when `r` is not a frame address or
%% clobbered/stale, and either `r` is unnamed/non-GC-safe or (`edge-p` and `r < 19`) `k` is nil/t (`7`/`15`) and
%% `r`'s SSA names are dead at `bid` or still held in a root register.
% local
% -spec xav_a64_csp_refine_const(list(), integer(), integer(), list(), integer(), boolean()) -> list().
xav_a64_csp_refine_const(St, R, K, Ax, Bid, EdgeP) ->
    case ((R < 0) orelse (R >= 31)) of
        true -> St;
        false ->
            Cur = al_at(St, R),
            Gcs = al_at(Ax, 8),
            case (al_truthy(xav_a64_csp_frame_tok_p(Cur)) orelse (Cur =:= clob) orelse (Cur =:= stale)) of
                true -> St;
                false -> case (not al_truthy(xav_a64_csp_gc_safe_p(Cur, Gcs))) of
                    true -> al_put(St, R, al_cons(k, K));
                    false -> case (al_truthy(EdgeP) andalso
                        (R < 19) andalso
                        ((K =:= 7) orelse (K =:= 15)) andalso
                        (al_truthy(xav_a64_csp_tok_dead_at_p(Cur, Ax, Bid)) orelse
                            al_truthy(xav_a64_csp_held_elsewhere_p(St, R, xav_a64_csp_tnames(Cur))))) of
                        true -> al_put(St, R, al_cons(k, K));
                        false -> St
                    end
                end
            end
    end.

%% Refine a register (and both inputs of a preceding `orr-r`) on a proven zero-tag (`(r & 7) == 0`) edge.
% local
% -spec xav_a64_csp_refine_tag0_pair(list(), list(), integer(), integer(), integer(), map()) -> list().
xav_a64_csp_refine_tag0_pair(St, V, Ps, Idx, R, Gcs) ->
    S1 = xav_a64_csp_refine_tag0(St, R, Gcs),
    case (Idx > Ps) of
        true ->
            P2 = al_at(V, al_wrap((Idx - 1))),
            case ((al_car(P2) =:= 'orr-r') andalso
                (xav_i1(P2) =:= R) andalso
                al_truthy(fixnump(xav_i2(P2))) andalso
                al_truthy(fixnump(xav_i3(P2)))) of
                true -> xav_a64_csp_refine_tag0(xav_a64_csp_refine_tag0(S1, xav_i2(P2), Gcs), xav_i3(P2), Gcs);
                false -> S1
            end;
        false -> S1
    end.

%% Target AIR block id of `b` (or of its single unconditional `(b L)` target when `b` is a 1-instruction trampoline).
% local
% -spec xav_a64_csp_tramp_bid(list(), list(), list(), integer(), integer()) -> integer().
xav_a64_csp_tramp_bid(V, Cfg, Ax, B, Bid) ->
    Bs = al_at(al_at(Cfg, 0), B),
    Be = al_at(al_at(Cfg, 1), B),
    Su = al_at(al_at(Cfg, 3), B),
    case ((al_wrap((Be - Bs)) =:= 1) andalso
        (al_car(al_at(V, Bs)) =:= b) andalso
        (is_list(Su) andalso Su =/= []) andalso
        al_null(al_cdr(Su))) of
        true ->
            S2 = al_at(al_at(Cfg, 0), al_car(Su)),
            Tw = al_at(al_at(Ax, 2), S2),
            case (is_tuple(Tw) andalso element(1, Tw) =:= al_vec) of
                true -> al_at(Tw, 0);
                false -> Bid
            end;
        false -> Bid
    end.

%% Path-sensitive constant and tag-000 refinement on CFG edge `p -> b` from predecessor `p`'s terminating branch:
%% `cbz`/`cbnz` proves `r == 0` on the zero edge (and `(src & 7) == 0` after `and-bm r src 0 2`); `cmp-i r K` +
%% `bcond eq/ne` proves `r == K` on the equal edge; `tst-bm r 0 2` + `bcond eq/ne` proves `(r & 7) == 0` on the
%% zero-tag edge (and both inputs of a preceding `orr-r`).
% local
% -spec xav_a64_csp_edge_refine(list(), list(), list(), integer(), integer(), list(), integer()) -> list().
xav_a64_csp_edge_refine(St, V, Cfg, P, B, Ax, Bid) ->
    Ps = al_at(al_at(Cfg, 0), P),
    Pe = al_at(al_at(Cfg, 1), P),
    Bs = al_at(al_at(Cfg, 0), B),
    Li = case (Pe > Ps) of
        true -> al_at(V, al_wrap((Pe - 1)));
        false -> nil
    end,
    Op = case (is_list(Li) andalso Li =/= []) of
        true -> al_car(Li);
        false -> nil
    end,
    Tgt = case (is_list(Li) andalso Li =/= []) of
        true -> xav_a64_csp_br_tgt(Li);
        false -> nil
    end,
    Blbl = case (al_car(al_at(V, Bs)) =:= lbl) of
        true -> xav_i1(al_at(V, Bs));
        false -> nil
    end,
    Taken = ((not (Tgt =:= nil orelse Tgt =:= [])) andalso
        (not (Blbl =:= nil orelse Blbl =:= [])) andalso
        (Tgt =:= Blbl)),
    Fall = (B =:= al_wrap((P + 1))),
    Bid2 = xav_a64_csp_tramp_bid(V, Cfg, Ax, B, Bid),
    Gcs = al_at(Ax, 8),
    case ((Li =:= nil orelse Li =:= []) orelse (al_truthy(Taken) andalso al_truthy(Fall))) of
        true -> St;
        false -> case ((((Op =:= cbz) andalso al_truthy(Taken)) orelse ((Op =:= cbnz) andalso al_truthy(Fall))) andalso
            al_truthy(fixnump(xav_i1(Li)))) of
            true -> R = xav_i1(Li),
            S1 = xav_a64_csp_refine_const(St, R, 0, Ax, Bid2, xav_a64_csp_edge_blk_p(V, Cfg, B)),
            case (al_wrap((Pe - 1)) > Ps) of
                true ->
                    Prev = al_at(V, al_wrap((Pe - 2))),
                    case ((al_car(Prev) =:= 'and-bm') andalso
                        (xav_i1(Prev) =:= R) andalso
                        al_truthy(fixnump(xav_i2(Prev))) andalso
                        (xav_i3(Prev) =:= 0) andalso
                        (xav_i4(Prev) =:= 2)) of
                        true -> xav_a64_csp_refine_tag0_pair(S1, V, Ps, al_wrap((Pe - 2)), xav_i2(Prev), Gcs);
                        false -> S1
                    end;
                false -> S1
            end;
            false -> case ((Op =:= bcond) andalso (al_wrap((Pe - 1)) > Ps)) of
                true -> Prev_1 = al_at(V, al_wrap((Pe - 2))),
                Cc = xav_i1(Li),
                case ((al_car(Prev_1) =:= 'cmp-i') andalso
                    al_truthy(fixnump(xav_i1(Prev_1))) andalso
                    al_truthy(fixnump(xav_i2(Prev_1))) andalso
                    ((al_truthy(Taken) andalso (Cc =:= "eq")) orelse (al_truthy(Fall) andalso (Cc =:= "ne")))) of
                    true -> R_1 = xav_i1(Prev_1),
                    K = xav_i2(Prev_1),
                    S1_1 = xav_a64_csp_refine_const(St, R_1, K, Ax, Bid2, xav_a64_csp_edge_blk_p(V, Cfg, B)),
                    case ((K =:= 0) andalso (al_wrap((Pe - 2)) > Ps)) of
                        true ->
                            P2 = al_at(V, al_wrap((Pe - 3))),
                            case ((al_car(P2) =:= 'and-bm') andalso
                                (xav_i1(P2) =:= R_1) andalso
                                al_truthy(fixnump(xav_i2(P2))) andalso
                                (xav_i3(P2) =:= 0) andalso
                                (xav_i4(P2) =:= 2)) of
                                true -> xav_a64_csp_refine_tag0_pair(S1_1, V, Ps, al_wrap((Pe - 3)), xav_i2(P2), Gcs);
                                false -> S1_1
                            end;
                        false -> S1_1
                    end;
                    false -> case ((al_car(Prev_1) =:= 'tst-bm') andalso
                        al_truthy(fixnump(xav_i1(Prev_1))) andalso
                        (xav_i2(Prev_1) =:= 0) andalso
                        (xav_i3(Prev_1) =:= 2) andalso
                        ((al_truthy(Taken) andalso (Cc =:= "eq")) orelse (al_truthy(Fall) andalso (Cc =:= "ne")))) of
                        true -> xav_a64_csp_refine_tag0_pair(St, V, Ps, al_wrap((Pe - 2)), xav_i1(Prev_1), Gcs);
                        false -> St
                    end
                end;
                false -> St
            end
        end
    end.

%% True when AIR block `bid` is a pure trap block (terminator is `trap`).
% local
% -spec xav_a64_csp_trap_blk_p(list(), integer()) -> boolean().
xav_a64_csp_trap_blk_p(Af, Bid) ->
    B = al_at(al_at(Af, 10), Bid),
    Term = al_at(B, 4),
    ((is_list(Term) andalso Term =/= []) andalso (al_nth(1, Term) =:= "trap")).

%% Find the single source variable of `(l.eq (l.and (l.val.bits X) (i 7)) (i 0))` defining `cond-nm` in block `b`, or nil.
% local
% -spec xav_a64_csp_fix_guard_var(list(), string(), string()) -> any().
xav_a64_csp_fix_guard_var(B, CondNm, WantOp) ->
    Defs = xav_list_fold(
        fun(M, Pi) -> case (al_pairp(al_nth(0, Pi)) andalso al_pairp(al_car(al_nth(0, Pi)))) of
                true -> al_put(M, al_car(al_car(al_nth(0, Pi))), Pi);
                false -> M
            end end,
        #{},
        al_at(B, 3)
    ),
    P1 = al_map_get_or(Defs, CondNm, nil),
    case ((is_list(P1) andalso P1 =/= []) andalso
        (al_nth(1, P1) =:= WantOp) andalso
        (xav_list_len(al_nth(2, P1)) =:= 2) andalso
        is_atom(al_nth(0, al_nth(2, P1))) andalso
        (al_nth(1, al_nth(2, P1)) =:= [i, 0])) of
        true ->
            P2 = al_map_get_or(Defs, al_str(al_nth(0, al_nth(2, P1))), nil),
            case ((is_list(P2) andalso P2 =/= []) andalso
                (al_nth(1, P2) =:= "l.and") andalso
                (xav_list_len(al_nth(2, P2)) =:= 2) andalso
                is_atom(al_nth(0, al_nth(2, P2))) andalso
                (al_nth(1, al_nth(2, P2)) =:= [i, 7])) of
                true ->
                    P3 = al_map_get_or(Defs, al_str(al_nth(0, al_nth(2, P2))), nil),
                    case ((is_list(P3) andalso P3 =/= []) andalso
                        (al_nth(1, P3) =:= "l.val.bits") andalso
                        (xav_list_len(al_nth(2, P3)) =:= 1) andalso
                        is_atom(al_nth(0, al_nth(2, P3)))) of
                        true -> al_str(al_nth(0, al_nth(2, P3)));
                        false -> al_str(al_nth(0, al_nth(2, P2)))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Walk the straight-line dominator guard chain from block `bid` (at most `fuel` steps) and mark every value proven
%% `(X & 7) == 0` by a trap guard as `b1` (pointer-free fixnum) in `m`.
% local
% -spec xav_a64_csp_entry_fix_names(list(), map(), integer(), integer(), map()) -> map().
xav_a64_csp_entry_fix_names(Af, Eqv, Bid, Fuel, M) ->
    case ((Fuel =< 0) orelse (Bid < 0) orelse (Bid >= al_at(Af, 6))) of
        true -> M;
        false ->
            B = al_at(al_at(Af, 10), Bid),
            Term = al_at(B, 4),
            Es = al_at(al_at(Af, 7), Bid),
            case ((is_list(Term) andalso Term =/= []) andalso
                (al_nth(1, Term) =:= "br") andalso
                (xav_list_len(Es) =:= 2) andalso
                al_pairp(al_nth(2, Term)) andalso
                is_atom(al_nth(0, al_nth(2, Term)))) of
                true ->
                    T0 = al_car(al_nth(0, Es)),
                    T1 = al_car(al_nth(1, Es)),
                    Cn = al_str(al_nth(0, al_nth(2, Term))),
                    case (al_truthy(xav_a64_csp_trap_blk_p(Af, T1)) andalso
                        (not al_truthy(xav_a64_csp_trap_blk_p(Af, T0)))) of
                        true -> V = xav_a64_csp_fix_guard_var(B, Cn, "l.eq"),
                        xav_a64_csp_entry_fix_names(
                            Af,
                            Eqv,
                            T0,
                            al_wrap((Fuel - 1)),
                            case is_list(V) of
                                true -> al_put(M, xav_a64_csp_root(Eqv, V, 16), tag0);
                                false -> M
                            end
                        );
                        false -> case (al_truthy(xav_a64_csp_trap_blk_p(Af, T0)) andalso
                            (not al_truthy(xav_a64_csp_trap_blk_p(Af, T1)))) of
                            true -> V_1 = xav_a64_csp_fix_guard_var(B, Cn, "l.ne"),
                            xav_a64_csp_entry_fix_names(
                                Af,
                                Eqv,
                                T1,
                                al_wrap((Fuel - 1)),
                                case is_list(V_1) of
                                    true -> al_put(M, xav_a64_csp_root(Eqv, V_1, 16), tag0);
                                    false -> M
                                end
                            );
                            false -> M
                        end
                    end;
                false -> M
            end
    end.

%% Token of `(csel rd rn rm cc)` from operand tokens `a` and `b` (depth-1 `csel` token only when at least one operand
%% carries a value name, else `tjoin` so loop fixpoints cannot oscillate).
% local
% -spec xav_a64_csp_csel_tok(any(), any(), map()) -> any().
xav_a64_csp_csel_tok(A, B, Gcs) ->
    case (al_truthy(xav_a64_csp_frame_tok_p(A)) orelse al_truthy(xav_a64_csp_frame_tok_p(B))) of
        true -> fpu;
        false -> case (al_truthy(xav_a64_csp_tc_tok_p(A)) orelse al_truthy(xav_a64_csp_tc_tok_p(B))) of
            true -> tcu;
            false -> case ((A =:= clob) orelse (B =:= clob)) of
                true -> clob;
                false -> case ((A =:= stale) orelse (B =:= stale)) of
                    true -> stale;
                    false -> case (A =:= B) of
                        true -> A;
                        false -> case (((is_list(A) andalso A =/= []) andalso (al_car(A) =:= csel)) orelse
                            ((is_list(B) andalso B =/= []) andalso (al_car(B) =:= csel))) of
                            true -> xav_a64_csp_tjoin(A, B, Gcs);
                            false -> case (al_pairp(xav_a64_csp_tnames(A)) orelse al_pairp(xav_a64_csp_tnames(B))) of
                                true -> [csel, A, B];
                                false -> xav_a64_csp_tjoin(A, B, Gcs)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Def-map entries for `dup` ranges (and shrink-wrapped loop-header copies of `[4, pp)`) that copy a single-result
%% `l.load (type val)` instruction: the copied `ldur-x`/`ldr-x` defines a weak token of the AIR load's destination so
%% joins with the hot path preserve GC-safety.
% local
% -spec xav_a64_csp_dup_val_defs(list(), list(), list(), map(), map(), integer(), integer()) -> map().
xav_a64_csp_dup_val_defs(Af, V, Ov, Eqv, Dm, J, N) ->
    Dm1 = xav_a64_csp_dup_val_defs_loop(Af, V, Ov, Eqv, Dm, J, N),
    xav_a64_csp_sw_val_defs(Af, V, Dm1, N).

%% Loop of xav-a64-csp-dup-val-defs over `dup` ranges in v[j, n).
% local
% -spec xav_a64_csp_dup_val_defs_loop(list(), list(), list(), map(), map(), integer(), integer()) -> map().
xav_a64_csp_dup_val_defs_loop(Af, V, Ov, Eqv, Dm, J, N) ->
    case (J >= N) of
        true -> Dm;
        false ->
            Ow = al_at(Ov, J),
            Ins = al_at(V, J),
            Pi = case ((is_tuple(Ow) andalso element(1, Ow) =:= al_vec) andalso
                (al_at(Ow, 2) =:= "dup") andalso
                al_truthy(member(al_car(Ins), ['ldur-x', 'ldr-x']))) of
                true -> xav_a64_csp_air_ins(Af, al_at(Ow, 0), al_at(Ow, 1));
                false -> nil
            end,
            xav_a64_csp_dup_val_defs_loop(
                Af,
                V,
                Ov,
                Eqv,
                case ((is_list(Pi) andalso Pi =/= []) andalso
                    (al_nth(1, Pi) =:= "l.load") andalso
                    al_pairp(al_nth(0, Pi)) andalso
                    al_null(al_cdr(al_nth(0, Pi))) andalso
                    (al_cdr(al_car(al_nth(0, Pi))) =:= "val") andalso
                    al_truthy(fixnump(xav_i1(Ins))) andalso
                    (xav_i1(Ins) >= 0) andalso
                    (xav_i1(Ins) < 31) andalso
                    (not maps:is_key(J, Dm))) of
                    true ->
                        Rt = xav_a64_csp_root(Eqv, al_car(al_car(al_nth(0, Pi))), 16),
                        al_put(Dm, J, [[al_cons(w, Rt) | [xav_i1(Ins)]]]);
                    false -> Dm
                end,
                al_wrap((J + 1)),
                N
            )
    end.

%% Index of the first `(stp-pre 29 30 31 -2)` in v[i, n), or -1.
% local
% -spec xav_a64_csp_find_push(list(), integer(), integer()) -> integer().
xav_a64_csp_find_push(V, I, N) ->
    case (I >= N) of
        true -> -1;
        false -> case (al_at(V, I) =:= ['stp-pre', 29, 30, 31, -2]) of
            true -> I;
            false -> xav_a64_csp_find_push(V, al_wrap((I + 1)), N)
        end
    end.

%% Index of the first unconditional `(b L)` in v[i, hi), or -1.
% local
% -spec xav_a64_csp_find_b(list(), integer(), integer()) -> integer().
xav_a64_csp_find_b(V, I, Hi) ->
    case (I >= Hi) of
        true -> -1;
        false -> case (al_car(al_at(V, I)) =:= b) of
            true -> I;
            false -> xav_a64_csp_find_b(V, al_wrap((I + 1)), Hi)
        end
    end.

%% Index of `(lbl L)` in v[i, n), or -1.
% local
% -spec xav_a64_csp_find_lbl(list(), integer(), integer(), any()) -> integer().
xav_a64_csp_find_lbl(V, I, N, Lbl) ->
    case (I >= N) of
        true -> -1;
        false -> case ((al_car(al_at(V, I)) =:= lbl) andalso (xav_i1(al_at(V, I)) =:= Lbl)) of
            true -> I;
            false -> xav_a64_csp_find_lbl(V, al_wrap((I + 1)), N, Lbl)
        end
    end.

%% Map `offset -> val-root-name` for every `val`-anchored `(ldur-x r base off)` in the shrink-wrap prefix v[i, pp).
% local
% -spec xav_a64_csp_sw_prefix_loads(list(), list(), map(), integer(), integer(), map()) -> map().
xav_a64_csp_sw_prefix_loads(Af, V, Dm, I, Pp, M) ->
    case (I >= Pp) of
        true -> M;
        false ->
            Ins = al_at(V, I),
            Ws = al_map_get_or(Dm, I, nil),
            Vt = al_at(Af, 3),
            xav_a64_csp_sw_prefix_loads(
                Af,
                V,
                Dm,
                al_wrap((I + 1)),
                Pp,
                case ((al_car(Ins) =:= 'ldur-x') andalso
                    al_truthy(fixnump(xav_i3(Ins))) andalso
                    (is_list(Ws) andalso Ws =/= []) andalso
                    al_pairp(al_car(al_car(Ws))) andalso
                    (al_map_get_or(Vt, al_cdr(al_car(al_car(Ws))), "") =:= "val")) of
                    true -> al_put(M, xav_i3(Ins), al_cdr(al_car(al_car(Ws))));
                    false -> M
                end
            )
    end.

%% Bind unanchored `(ldur-x r base off)` instructions in a shrink-wrapped loop header v[i, ji) whose offset matches a
%% `val`-anchored load in `[4, pp)` (the loop header is a shrink-wrap copy of `[4, pp)` jumping into `join_lbl`).
% local
% -spec xav_a64_csp_sw_hdr_loads(list(), map(), map(), integer(), integer()) -> map().
xav_a64_csp_sw_hdr_loads(V, Om, Dm, I, Ji) ->
    case (I >= Ji) of
        true -> Dm;
        false ->
            Ins = al_at(V, I),
            Rt = case ((al_car(Ins) =:= 'ldur-x') andalso
                al_truthy(fixnump(xav_i3(Ins))) andalso
                (not maps:is_key(I, Dm)) andalso
                al_truthy(fixnump(xav_i1(Ins))) andalso
                (xav_i1(Ins) >= 0) andalso
                (xav_i1(Ins) < 31)) of
                true -> al_map_get_or(Om, xav_i3(Ins), nil);
                false -> nil
            end,
            xav_a64_csp_sw_hdr_loads(
                V,
                Om,
                case is_list(Rt) of
                    true -> al_put(Dm, I, [[al_cons(w, Rt) | [xav_i1(Ins)]]]);
                    false -> Dm
                end,
                al_wrap((I + 1)),
                Ji
            )
    end.

%% Add weak `val` defs symmetrically between the shrink-wrap prefix `[4, pp)` and loop-header copy `[bi+1, ji)`.
% local
% -spec xav_a64_csp_sw_val_defs(list(), list(), map(), integer()) -> map().
xav_a64_csp_sw_val_defs(Af, V, Dm, N) ->
    Pp = xav_a64_csp_find_push(V, 0, N),
    case (Pp =< 4) of
        true -> Dm;
        false ->
            Bi = xav_a64_csp_find_b(
                V,
                Pp,
                case (al_wrap((Pp + 100)) < N) of
                    true -> al_wrap((Pp + 100));
                    false -> N
                end
            ),
            Ji = case (Bi >= 0) of
                true -> xav_a64_csp_find_lbl(V, al_wrap((Bi + 1)), N, xav_i1(al_at(V, Bi)));
                false -> -1
            end,
            case ((Bi >= 0) andalso (Ji > al_wrap((Bi + 1))) andalso (al_wrap((Ji - Bi)) < 256)) of
                true ->
                    Om1 = xav_a64_csp_sw_prefix_loads(Af, V, Dm, 4, Pp, #{}),
                    Om2 = xav_a64_csp_sw_prefix_loads(Af, V, Dm, al_wrap((Bi + 1)), Ji, #{}),
                    Dm1 = case (al_len(Om1) > 0) of
                        true -> xav_a64_csp_sw_hdr_loads(V, Om1, Dm, al_wrap((Bi + 1)), Ji);
                        false -> Dm
                    end,
                    case (al_len(Om2) > 0) of
                        true -> xav_a64_csp_sw_hdr_loads(V, Om2, Dm1, 4, Pp);
                        false -> Dm1
                    end;
                false -> Dm
            end
    end.

%% Collect all rename chains from block `x` to `bid` (both direct edges and paths through codeless/0-inst blocks):
%% fast path when `x` has a direct edge to `bid` (instant `nil` when `bid` has no params; 1-hop codeless check else),
%% else BFS up to 16 visits.
% local
% -spec xav_a64_csp_edge_paths(list(), integer(), integer()) -> any().
xav_a64_csp_edge_paths(Ax, X, Bid) ->
    Af = al_at(Ax, 0),
    Es = al_at(al_at(Af, 7), X),
    Hit = xav_a64_csp_alist(Bid, Es),
    Bps = al_at(al_at(al_at(Af, 10), Bid), 2),
    case ((is_list(Hit) andalso Hit =/= []) andalso (Bps =:= nil orelse Bps =:= [])) of
        true -> [nil];
        false -> case (is_list(Hit) andalso Hit =/= []) of
            true -> D1 = [xav_a64_csp_edges_ren(Ax, Es, Bid)],
            Found = xav_list_fold(
                fun(Acc, E2) -> U = al_car(E2),
                    case ((U =:= Bid) orelse
                        (not (al_truthy(xav_a64_csp_codeless_p(Ax, U, 0)) orelse
                            (al_len(al_at(al_at(al_at(Af, 10), U), 6)) =:= 0)))) of
                        true -> Acc;
                        false ->
                            Es2 = al_at(al_at(Af, 7), U),
                            case al_pairp(xav_a64_csp_alist(Bid, Es2)) of
                                true -> al_cons([xav_a64_csp_edges_ren(Ax, Es, U), xav_a64_csp_edges_ren(Ax, Es2, Bid)], Acc);
                                false -> Acc
                            end
                    end end,
                [D1],
                Es
            ),
            case al_null(al_cdr(Found)) of
                true -> D1;
                false -> [xav_a64_csp_merge_ren_chains(Found, nil)]
            end;
            false -> Found0 = xav_a64_csp_edge_bfs_all(Ax, Bid, [X], nil, al_put(#{}, X, [-1]), 0, nil, nil),
            Found_1 = case (Found0 =:= nil orelse Found0 =:= []) of
                true -> xav_a64_csp_edge_bfs_all(Ax, Bid, [X], nil, al_put(#{}, X, [-1]), 0, nil, true);
                false -> Found0
            end,
            case (Found_1 =:= nil orelse Found_1 =:= []) of
                true -> none;
                false -> case al_null(al_cdr(Found_1)) of
                    true -> al_car(Found_1);
                    false -> [xav_a64_csp_merge_ren_chains(Found_1, nil)]
                end
            end
        end
    end.

%% True when AIR block `u` is a pure branch-only block (only pure comparison/bit-test/const ops and `br`/`jump`
%% terminator) that jump-threading can legally skip on an edge.
% local
% -spec xav_a64_csp_pure_br_blk_p(list(), integer()) -> boolean().
xav_a64_csp_pure_br_blk_p(Af, U) ->
    B = al_at(al_at(Af, 10), U),
    Term = al_at(B, 4),
    case (is_list(Term) andalso Term =/= []) of
        true ->
            case al_truthy(member(al_nth(1, Term), ["br", "jump"])) of
                true ->
                    xav_list_fold(
                        fun(Ok, Pi) -> case al_truthy(Ok) of
                                true ->
                                    member(
                                        al_nth(1, Pi),
                                        [
                                            "l.val.bits",
                                            "l.fix.word",
                                            "l.and",
                                            "l.or",
                                            "l.xor",
                                            "l.eq",
                                            "l.ne",
                                            "l.lt",
                                            "l.le",
                                            "l.gt",
                                            "l.ge",
                                            "l.ult",
                                            "l.ule",
                                            "l.ugt",
                                            "l.uge",
                                            "h.is",
                                            "h.const"
                                        ]
                                    );
                                false -> nil
                            end end,
                        true,
                        al_at(B, 3)
                    );
                false -> nil
            end;
        false -> nil
    end.

%% BFS collecting all paths from `cur` to `bid` through codeless (or when `br-ok`, pure branch-only) blocks onto `acc`.
% local
% -spec xav_a64_csp_edge_bfs_all(list(), integer(), list(), list(), map(), integer(), list(), boolean()) -> list().
xav_a64_csp_edge_bfs_all(Ax, Bid, Cur, Nxt, Par, K, Acc, BrOk) ->
    case ((Cur =:= nil orelse Cur =:= []) andalso (Nxt =:= nil orelse Nxt =:= [])) of
        true -> Acc;
        false -> case (Cur =:= nil orelse Cur =:= []) of
            true -> xav_a64_csp_edge_bfs_all(Ax, Bid, lists:reverse(Nxt), nil, Par, K, Acc, BrOk);
            false -> case (K > case al_truthy(BrOk) of
                true -> 8;
                false -> 16
            end) of
                true -> Acc;
                false -> Af = al_at(Ax, 0),
                U = al_car(Cur),
                Es = al_at(al_at(Af, 7), U),
                Hit = xav_a64_csp_alist(Bid, Es),
                Acc1 = case (is_list(Hit) andalso Hit =/= []) of
                    true -> al_cons(xav_a64_csp_edge_chain(Ax, Par, U, [xav_a64_csp_edges_ren(Ax, Es, Bid)]), Acc);
                    false -> Acc
                end,
                R = xav_list_fold(
                    fun(A, E2) -> V2 = al_car(E2),
                        case ((V2 =:= Bid) orelse
                            maps:is_key(V2, al_car(A)) orelse
                            (not (al_truthy(xav_a64_csp_codeless_p(Ax, V2, 0)) orelse
                                (al_len(al_at(al_at(al_at(Af, 10), V2), 6)) =:= 0) orelse
                                (al_truthy(BrOk) andalso
                                    al_pairp(al_at(al_at(al_at(Af, 10), V2), 2)) andalso
                                    al_truthy(xav_a64_csp_pure_br_blk_p(Af, V2)))))) of
                            true -> A;
                            false -> [al_put(al_car(A), V2, al_cons(U, al_cdr(E2))) | al_cons(V2, al_cdr(A))]
                        end end,
                    al_cons(Par, Nxt),
                    Es
                ),
                xav_a64_csp_edge_bfs_all(Ax, Bid, al_cdr(Cur), al_cdr(R), al_car(R), al_wrap((K + 1)), Acc1, BrOk)
            end
        end
    end.

%% Merge multiple rename chains into one rename alist (keeping both slot-specific and spilled-param pairs, plus
%% `(slot (sel . specs) . to)` carrying the exact edge-argument specs for each slot-bound parameter).
% local
% -spec xav_a64_csp_merge_ren_chains(list(), list()) -> list().
xav_a64_csp_merge_ren_chains(Chains, Acc) ->
    case (Chains =:= nil orelse Chains =:= []) of
        true -> xav_a64_csp_add_sel_pairs(Acc);
        false ->
            LastAl = al_car(lists:reverse(al_car(Chains))),
            xav_a64_csp_merge_ren_chains(al_cdr(Chains), (LastAl ++ Acc))
    end.

%% Attach `(slot (sel . specs) . (w . tp))` to rename alist `al` for each `(slot . tp)` with slot-bound incoming edge
%% arguments, where `specs` lists only the exact `(v . fa)` names and `(k . kw)` constants passed to `tp` across `al`.
% local
% -spec xav_a64_csp_add_sel_pairs(list()) -> list().
xav_a64_csp_add_sel_pairs(Al) ->
    Km = xav_list_fold(
        fun(M, Pr) -> case ((not al_truthy(fixnump(al_car(Pr)))) andalso
                al_pairp(al_car(Pr)) andalso
                (al_car(al_car(Pr)) =:= k) andalso
                al_pairp(al_cdr(Pr))) of
                true ->
                    Tp = al_cdr(al_cdr(Pr)),
                    al_put(M, Tp, al_cons(al_car(Pr), al_map_get_or(M, Tp, nil)));
                false -> M
            end end,
        #{},
        Al
    ),
    Sm = xav_list_fold(
        fun(M_1, Pr_1) -> case (al_truthy(fixnump(al_car(Pr_1))) andalso
                al_pairp(al_car(al_cdr(Pr_1))) andalso
                (al_car(al_car(al_cdr(Pr_1))) =:= v) andalso
                al_pairp(al_cdr(al_cdr(Pr_1)))) of
                true ->
                    K = (al_str(al_car(Pr_1)) ++ ":" ++ al_cdr(al_cdr(al_cdr(Pr_1)))),
                    Cur = al_map_get_or(M_1, K, [al_car(Pr_1), al_cdr(al_cdr(al_cdr(Pr_1))), nil]),
                    al_put(M_1, K, [al_nth(0, Cur), al_nth(1, Cur), al_cons(al_car(al_cdr(Pr_1)), al_nth(2, Cur))]);
                false -> M_1
            end end,
        #{},
        Al
    ),
    al_map_fold(fun(Acc, _K, Ent) -> Specs = (al_nth(2, Ent) ++ al_map_get_or(Km, al_nth(1, Ent), nil)),
    case (is_list(Specs) andalso Specs =/= []) of
        true -> al_cons([al_nth(0, Ent) | [al_cons(sel, Specs) | al_cons(w, al_nth(1, Ent))]], Acc);
        false -> Acc
    end end, Al, Sm).

%% True when `x` is a `(csel op1 op2)` whose two operands each match an edge argument spec in `specs`
%% (`(v . nm)` by token name or `(k . kw)` by exact constant).
% local
% -spec xav_a64_csp_sel_match_p(any(), list(), map()) -> boolean().
xav_a64_csp_sel_match_p(X, Specs, Gcs) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case (al_car(X) =:= csel) of
                true ->
                    case al_truthy(xav_a64_csp_sel_op_ok_p(al_nth(1, X), Specs, Gcs)) of
                        true ->
                            xav_a64_csp_sel_op_ok_p(al_nth(2, X), Specs, Gcs);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when operand token `op` matches some `(v . nm)` or `(k . kw)` spec in `specs` (`tag0` matches only `tag0` specs).
% local
% -spec xav_a64_csp_sel_op_ok_p(any(), list(), map()) -> boolean().
xav_a64_csp_sel_op_ok_p(Op, Specs, Gcs) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> nil;
        false -> case ((al_car(al_car(Specs)) =:= v) andalso
            (al_truthy(xav_a64_csp_tok_has_p(Op, al_cdr(al_car(Specs)))) orelse
                ((Op =:= tag0) andalso (al_map_get_or(Gcs, al_cdr(al_car(Specs)), nil) =:= tag0)))) of
            true -> true;
            false -> case ((al_car(al_car(Specs)) =:= k) andalso (Op =:= al_car(Specs))) of
                true -> true;
                false -> xav_a64_csp_sel_op_ok_p(Op, al_cdr(Specs), Gcs)
            end
        end
    end.

%% True when token `x` is a derived-pointer token (`dp` or `(dp . N)`).
% local
% -spec xav_a64_csp_dp_tok_p(any()) -> boolean().
xav_a64_csp_dp_tok_p(X) ->
    ((X =:= dp) orelse ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= dp))).

%% True when token `x` can hold a GC-managed heap pointer (or a pointer derived from one).
% local
% -spec xav_a64_csp_ptr_src_p(any(), any(), map()) -> boolean().
xav_a64_csp_ptr_src_p(X, Vt, Gcs) ->
    case ((X =:= gcok) orelse (X =:= eroot) orelse al_truthy(xav_a64_csp_dp_tok_p(X))) of
        true -> true;
        false -> case ((is_list(X) andalso X =/= []) andalso
            (al_car(X) =:= e) andalso
            (al_cdr(X) >= 19) andalso
            (al_cdr(X) =< 22)) of
            true -> true;
            false -> case ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= csel)) of
                true -> case xav_a64_csp_ptr_src_p(al_nth(1, X), Vt, Gcs) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xav_a64_csp_ptr_src_p(al_nth(2, X), Vt, Gcs)
                end;
                false -> case (al_pairp(xav_a64_csp_tnames(X)) andalso (not al_truthy(xav_a64_csp_fxk_p(X, Gcs)))) of
                    true -> case is_map(Vt) of
                        true ->
                            xav_list_fold(
                                fun(Acc, Nm) -> case Acc of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            (al_map_get_or(Vt, Nm, "val") =:= "val")
                                    end end,
                                nil,
                                xav_a64_csp_tnames(X)
                            );
                        false -> true
                    end;
                    false -> nil
                end
            end
        end
    end.

%% True when joining `x` with an unknown/non-GC-safe token must preserve pointer staleness as `dp`.
% local
% -spec xav_a64_csp_dp_join_p(any(), map()) -> boolean().
xav_a64_csp_dp_join_p(X, Gcs) ->
    case ((X =:= gcok) orelse (X =:= eroot) orelse al_truthy(xav_a64_csp_dp_tok_p(X))) of
        true -> true;
        false -> case ((is_list(X) andalso X =/= []) andalso
            (al_car(X) =:= e) andalso
            (al_cdr(X) >= 19) andalso
            (al_cdr(X) =< 22)) of
            true -> true;
            false -> case ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= csel)) of
                true -> case xav_a64_csp_dp_join_p(al_nth(1, X), Gcs) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xav_a64_csp_dp_join_p(al_nth(2, X), Gcs)
                end;
                false -> case al_pairp(xav_a64_csp_tnames(X)) of
                    true -> case (not al_truthy(xav_a64_csp_fxk_p(X, Gcs))) of
                        true ->
                            xav_a64_csp_gc_safe_p(X, Gcs);
                        false -> nil
                    end;
                    false -> nil
                end
            end
        end
    end.

%% True when any GPR in bitmask `m` (from `r`) holds a pointer-bearing token in `st`.
% local
% -spec xav_a64_csp_mask_ptr_p(list(), integer(), integer(), any(), map()) -> boolean().
xav_a64_csp_mask_ptr_p(St, M, R, Vt, Gcs) ->
    case ((R >= 31) orelse (M =:= 0)) of
        true -> nil;
        false -> case ((not ((M band xav_bit(R)) =:= 0)) andalso
            al_truthy(xav_a64_csp_ptr_src_p(al_at(St, R), Vt, Gcs))) of
            true -> true;
            false -> xav_a64_csp_mask_ptr_p(St, M, al_wrap((R + 1)), Vt, Gcs)
        end
    end.

%% True when any FP/SIMD register in bitmask `m` (from `r`) holds a pointer-bearing or stale token in `st`.
% local
% -spec xav_a64_csp_fp_mask_ptr_p(list(), integer(), integer(), any(), map()) -> boolean().
xav_a64_csp_fp_mask_ptr_p(St, M, R, Vt, Gcs) ->
    case ((R >= 32) orelse (M =:= 0)) of
        true -> nil;
        false -> case ((not ((M band xav_bit(R)) =:= 0)) andalso
            al_truthy(begin
                T1 = al_at(St, al_wrap((32 + R))),
                case (T1 =:= stale) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xav_a64_csp_ptr_src_p(T1, Vt, Gcs)
                end
            end)) of
            true -> true;
            false -> xav_a64_csp_fp_mask_ptr_p(St, M, al_wrap((R + 1)), Vt, Gcs)
        end
    end.

%% Token a Q store writes into each word: a vector constant keeps it, stale stays stale, pointer-bearing words become
%% derived pointers `(dp . N)`, else fresh.
% local
% -spec xav_a64_csp_qtok(any(), any(), any(), map()) -> any().
xav_a64_csp_qtok(Q, Fr, Vt, Gcs) ->
    case ((is_list(Q) andalso Q =/= []) andalso (al_car(Q) =:= k)) of
        true -> Q;
        false -> case (Q =:= stale) of
            true -> stale;
            false -> case al_truthy(xav_a64_csp_ptr_src_p(Q, Vt, Gcs)) of
                true -> al_cons(dp, al_cdr(Fr));
                false -> Fr
            end
        end
    end.

%% Token kind (`stale`, `dp`, or nil) for a non-8B frame load of bytes [lo, hi) overlapping tracked 8B words in `fm`.
% local
% -spec xav_a64_csp_load_ov_tok(map(), integer(), integer(), any(), map()) -> any().
xav_a64_csp_load_ov_tok(Fm, Lo, Hi, Vt, Gcs) ->
    al_map_fold(fun(Acc, K, T1) -> case (Acc =:= stale) of
        true -> stale;
        false -> case ((K < Hi) andalso (al_wrap((K + 8)) > Lo)) of
            true -> case (T1 =:= stale) of
                true -> stale;
                false -> case al_truthy(xav_a64_csp_ptr_src_p(T1, Vt, Gcs)) of
                    true -> dp;
                    false -> Acc
                end
            end;
            false -> Acc
        end
    end end, nil, Fm).

%% State after load `ins` at `j` through a frame base of offset `o`: 8-byte X and D loads copy their word's token;
%% non-8B frame loads overlapping a stale or pointer-bearing tracked frame word propagate `stale` or `(dp . j)`, else fresh.
% local
% -spec xav_a64_csp_step_load(list(), list(), integer(), integer(), list()) -> list().
xav_a64_csp_step_load(St, Ins, J, O, Cx) ->
    Op = al_car(Ins),
    Ls = xav_a64_csp_load_span(Ins),
    W = al_wrap((O + al_car(al_cdr(Ls)))),
    Wt = fun(K) -> al_map_get_or(al_at(St, 64), K, case (K >= 16) of
    true -> [f, J, 0];
    false -> al_at(St, 65)
end) end,
    case Op of
        AlCase_1 when AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldr-x' -> xav_a64_csp_gset(St, xav_i1(Ins), Wt(W));
        AlCase_2 when AlCase_2 =:= 'ldur-d'; AlCase_2 =:= 'ldr-d' -> al_put(St, al_wrap((32 + xav_i1(Ins))), Wt(W));
        'ldp-off' -> xav_a64_csp_gset(xav_a64_csp_gset(St, xav_i1(Ins), Wt(W)), xav_i2(Ins), Wt(al_wrap((W + 8))));
        'ldp-d-off' -> al_put(al_put(St, al_wrap((32 + xav_i1(Ins))), Wt(W)), al_wrap((32 + xav_i2(Ins))), Wt(al_wrap((W + 8))));
        _ -> Wm = xav_a64_gpr_write_mask(Ins),
        Fm = xav_a64_fp_dest_mask(Ins),
        Ov = xav_a64_csp_load_ov_tok(
            al_at(St, 64),
            W,
            al_wrap((W + al_cdr(al_cdr(Ls)))),
            al_at(Cx, 2),
            al_at(Cx, 6)
        ),
        case (Ov =:= stale) of
            true -> xav_a64_csp_fresh_loop(xav_a64_csp_fresh_loop(St, Wm, 0, 31, 0, stale), Fm, 0, 32, 32, stale);
            false -> xav_a64_csp_write_fresh(St, Wm, Fm, J, 0, (Ov =:= dp))
        end
    end.

%% True when `ins` provably extracts only small non-pointer scalar bits (low <=8-bit mask/bitfield, `clz`, or `crc32c*`).
% local
% -spec xav_a64_csp_non_ptr_op_p(list()) -> boolean().
xav_a64_csp_non_ptr_op_p(Ins) ->
    Op = al_car(Ins),
    case al_truthy(member(Op, [clz, crc32cb, crc32ch, crc32cw, crc32cx])) of
        true -> true;
        false -> case al_truthy(member(Op, ['and-bm', 'and-bm0'])) of
            true -> case (xav_i3(Ins) =:= 0) of
                true ->
                    case al_truthy(fixnump(xav_i4(Ins))) of
                        true ->
                            ((xav_i4(Ins) >= 0) andalso (xav_i4(Ins) =< 7));
                        false -> nil
                    end;
                false -> nil
            end;
            false -> case al_truthy(member(Op, [ubfm, sbfm])) of
                true -> case al_truthy(fixnump(xav_i3(Ins))) of
                    true ->
                        case al_truthy(fixnump(xav_i4(Ins))) of
                            true ->
                                ((xav_i3(Ins) =< xav_i4(Ins)) andalso (al_wrap((xav_i4(Ins) - xav_i3(Ins))) =< 7));
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Stale any explicit ALU-derived pointer `(dp . N)` in root registers `[r, e)` at a safepoint.
% local
% -spec xav_a64_csp_stale_dp_regs(list(), integer(), integer()) -> list().
xav_a64_csp_stale_dp_regs(St, R, E) ->
    case (R >= E) of
        true -> St;
        false -> case (al_pairp(al_at(St, R)) andalso (al_car(al_at(St, R)) =:= dp)) of
            true -> xav_a64_csp_stale_dp_regs(al_put(St, R, stale), al_wrap((R + 1)), E);
            false -> xav_a64_csp_stale_dp_regs(St, al_wrap((R + 1)), E)
        end
    end.

%% True when token `x` can hold a GC-managed heap pointer that becomes stale if kept outside roots/GC slots across a
%% safepoint (`gcok`, entry root `(e . 19..22)`, a derived pointer `dp`/`(dp . N)`, a `val` token, or a `csel` with any
%% such operand).
% local
% -spec xav_a64_csp_stale_tok_p(any(), map(), map()) -> boolean().
xav_a64_csp_stale_tok_p(X, Vt, Raw) ->
    case ((X =:= gcok) orelse (X =:= eroot) orelse al_truthy(xav_a64_csp_dp_tok_p(X))) of
        true -> true;
        false -> case ((is_list(X) andalso X =/= []) andalso
            (al_car(X) =:= e) andalso
            (al_cdr(X) >= 19) andalso
            (al_cdr(X) =< 22)) of
            true -> true;
            false -> case ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= csel)) of
                true -> case xav_a64_csp_stale_tok_p(al_nth(1, X), Vt, Raw) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xav_a64_csp_stale_tok_p(al_nth(2, X), Vt, Raw)
                end;
                false -> xav_a64_csp_val_tok_p(X, Vt, Raw)
            end
        end
    end.

%% Map of label ids defined inside `v[k, ce)` to their instruction index, so cold-tail exit reachability resolves
%% internal forward and backward branches.
% local
% -spec xav_a64_csp_cold_lbls(list(), integer(), integer(), map()) -> map().
xav_a64_csp_cold_lbls(V, K, Ce, M) ->
    case (K >= Ce) of
        true -> M;
        false -> case (al_car(al_at(V, K)) =:= lbl) of
            true -> xav_a64_csp_cold_lbls(V, al_wrap((K + 1)), Ce, al_put(M, xav_i1(al_at(V, K)), K));
            false -> xav_a64_csp_cold_lbls(V, al_wrap((K + 1)), Ce, M)
        end
    end.

%% Worklist reachability over cold tail `v[j+1, ce)` after a cold safepoint: attaches an `avail` watch for `res-live`
%% at every reachable exiting branch (`b`/`bcond`/`cbz`/`cbnz`/`tbz`/`tbnz` outside `[j+1, ce)`), `ret`, `br`, and on
%% fallthrough past `ce - 1`, following internal branches in `il` in either direction.
% local
% -spec xav_a64_csp_cold_exits(list(), integer(), map(), list(), map(), list(), map()) -> map().
xav_a64_csp_cold_exits(V, Ce, Il, Wl, Vis, ResLive, W) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> W;
        false ->
            K = al_car(Wl),
            Rest = al_cdr(Wl),
            case (K >= Ce) of
                true -> Wk = al_wrap((-2 - al_wrap((Ce - 1)))),
                xav_a64_csp_cold_exits(
                    V,
                    Ce,
                    Il,
                    Rest,
                    al_put(Vis, Ce, true),
                    ResLive,
                    case maps:is_key(Ce, Vis) of
                        true -> W;
                        false -> al_put(W, Wk, al_cons(al_cons(avail, ResLive), al_map_get_or(W, Wk, nil)))
                    end
                );
                false -> case maps:is_key(K, Vis) of
                    true -> xav_a64_csp_cold_exits(V, Ce, Il, Rest, Vis, ResLive, W);
                    false -> Ins = al_at(V, K),
                    Op = al_car(Ins),
                    Vis1 = al_put(Vis, K, true),
                    case (Op =:= brk) of
                        true -> xav_a64_csp_cold_exits(V, Ce, Il, Rest, Vis1, ResLive, W);
                        false -> case al_truthy(member(Op, [ret, br])) of
                            true -> xav_a64_csp_cold_exits(
                                V,
                                Ce,
                                Il,
                                Rest,
                                Vis1,
                                ResLive,
                                al_put(W, K, al_cons(al_cons(avail, ResLive), al_map_get_or(W, K, nil)))
                            );
                            false -> case al_truthy(xav_a64_csp_br_p(Ins)) of
                                true -> Tgt = xav_a64_csp_br_tgt(Ins),
                                IntP = ((not (Tgt =:= nil orelse Tgt =:= [])) andalso maps:is_key(Tgt, Il)),
                                Wl1 = case al_truthy(IntP) of
                                    true -> al_cons(maps:get(Tgt, Il, nil), Rest);
                                    false -> Rest
                                end,
                                Wl2 = case al_truthy(xav_a64_csp_uncond_p(Ins)) of
                                    true -> Wl1;
                                    false -> al_cons(al_wrap((K + 1)), Wl1)
                                end,
                                W1 = case al_truthy(IntP) of
                                    true -> W;
                                    false -> al_put(W, K, al_cons(al_cons(avail, ResLive), al_map_get_or(W, K, nil)))
                                end,
                                xav_a64_csp_cold_exits(V, Ce, Il, Wl2, Vis1, ResLive, W1);
                                false -> xav_a64_csp_cold_exits(V, Ce, Il, al_cons(al_wrap((K + 1)), Rest), Vis1, ResLive, W)
                            end
                        end
                    end
                end
            end
    end.

%% Add cold-tail rejoin `avail` watches when safepoint `j` lies inside cold range `(cs ce)` of `(bid, idx)`: every live
%% value in `lc` (plus any live result of `res`) must still be held at every exit/rejoin reachable from `j` in `(j, ce)`.
% local
% -spec xav_a64_csp_cold_watch(list(), map(), integer(), integer(), integer(), list(), list(), list(), list(), integer(), map(), map()) -> map().
xav_a64_csp_cold_watch(V, CmCold, Bid, Idx, J, Lc, Res, Lco, Iv, Ni, Al, W) ->
    Cr = al_map_get_or(CmCold, xav_a64_csp_pk(Bid, Idx), nil),
    case (not ((is_list(Cr) andalso Cr =/= []) andalso (J >= al_nth(0, Cr)) andalso (J < al_nth(1, Cr)))) of
        true -> W;
        false ->
            Ce = al_nth(1, Cr),
            ResLive = xav_list_fold(
                fun(Acc, R) -> case (al_truthy(member(R, Lco)) orelse
                        al_truthy(xav_a64_csp_used_in_blk_p(Iv, al_wrap((Idx + 1)), Ni, Al, R))) of
                        true -> al_cons(R, Acc);
                        false -> Acc
                    end end,
                Lc,
                Res
            ),
            case (ResLive =:= nil orelse ResLive =:= []) of
                true -> W;
                false ->
                    xav_a64_csp_cold_exits(
                        V,
                        Ce,
                        xav_a64_csp_cold_lbls(V, al_wrap((J + 1)), Ce, #{}),
                        [al_wrap((J + 1))],
                        #{},
                        ResLive,
                        W
                    )
            end
    end.

%% True when canonical root `rt` is read by some AIR instruction in `iv[p, ni)`.
% local
% -spec xav_a64_csp_used_in_blk_p(list(), integer(), integer(), map(), string()) -> boolean().
xav_a64_csp_used_in_blk_p(Iv, P, Ni, Al, Rt) ->
    case (P >= Ni) of
        true -> nil;
        false -> case al_truthy(xav_list_fold(
            fun(Hit, Nm) -> case Hit of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (xav_a64_csp_root(Al, Nm, 16) =:= Rt)
                end end,
            nil,
            xav_a64_csp_uses(al_at(Iv, P), nil)
        )) of
            true -> true;
            false -> xav_a64_csp_used_in_blk_p(Iv, al_wrap((P + 1)), Ni, Al, Rt)
        end
    end.

%% True when `specs` contains any `(k . _)` constant edge-argument spec.
% local
% -spec xav_a64_csp_specs_has_k_p(list()) -> boolean().
xav_a64_csp_specs_has_k_p(Specs) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Specs)) andalso (al_car(al_car(Specs)) =:= k)) of
            true -> true;
            false -> xav_a64_csp_specs_has_k_p(al_cdr(Specs))
        end
    end.

%% True when `csel` operand `op` is a definite wrong operand for `specs`: a constant `(k . _)` or a non-`tag0` GC `val`
%% token that does not match any spec in `specs` (ignores imprecise join tokens and `i64`/`tag0` shrink-wrap aliases).
% local
% -spec xav_a64_csp_def_wrong_sel_op_p(any(), list(), map()) -> boolean().
xav_a64_csp_def_wrong_sel_op_p(Op, Specs, Gcs) ->
    case (((is_list(Op) andalso Op =/= []) andalso (al_car(Op) =:= k)) orelse
        (al_pairp(xav_a64_csp_tnames(Op)) andalso
            al_truthy(xav_a64_csp_gc_safe_p(Op, Gcs)) andalso
            (not al_truthy(xav_a64_csp_tag0_p(Op, Gcs))))) of
        true ->
            (not al_truthy(xav_a64_csp_sel_op_ok_p(Op, Specs, Gcs)));
        false -> nil
    end.

%% True when some pure-variable `(sl (sel . specs) . _)` entry in `ch` proves `tok` = `(csel op1 op2)` has a definite
%% wrong operand (constant or non-`tag0` `val` not in `specs`).
% local
% -spec xav_a64_csp_chain_wrong_sel_p(integer(), any(), list(), map()) -> boolean().
xav_a64_csp_chain_wrong_sel_p(Sl, Tok, Ch, Gcs) ->
    case (Ch =:= nil orelse Ch =:= []) of
        true -> nil;
        false -> case al_truthy(xav_a64_csp_pairs_wrong_sel_p(Sl, Tok, al_car(Ch), Gcs)) of
            true -> true;
            false -> xav_a64_csp_chain_wrong_sel_p(Sl, Tok, al_cdr(Ch), Gcs)
        end
    end.

%% True when `pairs` has a pure-variable `(sl (sel . specs) . (w . tp))` entry (where `tp` is a heap-pointer `val` in
%% `gcs`, not `tag0`/`b1`, and `specs` has no `(k . _)`) that proves `tok` = `(csel op1 op2)` has a definite wrong operand.
% local
% -spec xav_a64_csp_pairs_wrong_sel_p(integer(), any(), list(), map()) -> boolean().
xav_a64_csp_pairs_wrong_sel_p(Sl, Tok, Pairs, Gcs) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> nil;
        false -> case (al_truthy(fixnump(al_car(al_car(Pairs)))) andalso
            (al_car(al_car(Pairs)) =:= Sl) andalso
            al_pairp(al_car(al_cdr(al_car(Pairs)))) andalso
            (al_car(al_car(al_cdr(al_car(Pairs)))) =:= sel) andalso
            al_pairp(al_cdr(al_cdr(al_car(Pairs)))) andalso
            (al_map_get_or(Gcs, al_cdr(al_cdr(al_cdr(al_car(Pairs)))), nil) =:= true) andalso
            al_truthy(begin
                Specs = al_cdr(al_car(al_cdr(al_car(Pairs)))),
                case (not al_truthy(xav_a64_csp_specs_has_k_p(Specs))) of
                    true ->
                        case (not al_truthy(xav_a64_csp_sel_match_p(Tok, Specs, Gcs))) of
                            true ->
                                case xav_a64_csp_def_wrong_sel_op_p(al_nth(1, Tok), Specs, Gcs) of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        xav_a64_csp_def_wrong_sel_op_p(al_nth(2, Tok), Specs, Gcs)
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end)) of
            true -> true;
            false -> xav_a64_csp_pairs_wrong_sel_p(Sl, Tok, al_cdr(Pairs), Gcs)
        end
    end.

%% Clobber register `sl` in `r0` if predecessor `p`'s last non-branch instruction is `(csel sl ...)` for a pure-variable
%% heap-`val` `(sl (sel . specs) . (w . tp))` merge edge in `ch` and pre-rename `o1[sl]` holds a `(csel ...)` with a
%% definite wrong operand.
% local
% -spec xav_a64_csp_bad_sel_clob(list(), list(), list(), list(), integer(), list(), map()) -> list().
xav_a64_csp_bad_sel_clob(O1, R0, V, Cfg, P, Ch, Gcs) ->
    Ps = al_at(al_at(Cfg, 0), P),
    Pe = al_at(al_at(Cfg, 1), P),
    K = case ((Pe > Ps) andalso al_truthy(xav_a64_csp_br_p(al_at(V, al_wrap((Pe - 1)))))) of
        true -> al_wrap((Pe - 2));
        false -> al_wrap((Pe - 1))
    end,
    Ins = case (K >= Ps) of
        true -> al_at(V, K);
        false -> nil
    end,
    case ((is_list(Ins) andalso Ins =/= []) andalso
        (al_car(Ins) =:= csel) andalso
        al_truthy(fixnump(xav_i1(Ins))) andalso
        (xav_i1(Ins) >= 0) andalso
        (xav_i1(Ins) < 31)) of
        true ->
            Sl = xav_i1(Ins),
            Tok = al_at(O1, Sl),
            case ((is_list(Tok) andalso Tok =/= []) andalso
                (al_car(Tok) =:= csel) andalso
                al_truthy(xav_a64_csp_chain_wrong_sel_p(Sl, Tok, Ch, Gcs))) of
                true -> al_put(R0, Sl, clob);
                false -> R0
            end;
        false -> R0
    end.

%% Propagate known constant machine words from `cm` to block parameters whose incoming edge arguments all resolve to the
%% exact same fixnum constant `K` (2 sweeps via prebuilt incoming-edge map).
% local
% -spec xav_a64_csp_const_phis(list(), map()) -> map().
xav_a64_csp_const_phis(Af, Cm) ->
    Pm = xav_a64_csp_in_edges_map(al_at(Af, 7), 0, al_at(Af, 6), #{}),
    xav_a64_csp_const_phis_sweep(
        Af,
        Pm,
        xav_a64_csp_const_phis_sweep(Af, Pm, Cm, 0, al_at(Af, 6)),
        0,
        al_at(Af, 6)
    ).

%% One sweep of xav-a64-csp-const-phis over blocks `[bi, nb)`.
% local
% -spec xav_a64_csp_const_phis_sweep(list(), map(), map(), integer(), integer()) -> map().
xav_a64_csp_const_phis_sweep(Af, Pm, Cm, Bi, Nb) ->
    case (Bi >= Nb) of
        true -> Cm;
        false ->
            Ps = al_at(al_at(al_at(Af, 10), Bi), 2),
            Ies = al_map_get_or(Pm, Bi, nil),
            xav_a64_csp_const_phis_sweep(
                Af,
                Pm,
                case ((Ps =:= nil orelse Ps =:= []) orelse (Ies =:= nil orelse Ies =:= [])) of
                    true -> Cm;
                    false -> xav_a64_csp_const_blk_phis(Ies, Cm, Ps, 0)
                end,
                al_wrap((Bi + 1)),
                Nb
            )
    end.

%% Check each block parameter of `ps` at index `pi` against incoming edge-arg lists `ies`: if all non-self incoming args
%% map to the same fixnum constant `K` in `cm`, bind the parameter to `K` in `cm`.
% local
% -spec xav_a64_csp_const_blk_phis(list(), map(), list(), integer()) -> map().
xav_a64_csp_const_blk_phis(Ies, Cm, Ps, Pi) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Cm;
        false ->
            Pnm = al_car(al_car(Ps)),
            Cm1 = case maps:is_key(Pnm, Cm) of
                true -> Cm;
                false ->
                    Kw = xav_list_fold(
                        fun(Acc, As) -> case (Acc =:= bad) of
                                true -> bad;
                                false ->
                                    A = case ((is_list(As) andalso As =/= []) andalso (Pi < xav_list_len(As))) of
                                        true -> al_nth(Pi, As);
                                        false -> nil
                                    end,
                                    An = case is_atom(A) of
                                        true -> al_str(A);
                                        false -> ""
                                    end,
                                    V = case is_atom(A) of
                                        true -> al_map_get_or(Cm, An, nil);
                                        false -> nil
                                    end,
                                    case (An =:= Pnm) of
                                        true -> Acc;
                                        false -> case (not al_truthy(fixnump(V))) of
                                            true -> bad;
                                            false -> case (Acc =:= none) of
                                                true -> V;
                                                false -> case (Acc =:= V) of
                                                    true -> Acc;
                                                    false -> bad
                                                end
                                            end
                                        end
                                    end
                            end end,
                        none,
                        Ies
                    ),
                    case al_truthy(fixnump(Kw)) of
                        true -> al_put(Cm, Pnm, Kw);
                        false -> Cm
                    end
            end,
            xav_a64_csp_const_blk_phis(Ies, Cm1, al_cdr(Ps), al_wrap((Pi + 1)))
    end.

%% Exact tagged machine word of a constant AIR instruction `pi` (`(h.const (i N))` -> `N << 3`, `nil` -> `7`, `t` ->
%% `15`), or `t` for any other constant.
% local
% -spec xav_a64_csp_const_word(list()) -> any().
xav_a64_csp_const_word(Pi) ->
    case ((al_nth(1, Pi) =:= "h.const") andalso al_pairp(al_nth(2, Pi))) of
        true ->
            Arg = al_nth(0, al_nth(2, Pi)),
            case ((is_list(Arg) andalso Arg =/= []) andalso
                (xav_a64_csp_head(Arg) =:= "i") andalso
                al_truthy(fixnump(al_nth(1, Arg)))) of
                true -> al_wrap((al_nth(1, Arg) bsl 3));
                false -> case (Arg =:= nil orelse Arg =:= []) of
                    true -> 7;
                    false -> case (Arg =:= true) of
                        true -> 15;
                        false -> true
                    end
                end
            end;
        false -> true
    end.

%% True when AIR instruction `pi` produces a tag-000 word (`(l.shl _ (i k))` with `k >= 3`, or `(l.and _ (i -8))`).
% local
% -spec xav_a64_csp_air_tag0_p(list()) -> boolean().
xav_a64_csp_air_tag0_p(Pi) ->
    Op = al_nth(1, Pi),
    Args = al_nth(2, Pi),
    case (is_list(Args) andalso Args =/= []) of
        true ->
            case (xav_list_len(Args) =:= 2) of
                true ->
                    case al_pairp(al_nth(1, Args)) of
                        true ->
                            case (xav_a64_csp_head(al_nth(1, Args)) =:= "i") of
                                true ->
                                    case al_truthy(fixnump(al_nth(1, al_nth(1, Args)))) of
                                        true ->
                                            (((Op =:= "l.shl") andalso (al_nth(1, al_nth(1, Args)) >= 3)) orelse
                                                ((Op =:= "l.and") andalso ((al_nth(1, al_nth(1, Args)) band 7) =:= 0)));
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

%% Propagate tag-000 (`b1`) through pure integer arithmetic and block parameters (phis whose non-self incoming args are
%% all tag-000) in `af`, `rounds` sweeps.
% local
% -spec xav_a64_csp_tag0_prop(list(), map(), map(), integer()) -> map().
xav_a64_csp_tag0_prop(Af, Eqv, M, Rounds) ->
    Pm = xav_a64_csp_in_edges_map(al_at(Af, 7), 0, al_at(Af, 6), #{}),
    xav_a64_csp_tag0_prop_loop(Af, Eqv, Pm, M, Rounds).

%% Build map `target-bid -> list of incoming edge-arg lists` in O(nb + E).
% local
% -spec xav_a64_csp_in_edges_map(list(), integer(), integer(), map()) -> map().
xav_a64_csp_in_edges_map(Succs, U, Nb, Pm) ->
    case (U >= Nb) of
        true -> Pm;
        false ->
            xav_a64_csp_in_edges_map(
                Succs,
                al_wrap((U + 1)),
                Nb,
                xav_list_fold(
                    fun(M, E) -> al_put(M, al_car(E), al_cons(al_cdr(E), al_map_get_or(M, al_car(E), nil))) end,
                    Pm,
                    al_at(Succs, U)
                )
            )
    end.

%% Sweep loop of xav-a64-csp-tag0-prop with prebuilt incoming-edge map `pm`.
% local
% -spec xav_a64_csp_tag0_prop_loop(list(), map(), map(), map(), integer()) -> map().
xav_a64_csp_tag0_prop_loop(Af, Eqv, Pm, M, Rounds) ->
    case (Rounds =< 0) of
        true -> M;
        false ->
            M1 = xav_list_fold(
                fun(Acc, B) -> xav_list_fold(
                        fun(M2, Pi) -> case (al_pairp(al_nth(0, Pi)) andalso
                                al_pairp(al_car(al_nth(0, Pi))) andalso
                                al_truthy(xav_a64_csp_air_tag0_op_p(Pi, Eqv, M2))) of
                                true -> al_put(M2, xav_a64_csp_root(Eqv, al_car(al_car(al_nth(0, Pi))), 16), tag0);
                                false -> M2
                            end end,
                        Acc,
                        al_at(B, 3)
                    ) end,
                M,
                al_at(Af, 1)
            ),
            M2_1 = xav_a64_csp_tag0_phis(Af, Eqv, Pm, M1, 0, al_at(Af, 6)),
            xav_a64_csp_tag0_prop_loop(Af, Eqv, Pm, M2_1, al_wrap((Rounds - 1)))
    end.

%% Mark every block parameter of blocks `[bi, nb)` in `af` whose incoming edge arguments (ignoring self-edges) are all
%% proven tag-000 under `eqv` and `m` as `b1`.
% local
% -spec xav_a64_csp_tag0_phis(list(), map(), map(), map(), integer(), integer()) -> map().
xav_a64_csp_tag0_phis(Af, Eqv, Pm, M, Bi, Nb) ->
    case (Bi >= Nb) of
        true -> M;
        false ->
            Ps = al_at(al_at(al_at(Af, 10), Bi), 2),
            Ies = al_map_get_or(Pm, Bi, nil),
            xav_a64_csp_tag0_phis(
                Af,
                Eqv,
                Pm,
                case ((Ps =:= nil orelse Ps =:= []) orelse (Ies =:= nil orelse Ies =:= [])) of
                    true -> M;
                    false -> xav_a64_csp_tag0_blk_phis(Eqv, Ies, M, Ps, 0)
                end,
                al_wrap((Bi + 1)),
                Nb
            )
    end.

%% Check each block parameter at index `pi` against incoming edge-arg lists `ies` and mark its canonical root as `b1`
%% when all non-self incoming args are tag-000.
% local
% -spec xav_a64_csp_tag0_blk_phis(map(), list(), map(), list(), integer()) -> map().
xav_a64_csp_tag0_blk_phis(Eqv, Ies, M, Ps, Pi) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> M;
        false ->
            Pnm = xav_a64_csp_root(Eqv, al_car(al_car(Ps)), 16),
            M1 = case (al_map_get_or(M, Pnm, nil) =:= tag0) of
                true -> M;
                false ->
                    Ok = xav_list_fold(
                        fun(Acc, As) -> case (not al_truthy(Acc)) of
                                true -> nil;
                                false ->
                                    A = case ((is_list(As) andalso As =/= []) andalso (Pi < xav_list_len(As))) of
                                        true -> al_nth(Pi, As);
                                        false -> nil
                                    end,
                                    Ar = case is_atom(A) of
                                        true -> xav_a64_csp_root(Eqv, al_str(A), 16);
                                        false -> ""
                                    end,
                                    case (is_atom(A) andalso (Ar =:= Pnm)) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            xav_a64_csp_arg_tag0_p(A, Eqv, M)
                                    end
                            end end,
                        true,
                        Ies
                    ),
                    case al_truthy(Ok) of
                        true -> al_put(M, Pnm, tag0);
                        false -> M
                    end
            end,
            xav_a64_csp_tag0_blk_phis(Eqv, Ies, M1, al_cdr(Ps), al_wrap((Pi + 1)))
    end.

%% True when AIR operand `a` is proven tag-000 under `eqv` and `m` (an `(i k)` multiple of 8, or a `tag0`-marked var).
% local
% -spec xav_a64_csp_arg_tag0_p(any(), map(), map()) -> boolean().
xav_a64_csp_arg_tag0_p(A, Eqv, M) ->
    case ((is_list(A) andalso A =/= []) andalso
        (xav_a64_csp_head(A) =:= "i") andalso
        al_truthy(fixnump(al_nth(1, A)))) of
        true -> ((al_nth(1, A) band 7) =:= 0);
        false -> case is_atom(A) of
            true -> (al_map_get_or(M, xav_a64_csp_root(Eqv, al_str(A), 16), nil) =:= tag0);
            false -> nil
        end
    end.

%% True when AIR instruction `pi` produces a tag-000 word given known tag-000 map `m`.
% local
% -spec xav_a64_csp_air_tag0_op_p(list(), map(), map()) -> boolean().
xav_a64_csp_air_tag0_op_p(Pi, Eqv, M) ->
    Op = al_nth(1, Pi),
    Args = al_nth(2, Pi),
    case al_truthy(xav_a64_csp_air_tag0_p(Pi)) of
        true -> true;
        false -> case (not ((is_list(Args) andalso Args =/= []) andalso (xav_list_len(Args) =:= 2))) of
            true -> nil;
            false -> case al_truthy(member(Op, ["l.add", "l.sub", "l.add.ovf", "l.sub.ovf", "l.or", "l.xor"])) of
                true -> case al_truthy(xav_a64_csp_arg_tag0_p(al_nth(0, Args), Eqv, M)) of
                    true ->
                        xav_a64_csp_arg_tag0_p(al_nth(1, Args), Eqv, M);
                    false -> nil
                end;
                false -> case (Op =:= "l.mul") of
                    true -> case xav_a64_csp_arg_tag0_p(al_nth(0, Args), Eqv, M) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xav_a64_csp_arg_tag0_p(al_nth(1, Args), Eqv, M)
                    end;
                    false -> nil
                end
            end
        end
    end.

%% If block `b` has a single AIR predecessor `p` (from `af[7]`) that has a direct edge to `bid`, return `p -> bid`'s
%% rename chain, else nil (handles a peephole hoisting an instruction from `b` ahead of `p`'s branch to `bid`).
% local
% -spec xav_a64_csp_pred_edge_ren(list(), integer(), integer()) -> list().
xav_a64_csp_pred_edge_ren(Ax, B, Bid) ->
    case (B =:= Bid) of
        true -> nil;
        false ->
            Af = al_at(Ax, 0),
            Nb = al_at(Af, 6),
            Ps = xav_a64_csp_air_preds(al_at(Af, 7), B, 0, Nb, nil),
            case ((is_list(Ps) andalso Ps =/= []) andalso al_null(al_cdr(Ps))) of
                true ->
                    Es = al_at(al_at(Af, 7), al_car(Ps)),
                    case al_pairp(xav_a64_csp_alist(Bid, Es)) of
                        true -> [xav_a64_csp_edges_ren(Ax, Es, Bid)];
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% AIR predecessor block ids of `target` in `succs[i, nb)`, onto `acc`.
% local
% -spec xav_a64_csp_air_preds(list(), integer(), integer(), integer(), list()) -> list().
xav_a64_csp_air_preds(Succs, Target, I, Nb, Acc) ->
    case (I >= Nb) of
        true -> Acc;
        false -> case al_pairp(xav_a64_csp_alist(Target, al_at(Succs, I))) of
            true -> xav_a64_csp_air_preds(Succs, Target, al_wrap((I + 1)), Nb, al_cons(I, Acc));
            false -> xav_a64_csp_air_preds(Succs, Target, al_wrap((I + 1)), Nb, Acc)
        end
    end.

%% True when `(str-x 16 31 0)` at `j` is the backend's 6-instruction far-offset scratch-save sequence
%% `(sub-i 31 31 16); (str-x 16 31 0); (sub-i/sub-i12 16 29 ...); (str-x _ 16 0); (ldr-x 16 31 0); (add-i 31 31 16)`.
% local
% -spec xav_a64_csp_far_x16_save_p(list(), integer()) -> boolean().
xav_a64_csp_far_x16_save_p(V, J) ->
    N = al_len(V),
    case (J > 0) of
        true ->
            case (al_wrap((J + 4)) < N) of
                true ->
                    case (al_at(V, al_wrap((J - 1))) =:= ['sub-i', 31, 31, 16]) of
                        true ->
                            case (al_at(V, J) =:= ['str-x', 16, 31, 0]) of
                                true ->
                                    case al_truthy(member(al_car(al_at(V, al_wrap((J + 1)))), ['sub-i', 'sub-i12'])) of
                                        true ->
                                            case (xav_i1(al_at(V, al_wrap((J + 1)))) =:= 16) of
                                                true ->
                                                    case (xav_i2(al_at(V, al_wrap((J + 1)))) =:= 29) of
                                                        true ->
                                                            case al_truthy(member(
                                                                al_car(al_at(V, al_wrap((J + 2)))),
                                                                ['str-x', 'stur-x', 'str-d', 'stur-d', 'str-w', 'stur-w', 'str-b', 'stur-b', 'str-h', 'stur-h']
                                                            )) of
                                                                true ->
                                                                    ((xav_i2(al_at(V, al_wrap((J + 2)))) =:= 16) andalso
                                                                        (al_at(V, al_wrap((J + 3))) =:= ['ldr-x', 16, 31, 0]) andalso
                                                                        (al_at(V, al_wrap((J + 4))) =:= ['add-i', 31, 31, 16]));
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

%% True when `(ldr-x 16 31 0)` at `j` is the matching scratch reload of xav-a64-csp-far-x16-save-p.
% local
% -spec xav_a64_csp_far_x16_reload_p(list(), integer()) -> boolean().
xav_a64_csp_far_x16_reload_p(V, J) ->
    case (J >= 3) of true -> xav_a64_csp_far_x16_save_p(V, al_wrap((J - 3))); false -> nil end.

%% State after a load `ins` at `j` through an unknown-offset frame base `fpu`: never propagates `fpu` to the loaded
%% word; propagates `stale` if any tracked frame slot (< 1000000) is stale, `(dp . j)` if any is pointer-bearing, else fresh.
% local
% -spec xav_a64_csp_step_fpu_load(list(), list(), integer(), list()) -> list().
xav_a64_csp_step_fpu_load(St, Ins, J, Cx) ->
    Wm = xav_a64_gpr_write_mask(Ins),
    FmD = xav_a64_fp_dest_mask(Ins),
    Ov = al_map_fold(fun(Acc, K, T1) -> case ((Acc =:= stale) orelse (K >= 1000000)) of
        true -> Acc;
        false -> case (T1 =:= stale) of
            true -> stale;
            false -> case al_truthy(xav_a64_csp_ptr_src_p(T1, al_at(Cx, 2), al_at(Cx, 6))) of
                true -> dp;
                false -> Acc
            end
        end
    end end, nil, al_at(St, 64)),
    case (Ov =:= stale) of
        true -> xav_a64_csp_fresh_loop(xav_a64_csp_fresh_loop(St, Wm, 0, 31, 0, stale), FmD, 0, 32, 32, stale);
        false -> xav_a64_csp_write_fresh(St, Wm, FmD, J, 0, (Ov =:= dp))
    end.

%% `'clob` or `'stale` if any 8-byte TC extra-argument word overlapping `[lo, hi)` holds it, else nil.
% local
% -spec xav_a64_csp_tc_ov_tok(map(), integer(), integer(), any()) -> any().
xav_a64_csp_tc_ov_tok(Fm, Lo, Hi, Def) ->
    case (Lo >= Hi) of
        true -> nil;
        false ->
            K = xav_a64_csp_tc_key((Lo band -8)),
            T1 = case (K >= 0) of
                true -> al_map_get_or(Fm, K, Def);
                false -> nil
            end,
            Rest = xav_a64_csp_tc_ov_tok(Fm, al_wrap(((Lo band -8) + 8)), Hi, Def),
            case ((T1 =:= clob) orelse (Rest =:= clob)) of
                true -> clob;
                false -> case ((T1 =:= stale) orelse (Rest =:= stale)) of
                    true -> stale;
                    false -> nil
                end
            end
    end.

%% State after a load `ins` at `j` from the thread-context extra-argument area `[x28 + 512 .. 8704)`: reads tracked TC
%% words or the post-call TC default at key 1000000 (`stale` / `clob` after a call, `unk` before).
% local
% -spec xav_a64_csp_step_tc_load(list(), list(), integer(), integer(), integer()) -> list().
xav_a64_csp_step_tc_load(St, Ins, J, Lo, Hi) ->
    Op = al_car(Ins),
    Fm = al_at(St, 64),
    Def = al_map_get_or(Fm, 1000000, unk),
    K = xav_a64_csp_tc_key(Lo),
    case (al_truthy(member(Op, ['ldr-x', 'ldur-x', 'ldar-x', 'ldaxr-x'])) andalso (K >= 0)) of
        true -> xav_a64_csp_gset(St, xav_i1(Ins), al_map_get_or(Fm, K, Def));
        false -> case (al_truthy(member(Op, ['ldr-d', 'ldur-d'])) andalso (K >= 0)) of
            true -> al_put(St, al_wrap((32 + xav_i1(Ins))), al_map_get_or(Fm, K, Def));
            false -> case ((Op =:= 'ldp-off') andalso (K >= 0)) of
                true -> xav_a64_csp_gset(
                    xav_a64_csp_gset(St, xav_i1(Ins), al_map_get_or(Fm, K, Def)),
                    xav_i2(Ins),
                    al_map_get_or(Fm, al_wrap((K + 8)), Def)
                );
                false -> case ((Op =:= 'ldp-d-off') andalso (K >= 0)) of
                    true -> al_put(al_put(St, al_wrap((32 + xav_i1(Ins))), al_map_get_or(Fm, K, Def)), al_wrap((32 + xav_i2(Ins))), al_map_get_or(Fm, al_wrap((K + 8)), Def));
                    false -> Wm = xav_a64_gpr_write_mask(Ins),
                    FmD = xav_a64_fp_dest_mask(Ins),
                    Ov = xav_a64_csp_tc_ov_tok(Fm, Lo, Hi, Def),
                    case al_truthy(member(Ov, [clob, stale])) of
                        true -> xav_a64_csp_fresh_loop(xav_a64_csp_fresh_loop(St, Wm, 0, 31, 0, Ov), FmD, 0, 32, 32, Ov);
                        false -> xav_a64_csp_write_fresh(St, Wm, FmD, J, 0, nil)
                    end
                end
            end
        end
    end.

%% True for a thread-context address token `(tc . OFF)` or `tcu`.
% local
% -spec xav_a64_csp_tc_tok_p(any()) -> boolean().
xav_a64_csp_tc_tok_p(X) ->
    ((X =:= tcu) orelse ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= tc))).

%% True when a GPR of mask `m` (from `r`) holds a thread-context address token.
% local
% -spec xav_a64_csp_mask_tc_p(list(), integer(), integer()) -> boolean().
xav_a64_csp_mask_tc_p(St, M, R) ->
    case (R >= 31) of
        true -> nil;
        false -> case ((not ((M band xav_bit(R)) =:= 0)) andalso al_truthy(xav_a64_csp_tc_tok_p(al_at(St, R)))) of
            true -> true;
            false -> xav_a64_csp_mask_tc_p(St, M, al_wrap((R + 1)))
        end
    end.

%% True when register `r` (`sp-p`: 31 is sp, else xzr) or its token in `st` is a frame, stack, or TC address.
% local
% -spec xav_a64_csp_addr_reg_p(list(), any(), boolean()) -> boolean().
xav_a64_csp_addr_reg_p(St, R, SpP) ->
    case al_truthy(fixnump(R)) of
        true ->
            case (R =:= 29) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (R =:= 28) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case case al_truthy(SpP) of true -> (R =:= 31); false -> nil end of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    begin
                                        T1 = xav_a64_csp_gtok(St, R, SpP),
                                        case xav_a64_csp_frame_tok_p(T1) of
                                            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                            _ ->
                                                xav_a64_csp_tc_tok_p(T1)
                                        end
                                    end
                            end
                    end
            end;
        false -> nil
    end.

%% Diagnostic when a register-offset (`ldr-r*`/`str-r*`) or atomic store (`stlr-*`/`stlxr-*`/LSE) instruction uses a
%% frame, stack, or thread-context address register, or nil.
% local
% -spec xav_a64_csp_dyn_addr_err(list(), list(), integer()) -> string() | nil.
xav_a64_csp_dyn_addr_err(St, Ins, J) ->
    Di = xav_a64_dyn_index(Ins),
    Dsb = xav_a64_dyn_store_base(Ins),
    case ((Di >= 0) andalso
        (al_truthy(xav_a64_csp_addr_reg_p(St, xav_i2(Ins), true)) orelse
            al_truthy(xav_a64_csp_addr_reg_p(St, Di, nil)))) of
        true -> ("@" ++ al_str(J) ++ ": register-offset memory access through frame/stack/TC");
        false -> case ((Dsb >= 0) andalso (Di < 0) andalso al_truthy(xav_a64_csp_addr_reg_p(St, Dsb, true))) of
            true -> ("@" ++ al_str(J) ++ ": atomic store through frame/stack/TC");
            false -> nil
        end
    end.

%% Drop tracked TC extra-argument keys in `[512, 8704)` whose 8-byte word overlaps `[lo, hi)`.
% local
% -spec xav_a64_csp_tc_drop_ov(map(), integer(), integer()) -> map().
xav_a64_csp_tc_drop_ov(Fm, Lo, Hi) ->
    case (Lo >= Hi) of
        true -> Fm;
        false ->
            K = xav_a64_csp_tc_key((Lo band -8)),
            xav_a64_csp_tc_drop_ov(
                case ((K >= 0) andalso maps:is_key(K, Fm)) of
                    true -> maps:remove(K, Fm);
                    false -> Fm
                end,
                al_wrap(((Lo band -8) + 8)),
                Hi
            )
    end.

%% State after a store `ins` to the thread-context extra-argument area `[x28 + lo .. hi)` overlapping `[512, 8704)`:
%% tracks 8-byte X/D words (single and pair) and drops overlapped TC keys on partial or other stores.
% local
% -spec xav_a64_csp_step_tc_store(list(), list(), integer(), integer()) -> list().
xav_a64_csp_step_tc_store(St, Ins, Lo, Hi) ->
    Op = al_car(Ins),
    Fm = al_at(St, 64),
    K = xav_a64_csp_tc_key(Lo),
    K2 = xav_a64_csp_tc_key(al_wrap((Lo + 8))),
    al_put(St, 64, case (al_truthy(member(Op, ['str-x', 'stur-x'])) andalso (K >= 0)) of
    true -> al_put(Fm, K, xav_a64_csp_gtok(St, xav_i1(Ins), nil));
    false -> case (al_truthy(member(Op, ['str-d', 'stur-d'])) andalso (K >= 0)) of
        true -> al_put(Fm, K, al_at(St, al_wrap((32 + xav_i1(Ins)))));
        false -> case ((Op =:= 'stp-off') andalso (K >= 0)) of
            true -> M1 = al_put(Fm, K, xav_a64_csp_gtok(St, xav_i1(Ins), nil)),
            case (K2 >= 0) of
                true -> al_put(M1, K2, xav_a64_csp_gtok(St, xav_i2(Ins), nil));
                false -> M1
            end;
            false -> case ((Op =:= 'stp-d-off') andalso (K >= 0)) of
                true -> M1_1 = al_put(Fm, K, al_at(St, al_wrap((32 + xav_i1(Ins))))),
                case (K2 >= 0) of
                    true -> al_put(M1_1, K2, al_at(St, al_wrap((32 + xav_i2(Ins)))));
                    false -> M1_1
                end;
                false -> xav_a64_csp_tc_drop_ov(Fm, Lo, Hi)
            end
        end
    end
end).

%% State after a load `ins` at `j` through an unknown-offset TC base `tcu`: propagates `clob`/`stale` if the post-call
%% TC default or any tracked TC word (`>= 1000000`) holds it, else fresh.
% local
% -spec xav_a64_csp_step_tcu_load(list(), list(), integer()) -> list().
xav_a64_csp_step_tcu_load(St, Ins, J) ->
    Wm = xav_a64_gpr_write_mask(Ins),
    FmD = xav_a64_fp_dest_mask(Ins),
    Ov = al_map_fold(fun(Acc, K, T1) -> case ((Acc =:= clob) orelse (K < 1000000)) of
        true -> Acc;
        false -> case (T1 =:= clob) of
            true -> clob;
            false -> case (T1 =:= stale) of
                true -> stale;
                false -> Acc
            end
        end
    end end, nil, al_at(St, 64)),
    case al_truthy(member(Ov, [clob, stale])) of
        true -> xav_a64_csp_fresh_loop(xav_a64_csp_fresh_loop(St, Wm, 0, 31, 0, Ov), FmD, 0, 32, 32, Ov);
        false -> xav_a64_csp_write_fresh(St, Wm, FmD, J, 0, nil)
    end.

%% Memory and generic instructions of xav-a64-csp-step-raw: frame stores and loads through a frame address base, the
%% 8-byte words of the thread-context extra-argument area (`[x28 + 512 ..]`, kept in the frame map under
%% xav-a64-csp-tc-key until a call), register-offset and unknown-base frame/TC accesses, any other write fresh.
% local
% -spec xav_a64_csp_step_mem(list(), list(), integer(), list()) -> list().
xav_a64_csp_step_mem(St, Ins, J, Cx) ->
    Ss = xav_a64_csp_store_span(Ins),
    Ls = case (is_list(Ss) andalso Ss =/= []) of
        true -> nil;
        false -> xav_a64_csp_load_span(Ins)
    end,
    Bt = case (is_list(Ss) andalso Ss =/= []) of
        true -> xav_a64_csp_gtok(St, al_car(Ss), true);
        false -> case (is_list(Ls) andalso Ls =/= []) of
            true -> xav_a64_csp_gtok(St, al_car(Ls), true);
            false -> nil
        end
    end,
    Fo = case ((is_list(Bt) andalso Bt =/= []) andalso (al_car(Bt) =:= f)) of
        true -> al_cdr(Bt);
        false -> nil
    end,
    Tco = case ((is_list(Bt) andalso Bt =/= []) andalso (al_car(Bt) =:= tc)) of
        true -> al_cdr(Bt);
        false -> case (((is_list(Ss) andalso Ss =/= []) andalso (al_car(Ss) =:= 28)) orelse
            ((is_list(Ls) andalso Ls =/= []) andalso (al_car(Ls) =:= 28))) of
            true -> 0;
            false -> nil
        end
    end,
    Di = xav_a64_dyn_index(Ins),
    case ((Di >= 0) andalso
        (al_truthy(xav_a64_csp_addr_reg_p(St, xav_i2(Ins), true)) orelse
            al_truthy(xav_a64_csp_addr_reg_p(St, Di, nil)))) of
        true -> xav_a64_csp_fresh_loop(
            xav_a64_csp_fresh_loop(St, xav_a64_gpr_write_mask(Ins), 0, 31, 0, stale),
            xav_a64_fp_dest_mask(Ins),
            0,
            32,
            32,
            stale
        );
        false -> case ((is_list(Ss) andalso Ss =/= []) andalso al_truthy(fixnump(Fo))) of
            true -> xav_a64_csp_step_store(St, Ins, J, Fo, Cx);
            false -> case ((is_list(Ss) andalso Ss =/= []) andalso
                al_truthy(fixnump(Tco)) andalso
                (al_wrap((Tco + al_car(al_cdr(Ss)))) < 8704) andalso
                (al_wrap((Tco + al_cdr(al_cdr(Ss)))) > 512)) of
                true -> xav_a64_csp_step_tc_store(
                    St,
                    Ins,
                    al_wrap((Tco + al_car(al_cdr(Ss)))),
                    al_wrap((Tco + al_cdr(al_cdr(Ss))))
                );
                false -> case ((is_list(Ls) andalso Ls =/= []) andalso
                    al_truthy(fixnump(Tco)) andalso
                    (al_wrap((Tco + al_car(al_cdr(Ls)))) < 8704) andalso
                    (al_wrap((Tco + al_wrap((al_car(al_cdr(Ls)) + al_cdr(al_cdr(Ls)))))) > 512)) of
                    true -> xav_a64_csp_step_tc_load(
                        St,
                        Ins,
                        J,
                        al_wrap((Tco + al_car(al_cdr(Ls)))),
                        al_wrap((Tco + al_wrap((al_car(al_cdr(Ls)) + al_cdr(al_cdr(Ls))))))
                    );
                    false -> case (is_list(Ss) andalso Ss =/= []) of
                        true -> case ((Bt =:= fpu) andalso (not (Ins =:= ['str-x', 16, 31, 0]))) of
                            true -> al_put(St, 64, #{});
                            false -> St
                        end;
                        false -> case ((is_list(Ls) andalso Ls =/= []) andalso al_truthy(fixnump(Fo))) of
                            true -> xav_a64_csp_step_load(St, Ins, J, Fo, Cx);
                            false -> case ((is_list(Ls) andalso Ls =/= []) andalso (Bt =:= fpu)) of
                                true -> xav_a64_csp_step_fpu_load(St, Ins, J, Cx);
                                false -> case ((is_list(Ls) andalso Ls =/= []) andalso (Bt =:= tcu)) of
                                    true -> xav_a64_csp_step_tcu_load(St, Ins, J);
                                    false -> case al_truthy(xav_a64_csp_clo_env_load_p(St, Ins)) of
                                        true -> xav_a64_csp_gset(St, xav_i1(Ins), gcok);
                                        false -> Src = xav_a64_gpr_val_read_mask(Ins),
                                        Fsrc = xav_a64_fp_src_mask(Ins),
                                        xav_a64_csp_write_fresh(
                                            St,
                                            xav_a64_gpr_write_mask(Ins),
                                            xav_a64_fp_dest_mask(Ins),
                                            J,
                                            case (is_list(Ls) andalso Ls =/= []) of
                                                true -> 0;
                                                false -> Src
                                            end,
                                            case (not al_truthy(xav_a64_csp_non_ptr_op_p(Ins))) of
                                                true ->
                                                    case xav_a64_csp_mask_ptr_p(St, Src, 0, al_at(Cx, 2), al_at(Cx, 6)) of
                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                        _ ->
                                                            xav_a64_csp_fp_mask_ptr_p(St, Fsrc, 0, al_at(Cx, 2), al_at(Cx, 6))
                                                    end;
                                                false -> nil
                                            end
                                        )
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% State after `stp-pre rt1 rt2 base imm`: canonical frame prologue `(stp-pre 29 30 31 -2)` resets the frame map,
%% keeping TC words; any other `stp-pre` computes `new-base = tadd(base, imm*8)`, records the stored pair into the
%% frame map (for `(f . o)`), drops the frame map on `fpu`, or tracks TC extra-arg words for `(tc . o)` / `x28`, then
%% writes `new-base` back into `base`.
% local
% -spec xav_a64_csp_step_stp_pre(list(), list()) -> list().
xav_a64_csp_step_stp_pre(St, Ins) ->
    case (Ins =:= ['stp-pre', 29, 30, 31, -2]) of
        true -> al_put(al_put(al_put(St, 31, unk), 64, xav_a64_csp_tc_words(al_at(St, 64))), 65, undef);
        false ->
            Base = xav_i3(Ins),
            Off = al_wrap((8 * xav_i4(Ins))),
            Nb = xav_a64_csp_tadd(xav_a64_csp_gtok(St, Base, true), Off, unk),
            T1 = xav_a64_csp_gtok(St, xav_i1(Ins), nil),
            T2 = xav_a64_csp_gtok(St, xav_i2(Ins), nil),
            Tco = case ((is_list(Nb) andalso Nb =/= []) andalso (al_car(Nb) =:= tc)) of
                true -> al_cdr(Nb);
                false -> case (Base =:= 28) of
                    true -> Off;
                    false -> nil
                end
            end,
            S1 = case ((is_list(Nb) andalso Nb =/= []) andalso (al_car(Nb) =:= f)) of
                true -> Lo = al_cdr(Nb),
                al_put(St, 64, xav_a64_csp_fm_store(
    al_at(St, 64),
    Lo,
    al_wrap((Lo + 16)),
    [al_cons(Lo, T1), al_cons(al_wrap((Lo + 8)), T2)]
));
                false -> case (Nb =:= fpu) of
                    true -> al_put(St, 64, #{});
                    false -> case (al_truthy(fixnump(Tco)) andalso (Tco < 8704) andalso (al_wrap((Tco + 16)) > 512)) of
                        true -> Fm = al_at(St, 64),
                        K1 = xav_a64_csp_tc_key(Tco),
                        K2 = xav_a64_csp_tc_key(al_wrap((Tco + 8))),
                        M1 = case (K1 >= 0) of
                            true -> al_put(Fm, K1, T1);
                            false -> Fm
                        end,
                        al_put(St, 64, case (K2 >= 0) of
    true -> al_put(M1, K2, T2);
    false -> M1
end);
                        false -> St
                    end
                end
            end,
            case (Base =:= 31) of
                true -> al_put(S1, 31, Nb);
                false -> case (al_truthy(fixnump(Base)) andalso (Base >= 0) andalso (Base < 31)) of
                    true -> xav_a64_csp_gset(S1, Base, Nb);
                    false -> S1
                end
            end
    end.

%% State after `ldp-post rt1 rt2 base imm`: canonical epilogue `(ldp-post 29 30 31 2)` resets the frame map, keeping TC
%% words; any other `ldp-post` reads `base` before writeback, loads `rt1`/`rt2` from the tracked frame/TC words (or via
%% `fpu`/`tcu` load semantics so post-safepoint pops propagate `stale`/`clob`), and writes `tadd(base, imm*8)` to `base`.
% local
% -spec xav_a64_csp_step_ldp_post(list(), list(), integer(), list()) -> list().
xav_a64_csp_step_ldp_post(St, Ins, J, Cx) ->
    case (Ins =:= ['ldp-post', 29, 30, 31, 2]) of
        true -> al_put(al_put(al_put(al_put(al_put(St, 29, al_cons(f, 0)), 30, al_cons(i, J)), 31, unk), 64, xav_a64_csp_tc_words(al_at(St, 64))), 65, unk);
        false ->
            Base = xav_i3(Ins),
            Off = al_wrap((8 * xav_i4(Ins))),
            B = xav_a64_csp_gtok(St, Base, true),
            Nb = xav_a64_csp_tadd(B, Off, unk),
            R1 = xav_i1(Ins),
            R2 = xav_i2(Ins),
            Tco = case ((is_list(B) andalso B =/= []) andalso (al_car(B) =:= tc)) of
                true -> al_cdr(B);
                false -> case (Base =:= 28) of
                    true -> 0;
                    false -> nil
                end
            end,
            S1 = case ((is_list(B) andalso B =/= []) andalso (al_car(B) =:= f)) of
                true -> W = al_cdr(B),
                Fm = al_at(St, 64),
                Def = al_at(St, 65),
                xav_a64_csp_gset(
                    xav_a64_csp_gset(St, R1, al_map_get_or(Fm, W, Def)),
                    R2,
                    al_map_get_or(Fm, al_wrap((W + 8)), Def)
                );
                false -> case (B =:= fpu) of
                    true -> xav_a64_csp_step_fpu_load(St, Ins, J, Cx);
                    false -> case (al_truthy(fixnump(Tco)) andalso (Tco < 8704) andalso (al_wrap((Tco + 16)) > 512)) of
                        true -> Fm_1 = al_at(St, 64),
                        Def_1 = al_map_get_or(Fm_1, 1000000, unk),
                        K1 = xav_a64_csp_tc_key(Tco),
                        K2 = xav_a64_csp_tc_key(al_wrap((Tco + 8))),
                        xav_a64_csp_gset(
                            xav_a64_csp_gset(
                                St,
                                R1,
                                case (K1 >= 0) of
                                    true -> al_map_get_or(Fm_1, K1, Def_1);
                                    false -> al_cons(i, J)
                                end
                            ),
                            R2,
                            case (K2 >= 0) of
                                true -> al_map_get_or(Fm_1, K2, Def_1);
                                false -> al_cons(i, J)
                            end
                        );
                        false -> case (B =:= tcu) of
                            true -> xav_a64_csp_step_tcu_load(St, Ins, J);
                            false -> case (Base =:= 31) of
                                true -> xav_a64_csp_step_fpu_load(St, Ins, J, Cx);
                                false -> xav_a64_csp_write_fresh(St, xav_a64_gpr_write_mask(Ins), 0, J, 0, nil)
                            end
                        end
                    end
                end
            end,
            case (Base =:= 31) of
                true -> al_put(S1, 31, Nb);
                false -> case (al_truthy(fixnump(Base)) andalso (Base >= 0) andalso (Base < 31)) of
                    true -> xav_a64_csp_gset(S1, Base, Nb);
                    false -> S1
                end
            end
    end.

%% Diagnostic for non-canonical `stp-pre` / `ldp-post` through an unknown-offset frame (`fpu`) or TC (`tcu`) base, or
%% a non-canonical `ldp-post` reading an uninitialized frame slot below `x29`, or nil.
% local
% -spec xav_a64_csp_pp_err(list(), list(), integer(), integer()) -> string() | nil.
xav_a64_csp_pp_err(St, Ins, J, Nn) ->
    Op = al_car(Ins),
    case ((Op =:= 'stp-pre') andalso (not (Ins =:= ['stp-pre', 29, 30, 31, -2]))) of
        true -> Nb = xav_a64_csp_tadd(xav_a64_csp_gtok(St, xav_i3(Ins), true), al_wrap((8 * xav_i4(Ins))), unk),
        case (Nb =:= fpu) of
            true -> ("@" ++ al_str(J) ++ ": store through an x29-derived register of unknown offset");
            false -> case (Nb =:= tcu) of
                true -> ("@" ++ al_str(J) ++ ": store through a thread-context register of unknown offset");
                false -> nil
            end
        end;
        false -> case ((Op =:= 'ldp-post') andalso (not (Ins =:= ['ldp-post', 29, 30, 31, 2]))) of
            true -> B = xav_a64_csp_gtok(St, xav_i3(Ins), true),
            case ((B =:= fpu) andalso (not (Ins =:= ['ldp-post', 9, 30, 31, 2]))) of
                true -> ("@" ++ al_str(J) ++ ": load through an x29-derived register of unknown offset");
                false -> case (B =:= tcu) of
                    true -> ("@" ++ al_str(J) ++ ": load through a thread-context register of unknown offset");
                    false -> case ((is_list(B) andalso B =/= []) andalso
                        (al_car(B) =:= f) andalso
                        (al_cdr(B) < 0) andalso
                        ((al_map_get_or(al_at(St, 64), al_cdr(B), al_at(St, 65)) =:= undef) orelse
                            ((al_wrap((al_cdr(B) + 8)) < 0) andalso
                                (al_map_get_or(al_at(St, 64), al_wrap((al_cdr(B) + 8)), al_at(St, 65)) =:= undef)))) of
                        true -> ("@" ++ al_str(J) ++ ": load of " ++ case al_truthy(xav_a64_csp_in_fp_p(al_cdr(B), Nn)) of
    true -> "a GC";
    false -> "a raw"
end ++ " frame slot [x29 - " ++ al_str(al_wrap((0 - al_cdr(B)))) ++ "] that no store on some path to it writes");
                        false -> nil
                    end
                end
            end;
            false -> nil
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

