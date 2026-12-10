% [Alien pure view (erlang) | 8 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([bytes_ct_eq/2, verify_api_hmac/3, select_fallback_key/3, insecure_early_exit_eq/4, main/0]).

%% Fold the XOR of every byte pair into diff, so the loop never exits early on a mismatch; the trip count
%% depends only on the public length.
%% ct-declassify
% local
% -spec bytes_ct_eq_loop(string(), string(), integer(), integer(), integer()) -> boolean().
bytes_ct_eq_loop(A, B, I, N, Diff) ->
    case (I >= N) of
        true -> (Diff =:= 0);
        false -> bytes_ct_eq_loop(A, B, al_wrap((I + 1)), N, (Diff bor (al_at(A, I) bxor al_at(B, I))))
    end.

%% Constant-time byte-string equality: lengths are public, contents are compared without early exit.
%% ct-check: 0s,1s
% -spec bytes_ct_eq(string(), string()) -> boolean().
bytes_ct_eq(A, B) ->
    case (al_len(A) =:= al_len(B)) of
        true ->
            bytes_ct_eq_loop(A, B, 0, al_len(A), 0);
        false -> nil
    end.

%% Check a request tag against HMAC-SHA256(key, body) in constant time; key, body and tag may all be secret.
%% ct-check: 0s,1s,2s
% -spec verify_api_hmac(string(), string(), string()) -> boolean().
verify_api_hmac(Key, Body, Tag) ->
    bytes_ct_eq(hmac_sha256(Key, Body), Tag).

%% Append b ^ (mask & (a ^ b)) for bytes i..n: every byte of both keys is read whatever the mask.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec select_loop(integer(), string(), string(), integer(), integer(), strbuf()) -> strbuf().
select_loop(Mask, A, B, I, N, Sb) ->
    case (I >= N) of
        true -> Sb;
        false ->
            Xb = al_at(B, I),
            select_loop(
                Mask,
                A,
                B,
                al_wrap((I + 1)),
                N,
                strbuf_push_byte_bang(Sb, (Xb bxor (Mask band (al_at(A, I) bxor Xb))))
            )
    end.

%% Pick the primary key when use-primary is 1 and the fallback key when it is 0, with no secret branch or index:
%% the bit becomes an all-ones or all-zero mask. Both keys have the same public length.
%% ct-check: 0x,1s,2s
% -spec select_fallback_key(integer(), string(), string()) -> string().
select_fallback_key(UsePrimary, Primary, Fallback) ->
    N = al_len(Fallback),
    case (al_len(Primary) =:= N) of
        true -> strbuf_to_str(select_loop(al_wrap((0 - (UsePrimary band 1))), Primary, Fallback, 0, N, strbuf_new(N)));
        false -> error("select-fallback-key: key length mismatch")
    end.

%% INSECURE, kept as a counterexample. It returns the same answers as bytes-ct-eq but stops at the first differing
%% byte, so its running time tells an attacker how many leading tag bytes are right. alien-ir-verify --ct-check
%% insecure-early-exit-eq:0s,1s rejects it at Level A (br on the byte compare) and Level B (jcc / b.cond on secret
%% flags) on both targets. Do not annotate it with `ct-check:`.
% -spec insecure_early_exit_eq(string(), string(), integer(), integer()) -> boolean().
insecure_early_exit_eq(A, B, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case (not (al_at(A, I) =:= al_at(B, I))) of
            true -> nil;
            false -> insecure_early_exit_eq(A, B, al_wrap((I + 1)), N)
        end
    end.

%% One "name=ok" line, or "name=FAIL" when a self-check does not hold.
% local
% -spec check(string(), boolean()) -> string().
check(Name, Ok) ->
    (Name ++ case al_truthy(Ok) of
    true -> "=ok";
    false -> "=FAIL"
end).

%% Pure demo driver: RFC 4231 test case 2 MAC verification, a forged tag, key selection and the leaky compare.
% -spec main() -> string().
main() ->
    Key = "Jefe",
    Body = "what do ya want for nothing?",
    Tag = hmac_sha256(Key, Body),
    Forged = (al_sub(Tag, 0, 31) ++ al_sub(Tag, 0, 1)),
    K1 = "primary-key-0123456789abcdef0123",
    K2 = "fallback-key-0123456789abcdef012",
    string_join(
        [
            check("rfc4231-tc2", ((al_len(Tag) =:= 32) andalso (bytes_u32be_at(Tag, 0) =:= 1541194054))),
            check("verify-good", verify_api_hmac(Key, Body, Tag)),
            check("reject-forged", (not al_truthy(verify_api_hmac(Key, Body, Forged)))),
            check("select-primary", (select_fallback_key(1, K1, K2) =:= K1)),
            check("select-fallback", (select_fallback_key(0, K1, K2) =:= K2)),
            check(
                "leaky-same-answer",
                (insecure_early_exit_eq(Tag, Forged, 0, 32) =:= bytes_ct_eq(Tag, Forged))
            )
        ],
        " "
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

