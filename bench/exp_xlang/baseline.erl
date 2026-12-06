%% OTP standard library comparator for the synthetic benchmark corpus.
-module(baseline).
-export([main/0]).

main() ->
    [Work, Source | Target] = init:get_plain_arguments(),
    {ok, Input} = file:read_file(Source),
    {Payload, Compressed} = execute(Work, Input),
    Output = iolist_to_binary(Payload),
    case Target of
        [File] -> ok = file:write_file(File, Output);
        [] ->
            N = byte_size(Output),
            Sample = << <<(binary:at(Output, I * (N - 1) div 63))>> || I <- lists:seq(0, 63) >>,
            io:format("~B:~s ~B~n", [N, hex(Sample), Compressed])
    end,
    halt().

hex(Data) -> string:lowercase(binary:encode_hex(Data)).

execute("json", Input) -> {json:encode(json:decode(Input), fun json_value/2), 0};
execute("regex", Input) ->
    Patterns = ["literalneedle", "status=(WARN|ERR)", "trace=[A-Z]{2}[0-9]{4}:done"],
    {[regex_spans(Input, P) || P <- Patterns], 0};
execute("sha256", Input) -> {hex(crypto:hash(sha256, Input)), 0};
execute("hmac", Input) -> {hex(crypto:mac(hmac, sha256, <<"synthetic benchmark key">>, Input)), 0};
execute("base64", Input) ->
    Encoded = base64:encode(Input),
    Input = base64:decode(Encoded),
    {Encoded, 0};
execute("deflate", Input) ->
    Z = zlib:open(),
    try
        ok = zlib:deflateInit(Z, 1, deflated, -15, 8, default),
        Packed = zlib:deflate(Z, Input, finish),
        ok = zlib:deflateEnd(Z),
        ok = zlib:inflateInit(Z, -15),
        Decoded = zlib:inflate(Z, Packed),
        ok = zlib:inflateEnd(Z),
        {Decoded, iolist_size(Packed)}
    after zlib:close(Z)
    end;
execute("url", Input) ->
    Lines = binary:split(Input, <<"\n">>, [global, trim]),
    {[url_line(Line) || Line <- Lines], 0}.

%% Supply sorted object keys for the canonical cross-language JSON encoding.
json_value(Value, Encode) when is_map(Value) ->
    json:encode_key_value_list(lists:sort(maps:to_list(Value)), Encode);
json_value(Value, Encode) -> json:encode_value(Value, Encode).

regex_spans(Input, Pattern) ->
    {match, Matches} = re:run(Input, Pattern, [global, {capture, first, index}]),
    [[[integer_to_binary(A), $:, integer_to_binary(A + Count), $\n] || [{A, Count}] <- Matches], $|].

url_line(Line) ->
    [Base, Ref] = binary:split(Line, <<"\t">>),
    [uri_string:resolve(Ref, Base), $\n].
