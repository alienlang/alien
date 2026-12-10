// [Alien pure view (js) | 4 fns, 0 structs | 4 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}

// module acr_linear

// export: recv-i64-vec, recv-f64-vec

/**
 * Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_recv_i64_vec) timeout-ms).
 * Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} timeoutMs @caps !actors @unique -> !i64-vec @returns {bigint[]} */
function acr_linear____acr_rt_recv_i64_vec(timeoutMs) {
  const _s = self();
  return new Array(al_idx((al_truthy(pidp(_s)) ? 0n : 1n))).fill(timeoutMs);
}

/**
 * Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_recv_f64_vec) timeout-ms).
 * Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} timeoutMs @caps !actors @unique -> !f64-vec @returns {Float64Array} */
function acr_linear____acr_rt_recv_f64_vec(timeoutMs) {
  const _s = self();
  return Float64Array.from((al_truthy(pidp(_s)) ? null : [f64(timeoutMs)]), Number);
}

/**
 * Receive the next message as a uniquely owned i64-vec (timeout-ms < 0 waits forever). A timeout or a message
 * that is not an i64-vec raises an error, which crashes the receiving actor like any uncaught error.
 */
/** @param {bigint} timeoutMs @caps !actors @unique -> !i64-vec @returns {bigint[]} */
function acr_linear__recvI64Vec(timeoutMs) {
  return acr_linear____acr_rt_recv_i64_vec(timeoutMs);
}

/**
 * Receive the next message as a uniquely owned f64-vec (timeout-ms < 0 waits forever). A timeout or a message
 * that is not an f64-vec raises an error, which crashes the receiving actor like any uncaught error.
 */
/** @param {bigint} timeoutMs @caps !actors @unique -> !f64-vec @returns {Float64Array} */
function acr_linear__recvF64Vec(timeoutMs) {
  return acr_linear____acr_rt_recv_f64_vec(timeoutMs);
}

