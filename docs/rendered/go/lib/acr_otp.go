// [Alien pure view (go) | 66 fns, 14 structs | 53 effectful]
// effects: spawn=8
package acr_otp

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
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}
func alSliceHeadOpt[T any](xs []T) *T {
	if len(xs) == 0 { return nil }
	v := xs[0]
	return &v
}

// module acr_otp

// export: genmsg, genreply, gen-start, gen-call, gen-cast, gen-stop, dynsupcmd, dynsupreply, dyn-sup-start, dyn-sup-start-child, dyn-sup-terminate-child, dyn-sup-which-children, dyn-sup-stop, taskpoolcmd, taskpoolreply, tpworkercmd, tpdone, task-pool-start, task-pool-start-opts, task-pool-submit, task-pool-stop, pubsubcmd, pubsubreply, pubsubsubmsg, psevent, psctrl, pubsub-start, pubsub-subscribe, pubsub-unsubscribe, pubsub-publish, pubsub-stop, acr-otp-self-check

// import acr_supervisor as sup

// import acr_ref as ref

// Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_demonitor) ref).
// local
// !caps: !actors
func __acr_rt_demonitor(ref int64) bool {
	_s := self()
	if alTruthy(pidp(_s)) {
		return (ref >= 0)
	} else {
		panic("non-exhaustive")
	}
}

// Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p).
// local
// !caps: !actors
func __acr_rt_pid_alive[M any](p AlPid[M]) bool {
	_s := self()
	if alEq(p, _s) {
		return true
	} else {
		return pidp(p)
	}
}

// Cancel an active remote monitor by reference to avoid stale down messages.
// local
// !caps: !actors
func otpDemonitor(ref int64) bool {
	return __acr_rt_demonitor(ref)
}

// Allocate a process-wide unique correlation reference (falling back to clock only on stock runtime).
// local
// !caps: (!io !actors)
func otpFreshRef() int64 {
	r := ref.acrMakeRef()
	if (r == nil) {
		return sysTimeNs()
	} else {
		return r
	}
}

// Clamp a non-negative millisecond duration to 1_000_000_000 ms so ns scaling and grace additions never wrap i64.
// local
func otpClampMs(ms int64) int64 {
	if (ms <= 0) {
		return 0
	} else if (ms > 1000000000) {
		return 1000000000
	} else {
		return ms
	}
}

// Emit a recv-match blocking forever when neg-expr < 0 or timing out after after-expr with default-expr.
// macro
func recvMatchOpt(negExpr any, afterExpr any, defaultExpr any, clauses ...any) any {
	return []any{
		alSym("if"),
		[]any{alSym("fx<"), negExpr, 0},
		alCons(alSym("recv-match"), clauses),
		alCons(alSym("recv-match"), append(clauses, []any{[]any{[]any{alSym(":after"), afterExpr}, defaultExpr}})),
	}
}

// Reply messages sent by a gen-server (or a call proxy) back to a synchronous caller.
type GenReply[R any] interface {
	isGenReply()
}

type GenCallReply[R any] struct {
	Ref int64
	Val R
}

func (GenCallReply[R]) isGenReply() {}

type GenCallFailed[R any] struct {
	Ref int64
}

func (GenCallFailed[R]) isGenReply() {}

type GenStopped[R any] struct {
	Ref int64
}

func (GenStopped[R]) isGenReply() {}

// Command messages accepted by a gen-server actor.
type GenMsg[Q any, R any, K any] interface {
	isGenMsg()
}

type GenCall[Q any, R any, K any] struct {
	Ref int64
	ReplyTo AlPid[GenReply[R]]
	Req Q
}

func (GenCall[Q, R, K]) isGenMsg() {}

type GenCast[Q any, R any, K any] struct {
	Msg K
}

func (GenCast[Q, R, K]) isGenMsg() {}

type GenStop[Q any, R any, K any] struct {
	Ref int64
	ReplyTo AlPid[GenReply[R]]
}

func (GenStop[Q, R, K]) isGenMsg() {}

// Main gen-server recv-match TCO loop dispatching calls, casts, and stop requests.
// local
// !caps: (!actors !ec !ek)
func genSrvLoop[S any, Q any, R any, K any](state S, handleCall func(S, Q) struct{ Head S; Tail R }, handleCast func(S, K) S) AlSym {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(GenCall); ok {
		ref_2 := __xar_v.Ref
		_ = ref_2
		from := __xar_v.ReplyTo
		_ = from
		req := __xar_v.Req
		_ = req
		result := handleCall(state, req)
		newState := alHead(result)
		reply := alTail(result)
		send(from, GenCallReply{Ref: ref_2, Val: reply})
		return genSrvLoop(newState, handleCall, handleCast)
	}
	if __xar_v, ok := __xar_msg.(GenCast); ok {
		msg := __xar_v.Msg
		_ = msg
		newState := handleCast(state, msg)
		return genSrvLoop(newState, handleCall, handleCast)
	}
	if __xar_v, ok := __xar_msg.(GenStop); ok {
		ref_2 := __xar_v.Ref
		_ = ref_2
		from := __xar_v.ReplyTo
		_ = from
		send(from, GenStopped{Ref: ref_2})
		return alSym("stopped")
	}
	return genSrvLoop(state, handleCall, handleCast)
}

// Spawn a typed gen-server actor with initial state and synchronous call / async cast handlers.
// !caps: (!actors !ec !ek)
func genStart[S any, Q any, R any, K any](initState S, handleCall func(S, Q) struct{ Head S; Tail R }, handleCast func(S, K) S) AlPid[GenMsg[Q, R, K]] {
	return spawn(
		func() any {
			return genSrvLoop(initState, handleCall, handleCast)
		},
		nil,
	)
}

// Discard gen-server replies left over from earlier timed-out calls (calls are synchronous).
// local
// !caps: !actors
func genFlushStale[R any]() bool {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return true
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if _, ok := __xar_m.(GenCallReply); ok {
			return genFlushStale()
		}
		if _, ok := __xar_m.(GenCallFailed); ok {
			return genFlushStale()
		}
		if _, ok := __xar_m.(GenStopped); ok {
			return genFlushStale()
		}
		panic("non-exhaustive")
	}
}

// Consume a one-shot proxy's terminal DOWN so completed calls leave zero stale mail.
// local
// !caps: !actors
func otpAwaitDown[M any](p AlPid[M]) bool {
	__xar_msg := alRecvTimeout(1000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			from := alHead(alTail(__xar_m))
			_ = from
			if alEqual(from, p) {
				return true
			}
		}
		panic("non-exhaustive")
	}
}

// Wait in a call proxy for the reply, the server's exit (link or remote monitor), or the timeout.
// local
// !caps: (!io !actors)
func genProxyWait[Q any, R any, K any](srv AlPid[GenMsg[Q, R, K]], ref int64, mref int64, timeoutMs int64) *struct{ Head bool; Tail R } {
	return recvMatchOpt(
		timeoutMs,
		timeoutMs,
		nil,
		(GenCallReply{Ref: r2, Val: reply})(_when, (r2 == ref), alCons(true, reply)),
		([]any{alSym("exit"), p, _})(_when, alEqual(p, srv), nil),
		([]any{alSym(":down"), mr, _, _})(_when, ((mref > 0) && alEqual(mr, mref)), nil),
	)
}

// One-shot call proxy: sends the request before linking srv (so a send failure such as full
// mailbox or unserializable payload can never propagate an abnormal exit signal into srv),
// then watches srv through a removable link (or cancellable remote monitor) and forwards one outcome.
// local
// !caps: (!io !actors)
func genCallProxy[Q any, R any, K any](srv AlPid[GenMsg[Q, R, K]], req Q, ref int64, caller AlPid[GenReply[R]], timeoutMs int64) AlSym {
	sup.trapExit(true)
	var me AlPid[GenReply[R]] = self()
	if (!alTruthy(__acr_rt_pid_alive(srv))) {
		send(caller, GenCallFailed{Ref: ref})
		return alSym("noproc")
	} else {
		send(srv, GenCall{Ref: ref, ReplyTo: me, Req: req})
		sup.link(srv)
		early := func() any {
			__xar_msg := alRecvTimeout(0) // recv-match
			if __xar_msg == nil {
				return nil
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if __xar_v, ok := __xar_m.(GenCallReply); ok {
					r2 := __xar_v.Ref
					_ = r2
					reply := __xar_v.Val
					_ = reply
					if (r2 == ref) {
						return alCons(true, reply)
					}
				}
				return nil
			}
		}()
		if (!(early == nil)) {
			sup.unlink(srv)
			send(caller, GenCallReply{Ref: ref, Val: alTail(early)})
			return alSym("done")
		} else {
			mref := func() any {
				__xar_msg := alRecvTimeout(0) // recv-match
				if __xar_msg == nil {
					return 0
				} else {
					__xar_m := alAt(__xar_msg, 1)
					if (alIsPair(__xar_m) &&
						(alHead(__xar_m) == alSym("exit")) &&
						(alIsPair(alTail(__xar_m)) &&
							(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
						p := alHead(alTail(__xar_m))
						_ = p
						why := alHead(alTail(alTail(__xar_m)))
						_ = why
						if (alEqual(p, srv) && alEq(why, alSym("noproc"))) {
							m := monitor(srv)
							if numberp(m) {
								return alWrap((m + 0))
							} else {
								return -1
							}
						}
					}
					return nil
				}
			}()
			if (mref < 0) {
				late := func() any {
					__xar_msg := alRecvTimeout(0) // recv-match
					if __xar_msg == nil {
						return nil
					} else {
						__xar_m := alAt(__xar_msg, 1)
						if __xar_v, ok := __xar_m.(GenCallReply); ok {
							r2 := __xar_v.Ref
							_ = r2
							reply := __xar_v.Val
							_ = reply
							if (r2 == ref) {
								return alCons(true, reply)
							}
						}
						return nil
					}
				}()
				if (late == nil) {
					send(caller, GenCallFailed{Ref: ref})
				} else {
					send(caller, GenCallReply{Ref: ref, Val: alTail(late)})
				}
				return alSym("noproc")
			} else {
				got := genProxyWait(srv, ref, mref, timeoutMs)
				if (mref > 0) {
					otpDemonitor(mref)
				} else {
					sup.unlink(srv)
				}
				if (got == nil) {
					send(caller, GenCallFailed{Ref: ref})
				} else {
					send(caller, GenCallReply{Ref: ref, Val: alTail(got)})
				}
				return alSym("done")
			}
		}
	}
}

// Synchronous call with crash fast-fail and timeout; a monitored one-shot proxy keeps the server's
// monitor list bounded, absorbs late replies, and fast-fails if sending the request fails.
// !caps: (!io !actors)
func genCall[Q any, R any, K any](srv AlPid[GenMsg[Q, R, K]], req Q, timeoutMs int64) *R {
	if (!alTruthy(__acr_rt_pid_alive(srv))) {
		return nil
	} else {
		genFlushStale()
		var me AlPid[GenReply[R]] = self()
		ref_2 := otpFreshRef()
		tms := func() any { if (timeoutMs < 0) { return -1 }; return otpClampMs(timeoutMs) }()
		proxy := spawn(
			func() any {
				return genCallProxy(srv, req, ref_2, me, tms)
			},
			nil,
		)
		monitor(proxy)
		return recvMatchOpt(
			tms,
			alWrap((tms + 2000)),
			nil,
			(GenCallReply{Ref: r2, Val: reply})(_when, (r2 == ref_2), otpAwaitDown(proxy), reply),
			(GenCallFailed{Ref: r2})(_when, (r2 == ref_2), otpAwaitDown(proxy), nil),
			([]any{alSym("down"), p, _})(_when, alEqual(p, proxy), nil),
		)
	}
}

// Asynchronous fire-and-forget cast to a gen-server.
// !caps: !actors
func genCast[Q any, R any, K any](srv AlPid[GenMsg[Q, R, K]], msg K) bool {
	return send(srv, GenCast{Msg: msg})
}

// Cleanly stop a gen-server, returning t on stop or already-down and nil on timeout.
// The single monitor it installs is released when the server exits.
// !caps: (!io !actors)
func genStop[Q any, R any, K any](srv AlPid[GenMsg[Q, R, K]], timeoutMs int64) bool {
	genFlushStale()
	var me AlPid[GenReply[R]] = self()
	ref_2 := otpFreshRef()
	tms := otpClampMs(timeoutMs)
	mref := monitor(srv)
	send(srv, GenStop{Ref: ref_2, ReplyTo: me})
	how := func() any {
		__xar_msg := alRecvTimeout(tms) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(GenStopped); ok {
				r2 := __xar_v.Ref
				_ = r2
				if (r2 == ref_2) {
					return alSym("stopped")
				}
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if (alTruthy(pidp(p)) && alEqual(p, srv)) {
					return alSym("down")
				}
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym(":down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) &&
						(alIsPair(alTail(alTail(alTail(__xar_m)))) && (alTail(alTail(alTail(alTail(__xar_m)))) == nil))))) {
				mr := alHead(alTail(__xar_m))
				_ = mr
				if (numberp(mref) && alEqual(mr, mref)) {
					return alSym("down")
				}
			}
			return nil
		}
	}()
	if numberp(mref) {
		otpDemonitor(alWrap((mref + 0)))
	}
	if (how == nil) {
		return nil
	} else if (alEq(how, alSym("stopped")) && (!numberp(mref))) {
		__xar_msg := alRecvTimeout(1000) // recv-match
		if __xar_msg == nil {
			return true
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if (alTruthy(pidp(p)) && alEqual(p, srv)) {
					return true
				}
			}
			panic("non-exhaustive")
		}
	} else {
		return true
	}
}

// Reply messages sent by a dynamic supervisor back to callers.
type DynSupReply[M any] interface {
	isDynSupReply()
}

type DynSupStarted[M any] struct {
	Ref int64
	Cpid *AlPid[M]
}

func (DynSupStarted[M]) isDynSupReply() {}

type DynSupTermed[M any] struct {
	Ref int64
	Ok bool
}

func (DynSupTermed[M]) isDynSupReply() {}

type DynSupChildren[M any] struct {
	Ref int64
	Items []struct{ Head AlSym; Tail AlPid[M] }
}

func (DynSupChildren[M]) isDynSupReply() {}

type DynSupStopped[M any] struct {
	Ref int64
}

func (DynSupStopped[M]) isDynSupReply() {}

// Command messages accepted by a dynamic supervisor actor.
type DynSupCmd[M any] interface {
	isDynSupCmd()
}

type DynSupStartChild[M any] struct {
	Ref int64
	ReplyTo AlPid[DynSupReply[M]]
	Id AlSym
}

func (DynSupStartChild[M]) isDynSupCmd() {}

type DynSupTermChild[M any] struct {
	Ref int64
	ReplyTo AlPid[DynSupReply[M]]
	Id AlSym
}

func (DynSupTermChild[M]) isDynSupCmd() {}

type DynSupWhichChildren[M any] struct {
	Ref int64
	ReplyTo AlPid[DynSupReply[M]]
}

func (DynSupWhichChildren[M]) isDynSupCmd() {}

type DynSupStop[M any] struct {
	Ref int64
	ReplyTo AlPid[DynSupReply[M]]
}

func (DynSupStop[M]) isDynSupCmd() {}

type DynSupChildLinked[M any] struct {
	Cpid AlPid[M]
}

func (DynSupChildLinked[M]) isDynSupCmd() {}

// Supervisor bookkeeping: live children by id, children whose kill was not yet confirmed, and
// the restart timestamps inside the sliding intensity window.
type DsupState[M any] struct {
	Children map[AlSym]AlPid[M]
	Zombies map[AlSym]AlPid[M]
	RestartTs []int64
	MaxRestarts int64
	MaxSeconds int64
}

func makeDsupstate[M any](children map[AlSym]AlPid[M], zombies map[AlSym]AlPid[M], restartTs []int64, maxRestarts int64, maxSeconds int64) DsupState[M] {
	return DsupState[M]{Children: children, Zombies: zombies, RestartTs: restartTs, MaxRestarts: maxRestarts, MaxSeconds: maxSeconds}
}

// Prune restart timestamps strictly older than window-ns relative to now (overflow-proof age check).
// local
func dsupPruneTs(ts []int64, now int64, windowNs int64, acc []int64) []int64 {
	if (ts == nil) {
		return reverse(acc)
	} else if (alWrap((now - alHead(ts))) <= windowNs) {
		return dsupPruneTs(alTail(ts), now, windowNs, alCons(alHead(ts), acc))
	} else {
		return dsupPruneTs(alTail(ts), now, windowNs, acc)
	}
}

// Spawn a child that links itself to the supervisor and confirms the link before running its body,
// preventing both spurious noproc reports on fast normal exit and unlinked ghost children if killed
// immediately after dyn-sup-start-child returns.
// local
// !caps: (!actors !ef)
func dsupSpawnChild[M any, R any](supSelf AlPid[DynSupCmd[M]], body func(AlSym) R, cid AlSym) AlPid[M] {
	var c AlPid[M] = spawn(
		func() any {
			sup.link(supSelf)
			{
				var me AlPid[M] = self()
				send(supSelf, DynSupChildLinked{Cpid: me})
			}
			return body(cid)
		},
		nil,
	)
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return c
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(DynSupChildLinked); ok {
			p := __xar_v.Cpid
			_ = p
			if alEqual(p, c) {
				return c
			}
		}
		panic("non-exhaustive")
	}
}

// Await 'down for every pid in the map until the shared deadline; returns the pids still alive.
// local
// !caps: (!io !actors)
func dsupAwaitDowns[M any](waiting map[AlPid[M]]bool, deadlineNs int64) map[AlPid[M]]bool {
	if (alLen(waiting) == 0) {
		return waiting
	} else {
		rem := alWrap((deadlineNs - sysTimeNs()))
		if (rem <= 0) {
			return waiting
		} else {
			remMs := alWrap((1 + alWrap(alDiv(alWrap((rem - 1)), 1000000))))
			__xar_msg := alRecvTimeout(remMs) // recv-match
			if __xar_msg == nil {
				return waiting
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if (alIsPair(__xar_m) &&
					(alHead(__xar_m) == alSym("down")) &&
					(alIsPair(alTail(__xar_m)) &&
						(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
					p := alHead(alTail(__xar_m))
					_ = p
					if (alTruthy(pidp(p)) && alHas(waiting, p)) {
						return dsupAwaitDowns(alDel(waiting, p), deadlineNs)
					}
				}
				panic("non-exhaustive")
			}
		}
	}
}

// Monitor and kill every child pid without waiting, collecting the pids that owe a 'down.
// local
// !caps: !actors
func dsupKillPids[M any](pids []AlPid[M], acc map[AlPid[M]]bool) map[AlPid[M]]bool {
	if (pids == nil) {
		return acc
	} else {
		p := alHead(pids)
		monitor(p)
		sup.exitActor(p, alSym("kill"))
		return dsupKillPids(alTail(pids), alPut(acc, p, true))
	}
}

// Collect the pid values of a children map.
// local
func dsupPidsOf[M any](ks []AlSym, ch map[AlSym]AlPid[M], acc []AlPid[M]) []AlPid[M] {
	if (ks == nil) {
		return acc
	} else {
		return dsupPidsOf(alTail(ks), ch, alCons(ch[alHead(ks)], acc))
	}
}

// Kill all children concurrently and wait for them under one shared deadline; t when all died.
// local
// !caps: (!io !actors)
func dsupKillAll[M any](ch map[AlSym]AlPid[M], timeoutMs int64) bool {
	tms := otpClampMs(timeoutMs)
	waiting := dsupKillPids(dsupPidsOf(mapKeys(ch), ch, nil), map[any]any{})
	left := dsupAwaitDowns(waiting, alWrap((sysTimeNs() + alWrap((tms * 1000000)))))
	return (alLen(left) == 0)
}

// Kill both live children and unreaped zombies concurrently under one shared deadline.
// local
// !caps: (!io !actors)
func dsupKillBoth[M any](ch map[AlSym]AlPid[M], zs map[AlSym]AlPid[M], timeoutMs int64) bool {
	tms := otpClampMs(timeoutMs)
	allPids := dsupPidsOf(mapKeys(zs), zs, dsupPidsOf(mapKeys(ch), ch, nil))
	waiting := dsupKillPids(allPids, map[any]any{})
	left := dsupAwaitDowns(waiting, alWrap((sysTimeNs() + alWrap((tms * 1000000)))))
	return (alLen(left) == 0)
}

// Collect (pair id pid) entries from the children map tail-recursively.
// local
func dsupChildrenList[M any](ks []AlSym, ch map[AlSym]AlPid[M], acc []struct{ Head AlSym; Tail AlPid[M] }) []struct{ Head AlSym; Tail AlPid[M] } {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		return dsupChildrenList(alTail(ks), ch, alCons(alCons(k, ch[k]), acc))
	}
}

// Find the child id whose pid matches dead-pid, or nil.
// local
func dsupFindIdByPid[M any](ks []AlSym, ch map[AlSym]AlPid[M], deadPid AlPid[M]) *AlSym {
	if (ks == nil) {
		return nil
	} else if alEqual(ch[alHead(ks)], deadPid) {
		return alSliceHeadOpt(ks)
	} else {
		return dsupFindIdByPid(alTail(ks), ch, deadPid)
	}
}

// Copy a supervisor state with new children and zombie maps.
// local
func dsupWith[M any](st DsupState[M], ch map[AlSym]AlPid[M], zs map[AlSym]AlPid[M]) DsupState[M] {
	return makeDsupstate(ch, zs, dsupstateRestartTs(st), dsupstateMaxRestarts(st), dsupstateMaxSeconds(st))
}

// Forget a zombie child once its exit or down notice proves it is gone.
// local
func dsupReapZombie[M any](st DsupState[M], dead AlPid[M]) DsupState[M] {
	zs := dsupstateZombies(st)
	zid := dsupFindIdByPid(mapKeys(zs), zs, dead)
	if (zid == nil) {
		return st
	} else {
		return dsupWith(st, dsupstateChildren(st), alDel(zs, zid))
	}
}

// Dynamic supervisor loop with captured child body closure for child (re)spawning.
// local
// !caps: (!io !actors !ef)
func dsupLoop[M any, R any](body func(AlSym) R, st DsupState[M]) AlSym {
	var me AlPid[DynSupCmd[M]] = self()
	children := dsupstateChildren(st)
	zombies := dsupstateZombies(st)
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(DynSupStartChild); ok {
		ref_2 := __xar_v.Ref
		_ = ref_2
		from := __xar_v.ReplyTo
		_ = from
		cid := __xar_v.Id
		_ = cid
		if (alHas(children, cid) || alHas(zombies, cid)) {
			send(from, DynSupStarted{Ref: ref_2, Cpid: nil})
			return dsupLoop(body, st)
		} else {
			cpid := dsupSpawnChild(me, body, cid)
			send(from, DynSupStarted{Ref: ref_2, Cpid: cpid})
			return dsupLoop(body, dsupWith(st, alPut(children, cid, cpid), zombies))
		}
	}
	if __xar_v, ok := __xar_msg.(DynSupTermChild); ok {
		ref_2 := __xar_v.Ref
		_ = ref_2
		from := __xar_v.ReplyTo
		_ = from
		cid := __xar_v.Id
		_ = cid
		if (!(alHas(children, cid))) {
			send(from, DynSupTermed{Ref: ref_2, Ok: nil})
			return dsupLoop(body, st)
		} else {
			cpid := alGet(children, cid)
			dead := dsupKillAll(alPut(map[any]any{}, cid, cpid), 5000)
			send(from, DynSupTermed{Ref: ref_2, Ok: dead})
			return dsupLoop(
				body,
				dsupWith(
					st,
					alDel(children, cid),
					func() any { if alTruthy(dead) { return zombies }; return alPut(zombies, cid, cpid) }(),
				),
			)
		}
	}
	if __xar_v, ok := __xar_msg.(DynSupWhichChildren); ok {
		ref_2 := __xar_v.Ref
		_ = ref_2
		from := __xar_v.ReplyTo
		_ = from
		send(
			from,
			DynSupChildren{Ref: ref_2, Items: dsupChildrenList(mapKeys(children), children, nil)},
		)
		return dsupLoop(body, st)
	}
	if __xar_v, ok := __xar_msg.(DynSupStop); ok {
		ref_2 := __xar_v.Ref
		_ = ref_2
		from := __xar_v.ReplyTo
		_ = from
		dsupKillBoth(children, zombies, 5000)
		send(from, DynSupStopped{Ref: ref_2})
		return alSym("stopped")
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		deadPid := alHead(alTail(__xar_msg))
		_ = deadPid
		return dsupLoop(
			body,
			func() any { if alTruthy(pidp(deadPid)) { return dsupReapZombie(st, deadPid) }; return st }(),
		)
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("exit")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		deadPid := alHead(alTail(__xar_msg))
		_ = deadPid
		reason := alHead(alTail(alTail(__xar_msg)))
		_ = reason
		cid := func() any { if alTruthy(pidp(deadPid)) { return dsupFindIdByPid(mapKeys(children), children, deadPid) }; return nil }()
		if (cid == nil) {
			return dsupLoop(
				body,
				func() any { if alTruthy(pidp(deadPid)) { return dsupReapZombie(st, deadPid) }; return st }(),
			)
		} else if alEq(reason, alSym("normal")) {
			return dsupLoop(body, dsupWith(st, alDel(children, cid), zombies))
		} else {
			now := sysTimeNs()
			winSec := func() any {
				s0 := dsupstateMaxSeconds(st)
				if (s0 < 1) {
					return 1
				} else if (s0 > 1000000000) {
					return 1000000000
				} else {
					return s0
				}
			}()
			windowNs := alWrap((winSec * 1000000000))
			recent := alCons(now, dsupPruneTs(dsupstateRestartTs(st), now, windowNs, nil))
			if (alLen(recent) > dsupstateMaxRestarts(st)) {
				dsupKillBoth(alDel(children, cid), zombies, 5000)
				return alSym("max-restarts")
			} else {
				newPid := dsupSpawnChild(me, body, cid)
				return dsupLoop(
					body,
					makeDsupstate(
						alPut(children, cid, newPid),
						zombies,
						recent,
						dsupstateMaxRestarts(st),
						dsupstateMaxSeconds(st),
					),
				)
			}
		}
	}
	return dsupLoop(body, st)
}

// Spawn a dynamic supervisor whose children run child-body (given the child id) under a sliding
// restart-intensity window; each child is linked to the supervisor before its body starts.
// !caps: (!io !actors !ef)
func dynSupStart[M any, R any](maxRestarts int64, maxSeconds int64, childBody func(AlSym) R) AlPid[DynSupCmd[M]] {
	if (maxRestarts < 0) {
		panic(alCat("dyn-sup: max-restarts must be >= 0, got: ", alStr(maxRestarts)))
	} else if (maxSeconds < 1) {
		panic(alCat("dyn-sup: max-seconds must be >= 1, got: ", alStr(maxSeconds)))
	} else {
		wsec := func() any { if (maxSeconds > 1000000000) { return 1000000000 }; return maxSeconds }()
		return spawn(
			func() any {
				sup.trapExit(true)
				return dsupLoop(childBody, makeDsupstate(map[any]any{}, map[any]any{}, nil, maxRestarts, wsec))
			},
			nil,
		)
	}
}

// Discard dynamic-supervisor replies left over from earlier timed-out calls.
// local
// !caps: !actors
func dsupFlushStale[M any]() bool {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return true
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if _, ok := __xar_m.(DynSupStarted); ok {
			return dsupFlushStale()
		}
		if _, ok := __xar_m.(DynSupTermed); ok {
			return dsupFlushStale()
		}
		if _, ok := __xar_m.(DynSupChildren); ok {
			return dsupFlushStale()
		}
		if _, ok := __xar_m.(DynSupStopped); ok {
			return dsupFlushStale()
		}
		panic("non-exhaustive")
	}
}

// Emit a synchronous dynamic-supervisor RPC: fast-fail if dead, flush stale replies, match on fresh ref.
// macro
func dsupRpc(supPid any, msgCtor any, msgArgs any, replyCtor any, hasVal any) any {
	replyPat := func() any { if alTruthy(hasVal) { return []any{replyCtor, alSym("r2"), alSym("val")} }; return []any{replyCtor, alSym("r2")} }()
	replyRes := func() any { if alTruthy(hasVal) { return alSym("val") }; return true }()
	return []any{
		alSym("if"),
		[]any{alSym("not"), []any{alSym("__acr_rt_pid_alive"), supPid}},
		nil,
		[]any{
			alSym("progn"),
			[]any{alSym("dsup-flush-stale")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						[]any{alSym("me"), []any{alSym("pid"), []any{alSym("dynsupreply"), alSym("m")}}},
						[]any{alSym("self")},
					},
					[]any{alSym("ref"), []any{alSym("otp-fresh-ref")}},
				},
				[]any{
					alSym("send"),
					supPid,
					alCons(msgCtor, alCons(alSym("ref"), alCons(alSym("me"), msgArgs))),
				},
				[]any{
					alSym("recv-match"),
					[]any{replyPat, alSym(":when"), []any{alSym("fx="), alSym("r2"), alSym("ref")}, replyRes},
					[]any{[]any{alSym(":after"), 10000}, nil},
				},
			},
		},
	}
}

// Request the dynamic supervisor to start a new child by id; nil if the id is taken or still dying.
// !caps: (!io !actors)
func dynSupStartChild[M any](supPid AlPid[DynSupCmd[M]], id AlSym) *AlPid[M] {
	return dsupRpc(supPid, dynsupstartchild, id(), dynsupstarted, true)
}

// Terminate a child by id; t only when its death was confirmed, nil if unknown or not yet dead.
// !caps: (!io !actors)
func dynSupTerminateChild[M any](supPid AlPid[DynSupCmd[M]], id AlSym) bool {
	return dsupRpc(supPid, dynsuptermchild, id(), dynsuptermed, true)
}

// Query the dynamic supervisor for the current list of children as (list (pair sym pid)).
// !caps: (!io !actors)
func dynSupWhichChildren[M any](supPid AlPid[DynSupCmd[M]]) []struct{ Head AlSym; Tail AlPid[M] } {
	return dsupRpc(supPid, dynsupwhichchildren, nil, dynsupchildren, true)
}

// Cleanly stop the dynamic supervisor, killing all children concurrently (5 s shared deadline).
// !caps: (!io !actors)
func dynSupStop[M any](supPid AlPid[DynSupCmd[M]]) bool {
	return dsupRpc(supPid, dynsupstop, nil, dynsupstopped, nil)
}

// Reply messages sent from a task pool back to a submitter (TpFull: queue at max-pending).
type TaskPoolReply[R any] interface {
	isTaskPoolReply()
}

type TpResult[R any] struct {
	Ref int64
	Val R
}

func (TpResult[R]) isTaskPoolReply() {}

type TpError[R any] struct {
	Ref int64
}

func (TpError[R]) isTaskPoolReply() {}

type TpFull[R any] struct {
	Ref int64
}

func (TpFull[R]) isTaskPoolReply() {}

// Pending task entry waiting in the pool queue; deadline is absolute sys-time-ns (0 = none).
type TpPending[A any, R any] struct {
	Ref int64
	Caller AlPid[TaskPoolReply[R]]
	Arg A
	Deadline int64
}

func makeTppending[A any, R any](ref int64, caller AlPid[TaskPoolReply[R]], arg A, deadline int64) TpPending[A, R] {
	return TpPending[A, R]{Ref: ref, Caller: caller, Arg: arg, Deadline: deadline}
}

// In-flight task metadata tracked per busy worker for crash fast-fail and completion checks.
type TpInFlight[R any] struct {
	Ref int64
	Caller AlPid[TaskPoolReply[R]]
}

func makeTpinflight[R any](ref int64, caller AlPid[TaskPoolReply[R]]) TpInFlight[R] {
	return TpInFlight[R]{Ref: ref, Caller: caller}
}

// Command messages accepted by a task-pool worker actor.
type TpWorkerCmd[A any, R any] interface {
	isTpWorkerCmd()
}

type TpRunTask[A any, R any] struct {
	Ref int64
	Caller AlPid[TaskPoolReply[R]]
	Arg A
}

func (TpRunTask[A, R]) isTpWorkerCmd() {}

type TpWorkerStop[A any, R any] struct{}

func (TpWorkerStop[A, R]) isTpWorkerCmd() {}

// Command messages accepted by a task-pool dispatcher actor.
type TaskPoolCmd[A any, R any] interface {
	isTaskPoolCmd()
}

type TpSubmit[A any, R any] struct {
	Ref int64
	Caller AlPid[TaskPoolReply[R]]
	Arg A
	Deadline int64
}

func (TpSubmit[A, R]) isTaskPoolCmd() {}

type TpDone[A any, R any] struct {
	Ref int64
	Caller AlPid[TaskPoolReply[R]]
	Val R
	Worker AlPid[TpWorkerCmd[A, R]]
}

func (TpDone[A, R]) isTaskPoolCmd() {}

type TpPoolStop[A any, R any] struct{}

func (TpPoolStop[A, R]) isTaskPoolCmd() {}

// Dispatcher state: idle and all workers, busy assignments, and a bounded two-list FIFO queue.
type TpState[A any, R any] struct {
	Idle []AlPid[TpWorkerCmd[A, R]]
	All []AlPid[TpWorkerCmd[A, R]]
	Busy map[AlPid[TpWorkerCmd[A, R]]]TpInFlight[R]
	Front []TpPending[A, R]
	Back []TpPending[A, R]
	Npend int64
	MaxPend int64
}

func makeTpstate[A any, R any](idle []AlPid[TpWorkerCmd[A, R]], all []AlPid[TpWorkerCmd[A, R]], busy map[AlPid[TpWorkerCmd[A, R]]]TpInFlight[R], front []TpPending[A, R], back []TpPending[A, R], npend int64, maxPend int64) TpState[A, R] {
	return TpState[A, R]{Idle: idle, All: all, Busy: busy, Front: front, Back: back, Npend: npend, MaxPend: maxPend}
}

// Emit a make-tpstate expression replacing only the specified (:field expr) pairs on st.
// macro
func updTpstate(st any, updates ...any) any {
	sv := func() any { if symbolp(st) { return st }; return alSym("__tp_st") }()
	fields := []any{
		alCons(alSym(":idle"), alSym("tpstate-idle")),
		alCons(alSym(":all"), alSym("tpstate-all")),
		alCons(alSym(":busy"), alSym("tpstate-busy")),
		alCons(alSym(":front"), alSym("tpstate-front")),
		alCons(alSym(":back"), alSym("tpstate-back")),
		alCons(alSym(":npend"), alSym("tpstate-npend")),
		alCons(alSym(":max-pend"), alSym("tpstate-max-pend")),
	}
	findUpd := func(self any, f any, accFn any, us any) any {
		if (us == nil) {
			return []any{accFn, sv}
		} else if alEq(alHead(alHead(us)), f) {
			return alHead(alTail(alHead(us)))
		} else {
			return self(self, f, accFn, alTail(us))
		}
	}
	args := func(self any, fs any, acc any) any {
		if (fs == nil) {
			return reverse(acc)
		} else {
			return self(
				self,
				alTail(fs),
				alCons(findUpd(findUpd, alHead(alHead(fs)), alTail(alHead(fs)), updates), acc),
			)
		}
	}
	form := alCons(alSym("make-tpstate"), args(args, fields, nil))
	if symbolp(st) {
		return form
	} else {
		return []any{alSym("let"), []any{[]any{sv, st}}, form}
	}
}

// Worker actor loop: executes captured worker-fn on submitted args and reports results to the pool.
// local
// !caps: (!actors !e)
func tpWorkerLoop[A any, R any](pool AlPid[TaskPoolCmd[A, R]], workerFn func(A) R) AlSym {
	var me AlPid[TpWorkerCmd[A, R]] = self()
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(TpRunTask); ok {
		ref_2 := __xar_v.Ref
		_ = ref_2
		caller := __xar_v.Caller
		_ = caller
		arg := __xar_v.Arg
		_ = arg
		{
			result := workerFn(arg)
			send(pool, TpDone{Ref: ref_2, Caller: caller, Val: result, Worker: me})
		}
		return tpWorkerLoop(pool, workerFn)
	}
	if _, ok := __xar_msg.(TpWorkerStop); ok {
		return alSym("stopped")
	}
	return tpWorkerLoop(pool, workerFn)
}

// Send stop signal to all workers.
// local
// !caps: !actors
func tpStopWorkers[A any, R any](ws []AlPid[TpWorkerCmd[A, R]]) bool {
	if (ws == nil) {
		return true
	} else {
		send(alHead(ws), TpWorkerStop{})
		return tpStopWorkers(alTail(ws))
	}
}

// Remove a specific worker pid from a worker list.
// local
func tpRemoveWorker[A any, R any](ws []AlPid[TpWorkerCmd[A, R]], target AlPid[TpWorkerCmd[A, R]], acc []AlPid[TpWorkerCmd[A, R]]) []AlPid[TpWorkerCmd[A, R]] {
	if (ws == nil) {
		return reverse(acc)
	} else if alEqual(alHead(ws), target) {
		return tpRemoveWorker(alTail(ws), target, acc)
	} else {
		return tpRemoveWorker(alTail(ws), target, alCons(alHead(ws), acc))
	}
}

// True when pid is a member of the worker list.
// local
func tpMember[A any, R any](ws []AlPid[TpWorkerCmd[A, R]], target AlPid[TpWorkerCmd[A, R]]) bool {
	if (ws == nil) {
		return nil
	} else if alEqual(alHead(ws), target) {
		return true
	} else {
		return tpMember(alTail(ws), target)
	}
}

// Spawn one worker linked to the (exit-trapping) pool, so worker death reaches the pool as an
// exit message and pool death takes its workers down; links leave no residue on the pool.
// local
// !caps: (!actors !e)
func tpSpawnWorker[A any, R any](pool AlPid[TaskPoolCmd[A, R]], workerFn func(A) R) AlPid[TpWorkerCmd[A, R]] {
	var w AlPid[TpWorkerCmd[A, R]] = spawn(
		func() any {
			return tpWorkerLoop(pool, workerFn)
		},
		nil,
	)
	sup.link(w)
	return w
}

// Spawn n linked worker actors, collecting their typed pids.
// local
// !caps: (!actors !e)
func tpSpawnWorkers[A any, R any](pool AlPid[TaskPoolCmd[A, R]], workerFn func(A) R, n int64, acc []AlPid[TpWorkerCmd[A, R]]) []AlPid[TpWorkerCmd[A, R]] {
	if (n <= 0) {
		return acc
	} else {
		return tpSpawnWorkers(pool, workerFn, alWrap((n - 1)), alCons(tpSpawnWorker(pool, workerFn), acc))
	}
}

// Keep only non-expired pending tasks in FIFO order, counting how many survive.
// local
func tpFilterLive[A any, R any](xs []TpPending[A, R], now int64, acc []TpPending[A, R], n int64) struct{ Head []TpPending[A, R]; Tail int64 } {
	if (xs == nil) {
		return struct{ Head []TpPending[A, R]; Tail int64 }{Head: reverse(acc), Tail: n}
	} else {
		task := alHead(xs)
		dl := tppendingDeadline(task)
		if ((dl > 0) && (now > dl)) {
			return tpFilterLive(alTail(xs), now, acc, n)
		} else {
			return tpFilterLive(alTail(xs), now, alCons(task, acc), alWrap((n + 1)))
		}
	}
}

// Purge expired entries from both pending lists before enforcing max-pend so dead tasks cannot cause TpFull.
// local
func tpPurgeExpired[A any, R any](st TpState[A, R], now int64) TpState[A, R] {
	all := append(tpstateFront(st), reverse(tpstateBack(st)))
	kept := tpFilterLive(all, now, nil, 0)
	return updTpstate(st, _front(alHead(kept)), _back(nil), _npend(alTail(kept)))
}

// Pop the next pending task whose caller has not given up, dropping expired ones; returns
// (pair task-or-nil state).
// local
// !caps: !io
func tpPopLive[A any, R any](st TpState[A, R]) struct{ Head *TpPending[A, R]; Tail TpState[A, R] } {
	front := tpstateFront(st)
	back := tpstateBack(st)
	if ((front == nil) && (back == nil)) {
		return struct{ Head *TpPending[A, R]; Tail TpState[A, R] }{Head: nil, Tail: st}
	} else if (front == nil) {
		return tpPopLive(updTpstate(st, _front(reverse(back)), _back(nil)))
	} else {
		task := alHead(front)
		dl := tppendingDeadline(task)
		st1 := updTpstate(st, _front(alTail(front)), _npend(alWrap((tpstateNpend(st) - 1))))
		if ((dl > 0) && (sysTimeNs() > dl)) {
			return tpPopLive(st1)
		} else {
			return struct{ Head *TpPending[A, R]; Tail TpState[A, R] }{Head: task, Tail: st1}
		}
	}
}

// Give worker w the next live pending task, or return it to the idle list when the queue is empty.
// local
// !caps: (!io !actors)
func tpAssign[A any, R any](st TpState[A, R], w AlPid[TpWorkerCmd[A, R]]) TpState[A, R] {
	popped := tpPopLive(st)
	task := alHead(popped)
	st1 := alTail(popped)
	if (task == nil) {
		return updTpstate(st1, _idle(alCons(w, tpstateIdle(st1))))
	} else {
		send(
			w,
			TpRunTask{Ref: tppendingRef(task), Caller: tppendingCaller(task), Arg: tppendingArg(task)},
		)
		return updTpstate(
			st1,
			_busy(alPut(tpstateBusy(st1), w, makeTpinflight(tppendingRef(task), tppendingCaller(task)))),
		)
	}
}

// Reply TpError to every queued caller.
// local
// !caps: !actors
func tpFailPending[A any, R any](ps []TpPending[A, R]) bool {
	if (ps == nil) {
		return true
	} else {
		send(tppendingCaller(alHead(ps)), TpError{Ref: tppendingRef(alHead(ps))})
		return tpFailPending(alTail(ps))
	}
}

// Reply TpError to every caller with a task in flight.
// local
// !caps: !actors
func tpFailBusy[A any, R any](ks []AlPid[TpWorkerCmd[A, R]], busy map[AlPid[TpWorkerCmd[A, R]]]TpInFlight[R]) bool {
	if (ks == nil) {
		return true
	} else {
		inf := busy[alHead(ks)]
		send(tpinflightCaller(inf), TpError{Ref: tpinflightRef(inf)})
		return tpFailBusy(alTail(ks), busy)
	}
}

// Pool dispatcher recv-match TCO loop: bounded admission, validated completions, and replacement
// of any dead worker (busy or idle) so capacity is never lost.
// local
// !caps: (!io !actors !e)
func tpPoolLoop[A any, R any](poolSelf AlPid[TaskPoolCmd[A, R]], workerFn func(A) R, st TpState[A, R]) AlSym {
	idle := tpstateIdle(st)
	busy := tpstateBusy(st)
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(TpSubmit); ok {
		ref_2 := __xar_v.Ref
		_ = ref_2
		caller := __xar_v.Caller
		_ = caller
		arg := __xar_v.Arg
		_ = arg
		dl := __xar_v.Deadline
		_ = dl
		now := sysTimeNs()
		if ((dl > 0) && (now > dl)) {
			return tpPoolLoop(poolSelf, workerFn, st)
		} else if (!(idle == nil)) {
			w := alHead(idle)
			send(w, TpRunTask{Ref: ref_2, Caller: caller, Arg: arg})
			return tpPoolLoop(
				poolSelf,
				workerFn,
				updTpstate(st, _idle(alTail(idle)), _busy(alPut(busy, w, makeTpinflight(ref_2, caller)))),
			)
		} else {
			st1 := func() any { if (tpstateNpend(st) >= tpstateMaxPend(st)) { return tpPurgeExpired(st, now) }; return st }()
			if (tpstateNpend(st1) >= tpstateMaxPend(st1)) {
				send(caller, TpFull{Ref: ref_2})
				return tpPoolLoop(poolSelf, workerFn, st1)
			} else {
				return tpPoolLoop(
					poolSelf,
					workerFn,
					updTpstate(
						st1,
						_back(alCons(makeTppending(ref_2, caller, arg, dl), tpstateBack(st1))),
						_npend(alWrap((tpstateNpend(st1) + 1))),
					),
				)
			}
		}
	}
	if __xar_v, ok := __xar_msg.(TpDone); ok {
		ref_2 := __xar_v.Ref
		_ = ref_2
		caller := __xar_v.Caller
		_ = caller
		result := __xar_v.Val
		_ = result
		workerPid := __xar_v.Worker
		_ = workerPid
		if (alHas(busy, workerPid) &&
			(tpinflightRef(alGet(busy, workerPid)) == ref_2) &&
			alEqual(tpinflightCaller(alGet(busy, workerPid)), caller)) {
			send(caller, TpResult{Ref: ref_2, Val: result})
			return tpPoolLoop(
				poolSelf,
				workerFn,
				tpAssign(updTpstate(st, _busy(alDel(busy, workerPid))), workerPid),
			)
		} else {
			return tpPoolLoop(poolSelf, workerFn, st)
		}
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("exit")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		deadW := alHead(alTail(__xar_msg))
		_ = deadW
		if (alTruthy(pidp(deadW)) && alTruthy(tpMember(tpstateAll(st), deadW))) {
			busy1 := func() any {
				if alHas(busy, deadW) {
					inf := alGet(busy, deadW)
					send(tpinflightCaller(inf), TpError{Ref: tpinflightRef(inf)})
					return alDel(busy, deadW)
				} else {
					return busy
				}
			}()
			idle1 := tpRemoveWorker(idle, deadW, nil)
			all1 := tpRemoveWorker(tpstateAll(st), deadW, nil)
			newW := tpSpawnWorker(poolSelf, workerFn)
			return tpPoolLoop(
				poolSelf,
				workerFn,
				tpAssign(updTpstate(st, _idle(idle1), _all(alCons(newW, all1)), _busy(busy1)), newW),
			)
		} else {
			return tpPoolLoop(poolSelf, workerFn, st)
		}
	}
	if _, ok := __xar_msg.(TpPoolStop); ok {
		tpFailBusy(mapKeys(busy), busy)
		tpFailPending(tpstateFront(st))
		tpFailPending(reverse(tpstateBack(st)))
		tpStopWorkers(tpstateAll(st))
		return alSym("stopped")
	}
	return tpPoolLoop(poolSelf, workerFn, st)
}

// Start a task pool with at least 1 worker and at most max-pending queued tasks (>= 1);
// submissions beyond the bound are rejected immediately instead of growing the queue.
// !caps: (!io !actors !e)
func taskPoolStartOpts[A any, R any](workers int64, maxPending int64, workerFn func(A) R) AlPid[TaskPoolCmd[A, R]] {
	n := func() any { if (workers < 1) { return 1 }; return workers }()
	cap_2 := func() any { if (maxPending < 1) { return 1 }; return maxPending }()
	return spawn(
		func() any {
			sup.trapExit(true)
			var me AlPid[TaskPoolCmd[A, R]] = self()
			ws := tpSpawnWorkers(me, workerFn, n, nil)
			return tpPoolLoop(me, workerFn, makeTpstate(ws, ws, map[any]any{}, nil, nil, 0, cap_2))
		},
		nil,
	)
}

// Start a task pool with at least 1 worker green actor and the default 1024-task queue bound.
// !caps: (!io !actors !e)
func taskPoolStart[A any, R any](workers int64, workerFn func(A) R) AlPid[TaskPoolCmd[A, R]] {
	return taskPoolStartOpts(workers, 1024, workerFn)
}

// Discard task-pool replies left over from earlier timed-out submissions (submits are synchronous).
// local
// !caps: !actors
func tpFlushStale[R any]() bool {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return true
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if _, ok := __xar_m.(TpResult); ok {
			return tpFlushStale()
		}
		if _, ok := __xar_m.(TpError); ok {
			return tpFlushStale()
		}
		if _, ok := __xar_m.(TpFull); ok {
			return tpFlushStale()
		}
		panic("non-exhaustive")
	}
}

// Wait in a task-pool submit proxy for the pool reply, pool exit (link/monitor), or timeout.
// local
// !caps: (!io !actors)
func tpProxyWait[A any, R any](pool AlPid[TaskPoolCmd[A, R]], ref int64, mref int64, timeoutMs int64) TaskPoolReply[R] {
	return recvMatchOpt(
		timeoutMs,
		timeoutMs,
		TpError{Ref: ref},
		(TpResult{Ref: r2, Val: result})(_when, (r2 == ref), TpResult{Ref: ref, Val: result}),
		(TpError{Ref: r2})(_when, (r2 == ref), TpError{Ref: ref}),
		(TpFull{Ref: r2})(_when, (r2 == ref), TpFull{Ref: ref}),
		([]any{alSym("exit"), p, _})(_when, alEqual(p, pool), TpError{Ref: ref}),
		([]any{alSym(":down"), mr, _, _})(_when, ((mref > 0) && alEqual(mr, mref)), TpError{Ref: ref}),
	)
}

// One-shot submit proxy: sends TpSubmit before linking pool (so a send failure cannot propagate an
// abnormal exit into pool), then watches pool via a removable link or remote monitor.
// local
// !caps: (!io !actors)
func tpSubmitProxy[A any, R any](pool AlPid[TaskPoolCmd[A, R]], arg A, ref int64, dl int64, caller AlPid[TaskPoolReply[R]], timeoutMs int64) AlSym {
	sup.trapExit(true)
	var me AlPid[TaskPoolReply[R]] = self()
	if (!alTruthy(__acr_rt_pid_alive(pool))) {
		send(caller, TpError{Ref: ref})
		return alSym("noproc")
	} else {
		send(pool, TpSubmit{Ref: ref, Caller: me, Arg: arg, Deadline: dl})
		sup.link(pool)
		early := func() any {
			__xar_msg := alRecvTimeout(0) // recv-match
			if __xar_msg == nil {
				return nil
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if __xar_v, ok := __xar_m.(TpResult); ok {
					r2 := __xar_v.Ref
					_ = r2
					result := __xar_v.Val
					_ = result
					if (r2 == ref) {
						return TpResult{Ref: ref, Val: result}
					}
				}
				if __xar_v, ok := __xar_m.(TpError); ok {
					r2 := __xar_v.Ref
					_ = r2
					if (r2 == ref) {
						return TpError{Ref: ref}
					}
				}
				if __xar_v, ok := __xar_m.(TpFull); ok {
					r2 := __xar_v.Ref
					_ = r2
					if (r2 == ref) {
						return TpFull{Ref: ref}
					}
				}
				return nil
			}
		}()
		if (!(early == nil)) {
			sup.unlink(pool)
			send(caller, early)
			return alSym("done")
		} else {
			mref := func() any {
				__xar_msg := alRecvTimeout(0) // recv-match
				if __xar_msg == nil {
					return 0
				} else {
					__xar_m := alAt(__xar_msg, 1)
					if (alIsPair(__xar_m) &&
						(alHead(__xar_m) == alSym("exit")) &&
						(alIsPair(alTail(__xar_m)) &&
							(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
						p := alHead(alTail(__xar_m))
						_ = p
						why := alHead(alTail(alTail(__xar_m)))
						_ = why
						if (alEqual(p, pool) && alEq(why, alSym("noproc"))) {
							m := monitor(pool)
							if numberp(m) {
								return alWrap((m + 0))
							} else {
								return -1
							}
						}
					}
					return nil
				}
			}()
			if (mref < 0) {
				late := func() any {
					__xar_msg := alRecvTimeout(0) // recv-match
					if __xar_msg == nil {
						return TpError{Ref: ref}
					} else {
						__xar_m := alAt(__xar_msg, 1)
						if __xar_v, ok := __xar_m.(TpResult); ok {
							r2 := __xar_v.Ref
							_ = r2
							result := __xar_v.Val
							_ = result
							if (r2 == ref) {
								return TpResult{Ref: ref, Val: result}
							}
						}
						if __xar_v, ok := __xar_m.(TpError); ok {
							r2 := __xar_v.Ref
							_ = r2
							if (r2 == ref) {
								return TpError{Ref: ref}
							}
						}
						if __xar_v, ok := __xar_m.(TpFull); ok {
							r2 := __xar_v.Ref
							_ = r2
							if (r2 == ref) {
								return TpFull{Ref: ref}
							}
						}
						return nil
					}
				}()
				send(caller, late)
				return alSym("noproc")
			} else {
				rep := tpProxyWait(pool, ref, mref, timeoutMs)
				if (mref > 0) {
					otpDemonitor(mref)
				} else {
					sup.unlink(pool)
				}
				send(caller, rep)
				return alSym("done")
			}
		}
	}
}

// Submit a serializable argument and block until result, worker/pool crash, full queue, or timeout
// (nil for all failures); a task still queued at its deadline is dropped unexecuted.
// !caps: (!io !actors)
func taskPoolSubmit[A any, R any](pool AlPid[TaskPoolCmd[A, R]], arg A, timeoutMs int64) *R {
	if (!alTruthy(__acr_rt_pid_alive(pool))) {
		return nil
	} else {
		tpFlushStale()
		var me AlPid[TaskPoolReply[R]] = self()
		ref_2 := otpFreshRef()
		tms := func() any { if (timeoutMs < 0) { return -1 }; return otpClampMs(timeoutMs) }()
		dl := func() any { if (tms < 0) { return 0 }; return alWrap((sysTimeNs() + alWrap((tms * 1000000)))) }()
		proxy := spawn(
			func() any {
				return tpSubmitProxy(pool, arg, ref_2, dl, me, tms)
			},
			nil,
		)
		monitor(proxy)
		return recvMatchOpt(
			tms,
			alWrap((tms + 2000)),
			nil,
			(TpResult{Ref: r2, Val: result})(_when, (r2 == ref_2), otpAwaitDown(proxy), result),
			(TpError{Ref: r2})(_when, (r2 == ref_2), otpAwaitDown(proxy), nil),
			(TpFull{Ref: r2})(_when, (r2 == ref_2), otpAwaitDown(proxy), nil),
			([]any{alSym("down"), p, _})(_when, alEqual(p, proxy), nil),
		)
	}
}

// Stop the task pool: queued and in-flight callers get TpError, then all workers stop.
// !caps: !actors
func taskPoolStop[A any, R any](pool AlPid[TaskPoolCmd[A, R]]) bool {
	return send(pool, TpPoolStop{})
}

// Message protocol accepted by pub-sub subscribers: published events or control tags.
type PubSubSubMsg[Q any] interface {
	isPubSubSubMsg()
}

type PsEvent[Q any] struct {
	Topic AlSym
	Payload Q
}

func (PsEvent[Q]) isPubSubSubMsg() {}

type PsCtrl[Q any] struct {
	Tag AlSym
}

func (PsCtrl[Q]) isPubSubSubMsg() {}

// Reply messages sent by a pub-sub actor back to callers.
type PubSubReply interface {
	isPubSubReply()
}

type PubSubStopped struct {
	Ref int64
}

func (PubSubStopped) isPubSubReply() {}

// Command messages accepted by a pub-sub actor.
type PubSubCmd[Q any] interface {
	isPubSubCmd()
}

type PsSubscribe[Q any] struct {
	Topic AlSym
	Sub AlPid[PubSubSubMsg[Q]]
}

func (PsSubscribe[Q]) isPubSubCmd() {}

type PsUnsubscribe[Q any] struct {
	Topic AlSym
	Sub AlPid[PubSubSubMsg[Q]]
}

func (PsUnsubscribe[Q]) isPubSubCmd() {}

type PsPublish[Q any] struct {
	Topic AlSym
	Payload Q
}

func (PsPublish[Q]) isPubSubCmd() {}

type PsStop[Q any] struct {
	Ref int64
	ReplyTo AlPid[PubSubReply]
}

func (PsStop[Q]) isPubSubCmd() {}

// Remove a subscriber pid from all topics in the topic map.
// local
func psEvictFromAll[P any](topics map[AlSym]map[P]bool, ks []AlSym, dead P) map[AlSym]map[P]bool {
	if (ks == nil) {
		return topics
	} else {
		k := alHead(ks)
		subs := topics[k]
		subs1 := func() any { if alHas(subs, dead) { return alDel(subs, dead) }; return subs }()
		topics1 := func() any { if (alLen(subs1) == 0) { return alDel(topics, k) }; return alPut(topics, k, subs1) }()
		return psEvictFromAll(topics1, alTail(ks), dead)
	}
}

// True when pid is still subscribed to any topic.
// local
func psSubscribedP[P any](topics map[AlSym]map[P]bool, ks []AlSym, who P) bool {
	if (ks == nil) {
		return nil
	} else if alHas(topics[alHead(ks)], who) {
		return true
	} else {
		return psSubscribedP(topics, alTail(ks), who)
	}
}

// Deliver one event, dropping it for a subscriber whose mailbox is full: a send that raises
// (ALIEN_ACR_MAX_MBOX back-pressure) must never crash the broker shared by every subscriber.
// local
// !caps: (!actors !try)
func psTrySend[Q any](sub AlPid[PubSubSubMsg[Q]], msg PubSubSubMsg[Q]) bool {
	r := xaTry(
		func() bool {
			send(sub, msg)
			return true
		},
	)
	return (vecp(r) && alEq(alAt(r, 0), alSym("ok")))
}

// Send a message to each subscriber pid for a topic (lossy only for overloaded subscribers).
// local
// !caps: (!actors !try)
func psFanout[Q any](ks []AlPid[PubSubSubMsg[Q]], topic AlSym, payload Q) bool {
	if (ks == nil) {
		return true
	} else {
		psTrySend(alHead(ks), PsEvent[Q]{Topic: topic, Payload: payload})
		return psFanout(alTail(ks), topic, payload)
	}
}

// Cancel and forget the remote monitor of a subscriber that left its last topic. A local monitor (ref 0)
// cannot be cancelled, so its entry stays until the subscriber's 'down and a re-subscribe reuses it
// instead of stacking one more uncancellable monitor per subscribe/unsubscribe cycle.
// local
// !caps: !actors
func psPrune[Q any](topics map[AlSym]map[AlPid[PubSubSubMsg[Q]]]bool, monitored map[AlPid[PubSubSubMsg[Q]]]int64, who AlPid[PubSubSubMsg[Q]]) map[AlPid[PubSubSubMsg[Q]]]int64 {
	if (alHas(monitored, who) &&
		(monitored[who] > 0) &&
		(!(alTruthy(psSubscribedP(topics, mapKeys(topics), who))))) {
		otpDemonitor(monitored[who])
		return alNarrow[map[AlPid[PubSubSubMsg[Q]]]int64](alDel(monitored, who))
	} else {
		return monitored
	}
}

// Give a stopping caller time to drain its mailbox before dropping an undeliverable acknowledgment.
// local
// !caps: (!actors !try)
func psAckStop(to_2 AlPid[PubSubReply], reply PubSubReply, retries int64) bool {
	r := xaTry(
		func() any {
			return send(to_2, reply)
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		return true
	} else if (retries <= 0) {
		return nil
	} else {
		__xar_msg := alRecvTimeout(10) // recv-match
		if __xar_msg == nil {
			return psAckStop(to_2, reply, alWrap((retries - 1)))
		} else {
			panic("non-exhaustive")
		}
	}
}

// Pub-sub monitor bookkeeping without spawning an actor: a local subscriber (monitor ref 0) stays in the
// monitored set after leaving its last topic, since its runtime monitor cannot be cancelled and a new one
// per re-subscribe would leak, and a subscriber still in another topic keeps its local or remote entry.
// !caps: !actors
func acrOtpSelfCheck() bool {
	var who AlPid[PubSubSubMsg[string]] = self()
	topics := alPut(map[any]any{}, alSym("other"), alPut(map[any]any{}, who, true))
	local := alPut(map[any]any{}, who, 0)
	remote := alPut(map[any]any{}, who, 7)
	return (alHas(psPrune(map[any]any{}, local, who), who) &&
		alHas(psPrune(topics, local, who), who) &&
		alHas(psPrune(topics, remote, who), who))
}

// Pub-sub actor main recv-match TCO loop managing topics, subscribers, and monitors; monitored maps each
// watched subscriber to its remote monitor ref (pruned on its last unsubscribe) or 0 for a local monitor
// (kept until its 'down, since the runtime cannot cancel it).
//   Runtime monitor delivery is best effort when the broker mailbox fills;
//   an explicit unsubscribe does not depend on a monitor notice.
// local
// !caps: (!actors !try)
func psLoop[Q any](topics map[AlSym]map[AlPid[PubSubSubMsg[Q]]]bool, monitored map[AlPid[PubSubSubMsg[Q]]]int64) AlSym {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(PsSubscribe); ok {
		topic := __xar_v.Topic
		_ = topic
		subscriber := __xar_v.Sub
		_ = subscriber
		subs := func() any { if alHas(topics, topic) { return topics[topic] }; return map[any]any{} }()
		subs1 := alPut(subs, subscriber, true)
		topics1 := alPut(topics, topic, subs1)
		monitored1 := func() any {
			if alHas(monitored, subscriber) {
				return monitored
			} else {
				mr := monitor(subscriber)
				return alPut(monitored, subscriber, func() any { if numberp(mr) { return alWrap((mr + 0)) }; return 0 }())
			}
		}()
		return psLoop(topics1, monitored1)
	}
	if __xar_v, ok := __xar_msg.(PsUnsubscribe); ok {
		topic := __xar_v.Topic
		_ = topic
		subscriber := __xar_v.Sub
		_ = subscriber
		if alHas(topics, topic) {
			subs := topics[topic]
			subs1 := func() any { if alHas(subs, subscriber) { return alDel(subs, subscriber) }; return subs }()
			topics1 := func() any { if (alLen(subs1) == 0) { return alDel(topics, topic) }; return alPut(topics, topic, subs1) }()
			return psLoop(topics1, psPrune(topics1, monitored, subscriber))
		} else {
			return psLoop(topics, monitored)
		}
	}
	if __xar_v, ok := __xar_msg.(PsPublish); ok {
		topic := __xar_v.Topic
		_ = topic
		payload := __xar_v.Payload
		_ = payload
		if alHas(topics, topic) {
			subs := topics[topic]
			psFanout(mapKeys(subs), topic, payload)
			return psLoop(topics, monitored)
		} else {
			return psLoop(topics, monitored)
		}
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		deadPid := alHead(alTail(__xar_msg))
		_ = deadPid
		if (alTruthy(pidp(deadPid)) && alHas(monitored, deadPid)) {
			return psLoop(psEvictFromAll(topics, mapKeys(topics), deadPid), alDel(monitored, deadPid))
		} else {
			return psLoop(topics, monitored)
		}
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym(":down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) &&
				(alIsPair(alTail(alTail(alTail(__xar_msg)))) &&
					(alTail(alTail(alTail(alTail(__xar_msg)))) == nil))))) {
		mr := alHead(alTail(__xar_msg))
		_ = mr
		deadPid := alHead(alTail(alTail(__xar_msg)))
		_ = deadPid
		if (alTruthy(pidp(deadPid)) && alHas(monitored, deadPid) && alEqual(monitored[deadPid], mr)) {
			return psLoop(psEvictFromAll(topics, mapKeys(topics), deadPid), alDel(monitored, deadPid))
		} else {
			return psLoop(topics, monitored)
		}
	}
	if __xar_v, ok := __xar_msg.(PsStop); ok {
		ref_2 := __xar_v.Ref
		_ = ref_2
		from := __xar_v.ReplyTo
		_ = from
		psAckStop(from, PubSubStopped{Ref: ref_2}, 50)
		return alSym("stopped")
	}
	return psLoop(topics, monitored)
}

// Start a pub-sub actor managing topic subscriptions with automatic dead-subscriber eviction; it needs
// !try because fanout drops (rather than crashes on) events for subscribers whose mailbox is full.
// !caps: (!actors !try)
func pubsubStart[Q any]() AlPid[PubSubCmd[Q]] {
	return spawn(
		func() any {
			return psLoop(map[any]any{}, map[any]any{})
		},
		nil,
	)
}

// Subscribe a pid to a topic on the pub-sub actor.
// !caps: !actors
func pubsubSubscribe[Q any](ps AlPid[PubSubCmd[Q]], topic AlSym, subscriber AlPid[PubSubSubMsg[Q]]) bool {
	return send(ps, PsSubscribe{Topic: topic, Sub: subscriber})
}

// Unsubscribe a pid from a topic on the pub-sub actor.
// !caps: !actors
func pubsubUnsubscribe[Q any](ps AlPid[PubSubCmd[Q]], topic AlSym, subscriber AlPid[PubSubSubMsg[Q]]) bool {
	return send(ps, PsUnsubscribe{Topic: topic, Sub: subscriber})
}

// Publish a message to all subscribers of a topic.
// !caps: !actors
func pubsubPublish[Q any](ps AlPid[PubSubCmd[Q]], topic AlSym, msg Q) bool {
	return send(ps, PsPublish{Topic: topic, Payload: msg})
}

// Discard pub-sub stop replies left over from earlier timed-out calls.
// local
// !caps: !actors
func psFlushStale() bool {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return true
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if _, ok := __xar_m.(PubSubStopped); ok {
			return psFlushStale()
		}
		panic("non-exhaustive")
	}
}

// Request broker shutdown and wait for its acknowledgment, preserving unrelated caller messages.
// !caps: (!io !actors)
func pubsubStop[Q any](ps AlPid[PubSubCmd[Q]]) bool {
	if (!alTruthy(__acr_rt_pid_alive(ps))) {
		return nil
	} else {
		psFlushStale()
		var me AlPid[PubSubReply] = self()
		ref_2 := otpFreshRef()
		send(ps, PsStop{Ref: ref_2, ReplyTo: me})
		__xar_msg := alRecvTimeout(5000) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(PubSubStopped); ok {
				r2 := __xar_v.Ref
				_ = r2
				if (r2 == ref_2) {
					return true
				}
			}
			panic("non-exhaustive")
		}
	}
}

