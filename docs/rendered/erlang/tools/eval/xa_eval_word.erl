% [Alien pure view (erlang) | 13 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xae_b_bytes_xxh/3, xae_b_crc32_ieee_str/2, xae_b_crc32_ieee_u8_vec/2, xae_b_adler32_update/2, xae_b_adler32_combine/2, xae_b_u8_vec_copy/2, xae_b_u8_vec_fill/2, xae_u8_eq_range_loop/6, xae_b_u8_vec_eq_range/2, xae_word_reg_builtins/1, xae_dispatch_word/3, al_toplevel/0]).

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

%% Little-endian unsigned word read on a u8-vec (width 2, 4, or 7) with compiled check order.
% local
% -spec xae_u8_word_at(any(), any(), integer(), any()) -> any().
xae_u8_word_at(Args, Name, Width, Op) ->
    xae_arity2(Args, Name),
    V = xae_expect_u8vec(al_car(Args), Name),
    Off = xae_expect_cidx(al_car(al_cdr(Args)), Name),
    N = al_len(V),
    case ((Off < 0) orelse (Off > N) orelse (Width > (N - Off))) of
        true -> xae_raise("Index out of bounds");
        false -> Op(V, Off)
    end.

%% Little-endian word write on a u8-vec (width 2, 4, or 7), validating bounds and fixnum val before calling native.
% local
% -spec xae_u8_set_word(any(), any(), integer(), any()) -> any().
xae_u8_set_word(Args, Name, Width, Op) ->
    xae_arity3(Args, Name),
    V = xae_expect_u8vec(al_car(Args), Name),
    Off = xae_expect_cidx(al_car(al_cdr(Args)), Name),
    N = al_len(V),
    case ((Off < 0) orelse (Off > N) orelse (Width > (N - Off))) of
        true -> xae_raise("Index out of bounds");
        false ->
            Val = xae_expect_idx(al_nth(2, Args), Name),
            Op(V, Off, Val)
    end.

%% Overlap-safe memmove copy between u8-vecs with compiled check order and persistent evaluator semantics.
xae_b_u8_vec_copy(Args, Genv) ->
    xae_arity_exact(Args, 5, "u8-vec-copy"),
    D = xae_expect_u8vec(al_car(Args), "u8-vec-copy"),
    S = xae_expect_u8vec(al_nth(2, Args), "u8-vec-copy"),
    Doff = xae_expect_cidx(al_nth(1, Args), "u8-vec-copy"),
    Soff = xae_expect_cidx(al_nth(3, Args), "u8-vec-copy"),
    Cnt = xae_expect_cidx(al_nth(4, Args), "u8-vec-copy"),
    Dl = al_len(D),
    Sl = al_len(S),
    case ((Doff < 0) orelse
        (Soff < 0) orelse
        (Cnt < 0) orelse
        (Doff > Dl) orelse
        (Soff > Sl) orelse
        (Cnt > (Dl - Doff)) orelse
        (Cnt > (Sl - Soff))) of
        true -> xae_raise("Index out of bounds");
        false -> u8_vec_copy(D, Doff, S, Soff, Cnt)
    end.

%% Bulk byte fill on a u8-vec validating receiver, bounds, and fixnum byte before calling native.
xae_b_u8_vec_fill(Args, Genv) ->
    xae_arity4(Args, "u8-vec-fill"),
    D = xae_expect_u8vec(al_car(Args), "u8-vec-fill"),
    Off = xae_expect_cidx(al_nth(1, Args), "u8-vec-fill"),
    Cnt = xae_expect_cidx(al_nth(2, Args), "u8-vec-fill"),
    Dl = al_len(D),
    case ((Off < 0) orelse (Cnt < 0) orelse (Off > Dl) orelse (Cnt > (Dl - Off))) of
        true -> xae_raise("Index out of bounds");
        false ->
            B = xae_expect_idx(al_nth(3, Args), "u8-vec-fill"),
            u8_vec_fill(D, Off, Cnt, B)
    end.

%% Recursive byte-range comparison helper for xae-b-u8-vec-eq-range.
xae_u8_eq_range_loop(A, Aoff, B, Boff, I, Cnt) ->
    case (I >= Cnt) of
        true -> true;
        false -> case (not (al_at(A, (Aoff + I)) == al_at(B, (Boff + I)))) of
            true -> nil;
            false -> xae_u8_eq_range_loop(A, Aoff, B, Boff, (I + 1), Cnt)
        end
    end.

%% Checked byte-range equality between two u8-vecs validating receivers and bounds.
xae_b_u8_vec_eq_range(Args, Genv) ->
    xae_arity_exact(Args, 5, "u8-vec-eq-range"),
    A = xae_expect_u8vec(al_car(Args), "u8-vec-eq-range"),
    B = xae_expect_u8vec(al_nth(2, Args), "u8-vec-eq-range"),
    Aoff = xae_expect_cidx(al_nth(1, Args), "u8-vec-eq-range"),
    Boff = xae_expect_cidx(al_nth(3, Args), "u8-vec-eq-range"),
    Cnt = xae_expect_cidx(al_nth(4, Args), "u8-vec-eq-range"),
    Al = al_len(A),
    Bl = al_len(B),
    case ((Aoff < 0) orelse
        (Boff < 0) orelse
        (Cnt < 0) orelse
        (Aoff > Al) orelse
        (Boff > Bl) orelse
        (Cnt > (Al - Aoff)) orelse
        (Cnt > (Bl - Boff))) of
        true -> xae_raise("Index out of bounds");
        false -> xae_u8_eq_range_loop(A, Aoff, B, Boff, 0, Cnt)
    end.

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
            'adler32-combine',
            'u8-vec-u16-at',
            'u8-vec-u32-at',
            'u8-vec-u56-at',
            'u8-vec-set-u16',
            'u8-vec-set-u32',
            'u8-vec-set-u56',
            'u8-vec-copy',
            'u8-vec-fill',
            'u8-vec-eq-range',
            u64,
            'u64->i64',
            'u64-not',
            'u64-bswap',
            'u64+',
            'u64-',
            'u64*',
            'u64-mulhi',
            'u64-div',
            'u64-rem',
            'u64-add-carry',
            'u64-sub-borrow',
            'u64-and',
            'u64-or',
            'u64-xor',
            'u64-shl',
            'u64-shr',
            'u64-sar',
            'u64-rotl',
            'u64-rotr',
            'u64=',
            'u64<',
            'u64<=',
            'u64>',
            'u64>='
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
        'u8-vec-u16-at' -> xae_u8_word_at(ArgVals, "u8-vec-u16-at", 2, 'u8-vec-u16-at');
        'u8-vec-u32-at' -> xae_u8_word_at(ArgVals, "u8-vec-u32-at", 4, 'u8-vec-u32-at');
        'u8-vec-u56-at' -> xae_u8_word_at(ArgVals, "u8-vec-u56-at", 7, 'u8-vec-u56-at');
        'u8-vec-set-u16' -> xae_u8_set_word(ArgVals, "u8-vec-set-u16", 2, 'u8-vec-set-u16');
        'u8-vec-set-u32' -> xae_u8_set_word(ArgVals, "u8-vec-set-u32", 4, 'u8-vec-set-u32');
        'u8-vec-set-u56' -> xae_u8_set_word(ArgVals, "u8-vec-set-u56", 7, 'u8-vec-set-u56');
        'u8-vec-copy' -> xae_b_u8_vec_copy(ArgVals, Genv);
        'u8-vec-fill' -> xae_b_u8_vec_fill(ArgVals, Genv);
        'u8-vec-eq-range' -> xae_b_u8_vec_eq_range(ArgVals, Genv);
        u64 -> xae_b_u64(ArgVals, Genv);
        'u64->i64' -> xae_b_u64_to_i64(ArgVals, Genv);
        'u64-not' -> xae_b_u64_not(ArgVals, Genv);
        'u64-bswap' -> xae_b_u64_bswap(ArgVals, Genv);
        'u64+' -> xae_b_u64_add(ArgVals, Genv);
        'u64-' -> xae_b_u64_sub(ArgVals, Genv);
        'u64*' -> xae_b_u64_mul(ArgVals, Genv);
        'u64-mulhi' -> xae_b_u64_mulhi(ArgVals, Genv);
        'u64-div' -> xae_b_u64_div(ArgVals, Genv);
        'u64-rem' -> xae_b_u64_rem(ArgVals, Genv);
        'u64-add-carry' -> xae_b_u64_add_carry(ArgVals, Genv);
        'u64-sub-borrow' -> xae_b_u64_sub_borrow(ArgVals, Genv);
        'u64-and' -> xae_b_u64_and(ArgVals, Genv);
        'u64-or' -> xae_b_u64_or(ArgVals, Genv);
        'u64-xor' -> xae_b_u64_xor(ArgVals, Genv);
        'u64-shl' -> xae_b_u64_shl(ArgVals, Genv);
        'u64-shr' -> xae_b_u64_shr(ArgVals, Genv);
        'u64-sar' -> xae_b_u64_sar(ArgVals, Genv);
        'u64-rotl' -> xae_b_u64_rotl(ArgVals, Genv);
        'u64-rotr' -> xae_b_u64_rotr(ArgVals, Genv);
        'u64=' -> xae_b_u64_eq(ArgVals, Genv);
        'u64<' -> xae_b_u64_lt(ArgVals, Genv);
        'u64<=' -> xae_b_u64_le(ArgVals, Genv);
        'u64>' -> xae_b_u64_gt(ArgVals, Genv);
        'u64>=' -> xae_b_u64_ge(ArgVals, Genv);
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
    xae_def_b('xae-b-i64-clz', "i64-clz", 'i64-clz', any),
    xae_def_b('xae-b-u64', "u64", u64, any),
    xae_def_b('xae-b-u64-to-i64', "u64->i64", 'u64->i64', any),
    xae_def_b('xae-b-u64-not', "u64-not", 'u64-not', any),
    xae_def_b('xae-b-u64-bswap', "u64-bswap", 'u64-bswap', any),
    xae_def_b('xae-b-u64-add', "u64+", 'u64+', any, any),
    xae_def_b('xae-b-u64-sub', "u64-", 'u64-', any, any),
    xae_def_b('xae-b-u64-mul', "u64*", 'u64*', any, any),
    xae_def_b('xae-b-u64-mulhi', "u64-mulhi", 'u64-mulhi', any, any),
    xae_def_b('xae-b-u64-div', "u64-div", 'u64-div', any, any),
    xae_def_b('xae-b-u64-rem', "u64-rem", 'u64-rem', any, any),
    xae_def_b('xae-b-u64-add-carry', "u64-add-carry", 'u64-add-carry', any, any),
    xae_def_b('xae-b-u64-sub-borrow', "u64-sub-borrow", 'u64-sub-borrow', any, any),
    xae_def_b('xae-b-u64-and', "u64-and", 'u64-and', any, any),
    xae_def_b('xae-b-u64-or', "u64-or", 'u64-or', any, any),
    xae_def_b('xae-b-u64-xor', "u64-xor", 'u64-xor', any, any),
    xae_def_b('xae-b-u64-shl', "u64-shl", 'u64-shl', any, any),
    xae_def_b('xae-b-u64-shr', "u64-shr", 'u64-shr', any, any),
    xae_def_b('xae-b-u64-sar', "u64-sar", 'u64-sar', any, any),
    xae_def_b('xae-b-u64-rotl', "u64-rotl", 'u64-rotl', any, any),
    xae_def_b('xae-b-u64-rotr', "u64-rotr", 'u64-rotr', any, any),
    xae_def_b('xae-b-u64-eq', "u64=", 'u64=', any, any),
    xae_def_b('xae-b-u64-lt', "u64<", 'u64<', any, any),
    xae_def_b('xae-b-u64-le', "u64<=", 'u64<=', any, any),
    xae_def_b('xae-b-u64-gt', "u64>", 'u64>', any, any),
    xae_def_b('xae-b-u64-ge', "u64>=", 'u64>=', any, any).

%% Alien semantics helpers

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

