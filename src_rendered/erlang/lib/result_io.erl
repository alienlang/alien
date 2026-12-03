% [Alien pure view (erlang) | 4 fns, 0 structs | 4 effectful]
% effects: sys-exec=1, io=1
-module(result_io).
-export([try_read_file/1, try_mmap_file/1, try_write_file/2, try_sys_exec/2]).

% module result_io

%% Captures runtime errors from a thunk into Result; expanded directly over xa-try so inline
%% effectful lambdas check against caller caps without creating escaping effectful closures.
% @macro
try_result(Thunk) ->
    ['from-try', ['xa-try', Thunk]].

%% Reads a file into Ok string content or Err message without aborting on I/O failure.
% !caps: (!fs-ro !try)
% -spec try_read_file(string()) -> result(string(), string()).
try_read_file(Path) ->
    from_try(al_try(fun() -> read_file(Path) end)).

%% Memory-maps a file read-only into Ok string content or Err message on failure.
% !caps: (!fs-ro !try)
% -spec try_mmap_file(string()) -> result(string(), string()).
try_mmap_file(Path) ->
    from_try(al_try(fun() -> mmap_file(Path) end)).

%% Writes string data to a file, returning Ok t on success or Err message on I/O failure.
% !caps: (!fs-rw !try)
% -spec try_write_file(string(), string()) -> result(boolean(), string()).
try_write_file(Path, Data) ->
    from_try(al_try(fun() -> write_file(Path, Data) end)).

%% Executes an external command, returning Ok (exit-code stdout stderr) or Err on spawn/arg failure.
% !caps: (!exec !try)
% -spec try_sys_exec(list(string()), string()) -> result(list(), string()).
try_sys_exec(Argv, StdinStr) ->
    from_try(al_try(fun() -> sys_exec(Argv, StdinStr) end)).

%% Alien semantics helpers

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

