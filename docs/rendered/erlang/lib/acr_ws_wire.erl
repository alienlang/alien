% [Alien pure view (erlang) | 60 fns, 0 structs | 3 effectful]
-module(acr_ws_wire).
-export([u16_be_at/2, u32_be_at/2, acr_ws_sha1/1, acr_ws_base64_encode/1, acr_ws_accept_key/1, ws_valid_client_key_p/1, bytes_ct_eq_loop/5, bytes_ct_eq/2, acr_ws_rand_bytes/1, trim_ows/1, wire_atom_p/1, header_has_token_ci/2, head_framing_ok_p/1, parse_headers_loop/4, ws_xor_mask_chunks/4, ws_unmask/4, encode_ws_frame/5, ws_valid_utf8_p/1, encode_close_payload/2, ws_valid_opcode_p/1, ws_valid_close_code_p/1, ws_fast_plen/4]).

% module acr_ws_wire

%% Mask a fixnum to unsigned 32 bits.
% local
% -spec u32(integer()) -> integer().
u32(X) ->
    (X band 4294967295).

%% Add two 32-bit words modulo 2^32.
% local
% -spec u32_plus_(integer(), integer()) -> integer().
u32_plus_(A, B) ->
    (al_wrap((A + B)) band 4294967295).

%% Overflow-safe 32-bit left rotation by n (1 <= n <= 31) within 61-bit signed fixnums.
% local
% -spec u32_rotl(integer(), integer()) -> integer().
u32_rotl(V, N) ->
    V32 = (V band 4294967295),
    Rshift = al_wrap((32 - N)),
    LoMask = al_wrap((al_wrap((1 bsl (Rshift band 63))) - 1)),
    (al_wrap(((V32 band LoMask) bsl (N band 63))) bor (V32 bsr (Rshift band 63))).

%% Encode an unsigned 32-bit word as 4 big-endian bytes.
% local
% -spec bytes_u32_be(integer()) -> string().
bytes_u32_be(V) ->
    (bytes_byte(((V bsr 24) band 255)) ++ bytes_byte(((V bsr 16) band 255)) ++ bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Encode an unsigned 16-bit word as 2 big-endian bytes.
% local
% -spec bytes_u16_be(integer()) -> string().
bytes_u16_be(V) ->
    (bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Read an unsigned 16-bit big-endian integer from s at byte offset i.
% -spec u16_be_at(string(), integer()) -> integer().
u16_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 8)) bor al_at(S, al_wrap((I + 1)))).

%% Read an unsigned 32-bit big-endian integer from s at byte offset i.
% -spec u32_be_at(string(), integer()) -> integer().
u32_be_at(S, I) ->
    (al_wrap((u16_be_at(S, I) bsl 16)) bor u16_be_at(S, al_wrap((I + 2)))).

%% Build n zero bytes tail-recursively.
% local
% -spec zero_bytes_loop(integer(), list(string())) -> string().
zero_bytes_loop(N, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> case (N >= 8) of
            true -> zero_bytes_loop(al_wrap((N - 8)), al_cons(bytes_u64(0), Acc));
            false -> zero_bytes_loop(0, al_cons(al_sub(bytes_u64(0), 0, N), Acc))
        end
    end.

%% Return a string of n zero bytes.
% local
% -spec zero_bytes(integer()) -> string().
zero_bytes(N) ->
    zero_bytes_loop(N, nil).

%% Pad message according to RFC 3174 Section 4 (0x80, zero pad to 56 mod 64, 64-bit BE bit length).
% local
% -spec sha1_pad(string()) -> string().
sha1_pad(Msg) ->
    Ml = al_len(Msg),
    MlBits = (Ml * 8),
    Rem = al_mod(al_wrap((Ml + 1)), 64),
    ZerosNeeded = case (Rem =< 56) of
        true -> al_wrap((56 - Rem));
        false -> al_wrap((120 - Rem))
    end,
    HiBits = al_int(al_div(MlBits, 4294967296)),
    LoBits = al_int(al_mod(MlBits, 4294967296)),
    (Msg ++ bytes_byte(128) ++ zero_bytes(ZerosNeeded) ++ bytes_u32_be(HiBits) ++ bytes_u32_be(LoBits)).

%% Fill the 80-word SHA-1 message schedule in-place on a uniquely owned 80-limb !i64-vec.
% local
% -spec sha1_schedule(string(), integer(), integer(), list(integer())) -> list(integer()).
sha1_schedule(Msg, Off, TIdx, W) ->
    case (TIdx >= 80) of
        true -> W;
        false ->
            Word = case (TIdx < 16) of
                true -> u32_be_at(Msg, al_wrap((Off + al_wrap((TIdx * 4)))));
                false ->
                    u32_rotl(
                        ((al_at(W, al_wrap((TIdx - 3))) bxor al_at(W, al_wrap((TIdx - 8)))) bxor (al_at(W, al_wrap((TIdx - 14))) bxor al_at(W, al_wrap((TIdx - 16))))),
                        1
                    )
            end,
            W1 = i64_vec_set(W, TIdx, Word),
            sha1_schedule(Msg, Off, al_wrap((TIdx + 1)), W1)
    end.

%% Run the 80 SHA-1 compression rounds on one 64-byte block and return updated (tuple h0..h4).
% local
% -spec sha1_rounds(list(integer()), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> {integer(), integer(), integer(), integer(), integer()}.
sha1_rounds(W, TIdx, A, B, C, D, E, H0, H1, H2, H3, H4) ->
    case (TIdx >= 80) of
        true -> al_vec([u32_plus_(H0, A), u32_plus_(H1, B), u32_plus_(H2, C), u32_plus_(H3, D), u32_plus_(H4, E)]);
        false ->
            Nb = (B bxor 4294967295),
            F = case (TIdx < 20) of
                true -> ((B band C) bor (Nb band D));
                false -> case (TIdx < 40) of
                    true -> ((B bxor C) bxor D);
                    false -> case (TIdx < 60) of
                        true -> (((B band C) bor (B band D)) bor (C band D));
                        false -> ((B bxor C) bxor D)
                    end
                end
            end,
            K = case (TIdx < 20) of
                true -> 1518500249;
                false -> case (TIdx < 40) of
                    true -> 1859775393;
                    false -> case (TIdx < 60) of
                        true -> 2400959708;
                        false -> 3395469782
                    end
                end
            end,
            Temp = u32_plus_(u32_plus_(u32_plus_(u32_rotl(A, 5), F), u32_plus_(E, K)), al_at(W, TIdx)),
            sha1_rounds(W, al_wrap((TIdx + 1)), Temp, A, u32_rotl(B, 30), C, D, H0, H1, H2, H3, H4)
    end.

%% Process all 64-byte blocks of padded message and emit the 20-byte big-endian digest.
% local
% -spec sha1_blocks(string(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> string().
sha1_blocks(Padded, Off, N, H0, H1, H2, H3, H4) ->
    case (Off >= N) of
        true -> (bytes_u32_be(H0) ++ bytes_u32_be(H1) ++ bytes_u32_be(H2) ++ bytes_u32_be(H3) ++ bytes_u32_be(H4));
        false ->
            W = sha1_schedule(Padded, Off, 0, al_vec(lists:duplicate(80, 0))),
            Nh = sha1_rounds(W, 0, H0, H1, H2, H3, H4, H0, H1, H2, H3, H4),
            sha1_blocks(
                Padded,
                al_wrap((Off + 64)),
                N,
                al_at(Nh, 0),
                al_at(Nh, 1),
                al_at(Nh, 2),
                al_at(Nh, 3),
                al_at(Nh, 4)
            )
    end.

%% Compute the raw 20-byte SHA-1 digest of msg (RFC 3174).
% -spec acr_ws_sha1(string()) -> string().
acr_ws_sha1(Msg) ->
    Padded = sha1_pad(Msg),
    sha1_blocks(Padded, 0, al_len(Padded), 1732584193, 4023233417, 2562383102, 271733878, 3285377520).

%% Map a 6-bit index 0..63 to its RFC 4648 standard Base64 character byte.
% local
% -spec b64_char_byte(integer()) -> string().
b64_char_byte(Idx) ->
    bytes_byte(
        case (Idx < 26) of
            true -> al_wrap((65 + Idx));
            false -> case (Idx < 52) of
                true -> al_wrap((71 + Idx));
                false -> case (Idx < 62) of
                    true -> al_wrap((Idx - 4));
                    false -> case (Idx =:= 62) of
                        true -> 43;
                        false -> 47
                    end
                end
            end
        end
    ).

%% Encode 3-byte triplets from data[i..n) into reversed 4-char chunks.
% local
% -spec b64_enc_loop(string(), integer(), integer(), list(string())) -> string().
b64_enc_loop(Data, I, N, Acc) ->
    Rem = al_wrap((N - I)),
    case (Rem =< 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> case (Rem >= 3) of
            true -> B0 = al_at(Data, I),
            B1 = al_at(Data, al_wrap((I + 1))),
            B2 = al_at(Data, al_wrap((I + 2))),
            C0 = b64_char_byte((B0 bsr 2)),
            C1 = b64_char_byte((al_wrap(((B0 band 3) bsl 4)) bor (B1 bsr 4))),
            C2 = b64_char_byte((al_wrap(((B1 band 15) bsl 2)) bor (B2 bsr 6))),
            C3 = b64_char_byte((B2 band 63)),
            b64_enc_loop(Data, al_wrap((I + 3)), N, al_cons((C0 ++ C1 ++ C2 ++ C3), Acc));
            false -> case (Rem =:= 2) of
                true -> B0_1 = al_at(Data, I),
                B1_1 = al_at(Data, al_wrap((I + 1))),
                C0_1 = b64_char_byte((B0_1 bsr 2)),
                C1_1 = b64_char_byte((al_wrap(((B0_1 band 3) bsl 4)) bor (B1_1 bsr 4))),
                C2_1 = b64_char_byte(al_wrap(((B1_1 band 15) bsl 2))),
                bytes_concat(lists:reverse(al_cons((C0_1 ++ C1_1 ++ C2_1 ++ "="), Acc)));
                false -> B0_2 = al_at(Data, I),
                C0_2 = b64_char_byte((B0_2 bsr 2)),
                C1_2 = b64_char_byte(al_wrap(((B0_2 band 3) bsl 4))),
                bytes_concat(lists:reverse(al_cons((C0_2 ++ C1_2 ++ "=="), Acc)))
            end
        end
    end.

%% Encode raw byte string data using standard RFC 4648 Base64 with '=' padding.
% -spec acr_ws_base64_encode(string()) -> string().
acr_ws_base64_encode(Data) ->
    b64_enc_loop(Data, 0, al_len(Data), nil).

%% Compute RFC 6455 Sec-WebSocket-Accept = Base64(SHA-1(key + GUID)).
% -spec acr_ws_accept_key(string()) -> string().
acr_ws_accept_key(ClientKey) ->
    acr_ws_base64_encode(acr_ws_sha1((ClientKey ++ "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"))).

%% Return t if c is a valid RFC 4648 Base64 data character (A-Z, a-z, 0-9, +, /).
% local
% -spec b64_data_char_p(integer()) -> boolean().
b64_data_char_p(C) ->
    (((C >= 65) andalso (C =< 90)) orelse
        ((C >= 97) andalso (C =< 122)) orelse
        ((C >= 48) andalso (C =< 57)) orelse
        (C =:= 43) orelse
        (C =:= 47)).

%% Validate that s[i..end) contains only Base64 data characters.
% local
% -spec b64_chars_ok_loop(string(), integer(), integer()) -> boolean().
b64_chars_ok_loop(S, I, End) ->
    case (I >= End) of
        true -> true;
        false -> case al_truthy(b64_data_char_p(al_at(S, I))) of
            true -> b64_chars_ok_loop(S, al_wrap((I + 1)), End);
            false -> nil
        end
    end.

%% Return t if c is a valid final Base64 character for 16 bytes (zero low 4 pad bits: A, Q, g, w).
% local
% -spec b64_pad4_char_p(integer()) -> boolean().
b64_pad4_char_p(C) ->
    ((C =:= 65) orelse (C =:= 81) orelse (C =:= 103) orelse (C =:= 119)).

%% Validate an RFC 6455 Sec-WebSocket-Key: canonical Base64 of 16 bytes (24 chars ending in "[AQgw]==").
% -spec ws_valid_client_key_p(string()) -> boolean().
ws_valid_client_key_p(Key) ->
    case (al_len(Key) =:= 24) of
        true ->
            case (al_at(Key, 22) =:= 61) of
                true ->
                    case (al_at(Key, 23) =:= 61) of
                        true ->
                            case al_truthy(b64_pad4_char_p(al_at(Key, 21))) of
                                true ->
                                    b64_chars_ok_loop(Key, 0, 21);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Constant-time byte-string equality check for Sec-WebSocket-Accept verification.
% -spec bytes_ct_eq_loop(string(), string(), integer(), integer(), integer()) -> boolean().
bytes_ct_eq_loop(A, B, I, N, Diff) ->
    case (I >= N) of
        true -> (Diff =:= 0);
        false -> bytes_ct_eq_loop(A, B, al_wrap((I + 1)), N, (Diff bor (al_at(A, I) bxor al_at(B, I))))
    end.

%% Constant-time equality comparison for two byte strings.
% -spec bytes_ct_eq(string(), string()) -> boolean().
bytes_ct_eq(A, B) ->
    Na = al_len(A),
    Nb = al_len(B),
    case (not (Na =:= Nb)) of
        true -> nil;
        false -> bytes_ct_eq_loop(A, B, 0, Na, 0)
    end.

%% Read one fresh Linux kernel CSPRNG UUID via ACR dirty I/O pool (fails closed on error).
% local
% !caps: !fs-ro
% -spec kernel_random_uuid() -> string().
kernel_random_uuid() ->
    U = read_file("/proc/sys/kernel/random/uuid"),
    case (al_len(U) =:= 37) of
        true -> U;
        false -> error("acr_ws: could not read kernel CSPRNG UUID")
    end.

%% Accumulate n cryptographic random bytes in 32-byte SHA-256 blocks from fresh kernel UUIDs.
% local
% !caps: !fs-ro
% -spec rand_bytes_loop(integer(), integer(), list(string())) -> string().
rand_bytes_loop(Rem, Ctr, Acc) ->
    case (Rem =< 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            U0 = kernel_random_uuid(),
            U1 = case (Rem > 16) of
                true -> kernel_random_uuid();
                false -> ""
            end,
            Blk = sha256((U0 ++ ":" ++ U1 ++ ":" ++ al_str(Ctr))),
            case (Rem =< 32) of
                true -> bytes_concat(lists:reverse(al_cons(al_sub(Blk, 0, Rem), Acc)));
                false -> rand_bytes_loop(al_wrap((Rem - 32)), al_wrap((Ctr + 1)), al_cons(Blk, Acc))
            end
    end.

%% Generate n cryptographic random bytes using Linux kernel CSPRNG entropy (0 <= n <= 1048576).
% !caps: !fs-ro
% -spec acr_ws_rand_bytes(integer()) -> string().
acr_ws_rand_bytes(N) ->
    case (N =< 0) of
        true -> "";
        false -> case (N > 1048576) of
            true -> error("acr_ws: acr-ws-rand-bytes n exceeds maximum");
            false -> rand_bytes_loop(N, 0, nil)
        end
    end.

%% Return t if byte b is HTTP optional whitespace (SP or HTAB).
% local
% -spec ows_byte_p(integer()) -> boolean().
ows_byte_p(B) ->
    ((B =:= 32) orelse (B =:= 9)).

%% Advance index past leading HTTP optional whitespace.
% local
% -spec trim_left(string(), integer(), integer()) -> integer().
trim_left(S, I, N) ->
    case ((I >= N) orelse (not al_truthy(ows_byte_p(al_at(S, I))))) of
        true -> I;
        false -> trim_left(S, al_wrap((I + 1)), N)
    end.

%% Retreat index past trailing HTTP optional whitespace.
% local
% -spec trim_right(string(), integer(), integer()) -> integer().
trim_right(S, Lo, Hi) ->
    case ((Hi =< Lo) orelse (not al_truthy(ows_byte_p(al_at(S, al_wrap((Hi - 1))))))) of
        true -> Hi;
        false -> trim_right(S, Lo, al_wrap((Hi - 1)))
    end.

%% Trim leading and trailing HTTP optional whitespace from s.
% -spec trim_ows(string()) -> string().
trim_ows(S) ->
    N = al_len(S),
    Lo = trim_left(S, 0, N),
    Hi = trim_right(S, Lo, N),
    case ((Lo =:= 0) andalso (Hi =:= N)) of
        true -> S;
        false -> al_sub(S, Lo, Hi)
    end.

%% Return t if byte b is an uppercase ASCII letter.
% local
% -spec ascii_upper_p(integer()) -> boolean().
ascii_upper_p(B) ->
    ((B >= 65) andalso (B =< 90)).

%% Convert ASCII uppercase letters in s[i..n) to lowercase.
% local
% -spec ascii_lower_loop(string(), integer(), integer(), list(string())) -> string().
ascii_lower_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            B = al_at(S, I),
            ascii_lower_loop(
                S,
                al_wrap((I + 1)),
                N,
                al_cons(bytes_byte(
                    case al_truthy(ascii_upper_p(B)) of
                        true -> al_wrap((B + 32));
                        false -> B
                    end
                ), Acc)
            )
    end.

%% Convert s to ASCII lowercase.
% local
% -spec ascii_lower(string()) -> string().
ascii_lower(S) ->
    ascii_lower_loop(S, 0, al_len(S), nil).

%% Return t if s contains no SP, HTAB, CTL, or DEL bytes (safe in request-target / Host).
% local
% -spec wire_atom_loop(string(), integer(), integer()) -> boolean().
wire_atom_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            B = al_at(S, I),
            ((B =< 32) orelse (B =:= 127))
        end) of
            true -> nil;
            false -> wire_atom_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Validate that s is non-empty and contains no whitespace or control bytes.
% -spec wire_atom_p(string()) -> boolean().
wire_atom_p(S) ->
    case (al_len(S) > 0) of true -> wire_atom_loop(S, 0, al_len(S)); false -> nil end.

%% Check whether comma-separated token list val contains token needle-lc (case-insensitive).
% local
% -spec has_token_ci_loop(string(), integer(), integer(), string()) -> boolean().
has_token_ci_loop(S, Pos, N, NeedleLc) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            Comma = bytes_find_byte(S, Pos, 44),
            End = case (Comma < 0) of
                true -> N;
                false -> Comma
            end,
            Tok = ascii_lower(trim_ows(al_sub(S, Pos, End))),
            case (Tok =:= NeedleLc) of
                true -> true;
                false -> case (Comma < 0) of
                    true -> nil;
                    false -> has_token_ci_loop(S, al_wrap((Comma + 1)), N, NeedleLc)
                end
            end
    end.

%% Return t if comma-separated header value val contains token needle-lc.
% -spec header_has_token_ci(string(), string()) -> boolean().
header_has_token_ci(Val, NeedleLc) ->
    has_token_ci_loop(Val, 0, al_len(Val), NeedleLc).

%% Return t if byte b is a control byte other than HTAB.
% local
% -spec ctl_byte_p(integer()) -> boolean().
ctl_byte_p(B) ->
    (((B < 32) andalso (not (B =:= 9))) orelse (B =:= 127)).

%% Return t if s[i..n) contains no control bytes other than HTAB.
% local
% -spec no_ctl_loop(string(), integer(), integer()) -> boolean().
no_ctl_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(ctl_byte_p(al_at(S, I))) of
            true -> nil;
            false -> no_ctl_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Return t if every LF in s from pos onward is preceded by CR.
% local
% -spec lf_paired_loop(string(), integer()) -> boolean().
lf_paired_loop(S, Pos) ->
    I = bytes_find_byte(S, Pos, 10),
    case (I < 0) of
        true -> true;
        false -> case ((I =:= 0) orelse (not (al_at(S, al_wrap((I - 1))) =:= 13))) of
            true -> nil;
            false -> lf_paired_loop(S, al_wrap((I + 1)))
        end
    end.

%% Return t if every CR in s[pos..n) is followed by LF.
% local
% -spec cr_paired_loop(string(), integer(), integer()) -> boolean().
cr_paired_loop(S, Pos, N) ->
    I = bytes_find_byte(S, Pos, 13),
    case (I < 0) of
        true -> true;
        false -> case ((al_wrap((I + 1)) >= N) orelse (not (al_at(S, al_wrap((I + 1))) =:= 10))) of
            true -> nil;
            false -> cr_paired_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Return t if an HTTP Upgrade header block has no NUL byte and no bare CR or bare LF.
% -spec head_framing_ok_p(string()) -> boolean().
head_framing_ok_p(Blk) ->
    case (bytes_find_byte(Blk, 0, 0) < 0) of
        true ->
            case al_truthy(cr_paired_loop(Blk, 0, al_len(Blk))) of
                true ->
                    lf_paired_loop(Blk, 0);
                false -> nil
            end;
        false -> nil
    end.

%% Validate the field-name token directly in the source. No whitespace is allowed before the colon.
% local
% -spec header_name_loop(string(), integer(), integer()) -> boolean().
header_name_loop(S, I, End) ->
    case (I =:= End) of
        true -> true;
        false ->
            B = al_at(S, I),
            case (((B >= 48) andalso (B =< 57)) orelse
                al_truthy(ascii_upper_p(B)) orelse
                ((B >= 97) andalso (B =< 122)) orelse
                (B =:= 33) orelse
                ((B >= 35) andalso (B =< 39)) orelse
                (B =:= 42) orelse
                (B =:= 43) orelse
                (B =:= 45) orelse
                (B =:= 46) orelse
                (B =:= 94) orelse
                (B =:= 95) orelse
                (B =:= 96) orelse
                (B =:= 124) orelse
                (B =:= 126)) of
                true ->
                    header_name_loop(S, al_wrap((I + 1)), End);
                false -> nil
            end
    end.

%% Parse HTTP header lines from raw[pos..n) into a lowercase-keyed map (joining duplicates with ", ").
%% Reject obs-fold, invalid field names, and control bytes in values.
% -spec parse_headers_loop(string(), integer(), integer(), #{string() => string()}) -> #{string() => string()} | nil.
parse_headers_loop(Raw, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            Crlf = string_find(Raw, "\r\n", Pos),
            Eol = case (Crlf >= 0) of
                true -> Crlf;
                false -> N
            end,
            NextPos = case (Crlf >= 0) of
                true -> al_wrap((Crlf + 2));
                false -> N
            end,
            Colon = bytes_find_byte(Raw, Pos, 58),
            case ((Colon =< Pos) orelse
                (Colon >= Eol) orelse
                (not al_truthy(header_name_loop(Raw, Pos, Colon))) orelse
                (not al_truthy(no_ctl_loop(Raw, al_wrap((Colon + 1)), Eol)))) of
                true -> nil;
                false ->
                    K = ascii_lower(al_sub(Raw, Pos, Colon)),
                    V = trim_ows(al_sub(Raw, al_wrap((Colon + 1)), Eol)),
                    V1 = case maps:is_key(K, Acc) of
                        true -> (maps:get(K, Acc, nil) ++ ", " ++ V);
                        false -> V
                    end,
                    parse_headers_loop(Raw, NextPos, N, al_put(Acc, K, V1))
            end
    end.

%% Prepend the last few non-word-aligned payload bytes (payload byte i at data[base + i]) in wire order.
% local
% -spec xor_mask_tail(string(), integer(), integer(), integer(), integer(), list(string())) -> list(string()).
xor_mask_tail(Data, Base, End, Stop, MaskU32, Acc) ->
    case (End =:= Stop) of
        true -> Acc;
        false ->
            I = al_wrap((End - 1)),
            K = ((MaskU32 bsr (al_wrap(((I band 3) bsl 3)) band 63)) band 255),
            xor_mask_tail(
                Data,
                Base,
                I,
                Stop,
                MaskU32,
                al_cons(bytes_byte((al_at(Data, al_wrap((Base + I))) bxor K)), Acc)
            )
    end.

%% XOR eight payload bytes per iteration using two fixnum-safe words, prepending the chunks in wire order
%% without a reversal; returns the chunk list.
% local
% -spec xor_mask_words(string(), integer(), integer(), integer(), list(string())) -> list(string()).
xor_mask_words(Data, Base, End, MaskU32, Acc) ->
    case (End =:= 0) of
        true -> Acc;
        false ->
            I = al_wrap((End - 8)),
            Lo = bytes_u32((bytes_u32_at(Data, al_wrap((Base + I))) bxor MaskU32)),
            Hi = bytes_u32((bytes_u32_at(Data, al_wrap((Base + al_wrap((I + 4))))) bxor MaskU32)),
            xor_mask_words(Data, Base, I, MaskU32, [Lo | al_cons(Hi, Acc)])
    end.

%% RFC 6455 XOR masking/unmasking of the n bytes data[base..base+n) with a 4-byte key, as a wire-order chunk
%% list (masking is relative to the payload start, so base only selects where the payload lies).
% -spec ws_xor_mask_chunks(string(), integer(), integer(), integer()) -> list(string()).
ws_xor_mask_chunks(Data, Base, N, MaskU32) ->
    Aligned = (N band -8),
    xor_mask_words(Data, Base, Aligned, MaskU32, xor_mask_tail(Data, Base, N, Aligned, MaskU32, nil)).

%% Unmask the payload directly from its enclosing buffer, with the key at mask-off.
% -spec ws_unmask(string(), integer(), integer(), integer()) -> string().
ws_unmask(Buf, Base, N, MaskOff) ->
    case (N =:= 0) of
        true -> "";
        false -> bytes_concat(ws_xor_mask_chunks(Buf, Base, N, bytes_u32_at(Buf, MaskOff)))
    end.

%% Encode the RFC 6455 payload-length field (7-bit, 16-bit or 64-bit form) with the mask bit mbit.
% local
% -spec ws_len_hdr(integer(), integer()) -> string().
ws_len_hdr(Plen, Mbit) ->
    case (Plen =< 125) of
        true -> bytes_byte((Mbit bor Plen));
        false -> case (Plen =< 65535) of
            true -> (bytes_byte((Mbit bor 126)) ++ bytes_u16_be(Plen));
            false -> (bytes_byte((Mbit bor 127)) ++ bytes_u32_be((Plen bsr 32)) ++ bytes_u32_be((Plen band 4294967295)))
        end
    end.

%% Encode one complete RFC 6455 frame (masked with 4-byte mask4 iff masked-p is true); a masked frame is
%% assembled in one concatenation of the header and the masked payload chunks.
% -spec encode_ws_frame(integer(), boolean(), boolean(), string(), string()) -> string().
encode_ws_frame(Opcode, Fin, MaskedP, Mask4, Payload) ->
    B0 = (case al_truthy(Fin) of
    true -> 128;
    false -> 0
end bor (Opcode band 15)),
    Plen = al_len(Payload),
    case al_truthy(MaskedP) of
        true -> bytes_concat([bytes_byte(B0) | [ws_len_hdr(Plen, 128) | al_cons(Mask4, ws_xor_mask_chunks(Payload, 0, Plen, bytes_u32_at(Mask4, 0)))]]);
        false -> (bytes_byte(B0) ++ ws_len_hdr(Plen, 0) ++ Payload)
    end.

%% Return t if byte b is a valid RFC 3629 UTF-8 continuation byte (0x80..0xBF).
% local
% -spec utf8_cont_p(integer()) -> boolean().
utf8_cont_p(B) ->
    ((B >= 128) andalso (B =< 191)).

%% Strictly validate s[i..n) as RFC 3629 UTF-8 (rejects invalid leads, truncations, overlongs, surrogates, >U+10FFFF).
% local
% -spec ws_valid_utf8_loop(string(), integer(), integer()) -> boolean().
ws_valid_utf8_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case ((al_wrap((N - I)) >= 4) andalso ((bytes_u32_at(S, I) band 2155905152) =:= 0)) of
            true -> ws_valid_utf8_loop(S, al_wrap((I + 4)), N);
            false -> B0 = al_at(S, I),
            case (B0 =< 127) of
                true -> ws_valid_utf8_loop(S, al_wrap((I + 1)), N);
                false -> case ((B0 >= 194) andalso (B0 =< 223)) of
                    true -> case ((al_wrap((I + 1)) < N) andalso al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 1)))))) of
                        true -> ws_valid_utf8_loop(S, al_wrap((I + 2)), N);
                        false -> nil
                    end;
                    false -> case (B0 =:= 224) of
                        true -> case ((al_wrap((I + 2)) < N) andalso
                            al_truthy(begin
                                B1 = al_at(S, al_wrap((I + 1))),
                                ((B1 >= 160) andalso (B1 =< 191))
                            end) andalso
                            al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2)))))) of
                            true -> ws_valid_utf8_loop(S, al_wrap((I + 3)), N);
                            false -> nil
                        end;
                        false -> case (((B0 >= 225) andalso (B0 =< 236)) orelse ((B0 >= 238) andalso (B0 =< 239))) of
                            true -> case ((al_wrap((I + 2)) < N) andalso
                                al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 1))))) andalso
                                al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2)))))) of
                                true -> ws_valid_utf8_loop(S, al_wrap((I + 3)), N);
                                false -> nil
                            end;
                            false -> case (B0 =:= 237) of
                                true -> case ((al_wrap((I + 2)) < N) andalso
                                    al_truthy(begin
                                        B1_1 = al_at(S, al_wrap((I + 1))),
                                        ((B1_1 >= 128) andalso (B1_1 =< 159))
                                    end) andalso
                                    al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2)))))) of
                                    true -> ws_valid_utf8_loop(S, al_wrap((I + 3)), N);
                                    false -> nil
                                end;
                                false -> case (B0 =:= 240) of
                                    true -> case ((al_wrap((I + 3)) < N) andalso
                                        al_truthy(begin
                                            B1_2 = al_at(S, al_wrap((I + 1))),
                                            ((B1_2 >= 144) andalso (B1_2 =< 191))
                                        end) andalso
                                        al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2))))) andalso
                                        al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 3)))))) of
                                        true -> ws_valid_utf8_loop(S, al_wrap((I + 4)), N);
                                        false -> nil
                                    end;
                                    false -> case ((B0 >= 241) andalso (B0 =< 243)) of
                                        true -> case ((al_wrap((I + 3)) < N) andalso
                                            al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 1))))) andalso
                                            al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2))))) andalso
                                            al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 3)))))) of
                                            true -> ws_valid_utf8_loop(S, al_wrap((I + 4)), N);
                                            false -> nil
                                        end;
                                        false -> case (B0 =:= 244) of
                                            true -> case ((al_wrap((I + 3)) < N) andalso
                                                al_truthy(begin
                                                    B1_3 = al_at(S, al_wrap((I + 1))),
                                                    ((B1_3 >= 128) andalso (B1_3 =< 143))
                                                end) andalso
                                                al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2))))) andalso
                                                al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 3)))))) of
                                                true -> ws_valid_utf8_loop(S, al_wrap((I + 4)), N);
                                                false -> nil
                                            end;
                                            false -> nil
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

%% Return t iff byte string s is valid RFC 3629 UTF-8.
% -spec ws_valid_utf8_p(string()) -> boolean().
ws_valid_utf8_p(S) ->
    ws_valid_utf8_loop(S, 0, al_len(S)).

%% Retreat cut index past any trailing UTF-8 continuation bytes so s[0..cut) stays valid UTF-8.
% local
% -spec utf8_truncate_loop(string(), integer()) -> integer().
utf8_truncate_loop(S, Cut) ->
    case (Cut =< 0) of
        true -> 0;
        false -> case al_truthy(utf8_cont_p(al_at(S, Cut))) of
            true -> utf8_truncate_loop(S, al_wrap((Cut - 1)));
            false -> Cut
        end
    end.

%% Truncate valid UTF-8 string s to at most max-bytes on a UTF-8 code-point boundary.
% local
% -spec utf8_truncate(string(), integer()) -> string().
utf8_truncate(S, MaxBytes) ->
    case (al_len(S) =< MaxBytes) of
        true -> S;
        false -> al_sub(S, 0, utf8_truncate_loop(S, MaxBytes))
    end.

%% Encode a Close frame payload (2-byte big-endian code + UTF-8 reason truncated safely to <= 123 bytes).
% -spec encode_close_payload(integer(), string()) -> string().
encode_close_payload(Code, Reason) ->
    case (Code =< 0) of
        true -> "";
        false -> (bytes_u16_be(Code) ++ utf8_truncate(Reason, 123))
    end.

%% Return t iff opcode is a valid RFC 6455 opcode (0, 1, 2, 8, 9, 10).
% -spec ws_valid_opcode_p(integer()) -> boolean().
ws_valid_opcode_p(Op) ->
    ((Op =:= 0) orelse
        (Op =:= 1) orelse
        (Op =:= 2) orelse
        (Op =:= 8) orelse
        (Op =:= 9) orelse
        (Op =:= 10)).

%% Return t iff code is a legal RFC 6455 Section 7.4.1/7.4.2 on-the-wire close status code under the IANA
%% WebSocket Close Code registry: 1000-1003, 1007-1014 (assigned), and 3000-4999 (registered/private use).
%% Rejects 0-999, 1004-1006 and 1015 (reserved, MUST NOT appear on the wire), unassigned 1016-2999, and 5000+.
% -spec ws_valid_close_code_p(integer()) -> boolean().
ws_valid_close_code_p(Code) ->
    (((Code >= 1000) andalso (Code =< 1003)) orelse
        ((Code >= 1007) andalso (Code =< 1014)) orelse
        ((Code >= 3000) andalso (Code =< 4999))).

%% Payload length of a frame whose header starts buf when it passes every check read-one-frame applies (the
%% 7/16/64-bit forms, minimal encoding, 64-bit MSB clear, max-frame-bytes), else -1; ext is the extended-length
%% byte count (0, 2 or 8) and buf holds at least 2 + ext bytes.
% -spec ws_fast_plen(string(), integer(), integer(), integer()) -> integer().
ws_fast_plen(Buf, Len7, Ext, MaxFrameBytes) ->
    case (Ext =:= 0) of
        true -> case (Len7 > MaxFrameBytes) of
            true -> -1;
            false -> Len7
        end;
        false -> case (Ext =:= 2) of
            true -> Plen = u16_be_at(Buf, 2),
            case ((Plen < 126) orelse (Plen > MaxFrameBytes)) of
                true -> -1;
                false -> Plen
            end;
            false -> Hi = u32_be_at(Buf, 2),
            Lo = u32_be_at(Buf, 6),
            MaxHi = (MaxFrameBytes bsr 32),
            MaxLo = (MaxFrameBytes band 4294967295),
            case ((not ((Hi band 2147483648) =:= 0)) orelse
                ((Hi =:= 0) andalso (Lo < 65536)) orelse
                (Hi > MaxHi) orelse
                ((Hi =:= MaxHi) andalso (Lo > MaxLo))) of
                true -> -1;
                false -> (al_wrap((Hi bsl 32)) bor Lo)
            end
        end
    end.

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

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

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

