% [Alien pure view (erlang) | 6 fns, 1 structs | 4 effectful]
% effects: sys-exec=1, spawn=1
-module(alien_mod).
-export([run_server/2, run_client/1, spawn_server/4, demo/0]).
-export_type([payloadvec/0]).

%% TCP port number used for local loopback actor node communication.
%% -type port() :: integer().

%% Integer vector payload transmitted inside TCP actor request messages.
-type payloadvec() :: list(integer()).

%% Message protocol ADT exchanged between the TCP server and client actor nodes.
%% -type tcpmsg() :: {tcpreq, any(), payloadvec()} | {tcpok, atom(), any(), integer()}.

%% Pure 0-tag helpers
%% Guards server handling by accepting only exact integers (rejecting f64) paired with a vector payload.
% local
% -spec valid_tcp_req_p(any(), any()) -> boolean().
valid_tcp_req_p(N, Vals) ->
    (is_number(N) andalso
        (not is_float(N)) andalso
        (is_tuple(Vals) andalso element(1, Vals) =:= al_vec)).

%% Builds the TcpOk reply carrying twice the received integer and the vector's element count.
% local
% -spec build_tcp_reply(any(), payloadvec()) -> tcpmsg().
build_tcp_reply(N, Vals) ->
    {tcpok, 'tcp-actors-ok', (N * 2), al_len(Vals)}.

%% TCP / Actor shell functions
%% Listens as node 1, validates one TcpReq within 2 seconds, connects to node 2, and replies with TcpOk.
% !caps: (!actors !net)
% -spec run_server(port(), port()) -> any().
run_server(ServerPort, ClientPort) ->
    node_listen(1, ServerPort),
    receive
        {tcpreq, N, Vals} ->
            case al_truthy(valid_tcp_req_p(N, Vals)) of
                true -> node_connect(2, "127.0.0.1", ClientPort),
            (make_pid(2, 1) ! build_tcp_reply(N, Vals));
                false -> error("Invalid actor request")
            end;
        _ -> error("Invalid actor request")
    after 2000 ->
        error("Actor server timed out")
    end.

%% Connects to node 1, sends a BigInt + vector TcpReq, and awaits the matching TcpOk within 2 seconds.
% !caps: (!actors !net)
% -spec run_client(port()) -> list(any()).
run_client(ServerPort) ->
    node_connect(1, "127.0.0.1", ServerPort),
    (make_pid(1, 1) ! {tcpreq, 1000000000000000000000000000000, al_vec([10, 20, 30, 40])}),
    receive
        {tcpok, Tag, Doubled, Count} when (Tag =:= 'tcp-actors-ok') -> [Tag, Doubled, Count]
    after 2000 ->
        error("Actor client timed out")
    end.

%% Background actor that re-execs this binary with --call run-server and forwards its exit tuple.
% !caps: (!actors !exec)
% -spec spawn_server(pid(), string(), port(), port()) -> any().
spawn_server(Parent, Program, ServerPort, ClientPort) ->
    (Parent ! sys_exec(
    [
        Program,
        "--call",
        "run-server",
        "--args",
        ("(" ++ al_str(ServerPort) ++ " " ++ al_str(ClientPort) ++ ")")
    ],
    ""
)).

%% Picks a local port pair, listens as node 2, spawns the server process, and verifies the client round-trip.
% !caps: (!io !net !exec !actors)
demo() ->
    Now = sys_time_ns(),
    ServerPort = (22000 + al_mod(al_div(Now, 1000), 10000)),
    ClientPort = (ServerPort + 1),
    _ = node_listen(2, ClientPort),
    Parent = self(),
    Program = al_list_head_or(sys_argv(), ""),
    _Worker = spawn(fun() -> spawn_server(Parent, Program, ServerPort, ClientPort) end),
    EarlyExit = receive
        [Rc, _Out, _Err] -> error(("Actor server exited early with code " ++ al_str(Rc)))
    after 200 ->
        nil
    end,
    Result = case al_truthy(EarlyExit) of
        true -> EarlyExit;
        false -> run_client(ServerPort)
    end,
    ServerRc = receive
        [Rc_1, _Out_1, _Err_1] -> Rc_1
    after 2000 ->
        -1
    end,
    case ((is_list(Result) andalso Result =/= []) andalso
        (al_car(Result) =:= 'tcp-actors-ok') andalso
        (ServerRc == 0)) of
        true -> Result;
        false -> error("Actor exchange did not complete")
    end.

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

al_vec(Xs) -> {al_vec, Xs}.

al_list_head_or(nil, D) -> D;
al_list_head_or([], D) -> D;
al_list_head_or([H | _], _) -> H;
al_list_head_or(_, _) -> erlang:error(badarg).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_car([H | _]) -> H;
al_car(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

