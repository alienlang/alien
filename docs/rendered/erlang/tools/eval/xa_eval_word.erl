% [Alien pure view (erlang) | 7 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xae_b_bytes_xxh/3, xae_b_crc32_ieee_str/2, xae_b_crc32_ieee_u8_vec/2, xae_b_adler32_update/2, xae_b_adler32_combine/2, xae_word_reg_builtins/1, xae_dispatch_word/3, al_toplevel/0]).

%% XXH32, exact XXH64 or XXH64 low word (`mode` h32, h64 or low) of bytes start..end-1 of a string. The native
%% builtin checks the string, then the three exact integers, then 0 <= start <= end <= (len s), so it raises the
%% compiled-code errors ("Expected string", "Expected integer", "Index out of bounds") in the compiled order.
xae_b_bytes_xxh(Args, Name, Mode) ->
    xae_arity4(Args, Name),
    S = al_car(Args),
    A = al_car(al_cdr(Args)),
    B = al_nth(2, Args),
    K = al_nth(3, Args),
    case (Mode =:= h32) of
        true -> bytes_xxh32(S, A, B, K);
        false -> case (Mode =:= h64) of
            true -> bytes_xxh64(S, A, B, K);
            false -> bytes_xxh64_low(S, A, B, K)
        end
    end.

%% Seeded IEEE 802.3 CRC-32 over a string slice, delegating all checks to the native builtin.
xae_b_crc32_ieee_str(Args, Genv) ->
    xae_arity4(Args, "crc32-ieee-str"),
    crc32_ieee_str(al_car(Args), al_car(al_cdr(Args)), al_nth(2, Args), al_nth(3, Args)).

%% Seeded IEEE 802.3 CRC-32 over a u8-vec slice, delegating all checks to the native builtin.
xae_b_crc32_ieee_u8_vec(Args, Genv) ->
    xae_arity4(Args, "crc32-ieee-u8-vec"),
    crc32_ieee_u8_vec(al_car(Args), al_car(al_cdr(Args)), al_nth(2, Args), al_nth(3, Args)).

%% RFC 1950 Adler-32 update over a string or u8-vec slice, delegating all checks to the native builtin.
xae_b_adler32_update(Args, Genv) ->
    xae_arity4(Args, "adler32-update"),
    adler32_update(al_car(Args), al_car(al_cdr(Args)), al_nth(2, Args), al_nth(3, Args)).

%% RFC 1950 Adler-32 combine over two canonical checksums and non-negative suffix length.
xae_b_adler32_combine(Args, Genv) ->
    xae_arity3(Args, "adler32-combine"),
    adler32_combine(al_car(Args), al_car(al_cdr(Args)), al_nth(2, Args)).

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
            'strbuf-push-u64!',
            'bytes-f64-at',
            'bytes-f32-at',
            'bytes-f64be-at',
            'f64-vec-make',
            'vec-make',
            'bytes-ascii-upcase',
            'bytes-ascii-downcase',
            'bytes-xxh32',
            'bytes-xxh64',
            'bytes-xxh64-low',
            'strbuf-push-f64!',
            'strbuf-push-f32!',
            'f64->bits',
            'bits->f64',
            'i64-popcnt',
            'i64-ctz',
            'i64-clz',
            'crc32-ieee-str',
            'crc32-ieee-u8-vec',
            'adler32-update',
            'adler32-combine'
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
        'bytes-f64-at' -> xae_b_bytes_f64_at(ArgVals, Genv);
        'bytes-f32-at' -> xae_b_bytes_f32_at(ArgVals, Genv);
        'bytes-f64be-at' -> xae_b_bytes_f64be_at(ArgVals, Genv);
        'f64-vec-make' -> xae_b_f64_vec_make(ArgVals, Genv);
        'vec-make' -> xae_b_vec_make(ArgVals, Genv);
        'bytes-ascii-upcase' -> xae_b_bytes_ascii_upcase(ArgVals, Genv);
        'bytes-ascii-downcase' -> xae_b_bytes_ascii_downcase(ArgVals, Genv);
        'bytes-xxh32' -> xae_b_bytes_xxh(ArgVals, "bytes-xxh32", h32);
        'bytes-xxh64' -> xae_b_bytes_xxh(ArgVals, "bytes-xxh64", h64);
        'bytes-xxh64-low' -> xae_b_bytes_xxh(ArgVals, "bytes-xxh64-low", low);
        'strbuf-push-f64!' -> xae_b_strbuf_push_f64(ArgVals, Genv);
        'strbuf-push-f32!' -> xae_b_strbuf_push_f32(ArgVals, Genv);
        'f64->bits' -> xae_b_f64_to_bits(ArgVals, Genv);
        'bits->f64' -> xae_b_bits_to_f64(ArgVals, Genv);
        'i64-popcnt' -> xae_b_i64_popcnt(ArgVals, Genv);
        'i64-ctz' -> xae_b_i64_ctz(ArgVals, Genv);
        'i64-clz' -> xae_b_i64_clz(ArgVals, Genv);
        'crc32-ieee-str' -> xae_b_crc32_ieee_str(ArgVals, Genv);
        'crc32-ieee-u8-vec' -> xae_b_crc32_ieee_u8_vec(ArgVals, Genv);
        'adler32-update' -> xae_b_adler32_update(ArgVals, Genv);
        'adler32-combine' -> xae_b_adler32_combine(ArgVals, Genv);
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
    xae_def_b('xae-b-strbuf-push-u64', "strbuf-push-u64!", 'strbuf-push-u64!', any, any),
    xae_def_b('xae-b-strbuf-push-f64', "strbuf-push-f64!", 'strbuf-push-f64!', any, any),
    xae_def_b('xae-b-strbuf-push-f32', "strbuf-push-f32!", 'strbuf-push-f32!', any, any),
    xae_def_b_bytes_at('xae-b-bytes-f64-at', "bytes-f64-at", 8, 'bytes-f64-at'),
    xae_def_b_bytes_at('xae-b-bytes-f32-at', "bytes-f32-at", 4, 'bytes-f32-at'),
    xae_def_b_bytes_at('xae-b-bytes-f64be-at', "bytes-f64be-at", 8, 'bytes-f64be-at'),
    xae_def_b('xae-b-f64-vec-make', "f64-vec-make", 'f64-vec-make', any, any),
    xae_def_b('xae-b-vec-make', "vec-make", 'vec-make', any, any),
    xae_def_b('xae-b-bytes-ascii-upcase', "bytes-ascii-upcase", 'bytes-ascii-upcase', str),
    xae_def_b('xae-b-bytes-ascii-downcase', "bytes-ascii-downcase", 'bytes-ascii-downcase', str),
    xae_def_b('xae-b-f64-to-bits', "f64->bits", 'f64->bits', f64),
    xae_def_b('xae-b-bits-to-f64', "bits->f64", 'bits->f64', any),
    xae_def_b('xae-b-i64-popcnt', "i64-popcnt", 'i64-popcnt', any),
    xae_def_b('xae-b-i64-ctz', "i64-ctz", 'i64-ctz', any),
    xae_def_b('xae-b-i64-clz', "i64-clz", 'i64-clz', any).

%% Alien semantics helpers

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

