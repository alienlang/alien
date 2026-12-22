// [Alien pure view (go) | 3 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored

// Pure core module: declares zero effects, so the whole file compiles under --caps none.
// module ledger.core

// export: apply-tax, net-budget

// Applies an integer percentage tax rate (e.g. 8 for 8%) purely without any I/O.
func ledger_core__applyTax(cents int64, ratePct int64) int64 {
	return (cents + alDiv((cents * ratePct), 100))
}

// Computes remaining budget after taxed spend.
func ledger_core__netBudget(budgetCents int64, spendCents int64, ratePct int64) int64 {
	return (budgetCents - ledger_core__applyTax(spendCents, ratePct))
}

// Pure entry point: compiles and runs under --caps none (zero filesystem, network, or stdout authority).
func main() int64 {
	return ledger_core__netBudget(50000, 12000, 8)
}

