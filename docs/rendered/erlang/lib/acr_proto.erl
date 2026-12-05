% [Alien pure view (erlang) | 90 fns, 4 structs | 0 effectful]
-module(acr_proto).
-export([pb_wire_varint/0, pb_wire_i64/0, pb_wire_len/0, pb_wire_i32/0, pb_max_varint_bytes/0, pb_max_depth/0, pb_max_len/0, pb_max_fields/0, pb_max_field_num/0, proto_i64_to_u64/1, proto_u64_to_i64/1, proto_encode_varint_u64/1, proto_decode_varint_u64/2, proto_encode_varint/1, proto_decode_varint/2, proto_zigzag_encode_u64/1, proto_zigzag_decode_u64/1, proto_encode_sint64/1, proto_decode_sint64/2, proto_encode_fixed32/1, proto_decode_fixed32/2, proto_encode_sfixed32/1, proto_decode_sfixed32/2, proto_encode_fixed64_u64/1, proto_decode_fixed64_u64/2, proto_encode_fixed64/1, proto_decode_fixed64/2, proto_encode_tag/2, proto_concat/1, proto_decode_tag/2, proto_field_varint/2, proto_field_varint_u64/2, proto_field_sint64/2, proto_field_bool/2, proto_field_fixed32/2, proto_field_fixed64/2, proto_field_fixed64_u64/2, proto_field_bytes/2, proto_field_string/2, proto_field_submsg/2, proto_encode_fields/1, proto_encode_packed_varint/2, proto_decode_packed_varint/1, proto_encode_packed_sint64/2, proto_decode_packed_sint64/1, proto_encode_packed_fixed32/2, proto_decode_packed_fixed32/1, proto_encode_packed_fixed64/2, proto_decode_packed_fixed64/1, proto_skip_field/3, proto_decode_submessage/2, proto_decode_message/1, proto_find_field/2, proto_find_all_fields/2, grpc_encode_frame/2, grpc_decode_frame_at/2, grpc_decode_frame/1, grpc_decode_stream/1]).

%% Full 64-bit unsigned integer represented as two unsigned 32-bit fixnum halves.
-record(protou64, {hi, lo}).

%% Single decoded Protobuf field pairing field number, wire type, and wire value.
-record(protofield, {num, wire_type, val}).

%% Decoded gRPC 5-byte length-prefixed frame with compression flag and raw payload.
-record(grpcframe, {compressed, payload}).

%% Decoded Protobuf wire value tagged by wire representation.
%% -type protoval() :: {pbvarint, protou64()} | {pbfixed64, protou64()} | {pbbytes, string()} | {pbfixed32, integer()}.

% module acr_proto

%% Protobuf wire type 0: varint (int32, int64, uint32, uint64, sint32, sint64, bool, enum).
% -spec pb_wire_varint() -> integer().
pb_wire_varint() ->
    0.

%% Protobuf wire type 1: 64-bit little-endian (fixed64, sfixed64, double).
% -spec pb_wire_i64() -> integer().
pb_wire_i64() ->
    1.

%% Protobuf wire type 2: length-delimited (string, bytes, embedded messages, packed repeated).
% -spec pb_wire_len() -> integer().
pb_wire_len() ->
    2.

%% Protobuf wire type 5: 32-bit little-endian (fixed32, sfixed32, float).
% -spec pb_wire_i32() -> integer().
pb_wire_i32() ->
    5.

%% Maximum encoded bytes for a 64-bit unsigned varint (ceil(64/7) = 10).
% -spec pb_max_varint_bytes() -> integer().
pb_max_varint_bytes() ->
    10.

%% Maximum nested submessage recursion depth permitted during decoding.
% -spec pb_max_depth() -> integer().
pb_max_depth() ->
    64.

%% Maximum length-delimited payload or gRPC frame payload size (16 MiB).
% -spec pb_max_len() -> integer().
pb_max_len() ->
    16777216.

%% Maximum fields per decoded message, elements per packed field, and frames per gRPC stream.
% -spec pb_max_fields() -> integer().
pb_max_fields() ->
    1048576.

%% Maximum valid Protobuf field number (2^29 - 1).
% -spec pb_max_field_num() -> integer().
pb_max_field_num() ->
    536870911.

make_protou64(Hi, Lo) -> #protou64{hi = Hi, lo = Lo}.
protou64_p(X) -> is_record(X, protou64).
protou64_hi(#protou64{hi = Val}) -> Val.
protou64_with_hi(Rec, Val) -> Rec#protou64{hi = Val}.
protou64_lo(#protou64{lo = Val}) -> Val.
protou64_with_lo(Rec, Val) -> Rec#protou64{lo = Val}.

make_protofield(Num, WireType, Val) -> #protofield{num = Num, wire_type = WireType, val = Val}.
protofield_p(X) -> is_record(X, protofield).
protofield_num(#protofield{num = Val}) -> Val.
protofield_with_num(Rec, Val) -> Rec#protofield{num = Val}.
protofield_wire_type(#protofield{wire_type = Val}) -> Val.
protofield_with_wire_type(Rec, Val) -> Rec#protofield{wire_type = Val}.
protofield_val(#protofield{val = Val}) -> Val.
protofield_with_val(Rec, Val) -> Rec#protofield{val = Val}.

make_grpcframe(Compressed, Payload) -> #grpcframe{compressed = Compressed, payload = Payload}.
grpcframe_p(X) -> is_record(X, grpcframe).
grpcframe_compressed(#grpcframe{compressed = Val}) -> Val.
grpcframe_with_compressed(Rec, Val) -> Rec#grpcframe{compressed = Val}.
grpcframe_payload(#grpcframe{payload = Val}) -> Val.
grpcframe_with_payload(Rec, Val) -> Rec#grpcframe{payload = Val}.

%% Encode byte value b (0..255) as a 1-byte string.
% local
% -spec byte_str(integer()) -> string().
byte_str(B) ->
    bytes_byte(B).

%% Mask an integer to its unsigned 32-bit representation (0 .. 4294967295).
% local
% -spec u32(integer()) -> integer().
u32(X) ->
    (X band 4294967295).

%% Encode an unsigned 32-bit integer as 4 big-endian bytes in one allocation via bytes-u32.
% local
% -spec encode_u32_be(integer()) -> string().
encode_u32_be(V) ->
    bytes_u32((((V bsr 24) band 255) bor (al_wrap((((V bsr 16) band 255) bsl 8)) bor (al_wrap((((V bsr 8) band 255) bsl 16)) bor al_wrap(((V band 255) bsl 24)))))).

%% Decode an unsigned 32-bit big-endian integer starting at pos (caller ensures pos+4 <= len).
% local
% -spec decode_u32_be(string(), integer()) -> integer().
decode_u32_be(S, Pos) ->
    (al_wrap((al_at(S, Pos) bsl 24)) bor (al_wrap((al_at(S, al_wrap((Pos + 1))) bsl 16)) bor (al_wrap((al_at(S, al_wrap((Pos + 2))) bsl 8)) bor al_at(S, al_wrap((Pos + 3)))))).

%% Decode an unsigned 32-bit little-endian integer starting at pos (caller ensures pos+4 <= len).
% local
% -spec decode_u32_le(string(), integer()) -> integer().
decode_u32_le(S, Pos) ->
    bytes_u32_at(S, Pos).

%% Convert a signed 61-bit Alien i64 into a full 64-bit two's-complement ProtoU64.
% -spec proto_i64_to_u64(integer()) -> protou64().
proto_i64_to_u64(N) ->
    make_protou64(u32((N bsr 32)), u32(N)).

%% Convert a 64-bit two's-complement ProtoU64 into a signed 61-bit Alien i64, failing if out of range.
% -spec proto_u64_to_i64(protou64()) -> result(integer(), string()).
proto_u64_to_i64(V) ->
    Hi = u32(protou64_hi(V)),
    Lo = u32(protou64_lo(V)),
    case (Hi < 268435456) of
        true -> ok((al_wrap((Hi bsl 32)) bor Lo));
        false -> case (Hi >= 4026531840) of
            true -> SignedHi = al_wrap((Hi - 4294967296)),
            ok(al_wrap((al_wrap((SignedHi bsl 32)) + Lo)));
            false -> err("varint: value outside signed 61-bit i64 range")
        end
    end.

%% Encode a non-negative 61-bit integer (> 34359738367) into base-128 varint bytes.
% local
% -spec encode_varint_pos_loop(integer(), list(string())) -> string().
encode_varint_pos_loop(N, Acc) ->
    case (N < 128) of
        true -> bytes_concat(lists:reverse(al_cons(byte_str(N), Acc)));
        false -> encode_varint_pos_loop((N bsr 7), al_cons(byte_str(((N band 127) bor 128)), Acc))
    end.

%% Fast-path base-128 varint encoder for non-negative 61-bit integers (1-2 allocations for 1..5 bytes).
% local
% -spec encode_varint_pos(integer()) -> string().
encode_varint_pos(N) ->
    case (N < 128) of
        true -> bytes_byte(N);
        false -> case (N < 16384) of
            true -> al_sub(bytes_u32((((N band 127) bor 128) bor al_wrap(((N bsr 7) bsl 8)))), 0, 2);
            false -> case (N < 2097152) of
                true -> al_sub(bytes_u32((((N band 127) bor 128) bor (al_wrap(((((N bsr 7) band 127) bor 128) bsl 8)) bor al_wrap(((N bsr 14) bsl 16))))), 0, 3);
                false -> case (N < 268435456) of
                    true -> bytes_u32((((N band 127) bor 128) bor (al_wrap(((((N bsr 7) band 127) bor 128) bsl 8)) bor (al_wrap(((((N bsr 14) band 127) bor 128) bsl 16)) bor al_wrap(((N bsr 21) bsl 24))))));
                    false -> case (N < 34359738368) of
                        true -> al_sub(bytes_u64((((N band 127) bor 128) bor (al_wrap(((((N bsr 7) band 127) bor 128) bsl 8)) bor (al_wrap(((((N bsr 14) band 127) bor 128) bsl 16)) bor (al_wrap(((((N bsr 21) band 127) bor 128) bsl 24)) bor al_wrap(((N bsr 28) bsl 32))))))), 0, 5);
                        false -> encode_varint_pos_loop(N, nil)
                    end
                end
            end
        end
    end.

%% Encode a negative 61-bit signed integer as a canonical 10-byte 64-bit two's-complement varint.
% local
% -spec encode_varint_neg(integer()) -> string().
encode_varint_neg(N) ->
    W0 = (((N band 127) bor 128) bor (al_wrap(((((N bsr 7) band 127) bor 128) bsl 8)) bor (al_wrap(((((N bsr 14) band 127) bor 128) bsl 16)) bor al_wrap(((((N bsr 21) band 127) bor 128) bsl 24))))),
    W1 = ((((N bsr 28) band 127) bor 128) bor (al_wrap(((((N bsr 35) band 127) bor 128) bsl 8)) bor (al_wrap(((((N bsr 42) band 127) bor 128) bsl 16)) bor al_wrap(((((N bsr 49) band 127) bor 128) bsl 24))))),
    (bytes_u32(W0) ++ bytes_u32(W1) ++ bytes_byte((((N bsr 56) band 127) bor 128)) ++ bytes_byte(1)).

%% Encode a 64-bit unsigned (hi, lo) with hi > 0 into base-128 varint bytes without ProtoU64 allocs.
% local
% -spec encode_varint_u64_loop(integer(), integer(), list(string())) -> string().
encode_varint_u64_loop(Hi, Lo, Acc) ->
    Chunk = (Lo band 127),
    Nlo = u32(((Lo bsr 7) bor al_wrap(((Hi band 127) bsl 25)))),
    Nhi = (Hi bsr 7),
    case ((Nhi =:= 0) andalso (Nlo =:= 0)) of
        true -> bytes_concat(lists:reverse(al_cons(byte_str(Chunk), Acc)));
        false -> encode_varint_u64_loop(Nhi, Nlo, al_cons(byte_str((Chunk bor 128)), Acc))
    end.

%% Encode a full 64-bit ProtoU64 as a canonical Protobuf base-128 varint (1 to 10 bytes).
% -spec proto_encode_varint_u64(protou64()) -> string().
proto_encode_varint_u64(V) ->
    Hi = u32(protou64_hi(V)),
    Lo = u32(protou64_lo(V)),
    case (Hi =:= 0) of
        true -> encode_varint_pos(Lo);
        false -> encode_varint_u64_loop(Hi, Lo, nil)
    end.

%% Decode a base-128 varint into ProtoU64, enforcing the 10-byte and 64-bit overflow bounds.
% local
% -spec decode_varint_u64_loop(string(), integer(), integer(), integer(), integer(), integer()) -> result({protou64(), integer()}, string()).
decode_varint_u64_loop(Buf, N, Pos, Idx, Hi, Lo) ->
    case (Pos >= N) of
        true -> err("varint: truncated input");
        false -> case (Idx >= 10) of
            true -> err("varint: exceeds 10-byte 64-bit limit");
            false -> B = al_at(Buf, Pos),
            Payload = (B band 127),
            Cont = (B >= 128),
            case ((Idx =:= 9) andalso (Payload > 1)) of
                true -> err("varint: 10th byte overflows 64-bit unsigned range");
                false ->
                    Shift = al_wrap((Idx * 7)),
                    NewLo = case (Shift < 32) of
                        true -> u32((Lo bor al_wrap((Payload bsl (Shift band 63)))));
                        false -> Lo
                    end,
                    NewHi = case (Shift >= 32) of
                        true -> u32((Hi bor al_wrap((Payload bsl (al_wrap((Shift - 32)) band 63)))));
                        false -> case (al_wrap((Shift + 7)) > 32) of
                            true -> u32((Hi bor (Payload bsr (al_wrap((32 - Shift)) band 63))));
                            false -> Hi
                        end
                    end,
                    case al_truthy(Cont) of
                        true -> decode_varint_u64_loop(Buf, N, al_wrap((Pos + 1)), al_wrap((Idx + 1)), NewHi, NewLo);
                        false -> ok(al_cons(make_protou64(NewHi, NewLo), al_wrap((Pos + 1))))
                    end
            end
        end
    end.

%% Decode a Protobuf base-128 varint starting at pos into (Ok (cons ProtoU64 next-pos)).
% -spec proto_decode_varint_u64(string(), integer()) -> result({protou64(), integer()}, string()).
proto_decode_varint_u64(Buf, Pos) ->
    N = al_len(Buf),
    case (Pos < 0) of
        true -> err("varint: negative offset");
        false -> case (Pos >= N) of
            true -> err("varint: truncated input");
            false -> B0 = al_at(Buf, Pos),
            case (B0 < 128) of
                true -> ok(al_cons(make_protou64(0, B0), al_wrap((Pos + 1))));
                false ->
                    P1 = al_wrap((Pos + 1)),
                    case (P1 >= N) of
                        true -> err("varint: truncated input");
                        false ->
                            B1 = al_at(Buf, P1),
                            case (B1 < 128) of
                                true -> ok(al_cons(make_protou64(0, ((B0 band 127) bor al_wrap((B1 bsl 7)))), al_wrap((Pos + 2))));
                                false -> decode_varint_u64_loop(Buf, N, Pos, 0, 0, 0)
                            end
                    end
            end
        end
    end.

%% Encode a signed 61-bit i64 as a Protobuf varint (negative values use 10-byte two's complement).
% -spec proto_encode_varint(integer()) -> string().
proto_encode_varint(N) ->
    case (N >= 0) of
        true -> encode_varint_pos(N);
        false -> encode_varint_neg(N)
    end.

%% Fast-path varint decoder for 3..8-byte non-negative values (up to 56 bits), falling back to
%% proto-decode-varint-u64 on 9..10-byte varints.
% local
% -spec decode_varint_i64_loop(string(), integer(), integer(), integer(), integer(), integer()) -> result({integer(), integer()}, string()).
decode_varint_i64_loop(Buf, N, Pos, Shift, Acc, Start) ->
    case (Pos >= N) of
        true -> err("varint: truncated input");
        false -> case (Shift >= 56) of
            true -> case proto_decode_varint_u64(Buf, Start) of
                _ -> err(e);
                _ -> case proto_u64_to_i64(al_car(p)) of
                    _ -> err(e);
                    _ -> ok(al_cons(v, al_cdr(p)));
                    _ -> nil
                end;
                _ -> nil
            end;
            false -> B = al_at(Buf, Pos),
            Val = (Acc bor al_wrap(((B band 127) bsl (Shift band 63)))),
            case (B < 128) of
                true -> ok(al_cons(Val, al_wrap((Pos + 1))));
                false -> decode_varint_i64_loop(Buf, N, al_wrap((Pos + 1)), al_wrap((Shift + 7)), Val, Start)
            end
        end
    end.

%% Decode a Protobuf varint starting at pos into a signed 61-bit i64.
% -spec proto_decode_varint(string(), integer()) -> result({integer(), integer()}, string()).
proto_decode_varint(Buf, Pos) ->
    N = al_len(Buf),
    case (Pos < 0) of
        true -> err("varint: negative offset");
        false -> case (Pos >= N) of
            true -> err("varint: truncated input");
            false -> B0 = al_at(Buf, Pos),
            case (B0 < 128) of
                true -> ok(al_cons(B0, al_wrap((Pos + 1))));
                false ->
                    P1 = al_wrap((Pos + 1)),
                    case (P1 >= N) of
                        true -> err("varint: truncated input");
                        false ->
                            B1 = al_at(Buf, P1),
                            case (B1 < 128) of
                                true -> ok(al_cons(((B0 band 127) bor al_wrap((B1 bsl 7))), al_wrap((Pos + 2))));
                                false ->
                                    decode_varint_i64_loop(
                                        Buf,
                                        N,
                                        al_wrap((Pos + 2)),
                                        14,
                                        ((B0 band 127) bor al_wrap(((B1 band 127) bsl 7))),
                                        Pos
                                    )
                            end
                    end
            end
        end
    end.

%% Apply Protobuf 64-bit ZigZag encoding to a two's-complement signed ProtoU64.
% -spec proto_zigzag_encode_u64(protou64()) -> protou64().
proto_zigzag_encode_u64(V) ->
    Hi = u32(protou64_hi(V)),
    Lo = u32(protou64_lo(V)),
    Sign = case (Hi >= 2147483648) of
        true -> 4294967295;
        false -> 0
    end,
    ShHi = u32((al_wrap((Hi bsl 1)) bor (Lo bsr 31))),
    ShLo = u32(al_wrap((Lo bsl 1))),
    make_protou64((ShHi bxor Sign), (ShLo bxor Sign)).

%% Reverse Protobuf 64-bit ZigZag encoding back to a two's-complement signed ProtoU64.
% -spec proto_zigzag_decode_u64(protou64()) -> protou64().
proto_zigzag_decode_u64(V) ->
    Hi = u32(protou64_hi(V)),
    Lo = u32(protou64_lo(V)),
    Mask = case ((Lo band 1) =:= 1) of
        true -> 4294967295;
        false -> 0
    end,
    UrHi = (Hi bsr 1),
    UrLo = u32(((Lo bsr 1) bor al_wrap(((Hi band 1) bsl 31)))),
    make_protou64((UrHi bxor Mask), (UrLo bxor Mask)).

%% Encode a signed 61-bit integer using Protobuf sint64 ZigZag varint encoding.
% -spec proto_encode_sint64(integer()) -> string().
proto_encode_sint64(N) ->
    case ((N >= -288230376151711744) andalso (N < 288230376151711744)) of
        true ->
            encode_varint_pos(
                case (N < 0) of
                    true -> al_wrap((al_wrap((-2 * N)) - 1));
                    false -> al_wrap((N bsl 1))
                end
            );
        false -> proto_encode_varint_u64(proto_zigzag_encode_u64(proto_i64_to_u64(N)))
    end.

%% Decode a Protobuf sint64 ZigZag varint starting at pos into a signed 61-bit i64.
% -spec proto_decode_sint64(string(), integer()) -> result({integer(), integer()}, string()).
proto_decode_sint64(Buf, Pos) ->
    N = al_len(Buf),
    case (Pos < 0) of
        true -> err("varint: negative offset");
        false -> case (Pos >= N) of
            true -> err("varint: truncated input");
            false -> B0 = al_at(Buf, Pos),
            case (B0 < 128) of
                true ->
                    ok(
                        al_cons(case ((B0 band 1) =:= 1) of
                            true -> al_wrap((0 - al_wrap(((B0 bsr 1) + 1))));
                            false -> (B0 bsr 1)
                        end, al_wrap((Pos + 1)))
                    );
                false ->
                    case proto_decode_varint_u64(Buf, Pos) of
                        _ -> err(e);
                        _ -> case proto_u64_to_i64(proto_zigzag_decode_u64(al_car(p))) of
                            _ -> err(e);
                            _ -> ok(al_cons(v, al_cdr(p)));
                            _ -> nil
                        end;
                        _ -> nil
                    end
            end
        end
    end.

%% Encode the low 32 bits of v as 4 little-endian bytes (Protobuf fixed32).
% -spec proto_encode_fixed32(integer()) -> string().
proto_encode_fixed32(V) ->
    bytes_u32(u32(V)).

%% Return t iff [pos, pos+width) lies inside a buffer of n bytes, written as `pos > n - width`
%% so an extreme pos can never wrap the 61-bit fixnum sum past the bound.
% local
% -spec span_ok(integer(), integer(), integer()) -> boolean().
span_ok(Pos, Width, N) ->
    ((Pos >= 0) andalso (N >= Width) andalso (Pos =< al_wrap((N - Width)))).

%% Decode an unsigned 32-bit little-endian integer starting at pos.
% -spec proto_decode_fixed32(string(), integer()) -> result({integer(), integer()}, string()).
proto_decode_fixed32(Buf, Pos) ->
    case (not al_truthy(span_ok(Pos, 4, al_len(Buf)))) of
        true -> err("fixed32: truncated input");
        false -> ok(al_cons(decode_u32_le(Buf, Pos), al_wrap((Pos + 4))))
    end.

%% Encode a signed 32-bit integer as 4 little-endian bytes (Protobuf sfixed32).
% -spec proto_encode_sfixed32(integer()) -> string().
proto_encode_sfixed32(V) ->
    bytes_u32(u32(V)).

%% Decode a signed 32-bit little-endian integer starting at pos.
% -spec proto_decode_sfixed32(string(), integer()) -> result({integer(), integer()}, string()).
proto_decode_sfixed32(Buf, Pos) ->
    case proto_decode_fixed32(Buf, Pos) of
        _ -> err(e);
        _ -> U = al_car(p),
        ok(
            al_cons(case (U >= 2147483648) of
                true -> al_wrap((U - 4294967296));
                false -> U
            end, al_cdr(p))
        );
        _ -> nil
    end.

%% Encode a full 64-bit ProtoU64 as 8 little-endian bytes (Protobuf fixed64).
% -spec proto_encode_fixed64_u64(protou64()) -> string().
proto_encode_fixed64_u64(V) ->
    (bytes_u32(u32(protou64_lo(V))) ++ bytes_u32(u32(protou64_hi(V)))).

%% Decode 8 little-endian bytes starting at pos into a full 64-bit ProtoU64.
% -spec proto_decode_fixed64_u64(string(), integer()) -> result({protou64(), integer()}, string()).
proto_decode_fixed64_u64(Buf, Pos) ->
    case (not al_truthy(span_ok(Pos, 8, al_len(Buf)))) of
        true -> err("fixed64: truncated input");
        false ->
            Lo = decode_u32_le(Buf, Pos),
            Hi = decode_u32_le(Buf, al_wrap((Pos + 4))),
            ok(al_cons(make_protou64(Hi, Lo), al_wrap((Pos + 8))))
    end.

%% Encode a signed 61-bit i64 as 8 little-endian bytes (Protobuf fixed64/sfixed64).
% -spec proto_encode_fixed64(integer()) -> string().
proto_encode_fixed64(V) ->
    bytes_u64(V).

%% Decode 8 little-endian bytes starting at pos into a signed 61-bit i64.
% -spec proto_decode_fixed64(string(), integer()) -> result({integer(), integer()}, string()).
proto_decode_fixed64(Buf, Pos) ->
    case proto_decode_fixed64_u64(Buf, Pos) of
        _ -> err(e);
        _ -> case proto_u64_to_i64(al_car(p)) of
            _ -> err(e);
            _ -> ok(al_cons(v, al_cdr(p)));
            _ -> nil
        end;
        _ -> nil
    end.

%% Encode a validated field tag `(field-num << 3) | wire-type` directly without Result wrapping.
% local
% -spec encode_tag_raw(integer(), integer()) -> string().
encode_tag_raw(FieldNum, WireType) ->
    encode_varint_pos((al_wrap((FieldNum bsl 3)) bor WireType)).

%% Encode a Protobuf field tag `(field-num << 3) | wire-type` as a varint, failing closed on a field
%% number outside 1..PB-MAX-FIELD-NUM or a wire type other than 0, 1, 2, or 5 (groups are unsupported).
% -spec proto_encode_tag(integer(), integer()) -> result(string(), string()).
proto_encode_tag(FieldNum, WireType) ->
    case ((FieldNum < 1) orelse (FieldNum > 536870911)) of
        true -> err("tag: field number out of valid range 1..536870911");
        false -> case (not ((WireType =:= 0) orelse (WireType =:= 1) orelse (WireType =:= 2) orelse (WireType =:= 5))) of
            true -> err("tag: wire type must be 0, 1, 2, or 5");
            false -> ok(encode_tag_raw(FieldNum, WireType))
        end
    end.

%% Prefix an encoded field value with a validated tag without intermediate Result allocation.
% local
% -spec tagged(integer(), integer(), string()) -> result(string(), string()).
tagged(Num, WireType, Payload) ->
    case ((Num < 1) orelse (Num > 536870911)) of
        true -> err("tag: field number out of valid range 1..536870911");
        false -> ok((encode_tag_raw(Num, WireType) ++ Payload))
    end.

%% Concatenate encoded field parts in order, returning the first error if any part failed.
% local
% -spec concat_loop(list(result(string(), string())), list(string())) -> result(string(), string()).
concat_loop(Parts, Acc) ->
    case (Parts =:= nil orelse Parts =:= []) of
        true -> ok(bytes_concat(lists:reverse(Acc)));
        false ->
            case al_car(Parts) of
                _ -> err(e);
                _ -> concat_loop(al_cdr(Parts), al_cons(s, Acc));
                _ -> nil
            end
    end.

%% Join a list of fallible field encodings into one message, failing closed on the first error.
% -spec proto_concat(list(result(string(), string()))) -> result(string(), string()).
proto_concat(Parts) ->
    concat_loop(Parts, nil).

%% Decode a Protobuf field tag starting at pos, validating field number and wire type.
% -spec proto_decode_tag(string(), integer()) -> result({{integer(), integer()}, integer()}, string()).
proto_decode_tag(Buf, Pos) ->
    case proto_decode_varint_u64(Buf, Pos) of
        _ -> err(e);
        _ -> U = al_car(p),
        Hi = protou64_hi(U),
        Lo = protou64_lo(U),
        case (not (Hi =:= 0)) of
            true -> err("tag: field number exceeds 32-bit tag range");
            false ->
                Fnum = (Lo bsr 3),
                Wtype = (Lo band 7),
                case ((Fnum < 1) orelse (Fnum > 536870911)) of
                    true -> err("tag: field number out of valid range 1..536870911");
                    false -> case ((Wtype =:= 3) orelse (Wtype =:= 4)) of
                        true -> err("tag: deprecated group wire types 3 and 4 are unsupported");
                        false -> case ((not (Wtype =:= 0)) andalso
                            (not (Wtype =:= 1)) andalso
                            (not (Wtype =:= 2)) andalso
                            (not (Wtype =:= 5))) of
                            true -> err("tag: invalid wire type");
                            false -> ok(al_cons(al_cons(Fnum, Wtype), al_cdr(p)))
                        end
                    end
                end
        end;
        _ -> nil
    end.

%% Encode a varint field (int32/int64/uint32/uint64/enum) with field number num, packing
%% 1-byte tag + 1..3-byte positive varints into a single bytes-u32 write.
% -spec proto_field_varint(integer(), integer()) -> result(string(), string()).
proto_field_varint(Num, N) ->
    case ((Num < 1) orelse (Num > 536870911)) of
        true -> err("tag: field number out of valid range 1..536870911");
        false -> case ((Num =< 15) andalso (N >= 0) andalso (N < 2097152)) of
            true -> Tag = al_wrap((Num bsl 3)),
            case (N < 128) of
                true -> ok(al_sub(bytes_u32((Tag bor al_wrap((N bsl 8)))), 0, 2));
                false -> case (N < 16384) of
                    true -> ok(al_sub(bytes_u32((Tag bor (al_wrap((((N band 127) bor 128) bsl 8)) bor al_wrap(((N bsr 7) bsl 16))))), 0, 3));
                    false -> ok(bytes_u32((Tag bor (al_wrap((((N band 127) bor 128) bsl 8)) bor (al_wrap(((((N bsr 7) band 127) bor 128) bsl 16)) bor al_wrap(((N bsr 14) bsl 24)))))))
                end
            end;
            false -> ok((encode_tag_raw(Num, 0) ++ proto_encode_varint(N)))
        end
    end.

%% Encode a full 64-bit unsigned varint field with field number num.
% -spec proto_field_varint_u64(integer(), protou64()) -> result(string(), string()).
proto_field_varint_u64(Num, V) ->
    tagged(Num, 0, proto_encode_varint_u64(V)).

%% Encode a ZigZag sint64 field with field number num.
% -spec proto_field_sint64(integer(), integer()) -> result(string(), string()).
proto_field_sint64(Num, N) ->
    tagged(Num, 0, proto_encode_sint64(N)).

%% Encode a boolean field with field number num.
% -spec proto_field_bool(integer(), boolean()) -> result(string(), string()).
proto_field_bool(Num, B) ->
    tagged(
        Num,
        0,
        bytes_byte(
            case al_truthy(B) of
                true -> 1;
                false -> 0
            end
        )
    ).

%% Encode a fixed32/sfixed32 field with field number num.
% -spec proto_field_fixed32(integer(), integer()) -> result(string(), string()).
proto_field_fixed32(Num, N) ->
    tagged(Num, 5, bytes_u32(u32(N))).

%% Encode a fixed64/sfixed64 field from a 61-bit i64 with field number num.
% -spec proto_field_fixed64(integer(), integer()) -> result(string(), string()).
proto_field_fixed64(Num, N) ->
    tagged(Num, 1, bytes_u64(N)).

%% Encode a full 64-bit fixed64 field from ProtoU64 with field number num.
% -spec proto_field_fixed64_u64(integer(), protou64()) -> result(string(), string()).
proto_field_fixed64_u64(Num, V) ->
    tagged(Num, 1, proto_encode_fixed64_u64(V)).

%% Encode a length-delimited bytes field, failing closed above the 16 MiB PB-MAX-LEN decode bound.
% -spec proto_field_bytes(integer(), string()) -> result(string(), string()).
proto_field_bytes(Num, Data) ->
    N = al_len(Data),
    case (N > 16777216) of
        true -> err("proto: length-delimited field exceeds 16 MiB bound");
        false -> case ((Num < 1) orelse (Num > 536870911)) of
            true -> err("tag: field number out of valid range 1..536870911");
            false -> ok((encode_tag_raw(Num, 2) ++ encode_varint_pos(N) ++ Data))
        end
    end.

%% Return t iff b is a UTF-8 continuation byte (0x80..0xBF).
% local
% -spec utf8_cont_p(integer()) -> boolean().
utf8_cont_p(B) ->
    ((B >= 128) andalso (B =< 191)).

%% Validate RFC 3629 UTF-8 bytes in s starting at pos (rejecting overlongs, surrogates, and > U+10FFFF).
% local
% -spec valid_utf8_loop(string(), integer(), integer()) -> boolean().
valid_utf8_loop(S, Pos, N) ->
    case (Pos >= N) of
        true -> true;
        false ->
            B0 = al_at(S, Pos),
            case (B0 < 128) of
                true -> valid_utf8_loop(S, al_wrap((Pos + 1)), N);
                false -> case ((B0 >= 194) andalso (B0 =< 223)) of
                    true -> case ((al_wrap((Pos + 1)) < N) andalso al_truthy(utf8_cont_p(al_at(S, al_wrap((Pos + 1)))))) of
                        true -> valid_utf8_loop(S, al_wrap((Pos + 2)), N);
                        false -> nil
                    end;
                    false -> case ((B0 >= 224) andalso (B0 =< 239)) of
                        true -> case (al_wrap((Pos + 2)) >= N) of
                            true -> nil;
                            false ->
                                B1 = al_at(S, al_wrap((Pos + 1))),
                                B2 = al_at(S, al_wrap((Pos + 2))),
                                case (not al_truthy(utf8_cont_p(B2))) of
                                    true -> nil;
                                    false -> case (B0 =:= 224) of
                                        true -> case ((B1 >= 160) andalso (B1 =< 191)) of
                                            true -> valid_utf8_loop(S, al_wrap((Pos + 3)), N);
                                            false -> nil
                                        end;
                                        false -> case (B0 =:= 237) of
                                            true -> case ((B1 >= 128) andalso (B1 =< 159)) of
                                                true -> valid_utf8_loop(S, al_wrap((Pos + 3)), N);
                                                false -> nil
                                            end;
                                            false -> case al_truthy(utf8_cont_p(B1)) of
                                                true -> valid_utf8_loop(S, al_wrap((Pos + 3)), N);
                                                false -> nil
                                            end
                                        end
                                    end
                                end
                        end;
                        false -> case ((B0 >= 240) andalso (B0 =< 244)) of
                            true -> case (al_wrap((Pos + 3)) >= N) of
                                true -> nil;
                                false ->
                                    B1_1 = al_at(S, al_wrap((Pos + 1))),
                                    B2_1 = al_at(S, al_wrap((Pos + 2))),
                                    B3 = al_at(S, al_wrap((Pos + 3))),
                                    case (not (al_truthy(utf8_cont_p(B2_1)) andalso al_truthy(utf8_cont_p(B3)))) of
                                        true -> nil;
                                        false -> case (B0 =:= 240) of
                                            true -> case ((B1_1 >= 144) andalso (B1_1 =< 191)) of
                                                true -> valid_utf8_loop(S, al_wrap((Pos + 4)), N);
                                                false -> nil
                                            end;
                                            false -> case (B0 =:= 244) of
                                                true -> case ((B1_1 >= 128) andalso (B1_1 =< 143)) of
                                                    true -> valid_utf8_loop(S, al_wrap((Pos + 4)), N);
                                                    false -> nil
                                                end;
                                                false -> case al_truthy(utf8_cont_p(B1_1)) of
                                                    true -> valid_utf8_loop(S, al_wrap((Pos + 4)), N);
                                                    false -> nil
                                                end
                                            end
                                        end
                                    end
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Return t iff s is valid RFC 3629 UTF-8.
% local
% -spec valid_utf8_p(string()) -> boolean().
valid_utf8_p(S) ->
    valid_utf8_loop(S, 0, al_len(S)).

%% Encode a length-delimited UTF-8 string field with field number num, rejecting invalid UTF-8.
% -spec proto_field_string(integer(), string()) -> result(string(), string()).
proto_field_string(Num, S) ->
    case (not al_truthy(valid_utf8_p(S))) of
        true -> err("proto: string field contains invalid UTF-8");
        false -> proto_field_bytes(Num, S)
    end.

%% Encode an embedded length-delimited submessage with field number num.
% -spec proto_field_submsg(integer(), string()) -> result(string(), string()).
proto_field_submsg(Num, MsgBytes) ->
    proto_field_bytes(Num, MsgBytes).

%% Encode a list of ProtoField records into a flat chunk list for single-pass bytes-concat,
%% verifying each field number and that wire-type matches the ProtoVal variant.
% local
% -spec encode_fields_loop(list(protofield()), list(string())) -> result(string(), string()).
encode_fields_loop(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> ok(bytes_concat(lists:reverse(Acc)));
        false ->
            F = al_car(Fs),
            Num = protofield_num(F),
            Wt = protofield_wire_type(F),
            case ((Num < 1) orelse (Num > 536870911)) of
                true -> err("tag: field number out of valid range 1..536870911");
                false ->
                    case protofield_val(F) of
                        {pbvarint, U} -> case (Wt =:= 0) of
                            true -> encode_fields_loop(al_cdr(Fs), [proto_encode_varint_u64(U) | al_cons(encode_tag_raw(Num, 0), Acc)]);
                            false -> err("proto: ProtoField wire-type does not match PbVarint")
                        end;
                        {pbfixed64, U_1} -> case (Wt =:= 1) of
                            true ->
                                encode_fields_loop(
                                    al_cdr(Fs),
                                    [proto_encode_fixed64_u64(U_1) | al_cons(encode_tag_raw(Num, 1), Acc)]
                                );
                            false -> err("proto: ProtoField wire-type does not match PbFixed64")
                        end;
                        {pbbytes, Bs} -> Blen = al_len(Bs),
                        case (not (Wt =:= 2)) of
                            true -> err("proto: ProtoField wire-type does not match PbBytes");
                            false -> case (Blen > 16777216) of
                                true -> err("proto: length-delimited field exceeds 16 MiB bound");
                                false -> encode_fields_loop(
                                    al_cdr(Fs),
                                    [Bs | [encode_varint_pos(Blen) | al_cons(encode_tag_raw(Num, 2), Acc)]]
                                )
                            end
                        end;
                        {pbfixed32, V} -> case (Wt =:= 5) of
                            true -> encode_fields_loop(al_cdr(Fs), [bytes_u32(u32(V)) | al_cons(encode_tag_raw(Num, 5), Acc)]);
                            false -> err("proto: ProtoField wire-type does not match PbFixed32")
                        end;
                        _ -> nil
                    end
            end
    end.

%% Encode a list of ProtoField records into Protobuf binary wire format, failing on an invalid tag.
% -spec proto_encode_fields(list(protofield())) -> result(string(), string()).
proto_encode_fields(Fields) ->
    encode_fields_loop(Fields, nil).

%% Encode a list of varints into packed payload bytes, failing fast on count or 16 MiB bounds.
% local
% -spec pack_varints(list(integer()), integer(), integer(), list(string())) -> result(string(), string()).
pack_varints(Xs, Cnt, Nbytes, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> ok(bytes_concat(lists:reverse(Acc)));
        false -> case (Cnt >= 1048576) of
            true -> err("packed: exceeds maximum element count");
            false -> Chunk = proto_encode_varint(al_car(Xs)),
            NextBytes = al_wrap((Nbytes + al_len(Chunk))),
            case (NextBytes > 16777216) of
                true -> err("proto: length-delimited field exceeds 16 MiB bound");
                false -> pack_varints(al_cdr(Xs), al_wrap((Cnt + 1)), NextBytes, al_cons(Chunk, Acc))
            end
        end
    end.

%% Encode a packed repeated varint field with field number num (always validating num).
% -spec proto_encode_packed_varint(integer(), list(integer())) -> result(string(), string()).
proto_encode_packed_varint(Num, Xs) ->
    case proto_encode_tag(Num, 2) of
        _ -> err(e);
        _ -> case (Xs =:= nil orelse Xs =:= []) of
            true -> ok("");
            false ->
                case pack_varints(Xs, 0, 0, nil) of
                    _ -> err(e);
                    _ -> ok((tag ++ encode_varint_pos(al_len(payload)) ++ payload));
                    _ -> nil
                end
        end;
        _ -> nil
    end.

%% Decode packed repeated varints from a length-delimited byte slice with 1-2 byte fast path.
% local
% -spec unpack_varints(string(), integer(), integer(), integer(), list(integer())) -> result(list(integer()), string()).
unpack_varints(Data, N, Pos, Count, Acc) ->
    case (Pos =:= N) of
        true -> ok(lists:reverse(Acc));
        false -> case (Count >= 1048576) of
            true -> err("packed: exceeds maximum element count");
            false -> B0 = al_at(Data, Pos),
            case (B0 < 128) of
                true -> unpack_varints(Data, N, al_wrap((Pos + 1)), al_wrap((Count + 1)), al_cons(B0, Acc));
                false ->
                    P1 = al_wrap((Pos + 1)),
                    case (P1 >= N) of
                        true -> err("varint: truncated input");
                        false ->
                            B1 = al_at(Data, P1),
                            case (B1 < 128) of
                                true ->
                                    unpack_varints(
                                        Data,
                                        N,
                                        al_wrap((Pos + 2)),
                                        al_wrap((Count + 1)),
                                        al_cons(((B0 band 127) bor al_wrap((B1 bsl 7))), Acc)
                                    );
                                false ->
                                    case proto_decode_varint(Data, Pos) of
                                        _ -> err(e);
                                        _ -> unpack_varints(Data, N, al_cdr(p), al_wrap((Count + 1)), al_cons(al_car(p), Acc));
                                        _ -> nil
                                    end
                            end
                    end
            end
        end
    end.

%% Decode a packed repeated varint payload into a list of i64 values.
% -spec proto_decode_packed_varint(string()) -> result(list(integer()), string()).
proto_decode_packed_varint(Data) ->
    case (al_len(Data) > 16777216) of
        true -> err("proto: length-delimited field exceeds 16 MiB bound");
        false -> unpack_varints(Data, al_len(Data), 0, 0, nil)
    end.

%% Encode a list of sint64 values into packed ZigZag varint bytes, failing fast on bounds.
% local
% -spec pack_sint64s(list(integer()), integer(), integer(), list(string())) -> result(string(), string()).
pack_sint64s(Xs, Cnt, Nbytes, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> ok(bytes_concat(lists:reverse(Acc)));
        false -> case (Cnt >= 1048576) of
            true -> err("packed: exceeds maximum element count");
            false -> Chunk = proto_encode_sint64(al_car(Xs)),
            NextBytes = al_wrap((Nbytes + al_len(Chunk))),
            case (NextBytes > 16777216) of
                true -> err("proto: length-delimited field exceeds 16 MiB bound");
                false -> pack_sint64s(al_cdr(Xs), al_wrap((Cnt + 1)), NextBytes, al_cons(Chunk, Acc))
            end
        end
    end.

%% Encode a packed repeated sint64 field with field number num (always validating num).
% -spec proto_encode_packed_sint64(integer(), list(integer())) -> result(string(), string()).
proto_encode_packed_sint64(Num, Xs) ->
    case proto_encode_tag(Num, 2) of
        _ -> err(e);
        _ -> case (Xs =:= nil orelse Xs =:= []) of
            true -> ok("");
            false ->
                case pack_sint64s(Xs, 0, 0, nil) of
                    _ -> err(e);
                    _ -> ok((tag ++ encode_varint_pos(al_len(payload)) ++ payload));
                    _ -> nil
                end
        end;
        _ -> nil
    end.

%% Decode packed repeated sint64 values from a length-delimited byte slice.
% local
% -spec unpack_sint64s(string(), integer(), integer(), integer(), list(integer())) -> result(list(integer()), string()).
unpack_sint64s(Data, N, Pos, Count, Acc) ->
    case (Pos =:= N) of
        true -> ok(lists:reverse(Acc));
        false -> case (Count >= 1048576) of
            true -> err("packed: exceeds maximum element count");
            false -> case proto_decode_sint64(Data, Pos) of
                _ -> err(e);
                _ -> unpack_sint64s(Data, N, al_cdr(p), al_wrap((Count + 1)), al_cons(al_car(p), Acc));
                _ -> nil
            end
        end
    end.

%% Decode a packed repeated sint64 payload into a list of i64 values.
% -spec proto_decode_packed_sint64(string()) -> result(list(integer()), string()).
proto_decode_packed_sint64(Data) ->
    case (al_len(Data) > 16777216) of
        true -> err("proto: length-delimited field exceeds 16 MiB bound");
        false -> unpack_sint64s(Data, al_len(Data), 0, 0, nil)
    end.

%% Encode a list of fixed32 values into packed 4-byte LE chunks, failing fast on bounds.
% local
% -spec pack_fixed32s(list(integer()), integer(), list(string())) -> result(string(), string()).
pack_fixed32s(Xs, Cnt, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> ok(bytes_concat(lists:reverse(Acc)));
        false -> case (Cnt >= 1048576) of
            true -> err("packed: exceeds maximum element count");
            false -> pack_fixed32s(al_cdr(Xs), al_wrap((Cnt + 1)), al_cons(proto_encode_fixed32(al_car(Xs)), Acc))
        end
    end.

%% Encode a packed repeated fixed32 field with field number num (always validating num).
% -spec proto_encode_packed_fixed32(integer(), list(integer())) -> result(string(), string()).
proto_encode_packed_fixed32(Num, Xs) ->
    case proto_encode_tag(Num, 2) of
        _ -> err(e);
        _ -> case (Xs =:= nil orelse Xs =:= []) of
            true -> ok("");
            false ->
                case pack_fixed32s(Xs, 0, nil) of
                    _ -> err(e);
                    _ -> ok((tag ++ encode_varint_pos(al_len(payload)) ++ payload));
                    _ -> nil
                end
        end;
        _ -> nil
    end.

%% Decode packed repeated fixed32 values from a length-delimited byte slice.
% local
% -spec unpack_fixed32s(string(), integer(), integer(), integer(), list(integer())) -> result(list(integer()), string()).
unpack_fixed32s(Data, N, Pos, Count, Acc) ->
    case (Pos =:= N) of
        true -> ok(lists:reverse(Acc));
        false -> case (Count >= 1048576) of
            true -> err("packed: exceeds maximum element count");
            false -> case proto_decode_fixed32(Data, Pos) of
                _ -> err(e);
                _ -> unpack_fixed32s(Data, N, al_cdr(p), al_wrap((Count + 1)), al_cons(al_car(p), Acc));
                _ -> nil
            end
        end
    end.

%% Decode a packed repeated fixed32 payload into a list of unsigned 32-bit i64 values.
% -spec proto_decode_packed_fixed32(string()) -> result(list(integer()), string()).
proto_decode_packed_fixed32(Data) ->
    case (al_len(Data) > 16777216) of
        true -> err("proto: length-delimited field exceeds 16 MiB bound");
        false -> case (not (al_mod(al_len(Data), 4) =:= 0)) of
            true -> err("packed fixed32: byte length is not a multiple of 4");
            false -> unpack_fixed32s(Data, al_len(Data), 0, 0, nil)
        end
    end.

%% Encode a list of fixed64 values into packed 8-byte LE chunks, failing fast on bounds.
% local
% -spec pack_fixed64s(list(integer()), integer(), list(string())) -> result(string(), string()).
pack_fixed64s(Xs, Cnt, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> ok(bytes_concat(lists:reverse(Acc)));
        false -> case (Cnt >= 1048576) of
            true -> err("packed: exceeds maximum element count");
            false -> pack_fixed64s(al_cdr(Xs), al_wrap((Cnt + 1)), al_cons(proto_encode_fixed64(al_car(Xs)), Acc))
        end
    end.

%% Encode a packed repeated fixed64 field with field number num (always validating num).
% -spec proto_encode_packed_fixed64(integer(), list(integer())) -> result(string(), string()).
proto_encode_packed_fixed64(Num, Xs) ->
    case proto_encode_tag(Num, 2) of
        _ -> err(e);
        _ -> case (Xs =:= nil orelse Xs =:= []) of
            true -> ok("");
            false ->
                case pack_fixed64s(Xs, 0, nil) of
                    _ -> err(e);
                    _ -> ok((tag ++ encode_varint_pos(al_len(payload)) ++ payload));
                    _ -> nil
                end
        end;
        _ -> nil
    end.

%% Decode packed repeated fixed64 values from a length-delimited byte slice.
% local
% -spec unpack_fixed64s(string(), integer(), integer(), integer(), list(integer())) -> result(list(integer()), string()).
unpack_fixed64s(Data, N, Pos, Count, Acc) ->
    case (Pos =:= N) of
        true -> ok(lists:reverse(Acc));
        false -> case (Count >= 1048576) of
            true -> err("packed: exceeds maximum element count");
            false -> case proto_decode_fixed64(Data, Pos) of
                _ -> err(e);
                _ -> unpack_fixed64s(Data, N, al_cdr(p), al_wrap((Count + 1)), al_cons(al_car(p), Acc));
                _ -> nil
            end
        end
    end.

%% Decode a packed repeated fixed64 payload into a list of i64 values.
% -spec proto_decode_packed_fixed64(string()) -> result(list(integer()), string()).
proto_decode_packed_fixed64(Data) ->
    case (al_len(Data) > 16777216) of
        true -> err("proto: length-delimited field exceeds 16 MiB bound");
        false -> case (not (al_mod(al_len(Data), 8) =:= 0)) of
            true -> err("packed fixed64: byte length is not a multiple of 8");
            false -> unpack_fixed64s(Data, al_len(Data), 0, 0, nil)
        end
    end.

%% Skip a single field value starting at pos given its decoded wire-type, returning next offset.
%% Rejects negative or out-of-range offsets for every wire type before any arithmetic.
% -spec proto_skip_field(string(), integer(), integer()) -> result(integer(), string()).
proto_skip_field(Buf, Pos, WireType) ->
    N = al_len(Buf),
    case ((Pos < 0) orelse (Pos > N)) of
        true -> err("skip: offset out of range");
        false -> case (WireType =:= 0) of
            true -> case proto_decode_varint_u64(Buf, Pos) of
                _ -> err(e);
                _ -> ok(al_cdr(p));
                _ -> nil
            end;
            false -> case (WireType =:= 1) of
                true -> case al_truthy(span_ok(Pos, 8, N)) of
                    true -> ok(al_wrap((Pos + 8)));
                    false -> err("skip: truncated fixed64")
                end;
                false -> case (WireType =:= 2) of
                    true -> case proto_decode_varint_u64(Buf, Pos) of
                        _ -> err(e);
                        _ -> U = al_car(p),
                        Start = al_cdr(p),
                        case ((not (protou64_hi(U) =:= 0)) orelse (protou64_lo(U) > 16777216)) of
                            true -> err("skip: length-delimited size exceeds 16 MiB bound");
                            false ->
                                End = al_wrap((Start + protou64_lo(U))),
                                case (End > N) of
                                    true -> err("skip: truncated length-delimited field");
                                    false -> ok(End)
                                end
                        end;
                        _ -> nil
                    end;
                    false -> case (WireType =:= 5) of
                        true -> case al_truthy(span_ok(Pos, 4, N)) of
                            true -> ok(al_wrap((Pos + 4)));
                            false -> err("skip: truncated fixed32")
                        end;
                        false -> err("skip: unsupported wire type")
                    end
                end
            end
        end
    end.

%% Decode one field value given validated field number and wire type and tail-continue msg loop.
% local
% -spec decode_field_and_continue(string(), integer(), integer(), integer(), integer(), integer(), list(protofield())) -> result(list(protofield()), string()).
decode_field_and_continue(Buf, N, Pos, Fnum, Wtype, Count, Acc) ->
    case (Wtype =:= 0) of
        true -> case (Pos >= N) of
            true -> err("varint: truncated input");
            false ->
                B0 = al_at(Buf, Pos),
                case (B0 < 128) of
                    true ->
                        decode_msg_loop(
                            Buf,
                            N,
                            al_wrap((Pos + 1)),
                            al_wrap((Count + 1)),
                            al_cons(make_protofield(Fnum, 0, {pbvarint, make_protou64(0, B0)}), Acc)
                        );
                    false ->
                        P1 = al_wrap((Pos + 1)),
                        case (P1 >= N) of
                            true -> err("varint: truncated input");
                            false ->
                                B1 = al_at(Buf, P1),
                                case (B1 < 128) of
                                    true ->
                                        decode_msg_loop(
                                            Buf,
                                            N,
                                            al_wrap((Pos + 2)),
                                            al_wrap((Count + 1)),
                                            al_cons(make_protofield(Fnum, 0, {pbvarint, make_protou64(0, ((B0 band 127) bor al_wrap((B1 bsl 7))))}), Acc)
                                        );
                                    false ->
                                        case proto_decode_varint_u64(Buf, Pos) of
                                            _ -> err(e);
                                            _ -> decode_msg_loop(
                                                Buf,
                                                N,
                                                al_cdr(p),
                                                al_wrap((Count + 1)),
                                                al_cons(make_protofield(Fnum, 0, {pbvarint, al_car(p)}), Acc)
                                            );
                                            _ -> nil
                                        end
                                end
                        end
                end
        end;
        false -> case (Wtype =:= 1) of
            true -> case (not al_truthy(span_ok(Pos, 8, N))) of
                true -> err("fixed64: truncated input");
                false ->
                    Lo = bytes_u32_at(Buf, Pos),
                    Hi = bytes_u32_at(Buf, al_wrap((Pos + 4))),
                    decode_msg_loop(
                        Buf,
                        N,
                        al_wrap((Pos + 8)),
                        al_wrap((Count + 1)),
                        al_cons(make_protofield(Fnum, 1, {pbfixed64, make_protou64(Hi, Lo)}), Acc)
                    )
            end;
            false -> case (Wtype =:= 2) of
                true -> case (Pos >= N) of
                    true -> err("varint: truncated input");
                    false ->
                        B0_1 = al_at(Buf, Pos),
                        case (B0_1 < 128) of
                            true ->
                                Start = al_wrap((Pos + 1)),
                                End = al_wrap((Start + B0_1)),
                                case (End > N) of
                                    true -> err("proto: truncated length-delimited field");
                                    false ->
                                        decode_msg_loop(
                                            Buf,
                                            N,
                                            End,
                                            al_wrap((Count + 1)),
                                            al_cons(make_protofield(Fnum, 2, {pbbytes, al_sub(Buf, Start, End)}), Acc)
                                        )
                                end;
                            false ->
                                case proto_decode_varint_u64(Buf, Pos) of
                                    _ -> err(e);
                                    _ -> U = al_car(p),
                                    Start_1 = al_cdr(p),
                                    case ((not (protou64_hi(U) =:= 0)) orelse (protou64_lo(U) > 16777216)) of
                                        true -> err("proto: length-delimited field exceeds 16 MiB bound");
                                        false ->
                                            End_1 = al_wrap((Start_1 + protou64_lo(U))),
                                            case (End_1 > N) of
                                                true -> err("proto: truncated length-delimited field");
                                                false ->
                                                    decode_msg_loop(
                                                        Buf,
                                                        N,
                                                        End_1,
                                                        al_wrap((Count + 1)),
                                                        al_cons(make_protofield(Fnum, 2, {pbbytes, al_sub(Buf, Start_1, End_1)}), Acc)
                                                    )
                                            end
                                    end;
                                    _ -> nil
                                end
                        end
                end;
                false -> case (Wtype =:= 5) of
                    true -> case (not al_truthy(span_ok(Pos, 4, N))) of
                        true -> err("fixed32: truncated input");
                        false ->
                            decode_msg_loop(
                                Buf,
                                N,
                                al_wrap((Pos + 4)),
                                al_wrap((Count + 1)),
                                al_cons(make_protofield(Fnum, 5, {pbfixed32, bytes_u32_at(Buf, Pos)}), Acc)
                            )
                    end;
                    false -> err("proto: unsupported wire type")
                end
            end
        end
    end.

%% Iteratively decode all fields in a Protobuf message buffer up to PB-MAX-FIELDS, fast-pathing
%% single-byte tags (field numbers 1..15) with zero intermediate tag/Result allocations.
% local
% -spec decode_msg_loop(string(), integer(), integer(), integer(), list(protofield())) -> result(list(protofield()), string()).
decode_msg_loop(Buf, N, Pos, Count, Acc) ->
    case (Pos =:= N) of
        true -> ok(lists:reverse(Acc));
        false -> case (Count >= 1048576) of
            true -> err("proto: exceeds maximum field count");
            false -> Tb = al_at(Buf, Pos),
            case (Tb < 128) of
                true ->
                    Fnum = (Tb bsr 3),
                    Wtype = (Tb band 7),
                    case (Fnum < 1) of
                        true -> err("tag: field number out of valid range 1..536870911");
                        false -> case ((Wtype =:= 3) orelse (Wtype =:= 4)) of
                            true -> err("tag: deprecated group wire types 3 and 4 are unsupported");
                            false -> case ((not (Wtype =:= 0)) andalso
                                (not (Wtype =:= 1)) andalso
                                (not (Wtype =:= 2)) andalso
                                (not (Wtype =:= 5))) of
                                true -> err("tag: invalid wire type");
                                false -> decode_field_and_continue(Buf, N, al_wrap((Pos + 1)), Fnum, Wtype, Count, Acc)
                            end
                        end
                    end;
                false ->
                    case proto_decode_tag(Buf, Pos) of
                        _ -> err(e);
                        _ -> decode_field_and_continue(Buf, N, al_cdr(tp), al_car(al_car(tp)), al_cdr(al_car(tp)), Count, Acc);
                        _ -> nil
                    end
            end
        end
    end.

%% Decode an embedded Protobuf submessage while enforcing the maximum recursion depth.
% -spec proto_decode_submessage(string(), integer()) -> result(list(protofield()), string()).
proto_decode_submessage(Buf, Depth) ->
    case (Depth < 0) of
        true -> err("proto: negative recursion depth");
        false -> case (Depth > 64) of
            true -> err("proto: exceeds maximum nesting depth (64)");
            false -> case (al_len(Buf) > 16777216) of
                true -> err("proto: message exceeds 16 MiB bound");
                false -> decode_msg_loop(Buf, al_len(Buf), 0, 0, nil)
            end
        end
    end.

%% Decode a top-level Protobuf binary message into an ordered list of ProtoField records.
% -spec proto_decode_message(string()) -> result(list(protofield()), string()).
proto_decode_message(Buf) ->
    proto_decode_submessage(Buf, 0).

%% Return the last field matching field number num (Proto3 singular last-wins semantics), or nil.
% local
% -spec find_field_loop(list(protofield()), integer(), protofield() | nil) -> protofield() | nil.
find_field_loop(Fields, Num, Found) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Found;
        false ->
            F = al_car(Fields),
            find_field_loop(
                al_cdr(Fields),
                Num,
                case (protofield_num(F) =:= Num) of
                    true -> F;
                    false -> Found
                end
            )
    end.

%% Find the last ProtoField with field number num, or nil if absent.
% -spec proto_find_field(list(protofield()), integer()) -> protofield() | nil.
proto_find_field(Fields, Num) ->
    find_field_loop(Fields, Num, nil).

%% Collect all ProtoFields matching field number num in wire order.
% local
% -spec find_all_loop(list(protofield()), integer(), list(protofield())) -> list(protofield()).
find_all_loop(Fields, Num, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fields),
            find_all_loop(
                al_cdr(Fields),
                Num,
                case (protofield_num(F) =:= Num) of
                    true -> al_cons(F, Acc);
                    false -> Acc
                end
            )
    end.

%% Return all ProtoFields with field number num in wire order.
% -spec proto_find_all_fields(list(protofield()), integer()) -> list(protofield()).
proto_find_all_fields(Fields, Num) ->
    find_all_loop(Fields, Num, nil).

%% Encode a gRPC 5-byte length-prefixed frame: compressed(1) + big-endian len(4) + payload.
% -spec grpc_encode_frame(boolean(), string()) -> result(string(), string()).
grpc_encode_frame(Compressed, Payload) ->
    N = al_len(Payload),
    case (N > 16777216) of
        true -> err("grpc: payload exceeds 16 MiB bound");
        false ->
            ok(
                (bytes_byte(
                    case al_truthy(Compressed) of
                        true -> 1;
                        false -> 0
                    end
                ) ++ encode_u32_be(N) ++ Payload)
            )
    end.

%% Decode one gRPC 5-byte frame starting at pos, returning (Ok (cons GrpcFrame next-pos)).
% -spec grpc_decode_frame_at(string(), integer()) -> result({grpcframe(), integer()}, string()).
grpc_decode_frame_at(Buf, Pos) ->
    N = al_len(Buf),
    case (Pos < 0) of
        true -> err("grpc: negative offset");
        false -> case (not al_truthy(span_ok(Pos, 5, N))) of
            true -> err("incomplete: gRPC 5-byte header truncated");
            false -> Cflag = al_at(Buf, Pos),
            Plen = decode_u32_be(Buf, al_wrap((Pos + 1))),
            case ((not (Cflag =:= 0)) andalso (not (Cflag =:= 1))) of
                true -> err("grpc: invalid compressed flag (must be 0 or 1)");
                false -> case (Plen > 16777216) of
                    true -> err("grpc: frame length exceeds 16 MiB bound");
                    false -> case (Plen > al_wrap((N - al_wrap((Pos + 5))))) of
                        true -> err("incomplete: gRPC payload truncated");
                        false -> Start = al_wrap((Pos + 5)),
                        End = al_wrap((Start + Plen)),
                        ok(al_cons(make_grpcframe((Cflag =:= 1), al_sub(Buf, Start, End)), End))
                    end
                end
            end
        end
    end.

%% Decode a single complete gRPC frame from buf, failing if trailing bytes remain.
% -spec grpc_decode_frame(string()) -> result(grpcframe(), string()).
grpc_decode_frame(Buf) ->
    case grpc_decode_frame_at(Buf, 0) of
        _ -> err(e);
        _ -> case (not (al_cdr(p) =:= al_len(Buf))) of
            true -> err("grpc: trailing bytes after frame");
            false -> ok(al_car(p))
        end;
        _ -> nil
    end.

%% Decode a sequence of concatenated gRPC frames from a stream buffer.
% local
% -spec grpc_decode_stream_loop(string(), integer(), integer(), integer(), list(grpcframe())) -> result(list(grpcframe()), string()).
grpc_decode_stream_loop(Buf, N, Pos, Count, Acc) ->
    case (Pos =:= N) of
        true -> ok(lists:reverse(Acc));
        false -> case (Count >= 1048576) of
            true -> err("grpc: exceeds maximum frame count");
            false -> case grpc_decode_frame_at(Buf, Pos) of
                _ -> err(e);
                _ -> grpc_decode_stream_loop(Buf, N, al_cdr(p), al_wrap((Count + 1)), al_cons(al_car(p), Acc));
                _ -> nil
            end
        end
    end.

%% Decode all gRPC 5-byte length-prefixed frames from buf, failing closed on any truncation.
% -spec grpc_decode_stream(string()) -> result(list(grpcframe()), string()).
grpc_decode_stream(Buf) ->
    grpc_decode_stream_loop(Buf, al_len(Buf), 0, 0, nil).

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

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

