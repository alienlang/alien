% [Alien pure view (erlang) | 88 fns, 4 structs | 3 effectful]
-module(acr_tls_asn1).
-export([hostname_ip_literal/1, x509_endpoint_match/5, x509_hostname_match/4, pem_parse_certs/1, pem_load_system_ca/0, pem_parse_ec_key/1, x509_self_check/0, tls_extract_cert_ed25519_pub/1, x509_cert_pubkey/1, decimal_at/3, x509_now_seconds/0, x509_time_valid/2, x509_max_sig_checks/0, x509_issuer_eligible/4, x509_eku_permits/2, x509_without/3, x509_leaf_usage_ok/2, x509_parse_list/2, x509_parse_roots/2, x509_load_ca_argument/1, tls_extract_leaf_cert/1, tls_extract_cert_chain/1]).

%% Public-key material decoded from SubjectPublicKeyInfo.
-record(x509publickey, {kind, key, exponent}).

%% Parsed extension state accumulated while walking an Extensions sequence.
-record(x509extensions, {san_dns_names, san_ip_names, san_present, is_ca, path_len, key_usage_present, key_cert_sign, digital_signature, eku_server_auth, eku_client_auth}).

%% Parsed certificate fields required by path and endpoint validation.
-record(x509certificate, {der, tbs, sig_alg, signature, issuer, subject, not_before, not_after, common_name, san_dns_names, san_ip_names, san_present, is_ca, path_len, key_usage_present, key_cert_sign, digital_signature, eku_server_auth, public_key, eku_client_auth}).

%% Outcome of one path search: ok when a trusted path was found, budget the signature-verification
%% allowance left, so an exhaustive search can never cost more checks than it started with.
-record(x509pathres, {ok, budget}).

% module acr_tls_asn1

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
% -spec x509_hostname_match(string(), list(string()), string(), boolean()) -> boolean().
x509_hostname_match(Host, SanNames, CommonName, SanPresent) ->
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
% -spec pem_parse_certs(string()) -> list(string()).
pem_parse_certs(Pem) ->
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
% -spec pem_load_system_ca() -> string().
pem_load_system_ca() ->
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
                (al_sub(Der, al_wrap((al_nth(1, Bits) + 1)), al_nth(2, Bits)) =:= ecdsa_p256_public_key_impl(D)))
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
        false -> case (x509_mldsa_alg_level(Der, Alg) > 0) of
            true -> parse_pkcs8_mldsa(Der);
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
        end
    end.

%% Decode an ML-DSA PKCS #8 key (seed, expandedKey or both, checked by exp.x509_pqc) to (cons 'mldsaNN seed);
%% nil for an expanded-only key, since TLS signing needs the 32-byte seed.
% local
% -spec parse_pkcs8_mldsa(string()) -> {atom(), string()} | nil.
parse_pkcs8_mldsa(Der) ->
    case exp_x509_pqc:mldsa_pkcs8_decode(Der) of
        _ -> case (al_len(exp_x509_pqc:mldsaprivkey_seed(k)) =:= 32) of
            true -> al_cons(exp_x509_pqc:mldsa_kind(exp_x509_pqc:mldsaprivkey_level(k)), exp_x509_pqc:mldsaprivkey_seed(k));
            false -> nil
        end;
        _ -> nil;
        _ -> nil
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
%% (P-256, Ed25519 or seed-bearing ML-DSA). Returns (cons 'p256 d), (cons 'ed25519 seed) or
%% (cons 'mldsa44/'mldsa65/'mldsa87 seed), or nil for anything else.
% -spec pem_parse_ec_key(string()) -> {atom(), string()} | nil.
pem_parse_ec_key(Pem) ->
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

%% ML-DSA level (44, 65 or 87) of an AlgorithmIdentifier TLV holding exactly an id-ml-dsa-* OID with absent
%% parameters, else 0.
% local
% -spec x509_mldsa_alg_level(string(), list(integer())) -> integer().
x509_mldsa_alg_level(Buf, Alg) ->
    V = al_sub(Buf, al_nth(1, Alg), al_nth(2, Alg)),
    case (not (al_len(V) =:= 11)) of
        true -> 0;
        false -> case (V =:= al_sub(exp_x509_pqc:mldsa_alg_id_der(44), 2, 13)) of
            true -> 44;
            false -> case (V =:= al_sub(exp_x509_pqc:mldsa_alg_id_der(65), 2, 13)) of
                true -> 65;
                false -> case (V =:= al_sub(exp_x509_pqc:mldsa_alg_id_der(87), 2, 13)) of
                    true -> 87;
                    false -> 0
                end
            end
        end
    end.

%% Map supported X.509 signature OIDs to internal names ('mldsa44/'mldsa65/'mldsa87 for pure ML-DSA).
% local
% -spec x509_signature_kind(string(), list(integer())) -> atom() | nil.
x509_signature_kind(Buf, Alg) ->
    Oid = der_read_tlv(Buf, al_nth(1, Alg), al_nth(2, Alg)),
    Lvl = x509_mldsa_alg_level(Buf, Alg),
    case (Oid =:= nil orelse Oid =:= []) of
        true -> nil;
        false ->
            V = al_sub(Buf, al_nth(1, Oid), al_nth(2, Oid)),
            case (Lvl > 0) of
                true -> exp_x509_pqc:mldsa_kind(Lvl);
                false -> case (V =:= (bytes_byte(43) ++ bytes_byte(101) ++ bytes_byte(112))) of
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

%% Decode Ed25519, P-256, RSA or exact-length ML-DSA-44/65/87 SubjectPublicKeyInfo.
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
            Lvl = x509_mldsa_alg_level(Buf, Alg),
            case (Oid =:= nil orelse Oid =:= []) of
                true -> nil;
                false ->
                    Ov = al_sub(Buf, al_nth(1, Oid), al_nth(2, Oid)),
                    case (Lvl > 0) of
                        true -> case (al_len(Key) =:= exp_x509_pqc:mldsa_pk_len(Lvl)) of
                            true -> make_x509publickey(exp_x509_pqc:mldsa_kind(Lvl), Key, 0);
                            false -> nil
                        end;
                        false -> case (Ov =:= (bytes_byte(43) ++ bytes_byte(101) ++ bytes_byte(112))) of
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
% -spec x509_cert_pubkey(string()) -> string() | nil.
x509_cert_pubkey(CertDer) ->
    tls_extract_cert_ed25519_pub(CertDer).

%% Parse a decimal integer beginning at off, stopping at the first nondigit.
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
%% /sys/class/rtc/rtc0/since_epoch when present and within [-1, +3]s (eliminating floor(btime)+floor(uptime)
%% 0..1.99s truncation lag and preventing a +2s->+3s boundary flap back to proc-now, while still rejecting
%% unsynced or local-time hardware RTCs).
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
                    Diff = al_wrap((Rtc - ProcNow)),
                    case ((Diff >= -1) andalso (Diff =< 3)) of
                        true -> Rtc;
                        false -> ProcNow
                    end;
                false -> ProcNow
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
% -spec x509_max_sig_checks() -> integer().
x509_max_sig_checks() ->
    100.

%% Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint.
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
% -spec x509_eku_permits(x509certificate(), boolean()) -> boolean().
x509_eku_permits(Cert, ClientAuth) ->
    case al_truthy(ClientAuth) of
        true -> x509certificate_eku_client_auth(Cert);
        false -> x509certificate_eku_server_auth(Cert)
    end.

%% Drop every intermediate whose DER equals used, so a path never revisits a certificate.
% -spec x509_without(list(x509certificate()), x509certificate(), list(x509certificate())) -> list(x509certificate()).
x509_without(Certs, Used, Acc) ->
    case (Certs =:= nil orelse Certs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (x509certificate_der(al_car(Certs)) =:= x509certificate_der(Used)) of
            true -> x509_without(al_cdr(Certs), Used, Acc);
            false -> x509_without(al_cdr(Certs), Used, al_cons(al_car(Certs), Acc))
        end
    end.

%% Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present.
% -spec x509_leaf_usage_ok(x509certificate(), boolean()) -> boolean().
x509_leaf_usage_ok(Cert, ClientAuth) ->
    case ((not al_truthy(x509certificate_key_usage_present(Cert))) orelse
        al_truthy(x509certificate_digital_signature(Cert))) of
        true ->
            x509_eku_permits(Cert, ClientAuth);
        false -> nil
    end.

%% Parse all certificates in a DER list, failing closed if any is malformed.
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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

