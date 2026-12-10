% [Alien pure view (erlang) | 21 fns, 1 structs | 0 effectful]
-module(acr_observer_http).
-export([json_escape_str/1, json_str/1, html_escape_str/1, bytes_to_hex/1, const_time_eq_p/2, parse_nonneg_i64/1, parse_pos_i64/1, origin_loopback_syntax_p/1, allowed_origin_p/2, host_header_ok_p/2, parse_unique_query_param/2]).

%% Result of parsing a unique HTTP query parameter (distinguishing missing, found, and duplicate).
%% -type queryparamres() :: {qpmissing} | {qpfound, string()} | {qpduplicate}.

% module acr_observer_http

%% Convert a 4-bit nibble 0..15 into its lowercase hexadecimal ASCII character.
% local
% -spec hex_digit(integer()) -> string().
hex_digit(N) ->
    bytes_byte(
        case (N < 10) of
            true -> al_wrap((48 + N));
            false -> al_wrap((87 + N))
        end
    ).

%% Escape a single byte according to RFC 8259 JSON string rules.
% local
% -spec json_escape_byte(integer()) -> string().
json_escape_byte(B) ->
    case (B =:= 34) of
        true -> "\\\"";
        false -> case (B =:= 92) of
            true -> "\\\\";
            false -> case (B =:= 8) of
                true -> "\\b";
                false -> case (B =:= 12) of
                    true -> "\\f";
                    false -> case (B =:= 10) of
                        true -> "\\n";
                        false -> case (B =:= 13) of
                            true -> "\\r";
                            false -> case (B =:= 9) of
                                true -> "\\t";
                                false -> case (B < 32) of
                                    true -> ("\\u00" ++ hex_digit((B bsr 4)) ++ hex_digit((B band 15)));
                                    false -> bytes_byte(B)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Tail-recursively escape bytes of s for RFC 8259 JSON string output.
% local
% -spec json_escape_loop(string(), integer(), integer(), list(string())) -> string().
json_escape_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> json_escape_loop(S, al_wrap((I + 1)), N, al_cons(json_escape_byte(al_at(S, I)), Acc))
    end.

%% Escape string s for safe embedding inside double-quoted RFC 8259 JSON strings.
% -spec json_escape_str(string()) -> string().
json_escape_str(S) ->
    json_escape_loop(S, 0, al_len(S), nil).

%% Wrap string s in double quotes with full RFC 8259 JSON escaping.
% -spec json_str(string()) -> string().
json_str(S) ->
    ("\"" ++ json_escape_str(S) ++ "\"").

%% Escape a single byte for safe HTML text and attribute rendering (XSS prevention).
% local
% -spec html_escape_byte(integer()) -> string().
html_escape_byte(B) ->
    case (B =:= 38) of
        true -> "&amp;";
        false -> case (B =:= 60) of
            true -> "&lt;";
            false -> case (B =:= 62) of
                true -> "&gt;";
                false -> case (B =:= 34) of
                    true -> "&quot;";
                    false -> case (B =:= 39) of
                        true -> "&#39;";
                        false -> bytes_byte(B)
                    end
                end
            end
        end
    end.

%% Tail-recursively escape bytes of s for HTML XSS safety.
% local
% -spec html_escape_loop(string(), integer(), integer(), list(string())) -> string().
html_escape_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> html_escape_loop(S, al_wrap((I + 1)), N, al_cons(html_escape_byte(al_at(S, I)), Acc))
    end.

%% Escape HTML metacharacters (&, <, >, ", ') to prevent XSS injection.
% -spec html_escape_str(string()) -> string().
html_escape_str(S) ->
    html_escape_loop(S, 0, al_len(S), nil).

%% Encode raw binary bytes as a lowercase hexadecimal string.
% local
% -spec bytes_to_hex_loop(string(), integer(), integer(), list(string())) -> string().
bytes_to_hex_loop(B, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            V = al_at(B, I),
            bytes_to_hex_loop(
                B,
                al_wrap((I + 1)),
                N,
                [hex_digit((V band 15)) | al_cons(hex_digit((V bsr 4)), Acc)]
            )
    end.

%% Encode raw bytes as lowercase hexadecimal (two characters per byte, high nibble first).
% -spec bytes_to_hex(string()) -> string().
bytes_to_hex(B) ->
    bytes_to_hex_loop(B, 0, al_len(B), nil).

%% Constant-time byte comparison loop accumulating XOR differences across all bytes.
% local
% -spec const_time_eq_loop(string(), string(), integer(), integer(), integer()) -> boolean().
const_time_eq_loop(A, B, I, N, Diff) ->
    case (I >= N) of
        true -> (Diff =:= 0);
        false -> const_time_eq_loop(A, B, al_wrap((I + 1)), N, (Diff bor (al_at(A, I) bxor al_at(B, I))))
    end.

%% Constant-time equality check for non-empty secret tokens; returns nil if empty or length differs.
% -spec const_time_eq_p(string(), string()) -> boolean().
const_time_eq_p(A, B) ->
    Na = al_len(A),
    Nb = al_len(B),
    case ((Na =< 0) orelse (not (Na =:= Nb))) of
        true -> nil;
        false -> const_time_eq_loop(A, B, 0, Na, 0)
    end.

%% Parse a non-negative base-10 ASCII integer strictly within signed 61-bit fixnum (<= 2^60 - 1).
%% Returns -1 on non-digit bytes or overflow (never wraps 2^61 + 1 to 1).
% local
% -spec parse_nonneg_i64_loop(string(), integer(), integer(), integer()) -> integer().
parse_nonneg_i64_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            case ((C < 48) orelse (C > 57)) of
                true -> -1;
                false ->
                    D = al_wrap((C - 48)),
                    case ((Acc > 115292150460684697) orelse ((Acc =:= 115292150460684697) andalso (D > 5))) of
                        true -> -1;
                        false -> parse_nonneg_i64_loop(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc * 10)) + D)))
                    end
            end
    end.

%% Parse s as a non-negative 61-bit fixnum, returning -1 on empty, non-decimal, or overflow.
% -spec parse_nonneg_i64(string()) -> integer().
parse_nonneg_i64(S) ->
    case (al_len(S) =< 0) of
        true -> -1;
        false -> parse_nonneg_i64_loop(S, 0, al_len(S), 0)
    end.

%% Parse s as a strictly positive 61-bit fixnum (1 .. 2^60 - 1), returning -1 on invalid/overflow.
% -spec parse_pos_i64(string()) -> integer().
parse_pos_i64(S) ->
    V = parse_nonneg_i64(S),
    case (V =< 0) of
        true -> -1;
        false -> V
    end.

%% Validate that an Origin header (if non-empty) has valid loopback http:// syntax with port 1..65535.
% -spec origin_loopback_syntax_p(string()) -> boolean().
origin_loopback_syntax_p(Origin) ->
    N = al_len(Origin),
    case (N =:= 0) of
        true -> true;
        false ->
            PortStr = case ((N > 17) andalso (al_sub(Origin, 0, 17) =:= "http://127.0.0.1:")) of
                true -> al_sub(Origin, 17, N);
                false -> case ((N > 17) andalso (al_sub(Origin, 0, 17) =:= "http://localhost:")) of
                    true -> al_sub(Origin, 17, N);
                    false -> case ((N > 13) andalso (al_sub(Origin, 0, 13) =:= "http://[::1]:")) of
                        true -> al_sub(Origin, 13, N);
                        false -> case ((Origin =:= "http://127.0.0.1") orelse
                            (Origin =:= "http://localhost") orelse
                            (Origin =:= "http://[::1]")) of
                            true -> "80";
                            false -> ""
                        end
                    end
                end
            end,
            P = parse_pos_i64(PortStr),
            ((P >= 1) andalso (P =< 65535))
    end.

%% Validate that an Origin header (if non-empty) exactly matches our bound loopback HTTP origin.
% -spec allowed_origin_p(string(), integer()) -> boolean().
allowed_origin_p(Origin, HttpPort) ->
    case (al_len(Origin) =:= 0) of
        true -> true;
        false -> case ((HttpPort =< 0) orelse (HttpPort > 65535)) of
            true -> nil;
            false -> Pstr = al_str(HttpPort),
            ((Origin =:= ("http://127.0.0.1:" ++ Pstr)) orelse
                (Origin =:= ("http://localhost:" ++ Pstr)) orelse
                (Origin =:= ("http://[::1]:" ++ Pstr)) orelse
                ((HttpPort =:= 80) andalso
                    ((Origin =:= "http://127.0.0.1") orelse
                        (Origin =:= "http://localhost") orelse
                        (Origin =:= "http://[::1]"))))
        end
    end.

%% Accept a non-empty loopback Host (127.0.0.1, localhost, [::1], optional port 1..65535) so a
%% DNS-rebinding page (Host: attacker.example) cannot read the dashboard, its kill token, or the JSON APIs.
% local
% -spec loopback_host_p(string()) -> boolean().
loopback_host_p(Host0) ->
    Host = string:lowercase(Host0),
    N = al_len(Host),
    C = case al_truthy(string_eq_at(Host, 0, "127.0.0.1")) of
        true -> 9;
        false -> case al_truthy(string_eq_at(Host, 0, "localhost")) of
            true -> 9;
            false -> case al_truthy(string_eq_at(Host, 0, "[::1]")) of
                true -> 5;
                false -> -1
            end
        end
    end,
    ((C >= 0) andalso
        ((N =:= C) orelse
            ((al_at(Host, C) =:= 58) andalso
                (parse_pos_i64(al_sub(Host, al_wrap((C + 1)), N)) =< 65535) andalso
                (parse_pos_i64(al_sub(Host, al_wrap((C + 1)), N)) > 0)))).

%% Accept an absent Host field (HTTP/1.0, already gated by the HTTP parser) or a loopback one, and refuse
%% an explicitly empty "Host:" value, which carries no authority the loopback check could vouch for.
% -spec host_header_ok_p(boolean(), string()) -> boolean().
host_header_ok_p(Present, Host) ->
    case (not al_truthy(Present)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_len(Host) > 0) of true -> loopback_host_p(Host); false -> nil end
    end.

%% Scan an entire HTTP query string for key, detecting missing, unique, or duplicate occurrences.
% local
% -spec find_unique_query_param_loop(string(), integer(), integer(), string(), integer(), string(), integer(), boolean(), string()) -> queryparamres().
find_unique_query_param_loop(Q, Pos, Qlen, Key, Klen, Prefix, Plen, Found, Val) ->
    case (Pos >= Qlen) of
        true ->
            case al_truthy(Found) of
                true -> {qpfound, Val};
                false -> {qpmissing}
            end;
        false ->
            Amp = string_find(Q, "&", Pos),
            SegEnd = case (Amp >= 0) of
                true -> Amp;
                false -> Qlen
            end,
            SegLen = al_wrap((SegEnd - Pos)),
            NextPos = case (Amp >= 0) of
                true -> al_wrap((Amp + 1));
                false -> Qlen
            end,
            IsKv = ((SegLen >= Plen) andalso (al_sub(Q, Pos, al_wrap((Pos + Plen))) =:= Prefix)),
            IsBare = ((SegLen =:= Klen) andalso (al_sub(Q, Pos, SegEnd) =:= Key)),
            case (al_truthy(IsKv) orelse al_truthy(IsBare)) of
                true -> case al_truthy(Found) of
                    true -> {qpduplicate};
                    false ->
                        find_unique_query_param_loop(
                            Q,
                            NextPos,
                            Qlen,
                            Key,
                            Klen,
                            Prefix,
                            Plen,
                            true,
                            case al_truthy(IsKv) of
                                true -> al_sub(Q, al_wrap((Pos + Plen)), SegEnd);
                                false -> ""
                            end
                        )
                end;
                false -> find_unique_query_param_loop(Q, NextPos, Qlen, Key, Klen, Prefix, Plen, Found, Val)
            end
    end.

%% Extract a unique query parameter value for key, returning QpDuplicate if repeated.
% -spec parse_unique_query_param(string(), string()) -> queryparamres().
parse_unique_query_param(Q, Key) ->
    Prefix = (Key ++ "="),
    find_unique_query_param_loop(Q, 0, al_len(Q), Key, al_len(Key), Prefix, al_len(Prefix), nil, "").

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

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

