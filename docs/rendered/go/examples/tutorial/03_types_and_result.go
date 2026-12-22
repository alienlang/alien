// [Alien pure view (go) | 5 fns, 1 structs | 1 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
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

// import result as res

// Parsed expense entry validated from raw input fields.
type Entry struct {
	Tag string
	Cents int64
}

func makeEntry(tag string, cents int64) Entry {
	return Entry{Tag: tag, Cents: cents}
}

// Validates a non-empty tag, returning Ok or a descriptive Err without throwing exceptions.
func validateTag(tag string) res.Result[string, string] {
	if (alLen(tag) == 0) {
		return res.err("empty category tag")
	} else {
		return res.ok(tag)
	}
}

// Validates that an expense amount is strictly positive and within the $10,000 single-item cap.
func validateCents(cents int64) res.Result[int64, string] {
	if (cents <= 0) {
		return res.err("amount must be positive")
	} else if (cents > 1000000) {
		return res.err("amount exceeds single-item cap")
	} else {
		return res.ok(cents)
	}
}

// Chains both pure checks via result-and-then, short-circuiting on the first Err.
func buildEntry(tag string, cents int64) res.Result[Entry, string] {
	return res.resultAndThen(
		validateTag(tag),
		func(cleanTag string) res.Result[Entry, string] {
			return res.resultMap(
				validateCents(cents),
				func(cleanCents int64) Entry {
					return makeEntry(cleanTag, cleanCents)
				},
			)
		},
	)
}

// Formats a Result into a human-readable status line using explicit Ok/Err accessors.
func describeOutcome(r res.Result[Entry, string]) string {
	if alTruthy(res.okP(r)) {
		e := res.okVal(r)
		return alCat("OK: ", entryTag(e), " = ", alStr(entryCents(e)), "c")
	} else {
		return alCat("ERR: ", res.errErr(r))
	}
}

// Exercises valid and invalid inputs under --strict-types with zero exceptions.
// !caps: !io
func main() int64 {
	print(describeOutcome(buildEntry("travel", 8900)))
	print(describeOutcome(buildEntry("", 500)))
	print(describeOutcome(buildEntry("food", -50)))
	return 0
}

