// [Alien pure view (go) | 8 fns, 1 structs | 6 effectful]
// effects: spawn=3
package alien

// Alien semantics helpers used below
type AlSym string

type AlPid any

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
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
	default:
		return nil
	}
}
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	default:
		return 0
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

type WorkerId = int64

type WorkerPids = []AlPid

type EchoTuple = []any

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
// Actor entry point that computes fib(n) on its own thread and sends WorkResult to parent.
// local
// !caps: !actors
func worker(parent AlPid, id WorkerId, n int64) any {
	return send(parent, WorkResult{Id: id, Val: fib(n, 0, 1)})
}

// Spawns one Fibonacci worker actor per worker id and returns their collected pids.
// local
// !caps: !actors
func spawnFibWorkers(parent AlPid, ids []WorkerId, n int64, acc WorkerPids) WorkerPids {
	if (ids == nil) {
		return reverse(acc)
	} else {
		return spawnFibWorkers(parent, alTail(ids), n, alCons(spawn(worker, []any{parent, alHead(ids), n}), acc))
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
			if func() bool { _, ok := __xar_m.(WorkResult); return ok }() && func(id any, val any) bool { return (id > 0) }(__xar_m.(WorkResult).Id, __xar_m.(WorkResult).Val) {
				id := __xar_m.(WorkResult).Id
				val := __xar_m.(WorkResult).Val
				return collectResults((k - 1), (acc + val))
			} else {
				return nil
			}
		}
	}
}

// Receives a BinBatch and echoes its byte length, first byte, and handles back without copying buffers.
// local
// !caps: !actors
func echoBin(parent AlPid) any {
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		panic("Timed out waiting for BinBatch")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if func() bool { _, ok := __xar_m.(BinBatch); return ok }() {
			b := __xar_m.(BinBatch).Buf
			fv := __xar_m.(BinBatch).F32s
			uv := __xar_m.(BinBatch).U8s
			return send(parent, EchoReply{Nbytes: alLen(b), B0: alAt(b, 0), Buf: b, F32s: fv, U8s: uv})
		} else {
			return nil
		}
	}
}

// Awaits a non-empty EchoReply (5-second timeout) and unpacks its fields for identity and sum checks.
// local
// !caps: !actors
func recvEcho() EchoTuple {
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		panic("Timed out waiting for EchoReply")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if func() bool { _, ok := __xar_m.(EchoReply); return ok }() && func(nb any, b0 any, buf any, fv any, uv any) bool { return (nb > 0) }(__xar_m.(EchoReply).Nbytes, __xar_m.(EchoReply).B0, __xar_m.(EchoReply).Buf, __xar_m.(EchoReply).F32s, __xar_m.(EchoReply).U8s) {
			nb := __xar_m.(EchoReply).Nbytes
			b0 := __xar_m.(EchoReply).B0
			buf := __xar_m.(EchoReply).Buf
			fv := __xar_m.(EchoReply).F32s
			uv := __xar_m.(EchoReply).U8s
			return []any{nb, b0, buf, fv, uv}
		} else {
			return nil
		}
	}
}

// Runs 4 parallel Fibonacci workers and a 2-actor zero-copy 1 MiB SHARED_BIN + SIMD fan-out check.
// !caps: !actors
func demo() any {
	me := self()
	_workers := spawnFibWorkers(me, []any{1, 2, 3, 4}, 30, nil)
	total := collectResults(4, 0)
	big := dblStr("ALIEN001", 17)
	_p := send(me, big)
	sb := recv()
	fv := f32VecFromList([]any{f64(1), f64(2), f64(3), f64(4)})
	uv := u8VecFromList([]any{65, 76, 73, 69, 78})
	w1 := spawn(echoBin, []any{me})
	w2 := spawn(echoBin, []any{me})
	send(w1, BinBatch{Buf: sb, F32s: fv, U8s: uv})
	send(w2, BinBatch{Buf: sb, F32s: fv, U8s: uv})
	r1 := recvEcho()
	r2 := recvEcho()
	b1 := nth(2, r1)
	b2 := nth(2, r2)
	fv1 := nth(3, r1)
	uv1 := nth(4, r1)
	return []any{alSym("actors-ok"), []any{alSym("workers"), 4, alSym("fib30x4"), total}, []any{alSym("zerocopy-bytes"), nth(0, r1), alSym("ptr-eq-1"), alEq(sb, b1), alSym("ptr-eq-2"), alEq(b1, b2), alSym("f32-sum"), f64ToInt(f32VecSum(fv1)), alSym("u8-sum"), u8VecSum(uv1)}}
}

