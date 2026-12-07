% [Alien pure view (erlang) | 11 fns, 0 structs | 11 effectful]
-module(acr_tls_vault).
-export([acr_tls_ticket_vault_new/0, acr_tls_ticket_vault_from/1, acr_tls_server_cfg_vault/4, acr_tls_ticket_vault_take/1, acr_tls_ticket_vault_opts/2, acr_tls_scrub_ticket_bang/1, acr_tls_ephemeral_vault_new/0, acr_tls_connect_vault/5, acr_tls_secrets_vault/1, acr_tls_scrub_conn_bang/2]).

% module acr_tls_vault

%% Fresh 32-byte server ticket encryption key drawn from the OS CSPRNG into a SecretBuf.
% !caps: (!ffi !fs-ro)
% -spec acr_tls_ticket_vault_new() -> exp_crypto_secret:secretbuf().
acr_tls_ticket_vault_new() ->
    exp_crypto_secret:secret_random(32).

%% SecretBuf holding a copy of a caller-supplied ticket key or passphrase (the caller's str is not wiped).
% !caps: (!ffi !fs-ro)
% -spec acr_tls_ticket_vault_from(string()) -> exp_crypto_secret:secretbuf().
acr_tls_ticket_vault_from(Raw) ->
    case (al_len(Raw) =:= 0) of
        true -> error("acr_tls_vault: ticket key must be nonempty");
        false -> exp_crypto_secret:secret_from_bytes(Raw)
    end.

%% acr-tls-server-cfg-opts with 'ticket-key taken from the vault (session tickets enabled under that key).
% !caps: (!io !fs-ro !ffi)
% -spec acr_tls_server_cfg_vault(string(), string(), #{atom() => string()}, exp_crypto_secret:secretbuf()) -> tlsservercfg() | nil.
acr_tls_server_cfg_vault(CertDer, Key, Opts, Vault) ->
    acr_tls_server_cfg_opts(
        CertDer,
        Key,
        al_put(Opts, 'ticket-key', exp_crypto_secret:secret_to_bytes(Vault))
    ).

%% Move the connection's latest serialized resumption ticket into a SecretBuf; nil when none was received.
% !caps: (!ffi !fs-ro)
% -spec acr_tls_ticket_vault_take(tlsconnection()) -> exp_crypto_secret:secretbuf() | nil.
acr_tls_ticket_vault_take(Conn) ->
    T0 = acr_tls_take_ticket(Conn),
    case (al_len(T0) =:= 0) of
        true -> nil;
        false -> exp_crypto_secret:secret_from_bytes(T0)
    end.

%% Client connect options with 'session-ticket set from a vaulted ticket (for acr-tls-connect-opts).
% !caps: !ffi
% -spec acr_tls_ticket_vault_opts(#{atom() => string()}, exp_crypto_secret:secretbuf()) -> #{atom() => string()}.
acr_tls_ticket_vault_opts(Opts, Vault) ->
    al_put(Opts, 'session-ticket', exp_crypto_secret:secret_to_bytes(Vault)).

%% Wipe (DSE-immune ffi-zeroize!), audit and unmap a vaulted ticket key or ticket; returns t.
% !caps: !ffi
% -spec acr_tls_scrub_ticket_bang(exp_crypto_secret:secretbuf()) -> boolean().
acr_tls_scrub_ticket_bang(Vault) ->
    exp_crypto_secret:secret_free_bang(Vault).

%% Fresh single-use 32-byte ephemeral handshake seed from the OS CSPRNG in a best-effort mlock'ed SecretBuf.
% !caps: (!ffi !fs-ro)
% -spec acr_tls_ephemeral_vault_new() -> exp_crypto_secret:secretbuf().
acr_tls_ephemeral_vault_new() ->
    exp_crypto_secret:secret_lock_bang(exp_crypto_secret:secret_random(32)).

%% acr-tls-connect-opts with the ephemeral X25519 / ML-KEM-768 shares and hello random derived from the vaulted
%% 32-byte seed; the vault is retired (wiped, still mapped, rejected by live accessors) before the connect.
% !caps: (!io !fs-ro !ffi)
% -spec acr_tls_connect_vault(string(), integer(), string(), #{atom() => string()}, exp_crypto_secret:secretbuf()) -> tlsconnection() | nil.
acr_tls_connect_vault(Host, Port, Sni, Opts, Vault) ->
    Seed = exp_crypto_secret:secret_to_bytes(Vault),
    case (not (al_len(Seed) =:= 32)) of
        true -> error("acr_tls_vault: ephemeral seed vault must hold 32 bytes");
        false ->
            _R = exp_crypto_secret:secret_retire_bang(Vault),
            acr_tls_connect_opts(Host, Port, Sni, al_put(Opts, 'ephemeral-seed', Seed))
    end.

%% SecretBuf with the connection's client and server application traffic secrets and resumption secret
%% (c-secret || s-secret || res-secret, each Hash.length bytes) for key exporters; the handle is unchanged.
% !caps: (!ffi !fs-ro)
% -spec acr_tls_secrets_vault(tlsconnection()) -> exp_crypto_secret:secretbuf().
acr_tls_secrets_vault(Conn) ->
    exp_crypto_secret:secret_lock_bang(exp_crypto_secret:secret_from_bytes(acr_tls_session_secrets(Conn))).

%% Wipe, audit and unmap every vault in vs (live or retired), each exactly once.
% local
% !caps: !ffi
% -spec scrub_vaults(list(exp_crypto_secret:secretbuf())) -> boolean().
scrub_vaults(Vs) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> true;
        false -> case al_truthy(exp_crypto_secret:secret_retired_p(al_car(Vs))) of
            true -> _U = exp_crypto_secret:secret_unmap_bang(al_car(Vs)),
            scrub_vaults(al_cdr(Vs));
            false -> _F = exp_crypto_secret:secret_free_bang(al_car(Vs)),
            scrub_vaults(al_cdr(Vs))
        end
    end.

%% Handshake completion or close: scrub every vault in vs (ephemeral seeds, exported secrets, tickets), then
%% return the acr-tls-scrub copy of conn for the caller to rebind.
% !caps: !ffi
% -spec acr_tls_scrub_conn_bang(tlsconnection(), list(exp_crypto_secret:secretbuf())) -> tlsconnection().
acr_tls_scrub_conn_bang(Conn, Vs) ->
    _V = scrub_vaults(Vs),
    acr_tls_scrub(Conn).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

