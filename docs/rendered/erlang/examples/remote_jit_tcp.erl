% [Alien pure view (erlang) | 19 fns, 1 structs | 12 effectful]
% effects: sys-exec=4, xa-jit-call=1, spawn=1
-module(alien_mod).
-export([srv_loop/0, run_server/2, run_client/2, spawn_srv/5, demo/1]).
-export_type([astworkitem/0, astworkstack/0, payloadmap/0, jitpid/0, execresult/0, execpid/0]).

%% TCP port number used for local loopback actor node communication.
%% -type port() :: integer().

%% Iterative AST-validator worklist item pairing a subexpression with its nesting depth.
-type astworkitem() :: {any(), integer()}.

%% Explicit stack of pending `AstWorkItem` nodes for bounded AST validation.
-type astworkstack() :: list(astworkitem()).

%% Symbol-keyed map holding untrusted remote request arguments.
-type payloadmap() :: #{atom() => any()}.

%% Message protocol ADT exchanged between remote JIT TCP client and sandboxed server nodes.
%% The code/payload/ans fields stay gradual any: they carry untrusted remote ASTs and sandbox results that
%% no type describes, so this file is deliberately not `--strict-types` clean. The arbitrary-precision
%% integers it also carries would now fit the exact `int` type, but the AST and result fields would not.
%% -type jitmsg() :: {jitreq, jitpid(), port(), list(any()), string(), payloadmap()} | {jitresp, atom(), jitpid(), any()} | {jitbye}.

%% Handle to a node speaking the JitMsg protocol, making every request and reply send statically checked.
-type jitpid() :: pid().

%% sys-exec reply list: the server exit code followed by its captured stdout and stderr.
-type execresult() :: list(integer() | string()).

%% Handle to the actor collecting the launched server's ExecResult.
-type execpid() :: pid().

%% Pure 0-tag helpers
%% Pushes vector elements paired with depth d as (tuple any i64) onto the traversal stack for ast-bounded-loop.
% local
% -spec ast_push_vec(list(), integer(), integer(), integer(), astworkstack()) -> astworkstack().
ast_push_vec(V, I, N, D, Stk) ->
    case (I >= N) of
        true -> Stk;
        false -> ast_push_vec(V, al_wrap((I + 1)), N, D, al_cons(al_vec([al_at(V, I), D]), Stk))
    end.

%% Iterative worklist validator rejecting remote ASTs exceeding node budget, nesting depth, or 64 KiB strings.
% local
% -spec ast_bounded_loop(astworkstack(), integer(), integer()) -> boolean().
ast_bounded_loop(Stk, Rem, MaxDepth) ->
    case (Rem < 0) of
        true -> nil;
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> true;
            false -> Item = al_car(Stk),
            Rest = al_cdr(Stk),
            Node = al_at(Item, 0),
            D = al_at(Item, 1),
            case (D > MaxDepth) of
                true -> nil;
                false -> case (is_list(Node) andalso Node =/= []) of
                    true -> ast_bounded_loop(
                        [al_vec([al_car(Node), al_wrap((D + 1))]) | al_cons(al_vec([al_cdr(Node), D]), Rest)],
                        al_wrap((Rem - 1)),
                        MaxDepth
                    );
                    false -> case (is_tuple(Node) andalso element(1, Node) =:= al_vec) of
                        true -> N = al_len(Node),
                        case (N > Rem) of
                            true -> nil;
                            false -> ast_bounded_loop(ast_push_vec(Node, 0, N, al_wrap((D + 1)), Rest), al_wrap((Rem - 1)), MaxDepth)
                        end;
                        false -> case is_list(Node) of
                            true -> case (al_len(Node) > 65536) of
                                true -> nil;
                                false -> ast_bounded_loop(Rest, al_wrap((Rem - 1)), MaxDepth)
                            end;
                            false -> ast_bounded_loop(Rest, al_wrap((Rem - 1)), MaxDepth)
                        end
                    end
                end
            end
        end
    end.

%% Checks that an untrusted remote AST obeys strict node-count, depth, and string-length bounds.
% local
% -spec ast_bounded_p(any(), integer(), integer()) -> boolean().
ast_bounded_p(Form, MaxNodes, MaxDepth) ->
    ast_bounded_loop([al_vec([Form, 0])], MaxNodes, MaxDepth).

%% Validates incoming JitReq fields (unprivileged reply port, bounded AST, and entry name <= 128 bytes)
%% so malformed requests are dropped before reaching the JIT sandbox. Parameters stay gradual on purpose:
%% a peer can put any value on the wire (field guards run at construction, not on receive), so an annotation
%% here would trap where this returns nil. `fixnump` proves the 61-bit range before the `fx` port comparisons.
% local
% -spec valid_req_fields_p(any(), any(), any(), any()) -> boolean().
valid_req_fields_p(ReplyPid, ReplyPort, Code, FnName) ->
    case is_pid(ReplyPid) of
        true ->
            case al_truthy(fixnump(ReplyPort)) of
                true ->
                    case (ReplyPort >= 1024) of
                        true ->
                            case (ReplyPort =< 65535) of
                                true ->
                                    case (is_list(Code) andalso Code =/= []) of
                                        true ->
                                            case al_truthy(ast_bounded_p(Code, 4096, 64)) of
                                                true ->
                                                    (is_list(FnName) andalso (al_len(FnName) > 0) andalso (al_len(FnName) =< 128));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Strips trailing CR/LF characters from sys-exec stdout strings such as mktemp paths and ports.
% local
% -spec rstrip_nl_loop(string(), integer()) -> string().
rstrip_nl_loop(S, End) ->
    case (End =< 0) of
        true -> "";
        false ->
            Cc = al_at(S, al_wrap((End - 1))),
            case ((Cc =:= 10) orelse (Cc =:= 13)) of
                true -> rstrip_nl_loop(S, al_wrap((End - 1)));
                false -> al_sub(S, 0, End)
            end
    end.

%% Returns a distinct (server-port, client-port) pair as multiple return values in 20000..31999.
% local
% -spec parse_port_pair(port(), port()) -> {port(), port()}.
parse_port_pair(P1, P2Raw) ->
    {values, P1, case (P2Raw =:= P1) of
    true ->
        case (P1 < 31999) of
            true -> al_wrap((P1 + 1));
            false -> 20000
        end;
    false -> P2Raw
end}.

%% Server & Client shell functions with explicit minimal effect tags
%% Receives validated JitReq messages, executes their AST inside a zero-cap sandbox (1 MiB / 100k steps),
%% and replies with JitResp until JitBye or a 5-second idle timeout.
% !caps: (!actors !net !jit !try)
srv_loop() ->
    receive
        {jitbye} -> bye;
        {jitreq, ReplyPid, ReplyPort, Code, FnName, Payload} ->
            case al_truthy(valid_req_fields_p(ReplyPid, ReplyPort, Code, FnName)) of
                true -> SbRes = xa_jit_sandbox(Code, FnName, [Payload], "none", 1048576, 100000),
            JitAns = case ((is_tuple(SbRes) andalso element(1, SbRes) =:= al_vec) andalso (al_at(SbRes, 0) =:= ok)) of
                true -> al_at(SbRes, 1);
                false -> ['sandbox-err', SbRes]
            end,
            al_try(fun() -> node_connect(2, "127.0.0.1", ReplyPort),
    (ReplyPid ! {jitresp, 'remote-jit-ok', self(), JitAns}) end),
            srv_loop();
                false -> srv_loop()
            end;
        _ -> srv_loop()
    after 5000 ->
        timeout
    end.

%% Starts the authenticated server, then publishes readiness before entering the sandboxed JIT loop.
% !caps: (!actors !net !jit !try !fs)
% -spec run_server(port(), string()) -> any().
run_server(Port, Ready) ->
    node_listen(1, Port),
    write_file(Ready, "ready"),
    srv_loop().

%% Connects to node 1, ships a sample AST and payload in JitReq, awaits JitResp, and sends JitBye.
% !caps: (!actors !net)
% -spec run_client(port(), port()) -> list(any()).
run_client(SrvPort, CliPort) ->
    node_connect(1, "127.0.0.1", SrvPort),
    RemoteMain = make_pid(1, 1),
    Code = [
        [
            def,
            'agent-task',
            [m],
            [list, [get, m, [quote, kind]], ['*', [get, m, [quote, n]], 2], [len, [get, m, [quote, v]]]]
        ]
    ],
    M = #{kind => 'shipped-ast', n => 1000000000000000000000000000000, v => al_vec([10, 20, 30, 40])},
    _S = (RemoteMain ! {jitreq, self(), CliPort, Code, "agent-task", M}),
    Ans = receive
        {jitresp, Tag, Worker, Res} -> [Tag, Worker, Res]
    after 5000 ->
        error("Remote JIT client timed out")
    end,
    (RemoteMain ! {jitbye}),
    Ans.

%% Launches the separate JIT server process and reports its exit tuple to the parent.
% !caps: (!actors !exec)
% -spec spawn_srv(execpid(), string(), string(), port(), string()) -> any().
spawn_srv(Parent, Comp, SrvLp, Port, Ready) ->
    (Parent ! sys_exec(
    [Comp, "--jit-aln", SrvLp, "--call", "run-server", "--args", format_sexp([Port, Ready])],
    ""
)).

%% Waits for the server's readiness marker, or reports early server exit or a bounded startup timeout.
% local
% !caps: (!actors !io !fs-ro !try)
% -spec wait_srv_ready(string(), integer()) -> any().
wait_srv_ready(Ready, Deadline) ->
    case (not al_null(sys_lstat(Ready))) of
        true -> true;
        false -> case (sys_time_ns() >= Deadline) of
            true -> error("remote JIT server did not become ready within 10 seconds");
            false -> receive
                [Rc, _Out, Err] -> server_exit_error(Rc, Err)
            after 20 ->
                wait_srv_ready(Ready, Deadline)
            end
        end
    end.

%% Attempts to create a private 0700 temp directory (umask 077), returning nil on failure.
% local
% !caps: !exec
% -spec try_mk_priv_dir() -> string() | nil.
try_mk_priv_dir() ->
    Ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/alien_tcp_srv.XXXXXXXX\""
        ],
        ""
    ),
    Rc = al_nth(0, Ex),
    Td = rstrip_nl_loop(al_nth(1, Ex), al_len(al_nth(1, Ex))),
    case ((Rc =:= 0) andalso (al_len(Td) > 0) andalso (al_at(Td, 0) =:= 47)) of
        true -> Td;
        false -> nil
    end.

%% Creates a private 0700 temp directory for staging the server script, narrowing (? str) or erroring.
% local
% !caps: !exec
% -spec mk_priv_dir() -> string().
mk_priv_dir() ->
    Td = try_mk_priv_dir(),
    case (not (Td =:= nil orelse Td =:= [])) of
        true -> Td;
        false -> error("failed to create private temp dir")
    end.

%% Draws a random port in 20000..31999 from the kernel CSPRNG, returning nil on command failure.
% local
% !caps: !exec
% -spec try_random_port() -> port() | nil.
try_random_port() ->
    R = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; echo $((20000 + $(od -An -N2 -tu2 /dev/urandom | tr -d ' ') % 12000))"
        ],
        ""
    ),
    Out = rstrip_nl_loop(al_nth(1, R), al_len(al_nth(1, R))),
    case ((al_nth(0, R) =:= 0) andalso (al_len(Out) > 0)) of
        true -> al_int(Out);
        false -> nil
    end.

%% Random port in 20000..31999 from the kernel CSPRNG, narrowing (? Port) or erroring.
% local
% !caps: !exec
% -spec random_port() -> port().
random_port() ->
    P = try_random_port(),
    case (not (P =:= nil orelse P =:= [])) of
        true -> P;
        false -> error("no random port")
    end.

%% Report the launched server's exit status and stderr instead of a backend-specific client error.
% local
% -spec server_exit_error(integer(), string()) -> any().
server_exit_error(Rc, Err) ->
    error(("Remote JIT server exited (rc=" ++ al_str(Rc) ++ "): " ++ Err)).

%% Invokes a client callback against server and client ports while tracking its static effect set.
% local
% !caps: (!actors !net)
% -spec run_client_fn(fun((port(), port()) -> list(any())), port(), port()) -> list(any()).
run_client_fn(F, P1, P2) ->
    F(P1, P2).

%% Runs the client only after the staged server has bound the listener, reporting early server exits cleanly.
% local
% !caps: (!actors !io !net !fs !exec !try)
% -spec run_demo(string(), string(), port(), port()) -> list(any()).
run_demo(CompilerBin, Td, P1, P2) ->
    SrvLp = (Td ++ "/srv.aln"),
    Ready = (Td ++ "/ready"),
    _W = bytes_write_file(read_file("examples/remote_jit_tcp.aln"), SrvLp, 384),
    _L = node_listen(2, P2),
    _Bg = spawn(fun() -> spawn_srv(self(), CompilerBin, SrvLp, P1, Ready) end),
    _Wait = wait_srv_ready(Ready, (sys_time_ns() + 10000000000)),
    Attempt = al_try(fun() -> run_client_fn(fun(Sp, Cp) -> run_client(Sp, Cp) end, P1, P2) end),
    receive
        [Rc, _Out, Err] -> case (Rc =:= 0) of
            true -> nil;
            false -> server_exit_error(Rc, Err)
        end
    after 2000 ->
        nil
    end,
    case (al_at(Attempt, 0) =:= ok) of
        true -> al_at(Attempt, 1);
        false -> error(al_at(Attempt, 1))
    end.

%% Orchestrates the two-process demo and removes its private staging directory on success or error.
% !caps: (!actors !io !net !fs !exec !try)
% -spec demo(string()) -> list(any()).
demo(CompilerBin) ->
    {values, P1, P2} = parse_port_pair(random_port(), random_port()),
    Td = mk_priv_dir(),
    Res = al_try(fun() -> run_demo(CompilerBin, Td, P1, P2) end),
    Cleanup = sys_exec(["/bin/rm", "-rf", "--", Td], ""),
    case (not (al_at(Res, 0) =:= ok)) of
        true -> error(al_at(Res, 1));
        false -> case (not (al_car(Cleanup) =:= 0)) of
            true -> error(("Could not remove remote JIT scratch directory: " ++ Td));
            false -> al_at(Res, 1)
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_str({'$al_nf', pos_inf}) -> "inf";
al_str({'$al_nf', neg_inf}) -> "-inf";
al_str({'$al_nf', nan}) -> "nan";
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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

