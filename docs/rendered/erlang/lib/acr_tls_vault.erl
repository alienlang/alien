% [Alien pure view (erlang) | 6 fns, 0 structs | 6 effectful]
-module(acr_tls_vault).
-export([acr_tls_ticket_vault_new/0, acr_tls_ticket_vault_from/1, acr_tls_server_cfg_vault/4, acr_tls_ticket_vault_take/1, acr_tls_ticket_vault_opts/2, acr_tls_scrub_ticket_bang/1]).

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

%% Alien semantics helpers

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

