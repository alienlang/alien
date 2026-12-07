% [Alien pure view (erlang) | 6 fns, 0 structs | 5 effectful]
-module(acr_quic_pqc).
-export([quic_mldsa_server_config/3, quic_new_mldsa_server_config/2, quic_secret_vault/1, quic_ku_vault_next_bang/1, quic_vault_packet_keys/2, quic_vault_scrub_all_bang/1]).

% module acr_quic_pqc

%% Server QuicConfig for a FIPS 204 ML-DSA-level (44, 65, 87) identity from the 32-byte seed xi, with the
%% quic-server-config defaults (30 s idle, 1 MiB / 256 KiB windows, 100 streams); nil for a bad level or seed.
%% Its quicconfig-pub is the ML-DSA public key clients pin.
% -spec quic_mldsa_server_config(integer(), string(), string()) -> acr_quic:quicconfig() | nil.
quic_mldsa_server_config(Level, Xi, Alpn) ->
    C = case (al_len(Xi) =:= 32) of
        true -> acr_quic_crypto:quic_mldsa_cert(Level, Xi);
        false -> nil
    end,
    case (C =:= nil orelse C =:= []) of
        true -> nil;
        false ->
            acr_quic:make_quicconfig(
                acr_quic_crypto:quic_mldsa_id_blob(Level, Xi, al_car(C)),
                al_cdr(C),
                Alpn,
                0,
                30000,
                1048576,
                262144,
                100
            )
    end.

%% quic-mldsa-server-config with a fresh seed from the OS CSPRNG.
% !caps: !fs-ro
% -spec quic_new_mldsa_server_config(integer(), string()) -> acr_quic:quicconfig() | nil.
quic_new_mldsa_server_config(Level, Alpn) ->
    quic_mldsa_server_config(Level, exp_crypto_secret:csprng_bytes(32), Alpn).

%% Best-effort mlock'ed SecretBuf holding a copy of a 32-byte (SHA-256) or 48-byte (SHA-384) 1-RTT traffic secret;
%% the caller's str is not wiped.
% !caps: (!ffi !fs-ro)
% -spec quic_secret_vault(string()) -> exp_crypto_secret:secretbuf().
quic_secret_vault(Secret) ->
    case al_truthy(acr_quic_crypto:quic_secret_len_ok(Secret)) of
        true -> exp_crypto_secret:secret_lock_bang(exp_crypto_secret:secret_from_bytes(Secret));
        false -> error("acr_quic_pqc: 1-RTT traffic secret must be 32 or 48 bytes")
    end.

%% RFC 9001 Section 6.1 key update of a vaulted secret: the next-phase secret (same length and hash) in a new
%% vault, after the previous phase is wiped, audited and unmapped; only the returned handle stays valid.
% !caps: (!ffi !fs-ro)
% -spec quic_ku_vault_next_bang(exp_crypto_secret:secretbuf()) -> exp_crypto_secret:secretbuf().
quic_ku_vault_next_bang(V) ->
    Nx = quic_secret_vault(exp_crypto_secret:secret_with_bytes(V, fun(B) -> acr_quic_crypto:quic_ku_secret(B) end)),
    _F = exp_crypto_secret:secret_free_bang(V),
    Nx.

%% RFC 9001 Section 5.1 packet protection material (key iv hp) of a vaulted secret for cipher.
% !caps: !ffi
% -spec quic_vault_packet_keys(integer(), exp_crypto_secret:secretbuf()) -> list(string()).
quic_vault_packet_keys(Cipher, V) ->
    exp_crypto_secret:secret_with_bytes(V, fun(B) -> acr_quic_crypto:quic_packet_keys(Cipher, B) end).

%% Connection teardown: wipe, audit and unmap every vaulted secret; returns t.
% !caps: !ffi
% -spec quic_vault_scrub_all_bang(list(exp_crypto_secret:secretbuf())) -> boolean().
quic_vault_scrub_all_bang(Vs) ->
    exp_crypto_secret:secret_free_all_bang(Vs).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

