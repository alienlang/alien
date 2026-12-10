% [Alien pure view (erlang) | 2 fns, 0 structs | 2 effectful]
-module(acr_ref).
-export([acr_make_ref/0]).

%% Process-local request references for code that uses the ACR actor runtime.
% module acr_ref

%% ACR rewrites this effectful stub. Stock builds return nil without needing a new builtin.
% local
% !caps: !actors
% -spec a___acr_rt_make_ref() -> integer() | nil.
a___acr_rt_make_ref() ->
    self(),
    nil.

%% Allocate a positive reference unique to this process, or nil on the stock runtime.
% !caps: !actors
% -spec acr_make_ref() -> integer() | nil.
acr_make_ref() ->
    a___acr_rt_make_ref().

