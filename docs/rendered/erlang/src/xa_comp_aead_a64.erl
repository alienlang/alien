% [Alien pure view (erlang) | 57 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_a64_aead_leaf_ir/2]).

%% Emit `dst = SubWord(src)` for a 32-bit word: broadcast it to all four columns so ShiftRows is the identity, then
%% AESE against the zero key in v6 (clobbers v7).
% local
xa_a64ae_subword(Acc, Dst, Src) ->
    _Th1 = Acc,
    _Th2 = al_cons(['v-dup-gpr', s4, 7, Src], _Th1),
    _Th3 = al_cons(['v-aese', 7, 6], _Th2),
    al_cons(['v-umov-s', Dst, 7, 0], _Th3).

%% Store 32-bit words from registers `regs` to consecutive `[sp + off]` slots.
% local
xa_a64ae_store_words(Acc, Regs, Off) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Acc;
        false -> xa_a64ae_store_words(al_cons(['str-w', al_car(Regs), 31, Off], Acc), al_cdr(Regs), (Off + 4))
    end.

%% Load 32-bit words from `[base + off]` into registers `regs`.
% local
xa_a64ae_load_words(Acc, Regs, Base, Off) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Acc;
        false -> xa_a64ae_load_words(al_cons(['ldr-w', al_car(Regs), Base, Off], Acc), al_cdr(Regs), Base, (Off + 4))
    end.

%% Apply the FIPS 197 prefix chain `w[0] ^= t; w[i] ^= w[i-1]` over registers `regs`.
% local
xa_a64ae_chain(Acc, Prev, Regs) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Acc;
        false ->
            xa_a64ae_chain(
                al_cons(['eor-r', al_car(Regs), al_car(Regs), Prev], Acc),
                al_car(Regs),
                al_cdr(Regs)
            )
    end.

%% Emit one expansion step: `t` = SubWord(`src`) (rotated with rcon when `rcon` > 0), chain over `regs`, store at
%% `[sp + off]` (uses x9, x10).
% local
xa_a64ae_exp_step(Acc, Src, Rcon, Regs, Off) ->
    A0 = xa_a64ae_subword(Acc, 9, Src),
    A1 = case (Rcon > 0) of
        true ->
            _Th1 = A0,
            _Th2 = al_cons(['ror-i32', 9, 9, 8], _Th1),
            _Th3 = al_cons([movz, 10, Rcon, 0], _Th2),
            al_cons(['eor-r', 9, 9, 10], _Th3);
        false -> A0
    end,
    xa_a64ae_store_words(xa_a64ae_chain(A1, 9, Regs), Regs, Off).

%% AES-128 schedule rounds from words x1..x4 into `[sp + off]`.
% local
xa_a64ae_exp128_loop(Acc, Rcons, Off) ->
    case (Rcons =:= nil orelse Rcons =:= []) of
        true -> Acc;
        false ->
            xa_a64ae_exp128_loop(
                xa_a64ae_exp_step(Acc, 4, al_car(Rcons), [1, 2, 3, 4], Off),
                al_cdr(Rcons),
                (Off + 16)
            )
    end.

%% AES-256 schedule rounds from words x1..x8: even keys from SubWord(RotWord(w7)) + rcon, odd keys from SubWord(w3).
% local
xa_a64ae_exp256_loop(Acc, Rcons, Off) ->
    A1 = xa_a64ae_exp_step(Acc, 8, al_car(Rcons), [1, 2, 3, 4], Off),
    case al_null(al_cdr(Rcons)) of
        true -> A1;
        false ->
            xa_a64ae_exp256_loop(
                xa_a64ae_exp_step(A1, 4, 0, [5, 6, 7, 8], (Off + 16)),
                al_cdr(Rcons),
                (Off + 32)
            )
    end.

%% Load round keys rk[i..nr] from `[sp + 16 * i]` into v(16 + i).
% local
xa_a64ae_load_keys(Acc, I, Nr) ->
    case (I > Nr) of
        true -> Acc;
        false -> xa_a64ae_load_keys(al_cons(['ldr-q', (16 + I), 31, (16 * I)], Acc), (I + 1), Nr)
    end.

%% Expand the AES key at `[x11]` (`nr` = 10: 16 bytes, 14: 32 bytes) into `[sp + 0..]` and v16..v(16 + nr).
%% Clobbers x1..x10, v6 and v7.
% local
xa_a64ae_expand(Acc, Nr) ->
    A0 = al_cons(['v-movi0', 6], Acc),
    xa_a64ae_load_keys(
        case (Nr == 14) of
            true ->
                xa_a64ae_exp256_loop(
                    xa_a64ae_store_words(
                        xa_a64ae_load_words(A0, [1, 2, 3, 4, 5, 6, 7, 8], 11, 0),
                        [1, 2, 3, 4, 5, 6, 7, 8],
                        0
                    ),
                    [1, 2, 4, 8, 16, 32, 64],
                    32
                );
            false ->
                xa_a64ae_exp128_loop(
                    xa_a64ae_store_words(xa_a64ae_load_words(A0, [1, 2, 3, 4], 11, 0), [1, 2, 3, 4], 0),
                    [1, 2, 4, 8, 16, 32, 64, 128, 27, 54],
                    16
                )
        end,
        0,
        Nr
    ).

%% Apply AES rounds r..nr to block register `b` (AESE + AESMC pairs, final AESE + EOR with rk[nr]).
% local
xa_a64ae_enc1_loop(Acc, B, R, Nr) ->
    case (R == (Nr - 1)) of
        true -> [['v-eor', B, B, (16 + Nr)] | al_cons(['v-aese', B, (16 + R)], Acc)];
        false -> xa_a64ae_enc1_loop([['v-aesmc', B, B] | al_cons(['v-aese', B, (16 + R)], Acc)], B, (R + 1), Nr)
    end.

%% Encrypt block register `b` in place with `nr` rounds.
% local
xa_a64ae_enc1(Acc, B, Nr) ->
    xa_a64ae_enc1_loop(Acc, B, 0, Nr).

%% Apply AES rounds r..nr to the 4 independent blocks v0..v3, keeping fusible AESE/AESMC pairs adjacent.
% local
xa_a64ae_enc4_loop(Acc, R, Nr) ->
    case (R == (Nr - 1)) of
        true ->
            _Th1 = Acc,
            _Th2 = al_cons(['v-aese', 0, (16 + R)], _Th1),
            _Th3 = al_cons(['v-aese', 1, (16 + R)], _Th2),
            _Th4 = al_cons(['v-aese', 2, (16 + R)], _Th3),
            _Th5 = al_cons(['v-aese', 3, (16 + R)], _Th4),
            _Th6 = al_cons(['v-eor', 0, 0, (16 + Nr)], _Th5),
            _Th7 = al_cons(['v-eor', 1, 1, (16 + Nr)], _Th6),
            _Th8 = al_cons(['v-eor', 2, 2, (16 + Nr)], _Th7),
            al_cons(['v-eor', 3, 3, (16 + Nr)], _Th8);
        false ->
            xa_a64ae_enc4_loop(
                begin
                    _Th1_1 = Acc,
                    _Th2_1 = al_cons(['v-aese', 0, (16 + R)], _Th1_1),
                    _Th3_1 = al_cons(['v-aesmc', 0, 0], _Th2_1),
                    _Th4_1 = al_cons(['v-aese', 1, (16 + R)], _Th3_1),
                    _Th5_1 = al_cons(['v-aesmc', 1, 1], _Th4_1),
                    _Th6_1 = al_cons(['v-aese', 2, (16 + R)], _Th5_1),
                    _Th7_1 = al_cons(['v-aesmc', 2, 2], _Th6_1),
                    _Th8_1 = al_cons(['v-aese', 3, (16 + R)], _Th7_1),
                    al_cons(['v-aesmc', 3, 3], _Th8_1)
                end,
                (R + 1),
                Nr
            )
    end.

%% Start a 128x128 product of block register `a` by H power `h`: v4 = a.lo*h.lo, v5 = a.hi*h.hi,
%% v6 = a.hi*h.lo ^ a.lo*h.hi (clobbers `a` and v7).
% local
xa_a64ae_mul_first(Acc, A, H) ->
    _Th1 = Acc,
    _Th2 = al_cons(['v-pmull', 4, A, H], _Th1),
    _Th3 = al_cons(['v-pmull2', 5, A, H], _Th2),
    _Th4 = al_cons(['v-ext', A, A, A, 8], _Th3),
    _Th5 = al_cons(['v-pmull', 6, A, H], _Th4),
    _Th6 = al_cons(['v-pmull2', 7, A, H], _Th5),
    al_cons(['v-eor', 6, 6, 7], _Th6).

%% Accumulate a further product `a * h` into v4/v5/v6 (clobbers `a` and v7).
% local
xa_a64ae_mul_acc(Acc, A, H) ->
    _Th1 = Acc,
    _Th2 = al_cons(['v-pmull', 7, A, H], _Th1),
    _Th3 = al_cons(['v-eor', 4, 4, 7], _Th2),
    _Th4 = al_cons(['v-pmull2', 7, A, H], _Th3),
    _Th5 = al_cons(['v-eor', 5, 5, 7], _Th4),
    _Th6 = al_cons(['v-ext', A, A, A, 8], _Th5),
    _Th7 = al_cons(['v-pmull', 7, A, H], _Th6),
    _Th8 = al_cons(['v-eor', 6, 6, 7], _Th7),
    _Th9 = al_cons(['v-pmull2', 7, A, H], _Th8),
    al_cons(['v-eor', 6, 6, 7], _Th9).

%% Reduce the 256-bit product (lo v4, hi v5, middle v6) into `out`: fold word 3 then word 2 by 0x87 (v15).
% local
xa_a64ae_reduce(Acc, Out) ->
    _Th1 = Acc,
    _Th2 = al_cons(['v-ext', 7, 4, 5, 8], _Th1),
    _Th3 = al_cons(['v-eor', 6, 6, 7], _Th2),
    _Th4 = al_cons(['v-pmull2', 7, 5, 15], _Th3),
    _Th5 = al_cons(['v-eor', 6, 6, 7], _Th4),
    _Th6 = al_cons(['v-pmull2', 7, 6, 15], _Th5),
    _Th7 = al_cons(['v-zip1-d', Out, 4, 6], _Th6),
    al_cons(['v-eor', Out, Out, 7], _Th7).

%% GHASH one raw block in v0 into X (v8): X = (X ^ rbit(v0)) * H.
% local
xa_a64ae_hash1(Acc) ->
    xa_a64ae_reduce(
        xa_a64ae_mul_first(
            begin
                _Th1 = Acc,
                _Th2 = al_cons(['v-rbit', 0, 0], _Th1),
                al_cons(['v-eor', 0, 0, 8], _Th2)
            end,
            0,
            11
        ),
        8
    ).

%% GHASH 4 raw blocks v0..v3 with one reduction: X = (X ^ C0) * H^4 ^ C1 * H^3 ^ C2 * H^2 ^ C3 * H.
% local
xa_a64ae_hash4(Acc) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons(['v-rbit', 0, 0], _Th1),
        _Th3 = al_cons(['v-rbit', 1, 1], _Th2),
        _Th4 = al_cons(['v-rbit', 2, 2], _Th3),
        _Th5 = al_cons(['v-rbit', 3, 3], _Th4),
        al_cons(['v-eor', 0, 0, 8], _Th5)
    end,
    A1 = xa_a64ae_mul_acc(xa_a64ae_mul_first(A0, 0, 14), 1, 13),
    xa_a64ae_reduce(xa_a64ae_mul_acc(xa_a64ae_mul_acc(A1, 2, 12), 3, 11), 8).

%% Copy `cnt` (1..15) bytes from `[src]` into the zeroed `[sp + 240]` block and load it into v0. The up-counting
%% frame index x16 = 240 + i < 240 + cnt bounds every stack store to the block (clobbers `src`, `cnt`, x16, x17).
% local
xa_a64ae_partial(Acc, Lbl, Src, Cnt) ->
    _Th1 = Acc,
    _Th2 = al_cons(['str-x', 31, 31, 240], _Th1),
    _Th3 = al_cons(['str-x', 31, 31, 248], _Th2),
    _Th4 = al_cons([movz, 16, 240, 0], _Th3),
    _Th5 = al_cons(['sub-i', Src, Src, 240], _Th4),
    _Th6 = al_cons(['add-i', Cnt, Cnt, 240], _Th5),
    _Th7 = al_cons([lbl, Lbl], _Th6),
    _Th8 = al_cons(['ldr-rb', 17, Src, 16, 0], _Th7),
    _Th9 = al_cons(['str-rb', 17, 31, 16, 0], _Th8),
    _Th10 = al_cons(['add-i', 16, 16, 1], _Th9),
    _Th11 = al_cons(['cmp-r', 16, Cnt], _Th10),
    _Th12 = al_cons([bcond, "lo", Lbl], _Th11),
    al_cons(['ldr-q', 0, 31, 240], _Th12).

%% GHASH `len` bytes at `[ptr]` (4-block aggregated, then 1-block, then zero-padded partial) into X; label prefix
%% `p` must be unique per call site. Clobbers `ptr` and `len` (the partial-block copy leaves them biased, not at
%% the buffer end), so callers reload them before reuse.
% local
xa_a64ae_hash_buf(Acc, P, Ptr, Len) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons([lbl, (P ++ "4")], _Th1),
        _Th3 = al_cons(['cmp-i', Len, 64], _Th2),
        _Th4 = al_cons([bcond, "lo", (P ++ "1")], _Th3),
        _Th5 = al_cons(['ldr-q', 0, Ptr, 0], _Th4),
        _Th6 = al_cons(['ldr-q', 1, Ptr, 16], _Th5),
        _Th7 = al_cons(['ldr-q', 2, Ptr, 32], _Th6),
        _Th8 = al_cons(['ldr-q', 3, Ptr, 48], _Th7),
        _Th9 = al_cons(['add-i', Ptr, Ptr, 64], _Th8),
        al_cons(['sub-i', Len, Len, 64], _Th9)
    end,
    A1 = begin
        _Th1_1 = xa_a64ae_hash4(A0),
        _Th2_1 = al_cons([b, (P ++ "4")], _Th1_1),
        _Th3_1 = al_cons([lbl, (P ++ "1")], _Th2_1),
        _Th4_1 = al_cons(['cmp-i', Len, 16], _Th3_1),
        _Th5_1 = al_cons([bcond, "lo", (P ++ "r")], _Th4_1),
        _Th6_1 = al_cons(['ldr-q', 0, Ptr, 0], _Th5_1),
        _Th7_1 = al_cons(['add-i', Ptr, Ptr, 16], _Th6_1),
        al_cons(['sub-i', Len, Len, 16], _Th7_1)
    end,
    A2 = begin
        _Th1_2 = xa_a64ae_hash1(A1),
        _Th2_2 = al_cons([b, (P ++ "1")], _Th1_2),
        _Th3_2 = al_cons([lbl, (P ++ "r")], _Th2_2),
        al_cons([cbz, Len, (P ++ "d")], _Th3_2)
    end,
    al_cons([lbl, (P ++ "d")], xa_a64ae_hash1(xa_a64ae_partial(A2, (P ++ "c"), Ptr, Len))).

%% Advance the CTR state and write the next big-endian counter block into `b`.
% local
xa_a64ae_ctr_next(Acc, B) ->
    _Th1 = Acc,
    _Th2 = al_cons(['v-add', s4, 9, 9, 10], _Th1),
    al_cons(['v-rev32', B, 9], _Th2).

%% Emit the leaf prologue: frame, d8..d15 saves, ctx in x15, key schedule for `nr` rounds.
% local
xa_a64ae_gcm_prologue(Acc, Nr) ->
    xa_a64ae_expand(
        begin
            _Th1 = Acc,
            _Th2 = al_cons(['sub-i', 31, 31, 352], _Th1),
            _Th3 = al_cons(['stp-d-off', 8, 9, 31, 36], _Th2),
            _Th4 = al_cons(['stp-d-off', 10, 11, 31, 38], _Th3),
            _Th5 = al_cons(['stp-d-off', 12, 13, 31, 40], _Th4),
            _Th6 = al_cons(['stp-d-off', 14, 15, 31, 42], _Th5),
            _Th7 = al_cons(['mov-rr', 15, 0], _Th6),
            al_cons(['ldr-x', 11, 15, 0], _Th7)
        end,
        Nr
    ).

%% Emit GCM setup: G, H^1..H^4, J0, E(K, J0) at `[sp + 256]`, CTR state, increment, zero X, ctx fields in x2..x9.
% local
xa_a64ae_gcm_setup(Acc, Nr) ->
    A0 = begin
        _Th1_1 = xa_a64ae_enc1(
            begin
                _Th1 = Acc,
                _Th2 = al_cons([movz, 9, 135, 0], _Th1),
                _Th3 = al_cons(['v-dup-gpr', d2, 15, 9], _Th2),
                al_cons(['v-movi0', 0], _Th3)
            end,
            0,
            Nr
        ),
        _Th2_1 = al_cons(['v-rbit', 11, 0], _Th1_1),
        al_cons(['v-mov', 0, 11], _Th2_1)
    end,
    A1 = xa_a64ae_reduce(xa_a64ae_mul_first(A0, 0, 11), 12),
    A2 = xa_a64ae_reduce(xa_a64ae_mul_first(al_cons(['v-mov', 0, 12], A1), 0, 11), 13),
    A3 = xa_a64ae_reduce(xa_a64ae_mul_first(al_cons(['v-mov', 0, 13], A2), 0, 11), 14),
    A4 = begin
        _Th1_2 = A3,
        _Th2_2 = al_cons(['ldr-x', 2, 15, 8], _Th1_2),
        _Th3_1 = al_cons(['ldr-x', 10, 2, 0], _Th2_2),
        _Th4 = al_cons(['ldr-w', 11, 2, 8], _Th3_1),
        _Th5 = al_cons(['str-x', 10, 31, 240], _Th4),
        _Th6 = al_cons(['str-w', 11, 31, 248], _Th5),
        _Th7 = al_cons([movz, 12, 256, 1], _Th6),
        _Th8 = al_cons(['str-w', 12, 31, 252], _Th7),
        _Th9 = al_cons(['ldr-q', 9, 31, 240], _Th8),
        al_cons(['v-mov', 0, 9], _Th9)
    end,
    _Th1_3 = xa_a64ae_enc1(A4, 0, Nr),
    _Th2_3 = al_cons(['str-q', 0, 31, 256], _Th1_3),
    _Th3_2 = al_cons(['v-rev32', 9, 9], _Th2_3),
    _Th4_1 = al_cons(['v-movi0', 10], _Th3_2),
    _Th5_1 = al_cons([movz, 12, 1, 0], _Th4_1),
    _Th6_1 = al_cons(['v-ins-s', 10, 12, 3], _Th5_1),
    _Th7_1 = al_cons(['v-movi0', 8], _Th6_1),
    _Th8_1 = al_cons(['ldr-x', 3, 15, 16], _Th7_1),
    _Th9_1 = al_cons(['ldr-x', 4, 15, 24], _Th8_1),
    _Th10 = al_cons(['ldr-x', 5, 15, 32], _Th9_1),
    _Th11 = al_cons(['ldr-x', 6, 15, 40], _Th10),
    _Th12 = al_cons(['ldr-x', 7, 15, 48], _Th11),
    _Th13 = al_cons(['ldr-x', 8, 15, 56], _Th12),
    al_cons(['ldr-x', 9, 15, 64], _Th13).

%% Emit the 4-block and 1-block CTR loops (x10 = in, x11 = remaining, x12 = out); seal hashes each ciphertext group.
% local
xa_a64ae_gcm_ctr_bulk(Acc, Nr, P) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons([lbl, (P ++ "_ctr")], _Th1),
        _Th3 = al_cons(['mov-rr', 10, 5], _Th2),
        _Th4 = al_cons(['mov-rr', 11, 6], _Th3),
        _Th5 = al_cons(['mov-rr', 12, 7], _Th4),
        _Th6 = al_cons([lbl, (P ++ "_b4")], _Th5),
        _Th7 = al_cons(['cmp-i', 11, 64], _Th6),
        al_cons([bcond, "lo", (P ++ "_b1")], _Th7)
    end,
    A1 = xa_a64ae_ctr_next(xa_a64ae_ctr_next(xa_a64ae_ctr_next(xa_a64ae_ctr_next(A0, 0), 1), 2), 3),
    A2 = begin
        _Th1_1 = xa_a64ae_enc4_loop(A1, 0, Nr),
        _Th2_1 = al_cons(['ldr-q', 4, 10, 0], _Th1_1),
        _Th3_1 = al_cons(['ldr-q', 5, 10, 16], _Th2_1),
        _Th4_1 = al_cons(['ldr-q', 6, 10, 32], _Th3_1),
        _Th5_1 = al_cons(['ldr-q', 7, 10, 48], _Th4_1),
        _Th6_1 = al_cons(['v-eor', 0, 0, 4], _Th5_1),
        _Th7_1 = al_cons(['v-eor', 1, 1, 5], _Th6_1),
        _Th8 = al_cons(['v-eor', 2, 2, 6], _Th7_1),
        _Th9 = al_cons(['v-eor', 3, 3, 7], _Th8),
        _Th10 = al_cons(['str-q', 0, 12, 0], _Th9),
        _Th11 = al_cons(['str-q', 1, 12, 16], _Th10),
        _Th12 = al_cons(['str-q', 2, 12, 32], _Th11),
        _Th13 = al_cons(['str-q', 3, 12, 48], _Th12),
        _Th14 = al_cons(['add-i', 10, 10, 64], _Th13),
        _Th15 = al_cons(['add-i', 12, 12, 64], _Th14),
        _Th16 = al_cons(['sub-i', 11, 11, 64], _Th15),
        al_cons([cbnz, 9, (P ++ "_b4")], _Th16)
    end,
    A3 = begin
        _Th1_2 = xa_a64ae_hash4(A2),
        _Th2_2 = al_cons([b, (P ++ "_b4")], _Th1_2),
        _Th3_2 = al_cons([lbl, (P ++ "_b1")], _Th2_2),
        _Th4_2 = al_cons(['cmp-i', 11, 16], _Th3_2),
        al_cons([bcond, "lo", (P ++ "_rem")], _Th4_2)
    end,
    A4 = begin
        _Th1_3 = xa_a64ae_enc1(xa_a64ae_ctr_next(A3, 0), 0, Nr),
        _Th2_3 = al_cons(['ldr-q', 4, 10, 0], _Th1_3),
        _Th3_3 = al_cons(['v-eor', 0, 0, 4], _Th2_3),
        _Th4_3 = al_cons(['str-q', 0, 12, 0], _Th3_3),
        _Th5_2 = al_cons(['add-i', 10, 10, 16], _Th4_3),
        _Th6_2 = al_cons(['add-i', 12, 12, 16], _Th5_2),
        _Th7_2 = al_cons(['sub-i', 11, 11, 16], _Th6_2),
        al_cons([cbnz, 9, (P ++ "_b1")], _Th7_2)
    end,
    al_cons([b, (P ++ "_b1")], xa_a64ae_hash1(A4)).

%% Emit the 1..15 byte CTR tail: keystream at `[sp + 240]`, ciphertext copy zero-padded at `[sp + 272]` for seal. The
%% up-counting frame index x16 = 240 + i < 240 + x11 (x17 = x16 + 32) bounds every stack access to those blocks.
% local
xa_a64ae_gcm_ctr_tail(Acc, Nr, P) ->
    A0 = begin
        _Th1_1 = xa_a64ae_enc1(
            xa_a64ae_ctr_next(
                begin
                    _Th1 = Acc,
                    _Th2 = al_cons([lbl, (P ++ "_rem")], _Th1),
                    al_cons([cbz, 11, (P ++ "_pdone")], _Th2)
                end,
                0
            ),
            0,
            Nr
        ),
        _Th2_1 = al_cons(['str-q', 0, 31, 240], _Th1_1),
        _Th3 = al_cons(['str-x', 31, 31, 272], _Th2_1),
        _Th4 = al_cons(['str-x', 31, 31, 280], _Th3),
        _Th5 = al_cons([movz, 16, 240, 0], _Th4),
        _Th6 = al_cons(['sub-i', 10, 10, 240], _Th5),
        _Th7 = al_cons(['sub-i', 12, 12, 240], _Th6),
        _Th8 = al_cons(['add-i', 11, 11, 240], _Th7),
        _Th9 = al_cons([lbl, (P ++ "_rlp")], _Th8),
        _Th10 = al_cons(['ldr-rb', 13, 10, 16, 0], _Th9),
        _Th11 = al_cons(['ldr-rb', 14, 31, 16, 0], _Th10),
        _Th12 = al_cons(['eor-r', 13, 13, 14], _Th11),
        _Th13 = al_cons(['str-rb', 13, 12, 16, 0], _Th12),
        _Th14 = al_cons(['add-i', 17, 16, 32], _Th13),
        _Th15 = al_cons(['str-rb', 13, 31, 17, 0], _Th14),
        _Th16 = al_cons(['add-i', 16, 16, 1], _Th15),
        _Th17 = al_cons(['cmp-r', 16, 11], _Th16),
        _Th18 = al_cons([bcond, "lo", (P ++ "_rlp")], _Th17),
        _Th19 = al_cons([cbnz, 9, (P ++ "_ok")], _Th18),
        al_cons(['ldr-q', 0, 31, 272], _Th19)
    end,
    _Th1_2 = xa_a64ae_hash1(A0),
    _Th2_2 = al_cons([lbl, (P ++ "_pdone")], _Th1_2),
    al_cons([cbnz, 9, (P ++ "_ok")], _Th2_2).

%% Emit the length block, tag computation, seal store / open constant-time compare, and the common epilogue, which
%% restores d8..d15 and then zeroes v0..v7, v16..v31 and the key schedule / scratch frame [sp + 0, 288).
% local
xa_a64ae_gcm_final(Acc, P) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons([lbl, (P ++ "_len")], _Th1),
        _Th3 = al_cons(['ldr-x', 13, 15, 24], _Th2),
        _Th4 = al_cons(['ldr-x', 14, 15, 40], _Th3),
        _Th5 = al_cons([ubfm, 13, 13, 61, 60], _Th4),
        _Th6 = al_cons([ubfm, 14, 14, 61, 60], _Th5),
        _Th7 = al_cons([rev, 13, 13], _Th6),
        _Th8 = al_cons([rev, 14, 14], _Th7),
        _Th9 = al_cons(['str-x', 13, 31, 240], _Th8),
        _Th10 = al_cons(['str-x', 14, 31, 248], _Th9),
        al_cons(['ldr-q', 0, 31, 240], _Th10)
    end,
    _Th1_1 = xa_a64ae_hash1(A0),
    _Th2_1 = al_cons(['v-rbit', 0, 8], _Th1_1),
    _Th3_1 = al_cons(['ldr-q', 1, 31, 256], _Th2_1),
    _Th4_1 = al_cons(['v-eor', 0, 0, 1], _Th3_1),
    _Th5_1 = al_cons([cbz, 9, (P ++ "_st")], _Th4_1),
    _Th6_1 = al_cons(['ldr-q', 1, 8, 0], _Th5_1),
    _Th7_1 = al_cons(['v-eor', 0, 0, 1], _Th6_1),
    _Th8_1 = al_cons(['v-umov-d', 13, 0, 0], _Th7_1),
    _Th9_1 = al_cons(['v-umov-d', 14, 0, 1], _Th8_1),
    _Th10_1 = al_cons(['orr-r', 13, 13, 14], _Th9_1),
    _Th11 = al_cons([cbz, 13, (P ++ "_ctr")], _Th10_1),
    _Th12 = al_cons([movz, 0, 0, 0], _Th11),
    _Th13 = al_cons([b, (P ++ "_ret")], _Th12),
    _Th14 = al_cons([lbl, (P ++ "_st")], _Th13),
    _Th15 = al_cons(['str-q', 0, 8, 0], _Th14),
    _Th16 = al_cons([lbl, (P ++ "_ok")], _Th15),
    _Th17 = al_cons([movz, 0, 1, 0], _Th16),
    _Th18 = al_cons([lbl, (P ++ "_ret")], _Th17),
    _Th19 = al_cons(['ldp-d-off', 8, 9, 31, 36], _Th18),
    _Th20 = al_cons(['ldp-d-off', 10, 11, 31, 38], _Th19),
    _Th21 = al_cons(['ldp-d-off', 12, 13, 31, 40], _Th20),
    _Th22 = al_cons(['ldp-d-off', 14, 15, 31, 42], _Th21),
    _Th23 = xa_a64ae_wipe_tail(288, _Th22),
    _Th24 = al_cons(['add-i', 31, 31, 352], _Th23),
    _Th25 = al_cons(['str-x', 31, 28, 224], _Th24),
    al_cons([ret], _Th25).

%% Emit a complete AES-GCM leaf at label `lbl` for `nr` rounds with local label prefix `p`.
%% Flow: AAD hash; open hashes the ciphertext, verifies, then runs CTR; seal runs CTR + hash, then the tag.
% local
xa_a64ae_gcm_ir(Lbl, Nr, P) ->
    A0 = xa_a64ae_gcm_setup(xa_a64ae_gcm_prologue([[lbl, Lbl]], Nr), Nr),
    A1 = al_cons([cbz, 9, (P ++ "_ctr")], xa_a64ae_hash_buf(A0, (P ++ "_aad"), 3, 4)),
    A2 = begin
        _Th1 = A1,
        _Th2 = al_cons(['mov-rr', 10, 5], _Th1),
        al_cons(['mov-rr', 11, 6], _Th2)
    end,
    A3 = al_cons([b, (P ++ "_len")], xa_a64ae_hash_buf(A2, (P ++ "_auth"), 10, 11)),
    A4 = xa_a64ae_gcm_ctr_tail(xa_a64ae_gcm_ctr_bulk(A3, Nr, P), Nr, P),
    lists:reverse(xa_a64ae_gcm_final(A4, P)).

%% Zero v0..v7 and v16..v31, then store v0 over the frame `[sp + 0, n)` (round keys and scratch blocks), so no key
%% schedule, keystream or GHASH state survives a leaf's return.
% local
xa_a64ae_wipe_tail(N, Acc) ->
    xa_a64ae_wipe_frame(
        xa_a64ae_zero_vregs(
            Acc,
            [0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31]
        ),
        0,
        N
    ).

%% Emit zero stores of v0 over `[sp + off, n)` in 16-byte steps.
% local
xa_a64ae_wipe_frame(Acc, Off, N) ->
    case (Off >= N) of
        true -> Acc;
        false -> xa_a64ae_wipe_frame(al_cons(['str-q', 0, 31, Off], Acc), (Off + 16), N)
    end.

%% Emit `rt_aead_aes128_ecb_hw(x0 = ctx {key, in, out}) -> 0` at label `lbl` (uses v0, v6, v7, v16..v26 only; the
%% registers and the 176-byte key schedule frame are zeroed before return).
% local
xa_a64ae_ecb_ir(Lbl) ->
    A0 = xa_a64ae_expand(
        begin
            _Th1 = [[lbl, Lbl]],
            _Th2 = al_cons(['sub-i', 31, 31, 176], _Th1),
            al_cons(['ldr-x', 11, 0, 0], _Th2)
        end,
        10
    ),
    lists:reverse(begin
    _Th1_2 = xa_a64ae_enc1(
        begin
            _Th1_1 = A0,
            _Th2_1 = al_cons(['ldr-x', 12, 0, 8], _Th1_1),
            al_cons(['ldr-q', 0, 12, 0], _Th2_1)
        end,
        0,
        10
    ),
    _Th2_2 = al_cons(['ldr-x', 13, 0, 16], _Th1_2),
    _Th3 = al_cons(['str-q', 0, 13, 0], _Th2_2),
    _Th4 = xa_a64ae_wipe_tail(176, _Th3),
    _Th5 = al_cons(['add-i', 31, 31, 176], _Th4),
    _Th6 = al_cons([movz, 0, 0, 0], _Th5),
    _Th7 = al_cons(['str-x', 31, 28, 224], _Th6),
    al_cons([ret], _Th7)
end).

%% Little-endian 32-bit word of the bytes of `s` at `off..off+3`, zero past the end.
% local
xa_a64ae_str_u32(S, Off) ->
    B0 = case (Off < al_len(S)) of
        true -> al_at(S, Off);
        false -> 0
    end,
    B1 = case ((Off + 1) < al_len(S)) of
        true -> al_at(S, (Off + 1));
        false -> 0
    end,
    B2 = case ((Off + 2) < al_len(S)) of
        true -> al_at(S, (Off + 2));
        false -> 0
    end,
    B3 = case ((Off + 3) < al_len(S)) of
        true -> al_at(S, (Off + 3));
        false -> 0
    end,
    (B0 + (256 * (B1 + (256 * (B2 + (256 * B3)))))).

%% Materialize the NUL-terminated string `s` at `[sp + off..]` with movz/movk + str-w (uses x12).
% local
xa_a64ae_stack_str(Acc, S, Off) ->
    case (Off > al_len(S)) of
        true -> Acc;
        false ->
            xa_a64ae_stack_str(
                al_cons(['str-w', 12, 31, Off], xa_be_a64_emit_imm64_onto(12, xa_a64ae_str_u32(S, Off), Acc)),
                S,
                (Off + 4)
            )
    end.

%% Emit `rt_aead_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, bit 5 (32) = NEON ChaCha20 keystream leaf
%% (baseline Advanced SIMD), bit 1 (2) = AESE + PMULL usable. Walks the saved envp (an exact `ALIEN_NO_HW_AEAD=1`
%% forces 1) and then the auxv after it for AT_HWCAP (16) bits 3 (AES) and 4 (PMULL). A zero `rt_cli_envp` (C-main
%% embeddings) reports the portable path.
% local
xa_a64ae_probe_ir(Lbl) ->
    A0 = xa_a64ae_stack_str([['sub-i', 31, 31, 32] | [[lbl, Lbl]]], "ALIEN_NO_HW_AEAD=1", 0),
    lists:reverse(begin
    _Th1 = A0,
    _Th2 = al_cons(['adr-lbl', 9, "rt_cli_envp"], _Th1),
    _Th3 = al_cons(['ldr-x', 9, 9, 0], _Th2),
    _Th4 = al_cons([movz, 0, 1, 0], _Th3),
    _Th5 = al_cons([cbz, 9, ".La_aeadp_ret"], _Th4),
    _Th6 = al_cons([lbl, ".La_aeadp_env"], _Th5),
    _Th7 = al_cons(['ldr-x', 10, 9, 0], _Th6),
    _Th8 = al_cons(['add-i', 9, 9, 8], _Th7),
    _Th9 = al_cons([cbz, 10, ".La_aeadp_aux0"], _Th8),
    _Th10 = al_cons(['add-i', 11, 31, 0], _Th9),
    _Th11 = al_cons([lbl, ".La_aeadp_cmp"], _Th10),
    _Th12 = al_cons(['ldr-b', 12, 10, 0], _Th11),
    _Th13 = al_cons(['ldr-b', 13, 11, 0], _Th12),
    _Th14 = al_cons(['cmp-r', 12, 13], _Th13),
    _Th15 = al_cons([bcond, "ne", ".La_aeadp_env"], _Th14),
    _Th16 = al_cons([cbz, 13, ".La_aeadp_ret"], _Th15),
    _Th17 = al_cons(['add-i', 10, 10, 1], _Th16),
    _Th18 = al_cons(['add-i', 11, 11, 1], _Th17),
    _Th19 = al_cons([b, ".La_aeadp_cmp"], _Th18),
    _Th20 = al_cons([lbl, ".La_aeadp_aux0"], _Th19),
    _Th21 = al_cons([movz, 0, 33, 0], _Th20),
    _Th22 = al_cons([lbl, ".La_aeadp_aux"], _Th21),
    _Th23 = al_cons(['ldr-x', 10, 9, 0], _Th22),
    _Th24 = al_cons(['ldr-x', 11, 9, 8], _Th23),
    _Th25 = al_cons(['add-i', 9, 9, 16], _Th24),
    _Th26 = al_cons([cbz, 10, ".La_aeadp_ret"], _Th25),
    _Th27 = al_cons(['cmp-i', 10, 16], _Th26),
    _Th28 = al_cons([bcond, "ne", ".La_aeadp_aux"], _Th27),
    _Th29 = al_cons([tbz, 11, 3, ".La_aeadp_ret"], _Th28),
    _Th30 = al_cons([tbz, 11, 4, ".La_aeadp_ret"], _Th29),
    _Th31 = al_cons([movz, 0, 35, 0], _Th30),
    _Th32 = al_cons([lbl, ".La_aeadp_ret"], _Th31),
    _Th33 = al_cons(['add-i', 31, 31, 32], _Th32),
    _Th34 = al_cons(['str-x', 31, 28, 224], _Th33),
    al_cons([ret], _Th34)
end).

%% Emit `x = rotl(x, n)` on 4 lanes through the temporary `t` (rotate by 16 is one REV32 on halfwords).
% local
xa_a64cc_rot(Acc, X, T, N) ->
    case (N == 16) of
        true -> al_cons(['v-rev32-h', X, X], Acc);
        false ->
            _Th1 = Acc,
            _Th2 = al_cons(['v-shl-s4', T, X, N], _Th1),
            _Th3 = al_cons(['v-sri-s4', T, X, (32 - N)], _Th2),
            al_cons(['v-mov', X, T], _Th3)
    end.

%% Emit `w[x] += w[y]` (4 lanes) for every quarter round in `qs`.
% local
xa_a64cc_adds(Acc, Qs, X, Y) ->
    case (Qs =:= nil orelse Qs =:= []) of
        true -> Acc;
        false ->
            xa_a64cc_adds(
                al_cons(['v-add', s4, al_nth(X, al_car(Qs)), al_nth(X, al_car(Qs)), al_nth(Y, al_car(Qs))], Acc),
                al_cdr(Qs),
                X,
                Y
            )
    end.

%% Emit `w[z] ^= w[x]` for every quarter round in `qs`.
% local
xa_a64cc_eors(Acc, Qs, Z, X) ->
    case (Qs =:= nil orelse Qs =:= []) of
        true -> Acc;
        false ->
            xa_a64cc_eors(
                al_cons(['v-eor', al_nth(Z, al_car(Qs)), al_nth(Z, al_car(Qs)), al_nth(X, al_car(Qs))], Acc),
                al_cdr(Qs),
                Z,
                X
            )
    end.

%% Rotate word `z` of every quarter round in `qs` by `n`, each through its own temporary from v`t`.
% local
xa_a64cc_rots(Acc, Qs, Z, N, T) ->
    case (Qs =:= nil orelse Qs =:= []) of
        true -> Acc;
        false -> xa_a64cc_rots(xa_a64cc_rot(Acc, al_nth(Z, al_car(Qs)), T, N), al_cdr(Qs), Z, N, (T + 1))
    end.

%% Emit one ChaCha20 step `w[x] += w[y]; w[z] ^= w[x]; w[z] <<<= n` for every quarter round in `qs` (temporaries
%% v16..v19).
% local
xa_a64cc_step(Acc, Qs, X, Y, Z, N) ->
    xa_a64cc_rots(xa_a64cc_eors(xa_a64cc_adds(Acc, Qs, X, Y), Qs, Z, X), Qs, Z, N, 16).

%% Emit the 4 quarter rounds `qs` (each (a b c d) word registers) interleaved step by step.
% local
xa_a64cc_qr4(Acc, Qs) ->
    A0 = xa_a64cc_step(Acc, Qs, 0, 1, 3, 16),
    A1 = xa_a64cc_step(A0, Qs, 2, 3, 1, 12),
    A2 = xa_a64cc_step(A1, Qs, 0, 1, 3, 8),
    xa_a64cc_step(A2, Qs, 2, 3, 1, 7).

%% Emit one double round: 4 column quarter rounds, then 4 diagonal ones.
% local
xa_a64cc_dround(Acc) ->
    xa_a64cc_qr4(
        xa_a64cc_qr4(Acc, [[0, 4, 8, 12], [1, 5, 9, 13], [2, 6, 10, 14], [3, 7, 11, 15]]),
        [[0, 5, 10, 15], [1, 6, 11, 12], [2, 7, 8, 13], [3, 4, 9, 14]]
    ).

%% Emit `[sp + off] = splat(w9)` through v16.
% local
xa_a64cc_splat(Acc, Off) ->
    _Th1 = Acc,
    _Th2 = al_cons(['v-dup-gpr', s4, 16, 9], _Th1),
    al_cons(['str-q', 16, 31, Off], _Th2).

%% Emit the splats of the 32-bit words at `[base + 4 i]`, i = 0.., into frame slots from `off`.
% local
xa_a64cc_splat_words(Acc, Base, I, N, Off) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_a64cc_splat_words(
                xa_a64cc_splat(al_cons(['ldr-w', 9, Base, (4 * I)], Acc), (Off + (16 * I))),
                Base,
                (I + 1),
                N,
                Off
            )
    end.

%% Emit the sigma constant splats into frame slots 0..3.
% local
xa_a64cc_sigma(Acc, Ws, I) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false ->
            xa_a64cc_sigma(
                xa_a64cc_splat(xa_be_a64_emit_imm64_onto(9, al_car(Ws), Acc), (16 * I)),
                al_cdr(Ws),
                (I + 1)
            )
    end.

%% Emit the frame setup: sigma, key, counter lanes (c, c + 1, c + 2, c + 3), nonce and the counter step (x15 = ctx).
% local
xa_a64cc_setup(Acc) ->
    A0 = xa_a64cc_sigma(Acc, [1634760805, 857760878, 2036477234, 1797285236], 0),
    A1 = xa_a64cc_splat_words(al_cons(['ldr-x', 10, 15, 0], A0), 10, 0, 8, 64),
    A2 = begin
        _Th1 = A1,
        _Th2 = al_cons(['ldr-w', 9, 15, 16], _Th1),
        _Th3 = al_cons(['v-dup-gpr', s4, 16, 9], _Th2),
        _Th4 = al_cons(['v-movi0', 17], _Th3),
        _Th5 = al_cons([movz, 10, 1, 0], _Th4),
        _Th6 = al_cons(['v-ins-s', 17, 10, 1], _Th5),
        _Th7 = al_cons([movz, 10, 2, 0], _Th6),
        _Th8 = al_cons(['v-ins-s', 17, 10, 2], _Th7),
        _Th9 = al_cons([movz, 10, 3, 0], _Th8),
        _Th10 = al_cons(['v-ins-s', 17, 10, 3], _Th9),
        _Th11 = al_cons(['v-add', s4, 16, 16, 17], _Th10),
        al_cons(['str-q', 16, 31, 192], _Th11)
    end,
    A3 = xa_a64cc_splat_words(al_cons(['ldr-x', 10, 15, 8], A2), 10, 0, 3, 208),
    xa_a64cc_splat(al_cons([movz, 9, 4, 0], A3), 256).

%% Emit `v_i (+)= [sp + 16 i]` for words i..15: a load when `add` is nil, else a feed-forward add through v16.
% local
xa_a64cc_words(Acc, I, Add) ->
    case (I > 15) of
        true -> Acc;
        false ->
            xa_a64cc_words(
                case al_truthy(Add) of
                    true ->
                        _Th1 = Acc,
                        _Th2 = al_cons(['ldr-q', 16, 31, (16 * I)], _Th1),
                        al_cons(['v-add', s4, I, I, 16], _Th2);
                    false -> al_cons(['ldr-q', I, 31, (16 * I)], Acc)
                end,
                (I + 1),
                Add
            )
    end.

%% Emit the XOR + store of block rows v(20 + b), b = 0..3, at byte offset `64 b + off`.
% local
xa_a64cc_out_rows(Acc, Off, B) ->
    case (B > 3) of
        true -> Acc;
        false ->
            xa_a64cc_out_rows(
                begin
                    _Th1 = Acc,
                    _Th2 = al_cons(['ldr-q', 24, 10, (Off + (64 * B))], _Th1),
                    _Th3 = al_cons(['v-eor', 24, 24, (20 + B)], _Th2),
                    al_cons(['str-q', 24, 11, (Off + (64 * B))], _Th3)
                end,
                Off,
                (B + 1)
            )
    end.

%% Emit the transpose of words 4g..4g+3 into 4 block rows and their XOR into `[x11 + 64 b + 16 g]` from `[x10 ..]`.
% local
xa_a64cc_out_group(Acc, G) ->
    W = (4 * G),
    Off = (16 * G),
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons(['v-zip1-s4', 16, W, (W + 1)], _Th1),
        _Th3 = al_cons(['v-zip2-s4', 17, W, (W + 1)], _Th2),
        _Th4 = al_cons(['v-zip1-s4', 18, (W + 2), (W + 3)], _Th3),
        _Th5 = al_cons(['v-zip2-s4', 19, (W + 2), (W + 3)], _Th4),
        _Th6 = al_cons(['v-zip1-d', 20, 16, 18], _Th5),
        _Th7 = al_cons(['v-zip2-d', 21, 16, 18], _Th6),
        _Th8 = al_cons(['v-zip1-d', 22, 17, 19], _Th7),
        al_cons(['v-zip2-d', 23, 17, 19], _Th8)
    end,
    xa_a64cc_out_rows(A0, Off, 0).

%% Emit zero stores of v16 over the 288-byte frame from `[sp + off]`.
% local
xa_a64cc_wipe(Acc, Off) ->
    case (Off >= 288) of
        true -> Acc;
        false -> xa_a64cc_wipe(al_cons(['str-q', 16, 31, Off], Acc), (Off + 16))
    end.

%% Emit `rt_aead_chacha20_avx2` (AArch64 NEON keystream contract) at label `lbl`.
% local
xa_a64cc_ir(Lbl) ->
    A0 = begin
        _Th1 = [[lbl, Lbl]],
        _Th2 = al_cons(['ldr-x', 12, 0, 32], _Th1),
        _Th3 = al_cons(['cmp-i', 12, 256], _Th2),
        _Th4 = al_cons([bcond, "lo", ".La_cc_zero"], _Th3),
        _Th5 = al_cons(['ldr-x', 9, 0, 16], _Th4),
        _Th6 = al_cons([movz, 10, 1, 2], _Th5),
        _Th7 = al_cons(['cmp-r', 9, 10], _Th6),
        _Th8 = al_cons([bcond, "hs", ".La_cc_zero"], _Th7),
        _Th9 = al_cons(['sub-r', 10, 10, 9], _Th8),
        _Th10 = al_cons([ubfm, 10, 10, 58, 57], _Th9),
        _Th11 = al_cons(['cmp-r', 12, 10], _Th10),
        _Th12 = al_cons([bcond, "hi", ".La_cc_zero"], _Th11),
        _Th13 = al_cons(['sub-i', 31, 31, 352], _Th12),
        _Th14 = al_cons(['stp-d-off', 8, 9, 31, 36], _Th13),
        _Th15 = al_cons(['stp-d-off', 10, 11, 31, 38], _Th14),
        _Th16 = al_cons(['stp-d-off', 12, 13, 31, 40], _Th15),
        _Th17 = al_cons(['stp-d-off', 14, 15, 31, 42], _Th16),
        al_cons(['mov-rr', 15, 0], _Th17)
    end,
    A1 = begin
        _Th1_1 = xa_a64cc_setup(A0),
        _Th2_1 = al_cons(['ldr-x', 10, 15, 24], _Th1_1),
        _Th3_1 = al_cons(['ldr-x', 11, 15, 40], _Th2_1),
        _Th4_1 = al_cons([movz, 13, 0, 0], _Th3_1),
        _Th5_1 = al_cons([lbl, ".La_cc_lp"], _Th4_1),
        _Th6_1 = al_cons(['cmp-i', 12, 256], _Th5_1),
        al_cons([bcond, "lo", ".La_cc_done"], _Th6_1)
    end,
    A2 = begin
        _Th1_3 = xa_a64cc_dround(
            begin
                _Th1_2 = xa_a64cc_words(A1, 0, nil),
                _Th2_2 = al_cons([movz, 14, 10, 0], _Th1_2),
                al_cons([lbl, ".La_cc_rnd"], _Th2_2)
            end
        ),
        _Th2_3 = al_cons(['sub-i', 14, 14, 1], _Th1_3),
        al_cons([cbnz, 14, ".La_cc_rnd"], _Th2_3)
    end,
    A3 = xa_a64cc_out_group(
        xa_a64cc_out_group(xa_a64cc_out_group(xa_a64cc_out_group(xa_a64cc_words(A2, 0, true), 0), 1), 2),
        3
    ),
    A4 = begin
        _Th1_4 = A3,
        _Th2_4 = al_cons(['ldr-q', 16, 31, 192], _Th1_4),
        _Th3_2 = al_cons(['ldr-q', 17, 31, 256], _Th2_4),
        _Th4_2 = al_cons(['v-add', s4, 16, 16, 17], _Th3_2),
        _Th5_2 = al_cons(['str-q', 16, 31, 192], _Th4_2),
        _Th6_2 = al_cons(['add-i', 10, 10, 256], _Th5_2),
        _Th7_1 = al_cons(['add-i', 11, 11, 256], _Th6_2),
        _Th8_1 = al_cons(['sub-i', 12, 12, 256], _Th7_1),
        _Th9_1 = al_cons(['add-i', 13, 13, 256], _Th8_1),
        _Th10_1 = al_cons([b, ".La_cc_lp"], _Th9_1),
        _Th11_1 = al_cons([lbl, ".La_cc_done"], _Th10_1),
        al_cons(['v-movi0', 16], _Th11_1)
    end,
    lists:reverse(begin
    _Th1_5 = xa_a64ae_zero_vregs(xa_a64cc_wipe(A4, 0), [0, 1, 2, 3, 4, 5, 6, 7, 17, 18, 19, 20, 21, 22, 23, 24]),
    _Th2_5 = al_cons(['ldp-d-off', 8, 9, 31, 36], _Th1_5),
    _Th3_3 = al_cons(['ldp-d-off', 10, 11, 31, 38], _Th2_5),
    _Th4_3 = al_cons(['ldp-d-off', 12, 13, 31, 40], _Th3_3),
    _Th5_3 = al_cons(['ldp-d-off', 14, 15, 31, 42], _Th4_3),
    _Th6_3 = al_cons(['add-i', 31, 31, 352], _Th5_3),
    _Th7_2 = al_cons(['mov-rr', 0, 13], _Th6_3),
    _Th8_2 = al_cons(['str-x', 31, 28, 224], _Th7_2),
    _Th9_2 = al_cons([ret], _Th8_2),
    _Th10_2 = al_cons([lbl, ".La_cc_zero"], _Th9_2),
    _Th11_2 = al_cons([movz, 0, 0, 0], _Th10_2),
    _Th12_1 = al_cons(['str-x', 31, 28, 224], _Th11_2),
    al_cons([ret], _Th12_1)
end).

%% Rotating working-state register roles (i0 i1 i2 i3 i4) of double round `d` (period 5).
% local
xa_a64ae_sha512_roles(D) ->
    al_nth(al_mod(D, 5), [[0, 1, 2, 3, 4], [3, 0, 4, 2, 1], [2, 3, 1, 4, 0], [4, 2, 0, 1, 3], [1, 4, 3, 0, 2]]).

%% Message register holding words 2(d + k) and 2(d + k) + 1.
% local
xa_a64ae_sha512_wreg(D, K) ->
    (24 + al_mod((D + K), 8)).

%% Emit double round `d` (rounds 2d, 2d + 1): add K + W, SHA512H / SHA512H2, and for d < 32 the SHA512SU0 / SHA512SU1
%% expansion of the message pair used 8 double rounds later (K table base in x4).
% local
xa_a64ae_sha512_dround(Acc, D) ->
    R = xa_a64ae_sha512_roles(D),
    I0 = al_nth(0, R),
    I1 = al_nth(1, R),
    I2 = al_nth(2, R),
    I3 = al_nth(3, R),
    I4 = al_nth(4, R),
    W0 = xa_a64ae_sha512_wreg(D, 0),
    W1 = xa_a64ae_sha512_wreg(D, 1),
    W2 = xa_a64ae_sha512_wreg(D, 7),
    W3 = xa_a64ae_sha512_wreg(D, 4),
    W4 = xa_a64ae_sha512_wreg(D, 5),
    Su = (D < 32),
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons(['ldr-q', 16, 4, (16 * D)], _Th1),
        _Th3 = al_cons(['v-add', d2, 5, 16, W0], _Th2),
        _Th4 = al_cons(['v-ext', 6, I2, I3, 8], _Th3),
        _Th5 = al_cons(['v-ext', 5, 5, 5, 8], _Th4),
        _Th6 = al_cons(['v-ext', 7, I1, I2, 8], _Th5),
        al_cons(['v-add', d2, I3, I3, 5], _Th6)
    end,
    A1 = case al_truthy(Su) of
        true ->
            _Th1_1 = A0,
            _Th2_1 = al_cons(['v-ext', 5, W3, W4, 8], _Th1_1),
            al_cons(['v-sha512su0', W0, W1], _Th2_1);
        false -> A0
    end,
    A2 = al_cons(['v-sha512h', I3, 6, 7], A1),
    A3 = case al_truthy(Su) of
        true -> al_cons(['v-sha512su1', W0, W2, 5], A2);
        false -> A2
    end,
    _Th1_2 = A3,
    _Th2_2 = al_cons(['v-add', d2, I4, I1, I3], _Th1_2),
    al_cons(['v-sha512h2', I3, I1, I0], _Th2_2).

%% Emit double rounds d..39.
% local
xa_a64ae_sha512_drounds(Acc, D) ->
    case (D > 39) of
        true -> Acc;
        false -> xa_a64ae_sha512_drounds(xa_a64ae_sha512_dround(Acc, D), (D + 1))
    end.

%% Load message pair i..7 from `[x1 + 16 i]` into v(24 + i) and byte-reverse each 64-bit word.
% local
xa_a64ae_load_wq(Acc, I) ->
    case (I > 7) of
        true -> Acc;
        false ->
            xa_a64ae_load_wq(
                begin
                    _Th1 = Acc,
                    _Th2 = al_cons(['ldr-q', (24 + I), 1, (16 * I)], _Th1),
                    al_cons(['v-rev64', (24 + I), (24 + I)], _Th2)
                end,
                (I + 1)
            )
    end.

%% Emit `movi vN.2d, #0` for each register in `regs`.
% local
xa_a64ae_zero_vregs(Acc, Regs) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Acc;
        false -> xa_a64ae_zero_vregs(al_cons(['v-movi0', al_car(Regs)], Acc), al_cdr(Regs))
    end.

%% Emit `rt_sha512_blocks_hw` at label `lbl`; the scratch vector registers are zeroed before return.
% local
xa_a64ae_sha512_ir(Lbl) ->
    A0 = begin
        _Th1 = [[lbl, Lbl]],
        _Th2 = al_cons(['ldr-q', 20, 0, 0], _Th1),
        _Th3 = al_cons(['ldr-q', 21, 0, 16], _Th2),
        _Th4 = al_cons(['ldr-q', 22, 0, 32], _Th3),
        _Th5 = al_cons(['ldr-q', 23, 0, 48], _Th4),
        _Th6 = al_cons(['mov-rr', 4, 3], _Th5),
        al_cons([lbl, ".La_sha512_blk"], _Th6)
    end,
    A1 = xa_a64ae_load_wq(A0, 0),
    A2 = begin
        _Th1_1 = A1,
        _Th2_1 = al_cons(['add-i', 1, 1, 128], _Th1_1),
        _Th3_1 = al_cons(['v-mov', 0, 20], _Th2_1),
        _Th4_1 = al_cons(['v-mov', 1, 21], _Th3_1),
        _Th5_1 = al_cons(['v-mov', 2, 22], _Th4_1),
        al_cons(['v-mov', 3, 23], _Th5_1)
    end,
    A3 = begin
        _Th1_2 = xa_a64ae_sha512_drounds(A2, 0),
        _Th2_2 = al_cons(['v-add', d2, 20, 20, 0], _Th1_2),
        _Th3_2 = al_cons(['v-add', d2, 21, 21, 1], _Th2_2),
        _Th4_2 = al_cons(['v-add', d2, 22, 22, 2], _Th3_2),
        _Th5_2 = al_cons(['v-add', d2, 23, 23, 3], _Th4_2),
        _Th6_1 = al_cons(['sub-i', 2, 2, 1], _Th5_2),
        _Th7 = al_cons([cbnz, 2, ".La_sha512_blk"], _Th6_1),
        _Th8 = al_cons(['str-q', 20, 0, 0], _Th7),
        _Th9 = al_cons(['str-q', 21, 0, 16], _Th8),
        _Th10 = al_cons(['str-q', 22, 0, 32], _Th9),
        al_cons(['str-q', 23, 0, 48], _Th10)
    end,
    lists:reverse(begin
    _Th1_3 = xa_a64ae_zero_vregs(
        A3,
        [0, 1, 2, 3, 4, 5, 6, 7, 16, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31]
    ),
    _Th2_3 = al_cons([movz, 0, 1, 0], _Th1_3),
    _Th3_3 = al_cons(['str-x', 31, 28, 224], _Th2_3),
    al_cons([ret], _Th3_3)
end).

%% Emit `rt_sha512_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, 3 = SHA512H usable. Walks the saved envp (an
%% exact `ALIEN_NO_HW_SHA=1` forces 1) and then the auxv after it for AT_HWCAP (16) bit 21 (SHA512).
% local
xa_a64ae_sha_probe_ir(Lbl) ->
    A0 = xa_a64ae_stack_str([['sub-i', 31, 31, 32] | [[lbl, Lbl]]], "ALIEN_NO_HW_SHA=1", 0),
    lists:reverse(begin
    _Th1 = A0,
    _Th2 = al_cons(['adr-lbl', 9, "rt_cli_envp"], _Th1),
    _Th3 = al_cons(['ldr-x', 9, 9, 0], _Th2),
    _Th4 = al_cons([movz, 0, 1, 0], _Th3),
    _Th5 = al_cons([cbz, 9, ".La_shap_ret"], _Th4),
    _Th6 = al_cons([lbl, ".La_shap_env"], _Th5),
    _Th7 = al_cons(['ldr-x', 10, 9, 0], _Th6),
    _Th8 = al_cons(['add-i', 9, 9, 8], _Th7),
    _Th9 = al_cons([cbz, 10, ".La_shap_aux"], _Th8),
    _Th10 = al_cons(['add-i', 11, 31, 0], _Th9),
    _Th11 = al_cons([lbl, ".La_shap_cmp"], _Th10),
    _Th12 = al_cons(['ldr-b', 12, 10, 0], _Th11),
    _Th13 = al_cons(['ldr-b', 13, 11, 0], _Th12),
    _Th14 = al_cons(['cmp-r', 12, 13], _Th13),
    _Th15 = al_cons([bcond, "ne", ".La_shap_env"], _Th14),
    _Th16 = al_cons([cbz, 13, ".La_shap_ret"], _Th15),
    _Th17 = al_cons(['add-i', 10, 10, 1], _Th16),
    _Th18 = al_cons(['add-i', 11, 11, 1], _Th17),
    _Th19 = al_cons([b, ".La_shap_cmp"], _Th18),
    _Th20 = al_cons([lbl, ".La_shap_aux"], _Th19),
    _Th21 = al_cons(['ldr-x', 10, 9, 0], _Th20),
    _Th22 = al_cons(['ldr-x', 11, 9, 8], _Th21),
    _Th23 = al_cons(['add-i', 9, 9, 16], _Th22),
    _Th24 = al_cons([cbz, 10, ".La_shap_ret"], _Th23),
    _Th25 = al_cons(['cmp-i', 10, 16], _Th24),
    _Th26 = al_cons([bcond, "ne", ".La_shap_aux"], _Th25),
    _Th27 = al_cons([tbz, 11, 21, ".La_shap_ret"], _Th26),
    _Th28 = al_cons([movz, 0, 3, 0], _Th27),
    _Th29 = al_cons([lbl, ".La_shap_ret"], _Th28),
    _Th30 = al_cons(['add-i', 31, 31, 32], _Th29),
    _Th31 = al_cons(['str-x', 31, 28, 224], _Th30),
    al_cons([ret], _Th31)
end).

%% Hand-written AArch64 IR for the `a64-aead-hw` runtime stub `fname`, labelled `lbl`; raises for unknown names.
xa_a64_aead_leaf_ir(Fname, Lbl) ->
    case (Fname =:= "rt_aead_hw_probe") of
        true -> xa_a64ae_probe_ir(Lbl);
        false -> case (Fname =:= "rt_aead_aes128_ecb_hw") of
            true -> xa_a64ae_ecb_ir(Lbl);
            false -> case (Fname =:= "rt_aead_aes128_gcm_hw") of
                true -> xa_a64ae_gcm_ir(Lbl, 10, ".La_g128");
                false -> case (Fname =:= "rt_aead_aes256_gcm_hw") of
                    true -> xa_a64ae_gcm_ir(Lbl, 14, ".La_g256");
                    false -> case (Fname =:= "rt_aead_chacha20_avx2") of
                        true -> xa_a64cc_ir(Lbl);
                        false -> case (Fname =:= "rt_sha512_hw_probe") of
                            true -> xa_a64ae_sha_probe_ir(Lbl);
                            false -> case (Fname =:= "rt_sha512_blocks_hw") of
                                true -> xa_a64ae_sha512_ir(Lbl);
                                false -> error(("xa-a64-aead-leaf-ir: unknown AEAD leaf " ++ Fname))
                            end
                        end
                    end
                end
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

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

