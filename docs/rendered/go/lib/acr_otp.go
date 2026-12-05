// [Alien pure view (go) | 57 fns, 14 structs | 46 effectful]
// effects: spawn=7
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
	default:
		return 0
	}
}
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alGet(m map[any]any, k any) any { return m[k] }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_otp

// export: genmsg, genreply, gen-start, gen-call, gen-cast, gen-stop, dynsupcmd, dynsupreply, dyn-sup-start, dyn-sup-start-child, dyn-sup-terminate-child, dyn-sup-which-children, dyn-sup-stop, taskpoolcmd, taskpoolreply, tpworkercmd, tpdone, task-pool-start, task-pool-start-opts, task-pool-submit, task-pool-stop, pubsubcmd, pubsubreply, pubsubsubmsg, psevent, psctrl, pubsub-start, pubsub-subscribe, pubsub-unsubscribe, pubsub-publish, pubsub-stop, acr-otp-self-check

// import acr_supervisor as sup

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

// Cancel an active remote monitor by reference to avoid stale down messages.
// local
// !caps: !actors
func otpDemonitor(ref int64) bool {
	return __acr_rt_demonitor(ref)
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
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		req := __xar_v.Req
		_ = req
		result := handleCall(state, req)
		newState := alHead(result)
		reply := alTail(result)
		send(from, GenCallReply{Ref: ref, Val: reply})
		return genSrvLoop(newState, handleCall, handleCast)
	}
	if __xar_v, ok := __xar_msg.(GenCast); ok {
		msg := __xar_v.Msg
		_ = msg
		newState := handleCast(state, msg)
		return genSrvLoop(newState, handleCall, handleCast)
	}
	if __xar_v, ok := __xar_msg.(GenStop); ok {
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		send(from, GenStopped{Ref: ref})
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

// Wait in a call proxy for the reply, the server's exit (link or remote monitor), or the timeout.
// local
// !caps: (!io !actors)
func genProxyWait[Q any, R any, K any](srv AlPid[GenMsg[Q, R, K]], ref int64, mref int64, timeoutMs int64) *struct{ Head bool; Tail R } {
	if (timeoutMs < 0) {
		__xar_msg := alRecv() // recv-match
		if __xar_v, ok := __xar_msg.(GenCallReply); ok {
			r2 := __xar_v.Ref
			_ = r2
			reply := __xar_v.Val
			_ = reply
			if (r2 == ref) {
				return alCons(true, reply)
			}
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("exit")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			p := alHead(alTail(__xar_msg))
			_ = p
			if alEqual(p, srv) {
				return nil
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
			if ((mref > 0) && alEqual(mr, mref)) {
				return nil
			}
		}
		panic("non-exhaustive")
	} else {
		__xar_msg := alRecvTimeout(timeoutMs) // recv-match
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
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("exit")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if alEqual(p, srv) {
					return nil
				}
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym(":down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) &&
						(alIsPair(alTail(alTail(alTail(__xar_m)))) && (alTail(alTail(alTail(alTail(__xar_m)))) == nil))))) {
				mr := alHead(alTail(__xar_m))
				_ = mr
				if ((mref > 0) && alEqual(mr, mref)) {
					return nil
				}
			}
			panic("non-exhaustive")
		}
	}
}

// One-shot call proxy: watches srv through a removable link (or a cancellable remote monitor),
// forwards exactly one outcome to the caller, and exits so late replies are dropped with it.
// local
// !caps: (!io !actors)
func genCallProxy[Q any, R any, K any](srv AlPid[GenMsg[Q, R, K]], req Q, ref int64, caller AlPid[GenReply[R]], timeoutMs int64) AlSym {
	sup.trapExit(true)
	sup.link(srv)
	var me AlPid[GenReply[R]] = self()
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
		send(caller, GenCallFailed{Ref: ref})
		return alSym("noproc")
	} else {
		send(srv, GenCall{Ref: ref, ReplyTo: me, Req: req})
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

// Synchronous call with crash fast-fail and timeout; a one-shot proxy keeps the server's monitor
// list bounded (no per-call monitor) and absorbs replies that arrive after the timeout.
// !caps: (!io !actors)
func genCall[Q any, R any, K any](srv AlPid[GenMsg[Q, R, K]], req Q, timeoutMs int64) *R {
	genFlushStale()
	var me AlPid[GenReply[R]] = self()
	ref := sysTimeNs()
	_p := spawn(
		func() any {
			return genCallProxy(srv, req, ref, me, timeoutMs)
		},
		nil,
	)
	if (timeoutMs < 0) {
		__xar_msg := alRecv() // recv-match
		if __xar_v, ok := __xar_msg.(GenCallReply); ok {
			r2 := __xar_v.Ref
			_ = r2
			reply := __xar_v.Val
			_ = reply
			if (r2 == ref) {
				return reply
			}
		}
		if __xar_v, ok := __xar_msg.(GenCallFailed); ok {
			r2 := __xar_v.Ref
			_ = r2
			if (r2 == ref) {
				return nil
			}
		}
		panic("non-exhaustive")
	} else {
		__xar_msg := alRecvTimeout(alWrap((timeoutMs + 2000))) // recv-match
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
					return reply
				}
			}
			if __xar_v, ok := __xar_m.(GenCallFailed); ok {
				r2 := __xar_v.Ref
				_ = r2
				if (r2 == ref) {
					return nil
				}
			}
			panic("non-exhaustive")
		}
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
	ref := sysTimeNs()
	mref := monitor(srv)
	send(srv, GenStop{Ref: ref, ReplyTo: me})
	how := func() any {
		__xar_msg := alRecvTimeout(timeoutMs) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(GenStopped); ok {
				r2 := __xar_v.Ref
				_ = r2
				if (r2 == ref) {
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

// Prune restart timestamps older than the sliding window cutoff.
// local
func dsupPruneTs(ts []int64, cutoff int64, acc []int64) []int64 {
	if (ts == nil) {
		return reverse(acc)
	} else if (alHead(ts) >= cutoff) {
		return dsupPruneTs(alTail(ts), cutoff, alCons(alHead(ts), acc))
	} else {
		return dsupPruneTs(alTail(ts), cutoff, acc)
	}
}

// Spawn a child that links itself to the supervisor before running its body, so a fast
// normal exit can never race the link into a spurious noproc crash report.
// local
// !caps: (!actors !ef)
func dsupSpawnChild[M any, R any](supSelf AlPid[DynSupCmd[M]], body func(AlSym) R, cid AlSym) AlPid[M] {
	var c AlPid[M] = spawn(
		func() any {
			sup.link(supSelf)
			return body(cid)
		},
		nil,
	)
	return c
}

// Await 'down for every pid in the map until the shared deadline; returns the pids still alive.
// local
// !caps: (!io !actors)
func dsupAwaitDowns[M any](waiting map[AlPid[M]]bool, deadlineNs int64) map[AlPid[M]]bool {
	if (alLen(waiting) == 0) {
		return waiting
	} else {
		remMs := alDiv((deadlineNs - sysTimeNs()), 1000000)
		if (remMs <= 0) {
			return waiting
		} else {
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
		return dsupPidsOf(alTail(ks), ch, alCons(alGet(ch, alHead(ks)), acc))
	}
}

// Kill all children concurrently and wait for them under one shared deadline; t when all died.
// local
// !caps: (!io !actors)
func dsupKillAll[M any](ch map[AlSym]AlPid[M], timeoutMs int64) bool {
	waiting := dsupKillPids(dsupPidsOf(mapKeys(ch), ch, nil), map[any]any{})
	left := dsupAwaitDowns(waiting, (sysTimeNs() + (timeoutMs * 1000000)))
	return (alLen(left) == 0)
}

// Collect (pair id pid) entries from the children map tail-recursively.
// local
func dsupChildrenList[M any](ks []AlSym, ch map[AlSym]AlPid[M], acc []struct{ Head AlSym; Tail AlPid[M] }) []struct{ Head AlSym; Tail AlPid[M] } {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		return dsupChildrenList(alTail(ks), ch, alCons(alCons(k, alGet(ch, k)), acc))
	}
}

// Find the child id whose pid matches dead-pid, or nil.
// local
func dsupFindIdByPid[M any](ks []AlSym, ch map[AlSym]AlPid[M], deadPid AlPid[M]) *AlSym {
	if (ks == nil) {
		return nil
	} else if alEqual(alGet(ch, alHead(ks)), deadPid) {
		return alHead(ks)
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
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		cid := __xar_v.Id
		_ = cid
		if (alHas(children, cid) || alHas(zombies, cid)) {
			send(from, DynSupStarted{Ref: ref, Cpid: nil})
			return dsupLoop(body, st)
		} else {
			cpid := dsupSpawnChild(me, body, cid)
			send(from, DynSupStarted{Ref: ref, Cpid: cpid})
			return dsupLoop(body, dsupWith(st, alPut(children, cid, cpid), zombies))
		}
	}
	if __xar_v, ok := __xar_msg.(DynSupTermChild); ok {
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		cid := __xar_v.Id
		_ = cid
		if (!(alHas(children, cid))) {
			send(from, DynSupTermed{Ref: ref, Ok: nil})
			return dsupLoop(body, st)
		} else {
			cpid := alGet(children, cid)
			dead := dsupKillAll(alPut(map[any]any{}, cid, cpid), 5000)
			send(from, DynSupTermed{Ref: ref, Ok: dead})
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
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		send(from, DynSupChildren{Ref: ref, Items: dsupChildrenList(mapKeys(children), children, nil)})
		return dsupLoop(body, st)
	}
	if __xar_v, ok := __xar_msg.(DynSupStop); ok {
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		dsupKillAll(children, 5000)
		send(from, DynSupStopped{Ref: ref})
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
			windowNs := (dsupstateMaxSeconds(st) * 1000000000)
			cutoff := (now - windowNs)
			recent := alCons(now, dsupPruneTs(dsupstateRestartTs(st), cutoff, nil))
			if (alLen(recent) > dsupstateMaxRestarts(st)) {
				dsupKillAll(alDel(children, cid), 5000)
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
	return spawn(
		func() any {
			sup.trapExit(true)
			return dsupLoop(childBody, makeDsupstate(map[any]any{}, map[any]any{}, nil, maxRestarts, maxSeconds))
		},
		nil,
	)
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

// Request the dynamic supervisor to start a new child by id; nil if the id is taken or still dying.
// !caps: (!io !actors)
func dynSupStartChild[M any](supPid AlPid[DynSupCmd[M]], id AlSym) *AlPid[M] {
	dsupFlushStale()
	var me AlPid[DynSupReply[M]] = self()
	ref := sysTimeNs()
	send(supPid, DynSupStartChild{Ref: ref, ReplyTo: me, Id: id})
	__xar_msg := alRecvTimeout(10000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(DynSupStarted); ok {
			r2 := __xar_v.Ref
			_ = r2
			cpid := __xar_v.Cpid
			_ = cpid
			if (r2 == ref) {
				return cpid
			}
		}
		panic("non-exhaustive")
	}
}

// Terminate a child by id; t only when its death was confirmed, nil if unknown or not yet dead.
// !caps: (!io !actors)
func dynSupTerminateChild[M any](supPid AlPid[DynSupCmd[M]], id AlSym) bool {
	dsupFlushStale()
	var me AlPid[DynSupReply[M]] = self()
	ref := sysTimeNs()
	send(supPid, DynSupTermChild{Ref: ref, ReplyTo: me, Id: id})
	__xar_msg := alRecvTimeout(10000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(DynSupTermed); ok {
			r2 := __xar_v.Ref
			_ = r2
			ok := __xar_v.Ok
			_ = ok
			if (r2 == ref) {
				return ok
			}
		}
		panic("non-exhaustive")
	}
}

// Query the dynamic supervisor for the current list of children as (list (pair sym pid)).
// !caps: (!io !actors)
func dynSupWhichChildren[M any](supPid AlPid[DynSupCmd[M]]) []struct{ Head AlSym; Tail AlPid[M] } {
	dsupFlushStale()
	var me AlPid[DynSupReply[M]] = self()
	ref := sysTimeNs()
	send(supPid, DynSupWhichChildren{Ref: ref, ReplyTo: me})
	__xar_msg := alRecvTimeout(10000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(DynSupChildren); ok {
			r2 := __xar_v.Ref
			_ = r2
			result := __xar_v.Items
			_ = result
			if (r2 == ref) {
				return result
			}
		}
		panic("non-exhaustive")
	}
}

// Cleanly stop the dynamic supervisor, killing all children concurrently (5 s shared deadline).
// !caps: (!io !actors)
func dynSupStop[M any](supPid AlPid[DynSupCmd[M]]) bool {
	dsupFlushStale()
	var me AlPid[DynSupReply[M]] = self()
	ref := sysTimeNs()
	send(supPid, DynSupStop{Ref: ref, ReplyTo: me})
	__xar_msg := alRecvTimeout(10000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(DynSupStopped); ok {
			r2 := __xar_v.Ref
			_ = r2
			if (r2 == ref) {
				return true
			}
		}
		panic("non-exhaustive")
	}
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

// Worker actor loop: executes captured worker-fn on submitted args and reports results to the pool.
// local
// !caps: (!actors !e)
func tpWorkerLoop[A any, R any](pool AlPid[TaskPoolCmd[A, R]], workerFn func(A) R) AlSym {
	var me AlPid[TpWorkerCmd[A, R]] = self()
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(TpRunTask); ok {
		ref := __xar_v.Ref
		_ = ref
		caller := __xar_v.Caller
		_ = caller
		arg := __xar_v.Arg
		_ = arg
		{
			result := workerFn(arg)
			send(pool, TpDone{Ref: ref, Caller: caller, Val: result, Worker: me})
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

// Copy a pool state with replaced queue fields.
// local
func tpWithQueue[A any, R any](st TpState[A, R], front []TpPending[A, R], back []TpPending[A, R], npend int64) TpState[A, R] {
	return makeTpstate(
		tpstateIdle(st),
		tpstateAll(st),
		tpstateBusy(st),
		front,
		back,
		npend,
		tpstateMaxPend(st),
	)
}

// Pop the next pending task whose caller has not given up, dropping expired ones; returns
// (pair task-or-nil state).
// local
// !caps: !io
func tpPopLive[A any, R any](st TpState[A, R]) struct{ Head *TpPending[A, R]; Tail TpState[A, R] } {
	front := tpstateFront(st)
	back := tpstateBack(st)
	if ((front == nil) && (back == nil)) {
		return alCons(nil, st)
	} else if (front == nil) {
		return tpPopLive(tpWithQueue(st, reverse(back), nil, tpstateNpend(st)))
	} else {
		task := alHead(front)
		dl := tppendingDeadline(task)
		st1 := tpWithQueue(st, alTail(front), back, alWrap((tpstateNpend(st) - 1)))
		if ((dl > 0) && (sysTimeNs() > dl)) {
			return tpPopLive(st1)
		} else {
			return alCons(task, st1)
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
		return makeTpstate(
			alCons(w, tpstateIdle(st1)),
			tpstateAll(st1),
			tpstateBusy(st1),
			tpstateFront(st1),
			tpstateBack(st1),
			tpstateNpend(st1),
			tpstateMaxPend(st1),
		)
	} else {
		send(
			w,
			TpRunTask{Ref: tppendingRef(task), Caller: tppendingCaller(task), Arg: tppendingArg(task)},
		)
		return makeTpstate(
			tpstateIdle(st1),
			tpstateAll(st1),
			alPut(tpstateBusy(st1), w, makeTpinflight(tppendingRef(task), tppendingCaller(task))),
			tpstateFront(st1),
			tpstateBack(st1),
			tpstateNpend(st1),
			tpstateMaxPend(st1),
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
		inf := alGet(busy, alHead(ks))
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
		ref := __xar_v.Ref
		_ = ref
		caller := __xar_v.Caller
		_ = caller
		arg := __xar_v.Arg
		_ = arg
		dl := __xar_v.Deadline
		_ = dl
		if (!(idle == nil)) {
			w := alHead(idle)
			send(w, TpRunTask{Ref: ref, Caller: caller, Arg: arg})
			return tpPoolLoop(
				poolSelf,
				workerFn,
				makeTpstate(
					alTail(idle),
					tpstateAll(st),
					alPut(busy, w, makeTpinflight(ref, caller)),
					tpstateFront(st),
					tpstateBack(st),
					tpstateNpend(st),
					tpstateMaxPend(st),
				),
			)
		} else if (tpstateNpend(st) >= tpstateMaxPend(st)) {
			send(caller, TpFull{Ref: ref})
			return tpPoolLoop(poolSelf, workerFn, st)
		} else {
			return tpPoolLoop(
				poolSelf,
				workerFn,
				tpWithQueue(
					st,
					tpstateFront(st),
					alCons(makeTppending(ref, caller, arg, dl), tpstateBack(st)),
					alWrap((tpstateNpend(st) + 1)),
				),
			)
		}
	}
	if __xar_v, ok := __xar_msg.(TpDone); ok {
		ref := __xar_v.Ref
		_ = ref
		caller := __xar_v.Caller
		_ = caller
		result := __xar_v.Val
		_ = result
		workerPid := __xar_v.Worker
		_ = workerPid
		if (alHas(busy, workerPid) &&
			(tpinflightRef(alGet(busy, workerPid)) == ref) &&
			alEqual(tpinflightCaller(alGet(busy, workerPid)), caller)) {
			send(caller, TpResult{Ref: ref, Val: result})
			return tpPoolLoop(
				poolSelf,
				workerFn,
				tpAssign(
					makeTpstate(
						idle,
						tpstateAll(st),
						alDel(busy, workerPid),
						tpstateFront(st),
						tpstateBack(st),
						tpstateNpend(st),
						tpstateMaxPend(st),
					),
					workerPid,
				),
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
				tpAssign(
					makeTpstate(
						idle1,
						alCons(newW, all1),
						busy1,
						tpstateFront(st),
						tpstateBack(st),
						tpstateNpend(st),
						tpstateMaxPend(st),
					),
					newW,
				),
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

// Submit a serializable argument and block until result, worker crash, full queue, or timeout
// (nil for all failures); a task still queued at its deadline is dropped unexecuted.
// !caps: (!io !actors)
func taskPoolSubmit[A any, R any](pool AlPid[TaskPoolCmd[A, R]], arg A, timeoutMs int64) *R {
	tpFlushStale()
	var me AlPid[TaskPoolReply[R]] = self()
	ref := sysTimeNs()
	dl := func() any { if (timeoutMs < 0) { return 0 }; return alWrap((ref + alWrap((timeoutMs * 1000000)))) }()
	send(pool, TpSubmit{Ref: ref, Caller: me, Arg: arg, Deadline: dl})
	if (timeoutMs < 0) {
		__xar_msg := alRecv() // recv-match
		if __xar_v, ok := __xar_msg.(TpResult); ok {
			r2 := __xar_v.Ref
			_ = r2
			result := __xar_v.Val
			_ = result
			if (r2 == ref) {
				return result
			}
		}
		if __xar_v, ok := __xar_msg.(TpError); ok {
			r2 := __xar_v.Ref
			_ = r2
			if (r2 == ref) {
				return nil
			}
		}
		if __xar_v, ok := __xar_msg.(TpFull); ok {
			r2 := __xar_v.Ref
			_ = r2
			if (r2 == ref) {
				return nil
			}
		}
		panic("non-exhaustive")
	} else {
		__xar_msg := alRecvTimeout(timeoutMs) // recv-match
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
					return result
				}
			}
			if __xar_v, ok := __xar_m.(TpError); ok {
				r2 := __xar_v.Ref
				_ = r2
				if (r2 == ref) {
					return nil
				}
			}
			if __xar_v, ok := __xar_m.(TpFull); ok {
				r2 := __xar_v.Ref
				_ = r2
				if (r2 == ref) {
					return nil
				}
			}
			panic("non-exhaustive")
		}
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
		subs := alGet(topics, k)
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
	} else if alHas(alGet(topics, alHead(ks)), who) {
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
		(alGet(monitored, who) > 0) &&
		(!(alTruthy(psSubscribedP(topics, mapKeys(topics), who))))) {
		otpDemonitor(alGet(monitored, who))
		return alDel(monitored, who)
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
		subs := func() any { if alHas(topics, topic) { return alGet(topics, topic) }; return map[any]any{} }()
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
			subs := alGet(topics, topic)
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
			subs := alGet(topics, topic)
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
		if (alTruthy(pidp(deadPid)) && alHas(monitored, deadPid) && alEqual(alGet(monitored, deadPid), mr)) {
			return psLoop(psEvictFromAll(topics, mapKeys(topics), deadPid), alDel(monitored, deadPid))
		} else {
			return psLoop(topics, monitored)
		}
	}
	if __xar_v, ok := __xar_msg.(PsStop); ok {
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		psAckStop(from, PubSubStopped{Ref: ref}, 50)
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

// Request broker shutdown and wait for its acknowledgment, preserving unrelated caller messages.
// !caps: (!io !actors)
func pubsubStop[Q any](ps AlPid[PubSubCmd[Q]]) bool {
	var me AlPid[PubSubReply] = self()
	ref := sysTimeNs()
	send(ps, PsStop{Ref: ref, ReplyTo: me})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(PubSubStopped); ok {
			r2 := __xar_v.Ref
			_ = r2
			if (r2 == ref) {
				return true
			}
		}
		panic("non-exhaustive")
	}
}

