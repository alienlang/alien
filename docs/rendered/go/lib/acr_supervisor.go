// [Alien pure view (go) | 40 fns, 1 structs | 27 effectful]
// effects: spawn=2
package acr_supervisor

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
func alApply(fn any, args any) any { _ = args; return fn }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_supervisor

// export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts, acr-child-spec, start-supervisor-typed, start-supervisor-typed-opts, childspec, suppid, supnotice, supctl, supstrategy

// Closed set of restart strategies; sup-check-strategy narrows a caller's sym into it, so the
// supervisor loop dispatches with an exhaustive case and an unknown strategy never reaches it.
type SupStrategy = AlSym /* 'one-for-one | 'one-for-all | 'rest-for-one */

// Validated restart budget: max-restarts in the intensity window is never negative.
type SupRestarts = int64 /* refine n: (>= n 0) */

// Validated intensity window length in seconds (or nanoseconds once scaled): always at least 1.
type SupWindow = int64 /* refine n: (>= n 1) */

// Supervised child handle: the supervisor itself only ever sends the 'start gate symbol to a child
// (links, monitors, and exit signals carry no mailbox message), so children are (pid sym) handles.
type SupPid = AlPid[AlSym]

// Child id as carried in specs, notices, and summaries: the symbol of the documented
// (list id fn args) child-spec convention (ids of other types still flow through the gradual lookup).
type ChildId = AlSym

// Statically typed supervised child: an id plus the nullary entry thunk the supervisor starts and
// restarts. The !e parameter publishes that thunk's capabilities, so starting it needs no dynamic call.
type ChildSpec[I any, R any] struct {
	Id I
	Start func() R
}

func makeChildspec[I any, R any](id I, start func() R) ChildSpec[I, R] {
	return ChildSpec[I, R]{Id: id, Start: start}
}

// Running supervised child record carrying live pid, child id, and the spec that (re)starts it.
type ChildEntry[I any, R any] = []any

// Child summary pair (list id pid) sent in sup-ready, children, and children-restarted notices.
type ChildSummaryItem = struct{ Head ChildId; Tail []SupPid }

// Split result around a crashed child: #(reversed-prefix-entries crashed-entry suffix-entries).
type ChildSplit[I any, R any] = []any

// Parent notice protocol: the (list tag ...) notices a supervisor sends to the actor that started it
// (sup-ready, children, child-done, child-restarted, children-restarted, sup-max-restarts, sup-stopped),
// whose elements are tags and ids, pids, restart counts, and child summaries.
type SupNotice = []any /* AlSym | int64 | SupPid | []ChildSummaryItem */

// Supervisor control protocol: bare 'stop or list-shaped requests ((list 'stop reply-to),
// (list 'which-children reply-to)) carrying a (pid SupNotice) reply handle.
type SupCtl = any /* AlSym | []any */

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !actors
func __acr_rt_link[M any](p AlPid[M]) bool {
	_s := self()
	return alEq(p, _s)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p).
// local
// !caps: !actors
func __acr_rt_unlink[M any](p AlPid[M]) bool {
	_s := self()
	return alEq(p, _s)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag).
// local
// !caps: !actors
func __acr_rt_trap_exit(flag bool) bool {
	_s := self()
	if alTruthy(flag) {
		return true
	} else {
		panic("non-exhaustive")
	}
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason).
// local
// !caps: !actors
func __acr_rt_exit_signal[M any, A any](p AlPid[M], reason A) bool {
	_s := self()
	if alEq(p, _s) {
		return (!(reason == nil))
	} else {
		return true
	}
}

// Establish a bidirectional supervision link between the current actor and target pid p,
// whose message protocol m stays opaque to the link.
// !caps: !actors
func link[M any](p AlPid[M]) bool {
	return __acr_rt_link(p)
}

// Remove a bidirectional supervision link between the current actor and target pid p.
// !caps: !actors
func unlink[M any](p AlPid[M]) bool {
	return __acr_rt_unlink(p)
}

// Enable or disable exit trapping on the current actor, returning the previous boolean state.
// !caps: !actors
func trapExit(flag bool) bool {
	return __acr_rt_trap_exit(flag)
}

// Send a supervision exit signal with reason to target pid p (an exit signal is not a mailbox
// message, so p's own protocol m is unconstrained).
// !caps: !actors
func exitActor[M any, A any](p AlPid[M], reason A) bool {
	return __acr_rt_exit_signal(p, reason)
}

// Gate the child until its link is installed, even if its body exits immediately.
// The spec's !e instantiation keeps the entry call statically checked instead of dynamic.
// local
// !caps: (!actors !e)
func supSpawnChild[I any, R any](spec ChildSpec[I, R]) SupPid {
	p := spawn(
		func() any {
			recv()
			return childspecStart(spec)()
		},
		nil,
	)
	link(p)
	send(p, alSym("start"))
	return p
}

// Check that apply can consume the argument list before starting any actors.
// local
func supProperListP[A any](xs0 A) bool {
	xs := func() any { if (0 == 1) { return alSym("xs") }; return xs0 }()
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return supProperListP(alTail(xs))
	} else {
		return nil
	}
}

// Return t iff child id cid already appears in seen (by structural equality).
// local
func supIdMemP[A any](cid A, seen []A) bool {
	if (seen == nil) {
		return nil
	} else if alEqual(cid, alHead(seen)) {
		return true
	} else {
		return supIdMemP(cid, alTail(seen))
	}
}

// Validate every legacy child spec synchronously before spawning: proper spec list, exact
// (list id fn args) shape, callable fn, proper args list, and unique child ids across the supervisor.
// local
func supValidateSpecs[E any](specs []E, seen []E) bool {
	if (specs == nil) {
		return true
	} else if (!pairp(specs)) {
		panic("supervisor: child-specs must be a proper list")
	} else {
		sp0 := alHead(specs)
		sp := func() any { if (0 == 1) { return alSym("spec") }; return sp0 }()
		if (!(pairp(sp) &&
			pairp(alTail(sp)) &&
			pairp(alTail(alTail(sp))) &&
			(alTail(alTail(alTail(sp))) == nil))) {
			panic("supervisor: child spec must be (list id fn args)")
		} else if (!(alTruthy(functionp(nth(1, sp))))) {
			panic(alCat("supervisor: child fn must be callable for id: ", alStr(nth(0, sp))))
		} else if (!(alTruthy(supProperListP(nth(2, sp))))) {
			panic(alCat("supervisor: child args must be a proper list for id: ", alStr(nth(0, sp))))
		} else if alTruthy(supIdMemP(nth(0, sp), seen)) {
			panic(alCat("supervisor: duplicate child id: ", alStr(nth(0, sp))))
		} else {
			return supValidateSpecs(alTail(specs), alCons(nth(0, sp), seen))
		}
	}
}

// Reject duplicate child ids among typed child specs (by structural equality) before spawning anything.
// local
// !caps: !e
func supCheckTypedIds[I any, R any](specs []ChildSpec[I, R], seen []I) bool {
	if (specs == nil) {
		return true
	} else if alTruthy(supIdMemP(childspecId(alHead(specs)), seen)) {
		panic(alCat("supervisor: duplicate child id: ", alStr(childspecId(alHead(specs)))))
	} else {
		return supCheckTypedIds(alTail(specs), alCons(childspecId(alHead(specs)), seen))
	}
}

// Validate restart-intensity bounds: max-restarts >= 0 and max-seconds >= 1.
// local
func supCheckIntensity(maxRestarts int64, maxSeconds int64) bool {
	if (maxRestarts < 0) {
		panic(alCat("supervisor: max-restarts must be >= 0, got: ", alStr(maxRestarts)))
	} else if (maxSeconds < 1) {
		panic(alCat("supervisor: max-seconds must be >= 1, got: ", alStr(maxSeconds)))
	} else {
		return true
	}
}

// Spawn and link every validated child spec, preserving declaration order.
// local
// !caps: (!actors !e)
func supSpawnAll[I any, R any](specs []ChildSpec[I, R], acc []ChildEntry[I, R]) []ChildEntry[I, R] {
	if (specs == nil) {
		return reverse(acc)
	} else {
		sp := alHead(specs)
		cpid := supSpawnChild(sp)
		return supSpawnAll(
			alTail(specs),
			alCons([]any{cpid, nth(0, []any{childspecId(sp), alSym("id")}), sp}, acc),
		)
	}
}

// Respawn and link every child from existing ChildEntry tuples, preserving spec order.
// local
// !caps: (!actors !e)
func supRespawnAll[I any, R any](entries []ChildEntry[I, R], acc []ChildEntry[I, R]) []ChildEntry[I, R] {
	if (entries == nil) {
		return reverse(acc)
	} else {
		ent := alHead(entries)
		sp := alAt(ent, 2)
		cpid := supSpawnChild(sp)
		return supRespawnAll(alTail(entries), alCons([]any{cpid, alAt(ent, 1), sp}, acc))
	}
}

// Collect (list id pid) pairs for all currently supervised children.
// local
// !caps: !e
func supChildSummary[I any, R any](children []ChildEntry[I, R], acc []ChildSummaryItem) []ChildSummaryItem {
	if (children == nil) {
		return reverse(acc)
	} else {
		ent := alHead(children)
		return supChildSummary(alTail(children), alCons(alCons(alAt(ent, 1), alCons(alAt(ent, 0), nil)), acc))
	}
}

// Reverse child entry list xs onto acc without allocating an intermediate reversed list.
// local
// !caps: !e
func supRevAppend[I any, R any](xs []ChildEntry[I, R], acc []ChildEntry[I, R]) []ChildEntry[I, R] {
	if (xs == nil) {
		return acc
	} else {
		return supRevAppend(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Block until a 'down notice arrives for cpid, re-sending untrappable 'kill every 250ms,
// then drain any stale (exit cpid _) signal already queued in the supervisor mailbox.
// local
// !caps: !actors
func supAwaitDown(cpid SupPid) bool {
	done := func() any {
		__xar_msg := alRecvTimeout(250) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if alEqual(p, cpid) {
					return true
				}
			}
			return nil
		}
	}()
	if alTruthy(done) {
		{
			__xar_msg := alRecvTimeout(0) // recv-match
			if __xar_msg == nil {
				_ = nil
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if ((alIsPair(__xar_m) &&
						(alHead(__xar_m) == alSym("exit")) &&
						(alIsPair(alTail(__xar_m)) &&
							(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) &&
					func() bool { p := alHead(alTail(__xar_m)); _ = p; return alEqual(p, cpid) }()) {
					p := alHead(alTail(__xar_m))
					_ = p
					_ = true
				}
			}
		}
		return true
	} else {
		exitActor(cpid, alSym("kill"))
		return supAwaitDown(cpid)
	}
}

// Terminate children sequentially in list order (callers pass reversed spec order): monitor, unlink,
// send untrappable 'kill, and await 'down for each child before stopping the next, so old children are
// dead before replacements spawn or stop confirmation is sent.
// local
// !caps: !actors
func supKillAll[I any, R any](children []ChildEntry[I, R]) bool {
	if (children == nil) {
		return true
	} else {
		cpid := alAt(alHead(children), 0)
		monitor(cpid)
		unlink(cpid)
		exitActor(cpid, alSym("kill"))
		supAwaitDown(cpid)
		return supKillAll(alTail(children))
	}
}

// Split children around target-pid into #(prefix-rev entry suffix) in a single pass, or nil if absent.
// local
// !caps: !e
func supSplitAt[I any, R any](children []ChildEntry[I, R], targetPid SupPid, prefixRev []ChildEntry[I, R]) *ChildSplit[I, R] {
	if (children == nil) {
		return nil
	} else if alEqual(alAt(alHead(children), 0), targetPid) {
		return []any{prefixRev, alHead(children), alTail(children)}
	} else {
		return supSplitAt(alTail(children), targetPid, alCons(alHead(children), prefixRev))
	}
}

// Prune newest-first restart timestamps strictly older than window-ns relative to now,
// using overflow-proof age comparison (now - t0 <= window-ns) and stopping at the first expired entry.
// local
func supPruneTs(tsList []int64, now int64, windowNs int64, acc []int64) []int64 {
	if (tsList == nil) {
		return reverse(acc)
	} else {
		t0 := alHead(tsList)
		if (alWrap((now - t0)) <= windowNs) {
			return supPruneTs(alTail(tsList), now, windowNs, alCons(t0, acc))
		} else {
			return reverse(acc)
		}
	}
}

// Narrow a caller-supplied strategy symbol into SupStrategy, aborting on unsupported strategy names.
// local
func supCheckStrategy(strategy AlSym) SupStrategy {
	__xar_case_k := strategy
	switch __xar_case_k {
	case alSym("one-for-one"):
		return alSym("one-for-one")
	case alSym("one-for-all"):
		return alSym("one-for-all")
	case alSym("rest-for-one"):
		return alSym("rest-for-one")
	default:
		panic(alCat("supervisor: unsupported strategy: ", alStr(strategy)))
	}
}

// Build a typed parent notice as cons cells, preserving the wire order without a runtime builder.
// macro
func supSendNotice(parent any, tag any, fields ...any) any {
	cells := func(loop any, xs any, acc any) any {
		if (xs == nil) {
			return acc
		} else {
			return loop(loop, alTail(xs), []any{alSym("cons"), alHead(xs), acc})
		}
	}
	return []any{alSym("send"), parent, []any{alSym("cons"), tag, cells(cells, reverse(fields), nil)}}
}

// one-for-one: respawn only the crashed entry in place and report child-restarted to the parent.
// local
// !caps: (!actors !e)
func supRestartOne[I any, R any](parent AlPid[SupNotice], entry ChildEntry[I, R], prefixRev []ChildEntry[I, R], suffix []ChildEntry[I, R], recentCount int64) []ChildEntry[I, R] {
	spec := alAt(entry, 2)
	newPid := supSpawnChild(spec)
	nextChildren := supRevAppend(prefixRev, alCons([]any{newPid, alAt(entry, 1), spec}, suffix))
	supSendNotice(
		parent,
		alSym("child-restarted"),
		alAt(entry, 1),
		alAt(entry, 0),
		newPid,
		recentCount,
	)
	return nextChildren
}

// one-for-all: kill every surviving sibling (newest first), respawn all children in spec order,
// and report children-restarted with the fresh child summary.
// local
// !caps: (!actors !e)
func supRestartAll[I any, R any](parent AlPid[SupNotice], children []ChildEntry[I, R], entry ChildEntry[I, R], prefixRev []ChildEntry[I, R], suffix []ChildEntry[I, R], recentCount int64) []ChildEntry[I, R] {
	supKillAll(supRevAppend(suffix, prefixRev))
	nextChildren := supRespawnAll(children, nil)
	supSendNotice(
		parent,
		alSym("children-restarted"),
		alSym("one-for-all"),
		alAt(entry, 1),
		alAt(entry, 0),
		supChildSummary(nextChildren, nil),
		recentCount,
	)
	return nextChildren
}

// rest-for-one: kill the siblings started after the crashed child (newest first), respawn the crashed
// child and those siblings in spec order, and report children-restarted with the fresh child summary.
// local
// !caps: (!actors !e)
func supRestartRest[I any, R any](parent AlPid[SupNotice], entry ChildEntry[I, R], prefixRev []ChildEntry[I, R], suffix []ChildEntry[I, R], recentCount int64) []ChildEntry[I, R] {
	supKillAll(reverse(suffix))
	nextChildren := supRevAppend(prefixRev, supRespawnAll(alCons(entry, suffix), nil))
	supSendNotice(
		parent,
		alSym("children-restarted"),
		alSym("rest-for-one"),
		alAt(entry, 1),
		alAt(entry, 0),
		supChildSummary(nextChildren, nil),
		recentCount,
	)
	return nextChildren
}

// Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
// Parent notices are consed so every element checks against the typed SupNotice handle protocol.
// local
// !caps: (!io !actors !e)
func supLoop[I any, R any](parent AlPid[SupNotice], strategy SupStrategy, children []ChildEntry[I, R], restartTs []int64, maxRestarts SupRestarts, windowNs SupWindow) AlSym {
	msg := recv()
	if alEq(msg, alSym("stop")) {
		supKillAll(reverse(children))
		supSendNotice(parent, alSym("sup-stopped"), self())
		return alSym("stopped")
	} else if (!pairp(msg)) {
		return supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs)
	} else {
		tag := alHead(msg)
		rest1 := alTail(msg)
		if (alEq(tag, alSym("exit")) && pairp(rest1) && pairp(alTail(rest1))) {
			deadPid := alHead(rest1)
			reason := alHead(alTail(rest1))
			if (!alTruthy(pidp(deadPid))) {
				return supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs)
			} else if alEqual(deadPid, parent) {
				supKillAll(reverse(children))
				if alEq(reason, alSym("normal")) {
					return alSym("parent-exit")
				} else {
					panic(alCat("supervisor: parent exited: ", alStr(reason)))
				}
			} else {
				sp := supSplitAt(children, deadPid, nil)
				if (sp == nil) {
					return supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs)
				} else {
					prefixRev := alAt(sp, 0)
					entry := alAt(sp, 1)
					suffix := alAt(sp, 2)
					childPid := alAt(entry, 0)
					cid := alAt(entry, 1)
					if alEq(reason, alSym("normal")) {
						supSendNotice(parent, alSym("child-done"), cid, childPid)
						return supLoop(parent, strategy, supRevAppend(prefixRev, suffix), restartTs, maxRestarts, windowNs)
					} else {
						now := sysTimeNs()
						recent := alCons(now, supPruneTs(restartTs, now, windowNs, nil))
						recentCount := alLen(recent)
						if (recentCount > maxRestarts) {
							supKillAll(supRevAppend(suffix, prefixRev))
							supSendNotice(parent, alSym("sup-max-restarts"), cid, childPid, alWrap((recentCount - 1)))
							return alSym("max-restarts")
						} else {
							return supLoop(
								parent,
								strategy,
								func() any {
									__xar_case_k := strategy
									switch __xar_case_k {
									case alSym("one-for-one"):
										return supRestartOne(parent, entry, prefixRev, suffix, recentCount)
									case alSym("one-for-all"):
										return supRestartAll(parent, children, entry, prefixRev, suffix, recentCount)
									case alSym("rest-for-one"):
										return supRestartRest(parent, entry, prefixRev, suffix, recentCount)
									default:
										return nil
									}
								}(),
								recent,
								maxRestarts,
								windowNs,
							)
						}
					}
				}
			}
		} else if (alEq(tag, alSym("which-children")) && pairp(rest1)) {
			{
				replyTo := alHead(rest1)
				if alTruthy(pidp(replyTo)) {
					send(replyTo, []any{alSym("children"), supChildSummary(children, nil)})
				}
			}
			return supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs)
		} else if (alEq(tag, alSym("stop")) && pairp(rest1)) {
			supKillAll(reverse(children))
			{
				replyTo := alHead(rest1)
				if alTruthy(pidp(replyTo)) {
					send(replyTo, []any{alSym("sup-stopped"), self()})
				} else {
					supSendNotice(parent, alSym("sup-stopped"), self())
				}
			}
			return alSym("stopped")
		} else {
			return supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs)
		}
	}
}

// Supervisor actor entry: enables trap-exit, precomputes the clamped restart window, spawns/links
// children, notifies parent, and loops.
// local
// !caps: (!io !actors !e)
func supEntry[I any, R any](parent AlPid[SupNotice], strategy SupStrategy, childSpecs []ChildSpec[I, R], maxRestarts SupRestarts, maxSeconds SupWindow) AlSym {
	trapExit(true)
	winSec := func() any {
		if (maxSeconds < 1) {
			return 1
		} else if (maxSeconds > 1000000000) {
			return 1000000000
		} else {
			return maxSeconds
		}
	}()
	windowNs := alWrap((winSec * 1000000000))
	children := supSpawnAll(childSpecs, nil)
	supSendNotice(parent, alSym("sup-ready"), self(), supChildSummary(children, nil))
	return supLoop(parent, strategy, children, nil, maxRestarts, windowNs)
}

// Spawn the supervisor actor itself, which owns starting and restarting the given specs.
// local
// !caps: (!io !actors !e)
func supStart[I any, R any](parent AlPid[SupNotice], strategy SupStrategy, childSpecs []ChildSpec[I, R], maxRestarts SupRestarts, maxSeconds SupWindow) AlPid[SupCtl] {
	return spawn(
		func() any {
			return supEntry(parent, strategy, childSpecs, maxRestarts, maxSeconds)
		},
		nil,
	)
}

// Verify that a dynamically supplied typed child spec is a ChildSpec built by acr-child-spec.
// make-ChildSpec is module-private and acr-child-spec guards its start thunk as a function.
// local
func supTypedSpecP[A any](spec0 A) bool {
	spec := func() any { if (0 == 1) { return alSym("spec") }; return spec0 }()
	return childspecP(spec)
}

// Walk a typed child-spec list dynamically so malformed elements or dotted tails fail synchronously.
// local
func supCheckTypedSpecsLoop[A any](specs0 A) bool {
	specs := func() any { if (0 == 1) { return alSym("specs") }; return specs0 }()
	if (specs == nil) {
		return true
	} else if (!pairp(specs)) {
		panic("supervisor: typed child specs must be a proper list")
	} else if alTruthy(supTypedSpecP(alHead(specs))) {
		return supCheckTypedSpecsLoop(alTail(specs))
	} else {
		panic("supervisor: typed child spec must be a ChildSpec created by acr-child-spec")
	}
}

// Reject a malformed typed child-spec list in the caller before spawning the supervisor or children.
// local
// !caps: !e
func supCheckTypedSpecs[I any, R any](specs []ChildSpec[I, R]) bool {
	return supCheckTypedSpecsLoop(specs)
}

// Build a typed child spec for start-supervisor-typed from an id and a nullary entry thunk.
// Taking !e here is what stops a pure caller from smuggling in an effectful child.
// !caps: !e
func acrChildSpec[I any, R any](id I, start func() R) ChildSpec[I, R] {
	return makeChildspec(id, start)
}

// Start a supervisor over typed child specs with an explicit sliding intensity window
// (max-restarts in max-seconds). Every child start is checked through !e, so nothing here is dynamic.
// !caps: (!io !actors !e)
func startSupervisorTypedOpts[I any, R any](strategy AlSym, childSpecs []ChildSpec[I, R], maxRestarts int64, maxSeconds int64) AlPid[SupCtl] {
	supCheckIntensity(maxRestarts, maxSeconds)
	supCheckTypedSpecs(childSpecs)
	supCheckTypedIds(childSpecs, nil)
	return supStart(self(), supCheckStrategy(strategy), childSpecs, maxRestarts, maxSeconds)
}

// Start a supervisor over typed child specs with the default 60-second restart-intensity window.
// !caps: (!io !actors !e)
func startSupervisorTyped[I any, R any](strategy AlSym, childSpecs []ChildSpec[I, R], maxRestarts int64) AlPid[SupCtl] {
	return startSupervisorTypedOpts(strategy, childSpecs, maxRestarts, 60)
}

// Child spec built from a legacy untyped (list id fn args) entry: its callable publishes no effects,
// so only this adapter is instantiated at !dyn and pays for dynamic application.
type LegacySpec[I any, R any] = ChildSpec[I, R]

// Convert one validated legacy child spec into a ChildSpec whose thunk applies fn to args.
// local
// !caps: !dyn
func legacyChildSpec[E any, I any, R any](spec0 E) LegacySpec[I, R] {
	spec := nth(0, []any{spec0, alSym("spec")})
	cfn := nth(1, spec)
	cargs := nth(2, spec)
	return makeChildspec(
		nth(0, spec),
		func() any {
			return alApply(cfn, cargs)
		},
	)
}

// Convert a validated legacy child-spec list into typed specs, preserving declaration order.
// local
// !caps: !dyn
func legacyChildSpecs[E any, I any, R any](specs []E, acc []LegacySpec[I, R]) []LegacySpec[I, R] {
	if (specs == nil) {
		return reverse(acc)
	} else {
		return legacyChildSpecs(alTail(specs), alCons(legacyChildSpec(alHead(specs)), acc))
	}
}

// Validate restart limits and the complete legacy child list in the caller, then start the supervisor on
// typed specs.
// local
// !caps: (!io !actors !dyn)
func supStartLegacy[E any](parent AlPid[SupNotice], strategy SupStrategy, childSpecs []E, maxRestarts int64, maxSeconds int64) AlPid[SupCtl] {
	supCheckIntensity(maxRestarts, maxSeconds)
	supValidateSpecs(childSpecs, nil)
	return supStart(parent, strategy, legacyChildSpecs(childSpecs, nil), maxRestarts, maxSeconds)
}

// Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
// child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
// !caps: (!io !actors !dyn)
func startSupervisorOpts[E any](strategy AlSym, childSpecs []E, maxRestarts int64, maxSeconds int64) AlPid[SupCtl] {
	return supStartLegacy(self(), supCheckStrategy(strategy), childSpecs, maxRestarts, maxSeconds)
}

// Start a supervisor actor with a default 60-second sliding restart-intensity window.
// Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
// !caps: (!io !actors !dyn)
func startSupervisor[S any, E any](strategyOrParent S, childSpecs []E, maxRestarts int64) AlPid[SupCtl] {
	if alTruthy(pidp(strategyOrParent)) {
		parent := nth(0, []any{strategyOrParent, alSym("pid")})
		return supStartLegacy(parent, alSym("one-for-one"), childSpecs, maxRestarts, 60)
	} else if symbolp(strategyOrParent) {
		return supStartLegacy(
			self(),
			supCheckStrategy(alSym(alStr(strategyOrParent))),
			childSpecs,
			maxRestarts,
			60,
		)
	} else {
		panic(alCat("supervisor: expected strategy symbol or parent pid, got: ", alStr(strategyOrParent)))
	}
}

