% [Alien pure view (erlang) | 9 fns, 1 structs | 7 effectful]
% effects: sys-exec=1, spawn=1
-module(alien_mod).
-export([run_server/2, run_client/1, spawn_server/4, demo_with_server/1, demo/0]).
-export_type([payloadvec/0, tcpreplytuple/0, tcpreplylist/0, tcppid/0, execresult/0, execpid/0]).

%% Valid TCP port number (1..65535) used for local loopback actor node communication.
% refine p: (and (>= p 1) (<= p 65535))
%% -type port() :: integer().

%% Closed singleton reply tag carried by verified TcpOk messages.
%% -type tcpoktag() :: tcp_actors_ok.

%% Integer vector payload transmitted inside TCP actor request messages.
-type payloadvec() :: list(integer()).

%% Reply fields carry the doubled value as an exact `int`, which no 61-bit `i64` guard would admit.
-type tcpreplytuple() :: {atom(), integer(), integer()}.

%% Demo result list of the TcpOk fields. `(or sym int)` closes the union only because `int` is exact at
%% every width: the same union over `i64` would reject the BigInt this exchange carries.
-type tcpreplylist() :: list(atom() | integer()).

%% Message protocol ADT exchanged between the TCP server and client actor nodes.
%% The n/doubled payloads are exact `int`: the wire carries arbitrary-precision integers that an
%% i64 guard, and therefore any closed union over i64, would reject.
%% -type tcpmsg() :: {tcpreq, integer(), payloadvec()} | {tcpok, tcpoktag(), integer(), integer()}.

%% Handle to a peer actor node speaking the TcpMsg protocol, making every send statically checked.
-type tcppid() :: pid().

%% sys-exec reply list: the child exit code followed by its captured stdout and stderr.
-type execresult() :: list(integer() | string()).

%% Handle to the actor collecting the launched server's ExecResult.
-type execpid() :: pid().

%% Pure 0-tag helpers
%% Builds the TcpOk reply carrying twice the received integer and the vector's element count.
% local
% -spec build_tcp_reply(integer(), payloadvec()) -> tcpmsg().
build_tcp_reply(N, Vals) ->
    {tcpok, 'tcp-actors-ok', (N * 2), al_len(Vals)}.

%% Derives an adjacent (server-port, client-port) pair from a monotonic nanosecond timestamp.
% local
% -spec choose_ports(integer()) -> {port(), port()}.
choose_ports(Now) ->
    ServerPort = (22000 + al_mod(al_div(Now, 1000), 10000)),
    {values, ServerPort, (ServerPort + 1)}.

%% TCP / Actor shell functions
%% Listens as node 1, validates one TcpReq within 2 seconds, connects to node 2, and replies with TcpOk.
%% The shape test is inline rather than a typed helper: a peer can put any value on the wire (field guards
%% run at construction, not on receive), so a helper's `int` parameter guard would trap where this drops.
% !caps: (!actors !net)
% -spec run_server(port(), port()) -> boolean().
run_server(ServerPort, ClientPort) ->
    node_listen(1, ServerPort),
    receive
        {tcpreq, N, Vals} when (is_number(N) andalso (not (is_float(N) orelse (is_tuple(N) andalso tuple_size(N) =:= 2 andalso element(1, N) =:= '$al_nf' andalso (element(2, N) =:= pos_inf orelse element(2, N) =:= neg_inf orelse element(2, N) =:= nan)))) andalso (is_tuple(Vals) andalso element(1, Vals) =:= al_vec)) -> node_connect(2, "127.0.0.1", ClientPort),
        Peer = make_pid(2, 1),
        (Peer ! build_tcp_reply(N, Vals)),
        true;
        _ -> error("Invalid actor request")
    after 2000 ->
        error("Actor server timed out")
    end.

%% Connects to node 1, sends a BigInt + vector TcpReq, and returns the verified TcpOk fields as a tuple.
% !caps: (!actors !net)
% -spec run_client(port()) -> tcpreplytuple().
run_client(ServerPort) ->
    node_connect(1, "127.0.0.1", ServerPort),
    begin
        Server = make_pid(1, 1),
        (Server ! {tcpreq, 1000000000000000000000000000000, al_vec([10, 20, 30, 40])})
    end,
    receive
        {tcpok, Tag, Doubled, Count} when (Tag =:= 'tcp-actors-ok') -> al_vec([Tag, Doubled, Count])
    after 2000 ->
        error("Actor client timed out")
    end.

%% Waits up to timeout-ms for the background server actor exit code, returning nil on timeout.
% local
% !caps: !actors
% -spec await_server_exit(integer()) -> integer() | nil.
await_server_exit(TimeoutMs) ->
    receive
        [Rc, _Out, _Err] -> Rc
    after TimeoutMs ->
        nil
    end.

%% Invokes an effect-annotated client runner against server-port without requiring !dyn.
% local
% !caps: (!actors !net)
% -spec call_client(fun((port()) -> tcpreplytuple()), port()) -> tcpreplytuple().
call_client(F, ServerPort) ->
    F(ServerPort).

%% Background actor that launches a server command and forwards its exit tuple.
% !caps: (!actors !exec)
% -spec spawn_server(execpid(), list(string()), port(), port()) -> boolean().
spawn_server(Parent, Argv, ServerPort, ClientPort) ->
    (Parent ! sys_exec(
    (Argv ++ ["--call", "run-server", "--args", ("(" ++ al_str(ServerPort) ++ " " ++ al_str(ClientPort) ++ ")")]),
    ""
)),
    true.

%% Runs the loopback exchange with either a compiled server or an evaluator command prefix.
% !caps: (!io !net !exec !actors)
% -spec demo_with_server(list(string())) -> tcpreplylist().
demo_with_server(Argv) ->
    {values, ServerPort, ClientPort} = choose_ports(sys_time_ns()),
    _ = node_listen(2, ClientPort),
    Parent = self(),
    _Worker = spawn(fun() -> spawn_server(Parent, Argv, ServerPort, ClientPort) end),
    EarlyRc = await_server_exit(200),
    case (not (EarlyRc =:= nil orelse EarlyRc =:= [])) of
        true -> error(("Actor server exited early with code " ++ al_str(EarlyRc)));
        false ->
            Reply = call_client(fun(P) -> run_client(P) end, ServerPort),
            ServerRc = await_server_exit(2000),
            case ((al_at(Reply, 0) =:= 'tcp-actors-ok') andalso
                (not (ServerRc =:= nil orelse ServerRc =:= [])) andalso
                (ServerRc == 0)) of
                true -> [al_at(Reply, 0), al_at(Reply, 1), al_at(Reply, 2)];
                false -> error("Actor exchange did not complete")
            end
    end.

%% Re-executes the current native program as the server, preserving the default demo entry point.
% !caps: (!io !net !exec !actors)
% -spec demo() -> tcpreplylist().
demo() ->
    demo_with_server([al_list_head_or(sys_argv(), "")]).

%% Alien semantics helpers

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

al_list_head_or(nil, D) -> D;
al_list_head_or([], D) -> D;
al_list_head_or([H | _], _) -> H;
al_list_head_or(_, _) -> erlang:error(badarg).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_str({'$al_nf', pos_inf}) -> "inf";
al_str({'$al_nf', neg_inf}) -> "-inf";
al_str({'$al_nf', nan}) -> "nan";
al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

