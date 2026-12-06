% [Alien pure view (erlang) | 119 fns, 4 structs | 11 effectful]
-module(acr_tls_msg).
-export([number_to_string/1, tls_header/2, tls_plain_record/2, tls_write_record/3, tls_seq_ok/1, tls_seq_next/1, tls_seq_zero/0, tls_nonce/2, tls_deadline/1, tls_ms_left/1, tls_record_header_ok/1, tls_read_record/2, tls_strip_inner/2, tls_dummy_ccs/1, tls_hs_type_ok/2, tls_chunk_end/2, tls_abort/1, tls_alpn_csv_ok/2, tls_alpn_csv/3, tls_alpn_wire/2, tls_alpn_parse/1, tls_alpn_select/2, tls_build_client_hello/5, tls_build_server_hello_psk/6, tls_build_server_hello/5, tls_ext_at/2, tls_id_offered/3, i64_member/2, tls_parse_client_hello/1, tls_key_scheme/1, tls_sigalgs_wire/0, tls_key_kind_opt/1, tls_hrr_random/0, tls_build_hrr/3, tls_ch_psk_info/1, tls_parse_server_hello_psk/4, tls_parse_server_hello/3, be_words/4, tls_negotiation_self_check/0, tls_cert_msg_self_check/0, tls_ee_cache/1, tls_ee_cache_get/2, tls_build_ee/1, tls_build_cert/1, tls_build_cert_request/0, tls_build_finished/2, tls_client_cfg/4, tls_client_groups_default/0, tls_opt_ms/3, tls_client_suites/1, tls_server_suite/1, tls_group_x25519/0, tls_group_hybrid/0, tls_groups_opt/2, tls_kem_client_share/2, tls_kem_server_encaps/3, tls_kem_client_decaps/3, tls_seq_count/1, tls_record_limit/2, tls_kex_self_check/0, tls_client_trust_ok/1, tls_system_ca_pem/0, tls_hello_share/2, tls_group_with_share/2, tls_group_supported/2, tls_client_identity/1, tls_cv_context/2, tls_ee_alpn/2, tls_parse_cert_request/1, tls_finished_ok/3, tls_opt_flag/2, tls_empty_cert_msg/1, tls_max_client_chain/0, tls_max_peer_chain/0, tls_ticket_ok/1, tls_ph_split/7, acr_https_accept_loop/2, http_acc_new/0, http_acc_bytes/1, http_acc_push/3, call_http_handler/2, build_http_resp/1, find_http_body_start/2, parse_http_content_length/4, https_wire_atom_p/1, https_self_check/0, https_host_header/1]).
-export_type([tlsrecord/0, tlshello/0, tlsposths/0, tlshttpsreapermsg/0, tlshttpreq/0, tlshttpresp/0]).

%% Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite (4865, 4866 or
%% 4867), the ALPN protocol ("" for none) and the authenticated peer leaf DER ("" when none was sent).
-record(tlsmeta, {update_owed, cipher, alpn, peer_cert}).

%% Client handshake profile: SNI, optional Ed25519 pin, CA bundle and whether it is enforced, offered
%% suites in preference order, offered ALPN protocols, the optional mTLS chain and signing key, the key
%% exchange groups to offer shares for (preference order), and the explicit unauthenticated opt-in.
-record(tlsclientcfg, {sni, pin, ca_pem, require_ca, ciphers, alpn, cert_chain, key, key_kind, groups, insecure}).

%% Incremental HTTP message reader: reversed chunks, byte count, last three bytes, header end (-1 until
%% seen) and message length (-1 unknown, -2 without Content-Length, else header end plus Content-Length).
-record(httpacc, {chunks, total, tail, body_start, want}).

%% Record tuple preserves the exact transmitted header for AEAD additional data.
-type tlsrecord() :: {integer(), string(), string()}.

%% Parsed ClientHello: X25519 share ("" when absent), legacy session ID, supported offered suites in
%% client order, offered ALPN protocols, the raw signature_algorithms extension, the X25519MLKEM768 share
%% ("" when absent) and the supported_groups vector.
-type tlshello() :: {string(), string(), list(integer()), list(string()), string(), string(), string()}.

%% One reassembled handshake message, unconsumed data, and the next record sequence number.
%% -type tlshandshake() :: {string(), string(), word64()}.

%% Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1.
-type tlsposths() :: {list(string()), list(string()), integer(), integer()}.

%% Empty mailbox marker for an HTTPS worker actor monitored by https-reaper.
%% -type httpsworkermsg() :: {httpsworkerunused}.

%% Reaper commands for the legacy HTTPS accept loop: 'stop, (list 'accept fd), or (list 'closed worker-pid).
-type tlshttpsreapermsg() :: atom() | list(atom() | integer() | pid()).

%% Request record passed to legacy HTTPS handlers (headers are not exposed by this profile).
-type tlshttpreq() :: #{':body' := string(), ':method' := string(), ':path' := string(), ':query' := string()}.

%% Response record accepted by build-http-resp; invalid status or header values still fail closed to 500.
-type tlshttpresp() :: #{':body' => string(), ':content-type' => string(), ':status' => integer() | string(), _ => term()}.

% module acr_tls_msg

%% Format a decimal length or HTTP status on the wire.
% -spec number_to_string(integer()) -> string().
number_to_string(N) ->
    al_str(N).

make_tlsmeta(UpdateOwed, Cipher, Alpn, PeerCert) -> #tlsmeta{update_owed = UpdateOwed, cipher = Cipher, alpn = Alpn, peer_cert = PeerCert}.
tlsmeta_p(X) -> is_record(X, tlsmeta).
tlsmeta_update_owed(#tlsmeta{update_owed = Val}) -> Val.
tlsmeta_with_update_owed(Rec, Val) -> Rec#tlsmeta{update_owed = Val}.
tlsmeta_cipher(#tlsmeta{cipher = Val}) -> Val.
tlsmeta_with_cipher(Rec, Val) -> Rec#tlsmeta{cipher = Val}.
tlsmeta_alpn(#tlsmeta{alpn = Val}) -> Val.
tlsmeta_with_alpn(Rec, Val) -> Rec#tlsmeta{alpn = Val}.
tlsmeta_peer_cert(#tlsmeta{peer_cert = Val}) -> Val.
tlsmeta_with_peer_cert(Rec, Val) -> Rec#tlsmeta{peer_cert = Val}.

make_tlsclientcfg(Sni, Pin, CaPem, RequireCa, Ciphers, Alpn, CertChain, Key, KeyKind, Groups, Insecure) -> #tlsclientcfg{sni = Sni, pin = Pin, ca_pem = CaPem, require_ca = RequireCa, ciphers = Ciphers, alpn = Alpn, cert_chain = CertChain, key = Key, key_kind = KeyKind, groups = Groups, insecure = Insecure}.
tlsclientcfg_p(X) -> is_record(X, tlsclientcfg).
tlsclientcfg_sni(#tlsclientcfg{sni = Val}) -> Val.
tlsclientcfg_with_sni(Rec, Val) -> Rec#tlsclientcfg{sni = Val}.
tlsclientcfg_pin(#tlsclientcfg{pin = Val}) -> Val.
tlsclientcfg_with_pin(Rec, Val) -> Rec#tlsclientcfg{pin = Val}.
tlsclientcfg_ca_pem(#tlsclientcfg{ca_pem = Val}) -> Val.
tlsclientcfg_with_ca_pem(Rec, Val) -> Rec#tlsclientcfg{ca_pem = Val}.
tlsclientcfg_require_ca(#tlsclientcfg{require_ca = Val}) -> Val.
tlsclientcfg_with_require_ca(Rec, Val) -> Rec#tlsclientcfg{require_ca = Val}.
tlsclientcfg_ciphers(#tlsclientcfg{ciphers = Val}) -> Val.
tlsclientcfg_with_ciphers(Rec, Val) -> Rec#tlsclientcfg{ciphers = Val}.
tlsclientcfg_alpn(#tlsclientcfg{alpn = Val}) -> Val.
tlsclientcfg_with_alpn(Rec, Val) -> Rec#tlsclientcfg{alpn = Val}.
tlsclientcfg_cert_chain(#tlsclientcfg{cert_chain = Val}) -> Val.
tlsclientcfg_with_cert_chain(Rec, Val) -> Rec#tlsclientcfg{cert_chain = Val}.
tlsclientcfg_key(#tlsclientcfg{key = Val}) -> Val.
tlsclientcfg_with_key(Rec, Val) -> Rec#tlsclientcfg{key = Val}.
tlsclientcfg_key_kind(#tlsclientcfg{key_kind = Val}) -> Val.
tlsclientcfg_with_key_kind(Rec, Val) -> Rec#tlsclientcfg{key_kind = Val}.
tlsclientcfg_groups(#tlsclientcfg{groups = Val}) -> Val.
tlsclientcfg_with_groups(Rec, Val) -> Rec#tlsclientcfg{groups = Val}.
tlsclientcfg_insecure(#tlsclientcfg{insecure = Val}) -> Val.
tlsclientcfg_with_insecure(Rec, Val) -> Rec#tlsclientcfg{insecure = Val}.

%% Build one record header, shared by framing and AEAD.
% -spec tls_header(integer(), integer()) -> string().
tls_header(Ct, N) ->
    (bytes_byte(Ct) ++ bytes_byte(3) ++ bytes_byte(3) ++ bytes_u16_be(N)).

%% Frame a nonempty TLSPlaintext record, or return nil if its length is out of range.
% -spec tls_plain_record(integer(), string()) -> string() | nil.
tls_plain_record(Ct, Body) ->
    N = al_len(Body),
    case ((N > 0) andalso (N =< 16384)) of
        true -> (tls_header(Ct, N) ++ Body);
        false -> nil
    end.

%% Write a bounded nonempty TLSPlaintext record.
% !caps: !io
% -spec tls_write_record(integer(), integer(), string()) -> integer() | nil.
tls_write_record(Fd, Ct, Body) ->
    Wire = tls_plain_record(Ct, Body),
    case (Wire =:= nil orelse Wire =:= []) of
        true -> nil;
        false -> acr_tcp_write(Fd, Wire, 10000)
    end.

%% Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping.
% -spec tls_seq_ok(word64()) -> boolean().
tls_seq_ok(Seq) ->
    (not ((word64_hi(Seq) =:= 4294967295) andalso (word64_lo(Seq) =:= 4294967295))).

%% Advance one record after checking the sequence is not exhausted.
% -spec tls_seq_next(word64()) -> word64().
tls_seq_next(Seq) ->
    word64_add(Seq, make_word64(0, 1)).

%% The first record at each encryption level uses the all-zero sequence number.
% -spec tls_seq_zero() -> word64().
tls_seq_zero() ->
    make_word64(0, 0).

%% XOR the 96-bit IV with four zero bytes followed by the network-order sequence number.
% -spec tls_nonce(string(), word64()) -> string().
tls_nonce(Iv, Seq) ->
    bytes_xor(Iv, (bytes_u32(0) ++ word64_be(Seq))).

%% Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day).
% !caps: !io
% -spec tls_deadline(integer()) -> integer().
tls_deadline(TimeoutMs) ->
    case (TimeoutMs < 0) of
        true -> -1;
        false ->
            al_wrap((sys_time_ns() + al_wrap((case (TimeoutMs > 86400000) of
    true -> 86400000;
    false -> TimeoutMs
end * 1000000))))
    end.

%% Milliseconds left before deadline for one socket wait: -1 forever, 0 once expired (a non-blocking
%% attempt that only consumes bytes already received), otherwise at least 1.
% !caps: !io
% -spec tls_ms_left(integer()) -> integer().
tls_ms_left(Deadline) ->
    case (Deadline < 0) of
        true -> -1;
        false ->
            Left = al_wrap((Deadline - sys_time_ns())),
            case (Left =< 0) of
                true -> 0;
                false -> al_wrap((al_wrap(al_div(Left, 1000000)) + 1))
            end
    end.

%% Collect exact bytes without repeatedly copying partial reads. Every wait shares one deadline, so a
%% peer that trickles bytes cannot keep the read alive past it.
% local
% !caps: !io
% -spec tcp_read_exact_loop(integer(), integer(), integer(), list(string())) -> string() | nil.
tcp_read_exact_loop(Fd, Remaining, Deadline, Acc) ->
    case (Remaining =< 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Chunk = acr_tcp_read(Fd, Remaining, tls_ms_left(Deadline)),
            case ((Chunk =:= nil orelse Chunk =:= []) orelse (Chunk =:= "")) of
                true -> nil;
                false -> tcp_read_exact_loop(Fd, al_wrap((Remaining - al_len(Chunk))), Deadline, al_cons(Chunk, Acc))
            end
    end.

%% Check the framing bounds before allocating or reading an untrusted record body.
% -spec tls_record_header_ok(string()) -> boolean().
tls_record_header_ok(Hdr) ->
    case (not (al_len(Hdr) =:= 5)) of
        true -> nil;
        false ->
            Ct = al_at(Hdr, 0),
            N = u16_be_at(Hdr, 3),
            case (Ct =:= 20) of
                true -> (N =:= 1);
                false -> case (Ct =:= 21) of
                    true -> (N =:= 2);
                    false -> case (Ct =:= 22) of
                        true -> ((N > 0) andalso (N =< 16384));
                        false -> case (Ct =:= 23) of
                            true -> ((u16_be_at(Hdr, 1) =:= 771) andalso (N >= 17) andalso (N =< 16640));
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Read exactly one bounded record before deadline, retaining the original five header bytes.
% !caps: !io
% -spec tls_read_record(integer(), integer()) -> tlsrecord() | nil.
tls_read_record(Fd, Deadline) ->
    Hdr = tcp_read_exact_loop(Fd, 5, Deadline, nil),
    case ((Hdr =:= nil orelse Hdr =:= []) orelse (not al_truthy(tls_record_header_ok(Hdr)))) of
        true -> nil;
        false ->
            Body = tcp_read_exact_loop(Fd, u16_be_at(Hdr, 3), Deadline, nil),
            case (Body =:= nil orelse Body =:= []) of
                true -> nil;
                false -> al_vec([al_at(Hdr, 0), Hdr, Body])
            end
    end.

%% Search only the padding suffix for the nonzero inner type; all-zero inner records are invalid.
% -spec tls_strip_inner(string(), integer()) -> {integer(), string()} | nil.
tls_strip_inner(Inner, I) ->
    case (I < 0) of
        true -> nil;
        false ->
            Ct = al_at(Inner, I),
            case (Ct =:= 0) of
                true -> tls_strip_inner(Inner, al_wrap((I - 1)));
                false -> case ((I > 16384) orelse ((not (Ct =:= 23)) andalso (I =:= 0))) of
                    true -> nil;
                    false -> case ((Ct =:= 21) orelse (Ct =:= 22) orelse (Ct =:= 23)) of
                        true -> al_cons(Ct, al_sub(Inner, 0, I));
                        false -> nil
                    end
                end
            end
    end.

%% Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only.
% -spec tls_dummy_ccs(tlsrecord()) -> boolean().
tls_dummy_ccs(Rec) ->
    ((al_at(Rec, 0) =:= 20) andalso (al_at(al_at(Rec, 2), 0) =:= 1)).

%% Match a handshake type against an expectation; 1311 admits CertificateRequest (13) or Certificate (11).
% -spec tls_hs_type_ok(integer(), integer()) -> boolean().
tls_hs_type_ok(Got, Want) ->
    ((Got =:= Want) orelse ((Want =:= 1311) andalso ((Got =:= 13) orelse (Got =:= 11)))).

%% Bound an outgoing record to at most 16 KiB of source bytes.
% -spec tls_chunk_end(string(), integer()) -> integer().
tls_chunk_end(Data, Off) ->
    End = al_wrap((Off + 16384)),
    case (End < al_len(Data)) of
        true -> End;
        false -> al_len(Data)
    end.

%% Close an unsuccessful handshake exactly once and return failure to its owner.
% !caps: !io
% -spec tls_abort(integer()) -> R | nil.
tls_abort(Fd) ->
    acr_tcp_close(Fd),
    nil.

%% Encode u16 identifiers in order.
% local
% -spec tls_u16_list(list(integer()), list(string())) -> string().
tls_u16_list(Ids, Acc) ->
    case (Ids =:= nil orelse Ids =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> tls_u16_list(al_cdr(Ids), al_cons(bytes_u16_be(al_car(Ids)), Acc))
    end.

%% A comma-separated ALPN option is "" (no ALPN) or names of 1..255 bytes with no empty entries.
% -spec tls_alpn_csv_ok(string(), integer()) -> boolean().
tls_alpn_csv_ok(S, Off) ->
    case (al_len(S) =:= 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Comma = bytes_find_byte(S, Off, 44),
                Stop = case (Comma < 0) of
                    true -> al_len(S);
                    false -> Comma
                end,
                N = al_wrap((Stop - Off)),
                case (N > 0) of
                    true ->
                        case (N =< 255) of
                            true ->
                                case (Comma < 0) of
                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                    _ ->
                                        tls_alpn_csv_ok(S, al_wrap((Comma + 1)))
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end
    end.

%% Split a validated comma-separated ALPN option into protocol names in order.
% -spec tls_alpn_csv(string(), integer(), list(string())) -> list(string()).
tls_alpn_csv(S, Off, Acc) ->
    case (al_len(S) =:= 0) of
        true -> nil;
        false ->
            Comma = bytes_find_byte(S, Off, 44),
            case (Comma < 0) of
                true -> lists:reverse(al_cons(al_sub(S, Off, al_len(S)), Acc));
                false -> tls_alpn_csv(S, al_wrap((Comma + 1)), al_cons(al_sub(S, Off, Comma), Acc))
            end
    end.

%% RFC 7301 ProtocolNameList body: each name as a u8 length and its bytes.
% -spec tls_alpn_wire(list(string()), list(string())) -> string().
tls_alpn_wire(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> tls_alpn_wire(al_cdr(Names), al_cons((bytes_byte(al_len(al_car(Names))) ++ al_car(Names)), Acc))
    end.

%% The application_layer_protocol_negotiation extension (type 16) for names, or "" when names is empty.
% local
% -spec tls_alpn_ext(list(string())) -> string().
tls_alpn_ext(Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> "";
        false ->
            Body = tls_alpn_wire(Names, nil),
            (bytes_u16_be(16) ++ bytes_u16_be(al_wrap((2 + al_len(Body)))) ++ bytes_u16_be(al_len(Body)) ++ Body)
    end.

%% Decode ProtocolNameList entries in s[off..end); nil when a name is empty or overruns the vector.
% local
% -spec tls_alpn_names(string(), integer(), integer(), list(string())) -> list(string()) | nil.
tls_alpn_names(S, Off, End, Acc) ->
    case (Off =:= End) of
        true -> lists:reverse(Acc);
        false ->
            N = al_at(S, Off),
            Next = al_wrap((al_wrap((Off + 1)) + N)),
            case ((N =:= 0) orelse (Next > End)) of
                true -> nil;
                false -> tls_alpn_names(S, Next, End, al_cons(al_sub(S, al_wrap((Off + 1)), Next), Acc))
            end
    end.

%% Decode an ALPN extension body: a u16-length vector covering the body with at least one name, else nil.
% -spec tls_alpn_parse(string()) -> list(string()) | nil.
tls_alpn_parse(Body) ->
    N = al_len(Body),
    case ((N < 3) orelse (not (u16_be_at(Body, 0) =:= al_wrap((N - 2))))) of
        true -> nil;
        false -> tls_alpn_names(Body, 2, N, nil)
    end.

%% Exact string membership.
% local
% -spec str_member(string(), list(string())) -> boolean().
str_member(X, Xs) ->
    case (not (Xs =:= nil orelse Xs =:= [])) of
        true ->
            case (X =:= al_car(Xs)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    str_member(X, al_cdr(Xs))
            end;
        false -> nil
    end.

%% RFC 7301 server selection: the first server protocol the client also offered, else "".
% -spec tls_alpn_select(list(string()), list(string())) -> string().
tls_alpn_select(Server, Client) ->
    case (Server =:= nil orelse Server =:= []) of
        true -> "";
        false -> case al_truthy(str_member(al_car(Server), Client)) of
            true -> al_car(Server);
            false -> tls_alpn_select(al_cdr(Server), Client)
        end
    end.

%% KeyShareEntry vector body for (group . key_exchange) shares in order.
% local
% -spec tls_share_entries(list({integer(), string()}), list(string())) -> string().
tls_share_entries(Shares, Acc) ->
    case (Shares =:= nil orelse Shares =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            E = al_car(Shares),
            tls_share_entries(
                al_cdr(Shares),
                al_cons((bytes_u16_be(al_car(E)) ++ bytes_u16_be(al_len(al_cdr(E))) ++ al_cdr(E)), Acc)
            )
    end.

%% Group identifiers of shares, in order.
% local
% -spec tls_share_groups(list({integer(), string()}), list(integer())) -> list(integer()).
tls_share_groups(Shares, Acc) ->
    case (Shares =:= nil orelse Shares =:= []) of
        true -> lists:reverse(Acc);
        false -> tls_share_groups(al_cdr(Shares), al_cons(al_car(al_car(Shares)), Acc))
    end.

%% Build ClientHello offering ciphers in preference order, one key share per offered group (supported_groups
%% lists exactly those groups, so a server never needs a retry) and ALPN names, omitting RFC 6066 SNI for
%% empty or IP-literal hosts.
% -spec tls_build_client_hello(string(), list({integer(), string()}), string(), list(integer()), list(string())) -> string().
tls_build_client_hello(Random, Shares, SniHost, CipherIds, Alpn) ->
    Ciphers = (bytes_u16_be(al_wrap((2 * al_len(CipherIds)))) ++ tls_u16_list(CipherIds, nil)),
    Comp = (bytes_byte(1) ++ bytes_byte(0)),
    ExtVer = (bytes_u16_be(43) ++ bytes_u16_be(3) ++ bytes_byte(2) ++ bytes_byte(3) ++ bytes_byte(4)),
    Gids = tls_u16_list(tls_share_groups(Shares, nil), nil),
    ExtGrp = (bytes_u16_be(10) ++ bytes_u16_be(al_wrap((2 + al_len(Gids)))) ++ bytes_u16_be(al_len(Gids)) ++ Gids),
    ExtSig = (bytes_u16_be(13) ++ bytes_u16_be(14) ++ bytes_u16_be(12) ++ tls_sigalgs_wire()),
    Ke = tls_share_entries(Shares, nil),
    ExtKs = (bytes_u16_be(51) ++ bytes_u16_be(al_wrap((2 + al_len(Ke)))) ++ bytes_u16_be(al_len(Ke)) ++ Ke),
    ExtSni = case ((al_len(SniHost) =:= 0) orelse al_truthy(hostname_ip_literal(SniHost))) of
        true -> "";
        false ->
            SniE = (bytes_byte(0) ++ bytes_u16_be(al_len(SniHost)) ++ SniHost),
            (bytes_u16_be(0) ++ bytes_u16_be(al_wrap((2 + al_len(SniE)))) ++ bytes_u16_be(al_len(SniE)) ++ SniE)
    end,
    Exts = (ExtSni ++ ExtVer ++ ExtGrp ++ ExtSig ++ ExtKs ++ tls_alpn_ext(Alpn)),
    ChBody = (bytes_byte(3) ++ bytes_byte(3) ++ Random ++ bytes_byte(0) ++ Ciphers ++ Comp ++ bytes_u16_be(al_len(Exts)) ++ Exts),
    (bytes_byte(1) ++ bytes_u24_be(al_len(ChBody)) ++ ChBody).

%% Build ServerHello selecting cipher, group/share and optional pre_shared_key index (psk-idx < 0 omits ext 41).
% -spec tls_build_server_hello_psk(string(), integer(), string(), string(), integer(), integer()) -> string().
tls_build_server_hello_psk(Random, Group, Share, SessionId, Cipher, PskIdx) ->
    ExtVer = (bytes_u16_be(43) ++ bytes_u16_be(2) ++ bytes_byte(3) ++ bytes_byte(4)),
    ExtKs = (bytes_u16_be(51) ++ bytes_u16_be(al_wrap((4 + al_len(Share)))) ++ bytes_u16_be(Group) ++ bytes_u16_be(al_len(Share)) ++ Share),
    ExtPsk = case (PskIdx < 0) of
        true -> "";
        false -> (bytes_u16_be(41) ++ bytes_u16_be(2) ++ bytes_u16_be(PskIdx))
    end,
    Exts = (ExtVer ++ ExtKs ++ ExtPsk),
    ShBody = (bytes_byte(3) ++ bytes_byte(3) ++ Random ++ bytes_byte(al_len(SessionId)) ++ SessionId ++ bytes_u16_be(Cipher) ++ bytes_byte(0) ++ bytes_u16_be(al_len(Exts)) ++ Exts),
    (bytes_byte(2) ++ bytes_u24_be(al_len(ShBody)) ++ ShBody).

%% Build ServerHello selecting cipher and answering with this server's share for group (no PSK).
% -spec tls_build_server_hello(string(), integer(), string(), string(), integer()) -> string().
tls_build_server_hello(Random, Group, Share, SessionId, Cipher) ->
    tls_build_server_hello_psk(Random, Group, Share, SessionId, Cipher, -1).

%% Parse a vector of TLS extensions into a duplicate-free map of its raw contents.
% local
% -spec tls_extensions(string(), integer(), integer(), #{integer() => string()}) -> #{integer() => string()} | nil.
tls_extensions(S, Off, End, Out) ->
    case (Off =:= End) of
        true -> Out;
        false -> case (al_wrap((Off + 4)) > End) of
            true -> nil;
            false -> Tag = u16_be_at(S, Off),
            Start = al_wrap((Off + 4)),
            Next = al_wrap((Start + u16_be_at(S, al_wrap((Off + 2))))),
            case ((Next > End) orelse maps:is_key(Tag, Out)) of
                true -> nil;
                false -> tls_extensions(S, Next, End, al_put(Out, Tag, al_sub(S, Start, Next)))
            end
        end
    end.

%% Read the extension vector only when it consumes the remainder of the enclosing message.
% -spec tls_ext_at(string(), integer()) -> #{integer() => string()} | nil.
tls_ext_at(S, Off) ->
    Start = al_wrap((Off + 2)),
    case ((Start > al_len(S)) orelse (not (u16_be_at(S, Off) =:= al_wrap((al_len(S) - Start))))) of
        true -> nil;
        false -> tls_extensions(S, Start, al_len(S), #{})
    end.

%% Scan aligned big-endian identifiers in a vector that has already been bounds checked.
% local
% -spec tls_u16_member(string(), integer(), integer(), integer()) -> boolean().
tls_u16_member(S, Off, End, Code) ->
    case (Off < End) of
        true ->
            case (u16_be_at(S, Off) =:= Code) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    tls_u16_member(S, al_wrap((Off + 2)), End, Code)
            end;
        false -> nil
    end.

%% Validate a one- or two-byte length prefixed vector of identifiers and check membership.
% -spec tls_id_offered(string(), integer(), integer()) -> boolean().
tls_id_offered(Wire, Prefix, Id) ->
    N = al_len(Wire),
    case (N >= al_wrap((Prefix + 2))) of
        true ->
            case ((al_wrap((N - Prefix)) band 1) =:= 0) of
                true ->
                    case (case (Prefix =:= 1) of
                        true -> al_at(Wire, 0);
                        false -> u16_be_at(Wire, 0)
                    end =:= al_wrap((N - Prefix))) of
                        true ->
                            tls_u16_member(Wire, Prefix, N, Id);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Select correctly sized X25519 (32 B) and X25519MLKEM768 (1216 B) shares, as (x25519 . hybrid) with ""
%% for an absent one, only after validating the entire key_share vector; a duplicate group, an empty entry
%% or a wrongly sized known share rejects the hello. Missing shares lead to HelloRetryRequest.
% local
% -spec tls_ch_share(string(), integer(), string(), string(), #{integer() => boolean()}) -> {string(), string()} | nil.
tls_ch_share(S, Off, Xs, Hs, Seen) ->
    End = al_len(S),
    Start = al_wrap((Off + 4)),
    case (Off =:= End) of
        true -> al_cons(Xs, Hs);
        false -> case (Start > End) of
            true -> nil;
            false -> Group = u16_be_at(S, Off),
            N = u16_be_at(S, al_wrap((Off + 2))),
            Next = al_wrap((Start + N)),
            case ((Next > End) orelse
                (N =:= 0) orelse
                maps:is_key(Group, Seen) orelse
                ((Group =:= 29) andalso (not (N =:= 32))) orelse
                ((Group =:= 4588) andalso (not (N =:= 1216)))) of
                true -> nil;
                false ->
                    tls_ch_share(
                        S,
                        Next,
                        case (Group =:= 29) of
                            true -> al_sub(S, Start, Next);
                            false -> Xs
                        end,
                        case (Group =:= 4588) of
                            true -> al_sub(S, Start, Next);
                            false -> Hs
                        end,
                        al_put(Seen, Group, true)
                    )
            end
        end
    end.

%% Collect the supported suites (0x1301 AES-128-GCM, 0x1302 AES-256-GCM, 0x1303 ChaCha20-Poly1305) in client order.
% local
% -spec tls_supported_suites(string(), integer(), integer(), list(integer())) -> list(integer()).
tls_supported_suites(S, Off, End, Acc) ->
    case (Off >= End) of
        true -> lists:reverse(Acc);
        false ->
            Id = u16_be_at(S, Off),
            tls_supported_suites(
                S,
                al_wrap((Off + 2)),
                End,
                case ((Id >= 4865) andalso (Id =< 4867) andalso (not al_truthy(i64_member(Id, Acc)))) of
                    true -> al_cons(Id, Acc);
                    false -> Acc
                end
            )
    end.

%% Fixnum membership.
% -spec i64_member(integer(), list(integer())) -> boolean().
i64_member(X, Xs) ->
    case (not (Xs =:= nil orelse Xs =:= [])) of
        true ->
            case (X =:= al_car(Xs)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    i64_member(X, al_cdr(Xs))
            end;
        false -> nil
    end.

%% Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID. supported_groups must
%% list X25519 or X25519MLKEM768; a share is "" when its group has no key share (the server may retry).
%% A present but malformed ALPN extension, or a signature_algorithms list that is not a well-formed
%% vector, rejects the hello; the caller checks the offered schemes against its key.
% -spec tls_parse_client_hello(string()) -> tlshello() | nil.
tls_parse_client_hello(Ch) ->
    case ((al_len(Ch) < 45) orelse (not (u16_be_at(Ch, 4) =:= 771))) of
        true -> nil;
        false ->
            SidLen = al_at(Ch, 38),
            Off = al_wrap((39 + SidLen)),
            CsStart = al_wrap((Off + 2)),
            case ((SidLen > 32) orelse (CsStart > al_len(Ch))) of
                true -> nil;
                false ->
                    CsLen = u16_be_at(Ch, Off),
                    Cm = al_wrap((CsStart + CsLen)),
                    Suites = case (Cm > al_len(Ch)) of
                        true -> nil;
                        false -> tls_supported_suites(Ch, CsStart, Cm, nil)
                    end,
                    case ((CsLen < 2) orelse
                        ((CsLen band 1) =:= 1) orelse
                        (al_wrap((Cm + 4)) > al_len(Ch)) orelse
                        (Suites =:= nil orelse Suites =:= []) orelse
                        (not (u16_be_at(Ch, Cm) =:= 256))) of
                        true -> nil;
                        false ->
                            Ext = tls_ext_at(Ch, al_wrap((Cm + 2))),
                            case ((Ext =:= nil orelse Ext =:= []) orelse
                                (not al_truthy(tls_id_offered(al_map_get_or(Ext, 43, ""), 1, 772))) orelse
                                (not (al_truthy(tls_id_offered(al_map_get_or(Ext, 10, ""), 2, 29)) orelse
                                    al_truthy(tls_id_offered(al_map_get_or(Ext, 10, ""), 2, 4588)))) orelse
                                (not al_truthy(tls_sigalgs_ok(al_map_get_or(Ext, 13, "")))) orelse
                                (not al_truthy(tls_ch_psk_valid(Ch, Ext)))) of
                                true -> nil;
                                false ->
                                    Shares = al_map_get_or(Ext, 51, ""),
                                    Pub = case ((al_len(Shares) >= 2) andalso (u16_be_at(Shares, 0) =:= al_wrap((al_len(Shares) - 2)))) of
                                        true -> tls_ch_share(Shares, 2, "", "", #{});
                                        false -> nil
                                    end,
                                    Alpn = case maps:is_key(16, Ext) of
                                        true -> tls_alpn_parse(maps:get(16, Ext, nil));
                                        false -> nil
                                    end,
                                    case ((Pub =:= nil orelse Pub =:= []) orelse
                                        (maps:is_key(16, Ext) andalso (Alpn =:= nil orelse Alpn =:= []))) of
                                        true -> nil;
                                        false ->
                                            al_vec([
                                                al_car(Pub),
                                                al_sub(Ch, 39, Off),
                                                Suites,
                                                Alpn,
                                                maps:get(13, Ext, nil),
                                                al_cdr(Pub),
                                                maps:get(10, Ext, nil)
                                            ])
                                    end
                            end
                    end
            end
    end.

%% A signature_algorithms body: a u16-length vector of at least one u16 scheme covering the body.
% local
% -spec tls_sigalgs_ok(string()) -> boolean().
tls_sigalgs_ok(Body) ->
    N = al_len(Body),
    ((N >= 4) andalso ((N band 1) =:= 0) andalso (u16_be_at(Body, 0) =:= al_wrap((N - 2)))).

%% The TLS 1.3 SignatureScheme this endpoint uses for a key kind: ecdsa_secp256r1_sha256, ed25519, or
%% mldsa44 / mldsa65 / mldsa87 (0x0904 / 0x0905 / 0x0906, draft-ietf-tls-mldsa).
% -spec tls_key_scheme(atom()) -> integer().
tls_key_scheme(Kind) ->
    case (Kind =:= p256) of
        true -> 1027;
        false -> case (Kind =:= mldsa44) of
            true -> 2308;
            false -> case (Kind =:= mldsa65) of
                true -> 2309;
                false -> case (Kind =:= mldsa87) of
                    true -> 2310;
                    false -> 2055
                end
            end
        end
    end.

%% Verified SignatureSchemes in preference order: ed25519, ecdsa_secp256r1_sha256, rsa_pss_rsae_sha256 and
%% ML-DSA-44/65/87 (12 bytes), offered in ClientHello and CertificateRequest signature_algorithms.
% -spec tls_sigalgs_wire() -> string().
tls_sigalgs_wire() ->
    (bytes_u16_be(2055) ++ bytes_u16_be(1027) ++ bytes_u16_be(2052) ++ bytes_u16_be(2308) ++ bytes_u16_be(2309) ++ bytes_u16_be(2310)).

%% Key kind named by a 'key-kind / 'client-key-kind option: ed25519, p256 or mldsa44/65/87; 'none otherwise.
% -spec tls_key_kind_opt(string()) -> atom().
tls_key_kind_opt(S) ->
    case (S =:= "ed25519") of
        true -> ed25519;
        false -> case (S =:= "p256") of
            true -> p256;
            false -> case (S =:= "mldsa44") of
                true -> mldsa44;
                false -> case (S =:= "mldsa65") of
                    true -> mldsa65;
                    false -> case (S =:= "mldsa87") of
                        true -> mldsa87;
                        false -> none
                    end
                end
            end
        end
    end.

%% RFC 8446 §4.1.3 HelloRetryRequest magic random value (SHA-256 of "HelloRetryRequest").
% -spec tls_hrr_random() -> string().
tls_hrr_random() ->
    bytes_concat(
        [
            bytes_byte(207),
            bytes_byte(33),
            bytes_byte(173),
            bytes_byte(116),
            bytes_byte(229),
            bytes_byte(154),
            bytes_byte(97),
            bytes_byte(17),
            bytes_byte(190),
            bytes_byte(29),
            bytes_byte(140),
            bytes_byte(2),
            bytes_byte(30),
            bytes_byte(101),
            bytes_byte(184),
            bytes_byte(145),
            bytes_byte(194),
            bytes_byte(162),
            bytes_byte(17),
            bytes_byte(22),
            bytes_byte(122),
            bytes_byte(187),
            bytes_byte(140),
            bytes_byte(94),
            bytes_byte(7),
            bytes_byte(158),
            bytes_byte(9),
            bytes_byte(226),
            bytes_byte(200),
            bytes_byte(168),
            bytes_byte(51),
            bytes_byte(156)
        ]
    ).

%% Build a HelloRetryRequest (RFC 8446 4.1.4) that selects group and echoes the legacy session ID.
%% Its random is the fixed SHA-256("HelloRetryRequest") value that marks a retry.
%% The suite is the one the ServerHello will repeat.
% -spec tls_build_hrr(string(), integer(), integer()) -> string().
tls_build_hrr(SessionId, Cipher, Group) ->
    Exts = (bytes_u16_be(43) ++ bytes_u16_be(2) ++ bytes_u16_be(772) ++ bytes_u16_be(51) ++ bytes_u16_be(2) ++ bytes_u16_be(Group)),
    Body = (bytes_u16_be(771) ++ tls_hrr_random() ++ bytes_byte(al_len(SessionId)) ++ SessionId ++ bytes_u16_be(Cipher) ++ bytes_byte(0) ++ bytes_u16_be(al_len(Exts)) ++ Exts),
    (bytes_byte(2) ++ bytes_u24_be(al_len(Body)) ++ Body).

%% Reject ServerHello randoms carrying the HelloRetryRequest magic or TLS 1.2/1.1 downgrade sentinels.
% local
% -spec tls_sh_random_ok(string()) -> boolean().
tls_sh_random_ok(Sh) ->
    Rand = al_sub(Sh, 6, 38),
    Tail8 = al_sub(Sh, 30, 38),
    ((not (Rand =:= tls_hrr_random())) andalso
        (not (Tail8 =:= ("DOWNGRD" ++ bytes_byte(1)))) andalso
        (not (Tail8 =:= ("DOWNGRD" ++ bytes_byte(0))))).

%% Reject malformed PSK offers even when resumption is disabled. A well-framed modes
%% extension need not offer DHE; that only makes its PSKs ineligible for selection.
% local
% -spec tls_ch_psk_valid(string(), #{integer() => string()}) -> boolean().
tls_ch_psk_valid(Ch, Ext) ->
    case (not maps:is_key(41, Ext)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Modes = al_map_get_or(Ext, 45, ""),
                N = al_len(Modes),
                case (N >= 2) of
                    true ->
                        case (al_at(Modes, 0) =:= al_wrap((N - 1))) of
                            true ->
                                case al_truthy(tls_psk_check_last_ext(Ch)) of
                                    true ->
                                        (not al_null(tls_psk_parse_ch_ext(Ch, maps:get(41, Ext, nil))));
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end
    end.

%% Check whether a psk_key_exchange_modes (45) extension body offers mode 1 (psk_dhe_ke).
% local
% -spec tls_kex_mode_dhe_loop(string(), integer(), integer()) -> boolean().
tls_kex_mode_dhe_loop(S, I, End) ->
    case (I < End) of
        true ->
            case (al_at(S, I) =:= 1) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    tls_kex_mode_dhe_loop(S, al_wrap((I + 1)), End)
            end;
        false -> nil
    end.

%% Extract (has-psk-dhe-ke . pre_shared_key-body) from a validated ClientHello; "" body means no PSK offered.
% -spec tls_ch_psk_info(string()) -> {boolean(), string()}.
tls_ch_psk_info(Ch) ->
    SidLen = al_at(Ch, 38),
    CsOff = al_wrap((39 + SidLen)),
    CompOff = al_wrap((al_wrap((CsOff + 2)) + u16_be_at(Ch, CsOff))),
    ExtOff = al_wrap((al_wrap((CompOff + 1)) + al_at(Ch, CompOff))),
    Ext = tls_ext_at(Ch, ExtOff),
    case ((Ext =:= nil orelse Ext =:= []) orelse (not maps:is_key(41, Ext))) of
        true -> al_cons(nil, "");
        false ->
            Modes = al_map_get_or(Ext, 45, ""),
            Mn = al_len(Modes),
            DheOk = case (Mn >= 2) of
                true ->
                    case (al_at(Modes, 0) =:= al_wrap((Mn - 1))) of
                        true ->
                            tls_kex_mode_dhe_loop(Modes, 1, Mn);
                        false -> nil
                    end;
                false -> nil
            end,
            al_cons(DheOk, maps:get(41, Ext, nil))
    end.

%% Require the offered TLS version, one of the offered suites and groups, and valid random; when psk-offered is
%% true, also accept pre_shared_key (41) selecting identity 0. Returns #(suite group server-share psk-selected).
% -spec tls_parse_server_hello_psk(string(), list(integer()), list(integer()), boolean()) -> {integer(), integer(), string(), boolean()} | nil.
tls_parse_server_hello_psk(Sh, Offered, Groups, PskOffered) ->
    case ((al_len(Sh) < 44) orelse
        (not (u16_be_at(Sh, 4) =:= 771)) orelse
        (not (al_at(Sh, 38) =:= 0)) orelse
        (not al_truthy(i64_member(u16_be_at(Sh, 39), Offered))) orelse
        (not (al_at(Sh, 41) =:= 0)) orelse
        (not al_truthy(tls_sh_random_ok(Sh)))) of
        true -> nil;
        false ->
            Ext = tls_ext_at(Sh, 42),
            case ((Ext =:= nil orelse Ext =:= []) orelse
                (not (al_map_get_or(Ext, 43, "") =:= bytes_u16_be(772)))) of
                true -> nil;
                false ->
                    N = al_len(Ext),
                    HasPsk = maps:is_key(41, Ext),
                    PskOk = case al_truthy(PskOffered) of
                        true ->
                            case al_truthy(HasPsk) of
                                true ->
                                    ((N =:= 3) andalso (maps:get(41, Ext, nil) =:= bytes_u16_be(0)));
                                false -> nil
                            end;
                        false -> nil
                    end,
                    FullOk = ((not al_truthy(HasPsk)) andalso (N =:= 2)),
                    Share = al_map_get_or(Ext, 51, ""),
                    Sn = al_len(Share),
                    Group = case (Sn >= 4) of
                        true -> u16_be_at(Share, 0);
                        false -> 0
                    end,
                    Want = case (Group =:= 29) of
                        true -> 32;
                        false -> 1120
                    end,
                    case ((al_truthy(PskOk) orelse al_truthy(FullOk)) andalso
                        (Sn >= 4) andalso
                        al_truthy(i64_member(Group, Groups)) andalso
                        ((Group =:= 29) orelse (Group =:= 4588)) andalso
                        (u16_be_at(Share, 2) =:= Want) andalso
                        (Sn =:= al_wrap((4 + Want)))) of
                        true -> al_vec([u16_be_at(Sh, 39), Group, al_sub(Share, 4, Sn), PskOk]);
                        false -> nil
                    end
            end
    end.

%% Require the offered TLS version, one of the offered suites and groups, and valid random (no PSK).
% -spec tls_parse_server_hello(string(), list(integer()), list(integer())) -> {integer(), integer(), string()} | nil.
tls_parse_server_hello(Sh, Offered, Groups) ->
    R = tls_parse_server_hello_psk(Sh, Offered, Groups, nil),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false -> al_vec([al_at(R, 0), al_at(R, 1), al_at(R, 2)])
    end.

%% Pack four big-endian 32-bit words, for fixed test vectors.
% -spec be_words(integer(), integer(), integer(), integer()) -> string().
be_words(A, B, C, D) ->
    (bytes_u32_be(A) ++ bytes_u32_be(B) ++ bytes_u32_be(C) ++ bytes_u32_be(D)).

%% Client-side negotiation guards: EncryptedExtensions may only select one offered ALPN protocol, the
%% ServerHello suite must be one this client offered, and CertificateRequest/empty Certificate framing.
% -spec tls_negotiation_self_check() -> boolean().
tls_negotiation_self_check() ->
    H2 = tls_alpn_ext(["h2"]),
    H2Body = al_sub(H2, 4, al_len(H2)),
    Two = tls_alpn_ext(["h2", "http/1.1"]),
    TwoBody = al_sub(Two, 4, al_len(Two)),
    Sh = tls_build_server_hello(zero_bytes(32), 29, zero_bytes(32), "", 4865),
    Cr = tls_build_cert_request(),
    case (tls_ee_alpn(#{}, nil) =:= "") of
        true ->
            case (tls_ee_alpn(#{}, ["h2"]) =:= "") of
                true ->
                    case (tls_ee_alpn(#{16 => H2Body}, ["http/1.1", "h2"]) =:= "h2") of
                        true ->
                            case al_null(tls_ee_alpn(#{16 => H2Body}, ["http/1.1"])) of
                                true ->
                                    case al_null(tls_ee_alpn(#{16 => H2Body}, nil)) of
                                        true ->
                                            case al_null(tls_ee_alpn(#{16 => TwoBody}, ["h2", "http/1.1"])) of
                                                true ->
                                                    case al_null(tls_ee_alpn(#{5 => ""}, nil)) of
                                                        true ->
                                                            case (not al_null(tls_parse_server_hello(Sh, [4867, 4865], [29]))) of
                                                                true ->
                                                                    case al_null(tls_parse_server_hello(Sh, [4867], [29])) of
                                                                        true ->
                                                                            case al_null(tls_parse_server_hello(Sh, [4867, 4865], [4588])) of
                                                                                true ->
                                                                                    case (tls_parse_cert_request(Cr) =:= al_sub(Cr, 11, al_len(Cr))) of
                                                                                        true ->
                                                                                            case al_null(tls_parse_cert_request((al_sub(Cr, 0, 4) ++ bytes_byte(1) ++ al_sub(Cr, 5, al_len(Cr))))) of
                                                                                                true ->
                                                                                                    case al_null(tls_parse_cert_request((bytes_byte(13) ++ bytes_u24_be(3) ++ bytes_byte(0) ++ bytes_u16_be(0)))) of
                                                                                                        true ->
                                                                                                            case al_truthy(tls_empty_cert_msg(tls_build_cert(nil))) of
                                                                                                                true ->
                                                                                                                    (not al_truthy(tls_empty_cert_msg(tls_build_cert(["x"]))));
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

%% Frame one Certificate message around a fixed leaf DER and the given CertificateEntry extension vector.
% local
% -spec tls_cert_msg_fixture(string(), string()) -> string().
tls_cert_msg_fixture(Der, Ext) ->
    Entry = (bytes_u24_be(al_len(Der)) ++ Der ++ bytes_u16_be(al_len(Ext)) ++ Ext),
    Body = (bytes_byte(0) ++ bytes_u24_be(al_len(Entry)) ++ Entry),
    (bytes_byte(11) ++ bytes_u24_be(al_len(Body)) ++ Body).

%% A Certificate entry may not carry extensions this client never requested; an empty vector is accepted.
% -spec tls_cert_msg_self_check() -> boolean().
tls_cert_msg_self_check() ->
    Der = (bytes_byte(48) ++ bytes_byte(1) ++ bytes_byte(0)),
    ((tls_extract_leaf_cert(tls_cert_msg_fixture(Der, "")) =:= Der) andalso
        al_null(tls_extract_leaf_cert(tls_cert_msg_fixture(Der, (bytes_u16_be(18) ++ bytes_u16_be(0))))) andalso
        al_null(tls_extract_cert_chain(tls_cert_msg_fixture(Der, (bytes_u16_be(5) ++ bytes_u16_be(0)))))).

%% Prebuild the EncryptedExtensions message for every ALPN the server may select ("" included),
%% so a handshake reuses the cached bytes instead of rebuilding the same extension per connection.
% local
% -spec tls_ee_cache_loop(list(string()), list({string(), string()})) -> list({string(), string()}).
tls_ee_cache_loop(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false -> tls_ee_cache_loop(al_cdr(Names), al_cons(al_cons(al_car(Names), tls_build_ee(al_car(Names))), Acc))
    end.

%% Cache the no-ALPN message as well as the server's configured ALPN choices.
% -spec tls_ee_cache(list(string())) -> list({string(), string()}).
tls_ee_cache(Names) ->
    al_cons(al_cons("", tls_build_ee("")), tls_ee_cache_loop(Names, nil)).

%% Cached EncryptedExtensions for alpn, falling back to building it when the cache predates the
%% selection (never happens for configs built through acr-tls-server-cfg-opts, kept defensive).
% -spec tls_ee_cache_get(list({string(), string()}), string()) -> string().
tls_ee_cache_get(Cache, Alpn) ->
    case (Cache =:= nil orelse Cache =:= []) of
        true -> tls_build_ee(Alpn);
        false -> case (al_car(al_car(Cache)) =:= Alpn) of
            true -> al_cdr(al_car(Cache));
            false -> tls_ee_cache_get(al_cdr(Cache), Alpn)
        end
    end.

%% Build EncryptedExtensions carrying only the selected ALPN protocol, if any.
% -spec tls_build_ee(string()) -> string().
tls_build_ee(Alpn) ->
    Exts = case (Alpn =:= "") of
        true -> "";
        false -> tls_alpn_ext([Alpn])
    end,
    Body = (bytes_u16_be(al_len(Exts)) ++ Exts),
    (bytes_byte(8) ++ bytes_u24_be(al_len(Body)) ++ Body).

%% CertificateEntry list for a leaf-first DER chain, each with an empty extension vector.
% local
% -spec tls_cert_entries(list(string()), list(string())) -> string().
tls_cert_entries(Ders, Acc) ->
    case (Ders =:= nil orelse Ders =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            tls_cert_entries(
                al_cdr(Ders),
                al_cons((bytes_u24_be(al_len(al_car(Ders))) ++ al_car(Ders) ++ bytes_u16_be(0)), Acc)
            )
    end.

%% Build a Certificate message with an empty request context; an empty chain is the mTLS "no certificate".
% -spec tls_build_cert(list(string())) -> string().
tls_build_cert(Ders) ->
    Entries = tls_cert_entries(Ders, nil),
    Clist = (bytes_byte(0) ++ bytes_u24_be(al_len(Entries)) ++ Entries),
    (bytes_byte(11) ++ bytes_u24_be(al_len(Clist)) ++ Clist).

%% CertificateRequest with an empty context and the schemes this server verifies (tls-sigalgs-wire).
% -spec tls_build_cert_request() -> string().
tls_build_cert_request() ->
    Algs = (bytes_u16_be(12) ++ tls_sigalgs_wire()),
    Exts = (bytes_u16_be(13) ++ bytes_u16_be(al_len(Algs)) ++ Algs),
    Body = (bytes_byte(0) ++ bytes_u16_be(al_len(Exts)) ++ Exts),
    (bytes_byte(13) ++ bytes_u24_be(al_len(Body)) ++ Body).

%% Build Finished message.
% -spec tls_build_finished(string(), string()) -> string().
tls_build_finished(BaseKey, Th) ->
    Verify = tls13_finished_verify(BaseKey, Th),
    (bytes_byte(20) ++ bytes_u24_be(al_len(Verify)) ++ Verify).

%% Default client profile: all three suites (ChaCha20-Poly1305, then AES-128-GCM, then AES-256-GCM), no ALPN,
%% no client certificate, and X25519MLKEM768 + X25519 key shares (tls-client-groups-default).
% -spec tls_client_cfg(string(), string(), string(), boolean()) -> tlsclientcfg().
tls_client_cfg(Sni, Pin, CaPem, RequireCa) ->
    make_tlsclientcfg(
        Sni,
        Pin,
        CaPem,
        RequireCa,
        [4867, 4865, 4866],
        nil,
        nil,
        "",
        none,
        tls_client_groups_default(),
        nil
    ).

%% Default client key exchange: post-quantum X25519MLKEM768 first, then X25519, one share each, so PQ servers
%% negotiate the hybrid and X25519-only servers select the X25519 share with no HelloRetryRequest.
% -spec tls_client_groups_default() -> list(integer()).
tls_client_groups_default() ->
    [4588, 29].

%% Parse a millisecond option: default when absent, -2 when it is not a plain decimal of at most 9 digits.
% -spec tls_opt_ms(#{atom() => string()}, atom(), integer()) -> integer().
tls_opt_ms(Opts, Key, Default) ->
    S = al_map_get_or(Opts, Key, ""),
    case (al_len(S) =:= 0) of
        true -> Default;
        false -> case ((al_len(S) > 9) orelse (not al_truthy(http_digits_ok(S, 0)))) of
            true -> -2;
            false -> decimal_at(S, 0, 0)
        end
    end.

%% Read a PEM option that is inline text (contains "-----BEGIN ") or else a file path; "" stays "".
% local
% !caps: !fs-ro
% -spec tls_load_pem_argument(string()) -> string().
tls_load_pem_argument(PemOrPath) ->
    case (al_len(PemOrPath) =:= 0) of
        true -> "";
        false -> case (string_find(PemOrPath, "-----BEGIN ", 0) >= 0) of
            true -> PemOrPath;
            false -> read_file(PemOrPath)
        end
    end.

%% Client suite option: "" offers all three (ChaCha20, AES-128-GCM, AES-256-GCM), "aes128gcm", "aes256gcm" or
%% "chacha20" offer one; nil if unknown.
% -spec tls_client_suites(string()) -> list(integer()) | nil.
tls_client_suites(S) ->
    case (S =:= "") of
        true -> [4867, 4865, 4866];
        false -> case (S =:= "aes128gcm") of
            true -> [4865];
            false -> case (S =:= "aes256gcm") of
                true -> [4866];
                false -> case (S =:= "chacha20") of
                    true -> [4867];
                    false -> nil
                end
            end
        end
    end.

%% Server suite option: 0 follows the client's order, else the only permitted suite; -1 if unknown.
% -spec tls_server_suite(string()) -> integer().
tls_server_suite(S) ->
    case (S =:= "") of
        true -> 0;
        false -> case (S =:= "aes128gcm") of
            true -> 4865;
            false -> case (S =:= "aes256gcm") of
                true -> 4866;
                false -> case (S =:= "chacha20") of
                    true -> 4867;
                    false -> -1
                end
            end
        end
    end.

%% TLS 1.3 NamedGroup x25519 (RFC 8446 4.2.7).
% -spec tls_group_x25519() -> integer().
tls_group_x25519() ->
    29.

%% TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC, draft-ietf-tls-ecdhe-mlkem): ML-KEM-768 then X25519.
% -spec tls_group_hybrid() -> integer().
tls_group_hybrid() ->
    4588.

%% Parse one comma-separated group name list from off ("x25519", "x25519mlkem768", case-insensitive) into ids.
% local
% -spec tls_groups_csv(string(), integer(), list(integer())) -> list(integer()) | nil.
tls_groups_csv(S, Off, Acc) ->
    Comma = bytes_find_byte(S, Off, 44),
    Stop = case (Comma < 0) of
        true -> al_len(S);
        false -> Comma
    end,
    Name = bytes_ascii_downcase(al_sub(S, Off, Stop)),
    Id = case (Name =:= "x25519") of
        true -> 29;
        false -> case (Name =:= "x25519mlkem768") of
            true -> 4588;
            false -> 0
        end
    end,
    case ((Id =:= 0) orelse al_truthy(i64_member(Id, Acc))) of
        true -> nil;
        false -> case (Comma < 0) of
            true -> lists:reverse(al_cons(Id, Acc));
            false -> tls_groups_csv(S, al_wrap((Comma + 1)), al_cons(Id, Acc))
        end
    end.

%% Key exchange groups option in preference order: "" keeps default; nil for an unknown, empty or repeated name.
% -spec tls_groups_opt(string(), list(integer())) -> list(integer()) | nil.
tls_groups_opt(S, Default) ->
    case (S =:= "") of
        true -> Default;
        false -> tls_groups_csv(S, 0, nil)
    end.

%% X25519MLKEM768 client share ek (1184 B) || X25519 public key (32 B) from a 64-byte ML-KEM seed and the X25519
%% scalar; nil when either input is malformed.
% -spec tls_kem_client_share(string(), string()) -> string() | nil.
tls_kem_client_share(Seed, XSk) ->
    case exp_crypto_mlkem:x25519_mlkem768_client_share(Seed, XSk) of
        _ -> share;
        _ -> nil;
        _ -> nil
    end.

%% Server side of X25519MLKEM768: (ct (1088 B) || X25519 public key . ss_mlkem768 || ss_x25519), or nil for a
%% malformed or non-canonical client ek or an all-zero X25519 secret.
% -spec tls_kem_server_encaps(string(), string(), string()) -> {string(), string()} | nil.
tls_kem_server_encaps(Share, M, XSk) ->
    case exp_crypto_mlkem:x25519_mlkem768_server_encaps(Share, M, XSk) of
        _ -> al_cons(exp_crypto_mlkem:kemenc_ct(enc), exp_crypto_mlkem:kemenc_ss(enc));
        _ -> nil;
        _ -> nil
    end.

%% Client side of X25519MLKEM768: the 64-byte combined secret from the 1120-byte server share, or nil for a
%% wrongly sized share or an all-zero X25519 secret (a bad ciphertext yields FO implicit rejection instead).
% -spec tls_kem_client_decaps(string(), string(), string()) -> string() | nil.
tls_kem_client_decaps(Seed, XSk, Share) ->
    case exp_crypto_mlkem:x25519_mlkem768_client_decaps(Seed, XSk, Share) of
        _ -> ss;
        _ -> nil;
        _ -> nil
    end.

%% Saturate the 64-bit record count at the largest supported budget, avoiding fixnum overflow.
% -spec tls_seq_count(word64()) -> integer().
tls_seq_count(Seq) ->
    case (word64_hi(Seq) >= 16) of
        true -> 68719476736;
        false -> al_wrap((al_wrap((word64_hi(Seq) * 4294967296)) + word64_lo(Seq)))
    end.

%% Conservative local RFC 8446 5.5 record budget, enforced in both sending and receiving directions: 2^23 records
%% for AES-GCM keys (16-byte AES-128, 33-byte tagged AES-256), 2^36 for ChaCha20-Poly1305.
% -spec tls_record_limit(integer(), boolean()) -> integer().
tls_record_limit(KeyLen, _Rx) ->
    case ((KeyLen =:= 16) orelse (KeyLen =:= 33)) of
        true -> 8388608;
        false -> 68719476736
    end.

%% Group option parsing, record budgets and one X25519MLKEM768 handshake share round trip with fixed seeds.
% -spec tls_kex_self_check() -> boolean().
tls_kex_self_check() ->
    Seed = ("alien-kex-seed" ++ zero_bytes(50)),
    Cx = (bytes_byte(7) ++ zero_bytes(31)),
    Sx = (bytes_byte(9) ++ zero_bytes(31)),
    M = (bytes_byte(3) ++ zero_bytes(31)),
    Share = tls_kem_client_share(Seed, Cx),
    Enc = case (Share =:= nil orelse Share =:= []) of
        true -> nil;
        false -> tls_kem_server_encaps(Share, M, Sx)
    end,
    Ss = case (Enc =:= nil orelse Enc =:= []) of
        true -> nil;
        false -> tls_kem_client_decaps(Seed, Cx, al_car(Enc))
    end,
    ((tls_groups_opt("", [29]) =:= [29]) andalso
        (tls_groups_opt("X25519MLKEM768,x25519", nil) =:= [4588, 29]) andalso
        al_null(tls_groups_opt("x25519,x25519", nil)) andalso
        al_null(tls_groups_opt("x25519,", nil)) andalso
        al_null(tls_groups_opt("secp256r1", nil)) andalso
        (tls_record_limit(16, nil) =:= 8388608) andalso
        (tls_record_limit(32, nil) =:= 68719476736) andalso
        (tls_record_limit(16, true) =:= 8388608) andalso
        (tls_record_limit(32, true) =:= 68719476736) andalso
        (tls_record_limit(33, nil) =:= 8388608) andalso
        (tls_record_limit(33, true) =:= 8388608) andalso
        (tls_seq_count(make_word64(4294967295, 4294967295)) =:= 68719476736) andalso
        (tls_seq_count(make_word64(1, 5)) =:= 4294967301) andalso
        (not (Share =:= nil orelse Share =:= [])) andalso
        (al_len(Share) =:= 1216) andalso
        (not (Enc =:= nil orelse Enc =:= [])) andalso
        (al_len(al_car(Enc)) =:= 1120) andalso
        (al_len(al_cdr(Enc)) =:= 64) andalso
        (Ss =:= al_cdr(Enc)) andalso
        al_null(tls_kem_server_encaps(al_sub(Share, 0, 1215), M, Sx)) andalso
        al_null(tls_kem_client_decaps(Seed, Cx, al_sub(al_car(Enc), 0, 1119)))).

%% Fail closed before connecting unless the server will be authenticated: a usable CA trust store with a valid
%% identity (require-ca; the chain must then match it by RFC 6125 SAN DNS/IP rules), a 32-byte Ed25519 pin, or
%% the explicit insecure opt-in of acr-tls-connect-insecure or 'insecure-skip-verify.
% -spec tls_client_trust_ok(tlsclientcfg()) -> boolean().
tls_client_trust_ok(Cfg) ->
    case al_truthy(tlsclientcfg_require_ca(Cfg)) of
        true ->
            case al_truthy(https_wire_atom_p(tlsclientcfg_sni(Cfg))) of
                true ->
                    ((not (tlsclientcfg_ca_pem(Cfg) =:= "")) andalso
                        (not al_null(x509_parse_roots(pem_parse_certs(tlsclientcfg_ca_pem(Cfg)), nil))));
                false -> nil
            end;
        false ->
            case (al_len(tlsclientcfg_pin(Cfg)) =:= 32) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    tlsclientcfg_insecure(Cfg)
            end
    end.

%% System CA bundle text from the conventional Debian-style or Red Hat-style path, or "" when neither is readable.
% !caps: !fs-ro
% -spec tls_system_ca_pem() -> string().
tls_system_ca_pem() ->
    case (not al_null(sys_stat("/etc/ssl/certs/ca-certificates.crt"))) of
        true -> read_file("/etc/ssl/certs/ca-certificates.crt");
        false -> case (not al_null(sys_stat("/etc/pki/tls/certs/ca-bundle.crt"))) of
            true -> read_file("/etc/pki/tls/certs/ca-bundle.crt");
            false -> ""
        end
    end.

%% The client's key share for group ("" when it sent none).
% -spec tls_hello_share(tlshello(), integer()) -> string().
tls_hello_share(Hello, Group) ->
    case (Group =:= tls_group_hybrid()) of
        true -> al_at(Hello, 5);
        false -> al_at(Hello, 0)
    end.

%% First enabled group (server preference order) the client both lists in supported_groups and sent a share for,
%% as (group . share); a share for an unlisted group is never used (RFC 8446 4.2.8).
% -spec tls_group_with_share(tlshello(), list(integer())) -> {integer(), string()} | nil.
tls_group_with_share(Hello, Groups) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> nil;
        false -> case ((not (tls_hello_share(Hello, al_car(Groups)) =:= "")) andalso
            al_truthy(tls_id_offered(al_at(Hello, 6), 2, al_car(Groups)))) of
            true -> al_cons(al_car(Groups), tls_hello_share(Hello, al_car(Groups)));
            false -> tls_group_with_share(Hello, al_cdr(Groups))
        end
    end.

%% First enabled group listed in the client's supported_groups, as (group . "") asking for HelloRetryRequest.
% -spec tls_group_supported(tlshello(), list(integer())) -> {integer(), string()} | nil.
tls_group_supported(Hello, Groups) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> nil;
        false -> case al_truthy(tls_id_offered(al_at(Hello, 6), 2, al_car(Groups))) of
            true -> al_cons(al_car(Groups), "");
            false -> tls_group_supported(Hello, al_cdr(Groups))
        end
    end.

%% Client mTLS identity from options as (cons (cons kind key) chain): 'client-cert-pem / 'client-key-pem
%% (PEM text or paths), or raw 'client-cert-der / 'client-key / 'client-key-kind. Kind 'none means no
%% identity is configured; nil means it is incomplete, unparsable or holds an out-of-range key.
% !caps: !fs-ro
% -spec tls_client_identity(#{atom() => string()}) -> {{atom(), string()}, list(string())} | nil.
tls_client_identity(Opts) ->
    CertPem = tls_load_pem_argument(al_map_get_or(Opts, 'client-cert-pem', "")),
    KeyPem = tls_load_pem_argument(al_map_get_or(Opts, 'client-key-pem', "")),
    CertDer = al_map_get_or(Opts, 'client-cert-der', ""),
    RawKey = al_map_get_or(Opts, 'client-key', ""),
    KindS = al_map_get_or(Opts, 'client-key-kind', ""),
    RawKind = tls_key_kind_opt(
        case (KindS =:= "") of
            true -> "ed25519";
            false -> KindS
        end
    ),
    Chain = case (CertPem =:= "") of
        true ->
            case (CertDer =:= "") of
                true -> nil;
                false -> [CertDer]
            end;
        false -> pem_parse_certs(CertPem)
    end,
    Key = case (not (KeyPem =:= "")) of
        true -> pem_parse_ec_key(KeyPem);
        false -> case (RawKey =:= "") of
            true -> nil;
            false -> case (RawKind =:= none) of
                true -> nil;
                false -> al_cons(RawKind, RawKey)
            end
        end
    end,
    case ((Chain =:= nil orelse Chain =:= []) andalso (KeyPem =:= "") andalso (RawKey =:= "")) of
        true -> [al_cons(none, "")];
        false -> case ((Chain =:= nil orelse Chain =:= []) orelse
            (Key =:= nil orelse Key =:= []) orelse
            (not (al_len(al_cdr(Key)) =:= 32))) of
            true -> nil;
            false -> case ((al_car(Key) =:= p256) andalso (not al_truthy(p256_scalar_ok(al_cdr(Key))))) of
                true -> nil;
                false -> al_cons(Key, Chain)
            end
        end
    end.

%% Bind the signature to the RFC 8446 server or client CertificateVerify context and handshake hash.
% -spec tls_cv_context(string(), boolean()) -> string().
tls_cv_context(ThHash, Client) ->
    ("                                                                " ++ case al_truthy(Client) of
    true -> "TLS 1.3, client CertificateVerify";
    false -> "TLS 1.3, server CertificateVerify"
end ++ bytes_byte(0) ++ ThHash).

%% Validate EncryptedExtensions for this ClientHello: only the empty SNI acknowledgement, a well-formed
%% supported_groups hint and, when ALPN was offered, exactly one offered protocol. Returns the selected
%% protocol ("" when none) or nil to reject.
% -spec tls_ee_alpn(#{integer() => string()}, list(string())) -> string() | nil.
tls_ee_alpn(Ext, Offered) ->
    Sni = maps:is_key(0, Ext),
    Groups = maps:is_key(10, Ext),
    Alpn = maps:is_key(16, Ext),
    case ((al_len(Ext) =:= al_wrap((al_wrap((case al_truthy(Sni) of
            true -> 1;
            false -> 0
        end + case al_truthy(Groups) of
            true -> 1;
            false -> 0
        end)) + case al_truthy(Alpn) of
            true -> 1;
            false -> 0
        end))) andalso
        ((not al_truthy(Sni)) orelse (maps:get(0, Ext, nil) =:= "")) andalso
        ((not al_truthy(Groups)) orelse
            al_truthy(begin
                Ids = maps:get(10, Ext, nil),
                N = al_len(Ids),
                ((N >= 4) andalso ((N band 1) =:= 0) andalso (u16_be_at(Ids, 0) =:= al_wrap((N - 2))))
            end))) of
        true ->
            case (not al_truthy(Alpn)) of
                true -> "";
                false ->
                    Names = tls_alpn_parse(maps:get(16, Ext, nil)),
                    case ((not (Names =:= nil orelse Names =:= [])) andalso
                        al_null(al_cdr(Names)) andalso
                        al_truthy(str_member(al_car(Names), Offered))) of
                        true -> al_car(Names);
                        false -> nil
                    end
            end;
        false -> nil
    end.

%% Parse an in-handshake CertificateRequest: empty context and a well-formed extension vector holding
%% signature_algorithms. Returns that extension body, or nil to reject.
% -spec tls_parse_cert_request(string()) -> string() | nil.
tls_parse_cert_request(Msg) ->
    case ((al_len(Msg) < 7) orelse (not (al_at(Msg, 4) =:= 0))) of
        true -> nil;
        false ->
            Ext = tls_ext_at(Msg, 5),
            case ((not (Ext =:= nil orelse Ext =:= [])) andalso
                maps:is_key(13, Ext) andalso
                al_truthy(tls_sigalgs_ok(maps:get(13, Ext, nil)))) of
                true -> maps:get(13, Ext, nil);
                false -> nil
            end
    end.

%% Finished is exactly one HMAC of the suite hash (Hash.length = the traffic secret length, 32 or 48).
%% Comparison always scans every verify byte.
% -spec tls_finished_ok(string(), string(), string()) -> boolean().
tls_finished_ok(Msg, Key, Th) ->
    N = al_wrap((4 + al_len(Key))),
    case (al_len(Msg) =:= N) of
        true ->
            bytes_ct_eq(al_sub(Msg, 4, N), tls13_finished_verify(Key, Th));
        false -> nil
    end.

%% A boolean option is set unless absent, "0", "false" or "no".
% -spec tls_opt_flag(#{atom() => string()}, atom()) -> boolean().
tls_opt_flag(Opts, Key) ->
    S = al_map_get_or(Opts, Key, ""),
    (not ((S =:= "") orelse (S =:= "0") orelse (S =:= "false") orelse (S =:= "no"))).

%% True for the mTLS "no certificate" Certificate: empty context and empty certificate_list.
% -spec tls_empty_cert_msg(string()) -> boolean().
tls_empty_cert_msg(Msg) ->
    ((al_len(Msg) =:= 8) andalso (al_at(Msg, 4) =:= 0) andalso (u24_be_at(Msg, 5) =:= 0)).

%% Most certificates (leaf plus intermediates) an unauthenticated mTLS client may present; this bounds
%% path-building work done before any client signature is checked.
% -spec tls_max_client_chain() -> integer().
tls_max_client_chain() ->
    5.

%% Most certificates any peer chain (server or client) may carry before it is rejected unparsed, so a
%% chain of colliding CA candidates cannot drive path building at all.
% -spec tls_max_peer_chain() -> integer().
tls_max_peer_chain() ->
    16.

%% Validate one NewSessionTicket's vectors. This profile intentionally discards tickets.
% -spec tls_ticket_ok(string()) -> boolean().
tls_ticket_ok(Msg) ->
    N = al_len(Msg),
    case (N >= 17) of
        true ->
            begin
                Ticket = al_wrap((13 + al_at(Msg, 12))),
                case (al_wrap((Ticket + 2)) =< N) of
                    true ->
                        begin
                            Size = u16_be_at(Msg, Ticket),
                            ((Size > 0) andalso (not al_null(tls_ext_at(Msg, al_wrap((al_wrap((Ticket + 2)) + Size))))))
                        end;
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Split one post-handshake record into complete messages, holding at most one partial message as
%% fragments joined once, so reassembly stays linear. Only NewSessionTicket (clients) and 5-byte
%% KeyUpdate types are accepted, checked as soon as the 4-byte header is known.
% -spec tls_ph_split(string(), integer(), list(string()), integer(), integer(), list(string()), boolean()) -> tlsposths() | nil.
tls_ph_split(Body, Off, Pend, Have, Want, Msgs, Client) ->
    N = al_len(Body),
    case (Off =:= N) of
        true -> al_vec([lists:reverse(Msgs), Pend, Have, Want]);
        false -> case (Want < 0) of
            true -> Take = case (al_wrap((N - Off)) < al_wrap((4 - Have))) of
                true -> al_wrap((N - Off));
                false -> al_wrap((4 - Have))
            end,
            Hdr = (bytes_concat(lists:reverse(Pend)) ++ al_sub(Body, Off, al_wrap((Off + Take)))),
            case (al_len(Hdr) < 4) of
                true -> al_vec([lists:reverse(Msgs), [Hdr], al_len(Hdr), -1]);
                false ->
                    Typ = al_at(Hdr, 0),
                    Total = al_wrap((4 + u24_be_at(Hdr, 1))),
                    case (((Typ =:= 4) andalso al_truthy(Client) andalso (Total =< 131850)) orelse
                        ((Typ =:= 24) andalso (Total =:= 5))) of
                        true -> tls_ph_split(Body, al_wrap((Off + Take)), [Hdr], 4, Total, Msgs, Client);
                        false -> nil
                    end
            end;
            false -> Take_1 = case (al_wrap((N - Off)) < al_wrap((Want - Have))) of
                true -> al_wrap((N - Off));
                false -> al_wrap((Want - Have))
            end,
            Pend_1 = al_cons(al_sub(Body, Off, al_wrap((Off + Take_1))), Pend),
            Have_1 = al_wrap((Have + Take_1)),
            case (Have_1 < Want) of
                true -> al_vec([lists:reverse(Msgs), Pend_1, Have_1, Want]);
                false ->
                    tls_ph_split(
                        Body,
                        al_wrap((Off + Take_1)),
                        nil,
                        0,
                        -1,
                        al_cons(bytes_concat(lists:reverse(Pend_1)), Msgs),
                        Client
                    )
            end
        end
    end.

%% Bytes allowed before the blank line ending an HTTP header block (the lib/acr_http.aln default).
% local
% -spec https_max_header() -> integer().
https_max_header() ->
    65536.

%% Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
%% still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
%% silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
% !caps: (!io !actors)
% -spec acr_https_accept_loop(integer(), pid()) -> boolean().
acr_https_accept_loop(Lfd, Reaper) ->
    Fd = acr_tcp_accept(Lfd, -1),
    case (not (Fd =:= nil orelse Fd =:= [])) of
        true -> (Reaper ! [accept | [Fd]]),
        acr_https_accept_loop(Lfd, Reaper);
        false -> case al_null(acr_tcp_read(Lfd, 0, 0)) of
            true -> (Reaper ! stop),
            true;
            false -> receive
            after 20 ->
                nil
            end,
            acr_https_accept_loop(Lfd, Reaper)
        end
    end.

make_httpacc(Chunks, Total, Tail, BodyStart, Want) -> #httpacc{chunks = Chunks, total = Total, tail = Tail, body_start = BodyStart, want = Want}.
httpacc_p(X) -> is_record(X, httpacc).
httpacc_chunks(#httpacc{chunks = Val}) -> Val.
httpacc_with_chunks(Rec, Val) -> Rec#httpacc{chunks = Val}.
httpacc_total(#httpacc{total = Val}) -> Val.
httpacc_with_total(Rec, Val) -> Rec#httpacc{total = Val}.
httpacc_tail(#httpacc{tail = Val}) -> Val.
httpacc_with_tail(Rec, Val) -> Rec#httpacc{tail = Val}.
httpacc_body_start(#httpacc{body_start = Val}) -> Val.
httpacc_with_body_start(Rec, Val) -> Rec#httpacc{body_start = Val}.
httpacc_want(#httpacc{want = Val}) -> Val.
httpacc_with_want(Rec, Val) -> Rec#httpacc{want = Val}.

%% An empty reader.
% -spec http_acc_new() -> httpacc().
http_acc_new() ->
    make_httpacc(nil, 0, "", -1, -1).

%% Offset just past the first CRLFCRLF that ends in data appended at stream offset base, or -1.
%% Only the three bytes before data need rescanning, so every byte is searched a bounded number of times.
% local
% -spec http_acc_find_end(string(), string(), integer()) -> integer().
http_acc_find_end(Tail, Data, Base) ->
    J = string_find(
        (Tail ++ al_sub(Data, 0, case (al_len(Data) < 3) of
            true -> al_len(Data);
            false -> 3
        end)),
        "\r\n\r\n",
        0
    ),
    case (J >= 0) of
        true -> al_wrap((al_wrap((Base - al_len(Tail))) + al_wrap((J + 4))));
        false ->
            K = string_find(Data, "\r\n\r\n", 0),
            case (K < 0) of
                true -> -1;
                false -> al_wrap((Base + al_wrap((K + 4))))
            end
    end.

%% The last three stream bytes after appending data.
% local
% -spec http_acc_tail(string(), string()) -> string().
http_acc_tail(Tail, Data) ->
    case (al_len(Data) >= 3) of
        true -> al_sub(Data, al_wrap((al_len(Data) - 3)), al_len(Data));
        false ->
            J = (Tail ++ Data),
            al_sub(J, case (al_len(J) > 3) of
    true -> al_wrap((al_len(J) - 3));
    false -> 0
end, al_len(J))
    end.

%% Join the received chunks once.
% -spec http_acc_bytes(httpacc()) -> string().
http_acc_bytes(A) ->
    bytes_concat(lists:reverse(httpacc_chunks(A))).

%% Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
%% An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
%% rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
%% Transfer-Encoding.
% -spec http_acc_push(httpacc(), string(), integer()) -> httpacc() | nil.
http_acc_push(A, Data, MaxLen) ->
    case (al_len(Data) =:= 0) of
        true -> A;
        false ->
            Base = httpacc_total(A),
            Total = al_wrap((Base + al_len(Data))),
            Chunks = al_cons(Data, httpacc_chunks(A)),
            case (Total > MaxLen) of
                true -> nil;
                false -> case (httpacc_body_start(A) >= 0) of
                    true -> make_httpacc(Chunks, Total, "", httpacc_body_start(A), httpacc_want(A));
                    false -> Bs = http_acc_find_end(httpacc_tail(A), Data, Base),
                    case (Bs < 0) of
                        true -> case (Total > https_max_header()) of
                            true -> nil;
                            false -> make_httpacc(Chunks, Total, http_acc_tail(httpacc_tail(A), Data), -1, -1)
                        end;
                        false -> case (Bs > https_max_header()) of
                            true -> nil;
                            false -> Buf = bytes_concat(lists:reverse(Chunks)),
                            Cl = parse_http_content_length(Buf, 0, Bs, -2),
                            case (Cl =:= -1) of
                                true -> nil;
                                false -> case (Cl =:= -2) of
                                    true -> make_httpacc([Buf], Total, "", Bs, -2);
                                    false -> case (al_wrap((Bs + Cl)) > MaxLen) of
                                        true -> nil;
                                        false -> make_httpacc([Buf], Total, "", Bs, al_wrap((Bs + Cl)))
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Narrow a legacy handler response map into TlsHttpResp, failing closed via :status -1 on wrong field types.
% local
% -spec to_tls_resp(#{atom() => R}) -> tlshttpresp().
to_tls_resp(M) ->
    StOk = case (not maps:is_key(':status', M)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                S = maps:get(':status', M, nil),
                ((is_number(S) andalso (not is_float(S))) orelse is_list(S))
            end
    end,
    BOk = ((not maps:is_key(':body', M)) orelse is_list(maps:get(':body', M, nil))),
    CtOk = ((not maps:is_key(':content-type', M)) orelse is_list(maps:get(':content-type', M, nil))),
    case (not (al_truthy(StOk) andalso al_truthy(BOk) andalso al_truthy(CtOk))) of
        true -> #{':status' => -1};
        false ->
            R0 = case maps:is_key(':status', M) of
                true ->
                    S_1 = maps:get(':status', M, nil),
                    case is_list(S_1) of
                        true -> #{':status' => S_1};
                        false -> case (is_number(S_1) andalso (not is_float(S_1)) andalso (S_1 >= 100) andalso (S_1 =< 999)) of
                            true -> #{':status' => al_int(S_1)};
                            false -> #{':status' => -1}
                        end
                    end;
                false -> #{':status' => 200}
            end,
            R1 = case maps:is_key(':body', M) of
                true ->
                    B = maps:get(':body', M, nil),
                    case is_list(B) of
                        true -> al_put(R0, ':body', B);
                        false -> R0
                    end;
                false -> R0
            end,
            R2 = case maps:is_key(':content-type', M) of
                true ->
                    C = maps:get(':content-type', M, nil),
                    case is_list(C) of
                        true -> al_put(R1, ':content-type', C);
                        false -> R1
                    end;
                false -> R1
            end,
            R2
    end.

%% Dispatch a simple HTTP/1.1 request as a structural record; headers are not exposed by this profile.
% !caps: !e
% -spec call_http_handler(fun((tlshttpreq()) -> #{atom() => R}), string()) -> tlshttpresp().
call_http_handler(Handler, Data) ->
    Nl = string_find(Data, "\r\n", 0),
    Line = case (Nl < 0) of
        true -> "";
        false -> al_sub(Data, 0, Nl)
    end,
    Sp1 = bytes_find_byte(Line, 0, 32),
    Sp2 = case (Sp1 < 0) of
        true -> -1;
        false -> bytes_find_byte(Line, al_wrap((Sp1 + 1)), 32)
    end,
    Method = case (Sp1 < 0) of
        true -> "";
        false -> al_sub(Line, 0, Sp1)
    end,
    Fpath = case (Sp2 < 0) of
        true -> "";
        false -> al_sub(Line, al_wrap((Sp1 + 1)), Sp2)
    end,
    Qpos = bytes_find_byte(Fpath, 0, 63),
    Path = case (Qpos < 0) of
        true -> Fpath;
        false -> al_sub(Fpath, 0, Qpos)
    end,
    Query = case (Qpos < 0) of
        true -> "";
        false -> al_sub(Fpath, al_wrap((Qpos + 1)), al_len(Fpath))
    end,
    Start = find_http_body_start(Data, 0),
    Body = case (Start < 0) of
        true -> "";
        false -> al_sub(Data, Start, al_len(Data))
    end,
    to_tls_resp(Handler(#{':method' => Method, ':path' => Path, ':query' => Query, ':body' => Body})).

%% Accept a header field value only if it is field-vchar, SP or HTAB throughout (RFC 9110 5.5): no CR or LF.
% local
% -spec http_value_ok(string(), integer()) -> boolean().
http_value_ok(S, I) ->
    case (I >= al_len(S)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                C = al_at(S, I),
                case ((C =:= 9) orelse ((C >= 32) andalso (not (C =:= 127)))) of
                    true ->
                        http_value_ok(S, al_wrap((I + 1)));
                    false -> nil
                end
            end
    end.

%% True when s[i..) is all ASCII digits.
% local
% -spec http_digits_ok(string(), integer()) -> boolean().
http_digits_ok(S, I) ->
    case (I >= al_len(S)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_at(S, I) >= 48) of
                true ->
                    case (al_at(S, I) =< 57) of true -> http_digits_ok(S, al_wrap((I + 1))); false -> nil end;
                false -> nil
            end
    end.

%% Standard reason phrases for common codes; other valid codes get a neutral phrase.
% local
% -spec http_reason(integer()) -> string().
http_reason(Code) ->
    case (Code =:= 200) of
        true -> "OK";
        false -> case (Code =:= 201) of
            true -> "Created";
            false -> case (Code =:= 204) of
                true -> "No Content";
                false -> case (Code =:= 301) of
                    true -> "Moved Permanently";
                    false -> case (Code =:= 302) of
                        true -> "Found";
                        false -> case (Code =:= 304) of
                            true -> "Not Modified";
                            false -> case (Code =:= 400) of
                                true -> "Bad Request";
                                false -> case (Code =:= 401) of
                                    true -> "Unauthorized";
                                    false -> case (Code =:= 403) of
                                        true -> "Forbidden";
                                        false -> case (Code =:= 404) of
                                            true -> "Not Found";
                                            false -> case (Code =:= 405) of
                                                true -> "Method Not Allowed";
                                                false -> case (Code =:= 413) of
                                                    true -> "Content Too Large";
                                                    false -> case (Code =:= 500) of
                                                        true -> "Internal Server Error";
                                                        false -> case (Code =:= 503) of
                                                            true -> "Service Unavailable";
                                                            false -> "Status"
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

%% Serialize a validated status line, Content-Type, exact Content-Length and body.
% local
% -spec http_resp_wire(integer(), string(), string()) -> string().
http_resp_wire(Code, Ct, Body) ->
    ("HTTP/1.1 " ++ al_str(Code) ++ " " ++ http_reason(Code) ++ "\r\n" ++ "Content-Type: " ++ Ct ++ "\r\n" ++ "Content-Length: " ++ al_str(al_len(Body)) ++ "\r\n" ++ "Connection: close\r\n\r\n" ++ Body).

%% Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string) or a Content-Type
%% that is not one header field value becomes a 500, so handler output that echoes request data can never
%% split the response or inject headers.
% -spec build_http_resp(tlshttpresp()) -> string().
build_http_resp(Resp) ->
    Status = case maps:is_key(':status', Resp) of
        true -> maps:get(':status', Resp, nil);
        false -> 200
    end,
    Body = case maps:is_key(':body', Resp) of
        true -> maps:get(':body', Resp, nil);
        false -> ""
    end,
    Ct = case maps:is_key(':content-type', Resp) of
        true -> maps:get(':content-type', Resp, nil);
        false -> "text/plain"
    end,
    Code = case (is_number(Status) andalso (Status >= 100) andalso (Status =< 999)) of
        true -> Status;
        false -> case (is_list(Status) andalso
            (al_len(Status) =:= 3) andalso
            al_truthy(http_digits_ok(Status, 0)) andalso
            (not (al_at(Status, 0) =:= 48))) of
            true -> decimal_at(Status, 0, 0);
            false -> -1
        end
    end,
    case ((Code > 0) andalso (al_len(Ct) > 0) andalso al_truthy(http_value_ok(Ct, 0))) of
        true -> http_resp_wire(Code, Ct, Body);
        false -> http_resp_wire(500, "text/plain", "Internal Server Error")
    end.

%% Find the offset after the HTTP header terminator, or -1 when incomplete.
% -spec find_http_body_start(string(), integer()) -> integer().
find_http_body_start(Resp, I) ->
    End = string_find(Resp, "\r\n\r\n", I),
    case (End < 0) of
        true -> -1;
        false -> al_wrap((End + 4))
    end.

%% Accept only trailing spaces/tabs after the decimal header value.
% local
% -spec http_ows_only(string(), integer(), integer()) -> boolean().
http_ows_only(S, I, End) ->
    case (I =:= End) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                C = al_at(S, I),
                case ((C =:= 32) orelse (C =:= 9)) of
                    true ->
                        http_ows_only(S, al_wrap((I + 1)), End);
                    false -> nil
                end
            end
    end.

%% Parse a bounded decimal Content-Length with optional whitespace on either side.
% local
% -spec parse_cl_digits(string(), integer(), integer(), integer(), boolean()) -> integer().
parse_cl_digits(S, I, End, Acc, Seen) ->
    case (I >= End) of
        true ->
            case al_truthy(Seen) of
                true -> Acc;
                false -> -1
            end;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> case (Acc > 419430) of
                    true -> -1;
                    false ->
                        V = al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))),
                        case (V > 4194304) of
                            true -> -1;
                            false -> parse_cl_digits(S, al_wrap((I + 1)), End, V, true)
                        end
                end;
                false -> case ((C =:= 32) orelse (C =:= 9)) of
                    true -> case al_truthy(Seen) of
                        true ->
                            case al_truthy(http_ows_only(S, al_wrap((I + 1)), End)) of
                                true -> Acc;
                                false -> -1
                            end;
                        false -> parse_cl_digits(S, al_wrap((I + 1)), End, Acc, nil)
                    end;
                    false -> -1
                end
            end
    end.

%% Case-insensitive prefix check for "content-length:" at s[i..end).
% local
% -spec is_cl_header_at(string(), integer(), integer(), string(), integer()) -> boolean().
is_cl_header_at(S, I, End, Pat, J) ->
    case (J >= al_len(Pat)) of
        true -> true;
        false -> case (al_wrap((I + J)) >= End) of
            true -> nil;
            false -> C = al_at(S, al_wrap((I + J))),
            Lc = case ((C >= 65) andalso (C =< 90)) of
                true -> al_wrap((C + 32));
                false -> C
            end,
            case (Lc =:= al_at(Pat, J)) of
                true -> is_cl_header_at(S, I, End, Pat, al_wrap((J + 1)));
                false -> nil
            end
        end
    end.

%% Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
%% Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
% -spec parse_http_content_length(string(), integer(), integer(), integer()) -> integer().
parse_http_content_length(Hdrs, I, End, Found) ->
    case (I >= End) of
        true -> Found;
        false ->
            Nl0 = bytes_find_byte(Hdrs, I, 10),
            NextI = case ((Nl0 < 0) orelse (Nl0 >= End)) of
                true -> End;
                false -> al_wrap((Nl0 + 1))
            end,
            case al_truthy(is_cl_header_at(Hdrs, I, End, "transfer-encoding:", 0)) of
                true -> -1;
                false -> case al_truthy(is_cl_header_at(Hdrs, I, End, "content-length:", 0)) of
                    true -> case (not (Found =:= -2)) of
                        true -> -1;
                        false ->
                            V = case ((Nl0 < al_wrap((I + 16))) orelse (not (al_at(Hdrs, al_wrap((Nl0 - 1))) =:= 13))) of
                                true -> -1;
                                false -> parse_cl_digits(Hdrs, al_wrap((I + 15)), al_wrap((Nl0 - 1)), 0, nil)
                            end,
                            case (V < 0) of
                                true -> -1;
                                false -> parse_http_content_length(Hdrs, NextI, End, V)
                            end
                    end;
                    false -> parse_http_content_length(Hdrs, NextI, End, Found)
                end
            end
    end.

%% Return t if every byte of s[i..n) is printable non-whitespace ASCII (safe for HTTP request line/Host).
% local
% -spec https_wire_atom_loop(string(), integer(), integer()) -> boolean().
https_wire_atom_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            B = al_at(S, I),
            ((B =< 32) orelse (B =:= 127))
        end) of
            true -> nil;
            false -> https_wire_atom_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Validate that s is non-empty and free of spaces, CR, LF, NUL, and control bytes.
% -spec https_wire_atom_p(string()) -> boolean().
https_wire_atom_p(S) ->
    case (al_len(S) > 0) of true -> https_wire_atom_loop(S, 0, al_len(S)); false -> nil end.

%% A header terminator split across byte-sized chunks is found once, Content-Length completes the request,
%% empty chunks change nothing, oversized or smuggling-shaped headers fail, and CR/LF never reaches a
%% request or response line.
% -spec https_self_check() -> boolean().
https_self_check() ->
    A1 = http_acc_push(http_acc_new(), "GET / HTTP/1.1\r\nContent-Length: 3\r", 4194304),
    A2 = case (A1 =:= nil orelse A1 =:= []) of
        true -> nil;
        false -> http_acc_push(A1, "\n\r", 4194304)
    end,
    A3 = case (A2 =:= nil orelse A2 =:= []) of
        true -> nil;
        false -> http_acc_push(A2, "\nab", 4194304)
    end,
    A4 = case (A3 =:= nil orelse A3 =:= []) of
        true -> nil;
        false -> http_acc_push(A3, "c", 4194304)
    end,
    A5 = case (A4 =:= nil orelse A4 =:= []) of
        true -> nil;
        false -> http_acc_push(A4, "", 4194304)
    end,
    BadCt = build_http_resp(#{':status' => "200", ':content-type' => "text/html\r\nSet-Cookie: a=b", ':body' => "x"}),
    Ok = build_http_resp(#{':status' => "404", ':body' => "none"}),
    case (not (A2 =:= nil orelse A2 =:= [])) of
        true ->
            case (httpacc_body_start(A2) < 0) of
                true ->
                    case (not (A3 =:= nil orelse A3 =:= [])) of
                        true ->
                            case (httpacc_body_start(A3) =:= 37) of
                                true ->
                                    case (httpacc_want(A3) =:= 40) of
                                        true ->
                                            case (httpacc_total(A3) =:= 39) of
                                                true ->
                                                    case (not (A4 =:= nil orelse A4 =:= [])) of
                                                        true ->
                                                            case (al_sub(http_acc_bytes(A4), 0, 40) =:= "GET / HTTP/1.1\r\nContent-Length: 3\r\n\r\nabc") of
                                                                true ->
                                                                    case (not (A5 =:= nil orelse A5 =:= [])) of
                                                                        true ->
                                                                            case (httpacc_total(A5) =:= 40) of
                                                                                true ->
                                                                                    case (al_len(httpacc_chunks(A5)) =:= al_len(httpacc_chunks(A4))) of
                                                                                        true ->
                                                                                            case al_null(http_acc_push(http_acc_new(), zero_bytes(65537), 4194304)) of
                                                                                                true ->
                                                                                                    case al_null(http_acc_push(
                                                                                                        http_acc_new(),
                                                                                                        "POST / HTTP/1.1\r\nContent-Length: 2305843009213693957\r\n\r\n",
                                                                                                        4194304
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_null(http_acc_push(http_acc_new(), "POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n", 4194304)) of
                                                                                                                true ->
                                                                                                                    case (string_find(BadCt, "HTTP/1.1 500 ", 0) =:= 0) of
                                                                                                                        true ->
                                                                                                                            case (string_find(BadCt, "Set-Cookie", 0) < 0) of
                                                                                                                                true ->
                                                                                                                                    case (string_find(Ok, "HTTP/1.1 404 Not Found\r\n", 0) =:= 0) of
                                                                                                                                        true ->
                                                                                                                                            case (string_find(build_http_resp(#{':status' => "2x0", ':body' => ""}), "HTTP/1.1 500 ", 0) =:= 0) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(https_wire_atom_p("/ok?x=1")) of
                                                                                                                                                        true ->
                                                                                                                                                            ((not al_truthy(https_wire_atom_p("/a\r\nX: y"))) andalso
                                                                                                                                                                (not al_truthy(https_wire_atom_p("GE T"))));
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

%% Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110.
% -spec https_host_header(string()) -> string().
https_host_header(Sni) ->
    case ((bytes_find_byte(Sni, 0, 58) >= 0) andalso
        (not ((al_len(Sni) >= 2) andalso
            (al_at(Sni, 0) =:= 91) andalso
            (al_at(Sni, al_wrap((al_len(Sni) - 1))) =:= 93)))) of
        true -> ("[" ++ Sni ++ "]");
        false -> Sni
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

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

