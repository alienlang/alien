% [Alien pure view (erlang) | 1 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_a64_tier2_check/4]).

%% Check one verified AArch64 MIR entry `fent` (instruction vector `imap`, liveness CFG `cfg` or nil) against the Tier-2
%% argument rules, given the dump's AIR-L module `lmod`: (values ok msg). The stub accepts every entry.
% -spec xav_a64_tier2_check(list(), any(), any(), any()) -> {boolean(), string()}.
xav_a64_tier2_check(Fent, Imap, Cfg, Lmod) ->
    {values, true, "OK"}.

