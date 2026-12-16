% [Alien pure view (erlang) | 51 fns, 0 structs | 0 effectful]
-module(acr_ets_wheel).
-export([wheel_new/2, wheel_cur/1, wheel_live/1, wheel_ret0/1, wheel_ret1/1, wheel_exp_cnt/1, wheel_exp_head/1, wheel_can_alloc_p/1, wheel_node_exp/2, wheel_node_ht/2, wheel_set_ht/3, wheel_schedule/4, wheel_cancel/2, wheel_advance/2, wheel_pop_expired/1]).

% module acr_ets_wheel

%% Arena header offset: current monotonic tick cursor.
% local
% -spec w_off_cur() -> integer().
w_off_cur() ->
    0.

%% Arena header offset: active scheduled TTL node count.
% local
% -spec w_off_live() -> integer().
w_off_live() ->
    1.

%% Arena header offset: allocated node pool capacity.
% local
% -spec w_off_pcap() -> integer().
w_off_pcap() ->
    2.

%% Arena header offset: bump high-water mark of pool nodes.
% local
% -spec w_off_plen() -> integer().
w_off_plen() ->
    3.

%% Arena header offset: freelist head node id (-1 if empty).
% local
% -spec w_off_free() -> integer().
w_off_free() ->
    4.

%% Arena header offset: Level 0 occupancy bitmap (Levels 0..4 occupy 5..9).
% local
% -spec w_off_bm0() -> integer().
w_off_bm0() ->
    5.

%% Arena header offset: scratch return slot 0.
% local
% -spec w_off_ret0() -> integer().
w_off_ret0() ->
    10.

%% Arena header offset: scratch return slot 1.
% local
% -spec w_off_ret1() -> integer().
w_off_ret1() ->
    11.

%% Arena header offset: head of pending expired node list (-1 if empty).
% local
% -spec w_off_exp_head() -> integer().
w_off_exp_head() ->
    12.

%% Arena header offset: count of nodes waiting on the expired list.
% local
% -spec w_off_exp_cnt() -> integer().
w_off_exp_cnt() ->
    13.

%% Arena offset: start of the 161 bucket head pointers (5*32 + 1 overflow).
% local
% -spec w_off_buckets() -> integer().
w_off_buckets() ->
    16.

%% Arena offset: start of the 4-word-per-node pool.
% local
% -spec w_off_pool() -> integer().
w_off_pool() ->
    177.

%% Bucket index for overflow entries (>= 2^25 ticks ahead).
% local
% -spec w_bkt_ovf() -> integer().
w_bkt_ovf() ->
    160.

%% Sentinel bucket id marking a node queued on the expired list.
% local
% -spec w_bkt_exp() -> integer().
w_bkt_exp() ->
    254.

%% Sentinel bucket id marking a detached or free node.
% local
% -spec w_bkt_none() -> integer().
w_bkt_none() ->
    255.

%% Hard maximum pool node count per wheel (177 + 4*4194304 <= 33554432).
% local
% -spec w_max_pcap() -> integer().
w_max_pcap() ->
    4194304.

%% Round n up to a power of two in [16, w-max-pcap].
% local
% -spec next_pow2(integer(), integer()) -> integer().
next_pow2(N, P) ->
    case ((P >= N) orelse (P >= w_max_pcap())) of
        true -> P;
        false -> case (N >= w_max_pcap()) of
            true -> w_max_pcap();
            false -> al_wrap((1 bsl (al_wrap((64 - i64_clz(al_wrap((N - 1))))) band 63)))
        end
    end.

%% Initialize all 161 bucket heads to -1 (empty).
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec init_buckets(list(integer()), integer()) -> list(integer()).
init_buckets(W, I) ->
    case (I >= 161) of
        true -> W;
        false -> init_buckets(i64_vec_set(W, al_wrap((w_off_buckets() + I)), -1), al_wrap((I + 1)))
    end.

%% Create a fresh timing wheel at start-tick with initial pool capacity init-cap.
% !unique: -> !i64-vec
% -spec wheel_new(integer(), integer()) -> list(integer()).
wheel_new(StartTick, InitCap) ->
    Pcap = next_pow2(
        case (InitCap < 16) of
            true -> 16;
            false -> InitCap
        end,
        16
    ),
    W0 = al_vec(lists:duplicate(al_wrap((w_off_pool() + al_wrap((Pcap bsl 2)))), 0)),
    W1 = i64_vec_set(
        i64_vec_set(i64_vec_set(W0, w_off_cur(), StartTick), w_off_pcap(), Pcap),
        w_off_free(),
        -1
    ),
    W2 = i64_vec_set(W1, w_off_exp_head(), -1),
    init_buckets(W2, 0).

%% Return the wheel's current tick cursor.
% &borrow: W: &i64-vec
% -spec wheel_cur(list(integer())) -> integer().
wheel_cur(W) ->
    al_at(W, w_off_cur()).

%% Return the count of active scheduled TTL nodes.
% &borrow: W: &i64-vec
% -spec wheel_live(list(integer())) -> integer().
wheel_live(W) ->
    al_at(W, w_off_live()).

%% Read scratch return slot 0 (allocated node id or popped ht-slot).
% &borrow: W: &i64-vec
% -spec wheel_ret0(list(integer())) -> integer().
wheel_ret0(W) ->
    al_at(W, w_off_ret0()).

%% Read scratch return slot 1 (popped node id or metadata).
% &borrow: W: &i64-vec
% -spec wheel_ret1(list(integer())) -> integer().
wheel_ret1(W) ->
    al_at(W, w_off_ret1()).

%% Return the number of due nodes waiting on the expired list.
% &borrow: W: &i64-vec
% -spec wheel_exp_cnt(list(integer())) -> integer().
wheel_exp_cnt(W) ->
    al_at(W, w_off_exp_cnt()).

%% Return the head node id of the pending expired list (-1 if empty).
% &borrow: W: &i64-vec
% -spec wheel_exp_head(list(integer())) -> integer().
wheel_exp_head(W) ->
    al_at(W, w_off_exp_head()).

%% True iff allocating one new wheel node will succeed without hitting the 4,194,304-node cap.
% &borrow: W: &i64-vec
% -spec wheel_can_alloc_p(list(integer())) -> boolean().
wheel_can_alloc_p(W) ->
    ((al_at(W, w_off_free()) >= 0) orelse
        (al_at(W, w_off_plen()) < al_at(W, w_off_pcap())) orelse
        (al_at(W, w_off_pcap()) < w_max_pcap())).

%% Base word index of node nid inside the wheel arena.
% local
% -spec node_base(integer()) -> integer().
node_base(Nid) ->
    al_wrap((w_off_pool() + al_wrap((Nid bsl 2)))).

%% Pack bucket id (0..255) and hash-table slot (-2..2^28) into one positive fixnum.
% local
% -spec pack_meta(integer(), integer()) -> integer().
pack_meta(Bkt, Ht) ->
    (al_wrap(((Bkt band 255) bsl 32)) bor (al_wrap((Ht + 4)) band 4294967295)).

%% Extract bucket id from packed node metadata.
% local
% -spec meta_bkt(integer()) -> integer().
meta_bkt(M) ->
    ((M bsr 32) band 255).

%% Extract hash-table slot from packed node metadata.
% local
% -spec meta_ht(integer()) -> integer().
meta_ht(M) ->
    al_wrap(((M band 4294967295) - 4)).

%% True iff nid is an allocated node index in [0, plen).
% local
% &borrow: W: &i64-vec
% -spec valid_nid_p(list(integer()), integer()) -> boolean().
valid_nid_p(W, Nid) ->
    ((Nid >= 0) andalso (Nid < al_at(W, w_off_plen()))).

%% Return the exact expiration tick stored for node nid, or 0 when nid is out of bounds or unallocated.
% &borrow: W: &i64-vec
% -spec wheel_node_exp(list(integer()), integer()) -> integer().
wheel_node_exp(W, Nid) ->
    case al_truthy(valid_nid_p(W, Nid)) of
        true -> al_at(W, node_base(Nid));
        false -> 0
    end.

%% Return the hash-table slot back-pointer stored for node nid, or -1 when nid is out of bounds or unallocated.
% &borrow: W: &i64-vec
% -spec wheel_node_ht(list(integer()), integer()) -> integer().
wheel_node_ht(W, Nid) ->
    case al_truthy(valid_nid_p(W, Nid)) of
        true -> meta_ht(al_at(W, al_wrap((node_base(Nid) + 3))));
        false -> -1
    end.

%% Update only the hash-table slot back-pointer of node nid after a shift or rehash.
% !unique: W: !i64-vec, -> !i64-vec
% -spec wheel_set_ht(list(integer()), integer(), integer()) -> list(integer()).
wheel_set_ht(W, Nid, NewHt) ->
    case (not al_truthy(valid_nid_p(W, Nid))) of
        true -> W;
        false ->
            Off = al_wrap((node_base(Nid) + 3)),
            Bkt = meta_bkt(al_at(W, Off)),
            i64_vec_set(W, Off, pack_meta(Bkt, NewHt))
    end.

%% Compute target bucket index (0..160) for exp across the 5 wheel levels + overflow (handles exp <= cur & 61-bit delta overflow).
% local
% -spec bucket_for(integer(), integer()) -> integer().
bucket_for(Cur, Exp) ->
    case (Exp =< Cur) of
        true -> (al_wrap((Cur + 1)) band 31);
        false -> case ((Cur < 0) andalso (Exp > al_wrap((1152921504606846975 + Cur)))) of
            true -> w_bkt_ovf();
            false -> D = al_wrap((Exp - Cur)),
            case (D < 32) of
                true -> (Exp band 31);
                false -> case (D < 1024) of
                    true -> al_wrap((32 + ((Exp bsr 5) band 31)));
                    false -> case (D < 32768) of
                        true -> al_wrap((64 + ((Exp bsr 10) band 31)));
                        false -> case (D < 1048576) of
                            true -> al_wrap((96 + ((Exp bsr 15) band 31)));
                            false -> case (D < 33554432) of
                                true -> al_wrap((128 + ((Exp bsr 20) band 31)));
                                false -> w_bkt_ovf()
                            end
                        end
                    end
                end
            end
        end
    end.

%% Copy n words from src into dst in place.
% local
% !unique: Dst: !i64-vec, -> !i64-vec
% &borrow: Src: &i64-vec
% -spec copy_words(list(integer()), list(integer()), integer(), integer()) -> list(integer()).
copy_words(Src, Dst, I, N) ->
    case (I >= N) of
        true -> Dst;
        false -> copy_words(Src, i64_vec_set(Dst, I, al_at(Src, I)), al_wrap((I + 1)), N)
    end.

%% Double the timing-wheel node pool capacity while preserving all live bucket links and indices.
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec wheel_grow(list(integer())) -> list(integer()).
wheel_grow(W) ->
    Pcap = al_at(W, w_off_pcap()),
    case (Pcap >= w_max_pcap()) of
        true -> error("acr_ets_wheel: pool capacity exceeded");
        false ->
            Ncap = al_wrap((Pcap bsl 1)),
            OldWords = al_wrap((w_off_pool() + al_wrap((Pcap bsl 2)))),
            Nw = copy_words(
                W,
                al_vec(lists:duplicate(al_wrap((w_off_pool() + al_wrap((Ncap bsl 2)))), 0)),
                0,
                OldWords
            ),
            i64_vec_set(Nw, w_off_pcap(), Ncap)
    end.

%% Link node nid at the head of bucket bkt and mark its level occupancy bitmap bit.
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec wheel_link(list(integer()), integer(), integer(), integer(), integer()) -> list(integer()).
wheel_link(W, Nid, Bkt, Ht, Exp) ->
    BOff = al_wrap((w_off_buckets() + Bkt)),
    OldHead = al_at(W, BOff),
    Nb = node_base(Nid),
    W1 = i64_vec_set(
        i64_vec_set(i64_vec_set(i64_vec_set(W, Nb, Exp), al_wrap((Nb + 1)), -1), al_wrap((Nb + 2)), OldHead),
        al_wrap((Nb + 3)),
        pack_meta(Bkt, Ht)
    ),
    W2 = case (OldHead >= 0) of
        true -> i64_vec_set(W1, al_wrap((node_base(OldHead) + 1)), Nid);
        false -> W1
    end,
    W3 = i64_vec_set(W2, BOff, Nid),
    case ((Bkt < w_bkt_ovf()) andalso (OldHead < 0)) of
        true ->
            BmOff = al_wrap((w_off_bm0() + (Bkt bsr 5))),
            Bit = al_wrap((1 bsl ((Bkt band 31) band 63))),
            OldBm = al_at(W3, BmOff),
            i64_vec_set(W3, BmOff, (OldBm bor Bit));
        false -> W3
    end.

%% Unlink node nid from its current bucket in O(1), clearing the bitmap bit if the bucket empties.
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec wheel_unlink(list(integer()), integer()) -> list(integer()).
wheel_unlink(W, Nid) ->
    Nb = node_base(Nid),
    Meta = al_at(W, al_wrap((Nb + 3))),
    Bkt = meta_bkt(Meta),
    case (Bkt >= 161) of
        true -> W;
        false ->
            Prev = al_at(W, al_wrap((Nb + 1))),
            Nxt = al_at(W, al_wrap((Nb + 2))),
            W1 = case (Prev >= 0) of
                true -> i64_vec_set(W, al_wrap((node_base(Prev) + 2)), Nxt);
                false ->
                    BOff = al_wrap((w_off_buckets() + Bkt)),
                    Wa = i64_vec_set(W, BOff, Nxt),
                    case ((Nxt < 0) andalso (Bkt < w_bkt_ovf())) of
                        true ->
                            BmOff = al_wrap((w_off_bm0() + (Bkt bsr 5))),
                            Bit = al_wrap((1 bsl ((Bkt band 31) band 63))),
                            OldBm = al_at(Wa, BmOff),
                            i64_vec_set(Wa, BmOff, (OldBm band (4294967295 bxor Bit)));
                        false -> Wa
                    end
            end,
            W2 = case (Nxt >= 0) of
                true -> i64_vec_set(W1, al_wrap((node_base(Nxt) + 1)), Prev);
                false -> W1
            end,
            i64_vec_set(W2, al_wrap((Nb + 3)), pack_meta(w_bkt_none(), meta_ht(Meta)))
    end.

%% Allocate a node id from the freelist or pool bump pointer, storing the id in W-RET0.
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec wheel_alloc_node(list(integer())) -> list(integer()).
wheel_alloc_node(W) ->
    Fh = al_at(W, w_off_free()),
    case (Fh >= 0) of
        true ->
            Nf = al_at(W, al_wrap((node_base(Fh) + 2))),
            i64_vec_set(i64_vec_set(W, w_off_free(), Nf), w_off_ret0(), Fh);
        false ->
            Plen = al_at(W, w_off_plen()),
            Pcap = al_at(W, w_off_pcap()),
            W1 = case (Plen >= Pcap) of
                true -> wheel_grow(W);
                false -> W
            end,
            i64_vec_set(i64_vec_set(W1, w_off_plen(), al_wrap((Plen + 1))), w_off_ret0(), Plen)
    end.

%% Push detached node nid onto the freelist.
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec wheel_free_node(list(integer()), integer()) -> list(integer()).
wheel_free_node(W, Nid) ->
    Fh = al_at(W, w_off_free()),
    Nb = node_base(Nid),
    i64_vec_set(
        i64_vec_set(i64_vec_set(W, al_wrap((Nb + 2)), Fh), al_wrap((Nb + 3)), pack_meta(w_bkt_none(), -1)),
        w_off_free(),
        Nid
    ).

%% Unlink a pending expired node nid from the doubly-linked W-EXP-HEAD list in O(1).
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec wheel_unlink_exp(list(integer()), integer()) -> list(integer()).
wheel_unlink_exp(W, Nid) ->
    Nb = node_base(Nid),
    Prev = al_at(W, al_wrap((Nb + 1))),
    Nxt = al_at(W, al_wrap((Nb + 2))),
    Meta = al_at(W, al_wrap((Nb + 3))),
    Ec = al_at(W, w_off_exp_cnt()),
    W1 = case (Prev >= 0) of
        true -> i64_vec_set(W, al_wrap((node_base(Prev) + 2)), Nxt);
        false -> i64_vec_set(W, w_off_exp_head(), Nxt)
    end,
    W2 = case (Nxt >= 0) of
        true -> i64_vec_set(W1, al_wrap((node_base(Nxt) + 1)), Prev);
        false -> W1
    end,
    i64_vec_set(
        i64_vec_set(
            W2,
            w_off_exp_cnt(),
            case (Ec > 0) of
                true -> al_wrap((Ec - 1));
                false -> 0
            end
        ),
        al_wrap((Nb + 3)),
        pack_meta(w_bkt_none(), meta_ht(Meta))
    ).

%% Schedule or refresh a TTL for ht-slot; returns new/reused nid in wheel-ret0.
% !unique: W: !i64-vec, -> !i64-vec
% -spec wheel_schedule(list(integer()), integer(), integer(), integer()) -> list(integer()).
wheel_schedule(W, OldNid, Ht, Exp) ->
    Cur = al_at(W, w_off_cur()),
    Bkt = bucket_for(Cur, Exp),
    Obkt = case al_truthy(valid_nid_p(W, OldNid)) of
        true -> meta_bkt(al_at(W, al_wrap((node_base(OldNid) + 3))));
        false -> w_bkt_none()
    end,
    case (Obkt < 161) of
        true -> W1 = wheel_unlink(W, OldNid),
        W2 = wheel_link(W1, OldNid, Bkt, Ht, Exp),
        i64_vec_set(W2, w_off_ret0(), OldNid);
        false -> case (Obkt =:= w_bkt_exp()) of
            true -> W1_1 = wheel_unlink_exp(W, OldNid),
            W2_1 = wheel_link(W1_1, OldNid, Bkt, Ht, Exp),
            Live = al_at(W2_1, w_off_live()),
            i64_vec_set(i64_vec_set(W2_1, w_off_live(), al_wrap((Live + 1))), w_off_ret0(), OldNid);
            false -> W1_2 = wheel_alloc_node(W),
            Nid = al_at(W1_2, w_off_ret0()),
            W2_2 = wheel_link(W1_2, Nid, Bkt, Ht, Exp),
            Live_1 = al_at(W2_2, w_off_live()),
            i64_vec_set(i64_vec_set(W2_2, w_off_live(), al_wrap((Live_1 + 1))), w_off_ret0(), Nid)
        end
    end.

%% Cancel an active or pending-expired TTL node in O(1) and return it to the freelist (idempotent on free/unallocated nodes).
% !unique: W: !i64-vec, -> !i64-vec
% -spec wheel_cancel(list(integer()), integer()) -> list(integer()).
wheel_cancel(W, Nid) ->
    case (not al_truthy(valid_nid_p(W, Nid))) of
        true -> W;
        false ->
            Bkt = meta_bkt(al_at(W, al_wrap((node_base(Nid) + 3)))),
            case (Bkt =:= w_bkt_none()) of
                true -> W;
                false -> case (Bkt =:= w_bkt_exp()) of
                    true -> wheel_free_node(wheel_unlink_exp(W, Nid), Nid);
                    false -> W1 = wheel_unlink(W, Nid),
                    W2 = wheel_free_node(W1, Nid),
                    Live = al_at(W2, w_off_live()),
                    i64_vec_set(
                        W2,
                        w_off_live(),
                        case (Live > 0) of
                            true -> al_wrap((Live - 1));
                            false -> 0
                        end
                    )
                end
            end
    end.

%% Build a 32-bit cyclic inclusive mask over buckets [lo..hi] modulo 32.
% local
% -spec range_mask32(integer(), integer()) -> integer().
range_mask32(Lo, Hi) ->
    case (Lo =< Hi) of
        true -> al_wrap((al_wrap((al_wrap((1 bsl (al_wrap((al_wrap((Hi - Lo)) + 1)) band 63))) - 1)) bsl (Lo band 63)));
        false ->
            HiMask = al_wrap((al_wrap((al_wrap((1 bsl (al_wrap((32 - Lo)) band 63))) - 1)) bsl (Lo band 63))),
            LoMask = al_wrap((al_wrap((1 bsl (al_wrap((Hi + 1)) band 63))) - 1)),
            (HiMask bor LoMask)
    end.

%% Walk a detached bucket chain: queue exp <= now nodes on doubly-linked W-EXP-HEAD and re-insert survivors at now.
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec drain_chain(list(integer()), integer(), integer()) -> list(integer()).
drain_chain(W, Nid, Now) ->
    case (Nid < 0) of
        true -> W;
        false ->
            Nb = node_base(Nid),
            Exp = al_at(W, Nb),
            Nxt = al_at(W, al_wrap((Nb + 2))),
            Ht = meta_ht(al_at(W, al_wrap((Nb + 3)))),
            case (Exp =< Now) of
                true ->
                    Eh = al_at(W, w_off_exp_head()),
                    Ec = al_at(W, w_off_exp_cnt()),
                    Live = al_at(W, w_off_live()),
                    W1 = i64_vec_set(
                        i64_vec_set(i64_vec_set(W, al_wrap((Nb + 1)), -1), al_wrap((Nb + 2)), Eh),
                        al_wrap((Nb + 3)),
                        pack_meta(w_bkt_exp(), Ht)
                    ),
                    W1b = case (Eh >= 0) of
                        true -> i64_vec_set(W1, al_wrap((node_base(Eh) + 1)), Nid);
                        false -> W1
                    end,
                    W2 = i64_vec_set(
                        i64_vec_set(i64_vec_set(W1b, w_off_exp_head(), Nid), w_off_exp_cnt(), al_wrap((Ec + 1))),
                        w_off_live(),
                        case (Live > 0) of
                            true -> al_wrap((Live - 1));
                            false -> 0
                        end
                    ),
                    drain_chain(W2, Nxt, Now);
                false ->
                    Bkt = bucket_for(Now, Exp),
                    W1_1 = wheel_link(W, Nid, Bkt, Ht, Exp),
                    drain_chain(W1_1, Nxt, Now)
            end
    end.

%% Drain all non-empty buckets indicated by bitmask todo within wheel level lvl.
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec sweep_mask(list(integer()), integer(), integer(), integer()) -> list(integer()).
sweep_mask(W, Lvl, Todo, Now) ->
    case (Todo =:= 0) of
        true -> W;
        false ->
            BitIdx = i64_ctz(Todo),
            Bkt = al_wrap((al_wrap((Lvl bsl 5)) + BitIdx)),
            BOff = al_wrap((w_off_buckets() + Bkt)),
            Head = al_at(W, BOff),
            BmOff = al_wrap((w_off_bm0() + Lvl)),
            Bm = (al_at(W, BmOff) band (4294967295 bxor al_wrap((1 bsl (BitIdx band 63))))),
            W1 = i64_vec_set(i64_vec_set(W, BOff, -1), BmOff, Bm),
            W2 = drain_chain(W1, Head, Now),
            sweep_mask(W2, Lvl, (Todo band al_wrap((Todo - 1))), Now)
    end.

%% Sweep one wheel level (0..4) across all slots crossed when advancing from cur to now.
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec sweep_level(list(integer()), integer(), integer(), integer()) -> list(integer()).
sweep_level(W, Lvl, Cur, Now) ->
    Shift = al_wrap((Lvl * 5)),
    CLo = (Cur bsr (Shift band 63)),
    CHi = (Now bsr (Shift band 63)),
    case (CHi =< CLo) of
        true -> W;
        false ->
            Bm = al_at(W, al_wrap((w_off_bm0() + Lvl))),
            case (Bm =:= 0) of
                true -> W;
                false ->
                    Ovf = ((CLo < 0) andalso (CHi > al_wrap((1152921504606846975 + CLo)))),
                    Todo = case (al_truthy(Ovf) orelse (al_wrap((CHi - CLo)) >= 32)) of
                        true -> Bm;
                        false -> (Bm band range_mask32((al_wrap((CLo + 1)) band 31), (CHi band 31)))
                    end,
                    sweep_mask(W, Lvl, Todo, Now)
            end
    end.

%% Sweep the overflow bucket whenever now crosses a 2^25-tick boundary beyond cur.
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec sweep_overflow(list(integer()), integer(), integer()) -> list(integer()).
sweep_overflow(W, Cur, Now) ->
    case ((Now bsr 25) =< (Cur bsr 25)) of
        true -> W;
        false ->
            BOff = al_wrap((w_off_buckets() + w_bkt_ovf())),
            Head = al_at(W, BOff),
            case (Head < 0) of
                true -> W;
                false -> drain_chain(i64_vec_set(W, BOff, -1), Head, Now)
            end
    end.

%% Advance the timing wheel to now, queuing all due entries onto W-EXP-HEAD in O(1) idle / O(K) due.
% !unique: W: !i64-vec, -> !i64-vec
% -spec wheel_advance(list(integer()), integer()) -> list(integer()).
wheel_advance(W, Now) ->
    Cur = al_at(W, w_off_cur()),
    case (Now =< Cur) of
        true -> W;
        false -> case (al_at(W, w_off_live()) =:= 0) of
            true -> i64_vec_set(W, w_off_cur(), Now);
            false -> W0 = sweep_level(W, 0, Cur, Now),
            W1 = sweep_level(W0, 1, Cur, Now),
            W2 = sweep_level(W1, 2, Cur, Now),
            W3 = sweep_level(W2, 3, Cur, Now),
            W4 = sweep_level(W3, 4, Cur, Now),
            W5 = sweep_overflow(W4, Cur, Now),
            i64_vec_set(W5, w_off_cur(), Now)
        end
    end.

%% Pop one expired node from W-EXP-HEAD, free it, and return (ht-slot in ret0, nid in ret1; -1 when empty).
% !unique: W: !i64-vec, -> !i64-vec
% -spec wheel_pop_expired(list(integer())) -> list(integer()).
wheel_pop_expired(W) ->
    Eh = al_at(W, w_off_exp_head()),
    case (Eh < 0) of
        true -> i64_vec_set(i64_vec_set(W, w_off_ret0(), -1), w_off_ret1(), -1);
        false ->
            Nb = node_base(Eh),
            Nxt = al_at(W, al_wrap((Nb + 2))),
            Ht = meta_ht(al_at(W, al_wrap((Nb + 3)))),
            Ec = al_at(W, w_off_exp_cnt()),
            W0 = case (Nxt >= 0) of
                true -> i64_vec_set(W, al_wrap((node_base(Nxt) + 1)), -1);
                false -> W
            end,
            W1 = i64_vec_set(
                i64_vec_set(W0, w_off_exp_head(), Nxt),
                w_off_exp_cnt(),
                case (Ec > 0) of
                    true -> al_wrap((Ec - 1));
                    false -> 0
                end
            ),
            W2 = wheel_free_node(W1, Eh),
            i64_vec_set(i64_vec_set(W2, w_off_ret0(), Ht), w_off_ret1(), Eh)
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

