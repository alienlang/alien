% [Alien pure view (erlang) | 34 fns, 3 structs | 21 effectful]
% effects: spawn=2
-module(acr_grpc_tls).
-export([grpc_send/2, tls_until/1, tls_left/1, tls_dir_live/1, tls_dir_next/1, tls_dir_rotate/1, tls_record_write/5, tls_write_update/4, tls_record_read/4, tls_ticket_ok/1, tr_watch/1, tr_read/2, tr_write_all/3, tr_close/1, tls_split/1]).

%% A single TLS application direction; each actor owns its non-moving SecretSlots (zero GC key copies) and sequence.
-record(grpctlsdir, {secret, key, iv, seq_hi, seq_lo, cipher, key_slot, sec_slot}).

%% A bounded in-progress post-handshake message, with fragments held newest first.
-record(grpctlspost, {parts, have, need}).

%% Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol: an explicit
%% KeyUpdate, or the reader's report that the peer requested one.
%% -type grpctlsctl() :: {grpctlskeyupdate, boolean()} | {grpctlspeerupdated}.

% module acr_grpc_tls

%% Catch mailbox-full errors on control paths that must still release ownership.
% !caps: (!actors !try)
% -spec grpc_send(pid(), M) -> boolean().
grpc_send(To, Msg) ->
    R = al_try(fun() -> (To ! Msg),
    true end),
    ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)).

make_grpctlsdir(Secret, Key, Iv, SeqHi, SeqLo, Cipher, KeySlot, SecSlot) -> #grpctlsdir{secret = Secret, key = Key, iv = Iv, seq_hi = SeqHi, seq_lo = SeqLo, cipher = Cipher, key_slot = KeySlot, sec_slot = SecSlot}.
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
grpctlsdir_cipher(#grpctlsdir{cipher = Val}) -> Val.
grpctlsdir_with_cipher(Rec, Val) -> Rec#grpctlsdir{cipher = Val}.
grpctlsdir_key_slot(#grpctlsdir{key_slot = Val}) -> Val.
grpctlsdir_with_key_slot(Rec, Val) -> Rec#grpctlsdir{key_slot = Val}.
grpctlsdir_sec_slot(#grpctlsdir{sec_slot = Val}) -> Val.
grpctlsdir_with_sec_slot(Rec, Val) -> Rec#grpctlsdir{sec_slot = Val}.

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

%% Compare sequence limbs directly so an out-of-budget count cannot wrap a fixnum.
% local
% -spec tls_dir_count_ge(grpctlsdir(), integer()) -> boolean().
tls_dir_count_ge(D, N) ->
    Hi = (N bsr 32),
    ((grpctlsdir_seq_hi(D) > Hi) orelse
        ((grpctlsdir_seq_hi(D) =:= Hi) andalso (grpctlsdir_seq_lo(D) >= (N band 4294967295)))).

%% Effective key-length tag of a direction for RFC 8446 5.5 record budgets.
% local
% -spec tls_dir_klen(grpctlsdir()) -> integer().
tls_dir_klen(D) ->
    case (grpctlsdir_key_slot(D) > 0) of
        true -> acr_tls_pqc:tls_slot_klen_tag(grpctlsdir_cipher(D));
        false -> al_len(grpctlsdir_key(D))
    end.

%% Wipe a direction's SecretSlots deterministically on actor exit/teardown.
% local
% -spec tls_dir_wipe_bang(grpctlsdir()) -> boolean().
tls_dir_wipe_bang(D) ->
    acr_tls_pqc:tls_slot_wipe_all_bang(grpctlsdir_key_slot(D), grpctlsdir_sec_slot(D), 0, 0).

%% The next record of a sending direction must be a KeyUpdate (RFC 8446 5.5 budget of tls/acr-tls-record-limit).
% local
% -spec tls_dir_tx_full(grpctlsdir()) -> boolean().
tls_dir_tx_full(D) ->
    tls_dir_count_ge(D, al_wrap((acr_tls:acr_tls_record_limit(tls_dir_klen(D), nil) - 1))).

%% Advance after exactly one successfully authenticated or transmitted record.
% -spec tls_dir_next(grpctlsdir()) -> grpctlsdir().
tls_dir_next(D) ->
    Lo = al_wrap((grpctlsdir_seq_lo(D) + 1)),
    case (Lo > 4294967295) of
        true -> grpctlsdir_with_seq_hi(grpctlsdir_with_seq_lo(D, 0), al_wrap((grpctlsdir_seq_hi(D) + 1)));
        false -> grpctlsdir_with_seq_lo(D, Lo)
    end.

%% KeyUpdate installs the next traffic secret directly SecretSlot -> SecretSlot (wiping old slots) and restarts at seq 0.
% -spec tls_dir_rotate(grpctlsdir()) -> grpctlsdir().
tls_dir_rotate(D) ->
    case (grpctlsdir_sec_slot(D) > 0) of
        true ->
            Nx = acr_tls_pqc:tls_slot_next_traffic(
                grpctlsdir_cipher(D),
                grpctlsdir_sec_slot(D),
                grpctlsdir_key_slot(D)
            ),
            make_grpctlsdir("", "", al_at(Nx, 2), 0, 0, grpctlsdir_cipher(D), al_at(Nx, 1), al_at(Nx, 0));
        false ->
            Nx_1 = acr_tls_pqc:tls_next_traffic(grpctlsdir_secret(D), grpctlsdir_key(D)),
            make_grpctlsdir(al_at(Nx_1, 0), al_at(Nx_1, 1), al_at(Nx_1, 2), 0, 0, grpctlsdir_cipher(D), 0, 0)
    end.

%% XOR the TLS static IV and padded sequence number into sb without secret-indexed table lookups.
% local
% !unique: Sb: !strbuf
% -spec tls_nonce_xor(string(), string(), integer(), strbuf()) -> string().
tls_nonce_xor(Iv, Seq, I, Sb) ->
    case (I >= 12) of
        true -> strbuf_to_str(Sb);
        false ->
            tls_nonce_xor(
                Iv,
                Seq,
                al_wrap((I + 1)),
                strbuf_push_byte_bang(Sb, (al_at(Iv, I) bxor al_at(Seq, I)))
            )
    end.

%% Derive the nonce from the current direction's record sequence.
% local
% -spec tls_dir_nonce(grpctlsdir()) -> string().
tls_dir_nonce(D) ->
    tls_nonce_xor(
        grpctlsdir_iv(D),
        (acr_grpc_codec:u32_be(0) ++ acr_grpc_codec:u32_be(grpctlsdir_seq_hi(D)) ++ acr_grpc_codec:u32_be(grpctlsdir_seq_lo(D))),
        0,
        strbuf_new(12)
    ).

%% Encrypt one TLSInnerPlaintext using the negotiated cipher's SecretSlot (or legacy key) and outer header as AAD.
% !caps: !io
% -spec tls_record_write(integer(), grpctlsdir(), integer(), string(), integer()) -> boolean().
tls_record_write(Fd, D, Typ, Body, Until) ->
    case ((not al_truthy(tls_dir_live(D))) orelse
        al_truthy(tls_dir_count_ge(D, acr_tls:acr_tls_record_limit(tls_dir_klen(D), nil)))) of
        true -> nil;
        false ->
            Nonce = tls_dir_nonce(D),
            Header = (bytes_byte(23) ++ acr_grpc_codec:u16_be(771) ++ acr_grpc_codec:u16_be(al_wrap((al_len(Body) + 17)))),
            Inner = (Body ++ bytes_byte(Typ)),
            Ct = case (grpctlsdir_key_slot(D) > 0) of
                true -> acr_tls_pqc:tls_slot_seal(grpctlsdir_cipher(D), grpctlsdir_key_slot(D), Nonce, Header, Inner);
                false -> acr_tls_pqc:tls_record_seal(grpctlsdir_key(D), Nonce, Header, Inner)
            end,
            Wire = (Header ++ Ct),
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

%% Read-ahead chunk: the largest read acr-tcp-read serves from its stack buffer (larger reads map and unmap a
%% temporary buffer every call).
% local
% -spec tls_read_chunk() -> integer().
tls_read_chunk() ->
    4096.

%% Read chunks under one absolute deadline until have + the chunks (newest first) reach n bytes, then join them
%% once; nil on EOF, error or deadline.
% local
% !caps: !io
% -spec tls_fill_loop(integer(), integer(), integer(), integer(), list(string())) -> string() | nil.
tls_fill_loop(Fd, Have, N, Until, Acc) ->
    case (Have >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Left = tls_left(Until),
            C = case (Left =:= 0) of
                true -> nil;
                false -> acr_net:acr_tcp_read_opt(Fd, tls_read_chunk(), Left)
            end,
            case ((C =:= nil orelse C =:= []) orelse (al_len(C) =:= 0)) of
                true -> nil;
                false -> tls_fill_loop(Fd, al_wrap((Have + al_len(C))), N, Until, al_cons(C, Acc))
            end
    end.

%% Buffered input raw extended to at least n bytes. Each socket read asks for a whole chunk, so a small record
%% (or several queued ones) costs one read instead of two.
% local
% !caps: !io
% -spec tls_fill(integer(), string(), integer(), integer()) -> string() | nil.
tls_fill(Fd, Raw, N, Until) ->
    case (al_len(Raw) >= N) of
        true -> Raw;
        false -> tls_fill_loop(Fd, al_len(Raw), N, Until, [Raw])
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

%% Authenticate exactly one encrypted application-epoch record from buffered input raw (read ahead as
%% needed), returning its (type . content) and the unconsumed input, or nil.
% !caps: !io
% -spec tls_record_read(integer(), grpctlsdir(), string(), integer()) -> {{integer(), string()}, string()} | nil.
tls_record_read(Fd, D, Raw, Until) ->
    Buf = case (al_truthy(tls_dir_live(D)) andalso
        (not al_truthy(tls_dir_count_ge(D, acr_tls:acr_tls_record_limit(tls_dir_klen(D), true))))) of
        true -> tls_fill(Fd, Raw, 5, Until);
        false -> nil
    end,
    case ((Buf =:= nil orelse Buf =:= []) orelse
        (not (al_at(Buf, 0) =:= 23)) orelse
        (not (acr_grpc_codec:rd_u16(Buf, 1) =:= 771))) of
        true -> nil;
        false ->
            N = acr_grpc_codec:rd_u16(Buf, 3),
            All = case ((N >= 17) andalso (N =< 16640)) of
                true -> tls_fill(Fd, Buf, al_wrap((5 + N)), Until);
                false -> nil
            end,
            case (All =:= nil orelse All =:= []) of
                true -> nil;
                false ->
                    Header = al_sub(All, 0, 5),
                    Wire = al_sub(All, 5, al_wrap((5 + N))),
                    Nonce = tls_dir_nonce(D),
                    Inner = case (grpctlsdir_key_slot(D) > 0) of
                        true -> acr_tls_pqc:tls_slot_open(grpctlsdir_cipher(D), grpctlsdir_key_slot(D), Nonce, Header, Wire);
                        false -> acr_tls_pqc:tls_record_open(grpctlsdir_key(D), Nonce, Header, Wire)
                    end,
                    Rec = case (Inner =:= nil orelse Inner =:= []) of
                        true -> nil;
                        false -> tls_inner(Inner, al_wrap((al_len(Inner) - 1)))
                    end,
                    case (Rec =:= nil orelse Rec =:= []) of
                        true -> nil;
                        false -> al_cons(Rec, al_sub(All, al_wrap((5 + N)), al_len(All)))
                    end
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

%% Give each authenticated requested KeyUpdate priority over the next application record.
% local
% !caps: (!io !actors)
% -spec tls_write_owed(integer(), grpctlsdir(), integer()) -> grpctlsdir() | nil.
tls_write_owed(Fd, D, Until) ->
    receive
        {grpctlspeerupdated} -> Next = tls_write_update(Fd, D, nil, Until),
        Res = case (Next =:= nil orelse Next =:= []) of
            true -> nil;
            false -> tls_write_owed(Fd, Next, Until)
        end,
        case ((not (Next =:= nil orelse Next =:= [])) andalso (Res =:= nil orelse Res =:= [])) of
            true -> tls_dir_wipe_bang(Next);
            false -> nil
        end,
        Res
    after 0 ->
        D
    end.

%% Chunk a transport write into TLS records, sharing the same deadline throughout, and rotate with an unrequested
%% KeyUpdate before a key reaches its record budget; wipe any rotated slots before returning nil on failure.
% local
% !caps: (!io !actors)
% -spec tls_write_data(integer(), grpctlsdir(), string(), integer(), integer()) -> grpctlsdir() | nil.
tls_write_data(Fd, D, Data, Off, Until) ->
    case (Off =:= al_len(Data)) of
        true -> D;
        false ->
            End = acr_grpc_codec:imin(al_len(Data), al_wrap((Off + 16384))),
            Owed = tls_write_owed(Fd, D, Until),
            Ready = case ((Owed =:= nil orelse Owed =:= []) orelse (not al_truthy(tls_dir_tx_full(Owed)))) of
                true -> Owed;
                false ->
                    R = tls_write_update(Fd, Owed, nil, Until),
                    case (R =:= nil orelse R =:= []) of
                        true ->
                            tls_dir_wipe_bang(Owed),
                            nil;
                        false -> R
                    end
            end,
            case (Ready =:= nil orelse Ready =:= []) of
                true -> nil;
                false ->
                    case (not al_truthy(tls_record_write(Fd, Ready, 23, al_sub(Data, Off, End), Until))) of
                        true ->
                            tls_dir_wipe_bang(Ready),
                            nil;
                        false ->
                            Res = tls_write_data(Fd, tls_dir_next(Ready), Data, End, Until),
                            case (Res =:= nil orelse Res =:= []) of
                                true ->
                                    tls_dir_wipe_bang(Ready),
                                    nil;
                                false -> Res
                            end
                    end
            end
    end.

%% Serialize all writes and close_notify. A failed or partial record write closes the socket
%% without attempting another encrypted record at that record number.
% local
% !caps: (!io !actors !try)
% -spec tls_writer_loop(integer(), grpctlsdir() | nil, boolean()) -> atom().
tls_writer_loop(Fd, D, Closed) ->
    Me = self(),
    receive
        _ -> Next = case (D =:= nil orelse D =:= []) of
            true -> nil;
            false -> tls_write_data(Fd, D, data, 0, tls_until(ms))
        end,
        _W = case ((not (D =:= nil orelse D =:= [])) andalso (Next =:= nil orelse Next =:= [])) of
            true -> tls_dir_wipe_bang(D);
            false -> nil
        end,
        Done = case ((D =:= nil orelse D =:= []) orelse (not (Next =:= nil orelse Next =:= []))) of
            true -> Closed;
            false -> acr_net:acr_tcp_close(Fd)
        end,
        case al_truthy(grpc_send(
            reply,
            acr_h2:h2trwriteres(
                Me,
                case (Next =:= nil orelse Next =:= []) of
                    true -> nil;
                    false -> al_len(data)
                end
            )
        )) of
            true -> tls_writer_loop(Fd, Next, Done);
            false ->
                case (Next =:= nil orelse Next =:= []) of
                    true -> nil;
                    false ->
                        tls_dir_wipe_bang(Next),
                        acr_net:acr_tcp_close(Fd)
                end,
                'reply-failed'
        end;
        {grpctlskeyupdate, Request} -> tls_writer_update(Fd, D, Closed, Request);
        {grpctlspeerupdated} -> tls_writer_update(Fd, D, Closed, nil);
        _ -> grpc_send(reply, acr_h2:h2trreadres(Me, nil)),
        tls_writer_loop(Fd, D, Closed);
        _ -> Done_1 = case (D =:= nil orelse D =:= []) of
            true -> Closed;
            false ->
                tls_record_write(Fd, D, 21, acr_grpc_codec:u16_be(256), tls_until(500)),
                tls_dir_wipe_bang(D),
                acr_net:acr_tcp_close(Fd)
        end,
        grpc_send(reply, acr_h2:h2trcloseres(Me, Done_1)),
        case al_truthy(Done_1) of
            true -> closed;
            false -> error("TLS socket close unconfirmed")
        end;
        _ -> tls_writer_loop(Fd, D, Closed)
    end.

%% An explicit or peer-requested update follows the same failure-to-close rule as application writes.
% local
% !caps: (!io !actors !try)
% -spec tls_writer_update(integer(), grpctlsdir() | nil, boolean(), boolean()) -> atom().
tls_writer_update(Fd, D, Closed, Request) ->
    case (D =:= nil orelse D =:= []) of
        true -> tls_writer_loop(Fd, nil, Closed);
        false ->
            Next = tls_write_update(Fd, D, Request, tls_until(1500)),
            case (Next =:= nil orelse Next =:= []) of
                true -> tls_dir_wipe_bang(D);
                false -> nil
            end,
            tls_writer_loop(
                Fd,
                Next,
                case (Next =:= nil orelse Next =:= []) of
                    true -> acr_net:acr_tcp_close(Fd);
                    false -> nil
                end
            )
    end.

%% Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
%% queues exactly one write notification for each update_requested, never for an unrequested update.
% local
% !caps: (!actors !try)
% -spec tls_post_read(grpctlsdir(), string(), integer(), grpctlspost(), boolean(), pid()) -> {grpctlsdir(), grpctlspost()} | nil.
tls_post_read(D, Body, Off, P, Client, Writer) ->
    case (Off =:= al_len(Body)) of
        true -> al_cons(D, P);
        false ->
            Have = grpctlspost_have(P),
            Need = grpctlspost_need(P),
            N = acr_grpc_codec:imin(al_wrap((Need - Have)), al_wrap((al_len(Body) - Off))),
            End = al_wrap((Off + N)),
            Parts = al_cons(al_sub(Body, Off, End), grpctlspost_parts(P)),
            Total = al_wrap((Have + N)),
            case (Total < Need) of
                true -> al_cons(D, make_grpctlspost(Parts, Total, Need));
                false -> case (Need =:= 4) of
                    true -> Hdr = bytes_concat(lists:reverse(Parts)),
                    Typ = al_at(Hdr, 0),
                    Size = al_wrap((4 + (acr_grpc_codec:rd_u32(Hdr, 0) band 16777215))),
                    case ((al_truthy(Client) andalso (Typ =:= 4) andalso (Size >= 17) andalso (Size =< 131850)) orelse
                        ((Typ =:= 24) andalso (Size =:= 5))) of
                        true -> tls_post_read(D, Body, End, make_grpctlspost([Hdr], 4, Size), Client, Writer);
                        false -> nil
                    end;
                    false -> Msg = bytes_concat(lists:reverse(Parts)),
                    Empty = make_grpctlspost(nil, 0, 4),
                    case (al_at(Msg, 0) =:= 4) of
                        true ->
                            case al_truthy(tls_ticket_ok(Msg)) of
                                true -> tls_post_read(D, Body, End, Empty, Client, Writer);
                                false -> nil
                            end;
                        false ->
                            Request = al_at(Msg, 4),
                            case ((End =:= al_len(Body)) andalso
                                (Request =< 1) andalso
                                ((Request =:= 0) orelse al_truthy(grpc_send(Writer, {grpctlspeerupdated})))) of
                                true -> al_cons(tls_dir_rotate(D), Empty);
                                false -> nil
                            end
                    end
                end
            end
    end.

%% Read through post-handshake records while reporting updates immediately, even without HTTP/2 data.
%% Returns the next read epoch, the application data and the input read ahead past it.
% local
% !caps: (!io !actors !try)
% -spec tls_read_data(integer(), grpctlsdir(), string(), boolean(), pid(), integer(), grpctlspost(), integer()) -> {grpctlsdir(), string(), string()} | nil.
tls_read_data(Fd, D, Raw, Client, Writer, Until, P, Budget) ->
    Rr = case (Budget > 0) of
        true -> tls_record_read(Fd, D, Raw, Until);
        false -> nil
    end,
    case (Rr =:= nil orelse Rr =:= []) of
        true -> nil;
        false ->
            Next = tls_dir_next(D),
            Typ = al_car(al_car(Rr)),
            Body = al_cdr(al_car(Rr)),
            Rest = al_cdr(Rr),
            case (Typ =:= 22) of
                true -> Up = tls_post_read(Next, Body, 0, P, Client, Writer),
                case (Up =:= nil orelse Up =:= []) of
                    true -> nil;
                    false ->
                        R2 = tls_read_data(Fd, al_car(Up), Rest, Client, Writer, Until, al_cdr(Up), al_wrap((Budget - 1))),
                        case (R2 =:= nil orelse R2 =:= []) of
                            true ->
                                tls_dir_wipe_bang(al_car(Up)),
                                nil;
                            false -> R2
                        end
                end;
                false -> case (not (grpctlspost_have(P) =:= 0)) of
                    true -> nil;
                    false -> case ((Typ =:= 23) andalso (al_len(Body) > 0)) of
                        true -> al_vec([Next, Body, Rest]);
                        false -> case (Typ =:= 23) of
                            true -> tls_read_data(Fd, Next, Rest, Client, Writer, Until, P, al_wrap((Budget - 1)));
                            false -> case (Body =:= acr_grpc_codec:u16_be(256)) of
                                true -> al_vec([Next, "", Rest]);
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor. buf holds
%% decrypted bytes not yet delivered, raw the ciphertext read ahead.
% local
% !caps: (!io !actors !try)
% -spec tls_reader_loop(integer(), grpctlsdir(), string(), string(), boolean(), pid()) -> atom().
tls_reader_loop(Fd, D, Buf, Raw, Client, Writer) ->
    Me = self(),
    receive
        _ -> R = case (al_len(Buf) > 0) of
            true -> al_vec([D, Buf, Raw]);
            false -> tls_read_data(Fd, D, Raw, Client, Writer, tls_until(ms), make_grpctlspost(nil, 0, 4), 32)
        end,
        case ((R =:= nil orelse R =:= []) orelse (al_len(al_at(R, 1)) =:= 0)) of
            true ->
                tls_dir_wipe_bang(D),
                case (R =:= nil orelse R =:= []) of
                    true -> acr_net:acr_tcp_close(Fd);
                    false -> nil
                end,
                grpc_send(
                    reply,
                    acr_h2:h2trreadres(
                        Me,
                        case (R =:= nil orelse R =:= []) of
                            true -> nil;
                            false -> ""
                        end
                    )
                ),
                'input-ended';
            false ->
                Data = al_at(R, 1),
                N = al_len(Data),
                Take = case ('max-bytes' > 0) of
                    true -> acr_grpc_codec:imin(N, 'max-bytes');
                    false -> N
                end,
                case al_truthy(grpc_send(reply, acr_h2:h2trreadres(Me, al_sub(Data, 0, Take)))) of
                    true -> tls_reader_loop(Fd, al_at(R, 0), al_sub(Data, Take, N), al_at(R, 2), Client, Writer);
                    false ->
                        tls_dir_wipe_bang(al_at(R, 0)),
                        'reply-failed'
                end
        end;
        _ -> tls_dir_wipe_bang(D),
        grpc_send(reply, acr_h2:h2trcloseres(Me, true)),
        closed;
        _ -> grpc_send(reply, acr_h2:h2trwriteres(Me, nil)),
        tls_reader_loop(Fd, D, Buf, Raw, Client, Writer);
        _ -> tls_reader_loop(Fd, D, Buf, Raw, Client, Writer)
    end.

%% Publish a transport only after both actors have started. Partial startup closes the owned socket and
%% terminates the unpublished writer, which cannot have received a write request yet.
% local
% !caps: (!io !actors !try)
% -spec tls_start_split(integer(), grpctlsdir(), grpctlsdir(), string(), boolean()) -> a__p().
tls_start_split(Fd, Out, In, Raw, Client) ->
    Result_1 = begin
        W = al_try(fun() -> spawn(fun() -> al_apply(fun() -> tls_writer_loop(Fd, Out, nil) end, nil) end) end),
        case (not ((is_tuple(W) andalso element(1, W) =:= al_vec) andalso (al_at(W, 0) =:= ok))) of
            true ->
                tls_dir_wipe_bang(Out),
                tls_dir_wipe_bang(In),
                acr_net:acr_tcp_close(Fd),
                nil;
            false ->
                WCtl = al_at(W, 1),
                WCmd = al_at(W, 1),
                R = al_try(fun() -> spawn(fun() -> al_apply(fun() -> tls_reader_loop(Fd, In, "", Raw, Client, WCtl) end, nil) end) end),
                case (not ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok))) of
                    true ->
                        tls_dir_wipe_bang(Out),
                        tls_dir_wipe_bang(In),
                        acr_net:acr_tcp_close(Fd),
                        acr_supervisor:exit_actor(WCmd, kill),
                        nil;
                    false -> al_cons(acr_h2:h2actortransport(al_at(R, 1), WCmd), WCtl)
                end
        end
    end,
    al_assert(al_truthy(pair('h2/h2transport', pid(grpctlsctl))), "ensures"),
    Result_1.

%% Split a handshaken connection into disjoint read/write state, consuming it through the one-shot
%% acr-tls-handoff: afterwards neither conn nor any copy of it can read or write, and a second split of the same
%% connection returns nil. The reader starts with the ciphertext conn had already read ahead. TLSConnection carries
%% two Word64 structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
% !caps: (!io !actors !try)
% -spec tls_split(acr_tls:tlsconnection()) -> a__p().
tls_split(Conn) ->
    Result_1 = begin
        Owned = acr_tls:acr_tls_handoff(Conn),
        case (Owned =:= nil orelse Owned =:= []) of
            true -> nil;
            false ->
                case Owned of
                    _ -> Sl = acr_tls:acr_tls_dir_slots(Owned),
                    C = make_grpctlsdir(cs, ck, ci, al_at(cq, 1), al_at(cq, 2), al_at(Sl, 0), al_at(Sl, 1), al_at(Sl, 3)),
                    S = make_grpctlsdir(ss, sk, si, al_at(sq, 1), al_at(sq, 2), al_at(Sl, 0), al_at(Sl, 2), al_at(Sl, 4)),
                    Raw = acr_tls:acr_tls_read_ahead(Owned),
                    Out = case al_truthy(client) of
                        true -> C;
                        false -> S
                    end,
                    In = case al_truthy(client) of
                        true -> S;
                        false -> C
                    end,
                    Ready = case al_truthy(acr_tls:acr_tls_update_owed(Owned)) of
                        true -> tls_write_update(fd, Out, nil, tls_until(1500));
                        false -> Out
                    end,
                    case (Ready =:= nil orelse Ready =:= []) of
                        true ->
                            tls_dir_wipe_bang(Out),
                            tls_dir_wipe_bang(In),
                            acr_net:acr_tcp_close(fd),
                            nil;
                        false -> tls_start_split(fd, Ready, In, Raw, client)
                    end;
                    _ -> nil
                end
        end
    end,
    al_assert(al_truthy(pair('h2/h2transport', pid(grpctlsctl))), "ensures"),
    Result_1.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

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

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

