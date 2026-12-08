% [Alien pure view (erlang) | 1 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_wasm_vec_ready_p/0]).

%% True once this shard owns the wasm32 SIMD128 vector lowering; nil while src/xa_be_wasm_isel.aln still lowers it.
xa_be_wasm_vec_ready_p() ->
    nil.

