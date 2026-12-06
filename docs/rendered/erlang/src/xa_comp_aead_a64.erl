% [Alien pure view (erlang) | 31 fns, 0 structs | 0 effectful]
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

%% Copy `cnt` (1..15) bytes from `[src]` into the zeroed `[sp + 240]` block and load it into v0 (advances `src`,
%% consumes `cnt`, uses x16 and x17).
% local
xa_a64ae_partial(Acc, Lbl, Src, Cnt) ->
    _Th1 = Acc,
    _Th2 = al_cons(['str-x', 31, 31, 240], _Th1),
    _Th3 = al_cons(['str-x', 31, 31, 248], _Th2),
    _Th4 = al_cons(['add-i', 16, 31, 240], _Th3),
    _Th5 = al_cons([lbl, Lbl], _Th4),
    _Th6 = al_cons(['ldr-b', 17, Src, 0], _Th5),
    _Th7 = al_cons(['str-b', 17, 16, 0], _Th6),
    _Th8 = al_cons(['add-i', Src, Src, 1], _Th7),
    _Th9 = al_cons(['add-i', 16, 16, 1], _Th8),
    _Th10 = al_cons(['sub-i', Cnt, Cnt, 1], _Th9),
    _Th11 = al_cons([cbnz, Cnt, Lbl], _Th10),
    al_cons(['ldr-q', 0, 31, 240], _Th11).

%% GHASH `len` bytes at `[ptr]` (4-block aggregated, then 1-block, then zero-padded partial) into X; label prefix
%% `p` must be unique per call site (advances `ptr`, consumes `len`).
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

%% Emit the 1..15 byte CTR tail: keystream at `[sp + 240]`, ciphertext copy zero-padded at `[sp + 272]` for seal.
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
        _Th5 = al_cons(['add-i', 16, 31, 240], _Th4),
        _Th6 = al_cons(['add-i', 17, 31, 272], _Th5),
        _Th7 = al_cons([lbl, (P ++ "_rlp")], _Th6),
        _Th8 = al_cons(['ldr-b', 13, 10, 0], _Th7),
        _Th9 = al_cons(['ldr-b', 14, 16, 0], _Th8),
        _Th10 = al_cons(['eor-r', 13, 13, 14], _Th9),
        _Th11 = al_cons(['str-b', 13, 12, 0], _Th10),
        _Th12 = al_cons(['str-b', 13, 17, 0], _Th11),
        _Th13 = al_cons(['add-i', 10, 10, 1], _Th12),
        _Th14 = al_cons(['add-i', 12, 12, 1], _Th13),
        _Th15 = al_cons(['add-i', 16, 16, 1], _Th14),
        _Th16 = al_cons(['add-i', 17, 17, 1], _Th15),
        _Th17 = al_cons(['sub-i', 11, 11, 1], _Th16),
        _Th18 = al_cons([cbnz, 11, (P ++ "_rlp")], _Th17),
        _Th19 = al_cons([cbnz, 9, (P ++ "_ok")], _Th18),
        al_cons(['ldr-q', 0, 31, 272], _Th19)
    end,
    _Th1_2 = xa_a64ae_hash1(A0),
    _Th2_2 = al_cons([lbl, (P ++ "_pdone")], _Th1_2),
    al_cons([cbnz, 9, (P ++ "_ok")], _Th2_2).

%% Emit the length block, tag computation, seal store / open constant-time compare, and the common epilogue.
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
    _Th23 = al_cons(['add-i', 31, 31, 352], _Th22),
    _Th24 = al_cons(['str-x', 31, 28, 224], _Th23),
    al_cons([ret], _Th24).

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

%% Emit `rt_aead_aes128_ecb_hw(x0 = ctx {key, in, out}) -> 0` at label `lbl` (uses v0, v6, v7, v16..v26 only).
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
    _Th4 = al_cons(['add-i', 31, 31, 176], _Th3),
    _Th5 = al_cons([movz, 0, 0, 0], _Th4),
    _Th6 = al_cons(['str-x', 31, 28, 224], _Th5),
    al_cons([ret], _Th6)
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

%% Emit `rt_aead_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, 3 = AESE + PMULL usable. Walks the saved
%% envp (an exact `ALIEN_NO_HW_AEAD=1` forces 1) and then the auxv after it for AT_HWCAP (16) bits 3 (AES) and
%% 4 (PMULL). A zero `rt_cli_envp` (C-main embeddings) reports the portable path.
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
    _Th9 = al_cons([cbz, 10, ".La_aeadp_aux"], _Th8),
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
    _Th20 = al_cons([lbl, ".La_aeadp_aux"], _Th19),
    _Th21 = al_cons(['ldr-x', 10, 9, 0], _Th20),
    _Th22 = al_cons(['ldr-x', 11, 9, 8], _Th21),
    _Th23 = al_cons(['add-i', 9, 9, 16], _Th22),
    _Th24 = al_cons([cbz, 10, ".La_aeadp_ret"], _Th23),
    _Th25 = al_cons(['cmp-i', 10, 16], _Th24),
    _Th26 = al_cons([bcond, "ne", ".La_aeadp_aux"], _Th25),
    _Th27 = al_cons([tbz, 11, 3, ".La_aeadp_ret"], _Th26),
    _Th28 = al_cons([tbz, 11, 4, ".La_aeadp_ret"], _Th27),
    _Th29 = al_cons([movz, 0, 3, 0], _Th28),
    _Th30 = al_cons([lbl, ".La_aeadp_ret"], _Th29),
    _Th31 = al_cons(['add-i', 31, 31, 32], _Th30),
    _Th32 = al_cons(['str-x', 31, 28, 224], _Th31),
    al_cons([ret], _Th32)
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
                    false -> error(("xa-a64-aead-leaf-ir: unknown AEAD leaf " ++ Fname))
                end
            end
        end
    end.

%% Alien semantics helpers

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

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

