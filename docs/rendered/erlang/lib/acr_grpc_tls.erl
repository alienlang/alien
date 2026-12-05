% [Alien pure view (erlang) | 19 fns, 2 structs | 11 effectful]
-module(acr_grpc_tls).
-export([grpc_send/2, tls_until/1, tls_left/1, tls_dir_live/1, tls_dir_next/1, tls_dir_rotate/1, tls_record_write/5, tls_write_update/4, tls_record_read/3, tls_ticket_ok/1, tr_watch/1, tr_read/2, tr_write_all/3, tr_close/1]).

%% A single TLS application direction; each actor owns only its own record keys and sequence.
-record(grpctlsdir, {secret, key, iv, seq_hi, seq_lo}).

%% A bounded in-progress post-handshake message, with fragments held newest first.
-record(grpctlspost, {parts, have, need}).

% module acr_grpc_tls

%% Catch mailbox-full errors on control paths that must still release ownership.
% !caps: (!actors !try)
% -spec grpc_send(pid(), M) -> boolean().
grpc_send(To, Msg) ->
    R = al_try(fun() -> (To ! Msg),
    true end),
    ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)).

make_grpctlsdir(Secret, Key, Iv, SeqHi, SeqLo) -> #grpctlsdir{secret = Secret, key = Key, iv = Iv, seq_hi = SeqHi, seq_lo = SeqLo}.
grpctlsdir_p(X) -> is_record(X, grpctlsdir).
grpctlsdir_secret(#grpctlsdir{secret = Val}) -> Val.
grpctlsdir_with_secret(Rec, Val) -> Rec#grpctlsdir{secret = Val}.
grpctlsdir_key(#grpctlsdir{key = Val}) -> Val.
grpctlsdir_with_key(Rec, Val) -> Rec#grpctlsdir{key = Val}.
grpctlsdir_iv(#grpctlsdir{iv = Val}) -> Val.
grpctlsdir_with_iv(Rec, Val) -> Rec#grpctlsdir{iv = Val}.
grpctlsdir_seq_hi(#grpctlsdir{seq_hi = Val}) -> Val.
grpctlsdir_with_seq_hi(Rec, Val) -> Rec#grpctlsdir{seq_hi = Val}.
grpctlsdir_seq_lo(#grpctlsdir{seq_lo = Val}) -> Val.
grpctlsdir_with_seq_lo(Rec, Val) -> Rec#grpctlsdir{seq_lo = Val}.

%% Create an I/O deadline once, not once per record or TCP wait.
% !caps: !io
% -spec tls_until(integer()) -> integer().
tls_until(Ms) ->
    case (Ms < 0) of
        true -> -1;
        false -> al_wrap((acr_net:acr_monotonic_ns() + al_wrap((acr_grpc_codec:imin(Ms, 86400000) * 1000000))))
    end.

%% Get the remaining budget for a record-layer socket operation.
% !caps: !io
% -spec tls_left(integer()) -> integer().
tls_left(Until) ->
    case (Until < 0) of
        true -> -1;
        false -> acr_grpc_codec:ms_until(Until, acr_net:acr_monotonic_ns())
    end.

%% Reserve the final record number to detect exhaustion before nonce reuse.
% -spec tls_dir_live(grpctlsdir()) -> boolean().
tls_dir_live(D) ->
    (not ((grpctlsdir_seq_hi(D) =:= 4294967295) andalso (grpctlsdir_seq_lo(D) =:= 4294967295))).

%% Advance after exactly one successfully authenticated or transmitted record.
% -spec tls_dir_next(grpctlsdir()) -> grpctlsdir().
tls_dir_next(D) ->
    Lo = al_wrap((grpctlsdir_seq_lo(D) + 1)),
    case (Lo > 4294967295) of
        true -> grpctlsdir_with_seq_hi(grpctlsdir_with_seq_lo(D, 0), al_wrap((grpctlsdir_seq_hi(D) + 1)));
        false -> grpctlsdir_with_seq_lo(D, Lo)
    end.

%% KeyUpdate installs the next traffic secret and restarts this direction at sequence zero.
% -spec tls_dir_rotate(grpctlsdir()) -> grpctlsdir().
tls_dir_rotate(D) ->
    Sec = acr_tls:hkdf_expand_label(grpctlsdir_secret(D), "traffic upd", "", 32),
    make_grpctlsdir(
        Sec,
        acr_tls:hkdf_expand_label(Sec, "key", "", al_len(grpctlsdir_key(D))),
        acr_tls:hkdf_expand_label(Sec, "iv", "", 12),
        0,
        0
    ).

%% XOR the TLS static IV and padded sequence number, both exactly twelve bytes.
% local
% -spec tls_nonce_xor(string(), string(), integer(), list(string())) -> string().
tls_nonce_xor(Iv, Seq, I, Acc) ->
    case (I < 0) of
        true -> bytes_concat(Acc);
        false ->
            tls_nonce_xor(
                Iv,
                Seq,
                al_wrap((I - 1)),
                al_cons(bytes_byte((al_at(Iv, I) bxor al_at(Seq, I))), Acc)
            )
    end.

%% Derive the nonce from the current direction's record sequence.
% local
% -spec tls_dir_nonce(grpctlsdir()) -> string().
tls_dir_nonce(D) ->
    tls_nonce_xor(
        grpctlsdir_iv(D),
        (acr_grpc_codec:u32_be(0) ++ acr_grpc_codec:u32_be(grpctlsdir_seq_hi(D)) ++ acr_grpc_codec:u32_be(grpctlsdir_seq_lo(D))),
        11,
        nil
    ).

%% Encrypt one TLSInnerPlaintext using the negotiated cipher's key and the exact outer header as AAD.
% !caps: !io
% -spec tls_record_write(integer(), grpctlsdir(), integer(), string(), integer()) -> boolean().
tls_record_write(Fd, D, Typ, Body, Until) ->
    case (not al_truthy(tls_dir_live(D))) of
        true -> nil;
        false ->
            Key = grpctlsdir_key(D),
            Nonce = tls_dir_nonce(D),
            Header = (bytes_byte(23) ++ acr_grpc_codec:u16_be(771) ++ acr_grpc_codec:u16_be(al_wrap((al_len(Body) + 17)))),
            Inner = (Body ++ bytes_byte(Typ)),
            Wire = (Header ++ case (al_len(Key) =:= 16) of
    true -> acr_tls:aes128_gcm_encrypt(Key, Nonce, Header, Inner);
    false -> acr_tls:aead_encrypt(Key, Nonce, Header, Inner)
end),
            Left = tls_left(Until),
            ((not (Left =:= 0)) andalso (acr_net:acr_tcp_write_opt(Fd, Wire, Left) =:= al_len(Wire)))
    end.

%% Emit one KeyUpdate under the old key; return the next write epoch only on success.
% !caps: !io
% -spec tls_write_update(integer(), grpctlsdir(), boolean(), integer()) -> grpctlsdir() | nil.
tls_write_update(Fd, D, Request, Until) ->
    case al_truthy(tls_record_write(
        Fd,
        D,
        22,
        (bytes_byte(24) ++ acr_grpc_codec:u32_be(
            case al_truthy(Request) of
                true -> 257;
                false -> 256
            end
        )),
        Until
    )) of
        true -> tls_dir_rotate(D);
        false -> nil
    end.

%% Read exact record bytes under one absolute deadline, even if bytes arrive a little at a time.
% local
% !caps: !io
% -spec tls_read_exact(integer(), integer(), integer(), list(string())) -> string() | nil.
tls_read_exact(Fd, N, Until, Acc) ->
    case (N =:= 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Left = tls_left(Until),
            C = case (Left =:= 0) of
                true -> nil;
                false -> acr_net:acr_tcp_read_opt(Fd, N, Left)
            end,
            case ((C =:= nil orelse C =:= []) orelse (al_len(C) =:= 0)) of
                true -> nil;
                false -> tls_read_exact(Fd, al_wrap((N - al_len(C))), Until, al_cons(C, Acc))
            end
    end.

%% Remove authenticated padding and reject invalid inner types or oversized content.
% local
% -spec tls_inner(string(), integer()) -> {integer(), string()} | nil.
tls_inner(S, I) ->
    case (I < 0) of
        true -> nil;
        false ->
            Typ = al_at(S, I),
            case (Typ =:= 0) of
                true -> tls_inner(S, al_wrap((I - 1)));
                false -> case ((I =< 16384) andalso
                    ((Typ =:= 23) orelse ((I > 0) andalso ((Typ =:= 21) orelse (Typ =:= 22))))) of
                    true -> al_cons(Typ, al_sub(S, 0, I));
                    false -> nil
                end
            end
    end.

%% Authenticate exactly one encrypted application-epoch record, keeping its type visible.
% !caps: !io
% -spec tls_record_read(integer(), grpctlsdir(), integer()) -> {integer(), string()} | nil.
tls_record_read(Fd, D, Until) ->
    Header = case al_truthy(tls_dir_live(D)) of
        true -> tls_read_exact(Fd, 5, Until, nil);
        false -> nil
    end,
    case ((Header =:= nil orelse Header =:= []) orelse
        (not (al_at(Header, 0) =:= 23)) orelse
        (not (acr_grpc_codec:rd_u16(Header, 1) =:= 771))) of
        true -> nil;
        false ->
            N = acr_grpc_codec:rd_u16(Header, 3),
            Wire = case ((N >= 17) andalso (N =< 16640)) of
                true -> tls_read_exact(Fd, N, Until, nil);
                false -> nil
            end,
            Key = grpctlsdir_key(D),
            Nonce = tls_dir_nonce(D),
            Inner = case (Wire =:= nil orelse Wire =:= []) of
                true -> nil;
                false -> case (al_len(Key) =:= 16) of
                    true -> acr_tls:aes128_gcm_decrypt(Key, Nonce, Header, Wire);
                    false -> acr_tls:aead_decrypt(Key, Nonce, Header, Wire)
                end
            end,
            case (Inner =:= nil orelse Inner =:= []) of
                true -> nil;
                false -> tls_inner(Inner, al_wrap((al_len(Inner) - 1)))
            end
    end.

%% Skip length-prefixed NewSessionTicket extensions, rejecting any truncated extension.
% local
% -spec tls_ticket_extensions(string(), integer(), integer()) -> boolean().
tls_ticket_extensions(Msg, Off, End) ->
    case (Off =:= End) of
        true -> true;
        false -> case (al_wrap((Off + 4)) > End) of
            true -> nil;
            false -> tls_ticket_extensions(
                Msg,
                al_wrap((al_wrap((Off + 4)) + acr_grpc_codec:rd_u16(Msg, al_wrap((Off + 2))))),
                End
            )
        end
    end.

%% Tickets are deliberately not cached, but must still have well-formed vectors.
% -spec tls_ticket_ok(string()) -> boolean().
tls_ticket_ok(Msg) ->
    End = al_len(Msg),
    case (End >= 17) of
        true ->
            begin
                Ticket = al_wrap((13 + al_at(Msg, 12))),
                case (al_wrap((Ticket + 2)) =< End) of
                    true ->
                        begin
                            N = acr_grpc_codec:rd_u16(Msg, Ticket),
                            Ext = al_wrap((al_wrap((Ticket + 2)) + N)),
                            case (N > 0) of
                                true ->
                                    case (al_wrap((Ext + 2)) =< End) of
                                        true ->
                                            case (al_wrap((al_wrap((Ext + 2)) + acr_grpc_codec:rd_u16(Msg, Ext))) =:= End) of
                                                true ->
                                                    tls_ticket_extensions(Msg, al_wrap((Ext + 2)), End);
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end
                        end;
                    false -> nil
                end
            end;
        false -> nil
    end.

make_grpctlspost(Parts, Have, Need) -> #grpctlspost{parts = Parts, have = Have, need = Need}.
grpctlspost_p(X) -> is_record(X, grpctlspost).
grpctlspost_parts(#grpctlspost{parts = Val}) -> Val.
grpctlspost_with_parts(Rec, Val) -> Rec#grpctlspost{parts = Val}.
grpctlspost_have(#grpctlspost{have = Val}) -> Val.
grpctlspost_with_have(Rec, Val) -> Rec#grpctlspost{have = Val}.
grpctlspost_need(#grpctlspost{need = Val}) -> Val.
grpctlspost_with_need(Rec, Val) -> Rec#grpctlspost{need = Val}.

%% Monitor an actor-backed transport's reader so a blocked read wakes if it exits.
% !caps: !actors
% -spec tr_watch(acr_h2:h2transport()) -> boolean().
tr_watch(Tr) ->
    case Tr of
        _ -> erlang:monitor(process, reader),
        true;
        _ -> nil
    end.

%% Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error.
% !caps: (!io !actors)
% -spec tr_read(acr_h2:h2transport(), integer()) -> string() | nil.
tr_read(Tr, MaxBytes) ->
    case Tr of
        _ -> acr_net:acr_tcp_read_opt(fd, MaxBytes, -1);
        _ -> Me = self(),
        (reader ! acr_h2:h2trread(Me, MaxBytes, -1)),
        receive
            _ ->
                case (from =:= reader) of
                    true -> data;
                    false -> error(invalid_message)
                end;
            [down, P, _] ->
                case (P =:= reader) of
                    true -> nil;
                    false -> error(invalid_message)
                end
        end;
        _ -> nil
    end.

%% Write all bytes under one budget, treating a full writer mailbox as a transport failure.
% !caps: (!io !actors !try)
% -spec tr_write_all(acr_h2:h2transport(), string(), integer()) -> boolean().
tr_write_all(Tr, Data, Tmo) ->
    case Tr of
        _ -> W = acr_net:acr_tcp_write_opt(fd, Data, Tmo),
        ((not (W =:= nil orelse W =:= [])) andalso (W >= al_len(Data)));
        _ -> Me = self(),
        case al_truthy(grpc_send(writer, acr_h2:h2trwrite(Me, Data, Tmo))) of
            true ->
                begin
                    W_1 = receive
                        _ ->
                            case (from =:= writer) of
                                true -> wrote;
                                false -> error(invalid_message)
                            end
                    after Tmo ->
                        nil
                    end,
                    ((not (W_1 =:= nil orelse W_1 =:= [])) andalso (W_1 >= al_len(Data)))
                end;
            false -> nil
        end;
        _ -> nil
    end.

%% Close the transport and report success only when its socket closure is confirmed.
% !caps: (!io !actors !try)
% -spec tr_close(acr_h2:h2transport()) -> boolean().
tr_close(Tr) ->
    case Tr of
        _ -> acr_net:acr_tcp_close(fd);
        _ -> Me = self(),
        Ok = case al_truthy(grpc_send(writer, acr_h2:h2trclose(Me))) of
            true ->
                receive
                    _ ->
                        case (from =:= writer) of
                            true -> res;
                            false -> error(invalid_message)
                        end
                after 5000 ->
                    nil
                end;
            false -> nil
        end,
        grpc_send(reader, acr_h2:h2trclose(Me)),
        Ok;
        _ -> nil
    end.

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

