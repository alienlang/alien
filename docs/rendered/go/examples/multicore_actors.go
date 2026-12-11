// [Alien pure view (go) | 10 fns, 1 structs | 8 effectful]
// effects: spawn=3
package alien

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alVecFromList(xs any) []any {
	if s, ok := xs.([]any); ok {
		out := make([]any, len(s))
		copy(out, s)
		return out
	}
	var out []any
	for p, ok := xs.(AlPair); ok; p, ok = xs.(AlPair) {
		out = append(out, p.Head)
		xs = p.Tail
	}
	return out
}
func alVecSum(v any) any {
	switch xs := v.(type) {
	case []float64:
		var s float64
		for _, x := range xs {
			s += x
		}
		return s
	case []float32:
		var s float64
		for _, x := range xs {
			s += float64(x)
		}
		return s
	case []int64:
		var s int64
		for _, x := range xs {
			s += x
		}
		return s
	case []int32:
		var s int64
		for _, x := range xs {
			s += int64(x)
		}
		return s
	case []uint8:
		var s int64
		for _, x := range xs {
			s += int64(x)
		}
		return s
	case []any:
		var sf float64
		var si int64
		isF := false
		for _, e := range xs {
			switch n := e.(type) {
			case float64:
				if !isF {
					sf = float64(si)
					isF = true
				}
				sf += n
			case int64:
				if isF {
					sf += float64(n)
				} else {
					si += n
				}
			case int:
				if isF {
					sf += float64(n)
				} else {
					si += int64(n)
				}
			}
		}
		if isF {
			return sf
		}
		return si
	default:
		return int64(0)
	}
}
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
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case int:
		return int64(v)
	case float64:
		return int64(v)
	case string:
		var n int64
		neg := false
		i := 0
		if i < len(v) && v[i] == '-' { neg = true; i++ }
		for ; i < len(v) && v[i] >= '0' && v[i] <= '9'; i++ { n = n*10 + int64(v[i]-'0') }
		if neg { return -n }
		return n
	default:
		return 0
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alFuture(fn func() any) chan any { ch := make(chan any, 1); go func() { ch <- fn() }(); return ch }
func alForce(ch chan any) any { return <-ch }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// Integer identifier assigned to each spawned Fibonacci worker actor.
type WorkerId = int64

// Summary tuple carrying echoed byte count, sample byte, string, and SIMD vectors.
type EchoTuple = []any

// Summary tuple carrying worker count, worker total, and combined total with future result.
type WorkerSummary = []any

// Summary tuple carrying echoed byte count, pointer-identity flags, and SIMD vector sums.
type ZeroCopySummary = []any

// Top-level result tuple returned by demo combining worker and zero-copy summaries.
type ActorDemoResult = []any

// Message protocol ADT exchanged between the demo parent and worker/echo actors.
type ActorMsg interface {
	isActorMsg()
}

type WorkResult struct {
	Id WorkerId
	Val int64
}

func (WorkResult) isActorMsg() {}

type BinBatch struct {
	Buf string
	F32s []float32
	U8s []uint8
}

func (BinBatch) isActorMsg() {}

type EchoReply struct {
	Nbytes int64
	B0 int64
	Buf string
	F32s []float32
	U8s []uint8
}

func (EchoReply) isActorMsg() {}

// Parent mailbox protocol: ActorMsg replies plus the raw binary the demo self-sends to promote SHARED_BIN.
type ParentMsg = any /* ActorMsg | string */

// Handle to the demo parent actor, which accepts ParentMsg.
type ParentPid = AlPid[ParentMsg]

// Handle to a spawned worker or echo actor, which accepts the ActorMsg protocol.
type WorkerPid = AlPid[ActorMsg]

// Ordered list of spawned worker actor PIDs.
type WorkerPids = []WorkerPid

// Pure 0-tag compute helpers
// Tail-recursive Fibonacci accumulator run concurrently across OS-thread worker actors.
// local
func fib(n int64, a int64, b int64) int64 {
	if (n <= 0) {
		return a
	} else {
		return fib((n - 1), b, (a + b))
	}
}

// Repeatedly self-concatenates a string k times to construct the 1 MiB zero-copy binary payload.
// local
func dblStr(s string, k int64) string {
	if (k <= 0) {
		return s
	} else {
		return dblStr(alCat(s, s), (k - 1))
	}
}

// Actor shell functions (!actors)
// Launches a typed (future i64) computing fib(n) concurrently alongside actor workers.
// local
// !caps: !actors
func spawnFibFuture(n int64) any {
	return alFuture(func() any {
		return fib(n, 0, 1)
	})
}

// Forces a nullable future via flow-sensitive futurep narrowing, returning 0 when absent.
// local
// !caps: !actors
func awaitOptFuture(f any) int64 {
	if alTruthy(futurep(f)) {
		return alForce(f)
	} else {
		return 0
	}
}

// Actor entry point that computes fib(n) on its own thread and sends WorkResult to parent.
// local
// !caps: !actors
func worker(parent ParentPid, id WorkerId, n int64) AlSym {
	send(parent, WorkResult{Id: id, Val: fib(n, 0, 1)})
	return alSym("sent")
}

// Spawns one Fibonacci worker actor per worker id and returns their collected pids.
// local
// !caps: !actors
func spawnFibWorkers(parent ParentPid, ids []WorkerId, n int64, acc WorkerPids) WorkerPids {
	if (ids == nil) {
		return reverse(acc)
	} else {
		return spawnFibWorkers(
			parent,
			alTail(ids),
			n,
			alCons(spawn(worker, []any{parent, alHead(ids), n}), acc),
		)
	}
}

// Selectively receives k positive-id WorkResult messages into a sum, erroring on a 5-second timeout.
// local
// !caps: !actors
func collectResults(k int64, acc int64) int64 {
	if (k <= 0) {
		return acc
	} else {
		__xar_msg := alRecvTimeout(5000) // recv-match
		if __xar_msg == nil {
			panic("Timed out waiting for actor worker result")
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(WorkResult); ok {
				id := __xar_v.Id
				_ = id
				val := __xar_v.Val
				_ = val
				if (id > 0) {
					return collectResults((k - 1), (acc + val))
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Receives a BinBatch and echoes its byte length, first byte, and handles back without copying buffers.
// local
// !caps: !actors
func echoBin(parent ParentPid) AlSym {
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		panic("Timed out waiting for BinBatch")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(BinBatch); ok {
			b := __xar_v.Buf
			_ = b
			fv := __xar_v.F32s
			_ = fv
			uv := __xar_v.U8s
			_ = uv
			send(parent, EchoReply{Nbytes: alLen(b), B0: alAt(b, 0), Buf: b, F32s: fv, U8s: uv})
			return alSym("echoed")
		}
		panic("non-exhaustive")
	}
}

// Awaits a non-empty EchoReply (5-second timeout) and unpacks its fields into a typed EchoTuple.
// local
// !caps: !actors
func recvEcho() EchoTuple {
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		panic("Timed out waiting for EchoReply")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(EchoReply); ok {
			nb := __xar_v.Nbytes
			_ = nb
			b0 := __xar_v.B0
			_ = b0
			buf := __xar_v.Buf
			_ = buf
			fv := __xar_v.F32s
			_ = fv
			uv := __xar_v.U8s
			_ = uv
			if (nb > 0) {
				return []any{nb, b0, buf, fv, uv}
			}
		}
		panic("non-exhaustive")
	}
}

// Runs 4 parallel Fibonacci workers plus a typed (future i64) and a 2-actor zero-copy 1 MiB SHARED_BIN + SIMD check.
// !caps: !actors
func demo() ActorDemoResult {
	var me ParentPid = self()
	var futFib any = spawnFibFuture(30)
	_workers := spawnFibWorkers(me, []any{1, 2, 3, 4}, 30, nil)
	total := collectResults(4, 0)
	futVal := awaitOptFuture(futFib)
	combine := func(a int64, b int64) int64 {
		return (a + b)
	}
	grandTotal := combine(total, futVal)
	big := dblStr("ALIEN001", 17)
	_p := send(me, big)
	sb := recv()
	fv := alVecFromList([]any{f64(1), f64(2), f64(3), f64(4)})
	uv := alVecFromList([]any{65, 76, 73, 69, 78})
	var w1 WorkerPid = spawn(echoBin, []any{me})
	var w2 WorkerPid = spawn(echoBin, []any{me})
	send(w1, BinBatch{Buf: sb, F32s: fv, U8s: uv})
	send(w2, BinBatch{Buf: sb, F32s: fv, U8s: uv})
	r1 := recvEcho()
	r2 := recvEcho()
	b1 := alAt(r1, 2)
	b2 := alAt(r2, 2)
	fv1 := alAt(r1, 3)
	uv1 := alAt(r1, 4)
	return []any{
		alSym("actors-ok"),
		[]any{4, total, grandTotal},
		[]any{alAt(r1, 0), alEq(sb, b1), alEq(b1, b2), alInt(alVecSum(fv1)), alVecSum(uv1)},
	}
}

