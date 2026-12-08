% [Alien pure view (erlang) | 7 fns, 0 structs | 5 effectful]
-module(acr_http_tls_buf).
-export([tls_read_chunk/2, tls_tail/2, tls_gather_delim/7]).

% module acr_http_tls_buf

%% Absolute monotonic deadline for a timeout in milliseconds (a negative timeout waits indefinitely).
% local
% !caps: !io
% -spec tls_chunk_deadline(integer()) -> integer().
tls_chunk_deadline(TimeoutMs) ->
    case (TimeoutMs < 0) of
        true -> -1;
        false ->
            al_wrap((sys_time_ns() + al_wrap((case (TimeoutMs > 86400000) of
    true -> 86400000;
    false -> TimeoutMs
end * 1000000))))
    end.

%% Milliseconds left before deadline-ns: -1 waits forever, 0 once it has expired.
% local
% !caps: !io
% -spec tls_chunk_ms_left(integer()) -> integer().
tls_chunk_ms_left(DeadlineNs) ->
    case (DeadlineNs < 0) of
        true -> -1;
        false ->
            Left = al_wrap((DeadlineNs - sys_time_ns())),
            case (Left =< 0) of
                true -> 0;
                false -> al_wrap((al_wrap(al_div(Left, 1000000)) + 1))
            end
    end.

%% Reads decrypted TLS application data, skipping up to rem-empty zero-length application-data records
%% inside one deadline. RFC 8446 5.1 permits an empty fragment: it carries no data and is NOT end of
%% stream, so it must keep the reader going rather than close the request like an authenticated
%% close_notify would.
% local
% !caps: !io
% -spec tls_read_chunk_loop(acr_tls:tlsconnection(), integer(), integer()) -> a__p().
tls_read_chunk_loop(Conn, DeadlineNs, RemEmpty) ->
    Result_1 = begin
        Rd = acr_tls:acr_tls_read(Conn, tls_chunk_ms_left(DeadlineNs)),
        case (Rd =:= nil orelse Rd =:= []) of
            true -> nil;
            false -> case (al_cdr(Rd) =:= eof) of
                true -> al_cons(al_car(Rd), "");
                false -> case (not is_list(al_cdr(Rd))) of
                    true -> nil;
                    false -> case (al_len(al_cdr(Rd)) =:= 0) of
                        true -> case (RemEmpty =< 0) of
                            true ->
                                _ = acr_tls:acr_tls_close(al_car(Rd)),
                                nil;
                            false -> tls_read_chunk_loop(al_car(Rd), DeadlineNs, al_wrap((RemEmpty - 1)))
                        end;
                        false -> al_cons(al_car(Rd), al_cdr(Rd))
                    end
                end
            end
        end
    end,
    al_assert(al_truthy(pair('tls/tlsconnection', str)), "ensures"),
    Result_1.

%% Reads one decrypted TLS application data chunk, returning (? (pair TLSConnection str)) where ""
%% means authenticated close_notify EOF (never an empty record).
% !caps: !io
% -spec tls_read_chunk(acr_tls:tlsconnection(), integer()) -> a__p().
tls_read_chunk(Conn, TimeoutMs) ->
    Result_1 = tls_read_chunk_loop(Conn, tls_chunk_deadline(TimeoutMs), 16),
    al_assert(al_truthy(pair('tls/tlsconnection', str)), "ensures"),
    Result_1.

%% The last n bytes of s (all of s when shorter): the only bytes where a delimiter split across records can start.
% -spec tls_tail(string(), integer()) -> string().
tls_tail(S, N) ->
    M = al_len(S),
    case (M =< N) of
        true -> S;
        false -> al_sub(S, al_wrap((M - N)), M)
    end.

%% Pushes s on a stack of pieces (newest on top, each at least twice as long as the one above), merging while the
%% top is shorter than twice the merged piece: at most log2(n) + 1 pieces and O(n log n) copying for any record sizes.
% local
% -spec tls_piece_push(list(string()), string()) -> list(string()).
tls_piece_push(Pieces, S) ->
    case ((not (Pieces =:= nil orelse Pieces =:= [])) andalso
        (al_len(al_car(Pieces)) < al_wrap((2 * al_len(S))))) of
        true -> tls_piece_push(al_cdr(Pieces), (al_car(Pieces) ++ S));
        false -> al_cons(S, Pieces)
    end.

%% Gathers decrypted records after the total bytes held in pieces until delim appears, searching only each new record
%% and the tail before it, so a peer sending 1-byte records costs neither quadratic copying nor a heap object per
%% byte. Returns #(tag conn joined idx): 'ok with the delimiter offset, 'cap once cap bytes hold no delimiter,
%% 'timeout or 'eof (idx is then the byte count held, 0 for a clean EOF).
% !caps: !io
% -spec tls_gather_delim(acr_tls:tlsconnection(), list(string()), integer(), string(), string(), integer(), integer()) -> {atom(), acr_tls:tlsconnection(), string(), integer()}.
tls_gather_delim(Conn, Pieces, Total, Tail, Delim, Cap, TimeoutMs) ->
    Rd = tls_read_chunk(Conn, TimeoutMs),
    case (Rd =:= nil orelse Rd =:= []) of
        true -> al_vec([timeout, Conn, "", Total]);
        false -> case (al_len(al_cdr(Rd)) =:= 0) of
            true -> al_vec([eof, al_car(Rd), "", Total]);
            false -> Data = al_cdr(Rd),
            Probe = case (al_len(Tail) =:= 0) of
                true -> Data;
                false -> (Tail ++ Data)
            end,
            K = string_find(Probe, Delim, 0),
            N = al_wrap((Total + al_len(Data))),
            case (K >= 0) of
                true -> al_vec([
                    ok,
                    al_car(Rd),
                    case (Pieces =:= nil orelse Pieces =:= []) of
                        true -> Data;
                        false -> bytes_concat(lists:reverse(al_cons(Data, Pieces)))
                    end,
                    al_wrap((al_wrap((Total - al_len(Tail))) + K))
                ]);
                false -> case (N >= Cap) of
                    true -> al_vec([cap, al_car(Rd), "", N]);
                    false -> tls_gather_delim(
                        al_car(Rd),
                        tls_piece_push(Pieces, Data),
                        N,
                        tls_tail(Probe, al_wrap((al_len(Delim) - 1))),
                        Delim,
                        Cap,
                        TimeoutMs
                    )
                end
            end
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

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

al_vec(Xs) -> {al_vec, Xs}.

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

