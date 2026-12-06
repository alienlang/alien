% [Alien pure view (erlang) | 124 fns, 10 structs | 28 effectful]
% effects: spawn=6
-module(acr_h3).
-export([qpack_encode_int/3, qpack_decode_int/3, qpack_static_count/0, qpack_static_entry/1, qpack_encode_field_section/1, qpack_decode_field_section/1, h3_header_get/2, h3_encode_frame/1, h3_encode_frames/1, h3_decode_frames/1, h3_parse_request/1, h3_parse_response/2, h3_request_frame_check/2, h3_control_check/1, h3_control_check_client/1, h3_uni_check/2, acr_h3_start_opts/5, acr_h3_start/4, acr_h3_port/1, acr_h3_stop/1, acr_h3_connect/4, acr_h3_goaway/1, acr_h3_client_polling/1, acr_h3_request/6, acr_h3_close/1]).

%% An HTTP/3 request as seen by handlers (headers exclude pseudo-header fields).
-record(h3request, {method, path, authority, headers, body}).

%% An HTTP/3 response (headers exclude :status).
-record(h3response, {status, headers, body}).

%% Running HTTP/3 server handle.
-record(h3server, {lst, pid, port}).

%% Connected HTTP/3 client handle: QUIC connection, control stream id and helper actor.
-record(h3client, {conn, ctl_sid, ctl, host}).

%% Outcome of examining the start of a control stream buffer: code 0 means more data is needed, 1
%% means one frame was consumed (next offset, GOAWAY id or -1, SETTINGS flag), and any code >= 256
%% is the H3 error to close the connection with.
-record(h3ctlstep, {code, next, goaway, settings}).

%% Outcome of reading one request stream: the frames (nil on error, timeout, size limit or refusal),
%% the bytes reserved from the connection budget (to release) and whether the budget refused it.
-record(h3body, {wire, held, refused}).

%% Per-connection request-body accounting: the byte cap, the bytes currently reserved and each request
%% actor's share (released when its body is complete or the actor exits).
-record(h3budget, {cap, held, charged}).

%% HTTP/3 frames; H3Unknown keeps reserved/unknown frame types so receivers can skip them.
%% -type h3frame() :: {h3data, string()} | {h3headers, string()} | {h3settings, list({integer(), integer()})} | {h3goaway, integer()} | {h3cancelpush, integer()} | {h3maxpushid, integer()} | {h3unknown, integer(), string()}.

%% Control protocol of HTTP/3 server and client helper actors. H3Charge asks a server connection
%% actor to reserve n buffered request-body bytes for the sending stream (n <= 0 releases, unanswered).
%% -type h3ctl() :: {h3stop, pid(), integer()} | {h3goawayseen, integer()} | {h3query, pid(), integer()} | {h3polling, pid(), integer()} | {h3claim, pid(), integer(), integer()} | {h3charge, pid(), integer(), integer()}.

%% Replies to H3Stop, H3Query, H3Polling, H3Claim and a positive H3Charge (1 granted, 0 refused).
%% -type h3ack() :: {h3ok, integer(), integer()}.

% module acr_h3

%% Emit the continuation bytes of a prefix integer, 7 bits at a time.
% local
% -spec qint_tail(integer(), list(string())) -> string().
qint_tail(V, Acc) ->
    case (V < 128) of
        true -> bytes_concat(lists:reverse(al_cons(bytes_byte(V), Acc)));
        false -> qint_tail((V bsr 7), al_cons(bytes_byte((128 bor (V band 127))), Acc))
    end.

%% Encode v with an n-bit prefix; flags supplies the bits above the prefix in the first byte.
% -spec qpack_encode_int(integer(), integer(), integer()) -> string().
qpack_encode_int(Flags, N, V) ->
    Maxp = al_wrap((al_wrap((1 bsl (N band 63))) - 1)),
    case (V < Maxp) of
        true -> bytes_byte((Flags bor V));
        false -> (bytes_byte((Flags bor Maxp)) ++ qint_tail(al_wrap((V - Maxp)), nil))
    end.

%% Largest prefix integer accepted (2^53 - 1), far below the fixnum range so sums never wrap.
% local
% -spec qint_max() -> integer().
qint_max() ->
    9007199254740991.

%% Fold continuation bytes, rejecting a shift beyond 49 bits and any value above qint-max, so a
%% hostile encoding can never wrap into a negative index or length.
% local
% -spec qint_loop(string(), integer(), integer(), integer()) -> {integer(), integer()} | nil.
qint_loop(S, Off, Acc, Shift) ->
    case ((Off >= al_len(S)) orelse (Shift > 49)) of
        true -> nil;
        false -> case (al_at(S, Off) < 128) of
            true -> V = al_wrap((Acc + al_wrap((al_at(S, Off) bsl (Shift band 63))))),
            case ((V < 0) orelse (V > qint_max())) of
                true -> nil;
                false -> al_cons(V, al_wrap((Off + 1)))
            end;
            false -> qint_loop(
                S,
                al_wrap((Off + 1)),
                al_wrap((Acc + al_wrap(((al_at(S, Off) band 127) bsl (Shift band 63))))),
                al_wrap((Shift + 7))
            )
        end
    end.

%% Decode an n-bit prefix integer at off as (value . next-offset), or nil when truncated/oversized.
% -spec qpack_decode_int(string(), integer(), integer()) -> {integer(), integer()} | nil.
qpack_decode_int(S, Off, N) ->
    case ((Off < 0) orelse (Off >= al_len(S)) orelse (N < 1) orelse (N > 8)) of
        true -> nil;
        false ->
            Maxp = al_wrap((al_wrap((1 bsl (N band 63))) - 1)),
            V = (al_at(S, Off) band Maxp),
            case (V < Maxp) of
                true -> al_cons(V, al_wrap((Off + 1)));
                false -> qint_loop(S, al_wrap((Off + 1)), Maxp, 0)
            end
    end.

%% Encode a raw (non-Huffman) string literal with an n-bit length prefix under flags.
% local
% -spec qstr(integer(), integer(), string()) -> string().
qstr(Flags, N, S) ->
    (qpack_encode_int(Flags, N, al_len(S)) ++ S).

%% Decode a string literal whose H bit is bit n of the first byte; Huffman strings are rejected.
% local
% -spec qstr_dec(string(), integer(), integer()) -> {string(), integer()} | nil.
qstr_dec(S, Off, N) ->
    case ((Off >= al_len(S)) orelse
        ((al_at(S, Off) band al_wrap((1 bsl (N band 63)))) =:= al_wrap((1 bsl (N band 63))))) of
        true -> nil;
        false ->
            R = qpack_decode_int(S, Off, N),
            case ((R =:= nil orelse R =:= []) orelse
                (al_car(R) < 0) orelse
                (al_wrap((al_cdr(R) + al_car(R))) > al_len(S))) of
                true -> nil;
                false -> al_cons(al_sub(S, al_cdr(R), al_wrap((al_cdr(R) + al_car(R)))), al_wrap((al_cdr(R) + al_car(R))))
            end
    end.

%% Static table names, indexed 0..98.
% local
% -spec st_names() -> list(string()).
st_names() ->
    al_vec([
        ":authority",
        ":path",
        "age",
        "content-disposition",
        "content-length",
        "cookie",
        "date",
        "etag",
        "if-modified-since",
        "if-none-match",
        "last-modified",
        "link",
        "location",
        "referer",
        "set-cookie",
        ":method",
        ":method",
        ":method",
        ":method",
        ":method",
        ":method",
        ":method",
        ":scheme",
        ":scheme",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        "accept",
        "accept",
        "accept-encoding",
        "accept-ranges",
        "access-control-allow-headers",
        "access-control-allow-headers",
        "access-control-allow-origin",
        "cache-control",
        "cache-control",
        "cache-control",
        "cache-control",
        "cache-control",
        "cache-control",
        "content-encoding",
        "content-encoding",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "range",
        "strict-transport-security",
        "strict-transport-security",
        "strict-transport-security",
        "vary",
        "vary",
        "x-content-type-options",
        "x-xss-protection",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        "accept-language",
        "access-control-allow-credentials",
        "access-control-allow-credentials",
        "access-control-allow-headers",
        "access-control-allow-methods",
        "access-control-allow-methods",
        "access-control-allow-methods",
        "access-control-expose-headers",
        "access-control-request-headers",
        "access-control-request-method",
        "access-control-request-method",
        "alt-svc",
        "authorization",
        "content-security-policy",
        "early-data",
        "expect-ct",
        "forwarded",
        "if-range",
        "origin",
        "purpose",
        "server",
        "timing-allow-origin",
        "upgrade-insecure-requests",
        "user-agent",
        "x-forwarded-for",
        "x-frame-options",
        "x-frame-options"
    ]).

%% Static table values, indexed 0..98.
% local
% -spec st_values() -> list(string()).
st_values() ->
    al_vec([
        "",
        "/",
        "0",
        "",
        "0",
        "",
        "",
        "",
        "",
        "",
        "",
        "",
        "",
        "",
        "",
        "CONNECT",
        "DELETE",
        "GET",
        "HEAD",
        "OPTIONS",
        "POST",
        "PUT",
        "http",
        "https",
        "103",
        "200",
        "304",
        "404",
        "503",
        "*/*",
        "application/dns-message",
        "gzip, deflate, br",
        "bytes",
        "cache-control",
        "content-type",
        "*",
        "max-age=0",
        "max-age=2592000",
        "max-age=604800",
        "no-cache",
        "no-store",
        "public, max-age=31536000",
        "br",
        "gzip",
        "application/dns-message",
        "application/javascript",
        "application/json",
        "application/x-www-form-urlencoded",
        "image/gif",
        "image/jpeg",
        "image/png",
        "text/css",
        "text/html; charset=utf-8",
        "text/plain",
        "text/plain;charset=utf-8",
        "bytes=0-",
        "max-age=31536000",
        "max-age=31536000; includesubdomains",
        "max-age=31536000; includesubdomains; preload",
        "accept-encoding",
        "origin",
        "nosniff",
        "1; mode=block",
        "100",
        "204",
        "206",
        "302",
        "400",
        "403",
        "421",
        "425",
        "500",
        "",
        "FALSE",
        "TRUE",
        "*",
        "get",
        "get, post, options",
        "options",
        "content-length",
        "content-type",
        "get",
        "post",
        "clear",
        "",
        "script-src 'none'; object-src 'none'; base-uri 'none'",
        "1",
        "",
        "",
        "",
        "",
        "prefetch",
        "",
        "*",
        "1",
        "",
        "",
        "deny",
        "sameorigin"
    ]).

%% Number of static table entries.
% -spec qpack_static_count() -> integer().
qpack_static_count() ->
    99.

%% Static table entry i as (name . value); i must be 0..98.
% -spec qpack_static_entry(integer()) -> {string(), string()}.
qpack_static_entry(I) ->
    al_cons(al_at(st_names(), I), al_at(st_values(), I)).

%% Index of the first entry matching name (and value when want-value), or -1.
% local
% -spec st_find(list(string()), list(string()), string(), string(), boolean(), integer()) -> integer().
st_find(Ns, Vs, Name, Value, WantValue, I) ->
    case (I >= 99) of
        true -> -1;
        false -> case ((al_at(Ns, I) =:= Name) andalso ((not al_truthy(WantValue)) orelse (al_at(Vs, I) =:= Value))) of
            true -> I;
            false -> st_find(Ns, Vs, Name, Value, WantValue, al_wrap((I + 1)))
        end
    end.

%% Fast-path static QPACK encoding for the common HTTP/3 pseudo-headers, returning "" on miss.
% local
% -spec enc_field_fast(string(), string()) -> string().
enc_field_fast(Name, Value) ->
    case ((Name =:= ":method") andalso (Value =:= "GET")) of
        true -> bytes_byte(209);
        false -> case ((Name =:= ":method") andalso (Value =:= "POST")) of
            true -> bytes_byte(212);
            false -> case ((Name =:= ":scheme") andalso (Value =:= "https")) of
                true -> bytes_byte(215);
                false -> case ((Name =:= ":status") andalso (Value =:= "200")) of
                    true -> bytes_byte(217);
                    false -> case ((Name =:= ":path") andalso (Value =:= "/")) of
                        true -> bytes_byte(193);
                        false -> case (Name =:= ":path") of
                            true -> (bytes_byte(81) ++ qstr(0, 7, Value));
                            false -> case ((Name =:= ":authority") andalso (al_len(Value) > 0)) of
                                true -> (bytes_byte(80) ++ qstr(0, 7, Value));
                                false -> ""
                            end
                        end
                    end
                end
            end
        end
    end.

%% Encode one field line: indexed (static) when exact, else literal with static name reference,
%% else literal with literal name; values are never Huffman coded and N (never-index) stays clear.
% local
% -spec enc_field(list(string()), list(string()), string(), string()) -> string().
enc_field(Ns, Vs, Name, Value) ->
    Fast = enc_field_fast(Name, Value),
    case (al_len(Fast) > 0) of
        true -> Fast;
        false ->
            Exact = st_find(Ns, Vs, Name, Value, true, 0),
            case (Exact >= 0) of
                true -> qpack_encode_int(192, 6, Exact);
                false ->
                    Ni = st_find(Ns, Vs, Name, "", nil, 0),
                    case (Ni >= 0) of
                        true -> (qpack_encode_int(80, 4, Ni) ++ qstr(0, 7, Value));
                        false -> (qstr(32, 3, Name) ++ qstr(0, 7, Value))
                    end
            end
    end.

%% Encode field lines in order.
% local
% -spec enc_fields(list(string()), list(string()), list({string(), string()}), list(string())) -> string().
enc_fields(Ns, Vs, Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            enc_fields(
                Ns,
                Vs,
                al_cdr(Fs),
                al_cons(enc_field(Ns, Vs, al_car(al_car(Fs)), al_cdr(al_car(Fs))), Acc)
            )
    end.

%% Encode a field section: zero Required Insert Count and Delta Base prefix, then the field lines.
% -spec qpack_encode_field_section(list({string(), string()})) -> string().
qpack_encode_field_section(Fields) ->
    (bytes_byte(0) ++ bytes_byte(0) ++ enc_fields(st_names(), st_values(), Fields, nil)).

%% Decode one field line at off as ((name . value) . next), or nil for dynamic references or errors; the
%% never-index N bit (0x20 of a name reference, 0x10 of a literal name) is accepted either way.
% local
% -spec dec_field(list(string()), list(string()), string(), integer()) -> {{string(), string()}, integer()} | nil.
dec_field(Ns, Vs, S, Off) ->
    B = al_at(S, Off),
    case ((B band 192) =:= 192) of
        true -> R = qpack_decode_int(S, Off, 6),
        case ((R =:= nil orelse R =:= []) orelse (al_car(R) < 0) orelse (al_car(R) >= 99)) of
            true -> nil;
            false -> al_cons(al_cons(al_at(Ns, al_car(R)), al_at(Vs, al_car(R))), al_cdr(R))
        end;
        false -> case ((B band 208) =:= 80) of
            true -> R_1 = qpack_decode_int(S, Off, 4),
            case ((R_1 =:= nil orelse R_1 =:= []) orelse (al_car(R_1) < 0) orelse (al_car(R_1) >= 99)) of
                true -> nil;
                false ->
                    V = qstr_dec(S, al_cdr(R_1), 7),
                    case (V =:= nil orelse V =:= []) of
                        true -> nil;
                        false -> al_cons(al_cons(al_at(Ns, al_car(R_1)), al_car(V)), al_cdr(V))
                    end
            end;
            false -> case ((B band 224) =:= 32) of
                true -> Nm = qstr_dec(S, Off, 3),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> nil;
                    false ->
                        V_1 = qstr_dec(S, al_cdr(Nm), 7),
                        case (V_1 =:= nil orelse V_1 =:= []) of
                            true -> nil;
                            false -> al_cons(al_cons(al_car(Nm), al_car(V_1)), al_cdr(V_1))
                        end
                end;
                false -> nil
            end
        end
    end.

%% Advertised SETTINGS_MAX_FIELD_SECTION_SIZE: the most uncompressed field section bytes accepted,
%% counted as name + value + 32 per field line (RFC 9114 Section 4.2.2).
% local
% -spec max_field_section_size() -> integer().
max_field_section_size() ->
    65536.

%% Most field lines accepted in one field section.
% local
% -spec max_field_lines() -> integer().
max_field_lines() ->
    1024.

%% Decode field lines until the end of the section, failing as soon as the decoded size (size so far)
%% or the line count passes its limit, so a small encoded block cannot expand without bound.
% local
% -spec dec_fields(list(string()), list(string()), string(), integer(), integer(), integer(), list({string(), string()})) -> list({string(), string()}) | nil.
dec_fields(Ns, Vs, S, Off, Size, N, Acc) ->
    case (Off >= al_len(S)) of
        true -> lists:reverse(Acc);
        false ->
            R = dec_field(Ns, Vs, S, Off),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false ->
                    Sz = al_wrap((Size + al_wrap((32 + al_wrap((al_len(al_car(al_car(R))) + al_len(al_cdr(al_car(R))))))))),
                    case ((Sz > max_field_section_size()) orelse (N >= max_field_lines())) of
                        true -> nil;
                        false -> dec_fields(Ns, Vs, S, al_cdr(R), Sz, al_wrap((N + 1)), al_cons(al_car(R), Acc))
                    end
            end
    end.

%% Decode a field section; a nonzero Required Insert Count (dynamic table use) is rejected, as is a
%% Sign bit of 1, whose Base would be negative (RFC 9204 Section 4.5.1.2); any Delta Base with Sign 0 is
%% allowed since the section references no dynamic entry. Sections larger than the advertised
%% field section size are rejected, and an empty section decodes to the empty list.
% -spec qpack_decode_field_section(string()) -> list({string(), string()}) | nil.
qpack_decode_field_section(S) ->
    Ric = qpack_decode_int(S, 0, 8),
    case ((Ric =:= nil orelse Ric =:= []) orelse
        (not (al_car(Ric) =:= 0)) orelse
        (al_cdr(Ric) >= al_len(S)) orelse
        ((al_at(S, al_cdr(Ric)) band 128) =:= 128)) of
        true -> nil;
        false ->
            Base = qpack_decode_int(S, al_cdr(Ric), 7),
            case (Base =:= nil orelse Base =:= []) of
                true -> nil;
                false -> dec_fields(st_names(), st_values(), S, al_cdr(Base), 0, 0, nil)
            end
    end.

%% Value of the first field named name, or "".
% -spec h3_header_get(list({string(), string()}), string()) -> string().
h3_header_get(Fs, Name) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> "";
        false -> case (al_car(al_car(Fs)) =:= Name) of
            true -> al_cdr(al_car(Fs));
            false -> h3_header_get(al_cdr(Fs), Name)
        end
    end.

%% Encode a varint the library produced itself; an out-of-range value is a bug.
% local
% -spec vlq(integer()) -> string().
vlq(V) ->
    E = acr_quic:quic_vlq_encode(V),
    case (E =:= nil orelse E =:= []) of
        true -> error("acr_h3: varint out of range");
        false -> E
    end.

%% Encode SETTINGS identifier/value pairs.
% local
% -spec enc_settings(list({integer(), integer()}), list(string())) -> string().
enc_settings(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> enc_settings(al_cdr(Ps), al_cons((vlq(al_car(al_car(Ps))) ++ vlq(al_cdr(al_car(Ps)))), Acc))
    end.

%% Frame type and payload of a frame.
% local
% -spec frame_parts(h3frame()) -> {integer(), string()}.
frame_parts(F) ->
    case F of
        {h3data, D} -> al_cons(0, D);
        {h3headers, B} -> al_cons(1, B);
        {h3settings, Ps} -> al_cons(4, enc_settings(Ps, nil));
        {h3goaway, Id} -> al_cons(7, vlq(Id));
        {h3cancelpush, Id_1} -> al_cons(3, vlq(Id_1));
        {h3maxpushid, Id_2} -> al_cons(13, vlq(Id_2));
        {h3unknown, Ft, P} -> al_cons(Ft, P);
        _ -> nil
    end.

%% Wire encoding: type varint, length varint, payload.
% -spec h3_encode_frame(h3frame()) -> string().
h3_encode_frame(F) ->
    P = frame_parts(F),
    (vlq(al_car(P)) ++ vlq(al_len(al_cdr(P))) ++ al_cdr(P)).

%% Concatenated wire encoding of several frames.
% -spec h3_encode_frames(list(h3frame())) -> string().
h3_encode_frames(Fs) ->
    bytes_concat(h3_enc_list(Fs, nil)).

%% Encode frames into an ordered chunk list.
% local
% -spec h3_enc_list(list(h3frame()), list(string())) -> list(string()).
h3_enc_list(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> lists:reverse(Acc);
        false -> h3_enc_list(al_cdr(Fs), al_cons(h3_encode_frame(al_car(Fs)), Acc))
    end.

%% True for identifiers reserved for greasing (0x1f * N + 0x21).
% local
% -spec reserved_id(integer()) -> boolean().
reserved_id(V) ->
    ((V >= 33) andalso (al_mod(al_wrap((V - 33)), 31) =:= 0)).

%% True when a SETTINGS payload is a complete list of pairs with no duplicate and no HTTP/2-only ids;
%% seen ids live in a map so the duplicate check stays linear.
% local
% -spec settings_valid(string(), integer(), #{integer() => boolean()}) -> boolean().
settings_valid(S, Off, Seen) ->
    case (Off >= al_len(S)) of
        true -> true;
        false ->
            K = acr_quic:quic_vlq_decode(S, Off),
            case (K =:= nil orelse K =:= []) of
                true -> nil;
                false ->
                    V = acr_quic:quic_vlq_decode(S, al_cdr(K)),
                    case (V =:= nil orelse V =:= []) of
                        true -> nil;
                        false -> case ((al_car(K) =:= 0) orelse ((al_car(K) >= 2) andalso (al_car(K) =< 5))) of
                            true -> nil;
                            false -> case maps:is_key(al_car(K), Seen) of
                                true -> nil;
                                false -> settings_valid(S, al_cdr(V), al_put(Seen, al_car(K), true))
                            end
                        end
                    end
            end
    end.

%% Bind adjacent QUIC varint results without attempting the second read when the first fails.
% @macro
with_vlq_pair(Names, S, Off, Body) ->
    Fst = al_car(Names),
    Snd = al_car(al_cdr(Names)),
    (['let*'] ++ [[[Fst, ['q/quic-vlq-decode', S, Off]], [Snd, ['if', [null, Fst], nil, ['q/quic-vlq-decode', S, [cdr, Fst]]]]]] ++ Body).

%% Decode the pairs of a validated SETTINGS payload.
% local
% -spec dec_settings(string(), integer(), list({integer(), integer()})) -> list({integer(), integer()}).
dec_settings(S, Off, Acc) ->
    with_vlq_pair(
        k(v),
        S,
        Off,
        [case ((k =:= nil orelse k =:= []) orelse (v =:= nil orelse v =:= [])) of
            true -> lists:reverse(Acc);
            false -> dec_settings(S, al_cdr(v), al_cons(al_cons(al_car(k), al_car(v)), Acc))
        end]
    ).

%% Decode a payload that must be exactly one varint.
% local
% -spec dec_one(string()) -> integer().
dec_one(P) ->
    R = acr_quic:quic_vlq_decode(P, 0),
    case ((not (R =:= nil orelse R =:= [])) andalso (al_cdr(R) =:= al_len(P))) of
        true -> al_car(R);
        false -> -1
    end.

%% Build a frame of type ft from its payload; nil for malformed payloads, PUSH_PROMISE and HTTP/2 types.
% local
% -spec make_frame(integer(), string()) -> h3frame() | nil.
make_frame(Ft, P) ->
    case (Ft =:= 0) of
        true -> {h3data, P};
        false -> case (Ft =:= 1) of
            true -> {h3headers, P};
            false -> case (Ft =:= 4) of
                true -> case al_truthy(settings_valid(P, 0, #{})) of
                    true -> {h3settings, dec_settings(P, 0, nil)};
                    false -> nil
                end;
                false -> case ((Ft =:= 3) orelse (Ft =:= 7) orelse (Ft =:= 13)) of
                    true -> V = dec_one(P),
                    case (V < 0) of
                        true -> nil;
                        false -> case (Ft =:= 3) of
                            true -> {h3cancelpush, V};
                            false -> case (Ft =:= 7) of
                                true -> {h3goaway, V};
                                false -> {h3maxpushid, V}
                            end
                        end
                    end;
                    false -> case ((Ft =:= 2) orelse (Ft =:= 5) orelse (Ft =:= 6) orelse (Ft =:= 8) orelse (Ft =:= 9)) of
                        true -> nil;
                        false -> {h3unknown, Ft, P}
                    end
                end
            end
        end
    end.

%% Status of the frame at off: 1 complete, 0 incomplete, -1 malformed (a varint that does not decode
%% although 8 bytes are present); bounds use subtraction so a huge length cannot wrap.
% local
% -spec frame_status(string(), integer()) -> integer().
frame_status(S, Off) ->
    T1 = acr_quic:quic_vlq_decode(S, Off),
    case (T1 =:= nil orelse T1 =:= []) of
        true ->
            case (8 =< al_wrap((al_len(S) - Off))) of
                true -> -1;
                false -> 0
            end;
        false ->
            L1 = acr_quic:quic_vlq_decode(S, al_cdr(T1)),
            case (L1 =:= nil orelse L1 =:= []) of
                true -> case (8 =< al_wrap((al_len(S) - al_cdr(T1)))) of
                    true -> -1;
                    false -> 0
                end;
                false -> case ((al_car(L1) < 0) orelse (al_car(L1) > al_wrap((al_len(S) - al_cdr(L1))))) of
                    true -> 0;
                    false -> 1
                end
            end
    end.

%% Decode the complete frame at off as (frame . next).
% local
% -spec frame_at(string(), integer()) -> {h3frame(), integer()} | nil.
frame_at(S, Off) ->
    with_vlq_pair(
        t1(l1),
        S,
        Off,
        [case ((t1 =:= nil orelse t1 =:= []) orelse (l1 =:= nil orelse l1 =:= [])) of
            true -> nil;
            false ->
                P0 = al_cdr(l1),
                N = al_car(l1),
                F = case ((N < 0) orelse (N > al_wrap((al_len(S) - P0)))) of
                    true -> nil;
                    false -> make_frame(al_car(t1), al_sub(S, P0, al_wrap((P0 + N))))
                end,
                case (F =:= nil orelse F =:= []) of
                    true -> nil;
                    false -> al_cons(F, al_wrap((P0 + N)))
                end
        end]
    ).

%% Decode every frame in a complete buffer.
% local
% -spec dec_frames(string(), integer(), list(h3frame())) -> list(h3frame()) | nil.
dec_frames(S, Off, Acc) ->
    case (Off >= al_len(S)) of
        true -> lists:reverse(Acc);
        false ->
            R = frame_at(S, Off),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false -> dec_frames(S, al_cdr(R), al_cons(al_car(R), Acc))
            end
    end.

%% Decode a complete sequence of frames (a finished request or response stream), or nil.
% -spec h3_decode_frames(string()) -> list(h3frame()) | nil.
h3_decode_frames(S) ->
    dec_frames(S, 0, nil).

make_h3request(Method, Path, Authority, Headers, Body) -> #h3request{method = Method, path = Path, authority = Authority, headers = Headers, body = Body}.
h3request_p(X) -> is_record(X, h3request).
h3request_method(#h3request{method = Val}) -> Val.
h3request_with_method(Rec, Val) -> Rec#h3request{method = Val}.
h3request_path(#h3request{path = Val}) -> Val.
h3request_with_path(Rec, Val) -> Rec#h3request{path = Val}.
h3request_authority(#h3request{authority = Val}) -> Val.
h3request_with_authority(Rec, Val) -> Rec#h3request{authority = Val}.
h3request_headers(#h3request{headers = Val}) -> Val.
h3request_with_headers(Rec, Val) -> Rec#h3request{headers = Val}.
h3request_body(#h3request{body = Val}) -> Val.
h3request_with_body(Rec, Val) -> Rec#h3request{body = Val}.

make_h3response(Status, Headers, Body) -> #h3response{status = Status, headers = Headers, body = Body}.
h3response_p(X) -> is_record(X, h3response).
h3response_status(#h3response{status = Val}) -> Val.
h3response_with_status(Rec, Val) -> Rec#h3response{status = Val}.
h3response_headers(#h3response{headers = Val}) -> Val.
h3response_with_headers(Rec, Val) -> Rec#h3response{headers = Val}.
h3response_body(#h3response{body = Val}) -> Val.
h3response_with_body(Rec, Val) -> Rec#h3response{body = Val}.

make_h3server(Lst, Pid, Port) -> #h3server{lst = Lst, pid = Pid, port = Port}.
h3server_p(X) -> is_record(X, h3server).
h3server_lst(#h3server{lst = Val}) -> Val.
h3server_with_lst(Rec, Val) -> Rec#h3server{lst = Val}.
h3server_pid(#h3server{pid = Val}) -> Val.
h3server_with_pid(Rec, Val) -> Rec#h3server{pid = Val}.
h3server_port(#h3server{port = Val}) -> Val.
h3server_with_port(Rec, Val) -> Rec#h3server{port = Val}.

make_h3client(Conn, CtlSid, Ctl, Host) -> #h3client{conn = Conn, ctl_sid = CtlSid, ctl = Ctl, host = Host}.
h3client_p(X) -> is_record(X, h3client).
h3client_conn(#h3client{conn = Val}) -> Val.
h3client_with_conn(Rec, Val) -> Rec#h3client{conn = Val}.
h3client_ctl_sid(#h3client{ctl_sid = Val}) -> Val.
h3client_with_ctl_sid(Rec, Val) -> Rec#h3client{ctl_sid = Val}.
h3client_ctl(#h3client{ctl = Val}) -> Val.
h3client_with_ctl(Rec, Val) -> Rec#h3client{ctl = Val}.
h3client_host(#h3client{host = Val}) -> Val.
h3client_with_host(Rec, Val) -> Rec#h3client{host = Val}.

%% Our SETTINGS: no dynamic table, no blocked streams, 64 KiB field sections, plus one grease pair.
% local
% -spec our_settings() -> h3frame().
our_settings() ->
    {h3settings, [al_cons(1, 0), al_cons(7, 0), al_cons(6, 65536), al_cons(64, 7)]}.

%% Control stream preface: stream type 0x00, SETTINGS, then a reserved frame receivers must skip.
% local
% -spec control_preface() -> string().
control_preface() ->
    (bytes_byte(0) ++ h3_encode_frame(our_settings()) ++ h3_encode_frame({h3unknown, 33, "grease"})).

%% Lowercase ASCII header names (RFC 9114 Section 4.2 requires lowercase field names).
% local
% -spec lower_loop(string(), integer(), list(string())) -> string().
lower_loop(S, I, Acc) ->
    case (I >= al_len(S)) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(S, I),
            lower_loop(
                S,
                al_wrap((I + 1)),
                al_cons(bytes_byte(
                    case ((C >= 65) andalso (C =< 90)) of
                        true -> al_wrap((C + 32));
                        false -> C
                    end
                ), Acc)
            )
    end.

%% Lowercase every header name.
% local
% -spec lower_headers(list({string(), string()}), list({string(), string()})) -> list({string(), string()}).
lower_headers(Hs, Acc) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            lower_headers(
                al_cdr(Hs),
                al_cons(al_cons(lower_loop(al_car(al_car(Hs)), 0, nil), al_cdr(al_car(Hs))), Acc)
            )
    end.

%% True for an RFC 9110 tchar that may appear in an HTTP/3 field name: lowercase letters, digits and
%% !#$%&'*+-.^_`|~ (uppercase is malformed in HTTP/3, RFC 9114 Section 4.2).
% local
% -spec tchar_lower(integer()) -> boolean().
tchar_lower(C) ->
    (((C >= 97) andalso (C =< 122)) orelse
        ((C >= 48) andalso (C =< 57)) orelse
        (C =:= 33) orelse
        (C =:= 35) orelse
        (C =:= 36) orelse
        (C =:= 37) orelse
        (C =:= 38) orelse
        (C =:= 39) orelse
        (C =:= 42) orelse
        (C =:= 43) orelse
        (C =:= 45) orelse
        (C =:= 46) orelse
        (C =:= 94) orelse
        (C =:= 95) orelse
        (C =:= 96) orelse
        (C =:= 124) orelse
        (C =:= 126)).

%% True when s[i..] is non-empty and made only of lowercase tchar bytes (an RFC 9110 token).
% local
% -spec token_lower(string(), integer()) -> boolean().
token_lower(S, I) ->
    case (I >= al_len(S)) of
        true -> (I > 0);
        false -> case al_truthy(tchar_lower(al_at(S, I))) of
            true -> token_lower(S, al_wrap((I + 1)));
            false -> nil
        end
    end.

%% True for any RFC 9110 tchar byte (including uppercase letters, used to validate :method).
% local
% -spec tchar(integer()) -> boolean().
tchar(C) ->
    case ((C >= 65) andalso (C =< 90)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            tchar_lower(C)
    end.

%% True when s[i..] is non-empty and made only of RFC 9110 tchar bytes.
% local
% -spec token_ok(string(), integer()) -> boolean().
token_ok(S, I) ->
    case (I >= al_len(S)) of
        true -> (I > 0);
        false -> case al_truthy(tchar(al_at(S, I))) of
            true -> token_ok(S, al_wrap((I + 1)));
            false -> nil
        end
    end.

%% True for an ASCII letter (A-Z or a-z).
% local
% -spec alpha_p(integer()) -> boolean().
alpha_p(C) ->
    (((C >= 65) andalso (C =< 90)) orelse ((C >= 97) andalso (C =< 122))).

%% True when s[i..] matches RFC 3986 Section 3.1 scheme tail characters (ALPHA / DIGIT / "+" / "-" / ".").
% local
% -spec scheme_tail(string(), integer()) -> boolean().
scheme_tail(S, I) ->
    case (I >= al_len(S)) of
        true -> true;
        false ->
            C = al_at(S, I),
            case (al_truthy(alpha_p(C)) orelse
                ((C >= 48) andalso (C =< 57)) orelse
                (C =:= 43) orelse
                (C =:= 45) orelse
                (C =:= 46)) of
                true -> scheme_tail(S, al_wrap((I + 1)));
                false -> nil
            end
    end.

%% True when s is a valid RFC 3986 URI scheme.
% local
% -spec scheme_ok(string()) -> boolean().
scheme_ok(S) ->
    case (al_len(S) > 0) of
        true ->
            case al_truthy(alpha_p(al_at(S, 0))) of true -> scheme_tail(S, 1); false -> nil end;
        false -> nil
    end.

%% True when s contains ASCII space or horizontal tab.
% local
% -spec has_ws(string()) -> boolean().
has_ws(S) ->
    ((bytes_find_byte(S, 0, 32) >= 0) orelse (bytes_find_byte(S, 0, 9) >= 0)).

%% True when s is a well-formed :authority or host value (non-empty, no whitespace, userinfo or path/query/fragment).
% local
% -spec authority_ok(string()) -> boolean().
authority_ok(S) ->
    ((al_len(S) > 0) andalso
        (not al_truthy(has_ws(S))) andalso
        (bytes_find_byte(S, 0, 64) < 0) andalso
        (bytes_find_byte(S, 0, 47) < 0) andalso
        (bytes_find_byte(S, 0, 63) < 0) andalso
        (bytes_find_byte(S, 0, 35) < 0)).

%% True when n is a valid field name: a lowercase token, or ':' followed by one for pseudo-headers.
% local
% -spec name_ok(string()) -> boolean().
name_ok(N) ->
    case al_truthy(pseudo_p(N)) of
        true -> case (al_len(N) > 1) of true -> token_lower(al_sub(N, 1, al_len(N)), 0); false -> nil end;
        false -> token_lower(N, 0)
    end.

%% True for a byte allowed in a field value: HTAB, SP, VCHAR or obs-text (RFC 9110 Section 5.5).
% local
% -spec value_byte(integer()) -> boolean().
value_byte(B) ->
    ((B =:= 9) orelse ((B >= 32) andalso (B =< 126)) orelse (B >= 128)).

%% True when s[i..] holds only field value bytes.
% local
% -spec value_bytes(string(), integer()) -> boolean().
value_bytes(S, I) ->
    case (I >= al_len(S)) of
        true -> true;
        false -> case al_truthy(value_byte(al_at(S, I))) of
            true -> value_bytes(S, al_wrap((I + 1)));
            false -> nil
        end
    end.

%% True when b is SP or HTAB.
% local
% -spec ows_byte(integer()) -> boolean().
ows_byte(B) ->
    ((B =:= 32) orelse (B =:= 9)).

%% True when s is not a valid field-content sequence: a control byte (NUL, CR, LF and other CTLs, DEL)
%% or leading/trailing SP/HTAB makes the field malformed (RFC 9114 Sections 4.2 and 10.3).
% local
% -spec has_ctl(string()) -> boolean().
has_ctl(S) ->
    case (not al_truthy(value_bytes(S, 0))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_len(S) > 0) of
                true ->
                    case ows_byte(al_at(S, 0)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            ows_byte(al_at(S, al_wrap((al_len(S) - 1))))
                    end;
                false -> nil
            end
    end.

%% True when field names are lowercase RFC 9110 tokens, every value is valid field-content and every
%% pseudo-header precedes the regular fields.
% local
% -spec fields_valid(list({string(), string()}), boolean()) -> boolean().
fields_valid(Fs, SeenRegular) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false ->
            N = al_car(al_car(Fs)),
            Pseudo = pseudo_p(N),
            case ((not al_truthy(name_ok(N))) orelse al_truthy(has_ctl(al_cdr(al_car(Fs))))) of
                true -> nil;
                false -> case (al_truthy(Pseudo) andalso al_truthy(SeenRegular)) of
                    true -> nil;
                    false -> fields_valid(
                        al_cdr(Fs),
                        case SeenRegular of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                (not al_truthy(Pseudo))
                        end
                    )
                end
            end
    end.

%% True for a pseudo-header field name (leading colon).
% local
% -spec pseudo_p(string()) -> boolean().
pseudo_p(N) ->
    ((al_len(N) > 0) andalso (al_at(N, 0) =:= 58)).

%% True for connection-specific fields that make an HTTP/3 message malformed (RFC 9114 Section 4.2);
%% te is allowed only with the value "trailers".
% local
% -spec conn_specific(string(), string()) -> boolean().
conn_specific(N, V) ->
    ((N =:= "connection") orelse
        (N =:= "keep-alive") orelse
        (N =:= "proxy-connection") orelse
        (N =:= "transfer-encoding") orelse
        (N =:= "upgrade") orelse
        ((N =:= "te") andalso (not (V =:= "trailers")))).

%% True when every pseudo-header is one of allowed and appears once, and no connection-specific
%% field is present (RFC 9114 Sections 4.2 and 4.3).
% local
% -spec fields_allowed(list({string(), string()}), list(string()), list(string())) -> boolean().
fields_allowed(Fs, Allowed, Seen) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false ->
            N = al_car(al_car(Fs)),
            case al_truthy(conn_specific(N, al_cdr(al_car(Fs)))) of
                true -> nil;
                false -> case al_truthy(pseudo_p(N)) of
                    true -> case (al_null(member(N, Allowed)) orelse (not al_null(member(N, Seen)))) of
                        true -> nil;
                        false -> fields_allowed(al_cdr(Fs), Allowed, al_cons(N, Seen))
                    end;
                    false -> fields_allowed(al_cdr(Fs), Allowed, Seen)
                end
            end
    end.

%% Number of fields named name.
% local
% -spec count_field(list({string(), string()}), string(), integer()) -> integer().
count_field(Fs, Name, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false ->
            count_field(
                al_cdr(Fs),
                Name,
                case (al_car(al_car(Fs)) =:= Name) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% True when :authority and host headers (when present) are valid and consistent (RFC 9114 Section 4.3.1).
% local
% -spec host_authority_ok(list({string(), string()})) -> boolean().
host_authority_ok(Fs) ->
    Ac = count_field(Fs, ":authority", 0),
    Hc = count_field(Fs, "host", 0),
    Au = h3_header_get(Fs, ":authority"),
    Ho = h3_header_get(Fs, "host"),
    case (Hc =< 1) of
        true ->
            case ((Ac =:= 0) orelse al_truthy(authority_ok(Au))) of
                true ->
                    case (Hc =:= 0) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case al_truthy(authority_ok(Ho)) of
                                true ->
                                    ((Ac =:= 0) orelse (lower_loop(Au, 0, nil) =:= lower_loop(Ho, 0, nil)));
                                false -> nil
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when :path is valid for the request scheme and method (RFC 9114 Section 4.3.1).
% local
% -spec path_ok(string(), string(), string()) -> boolean().
path_ok(M, Sc, P) ->
    Sl = lower_loop(Sc, 0, nil),
    ((al_len(P) > 0) andalso
        (not al_truthy(has_ws(P))) andalso
        ((not ((Sl =:= "http") orelse (Sl =:= "https"))) orelse
            (al_at(P, 0) =:= 47) orelse
            ((M =:= "OPTIONS") andalso (P =:= "*")))).

%% True for a well-formed request header section: valid names/values, only request pseudo-headers, each at
%% most once, valid :method token, consistent :authority/host, and :scheme plus :path for every method but CONNECT.
% local
% -spec request_fields_ok(list({string(), string()})) -> boolean().
request_fields_ok(Fs) ->
    M = h3_header_get(Fs, ":method"),
    Sc = h3_header_get(Fs, ":scheme"),
    P = h3_header_get(Fs, ":path"),
    case al_truthy(fields_valid(Fs, nil)) of
        true ->
            case al_truthy(fields_allowed(Fs, [":method", ":scheme", ":authority", ":path"], nil)) of
                true ->
                    case al_truthy(token_ok(M, 0)) of
                        true ->
                            case al_truthy(host_authority_ok(Fs)) of
                                true ->
                                    case (M =:= "CONNECT") of
                                        true ->
                                            ((count_field(Fs, ":scheme", 0) =:= 0) andalso
                                                (count_field(Fs, ":path", 0) =:= 0) andalso
                                                (count_field(Fs, ":authority", 0) =:= 1));
                                        false -> case al_truthy(scheme_ok(Sc)) of true -> path_ok(M, Sc, P); false -> nil end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True for a well-formed response header section: valid names and exactly one :status pseudo-header.
% local
% -spec response_fields_ok(list({string(), string()})) -> boolean().
response_fields_ok(Fs) ->
    case al_truthy(fields_valid(Fs, nil)) of
        true ->
            case al_truthy(fields_allowed(Fs, [":status"], nil)) of
                true ->
                    (count_field(Fs, ":status", 0) =:= 1);
                false -> nil
            end;
        false -> nil
    end.

%% True when a trailer section decodes and is well formed: valid names, no pseudo-headers and no
%% connection-specific fields (RFC 9114 Section 4.1).
% local
% -spec trailers_ok(string()) -> boolean().
trailers_ok(Blk) ->
    Fs = qpack_decode_field_section(Blk),
    case (not (Fs =:= nil orelse Fs =:= [])) of
        true ->
            case al_truthy(fields_valid(Fs, nil)) of true -> fields_allowed(Fs, nil, nil); false -> nil end;
        false -> nil
    end.

%% Regular (non-pseudo) fields in order.
% local
% -spec regular_fields(list({string(), string()}), list({string(), string()})) -> list({string(), string()}).
regular_fields(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            regular_fields(
                al_cdr(Fs),
                case al_truthy(pseudo_p(al_car(al_car(Fs)))) of
                    true -> Acc;
                    false -> al_cons(al_car(Fs), Acc)
                end
            )
    end.

%% Concatenate DATA payloads, skipping unknown frames; nil when HEADERS appear after DATA except one
%% valid trailer section, or when anything follows the trailers.
% local
% -spec data_body(list(h3frame()), list(string()), boolean()) -> string() | nil.
data_body(Fs, Acc, Trailers) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            case al_car(Fs) of
                {h3data, D} -> case al_truthy(Trailers) of
                    true -> nil;
                    false -> data_body(al_cdr(Fs), al_cons(D, Acc), nil)
                end;
                {h3headers, B} -> case (al_truthy(Trailers) orelse (not al_truthy(trailers_ok(B)))) of
                    true -> nil;
                    false -> data_body(al_cdr(Fs), Acc, true)
                end;
                {h3unknown, _, _} -> data_body(al_cdr(Fs), Acc, Trailers);
                _ -> nil
            end
    end.

%% Drop leading unknown frames.
% local
% -spec skip_unknown(list(h3frame())) -> list(h3frame()).
skip_unknown(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Fs;
        false ->
            case al_car(Fs) of
                {h3unknown, _, _} -> skip_unknown(al_cdr(Fs));
                _ -> Fs
            end
    end.

%% Split DATA bodies into frames of at most 16 KiB.
% local
% -spec data_frames(string(), integer(), list(h3frame())) -> list(h3frame()).
data_frames(Body, Off, Acc) ->
    case (Off >= al_len(Body)) of
        true -> lists:reverse(Acc);
        false ->
            E = case (al_wrap((Off + 16384)) < al_len(Body)) of
                true -> al_wrap((Off + 16384));
                false -> al_len(Body)
            end,
            data_frames(Body, E, al_cons({h3data, al_sub(Body, Off, E)}, Acc))
    end.

%% Parse a complete request stream into an H3Request, or nil when malformed (H3_MESSAGE_ERROR).
% -spec h3_parse_request(string()) -> h3request() | nil.
h3_parse_request(Wire) ->
    Fs0 = h3_decode_frames(Wire),
    case (Fs0 =:= nil orelse Fs0 =:= []) of
        true -> nil;
        false ->
            Fs = skip_unknown(Fs0),
            case (Fs =:= nil orelse Fs =:= []) of
                true -> nil;
                false ->
                    case al_car(Fs) of
                        {h3headers, Blk} -> Fields = qpack_decode_field_section(Blk),
                        Body = data_body(al_cdr(Fs), nil, nil),
                        case ((Fields =:= nil orelse Fields =:= []) orelse
                            (Body =:= nil orelse Body =:= []) orelse
                            (not al_truthy(request_fields_ok(Fields))) orelse
                            (not al_truthy(length_ok(Fields, al_len(Body), true)))) of
                            true -> nil;
                            false ->
                                make_h3request(
                                    h3_header_get(Fields, ":method"),
                                    h3_header_get(Fields, ":path"),
                                    h3_header_get(Fields, ":authority"),
                                    regular_fields(Fields, nil),
                                    Body
                                )
                        end;
                        _ -> nil
                    end
            end
    end.

%% Parse a decimal string of 1..18 digits, or -1.
% local
% -spec parse_dec(string(), integer(), integer()) -> integer().
parse_dec(S, I, Acc) ->
    case ((al_len(S) =:= 0) orelse (al_len(S) > 18)) of
        true -> -1;
        false -> case (I >= al_len(S)) of
            true -> Acc;
            false -> case ((al_at(S, I) >= 48) andalso (al_at(S, I) =< 57)) of
                true -> parse_dec(S, al_wrap((I + 1)), al_wrap((al_wrap((Acc * 10)) + al_wrap((al_at(S, I) - 48)))));
                false -> -1
            end
        end
    end.

%% True when content-length appears at most once with a decimal value that (when check) equals the
%% received body length; duplicate, empty or non-numeric values are malformed.
% local
% -spec length_ok(list({string(), string()}), integer(), boolean()) -> boolean().
length_ok(Fields, N, Check) ->
    K = count_field(Fields, "content-length", 0),
    case (K =:= 0) of
        true -> true;
        false -> case (K > 1) of
            true -> nil;
            false -> V = parse_dec(h3_header_get(Fields, "content-length"), 0, 0),
            ((V >= 0) andalso ((not al_truthy(Check)) orelse (V =:= N)))
        end
    end.

%% Parse a three-digit :status value, or -1.
% local
% -spec parse_status(string()) -> integer().
parse_status(S) ->
    case (not (al_len(S) =:= 3)) of
        true -> -1;
        false ->
            A = al_wrap((al_at(S, 0) - 48)),
            B = al_wrap((al_at(S, 1) - 48)),
            C = al_wrap((al_at(S, 2) - 48)),
            case ((A < 1) orelse (A > 9) orelse (B < 0) orelse (B > 9) orelse (C < 0) orelse (C > 9)) of
                true -> -1;
                false -> al_wrap((al_wrap((A * 100)) + al_wrap((al_wrap((B * 10)) + C))))
            end
    end.

%% Skip interim (1xx) response header blocks after validating them; 101 is not valid in HTTP/3 and
%% content-length or transfer-encoding on a 1xx response is malformed (RFC 9110 Sections 8.6, 15.2).
% local
% -spec final_response(list(h3frame())) -> {list({string(), string()}), list(h3frame())} | nil.
final_response(Fs) ->
    Fs1 = skip_unknown(Fs),
    case (Fs1 =:= nil orelse Fs1 =:= []) of
        true -> nil;
        false ->
            case al_car(Fs1) of
                {h3headers, Blk} -> Fields = qpack_decode_field_section(Blk),
                case ((Fields =:= nil orelse Fields =:= []) orelse (not al_truthy(response_fields_ok(Fields)))) of
                    true -> nil;
                    false ->
                        St = parse_status(h3_header_get(Fields, ":status")),
                        case ((St < 0) orelse (St =:= 101)) of
                            true -> nil;
                            false -> case (St < 200) of
                                true -> case ((count_field(Fields, "content-length", 0) > 0) orelse
                                    (count_field(Fields, "transfer-encoding", 0) > 0)) of
                                    true -> nil;
                                    false -> final_response(al_cdr(Fs1))
                                end;
                                false -> al_cons(Fields, al_cdr(Fs1))
                            end
                        end
                end;
                _ -> nil
            end
    end.

%% True for a final response that never has content: any response to HEAD, 204 and 304 (RFC 9110
%% Section 6.4.1); its DATA must be empty and its content-length is not compared with the body.
% local
% -spec no_content(integer(), boolean()) -> boolean().
no_content(Status, Head) ->
    case Head of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Status =:= 204) orelse (Status =:= 304))
    end.

%% Parse a complete response stream (interim 1xx blocks skipped; HEAD, 204 and 304 responses must
%% carry no DATA bytes and skip the content-length body comparison) into an H3Response, or nil when
%% malformed.
% -spec h3_parse_response(string(), boolean()) -> h3response() | nil.
h3_parse_response(Wire, Head) ->
    Fs = h3_decode_frames(Wire),
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false ->
            Fr = final_response(Fs),
            case (Fr =:= nil orelse Fr =:= []) of
                true -> nil;
                false ->
                    Fields = al_car(Fr),
                    Body = data_body(al_cdr(Fr), nil, nil),
                    Status = parse_status(h3_header_get(Fields, ":status")),
                    case ((Body =:= nil orelse Body =:= []) orelse
                        (Status < 0) orelse
                        (al_truthy(no_content(Status, Head)) andalso (al_len(Body) > 0)) orelse
                        (not al_truthy(length_ok(Fields, al_len(Body), (not al_truthy(no_content(Status, Head))))))) of
                        true -> nil;
                        false -> make_h3response(Status, regular_fields(Fields, nil), Body)
                    end
            end
    end.

%% Drop pseudo-headers, content-length and connection-specific fields from application headers so
%% the library-generated message stays well formed.
% local
% -spec user_headers(list({string(), string()}), list({string(), string()})) -> list({string(), string()}).
user_headers(Hs, Acc) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            N = al_car(al_car(Hs)),
            user_headers(
                al_cdr(Hs),
                case (al_truthy(pseudo_p(N)) orelse
                    (N =:= "content-length") orelse
                    (N =:= "te") orelse
                    al_truthy(conn_specific(N, al_cdr(al_car(Hs))))) of
                    true -> Acc;
                    false -> al_cons(al_car(Hs), Acc)
                end
            )
    end.

%% Wire form of a response: HEADERS (with :status and content-length) and DATA frames; 204 and 304
%% responses carry neither content-length nor DATA (RFC 9110 Sections 8.6, 15.3.5, 15.4.5) and HEAD
%% responses keep content-length without DATA.
% local
% -spec response_wire(h3response(), boolean()) -> string().
response_wire(R, Head) ->
    Body = h3response_body(R),
    St = h3response_status(R),
    Bare = ((St =:= 204) orelse (St =:= 304)),
    Fields = append(
        [al_cons(":status", al_str(St))],
        user_headers(lower_headers(h3response_headers(R), nil), nil),
        case al_truthy(Bare) of
            true -> nil;
            false -> [al_cons("content-length", al_str(al_len(Body)))]
        end
    ),
    h3_encode_frames(
        al_cons({h3headers, qpack_encode_field_section(Fields)}, case (al_truthy(Head) orelse al_truthy(Bare)) of
            true -> nil;
            false -> data_frames(Body, 0, nil)
        end)
    ).

%% H3 connection error for the first frame that may not appear on a request stream (RFC 9114 Sections
%% 7.1, 7.2): HTTP/2-only types (0x02, 0x06, 0x08, 0x09) and control-only frames (CANCEL_PUSH,
%% SETTINGS, GOAWAY, MAX_PUSH_ID) are H3_FRAME_UNEXPECTED (261), as is a client's PUSH_PROMISE; a
%% server's PUSH_PROMISE is H3_ID_ERROR (264) since push is never enabled, and a frame truncated by the
%% end of the stream is H3_FRAME_ERROR (262). Returns 0 when every frame is permitted.
% local
% -spec request_frame_code(string(), integer(), boolean()) -> integer().
request_frame_code(S, Off, FromServer) ->
    case (Off >= al_len(S)) of
        true -> 0;
        false ->
            with_vlq_pair(
                t1(l1),
                S,
                Off,
                [begin
                    Ft = case (t1 =:= nil orelse t1 =:= []) of
                        true -> -1;
                        false -> al_car(t1)
                    end,
                    case ((Ft =:= 2) orelse
                        (Ft =:= 3) orelse
                        (Ft =:= 4) orelse
                        (Ft =:= 6) orelse
                        (Ft =:= 7) orelse
                        (Ft =:= 8) orelse
                        (Ft =:= 9) orelse
                        (Ft =:= 13)) of
                        true -> 261;
                        false -> case (Ft =:= 5) of
                            true -> case al_truthy(FromServer) of
                                true -> 264;
                                false -> 261
                            end;
                            false -> case ((l1 =:= nil orelse l1 =:= []) orelse (al_car(l1) > al_wrap((al_len(S) - al_cdr(l1))))) of
                                true -> 262;
                                false -> request_frame_code(S, al_wrap((al_cdr(l1) + al_car(l1))), FromServer)
                            end
                        end
                    end
                end]
            )
    end.

%% Test hook: the H3 connection error for a complete request (from-server nil) or response stream, or 0.
% -spec h3_request_frame_check(string(), boolean()) -> integer().
h3_request_frame_check(Wire, FromServer) ->
    request_frame_code(Wire, 0, FromServer).

%% Read a stream to FIN within deadline-ns, refusing more than limit bytes; nil on error or timeout.
% local
% !caps: (!io !actors)
% -spec read_to_fin(acr_quic:quicconn(), integer(), list(string()), integer(), integer(), integer()) -> string() | nil.
read_to_fin(C, Sid, Acc, Total, Limit, Deadline) ->
    Left = al_wrap(al_div(al_wrap((Deadline - sys_time_ns())), 1000000)),
    case (Left =< 0) of
        true -> nil;
        false ->
            R = acr_quic:quic_stream_recv(
                C,
                Sid,
                case (Left < 5000) of
                    true -> Left;
                    false -> 5000
                end
            ),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false -> case (al_wrap((Total + al_len(al_car(R)))) > Limit) of
                    true -> nil;
                    false -> case al_truthy(al_cdr(R)) of
                        true -> bytes_concat(lists:reverse(al_cons(al_car(R), Acc)));
                        false -> read_to_fin(C, Sid, al_cons(al_car(R), Acc), al_wrap((Total + al_len(al_car(R)))), Limit, Deadline)
                    end
                end
            end
    end.

make_h3ctlstep(Code, Next, Goaway, Settings) -> #h3ctlstep{code = Code, next = Next, goaway = Goaway, settings = Settings}.
h3ctlstep_p(X) -> is_record(X, h3ctlstep).
h3ctlstep_code(#h3ctlstep{code = Val}) -> Val.
h3ctlstep_with_code(Rec, Val) -> Rec#h3ctlstep{code = Val}.
h3ctlstep_next(#h3ctlstep{next = Val}) -> Val.
h3ctlstep_with_next(Rec, Val) -> Rec#h3ctlstep{next = Val}.
h3ctlstep_goaway(#h3ctlstep{goaway = Val}) -> Val.
h3ctlstep_with_goaway(Rec, Val) -> Rec#h3ctlstep{goaway = Val}.
h3ctlstep_settings(#h3ctlstep{settings = Val}) -> Val.
h3ctlstep_with_settings(Rec, Val) -> Rec#h3ctlstep{settings = Val}.

%% Largest control stream buffer kept while waiting for a frame to complete (64 KiB).
% local
% -spec ctl_buf_max() -> integer().
ctl_buf_max() ->
    65536.

%% H3 error for a complete control frame that failed to decode: malformed SETTINGS is
%% H3_SETTINGS_ERROR, other malformed known frames H3_FRAME_ERROR and reserved HTTP/2 or
%% PUSH_PROMISE types H3_FRAME_UNEXPECTED, all preceded by the SETTINGS-first rule.
% local
% -spec bad_ctl_code(string(), boolean()) -> integer().
bad_ctl_code(Buf, Got) ->
    T1 = acr_quic:quic_vlq_decode(Buf, 0),
    Ft = case (T1 =:= nil orelse T1 =:= []) of
        true -> -1;
        false -> al_car(T1)
    end,
    case (Ft =:= 4) of
        true -> case al_truthy(Got) of
            true -> 261;
            false -> 265
        end;
        false -> case (not al_truthy(Got)) of
            true -> 266;
            false -> case ((Ft =:= 3) orelse (Ft =:= 7) orelse (Ft =:= 13)) of
                true -> 262;
                false -> 261
            end
        end
    end.

%% Declared payload length of the frame at the start of buf, or -1 while its header is incomplete.
% local
% -spec declared_len(string()) -> integer().
declared_len(Buf) ->
    with_vlq_pair(
        t1(l1),
        Buf,
        0,
        [case (l1 =:= nil orelse l1 =:= []) of
            true -> -1;
            false -> al_car(l1)
        end]
    ).

%% Apply the control stream rules (RFC 9114 Sections 5.2, 6.2.1, 7.2) to the first frame in buf:
%% SETTINGS must come first and only once, DATA/HEADERS are unexpected, and a buffer or declared frame
%% payload over 64 KiB is H3_EXCESSIVE_LOAD before anything is decoded. A GOAWAY id may never exceed
%% the previous one (last, -1 = none) and a client (the receiving side is a client) needs a
%% client-initiated bidirectional stream id in GOAWAY (else H3_ID_ERROR) and never accepts MAX_PUSH_ID.
% local
% -spec control_next(string(), boolean(), boolean(), integer()) -> h3ctlstep().
control_next(Buf, Got, Client, Last) ->
    St = frame_status(Buf, 0),
    case (St < 0) of
        true -> make_h3ctlstep(262, 0, -1, nil);
        false -> case (declared_len(Buf) > ctl_buf_max()) of
            true -> make_h3ctlstep(263, 0, -1, nil);
            false -> case (St =:= 0) of
                true -> case (al_len(Buf) > al_wrap((ctl_buf_max() + 16))) of
                    true -> make_h3ctlstep(263, 0, -1, nil);
                    false -> make_h3ctlstep(0, 0, -1, nil)
                end;
                false -> R = frame_at(Buf, 0),
                case (R =:= nil orelse R =:= []) of
                    true -> make_h3ctlstep(bad_ctl_code(Buf, Got), 0, -1, nil);
                    false ->
                        Nx = al_cdr(R),
                        case al_car(R) of
                            {h3settings, _} -> case al_truthy(Got) of
                                true -> make_h3ctlstep(261, 0, -1, nil);
                                false -> make_h3ctlstep(1, Nx, -1, true)
                            end;
                            {h3goaway, Id} -> case (not al_truthy(Got)) of
                                true -> make_h3ctlstep(266, 0, -1, nil);
                                false -> case ((al_truthy(Client) andalso (not ((Id band 3) =:= 0))) orelse ((Last >= 0) andalso (Id > Last))) of
                                    true -> make_h3ctlstep(264, 0, -1, nil);
                                    false -> make_h3ctlstep(1, Nx, Id, nil)
                                end
                            end;
                            {h3unknown, _, _} -> case al_truthy(Got) of
                                true -> make_h3ctlstep(1, Nx, -1, nil);
                                false -> make_h3ctlstep(266, 0, -1, nil)
                            end;
                            {h3maxpushid, _} -> case (not al_truthy(Got)) of
                                true -> make_h3ctlstep(266, 0, -1, nil);
                                false -> case al_truthy(Client) of
                                    true -> make_h3ctlstep(261, 0, -1, nil);
                                    false -> make_h3ctlstep(1, Nx, -1, nil)
                                end
                            end;
                            {h3cancelpush, _} -> case al_truthy(Got) of
                                true -> make_h3ctlstep(1, Nx, -1, nil);
                                false -> make_h3ctlstep(266, 0, -1, nil)
                            end;
                            _ -> make_h3ctlstep(
                                case al_truthy(Got) of
                                    true -> 261;
                                    false -> 266
                                end,
                                0,
                                -1,
                                nil
                            )
                        end
                end
            end
        end
    end.

%% Fold control-next over a whole buffer, returning the first H3 error code or 0.
% local
% -spec ctl_check(string(), boolean(), boolean(), integer()) -> integer().
ctl_check(Buf, Got, Client, Last) ->
    S = control_next(Buf, Got, Client, Last),
    case (h3ctlstep_code(S) =:= 1) of
        true ->
            ctl_check(
                al_sub(Buf, h3ctlstep_next(S), al_len(Buf)),
                case Got of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        h3ctlstep_settings(S)
                end,
                Client,
                case (h3ctlstep_goaway(S) >= 0) of
                    true -> h3ctlstep_goaway(S);
                    false -> Last
                end
            );
        false -> h3ctlstep_code(S)
    end.

%% Test hook: run the control stream rules a server applies to a client's control stream bytes
%% (after the stream type); returns the H3 error code the connection would close with, or 0.
% -spec h3_control_check(string()) -> integer().
h3_control_check(Buf) ->
    ctl_check(Buf, nil, nil, -1).

%% Test hook: the control stream rules a client applies to a server's control stream bytes.
% -spec h3_control_check_client(string()) -> integer().
h3_control_check_client(Buf) ->
    ctl_check(Buf, nil, true, -1).

%% H3 error for a new peer unidirectional stream of type ty given the critical types already seen:
%% push streams and duplicate control/QPACK streams are H3_STREAM_CREATION_ERROR (259), else 0.
% -spec h3_uni_check(list(integer()), integer()) -> integer().
h3_uni_check(Claimed, Ty) ->
    case (Ty =:= 1) of
        true -> 259;
        false -> case (((Ty =:= 0) orelse (Ty =:= 2) orelse (Ty =:= 3)) andalso (not al_null(member(Ty, Claimed)))) of
            true -> 259;
            false -> 0
        end
    end.

%% True while the QUIC connection is still open (a closed or vanished connection ends reads quietly).
% local
% !caps: (!io !actors)
% -spec conn_open(acr_quic:quicconn()) -> boolean().
conn_open(C) ->
    St = acr_quic:quic_stats(C),
    ((not (St =:= nil orelse St =:= [])) andalso (acr_quic:quicstats_state(St) < 2)).

%% A critical stream ended: close with H3_CLOSED_CRITICAL_STREAM unless the connection is already closing.
% local
% !caps: (!io !actors)
% -spec critical_closed(acr_quic:quicconn()) -> atom().
critical_closed(C) ->
    case al_truthy(conn_open(C)) of
        true ->
            acr_quic:quic_close(C, 260, "critical stream closed"),
            error;
        false -> closed
    end.

%% Read and act on a peer control stream: SETTINGS first, GOAWAY reported to owner; violations close
%% the connection with the H3 error from control-next, and the stream ending closes it with 260.
% local
% !caps: (!io !actors)
% -spec control_loop(acr_quic:quicconn(), integer(), string(), boolean(), pid(), boolean(), integer()) -> atom().
control_loop(C, Sid, Buf, GotSettings, Owner, Client, Last) ->
    S = control_next(Buf, GotSettings, Client, Last),
    Code = h3ctlstep_code(S),
    case (Code >= 256) of
        true -> acr_quic:quic_close(C, Code, "control stream error"),
        error;
        false -> case (Code =:= 1) of
            true -> case (h3ctlstep_goaway(S) >= 0) of
                true -> (Owner ! {h3goawayseen, h3ctlstep_goaway(S)});
                false -> nil
            end,
            control_loop(
                C,
                Sid,
                al_sub(Buf, h3ctlstep_next(S), al_len(Buf)),
                case GotSettings of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        h3ctlstep_settings(S)
                end,
                Owner,
                Client,
                case (h3ctlstep_goaway(S) >= 0) of
                    true -> h3ctlstep_goaway(S);
                    false -> Last
                end
            );
            false -> R = acr_quic:quic_stream_recv(C, Sid, 30000),
            case (R =:= nil orelse R =:= []) of
                true -> critical_closed(C);
                false -> case al_truthy(al_cdr(R)) of
                    true -> critical_closed(C);
                    false -> control_loop(C, Sid, (Buf ++ al_car(R)), GotSettings, Owner, Client, Last)
                end
            end
        end
    end.

%% Discard the rest of an unknown unidirectional stream.
% local
% !caps: (!io !actors)
% -spec drain_loop(acr_quic:quicconn(), integer()) -> atom().
drain_loop(C, Sid) ->
    R = acr_quic:quic_stream_recv(C, Sid, 30000),
    case ((R =:= nil orelse R =:= []) orelse al_truthy(al_cdr(R))) of
        true -> done;
        false -> drain_loop(C, Sid)
    end.

%% Discard QPACK encoder/decoder instructions (the dynamic table is disabled); the stream ending is
%% H3_CLOSED_CRITICAL_STREAM.
% local
% !caps: (!io !actors)
% -spec critical_drain(acr_quic:quicconn(), integer()) -> atom().
critical_drain(C, Sid) ->
    R = acr_quic:quic_stream_recv(C, Sid, 30000),
    case ((R =:= nil orelse R =:= []) orelse al_truthy(al_cdr(R))) of
        true -> critical_closed(C);
        false -> critical_drain(C, Sid)
    end.

%% Ask the connection owner to register a critical stream type; returns the H3 error code (0 = ok,
%% -1 when the owner did not answer).
% local
% !caps: (!io !actors)
% -spec claim_type(pid(), integer()) -> integer().
claim_type(Owner, Ty) ->
    Tag = sys_time_ns(),
    (Owner ! {h3claim, self(), Tag, Ty}),
    receive
        {h3ok, Tg, V} when (Tg =:= Tag) -> V
    after 5000 ->
        -1
    end.

%% Peer unidirectional stream: dispatch on the stream type varint (at most 8 bytes; larger types
%% are unknown and drained); control and QPACK streams are registered with the owner first.
% local
% !caps: (!io !actors)
% -spec uni_stream(acr_quic:quicconn(), integer(), pid(), string(), boolean()) -> atom().
uni_stream(C, Sid, Owner, Buf, Client) ->
    Ty = acr_quic:quic_vlq_decode(Buf, 0),
    case ((Ty =:= nil orelse Ty =:= []) andalso (al_len(Buf) >= 8)) of
        true -> drain_loop(C, Sid);
        false -> case (Ty =:= nil orelse Ty =:= []) of
            true -> R = acr_quic:quic_stream_recv(C, Sid, 30000),
            case ((R =:= nil orelse R =:= []) orelse (al_truthy(al_cdr(R)) andalso (al_len(al_car(R)) =:= 0))) of
                true -> closed;
                false -> uni_stream(C, Sid, Owner, (Buf ++ al_car(R)), Client)
            end;
            false -> case (al_car(Ty) > 3) of
                true -> drain_loop(C, Sid);
                false -> Code = claim_type(Owner, al_car(Ty)),
                Rest = al_sub(Buf, al_cdr(Ty), al_len(Buf)),
                case (Code < 0) of
                    true -> closed;
                    false -> case (Code > 0) of
                        true -> acr_quic:quic_close(C, Code, "unidirectional stream not allowed"),
                        error;
                        false -> case (al_car(Ty) =:= 0) of
                            true -> control_loop(C, Sid, Rest, nil, Owner, Client, -1);
                            false -> critical_drain(C, Sid)
                        end
                    end
                end
            end
        end
    end.

%% Largest request (frames as received) one stream may buffer before it is refused (16 MiB).
% local
% -spec max_request_bytes() -> integer().
max_request_bytes() ->
    16777216.

%% Default request-body bytes one server connection may buffer across all of its unfinished request
%% streams (16 MiB, the acr_h2 per-connection cap; acr-h3-start-opts sets another); without it a single peer
%% could pin up to 100 streams x 16 MiB, since QUIC keeps granting credit while each stream's reader consumes.
% local
% -spec conn_body_budget() -> integer().
conn_body_budget() ->
    16777216.

%% Bytes each request stream buffers before charging the connection budget, and the reservation step
%% after that, so requests up to 64 KiB never message the connection actor.
% local
% -spec body_quantum() -> integer().
body_quantum() ->
    65536.

%% Ask the connection actor to reserve n more buffered request bytes for this stream; nil when the
%% connection budget is exhausted or the actor does not answer.
% local
% !caps: (!io !actors)
% -spec reserve(pid(), integer()) -> boolean().
reserve(Owner, N) ->
    Tag = sys_time_ns(),
    (Owner ! {h3charge, self(), Tag, N}),
    receive
        {h3ok, Tg, V} when (Tg =:= Tag) -> (V =:= 1)
    after 5000 ->
        nil
    end.

make_h3body(Wire, Held, Refused) -> #h3body{wire = Wire, held = Held, refused = Refused}.
h3body_p(X) -> is_record(X, h3body).
h3body_wire(#h3body{wire = Val}) -> Val.
h3body_with_wire(Rec, Val) -> Rec#h3body{wire = Val}.
h3body_held(#h3body{held = Val}) -> Val.
h3body_with_held(Rec, Val) -> Rec#h3body{held = Val}.
h3body_refused(#h3body{refused = Val}) -> Val.
h3body_with_refused(Rec, Val) -> Rec#h3body{refused = Val}.

%% Server read-to-fin: past the free first quantum, buffered bytes are reserved from the connection
%% budget one quantum at a time, and a refusal stops buffering at once.
% local
% !caps: (!io !actors)
% -spec read_request(acr_quic:quicconn(), integer(), pid(), list(string()), integer(), integer(), integer()) -> h3body().
read_request(C, Sid, Owner, Acc, Total, Held, Deadline) ->
    Left = al_wrap(al_div(al_wrap((Deadline - sys_time_ns())), 1000000)),
    case (Left =< 0) of
        true -> make_h3body(nil, Held, nil);
        false ->
            R = acr_quic:quic_stream_recv(
                C,
                Sid,
                case (Left < 5000) of
                    true -> Left;
                    false -> 5000
                end
            ),
            case (R =:= nil orelse R =:= []) of
                true -> make_h3body(nil, Held, nil);
                false ->
                    N = al_wrap((Total + al_len(al_car(R)))),
                    Need = al_wrap((N - al_wrap((body_quantum() + Held)))),
                    Grant = case (Need =< 0) of
                        true -> 0;
                        false -> al_wrap((body_quantum() * al_wrap(al_div(al_wrap((Need + al_wrap((body_quantum() - 1)))), body_quantum()))))
                    end,
                    case (N > max_request_bytes()) of
                        true -> make_h3body(nil, Held, nil);
                        false -> case ((Grant > 0) andalso (not al_truthy(reserve(Owner, Grant)))) of
                            true -> make_h3body(nil, Held, true);
                            false -> case al_truthy(al_cdr(R)) of
                                true -> make_h3body(bytes_concat(lists:reverse(al_cons(al_car(R), Acc))), al_wrap((Held + Grant)), nil);
                                false -> read_request(C, Sid, Owner, al_cons(al_car(R), Acc), N, al_wrap((Held + Grant)), Deadline)
                            end
                        end
                    end
            end
    end.

%% Discard the rest of a refused request stream until FIN, reset or the deadline: without
%% STOP_SENDING the peer keeps sending, and only reading returns that flow-control credit.
% local
% !caps: (!io !actors)
% -spec drain_until(acr_quic:quicconn(), integer(), integer()) -> atom().
drain_until(C, Sid, Deadline) ->
    Left = al_wrap(al_div(al_wrap((Deadline - sys_time_ns())), 1000000)),
    case (Left =< 0) of
        true -> drained;
        false ->
            R = acr_quic:quic_stream_recv(
                C,
                Sid,
                case (Left < 5000) of
                    true -> Left;
                    false -> 5000
                end
            ),
            case ((R =:= nil orelse R =:= []) orelse al_truthy(al_cdr(R))) of
                true -> drained;
                false -> drain_until(C, Sid, Deadline)
            end
    end.

%% Request stream actor: read within the connection budget, release the reservation, run the
%% handler and write the response with FIN. A frame that may not appear on a request stream closes the
%% connection with its H3 error code; a malformed or oversized request resets the stream with
%% H3_MESSAGE_ERROR and a budget refusal with H3_EXCESSIVE_LOAD, then the rest is drained.
%% The !e parameter publishes the handler's capabilities, so calling it needs no dynamic dispatch.
% local
% !caps: (!io !actors !e)
% -spec request_actor(acr_quic:quicconn(), integer(), pid(), fun((h3request()) -> h3response())) -> atom().
request_actor(C, Sid, Owner, Handler) ->
    Deadline = al_wrap((sys_time_ns() + 30000000000)),
    Rd = read_request(C, Sid, Owner, nil, 0, 0, Deadline),
    _Rel = case (h3body_held(Rd) > 0) of
        true -> (Owner ! {h3charge, self(), 0, al_wrap((0 - h3body_held(Rd)))});
        false -> nil
    end,
    Wire = h3body_wire(Rd),
    Code = case (Wire =:= nil orelse Wire =:= []) of
        true -> 0;
        false -> request_frame_code(Wire, 0, nil)
    end,
    Req = case ((Wire =:= nil orelse Wire =:= []) orelse (Code > 0)) of
        true -> nil;
        false -> h3_parse_request(Wire)
    end,
    case (Code > 0) of
        true -> acr_quic:quic_close(C, Code, "frame not allowed on request stream"),
        error;
        false -> case (Req =:= nil orelse Req =:= []) of
            true -> acr_quic:quic_stream_reset(
                C,
                Sid,
                case al_truthy(h3body_refused(Rd)) of
                    true -> 263;
                    false -> 270
                end
            ),
            case (Wire =:= nil orelse Wire =:= []) of
                true -> drain_until(C, Sid, Deadline);
                false -> malformed
            end;
            false -> Resp = Handler(Req),
            acr_quic:quic_stream_send(C, Sid, response_wire(Resp, (h3request_method(Req) =:= "HEAD")), true),
            served
        end
    end.

make_h3budget(Cap, Held, Charged) -> #h3budget{cap = Cap, held = Held, charged = Charged}.
h3budget_p(X) -> is_record(X, h3budget).
h3budget_cap(#h3budget{cap = Val}) -> Val.
h3budget_with_cap(Rec, Val) -> Rec#h3budget{cap = Val}.
h3budget_held(#h3budget{held = Val}) -> Val.
h3budget_with_held(Rec, Val) -> Rec#h3budget{held = Val}.
h3budget_charged(#h3budget{charged = Val}) -> Val.
h3budget_with_charged(Rec, Val) -> Rec#h3budget{charged = Val}.

%% Apply one H3Charge of n bytes from requester r (n <= 0 releases at most what r holds): returns
%% (reply . budget), reply 1 when granted and 0 when the cap would be exceeded.
% local
% -spec budget_step(h3budget(), pid(), integer()) -> {integer(), h3budget()}.
budget_step(B, R, N) ->
    Charged = h3budget_charged(B),
    Held = h3budget_held(B),
    Have = al_map_get_or(Charged, R, 0),
    D = case (N > 0) of
        true -> case (al_wrap((Held + N)) =< h3budget_cap(B)) of
            true -> N;
            false -> 0
        end;
        false -> case (Have < al_wrap((0 - N))) of
            true -> al_wrap((0 - Have));
            false -> N
        end
    end,
    Left = al_wrap((Have + D)),
    al_cons(case ((N =< 0) orelse (D > 0)) of
    true -> 1;
    false -> 0
end, make_h3budget(
    h3budget_cap(B),
    al_wrap((Held + D)),
    case (Left > 0) of
        true -> al_put(Charged, R, Left);
        false -> case maps:is_key(R, Charged) of
            true -> maps:remove(R, Charged);
            false -> Charged
        end
    end
)).

%% Release whatever an exited request actor p still held.
% local
% -spec budget_drop(h3budget(), pid()) -> h3budget().
budget_drop(B, P) ->
    Charged = h3budget_charged(B),
    case maps:is_key(P, Charged) of
        true ->
            make_h3budget(
                h3budget_cap(B),
                al_wrap((h3budget_held(B) - maps:get(P, Charged, nil))),
                maps:remove(P, Charged)
            );
        false -> B
    end.

%% Remove one entry from a request tracking map if present.
% local
% -spec untrack(#{pid() => integer()}, pid()) -> #{pid() => integer()}.
untrack(Active, P) ->
    case maps:is_key(P, Active) of
        true -> maps:remove(P, Active);
        false -> Active
    end.

%% Wait for in-flight requests to finish (bounded), then close with H3_NO_ERROR. Budget requests keep
%% being answered so uploads already in flight can complete during the drain.
% local
% !caps: (!io !actors)
% -spec conn_drain(acr_quic:quicconn(), #{pid() => integer()}, integer(), h3budget()) -> boolean().
conn_drain(C, Active, Deadline, Bud) ->
    case ((al_len(maps:keys(Active)) =:= 0) orelse (sys_time_ns() >= Deadline)) of
        true -> acr_quic:quic_close(C, 256, "server shutdown");
        false ->
            receive
                [down, P, _] -> conn_drain(C, untrack(Active, P), Deadline, budget_drop(Bud, P));
                {h3charge, Reply, Rtag, N} -> R = budget_step(Bud, Reply, N),
                case (N > 0) of
                    true -> (Reply ! {h3ok, Rtag, al_car(R)});
                    false -> nil
                end,
                conn_drain(C, Active, Deadline, al_cdr(R))
            after 50 ->
                conn_drain(C, Active, Deadline, Bud)
            end
    end.

%% Per-connection server actor: control stream, request dispatch, critical unidirectional stream
%% registration (claimed types), the request-body budget and graceful GOAWAY shutdown.
% local
% !caps: (!io !actors !e)
% -spec server_conn(acr_quic:quicconn(), fun((h3request()) -> h3response()), integer(), integer(), #{pid() => integer()}, integer(), list(integer()), h3budget()) -> atom().
server_conn(C, Handler, CtlSid, Tag, Active, MaxBidi, Claimed, Bud) ->
    receive
        _ ->
            case (tg =:= Tag) of
                true -> case (sid >= 0) of
                true -> Me = self(),
                P = case ((sid band 2) =:= 2) of
                    true -> spawn(fun() -> al_apply(fun() -> uni_stream(C, sid, Me, "", nil) end, nil) end);
                    false -> spawn(fun() -> al_apply(fun() -> request_actor(C, sid, Me, Handler) end, nil) end)
                end,
                Ntag = sys_time_ns(),
                erlang:monitor(process, P),
                acr_quic:quic_accept_stream_async(C, Ntag, 1000),
                server_conn(
                    C,
                    Handler,
                    CtlSid,
                    Ntag,
                    case ((sid band 2) =:= 2) of
                        true -> Active;
                        false -> al_put(Active, P, sid)
                    end,
                    case ((sid band 2) =:= 2) of
                        true -> MaxBidi;
                        false ->
                            case (sid > MaxBidi) of
                                true -> sid;
                                false -> MaxBidi
                            end
                    end,
                    Claimed,
                    Bud
                );
                false -> case (not al_truthy(conn_open(C))) of
                    true -> closed;
                    false ->
                        Ntag_1 = sys_time_ns(),
                        acr_quic:quic_accept_stream_async(C, Ntag_1, 1000),
                        server_conn(C, Handler, CtlSid, Ntag_1, Active, MaxBidi, Claimed, Bud)
                end
            end;
                false -> error(invalid_message)
            end;
        {h3claim, Reply, Rtag, Ty} -> Code = h3_uni_check(Claimed, Ty),
        (Reply ! {h3ok, Rtag, Code}),
        server_conn(
            C,
            Handler,
            CtlSid,
            Tag,
            Active,
            MaxBidi,
            case (Code =:= 0) of
                true -> al_cons(Ty, Claimed);
                false -> Claimed
            end,
            Bud
        );
        {h3charge, Reply_1, Rtag_1, N} -> R = budget_step(Bud, Reply_1, N),
        case (N > 0) of
            true -> (Reply_1 ! {h3ok, Rtag_1, al_car(R)});
            false -> nil
        end,
        server_conn(C, Handler, CtlSid, Tag, Active, MaxBidi, Claimed, al_cdr(R));
        [down, P_1, Reason] -> case (maps:is_key(P_1, Active) andalso (not (Reason =:= normal))) of
            true -> acr_quic:quic_stream_reset(C, maps:get(P_1, Active, nil), 258);
            false -> nil
        end,
        server_conn(C, Handler, CtlSid, Tag, untrack(Active, P_1), MaxBidi, Claimed, budget_drop(Bud, P_1));
        {h3stop, Reply_2, Rtag_2} -> Goaway = case (MaxBidi < 0) of
            true -> 0;
            false -> al_wrap((MaxBidi + 4))
        end,
        acr_quic:quic_stream_send(C, CtlSid, h3_encode_frame({h3goaway, Goaway}), nil),
        conn_drain(C, Active, al_wrap((sys_time_ns() + 5000000000)), Bud),
        (Reply_2 ! {h3ok, Rtag_2, Goaway}),
        stopped;
        {h3goawayseen, _} -> server_conn(C, Handler, CtlSid, Tag, Active, MaxBidi, Claimed, Bud)
    after 60000 ->
        server_conn(C, Handler, CtlSid, Tag, Active, MaxBidi, Claimed, Bud)
    end.

%% Per-connection actor entry: open the control stream, then serve with a request-body budget of cap bytes.
% local
% !caps: (!io !actors !e)
% -spec server_conn_start(acr_quic:quicconn(), fun((h3request()) -> h3response()), integer()) -> atom().
server_conn_start(C, Handler, Cap) ->
    Ctl = acr_quic:quic_open_stream(C, nil),
    Tag = sys_time_ns(),
    case (Ctl < 0) of
        true ->
            acr_quic:quic_close(C, 259, "cannot open control stream"),
            error;
        false ->
            acr_quic:quic_stream_send(C, Ctl, control_preface(), nil),
            acr_quic:quic_accept_stream_async(C, Tag, 1000),
            server_conn(C, Handler, Ctl, Tag, #{}, -1, nil, make_h3budget(Cap, 0, #{}))
    end.

%% Ask every connection actor to shut down gracefully, all at once.
% local
% !caps: !actors
% -spec send_stops(list(pid()), integer()) -> boolean().
send_stops(Ps, Tag) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false ->
            (al_car(Ps) ! {h3stop, self(), Tag}),
            send_stops(al_cdr(Ps), Tag)
    end.

%% Wait (bounded by deadline) until every connection actor acknowledged or exited.
% local
% !caps: (!io !actors)
% -spec await_stops(list(pid()), integer(), integer()) -> boolean().
await_stops(Ps, Tag, Deadline) ->
    Left = al_wrap(al_div(al_wrap((Deadline - sys_time_ns())), 1000000)),
    case ((Ps =:= nil orelse Ps =:= []) orelse (Left =< 0)) of
        true -> (Ps =:= nil orelse Ps =:= []);
        false ->
            receive
                [down, P, _] -> await_stops(remove_pid(Ps, P, nil), Tag, Deadline);
                {h3ok, Tg, _} when (Tg =:= Tag) -> await_stops(Ps, Tag, Deadline)
            after Left ->
                nil
            end
    end.

%% Remove a pid from a list.
% local
% -spec remove_pid(list(pid()), pid(), list(pid())) -> list(pid()).
remove_pid(Ps, P, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Ps) =:= P) of
            true -> remove_pid(al_cdr(Ps), P, Acc);
            false -> remove_pid(al_cdr(Ps), P, al_cons(al_car(Ps), Acc))
        end
    end.

%% Acceptor actor: accept QUIC connections and spawn a server actor (request-body budget cap) for each
%% until stopped.
% local
% !caps: (!io !actors !e)
% -spec acceptor(acr_quic:quiclistener(), fun((h3request()) -> h3response()), integer(), list(pid()), integer()) -> atom().
acceptor(L, Handler, Tag, Conns, Cap) ->
    receive
        _ ->
            case (tg =:= Tag) of
                true -> Ntag = sys_time_ns(),
            acr_quic:quic_accept_async(L, Ntag, 1000),
            case is_pid(p) of
                true ->
                    Qc = acr_quic:make_quicconn(p, nil),
                    Cp = spawn(fun() -> al_apply(fun() -> server_conn_start(Qc, Handler, Cap) end, nil) end),
                    erlang:monitor(process, Cp),
                    acceptor(L, Handler, Ntag, al_cons(Cp, Conns), Cap);
                false -> acceptor(L, Handler, Ntag, Conns, Cap)
            end;
                false -> error(invalid_message)
            end;
        [down, P, _] -> acceptor(L, Handler, Tag, remove_pid(Conns, P, nil), Cap);
        {h3stop, Reply, Rtag} -> begin
            Tag2 = sys_time_ns(),
            send_stops(Conns, Tag2),
            await_stops(Conns, Tag2, al_wrap((sys_time_ns() + 20000000000)))
        end,
        acr_quic:quic_listener_close(L),
        (Reply ! {h3ok, Rtag, al_len(Conns)}),
        stopped
    after 60000 ->
        acceptor(L, Handler, Tag, Conns, Cap)
    end.

%% Start an HTTP/3 server on 127.0.0.1-or-any host:port with an Ed25519 identity config, holding at most
%% max-buffered bytes of unfinished request bodies per connection (a request past it is refused with
%% H3_EXCESSIVE_LOAD, so it also bounds the largest request body).
% !caps: (!io !actors !fs-ro !e)
% -spec acr_h3_start_opts(string(), integer(), acr_quic:quicconfig(), fun((h3request()) -> h3response()), integer()) -> h3server() | nil.
acr_h3_start_opts(Host, Port, Cfg, Handler, MaxBuffered) ->
    L = acr_quic:quic_listen(Host, Port, Cfg),
    Cap = case (MaxBuffered < 0) of
        true -> 0;
        false -> MaxBuffered
    end,
    case (L =:= nil orelse L =:= []) of
        true -> nil;
        false ->
            P = spawn(fun() -> al_apply(fun() -> Tag = sys_time_ns(),
    acr_quic:quic_accept_async(L, Tag, 1000),
    acceptor(L, Handler, Tag, nil, Cap) end, nil) end),
            make_h3server(L, P, acr_quic:quic_listener_port(L))
    end.

%% Start an HTTP/3 server with the default 16 MiB per-connection request-body budget.
% !caps: (!io !actors !fs-ro !e)
% -spec acr_h3_start(string(), integer(), acr_quic:quicconfig(), fun((h3request()) -> h3response())) -> h3server() | nil.
acr_h3_start(Host, Port, Cfg, Handler) ->
    acr_h3_start_opts(Host, Port, Cfg, Handler, conn_body_budget()).

%% Bound UDP port of a server.
% -spec acr_h3_port(h3server()) -> integer().
acr_h3_port(S) ->
    h3server_port(S).

%% Gracefully stop: GOAWAY on every connection, drain in-flight requests, CONNECTION_CLOSE
%% with H3_NO_ERROR, then close the listener. Returns t once stopped.
% !caps: (!io !actors)
% -spec acr_h3_stop(h3server()) -> boolean().
acr_h3_stop(S) ->
    Tag = sys_time_ns(),
    (h3server_pid(S) ! {h3stop, self(), Tag}),
    receive
        {h3ok, Tg, _} when (Tg =:= Tag) -> true
    after 30000 ->
        nil
    end.

%% Client helper actor: read server unidirectional streams (a server-initiated bidirectional stream is
%% H3_STREAM_CREATION_ERROR, RFC 9114 Section 6.1), register critical stream types and remember the
%% GOAWAY id (-1 = none, validated by control-next); once the QUIC connection is gone (negative accept reply, :DOWN
%% of the monitored QUIC actor, or a failed liveness check on the idle timeout) it stops polling.
% local
% !caps: (!io !actors)
% -spec client_ctl(acr_quic:quicconn(), integer(), integer(), list(integer())) -> atom().
client_ctl(C, Tag, Goaway, Claimed) ->
    receive
        [down, P, _] ->
            case (P =:= acr_quic:quicconn_pid(C)) of
                true -> client_ctl_closed(Goaway);
                false -> error(invalid_message)
            end;
        _ ->
            case (tg =:= Tag) of
                true -> case ((sid < 0) andalso (not al_truthy(conn_open(C)))) of
                true -> client_ctl_closed(Goaway);
                false -> case ((sid >= 0) andalso ((sid band 2) =:= 0)) of
                    true -> acr_quic:quic_close(C, 259, "server-initiated bidirectional stream"),
                    client_ctl_closed(Goaway);
                    false -> Ntag = sys_time_ns(),
                    Me = self(),
                    case (sid >= 0) of
                        true -> spawn(fun() -> al_apply(fun() -> uni_stream(C, sid, Me, "", true) end, nil) end);
                        false -> nil
                    end,
                    acr_quic:quic_accept_stream_async(C, Ntag, 1000),
                    client_ctl(C, Ntag, Goaway, Claimed)
                end
            end;
                false -> error(invalid_message)
            end;
        {h3claim, Reply, Rtag, Ty} -> Code = h3_uni_check(Claimed, Ty),
        (Reply ! {h3ok, Rtag, Code}),
        client_ctl(
            C,
            Tag,
            Goaway,
            case (Code =:= 0) of
                true -> al_cons(Ty, Claimed);
                false -> Claimed
            end
        );
        {h3goawayseen, Id} -> case ((Goaway >= 0) andalso (Id > Goaway)) of
            true ->
                acr_quic:quic_close(C, 264, "GOAWAY id increased"),
                client_ctl(C, Tag, Goaway, Claimed);
            false -> client_ctl(C, Tag, Id, Claimed)
        end;
        {h3query, Reply_1, Rtag_1} -> (Reply_1 ! {h3ok, Rtag_1, Goaway}),
        client_ctl(C, Tag, Goaway, Claimed);
        {h3polling, Reply_2, Rtag_2} -> (Reply_2 ! {h3ok, Rtag_2, 1}),
        client_ctl(C, Tag, Goaway, Claimed);
        {h3stop, Reply_3, Rtag_3} -> (Reply_3 ! {h3ok, Rtag_3, Goaway}),
        stopped
    after 60000 ->
        case al_truthy(conn_open(C)) of
            true -> client_ctl(C, Tag, Goaway, Claimed);
            false -> client_ctl_closed(Goaway)
        end
    end.

%% Client helper after the QUIC connection closed: answer queries without polling the connection and
%% exit on H3Stop or after 60 s without messages.
% local
% !caps: !actors
% -spec client_ctl_closed(integer()) -> atom().
client_ctl_closed(Goaway) ->
    receive
        {h3goawayseen, Id} -> client_ctl_closed(
            case (Goaway < 0) of
                true -> Id;
                false -> Goaway
            end
        );
        {h3claim, Reply, Rtag, _} -> (Reply ! {h3ok, Rtag, 0}),
        client_ctl_closed(Goaway);
        {h3query, Reply_1, Rtag_1} -> (Reply_1 ! {h3ok, Rtag_1, Goaway}),
        client_ctl_closed(Goaway);
        {h3polling, Reply_2, Rtag_2} -> (Reply_2 ! {h3ok, Rtag_2, 0}),
        client_ctl_closed(Goaway);
        {h3stop, Reply_3, Rtag_3} -> (Reply_3 ! {h3ok, Rtag_3, Goaway}),
        closed
    after 60000 ->
        closed
    end.

%% Connect to an HTTP/3 server: QUIC handshake (ALPN from cfg), control stream with SETTINGS.
% !caps: (!io !actors !fs-ro)
% -spec acr_h3_connect(string(), integer(), acr_quic:quicconfig(), integer()) -> h3client() | nil.
acr_h3_connect(Host, Port, Cfg, Tmo) ->
    C = acr_quic:quic_connect(Host, Port, Cfg, Tmo),
    case (C =:= nil orelse C =:= []) of
        true -> nil;
        false ->
            Ctl = acr_quic:quic_open_stream(C, nil),
            case ((Ctl < 0) orelse (not al_truthy(acr_quic:quic_stream_send(C, Ctl, control_preface(), nil)))) of
                true ->
                    acr_quic:quic_close(C, 258, "control stream"),
                    nil;
                false ->
                    P = spawn(fun() -> al_apply(fun() -> Tag = sys_time_ns(),
    erlang:monitor(process, acr_quic:quicconn_pid(C)),
    acr_quic:quic_accept_stream_async(C, Tag, 1000),
    client_ctl(C, Tag, -1, nil) end, nil) end),
                    make_h3client(C, Ctl, P, Host)
            end
    end.

%% GOAWAY stream id received from the server, or -1 when none arrived yet.
% !caps: (!io !actors)
% -spec acr_h3_goaway(h3client()) -> integer().
acr_h3_goaway(Cl) ->
    Tag = sys_time_ns(),
    (h3client_ctl(Cl) ! {h3query, self(), Tag}),
    receive
        {h3ok, Tg, V} when (Tg =:= Tag) -> V
    after 5000 ->
        -1
    end.

%% Diagnostic hook: 1 while the client helper still polls the QUIC connection for peer streams, 0
%% once it noticed the connection is gone, -1 when the helper does not answer.
% !caps: (!io !actors)
% -spec acr_h3_client_polling(h3client()) -> integer().
acr_h3_client_polling(Cl) ->
    Tag = sys_time_ns(),
    (h3client_ctl(Cl) ! {h3polling, self(), Tag}),
    receive
        {h3ok, Tg, V} when (Tg =:= Tag) -> V
    after 5000 ->
        -1
    end.

%% Send one request on a new bidirectional stream and wait up to tmo ms for the full response.
%% Returns nil after GOAWAY, on stream errors, malformed responses or timeout; a frame that may not
%% appear on a request stream also closes the connection with its H3 error code.
% !caps: (!io !actors)
% -spec acr_h3_request(h3client(), string(), string(), list({string(), string()}), string(), integer()) -> h3response() | nil.
acr_h3_request(Cl, Method, Path, Headers, Body, Tmo) ->
    case (acr_h3_goaway(Cl) >= 0) of
        true -> nil;
        false ->
            C = h3client_conn(Cl),
            Sid = acr_quic:quic_open_stream(C, true),
            Fields = append(
                [
                    al_cons(":method", Method),
                    al_cons(":scheme", "https"),
                    al_cons(":authority", h3client_host(Cl)),
                    al_cons(":path", Path)
                ],
                user_headers(lower_headers(Headers, nil), nil),
                case (al_len(Body) > 0) of
                    true -> [al_cons("content-length", al_str(al_len(Body)))];
                    false -> nil
                end
            ),
            Wire = h3_encode_frames(al_cons({h3headers, qpack_encode_field_section(Fields)}, data_frames(Body, 0, nil))),
            case ((Sid < 0) orelse (not al_truthy(acr_quic:quic_stream_send(C, Sid, Wire, true)))) of
                true -> nil;
                false ->
                    Resp = read_to_fin(C, Sid, nil, 0, 67108864, al_wrap((sys_time_ns() + al_wrap((Tmo * 1000000))))),
                    Code = case (Resp =:= nil orelse Resp =:= []) of
                        true -> 0;
                        false -> request_frame_code(Resp, 0, true)
                    end,
                    case (Resp =:= nil orelse Resp =:= []) of
                        true -> nil;
                        false -> case (Code > 0) of
                            true -> acr_quic:quic_close(C, Code, "frame not allowed on request stream"),
                            nil;
                            false -> h3_parse_response(Resp, (Method =:= "HEAD"))
                        end
                    end
            end
    end.

%% Close the client: GOAWAY on the control stream, then CONNECTION_CLOSE with H3_NO_ERROR.
% !caps: (!io !actors)
% -spec acr_h3_close(h3client()) -> boolean().
acr_h3_close(Cl) ->
    C = h3client_conn(Cl),
    Tag = sys_time_ns(),
    acr_quic:quic_stream_send(C, h3client_ctl_sid(Cl), h3_encode_frame({h3goaway, 0}), nil),
    (h3client_ctl(Cl) ! {h3stop, self(), Tag}),
    receive
        {h3ok, Tg, _} when (Tg =:= Tag) -> true
    after 2000 ->
        nil
    end,
    acr_quic:quic_close(C, 256, "client done").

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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

