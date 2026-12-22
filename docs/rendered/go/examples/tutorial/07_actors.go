// [Alien pure view (go) | 4 fns, 2 structs | 4 effectful]
// effects: spawn=1
package alien

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

func alSym(s string) AlSym { return AlSym(s) }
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
func alRecv() any { return nil }

// Reply messages sent back from the ledger actor to a caller.
type ReplyMsg interface {
	isReplyMsg()
}

type TotalReply struct {
	Cents int64
}

func (TotalReply) isReplyMsg() {}

type Stopped struct{}

func (Stopped) isReplyMsg() {}

// Typed actor handle that only accepts ReplyMsg values.
type ReplyPid = AlPid[ReplyMsg]

// Command protocol accepted by the stateful ledger actor.
type LedgerMsg interface {
	isLedgerMsg()
}

type AddExpense struct {
	Cents int64
}

func (AddExpense) isLedgerMsg() {}

type GetTotal struct {
	ReplyTo ReplyPid
}

func (GetTotal) isLedgerMsg() {}

type Stop struct {
	ReplyTo ReplyPid
}

func (Stop) isLedgerMsg() {}

// Typed actor handle that only accepts LedgerMsg commands.
type LedgerPid = AlPid[LedgerMsg]

// Stateful actor loop holding the running total purely as a tail-recursive argument (zero locks).
// local
// !caps: !actors
func ledgerLoop(total int64) int64 {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(AddExpense); ok {
		cents := __xar_v.Cents
		_ = cents
		return ledgerLoop((total + cents))
	}
	if __xar_v, ok := __xar_msg.(GetTotal); ok {
		caller := __xar_v.ReplyTo
		_ = caller
		send(caller, TotalReply{Cents: total})
		return ledgerLoop(total)
	}
	if __xar_v, ok := __xar_msg.(Stop); ok {
		caller := __xar_v.ReplyTo
		_ = caller
		send(caller, Stopped{})
		return total
	}
	panic("non-exhaustive")
}

// Selectively receives a TotalReply from the ledger actor.
// local
// !caps: !actors
func awaitTotal() int64 {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(TotalReply); ok {
		cents := __xar_v.Cents
		_ = cents
		return cents
	}
	panic("non-exhaustive")
}

// Selectively receives the synchronous Stopped confirmation before main exits.
// local
// !caps: !actors
func awaitStop() AlSym {
	__xar_msg := alRecv() // recv-match
	if _, ok := __xar_msg.(Stopped); ok {
		return alSym("stopped")
	}
	panic("non-exhaustive")
}

// Spawns a stateful ledger actor, sends three expenses, queries the running total, and confirms shutdown.
// !caps: (!io !actors)
func main() int64 {
	var ledger LedgerPid = spawn(ledgerLoop, []any{0})
	_1 := send(ledger, AddExpense{Cents: 1250})
	_2 := send(ledger, AddExpense{Cents: 480})
	_3 := send(ledger, AddExpense{Cents: 2305})
	_4 := send(ledger, GetTotal{ReplyTo: self()})
	total := awaitTotal()
	_5 := send(ledger, Stop{ReplyTo: self()})
	_6 := awaitStop()
	print(alCat("Actor ledger total: ", alStr(total)))
	return 0
}

