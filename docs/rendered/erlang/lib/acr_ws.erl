% [Alien pure view (erlang) | 151 fns, 21 structs | 73 effectful]
% effects: spawn=9
-module(acr_ws).
-export([acr_ws_sha1/1, acr_ws_base64_encode/1, acr_ws_accept_key/1, acr_ws_rand_bytes/1, acr_ws_default_opts/0, acr_ws_upgrade/2, acr_ws_connect_opts/4, acr_ws_connect/3, acr_ws_send_text/2, acr_ws_send_binary/2, acr_ws_send_fragment/4, acr_ws_ping/2, acr_ws_recv_timeout/2, acr_ws_recv/1, acr_ws_close/3, acr_ws_serve_opts/3, acr_ws_serve/2, acr_ws_port/1, acr_ws_stop/1, acr_wss_connect_pinned/5, acr_wss_connect_ca/6, acr_wss_serve_opts/5, acr_wss_serve/4]).

%% Configuration options for WebSocket servers, upgrades, and clients.
%% max-frame-bytes caps both single frames and reassembled fragmented messages (default 4 MiB).
-record(wsopts, {max_frame_bytes, read_timeout_ms, write_timeout_ms, accept_poll_ms}).

%% Full-duplex-safe actor-native WebSocket connection handle.
%% Dedicated writer and reader actors serialize concurrent sends and buffered reads across green actors.
-record(wsconn, {fd, is_client, max_frame_bytes, timeout_ms, writer, reader, path, headers}).

%% Decoded WebSocket message returned by acr-ws-recv / acr-ws-recv-timeout.
%% kind is one of 'text, 'binary, 'pong, 'close, or 'error; code is status code (0 for data/pong).
-record(wsmessage, {kind, data, code}).

%% Running supervised WebSocket server handle.
-record(wsserver, {lfd, port, sup, reaper}).

%% Tracked resource record for one active server connection actor.
-record(wsconntrack, {cfd, writer, reader}).

%% Actors the reaper killed and still owes a 'down notice, kept one map per protocol so every
%% tracked handle keeps its own invariant message type.
-record(wspendingdowns, {conns, writers, readers}).

%% Outcome of one ws-read-message-loop invocation: decoded message, leftover buf, and terminal flag.
-record(wsreadstep, {msg, next_buf, terminal}).

%% WSS reader buffering state: plaintext buf from off, unjoined chunks (newest first) with their byte
%% count, bytes needed for progress, fragmented-message reassembly, pump EOF / terminal flags, and the
%% auto-Pong window: whether a Pong awaits the writer's acknowledgement, and the latest unanswered Ping.
-record(wssrd, {buf, off, pend, pend_len, need, frag_op, frag_len, frag_parts, frag_count, eof, closed, pong_out, pong_pend}).

%% One reader step: the updated buffering state and the message to deliver (nil on timeout or EOF).
-record(wssrdout, {st, msg}).

%% Control messages accepted by a lib/acr_supervisor.aln supervisor handle.
%% -type wssupcmd() :: acr_supervisor:supctl().

%% Notices a supervisor sends back to a reply-to handle, for example (list 'sup-stopped supervisor).
%% -type wssupnotice() :: acr_supervisor:supnotice().

%% Replies an actor owning a WsConn receives from the connection's dedicated writer and reader actors.
%% -type wsconnreply() :: wswriterreply() | wsreaderreply().

%% Messages sent to a connection's dedicated writer actor.
%% -type wswritercmd() :: {wswriteframe, pid(), integer(), boolean(), string()} | {wswriteclose, pid(), integer(), string(), boolean()} | {wswriterstop, pid()} | {wswritekeyupdate}.

%% Reply from writer actor confirming whether the frame/close completed, tagged with writer pid.
%% -type wswriterreply() :: {wswriteack, pid(), boolean(), boolean()}.

%% Messages sent to a connection's dedicated reader actor.
%% WsReaderPumpData / WsReaderPumpEof carry decrypted plaintext from a WSS connection's TLS pump.
%% -type wsreadercmd() :: {wsreadmsg, pid(), integer()} | {wsreaderdrainclose, pid(), integer()} | {wsreaderstop, pid()} | {wsreaderpumpdata, string()} | {wsreaderpumpeof}.

%% Reply from reader actor carrying decoded message or nil on timeout/EOF, tagged with reader pid.
%% Callers drain stale answers and kill a reader that misses its deadline, so tags never go stale.
%% -type wsreaderreply() :: {wsreadans, pid(), wsmessage() | nil}.

%% Internal messages handled by the WebSocket server connection reaper actor.
%% -type wsreapermsg() :: {wsreaperaccept, integer()} | {wsreapertrack, pid(), pid(), pid()} | {wsreaperclosed, pid()} | {wsreaperstop, pid()}.

%% Reply from the reaper actor confirming shutdown, tagged with the reaper pid.
%% -type wsreaperreply() :: {wsreaperstopped, pid()}.

%% Result of reading one raw WebSocket frame from the buffered TCP stream.
%% -type wsframeres() :: {wsframeok, boolean(), integer(), integer(), boolean(), string(), string()} | {wsframeprotoerr, integer(), string(), string()} | {wsframetimeout} | {wsframeeof}.

%% Result of reading an HTTP Upgrade header block from a socket.
%% -type wshdrreadres() :: {wshdrok, string(), string()} | {wshdrerr, atom(), string()}.

%% Result of reading exact byte count from buffered TCP stream.
%% -type wsexactres() :: {wsexactok, string(), string()} | {wsexacttimeout} | {wsexacterr}.

%% Result of reading an HTTP Upgrade header block from a TLS stream; both carry the latest TLS state.
%% -type wsstlshdr() :: {wsstlshdrok, acr_tls:tlsconnection(), string(), string()} | {wsstlshdrerr, acr_tls:tlsconnection(), atom(), string()}.

%% Result of parsing one WebSocket frame from buffered plaintext: bytes still needed past the offset,
%% a complete frame and the bytes it used, or a protocol error with its close code.
%% -type wssparse() :: {wssparseneed, integer()} | {wssparseframe, boolean(), integer(), string(), integer()} | {wssparseerr, integer(), string()}.

%% Messages accepted by a WSS TLS pump actor: credits returned by the reader as it consumes chunks.
%% -type wsspumpcmd() :: {wsspumpcredit, integer()}.

% module acr_ws

make_wsopts(MaxFrameBytes, ReadTimeoutMs, WriteTimeoutMs, AcceptPollMs) -> #wsopts{max_frame_bytes = MaxFrameBytes, read_timeout_ms = ReadTimeoutMs, write_timeout_ms = WriteTimeoutMs, accept_poll_ms = AcceptPollMs}.
wsopts_p(X) -> is_record(X, wsopts).
wsopts_max_frame_bytes(#wsopts{max_frame_bytes = Val}) -> Val.
wsopts_with_max_frame_bytes(Rec, Val) -> Rec#wsopts{max_frame_bytes = Val}.
wsopts_read_timeout_ms(#wsopts{read_timeout_ms = Val}) -> Val.
wsopts_with_read_timeout_ms(Rec, Val) -> Rec#wsopts{read_timeout_ms = Val}.
wsopts_write_timeout_ms(#wsopts{write_timeout_ms = Val}) -> Val.
wsopts_with_write_timeout_ms(Rec, Val) -> Rec#wsopts{write_timeout_ms = Val}.
wsopts_accept_poll_ms(#wsopts{accept_poll_ms = Val}) -> Val.
wsopts_with_accept_poll_ms(Rec, Val) -> Rec#wsopts{accept_poll_ms = Val}.

make_wsconn(Fd, IsClient, MaxFrameBytes, TimeoutMs, Writer, Reader, Path, Headers) -> #wsconn{fd = Fd, is_client = IsClient, max_frame_bytes = MaxFrameBytes, timeout_ms = TimeoutMs, writer = Writer, reader = Reader, path = Path, headers = Headers}.
wsconn_p(X) -> is_record(X, wsconn).
wsconn_fd(#wsconn{fd = Val}) -> Val.
wsconn_with_fd(Rec, Val) -> Rec#wsconn{fd = Val}.
wsconn_is_client(#wsconn{is_client = Val}) -> Val.
wsconn_with_is_client(Rec, Val) -> Rec#wsconn{is_client = Val}.
wsconn_max_frame_bytes(#wsconn{max_frame_bytes = Val}) -> Val.
wsconn_with_max_frame_bytes(Rec, Val) -> Rec#wsconn{max_frame_bytes = Val}.
wsconn_timeout_ms(#wsconn{timeout_ms = Val}) -> Val.
wsconn_with_timeout_ms(Rec, Val) -> Rec#wsconn{timeout_ms = Val}.
wsconn_writer(#wsconn{writer = Val}) -> Val.
wsconn_with_writer(Rec, Val) -> Rec#wsconn{writer = Val}.
wsconn_reader(#wsconn{reader = Val}) -> Val.
wsconn_with_reader(Rec, Val) -> Rec#wsconn{reader = Val}.
wsconn_path(#wsconn{path = Val}) -> Val.
wsconn_with_path(Rec, Val) -> Rec#wsconn{path = Val}.
wsconn_headers(#wsconn{headers = Val}) -> Val.
wsconn_with_headers(Rec, Val) -> Rec#wsconn{headers = Val}.

make_wsmessage(Kind, Data, Code) -> #wsmessage{kind = Kind, data = Data, code = Code}.
wsmessage_p(X) -> is_record(X, wsmessage).
wsmessage_kind(#wsmessage{kind = Val}) -> Val.
wsmessage_with_kind(Rec, Val) -> Rec#wsmessage{kind = Val}.
wsmessage_data(#wsmessage{data = Val}) -> Val.
wsmessage_with_data(Rec, Val) -> Rec#wsmessage{data = Val}.
wsmessage_code(#wsmessage{code = Val}) -> Val.
wsmessage_with_code(Rec, Val) -> Rec#wsmessage{code = Val}.

make_wsserver(Lfd, Port, Sup, Reaper) -> #wsserver{lfd = Lfd, port = Port, sup = Sup, reaper = Reaper}.
wsserver_p(X) -> is_record(X, wsserver).
wsserver_lfd(#wsserver{lfd = Val}) -> Val.
wsserver_with_lfd(Rec, Val) -> Rec#wsserver{lfd = Val}.
wsserver_port(#wsserver{port = Val}) -> Val.
wsserver_with_port(Rec, Val) -> Rec#wsserver{port = Val}.
wsserver_sup(#wsserver{sup = Val}) -> Val.
wsserver_with_sup(Rec, Val) -> Rec#wsserver{sup = Val}.
wsserver_reaper(#wsserver{reaper = Val}) -> Val.
wsserver_with_reaper(Rec, Val) -> Rec#wsserver{reaper = Val}.

make_wsconntrack(Cfd, Writer, Reader) -> #wsconntrack{cfd = Cfd, writer = Writer, reader = Reader}.
wsconntrack_p(X) -> is_record(X, wsconntrack).
wsconntrack_cfd(#wsconntrack{cfd = Val}) -> Val.
wsconntrack_with_cfd(Rec, Val) -> Rec#wsconntrack{cfd = Val}.
wsconntrack_writer(#wsconntrack{writer = Val}) -> Val.
wsconntrack_with_writer(Rec, Val) -> Rec#wsconntrack{writer = Val}.
wsconntrack_reader(#wsconntrack{reader = Val}) -> Val.
wsconntrack_with_reader(Rec, Val) -> Rec#wsconntrack{reader = Val}.

make_wspendingdowns(Conns, Writers, Readers) -> #wspendingdowns{conns = Conns, writers = Writers, readers = Readers}.
wspendingdowns_p(X) -> is_record(X, wspendingdowns).
wspendingdowns_conns(#wspendingdowns{conns = Val}) -> Val.
wspendingdowns_with_conns(Rec, Val) -> Rec#wspendingdowns{conns = Val}.
wspendingdowns_writers(#wspendingdowns{writers = Val}) -> Val.
wspendingdowns_with_writers(Rec, Val) -> Rec#wspendingdowns{writers = Val}.
wspendingdowns_readers(#wspendingdowns{readers = Val}) -> Val.
wspendingdowns_with_readers(Rec, Val) -> Rec#wspendingdowns{readers = Val}.

make_wsreadstep(Msg, NextBuf, Terminal) -> #wsreadstep{msg = Msg, next_buf = NextBuf, terminal = Terminal}.
wsreadstep_p(X) -> is_record(X, wsreadstep).
wsreadstep_msg(#wsreadstep{msg = Val}) -> Val.
wsreadstep_with_msg(Rec, Val) -> Rec#wsreadstep{msg = Val}.
wsreadstep_next_buf(#wsreadstep{next_buf = Val}) -> Val.
wsreadstep_with_next_buf(Rec, Val) -> Rec#wsreadstep{next_buf = Val}.
wsreadstep_terminal(#wsreadstep{terminal = Val}) -> Val.
wsreadstep_with_terminal(Rec, Val) -> Rec#wsreadstep{terminal = Val}.

%% Mask a fixnum to unsigned 32 bits.
% local
% -spec u32(integer()) -> integer().
u32(X) ->
    (X band 4294967295).

%% Add two 32-bit words modulo 2^32.
% local
% -spec u32_plus_(integer(), integer()) -> integer().
u32_plus_(A, B) ->
    (al_wrap((A + B)) band 4294967295).

%% Overflow-safe 32-bit left rotation by n (1 <= n <= 31) within 61-bit signed fixnums.
% local
% -spec u32_rotl(integer(), integer()) -> integer().
u32_rotl(V, N) ->
    V32 = (V band 4294967295),
    Rshift = al_wrap((32 - N)),
    LoMask = al_wrap((al_wrap((1 bsl (Rshift band 63))) - 1)),
    (al_wrap(((V32 band LoMask) bsl (N band 63))) bor (V32 bsr (Rshift band 63))).

%% Encode an unsigned 32-bit word as 4 big-endian bytes.
% local
% -spec bytes_u32_be(integer()) -> string().
bytes_u32_be(V) ->
    (bytes_byte(((V bsr 24) band 255)) ++ bytes_byte(((V bsr 16) band 255)) ++ bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Encode an unsigned 16-bit word as 2 big-endian bytes.
% local
% -spec bytes_u16_be(integer()) -> string().
bytes_u16_be(V) ->
    (bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Read an unsigned 16-bit big-endian integer from s at byte offset i.
% local
% -spec u16_be_at(string(), integer()) -> integer().
u16_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 8)) bor al_at(S, al_wrap((I + 1)))).

%% Read an unsigned 32-bit big-endian integer from s at byte offset i.
% local
% -spec u32_be_at(string(), integer()) -> integer().
u32_be_at(S, I) ->
    (al_wrap((u16_be_at(S, I) bsl 16)) bor u16_be_at(S, al_wrap((I + 2)))).

%% Build n zero bytes tail-recursively.
% local
% -spec zero_bytes_loop(integer(), list(string())) -> string().
zero_bytes_loop(N, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> case (N >= 8) of
            true -> zero_bytes_loop(al_wrap((N - 8)), al_cons(bytes_u64(0), Acc));
            false -> zero_bytes_loop(0, al_cons(al_sub(bytes_u64(0), 0, N), Acc))
        end
    end.

%% Return a string of n zero bytes.
% local
% -spec zero_bytes(integer()) -> string().
zero_bytes(N) ->
    zero_bytes_loop(N, nil).

%% Pad message according to RFC 3174 Section 4 (0x80, zero pad to 56 mod 64, 64-bit BE bit length).
% local
% -spec sha1_pad(string()) -> string().
sha1_pad(Msg) ->
    Ml = al_len(Msg),
    MlBits = (Ml * 8),
    Rem = al_mod(al_wrap((Ml + 1)), 64),
    ZerosNeeded = case (Rem =< 56) of
        true -> al_wrap((56 - Rem));
        false -> al_wrap((120 - Rem))
    end,
    HiBits = al_int(al_div(MlBits, 4294967296)),
    LoBits = al_int(al_mod(MlBits, 4294967296)),
    (Msg ++ bytes_byte(128) ++ zero_bytes(ZerosNeeded) ++ bytes_u32_be(HiBits) ++ bytes_u32_be(LoBits)).

%% Fill the 80-word SHA-1 message schedule in-place on a uniquely owned 80-limb !i64-vec.
% local
% -spec sha1_schedule(string(), integer(), integer(), list(integer())) -> list(integer()).
sha1_schedule(Msg, Off, TIdx, W) ->
    case (TIdx >= 80) of
        true -> W;
        false ->
            Word = case (TIdx < 16) of
                true -> u32_be_at(Msg, al_wrap((Off + al_wrap((TIdx * 4)))));
                false ->
                    u32_rotl(
                        ((al_at(W, al_wrap((TIdx - 3))) bxor al_at(W, al_wrap((TIdx - 8)))) bxor (al_at(W, al_wrap((TIdx - 14))) bxor al_at(W, al_wrap((TIdx - 16))))),
                        1
                    )
            end,
            W1 = i64_vec_set(W, TIdx, Word),
            sha1_schedule(Msg, Off, al_wrap((TIdx + 1)), W1)
    end.

%% Run the 80 SHA-1 compression rounds on one 64-byte block and return updated (tuple h0..h4).
% local
% -spec sha1_rounds(list(integer()), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> {integer(), integer(), integer(), integer(), integer()}.
sha1_rounds(W, TIdx, A, B, C, D, E, H0, H1, H2, H3, H4) ->
    case (TIdx >= 80) of
        true -> al_vec([u32_plus_(H0, A), u32_plus_(H1, B), u32_plus_(H2, C), u32_plus_(H3, D), u32_plus_(H4, E)]);
        false ->
            Nb = (B bxor 4294967295),
            F = case (TIdx < 20) of
                true -> ((B band C) bor (Nb band D));
                false -> case (TIdx < 40) of
                    true -> ((B bxor C) bxor D);
                    false -> case (TIdx < 60) of
                        true -> (((B band C) bor (B band D)) bor (C band D));
                        false -> ((B bxor C) bxor D)
                    end
                end
            end,
            K = case (TIdx < 20) of
                true -> 1518500249;
                false -> case (TIdx < 40) of
                    true -> 1859775393;
                    false -> case (TIdx < 60) of
                        true -> 2400959708;
                        false -> 3395469782
                    end
                end
            end,
            Temp = u32_plus_(u32_plus_(u32_plus_(u32_rotl(A, 5), F), u32_plus_(E, K)), al_at(W, TIdx)),
            sha1_rounds(W, al_wrap((TIdx + 1)), Temp, A, u32_rotl(B, 30), C, D, H0, H1, H2, H3, H4)
    end.

%% Process all 64-byte blocks of padded message and emit the 20-byte big-endian digest.
% local
% -spec sha1_blocks(string(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> string().
sha1_blocks(Padded, Off, N, H0, H1, H2, H3, H4) ->
    case (Off >= N) of
        true -> (bytes_u32_be(H0) ++ bytes_u32_be(H1) ++ bytes_u32_be(H2) ++ bytes_u32_be(H3) ++ bytes_u32_be(H4));
        false ->
            W = sha1_schedule(Padded, Off, 0, al_vec(lists:duplicate(80, 0))),
            Nh = sha1_rounds(W, 0, H0, H1, H2, H3, H4, H0, H1, H2, H3, H4),
            sha1_blocks(
                Padded,
                al_wrap((Off + 64)),
                N,
                al_at(Nh, 0),
                al_at(Nh, 1),
                al_at(Nh, 2),
                al_at(Nh, 3),
                al_at(Nh, 4)
            )
    end.

%% Compute the raw 20-byte SHA-1 digest of msg (RFC 3174).
% -spec acr_ws_sha1(string()) -> string().
acr_ws_sha1(Msg) ->
    Padded = sha1_pad(Msg),
    sha1_blocks(Padded, 0, al_len(Padded), 1732584193, 4023233417, 2562383102, 271733878, 3285377520).

%% Map a 6-bit index 0..63 to its RFC 4648 standard Base64 character byte.
% local
% -spec b64_char_byte(integer()) -> string().
b64_char_byte(Idx) ->
    bytes_byte(
        case (Idx < 26) of
            true -> al_wrap((65 + Idx));
            false -> case (Idx < 52) of
                true -> al_wrap((71 + Idx));
                false -> case (Idx < 62) of
                    true -> al_wrap((Idx - 4));
                    false -> case (Idx =:= 62) of
                        true -> 43;
                        false -> 47
                    end
                end
            end
        end
    ).

%% Encode 3-byte triplets from data[i..n) into reversed 4-char chunks.
% local
% -spec b64_enc_loop(string(), integer(), integer(), list(string())) -> string().
b64_enc_loop(Data, I, N, Acc) ->
    Rem = al_wrap((N - I)),
    case (Rem =< 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> case (Rem >= 3) of
            true -> B0 = al_at(Data, I),
            B1 = al_at(Data, al_wrap((I + 1))),
            B2 = al_at(Data, al_wrap((I + 2))),
            C0 = b64_char_byte((B0 bsr 2)),
            C1 = b64_char_byte((al_wrap(((B0 band 3) bsl 4)) bor (B1 bsr 4))),
            C2 = b64_char_byte((al_wrap(((B1 band 15) bsl 2)) bor (B2 bsr 6))),
            C3 = b64_char_byte((B2 band 63)),
            b64_enc_loop(Data, al_wrap((I + 3)), N, al_cons((C0 ++ C1 ++ C2 ++ C3), Acc));
            false -> case (Rem =:= 2) of
                true -> B0_1 = al_at(Data, I),
                B1_1 = al_at(Data, al_wrap((I + 1))),
                C0_1 = b64_char_byte((B0_1 bsr 2)),
                C1_1 = b64_char_byte((al_wrap(((B0_1 band 3) bsl 4)) bor (B1_1 bsr 4))),
                C2_1 = b64_char_byte(al_wrap(((B1_1 band 15) bsl 2))),
                bytes_concat(lists:reverse(al_cons((C0_1 ++ C1_1 ++ C2_1 ++ "="), Acc)));
                false -> B0_2 = al_at(Data, I),
                C0_2 = b64_char_byte((B0_2 bsr 2)),
                C1_2 = b64_char_byte(al_wrap(((B0_2 band 3) bsl 4))),
                bytes_concat(lists:reverse(al_cons((C0_2 ++ C1_2 ++ "=="), Acc)))
            end
        end
    end.

%% Encode raw byte string data using standard RFC 4648 Base64 with '=' padding.
% -spec acr_ws_base64_encode(string()) -> string().
acr_ws_base64_encode(Data) ->
    b64_enc_loop(Data, 0, al_len(Data), nil).

%% Compute RFC 6455 Sec-WebSocket-Accept = Base64(SHA-1(key + GUID)).
% -spec acr_ws_accept_key(string()) -> string().
acr_ws_accept_key(ClientKey) ->
    acr_ws_base64_encode(acr_ws_sha1((ClientKey ++ "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"))).

%% Return t if c is a valid RFC 4648 Base64 data character (A-Z, a-z, 0-9, +, /).
% local
% -spec b64_data_char_p(integer()) -> boolean().
b64_data_char_p(C) ->
    (((C >= 65) andalso (C =< 90)) orelse
        ((C >= 97) andalso (C =< 122)) orelse
        ((C >= 48) andalso (C =< 57)) orelse
        (C =:= 43) orelse
        (C =:= 47)).

%% Validate that s[i..end) contains only Base64 data characters.
% local
% -spec b64_chars_ok_loop(string(), integer(), integer()) -> boolean().
b64_chars_ok_loop(S, I, End) ->
    case (I >= End) of
        true -> true;
        false -> case al_truthy(b64_data_char_p(al_at(S, I))) of
            true -> b64_chars_ok_loop(S, al_wrap((I + 1)), End);
            false -> nil
        end
    end.

%% Return t if c is a valid final Base64 character for 16 bytes (zero low 4 pad bits: A, Q, g, w).
% local
% -spec b64_pad4_char_p(integer()) -> boolean().
b64_pad4_char_p(C) ->
    ((C =:= 65) orelse (C =:= 81) orelse (C =:= 103) orelse (C =:= 119)).

%% Validate an RFC 6455 Sec-WebSocket-Key: canonical Base64 of 16 bytes (24 chars ending in "[AQgw]==").
% local
% -spec ws_valid_client_key_p(string()) -> boolean().
ws_valid_client_key_p(Key) ->
    case (al_len(Key) =:= 24) of
        true ->
            case (al_at(Key, 22) =:= 61) of
                true ->
                    case (al_at(Key, 23) =:= 61) of
                        true ->
                            case al_truthy(b64_pad4_char_p(al_at(Key, 21))) of
                                true ->
                                    b64_chars_ok_loop(Key, 0, 21);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Constant-time byte-string equality check for Sec-WebSocket-Accept verification.
% local
% -spec bytes_ct_eq_loop(string(), string(), integer(), integer(), integer()) -> boolean().
bytes_ct_eq_loop(A, B, I, N, Diff) ->
    case (I >= N) of
        true -> (Diff =:= 0);
        false -> bytes_ct_eq_loop(A, B, al_wrap((I + 1)), N, (Diff bor (al_at(A, I) bxor al_at(B, I))))
    end.

%% Constant-time equality comparison for two byte strings.
% local
% -spec bytes_ct_eq(string(), string()) -> boolean().
bytes_ct_eq(A, B) ->
    Na = al_len(A),
    Nb = al_len(B),
    case (not (Na =:= Nb)) of
        true -> nil;
        false -> bytes_ct_eq_loop(A, B, 0, Na, 0)
    end.

%% Read one fresh Linux kernel CSPRNG UUID via ACR dirty I/O pool (fails closed on error).
% local
% !caps: !fs-ro
% -spec kernel_random_uuid() -> string().
kernel_random_uuid() ->
    U = read_file("/proc/sys/kernel/random/uuid"),
    case (al_len(U) =:= 37) of
        true -> U;
        false -> error("acr_ws: could not read kernel CSPRNG UUID")
    end.

%% Accumulate n cryptographic random bytes in 32-byte SHA-256 blocks from fresh kernel UUIDs.
% local
% !caps: !fs-ro
% -spec rand_bytes_loop(integer(), integer(), list(string())) -> string().
rand_bytes_loop(Rem, Ctr, Acc) ->
    case (Rem =< 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            U0 = kernel_random_uuid(),
            U1 = case (Rem > 16) of
                true -> kernel_random_uuid();
                false -> ""
            end,
            Blk = sha256((U0 ++ ":" ++ U1 ++ ":" ++ al_str(Ctr))),
            case (Rem =< 32) of
                true -> bytes_concat(lists:reverse(al_cons(al_sub(Blk, 0, Rem), Acc)));
                false -> rand_bytes_loop(al_wrap((Rem - 32)), al_wrap((Ctr + 1)), al_cons(Blk, Acc))
            end
    end.

%% Generate n cryptographic random bytes using Linux kernel CSPRNG entropy (0 <= n <= 1048576).
% !caps: !fs-ro
% -spec acr_ws_rand_bytes(integer()) -> string().
acr_ws_rand_bytes(N) ->
    case (N =< 0) of
        true -> "";
        false -> case (N > 1048576) of
            true -> error("acr_ws: acr-ws-rand-bytes n exceeds maximum");
            false -> rand_bytes_loop(N, 0, nil)
        end
    end.

%% Return t if byte b is HTTP optional whitespace (SP or HTAB).
% local
% -spec ows_byte_p(integer()) -> boolean().
ows_byte_p(B) ->
    ((B =:= 32) orelse (B =:= 9)).

%% Advance index past leading HTTP optional whitespace.
% local
% -spec trim_left(string(), integer(), integer()) -> integer().
trim_left(S, I, N) ->
    case ((I >= N) orelse (not al_truthy(ows_byte_p(al_at(S, I))))) of
        true -> I;
        false -> trim_left(S, al_wrap((I + 1)), N)
    end.

%% Retreat index past trailing HTTP optional whitespace.
% local
% -spec trim_right(string(), integer(), integer()) -> integer().
trim_right(S, Lo, Hi) ->
    case ((Hi =< Lo) orelse (not al_truthy(ows_byte_p(al_at(S, al_wrap((Hi - 1))))))) of
        true -> Hi;
        false -> trim_right(S, Lo, al_wrap((Hi - 1)))
    end.

%% Trim leading and trailing HTTP optional whitespace from s.
% local
% -spec trim_ows(string()) -> string().
trim_ows(S) ->
    N = al_len(S),
    Lo = trim_left(S, 0, N),
    Hi = trim_right(S, Lo, N),
    case ((Lo =:= 0) andalso (Hi =:= N)) of
        true -> S;
        false -> al_sub(S, Lo, Hi)
    end.

%% Return t if byte b is an uppercase ASCII letter.
% local
% -spec ascii_upper_p(integer()) -> boolean().
ascii_upper_p(B) ->
    ((B >= 65) andalso (B =< 90)).

%% Convert ASCII uppercase letters in s[i..n) to lowercase.
% local
% -spec ascii_lower_loop(string(), integer(), integer(), list(string())) -> string().
ascii_lower_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            B = al_at(S, I),
            ascii_lower_loop(
                S,
                al_wrap((I + 1)),
                N,
                al_cons(bytes_byte(
                    case al_truthy(ascii_upper_p(B)) of
                        true -> al_wrap((B + 32));
                        false -> B
                    end
                ), Acc)
            )
    end.

%% Convert s to ASCII lowercase.
% local
% -spec ascii_lower(string()) -> string().
ascii_lower(S) ->
    ascii_lower_loop(S, 0, al_len(S), nil).

%% Return t if s contains no SP, HTAB, CTL, or DEL bytes (safe in request-target / Host).
% local
% -spec wire_atom_loop(string(), integer(), integer()) -> boolean().
wire_atom_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            B = al_at(S, I),
            ((B =< 32) orelse (B =:= 127))
        end) of
            true -> nil;
            false -> wire_atom_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Validate that s is non-empty and contains no whitespace or control bytes.
% local
% -spec wire_atom_p(string()) -> boolean().
wire_atom_p(S) ->
    case (al_len(S) > 0) of true -> wire_atom_loop(S, 0, al_len(S)); false -> nil end.

%% Check whether comma-separated token list val contains token needle-lc (case-insensitive).
% local
% -spec has_token_ci_loop(string(), integer(), integer(), string()) -> boolean().
has_token_ci_loop(S, Pos, N, NeedleLc) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            Comma = bytes_find_byte(S, Pos, 44),
            End = case (Comma < 0) of
                true -> N;
                false -> Comma
            end,
            Tok = ascii_lower(trim_ows(al_sub(S, Pos, End))),
            case (Tok =:= NeedleLc) of
                true -> true;
                false -> case (Comma < 0) of
                    true -> nil;
                    false -> has_token_ci_loop(S, al_wrap((Comma + 1)), N, NeedleLc)
                end
            end
    end.

%% Return t if comma-separated header value val contains token needle-lc.
% local
% -spec header_has_token_ci(string(), string()) -> boolean().
header_has_token_ci(Val, NeedleLc) ->
    has_token_ci_loop(Val, 0, al_len(Val), NeedleLc).

%% Return t if byte b is a control byte other than HTAB.
% local
% -spec ctl_byte_p(integer()) -> boolean().
ctl_byte_p(B) ->
    (((B < 32) andalso (not (B =:= 9))) orelse (B =:= 127)).

%% Return t if s[i..n) contains no control bytes other than HTAB.
% local
% -spec no_ctl_loop(string(), integer(), integer()) -> boolean().
no_ctl_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(ctl_byte_p(al_at(S, I))) of
            true -> nil;
            false -> no_ctl_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Return t if every LF in s from pos onward is preceded by CR.
% local
% -spec lf_paired_loop(string(), integer()) -> boolean().
lf_paired_loop(S, Pos) ->
    I = bytes_find_byte(S, Pos, 10),
    case (I < 0) of
        true -> true;
        false -> case ((I =:= 0) orelse (not (al_at(S, al_wrap((I - 1))) =:= 13))) of
            true -> nil;
            false -> lf_paired_loop(S, al_wrap((I + 1)))
        end
    end.

%% Return t if every CR in s[pos..n) is followed by LF.
% local
% -spec cr_paired_loop(string(), integer(), integer()) -> boolean().
cr_paired_loop(S, Pos, N) ->
    I = bytes_find_byte(S, Pos, 13),
    case (I < 0) of
        true -> true;
        false -> case ((al_wrap((I + 1)) >= N) orelse (not (al_at(S, al_wrap((I + 1))) =:= 10))) of
            true -> nil;
            false -> cr_paired_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Return t if an HTTP Upgrade header block has no NUL byte and no bare CR or bare LF.
% local
% -spec head_framing_ok_p(string()) -> boolean().
head_framing_ok_p(Blk) ->
    case (bytes_find_byte(Blk, 0, 0) < 0) of
        true ->
            case al_truthy(cr_paired_loop(Blk, 0, al_len(Blk))) of
                true ->
                    lf_paired_loop(Blk, 0);
                false -> nil
            end;
        false -> nil
    end.

%% Validate the field-name token directly in the source. No whitespace is allowed before the colon.
% local
% -spec header_name_loop(string(), integer(), integer()) -> boolean().
header_name_loop(S, I, End) ->
    case (I =:= End) of
        true -> true;
        false ->
            B = al_at(S, I),
            case (((B >= 48) andalso (B =< 57)) orelse
                al_truthy(ascii_upper_p(B)) orelse
                ((B >= 97) andalso (B =< 122)) orelse
                (B =:= 33) orelse
                ((B >= 35) andalso (B =< 39)) orelse
                (B =:= 42) orelse
                (B =:= 43) orelse
                (B =:= 45) orelse
                (B =:= 46) orelse
                (B =:= 94) orelse
                (B =:= 95) orelse
                (B =:= 96) orelse
                (B =:= 124) orelse
                (B =:= 126)) of
                true ->
                    header_name_loop(S, al_wrap((I + 1)), End);
                false -> nil
            end
    end.

%% Parse HTTP header lines from raw[pos..n) into a lowercase-keyed map (joining duplicates with ", ").
%% Reject obs-fold, invalid field names, and control bytes in values.
% local
% -spec parse_headers_loop(string(), integer(), integer(), #{string() => string()}) -> #{string() => string()} | nil.
parse_headers_loop(Raw, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            Crlf = string_find(Raw, "\r\n", Pos),
            Eol = case (Crlf >= 0) of
                true -> Crlf;
                false -> N
            end,
            NextPos = case (Crlf >= 0) of
                true -> al_wrap((Crlf + 2));
                false -> N
            end,
            Colon = bytes_find_byte(Raw, Pos, 58),
            case ((Colon =< Pos) orelse
                (Colon >= Eol) orelse
                (not al_truthy(header_name_loop(Raw, Pos, Colon))) orelse
                (not al_truthy(no_ctl_loop(Raw, al_wrap((Colon + 1)), Eol)))) of
                true -> nil;
                false ->
                    K = ascii_lower(al_sub(Raw, Pos, Colon)),
                    V = trim_ows(al_sub(Raw, al_wrap((Colon + 1)), Eol)),
                    V1 = case maps:is_key(K, Acc) of
                        true -> (maps:get(K, Acc, nil) ++ ", " ++ V);
                        false -> V
                    end,
                    parse_headers_loop(Raw, NextPos, N, al_put(Acc, K, V1))
            end
    end.

%% Read HTTP headers until "\r\n\r\n" (bounded by max-bytes), returning WsHdrReadRes.
% local
% !caps: !io
% -spec read_http_hdr_block(integer(), string(), integer(), integer(), integer()) -> wshdrreadres().
read_http_hdr_block(Fd, Buf, MaxBytes, TimeoutMs, ScanFrom) ->
    Blen = al_len(Buf),
    case (Blen =:= 0) of
        true ->
            Want = case (MaxBytes < 4096) of
                true -> al_wrap((MaxBytes + 4));
                false -> 4096
            end,
            Chunk = acr_net:acr_tcp_read_opt(Fd, Want, TimeoutMs),
            case (Chunk =:= nil orelse Chunk =:= []) of
                true -> {wshdrerr, timeout, "header read timeout"};
                false -> case (al_len(Chunk) =:= 0) of
                    true -> {wshdrerr, eof, "unexpected eof"};
                    false -> read_http_hdr_block(Fd, Chunk, MaxBytes, TimeoutMs, 0)
                end
            end;
        false ->
            Idx = string_find(Buf, "\r\n\r\n", ScanFrom),
            case (Idx >= 0) of
                true -> case (Idx > MaxBytes) of
                    true -> {wshdrerr, 'too-large', "header too large"};
                    false ->
                        After = al_wrap((Idx + 4)),
                        {wshdrok, al_sub(Buf, 0, Idx), case (After =:= Blen) of
    true -> "";
    false -> al_sub(Buf, After, Blen)
end}
                end;
                false -> case (Blen >= al_wrap((MaxBytes + 4))) of
                    true -> {wshdrerr, 'too-large', "header too large"};
                    false -> Rem = al_wrap((al_wrap((MaxBytes + 4)) - Blen)),
                    Want_1 = case (Rem < 4096) of
                        true -> Rem;
                        false -> 4096
                    end,
                    Chunk_1 = acr_net:acr_tcp_read_opt(Fd, Want_1, TimeoutMs),
                    case (Chunk_1 =:= nil orelse Chunk_1 =:= []) of
                        true -> {wshdrerr, timeout, "header read timeout"};
                        false -> case (al_len(Chunk_1) =:= 0) of
                            true -> {wshdrerr, eof, "unexpected eof in headers"};
                            false -> NextBuf = (Buf ++ Chunk_1),
                            NextScan = case (Blen > 3) of
                                true -> al_wrap((Blen - 3));
                                false -> 0
                            end,
                            read_http_hdr_block(Fd, NextBuf, MaxBytes, TimeoutMs, NextScan)
                        end
                    end
                end
            end
    end.

%% Read remaining bytes into reversed chunk list until at least want bytes have been gathered.
% local
% !caps: !io
% -spec read_exact_more(integer(), integer(), integer(), integer(), list(string())) -> wsexactres().
read_exact_more(Fd, Want, Got, TimeoutMs, Chunks) ->
    case (Got >= Want) of
        true ->
            Joined = bytes_concat(lists:reverse(Chunks)),
            Jlen = al_len(Joined),
            case (Jlen =:= Want) of
                true -> {wsexactok, Joined, ""};
                false -> {wsexactok, al_sub(Joined, 0, Want), al_sub(Joined, Want, Jlen)}
            end;
        false ->
            Rem = al_wrap((Want - Got)),
            Ask = case (Rem < 4096) of
                true -> 4096;
                false -> case (Rem > 65536) of
                    true -> 65536;
                    false -> Rem
                end
            end,
            Chunk = acr_net:acr_tcp_read_opt(Fd, Ask, TimeoutMs),
            case (Chunk =:= nil orelse Chunk =:= []) of
                true -> case (Got =:= 0) of
                    true -> {wsexacttimeout};
                    false -> {wsexacterr}
                end;
                false -> case (al_len(Chunk) =:= 0) of
                    true -> {wsexacterr};
                    false -> read_exact_more(Fd, Want, al_wrap((Got + al_len(Chunk))), TimeoutMs, al_cons(Chunk, Chunks))
                end
            end
    end.

%% Read exact want bytes from buffered TCP stream (fd + buf), preserving excess bytes in rest.
% local
% !caps: !io
% -spec read_exact_buf(integer(), string(), integer(), integer()) -> wsexactres().
read_exact_buf(Fd, Buf, Want, TimeoutMs) ->
    Blen = al_len(Buf),
    case (Want =< 0) of
        true -> {wsexactok, "", Buf};
        false -> case (Blen =:= Want) of
            true -> {wsexactok, Buf, ""};
            false -> case (Blen > Want) of
                true -> {wsexactok, al_sub(Buf, 0, Want), al_sub(Buf, Want, Blen)};
                false -> case (Blen =:= 0) of
                    true -> read_exact_more(Fd, Want, 0, TimeoutMs, nil);
                    false -> read_exact_more(Fd, Want, Blen, TimeoutMs, [Buf])
                end
            end
        end
    end.

%% Write complete string data to fd within timeout-ms, returning t iff every byte was sent.
% local
% !caps: !io
% -spec tcp_write_all(integer(), string(), integer()) -> boolean().
tcp_write_all(Fd, Data, TimeoutMs) ->
    Nw = acr_net:acr_tcp_write_opt(Fd, Data, TimeoutMs),
    ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw =:= al_len(Data))).

%% Prepend the last few non-word-aligned payload bytes (payload byte i at data[base + i]) in wire order.
% local
% -spec xor_mask_tail(string(), integer(), integer(), integer(), integer(), list(string())) -> list(string()).
xor_mask_tail(Data, Base, End, Stop, MaskU32, Acc) ->
    case (End =:= Stop) of
        true -> Acc;
        false ->
            I = al_wrap((End - 1)),
            K = ((MaskU32 bsr (al_wrap(((I band 3) bsl 3)) band 63)) band 255),
            xor_mask_tail(
                Data,
                Base,
                I,
                Stop,
                MaskU32,
                al_cons(bytes_byte((al_at(Data, al_wrap((Base + I))) bxor K)), Acc)
            )
    end.

%% XOR eight payload bytes per iteration using two fixnum-safe words, prepending the chunks in wire order
%% without a reversal; returns the chunk list.
% local
% -spec xor_mask_words(string(), integer(), integer(), integer(), list(string())) -> list(string()).
xor_mask_words(Data, Base, End, MaskU32, Acc) ->
    case (End =:= 0) of
        true -> Acc;
        false ->
            I = al_wrap((End - 8)),
            Lo = bytes_u32((bytes_u32_at(Data, al_wrap((Base + I))) bxor MaskU32)),
            Hi = bytes_u32((bytes_u32_at(Data, al_wrap((Base + al_wrap((I + 4))))) bxor MaskU32)),
            xor_mask_words(Data, Base, I, MaskU32, [Lo | al_cons(Hi, Acc)])
    end.

%% RFC 6455 XOR masking/unmasking of the n bytes data[base..base+n) with a 4-byte key, as a wire-order chunk
%% list (masking is relative to the payload start, so base only selects where the payload lies).
% local
% -spec ws_xor_mask_chunks(string(), integer(), integer(), integer()) -> list(string()).
ws_xor_mask_chunks(Data, Base, N, MaskU32) ->
    Aligned = (N band -8),
    xor_mask_words(Data, Base, Aligned, MaskU32, xor_mask_tail(Data, Base, N, Aligned, MaskU32, nil)).

%% Unmask the payload directly from its enclosing buffer, with the key at mask-off.
% local
% -spec ws_unmask(string(), integer(), integer(), integer()) -> string().
ws_unmask(Buf, Base, N, MaskOff) ->
    case (N =:= 0) of
        true -> "";
        false -> bytes_concat(ws_xor_mask_chunks(Buf, Base, N, bytes_u32_at(Buf, MaskOff)))
    end.

%% Encode the RFC 6455 payload-length field (7-bit, 16-bit or 64-bit form) with the mask bit mbit.
% local
% -spec ws_len_hdr(integer(), integer()) -> string().
ws_len_hdr(Plen, Mbit) ->
    case (Plen =< 125) of
        true -> bytes_byte((Mbit bor Plen));
        false -> case (Plen =< 65535) of
            true -> (bytes_byte((Mbit bor 126)) ++ bytes_u16_be(Plen));
            false -> (bytes_byte((Mbit bor 127)) ++ bytes_u32_be((Plen bsr 32)) ++ bytes_u32_be((Plen band 4294967295)))
        end
    end.

%% Encode one complete RFC 6455 frame (masked with 4-byte mask4 iff masked-p is true); a masked frame is
%% assembled in one concatenation of the header and the masked payload chunks.
% local
% -spec encode_ws_frame(integer(), boolean(), boolean(), string(), string()) -> string().
encode_ws_frame(Opcode, Fin, MaskedP, Mask4, Payload) ->
    B0 = (case al_truthy(Fin) of
    true -> 128;
    false -> 0
end bor (Opcode band 15)),
    Plen = al_len(Payload),
    case al_truthy(MaskedP) of
        true -> bytes_concat([bytes_byte(B0) | [ws_len_hdr(Plen, 128) | al_cons(Mask4, ws_xor_mask_chunks(Payload, 0, Plen, bytes_u32_at(Mask4, 0)))]]);
        false -> (bytes_byte(B0) ++ ws_len_hdr(Plen, 0) ++ Payload)
    end.

%% Return t if byte b is a valid RFC 3629 UTF-8 continuation byte (0x80..0xBF).
% local
% -spec utf8_cont_p(integer()) -> boolean().
utf8_cont_p(B) ->
    ((B >= 128) andalso (B =< 191)).

%% Strictly validate s[i..n) as RFC 3629 UTF-8 (rejects invalid leads, truncations, overlongs, surrogates, >U+10FFFF).
% local
% -spec ws_valid_utf8_loop(string(), integer(), integer()) -> boolean().
ws_valid_utf8_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case ((al_wrap((N - I)) >= 4) andalso ((bytes_u32_at(S, I) band 2155905152) =:= 0)) of
            true -> ws_valid_utf8_loop(S, al_wrap((I + 4)), N);
            false -> B0 = al_at(S, I),
            case (B0 =< 127) of
                true -> ws_valid_utf8_loop(S, al_wrap((I + 1)), N);
                false -> case ((B0 >= 194) andalso (B0 =< 223)) of
                    true -> case ((al_wrap((I + 1)) < N) andalso al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 1)))))) of
                        true -> ws_valid_utf8_loop(S, al_wrap((I + 2)), N);
                        false -> nil
                    end;
                    false -> case (B0 =:= 224) of
                        true -> case ((al_wrap((I + 2)) < N) andalso
                            al_truthy(begin
                                B1 = al_at(S, al_wrap((I + 1))),
                                ((B1 >= 160) andalso (B1 =< 191))
                            end) andalso
                            al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2)))))) of
                            true -> ws_valid_utf8_loop(S, al_wrap((I + 3)), N);
                            false -> nil
                        end;
                        false -> case (((B0 >= 225) andalso (B0 =< 236)) orelse ((B0 >= 238) andalso (B0 =< 239))) of
                            true -> case ((al_wrap((I + 2)) < N) andalso
                                al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 1))))) andalso
                                al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2)))))) of
                                true -> ws_valid_utf8_loop(S, al_wrap((I + 3)), N);
                                false -> nil
                            end;
                            false -> case (B0 =:= 237) of
                                true -> case ((al_wrap((I + 2)) < N) andalso
                                    al_truthy(begin
                                        B1_1 = al_at(S, al_wrap((I + 1))),
                                        ((B1_1 >= 128) andalso (B1_1 =< 159))
                                    end) andalso
                                    al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2)))))) of
                                    true -> ws_valid_utf8_loop(S, al_wrap((I + 3)), N);
                                    false -> nil
                                end;
                                false -> case (B0 =:= 240) of
                                    true -> case ((al_wrap((I + 3)) < N) andalso
                                        al_truthy(begin
                                            B1_2 = al_at(S, al_wrap((I + 1))),
                                            ((B1_2 >= 144) andalso (B1_2 =< 191))
                                        end) andalso
                                        al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2))))) andalso
                                        al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 3)))))) of
                                        true -> ws_valid_utf8_loop(S, al_wrap((I + 4)), N);
                                        false -> nil
                                    end;
                                    false -> case ((B0 >= 241) andalso (B0 =< 243)) of
                                        true -> case ((al_wrap((I + 3)) < N) andalso
                                            al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 1))))) andalso
                                            al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2))))) andalso
                                            al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 3)))))) of
                                            true -> ws_valid_utf8_loop(S, al_wrap((I + 4)), N);
                                            false -> nil
                                        end;
                                        false -> case (B0 =:= 244) of
                                            true -> case ((al_wrap((I + 3)) < N) andalso
                                                al_truthy(begin
                                                    B1_3 = al_at(S, al_wrap((I + 1))),
                                                    ((B1_3 >= 128) andalso (B1_3 =< 143))
                                                end) andalso
                                                al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 2))))) andalso
                                                al_truthy(utf8_cont_p(al_at(S, al_wrap((I + 3)))))) of
                                                true -> ws_valid_utf8_loop(S, al_wrap((I + 4)), N);
                                                false -> nil
                                            end;
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Return t iff byte string s is valid RFC 3629 UTF-8.
% local
% -spec ws_valid_utf8_p(string()) -> boolean().
ws_valid_utf8_p(S) ->
    ws_valid_utf8_loop(S, 0, al_len(S)).

%% Retreat cut index past any trailing UTF-8 continuation bytes so s[0..cut) stays valid UTF-8.
% local
% -spec utf8_truncate_loop(string(), integer()) -> integer().
utf8_truncate_loop(S, Cut) ->
    case (Cut =< 0) of
        true -> 0;
        false -> case al_truthy(utf8_cont_p(al_at(S, Cut))) of
            true -> utf8_truncate_loop(S, al_wrap((Cut - 1)));
            false -> Cut
        end
    end.

%% Truncate valid UTF-8 string s to at most max-bytes on a UTF-8 code-point boundary.
% local
% -spec utf8_truncate(string(), integer()) -> string().
utf8_truncate(S, MaxBytes) ->
    case (al_len(S) =< MaxBytes) of
        true -> S;
        false -> al_sub(S, 0, utf8_truncate_loop(S, MaxBytes))
    end.

%% Encode a Close frame payload (2-byte big-endian code + UTF-8 reason truncated safely to <= 123 bytes).
% local
% -spec encode_close_payload(integer(), string()) -> string().
encode_close_payload(Code, Reason) ->
    case (Code =< 0) of
        true -> "";
        false -> (bytes_u16_be(Code) ++ utf8_truncate(Reason, 123))
    end.

%% Return t iff opcode is a valid RFC 6455 opcode (0, 1, 2, 8, 9, 10).
% local
% -spec ws_valid_opcode_p(integer()) -> boolean().
ws_valid_opcode_p(Op) ->
    ((Op =:= 0) orelse
        (Op =:= 1) orelse
        (Op =:= 2) orelse
        (Op =:= 8) orelse
        (Op =:= 9) orelse
        (Op =:= 10)).

%% Return t iff code is a legal RFC 6455 Section 7.4.1/7.4.2 on-the-wire close status code under the IANA
%% WebSocket Close Code registry: 1000-1003, 1007-1014 (assigned), and 3000-4999 (registered/private use).
%% Rejects 0-999, 1004-1006 and 1015 (reserved, MUST NOT appear on the wire), unassigned 1016-2999, and 5000+.
% local
% -spec ws_valid_close_code_p(integer()) -> boolean().
ws_valid_close_code_p(Code) ->
    (((Code >= 1000) andalso (Code =< 1003)) orelse
        ((Code >= 1007) andalso (Code =< 1014)) orelse
        ((Code >= 3000) andalso (Code =< 4999))).

%% Read the payload (and optional 4-byte mask) of a validated frame header, returning WsFrameRes.
% local
% !caps: !io
% -spec read_frame_payload(integer(), string(), boolean(), integer(), integer(), boolean(), integer(), integer()) -> wsframeres().
read_frame_payload(Fd, Buf, Fin, Rsv, Opcode, Masked, Plen, TimeoutMs) ->
    case al_truthy(Masked) of
        true ->
            case (Plen =< 1152921504606846971) of
                true ->
                    case read_exact_buf(Fd, Buf, al_wrap((4 + Plen)), TimeoutMs) of
                        {wsexactok, Wire, Rest} -> {wsframeok, Fin, Rsv, Opcode, true, ws_unmask(Wire, 4, Plen, 0), Rest};
                        _ -> {wsframeeof}
                    end;
                false ->
                    case read_exact_buf(Fd, Buf, 4, TimeoutMs) of
                        {wsexactok, Key, Rest_1} -> case read_exact_buf(Fd, Rest_1, Plen, TimeoutMs) of
                            {wsexactok, Wire_1, Rest1} -> {wsframeok, Fin, Rsv, Opcode, true, bytes_concat(ws_xor_mask_chunks(Wire_1, 0, Plen, bytes_u32_at(Key, 0))), Rest1};
                            _ -> {wsframeeof}
                        end;
                        _ -> {wsframeeof}
                    end
            end;
        false ->
            case read_exact_buf(Fd, Buf, Plen, TimeoutMs) of
                {wsexactok, Raw, Buf1} -> {wsframeok, Fin, Rsv, Opcode, nil, Raw, Buf1};
                _ -> {wsframeeof}
            end
    end.

%% Payload length of a frame whose header starts buf when it passes every check read-one-frame applies (the
%% 7/16/64-bit forms, minimal encoding, 64-bit MSB clear, max-frame-bytes), else -1; ext is the extended-length
%% byte count (0, 2 or 8) and buf holds at least 2 + ext bytes.
% local
% -spec ws_fast_plen(string(), integer(), integer(), integer()) -> integer().
ws_fast_plen(Buf, Len7, Ext, MaxFrameBytes) ->
    case (Ext =:= 0) of
        true -> case (Len7 > MaxFrameBytes) of
            true -> -1;
            false -> Len7
        end;
        false -> case (Ext =:= 2) of
            true -> Plen = u16_be_at(Buf, 2),
            case ((Plen < 126) orelse (Plen > MaxFrameBytes)) of
                true -> -1;
                false -> Plen
            end;
            false -> Hi = u32_be_at(Buf, 2),
            Lo = u32_be_at(Buf, 6),
            MaxHi = (MaxFrameBytes bsr 32),
            MaxLo = (MaxFrameBytes band 4294967295),
            case ((not ((Hi band 2147483648) =:= 0)) orelse
                ((Hi =:= 0) andalso (Lo < 65536)) orelse
                (Hi > MaxHi) orelse
                ((Hi =:= MaxHi) andalso (Lo > MaxLo))) of
                true -> -1;
                false -> (al_wrap((Hi bsl 32)) bor Lo)
            end
        end
    end.

%% Decode a valid frame lying entirely in buf in place: the header fields, mask and payload are read at their
%% offsets, so only the payload and the leftover bytes are copied (the incremental path copies the remaining
%% buffer once per header field). Returns nil when a check fails or bytes are missing; read-one-frame then runs
%% the incremental path, which yields the canonical result (the same WsFrameOk for every frame accepted here).
% local
% -spec read_frame_fast(string(), boolean(), integer()) -> wsframeres() | nil.
read_frame_fast(Buf, IsClient, MaxFrameBytes) ->
    Blen = al_len(Buf),
    case (Blen < 2) of
        true -> nil;
        false ->
            B0 = al_at(Buf, 0),
            B1 = al_at(Buf, 1),
            Fin = (not ((B0 band 128) =:= 0)),
            Opcode = (B0 band 15),
            Masked = (not ((B1 band 128) =:= 0)),
            Len7 = (B1 band 127),
            IsCtrl = (Opcode >= 8),
            Ext = case (Len7 =< 125) of
                true -> 0;
                false -> case (Len7 =:= 126) of
                    true -> 2;
                    false -> 8
                end
            end,
            Hdr = al_wrap((2 + Ext)),
            case ((not ((B0 band 112) =:= 0)) orelse
                (not al_truthy(ws_valid_opcode_p(Opcode))) orelse
                (al_truthy(IsCtrl) andalso (not al_truthy(Fin))) orelse
                (al_truthy(IsCtrl) andalso (Len7 > 125)) orelse
                (not (Masked =:= (not al_truthy(IsClient)))) orelse
                (Blen < Hdr)) of
                true -> nil;
                false ->
                    Plen = ws_fast_plen(Buf, Len7, Ext, MaxFrameBytes),
                    Start = case al_truthy(Masked) of
                        true -> al_wrap((Hdr + 4));
                        false -> Hdr
                    end,
                    case ((Plen < 0) orelse (Blen < Start) orelse (Plen > al_wrap((Blen - Start)))) of
                        true -> nil;
                        false ->
                            End = al_wrap((Start + Plen)),
                            {wsframeok, Fin, 0, Opcode, Masked, case (Plen =:= 0) of
    true -> "";
    false -> case al_truthy(Masked) of
        true -> ws_unmask(Buf, Start, Plen, Hdr);
        false -> al_sub(Buf, Start, End)
    end
end, case (End =:= Blen) of
    true -> "";
    false -> al_sub(Buf, End, Blen)
end}
                    end
            end
    end.

%% Read and strictly validate one RFC 6455 frame from buffered TCP stream (fd + buf).
%% Enforces RSV==0, valid opcodes, control frame <=125 & FIN==1, client/server masking rules,
%% minimal length encoding, 64-bit MSB==0, and max-frame-bytes fail-closed before reading payload bytes.
%% A complete valid frame already buffered is decoded in place by read-frame-fast.
% local
% !caps: !io
% -spec read_one_frame(integer(), string(), boolean(), integer(), integer()) -> wsframeres().
read_one_frame(Fd, Buf, IsClient, MaxFrameBytes, TimeoutMs) ->
    Fast = read_frame_fast(Buf, IsClient, MaxFrameBytes),
    case (not (Fast =:= nil orelse Fast =:= [])) of
        true -> Fast;
        false -> read_one_frame_slow(Fd, Buf, IsClient, MaxFrameBytes, TimeoutMs)
    end.

%% Incremental frame reader behind read-one-frame: consumes the header fields one read-exact-buf at a time,
%% reading more bytes from fd as needed, and reports every protocol violation with its leftover buffer.
% local
% !caps: !io
% -spec read_one_frame_slow(integer(), string(), boolean(), integer(), integer()) -> wsframeres().
read_one_frame_slow(Fd, Buf, IsClient, MaxFrameBytes, TimeoutMs) ->
    case read_exact_buf(Fd, Buf, 2, TimeoutMs) of
        {wsexacttimeout} -> {wsframetimeout};
        {wsexacterr} -> {wsframeeof};
        {wsexactok, Hdr2, Buf1} -> B0 = al_at(Hdr2, 0),
        B1 = al_at(Hdr2, 1),
        Fin = (not ((B0 band 128) =:= 0)),
        Rsv = (B0 band 112),
        Opcode = (B0 band 15),
        Masked = (not ((B1 band 128) =:= 0)),
        Len7 = (B1 band 127),
        IsCtrl = (Opcode >= 8),
        case (not (Rsv =:= 0)) of
            true -> {wsframeprotoerr, 1002, "non-zero RSV bits", Buf1};
            false -> case (not al_truthy(ws_valid_opcode_p(Opcode))) of
                true -> {wsframeprotoerr, 1002, "unsupported opcode", Buf1};
                false -> case (al_truthy(IsCtrl) andalso (not al_truthy(Fin))) of
                    true -> {wsframeprotoerr, 1002, "fragmented control frame", Buf1};
                    false -> case (al_truthy(IsCtrl) andalso (Len7 > 125)) of
                        true -> {wsframeprotoerr, 1002, "control frame payload > 125", Buf1};
                        false -> case ((not al_truthy(IsClient)) andalso (not al_truthy(Masked))) of
                            true -> {wsframeprotoerr, 1002, "unmasked client frame", Buf1};
                            false -> case (al_truthy(IsClient) andalso al_truthy(Masked)) of
                                true -> {wsframeprotoerr, 1002, "masked server frame", Buf1};
                                false -> case (Len7 =< 125) of
                                    true -> case (Len7 > MaxFrameBytes) of
                                        true -> {wsframeprotoerr, 1009, "frame exceeds max-frame-bytes", Buf1};
                                        false -> read_frame_payload(Fd, Buf1, Fin, Rsv, Opcode, Masked, Len7, TimeoutMs)
                                    end;
                                    false -> case (Len7 =:= 126) of
                                        true -> case read_exact_buf(Fd, Buf1, 2, TimeoutMs) of
                                            {wsexactok, Ext2, Buf2} -> Plen = u16_be_at(Ext2, 0),
                                            case (Plen < 126) of
                                                true -> {wsframeprotoerr, 1002, "non-minimal 16-bit payload length", Buf2};
                                                false -> case (Plen > MaxFrameBytes) of
                                                    true -> {wsframeprotoerr, 1009, "frame exceeds max-frame-bytes", Buf2};
                                                    false -> read_frame_payload(Fd, Buf2, Fin, Rsv, Opcode, Masked, Plen, TimeoutMs)
                                                end
                                            end;
                                            _ -> {wsframeeof}
                                        end;
                                        false -> case read_exact_buf(Fd, Buf1, 8, TimeoutMs) of
                                            {wsexactok, Ext8, Buf2_1} -> Hi = u32_be_at(Ext8, 0),
                                            Lo = u32_be_at(Ext8, 4),
                                            MaxHi = (MaxFrameBytes bsr 32),
                                            MaxLo = (MaxFrameBytes band 4294967295),
                                            case (not ((Hi band 2147483648) =:= 0)) of
                                                true -> {wsframeprotoerr, 1002, "64-bit payload length has MSB set", Buf2_1};
                                                false -> case ((Hi =:= 0) andalso (Lo < 65536)) of
                                                    true -> {wsframeprotoerr, 1002, "non-minimal 64-bit payload length", Buf2_1};
                                                    false -> case ((Hi > MaxHi) orelse ((Hi =:= MaxHi) andalso (Lo > MaxLo))) of
                                                        true -> {wsframeprotoerr, 1009, "frame exceeds max-frame-bytes", Buf2_1};
                                                        false -> Plen_1 = (al_wrap((Hi bsl 32)) bor Lo),
                                                        read_frame_payload(Fd, Buf2_1, Fin, Rsv, Opcode, Masked, Plen_1, TimeoutMs)
                                                    end
                                                end
                                            end;
                                            _ -> {wsframeeof}
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end;
        _ -> nil
    end.

%% Discard writer acknowledgements left over from an earlier timed-out request (requests are synchronous).
% local
% !caps: !actors
% -spec ws_flush_write_acks() -> boolean().
ws_flush_write_acks() ->
    receive
        {wswriteack, _, _, _} -> ws_flush_write_acks()
    after 0 ->
        true
    end.

%% Synchronously request writer actor to transmit one frame, returning t on success.
% local
% !caps: !actors
% -spec writer_send_frame(pid(), integer(), boolean(), string()) -> boolean().
writer_send_frame(Writer, Opcode, Fin, Payload) ->
    ws_flush_write_acks(),
    Me = self(),
    (Writer ! {wswriteframe, Me, Opcode, Fin, Payload}),
    receive
        {wswriteack, From, Ok, _} when (From =:= Writer) -> Ok
    after 30000 ->
        nil
    end.

%% Synchronously request writer actor to send a Close frame (at most once), returning WsWriterReply.
% local
% !caps: !actors
% -spec writer_send_close_ack(pid(), integer(), string(), boolean()) -> wswriterreply().
writer_send_close_ack(Writer, Code, Reason, ShutdownFd) ->
    ws_flush_write_acks(),
    Me = self(),
    (Writer ! {wswriteclose, Me, Code, Reason, ShutdownFd}),
    receive
        {wswriteack, From, Ok, Already} when (From =:= Writer) -> {wswriteack, From, Ok, Already}
    after 15000 ->
        {wswriteack, Writer, nil, true}
    end.

%% Synchronously request writer actor to send a Close frame (at most once), returning t on success.
% local
% !caps: !actors
% -spec writer_send_close(pid(), integer(), string(), boolean()) -> boolean().
writer_send_close(Writer, Code, Reason, ShutdownFd) ->
    case writer_send_close_ack(Writer, Code, Reason, ShutdownFd) of
        {wswriteack, _, Ok, _} -> Ok;
        _ -> nil
    end.

%% Dedicated per-connection writer actor serializing all outgoing frames and close handshake on fd.
% local
% !caps: (!io !fs-ro !actors)
% -spec ws_writer_loop(integer(), boolean(), integer(), boolean(), boolean(), pid() | nil) -> atom().
ws_writer_loop(Fd, IsClient, WriteTmo, CloseSent, FdClosed, Owner) ->
    Wself = self(),
    receive
        [down, P, Reason] when ((not (Owner =:= nil orelse Owner =:= [])) andalso (P =:= Owner)) -> case ((Reason =:= normal) andalso (not al_truthy(FdClosed))) of
            true -> acr_net:acr_tcp_close(Fd);
            false -> nil
        end,
        'owner-down';
        {wswriteframe, ReplyTo, Opcode, Fin, Payload} -> case (al_truthy(CloseSent) orelse al_truthy(FdClosed)) of
            true ->
                (ReplyTo ! {wswriteack, Wself, nil, true}),
                ws_writer_loop(Fd, IsClient, WriteTmo, CloseSent, FdClosed, Owner);
            false ->
                Mask4 = case al_truthy(IsClient) of
                    true -> acr_ws_rand_bytes(4);
                    false -> ""
                end,
                Wire = encode_ws_frame(Opcode, Fin, IsClient, Mask4, Payload),
                Ok = tcp_write_all(Fd, Wire, WriteTmo),
                (ReplyTo ! {wswriteack, Wself, Ok, nil}),
                ws_writer_loop(Fd, IsClient, WriteTmo, CloseSent, FdClosed, Owner)
        end;
        {wswriteclose, ReplyTo_1, Code, Reason_1, ShutdownFd} -> Already = CloseSent,
        Ok_1 = case (al_truthy(CloseSent) orelse al_truthy(FdClosed)) of
            true -> true;
            false ->
                Payload_1 = encode_close_payload(Code, Reason_1),
                Mask4_1 = case al_truthy(IsClient) of
                    true -> acr_ws_rand_bytes(4);
                    false -> ""
                end,
                Wire_1 = encode_ws_frame(8, true, IsClient, Mask4_1, Payload_1),
                tcp_write_all(Fd, Wire_1, WriteTmo)
        end,
        _Cl = case (al_truthy(ShutdownFd) andalso (not al_truthy(FdClosed))) of
            true -> acr_net:acr_tcp_close(Fd);
            false -> nil
        end,
        NextClosed = case FdClosed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ShutdownFd end,
        (ReplyTo_1 ! {wswriteack, Wself, Ok_1, Already}),
        ws_writer_loop(Fd, IsClient, WriteTmo, true, NextClosed, Owner);
        {wswriterstop, ReplyTo_2} -> case (not al_truthy(FdClosed)) of
            true -> acr_net:acr_tcp_close(Fd);
            false -> nil
        end,
        (ReplyTo_2 ! {wswriteack, Wself, true, true}),
        stopped;
        _ -> ws_writer_loop(Fd, IsClient, WriteTmo, CloseSent, FdClosed, Owner)
    end.

%% Read one complete WebSocket message (handling fragmentation, auto-Pong on Ping, and Close reply).
% local
% !caps: (!io !actors)
% -spec ws_read_message_loop(integer(), string(), boolean(), integer(), integer(), pid(), integer(), integer(), list(string())) -> wsreadstep().
ws_read_message_loop(Fd, Buf, IsClient, MaxFrameBytes, TimeoutMs, Writer, FragOp, FragLen, FragParts) ->
    case read_one_frame(Fd, Buf, IsClient, MaxFrameBytes, TimeoutMs) of
        {wsframetimeout} -> case (FragOp =:= 0) of
            true -> make_wsreadstep(nil, Buf, nil);
            false -> make_wsreadstep(nil, "", true)
        end;
        {wsframeeof} -> make_wsreadstep(nil, "", true);
        {wsframeprotoerr, Code, Detail, Buf1} -> writer_send_close(Writer, Code, Detail, nil),
        make_wsreadstep(make_wsmessage(error, Detail, Code), Buf1, true);
        {wsframeok, Fin, _Rsv, Opcode, _Masked, Payload, Buf1_1} -> case (Opcode =:= 9) of
            true -> writer_send_frame(Writer, 10, true, Payload),
            ws_read_message_loop(
                Fd,
                Buf1_1,
                IsClient,
                MaxFrameBytes,
                TimeoutMs,
                Writer,
                FragOp,
                FragLen,
                FragParts
            );
            false -> case (Opcode =:= 10) of
                true -> case (FragOp > 0) of
                    true ->
                        ws_read_message_loop(
                            Fd,
                            Buf1_1,
                            IsClient,
                            MaxFrameBytes,
                            TimeoutMs,
                            Writer,
                            FragOp,
                            FragLen,
                            FragParts
                        );
                    false -> make_wsreadstep(make_wsmessage(pong, Payload, 0), Buf1_1, nil)
                end;
                false -> case (Opcode =:= 8) of
                    true -> Plen = al_len(Payload),
                    case (Plen =:= 0) of
                        true -> writer_send_close(Writer, 0, "", nil),
                        make_wsreadstep(make_wsmessage(close, "", 1005), Buf1_1, true);
                        false -> case (Plen =:= 1) of
                            true -> writer_send_close(Writer, 1002, "invalid close payload length", nil),
                            make_wsreadstep(make_wsmessage(error, "invalid close payload length", 1002), Buf1_1, true);
                            false -> Code_1 = u16_be_at(Payload, 0),
                            Reason = case (Plen > 2) of
                                true -> al_sub(Payload, 2, Plen);
                                false -> ""
                            end,
                            case (not al_truthy(ws_valid_close_code_p(Code_1))) of
                                true -> writer_send_close(Writer, 1002, "invalid close status code", nil),
                                make_wsreadstep(make_wsmessage(error, "invalid close status code", 1002), Buf1_1, true);
                                false -> case (not al_truthy(ws_valid_utf8_p(Reason))) of
                                    true -> writer_send_close(Writer, 1007, "invalid UTF-8 in close reason", nil),
                                    make_wsreadstep(make_wsmessage(error, "invalid UTF-8 in close reason", 1007), Buf1_1, true);
                                    false -> writer_send_close(Writer, Code_1, Reason, nil),
                                    make_wsreadstep(make_wsmessage(close, Reason, Code_1), Buf1_1, true)
                                end
                            end
                        end
                    end;
                    false -> case (Opcode =:= 0) of
                        true -> case (FragOp =:= 0) of
                            true -> writer_send_close(Writer, 1002, "unexpected continuation frame", nil),
                            make_wsreadstep(make_wsmessage(error, "unexpected continuation frame", 1002), Buf1_1, true);
                            false -> case (al_len(Payload) > al_wrap((MaxFrameBytes - FragLen))) of
                                true -> writer_send_close(Writer, 1009, "fragmented message exceeds max-frame-bytes", nil),
                                make_wsreadstep(
                                    make_wsmessage(error, "fragmented message exceeds max-frame-bytes", 1009),
                                    Buf1_1,
                                    true
                                );
                                false -> Parts1 = case (al_len(Payload) =:= 0) of
                                    true -> FragParts;
                                    false -> al_cons(Payload, FragParts)
                                end,
                                case al_truthy(Fin) of
                                    true ->
                                        Full = bytes_concat(lists:reverse(Parts1)),
                                        case ((FragOp =:= 1) andalso (not al_truthy(ws_valid_utf8_p(Full)))) of
                                            true ->
                                                writer_send_close(Writer, 1007, "invalid UTF-8 in text message", nil),
                                                make_wsreadstep(make_wsmessage(error, "invalid UTF-8 in text message", 1007), Buf1_1, true);
                                            false ->
                                                Kind = case (FragOp =:= 1) of
                                                    true -> text;
                                                    false -> binary
                                                end,
                                                make_wsreadstep(make_wsmessage(Kind, Full, 0), Buf1_1, nil)
                                        end;
                                    false ->
                                        ws_read_message_loop(
                                            Fd,
                                            Buf1_1,
                                            IsClient,
                                            MaxFrameBytes,
                                            TimeoutMs,
                                            Writer,
                                            FragOp,
                                            al_wrap((FragLen + al_len(Payload))),
                                            Parts1
                                        )
                                end
                            end
                        end;
                        false -> case (FragOp > 0) of
                            true -> writer_send_close(Writer, 1002, "data frame interleaved in fragmented message", nil),
                            make_wsreadstep(
                                make_wsmessage(error, "data frame interleaved in fragmented message", 1002),
                                Buf1_1,
                                true
                            );
                            false -> case al_truthy(Fin) of
                                true -> case ((Opcode =:= 1) andalso (not al_truthy(ws_valid_utf8_p(Payload)))) of
                                    true ->
                                        writer_send_close(Writer, 1007, "invalid UTF-8 in text frame", nil),
                                        make_wsreadstep(make_wsmessage(error, "invalid UTF-8 in text frame", 1007), Buf1_1, true);
                                    false ->
                                        Kind_1 = case (Opcode =:= 1) of
                                            true -> text;
                                            false -> binary
                                        end,
                                        make_wsreadstep(make_wsmessage(Kind_1, Payload, 0), Buf1_1, nil)
                                end;
                                false -> ws_read_message_loop(
                                    Fd,
                                    Buf1_1,
                                    IsClient,
                                    MaxFrameBytes,
                                    TimeoutMs,
                                    Writer,
                                    Opcode,
                                    al_len(Payload),
                                    case (al_len(Payload) =:= 0) of
                                        true -> nil;
                                        false -> [Payload]
                                    end
                                )
                            end
                        end
                    end
                end
            end
        end;
        _ -> nil
    end.

%% After this side sent Close, keep reading (discarding in-flight data and Pong messages) until the
%% peer's Close, a protocol error, EOF, or the shared deadline; returns the terminating message or nil.
% local
% !caps: (!io !actors)
% -spec ws_drain_close_loop(integer(), string(), boolean(), integer(), pid(), integer()) -> wsmessage() | nil.
ws_drain_close_loop(Fd, Buf, IsClient, MaxFrameBytes, Writer, DeadlineNs) ->
    RemMs = al_div((DeadlineNs - sys_time_ns()), 1000000),
    case (RemMs =< 0) of
        true -> nil;
        false ->
            Step = ws_read_message_loop(Fd, Buf, IsClient, MaxFrameBytes, RemMs, Writer, 0, 0, nil),
            Msg = wsreadstep_msg(Step),
            case ((Msg =:= nil orelse Msg =:= []) orelse al_truthy(wsreadstep_terminal(Step))) of
                true -> Msg;
                false -> case ((wsmessage_kind(Msg) =:= close) orelse (wsmessage_kind(Msg) =:= error)) of
                    true -> Msg;
                    false -> ws_drain_close_loop(Fd, wsreadstep_next_buf(Step), IsClient, MaxFrameBytes, Writer, DeadlineNs)
                end
            end
    end.

%% Dedicated per-connection reader actor owning the leftover byte buffer and reassembly state.
%% Also collects the writer acknowledgements for the auto-Pong and Close frames it drives.
% local
% !caps: (!io !actors)
% -spec ws_reader_loop(integer(), string(), boolean(), integer(), pid(), boolean(), pid() | nil) -> atom().
ws_reader_loop(Fd, Buf, IsClient, MaxFrameBytes, Writer, Closed, Owner) ->
    Rself = self(),
    receive
        [down, P, _] when ((not (Owner =:= nil orelse Owner =:= [])) andalso (P =:= Owner)) -> 'owner-down';
        {wsreadmsg, ReplyTo, TimeoutMs} -> case al_truthy(Closed) of
            true ->
                (ReplyTo ! {wsreadans, Rself, nil}),
                ws_reader_loop(Fd, "", IsClient, MaxFrameBytes, Writer, true, Owner);
            false ->
                Step = ws_read_message_loop(Fd, Buf, IsClient, MaxFrameBytes, TimeoutMs, Writer, 0, 0, nil),
                Msg = wsreadstep_msg(Step),
                Buf1 = wsreadstep_next_buf(Step),
                IsTerm = wsreadstep_terminal(Step),
                (ReplyTo ! {wsreadans, Rself, Msg}),
                ws_reader_loop(
                    Fd,
                    case al_truthy(IsTerm) of
                        true -> "";
                        false -> Buf1
                    end,
                    IsClient,
                    MaxFrameBytes,
                    Writer,
                    IsTerm,
                    Owner
                )
        end;
        {wsreaderdrainclose, ReplyTo_1, TimeoutMs_1} -> case al_truthy(Closed) of
            true ->
                (ReplyTo_1 ! {wsreadans, Rself, nil}),
                stopped;
            false ->
                Msg_1 = ws_drain_close_loop(
                    Fd,
                    Buf,
                    IsClient,
                    MaxFrameBytes,
                    Writer,
                    (sys_time_ns() + (TimeoutMs_1 * 1000000))
                ),
                (ReplyTo_1 ! {wsreadans, Rself, Msg_1}),
                stopped
        end;
        {wsreaderstop, ReplyTo_2} -> (ReplyTo_2 ! {wsreadans, Rself, nil}),
        stopped;
        _ -> ws_reader_loop(Fd, Buf, IsClient, MaxFrameBytes, Writer, Closed, Owner)
    end.

%% Construct a WsConn spawning its dedicated writer and reader green actors (monitoring owner when set).
% local
% !caps: (!io !fs-ro !actors)
% -spec ws_make_conn(integer(), boolean(), wsopts(), string(), string(), #{string() => string()}, pid() | nil) -> wsconn().
ws_make_conn(Fd, IsClient, Opts, Leftover, Path, Headers, Owner) ->
    MaxFb = wsopts_max_frame_bytes(Opts),
    RdTmo = wsopts_read_timeout_ms(Opts),
    WrTmo = wsopts_write_timeout_ms(Opts),
    Writer = spawn(fun() -> al_apply(fun() -> case (not (Owner =:= nil orelse Owner =:= [])) of
        true -> erlang:monitor(process, Owner);
        false -> nil
    end,
    ws_writer_loop(Fd, IsClient, WrTmo, nil, nil, Owner) end, nil) end),
    Reader = spawn(fun() -> al_apply(fun() -> case (not (Owner =:= nil orelse Owner =:= [])) of
        true -> erlang:monitor(process, Owner);
        false -> nil
    end,
    ws_reader_loop(Fd, Leftover, IsClient, MaxFb, Writer, nil, Owner) end, nil) end),
    make_wsconn(Fd, IsClient, MaxFb, RdTmo, Writer, Reader, Path, Headers).

%% Return default WebSocket options (4 MiB max frame/message size, 30s read, 15s write, 200ms accept poll).
% -spec acr_ws_default_opts() -> wsopts().
acr_ws_default_opts() ->
    make_wsopts(4194304, 30000, 15000, 200).

%% Send an HTTP error response on a failed WebSocket Upgrade handshake.
% local
% !caps: !io
% -spec send_upgrade_reject(integer(), string(), string(), integer()) -> boolean().
send_upgrade_reject(Fd, StatusLine, Body, Tmo) ->
    Wire = (StatusLine ++ "Content-Type: text/plain\r\n" ++ "Content-Length: " ++ al_str(al_len(Body)) ++ "\r\n" ++ "Connection: close\r\n\r\n" ++ Body),
    tcp_write_all(Fd, Wire, Tmo).

%% Validate an HTTP/1.1 Upgrade request line "GET <path> HTTP/1.1", returning (? path).
% local
% -spec parse_ws_req_line(string()) -> string() | nil.
parse_ws_req_line(Line) ->
    Sp1 = bytes_find_byte(Line, 0, 32),
    case (Sp1 =< 0) of
        true -> nil;
        false ->
            Sp2 = bytes_find_byte(Line, al_wrap((Sp1 + 1)), 32),
            case ((Sp2 =< al_wrap((Sp1 + 1))) orelse (al_wrap((Sp2 + 1)) >= al_len(Line))) of
                true -> nil;
                false ->
                    Method = al_sub(Line, 0, Sp1),
                    Target = al_sub(Line, al_wrap((Sp1 + 1)), Sp2),
                    Ver = al_sub(Line, al_wrap((Sp2 + 1)), al_len(Line)),
                    case ((Method =:= "GET") andalso (Ver =:= "HTTP/1.1") andalso al_truthy(wire_atom_p(Target))) of
                        true -> Target;
                        false -> nil
                    end
            end
    end.

%% Return t if Host header value is non-empty, trimmed, and free of whitespace, CR, LF, or control bytes.
% local
% -spec ws_valid_host_p(string()) -> boolean().
ws_valid_host_p(Host) ->
    Trimmed = trim_ows(Host),
    case (al_len(Trimmed) > 0) of
        true ->
            case (Trimmed =:= Host) of true -> wire_atom_p(Trimmed); false -> nil end;
        false -> nil
    end.

%% Internal HTTP/1.1 Upgrade handshake allowing server connections to bind reader/writer lifetime to owner.
% local
% !caps: (!io !fs-ro !actors)
% -spec ws_upgrade_impl(integer(), wsopts(), pid() | nil) -> wsconn() | nil.
ws_upgrade_impl(Fd, Opts, Owner) ->
    RdTmo = wsopts_read_timeout_ms(Opts),
    WrTmo = wsopts_write_timeout_ms(Opts),
    case read_http_hdr_block(Fd, "", 16384, RdTmo, 0) of
        {wshdrerr, _, _} -> nil;
        {wshdrok, Block, Rest} -> Blen = al_len(Block),
        FirstCrlf = string_find(Block, "\r\n", 0),
        Rline = case (FirstCrlf >= 0) of
            true -> al_sub(Block, 0, FirstCrlf);
            false -> Block
        end,
        HdrStart = case (FirstCrlf >= 0) of
            true -> al_wrap((FirstCrlf + 2));
            false -> Blen
        end,
        Path = case al_truthy(head_framing_ok_p(Block)) of
            true -> parse_ws_req_line(Rline);
            false -> nil
        end,
        Hdrs = case (Path =:= nil orelse Path =:= []) of
            true -> nil;
            false -> parse_headers_loop(Block, HdrStart, Blen, #{})
        end,
        case ((Path =:= nil orelse Path =:= []) orelse (Hdrs =:= nil orelse Hdrs =:= [])) of
            true -> send_upgrade_reject(Fd, "HTTP/1.1 400 Bad Request\r\n", "Bad WebSocket Upgrade Request", WrTmo),
            nil;
            false -> case (not (al_map_get_or(Hdrs, "sec-websocket-version", "") =:= "13")) of
                true -> send_upgrade_reject(
                    Fd,
                    "HTTP/1.1 426 Upgrade Required\r\nSec-WebSocket-Version: 13\r\n",
                    "Unsupported WebSocket Version",
                    WrTmo
                ),
                nil;
                false -> case (not (al_truthy(ws_valid_host_p(al_map_get_or(Hdrs, "host", ""))) andalso
                    al_truthy(header_has_token_ci(al_map_get_or(Hdrs, "upgrade", ""), "websocket")) andalso
                    al_truthy(header_has_token_ci(al_map_get_or(Hdrs, "connection", ""), "upgrade")) andalso
                    al_truthy(ws_valid_client_key_p(al_map_get_or(Hdrs, "sec-websocket-key", ""))))) of
                    true -> send_upgrade_reject(
                        Fd,
                        "HTTP/1.1 400 Bad Request\r\n",
                        "Missing or Invalid WebSocket Headers",
                        WrTmo
                    ),
                    nil;
                    false -> Accept = acr_ws_accept_key(maps:get("sec-websocket-key", Hdrs, nil)),
                    Resp = ("HTTP/1.1 101 Switching Protocols\r\n" ++ "Upgrade: websocket\r\n" ++ "Connection: Upgrade\r\n" ++ "Sec-WebSocket-Accept: " ++ Accept ++ "\r\n\r\n"),
                    case (not al_truthy(tcp_write_all(Fd, Resp, WrTmo))) of
                        true -> nil;
                        false -> ws_make_conn(Fd, nil, Opts, Rest, Path, Hdrs, Owner)
                    end
                end
            end
        end;
        _ -> nil
    end.

%% Upgrade an already-accepted TCP socket fd via RFC 6455 HTTP/1.1 Upgrade handshake.
%% Returns WsConn on success, or sends 400/426 and returns nil on invalid handshake.
% !caps: (!io !fs-ro !actors)
% -spec acr_ws_upgrade(integer(), wsopts()) -> wsconn() | nil.
acr_ws_upgrade(Fd, Opts) ->
    ws_upgrade_impl(Fd, Opts, nil).

%% Validate HTTP/1.1 101 Switching Protocols response status line.
% local
% -spec ws_status_101_p(string()) -> boolean().
ws_status_101_p(Line) ->
    Sp1 = bytes_find_byte(Line, 0, 32),
    case (Sp1 =< 0) of
        true -> nil;
        false ->
            Ver = al_sub(Line, 0, Sp1),
            Sp2 = bytes_find_byte(Line, al_wrap((Sp1 + 1)), 32),
            Code = case (Sp2 >= 0) of
                true -> al_sub(Line, al_wrap((Sp1 + 1)), Sp2);
                false -> al_sub(Line, al_wrap((Sp1 + 1)), al_len(Line))
            end,
            ((Ver =:= "HTTP/1.1") andalso (Code =:= "101"))
    end.

%% Connect as a WebSocket client to host:port at path with custom WsOpts.
%% Generates a cryptographic 16-byte Sec-WebSocket-Key and verifies 101 + Sec-WebSocket-Accept exact match.
% !caps: (!io !fs-ro !actors)
% -spec acr_ws_connect_opts(string(), integer(), string(), wsopts()) -> wsconn() | nil.
acr_ws_connect_opts(Host, Port, Path, Opts) ->
    ReqPath = case (al_len(Path) > 0) of
        true -> Path;
        false -> "/"
    end,
    RdTmo = wsopts_read_timeout_ms(Opts),
    WrTmo = wsopts_write_timeout_ms(Opts),
    case (not (al_truthy(wire_atom_p(Host)) andalso al_truthy(wire_atom_p(ReqPath)))) of
        true -> nil;
        false ->
            Fd = acr_net:acr_tcp_connect_opt(Host, Port, RdTmo),
            case (Fd =:= nil orelse Fd =:= []) of
                true -> nil;
                false ->
                    Nonce16 = acr_ws_rand_bytes(16),
                    WsKey = acr_ws_base64_encode(Nonce16),
                    ExpectedAccept = acr_ws_accept_key(WsKey),
                    Req = ("GET " ++ ReqPath ++ " HTTP/1.1\r\n" ++ "Host: " ++ Host ++ ":" ++ al_str(Port) ++ "\r\n" ++ "Upgrade: websocket\r\n" ++ "Connection: Upgrade\r\n" ++ "Sec-WebSocket-Key: " ++ WsKey ++ "\r\n" ++ "Sec-WebSocket-Version: 13\r\n\r\n"),
                    case (not al_truthy(tcp_write_all(Fd, Req, WrTmo))) of
                        true ->
                            acr_net:acr_tcp_close(Fd),
                            nil;
                        false ->
                            case read_http_hdr_block(Fd, "", 16384, RdTmo, 0) of
                                {wshdrerr, _, _} -> acr_net:acr_tcp_close(Fd),
                                nil;
                                {wshdrok, Block, Rest} -> Blen = al_len(Block),
                                FirstCrlf = string_find(Block, "\r\n", 0),
                                Sline = case (FirstCrlf >= 0) of
                                    true -> al_sub(Block, 0, FirstCrlf);
                                    false -> Block
                                end,
                                HdrStart = case (FirstCrlf >= 0) of
                                    true -> al_wrap((FirstCrlf + 2));
                                    false -> Blen
                                end,
                                Hdrs = case (al_truthy(head_framing_ok_p(Block)) andalso al_truthy(ws_status_101_p(Sline))) of
                                    true -> parse_headers_loop(Block, HdrStart, Blen, #{});
                                    false -> nil
                                end,
                                case ((not (Hdrs =:= nil orelse Hdrs =:= [])) andalso
                                    al_truthy(header_has_token_ci(al_map_get_or(Hdrs, "upgrade", ""), "websocket")) andalso
                                    al_truthy(header_has_token_ci(al_map_get_or(Hdrs, "connection", ""), "upgrade")) andalso
                                    (not maps:is_key("sec-websocket-protocol", Hdrs)) andalso
                                    (not maps:is_key("sec-websocket-extensions", Hdrs)) andalso
                                    al_truthy(bytes_ct_eq(al_map_get_or(Hdrs, "sec-websocket-accept", ""), ExpectedAccept))) of
                                    true -> ws_make_conn(Fd, true, Opts, Rest, ReqPath, Hdrs, nil);
                                    false ->
                                        acr_net:acr_tcp_close(Fd),
                                        nil
                                end;
                                _ -> nil
                            end
                    end
            end
    end.

%% Connect as a WebSocket client to host:port at path using default WsOpts.
% !caps: (!io !fs-ro !actors)
% -spec acr_ws_connect(string(), integer(), string()) -> wsconn() | nil.
acr_ws_connect(Host, Port, Path) ->
    acr_ws_connect_opts(Host, Port, Path, acr_ws_default_opts()).

%% Send a complete RFC 6455 text frame (opcode 0x1, FIN=1), rejecting invalid UTF-8 and returning t on success.
% !caps: !actors
% -spec acr_ws_send_text(wsconn(), string()) -> boolean().
acr_ws_send_text(Conn, Text) ->
    case (not al_truthy(ws_valid_utf8_p(Text))) of
        true -> nil;
        false -> writer_send_frame(wsconn_writer(Conn), 1, true, Text)
    end.

%% Send a complete RFC 6455 binary frame (opcode 0x2, FIN=1), returning t on success.
% !caps: !actors
% -spec acr_ws_send_binary(wsconn(), string()) -> boolean().
acr_ws_send_binary(Conn, Data) ->
    writer_send_frame(wsconn_writer(Conn), 2, true, Data).

%% Send an individual data or continuation frame (opcode 0x0/0x1/0x2, explicit fin flag).
% !caps: !actors
% -spec acr_ws_send_fragment(wsconn(), integer(), boolean(), string()) -> boolean().
acr_ws_send_fragment(Conn, Opcode, Fin, Payload) ->
    case (not ((Opcode =:= 0) orelse (Opcode =:= 1) orelse (Opcode =:= 2))) of
        true -> nil;
        false -> case ((Opcode =:= 1) andalso al_truthy(Fin) andalso (not al_truthy(ws_valid_utf8_p(Payload)))) of
            true -> nil;
            false -> writer_send_frame(wsconn_writer(Conn), Opcode, Fin, Payload)
        end
    end.

%% Send an RFC 6455 Ping control frame (opcode 0x9, payload <= 125 bytes), returning t on success.
% !caps: !actors
% -spec acr_ws_ping(wsconn(), string()) -> boolean().
acr_ws_ping(Conn, Payload) ->
    case (al_len(Payload) > 125) of
        true -> nil;
        false -> writer_send_frame(wsconn_writer(Conn), 9, true, Payload)
    end.

%% Discard reader answers left over from an earlier call; receives are synchronous, so none are current.
% local
% !caps: !actors
% -spec ws_flush_read_answers() -> boolean().
ws_flush_read_answers() ->
    receive
        {wsreadans, _, _} -> ws_flush_read_answers()
    after 0 ->
        true
    end.

%% Retire a reader that missed its answer deadline: kill it, wait for its 'down so it can send nothing
%% more, then drop any answer it sent meanwhile, so a late answer can never satisfy a later receive.
% local
% !caps: !actors
% -spec ws_abandon_reader(pid()) -> boolean().
ws_abandon_reader(Reader) ->
    erlang:monitor(process, Reader),
    acr_supervisor:exit_actor(Reader, kill),
    receive
        [down, P, _] when (P =:= Reader) -> true
    after 1000 ->
        nil
    end,
    ws_flush_read_answers().

%% Receive the next WebSocket message with explicit timeout-ms (handling fragmentation and Ping->Pong).
%% Returns WsMessage on data/pong/close/protocol-error, or nil on EOF/timeout. A reader that does not
%% answer within timeout-ms + 5 s is killed, so the connection then reads as closed.
% !caps: !actors
% -spec acr_ws_recv_timeout(wsconn(), integer()) -> wsmessage() | nil.
acr_ws_recv_timeout(Conn, TimeoutMs) ->
    Me = self(),
    Reader = wsconn_reader(Conn),
    ws_flush_read_answers(),
    (Reader ! {wsreadmsg, Me, TimeoutMs}),
    case (TimeoutMs < 0) of
        true ->
            receive
                {wsreadans, From, Msg} when (From =:= Reader) -> Msg
            end;
        false ->
            receive
                {wsreadans, From_1, Msg_1} when (From_1 =:= Reader) -> Msg_1
            after al_wrap((TimeoutMs + 5000)) ->
                ws_abandon_reader(Reader),
                nil
            end
    end.

%% Receive the next WebSocket message using the connection's configured read timeout.
% !caps: !actors
% -spec acr_ws_recv(wsconn()) -> wsmessage() | nil.
acr_ws_recv(Conn) ->
    acr_ws_recv_timeout(Conn, wsconn_timeout_ms(Conn)).

%% Abandon a wedged Close handshake: kill the reader (and with it any TLS pump) and queue WsWriterStop,
%% which the writer runs as soon as its bounded in-progress write returns, closing the socket exactly once.
% local
% !caps: !actors
% -spec ws_force_teardown(wsconn()) -> boolean().
ws_force_teardown(Conn) ->
    Me = self(),
    Writer = wsconn_writer(Conn),
    Reader = wsconn_reader(Conn),
    acr_supervisor:exit_actor(Reader, kill),
    (Writer ! {wswriterstop, Me}),
    receive
        [down, P, _] when (P =:= Reader) -> true
    after 1000 ->
        nil
    end,
    ws_flush_read_answers().

%% Perform a clean, idempotent RFC 6455 Close handshake (validating UTF-8 reason and wire close code),
%% stop helper actors, drain monitor notices, and close fd. Returns nil for an invalid code/reason or
%% when the writer could not finish within 5 s (the connection is then torn down forcibly).
% !caps: !actors
% -spec acr_ws_close(wsconn(), integer(), string()) -> boolean().
acr_ws_close(Conn, Code, Reason) ->
    case ((not al_truthy(ws_valid_utf8_p(Reason))) orelse
        ((Code =< 0) andalso (al_len(Reason) > 0)) orelse
        ((Code > 0) andalso (not al_truthy(ws_valid_close_code_p(Code))))) of
        true -> nil;
        false ->
            Me = self(),
            Writer = wsconn_writer(Conn),
            Reader = wsconn_reader(Conn),
            ws_flush_read_answers(),
            ws_flush_write_acks(),
            erlang:monitor(process, Writer),
            erlang:monitor(process, Reader),
            (Writer ! {wswriteclose, Me, Code, Reason, nil}),
            WState = receive
                {wswriteack, From, _, Already} when (From =:= Writer) -> case al_truthy(Already) of
                    true -> already;
                    false -> sent
                end;
                [down, P, _] when (P =:= Writer) -> dead
            after 5000 ->
                timeout
            end,
            case (WState =:= dead) of
                true -> receive
                    [down, P_1, _] when (P_1 =:= Reader) -> true
                after 50 ->
                    true
                end,
                true;
                false -> case (WState =:= timeout) of
                    true -> ws_force_teardown(Conn),
                    nil;
                    false -> case (WState =:= sent) of
                        true -> (Reader ! {wsreaderdrainclose, Me, 500});
                        false -> (Reader ! {wsreaderstop, Me})
                    end,
                    begin
                        Answered = receive
                            {wsreadans, From_1, _} when (From_1 =:= Reader) -> true;
                            [down, P_2, _] when (P_2 =:= Reader) -> true
                        after 1500 ->
                            nil
                        end,
                        case al_truthy(Answered) of
                            true -> nil;
                            false -> acr_supervisor:exit_actor(Reader, kill)
                        end
                    end,
                    (Writer ! {wswriterstop, Me}),
                    receive
                        {wswriteack, From_2, _, _} when (From_2 =:= Writer) -> true;
                        [down, P_3, _] when (P_3 =:= Writer) -> true
                    after 2000 ->
                        nil
                    end,
                    receive
                        [down, P_4, _] when (P_4 =:= Writer) -> true
                    after 200 ->
                        nil
                    end,
                    receive
                        [down, P_5, _] when (P_5 =:= Reader) -> true
                    after 200 ->
                        nil
                    end,
                    ws_flush_read_answers(),
                    true
                end
            end
    end.

%% Per-connection green actor: performs Upgrade handshake, invokes user handler, and cleans up.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec ws_conn_actor(integer(), fun((wsconn()) -> R), wsopts(), pid()) -> atom().
ws_conn_actor(Cfd, Handler, Opts, Reaper) ->
    Conn = ws_upgrade_impl(Cfd, Opts, self()),
    case (Conn =:= nil orelse Conn =:= []) of
        true ->
            acr_net:acr_tcp_close(Cfd),
            (Reaper ! {wsreaperclosed, self()}),
            'bad-upgrade';
        false ->
            (Reaper ! {wsreapertrack, self(), wsconn_writer(Conn), wsconn_reader(Conn)}),
            Handler(Conn),
            acr_ws_close(Conn, 1000, ""),
            (Reaper ! {wsreaperclosed, self()}),
            ok
    end.

%% Cleanly close socket fd and terminate helper actors when a WebSocket connection actor crashes.
% local
% !caps: (!io !actors)
% -spec ws_reaper_cleanup(wsconntrack()) -> boolean().
ws_reaper_cleanup(Tr) ->
    W = wsconntrack_writer(Tr),
    R = wsconntrack_reader(Tr),
    acr_net:acr_tcp_close(wsconntrack_cfd(Tr)),
    case (not (R =:= nil orelse R =:= [])) of
        true -> acr_supervisor:exit_actor(R, kill);
        false -> nil
    end,
    case (not (W =:= nil orelse W =:= [])) of
        true -> acr_supervisor:exit_actor(W, kill);
        false -> nil
    end,
    true.

%% Close every active connection socket, monitor helper actors, kill all active actors, and return the
%% grouped set of handles still owing a 'down notice.
% local
% !caps: (!io !actors)
% -spec ws_reaper_kill_all(#{pid() => wsconntrack()}, list(pid()), wspendingdowns()) -> wspendingdowns().
ws_reaper_kill_all(Active, Pids, Pending) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> Pending;
        false ->
            Cpid = al_car(Pids),
            Tr = maps:get(Cpid, Active, nil),
            W = wsconntrack_writer(Tr),
            R = wsconntrack_reader(Tr),
            P1 = make_wspendingdowns(
                al_put(wspendingdowns_conns(Pending), Cpid, true),
                wspendingdowns_writers(Pending),
                wspendingdowns_readers(Pending)
            ),
            P2 = case (not (R =:= nil orelse R =:= [])) of
                true ->
                    erlang:monitor(process, R),
                    make_wspendingdowns(
                        wspendingdowns_conns(P1),
                        wspendingdowns_writers(P1),
                        al_put(wspendingdowns_readers(P1), R, true)
                    );
                false -> P1
            end,
            P3 = case (not (W =:= nil orelse W =:= [])) of
                true ->
                    erlang:monitor(process, W),
                    make_wspendingdowns(
                        wspendingdowns_conns(P2),
                        al_put(wspendingdowns_writers(P2), W, true),
                        wspendingdowns_readers(P2)
                    );
                false -> P2
            end,
            acr_net:acr_tcp_close(wsconntrack_cfd(Tr)),
            acr_supervisor:exit_actor(Cpid, kill),
            case (not (R =:= nil orelse R =:= [])) of
                true -> acr_supervisor:exit_actor(R, kill);
                false -> nil
            end,
            case (not (W =:= nil orelse W =:= [])) of
                true -> acr_supervisor:exit_actor(W, kill);
                false -> nil
            end,
            ws_reaper_kill_all(Active, al_cdr(Pids), P3)
    end.

%% Count of killed actors still owing a 'down notice across all three protocol maps.
% local
% -spec ws_pending_downs_count(wspendingdowns()) -> integer().
ws_pending_downs_count(Pending) ->
    al_wrap((al_len(wspendingdowns_conns(Pending)) + al_wrap((al_len(wspendingdowns_writers(Pending)) + al_len(wspendingdowns_readers(Pending)))))).

%% Wait for 'down from every killed connection/reader/writer actor (or deadline), cleaning up late arrivals.
% local
% !caps: (!io !actors)
% -spec ws_reaper_await_downs(wspendingdowns(), integer()) -> boolean().
ws_reaper_await_downs(Pending, DeadlineNs) ->
    case (ws_pending_downs_count(Pending) =:= 0) of
        true -> true;
        false ->
            RemMs = al_div((DeadlineNs - sys_time_ns()), 1000000),
            case (RemMs =< 0) of
                true -> nil;
                false ->
                    receive
                        [down, P, _] -> ws_reaper_await_downs(
                            case is_pid(P) of
                                true ->
                                    Cm = wspendingdowns_conns(Pending),
                                    Wm = wspendingdowns_writers(Pending),
                                    Rm = wspendingdowns_readers(Pending),
                                    make_wspendingdowns(
                                        case maps:is_key(P, Cm) of
                                            true -> maps:remove(P, Cm);
                                            false -> Cm
                                        end,
                                        case maps:is_key(P, Wm) of
                                            true -> maps:remove(P, Wm);
                                            false -> Wm
                                        end,
                                        case maps:is_key(P, Rm) of
                                            true -> maps:remove(P, Rm);
                                            false -> Rm
                                        end
                                    );
                                false -> Pending
                            end,
                            DeadlineNs
                        );
                        {wsreapertrack, _, Writer, Reader} -> erlang:monitor(process, Reader),
                        erlang:monitor(process, Writer),
                        acr_supervisor:exit_actor(Reader, kill),
                        acr_supervisor:exit_actor(Writer, kill),
                        ws_reaper_await_downs(
                            make_wspendingdowns(
                                wspendingdowns_conns(Pending),
                                al_put(wspendingdowns_writers(Pending), Writer, true),
                                al_put(wspendingdowns_readers(Pending), Reader, true)
                            ),
                            DeadlineNs
                        );
                        {wsreaperaccept, Cfd} -> acr_net:acr_tcp_close(Cfd),
                        ws_reaper_await_downs(Pending, DeadlineNs)
                    after RemMs ->
                        nil
                    end
            end
    end.

%% Connection spawner & crash-cleanup reaper for supervised WebSocket servers.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec ws_reaper_loop(fun((wsconn()) -> R), wsopts(), pid(), #{pid() => wsconntrack()}) -> atom().
ws_reaper_loop(Handler, Opts, ReaperSelf, Active) ->
    receive
        [down, Cpid, Reason] -> case (is_pid(Cpid) andalso maps:is_key(Cpid, Active)) of
            true ->
                case (not (Reason =:= normal)) of
                    true -> ws_reaper_cleanup(maps:get(Cpid, Active, nil));
                    false -> nil
                end,
                ws_reaper_loop(Handler, Opts, ReaperSelf, maps:remove(Cpid, Active));
            false -> ws_reaper_loop(Handler, Opts, ReaperSelf, Active)
        end;
        {wsreaperaccept, Cfd} -> Cpid_1 = spawn(fun() -> al_apply(fun() -> ws_conn_actor(Cfd, Handler, Opts, ReaperSelf) end, nil) end),
        erlang:monitor(process, Cpid_1),
        ws_reaper_loop(Handler, Opts, ReaperSelf, al_put(Active, Cpid_1, make_wsconntrack(Cfd, nil, nil)));
        {wsreapertrack, Cpid_2, Writer, Reader} -> case maps:is_key(Cpid_2, Active) of
            true ->
                Tr = maps:get(Cpid_2, Active, nil),
                ws_reaper_loop(
                    Handler,
                    Opts,
                    ReaperSelf,
                    al_put(Active, Cpid_2, make_wsconntrack(wsconntrack_cfd(Tr), Writer, Reader))
                );
            false -> ws_reaper_loop(Handler, Opts, ReaperSelf, Active)
        end;
        {wsreaperclosed, Cpid_3} -> ws_reaper_loop(
            Handler,
            Opts,
            ReaperSelf,
            case maps:is_key(Cpid_3, Active) of
                true -> maps:remove(Cpid_3, Active);
                false -> Active
            end
        );
        {wsreaperstop, ReplyTo} -> begin
            Pending = ws_reaper_kill_all(Active, maps:keys(Active), make_wspendingdowns(#{}, #{}, #{})),
            ws_reaper_await_downs(Pending, (sys_time_ns() + 2000000000))
        end,
        (ReplyTo ! {wsreaperstopped, ReaperSelf}),
        stopped;
        _ -> ws_reaper_loop(Handler, Opts, ReaperSelf, Active)
    end.

%% Supervised TCP accept loop forwarding each accepted socket to the WebSocket reaper.
% local
% !caps: (!io !actors)
% -spec ws_accept_loop(integer(), pid(), integer()) -> atom().
ws_accept_loop(Lfd, Reaper, PollMs) ->
    Cfd = acr_net:acr_tcp_accept_opt(Lfd, PollMs),
    case (not (Cfd =:= nil orelse Cfd =:= [])) of
        true -> (Reaper ! {wsreaperaccept, Cfd});
        false -> nil
    end,
    ws_accept_loop(Lfd, Reaper, PollMs).

%% Start a supervised green-actor WebSocket server on port (0 = ephemeral) with custom WsOpts.
% !caps: (!io !fs-ro !actors !e)
% -spec acr_ws_serve_opts(integer(), fun((wsconn()) -> R), wsopts()) -> wsserver() | nil.
acr_ws_serve_opts(Port, Handler, Opts) ->
    Lp = acr_net:acr_tcp_listen_opt(Port),
    case (Lp =:= nil orelse Lp =:= []) of
        true -> nil;
        false ->
            Lfd = al_car(Lp),
            BoundPort = al_cdr(Lp),
            PollMs = wsopts_accept_poll_ms(Opts),
            Reaper = spawn(fun() -> al_apply(fun() -> ws_reaper_loop(Handler, Opts, self(), #{}) end, nil) end),
            Specs = [acr_supervisor:acr_child_spec('ws-listener', fun() -> ws_accept_loop(Lfd, Reaper, PollMs) end)],
            SupPid = acr_supervisor:start_supervisor_typed_opts('one-for-one', Specs, 100, 60),
            _Ready = receive
                ['sup-ready', P, _] when (P =:= SupPid) -> ok
            after 5000 ->
                timeout
            end,
            make_wsserver(Lfd, BoundPort, SupPid, Reaper)
    end.

%% Start a supervised green-actor WebSocket server on port (0 = ephemeral) with default WsOpts.
% !caps: (!io !fs-ro !actors !e)
% -spec acr_ws_serve(integer(), fun((wsconn()) -> R)) -> wsserver() | nil.
acr_ws_serve(Port, Handler) ->
    acr_ws_serve_opts(Port, Handler, acr_ws_default_opts()).

%% Return the bound TCP port number of a running WebSocket server.
% -spec acr_ws_port(wsserver()) -> integer().
acr_ws_port(Srv) ->
    wsserver_port(Srv).

%% Cleanly stop a running WebSocket server: stop supervisor, close listener socket, stop reaper.
% !caps: (!io !actors)
% -spec acr_ws_stop(wsserver()) -> boolean().
acr_ws_stop(Srv) ->
    SupPid = wsserver_sup(Srv),
    Lfd = wsserver_lfd(Srv),
    Reaper = wsserver_reaper(Srv),
    Me = self(),
    (SupPid ! [stop | [Me]]),
    acr_net:acr_tcp_close(Lfd),
    receive
        ['sup-stopped', P] when (P =:= SupPid) -> ok
    after 5000 ->
        timeout
    end,
    (Reaper ! {wsreaperstop, Me}),
    receive
        {wsreaperstopped, P_1} when (P_1 =:= Reaper) -> ok
    after 5000 ->
        timeout
    end,
    true.

make_wssrd(Buf, Off, Pend, PendLen, Need, FragOp, FragLen, FragParts, FragCount, Eof, Closed, PongOut, PongPend) -> #wssrd{buf = Buf, off = Off, pend = Pend, pend_len = PendLen, need = Need, frag_op = FragOp, frag_len = FragLen, frag_parts = FragParts, frag_count = FragCount, eof = Eof, closed = Closed, pong_out = PongOut, pong_pend = PongPend}.
wssrd_p(X) -> is_record(X, wssrd).
wssrd_buf(#wssrd{buf = Val}) -> Val.
wssrd_with_buf(Rec, Val) -> Rec#wssrd{buf = Val}.
wssrd_off(#wssrd{off = Val}) -> Val.
wssrd_with_off(Rec, Val) -> Rec#wssrd{off = Val}.
wssrd_pend(#wssrd{pend = Val}) -> Val.
wssrd_with_pend(Rec, Val) -> Rec#wssrd{pend = Val}.
wssrd_pend_len(#wssrd{pend_len = Val}) -> Val.
wssrd_with_pend_len(Rec, Val) -> Rec#wssrd{pend_len = Val}.
wssrd_need(#wssrd{need = Val}) -> Val.
wssrd_with_need(Rec, Val) -> Rec#wssrd{need = Val}.
wssrd_frag_op(#wssrd{frag_op = Val}) -> Val.
wssrd_with_frag_op(Rec, Val) -> Rec#wssrd{frag_op = Val}.
wssrd_frag_len(#wssrd{frag_len = Val}) -> Val.
wssrd_with_frag_len(Rec, Val) -> Rec#wssrd{frag_len = Val}.
wssrd_frag_parts(#wssrd{frag_parts = Val}) -> Val.
wssrd_with_frag_parts(Rec, Val) -> Rec#wssrd{frag_parts = Val}.
wssrd_frag_count(#wssrd{frag_count = Val}) -> Val.
wssrd_with_frag_count(Rec, Val) -> Rec#wssrd{frag_count = Val}.
wssrd_eof(#wssrd{eof = Val}) -> Val.
wssrd_with_eof(Rec, Val) -> Rec#wssrd{eof = Val}.
wssrd_closed(#wssrd{closed = Val}) -> Val.
wssrd_with_closed(Rec, Val) -> Rec#wssrd{closed = Val}.
wssrd_pong_out(#wssrd{pong_out = Val}) -> Val.
wssrd_with_pong_out(Rec, Val) -> Rec#wssrd{pong_out = Val}.
wssrd_pong_pend(#wssrd{pong_pend = Val}) -> Val.
wssrd_with_pong_pend(Rec, Val) -> Rec#wssrd{pong_pend = Val}.

make_wssrdout(St, Msg) -> #wssrdout{st = St, msg = Msg}.
wssrdout_p(X) -> is_record(X, wssrdout).
wssrdout_st(#wssrdout{st = Val}) -> Val.
wssrdout_with_st(Rec, Val) -> Rec#wssrdout{st = Val}.
wssrdout_msg(#wssrdout{msg = Val}) -> Val.
wssrdout_with_msg(Rec, Val) -> Rec#wssrdout{msg = Val}.

%% Extract the underlying TCP socket descriptor from a TLSConnection.
% local
% -spec wss_tls_fd(acr_tls:tlsconnection()) -> integer().
wss_tls_fd(Conn) ->
    case Conn of
        _ -> f;
        _ -> nil
    end.

%% Traffic secret protecting records this endpoint receives; it changes whenever the peer's KeyUpdate
%% is applied, which lets the pump notice an update the writer may owe.
% local
% -spec wss_peer_secret(acr_tls:tlsconnection()) -> string().
wss_peer_secret(Conn) ->
    case Conn of
        _ -> case al_truthy(client) of
            true -> 's-secret';
            false -> 'c-secret'
        end;
        _ -> nil
    end.

%% True when the TLS state records that this endpoint owes the peer a KeyUpdate.
% local
% -spec wss_update_owed_p(acr_tls:tlsconnection()) -> boolean().
wss_update_owed_p(Conn) ->
    acr_tls:acr_tls_update_owed(Conn).

%% Write complete plaintext data through TLS, returning the updated connection or nil (socket closed).
% local
% !caps: !io
% -spec wss_tls_write_all(acr_tls:tlsconnection(), string()) -> acr_tls:tlsconnection() | nil.
wss_tls_write_all(Conn, Data) ->
    acr_tls:acr_tls_write(Conn, Data).

%% Milliseconds left before an absolute deadline (at least 1 while time remains, 0 once expired).
% local
% !caps: !io
% -spec wss_ms_left(integer()) -> integer().
wss_ms_left(DeadlineNs) ->
    Left = (DeadlineNs - sys_time_ns()),
    case (Left =< 0) of
        true -> 0;
        false -> (al_div(Left, 1000000) + 1)
    end.

%% Absolute deadline for a relative timeout, or -1 for an infinite (negative) timeout.
% local
% !caps: !io
% -spec wss_deadline(integer()) -> integer().
wss_deadline(TimeoutMs) ->
    case (TimeoutMs < 0) of
        true -> -1;
        false -> (sys_time_ns() + (TimeoutMs * 1000000))
    end.

%% Read HTTP headers from TLS until "\r\n\r\n" (bounded by max-bytes and one absolute deadline). A nil
%% TLS read is terminal, so every error returns the latest state for the caller to close.
% local
% !caps: !io
% -spec wss_tls_read_http_hdr(acr_tls:tlsconnection(), string(), integer(), integer(), integer(), integer()) -> wsstlshdr().
wss_tls_read_http_hdr(Conn, Buf, MaxBytes, DeadlineNs, ScanFrom, EmptyBudget) ->
    Blen = al_len(Buf),
    Idx = case (Blen =:= 0) of
        true -> -1;
        false -> string_find(Buf, "\r\n\r\n", ScanFrom)
    end,
    case (Idx >= 0) of
        true -> case (Idx > MaxBytes) of
            true -> {wsstlshdrerr, Conn, 'too-large', "header too large"};
            false ->
                After = al_wrap((Idx + 4)),
                {wsstlshdrok, Conn, al_sub(Buf, 0, Idx), case (After =:= Blen) of
    true -> "";
    false -> al_sub(Buf, After, Blen)
end}
        end;
        false -> case (Blen >= al_wrap((MaxBytes + 4))) of
            true -> {wsstlshdrerr, Conn, 'too-large', "header too large"};
            false -> Ms = wss_ms_left(DeadlineNs),
            case (Ms =< 0) of
                true -> {wsstlshdrerr, Conn, timeout, "header read timeout"};
                false ->
                    Rd = acr_tls:acr_tls_read(Conn, Ms),
                    case (Rd =:= nil orelse Rd =:= []) of
                        true -> {wsstlshdrerr, Conn, eof, "tls read failed"};
                        false -> case (not is_list(al_cdr(Rd))) of
                            true -> {wsstlshdrerr, al_car(Rd), eof, "unexpected eof in headers"};
                            false -> case (al_len(al_cdr(Rd)) =:= 0) of
                                true -> case (EmptyBudget =< 0) of
                                    true -> {wsstlshdrerr, al_car(Rd), eof, "empty record flood"};
                                    false -> wss_tls_read_http_hdr(al_car(Rd), Buf, MaxBytes, DeadlineNs, ScanFrom, al_wrap((EmptyBudget - 1)))
                                end;
                                false -> wss_tls_read_http_hdr(
                                    al_car(Rd),
                                    (Buf ++ al_cdr(Rd)),
                                    MaxBytes,
                                    DeadlineNs,
                                    case (Blen > 3) of
                                        true -> al_wrap((Blen - 3));
                                        false -> 0
                                    end,
                                    32
                                )
                            end
                        end
                    end
            end
        end
    end.

%% Finish parsing once header and payload length are known: wait for the whole frame, then unmask it.
% local
% -spec wss_parse_body(string(), integer(), integer(), boolean(), integer(), boolean(), integer(), integer()) -> wssparse().
wss_parse_body(Buf, Off, N, Fin, Opcode, Masked, Hlen, Plen) ->
    Mlen = case al_truthy(Masked) of
        true -> 4;
        false -> 0
    end,
    Total = al_wrap((al_wrap((Hlen + Mlen)) + Plen)),
    case (N < Total) of
        true -> {wssparseneed, Total};
        false ->
            Pstart = al_wrap((Off + al_wrap((Hlen + Mlen)))),
            {wssparseframe, Fin, Opcode, case al_truthy(Masked) of
    true -> ws_unmask(Buf, Pstart, Plen, al_wrap((Off + Hlen)));
    false -> al_sub(Buf, Pstart, al_wrap((Pstart + Plen)))
end, Total}
    end.

%% Parse and validate one RFC 6455 frame at buf[off..]: RSV, opcode, control-frame FIN and length,
%% mask direction, minimal length encoding, and max-frame-bytes, reporting errors as soon as known.
% local
% -spec wss_parse_frame(string(), integer(), boolean(), integer()) -> wssparse().
wss_parse_frame(Buf, Off, IsClient, MaxFrameBytes) ->
    N = al_wrap((al_len(Buf) - Off)),
    case (N < 2) of
        true -> {wssparseneed, 2};
        false ->
            B0 = al_at(Buf, Off),
            B1 = al_at(Buf, al_wrap((Off + 1))),
            Fin = (not ((B0 band 128) =:= 0)),
            Rsv = (B0 band 112),
            Opcode = (B0 band 15),
            Masked = (not ((B1 band 128) =:= 0)),
            Len7 = (B1 band 127),
            IsCtrl = (Opcode >= 8),
            Hlen = case (Len7 =:= 126) of
                true -> 4;
                false -> case (Len7 =:= 127) of
                    true -> 10;
                    false -> 2
                end
            end,
            case (not (Rsv =:= 0)) of
                true -> {wssparseerr, 1002, "non-zero RSV bits"};
                false -> case (not al_truthy(ws_valid_opcode_p(Opcode))) of
                    true -> {wssparseerr, 1002, "unsupported opcode"};
                    false -> case (al_truthy(IsCtrl) andalso (not al_truthy(Fin))) of
                        true -> {wssparseerr, 1002, "fragmented control frame"};
                        false -> case (al_truthy(IsCtrl) andalso (Len7 > 125)) of
                            true -> {wssparseerr, 1002, "control frame payload > 125"};
                            false -> case ((not al_truthy(IsClient)) andalso (not al_truthy(Masked))) of
                                true -> {wssparseerr, 1002, "unmasked client frame"};
                                false -> case (al_truthy(IsClient) andalso al_truthy(Masked)) of
                                    true -> {wssparseerr, 1002, "masked server frame"};
                                    false -> case (Len7 =< 125) of
                                        true -> case (Len7 > MaxFrameBytes) of
                                            true -> {wssparseerr, 1009, "frame exceeds max-frame-bytes"};
                                            false -> wss_parse_body(Buf, Off, N, Fin, Opcode, Masked, 2, Len7)
                                        end;
                                        false -> case (N < Hlen) of
                                            true -> {wssparseneed, Hlen};
                                            false -> case (Len7 =:= 126) of
                                                true -> Plen = u16_be_at(Buf, al_wrap((Off + 2))),
                                                case (Plen < 126) of
                                                    true -> {wssparseerr, 1002, "non-minimal 16-bit payload length"};
                                                    false -> case (Plen > MaxFrameBytes) of
                                                        true -> {wssparseerr, 1009, "frame exceeds max-frame-bytes"};
                                                        false -> wss_parse_body(Buf, Off, N, Fin, Opcode, Masked, 4, Plen)
                                                    end
                                                end;
                                                false -> Hi = u32_be_at(Buf, al_wrap((Off + 2))),
                                                Lo = u32_be_at(Buf, al_wrap((Off + 6))),
                                                MaxHi = (MaxFrameBytes bsr 32),
                                                MaxLo = (MaxFrameBytes band 4294967295),
                                                case (not ((Hi band 2147483648) =:= 0)) of
                                                    true -> {wssparseerr, 1002, "64-bit payload length has MSB set"};
                                                    false -> case ((Hi =:= 0) andalso (Lo < 65536)) of
                                                        true -> {wssparseerr, 1002, "non-minimal 64-bit payload length"};
                                                        false -> case ((Hi > MaxHi) orelse ((Hi =:= MaxHi) andalso (Lo > MaxLo))) of
                                                            true -> {wssparseerr, 1009, "frame exceeds max-frame-bytes"};
                                                            false -> wss_parse_body(Buf, Off, N, Fin, Opcode, Masked, 10, (al_wrap((Hi bsl 32)) bor Lo))
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Maximum frames (including empty continuations) in one fragmented message.
% local
% -spec wss_max_fragments() -> integer().
wss_max_fragments() ->
    65536.

%% Plaintext chunks the pump may forward before it must wait for reader credit.
% local
% -spec wss_pump_window() -> integer().
wss_pump_window() ->
    16.

%% Fresh reader state holding the plaintext left over from the HTTP upgrade.
% local
% -spec wss_rd_init(string()) -> wssrd().
wss_rd_init(Leftover) ->
    make_wssrd(Leftover, 0, nil, 0, 2, 0, 0, nil, 0, nil, nil, nil, nil).

%% Copy a reader state with new buffer position, need, and fragment state.
% local
% -spec wss_rd_with(wssrd(), string(), integer(), integer(), integer(), integer(), list(string()), integer()) -> wssrd().
wss_rd_with(St, Buf, Off, Need, FragOp, FragLen, FragParts, FragCount) ->
    make_wssrd(
        Buf,
        Off,
        wssrd_pend(St),
        wssrd_pend_len(St),
        Need,
        FragOp,
        FragLen,
        FragParts,
        FragCount,
        wssrd_eof(St),
        wssrd_closed(St),
        wssrd_pong_out(St),
        wssrd_pong_pend(St)
    ).

%% Terminal reader state: every buffer released and further reads answered with nil.
% local
% -spec wss_rd_closed(wssrd()) -> wssrd().
wss_rd_closed(St) ->
    make_wssrd("", 0, nil, 0, 2, 0, 0, nil, 0, true, true, nil, nil).

%% Join pending chunks onto the unread tail of buf in one copy.
% local
% -spec wss_rd_compact(wssrd()) -> wssrd().
wss_rd_compact(St) ->
    Buf = wssrd_buf(St),
    Tail = al_sub(Buf, wssrd_off(St), al_len(Buf)),
    make_wssrd(
        bytes_concat(al_cons(Tail, lists:reverse(wssrd_pend(St)))),
        0,
        nil,
        0,
        wssrd_need(St),
        wssrd_frag_op(St),
        wssrd_frag_len(St),
        wssrd_frag_parts(St),
        wssrd_frag_count(St),
        wssrd_eof(St),
        wssrd_closed(St),
        wssrd_pong_out(St),
        wssrd_pong_pend(St)
    ).

%% Queue one plaintext chunk from the pump without copying the buffer.
% local
% -spec wss_rd_add_chunk(wssrd(), string()) -> wssrd().
wss_rd_add_chunk(St, Chunk) ->
    make_wssrd(
        wssrd_buf(St),
        wssrd_off(St),
        al_cons(Chunk, wssrd_pend(St)),
        al_wrap((wssrd_pend_len(St) + al_len(Chunk))),
        wssrd_need(St),
        wssrd_frag_op(St),
        wssrd_frag_len(St),
        wssrd_frag_parts(St),
        wssrd_frag_count(St),
        wssrd_eof(St),
        wssrd_closed(St),
        wssrd_pong_out(St),
        wssrd_pong_pend(St)
    ).

%% Record that the pump finished (TLS EOF, close_notify, or a terminal TLS error).
% local
% -spec wss_rd_set_eof(wssrd()) -> wssrd().
wss_rd_set_eof(St) ->
    make_wssrd(
        wssrd_buf(St),
        wssrd_off(St),
        wssrd_pend(St),
        wssrd_pend_len(St),
        wssrd_need(St),
        wssrd_frag_op(St),
        wssrd_frag_len(St),
        wssrd_frag_parts(St),
        wssrd_frag_count(St),
        true,
        wssrd_closed(St),
        wssrd_pong_out(St),
        wssrd_pong_pend(St)
    ).

%% Copy a reader state with a new auto-Pong window (in-flight flag and pending Ping payload).
% local
% -spec wss_rd_pong(wssrd(), boolean(), string() | nil) -> wssrd().
wss_rd_pong(St, Out, Pending) ->
    make_wssrd(
        wssrd_buf(St),
        wssrd_off(St),
        wssrd_pend(St),
        wssrd_pend_len(St),
        wssrd_need(St),
        wssrd_frag_op(St),
        wssrd_frag_len(St),
        wssrd_frag_parts(St),
        wssrd_frag_count(St),
        wssrd_eof(St),
        wssrd_closed(St),
        Out,
        Pending
    ).

%% Queue a frame on the writer without waiting for its acknowledgement, so a backpressured writer cannot
%% stretch a receive past its deadline; the acknowledgement comes back to this reader.
% local
% !caps: !actors
% -spec wss_post_frame(pid(), integer(), string()) -> boolean().
wss_post_frame(Writer, Opcode, Payload) ->
    Me = self(),
    (Writer ! {wswriteframe, Me, Opcode, true, Payload}).

%% Answer a Ping. At most one Pong is in flight: while the writer has not acknowledged it, only the
%% latest Ping payload is remembered (RFC 6455 5.5.3), so a Ping flood cannot queue unbounded Pong
%% records on the writer or acknowledgements on this reader.
% local
% !caps: !actors
% -spec wss_rd_queue_pong(wssrd(), pid(), string()) -> wssrd().
wss_rd_queue_pong(St, Writer, Payload) ->
    case al_truthy(wssrd_pong_out(St)) of
        true -> wss_rd_pong(St, true, Payload);
        false ->
            wss_post_frame(Writer, 10, Payload),
            wss_rd_pong(St, true, nil)
    end.

%% A writer acknowledgement retires the in-flight Pong: send the latest pending Ping's Pong, if any,
%% or leave the window empty. Terminal states ignore it (only the Close acknowledgement remains).
% local
% !caps: !actors
% -spec wss_rd_pong_acked(wssrd(), pid()) -> wssrd().
wss_rd_pong_acked(St, Writer) ->
    Pending = wssrd_pong_pend(St),
    case al_truthy(wssrd_closed(St)) of
        true -> St;
        false -> case (Pending =:= nil orelse Pending =:= []) of
            true -> wss_rd_pong(St, nil, nil);
            false -> wss_post_frame(Writer, 10, Pending),
            wss_rd_pong(St, true, nil)
        end
    end.

%% Queue a Close frame (at most once per connection) on the writer, optionally closing the transport.
% local
% !caps: !actors
% -spec wss_post_close(pid(), integer(), string(), boolean()) -> boolean().
wss_post_close(Writer, Code, Reason, Shutdown) ->
    Me = self(),
    (Writer ! {wswriteclose, Me, Code, Reason, Shutdown}).

%% Fail the connection with a protocol error: queue the Close and deliver a terminal 'error message.
% local
% !caps: !actors
% -spec wss_rd_fail(pid(), integer(), string()) -> wssrdout().
wss_rd_fail(Writer, Code, Detail) ->
    wss_post_close(Writer, Code, Detail, nil),
    make_wssrdout(wss_rd_closed(wss_rd_init("")), make_wsmessage(error, Detail, Code)).

%% Handle a validated peer Close frame: check status code and UTF-8 reason, echo Close, and finish.
% local
% !caps: !actors
% -spec wss_rd_close_frame(pid(), string()) -> wssrdout().
wss_rd_close_frame(Writer, Payload) ->
    Plen = al_len(Payload),
    Done = wss_rd_closed(wss_rd_init("")),
    case (Plen =:= 0) of
        true -> wss_post_close(Writer, 0, "", nil),
        make_wssrdout(Done, make_wsmessage(close, "", 1005));
        false -> case (Plen =:= 1) of
            true -> wss_rd_fail(Writer, 1002, "invalid close payload length");
            false -> Code = u16_be_at(Payload, 0),
            Reason = case (Plen > 2) of
                true -> al_sub(Payload, 2, Plen);
                false -> ""
            end,
            case (not al_truthy(ws_valid_close_code_p(Code))) of
                true -> wss_rd_fail(Writer, 1002, "invalid close status code");
                false -> case (not al_truthy(ws_valid_utf8_p(Reason))) of
                    true -> wss_rd_fail(Writer, 1007, "invalid UTF-8 in close reason");
                    false -> wss_post_close(Writer, Code, Reason, nil),
                    make_wssrdout(Done, make_wsmessage(close, Reason, Code))
                end
            end
        end
    end.

%% Wait (until the deadline, -1 = forever) for the pump's next chunk or EOF, returning credit for each
%% chunk consumed and retiring the in-flight Pong on each writer acknowledgement; on timeout the state is
%% returned with a nil message.
% local
% !caps: (!io !actors)
% -spec wss_rd_wait(wssrd(), boolean(), integer(), pid(), pid() | nil, integer()) -> wssrdout().
wss_rd_wait(St, IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs) ->
    Ms = case (DeadlineNs < 0) of
        true -> -1;
        false -> wss_ms_left(DeadlineNs)
    end,
    case (Ms =:= 0) of
        true -> make_wssrdout(St, nil);
        false -> case (Ms < 0) of
            true -> receive
                {wsreaderpumpdata, Chunk} -> case (Pump =:= nil orelse Pump =:= []) of
                    true -> nil;
                    false -> (Pump ! {wsspumpcredit, 1})
                end,
                wss_rd_next(wss_rd_add_chunk(St, Chunk), IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs);
                {wsreaderpumpeof} -> wss_rd_next(wss_rd_set_eof(St), IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs);
                {wswriteack, _, _, _} -> wss_rd_wait(wss_rd_pong_acked(St, Writer), IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs)
            end;
            false -> receive
                {wsreaderpumpdata, Chunk_1} -> case (Pump =:= nil orelse Pump =:= []) of
                    true -> nil;
                    false -> (Pump ! {wsspumpcredit, 1})
                end,
                wss_rd_next(wss_rd_add_chunk(St, Chunk_1), IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs);
                {wsreaderpumpeof} -> wss_rd_next(wss_rd_set_eof(St), IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs);
                {wswriteack, _, _, _} -> wss_rd_wait(wss_rd_pong_acked(St, Writer), IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs)
            after Ms ->
                make_wssrdout(St, nil)
            end
        end
    end.

%% Apply one parsed frame: answer Pings through the one-Pong window, deliver Pongs outside fragmentation,
%% finish on Close, and reassemble data/continuation frames with size, fragment-count, and UTF-8 checks.
% local
% !caps: (!io !actors)
% -spec wss_rd_frame(wssrd(), boolean(), integer(), string(), integer(), boolean(), integer(), pid(), pid() | nil, integer()) -> wssrdout().
wss_rd_frame(St, Fin, Opcode, Payload, Used, IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs) ->
    FragOp = wssrd_frag_op(St),
    FragLen = wssrd_frag_len(St),
    Parts = wssrd_frag_parts(St),
    Fcount = wssrd_frag_count(St),
    Buf = wssrd_buf(St),
    Off1 = al_wrap((wssrd_off(St) + Used)),
    Plen = al_len(Payload),
    case (Opcode =:= 9) of
        true -> wss_rd_next(
            wss_rd_queue_pong(wss_rd_with(St, Buf, Off1, 2, FragOp, FragLen, Parts, Fcount), Writer, Payload),
            IsClient,
            MaxFrameBytes,
            Writer,
            Pump,
            DeadlineNs
        );
        false -> case (Opcode =:= 10) of
            true -> St1 = wss_rd_with(St, Buf, Off1, 2, FragOp, FragLen, Parts, Fcount),
            case (FragOp > 0) of
                true -> wss_rd_next(St1, IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs);
                false -> make_wssrdout(St1, make_wsmessage(pong, Payload, 0))
            end;
            false -> case (Opcode =:= 8) of
                true -> wss_rd_close_frame(Writer, Payload);
                false -> case (Opcode =:= 0) of
                    true -> case (FragOp =:= 0) of
                        true -> wss_rd_fail(Writer, 1002, "unexpected continuation frame");
                        false -> case (Plen > al_wrap((MaxFrameBytes - FragLen))) of
                            true -> wss_rd_fail(Writer, 1009, "fragmented message exceeds max-frame-bytes");
                            false -> case (Fcount >= wss_max_fragments()) of
                                true -> wss_rd_fail(Writer, 1009, "fragmented message has too many frames");
                                false -> case al_truthy(Fin) of
                                    true -> Full = bytes_concat(
                                        lists:reverse(case (Plen =:= 0) of
                                            true -> Parts;
                                            false -> al_cons(Payload, Parts)
                                        end)
                                    ),
                                    case ((FragOp =:= 1) andalso (not al_truthy(ws_valid_utf8_p(Full)))) of
                                        true -> wss_rd_fail(Writer, 1007, "invalid UTF-8 in text message");
                                        false ->
                                            make_wssrdout(
                                                wss_rd_with(St, Buf, Off1, 2, 0, 0, nil, 0),
                                                make_wsmessage(
                                                    case (FragOp =:= 1) of
                                                        true -> text;
                                                        false -> binary
                                                    end,
                                                    Full,
                                                    0
                                                )
                                            )
                                    end;
                                    false -> wss_rd_next(
                                        wss_rd_with(
                                            St,
                                            Buf,
                                            Off1,
                                            2,
                                            FragOp,
                                            al_wrap((FragLen + Plen)),
                                            case (Plen =:= 0) of
                                                true -> Parts;
                                                false -> al_cons(Payload, Parts)
                                            end,
                                            al_wrap((Fcount + 1))
                                        ),
                                        IsClient,
                                        MaxFrameBytes,
                                        Writer,
                                        Pump,
                                        DeadlineNs
                                    )
                                end
                            end
                        end
                    end;
                    false -> case (FragOp > 0) of
                        true -> wss_rd_fail(Writer, 1002, "data frame interleaved in fragmented message");
                        false -> case al_truthy(Fin) of
                            true -> case ((Opcode =:= 1) andalso (not al_truthy(ws_valid_utf8_p(Payload)))) of
                                true -> wss_rd_fail(Writer, 1007, "invalid UTF-8 in text frame");
                                false ->
                                    make_wssrdout(
                                        wss_rd_with(St, Buf, Off1, 2, 0, 0, nil, 0),
                                        make_wsmessage(
                                            case (Opcode =:= 1) of
                                                true -> text;
                                                false -> binary
                                            end,
                                            Payload,
                                            0
                                        )
                                    )
                            end;
                            false -> wss_rd_next(
                                wss_rd_with(
                                    St,
                                    Buf,
                                    Off1,
                                    2,
                                    Opcode,
                                    Plen,
                                    case (Plen =:= 0) of
                                        true -> nil;
                                        false -> [Payload]
                                    end,
                                    1
                                ),
                                IsClient,
                                MaxFrameBytes,
                                Writer,
                                Pump,
                                DeadlineNs
                            )
                        end
                    end
                end
            end
        end
    end.

%% Produce the next complete message from buffered plaintext, pulling pump chunks until the deadline.
%% Pending chunks are joined only once enough bytes for the next parse step have arrived.
% local
% !caps: (!io !actors)
% -spec wss_rd_next(wssrd(), boolean(), integer(), pid(), pid() | nil, integer()) -> wssrdout().
wss_rd_next(St, IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs) ->
    Avail = al_wrap((al_wrap((al_len(wssrd_buf(St)) - wssrd_off(St))) + wssrd_pend_len(St))),
    case al_truthy(wssrd_closed(St)) of
        true -> make_wssrdout(St, nil);
        false -> case ((not al_null(wssrd_pend(St))) andalso (Avail >= wssrd_need(St))) of
            true -> wss_rd_next(wss_rd_compact(St), IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs);
            false -> case wss_parse_frame(wssrd_buf(St), wssrd_off(St), IsClient, MaxFrameBytes) of
                {wssparseerr, Code, Detail} -> wss_rd_fail(Writer, Code, Detail);
                {wssparseframe, Fin, Opcode, Payload, Used} -> wss_rd_frame(St, Fin, Opcode, Payload, Used, IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs);
                {wssparseneed, K} -> St1 = wss_rd_with(
                    St,
                    wssrd_buf(St),
                    wssrd_off(St),
                    K,
                    wssrd_frag_op(St),
                    wssrd_frag_len(St),
                    wssrd_frag_parts(St),
                    wssrd_frag_count(St)
                ),
                case ((not al_null(wssrd_pend(St))) andalso (Avail >= K)) of
                    true -> wss_rd_next(wss_rd_compact(St1), IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs);
                    false -> case al_truthy(wssrd_eof(St)) of
                        true -> make_wssrdout(wss_rd_closed(St), nil);
                        false -> wss_rd_wait(St1, IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs)
                    end
                end;
                _ -> nil
            end
        end
    end.

%% After the peer's Close was requested, keep reading (discarding in-flight data and Pongs) until the
%% peer's Close, a protocol error, EOF, or the shared deadline.
% local
% !caps: (!io !actors)
% -spec wss_rd_drain(wssrd(), boolean(), integer(), pid(), pid() | nil, integer()) -> wsmessage() | nil.
wss_rd_drain(St, IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs) ->
    Out = wss_rd_next(St, IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs),
    Msg = wssrdout_msg(Out),
    St1 = wssrdout_st(Out),
    case ((Msg =:= nil orelse Msg =:= []) orelse al_truthy(wssrd_closed(St1))) of
        true -> Msg;
        false -> case ((wsmessage_kind(Msg) =:= close) orelse (wsmessage_kind(Msg) =:= error)) of
            true -> Msg;
            false -> wss_rd_drain(St1, IsClient, MaxFrameBytes, Writer, Pump, DeadlineNs)
        end
    end.

%% Collect returned credits without blocking, then block for credit while the window is full; a dead
%% reader never returns credit, but its link then kills the pump.
% local
% !caps: !actors
% -spec wss_pump_credits(integer()) -> integer().
wss_pump_credits(Inflight) ->
    case (Inflight >= wss_pump_window()) of
        true ->
            receive
                {wsspumpcredit, N} -> wss_pump_credits(al_wrap((Inflight - N)))
            end;
        false ->
            receive
                {wsspumpcredit, N_1} -> wss_pump_credits(al_wrap((Inflight - N_1)))
            after 0 ->
                Inflight
            end
    end.

%% TLS receive pump: reads with no timeout and forwards plaintext to the reader. It never retries a nil
%% read (terminal), and when a peer KeyUpdate leaves this side owing one it tells the writer before
%% forwarding the data that followed, so replies to that data go out under the updated keys.
% local
% !caps: (!io !actors)
% -spec wss_pump_loop(acr_tls:tlsconnection(), pid(), pid(), string(), integer()) -> atom().
wss_pump_loop(Conn, Reader, Writer, PeerSecret, Inflight) ->
    Credit = wss_pump_credits(Inflight),
    Rd = acr_tls:acr_tls_read(Conn, -1),
    case (Rd =:= nil orelse Rd =:= []) of
        true -> (Reader ! {wsreaderpumpeof}),
        'tls-error';
        false -> case (not is_list(al_cdr(Rd))) of
            true -> (Reader ! {wsreaderpumpeof}),
            'close-notify';
            false -> C1 = al_car(Rd),
            Chunk = al_cdr(Rd),
            Sec1 = wss_peer_secret(C1),
            case (al_truthy(wss_update_owed_p(C1)) andalso (not (Sec1 =:= PeerSecret))) of
                true -> (Writer ! {wswritekeyupdate});
                false -> nil
            end,
            case (al_len(Chunk) =:= 0) of
                true -> wss_pump_loop(C1, Reader, Writer, Sec1, Credit);
                false ->
                    (Reader ! {wsreaderpumpdata, Chunk}),
                    wss_pump_loop(C1, Reader, Writer, Sec1, al_wrap((Credit + 1)))
            end
        end
    end.

%% Dedicated WSS writer actor serializing outgoing frames through TLS (never reuses AEAD nonces). It
%% also answers a KeyUpdate the peer requested and sends close_notify with its latest state.
% local
% !caps: (!io !fs-ro !actors)
% -spec wss_writer_loop(acr_tls:tlsconnection() | nil, boolean(), boolean(), boolean(), pid() | nil) -> atom().
wss_writer_loop(Conn, IsClient, CloseSent, ConnClosed, Owner) ->
    Wself = self(),
    receive
        [down, P, Reason] when ((not (Owner =:= nil orelse Owner =:= [])) andalso (P =:= Owner)) -> case ((Reason =:= normal) andalso
            (not al_truthy(ConnClosed)) andalso
            (not (Conn =:= nil orelse Conn =:= []))) of
            true -> acr_tls:acr_tls_close(Conn);
            false -> nil
        end,
        'owner-down';
        {wswriteframe, ReplyTo, Opcode, Fin, Payload} -> case (al_truthy(CloseSent) orelse al_truthy(ConnClosed) orelse (Conn =:= nil orelse Conn =:= [])) of
            true ->
                (ReplyTo ! {wswriteack, Wself, nil, true}),
                wss_writer_loop(Conn, IsClient, CloseSent, ConnClosed, Owner);
            false ->
                Mask4 = case al_truthy(IsClient) of
                    true -> acr_ws_rand_bytes(4);
                    false -> ""
                end,
                Wire = encode_ws_frame(Opcode, Fin, IsClient, Mask4, Payload),
                C1 = wss_tls_write_all(Conn, Wire),
                Ok = (not (C1 =:= nil orelse C1 =:= [])),
                (ReplyTo ! {wswriteack, Wself, Ok, nil}),
                wss_writer_loop(
                    case al_truthy(Ok) of
                        true -> C1;
                        false -> Conn
                    end,
                    IsClient,
                    CloseSent,
                    (not al_truthy(Ok)),
                    Owner
                )
        end;
        {wswritekeyupdate} -> case (al_truthy(ConnClosed) orelse (Conn =:= nil orelse Conn =:= [])) of
            true -> wss_writer_loop(Conn, IsClient, CloseSent, ConnClosed, Owner);
            false ->
                C1_1 = acr_tls:acr_tls_key_update(Conn, nil),
                wss_writer_loop(
                    case (C1_1 =:= nil orelse C1_1 =:= []) of
                        true -> Conn;
                        false -> C1_1
                    end,
                    IsClient,
                    CloseSent,
                    (C1_1 =:= nil orelse C1_1 =:= []),
                    Owner
                )
        end;
        {wswriteclose, ReplyTo_1, Code, Reason_1, ShutdownFd} -> Already = CloseSent,
        C1_2 = case (al_truthy(CloseSent) orelse al_truthy(ConnClosed) orelse (Conn =:= nil orelse Conn =:= [])) of
            true -> Conn;
            false ->
                Payload_1 = encode_close_payload(Code, Reason_1),
                Mask4_1 = case al_truthy(IsClient) of
                    true -> acr_ws_rand_bytes(4);
                    false -> ""
                end,
                Wire_1 = encode_ws_frame(8, true, IsClient, Mask4_1, Payload_1),
                wss_tls_write_all(Conn, Wire_1)
        end,
        Ok_1 = case CloseSent of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case ConnClosed of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        ((Conn =:= nil orelse Conn =:= []) orelse (not (C1_2 =:= nil orelse C1_2 =:= [])))
                end
        end,
        WriteFailed = ((not al_truthy(CloseSent)) andalso
            (not al_truthy(ConnClosed)) andalso
            (not (Conn =:= nil orelse Conn =:= [])) andalso
            (C1_2 =:= nil orelse C1_2 =:= [])),
        AlreadyClosed = case ConnClosed of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> WriteFailed end,
        _Cl = case (al_truthy(ShutdownFd) andalso
            (not al_truthy(AlreadyClosed)) andalso
            (not (C1_2 =:= nil orelse C1_2 =:= []))) of
            true -> acr_tls:acr_tls_close(C1_2);
            false -> nil
        end,
        NextClosed = case AlreadyClosed of
            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
            _ ->
                ShutdownFd
        end,
        (ReplyTo_1 ! {wswriteack, Wself, Ok_1, Already}),
        wss_writer_loop(
            case (C1_2 =:= nil orelse C1_2 =:= []) of
                true -> Conn;
                false -> C1_2
            end,
            IsClient,
            true,
            NextClosed,
            Owner
        );
        {wswriterstop, ReplyTo_2} -> case ((not al_truthy(ConnClosed)) andalso (not (Conn =:= nil orelse Conn =:= []))) of
            true -> acr_tls:acr_tls_close(Conn);
            false -> nil
        end,
        (ReplyTo_2 ! {wswriteack, Wself, true, true}),
        stopped;
        _ -> wss_writer_loop(Conn, IsClient, CloseSent, ConnClosed, Owner)
    end.

%% Unlink (so its death cannot propagate back to the reader), kill the pump if still running, and wait
%% briefly for its 'down so it is gone before the writer closes the socket.
% local
% !caps: !actors
% -spec wss_stop_pump(pid() | nil) -> boolean().
wss_stop_pump(Pump) ->
    case (Pump =:= nil orelse Pump =:= []) of
        true -> true;
        false ->
            acr_supervisor:unlink(Pump),
            erlang:monitor(process, Pump),
            acr_supervisor:exit_actor(Pump, kill),
            receive
                [down, P, _] when (P =:= Pump) -> true
            after 1000 ->
                nil
            end
    end.

%% React to the reader reaching a terminal state: stop the pump, and on a client (which has no owning
%% connection actor) ask the writer to close the transport so a dropped handle leaks nothing.
% local
% !caps: !actors
% -spec wss_rd_terminal(boolean(), pid(), pid() | nil, pid() | nil) -> boolean().
wss_rd_terminal(IsClient, Writer, Pump, Owner) ->
    wss_stop_pump(Pump),
    case (al_truthy(IsClient) andalso (Owner =:= nil orelse Owner =:= [])) of
        true -> wss_post_close(Writer, 0, "", true);
        false -> nil
    end.

%% Dedicated WSS reader actor: owns buffered plaintext and reassembly state, answers each request by its
%% deadline, and leaves pump chunks in its mailbox between requests (preserving TLS backpressure).
% local
% !caps: (!io !actors)
% -spec wss_reader_loop(wssrd(), boolean(), integer(), pid(), pid() | nil, pid() | nil) -> atom().
wss_reader_loop(St, IsClient, MaxFrameBytes, Writer, Pump, Owner) ->
    Rself = self(),
    receive
        [down, P, _] when ((not (Owner =:= nil orelse Owner =:= [])) andalso (P =:= Owner)) -> wss_stop_pump(Pump),
        'owner-down';
        {wsreadmsg, ReplyTo, TimeoutMs} -> Out = wss_rd_next(St, IsClient, MaxFrameBytes, Writer, Pump, wss_deadline(TimeoutMs)),
        St1 = wssrdout_st(Out),
        NowClosed = case al_truthy(wssrd_closed(St1)) of true -> (not al_truthy(wssrd_closed(St))); false -> nil end,
        case al_truthy(NowClosed) of
            true -> wss_rd_terminal(IsClient, Writer, Pump, Owner);
            false -> nil
        end,
        (ReplyTo ! {wsreadans, Rself, wssrdout_msg(Out)}),
        wss_reader_loop(
            St1,
            IsClient,
            MaxFrameBytes,
            Writer,
            case al_truthy(wssrd_closed(St1)) of
                true -> nil;
                false -> Pump
            end,
            Owner
        );
        {wsreaderdrainclose, ReplyTo_1, TimeoutMs_1} -> Msg = case al_truthy(wssrd_closed(St)) of
            true -> nil;
            false -> wss_rd_drain(St, IsClient, MaxFrameBytes, Writer, Pump, wss_deadline(TimeoutMs_1))
        end,
        wss_stop_pump(Pump),
        (ReplyTo_1 ! {wsreadans, Rself, Msg}),
        stopped;
        {wsreaderstop, ReplyTo_2} -> wss_stop_pump(Pump),
        (ReplyTo_2 ! {wsreadans, Rself, nil}),
        stopped;
        {wswriteack, _, _, _} -> wss_reader_loop(wss_rd_pong_acked(St, Writer), IsClient, MaxFrameBytes, Writer, Pump, Owner);
        [down, _, _] -> wss_reader_loop(St, IsClient, MaxFrameBytes, Writer, Pump, Owner)
    end.

%% Construct a WsConn for WSS: the writer gets the sending half of the TLS state and the reader spawns a
%% linked pump with the receiving half (so killing the reader also stops the pump).
% local
% !caps: (!io !fs-ro !actors)
% -spec wss_make_conn(acr_tls:tlsconnection(), boolean(), wsopts(), string(), string(), #{string() => string()}, pid() | nil) -> wsconn().
wss_make_conn(Conn, IsClient, Opts, Leftover, Path, Headers, Owner) ->
    MaxFb = wsopts_max_frame_bytes(Opts),
    RdTmo = wsopts_read_timeout_ms(Opts),
    Fd = wss_tls_fd(Conn),
    Writer = spawn(fun() -> al_apply(fun() -> case (not (Owner =:= nil orelse Owner =:= [])) of
        true -> erlang:monitor(process, Owner);
        false -> nil
    end,
    wss_writer_loop(Conn, IsClient, nil, nil, Owner) end, nil) end),
    Reader = spawn(fun() -> al_apply(fun() -> case (not (Owner =:= nil orelse Owner =:= [])) of
        true -> erlang:monitor(process, Owner);
        false -> nil
    end,
    Rself = self(),
    Pump = spawn(fun() -> al_apply(fun() -> acr_supervisor:link(Rself),
    wss_pump_loop(Conn, Rself, Writer, wss_peer_secret(Conn), 0) end, nil) end),
    wss_reader_loop(wss_rd_init(Leftover), IsClient, MaxFb, Writer, Pump, Owner) end, nil) end),
    make_wsconn(Fd, IsClient, MaxFb, RdTmo, Writer, Reader, Path, Headers).

%% Send an HTTP rejection over TLS, then close with the state returned by that write (never an older
%% one, so close_notify cannot reuse the response's AEAD nonce); a nil write already closed the socket.
% local
% !caps: !io
% -spec wss_reject(acr_tls:tlsconnection(), string()) -> boolean().
wss_reject(Conn, Wire) ->
    C1 = wss_tls_write_all(Conn, Wire),
    case (C1 =:= nil orelse C1 =:= []) of
        true -> nil;
        false -> acr_tls:acr_tls_close(C1)
    end.

%% Perform HTTP/1.1 WebSocket Upgrade over an accepted TLS 1.3 connection. On any failure the TLS
%% connection is closed here with its latest state and nil returned; the caller must not close it again.
% local
% !caps: (!io !fs-ro !actors)
% -spec wss_upgrade_impl(acr_tls:tlsconnection(), wsopts(), pid() | nil) -> wsconn() | nil.
wss_upgrade_impl(TlsConn, Opts, Owner) ->
    RdTmo = wsopts_read_timeout_ms(Opts),
    case wss_tls_read_http_hdr(
    TlsConn,
    "",
    16384,
    wss_deadline(
        case (RdTmo > 0) of
            true -> RdTmo;
            false -> 15000
        end
    ),
    0,
    32
) of
        {wsstlshdrerr, C1, _, _} -> acr_tls:acr_tls_close(C1),
        nil;
        {wsstlshdrok, C1_1, Block, Rest} -> Blen = al_len(Block),
        FirstCrlf = string_find(Block, "\r\n", 0),
        Rline = case (FirstCrlf >= 0) of
            true -> al_sub(Block, 0, FirstCrlf);
            false -> Block
        end,
        HdrStart = case (FirstCrlf >= 0) of
            true -> al_wrap((FirstCrlf + 2));
            false -> Blen
        end,
        Path = case al_truthy(head_framing_ok_p(Block)) of
            true -> parse_ws_req_line(Rline);
            false -> nil
        end,
        Hdrs = case (Path =:= nil orelse Path =:= []) of
            true -> nil;
            false -> parse_headers_loop(Block, HdrStart, Blen, #{})
        end,
        case ((Path =:= nil orelse Path =:= []) orelse (Hdrs =:= nil orelse Hdrs =:= [])) of
            true -> wss_reject(C1_1, "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"),
            nil;
            false -> case (not (al_map_get_or(Hdrs, "sec-websocket-version", "") =:= "13")) of
                true -> wss_reject(
                    C1_1,
                    ("HTTP/1.1 426 Upgrade Required\r\nSec-WebSocket-Version: 13\r\n" ++ "Content-Length: 0\r\nConnection: close\r\n\r\n")
                ),
                nil;
                false -> case (not (al_truthy(ws_valid_host_p(al_map_get_or(Hdrs, "host", ""))) andalso
                    al_truthy(header_has_token_ci(al_map_get_or(Hdrs, "upgrade", ""), "websocket")) andalso
                    al_truthy(header_has_token_ci(al_map_get_or(Hdrs, "connection", ""), "upgrade")) andalso
                    al_truthy(ws_valid_client_key_p(al_map_get_or(Hdrs, "sec-websocket-key", ""))))) of
                    true -> wss_reject(C1_1, "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"),
                    nil;
                    false -> Accept = acr_ws_accept_key(maps:get("sec-websocket-key", Hdrs, nil)),
                    Resp = ("HTTP/1.1 101 Switching Protocols\r\n" ++ "Upgrade: websocket\r\n" ++ "Connection: Upgrade\r\n" ++ "Sec-WebSocket-Accept: " ++ Accept ++ "\r\n\r\n"),
                    C2 = wss_tls_write_all(C1_1, Resp),
                    case (C2 =:= nil orelse C2 =:= []) of
                        true -> nil;
                        false -> wss_make_conn(C2, nil, Opts, Rest, Path, Hdrs, Owner)
                    end
                end
            end
        end;
        _ -> nil
    end.

%% Complete client-side HTTP/1.1 WebSocket Upgrade over an established TLS 1.3 connection, closing the
%% TLS connection with its latest state on any failure.
% local
% !caps: (!io !fs-ro !actors)
% -spec wss_client_upgrade(acr_tls:tlsconnection(), string(), integer(), string(), wsopts()) -> wsconn() | nil.
wss_client_upgrade(TlsConn, Host, Port, ReqPath, Opts) ->
    RdTmo = wsopts_read_timeout_ms(Opts),
    Nonce16 = acr_ws_rand_bytes(16),
    WsKey = acr_ws_base64_encode(Nonce16),
    ExpectedAccept = acr_ws_accept_key(WsKey),
    Req = ("GET " ++ ReqPath ++ " HTTP/1.1\r\n" ++ "Host: " ++ Host ++ ":" ++ al_str(Port) ++ "\r\n" ++ "Upgrade: websocket\r\n" ++ "Connection: Upgrade\r\n" ++ "Sec-WebSocket-Key: " ++ WsKey ++ "\r\n" ++ "Sec-WebSocket-Version: 13\r\n\r\n"),
    C1 = wss_tls_write_all(TlsConn, Req),
    case (C1 =:= nil orelse C1 =:= []) of
        true -> nil;
        false ->
            case wss_tls_read_http_hdr(
    C1,
    "",
    16384,
    wss_deadline(
        case (RdTmo > 0) of
            true -> RdTmo;
            false -> 15000
        end
    ),
    0,
    32
) of
                {wsstlshdrerr, C2, _, _} -> acr_tls:acr_tls_close(C2),
                nil;
                {wsstlshdrok, C2_1, Block, Rest} -> Blen = al_len(Block),
                FirstCrlf = string_find(Block, "\r\n", 0),
                Sline = case (FirstCrlf >= 0) of
                    true -> al_sub(Block, 0, FirstCrlf);
                    false -> Block
                end,
                HdrStart = case (FirstCrlf >= 0) of
                    true -> al_wrap((FirstCrlf + 2));
                    false -> Blen
                end,
                Hdrs = case (al_truthy(head_framing_ok_p(Block)) andalso al_truthy(ws_status_101_p(Sline))) of
                    true -> parse_headers_loop(Block, HdrStart, Blen, #{});
                    false -> nil
                end,
                case ((not (Hdrs =:= nil orelse Hdrs =:= [])) andalso
                    al_truthy(header_has_token_ci(al_map_get_or(Hdrs, "upgrade", ""), "websocket")) andalso
                    al_truthy(header_has_token_ci(al_map_get_or(Hdrs, "connection", ""), "upgrade")) andalso
                    (not maps:is_key("sec-websocket-protocol", Hdrs)) andalso
                    (not maps:is_key("sec-websocket-extensions", Hdrs)) andalso
                    al_truthy(bytes_ct_eq(al_map_get_or(Hdrs, "sec-websocket-accept", ""), ExpectedAccept))) of
                    true -> wss_make_conn(C2_1, true, Opts, Rest, ReqPath, Hdrs, nil);
                    false ->
                        acr_tls:acr_tls_close(C2_1),
                        nil
                end;
                _ -> nil
            end
    end.

%% Connect as a WSS client with Ed25519 public key pinning.
% !caps: (!io !fs-ro !actors)
% -spec acr_wss_connect_pinned(string(), integer(), string(), string(), wsopts()) -> wsconn() | nil.
acr_wss_connect_pinned(Host, Port, Path, ExpectedPub, Opts) ->
    ReqPath = case (al_len(Path) > 0) of
        true -> Path;
        false -> "/"
    end,
    RdTmo = wsopts_read_timeout_ms(Opts),
    case (not (al_truthy(wire_atom_p(Host)) andalso al_truthy(wire_atom_p(ReqPath)))) of
        true -> nil;
        false ->
            TlsConn = acr_tls:acr_tls_connect_pinned(Host, Port, ExpectedPub, RdTmo),
            case (TlsConn =:= nil orelse TlsConn =:= []) of
                true -> nil;
                false -> wss_client_upgrade(TlsConn, Host, Port, ReqPath, Opts)
            end
    end.

%% Connect as a WSS client with CA-based certificate validation.
% !caps: (!io !fs-ro !actors)
% -spec acr_wss_connect_ca(string(), integer(), string(), string(), string(), wsopts()) -> wsconn() | nil.
acr_wss_connect_ca(Host, Port, Sni, Path, CaPemOrPath, Opts) ->
    ReqPath = case (al_len(Path) > 0) of
        true -> Path;
        false -> "/"
    end,
    case (not (al_truthy(wire_atom_p(Host)) andalso al_truthy(wire_atom_p(ReqPath)))) of
        true -> nil;
        false ->
            TlsConn = acr_tls:acr_tls_connect_ca(Host, Port, Sni, CaPemOrPath),
            case (TlsConn =:= nil orelse TlsConn =:= []) of
                true -> nil;
                false -> wss_client_upgrade(TlsConn, Host, Port, ReqPath, Opts)
            end
    end.

%% Per-connection WSS green actor: runs the TLS handshake on the raw socket the reaper already tracks
%% (so a stalled client blocks only itself and is closed on stop), then upgrades and runs the handler.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec wss_conn_actor(integer(), string(), string(), fun((wsconn()) -> R), wsopts(), pid()) -> atom().
wss_conn_actor(Cfd, CertDer, PrivSeed, Handler, Opts, Reaper) ->
    RdTmo = wsopts_read_timeout_ms(Opts),
    TlsConn = acr_tls:acr_tls_accept_fd(
        Cfd,
        CertDer,
        PrivSeed,
        case (RdTmo > 0) of
            true -> RdTmo;
            false -> 15000
        end
    ),
    case (TlsConn =:= nil orelse TlsConn =:= []) of
        true ->
            (Reaper ! {wsreaperclosed, self()}),
            'bad-handshake';
        false ->
            WsConn = wss_upgrade_impl(TlsConn, Opts, self()),
            case (WsConn =:= nil orelse WsConn =:= []) of
                true ->
                    (Reaper ! {wsreaperclosed, self()}),
                    'bad-upgrade';
                false ->
                    (Reaper ! {wsreapertrack, self(), wsconn_writer(WsConn), wsconn_reader(WsConn)}),
                    Handler(WsConn),
                    acr_ws_close(WsConn, 1000, ""),
                    (Reaper ! {wsreaperclosed, self()}),
                    ok
            end
    end.

%% WSS reaper: takes ownership of each accepted socket before its handshake, spawns its connection
%% actor, and closes sockets / kills helpers of crashed or (on stop) still-running connections.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec wss_reaper_loop(string(), string(), fun((wsconn()) -> R), wsopts(), pid(), #{pid() => wsconntrack()}) -> atom().
wss_reaper_loop(CertDer, PrivSeed, Handler, Opts, ReaperSelf, Active) ->
    receive
        [down, Cpid, Reason] -> case (is_pid(Cpid) andalso maps:is_key(Cpid, Active)) of
            true ->
                case (not (Reason =:= normal)) of
                    true -> ws_reaper_cleanup(maps:get(Cpid, Active, nil));
                    false -> nil
                end,
                wss_reaper_loop(CertDer, PrivSeed, Handler, Opts, ReaperSelf, maps:remove(Cpid, Active));
            false -> wss_reaper_loop(CertDer, PrivSeed, Handler, Opts, ReaperSelf, Active)
        end;
        {wsreaperaccept, Cfd} -> Cpid_1 = spawn(fun() -> al_apply(fun() -> wss_conn_actor(Cfd, CertDer, PrivSeed, Handler, Opts, ReaperSelf) end, nil) end),
        erlang:monitor(process, Cpid_1),
        wss_reaper_loop(
            CertDer,
            PrivSeed,
            Handler,
            Opts,
            ReaperSelf,
            al_put(Active, Cpid_1, make_wsconntrack(Cfd, nil, nil))
        );
        {wsreapertrack, Cpid_2, Writer, Reader} -> case maps:is_key(Cpid_2, Active) of
            true ->
                Tr = maps:get(Cpid_2, Active, nil),
                wss_reaper_loop(
                    CertDer,
                    PrivSeed,
                    Handler,
                    Opts,
                    ReaperSelf,
                    al_put(Active, Cpid_2, make_wsconntrack(wsconntrack_cfd(Tr), Writer, Reader))
                );
            false -> wss_reaper_loop(CertDer, PrivSeed, Handler, Opts, ReaperSelf, Active)
        end;
        {wsreaperclosed, Cpid_3} -> wss_reaper_loop(
            CertDer,
            PrivSeed,
            Handler,
            Opts,
            ReaperSelf,
            case maps:is_key(Cpid_3, Active) of
                true -> maps:remove(Cpid_3, Active);
                false -> Active
            end
        );
        {wsreaperstop, ReplyTo} -> begin
            Pending = ws_reaper_kill_all(Active, maps:keys(Active), make_wspendingdowns(#{}, #{}, #{})),
            ws_reaper_await_downs(Pending, (sys_time_ns() + 2000000000))
        end,
        (ReplyTo ! {wsreaperstopped, ReaperSelf}),
        stopped;
        _ -> wss_reaper_loop(CertDer, PrivSeed, Handler, Opts, ReaperSelf, Active)
    end.

%% Start a supervised green-actor WSS server on port (0 = ephemeral) with custom WsOpts. The accept loop
%% only accepts raw TCP (polling every accept-poll-ms); each TLS handshake runs in its own actor, bounded
%% by read-timeout-ms (15 s when <= 0). TLS record writes use acr_tls's fixed per-record write timeout.
% !caps: (!io !fs-ro !actors !e)
% -spec acr_wss_serve_opts(integer(), string(), string(), fun((wsconn()) -> R), wsopts()) -> wsserver() | nil.
acr_wss_serve_opts(Port, CertDer, PrivSeed, Handler, Opts) ->
    Lp = acr_net:acr_tcp_listen_opt(Port),
    case (Lp =:= nil orelse Lp =:= []) of
        true -> nil;
        false ->
            Lfd = al_car(Lp),
            BoundPort = al_cdr(Lp),
            PollMs = wsopts_accept_poll_ms(Opts),
            Reaper = spawn(fun() -> al_apply(fun() -> wss_reaper_loop(CertDer, PrivSeed, Handler, Opts, self(), #{}) end, nil) end),
            Specs = [acr_supervisor:acr_child_spec('wss-listener', fun() -> ws_accept_loop(Lfd, Reaper, PollMs) end)],
            SupPid = acr_supervisor:start_supervisor_typed_opts('one-for-one', Specs, 100, 60),
            _Ready = receive
                ['sup-ready', P, _] when (P =:= SupPid) -> ok
            after 5000 ->
                timeout
            end,
            make_wsserver(Lfd, BoundPort, SupPid, Reaper)
    end.

%% Start a supervised green-actor WSS server on port (0 = ephemeral) with default WsOpts.
% !caps: (!io !fs-ro !actors !e)
% -spec acr_wss_serve(integer(), string(), string(), fun((wsconn()) -> R)) -> wsserver() | nil.
acr_wss_serve(Port, CertDer, PrivSeed, Handler) ->
    acr_wss_serve_opts(Port, CertDer, PrivSeed, Handler, acr_ws_default_opts()).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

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

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

