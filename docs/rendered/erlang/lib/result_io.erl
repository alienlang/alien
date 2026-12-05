% [Alien pure view (erlang) | 1 fns, 0 structs | 1 effectful]
% effects: sys-exec=1, io=1
-module(result_io).
-export([try_result/1]).

% module result_io

%% Captures runtime errors from a 0-argument thunk into Result, propagating the thunk's effects without !dyn.
% !caps: (!try !e)
% -spec try_result(fun(() -> A)) -> result(A, string()).
try_result(Thunk) ->
    from_try(al_try(fun() -> Thunk() end)).

%% Reads a file into Ok string content or Err message without aborting on I/O failure (caller needs !fs-ro !try);
%% the typed bindings keep the old function's `(str) -> (Result str str)` static checks.
% @macro
try_read_file(Path) ->
    ['let', [[['rio-path#', str], Path]], ['let', [[['rio-res#', [result, str, str]], ['from-try', ['xa-try', [lambda, nil, '->', str, ['read-file', 'rio-path#']]]]]], 'rio-res#']].

%% Reads a GC-managed mmap-file snapshot into Ok string content or Err message on failure (caller needs !fs-ro !try).
% @macro
try_mmap_file(Path) ->
    ['let', [[['rio-path#', str], Path]], ['let', [[['rio-res#', [result, str, str]], ['from-try', ['xa-try', [lambda, nil, '->', str, ['mmap-file', 'rio-path#']]]]]], 'rio-res#']].

%% Writes string data to a file, returning Ok t on success or Err message on I/O failure (caller needs !fs-rw !try).
% @macro
try_write_file(Path, Data) ->
    ['let', [[['rio-path#', str], Path], [['rio-data#', str], Data]], ['let', [[['rio-res#', [result, bool, str]], ['from-try', ['xa-try', [lambda, nil, '->', bool, ['write-file', 'rio-path#', 'rio-data#']]]]]], 'rio-res#']].

%% Executes an external command and wraps its (exit-code stdout stderr) in Ok, even for a nonzero
%% exit status (including 127 on failed execve). Returns Err only when sys-exec raises (!exec !try).
% @macro
try_sys_exec(Argv, StdinStr) ->
    ['let', [[['rio-argv#', [list, str]], Argv], [['rio-stdin#', str], StdinStr]], ['let', [[['rio-res#', [result, list, str]], ['from-try', ['xa-try', [lambda, nil, '->', list, ['sys-exec', 'rio-argv#', 'rio-stdin#']]]]]], 'rio-res#']].

%% Alien semantics helpers

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

