% [Alien pure view (erlang) | 28 fns, 3 structs | 0 effectful]
-module(acr_tls_psk).
-export([tls_psk_max_lifetime/0, tls_psk_ticket_key_32/1, tls_psk_len/1, tls_psk_derive_hs_secrets/4, tls_psk_resumption_master/2, tls_psk_from_nonce/2, tls_psk_binder_key/1, tls_psk_compute_binder/2, tls_psk_seal_server_ticket/3, tls_psk_open_server_ticket/3, tls_psk_build_nst/4, tls_psk_parse_nst/6, tls_psk_encode_client_ticket/1, tls_psk_client_fresh_p/2, tls_psk_decode_client_ticket/2, tls_psk_kex_modes_ext/0, tls_psk_append_ch_ext/4, tls_psk_check_last_ext/1, tls_psk_parse_ch_ext/2, tls_psk_select_identity/8]).

%% Client-side stored resumption ticket parsed from NewSessionTicket + handshake state.
-record(tlsclientticket, {cipher, received_at, lifetime, age_add, psk, alpn, ticket, peer_cert}).

%% Decrypted and authenticated server-side ticket payload.
-record(tlsserverticket, {cipher, issued_at, lifetime, age_add, psk, alpn, peer_cert}).

%% Parsed ClientHello pre_shared_key extension: identities (list of (identity . obfuscated-age)),
%% binders (list of binder strings), and truncated ClientHello byte length for binder HMAC.
-record(tlschpsk, {identities, binders, trunc_len}).

% module acr_tls_psk

%% RFC 8446 §4.6.1 maximum ticket_lifetime: 7 days (604800 seconds).
% -spec tls_psk_max_lifetime() -> integer().
tls_psk_max_lifetime() ->
    604800.

make_tlsclientticket(Cipher, ReceivedAt, Lifetime, AgeAdd, Psk, Alpn, Ticket, PeerCert) -> #tlsclientticket{cipher = Cipher, received_at = ReceivedAt, lifetime = Lifetime, age_add = AgeAdd, psk = Psk, alpn = Alpn, ticket = Ticket, peer_cert = PeerCert}.
tlsclientticket_p(X) -> is_record(X, tlsclientticket).
tlsclientticket_cipher(#tlsclientticket{cipher = Val}) -> Val.
tlsclientticket_with_cipher(Rec, Val) -> Rec#tlsclientticket{cipher = Val}.
tlsclientticket_received_at(#tlsclientticket{received_at = Val}) -> Val.
tlsclientticket_with_received_at(Rec, Val) -> Rec#tlsclientticket{received_at = Val}.
tlsclientticket_lifetime(#tlsclientticket{lifetime = Val}) -> Val.
tlsclientticket_with_lifetime(Rec, Val) -> Rec#tlsclientticket{lifetime = Val}.
tlsclientticket_age_add(#tlsclientticket{age_add = Val}) -> Val.
tlsclientticket_with_age_add(Rec, Val) -> Rec#tlsclientticket{age_add = Val}.
tlsclientticket_psk(#tlsclientticket{psk = Val}) -> Val.
tlsclientticket_with_psk(Rec, Val) -> Rec#tlsclientticket{psk = Val}.
tlsclientticket_alpn(#tlsclientticket{alpn = Val}) -> Val.
tlsclientticket_with_alpn(Rec, Val) -> Rec#tlsclientticket{alpn = Val}.
tlsclientticket_ticket(#tlsclientticket{ticket = Val}) -> Val.
tlsclientticket_with_ticket(Rec, Val) -> Rec#tlsclientticket{ticket = Val}.
tlsclientticket_peer_cert(#tlsclientticket{peer_cert = Val}) -> Val.
tlsclientticket_with_peer_cert(Rec, Val) -> Rec#tlsclientticket{peer_cert = Val}.

make_tlsserverticket(Cipher, IssuedAt, Lifetime, AgeAdd, Psk, Alpn, PeerCert) -> #tlsserverticket{cipher = Cipher, issued_at = IssuedAt, lifetime = Lifetime, age_add = AgeAdd, psk = Psk, alpn = Alpn, peer_cert = PeerCert}.
tlsserverticket_p(X) -> is_record(X, tlsserverticket).
tlsserverticket_cipher(#tlsserverticket{cipher = Val}) -> Val.
tlsserverticket_with_cipher(Rec, Val) -> Rec#tlsserverticket{cipher = Val}.
tlsserverticket_issued_at(#tlsserverticket{issued_at = Val}) -> Val.
tlsserverticket_with_issued_at(Rec, Val) -> Rec#tlsserverticket{issued_at = Val}.
tlsserverticket_lifetime(#tlsserverticket{lifetime = Val}) -> Val.
tlsserverticket_with_lifetime(Rec, Val) -> Rec#tlsserverticket{lifetime = Val}.
tlsserverticket_age_add(#tlsserverticket{age_add = Val}) -> Val.
tlsserverticket_with_age_add(Rec, Val) -> Rec#tlsserverticket{age_add = Val}.
tlsserverticket_psk(#tlsserverticket{psk = Val}) -> Val.
tlsserverticket_with_psk(Rec, Val) -> Rec#tlsserverticket{psk = Val}.
tlsserverticket_alpn(#tlsserverticket{alpn = Val}) -> Val.
tlsserverticket_with_alpn(Rec, Val) -> Rec#tlsserverticket{alpn = Val}.
tlsserverticket_peer_cert(#tlsserverticket{peer_cert = Val}) -> Val.
tlsserverticket_with_peer_cert(Rec, Val) -> Rec#tlsserverticket{peer_cert = Val}.

make_tlschpsk(Identities, Binders, TruncLen) -> #tlschpsk{identities = Identities, binders = Binders, trunc_len = TruncLen}.
tlschpsk_p(X) -> is_record(X, tlschpsk).
tlschpsk_identities(#tlschpsk{identities = Val}) -> Val.
tlschpsk_with_identities(Rec, Val) -> Rec#tlschpsk{identities = Val}.
tlschpsk_binders(#tlschpsk{binders = Val}) -> Val.
tlschpsk_with_binders(Rec, Val) -> Rec#tlschpsk{binders = Val}.
tlschpsk_trunc_len(#tlschpsk{trunc_len = Val}) -> Val.
tlschpsk_with_trunc_len(Rec, Val) -> Rec#tlschpsk{trunc_len = Val}.

%% Encode an unsigned 64-bit non-negative integer as 8 big-endian bytes.
% local
% -spec u64_be(integer()) -> string().
u64_be(V) ->
    (bytes_u32_be((V bsr 32)) ++ bytes_u32_be((V band 4294967295))).

%% Decode 8 big-endian bytes at offset off as a fixnum (valid for epoch timestamps).
% local
% -spec u64_be_at(string(), integer()) -> integer().
u64_be_at(S, Off) ->
    (al_wrap((bytes_u32be_at(S, Off) bsl 32)) bor bytes_u32be_at(S, al_wrap((Off + 4)))).

%% Derive a 32-byte server ticket encryption key from a raw 32-byte key or arbitrary passphrase.
% -spec tls_psk_ticket_key_32(string()) -> string().
tls_psk_ticket_key_32(Raw) ->
    case (al_len(Raw) =:= 32) of
        true -> Raw;
        false -> sha256(("alien-tls13-ticket-key:" ++ Raw))
    end.

%% Resumption PSK length (the suite's Hash.length): 48 for TLS_AES_256_GCM_SHA384, else 32.
% -spec tls_psk_len(integer()) -> integer().
tls_psk_len(Cipher) ->
    tls_cipher_hash_len(Cipher).

%% Hash length of a secret: 48 for a SHA-384 secret, 32 for any other.
% local
% -spec secret_hl(string()) -> integer().
secret_hl(Secret) ->
    case (al_len(Secret) =:= 48) of
        true -> 48;
        false -> 32
    end.

%% Derive cipher's TLS 1.3 handshake secrets and record keys from a Hash.length PSK ("" for a full handshake,
%% which uses the all-zero PSK) and the (EC)DHE shared secret (psk_dhe_ke forward secrecy).
% -spec tls_psk_derive_hs_secrets(string(), string(), string(), integer()) -> #{atom() => string()}.
tls_psk_derive_hs_secrets(Psk, Shared, ChShHash, Cipher) ->
    Hl = tls_cipher_hash_len(Cipher),
    Early = hkdf_extract_h(
        Hl,
        zero_bytes(Hl),
        case (Psk =:= "") of
            true -> zero_bytes(Hl);
            false -> Psk
        end
    ),
    Derived = derive_secret_h(Hl, Early, "derived", ""),
    Hs = hkdf_extract_h(Hl, Derived, Shared),
    CHs = hkdf_expand_label_h(Hl, Hs, "c hs traffic", ChShHash, Hl),
    SHs = hkdf_expand_label_h(Hl, Hs, "s hs traffic", ChShHash, Hl),
    #{'hs-secret' => Hs, 'c-hs' => CHs, 's-hs' => SHs, 'c-key' => tls_traffic_key(Cipher, CHs), 'c-iv' => tls_traffic_iv(Cipher, CHs), 's-key' => tls_traffic_key(Cipher, SHs), 's-iv' => tls_traffic_iv(Cipher, SHs)}.

%% Derive resumption_master_secret from handshake_secret and transcript hash through client Finished.
% -spec tls_psk_resumption_master(string(), string()) -> string().
tls_psk_resumption_master(HsSecret, FullTh) ->
    Hl = secret_hl(HsSecret),
    Derived = derive_secret_h(Hl, HsSecret, "derived", ""),
    Master = hkdf_extract_h(Hl, Derived, zero_bytes(Hl)),
    hkdf_expand_label_h(Hl, Master, "res master", FullTh, Hl).

%% Derive per-ticket resumption PSK: HKDF-Expand-Label(resumption_master_secret, "resumption", nonce, Hash.length).
% -spec tls_psk_from_nonce(string(), string()) -> string().
tls_psk_from_nonce(ResMaster, Nonce) ->
    Hl = secret_hl(ResMaster),
    hkdf_expand_label_h(Hl, ResMaster, "resumption", Nonce, Hl).

%% Derive the resumption PSK binder finished_key from a 32- or 48-byte PSK (RFC 8446 §4.2.11.2).
% -spec tls_psk_binder_key(string()) -> string().
tls_psk_binder_key(Psk) ->
    Hl = secret_hl(Psk),
    Early = hkdf_extract_h(Hl, zero_bytes(Hl), Psk),
    Bkey = derive_secret_h(Hl, Early, "res binder", ""),
    hkdf_expand_label_h(Hl, Bkey, "finished", "", Hl).

%% Compute the Hash.length PSK binder HMAC over the truncated ClientHello transcript hash.
% -spec tls_psk_compute_binder(string(), string()) -> string().
tls_psk_compute_binder(Psk, TruncTh) ->
    tls_hmac(secret_hl(Psk), tls_psk_binder_key(Psk), TruncTh).

%% Seal a server ticket blob with ChaCha20-Poly1305 under ticket-key and a 12-byte random nonce.
% -spec tls_psk_seal_server_ticket(string(), string(), tlsserverticket()) -> string().
tls_psk_seal_server_ticket(TicketKey, Nonce12, Tkt) ->
    Alpn = tlsserverticket_alpn(Tkt),
    Peer = tlsserverticket_peer_cert(Tkt),
    Pt = ("ATK1" ++ bytes_u16_be(tlsserverticket_cipher(Tkt)) ++ u64_be(tlsserverticket_issued_at(Tkt)) ++ bytes_u32_be(tlsserverticket_lifetime(Tkt)) ++ bytes_u32_be(tlsserverticket_age_add(Tkt)) ++ tlsserverticket_psk(Tkt) ++ bytes_u16_be(al_len(Alpn)) ++ Alpn ++ bytes_u32_be(al_len(Peer)) ++ Peer),
    (Nonce12 ++ bytes_chacha20_poly1305_seal(TicketKey, Nonce12, "alien-tls13-ticket-v1", Pt)).

%% Unseal and validate a server ticket blob; returns nil on tamper, wrong key, bad format, or expiry.
% -spec tls_psk_open_server_ticket(string(), string(), integer()) -> tlsserverticket() | nil.
tls_psk_open_server_ticket(TicketKey, Blob, NowSec) ->
    case (al_len(Blob) < 88) of
        true -> nil;
        false ->
            Nonce = al_sub(Blob, 0, 12),
            Ct = al_sub(Blob, 12, al_len(Blob)),
            Pt = bytes_chacha20_poly1305_open(TicketKey, Nonce, "alien-tls13-ticket-v1", Ct),
            Pl = case ((Pt =:= nil orelse Pt =:= []) orelse (al_len(Pt) < 6)) of
                true -> 32;
                false -> tls_psk_len(u16_be_at(Pt, 4))
            end,
            case ((Pt =:= nil orelse Pt =:= []) orelse
                (al_len(Pt) < al_wrap((28 + Pl))) orelse
                (not (al_sub(Pt, 0, 4) =:= "ATK1"))) of
                true -> nil;
                false ->
                    Cipher = u16_be_at(Pt, 4),
                    Issued = u64_be_at(Pt, 6),
                    Life = bytes_u32be_at(Pt, 14),
                    AgeAdd = bytes_u32be_at(Pt, 18),
                    Psk = al_sub(Pt, 22, al_wrap((22 + Pl))),
                    Alen = u16_be_at(Pt, al_wrap((22 + Pl))),
                    POff = al_wrap((al_wrap((24 + Pl)) + Alen)),
                    case ((Life > tls_psk_max_lifetime()) orelse
                        (Life =< 0) orelse
                        (Issued < 0) orelse
                        (NowSec < Issued) orelse
                        (al_wrap((NowSec - Issued)) >= Life) orelse
                        (al_wrap((POff + 4)) > al_len(Pt))) of
                        true -> nil;
                        false ->
                            Alpn = al_sub(Pt, al_wrap((24 + Pl)), POff),
                            Plen = bytes_u32be_at(Pt, POff),
                            PEnd = al_wrap((al_wrap((POff + 4)) + Plen)),
                            case (not (PEnd =:= al_len(Pt))) of
                                true -> nil;
                                false -> make_tlsserverticket(Cipher, Issued, Life, AgeAdd, Psk, Alpn, al_sub(Pt, al_wrap((POff + 4)), PEnd))
                            end
                    end
            end
    end.

%% Build a RFC 8446 §4.6.1 NewSessionTicket handshake message (type 4).
% -spec tls_psk_build_nst(integer(), integer(), string(), string()) -> string().
tls_psk_build_nst(Lifetime, AgeAdd, Nonce, Ticket) ->
    Life = case (Lifetime > tls_psk_max_lifetime()) of
        true -> tls_psk_max_lifetime();
        false -> Lifetime
    end,
    Body = (bytes_u32_be(Life) ++ bytes_u32_be(AgeAdd) ++ bytes_byte(al_len(Nonce)) ++ Nonce ++ bytes_u16_be(al_len(Ticket)) ++ Ticket ++ bytes_u16_be(0)),
    (bytes_byte(4) ++ bytes_u24_be(al_len(Body)) ++ Body).

%% Parse a validated NewSessionTicket handshake message (type 4) into a TLSClientTicket.
%% Rejects lifetime == 0 or lifetime > 604800 (7 days, RFC 8446 §4.6.1).
% -spec tls_psk_parse_nst(string(), string(), integer(), string(), string(), integer()) -> tlsclientticket() | nil.
tls_psk_parse_nst(Msg, ResMaster, Cipher, Alpn, PeerCert, NowSec) ->
    N = al_len(Msg),
    case ((N < 17) orelse
        (not (al_at(Msg, 0) =:= 4)) orelse
        (not (al_len(ResMaster) =:= tls_psk_len(Cipher)))) of
        true -> nil;
        false ->
            Life = bytes_u32be_at(Msg, 4),
            AgeAdd = bytes_u32be_at(Msg, 8),
            Nlen = al_at(Msg, 12),
            TOff = al_wrap((13 + Nlen)),
            case ((Life =< 0) orelse (Life > tls_psk_max_lifetime()) orelse (al_wrap((TOff + 2)) > N)) of
                true -> nil;
                false ->
                    Nonce = al_sub(Msg, 13, TOff),
                    Tlen = u16_be_at(Msg, TOff),
                    EOff = al_wrap((al_wrap((TOff + 2)) + Tlen)),
                    case ((Tlen =:= 0) orelse (al_wrap((EOff + 2)) > N)) of
                        true -> nil;
                        false ->
                            Psk = tls_psk_from_nonce(ResMaster, Nonce),
                            Tkt = al_sub(Msg, al_wrap((TOff + 2)), EOff),
                            make_tlsclientticket(Cipher, NowSec, Life, AgeAdd, Psk, Alpn, Tkt, PeerCert)
                    end
            end
    end.

%% Serialize a TLSClientTicket to an opaque binary string for caller storage.
% -spec tls_psk_encode_client_ticket(tlsclientticket()) -> string().
tls_psk_encode_client_ticket(Tkt) ->
    Alpn = tlsclientticket_alpn(Tkt),
    Blob = tlsclientticket_ticket(Tkt),
    Peer = tlsclientticket_peer_cert(Tkt),
    ("ACT1" ++ bytes_u16_be(tlsclientticket_cipher(Tkt)) ++ u64_be(tlsclientticket_received_at(Tkt)) ++ bytes_u32_be(tlsclientticket_lifetime(Tkt)) ++ bytes_u32_be(tlsclientticket_age_add(Tkt)) ++ tlsclientticket_psk(Tkt) ++ bytes_u16_be(al_len(Alpn)) ++ Alpn ++ bytes_u16_be(al_len(Blob)) ++ Blob ++ bytes_u32_be(al_len(Peer)) ++ Peer).

%% Keep cached tickets usable only inside their original wall-clock lifetime.
% -spec tls_psk_client_fresh_p(tlsclientticket(), integer()) -> boolean().
tls_psk_client_fresh_p(Tkt, NowSec) ->
    Received = tlsclientticket_received_at(Tkt),
    ((Received >= 0) andalso
        (NowSec >= Received) andalso
        (al_wrap((NowSec - Received)) < tlsclientticket_lifetime(Tkt))).

%% Deserialize a TLSClientTicket from a binary string; returns nil if malformed or expired.
% -spec tls_psk_decode_client_ticket(string(), integer()) -> tlsclientticket() | nil.
tls_psk_decode_client_ticket(S, NowSec) ->
    case ((al_len(S) < 62) orelse
        (not (al_sub(S, 0, 4) =:= "ACT1")) orelse
        (al_len(S) < al_wrap((30 + tls_psk_len(u16_be_at(S, 4)))))) of
        true -> nil;
        false ->
            Cipher = u16_be_at(S, 4),
            Pl = tls_psk_len(Cipher),
            RecvAt = u64_be_at(S, 6),
            Life = bytes_u32be_at(S, 14),
            AgeAdd = bytes_u32be_at(S, 18),
            Psk = al_sub(S, 22, al_wrap((22 + Pl))),
            Alen = u16_be_at(S, al_wrap((22 + Pl))),
            BOff = al_wrap((al_wrap((24 + Pl)) + Alen)),
            case ((Life =< 0) orelse
                (Life > tls_psk_max_lifetime()) orelse
                (RecvAt < 0) orelse
                (NowSec < RecvAt) orelse
                (al_wrap((NowSec - RecvAt)) >= Life) orelse
                (al_wrap((BOff + 2)) > al_len(S))) of
                true -> nil;
                false ->
                    Alpn = al_sub(S, al_wrap((24 + Pl)), BOff),
                    Blen = u16_be_at(S, BOff),
                    POff = al_wrap((al_wrap((BOff + 2)) + Blen)),
                    case ((Blen =:= 0) orelse (al_wrap((POff + 4)) > al_len(S))) of
                        true -> nil;
                        false ->
                            Blob = al_sub(S, al_wrap((BOff + 2)), POff),
                            Plen = bytes_u32be_at(S, POff),
                            PEnd = al_wrap((al_wrap((POff + 4)) + Plen)),
                            case (not (PEnd =:= al_len(S))) of
                                true -> nil;
                                false ->
                                    make_tlsclientticket(
                                        Cipher,
                                        RecvAt,
                                        Life,
                                        AgeAdd,
                                        Psk,
                                        Alpn,
                                        Blob,
                                        al_sub(S, al_wrap((POff + 4)), PEnd)
                                    )
                            end
                    end
            end
    end.

%% Build psk_key_exchange_modes extension (45) offering only psk_dhe_ke (1).
% -spec tls_psk_kex_modes_ext() -> string().
tls_psk_kex_modes_ext() ->
    (bytes_u16_be(45) ++ bytes_u16_be(2) ++ bytes_byte(1) ++ bytes_byte(1)).

%% Append psk_key_exchange_modes (45) + pre_shared_key (41, LAST extension!) to an existing ClientHello
%% message and fill the exact binder HMAC over the truncated transcript (prefix || truncated ClientHello),
%% hashed with the ticket suite's hash (binder length bl = Hash.length).
% -spec tls_psk_append_ch_ext(string(), tlsclientticket(), integer(), string()) -> string().
tls_psk_append_ch_ext(ChBase, Tkt, NowSec, TranscriptPfx) ->
    Bl = tls_psk_len(tlsclientticket_cipher(Tkt)),
    AgeS = al_wrap((NowSec - tlsclientticket_received_at(Tkt))),
    AgeMs = case (AgeS < 0) of
        true -> 0;
        false -> al_wrap((AgeS * 1000))
    end,
    ObfAge = (al_wrap((AgeMs + tlsclientticket_age_add(Tkt))) band 4294967295),
    Ident = tlsclientticket_ticket(Tkt),
    IdEntry = (bytes_u16_be(al_len(Ident)) ++ Ident ++ bytes_u32_be(ObfAge)),
    PskExtLen = al_wrap((al_wrap((2 + al_len(IdEntry))) + al_wrap((3 + Bl)))),
    PskPrefix = (tls_psk_kex_modes_ext() ++ bytes_u16_be(41) ++ bytes_u16_be(PskExtLen) ++ bytes_u16_be(al_len(IdEntry)) ++ IdEntry),
    AddTotal = al_wrap((al_len(PskPrefix) + al_wrap((3 + Bl)))),
    SidLen = al_at(ChBase, 38),
    CsOff = al_wrap((39 + SidLen)),
    CsLen = u16_be_at(ChBase, CsOff),
    CompOff = al_wrap((al_wrap((CsOff + 2)) + CsLen)),
    CompLen = al_at(ChBase, CompOff),
    ExtLenOff = al_wrap((al_wrap((CompOff + 1)) + CompLen)),
    OldExtLen = u16_be_at(ChBase, ExtLenOff),
    NewExtLen = al_wrap((OldExtLen + AddTotal)),
    OldBodyLen = u24_be_at(ChBase, 1),
    NewBodyLen = al_wrap((OldBodyLen + AddTotal)),
    case (NewExtLen > 65535) of
        true -> ChBase;
        false ->
            TruncCh = (bytes_byte(1) ++ bytes_u24_be(NewBodyLen) ++ al_sub(ChBase, 4, ExtLenOff) ++ bytes_u16_be(NewExtLen) ++ al_sub(ChBase, al_wrap((ExtLenOff + 2)), al_len(ChBase)) ++ PskPrefix),
            Binder = tls_psk_compute_binder(tlsclientticket_psk(Tkt), tls_hash(Bl, (TranscriptPfx ++ TruncCh))),
            (TruncCh ++ bytes_u16_be(al_wrap((1 + Bl))) ++ bytes_byte(Bl) ++ Binder)
    end.

%% Walk ClientHello extensions to verify extension 41 (if present) is strictly the LAST extension.
% local
% -spec tls_psk_last_ext_loop(string(), integer(), integer(), boolean()) -> boolean().
tls_psk_last_ext_loop(Ch, Off, End, SeenPsk) ->
    case (Off =:= End) of
        true -> true;
        false -> case al_truthy(SeenPsk) of
            true -> nil;
            false -> case (al_wrap((Off + 4)) > End) of
                true -> nil;
                false -> Etype = u16_be_at(Ch, Off),
                Elen = u16_be_at(Ch, al_wrap((Off + 2))),
                Nxt = al_wrap((al_wrap((Off + 4)) + Elen)),
                case (Nxt > End) of
                    true -> nil;
                    false -> tls_psk_last_ext_loop(Ch, Nxt, End, (Etype =:= 41))
                end
            end
        end
    end.

%% Return true iff ClientHello extensions are well-formed and pre_shared_key (41), if present, is last.
% -spec tls_psk_check_last_ext(string()) -> boolean().
tls_psk_check_last_ext(Ch) ->
    case (al_len(Ch) < 44) of
        true -> nil;
        false ->
            SidLen = al_at(Ch, 38),
            CsOff = al_wrap((39 + SidLen)),
            case (al_wrap((CsOff + 2)) > al_len(Ch)) of
                true -> nil;
                false ->
                    CsLen = u16_be_at(Ch, CsOff),
                    CompOff = al_wrap((al_wrap((CsOff + 2)) + CsLen)),
                    case (al_wrap((CompOff + 1)) > al_len(Ch)) of
                        true -> nil;
                        false ->
                            ExtOff = al_wrap((al_wrap((CompOff + 1)) + al_at(Ch, CompOff))),
                            case (al_wrap((ExtOff + 2)) > al_len(Ch)) of
                                true -> nil;
                                false ->
                                    ExtEnd = al_wrap((al_wrap((ExtOff + 2)) + u16_be_at(Ch, ExtOff))),
                                    case (not (ExtEnd =:= al_len(Ch))) of
                                        true -> nil;
                                        false -> tls_psk_last_ext_loop(Ch, al_wrap((ExtOff + 2)), ExtEnd, nil)
                                    end
                            end
                    end
            end
    end.

%% Parse PskIdentity list inside pre_shared_key extension body.
% local
% -spec tls_psk_parse_ids(string(), integer(), integer(), list({string(), integer()})) -> list({string(), integer()}) | nil.
tls_psk_parse_ids(Body, Off, End, Acc) ->
    case (Off =:= End) of
        true -> lists:reverse(Acc);
        false -> case (al_wrap((Off + 6)) > End) of
            true -> nil;
            false -> Ilen = u16_be_at(Body, Off),
            AOff = al_wrap((al_wrap((Off + 2)) + Ilen)),
            Nxt = al_wrap((AOff + 4)),
            case ((Ilen =:= 0) orelse (Nxt > End)) of
                true -> nil;
                false ->
                    tls_psk_parse_ids(
                        Body,
                        Nxt,
                        End,
                        al_cons(al_cons(al_sub(Body, al_wrap((Off + 2)), AOff), bytes_u32be_at(Body, AOff)), Acc)
                    )
            end
        end
    end.

%% Parse PskBinderEntry list inside pre_shared_key extension body.
% local
% -spec tls_psk_parse_binders(string(), integer(), integer(), list(string())) -> list(string()) | nil.
tls_psk_parse_binders(Body, Off, End, Acc) ->
    case (Off =:= End) of
        true -> lists:reverse(Acc);
        false -> case (Off >= End) of
            true -> nil;
            false -> Blen = al_at(Body, Off),
            Nxt = al_wrap((al_wrap((Off + 1)) + Blen)),
            case ((Blen < 32) orelse (Nxt > End)) of
                true -> nil;
                false -> tls_psk_parse_binders(Body, Nxt, End, al_cons(al_sub(Body, al_wrap((Off + 1)), Nxt), Acc))
            end
        end
    end.

%% Parse ClientHello pre_shared_key extension body (verified to be the last extension in ch).
% -spec tls_psk_parse_ch_ext(string(), string()) -> tlschpsk() | nil.
tls_psk_parse_ch_ext(Ch, Body) ->
    N = al_len(Body),
    case (N < 6) of
        true -> nil;
        false ->
            IdsLen = u16_be_at(Body, 0),
            BOff = al_wrap((2 + IdsLen)),
            case (al_wrap((BOff + 2)) > N) of
                true -> nil;
                false ->
                    BLen = u16_be_at(Body, BOff),
                    BEnd = al_wrap((al_wrap((BOff + 2)) + BLen)),
                    case (not (BEnd =:= N)) of
                        true -> nil;
                        false ->
                            Ids = tls_psk_parse_ids(Body, 2, BOff, nil),
                            Binders = tls_psk_parse_binders(Body, al_wrap((BOff + 2)), BEnd, nil),
                            case ((Ids =:= nil orelse Ids =:= []) orelse
                                (Binders =:= nil orelse Binders =:= []) orelse
                                (not (al_len(Ids) =:= al_len(Binders)))) of
                                true -> nil;
                                false -> make_tlschpsk(Ids, Binders, al_wrap((al_len(Ch) - al_wrap((2 + BLen)))))
                            end
                    end
            end
    end.

%% Unmask the uint32 wire age and compare with elapsed server time. Allow 10 seconds
%% for ticket delivery, client/server clock granularity, and handshake transit.
% local
% -spec tls_psk_age_ok(tlsserverticket(), integer(), integer()) -> boolean().
tls_psk_age_ok(Tkt, WireAge, NowSec) ->
    AgeMs = (al_wrap((WireAge - tlsserverticket_age_add(Tkt))) band 4294967295),
    ElapsedMs = al_wrap((al_wrap((NowSec - tlsserverticket_issued_at(Tkt))) * 1000)),
    Delta = al_wrap((AgeMs - ElapsedMs)),
    ((Delta >= -10000) andalso (Delta =< 10000)).

%% Walk offered PSK identities/binders to select the first valid, unexpired, suite/ALPN-matching ticket and
%% verify its binder in constant time. Returns (cons index TLSServerTicket), (cons -1 ticket) when the selected
%% ticket's binder fails (RFC 8446 4.2.11: the server MUST abort), or nil when no ticket is usable.
% local
% -spec tls_psk_select_loop(list({string(), integer()}), list(string()), integer(), string(), string(), integer(), string(), boolean(), integer()) -> {integer(), tlsserverticket()} | nil.
tls_psk_select_loop(Ids, Binders, Idx, TicketKey, TruncTh, Cipher, Alpn, RequireClient, NowSec) ->
    case ((Ids =:= nil orelse Ids =:= []) orelse (Binders =:= nil orelse Binders =:= [])) of
        true -> nil;
        false ->
            Blob = al_car(al_car(Ids)),
            Binder = al_car(Binders),
            Tkt = tls_psk_open_server_ticket(TicketKey, Blob, NowSec),
            case ((not (Tkt =:= nil orelse Tkt =:= [])) andalso
                al_truthy(tls_psk_age_ok(Tkt, al_cdr(al_car(Ids)), NowSec)) andalso
                (tlsserverticket_cipher(Tkt) =:= Cipher) andalso
                (tlsserverticket_alpn(Tkt) =:= Alpn) andalso
                ((not al_truthy(RequireClient)) orelse (not (tlsserverticket_peer_cert(Tkt) =:= "")))) of
                true ->
                    case al_truthy(bytes_ct_eq(Binder, tls_psk_compute_binder(tlsserverticket_psk(Tkt), TruncTh))) of
                        true -> al_cons(Idx, Tkt);
                        false -> al_cons(-1, Tkt)
                    end;
                false ->
                    tls_psk_select_loop(
                        al_cdr(Ids),
                        al_cdr(Binders),
                        al_wrap((Idx + 1)),
                        TicketKey,
                        TruncTh,
                        Cipher,
                        Alpn,
                        RequireClient,
                        NowSec
                    )
            end
    end.

%% Select a matching PSK identity from ClientHello pre_shared_key extension; nil falls back to full handshake
%% and a negative index means the selected ticket's binder failed (abort the handshake).
% -spec tls_psk_select_identity(tlschpsk(), string(), string(), string(), integer(), string(), boolean(), integer()) -> {integer(), tlsserverticket()} | nil.
tls_psk_select_identity(ChPsk, Ch, TranscriptPfx, TicketKey, Cipher, Alpn, RequireClient, NowSec) ->
    TruncTh = tls_th(Cipher, (TranscriptPfx ++ al_sub(Ch, 0, tlschpsk_trunc_len(ChPsk)))),
    tls_psk_select_loop(
        tlschpsk_identities(ChPsk),
        tlschpsk_binders(ChPsk),
        0,
        TicketKey,
        TruncTh,
        Cipher,
        Alpn,
        RequireClient,
        NowSec
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

