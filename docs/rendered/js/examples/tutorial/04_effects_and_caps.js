// [Alien pure view (js) | 3 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}

/** Pure core module: declares zero effects, so the whole file compiles under --caps none. */
// module ledger.core

// export: apply-tax, net-budget

/** Applies an integer percentage tax rate (e.g. 8 for 8%) purely without any I/O. */
/** @param {bigint} cents @param {bigint} ratePct @returns {bigint} */
function ledger_core__applyTax(cents, ratePct) {
  return (cents + al_div((cents * ratePct), 100n));
}

/** Computes remaining budget after taxed spend. */
/** @param {bigint} budgetCents @param {bigint} spendCents @param {bigint} ratePct @returns {bigint} */
function ledger_core__netBudget(budgetCents, spendCents, ratePct) {
  return (budgetCents - ledger_core__applyTax(spendCents, ratePct));
}

/** Pure entry point: compiles and runs under --caps none (zero filesystem, network, or stdout authority). */
/** @returns {bigint} */
function main() {
  return ledger_core__netBudget(50000n, 12000n, 8n);
}

