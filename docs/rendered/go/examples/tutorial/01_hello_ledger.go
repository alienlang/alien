// [Alien pure view (go) | 3 fns, 0 structs | 1 effectful]
package alien

// Alien semantics helpers used below
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }

// Formats an integer amount in cents as a readable dollar string (e.g. 1250 -> "$12.50").
func formatCents(cents int64) string {
	dollars := alDiv(cents, 100)
	rem := alMod(cents, 100)
	pad := func() any { if (rem < 10) { return "0" }; return "" }()
	return alCat("$", alStr(dollars), ".", pad, alStr(rem))
}

// Pure helper computing the total of three expense amounts in cents.
func totalThree(a int64, b int64, c int64) int64 {
	return (a + (b + c))
}

// Script and native CLI entry point printing our first formatted ledger total.
// !caps: !io
func xaCliMain() int64 {
	total := totalThree(1250, 480, 2305)
	print(alCat("Ledger total: ", formatCents(total)))
	return 0
}

