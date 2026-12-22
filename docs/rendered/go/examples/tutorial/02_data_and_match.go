// [Alien pure view (go) | 4 fns, 2 structs | 1 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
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
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Closed algebraic data type for expense categories (omitting a variant in match fails to compile).
type Category interface {
	isCategory()
}

type Food struct{}

func (Food) isCategory() {}

type Travel struct{}

func (Travel) isCategory() {}

type Tools struct{}

func (Tools) isCategory() {}

type Other struct {
	Label string
}

func (Other) isCategory() {}

// Immutable expense record carrying a category, amount in cents, and short note.
type Expense struct {
	Cat Category
	Cents int64
	Note string
}

func makeExpense(cat Category, cents int64, note string) Expense {
	return Expense{Cat: cat, Cents: cents, Note: note}
}

// Maps a Category variant to a display label via exhaustive pattern matching.
func categoryName(c Category) string {
	__xar_m := c
	if _, ok := __xar_m.(Food); ok {
		return "food"
	}
	if _, ok := __xar_m.(Travel); ok {
		return "travel"
	}
	if _, ok := __xar_m.(Tools); ok {
		return "tools"
	}
	if __xar_v, ok := __xar_m.(Other); ok {
		lbl := __xar_v.Label
		_ = lbl
		return alCat("other:", lbl)
	}
	panic("non-exhaustive")
}

// Computes reimbursable cents: Travel and Tools at 100%, Food capped at $25, Other at 0.
func reimbursableCents(e Expense) int64 {
	amt := expenseCents(e)
	__xar_m := expenseCat(e)
	if _, ok := __xar_m.(Travel); ok {
		return amt
	}
	if _, ok := __xar_m.(Tools); ok {
		return amt
	}
	if _, ok := __xar_m.(Food); ok {
		if (amt > 2500) {
			return 2500
		}
	}
	if _, ok := __xar_m.(Food); ok {
		return amt
	}
	if _, ok := __xar_m.(Other); ok {
		return 0
	}
	panic("non-exhaustive")
}

// Pure tail-recursive sum of reimbursable cents across a list of expenses.
func sumReimbursable(items []Expense, acc int64) int64 {
	if (items == nil) {
		return acc
	} else {
		return sumReimbursable(alTail(items), (acc + reimbursableCents(alHead(items))))
	}
}

// Builds a sample expense list and prints each category and total reimbursable cents.
// !caps: !io
func main() int64 {
	e1 := makeExpense(Food{}, 3200, "team lunch")
	e2 := makeExpense(Travel{}, 14500, "train ticket")
	e3 := makeExpense(Tools{}, 4900, "profiler license")
	e4 := makeExpense(Other{Label: "swag"}, 1800, "stickers")
	items := []any{e1, e2, e3, e4}
	reimb := sumReimbursable(items, 0)
	print(alCat("Categories: ", categoryName(expenseCat(e1)), ", ", categoryName(expenseCat(e2)), ", ", categoryName(expenseCat(e3)), ", ", categoryName(expenseCat(e4))))
	print(alCat("Reimbursable cents: ", alStr(reimb)))
	return 0
}

