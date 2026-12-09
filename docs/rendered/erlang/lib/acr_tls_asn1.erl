% [Alien pure view (erlang) | 42 fns, 4 structs | 3 effectful]
-module(acr_tls_asn1).
-export([hostname_ip_literal/1, x509_endpoint_match/5, x509_hostname_match/4, pem_parse_certs/1, pem_load_system_ca/0, pem_parse_ec_key/1, tls_extract_cert_ed25519_pub/1, x509_cert_pubkey/1, x509_self_check/0, decimal_at/3, x509_now_seconds/0, x509_time_valid/2, x509_max_sig_checks/0, x509_issuer_eligible/4, x509_eku_permits/2, x509_without/3, x509_leaf_usage_ok/2, x509_parse_list/2, x509_parse_roots/2, x509_load_ca_argument/1, tls_extract_leaf_cert/1, tls_extract_cert_chain/1]).

%% Public-key material decoded from SubjectPublicKeyInfo.
-record(x509publickey, {kind, key, exponent}).

%% Parsed extension summary exposed for TLS self-checks and adapter compatibility.
-record(x509extensions, {san_dns_names, san_ip_names, san_present, is_ca, path_len, key_usage_present, key_cert_sign, digital_signature, eku_server_auth, eku_client_auth}).

%% Parsed certificate fields required by TLS path and endpoint validation.
-record(x509certificate, {der, tbs, sig_alg, signature, issuer, subject, not_before, not_after, common_name, san_dns_names, san_ip_names, san_present, is_ca, path_len, key_usage_present, key_cert_sign, digital_signature, eku_server_auth, public_key, eku_client_auth}).

%% Outcome of one path search: ok when a trusted path was found, budget the signature-verification
%% allowance left, so an exhaustive search can never cost more checks than it started with.
-record(x509pathres, {ok, budget}).

% module acr_tls_asn1

%% Parse an IPv4 or IPv6 literal (allowing RFC 3986 brackets around IPv6) into 4 or 16 raw bytes, or nil.
% local
% -spec parse_ip_literal(string()) -> string() | nil.
parse_ip_literal(S) ->
    N = al_len(S),
    case ((N >= 2) andalso (al_at(S, 0) =:= 91) andalso (al_at(S, al_wrap((N - 1))) =:= 93)) of
        true ->
            case x509_ext:x509_parse_ip_bytes(al_sub(S, 1, al_wrap((N - 1)))) of
                _ -> case (al_len(raw) =:= 16) of
                    true -> raw;
                    false -> nil
                end;
                _ -> nil;
                _ -> nil
            end;
        false ->
            case x509_ext:x509_parse_ip_bytes(S) of
                _ -> raw;
                _ -> nil;
                _ -> nil
            end
    end.

%% Return true when s is an IPv4 or IPv6 literal (including bracketed IPv6).
% -spec hostname_ip_literal(string()) -> boolean().
hostname_ip_literal(S) ->
    (not al_null(parse_ip_literal(S))).

%% Match one RFC 6125 IP identity by canonical 4- or 16-byte equality.
% local
% -spec hostname_ip_pattern_match(string(), string()) -> boolean().
hostname_ip_pattern_match(Host, Pattern) ->
    Hb = parse_ip_literal(Host),
    Pb = parse_ip_literal(Pattern),
    ((not (Hb =:= nil orelse Hb =:= [])) andalso
        (not (Pb =:= nil orelse Pb =:= [])) andalso
        (Hb =:= Pb)).

%% Match a DNS host against any presented dNSName SAN identity via x509_ext.
% local
% -spec hostname_dns_any_match(string(), list(string())) -> boolean().
hostname_dns_any_match(Host, Names) ->
    case (not (Names =:= nil orelse Names =:= [])) of
        true ->
            case x509_ext:x509_match_hostname(al_car(Names), Host) of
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

%% Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4.
% -spec x509_endpoint_match(string(), list(string()), list(string()), string(), boolean()) -> boolean().
x509_endpoint_match(Host, SanDns, SanIps, CommonName, SanPresent) ->
    case al_truthy(hostname_ip_literal(Host)) of
        true -> hostname_ip_any_match(Host, SanIps);
        false -> case al_truthy(SanPresent) of
            true -> hostname_dns_any_match(Host, SanDns);
            false -> x509_ext:x509_match_hostname(CommonName, Host)
        end
    end.

%% Match a host against SAN identities, falling back to CN only when SAN is absent.
% -spec x509_hostname_match(string(), list(string()), string(), boolean()) -> boolean().
x509_hostname_match(Host, SanNames, CommonName, SanPresent) ->
    case al_truthy(hostname_ip_literal(Host)) of
        true -> case al_truthy(SanPresent) of true -> hostname_ip_any_match(Host, SanNames); false -> nil end;
        false -> case al_truthy(SanPresent) of
            true -> hostname_dns_any_match(Host, SanNames);
            false -> x509_ext:x509_match_hostname(CommonName, Host)
        end
    end.

%% Collect DER bytes of all CERTIFICATE blocks from decoded PEM blocks in order.
% local
% -spec collect_cert_blocks(list(pem:pemblock()), list(string())) -> list(string()).
collect_cert_blocks(Blks, Acc) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> lists:reverse(Acc);
        false -> case (pem:pemblock_label(al_car(Blks)) =:= "CERTIFICATE") of
            true -> collect_cert_blocks(al_cdr(Blks), al_cons(pem:pemblock_bytes(al_car(Blks)), Acc));
            false -> collect_cert_blocks(al_cdr(Blks), Acc)
        end
    end.

%% Extract every CERTIFICATE PEM block into raw DER byte strings (empty list on malformed PEM).
% -spec pem_parse_certs(string()) -> list(string()).
pem_parse_certs(PemText) ->
    case pem:pem_decode_all(PemText) of
        _ -> collect_cert_blocks(blks, nil);
        _ -> nil;
        _ -> nil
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

%% Convert a parsed x509/X509PrivateKey into the TLS key pair ('p256/'ed25519/'mldsaNN . raw-secret).
% local
% -spec map_private_key(x509:x509privatekey()) -> {atom(), string()} | nil.
map_private_key(K) ->
    case K of
        _ -> al_cons(p256, d);
        _ -> al_cons(ed25519, seed);
        _ -> case (al_len(x509_pqc:mldsaprivkey_seed(mk)) =:= 32) of
            true -> al_cons(x509_pqc:mldsa_kind(x509_pqc:mldsaprivkey_level(mk)), x509_pqc:mldsaprivkey_seed(mk));
            false -> nil
        end;
        _ -> nil;
        _ -> nil
    end.

%% Find the first PEM block matching label (for multi-block bundles containing certs + key).
% local
% -spec find_pem_block(list(pem:pemblock()), string()) -> pem:pemblock() | nil.
find_pem_block(Blks, Label) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> nil;
        false -> case (pem:pemblock_label(al_car(Blks)) =:= Label) of
            true -> al_car(Blks);
            false -> find_pem_block(al_cdr(Blks), Label)
        end
    end.

%% Parse a single PEM block through x509/pkcs8-parse-pem, rejecting encrypted/legacy headers.
% local
% -spec parse_key_block(pem:pemblock() | nil) -> {atom(), string()} | nil.
parse_key_block(Blk) ->
    case ((Blk =:= nil orelse Blk =:= []) orelse (not al_null(pem:pemblock_headers(Blk)))) of
        true -> nil;
        false ->
            case pem:pem_encode(pem:pemblock_label(Blk), pem:pemblock_bytes(Blk)) of
                _ -> nil;
                _ -> case x509:pkcs8_parse_pem('one-pem') of
                    _ -> map_private_key(k);
                    _ -> nil;
                    _ -> nil
                end;
                _ -> nil
            end
    end.

%% Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
%% (P-256, Ed25519 or seed-bearing ML-DSA). Returns (cons 'p256 d), (cons 'ed25519 seed) or
%% (cons 'mldsa44/'mldsa65/'mldsa87 seed), or nil for anything else.
% -spec pem_parse_ec_key(string()) -> {atom(), string()} | nil.
pem_parse_ec_key(PemText) ->
    case pem:pem_decode_all(PemText) of
        _ -> nil;
        _ -> Ec = find_pem_block(blks, "EC PRIVATE KEY"),
        case (not (Ec =:= nil orelse Ec =:= [])) of
            true -> parse_key_block(Ec);
            false -> parse_key_block(find_pem_block(blks, "PRIVATE KEY"))
        end;
        _ -> nil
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

%% Map x509_ext SigAlg into the TLS certificate signature algorithm symbol (requiring SHA-256 PSS params).
% local
% -spec map_sig_alg(x509_ext:sigalg()) -> atom() | nil.
map_sig_alg(Sa) ->
    K = x509_ext:sigalg_kind(Sa),
    case ((K =:= ed25519) orelse
        (K =:= 'ecdsa-sha256') orelse
        (K =:= 'rsa-sha256') orelse
        (K =:= mldsa44) orelse
        (K =:= mldsa65) orelse
        (K =:= mldsa87)) of
        true -> K;
        false -> case (K =:= 'rsa-pss') of
            true -> Pp = x509_ext:sigalg_pss(Sa),
            case ((not (Pp =:= nil orelse Pp =:= [])) andalso
                (x509_ext:pssparams_hash_alg(Pp) =:= sha256) andalso
                (x509_ext:pssparams_mgf_hash(Pp) =:= sha256) andalso
                (x509_ext:pssparams_salt_len(Pp) =:= 32)) of
                true -> 'rsa-pss-sha256';
                false -> nil
            end;
            false -> nil
        end
    end.

%% Convert a positive BigInt modulus into big-endian bytes of exact byte width nlen.
% local
% -spec rsa_mod_bytes(integer(), integer()) -> string() | nil.
rsa_mod_bytes(N, Bits) ->
    Nb = al_wrap(al_div(al_wrap((Bits + 7)), 8)),
    case ((Nb < 256) orelse (Nb > 512)) of
        true -> nil;
        false ->
            case x509_crypto:uint_to_bytes_be(N, Nb) of
                _ -> nil;
                _ -> case ((al_len(raw) =:= Nb) andalso (al_at(raw, 0) >= 128)) of
                    true -> raw;
                    false -> nil
                end;
                _ -> nil
            end
    end.

%% Map x509_ext X509PublicKey into TLS X509PublicKey, enforcing uncompressed P-256 and 2048..4096-bit RSA.
% local
% -spec map_spki(x509_ext:x509publickey()) -> x509publickey() | nil.
map_spki(Pk) ->
    case Pk of
        _ -> case (al_len(k) =:= 32) of
            true -> make_x509publickey(ed25519, k, 0);
            false -> nil
        end;
        _ -> case ((curve =:= p256) andalso (not al_null(p256_decode_public(pt)))) of
            true -> make_x509publickey(p256, pt, 0);
            false -> nil
        end;
        _ -> case ((e < 3) orelse (e > 4294967295)) of
            true -> nil;
            false ->
                Ei = trunc(al_f64(e)),
                Nb = rsa_mod_bytes(n, bits),
                case ((Nb =:= nil orelse Nb =:= []) orelse ((Ei band 1) =:= 0)) of
                    true -> nil;
                    false -> make_x509publickey(rsa, Nb, Ei)
                end
        end;
        _ -> nil;
        _ -> case (al_len(k) =:= x509_pqc:mldsa_pk_len(lvl)) of
            true -> make_x509publickey(x509_pqc:mldsa_kind(lvl), k, 0);
            false -> nil
        end;
        _ -> nil;
        _ -> nil
    end.

%% True when oid appears in eku-oids (or oid-eku-any is present).
% local
% -spec eku_has_oid(list(string()), string()) -> boolean().
eku_has_oid(Oids, Want) ->
    case (Oids =:= nil orelse Oids =:= []) of
        true -> nil;
        false -> case ((al_car(Oids) =:= Want) orelse (al_car(Oids) =:= x509_ext:oid_eku_any())) of
            true -> true;
            false -> eku_has_oid(al_cdr(Oids), Want)
        end
    end.

%% Fail closed on any critical extension that acr_tls does not enforce (only BC, KU, EKU, SAN are enforced).
% local
% -spec has_unhandled_critical_ext(list(x509_ext:rawextension())) -> boolean().
has_unhandled_critical_ext(Exts) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> nil;
        false ->
            E = al_car(Exts),
            Oid = x509_ext:rawextension_oid(E),
            case (al_truthy(x509_ext:rawextension_critical_p(E)) andalso
                (not ((Oid =:= x509_ext:oid_ext_basic_constraints()) orelse
                    (Oid =:= x509_ext:oid_ext_key_usage()) orelse
                    (Oid =:= x509_ext:oid_ext_eku()) orelse
                    (Oid =:= x509_ext:oid_ext_san())))) of
                true -> true;
                false -> has_unhandled_critical_ext(al_cdr(Exts))
            end
    end.

%% Parse an X.509 DER certificate via lib/x509.aln and project it into X509Certificate.
% local
% -spec x509_parse_certificate(string()) -> x509certificate() | nil.
x509_parse_certificate(Der) ->
    case x509:x509_parse_der(Der) of
        _ -> nil;
        _ -> Kind = map_sig_alg(x509_ext:x509cert_sig_alg(c)),
        Key = map_spki(x509_ext:x509cert_spki(c)),
        Nb = x509_ext:x509cert_not_before_unix(c),
        Na = x509_ext:x509cert_not_after_unix(c),
        Ext = x509_ext:x509cert_extensions(c),
        Nc = x509_ext:x509extensions_name_constraints(Ext),
        MldsaKuBad = case x509_ext:x509cert_spki(c) of
            _ -> case al_truthy(x509_ext:x509extensions_has_key_usage_p(Ext)) of
                true ->
                    (not al_truthy(x509_pqc:mldsa_ku_allowed_p(x509_ext:x509extensions_key_usage_bits(Ext))));
                false -> nil
            end;
            _ -> nil
        end,
        case ((Kind =:= nil orelse Kind =:= []) orelse
            (Key =:= nil orelse Key =:= []) orelse
            (Nb < 0) orelse
            (Na < 0) orelse
            (Nb > Na) orelse
            al_truthy(MldsaKuBad) orelse
            al_truthy(x509_ext:nameconstraints_present_p(Nc)) orelse
            al_truthy(has_unhandled_critical_ext(x509_ext:x509extensions_all_extensions(Ext)))) of
            true -> nil;
            false ->
                San = x509_ext:x509extensions_san(Ext),
                Bc = x509_ext:x509extensions_basic_constraints(Ext),
                Ekus = x509_ext:x509extensions_eku_oids(Ext),
                EkuAny = (Ekus =:= nil orelse Ekus =:= []),
                CnOpt = x509_ext:x509_name_cn(x509_ext:x509cert_subject(c)),
                make_x509certificate(
                    Der,
                    x509_ext:x509cert_tbs_der(c),
                    Kind,
                    x509_ext:x509cert_sig_bytes(c),
                    x509_ext:x509name_raw_der(x509_ext:x509cert_issuer(c)),
                    x509_ext:x509name_raw_der(x509_ext:x509cert_subject(c)),
                    Nb,
                    Na,
                    case (CnOpt =:= nil orelse CnOpt =:= []) of
                        true -> "";
                        false -> CnOpt
                    end,
                    x509_ext:subjectaltname_dns_names(San),
                    x509_ext:subjectaltname_ip_strings(San),
                    x509_ext:subjectaltname_present_p(San),
                    x509_ext:basicconstraints_ca_p(Bc),
                    case al_truthy(x509_ext:basicconstraints_has_path_len_p(Bc)) of
                        true -> x509_ext:basicconstraints_path_len(Bc);
                        false -> -1
                    end,
                    x509_ext:x509extensions_has_key_usage_p(Ext),
                    x509_ext:x509_has_key_usage_p(c, x509_ext:ku_key_cert_sign()),
                    x509_ext:x509_has_key_usage_p(c, x509_ext:ku_digital_signature()),
                    case EkuAny of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            eku_has_oid(Ekus, x509_ext:oid_eku_server_auth())
                    end,
                    Key,
                    case EkuAny of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            eku_has_oid(Ekus, x509_ext:oid_eku_client_auth())
                    end
                )
        end;
        _ -> nil
    end.

%% Extract Ed25519 32-byte public key structurally from an X.509 DER certificate via lib/x509.aln.
% -spec tls_extract_cert_ed25519_pub(string()) -> string() | nil.
tls_extract_cert_ed25519_pub(CertDer) ->
    case x509:x509_parse_der(CertDer) of
        _ -> nil;
        _ -> case x509_ext:x509cert_spki(c) of
            _ -> case (al_len(k) =:= 32) of
                true -> k;
                false -> nil
            end;
            _ -> nil
        end;
        _ -> nil
    end.

%% Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
% -spec x509_cert_pubkey(string()) -> string() | nil.
x509_cert_pubkey(CertDer) ->
    tls_extract_cert_ed25519_pub(CertDer).

%% Wrap a raw BasicConstraints extnValue byte list inside an Extensions SEQUENCE and parse via x509_ext.
% local
% -spec x509_bc_probe(list(integer()), list(string())) -> x509_ext:basicconstraints() | nil.
x509_bc_probe(Bytes, Acc) ->
    case (Bytes =:= nil orelse Bytes =:= []) of
        true ->
            Val = bytes_concat(lists:reverse(Acc)),
            Ext = (bytes_byte(48) ++ bytes_byte(al_wrap((7 + al_len(Val)))) ++ bytes_byte(6) ++ bytes_byte(3) ++ bytes_byte(85) ++ bytes_byte(29) ++ bytes_byte(19) ++ bytes_byte(4) ++ bytes_byte(al_len(Val)) ++ Val),
            Seq = (bytes_byte(48) ++ bytes_byte(al_len(Ext)) ++ Ext),
            case x509_ext:parse_extensions_der(Seq, 0, al_len(Seq), x509_ext:x509_default_limits(), true) of
                _ -> x509_ext:x509extensions_basic_constraints(ex);
                _ -> nil;
                _ -> nil
            end;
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
    V6 = parse_ip_literal("::ffff:127.0.0.1"),
    case (not (Empty =:= nil orelse Empty =:= [])) of
        true ->
            case (not al_truthy(x509_ext:basicconstraints_ca_p(Empty))) of
                true ->
                    case (not al_truthy(x509_ext:basicconstraints_has_path_len_p(Empty))) of
                        true ->
                            case (not (Ca =:= nil orelse Ca =:= [])) of
                                true ->
                                    case al_truthy(x509_ext:basicconstraints_ca_p(Ca)) of
                                        true ->
                                            case (not al_truthy(x509_ext:basicconstraints_has_path_len_p(Ca))) of
                                                true ->
                                                    case (not (Ca0 =:= nil orelse Ca0 =:= [])) of
                                                        true ->
                                                            case al_truthy(x509_ext:basicconstraints_ca_p(Ca0)) of
                                                                true ->
                                                                    case al_truthy(x509_ext:basicconstraints_has_path_len_p(Ca0)) of
                                                                        true ->
                                                                            case (x509_ext:basicconstraints_path_len(Ca0) =:= 0) of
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
                                                                                                                                    case (not al_truthy(x509_ext:x509_match_hostname("*.com.", "bank.com."))) of
                                                                                                                                        true ->
                                                                                                                                            case (not al_truthy(x509_ext:x509_match_hostname("*.com", "bank.com"))) of
                                                                                                                                                true ->
                                                                                                                                                    case (not al_truthy(x509_ext:x509_match_hostname("*..com", "a..com"))) of
                                                                                                                                                        true ->
                                                                                                                                                            case (not al_truthy(x509_ext:x509_match_hostname("*.*.com", "a.b.com"))) of
                                                                                                                                                                true ->
                                                                                                                                                                    case (not al_truthy(x509_ext:x509_match_hostname("127.0.0.1.", "127.0.0.1."))) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case (not al_truthy(x509_ext:x509_match_hostname("www.example.com", "www.example.com.."))) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(x509_ext:x509_match_hostname("www.example.com", "www.example.com.")) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(x509_ext:x509_match_hostname("*.example.com.", "a.example.com")) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case (not (V6 =:= nil orelse V6 =:= [])) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case (V6 =:= parse_ip_literal("0:0:0:0:0:ffff:7f00:1")) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case (not al_null(parse_ip_literal("[::1.2.3.4]"))) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case (parse_ip_literal("[::1.2.3.4]") =:= parse_ip_literal("::102:304")) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case al_null(parse_ip_literal("::ffff:127.0.0.256")) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case al_null(parse_ip_literal("1:2:3:4:5:6:7:1.2.3.4")) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case al_null(parse_ip_literal("::ffff:1.2.3.4:5")) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case al_null(parse_ip_literal("[1.2.3.4]")) of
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
            end;
        false -> nil
    end.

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

%% Obtain current Unix epoch seconds via CLOCK_REALTIME (Linux vDSO under --acr, clock_gettime / OS PAL elsewhere);
%% returns -1 on error so certificate and ticket validity checks fail closed.
% !caps: !io
% -spec x509_now_seconds() -> integer().
x509_now_seconds() ->
    sys_wall_seconds().

%% Whole seconds of slack for cross-process certificate issuance within the same clock tick.
% local
% -spec x509_clock_slack() -> integer().
x509_clock_slack() ->
    1.

%% Return t if now is a valid non-negative Unix timestamp and cert's validity period contains [now, now + slack]
%% (notAfter keeps the strict lower bound). Negative clock error sentinel (-1) fails closed even for notBefore == 0.
% -spec x509_time_valid(x509certificate(), integer()) -> boolean().
x509_time_valid(Cert, Now) ->
    ((Now >= 0) andalso
        (al_wrap((Now + x509_clock_slack())) >= x509certificate_not_before(Cert)) andalso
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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
    end.

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

