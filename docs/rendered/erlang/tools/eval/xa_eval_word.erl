% [Alien pure view (erlang) | 2 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xae_word_reg_builtins/1, xae_dispatch_word/3, al_toplevel/0]).

%% Registers the word builtins in the global binding map built by xae-make-env-ex.
% -spec xae_word_reg_builtins(xae_sym_map()) -> xae_sym_map().
xae_word_reg_builtins(M) ->
    xae_reg_builtins(
        M,
        [
            'bytes-u16-at',
            'bytes-u56-at',
            'bytes-u16be-at',
            'bytes-u32be-at',
            fxmulhi,
            'strbuf-push-u16!',
            'strbuf-push-u32!',
            'strbuf-push-u56!',
            'strbuf-push-u64!'
        ]
    ).

%% Last pure dispatch stage: the word builtins, else the unknown-builtin error.
xae_dispatch_word(Bname, ArgVals, Genv) ->
    case Bname of
        'bytes-u16-at' -> xae_b_bytes_u16_at(ArgVals, Genv);
        'bytes-u56-at' -> xae_b_bytes_u56_at(ArgVals, Genv);
        'bytes-u16be-at' -> xae_b_bytes_u16be_at(ArgVals, Genv);
        'bytes-u32be-at' -> xae_b_bytes_u32be_at(ArgVals, Genv);
        fxmulhi -> xae_b_fxmulhi(ArgVals, Genv);
        'strbuf-push-u16!' -> xae_b_strbuf_push_u16(ArgVals, Genv);
        'strbuf-push-u32!' -> xae_b_strbuf_push_u32(ArgVals, Genv);
        'strbuf-push-u56!' -> xae_b_strbuf_push_u56(ArgVals, Genv);
        'strbuf-push-u64!' -> xae_b_strbuf_push_u64(ArgVals, Genv);
        _ -> xae_raise(("Unknown builtin: " ++ al_str(Bname)))
    end.

al_toplevel() ->
    xae_def_b_bytes_at('xae-b-bytes-u16-at', "bytes-u16-at", 2, 'bytes-u16-at'),
    xae_def_b_bytes_at('xae-b-bytes-u56-at', "bytes-u56-at", 7, 'bytes-u56-at'),
    xae_def_b_bytes_at('xae-b-bytes-u16be-at', "bytes-u16be-at", 2, 'bytes-u16be-at'),
    xae_def_b_bytes_at('xae-b-bytes-u32be-at', "bytes-u32be-at", 4, 'bytes-u32be-at'),
    xae_def_b('xae-b-fxmulhi', "fxmulhi", fxmulhi, idx, idx),
    xae_def_b('xae-b-strbuf-push-u16', "strbuf-push-u16!", 'strbuf-push-u16!', any, any),
    xae_def_b('xae-b-strbuf-push-u32', "strbuf-push-u32!", 'strbuf-push-u32!', any, any),
    xae_def_b('xae-b-strbuf-push-u56', "strbuf-push-u56!", 'strbuf-push-u56!', any, any),
    xae_def_b('xae-b-strbuf-push-u64', "strbuf-push-u64!", 'strbuf-push-u64!', any, any).

%% Alien semantics helpers

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

