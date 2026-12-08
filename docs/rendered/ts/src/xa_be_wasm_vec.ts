// [Alien pure view (ts) | 1 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.

/** True once this shard owns the wasm32 SIMD128 vector lowering; nil while src/xa_be_wasm_isel.aln still lowers it. */
export function xaBeWasmVecReadyP(): unknown {
  return null;
}

