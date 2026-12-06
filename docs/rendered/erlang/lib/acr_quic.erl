% [Alien pure view (erlang) | 293 fns, 25 structs | 46 effectful]
% effects: spawn=5
-module(acr_quic).
-export([quic_hex/1, quic_unhex/1, quic_vlq_len/1, quic_vlq_encode/1, quic_vlq_decode/2, quic_vlq_decode_min/2, quic_pn_encode_len/2, quic_pn_decode/3, quic_encode_frame/1, quic_encode_frames/1, quic_decode_frames/1, quic_derive_keys/1, quic_initial_secrets/1, quic_protect_short/5, quic_protect_long/8, quic_parse_header/2, quic_unprotect/4, quic_new_identity/0, quic_server_config/2, quic_client_config/2, quic_config_with_drop/2, quic_config_with_windows/3, quic_pn_window_add/3, quic_pn_window_dup/3, quic_debug_frames/4, quic_debug_dgrams/4, quic_debug_acks/6, quic_listen/3, quic_listener_port/1, quic_accept_async/3, quic_accept/2, quic_listener_conns/1, quic_listener_close/1, quic_connect/4, quic_open_stream/2, quic_stream_send/4, quic_stream_recv/3, quic_stream_reset/3, quic_accept_stream_async/3, quic_accept_stream/2, quic_close/3, quic_stats/1]).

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
-record(quicstats, {state, cwnd, ssthresh, bif, sent, recv, lost, retx, dropped, srtt_us, peer_code, local_code, streams}).

%% Handle to a QUIC connection actor.
-record(quicconn, {pid, client}).

%% Handle to a QUIC listener (endpoint actor, bound port and UDP socket handle).
-record(quiclistener, {pid, port, fd}).

%% One sent ack-eliciting packet awaiting acknowledgement.
-record(qsent, {pn, time, size, frames}).

%% One packet number space: numbering, received ranges and replay floor, sent packets, queued frames, CRYPTO
%% stream state (reassembly chunks, contiguous offset, unparsed handshake bytes) and keys.
-record(qspace, {next_pn, largest_rx, rx_ranges, rx_floor, ack_pending, largest_acked, sent, pending, crypto_tx, crypto_rx, crypto_rx_off, crypto_buf, tx, rx}).

%% One stream: send buffer/offset/FIN/peer limit/reset, and receive reassembly, readable queue
%% (reversed), final size, highest offset, advertised limit, bytes read and reset code.
-record(qstream, {id, tx_buf, tx_off, tx_fin, tx_fin_sent, tx_max, tx_reset, rx_chunks, rx_off, rx_ready, rx_ready_len, rx_fin, rx_high, rx_max, rx_read, rx_reset, fin_delivered}).

%% RFC 9002 congestion and RTT state (nanoseconds).
-record(qcong, {cwnd, ssthresh, bif, recovery, srtt, rttvar, latest, pto_count, probes}).

%% Connection flow control and stream accounting.
-record(qflow, {peer_max_data, tx_data, rx_max_data, rx_data, rx_read, peer_sd_bl, peer_sd_br, peer_sd_uni, peer_max_bidi, peer_max_uni, next_bidi, next_uni, peer_bidi_count, peer_uni_count, our_max_bidi, our_max_uni, peer_bidi_closed, peer_uni_closed}).

%% Packet counters.
-record(qcnt, {sent, recv, lost, retx, dropped, app_elic}).

%% Handshake secrets and progress (client steps 0..5, server steps 10..12).
-record(qhs, {priv, pub, random, transcript, hs_secret, c_hs, s_hs, peer_key, step}).

%% A blocked API call waiting for data, a peer stream or handshake completion.
-record(qpend, {reply, tag, sid, deadline}).

%% Complete connection actor state; born, rx-bytes, tx-bytes and validated drive the server
%% handshake timeout and the RFC 9000 Section 8.1 anti-amplification limit, and path-resps counts
%% queued PATH_RESPONSE frames so a PATH_CHALLENGE flood cannot grow the send queue.
-record(qconn, {client, fd, ip, port, dcid, scid, odcid, cfg, state, sp0, sp1, sp2, streams, sendq, new_streams, flow, cc, cnt, hs, reads, accepts, readys, endpoint, early, last_rx, err_code, err_reason, peer_code, local_code, close_req, close_code, close_reason, close_dgram, close_resends, close_due, linger, discard, announced, born, rx_bytes, tx_bytes, validated, path_resps}).

%% Reassembly outcome: remaining out-of-order chunks (disjoint, all above off), new contiguous offset,
%% newly contiguous data, and ok nil when the insert would exceed the chunk-count cap.
-record(rxins, {chunks, off, data, ok}).

%% Result of a read attempt: status 0 nothing yet, 1 data/FIN delivered, 2 error.
-record(rdres, {c, status, data, fin}).

%% Listener state: socket, routing table DCID -> connection, monitored live server connection actors,
%% accept queue and waiters.
-record(qep, {fd, port, cfg, conns, live, ready, waiters, stopping, kills}).

%% QUIC frames; FAck ranges are descending (largest . smallest) pairs, FBlocked kind is the
%% wire type 0x14..0x17 (DATA_BLOCKED, STREAM_DATA_BLOCKED, STREAMS_BLOCKED bidi/uni).
%% -type qframe() :: {fpadding, integer()} | {fping} | {fack, integer(), list({integer(), integer()})} | {fresetstream, integer(), integer(), integer()} | {fstopsending, integer(), integer()} | {fcrypto, integer(), string()} | {fnewtoken, string()} | {fstream, integer(), integer(), string(), boolean()} | {fmaxdata, integer()} | {fmaxstreamdata, integer(), integer()} | {fmaxstreams, boolean(), integer()} | {fblocked, integer(), integer(), integer()} | {fpathchallenge, string()} | {fpathresponse, string()} | {fconnclose, boolean(), integer(), integer(), string()} | {fhandshakedone}.

%% Mailbox protocol of the QUIC endpoint (listener) and connection actors.
%% -type qmsg() :: {qdgram, string(), string(), integer()} | {qopen, pid(), integer(), boolean()} | {qsend, pid(), integer(), integer(), string(), boolean()} | {qrecv, pid(), integer(), integer(), integer()} | {qreset, pid(), integer(), integer(), integer()} | {qacceptstream, pid(), integer(), integer()} | {qwaitready, pid(), integer(), integer()} | {qclose, pid(), integer(), integer(), string()} | {qinfo, pid(), integer()} | {qconnup, pid()} | {qconndown, list(string())} | {qaccept, pid(), integer(), integer()} | {qstop, pid(), integer()}.

%% Replies to API callers, correlated by the caller's tag. QRData: ok nil means error/reset/closed,
%% ok t with empty data and fin nil means the receive timed out.
%% -type qreply() :: {qrbool, integer(), boolean()} | {qrint, integer(), integer()} | {qrdata, integer(), string(), boolean(), boolean()} | {qrconn, integer(), pid() | nil} | {qrinfo, integer(), quicstats()}.

%% Out-of-order reassembly chunks of one CRYPTO or STREAM receive side, ordered by start offset: an AVL
%% tree whose nodes cache their height and chunk count (CkTip is the empty tree).
%% -type chunktree() :: {cktip} | {cknode, chunktree(), integer(), string(), chunktree(), integer(), integer()}.

%% In-flight packets of one packet number space, ordered by packet number: an AVL tree whose nodes cache
%% their height, packet count and latest send time (SnTip is the empty tree).
%% -type senttree() :: {sntip} | {snnode, senttree(), qsent(), senttree(), integer(), integer(), integer()}.

% module acr_quic

%% Encode the low 8 bits of v as one byte.
% local
% -spec b1(integer()) -> string().
b1(V) ->
    bytes_byte((V band 255)).

%% Encode the low 16 bits of v big-endian.
% local
% -spec be16(integer()) -> string().
be16(V) ->
    (b1((V bsr 8)) ++ b1(V)).

%% Encode the low 24 bits of v big-endian (handshake message lengths).
% local
% -spec be24(integer()) -> string().
be24(V) ->
    (b1((V bsr 16)) ++ b1((V bsr 8)) ++ b1(V)).

%% Encode the low 32 bits of v big-endian.
% local
% -spec be32(integer()) -> string().
be32(V) ->
    (be16((V bsr 16)) ++ be16(V)).

%% Encode a non-negative fixnum as 8 big-endian bytes (AEAD nonce packet number).
% local
% -spec be64(integer()) -> string().
be64(V) ->
    (be32((V bsr 32)) ++ be32(V)).

%% Read a big-endian 24-bit integer at offset i.
% local
% -spec rd24(string(), integer()) -> integer().
rd24(S, I) ->
    (al_wrap((al_at(S, I) bsl 16)) bor (al_wrap((al_at(S, al_wrap((I + 1))) bsl 8)) bor al_at(S, al_wrap((I + 2))))).

%% Read a big-endian 32-bit integer at offset i.
% local
% -spec rd32(string(), integer()) -> integer().
rd32(S, I) ->
    (al_wrap((rd24(S, I) bsl 8)) bor al_at(S, al_wrap((I + 3)))).

%% Fold a bounded big-endian byte span into an integer for packet numbers and varints.
% local
% -spec be_int(string(), integer(), integer(), integer()) -> integer().
be_int(S, I, End, Acc) ->
    case (I >= End) of
        true -> Acc;
        false -> be_int(S, al_wrap((I + 1)), End, (al_wrap((Acc bsl 8)) bor al_at(S, I)))
    end.

%% Accumulate n copies of byte b into chunk list acc.
% local
% -spec rep_loop(integer(), string(), list(string())) -> string().
rep_loop(N, B, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> rep_loop(al_wrap((N - 1)), B, al_cons(B, Acc))
    end.

%% Build n zero bytes for padding, nonces and HKDF inputs.
% local
% -spec zeros(integer()) -> string().
zeros(N) ->
    case (N =< 0) of
        true -> "";
        false -> zeros_pos(N)
    end.

%% n > 0 zero bytes built from 8-byte chunks.
% local
% -spec zeros_pos(integer()) -> string().
zeros_pos(N) ->
    rep_loop((N bsr 3), bytes_u64(0), [al_sub(bytes_u64(0), 0, (N band 7))]).

%% XOR two byte strings over the length of a, building the result back to front.
% local
% -spec xor_loop(string(), string(), integer(), list(string())) -> string().
xor_loop(A, B, I, Acc) ->
    case (I < 0) of
        true -> bytes_concat(Acc);
        false -> xor_loop(A, B, al_wrap((I - 1)), al_cons(b1((al_at(A, I) bxor al_at(B, I))), Acc))
    end.

%% XOR equal-length byte strings (nonce construction and header protection masks).
% local
% -spec xor_bytes(string(), string()) -> string().
xor_bytes(A, B) ->
    xor_loop(A, B, al_wrap((al_len(A) - 1)), nil).

%% Accumulate byte differences so the comparison time depends only on the length.
% local
% -spec ct_eq_loop(string(), string(), integer(), integer()) -> boolean().
ct_eq_loop(A, B, I, D) ->
    case (I >= al_len(A)) of
        true -> (D =:= 0);
        false -> ct_eq_loop(A, B, al_wrap((I + 1)), (D bor (al_at(A, I) bxor al_at(B, I))))
    end.

%% Constant-time equality for Finished verification.
% local
% -spec ct_eq(string(), string()) -> boolean().
ct_eq(A, B) ->
    case (al_len(A) =:= al_len(B)) of true -> ct_eq_loop(A, B, 0, 0); false -> nil end.

%% Smaller of two fixnums.
% local
% -spec imin(integer(), integer()) -> integer().
imin(A, B) ->
    case (A < B) of
        true -> A;
        false -> B
    end.

%% Larger of two fixnums.
% local
% -spec imax(integer(), integer()) -> integer().
imax(A, B) ->
    case (A > B) of
        true -> A;
        false -> B
    end.

%% Lowercase hex digit for a nibble.
% local
% -spec hex_nib(integer()) -> string().
hex_nib(V) ->
    bytes_byte(
        case (V < 10) of
            true -> al_wrap((48 + V));
            false -> al_wrap((87 + V))
        end
    ).

%% Hex-encode s from the end so the chunk list comes out in order.
% local
% -spec hex_loop(string(), integer(), list(string())) -> string().
hex_loop(S, I, Acc) ->
    case (I < 0) of
        true -> bytes_concat(Acc);
        false ->
            hex_loop(
                S,
                al_wrap((I - 1)),
                [hex_nib((al_at(S, I) bsr 4)) | al_cons(hex_nib((al_at(S, I) band 15)), Acc)]
            )
    end.

%% Lowercase hex encoding of a byte string, used by tests and diagnostics.
% -spec quic_hex(string()) -> string().
quic_hex(S) ->
    hex_loop(S, al_wrap((al_len(S) - 1)), nil).

%% Decode one hex digit to 0..15, or -1 when invalid.
% local
% -spec unhex_val(integer()) -> integer().
unhex_val(C) ->
    case ((C >= 48) andalso (C =< 57)) of
        true -> al_wrap((C - 48));
        false -> case ((C >= 97) andalso (C =< 102)) of
            true -> al_wrap((C - 87));
            false -> case ((C >= 65) andalso (C =< 70)) of
                true -> al_wrap((C - 55));
                false -> -1
            end
        end
    end.

%% Decode hex pairs from offset i, failing on any invalid digit.
% local
% -spec unhex_loop(string(), integer(), list(string())) -> string() | nil.
unhex_loop(S, I, Acc) ->
    case (I >= al_len(S)) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            H = unhex_val(al_at(S, I)),
            L = unhex_val(al_at(S, al_wrap((I + 1)))),
            case ((H < 0) orelse (L < 0)) of
                true -> nil;
                false -> unhex_loop(S, al_wrap((I + 2)), al_cons(b1((al_wrap((H bsl 4)) bor L)), Acc))
            end
    end.

%% Decode a hex string to bytes, or nil for odd length or invalid digits.
% -spec quic_unhex(string()) -> string() | nil.
quic_unhex(S) ->
    case ((al_len(S) band 1) =:= 1) of
        true -> nil;
        false -> unhex_loop(S, 0, nil)
    end.

%% Decode a trusted constant hex string, failing loudly on a typo.
% local
% -spec hexc(string()) -> string().
hexc(S) ->
    R = quic_unhex(S),
    case (R =:= nil orelse R =:= []) of
        true -> error("acr_quic: bad hex constant");
        false -> R
    end.

%% Largest varint this implementation represents (fixnum ceiling 2^60-1, below the RFC's 2^62-1).
% local
% -spec vlq_ceiling() -> integer().
vlq_ceiling() ->
    1152921504606846975.

%% Minimal encoded size of v in bytes (1, 2, 4 or 8).
% -spec quic_vlq_len(integer()) -> integer().
quic_vlq_len(V) ->
    case (V < 64) of
        true -> 1;
        false -> case (V < 16384) of
            true -> 2;
            false -> case (V < 1073741824) of
                true -> 4;
                false -> 8
            end
        end
    end.

%% Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling.
% -spec quic_vlq_encode(integer()) -> string() | nil.
quic_vlq_encode(V) ->
    case ((V < 0) orelse (V > vlq_ceiling())) of
        true -> nil;
        false -> case (V < 64) of
            true -> b1(V);
            false -> case (V < 16384) of
                true -> be16((V bor 16384));
                false -> case (V < 1073741824) of
                    true -> be32((V bor 2147483648));
                    false -> (be32(((V bsr 32) bor 3221225472)) ++ be32(V))
                end
            end
        end
    end.

%% Encode a varint the implementation produced itself; an out-of-range value is a bug.
% local
% -spec vlq(integer()) -> string().
vlq(V) ->
    E = quic_vlq_encode(V),
    case (E =:= nil orelse E =:= []) of
        true -> error("acr_quic: varint out of range");
        false -> E
    end.

%% Encoded size announced by the two high bits of the first byte.
% local
% -spec vlq_size_at(string(), integer()) -> integer().
vlq_size_at(S, Off) ->
    al_wrap((1 bsl ((al_at(S, Off) bsr 6) band 63))).

%% True when a complete varint fits before end and its value stays within the fixnum ceiling.
% local
% -spec vlq_ok(string(), integer(), integer()) -> boolean().
vlq_ok(S, Off, End) ->
    ((Off >= 0) andalso
        (Off < End) andalso
        (al_wrap((Off + vlq_size_at(S, Off))) =< End) andalso
        ((al_at(S, Off) < 192) orelse ((al_at(S, Off) band 63) < 16))).

%% Value of the varint at off (caller has checked vlq-ok).
% local
% -spec vlq_at(string(), integer()) -> integer().
vlq_at(S, Off) ->
    be_int(S, al_wrap((Off + 1)), al_wrap((Off + vlq_size_at(S, Off))), (al_at(S, Off) band 63)).

%% Decode a varint at off as (value . next-offset), or nil when truncated or overflowing.
% -spec quic_vlq_decode(string(), integer()) -> {integer(), integer()} | nil.
quic_vlq_decode(S, Off) ->
    case al_truthy(vlq_ok(S, Off, al_len(S))) of
        true -> al_cons(vlq_at(S, Off), al_wrap((Off + vlq_size_at(S, Off))));
        false -> nil
    end.

%% Like quic-vlq-decode but also rejects non-minimal encodings (required for frame types).
% -spec quic_vlq_decode_min(string(), integer()) -> {integer(), integer()} | nil.
quic_vlq_decode_min(S, Off) ->
    case (al_truthy(vlq_ok(S, Off, al_len(S))) andalso
        (vlq_size_at(S, Off) =:= quic_vlq_len(vlq_at(S, Off)))) of
        true -> al_cons(vlq_at(S, Off), al_wrap((Off + vlq_size_at(S, Off))));
        false -> nil
    end.

%% Read n consecutive varints before end as (values . next-offset), or nil when malformed.
% local
% -spec vlqs(string(), integer(), integer(), integer(), list(integer())) -> {list(integer()), integer()} | nil.
vlqs(S, Off, End, N, Acc) ->
    case (N =< 0) of
        true -> al_cons(lists:reverse(Acc), Off);
        false -> case al_truthy(vlq_ok(S, Off, End)) of
            true -> vlqs(S, al_wrap((Off + vlq_size_at(S, Off))), End, al_wrap((N - 1)), al_cons(vlq_at(S, Off), Acc));
            false -> nil
        end
    end.

%% Bytes needed to encode pn so the peer can recover it given our largest acknowledged packet.
% -spec quic_pn_encode_len(integer(), integer()) -> integer().
quic_pn_encode_len(Pn, LargestAcked) ->
    Num = case (LargestAcked < 0) of
        true -> al_wrap((Pn + 1));
        false -> al_wrap((Pn - LargestAcked))
    end,
    case (Num < 128) of
        true -> 1;
        false -> case (Num < 32768) of
            true -> 2;
            false -> case (Num < 8388608) of
                true -> 3;
                false -> 4
            end
        end
    end.

%% Recover a full packet number from its truncated nbits encoding (RFC 9000 Appendix A.3).
% -spec quic_pn_decode(integer(), integer(), integer()) -> integer().
quic_pn_decode(Largest, Truncated, Nbits) ->
    Expected = case (Largest < 0) of
        true -> 0;
        false -> case (Largest >= vlq_ceiling()) of
            true -> vlq_ceiling();
            false -> al_wrap((Largest + 1))
        end
    end,
    Win = al_wrap((1 bsl (imax(1, imin(32, Nbits)) band 63))),
    Hwin = (Win bsr 1),
    Mask = al_wrap((Win - 1)),
    Cand = (al_wrap((Expected - (Expected band Mask))) bor Truncated),
    case ((Cand =< al_wrap((Expected - Hwin))) andalso (Cand < al_wrap((vlq_ceiling() - Win)))) of
        true -> al_wrap((Cand + Win));
        false -> case ((al_wrap((Cand - Hwin)) > Expected) andalso (Cand >= Win)) of
            true -> al_wrap((Cand - Win));
            false -> Cand
        end
    end.

%% Low n bytes of pn, big-endian.
% local
% -spec pn_bytes(integer(), integer()) -> string().
pn_bytes(Pn, N) ->
    al_sub(be32(Pn), al_wrap((4 - N)), 4).

%% Encode the additional ACK ranges as gap/length varint pairs after the first range.
% local
% -spec enc_ack_ranges(integer(), list({integer(), integer()}), list(string())) -> string().
enc_ack_ranges(PrevLo, Rs, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Hi = al_car(al_car(Rs)),
            Lo = al_cdr(al_car(Rs)),
            enc_ack_ranges(
                Lo,
                al_cdr(Rs),
                al_cons((vlq(al_wrap((al_wrap((PrevLo - Hi)) - 2))) ++ vlq(al_wrap((Hi - Lo)))), Acc)
            )
    end.

%% Encode an ACK frame (type 0x02) from descending ranges.
% local
% -spec enc_ack(integer(), list({integer(), integer()})) -> string().
enc_ack(Delay, Rs) ->
    Hi = al_car(al_car(Rs)),
    Lo = al_cdr(al_car(Rs)),
    (b1(2) ++ vlq(Hi) ++ vlq(Delay) ++ vlq(al_wrap((al_len(Rs) - 1))) ++ vlq(al_wrap((Hi - Lo))) ++ enc_ack_ranges(Lo, al_cdr(Rs), nil)).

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

%% Largest stream count we open or grant (index n has ID 4n+3, so more would pass the fixnum ceiling 2^60-1);
%% received counts up to the RFC 9000 maximum 2^60 are legal and are clamped to it.
% local
% -spec max_stream_count() -> integer().
max_stream_count() ->
    288230376151711744.

%% Count a run of zero bytes (consecutive PADDING frames).
% local
% -spec zero_run(string(), integer(), integer()) -> integer().
zero_run(S, I, End) ->
    case ((I < End) andalso (al_at(S, I) =:= 0)) of
        true -> zero_run(S, al_wrap((I + 1)), End);
        false -> I
    end.

%% Stream count at off as (count . next-offset), nil when truncated or above the RFC 9000 maximum 2^60 (Sections
%% 4.6, 18.2, 19.11, 19.14); 2^60's only encoding (d0 00 .. 00) exceeds the fixnum ceiling and reads as 2^60-1.
% local
% -spec stream_count_at(string(), integer(), integer()) -> {integer(), integer()} | nil.
stream_count_at(S, Off, End) ->
    case al_truthy(vlq_ok(S, Off, End)) of
        true -> al_cons(vlq_at(S, Off), al_wrap((Off + vlq_size_at(S, Off))));
        false -> case ((Off >= 0) andalso
            (al_wrap((Off + 8)) =< End) andalso
            (al_at(S, Off) =:= 208) andalso
            (zero_run(S, al_wrap((Off + 1)), al_wrap((Off + 8))) =:= al_wrap((Off + 8)))) of
            true -> al_cons(vlq_ceiling(), al_wrap((Off + 8)));
            false -> nil
        end
    end.

%% Decode additional ACK ranges, rejecting any that would go below packet number zero.
% local
% -spec dec_ack_ranges(string(), integer(), integer(), integer(), integer(), list({integer(), integer()})) -> {list({integer(), integer()}), integer()} | nil.
dec_ack_ranges(S, P, End, N, PrevLo, Acc) ->
    case (N =< 0) of
        true -> al_cons(lists:reverse(Acc), P);
        false ->
            R = vlqs(S, P, End, 2, nil),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false ->
                    Gap = al_nth(0, al_car(R)),
                    Rl = al_nth(1, al_car(R)),
                    case ((Gap < 0) orelse (PrevLo < 2) orelse (Gap > al_wrap((PrevLo - 2)))) of
                        true -> nil;
                        false ->
                            Hi = al_wrap((al_wrap((PrevLo - Gap)) - 2)),
                            case ((Rl < 0) orelse (Rl > Hi)) of
                                true -> nil;
                                false ->
                                    dec_ack_ranges(
                                        S,
                                        al_cdr(R),
                                        End,
                                        al_wrap((N - 1)),
                                        al_wrap((Hi - Rl)),
                                        al_cons(al_cons(Hi, al_wrap((Hi - Rl))), Acc)
                                    )
                            end
                    end
            end
    end.

%% Decode an ACK frame body (ECN counts are parsed and discarded for type 0x03).
% local
% -spec dec_ack(string(), integer(), integer(), boolean()) -> {qframe(), integer()} | nil.
dec_ack(S, P, End, Ecn) ->
    R = vlqs(S, P, End, 4, nil),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false ->
            Vs = al_car(R),
            Largest = al_nth(0, Vs),
            Delay = al_nth(1, Vs),
            Cnt = al_nth(2, Vs),
            First = al_nth(3, Vs),
            case ((First > Largest) orelse (Cnt > 256)) of
                true -> nil;
                false ->
                    Rr = dec_ack_ranges(S, al_cdr(R), End, Cnt, al_wrap((Largest - First)), nil),
                    case (Rr =:= nil orelse Rr =:= []) of
                        true -> nil;
                        false ->
                            After = case al_truthy(Ecn) of
                                true -> vlqs(S, al_cdr(Rr), End, 3, nil);
                                false -> al_cons(nil, al_cdr(Rr))
                            end,
                            case (After =:= nil orelse After =:= []) of
                                true -> nil;
                                false -> al_cons({fack, Delay, al_cons(al_cons(Largest, al_wrap((Largest - First))), al_car(Rr))}, al_cdr(After))
                            end
                    end
            end
    end.

%% Decode a varint length followed by that many bytes as (bytes . next), or nil.
% local
% -spec dec_lenbytes(string(), integer(), integer()) -> {string(), integer()} | nil.
dec_lenbytes(S, P, End) ->
    case (not al_truthy(vlq_ok(S, P, End))) of
        true -> nil;
        false ->
            N = vlq_at(S, P),
            Q = al_wrap((P + vlq_size_at(S, P))),
            case ((N < 0) orelse (N > al_wrap((End - Q)))) of
                true -> nil;
                false -> al_cons(al_sub(S, Q, al_wrap((Q + N))), al_wrap((Q + N)))
            end
    end.

%% Decode a STREAM frame body using the OFF/LEN/FIN bits of its type byte.
% local
% -spec dec_stream(string(), integer(), integer(), integer()) -> {qframe(), integer()} | nil.
dec_stream(S, P, End, Ft) ->
    case (not al_truthy(vlq_ok(S, P, End))) of
        true -> nil;
        false ->
            Sid = vlq_at(S, P),
            P1 = al_wrap((P + vlq_size_at(S, P))),
            HasOff = ((Ft band 4) =:= 4),
            HasLen = ((Ft band 2) =:= 2),
            case (al_truthy(HasOff) andalso (not al_truthy(vlq_ok(S, P1, End)))) of
                true -> nil;
                false ->
                    Off = case al_truthy(HasOff) of
                        true -> vlq_at(S, P1);
                        false -> 0
                    end,
                    P2 = case al_truthy(HasOff) of
                        true -> al_wrap((P1 + vlq_size_at(S, P1)));
                        false -> P1
                    end,
                    case (al_truthy(HasLen) andalso (not al_truthy(vlq_ok(S, P2, End)))) of
                        true -> nil;
                        false ->
                            N = case al_truthy(HasLen) of
                                true -> vlq_at(S, P2);
                                false -> al_wrap((End - P2))
                            end,
                            P3 = case al_truthy(HasLen) of
                                true -> al_wrap((P2 + vlq_size_at(S, P2)));
                                false -> P2
                            end,
                            case ((N < 0) orelse (N > al_wrap((End - P3))) orelse (Off > al_wrap((vlq_ceiling() - N)))) of
                                true -> nil;
                                false -> al_cons({fstream, Sid, Off, al_sub(S, P3, al_wrap((P3 + N))), ((Ft band 1) =:= 1)}, al_wrap((P3 + N)))
                            end
                    end
            end
    end.

%% Decode a CONNECTION_CLOSE body (transport 0x1c carries the offending frame type).
% local
% -spec dec_close(string(), integer(), integer(), boolean()) -> {qframe(), integer()} | nil.
dec_close(S, P, End, App) ->
    R = vlqs(
        S,
        P,
        End,
        case al_truthy(App) of
            true -> 1;
            false -> 2
        end,
        nil
    ),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false ->
            Rs = dec_lenbytes(S, al_cdr(R), End),
            case (Rs =:= nil orelse Rs =:= []) of
                true -> nil;
                false ->
                    al_cons({fconnclose, App, al_nth(0, al_car(R)), case al_truthy(App) of
    true -> 0;
    false -> al_nth(1, al_car(R))
end, al_car(Rs)}, al_cdr(Rs))
            end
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

%% True when the keys can protect packets.
% local
% -spec keys_ok(qkeys()) -> boolean().
keys_ok(K) ->
    (al_len(qkeys_key(K)) =:= 32).

%% Derive ChaCha20-Poly1305 packet keys from a traffic secret with the RFC 9001 labels.
% -spec quic_derive_keys(string()) -> qkeys().
quic_derive_keys(Secret) ->
    make_qkeys(
        acr_tls:hkdf_expand_label(Secret, "quic key", "", 32),
        acr_tls:hkdf_expand_label(Secret, "quic iv", "", 12),
        acr_tls:hkdf_expand_label(Secret, "quic hp", "", 32)
    ).

%% RFC 9001 Section 5.2 Initial secrets (client . server) for the client's original DCID.
% -spec quic_initial_secrets(string()) -> {string(), string()}.
quic_initial_secrets(Odcid) ->
    Init = acr_tls:hkdf_extract(hexc("38762cf7f55934b34d179ae6a4c80cadccbb7f0a"), Odcid),
    al_cons(acr_tls:hkdf_expand_label(Init, "client in", "", 32), acr_tls:hkdf_expand_label(Init, "server in", "", 32)).

%% Per-packet AEAD nonce: the IV XORed with the left-padded packet number.
% local
% -spec pn_nonce(string(), integer()) -> string().
pn_nonce(Iv, Pn) ->
    xor_bytes(Iv, (zeros(4) ++ be64(Pn))).

%% ChaCha20 header protection mask (RFC 9001 Section 5.4.4): counter and nonce come from the sample.
% local
% -spec hp_mask(string(), string()) -> string().
hp_mask(Hp, Sample) ->
    al_sub(acr_tls:chacha20_block(Hp, bytes_u32_at(Sample, 0), al_sub(Sample, 4, 16)), 0, 5).

%% Append zero bytes (PADDING frames) until payload has at least n bytes.
% local
% -spec pad_min(string(), integer()) -> string().
pad_min(Payload, N) ->
    case (al_len(Payload) >= N) of
        true -> Payload;
        false -> (Payload ++ zeros(al_wrap((N - al_len(Payload)))))
    end.

%% Encrypt payload under hdr (ending with the packet number) and apply header protection.
% local
% -spec protect(string(), integer(), integer(), integer(), string(), qkeys(), boolean()) -> string().
protect(Hdr, Pnoff, Pnlen, Pn, Payload, K, Long) ->
    Ct = acr_tls:aead_encrypt(qkeys_key(K), pn_nonce(qkeys_iv(K), Pn), Hdr, Payload),
    Soff = al_wrap((4 - Pnlen)),
    Mask = hp_mask(qkeys_hp(K), al_sub(Ct, Soff, al_wrap((Soff + 16)))),
    B0 = (al_at(Hdr, 0) bxor (al_at(Mask, 0) band case al_truthy(Long) of
    true -> 15;
    false -> 31
end)),
    Pnm = xor_bytes(al_sub(Hdr, Pnoff, al_wrap((Pnoff + Pnlen))), al_sub(Mask, 1, al_wrap((1 + Pnlen)))),
    (b1(B0) ++ al_sub(Hdr, 1, Pnoff) ++ Pnm ++ Ct).

%% Build a protected 1-RTT short header packet (spin and key phase bits zero).
% -spec quic_protect_short(string(), integer(), integer(), string(), qkeys()) -> string().
quic_protect_short(Dcid, Pn, LargestAcked, Payload, K) ->
    Pnlen = quic_pn_encode_len(Pn, LargestAcked),
    Hdr = (b1((64 bor al_wrap((Pnlen - 1)))) ++ Dcid ++ pn_bytes(Pn, Pnlen)),
    protect(Hdr, al_wrap((1 + al_len(Dcid))), Pnlen, Pn, pad_min(Payload, al_wrap((4 - Pnlen))), K, nil).

%% Build a protected long header packet; ptype 0 is Initial (with token) and 2 is Handshake.
% -spec quic_protect_long(integer(), string(), string(), string(), integer(), integer(), string(), qkeys()) -> string().
quic_protect_long(Ptype, Dcid, Scid, Token, Pn, LargestAcked, Payload, K) ->
    Pnlen = quic_pn_encode_len(Pn, LargestAcked),
    Pl = pad_min(Payload, al_wrap((4 - Pnlen))),
    H0 = (b1((192 bor (al_wrap((Ptype bsl 4)) bor al_wrap((Pnlen - 1))))) ++ be32(1) ++ b1(al_len(Dcid)) ++ Dcid ++ b1(al_len(Scid)) ++ Scid ++ case (Ptype =:= 0) of
    true -> (vlq(al_len(Token)) ++ Token);
    false -> ""
end),
    Lenv = vlq(al_wrap((Pnlen + al_wrap((al_len(Pl) + 16))))),
    Hdr = (H0 ++ Lenv ++ pn_bytes(Pn, Pnlen)),
    protect(Hdr, al_wrap((al_len(H0) + al_len(Lenv))), Pnlen, Pn, Pl, K, true).

%% Parse the invariant and version 1 header fields of the first packet in s; short headers use
%% short-dcid-len. Returns nil for malformed, Retry, 0-RTT-less version mismatches and truncation.
% -spec quic_parse_header(string(), integer()) -> qhdr() | nil.
quic_parse_header(S, ShortDcidLen) ->
    N = al_len(S),
    case (N < 1) of
        true -> nil;
        false -> case ((al_at(S, 0) band 64) =:= 0) of
            true -> nil;
            false -> case ((al_at(S, 0) band 128) =:= 0) of
                true -> case ((ShortDcidLen < 0) orelse (ShortDcidLen > 20) orelse (N < al_wrap((1 + ShortDcidLen)))) of
                    true -> nil;
                    false -> make_qhdr(nil, 3, al_sub(S, 1, al_wrap((1 + ShortDcidLen))), "", "", al_wrap((1 + ShortDcidLen)), N)
                end;
                false -> case ((N < 7) orelse (not (rd32(S, 1) =:= 1))) of
                    true -> nil;
                    false -> Ptype = ((al_at(S, 0) bsr 4) band 3),
                    Dl = al_at(S, 5),
                    P1 = al_wrap((6 + Dl)),
                    case ((Dl > 20) orelse (P1 >= N) orelse (Ptype =:= 3)) of
                        true -> nil;
                        false ->
                            Sl = al_at(S, P1),
                            P2 = al_wrap((al_wrap((P1 + 1)) + Sl)),
                            case ((Sl > 20) orelse (P2 > N)) of
                                true -> nil;
                                false ->
                                    Tk = case (Ptype =:= 0) of
                                        true -> dec_lenbytes(S, P2, N);
                                        false -> al_cons("", P2)
                                    end,
                                    case ((Tk =:= nil orelse Tk =:= []) orelse (not al_truthy(vlq_ok(S, al_cdr(Tk), N)))) of
                                        true -> nil;
                                        false ->
                                            Plen = vlq_at(S, al_cdr(Tk)),
                                            Pnoff = al_wrap((al_cdr(Tk) + vlq_size_at(S, al_cdr(Tk)))),
                                            case ((Plen < 0) orelse (Plen > al_wrap((N - Pnoff)))) of
                                                true -> nil;
                                                false ->
                                                    make_qhdr(
                                                        true,
                                                        Ptype,
                                                        al_sub(S, 6, P1),
                                                        al_sub(S, al_wrap((P1 + 1)), P2),
                                                        al_car(Tk),
                                                        Pnoff,
                                                        al_wrap((Pnoff + Plen))
                                                    )
                                            end
                                    end
                            end
                    end
                end
            end
        end
    end.

%% True when the reserved bits of an unmasked first byte are set (long 0x0c, short 0x18).
% local
% -spec reserved_set(boolean(), integer()) -> boolean().
reserved_set(Long, B0) ->
    (not ((B0 band case al_truthy(Long) of
    true -> 12;
    false -> 24
end) =:= 0)).

%% Remove header protection and authenticate the packet; nil on any failure, including nonzero
%% reserved bits after unmasking and a short header Key Phase of 1 (key updates are not implemented).
% -spec quic_unprotect(string(), qhdr(), qkeys(), integer()) -> qpacket() | nil.
quic_unprotect(Pkt, H, K, Largest) ->
    Up = unprotect_any(Pkt, H, K, Largest),
    case ((Up =:= nil orelse Up =:= []) orelse al_truthy(reserved_set(qhdr_long(H), qpacket_first(Up)))) of
        true -> nil;
        false -> Up
    end.

%% Header protection removal and AEAD authentication leaving the reserved bits to the caller, which
%% must close with PROTOCOL_VIOLATION when they are set (RFC 9000 Section 17.2); a short header with
%% Key Phase 1 is dropped before decryption since this endpoint never holds next-phase keys.
% local
% -spec unprotect_any(string(), qhdr(), qkeys(), integer()) -> qpacket() | nil.
unprotect_any(Pkt, H, K, Largest) ->
    Pnoff = qhdr_pnoff(H),
    End = qhdr_end(H),
    Long = qhdr_long(H),
    case ((not al_truthy(keys_ok(K))) orelse (al_wrap((Pnoff + 20)) > End) orelse (End > al_len(Pkt))) of
        true -> nil;
        false ->
            Mask = hp_mask(qkeys_hp(K), al_sub(Pkt, al_wrap((Pnoff + 4)), al_wrap((Pnoff + 20)))),
            B0 = (al_at(Pkt, 0) bxor (al_at(Mask, 0) band case al_truthy(Long) of
    true -> 15;
    false -> 31
end)),
            Pnlen = al_wrap(((B0 band 3) + 1)),
            Pnraw = xor_bytes(al_sub(Pkt, Pnoff, al_wrap((Pnoff + Pnlen))), al_sub(Mask, 1, al_wrap((1 + Pnlen)))),
            Pn = quic_pn_decode(Largest, be_int(Pnraw, 0, al_len(Pnraw), 0), al_wrap((8 * Pnlen))),
            case ((not al_truthy(Long)) andalso ((B0 band 4) =:= 4)) of
                true -> nil;
                false ->
                    Hdr = (b1(B0) ++ al_sub(Pkt, 1, Pnoff) ++ Pnraw),
                    Pt = acr_tls:aead_decrypt(
                        qkeys_key(K),
                        pn_nonce(qkeys_iv(K), Pn),
                        Hdr,
                        al_sub(Pkt, al_wrap((Pnoff + Pnlen)), End)
                    ),
                    case (Pt =:= nil orelse Pt =:= []) of
                        true -> nil;
                        false -> make_qpacket(Pn, Pt, B0)
                    end
            end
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

make_quicstats(State, Cwnd, Ssthresh, Bif, Sent, Recv, Lost, Retx, Dropped, SrttUs, PeerCode, LocalCode, Streams) -> #quicstats{state = State, cwnd = Cwnd, ssthresh = Ssthresh, bif = Bif, sent = Sent, recv = Recv, lost = Lost, retx = Retx, dropped = Dropped, srtt_us = SrttUs, peer_code = PeerCode, local_code = LocalCode, streams = Streams}.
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

make_qsent(Pn, Time, Size, Frames) -> #qsent{pn = Pn, time = Time, size = Size, frames = Frames}.
qsent_p(X) -> is_record(X, qsent).
qsent_pn(#qsent{pn = Val}) -> Val.
qsent_with_pn(Rec, Val) -> Rec#qsent{pn = Val}.
qsent_time(#qsent{time = Val}) -> Val.
qsent_with_time(Rec, Val) -> Rec#qsent{time = Val}.
qsent_size(#qsent{size = Val}) -> Val.
qsent_with_size(Rec, Val) -> Rec#qsent{size = Val}.
qsent_frames(#qsent{frames = Val}) -> Val.
qsent_with_frames(Rec, Val) -> Rec#qsent{frames = Val}.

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

make_qstream(Id, TxBuf, TxOff, TxFin, TxFinSent, TxMax, TxReset, RxChunks, RxOff, RxReady, RxReadyLen, RxFin, RxHigh, RxMax, RxRead, RxReset, FinDelivered) -> #qstream{id = Id, tx_buf = TxBuf, tx_off = TxOff, tx_fin = TxFin, tx_fin_sent = TxFinSent, tx_max = TxMax, tx_reset = TxReset, rx_chunks = RxChunks, rx_off = RxOff, rx_ready = RxReady, rx_ready_len = RxReadyLen, rx_fin = RxFin, rx_high = RxHigh, rx_max = RxMax, rx_read = RxRead, rx_reset = RxReset, fin_delivered = FinDelivered}.
qstream_p(X) -> is_record(X, qstream).
qstream_id(#qstream{id = Val}) -> Val.
qstream_with_id(Rec, Val) -> Rec#qstream{id = Val}.
qstream_tx_buf(#qstream{tx_buf = Val}) -> Val.
qstream_with_tx_buf(Rec, Val) -> Rec#qstream{tx_buf = Val}.
qstream_tx_off(#qstream{tx_off = Val}) -> Val.
qstream_with_tx_off(Rec, Val) -> Rec#qstream{tx_off = Val}.
qstream_tx_fin(#qstream{tx_fin = Val}) -> Val.
qstream_with_tx_fin(Rec, Val) -> Rec#qstream{tx_fin = Val}.
qstream_tx_fin_sent(#qstream{tx_fin_sent = Val}) -> Val.
qstream_with_tx_fin_sent(Rec, Val) -> Rec#qstream{tx_fin_sent = Val}.
qstream_tx_max(#qstream{tx_max = Val}) -> Val.
qstream_with_tx_max(Rec, Val) -> Rec#qstream{tx_max = Val}.
qstream_tx_reset(#qstream{tx_reset = Val}) -> Val.
qstream_with_tx_reset(Rec, Val) -> Rec#qstream{tx_reset = Val}.
qstream_rx_chunks(#qstream{rx_chunks = Val}) -> Val.
qstream_with_rx_chunks(Rec, Val) -> Rec#qstream{rx_chunks = Val}.
qstream_rx_off(#qstream{rx_off = Val}) -> Val.
qstream_with_rx_off(Rec, Val) -> Rec#qstream{rx_off = Val}.
qstream_rx_ready(#qstream{rx_ready = Val}) -> Val.
qstream_with_rx_ready(Rec, Val) -> Rec#qstream{rx_ready = Val}.
qstream_rx_ready_len(#qstream{rx_ready_len = Val}) -> Val.
qstream_with_rx_ready_len(Rec, Val) -> Rec#qstream{rx_ready_len = Val}.
qstream_rx_fin(#qstream{rx_fin = Val}) -> Val.
qstream_with_rx_fin(Rec, Val) -> Rec#qstream{rx_fin = Val}.
qstream_rx_high(#qstream{rx_high = Val}) -> Val.
qstream_with_rx_high(Rec, Val) -> Rec#qstream{rx_high = Val}.
qstream_rx_max(#qstream{rx_max = Val}) -> Val.
qstream_with_rx_max(Rec, Val) -> Rec#qstream{rx_max = Val}.
qstream_rx_read(#qstream{rx_read = Val}) -> Val.
qstream_with_rx_read(Rec, Val) -> Rec#qstream{rx_read = Val}.
qstream_rx_reset(#qstream{rx_reset = Val}) -> Val.
qstream_with_rx_reset(Rec, Val) -> Rec#qstream{rx_reset = Val}.
qstream_fin_delivered(#qstream{fin_delivered = Val}) -> Val.
qstream_with_fin_delivered(Rec, Val) -> Rec#qstream{fin_delivered = Val}.

make_qcong(Cwnd, Ssthresh, Bif, Recovery, Srtt, Rttvar, Latest, PtoCount, Probes) -> #qcong{cwnd = Cwnd, ssthresh = Ssthresh, bif = Bif, recovery = Recovery, srtt = Srtt, rttvar = Rttvar, latest = Latest, pto_count = PtoCount, probes = Probes}.
qcong_p(X) -> is_record(X, qcong).
qcong_cwnd(#qcong{cwnd = Val}) -> Val.
qcong_with_cwnd(Rec, Val) -> Rec#qcong{cwnd = Val}.
qcong_ssthresh(#qcong{ssthresh = Val}) -> Val.
qcong_with_ssthresh(Rec, Val) -> Rec#qcong{ssthresh = Val}.
qcong_bif(#qcong{bif = Val}) -> Val.
qcong_with_bif(Rec, Val) -> Rec#qcong{bif = Val}.
qcong_recovery(#qcong{recovery = Val}) -> Val.
qcong_with_recovery(Rec, Val) -> Rec#qcong{recovery = Val}.
qcong_srtt(#qcong{srtt = Val}) -> Val.
qcong_with_srtt(Rec, Val) -> Rec#qcong{srtt = Val}.
qcong_rttvar(#qcong{rttvar = Val}) -> Val.
qcong_with_rttvar(Rec, Val) -> Rec#qcong{rttvar = Val}.
qcong_latest(#qcong{latest = Val}) -> Val.
qcong_with_latest(Rec, Val) -> Rec#qcong{latest = Val}.
qcong_pto_count(#qcong{pto_count = Val}) -> Val.
qcong_with_pto_count(Rec, Val) -> Rec#qcong{pto_count = Val}.
qcong_probes(#qcong{probes = Val}) -> Val.
qcong_with_probes(Rec, Val) -> Rec#qcong{probes = Val}.

make_qflow(PeerMaxData, TxData, RxMaxData, RxData, RxRead, PeerSdBl, PeerSdBr, PeerSdUni, PeerMaxBidi, PeerMaxUni, NextBidi, NextUni, PeerBidiCount, PeerUniCount, OurMaxBidi, OurMaxUni, PeerBidiClosed, PeerUniClosed) -> #qflow{peer_max_data = PeerMaxData, tx_data = TxData, rx_max_data = RxMaxData, rx_data = RxData, rx_read = RxRead, peer_sd_bl = PeerSdBl, peer_sd_br = PeerSdBr, peer_sd_uni = PeerSdUni, peer_max_bidi = PeerMaxBidi, peer_max_uni = PeerMaxUni, next_bidi = NextBidi, next_uni = NextUni, peer_bidi_count = PeerBidiCount, peer_uni_count = PeerUniCount, our_max_bidi = OurMaxBidi, our_max_uni = OurMaxUni, peer_bidi_closed = PeerBidiClosed, peer_uni_closed = PeerUniClosed}.
qflow_p(X) -> is_record(X, qflow).
qflow_peer_max_data(#qflow{peer_max_data = Val}) -> Val.
qflow_with_peer_max_data(Rec, Val) -> Rec#qflow{peer_max_data = Val}.
qflow_tx_data(#qflow{tx_data = Val}) -> Val.
qflow_with_tx_data(Rec, Val) -> Rec#qflow{tx_data = Val}.
qflow_rx_max_data(#qflow{rx_max_data = Val}) -> Val.
qflow_with_rx_max_data(Rec, Val) -> Rec#qflow{rx_max_data = Val}.
qflow_rx_data(#qflow{rx_data = Val}) -> Val.
qflow_with_rx_data(Rec, Val) -> Rec#qflow{rx_data = Val}.
qflow_rx_read(#qflow{rx_read = Val}) -> Val.
qflow_with_rx_read(Rec, Val) -> Rec#qflow{rx_read = Val}.
qflow_peer_sd_bl(#qflow{peer_sd_bl = Val}) -> Val.
qflow_with_peer_sd_bl(Rec, Val) -> Rec#qflow{peer_sd_bl = Val}.
qflow_peer_sd_br(#qflow{peer_sd_br = Val}) -> Val.
qflow_with_peer_sd_br(Rec, Val) -> Rec#qflow{peer_sd_br = Val}.
qflow_peer_sd_uni(#qflow{peer_sd_uni = Val}) -> Val.
qflow_with_peer_sd_uni(Rec, Val) -> Rec#qflow{peer_sd_uni = Val}.
qflow_peer_max_bidi(#qflow{peer_max_bidi = Val}) -> Val.
qflow_with_peer_max_bidi(Rec, Val) -> Rec#qflow{peer_max_bidi = Val}.
qflow_peer_max_uni(#qflow{peer_max_uni = Val}) -> Val.
qflow_with_peer_max_uni(Rec, Val) -> Rec#qflow{peer_max_uni = Val}.
qflow_next_bidi(#qflow{next_bidi = Val}) -> Val.
qflow_with_next_bidi(Rec, Val) -> Rec#qflow{next_bidi = Val}.
qflow_next_uni(#qflow{next_uni = Val}) -> Val.
qflow_with_next_uni(Rec, Val) -> Rec#qflow{next_uni = Val}.
qflow_peer_bidi_count(#qflow{peer_bidi_count = Val}) -> Val.
qflow_with_peer_bidi_count(Rec, Val) -> Rec#qflow{peer_bidi_count = Val}.
qflow_peer_uni_count(#qflow{peer_uni_count = Val}) -> Val.
qflow_with_peer_uni_count(Rec, Val) -> Rec#qflow{peer_uni_count = Val}.
qflow_our_max_bidi(#qflow{our_max_bidi = Val}) -> Val.
qflow_with_our_max_bidi(Rec, Val) -> Rec#qflow{our_max_bidi = Val}.
qflow_our_max_uni(#qflow{our_max_uni = Val}) -> Val.
qflow_with_our_max_uni(Rec, Val) -> Rec#qflow{our_max_uni = Val}.
qflow_peer_bidi_closed(#qflow{peer_bidi_closed = Val}) -> Val.
qflow_with_peer_bidi_closed(Rec, Val) -> Rec#qflow{peer_bidi_closed = Val}.
qflow_peer_uni_closed(#qflow{peer_uni_closed = Val}) -> Val.
qflow_with_peer_uni_closed(Rec, Val) -> Rec#qflow{peer_uni_closed = Val}.

make_qcnt(Sent, Recv, Lost, Retx, Dropped, AppElic) -> #qcnt{sent = Sent, recv = Recv, lost = Lost, retx = Retx, dropped = Dropped, app_elic = AppElic}.
qcnt_p(X) -> is_record(X, qcnt).
qcnt_sent(#qcnt{sent = Val}) -> Val.
qcnt_with_sent(Rec, Val) -> Rec#qcnt{sent = Val}.
qcnt_recv(#qcnt{recv = Val}) -> Val.
qcnt_with_recv(Rec, Val) -> Rec#qcnt{recv = Val}.
qcnt_lost(#qcnt{lost = Val}) -> Val.
qcnt_with_lost(Rec, Val) -> Rec#qcnt{lost = Val}.
qcnt_retx(#qcnt{retx = Val}) -> Val.
qcnt_with_retx(Rec, Val) -> Rec#qcnt{retx = Val}.
qcnt_dropped(#qcnt{dropped = Val}) -> Val.
qcnt_with_dropped(Rec, Val) -> Rec#qcnt{dropped = Val}.
qcnt_app_elic(#qcnt{app_elic = Val}) -> Val.
qcnt_with_app_elic(Rec, Val) -> Rec#qcnt{app_elic = Val}.

make_qhs(Priv, Pub, Random, Transcript, HsSecret, CHs, SHs, PeerKey, Step) -> #qhs{priv = Priv, pub = Pub, random = Random, transcript = Transcript, hs_secret = HsSecret, c_hs = CHs, s_hs = SHs, peer_key = PeerKey, step = Step}.
qhs_p(X) -> is_record(X, qhs).
qhs_priv(#qhs{priv = Val}) -> Val.
qhs_with_priv(Rec, Val) -> Rec#qhs{priv = Val}.
qhs_pub(#qhs{pub = Val}) -> Val.
qhs_with_pub(Rec, Val) -> Rec#qhs{pub = Val}.
qhs_random(#qhs{random = Val}) -> Val.
qhs_with_random(Rec, Val) -> Rec#qhs{random = Val}.
qhs_transcript(#qhs{transcript = Val}) -> Val.
qhs_with_transcript(Rec, Val) -> Rec#qhs{transcript = Val}.
qhs_hs_secret(#qhs{hs_secret = Val}) -> Val.
qhs_with_hs_secret(Rec, Val) -> Rec#qhs{hs_secret = Val}.
qhs_c_hs(#qhs{c_hs = Val}) -> Val.
qhs_with_c_hs(Rec, Val) -> Rec#qhs{c_hs = Val}.
qhs_s_hs(#qhs{s_hs = Val}) -> Val.
qhs_with_s_hs(Rec, Val) -> Rec#qhs{s_hs = Val}.
qhs_peer_key(#qhs{peer_key = Val}) -> Val.
qhs_with_peer_key(Rec, Val) -> Rec#qhs{peer_key = Val}.
qhs_step(#qhs{step = Val}) -> Val.
qhs_with_step(Rec, Val) -> Rec#qhs{step = Val}.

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

make_qconn(Client, Fd, Ip, Port, Dcid, Scid, Odcid, Cfg, State, Sp0, Sp1, Sp2, Streams, Sendq, NewStreams, Flow, Cc, Cnt, Hs, Reads, Accepts, Readys, Endpoint, Early, LastRx, ErrCode, ErrReason, PeerCode, LocalCode, CloseReq, CloseCode, CloseReason, CloseDgram, CloseResends, CloseDue, Linger, Discard, Announced, Born, RxBytes, TxBytes, Validated, PathResps) -> #qconn{client = Client, fd = Fd, ip = Ip, port = Port, dcid = Dcid, scid = Scid, odcid = Odcid, cfg = Cfg, state = State, sp0 = Sp0, sp1 = Sp1, sp2 = Sp2, streams = Streams, sendq = Sendq, new_streams = NewStreams, flow = Flow, cc = Cc, cnt = Cnt, hs = Hs, reads = Reads, accepts = Accepts, readys = Readys, endpoint = Endpoint, early = Early, last_rx = LastRx, err_code = ErrCode, err_reason = ErrReason, peer_code = PeerCode, local_code = LocalCode, close_req = CloseReq, close_code = CloseCode, close_reason = CloseReason, close_dgram = CloseDgram, close_resends = CloseResends, close_due = CloseDue, linger = Linger, discard = Discard, announced = Announced, born = Born, rx_bytes = RxBytes, tx_bytes = TxBytes, validated = Validated, path_resps = PathResps}.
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

%% Fresh packet number space with the given keys.
% local
% -spec new_space(qkeys(), qkeys()) -> qspace().
new_space(Tx, Rx) ->
    make_qspace(0, -1, nil, 0, nil, -1, {sntip}, nil, 0, {cktip}, 0, "", Tx, Rx).

%% Fresh stream with the given send and receive limits.
% local
% -spec new_stream(integer(), integer(), integer()) -> qstream().
new_stream(Sid, TxMax, RxMax) ->
    make_qstream(Sid, "", 0, nil, nil, TxMax, nil, {cktip}, 0, nil, 0, -1, 0, RxMax, 0, -1, nil).

%% Derive 32 independent bytes for purpose label from a connection seed.
% local
% -spec seed_bytes(string(), string()) -> string().
seed_bytes(Seed, Label) ->
    hmac_sha256(Seed, Label).

%% 32-byte seed from three kernel CSPRNG UUIDs.
% local
% !caps: !fs-ro
% -spec random_seed() -> string().
random_seed() ->
    sha256((read_file("/proc/sys/kernel/random/uuid") ++ read_file("/proc/sys/kernel/random/uuid") ++ read_file("/proc/sys/kernel/random/uuid"))).

%% Build connection state; Initial keys come from the client's original DCID.
% local
% -spec new_conn(boolean(), integer(), string(), integer(), string(), string(), string(), quicconfig(), string(), integer(), pid() | nil) -> qconn().
new_conn(Client, Fd, Ip, Port, Dcid, Scid, Odcid, Cfg, Seed, Now, Endpoint) ->
    Secs = quic_initial_secrets(Odcid),
    Ck = quic_derive_keys(al_car(Secs)),
    Sk = quic_derive_keys(al_cdr(Secs)),
    Priv = seed_bytes(Seed, "x25519"),
    Ms = quicconfig_max_streams(Cfg),
    Flow = make_qflow(0, 0, quicconfig_max_data(Cfg), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, Ms, Ms, 0, 0),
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
        end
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
        make_qcong(12000, 1000000000000, 0, 0, 333000000, 166000000, 0, 0, 0),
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
        0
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

%% Sum the in-flight bytes of sent packets.
% local
% -spec sent_bytes(list(qsent()), integer()) -> integer().
sent_bytes(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false -> sent_bytes(al_cdr(Ps), al_wrap((Acc + qsent_size(al_car(Ps)))))
    end.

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
                    qspace_with_sent(qspace_with_rx(qspace_with_tx(Sp, no_keys()), no_keys()), {sntip}),
                    nil
                ),
                nil
            )
        ),
        qcong_with_bif(Cc, imax(0, al_wrap((qcong_bif(Cc) - Freed))))
    ).

%% Keep at most n leading ranges.
% local
% -spec take_ranges(list({integer(), integer()}), integer(), list({integer(), integer()})) -> list({integer(), integer()}).
take_ranges(Rs, N, Acc) ->
    case ((Rs =:= nil orelse Rs =:= []) orelse (N =< 0)) of
        true -> lists:reverse(Acc);
        false -> take_ranges(al_cdr(Rs), al_wrap((N - 1)), al_cons(al_car(Rs), Acc))
    end.

%% Insert pn into descending disjoint ranges, merging neighbours; prefix holds ranges already passed.
% local
% -spec ranges_add_loop(list({integer(), integer()}), integer(), list({integer(), integer()})) -> list({integer(), integer()}).
ranges_add_loop(Rs, Pn, Prefix) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> (lists:reverse(Prefix) ++ [al_cons(Pn, Pn)]);
        false ->
            Hi = al_car(al_car(Rs)),
            Lo = al_cdr(al_car(Rs)),
            case (Pn > al_wrap((Hi + 1))) of
                true -> (lists:reverse(Prefix) ++ al_cons(al_cons(Pn, Pn), Rs));
                false -> case (Pn =:= al_wrap((Hi + 1))) of
                    true -> (lists:reverse(Prefix) ++ al_cons(al_cons(Pn, Lo), al_cdr(Rs)));
                    false -> case (Pn >= Lo) of
                        true -> (lists:reverse(Prefix) ++ Rs);
                        false -> case (Pn =:= al_wrap((Lo - 1))) of
                            true -> Rest = al_cdr(Rs),
                            case ((not (Rest =:= nil orelse Rest =:= [])) andalso (al_car(al_car(Rest)) =:= al_wrap((Pn - 1)))) of
                                true -> (lists:reverse(Prefix) ++ al_cons(al_cons(Hi, al_cdr(al_car(Rest))), al_cdr(Rest)));
                                false -> (lists:reverse(Prefix) ++ al_cons(al_cons(Hi, Pn), Rest))
                            end;
                            false -> ranges_add_loop(al_cdr(Rs), Pn, al_cons(al_car(Rs), Prefix))
                        end
                    end
                end
            end
    end.

%% Ranges after the first n (the ones take-ranges drops).
% local
% -spec drop_ranges(list({integer(), integer()}), integer()) -> list({integer(), integer()}).
drop_ranges(Rs, N) ->
    case ((Rs =:= nil orelse Rs =:= []) orelse (N =< 0)) of
        true -> Rs;
        false -> drop_ranges(al_cdr(Rs), al_wrap((N - 1)))
    end.

%% Record pn in the received ranges (keeping the 32 most recent) and raise the replay floor past every
%% evicted range so an evicted packet can never be processed again; returns (ranges . floor).
% -spec quic_pn_window_add(list({integer(), integer()}), integer(), integer()) -> {list({integer(), integer()}), integer()}.
quic_pn_window_add(Rs, Floor, Pn) ->
    All = ranges_add_loop(Rs, Pn, nil),
    Gone = drop_ranges(All, 32),
    al_cons(take_ranges(All, 32, nil), case (Gone =:= nil orelse Gone =:= []) of
    true -> Floor;
    false -> imax(Floor, al_wrap((al_car(al_car(Gone)) + 1)))
end).

%% True when pn must be ignored: already received or below the replay floor (RFC 9000 Section 12.3).
% -spec quic_pn_window_dup(list({integer(), integer()}), integer(), integer()) -> boolean().
quic_pn_window_dup(Rs, Floor, Pn) ->
    case (Pn < Floor) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ranges_has(Rs, Pn)
    end.

%% True when pn was already received (duplicate suppression).
% local
% -spec ranges_has(list({integer(), integer()}), integer()) -> boolean().
ranges_has(Rs, Pn) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> nil;
        false -> case ((Pn =< al_car(al_car(Rs))) andalso (Pn >= al_cdr(al_car(Rs)))) of
            true -> true;
            false -> ranges_has(al_cdr(Rs), Pn)
        end
    end.

%% True when pn lies in one of the acknowledged ranges.
% local
% -spec in_ranges(list({integer(), integer()}), integer()) -> boolean().
in_ranges(Rs, Pn) ->
    ranges_has(Rs, Pn).

make_rxins(Chunks, Off, Data, Ok) -> #rxins{chunks = Chunks, off = Off, data = Data, ok = Ok}.
rxins_p(X) -> is_record(X, rxins).
rxins_chunks(#rxins{chunks = Val}) -> Val.
rxins_with_chunks(Rec, Val) -> Rec#rxins{chunks = Val}.
rxins_off(#rxins{off = Val}) -> Val.
rxins_with_off(Rec, Val) -> Rec#rxins{off = Val}.
rxins_data(#rxins{data = Val}) -> Val.
rxins_with_data(Rec, Val) -> Rec#rxins{data = Val}.
rxins_ok(#rxins{ok = Val}) -> Val.
rxins_with_ok(Rec, Val) -> Rec#rxins{ok = Val}.

%% Most out-of-order chunks buffered per stream (legitimate 1000-byte framing of a 256 KiB window
%% needs about 262).
% local
% -spec stream_chunk_cap() -> integer().
stream_chunk_cap() ->
    1024.

%% Most out-of-order CRYPTO chunks buffered per packet number space (a 64 KiB window of 900-byte
%% frames needs about 73).
% local
% -spec crypto_chunk_cap() -> integer().
crypto_chunk_cap() ->
    256.

%% Height of a chunk tree (0 when empty).
% local
% -spec ck_height(chunktree()) -> integer().
ck_height(Ck) ->
    case Ck of
        {cknode, _, _, _, _, H, _} -> H;
        _ -> 0
    end.

%% Number of chunks in a chunk tree, cached in every node so the chunk-cap check is O(1).
% local
% -spec ck_count(chunktree()) -> integer().
ck_count(Ck) ->
    case Ck of
        {cknode, _, _, _, _, _, N} -> N;
        _ -> 0
    end.

%% Node over two subtrees with its cached height and chunk count.
% local
% -spec ck_node(chunktree(), integer(), string(), chunktree()) -> chunktree().
ck_node(L, K, V, R) ->
    {cknode, L, K, V, R, al_wrap((1 + imax(ck_height(L), ck_height(R)))), al_wrap((1 + al_wrap((ck_count(L) + ck_count(R)))))}.

%% Node over subtrees whose heights differ by at most 2, rotated back into AVL balance.
% local
% -spec ck_balance(chunktree(), integer(), string(), chunktree()) -> chunktree().
ck_balance(L, K, V, R) ->
    Hl = ck_height(L),
    Hr = ck_height(R),
    case (Hl > al_wrap((Hr + 1))) of
        true -> case L of
            {cknode, Ll, Lk, Lv, Lr, _, _} -> case (ck_height(Ll) >= ck_height(Lr)) of
                true -> ck_node(Ll, Lk, Lv, ck_node(Lr, K, V, R));
                false ->
                    case Lr of
                        {cknode, Ml, Mk, Mv, Mr, _, _} -> ck_node(ck_node(Ll, Lk, Lv, Ml), Mk, Mv, ck_node(Mr, K, V, R));
                        _ -> ck_node(L, K, V, R)
                    end
            end;
            _ -> ck_node(L, K, V, R)
        end;
        false -> case (Hr > al_wrap((Hl + 1))) of
            true -> case R of
                {cknode, Rl, Rk, Rv, Rr, _, _} -> case (ck_height(Rr) >= ck_height(Rl)) of
                    true -> ck_node(ck_node(L, K, V, Rl), Rk, Rv, Rr);
                    false ->
                        case Rl of
                            {cknode, Ml_1, Mk_1, Mv_1, Mr_1, _, _} -> ck_node(ck_node(L, K, V, Ml_1), Mk_1, Mv_1, ck_node(Mr_1, Rk, Rv, Rr));
                            _ -> ck_node(L, K, V, R)
                        end
                end;
                _ -> ck_node(L, K, V, R)
            end;
            false -> ck_node(L, K, V, R)
        end
    end.

%% Insert the chunk v starting at k (replacing a chunk with an equal start).
% local
% -spec ck_put(chunktree(), integer(), string()) -> chunktree().
ck_put(Ck, K, V) ->
    case Ck of
        {cknode, L, K0, V0, R, _, _} -> case (K < K0) of
            true -> ck_balance(ck_put(L, K, V), K0, V0, R);
            false -> case (K > K0) of
                true -> ck_balance(L, K0, V0, ck_put(R, K, V));
                false -> ck_node(L, K, V, R)
            end
        end;
        _ -> ck_node({cktip}, K, V, {cktip})
    end.

%% Lowest chunk as (start . data), or nil when the tree is empty.
% local
% -spec ck_min(chunktree()) -> {integer(), string()} | nil.
ck_min(Ck) ->
    case Ck of
        {cknode, L, K, V, _, _, _} -> case (ck_count(L) =:= 0) of
            true -> al_cons(K, V);
            false -> ck_min(L)
        end;
        _ -> nil
    end.

%% Tree without its lowest chunk.
% local
% -spec ck_drop_min(chunktree()) -> chunktree().
ck_drop_min(Ck) ->
    case Ck of
        {cknode, L, K, V, R, _, _} -> case (ck_count(L) =:= 0) of
            true -> R;
            false -> ck_balance(ck_drop_min(L), K, V, R)
        end;
        _ -> Ck
    end.

%% Chunk with the greatest start at or below x as (start . data), else best.
% local
% -spec ck_floor(chunktree(), integer(), {integer(), string()} | nil) -> {integer(), string()} | nil.
ck_floor(Ck, X, Best) ->
    case Ck of
        {cknode, L, K, V, R, _, _} -> case (K =:= X) of
            true -> al_cons(K, V);
            false -> case (K < X) of
                true -> ck_floor(R, X, al_cons(K, V));
                false -> ck_floor(L, X, Best)
            end
        end;
        _ -> Best
    end.

%% Chunks starting in [lo, hi) as (start . data) in ascending start order, prepended to acc.
% local
% -spec ck_range(chunktree(), integer(), integer(), list({integer(), string()})) -> list({integer(), string()}).
ck_range(Ck, Lo, Hi, Acc) ->
    case Ck of
        {cknode, L, K, V, R, _, _} -> Acc1 = case (al_wrap((K + 1)) < Hi) of
            true -> ck_range(R, Lo, Hi, Acc);
            false -> Acc
        end,
        Acc2 = case ((K >= Lo) andalso (K < Hi)) of
            true -> al_cons(al_cons(K, V), Acc1);
            false -> Acc1
        end,
        case (K > Lo) of
            true -> ck_range(L, Lo, Hi, Acc2);
            false -> Acc2
        end;
        _ -> Acc
    end.

%% Total bytes buffered in a chunk tree.
% local
% -spec ck_bytes(chunktree()) -> integer().
ck_bytes(Ck) ->
    case Ck of
        {cknode, L, _, V, R, _, _} -> al_wrap((al_len(V) + al_wrap((ck_bytes(L) + ck_bytes(R)))));
        _ -> 0
    end.

%% Maximal sub-ranges of d (placed at off, ending at end) that the ascending buffered chunks cs leave
%% uncovered from a onward, prepended to acc.
% local
% -spec gap_pieces(string(), integer(), integer(), integer(), list({integer(), string()}), list({integer(), string()})) -> list({integer(), string()}).
gap_pieces(D, Off, End, A, Cs, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true ->
            case (A < End) of
                true -> al_cons(al_cons(A, al_sub(D, al_wrap((A - Off)), al_wrap((End - Off)))), Acc);
                false -> Acc
            end;
        false ->
            K = al_car(al_car(Cs)),
            Acc1 = case (A < K) of
                true -> al_cons(al_cons(A, al_sub(D, al_wrap((A - Off)), al_wrap((K - Off)))), Acc);
                false -> Acc
            end,
            gap_pieces(D, Off, End, imax(A, al_wrap((K + al_len(al_cdr(al_car(Cs)))))), al_cdr(Cs), Acc1)
    end.

%% Pieces of d at off that no buffered chunk covers yet. Only the chunk starting at or below off and the
%% chunks starting inside the frame can overlap it, so this costs O(log n) plus the overlapped chunks.
% local
% -spec uncovered_pieces(chunktree(), integer(), string()) -> list({integer(), string()}).
uncovered_pieces(Ck, Off, D) ->
    End = al_wrap((Off + al_len(D))),
    P = ck_floor(Ck, Off, nil),
    A = case (P =:= nil orelse P =:= []) of
        true -> Off;
        false -> imax(Off, al_wrap((al_car(P) + al_len(al_cdr(P)))))
    end,
    gap_pieces(D, Off, End, A, ck_range(Ck, al_wrap((Off + 1)), End, nil), nil).

%% Store disjoint pieces in the chunk tree.
% local
% -spec put_pieces(chunktree(), list({integer(), string()})) -> chunktree().
put_pieces(Ck, Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Ck;
        false -> put_pieces(ck_put(Ck, al_car(al_car(Ps)), al_cdr(al_car(Ps))), al_cdr(Ps))
    end.

%% Drop buffered chunks that start below end (newly covered by contiguous data), lowest first, returning
%% (chunks . tail) where tail is the part of the one chunk that may straddle end.
% local
% -spec absorb(chunktree(), integer(), string()) -> {chunktree(), string()}.
absorb(Ck, End, Tail) ->
    M = ck_min(Ck),
    case (M =:= nil orelse M =:= []) of
        true -> al_cons(Ck, Tail);
        false ->
            K = al_car(M),
            X = al_cdr(M),
            case (K >= End) of
                true -> al_cons(Ck, Tail);
                false ->
                    absorb(
                        ck_drop_min(Ck),
                        End,
                        case (al_wrap((K + al_len(X))) > End) of
                            true -> al_sub(X, al_wrap((End - K)), al_len(X));
                            false -> Tail
                        end
                    )
            end
    end.

%% Pull buffered chunks that start exactly at the contiguous offset rxo (chunks are disjoint and above rxo).
% local
% -spec reasm_drain(chunktree(), integer(), list(string())) -> rxins().
reasm_drain(Ck, Rxo, Acc) ->
    M = ck_min(Ck),
    case (M =:= nil orelse M =:= []) of
        true -> make_rxins(Ck, Rxo, lists:reverse(Acc), true);
        false -> case (not (al_car(M) =:= Rxo)) of
            true -> make_rxins(Ck, Rxo, lists:reverse(Acc), true);
            false -> reasm_drain(ck_drop_min(Ck), al_wrap((Rxo + al_len(al_cdr(M)))), al_cons(al_cdr(M), Acc))
        end
    end.

%% Insert data at off into a reassembly buffer whose contiguous prefix ends at rxo. Overlaps are
%% trimmed on insert so buffered bytes never exceed the receive window, and at most cap chunks are
%% held (ok nil when an insert would exceed it); empty data is a no-op so it never replaces a
%% buffered chunk or spends the chunk cap. The ordered chunk tree keeps every frame, duplicates
%% included, at O(log n) plus the chunks it overlaps, never a pass over every buffered chunk.
% local
% -spec reasm_insert(chunktree(), integer(), integer(), string(), integer()) -> rxins().
reasm_insert(Chunks, Rxo, Off, D, Cap) ->
    End = al_wrap((Off + al_len(D))),
    case ((al_len(D) =:= 0) orelse (End =< Rxo)) of
        true -> make_rxins(Chunks, Rxo, nil, true);
        false -> case (Off =< Rxo) of
            true -> Head = al_sub(D, al_wrap((Rxo - Off)), al_len(D)),
            Ab = absorb(Chunks, End, ""),
            First = case (al_len(al_cdr(Ab)) =:= 0) of
                true -> [Head];
                false -> [al_cdr(Ab), Head]
            end,
            reasm_drain(al_car(Ab), al_wrap((End + al_len(al_cdr(Ab)))), First);
            false -> Ps = uncovered_pieces(Chunks, Off, D),
            case (Ps =:= nil orelse Ps =:= []) of
                true -> make_rxins(Chunks, Rxo, nil, true);
                false -> case (al_wrap((ck_count(Chunks) + al_len(Ps))) > Cap) of
                    true -> make_rxins(Chunks, Rxo, nil, nil);
                    false -> make_rxins(put_pieces(Chunks, Ps), Rxo, nil, true)
                end
            end
        end
    end.

%% Total length of byte chunks.
% local
% -spec chunks_len(list(string()), integer()) -> integer().
chunks_len(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> chunks_len(al_cdr(Xs), al_wrap((Acc + al_len(al_car(Xs)))))
    end.

%% Prepend xs onto acc in reverse (pushes in-order chunks onto a reversed queue).
% local
% -spec rev_onto(list(string()), list(string())) -> list(string()).
rev_onto(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> rev_onto(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Encode one integer transport parameter.
% local
% -spec tp_int(integer(), integer()) -> string().
tp_int(Id, V) ->
    E = vlq(V),
    (vlq(Id) ++ vlq(al_len(E)) ++ E).

%% Encode one byte-string transport parameter.
% local
% -spec tp_bytes(integer(), string()) -> string().
tp_bytes(Id, B) ->
    (vlq(Id) ++ vlq(al_len(B)) ++ B).

%% Our transport parameters (the server also echoes original_destination_connection_id).
% local
% -spec encode_tp(qconn()) -> string().
encode_tp(C) ->
    Cfg = qconn_cfg(C),
    Msd = quicconfig_max_stream_data(Cfg),
    Ms = quicconfig_max_streams(Cfg),
    (case al_truthy(qconn_client(C)) of
    true -> "";
    false -> tp_bytes(0, qconn_odcid(C))
end ++ tp_int(1, quicconfig_idle_ms(Cfg)) ++ tp_int(3, 1452) ++ tp_int(4, quicconfig_max_data(Cfg)) ++ tp_int(5, Msd) ++ tp_int(6, Msd) ++ tp_int(7, Msd) ++ tp_int(8, Ms) ++ tp_int(9, Ms) ++ tp_int(11, 5) ++ tp_bytes(15, qconn_scid(C))).

%% Decode transport parameters into id -> raw value, rejecting duplicates and truncation.
% local
% -spec decode_tp(string(), integer(), #{integer() => string()}) -> #{integer() => string()} | nil.
decode_tp(S, Off, Acc) ->
    case (Off >= al_len(S)) of
        true -> Acc;
        false -> case (not al_truthy(vlq_ok(S, Off, al_len(S)))) of
            true -> nil;
            false -> Id = vlq_at(S, Off),
            Rs = dec_lenbytes(S, al_wrap((Off + vlq_size_at(S, Off))), al_len(S)),
            case ((Rs =:= nil orelse Rs =:= []) orelse maps:is_key(Id, Acc)) of
                true -> nil;
                false -> decode_tp(S, al_cdr(Rs), al_put(Acc, Id, al_car(Rs)))
            end
        end
    end.

%% Integer transport parameter id, dflt when absent, or -1 when malformed.
% local
% -spec tp_get(#{integer() => string()}, integer(), integer()) -> integer().
tp_get(M, Id, Dflt) ->
    case (not maps:is_key(Id, M)) of
        true -> Dflt;
        false ->
            Raw = maps:get(Id, M, nil),
            R = quic_vlq_decode(Raw, 0),
            case ((not (R =:= nil orelse R =:= [])) andalso (al_cdr(R) =:= al_len(Raw))) of
                true -> al_car(R);
                false -> -1
            end
    end.

%% Stream-count transport parameter (initial_max_streams_bidi/uni) clamped to max-stream-count, dflt when
%% absent, or -1 when malformed or above the RFC 9000 Section 18.2 maximum 2^60.
% local
% -spec tp_stream_count(#{integer() => string()}, integer(), integer()) -> integer().
tp_stream_count(M, Id, Dflt) ->
    case (not maps:is_key(Id, M)) of
        true -> Dflt;
        false ->
            Raw = maps:get(Id, M, nil),
            R = stream_count_at(Raw, 0, al_len(Raw)),
            case ((not (R =:= nil orelse R =:= [])) andalso (al_cdr(R) =:= al_len(Raw))) of
                true -> imin(al_car(R), max_stream_count());
                false -> -1
            end
    end.

%% Apply and authenticate the peer's transport parameters (RFC 9000 Sections 7.3, 18.2): a client must
%% not send server-only parameters (0x00, 0x02, 0x0d, 0x10) and, without Retry, neither side sends 0x10.
% local
% -spec apply_peer_tp(qconn(), #{integer() => string()}) -> qconn().
apply_peer_tp(C, M) ->
    Fl = qconn_flow(C),
    Idle = tp_get(M, 1, 0),
    Udp = tp_get(M, 3, 65527),
    Md = tp_get(M, 4, 0),
    Bl = tp_get(M, 5, 0),
    Br = tp_get(M, 6, 0),
    Uni = tp_get(M, 7, 0),
    Mb = tp_stream_count(M, 8, 0),
    Mu = tp_stream_count(M, 9, 0),
    Ade = tp_get(M, 10, 3),
    Mad = tp_get(M, 11, 25),
    Acl = tp_get(M, 14, 2),
    MigBad = (maps:is_key(12, M) andalso (not (al_len(maps:get(12, M, nil)) =:= 0))),
    CidOk = (maps:is_key(15, M) andalso (maps:get(15, M, nil) =:= qconn_dcid(C))),
    OdcidOk = ((not al_truthy(qconn_client(C))) orelse
        (maps:is_key(0, M) andalso (maps:get(0, M, nil) =:= qconn_odcid(C)))),
    RoleOk = case al_truthy(qconn_client(C)) of
        true -> (not maps:is_key(16, M));
        false -> (not (maps:is_key(0, M) orelse maps:is_key(2, M) orelse maps:is_key(13, M) orelse maps:is_key(16, M)))
    end,
    Bad = case MigBad of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Idle < 0) orelse
                (Udp < 1200) orelse
                (Md < 0) orelse
                (Bl < 0) orelse
                (Br < 0) orelse
                (Uni < 0) orelse
                (Mb < 0) orelse
                (Mu < 0) orelse
                (Ade < 0) orelse
                (Ade > 20) orelse
                (Mad < 0) orelse
                (Mad >= 16384) orelse
                (Acl < 2))
    end,
    case (al_truthy(Bad) orelse
        (not al_truthy(CidOk)) orelse
        (not al_truthy(OdcidOk)) orelse
        (not al_truthy(RoleOk))) of
        true -> fail(C, 8, "transport parameter error");
        false ->
            qconn_with_flow(
                C,
                qflow_with_peer_max_uni(
                    qflow_with_peer_max_bidi(
                        qflow_with_peer_sd_uni(
                            qflow_with_peer_sd_br(qflow_with_peer_sd_bl(qflow_with_peer_max_data(Fl, Md), Bl), Br),
                            Uni
                        ),
                        Mb
                    ),
                    Mu
                )
            )
    end.

%% Frame one handshake message as type, 24-bit length and body.
% local
% -spec hs_wrap(integer(), string()) -> string().
hs_wrap(Mt, Body) ->
    (b1(Mt) ++ be24(al_len(Body)) ++ Body).

%% TLS 1.3 handshake secrets (hs-secret c-hs s-hs) from the X25519 secret and hello transcript hash.
% local
% -spec hs_secrets(string(), string()) -> list(string()).
hs_secrets(Shared, Th) ->
    Z = zeros(32),
    Early = acr_tls:hkdf_extract(Z, Z),
    Hs = acr_tls:hkdf_extract(acr_tls:derive_secret(Early, "derived", ""), Shared),
    [
        Hs,
        acr_tls:hkdf_expand_label(Hs, "c hs traffic", Th, 32),
        acr_tls:hkdf_expand_label(Hs, "s hs traffic", Th, 32)
    ].

%% TLS 1.3 application secrets (c-ap . s-ap) from the handshake secret and full transcript hash.
% local
% -spec ap_secrets(string(), string()) -> {string(), string()}.
ap_secrets(Hs, Th) ->
    Master = acr_tls:hkdf_extract(acr_tls:derive_secret(Hs, "derived", ""), zeros(32)),
    al_cons(acr_tls:hkdf_expand_label(Master, "c ap traffic", Th, 32), acr_tls:hkdf_expand_label(Master, "s ap traffic", Th, 32)).

%% Finished verify_data: HMAC of the transcript hash under the finished key of base.
% local
% -spec finished_mac(string(), string()) -> string().
finished_mac(Base, Th) ->
    hmac_sha256(acr_tls:hkdf_expand_label(Base, "finished", "", 32), Th).

%% TLS 1.3 CertificateVerify signed content for the server.
% local
% -spec cv_content(string()) -> string().
cv_content(Th) ->
    (rep_loop(64, " ", nil) ++ "TLS 1.3, server CertificateVerify" ++ b1(0) ++ Th).

%% Encode ALPN as a one-byte length prefix and the protocol name.
% local
% -spec alpn_bytes(string()) -> string().
alpn_bytes(Alpn) ->
    (b1(al_len(Alpn)) ++ Alpn).

%% Start the client handshake by queueing the ClientHello in the Initial space.
% local
% -spec client_start(qconn()) -> qconn().
client_start(C) ->
    Hs = qconn_hs(C),
    Ch = hs_wrap(
        1,
        (qhs_random(Hs) ++ qhs_pub(Hs) ++ alpn_bytes(quicconfig_alpn(qconn_cfg(C))) ++ encode_tp(C))
    ),
    queue_crypto(qconn_with_hs(C, qhs_with_transcript(Hs, Ch)), 0, Ch).

%% Client: ServerHello -> X25519 secret, handshake keys.
% local
% -spec cli_on_sh(qconn(), string(), string()) -> qconn().
cli_on_sh(C, Body, Raw) ->
    case (not (al_len(Body) =:= 64)) of
        true -> fail(C, 306, "bad ServerHello");
        false ->
            Hs = qconn_hs(C),
            Shared = acr_tls:x25519_scalarmult(qhs_priv(Hs), al_sub(Body, 32, 64)),
            case (Shared =:= zeros(32)) of
                true -> fail(C, 303, "degenerate X25519 share");
                false ->
                    Tr = (qhs_transcript(Hs) ++ Raw),
                    Sec = hs_secrets(Shared, sha256(Tr)),
                    Hs2 = qhs_with_step(
                        qhs_with_s_hs(
                            qhs_with_c_hs(qhs_with_hs_secret(qhs_with_transcript(Hs, Tr), al_nth(0, Sec)), al_nth(1, Sec)),
                            al_nth(2, Sec)
                        ),
                        1
                    ),
                    install_keys(
                        qconn_with_hs(C, Hs2),
                        1,
                        quic_derive_keys(al_nth(1, Sec)),
                        quic_derive_keys(al_nth(2, Sec))
                    )
            end
    end.

%% Client: EncryptedExtensions -> ALPN check and peer transport parameters.
% local
% -spec cli_on_ee(qconn(), string(), string()) -> qconn().
cli_on_ee(C, Body, Raw) ->
    case ((al_len(Body) < 1) orelse (al_wrap((1 + al_at(Body, 0))) > al_len(Body))) of
        true -> fail(C, 306, "bad EncryptedExtensions");
        false ->
            Al = al_at(Body, 0),
            Alpn = al_sub(Body, 1, al_wrap((1 + Al))),
            Tpm = decode_tp(Body, al_wrap((1 + Al)), #{}),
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

%% Client: Certificate (raw Ed25519 key) -> pin check.
% local
% -spec cli_on_cert(qconn(), string(), string()) -> qconn().
cli_on_cert(C, Body, Raw) ->
    Pin = quicconfig_pub(qconn_cfg(C)),
    Hs = qconn_hs(C),
    case (not (al_len(Body) =:= 32)) of
        true -> fail(C, 298, "bad certificate");
        false -> case ((al_len(Pin) > 0) andalso (not (Pin =:= Body))) of
            true -> fail(C, 298, "server key does not match pin");
            false -> qconn_with_hs(
                C,
                qhs_with_step(qhs_with_peer_key(qhs_with_transcript(Hs, (qhs_transcript(Hs) ++ Raw)), Body), 3)
            )
        end
    end.

%% Client: CertificateVerify -> Ed25519 proof of possession over the transcript.
% local
% -spec cli_on_cv(qconn(), string(), string()) -> qconn().
cli_on_cv(C, Body, Raw) ->
    Hs = qconn_hs(C),
    Th = sha256(qhs_transcript(Hs)),
    case ((not (al_len(Body) =:= 64)) orelse
        (not al_truthy(acr_tls:ed25519_verify(qhs_peer_key(Hs), cv_content(Th), Body)))) of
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
            C1 = queue_crypto(qconn_with_hs(C, qhs_with_step(qhs_with_transcript(Hs, Tr), 5)), 1, Cfin),
            C2 = install_keys(C1, 2, quic_derive_keys(al_car(Aps)), quic_derive_keys(al_cdr(Aps))),
            qconn_with_discard(qconn_with_state(C2, 1), (qconn_discard(C2) bor 1))
    end.

%% Server: ClientHello -> ServerHello, full server flight, handshake and 1-RTT keys.
% local
% -spec srv_on_ch(qconn(), string(), string()) -> qconn().
srv_on_ch(C, Body, Raw) ->
    case ((al_len(Body) < 65) orelse (al_wrap((65 + al_at(Body, 64))) > al_len(Body))) of
        true -> fail(C, 306, "bad ClientHello");
        false ->
            Al = al_at(Body, 64),
            Alpn = al_sub(Body, 65, al_wrap((65 + Al))),
            Tpm = decode_tp(Body, al_wrap((65 + Al)), #{}),
            Cfg = qconn_cfg(C),
            Hs = qconn_hs(C),
            Shared = acr_tls:x25519_scalarmult(qhs_priv(Hs), al_sub(Body, 32, 64)),
            case (not (Alpn =:= quicconfig_alpn(Cfg))) of
                true -> fail(C, 376, "ALPN mismatch");
                false -> case (Tpm =:= nil orelse Tpm =:= []) of
                    true -> fail(C, 8, "malformed transport parameters");
                    false -> case (Shared =:= zeros(32)) of
                        true -> fail(C, 303, "degenerate X25519 share");
                        false -> srv_flight(apply_peer_tp(C, Tpm), Hs, Shared, Alpn, Raw)
                    end
                end
            end
    end.

%% Server flight after a valid ClientHello: ServerHello, EncryptedExtensions, Certificate,
%% CertificateVerify and Finished with handshake and 1-RTT keys. A connection that already failed
%% (rejected transport parameters) is returned untouched so its close goes out in the Initial space.
% local
% -spec srv_flight(qconn(), qhs(), string(), string(), string()) -> qconn().
srv_flight(C0, Hs, Shared, Alpn, Raw) ->
    case al_truthy(conn_done(C0)) of
        true -> C0;
        false ->
            Cfg = qconn_cfg(C0),
            Sh = hs_wrap(2, (qhs_random(Hs) ++ qhs_pub(Hs))),
            Tr1 = (Raw ++ Sh),
            Sec = hs_secrets(Shared, sha256(Tr1)),
            Ee = hs_wrap(8, (alpn_bytes(Alpn) ++ encode_tp(C0))),
            Cert = hs_wrap(11, quicconfig_pub(Cfg)),
            Tr2 = (Tr1 ++ Ee ++ Cert),
            Cv = hs_wrap(15, acr_tls:ed25519_sign(quicconfig_seed(Cfg), cv_content(sha256(Tr2)))),
            Tr3 = (Tr2 ++ Cv),
            Sfin = hs_wrap(20, finished_mac(al_nth(2, Sec), sha256(Tr3))),
            Tr4 = (Tr3 ++ Sfin),
            Aps = ap_secrets(al_nth(0, Sec), sha256(Tr4)),
            Hs2 = qhs_with_step(
                qhs_with_s_hs(
                    qhs_with_c_hs(qhs_with_hs_secret(qhs_with_transcript(Hs, Tr4), al_nth(0, Sec)), al_nth(1, Sec)),
                    al_nth(2, Sec)
                ),
                11
            ),
            C1 = queue_crypto(qconn_with_hs(C0, Hs2), 0, Sh),
            C2 = install_keys(C1, 1, quic_derive_keys(al_nth(2, Sec)), quic_derive_keys(al_nth(1, Sec))),
            C3 = queue_crypto(C2, 1, (Ee ++ Cert ++ Cv ++ Sfin)),
            install_keys(C3, 2, quic_derive_keys(al_cdr(Aps)), quic_derive_keys(al_car(Aps)))
    end.

%% Server: client Finished -> established; HANDSHAKE_DONE queued, Handshake keys discarded after the flush.
% local
% -spec srv_on_fin(qconn(), string(), string()) -> qconn().
srv_on_fin(C, Body, Raw) ->
    Hs = qconn_hs(C),
    Expect = finished_mac(qhs_c_hs(Hs), sha256(qhs_transcript(Hs))),
    case (not al_truthy(ct_eq(Body, Expect))) of
        true -> fail(C, 307, "client Finished mismatch");
        false ->
            C1 = queue_frame(qconn_with_hs(C, qhs_with_step(Hs, 12)), 2, {fhandshakedone}),
            qconn_with_discard(qconn_with_state(C1, 1), (qconn_discard(C1) bor 2))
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

%% Height of a sent-packet tree (0 when empty).
% local
% -spec sn_height(senttree()) -> integer().
sn_height(St) ->
    case St of
        {snnode, _, _, _, H, _, _} -> H;
        _ -> 0
    end.

%% Number of in-flight packets in a sent-packet tree, cached in every node.
% local
% -spec sn_count(senttree()) -> integer().
sn_count(St) ->
    case St of
        {snnode, _, _, _, _, N, _} -> N;
        _ -> 0
    end.

%% Latest send time in a sent-packet tree, cached in every node; never below -1, the empty tree's value.
% local
% -spec sn_tmax(senttree()) -> integer().
sn_tmax(St) ->
    case St of
        {snnode, _, _, _, _, _, Tm} -> Tm;
        _ -> -1
    end.

%% Node over two subtrees with its cached height, packet count and latest send time.
% local
% -spec sn_node(senttree(), qsent(), senttree()) -> senttree().
sn_node(L, P, R) ->
    {snnode, L, P, R, al_wrap((1 + imax(sn_height(L), sn_height(R)))), al_wrap((1 + al_wrap((sn_count(L) + sn_count(R))))), imax(qsent_time(P), imax(sn_tmax(L), sn_tmax(R)))}.

%% Node over subtrees whose heights differ by at most 2, rotated back into AVL balance.
% local
% -spec sn_balance(senttree(), qsent(), senttree()) -> senttree().
sn_balance(L, P, R) ->
    Hl = sn_height(L),
    Hr = sn_height(R),
    case (Hl > al_wrap((Hr + 1))) of
        true -> case L of
            {snnode, Ll, Lp, Lr, _, _, _} -> case (sn_height(Ll) >= sn_height(Lr)) of
                true -> sn_node(Ll, Lp, sn_node(Lr, P, R));
                false ->
                    case Lr of
                        {snnode, Ml, Mp, Mr, _, _, _} -> sn_node(sn_node(Ll, Lp, Ml), Mp, sn_node(Mr, P, R));
                        _ -> sn_node(L, P, R)
                    end
            end;
            _ -> sn_node(L, P, R)
        end;
        false -> case (Hr > al_wrap((Hl + 1))) of
            true -> case R of
                {snnode, Rl, Rp, Rr, _, _, _} -> case (sn_height(Rr) >= sn_height(Rl)) of
                    true -> sn_node(sn_node(L, P, Rl), Rp, Rr);
                    false ->
                        case Rl of
                            {snnode, Ml_1, Mp_1, Mr_1, _, _, _} -> sn_node(sn_node(L, P, Ml_1), Mp_1, sn_node(Mr_1, Rp, Rr));
                            _ -> sn_node(L, P, R)
                        end
                end;
                _ -> sn_node(L, P, R)
            end;
            false -> sn_node(L, P, R)
        end
    end.

%% Insert packet p (replacing an entry with the same packet number).
% local
% -spec sn_put(senttree(), qsent()) -> senttree().
sn_put(St, P) ->
    case St of
        {snnode, L, Q, R, _, _, _} -> case (qsent_pn(P) < qsent_pn(Q)) of
            true -> sn_balance(sn_put(L, P), Q, R);
            false -> case (qsent_pn(P) > qsent_pn(Q)) of
                true -> sn_balance(L, Q, sn_put(R, P));
                false -> sn_node(L, P, R)
            end
        end;
        _ -> sn_node({sntip}, P, {sntip})
    end.

%% In-flight packet pn, or nil.
% local
% -spec sn_get(senttree(), integer()) -> qsent() | nil.
sn_get(St, Pn) ->
    case St of
        {snnode, L, Q, R, _, _, _} -> case (Pn < qsent_pn(Q)) of
            true -> sn_get(L, Pn);
            false -> case (Pn > qsent_pn(Q)) of
                true -> sn_get(R, Pn);
                false -> Q
            end
        end;
        _ -> nil
    end.

%% Oldest (lowest numbered) in-flight packet, or nil when the tree is empty.
% local
% -spec sn_min(senttree()) -> qsent() | nil.
sn_min(St) ->
    case St of
        {snnode, L, Q, _, _, _, _} -> case (sn_count(L) =:= 0) of
            true -> Q;
            false -> sn_min(L)
        end;
        _ -> nil
    end.

%% Tree without its lowest numbered packet.
% local
% -spec sn_drop_min(senttree()) -> senttree().
sn_drop_min(St) ->
    case St of
        {snnode, L, Q, R, _, _, _} -> case (sn_count(L) =:= 0) of
            true -> R;
            false -> sn_balance(sn_drop_min(L), Q, R)
        end;
        _ -> St
    end.

%% Tree without packet pn (unchanged when pn is not in flight).
% local
% -spec sn_del(senttree(), integer()) -> senttree().
sn_del(St, Pn) ->
    case St of
        {snnode, L, Q, R, _, _, _} -> case (Pn < qsent_pn(Q)) of
            true -> sn_balance(sn_del(L, Pn), Q, R);
            false -> case (Pn > qsent_pn(Q)) of
                true -> sn_balance(L, Q, sn_del(R, Pn));
                false -> M = sn_min(R),
                case (M =:= nil orelse M =:= []) of
                    true -> L;
                    false -> sn_balance(L, M, sn_drop_min(R))
                end
            end
        end;
        _ -> St
    end.

%% Packets numbered in [lo, hi] in descending packet number order, prepended to acc: O(log n) plus the
%% packets returned.
% local
% -spec sn_range_desc(senttree(), integer(), integer(), list(qsent())) -> list(qsent()).
sn_range_desc(St, Lo, Hi, Acc) ->
    case St of
        {snnode, L, Q, R, _, _, _} -> K = qsent_pn(Q),
        Acc1 = case (K > Lo) of
            true -> sn_range_desc(L, Lo, Hi, Acc);
            false -> Acc
        end,
        Acc2 = case ((K >= Lo) andalso (K =< Hi)) of
            true -> al_cons(Q, Acc1);
            false -> Acc1
        end,
        case (K < Hi) of
            true -> sn_range_desc(R, Lo, Hi, Acc2);
            false -> Acc2
        end;
        _ -> Acc
    end.

%% Every in-flight packet in descending packet number order, prepended to acc.
% local
% -spec sn_all(senttree(), list(qsent())) -> list(qsent()).
sn_all(St, Acc) ->
    case St of
        {snnode, L, Q, R, _, _, _} -> sn_all(R, al_cons(Q, sn_all(L, Acc)));
        _ -> Acc
    end.

%% Time-threshold loss delay: 9/8 of the larger RTT estimate, at least 1 ms.
% local
% -spec loss_delay(qconn()) -> integer().
loss_delay(C) ->
    Cc = qconn_cc(C),
    imax(1000000, al_wrap(al_div(al_wrap((9 * imax(qcong_srtt(Cc), qcong_latest(Cc)))), 8))).

%% Probe timeout period for space i, before exponential backoff.
% local
% -spec pto_period(qconn(), integer()) -> integer().
pto_period(C, I) ->
    Cc = qconn_cc(C),
    al_wrap((qcong_srtt(Cc) + al_wrap((imax(al_wrap((4 * qcong_rttvar(Cc))), 1000000) + case (I =:= 2) of
    true -> 5000000;
    false -> 0
end)))).

%% Fold an RTT sample into the smoothed estimates (RFC 9002 Section 5.3).
% local
% -spec rtt_update(qconn(), integer()) -> qconn().
rtt_update(C, Sample) ->
    Cc = qconn_cc(C),
    S = imax(Sample, 1000),
    qconn_with_cc(
        C,
        case (qcong_latest(Cc) =:= 0) of
            true -> qcong_with_latest(qcong_with_rttvar(qcong_with_srtt(Cc, S), al_wrap(al_div(S, 2))), S);
            false ->
                Var = al_wrap((al_wrap(al_div(al_wrap((3 * qcong_rttvar(Cc))), 4)) + al_wrap(al_div(imax(al_wrap((qcong_srtt(Cc) - S)), al_wrap((S - qcong_srtt(Cc)))), 4)))),
                qcong_with_latest(
                    qcong_with_rttvar(
                        qcong_with_srtt(
                            Cc,
                            al_wrap((al_wrap(al_div(al_wrap((7 * qcong_srtt(Cc))), 8)) + al_wrap(al_div(S, 8))))
                        ),
                        Var
                    ),
                    S
                )
        end
    ).

%% NewReno growth for one acknowledged packet: slow start below ssthresh, else congestion avoidance.
% local
% -spec cc_on_ack(qcong(), qsent()) -> qcong().
cc_on_ack(Cc, P) ->
    Bif = qcong_with_bif(Cc, imax(0, al_wrap((qcong_bif(Cc) - qsent_size(P))))),
    case (qsent_time(P) =< qcong_recovery(Cc)) of
        true -> Bif;
        false -> case (qcong_cwnd(Cc) < qcong_ssthresh(Cc)) of
            true -> qcong_with_cwnd(Bif, al_wrap((qcong_cwnd(Cc) + qsent_size(P))));
            false -> qcong_with_cwnd(
                Bif,
                al_wrap((qcong_cwnd(Cc) + imax(1, al_wrap(al_div(al_wrap((1200 * qsent_size(P))), qcong_cwnd(Cc))))))
            )
        end
    end.

%% NewReno congestion event: halve the window once per recovery period.
% local
% -spec cc_on_loss(qcong(), integer(), integer()) -> qcong().
cc_on_loss(Cc, SentTime, Now) ->
    case (SentTime =< qcong_recovery(Cc)) of
        true -> Cc;
        false ->
            Half = imax(2400, al_wrap(al_div(qcong_cwnd(Cc), 2))),
            qcong_with_cwnd(qcong_with_ssthresh(qcong_with_recovery(Cc, Now), Half), Half)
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
% -spec requeue(qconn(), integer(), qsent()) -> qconn().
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
% -spec ack_each(qconn(), integer(), list(qsent())) -> qconn().
ack_each(C, I, Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> C;
        false ->
            Sp = cspace(C, I),
            P = al_car(Ps),
            C1 = cset(C, I, qspace_with_sent(Sp, sn_del(qspace_sent(Sp), qsent_pn(P)))),
            ack_each(qconn_with_cc(C1, cc_on_ack(qconn_cc(C1), P)), I, al_cdr(Ps))
    end.

%% True when every range of rs is non-empty and lies strictly below the range before it, as in every
%% decoded ACK frame, so no packet number falls in two ranges.
% local
% -spec ranges_descending(list({integer(), integer()})) -> boolean().
ranges_descending(Rs) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> true;
        false -> ranges_desc_loop(al_cdr(Rs), al_car(Rs))
    end.

%% ranges-descending step: prev is the range before rs.
% local
% -spec ranges_desc_loop(list({integer(), integer()}), {integer(), integer()}) -> boolean().
ranges_desc_loop(Rs, Prev) ->
    case (al_cdr(Prev) > al_car(Prev)) of
        true -> nil;
        false -> case (Rs =:= nil orelse Rs =:= []) of
            true -> true;
            false -> case (al_car(al_car(Rs)) >= al_cdr(Prev)) of
                true -> nil;
                false -> ranges_desc_loop(al_cdr(Rs), al_car(Rs))
            end
        end
    end.

%% In-flight packets of ps (ascending) inside any range of rs, prepended to acc (so in descending order).
% local
% -spec acked_scan(list(qsent()), list({integer(), integer()}), list(qsent())) -> list(qsent()).
acked_scan(Ps, Rs, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            acked_scan(
                al_cdr(Ps),
                Rs,
                case al_truthy(in_ranges(Rs, qsent_pn(al_car(Ps)))) of
                    true -> al_cons(al_car(Ps), Acc);
                    false -> Acc
                end
            )
    end.

%% In-flight packets of the ascending disjoint ranges rs, each range prepended to acc in descending order.
% local
% -spec acked_ranges_loop(senttree(), list({integer(), integer()}), list(qsent())) -> list(qsent()).
acked_ranges_loop(Sent, Rs, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> Acc;
        false ->
            acked_ranges_loop(
                Sent,
                al_cdr(Rs),
                sn_range_desc(Sent, al_cdr(al_car(Rs)), al_car(al_car(Rs)), Acc)
            )
    end.

%% In-flight packets the ACK ranges cover, in descending packet number order. Decoded ranges are disjoint
%% and descending, so each costs one O(log n) range query plus the packets it acknowledges, never a pass
%% over every packet in flight; any other range list (built only by local callers) is scanned in full.
% local
% -spec acked_packets(senttree(), list({integer(), integer()})) -> list(qsent()).
acked_packets(Sent, Rs) ->
    case al_truthy(ranges_descending(Rs)) of
        true -> acked_ranges_loop(Sent, lists:reverse(Rs), nil);
        false -> acked_scan(lists:reverse(sn_all(Sent, nil)), Rs, nil)
    end.

%% Packets of ps (in flight, numbered below la, descending) that cross the packet or time threshold, in
%% the same order.
% local
% -spec lost_packets(list(qsent()), integer(), integer(), list(qsent())) -> list(qsent()).
lost_packets(Ps, La, Cutoff, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            lost_packets(
                al_cdr(Ps),
                La,
                Cutoff,
                case ((al_wrap((La - qsent_pn(P))) >= 3) orelse (qsent_time(P) =< Cutoff)) of
                    true -> al_cons(P, Acc);
                    false -> Acc
                end
            )
    end.

%% Declare packets lost: release in-flight bytes, requeue their frames and react once to congestion.
% local
% -spec declare_lost(qconn(), integer(), list(qsent()), integer(), integer()) -> qconn().
declare_lost(C, I, Ps, Latest, Now) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> qconn_with_cc(C, cc_on_loss(qconn_cc(C), Latest, Now));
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
% -spec below_largest_acked(qspace()) -> list(qsent()).
below_largest_acked(Sp) ->
    sn_range_desc(qspace_sent(Sp), -1, al_wrap((qspace_largest_acked(Sp) - 1)), nil).

%% Run packet- and time-threshold loss detection on space i.
% local
% -spec detect_loss(qconn(), integer(), integer()) -> qconn().
detect_loss(C, I, Now) ->
    Sp = cspace(C, I),
    La = qspace_largest_acked(Sp),
    case (La < 0) of
        true -> C;
        false ->
            Lost = lost_packets(below_largest_acked(Sp), La, al_wrap((Now - loss_delay(C))), nil),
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
                    C1 = ack_each(C, I, Acked),
                    Lp = sn_get(Sent, Largest),
                    C2 = case (Lp =:= nil orelse Lp =:= []) of
                        true -> C1;
                        false -> rtt_update(C1, al_wrap((Now - qsent_time(Lp))))
                    end,
                    Sp2 = cspace(C2, I),
                    C3 = cset(C2, I, qspace_with_largest_acked(Sp2, imax(Largest, qspace_largest_acked(Sp2)))),
                    C4 = qconn_with_cc(C3, qcong_with_pto_count(qconn_cc(C3), 0)),
                    detect_loss(C4, I, Now)
            end
    end.

%% Earliest non-negative deadline of ps (send time plus delay), else best.
% local
% -spec loss_deadline_loop(list(qsent()), integer(), integer()) -> integer().
loss_deadline_loop(Ps, Delay, Best) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Best;
        false ->
            Dl = al_wrap((qsent_time(al_car(Ps)) + Delay)),
            loss_deadline_loop(
                al_cdr(Ps),
                Delay,
                case ((Dl >= 0) andalso ((Best < 0) orelse (Dl < Best))) of
                    true -> Dl;
                    false -> Best
                end
            )
    end.

%% Earliest time-threshold loss deadline for space i, or -1.
% local
% -spec loss_deadline(qconn(), integer()) -> integer().
loss_deadline(C, I) ->
    loss_deadline_loop(below_largest_acked(cspace(C, I)), loss_delay(C), -1).

%% PTO deadline for space i (backoff 2^pto-count), or -1 when nothing is in flight.
% local
% -spec pto_deadline(qconn(), integer()) -> integer().
pto_deadline(C, I) ->
    Sp = cspace(C, I),
    Ls = sn_tmax(qspace_sent(Sp)),
    case ((Ls < 0) orelse (not al_truthy(keys_ok(qspace_tx(Sp))))) of
        true -> -1;
        false -> al_wrap((Ls + al_wrap((pto_period(C, I) * al_wrap((1 bsl (imin(10, qcong_pto_count(qconn_cc(C))) band 63)))))))
    end.

%% Minimum of two deadlines where -1 means none.
% local
% -spec dl_min(integer(), integer()) -> integer().
dl_min(A, B) ->
    case (A < 0) of
        true -> B;
        false -> case (B < 0) of
            true -> A;
            false -> case (A < B) of
                true -> A;
                false -> B
            end
        end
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

%% True for unidirectional stream ids.
% local
% -spec uni_sid(integer()) -> boolean().
uni_sid(Sid) ->
    ((Sid band 2) =:= 2).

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

%% True when a stream has bytes or a FIN waiting to be sent.
% local
% -spec stream_sendable(qstream()) -> boolean().
stream_sendable(St) ->
    case (not al_truthy(qstream_tx_reset(St))) of
        true ->
            case (al_len(qstream_tx_buf(St)) > 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(qstream_tx_fin(St)) of
                        true ->
                            (not al_truthy(qstream_tx_fin_sent(St)));
                        false -> nil
                    end
            end;
        false -> nil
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

%% Remove sid from a pending accept queue, so a collected stream never stays queued and the queue
%% stays bounded by the live stream map (itself bounded by MAX_STREAMS).
% local
% -spec drop_sid(list(integer()), integer(), list(integer())) -> list(integer()).
drop_sid(Xs, Sid, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Xs) =:= Sid) of
            true -> drop_sid(al_cdr(Xs), Sid, Acc);
            false -> drop_sid(al_cdr(Xs), Sid, al_cons(al_car(Xs), Acc))
        end
    end.

%% Count a closed peer stream and raise MAX_STREAMS when half the window has been used.
% local
% -spec credit_streams(qconn(), boolean()) -> qconn().
credit_streams(C, Uni) ->
    Fl = qconn_flow(C),
    W = quicconfig_max_streams(qconn_cfg(C)),
    Closed = al_wrap((1 + case al_truthy(Uni) of
    true -> qflow_peer_uni_closed(Fl);
    false -> qflow_peer_bidi_closed(Fl)
end)),
    Lim = case al_truthy(Uni) of
        true -> qflow_our_max_uni(Fl);
        false -> qflow_our_max_bidi(Fl)
    end,
    Fl1 = case al_truthy(Uni) of
        true -> qflow_with_peer_uni_closed(Fl, Closed);
        false -> qflow_with_peer_bidi_closed(Fl, Closed)
    end,
    case (al_wrap((Lim - Closed)) >= imax(1, al_wrap(al_div(W, 2)))) of
        true -> qconn_with_flow(C, Fl1);
        false ->
            Nl = al_wrap((Closed + W)),
            queue_frame(
                qconn_with_flow(
                    C,
                    case al_truthy(Uni) of
                        true -> qflow_with_our_max_uni(Fl1, Nl);
                        false -> qflow_with_our_max_bidi(Fl1, Nl)
                    end
                ),
                2,
                {fmaxstreams, (not al_truthy(Uni)), Nl}
            )
    end.

%% Accept STREAM data for an existing stream with flow control and final size checks.
% local
% -spec stream_rx(qconn(), integer(), integer(), string(), boolean()) -> qconn().
stream_rx(C, Sid, Off, D, Fin) ->
    St = maps:get(Sid, qconn_streams(C), nil),
    Rxfin = qstream_rx_fin(St),
    High = qstream_rx_high(St),
    Fl = qconn_flow(C),
    End = case ((Off < 0) orelse (Off > al_wrap((qstream_rx_max(St) - al_len(D))))) of
        true -> -1;
        false -> al_wrap((Off + al_len(D)))
    end,
    case (Off < 0) of
        true -> fail(C, 7, "negative STREAM offset");
        false -> case ((qstream_rx_reset(St) >= 0) andalso (Off > al_wrap((Rxfin - al_len(D))))) of
            true -> fail(C, 6, "data beyond reset final size");
            false -> case ((qstream_rx_reset(St) >= 0) andalso
                al_truthy(Fin) andalso
                (not (al_wrap((Off + al_len(D))) =:= Rxfin))) of
                true -> fail(C, 6, "final size changed after reset");
                false -> case (qstream_rx_reset(St) >= 0) of
                    true -> C;
                    false -> case (End < 0) of
                        true -> fail(C, 3, "stream flow control exceeded");
                        false -> case ((Rxfin >= 0) andalso (End > Rxfin)) of
                            true -> fail(C, 6, "data beyond final size");
                            false -> case (al_truthy(Fin) andalso (Rxfin >= 0) andalso (not (End =:= Rxfin))) of
                                true -> fail(C, 6, "final size changed");
                                false -> case (al_truthy(Fin) andalso (End < High)) of
                                    true -> fail(C, 6, "final size below received data");
                                    false -> Delta = imax(0, al_wrap((End - High))),
                                    case (Delta > al_wrap((qflow_rx_max_data(Fl) - qflow_rx_data(Fl)))) of
                                        true -> fail(C, 3, "connection flow control exceeded");
                                        false ->
                                            Ins = reasm_insert(qstream_rx_chunks(St), qstream_rx_off(St), Off, D, stream_chunk_cap()),
                                            case (not al_truthy(rxins_ok(Ins))) of
                                                true -> fail(C, 10, "too many out-of-order stream fragments");
                                                false ->
                                                    New = rxins_data(Ins),
                                                    St2 = make_qstream(
                                                        Sid,
                                                        qstream_tx_buf(St),
                                                        qstream_tx_off(St),
                                                        qstream_tx_fin(St),
                                                        qstream_tx_fin_sent(St),
                                                        qstream_tx_max(St),
                                                        qstream_tx_reset(St),
                                                        rxins_chunks(Ins),
                                                        rxins_off(Ins),
                                                        rev_onto(New, qstream_rx_ready(St)),
                                                        al_wrap((qstream_rx_ready_len(St) + chunks_len(New, 0))),
                                                        case al_truthy(Fin) of
                                                            true -> End;
                                                            false -> Rxfin
                                                        end,
                                                        imax(High, End),
                                                        qstream_rx_max(St),
                                                        qstream_rx_read(St),
                                                        -1,
                                                        qstream_fin_delivered(St)
                                                    ),
                                                    qconn_with_flow(put_stream(C, St2), qflow_with_rx_data(Fl, al_wrap((qflow_rx_data(Fl) + Delta))))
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

%% Route a STREAM frame, opening peer streams implicitly and enforcing direction and limits.
% local
% -spec on_stream(qconn(), integer(), integer(), string(), boolean()) -> qconn().
on_stream(C, Sid, Off, D, Fin) ->
    Local = local_sid(C, Sid),
    Uni = uni_sid(Sid),
    Fl = qconn_flow(C),
    Idx = (Sid bsr 2),
    case (al_truthy(Local) andalso al_truthy(Uni)) of
        true -> fail(C, 5, "STREAM on local unidirectional stream");
        false -> case maps:is_key(Sid, qconn_streams(C)) of
            true -> stream_rx(C, Sid, Off, D, Fin);
            false -> case al_truthy(Local) of
                true -> case (Idx < case al_truthy(Uni) of
                    true -> qflow_next_uni(Fl);
                    false -> qflow_next_bidi(Fl)
                end) of
                    true -> C;
                    false -> fail(C, 5, "STREAM on unopened stream")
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
                        false -> stream_rx(open_peer_streams(C, Uni, Cnt, Idx), Sid, Off, D, Fin)
                    end
                end
            end
        end
    end.

%% RESET_STREAM from the peer: validate the final size against the final-size rules and both flow
%% control limits (RFC 9000 Sections 4.5, 19.4), drop buffered data, return the discarded bytes as
%% connection credit, record the code and collect the stream once both directions are done.
% local
% -spec on_reset(qconn(), integer(), integer(), integer()) -> qconn().
on_reset(C, Sid, Code, Final) ->
    case (al_truthy(local_sid(C, Sid)) andalso al_truthy(uni_sid(Sid))) of
        true -> fail(C, 5, "RESET_STREAM on local unidirectional stream");
        false -> case (not maps:is_key(Sid, qconn_streams(C))) of
            true -> Uni = uni_sid(Sid),
            Fl = qconn_flow(C),
            Idx = (Sid bsr 2),
            Cnt = case al_truthy(Uni) of
                true -> qflow_peer_uni_count(Fl);
                false -> qflow_peer_bidi_count(Fl)
            end,
            Lim = case al_truthy(Uni) of
                true -> qflow_our_max_uni(Fl);
                false -> qflow_our_max_bidi(Fl)
            end,
            case al_truthy(local_sid(C, Sid)) of
                true -> case (Idx < qflow_next_bidi(Fl)) of
                    true -> C;
                    false -> fail(C, 5, "RESET_STREAM on unopened stream")
                end;
                false -> case (Idx < Cnt) of
                    true -> C;
                    false -> case (Idx >= Lim) of
                        true -> fail(C, 4, "stream limit exceeded");
                        false -> on_reset(open_peer_streams(C, Uni, Cnt, Idx), Sid, Code, Final)
                    end
                end
            end;
            false -> St = maps:get(Sid, qconn_streams(C), nil),
            Fl_1 = qconn_flow(C),
            Delta = imax(0, al_wrap((Final - qstream_rx_high(St)))),
            case (qstream_rx_reset(St) >= 0) of
                true -> case (Final =:= qstream_rx_fin(St)) of
                    true -> C;
                    false -> fail(C, 6, "reset final size changed")
                end;
                false -> case (Final < qstream_rx_high(St)) of
                    true -> fail(C, 6, "reset final size below received data");
                    false -> case ((qstream_rx_fin(St) >= 0) andalso (not (Final =:= qstream_rx_fin(St)))) of
                        true -> fail(C, 6, "reset final size changed");
                        false -> case (Final > qstream_rx_max(St)) of
                            true -> fail(C, 3, "reset final size exceeds stream flow control");
                            false -> case (Delta > al_wrap((qflow_rx_max_data(Fl_1) - qflow_rx_data(Fl_1)))) of
                                true -> fail(C, 3, "reset final size exceeds connection flow control");
                                false -> St2 = qstream_with_rx_chunks(
                                    qstream_with_rx_ready_len(
                                        qstream_with_rx_ready(qstream_with_rx_fin(qstream_with_rx_reset(St, Code), Final), nil),
                                        0
                                    ),
                                    {cktip}
                                ),
                                C1 = qconn_with_flow(
                                    put_stream(C, St2),
                                    qflow_with_rx_data(Fl_1, al_wrap((qflow_rx_data(Fl_1) + Delta)))
                                ),
                                C2 = consume_credit(C1, St2, imax(0, al_wrap((Final - qstream_rx_read(St))))),
                                maybe_gc(C2, Sid)
                            end
                        end
                    end
                end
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

%% Most PATH_RESPONSE frames queued at once; further PATH_CHALLENGEs are dropped until one is sent.
% local
% -spec max_path_resps() -> integer().
max_path_resps() ->
    8.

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

%% Validate DATA_BLOCKED, STREAM_DATA_BLOCKED and STREAMS_BLOCKED (RFC 9000 Sections 19.12..19.14); only the
%% stream states of STREAM_DATA_BLOCKED can fail, as STREAMS_BLOCKED counts above 2^60 already fail decoding.
% local
% -spec on_blocked(qconn(), integer(), integer()) -> qconn().
on_blocked(C, Kind, Sid) ->
    case ((Kind =:= 20) orelse (Kind =:= 22) orelse (Kind =:= 23)) of
        true -> C;
        false -> case (Kind =:= 21) of
            true -> Local = local_sid(C, Sid),
            Uni = uni_sid(Sid),
            Fl = qconn_flow(C),
            Idx = (Sid bsr 2),
            case (al_truthy(Local) andalso al_truthy(Uni)) of
                true -> fail(C, 5, "STREAM_DATA_BLOCKED on send-only stream");
                false -> case maps:is_key(Sid, qconn_streams(C)) of
                    true -> C;
                    false -> case al_truthy(Local) of
                        true -> case (Idx < qflow_next_bidi(Fl)) of
                            true -> C;
                            false -> fail(C, 5, "STREAM_DATA_BLOCKED on unopened stream")
                        end;
                        false -> Cnt = case al_truthy(Uni) of
                            true -> qflow_peer_uni_count(Fl);
                            false -> qflow_peer_bidi_count(Fl)
                        end,
                        Mlim = case al_truthy(Uni) of
                            true -> qflow_our_max_uni(Fl);
                            false -> qflow_our_max_bidi(Fl)
                        end,
                        case (Idx < Cnt) of
                            true -> C;
                            false -> case (Idx >= Mlim) of
                                true -> fail(C, 4, "stream limit exceeded");
                                false -> open_peer_streams(C, Uni, Cnt, Idx)
                            end
                        end
                    end
                end
            end;
            false -> C
        end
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
        {fpathchallenge, D_1} -> on_path_challenge(C, D_1);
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
    DcidOk = ((Dcid =:= qconn_scid(C)) orelse
        ((not al_truthy(qconn_client(C))) andalso (I < 2) andalso (Dcid =:= qconn_odcid(C)))),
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

%% Entry point for a datagram from the network; closing connections answer with CONNECTION_CLOSE.
% local
% -spec on_dgram(qconn(), string(), string(), integer(), integer()) -> qconn().
on_dgram(C, D, Ip, Port, Now) ->
    case (not ((Ip =:= qconn_ip(C)) andalso (Port =:= qconn_port(C)))) of
        true -> C;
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

%% Sum (buffered-bytes chunk-count contiguous-offset) over the streams in ks.
% local
% -spec stream_totals(qconn(), list(integer()), integer(), integer(), integer()) -> list(integer()).
stream_totals(C, Ks, B, N, Off) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> [B, N, Off];
        false ->
            St = maps:get(al_car(Ks), qconn_streams(C), nil),
            Ch = qstream_rx_chunks(St),
            stream_totals(
                C,
                al_cdr(Ks),
                al_wrap((B + ck_bytes(Ch))),
                al_wrap((N + ck_count(Ch))),
                al_wrap((Off + qstream_rx_off(St)))
            )
    end.

%% Test hook: process frames as the payload of one packet in space i of a fresh connection (space 2
%% starts established) and report (err-code close-space streams rx-data buffered-bytes chunks
%% contiguous-offset accept-queue app-pending rx-max-data), the buffered/chunk/offset fields totalled over every
%% stream plus the CRYPTO buffer of space i; accept-queue is the number of peer streams awaiting accept,
%% app-pending the number of frames queued in the application space and rx-max-data the connection receive limit.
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
    Tot = stream_totals(C, maps:keys(qconn_streams(C)), 0, 0, 0),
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
            nil
        ),
        I,
        Ds,
        nil
    ).

%% Packets pn, pn+step, ... below hi added to st: packet pn has 1000 + 50 * (pn mod 5) bytes, was sent at
%% time 10 + pn and carries MAX_DATA pn.
% local
% -spec debug_sent(integer(), integer(), integer(), senttree()) -> senttree().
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

%% Sum of the packet numbers of ps.
% local
% -spec pn_sum(list(qsent()), integer()) -> integer().
pn_sum(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false -> pn_sum(al_cdr(Ps), al_wrap((Acc + qsent_pn(al_car(Ps)))))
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
            new_conn(nil, -1, "", 0, "peerscid", "ourscid1", "origdcid", Cfg, sha256("acr_quic debug"), 0, nil),
            1
        ),
        2,
        K,
        K
    ),
    Sp = cspace(C0, 2),
    Sent = debug_sent(0, N, imax(Step, 1), {sntip}),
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

%% Protect frames as the next packet of space i and transmit it (unless simulated loss drops it).
% local
% !caps: !io
% -spec send_packet(qconn(), integer(), list(qframe()), integer()) -> qconn().
send_packet(C, I, Fs, Now) ->
    Sp = cspace(C, I),
    Pn = qspace_next_pn(Sp),
    La = qspace_largest_acked(Sp),
    Elic = frames_eliciting(Fs),
    Raw = quic_encode_frames(Fs),
    Payload = case (I =:= 0) of
        true -> pad_min(Raw, 1162);
        false -> Raw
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
    _S = case al_truthy(Drop) of
        true -> nil;
        false -> acr_net:acr_udp_send_to_opt(qconn_fd(C), qconn_ip(C), qconn_port(C), Pkt, 0)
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
    add_tx(qconn_with_cnt(qconn_with_cc(cset(C, I, Sp2), Cc2), Cnt2), al_len(Pkt)).

%% Largest protected packet the send path builds (padded Initial with a 20-byte DCID), used to keep
%% the anti-amplification check conservative.
% local
% -spec max_pkt() -> integer().
max_pkt() ->
    1300.

%% Send packets in space i until nothing remains, the congestion window is full or the
%% anti-amplification budget could be exceeded by one more packet.
% local
% !caps: !io
% -spec flush_space(qconn(), integer(), integer(), integer()) -> qconn().
flush_space(C, I, Now, N) ->
    case ((N >= 256) orelse
        (not al_truthy(keys_ok(qspace_tx(cspace(C, I))))) orelse
        (not al_truthy(amp_ok(C, max_pkt())))) of
        true -> C;
        false ->
            R = next_packet(C, I),
            Fs = al_cdr(R),
            case (Fs =:= nil orelse Fs =:= []) of
                true -> al_car(R);
                false -> flush_space(send_packet(al_car(R), I, Fs, Now), I, Now, al_wrap((N + 1)))
            end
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
            false -> apply_discards(flush_space(flush_space(flush_space(C, 0, Now, 0), 1, Now, 0), 2, Now, 0))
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

%% Receive limit consumed + w, capped at the varint ceiling 2^60-1 instead of wrapping past it.
% local
% -spec window_end(integer(), integer()) -> integer().
window_end(Consumed, W) ->
    case (W > al_wrap((vlq_ceiling() - Consumed))) of
        true -> vlq_ceiling();
        false -> al_wrap((Consumed + W))
    end.

%% Raise the stream and connection receive windows after the application consumed n bytes; a window already at the
%% varint ceiling stays there without queueing another MAX_STREAM_DATA or MAX_DATA frame.
% local
% -spec consume_credit(qconn(), qstream(), integer()) -> qconn().
consume_credit(C, St, N) ->
    W = quicconfig_max_stream_data(qconn_cfg(C)),
    Cw = quicconfig_max_data(qconn_cfg(C)),
    Read = al_wrap((qstream_rx_read(St) + N)),
    Smax = window_end(Read, W),
    Bump = ((qstream_rx_fin(St) < 0) andalso
        (al_wrap((qstream_rx_max(St) - Read)) < imax(1, al_wrap(al_div(W, 2)))) andalso
        (Smax > qstream_rx_max(St))),
    St2 = qstream_with_rx_max(
        qstream_with_rx_read(St, Read),
        case al_truthy(Bump) of
            true -> Smax;
            false -> qstream_rx_max(St)
        end
    ),
    C1 = case al_truthy(Bump) of
        true -> queue_frame(put_stream(C, St2), 2, {fmaxstreamdata, qstream_id(St), Smax});
        false -> put_stream(C, St2)
    end,
    Fl = qconn_flow(C1),
    Tot = al_wrap((qflow_rx_read(Fl) + N)),
    Cmax = window_end(Tot, Cw),
    Cbump = ((al_wrap((qflow_rx_max_data(Fl) - Tot)) < imax(1, al_wrap(al_div(Cw, 2)))) andalso
        (Cmax > qflow_rx_max_data(Fl))),
    Fl2 = qflow_with_rx_max_data(
        qflow_with_rx_read(Fl, Tot),
        case al_truthy(Cbump) of
            true -> Cmax;
            false -> qflow_rx_max_data(Fl)
        end
    ),
    case al_truthy(Cbump) of
        true -> queue_frame(qconn_with_flow(C1, Fl2), 2, {fmaxdata, Cmax});
        false -> qconn_with_flow(C1, Fl2)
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
        stream_count(C)
    ).

%% Open a local stream if the peer's stream limit allows; returns (conn . sid or -1).
% local
% -spec api_open(qconn(), boolean()) -> {qconn(), integer()}.
api_open(C, Bidi) ->
    Fl = qconn_flow(C),
    N = case al_truthy(Bidi) of
        true -> qflow_next_bidi(Fl);
        false -> qflow_next_uni(Fl)
    end,
    Lim = case al_truthy(Bidi) of
        true -> qflow_peer_max_bidi(Fl);
        false -> qflow_peer_max_uni(Fl)
    end,
    Sid = al_wrap((al_wrap((N * 4)) + al_wrap((case al_truthy(qconn_client(C)) of
    true -> 0;
    false -> 1
end + case al_truthy(Bidi) of
    true -> 0;
    false -> 2
end)))),
    case ((not (qconn_state(C) =:= 1)) orelse (N >= Lim)) of
        true -> al_cons(C, -1);
        false ->
            St = new_stream(
                Sid,
                case al_truthy(Bidi) of
                    true -> qflow_peer_sd_br(Fl);
                    false -> qflow_peer_sd_uni(Fl)
                end,
                case al_truthy(Bidi) of
                    true -> quicconfig_max_stream_data(qconn_cfg(C));
                    false -> 0
                end
            ),
            al_cons(qconn_with_flow(
    put_stream(C, St),
    case al_truthy(Bidi) of
        true -> qflow_with_next_bidi(Fl, al_wrap((N + 1)));
        false -> qflow_with_next_uni(Fl, al_wrap((N + 1)))
    end
), Sid)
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

%% Absolute deadline tmo milliseconds after now.
% local
% -spec deadline_after(integer(), integer()) -> integer().
deadline_after(Now, Tmo) ->
    al_wrap((Now + al_wrap((imax(0, Tmo) * 1000000)))).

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
    false -> [qconn_scid(C2), qconn_odcid(C2)]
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
                {qdgram, D, Ip, Port} -> drain_dgrams(on_dgram(C, D, Ip, Port, sys_time_ns()), al_wrap((N + 1)))
            after 0 ->
                C
            end
    end.

%% Answer every pending call before the connection actor exits (client sockets are closed by
%% client-actor once its reader has stopped).
% local
% !caps: (!io !actors)
% -spec conn_exit(qconn()) -> atom().
conn_exit(C) ->
    service(C, al_wrap((sys_time_ns() + 1000000000000000))),
    closed.

%% After any event: close handling, transmission, call servicing, then wait for the next event.
% local
% !caps: (!io !actors)
% -spec conn_step(qconn()) -> atom().
conn_step(C) ->
    Now = sys_time_ns(),
    C1 = check_close(C, Now),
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
        {qinfo, Reply_7, Tag_7} -> (Reply_7 ! {qrinfo, Tag_7, stats_of(C)}),
        conn_loop(C);
        _ -> conn_loop(C)
    after Ms ->
        conn_step(on_timer(C, sys_time_ns()))
    end.

%% Forward datagrams from the UDP socket to target until the owner exits or kills the reader.
% local
% !caps: (!io !actors)
% -spec reader_loop(integer(), pid()) -> atom().
reader_loop(Fd, Target) ->
    R = acr_net:acr_udp_recv_from_opt(Fd, 4096, 100),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false -> (Target ! {qdgram, al_car(R), al_car(al_cdr(R)), al_car(al_cdr(al_cdr(R)))})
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

%% Client connection actor: own the UDP socket and reader, run the connection, then stop the reader
%% before closing the socket.
% local
% !caps: (!io !actors)
% -spec client_actor(integer(), string(), integer(), quicconfig(), string()) -> atom().
client_actor(Fd, Ip, Port, Cfg, Seed) ->
    Me = self(),
    Rd = spawn(fun() -> al_apply(fun() -> reader_start(Fd, Me) end, nil) end),
    _M = erlang:monitor(process, Rd),
    Dcid = al_sub(seed_bytes(Seed, "dcid"), 0, 8),
    Scid = al_sub(seed_bytes(Seed, "scid"), 0, 8),
    C = new_conn(true, Fd, Ip, Port, Dcid, Scid, Dcid, Cfg, Seed, sys_time_ns(), nil),
    R = conn_step(client_start(C)),
    close_after_reader(Rd, Fd),
    R.

%% Server connection actor: created by the endpoint for a new client Initial.
% local
% !caps: (!io !actors)
% -spec server_actor(integer(), string(), integer(), string(), string(), string(), quicconfig(), string(), pid()) -> atom().
server_actor(Fd, Ip, Port, PeerScid, Odcid, Scid, Cfg, Seed, Ep) ->
    conn_loop(new_conn(nil, Fd, Ip, Port, PeerScid, Scid, Odcid, Cfg, Seed, sys_time_ns(), Ep)).

make_qep(Fd, Port, Cfg, Conns, Live, Ready, Waiters, Stopping, Kills) -> #qep{fd = Fd, port = Port, cfg = Cfg, conns = Conns, live = Live, ready = Ready, waiters = Waiters, stopping = Stopping, kills = Kills}.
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

%% Most concurrently live server connections per listener.
% local
% -spec max_server_conns() -> integer().
max_server_conns() ->
    512.

%% True when any frame is a CRYPTO frame.
% local
% -spec has_crypto(list(qframe())) -> boolean().
has_crypto(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false -> case al_car(Fs) of
            {fcrypto, _, _} -> true;
            _ -> has_crypto(al_cdr(Fs))
        end
    end.

%% True when a new connection's first packet authenticates under the Initial keys of its DCID and
%% carries CRYPTO data; checked before any actor or routing entry exists for the connection.
% local
% -spec initial_ok(string(), qhdr()) -> boolean().
initial_ok(D, H) ->
    K = quic_derive_keys(al_car(quic_initial_secrets(qhdr_dcid(H)))),
    Up = quic_unprotect(D, H, K, -1),
    Fs = case (Up =:= nil orelse Up =:= []) of
        true -> nil;
        false -> quic_decode_frames(qpacket_payload(Up))
    end,
    case (not (Fs =:= nil orelse Fs =:= [])) of true -> has_crypto(Fs); false -> nil end.

%% Destination connection ID of a datagram's first packet, or "".
% local
% -spec dgram_dcid(string()) -> string().
dgram_dcid(D) ->
    case (al_len(D) < 9) of
        true -> "";
        false -> case ((al_at(D, 0) band 128) =:= 0) of
            true -> al_sub(D, 1, 9);
            false -> case (al_wrap((6 + al_at(D, 5))) > al_len(D)) of
                true -> "";
                false -> al_sub(D, 6, al_wrap((6 + al_at(D, 5))))
            end
        end
    end.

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
                    Pscid = qhdr_scid(H),
                    Pid = spawn(fun() -> al_apply(fun() -> server_actor(Fd, Ip, Port, Pscid, Dcid, Scid, Cfg, Seed, Me) end, nil) end),
                    erlang:monitor(process, Pid),
                    (Pid ! {qdgram, D, Ip, Port}),
                    qep_with_live(
                        qep_with_conns(Ep, al_put(al_put(Conns, Dcid, Pid), Scid, Pid)),
                        al_put(qep_live(Ep), Pid, 1)
                    )
            end
        end
    end.

%% Routing keys of the table that point at pid.
% local
% -spec keys_of(#{string() => pid()}, list(string()), pid(), list(string())) -> list(string()).
keys_of(Conns, Ks, P, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> case (maps:get(al_car(Ks), Conns, nil) =:= P) of
            true -> keys_of(Conns, al_cdr(Ks), P, al_cons(al_car(Ks), Acc));
            false -> keys_of(Conns, al_cdr(Ks), P, Acc)
        end
    end.

%% Remove a dead server connection pid from the pending accept queue.
% local
% -spec drop_pid(list(pid()), pid(), list(pid())) -> list(pid()).
drop_pid(Ps, P, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Ps) =:= P) of
            true -> drop_pid(al_cdr(Ps), P, Acc);
            false -> drop_pid(al_cdr(Ps), P, al_cons(al_car(Ps), Acc))
        end
    end.

%% A server connection actor exited: forget it, remove it from the ready queue and drop its routing keys.
% local
% -spec ep_down(qep(), pid()) -> qep().
ep_down(Ep, P) ->
    Conns = qep_conns(Ep),
    Live = qep_live(Ep),
    qep_with_ready(
        qep_with_live(
            qep_with_conns(Ep, ep_forget(Conns, keys_of(Conns, maps:keys(Conns), P, nil))),
            case maps:is_key(P, Live) of
                true -> maps:remove(P, Live);
                false -> Live
            end
        ),
        drop_pid(qep_ready(Ep), P, nil)
    ).

%% Remove routing entries of a closed connection.
% local
% -spec ep_forget(#{string() => pid()}, list(string())) -> #{string() => pid()}.
ep_forget(Conns, Cids) ->
    case (Cids =:= nil orelse Cids =:= []) of
        true -> Conns;
        false ->
            ep_forget(
                case maps:is_key(al_car(Cids), Conns) of
                    true -> maps:remove(al_car(Cids), Conns);
                    false -> Conns
                end,
                al_cdr(Cids)
            )
    end.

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
                {qconnup, P} -> ep_loop(
                    ep_service(qep_with_ready(Ep, (qep_ready(Ep) ++ [P])), qep_waiters(Ep), nil, sys_time_ns()),
                    Rd
                );
                {qconndown, Cids} -> ep_loop(qep_with_conns(Ep, ep_forget(qep_conns(Ep), Cids)), Rd);
                [down, P_1, _] -> ep_loop(ep_down(Ep, P_1), Rd);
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
% -spec ep_start(integer(), integer(), quicconfig()) -> atom().
ep_start(Fd, Port, Cfg) ->
    Me = self(),
    Rd = spawn(fun() -> al_apply(fun() -> reader_start(Fd, Me) end, nil) end),
    erlang:monitor(process, Rd),
    ep_loop(make_qep(Fd, Port, Cfg, #{}, #{}, nil, nil, nil, 0), Rd).

%% Unique tag for correlating one call with its reply.
% local
% !caps: !io
% -spec call_tag() -> integer().
call_tag() ->
    sys_time_ns().

%% Bind a UDP socket on host:port (port 0 picks an ephemeral port) and start a QUIC listener.
% !caps: (!io !actors !fs-ro)
% -spec quic_listen(string(), integer(), quicconfig()) -> quiclistener() | nil.
quic_listen(Host, Port, Cfg) ->
    B = acr_net:acr_udp_bind_opt(Host, Port),
    case (B =:= nil orelse B =:= []) of
        true -> nil;
        false ->
            Fd = al_car(B),
            P = al_cdr(B),
            Pid = spawn(fun() -> al_apply(fun() -> ep_start(Fd, P, Cfg) end, nil) end),
            make_quiclistener(Pid, P, Fd)
    end.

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

%% Connect to host:port (IP literal or "localhost") and complete the authenticated handshake.
% !caps: (!io !actors !fs-ro)
% -spec quic_connect(string(), integer(), quicconfig(), integer()) -> quicconn() | nil.
quic_connect(Host, Port, Cfg, Tmo) ->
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
            Pid = spawn(fun() -> al_apply(fun() -> client_actor(Fd, Ip, Port, Cfg, Seed) end, nil) end),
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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

