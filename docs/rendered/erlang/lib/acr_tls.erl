% [Alien pure view (erlang) | 430 fns, 12 structs | 63 effectful]
% effects: spawn=3
-module(acr_tls).
-export([acr_tls_hostname_match/4, acr_tls_parse_pem/1, acr_tls_load_system_ca/0, x25519_scalarmult/2, x25519_base/1, chacha20_block/3, chacha20_encrypt/4, poly1305_mac/2, aead_encrypt/4, aead_decrypt/4, aes128_gcm_encrypt/4, aes128_gcm_decrypt/4, hkdf_extract/2, hkdf_expand/3, hkdf_expand_label/4, derive_secret/3, sha512/1, ed25519_sign/2, ed25519_verify/3, ecdsa_p256_verify/3, ecdsa_p256_public_key/1, ecdsa_p256_sign/2, acr_tls_parse_ec_key/1, rsa_pss_sha256_verify/4, rsa_pkcs1_sha256_verify/4, acr_tls_self_signed_cert/0, acr_tls_self_check/0, acr_tls_connect_pinned/4, acr_tls_connect/3, acr_tls_connect_ca/4, acr_tls_connect_opts/4, acr_tls_cert_pubkey/1, acr_tls_accept/4, acr_tls_accept_opts/4, acr_tls_server_cfg_opts/3, acr_tls_accept_fd_opts/3, acr_tls_accept_fd/4, acr_tls_write/2, acr_tls_key_update/2, acr_tls_read/2, acr_tls_close/1, acr_tls_cipher/1, acr_tls_alpn/1, acr_tls_update_owed/1, acr_tls_peer_cert/1, acr_https_start/4, acr_https_port/1, acr_https_stop/1, acr_https_get/3, acr_https_get_pinned/4, acr_https_get_ca/4, acr_https_request/6, acr_https_request_pinned/7, acr_https_request_ca/8]).
-export_type([field/0, tlsrecord/0, tlshello/0, tlsposths/0, tlshttpsreapermsg/0]).

%% Represent an unsigned 64-bit word as two independent fixnum lanes.
-record(word64, {hi, lo}).

%% Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
%% it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
-record(p256point, {x, y, z}).

%% Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite (4865 or
%% 4867), the ALPN protocol ("" for none) and the authenticated peer leaf DER ("" when none was sent).
-record(tlsmeta, {update_owed, cipher, alpn, peer_cert}).

%% Opaque application traffic state; use only the latest returned state for each socket. It keeps
%% both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
%% interface: lib/acr_http.aln and tests match all 11 positions to read fd.
-record(tlsconnection, {fd, client, c_key, c_iv, s_key, s_iv, c_seq, s_seq, c_secret, s_secret, meta}).

%% Client handshake profile: SNI, optional Ed25519 pin, CA bundle and whether it is enforced, offered
%% suites in preference order, offered ALPN protocols, and the optional mTLS chain and signing key.
-record(tlsclientcfg, {sni, pin, ca_pem, require_ca, ciphers, alpn, cert_chain, key, key_kind}).

%% Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
%% server preference order, client trust anchors (non-empty requests a client certificate), whether a
%% client certificate is mandatory, and an optional single permitted suite (0 accepts the client's order).
-record(tlsservercfg, {chain, key, key_kind, alpn, client_roots, require_client, cipher_pref}).

%% Public-key material decoded from SubjectPublicKeyInfo.
-record(x509publickey, {kind, key, exponent}).

%% Parsed extension state accumulated while walking an Extensions sequence.
-record(x509extensions, {san_dns_names, san_ip_names, san_present, is_ca, path_len, key_usage_present, key_cert_sign, digital_signature, eku_server_auth, eku_client_auth}).

%% Parsed certificate fields required by path and endpoint validation.
-record(x509certificate, {der, tbs, sig_alg, signature, issuer, subject, not_before, not_after, common_name, san_dns_names, san_ip_names, san_present, is_ca, path_len, key_usage_present, key_cert_sign, digital_signature, eku_server_auth, public_key, eku_client_auth}).

%% Outcome of one path search: ok when a trusted path was found, budget the signature-verification
%% allowance left, so an exhaustive search can never cost more checks than it started with.
-record(x509pathres, {ok, budget}).

%% Incremental HTTP message reader: reversed chunks, byte count, last three bytes, header end (-1 until
%% seen) and message length (-1 unknown, -2 without Content-Length, else header end plus Content-Length).
-record(httpacc, {chunks, total, tail, body_start, want}).

%% Fifteen radix-2^17 limbs span exactly 255 bits. 2^255 folds to 19 modulo p.
-type field() :: list(integer()).

%% Record tuple preserves the exact transmitted header for AEAD additional data.
-type tlsrecord() :: {integer(), string(), string()}.

%% Parsed ClientHello: X25519 share ("" asks for a retry), legacy session ID, supported offered suites in
%% client order, offered ALPN protocols, and the raw signature_algorithms extension.
-type tlshello() :: {string(), string(), list(integer()), list(string()), string()}.

%% One reassembled handshake message, unconsumed data, and the next record sequence number.
%% -type tlshandshake() :: {string(), string(), word64()}.

%% Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1.
-type tlsposths() :: {list(string()), list(string()), integer(), integer()}.

%% Empty mailbox marker for an HTTPS worker actor monitored by https-reaper.
%% -type httpsworkermsg() :: {httpsworkerunused}.

%% Reaper commands for the legacy HTTPS accept loop: 'stop, (list 'accept fd), or (list 'closed worker-pid).
-type tlshttpsreapermsg() :: atom() | list(atom() | integer() | pid()).

% module acr_tls

%% Accumulate differences in four lanes where possible; the trip count depends only on length.
% local
% -spec bytes_ct_eq_loop(string(), string(), integer(), integer(), integer()) -> boolean().
bytes_ct_eq_loop(A, B, I, N, Diff) ->
    case (I >= N) of
        true -> (Diff =:= 0);
        false -> case (al_wrap((I + 4)) =< N) of
            true -> bytes_ct_eq_loop(A, B, al_wrap((I + 4)), N, (Diff bor (bytes_u32_at(A, I) bxor bytes_u32_at(B, I))));
            false -> bytes_ct_eq_loop(A, B, al_wrap((I + 1)), N, (Diff bor (al_at(A, I) bxor al_at(B, I))))
        end
    end.

%% Constant-time byte-string equality comparison for MAC/Finished verification.
% local
% -spec bytes_ct_eq(string(), string()) -> boolean().
bytes_ct_eq(A, B) ->
    Na = al_len(A),
    Nb = al_len(B),
    case (not (Na =:= Nb)) of
        true -> nil;
        false -> bytes_ct_eq_loop(A, B, 0, Na, 0)
    end.

%% Format a decimal length or HTTP status on the wire.
% local
% -spec number_to_string(integer()) -> string().
number_to_string(N) ->
    al_str(N).

%% Lowercase one ASCII byte while leaving nonletters unchanged.
% local
% -spec ascii_lower_byte(integer()) -> integer().
ascii_lower_byte(C) ->
    case ((C >= 65) andalso (C =< 90)) of
        true -> al_wrap((C + 32));
        false -> C
    end.

%% Compare ASCII DNS names case-insensitively without allocating normalized copies.
% local
% -spec dns_equal_loop(string(), string(), integer()) -> boolean().
dns_equal_loop(A, B, I) ->
    case (I =:= al_len(A)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (ascii_lower_byte(al_at(A, I)) =:= ascii_lower_byte(al_at(B, I))) of
                true ->
                    dns_equal_loop(A, B, al_wrap((I + 1)));
                false -> nil
            end
    end.

%% Compare complete ASCII DNS names case-insensitively and reject embedded NUL bytes.
% local
% -spec dns_equal(string(), string()) -> boolean().
dns_equal(A, B) ->
    case (al_len(A) =:= al_len(B)) of
        true ->
            case (bytes_find_byte(A, 0, 0) < 0) of
                true ->
                    case (bytes_find_byte(B, 0, 0) < 0) of true -> dns_equal_loop(A, B, 0); false -> nil end;
                false -> nil
            end;
        false -> nil
    end.

%% Parse one canonical IPv4 decimal octet (0..255, no leading zeros) at s[off..end).
% local
% -spec parse_ipv4_octet(string(), integer(), integer(), integer(), integer()) -> {integer(), integer()} | nil.
parse_ipv4_octet(S, Off, End, Val, Digits) ->
    case (Off >= End) of
        true ->
            case (Digits > 0) of
                true -> al_cons(Val, Off);
                false -> nil
            end;
        false ->
            C = al_at(S, Off),
            case (C =:= 46) of
                true -> case (Digits > 0) of
                    true -> al_cons(Val, Off);
                    false -> nil
                end;
                false -> case ((C >= 48) andalso (C =< 57)) of
                    true -> case ((Digits >= 3) orelse ((Digits > 0) andalso (Val =:= 0))) of
                        true -> nil;
                        false ->
                            Next = al_wrap((al_wrap((Val * 10)) + al_wrap((C - 48)))),
                            case (Next > 255) of
                                true -> nil;
                                false -> parse_ipv4_octet(S, al_wrap((Off + 1)), End, Next, al_wrap((Digits + 1)))
                            end
                    end;
                    false -> nil
                end
            end
    end.

%% Parse dotted-quad IPv4 literal into its 4-byte binary representation, or nil if not IPv4.
% local
% -spec parse_ipv4_bytes(string()) -> string() | nil.
parse_ipv4_bytes(S) ->
    N = al_len(S),
    O1 = parse_ipv4_octet(S, 0, N, 0, 0),
    case ((O1 =:= nil orelse O1 =:= []) orelse
        (al_cdr(O1) >= N) orelse
        (not (al_at(S, al_cdr(O1)) =:= 46))) of
        true -> nil;
        false ->
            O2 = parse_ipv4_octet(S, al_wrap((al_cdr(O1) + 1)), N, 0, 0),
            case ((O2 =:= nil orelse O2 =:= []) orelse
                (al_cdr(O2) >= N) orelse
                (not (al_at(S, al_cdr(O2)) =:= 46))) of
                true -> nil;
                false ->
                    O3 = parse_ipv4_octet(S, al_wrap((al_cdr(O2) + 1)), N, 0, 0),
                    case ((O3 =:= nil orelse O3 =:= []) orelse
                        (al_cdr(O3) >= N) orelse
                        (not (al_at(S, al_cdr(O3)) =:= 46))) of
                        true -> nil;
                        false ->
                            O4 = parse_ipv4_octet(S, al_wrap((al_cdr(O3) + 1)), N, 0, 0),
                            case ((O4 =:= nil orelse O4 =:= []) orelse (not (al_cdr(O4) =:= N))) of
                                true -> nil;
                                false -> (bytes_byte(al_car(O1)) ++ bytes_byte(al_car(O2)) ++ bytes_byte(al_car(O3)) ++ bytes_byte(al_car(O4)))
                            end
                    end
            end
    end.

%% Decode one ASCII hexadecimal digit to 0..15, or -1 on invalid input.
% local
% -spec ipv6_hex_nibble(integer()) -> integer().
ipv6_hex_nibble(C) ->
    case ((C >= 48) andalso (C =< 57)) of
        true -> al_wrap((C - 48));
        false -> case ((C >= 65) andalso (C =< 70)) of
            true -> al_wrap((C - 55));
            false -> case ((C >= 97) andalso (C =< 102)) of
                true -> al_wrap((C - 87));
                false -> -1
            end
        end
    end.

%% Format one nibble 0..15 as a lowercase ASCII hex byte.
% local
% -spec ipv6_nibble_char(integer()) -> string().
ipv6_nibble_char(N) ->
    bytes_byte(
        case (N < 10) of
            true -> al_wrap((48 + N));
            false -> al_wrap((87 + N))
        end
    ).

%% Format a 16-byte binary IPv6 address as eight colon-separated 4-hex-digit groups.
% local
% -spec format_ipv6_hex(string(), integer(), list(string())) -> string().
format_ipv6_hex(Raw, I, Acc) ->
    case (I >= 16) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Hi = al_at(Raw, I),
            Lo = al_at(Raw, al_wrap((I + 1))),
            Grp = (ipv6_nibble_char((Hi bsr 4)) ++ ipv6_nibble_char((Hi band 15)) ++ ipv6_nibble_char((Lo bsr 4)) ++ ipv6_nibble_char((Lo band 15))),
            Acc2 = case (I =:= 0) of
                true -> al_cons(Grp, Acc);
                false -> [Grp | al_cons(":", Acc)]
            end,
            format_ipv6_hex(Raw, al_wrap((I + 2)), Acc2)
    end.

%% Parse one 1..4 hex-digit IPv6 group at s[off..end), returning (cons val next-off) or nil.
% local
% -spec parse_ipv6_group(string(), integer(), integer(), integer(), integer()) -> {integer(), integer()} | nil.
parse_ipv6_group(S, Off, End, Val, Digits) ->
    case (Off >= End) of
        true ->
            case (Digits > 0) of
                true -> al_cons(Val, Off);
                false -> nil
            end;
        false ->
            C = al_at(S, Off),
            case (C =:= 58) of
                true ->
                    case (Digits > 0) of
                        true -> al_cons(Val, Off);
                        false -> nil
                    end;
                false ->
                    D = ipv6_hex_nibble(C),
                    case ((D < 0) orelse (Digits >= 4)) of
                        true -> nil;
                        false -> parse_ipv6_group(S, al_wrap((Off + 1)), End, (al_wrap((Val bsl 4)) bor D), al_wrap((Digits + 1)))
                    end
            end
    end.

%% Parse colon-separated 16-bit IPv6 groups in non-empty slice s[off..end), returning nil on syntax error.
% local
% -spec parse_ipv6_groups(string(), integer(), integer(), list(integer())) -> list(integer()) | nil.
parse_ipv6_groups(S, Off, End, Acc) ->
    G = parse_ipv6_group(S, Off, End, 0, 0),
    case (G =:= nil orelse G =:= []) of
        true -> nil;
        false ->
            Next = al_cdr(G),
            Acc2 = al_cons(al_car(G), Acc),
            case (Next =:= End) of
                true -> lists:reverse(Acc2);
                false -> case ((al_at(S, Next) =:= 58) andalso (al_wrap((Next + 1)) < End)) of
                    true -> parse_ipv6_groups(S, al_wrap((Next + 1)), End, Acc2);
                    false -> nil
                end
            end
    end.

%% Prepend count zero 16-bit groups onto acc.
% local
% -spec prepend_zeros(integer(), list(integer())) -> list(integer()).
prepend_zeros(Count, Acc) ->
    case (Count =< 0) of
        true -> Acc;
        false -> prepend_zeros(al_wrap((Count - 1)), al_cons(0, Acc))
    end.

%% Serialize a list of 16-bit big-endian IPv6 groups into a binary string.
% local
% -spec encode_ipv6_groups(list(integer()), list(string())) -> string().
encode_ipv6_groups(Gs, Acc) ->
    case (Gs =:= nil orelse Gs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> encode_ipv6_groups(al_cdr(Gs), al_cons(bytes_u16_be(al_car(Gs)), Acc))
    end.

%% Format a 16-bit value as four lowercase hex digits (one IPv6 group).
% local
% -spec ipv6_hex16(integer()) -> string().
ipv6_hex16(V) ->
    (ipv6_nibble_char(((V bsr 12) band 15)) ++ ipv6_nibble_char(((V bsr 8) band 15)) ++ ipv6_nibble_char(((V bsr 4) band 15)) ++ ipv6_nibble_char((V band 15))).

%% Index of the last ":" in s at or before byte i, or -1.
% local
% -spec ipv6_last_colon(string(), integer()) -> integer().
ipv6_last_colon(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 58) of
            true -> I;
            false -> ipv6_last_colon(S, al_wrap((I - 1)))
        end
    end.

%% Rewrite the RFC 4291 section 2.2 trailing dotted quad (x:x:x:x:x:x:d.d.d.d, e.g. ::ffff:127.0.0.1) as its two
%% 16-bit groups. Returns s unchanged when it has no dot, and "" (never a valid literal) when the text after the
%% last colon is not a canonical IPv4 literal.
% local
% -spec ipv6_expand_dotted_tail(string()) -> string().
ipv6_expand_dotted_tail(S) ->
    case (bytes_find_byte(S, 0, 46) < 0) of
        true -> S;
        false ->
            C = ipv6_last_colon(S, al_wrap((al_len(S) - 1))),
            V4 = case (C < 0) of
                true -> nil;
                false -> parse_ipv4_bytes(al_sub(S, al_wrap((C + 1)), al_len(S)))
            end,
            case (V4 =:= nil orelse V4 =:= []) of
                true -> "";
                false -> (al_sub(S, 0, al_wrap((C + 1))) ++ ipv6_hex16((al_wrap((al_at(V4, 0) bsl 8)) bor al_at(V4, 1))) ++ ":" ++ ipv6_hex16((al_wrap((al_at(V4, 2) bsl 8)) bor al_at(V4, 3))))
            end
    end.

%% Parse an RFC 4291 IPv6 literal (supporting :: compression, a trailing dotted-quad IPv4 part and optional
%% brackets) to 16 bytes, or nil.
% local
% -spec parse_ipv6_bytes(string()) -> string() | nil.
parse_ipv6_bytes(S0) ->
    N0 = al_len(S0),
    S = ipv6_expand_dotted_tail(
        case ((N0 >= 2) andalso (al_at(S0, 0) =:= 91) andalso (al_at(S0, al_wrap((N0 - 1))) =:= 93)) of
            true -> al_sub(S0, 1, al_wrap((N0 - 1)));
            false -> S0
        end
    ),
    N = al_len(S),
    Dpos = string_find(S, "::", 0),
    case (Dpos < 0) of
        true -> Gs = case (N =:= 0) of
            true -> nil;
            false -> parse_ipv6_groups(S, 0, N, nil)
        end,
        case ((Gs =:= nil orelse Gs =:= []) orelse (not (al_len(Gs) =:= 8))) of
            true -> nil;
            false -> encode_ipv6_groups(Gs, nil)
        end;
        false -> case (string_find(S, "::", al_wrap((Dpos + 2))) >= 0) of
            true -> nil;
            false -> Rstart = al_wrap((Dpos + 2)),
            LeftOk = (Dpos =:= 0),
            RightOk = (Rstart =:= N),
            Left = case al_truthy(LeftOk) of
                true -> nil;
                false -> parse_ipv6_groups(S, 0, Dpos, nil)
            end,
            Right = case al_truthy(RightOk) of
                true -> nil;
                false -> parse_ipv6_groups(S, Rstart, N, nil)
            end,
            case (((not al_truthy(LeftOk)) andalso (Left =:= nil orelse Left =:= [])) orelse
                ((not al_truthy(RightOk)) andalso (Right =:= nil orelse Right =:= []))) of
                true -> nil;
                false ->
                    Missing = al_wrap((8 - al_wrap((al_len(Left) + al_len(Right))))),
                    case (Missing =< 0) of
                        true -> nil;
                        false -> encode_ipv6_groups((Left ++ prepend_zeros(Missing, Right)), nil)
                    end
            end
        end
    end.

%% Return t if s is a valid IPv4 or IPv6 literal (or contains a colon), never misclassifying digit-leading DNS names.
% local
% -spec hostname_ip_literal(string()) -> boolean().
hostname_ip_literal(S) ->
    ((bytes_find_byte(S, 0, 58) >= 0) orelse
        (not al_null(parse_ipv4_bytes(S))) orelse
        (not al_null(parse_ipv6_bytes(S)))).

%% Drop one trailing root dot from an absolute DNS name; RFC 6125 compares names without it.
% local
% -spec dns_strip_root_dot(string()) -> string().
dns_strip_root_dot(S) ->
    case ((al_len(S) > 0) andalso (al_at(S, al_wrap((al_len(S) - 1))) =:= 46)) of
        true -> al_sub(S, 0, al_wrap((al_len(S) - 1)));
        false -> S
    end.

%% Return t if DNS name s is empty or has an empty label (a leading or trailing dot, or two adjacent dots).
% local
% -spec dns_empty_label_p(string()) -> boolean().
dns_empty_label_p(S) ->
    ((al_len(S) =:= 0) orelse
        (al_at(S, 0) =:= 46) orelse
        (al_at(S, al_wrap((al_len(S) - 1))) =:= 46) orelse
        (string_find(S, "..", 0) >= 0)).

%% Match one RFC 6125 DNS identity after dropping one trailing root dot from each side: an exact name, or a
%% single left-most "*" label standing for one non-empty host label over a suffix of at least two labels.
%% Empty labels, NULs, IP literals (as host or pattern), a "*" in the host and any other "*" never match.
% local
% -spec hostname_dns_pattern_match(string(), string()) -> boolean().
hostname_dns_pattern_match(Host0, Pattern0) ->
    Host = dns_strip_root_dot(Host0),
    Pattern = dns_strip_root_dot(Pattern0),
    case (al_truthy(dns_empty_label_p(Host)) orelse
        al_truthy(dns_empty_label_p(Pattern)) orelse
        (bytes_find_byte(Host, 0, 0) >= 0) orelse
        (bytes_find_byte(Pattern, 0, 0) >= 0) orelse
        (bytes_find_byte(Host, 0, 42) >= 0) orelse
        al_truthy(hostname_ip_literal(Host)) orelse
        al_truthy(hostname_ip_literal(Pattern))) of
        true -> nil;
        false -> case (not ((al_len(Pattern) > 2) andalso (al_at(Pattern, 0) =:= 42) andalso (al_at(Pattern, 1) =:= 46))) of
            true -> case (bytes_find_byte(Pattern, 0, 42) < 0) of true -> dns_equal(Host, Pattern); false -> nil end;
            false -> Suffix = al_sub(Pattern, 1, al_len(Pattern)),
            Dot2 = bytes_find_byte(Suffix, 1, 46),
            Split = bytes_find_byte(Host, 0, 46),
            case (bytes_find_byte(Suffix, 0, 42) < 0) of
                true ->
                    case (Dot2 >= 0) of
                        true ->
                            case (Split > 0) of
                                true ->
                                    case (al_wrap((al_len(Host) - Split)) =:= al_len(Suffix)) of
                                        true ->
                                            dns_equal(al_sub(Host, Split, al_len(Host)), Suffix);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Match one IPv4 or IPv6 literal against a presented iPAddress SAN string.
% local
% -spec hostname_ip_pattern_match(string(), string()) -> boolean().
hostname_ip_pattern_match(Host, Pattern) ->
    case ((al_len(Host) =:= 0) orelse
        (al_len(Pattern) =:= 0) orelse
        (bytes_find_byte(Host, 0, 0) >= 0) orelse
        (bytes_find_byte(Pattern, 0, 0) >= 0)) of
        true -> nil;
        false -> case (not al_null(parse_ipv6_bytes(Host))) of
            true -> Hb = parse_ipv6_bytes(Host),
            Pb = parse_ipv6_bytes(Pattern),
            ((not (Hb =:= nil orelse Hb =:= [])) andalso
                (not (Pb =:= nil orelse Pb =:= [])) andalso
                (Hb =:= Pb));
            false -> case (not al_null(parse_ipv4_bytes(Host))) of
                true -> Hb_1 = parse_ipv4_bytes(Host),
                Pb_1 = parse_ipv4_bytes(Pattern),
                ((not (Hb_1 =:= nil orelse Hb_1 =:= [])) andalso
                    (not (Pb_1 =:= nil orelse Pb_1 =:= [])) andalso
                    (Hb_1 =:= Pb_1));
                false -> nil
            end
        end
    end.

%% Match one RFC 6125 DNS or IP identity, allowing wildcards only on non-IP DNS names.
% local
% -spec hostname_pattern_match(string(), string()) -> boolean().
hostname_pattern_match(Host, Pattern) ->
    case al_truthy(hostname_ip_literal(Host)) of
        true -> hostname_ip_pattern_match(Host, Pattern);
        false -> hostname_dns_pattern_match(Host, Pattern)
    end.

%% Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4.
% local
% -spec x509_endpoint_match(string(), list(string()), list(string()), string(), boolean()) -> boolean().
x509_endpoint_match(Host, SanDns, SanIps, CommonName, SanPresent) ->
    case al_truthy(hostname_ip_literal(Host)) of
        true -> hostname_ip_any_match(Host, SanIps);
        false -> case al_truthy(SanPresent) of
            true -> hostname_dns_any_match(Host, SanDns);
            false -> hostname_dns_pattern_match(Host, CommonName)
        end
    end.

%% Match a host against SAN identities, falling back to CN only when SAN is absent.
% -spec acr_tls_hostname_match(string(), list(string()), string(), boolean()) -> boolean().
acr_tls_hostname_match(Host, SanNames, CommonName, SanPresent) ->
    case al_truthy(hostname_ip_literal(Host)) of
        true -> case al_truthy(SanPresent) of true -> hostname_ip_any_match(Host, SanNames); false -> nil end;
        false -> case al_truthy(SanPresent) of
            true -> hostname_dns_any_match(Host, SanNames);
            false -> hostname_dns_pattern_match(Host, CommonName)
        end
    end.

%% Match a DNS host against any presented dNSName SAN identity.
% local
% -spec hostname_dns_any_match(string(), list(string())) -> boolean().
hostname_dns_any_match(Host, Names) ->
    case (not (Names =:= nil orelse Names =:= [])) of
        true ->
            case hostname_dns_pattern_match(Host, al_car(Names)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    hostname_dns_any_match(Host, al_cdr(Names))
            end;
        false -> nil
    end.

%% Match an IP literal against any presented iPAddress SAN identity.
% local
% -spec hostname_ip_any_match(string(), list(string())) -> boolean().
hostname_ip_any_match(Host, Names) ->
    case (not (Names =:= nil orelse Names =:= [])) of
        true ->
            case hostname_ip_pattern_match(Host, al_car(Names)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    hostname_ip_any_match(Host, al_cdr(Names))
            end;
        false -> nil
    end.

%% Decode one Base64 character, returning -1 for whitespace and -2 for invalid input.
% local
% -spec base64_value(integer()) -> integer().
base64_value(C) ->
    case ((C >= 65) andalso (C =< 90)) of
        true -> al_wrap((C - 65));
        false -> case ((C >= 97) andalso (C =< 122)) of
            true -> al_wrap((C - 71));
            false -> case ((C >= 48) andalso (C =< 57)) of
                true -> al_wrap((al_wrap((C - 48)) + 52));
                false -> case (C =:= 43) of
                    true -> 62;
                    false -> case (C =:= 47) of
                        true -> 63;
                        false -> case ((C =:= 9) orelse (C =:= 10) orelse (C =:= 13) orelse (C =:= 32)) of
                            true -> -1;
                            false -> -2
                        end
                    end
                end
            end
        end
    end.

%% Decode strict padded Base64 while ignoring ASCII whitespace.
% local
% -spec base64_decode_loop(string(), integer(), integer(), integer(), boolean(), list(string())) -> string() | nil.
base64_decode_loop(S, I, Bits, Nbits, Padded, Acc) ->
    case (I >= al_len(S)) of
        true ->
            case ((Nbits >= 6) orelse
                ((Nbits > 0) andalso (not ((Bits band al_wrap((al_wrap((1 bsl (Nbits band 63))) - 1))) =:= 0)))) of
                true -> nil;
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            C = al_at(S, I),
            case (C =:= 61) of
                true -> base64_padding_only(S, al_wrap((I + 1)), Bits, Nbits, Acc);
                false ->
                    V = base64_value(C),
                    case (V =:= -1) of
                        true -> base64_decode_loop(S, al_wrap((I + 1)), Bits, Nbits, Padded, Acc);
                        false -> case ((V < 0) orelse al_truthy(Padded)) of
                            true -> nil;
                            false -> Next = (al_wrap((Bits bsl 6)) bor V),
                            Count = al_wrap((Nbits + 6)),
                            case (Count >= 8) of
                                true ->
                                    base64_decode_loop(
                                        S,
                                        al_wrap((I + 1)),
                                        Next,
                                        al_wrap((Count - 8)),
                                        nil,
                                        al_cons(bytes_byte(((Next bsr (al_wrap((Count - 8)) band 63)) band 255)), Acc)
                                    );
                                false -> base64_decode_loop(S, al_wrap((I + 1)), Next, Count, nil, Acc)
                            end
                        end
                    end
            end
    end.

%% Accept only padding and whitespace after the first Base64 equals sign.
% local
% -spec base64_padding_only(string(), integer(), integer(), integer(), list(string())) -> string() | nil.
base64_padding_only(S, I, Bits, Nbits, Acc) ->
    case (I >= al_len(S)) of
        true ->
            case ((Nbits =:= 0) orelse
                (Nbits >= 6) orelse
                (not ((Bits band al_wrap((al_wrap((1 bsl (Nbits band 63))) - 1))) =:= 0))) of
                true -> nil;
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            C = al_at(S, I),
            case ((C =:= 61) orelse (base64_value(C) =:= -1)) of
                true -> base64_padding_only(S, al_wrap((I + 1)), Bits, Nbits, Acc);
                false -> nil
            end
    end.

%% Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
% -spec acr_tls_parse_pem(string()) -> list(string()).
acr_tls_parse_pem(Pem) ->
    pem_cert_loop(Pem, 0, nil).

%% Scan a PEM bundle without accepting unterminated or mislabeled blocks.
% local
% -spec pem_cert_loop(string(), integer(), list(string())) -> list(string()).
pem_cert_loop(Pem, Off, Acc) ->
    Begin = "-----BEGIN CERTIFICATE-----",
    Finish = "-----END CERTIFICATE-----",
    Start = string_find(Pem, Begin, Off),
    case (Start < 0) of
        true -> lists:reverse(Acc);
        false ->
            Body = al_wrap((Start + al_len(Begin))),
            End = string_find(Pem, Finish, Body),
            case (End < 0) of
                true -> lists:reverse(Acc);
                false ->
                    Der = base64_decode_loop(al_sub(Pem, Body, End), 0, 0, 0, nil, nil),
                    pem_cert_loop(
                        Pem,
                        al_wrap((End + al_len(Finish))),
                        case (Der =:= nil orelse Der =:= []) of
                            true -> Acc;
                            false -> al_cons(Der, Acc)
                        end
                    )
            end
    end.

%% Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
% !caps: (!fs-ro !try)
% -spec acr_tls_load_system_ca() -> string().
acr_tls_load_system_ca() ->
    First = al_try(fun() -> read_file("/etc/ssl/certs/ca-certificates.crt") end),
    case (al_at(First, 0) =:= ok) of
        true -> al_at(First, 1);
        false ->
            Second = al_try(fun() -> read_file("/etc/pki/tls/certs/ca-bundle.crt") end),
            case (al_at(Second, 0) =:= ok) of
                true -> al_at(Second, 1);
                false -> ""
            end
    end.

%% Read a fresh Linux CSPRNG UUID; do not substitute a predictable fallback on failure.
% local
% !caps: !fs-ro
% -spec random_uuid() -> string().
random_uuid() ->
    U = read_file("/proc/sys/kernel/random/uuid"),
    case (al_len(U) =:= 37) of
        true -> U;
        false -> error("Could not read kernel random UUID")
    end.

%% Hash independent kernel UUIDs so a 32-byte seed is not limited to one UUID's 122 random bits.
% local
% !caps: !fs-ro
% -spec random32() -> string().
random32() ->
    sha256((random_uuid() ++ random_uuid() ++ random_uuid())).

%% XOR equal-length byte strings from end to front to produce a forward byte list.
% local
% -spec bytes_xor_loop(string(), string(), integer(), list(string())) -> string().
bytes_xor_loop(A, B, I, Acc) ->
    case (I < 0) of
        true -> bytes_concat(Acc);
        false -> bytes_xor_loop(A, B, al_wrap((I - 1)), al_cons(bytes_byte((al_at(A, I) bxor al_at(B, I))), Acc))
    end.

%% XOR equal-length byte strings for the per-record nonce.
% local
% -spec bytes_xor(string(), string()) -> string().
bytes_xor(A, B) ->
    bytes_xor_loop(A, B, al_wrap((al_len(A) - 1)), nil).

%% Encode 16-bit big-endian.
% local
% -spec bytes_u16_be(integer()) -> string().
bytes_u16_be(V) ->
    (bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Encode 24-bit big-endian.
% local
% -spec bytes_u24_be(integer()) -> string().
bytes_u24_be(V) ->
    (bytes_byte(((V bsr 16) band 255)) ++ bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Serialize an unsigned 32-bit word without shifting BigInts.
% local
% -spec bytes_u32_be(integer()) -> string().
bytes_u32_be(V) ->
    (bytes_byte((V bsr 24)) ++ bytes_byte((V bsr 16)) ++ bytes_byte((V bsr 8)) ++ bytes_byte(V)).

make_word64(Hi, Lo) -> #word64{hi = Hi, lo = Lo}.
word64_p(X) -> is_record(X, word64).
word64_hi(#word64{hi = Val}) -> Val.
word64_with_hi(Rec, Val) -> Rec#word64{hi = Val}.
word64_lo(#word64{lo = Val}) -> Val.
word64_with_lo(Rec, Val) -> Rec#word64{lo = Val}.

%% Serialize the two lanes most-significant first, including values beyond the fixnum range.
% local
% -spec word64_be(word64()) -> string().
word64_be(V) ->
    (bytes_u32_be(word64_hi(V)) ++ bytes_u32_be(word64_lo(V))).

%% Read 16-bit big-endian from string.
% local
% -spec u16_be_at(string(), integer()) -> integer().
u16_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 8)) bor al_at(S, al_wrap((I + 1)))).

%% Read 24-bit big-endian from string.
% local
% -spec u24_be_at(string(), integer()) -> integer().
u24_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 16)) bor (al_wrap((al_at(S, al_wrap((I + 1))) bsl 8)) bor al_at(S, al_wrap((I + 2))))).

%% Encode the exact integer written in decimal text as 32 little-endian bytes. Ed25519 scalar reduction uses exact
%% local arithmetic and crosses function boundaries as decimal text or bytes (strict typing has no BigInt type).
% local
% -spec decimal_to_le32(string()) -> string().
decimal_to_le32(Dec) ->
    Number = al_int(Dec),
    Radix = 18446744073709551616,
    Hi = al_div(Number, Radix),
    Hi2 = al_div(Hi, Radix),
    (bytes_u64(al_mod(Number, Radix)) ++ bytes_u64(al_mod(Hi, Radix)) ++ bytes_u64(al_mod(Hi2, Radix)) ++ bytes_u64(al_div(Hi2, Radix))).

%% Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value.
% local
% -spec le32_decimal(string()) -> string().
le32_decimal(Input) ->
    Radix = 18446744073709551616,
    al_str((bytes_u64_at(Input, 0) + (Radix * (bytes_u64_at(Input, 8) + (Radix * (bytes_u64_at(Input, 16) + (Radix * bytes_u64_at(Input, 24)))))))).

%% Mask a fixnum to the low 32 bits.
% local
% -spec u32(integer()) -> integer().
u32(X) ->
    (X band 4294967295).

%% Add words modulo 2^32 while staying in the fixnum range.
% local
% -spec u32_plus_(integer(), integer()) -> integer().
u32_plus_(A, B) ->
    u32(al_wrap((A + B))).

%% Rotate the 32-bit ChaCha word within the fixnum range.
% local
% -spec u32_rotl(integer(), integer()) -> integer().
u32_rotl(V, N) ->
    u32((al_wrap((V bsl (N band 63))) bor (V bsr (al_wrap((32 - N)) band 63)))).

%% Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD.
% local
% -spec zero_bytes(integer()) -> string().
zero_bytes(N) ->
    case (N =< 8) of
        true -> al_sub(bytes_u64(0), 0, N);
        false -> (bytes_u64(0) ++ zero_bytes(al_wrap((N - 8))))
    end.

%% Carry base-2^17 digits toward the high limb, wrapping the final carry at coefficient 19.
% local
% -spec fp_carry(list(integer()), integer(), integer()) -> list(integer()).
fp_carry(V, I, C) ->
    case (I =:= 15) of
        true -> al_put(V, 0, al_wrap((al_at(V, 0) + al_wrap((C * 19)))));
        false ->
            X = al_wrap((al_at(V, I) + C)),
            V_1 = al_put(V, I, (X band 131071)),
            fp_carry(V_1, al_wrap((I + 1)), (X bsr 17))
    end.

%% Normalize a convolution without any secret-dependent carry termination.
% local
% -spec fp_normalize(list(integer())) -> field().
fp_normalize(V) ->
    V_1 = fp_carry(V, 0, 0),
    V_2 = fp_carry(V_1, 0, 0),
    fp_carry(V_2, 0, 0).

%% Add or subtract limbs, keeping the intermediate within the fixed carry-pass bounds.
% local
% -spec fp_addsub(field(), field(), integer(), list(integer()), integer()) -> field().
fp_addsub(A, B, Sign, V, I) ->
    case (I =:= 15) of
        true -> fp_normalize(V);
        false ->
            X = al_wrap((al_at(A, I) + al_wrap((Sign * al_at(B, I))))),
            V_1 = al_put(V, I, X),
            fp_addsub(A, B, Sign, V_1, al_wrap((I + 1)))
    end.

%% Add two field elements modulo p.
% local
% -spec fp_add(field(), field()) -> field().
fp_add(A, B) ->
    fp_addsub(A, B, 1, al_vec(lists:duplicate(15, 0)), 0).

%% Subtract two field elements modulo p.
% local
% -spec fp_sub(field(), field()) -> field().
fp_sub(A, B) ->
    fp_addsub(A, B, -1, al_vec(lists:duplicate(15, 0)), 0).

%% Reduced schoolbook product. In coefficient k, terms with i+j=k+15 contribute 19*a[i]*b[j].
%% Each coefficient is below 15*19*2^34 < 2^43, well within signed fixnums.
% local
% -spec fp_mul(field(), field()) -> field().
fp_mul(A, B) ->
    A0 = al_at(A, 0),
    A1 = al_at(A, 1),
    A2 = al_at(A, 2),
    A3 = al_at(A, 3),
    A4 = al_at(A, 4),
    A5 = al_at(A, 5),
    A6 = al_at(A, 6),
    A7 = al_at(A, 7),
    A8 = al_at(A, 8),
    A9 = al_at(A, 9),
    A10 = al_at(A, 10),
    A11 = al_at(A, 11),
    A12 = al_at(A, 12),
    A13 = al_at(A, 13),
    A14 = al_at(A, 14),
    B0 = al_at(B, 0),
    B1 = al_at(B, 1),
    B2 = al_at(B, 2),
    B3 = al_at(B, 3),
    B4 = al_at(B, 4),
    B5 = al_at(B, 5),
    B6 = al_at(B, 6),
    B7 = al_at(B, 7),
    B8 = al_at(B, 8),
    B9 = al_at(B, 9),
    B10 = al_at(B, 10),
    B11 = al_at(B, 11),
    B12 = al_at(B, 12),
    B13 = al_at(B, 13),
    B14 = al_at(B, 14),
    V = al_vec([
    al_wrap((al_wrap((A0 * B0)) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A1 * B14)) + al_wrap((al_wrap((A2 * B13)) + al_wrap((A3 * B12)))))) + al_wrap((al_wrap((al_wrap((A4 * B11)) + al_wrap((A5 * B10)))) + al_wrap((al_wrap((A6 * B9)) + al_wrap((A7 * B8)))))))) + al_wrap((al_wrap((al_wrap((A8 * B7)) + al_wrap((al_wrap((A9 * B6)) + al_wrap((A10 * B5)))))) + al_wrap((al_wrap((al_wrap((A11 * B4)) + al_wrap((A12 * B3)))) + al_wrap((al_wrap((A13 * B2)) + al_wrap((A14 * B1)))))))))))))),
    al_wrap((al_wrap((al_wrap((A0 * B1)) + al_wrap((A1 * B0)))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A2 * B14)) + al_wrap((al_wrap((A3 * B13)) + al_wrap((A4 * B12)))))) + al_wrap((al_wrap((A5 * B11)) + al_wrap((al_wrap((A6 * B10)) + al_wrap((A7 * B9)))))))) + al_wrap((al_wrap((al_wrap((A8 * B8)) + al_wrap((al_wrap((A9 * B7)) + al_wrap((A10 * B6)))))) + al_wrap((al_wrap((al_wrap((A11 * B5)) + al_wrap((A12 * B4)))) + al_wrap((al_wrap((A13 * B3)) + al_wrap((A14 * B2)))))))))))))),
    al_wrap((al_wrap((al_wrap((A0 * B2)) + al_wrap((al_wrap((A1 * B1)) + al_wrap((A2 * B0)))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A3 * B14)) + al_wrap((al_wrap((A4 * B13)) + al_wrap((A5 * B12)))))) + al_wrap((al_wrap((A6 * B11)) + al_wrap((al_wrap((A7 * B10)) + al_wrap((A8 * B9)))))))) + al_wrap((al_wrap((al_wrap((A9 * B8)) + al_wrap((al_wrap((A10 * B7)) + al_wrap((A11 * B6)))))) + al_wrap((al_wrap((A12 * B5)) + al_wrap((al_wrap((A13 * B4)) + al_wrap((A14 * B3)))))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((A0 * B3)) + al_wrap((A1 * B2)))) + al_wrap((al_wrap((A2 * B1)) + al_wrap((A3 * B0)))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A4 * B14)) + al_wrap((A5 * B13)))) + al_wrap((al_wrap((A6 * B12)) + al_wrap((al_wrap((A7 * B11)) + al_wrap((A8 * B10)))))))) + al_wrap((al_wrap((al_wrap((A9 * B9)) + al_wrap((al_wrap((A10 * B8)) + al_wrap((A11 * B7)))))) + al_wrap((al_wrap((A12 * B6)) + al_wrap((al_wrap((A13 * B5)) + al_wrap((A14 * B4)))))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((A0 * B4)) + al_wrap((A1 * B3)))) + al_wrap((al_wrap((A2 * B2)) + al_wrap((al_wrap((A3 * B1)) + al_wrap((A4 * B0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A5 * B14)) + al_wrap((A6 * B13)))) + al_wrap((al_wrap((A7 * B12)) + al_wrap((al_wrap((A8 * B11)) + al_wrap((A9 * B10)))))))) + al_wrap((al_wrap((al_wrap((A10 * B9)) + al_wrap((A11 * B8)))) + al_wrap((al_wrap((A12 * B7)) + al_wrap((al_wrap((A13 * B6)) + al_wrap((A14 * B5)))))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((A0 * B5)) + al_wrap((al_wrap((A1 * B4)) + al_wrap((A2 * B3)))))) + al_wrap((al_wrap((A3 * B2)) + al_wrap((al_wrap((A4 * B1)) + al_wrap((A5 * B0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A6 * B14)) + al_wrap((A7 * B13)))) + al_wrap((al_wrap((A8 * B12)) + al_wrap((A9 * B11)))))) + al_wrap((al_wrap((al_wrap((A10 * B10)) + al_wrap((A11 * B9)))) + al_wrap((al_wrap((A12 * B8)) + al_wrap((al_wrap((A13 * B7)) + al_wrap((A14 * B6)))))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((A0 * B6)) + al_wrap((al_wrap((A1 * B5)) + al_wrap((A2 * B4)))))) + al_wrap((al_wrap((al_wrap((A3 * B3)) + al_wrap((A4 * B2)))) + al_wrap((al_wrap((A5 * B1)) + al_wrap((A6 * B0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A7 * B14)) + al_wrap((A8 * B13)))) + al_wrap((al_wrap((A9 * B12)) + al_wrap((A10 * B11)))))) + al_wrap((al_wrap((al_wrap((A11 * B10)) + al_wrap((A12 * B9)))) + al_wrap((al_wrap((A13 * B8)) + al_wrap((A14 * B7)))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B7)) + al_wrap((A1 * B6)))) + al_wrap((al_wrap((A2 * B5)) + al_wrap((A3 * B4)))))) + al_wrap((al_wrap((al_wrap((A4 * B3)) + al_wrap((A5 * B2)))) + al_wrap((al_wrap((A6 * B1)) + al_wrap((A7 * B0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((A8 * B14)) + al_wrap((al_wrap((A9 * B13)) + al_wrap((A10 * B12)))))) + al_wrap((al_wrap((al_wrap((A11 * B11)) + al_wrap((A12 * B10)))) + al_wrap((al_wrap((A13 * B9)) + al_wrap((A14 * B8)))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B8)) + al_wrap((A1 * B7)))) + al_wrap((al_wrap((A2 * B6)) + al_wrap((A3 * B5)))))) + al_wrap((al_wrap((al_wrap((A4 * B4)) + al_wrap((A5 * B3)))) + al_wrap((al_wrap((A6 * B2)) + al_wrap((al_wrap((A7 * B1)) + al_wrap((A8 * B0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((A9 * B14)) + al_wrap((al_wrap((A10 * B13)) + al_wrap((A11 * B12)))))) + al_wrap((al_wrap((A12 * B11)) + al_wrap((al_wrap((A13 * B10)) + al_wrap((A14 * B9)))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B9)) + al_wrap((A1 * B8)))) + al_wrap((al_wrap((A2 * B7)) + al_wrap((al_wrap((A3 * B6)) + al_wrap((A4 * B5)))))))) + al_wrap((al_wrap((al_wrap((A5 * B4)) + al_wrap((A6 * B3)))) + al_wrap((al_wrap((A7 * B2)) + al_wrap((al_wrap((A8 * B1)) + al_wrap((A9 * B0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((A10 * B14)) + al_wrap((A11 * B13)))) + al_wrap((al_wrap((A12 * B12)) + al_wrap((al_wrap((A13 * B11)) + al_wrap((A14 * B10)))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B10)) + al_wrap((A1 * B9)))) + al_wrap((al_wrap((A2 * B8)) + al_wrap((al_wrap((A3 * B7)) + al_wrap((A4 * B6)))))))) + al_wrap((al_wrap((al_wrap((A5 * B5)) + al_wrap((al_wrap((A6 * B4)) + al_wrap((A7 * B3)))))) + al_wrap((al_wrap((A8 * B2)) + al_wrap((al_wrap((A9 * B1)) + al_wrap((A10 * B0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((A11 * B14)) + al_wrap((A12 * B13)))) + al_wrap((al_wrap((A13 * B12)) + al_wrap((A14 * B11)))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B11)) + al_wrap((al_wrap((A1 * B10)) + al_wrap((A2 * B9)))))) + al_wrap((al_wrap((A3 * B8)) + al_wrap((al_wrap((A4 * B7)) + al_wrap((A5 * B6)))))))) + al_wrap((al_wrap((al_wrap((A6 * B5)) + al_wrap((al_wrap((A7 * B4)) + al_wrap((A8 * B3)))))) + al_wrap((al_wrap((A9 * B2)) + al_wrap((al_wrap((A10 * B1)) + al_wrap((A11 * B0)))))))))) + al_wrap((19 * al_wrap((al_wrap((A12 * B14)) + al_wrap((al_wrap((A13 * B13)) + al_wrap((A14 * B12)))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B12)) + al_wrap((al_wrap((A1 * B11)) + al_wrap((A2 * B10)))))) + al_wrap((al_wrap((A3 * B9)) + al_wrap((al_wrap((A4 * B8)) + al_wrap((A5 * B7)))))))) + al_wrap((al_wrap((al_wrap((A6 * B6)) + al_wrap((al_wrap((A7 * B5)) + al_wrap((A8 * B4)))))) + al_wrap((al_wrap((al_wrap((A9 * B3)) + al_wrap((A10 * B2)))) + al_wrap((al_wrap((A11 * B1)) + al_wrap((A12 * B0)))))))))) + al_wrap((19 * al_wrap((al_wrap((A13 * B14)) + al_wrap((A14 * B13)))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B13)) + al_wrap((al_wrap((A1 * B12)) + al_wrap((A2 * B11)))))) + al_wrap((al_wrap((al_wrap((A3 * B10)) + al_wrap((A4 * B9)))) + al_wrap((al_wrap((A5 * B8)) + al_wrap((A6 * B7)))))))) + al_wrap((al_wrap((al_wrap((A7 * B6)) + al_wrap((al_wrap((A8 * B5)) + al_wrap((A9 * B4)))))) + al_wrap((al_wrap((al_wrap((A10 * B3)) + al_wrap((A11 * B2)))) + al_wrap((al_wrap((A12 * B1)) + al_wrap((A13 * B0)))))))))) + al_wrap((19 * al_wrap((A14 * B14)))))),
    al_wrap((al_wrap((al_wrap((al_wrap((A0 * B14)) + al_wrap((al_wrap((A1 * B13)) + al_wrap((A2 * B12)))))) + al_wrap((al_wrap((al_wrap((A3 * B11)) + al_wrap((A4 * B10)))) + al_wrap((al_wrap((A5 * B9)) + al_wrap((A6 * B8)))))))) + al_wrap((al_wrap((al_wrap((al_wrap((A7 * B7)) + al_wrap((A8 * B6)))) + al_wrap((al_wrap((A9 * B5)) + al_wrap((A10 * B4)))))) + al_wrap((al_wrap((al_wrap((A11 * B3)) + al_wrap((A12 * B2)))) + al_wrap((al_wrap((A13 * B1)) + al_wrap((A14 * B0))))))))))
]),
    fp_normalize(V).

%% Multiply by the public Montgomery coefficient without a full convolution.
% local
% -spec fp_scale_loop(field(), integer(), list(integer()), integer()) -> field().
fp_scale_loop(A, K, V, I) ->
    case (I =:= 15) of
        true -> fp_normalize(V);
        false ->
            V_1 = al_put(V, I, al_wrap((K * al_at(A, I)))),
            fp_scale_loop(A, K, V_1, al_wrap((I + 1)))
    end.

%% Build the public field constants smaller than one limb.
% local
% -spec fp_small(integer()) -> field().
fp_small(X) ->
    al_put(al_vec(lists:duplicate(15, 0)), 0, X).

%% Load successive 17-bit little-endian digits, ignoring bit 255.
% local
% -spec fp_load(string(), integer(), list(integer())) -> field().
fp_load(S, I, V) ->
    case (I =:= 15) of
        true -> V;
        false ->
            Bit = al_wrap((I * 17)),
            Off = (Bit bsr 3),
            X = (al_at(S, Off) bor (al_wrap((al_at(S, al_wrap((Off + 1))) bsl 8)) bor al_wrap((al_at(S, al_wrap((Off + 2))) bsl 16)))),
            V_1 = al_put(V, I, ((X bsr ((Bit band 7) band 63)) band 131071)),
            fp_load(S, al_wrap((I + 1)), V_1)
    end.

%% Evaluate whether every limb above limb zero is all ones, without early exits.
% local
% -spec fp_high_difference(field(), integer(), integer()) -> integer().
fp_high_difference(V, I, D) ->
    case (I =:= 15) of
        true -> D;
        false -> fp_high_difference(V, al_wrap((I + 1)), (D bor (al_at(V, I) bxor 131071)))
    end.

%% Serialize the field value one byte at a time; the subtraction mask selects v or v-p.
% local
% -spec fp_store(field(), integer(), integer(), integer(), list(string())) -> string().
fp_store(V, Low, HighMask, I, Acc) ->
    case (I < 0) of
        true -> bytes_concat(Acc);
        false ->
            Bit = al_wrap((I * 8)),
            J = al_wrap(al_div(Bit, 17)),
            Shift = al_mod(Bit, 17),
            A = case (J =:= 0) of
                true -> Low;
                false -> (HighMask band al_at(V, J))
            end,
            B = case (J =:= 14) of
                true -> 0;
                false -> (HighMask band al_at(V, al_wrap((J + 1))))
            end,
            X = (A bor al_wrap((B bsl 17))),
            fp_store(V, Low, HighMask, al_wrap((I - 1)), al_cons(bytes_byte((X bsr (Shift band 63))), Acc))
    end.

%% Canonicalize [0, 2^255) by subtracting p precisely when all high limbs are full and low >= p mod 2^17.
% local
% -spec fp_to_bytes(field()) -> string().
fp_to_bytes(V) ->
    Lo = al_at(V, 0),
    SubMask = ((al_wrap((fp_high_difference(V, 1, 0) - 1)) bsr 17) band al_wrap((-(al_wrap((Lo + 19)) bsr 17)))),
    Low = al_wrap((Lo - (SubMask band 131053))),
    fp_store(V, Low, (SubMask bxor -1), 31, nil).

%% Public curve-point validation compares canonical field encodings.
% local
% -spec fp_eq(field(), field()) -> boolean().
fp_eq(A, B) ->
    (fp_to_bytes(A) =:= fp_to_bytes(B)).

%% Select complete field coordinates with a mask, not a branch on an X25519 scalar bit.
% local
% -spec fp_select_loop(field(), field(), integer(), list(integer()), integer()) -> field().
fp_select_loop(A, B, Mask, V, I) ->
    case (I =:= 15) of
        true -> V;
        false ->
            X = al_at(A, I),
            Y = al_at(B, I),
            V_1 = al_put(V, I, (X bxor (Mask band (X bxor Y)))),
            fp_select_loop(A, B, Mask, V_1, al_wrap((I + 1)))
    end.

%% Keep the first coordinate for bit zero or the second for bit one.
% local
% -spec fp_select(field(), field(), integer()) -> field().
fp_select(A, B, Bit) ->
    fp_select_loop(A, B, al_wrap((-Bit)), al_vec(lists:duplicate(15, 0)), 0).

%% Square in radix 2^17. Off-diagonal terms occur twice; terms beyond limb 14 fold by 19.
%% The access pattern is fixed and the coefficient bound matches fp-mul.
% local
% -spec fp_square(field()) -> field().
fp_square(A) ->
    A0 = al_at(A, 0),
    A1 = al_at(A, 1),
    A2 = al_at(A, 2),
    A3 = al_at(A, 3),
    A4 = al_at(A, 4),
    A5 = al_at(A, 5),
    A6 = al_at(A, 6),
    A7 = al_at(A, 7),
    A8 = al_at(A, 8),
    A9 = al_at(A, 9),
    A10 = al_at(A, 10),
    A11 = al_at(A, 11),
    A12 = al_at(A, 12),
    A13 = al_at(A, 13),
    A14 = al_at(A, 14),
    V = al_vec([
    al_wrap((al_wrap((A0 * A0)) + al_wrap((38 * al_wrap((al_wrap((al_wrap((A1 * A14)) + al_wrap((al_wrap((A2 * A13)) + al_wrap((A3 * A12)))))) + al_wrap((al_wrap((al_wrap((A4 * A11)) + al_wrap((A5 * A10)))) + al_wrap((al_wrap((A6 * A9)) + al_wrap((A7 * A8)))))))))))),
    al_wrap((al_wrap((2 * al_wrap((A0 * A1)))) + al_wrap((al_wrap((19 * al_wrap((A8 * A8)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((A2 * A14)) + al_wrap((al_wrap((A3 * A13)) + al_wrap((A4 * A12)))))) + al_wrap((al_wrap((A5 * A11)) + al_wrap((al_wrap((A6 * A10)) + al_wrap((A7 * A9)))))))))))))),
    al_wrap((al_wrap((A1 * A1)) + al_wrap((al_wrap((2 * al_wrap((A0 * A2)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((A3 * A14)) + al_wrap((al_wrap((A4 * A13)) + al_wrap((A5 * A12)))))) + al_wrap((al_wrap((A6 * A11)) + al_wrap((al_wrap((A7 * A10)) + al_wrap((A8 * A9)))))))))))))),
    al_wrap((al_wrap((2 * al_wrap((al_wrap((A0 * A3)) + al_wrap((A1 * A2)))))) + al_wrap((al_wrap((19 * al_wrap((A9 * A9)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((A4 * A14)) + al_wrap((A5 * A13)))) + al_wrap((al_wrap((A6 * A12)) + al_wrap((al_wrap((A7 * A11)) + al_wrap((A8 * A10)))))))))))))),
    al_wrap((al_wrap((A2 * A2)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((A0 * A4)) + al_wrap((A1 * A3)))))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((A5 * A14)) + al_wrap((A6 * A13)))) + al_wrap((al_wrap((A7 * A12)) + al_wrap((al_wrap((A8 * A11)) + al_wrap((A9 * A10)))))))))))))),
    al_wrap((al_wrap((2 * al_wrap((al_wrap((A0 * A5)) + al_wrap((al_wrap((A1 * A4)) + al_wrap((A2 * A3)))))))) + al_wrap((al_wrap((19 * al_wrap((A10 * A10)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((A6 * A14)) + al_wrap((A7 * A13)))) + al_wrap((al_wrap((A8 * A12)) + al_wrap((A9 * A11)))))))))))),
    al_wrap((al_wrap((A3 * A3)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((A0 * A6)) + al_wrap((al_wrap((A1 * A5)) + al_wrap((A2 * A4)))))))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((A7 * A14)) + al_wrap((A8 * A13)))) + al_wrap((al_wrap((A9 * A12)) + al_wrap((A10 * A11)))))))))))),
    al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((A0 * A7)) + al_wrap((A1 * A6)))) + al_wrap((al_wrap((A2 * A5)) + al_wrap((A3 * A4)))))))) + al_wrap((al_wrap((19 * al_wrap((A11 * A11)))) + al_wrap((38 * al_wrap((al_wrap((A8 * A14)) + al_wrap((al_wrap((A9 * A13)) + al_wrap((A10 * A12)))))))))))),
    al_wrap((al_wrap((A4 * A4)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((A0 * A8)) + al_wrap((A1 * A7)))) + al_wrap((al_wrap((A2 * A6)) + al_wrap((A3 * A5)))))))) + al_wrap((38 * al_wrap((al_wrap((A9 * A14)) + al_wrap((al_wrap((A10 * A13)) + al_wrap((A11 * A12)))))))))))),
    al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((A0 * A9)) + al_wrap((A1 * A8)))) + al_wrap((al_wrap((A2 * A7)) + al_wrap((al_wrap((A3 * A6)) + al_wrap((A4 * A5)))))))))) + al_wrap((al_wrap((19 * al_wrap((A12 * A12)))) + al_wrap((38 * al_wrap((al_wrap((A10 * A14)) + al_wrap((A11 * A13)))))))))),
    al_wrap((al_wrap((A5 * A5)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((A0 * A10)) + al_wrap((A1 * A9)))) + al_wrap((al_wrap((A2 * A8)) + al_wrap((al_wrap((A3 * A7)) + al_wrap((A4 * A6)))))))))) + al_wrap((38 * al_wrap((al_wrap((A11 * A14)) + al_wrap((A12 * A13)))))))))),
    al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((A0 * A11)) + al_wrap((al_wrap((A1 * A10)) + al_wrap((A2 * A9)))))) + al_wrap((al_wrap((A3 * A8)) + al_wrap((al_wrap((A4 * A7)) + al_wrap((A5 * A6)))))))))) + al_wrap((al_wrap((19 * al_wrap((A13 * A13)))) + al_wrap((38 * al_wrap((A12 * A14)))))))),
    al_wrap((al_wrap((A6 * A6)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((A0 * A12)) + al_wrap((al_wrap((A1 * A11)) + al_wrap((A2 * A10)))))) + al_wrap((al_wrap((A3 * A9)) + al_wrap((al_wrap((A4 * A8)) + al_wrap((A5 * A7)))))))))) + al_wrap((38 * al_wrap((A13 * A14)))))))),
    al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((A0 * A13)) + al_wrap((al_wrap((A1 * A12)) + al_wrap((A2 * A11)))))) + al_wrap((al_wrap((al_wrap((A3 * A10)) + al_wrap((A4 * A9)))) + al_wrap((al_wrap((A5 * A8)) + al_wrap((A6 * A7)))))))))) + al_wrap((19 * al_wrap((A14 * A14)))))),
    al_wrap((al_wrap((A7 * A7)) + al_wrap((2 * al_wrap((al_wrap((al_wrap((A0 * A14)) + al_wrap((al_wrap((A1 * A13)) + al_wrap((A2 * A12)))))) + al_wrap((al_wrap((al_wrap((A3 * A11)) + al_wrap((A4 * A10)))) + al_wrap((al_wrap((A5 * A9)) + al_wrap((A6 * A8))))))))))))
]),
    fp_normalize(V).

%% Repeated squares over a fixed field exponent or addition-chain segment.
% local
% -spec fp_squares(field(), integer()) -> field().
fp_squares(A, Count) ->
    case (Count =:= 0) of
        true -> A;
        false -> fp_squares(fp_square(A), al_wrap((Count - 1)))
    end.

%% Compute z^(2^250-1) and z^11, the common chain for inversion and the Ed25519 square root.
% local
% -spec fp_chain250(field()) -> {field(), field()}.
fp_chain250(Z) ->
    Z2 = fp_square(Z),
    Z8 = fp_squares(Z2, 2),
    Z9 = fp_mul(Z, Z8),
    Z11 = fp_mul(Z2, Z9),
    P5 = fp_mul(fp_square(Z11), Z9),
    P10 = fp_mul(fp_squares(P5, 5), P5),
    P20 = fp_mul(fp_squares(P10, 10), P10),
    P40 = fp_mul(fp_squares(P20, 20), P20),
    P50 = fp_mul(fp_squares(P40, 10), P10),
    P100 = fp_mul(fp_squares(P50, 50), P50),
    P200 = fp_mul(fp_squares(P100, 100), P100),
    P250 = fp_mul(fp_squares(P200, 50), P50),
    al_cons(P250, Z11).

%% Invert with the fixed exponent p-2. Zero maps to zero for the X25519 ladder.
% local
% -spec fp_inv(field()) -> field().
fp_inv(Z) ->
    Chain = fp_chain250(Z),
    fp_mul(fp_squares(al_car(Chain), 5), al_cdr(Chain)).

%% Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt.
% local
% -spec scalar_bit(string(), integer()) -> integer().
scalar_bit(S, I) ->
    ((al_at(S, (I bsr 3)) bsr ((I band 7) band 63)) band 1).

%% Clear the low three bits and top bit, then set bit 254 (RFC 7748).
% local
% -spec x25519_clamp_scalar(string()) -> string().
x25519_clamp_scalar(K) ->
    (bytes_byte((al_at(K, 0) band 248)) ++ al_sub(K, 1, 31) ++ bytes_byte(((al_at(K, 31) band 127) bor 64))).

%% Advance the RFC 7748 Montgomery ladder in projective coordinates.
%% The ladder uses fixed-width field operations and masked swaps on every scalar bit.
% local
% -spec x25519_ladder(string(), field(), integer(), field(), field(), field(), field(), integer()) -> string().
x25519_ladder(Scalar, U, I, X2, Z2, X3, Z3, Swap) ->
    case (I < 0) of
        true ->
            X = fp_select(X2, X3, Swap),
            Z = fp_select(Z2, Z3, Swap),
            fp_to_bytes(fp_mul(X, fp_inv(Z)));
        false ->
            Bit = scalar_bit(Scalar, I),
            S = (Swap bxor Bit),
            Nx2 = fp_select(X2, X3, S),
            Nz2 = fp_select(Z2, Z3, S),
            Nx3 = fp_select(X3, X2, S),
            Nz3 = fp_select(Z3, Z2, S),
            A = fp_add(Nx2, Nz2),
            Aa = fp_square(A),
            B = fp_sub(Nx2, Nz2),
            Bb = fp_square(B),
            E = fp_sub(Aa, Bb),
            C = fp_add(Nx3, Nz3),
            D = fp_sub(Nx3, Nz3),
            Da = fp_mul(D, A),
            Cb = fp_mul(C, B),
            Sum = fp_add(Da, Cb),
            Diff = fp_sub(Da, Cb),
            x25519_ladder(
                Scalar,
                U,
                al_wrap((I - 1)),
                fp_mul(Aa, Bb),
                fp_mul(E, fp_add(Aa, fp_scale_loop(E, 121665, al_vec(lists:duplicate(15, 0)), 0))),
                fp_square(Sum),
                fp_mul(U, fp_square(Diff)),
                Bit
            )
    end.

%% Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
% -spec x25519_scalarmult(string(), string()) -> string().
x25519_scalarmult(K, U) ->
    case ((not (al_len(K) =:= 32)) orelse (not (al_len(U) =:= 32))) of
        true -> error("X25519 requires 32-byte inputs");
        false ->
            Coord = fp_load(U, 0, al_vec(lists:duplicate(15, 0))),
            x25519_ladder(x25519_clamp_scalar(K), Coord, 254, fp_small(1), fp_small(0), Coord, fp_small(1), 0)
    end.

%% X25519 base-point multiplication (u = 9).
% -spec x25519_base(string()) -> string().
x25519_base(K) ->
    Base9 = (bytes_byte(9) ++ zero_bytes(31)),
    x25519_scalarmult(K, Base9).

%% Run the remaining ChaCha20 double rounds (r of 10 done) on the sixteen state words held in locals, then return
%% the mixed words as one vector. Every quarter-round step is inline word arithmetic (a + b mod 2^32, then the
%% xor and the 32-bit rotation of u32-rotl), with no calls or state-vector updates.
% local
% -spec cc20_rounds(integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> list(integer()).
cc20_rounds(R, X0, X1, X2, X3, X4, X5, X6, X7, X8, X9, X10, X11, X12, X13, X14, X15) ->
    case (R =:= 10) of
        true -> al_vec([X0, X1, X2, X3, X4, X5, X6, X7, X8, X9, X10, X11, X12, X13, X14, X15]);
        false ->
            X0_1 = (al_wrap((X0 + X4)) band 4294967295),
            X12_1 = (X12 bxor X0_1),
            X12_2 = ((al_wrap((X12_1 bsl 16)) bor (X12_1 bsr 16)) band 4294967295),
            X8_1 = (al_wrap((X8 + X12_2)) band 4294967295),
            X4_1 = (X4 bxor X8_1),
            X4_2 = ((al_wrap((X4_1 bsl 12)) bor (X4_1 bsr 20)) band 4294967295),
            X0_2 = (al_wrap((X0_1 + X4_2)) band 4294967295),
            X12_3 = (X12_2 bxor X0_2),
            X12_4 = ((al_wrap((X12_3 bsl 8)) bor (X12_3 bsr 24)) band 4294967295),
            X8_2 = (al_wrap((X8_1 + X12_4)) band 4294967295),
            X4_3 = (X4_2 bxor X8_2),
            X4_4 = ((al_wrap((X4_3 bsl 7)) bor (X4_3 bsr 25)) band 4294967295),
            X1_1 = (al_wrap((X1 + X5)) band 4294967295),
            X13_1 = (X13 bxor X1_1),
            X13_2 = ((al_wrap((X13_1 bsl 16)) bor (X13_1 bsr 16)) band 4294967295),
            X9_1 = (al_wrap((X9 + X13_2)) band 4294967295),
            X5_1 = (X5 bxor X9_1),
            X5_2 = ((al_wrap((X5_1 bsl 12)) bor (X5_1 bsr 20)) band 4294967295),
            X1_2 = (al_wrap((X1_1 + X5_2)) band 4294967295),
            X13_3 = (X13_2 bxor X1_2),
            X13_4 = ((al_wrap((X13_3 bsl 8)) bor (X13_3 bsr 24)) band 4294967295),
            X9_2 = (al_wrap((X9_1 + X13_4)) band 4294967295),
            X5_3 = (X5_2 bxor X9_2),
            X5_4 = ((al_wrap((X5_3 bsl 7)) bor (X5_3 bsr 25)) band 4294967295),
            X2_1 = (al_wrap((X2 + X6)) band 4294967295),
            X14_1 = (X14 bxor X2_1),
            X14_2 = ((al_wrap((X14_1 bsl 16)) bor (X14_1 bsr 16)) band 4294967295),
            X10_1 = (al_wrap((X10 + X14_2)) band 4294967295),
            X6_1 = (X6 bxor X10_1),
            X6_2 = ((al_wrap((X6_1 bsl 12)) bor (X6_1 bsr 20)) band 4294967295),
            X2_2 = (al_wrap((X2_1 + X6_2)) band 4294967295),
            X14_3 = (X14_2 bxor X2_2),
            X14_4 = ((al_wrap((X14_3 bsl 8)) bor (X14_3 bsr 24)) band 4294967295),
            X10_2 = (al_wrap((X10_1 + X14_4)) band 4294967295),
            X6_3 = (X6_2 bxor X10_2),
            X6_4 = ((al_wrap((X6_3 bsl 7)) bor (X6_3 bsr 25)) band 4294967295),
            X3_1 = (al_wrap((X3 + X7)) band 4294967295),
            X15_1 = (X15 bxor X3_1),
            X15_2 = ((al_wrap((X15_1 bsl 16)) bor (X15_1 bsr 16)) band 4294967295),
            X11_1 = (al_wrap((X11 + X15_2)) band 4294967295),
            X7_1 = (X7 bxor X11_1),
            X7_2 = ((al_wrap((X7_1 bsl 12)) bor (X7_1 bsr 20)) band 4294967295),
            X3_2 = (al_wrap((X3_1 + X7_2)) band 4294967295),
            X15_3 = (X15_2 bxor X3_2),
            X15_4 = ((al_wrap((X15_3 bsl 8)) bor (X15_3 bsr 24)) band 4294967295),
            X11_2 = (al_wrap((X11_1 + X15_4)) band 4294967295),
            X7_3 = (X7_2 bxor X11_2),
            X7_4 = ((al_wrap((X7_3 bsl 7)) bor (X7_3 bsr 25)) band 4294967295),
            X0_3 = (al_wrap((X0_2 + X5_4)) band 4294967295),
            X15_5 = (X15_4 bxor X0_3),
            X15_6 = ((al_wrap((X15_5 bsl 16)) bor (X15_5 bsr 16)) band 4294967295),
            X10_3 = (al_wrap((X10_2 + X15_6)) band 4294967295),
            X5_5 = (X5_4 bxor X10_3),
            X5_6 = ((al_wrap((X5_5 bsl 12)) bor (X5_5 bsr 20)) band 4294967295),
            X0_4 = (al_wrap((X0_3 + X5_6)) band 4294967295),
            X15_7 = (X15_6 bxor X0_4),
            X15_8 = ((al_wrap((X15_7 bsl 8)) bor (X15_7 bsr 24)) band 4294967295),
            X10_4 = (al_wrap((X10_3 + X15_8)) band 4294967295),
            X5_7 = (X5_6 bxor X10_4),
            X5_8 = ((al_wrap((X5_7 bsl 7)) bor (X5_7 bsr 25)) band 4294967295),
            X1_3 = (al_wrap((X1_2 + X6_4)) band 4294967295),
            X12_5 = (X12_4 bxor X1_3),
            X12_6 = ((al_wrap((X12_5 bsl 16)) bor (X12_5 bsr 16)) band 4294967295),
            X11_3 = (al_wrap((X11_2 + X12_6)) band 4294967295),
            X6_5 = (X6_4 bxor X11_3),
            X6_6 = ((al_wrap((X6_5 bsl 12)) bor (X6_5 bsr 20)) band 4294967295),
            X1_4 = (al_wrap((X1_3 + X6_6)) band 4294967295),
            X12_7 = (X12_6 bxor X1_4),
            X12_8 = ((al_wrap((X12_7 bsl 8)) bor (X12_7 bsr 24)) band 4294967295),
            X11_4 = (al_wrap((X11_3 + X12_8)) band 4294967295),
            X6_7 = (X6_6 bxor X11_4),
            X6_8 = ((al_wrap((X6_7 bsl 7)) bor (X6_7 bsr 25)) band 4294967295),
            X2_3 = (al_wrap((X2_2 + X7_4)) band 4294967295),
            X13_5 = (X13_4 bxor X2_3),
            X13_6 = ((al_wrap((X13_5 bsl 16)) bor (X13_5 bsr 16)) band 4294967295),
            X8_3 = (al_wrap((X8_2 + X13_6)) band 4294967295),
            X7_5 = (X7_4 bxor X8_3),
            X7_6 = ((al_wrap((X7_5 bsl 12)) bor (X7_5 bsr 20)) band 4294967295),
            X2_4 = (al_wrap((X2_3 + X7_6)) band 4294967295),
            X13_7 = (X13_6 bxor X2_4),
            X13_8 = ((al_wrap((X13_7 bsl 8)) bor (X13_7 bsr 24)) band 4294967295),
            X8_4 = (al_wrap((X8_3 + X13_8)) band 4294967295),
            X7_7 = (X7_6 bxor X8_4),
            X7_8 = ((al_wrap((X7_7 bsl 7)) bor (X7_7 bsr 25)) band 4294967295),
            X3_3 = (al_wrap((X3_2 + X4_4)) band 4294967295),
            X14_5 = (X14_4 bxor X3_3),
            X14_6 = ((al_wrap((X14_5 bsl 16)) bor (X14_5 bsr 16)) band 4294967295),
            X9_3 = (al_wrap((X9_2 + X14_6)) band 4294967295),
            X4_5 = (X4_4 bxor X9_3),
            X4_6 = ((al_wrap((X4_5 bsl 12)) bor (X4_5 bsr 20)) band 4294967295),
            X3_4 = (al_wrap((X3_3 + X4_6)) band 4294967295),
            X14_7 = (X14_6 bxor X3_4),
            X14_8 = ((al_wrap((X14_7 bsl 8)) bor (X14_7 bsr 24)) band 4294967295),
            X9_4 = (al_wrap((X9_3 + X14_8)) band 4294967295),
            X4_7 = (X4_6 bxor X9_4),
            X4_8 = ((al_wrap((X4_7 bsl 7)) bor (X4_7 bsr 25)) band 4294967295),
            cc20_rounds(
                al_wrap((R + 1)),
                X0_4,
                X1_4,
                X2_4,
                X3_4,
                X4_8,
                X5_8,
                X6_8,
                X7_8,
                X8_4,
                X9_4,
                X10_4,
                X11_4,
                X12_8,
                X13_8,
                X14_8,
                X15_8
            )
    end.

%% Pack the eight key words and three nonce words of an RFC 8439 block input once per message.
% local
% -spec cc20_key_words(string(), string()) -> list(integer()).
cc20_key_words(Key, Nonce) ->
    al_vec([
        bytes_u32_at(Key, 0),
        bytes_u32_at(Key, 4),
        bytes_u32_at(Key, 8),
        bytes_u32_at(Key, 12),
        bytes_u32_at(Key, 16),
        bytes_u32_at(Key, 20),
        bytes_u32_at(Key, 24),
        bytes_u32_at(Key, 28),
        bytes_u32_at(Nonce, 0),
        bytes_u32_at(Nonce, 4),
        bytes_u32_at(Nonce, 8)
    ]).

%% Mix block ctr of the packed key/nonce words kn through the 20 rounds (constants, key, counter, nonce layout).
% local
% -spec cc20_mix(list(integer()), integer()) -> list(integer()).
cc20_mix(Kn, Ctr) ->
    cc20_rounds(
        0,
        1634760805,
        857760878,
        2036477234,
        1797285236,
        al_at(Kn, 0),
        al_at(Kn, 1),
        al_at(Kn, 2),
        al_at(Kn, 3),
        al_at(Kn, 4),
        al_at(Kn, 5),
        al_at(Kn, 6),
        al_at(Kn, 7),
        Ctr,
        al_at(Kn, 8),
        al_at(Kn, 9),
        al_at(Kn, 10)
    ).

%% Serialize one keystream block little-endian: every mixed word m[i] plus its input word (the feed-forward).
% local
% -spec cc20_block_bytes(list(integer()), list(integer()), integer()) -> string().
cc20_block_bytes(M, Kn, Ctr) ->
    bytes_concat(
        [
            bytes_u32((al_wrap((al_at(M, 0) + 1634760805)) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 1) + 857760878)) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 2) + 2036477234)) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 3) + 1797285236)) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 4) + al_at(Kn, 0))) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 5) + al_at(Kn, 1))) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 6) + al_at(Kn, 2))) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 7) + al_at(Kn, 3))) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 8) + al_at(Kn, 4))) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 9) + al_at(Kn, 5))) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 10) + al_at(Kn, 6))) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 11) + al_at(Kn, 7))) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 12) + Ctr)) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 13) + al_at(Kn, 8))) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 14) + al_at(Kn, 9))) band 4294967295)),
            bytes_u32((al_wrap((al_at(M, 15) + al_at(Kn, 10))) band 4294967295))
        ]
    ).

%% XOR the full 64-byte block of data at off with the keystream of mixed words m, pushing the 16 output words onto
%% the reversed chunk list acc in wire order (the same words chacha20-xor-block emits for a full block).
% local
% -spec cc20_xor_full(string(), integer(), list(integer()), list(integer()), integer(), list(string())) -> list(string()).
cc20_xor_full(Data, Off, M, Kn, Ctr, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(bytes_u32((bytes_u32_at(Data, Off) bxor (al_wrap((al_at(M, 0) + 1634760805)) band 4294967295))), _Th1),
    _Th3 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 4))) bxor (al_wrap((al_at(M, 1) + 857760878)) band 4294967295))), _Th2),
    _Th4 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 8))) bxor (al_wrap((al_at(M, 2) + 2036477234)) band 4294967295))), _Th3),
    _Th5 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 12))) bxor (al_wrap((al_at(M, 3) + 1797285236)) band 4294967295))), _Th4),
    _Th6 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 16))) bxor (al_wrap((al_at(M, 4) + al_at(Kn, 0))) band 4294967295))), _Th5),
    _Th7 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 20))) bxor (al_wrap((al_at(M, 5) + al_at(Kn, 1))) band 4294967295))), _Th6),
    _Th8 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 24))) bxor (al_wrap((al_at(M, 6) + al_at(Kn, 2))) band 4294967295))), _Th7),
    _Th9 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 28))) bxor (al_wrap((al_at(M, 7) + al_at(Kn, 3))) band 4294967295))), _Th8),
    _Th10 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 32))) bxor (al_wrap((al_at(M, 8) + al_at(Kn, 4))) band 4294967295))), _Th9),
    _Th11 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 36))) bxor (al_wrap((al_at(M, 9) + al_at(Kn, 5))) band 4294967295))), _Th10),
    _Th12 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 40))) bxor (al_wrap((al_at(M, 10) + al_at(Kn, 6))) band 4294967295))), _Th11),
    _Th13 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 44))) bxor (al_wrap((al_at(M, 11) + al_at(Kn, 7))) band 4294967295))), _Th12),
    _Th14 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 48))) bxor (al_wrap((al_at(M, 12) + Ctr)) band 4294967295))), _Th13),
    _Th15 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 52))) bxor (al_wrap((al_at(M, 13) + al_at(Kn, 8))) band 4294967295))), _Th14),
    _Th16 = al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 56))) bxor (al_wrap((al_at(M, 14) + al_at(Kn, 9))) band 4294967295))), _Th15),
    al_cons(bytes_u32((bytes_u32_at(Data, al_wrap((Off + 60))) bxor (al_wrap((al_at(M, 15) + al_at(Kn, 10))) band 4294967295))), _Th16).

%% Produce a block after the caller has checked key, nonce and counter bounds.
% local
% -spec chacha20_block_core(string(), integer(), string()) -> string().
chacha20_block_core(Key, Counter, Nonce) ->
    Kn = cc20_key_words(Key, Nonce),
    cc20_block_bytes(cc20_mix(Kn, Counter), Kn, Counter).

%% Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter.
% local
% -spec chacha20_inputs_ok(string(), integer(), string(), integer()) -> boolean().
chacha20_inputs_ok(Key, Ctr, Nonce, N) ->
    ((al_len(Key) =:= 32) andalso
        (al_len(Nonce) =:= 12) andalso
        (Ctr >= 0) andalso
        (Ctr =< 4294967295) andalso
        (N =< ((4294967296 - Ctr) * 64))).

%% Produce one 64-byte ChaCha20 block; reject invalid inputs before doing word arithmetic.
% -spec chacha20_block(string(), integer(), string()) -> string().
chacha20_block(Key, Counter, Nonce) ->
    case al_truthy(chacha20_inputs_ok(Key, Counter, Nonce, 64)) of
        true -> chacha20_block_core(Key, Counter, Nonce);
        false -> error("Invalid ChaCha20 key, nonce or counter")
    end.

%% XOR four stream bytes at a time, using byte-sized work only for the final short word.
% local
% -spec chacha20_xor_block(string(), string(), integer(), integer(), integer(), list(string())) -> list(string()).
chacha20_xor_block(Data, Block, Off, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> case (al_wrap((I + 4)) =< N) of
            true -> chacha20_xor_block(
                Data,
                Block,
                al_wrap((Off + 4)),
                al_wrap((I + 4)),
                N,
                al_cons(bytes_u32((bytes_u32_at(Data, Off) bxor bytes_u32_at(Block, I))), Acc)
            );
            false -> chacha20_xor_block(
                Data,
                Block,
                al_wrap((Off + 1)),
                al_wrap((I + 1)),
                N,
                al_cons(bytes_byte((al_at(Data, Off) bxor al_at(Block, I))), Acc)
            )
        end
    end.

%% Encrypt/decrypt without slicing or copying each input block: full blocks XOR straight from the mixed words,
%% and only a short final block is serialized first.
% local
% -spec chacha20_stream(list(integer()), integer(), string(), integer(), list(string())) -> string().
chacha20_stream(Kn, Ctr, Data, Off, Acc) ->
    Rem = al_wrap((al_len(Data) - Off)),
    case (Rem =< 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> case (Rem >= 64) of
            true -> chacha20_stream(
                Kn,
                al_wrap((Ctr + 1)),
                Data,
                al_wrap((Off + 64)),
                cc20_xor_full(Data, Off, cc20_mix(Kn, Ctr), Kn, Ctr, Acc)
            );
            false -> bytes_concat(lists:reverse(chacha20_xor_block(Data, cc20_block_bytes(cc20_mix(Kn, Ctr), Kn, Ctr), Off, 0, Rem, Acc)))
        end
    end.

%% Encrypt/decrypt a stream without ever reusing block counter zero on overflow.
% -spec chacha20_encrypt(string(), integer(), string(), string()) -> string().
chacha20_encrypt(Key, Counter, Nonce, Plaintext) ->
    case al_truthy(chacha20_inputs_ok(Key, Counter, Nonce, al_len(Plaintext))) of
        true -> chacha20_stream(cc20_key_words(Key, Nonce), Counter, Plaintext, 0, nil);
        false -> error("Invalid ChaCha20 key, nonce or counter range")
    end.

%% Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s.
% local
% -spec poly1305_finish(string(), integer(), integer(), integer(), integer(), integer()) -> string().
poly1305_finish(Key, H0, H1, H2, H3, H4) ->
    Mask = 67108863,
    H2_1 = al_wrap((H2 + (H1 bsr 26))),
    H1_1 = (H1 band Mask),
    H3_1 = al_wrap((H3 + (H2_1 bsr 26))),
    H2_2 = (H2_1 band Mask),
    H4_1 = al_wrap((H4 + (H3_1 bsr 26))),
    H3_2 = (H3_1 band Mask),
    H0_1 = al_wrap((H0 + al_wrap(((H4_1 bsr 26) * 5)))),
    H4_2 = (H4_1 band Mask),
    H1_2 = al_wrap((H1_1 + (H0_1 bsr 26))),
    H0_2 = (H0_1 band Mask),
    G0 = al_wrap((H0_2 + 5)),
    G1 = al_wrap((H1_2 + (G0 bsr 26))),
    G2 = al_wrap((H2_2 + (G1 bsr 26))),
    G3 = al_wrap((H3_2 + (G2 bsr 26))),
    G4 = al_wrap((al_wrap((H4_2 + (G3 bsr 26))) - 67108864)),
    Keep = (G4 bsr 26),
    Reduce = (Keep bxor -1),
    H0_3 = ((H0_2 band Keep) bor ((G0 band Mask) band Reduce)),
    H1_3 = ((H1_2 band Keep) bor ((G1 band Mask) band Reduce)),
    H2_3 = ((H2_2 band Keep) bor ((G2 band Mask) band Reduce)),
    H3_3 = ((H3_2 band Keep) bor ((G3 band Mask) band Reduce)),
    H4_3 = ((H4_2 band Keep) bor (G4 band Reduce)),
    F0 = al_wrap((u32((H0_3 bor al_wrap((H1_3 bsl 26)))) + bytes_u32_at(Key, 16))),
    F1 = al_wrap((al_wrap((u32(((H1_3 bsr 6) bor al_wrap((H2_3 bsl 20)))) + bytes_u32_at(Key, 20))) + (F0 bsr 32))),
    F2 = al_wrap((al_wrap((u32(((H2_3 bsr 12) bor al_wrap((H3_3 bsl 14)))) + bytes_u32_at(Key, 24))) + (F1 bsr 32))),
    F3 = al_wrap((al_wrap((u32(((H3_3 bsr 18) bor al_wrap((H4_3 bsl 8)))) + bytes_u32_at(Key, 28))) + (F2 bsr 32))),
    (bytes_u32(F0) ++ bytes_u32(F1) ++ bytes_u32(F2) ++ bytes_u32(F3)).

%% Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58.
% local
% -spec poly1305_loop(string(), string(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> string().
poly1305_loop(Key, Msg, I, R0, R1, R2, R3, R4, H0, H1, H2, H3, H4) ->
    Remaining = al_wrap((al_len(Msg) - I)),
    case (Remaining =< 0) of
        true -> poly1305_finish(Key, H0, H1, H2, H3, H4);
        false ->
            Mask = 67108863,
            Full = (Remaining >= 16),
            Block = case al_truthy(Full) of
                true -> Msg;
                false -> (al_sub(Msg, I, al_len(Msg)) ++ bytes_u64(1) ++ bytes_u64(0))
            end,
            Off = case al_truthy(Full) of
                true -> I;
                false -> 0
            end,
            Hibit = case al_truthy(Full) of
                true -> 16777216;
                false -> 0
            end,
            H0_1 = al_wrap((H0 + (bytes_u32_at(Block, Off) band Mask))),
            H1_1 = al_wrap((H1 + ((bytes_u32_at(Block, al_wrap((Off + 3))) bsr 2) band Mask))),
            H2_1 = al_wrap((H2 + ((bytes_u32_at(Block, al_wrap((Off + 6))) bsr 4) band Mask))),
            H3_1 = al_wrap((H3 + ((bytes_u32_at(Block, al_wrap((Off + 9))) bsr 6) band Mask))),
            H4_1 = al_wrap((H4 + al_wrap(((bytes_u32_at(Block, al_wrap((Off + 12))) bsr 8) + Hibit)))),
            S1 = al_wrap((R1 * 5)),
            S2 = al_wrap((R2 * 5)),
            S3 = al_wrap((R3 * 5)),
            S4 = al_wrap((R4 * 5)),
            D0 = al_wrap((al_wrap((al_wrap((H0_1 * R0)) + al_wrap((H1_1 * S4)))) + al_wrap((al_wrap((H2_1 * S3)) + al_wrap((al_wrap((H3_1 * S2)) + al_wrap((H4_1 * S1)))))))),
            D1 = al_wrap((al_wrap((al_wrap((H0_1 * R1)) + al_wrap((H1_1 * R0)))) + al_wrap((al_wrap((H2_1 * S4)) + al_wrap((al_wrap((H3_1 * S3)) + al_wrap((H4_1 * S2)))))))),
            D2 = al_wrap((al_wrap((al_wrap((H0_1 * R2)) + al_wrap((H1_1 * R1)))) + al_wrap((al_wrap((H2_1 * R0)) + al_wrap((al_wrap((H3_1 * S4)) + al_wrap((H4_1 * S3)))))))),
            D3 = al_wrap((al_wrap((al_wrap((H0_1 * R3)) + al_wrap((H1_1 * R2)))) + al_wrap((al_wrap((H2_1 * R1)) + al_wrap((al_wrap((H3_1 * R0)) + al_wrap((H4_1 * S4)))))))),
            D4 = al_wrap((al_wrap((al_wrap((H0_1 * R4)) + al_wrap((H1_1 * R3)))) + al_wrap((al_wrap((H2_1 * R2)) + al_wrap((al_wrap((H3_1 * R1)) + al_wrap((H4_1 * R0)))))))),
            D1_1 = al_wrap((D1 + (D0 bsr 26))),
            D2_1 = al_wrap((D2 + (D1_1 bsr 26))),
            D3_1 = al_wrap((D3 + (D2_1 bsr 26))),
            D4_1 = al_wrap((D4 + (D3_1 bsr 26))),
            A0 = al_wrap(((D0 band Mask) + al_wrap(((D4_1 bsr 26) * 5)))),
            poly1305_loop(
                Key,
                Msg,
                al_wrap((I + 16)),
                R0,
                R1,
                R2,
                R3,
                R4,
                (A0 band Mask),
                al_wrap(((D1_1 band Mask) + (A0 bsr 26))),
                (D2_1 band Mask),
                (D3_1 band Mask),
                (D4_1 band Mask)
            )
    end.

%% Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
% -spec poly1305_mac(string(), string()) -> string().
poly1305_mac(Key, Msg) ->
    case (not (al_len(Key) =:= 32)) of
        true -> error("Poly1305 requires a 32-byte key");
        false ->
            poly1305_loop(
                Key,
                Msg,
                0,
                (bytes_u32_at(Key, 0) band 67108863),
                ((bytes_u32_at(Key, 3) bsr 2) band 67108611),
                ((bytes_u32_at(Key, 6) bsr 4) band 67092735),
                ((bytes_u32_at(Key, 9) bsr 6) band 66076671),
                ((bytes_u32_at(Key, 12) bsr 8) band 1048575),
                0,
                0,
                0,
                0,
                0
            )
    end.

%% Pad to 16-byte boundary.
% local
% -spec aead_pad16(string()) -> string().
aead_pad16(Data) ->
    Rem = al_mod(al_len(Data), 16),
    case (Rem == 0) of
        true -> "";
        false -> zero_bytes(al_wrap((16 - al_int(Rem))))
    end.

%% Build AEAD construction: pad(aad) || pad(ct) || len(aad) || len(ct).
% local
% -spec aead_construct(string(), string()) -> string().
aead_construct(Aad, Ct) ->
    (Aad ++ aead_pad16(Aad) ++ Ct ++ aead_pad16(Ct) ++ bytes_u64(al_len(Aad)) ++ bytes_u64(al_len(Ct))).

%% AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
% -spec aead_encrypt(string(), string(), string(), string()) -> string().
aead_encrypt(Key, Nonce, Aad, Plaintext) ->
    PolyKey = al_sub(chacha20_block(Key, 0, Nonce), 0, 32),
    Ct = chacha20_encrypt(Key, 1, Nonce, Plaintext),
    _Th1 = Ct,
    _Th2 = aead_construct(Aad, _Th1),
    _Th3 = poly1305_mac(PolyKey, _Th2),
    (Ct ++ _Th3).

%% AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch.
% -spec aead_decrypt(string(), string(), string(), string()) -> string() | nil.
aead_decrypt(Key, Nonce, Aad, CiphertextTag) ->
    Total = al_len(CiphertextTag),
    case ((Total < 16) orelse (not al_truthy(chacha20_inputs_ok(Key, 1, Nonce, al_wrap((Total - 16)))))) of
        true -> nil;
        false ->
            CtLen = al_wrap((Total - 16)),
            Ct = al_sub(CiphertextTag, 0, CtLen),
            Tag = al_sub(CiphertextTag, CtLen, Total),
            PolyKey = al_sub(chacha20_block(Key, 0, Nonce), 0, 32),
            MacData = aead_construct(Aad, Ct),
            Expected = poly1305_mac(PolyKey, MacData),
            case al_truthy(bytes_ct_eq(Tag, Expected)) of
                true -> chacha20_encrypt(Key, 1, Nonce, Ct);
                false -> nil
            end
    end.

%% Concatenate 16 byte values into one AES state, round key or S-box row.
% local
% -spec bytes16(integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> string().
bytes16(A, B, C, D, E, F, G, H, I, J, K, L, M, N, O, P) ->
    (bytes_byte(A) ++ bytes_byte(B) ++ bytes_byte(C) ++ bytes_byte(D) ++ bytes_byte(E) ++ bytes_byte(F) ++ bytes_byte(G) ++ bytes_byte(H) ++ bytes_byte(I) ++ bytes_byte(J) ++ bytes_byte(K) ++ bytes_byte(L) ++ bytes_byte(M) ++ bytes_byte(N) ++ bytes_byte(O) ++ bytes_byte(P)).

%% FIPS 197 forward S-box (SubBytes lookup table), indexed by the input byte.
% local
% -spec aes_sbox() -> string().
aes_sbox() ->
    bytes_concat(
        [
            bytes16(99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118),
            bytes16(202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192),
            bytes16(183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21),
            bytes16(4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117),
            bytes16(9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132),
            bytes16(83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207),
            bytes16(208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168),
            bytes16(81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210),
            bytes16(205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115),
            bytes16(96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219),
            bytes16(224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121),
            bytes16(231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8),
            bytes16(186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138),
            bytes16(112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158),
            bytes16(225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223),
            bytes16(140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22)
        ]
    ).

%% GF(2^8) doubling modulo the AES polynomial x^8+x^4+x^3+x+1, branch-free in the input byte.
% local
% -spec aes_xtime(integer()) -> integer().
aes_xtime(A) ->
    ((al_wrap((A bsl 1)) band 255) bxor (27 band al_wrap((0 - (A bsr 7))))).

%% Expand a 16-byte AES-128 key into the 176-byte schedule of 11 round keys.
% local
% -spec aes128_key_schedule(string(), string()) -> string().
aes128_key_schedule(Key, Sbox) ->
    aes128_ks_round(Key, Sbox, 1, 1).

%% Append one round key derived from the previous one with RotWord, SubWord and Rcon.
% local
% -spec aes128_ks_round(string(), string(), integer(), integer()) -> string().
aes128_ks_round(Ks, Sbox, Round, Rcon) ->
    case (Round > 10) of
        true -> Ks;
        false ->
            P = al_wrap((al_wrap((Round - 1)) * 16)),
            A = al_at(Ks, al_wrap((P + 12))),
            B = al_at(Ks, al_wrap((P + 13))),
            C = al_at(Ks, al_wrap((P + 14))),
            D = al_at(Ks, al_wrap((P + 15))),
            W00 = ((al_at(Sbox, B) bxor Rcon) bxor al_at(Ks, P)),
            W01 = (al_at(Sbox, C) bxor al_at(Ks, al_wrap((P + 1)))),
            W02 = (al_at(Sbox, D) bxor al_at(Ks, al_wrap((P + 2)))),
            W03 = (al_at(Sbox, A) bxor al_at(Ks, al_wrap((P + 3)))),
            W10 = (W00 bxor al_at(Ks, al_wrap((P + 4)))),
            W11 = (W01 bxor al_at(Ks, al_wrap((P + 5)))),
            W12 = (W02 bxor al_at(Ks, al_wrap((P + 6)))),
            W13 = (W03 bxor al_at(Ks, al_wrap((P + 7)))),
            W20 = (W10 bxor al_at(Ks, al_wrap((P + 8)))),
            W21 = (W11 bxor al_at(Ks, al_wrap((P + 9)))),
            W22 = (W12 bxor al_at(Ks, al_wrap((P + 10)))),
            W23 = (W13 bxor al_at(Ks, al_wrap((P + 11)))),
            W30 = (W20 bxor al_at(Ks, al_wrap((P + 12)))),
            W31 = (W21 bxor al_at(Ks, al_wrap((P + 13)))),
            W32 = (W22 bxor al_at(Ks, al_wrap((P + 14)))),
            W33 = (W23 bxor al_at(Ks, al_wrap((P + 15)))),
            aes128_ks_round(
                (Ks ++ bytes16(W00, W01, W02, W03, W10, W11, W12, W13, W20, W21, W22, W23, W30, W31, W32, W33)),
                Sbox,
                al_wrap((Round + 1)),
                aes_xtime(Rcon)
            )
    end.

%% MixColumns one column whose four bytes already went through SubBytes and ShiftRows.
% local
% -spec aes_mix_column(integer(), integer(), integer(), integer(), string(), integer()) -> string().
aes_mix_column(S0, S1, S2, S3, Ks, Rk) ->
    X0 = aes_xtime(S0),
    X1 = aes_xtime(S1),
    X2 = aes_xtime(S2),
    X3 = aes_xtime(S3),
    (bytes_byte((((X0 bxor (X1 bxor S1)) bxor (S2 bxor S3)) bxor al_at(Ks, Rk))) ++ bytes_byte((((S0 bxor (X1 bxor (X2 bxor S2))) bxor S3) bxor al_at(Ks, al_wrap((Rk + 1))))) ++ bytes_byte((((S0 bxor S1) bxor (X2 bxor (X3 bxor S3))) bxor al_at(Ks, al_wrap((Rk + 2))))) ++ bytes_byte(((((X0 bxor S0) bxor S1) bxor (S2 bxor X3)) bxor al_at(Ks, al_wrap((Rk + 3)))))).

%% One middle AES round: SubBytes, ShiftRows, MixColumns and AddRoundKey.
% local
% -spec aes_round(string(), string(), string(), integer()) -> string().
aes_round(St, Ks, Sbox, Round) ->
    Rk = al_wrap((Round * 16)),
    (aes_mix_column(
    al_at(Sbox, al_at(St, 0)),
    al_at(Sbox, al_at(St, 5)),
    al_at(Sbox, al_at(St, 10)),
    al_at(Sbox, al_at(St, 15)),
    Ks,
    Rk
) ++ aes_mix_column(
    al_at(Sbox, al_at(St, 4)),
    al_at(Sbox, al_at(St, 9)),
    al_at(Sbox, al_at(St, 14)),
    al_at(Sbox, al_at(St, 3)),
    Ks,
    al_wrap((Rk + 4))
) ++ aes_mix_column(
    al_at(Sbox, al_at(St, 8)),
    al_at(Sbox, al_at(St, 13)),
    al_at(Sbox, al_at(St, 2)),
    al_at(Sbox, al_at(St, 7)),
    Ks,
    al_wrap((Rk + 8))
) ++ aes_mix_column(
    al_at(Sbox, al_at(St, 12)),
    al_at(Sbox, al_at(St, 1)),
    al_at(Sbox, al_at(St, 6)),
    al_at(Sbox, al_at(St, 11)),
    Ks,
    al_wrap((Rk + 12))
)).

%% Final AES-128 round (no MixColumns) keyed by round key 10 at offset 160.
% local
% -spec aes_last_round(string(), string(), string()) -> string().
aes_last_round(St, Ks, Sbox) ->
    bytes16(
        (al_at(Sbox, al_at(St, 0)) bxor al_at(Ks, 160)),
        (al_at(Sbox, al_at(St, 5)) bxor al_at(Ks, 161)),
        (al_at(Sbox, al_at(St, 10)) bxor al_at(Ks, 162)),
        (al_at(Sbox, al_at(St, 15)) bxor al_at(Ks, 163)),
        (al_at(Sbox, al_at(St, 4)) bxor al_at(Ks, 164)),
        (al_at(Sbox, al_at(St, 9)) bxor al_at(Ks, 165)),
        (al_at(Sbox, al_at(St, 14)) bxor al_at(Ks, 166)),
        (al_at(Sbox, al_at(St, 3)) bxor al_at(Ks, 167)),
        (al_at(Sbox, al_at(St, 8)) bxor al_at(Ks, 168)),
        (al_at(Sbox, al_at(St, 13)) bxor al_at(Ks, 169)),
        (al_at(Sbox, al_at(St, 2)) bxor al_at(Ks, 170)),
        (al_at(Sbox, al_at(St, 7)) bxor al_at(Ks, 171)),
        (al_at(Sbox, al_at(St, 12)) bxor al_at(Ks, 172)),
        (al_at(Sbox, al_at(St, 1)) bxor al_at(Ks, 173)),
        (al_at(Sbox, al_at(St, 6)) bxor al_at(Ks, 174)),
        (al_at(Sbox, al_at(St, 11)) bxor al_at(Ks, 175))
    ).

%% XOR two 16-byte blocks in four 32-bit lanes.
% local
% -spec block16_xor(string(), string()) -> string().
block16_xor(A, B) ->
    (bytes_u32((bytes_u32_at(A, 0) bxor bytes_u32_at(B, 0))) ++ bytes_u32((bytes_u32_at(A, 4) bxor bytes_u32_at(B, 4))) ++ bytes_u32((bytes_u32_at(A, 8) bxor bytes_u32_at(B, 8))) ++ bytes_u32((bytes_u32_at(A, 12) bxor bytes_u32_at(B, 12)))).

%% Run AES-128 rounds 1..9, then the final round.
% local
% -spec aes128_rounds(string(), string(), string(), integer()) -> string().
aes128_rounds(St, Ks, Sbox, Round) ->
    case (Round =:= 10) of
        true -> aes_last_round(St, Ks, Sbox);
        false -> aes128_rounds(aes_round(St, Ks, Sbox, Round), Ks, Sbox, al_wrap((Round + 1)))
    end.

%% Encrypt one 16-byte block with an expanded AES-128 key schedule.
% local
% -spec aes128_block(string(), string(), string()) -> string().
aes128_block(Input, Ks, Sbox) ->
    aes128_rounds(block16_xor(Input, al_sub(Ks, 0, 16)), Ks, Sbox, 1).

%% Multiply the 16-byte block x by H=(h0,h1,h2,h3) in GF(2^128) (SP 800-38D Algorithm 1). Big-endian
%% 32-bit lanes and all-ones masks keep every step branch-free in the secret bits of x and H.
% local
% -spec gf128_mul_loop(string(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> string().
gf128_mul_loop(X, I, V0, V1, V2, V3, Z0, Z1, Z2, Z3) ->
    case (I =:= 128) of
        true -> (bytes_u32_be(Z0) ++ bytes_u32_be(Z1) ++ bytes_u32_be(Z2) ++ bytes_u32_be(Z3));
        false ->
            M = al_wrap((0 - ((al_at(X, (I bsr 3)) bsr (al_wrap((7 - (I band 7))) band 63)) band 1))),
            R = (al_wrap((0 - (V3 band 1))) band 3774873600),
            gf128_mul_loop(
                X,
                al_wrap((I + 1)),
                ((V0 bsr 1) bxor R),
                ((V1 bsr 1) bor al_wrap(((V0 band 1) bsl 31))),
                ((V2 bsr 1) bor al_wrap(((V1 band 1) bsl 31))),
                ((V3 bsr 1) bor al_wrap(((V2 band 1) bsl 31))),
                (Z0 bxor (V0 band M)),
                (Z1 bxor (V1 band M)),
                (Z2 bxor (V2 band M)),
                (Z3 bxor (V3 band M))
            )
    end.

%% Multiply a 16-byte block by the 16-byte hash subkey h.
% local
% -spec gf128_mul(string(), string()) -> string().
gf128_mul(X, H) ->
    gf128_mul_loop(
        X,
        0,
        u32_be_at(H, 0),
        u32_be_at(H, 4),
        u32_be_at(H, 8),
        u32_be_at(H, 12),
        0,
        0,
        0,
        0
    ).

%% Absorb data into the GHASH state y, zero-padding the final partial block.
% local
% -spec ghash_blocks(string(), string(), string(), integer()) -> string().
ghash_blocks(H, Data, Y, Off) ->
    N = al_len(Data),
    case (Off >= N) of
        true -> Y;
        false ->
            Block = case (al_wrap((Off + 16)) =< N) of
                true -> al_sub(Data, Off, al_wrap((Off + 16)));
                false -> (al_sub(Data, Off, N) ++ zero_bytes(al_wrap((al_wrap((Off + 16)) - N))))
            end,
            ghash_blocks(H, Data, gf128_mul(block16_xor(Y, Block), H), al_wrap((Off + 16)))
    end.

%% Encode a byte length as the 64-bit big-endian bit count used by the GHASH length block.
% local
% -spec ghash_bit_length(integer()) -> string().
ghash_bit_length(N) ->
    (bytes_u32_be((N bsr 29)) ++ bytes_u32_be((al_wrap((N bsl 3)) band 4294967295))).

%% GHASH_H(A, C) over the AAD, the ciphertext and their bit lengths.
% local
% -spec ghash(string(), string(), string()) -> string().
ghash(H, Aad, Ct) ->
    Y = ghash_blocks(H, Aad, zero_bytes(16), 0),
    Y_1 = ghash_blocks(H, Ct, Y, 0),
    gf128_mul(block16_xor(Y_1, (ghash_bit_length(al_len(Aad)) ++ ghash_bit_length(al_len(Ct)))), H).

%% CTR keystream XOR from counter block nonce||ctr, incrementing only the low 32 bits (inc32).
% local
% -spec aes_gcm_ctr(string(), string(), string(), string(), integer(), integer(), list(string())) -> string().
aes_gcm_ctr(Data, Ks, Sbox, Nonce, Ctr, Off, Acc) ->
    N = al_len(Data),
    case (Off >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Pad = aes128_block((Nonce ++ bytes_u32_be(Ctr)), Ks, Sbox),
            Out = case (al_wrap((Off + 16)) =< N) of
                true -> block16_xor(al_sub(Data, Off, al_wrap((Off + 16))), Pad);
                false -> bytes_xor(al_sub(Data, Off, N), al_sub(Pad, 0, al_wrap((N - Off))))
            end,
            aes_gcm_ctr(
                Data,
                Ks,
                Sbox,
                Nonce,
                (al_wrap((Ctr + 1)) band 4294967295),
                al_wrap((Off + 16)),
                al_cons(Out, Acc)
            )
    end.

%% Tag for ciphertext ct: GHASH xor E(K, J0) with J0 = nonce||1 for 96-bit nonces.
% local
% -spec aes_gcm_tag(string(), string(), string(), string(), string()) -> string().
aes_gcm_tag(Ks, Sbox, Nonce, Aad, Ct) ->
    block16_xor(
        ghash(aes128_block(zero_bytes(16), Ks, Sbox), Aad, Ct),
        aes128_block((Nonce ++ bytes_u32_be(1)), Ks, Sbox)
    ).

%% Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
% local
% -spec aes_gcm_inputs_ok(string(), string(), integer()) -> boolean().
aes_gcm_inputs_ok(Key, Nonce, N) ->
    ((al_len(Key) =:= 16) andalso
        (al_len(Nonce) =:= 12) andalso
        (N >= 0) andalso
        (N =< 68719476704)).

%% AES-128-GCM encrypt: returns ciphertext || 16-byte tag; errors on a bad key or nonce length.
% -spec aes128_gcm_encrypt(string(), string(), string(), string()) -> string().
aes128_gcm_encrypt(Key, Nonce, Aad, Plaintext) ->
    case (not al_truthy(aes_gcm_inputs_ok(Key, Nonce, al_len(Plaintext)))) of
        true -> error("AES-128-GCM requires a 16-byte key and a 12-byte nonce");
        false ->
            Sbox = aes_sbox(),
            Ks = aes128_key_schedule(Key, Sbox),
            Ct = aes_gcm_ctr(Plaintext, Ks, Sbox, Nonce, 2, 0, nil),
            (Ct ++ aes_gcm_tag(Ks, Sbox, Nonce, Aad, Ct))
    end.

%% AES-128-GCM decrypt: returns plaintext, or nil on malformed input or a tag mismatch (checked in
%% constant time before any plaintext is produced).
% -spec aes128_gcm_decrypt(string(), string(), string(), string()) -> string() | nil.
aes128_gcm_decrypt(Key, Nonce, Aad, CiphertextTag) ->
    Total = al_len(CiphertextTag),
    case ((Total < 16) orelse (not al_truthy(aes_gcm_inputs_ok(Key, Nonce, al_wrap((Total - 16)))))) of
        true -> nil;
        false ->
            Ct = al_sub(CiphertextTag, 0, al_wrap((Total - 16))),
            Tag = al_sub(CiphertextTag, al_wrap((Total - 16)), Total),
            Sbox = aes_sbox(),
            Ks = aes128_key_schedule(Key, Sbox),
            case al_truthy(bytes_ct_eq(Tag, aes_gcm_tag(Ks, Sbox, Nonce, Aad, Ct))) of
                true -> aes_gcm_ctr(Ct, Ks, Sbox, Nonce, 2, 0, nil);
                false -> nil
            end
    end.

%% Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305.
% local
% -spec tls_aead_encrypt(string(), string(), string(), string()) -> string().
tls_aead_encrypt(Key, Nonce, Aad, Plaintext) ->
    case (al_len(Key) =:= 16) of
        true -> aes128_gcm_encrypt(Key, Nonce, Aad, Plaintext);
        false -> aead_encrypt(Key, Nonce, Aad, Plaintext)
    end.

%% Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
% local
% -spec tls_aead_decrypt(string(), string(), string(), string()) -> string() | nil.
tls_aead_decrypt(Key, Nonce, Aad, Ct) ->
    case (al_len(Key) =:= 16) of
        true -> aes128_gcm_decrypt(Key, Nonce, Aad, Ct);
        false -> aead_decrypt(Key, Nonce, Aad, Ct)
    end.

%% AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32.
% local
% -spec tls_cipher_key_len(integer()) -> integer().
tls_cipher_key_len(Cipher) ->
    case (Cipher =:= 4865) of
        true -> 16;
        false -> 32
    end.

%% HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
% -spec hkdf_extract(string(), string()) -> string().
hkdf_extract(Salt, Ikm) ->
    hmac_sha256(Salt, Ikm).

%% Derive HKDF blocks with a one-byte counter that terminates before it can wrap.
% local
% -spec hkdf_expand_loop(string(), string(), integer(), integer(), string(), string()) -> string().
hkdf_expand_loop(Prk, Info, N, I, Prev, Acc) ->
    case (al_len(Acc) >= N) of
        true -> al_sub(Acc, 0, N);
        false ->
            Block = hmac_sha256(Prk, (Prev ++ Info ++ bytes_byte(I))),
            hkdf_expand_loop(Prk, Info, N, al_wrap((I + 1)), Block, (Acc ++ Block))
    end.

%% Expand up to 255 SHA-256 blocks as required by RFC 5869.
% -spec hkdf_expand(string(), string(), integer()) -> string().
hkdf_expand(Prk, Info, Length) ->
    case ((Length < 0) orelse (Length > 8160)) of
        true -> error("Invalid HKDF output length");
        false -> hkdf_expand_loop(Prk, Info, Length, 1, "", "")
    end.

%% Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
% -spec hkdf_expand_label(string(), string(), string(), integer()) -> string().
hkdf_expand_label(Secret, Label, Context, Length) ->
    TlsLabel = ("tls13 " ++ Label),
    case ((Label =:= "") orelse
        (al_len(TlsLabel) > 255) orelse
        (al_len(Context) > 255) orelse
        (Length < 0) orelse
        (Length > 8160)) of
        true -> error("Invalid TLS HKDF label or length");
        false ->
            hkdf_expand(
                Secret,
                (bytes_u16_be(Length) ++ bytes_byte(al_len(TlsLabel)) ++ TlsLabel ++ bytes_byte(al_len(Context)) ++ Context),
                Length
            )
    end.

%% Derive-Secret for TLS 1.3 key schedule.
% -spec derive_secret(string(), string(), string()) -> string().
derive_secret(Secret, Label, Messages) ->
    hkdf_expand_label(Secret, Label, sha256(Messages), 32).

%% 32 zero bytes for HKDF inputs.
% local
% -spec zero_key() -> string().
zero_key() ->
    zero_bytes(32).

%% Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20).
% local
% -spec tls13_derive_hs_secrets(string(), string(), integer()) -> #{atom() => string()}.
tls13_derive_hs_secrets(SharedSecret, HelloHash, KeyLen) ->
    EarlySecret = hkdf_extract(zero_key(), zero_key()),
    Derived = derive_secret(EarlySecret, "derived", ""),
    HsSecret = hkdf_extract(Derived, SharedSecret),
    CHs = hkdf_expand_label(HsSecret, "c hs traffic", HelloHash, 32),
    SHs = hkdf_expand_label(HsSecret, "s hs traffic", HelloHash, 32),
    CKey = hkdf_expand_label(CHs, "key", "", KeyLen),
    CIv = hkdf_expand_label(CHs, "iv", "", 12),
    SKey = hkdf_expand_label(SHs, "key", "", KeyLen),
    SIv = hkdf_expand_label(SHs, "iv", "", 12),
    #{'hs-secret' => HsSecret, 'c-hs' => CHs, 's-hs' => SHs, 'c-key' => CKey, 'c-iv' => CIv, 's-key' => SKey, 's-iv' => SIv}.

%% Derive TLS 1.3 application secrets from the hash through server Finished, with suite key-len.
% local
% -spec tls13_derive_app_secrets(string(), string(), integer()) -> #{atom() => string()}.
tls13_derive_app_secrets(HsSecret, FullHash, KeyLen) ->
    Derived = derive_secret(HsSecret, "derived", ""),
    Master = hkdf_extract(Derived, zero_key()),
    CAp = hkdf_expand_label(Master, "c ap traffic", FullHash, 32),
    SAp = hkdf_expand_label(Master, "s ap traffic", FullHash, 32),
    CKey = hkdf_expand_label(CAp, "key", "", KeyLen),
    CIv = hkdf_expand_label(CAp, "iv", "", 12),
    SKey = hkdf_expand_label(SAp, "key", "", KeyLen),
    SIv = hkdf_expand_label(SAp, "iv", "", 12),
    #{'c-key' => CKey, 'c-iv' => CIv, 's-key' => SKey, 's-iv' => SIv, 'c-ap' => CAp, 's-ap' => SAp}.

%% Compute finished verify data.
% local
% -spec tls13_finished_verify(string(), string()) -> string().
tls13_finished_verify(BaseKey, Th) ->
    Fk = hkdf_expand_label(BaseKey, "finished", "", 32),
    hmac_sha256(Fk, Th).

%% Add two SHA-512 words, propagating the low-lane carry before truncating.
% local
% -spec word64_add(word64(), word64()) -> word64().
word64_add(A, B) ->
    Lo = al_wrap((word64_lo(A) + word64_lo(B))),
    make_word64(u32(al_wrap((al_wrap((word64_hi(A) + word64_hi(B))) + (Lo bsr 32)))), u32(Lo)).

%% Rotate right across the two lanes; SHA-512 never requests a multiple of 32.
% local
% -spec word64_rotr(word64(), integer()) -> word64().
word64_rotr(V, N) ->
    Lo = word64_lo(V),
    Hi = word64_hi(V),
    A = case (N < 32) of
        true -> Hi;
        false -> Lo
    end,
    B = case (N < 32) of
        true -> Lo;
        false -> Hi
    end,
    K = (N band 31),
    make_word64(
        u32(((A bsr (K band 63)) bor al_wrap((B bsl (al_wrap((32 - K)) band 63))))),
        u32(((B bsr (K band 63)) bor al_wrap((A bsl (al_wrap((32 - K)) band 63)))))
    ).

%% Shift by the public schedule count, which is always strictly between zero and 32.
% local
% -spec word64_shr(word64(), integer()) -> word64().
word64_shr(V, N) ->
    make_word64(
        (word64_hi(V) bsr (N band 63)),
        u32(((word64_lo(V) bsr (N band 63)) bor al_wrap((word64_hi(V) bsl (al_wrap((32 - N)) band 63)))))
    ).

%% XOR the three outputs of a SHA-512 sigma function without extra intermediate words.
% local
% -spec word64_xor3(word64(), word64(), word64()) -> word64().
word64_xor3(A, B, C) ->
    make_word64(
        ((word64_hi(A) bxor word64_hi(B)) bxor word64_hi(C)),
        ((word64_lo(A) bxor word64_lo(B)) bxor word64_lo(C))
    ).

%% Select y or z bitwise with x as the per-lane mask.
% local
% -spec choose32(integer(), integer(), integer()) -> integer().
choose32(X, Y, Z) ->
    (Z bxor (X band (Y bxor Z))).

%% Apply SHA-512's choose operation independently to the two lanes.
% local
% -spec sha512_ch(word64(), word64(), word64()) -> word64().
sha512_ch(X, Y, Z) ->
    make_word64(
        choose32(word64_hi(X), word64_hi(Y), word64_hi(Z)),
        choose32(word64_lo(X), word64_lo(Y), word64_lo(Z))
    ).

%% Take the majority of three bits in parallel across a lane.
% local
% -spec majority32(integer(), integer(), integer()) -> integer().
majority32(X, Y, Z) ->
    ((X band Y) bor ((X bor Y) band Z)).

%% Apply SHA-512's majority operation independently to the two lanes.
% local
% -spec sha512_maj(word64(), word64(), word64()) -> word64().
sha512_maj(X, Y, Z) ->
    make_word64(
        majority32(word64_hi(X), word64_hi(Y), word64_hi(Z)),
        majority32(word64_lo(X), word64_lo(Y), word64_lo(Z))
    ).

%% SHA-512 lowercase sigma0 combines shifts used by the message schedule.
% local
% -spec sha512_s0(word64()) -> word64().
sha512_s0(X) ->
    word64_xor3(word64_rotr(X, 1), word64_rotr(X, 8), word64_shr(X, 7)).

%% SHA-512 lowercase sigma1 combines shifts used by the message schedule.
% local
% -spec sha512_s1(word64()) -> word64().
sha512_s1(X) ->
    word64_xor3(word64_rotr(X, 19), word64_rotr(X, 61), word64_shr(X, 6)).

%% SHA-512 uppercase Sigma0 mixes the a lane of the compressor.
% local
% -spec sha512_cap_s0(word64()) -> word64().
sha512_cap_s0(X) ->
    word64_xor3(word64_rotr(X, 28), word64_rotr(X, 34), word64_rotr(X, 39)).

%% SHA-512 uppercase Sigma1 mixes the e lane of the compressor.
% local
% -spec sha512_cap_s1(word64()) -> word64().
sha512_cap_s1(X) ->
    word64_xor3(word64_rotr(X, 14), word64_rotr(X, 18), word64_rotr(X, 41)).

%% Read a 32-bit word in SHA-512's big-endian wire order.
% local
% -spec u32_be_at(string(), integer()) -> integer().
u32_be_at(S, I) ->
    (al_wrap((u16_be_at(S, I) bsl 16)) bor u16_be_at(S, al_wrap((I + 2)))).

%% Read a full packed word without needing an unsigned integer type.
% local
% -spec get_u64_be(string(), integer()) -> word64().
get_u64_be(S, I) ->
    make_word64(u32_be_at(S, I), u32_be_at(S, al_wrap((I + 4)))).

%% SHA-512 round constants.
% local
% -spec sha512_k() -> list(word64()).
sha512_k() ->
    al_vec([
        make_word64(1116352408, 3609767458),
        make_word64(1899447441, 602891725),
        make_word64(3049323471, 3964484399),
        make_word64(3921009573, 2173295548),
        make_word64(961987163, 4081628472),
        make_word64(1508970993, 3053834265),
        make_word64(2453635748, 2937671579),
        make_word64(2870763221, 3664609560),
        make_word64(3624381080, 2734883394),
        make_word64(310598401, 1164996542),
        make_word64(607225278, 1323610764),
        make_word64(1426881987, 3590304994),
        make_word64(1925078388, 4068182383),
        make_word64(2162078206, 991336113),
        make_word64(2614888103, 633803317),
        make_word64(3248222580, 3479774868),
        make_word64(3835390401, 2666613458),
        make_word64(4022224774, 944711139),
        make_word64(264347078, 2341262773),
        make_word64(604807628, 2007800933),
        make_word64(770255983, 1495990901),
        make_word64(1249150122, 1856431235),
        make_word64(1555081692, 3175218132),
        make_word64(1996064986, 2198950837),
        make_word64(2554220882, 3999719339),
        make_word64(2821834349, 766784016),
        make_word64(2952996808, 2566594879),
        make_word64(3210313671, 3203337956),
        make_word64(3336571891, 1034457026),
        make_word64(3584528711, 2466948901),
        make_word64(113926993, 3758326383),
        make_word64(338241895, 168717936),
        make_word64(666307205, 1188179964),
        make_word64(773529912, 1546045734),
        make_word64(1294757372, 1522805485),
        make_word64(1396182291, 2643833823),
        make_word64(1695183700, 2343527390),
        make_word64(1986661051, 1014477480),
        make_word64(2177026350, 1206759142),
        make_word64(2456956037, 344077627),
        make_word64(2730485921, 1290863460),
        make_word64(2820302411, 3158454273),
        make_word64(3259730800, 3505952657),
        make_word64(3345764771, 106217008),
        make_word64(3516065817, 3606008344),
        make_word64(3600352804, 1432725776),
        make_word64(4094571909, 1467031594),
        make_word64(275423344, 851169720),
        make_word64(430227734, 3100823752),
        make_word64(506948616, 1363258195),
        make_word64(659060556, 3750685593),
        make_word64(883997877, 3785050280),
        make_word64(958139571, 3318307427),
        make_word64(1322822218, 3812723403),
        make_word64(1537002063, 2003034995),
        make_word64(1747873779, 3602036899),
        make_word64(1955562222, 1575990012),
        make_word64(2024104815, 1125592928),
        make_word64(2227730452, 2716904306),
        make_word64(2361852424, 442776044),
        make_word64(2428436474, 593698344),
        make_word64(2756734187, 3733110249),
        make_word64(3204031479, 2999351573),
        make_word64(3329325298, 3815920427),
        make_word64(3391569614, 3928383900),
        make_word64(3515267271, 566280711),
        make_word64(3940187606, 3454069534),
        make_word64(4118630271, 4000239992),
        make_word64(116418474, 1914138554),
        make_word64(174292421, 2731055270),
        make_word64(289380356, 3203993006),
        make_word64(460393269, 320620315),
        make_word64(685471733, 587496836),
        make_word64(852142971, 1086792851),
        make_word64(1017036298, 365543100),
        make_word64(1126000580, 2618297676),
        make_word64(1288033470, 3409855158),
        make_word64(1501505948, 4234509866),
        make_word64(1607167915, 987167468),
        make_word64(1816402316, 1246189591)
    ]).

%% SHA-512 initial hash values.
% local
% -spec sha512_h0() -> list(word64()).
sha512_h0() ->
    al_vec([
        make_word64(1779033703, 4089235720),
        make_word64(3144134277, 2227873595),
        make_word64(1013904242, 4271175723),
        make_word64(2773480762, 1595750129),
        make_word64(1359893119, 2917565137),
        make_word64(2600822924, 725511199),
        make_word64(528734635, 4215389547),
        make_word64(1541459225, 327033209)
    ]).

%% Pad message for SHA-512.
% local
% -spec sha512_pad(string()) -> string().
sha512_pad(Msg) ->
    Ml = al_len(Msg),
    MlBits = (Ml * 8),
    Padded = (Msg ++ bytes_byte(128)),
    Pl = al_len(Padded),
    Rem = al_mod(Pl, 128),
    ZerosNeeded = case (al_int(Rem) > 112) of
        true -> al_wrap((240 - al_int(Rem)));
        false -> al_wrap((112 - al_int(Rem)))
    end,
    Padded_1 = (Padded ++ zero_bytes(ZerosNeeded)),
    Padded_2 = (Padded_1 ++ bytes_u64(0) ++ bytes_u32_be(al_div(MlBits, 4294967296)) ++ bytes_u32_be(al_mod(MlBits, 4294967296))),
    Padded_2.

%% Fill the 80-word message schedule, with the first 16 words loaded from the block.
% local
% -spec sha512_schedule(string(), integer(), integer(), list(word64())) -> list(word64()).
sha512_schedule(Msg, Off, I, W) ->
    case (I =:= 80) of
        true -> W;
        false ->
            X = case (I < 16) of
                true -> get_u64_be(Msg, al_wrap((Off + al_wrap((I * 8)))));
                false ->
                    word64_add(
                        word64_add(sha512_s1(al_at(W, al_wrap((I - 2)))), al_at(W, al_wrap((I - 7)))),
                        word64_add(sha512_s0(al_at(W, al_wrap((I - 15)))), al_at(W, al_wrap((I - 16))))
                    )
            end,
            sha512_schedule(Msg, Off, al_wrap((I + 1)), al_put(W, I, X))
    end.

%% Compress 80 rounds, then add the chaining state modulo 2^64.
% local
% -spec sha512_rounds(list(word64()), list(word64()), list(word64()), integer(), word64(), word64(), word64(), word64(), word64(), word64(), word64(), word64()) -> list(word64()).
sha512_rounds(K, W, H, I, A, B, C, D, E, F, G, Hh) ->
    case (I =:= 80) of
        true ->
            al_vec([
                word64_add(al_at(H, 0), A),
                word64_add(al_at(H, 1), B),
                word64_add(al_at(H, 2), C),
                word64_add(al_at(H, 3), D),
                word64_add(al_at(H, 4), E),
                word64_add(al_at(H, 5), F),
                word64_add(al_at(H, 6), G),
                word64_add(al_at(H, 7), Hh)
            ]);
        false ->
            T1 = word64_add(
                word64_add(word64_add(Hh, sha512_cap_s1(E)), sha512_ch(E, F, G)),
                word64_add(al_at(K, I), al_at(W, I))
            ),
            T2 = word64_add(sha512_cap_s0(A), sha512_maj(A, B, C)),
            sha512_rounds(K, W, H, al_wrap((I + 1)), word64_add(T1, T2), A, B, C, word64_add(D, T1), E, F, G)
    end.

%% Walk SHA-512 blocks without copying a block or rebuilding round constants.
% local
% -spec sha512_loop(string(), integer(), list(word64()), list(word64())) -> string().
sha512_loop(Msg, Off, K, H) ->
    case (Off >= al_len(Msg)) of
        true -> (word64_be(al_at(H, 0)) ++ word64_be(al_at(H, 1)) ++ word64_be(al_at(H, 2)) ++ word64_be(al_at(H, 3)) ++ word64_be(al_at(H, 4)) ++ word64_be(al_at(H, 5)) ++ word64_be(al_at(H, 6)) ++ word64_be(al_at(H, 7)));
        false ->
            Z = make_word64(0, 0),
            W = sha512_schedule(
                Msg,
                Off,
                0,
                al_vec([
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z
                ])
            ),
            sha512_loop(
                Msg,
                al_wrap((Off + 128)),
                K,
                sha512_rounds(
                    K,
                    W,
                    H,
                    0,
                    al_at(H, 0),
                    al_at(H, 1),
                    al_at(H, 2),
                    al_at(H, 3),
                    al_at(H, 4),
                    al_at(H, 5),
                    al_at(H, 6),
                    al_at(H, 7)
                )
            )
    end.

%% Compute the raw, 64-byte SHA-512 digest.
% -spec sha512(string()) -> string().
sha512(Msg) ->
    sha512_loop(sha512_pad(Msg), 0, sha512_k(), sha512_h0()).

%% Twice the Edwards constant, used in the extended-coordinate addition formula.
% local
% -spec ed_d2() -> field().
ed_d2() ->
    al_vec([
    61785,
    4953,
    108261,
    56698,
    15125,
    54292,
    98386,
    24577,
    62417,
    31095,
    25504,
    105699,
    93695,
    52962,
    36891
]).

%% Ed25519 curve constant d = -121665 / 121666 mod p.
% local
% -spec ed_d() -> field().
ed_d() ->
    al_vec([
    96419,
    68012,
    54130,
    93885,
    7562,
    27146,
    114729,
    77824,
    96744,
    15547,
    78288,
    118385,
    46847,
    92017,
    83981
]).

%% Ed25519 base point y coordinate (4/5 mod p).
% local
% -spec ed_by() -> field().
ed_by() ->
    al_vec([
    26200,
    78643,
    104857,
    52428,
    26214,
    78643,
    104857,
    52428,
    26214,
    78643,
    104857,
    52428,
    26214,
    78643,
    104857
]).

%% RFC 8032 square root of -1, used when the first root candidate has the opposite square.
% local
% -spec ed_sqrt_minus_one() -> field().
ed_sqrt_minus_one() ->
    al_vec([
    41136,
    107783,
    100041,
    71837,
    65095,
    13673,
    68704,
    85598,
    130007,
    19614,
    54080,
    123237,
    64541,
    74754,
    44556
]).

%% Compute v^((p-5)/8) using 251 squares and 11 general products.
% local
% -spec ed_pow22523(field()) -> field().
ed_pow22523(V) ->
    fp_mul(fp_squares(al_car(fp_chain250(V)), 2), V).

%% Ed25519 base point x coordinate.
% local
% -spec ed_bx() -> field().
ed_bx() ->
    al_vec([
    120090,
    18322,
    101208,
    22826,
    23163,
    66729,
    45853,
    47314,
    120540,
    71934,
    10552,
    32728,
    55013,
    112286,
    34212
]).

%% Ed25519 base point in extended coordinates (x, y, z, t).
% local
% -spec ed_b() -> list(field()).
ed_b() ->
    [ed_bx(), ed_by(), fp_small(1), fp_mul(ed_bx(), ed_by())].

%% Ed25519 identity point.
% local
% -spec ed_identity() -> list(field()).
ed_identity() ->
    [fp_small(0), fp_small(1), fp_small(1), fp_small(0)].

%% Ed25519 extended point addition.
% local
% -spec ed_point_add(list(field()), list(field())) -> list(field()).
ed_point_add(P1, P2) ->
    X1 = al_nth(0, P1),
    Y1 = al_nth(1, P1),
    Z1 = al_nth(2, P1),
    T1 = al_nth(3, P1),
    X2 = al_nth(0, P2),
    Y2 = al_nth(1, P2),
    Z2 = al_nth(2, P2),
    T2 = al_nth(3, P2),
    A = fp_mul(fp_sub(Y1, X1), fp_sub(Y2, X2)),
    B = fp_mul(fp_add(Y1, X1), fp_add(Y2, X2)),
    C = fp_mul(ed_d2(), fp_mul(T1, T2)),
    Zz = fp_mul(Z1, Z2),
    Dd = fp_add(Zz, Zz),
    E = fp_sub(B, A),
    F = fp_sub(Dd, C),
    G = fp_add(Dd, C),
    Hv = fp_add(B, A),
    X3 = fp_mul(E, F),
    Y3 = fp_mul(G, Hv),
    T3 = fp_mul(E, Hv),
    Z3 = fp_mul(F, G),
    [X3, Y3, Z3, T3].

%% Double an extended Edwards point (a = -1) using four squares and four products.
% local
% -spec ed_point_double(list(field())) -> list(field()).
ed_point_double(P) ->
    X = al_nth(0, P),
    Y = al_nth(1, P),
    Z = al_nth(2, P),
    A = fp_square(X),
    B = fp_square(Y),
    Z2 = fp_square(Z),
    C = fp_add(Z2, Z2),
    D = fp_sub(fp_small(0), A),
    E = fp_sub(fp_sub(fp_square(fp_add(X, Y)), A), B),
    G = fp_add(D, B),
    F = fp_sub(G, C),
    H = fp_sub(D, B),
    [fp_mul(E, F), fp_mul(G, H), fp_mul(F, G), fp_mul(E, H)].

%% Copy the four 15-limb coordinates of one point into its 60-limb slot of a flat table.
% local
% -spec ed_table_store(list(integer()), list(field()), integer(), integer()) -> list(integer()).
ed_table_store(Tbl, Pt, Base, I) ->
    case (I =:= 60) of
        true -> Tbl;
        false ->
            Tbl_1 = al_put(Tbl, al_wrap((Base + I)), al_at(al_nth(al_wrap(al_div(I, 15)), Pt), al_mod(I, 15))),
            ed_table_store(Tbl_1, Pt, Base, al_wrap((I + 1)))
    end.

%% Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry.
% local
% -spec ed_table_fill(list(integer()), list(field()), list(field()), integer()) -> list(integer()).
ed_table_fill(Tbl, P, Prev, J) ->
    case (J =:= 16) of
        true -> Tbl;
        false ->
            Cur = case (J =:= 2) of
                true -> ed_point_double(P);
                false -> ed_point_add(Prev, P)
            end,
            Tbl_1 = ed_table_store(Tbl, Cur, al_wrap((J * 60)), 0),
            ed_table_fill(Tbl_1, P, Cur, al_wrap((J + 1)))
    end.

%% Precompute [0]P..[15]P as one 960-limb table for the radix-16 fixed-window multiplication.
% local
% -spec ed_table(list(field())) -> list(integer()).
ed_table(P) ->
    Tbl = ed_table_store(al_vec(lists:duplicate(960, 0)), ed_identity(), 0, 0),
    Tbl_1 = ed_table_store(Tbl, P, 60, 0),
    ed_table_fill(Tbl_1, P, P, 2).

%% Build all-ones/all-zero masks for a secret digit with arithmetic only, so no entry choice branches.
% local
% -spec ed_digit_masks(integer(), list(integer()), integer()) -> list(integer()).
ed_digit_masks(Digit, M, J) ->
    case (J =:= 16) of
        true -> M;
        false ->
            M_1 = al_put(M, J, al_wrap((0 - ((al_wrap(((J bxor Digit) - 1)) bsr 8) band 1)))),
            ed_digit_masks(Digit, M_1, al_wrap((J + 1)))
    end.

%% OR one limb of every table entry under its mask; all sixteen entries are read for every digit.
% local
% -spec ed_table_limb(list(integer()), list(integer()), integer(), integer(), integer()) -> integer().
ed_table_limb(Tbl, Masks, Off, J, Acc) ->
    case (J =:= 16) of
        true -> Acc;
        false ->
            ed_table_limb(
                Tbl,
                Masks,
                al_wrap((Off + 60)),
                al_wrap((J + 1)),
                (Acc bor (al_at(Masks, J) band al_at(Tbl, Off)))
            )
    end.

%% Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index.
% local
% -spec ed_table_coord(list(integer()), list(integer()) | nil, integer(), integer(), list(integer()), integer()) -> field().
ed_table_coord(Tbl, Masks, Digit, C, V, I) ->
    case (I =:= 15) of
        true -> V;
        false ->
            Off = al_wrap((al_wrap((C * 15)) + I)),
            X = case (Masks =:= nil orelse Masks =:= []) of
                true -> al_at(Tbl, al_wrap((al_wrap((Digit * 60)) + Off)));
                false -> ed_table_limb(Tbl, Masks, Off, 0, 0)
            end,
            V_1 = al_put(V, I, X),
            ed_table_coord(Tbl, Masks, Digit, C, V_1, al_wrap((I + 1)))
    end.

%% Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index.
% local
% -spec ed_table_entry(list(integer()), integer(), boolean()) -> list(field()).
ed_table_entry(Tbl, Digit, Secret) ->
    Masks = case al_truthy(Secret) of
        true -> ed_digit_masks(Digit, al_vec(lists:duplicate(16, 0)), 0);
        false -> nil
    end,
    [
        ed_table_coord(Tbl, Masks, Digit, 0, al_vec(lists:duplicate(15, 0)), 0),
        ed_table_coord(Tbl, Masks, Digit, 1, al_vec(lists:duplicate(15, 0)), 0),
        ed_table_coord(Tbl, Masks, Digit, 2, al_vec(lists:duplicate(15, 0)), 0),
        ed_table_coord(Tbl, Masks, Digit, 3, al_vec(lists:duplicate(15, 0)), 0)
    ].

%% Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar.
% local
% -spec ed_window_loop(string(), list(integer()), boolean(), integer(), list(field())) -> list(field()).
ed_window_loop(Scalar, Tbl, Secret, W, Acc) ->
    case (W < 0) of
        true -> Acc;
        false ->
            D = ((al_at(Scalar, (W bsr 1)) bsr (al_wrap(((W band 1) bsl 2)) band 63)) band 15),
            Acc_1 = ed_point_double(ed_point_double(ed_point_double(ed_point_double(Acc)))),
            ed_window_loop(
                Scalar,
                Tbl,
                Secret,
                al_wrap((W - 1)),
                ed_point_add(Acc_1, ed_table_entry(Tbl, D, Secret))
            )
    end.

%% Multiply by a 32-byte little-endian scalar; secret scalars run the same operations for every value.
% local
% -spec ed_scalarmult(string(), list(integer()), boolean()) -> list(field()).
ed_scalarmult(Scalar, Tbl, Secret) ->
    ed_window_loop(Scalar, Tbl, Secret, 63, ed_identity()).

%% The masked and direct table walks must agree, including the all-ones digit and [L]B = identity.
% local
% -spec ed_window_self_check() -> boolean().
ed_window_self_check() ->
    Tbl = ed_table(ed_b()),
    K = (bytes_u64(-1) ++ bytes_u64(81985529216486895) ++ zero_bytes(15) ++ bytes_byte(15)),
    Lb = decimal_to_le32("7237005577332262213973186563042994240857116359379907606001950938285454250989"),
    ((ed_encode_point(ed_scalarmult(K, Tbl, true)) =:= ed_encode_point(ed_scalarmult(K, Tbl, nil))) andalso
        (ed_encode_point(ed_scalarmult(Lb, Tbl, true)) =:= ed_encode_point(ed_identity()))).

%% Encode Ed25519 point to 32 bytes.
% local
% -spec ed_encode_point(list(field())) -> string().
ed_encode_point(Pt) ->
    X = al_nth(0, Pt),
    Y = al_nth(1, Pt),
    Z = al_nth(2, Pt),
    Zi = fp_inv(Z),
    Xn = fp_to_bytes(fp_mul(X, Zi)),
    Yn = fp_mul(Y, Zi),
    Enc = fp_to_bytes(Yn),
    case ((al_at(Xn, 0) band 1) =:= 1) of
        true -> (al_sub(Enc, 0, 31) ++ bytes_byte((al_at(Enc, 31) bor 128)));
        false -> Enc
    end.

%% Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding.
% local
% -spec ed_decode_point(string()) -> list(field()) | nil.
ed_decode_point(S) ->
    RawY = (al_sub(S, 0, 31) ++ bytes_byte((al_at(S, 31) band 127))),
    Y = fp_load(RawY, 0, al_vec(lists:duplicate(15, 0))),
    XSign = (al_at(S, 31) band 128),
    case (not (RawY =:= fp_to_bytes(Y))) of
        true -> nil;
        false ->
            Y2 = fp_mul(Y, Y),
            Num = fp_sub(Y2, fp_small(1)),
            Den = fp_add(fp_mul(ed_d(), Y2), fp_small(1)),
            V2 = fp_mul(Den, Den),
            V3 = fp_mul(V2, Den),
            V7 = fp_mul(fp_mul(V3, V3), Den),
            X = fp_mul(fp_mul(Num, V3), ed_pow22523(fp_mul(Num, V7))),
            Check = fp_mul(Den, fp_mul(X, X)),
            X_1 = case al_truthy(fp_eq(Check, Num)) of
                true -> X;
                false -> case al_truthy(fp_eq(Check, fp_sub(fp_small(0), Num))) of
                    true -> fp_mul(X, ed_sqrt_minus_one());
                    false -> nil
                end
            end,
            case (X_1 =:= nil orelse X_1 =:= []) of
                true -> nil;
                false -> case (al_truthy(fp_eq(X_1, fp_small(0))) andalso (not (XSign == 0))) of
                    true -> nil;
                    false -> X_2 = case (((al_at(fp_to_bytes(X_1), 0) band 1) =:= 0) andalso (not (XSign == 0))) of
                        true -> fp_sub(fp_small(0), X_1);
                        false -> case (((al_at(fp_to_bytes(X_1), 0) band 1) =:= 1) andalso (XSign == 0)) of
                            true -> fp_sub(fp_small(0), X_1);
                            false -> X_1
                        end
                    end,
                    [X_2, Y, fp_small(1), fp_mul(X_2, Y)]
                end
            end
    end.

%% Expand Ed25519 secret: returns (cons scalar prefix).
% local
% -spec ed_expand_secret(string()) -> {string(), string()}.
ed_expand_secret(Seed) ->
    H = sha512(Seed),
    ABytes = al_sub(H, 0, 32),
    B0 = (al_at(ABytes, 0) band 248),
    B31 = ((al_at(ABytes, 31) band 63) bor 64),
    A = (bytes_byte(B0) ++ al_sub(ABytes, 1, 31) ++ bytes_byte(B31)),
    al_cons(A, al_sub(H, 32, 64)).

%% Compute Ed25519 public key from seed with the constant-time base-point multiplication.
% local
% -spec ed25519_pubkey(string()) -> string().
ed25519_pubkey(Seed) ->
    Expanded = ed_expand_secret(Seed),
    A = al_car(Expanded),
    ed_encode_point(ed_scalarmult(A, ed_table(ed_b()), true)).

%% Reduce the 64-byte little-endian hash modulo the group order.
% local
% -spec ed_hash_to_scalar(string()) -> string().
ed_hash_to_scalar(H) ->
    decimal_to_le32(al_str(al_mod((al_int(le32_decimal(al_sub(H, 0, 32))) + (115792089237316195423570985008687907853269984665640564039457584007913129639936 * al_int(le32_decimal(al_sub(H, 32, 64))))), 7237005577332262213973186563042994240857116359379907606001950938285454250989))).

%% Sign a message with Ed25519 (returns 64-byte signature). Both secret scalar multiplications
%% share one base-point table and use the masked fixed-window lookup, so no table read depends on a key bit.
% -spec ed25519_sign(string(), string()) -> string().
ed25519_sign(Seed, Msg) ->
    case (not (al_len(Seed) =:= 32)) of
        true -> error("Ed25519 requires a 32-byte seed");
        false ->
            Expanded = ed_expand_secret(Seed),
            A = al_car(Expanded),
            Prefix = al_cdr(Expanded),
            Btbl = ed_table(ed_b()),
            Pub = ed_encode_point(ed_scalarmult(A, Btbl, true)),
            RHash = sha512((Prefix ++ Msg)),
            RSc = ed_hash_to_scalar(RHash),
            REnc = ed_encode_point(ed_scalarmult(RSc, Btbl, true)),
            KHash = sha512((REnc ++ Pub ++ Msg)),
            K = ed_hash_to_scalar(KHash),
            Sv = decimal_to_le32(al_str(al_mod((al_int(le32_decimal(RSc)) + (al_int(le32_decimal(K)) * al_int(le32_decimal(A)))), 7237005577332262213973186563042994240857116359379907606001950938285454250989))),
            (REnc ++ Sv)
    end.

%% Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding.
% local
% -spec ed_small_order(list(field())) -> boolean().
ed_small_order(P) ->
    Q = ed_point_double(P),
    Q_1 = ed_point_double(Q),
    Q_2 = ed_point_double(Q_1),
    case al_truthy(fp_eq(al_nth(0, Q_2), fp_small(0))) of
        true ->
            fp_eq(al_nth(1, Q_2), al_nth(2, Q_2));
        false -> nil
    end.

%% Compare two extended points projectively without computing two field inverses.
% local
% -spec ed_point_eq(list(field()), list(field())) -> boolean().
ed_point_eq(A, B) ->
    Az = al_nth(2, A),
    Bz = al_nth(2, B),
    case al_truthy(fp_eq(fp_mul(al_nth(0, A), Bz), fp_mul(al_nth(0, B), Az))) of
        true ->
            fp_eq(fp_mul(al_nth(1, A), Bz), fp_mul(al_nth(1, B), Az));
        false -> nil
    end.

%% Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
% -spec ed25519_verify(string(), string(), string()) -> boolean().
ed25519_verify(Pub, Msg, Sig) ->
    case ((not (al_len(Pub) =:= 32)) orelse (not (al_len(Sig) =:= 64))) of
        true -> nil;
        false ->
            Sv = al_sub(Sig, 32, 64),
            case (al_int(le32_decimal(Sv)) >= 7237005577332262213973186563042994240857116359379907606001950938285454250989) of
                true -> nil;
                false ->
                    RBytes = al_sub(Sig, 0, 32),
                    R = ed_decode_point(RBytes),
                    A = ed_decode_point(Pub),
                    case ((R =:= nil orelse R =:= []) orelse
                        (A =:= nil orelse A =:= []) orelse
                        al_truthy(ed_small_order(R)) orelse
                        al_truthy(ed_small_order(A))) of
                        true -> nil;
                        false ->
                            K = ed_hash_to_scalar(sha512((RBytes ++ Pub ++ Msg))),
                            Sb = ed_scalarmult(Sv, ed_table(ed_b()), nil),
                            Ka = ed_scalarmult(K, ed_table(A), nil),
                            ed_point_eq(Sb, ed_point_add(R, Ka))
                    end
            end
    end.

%% Multiply a nonnegative decimal string by 256 and add one byte using fixnum digits.
% local
% -spec decimal_mul_byte_loop(string(), integer(), integer(), string()) -> string().
decimal_mul_byte_loop(S, I, Carry, Acc) ->
    case (I < 0) of
        true ->
            case (Carry =:= 0) of
                true -> Acc;
                false -> (al_str(Carry) ++ Acc)
            end;
        false ->
            V = al_wrap((al_wrap((al_wrap((al_at(S, I) - 48)) * 256)) + Carry)),
            Digit = al_mod(V, 10),
            decimal_mul_byte_loop(
                S,
                al_wrap((I - 1)),
                al_wrap(al_div(V, 10)),
                (bytes_byte(al_wrap((48 + Digit))) ++ Acc)
            )
    end.

%% Decode bytes to a decimal string so arbitrary integers never cross a typed boundary.
% local
% -spec be_to_decimal_loop(string(), integer(), string()) -> string().
be_to_decimal_loop(S, I, V) ->
    case (I >= al_len(S)) of
        true -> V;
        false ->
            be_to_decimal_loop(
                S,
                al_wrap((I + 1)),
                decimal_mul_byte_loop(V, al_wrap((al_len(V) - 1)), al_at(S, I), "")
            )
    end.

%% Emit fixed-width bytes while carrying the exact value as a decimal string.
% local
% -spec int_string_to_be_loop(string(), integer(), list(string())) -> string().
int_string_to_be_loop(V, N, Acc) ->
    case (N =:= 0) of
        true -> bytes_concat(Acc);
        false ->
            Number = al_int(V),
            int_string_to_be_loop(
                al_str(al_div(Number, 256)),
                al_wrap((N - 1)),
                al_cons(bytes_byte(al_int(al_mod(Number, 256))), Acc)
            )
    end.

%% Count significant bits while carrying the exact value as decimal text.
% local
% -spec int_bit_length(string(), integer()) -> integer().
int_bit_length(V, N) ->
    Number = al_int(V),
    case (Number == 0) of
        true -> N;
        false -> int_bit_length(al_str(al_div(Number, 2)), al_wrap((N + 1)))
    end.

%% Binary modular exponentiation with exact state serialized across recursive calls.
% local
% -spec mod_pow_loop(string(), string(), string(), string()) -> string().
mod_pow_loop(BaseStr, ExpStr, MStr, AccStr) ->
    Base = al_int(BaseStr),
    Exp = al_int(ExpStr),
    M = al_int(MStr),
    Acc = al_int(AccStr),
    case (Exp == 0) of
        true -> AccStr;
        false ->
            mod_pow_loop(
                al_str(al_mod((Base * Base), M)),
                al_str(al_div(Exp, 2)),
                MStr,
                al_str(case (al_mod(Exp, 2) == 1) of
                    true -> al_mod((Acc * Base), M);
                    false -> Acc
                end)
            )
    end.

make_p256point(X, Y, Z) -> #p256point{x = X, y = Y, z = Z}.
p256point_p(X) -> is_record(X, p256point).
p256point_x(#p256point{x = Val}) -> Val.
p256point_with_x(Rec, Val) -> Rec#p256point{x = Val}.
p256point_y(#p256point{y = Val}) -> Val.
p256point_with_y(Rec, Val) -> Rec#p256point{y = Val}.
p256point_z(#p256point{z = Val}) -> Val.
p256point_with_z(Rec, Val) -> Rec#p256point{z = Val}.

%% Return the P-256 identity point.
% local
% -spec p256_infinity() -> p256point().
p256_infinity() ->
    make_p256point("0", "1", "0").

%% Double a Jacobian point using the a=-3 formulas from SEC 1.
% local
% -spec p256_double(p256point()) -> p256point().
p256_double(P) ->
    Y = al_int(p256point_y(P)),
    Z = al_int(p256point_z(P)),
    case ((Z == 0) orelse (Y == 0)) of
        true -> p256_infinity();
        false ->
            Pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951,
            X = al_int(p256point_x(P)),
            Yy = al_mod((Y * Y), Pp),
            Yyyy = al_mod((Yy * Yy), Pp),
            Zz = al_mod((Z * Z), Pp),
            S = al_mod((4 * (X * Yy)), Pp),
            M = al_mod((3 * (al_mod((X - Zz), Pp) * al_mod((X + Zz), Pp))), Pp),
            Nx = al_mod(((M * M) - (2 * S)), Pp),
            Ny = al_mod(((M * al_mod((S - Nx), Pp)) - (8 * Yyyy)), Pp),
            Nz = al_mod((2 * (Y * Z)), Pp),
            make_p256point(al_str(Nx), al_str(Ny), al_str(Nz))
    end.

%% Add two Jacobian points, handling identity, equality and opposite points explicitly.
% local
% -spec p256_add(p256point(), p256point()) -> p256point().
p256_add(P, Q) ->
    Pz = al_int(p256point_z(P)),
    Qz = al_int(p256point_z(Q)),
    case (Pz == 0) of
        true -> Q;
        false -> case (Qz == 0) of
            true -> P;
            false -> Pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951,
            Z1z1 = al_mod((Pz * Pz), Pp),
            Z2z2 = al_mod((Qz * Qz), Pp),
            U1 = al_mod((al_int(p256point_x(P)) * Z2z2), Pp),
            U2 = al_mod((al_int(p256point_x(Q)) * Z1z1), Pp),
            S1 = al_mod((al_int(p256point_y(P)) * (Qz * Z2z2)), Pp),
            S2 = al_mod((al_int(p256point_y(Q)) * (Pz * Z1z1)), Pp),
            case (U1 == U2) of
                true ->
                    case (S1 == S2) of
                        true -> p256_double(P);
                        false -> p256_infinity()
                    end;
                false ->
                    H = al_mod((U2 - U1), Pp),
                    R = al_mod((S2 - S1), Pp),
                    Hh = al_mod((H * H), Pp),
                    Hhh = al_mod((H * Hh), Pp),
                    V = al_mod((U1 * Hh), Pp),
                    Nx = al_mod((((R * R) - Hhh) - (2 * V)), Pp),
                    Ny = al_mod(((R * al_mod((V - Nx), Pp)) - (S1 * Hhh)), Pp),
                    Nz = al_mod((H * (Pz * Qz)), Pp),
                    make_p256point(al_str(Nx), al_str(Ny), al_str(Nz))
            end
        end
    end.

%% Multiply a public P-256 point with double-and-add using a serialized scalar.
% local
% -spec p256_mul_loop(string(), p256point(), p256point()) -> p256point().
p256_mul_loop(KStr, P, Acc) ->
    K = al_int(KStr),
    case (K == 0) of
        true -> Acc;
        false ->
            p256_mul_loop(
                al_str(al_div(K, 2)),
                p256_double(P),
                case (al_mod(K, 2) == 1) of
                    true -> p256_add(Acc, P);
                    false -> Acc
                end
            )
    end.

%% Convert a non-infinity Jacobian x coordinate to serialized affine form.
% local
% -spec p256_affine_x(p256point()) -> string().
p256_affine_x(P) ->
    Pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951,
    Zi = al_int(mod_pow_loop(al_str(al_mod(al_int(p256point_z(P)), Pp)), al_str((Pp - 2)), al_str(Pp), "1")),
    Zi2 = al_mod((Zi * Zi), Pp),
    al_str(al_mod((al_int(p256point_x(P)) * Zi2), Pp)).

%% Validate and decode an uncompressed SEC1 P-256 public point.
% local
% -spec p256_decode_public(string()) -> p256point() | nil.
p256_decode_public(Wire) ->
    case ((not (al_len(Wire) =:= 65)) orelse (not (al_at(Wire, 0) =:= 4))) of
        true -> nil;
        false ->
            Pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951,
            X = al_int(be_to_decimal_loop(al_sub(Wire, 1, 33), 0, "0")),
            Y = al_int(be_to_decimal_loop(al_sub(Wire, 33, 65), 0, "0")),
            case ((X >= Pp) orelse
                (Y >= Pp) orelse
                (not (al_mod((Y * Y), Pp) == al_mod(((((X * X) * X) - (3 * X)) + 41058363725152142129326129780047268409114441015993725554835256314039467401291), Pp)))) of
                true -> nil;
                false -> make_p256point(al_str(X), al_str(Y), "1")
            end
    end.

%% Parse one canonical positive DER INTEGER and return its value and next offset.
% local
% -spec der_positive_integer(string(), integer(), integer()) -> {string(), integer()} | nil.
der_positive_integer(S, Off, End) ->
    case ((al_wrap((Off + 2)) > End) orelse (not (al_at(S, Off) =:= 2))) of
        true -> nil;
        false ->
            N = al_at(S, al_wrap((Off + 1))),
            Start = al_wrap((Off + 2)),
            Next = al_wrap((Start + N)),
            case ((N =:= 0) orelse
                (N >= 128) orelse
                (Next > End) orelse
                (not ((al_at(S, Start) band 128) =:= 0)) orelse
                ((N > 1) andalso
                    (al_at(S, Start) =:= 0) andalso
                    ((al_at(S, al_wrap((Start + 1))) band 128) =:= 0))) of
                true -> nil;
                false -> al_cons(al_str(al_int(be_to_decimal_loop(al_sub(S, Start, Next), 0, "0"))), Next)
            end
    end.

%% Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s.
% local
% -spec ecdsa_der_rs(string()) -> {string(), string()} | nil.
ecdsa_der_rs(Sig) ->
    case ((al_len(Sig) < 6) orelse
        (not (al_at(Sig, 0) =:= 48)) orelse
        (not (al_at(Sig, 1) =:= al_wrap((al_len(Sig) - 2)))) orelse
        (al_len(Sig) >= 128)) of
        true -> nil;
        false ->
            R = der_positive_integer(Sig, 2, al_len(Sig)),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false ->
                    S = der_positive_integer(Sig, al_cdr(R), al_len(Sig)),
                    case ((S =:= nil orelse S =:= []) orelse (not (al_cdr(S) =:= al_len(Sig)))) of
                        true -> nil;
                        false -> al_cons(al_car(R), al_car(S))
                    end
            end
    end.

%% Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
% -spec ecdsa_p256_verify(string(), string(), string()) -> boolean().
ecdsa_p256_verify(PublicKey, Msg, Signature) ->
    Q = p256_decode_public(PublicKey),
    Rs = ecdsa_der_rs(Signature),
    case ((Q =:= nil orelse Q =:= []) orelse (Rs =:= nil orelse Rs =:= [])) of
        true -> nil;
        false ->
            Pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369,
            R = al_int(al_car(Rs)),
            S = al_int(al_cdr(Rs)),
            case ((R =< 0) orelse (R >= Pn) orelse (S =< 0) orelse (S >= Pn)) of
                true -> nil;
                false ->
                    W = al_int(mod_pow_loop(al_str(al_mod(S, Pn)), al_str((Pn - 2)), al_str(Pn), "1")),
                    Z = al_int(be_to_decimal_loop(sha256(Msg), 0, "0")),
                    U1 = al_mod((Z * W), Pn),
                    U2 = al_mod((R * W), Pn),
                    G = make_p256point(
                        "48439561293906451759052585252797914202762949526041747995844080717082404635286",
                        "36134250956749795798585127919587881956611106672985015071877198253568414405109",
                        "1"
                    ),
                    Rpoint = p256_add(
                        p256_mul_loop(al_str(U1), G, p256_infinity()),
                        p256_mul_loop(al_str(U2), Q, p256_infinity())
                    ),
                    ((not (al_int(p256point_z(Rpoint)) == 0)) andalso
                        (al_mod(al_int(p256_affine_x(Rpoint)), Pn) == R))
            end
    end.

%% The NIST P-256 base point G in Jacobian form.
% local
% -spec p256_generator() -> p256point().
p256_generator() ->
    make_p256point(
        "48439561293906451759052585252797914202762949526041747995844080717082404635286",
        "36134250956749795798585127919587881956611106672985015071877198253568414405109",
        "1"
    ).

%% Montgomery ladder over the 33-byte big-endian scalar kb from bit i down to 0, keeping r1 = r0 + G.
%% Each step performs exactly one add and one double whatever the bit, so the step sequence is fixed.
% local
% -spec p256_ladder(string(), integer(), p256point(), p256point()) -> p256point().
p256_ladder(Kb, I, R0, R1) ->
    case (I < 0) of
        true -> R0;
        false ->
            Bit = ((al_at(Kb, al_wrap((32 - (I bsr 3)))) bsr ((I band 7) band 63)) band 1),
            Sum = p256_add(R0, R1),
            Dbl = p256_double(
                case (Bit =:= 1) of
                    true -> R1;
                    false -> R0
                end
            ),
            case (Bit =:= 1) of
                true -> p256_ladder(Kb, al_wrap((I - 1)), Sum, Dbl);
                false -> p256_ladder(Kb, al_wrap((I - 1)), Dbl, Sum)
            end
    end.

%% Multiply G by a secret scalar 1 <= k < n given as 32 bytes. k + n (or k + 2n) lies in [2^256, 2^257) and is
%% congruent to k, so every signature runs 257 ladder steps whatever the leading zero bits of k (n is the order).
% local
% -spec p256_mul_base_secret(string()) -> p256point().
p256_mul_base_secret(Kb) ->
    Pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369,
    K1 = (al_int(be_to_decimal_loop(Kb, 0, "0")) + Pn),
    K2 = case (K1 < 115792089237316195423570985008687907853269984665640564039457584007913129639936) of
        true -> (K1 + Pn);
        false -> K1
    end,
    p256_ladder(
        int_string_to_be_loop(al_str(K2), 33, nil),
        255,
        p256_generator(),
        p256_double(p256_generator())
    ).

%% Encode a non-infinity Jacobian point as an uncompressed 65-byte SEC1 point (p is the field prime).
% local
% -spec p256_encode_affine(p256point()) -> string().
p256_encode_affine(P) ->
    Pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951,
    Zi = al_int(mod_pow_loop(al_str(al_mod(al_int(p256point_z(P)), Pp)), al_str((Pp - 2)), al_str(Pp), "1")),
    Zi2 = al_mod((Zi * Zi), Pp),
    Zi3 = al_mod((Zi2 * Zi), Pp),
    (bytes_byte(4) ++ int_string_to_be_loop(al_str(al_mod((al_int(p256point_x(P)) * Zi2), Pp)), 32, nil) ++ int_string_to_be_loop(al_str(al_mod((al_int(p256point_y(P)) * Zi3), Pp)), 32, nil)).

%% A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n.
% local
% -spec p256_scalar_ok(string()) -> boolean().
p256_scalar_ok(D) ->
    case (al_len(D) =:= 32) of
        true ->
            begin
                V = al_int(be_to_decimal_loop(D, 0, "0")),
                ((V > 0) andalso
                    (V < 115792089210356248762697446949407573529996955224135760342422259061068512044369))
            end;
        false -> nil
    end.

%% Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
% -spec ecdsa_p256_public_key(string()) -> string() | nil.
ecdsa_p256_public_key(PrivateKey) ->
    case (not al_truthy(p256_scalar_ok(PrivateKey))) of
        true -> nil;
        false -> p256_encode_affine(p256_mul_base_secret(PrivateKey))
    end.

%% Minimal positive DER INTEGER for a 32-byte unsigned big-endian value (zero bytes stripped from i).
% local
% -spec der_uint32_bytes(string(), integer()) -> string().
der_uint32_bytes(V, I) ->
    case ((I < 31) andalso (al_at(V, I) =:= 0)) of
        true -> der_uint32_bytes(V, al_wrap((I + 1)));
        false -> case (al_at(V, I) >= 128) of
            true -> der_wrap(2, (bytes_byte(0) ++ al_sub(V, I, 32)));
            false -> der_wrap(2, al_sub(V, I, 32))
        end
    end.

%% One ECDSA attempt with nonce bytes kb (1 <= k < n): DER ECDSA-Sig-Value, or nil if r or s is zero.
% local
% -spec ecdsa_p256_sign_with(string(), string(), string()) -> string() | nil.
ecdsa_p256_sign_with(DBytes, ZBytes, Kb) ->
    Pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369,
    D = al_int(be_to_decimal_loop(DBytes, 0, "0")),
    Z = al_int(be_to_decimal_loop(ZBytes, 0, "0")),
    K = al_int(be_to_decimal_loop(Kb, 0, "0")),
    R = al_mod(al_int(p256_affine_x(p256_mul_base_secret(Kb))), Pn),
    S = al_mod((al_int(mod_pow_loop(al_str(al_mod(K, Pn)), al_str((Pn - 2)), al_str(Pn), "1")) * (Z + (R * D))), Pn),
    case ((R == 0) orelse (S == 0)) of
        true -> nil;
        false -> der_seq((der_uint32_bytes(int_string_to_be_loop(al_str(R), 32, nil), 0) ++ der_uint32_bytes(int_string_to_be_loop(al_str(S), 32, nil), 0)))
    end.

%% RFC 6979 3.2 step h for qlen = hlen = 256: T = V = HMAC_K(V); sign when 1 <= T < n and r, s are
%% nonzero, else K = HMAC_K(V || 0x00), V = HMAC_K(V) and retry (bounded; failure is astronomically rare).
% local
% -spec ecdsa_rfc6979_loop(string(), string(), string(), string(), integer()) -> string() | nil.
ecdsa_rfc6979_loop(D, Z, Kk, V0, Tries) ->
    case (Tries =< 0) of
        true -> nil;
        false ->
            V = hmac_sha256(Kk, V0),
            Sig = case al_truthy(p256_scalar_ok(V)) of
                true -> ecdsa_p256_sign_with(D, Z, V);
                false -> nil
            end,
            case (not (Sig =:= nil orelse Sig =:= [])) of
                true -> Sig;
                false ->
                    Kk2 = hmac_sha256(Kk, (V ++ bytes_byte(0))),
                    ecdsa_rfc6979_loop(D, Z, Kk2, hmac_sha256(Kk2, V), al_wrap((Tries - 1)))
            end
    end.

%% Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
%% outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
% -spec ecdsa_p256_sign(string(), string()) -> string() | nil.
ecdsa_p256_sign(PrivateKey, Msg) ->
    case (not al_truthy(p256_scalar_ok(PrivateKey))) of
        true -> nil;
        false ->
            H1 = int_string_to_be_loop(
                al_str(al_mod(al_int(be_to_decimal_loop(sha256(Msg), 0, "0")), 115792089210356248762697446949407573529996955224135760342422259061068512044369)),
                32,
                nil
            ),
            One = bytes_u64(72340172838076673),
            V0 = (One ++ One ++ One ++ One),
            K1 = hmac_sha256(zero_bytes(32), (V0 ++ bytes_byte(0) ++ PrivateKey ++ H1)),
            V1 = hmac_sha256(K1, V0),
            K2 = hmac_sha256(K1, (V1 ++ bytes_byte(1) ++ PrivateKey ++ H1)),
            ecdsa_rfc6979_loop(PrivateKey, H1, K2, hmac_sha256(K2, V1), 64)
    end.

%% DER OID value octets for id-ecPublicKey (1.2.840.10045.2.1).
% local
% -spec oid_ec_public_key() -> string().
oid_ec_public_key() ->
    (bytes_byte(42) ++ bytes_byte(134) ++ bytes_byte(72) ++ bytes_byte(206) ++ bytes_byte(61) ++ bytes_byte(2) ++ bytes_byte(1)).

%% DER OID value octets for prime256v1 / secp256r1 (1.2.840.10045.3.1.7).
% local
% -spec oid_prime256v1() -> string().
oid_prime256v1() ->
    (bytes_byte(42) ++ bytes_byte(134) ++ bytes_byte(72) ++ bytes_byte(206) ++ bytes_byte(61) ++ bytes_byte(3) ++ bytes_byte(1) ++ bytes_byte(7)).

%% True when tlv is an OID TLV whose value octets equal oid.
% local
% -spec der_tlv_oid_is(string(), list(integer()) | nil, string()) -> boolean().
der_tlv_oid_is(Der, Tlv, Oid) ->
    ((not (Tlv =:= nil orelse Tlv =:= [])) andalso
        (al_nth(0, Tlv) =:= 6) andalso
        (al_sub(Der, al_nth(1, Tlv), al_nth(2, Tlv)) =:= Oid)).

%% Check optional ECPrivateKey [1] publicKey: absent, or a BIT STRING holding exactly d*G.
% local
% -spec sec1_public_ok(string(), list(integer()) | nil, integer(), string()) -> boolean().
sec1_public_ok(Der, Tlv, End, D) ->
    case (Tlv =:= nil orelse Tlv =:= []) of
        true -> true;
        false -> case ((not (al_nth(0, Tlv) =:= 161)) orelse (not (al_nth(3, Tlv) =:= End))) of
            true -> nil;
            false -> Bits = der_read_tlv(Der, al_nth(1, Tlv), al_nth(2, Tlv)),
            ((not (Bits =:= nil orelse Bits =:= [])) andalso
                (al_nth(0, Bits) =:= 3) andalso
                (al_nth(3, Bits) =:= al_nth(2, Tlv)) andalso
                (al_wrap((al_nth(2, Bits) - al_nth(1, Bits))) =:= 66) andalso
                (al_at(Der, al_nth(1, Bits)) =:= 0) andalso
                (al_sub(Der, al_wrap((al_nth(1, Bits) + 1)), al_nth(2, Bits)) =:= ecdsa_p256_public_key(D)))
        end
    end.

%% Parse a SEC 1 ECPrivateKey spanning der[start..end) on prime256v1: version 1, a 32-byte scalar in
%% [1, n), optional [0] curve (required unless curve-known) and optional [1] matching public key.
% local
% -spec parse_sec1_p256(string(), integer(), integer(), boolean()) -> string() | nil.
parse_sec1_p256(Der, Start, End, CurveKnown) ->
    Seq = der_read_tlv(Der, Start, End),
    OkSeq = ((not (Seq =:= nil orelse Seq =:= [])) andalso
        (al_nth(0, Seq) =:= 48) andalso
        (al_nth(3, Seq) =:= End)),
    Ver = case al_truthy(OkSeq) of
        true -> der_read_tlv(Der, al_nth(1, Seq), al_nth(2, Seq));
        false -> nil
    end,
    OkVer = ((not (Ver =:= nil orelse Ver =:= [])) andalso
        (al_nth(0, Ver) =:= 2) andalso
        (al_wrap((al_nth(2, Ver) - al_nth(1, Ver))) =:= 1) andalso
        (al_at(Der, al_nth(1, Ver)) =:= 1)),
    Key = case al_truthy(OkVer) of
        true -> der_read_tlv(Der, al_nth(3, Ver), al_nth(2, Seq));
        false -> nil
    end,
    case ((Key =:= nil orelse Key =:= []) orelse
        (not (al_nth(0, Key) =:= 4)) orelse
        (not (al_wrap((al_nth(2, Key) - al_nth(1, Key))) =:= 32))) of
        true -> nil;
        false ->
            D = al_sub(Der, al_nth(1, Key), al_nth(2, Key)),
            Stop = al_nth(2, Seq),
            AfterKey = al_nth(3, Key),
            T0 = case (AfterKey =:= Stop) of
                true -> nil;
                false -> der_read_tlv(Der, AfterKey, Stop)
            end,
            Params = case ((not (T0 =:= nil orelse T0 =:= [])) andalso (al_nth(0, T0) =:= 160)) of
                true -> T0;
                false -> nil
            end,
            AfterParams = case (Params =:= nil orelse Params =:= []) of
                true -> AfterKey;
                false -> al_nth(3, Params)
            end,
            T1 = case (AfterParams =:= Stop) of
                true -> nil;
                false -> der_read_tlv(Der, AfterParams, Stop)
            end,
            Curve = case (Params =:= nil orelse Params =:= []) of
                true -> nil;
                false -> der_read_tlv(Der, al_nth(1, Params), al_nth(2, Params))
            end,
            CurveOk = case (Params =:= nil orelse Params =:= []) of
                true -> CurveKnown;
                false ->
                    case al_truthy(der_tlv_oid_is(Der, Curve, oid_prime256v1())) of
                        true ->
                            (al_nth(3, Curve) =:= al_nth(2, Params));
                        false -> nil
                    end
            end,
            case (((AfterParams =:= Stop) orelse (not (T1 =:= nil orelse T1 =:= []))) andalso
                al_truthy(CurveOk) andalso
                al_truthy(p256_scalar_ok(D)) andalso
                al_truthy(sec1_public_ok(Der, T1, Stop, D))) of
                true -> D;
                false -> nil
            end
    end.

%% Parse a PKCS #8 PrivateKeyInfo for Ed25519 (32-byte CurvePrivateKey) or id-ecPublicKey on prime256v1.
% local
% -spec parse_pkcs8_key(string()) -> {atom(), string()} | nil.
parse_pkcs8_key(Der) ->
    Seq = der_read_tlv(Der, 0, al_len(Der)),
    OkSeq = ((not (Seq =:= nil orelse Seq =:= [])) andalso
        (al_nth(0, Seq) =:= 48) andalso
        (al_nth(3, Seq) =:= al_len(Der))),
    Ver = case al_truthy(OkSeq) of
        true -> der_read_tlv(Der, al_nth(1, Seq), al_nth(2, Seq));
        false -> nil
    end,
    OkVer = ((not (Ver =:= nil orelse Ver =:= [])) andalso
        (al_nth(0, Ver) =:= 2) andalso
        (al_wrap((al_nth(2, Ver) - al_nth(1, Ver))) =:= 1) andalso
        (al_at(Der, al_nth(1, Ver)) =< 1)),
    Alg = case al_truthy(OkVer) of
        true -> der_read_tlv(Der, al_nth(3, Ver), al_nth(2, Seq));
        false -> nil
    end,
    Oid = case ((Alg =:= nil orelse Alg =:= []) orelse (not (al_nth(0, Alg) =:= 48))) of
        true -> nil;
        false -> der_read_tlv(Der, al_nth(1, Alg), al_nth(2, Alg))
    end,
    Key = case (Oid =:= nil orelse Oid =:= []) of
        true -> nil;
        false -> der_read_tlv(Der, al_nth(3, Alg), al_nth(2, Seq))
    end,
    case ((Key =:= nil orelse Key =:= []) orelse (not (al_nth(0, Key) =:= 4))) of
        true -> nil;
        false -> case (al_truthy(der_tlv_oid_is(Der, Oid, (bytes_byte(43) ++ bytes_byte(101) ++ bytes_byte(112)))) andalso
            (al_nth(3, Oid) =:= al_nth(2, Alg))) of
            true -> Inner = der_read_tlv(Der, al_nth(1, Key), al_nth(2, Key)),
            case ((not (Inner =:= nil orelse Inner =:= [])) andalso
                (al_nth(0, Inner) =:= 4) andalso
                (al_nth(3, Inner) =:= al_nth(2, Key)) andalso
                (al_wrap((al_nth(2, Inner) - al_nth(1, Inner))) =:= 32)) of
                true -> al_cons(ed25519, al_sub(Der, al_nth(1, Inner), al_nth(2, Inner)));
                false -> nil
            end;
            false -> case al_truthy(der_tlv_oid_is(Der, Oid, oid_ec_public_key())) of
                true -> Curve = case (al_nth(3, Oid) =:= al_nth(2, Alg)) of
                    true -> nil;
                    false -> der_read_tlv(Der, al_nth(3, Oid), al_nth(2, Alg))
                end,
                case (al_truthy(der_tlv_oid_is(Der, Curve, oid_prime256v1())) andalso
                    (al_nth(3, Curve) =:= al_nth(2, Alg))) of
                    true ->
                        D = parse_sec1_p256(Der, al_nth(1, Key), al_nth(2, Key), true),
                        case (D =:= nil orelse D =:= []) of
                            true -> nil;
                            false -> al_cons(p256, D)
                        end;
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Base64-decode the body of the first PEM block labelled label, or nil if absent, unterminated or malformed.
% local
% -spec pem_block(string(), string()) -> string() | nil.
pem_block(Pem, Label) ->
    Begin = ("-----BEGIN " ++ Label ++ "-----"),
    Finish = ("-----END " ++ Label ++ "-----"),
    At = string_find(Pem, Begin, 0),
    case (At < 0) of
        true -> nil;
        false ->
            Body = al_wrap((At + al_len(Begin))),
            Stop = string_find(Pem, Finish, Body),
            case (Stop < 0) of
                true -> nil;
                false -> base64_decode_loop(al_sub(Pem, Body, Stop), 0, 0, 0, nil, nil)
            end
    end.

%% Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
%% (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
% -spec acr_tls_parse_ec_key(string()) -> {atom(), string()} | nil.
acr_tls_parse_ec_key(Pem) ->
    Sec1 = pem_block(Pem, "EC PRIVATE KEY"),
    case (not (Sec1 =:= nil orelse Sec1 =:= [])) of
        true ->
            D = parse_sec1_p256(Sec1, 0, al_len(Sec1), nil),
            case (D =:= nil orelse D =:= []) of
                true -> nil;
                false -> al_cons(p256, D)
            end;
        false ->
            Pk8 = pem_block(Pem, "PRIVATE KEY"),
            case (Pk8 =:= nil orelse Pk8 =:= []) of
                true -> nil;
                false -> parse_pkcs8_key(Pk8)
            end
    end.

%% Expand MGF1-SHA256 blocks until exactly mask-len bytes have been produced.
% local
% -spec mgf1_loop(string(), integer(), integer(), string()) -> string().
mgf1_loop(Seed, MaskLen, Counter, Acc) ->
    case (al_len(Acc) >= MaskLen) of
        true -> al_sub(Acc, 0, MaskLen);
        false -> mgf1_loop(Seed, MaskLen, al_wrap((Counter + 1)), (Acc ++ sha256((Seed ++ bytes_u32_be(Counter)))))
    end.

%% MGF1 with SHA-256.
% local
% -spec mgf1_sha256(string(), integer()) -> string().
mgf1_sha256(Seed, MaskLen) ->
    mgf1_loop(Seed, MaskLen, 0, "").

%% Require a run of zero bytes followed by the PSS 0x01 delimiter.
% local
% -spec pss_db_prefix_ok(string(), integer(), integer()) -> boolean().
pss_db_prefix_ok(Db, I, One) ->
    case (I =:= One) of
        true -> (al_at(Db, I) =:= 1);
        false -> case (not (al_at(Db, I) =:= 0)) of
            true -> nil;
            false -> pss_db_prefix_ok(Db, al_wrap((I + 1)), One)
        end
    end.

%% Recover a fixed-width RSA encoded message after checking signature range.
% local
% -spec rsa_recover(string(), integer(), string()) -> string() | nil.
rsa_recover(Modulus, Exponent, Signature) ->
    N = al_int(be_to_decimal_loop(Modulus, 0, "0")),
    S = al_int(be_to_decimal_loop(Signature, 0, "0")),
    K = al_len(Modulus),
    case ((K < 256) orelse
        (K > 512) orelse
        (not (al_len(Signature) =:= K)) orelse
        (Exponent =< 1) orelse
        ((Exponent band 1) =:= 0) orelse
        (S >= N) orelse
        (N == 0) orelse
        (al_mod(N, 2) == 0) orelse
        (not ((al_at(Modulus, 0) band 128) =:= 128))) of
        true -> nil;
        false -> int_string_to_be_loop(mod_pow_loop(al_str(al_mod(S, N)), al_str(Exponent), al_str(N), "1"), K, nil)
    end.

%% Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
% -spec rsa_pss_sha256_verify(string(), integer(), string(), string()) -> boolean().
rsa_pss_sha256_verify(Modulus, Exponent, Msg, Signature) ->
    Em = rsa_recover(Modulus, Exponent, Signature),
    case (Em =:= nil orelse Em =:= []) of
        true -> nil;
        false ->
            EmLen = al_len(Em),
            EmBits = al_wrap((int_bit_length(be_to_decimal_loop(Modulus, 0, "0"), 0) - 1)),
            Unused = al_wrap((al_wrap((EmLen * 8)) - EmBits)),
            DbLen = al_wrap((EmLen - 33)),
            case ((DbLen =< 32) orelse
                (Unused < 1) orelse
                (Unused > 8) orelse
                (not (al_at(Em, al_wrap((EmLen - 1))) =:= 188))) of
                true -> nil;
                false ->
                    Masked = al_sub(Em, 0, DbLen),
                    H = al_sub(Em, DbLen, al_wrap((EmLen - 1))),
                    Mask = mgf1_sha256(H, DbLen),
                    Db0 = bytes_xor(Masked, Mask),
                    TopMask = (255 bsr (Unused band 63)),
                    Db = (bytes_byte((al_at(Db0, 0) band TopMask)) ++ al_sub(Db0, 1, DbLen)),
                    One = al_wrap((DbLen - 33)),
                    Salt = al_sub(Db, al_wrap((DbLen - 32)), DbLen),
                    Hp = sha256((zero_bytes(8) ++ sha256(Msg) ++ Salt)),
                    case ((al_at(Masked, 0) band (TopMask bxor 255)) =:= 0) of
                        true ->
                            case al_truthy(pss_db_prefix_ok(Db, 0, One)) of true -> bytes_ct_eq(H, Hp); false -> nil end;
                        false -> nil
                    end
            end
    end.

%% Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
% -spec rsa_pkcs1_sha256_verify(string(), integer(), string(), string()) -> boolean().
rsa_pkcs1_sha256_verify(Modulus, Exponent, Msg, Signature) ->
    Em = rsa_recover(Modulus, Exponent, Signature),
    Prefix = (bytes_byte(48) ++ bytes_byte(49) ++ bytes_byte(48) ++ bytes_byte(13) ++ bytes_byte(6) ++ bytes_byte(9) ++ bytes_byte(96) ++ bytes_byte(134) ++ bytes_byte(72) ++ bytes_byte(1) ++ bytes_byte(101) ++ bytes_byte(3) ++ bytes_byte(4) ++ bytes_byte(2) ++ bytes_byte(1) ++ bytes_byte(5) ++ bytes_byte(0) ++ bytes_byte(4) ++ bytes_byte(32)),
    case (Em =:= nil orelse Em =:= []) of
        true -> nil;
        false ->
            Tail = (Prefix ++ sha256(Msg)),
            Sep = al_wrap((al_len(Em) - al_len(Tail))),
            PsEnd = al_wrap((Sep - 1)),
            case (PsEnd >= 10) of
                true ->
                    case (al_at(Em, 0) =:= 0) of
                        true ->
                            case (al_at(Em, 1) =:= 1) of
                                true ->
                                    case al_truthy(rsa_pkcs_padding_ok(Em, 2, PsEnd)) of
                                        true ->
                                            case (al_at(Em, PsEnd) =:= 0) of
                                                true ->
                                                    bytes_ct_eq(al_sub(Em, Sep, al_len(Em)), Tail);
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Check every PKCS1 v1.5 padding byte is 0xff.
% local
% -spec rsa_pkcs_padding_ok(string(), integer(), integer()) -> boolean().
rsa_pkcs_padding_ok(Em, I, End) ->
    case (I >= End) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_at(Em, I) =:= 255) of
                true ->
                    rsa_pkcs_padding_ok(Em, al_wrap((I + 1)), End);
                false -> nil
            end
    end.

%% DER encode length.
% local
% -spec der_length(integer()) -> string().
der_length(N) ->
    case (N < 128) of
        true -> bytes_byte(N);
        false -> case (N < 256) of
            true -> (bytes_byte(129) ++ bytes_byte(N));
            false -> (bytes_byte(130) ++ bytes_u16_be(N))
        end
    end.

%% DER wrap content with tag.
% local
% -spec der_wrap(integer(), string()) -> string().
der_wrap(Tag, Content) ->
    (bytes_byte(Tag) ++ der_length(al_len(Content)) ++ Content).

%% DER SEQUENCE.
% local
% -spec der_seq(string()) -> string().
der_seq(Content) ->
    der_wrap(48, Content).

%% DER BIT STRING with 0 unused bits.
% local
% -spec der_bitstring(string()) -> string().
der_bitstring(Content) ->
    der_wrap(3, (bytes_byte(0) ++ Content)).

%% Ed25519 OID: 1.3.101.112.
% local
% -spec ed25519_oid() -> string().
ed25519_oid() ->
    (bytes_byte(6) ++ bytes_byte(3) ++ bytes_byte(43) ++ bytes_byte(101) ++ bytes_byte(112)).

%% Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
% !caps: !fs-ro
% -spec acr_tls_self_signed_cert() -> {string(), string()}.
acr_tls_self_signed_cert() ->
    Seed = random32(),
    Pub = ed25519_pubkey(Seed),
    Version = der_wrap(160, der_wrap(2, bytes_byte(2))),
    Serial = der_wrap(2, bytes_byte(1)),
    SigAlg = der_seq(ed25519_oid()),
    CnOid = (bytes_byte(85) ++ bytes_byte(4) ++ bytes_byte(3)),
    Issuer = der_seq(der_wrap(49, der_seq((der_wrap(6, CnOid) ++ der_wrap(12, "alien"))))),
    Validity = der_seq((der_wrap(23, "240101000000Z") ++ der_wrap(23, "340101000000Z"))),
    Spki = der_seq((der_seq(ed25519_oid()) ++ der_bitstring(Pub))),
    Tbs = der_seq((Version ++ Serial ++ SigAlg ++ Issuer ++ Validity ++ Issuer ++ Spki)),
    Sig = ed25519_sign(Seed, Tbs),
    Cert = der_seq((Tbs ++ SigAlg ++ der_bitstring(Sig))),
    al_cons(Cert, Seed).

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

make_tlsconnection(Fd, Client, CKey, CIv, SKey, SIv, CSeq, SSeq, CSecret, SSecret, Meta) -> #tlsconnection{fd = Fd, client = Client, c_key = CKey, c_iv = CIv, s_key = SKey, s_iv = SIv, c_seq = CSeq, s_seq = SSeq, c_secret = CSecret, s_secret = SSecret, meta = Meta}.
tlsconnection_p(X) -> is_record(X, tlsconnection).
tlsconnection_fd(#tlsconnection{fd = Val}) -> Val.
tlsconnection_with_fd(Rec, Val) -> Rec#tlsconnection{fd = Val}.
tlsconnection_client(#tlsconnection{client = Val}) -> Val.
tlsconnection_with_client(Rec, Val) -> Rec#tlsconnection{client = Val}.
tlsconnection_c_key(#tlsconnection{c_key = Val}) -> Val.
tlsconnection_with_c_key(Rec, Val) -> Rec#tlsconnection{c_key = Val}.
tlsconnection_c_iv(#tlsconnection{c_iv = Val}) -> Val.
tlsconnection_with_c_iv(Rec, Val) -> Rec#tlsconnection{c_iv = Val}.
tlsconnection_s_key(#tlsconnection{s_key = Val}) -> Val.
tlsconnection_with_s_key(Rec, Val) -> Rec#tlsconnection{s_key = Val}.
tlsconnection_s_iv(#tlsconnection{s_iv = Val}) -> Val.
tlsconnection_with_s_iv(Rec, Val) -> Rec#tlsconnection{s_iv = Val}.
tlsconnection_c_seq(#tlsconnection{c_seq = Val}) -> Val.
tlsconnection_with_c_seq(Rec, Val) -> Rec#tlsconnection{c_seq = Val}.
tlsconnection_s_seq(#tlsconnection{s_seq = Val}) -> Val.
tlsconnection_with_s_seq(Rec, Val) -> Rec#tlsconnection{s_seq = Val}.
tlsconnection_c_secret(#tlsconnection{c_secret = Val}) -> Val.
tlsconnection_with_c_secret(Rec, Val) -> Rec#tlsconnection{c_secret = Val}.
tlsconnection_s_secret(#tlsconnection{s_secret = Val}) -> Val.
tlsconnection_with_s_secret(Rec, Val) -> Rec#tlsconnection{s_secret = Val}.
tlsconnection_meta(#tlsconnection{meta = Val}) -> Val.
tlsconnection_with_meta(Rec, Val) -> Rec#tlsconnection{meta = Val}.

make_tlsclientcfg(Sni, Pin, CaPem, RequireCa, Ciphers, Alpn, CertChain, Key, KeyKind) -> #tlsclientcfg{sni = Sni, pin = Pin, ca_pem = CaPem, require_ca = RequireCa, ciphers = Ciphers, alpn = Alpn, cert_chain = CertChain, key = Key, key_kind = KeyKind}.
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

make_tlsservercfg(Chain, Key, KeyKind, Alpn, ClientRoots, RequireClient, CipherPref) -> #tlsservercfg{chain = Chain, key = Key, key_kind = KeyKind, alpn = Alpn, client_roots = ClientRoots, require_client = RequireClient, cipher_pref = CipherPref}.
tlsservercfg_p(X) -> is_record(X, tlsservercfg).
tlsservercfg_chain(#tlsservercfg{chain = Val}) -> Val.
tlsservercfg_with_chain(Rec, Val) -> Rec#tlsservercfg{chain = Val}.
tlsservercfg_key(#tlsservercfg{key = Val}) -> Val.
tlsservercfg_with_key(Rec, Val) -> Rec#tlsservercfg{key = Val}.
tlsservercfg_key_kind(#tlsservercfg{key_kind = Val}) -> Val.
tlsservercfg_with_key_kind(Rec, Val) -> Rec#tlsservercfg{key_kind = Val}.
tlsservercfg_alpn(#tlsservercfg{alpn = Val}) -> Val.
tlsservercfg_with_alpn(Rec, Val) -> Rec#tlsservercfg{alpn = Val}.
tlsservercfg_client_roots(#tlsservercfg{client_roots = Val}) -> Val.
tlsservercfg_with_client_roots(Rec, Val) -> Rec#tlsservercfg{client_roots = Val}.
tlsservercfg_require_client(#tlsservercfg{require_client = Val}) -> Val.
tlsservercfg_with_require_client(Rec, Val) -> Rec#tlsservercfg{require_client = Val}.
tlsservercfg_cipher_pref(#tlsservercfg{cipher_pref = Val}) -> Val.
tlsservercfg_with_cipher_pref(Rec, Val) -> Rec#tlsservercfg{cipher_pref = Val}.

%% Build one record header, shared by framing and AEAD.
% local
% -spec tls_header(integer(), integer()) -> string().
tls_header(Ct, N) ->
    (bytes_byte(Ct) ++ bytes_byte(3) ++ bytes_byte(3) ++ bytes_u16_be(N)).

%% Write a bounded nonempty TLSPlaintext record.
% local
% !caps: !io
% -spec tls_write_record(integer(), integer(), string()) -> integer() | nil.
tls_write_record(Fd, Ct, Body) ->
    case ((al_len(Body) =:= 0) orelse (al_len(Body) > 16384)) of
        true -> nil;
        false -> acr_tcp_write(Fd, (tls_header(Ct, al_len(Body)) ++ Body), 10000)
    end.

%% Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping.
% local
% -spec tls_seq_ok(word64()) -> boolean().
tls_seq_ok(Seq) ->
    (not ((word64_hi(Seq) =:= 4294967295) andalso (word64_lo(Seq) =:= 4294967295))).

%% Advance one record after checking the sequence is not exhausted.
% local
% -spec tls_seq_next(word64()) -> word64().
tls_seq_next(Seq) ->
    word64_add(Seq, make_word64(0, 1)).

%% The first record at each encryption level uses the all-zero sequence number.
% local
% -spec tls_seq_zero() -> word64().
tls_seq_zero() ->
    make_word64(0, 0).

%% XOR the 96-bit IV with four zero bytes followed by the network-order sequence number.
% local
% -spec tls_nonce(string(), word64()) -> string().
tls_nonce(Iv, Seq) ->
    bytes_xor(Iv, (bytes_u32(0) ++ word64_be(Seq))).

%% Encrypt a bounded TLSInnerPlaintext and authenticate the exact outer header.
% local
% !caps: !io
% -spec tls_write_enc(integer(), string(), string(), word64(), integer(), string()) -> integer() | nil.
tls_write_enc(Fd, Key, Iv, Seq, Ct, Body) ->
    case ((not al_truthy(tls_seq_ok(Seq))) orelse (al_len(Body) > 16384)) of
        true -> nil;
        false ->
            Inner = (Body ++ bytes_byte(Ct)),
            Aad = tls_header(23, al_wrap((al_len(Inner) + 16))),
            Encrypted = tls_aead_encrypt(Key, tls_nonce(Iv, Seq), Aad, Inner),
            acr_tcp_write(Fd, (Aad ++ Encrypted), 10000)
    end.

%% Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day).
% local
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
% local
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
% local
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
% local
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
% local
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

%% Authenticate and decode one encrypted record, including its exact wire header.
%% Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
%% tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
% local
% -spec tls_decrypt_record(tlsrecord(), string(), string(), word64()) -> {integer(), string()} | nil.
tls_decrypt_record(Rec, Key, Iv, Seq) ->
    case ((not (al_at(Rec, 0) =:= 23)) orelse (not al_truthy(tls_seq_ok(Seq)))) of
        true -> nil;
        false ->
            Inner = tls_aead_decrypt(Key, tls_nonce(Iv, Seq), al_at(Rec, 1), al_at(Rec, 2)),
            case ((Inner =:= nil orelse Inner =:= []) orelse (al_len(Inner) > 16624)) of
                true -> nil;
                false -> tls_strip_inner(Inner, al_wrap((al_len(Inner) - 1)))
            end
    end.

%% Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only.
% local
% -spec tls_dummy_ccs(tlsrecord()) -> boolean().
tls_dummy_ccs(Rec) ->
    ((al_at(Rec, 0) =:= 20) andalso (al_at(al_at(Rec, 2), 0) =:= 1)).

%% Read one handshake fragment under the current traffic keys (empty key means plaintext).
%% When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
% local
% !caps: !io
% -spec tls_read_hs_fragment(integer(), integer(), string(), string(), word64(), boolean()) -> {word64(), string()} | nil.
tls_read_hs_fragment(Fd, Deadline, Key, Iv, Seq, AllowCcs) ->
    Rec = tls_read_record(Fd, Deadline),
    case (Rec =:= nil orelse Rec =:= []) of
        true -> nil;
        false -> case (al_truthy(AllowCcs) andalso al_truthy(tls_dummy_ccs(Rec))) of
            true -> tls_read_hs_fragment(Fd, Deadline, Key, Iv, Seq, nil);
            false -> case (Key =:= "") of
                true -> case (al_at(Rec, 0) =:= 22) of
                    true -> al_cons(Seq, al_at(Rec, 2));
                    false -> nil
                end;
                false -> Dec = tls_decrypt_record(Rec, Key, Iv, Seq),
                case ((not (Dec =:= nil orelse Dec =:= [])) andalso (al_car(Dec) =:= 22)) of
                    true -> al_cons(tls_seq_next(Seq), al_cdr(Dec));
                    false -> nil
                end
            end
        end
    end.

%% Gather a known-length handshake body, copying all fragments only once at completion.
%% Disallows interleaved CCS records mid-message.
% local
% !caps: !io
% -spec tls_gather_hs(integer(), integer(), string(), string(), word64(), integer(), list(string())) -> tlshandshake() | nil.
tls_gather_hs(Fd, Deadline, Key, Iv, Seq, Want, Acc) ->
    Part = tls_read_hs_fragment(Fd, Deadline, Key, Iv, Seq, nil),
    case (Part =:= nil orelse Part =:= []) of
        true -> nil;
        false ->
            Seq_1 = al_car(Part),
            Body = al_cdr(Part),
            N = al_len(Body),
            case (N < Want) of
                true -> tls_gather_hs(Fd, Deadline, Key, Iv, Seq_1, al_wrap((Want - N)), al_cons(Body, Acc));
                false ->
                    al_vec([
                        bytes_concat(lists:reverse(al_cons(al_sub(Body, 0, Want), Acc))),
                        al_sub(Body, Want, N),
                        Seq_1
                    ])
            end
    end.

%% Match a handshake type against an expectation; 1311 admits CertificateRequest (13) or Certificate (11).
% local
% -spec tls_hs_type_ok(integer(), integer()) -> boolean().
tls_hs_type_ok(Got, Want) ->
    ((Got =:= Want) orelse ((Want =:= 1311) andalso ((Got =:= 13) orelse (Got =:= 11)))).

%% Reassemble one expected message across record boundaries before deadline, with a 256 KiB message cap.
%% Only allows a single dummy CCS before the first byte of the expected message.
% local
% !caps: !io
% -spec tls_read_hs(integer(), integer(), string(), string(), word64(), string(), integer(), boolean()) -> tlshandshake() | nil.
tls_read_hs(Fd, Deadline, Key, Iv, Seq, Buf, ExpectedType, AllowCcs) ->
    N = al_len(Buf),
    case ((N > 0) andalso (not al_truthy(tls_hs_type_ok(al_at(Buf, 0), ExpectedType)))) of
        true -> nil;
        false -> case (N < 4) of
            true -> Part = tls_read_hs_fragment(
                Fd,
                Deadline,
                Key,
                Iv,
                Seq,
                case al_truthy(AllowCcs) of true -> (N =:= 0); false -> nil end
            ),
            case (Part =:= nil orelse Part =:= []) of
                true -> nil;
                false -> tls_read_hs(Fd, Deadline, Key, Iv, al_car(Part), (Buf ++ al_cdr(Part)), ExpectedType, nil)
            end;
            false -> End = al_wrap((4 + u24_be_at(Buf, 1))),
            case (End > 262144) of
                true -> nil;
                false -> case (N >= End) of
                    true -> al_vec([al_sub(Buf, 0, End), al_sub(Buf, End, N), Seq]);
                    false -> tls_gather_hs(Fd, Deadline, Key, Iv, Seq, al_wrap((End - N)), [Buf])
                end
            end
        end
    end.

%% Bound an outgoing record to at most 16 KiB of source bytes.
% local
% -spec tls_chunk_end(string(), integer()) -> integer().
tls_chunk_end(Data, Off) ->
    End = al_wrap((Off + 16384)),
    case (End < al_len(Data)) of
        true -> End;
        false -> al_len(Data)
    end.

%% Send a handshake message in one or more encrypted TLS records, returning the next sequence.
% local
% !caps: !io
% -spec tls_write_hs(integer(), string(), string(), word64(), string(), integer()) -> word64() | nil.
tls_write_hs(Fd, Key, Iv, Seq, Msg, Off) ->
    case (Off =:= al_len(Msg)) of
        true -> Seq;
        false ->
            End = tls_chunk_end(Msg, Off),
            case al_null(tls_write_enc(Fd, Key, Iv, Seq, 22, al_sub(Msg, Off, End))) of
                true -> nil;
                false -> tls_write_hs(Fd, Key, Iv, tls_seq_next(Seq), Msg, End)
            end
    end.

%% Close an unsuccessful handshake exactly once and return failure to its owner.
% local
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
% local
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
% local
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
% local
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
% local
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
% local
% -spec tls_alpn_select(list(string()), list(string())) -> string().
tls_alpn_select(Server, Client) ->
    case (Server =:= nil orelse Server =:= []) of
        true -> "";
        false -> case al_truthy(str_member(al_car(Server), Client)) of
            true -> al_car(Server);
            false -> tls_alpn_select(al_cdr(Server), Client)
        end
    end.

%% Build ClientHello offering ciphers in preference order and ALPN names, omitting RFC 6066 SNI for
%% empty or IP-literal hosts.
% local
% -spec tls_build_client_hello(string(), string(), string(), list(integer()), list(string())) -> string().
tls_build_client_hello(Random, PubKey, SniHost, CipherIds, Alpn) ->
    Ciphers = (bytes_u16_be(al_wrap((2 * al_len(CipherIds)))) ++ tls_u16_list(CipherIds, nil)),
    Comp = (bytes_byte(1) ++ bytes_byte(0)),
    ExtVer = (bytes_u16_be(43) ++ bytes_u16_be(3) ++ bytes_byte(2) ++ bytes_byte(3) ++ bytes_byte(4)),
    ExtGrp = (bytes_u16_be(10) ++ bytes_u16_be(4) ++ bytes_u16_be(2) ++ bytes_u16_be(29)),
    ExtSig = (bytes_u16_be(13) ++ bytes_u16_be(8) ++ bytes_u16_be(6) ++ bytes_byte(8) ++ bytes_byte(7) ++ bytes_byte(4) ++ bytes_byte(3) ++ bytes_byte(8) ++ bytes_byte(4)),
    Ke = (bytes_u16_be(29) ++ bytes_u16_be(32) ++ PubKey),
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

%% Build ServerHello selecting cipher.
% local
% -spec tls_build_server_hello(string(), string(), string(), integer()) -> string().
tls_build_server_hello(Random, PubKey, SessionId, Cipher) ->
    ExtVer = (bytes_u16_be(43) ++ bytes_u16_be(2) ++ bytes_byte(3) ++ bytes_byte(4)),
    ExtKs = (bytes_u16_be(51) ++ bytes_u16_be(36) ++ bytes_u16_be(29) ++ bytes_u16_be(32) ++ PubKey),
    Exts = (ExtVer ++ ExtKs),
    ShBody = (bytes_byte(3) ++ bytes_byte(3) ++ Random ++ bytes_byte(al_len(SessionId)) ++ SessionId ++ bytes_u16_be(Cipher) ++ bytes_byte(0) ++ bytes_u16_be(al_len(Exts)) ++ Exts),
    (bytes_byte(2) ++ bytes_u24_be(al_len(ShBody)) ++ ShBody).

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
% local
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
% local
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

%% Select a correctly sized X25519 share only after validating the entire key_share vector.
%% A well-formed vector without an X25519 entry yields "", which the server answers with HelloRetryRequest.
% local
% -spec tls_ch_share(string(), integer(), string(), #{integer() => boolean()}) -> string() | nil.
tls_ch_share(S, Off, Pub, Seen) ->
    End = al_len(S),
    Start = al_wrap((Off + 4)),
    case (Off =:= End) of
        true -> Pub;
        false -> case (Start > End) of
            true -> nil;
            false -> Group = u16_be_at(S, Off),
            N = u16_be_at(S, al_wrap((Off + 2))),
            Next = al_wrap((Start + N)),
            case ((Next > End) orelse
                (N =:= 0) orelse
                maps:is_key(Group, Seen) orelse
                ((Group =:= 29) andalso (not (N =:= 32)))) of
                true -> nil;
                false ->
                    tls_ch_share(
                        S,
                        Next,
                        case (Group =:= 29) of
                            true -> al_sub(S, Start, Next);
                            false -> Pub
                        end,
                        al_put(Seen, Group, true)
                    )
            end
        end
    end.

%% Collect the supported suites (0x1301 AES-128-GCM, 0x1303 ChaCha20-Poly1305) in client order.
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
                case (((Id =:= 4865) orelse (Id =:= 4867)) andalso (not al_truthy(i64_member(Id, Acc)))) of
                    true -> al_cons(Id, Acc);
                    false -> Acc
                end
            )
    end.

%% Fixnum membership.
% local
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

%% Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID.
%% The share is "" when X25519 is offered in supported_groups without a key share (retry needed).
%% A present but malformed ALPN extension, or a signature_algorithms list that is not a well-formed
%% vector, rejects the hello; the caller checks the offered schemes against its key.
% local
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
                                (not al_truthy(tls_id_offered(al_map_get_or(Ext, 10, ""), 2, 29))) orelse
                                (not al_truthy(tls_sigalgs_ok(al_map_get_or(Ext, 13, ""))))) of
                                true -> nil;
                                false ->
                                    Shares = al_map_get_or(Ext, 51, ""),
                                    Pub = case ((al_len(Shares) >= 2) andalso (u16_be_at(Shares, 0) =:= al_wrap((al_len(Shares) - 2)))) of
                                        true -> tls_ch_share(Shares, 2, "", #{});
                                        false -> nil
                                    end,
                                    Alpn = case maps:is_key(16, Ext) of
                                        true -> tls_alpn_parse(maps:get(16, Ext, nil));
                                        false -> nil
                                    end,
                                    case ((Pub =:= nil orelse Pub =:= []) orelse
                                        (maps:is_key(16, Ext) andalso (Alpn =:= nil orelse Alpn =:= []))) of
                                        true -> nil;
                                        false -> al_vec([Pub, al_sub(Ch, 39, Off), Suites, Alpn, maps:get(13, Ext, nil)])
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

%% The TLS 1.3 SignatureScheme this endpoint uses for a key kind: ecdsa_secp256r1_sha256 or ed25519.
% local
% -spec tls_key_scheme(atom()) -> integer().
tls_key_scheme(Kind) ->
    case (Kind =:= p256) of
        true -> 1027;
        false -> 2055
    end.

%% RFC 8446 §4.1.3 HelloRetryRequest magic random value (SHA-256 of "HelloRetryRequest").
% local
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

%% Build a HelloRetryRequest (RFC 8446 4.1.4) that selects X25519 and echoes the legacy session ID.
%% Its random is the fixed SHA-256("HelloRetryRequest") value that marks a retry.
%% The suite is the one the ServerHello will repeat.
% local
% -spec tls_build_hrr(string(), integer()) -> string().
tls_build_hrr(SessionId, Cipher) ->
    Exts = (bytes_u16_be(43) ++ bytes_u16_be(2) ++ bytes_u16_be(772) ++ bytes_u16_be(51) ++ bytes_u16_be(2) ++ bytes_u16_be(29)),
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

%% Require the offered TLS version, one of the offered suites, group, and valid random; this client sent
%% an empty legacy session ID. Returns (cons suite server-share).
% local
% -spec tls_parse_server_hello(string(), list(integer())) -> {integer(), string()} | nil.
tls_parse_server_hello(Sh, Offered) ->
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
                (not (al_len(Ext) =:= 2)) orelse
                (not (al_map_get_or(Ext, 43, "") =:= bytes_u16_be(772)))) of
                true -> nil;
                false ->
                    Share = al_map_get_or(Ext, 51, ""),
                    case ((al_len(Share) =:= 36) andalso
                        (u16_be_at(Share, 0) =:= 29) andalso
                        (u16_be_at(Share, 2) =:= 32)) of
                        true -> al_cons(u16_be_at(Sh, 39), al_sub(Share, 4, 36));
                        false -> nil
                    end
            end
    end.

%% Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes.
% local
% -spec tls_shared_secret(string(), string()) -> string() | nil.
tls_shared_secret(Priv, Peer) ->
    Shared = x25519_scalarmult(Priv, Peer),
    case al_truthy(bytes_ct_eq(Shared, zero_key())) of
        true -> nil;
        false -> Shared
    end.

%% Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
%% Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
%% post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
%% X.509 extension DER, identity matching and the certificate validity window.
% -spec acr_tls_self_check() -> boolean().
acr_tls_self_check() ->
    Last = make_word64(4294967295, 4294967294),
    Spent = tls_seq_next(Last),
    Carry = tls_seq_next(make_word64(0, 4294967295)),
    Pad = (bytes_byte(0) ++ "abc" ++ bytes_byte(23) ++ zero_bytes(5)),
    Inner = tls_strip_inner(Pad, al_wrap((al_len(Pad) - 1))),
    Full = tls_strip_inner((zero_bytes(16384) ++ bytes_byte(23) ++ zero_bytes(239)), 16623),
    Priv = ("abcd" ++ zero_bytes(28)),
    case al_truthy(tls_record_header_ok(tls_header(22, 16384))) of
        true ->
            case (not al_truthy(tls_record_header_ok(tls_header(22, 16385)))) of
                true ->
                    case al_truthy(tls_record_header_ok(tls_header(23, 16640))) of
                        true ->
                            case (not al_truthy(tls_record_header_ok(tls_header(23, 16641)))) of
                                true ->
                                    case (not al_truthy(tls_record_header_ok(tls_header(23, 16)))) of
                                        true ->
                                            case al_truthy(tls_seq_ok(Last)) of
                                                true ->
                                                    case (not al_truthy(tls_seq_ok(Spent))) of
                                                        true ->
                                                            case (word64_be(Carry) =:= (bytes_u32_be(1) ++ bytes_u32_be(0))) of
                                                                true ->
                                                                    case (not (Inner =:= nil orelse Inner =:= [])) of
                                                                        true ->
                                                                            case (al_car(Inner) =:= 23) of
                                                                                true ->
                                                                                    case (al_cdr(Inner) =:= (bytes_byte(0) ++ "abc")) of
                                                                                        true ->
                                                                                            case al_null(tls_strip_inner(zero_bytes(16), 15)) of
                                                                                                true ->
                                                                                                    case al_null(tls_strip_inner(bytes_byte(20), 0)) of
                                                                                                        true ->
                                                                                                            case (not (Full =:= nil orelse Full =:= [])) of
                                                                                                                true ->
                                                                                                                    case (al_car(Full) =:= 23) of
                                                                                                                        true ->
                                                                                                                            case (al_len(al_cdr(Full)) =:= 16384) of
                                                                                                                                true ->
                                                                                                                                    case al_null(tls_strip_inner((zero_bytes(16385) ++ bytes_byte(23)), 16385)) of
                                                                                                                                        true ->
                                                                                                                                            case al_null(tls_shared_secret(Priv, zero_key())) of
                                                                                                                                                true ->
                                                                                                                                                    case al_null(tls_shared_secret(Priv, (bytes_byte(1) ++ zero_bytes(31)))) of
                                                                                                                                                        true ->
                                                                                                                                                            case (tls_hrr_random() =:= sha256("HelloRetryRequest")) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(ed_window_self_check()) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(tls_post_hs_self_check()) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(https_self_check()) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(tls_cert_msg_self_check()) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(tls_aes_alpn_self_check()) of true -> x509_self_check(); false -> nil end;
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

%% Pack four big-endian 32-bit words, for fixed test vectors.
% local
% -spec be_words(integer(), integer(), integer(), integer()) -> string().
be_words(A, B, C, D) ->
    (bytes_u32_be(A) ++ bytes_u32_be(B) ++ bytes_u32_be(C) ++ bytes_u32_be(D)).

%% NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules.
% local
% -spec tls_aes_alpn_self_check() -> boolean().
tls_aes_alpn_self_check() ->
    K = zero_bytes(16),
    Iv = zero_bytes(12),
    Tc1 = aes128_gcm_encrypt(K, Iv, "", ""),
    Tc2 = aes128_gcm_encrypt(K, Iv, "", zero_bytes(16)),
    Bad = (al_sub(Tc2, 0, 31) ++ bytes_byte((al_at(Tc2, 31) bxor 1))),
    Wire = tls_alpn_wire(["h2", "http/1.1"], nil),
    case (Tc1 =:= be_words(1491270862, 4202573921, 914300247, 2766619994)) of
        true ->
            case (Tc2 =:= (be_words(59300558, 1622582162, 4079534777, 1907555960) ++ be_words(2876131284, 753669053, 4114245554, 307740127))) of
                true ->
                    case (aes128_gcm_decrypt(K, Iv, "", Tc2) =:= zero_bytes(16)) of
                        true ->
                            case al_null(aes128_gcm_decrypt(K, Iv, "", Bad)) of
                                true ->
                                    case al_null(aes128_gcm_decrypt(K, Iv, "x", Tc2)) of
                                        true ->
                                            case al_truthy(tls_alpn_csv_ok("", 0)) of
                                                true ->
                                                    case al_truthy(tls_alpn_csv_ok("h2,http/1.1", 0)) of
                                                        true ->
                                                            case (not al_truthy(tls_alpn_csv_ok(",h2", 0))) of
                                                                true ->
                                                                    case (not al_truthy(tls_alpn_csv_ok("h2,", 0))) of
                                                                        true ->
                                                                            case (not al_truthy(tls_alpn_csv_ok("a,,b", 0))) of
                                                                                true ->
                                                                                    case (tls_alpn_csv("h2,http/1.1", 0, nil) =:= ["h2", "http/1.1"]) of
                                                                                        true ->
                                                                                            case (tls_alpn_parse((bytes_u16_be(al_len(Wire)) ++ Wire)) =:= ["h2", "http/1.1"]) of
                                                                                                true ->
                                                                                                    case al_null(tls_alpn_parse((bytes_u16_be(3) ++ bytes_byte(0) ++ "h2"))) of
                                                                                                        true ->
                                                                                                            case al_null(tls_alpn_parse((bytes_u16_be(3) ++ bytes_byte(3) ++ "h2"))) of
                                                                                                                true ->
                                                                                                                    case al_null(tls_alpn_parse(bytes_u16_be(0))) of
                                                                                                                        true ->
                                                                                                                            case (tls_alpn_select(["h2", "http/1.1"], ["http/1.1", "h2"]) =:= "h2") of
                                                                                                                                true ->
                                                                                                                                    case (tls_alpn_select(["h2"], ["http/1.1"]) =:= "") of
                                                                                                                                        true ->
                                                                                                                                            tls_negotiation_self_check();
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

%% Client-side negotiation guards: EncryptedExtensions may only select one offered ALPN protocol, the
%% ServerHello suite must be one this client offered, and CertificateRequest/empty Certificate framing.
% local
% -spec tls_negotiation_self_check() -> boolean().
tls_negotiation_self_check() ->
    H2 = tls_alpn_ext(["h2"]),
    H2Body = al_sub(H2, 4, al_len(H2)),
    Two = tls_alpn_ext(["h2", "http/1.1"]),
    TwoBody = al_sub(Two, 4, al_len(Two)),
    Sh = tls_build_server_hello(zero_bytes(32), zero_bytes(32), "", 4865),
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
                                                            case (not al_null(tls_parse_server_hello(Sh, [4867, 4865]))) of
                                                                true ->
                                                                    case al_null(tls_parse_server_hello(Sh, [4867])) of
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
    end.

%% Frame one Certificate message around a fixed leaf DER and the given CertificateEntry extension vector.
% local
% -spec tls_cert_msg_fixture(string(), string()) -> string().
tls_cert_msg_fixture(Der, Ext) ->
    Entry = (bytes_u24_be(al_len(Der)) ++ Der ++ bytes_u16_be(al_len(Ext)) ++ Ext),
    Body = (bytes_byte(0) ++ bytes_u24_be(al_len(Entry)) ++ Entry),
    (bytes_byte(11) ++ bytes_u24_be(al_len(Body)) ++ Body).

%% A Certificate entry may not carry extensions this client never requested; an empty vector is accepted.
% local
% -spec tls_cert_msg_self_check() -> boolean().
tls_cert_msg_self_check() ->
    Der = (bytes_byte(48) ++ bytes_byte(1) ++ bytes_byte(0)),
    ((tls_extract_leaf_cert(tls_cert_msg_fixture(Der, "")) =:= Der) andalso
        al_null(tls_extract_leaf_cert(tls_cert_msg_fixture(Der, (bytes_u16_be(18) ++ bytes_u16_be(0))))) andalso
        al_null(tls_extract_cert_chain(tls_cert_msg_fixture(Der, (bytes_u16_be(5) ++ bytes_u16_be(0)))))).

%% Decode a BasicConstraints extnValue given as a byte list, or nil when x509-parse-basic-constraints rejects it.
% local
% -spec x509_bc_probe(list(integer()), list(string())) -> x509extensions() | nil.
x509_bc_probe(Bytes, Acc) ->
    case (Bytes =:= nil orelse Bytes =:= []) of
        true ->
            Der = bytes_concat(lists:reverse(Acc)),
            x509_parse_basic_constraints(Der, 0, al_len(Der), x509_extension_defaults());
        false -> x509_bc_probe(al_cdr(Bytes), al_cons(bytes_byte(al_car(Bytes)), Acc))
    end.

%% A CA certificate stub valid from nb through na, for validity-window checks.
% local
% -spec x509_window_cert(integer(), integer()) -> x509certificate().
x509_window_cert(Nb, Na) ->
    make_x509certificate(
        "",
        "",
        none,
        "",
        "",
        "",
        Nb,
        Na,
        "",
        nil,
        nil,
        nil,
        true,
        -1,
        nil,
        nil,
        nil,
        true,
        make_x509publickey(none, "", 0),
        true
    ).

%% Regression checks for strict BasicConstraints DER, RFC 6125 DNS identities, dotted-quad IPv6 literals and the
%% certificate validity window under the trailing epoch clock.
% local
% -spec x509_self_check() -> boolean().
x509_self_check() ->
    Empty = x509_bc_probe([48, 0], nil),
    Ca = x509_bc_probe([48, 3, 1, 1, 255], nil),
    Ca0 = x509_bc_probe([48, 6, 1, 1, 255, 2, 1, 0], nil),
    V6 = parse_ipv6_bytes("::ffff:127.0.0.1"),
    case (not (Empty =:= nil orelse Empty =:= [])) of
        true ->
            case (not al_truthy(x509extensions_is_ca(Empty))) of
                true ->
                    case (x509extensions_path_len(Empty) =:= -1) of
                        true ->
                            case (not (Ca =:= nil orelse Ca =:= [])) of
                                true ->
                                    case al_truthy(x509extensions_is_ca(Ca)) of
                                        true ->
                                            case (x509extensions_path_len(Ca) =:= -1) of
                                                true ->
                                                    case (not (Ca0 =:= nil orelse Ca0 =:= [])) of
                                                        true ->
                                                            case al_truthy(x509extensions_is_ca(Ca0)) of
                                                                true ->
                                                                    case (x509extensions_path_len(Ca0) =:= 0) of
                                                                        true ->
                                                                            case al_null(x509_bc_probe([48, 2, 255, 255], nil)) of
                                                                                true ->
                                                                                    case al_null(x509_bc_probe([48, 3, 1, 1, 1], nil)) of
                                                                                        true ->
                                                                                            case al_null(x509_bc_probe([48, 4, 1, 2, 255, 255], nil)) of
                                                                                                true ->
                                                                                                    case al_null(x509_bc_probe([48, 5, 1, 1, 255, 255, 255], nil)) of
                                                                                                        true ->
                                                                                                            case al_null(x509_bc_probe([48, 8, 1, 1, 255, 2, 1, 0, 5, 0], nil)) of
                                                                                                                true ->
                                                                                                                    case al_null(x509_bc_probe([48, 3, 4, 1, 0], nil)) of
                                                                                                                        true ->
                                                                                                                            case (not al_truthy(hostname_dns_pattern_match("bank.com.", "*.com."))) of
                                                                                                                                true ->
                                                                                                                                    case (not al_truthy(hostname_dns_pattern_match("bank.com", "*.com"))) of
                                                                                                                                        true ->
                                                                                                                                            case (not al_truthy(hostname_dns_pattern_match("a..com", "*..com"))) of
                                                                                                                                                true ->
                                                                                                                                                    case (not al_truthy(hostname_dns_pattern_match("a.b.com", "*.*.com"))) of
                                                                                                                                                        true ->
                                                                                                                                                            case (not al_truthy(hostname_dns_pattern_match("127.0.0.1.", "127.0.0.1."))) of
                                                                                                                                                                true ->
                                                                                                                                                                    case (not al_truthy(hostname_dns_pattern_match("www.example.com..", "www.example.com"))) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(hostname_dns_pattern_match("www.example.com.", "www.example.com")) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(hostname_dns_pattern_match("a.example.com", "*.example.com.")) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case (not (V6 =:= nil orelse V6 =:= [])) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case (V6 =:= parse_ipv6_bytes("0:0:0:0:0:ffff:7f00:1")) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case (not al_null(parse_ipv6_bytes("[::1.2.3.4]"))) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case (parse_ipv6_bytes("[::1.2.3.4]") =:= parse_ipv6_bytes("::102:304")) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case al_null(parse_ipv6_bytes("::ffff:127.0.0.256")) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case al_null(parse_ipv6_bytes("1:2:3:4:5:6:7:1.2.3.4")) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case al_null(parse_ipv6_bytes("::ffff:1.2.3.4:5")) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case al_null(parse_ipv6_bytes("1.2.3.4")) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case al_truthy(x509_issuer_valid(x509_window_cert(1001, 2000), 1000)) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    case (not al_truthy(x509_issuer_valid(x509_window_cert(1002, 2000), 1000))) of
                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                            case al_truthy(x509_issuer_valid(x509_window_cert(0, 1000), 1000)) of
                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                    (not al_truthy(x509_issuer_valid(x509_window_cert(0, 999), 1000)));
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

%% Build EncryptedExtensions carrying only the selected ALPN protocol, if any.
% local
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
% local
% -spec tls_build_cert(list(string())) -> string().
tls_build_cert(Ders) ->
    Entries = tls_cert_entries(Ders, nil),
    Clist = (bytes_byte(0) ++ bytes_u24_be(al_len(Entries)) ++ Entries),
    (bytes_byte(11) ++ bytes_u24_be(al_len(Clist)) ++ Clist).

%% Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519 or
%% ECDSA-P256-SHA256; nil when the signing key is unusable.
% local
% -spec tls_build_cv(string(), atom(), string(), boolean()) -> string() | nil.
tls_build_cv(Key, Kind, Th, Client) ->
    Ctx = tls_cv_context(Th, Client),
    Sig = case (Kind =:= p256) of
        true -> ecdsa_p256_sign(Key, Ctx);
        false -> case (al_len(Key) =:= 32) of
            true -> ed25519_sign(Key, Ctx);
            false -> nil
        end
    end,
    case (Sig =:= nil orelse Sig =:= []) of
        true -> nil;
        false ->
            Body = (bytes_u16_be(tls_key_scheme(Kind)) ++ bytes_u16_be(al_len(Sig)) ++ Sig),
            (bytes_byte(15) ++ bytes_u24_be(al_len(Body)) ++ Body)
    end.

%% CertificateRequest with an empty context and the schemes this server verifies: ed25519,
%% ecdsa_secp256r1_sha256 and rsa_pss_rsae_sha256.
% local
% -spec tls_build_cert_request() -> string().
tls_build_cert_request() ->
    Algs = (bytes_u16_be(6) ++ bytes_u16_be(2055) ++ bytes_u16_be(1027) ++ bytes_u16_be(2052)),
    Exts = (bytes_u16_be(13) ++ bytes_u16_be(al_len(Algs)) ++ Algs),
    Body = (bytes_byte(0) ++ bytes_u16_be(al_len(Exts)) ++ Exts),
    (bytes_byte(13) ++ bytes_u24_be(al_len(Body)) ++ Body).

%% Build Finished message.
% local
% -spec tls_build_finished(string(), string()) -> string().
tls_build_finished(BaseKey, Th) ->
    Verify = tls13_finished_verify(BaseKey, Th),
    (bytes_byte(20) ++ bytes_u24_be(al_len(Verify)) ++ Verify).

%% Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
%% Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
%% timeout-ms bounds the TCP connect and the whole handshake together, not each record read.
% local
% !caps: (!io !fs-ro)
% -spec tls_connect_impl(string(), integer(), tlsclientcfg(), integer()) -> tlsconnection() | nil.
tls_connect_impl(Host, Port, Cfg, TimeoutMs) ->
    case (al_truthy(tlsclientcfg_require_ca(Cfg)) andalso
        ((not al_truthy(https_wire_atom_p(tlsclientcfg_sni(Cfg)))) orelse
            (tlsclientcfg_ca_pem(Cfg) =:= "") orelse
            al_null(x509_parse_roots(acr_tls_parse_pem(tlsclientcfg_ca_pem(Cfg)), nil)))) of
        true -> nil;
        false ->
            Deadline = tls_deadline(TimeoutMs),
            Fd = acr_tcp_connect(Host, Port, TimeoutMs),
            case (Fd =:= nil orelse Fd =:= []) of
                true -> nil;
                false ->
                    Priv = random32(),
                    Pub = x25519_base(Priv),
                    Ch = tls_build_client_hello(
                        random32(),
                        Pub,
                        tlsclientcfg_sni(Cfg),
                        tlsclientcfg_ciphers(Cfg),
                        tlsclientcfg_alpn(Cfg)
                    ),
                    Wr = tls_write_record(Fd, 22, Ch),
                    Rec = case (Wr =:= nil orelse Wr =:= []) of
                        true -> nil;
                        false -> tls_read_hs(Fd, Deadline, "", "", tls_seq_zero(), "", 2, nil)
                    end,
                    case ((Rec =:= nil orelse Rec =:= []) orelse (not (al_at(Rec, 1) =:= ""))) of
                        true -> tls_abort(Fd);
                        false ->
                            Sh = al_at(Rec, 0),
                            Parsed = tls_parse_server_hello(Sh, tlsclientcfg_ciphers(Cfg)),
                            case (Parsed =:= nil orelse Parsed =:= []) of
                                true -> tls_abort(Fd);
                                false ->
                                    Shared = tls_shared_secret(Priv, al_cdr(Parsed)),
                                    Cipher = al_car(Parsed),
                                    case (Shared =:= nil orelse Shared =:= []) of
                                        true -> tls_abort(Fd);
                                        false ->
                                            Tr = (Ch ++ Sh),
                                            Hk = tls13_derive_hs_secrets(Shared, sha256(Tr), tls_cipher_key_len(Cipher)),
                                            tls_client_process_hs(Fd, Hk, Tr, Cfg, Deadline, Cipher)
                                    end
                            end
                    end
            end
    end.

%% Default client profile: both suites (ChaCha20-Poly1305 preferred), no ALPN and no client certificate.
% local
% -spec tls_client_cfg(string(), string(), string(), boolean()) -> tlsclientcfg().
tls_client_cfg(Sni, Pin, CaPem, RequireCa) ->
    make_tlsclientcfg(Sni, Pin, CaPem, RequireCa, [4867, 4865], nil, nil, "", none).

%% Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
%% Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect_pinned(string(), integer(), string(), integer()) -> tlsconnection() | nil.
acr_tls_connect_pinned(Host, Port, ExpectedPub, TimeoutMs) ->
    case (not (al_len(ExpectedPub) =:= 32)) of
        true -> nil;
        false -> tls_connect_impl(Host, Port, tls_client_cfg(Host, ExpectedPub, "", nil), TimeoutMs)
    end.

%% Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
%% Use acr-tls-connect-pinned when authenticating a specific server identity.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect(string(), integer(), integer()) -> tlsconnection() | nil.
acr_tls_connect(Host, Port, TimeoutMs) ->
    tls_connect_impl(Host, Port, tls_client_cfg(Host, "", "", nil), TimeoutMs).

%% Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
%% Always fails closed when the CA bundle is empty or contains no usable trust anchors.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect_ca(string(), integer(), string(), string()) -> tlsconnection() | nil.
acr_tls_connect_ca(Host, Port, Sni, CaPemOrPath) ->
    case (not al_truthy(https_wire_atom_p(Sni))) of
        true -> nil;
        false ->
            Pem = x509_load_ca_argument(CaPemOrPath),
            tls_connect_impl(Host, Port, tls_client_cfg(Sni, "", Pem, true), 15000)
    end.

%% Parse a millisecond option: default when absent, -2 when it is not a plain decimal of at most 9 digits.
% local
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

%% Client suite option: "" offers both (ChaCha20 first), "aes128gcm" or "chacha20" offer one; nil if unknown.
% local
% -spec tls_client_suites(string()) -> list(integer()) | nil.
tls_client_suites(S) ->
    case (S =:= "") of
        true -> [4867, 4865];
        false -> case (S =:= "aes128gcm") of
            true -> [4865];
            false -> case (S =:= "chacha20") of
                true -> [4867];
                false -> nil
            end
        end
    end.

%% Server suite option: 0 follows the client's order, else the only permitted suite; -1 if unknown.
% local
% -spec tls_server_suite(string()) -> integer().
tls_server_suite(S) ->
    case (S =:= "") of
        true -> 0;
        false -> case (S =:= "aes128gcm") of
            true -> 4865;
            false -> case (S =:= "chacha20") of
                true -> 4867;
                false -> -1
            end
        end
    end.

%% Client mTLS identity from options as (cons (cons kind key) chain): 'client-cert-pem / 'client-key-pem
%% (PEM text or paths), or raw 'client-cert-der / 'client-key / 'client-key-kind. Kind 'none means no
%% identity is configured; nil means it is incomplete, unparsable or holds an out-of-range key.
% local
% !caps: !fs-ro
% -spec tls_client_identity(#{atom() => string()}) -> {{atom(), string()}, list(string())} | nil.
tls_client_identity(Opts) ->
    CertPem = tls_load_pem_argument(al_map_get_or(Opts, 'client-cert-pem', "")),
    KeyPem = tls_load_pem_argument(al_map_get_or(Opts, 'client-key-pem', "")),
    CertDer = al_map_get_or(Opts, 'client-cert-der', ""),
    RawKey = al_map_get_or(Opts, 'client-key', ""),
    KindS = al_map_get_or(Opts, 'client-key-kind', ""),
    Chain = case (CertPem =:= "") of
        true ->
            case (CertDer =:= "") of
                true -> nil;
                false -> [CertDer]
            end;
        false -> acr_tls_parse_pem(CertPem)
    end,
    Key = case (not (KeyPem =:= "")) of
        true -> acr_tls_parse_ec_key(KeyPem);
        false -> case (RawKey =:= "") of
            true -> nil;
            false -> case (KindS =:= "p256") of
                true -> al_cons(p256, RawKey);
                false -> case ((KindS =:= "") orelse (KindS =:= "ed25519")) of
                    true -> al_cons(ed25519, RawKey);
                    false -> nil
                end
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

%% Connect with an options map (all values strings): 'ca-pem (PEM or path; when set the server chain and
%% sni are verified, failing closed), 'pin (32-byte Ed25519 key), 'alpn ("h2,http/1.1"), 'cipher-pref
%% ("aes128gcm" or "chacha20"), 'timeout-ms, and the client identity options of tls-client-identity.
%% Invalid options return nil before connecting.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect_opts(string(), integer(), string(), #{atom() => string()}) -> tlsconnection() | nil.
acr_tls_connect_opts(Host, Port, Sni, Opts) ->
    CaArg = al_map_get_or(Opts, 'ca-pem', ""),
    Pin = al_map_get_or(Opts, pin, ""),
    AlpnS = al_map_get_or(Opts, alpn, ""),
    Suites = tls_client_suites(al_map_get_or(Opts, 'cipher-pref', "")),
    Timeout = tls_opt_ms(Opts, 'timeout-ms', 15000),
    Ident = tls_client_identity(Opts),
    case ((Suites =:= nil orelse Suites =:= []) orelse
        (Ident =:= nil orelse Ident =:= []) orelse
        (Timeout < 0) orelse
        (not al_truthy(tls_alpn_csv_ok(AlpnS, 0))) orelse
        (not ((Pin =:= "") orelse (al_len(Pin) =:= 32))) orelse
        ((not (CaArg =:= "")) andalso (not al_truthy(https_wire_atom_p(Sni))))) of
        true -> nil;
        false ->
            Pem = case (CaArg =:= "") of
                true -> "";
                false -> x509_load_ca_argument(CaArg)
            end,
            HasId = (not (al_car(al_car(Ident)) =:= none)),
            Cfg = make_tlsclientcfg(
                Sni,
                Pin,
                Pem,
                (not (CaArg =:= "")),
                Suites,
                tls_alpn_csv(AlpnS, 0, nil),
                case al_truthy(HasId) of
                    true -> al_cdr(Ident);
                    false -> nil
                end,
                case al_truthy(HasId) of
                    true -> al_cdr(al_car(Ident));
                    false -> ""
                end,
                case al_truthy(HasId) of
                    true -> al_car(al_car(Ident));
                    false -> none
                end
            ),
            tls_connect_impl(Host, Port, Cfg, Timeout)
    end.

%% Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil.
% local
% -spec der_read_tlv(string(), integer(), integer()) -> list(integer()) | nil.
der_read_tlv(Buf, Off, End) ->
    case (al_wrap((Off + 2)) > End) of
        true -> nil;
        false ->
            Tag = al_at(Buf, Off),
            L0 = al_at(Buf, al_wrap((Off + 1))),
            case (L0 < 128) of
                true -> Vstart = al_wrap((Off + 2)),
                Vend = al_wrap((al_wrap((Off + 2)) + L0)),
                case (Vend > End) of
                    true -> nil;
                    false -> [Tag, Vstart, Vend, Vend]
                end;
                false -> case (L0 =:= 129) of
                    true -> case (al_wrap((Off + 3)) > End) of
                        true -> nil;
                        false ->
                            Vlen = al_at(Buf, al_wrap((Off + 2))),
                            Vstart_1 = al_wrap((Off + 3)),
                            Vend_1 = al_wrap((Vstart_1 + Vlen)),
                            case ((Vlen < 128) orelse (Vend_1 > End)) of
                                true -> nil;
                                false -> [Tag, Vstart_1, Vend_1, Vend_1]
                            end
                    end;
                    false -> case (L0 =:= 130) of
                        true -> case (al_wrap((Off + 4)) > End) of
                            true -> nil;
                            false ->
                                Vlen_1 = (al_wrap((al_at(Buf, al_wrap((Off + 2))) bsl 8)) bor al_at(Buf, al_wrap((Off + 3)))),
                                Vstart_2 = al_wrap((Off + 4)),
                                Vend_2 = al_wrap((Vstart_2 + Vlen_1)),
                                case ((Vlen_1 < 256) orelse (Vend_2 > End)) of
                                    true -> nil;
                                    false -> [Tag, Vstart_2, Vend_2, Vend_2]
                                end
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Skip n ASN.1 DER TLVs in buf[off..end), returning the next offset or -1 on malformed DER.
% local
% -spec der_skip_n(string(), integer(), integer(), integer()) -> integer().
der_skip_n(Buf, Off, End, N) ->
    case (N =< 0) of
        true -> Off;
        false ->
            Tlv = der_read_tlv(Buf, Off, End),
            case (Tlv =:= nil orelse Tlv =:= []) of
                true -> -1;
                false -> der_skip_n(Buf, al_nth(3, Tlv), End, al_wrap((N - 1)))
            end
    end.

make_x509publickey(Kind, Key, Exponent) -> #x509publickey{kind = Kind, key = Key, exponent = Exponent}.
x509publickey_p(X) -> is_record(X, x509publickey).
x509publickey_kind(#x509publickey{kind = Val}) -> Val.
x509publickey_with_kind(Rec, Val) -> Rec#x509publickey{kind = Val}.
x509publickey_key(#x509publickey{key = Val}) -> Val.
x509publickey_with_key(Rec, Val) -> Rec#x509publickey{key = Val}.
x509publickey_exponent(#x509publickey{exponent = Val}) -> Val.
x509publickey_with_exponent(Rec, Val) -> Rec#x509publickey{exponent = Val}.

make_x509extensions(SanDnsNames, SanIpNames, SanPresent, IsCa, PathLen, KeyUsagePresent, KeyCertSign, DigitalSignature, EkuServerAuth, EkuClientAuth) -> #x509extensions{san_dns_names = SanDnsNames, san_ip_names = SanIpNames, san_present = SanPresent, is_ca = IsCa, path_len = PathLen, key_usage_present = KeyUsagePresent, key_cert_sign = KeyCertSign, digital_signature = DigitalSignature, eku_server_auth = EkuServerAuth, eku_client_auth = EkuClientAuth}.
x509extensions_p(X) -> is_record(X, x509extensions).
x509extensions_san_dns_names(#x509extensions{san_dns_names = Val}) -> Val.
x509extensions_with_san_dns_names(Rec, Val) -> Rec#x509extensions{san_dns_names = Val}.
x509extensions_san_ip_names(#x509extensions{san_ip_names = Val}) -> Val.
x509extensions_with_san_ip_names(Rec, Val) -> Rec#x509extensions{san_ip_names = Val}.
x509extensions_san_present(#x509extensions{san_present = Val}) -> Val.
x509extensions_with_san_present(Rec, Val) -> Rec#x509extensions{san_present = Val}.
x509extensions_is_ca(#x509extensions{is_ca = Val}) -> Val.
x509extensions_with_is_ca(Rec, Val) -> Rec#x509extensions{is_ca = Val}.
x509extensions_path_len(#x509extensions{path_len = Val}) -> Val.
x509extensions_with_path_len(Rec, Val) -> Rec#x509extensions{path_len = Val}.
x509extensions_key_usage_present(#x509extensions{key_usage_present = Val}) -> Val.
x509extensions_with_key_usage_present(Rec, Val) -> Rec#x509extensions{key_usage_present = Val}.
x509extensions_key_cert_sign(#x509extensions{key_cert_sign = Val}) -> Val.
x509extensions_with_key_cert_sign(Rec, Val) -> Rec#x509extensions{key_cert_sign = Val}.
x509extensions_digital_signature(#x509extensions{digital_signature = Val}) -> Val.
x509extensions_with_digital_signature(Rec, Val) -> Rec#x509extensions{digital_signature = Val}.
x509extensions_eku_server_auth(#x509extensions{eku_server_auth = Val}) -> Val.
x509extensions_with_eku_server_auth(Rec, Val) -> Rec#x509extensions{eku_server_auth = Val}.
x509extensions_eku_client_auth(#x509extensions{eku_client_auth = Val}) -> Val.
x509extensions_with_eku_client_auth(Rec, Val) -> Rec#x509extensions{eku_client_auth = Val}.

make_x509certificate(Der, Tbs, SigAlg, Signature, Issuer, Subject, NotBefore, NotAfter, CommonName, SanDnsNames, SanIpNames, SanPresent, IsCa, PathLen, KeyUsagePresent, KeyCertSign, DigitalSignature, EkuServerAuth, PublicKey, EkuClientAuth) -> #x509certificate{der = Der, tbs = Tbs, sig_alg = SigAlg, signature = Signature, issuer = Issuer, subject = Subject, not_before = NotBefore, not_after = NotAfter, common_name = CommonName, san_dns_names = SanDnsNames, san_ip_names = SanIpNames, san_present = SanPresent, is_ca = IsCa, path_len = PathLen, key_usage_present = KeyUsagePresent, key_cert_sign = KeyCertSign, digital_signature = DigitalSignature, eku_server_auth = EkuServerAuth, public_key = PublicKey, eku_client_auth = EkuClientAuth}.
x509certificate_p(X) -> is_record(X, x509certificate).
x509certificate_der(#x509certificate{der = Val}) -> Val.
x509certificate_with_der(Rec, Val) -> Rec#x509certificate{der = Val}.
x509certificate_tbs(#x509certificate{tbs = Val}) -> Val.
x509certificate_with_tbs(Rec, Val) -> Rec#x509certificate{tbs = Val}.
x509certificate_sig_alg(#x509certificate{sig_alg = Val}) -> Val.
x509certificate_with_sig_alg(Rec, Val) -> Rec#x509certificate{sig_alg = Val}.
x509certificate_signature(#x509certificate{signature = Val}) -> Val.
x509certificate_with_signature(Rec, Val) -> Rec#x509certificate{signature = Val}.
x509certificate_issuer(#x509certificate{issuer = Val}) -> Val.
x509certificate_with_issuer(Rec, Val) -> Rec#x509certificate{issuer = Val}.
x509certificate_subject(#x509certificate{subject = Val}) -> Val.
x509certificate_with_subject(Rec, Val) -> Rec#x509certificate{subject = Val}.
x509certificate_not_before(#x509certificate{not_before = Val}) -> Val.
x509certificate_with_not_before(Rec, Val) -> Rec#x509certificate{not_before = Val}.
x509certificate_not_after(#x509certificate{not_after = Val}) -> Val.
x509certificate_with_not_after(Rec, Val) -> Rec#x509certificate{not_after = Val}.
x509certificate_common_name(#x509certificate{common_name = Val}) -> Val.
x509certificate_with_common_name(Rec, Val) -> Rec#x509certificate{common_name = Val}.
x509certificate_san_dns_names(#x509certificate{san_dns_names = Val}) -> Val.
x509certificate_with_san_dns_names(Rec, Val) -> Rec#x509certificate{san_dns_names = Val}.
x509certificate_san_ip_names(#x509certificate{san_ip_names = Val}) -> Val.
x509certificate_with_san_ip_names(Rec, Val) -> Rec#x509certificate{san_ip_names = Val}.
x509certificate_san_present(#x509certificate{san_present = Val}) -> Val.
x509certificate_with_san_present(Rec, Val) -> Rec#x509certificate{san_present = Val}.
x509certificate_is_ca(#x509certificate{is_ca = Val}) -> Val.
x509certificate_with_is_ca(Rec, Val) -> Rec#x509certificate{is_ca = Val}.
x509certificate_path_len(#x509certificate{path_len = Val}) -> Val.
x509certificate_with_path_len(Rec, Val) -> Rec#x509certificate{path_len = Val}.
x509certificate_key_usage_present(#x509certificate{key_usage_present = Val}) -> Val.
x509certificate_with_key_usage_present(Rec, Val) -> Rec#x509certificate{key_usage_present = Val}.
x509certificate_key_cert_sign(#x509certificate{key_cert_sign = Val}) -> Val.
x509certificate_with_key_cert_sign(Rec, Val) -> Rec#x509certificate{key_cert_sign = Val}.
x509certificate_digital_signature(#x509certificate{digital_signature = Val}) -> Val.
x509certificate_with_digital_signature(Rec, Val) -> Rec#x509certificate{digital_signature = Val}.
x509certificate_eku_server_auth(#x509certificate{eku_server_auth = Val}) -> Val.
x509certificate_with_eku_server_auth(Rec, Val) -> Rec#x509certificate{eku_server_auth = Val}.
x509certificate_public_key(#x509certificate{public_key = Val}) -> Val.
x509certificate_with_public_key(Rec, Val) -> Rec#x509certificate{public_key = Val}.
x509certificate_eku_client_auth(#x509certificate{eku_client_auth = Val}) -> Val.
x509certificate_with_eku_client_auth(Rec, Val) -> Rec#x509certificate{eku_client_auth = Val}.

%% Compare an OID value against its compact DER value octets.
% local
% -spec der_oid_equal(string(), list(integer()), string()) -> boolean().
der_oid_equal(Buf, Tlv, Value) ->
    ((al_nth(0, Tlv) =:= 6) andalso (al_sub(Buf, al_nth(1, Tlv), al_nth(2, Tlv)) =:= Value)).

%% Map supported X.509 signature OIDs to internal names.
% local
% -spec x509_signature_kind(string(), list(integer())) -> atom() | nil.
x509_signature_kind(Buf, Alg) ->
    Oid = der_read_tlv(Buf, al_nth(1, Alg), al_nth(2, Alg)),
    case (Oid =:= nil orelse Oid =:= []) of
        true -> nil;
        false ->
            V = al_sub(Buf, al_nth(1, Oid), al_nth(2, Oid)),
            case (V =:= (bytes_byte(43) ++ bytes_byte(101) ++ bytes_byte(112))) of
                true -> ed25519;
                false -> case (V =:= (bytes_byte(42) ++ bytes_byte(134) ++ bytes_byte(72) ++ bytes_byte(206) ++ bytes_byte(61) ++ bytes_byte(4) ++ bytes_byte(3) ++ bytes_byte(2))) of
                    true -> 'ecdsa-sha256';
                    false -> case (V =:= (bytes_byte(42) ++ bytes_byte(134) ++ bytes_byte(72) ++ bytes_byte(134) ++ bytes_byte(247) ++ bytes_byte(13) ++ bytes_byte(1) ++ bytes_byte(1) ++ bytes_byte(11))) of
                        true -> 'rsa-sha256';
                        false -> case (V =:= (bytes_byte(42) ++ bytes_byte(134) ++ bytes_byte(72) ++ bytes_byte(134) ++ bytes_byte(247) ++ bytes_byte(13) ++ bytes_byte(1) ++ bytes_byte(1) ++ bytes_byte(10))) of
                            true -> 'rsa-pss-sha256';
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Read a small nonnegative DER INTEGER, rejecting values outside fixnum range.
% local
% -spec der_small_uint_loop(string(), integer(), integer(), integer()) -> integer() | nil.
der_small_uint_loop(Buf, Off, End, V) ->
    case (Off =:= End) of
        true -> V;
        false -> case (V > 4503599627370495) of
            true -> nil;
            false -> der_small_uint_loop(Buf, al_wrap((Off + 1)), End, al_wrap((al_wrap((V * 256)) + al_at(Buf, Off))))
        end
    end.

%% Decode one canonical DER INTEGER used for exponents and path lengths.
% local
% -spec der_unsigned_value(string(), list(integer())) -> integer() | nil.
der_unsigned_value(Buf, Tlv) ->
    Start = al_nth(1, Tlv),
    End = al_nth(2, Tlv),
    N = al_wrap((End - Start)),
    case ((not (al_nth(0, Tlv) =:= 2)) orelse
        (N =:= 0) orelse
        (not ((al_at(Buf, Start) band 128) =:= 0)) orelse
        ((N > 1) andalso
            (al_at(Buf, Start) =:= 0) andalso
            ((al_at(Buf, al_wrap((Start + 1))) band 128) =:= 0))) of
        true -> nil;
        false -> der_small_uint_loop(Buf, Start, End, 0)
    end.

%% Decode Ed25519, P-256 or RSA SubjectPublicKeyInfo.
% local
% -spec x509_parse_spki(string(), list(integer())) -> x509publickey() | nil.
x509_parse_spki(Buf, Spki) ->
    Alg = der_read_tlv(Buf, al_nth(1, Spki), al_nth(2, Spki)),
    Bits = case (Alg =:= nil orelse Alg =:= []) of
        true -> nil;
        false -> der_read_tlv(Buf, al_nth(3, Alg), al_nth(2, Spki))
    end,
    case ((Alg =:= nil orelse Alg =:= []) orelse
        (Bits =:= nil orelse Bits =:= []) orelse
        (not (al_nth(0, Alg) =:= 48)) orelse
        (not (al_nth(0, Bits) =:= 3)) orelse
        (al_nth(2, Bits) =< al_nth(1, Bits)) orelse
        (not (al_at(Buf, al_nth(1, Bits)) =:= 0)) orelse
        (not (al_nth(3, Bits) =:= al_nth(2, Spki)))) of
        true -> nil;
        false ->
            Oid = der_read_tlv(Buf, al_nth(1, Alg), al_nth(2, Alg)),
            Key = al_sub(Buf, al_wrap((al_nth(1, Bits) + 1)), al_nth(2, Bits)),
            case (Oid =:= nil orelse Oid =:= []) of
                true -> nil;
                false ->
                    Ov = al_sub(Buf, al_nth(1, Oid), al_nth(2, Oid)),
                    case (Ov =:= (bytes_byte(43) ++ bytes_byte(101) ++ bytes_byte(112))) of
                        true -> case ((al_len(Key) =:= 32) andalso (al_nth(3, Oid) =:= al_nth(2, Alg))) of
                            true -> make_x509publickey(ed25519, Key, 0);
                            false -> nil
                        end;
                        false -> case (Ov =:= (bytes_byte(42) ++ bytes_byte(134) ++ bytes_byte(72) ++ bytes_byte(206) ++ bytes_byte(61) ++ bytes_byte(2) ++ bytes_byte(1))) of
                            true -> Curve = der_read_tlv(Buf, al_nth(3, Oid), al_nth(2, Alg)),
                            case ((not (Curve =:= nil orelse Curve =:= [])) andalso
                                al_truthy(der_oid_equal(
                                    Buf,
                                    Curve,
                                    (bytes_byte(42) ++ bytes_byte(134) ++ bytes_byte(72) ++ bytes_byte(206) ++ bytes_byte(61) ++ bytes_byte(3) ++ bytes_byte(1) ++ bytes_byte(7))
                                )) andalso
                                (not al_null(p256_decode_public(Key)))) of
                                true -> make_x509publickey(p256, Key, 0);
                                false -> nil
                            end;
                            false -> case (Ov =:= (bytes_byte(42) ++ bytes_byte(134) ++ bytes_byte(72) ++ bytes_byte(134) ++ bytes_byte(247) ++ bytes_byte(13) ++ bytes_byte(1) ++ bytes_byte(1) ++ bytes_byte(1))) of
                                true -> x509_parse_rsa_key(Key);
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Decode the RSAPublicKey SEQUENCE nested in an RSA SPKI bit string.
% local
% -spec x509_parse_rsa_key(string()) -> x509publickey() | nil.
x509_parse_rsa_key(Wire) ->
    Seq = der_read_tlv(Wire, 0, al_len(Wire)),
    case ((Seq =:= nil orelse Seq =:= []) orelse
        (not (al_nth(0, Seq) =:= 48)) orelse
        (not (al_nth(3, Seq) =:= al_len(Wire)))) of
        true -> nil;
        false ->
            Nt = der_read_tlv(Wire, al_nth(1, Seq), al_nth(2, Seq)),
            Et = case (Nt =:= nil orelse Nt =:= []) of
                true -> nil;
                false -> der_read_tlv(Wire, al_nth(3, Nt), al_nth(2, Seq))
            end,
            case ((Nt =:= nil orelse Nt =:= []) orelse
                (Et =:= nil orelse Et =:= []) orelse
                (not (al_nth(3, Et) =:= al_nth(2, Seq)))) of
                true -> nil;
                false ->
                    E = der_unsigned_value(Wire, Et),
                    NStart = al_nth(1, Nt),
                    NStart_1 = case ((al_nth(2, Nt) > NStart) andalso (al_at(Wire, NStart) =:= 0)) of
                        true -> al_wrap((NStart + 1));
                        false -> NStart
                    end,
                    NLen = al_wrap((al_nth(2, Nt) - NStart_1)),
                    case ((E =:= nil orelse E =:= []) orelse
                        (not (al_nth(0, Nt) =:= 2)) orelse
                        (NLen < 256) orelse
                        (NLen > 512) orelse
                        (al_wrap((al_nth(2, Nt) - al_nth(1, Nt))) =< 1) orelse
                        (not (al_at(Wire, al_nth(1, Nt)) =:= 0)) orelse
                        (not ((al_at(Wire, NStart_1) band 128) =:= 128)) orelse
                        ((al_at(Wire, al_wrap((al_nth(1, Nt) + 1))) band 128) =:= 0) orelse
                        (E =< 1) orelse
                        ((E band 1) =:= 0)) of
                        true -> nil;
                        false -> make_x509publickey(rsa, al_sub(Wire, NStart_1, al_nth(2, Nt)), E)
                    end
            end
    end.

%% Parse two decimal digits at a fixed offset, returning -1 on malformed input.
% local
% -spec decimal_2(string(), integer()) -> integer().
decimal_2(S, Off) ->
    case ((al_wrap((Off + 2)) > al_len(S)) orelse
        (al_at(S, Off) < 48) orelse
        (al_at(S, Off) > 57) orelse
        (al_at(S, al_wrap((Off + 1))) < 48) orelse
        (al_at(S, al_wrap((Off + 1))) > 57)) of
        true -> -1;
        false -> al_wrap((al_wrap((al_wrap((al_at(S, Off) - 48)) * 10)) + al_wrap((al_at(S, al_wrap((Off + 1))) - 48))))
    end.

%% Gregorian leap-year predicate.
% local
% -spec leap_year(integer()) -> boolean().
leap_year(Year) ->
    ((al_mod(Year, 400) =:= 0) orelse
        ((not (al_mod(Year, 100) =:= 0)) andalso (al_mod(Year, 4) =:= 0))).

%% Count complete days before a year from the Unix epoch.
% local
% -spec days_before_year(integer(), integer(), integer()) -> integer().
days_before_year(Year, Cur, Days) ->
    case (Cur >= Year) of
        true -> Days;
        false ->
            days_before_year(
                Year,
                al_wrap((Cur + 1)),
                al_wrap((Days + case al_truthy(leap_year(Cur)) of
                    true -> 366;
                    false -> 365
                end))
            )
    end.

%% Days in one Gregorian month.
% local
% -spec month_days(integer(), integer()) -> integer().
month_days(Year, Month) ->
    case ((Month =:= 1) orelse
        (Month =:= 3) orelse
        (Month =:= 5) orelse
        (Month =:= 7) orelse
        (Month =:= 8) orelse
        (Month =:= 10) orelse
        (Month =:= 12)) of
        true -> 31;
        false -> case (Month =:= 2) of
            true -> case al_truthy(leap_year(Year)) of
                true -> 29;
                false -> 28
            end;
            false -> 30
        end
    end.

%% Count complete days before a month.
% local
% -spec days_before_month(integer(), integer(), integer(), integer()) -> integer().
days_before_month(Year, Month, Cur, Days) ->
    case (Cur >= Month) of
        true -> Days;
        false -> days_before_month(Year, Month, al_wrap((Cur + 1)), al_wrap((Days + month_days(Year, Cur))))
    end.

%% Convert a validated UTC calendar tuple to Unix seconds.
% local
% -spec calendar_to_epoch(integer(), integer(), integer(), integer(), integer(), integer()) -> integer().
calendar_to_epoch(Year, Month, Day, Hour, Minute, Second) ->
    case ((Year < 1970) orelse
        (Year > 9999) orelse
        (Month < 1) orelse
        (Month > 12) orelse
        (Day < 1) orelse
        (Day > month_days(Year, Month)) orelse
        (Hour < 0) orelse
        (Hour > 23) orelse
        (Minute < 0) orelse
        (Minute > 59) orelse
        (Second < 0) orelse
        (Second > 59)) of
        true -> -1;
        false -> al_wrap((al_wrap((al_wrap((days_before_year(Year, 1970, 0) + al_wrap((days_before_month(Year, Month, 1, 0) + al_wrap((Day - 1)))))) * 86400)) + al_wrap((al_wrap((Hour * 3600)) + al_wrap((al_wrap((Minute * 60)) + Second))))))
    end.

%% Decode canonical Zulu UTCTime or GeneralizedTime to Unix seconds, rejecting non-digit years.
% local
% -spec x509_time(string(), list(integer())) -> integer().
x509_time(Buf, Tlv) ->
    S = al_sub(Buf, al_nth(1, Tlv), al_nth(2, Tlv)),
    Tag = al_nth(0, Tlv),
    General = (Tag =:= 24),
    Want = case al_truthy(General) of
        true -> 15;
        false -> 13
    end,
    case ((not (al_truthy(General) orelse (Tag =:= 23))) orelse
        (not (al_len(S) =:= Want)) orelse
        (not (al_at(S, al_wrap((Want - 1))) =:= 90))) of
        true -> -1;
        false ->
            Yy = decimal_2(S, 0),
            Ylo = case al_truthy(General) of
                true -> decimal_2(S, 2);
                false -> 0
            end,
            case ((Yy < 0) orelse (Ylo < 0)) of
                true -> -1;
                false ->
                    Year = case al_truthy(General) of
                        true -> al_wrap((al_wrap((Yy * 100)) + Ylo));
                        false -> case (Yy >= 50) of
                            true -> al_wrap((1900 + Yy));
                            false -> al_wrap((2000 + Yy))
                        end
                    end,
                    Off = case al_truthy(General) of
                        true -> 4;
                        false -> 2
                    end,
                    calendar_to_epoch(
                        Year,
                        decimal_2(S, Off),
                        decimal_2(S, al_wrap((Off + 2))),
                        decimal_2(S, al_wrap((Off + 4))),
                        decimal_2(S, al_wrap((Off + 6))),
                        decimal_2(S, al_wrap((Off + 8)))
                    )
            end
    end.

%% Extract the first commonName value from a Name.
% local
% -spec x509_name_cn(string(), list(integer()), integer()) -> string().
x509_name_cn(Buf, Name, Off) ->
    case (Off >= al_nth(2, Name)) of
        true -> "";
        false ->
            Setv = der_read_tlv(Buf, Off, al_nth(2, Name)),
            case ((Setv =:= nil orelse Setv =:= []) orelse (not (al_nth(0, Setv) =:= 49))) of
                true -> "";
                false ->
                    Seq = der_read_tlv(Buf, al_nth(1, Setv), al_nth(2, Setv)),
                    case ((Seq =:= nil orelse Seq =:= []) orelse (not (al_nth(0, Seq) =:= 48))) of
                        true -> x509_name_cn(Buf, Name, al_nth(3, Setv));
                        false ->
                            Oid = der_read_tlv(Buf, al_nth(1, Seq), al_nth(2, Seq)),
                            Val = case (Oid =:= nil orelse Oid =:= []) of
                                true -> nil;
                                false -> der_read_tlv(Buf, al_nth(3, Oid), al_nth(2, Seq))
                            end,
                            case ((not (Oid =:= nil orelse Oid =:= [])) andalso
                                (not (Val =:= nil orelse Val =:= [])) andalso
                                al_truthy(der_oid_equal(Buf, Oid, (bytes_byte(85) ++ bytes_byte(4) ++ bytes_byte(3))))) of
                                true -> al_sub(Buf, al_nth(1, Val), al_nth(2, Val));
                                false -> x509_name_cn(Buf, Name, al_nth(3, Setv))
                            end
                    end
            end
    end.

%% Default extension state: DNS/IP SANs, SAN-presence, CA, pathLen, KU, keyCertSign, digitalSignature,
%% EKU serverAuth and EKU clientAuth (an absent EKU permits every purpose).
% local
% -spec x509_extension_defaults() -> x509extensions().
x509_extension_defaults() ->
    make_x509extensions(nil, nil, nil, nil, -1, nil, nil, nil, true, true).

%% Decode dNSName and IPv4/IPv6 iPAddress GeneralNames into typed lists, or nil on malformed SAN DER.
% local
% -spec x509_san_loop(string(), integer(), integer(), list(string()), list(string())) -> {list(string()), list(string())} | nil.
x509_san_loop(Buf, Off, End, DnsAcc, IpAcc) ->
    case (Off =:= End) of
        true -> al_cons(lists:reverse(DnsAcc), lists:reverse(IpAcc));
        false ->
            Name = der_read_tlv(Buf, Off, End),
            case (Name =:= nil orelse Name =:= []) of
                true -> nil;
                false -> case (al_nth(0, Name) =:= 130) of
                    true -> x509_san_loop(
                        Buf,
                        al_nth(3, Name),
                        End,
                        al_cons(al_sub(Buf, al_nth(1, Name), al_nth(2, Name)), DnsAcc),
                        IpAcc
                    );
                    false -> case (al_nth(0, Name) =:= 135) of
                        true -> N = al_wrap((al_nth(2, Name) - al_nth(1, Name))),
                        case (N =:= 4) of
                            true -> x509_san_loop(
                                Buf,
                                al_nth(3, Name),
                                End,
                                DnsAcc,
                                al_cons((al_str(al_at(Buf, al_nth(1, Name))) ++ "." ++ al_str(al_at(Buf, al_wrap((al_nth(1, Name) + 1)))) ++ "." ++ al_str(al_at(Buf, al_wrap((al_nth(1, Name) + 2)))) ++ "." ++ al_str(al_at(Buf, al_wrap((al_nth(1, Name) + 3))))), IpAcc)
                            );
                            false -> case (N =:= 16) of
                                true -> x509_san_loop(
                                    Buf,
                                    al_nth(3, Name),
                                    End,
                                    DnsAcc,
                                    al_cons(format_ipv6_hex(al_sub(Buf, al_nth(1, Name), al_nth(2, Name)), 0, nil), IpAcc)
                                );
                                false -> nil
                            end
                        end;
                        false -> x509_san_loop(Buf, al_nth(3, Name), End, DnsAcc, IpAcc)
                    end
                end
            end
    end.

%% Validate X.690 DER OID value octets: non-empty, terminated, no leading 0x80 subidentifier padding.
% local
% -spec der_oid_valid_loop(string(), integer(), integer(), boolean()) -> boolean().
der_oid_valid_loop(Buf, Off, End, AtStart) ->
    case (Off >= End) of
        true -> AtStart;
        false ->
            B = al_at(Buf, Off),
            case (al_truthy(AtStart) andalso (B =:= 128)) of
                true -> nil;
                false -> case (B >= 128) of
                    true -> der_oid_valid_loop(Buf, al_wrap((Off + 1)), End, nil);
                    false -> der_oid_valid_loop(Buf, al_wrap((Off + 1)), End, true)
                end
            end
    end.

%% Validate all EKU OID TLVs in a SEQUENCE and return (cons has-server-auth has-client-auth), where
%% anyExtendedKeyUsage grants both, or nil on malformed DER.
% local
% -spec x509_eku_walk(string(), integer(), integer(), boolean(), boolean()) -> {boolean(), boolean()} | nil.
x509_eku_walk(Buf, Off, End, Server, Client) ->
    case (Off >= End) of
        true -> al_cons(Server, Client);
        false ->
            Tlv = der_read_tlv(Buf, Off, End),
            case ((Tlv =:= nil orelse Tlv =:= []) orelse
                (not (al_nth(0, Tlv) =:= 6)) orelse
                (al_nth(1, Tlv) >= al_nth(2, Tlv)) orelse
                (not al_truthy(der_oid_valid_loop(Buf, al_nth(1, Tlv), al_nth(2, Tlv), true)))) of
                true -> nil;
                false ->
                    Ov = al_sub(Buf, al_nth(1, Tlv), al_nth(2, Tlv)),
                    Kp = (bytes_byte(43) ++ bytes_byte(6) ++ bytes_byte(1) ++ bytes_byte(5) ++ bytes_byte(5) ++ bytes_byte(7) ++ bytes_byte(3)),
                    Any = (Ov =:= (bytes_byte(85) ++ bytes_byte(29) ++ bytes_byte(37) ++ bytes_byte(0))),
                    x509_eku_walk(
                        Buf,
                        al_nth(3, Tlv),
                        End,
                        case Server of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case Any of
                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                    _ ->
                                        (Ov =:= (Kp ++ bytes_byte(1)))
                                end
                        end,
                        case Client of
                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                            _ ->
                                case Any of
                                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                    _ ->
                                        (Ov =:= (Kp ++ bytes_byte(2)))
                                end
                        end
                    )
            end
    end.

%% Apply one recognized X.509 extension to the path-validation state.
% local
% -spec x509_apply_extension(string(), list(integer()), x509extensions()) -> x509extensions() | nil.
x509_apply_extension(Buf, Ext, State) ->
    Oid = der_read_tlv(Buf, al_nth(1, Ext), al_nth(2, Ext)),
    Next0 = case (Oid =:= nil orelse Oid =:= []) of
        true -> nil;
        false -> der_read_tlv(Buf, al_nth(3, Oid), al_nth(2, Ext))
    end,
    Critical = ((not (Next0 =:= nil orelse Next0 =:= [])) andalso (al_nth(0, Next0) =:= 1)),
    Value = case al_truthy(Critical) of
        true -> der_read_tlv(Buf, al_nth(3, Next0), al_nth(2, Ext));
        false -> Next0
    end,
    case ((Oid =:= nil orelse Oid =:= []) orelse
        (Value =:= nil orelse Value =:= []) orelse
        (not (al_nth(0, Value) =:= 4)) orelse
        (not (al_nth(3, Value) =:= al_nth(2, Ext)))) of
        true -> nil;
        false ->
            Ov = al_sub(Buf, al_nth(1, Oid), al_nth(2, Oid)),
            InnerStart = al_nth(1, Value),
            InnerEnd = al_nth(2, Value),
            case (Ov =:= (bytes_byte(85) ++ bytes_byte(29) ++ bytes_byte(17))) of
                true -> Seq = der_read_tlv(Buf, InnerStart, InnerEnd),
                case ((Seq =:= nil orelse Seq =:= []) orelse
                    (not (al_nth(0, Seq) =:= 48)) orelse
                    (not (al_nth(3, Seq) =:= InnerEnd))) of
                    true -> nil;
                    false ->
                        Parsed = x509_san_loop(Buf, al_nth(1, Seq), al_nth(2, Seq), nil, nil),
                        case (Parsed =:= nil orelse Parsed =:= []) of
                            true -> nil;
                            false ->
                                make_x509extensions(
                                    al_car(Parsed),
                                    al_cdr(Parsed),
                                    true,
                                    x509extensions_is_ca(State),
                                    x509extensions_path_len(State),
                                    x509extensions_key_usage_present(State),
                                    x509extensions_key_cert_sign(State),
                                    x509extensions_digital_signature(State),
                                    x509extensions_eku_server_auth(State),
                                    x509extensions_eku_client_auth(State)
                                )
                        end
                end;
                false -> case (Ov =:= (bytes_byte(85) ++ bytes_byte(29) ++ bytes_byte(19))) of
                    true -> x509_parse_basic_constraints(Buf, InnerStart, InnerEnd, State);
                    false -> case (Ov =:= (bytes_byte(85) ++ bytes_byte(29) ++ bytes_byte(30))) of
                        true -> nil;
                        false -> case (Ov =:= (bytes_byte(85) ++ bytes_byte(29) ++ bytes_byte(15))) of
                            true -> Bits = der_read_tlv(Buf, InnerStart, InnerEnd),
                            case ((Bits =:= nil orelse Bits =:= []) orelse
                                (not (al_nth(0, Bits) =:= 3)) orelse
                                (not (al_nth(3, Bits) =:= InnerEnd)) orelse
                                (al_wrap((al_nth(2, Bits) - al_nth(1, Bits))) < 2)) of
                                true -> nil;
                                false ->
                                    Unused = al_at(Buf, al_nth(1, Bits)),
                                    Last = al_at(Buf, al_wrap((al_nth(2, Bits) - 1))),
                                    B0 = al_at(Buf, al_wrap((al_nth(1, Bits) + 1))),
                                    case ((Unused > 7) orelse
                                        (not ((Last band al_wrap((al_wrap((1 bsl (Unused band 63))) - 1))) =:= 0)) orelse
                                        ((Last band al_wrap((1 bsl (Unused band 63)))) =:= 0)) of
                                        true -> nil;
                                        false ->
                                            make_x509extensions(
                                                x509extensions_san_dns_names(State),
                                                x509extensions_san_ip_names(State),
                                                x509extensions_san_present(State),
                                                x509extensions_is_ca(State),
                                                x509extensions_path_len(State),
                                                true,
                                                (not ((B0 band 4) =:= 0)),
                                                (not ((B0 band 128) =:= 0)),
                                                x509extensions_eku_server_auth(State),
                                                x509extensions_eku_client_auth(State)
                                            )
                                    end
                            end;
                            false -> case (Ov =:= (bytes_byte(85) ++ bytes_byte(29) ++ bytes_byte(37))) of
                                true -> Seq_1 = der_read_tlv(Buf, InnerStart, InnerEnd),
                                case ((Seq_1 =:= nil orelse Seq_1 =:= []) orelse
                                    (not (al_nth(0, Seq_1) =:= 48)) orelse
                                    (not (al_nth(3, Seq_1) =:= InnerEnd)) orelse
                                    (al_nth(1, Seq_1) >= al_nth(2, Seq_1))) of
                                    true -> nil;
                                    false ->
                                        Ek = x509_eku_walk(Buf, al_nth(1, Seq_1), al_nth(2, Seq_1), nil, nil),
                                        case (Ek =:= nil orelse Ek =:= []) of
                                            true -> nil;
                                            false ->
                                                make_x509extensions(
                                                    x509extensions_san_dns_names(State),
                                                    x509extensions_san_ip_names(State),
                                                    x509extensions_san_present(State),
                                                    x509extensions_is_ca(State),
                                                    x509extensions_path_len(State),
                                                    x509extensions_key_usage_present(State),
                                                    x509extensions_key_cert_sign(State),
                                                    x509extensions_digital_signature(State),
                                                    al_car(Ek),
                                                    al_cdr(Ek)
                                                )
                                        end
                                end;
                                false -> case al_truthy(Critical) of
                                    true -> nil;
                                    false -> State
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Decode BasicConstraints strictly: the SEQUENCE holds an optional cA BOOLEAN (exactly one 0x00 or 0xFF octet)
%% and then an optional canonical pathLenConstraint INTEGER, nothing else; any other or trailing content is nil.
% local
% -spec x509_parse_basic_constraints(string(), integer(), integer(), x509extensions()) -> x509extensions() | nil.
x509_parse_basic_constraints(Buf, Start, End, State) ->
    Seq = der_read_tlv(Buf, Start, End),
    case ((Seq =:= nil orelse Seq =:= []) orelse
        (not (al_nth(0, Seq) =:= 48)) orelse
        (not (al_nth(3, Seq) =:= End))) of
        true -> nil;
        false ->
            Cend = al_nth(2, Seq),
            First = case (al_nth(1, Seq) =:= Cend) of
                true -> nil;
                false -> der_read_tlv(Buf, al_nth(1, Seq), Cend)
            end,
            BoolP = ((not (First =:= nil orelse First =:= [])) andalso (al_nth(0, First) =:= 1)),
            Bval = case (al_truthy(BoolP) andalso (al_wrap((al_nth(2, First) - al_nth(1, First))) =:= 1)) of
                true -> al_at(Buf, al_nth(1, First));
                false -> -1
            end,
            Poff = case al_truthy(BoolP) of
                true -> al_nth(3, First);
                false -> al_nth(1, Seq)
            end,
            Pt = case (Poff =:= Cend) of
                true -> nil;
                false -> der_read_tlv(Buf, Poff, Cend)
            end,
            Pv = case (Pt =:= nil orelse Pt =:= []) of
                true -> -1;
                false -> der_unsigned_value(Buf, Pt)
            end,
            case (((First =:= nil orelse First =:= []) andalso (not (al_nth(1, Seq) =:= Cend))) orelse
                (al_truthy(BoolP) andalso (not (Bval =:= 0)) andalso (not (Bval =:= 255))) orelse
                ((Pt =:= nil orelse Pt =:= []) andalso (not (Poff =:= Cend))) orelse
                ((not (Pt =:= nil orelse Pt =:= [])) andalso
                    ((Pv =:= nil orelse Pv =:= []) orelse (not (al_nth(3, Pt) =:= Cend))))) of
                true -> nil;
                false ->
                    make_x509extensions(
                        x509extensions_san_dns_names(State),
                        x509extensions_san_ip_names(State),
                        x509extensions_san_present(State),
                        (Bval =:= 255),
                        case (Pt =:= nil orelse Pt =:= []) of
                            true -> -1;
                            false -> al_int(Pv)
                        end,
                        x509extensions_key_usage_present(State),
                        x509extensions_key_cert_sign(State),
                        x509extensions_digital_signature(State),
                        x509extensions_eku_server_auth(State),
                        x509extensions_eku_client_auth(State)
                    )
            end
    end.

%% Walk the Extensions SEQUENCE and reject duplicates.
% local
% -spec x509_extensions_loop(string(), integer(), integer(), #{string() => boolean()}, x509extensions()) -> x509extensions() | nil.
x509_extensions_loop(Buf, Off, End, Seen, State) ->
    case (Off =:= End) of
        true -> State;
        false ->
            Ext = der_read_tlv(Buf, Off, End),
            case ((Ext =:= nil orelse Ext =:= []) orelse (not (al_nth(0, Ext) =:= 48))) of
                true -> nil;
                false ->
                    Oid = der_read_tlv(Buf, al_nth(1, Ext), al_nth(2, Ext)),
                    case (Oid =:= nil orelse Oid =:= []) of
                        true -> nil;
                        false ->
                            Ov = al_sub(Buf, al_nth(1, Oid), al_nth(2, Oid)),
                            case maps:is_key(Ov, Seen) of
                                true -> nil;
                                false ->
                                    Next = x509_apply_extension(Buf, Ext, State),
                                    case (Next =:= nil orelse Next =:= []) of
                                        true -> nil;
                                        false -> x509_extensions_loop(Buf, al_nth(3, Ext), End, al_put(Seen, Ov, true), Next)
                                    end
                            end
                    end
            end
    end.

%% Decode the optional v3 Extensions wrapper.
% local
% -spec x509_parse_extensions(string(), integer(), integer()) -> x509extensions() | nil.
x509_parse_extensions(Buf, Off, End) ->
    case (Off =:= End) of
        true -> x509_extension_defaults();
        false ->
            Wrap = der_read_tlv(Buf, Off, End),
            case ((Wrap =:= nil orelse Wrap =:= []) orelse
                (not (al_nth(0, Wrap) =:= 163)) orelse
                (not (al_nth(3, Wrap) =:= End))) of
                true -> nil;
                false ->
                    Seq = der_read_tlv(Buf, al_nth(1, Wrap), al_nth(2, Wrap)),
                    case ((Seq =:= nil orelse Seq =:= []) orelse
                        (not (al_nth(0, Seq) =:= 48)) orelse
                        (not (al_nth(3, Seq) =:= al_nth(2, Wrap)))) of
                        true -> nil;
                        false -> x509_extensions_loop(Buf, al_nth(1, Seq), al_nth(2, Seq), #{}, x509_extension_defaults())
                    end
            end
    end.

%% Parse the X.509 fields needed for TLS authentication and path validation.
% local
% -spec x509_parse_certificate(string()) -> x509certificate() | nil.
x509_parse_certificate(Der) ->
    Cert = der_read_tlv(Der, 0, al_len(Der)),
    case ((Cert =:= nil orelse Cert =:= []) orelse
        (not (al_nth(0, Cert) =:= 48)) orelse
        (not (al_nth(3, Cert) =:= al_len(Der)))) of
        true -> nil;
        false ->
            Tbs = der_read_tlv(Der, al_nth(1, Cert), al_nth(2, Cert)),
            OuterAlg = case (Tbs =:= nil orelse Tbs =:= []) of
                true -> nil;
                false -> der_read_tlv(Der, al_nth(3, Tbs), al_nth(2, Cert))
            end,
            Sigbits = case (OuterAlg =:= nil orelse OuterAlg =:= []) of
                true -> nil;
                false -> der_read_tlv(Der, al_nth(3, OuterAlg), al_nth(2, Cert))
            end,
            case ((Tbs =:= nil orelse Tbs =:= []) orelse
                (OuterAlg =:= nil orelse OuterAlg =:= []) orelse
                (Sigbits =:= nil orelse Sigbits =:= []) orelse
                (not (al_nth(0, Tbs) =:= 48)) orelse
                (not (al_nth(0, OuterAlg) =:= 48)) orelse
                (not (al_nth(0, Sigbits) =:= 3)) orelse
                (al_nth(2, Sigbits) =< al_nth(1, Sigbits)) orelse
                (not (al_nth(3, Sigbits) =:= al_nth(2, Cert))) orelse
                (not (al_at(Der, al_nth(1, Sigbits)) =:= 0))) of
                true -> nil;
                false ->
                    First = der_read_tlv(Der, al_nth(1, Tbs), al_nth(2, Tbs)),
                    Base = case ((not (First =:= nil orelse First =:= [])) andalso (al_nth(0, First) =:= 160)) of
                        true -> al_nth(3, First);
                        false -> al_nth(1, Tbs)
                    end,
                    Serial = der_read_tlv(Der, Base, al_nth(2, Tbs)),
                    InnerAlg = case (Serial =:= nil orelse Serial =:= []) of
                        true -> nil;
                        false -> der_read_tlv(Der, al_nth(3, Serial), al_nth(2, Tbs))
                    end,
                    Issuer = case (InnerAlg =:= nil orelse InnerAlg =:= []) of
                        true -> nil;
                        false -> der_read_tlv(Der, al_nth(3, InnerAlg), al_nth(2, Tbs))
                    end,
                    Validity = case (Issuer =:= nil orelse Issuer =:= []) of
                        true -> nil;
                        false -> der_read_tlv(Der, al_nth(3, Issuer), al_nth(2, Tbs))
                    end,
                    Subject = case (Validity =:= nil orelse Validity =:= []) of
                        true -> nil;
                        false -> der_read_tlv(Der, al_nth(3, Validity), al_nth(2, Tbs))
                    end,
                    Spki = case (Subject =:= nil orelse Subject =:= []) of
                        true -> nil;
                        false -> der_read_tlv(Der, al_nth(3, Subject), al_nth(2, Tbs))
                    end,
                    case ((Serial =:= nil orelse Serial =:= []) orelse
                        (InnerAlg =:= nil orelse InnerAlg =:= []) orelse
                        (Issuer =:= nil orelse Issuer =:= []) orelse
                        (Validity =:= nil orelse Validity =:= []) orelse
                        (Subject =:= nil orelse Subject =:= []) orelse
                        (Spki =:= nil orelse Spki =:= []) orelse
                        (not (al_nth(0, Issuer) =:= 48)) orelse
                        (not (al_nth(0, Validity) =:= 48)) orelse
                        (not (al_nth(0, Subject) =:= 48)) orelse
                        (not (al_nth(0, Spki) =:= 48)) orelse
                        (not (al_sub(Der, al_nth(3, Serial), al_nth(3, InnerAlg)) =:= al_sub(Der, al_nth(3, Tbs), al_nth(3, OuterAlg))))) of
                        true -> nil;
                        false ->
                            Nb = der_read_tlv(Der, al_nth(1, Validity), al_nth(2, Validity)),
                            Na = case (Nb =:= nil orelse Nb =:= []) of
                                true -> nil;
                                false -> der_read_tlv(Der, al_nth(3, Nb), al_nth(2, Validity))
                            end,
                            Key = x509_parse_spki(Der, Spki),
                            Ext = x509_parse_extensions(Der, al_nth(3, Spki), al_nth(2, Tbs)),
                            Kind = x509_signature_kind(Der, OuterAlg),
                            NbSec = case (Nb =:= nil orelse Nb =:= []) of
                                true -> -1;
                                false -> x509_time(Der, Nb)
                            end,
                            NaSec = case (Na =:= nil orelse Na =:= []) of
                                true -> -1;
                                false -> x509_time(Der, Na)
                            end,
                            case ((Nb =:= nil orelse Nb =:= []) orelse
                                (Na =:= nil orelse Na =:= []) orelse
                                (Key =:= nil orelse Key =:= []) orelse
                                (Ext =:= nil orelse Ext =:= []) orelse
                                (Kind =:= nil orelse Kind =:= []) orelse
                                (NbSec < 0) orelse
                                (NaSec < 0) orelse
                                (NbSec > NaSec) orelse
                                (not (al_nth(3, Na) =:= al_nth(2, Validity)))) of
                                true -> nil;
                                false ->
                                    make_x509certificate(
                                        Der,
                                        al_sub(Der, al_nth(1, Cert), al_nth(3, Tbs)),
                                        Kind,
                                        al_sub(Der, al_wrap((al_nth(1, Sigbits) + 1)), al_nth(2, Sigbits)),
                                        al_sub(Der, al_nth(3, InnerAlg), al_nth(3, Issuer)),
                                        al_sub(Der, al_nth(3, Validity), al_nth(3, Subject)),
                                        NbSec,
                                        NaSec,
                                        x509_name_cn(Der, Subject, al_nth(1, Subject)),
                                        x509extensions_san_dns_names(Ext),
                                        x509extensions_san_ip_names(Ext),
                                        x509extensions_san_present(Ext),
                                        x509extensions_is_ca(Ext),
                                        x509extensions_path_len(Ext),
                                        x509extensions_key_usage_present(Ext),
                                        x509extensions_key_cert_sign(Ext),
                                        x509extensions_digital_signature(Ext),
                                        x509extensions_eku_server_auth(Ext),
                                        Key,
                                        x509extensions_eku_client_auth(Ext)
                                    )
                            end
                    end
            end
    end.

%% Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo.
% local
% -spec tls_extract_cert_ed25519_pub(string()) -> string() | nil.
tls_extract_cert_ed25519_pub(CertDer) ->
    N = al_len(CertDer),
    CTlv = der_read_tlv(CertDer, 0, N),
    case ((CTlv =:= nil orelse CTlv =:= []) orelse
        (not (al_nth(0, CTlv) =:= 48)) orelse
        (not (al_nth(3, CTlv) =:= N))) of
        true -> nil;
        false ->
            Tbs = der_read_tlv(CertDer, al_nth(1, CTlv), al_nth(2, CTlv)),
            case ((Tbs =:= nil orelse Tbs =:= []) orelse (not (al_nth(0, Tbs) =:= 48))) of
                true -> nil;
                false ->
                    Tstart = al_nth(1, Tbs),
                    Tend = al_nth(2, Tbs),
                    First = der_read_tlv(CertDer, Tstart, Tend),
                    case (First =:= nil orelse First =:= []) of
                        true -> nil;
                        false ->
                            AfterVer = case (al_nth(0, First) =:= 160) of
                                true -> al_nth(3, First);
                                false -> Tstart
                            end,
                            SpkiOff = der_skip_n(CertDer, AfterVer, Tend, 5),
                            case (SpkiOff < 0) of
                                true -> nil;
                                false ->
                                    Spki = der_read_tlv(CertDer, SpkiOff, Tend),
                                    case ((Spki =:= nil orelse Spki =:= []) orelse (not (al_nth(0, Spki) =:= 48))) of
                                        true -> nil;
                                        false ->
                                            Alg = der_read_tlv(CertDer, al_nth(1, Spki), al_nth(2, Spki)),
                                            Bs = case (Alg =:= nil orelse Alg =:= []) of
                                                true -> nil;
                                                false -> der_read_tlv(CertDer, al_nth(3, Alg), al_nth(2, Spki))
                                            end,
                                            case ((Alg =:= nil orelse Alg =:= []) orelse
                                                (not (al_nth(0, Alg) =:= 48)) orelse
                                                (Bs =:= nil orelse Bs =:= []) orelse
                                                (not (al_nth(0, Bs) =:= 3))) of
                                                true -> nil;
                                                false ->
                                                    OidTlv = der_read_tlv(CertDer, al_nth(1, Alg), al_nth(2, Alg)),
                                                    BsStart = al_nth(1, Bs),
                                                    BsEnd = al_nth(2, Bs),
                                                    case ((OidTlv =:= nil orelse OidTlv =:= []) orelse
                                                        (not (al_nth(0, OidTlv) =:= 6)) orelse
                                                        (not (al_nth(3, OidTlv) =:= al_nth(2, Alg))) orelse
                                                        (not (al_nth(3, Bs) =:= al_nth(2, Spki))) orelse
                                                        (not (al_sub(CertDer, al_nth(1, OidTlv), al_nth(2, OidTlv)) =:= bytes_concat([bytes_byte(43), bytes_byte(101), bytes_byte(112)]))) orelse
                                                        (not (al_wrap((BsEnd - BsStart)) =:= 33)) orelse
                                                        (not (al_at(CertDer, BsStart) =:= 0))) of
                                                        true -> nil;
                                                        false -> al_sub(CertDer, al_wrap((BsStart + 1)), BsEnd)
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
% -spec acr_tls_cert_pubkey(string()) -> string() | nil.
acr_tls_cert_pubkey(CertDer) ->
    tls_extract_cert_ed25519_pub(CertDer).

%% Parse a decimal integer beginning at off, stopping at the first nondigit.
% local
% -spec decimal_at(string(), integer(), integer()) -> integer().
decimal_at(S, Off, V) ->
    case (Off >= al_len(S)) of
        true -> V;
        false ->
            C = al_at(S, Off),
            case ((C >= 48) andalso (C =< 57)) of
                true -> decimal_at(S, al_wrap((Off + 1)), al_wrap((al_wrap((V * 10)) + al_wrap((C - 48)))));
                false -> V
            end
    end.

%% Obtain current Unix epoch seconds: combines /proc/stat btime + /proc/uptime and refines with
%% /sys/class/rtc/rtc0/since_epoch when present and within 2s (eliminating floor(btime)+floor(uptime)
%% 0..1.99s truncation lag without trusting an unsynced or local-time hardware RTC).
% local
% !caps: !fs-ro
% -spec x509_now_seconds() -> integer().
x509_now_seconds() ->
    Stat = read_file("/proc/stat"),
    At = string_find(Stat, "btime ", 0),
    Uptime = read_file("/proc/uptime"),
    ProcNow = case (At < 0) of
        true -> -1;
        false -> al_wrap((decimal_at(Stat, al_wrap((At + 6)), 0) + decimal_at(Uptime, 0, 0)))
    end,
    case ((ProcNow < 0) orelse al_null(sys_stat("/sys/class/rtc/rtc0/since_epoch"))) of
        true -> ProcNow;
        false ->
            RtcS = read_file("/sys/class/rtc/rtc0/since_epoch"),
            case ((al_len(RtcS) > 0) andalso (al_at(RtcS, 0) >= 48) andalso (al_at(RtcS, 0) =< 57)) of
                true ->
                    Rtc = decimal_at(RtcS, 0, 0),
                    case ((Rtc >= ProcNow) andalso (al_wrap((Rtc - ProcNow)) =< 2)) of
                        true -> Rtc;
                        false -> ProcNow
                    end;
                false -> ProcNow
            end
    end.

%% Verify one certificate signature with the issuer public key.
% local
% -spec x509_verify_signature(x509certificate(), x509certificate()) -> boolean().
x509_verify_signature(Cert, Issuer) ->
    Key = x509certificate_public_key(Issuer),
    Kind = x509certificate_sig_alg(Cert),
    Msg = x509certificate_tbs(Cert),
    Sig = x509certificate_signature(Cert),
    case ((Kind =:= ed25519) andalso (x509publickey_kind(Key) =:= ed25519)) of
        true -> ed25519_verify(x509publickey_key(Key), Msg, Sig);
        false -> case ((Kind =:= 'ecdsa-sha256') andalso (x509publickey_kind(Key) =:= p256)) of
            true -> ecdsa_p256_verify(x509publickey_key(Key), Msg, Sig);
            false -> case ((Kind =:= 'rsa-sha256') andalso (x509publickey_kind(Key) =:= rsa)) of
                true -> rsa_pkcs1_sha256_verify(x509publickey_key(Key), x509publickey_exponent(Key), Msg, Sig);
                false -> case ((Kind =:= 'rsa-pss-sha256') andalso (x509publickey_kind(Key) =:= rsa)) of
                    true -> rsa_pss_sha256_verify(x509publickey_key(Key), x509publickey_exponent(Key), Msg, Sig);
                    false -> nil
                end
            end
        end
    end.

%% Whole seconds the true time may exceed x509-now-seconds: that clock is floor(btime) + floor(uptime), trailing
%% true time by under 2 s, so a certificate whose notBefore is the next second may already be valid.
% local
% -spec x509_clock_slack() -> integer().
x509_clock_slack() ->
    1.

%% Return t if cert's validity period can contain the true time, which lies in [now, now + 2) seconds: a
%% certificate issued within the last 2 s is never read as not yet valid (notAfter keeps the lower bound).
% local
% -spec x509_time_valid(x509certificate(), integer()) -> boolean().
x509_time_valid(Cert, Now) ->
    ((al_wrap((Now + x509_clock_slack())) >= x509certificate_not_before(Cert)) andalso
        (Now =< x509certificate_not_after(Cert))).

%% Require current validity and CA/keyCertSign constraints for an issuing certificate.
% local
% -spec x509_issuer_valid(x509certificate(), integer()) -> boolean().
x509_issuer_valid(Cert, Now) ->
    case al_truthy(x509_time_valid(Cert, Now)) of
        true ->
            case al_truthy(x509certificate_is_ca(Cert)) of
                true ->
                    case (not al_truthy(x509certificate_key_usage_present(Cert))) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            x509certificate_key_cert_sign(Cert)
                    end;
                false -> nil
            end;
        false -> nil
    end.

make_x509pathres(Ok, Budget) -> #x509pathres{ok = Ok, budget = Budget}.
x509pathres_p(X) -> is_record(X, x509pathres).
x509pathres_ok(#x509pathres{ok = Val}) -> Val.
x509pathres_with_ok(Rec, Val) -> Rec#x509pathres{ok = Val}.
x509pathres_budget(#x509pathres{budget = Val}) -> Val.
x509pathres_with_budget(Rec, Val) -> Rec#x509pathres{budget = Val}.

%% Signature verifications one chain validation may spend in total (matching Go's crypto/x509 budget).
%% Colliding CA candidates would otherwise make path building factorial in the chain length.
% local
% -spec x509_max_sig_checks() -> integer().
x509_max_sig_checks() ->
    100.

%% Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint.
% local
% -spec x509_issuer_eligible(x509certificate(), x509certificate(), integer(), integer()) -> boolean().
x509_issuer_eligible(Cert, Issuer, Now, CaBelow) ->
    case (x509certificate_issuer(Cert) =:= x509certificate_subject(Issuer)) of
        true ->
            case al_truthy(x509_issuer_valid(Issuer, Now)) of
                true ->
                    ((x509certificate_path_len(Issuer) < 0) orelse (CaBelow =< x509certificate_path_len(Issuer)));
                false -> nil
            end;
        false -> nil
    end.

%% EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent).
% local
% -spec x509_eku_permits(x509certificate(), boolean()) -> boolean().
x509_eku_permits(Cert, ClientAuth) ->
    case al_truthy(ClientAuth) of
        true -> x509certificate_eku_client_auth(Cert);
        false -> x509certificate_eku_server_auth(Cert)
    end.

%% Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
%% enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
% local
% -spec x509_try_roots(x509certificate(), list(x509certificate()), integer(), integer(), boolean(), integer()) -> x509pathres().
x509_try_roots(Cert, Roots, Now, CaBelow, ClientAuth, Budget) ->
    case (Roots =:= nil orelse Roots =:= []) of
        true -> make_x509pathres(nil, Budget);
        false -> case (Budget =< 0) of
            true -> make_x509pathres(nil, 0);
            false -> case ((not al_truthy(x509_eku_permits(al_car(Roots), ClientAuth))) orelse
                (not al_truthy(x509_issuer_eligible(Cert, al_car(Roots), Now, CaBelow)))) of
                true -> x509_try_roots(Cert, al_cdr(Roots), Now, CaBelow, ClientAuth, Budget);
                false -> case al_truthy(x509_verify_signature(Cert, al_car(Roots))) of
                    true -> make_x509pathres(true, al_wrap((Budget - 1)));
                    false -> x509_try_roots(Cert, al_cdr(Roots), Now, CaBelow, ClientAuth, al_wrap((Budget - 1)))
                end
            end
        end
    end.

%% Drop every intermediate whose DER equals used, so a path never revisits a certificate.
% local
% -spec x509_without(list(x509certificate()), x509certificate(), list(x509certificate())) -> list(x509certificate()).
x509_without(Certs, Used, Acc) ->
    case (Certs =:= nil orelse Certs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (x509certificate_der(al_car(Certs)) =:= x509certificate_der(Used)) of
            true -> x509_without(al_cdr(Certs), Used, Acc);
            false -> x509_without(al_cdr(Certs), Used, al_cons(al_car(Certs), Acc))
        end
    end.

%% Try every matching intermediate candidate in cands and continue path building toward roots; each
%% intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
%% from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
%% is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
%% rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
%% or renewed intermediate sharing a subject and key with a rejected one is still tried.
% local
% -spec x509_try_intermediates(x509certificate(), list(x509certificate()), list(x509certificate()), list(x509certificate()), integer(), integer(), integer(), boolean(), integer()) -> x509pathres().
x509_try_intermediates(Cert, Cands, AllInter, Roots, Now, CaBelow, Depth, ClientAuth, Budget) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> make_x509pathres(nil, Budget);
        false -> case (Budget =< 0) of
            true -> make_x509pathres(nil, 0);
            false -> Cand = al_car(Cands),
            case ((not al_truthy(x509_eku_permits(Cand, ClientAuth))) orelse
                (not al_truthy(x509_issuer_eligible(Cert, Cand, Now, CaBelow)))) of
                true -> x509_try_intermediates(
                    Cert,
                    al_cdr(Cands),
                    AllInter,
                    Roots,
                    Now,
                    CaBelow,
                    Depth,
                    ClientAuth,
                    Budget
                );
                false -> case (not al_truthy(x509_verify_signature(Cert, Cand))) of
                    true -> x509_try_intermediates(
                        Cert,
                        al_cdr(Cands),
                        AllInter,
                        Roots,
                        Now,
                        CaBelow,
                        Depth,
                        ClientAuth,
                        al_wrap((Budget - 1))
                    );
                    false -> Deeper = x509_validate_path_loop(
                        Cand,
                        x509_without(AllInter, Cand, nil),
                        Roots,
                        Now,
                        al_wrap((CaBelow + 1)),
                        al_wrap((Depth + 1)),
                        ClientAuth,
                        al_wrap((Budget - 1))
                    ),
                    case al_truthy(x509pathres_ok(Deeper)) of
                        true -> Deeper;
                        false ->
                            x509_try_intermediates(
                                Cert,
                                al_cdr(Cands),
                                AllInter,
                                Roots,
                                Now,
                                CaBelow,
                                Depth,
                                ClientAuth,
                                x509pathres_budget(Deeper)
                            )
                    end
                end
            end
        end
    end.

%% Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
%% constraints, bounded by the depth limit and the shared signature-verification budget.
% local
% -spec x509_validate_path_loop(x509certificate(), list(x509certificate()), list(x509certificate()), integer(), integer(), integer(), boolean(), integer()) -> x509pathres().
x509_validate_path_loop(Cert, Intermediates, Roots, Now, CaBelow, Depth, ClientAuth, Budget) ->
    case ((Depth > 16) orelse (Budget =< 0)) of
        true ->
            make_x509pathres(
                nil,
                case (Budget =< 0) of
                    true -> 0;
                    false -> Budget
                end
            );
        false ->
            R = x509_try_roots(Cert, Roots, Now, CaBelow, ClientAuth, Budget),
            case al_truthy(x509pathres_ok(R)) of
                true -> R;
                false ->
                    x509_try_intermediates(
                        Cert,
                        Intermediates,
                        Intermediates,
                        Roots,
                        Now,
                        CaBelow,
                        Depth,
                        ClientAuth,
                        x509pathres_budget(R)
                    )
            end
    end.

%% Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present.
% local
% -spec x509_leaf_usage_ok(x509certificate(), boolean()) -> boolean().
x509_leaf_usage_ok(Cert, ClientAuth) ->
    case ((not al_truthy(x509certificate_key_usage_present(Cert))) orelse
        al_truthy(x509certificate_digital_signature(Cert))) of
        true ->
            x509_eku_permits(Cert, ClientAuth);
        false -> nil
    end.

%% Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
%% spending at most x509-max-sig-checks signature verifications on the whole search.
% local
% -spec x509_validate_chain(list(x509certificate()), list(x509certificate()), string(), integer()) -> boolean().
x509_validate_chain(Chain, Roots, Hostname, Now) ->
    case (not (Chain =:= nil orelse Chain =:= [])) of
        true ->
            case (not (Roots =:= nil orelse Roots =:= [])) of
                true ->
                    case (Now >= 0) of
                        true ->
                            case (al_len(Chain) =< tls_max_peer_chain()) of
                                true ->
                                    begin
                                        Leaf = al_car(Chain),
                                        case al_truthy(x509_time_valid(Leaf, Now)) of
                                            true ->
                                                case al_truthy(x509_leaf_usage_ok(Leaf, nil)) of
                                                    true ->
                                                        case al_truthy(x509_endpoint_match(
                                                            Hostname,
                                                            x509certificate_san_dns_names(Leaf),
                                                            x509certificate_san_ip_names(Leaf),
                                                            x509certificate_common_name(Leaf),
                                                            x509certificate_san_present(Leaf)
                                                        )) of
                                                            true ->
                                                                x509pathres_ok(x509_validate_path_loop(Leaf, al_cdr(Chain), Roots, Now, 0, 0, nil, x509_max_sig_checks()));
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
%% and a path to one client trust anchor whose intermediates also permit clientAuth.
% local
% -spec x509_validate_client_chain(list(x509certificate()), list(x509certificate()), integer()) -> boolean().
x509_validate_client_chain(Chain, Roots, Now) ->
    case (not (Chain =:= nil orelse Chain =:= [])) of
        true ->
            case (not (Roots =:= nil orelse Roots =:= [])) of
                true ->
                    case (Now >= 0) of
                        true ->
                            case (al_len(Chain) =< tls_max_peer_chain()) of
                                true ->
                                    begin
                                        Leaf = al_car(Chain),
                                        case al_truthy(x509_time_valid(Leaf, Now)) of
                                            true ->
                                                case al_truthy(x509_leaf_usage_ok(Leaf, true)) of
                                                    true ->
                                                        x509pathres_ok(x509_validate_path_loop(Leaf, al_cdr(Chain), Roots, Now, 0, 0, true, x509_max_sig_checks()));
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Parse all certificates in a DER list, failing closed if any is malformed.
% local
% -spec x509_parse_list(list(string()), list(x509certificate())) -> list(x509certificate()) | nil.
x509_parse_list(Ders, Acc) ->
    case (Ders =:= nil orelse Ders =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Cert = x509_parse_certificate(al_car(Ders)),
            case (Cert =:= nil orelse Cert =:= []) of
                true -> nil;
                false -> x509_parse_list(al_cdr(Ders), al_cons(Cert, Acc))
            end
    end.

%% Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms.
% local
% -spec x509_parse_roots(list(string()), list(x509certificate())) -> list(x509certificate()).
x509_parse_roots(Ders, Acc) ->
    case (Ders =:= nil orelse Ders =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Cert = x509_parse_certificate(al_car(Ders)),
            x509_parse_roots(
                al_cdr(Ders),
                case (Cert =:= nil orelse Cert =:= []) of
                    true -> Acc;
                    false -> al_cons(Cert, Acc)
                end
            )
    end.

%% Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path.
% local
% !caps: !fs-ro
% -spec x509_load_ca_argument(string()) -> string().
x509_load_ca_argument(PemOrPath) ->
    case (al_len(PemOrPath) =:= 0) of
        true -> "";
        false -> case (string_find(PemOrPath, "-----BEGIN CERTIFICATE-----", 0) >= 0) of
            true -> PemOrPath;
            false -> read_file(PemOrPath)
        end
    end.

%% Check each CertificateEntry length without treating the chain as PKI trust. This client requests
%% no status_request or SCT, so any CertificateEntry extension is unsolicited and rejected (RFC 8446 4.4.2).
% local
% -spec tls_cert_entries_ok(string(), integer(), integer()) -> boolean().
tls_cert_entries_ok(Msg, I, End) ->
    case (I =:= End) of
        true -> true;
        false -> case (al_wrap((I + 5)) > End) of
            true -> nil;
            false -> N = u24_be_at(Msg, I),
            Ext = al_wrap((al_wrap((I + 3)) + N)),
            Off = al_wrap((Ext + 2)),
            case (N > 0) of
                true ->
                    case (Off =< End) of
                        true ->
                            case (u16_be_at(Msg, Ext) =:= 0) of true -> tls_cert_entries_ok(Msg, Off, End); false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Extract leaf DER only from a well-framed server Certificate with an empty request context.
% local
% -spec tls_extract_leaf_cert(string()) -> string() | nil.
tls_extract_leaf_cert(Msg) ->
    N = al_len(Msg),
    case ((N >= 14) andalso
        (al_at(Msg, 4) =:= 0) andalso
        (u24_be_at(Msg, 5) =:= al_wrap((N - 8))) andalso
        al_truthy(tls_cert_entries_ok(Msg, 8, N))) of
        true -> al_sub(Msg, 11, al_wrap((11 + u24_be_at(Msg, 8))));
        false -> nil
    end.

%% Collect every DER certificate from a validated TLS Certificate list.
% local
% -spec tls_cert_list_loop(string(), integer(), integer(), list(string())) -> list(string()).
tls_cert_list_loop(Msg, I, End, Acc) ->
    case (I =:= End) of
        true -> lists:reverse(Acc);
        false ->
            N = u24_be_at(Msg, I),
            CertEnd = al_wrap((al_wrap((I + 3)) + N)),
            Next = al_wrap((al_wrap((CertEnd + 2)) + u16_be_at(Msg, CertEnd))),
            tls_cert_list_loop(Msg, Next, End, al_cons(al_sub(Msg, al_wrap((I + 3)), CertEnd), Acc))
    end.

%% Extract a complete, nonempty DER chain from a framed TLS Certificate message.
% local
% -spec tls_extract_cert_chain(string()) -> list(string()) | nil.
tls_extract_cert_chain(Msg) ->
    N = al_len(Msg),
    case ((N >= 14) andalso
        (al_at(Msg, 4) =:= 0) andalso
        (u24_be_at(Msg, 5) =:= al_wrap((N - 8))) andalso
        al_truthy(tls_cert_entries_ok(Msg, 8, N))) of
        true ->
            Out = tls_cert_list_loop(Msg, 8, N, nil),
            case (Out =:= nil orelse Out =:= []) of
                true -> nil;
                false -> Out
            end;
        false -> nil
    end.

%% Bind the signature to the RFC 8446 server or client CertificateVerify context and handshake hash.
% local
% -spec tls_cv_context(string(), boolean()) -> string().
tls_cv_context(ThHash, Client) ->
    ("                                                                " ++ case al_truthy(Client) of
    true -> "TLS 1.3, client CertificateVerify";
    false -> "TLS 1.3, server CertificateVerify"
end ++ bytes_byte(0) ++ ThHash).

%% Parse and verify a supported TLS 1.3 CertificateVerify signature over the transcript, using the client
%% context when client is true (mTLS) and the server context otherwise.
% local
% -spec tls_verify_cv(string(), x509publickey(), string(), boolean()) -> boolean().
tls_verify_cv(Msg, CertPub, Transcript, Client) ->
    case (al_len(Msg) < 8) of
        true -> nil;
        false ->
            Scheme = u16_be_at(Msg, 4),
            SigLen = u16_be_at(Msg, 6),
            case (not (al_len(Msg) =:= al_wrap((8 + SigLen)))) of
                true -> nil;
                false ->
                    Sig = al_sub(Msg, 8, al_wrap((8 + SigLen))),
                    Ctx = tls_cv_context(sha256(Transcript), Client),
                    case ((Scheme =:= 2055) andalso (x509publickey_kind(CertPub) =:= ed25519) andalso (SigLen =:= 64)) of
                        true -> ed25519_verify(x509publickey_key(CertPub), Ctx, Sig);
                        false -> case ((Scheme =:= 1027) andalso (x509publickey_kind(CertPub) =:= p256)) of
                            true -> ecdsa_p256_verify(x509publickey_key(CertPub), Ctx, Sig);
                            false -> case ((Scheme =:= 2052) andalso (x509publickey_kind(CertPub) =:= rsa)) of
                                true -> rsa_pss_sha256_verify(x509publickey_key(CertPub), x509publickey_exponent(CertPub), Ctx, Sig);
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
%% in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
%% Each complete message is hashed once, regardless of where records split or coalesce it.
%% Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
%% alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
%% and peer the server leaf DER.
% local
% !caps: (!io !fs-ro)
% -spec tls_client_flight(integer(), #{atom() => string()}, string(), tlsclientcfg(), integer(), integer(), word64(), string(), x509publickey(), integer(), string(), string(), string()) -> tlsconnection() | nil.
tls_client_flight(Fd, Hk, Tr, Cfg, Deadline, Expected, Seq, Buf, Pub, Cipher, Alpn, Creq, Peer) ->
    AllowCcs = ((Expected =:= 8) andalso
        (word64_hi(Seq) =:= 0) andalso
        (word64_lo(Seq) =:= 0) andalso
        (Buf =:= "")),
    Part = tls_read_hs(
        Fd,
        Deadline,
        maps:get('s-key', Hk, nil),
        maps:get('s-iv', Hk, nil),
        Seq,
        Buf,
        Expected,
        AllowCcs
    ),
    case (Part =:= nil orelse Part =:= []) of
        true -> tls_abort(Fd);
        false ->
            Msg = al_at(Part, 0),
            Rest = al_at(Part, 1),
            Next = al_at(Part, 2),
            case (Expected =:= 8) of
                true -> Ext = tls_ext_at(Msg, 4),
                Sel = case (Ext =:= nil orelse Ext =:= []) of
                    true -> nil;
                    false -> tls_ee_alpn(Ext, tlsclientcfg_alpn(Cfg))
                end,
                case (Sel =:= nil orelse Sel =:= []) of
                    true -> tls_abort(Fd);
                    false ->
                        tls_client_flight(
                            Fd,
                            Hk,
                            (Tr ++ Msg),
                            Cfg,
                            Deadline,
                            1311,
                            Next,
                            Rest,
                            Pub,
                            Cipher,
                            Sel,
                            Creq,
                            Peer
                        )
                end;
                false -> case (al_at(Msg, 0) =:= 13) of
                    true -> Algs = tls_parse_cert_request(Msg),
                    case (Algs =:= nil orelse Algs =:= []) of
                        true -> tls_abort(Fd);
                        false -> tls_client_flight(Fd, Hk, (Tr ++ Msg), Cfg, Deadline, 11, Next, Rest, Pub, Cipher, Alpn, Algs, Peer)
                    end;
                    false -> case (al_at(Msg, 0) =:= 11) of
                        true -> RequireCa = tlsclientcfg_require_ca(Cfg),
                        Pin = tlsclientcfg_pin(Cfg),
                        Ders0 = tls_extract_cert_chain(Msg),
                        Ders = case ((Ders0 =:= nil orelse Ders0 =:= []) orelse (al_len(Ders0) > tls_max_peer_chain())) of
                            true -> nil;
                            false -> Ders0
                        end,
                        EdKey = case (Ders =:= nil orelse Ders =:= []) of
                            true -> nil;
                            false -> tls_extract_cert_ed25519_pub(al_car(Ders))
                        end,
                        FastKey = case (EdKey =:= nil orelse EdKey =:= []) of
                            true -> nil;
                            false -> make_x509publickey(ed25519, EdKey, 0)
                        end,
                        Chain = case (al_truthy(RequireCa) orelse (FastKey =:= nil orelse FastKey =:= [])) of
                            true ->
                                case (Ders =:= nil orelse Ders =:= []) of
                                    true -> nil;
                                    false -> x509_parse_list(Ders, nil)
                                end;
                            false -> nil
                        end,
                        Leaf = case (Chain =:= nil orelse Chain =:= []) of
                            true -> nil;
                            false -> al_car(Chain)
                        end,
                        Key = case (FastKey =:= nil orelse FastKey =:= []) of
                            true ->
                                case (Leaf =:= nil orelse Leaf =:= []) of
                                    true -> nil;
                                    false -> x509certificate_public_key(Leaf)
                                end;
                            false -> FastKey
                        end,
                        Roots = case (not al_truthy(RequireCa)) of
                            true -> nil;
                            false -> x509_parse_roots(acr_tls_parse_pem(tlsclientcfg_ca_pem(Cfg)), nil)
                        end,
                        Trusted = case (not al_truthy(RequireCa)) of
                            true -> true;
                            false ->
                                case (not (Roots =:= nil orelse Roots =:= [])) of
                                    true ->
                                        x509_validate_chain(Chain, Roots, tlsclientcfg_sni(Cfg), x509_now_seconds());
                                    false -> nil
                                end
                        end,
                        Pinned = case (Pin =:= "") of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case (not (Key =:= nil orelse Key =:= [])) of
                                    true ->
                                        case (x509publickey_kind(Key) =:= ed25519) of
                                            true ->
                                                bytes_ct_eq(x509publickey_key(Key), Pin);
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                        end,
                        case ((Key =:= nil orelse Key =:= []) orelse (not al_truthy(Trusted)) orelse (not al_truthy(Pinned))) of
                            true -> tls_abort(Fd);
                            false ->
                                tls_client_flight(
                                    Fd,
                                    Hk,
                                    (Tr ++ Msg),
                                    Cfg,
                                    Deadline,
                                    15,
                                    Next,
                                    Rest,
                                    Key,
                                    Cipher,
                                    Alpn,
                                    Creq,
                                    al_car(Ders)
                                )
                        end;
                        false -> case (Expected =:= 15) of
                            true -> case al_truthy(tls_verify_cv(Msg, Pub, Tr, nil)) of
                                true -> tls_client_flight(Fd, Hk, (Tr ++ Msg), Cfg, Deadline, 20, Next, Rest, Pub, Cipher, Alpn, Creq, Peer);
                                false -> tls_abort(Fd)
                            end;
                            false -> case (Expected =:= 20) of
                                true -> case ((Rest =:= "") andalso al_truthy(tls_finished_ok(Msg, maps:get('s-hs', Hk, nil), sha256(Tr)))) of
                                    true -> tls_client_send_finished(Fd, Hk, Cfg, (Tr ++ Msg), Cipher, Alpn, Creq, Peer);
                                    false -> tls_abort(Fd)
                                end;
                                false -> tls_abort(Fd)
                            end
                        end
                    end
                end
            end
    end.

%% Validate EncryptedExtensions for this ClientHello: only the empty SNI acknowledgement, a well-formed
%% supported_groups hint and, when ALPN was offered, exactly one offered protocol. Returns the selected
%% protocol ("" when none) or nil to reject.
% local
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
% local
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

%% Finished is exactly one SHA-256 HMAC. Comparison always scans all 32 verify bytes.
% local
% -spec tls_finished_ok(string(), string(), string()) -> boolean().
tls_finished_ok(Msg, Key, Th) ->
    case (al_len(Msg) =:= 36) of
        true ->
            bytes_ct_eq(al_sub(Msg, 4, 36), tls13_finished_verify(Key, Th));
        false -> nil
    end.

%% Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
% local
% !caps: (!io !fs-ro)
% -spec tls_client_process_hs(integer(), #{atom() => string()}, string(), tlsclientcfg(), integer(), integer()) -> tlsconnection() | nil.
tls_client_process_hs(Fd, Hk, Tr, Cfg, Deadline, Cipher) ->
    tls_client_flight(
        Fd,
        Hk,
        Tr,
        Cfg,
        Deadline,
        8,
        tls_seq_zero(),
        "",
        make_x509publickey(none, "", 0),
        Cipher,
        "",
        "",
        ""
    ).

%% Install application traffic keys and secrets only after the expected Finished is verified.
% local
% -spec tls_app_connection(integer(), #{atom() => string()}, boolean(), integer(), string(), string()) -> tlsconnection().
tls_app_connection(Fd, Ak, Client, Cipher, Alpn, Peer) ->
    make_tlsconnection(
        Fd,
        Client,
        maps:get('c-key', Ak, nil),
        maps:get('c-iv', Ak, nil),
        maps:get('s-key', Ak, nil),
        maps:get('s-iv', Ak, nil),
        tls_seq_zero(),
        tls_seq_zero(),
        maps:get('c-ap', Ak, nil),
        maps:get('s-ap', Ak, nil),
        make_tlsmeta(nil, Cipher, Alpn, Peer)
    ).

%% Send the client's second flight, then install application keys derived from the transcript through
%% server Finished (tr). After a CertificateRequest it first sends Certificate (empty when no identity is
%% configured or the server did not offer this key's scheme) and, with a certificate, CertificateVerify.
% local
% !caps: !io
% -spec tls_client_send_finished(integer(), #{atom() => string()}, tlsclientcfg(), string(), integer(), string(), string(), string()) -> tlsconnection() | nil.
tls_client_send_finished(Fd, Hk, Cfg, Tr, Cipher, Alpn, Creq, Peer) ->
    Kind = tlsclientcfg_key_kind(Cfg),
    Asked = (not (Creq =:= "")),
    UseCert = case al_truthy(Asked) of
        true ->
            case (not al_null(tlsclientcfg_cert_chain(Cfg))) of
                true ->
                    tls_id_offered(Creq, 2, tls_key_scheme(Kind));
                false -> nil
            end;
        false -> nil
    end,
    CertMsg = case (not al_truthy(Asked)) of
        true -> "";
        false -> case al_truthy(UseCert) of
            true -> tls_build_cert(tlsclientcfg_cert_chain(Cfg));
            false -> tls_build_cert(nil)
        end
    end,
    Tr2 = (Tr ++ CertMsg),
    Cv = case al_truthy(UseCert) of
        true -> tls_build_cv(tlsclientcfg_key(Cfg), Kind, sha256(Tr2), true);
        false -> ""
    end,
    case (Cv =:= nil orelse Cv =:= []) of
        true -> tls_abort(Fd);
        false ->
            Ck = maps:get('c-key', Hk, nil),
            Civ = maps:get('c-iv', Hk, nil),
            Fin = tls_build_finished(maps:get('c-hs', Hk, nil), sha256((Tr2 ++ Cv))),
            S1 = tls_write_hs(Fd, Ck, Civ, tls_seq_zero(), CertMsg, 0),
            S2 = case (S1 =:= nil orelse S1 =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Ck, Civ, S1, Cv, 0)
            end,
            S3 = case (S2 =:= nil orelse S2 =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Ck, Civ, S2, Fin, 0)
            end,
            case (S3 =:= nil orelse S3 =:= []) of
                true -> tls_abort(Fd);
                false ->
                    tls_app_connection(
                        Fd,
                        tls13_derive_app_secrets(maps:get('hs-secret', Hk, nil), sha256(Tr), tls_cipher_key_len(Cipher)),
                        true,
                        Cipher,
                        Alpn,
                        Peer
                    )
            end
    end.

%% Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
% local
% -spec tls_server_cfg(string(), string()) -> tlsservercfg().
tls_server_cfg(CertDer, Seed) ->
    make_tlsservercfg([CertDer], Seed, ed25519, nil, nil, nil, 0).

%% Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
%% timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
% !caps: (!io !fs-ro)
% -spec acr_tls_accept(integer(), string(), string(), integer()) -> tlsconnection() | nil.
acr_tls_accept(Lfd, CertDer, PrivSeed, TimeoutMs) ->
    Fd = acr_tcp_accept(Lfd, TimeoutMs),
    case (Fd =:= nil orelse Fd =:= []) of
        true -> nil;
        false -> tls_server_hs(Fd, tls_server_cfg(CertDer, PrivSeed), tls_deadline(TimeoutMs))
    end.

%% A boolean option is set unless absent, "0", "false" or "no".
% local
% -spec tls_opt_flag(#{atom() => string()}, atom()) -> boolean().
tls_opt_flag(Opts, Key) ->
    S = al_map_get_or(Opts, Key, ""),
    (not ((S =:= "") orelse (S =:= "0") orelse (S =:= "false") orelse (S =:= "no"))).

%% Accept with an options map (all values strings): 'key-kind ("ed25519" default, or "p256" with a
%% 32-byte scalar from acr-tls-parse-ec-key), 'alpn (server preference, "h2,http/1.1"), 'cipher-pref
%% ("aes128gcm" or "chacha20" to permit only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
%% CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
%% clients without a certificate; needs 'client-ca-pem). Invalid options return nil without accepting.
% !caps: (!io !fs-ro)
% -spec acr_tls_accept_opts(integer(), string(), string(), #{atom() => string()}) -> tlsconnection() | nil.
acr_tls_accept_opts(Lfd, CertDer, Key, Opts) ->
    Cfg = acr_tls_server_cfg_opts(CertDer, Key, Opts),
    Timeout = tls_opt_ms(Opts, 'timeout-ms', 10000),
    case ((Cfg =:= nil orelse Cfg =:= []) orelse (Timeout < 0)) of
        true -> nil;
        false ->
            Fd = acr_tcp_accept(Lfd, Timeout),
            case (Fd =:= nil orelse Fd =:= []) of
                true -> nil;
                false -> tls_server_hs(Fd, Cfg, tls_deadline(Timeout))
            end
    end.

%% Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
%% client CA roots, required client certificate, and a well-formed 'timeout-ms) for reuse across many
%% acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
% !caps: (!io !fs-ro)
% -spec acr_tls_server_cfg_opts(string(), string(), #{atom() => string()}) -> tlsservercfg() | nil.
acr_tls_server_cfg_opts(CertDer, Key, Opts) ->
    KindS = al_map_get_or(Opts, 'key-kind', "ed25519"),
    Kind = case (KindS =:= "p256") of
        true -> p256;
        false -> case (KindS =:= "ed25519") of
            true -> ed25519;
            false -> none
        end
    end,
    AlpnS = al_map_get_or(Opts, alpn, ""),
    CaArg = al_map_get_or(Opts, 'client-ca-pem', ""),
    Roots = case (CaArg =:= "") of
        true -> nil;
        false -> x509_parse_roots(acr_tls_parse_pem(x509_load_ca_argument(CaArg)), nil)
    end,
    Required = tls_opt_flag(Opts, 'require-client-cert'),
    Pref = tls_server_suite(al_map_get_or(Opts, 'cipher-pref', "")),
    Timeout = tls_opt_ms(Opts, 'timeout-ms', 10000),
    case ((Kind =:= none) orelse
        (not (al_len(Key) =:= 32)) orelse
        ((Kind =:= p256) andalso (not al_truthy(p256_scalar_ok(Key)))) orelse
        (CertDer =:= "") orelse
        (not al_truthy(tls_alpn_csv_ok(AlpnS, 0))) orelse
        (Pref < 0) orelse
        (Timeout < 0) orelse
        ((not (CaArg =:= "")) andalso (Roots =:= nil orelse Roots =:= [])) orelse
        (al_truthy(Required) andalso (Roots =:= nil orelse Roots =:= []))) of
        true -> nil;
        false -> make_tlsservercfg([CertDer], Key, Kind, tls_alpn_csv(AlpnS, 0, nil), Roots, Required, Pref)
    end.

%% Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
%% accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
%% timeout-ms bounds the whole handshake; on failure the socket is closed and nil returned.
% !caps: (!io !fs-ro)
% -spec acr_tls_accept_fd_opts(integer(), tlsservercfg(), integer()) -> tlsconnection() | nil.
acr_tls_accept_fd_opts(Fd, Cfg, TimeoutMs) ->
    tls_server_hs(Fd, Cfg, tls_deadline(TimeoutMs)).

%% Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
%% configured one if offered), provided it offers this key's signature scheme and, when both sides list
%% ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
% local
% -spec tls_server_pick(tlshello(), tlsservercfg()) -> integer().
tls_server_pick(Hello, Cfg) ->
    Suites = al_at(Hello, 2),
    Pref = tlsservercfg_cipher_pref(Cfg),
    Cipher = case (Pref =:= 0) of
        true -> al_car(Suites);
        false -> case al_truthy(i64_member(Pref, Suites)) of
            true -> Pref;
            false -> 0
        end
    end,
    Salpn = tlsservercfg_alpn(Cfg),
    Calpn = al_at(Hello, 3),
    case ((Cipher =:= 0) orelse
        (not al_truthy(tls_id_offered(al_at(Hello, 4), 2, tls_key_scheme(tlsservercfg_key_kind(Cfg)))))) of
        true -> 0;
        false -> case ((not (Salpn =:= nil orelse Salpn =:= [])) andalso
            (not (Calpn =:= nil orelse Calpn =:= [])) andalso
            (tls_alpn_select(Salpn, Calpn) =:= "")) of
            true -> 0;
            false -> Cipher
        end
    end.

%% Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
%% so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
%% the socket is closed and nil returned.
% !caps: (!io !fs-ro)
% -spec acr_tls_accept_fd(integer(), string(), string(), integer()) -> tlsconnection() | nil.
acr_tls_accept_fd(Fd, CertDer, PrivSeed, TimeoutMs) ->
    tls_server_hs(Fd, tls_server_cfg(CertDer, PrivSeed), tls_deadline(TimeoutMs)).

%% Reassemble and validate ClientHello before deriving keys or writing the server flight. A hello that
%% supports X25519 without sending its share gets exactly one HelloRetryRequest (RFC 8446 4.1.1).
% local
% !caps: (!io !fs-ro)
% -spec tls_server_hs(integer(), tlsservercfg(), integer()) -> tlsconnection() | nil.
tls_server_hs(Fd, Cfg, Deadline) ->
    Rec = tls_read_hs(Fd, Deadline, "", "", tls_seq_zero(), "", 1, nil),
    case ((Rec =:= nil orelse Rec =:= []) orelse
        (not (al_at(Rec, 1) =:= "")) orelse
        (al_len(tls_build_cert(tlsservercfg_chain(Cfg))) > 262144) orelse
        (not (al_len(tlsservercfg_key(Cfg)) =:= 32))) of
        true -> tls_abort(Fd);
        false ->
            Ch = al_at(Rec, 0),
            Hello = tls_parse_client_hello(Ch),
            case (Hello =:= nil orelse Hello =:= []) of
                true -> tls_abort(Fd);
                false ->
                    Cipher = tls_server_pick(Hello, Cfg),
                    case (Cipher =:= 0) of
                        true -> tls_abort(Fd);
                        false -> case (al_at(Hello, 0) =:= "") of
                            true -> tls_server_retry(Fd, Cfg, Deadline, Ch, Hello, Cipher);
                            false -> tls_server_hello(Fd, Cfg, Deadline, Ch, Hello, Cipher, nil)
                        end
                    end
            end
    end.

%% Send HelloRetryRequest (plus the compatibility CCS), then require the second ClientHello to carry an
%% X25519 share, the same session ID and the retry's suite. The transcript restarts with message_hash(ClientHello1).
% local
% !caps: (!io !fs-ro)
% -spec tls_server_retry(integer(), tlsservercfg(), integer(), string(), tlshello(), integer()) -> tlsconnection() | nil.
tls_server_retry(Fd, Cfg, Deadline, Ch1, Hello1, Cipher) ->
    Sid = al_at(Hello1, 1),
    Hrr = tls_build_hrr(Sid, Cipher),
    Sent = ((not al_null(tls_write_record(Fd, 22, Hrr))) andalso
        ((Sid =:= "") orelse (not al_null(tls_write_record(Fd, 20, bytes_byte(1)))))),
    Rec = case al_truthy(Sent) of
        true -> tls_read_hs(Fd, Deadline, "", "", tls_seq_zero(), "", 1, true);
        false -> nil
    end,
    case ((Rec =:= nil orelse Rec =:= []) orelse (not (al_at(Rec, 1) =:= ""))) of
        true -> tls_abort(Fd);
        false ->
            Ch2 = al_at(Rec, 0),
            Hello = tls_parse_client_hello(Ch2),
            case (Hello =:= nil orelse Hello =:= []) of
                true -> tls_abort(Fd);
                false -> case ((al_at(Hello, 0) =:= "") orelse
                    (not (al_at(Hello, 1) =:= Sid)) orelse
                    (tls_server_pick(Hello, Cfg) =:= 0) orelse
                    (not al_truthy(i64_member(Cipher, al_at(Hello, 2))))) of
                    true -> tls_abort(Fd);
                    false -> tls_server_hello(
                        Fd,
                        Cfg,
                        Deadline,
                        (bytes_byte(254) ++ bytes_u24_be(32) ++ sha256(Ch1) ++ Hrr ++ Ch2),
                        Hello,
                        Cipher,
                        true
                    )
                end
            end
    end.

%% Answer with ServerHello after the transcript prefix, sending the compatibility CCS once (unless a
%% retry already did) for a nonempty legacy session ID, then write the encrypted server flight.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_hello(integer(), tlsservercfg(), integer(), string(), tlshello(), integer(), boolean()) -> tlsconnection() | nil.
tls_server_hello(Fd, Cfg, Deadline, Prefix, Hello, Cipher, CcsSent) ->
    Priv = random32(),
    Shared = tls_shared_secret(Priv, al_at(Hello, 0)),
    Sid = al_at(Hello, 1),
    case (Shared =:= nil orelse Shared =:= []) of
        true -> tls_abort(Fd);
        false ->
            Sh = tls_build_server_hello(random32(), x25519_base(Priv), Sid, Cipher),
            Tr = (Prefix ++ Sh),
            Hk = tls13_derive_hs_secrets(Shared, sha256(Tr), tls_cipher_key_len(Cipher)),
            case (al_null(tls_write_record(Fd, 22, Sh)) orelse
                ((not al_truthy(CcsSent)) andalso
                    (not (Sid =:= "")) andalso
                    al_null(tls_write_record(Fd, 20, bytes_byte(1))))) of
                true -> tls_abort(Fd);
                false ->
                    tls_server_send_flight(
                        Fd,
                        Cfg,
                        Hk,
                        Tr,
                        Deadline,
                        Cipher,
                        tls_alpn_select(tlsservercfg_alpn(Cfg), al_at(Hello, 3))
                    )
            end
    end.

%% Write EncryptedExtensions, CertificateRequest (when client roots are configured), Certificate,
%% CertificateVerify and Finished, splitting large messages without resetting their sequence number.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_send_flight(integer(), tlsservercfg(), #{atom() => string()}, string(), integer(), integer(), string()) -> tlsconnection() | nil.
tls_server_send_flight(Fd, Cfg, Hk, Tr, Deadline, Cipher, Alpn) ->
    Sk = maps:get('s-key', Hk, nil),
    Iv = maps:get('s-iv', Hk, nil),
    Ee = tls_build_ee(Alpn),
    Cr = case al_null(tlsservercfg_client_roots(Cfg)) of
        true -> "";
        false -> tls_build_cert_request()
    end,
    Cert = tls_build_cert(tlsservercfg_chain(Cfg)),
    Tr_1 = (Tr ++ Ee ++ Cr ++ Cert),
    Cv = tls_build_cv(tlsservercfg_key(Cfg), tlsservercfg_key_kind(Cfg), sha256(Tr_1), nil),
    case (Cv =:= nil orelse Cv =:= []) of
        true -> tls_abort(Fd);
        false ->
            Tr_2 = (Tr_1 ++ Cv),
            Fin = tls_build_finished(maps:get('s-hs', Hk, nil), sha256(Tr_2)),
            Seq = tls_write_hs(Fd, Sk, Iv, tls_seq_zero(), Ee, 0),
            Seq_1 = case (Seq =:= nil orelse Seq =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Sk, Iv, Seq, Cr, 0)
            end,
            Seq_2 = case (Seq_1 =:= nil orelse Seq_1 =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Sk, Iv, Seq_1, Cert, 0)
            end,
            Seq_3 = case (Seq_2 =:= nil orelse Seq_2 =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Sk, Iv, Seq_2, Cv, 0)
            end,
            Seq_4 = case (Seq_3 =:= nil orelse Seq_3 =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Sk, Iv, Seq_3, Fin, 0)
            end,
            case (Seq_4 =:= nil orelse Seq_4 =:= []) of
                true -> tls_abort(Fd);
                false -> tls_server_read_fin(Fd, Cfg, Hk, (Tr_2 ++ Fin), Deadline, Cipher, Alpn)
            end
    end.

%% True for the mTLS "no certificate" Certificate: empty context and empty certificate_list.
% local
% -spec tls_empty_cert_msg(string()) -> boolean().
tls_empty_cert_msg(Msg) ->
    ((al_len(Msg) =:= 8) andalso (al_at(Msg, 4) =:= 0) andalso (u24_be_at(Msg, 5) =:= 0)).

%% Read the client's second flight. Without client authentication only Finished is expected; otherwise
%% Certificate comes first, and an empty one is accepted only when a client certificate is optional.
%% tr runs through server Finished and keys the application secrets.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_read_fin(integer(), tlsservercfg(), #{atom() => string()}, string(), integer(), integer(), string()) -> tlsconnection() | nil.
tls_server_read_fin(Fd, Cfg, Hk, Tr, Deadline, Cipher, Alpn) ->
    case al_null(tlsservercfg_client_roots(Cfg)) of
        true -> tls_server_client_fin(Fd, Hk, Tr, Tr, Deadline, tls_seq_zero(), "", true, Cipher, Alpn, "");
        false ->
            Cm = tls_read_hs(
                Fd,
                Deadline,
                maps:get('c-key', Hk, nil),
                maps:get('c-iv', Hk, nil),
                tls_seq_zero(),
                "",
                11,
                true
            ),
            case (Cm =:= nil orelse Cm =:= []) of
                true -> tls_abort(Fd);
                false -> case al_truthy(tls_empty_cert_msg(al_at(Cm, 0))) of
                    true -> case al_truthy(tlsservercfg_require_client(Cfg)) of
                        true -> tls_abort(Fd);
                        false ->
                            tls_server_client_fin(
                                Fd,
                                Hk,
                                Tr,
                                (Tr ++ al_at(Cm, 0)),
                                Deadline,
                                al_at(Cm, 2),
                                al_at(Cm, 1),
                                nil,
                                Cipher,
                                Alpn,
                                ""
                            )
                    end;
                    false -> tls_server_client_cert(Fd, Cfg, Hk, Tr, Deadline, Cm, Cipher, Alpn)
                end
            end
    end.

%% Most certificates (leaf plus intermediates) an unauthenticated mTLS client may present; this bounds
%% path-building work done before any client signature is checked.
% local
% -spec tls_max_client_chain() -> integer().
tls_max_client_chain() ->
    5.

%% Most certificates any peer chain (server or client) may carry before it is rejected unparsed, so a
%% chain of colliding CA candidates cannot drive path building at all.
% local
% -spec tls_max_peer_chain() -> integer().
tls_max_peer_chain() ->
    16.

%% Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
%% CertificateVerify must sign the transcript through that Certificate with the client context.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_client_cert(integer(), tlsservercfg(), #{atom() => string()}, string(), integer(), tlshandshake(), integer(), string()) -> tlsconnection() | nil.
tls_server_client_cert(Fd, Cfg, Hk, Tr, Deadline, Cm, Cipher, Alpn) ->
    Msg = al_at(Cm, 0),
    Ders = tls_extract_cert_chain(Msg),
    Chain = case ((Ders =:= nil orelse Ders =:= []) orelse (al_len(Ders) > tls_max_client_chain())) of
        true -> nil;
        false -> x509_parse_list(Ders, nil)
    end,
    Trusted = case (not (Chain =:= nil orelse Chain =:= [])) of
        true ->
            x509_validate_client_chain(Chain, tlsservercfg_client_roots(Cfg), x509_now_seconds());
        false -> nil
    end,
    case (not al_truthy(Trusted)) of
        true -> tls_abort(Fd);
        false ->
            Tr2 = (Tr ++ Msg),
            Cv = tls_read_hs(
                Fd,
                Deadline,
                maps:get('c-key', Hk, nil),
                maps:get('c-iv', Hk, nil),
                al_at(Cm, 2),
                al_at(Cm, 1),
                15,
                nil
            ),
            case ((Cv =:= nil orelse Cv =:= []) orelse
                (not al_truthy(tls_verify_cv(al_at(Cv, 0), x509certificate_public_key(al_car(Chain)), Tr2, true)))) of
                true -> tls_abort(Fd);
                false ->
                    tls_server_client_fin(
                        Fd,
                        Hk,
                        Tr,
                        (Tr2 ++ al_at(Cv, 0)),
                        Deadline,
                        al_at(Cv, 2),
                        al_at(Cv, 1),
                        nil,
                        Cipher,
                        Alpn,
                        al_car(Ders)
                    )
            end
    end.

%% Verify the reassembled client Finished over ftr (the transcript through the client's last message),
%% then derive application keys from tr (through server Finished).
% local
% !caps: !io
% -spec tls_server_client_fin(integer(), #{atom() => string()}, string(), string(), integer(), word64(), string(), boolean(), integer(), string(), string()) -> tlsconnection() | nil.
tls_server_client_fin(Fd, Hk, Tr, Ftr, Deadline, Seq, Buf, AllowCcs, Cipher, Alpn, Peer) ->
    Fin = tls_read_hs(
        Fd,
        Deadline,
        maps:get('c-key', Hk, nil),
        maps:get('c-iv', Hk, nil),
        Seq,
        Buf,
        20,
        AllowCcs
    ),
    case ((not (Fin =:= nil orelse Fin =:= [])) andalso
        (al_at(Fin, 1) =:= "") andalso
        al_truthy(tls_finished_ok(al_at(Fin, 0), maps:get('c-hs', Hk, nil), sha256(Ftr)))) of
        true ->
            tls_app_connection(
                Fd,
                tls13_derive_app_secrets(maps:get('hs-secret', Hk, nil), sha256(Tr), tls_cipher_key_len(Cipher)),
                nil,
                Cipher,
                Alpn,
                Peer
            );
        false -> tls_abort(Fd)
    end.

%% Whether this side still owes the peer its own KeyUpdate.
% local
% -spec tls_update_owed(tlsconnection()) -> boolean().
tls_update_owed(C) ->
    tlsmeta_update_owed(tlsconnection_meta(C)).

%% Copy the state with one direction's traffic secret, key, IV and sequence replaced.
% local
% -spec tls_set_dir(tlsconnection(), boolean(), string(), string(), string(), word64(), boolean()) -> tlsconnection().
tls_set_dir(C, ClientDir, Secret, Key, Iv, Seq, Owed) ->
    make_tlsconnection(
        tlsconnection_fd(C),
        tlsconnection_client(C),
        case al_truthy(ClientDir) of
            true -> Key;
            false -> tlsconnection_c_key(C)
        end,
        case al_truthy(ClientDir) of
            true -> Iv;
            false -> tlsconnection_c_iv(C)
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_s_key(C);
            false -> Key
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_s_iv(C);
            false -> Iv
        end,
        case al_truthy(ClientDir) of
            true -> Seq;
            false -> tlsconnection_c_seq(C)
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_s_seq(C);
            false -> Seq
        end,
        case al_truthy(ClientDir) of
            true -> Secret;
            false -> tlsconnection_c_secret(C)
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_s_secret(C);
            false -> Secret
        end,
        begin
            M = tlsconnection_meta(C),
            make_tlsmeta(Owed, tlsmeta_cipher(M), tlsmeta_alpn(M), tlsmeta_peer_cert(M))
        end
    ).

%% Copy the state with one current direction's record sequence advanced.
% local
% -spec tls_update_seq(tlsconnection(), boolean(), word64()) -> tlsconnection().
tls_update_seq(C, ClientDir, Seq) ->
    tls_set_dir(
        C,
        ClientDir,
        case al_truthy(ClientDir) of
            true -> tlsconnection_c_secret(C);
            false -> tlsconnection_s_secret(C)
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_c_key(C);
            false -> tlsconnection_s_key(C)
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_c_iv(C);
            false -> tlsconnection_s_iv(C)
        end,
        Seq,
        tls_update_owed(C)
    ).

%% RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor, restart its
%% sequence at zero, and record whether this side now owes the peer a KeyUpdate.
% local
% -spec tls_rotate(tlsconnection(), boolean(), boolean()) -> tlsconnection().
tls_rotate(C, ClientDir, Owed) ->
    Next = hkdf_expand_label(
        case al_truthy(ClientDir) of
            true -> tlsconnection_c_secret(C);
            false -> tlsconnection_s_secret(C)
        end,
        "traffic upd",
        "",
        32
    ),
    tls_set_dir(
        C,
        ClientDir,
        Next,
        hkdf_expand_label(Next, "key", "", tls_cipher_key_len(tlsmeta_cipher(tlsconnection_meta(C)))),
        hkdf_expand_label(Next, "iv", "", 12),
        tls_seq_zero(),
        Owed
    ).

%% This endpoint's write sequence (the client direction for a client).
% local
% -spec tls_write_seq(tlsconnection()) -> word64().
tls_write_seq(C) ->
    case al_truthy(tlsconnection_client(C)) of
        true -> tlsconnection_c_seq(C);
        false -> tlsconnection_s_seq(C)
    end.

%% Send KeyUpdate under the current write key, then switch this side's sending keys (RFC 8446 4.6.3).
% local
% !caps: !io
% -spec tls_send_key_update(tlsconnection(), boolean()) -> tlsconnection() | nil.
tls_send_key_update(C, Request) ->
    Client = tlsconnection_client(C),
    Seq = tls_write_seq(C),
    case ((not al_truthy(tls_seq_ok(Seq))) orelse
        al_null(tls_write_enc(
            tlsconnection_fd(C),
            case al_truthy(Client) of
                true -> tlsconnection_c_key(C);
                false -> tlsconnection_s_key(C)
            end,
            case al_truthy(Client) of
                true -> tlsconnection_c_iv(C);
                false -> tlsconnection_s_iv(C)
            end,
            Seq,
            22,
            (bytes_byte(24) ++ bytes_u24_be(1) ++ bytes_byte(
                case al_truthy(Request) of
                    true -> 1;
                    false -> 0
                end
            ))
        ))) of
        true -> nil;
        false -> tls_rotate(C, Client, nil)
    end.

%% Write application records without wrapping or resetting the current key's sequence.
% local
% !caps: !io
% -spec tls_write_loop(tlsconnection(), string(), string(), string(), integer(), word64()) -> tlsconnection() | nil.
tls_write_loop(Conn, Key, Iv, Data, Off, Seq) ->
    case (Off >= al_len(Data)) of
        true -> tls_update_seq(Conn, tlsconnection_client(Conn), Seq);
        false ->
            Fd = tlsconnection_fd(Conn),
            End = tls_chunk_end(Data, Off),
            Wr = tls_write_enc(Fd, Key, Iv, Seq, 23, al_sub(Data, Off, End)),
            case (Wr =:= nil orelse Wr =:= []) of
                true -> tls_abort(Fd);
                false -> tls_write_loop(Conn, Key, Iv, Data, End, tls_seq_next(Seq))
            end
    end.

%% Write application data, first sending any KeyUpdate the peer requested.
%% Use only the returned state; nil is terminal and already closes the socket.
% !caps: !io
% -spec acr_tls_write(tlsconnection(), string()) -> tlsconnection() | nil.
acr_tls_write(Conn, Data) ->
    C = case al_truthy(tls_update_owed(Conn)) of
        true -> tls_send_key_update(Conn, nil);
        false -> Conn
    end,
    case ((C =:= nil orelse C =:= []) orelse (not al_truthy(tls_seq_ok(tls_write_seq(C))))) of
        true -> tls_abort(tlsconnection_fd(Conn));
        false ->
            Client = tlsconnection_client(C),
            tls_write_loop(
                C,
                case al_truthy(Client) of
                    true -> tlsconnection_c_key(C);
                    false -> tlsconnection_s_key(C)
                end,
                case al_truthy(Client) of
                    true -> tlsconnection_c_iv(C);
                    false -> tlsconnection_s_iv(C)
                end,
                Data,
                0,
                tls_write_seq(C)
            )
    end.

%% Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
%% Use only the returned state; nil is terminal and already closes the socket.
% !caps: !io
% -spec acr_tls_key_update(tlsconnection(), boolean()) -> tlsconnection() | nil.
acr_tls_key_update(Conn, RequestPeer) ->
    C = tls_send_key_update(Conn, RequestPeer),
    case (C =:= nil orelse C =:= []) of
        true -> tls_abort(tlsconnection_fd(Conn));
        false -> C
    end.

%% Validate one NewSessionTicket's vectors. This profile intentionally discards tickets.
% local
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
% local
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

%% Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
%% with nothing held (it changes keys); it installs the peer's next secret, and update_requested makes
%% this side owe its own KeyUpdate before its next application data.
% local
% -spec tls_ph_apply(tlsconnection(), list(string()), boolean()) -> tlsconnection() | nil.
tls_ph_apply(C, Msgs, Aligned) ->
    case (Msgs =:= nil orelse Msgs =:= []) of
        true -> C;
        false ->
            M = al_car(Msgs),
            case (al_at(M, 0) =:= 4) of
                true -> case al_truthy(tls_ticket_ok(M)) of
                    true -> tls_ph_apply(C, al_cdr(Msgs), Aligned);
                    false -> nil
                end;
                false -> case ((al_at(M, 0) =:= 24) andalso
                    al_truthy(Aligned) andalso
                    al_null(al_cdr(Msgs)) andalso
                    (al_at(M, 4) =< 1)) of
                    true -> tls_rotate(
                        C,
                        (not al_truthy(tlsconnection_client(C))),
                        case tls_update_owed(C) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                (al_at(M, 4) =:= 1)
                        end
                    );
                    false -> nil
                end
            end
    end.

%% Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
%% reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
%% budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
% local
% !caps: !io
% -spec tls_read_loop(tlsconnection(), integer(), list(string()), integer(), integer(), integer()) -> {tlsconnection(), R} | nil.
tls_read_loop(Conn, Deadline, Pend, Have, Want, Budget) ->
    Client = tlsconnection_client(Conn),
    Seq = case al_truthy(Client) of
        true -> tlsconnection_s_seq(Conn);
        false -> tlsconnection_c_seq(Conn)
    end,
    case ((Budget =< 0) orelse (not al_truthy(tls_seq_ok(Seq)))) of
        true -> nil;
        false ->
            Rec = tls_read_record(tlsconnection_fd(Conn), Deadline),
            Dec = case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false ->
                    tls_decrypt_record(
                        Rec,
                        case al_truthy(Client) of
                            true -> tlsconnection_s_key(Conn);
                            false -> tlsconnection_c_key(Conn)
                        end,
                        case al_truthy(Client) of
                            true -> tlsconnection_s_iv(Conn);
                            false -> tlsconnection_c_iv(Conn)
                        end,
                        Seq
                    )
            end,
            case (Dec =:= nil orelse Dec =:= []) of
                true -> nil;
                false ->
                    Ct = al_car(Dec),
                    Body = al_cdr(Dec),
                    Next = tls_update_seq(Conn, (not al_truthy(Client)), tls_seq_next(Seq)),
                    case (Ct =:= 22) of
                        true -> Sp = tls_ph_split(Body, 0, Pend, Have, Want, nil, Client),
                        case (Sp =:= nil orelse Sp =:= []) of
                            true -> nil;
                            false ->
                                C2 = tls_ph_apply(Next, al_at(Sp, 0), (al_at(Sp, 2) =:= 0)),
                                case (C2 =:= nil orelse C2 =:= []) of
                                    true -> nil;
                                    false -> tls_read_loop(C2, Deadline, al_at(Sp, 1), al_at(Sp, 2), al_at(Sp, 3), al_wrap((Budget - 1)))
                                end
                        end;
                        false -> case (not (Have =:= 0)) of
                            true -> nil;
                            false -> case ((Ct =:= 23) orelse
                                ((Ct =:= 21) andalso
                                    (al_len(Body) =:= 2) andalso
                                    (al_at(Body, 0) =:= 1) andalso
                                    (al_at(Body, 1) =:= 0))) of
                                true -> al_cons(Next, case (Ct =:= 23) of
    true -> Body;
    false -> eof
end);
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
%% its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
% local
% -spec tls_post_hs_self_check() -> boolean().
tls_post_hs_self_check() ->
    Sec = zero_bytes(32),
    Iv = zero_bytes(12),
    Conn = make_tlsconnection(
        -1,
        true,
        Sec,
        Iv,
        Sec,
        Iv,
        tls_seq_zero(),
        make_word64(0, 7),
        Sec,
        Sec,
        make_tlsmeta(nil, 4867, "", "")
    ),
    Ku = (bytes_byte(24) ++ bytes_u24_be(1) ++ bytes_byte(1)),
    Nst = (bytes_byte(4) ++ bytes_u24_be(15) ++ bytes_u32_be(3600) ++ bytes_u32_be(0) ++ bytes_byte(1) ++ "a" ++ bytes_u16_be(1) ++ "b" ++ bytes_u16_be(0)),
    Both = tls_ph_split((Nst ++ Ku), 0, nil, 0, -1, nil, true),
    Rot = case (Both =:= nil orelse Both =:= []) of
        true -> nil;
        false -> tls_ph_apply(Conn, al_at(Both, 0), (al_at(Both, 2) =:= 0))
    end,
    Half = tls_ph_split(al_sub(Ku, 0, 2), 0, nil, 0, -1, nil, true),
    Rest = case (Half =:= nil orelse Half =:= []) of
        true -> nil;
        false -> tls_ph_split(al_sub(Ku, 2, 5), 0, al_at(Half, 1), al_at(Half, 2), al_at(Half, 3), nil, true)
    end,
    Late = tls_ph_split((Ku ++ Nst), 0, nil, 0, -1, nil, true),
    case (not (Rot =:= nil orelse Rot =:= [])) of
        true ->
            case al_truthy(tls_update_owed(Rot)) of
                true ->
                    ((tlsconnection_s_secret(Rot) =:= hkdf_expand_label(Sec, "traffic upd", "", 32)) andalso
                        (word64_be(tlsconnection_s_seq(Rot)) =:= word64_be(tls_seq_zero())) andalso
                        (tlsconnection_c_secret(Rot) =:= Sec) andalso
                        (not (Half =:= nil orelse Half =:= [])) andalso
                        al_null(al_at(Half, 0)) andalso
                        (al_at(Half, 2) =:= 2) andalso
                        (not (Rest =:= nil orelse Rest =:= [])) andalso
                        (al_len(al_at(Rest, 0)) =:= 1) andalso
                        (al_at(Rest, 2) =:= 0) andalso
                        (not (Late =:= nil orelse Late =:= [])) andalso
                        al_null(tls_ph_apply(Conn, al_at(Late, 0), true)) andalso
                        al_null(tls_ph_apply(Conn, [(bytes_byte(24) ++ bytes_u24_be(1) ++ bytes_byte(2))], true)) andalso
                        al_null(tls_ph_split(Nst, 0, nil, 0, -1, nil, nil)) andalso
                        al_null(tls_ph_split((bytes_byte(13) ++ bytes_u24_be(1) ++ bytes_byte(0)), 0, nil, 0, -1, nil, true)) andalso
                        al_null(tls_ph_split((bytes_byte(24) ++ bytes_u24_be(2) ++ bytes_u16_be(0)), 0, nil, 0, -1, nil, true)));
                false -> nil
            end;
        false -> nil
    end.

%% Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
%% timeout-ms bounds the whole call. nil is terminal, including timeout; the caller must close the socket.
% !caps: !io
% -spec acr_tls_read(tlsconnection(), integer()) -> {tlsconnection(), R} | nil.
acr_tls_read(Conn, TimeoutMs) ->
    tls_read_loop(Conn, tls_deadline(TimeoutMs), nil, 0, -1, 32).

%% Send close_notify when the write sequence is still usable, then release the socket once.
% !caps: !io
% -spec acr_tls_close(tlsconnection()) -> boolean().
acr_tls_close(Conn) ->
    Fd = tlsconnection_fd(Conn),
    Client = tlsconnection_client(Conn),
    tls_write_enc(
        Fd,
        case al_truthy(Client) of
            true -> tlsconnection_c_key(Conn);
            false -> tlsconnection_s_key(Conn)
        end,
        case al_truthy(Client) of
            true -> tlsconnection_c_iv(Conn);
            false -> tlsconnection_s_iv(Conn)
        end,
        tls_write_seq(Conn),
        21,
        bytes_u16_be(256)
    ),
    acr_tcp_close(Fd).

%% Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256) or 4867 (TLS_CHACHA20_POLY1305_SHA256).
% -spec acr_tls_cipher(tlsconnection()) -> integer().
acr_tls_cipher(Conn) ->
    tlsmeta_cipher(tlsconnection_meta(Conn)).

%% Negotiated ALPN protocol, or "" when none was agreed.
% -spec acr_tls_alpn(tlsconnection()) -> string().
acr_tls_alpn(Conn) ->
    tlsmeta_alpn(tlsconnection_meta(Conn)).

%% Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response.
% -spec acr_tls_update_owed(tlsconnection()) -> boolean().
acr_tls_update_owed(Conn) ->
    tlsmeta_update_owed(tlsconnection_meta(Conn)).

%% DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
%% verified client certificate on an mTLS server connection, or "" when the peer sent none.
% -spec acr_tls_peer_cert(tlsconnection()) -> string().
acr_tls_peer_cert(Conn) ->
    tlsmeta_peer_cert(tlsconnection_meta(Conn)).

%% Bytes allowed before the blank line ending an HTTP header block (the lib/acr_http.aln default).
% local
% -spec https_max_header() -> integer().
https_max_header() ->
    65536.

%% Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec https_conn_actor(integer(), string(), string(), fun((#{atom() => string()}) -> #{atom() => R}), pid()) -> boolean().
https_conn_actor(Fd, CertDer, PrivSeed, Handler, Reaper) ->
    acr_https_handle_conn(Fd, CertDer, PrivSeed, Handler),
    begin
        Me = self(),
        (Reaper ! [closed | [Me]])
    end,
    true.

%% Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
%% killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
%% After 'stop it exits once every worker has finished.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec https_reaper(string(), string(), fun((#{atom() => string()}) -> #{atom() => R}), #{pid() => integer()}, boolean()) -> boolean().
https_reaper(CertDer, PrivSeed, Handler, Active, Stopping) ->
    case (al_truthy(Stopping) andalso (al_len(Active) =:= 0)) of
        true -> true;
        false ->
            Msg = receive AlMsg_1 -> AlMsg_1 end,
            case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= accept)) of
                true -> Fd = al_nth(1, Msg),
                Me = self(),
                W = spawn(fun() -> al_apply(fun() -> https_conn_actor(Fd, CertDer, PrivSeed, Handler, Me) end, nil) end),
                erlang:monitor(process, W),
                https_reaper(CertDer, PrivSeed, Handler, al_put(Active, W, Fd), Stopping);
                false -> case ((is_list(Msg) andalso Msg =/= []) andalso
                    ((al_car(Msg) =:= closed) orelse (al_car(Msg) =:= down)) andalso
                    maps:is_key(al_nth(1, Msg), Active)) of
                    true -> case (al_car(Msg) =:= down) of
                        true -> acr_tcp_close(maps:get(al_nth(1, Msg), Active, nil));
                        false -> nil
                    end,
                    https_reaper(CertDer, PrivSeed, Handler, maps:remove(al_nth(1, Msg), Active), Stopping);
                    false -> case (Msg =:= stop) of
                        true -> https_reaper(CertDer, PrivSeed, Handler, Active, true);
                        false -> https_reaper(CertDer, PrivSeed, Handler, Active, Stopping)
                    end
                end
            end
    end.

%% Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
%% still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
%% silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
% local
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

%% Start HTTPS with a handler receiving :method, :path, :query and :body strings.
%% The returned listener handle supplies the bound port and supports stop.
% !caps: (!io !fs-ro !actors !e)
% -spec acr_https_start(integer(), fun((#{atom() => string()}) -> #{atom() => R}), string(), string()) -> #{atom() => integer()}.
acr_https_start(Port, Handler, CertDer, PrivSeed) ->
    Lr = acr_tcp_listen(Port),
    case (Lr =:= nil orelse Lr =:= []) of
        true -> error("acr-https-start: cannot listen");
        false ->
            Lfd = al_car(Lr),
            ActualPort = al_cdr(Lr),
            Parent = self(),
            Reaper = spawn(fun() -> al_apply(fun() -> https_reaper(CertDer, PrivSeed, Handler, #{}, nil) end, nil) end),
            SrvPid = spawn(fun() -> al_apply(fun() -> (Parent ! [ready, ActualPort]),
    acr_https_accept_loop(Lfd, Reaper) end, nil) end),
            receive
                [ready, P] -> #{lfd => Lfd, port => P}
            after 5000 ->
                error("acr-https-start timeout")
            end
    end.

%% Get HTTPS server port.
% -spec acr_https_port(#{atom() => integer()}) -> integer().
acr_https_port(Handle) ->
    maps:get(port, Handle, nil).

%% Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper.
% !caps: (!io !actors)
% -spec acr_https_stop(#{atom() => integer()}) -> boolean().
acr_https_stop(Handle) ->
    acr_tcp_close(maps:get(lfd, Handle, nil)),
    true.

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
% local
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
% local
% -spec http_acc_bytes(httpacc()) -> string().
http_acc_bytes(A) ->
    bytes_concat(lists:reverse(httpacc_chunks(A))).

%% Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
%% An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
%% rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
%% Transfer-Encoding.
% local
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

%% Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
%% Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
%% Application Data records are tolerated, so an empty-record peer fails fast.
% local
% !caps: !io
% -spec acr_https_read_req_loop(tlsconnection(), integer(), httpacc(), integer(), integer()) -> {tlsconnection(), string()} | nil.
acr_https_read_req_loop(Conn, Deadline, Acc, MaxLen, RemEmpty) ->
    case (httpacc_want(Acc) =:= -2) of
        true -> al_cons(Conn, http_acc_bytes(Acc));
        false -> case ((httpacc_want(Acc) >= 0) andalso (httpacc_total(Acc) >= httpacc_want(Acc))) of
            true -> al_cons(Conn, al_sub(http_acc_bytes(Acc), 0, httpacc_want(Acc)));
            false -> Rd = acr_tls_read(Conn, tls_ms_left(Deadline)),
            case ((Rd =:= nil orelse Rd =:= []) orelse (al_cdr(Rd) =:= eof)) of
                true -> nil;
                false -> case (al_len(al_cdr(Rd)) =:= 0) of
                    true -> case (RemEmpty =< 0) of
                        true -> nil;
                        false -> acr_https_read_req_loop(al_car(Rd), Deadline, Acc, MaxLen, al_wrap((RemEmpty - 1)))
                    end;
                    false -> Next = http_acc_push(Acc, al_cdr(Rd), MaxLen),
                    case (Next =:= nil orelse Next =:= []) of
                        true -> nil;
                        false -> acr_https_read_req_loop(al_car(Rd), Deadline, Next, MaxLen, 16)
                    end
                end
            end
        end
    end.

%% Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec acr_https_handle_conn(integer(), string(), string(), fun((#{atom() => string()}) -> #{atom() => R})) -> boolean().
acr_https_handle_conn(Fd, CertDer, PrivSeed, Handler) ->
    Conn = tls_server_hs(Fd, tls_server_cfg(CertDer, PrivSeed), tls_deadline(10000)),
    case (Conn =:= nil orelse Conn =:= []) of
        true -> nil;
        false ->
            Rd = acr_https_read_req_loop(Conn, tls_deadline(30000), http_acc_new(), 4194304, 16),
            case (Rd =:= nil orelse Rd =:= []) of
                true -> acr_tcp_close(tlsconnection_fd(Conn));
                false ->
                    Conn2 = al_car(Rd),
                    RespWire = build_http_resp(call_http_handler(Handler, al_cdr(Rd))),
                    Conn3 = acr_tls_write(Conn2, RespWire),
                    case (Conn3 =:= nil orelse Conn3 =:= []) of
                        true -> nil;
                        false -> acr_tls_close(Conn3)
                    end
            end
    end.

%% Dispatch a simple HTTP/1.1 request as a string-valued map; headers are not exposed by this profile.
% local
% !caps: !e
% -spec call_http_handler(fun((#{atom() => string()}) -> #{atom() => R}), string()) -> #{atom() => R}.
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
    Handler(#{':method' => Method, ':path' => Path, ':query' => Query, ':body' => Body}).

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
    ("HTTP/1.1 " ++ number_to_string(Code) ++ " " ++ http_reason(Code) ++ "\r\n" ++ "Content-Type: " ++ Ct ++ "\r\n" ++ "Content-Length: " ++ number_to_string(al_len(Body)) ++ "\r\n" ++ "Connection: close\r\n\r\n" ++ Body).

%% Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string), a Content-Type
%% that is not one header field value, or a non-string body becomes a 500, so handler output that echoes
%% request data can never split the response or inject headers.
% local
% -spec build_http_resp(#{atom() => V}) -> string().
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
        true -> al_int(Status);
        false -> case (is_list(Status) andalso
            (al_len(Status) =:= 3) andalso
            al_truthy(http_digits_ok(Status, 0)) andalso
            (not (al_at(Status, 0) =:= 48))) of
            true -> al_int(Status);
            false -> -1
        end
    end,
    case ((Code > 0) andalso
        is_list(Body) andalso
        is_list(Ct) andalso
        (al_len(Ct) > 0) andalso
        al_truthy(http_value_ok(Ct, 0))) of
        true -> http_resp_wire(Code, Ct, Body);
        false -> http_resp_wire(500, "text/plain", "Internal Server Error")
    end.

%% Make HTTPS GET request (unpinned).
% !caps: (!io !fs-ro)
% -spec acr_https_get(string(), integer(), string()) -> string() | nil.
acr_https_get(Host, Port, Path) ->
    acr_https_request(Host, Port, "GET", Path, "", 10000).

%% Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
% !caps: (!io !fs-ro)
% -spec acr_https_get_pinned(string(), integer(), string(), string()) -> string() | nil.
acr_https_get_pinned(Host, Port, Path, ExpectedPub) ->
    case (not (al_len(ExpectedPub) =:= 32)) of
        true -> nil;
        false -> acr_https_request_impl(Host, Port, "GET", Path, "", ExpectedPub, 10000)
    end.

%% Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity.
% !caps: (!io !fs-ro)
% -spec acr_https_get_ca(string(), integer(), string(), string()) -> string() | nil.
acr_https_get_ca(Host, Port, Path, CaPemOrPath) ->
    acr_https_request_ca(Host, Port, Host, "GET", Path, "", CaPemOrPath, 10000).

%% Find the offset after the HTTP header terminator, or -1 when incomplete.
% local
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
% local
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
% local
% -spec https_wire_atom_p(string()) -> boolean().
https_wire_atom_p(S) ->
    case (al_len(S) > 0) of true -> https_wire_atom_loop(S, 0, al_len(S)); false -> nil end.

%% Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
%% linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
% local
% !caps: !io
% -spec acr_https_read_loop(tlsconnection(), integer(), httpacc(), integer(), integer()) -> {tlsconnection(), string()} | nil.
acr_https_read_loop(Conn, Deadline, Acc, MaxLen, RemEmpty) ->
    case ((httpacc_want(Acc) >= 0) andalso (httpacc_total(Acc) >= httpacc_want(Acc))) of
        true -> al_cons(Conn, http_acc_bytes(Acc));
        false ->
            Rd = acr_tls_read(Conn, tls_ms_left(Deadline)),
            case (Rd =:= nil orelse Rd =:= []) of
                true -> nil;
                false -> case (al_cdr(Rd) =:= eof) of
                    true -> al_cons(al_car(Rd), http_acc_bytes(Acc));
                    false -> case (al_len(al_cdr(Rd)) =:= 0) of
                        true -> case (RemEmpty =< 0) of
                            true -> nil;
                            false -> acr_https_read_loop(al_car(Rd), Deadline, Acc, MaxLen, al_wrap((RemEmpty - 1)))
                        end;
                        false -> Next = http_acc_push(Acc, al_cdr(Rd), MaxLen),
                        case (Next =:= nil orelse Next =:= []) of
                            true -> nil;
                            false -> acr_https_read_loop(al_car(Rd), Deadline, Next, MaxLen, 16)
                        end
                    end
                end
            end
    end.

%% A header terminator split across byte-sized chunks is found once, Content-Length completes the request,
%% empty chunks change nothing, oversized or smuggling-shaped headers fail, and CR/LF never reaches a
%% request or response line.
% local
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

%% Internal HTTPS request implementation with optional Ed25519 pubkey pinning. timeout-ms bounds the
%% whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
% local
% !caps: (!io !fs-ro)
% -spec acr_https_request_impl(string(), integer(), string(), string(), string(), string(), integer()) -> string() | nil.
acr_https_request_impl(Host, Port, Method, Path, Body, PinPub, TimeoutMs) ->
    ReqPath = case (al_len(Path) > 0) of
        true -> Path;
        false -> "/"
    end,
    case (not (al_truthy(https_wire_atom_p(Host)) andalso
        al_truthy(https_wire_atom_p(Method)) andalso
        al_truthy(https_wire_atom_p(ReqPath)))) of
        true -> nil;
        false ->
            Deadline = tls_deadline(TimeoutMs),
            Conn = case (al_len(PinPub) > 0) of
                true -> acr_tls_connect_pinned(Host, Port, PinPub, TimeoutMs);
                false -> acr_tls_connect(Host, Port, TimeoutMs)
            end,
            acr_https_request_connection(Conn, Host, Method, ReqPath, Body, Deadline)
    end.

%% Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline.
% local
% !caps: !io
% -spec acr_https_request_connection(tlsconnection() | nil, string(), string(), string(), string(), integer()) -> string() | nil.
acr_https_request_connection(Conn, Host, Method, Path, Body, Deadline) ->
    ReqPath = case (al_len(Path) > 0) of
        true -> Path;
        false -> "/"
    end,
    case ((Conn =:= nil orelse Conn =:= []) orelse
        (not (al_truthy(https_wire_atom_p(Host)) andalso
            al_truthy(https_wire_atom_p(Method)) andalso
            al_truthy(https_wire_atom_p(ReqPath))))) of
        true ->
            case (Conn =:= nil orelse Conn =:= []) of
                true -> nil;
                false ->
                    _ = acr_tcp_close(tlsconnection_fd(Conn)),
                    nil
            end;
        false ->
            Req = (Method ++ " " ++ ReqPath ++ " HTTP/1.1\r\n" ++ "Host: " ++ Host ++ "\r\n" ++ "Content-Length: " ++ number_to_string(al_len(Body)) ++ "\r\n" ++ "Connection: close\r\n\r\n" ++ Body),
            Conn2 = acr_tls_write(Conn, Req),
            case (Conn2 =:= nil orelse Conn2 =:= []) of
                true -> nil;
                false ->
                    RdResult = acr_https_read_loop(Conn2, Deadline, http_acc_new(), 4194304, 16),
                    case (RdResult =:= nil orelse RdResult =:= []) of
                        true ->
                            _ = acr_tcp_close(tlsconnection_fd(Conn2)),
                            nil;
                        false ->
                            Conn3 = al_car(RdResult),
                            Resp = al_cdr(RdResult),
                            acr_tls_close(Conn3),
                            Bs = find_http_body_start(Resp, 0),
                            case (Bs < 0) of
                                true -> nil;
                                false ->
                                    Cl = parse_http_content_length(Resp, 0, Bs, -2),
                                    GotBody = al_sub(Resp, Bs, al_len(Resp)),
                                    case (Cl =:= -1) of
                                        true -> nil;
                                        false -> case ((Cl >= 0) andalso (not (al_len(GotBody) =:= Cl))) of
                                            true -> nil;
                                            false -> GotBody
                                        end
                                    end
                            end
                    end
            end
    end.

%% Make HTTPS request (unpinned). Returns verified response body or nil.
% !caps: (!io !fs-ro)
% -spec acr_https_request(string(), integer(), string(), string(), string(), integer()) -> string() | nil.
acr_https_request(Host, Port, Method, Path, Body, TimeoutMs) ->
    acr_https_request_impl(Host, Port, Method, Path, Body, "", TimeoutMs).

%% Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
% !caps: (!io !fs-ro)
% -spec acr_https_request_pinned(string(), integer(), string(), string(), string(), string(), integer()) -> string() | nil.
acr_https_request_pinned(Host, Port, Method, Path, Body, ExpectedPub, TimeoutMs) ->
    case (not (al_len(ExpectedPub) =:= 32)) of
        true -> nil;
        false -> acr_https_request_impl(Host, Port, Method, Path, Body, ExpectedPub, TimeoutMs)
    end.

%% Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110.
% local
% -spec https_host_header(string()) -> string().
https_host_header(Sni) ->
    case ((bytes_find_byte(Sni, 0, 58) >= 0) andalso
        (not ((al_len(Sni) >= 2) andalso
            (al_at(Sni, 0) =:= 91) andalso
            (al_at(Sni, al_wrap((al_len(Sni) - 1))) =:= 93)))) of
        true -> ("[" ++ Sni ++ "]");
        false -> Sni
    end.

%% Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
%% Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
% !caps: (!io !fs-ro)
% -spec acr_https_request_ca(string(), integer(), string(), string(), string(), string(), string(), integer()) -> string() | nil.
acr_https_request_ca(Host, Port, Sni, Method, Path, Body, CaPemOrPath, TimeoutMs) ->
    ReqPath = case (al_len(Path) > 0) of
        true -> Path;
        false -> "/"
    end,
    case (not (al_truthy(https_wire_atom_p(Host)) andalso
        al_truthy(https_wire_atom_p(Sni)) andalso
        al_truthy(https_wire_atom_p(Method)) andalso
        al_truthy(https_wire_atom_p(ReqPath)))) of
        true -> nil;
        false ->
            Deadline = tls_deadline(TimeoutMs),
            Pem = x509_load_ca_argument(CaPemOrPath),
            acr_https_request_connection(
                tls_connect_impl(Host, Port, tls_client_cfg(Sni, "", Pem, true), TimeoutMs),
                https_host_header(Sni),
                Method,
                ReqPath,
                Body,
                Deadline
            )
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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

