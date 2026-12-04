% [Alien pure view (erlang) | 91 fns, 0 structs | 30 effectful]
% effects: spawn=3
-module(acr_http).
-export([acr_http_response/3, acr_http_json/2, acr_http_text/2, acr_http_stream_start/3, acr_http_stream_chunk/2, acr_http_stream_end/1, acr_http_router/1, acr_http_start/3, acr_http_listen/2, acr_http_serve/2, acr_http_port/1, acr_http_stop/1, acr_http_request/7, acr_http_get/3, acr_http_post/5]).
-export_type([rdres/0, reqline/0, statusline/0, hdrstate/0]).

%% Reader result #(tag value rest): tag is 'ok or an error tag, value the bytes read (or the error
%% detail), and rest the bytes already buffered past them.
-type rdres() :: {atom(), string(), string()}.

%% Parsed request line #(tag method path query version); an 'err result carries its detail as method.
-type reqline() :: {atom(), string(), string(), string(), string()}.

%% Parsed status line #(tag version status reason); an 'err result carries its detail as version.
-type statusline() :: {atom(), string(), integer(), string()}.

%% Header serialization state #(reversed-chunks has-content-length has-connection has-te has-host).
-type hdrstate() :: {list(string()), boolean(), boolean(), boolean(), boolean()}.

% module acr_http

%% Request, response, stream and server records are heterogeneous maps keyed by symbols. Under
%% --strict-types their value type is a type parameter: a record is built as a mixed literal, then
%% widened here at zero cost (the constant-false join only steers the type checker).
% local
% -spec hrec(#{atom() => U}) -> #{atom() => V}.
hrec(M) ->
    E = case (0 =:= 1) of
        true -> hrec;
        false -> M
    end,
    E.

%% Returns t if ASCII byte b is HTTP optional whitespace (SP, HTAB, CR, LF).
% local
% -spec ows_byte_p(integer()) -> boolean().
ows_byte_p(B) ->
    ((B =:= 32) orelse (B =:= 9) orelse (B =:= 13) orelse (B =:= 10)).

%% Scans forward from i to find the first uppercase ASCII letter 'A'..'Z', or returns n.
% local
% -spec find_upper_loop(string(), integer(), integer()) -> integer().
find_upper_loop(S, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case al_truthy(begin
            B = al_at(S, I),
            ((B >= 65) andalso (B =< 90))
        end) of
            true -> I;
            false -> find_upper_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Builds lowercased byte chunks for s[i..n), copying unchanged runs as slices.
% local
% -spec lower_chunks_loop(string(), integer(), integer(), list(string())) -> string().
lower_chunks_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            U = find_upper_loop(S, I, N),
            case (U >= N) of
                true ->
                    bytes_concat(
                        lists:reverse(case (N > I) of
                            true -> al_cons(al_sub(S, I, N), Acc);
                            false -> Acc
                        end)
                    );
                false ->
                    Acc1 = case (U > I) of
                        true -> al_cons(al_sub(S, I, U), Acc);
                        false -> Acc
                    end,
                    Lb = bytes_byte(al_wrap((al_at(S, U) + 32))),
                    lower_chunks_loop(S, al_wrap((U + 1)), N, al_cons(Lb, Acc1))
            end
    end.

%% Converts ASCII uppercase letters in s to lowercase, returning s zero-copy if already lowercase.
% local
% -spec ascii_lower(string()) -> string().
ascii_lower(S) ->
    N = al_len(S),
    U = find_upper_loop(S, 0, N),
    case (U >= N) of
        true -> S;
        false -> lower_chunks_loop(S, 0, N, nil)
    end.

%% Advances index i past leading HTTP optional whitespace.
% local
% -spec trim_left_idx(string(), integer(), integer()) -> integer().
trim_left_idx(S, I, N) ->
    case ((I >= N) orelse (not al_truthy(ows_byte_p(al_at(S, I))))) of
        true -> I;
        false -> trim_left_idx(S, al_wrap((I + 1)), N)
    end.

%% Retreats index hi past trailing HTTP optional whitespace.
% local
% -spec trim_right_idx(string(), integer(), integer()) -> integer().
trim_right_idx(S, Lo, Hi) ->
    case ((Hi =< Lo) orelse (not al_truthy(ows_byte_p(al_at(S, al_wrap((Hi - 1))))))) of
        true -> Hi;
        false -> trim_right_idx(S, Lo, al_wrap((Hi - 1)))
    end.

%% Trims leading and trailing HTTP optional whitespace from s.
% local
% -spec trim_ows(string()) -> string().
trim_ows(S) ->
    N = al_len(S),
    Lo = trim_left_idx(S, 0, N),
    Hi = trim_right_idx(S, Lo, N),
    case ((Lo =:= 0) andalso (Hi =:= N)) of
        true -> S;
        false -> al_sub(S, Lo, Hi)
    end.

%% Parses non-empty ASCII decimal digits into a non-negative i64, or returns -1 on error.
%% Rejects any value above the 61-bit fixnum maximum 1152921504606846975 instead of wrapping.
% local
% -spec parse_uint_loop(string(), integer(), integer(), integer()) -> integer().
parse_uint_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            B = al_at(S, I),
            case ((B < 48) orelse (B > 57)) of
                true -> -1;
                false ->
                    D = al_wrap((B - 48)),
                    case ((Acc > 115292150460684697) orelse ((Acc =:= 115292150460684697) andalso (D > 5))) of
                        true -> -1;
                        false -> parse_uint_loop(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc * 10)) + D)))
                    end
            end
    end.

%% Parses a trimmed non-negative decimal integer string, returning -1 on invalid input.
% local
% -spec parse_nonneg_int(string()) -> integer().
parse_nonneg_int(Raw) ->
    S = trim_ows(Raw),
    N = al_len(S),
    case (N =:= 0) of
        true -> -1;
        false -> parse_uint_loop(S, 0, N, 0)
    end.

%% Converts an ASCII hex digit byte to 0..15, or returns -1 if not a hex digit.
% local
% -spec hex_digit_val(integer()) -> integer().
hex_digit_val(B) ->
    case ((B >= 48) andalso (B =< 57)) of
        true -> al_wrap((B - 48));
        false -> case ((B >= 97) andalso (B =< 102)) of
            true -> al_wrap((B - 87));
            false -> case ((B >= 65) andalso (B =< 70)) of
                true -> al_wrap((B - 55));
                false -> -1
            end
        end
    end.

%% Returns t if byte b is a control byte other than HTAB (never valid in field values or chunk extensions).
% local
% -spec ctl_byte_p(integer()) -> boolean().
ctl_byte_p(B) ->
    (((B < 32) andalso (not (B =:= 9))) orelse (B =:= 127)).

%% Fast-path four visible ASCII bytes at once; anything else goes through the exact CTL check.
%% With all input high bits clear, neither subtracting 0x20 after setting the high bits nor
%% adding 1 can carry between byte lanes. The two tests require each lane to be in [32, 126].
% local
% -spec visible_ascii_word_p(integer()) -> boolean().
visible_ascii_word_p(W) ->
    High = 2155905152,
    (((W band High) =:= 0) andalso
        ((al_wrap(((W bor High) - 538976288)) band High) =:= High) andalso
        ((al_wrap((W + 16843009)) band High) =:= 0)).

%% Returns t if s[i..n) holds no control bytes other than HTAB (obs-text remains valid).
% local
% -spec no_ctl_loop(string(), integer(), integer()) -> boolean().
no_ctl_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case ((al_wrap((I + 4)) =< N) andalso al_truthy(visible_ascii_word_p(bytes_u32_at(S, I)))) of
            true -> no_ctl_loop(S, al_wrap((I + 4)), N);
            false -> case al_truthy(ctl_byte_p(al_at(S, I))) of
                true -> nil;
                false -> no_ctl_loop(S, al_wrap((I + 1)), N)
            end
        end
    end.

%% Validates the text after chunk-size digits: end of line, or optional SP/HTAB then a ';' extension.
%% Trailing whitespace without an extension and any junk byte are rejected (RFC 9112 7.1).
% local
% -spec chunk_ext_ok_p(string(), integer(), integer(), boolean()) -> boolean().
chunk_ext_ok_p(S, I, N, SawWs) ->
    case (I >= N) of
        true -> (not al_truthy(SawWs));
        false ->
            B = al_at(S, I),
            case ((B =:= 32) orelse (B =:= 9)) of
                true -> chunk_ext_ok_p(S, al_wrap((I + 1)), N, true);
                false -> case (B =:= 59) of
                    true -> no_ctl_loop(S, al_wrap((I + 1)), N);
                    false -> nil
                end
            end
    end.

%% Parses leading ASCII hex digits of a chunk-size line, returning -1 on invalid framing or a size
%% above 2^60-1 so a lenient front end and this parser can never disagree on chunk boundaries.
% local
% -spec parse_hex_loop(string(), integer(), integer(), integer(), integer()) -> integer().
parse_hex_loop(S, I, N, Acc, Digits) ->
    case (I >= N) of
        true ->
            case (Digits > 0) of
                true -> Acc;
                false -> -1
            end;
        false ->
            V = hex_digit_val(al_at(S, I)),
            case (V >= 0) of
                true -> case (Acc > 72057594037927935) of
                    true -> -1;
                    false -> parse_hex_loop(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc * 16)) + V)), al_wrap((Digits + 1)))
                end;
                false -> case ((Digits > 0) andalso al_truthy(chunk_ext_ok_p(S, I, N, nil))) of
                    true -> Acc;
                    false -> -1
                end
            end
    end.

%% Parses an HTTP/1.1 chunk-size line strictly (1*HEXDIG with an optional ';ext'), returning -1 on error.
% local
% -spec parse_hex_int(string()) -> integer().
parse_hex_int(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> -1;
        false -> parse_hex_loop(S, 0, N, 0, 0)
    end.

%% Encodes a single 0..15 nibble into its lowercase ASCII hex byte string.
% local
% -spec nibble_to_hex(integer()) -> string().
nibble_to_hex(D) ->
    bytes_byte(
        case (D < 10) of
            true -> al_wrap((48 + D));
            false -> al_wrap((87 + D))
        end
    ).

%% Builds reversed lowercase hex digit chunks for positive integer n.
% local
% -spec int_to_hex_loop(integer(), list(string())) -> string().
int_to_hex_loop(N, Acc) ->
    case (N =:= 0) of
        true -> bytes_concat(Acc);
        false -> int_to_hex_loop(al_div(N, 16), al_cons(nibble_to_hex(al_mod(N, 16)), Acc))
    end.

%% Formats a non-negative integer as a lowercase hexadecimal string.
% local
% -spec int_to_hex(integer()) -> string().
int_to_hex(N) ->
    case (N =< 0) of
        true -> "0";
        false -> int_to_hex_loop(N, nil)
    end.

%% Returns t if lowercase needle appears inside haystack (case-insensitive).
% local
% -spec str_contains_ci(string(), string()) -> boolean().
str_contains_ci(Haystack, NeedleLower) ->
    (string_find(ascii_lower(Haystack), NeedleLower, 0) >= 0).

%% Returns t if string s begins with prefix.
% local
% -spec starts_with_p(string(), string()) -> boolean().
starts_with_p(S, Prefix) ->
    Ns = al_len(S),
    Np = al_len(Prefix),
    case (Np =< Ns) of true -> string_eq_at(S, 0, Prefix); false -> nil end.

%% Returns the standard HTTP/1.1 reason phrase for status code.
% local
% -spec status_reason(integer()) -> string().
status_reason(Code) ->
    case Code of
        200 -> "OK";
        201 -> "Created";
        202 -> "Accepted";
        204 -> "No Content";
        301 -> "Moved Permanently";
        302 -> "Found";
        304 -> "Not Modified";
        307 -> "Temporary Redirect";
        308 -> "Permanent Redirect";
        400 -> "Bad Request";
        401 -> "Unauthorized";
        403 -> "Forbidden";
        404 -> "Not Found";
        405 -> "Method Not Allowed";
        408 -> "Request Timeout";
        409 -> "Conflict";
        413 -> "Content Too Large";
        422 -> "Unprocessable Content";
        429 -> "Too Many Requests";
        431 -> "Request Header Fields Too Large";
        500 -> "Internal Server Error";
        501 -> "Not Implemented";
        502 -> "Bad Gateway";
        503 -> "Service Unavailable";
        504 -> "Gateway Timeout";
        _ -> "OK"
    end.

%% Returns a pre-formatted HTTP/1.1 status line for common status codes, or formats one on demand.
% local
% -spec format_status_line(integer()) -> string().
format_status_line(Code) ->
    case Code of
        200 -> "HTTP/1.1 200 OK\r\n";
        201 -> "HTTP/1.1 201 Created\r\n";
        202 -> "HTTP/1.1 202 Accepted\r\n";
        204 -> "HTTP/1.1 204 No Content\r\n";
        301 -> "HTTP/1.1 301 Moved Permanently\r\n";
        302 -> "HTTP/1.1 302 Found\r\n";
        304 -> "HTTP/1.1 304 Not Modified\r\n";
        400 -> "HTTP/1.1 400 Bad Request\r\n";
        401 -> "HTTP/1.1 401 Unauthorized\r\n";
        403 -> "HTTP/1.1 403 Forbidden\r\n";
        404 -> "HTTP/1.1 404 Not Found\r\n";
        405 -> "HTTP/1.1 405 Method Not Allowed\r\n";
        413 -> "HTTP/1.1 413 Content Too Large\r\n";
        431 -> "HTTP/1.1 431 Request Header Fields Too Large\r\n";
        500 -> "HTTP/1.1 500 Internal Server Error\r\n";
        503 -> "HTTP/1.1 503 Service Unavailable\r\n";
        _ -> ("HTTP/1.1 " ++ al_str(Code) ++ " " ++ status_reason(Code) ++ "\r\n")
    end.

%% Extracts an integer option from opts map or returns default-val (non-integer values fall back too).
% local
% -spec opt_i64(#{atom() => U} | nil, atom(), integer()) -> integer().
opt_i64(Opts, Key, DefaultVal) ->
    case (is_map(Opts) andalso maps:is_key(Key, Opts)) of
        true ->
            V = case (0 =:= 1) of
                true -> opt;
                false -> maps:get(Key, Opts, nil)
            end,
            case (is_number(V) andalso (not is_float(V))) of
                true -> V;
                false -> DefaultVal
            end;
        false -> DefaultVal
    end.

%% Case-insensitive ASCII equality check of raw[lo..hi) against lowercase literal target.
% local
% -spec eq_ci_slice_loop(string(), integer(), string(), integer(), integer()) -> boolean().
eq_ci_slice_loop(Raw, Lo, Target, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            B0 = al_at(Raw, al_wrap((Lo + I))),
            B = case ((B0 >= 65) andalso (B0 =< 90)) of
                true -> al_wrap((B0 + 32));
                false -> B0
            end,
            case (B =:= al_at(Target, I)) of
                true -> eq_ci_slice_loop(Raw, Lo, Target, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Returns t if raw[lo..hi) equals lowercase ASCII string target case-insensitively.
% local
% -spec eq_ci_slice_p(string(), integer(), integer(), string()) -> boolean().
eq_ci_slice_p(Raw, Lo, Hi, Target) ->
    N = al_len(Target),
    case (al_wrap((Hi - Lo)) =:= N) of
        true ->
            case string_eq_at(Raw, Lo, Target) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    eq_ci_slice_loop(Raw, Lo, Target, 0, N)
            end;
        false -> nil
    end.

%% Canonicalizes common HTTP header names from raw[lo..hi) without allocating lowercase copies.
% local
% -spec intern_header_name(string(), integer(), integer()) -> string().
intern_header_name(Raw, Lo, Hi) ->
    N = al_wrap((Hi - Lo)),
    case (N =:= 4) of
        true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "host")) of
            true -> "host";
            false -> ascii_lower(al_sub(Raw, Lo, Hi))
        end;
        false -> case (N =:= 6) of
            true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "accept")) of
                true -> "accept";
                false -> ascii_lower(al_sub(Raw, Lo, Hi))
            end;
            false -> case (N =:= 10) of
                true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "connection")) of
                    true -> "connection";
                    false -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "user-agent")) of
                        true -> "user-agent";
                        false -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "set-cookie")) of
                            true -> "set-cookie";
                            false -> ascii_lower(al_sub(Raw, Lo, Hi))
                        end
                    end
                end;
                false -> case (N =:= 12) of
                    true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "content-type")) of
                        true -> "content-type";
                        false -> ascii_lower(al_sub(Raw, Lo, Hi))
                    end;
                    false -> case (N =:= 14) of
                        true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "content-length")) of
                            true -> "content-length";
                            false -> ascii_lower(al_sub(Raw, Lo, Hi))
                        end;
                        false -> case (N =:= 15) of
                            true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "accept-encoding")) of
                                true -> "accept-encoding";
                                false -> ascii_lower(al_sub(Raw, Lo, Hi))
                            end;
                            false -> case (N =:= 17) of
                                true -> case al_truthy(eq_ci_slice_p(Raw, Lo, Hi, "transfer-encoding")) of
                                    true -> "transfer-encoding";
                                    false -> ascii_lower(al_sub(Raw, Lo, Hi))
                                end;
                                false -> ascii_lower(al_sub(Raw, Lo, Hi))
                            end
                        end
                    end
                end
            end
        end
    end.

%% Returns t if byte b is an RFC 9110 tchar (field-name and method token constituent).
% local
% -spec tchar_p(integer()) -> boolean().
tchar_p(B) ->
    (((B >= 97) andalso (B =< 122)) orelse
        ((B >= 65) andalso (B =< 90)) orelse
        ((B >= 48) andalso (B =< 57)) orelse
        (B =:= 45) orelse
        (B =:= 95) orelse
        (B =:= 46) orelse
        (B =:= 33) orelse
        (B =:= 35) orelse
        (B =:= 36) orelse
        (B =:= 37) orelse
        (B =:= 38) orelse
        (B =:= 39) orelse
        (B =:= 42) orelse
        (B =:= 43) orelse
        (B =:= 94) orelse
        (B =:= 96) orelse
        (B =:= 124) orelse
        (B =:= 126)).

%% Returns t if every byte of s[i..n) is a tchar.
% local
% -spec token_loop(string(), integer(), integer()) -> boolean().
token_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(tchar_p(al_at(S, I))) of
            true -> token_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Returns t if s[lo..hi) is a non-empty RFC 9110 token.
% local
% -spec token_range_p(string(), integer(), integer()) -> boolean().
token_range_p(S, Lo, Hi) ->
    case (Lo < Hi) of true -> token_loop(S, Lo, Hi); false -> nil end.

%% Returns t if s[i..n) has no byte that could split a request line (SP, HTAB, CTL, or DEL).
% local
% -spec atom_loop(string(), integer(), integer()) -> boolean().
atom_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            B = al_at(S, I),
            ((B =< 32) orelse (B =:= 127))
        end) of
            true -> nil;
            false -> atom_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Returns t if s is non-empty and safe to place between spaces of an HTTP request line or in Host.
% local
% -spec wire_atom_p(string()) -> boolean().
wire_atom_p(S) ->
    case is_list(S) of
        true ->
            case (al_len(S) > 0) of true -> atom_loop(S, 0, al_len(S)); false -> nil end;
        false -> nil
    end.

%% Returns t if every LF found in s at or after pos is directly preceded by CR.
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

%% Returns t if every CR found in s[pos..n) is directly followed by LF.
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

%% Returns t if a request head has no NUL byte and no bare CR or bare LF, so every recipient that
%% honors bare LF line ends or NUL truncation sees exactly the same field lines as this parser.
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

%% Prefixes ", " separators onto duplicate field values given newest-first, yielding arrival order.
% local
% -spec dup_chunks_loop(list(string()), list(string())) -> list(string()).
dup_chunks_loop(RevExtras, Acc) ->
    case (RevExtras =:= nil orelse RevExtras =:= []) of
        true -> Acc;
        false -> dup_chunks_loop(al_cdr(RevExtras), [", " | al_cons(al_car(RevExtras), Acc)])
    end.

%% Rewrites each duplicated field in acc to its values joined by ", " in arrival order; Set-Cookie becomes
%% a list instead, since a cookie's Expires attribute holds a comma (RFC 9110 5.3).
% local
% -spec merge_dups_loop(#{string() => V}, #{string() => list(string())}, list(string())) -> #{string() => V}.
merge_dups_loop(Acc0, Dups, Keys) ->
    Acc = case (0 =:= 1) of
        true -> acc;
        false -> Acc0
    end,
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            Nv = case (K =:= "set-cookie") of
                true -> al_cons(maps:get(K, Acc, nil), lists:reverse(maps:get(K, Dups, nil)));
                false -> bytes_concat(al_cons(maps:get(K, Acc, nil), dup_chunks_loop(maps:get(K, Dups, nil), nil)))
            end,
            merge_dups_loop(al_put(Acc, K, Nv), Dups, al_cdr(Keys))
    end.

%% Parses header lines from raw[pos..n) into a map keyed by interned lowercase names, joining repeated
%% fields as merge-dups-loop does (repeats are buffered newest-first in dups so joining stays linear).
%% Strict mode (requests) returns nil on obs-fold, a missing colon, a non-token name (including
%% whitespace before the colon), or a control byte in a value; lenient mode (client responses)
%% skips lines without a colon and trims whitespace around names.
% local
% -spec parse_headers_loop(string(), integer(), integer(), #{string() => string()}, #{string() => list(string())}, integer(), boolean()) -> #{string() => string()} | nil.
parse_headers_loop(Raw, Pos, N, Acc, Dups, Ndups, Strict) ->
    case (Pos >= N) of
        true ->
            case (Ndups =:= 0) of
                true -> Acc;
                false -> merge_dups_loop(Acc, Dups, maps:keys(Dups))
            end;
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
            case (Eol =:= Pos) of
                true -> parse_headers_loop(Raw, NextPos, N, Acc, Dups, Ndups, Strict);
                false ->
                    Colon = bytes_find_byte(Raw, Pos, 58),
                    case (al_truthy(Strict) andalso
                        ((Colon < 0) orelse
                            (Colon >= Eol) orelse
                            (not al_truthy(token_range_p(Raw, Pos, Colon))) orelse
                            (not al_truthy(no_ctl_loop(Raw, al_wrap((Colon + 1)), Eol))))) of
                        true -> nil;
                        false -> case ((Colon < 0) orelse (Colon >= Eol)) of
                            true -> parse_headers_loop(Raw, NextPos, N, Acc, Dups, Ndups, Strict);
                            false -> Klo = case al_truthy(Strict) of
                                true -> Pos;
                                false -> trim_left_idx(Raw, Pos, Colon)
                            end,
                            Khi = case al_truthy(Strict) of
                                true -> Colon;
                                false -> trim_right_idx(Raw, Klo, Colon)
                            end,
                            case (Khi =< Klo) of
                                true -> parse_headers_loop(Raw, NextPos, N, Acc, Dups, Ndups, Strict);
                                false ->
                                    K = intern_header_name(Raw, Klo, Khi),
                                    Vlo = trim_left_idx(Raw, al_wrap((Colon + 1)), Eol),
                                    Vhi = trim_right_idx(Raw, Vlo, Eol),
                                    V = case (Vlo < Vhi) of
                                        true -> al_sub(Raw, Vlo, Vhi);
                                        false -> ""
                                    end,
                                    case maps:is_key(K, Acc) of
                                        true ->
                                            parse_headers_loop(
                                                Raw,
                                                NextPos,
                                                N,
                                                Acc,
                                                al_put(Dups, K, al_cons(V, case maps:is_key(K, Dups) of
                                                    true -> maps:get(K, Dups, nil);
                                                    false -> nil
                                                end)),
                                                al_wrap((Ndups + 1)),
                                                Strict
                                            );
                                        false -> parse_headers_loop(Raw, NextPos, N, al_put(Acc, K, V), Dups, Ndups, Strict)
                                    end
                            end
                        end
                    end
            end
    end.

%% Returns a canonical static method string when raw[lo..hi) matches a common HTTP method.
% local
% -spec intern_method(string(), integer(), integer()) -> string().
intern_method(Raw, Lo, Hi) ->
    N = al_wrap((Hi - Lo)),
    case ((N =:= 3) andalso al_truthy(string_eq_at(Raw, Lo, "GET"))) of
        true -> "GET";
        false -> case ((N =:= 4) andalso al_truthy(string_eq_at(Raw, Lo, "POST"))) of
            true -> "POST";
            false -> case ((N =:= 4) andalso al_truthy(string_eq_at(Raw, Lo, "HEAD"))) of
                true -> "HEAD";
                false -> case ((N =:= 3) andalso al_truthy(string_eq_at(Raw, Lo, "PUT"))) of
                    true -> "PUT";
                    false -> case ((N =:= 6) andalso al_truthy(string_eq_at(Raw, Lo, "DELETE"))) of
                        true -> "DELETE";
                        false -> al_sub(Raw, Lo, Hi)
                    end
                end
            end
        end
    end.

%% Returns a canonical static HTTP version string when raw[lo..hi) matches HTTP/1.1 or HTTP/1.0.
% local
% -spec intern_version(string(), integer(), integer()) -> string().
intern_version(Raw, Lo, Hi) ->
    N = al_wrap((Hi - Lo)),
    case ((N =:= 8) andalso al_truthy(string_eq_at(Raw, Lo, "HTTP/1.1"))) of
        true -> "HTTP/1.1";
        false -> case ((N =:= 8) andalso al_truthy(string_eq_at(Raw, Lo, "HTTP/1.0"))) of
            true -> "HTTP/1.0";
            false -> al_sub(Raw, Lo, Hi)
        end
    end.

%% Returns t if raw[lo..hi) is "HTTP/1." followed by a single minor-version digit.
% local
% -spec http1_version_range_p(string(), integer(), integer()) -> boolean().
http1_version_range_p(Raw, Lo, Hi) ->
    case (al_wrap((Hi - Lo)) =:= 8) of
        true ->
            case al_truthy(string_eq_at(Raw, Lo, "HTTP/1.")) of
                true ->
                    begin
                        D = al_at(Raw, al_wrap((Lo + 7))),
                        ((D >= 48) andalso (D =< 57))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Parses an HTTP/1.1 request line from raw[0..n) into #('ok method path query version) or
%% #('err detail "" "" ""), requiring a token method, a target without SP or control bytes, and HTTP/1.x.
% local
% -spec parse_request_line_range(string(), integer()) -> reqline().
parse_request_line_range(Raw, N) ->
    Sp1 = bytes_find_byte(Raw, 0, 32),
    case ((Sp1 =< 0) orelse (Sp1 >= N)) of
        true -> al_vec([err, "bad request line", "", "", ""]);
        false ->
            Sp2 = bytes_find_byte(Raw, al_wrap((Sp1 + 1)), 32),
            case ((Sp2 =< al_wrap((Sp1 + 1))) orelse (al_wrap((Sp2 + 1)) >= N)) of
                true -> al_vec([err, "bad request line", "", "", ""]);
                false ->
                    Tlo = al_wrap((Sp1 + 1)),
                    case (not (al_truthy(token_range_p(Raw, 0, Sp1)) andalso
                        al_truthy(atom_loop(Raw, Tlo, Sp2)) andalso
                        al_truthy(http1_version_range_p(Raw, al_wrap((Sp2 + 1)), N)))) of
                        true -> al_vec([err, "bad request line", "", "", ""]);
                        false ->
                            Method = intern_method(Raw, 0, Sp1),
                            Qidx = bytes_find_byte(Raw, Tlo, 63),
                            HasQ = ((Qidx >= Tlo) andalso (Qidx < Sp2)),
                            Path = case al_truthy(HasQ) of
                                true -> al_sub(Raw, Tlo, Qidx);
                                false -> al_sub(Raw, Tlo, Sp2)
                            end,
                            Query = case al_truthy(HasQ) of
                                true -> al_sub(Raw, al_wrap((Qidx + 1)), Sp2);
                                false -> ""
                            end,
                            Version = intern_version(Raw, al_wrap((Sp2 + 1)), N),
                            al_vec([ok, Method, Path, Query, Version])
                    end
            end
    end.

%% Parses an HTTP/1.1 status line into #('ok version status reason) or #('err detail 0 "").
% local
% -spec parse_status_line(string()) -> statusline().
parse_status_line(Line) ->
    N = al_len(Line),
    Sp1 = bytes_find_byte(Line, 0, 32),
    case (Sp1 =< 0) of
        true -> al_vec([err, "bad status line", 0, ""]);
        false ->
            Version = al_sub(Line, 0, Sp1),
            Sp2 = bytes_find_byte(Line, al_wrap((Sp1 + 1)), 32),
            CodeStr = case (Sp2 >= 0) of
                true -> al_sub(Line, al_wrap((Sp1 + 1)), Sp2);
                false -> al_sub(Line, al_wrap((Sp1 + 1)), N)
            end,
            Reason = case ((Sp2 >= 0) andalso (al_wrap((Sp2 + 1)) < N)) of
                true -> al_sub(Line, al_wrap((Sp2 + 1)), N);
                false -> ""
            end,
            Code = parse_nonneg_int(CodeStr),
            case ((Code < 100) orelse (Code > 999)) of
                true -> al_vec([err, "invalid status code", 0, ""]);
                false -> al_vec([ok, Version, Code, Reason])
            end
    end.

%% Scans comma-separated HTTP header tokens in val[pos..n) for an exact case-insensitive match to target-lower.
% local
% -spec header_has_token_ci_loop(string(), integer(), integer(), string()) -> boolean().
header_has_token_ci_loop(Val, Pos, N, TargetLower) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            Comma = bytes_find_byte(Val, Pos, 44),
            SegEnd = case (Comma >= 0) of
                true -> Comma;
                false -> N
            end,
            Lo = trim_left_idx(Val, Pos, SegEnd),
            Hi = trim_right_idx(Val, Lo, SegEnd),
            case al_truthy(eq_ci_slice_p(Val, Lo, Hi, TargetLower)) of
                true -> true;
                false -> case (Comma < 0) of
                    true -> nil;
                    false -> header_has_token_ci_loop(Val, al_wrap((Comma + 1)), N, TargetLower)
                end
            end
    end.

%% Returns t if comma-separated HTTP header value val contains exact token target-lower (case-insensitive).
% local
% -spec header_has_token_ci_p(string(), string()) -> boolean().
header_has_token_ci_p(Val, TargetLower) ->
    header_has_token_ci_loop(Val, 0, al_len(Val), TargetLower).

%% Determines whether an HTTP connection should be kept alive given version and lowercased headers.
% local
% -spec should_keep_alive_p(string(), #{string() => string()}) -> boolean().
should_keep_alive_p(Version, Headers) ->
    Conn = case maps:is_key("connection", Headers) of
        true -> maps:get("connection", Headers, nil);
        false -> ""
    end,
    case (al_len(Conn) =:= 0) of
        true -> (not (Version =:= "HTTP/1.0"));
        false -> case ((Conn =:= "keep-alive") orelse (Conn =:= "Keep-Alive")) of
            true -> true;
            false -> case ((Conn =:= "close") orelse (Conn =:= "Close")) of
                true -> nil;
                false -> case al_truthy(header_has_token_ci_p(Conn, "close")) of
                    true -> nil;
                    false -> case (Version =:= "HTTP/1.0") of
                        true -> header_has_token_ci_p(Conn, "keep-alive");
                        false -> true
                    end
                end
            end
        end
    end.

%% Reads bytes from fd until "\r\n\r\n" is found (bounded by max-bytes), returning
%% #('ok header-block rest-buf) or #(err-tag detail "").
% local
% !caps: !io
% -spec read_header_block(integer(), string(), integer(), integer(), integer()) -> rdres().
read_header_block(Fd, Buf, MaxBytes, TimeoutMs, ScanFrom) ->
    Blen = al_len(Buf),
    case (Blen =:= 0) of
        true ->
            Rem = al_wrap((MaxBytes + 4)),
            Want = case (Rem < 4096) of
                true -> Rem;
                false -> 4096
            end,
            Chunk = acr_net:acr_tcp_read_opt(Fd, Want, TimeoutMs),
            case (Chunk =:= nil orelse Chunk =:= []) of
                true -> al_vec([timeout, "header read timeout", ""]);
                false -> case (al_len(Chunk) =:= 0) of
                    true -> al_vec([eof, "clean eof", ""]);
                    false -> read_header_block(Fd, Chunk, MaxBytes, TimeoutMs, 0)
                end
            end;
        false ->
            Idx = string_find(Buf, "\r\n\r\n", ScanFrom),
            case (Idx >= 0) of
                true -> case (Idx > MaxBytes) of
                    true -> al_vec(['too-large', "header too large", ""]);
                    false ->
                        After = al_wrap((Idx + 4)),
                        al_vec([
                            ok,
                            al_sub(Buf, 0, Idx),
                            case (After =:= Blen) of
                                true -> "";
                                false -> al_sub(Buf, After, Blen)
                            end
                        ])
                end;
                false -> case (Blen >= al_wrap((MaxBytes + 4))) of
                    true -> al_vec(['too-large', "header too large", ""]);
                    false -> Rem_1 = al_wrap((al_wrap((MaxBytes + 4)) - Blen)),
                    Want_1 = case (Rem_1 < 4096) of
                        true -> Rem_1;
                        false -> 4096
                    end,
                    Chunk_1 = acr_net:acr_tcp_read_opt(Fd, Want_1, TimeoutMs),
                    case (Chunk_1 =:= nil orelse Chunk_1 =:= []) of
                        true -> al_vec([timeout, "header read timeout", ""]);
                        false -> case (al_len(Chunk_1) =:= 0) of
                            true -> al_vec(['eof-partial', "unexpected eof in headers", ""]);
                            false -> NextBuf = (Buf ++ Chunk_1),
                            NextScan = case (Blen > 3) of
                                true -> al_wrap((Blen - 3));
                                false -> 0
                            end,
                            read_header_block(Fd, NextBuf, MaxBytes, TimeoutMs, NextScan)
                        end
                    end
                end
            end
    end.

%% Reads remaining bytes into reversed chunk list until exactly want bytes are collected.
% local
% !caps: !io
% -spec read_exact_loop(integer(), integer(), integer(), integer(), list(string())) -> rdres().
read_exact_loop(Fd, Want, Got, TimeoutMs, Chunks) ->
    case (Got >= Want) of
        true -> al_vec([ok, bytes_concat(lists:reverse(Chunks)), ""]);
        false ->
            Rem = al_wrap((Want - Got)),
            Ask = case (Rem < 16384) of
                true -> Rem;
                false -> 16384
            end,
            Chunk = acr_net:acr_tcp_read_opt(Fd, Ask, TimeoutMs),
            case ((Chunk =:= nil orelse Chunk =:= []) orelse (al_len(Chunk) =:= 0)) of
                true -> al_vec([err, "unexpected eof or timeout reading body", ""]);
                false -> read_exact_loop(Fd, Want, al_wrap((Got + al_len(Chunk))), TimeoutMs, al_cons(Chunk, Chunks))
            end
    end.

%% Reads exactly want bytes starting from buf then fd, returning #('ok body rest-buf) or #('err detail "").
% local
% !caps: !io
% -spec read_exact_body(integer(), string(), integer(), integer()) -> rdres().
read_exact_body(Fd, Buf, Want, TimeoutMs) ->
    Blen = al_len(Buf),
    case (Want =< 0) of
        true -> al_vec([ok, "", Buf]);
        false -> case (Blen >= Want) of
            true -> al_vec([ok, al_sub(Buf, 0, Want), al_sub(Buf, Want, Blen)]);
            false -> case (Blen =:= 0) of
                true -> read_exact_loop(Fd, Want, 0, TimeoutMs, nil);
                false -> read_exact_loop(Fd, Want, Blen, TimeoutMs, [Buf])
            end
        end
    end.

%% Reads bytes until "\r\n" (bounded by max-line), returning #('ok line rest-buf) or #('err detail "").
% local
% !caps: !io
% -spec read_line_crlf(integer(), string(), integer(), integer(), integer()) -> rdres().
read_line_crlf(Fd, Buf, MaxLine, TimeoutMs, ScanFrom) ->
    Idx = string_find(Buf, "\r\n", ScanFrom),
    case (Idx >= 0) of
        true ->
            case (Idx > MaxLine) of
                true -> al_vec([err, "line too long", ""]);
                false -> al_vec([ok, al_sub(Buf, 0, Idx), al_sub(Buf, al_wrap((Idx + 2)), al_len(Buf))])
            end;
        false ->
            Blen = al_len(Buf),
            case (Blen >= al_wrap((MaxLine + 2))) of
                true -> al_vec([err, "line too long", ""]);
                false ->
                    Rem = al_wrap((al_wrap((MaxLine + 2)) - Blen)),
                    Want = case (Rem < 1024) of
                        true -> Rem;
                        false -> 1024
                    end,
                    Chunk = acr_net:acr_tcp_read_opt(Fd, Want, TimeoutMs),
                    case ((Chunk =:= nil orelse Chunk =:= []) orelse (al_len(Chunk) =:= 0)) of
                        true -> al_vec([err, "unexpected eof or timeout reading line", ""]);
                        false ->
                            NextBuf = case (Blen =:= 0) of
                                true -> Chunk;
                                false -> (Buf ++ Chunk)
                            end,
                            NextScan = case (Blen > 1) of
                                true -> al_wrap((Blen - 1));
                                false -> 0
                            end,
                            read_line_crlf(Fd, NextBuf, MaxLine, TimeoutMs, NextScan)
                    end
            end
    end.

%% Consumes trailing chunked headers until an empty CRLF line, returning #('ok "" rest-buf) or #('err detail "").
%% Trailer lines holding control bytes (a bare CR or LF line end) are rejected so the trailer section
%% cannot end at a different offset for a recipient that honors bare LF.
% local
% !caps: !io
% -spec consume_trailers(integer(), string(), integer(), integer()) -> rdres().
consume_trailers(Fd, Buf, TimeoutMs, MaxLines) ->
    case (MaxLines =< 0) of
        true -> al_vec([err, "too many trailer lines", ""]);
        false ->
            Lr = read_line_crlf(Fd, Buf, 8192, TimeoutMs, 0),
            case (not (al_at(Lr, 0) =:= ok)) of
                true -> Lr;
                false ->
                    Line = al_at(Lr, 1),
                    Rest = al_at(Lr, 2),
                    case (al_len(Line) =:= 0) of
                        true -> al_vec([ok, "", Rest]);
                        false -> case (not al_truthy(no_ctl_loop(Line, 0, al_len(Line)))) of
                            true -> al_vec([err, "invalid trailer line", ""]);
                            false -> consume_trailers(Fd, Rest, TimeoutMs, al_wrap((MaxLines - 1)))
                        end
                    end
            end
    end.

%% Reads HTTP/1.1 chunked transfer-encoded body chunks, returning #('ok body rest-buf),
%% #('body-too-large detail ""), or #('err detail ""). Checks 61-bit sum wrap before max-body - total.
% local
% !caps: !io
% -spec read_chunked_loop(integer(), string(), integer(), integer(), integer(), list(string())) -> rdres().
read_chunked_loop(Fd, Buf, MaxBody, TimeoutMs, Total, Parts) ->
    Lr = read_line_crlf(Fd, Buf, 1024, TimeoutMs, 0),
    case (not (al_at(Lr, 0) =:= ok)) of
        true -> Lr;
        false ->
            SzLine = al_at(Lr, 1),
            Buf1 = al_at(Lr, 2),
            Sz = parse_hex_int(SzLine),
            case (Sz < 0) of
                true -> al_vec([err, "invalid chunk size", ""]);
                false -> case (Sz =:= 0) of
                    true -> Tr = consume_trailers(Fd, Buf1, TimeoutMs, 64),
                    case (not (al_at(Tr, 0) =:= ok)) of
                        true -> Tr;
                        false -> al_vec([ok, bytes_concat(lists:reverse(Parts)), al_at(Tr, 2)])
                    end;
                    false -> case (Sz > al_wrap((1152921504606846975 - Total))) of
                        true -> al_vec([err, "chunk size overflow", ""]);
                        false -> case (Sz > al_wrap((MaxBody - Total))) of
                            true -> al_vec(['body-too-large', "chunked body too large", ""]);
                            false -> Br = read_exact_body(Fd, Buf1, Sz, TimeoutMs),
                            case (not (al_at(Br, 0) =:= ok)) of
                                true -> Br;
                                false ->
                                    ChunkData = al_at(Br, 1),
                                    Buf2 = al_at(Br, 2),
                                    Cr = read_exact_body(Fd, Buf2, 2, TimeoutMs),
                                    case (not (al_at(Cr, 0) =:= ok)) of
                                        true -> Cr;
                                        false -> case (not (al_at(Cr, 1) =:= "\r\n")) of
                                            true -> al_vec([err, "missing chunk CRLF", ""]);
                                            false -> read_chunked_loop(
                                                Fd,
                                                al_at(Cr, 2),
                                                MaxBody,
                                                TimeoutMs,
                                                al_wrap((Total + Sz)),
                                                al_cons(ChunkData, Parts)
                                            )
                                        end
                                    end
                            end
                        end
                    end
                end
            end
    end.

%% Reads all remaining bytes from fd until clean EOF, bounded by max-body.
% local
% !caps: !io
% -spec read_until_eof_loop(integer(), integer(), integer(), integer(), list(string())) -> rdres().
read_until_eof_loop(Fd, MaxBody, TimeoutMs, Total, Chunks) ->
    case (Total >= MaxBody) of
        true -> al_vec([err, "body too large", ""]);
        false ->
            Rem = al_wrap((MaxBody - Total)),
            Ask = case (Rem < 16384) of
                true -> Rem;
                false -> 16384
            end,
            Chunk = acr_net:acr_tcp_read_opt(Fd, Ask, TimeoutMs),
            case (Chunk =:= nil orelse Chunk =:= []) of
                true -> al_vec([err, "timeout reading body", ""]);
                false -> case (al_len(Chunk) =:= 0) of
                    true -> al_vec([ok, bytes_concat(lists:reverse(Chunks)), ""]);
                    false -> read_until_eof_loop(
                        Fd,
                        MaxBody,
                        TimeoutMs,
                        al_wrap((Total + al_len(Chunk))),
                        al_cons(Chunk, Chunks)
                    )
                end
            end
    end.

%% Builds an HTTP response map with :status, :headers, and :body fields.
% -spec acr_http_response(integer(), #{K => U} | nil, string()) -> #{atom() => V}.
acr_http_response(Status, Headers, Body) ->
    hrec(
        #{':status' => Status, ':headers' => case is_map(Headers) of
            true -> Headers;
            false -> #{}
        end, ':body' => case is_list(Body) of
            true -> Body;
            false -> ""
        end}
    ).

%% Builds a JSON HTTP response with Content-Type: application/json; charset=utf-8.
% -spec acr_http_json(integer(), string()) -> #{atom() => V}.
acr_http_json(Status, Body) ->
    acr_http_response(Status, #{"content-type" => "application/json; charset=utf-8"}, Body).

%% Builds a plain-text HTTP response with Content-Type: text/plain; charset=utf-8.
% -spec acr_http_text(integer(), string()) -> #{atom() => V}.
acr_http_text(Status, Body) ->
    acr_http_response(Status, #{"content-type" => "text/plain; charset=utf-8"}, Body).

%% Strip CR/LF/NUL bytes from header names/values to prevent HTTP response splitting / CRLF injection.
% local
% -spec strip_crlf_loop(string(), integer(), integer(), list(string())) -> string().
strip_crlf_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(S, I),
            case ((C =:= 13) orelse (C =:= 10) orelse (C =:= 0)) of
                true -> strip_crlf_loop(S, al_wrap((I + 1)), N, Acc);
                false -> strip_crlf_loop(S, al_wrap((I + 1)), N, al_cons(bytes_byte(C), Acc))
            end
    end.

%% Sanitize a header token or value string by removing any CR, LF, or NUL bytes (zero-copy when clean).
%% bytes-find-byte takes (s start byte): each probe scans the whole string from index 0.
% local
% -spec sanitize_hdr_str(string()) -> string().
sanitize_hdr_str(S) ->
    case ((bytes_find_byte(S, 0, 13) < 0) andalso
        (bytes_find_byte(S, 0, 10) < 0) andalso
        (bytes_find_byte(S, 0, 0) < 0)) of
        true -> S;
        false -> strip_crlf_loop(S, 0, al_len(S), nil)
    end.

%% Serializes one reversed "Name: cookie" line per element of cookies (none for an empty list), because a
%% cookie's Expires attribute holds a comma and repeated Set-Cookie fields cannot be joined.
% local
% -spec format_cookies_loop(string(), C, list(string())) -> list(string()).
format_cookies_loop(Ks, Cookies0, Acc) ->
    Cookies = case (0 =:= 1) of
        true -> cs;
        false -> Cookies0
    end,
    case (is_list(Cookies) andalso Cookies =/= []) of
        true ->
            format_cookies_loop(
                Ks,
                al_cdr(Cookies),
                al_cons((Ks ++ ": " ++ sanitize_hdr_str(al_str(al_car(Cookies))) ++ "\r\n"), Acc)
            );
        false -> Acc
    end.

%% Serializes a headers map into reversed "Name: Value\r\n" chunks, one line per cookie for a Set-Cookie list,
%% and returns #(chunks has-cl has-conn has-te has-host). drop-cl / drop-te omit Content-Length /
%% Transfer-Encoding fields (names compared OWS-trimmed) of a message whose framing the caller writes itself.
% local
% -spec format_headers_tracked(#{K => U}, list(K), list(string()), boolean(), boolean(), boolean(), boolean(), boolean(), boolean()) -> hdrstate().
format_headers_tracked(Hdrs, Keys, Acc, HasCl, HasConn, HasTe, HasHost, DropCl, DropTe) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> al_vec([Acc, HasCl, HasConn, HasTe, HasHost]);
        false ->
            K0 = al_car(Keys),
            Ks = sanitize_hdr_str(al_str(K0)),
            V = case (0 =:= 1) of
                true -> v;
                false -> maps:get(K0, Hdrs, nil)
            end,
            Klen = al_len(Ks),
            Kt = trim_ows(Ks),
            Ktlen = al_len(Kt),
            case ((al_truthy(DropCl) andalso
                    (Ktlen =:= 14) andalso
                    al_truthy(eq_ci_slice_p(Kt, 0, 14, "content-length"))) orelse
                (al_truthy(DropTe) andalso
                    (Ktlen =:= 17) andalso
                    al_truthy(eq_ci_slice_p(Kt, 0, 17, "transfer-encoding")))) of
                true -> format_headers_tracked(Hdrs, al_cdr(Keys), Acc, HasCl, HasConn, HasTe, HasHost, DropCl, DropTe);
                false ->
                    Lines = case ((Klen =:= 10) andalso
                        al_truthy(eq_ci_slice_p(Ks, 0, 10, "set-cookie")) andalso
                        ((V =:= nil orelse V =:= []) orelse (is_list(V) andalso V =/= []))) of
                        true -> format_cookies_loop(Ks, V, Acc);
                        false -> al_cons((Ks ++ ": " ++ sanitize_hdr_str(al_str(V)) ++ "\r\n"), Acc)
                    end,
                    format_headers_tracked(
                        Hdrs,
                        al_cdr(Keys),
                        Lines,
                        case HasCl of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case (Klen =:= 14) of true -> eq_ci_slice_p(Ks, 0, 14, "content-length"); false -> nil end
                        end,
                        case HasConn of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                case (Klen =:= 10) of true -> eq_ci_slice_p(Ks, 0, 10, "connection"); false -> nil end
                        end,
                        case HasTe of
                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                            _ ->
                                case (Klen =:= 17) of true -> eq_ci_slice_p(Ks, 0, 17, "transfer-encoding"); false -> nil end
                        end,
                        case HasHost of
                            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                            _ ->
                                case (Klen =:= 4) of true -> eq_ci_slice_p(Ks, 0, 4, "host"); false -> nil end
                        end,
                        DropCl,
                        DropTe
                    )
            end
    end.

%% Returns t if status forbids a response body and an implied Content-Length (1xx, 204, 304).
% local
% -spec status_no_body_p(A) -> boolean().
status_no_body_p(Status) ->
    S = case (0 =:= 1) of
        true -> status;
        false -> Status
    end,
    (is_number(S) andalso
        (not is_float(S)) andalso
        (((S >= 100) andalso (S < 200)) orelse (S =:= 204) orelse (S =:= 304))).

%% Returns t if status is informational (1xx), which a client never takes as the final response to a request.
% local
% -spec status_interim_p(A) -> boolean().
status_interim_p(Status) ->
    S = case (0 =:= 1) of
        true -> status;
        false -> Status
    end,
    (is_number(S) andalso (not is_float(S)) andalso (S >= 100) andalso (S < 200)).

%% Returns t if any header entry in hdrs specifies Connection containing exact token "close".
% local
% -spec headers_close_loop(#{K => U}, list(K)) -> boolean().
headers_close_loop(Hdrs, Keys) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> nil;
        false ->
            K0 = al_car(Keys),
            Ks = sanitize_hdr_str(al_str(K0)),
            case ((al_len(Ks) =:= 10) andalso
                al_truthy(eq_ci_slice_p(Ks, 0, 10, "connection")) andalso
                al_truthy(header_has_token_ci_p(sanitize_hdr_str(al_str(maps:get(K0, Hdrs, nil))), "close"))) of
                true -> true;
                false -> headers_close_loop(Hdrs, al_cdr(Keys))
            end
    end.

%% Returns t if headers map hdrs explicitly sets a Connection header with exact token "close".
% local
% -spec headers_closes_conn_p(#{K => U}) -> boolean().
headers_closes_conn_p(Hdrs) ->
    headers_close_loop(Hdrs, maps:keys(Hdrs)).

%% Returns t if response map resp explicitly sets a Connection header with exact token "close".
% local
% -spec resp_closes_conn_p(#{atom() => V}) -> boolean().
resp_closes_conn_p(Resp0) ->
    Resp = case (0 =:= 1) of
        true -> resp;
        false -> Resp0
    end,
    case (maps:is_key(':headers', Resp) andalso is_map(maps:get(':headers', Resp, nil))) of
        true -> headers_closes_conn_p(maps:get(':headers', Resp, nil));
        false -> nil
    end.

%% Serializes and writes a complete non-chunked HTTP/1.1 response to fd in a single write. For HEAD
%% requests (head-p) the body is omitted while Content-Length still reports its size; 1xx/204/304 never
%% carry a body or an implied Content-Length, so a keep-alive peer cannot read body bytes as the next
%% response; a handler's Transfer-Encoding (and Content-Length, except on HEAD and 304) is dropped.
% local
% !caps: !io
% -spec write_http_response(integer(), #{atom() => V}, boolean(), integer(), boolean()) -> boolean().
write_http_response(Fd, Resp0, KeepAlive, TimeoutMs, HeadP) ->
    Resp = case (0 =:= 1) of
        true -> resp;
        false -> Resp0
    end,
    Status = case maps:is_key(':status', Resp) of
        true -> maps:get(':status', Resp, nil);
        false -> 200
    end,
    Hdrs = case (maps:is_key(':headers', Resp) andalso is_map(maps:get(':headers', Resp, nil))) of
        true -> maps:get(':headers', Resp, nil);
        false -> #{}
    end,
    Body0 = case (maps:is_key(':body', Resp) andalso is_list(maps:get(':body', Resp, nil))) of
        true -> maps:get(':body', Resp, nil);
        false -> ""
    end,
    NoBody = status_no_body_p(Status),
    Body = case (al_truthy(HeadP) orelse al_truthy(NoBody)) of
        true -> "";
        false -> Body0
    end,
    ClLine = case al_truthy(NoBody) of
        true -> "";
        false -> ("content-length: " ++ al_str(al_len(Body0)) ++ "\r\n")
    end,
    StatusLine = format_status_line(Status),
    Hlen = al_len(Hdrs),
    ConnHdr = case al_truthy(KeepAlive) of
        true -> "connection: keep-alive\r\n\r\n";
        false -> "connection: close\r\n\r\n"
    end,
    Wire = case (Hlen =:= 0) of
        true -> (StatusLine ++ ClLine ++ ConnHdr ++ Body);
        false -> case ((Hlen =:= 1) andalso maps:is_key("content-type", Hdrs)) of
            true -> (StatusLine ++ "content-type: " ++ sanitize_hdr_str(al_str(maps:get("content-type", Hdrs, nil))) ++ "\r\n" ++ ClLine ++ ConnHdr ++ Body);
            false -> KeepCl = case HeadP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (is_number(Status) andalso (not is_float(Status)) andalso (Status =:= 304))
            end,
            Ft = format_headers_tracked(
                Hdrs,
                maps:keys(Hdrs),
                [StatusLine],
                nil,
                nil,
                nil,
                nil,
                (not al_truthy(KeepCl)),
                true
            ),
            H1 = al_at(Ft, 0),
            HasCl = al_at(Ft, 1),
            HasConn = al_at(Ft, 2),
            HasTe = al_at(Ft, 3),
            H2 = case (al_truthy(NoBody) orelse al_truthy(HasCl) orelse al_truthy(HasTe)) of
                true -> H1;
                false -> al_cons(ClLine, H1)
            end,
            H3 = case al_truthy(HasConn) of
                true -> H2;
                false ->
                    al_cons(case al_truthy(KeepAlive) of
    true -> "connection: keep-alive\r\n";
    false -> "connection: close\r\n"
end, H2)
            end,
            Parts = case (al_len(Body) > 0) of
                true -> [Body | al_cons("\r\n", H3)];
                false -> al_cons("\r\n", H3)
            end,
            bytes_concat(lists:reverse(Parts))
        end
    end,
    Nw = acr_net:acr_tcp_write_opt(Fd, Wire, TimeoutMs),
    ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw =:= al_len(Wire))).

%% Starts a chunked HTTP/1.1 or SSE response stream on req (or raw socket fd), writing headers immediately
%% (handler Content-Length / Transfer-Encoding are replaced by chunked framing; a 1xx status never keeps the
%% connection alive). Returns a stream handle map to pass to acr-http-stream-chunk and acr-http-stream-end.
% !caps: !io
% -spec acr_http_stream_start(A, integer(), #{K => U} | nil) -> #{atom() => V}.
acr_http_stream_start(ReqOrFd, Status, Headers) ->
    Rq = case (0 =:= 1) of
        true -> req;
        false -> ReqOrFd
    end,
    IsReq = is_map(Rq),
    Fd = case al_truthy(IsReq) of
        true -> maps:get(':fd', Rq, nil);
        false -> Rq
    end,
    Ka = case (al_truthy(IsReq) andalso
        maps:is_key(':keep-alive', Rq) andalso
        (not al_truthy(status_interim_p(Status)))) of
        true -> maps:get(':keep-alive', Rq, nil);
        false -> nil
    end,
    Tmo = case (al_truthy(IsReq) andalso maps:is_key(':write-timeout-ms', Rq)) of
        true -> maps:get(':write-timeout-ms', Rq, nil);
        false -> 15000
    end,
    Hdrs = case is_map(Headers) of
        true -> Headers;
        false -> #{}
    end,
    KaEff = case al_truthy(Ka) of true -> (not al_truthy(headers_closes_conn_p(Hdrs))); false -> nil end,
    StatusLine = format_status_line(Status),
    Ft = format_headers_tracked(Hdrs, maps:keys(Hdrs), [StatusLine], nil, nil, nil, nil, true, true),
    H1 = al_at(Ft, 0),
    HasConn = al_at(Ft, 2),
    H2 = al_cons("transfer-encoding: chunked\r\n", H1),
    H3 = case al_truthy(HasConn) of
        true -> H2;
        false ->
            al_cons(case al_truthy(KaEff) of
    true -> "connection: keep-alive\r\n";
    false -> "connection: close\r\n"
end, H2)
    end,
    Wire = bytes_concat(lists:reverse(al_cons("\r\n", H3))),
    Nw = acr_net:acr_tcp_write_opt(Fd, Wire, Tmo),
    Ok = ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw =:= al_len(Wire))),
    hrec(#{':fd' => Fd, ':keep-alive' => KaEff, ':timeout-ms' => Tmo, ':ok' => Ok}).

%% Writes one HTTP/1.1 chunked transfer-encoding frame to stream handle st, returning t on success or nil on error.
% !caps: !io
% -spec acr_http_stream_chunk(#{atom() => V}, string()) -> boolean().
acr_http_stream_chunk(St0, Data) ->
    St = case (0 =:= 1) of
        true -> stream;
        false -> St0
    end,
    case (not al_truthy(maps:get(':ok', St, nil))) of
        true -> nil;
        false ->
            N = al_len(Data),
            case (N =:= 0) of
                true -> true;
                false ->
                    Fd = maps:get(':fd', St, nil),
                    Tmo = maps:get(':timeout-ms', St, nil),
                    Frame = (int_to_hex(N) ++ "\r\n" ++ Data ++ "\r\n"),
                    Nw = acr_net:acr_tcp_write_opt(Fd, Frame, Tmo),
                    ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw =:= al_len(Frame)))
            end
    end.

%% Finalizes a chunked HTTP/1.1 stream by writing the terminating "0\r\n\r\n" chunk.
%% Returns a streamed completion marker map so handlers can return it directly.
% !caps: !io
% -spec acr_http_stream_end(#{atom() => U}) -> #{atom() => V}.
acr_http_stream_end(St0) ->
    St = case (0 =:= 1) of
        true -> stream;
        false -> St0
    end,
    case (not al_truthy(maps:get(':ok', St, nil))) of
        true -> hrec(#{':streamed' => true, ':keep-alive' => nil, ':ok' => nil});
        false ->
            Fd = maps:get(':fd', St, nil),
            Tmo = maps:get(':timeout-ms', St, nil),
            Nw = acr_net:acr_tcp_write_opt(Fd, "0\r\n\r\n", Tmo),
            Ok = ((not (Nw =:= nil orelse Nw =:= [])) andalso (Nw =:= 5)),
            hrec(#{':streamed' => true, ':keep-alive' => case al_truthy(Ok) of true -> maps:get(':keep-alive', St, nil); false -> nil end, ':ok' => Ok})
    end.

%% Checks whether route method matches request method ("*" matches any method).
% local
% -spec route_method_ok_p(string(), string()) -> boolean().
route_method_ok_p(RouteMethod, ReqMethod) ->
    ((RouteMethod =:= "*") orelse (RouteMethod =:= ReqMethod)).

%% Dispatches req against routes list: supports (list 'prefix method prefix handler)
%% and (list method pattern handler) where trailing "*" denotes a prefix route.
% local
% !caps: (!io !actors !dyn)
% -spec router_dispatch_loop(list(R), #{atom() => V}, string(), string()) -> #{atom() => W}.
router_dispatch_loop(Routes, Req, Method, Path) ->
    case (Routes =:= nil orelse Routes =:= []) of
        true -> acr_http_text(404, "Not Found");
        false ->
            R0 = case (0 =:= 1) of
                true -> route;
                false -> al_car(Routes)
            end,
            case ((is_list(R0) andalso R0 =/= []) andalso (al_car(R0) =:= prefix)) of
                true -> Rm = al_nth(1, R0),
                Rp = al_nth(2, R0),
                Rfn = al_nth(3, R0),
                case (al_truthy(route_method_ok_p(Rm, Method)) andalso al_truthy(starts_with_p(Path, Rp))) of
                    true -> Rfn(Req);
                    false -> router_dispatch_loop(al_cdr(Routes), Req, Method, Path)
                end;
                false -> case (is_list(R0) andalso R0 =/= []) of
                    true -> Rm_1 = al_nth(0, R0),
                    Rp_1 = al_nth(1, R0),
                    Rfn_1 = al_nth(2, R0),
                    Rplen = al_len(Rp_1),
                    Matched = case (not al_truthy(route_method_ok_p(Rm_1, Method))) of
                        true -> nil;
                        false -> case ((Rplen > 0) andalso (al_at(Rp_1, al_wrap((Rplen - 1))) =:= 42)) of
                            true -> starts_with_p(Path, al_sub(Rp_1, 0, al_wrap((Rplen - 1))));
                            false -> (Path =:= Rp_1)
                        end
                    end,
                    case al_truthy(Matched) of
                        true -> Rfn_1(Req);
                        false -> router_dispatch_loop(al_cdr(Routes), Req, Method, Path)
                    end;
                    false -> router_dispatch_loop(al_cdr(Routes), Req, Method, Path)
                end
            end
    end.

%% Builds an HTTP request handler closure dispatching exact and prefix routes with 404 fallback.
% !caps: (!io !actors !dyn)
% -spec acr_http_router(list(R)) -> fun((#{atom() => V}) -> #{atom() => W}).
acr_http_router(Routes) ->
    fun(Req) -> Rq = case (0 =:= 1) of
            true -> req;
            false -> Req
        end,
        router_dispatch_loop(Routes, Req, maps:get(':method', Rq, nil), maps:get(':path', Rq, nil)) end.

%% Parses one complete HTTP/1.1 request from fd + leftover buf, returning #('ok "" req next-buf)
%% or #(err-tag detail nil ""). The request head is validated strictly (CRLF-only framing, no NUL,
%% token field names, no obs-fold) before any framing decision is taken from its fields.
% local
% !caps: !io
% -spec read_http_request(integer(), string(), #{atom() => integer()}) -> {atom(), string(), #{atom() => V} | nil, string()}.
read_http_request(Fd, Buf, Cfg) ->
    MaxHdr = maps:get(':max-header-bytes', Cfg, nil),
    MaxBody = maps:get(':max-body-bytes', Cfg, nil),
    RdTmo = maps:get(':read-timeout-ms', Cfg, nil),
    WrTmo = maps:get(':write-timeout-ms', Cfg, nil),
    Hr = read_header_block(Fd, Buf, MaxHdr, RdTmo, 0),
    case (not (al_at(Hr, 0) =:= ok)) of
        true -> al_vec([al_at(Hr, 0), al_at(Hr, 1), nil, ""]);
        false ->
            HdrBlock = al_at(Hr, 1),
            Rest0 = al_at(Hr, 2),
            Hblen = al_len(HdrBlock),
            FirstCrlf = string_find(HdrBlock, "\r\n", 0),
            RlineEnd = case (FirstCrlf >= 0) of
                true -> FirstCrlf;
                false -> Hblen
            end,
            HdrStart = case (FirstCrlf >= 0) of
                true -> al_wrap((FirstCrlf + 2));
                false -> Hblen
            end,
            Rl = case al_truthy(head_framing_ok_p(HdrBlock)) of
                true -> parse_request_line_range(HdrBlock, RlineEnd);
                false -> al_vec([err, "invalid header framing", "", "", ""])
            end,
            Headers = case (al_at(Rl, 0) =:= ok) of
                true -> parse_headers_loop(HdrBlock, HdrStart, Hblen, #{}, #{}, 0, true);
                false -> nil
            end,
            case (not (al_at(Rl, 0) =:= ok)) of
                true -> al_vec(['bad-request', al_at(Rl, 1), nil, ""]);
                false -> case (Headers =:= nil orelse Headers =:= []) of
                    true -> al_vec(['bad-request', "invalid header field", nil, ""]);
                    false -> Method = al_at(Rl, 1),
                    Path = al_at(Rl, 2),
                    Query = al_at(Rl, 3),
                    Version = al_at(Rl, 4),
                    Ka = should_keep_alive_p(Version, Headers),
                    HasTe = maps:is_key("transfer-encoding", Headers),
                    Te = case al_truthy(HasTe) of
                        true -> maps:get("transfer-encoding", Headers, nil);
                        false -> ""
                    end,
                    HasCl = maps:is_key("content-length", Headers),
                    case (al_truthy(HasTe) andalso al_truthy(HasCl)) of
                        true -> al_vec(['bad-request', "conflicting transfer-encoding and content-length", nil, ""]);
                        false -> case al_truthy(HasTe) of
                            true -> case (not (ascii_lower(trim_ows(Te)) =:= "chunked")) of
                                true -> al_vec(['bad-request', "unsupported transfer-encoding", nil, ""]);
                                false ->
                                    Br = read_chunked_loop(Fd, Rest0, MaxBody, RdTmo, 0, nil),
                                    case (al_at(Br, 0) =:= 'body-too-large') of
                                        true -> al_vec(['body-too-large', al_at(Br, 1), nil, ""]);
                                        false -> case (not (al_at(Br, 0) =:= ok)) of
                                            true -> al_vec(['bad-request', al_at(Br, 1), nil, ""]);
                                            false -> al_vec([
                                                ok,
                                                "",
                                                hrec(#{':method' => Method, ':path' => Path, ':query' => Query, ':version' => Version, ':headers' => Headers, ':body' => al_at(Br, 1), ':fd' => Fd, ':keep-alive' => Ka, ':write-timeout-ms' => WrTmo}),
                                                al_at(Br, 2)
                                            ])
                                        end
                                    end
                            end;
                            false -> case al_truthy(HasCl) of
                                true -> Cl = parse_nonneg_int(maps:get("content-length", Headers, nil)),
                                case (Cl < 0) of
                                    true -> al_vec(['bad-request', "invalid content-length", nil, ""]);
                                    false -> case (Cl > MaxBody) of
                                        true -> al_vec(['body-too-large', "body too large", nil, ""]);
                                        false -> Br_1 = read_exact_body(Fd, Rest0, Cl, RdTmo),
                                        case (not (al_at(Br_1, 0) =:= ok)) of
                                            true -> al_vec(['bad-request', al_at(Br_1, 1), nil, ""]);
                                            false ->
                                                al_vec([
                                                    ok,
                                                    "",
                                                    hrec(#{':method' => Method, ':path' => Path, ':query' => Query, ':version' => Version, ':headers' => Headers, ':body' => al_at(Br_1, 1), ':fd' => Fd, ':keep-alive' => Ka, ':write-timeout-ms' => WrTmo}),
                                                    al_at(Br_1, 2)
                                                ])
                                        end
                                    end
                                end;
                                false -> al_vec([
                                    ok,
                                    "",
                                    hrec(#{':method' => Method, ':path' => Path, ':query' => Query, ':version' => Version, ':headers' => Headers, ':body' => "", ':fd' => Fd, ':keep-alive' => Ka, ':write-timeout-ms' => WrTmo}),
                                    Rest0
                                ])
                            end
                        end
                    end
                end
            end
    end.

%% Serves sequential HTTP/1.1 keep-alive requests on one accepted TCP connection. A 1xx handler response
%% ends it, or the peer would take the answer to its next pipelined request as this one's final response.
% local
% !caps: (!io !actors !dyn)
% -spec conn_serve_loop(integer(), string(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => integer()}, integer()) -> atom().
conn_serve_loop(Fd, Buf, Handler, Cfg, RemReqs) ->
    case (RemReqs =< 0) of
        true -> 'max-requests';
        false ->
            Rr = read_http_request(Fd, Buf, Cfg),
            Req0 = al_at(Rr, 2),
            case ((not (al_at(Rr, 0) =:= ok)) orelse (Req0 =:= nil orelse Req0 =:= [])) of
                true ->
                    Tag = al_at(Rr, 0),
                    WrTmo = maps:get(':write-timeout-ms', Cfg, nil),
                    case (Tag =:= 'too-large') of
                        true -> write_http_response(Fd, acr_http_text(431, "Request Header Fields Too Large"), nil, WrTmo, nil);
                        false -> case (Tag =:= 'body-too-large') of
                            true -> write_http_response(Fd, acr_http_text(413, "Content Too Large"), nil, WrTmo, nil);
                            false -> case (Tag =:= 'bad-request') of
                                true -> write_http_response(Fd, acr_http_text(400, "Bad Request"), nil, WrTmo, nil);
                                false -> nil
                            end
                        end
                    end,
                    Tag;
                false ->
                    Req1 = case (0 =:= 1) of
                        true -> req;
                        false -> Req0
                    end,
                    NextBuf = al_at(Rr, 3),
                    Ka = case al_truthy(maps:get(':keep-alive', Req1, nil)) of true -> (RemReqs > 1); false -> nil end,
                    Req = case (maps:get(':keep-alive', Req1, nil) =:= Ka) of
                        true -> Req1;
                        false -> al_put(Req1, ':keep-alive', Ka)
                    end,
                    WrTmo_1 = maps:get(':write-timeout-ms', Cfg, nil),
                    HeadP = (maps:get(':method', Req, nil) =:= "HEAD"),
                    Resp = case (0 =:= 1) of
                        true -> resp;
                        false -> Handler(Req)
                    end,
                    case (is_map(Resp) andalso al_truthy(maps:get(':streamed', Resp, nil))) of
                        true -> case (al_truthy(Ka) andalso al_truthy(maps:get(':keep-alive', Resp, nil))) of
                            true -> conn_serve_loop(Fd, NextBuf, Handler, Cfg, al_wrap((RemReqs - 1)));
                            false -> 'stream-done'
                        end;
                        false -> case is_map(Resp) of
                            true -> Ka2 = case al_truthy(Ka) of
                                true ->
                                    ((not al_truthy(status_interim_p(maps:get(':status', Resp, nil)))) andalso
                                        (not al_truthy(resp_closes_conn_p(Resp))));
                                false -> nil
                            end,
                            Wok = write_http_response(Fd, Resp, Ka2, WrTmo_1, HeadP),
                            case (al_truthy(Wok) andalso al_truthy(Ka2)) of
                                true -> conn_serve_loop(Fd, NextBuf, Handler, Cfg, al_wrap((RemReqs - 1)));
                                false -> done
                            end;
                            false -> write_http_response(Fd, acr_http_text(500, "Invalid Handler Response"), nil, WrTmo_1, nil),
                            'bad-resp'
                        end
                    end
            end
    end.

%% Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting.
% local
% !caps: (!io !actors !dyn)
% -spec conn_actor(integer(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => integer()}, pid()) -> atom().
conn_actor(Fd, Handler, Cfg, Reaper) ->
    conn_serve_loop(Fd, "", Handler, Cfg, maps:get(':max-keep-alive-requests', Cfg, nil)),
    acr_net:acr_tcp_close(Fd),
    (Reaper ! [closed, self()]),
    ok.

%% Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
%% and immediately closes any client fd whose connection actor crashed before normal cleanup.
% local
% !caps: (!io !actors !dyn)
% -spec conn_reaper_loop(fun((#{atom() => V}) -> #{atom() => W}), #{atom() => integer()}, pid(), #{pid() => integer()}) -> atom().
conn_reaper_loop(Handler, Cfg, ReaperSelf, Active) ->
    Msg = receive AlMsg_1 -> AlMsg_1 end,
    case (is_number(Msg) andalso (not is_float(Msg))) of
        true -> Cfd = Msg,
        Cpid = spawn(fun() -> al_apply(fun() -> conn_actor(Cfd, Handler, Cfg, ReaperSelf) end, nil) end),
        erlang:monitor(process, Cpid),
        conn_reaper_loop(Handler, Cfg, ReaperSelf, al_put(Active, Cpid, Cfd));
        false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= accept)) of
            true -> Cfd_1 = al_nth(1, Msg),
            Cpid_1 = spawn(fun() -> al_apply(fun() -> conn_actor(Cfd_1, Handler, Cfg, ReaperSelf) end, nil) end),
            erlang:monitor(process, Cpid_1),
            conn_reaper_loop(Handler, Cfg, ReaperSelf, al_put(Active, Cpid_1, Cfd_1));
            false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= closed)) of
                true -> Cpid_2 = al_nth(1, Msg),
                NextActive = case maps:is_key(Cpid_2, Active) of
                    true -> maps:remove(Cpid_2, Active);
                    false -> Active
                end,
                conn_reaper_loop(Handler, Cfg, ReaperSelf, NextActive);
                false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= down)) of
                    true -> Cpid_3 = al_nth(1, Msg),
                    Reason = al_nth(2, Msg),
                    case maps:is_key(Cpid_3, Active) of
                        true ->
                            case (not (Reason =:= normal)) of
                                true -> acr_net:acr_tcp_close(maps:get(Cpid_3, Active, nil));
                                false -> nil
                            end,
                            conn_reaper_loop(Handler, Cfg, ReaperSelf, maps:remove(Cpid_3, Active));
                        false -> conn_reaper_loop(Handler, Cfg, ReaperSelf, Active)
                    end;
                    false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= stop)) of
                        true -> (al_nth(1, Msg) ! ['reaper-stopped', ReaperSelf]),
                        stopped;
                        false -> conn_reaper_loop(Handler, Cfg, ReaperSelf, Active)
                    end
                end
            end
        end
    end.

%% Supervised TCP accept loop forwarding each accepted client fd to the connection reaper.
% local
% !caps: (!io !actors)
% -spec accept_loop_actor(integer(), pid(), integer()) -> atom().
accept_loop_actor(Lfd, Reaper, PollMs) ->
    Cfd = acr_net:acr_tcp_accept_opt(Lfd, PollMs),
    case (not (Cfd =:= nil orelse Cfd =:= [])) of
        true -> (Reaper ! Cfd);
        false -> nil
    end,
    accept_loop_actor(Lfd, Reaper, PollMs).

%% Binds, supervises and wires the server actors for acr-http-start, returning the handle map or nil.
% local
% !caps: (!io !actors !dyn)
% -spec http_start_impl(integer(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => U} | nil) -> #{atom() => X} | nil.
http_start_impl(Port, Handler, Opts) ->
    Lp = acr_net:acr_tcp_listen_opt(Port),
    case (Lp =:= nil orelse Lp =:= []) of
        true -> nil;
        false ->
            Lfd = al_car(Lp),
            BoundPort = al_cdr(Lp),
            Cfg = #{':read-timeout-ms' => opt_i64(Opts, ':read-timeout-ms', 15000), ':write-timeout-ms' => opt_i64(Opts, ':write-timeout-ms', 15000), ':max-header-bytes' => opt_i64(Opts, ':max-header-bytes', 65536), ':max-body-bytes' => opt_i64(Opts, ':max-body-bytes', 16777216), ':max-keep-alive-requests' => opt_i64(Opts, ':max-keep-alive-requests', 1000)},
            PollMs = opt_i64(Opts, ':accept-poll-ms', 200),
            Reaper = spawn(fun() -> al_apply(fun() -> conn_reaper_loop(Handler, Cfg, self(), #{}) end, nil) end),
            Specs = [['http-listener', fun accept_loop_actor/3, [Lfd, Reaper, PollMs]]],
            SupPid = acr_supervisor:start_supervisor_opts('one-for-one', Specs, 100, 60),
            _Ready = receive
                ['sup-ready', P, _] when (P =:= SupPid) -> ok
            after 5000 ->
                timeout
            end,
            hrec(#{':lfd' => Lfd, ':port' => BoundPort, ':sup' => SupPid, ':reaper' => Reaper})
    end.

%% Starts a supervised green-actor HTTP/1.1 server on port (0 for ephemeral 127.0.0.1 port) with opts map.
%% Returns a server handle map on success, or nil if binding fails (gradual result, like acr_net's compat API).
% !caps: (!io !actors !dyn)
% -spec acr_http_start(integer(), fun((#{atom() => V}) -> #{atom() => W}), #{atom() => U} | nil) -> R.
acr_http_start(Port, Handler, Opts) ->
    Srv = case (0 =:= 1) of
        true -> server;
        false -> http_start_impl(Port, Handler, Opts)
    end,
    Srv.

%% Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map.
% !caps: (!io !actors !dyn)
% -spec acr_http_listen(integer(), fun((#{atom() => V}) -> #{atom() => W})) -> R.
acr_http_listen(Port, Handler) ->
    acr_http_start(Port, Handler, #{}).

%% Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options.
% !caps: (!io !actors !dyn)
% -spec acr_http_serve(integer(), fun((#{atom() => V}) -> #{atom() => W})) -> R.
acr_http_serve(Port, Handler) ->
    acr_http_start(Port, Handler, #{}).

%% Returns the bound TCP port number of a running HTTP server handle.
% -spec acr_http_port(#{atom() => V}) -> integer().
acr_http_port(Handle) ->
    H = case (0 =:= 1) of
        true -> handle;
        false -> Handle
    end,
    maps:get(':port', H, nil).

%% Cleanly stops a running HTTP server: shuts down supervisor, closes listener socket, and stops reaper.
% !caps: (!io !actors)
% -spec acr_http_stop(#{atom() => V}) -> boolean().
acr_http_stop(Handle0) ->
    Handle = case (0 =:= 1) of
        true -> handle;
        false -> Handle0
    end,
    SupPid = maps:get(':sup', Handle, nil),
    Lfd = maps:get(':lfd', Handle, nil),
    Reaper = maps:get(':reaper', Handle, nil),
    Me = self(),
    (SupPid ! [stop, Me]),
    acr_net:acr_tcp_close(Lfd),
    receive
        ['sup-stopped', P] when (P =:= SupPid) -> ok
    after 5000 ->
        timeout
    end,
    (Reaper ! [stop, Me]),
    receive
        ['reaper-stopped', P_1] when (P_1 =:= Reaper) -> ok
    after 5000 ->
        timeout
    end,
    true.

%% Reads a final response body from buf then fd: none for HEAD/101/204/304, else chunked, Content-Length,
%% or until EOF. Returns #(ok body rest) or #(err msg "").
% local
% !caps: !io
% -spec read_response_body(integer(), string(), integer(), #{string() => string()}, string(), integer()) -> {atom(), string(), string()}.
read_response_body(Fd, Method, Status, Headers, Buf, TimeoutMs) ->
    Te = case maps:is_key("transfer-encoding", Headers) of
        true -> maps:get("transfer-encoding", Headers, nil);
        false -> ""
    end,
    case ((Method =:= "HEAD") orelse (Status =:= 101) orelse (Status =:= 204) orelse (Status =:= 304)) of
        true -> al_vec([ok, "", Buf]);
        false -> case ((al_len(Te) > 0) andalso al_truthy(str_contains_ci(Te, "chunked"))) of
            true -> read_chunked_loop(Fd, Buf, 16777216, TimeoutMs, 0, nil);
            false -> case maps:is_key("content-length", Headers) of
                true -> Cl = parse_nonneg_int(maps:get("content-length", Headers, nil)),
                case ((Cl < 0) orelse (Cl > 16777216)) of
                    true -> al_vec([err, "invalid content-length", ""]);
                    false -> read_exact_body(Fd, Buf, Cl, TimeoutMs)
                end;
                false -> case (al_len(Buf) > 0) of
                    true -> read_until_eof_loop(Fd, 16777216, TimeoutMs, al_len(Buf), [Buf]);
                    false -> read_until_eof_loop(Fd, 16777216, TimeoutMs, 0, nil)
                end
            end
        end
    end.

%% Reads the final HTTP/1.1 response from buf then fd, skipping up to remaining 1xx interim responses (100,
%% 103, ...) and keeping the bytes after each; 101 is final with no body. Returns the response map or nil.
% local
% !caps: !io
% -spec read_http_response(integer(), string(), integer(), string(), integer()) -> #{atom() => V} | nil.
read_http_response(Fd, Method, TimeoutMs, Buf, Remaining) ->
    Hr = read_header_block(Fd, Buf, 65536, TimeoutMs, 0),
    case (not (al_at(Hr, 0) =:= ok)) of
        true -> nil;
        false ->
            HdrBlock = al_at(Hr, 1),
            Rest0 = al_at(Hr, 2),
            Hblen = al_len(HdrBlock),
            FirstCrlf = string_find(HdrBlock, "\r\n", 0),
            Sline = case (FirstCrlf >= 0) of
                true -> al_sub(HdrBlock, 0, FirstCrlf);
                false -> HdrBlock
            end,
            HdrStart = case (FirstCrlf >= 0) of
                true -> al_wrap((FirstCrlf + 2));
                false -> Hblen
            end,
            Sl = parse_status_line(Sline),
            case (not (al_at(Sl, 0) =:= ok)) of
                true -> nil;
                false -> case ((al_at(Sl, 2) < 200) andalso (not (al_at(Sl, 2) =:= 101))) of
                    true -> case (Remaining > 0) of
                        true -> read_http_response(Fd, Method, TimeoutMs, Rest0, al_wrap((Remaining - 1)));
                        false -> nil
                    end;
                    false -> Status = al_at(Sl, 2),
                    Headers0 = parse_headers_loop(HdrBlock, HdrStart, Hblen, #{}, #{}, 0, nil),
                    Headers = case (Headers0 =:= nil orelse Headers0 =:= []) of
                        true -> #{};
                        false -> Headers0
                    end,
                    Br = read_response_body(Fd, Method, Status, Headers, Rest0, TimeoutMs),
                    case (al_at(Br, 0) =:= ok) of
                        true -> hrec(#{':status' => Status, ':reason' => al_at(Sl, 3), ':version' => al_at(Sl, 1), ':headers' => Headers, ':body' => al_at(Br, 1)});
                        false -> nil
                    end
                end
            end
    end.

%% Validates the request target and performs the request for acr-http-request, returning the response or nil.
% local
% !caps: !io
% -spec http_request_impl(string(), integer(), string(), string(), #{K => U} | nil, string(), integer()) -> #{atom() => V} | nil.
http_request_impl(Host, Port, Method, Path, Headers, Body, TimeoutMs) ->
    ReqPath = case (is_list(Path) andalso (al_len(Path) > 0)) of
        true -> Path;
        false -> "/"
    end,
    case (not (is_list(Method) andalso
        al_truthy(token_range_p(Method, 0, al_len(Method))) andalso
        al_truthy(wire_atom_p(ReqPath)) andalso
        al_truthy(wire_atom_p(Host)))) of
        true -> nil;
        false -> acr_http_send_request(Host, Port, Method, ReqPath, Headers, Body, TimeoutMs)
    end.

%% Performs an HTTP/1.1 request to host:port with method, path, headers map, body, and timeout-ms.
%% Supports Content-Length and Transfer-Encoding: chunked responses; returns response map or nil
%% (a gradual result, like acr_net's compat API, so callers keep using it without a nil check).
%% Returns nil without connecting when method is not a token or path/host hold SP, CTL, or DEL bytes,
%% so caller-supplied strings can never inject extra header lines or a second pipelined request.
% !caps: !io
% -spec acr_http_request(string(), integer(), string(), string(), #{K => U} | nil, string(), integer()) -> R.
acr_http_request(Host, Port, Method, Path, Headers, Body, TimeoutMs) ->
    Resp = case (0 =:= 1) of
        true -> resp;
        false -> http_request_impl(Host, Port, Method, Path, Headers, Body, TimeoutMs)
    end,
    Resp.

%% Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request.
% local
% !caps: !io
% -spec acr_http_send_request(string(), integer(), string(), string(), #{K => U} | nil, string(), integer()) -> #{atom() => V} | nil.
acr_http_send_request(Host, Port, Method, ReqPath, Headers, Body, TimeoutMs) ->
    Fd = acr_net:acr_tcp_connect_opt(Host, Port, TimeoutMs),
    case (Fd =:= nil orelse Fd =:= []) of
        true -> nil;
        false ->
            Hdrs = case is_map(Headers) of
                true -> Headers;
                false -> #{}
            end,
            ReqBody = case is_list(Body) of
                true -> Body;
                false -> ""
            end,
            ReqLine = (Method ++ " " ++ ReqPath ++ " HTTP/1.1\r\n"),
            Ft = format_headers_tracked(Hdrs, maps:keys(Hdrs), [ReqLine], nil, nil, nil, nil, true, nil),
            H1 = al_at(Ft, 0),
            HasCl = al_at(Ft, 1),
            HasConn = al_at(Ft, 2),
            HasTe = al_at(Ft, 3),
            HasHost = al_at(Ft, 4),
            H2 = case al_truthy(HasHost) of
                true -> H1;
                false -> al_cons(("Host: " ++ Host ++ ":" ++ al_str(Port) ++ "\r\n"), H1)
            end,
            H3 = case al_truthy(HasConn) of
                true -> H2;
                false -> al_cons("Connection: close\r\n", H2)
            end,
            H4 = case (al_truthy(HasCl) orelse
                al_truthy(HasTe) orelse
                ((al_len(ReqBody) =:= 0) andalso ((Method =:= "GET") orelse (Method =:= "HEAD")))) of
                true -> H3;
                false -> al_cons(("Content-Length: " ++ al_str(al_len(ReqBody)) ++ "\r\n"), H3)
            end,
            Parts = case (al_len(ReqBody) > 0) of
                true -> [ReqBody | al_cons("\r\n", H4)];
                false -> al_cons("\r\n", H4)
            end,
            Wire = bytes_concat(lists:reverse(Parts)),
            Nw = acr_net:acr_tcp_write_opt(Fd, Wire, TimeoutMs),
            case ((Nw =:= nil orelse Nw =:= []) orelse (not (Nw =:= al_len(Wire)))) of
                true ->
                    acr_net:acr_tcp_close(Fd),
                    nil;
                false ->
                    Resp = read_http_response(Fd, Method, TimeoutMs, "", 16),
                    acr_net:acr_tcp_close(Fd),
                    Resp
            end
    end.

%% Convenience HTTP/1.1 GET client returning response map or nil on error.
% !caps: !io
% -spec acr_http_get(string(), integer(), string()) -> R.
acr_http_get(Host, Port, Path) ->
    acr_http_request(Host, Port, "GET", Path, #{}, "", 10000).

%% Convenience HTTP/1.1 POST client returning response map or nil on error.
% !caps: !io
% -spec acr_http_post(string(), integer(), string(), #{K => U} | nil, string()) -> R.
acr_http_post(Host, Port, Path, Headers, Body) ->
    acr_http_request(Host, Port, "POST", Path, Headers, Body, 10000).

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

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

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

