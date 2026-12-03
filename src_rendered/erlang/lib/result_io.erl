% [Alien pure view (erlang) | 0 fns, 0 structs | 0 effectful]
% effects: sys-exec=1, io=1
-module(result_io).
-export([]).

% module result_io

%% Captures runtime errors from a thunk into Result; expanded directly over xa-try so inline
%% effectful lambdas check against caller caps without creating escaping effectful closures.
% @macro
try_result(Thunk) ->
    ['from-try', ['xa-try', Thunk]].

%% Reads a file into Ok string content or Err message without aborting on I/O failure (caller needs !fs-ro !try);
%% the typed bindings keep the old function's `(str) -> (Result str str)` static checks.
% @macro
try_read_file(Path) ->
    ['let', [[['rio-path#', str], Path]], ['let', [[['rio-res#', [result, str, str]], ['from-try', ['xa-try', [lambda, nil, ['read-file', 'rio-path#']]]]]], 'rio-res#']].

%% Memory-maps a file read-only into Ok string content or Err message on failure (caller needs !fs-ro !try).
% @macro
try_mmap_file(Path) ->
    ['let', [[['rio-path#', str], Path]], ['let', [[['rio-res#', [result, str, str]], ['from-try', ['xa-try', [lambda, nil, ['mmap-file', 'rio-path#']]]]]], 'rio-res#']].

%% Writes string data to a file, returning Ok t on success or Err message on I/O failure (caller needs !fs-rw !try).
% @macro
try_write_file(Path, Data) ->
    ['let', [[['rio-path#', str], Path], [['rio-data#', str], Data]], ['let', [[['rio-res#', [result, bool, str]], ['from-try', ['xa-try', [lambda, nil, ['write-file', 'rio-path#', 'rio-data#']]]]]], 'rio-res#']].

%% Executes an external command, returning Ok (exit-code stdout stderr) or Err on spawn/arg failure
%% (caller needs !exec !try).
% @macro
try_sys_exec(Argv, StdinStr) ->
    ['let', [[['rio-argv#', [list, str]], Argv], [['rio-stdin#', str], StdinStr]], ['let', [[['rio-res#', [result, list, str]], ['from-try', ['xa-try', [lambda, nil, ['sys-exec', 'rio-argv#', 'rio-stdin#']]]]]], 'rio-res#']].

