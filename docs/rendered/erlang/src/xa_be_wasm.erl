% [Alien pure view (erlang) | 1 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_wasm_compile_mod/10]).

%% Compile a verified AIR-L module to a binary .wasm byte string for wasm32 targets (Wave 0 stub).
xa_be_wasm_compile_mod(Cmod, Lmod, TopFn, FnLblMap, DataMap, LibP, LibPfx, Exps, Exts, TgtDesc) ->
    error("xa-be-wasm-compile-mod: not yet implemented").

