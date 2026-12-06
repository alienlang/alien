% [Alien pure view (erlang) | 197 fns, 16 structs | 54 effectful]
% effects: spawn=6
-module(acr_quic).
-export([quic_hex/1, quic_unhex/1, quic_vlq_len/1, quic_vlq_encode/1, quic_vlq_decode/2, quic_vlq_decode_min/2, quic_pn_encode_len/2, quic_pn_decode/3, quic_encode_frame/1, quic_encode_frames/1, quic_decode_frames/1, quic_derive_keys/1, quic_derive_aes128_keys/1, quic_derive_keys_for/2, quic_initial_secrets/1, quic_protect_short/5, quic_protect_long/8, quic_parse_header/2, quic_unprotect/4, quic_new_identity/0, quic_server_config/2, quic_client_config/2, quic_config_with_drop/2, quic_config_with_windows/3, quic_pn_window_add/3, quic_pn_window_dup/3, quic_debug_frames/4, quic_debug_dgrams/4, quic_debug_acks/6, quic_debug_mig/3, quic_listen_cipher/4, quic_listen_no_mig/3, quic_listen/3, quic_listener_port/1, quic_accept_async/3, quic_accept/2, quic_listener_conns/1, quic_listener_close/1, quic_connect_cipher/5, quic_connect/4, quic_migrate/1, quic_open_stream/2, quic_stream_send/4, quic_stream_recv/3, quic_stream_reset/3, quic_accept_stream_async/3, quic_accept_stream/2, quic_close/3, quic_stats/1]).

%% Packet protection material for one direction of one packet number space ("" key = absent).
-record(qkeys, {key, iv, hp}).

%% Parsed but still protected packet header; pnoff and end are offsets into the packet bytes.
-record(qhdr, {long, ptype, dcid, scid, token, pnoff, end_}).

%% Successfully authenticated packet: full packet number, plaintext payload, unmasked first byte.
-record(qpacket, {pn, payload, first}).

%% Endpoint configuration: Ed25519 seed (server), server public key (server) or pinned key (client,
%% "" accepts any key that proves possession), ALPN, simulated loss (drop every Nth outbound 1-RTT
%% ack-eliciting packet, 0 = off), idle timeout, flow control windows and the peer stream limit.
-record(quicconfig, {seed, pub, alpn, drop_every, idle_ms, max_data, max_stream_data, max_streams}).

%% Server Ed25519 identity: 32-byte private seed and raw public key.
-record(quicidentity, {seed, pub}).

%% Snapshot of connection state: state 0 handshake, 1 established, 2 closing, 3 draining/closed;
%% close codes are -1 until a CONNECTION_CLOSE is received (peer) or sent (local).
-record(quicstats, {state, cwnd, ssthresh, bif, sent, recv, lost, retx, dropped, srtt_us, peer_code, local_code, streams, dcid}).

%% Handle to a QUIC connection actor.
-record(quicconn, {pid, client}).

%% Handle to a QUIC listener (endpoint actor, bound port and UDP socket handle).
-record(quiclistener, {pid, port, fd}).

%% One packet number space: numbering, received ranges and replay floor, sent packets, queued frames, CRYPTO
%% stream state (reassembly chunks, contiguous offset, unparsed handshake bytes) and keys.
-record(qspace, {next_pn, largest_rx, rx_ranges, rx_floor, ack_pending, largest_acked, sent, pending, crypto_tx, crypto_rx, crypto_rx_off, crypto_buf, tx, rx}).

%% A blocked API call waiting for data, a peer stream or handshake completion.
-record(qpend, {reply, tag, sid, deadline}).

%% Complete connection actor state; born, rx-bytes, tx-bytes and validated drive the server
%% handshake timeout and the RFC 9000 Section 8.1 anti-amplification limit, and path-resps counts
%% queued PATH_RESPONSE frames so a PATH_CHALLENGE flood cannot grow the send queue.
-record(qconn, {client, fd, ip, port, dcid, scid, odcid, cfg, state, sp0, sp1, sp2, streams, sendq, new_streams, flow, cc, cnt, hs, reads, accepts, readys, endpoint, early, last_rx, err_code, err_reason, peer_code, local_code, close_req, close_code, close_reason, close_dgram, close_resends, close_due, linger, discard, announced, born, rx_bytes, tx_bytes, validated, path_resps, path, cids, rd}).

%% Result of a read attempt: status 0 nothing yet, 1 data/FIN delivered, 2 error.
-record(rdres, {c, status, data, fin}).

%% Listener state: socket, routing table DCID -> connection, monitored live server connection actors,
%% accept queue, waiters, optional TLS 1.3 cipher preference and disable_active_migration flag.
-record(qep, {fd, port, cfg, conns, live, ready, waiters, stopping, kills, cipher_pref, no_mig}).

%% QUIC frames; FAck ranges are descending (largest . smallest) pairs, FBlocked kind is the
%% wire type 0x14..0x17 (DATA_BLOCKED, STREAM_DATA_BLOCKED, STREAMS_BLOCKED bidi/uni).
%% -type qframe() :: {fpadding, integer()} | {fping} | {fack, integer(), list({integer(), integer()})} | {fresetstream, integer(), integer(), integer()} | {fstopsending, integer(), integer()} | {fcrypto, integer(), string()} | {fnewtoken, string()} | {fstream, integer(), integer(), string(), boolean()} | {fmaxdata, integer()} | {fmaxstreamdata, integer(), integer()} | {fmaxstreams, boolean(), integer()} | {fblocked, integer(), integer(), integer()} | {fnewconnid, integer(), integer(), string(), string()} | {fretireconnid, integer()} | {fpathchallenge, string()} | {fpathresponse, string()} | {fconnclose, boolean(), integer(), integer(), string()} | {fhandshakedone}.

%% Mailbox protocol of the QUIC endpoint (listener) and connection actors.
%% -type qmsg() :: {qdgram, string(), string(), integer()} | {qdgrams, list({string(), {string(), list(integer())}})} | {qopen, pid(), integer(), boolean()} | {qsend, pid(), integer(), integer(), string(), boolean()} | {qrecv, pid(), integer(), integer(), integer()} | {qreset, pid(), integer(), integer(), integer()} | {qacceptstream, pid(), integer(), integer()} | {qwaitready, pid(), integer(), integer()} | {qclose, pid(), integer(), integer(), string()} | {qmigrate, pid(), integer()} | {qinfo, pid(), integer()} | {qconnup, pid()} | {qconndown, list(string())} | {qregcids, pid(), list(string())} | {qaccept, pid(), integer(), integer()} | {qstop, pid(), integer()}.

%% Replies to API callers, correlated by the caller's tag. QRData: ok nil means error/reset/closed,
%% ok t with empty data and fin nil means the receive timed out.
%% -type qreply() :: {qrbool, integer(), boolean()} | {qrint, integer(), integer()} | {qrdata, integer(), string(), boolean(), boolean()} | {qrconn, integer(), pid() | nil} | {qrinfo, integer(), quicstats()}.

% module acr_quic

%% Lowercase hex encoding of a byte string, used by tests and diagnostics.
% -spec quic_hex(string()) -> string().
quic_hex(S) ->
    hex_loop(S, al_wrap((al_len(S) - 1)), nil).

%% Decode a hex string to bytes, or nil for odd length or invalid digits.
% -spec quic_unhex(string()) -> string() | nil.
quic_unhex(S) ->
    unhex(S).

%% Minimal encoded size of v in bytes (1, 2, 4 or 8).
% -spec quic_vlq_len(integer()) -> integer().
quic_vlq_len(V) ->
    vlq_len(V).

%% Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling.
% -spec quic_vlq_encode(integer()) -> string() | nil.
quic_vlq_encode(V) ->
    vlq_encode(V).

%% Decode a varint at off as (value . next-offset), or nil when truncated or overflowing.
% -spec quic_vlq_decode(string(), integer()) -> {integer(), integer()} | nil.
quic_vlq_decode(S, Off) ->
    vlq_decode(S, Off).

%% Like quic-vlq-decode but also rejects non-minimal encodings (required for frame types).
% -spec quic_vlq_decode_min(string(), integer()) -> {integer(), integer()} | nil.
quic_vlq_decode_min(S, Off) ->
    vlq_decode_min(S, Off).

%% Bytes needed to encode pn so the peer can recover it given our largest acknowledged packet.
% -spec quic_pn_encode_len(integer(), integer()) -> integer().
quic_pn_encode_len(Pn, LargestAcked) ->
    pn_encode_len(Pn, LargestAcked).

%% Recover a full packet number from its truncated nbits encoding (RFC 9000 Appendix A.3).
% -spec quic_pn_decode(integer(), integer(), integer()) -> integer().
quic_pn_decode(Largest, Truncated, Nbits) ->
    pn_decode(Largest, Truncated, Nbits).

%% Wire encoding of one frame; STREAM frames always carry an explicit length.
% -spec quic_encode_frame(qframe()) -> string().
quic_encode_frame(F) ->
    case F of
        {fpadding, N} -> zeros(N);
        {fping} -> b1(1);
        {fack, Delay, Rs} -> enc_ack(Delay, Rs);
        {fresetstream, Sid, Code, Fin} -> (b1(4) ++ vlq(Sid) ++ vlq(Code) ++ vlq(Fin));
        {fstopsending, Sid_1, Code_1} -> (b1(5) ++ vlq(Sid_1) ++ vlq(Code_1));
        {fcrypto, Off, D} -> (b1(6) ++ vlq(Off) ++ vlq(al_len(D)) ++ D);
        {fnewtoken, Tk} -> (b1(7) ++ vlq(al_len(Tk)) ++ Tk);
        {fstream, Sid_2, Off_1, D_1, Fin_1} -> (b1(
    (10 bor (case (Off_1 > 0) of
        true -> 4;
        false -> 0
    end bor case al_truthy(Fin_1) of
        true -> 1;
        false -> 0
    end))
) ++ vlq(Sid_2) ++ case (Off_1 > 0) of
    true -> vlq(Off_1);
    false -> ""
end ++ vlq(al_len(D_1)) ++ D_1);
        {fmaxdata, N_1} -> (b1(16) ++ vlq(N_1));
        {fmaxstreamdata, Sid_3, N_2} -> (b1(17) ++ vlq(Sid_3) ++ vlq(N_2));
        {fmaxstreams, Bidi, N_3} -> (b1(
    case al_truthy(Bidi) of
        true -> 18;
        false -> 19
    end
) ++ vlq(N_3));
        {fblocked, Kind, Sid_4, N_4} -> case (Kind =:= 21) of
            true -> (b1(21) ++ vlq(Sid_4) ++ vlq(N_4));
            false -> (b1(Kind) ++ vlq(N_4))
        end;
        {fnewconnid, Seq, Ret, Cid, Tok} -> (b1(24) ++ vlq(Seq) ++ vlq(Ret) ++ b1(al_len(Cid)) ++ Cid ++ Tok);
        {fretireconnid, Seq_1} -> (b1(25) ++ vlq(Seq_1));
        {fpathchallenge, D_2} -> (b1(26) ++ D_2);
        {fpathresponse, D_3} -> (b1(27) ++ D_3);
        {fconnclose, App, Code_2, Ft, Reason} -> case al_truthy(App) of
            true -> (b1(29) ++ vlq(Code_2) ++ vlq(al_len(Reason)) ++ Reason);
            false -> (b1(28) ++ vlq(Code_2) ++ vlq(Ft) ++ vlq(al_len(Reason)) ++ Reason)
        end;
        {fhandshakedone} -> b1(30);
        _ -> nil
    end.

%% Encode frames into chunks, preserving order.
% local
% -spec enc_frames_loop(list(qframe()), list(string())) -> string().
enc_frames_loop(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> enc_frames_loop(al_cdr(Fs), al_cons(quic_encode_frame(al_car(Fs)), Acc))
    end.

%% Concatenated wire encoding of a frame list (a packet payload).
% -spec quic_encode_frames(list(qframe())) -> string().
quic_encode_frames(Fs) ->
    enc_frames_loop(Fs, nil).

%% Decode an ACK frame body (ECN counts are parsed and discarded for type 0x03).
% local
% -spec dec_ack(string(), integer(), integer(), boolean()) -> {qframe(), integer()} | nil.
dec_ack(S, P, End, Ecn) ->
    R = dec_ack_raw(S, P, End, Ecn),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false -> al_cons({fack, al_car(al_car(R)), al_cdr(al_car(R))}, al_cdr(R))
    end.

%% Decode a STREAM frame body using the OFF/LEN/FIN bits of its type byte.
% local
% -spec dec_stream(string(), integer(), integer(), integer()) -> {qframe(), integer()} | nil.
dec_stream(S, P, End, Ft) ->
    R = dec_stream_raw(S, P, End, Ft),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false ->
            Meta = al_car(al_car(R)),
            Body = al_cdr(al_car(R)),
            al_cons({fstream, al_car(Meta), al_cdr(Meta), al_car(Body), al_cdr(Body)}, al_cdr(R))
    end.

%% Decode a CONNECTION_CLOSE body (transport 0x1c carries the offending frame type).
% local
% -spec dec_close(string(), integer(), integer(), boolean()) -> {qframe(), integer()} | nil.
dec_close(S, P, End, App) ->
    R = dec_close_raw(S, P, End, App),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false ->
            Meta = al_car(al_car(R)),
            al_cons({fconnclose, App, al_car(Meta), al_cdr(Meta), al_cdr(al_car(R))}, al_cdr(R))
    end.

%% Decode a frame whose body is n varints, building it with mk.
% local
% -spec dec_ints(string(), integer(), integer(), integer(), fun((list(integer())) -> qframe())) -> {qframe(), integer()} | nil.
dec_ints(S, P, End, N, Mk) ->
    R = vlqs(S, P, End, N, nil),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false -> al_cons(Mk(al_car(R)), al_cdr(R))
    end.

%% Decode the body of a non-PADDING frame of wire type ft starting at p.
% local
% -spec dec_frame(string(), integer(), integer(), integer()) -> {qframe(), integer()} | nil.
dec_frame(S, P, End, Ft) ->
    case (Ft =:= 1) of
        true -> al_cons({fping}, P);
        false -> case ((Ft =:= 2) orelse (Ft =:= 3)) of
            true -> dec_ack(S, P, End, (Ft =:= 3));
            false -> case (Ft =:= 4) of
                true -> dec_ints(S, P, End, 3, fun(V) -> {fresetstream, al_nth(0, V), al_nth(1, V), al_nth(2, V)} end);
                false -> case (Ft =:= 5) of
                    true -> dec_ints(S, P, End, 2, fun(V_1) -> {fstopsending, al_nth(0, V_1), al_nth(1, V_1)} end);
                    false -> case (Ft =:= 6) of
                        true -> case (not al_truthy(vlq_ok(S, P, End))) of
                            true -> nil;
                            false ->
                                Rs = dec_lenbytes(S, al_wrap((P + vlq_size_at(S, P))), End),
                                case ((Rs =:= nil orelse Rs =:= []) orelse
                                    (vlq_at(S, P) > al_wrap((vlq_ceiling() - al_len(al_car(Rs)))))) of
                                    true -> nil;
                                    false -> al_cons({fcrypto, vlq_at(S, P), al_car(Rs)}, al_cdr(Rs))
                                end
                        end;
                        false -> case (Ft =:= 7) of
                            true -> Rs_1 = dec_lenbytes(S, P, End),
                            case ((Rs_1 =:= nil orelse Rs_1 =:= []) orelse (al_len(al_car(Rs_1)) =:= 0)) of
                                true -> nil;
                                false -> al_cons({fnewtoken, al_car(Rs_1)}, al_cdr(Rs_1))
                            end;
                            false -> case ((Ft >= 8) andalso (Ft =< 15)) of
                                true -> dec_stream(S, P, End, Ft);
                                false -> case (Ft =:= 16) of
                                    true -> dec_ints(S, P, End, 1, fun(V_2) -> {fmaxdata, al_nth(0, V_2)} end);
                                    false -> case (Ft =:= 17) of
                                        true -> dec_ints(S, P, End, 2, fun(V_3) -> {fmaxstreamdata, al_nth(0, V_3), al_nth(1, V_3)} end);
                                        false -> case ((Ft =:= 18) orelse (Ft =:= 19)) of
                                            true -> R = stream_count_at(S, P, End),
                                            case (R =:= nil orelse R =:= []) of
                                                true -> nil;
                                                false -> al_cons({fmaxstreams, (Ft =:= 18), al_car(R)}, al_cdr(R))
                                            end;
                                            false -> case (Ft =:= 21) of
                                                true -> dec_ints(S, P, End, 2, fun(V_4) -> {fblocked, 21, al_nth(0, V_4), al_nth(1, V_4)} end);
                                                false -> case (Ft =:= 20) of
                                                    true -> dec_ints(S, P, End, 1, fun(V_5) -> {fblocked, 20, 0, al_nth(0, V_5)} end);
                                                    false -> case ((Ft =:= 22) orelse (Ft =:= 23)) of
                                                        true -> R_1 = stream_count_at(S, P, End),
                                                        case (R_1 =:= nil orelse R_1 =:= []) of
                                                            true -> nil;
                                                            false -> al_cons({fblocked, Ft, 0, al_car(R_1)}, al_cdr(R_1))
                                                        end;
                                                        false -> case (Ft =:= 24) of
                                                            true -> R_2 = dec_new_cid_raw(S, P, End),
                                                            case (R_2 =:= nil orelse R_2 =:= []) of
                                                                true -> nil;
                                                                false -> al_cons({fnewconnid, al_car(al_car(R_2)), al_cdr(al_car(R_2)), al_car(al_car(al_cdr(R_2))), al_cdr(al_car(al_cdr(R_2)))}, al_cdr(al_cdr(R_2)))
                                                            end;
                                                            false -> case (Ft =:= 25) of
                                                                true -> case (not al_truthy(vlq_ok(S, P, End))) of
                                                                    true -> nil;
                                                                    false -> al_cons({fretireconnid, vlq_at(S, P)}, al_wrap((P + vlq_size_at(S, P))))
                                                                end;
                                                                false -> case ((Ft =:= 26) orelse (Ft =:= 27)) of
                                                                    true -> case (al_wrap((P + 8)) > End) of
                                                                        true -> nil;
                                                                        false ->
                                                                            al_cons(case (Ft =:= 26) of
    true -> {fpathchallenge, al_sub(S, P, al_wrap((P + 8)))};
    false -> {fpathresponse, al_sub(S, P, al_wrap((P + 8)))}
end, al_wrap((P + 8)))
                                                                    end;
                                                                    false -> case ((Ft =:= 28) orelse (Ft =:= 29)) of
                                                                        true -> dec_close(S, P, End, (Ft =:= 29));
                                                                        false -> case (Ft =:= 30) of
                                                                            true -> al_cons({fhandshakedone}, P);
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
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Decode frames until end; frame types must be minimally encoded and fully present.
% local
% -spec dec_frames_loop(string(), integer(), integer(), list(qframe())) -> list(qframe()) | nil.
dec_frames_loop(S, Off, End, Acc) ->
    case (Off >= End) of
        true -> lists:reverse(Acc);
        false -> case (not al_truthy(vlq_ok(S, Off, End))) of
            true -> nil;
            false -> Ft = vlq_at(S, Off),
            Sz = vlq_size_at(S, Off),
            case (not (Sz =:= quic_vlq_len(Ft))) of
                true -> nil;
                false -> case (Ft =:= 0) of
                    true -> Stop = zero_run(S, Off, End),
                    dec_frames_loop(S, Stop, End, al_cons({fpadding, al_wrap((Stop - Off))}, Acc));
                    false -> R = dec_frame(S, al_wrap((Off + Sz)), End, Ft),
                    case (R =:= nil orelse R =:= []) of
                        true -> nil;
                        false -> dec_frames_loop(S, al_cdr(R), End, al_cons(al_car(R), Acc))
                    end
                end
            end
        end
    end.

%% Decode a packet payload into frames, or nil when empty or malformed (FRAME_ENCODING_ERROR).
% -spec quic_decode_frames(string()) -> list(qframe()) | nil.
quic_decode_frames(Payload) ->
    case (al_len(Payload) =:= 0) of
        true -> nil;
        false -> dec_frames_loop(Payload, 0, al_len(Payload), nil)
    end.

%% True when a frame obliges the peer to acknowledge its packet.
% local
% -spec frame_eliciting(qframe()) -> boolean().
frame_eliciting(F) ->
    case F of
        {fpadding, _} -> nil;
        {fack, _, _} -> nil;
        {fconnclose, _, _, _, _} -> nil;
        _ -> true
    end.

%% True when any frame in fs is ack-eliciting.
% local
% -spec frames_eliciting(list(qframe())) -> boolean().
frames_eliciting(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false -> case al_truthy(frame_eliciting(al_car(Fs))) of
            true -> true;
            false -> frames_eliciting(al_cdr(Fs))
        end
    end.

make_qkeys(Key, Iv, Hp) -> #qkeys{key = Key, iv = Iv, hp = Hp}.
qkeys_p(X) -> is_record(X, qkeys).
qkeys_key(#qkeys{key = Val}) -> Val.
qkeys_with_key(Rec, Val) -> Rec#qkeys{key = Val}.
qkeys_iv(#qkeys{iv = Val}) -> Val.
qkeys_with_iv(Rec, Val) -> Rec#qkeys{iv = Val}.
qkeys_hp(#qkeys{hp = Val}) -> Val.
qkeys_with_hp(Rec, Val) -> Rec#qkeys{hp = Val}.

make_qhdr(Long, Ptype, Dcid, Scid, Token, Pnoff, End) -> #qhdr{long = Long, ptype = Ptype, dcid = Dcid, scid = Scid, token = Token, pnoff = Pnoff, end_ = End}.
qhdr_p(X) -> is_record(X, qhdr).
qhdr_long(#qhdr{long = Val}) -> Val.
qhdr_with_long(Rec, Val) -> Rec#qhdr{long = Val}.
qhdr_ptype(#qhdr{ptype = Val}) -> Val.
qhdr_with_ptype(Rec, Val) -> Rec#qhdr{ptype = Val}.
qhdr_dcid(#qhdr{dcid = Val}) -> Val.
qhdr_with_dcid(Rec, Val) -> Rec#qhdr{dcid = Val}.
qhdr_scid(#qhdr{scid = Val}) -> Val.
qhdr_with_scid(Rec, Val) -> Rec#qhdr{scid = Val}.
qhdr_token(#qhdr{token = Val}) -> Val.
qhdr_with_token(Rec, Val) -> Rec#qhdr{token = Val}.
qhdr_pnoff(#qhdr{pnoff = Val}) -> Val.
qhdr_with_pnoff(Rec, Val) -> Rec#qhdr{pnoff = Val}.
qhdr_end(#qhdr{end_ = Val}) -> Val.
qhdr_with_end(Rec, Val) -> Rec#qhdr{end_ = Val}.

make_qpacket(Pn, Payload, First) -> #qpacket{pn = Pn, payload = Payload, first = First}.
qpacket_p(X) -> is_record(X, qpacket).
qpacket_pn(#qpacket{pn = Val}) -> Val.
qpacket_with_pn(Rec, Val) -> Rec#qpacket{pn = Val}.
qpacket_payload(#qpacket{payload = Val}) -> Val.
qpacket_with_payload(Rec, Val) -> Rec#qpacket{payload = Val}.
qpacket_first(#qpacket{first = Val}) -> Val.
qpacket_with_first(Rec, Val) -> Rec#qpacket{first = Val}.

%% Absent key material for spaces whose keys are not yet derived or already discarded.
% local
% -spec no_keys() -> qkeys().
no_keys() ->
    make_qkeys("", "", "").

%% True when the keys can protect packets (16 B AES-128-GCM or 32 B ChaCha20-Poly1305).
% local
% -spec keys_ok(qkeys()) -> boolean().
keys_ok(K) ->
    ((al_len(qkeys_key(K)) =:= 16) orelse (al_len(qkeys_key(K)) =:= 32)).

%% Derive ChaCha20-Poly1305 packet keys from a traffic secret with the RFC 9001 labels.
% -spec quic_derive_keys(string()) -> qkeys().
quic_derive_keys(Secret) ->
    make_qkeys(
        acr_tls:hkdf_expand_label(Secret, "quic key", "", 32),
        acr_tls:hkdf_expand_label(Secret, "quic iv", "", 12),
        acr_tls:hkdf_expand_label(Secret, "quic hp", "", 32)
    ).

%% Derive RFC 9001 AES-128-GCM packet keys (16-byte key/hp, 12-byte iv) for Initial and TLS_AES_128_GCM_SHA256.
% -spec quic_derive_aes128_keys(string()) -> qkeys().
quic_derive_aes128_keys(Secret) ->
    make_qkeys(
        acr_tls:hkdf_expand_label(Secret, "quic key", "", 16),
        acr_tls:hkdf_expand_label(Secret, "quic iv", "", 12),
        acr_tls:hkdf_expand_label(Secret, "quic hp", "", 16)
    ).

%% Derive packet keys matching the negotiated TLS 1.3 cipher suite (0x1301 AES-128-GCM or 0x1303 ChaCha20).
% -spec quic_derive_keys_for(integer(), string()) -> qkeys().
quic_derive_keys_for(Cipher, Secret) ->
    case (Cipher =:= acr_quic_crypto:cipher_chacha20_poly1305()) of
        true -> quic_derive_keys(Secret);
        false -> quic_derive_aes128_keys(Secret)
    end.

%% RFC 9001 Section 5.2 Initial secrets (client . server) for the client's original DCID.
% -spec quic_initial_secrets(string()) -> {string(), string()}.
quic_initial_secrets(Odcid) ->
    Init = acr_tls:hkdf_extract(hexc("38762cf7f55934b34d179ae6a4c80cadccbb7f0a"), Odcid),
    al_cons(acr_tls:hkdf_expand_label(Init, "client in", "", 32), acr_tls:hkdf_expand_label(Init, "server in", "", 32)).

%% Build a protected 1-RTT short header packet (spin and key phase bits zero).
% -spec quic_protect_short(string(), integer(), integer(), string(), qkeys()) -> string().
quic_protect_short(Dcid, Pn, LargestAcked, Payload, K) ->
    acr_quic_crypto:protect_short_raw(
        Dcid,
        Pn,
        LargestAcked,
        Payload,
        qkeys_key(K),
        qkeys_iv(K),
        qkeys_hp(K)
    ).

%% Build a protected long header packet; ptype 0 is Initial (with token) and 2 is Handshake.
% -spec quic_protect_long(integer(), string(), string(), string(), integer(), integer(), string(), qkeys()) -> string().
quic_protect_long(Ptype, Dcid, Scid, Token, Pn, LargestAcked, Payload, K) ->
    acr_quic_crypto:protect_long_raw(
        Ptype,
        Dcid,
        Scid,
        Token,
        Pn,
        LargestAcked,
        Payload,
        qkeys_key(K),
        qkeys_iv(K),
        qkeys_hp(K)
    ).

%% Parse the invariant and version 1 header fields of the first packet in s; short headers use
%% short-dcid-len. Returns nil for malformed, Retry, 0-RTT-less version mismatches and truncation.
% -spec quic_parse_header(string(), integer()) -> qhdr() | nil.
quic_parse_header(S, ShortDcidLen) ->
    R = parse_hdr_raw(S, ShortDcidLen),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false ->
            make_qhdr(
                hdrraw_long(R),
                hdrraw_ptype(R),
                hdrraw_dcid(R),
                hdrraw_scid(R),
                hdrraw_token(R),
                hdrraw_pnoff(R),
                hdrraw_end(R)
            )
    end.

%% Remove header protection and authenticate the packet; nil on any failure, including nonzero
%% reserved bits after unmasking and a short header Key Phase of 1 (key updates are not implemented).
% -spec quic_unprotect(string(), qhdr(), qkeys(), integer()) -> qpacket() | nil.
quic_unprotect(Pkt, H, K, Largest) ->
    R = acr_quic_crypto:unprotect_raw(
        Pkt,
        qhdr_pnoff(H),
        qhdr_end(H),
        qhdr_long(H),
        qkeys_key(K),
        qkeys_iv(K),
        qkeys_hp(K),
        Largest
    ),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false -> make_qpacket(al_car(R), al_car(al_cdr(R)), al_cdr(al_cdr(R)))
    end.

%% Header protection removal and AEAD authentication leaving the reserved bits to the caller.
% local
% -spec unprotect_any(string(), qhdr(), qkeys(), integer()) -> qpacket() | nil.
unprotect_any(Pkt, H, K, Largest) ->
    R = acr_quic_crypto:unprotect_raw_any(
        Pkt,
        qhdr_pnoff(H),
        qhdr_end(H),
        qhdr_long(H),
        qkeys_key(K),
        qkeys_iv(K),
        qkeys_hp(K),
        Largest
    ),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false -> make_qpacket(al_car(R), al_car(al_cdr(R)), al_cdr(al_cdr(R)))
    end.

make_quicconfig(Seed, Pub, Alpn, DropEvery, IdleMs, MaxData, MaxStreamData, MaxStreams) -> #quicconfig{seed = Seed, pub = Pub, alpn = Alpn, drop_every = DropEvery, idle_ms = IdleMs, max_data = MaxData, max_stream_data = MaxStreamData, max_streams = MaxStreams}.
quicconfig_p(X) -> is_record(X, quicconfig).
quicconfig_seed(#quicconfig{seed = Val}) -> Val.
quicconfig_with_seed(Rec, Val) -> Rec#quicconfig{seed = Val}.
quicconfig_pub(#quicconfig{pub = Val}) -> Val.
quicconfig_with_pub(Rec, Val) -> Rec#quicconfig{pub = Val}.
quicconfig_alpn(#quicconfig{alpn = Val}) -> Val.
quicconfig_with_alpn(Rec, Val) -> Rec#quicconfig{alpn = Val}.
quicconfig_drop_every(#quicconfig{drop_every = Val}) -> Val.
quicconfig_with_drop_every(Rec, Val) -> Rec#quicconfig{drop_every = Val}.
quicconfig_idle_ms(#quicconfig{idle_ms = Val}) -> Val.
quicconfig_with_idle_ms(Rec, Val) -> Rec#quicconfig{idle_ms = Val}.
quicconfig_max_data(#quicconfig{max_data = Val}) -> Val.
quicconfig_with_max_data(Rec, Val) -> Rec#quicconfig{max_data = Val}.
quicconfig_max_stream_data(#quicconfig{max_stream_data = Val}) -> Val.
quicconfig_with_max_stream_data(Rec, Val) -> Rec#quicconfig{max_stream_data = Val}.
quicconfig_max_streams(#quicconfig{max_streams = Val}) -> Val.
quicconfig_with_max_streams(Rec, Val) -> Rec#quicconfig{max_streams = Val}.

make_quicidentity(Seed, Pub) -> #quicidentity{seed = Seed, pub = Pub}.
quicidentity_p(X) -> is_record(X, quicidentity).
quicidentity_seed(#quicidentity{seed = Val}) -> Val.
quicidentity_with_seed(Rec, Val) -> Rec#quicidentity{seed = Val}.
quicidentity_pub(#quicidentity{pub = Val}) -> Val.
quicidentity_with_pub(Rec, Val) -> Rec#quicidentity{pub = Val}.

make_quicstats(State, Cwnd, Ssthresh, Bif, Sent, Recv, Lost, Retx, Dropped, SrttUs, PeerCode, LocalCode, Streams, Dcid) -> #quicstats{state = State, cwnd = Cwnd, ssthresh = Ssthresh, bif = Bif, sent = Sent, recv = Recv, lost = Lost, retx = Retx, dropped = Dropped, srtt_us = SrttUs, peer_code = PeerCode, local_code = LocalCode, streams = Streams, dcid = Dcid}.
quicstats_p(X) -> is_record(X, quicstats).
quicstats_state(#quicstats{state = Val}) -> Val.
quicstats_with_state(Rec, Val) -> Rec#quicstats{state = Val}.
quicstats_cwnd(#quicstats{cwnd = Val}) -> Val.
quicstats_with_cwnd(Rec, Val) -> Rec#quicstats{cwnd = Val}.
quicstats_ssthresh(#quicstats{ssthresh = Val}) -> Val.
quicstats_with_ssthresh(Rec, Val) -> Rec#quicstats{ssthresh = Val}.
quicstats_bif(#quicstats{bif = Val}) -> Val.
quicstats_with_bif(Rec, Val) -> Rec#quicstats{bif = Val}.
quicstats_sent(#quicstats{sent = Val}) -> Val.
quicstats_with_sent(Rec, Val) -> Rec#quicstats{sent = Val}.
quicstats_recv(#quicstats{recv = Val}) -> Val.
quicstats_with_recv(Rec, Val) -> Rec#quicstats{recv = Val}.
quicstats_lost(#quicstats{lost = Val}) -> Val.
quicstats_with_lost(Rec, Val) -> Rec#quicstats{lost = Val}.
quicstats_retx(#quicstats{retx = Val}) -> Val.
quicstats_with_retx(Rec, Val) -> Rec#quicstats{retx = Val}.
quicstats_dropped(#quicstats{dropped = Val}) -> Val.
quicstats_with_dropped(Rec, Val) -> Rec#quicstats{dropped = Val}.
quicstats_srtt_us(#quicstats{srtt_us = Val}) -> Val.
quicstats_with_srtt_us(Rec, Val) -> Rec#quicstats{srtt_us = Val}.
quicstats_peer_code(#quicstats{peer_code = Val}) -> Val.
quicstats_with_peer_code(Rec, Val) -> Rec#quicstats{peer_code = Val}.
quicstats_local_code(#quicstats{local_code = Val}) -> Val.
quicstats_with_local_code(Rec, Val) -> Rec#quicstats{local_code = Val}.
quicstats_streams(#quicstats{streams = Val}) -> Val.
quicstats_with_streams(Rec, Val) -> Rec#quicstats{streams = Val}.
quicstats_dcid(#quicstats{dcid = Val}) -> Val.
quicstats_with_dcid(Rec, Val) -> Rec#quicstats{dcid = Val}.

make_quicconn(Pid, Client) -> #quicconn{pid = Pid, client = Client}.
quicconn_p(X) -> is_record(X, quicconn).
quicconn_pid(#quicconn{pid = Val}) -> Val.
quicconn_with_pid(Rec, Val) -> Rec#quicconn{pid = Val}.
quicconn_client(#quicconn{client = Val}) -> Val.
quicconn_with_client(Rec, Val) -> Rec#quicconn{client = Val}.

make_quiclistener(Pid, Port, Fd) -> #quiclistener{pid = Pid, port = Port, fd = Fd}.
quiclistener_p(X) -> is_record(X, quiclistener).
quiclistener_pid(#quiclistener{pid = Val}) -> Val.
quiclistener_with_pid(Rec, Val) -> Rec#quiclistener{pid = Val}.
quiclistener_port(#quiclistener{port = Val}) -> Val.
quiclistener_with_port(Rec, Val) -> Rec#quiclistener{port = Val}.
quiclistener_fd(#quiclistener{fd = Val}) -> Val.
quiclistener_with_fd(Rec, Val) -> Rec#quiclistener{fd = Val}.

%% Create a fresh server identity from the kernel CSPRNG.
% !caps: !fs-ro
% -spec quic_new_identity() -> quicidentity().
quic_new_identity() ->
    Cert = acr_tls:acr_tls_self_signed_cert(),
    Pub = acr_tls:acr_tls_cert_pubkey(al_car(Cert)),
    case (Pub =:= nil orelse Pub =:= []) of
        true -> error("acr_quic: identity generation failed");
        false -> make_quicidentity(al_cdr(Cert), Pub)
    end.

%% Server configuration with defaults (30 s idle, 1 MiB connection / 256 KiB stream windows).
% -spec quic_server_config(quicidentity(), string()) -> quicconfig().
quic_server_config(Id, Alpn) ->
    make_quicconfig(quicidentity_seed(Id), quicidentity_pub(Id), Alpn, 0, 30000, 1048576, 262144, 100).

%% Client configuration pinning the server Ed25519 key (pin "" accepts any authenticated key).
% -spec quic_client_config(string(), string()) -> quicconfig().
quic_client_config(Pin, Alpn) ->
    make_quicconfig("", Pin, Alpn, 0, 30000, 1048576, 262144, 100).

%% Enable deterministic simulated loss of every nth outbound 1-RTT ack-eliciting packet.
% -spec quic_config_with_drop(quicconfig(), integer()) -> quicconfig().
quic_config_with_drop(C, N) ->
    quicconfig_with_drop_every(C, N).

%% Override the advertised connection and per-stream receive windows.
% -spec quic_config_with_windows(quicconfig(), integer(), integer()) -> quicconfig().
quic_config_with_windows(C, MaxData, MaxStreamData) ->
    quicconfig_with_max_stream_data(quicconfig_with_max_data(C, MaxData), MaxStreamData).

make_qspace(NextPn, LargestRx, RxRanges, RxFloor, AckPending, LargestAcked, Sent, Pending, CryptoTx, CryptoRx, CryptoRxOff, CryptoBuf, Tx, Rx) -> #qspace{next_pn = NextPn, largest_rx = LargestRx, rx_ranges = RxRanges, rx_floor = RxFloor, ack_pending = AckPending, largest_acked = LargestAcked, sent = Sent, pending = Pending, crypto_tx = CryptoTx, crypto_rx = CryptoRx, crypto_rx_off = CryptoRxOff, crypto_buf = CryptoBuf, tx = Tx, rx = Rx}.
qspace_p(X) -> is_record(X, qspace).
qspace_next_pn(#qspace{next_pn = Val}) -> Val.
qspace_with_next_pn(Rec, Val) -> Rec#qspace{next_pn = Val}.
qspace_largest_rx(#qspace{largest_rx = Val}) -> Val.
qspace_with_largest_rx(Rec, Val) -> Rec#qspace{largest_rx = Val}.
qspace_rx_ranges(#qspace{rx_ranges = Val}) -> Val.
qspace_with_rx_ranges(Rec, Val) -> Rec#qspace{rx_ranges = Val}.
qspace_rx_floor(#qspace{rx_floor = Val}) -> Val.
qspace_with_rx_floor(Rec, Val) -> Rec#qspace{rx_floor = Val}.
qspace_ack_pending(#qspace{ack_pending = Val}) -> Val.
qspace_with_ack_pending(Rec, Val) -> Rec#qspace{ack_pending = Val}.
qspace_largest_acked(#qspace{largest_acked = Val}) -> Val.
qspace_with_largest_acked(Rec, Val) -> Rec#qspace{largest_acked = Val}.
qspace_sent(#qspace{sent = Val}) -> Val.
qspace_with_sent(Rec, Val) -> Rec#qspace{sent = Val}.
qspace_pending(#qspace{pending = Val}) -> Val.
qspace_with_pending(Rec, Val) -> Rec#qspace{pending = Val}.
qspace_crypto_tx(#qspace{crypto_tx = Val}) -> Val.
qspace_with_crypto_tx(Rec, Val) -> Rec#qspace{crypto_tx = Val}.
qspace_crypto_rx(#qspace{crypto_rx = Val}) -> Val.
qspace_with_crypto_rx(Rec, Val) -> Rec#qspace{crypto_rx = Val}.
qspace_crypto_rx_off(#qspace{crypto_rx_off = Val}) -> Val.
qspace_with_crypto_rx_off(Rec, Val) -> Rec#qspace{crypto_rx_off = Val}.
qspace_crypto_buf(#qspace{crypto_buf = Val}) -> Val.
qspace_with_crypto_buf(Rec, Val) -> Rec#qspace{crypto_buf = Val}.
qspace_tx(#qspace{tx = Val}) -> Val.
qspace_with_tx(Rec, Val) -> Rec#qspace{tx = Val}.
qspace_rx(#qspace{rx = Val}) -> Val.
qspace_with_rx(Rec, Val) -> Rec#qspace{rx = Val}.

make_qpend(Reply, Tag, Sid, Deadline) -> #qpend{reply = Reply, tag = Tag, sid = Sid, deadline = Deadline}.
qpend_p(X) -> is_record(X, qpend).
qpend_reply(#qpend{reply = Val}) -> Val.
qpend_with_reply(Rec, Val) -> Rec#qpend{reply = Val}.
qpend_tag(#qpend{tag = Val}) -> Val.
qpend_with_tag(Rec, Val) -> Rec#qpend{tag = Val}.
qpend_sid(#qpend{sid = Val}) -> Val.
qpend_with_sid(Rec, Val) -> Rec#qpend{sid = Val}.
qpend_deadline(#qpend{deadline = Val}) -> Val.
qpend_with_deadline(Rec, Val) -> Rec#qpend{deadline = Val}.

make_qconn(Client, Fd, Ip, Port, Dcid, Scid, Odcid, Cfg, State, Sp0, Sp1, Sp2, Streams, Sendq, NewStreams, Flow, Cc, Cnt, Hs, Reads, Accepts, Readys, Endpoint, Early, LastRx, ErrCode, ErrReason, PeerCode, LocalCode, CloseReq, CloseCode, CloseReason, CloseDgram, CloseResends, CloseDue, Linger, Discard, Announced, Born, RxBytes, TxBytes, Validated, PathResps, Path, Cids, Rd) -> #qconn{client = Client, fd = Fd, ip = Ip, port = Port, dcid = Dcid, scid = Scid, odcid = Odcid, cfg = Cfg, state = State, sp0 = Sp0, sp1 = Sp1, sp2 = Sp2, streams = Streams, sendq = Sendq, new_streams = NewStreams, flow = Flow, cc = Cc, cnt = Cnt, hs = Hs, reads = Reads, accepts = Accepts, readys = Readys, endpoint = Endpoint, early = Early, last_rx = LastRx, err_code = ErrCode, err_reason = ErrReason, peer_code = PeerCode, local_code = LocalCode, close_req = CloseReq, close_code = CloseCode, close_reason = CloseReason, close_dgram = CloseDgram, close_resends = CloseResends, close_due = CloseDue, linger = Linger, discard = Discard, announced = Announced, born = Born, rx_bytes = RxBytes, tx_bytes = TxBytes, validated = Validated, path_resps = PathResps, path = Path, cids = Cids, rd = Rd}.
qconn_p(X) -> is_record(X, qconn).
qconn_client(#qconn{client = Val}) -> Val.
qconn_with_client(Rec, Val) -> Rec#qconn{client = Val}.
qconn_fd(#qconn{fd = Val}) -> Val.
qconn_with_fd(Rec, Val) -> Rec#qconn{fd = Val}.
qconn_ip(#qconn{ip = Val}) -> Val.
qconn_with_ip(Rec, Val) -> Rec#qconn{ip = Val}.
qconn_port(#qconn{port = Val}) -> Val.
qconn_with_port(Rec, Val) -> Rec#qconn{port = Val}.
qconn_dcid(#qconn{dcid = Val}) -> Val.
qconn_with_dcid(Rec, Val) -> Rec#qconn{dcid = Val}.
qconn_scid(#qconn{scid = Val}) -> Val.
qconn_with_scid(Rec, Val) -> Rec#qconn{scid = Val}.
qconn_odcid(#qconn{odcid = Val}) -> Val.
qconn_with_odcid(Rec, Val) -> Rec#qconn{odcid = Val}.
qconn_cfg(#qconn{cfg = Val}) -> Val.
qconn_with_cfg(Rec, Val) -> Rec#qconn{cfg = Val}.
qconn_state(#qconn{state = Val}) -> Val.
qconn_with_state(Rec, Val) -> Rec#qconn{state = Val}.
qconn_sp0(#qconn{sp0 = Val}) -> Val.
qconn_with_sp0(Rec, Val) -> Rec#qconn{sp0 = Val}.
qconn_sp1(#qconn{sp1 = Val}) -> Val.
qconn_with_sp1(Rec, Val) -> Rec#qconn{sp1 = Val}.
qconn_sp2(#qconn{sp2 = Val}) -> Val.
qconn_with_sp2(Rec, Val) -> Rec#qconn{sp2 = Val}.
qconn_streams(#qconn{streams = Val}) -> Val.
qconn_with_streams(Rec, Val) -> Rec#qconn{streams = Val}.
qconn_sendq(#qconn{sendq = Val}) -> Val.
qconn_with_sendq(Rec, Val) -> Rec#qconn{sendq = Val}.
qconn_new_streams(#qconn{new_streams = Val}) -> Val.
qconn_with_new_streams(Rec, Val) -> Rec#qconn{new_streams = Val}.
qconn_flow(#qconn{flow = Val}) -> Val.
qconn_with_flow(Rec, Val) -> Rec#qconn{flow = Val}.
qconn_cc(#qconn{cc = Val}) -> Val.
qconn_with_cc(Rec, Val) -> Rec#qconn{cc = Val}.
qconn_cnt(#qconn{cnt = Val}) -> Val.
qconn_with_cnt(Rec, Val) -> Rec#qconn{cnt = Val}.
qconn_hs(#qconn{hs = Val}) -> Val.
qconn_with_hs(Rec, Val) -> Rec#qconn{hs = Val}.
qconn_reads(#qconn{reads = Val}) -> Val.
qconn_with_reads(Rec, Val) -> Rec#qconn{reads = Val}.
qconn_accepts(#qconn{accepts = Val}) -> Val.
qconn_with_accepts(Rec, Val) -> Rec#qconn{accepts = Val}.
qconn_readys(#qconn{readys = Val}) -> Val.
qconn_with_readys(Rec, Val) -> Rec#qconn{readys = Val}.
qconn_endpoint(#qconn{endpoint = Val}) -> Val.
qconn_with_endpoint(Rec, Val) -> Rec#qconn{endpoint = Val}.
qconn_early(#qconn{early = Val}) -> Val.
qconn_with_early(Rec, Val) -> Rec#qconn{early = Val}.
qconn_last_rx(#qconn{last_rx = Val}) -> Val.
qconn_with_last_rx(Rec, Val) -> Rec#qconn{last_rx = Val}.
qconn_err_code(#qconn{err_code = Val}) -> Val.
qconn_with_err_code(Rec, Val) -> Rec#qconn{err_code = Val}.
qconn_err_reason(#qconn{err_reason = Val}) -> Val.
qconn_with_err_reason(Rec, Val) -> Rec#qconn{err_reason = Val}.
qconn_peer_code(#qconn{peer_code = Val}) -> Val.
qconn_with_peer_code(Rec, Val) -> Rec#qconn{peer_code = Val}.
qconn_local_code(#qconn{local_code = Val}) -> Val.
qconn_with_local_code(Rec, Val) -> Rec#qconn{local_code = Val}.
qconn_close_req(#qconn{close_req = Val}) -> Val.
qconn_with_close_req(Rec, Val) -> Rec#qconn{close_req = Val}.
qconn_close_code(#qconn{close_code = Val}) -> Val.
qconn_with_close_code(Rec, Val) -> Rec#qconn{close_code = Val}.
qconn_close_reason(#qconn{close_reason = Val}) -> Val.
qconn_with_close_reason(Rec, Val) -> Rec#qconn{close_reason = Val}.
qconn_close_dgram(#qconn{close_dgram = Val}) -> Val.
qconn_with_close_dgram(Rec, Val) -> Rec#qconn{close_dgram = Val}.
qconn_close_resends(#qconn{close_resends = Val}) -> Val.
qconn_with_close_resends(Rec, Val) -> Rec#qconn{close_resends = Val}.
qconn_close_due(#qconn{close_due = Val}) -> Val.
qconn_with_close_due(Rec, Val) -> Rec#qconn{close_due = Val}.
qconn_linger(#qconn{linger = Val}) -> Val.
qconn_with_linger(Rec, Val) -> Rec#qconn{linger = Val}.
qconn_discard(#qconn{discard = Val}) -> Val.
qconn_with_discard(Rec, Val) -> Rec#qconn{discard = Val}.
qconn_announced(#qconn{announced = Val}) -> Val.
qconn_with_announced(Rec, Val) -> Rec#qconn{announced = Val}.
qconn_born(#qconn{born = Val}) -> Val.
qconn_with_born(Rec, Val) -> Rec#qconn{born = Val}.
qconn_rx_bytes(#qconn{rx_bytes = Val}) -> Val.
qconn_with_rx_bytes(Rec, Val) -> Rec#qconn{rx_bytes = Val}.
qconn_tx_bytes(#qconn{tx_bytes = Val}) -> Val.
qconn_with_tx_bytes(Rec, Val) -> Rec#qconn{tx_bytes = Val}.
qconn_validated(#qconn{validated = Val}) -> Val.
qconn_with_validated(Rec, Val) -> Rec#qconn{validated = Val}.
qconn_path_resps(#qconn{path_resps = Val}) -> Val.
qconn_with_path_resps(Rec, Val) -> Rec#qconn{path_resps = Val}.
qconn_path(#qconn{path = Val}) -> Val.
qconn_with_path(Rec, Val) -> Rec#qconn{path = Val}.
qconn_cids(#qconn{cids = Val}) -> Val.
qconn_with_cids(Rec, Val) -> Rec#qconn{cids = Val}.
qconn_rd(#qconn{rd = Val}) -> Val.
qconn_with_rd(Rec, Val) -> Rec#qconn{rd = Val}.

%% Fresh packet number space with the given keys.
% local
% -spec new_space(qkeys(), qkeys()) -> qspace().
new_space(Tx, Rx) ->
    make_qspace(0, -1, nil, 0, nil, -1, sntip(), nil, 0, cktip(), 0, "", Tx, Rx).

%% Build connection state; RFC 9001 Initial keys (AES-128-GCM) come from the client's original DCID.
% local
% -spec new_conn(boolean(), integer(), string(), integer(), string(), string(), string(), quicconfig(), string(), integer(), pid() | nil, integer(), boolean(), pid() | nil) -> qconn().
new_conn(Client, Fd, Ip, Port, Dcid, Scid, Odcid, Cfg, Seed, Now, Endpoint, CipherPref, NoMig, Rd) ->
    Secs = quic_initial_secrets(Odcid),
    Ck = quic_derive_aes128_keys(al_car(Secs)),
    Sk = quic_derive_aes128_keys(al_cdr(Secs)),
    Priv = seed_bytes(Seed, "x25519"),
    Ms = quicconfig_max_streams(Cfg),
    Flow = make_qflow(
        0,
        0,
        quicconfig_max_data(Cfg),
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        Ms,
        Ms,
        0,
        0,
        2,
        nil,
        NoMig
    ),
    Hs = make_qhs(
        Priv,
        acr_tls:x25519_base(Priv),
        seed_bytes(Seed, "random"),
        "",
        "",
        "",
        "",
        "",
        case al_truthy(Client) of
            true -> 0;
            false -> 10
        end,
        acr_quic_crypto:cipher_aes_128_gcm(),
        CipherPref
    ),
    make_qconn(
        Client,
        Fd,
        Ip,
        Port,
        Dcid,
        Scid,
        Odcid,
        Cfg,
        0,
        case al_truthy(Client) of
            true -> new_space(Ck, Sk);
            false -> new_space(Sk, Ck)
        end,
        new_space(no_keys(), no_keys()),
        new_space(no_keys(), no_keys()),
        #{},
        nil,
        nil,
        Flow,
        acr_quic_cc:cubic_new_cong(),
        make_qcnt(0, 0, 0, 0, 0, 0),
        Hs,
        nil,
        nil,
        nil,
        Endpoint,
        nil,
        Now,
        -1,
        "",
        -1,
        -1,
        nil,
        0,
        "",
        "",
        0,
        nil,
        0,
        0,
        nil,
        Now,
        0,
        0,
        Client,
        0,
        acr_quic_cc:empty_path(seed_bytes(Seed, "path-secret")),
        acr_quic_cc:cids_init(Scid),
        Rd
    ).

%% Space i of the connection (0 Initial, 1 Handshake, 2 application).
% local
% -spec cspace(qconn(), integer()) -> qspace().
cspace(C, I) ->
    case (I =:= 0) of
        true -> qconn_sp0(C);
        false -> case (I =:= 1) of
            true -> qconn_sp1(C);
            false -> qconn_sp2(C)
        end
    end.

%% Replace space i.
% local
% -spec cset(qconn(), integer(), qspace()) -> qconn().
cset(C, I, Sp) ->
    case (I =:= 0) of
        true -> qconn_with_sp0(C, Sp);
        false -> case (I =:= 1) of
            true -> qconn_with_sp1(C, Sp);
            false -> qconn_with_sp2(C, Sp)
        end
    end.

%% Record the first fatal error; the connection step closes with this transport error code.
% local
% -spec fail(qconn(), integer(), string()) -> qconn().
fail(C, Code, Reason) ->
    case (qconn_err_code(C) >= 0) of
        true -> C;
        false -> qconn_with_err_reason(qconn_with_err_code(C, Code), Reason)
    end.

%% True once the connection stopped processing packets.
% local
% -spec conn_done(qconn()) -> boolean().
conn_done(C) ->
    ((qconn_err_code(C) >= 0) orelse (qconn_state(C) >= 2)).

%% True when n more bytes may be sent: a server whose client address is not yet validated may send
%% at most three times the bytes it received (RFC 9000 Section 8.1).
% local
% -spec amp_ok(qconn(), integer()) -> boolean().
amp_ok(C, N) ->
    case qconn_validated(C) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (al_wrap((qconn_tx_bytes(C) + N)) =< al_wrap((3 * qconn_rx_bytes(C))))
    end.

%% Account n transmitted bytes against the anti-amplification budget.
% local
% -spec add_tx(qconn(), integer()) -> qconn().
add_tx(C, N) ->
    qconn_with_tx_bytes(C, al_wrap((qconn_tx_bytes(C) + N))).

%% Server handshake deadline: an unestablished server connection is dropped after 5 s (or the idle
%% timeout when shorter) so unauthenticated Initials cannot pin connection slots.
% local
% -spec hs_timeout_ns(qconn()) -> integer().
hs_timeout_ns(C) ->
    al_wrap((imin(5000, quicconfig_idle_ms(qconn_cfg(C))) * 1000000)).

%% Append a control frame to space i.
% local
% -spec queue_frame(qconn(), integer(), qframe()) -> qconn().
queue_frame(C, I, F) ->
    Sp = cspace(C, I),
    cset(C, I, qspace_with_pending(Sp, (qspace_pending(Sp) ++ [F]))).

%% Split handshake bytes into CRYPTO frames of at most 900 bytes.
% local
% -spec crypto_frames(string(), integer(), integer(), list(qframe())) -> list(qframe()).
crypto_frames(Data, Off, Pos, Acc) ->
    case (Pos >= al_len(Data)) of
        true -> lists:reverse(Acc);
        false ->
            N = imin(900, al_wrap((al_len(Data) - Pos))),
            crypto_frames(
                Data,
                Off,
                al_wrap((Pos + N)),
                al_cons({fcrypto, al_wrap((Off + Pos)), al_sub(Data, Pos, al_wrap((Pos + N)))}, Acc)
            )
    end.

%% Queue handshake bytes on the CRYPTO stream of space i.
% local
% -spec queue_crypto(qconn(), integer(), string()) -> qconn().
queue_crypto(C, I, Data) ->
    Sp = cspace(C, I),
    Fs = crypto_frames(Data, qspace_crypto_tx(Sp), 0, nil),
    cset(
        C,
        I,
        qspace_with_crypto_tx(
            qspace_with_pending(Sp, (qspace_pending(Sp) ++ Fs)),
            al_wrap((qspace_crypto_tx(Sp) + al_len(Data)))
        )
    ).

%% Install traffic keys for space i.
% local
% -spec install_keys(qconn(), integer(), qkeys(), qkeys()) -> qconn().
install_keys(C, I, Tx, Rx) ->
    cset(C, I, qspace_with_rx(qspace_with_tx(cspace(C, I), Tx), Rx)).

%% Discard space i (RFC 9001 Section 4.9): drop keys, queued frames and in-flight accounting.
% local
% -spec discard_space(qconn(), integer()) -> qconn().
discard_space(C, I) ->
    Sp = cspace(C, I),
    Sent = qspace_sent(Sp),
    Cc = qconn_cc(C),
    Freed = sent_bytes(sn_all(Sent, nil), 0),
    qconn_with_cc(
        cset(
            C,
            I,
            qspace_with_ack_pending(
                qspace_with_pending(
                    qspace_with_sent(qspace_with_rx(qspace_with_tx(Sp, no_keys()), no_keys()), sntip()),
                    nil
                ),
                nil
            )
        ),
        qcong_with_bif(Cc, imax(0, al_wrap((qcong_bif(Cc) - Freed))))
    ).

%% Record pn in the received ranges (keeping the 32 most recent) and raise the replay floor past evicted ranges.
% -spec quic_pn_window_add(list({integer(), integer()}), integer(), integer()) -> {list({integer(), integer()}), integer()}.
quic_pn_window_add(Rs, Floor, Pn) ->
    pn_window_add(Rs, Floor, Pn).

%% True when pn must be ignored: already received or below the replay floor (RFC 9000 Section 12.3).
% -spec quic_pn_window_dup(list({integer(), integer()}), integer(), integer()) -> boolean().
quic_pn_window_dup(Rs, Floor, Pn) ->
    pn_window_dup(Rs, Floor, Pn).

%% Our RFC 9000 Section 18 transport parameters (the server also echoes original_destination_connection_id).
% local
% -spec encode_tp(qconn()) -> string().
encode_tp(C) ->
    Cfg = qconn_cfg(C),
    encode_tp_raw(
        qconn_client(C),
        qconn_odcid(C),
        qconn_scid(C),
        quicconfig_idle_ms(Cfg),
        quicconfig_max_data(Cfg),
        quicconfig_max_stream_data(Cfg),
        quicconfig_max_streams(Cfg),
        qflow_local_no_mig(qconn_flow(C))
    ).

%% Apply and authenticate the peer's transport parameters, failing the connection on any violation.
% local
% -spec apply_peer_tp(qconn(), #{integer() => string()}) -> qconn().
apply_peer_tp(C, M) ->
    Fl = peer_tp_flow(M, qconn_flow(C), qconn_client(C), qconn_dcid(C), qconn_odcid(C)),
    case (Fl =:= nil orelse Fl =:= []) of
        true -> fail(C, 8, "transport parameter error");
        false -> qconn_with_flow(C, Fl)
    end.

%% Start the client handshake by queueing a standard RFC 8446 TLS 1.3 ClientHello in the Initial space.
% local
% -spec client_start(qconn()) -> qconn().
client_start(C) ->
    Hs = qconn_hs(C),
    Ch = acr_quic_crypto:quic_build_ch(
        qhs_random(Hs),
        qhs_priv(Hs),
        quicconfig_alpn(qconn_cfg(C)),
        encode_tp(C),
        qhs_cipher_pref(Hs)
    ),
    queue_crypto(qconn_with_hs(C, qhs_with_transcript(Hs, Ch)), 0, Ch).

%% Client: ServerHello -> cipher suite, X25519 or X25519MLKEM768 secret, handshake keys.
% local
% -spec cli_on_sh(qconn(), string(), string()) -> qconn().
cli_on_sh(C, Body, Raw) ->
    Hs = qconn_hs(C),
    Sh = acr_quic_crypto:tls_parse_sh(Body, qhs_cipher_pref(Hs)),
    case (Sh =:= nil orelse Sh =:= []) of
        true -> fail(C, 306, "bad ServerHello");
        false ->
            Cipher = al_car(Sh),
            Shared = acr_quic_crypto:quic_cli_kex(qhs_priv(Hs), al_cdr(Sh)),
            case (al_len(Shared) =:= 0) of
                true -> fail(C, 303, "degenerate key share");
                false ->
                    Tr = (qhs_transcript(Hs) ++ Raw),
                    Sec = hs_secrets(Shared, sha256(Tr)),
                    Hs2 = qhs_with_cipher(
                        qhs_with_step(
                            qhs_with_s_hs(
                                qhs_with_c_hs(qhs_with_hs_secret(qhs_with_transcript(Hs, Tr), al_nth(0, Sec)), al_nth(1, Sec)),
                                al_nth(2, Sec)
                            ),
                            1
                        ),
                        Cipher
                    ),
                    install_keys(
                        qconn_with_hs(C, Hs2),
                        1,
                        quic_derive_keys_for(Cipher, al_nth(1, Sec)),
                        quic_derive_keys_for(Cipher, al_nth(2, Sec))
                    )
            end
    end.

%% Client: EncryptedExtensions -> ALPN check and peer transport parameters.
% local
% -spec cli_on_ee(qconn(), string(), string()) -> qconn().
cli_on_ee(C, Body, Raw) ->
    Ee = acr_quic_crypto:tls_parse_ee(Body),
    case (Ee =:= nil orelse Ee =:= []) of
        true -> fail(C, 306, "bad EncryptedExtensions");
        false ->
            Alpn = al_car(Ee),
            Tpm = decode_tp(al_cdr(Ee), 0, #{}),
            Hs = qconn_hs(C),
            case (not (Alpn =:= quicconfig_alpn(qconn_cfg(C)))) of
                true -> fail(C, 376, "ALPN mismatch");
                false -> case (Tpm =:= nil orelse Tpm =:= []) of
                    true -> fail(C, 8, "malformed transport parameters");
                    false -> qconn_with_hs(
                        apply_peer_tp(C, Tpm),
                        qhs_with_step(qhs_with_transcript(Hs, (qhs_transcript(Hs) ++ Raw)), 2)
                    )
                end
            end
    end.

%% Client: Certificate (X.509 DER Ed25519) -> extract public key and verify pin.
% local
% -spec cli_on_cert(qconn(), string(), string()) -> qconn().
cli_on_cert(C, Body, Raw) ->
    Pin = quicconfig_pub(qconn_cfg(C)),
    Pub = acr_quic_crypto:tls_parse_cert(Body),
    Hs = qconn_hs(C),
    case ((Pub =:= nil orelse Pub =:= []) orelse (not (al_len(Pub) =:= 32))) of
        true -> fail(C, 298, "bad certificate");
        false -> case ((al_len(Pin) > 0) andalso (not (Pin =:= Pub))) of
            true -> fail(C, 298, "server key does not match pin");
            false -> qconn_with_hs(
                C,
                qhs_with_step(qhs_with_peer_key(qhs_with_transcript(Hs, (qhs_transcript(Hs) ++ Raw)), Pub), 3)
            )
        end
    end.

%% Client: CertificateVerify -> Ed25519 proof of possession over the transcript.
% local
% -spec cli_on_cv(qconn(), string(), string()) -> qconn().
cli_on_cv(C, Body, Raw) ->
    Hs = qconn_hs(C),
    Th = sha256(qhs_transcript(Hs)),
    Cv = acr_quic_crypto:tls_parse_cv(Body),
    case ((Cv =:= nil orelse Cv =:= []) orelse
        (not (al_car(Cv) =:= 2055)) orelse
        (not (al_len(al_cdr(Cv)) =:= 64)) orelse
        (not al_truthy(acr_tls:ed25519_verify(qhs_peer_key(Hs), cv_content(Th), al_cdr(Cv))))) of
        true -> fail(C, 307, "CertificateVerify failed");
        false -> qconn_with_hs(C, qhs_with_step(qhs_with_transcript(Hs, (qhs_transcript(Hs) ++ Raw)), 4))
    end.

%% Client: server Finished -> 1-RTT keys, client Finished, Initial keys discarded after the flush.
% local
% -spec cli_on_fin(qconn(), string(), string()) -> qconn().
cli_on_fin(C, Body, Raw) ->
    Hs = qconn_hs(C),
    Expect = finished_mac(qhs_s_hs(Hs), sha256(qhs_transcript(Hs))),
    case (not al_truthy(ct_eq(Body, Expect))) of
        true -> fail(C, 307, "server Finished mismatch");
        false ->
            Tr = (qhs_transcript(Hs) ++ Raw),
            Th = sha256(Tr),
            Aps = ap_secrets(qhs_hs_secret(Hs), Th),
            Cfin = hs_wrap(20, finished_mac(qhs_c_hs(Hs), Th)),
            Cipher = qhs_cipher(Hs),
            C1 = queue_crypto(qconn_with_hs(C, qhs_with_step(qhs_with_transcript(Hs, Tr), 5)), 1, Cfin),
            C2 = install_keys(
                C1,
                2,
                quic_derive_keys_for(Cipher, al_car(Aps)),
                quic_derive_keys_for(Cipher, al_cdr(Aps))
            ),
            qconn_with_discard(qconn_with_state(C2, 1), (qconn_discard(C2) bor 1))
    end.

%% Server: ClientHello -> ServerHello, full server flight, handshake and 1-RTT keys.
% local
% -spec srv_on_ch(qconn(), string(), string()) -> qconn().
srv_on_ch(C, Body, Raw) ->
    Cfg = qconn_cfg(C),
    Hs = qconn_hs(C),
    Ch = acr_quic_crypto:tls_parse_ch(Body, quicconfig_alpn(Cfg), qhs_cipher_pref(Hs)),
    case (not (acr_quic_crypto:tlschparsed_err(Ch) =:= 0)) of
        true -> fail(C, acr_quic_crypto:tlschparsed_err(Ch), "bad ClientHello");
        false ->
            Tpm = decode_tp(acr_quic_crypto:tlschparsed_tp(Ch), 0, #{}),
            Kx = acr_quic_crypto:quic_srv_kex(qhs_priv(Hs), acr_quic_crypto:tlschparsed_peer_pub(Ch)),
            case (Tpm =:= nil orelse Tpm =:= []) of
                true -> fail(C, 8, "malformed transport parameters");
                false -> case (al_len(al_cdr(Kx)) =:= 0) of
                    true -> fail(C, 303, "degenerate key share");
                    false -> srv_flight(apply_peer_tp(C, Tpm), Hs, Kx, Ch, Raw)
                end
            end
    end.

%% Server flight after a valid ClientHello: ServerHello, EncryptedExtensions, Certificate,
%% CertificateVerify and Finished with negotiated handshake and 1-RTT keys.
% local
% -spec srv_flight(qconn(), qhs(), {string(), string()}, acr_quic_crypto:tlschparsed(), string()) -> qconn().
srv_flight(C0, Hs, Kx, Ch, Raw) ->
    case al_truthy(conn_done(C0)) of
        true -> C0;
        false ->
            Cfg = qconn_cfg(C0),
            Cipher = acr_quic_crypto:tlschparsed_cipher(Ch),
            Sh = acr_quic_crypto:tls_build_sh(
                qhs_random(Hs),
                acr_quic_crypto:tlschparsed_session_id(Ch),
                Cipher,
                al_car(Kx)
            ),
            Tr1 = (Raw ++ Sh),
            Sec = hs_secrets(al_cdr(Kx), sha256(Tr1)),
            Ee = acr_quic_crypto:tls_build_ee(acr_quic_crypto:tlschparsed_alpn(Ch), encode_tp(C0)),
            Cert = acr_quic_crypto:tls_build_cert(acr_quic_crypto:quic_ed25519_cert(quicconfig_seed(Cfg), quicconfig_pub(Cfg))),
            Tr2 = (Tr1 ++ Ee ++ Cert),
            Cv = acr_quic_crypto:tls_build_cv(acr_tls:ed25519_sign(quicconfig_seed(Cfg), cv_content(sha256(Tr2)))),
            Tr3 = (Tr2 ++ Cv),
            Sfin = hs_wrap(20, finished_mac(al_nth(2, Sec), sha256(Tr3))),
            Tr4 = (Tr3 ++ Sfin),
            Aps = ap_secrets(al_nth(0, Sec), sha256(Tr4)),
            Hs2 = qhs_with_cipher(
                qhs_with_step(
                    qhs_with_s_hs(
                        qhs_with_c_hs(qhs_with_hs_secret(qhs_with_transcript(Hs, Tr4), al_nth(0, Sec)), al_nth(1, Sec)),
                        al_nth(2, Sec)
                    ),
                    11
                ),
                Cipher
            ),
            C1 = queue_crypto(qconn_with_hs(C0, Hs2), 0, Sh),
            C2 = install_keys(
                C1,
                1,
                quic_derive_keys_for(Cipher, al_nth(2, Sec)),
                quic_derive_keys_for(Cipher, al_nth(1, Sec))
            ),
            C3 = queue_crypto(C2, 1, (Ee ++ Cert ++ Cv ++ Sfin)),
            install_keys(
                C3,
                2,
                quic_derive_keys_for(Cipher, al_cdr(Aps)),
                quic_derive_keys_for(Cipher, al_car(Aps))
            )
    end.

%% Queue NEW_CONNECTION_ID frames for newly minted local spare CIDs.
% local
% -spec queue_new_cids(qconn(), list({integer(), {string(), string()}})) -> qconn().
queue_new_cids(C, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> C;
        false ->
            E = al_car(Xs),
            queue_new_cids(
                queue_frame(C, 2, {fnewconnid, al_car(E), 0, al_car(al_cdr(E)), al_cdr(al_cdr(E))}),
                al_cdr(Xs)
            )
    end.

%% Server: client Finished -> established; HANDSHAKE_DONE + spare NEW_CONNECTION_IDs queued.
% local
% -spec srv_on_fin(qconn(), string(), string()) -> qconn().
srv_on_fin(C, Body, Raw) ->
    Hs = qconn_hs(C),
    Expect = finished_mac(qhs_c_hs(Hs), sha256(qhs_transcript(Hs))),
    case (not al_truthy(ct_eq(Body, Expect))) of
        true -> fail(C, 307, "client Finished mismatch");
        false ->
            C1 = queue_frame(qconn_with_hs(C, qhs_with_step(Hs, 12)), 2, {fhandshakedone}),
            N = imin(2, imax(0, al_wrap((qflow_peer_acl(qconn_flow(C1)) - 1)))),
            R = acr_quic_cc:cids_issue_local(qconn_cids(C1), acr_quic_cc:qpath_secret(qconn_path(C1)), N),
            C2 = queue_new_cids(qconn_with_cids(C1, al_car(R)), al_cdr(R)),
            qconn_with_discard(qconn_with_state(C2, 1), (qconn_discard(C2) bor 2))
    end.

%% Dispatch one complete handshake message by role, space and expected step.
% local
% -spec hs_msg(qconn(), integer(), integer(), string(), string()) -> qconn().
hs_msg(C, I, Mt, Body, Raw) ->
    Step = qhs_step(qconn_hs(C)),
    Cl = qconn_client(C),
    case (al_truthy(Cl) andalso (I =:= 0) andalso (Mt =:= 2) andalso (Step =:= 0)) of
        true -> cli_on_sh(C, Body, Raw);
        false -> case (al_truthy(Cl) andalso (I =:= 1) andalso (Mt =:= 8) andalso (Step =:= 1)) of
            true -> cli_on_ee(C, Body, Raw);
            false -> case (al_truthy(Cl) andalso (I =:= 1) andalso (Mt =:= 11) andalso (Step =:= 2)) of
                true -> cli_on_cert(C, Body, Raw);
                false -> case (al_truthy(Cl) andalso (I =:= 1) andalso (Mt =:= 15) andalso (Step =:= 3)) of
                    true -> cli_on_cv(C, Body, Raw);
                    false -> case (al_truthy(Cl) andalso (I =:= 1) andalso (Mt =:= 20) andalso (Step =:= 4)) of
                        true -> cli_on_fin(C, Body, Raw);
                        false -> case ((not al_truthy(Cl)) andalso (I =:= 0) andalso (Mt =:= 1) andalso (Step =:= 10)) of
                            true -> srv_on_ch(C, Body, Raw);
                            false -> case ((not al_truthy(Cl)) andalso (I =:= 1) andalso (Mt =:= 20) andalso (Step =:= 11)) of
                                true -> srv_on_fin(C, Body, Raw);
                                false -> fail(C, 266, "unexpected handshake message")
                            end
                        end
                    end
                end
            end
        end
    end.

%% Parse and dispatch every complete handshake message buffered in space i.
% local
% -spec hs_drive(qconn(), integer()) -> qconn().
hs_drive(C, I) ->
    Sp = cspace(C, I),
    Buf = qspace_crypto_buf(Sp),
    case ((al_len(Buf) < 4) orelse al_truthy(conn_done(C))) of
        true -> C;
        false ->
            Mlen = rd24(Buf, 1),
            case (Mlen > 16384) of
                true -> fail(C, 306, "handshake message too large");
                false -> case (al_wrap((4 + Mlen)) > al_len(Buf)) of
                    true -> C;
                    false -> Raw = al_sub(Buf, 0, al_wrap((4 + Mlen))),
                    C1 = cset(C, I, qspace_with_crypto_buf(Sp, al_sub(Buf, al_wrap((4 + Mlen)), al_len(Buf)))),
                    hs_drive(hs_msg(C1, I, al_at(Raw, 0), al_sub(Raw, 4, al_len(Raw)), Raw), I)
                end
            end
    end.

%% Reassemble CRYPTO data in space i and run the handshake on any newly contiguous bytes.
% local
% -spec on_crypto(qconn(), integer(), integer(), string()) -> qconn().
on_crypto(C, I, Off, D) ->
    Sp = cspace(C, I),
    Rxo = qspace_crypto_rx_off(Sp),
    case (Off < 0) of
        true -> fail(C, 7, "negative CRYPTO offset");
        false -> case (Off > al_wrap((al_wrap((Rxo + 65536)) - al_len(D)))) of
            true -> fail(C, 13, "CRYPTO buffer exceeded");
            false -> case (Off =< al_wrap((Rxo - al_len(D)))) of
                true -> C;
                false -> Ins = reasm_insert(qspace_crypto_rx(Sp), Rxo, Off, D, crypto_chunk_cap()),
                case (not al_truthy(rxins_ok(Ins))) of
                    true -> fail(C, 13, "too many CRYPTO fragments");
                    false ->
                        Sp2 = qspace_with_crypto_buf(
                            qspace_with_crypto_rx_off(qspace_with_crypto_rx(Sp, rxins_chunks(Ins)), rxins_off(Ins)),
                            bytes_concat(al_cons(qspace_crypto_buf(Sp), rxins_data(Ins)))
                        ),
                        hs_drive(cset(C, I, Sp2), I)
                end
            end
        end
    end.

%% Keep only frames worth retransmitting (ACK, PADDING, CLOSE and PATH_RESPONSE are regenerated).
% local
% -spec retx_frames(list(qframe()), list(qframe())) -> list(qframe()).
retx_frames(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fs),
            case F of
                {fack, _, _} -> retx_frames(al_cdr(Fs), Acc);
                {fpadding, _} -> retx_frames(al_cdr(Fs), Acc);
                {fconnclose, _, _, _, _} -> retx_frames(al_cdr(Fs), Acc);
                {fpathresponse, _} -> retx_frames(al_cdr(Fs), Acc);
                _ -> retx_frames(al_cdr(Fs), al_cons(F, Acc))
            end
    end.

%% Drop retransmissions of STREAM data for streams that were reset or garbage collected after FIN.
% local
% -spec live_frames(qconn(), list(qframe()), list(qframe())) -> list(qframe()).
live_frames(C, Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fs),
            case F of
                {fstream, Sid, _, _, _} -> case (maps:is_key(Sid, qconn_streams(C)) andalso
                    al_truthy(qstream_tx_reset(maps:get(Sid, qconn_streams(C), nil)))) of
                    true -> live_frames(C, al_cdr(Fs), Acc);
                    false -> live_frames(C, al_cdr(Fs), al_cons(F, Acc))
                end;
                _ -> live_frames(C, al_cdr(Fs), al_cons(F, Acc))
            end
    end.

%% Requeue the retransmittable frames of a lost packet ahead of other queued frames in space i.
% local
% -spec requeue(qconn(), integer(), qsent(qframe())) -> qconn().
requeue(C, I, P) ->
    Fs = live_frames(C, retx_frames(qsent_frames(P), nil), nil),
    Sp = cspace(C, I),
    Cnt = qconn_cnt(C),
    qconn_with_cnt(
        cset(C, I, qspace_with_pending(Sp, (Fs ++ qspace_pending(Sp)))),
        qcnt_with_retx(Cnt, al_wrap((qcnt_retx(Cnt) + al_len(Fs))))
    ).

%% Process each newly acknowledged packet of space i, in descending packet number order.
% local
% -spec ack_each(qconn(), integer(), list(qsent(qframe())), integer()) -> qconn().
ack_each(C, I, Ps, Now) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> C;
        false ->
            Sp = cspace(C, I),
            P = al_car(Ps),
            C1 = cset(C, I, qspace_with_sent(Sp, sn_del(qspace_sent(Sp), qsent_pn(P)))),
            ack_each(qconn_with_cc(C1, acr_quic_cc:cubic_on_ack(qconn_cc(C1), P, Now)), I, al_cdr(Ps), Now)
    end.

%% Declare packets lost: release in-flight bytes, requeue their frames and react once to congestion.
% local
% -spec declare_lost(qconn(), integer(), list(qsent(qframe())), integer(), integer()) -> qconn().
declare_lost(C, I, Ps, Latest, Now) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> qconn_with_cc(C, acr_quic_cc:cubic_on_loss(qconn_cc(C), Latest, Now));
        false ->
            Sp = cspace(C, I),
            P = al_car(Ps),
            C1 = cset(C, I, qspace_with_sent(Sp, sn_del(qspace_sent(Sp), qsent_pn(P)))),
            Cc = qconn_cc(C1),
            Cnt = qconn_cnt(C1),
            C2 = qconn_with_cnt(
                qconn_with_cc(C1, qcong_with_bif(Cc, imax(0, al_wrap((qcong_bif(Cc) - qsent_size(P)))))),
                qcnt_with_lost(Cnt, al_wrap((qcnt_lost(Cnt) + 1)))
            ),
            declare_lost(requeue(C2, I, P), I, al_cdr(Ps), imax(Latest, qsent_time(P)), Now)
    end.

%% In-flight packets of space i numbered below its largest acknowledged packet, descending: the only
%% candidates for loss and time-threshold deadlines.
% local
% -spec below_largest_acked(qspace()) -> list().
below_largest_acked(Sp) ->
    Result_1 = sn_range_desc(qspace_sent(Sp), -1, al_wrap((qspace_largest_acked(Sp) - 1)), nil),
    al_assert(al_truthy(qsent(qframe)), "ensures"),
    Result_1.

%% Run packet- and time-threshold loss detection on space i.
% local
% -spec detect_loss(qconn(), integer(), integer()) -> qconn().
detect_loss(C, I, Now) ->
    Sp = cspace(C, I),
    La = qspace_largest_acked(Sp),
    case (La < 0) of
        true -> C;
        false ->
            Lost = lost_packets(below_largest_acked(Sp), La, al_wrap((Now - loss_delay(qconn_cc(C)))), nil),
            case (Lost =:= nil orelse Lost =:= []) of
                true -> C;
                false -> declare_lost(C, I, Lost, 0, Now)
            end
    end.

%% Handle an ACK frame for space i: release acked packets, sample RTT, then detect losses.
% local
% -spec on_ack(qconn(), integer(), list({integer(), integer()}), integer()) -> qconn().
on_ack(C, I, Rs, Now) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> fail(C, 7, "empty ACK ranges");
        false -> on_ack_ne(C, I, Rs, Now)
    end.

%% on-ack body for a non-empty range list.
% local
% -spec on_ack_ne(qconn(), integer(), list({integer(), integer()}), integer()) -> qconn().
on_ack_ne(C, I, Rs, Now) ->
    Sp = cspace(C, I),
    Largest = al_car(al_car(Rs)),
    case (Largest >= qspace_next_pn(Sp)) of
        true -> fail(C, 10, "ACK of unsent packet");
        false ->
            Sent = qspace_sent(Sp),
            Acked = acked_packets(Sent, Rs),
            case (Acked =:= nil orelse Acked =:= []) of
                true -> C;
                false ->
                    C1 = ack_each(C, I, Acked, Now),
                    Lp = sn_get(Sent, Largest),
                    C2 = case (Lp =:= nil orelse Lp =:= []) of
                        true -> C1;
                        false -> qconn_with_cc(C1, acr_quic_cc:cubic_rtt_update(qconn_cc(C1), al_wrap((Now - qsent_time(Lp)))))
                    end,
                    Sp2 = cspace(C2, I),
                    C3 = cset(C2, I, qspace_with_largest_acked(Sp2, imax(Largest, qspace_largest_acked(Sp2)))),
                    C4 = qconn_with_cc(C3, qcong_with_pto_count(qconn_cc(C3), 0)),
                    detect_loss(C4, I, Now)
            end
    end.

%% Earliest time-threshold loss deadline for space i, or -1.
% local
% -spec loss_deadline(qconn(), integer()) -> integer().
loss_deadline(C, I) ->
    loss_deadline_loop(below_largest_acked(cspace(C, I)), loss_delay(qconn_cc(C)), -1).

%% PTO deadline for space i (backoff 2^pto-count), or -1 when nothing is in flight.
% local
% -spec pto_deadline(qconn(), integer()) -> integer().
pto_deadline(C, I) ->
    Sp = cspace(C, I),
    Ls = sn_tmax(qspace_sent(Sp)),
    case ((Ls < 0) orelse (not al_truthy(keys_ok(qspace_tx(Sp))))) of
        true -> -1;
        false -> al_wrap((Ls + al_wrap((pto_period(qconn_cc(C), I) * al_wrap((1 bsl (imin(10, qcong_pto_count(qconn_cc(C))) band 63)))))))
    end.

%% Earliest PTO deadline across spaces.
% local
% -spec pto_any(qconn()) -> integer().
pto_any(C) ->
    dl_min(pto_deadline(C, 0), dl_min(pto_deadline(C, 1), pto_deadline(C, 2))).

%% Requeue the oldest in-flight packet of space i as a probe (counted as lost, without a cwnd cut).
% local
% -spec probe_space(qconn(), integer()) -> qconn().
probe_space(C, I) ->
    Sp = cspace(C, I),
    P = sn_min(qspace_sent(Sp)),
    case ((P =:= nil orelse P =:= []) orelse (not al_truthy(keys_ok(qspace_tx(Sp))))) of
        true -> C;
        false ->
            C1 = cset(C, I, qspace_with_sent(Sp, sn_drop_min(qspace_sent(Sp)))),
            Cc = qconn_cc(C1),
            requeue(
                qconn_with_cc(C1, qcong_with_bif(Cc, imax(0, al_wrap((qcong_bif(Cc) - qsent_size(P)))))),
                I,
                P
            )
    end.

%% PTO expiry: back off and send up to two probe packets that bypass the congestion window.
% local
% -spec on_pto(qconn()) -> qconn().
on_pto(C) ->
    C1 = probe_space(probe_space(probe_space(C, 0), 1), 2),
    Cc = qconn_cc(C1),
    qconn_with_cc(
        C1,
        qcong_with_probes(qcong_with_pto_count(Cc, al_wrap((qcong_pto_count(Cc) + 1))), 2)
    ).

%% True when sid was initiated by this endpoint.
% local
% -spec local_sid(qconn(), integer()) -> boolean().
local_sid(C, Sid) ->
    ((Sid band 1) =:= case al_truthy(qconn_client(C)) of
    true -> 0;
    false -> 1
end).

%% Replace stream sid.
% local
% -spec put_stream(qconn(), qstream()) -> qconn().
put_stream(C, St) ->
    qconn_with_streams(C, al_put(qconn_streams(C), qstream_id(St), St)).

%% Append sid to the round-robin send queue unless already present.
% local
% -spec enqueue_send(qconn(), integer()) -> qconn().
enqueue_send(C, Sid) ->
    case al_truthy(member(Sid, qconn_sendq(C))) of
        true -> C;
        false -> qconn_with_sendq(C, (qconn_sendq(C) ++ [Sid]))
    end.

%% Re-enqueue every stream with pending data (after a MAX_DATA credit increase).
% local
% -spec enqueue_all(qconn(), list(integer())) -> qconn().
enqueue_all(C, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> C;
        false ->
            enqueue_all(
                case al_truthy(stream_sendable(maps:get(al_car(Ks), qconn_streams(C), nil))) of
                    true -> enqueue_send(C, al_car(Ks));
                    false -> C
                end,
                al_cdr(Ks)
            )
    end.

%% Implicitly open peer streams of one type with indices from..to (RFC 9000 Section 3.2).
% local
% -spec open_peer_streams(qconn(), boolean(), integer(), integer()) -> qconn().
open_peer_streams(C, Uni, From, To) ->
    case (From > To) of
        true ->
            Fl = qconn_flow(C),
            qconn_with_flow(
                C,
                case al_truthy(Uni) of
                    true -> qflow_with_peer_uni_count(Fl, al_wrap((To + 1)));
                    false -> qflow_with_peer_bidi_count(Fl, al_wrap((To + 1)))
                end
            );
        false ->
            Fl_1 = qconn_flow(C),
            Sid = al_wrap((al_wrap((From * 4)) + al_wrap((case al_truthy(qconn_client(C)) of
    true -> 1;
    false -> 0
end + case al_truthy(Uni) of
    true -> 2;
    false -> 0
end)))),
            St = new_stream(
                Sid,
                case al_truthy(Uni) of
                    true -> 0;
                    false -> qflow_peer_sd_bl(Fl_1)
                end,
                quicconfig_max_stream_data(qconn_cfg(C))
            ),
            open_peer_streams(
                qconn_with_new_streams(put_stream(C, St), (qconn_new_streams(C) ++ [Sid])),
                Uni,
                al_wrap((From + 1)),
                To
            )
    end.

%% Garbage collect a stream once both directions are finished; peer streams return MAX_STREAMS credit.
% local
% -spec maybe_gc(qconn(), integer()) -> qconn().
maybe_gc(C, Sid) ->
    case (not maps:is_key(Sid, qconn_streams(C))) of
        true -> C;
        false ->
            St = maps:get(Sid, qconn_streams(C), nil),
            Local = local_sid(C, Sid),
            Uni = uni_sid(Sid),
            RxDone = case case al_truthy(Uni) of true -> Local; false -> nil end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case qstream_fin_delivered(St) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            (qstream_rx_reset(St) >= 0)
                    end
            end,
            TxDone = case case al_truthy(Uni) of true -> (not al_truthy(Local)); false -> nil end of
                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                _ ->
                    case qstream_tx_reset(St) of
                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                        _ ->
                            case al_truthy(qstream_tx_fin_sent(St)) of
                                true ->
                                    (al_len(qstream_tx_buf(St)) =:= 0);
                                false -> nil
                            end
                    end
            end,
            case (not (al_truthy(RxDone) andalso al_truthy(TxDone))) of
                true -> C;
                false ->
                    C1 = qconn_with_new_streams(
                        qconn_with_streams(C, maps:remove(Sid, qconn_streams(C))),
                        drop_sid(qconn_new_streams(C), Sid, nil)
                    ),
                    case al_truthy(Local) of
                        true -> C1;
                        false -> credit_streams(C1, Uni)
                    end
            end
    end.

%% Count a closed peer stream and raise MAX_STREAMS when half the window has been used.
% local
% -spec credit_streams(qconn(), boolean()) -> qconn().
credit_streams(C, Uni) ->
    R = flow_credit_streams(qconn_flow(C), quicconfig_max_streams(qconn_cfg(C)), Uni),
    C1 = qconn_with_flow(C, al_car(R)),
    case (al_cdr(R) > 0) of
        true -> queue_frame(C1, 2, {fmaxstreams, (not al_truthy(Uni)), al_cdr(R)});
        false -> C1
    end.

%% Accept STREAM data for an existing stream with flow control and final size checks.
% local
% -spec stream_rx(qconn(), integer(), integer(), string(), boolean()) -> qconn().
stream_rx(C, Sid, Off, D, Fin) ->
    R = stream_rx_step(maps:get(Sid, qconn_streams(C), nil), qconn_flow(C), Off, D, Fin),
    case (streamrxres_err(R) >= 0) of
        true -> fail(C, streamrxres_err(R), streamrxres_msg(R));
        false -> qconn_with_flow(put_stream(C, streamrxres_st(R)), streamrxres_fl(R))
    end.

%% Validate a receive-side stream frame (STREAM, RESET_STREAM, STREAM_DATA_BLOCKED), implicitly opening peer streams.
% local
% -spec recv_part_frame(qconn(), integer(), string()) -> qconn().
recv_part_frame(C, Sid, What) ->
    Local = local_sid(C, Sid),
    Uni = uni_sid(Sid),
    Fl = qconn_flow(C),
    Idx = (Sid bsr 2),
    case (al_truthy(Local) andalso al_truthy(Uni)) of
        true -> fail(C, 5, (What ++ " on send-only stream"));
        false -> case maps:is_key(Sid, qconn_streams(C)) of
            true -> C;
            false -> case al_truthy(Local) of
                true -> case (Idx < qflow_next_bidi(Fl)) of
                    true -> C;
                    false -> fail(C, 5, (What ++ " on unopened stream"))
                end;
                false -> Cnt = case al_truthy(Uni) of
                    true -> qflow_peer_uni_count(Fl);
                    false -> qflow_peer_bidi_count(Fl)
                end,
                Lim = case al_truthy(Uni) of
                    true -> qflow_our_max_uni(Fl);
                    false -> qflow_our_max_bidi(Fl)
                end,
                case (Idx < Cnt) of
                    true -> C;
                    false -> case (Idx >= Lim) of
                        true -> fail(C, 4, "stream limit exceeded");
                        false -> open_peer_streams(C, Uni, Cnt, Idx)
                    end
                end
            end
        end
    end.

%% Route a STREAM frame, opening peer streams implicitly and enforcing direction and limits.
% local
% -spec on_stream(qconn(), integer(), integer(), string(), boolean()) -> qconn().
on_stream(C, Sid, Off, D, Fin) ->
    C1 = recv_part_frame(C, Sid, "STREAM"),
    case (al_truthy(conn_done(C1)) orelse (not maps:is_key(Sid, qconn_streams(C1)))) of
        true -> C1;
        false -> stream_rx(C1, Sid, Off, D, Fin)
    end.

%% RESET_STREAM from the peer: validate final size and flow limits (RFC 9000 Sections 4.5, 19.4),
%% drop buffered data, return credit and collect the stream once both directions are done.
% local
% -spec on_reset(qconn(), integer(), integer(), integer()) -> qconn().
on_reset(C, Sid, Code, Final) ->
    C1 = recv_part_frame(C, Sid, "RESET_STREAM"),
    case (al_truthy(conn_done(C1)) orelse (not maps:is_key(Sid, qconn_streams(C1)))) of
        true -> C1;
        false ->
            R = stream_reset_step(maps:get(Sid, qconn_streams(C1), nil), qconn_flow(C1), Code, Final),
            case (streamresetres_err(R) >= 0) of
                true -> fail(C1, streamresetres_err(R), streamresetres_msg(R));
                false -> case (streamresetres_credit(R) < 0) of
                    true -> C1;
                    false -> St2 = streamresetres_st(R),
                    C2 = qconn_with_flow(put_stream(C1, St2), streamresetres_fl(R)),
                    maybe_gc(consume_credit(C2, St2, streamresetres_credit(R)), Sid)
                end
            end
    end.

%% Abandon sending on a stream with RESET_STREAM carrying the bytes already sent as final size.
% local
% -spec reset_local(qconn(), integer(), integer()) -> qconn().
reset_local(C, Sid, Code) ->
    case (not maps:is_key(Sid, qconn_streams(C))) of
        true -> C;
        false ->
            St = maps:get(Sid, qconn_streams(C), nil),
            case (al_truthy(qstream_tx_reset(St)) orelse
                (al_truthy(uni_sid(Sid)) andalso (not al_truthy(local_sid(C, Sid))))) of
                true -> C;
                false ->
                    maybe_gc(
                        queue_frame(
                            put_stream(C, qstream_with_tx_buf(qstream_with_tx_reset(St, true), "")),
                            2,
                            {fresetstream, Sid, Code, qstream_tx_off(St)}
                        ),
                        Sid
                    )
            end
    end.

%% Apply a MAX_STREAM_DATA credit and wake the stream's sender.
% local
% -spec on_max_stream_data(qconn(), integer(), integer()) -> qconn().
on_max_stream_data(C, Sid, N) ->
    case (not maps:is_key(Sid, qconn_streams(C))) of
        true -> C;
        false ->
            St = maps:get(Sid, qconn_streams(C), nil),
            case (N =< qstream_tx_max(St)) of
                true -> C;
                false ->
                    C1 = put_stream(C, qstream_with_tx_max(St, N)),
                    case al_truthy(stream_sendable(St)) of
                        true -> enqueue_send(C1, Sid);
                        false -> C1
                    end
            end
    end.

%% Validate a STOP_SENDING or MAX_STREAM_DATA frame, both about our sending part of sid: a receive-only
%% (peer unidirectional) stream or an unopened local stream is STREAM_STATE_ERROR (RFC 9000 Sections
%% 19.5 and 19.10), and an unopened peer bidirectional stream is opened implicitly (Section 3.2).
% local
% -spec send_part_frame(qconn(), integer(), string()) -> qconn().
send_part_frame(C, Sid, What) ->
    Local = local_sid(C, Sid),
    Uni = uni_sid(Sid),
    Fl = qconn_flow(C),
    Idx = (Sid bsr 2),
    case (al_truthy(Uni) andalso (not al_truthy(Local))) of
        true -> fail(C, 5, (What ++ " on receive-only stream"));
        false -> case maps:is_key(Sid, qconn_streams(C)) of
            true -> C;
            false -> case al_truthy(Local) of
                true -> case (Idx < case al_truthy(Uni) of
                    true -> qflow_next_uni(Fl);
                    false -> qflow_next_bidi(Fl)
                end) of
                    true -> C;
                    false -> fail(C, 5, (What ++ " on unopened stream"))
                end;
                false -> case (Idx < qflow_peer_bidi_count(Fl)) of
                    true -> C;
                    false -> case (Idx >= qflow_our_max_bidi(Fl)) of
                        true -> fail(C, 4, "stream limit exceeded");
                        false -> open_peer_streams(C, nil, qflow_peer_bidi_count(Fl), Idx)
                    end
                end
            end
        end
    end.

%% Answer a PATH_CHALLENGE by prepending its PATH_RESPONSE (O(1), sent first) while fewer than
%% max-path-resps responses are queued.
% local
% -spec on_path_challenge(qconn(), string()) -> qconn().
on_path_challenge(C, D) ->
    case (qconn_path_resps(C) >= max_path_resps()) of
        true -> C;
        false ->
            Sp = cspace(C, 2),
            qconn_with_path_resps(
                cset(C, 2, qspace_with_pending(Sp, al_cons({fpathresponse, D}, qspace_pending(Sp)))),
                al_wrap((qconn_path_resps(C) + 1))
            )
    end.

%% Number of PATH_RESPONSE frames among fs.
% local
% -spec count_path_resps(list(qframe()), integer()) -> integer().
count_path_resps(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false ->
            count_path_resps(
                al_cdr(Fs),
                case al_car(Fs) of
                    {fpathresponse, _} -> al_wrap((Acc + 1));
                    _ -> Acc
                end
            )
    end.

%% Validate DATA_BLOCKED, STREAM_DATA_BLOCKED and STREAMS_BLOCKED (RFC 9000 Sections 19.12..19.14).
% local
% -spec on_blocked(qconn(), integer(), integer()) -> qconn().
on_blocked(C, Kind, Sid) ->
    case (Kind =:= 21) of
        true -> recv_part_frame(C, Sid, "STREAM_DATA_BLOCKED");
        false -> C
    end.

%% Queue RETIRE_CONNECTION_ID frames for sequence numbers retired by retire_prior_to.
% local
% -spec queue_retires(qconn(), list(integer())) -> qconn().
queue_retires(C, Seqs) ->
    case (Seqs =:= nil orelse Seqs =:= []) of
        true -> C;
        false -> queue_retires(queue_frame(C, 2, {fretireconnid, al_car(Seqs)}), al_cdr(Seqs))
    end.

%% Validate and apply a peer NEW_CONNECTION_ID frame (RFC 9000 Section 19.15).
% local
% -spec on_new_conn_id(qconn(), integer(), integer(), string(), string()) -> qconn().
on_new_conn_id(C, Seq, Ret, Cid, Tok) ->
    case ((Seq < 1) orelse
        (Ret < 0) orelse
        (Ret > Seq) orelse
        (al_len(Cid) < 1) orelse
        (al_len(Cid) > 20) orelse
        (not (al_len(Tok) =:= 16))) of
        true -> fail(C, 7, "invalid NEW_CONNECTION_ID");
        false ->
            R = acr_quic_cc:cids_on_peer_new(qconn_cids(C), qconn_dcid(C), Seq, Ret, Cid, Tok),
            C1 = qconn_with_dcid(qconn_with_cids(C, al_car(R)), al_car(al_cdr(R))),
            queue_retires(C1, al_cdr(al_cdr(R)))
    end.

%% Process an application-space-only frame.
% local
% -spec on_app_frame(qconn(), qframe()) -> qconn().
on_app_frame(C, F) ->
    case F of
        {fstream, Sid, Off, D, Fin} -> on_stream(C, Sid, Off, D, Fin);
        {fresetstream, Sid_1, Code, Final} -> on_reset(C, Sid_1, Code, Final);
        {fstopsending, Sid_2, Code_1} -> C1 = send_part_frame(C, Sid_2, "STOP_SENDING"),
        case al_truthy(conn_done(C1)) of
            true -> C1;
            false -> reset_local(C1, Sid_2, Code_1)
        end;
        {fmaxdata, N} -> Fl = qconn_flow(C),
        case (N =< qflow_peer_max_data(Fl)) of
            true -> C;
            false -> enqueue_all(qconn_with_flow(C, qflow_with_peer_max_data(Fl, N)), maps:keys(qconn_streams(C)))
        end;
        {fmaxstreamdata, Sid_3, N_1} -> C1_1 = send_part_frame(C, Sid_3, "MAX_STREAM_DATA"),
        case al_truthy(conn_done(C1_1)) of
            true -> C1_1;
            false -> on_max_stream_data(C1_1, Sid_3, N_1)
        end;
        {fmaxstreams, Bidi, N_2} -> Fl_1 = qconn_flow(C),
        Lim = imin(N_2, max_stream_count()),
        qconn_with_flow(
            C,
            case al_truthy(Bidi) of
                true -> qflow_with_peer_max_bidi(Fl_1, imax(Lim, qflow_peer_max_bidi(Fl_1)));
                false -> qflow_with_peer_max_uni(Fl_1, imax(Lim, qflow_peer_max_uni(Fl_1)))
            end
        );
        {fblocked, Kind, Sid_4, _} -> on_blocked(C, Kind, Sid_4);
        {fnewconnid, Seq, Ret, Cid, Tok} -> on_new_conn_id(C, Seq, Ret, Cid, Tok);
        {fretireconnid, Seq_1} -> R = acr_quic_cc:cids_retire_local(qconn_cids(C), Seq_1),
        case (not (al_cdr(R) =:= 0)) of
            true -> fail(C, 10, "invalid RETIRE_CONNECTION_ID");
            false -> qconn_with_cids(C, al_car(R))
        end;
        {fpathchallenge, D_1} -> on_path_challenge(C, D_1);
        {fpathresponse, D_2} -> case ((al_len(acr_quic_cc:qpath_challenge(qconn_path(C))) > 0) andalso
            (D_2 =:= acr_quic_cc:qpath_challenge(qconn_path(C)))) of
            true -> qconn_with_path(C, acr_quic_cc:path_clear(qconn_path(C)));
            false -> C
        end;
        {fnewtoken, _} -> case al_truthy(qconn_client(C)) of
            true -> C;
            false -> fail(C, 10, "NEW_TOKEN from client")
        end;
        {fhandshakedone} -> case al_truthy(qconn_client(C)) of
            true -> qconn_with_discard(C, (qconn_discard(C) bor 2));
            false -> fail(C, 10, "HANDSHAKE_DONE from client")
        end;
        _ -> C
    end.

%% Process one frame from space i.
% local
% -spec on_frame(qconn(), integer(), qframe(), integer()) -> qconn().
on_frame(C, I, F, Now) ->
    case F of
        {fpadding, _} -> C;
        {fping} -> C;
        {fack, _, Rs} -> on_ack(C, I, Rs, Now);
        {fcrypto, Off, D} -> on_crypto(C, I, Off, D);
        {fconnclose, App, Code, _, _} -> case (al_truthy(App) andalso (I < 2)) of
            true -> fail(C, 10, "application CONNECTION_CLOSE in handshake space");
            false -> qconn_with_peer_code(qconn_with_state(C, 3), Code)
        end;
        _ -> case (I < 2) of
            true -> fail(C, 10, "frame not permitted in handshake space");
            false -> on_app_frame(C, F)
        end
    end.

%% Process frames in order until an error or close.
% local
% -spec frames_loop(qconn(), integer(), list(qframe()), integer()) -> qconn().
frames_loop(C, I, Fs, Now) ->
    case ((Fs =:= nil orelse Fs =:= []) orelse al_truthy(conn_done(C))) of
        true -> C;
        false -> frames_loop(on_frame(C, I, al_car(Fs), Now), I, al_cdr(Fs), Now)
    end.

%% Record an authenticated packet and process its frames; a server treats an authenticated Handshake
%% packet as client address validation (RFC 9000 Section 8.1). Set reserved bits are PROTOCOL_VIOLATION
%% and a duplicate is only re-acknowledged when it is ack-eliciting and not below the replay floor.
% local
% -spec accept_packet(qconn(), integer(), qhdr(), qpacket(), integer()) -> qconn().
accept_packet(C, I, H, Up, Now) ->
    Sp = cspace(C, I),
    Pn = qpacket_pn(Up),
    Fs = quic_decode_frames(qpacket_payload(Up)),
    case al_truthy(reserved_set(qhdr_long(H), qpacket_first(Up))) of
        true -> fail(C, 10, "reserved header bits set");
        false -> case al_truthy(quic_pn_window_dup(qspace_rx_ranges(Sp), qspace_rx_floor(Sp), Pn)) of
            true -> case ((Pn >= qspace_rx_floor(Sp)) andalso
                (not (Fs =:= nil orelse Fs =:= [])) andalso
                al_truthy(frames_eliciting(Fs))) of
                true -> cset(C, I, qspace_with_ack_pending(Sp, true));
                false -> C
            end;
            false -> case (Fs =:= nil orelse Fs =:= []) of
                true -> fail(C, 7, "frame encoding error");
                false -> Win = quic_pn_window_add(qspace_rx_ranges(Sp), qspace_rx_floor(Sp), Pn),
                Sp2 = qspace_with_ack_pending(
                    qspace_with_largest_rx(
                        qspace_with_rx_floor(qspace_with_rx_ranges(Sp, al_car(Win)), al_cdr(Win)),
                        imax(Pn, qspace_largest_rx(Sp))
                    ),
                    case qspace_ack_pending(Sp) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            frames_eliciting(Fs)
                    end
                ),
                C1 = cset(C, I, Sp2),
                C2 = case (al_truthy(qconn_client(C1)) andalso (I < 2) andalso (qconn_dcid(C1) =:= qconn_odcid(C1))) of
                    true -> qconn_with_dcid(C1, qhdr_scid(H));
                    false -> C1
                end,
                Cnt = qconn_cnt(C2),
                C3 = qconn_with_last_rx(qconn_with_cnt(C2, qcnt_with_recv(Cnt, al_wrap((qcnt_recv(Cnt) + 1)))), Now),
                C3v = case (I =:= 1) of
                    true -> qconn_with_validated(C3, true);
                    false -> C3
                end,
                C4 = frames_loop(C3v, I, Fs, Now),
                case ((not al_truthy(qconn_client(C4))) andalso
                    (I =:= 1) andalso
                    al_truthy(keys_ok(qspace_tx(qconn_sp0(C4))))) of
                    true -> discard_space(C4, 0);
                    false -> C4
                end
            end
        end
    end.

%% Decrypt and process one packet (pkt starts at the packet; h parsed from it); a client drops server
%% Initials with a non-empty token (RFC 9000 Section 17.2.2).
% local
% -spec on_packet(qconn(), string(), qhdr(), integer()) -> qconn().
on_packet(C, Pkt, H, Now) ->
    I = case (not al_truthy(qhdr_long(H))) of
        true -> 2;
        false -> case (qhdr_ptype(H) =:= 0) of
            true -> 0;
            false -> case (qhdr_ptype(H) =:= 2) of
                true -> 1;
                false -> -1
            end
        end
    end,
    Dcid = qhdr_dcid(H),
    DcidOk = case acr_quic_cc:cids_has_local(qconn_cids(C), Dcid) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((not al_truthy(qconn_client(C))) andalso (I < 2) andalso (Dcid =:= qconn_odcid(C)))
    end,
    case ((I < 0) orelse
        (not al_truthy(DcidOk)) orelse
        (al_truthy(qconn_client(C)) andalso (I =:= 0) andalso (al_len(qhdr_token(H)) > 0))) of
        true -> C;
        false ->
            Sp = cspace(C, I),
            case ((I =:= 2) andalso (not al_truthy(qconn_client(C))) andalso (qconn_state(C) =:= 0)) of
                true -> case (al_len(qconn_early(C)) < 16) of
                    true -> qconn_with_early(C, (qconn_early(C) ++ [Pkt]));
                    false -> C
                end;
                false -> case al_truthy(keys_ok(qspace_rx(Sp))) of
                    true -> Up = unprotect_any(Pkt, H, qspace_rx(Sp), qspace_largest_rx(Sp)),
                    case (Up =:= nil orelse Up =:= []) of
                        true -> C;
                        false -> accept_packet(C, I, H, Up, Now)
                    end;
                    false -> C
                end
            end
    end.

%% Server: 1-RTT packets that arrived before the handshake completed.
% local
% -spec replay_early(qconn(), list(string()), integer()) -> qconn().
replay_early(C, Xs, Now) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_truthy(conn_done(C))) of
        true -> C;
        false ->
            H = quic_parse_header(al_car(Xs), 8),
            replay_early(
                case (H =:= nil orelse H =:= []) of
                    true -> C;
                    false -> on_packet(C, al_car(Xs), H, Now)
                end,
                al_cdr(Xs),
                Now
            )
    end.

%% Process every coalesced packet in a datagram; a packet that would not advance strictly past its
%% packet number offset (or past the datagram) ends processing, so the loop always terminates.
% local
% -spec pkt_loop(qconn(), string(), integer()) -> qconn().
pkt_loop(C, D, Now) ->
    case ((al_len(D) =:= 0) orelse al_truthy(conn_done(C))) of
        true -> C;
        false ->
            H = quic_parse_header(D, 8),
            case (H =:= nil orelse H =:= []) of
                true -> C;
                false ->
                    End = qhdr_end(H),
                    case ((End =< qhdr_pnoff(H)) orelse (End =< 0) orelse (End > al_len(D))) of
                        true -> C;
                        false -> pkt_loop(on_packet(C, al_sub(D, 0, End), H, Now), al_sub(D, End, al_len(D)), Now)
                    end
            end
    end.

%% Find a PATH_RESPONSE matching want in fs.
% local
% -spec has_path_resp(list(qframe()), string()) -> boolean().
has_path_resp(Fs, Want) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false ->
            case al_car(Fs) of
                {fpathresponse, D} -> case (D =:= Want) of
                    true -> true;
                    false -> has_path_resp(al_cdr(Fs), Want)
                end;
                _ -> has_path_resp(al_cdr(Fs), Want)
            end
    end.

%% Extract the first PATH_CHALLENGE token in fs, or "".
% local
% -spec first_path_chal(list(qframe())) -> string().
first_path_chal(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> "";
        false ->
            case al_car(Fs) of
                {fpathchallenge, D} -> D;
                _ -> first_path_chal(al_cdr(Fs))
            end
    end.

%% Handle an authenticated 1-RTT datagram from a new peer address (RFC 9000 Section 9):
%% drop unauthenticated or replayed (duplicate PN) packets before touching candidate state, promote on
%% matching PATH_RESPONSE (resetting CC/RTT on IP change per Section 9.4), else probe padded to 1200 B
%% when the 3x anti-amplification budget allows (RFC 9000 Section 8.2.1).
% local
% -spec on_mig_dgram(qconn(), string(), string(), integer(), integer()) -> qconn().
on_mig_dgram(C, D, Ip, Port, Now) ->
    case (not (qconn_state(C) =:= 1)) of
        true -> C;
        false ->
            H = quic_parse_header(D, 8),
            case ((H =:= nil orelse H =:= []) orelse
                al_truthy(qhdr_long(H)) orelse
                (not al_truthy(acr_quic_cc:cids_has_local(qconn_cids(C), qhdr_dcid(H)))) orelse
                (not al_truthy(keys_ok(qspace_rx(qconn_sp2(C)))))) of
                true -> C;
                false ->
                    Sp2 = qconn_sp2(C),
                    Up = quic_unprotect(D, H, qspace_rx(Sp2), qspace_largest_rx(Sp2)),
                    case ((Up =:= nil orelse Up =:= []) orelse
                        al_truthy(quic_pn_window_dup(qspace_rx_ranges(Sp2), qspace_rx_floor(Sp2), qpacket_pn(Up)))) of
                        true -> C;
                        false ->
                            Fs = quic_decode_frames(qpacket_payload(Up)),
                            case (Fs =:= nil orelse Fs =:= []) of
                                true -> C;
                                false ->
                                    P0 = qconn_path(C),
                                    case ((Ip =:= acr_quic_cc:qpath_ip(P0)) andalso
                                        (Port =:= acr_quic_cc:qpath_port(P0)) andalso
                                        (al_len(acr_quic_cc:qpath_challenge(P0)) > 0) andalso
                                        al_truthy(has_path_resp(Fs, acr_quic_cc:qpath_challenge(P0)))) of
                                        true ->
                                            C1 = qconn_with_cc(C, acr_quic_cc:cubic_on_path_change(qconn_cc(C), qconn_ip(C), Ip)),
                                            accept_packet(
                                                qconn_with_path(qconn_with_port(qconn_with_ip(C1, Ip), Port), acr_quic_cc:path_clear(P0)),
                                                2,
                                                H,
                                                Up,
                                                Now
                                            );
                                        false ->
                                            P1 = acr_quic_cc:path_start_probe(P0, Ip, Port, al_len(D), Now),
                                            Chal = acr_quic_cc:qpath_challenge(P1),
                                            Rchal = first_path_chal(Fs),
                                            Pfs = case (al_len(Rchal) > 0) of
                                                true -> [{fpathresponse, Rchal}, {fpathchallenge, Chal}];
                                                false -> [{fpathchallenge, Chal}]
                                            end,
                                            Pn = qspace_next_pn(Sp2),
                                            La = qspace_largest_acked(Sp2),
                                            Raw = quic_encode_frames(Pfs),
                                            Pl = case al_truthy(acr_quic_cc:path_amp_ok(P1, 1200)) of
                                                true -> pad_short_1200(Raw, al_len(qconn_dcid(C)), Pn, La);
                                                false -> Raw
                                            end,
                                            Ppkt = quic_protect_short(qconn_dcid(C), Pn, La, Pl, qspace_tx(Sp2)),
                                            Ok = acr_quic_cc:path_amp_ok(P1, al_len(Ppkt)),
                                            P2 = case al_truthy(Ok) of
                                                true -> acr_quic_cc:qpath_with_probe(acr_quic_cc:path_add_tx(P1, al_len(Ppkt)), Ppkt);
                                                false -> P1
                                            end,
                                            C1_1 = case al_truthy(Ok) of
                                                true -> cset(C, 2, qspace_with_next_pn(Sp2, al_wrap((Pn + 1))));
                                                false -> C
                                            end,
                                            accept_packet(qconn_with_path(C1_1, P2), 2, H, Up, Now)
                                    end
                            end
                    end
            end
    end.

%% Entry point for a datagram from the network; closing connections answer with CONNECTION_CLOSE.
% local
% -spec on_dgram(qconn(), string(), string(), integer(), integer()) -> qconn().
on_dgram(C, D, Ip, Port, Now) ->
    case (not ((Ip =:= qconn_ip(C)) andalso (Port =:= qconn_port(C)))) of
        true -> on_mig_dgram(C, D, Ip, Port, Now);
        false -> case (qconn_state(C) =:= 2) of
            true -> C1 = qconn_with_rx_bytes(C, al_wrap((qconn_rx_bytes(C) + al_len(D)))),
            case (qconn_close_resends(C1) < 3) of
                true -> qconn_with_close_due(C1, true);
                false -> C1
            end;
            false -> case (qconn_state(C) =:= 3) of
                true -> C;
                false -> C1_1 = pkt_loop(qconn_with_rx_bytes(C, al_wrap((qconn_rx_bytes(C) + al_len(D)))), D, Now),
                case ((qconn_state(C1_1) =:= 1) andalso
                    (not al_truthy(qconn_client(C1_1))) andalso
                    (not al_null(qconn_early(C1_1)))) of
                    true -> replay_early(qconn_with_early(C1_1, nil), qconn_early(C1_1), Now);
                    false -> C1_1
                end
            end
        end
    end.

%% Process a batch of datagrams returned by udp-recv-batch.
% local
% -spec on_dgrams(qconn(), list({string(), {string(), list(integer())}}), integer()) -> qconn().
on_dgrams(C, Ds, Now) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> C;
        false ->
            It = al_car(Ds),
            on_dgrams(
                on_dgram(C, al_car(It), al_car(al_cdr(It)), al_car(al_cdr(al_cdr(It))), Now),
                al_cdr(Ds),
                Now
            )
    end.

%% Test hook: process frames as the payload of one packet in space i of a fresh connection (space 2
%% starts established) and report (err-code close-space streams rx-data buffered-bytes chunks
%% contiguous-offset accept-queue app-pending rx-max-data).
% -spec quic_debug_frames(quicconfig(), boolean(), integer(), list(qframe())) -> list(integer()).
quic_debug_frames(Cfg, Client, I, Fs) ->
    C0 = new_conn(
        Client,
        -1,
        "",
        0,
        "peerscid",
        "ourscid1",
        "origdcid",
        Cfg,
        sha256("acr_quic debug"),
        0,
        nil,
        0,
        nil,
        nil
    ),
    C = frames_loop(
        case (I =:= 2) of
            true -> qconn_with_state(C0, 1);
            false -> C0
        end,
        I,
        Fs,
        0
    ),
    Sp = cspace(C, I),
    Cr = qspace_crypto_rx(Sp),
    Tot = stream_totals_map(qconn_streams(C), maps:keys(qconn_streams(C)), 0, 0, 0),
    [
        qconn_err_code(C),
        close_space(C),
        al_len(qconn_streams(C)),
        qflow_rx_data(qconn_flow(C)),
        al_wrap((al_nth(0, Tot) + ck_bytes(Cr))),
        al_wrap((al_nth(1, Tot) + ck_count(Cr))),
        al_wrap((al_nth(2, Tot) + qspace_crypto_rx_off(Sp))),
        al_len(qconn_new_streams(C)),
        al_len(qspace_pending(qconn_sp2(C))),
        qflow_rx_max_data(qconn_flow(C))
    ].

%% Feed datagrams into conn (from its peer address) one at a time, recording (err-code ack-pending recv)
%% after each and clearing ack-pending as a flush would.
% local
% -spec debug_dgrams_loop(qconn(), integer(), list(string()), list(list(integer()))) -> list(list(integer())).
debug_dgrams_loop(C, I, Ds, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> lists:reverse(Acc);
        false ->
            C1 = on_dgram(C, al_car(Ds), qconn_ip(C), qconn_port(C), 0),
            Sp = cspace(C1, I),
            debug_dgrams_loop(
                cset(C1, I, qspace_with_ack_pending(Sp, nil)),
                I,
                al_cdr(Ds),
                al_cons([
                    qconn_err_code(C1),
                    case al_truthy(qspace_ack_pending(Sp)) of
                        true -> 1;
                        false -> 0
                    end,
                    qcnt_recv(qconn_cnt(C1))
                ], Acc)
            )
    end.

%% Test hook: run raw datagrams through the receive path of a fresh connection (scid "ourscid1",
%% original DCID "origdcid", Initial keys only) and report (err-code ack-pending recv-count) of space i
%% after each datagram.
% -spec quic_debug_dgrams(quicconfig(), boolean(), integer(), list(string())) -> list(list(integer())).
quic_debug_dgrams(Cfg, Client, I, Ds) ->
    debug_dgrams_loop(
        new_conn(
            Client,
            -1,
            "",
            0,
            "peerscid",
            "ourscid1",
            "origdcid",
            Cfg,
            sha256("acr_quic debug"),
            0,
            nil,
            0,
            nil,
            nil
        ),
        I,
        Ds,
        nil
    ).

%% Packets pn, pn+step, ... below hi added to st: packet pn has 1000 + 50 * (pn mod 5) bytes, was sent at
%% time 10 + pn and carries MAX_DATA pn.
% local
% -spec debug_sent(integer(), integer(), integer(), senttree(qframe())) -> senttree(qframe()).
debug_sent(Pn, Hi, Step, St) ->
    case (Pn >= Hi) of
        true -> St;
        false ->
            debug_sent(
                al_wrap((Pn + Step)),
                Hi,
                Step,
                sn_put(
                    St,
                    make_qsent(
                        Pn,
                        al_wrap((10 + Pn)),
                        al_wrap((1000 + al_wrap((50 * al_mod(Pn, 5))))),
                        [{fmaxdata, Pn}]
                    )
                )
            )
    end.

%% Order-sensitive digest of queued MAX_DATA frames: the sum of (position + 1) * limit.
% local
% -spec pending_digest(list(qframe()), integer(), integer()) -> integer().
pending_digest(Fs, I, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false ->
            pending_digest(
                al_cdr(Fs),
                al_wrap((I + 1)),
                case al_car(Fs) of
                    {fmaxdata, V} -> al_wrap((Acc + al_wrap((al_wrap((I + 1)) * V))));
                    _ -> Acc
                end
            )
    end.

%% Run k PTO expiries.
% local
% -spec debug_ptos(qconn(), integer()) -> qconn().
debug_ptos(C, K) ->
    case (K =< 0) of
        true -> C;
        false -> debug_ptos(on_pto(C), al_wrap((K - 1)))
    end.

%% Test hook: an established connection with application keys whose application space has packets 0,
%% step, 2*step, ... below n in flight (see debug-sent; the next packet number is n) processes frames as
%% the payload of one packet at time now, then runs ptos PTO expiries. Reports (err-code in-flight
%% bytes-in-flight largest-acked cwnd lost queued-frames pn-sum loss-deadline pto-deadline queued-digest)
%% of that space, pn-sum being the sum of the packet numbers still in flight.
% -spec quic_debug_acks(quicconfig(), integer(), integer(), list(qframe()), integer(), integer()) -> list(integer()).
quic_debug_acks(Cfg, N, Step, Fs, Now, Ptos) ->
    K = quic_derive_keys(sha256("acr_quic debug acks")),
    C0 = install_keys(
        qconn_with_state(
            new_conn(
                nil,
                -1,
                "",
                0,
                "peerscid",
                "ourscid1",
                "origdcid",
                Cfg,
                sha256("acr_quic debug"),
                0,
                nil,
                0,
                nil,
                nil
            ),
            1
        ),
        2,
        K,
        K
    ),
    Sp = cspace(C0, 2),
    Sent = debug_sent(0, N, imax(Step, 1), sntip()),
    C1 = qconn_with_cc(
        cset(C0, 2, qspace_with_next_pn(qspace_with_sent(Sp, Sent), N)),
        qcong_with_bif(qconn_cc(C0), sent_bytes(sn_all(Sent, nil), 0))
    ),
    C = debug_ptos(frames_loop(C1, 2, Fs, Now), Ptos),
    Sp2 = cspace(C, 2),
    Left = sn_all(qspace_sent(Sp2), nil),
    [
        qconn_err_code(C),
        al_len(Left),
        qcong_bif(qconn_cc(C)),
        qspace_largest_acked(Sp2),
        qcong_cwnd(qconn_cc(C)),
        qcnt_lost(qconn_cnt(C)),
        al_len(qspace_pending(Sp2)),
        pn_sum(Left, 0),
        loss_deadline(C, 2),
        pto_deadline(C, 2),
        pending_digest(qspace_pending(Sp2), 0, 0)
    ].

%% Feed (dgram . (ip . port)) migration test datagrams into c.
% local
% -spec debug_mig_loop(qconn(), list({string(), {string(), integer()}}), integer()) -> qconn().
debug_mig_loop(C, Ds, Now) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> C;
        false ->
            X = al_car(Ds),
            debug_mig_loop(
                on_dgram(C, al_car(X), al_car(al_cdr(X)), al_cdr(al_cdr(X)), Now),
                al_cdr(Ds),
                al_wrap((Now + 1000))
            )
    end.

%% Test hook: run 1-RTT migration datagrams against an established connection seeded with seed
%% (peer 10.0.0.1:4433, cwnd=60000, srtt=20ms) and return (ip port cwnd srtt challenge probe-len).
% -spec quic_debug_mig(quicconfig(), string(), list({string(), {string(), integer()}})) -> list(string()).
quic_debug_mig(Cfg, Seed, Ds) ->
    K = quic_derive_keys(sha256("acr_quic debug mig")),
    Cc0 = qcong_with_srtt(qcong_with_cwnd(acr_quic_cc:cubic_new_cong(), 60000), 20000000),
    C0 = qconn_with_cc(
        install_keys(
            qconn_with_state(
                new_conn(
                    nil,
                    -1,
                    "10.0.0.1",
                    4433,
                    "peerscid",
                    "ourscid1",
                    "origdcid",
                    Cfg,
                    Seed,
                    0,
                    nil,
                    0,
                    nil,
                    nil
                ),
                1
            ),
            2,
            K,
            K
        ),
        Cc0
    ),
    C = debug_mig_loop(C0, Ds, 1000),
    [
        qconn_ip(C),
        al_str(qconn_port(C)),
        al_str(qcong_cwnd(qconn_cc(C))),
        al_str(qcong_srtt(qconn_cc(C))),
        acr_quic_cc:qpath_challenge(qconn_path(C)),
        al_str(al_len(acr_quic_cc:qpath_probe(qconn_path(C))))
    ].

%% ACK frame for the received ranges of a space.
% local
% -spec make_ack(qspace()) -> qframe().
make_ack(Sp) ->
    {fack, 0, take_ranges(qspace_rx_ranges(Sp), 16, nil)}.

%% Take queued frames in order while they fit in room bytes; returns (taken-reversed . rest).
% local
% -spec take_pending(list(qframe()), integer(), list(qframe())) -> {list(qframe()), list(qframe())}.
take_pending(Fs, Room, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> [Acc];
        false ->
            N = al_len(quic_encode_frame(al_car(Fs))),
            case (N > Room) of
                true -> al_cons(Acc, Fs);
                false -> take_pending(al_cdr(Fs), al_wrap((Room - N)), al_cons(al_car(Fs), Acc))
            end
    end.

%% Fill room bytes with STREAM frames round-robin across streams, honouring stream and connection
%% credit; flow-blocked streams leave the queue until a MAX_DATA or MAX_STREAM_DATA arrives.
% local
% -spec fill_streams(qconn(), integer(), list(qframe()), integer()) -> {qconn(), list(qframe())}.
fill_streams(C, Room, Acc, Tries) ->
    Q = qconn_sendq(C),
    case ((Q =:= nil orelse Q =:= []) orelse (Room < 48) orelse (Tries > 64)) of
        true -> al_cons(C, Acc);
        false ->
            Sid = al_car(Q),
            Rest = al_cdr(Q),
            case (not maps:is_key(Sid, qconn_streams(C))) of
                true -> fill_streams(qconn_with_sendq(C, Rest), Room, Acc, Tries);
                false ->
                    St = maps:get(Sid, qconn_streams(C), nil),
                    Fl = qconn_flow(C),
                    Buf = qstream_tx_buf(St),
                    Blen = al_len(Buf),
                    Off = qstream_tx_off(St),
                    Hdr = al_wrap((3 + al_wrap((quic_vlq_len(Sid) + quic_vlq_len(Off))))),
                    Credit = imin(al_wrap((qstream_tx_max(St) - Off)), al_wrap((qflow_peer_max_data(Fl) - qflow_tx_data(Fl)))),
                    N = imax(0, imin(imin(Blen, Credit), imin(1000, al_wrap((Room - Hdr))))),
                    FinNow = case al_truthy(qstream_tx_fin(St)) of
                        true ->
                            ((not al_truthy(qstream_tx_fin_sent(St))) andalso (N =:= Blen));
                        false -> nil
                    end,
                    case (al_truthy(qstream_tx_reset(St)) orelse ((N =:= 0) andalso (not al_truthy(FinNow)))) of
                        true -> fill_streams(qconn_with_sendq(C, Rest), Room, Acc, al_wrap((Tries + 1)));
                        false ->
                            St2 = qstream_with_tx_fin_sent(
                                qstream_with_tx_off(qstream_with_tx_buf(St, al_sub(Buf, N, Blen)), al_wrap((Off + N))),
                                case qstream_tx_fin_sent(St) of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        FinNow
                                end
                            ),
                            More = stream_sendable(St2),
                            C1 = qconn_with_flow(
                                qconn_with_sendq(
                                    put_stream(C, St2),
                                    case al_truthy(More) of
                                        true -> (Rest ++ [Sid]);
                                        false -> Rest
                                    end
                                ),
                                qflow_with_tx_data(Fl, al_wrap((qflow_tx_data(Fl) + N)))
                            ),
                            C2 = case al_truthy(FinNow) of
                                true -> maybe_gc(C1, Sid);
                                false -> C1
                            end,
                            fill_streams(
                                C2,
                                al_wrap((Room - al_wrap((Hdr + N)))),
                                al_cons({fstream, Sid, Off, al_sub(Buf, 0, N), FinNow}, Acc),
                                Tries
                            )
                    end
            end
    end.

%% Choose the frames of the next packet in space i: ACK first, then queued frames, then stream data,
%% with ack-eliciting content limited by the congestion window unless PTO probes are owed.
% local
% -spec next_packet(qconn(), integer()) -> {qconn(), list(qframe())}.
next_packet(C, I) ->
    Sp = cspace(C, I),
    Cc = qconn_cc(C),
    Ack = case al_truthy(qspace_ack_pending(Sp)) of
        true -> [make_ack(Sp)];
        false -> nil
    end,
    Room = al_wrap((case (I =:= 2) of
    true -> 1140;
    false -> 1080
end - case (Ack =:= nil orelse Ack =:= []) of
    true -> 0;
    false -> al_len(quic_encode_frame(al_car(Ack)))
end)),
    Can = ((qcong_probes(Cc) > 0) orelse (al_wrap((qcong_bif(Cc) + 1200)) =< qcong_cwnd(Cc))),
    Sp1 = qspace_with_ack_pending(Sp, nil),
    case (not al_truthy(Can)) of
        true -> al_cons(cset(C, I, Sp1), Ack);
        false ->
            Tp = take_pending(qspace_pending(Sp1), Room, nil),
            Taken = al_car(Tp),
            Used = al_len(quic_encode_frames(Taken)),
            C0 = cset(C, I, qspace_with_pending(Sp1, al_cdr(Tp))),
            C1 = qconn_with_path_resps(C0, imax(0, al_wrap((qconn_path_resps(C0) - count_path_resps(Taken, 0))))),
            case ((I =:= 2) andalso (qconn_state(C) =:= 1)) of
                true ->
                    Fr = fill_streams(C1, al_wrap((Room - Used)), nil, 0),
                    al_cons(al_car(Fr), append(Ack, lists:reverse(Taken), lists:reverse(al_cdr(Fr))));
                false -> al_cons(C1, (Ack ++ lists:reverse(Taken)))
            end
    end.

%% True when fs contains PATH_CHALLENGE or PATH_RESPONSE (must be padded to 1200 B per RFC 9000 Section 8.2.1).
% local
% -spec has_path_frame(list(qframe())) -> boolean().
has_path_frame(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false ->
            case al_car(Fs) of
                {fpathchallenge, _} -> true;
                {fpathresponse, _} -> true;
                _ -> has_path_frame(al_cdr(Fs))
            end
    end.

%% Protect frames as the next packet of space i and return (updated-conn . wire-packet-or-empty-if-dropped).
% local
% -spec build_packet(qconn(), integer(), list(qframe()), integer()) -> {qconn(), string()}.
build_packet(C, I, Fs, Now) ->
    Sp = cspace(C, I),
    Pn = qspace_next_pn(Sp),
    La = qspace_largest_acked(Sp),
    Elic = frames_eliciting(Fs),
    Raw = quic_encode_frames(Fs),
    Payload = case (I =:= 0) of
        true -> pad_min(Raw, 1162);
        false -> case ((I =:= 2) andalso al_truthy(has_path_frame(Fs)) andalso al_truthy(amp_ok(C, 1200))) of
            true -> pad_short_1200(Raw, al_len(qconn_dcid(C)), Pn, La);
            false -> Raw
        end
    end,
    Pkt = case (I =:= 2) of
        true -> quic_protect_short(qconn_dcid(C), Pn, La, Payload, qspace_tx(Sp));
        false ->
            quic_protect_long(
                case (I =:= 0) of
                    true -> 0;
                    false -> 2
                end,
                qconn_dcid(C),
                qconn_scid(C),
                "",
                Pn,
                La,
                Payload,
                qspace_tx(Sp)
            )
    end,
    Cnt = qconn_cnt(C),
    App = case (I =:= 2) of true -> Elic; false -> nil end,
    Every = quicconfig_drop_every(qconn_cfg(C)),
    Drop = case al_truthy(App) of
        true ->
            ((Every > 0) andalso (al_mod(qcnt_app_elic(Cnt), Every) =:= al_wrap((Every - 1))));
        false -> nil
    end,
    Cc = qconn_cc(C),
    Sp2 = qspace_with_next_pn(
        case al_truthy(Elic) of
            true -> qspace_with_sent(Sp, sn_put(qspace_sent(Sp), make_qsent(Pn, Now, al_len(Pkt), Fs)));
            false -> Sp
        end,
        al_wrap((Pn + 1))
    ),
    Cc2 = case al_truthy(Elic) of
        true ->
            qcong_with_probes(
                qcong_with_bif(Cc, al_wrap((qcong_bif(Cc) + al_len(Pkt)))),
                imax(0, al_wrap((qcong_probes(Cc) - 1)))
            );
        false -> Cc
    end,
    Cnt2 = qcnt_with_dropped(
        qcnt_with_app_elic(
            qcnt_with_sent(Cnt, al_wrap((qcnt_sent(Cnt) + 1))),
            al_wrap((qcnt_app_elic(Cnt) + case al_truthy(App) of
                true -> 1;
                false -> 0
            end))
        ),
        al_wrap((qcnt_dropped(Cnt) + case al_truthy(Drop) of
            true -> 1;
            false -> 0
        end))
    ),
    al_cons(add_tx(qconn_with_cnt(qconn_with_cc(cset(C, I, Sp2), Cc2), Cnt2), al_len(Pkt)), case al_truthy(Drop) of
    true -> "";
    false -> Pkt
end).

%% Transmit a reversed packet list: direct sendto for 1 packet, sendmmsg(2) batch for 2+.
% local
% !caps: !io
% -spec tx_batch(qconn(), list(string())) -> integer().
tx_batch(C, Acc) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> 0;
        false -> case al_null(al_cdr(Acc)) of
            true -> acr_net:acr_udp_send_to_opt(qconn_fd(C), qconn_ip(C), qconn_port(C), al_car(Acc), 0),
            1;
            false -> acr_net:udp_send_batch(qconn_fd(C), qconn_ip(C), qconn_port(C), lists:reverse(Acc), 0)
        end
    end.

%% Collect packets for space i up to burst cap and transmit them via sendmmsg(2) batching.
% local
% !caps: !io
% -spec flush_batch(qconn(), integer(), integer(), integer(), integer(), list(string())) -> qconn().
flush_batch(C, I, Now, N, Lim, Acc) ->
    case ((N >= Lim) orelse
        (not al_truthy(keys_ok(qspace_tx(cspace(C, I))))) orelse
        (not al_truthy(amp_ok(C, max_pkt())))) of
        true ->
            tx_batch(C, Acc),
            C;
        false ->
            R = next_packet(C, I),
            Fs = al_cdr(R),
            case (Fs =:= nil orelse Fs =:= []) of
                true ->
                    tx_batch(al_car(R), Acc),
                    al_car(R);
                false ->
                    Bp = build_packet(al_car(R), I, Fs, Now),
                    flush_batch(
                        al_car(Bp),
                        I,
                        Now,
                        al_wrap((N + 1)),
                        Lim,
                        case (al_len(al_cdr(Bp)) > 0) of
                            true -> al_cons(al_cdr(Bp), Acc);
                            false -> Acc
                        end
                    )
            end
    end.

%% Send packets in space i honouring CUBIC paced burst cap and anti-amplification budget.
% local
% !caps: !io
% -spec flush_space(qconn(), integer(), integer(), integer()) -> qconn().
flush_space(C, I, Now, N) ->
    flush_batch(
        C,
        I,
        Now,
        N,
        case (I =:= 2) of
            true -> acr_quic_cc:cubic_burst_cap(qconn_cc(C));
            false -> 16
        end,
        nil
    ).

%% Send any pending migration PATH_CHALLENGE/PATH_RESPONSE probe to the candidate peer address.
% local
% !caps: !io
% -spec flush_mig_probe(qconn()) -> qconn().
flush_mig_probe(C) ->
    P = qconn_path(C),
    Pkt = acr_quic_cc:qpath_probe(P),
    case (al_len(Pkt) =:= 0) of
        true -> C;
        false ->
            acr_net:acr_udp_send_to_opt(qconn_fd(C), acr_quic_cc:qpath_ip(P), acr_quic_cc:qpath_port(P), Pkt, 0),
            qconn_with_path(C, acr_quic_cc:qpath_with_probe(P, ""))
    end.

%% Discard the spaces flagged by the handshake once their final ACKs went out.
% local
% -spec apply_discards(qconn()) -> qconn().
apply_discards(C) ->
    D = qconn_discard(C),
    C1 = case ((D band 1) =:= 1) of
        true -> discard_space(C, 0);
        false -> C
    end,
    C2 = case ((D band 2) =:= 2) of
        true -> discard_space(C1, 1);
        false -> C1
    end,
    qconn_with_discard(C2, 0).

%% Transmit everything that is ready in all spaces; closing connections only repeat their close.
% local
% !caps: !io
% -spec flush(qconn(), integer()) -> qconn().
flush(C, Now) ->
    case (qconn_state(C) =:= 3) of
        true -> C;
        false -> case (qconn_state(C) =:= 2) of
            true -> case (not al_truthy(qconn_close_due(C))) of
                true -> C;
                false -> case (not al_truthy(amp_ok(C, al_len(qconn_close_dgram(C))))) of
                    true -> qconn_with_close_due(C, nil);
                    false -> acr_net:acr_udp_send_to_opt(qconn_fd(C), qconn_ip(C), qconn_port(C), qconn_close_dgram(C), 0),
                    add_tx(
                        qconn_with_close_resends(qconn_with_close_due(C, nil), al_wrap((qconn_close_resends(C) + 1))),
                        al_len(qconn_close_dgram(C))
                    )
                end
            end;
            false -> apply_discards(flush_space(flush_space(flush_space(flush_mig_probe(C), 0, Now, 0), 1, Now, 0), 2, Now, 0))
        end
    end.

%% Highest space with send keys, preferring 1-RTT for application closes.
% local
% -spec close_space(qconn()) -> integer().
close_space(C) ->
    case al_truthy(keys_ok(qspace_tx(qconn_sp2(C)))) of
        true -> case (qconn_state(C) =:= 1) of
            true -> 2;
            false -> case al_truthy(keys_ok(qspace_tx(qconn_sp1(C)))) of
                true -> 1;
                false -> 2
            end
        end;
        false -> case al_truthy(keys_ok(qspace_tx(qconn_sp1(C)))) of
            true -> 1;
            false -> case al_truthy(keys_ok(qspace_tx(qconn_sp0(C)))) of
                true -> 0;
                false -> -1
            end
        end
    end.

%% Send CONNECTION_CLOSE immediately and enter the closing state; application errors are sent as
%% APPLICATION_ERROR (0x0c) outside 1-RTT (RFC 9000 Section 10.2.3).
% local
% !caps: !io
% -spec local_close(qconn(), boolean(), integer(), string(), integer()) -> qconn().
local_close(C, App, Code, Reason, Now) ->
    I = close_space(C),
    F = case (al_truthy(App) andalso (I =:= 2)) of
        true -> {fconnclose, true, Code, 0, Reason};
        false ->
            {fconnclose, nil, case al_truthy(App) of
    true -> 12;
    false -> Code
end, 0, Reason}
    end,
    Sp = case (I < 0) of
        true -> cspace(C, 0);
        false -> cspace(C, I)
    end,
    Pn = qspace_next_pn(Sp),
    La = qspace_largest_acked(Sp),
    Payload = case (I =:= 0) of
        true -> pad_min(quic_encode_frame(F), 1162);
        false -> quic_encode_frame(F)
    end,
    Pkt = case (I < 0) of
        true -> "";
        false -> case (I =:= 2) of
            true -> quic_protect_short(qconn_dcid(C), Pn, La, Payload, qspace_tx(Sp));
            false -> quic_protect_long(
                case (I =:= 0) of
                    true -> 0;
                    false -> 2
                end,
                qconn_dcid(C),
                qconn_scid(C),
                "",
                Pn,
                La,
                Payload,
                qspace_tx(Sp)
            )
        end
    end,
    Sendable = case (al_len(Pkt) > 0) of true -> amp_ok(C, al_len(Pkt)); false -> nil end,
    _S = case al_truthy(Sendable) of
        true -> acr_net:acr_udp_send_to_opt(qconn_fd(C), qconn_ip(C), qconn_port(C), Pkt, 0);
        false -> nil
    end,
    add_tx(
        qconn_with_local_code(qconn_with_close_dgram(qconn_with_state(C, 2), Pkt), Code),
        case al_truthy(Sendable) of
            true -> al_len(Pkt);
            false -> 0
        end
    ).

make_rdres(C, Status, Data, Fin) -> #rdres{c = C, status = Status, data = Data, fin = Fin}.
rdres_p(X) -> is_record(X, rdres).
rdres_c(#rdres{c = Val}) -> Val.
rdres_with_c(Rec, Val) -> Rec#rdres{c = Val}.
rdres_status(#rdres{status = Val}) -> Val.
rdres_with_status(Rec, Val) -> Rec#rdres{status = Val}.
rdres_data(#rdres{data = Val}) -> Val.
rdres_with_data(Rec, Val) -> Rec#rdres{data = Val}.
rdres_fin(#rdres{fin = Val}) -> Val.
rdres_with_fin(Rec, Val) -> Rec#rdres{fin = Val}.

%% Raise the stream and connection receive windows after the application consumed n bytes.
% local
% -spec consume_credit(qconn(), qstream(), integer()) -> qconn().
consume_credit(C, St, N) ->
    Cfg = qconn_cfg(C),
    R = flow_consume_credit(St, qconn_flow(C), quicconfig_max_stream_data(Cfg), quicconfig_max_data(Cfg), N),
    C1 = qconn_with_flow(put_stream(C, creditres_st(R)), creditres_fl(R)),
    C2 = case (creditres_smax(R) > 0) of
        true -> queue_frame(C1, 2, {fmaxstreamdata, qstream_id(St), creditres_smax(R)});
        false -> C1
    end,
    case (creditres_cmax(R) > 0) of
        true -> queue_frame(C2, 2, {fmaxdata, creditres_cmax(R)});
        false -> C2
    end.

%% Deliver everything readable on stream sid.
% local
% -spec read_ready(qconn(), integer()) -> rdres().
read_ready(C, Sid) ->
    case (not maps:is_key(Sid, qconn_streams(C))) of
        true -> make_rdres(C, 2, "", nil);
        false ->
            St = maps:get(Sid, qconn_streams(C), nil),
            Fin = ((qstream_rx_fin(St) >= 0) andalso (qstream_rx_off(St) =:= qstream_rx_fin(St))),
            case (qstream_rx_reset(St) >= 0) of
                true -> make_rdres(C, 2, "", nil);
                false -> case (qstream_rx_ready_len(St) > 0) of
                    true -> N = qstream_rx_ready_len(St),
                    Data = bytes_concat(lists:reverse(qstream_rx_ready(St))),
                    St2 = qstream_with_fin_delivered(qstream_with_rx_ready_len(qstream_with_rx_ready(St, nil), 0), Fin),
                    C1 = consume_credit(C, St2, N),
                    make_rdres(
                        case al_truthy(Fin) of
                            true -> maybe_gc(C1, Sid);
                            false -> C1
                        end,
                        1,
                        Data,
                        Fin
                    );
                    false -> case al_truthy(Fin) of
                        true -> make_rdres(maybe_gc(put_stream(C, qstream_with_fin_delivered(St, true)), Sid), 1, "", true);
                        false -> case (qconn_state(C) >= 2) of
                            true -> make_rdres(C, 2, "", nil);
                            false -> case (al_truthy(local_sid(C, Sid)) andalso al_truthy(uni_sid(Sid))) of
                                true -> make_rdres(C, 2, "", nil);
                                false -> make_rdres(C, 0, "", nil)
                            end
                        end
                    end
                end
            end
    end.

%% Answer or keep pending stream reads.
% local
% !caps: !actors
% -spec service_reads(qconn(), list(qpend()), list(qpend()), integer()) -> qconn().
service_reads(C, Ps, Keep, Now) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> qconn_with_reads(C, lists:reverse(Keep));
        false ->
            P = al_car(Ps),
            R = read_ready(C, qpend_sid(P)),
            St = rdres_status(R),
            case (St =:= 1) of
                true -> (qpend_reply(P) ! {qrdata, qpend_tag(P), rdres_data(R), rdres_fin(R), true}),
                service_reads(rdres_c(R), al_cdr(Ps), Keep, Now);
                false -> case (St =:= 2) of
                    true -> (qpend_reply(P) ! {qrdata, qpend_tag(P), "", nil, nil}),
                    service_reads(rdres_c(R), al_cdr(Ps), Keep, Now);
                    false -> case (qpend_deadline(P) =< Now) of
                        true -> (qpend_reply(P) ! {qrdata, qpend_tag(P), "", nil, true}),
                        service_reads(rdres_c(R), al_cdr(Ps), Keep, Now);
                        false -> service_reads(rdres_c(R), al_cdr(Ps), al_cons(P, Keep), Now)
                    end
                end
            end
    end.

%% Hand newly opened peer streams to waiting accept-stream calls.
% local
% !caps: !actors
% -spec service_accepts(qconn(), list(qpend()), list(qpend()), integer()) -> qconn().
service_accepts(C, Ps, Keep, Now) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> qconn_with_accepts(C, lists:reverse(Keep));
        false ->
            P = al_car(Ps),
            Ns = qconn_new_streams(C),
            case (not (Ns =:= nil orelse Ns =:= [])) of
                true -> (qpend_reply(P) ! {qrint, qpend_tag(P), al_car(Ns)}),
                service_accepts(qconn_with_new_streams(C, al_cdr(Ns)), al_cdr(Ps), Keep, Now);
                false -> case ((qconn_state(C) >= 2) orelse (qpend_deadline(P) =< Now)) of
                    true -> (qpend_reply(P) ! {qrint, qpend_tag(P), -1}),
                    service_accepts(C, al_cdr(Ps), Keep, Now);
                    false -> service_accepts(C, al_cdr(Ps), al_cons(P, Keep), Now)
                end
            end
    end.

%% Answer handshake completion waiters.
% local
% !caps: !actors
% -spec service_readys(qconn(), list(qpend()), list(qpend()), integer()) -> qconn().
service_readys(C, Ps, Keep, Now) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> qconn_with_readys(C, lists:reverse(Keep));
        false ->
            P = al_car(Ps),
            case (qconn_state(C) =:= 1) of
                true -> (qpend_reply(P) ! {qrbool, qpend_tag(P), true}),
                service_readys(C, al_cdr(Ps), Keep, Now);
                false -> case ((qconn_state(C) >= 2) orelse (qpend_deadline(P) =< Now)) of
                    true -> (qpend_reply(P) ! {qrbool, qpend_tag(P), nil}),
                    service_readys(C, al_cdr(Ps), Keep, Now);
                    false -> service_readys(C, al_cdr(Ps), al_cons(P, Keep), Now)
                end
            end
    end.

%% Answer every kind of pending call.
% local
% !caps: !actors
% -spec service(qconn(), integer()) -> qconn().
service(C, Now) ->
    C1 = service_reads(C, qconn_reads(C), nil, Now),
    C2 = service_accepts(C1, qconn_accepts(C1), nil, Now),
    service_readys(C2, qconn_readys(C2), nil, Now).

%% True when every byte queued on every stream was sent and acknowledged.
% local
% -spec all_acked(qconn()) -> boolean().
all_acked(C) ->
    (al_null(qconn_sendq(C)) andalso
        al_null(qspace_pending(qconn_sp2(C))) andalso
        (sn_count(qspace_sent(qconn_sp2(C))) =:= 0)).

%% Number of open streams.
% local
% -spec stream_count(qconn()) -> integer().
stream_count(C) ->
    al_len(maps:keys(qconn_streams(C))).

%% Snapshot connection statistics.
% local
% -spec stats_of(qconn()) -> quicstats().
stats_of(C) ->
    Cc = qconn_cc(C),
    Cnt = qconn_cnt(C),
    make_quicstats(
        qconn_state(C),
        qcong_cwnd(Cc),
        imin(qcong_ssthresh(Cc), 1000000000),
        qcong_bif(Cc),
        qcnt_sent(Cnt),
        qcnt_recv(Cnt),
        qcnt_lost(Cnt),
        qcnt_retx(Cnt),
        qcnt_dropped(Cnt),
        al_wrap(al_div(qcong_srtt(Cc), 1000)),
        qconn_peer_code(C),
        qconn_local_code(C),
        stream_count(C),
        qconn_dcid(C)
    ).

%% Open a local stream if the peer's stream limit allows; returns (conn . sid or -1).
% local
% -spec api_open(qconn(), boolean()) -> {qconn(), integer()}.
api_open(C, Bidi) ->
    case (not (qconn_state(C) =:= 1)) of
        true -> al_cons(C, -1);
        false ->
            R = flow_open_stream(qconn_flow(C), qconn_client(C), Bidi, quicconfig_max_stream_data(qconn_cfg(C))),
            case (R =:= nil orelse R =:= []) of
                true -> al_cons(C, -1);
                false -> al_cons(qconn_with_flow(put_stream(C, al_cdr(R)), al_car(R)), qstream_id(al_cdr(R)))
            end
    end.

%% Buffer application data (and FIN) on a stream we may send on.
% local
% -spec api_send(qconn(), integer(), string(), boolean()) -> {qconn(), boolean()}.
api_send(C, Sid, Data, Fin) ->
    case ((not maps:is_key(Sid, qconn_streams(C))) orelse (not (qconn_state(C) =:= 1))) of
        true -> [C];
        false ->
            St = maps:get(Sid, qconn_streams(C), nil),
            case (al_truthy(qstream_tx_fin(St)) orelse
                al_truthy(qstream_tx_reset(St)) orelse
                (al_truthy(uni_sid(Sid)) andalso (not al_truthy(local_sid(C, Sid))))) of
                true -> [C];
                false ->
                    al_cons(enqueue_send(
    put_stream(C, qstream_with_tx_fin(qstream_with_tx_buf(St, (qstream_tx_buf(St) ++ Data)), Fin)),
    Sid
), true)
            end
    end.

%% Earliest pending-call deadline.
% local
% -spec pend_deadline(list(qpend()), integer()) -> integer().
pend_deadline(Ps, Best) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Best;
        false -> pend_deadline(al_cdr(Ps), dl_min(Best, qpend_deadline(al_car(Ps))))
    end.

%% Next timer deadline: loss, PTO, call deadlines, idle and handshake timeouts, close drain and linger.
% local
% -spec next_deadline(qconn()) -> integer().
next_deadline(C) ->
    Calls = pend_deadline(qconn_reads(C), pend_deadline(qconn_accepts(C), pend_deadline(qconn_readys(C), -1))),
    Cr = qconn_close_req(C),
    Crd = case (Cr =:= nil orelse Cr =:= []) of
        true -> -1;
        false -> qpend_deadline(Cr)
    end,
    case (qconn_state(C) >= 2) of
        true -> dl_min(Calls, qconn_linger(C));
        false ->
            dl_min(
                dl_min(Calls, Crd),
                dl_min(
                    case (al_truthy(qconn_client(C)) orelse (not (qconn_state(C) =:= 0))) of
                        true -> -1;
                        false -> al_wrap((qconn_born(C) + hs_timeout_ns(C)))
                    end,
                    dl_min(
                        al_wrap((qconn_last_rx(C) + al_wrap((quicconfig_idle_ms(qconn_cfg(C)) * 1000000)))),
                        dl_min(pto_any(C), dl_min(loss_deadline(C, 0), dl_min(loss_deadline(C, 1), loss_deadline(C, 2))))
                    )
                )
            )
    end.

%% Timer expiry: time-threshold losses, PTO probes, idle timeout and the server handshake timeout.
% local
% -spec on_timer(qconn(), integer()) -> qconn().
on_timer(C, Now) ->
    case (qconn_state(C) >= 2) of
        true -> C;
        false ->
            C1 = detect_loss(detect_loss(detect_loss(C, 0, Now), 1, Now), 2, Now),
            Pto = pto_any(C1),
            C2 = case ((Pto >= 0) andalso (Pto =< Now)) of
                true -> on_pto(C1);
                false -> C1
            end,
            case ((al_wrap((Now - qconn_last_rx(C2))) >= al_wrap((quicconfig_idle_ms(qconn_cfg(C2)) * 1000000))) orelse
                ((not al_truthy(qconn_client(C2))) andalso
                    (qconn_state(C2) =:= 0) andalso
                    (al_wrap((Now - qconn_born(C2))) >= hs_timeout_ns(C2)))) of
                true -> qconn_with_state(C2, 3);
                false -> C2
            end
    end.

%% Fail pending reads that can no longer complete and close requests once the connection closed.
% local
% !caps: !actors
% -spec finish_close_req(qconn()) -> qconn().
finish_close_req(C) ->
    Cr = qconn_close_req(C),
    case (Cr =:= nil orelse Cr =:= []) of
        true -> C;
        false ->
            (qpend_reply(Cr) ! {qrbool, qpend_tag(Cr), true}),
            qconn_with_close_req(C, nil)
    end.

%% Apply fatal errors and graceful close requests, notify the endpoint and set the linger deadline
%% (1 s for server connections sharing the listener socket, 3 s for clients owning their socket).
% local
% !caps: (!io !actors)
% -spec check_close(qconn(), integer()) -> qconn().
check_close(C, Now) ->
    Cr = qconn_close_req(C),
    C1 = case ((qconn_err_code(C) >= 0) andalso (qconn_state(C) < 2)) of
        true -> local_close(C, nil, qconn_err_code(C), qconn_err_reason(C), Now);
        false -> case ((not (Cr =:= nil orelse Cr =:= [])) andalso
            (qconn_state(C) < 2) andalso
            ((qconn_state(C) =:= 0) orelse al_truthy(all_acked(C)) orelse (qpend_deadline(Cr) =< Now))) of
            true -> local_close(C, true, qconn_close_code(C), qconn_close_reason(C), Now);
            false -> C
        end
    end,
    Done = (qconn_state(C1) >= 2),
    C2 = case al_truthy(Done) of
        true -> finish_close_req(C1);
        false -> C1
    end,
    Ep = qconn_endpoint(C2),
    case (al_truthy(Done) andalso (qconn_linger(C2) =:= 0)) of
        true ->
            case (Ep =:= nil orelse Ep =:= []) of
                true -> nil;
                false ->
                    (Ep ! {qconndown, case (qconn_state(C2) =:= 2) of
    true -> [qconn_odcid(C2)];
    false -> al_cons(qconn_odcid(C2), acr_quic_cc:cids_local_list(qconn_cids(C2)))
end})
            end,
            qconn_with_linger(
                C2,
                al_wrap((Now + case al_truthy(qconn_client(C2)) of
                    true -> 3000000000;
                    false -> 1000000000
                end))
            );
        false -> C2
    end.

%% Tell the endpoint a server connection is ready to be accepted (once).
% local
% !caps: !actors
% -spec announce(qconn()) -> qconn().
announce(C) ->
    Ep = qconn_endpoint(C),
    case (al_truthy(qconn_announced(C)) orelse
        (not (qconn_state(C) =:= 1)) orelse
        (Ep =:= nil orelse Ep =:= [])) of
        true -> C;
        false ->
            (Ep ! {qconnup, self()}),
            qconn_with_announced(C, true)
    end.

%% Absorb further queued datagrams before flushing so one flush acknowledges a burst.
% local
% !caps: (!io !actors)
% -spec drain_dgrams(qconn(), integer()) -> qconn().
drain_dgrams(C, N) ->
    case (N >= 32) of
        true -> C;
        false ->
            receive
                {qdgram, D, Ip, Port} -> drain_dgrams(on_dgram(C, D, Ip, Port, sys_time_ns()), al_wrap((N + 1)));
                {qdgrams, Ds} -> drain_dgrams(on_dgrams(C, Ds, sys_time_ns()), al_wrap((N + al_len(Ds))))
            after 0 ->
                C
            end
    end.

%% Rebind the client UDP socket to a fresh ephemeral port and initiate RFC 9000 Section 9 active
%% migration: refuse if peer sent disable_active_migration (0x0c) or no unused spare peer CID exists
%% (Section 9.5), rotate DCID, retire the old CID, and send a padded PATH_CHALLENGE awaiting response.
% local
% !caps: (!io !actors)
% -spec api_migrate(qconn()) -> {qconn(), boolean()}.
api_migrate(C) ->
    case ((not al_truthy(qconn_client(C))) orelse
        (not (qconn_state(C) =:= 1)) orelse
        al_truthy(qflow_peer_no_mig(qconn_flow(C)))) of
        true -> [C];
        false ->
            Popped = acr_quic_cc:cids_pop_peer(qconn_cids(C)),
            case (Popped =:= nil orelse Popped =:= []) of
                true -> [C];
                false ->
                    V6 = (bytes_find_byte(qconn_ip(C), 0, 58) >= 0),
                    B = acr_net:acr_udp_bind_opt(
                        case al_truthy(V6) of
                            true -> "::";
                            false -> "0.0.0.0"
                        end,
                        0
                    ),
                    case (B =:= nil orelse B =:= []) of
                        true -> [C];
                        false ->
                            Nfd = al_car(B),
                            Me = self(),
                            Nrd = spawn(fun() -> al_apply(fun() -> reader_start(Nfd, Me) end, nil) end),
                            _M = erlang:monitor(process, Nrd),
                            OldRd = qconn_rd(C),
                            _Cl = case (OldRd =:= nil orelse OldRd =:= []) of
                                true -> true;
                                false -> close_after_reader(OldRd, qconn_fd(C))
                            end,
                            Nt = acr_quic_cc:path_next_token(qconn_path(C), qconn_ip(C), qconn_port(C)),
                            P1 = acr_quic_cc:path_record_client_chal(al_car(Nt), al_cdr(Nt), sys_time_ns()),
                            C1 = qconn_with_dcid(
                                qconn_with_cids(qconn_with_path(qconn_with_rd(qconn_with_fd(C, Nfd), Nrd), P1), al_car(Popped)),
                                al_cdr(al_cdr(Popped))
                            ),
                            C2 = queue_frame(
                                queue_frame(C1, 2, {fpathchallenge, al_cdr(Nt)}),
                                2,
                                {fretireconnid, al_car(al_cdr(Popped))}
                            ),
                            al_cons(C2, true)
                    end
            end
    end.

%% Synchronize newly issued or retired local CIDs with the endpoint's routing table before flushing.
% local
% !caps: !actors
% -spec sync_ep_cids(qconn()) -> qconn().
sync_ep_cids(C) ->
    Ep = qconn_endpoint(C),
    Cs = qconn_cids(C),
    case ((Ep =:= nil orelse Ep =:= []) orelse
        (al_null(acr_quic_cc:qcids_ep_reg(Cs)) andalso al_null(acr_quic_cc:qcids_ep_unreg(Cs)))) of
        true -> C;
        false ->
            case al_null(acr_quic_cc:qcids_ep_reg(Cs)) of
                true -> nil;
                false -> (Ep ! {qregcids, self(), acr_quic_cc:qcids_ep_reg(Cs)})
            end,
            case al_null(acr_quic_cc:qcids_ep_unreg(Cs)) of
                true -> nil;
                false -> (Ep ! {qconndown, acr_quic_cc:qcids_ep_unreg(Cs)})
            end,
            qconn_with_cids(C, acr_quic_cc:cids_clear_ep(Cs))
    end.

%% Answer every pending call before the connection actor exits and close client reader/socket if owned.
% local
% !caps: (!io !actors)
% -spec conn_exit(qconn()) -> atom().
conn_exit(C) ->
    service(C, al_wrap((sys_time_ns() + 1000000000000000))),
    begin
        Rd = qconn_rd(C),
        case (al_truthy(qconn_client(C)) andalso (not (Rd =:= nil orelse Rd =:= []))) of
            true -> close_after_reader(Rd, qconn_fd(C));
            false -> nil
        end
    end,
    closed.

%% After any event: close handling, endpoint CID sync, transmission, call servicing, then wait.
% local
% !caps: (!io !actors)
% -spec conn_step(qconn()) -> atom().
conn_step(C) ->
    Now = sys_time_ns(),
    C1 = sync_ep_cids(check_close(C, Now)),
    C2 = announce(flush(C1, Now)),
    C3 = service(C2, Now),
    case ((qconn_state(C3) >= 2) andalso (qconn_linger(C3) > 0) andalso (Now >= qconn_linger(C3))) of
        true -> conn_exit(C3);
        false -> conn_loop(C3)
    end.

%% Connection actor event loop (tail-recursive recv-match); now only sizes the wait, and every arm
%% reads the clock again after waking so receive times, RTT samples and call deadlines stay live.
% local
% !caps: (!io !actors)
% -spec conn_loop(qconn()) -> atom().
conn_loop(C) ->
    Now = sys_time_ns(),
    Dl = next_deadline(C),
    Ms = case (Dl < 0) of
        true -> 60000;
        false -> imax(0, imin(60000, al_wrap(al_div(al_wrap((al_wrap((Dl - Now)) + 999999)), 1000000))))
    end,
    receive
        {qdgram, D, Ip, Port} -> conn_step(drain_dgrams(on_dgram(C, D, Ip, Port, sys_time_ns()), 0));
        {qdgrams, Ds} -> conn_step(drain_dgrams(on_dgrams(C, Ds, sys_time_ns()), 0));
        {qopen, Reply, Tag, Bidi} -> R = api_open(C, Bidi),
        (Reply ! {qrint, Tag, al_cdr(R)}),
        conn_step(al_car(R));
        {qsend, Reply_1, Tag_1, Sid, Data, Fin} -> R_1 = api_send(C, Sid, Data, Fin),
        (Reply_1 ! {qrbool, Tag_1, al_cdr(R_1)}),
        conn_step(al_car(R_1));
        {qrecv, Reply_2, Tag_2, Sid_1, Tmo} -> conn_step(
            qconn_with_reads(
                C,
                (qconn_reads(C) ++ [make_qpend(Reply_2, Tag_2, Sid_1, deadline_after(sys_time_ns(), Tmo))])
            )
        );
        {qreset, Reply_3, Tag_3, Sid_2, Code} -> Ok = ((qconn_state(C) =:= 1) andalso
            maps:is_key(Sid_2, qconn_streams(C)) andalso
            (not (al_truthy(uni_sid(Sid_2)) andalso (not al_truthy(local_sid(C, Sid_2)))))),
        (Reply_3 ! {qrbool, Tag_3, Ok}),
        conn_step(
            case al_truthy(Ok) of
                true -> reset_local(C, Sid_2, Code);
                false -> C
            end
        );
        {qacceptstream, Reply_4, Tag_4, Tmo_1} -> conn_step(
            qconn_with_accepts(
                C,
                (qconn_accepts(C) ++ [make_qpend(Reply_4, Tag_4, -1, deadline_after(sys_time_ns(), Tmo_1))])
            )
        );
        {qwaitready, Reply_5, Tag_5, Tmo_2} -> conn_step(
            qconn_with_readys(
                C,
                (qconn_readys(C) ++ [make_qpend(Reply_5, Tag_5, -1, deadline_after(sys_time_ns(), Tmo_2))])
            )
        );
        {qclose, Reply_6, Tag_6, Code_1, Reason} -> case ((qconn_state(C) >= 2) orelse (not al_null(qconn_close_req(C)))) of
            true ->
                (Reply_6 ! {qrbool, Tag_6, true}),
                conn_step(C);
            false ->
                conn_step(
                    qconn_with_close_reason(
                        qconn_with_close_code(
                            qconn_with_close_req(C, make_qpend(Reply_6, Tag_6, -1, deadline_after(sys_time_ns(), 2000))),
                            Code_1
                        ),
                        Reason
                    )
                )
        end;
        {qmigrate, Reply_7, Tag_7} -> R_2 = api_migrate(C),
        (Reply_7 ! {qrbool, Tag_7, al_cdr(R_2)}),
        conn_step(al_car(R_2));
        {qinfo, Reply_8, Tag_8} -> (Reply_8 ! {qrinfo, Tag_8, stats_of(C)}),
        conn_loop(C);
        _ -> conn_loop(C)
    after Ms ->
        conn_step(on_timer(C, sys_time_ns()))
    end.

%% Forward batched datagrams from the UDP socket via recvmmsg(2) until the owner exits or kills the reader.
% local
% !caps: (!io !actors)
% -spec reader_loop(integer(), pid()) -> atom().
reader_loop(Fd, Target) ->
    Batch = acr_net:udp_recv_batch(Fd, 4096, 16, 100),
    case (Batch =:= nil orelse Batch =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Batch)) of
            true -> R = al_car(Batch),
            (Target ! {qdgram, al_car(R), al_car(al_cdr(R)), al_car(al_cdr(al_cdr(R)))});
            false -> (Target ! {qdgrams, Batch})
        end
    end,
    receive
        [down, _, _] -> 'owner-down'
    after 0 ->
        reader_loop(Fd, Target)
    end.

%% Reader actor entry: monitor the owner so the reader never outlives it.
% local
% !caps: (!io !actors)
% -spec reader_start(integer(), pid()) -> atom().
reader_start(Fd, Target) ->
    erlang:monitor(process, Target),
    reader_loop(Fd, Target).

%% Kill a monitored socket reader and wait for its :DOWN notice, re-sending the kill up to tries
%% times (2 s each); true only once the exit is confirmed, so callers close the socket only then.
% local
% !caps: (!io !actors)
% -spec stop_reader(pid(), integer()) -> boolean().
stop_reader(Rd, Tries) ->
    case (Tries =< 0) of
        true -> nil;
        false ->
            acr_supervisor:exit_actor(Rd, kill),
            receive
                [down, P, _] when (P =:= Rd) -> true
            after 2000 ->
                stop_reader(Rd, al_wrap((Tries - 1)))
            end
    end.

%% Close fd only after the reader's exit is confirmed; an unconfirmed reader leaks the socket
%% rather than risk it reading a reused descriptor.
% local
% !caps: (!io !actors)
% -spec close_after_reader(pid(), integer()) -> boolean().
close_after_reader(Rd, Fd) ->
    case al_truthy(stop_reader(Rd, 10)) of
        true ->
            acr_net:acr_udp_close(Fd),
            true;
        false -> nil
    end.

%% Client connection actor: own the UDP socket and reader, run the connection (conn-exit closes socket/reader).
% local
% !caps: (!io !actors)
% -spec client_actor(integer(), string(), integer(), quicconfig(), string(), integer()) -> atom().
client_actor(Fd, Ip, Port, Cfg, Seed, CipherPref) ->
    Me = self(),
    Rd = spawn(fun() -> al_apply(fun() -> reader_start(Fd, Me) end, nil) end),
    _M = erlang:monitor(process, Rd),
    Dcid = al_sub(seed_bytes(Seed, "dcid"), 0, 8),
    Scid = al_sub(seed_bytes(Seed, "scid"), 0, 8),
    C = new_conn(true, Fd, Ip, Port, Dcid, Scid, Dcid, Cfg, Seed, sys_time_ns(), nil, CipherPref, nil, Rd),
    conn_step(client_start(C)).

%% Server connection actor: created by the endpoint for a new client Initial.
% local
% !caps: (!io !actors)
% -spec server_actor(integer(), string(), integer(), string(), string(), string(), quicconfig(), string(), pid(), integer(), boolean()) -> atom().
server_actor(Fd, Ip, Port, PeerScid, Odcid, Scid, Cfg, Seed, Ep, CipherPref, NoMig) ->
    conn_loop(
        new_conn(
            nil,
            Fd,
            Ip,
            Port,
            PeerScid,
            Scid,
            Odcid,
            Cfg,
            Seed,
            sys_time_ns(),
            Ep,
            CipherPref,
            NoMig,
            nil
        )
    ).

make_qep(Fd, Port, Cfg, Conns, Live, Ready, Waiters, Stopping, Kills, CipherPref, NoMig) -> #qep{fd = Fd, port = Port, cfg = Cfg, conns = Conns, live = Live, ready = Ready, waiters = Waiters, stopping = Stopping, kills = Kills, cipher_pref = CipherPref, no_mig = NoMig}.
qep_p(X) -> is_record(X, qep).
qep_fd(#qep{fd = Val}) -> Val.
qep_with_fd(Rec, Val) -> Rec#qep{fd = Val}.
qep_port(#qep{port = Val}) -> Val.
qep_with_port(Rec, Val) -> Rec#qep{port = Val}.
qep_cfg(#qep{cfg = Val}) -> Val.
qep_with_cfg(Rec, Val) -> Rec#qep{cfg = Val}.
qep_conns(#qep{conns = Val}) -> Val.
qep_with_conns(Rec, Val) -> Rec#qep{conns = Val}.
qep_live(#qep{live = Val}) -> Val.
qep_with_live(Rec, Val) -> Rec#qep{live = Val}.
qep_ready(#qep{ready = Val}) -> Val.
qep_with_ready(Rec, Val) -> Rec#qep{ready = Val}.
qep_waiters(#qep{waiters = Val}) -> Val.
qep_with_waiters(Rec, Val) -> Rec#qep{waiters = Val}.
qep_stopping(#qep{stopping = Val}) -> Val.
qep_with_stopping(Rec, Val) -> Rec#qep{stopping = Val}.
qep_kills(#qep{kills = Val}) -> Val.
qep_with_kills(Rec, Val) -> Rec#qep{kills = Val}.
qep_cipher_pref(#qep{cipher_pref = Val}) -> Val.
qep_with_cipher_pref(Rec, Val) -> Rec#qep{cipher_pref = Val}.
qep_no_mig(#qep{no_mig = Val}) -> Val.
qep_with_no_mig(Rec, Val) -> Rec#qep{no_mig = Val}.

%% True when any frame is a CRYPTO frame.
% local
% -spec has_crypto(list(qframe())) -> boolean().
has_crypto(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false ->
            case al_car(Fs) of
                {fcrypto, _, _} -> true;
                _ -> has_crypto(al_cdr(Fs))
            end
    end.

%% True when a new connection's first packet authenticates under RFC 9001 AES-128-GCM Initial keys
%% of its DCID and carries CRYPTO data; checked before any actor or routing entry exists.
% local
% -spec initial_ok(string(), qhdr()) -> boolean().
initial_ok(D, H) ->
    K = quic_derive_aes128_keys(al_car(quic_initial_secrets(qhdr_dcid(H)))),
    Up = quic_unprotect(D, H, K, -1),
    Fs = case (Up =:= nil orelse Up =:= []) of
        true -> nil;
        false -> quic_decode_frames(qpacket_payload(Up))
    end,
    case (not (Fs =:= nil orelse Fs =:= [])) of true -> has_crypto(Fs); false -> nil end.

%% Route a datagram to its connection, or create a server connection for a new Initial only after
%% the packet authenticated (junk never allocates an actor or a routing entry).
% local
% !caps: (!io !actors !fs-ro)
% -spec ep_route(qep(), string(), string(), integer()) -> qep().
ep_route(Ep, D, Ip, Port) ->
    Dcid = dgram_dcid(D),
    Conns = qep_conns(Ep),
    case maps:is_key(Dcid, Conns) of
        true -> (maps:get(Dcid, Conns, nil) ! {qdgram, D, Ip, Port}),
        Ep;
        false -> case ((not al_null(qep_stopping(Ep))) orelse
            (al_len(D) < 1200) orelse
            (al_len(qep_live(Ep)) >= max_server_conns())) of
            true -> Ep;
            false -> H = quic_parse_header(D, 8),
            case ((H =:= nil orelse H =:= []) orelse
                (not al_truthy(qhdr_long(H))) orelse
                (not (qhdr_ptype(H) =:= 0)) orelse
                (al_len(qhdr_dcid(H)) < 8) orelse
                (not al_truthy(initial_ok(D, H)))) of
                true -> Ep;
                false ->
                    Seed = random_seed(),
                    Scid = al_sub(seed_bytes(Seed, "scid"), 0, 8),
                    Me = self(),
                    Fd = qep_fd(Ep),
                    Cfg = qep_cfg(Ep),
                    Cp = qep_cipher_pref(Ep),
                    Nm = qep_no_mig(Ep),
                    Pscid = qhdr_scid(H),
                    Pid = spawn(fun() -> al_apply(fun() -> server_actor(Fd, Ip, Port, Pscid, Dcid, Scid, Cfg, Seed, Me, Cp, Nm) end, nil) end),
                    erlang:monitor(process, Pid),
                    (Pid ! {qdgram, D, Ip, Port}),
                    qep_with_live(
                        qep_with_conns(Ep, al_put(al_put(Conns, Dcid, Pid), Scid, Pid)),
                        al_put(qep_live(Ep), Pid, 1)
                    )
            end
        end
    end.

%% Route a batch of datagrams returned by udp-recv-batch.
% local
% !caps: (!io !actors !fs-ro)
% -spec ep_route_batch(qep(), list({string(), {string(), list(integer())}})) -> qep().
ep_route_batch(Ep, Ds) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Ep;
        false ->
            It = al_car(Ds),
            ep_route_batch(ep_route(Ep, al_car(It), al_car(al_cdr(It)), al_car(al_cdr(al_cdr(It)))), al_cdr(Ds))
    end.

%% A server connection actor exited: forget it, remove it from the ready queue and drop its routing keys.
% local
% -spec ep_down(qep(), pid()) -> qep().
ep_down(Ep, P) ->
    Conns = qep_conns(Ep),
    Live = qep_live(Ep),
    qep_with_ready(
        qep_with_live(
            qep_with_conns(Ep, map_del_keys(Conns, map_keys_for(Conns, maps:keys(Conns), P, nil))),
            case maps:is_key(P, Live) of
                true -> maps:remove(P, Live);
                false -> Live
            end
        ),
        list_drop_eq(qep_ready(Ep), P, nil)
    ).

%% Remove routing entries of a closed connection.
% local
% -spec ep_forget(#{string() => pid()}, list(string())) -> #{string() => pid()}.
ep_forget(Conns, Cids) ->
    map_del_keys(Conns, Cids).

%% Match ready connections with accept waiters and expire waiters.
% local
% !caps: !actors
% -spec ep_service(qep(), list(qpend()), list(qpend()), integer()) -> qep().
ep_service(Ep, Ws, Keep, Now) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> qep_with_waiters(Ep, lists:reverse(Keep));
        false ->
            W = al_car(Ws),
            Rd = qep_ready(Ep),
            case (not (Rd =:= nil orelse Rd =:= [])) of
                true -> (qpend_reply(W) ! {qrconn, qpend_tag(W), al_car(Rd)}),
                ep_service(qep_with_ready(Ep, al_cdr(Rd)), al_cdr(Ws), Keep, Now);
                false -> case (qpend_deadline(W) =< Now) of
                    true -> (qpend_reply(W) ! {qrconn, qpend_tag(W), nil}),
                    ep_service(Ep, al_cdr(Ws), Keep, Now);
                    false -> ep_service(Ep, al_cdr(Ws), al_cons(W, Keep), Now)
                end
            end
    end.

%% Force-kill every still-live server connection actor (their :DOWN notices drain qep-live).
% local
% !caps: !actors
% -spec ep_kill_all(list(pid())) -> boolean().
ep_kill_all(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false ->
            acr_supervisor:exit_actor(al_car(Ps), kill),
            ep_kill_all(al_cdr(Ps))
    end.

%% Close every connection still routed by the endpoint.
% local
% !caps: !actors
% -spec ep_close_all(list(pid()), list(pid())) -> boolean().
ep_close_all(Ps, Seen) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_truthy(member(al_car(Ps), Seen)) of
            true -> ep_close_all(al_cdr(Ps), Seen);
            false -> (al_car(Ps) ! {qclose, self(), 0, 0, "listener closed"}),
            ep_close_all(al_cdr(Ps), al_cons(al_car(Ps), Seen))
        end
    end.

%% Endpoint event loop (message arms re-read the clock after waking); after QStop it waits for every server connection actor to exit, force-killing
%% lingering ones at each soft deadline (up to 10 rounds of 2 s), and closes the shared socket only
%% once every connection actor and the reader confirmed their exit with :DOWN.
% local
% !caps: (!io !actors !fs-ro)
% -spec ep_loop(qep(), pid()) -> atom().
ep_loop(Ep, Rd) ->
    Now = sys_time_ns(),
    St = qep_stopping(Ep),
    Dl = dl_min(
        pend_deadline(qep_waiters(Ep), -1),
        case (St =:= nil orelse St =:= []) of
            true -> -1;
            false -> qpend_deadline(St)
        end
    ),
    Ms = case (Dl < 0) of
        true -> 60000;
        false -> imax(0, imin(60000, al_wrap(al_div(al_wrap((al_wrap((Dl - Now)) + 999999)), 1000000))))
    end,
    case ((not (St =:= nil orelse St =:= [])) andalso
        ((al_len(qep_live(Ep)) =:= 0) orelse
            ((qpend_deadline(St) =< Now) andalso (qep_kills(Ep) >= 10)))) of
        true -> Clean = case (al_len(qep_live(Ep)) =:= 0) of true -> stop_reader(Rd, 10); false -> nil end,
        case al_truthy(Clean) of
            true -> acr_net:acr_udp_close(qep_fd(Ep));
            false -> nil
        end,
        ep_service(qep_with_ready(Ep, nil), qep_waiters(Ep), nil, al_wrap((Now + 1000000000000000))),
        (qpend_reply(St) ! {qrbool, qpend_tag(St), Clean}),
        stopped;
        false -> case ((not (St =:= nil orelse St =:= [])) andalso (qpend_deadline(St) =< Now)) of
            true -> ep_kill_all(maps:keys(qep_live(Ep))),
            ep_loop(
                qep_with_kills(
                    qep_with_stopping(Ep, make_qpend(qpend_reply(St), qpend_tag(St), -1, deadline_after(Now, 2000))),
                    al_wrap((qep_kills(Ep) + 1))
                ),
                Rd
            );
            false -> receive
                {qdgram, D, Ip, Port} -> ep_loop(ep_route(Ep, D, Ip, Port), Rd);
                {qdgrams, Ds} -> ep_loop(ep_route_batch(Ep, Ds), Rd);
                {qconnup, P} -> ep_loop(
                    ep_service(qep_with_ready(Ep, (qep_ready(Ep) ++ [P])), qep_waiters(Ep), nil, sys_time_ns()),
                    Rd
                );
                {qconndown, Cids} -> ep_loop(qep_with_conns(Ep, ep_forget(qep_conns(Ep), Cids)), Rd);
                {qregcids, P_1, Cids_1} -> ep_loop(
                    case maps:is_key(P_1, qep_live(Ep)) of
                        true -> qep_with_conns(Ep, map_put_val(qep_conns(Ep), Cids_1, P_1));
                        false -> Ep
                    end,
                    Rd
                );
                [down, P_2, _] -> ep_loop(ep_down(Ep, P_2), Rd);
                {qinfo, Reply, Tag} -> (Reply ! {qrint, Tag, al_len(qep_live(Ep))}),
                ep_loop(Ep, Rd);
                {qaccept, Reply_1, Tag_1, Tmo} -> T1 = sys_time_ns(),
                ep_loop(
                    ep_service(
                        Ep,
                        (qep_waiters(Ep) ++ [make_qpend(Reply_1, Tag_1, -1, deadline_after(T1, Tmo))]),
                        nil,
                        T1
                    ),
                    Rd
                );
                {qstop, Reply_2, Tag_2} -> case (not al_null(qep_stopping(Ep))) of
                    true ->
                        (Reply_2 ! {qrbool, Tag_2, nil}),
                        ep_loop(Ep, Rd);
                    false ->
                        ep_close_all(maps:keys(qep_live(Ep)), nil),
                        ep_loop(
                            qep_with_stopping(Ep, make_qpend(Reply_2, Tag_2, -1, deadline_after(sys_time_ns(), 3000))),
                            Rd
                        )
                end;
                _ -> ep_loop(Ep, Rd)
            after Ms ->
                ep_loop(ep_service(Ep, qep_waiters(Ep), nil, sys_time_ns()), Rd)
            end
        end
    end.

%% Endpoint actor entry: spawn the socket reader, then serve.
% local
% !caps: (!io !actors !fs-ro)
% -spec ep_start(integer(), integer(), quicconfig(), integer(), boolean()) -> atom().
ep_start(Fd, Port, Cfg, CipherPref, NoMig) ->
    Me = self(),
    Rd = spawn(fun() -> al_apply(fun() -> reader_start(Fd, Me) end, nil) end),
    erlang:monitor(process, Rd),
    ep_loop(make_qep(Fd, Port, Cfg, #{}, #{}, nil, nil, nil, 0, CipherPref, NoMig), Rd).

%% Bind a UDP socket on host:port and start a QUIC listener with optional cipher preference and disable_active_migration.
% local
% !caps: (!io !actors !fs-ro)
% -spec listen_opts(string(), integer(), quicconfig(), integer(), boolean()) -> quiclistener() | nil.
listen_opts(Host, Port, Cfg, CipherPref, NoMig) ->
    B = acr_net:acr_udp_bind_opt(Host, Port),
    case (B =:= nil orelse B =:= []) of
        true -> nil;
        false ->
            Fd = al_car(B),
            P = al_cdr(B),
            Pid = spawn(fun() -> al_apply(fun() -> ep_start(Fd, P, Cfg, CipherPref, NoMig) end, nil) end),
            make_quiclistener(Pid, P, Fd)
    end.

%% Bind a UDP socket on host:port and start a QUIC listener with an optional cipher preference OR qc/kex-* bits.
% !caps: (!io !actors !fs-ro)
% -spec quic_listen_cipher(string(), integer(), quicconfig(), integer()) -> quiclistener() | nil.
quic_listen_cipher(Host, Port, Cfg, CipherPref) ->
    listen_opts(Host, Port, Cfg, CipherPref, nil).

%% Bind a UDP socket on host:port and start a QUIC listener advertising disable_active_migration (0x0c).
% !caps: (!io !actors !fs-ro)
% -spec quic_listen_no_mig(string(), integer(), quicconfig()) -> quiclistener() | nil.
quic_listen_no_mig(Host, Port, Cfg) ->
    listen_opts(Host, Port, Cfg, 0, true).

%% Bind a UDP socket on host:port (port 0 picks an ephemeral port) and start a QUIC listener.
% !caps: (!io !actors !fs-ro)
% -spec quic_listen(string(), integer(), quicconfig()) -> quiclistener() | nil.
quic_listen(Host, Port, Cfg) ->
    quic_listen_cipher(Host, Port, Cfg, 0).

%% Bound UDP port of a listener.
% -spec quic_listener_port(quiclistener()) -> integer().
quic_listener_port(L) ->
    quiclistener_port(L).

%% Ask the listener for the next established connection; the reply is (QRConn tag conn-or-nil).
% !caps: !actors
% -spec quic_accept_async(quiclistener(), integer(), integer()) -> boolean().
quic_accept_async(L, Tag, Tmo) ->
    (quiclistener_pid(L) ! {qaccept, self(), Tag, Tmo}).

%% Wait for a reply whose first field matches the request tag, or use the timeout result.
% @macro
quic_await(Tag, Wait, Reply, Result, TimedOut) ->
    ['recv-match', [Reply, ':when', ['fx=', al_car(al_cdr(Reply)), Tag], Result], [[':after', Wait], TimedOut]].

%% Wait up to tmo ms for the next established server connection.
% !caps: (!io !actors)
% -spec quic_accept(quiclistener(), integer()) -> quicconn() | nil.
quic_accept(L, Tmo) ->
    Tag = call_tag(),
    quic_accept_async(L, Tag, Tmo),
    quic_await(
        Tag,
        al_wrap((Tmo + 5000)),
        {qrconn, tg, p},
        case is_pid(p) of
            true -> make_quicconn(p, nil);
            false -> nil
        end,
        nil
    ).

%% Number of live server connection actors of a listener (handshaking, established or lingering),
%% or -1 when the listener does not answer.
% !caps: (!io !actors)
% -spec quic_listener_conns(quiclistener()) -> integer().
quic_listener_conns(L) ->
    Tag = call_tag(),
    (quiclistener_pid(L) ! {qinfo, self(), Tag}),
    quic_await(Tag, 5000, {qrint, tg, v}, v, -1).

%% Close every connection of the listener, stop it and release its socket; true only when every
%% connection actor and the reader confirmed their exit before the socket was closed.
% !caps: (!io !actors)
% -spec quic_listener_close(quiclistener()) -> boolean().
quic_listener_close(L) ->
    Tag = call_tag(),
    (quiclistener_pid(L) ! {qstop, self(), Tag}),
    quic_await(Tag, 60000, {qrbool, tg, ok}, ok, nil).

%% Connect to host:port with an optional TLS 1.3 cipher preference (0, 0x1301 or 0x1303) OR qc/kex-* X25519MLKEM768 bits.
% !caps: (!io !actors !fs-ro)
% -spec quic_connect_cipher(string(), integer(), quicconfig(), integer(), integer()) -> quicconn() | nil.
quic_connect_cipher(Host, Port, Cfg, Tmo, CipherPref) ->
    Ip = case (Host =:= "localhost") of
        true -> "127.0.0.1";
        false -> Host
    end,
    V6 = (bytes_find_byte(Ip, 0, 58) >= 0),
    B = acr_net:acr_udp_bind_opt(
        case al_truthy(V6) of
            true -> "::";
            false -> "0.0.0.0"
        end,
        0
    ),
    case (B =:= nil orelse B =:= []) of
        true -> nil;
        false ->
            Fd = al_car(B),
            Seed = random_seed(),
            Pid = spawn(fun() -> al_apply(fun() -> client_actor(Fd, Ip, Port, Cfg, Seed, CipherPref) end, nil) end),
            Tag = call_tag(),
            (Pid ! {qwaitready, self(), Tag, Tmo}),
            Ok = quic_await(Tag, al_wrap((Tmo + 5000)), {qrbool, tg, ok}, ok, nil),
            case al_truthy(Ok) of
                true -> make_quicconn(Pid, true);
                false ->
                    Ctag = call_tag(),
                    call_bool(make_quicconn(Pid, true), {qclose, self(), Ctag, 0, "connect failed"}, Ctag, 3000),
                    nil
            end
    end.

%% Connect to host:port (IP literal or "localhost") and complete the authenticated handshake.
% !caps: (!io !actors !fs-ro)
% -spec quic_connect(string(), integer(), quicconfig(), integer()) -> quicconn() | nil.
quic_connect(Host, Port, Cfg, Tmo) ->
    quic_connect_cipher(Host, Port, Cfg, Tmo, 0).

%% Trigger RFC 9000 Section 9 active connection migration on a client connection (rebind UDP socket + PATH_CHALLENGE).
% !caps: (!io !actors)
% -spec quic_migrate(quicconn()) -> boolean().
quic_migrate(C) ->
    Tag = call_tag(),
    call_bool(C, {qmigrate, self(), Tag}, Tag, 10000).

%% Send a request and wait for its QRInt reply.
% local
% !caps: (!io !actors)
% -spec call_int(quicconn(), qmsg(), integer(), integer()) -> integer().
call_int(C, Msg, Tag, Wait) ->
    (quicconn_pid(C) ! Msg),
    quic_await(Tag, Wait, {qrint, tg, v}, v, -1).

%% Send a request and wait for its QRBool reply.
% local
% !caps: (!io !actors)
% -spec call_bool(quicconn(), qmsg(), integer(), integer()) -> boolean().
call_bool(C, Msg, Tag, Wait) ->
    (quicconn_pid(C) ! Msg),
    quic_await(Tag, Wait, {qrbool, tg, v}, v, nil).

%% Open a bidirectional (bidi t) or unidirectional stream; returns its id or -1.
% !caps: (!io !actors)
% -spec quic_open_stream(quicconn(), boolean()) -> integer().
quic_open_stream(C, Bidi) ->
    Tag = call_tag(),
    call_int(C, {qopen, self(), Tag, Bidi}, Tag, 10000).

%% Queue data (and optionally FIN) on a stream; returns nil if the stream cannot send.
% !caps: (!io !actors)
% -spec quic_stream_send(quicconn(), integer(), string(), boolean()) -> boolean().
quic_stream_send(C, Sid, Data, Fin) ->
    Tag = call_tag(),
    call_bool(C, {qsend, self(), Tag, Sid, Data, Fin}, Tag, 10000).

%% Receive available stream data: (data . fin), ("" . nil) on timeout, nil on reset/close/error.
% !caps: (!io !actors)
% -spec quic_stream_recv(quicconn(), integer(), integer()) -> {string(), boolean()} | nil.
quic_stream_recv(C, Sid, Tmo) ->
    Tag = call_tag(),
    (quicconn_pid(C) ! {qrecv, self(), Tag, Sid, Tmo}),
    quic_await(
        Tag,
        al_wrap((Tmo + 5000)),
        {qrdata, tg, d, fin, ok},
        case al_truthy(ok) of
            true -> al_cons(d, fin);
            false -> nil
        end,
        nil
    ).

%% Abort sending on a stream with RESET_STREAM and an application error code.
% !caps: (!io !actors)
% -spec quic_stream_reset(quicconn(), integer(), integer()) -> boolean().
quic_stream_reset(C, Sid, Code) ->
    Tag = call_tag(),
    call_bool(C, {qreset, self(), Tag, Sid, Code}, Tag, 10000).

%% Ask for the next peer-initiated stream; the reply is (QRInt tag sid-or--1).
% !caps: !actors
% -spec quic_accept_stream_async(quicconn(), integer(), integer()) -> boolean().
quic_accept_stream_async(C, Tag, Tmo) ->
    (quicconn_pid(C) ! {qacceptstream, self(), Tag, Tmo}).

%% Wait up to tmo ms for the next peer-initiated stream id, or -1.
% !caps: (!io !actors)
% -spec quic_accept_stream(quicconn(), integer()) -> integer().
quic_accept_stream(C, Tmo) ->
    Tag = call_tag(),
    call_int(C, {qacceptstream, self(), Tag, Tmo}, Tag, al_wrap((Tmo + 5000))).

%% Gracefully close: wait (up to 2 s) for queued stream data to be acknowledged, then send an
%% application CONNECTION_CLOSE with code and reason.
% !caps: (!io !actors)
% -spec quic_close(quicconn(), integer(), string()) -> boolean().
quic_close(C, Code, Reason) ->
    Tag = call_tag(),
    call_bool(C, {qclose, self(), Tag, Code, Reason}, Tag, 10000).

%% Snapshot of congestion, loss and close statistics, or nil if the connection actor is gone.
% !caps: (!io !actors)
% -spec quic_stats(quicconn()) -> quicstats() | nil.
quic_stats(C) ->
    Tag = call_tag(),
    (quicconn_pid(C) ! {qinfo, self(), Tag}),
    quic_await(Tag, 5000, {qrinfo, tg, info}, info, nil).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

