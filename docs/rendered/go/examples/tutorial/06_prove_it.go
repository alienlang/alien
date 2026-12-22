// [Alien pure view (go) | 4 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }

// Clamps an expense spend into [0, cap] with a machine-checked postcondition.
func clampSpend(spend int64, cap_2 int64) int64 {
	alAssert((cap_2 >= 0), "requires")
	result := func() int64 {
		if (spend < 0) {
			return 0
		} else if (spend > cap_2) {
			return cap_2
		} else {
			return spend
		}
	}()
	alAssert(((result >= 0) && (result <= cap_2)), "ensures")
	return result
}

// Computes remaining non-negative budget after a clamped spend (proven never to underflow below 0).
func safeRemaining(budget int64, spend int64) int64 {
	alAssert((budget >= 0), "requires")
	result := (budget - clampSpend(spend, budget))
	alAssert(((result >= 0) && (result <= budget)), "ensures")
	return result
}

// Verified terminating recursive sum of 1..n (proven non-negative and overflow-free in 61-bit i64).
func sumTiers(n int64) int64 {
	// decreases: n
	alAssert(((n >= 0) && (n <= 1000)), "requires")
	result := func() int64 {
		if (n <= 0) {
			return 0
		} else {
			return (n + sumTiers((n - 1)))
		}
	}()
	alAssert(((result >= 0) && (result <= (n * 1000))), "ensures")
	return result
}

// Pure verified entry point combining all three proven invariants.
func demo() []any {
	return []any{clampSpend(4200, 2500), safeRemaining(10000, 14000), sumTiers(10)}
}

