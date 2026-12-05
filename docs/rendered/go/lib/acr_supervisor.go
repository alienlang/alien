// [Alien pure view (go) | 36 fns, 1 structs | 26 effectful]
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
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alApply(fn any, args any) any { _ = args; return fn }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_supervisor

// export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts, acr-child-spec, start-supervisor-typed, start-supervisor-typed-opts, childspec, suppid, supnotice, supctl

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

// Split result around a crashed child: #(prefix-entries crashed-entry suffix-entries).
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

// A child spec is exactly three fields, with a callable and proper argument list.
// local
func supChildSpecP[A any](spec0 A) bool {
	spec := func() any { if (0 == 1) { return alSym("spec") }; return spec0 }()
	__xar_m := spec
	if (alIsPair(__xar_m) &&
		(alIsPair(alTail(__xar_m)) &&
			(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
		fn := alHead(alTail(__xar_m))
		_ = fn
		args := alHead(alTail(alTail(__xar_m)))
		_ = args
		return alAnd(functionp(fn), func() any { return supProperListP(args) })
	}
	return nil
}

// Reject a malformed child spec before starting the supervisor or any of its children.
// local
func supCheckChildSpecs[E any](specs []E) bool {
	if (specs == nil) {
		return true
	} else if alTruthy(supChildSpecP(alHead(specs))) {
		return supCheckChildSpecs(alTail(specs))
	} else {
		panic("supervisor: child spec must be (list id fn args)")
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

// Look up a child entry by pid, or return nil.
// local
// !caps: !e
func supFindChild[I any, R any](children []ChildEntry[I, R], targetPid SupPid) *ChildEntry[I, R] {
	if (children == nil) {
		return nil
	} else if alEqual(alAt(alHead(children), 0), targetPid) {
		return alHead(children)
	} else {
		return supFindChild(alTail(children), targetPid)
	}
}

// Remove the child entry matching dead-pid from children.
// local
// !caps: !e
func supRemoveChild[I any, R any](children []ChildEntry[I, R], deadPid SupPid, acc []ChildEntry[I, R]) []ChildEntry[I, R] {
	if (children == nil) {
		return reverse(acc)
	} else {
		ent := alHead(children)
		if alEqual(alAt(ent, 0), deadPid) {
			return supRemoveChild(alTail(children), deadPid, acc)
		} else {
			return supRemoveChild(alTail(children), deadPid, alCons(ent, acc))
		}
	}
}

// Replace the pid of the child entry matching dead-pid with new-pid.
// local
// !caps: !e
func supReplaceChild[I any, R any](children []ChildEntry[I, R], deadPid SupPid, newPid SupPid, acc []ChildEntry[I, R]) []ChildEntry[I, R] {
	if (children == nil) {
		return reverse(acc)
	} else {
		ent := alHead(children)
		if alEqual(alAt(ent, 0), deadPid) {
			return supReplaceChild(
				alTail(children),
				deadPid,
				newPid,
				alCons([]any{newPid, alAt(ent, 1), alAt(ent, 2)}, acc),
			)
		} else {
			return supReplaceChild(alTail(children), deadPid, newPid, alCons(ent, acc))
		}
	}
}

// Monitor, unlink, and send untrappable 'kill to every child in children order before awaiting exits.
// local
// !caps: !actors
func supSendKills[I any, R any](children []ChildEntry[I, R]) bool {
	if (children == nil) {
		return true
	} else {
		cpid := alAt(alHead(children), 0)
		monitor(cpid)
		unlink(cpid)
		exitActor(cpid, alSym("kill"))
		return supSendKills(alTail(children))
	}
}

// Block until a 'down notice arrives for cpid, re-sending 'kill every 5s until it terminates.
// local
// !caps: !actors
func supAwaitDown(cpid SupPid) bool {
	done := func() any {
		__xar_msg := alRecvTimeout(5000) // recv-match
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
		return true
	} else {
		exitActor(cpid, alSym("kill"))
		return supAwaitDown(cpid)
	}
}

// Wait for every child in children to deliver its 'down notice.
// local
// !caps: !actors
func supAwaitAll[I any, R any](children []ChildEntry[I, R]) bool {
	if (children == nil) {
		return true
	} else {
		supAwaitDown(alAt(alHead(children), 0))
		return supAwaitAll(alTail(children))
	}
}

// Monitor, unlink, and send untrappable 'kill to all children first, then await every 'down
// notice so old children are dead before replacements spawn or stop confirmation is sent.
// local
// !caps: !actors
func supKillAll[I any, R any](children []ChildEntry[I, R]) bool {
	supSendKills(children)
	return supAwaitAll(children)
}

// Split children around target-pid into #(prefix entry suffix) preserving spec order, or nil if absent.
// local
// !caps: !e
func supSplitAt[I any, R any](children []ChildEntry[I, R], targetPid SupPid, prefixRev []ChildEntry[I, R]) *ChildSplit[I, R] {
	if (children == nil) {
		return nil
	} else if alEqual(alAt(alHead(children), 0), targetPid) {
		return []any{reverse(prefixRev), alHead(children), alTail(children)}
	} else {
		return supSplitAt(alTail(children), targetPid, alCons(alHead(children), prefixRev))
	}
}

// Prune restart timestamps strictly older than cutoff (now - window_ns).
// local
func supPruneTs(tsList []int64, cutoff int64, acc []int64) []int64 {
	if (tsList == nil) {
		return reverse(acc)
	} else {
		t0 := alHead(tsList)
		if (t0 >= cutoff) {
			return supPruneTs(alTail(tsList), cutoff, alCons(t0, acc))
		} else {
			return supPruneTs(alTail(tsList), cutoff, acc)
		}
	}
}

// Validate supervision restart strategy symbol, aborting on unsupported strategy names.
// local
func supCheckStrategy(strategy AlSym) AlSym {
	if (alEq(strategy, alSym("one-for-one")) ||
		alEq(strategy, alSym("one-for-all")) ||
		alEq(strategy, alSym("rest-for-one"))) {
		return strategy
	} else {
		panic(alCat("supervisor: unsupported strategy: ", alStr(strategy)))
	}
}

// Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
// Parent notices are consed so every element checks against the typed SupNotice handle protocol.
// local
// !caps: (!io !actors !e)
func supLoop[I any, R any](parent AlPid[SupNotice], strategy AlSym, children []ChildEntry[I, R], restartTs []int64, maxRestarts int64, maxSeconds int64) AlSym {
	msg := recv()
	if alEq(msg, alSym("stop")) {
		supKillAll(reverse(children))
		send(parent, alCons(alSym("sup-stopped"), alCons(self(), nil)))
		return alSym("stopped")
	} else if (pairp(msg) && alEq(alHead(msg), alSym("stop")) && pairp(alTail(msg))) {
		supKillAll(reverse(children))
		{
			replyTo := nth(1, msg)
			if alTruthy(pidp(replyTo)) {
				send(replyTo, []any{alSym("sup-stopped"), self()})
			} else {
				send(parent, alCons(alSym("sup-stopped"), alCons(self(), nil)))
			}
		}
		return alSym("stopped")
	} else if (pairp(msg) && alEq(alHead(msg), alSym("which-children")) && pairp(alTail(msg))) {
		{
			replyTo := nth(1, msg)
			if alTruthy(pidp(replyTo)) {
				send(replyTo, []any{alSym("children"), supChildSummary(children, nil)})
			}
		}
		return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds)
	} else if (pairp(msg) &&
		alEq(alHead(msg), alSym("exit")) &&
		pairp(alTail(msg)) &&
		pairp(alTail(alTail(msg)))) {
		deadPid := nth(1, msg)
		reason := nth(2, msg)
		entry := func() any { if alTruthy(pidp(deadPid)) { return supFindChild(children, deadPid) }; return nil }()
		if (alTruthy(pidp(deadPid)) && alEqual(deadPid, parent)) {
			supKillAll(reverse(children))
			if alEq(reason, alSym("normal")) {
				return alSym("parent-exit")
			} else {
				panic(alCat("supervisor: parent exited: ", alStr(reason)))
			}
		} else if ((entry == nil) || (!alTruthy(pidp(deadPid)))) {
			return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds)
		} else if alEq(reason, alSym("normal")) {
			send(parent, alCons(alSym("child-done"), alCons(alAt(entry, 1), alCons(deadPid, nil))))
			return supLoop(
				parent,
				strategy,
				supRemoveChild(children, deadPid, nil),
				restartTs,
				maxRestarts,
				maxSeconds,
			)
		} else {
			now := sysTimeNs()
			winSec := func() any {
				if (maxSeconds < 1) {
					return 1
				} else if (maxSeconds > 1000000000) {
					return 1000000000
				} else {
					return maxSeconds
				}
			}()
			windowNs := (winSec * 1000000000)
			cutoff := (now - windowNs)
			recent := alCons(now, supPruneTs(restartTs, cutoff, nil))
			recentCount := alLen(recent)
			cid := alAt(entry, 1)
			if (recentCount > maxRestarts) {
				supKillAll(reverse(supRemoveChild(children, deadPid, nil)))
				send(
					parent,
					alCons(alSym("sup-max-restarts"), alCons(cid, alCons(deadPid, alCons(alWrap((recentCount - 1)), nil)))),
				)
				return alSym("max-restarts")
			} else if alEq(strategy, alSym("one-for-all")) {
				others := supRemoveChild(children, deadPid, nil)
				_kill := supKillAll(reverse(others))
				nextChildren := supRespawnAll(children, nil)
				send(
					parent,
					alCons(alSym("children-restarted"), alCons(strategy, alCons(cid, alCons(deadPid, alCons(supChildSummary(nextChildren, nil), alCons(recentCount, nil)))))),
				)
				return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds)
			} else if alEq(strategy, alSym("rest-for-one")) {
				sp := supSplitAt(children, deadPid, nil)
				if (sp == nil) {
					return supLoop(parent, strategy, children, recent, maxRestarts, maxSeconds)
				} else {
					prefix := alAt(sp, 0)
					crashed := alAt(sp, 1)
					suffix := alAt(sp, 2)
					_kill := supKillAll(reverse(suffix))
					restarted := supRespawnAll(alCons(crashed, suffix), nil)
					nextChildren := append(prefix, restarted)
					send(
						parent,
						alCons(alSym("children-restarted"), alCons(strategy, alCons(cid, alCons(deadPid, alCons(supChildSummary(nextChildren, nil), alCons(recentCount, nil)))))),
					)
					return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds)
				}
			} else {
				sp := alAt(entry, 2)
				newPid := supSpawnChild(sp)
				nextChildren := supReplaceChild(children, deadPid, newPid, nil)
				send(
					parent,
					alCons(alSym("child-restarted"), alCons(cid, alCons(deadPid, alCons(newPid, alCons(recentCount, nil))))),
				)
				return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds)
			}
		}
	} else {
		return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds)
	}
}

// Supervisor actor entry: enables trap-exit, spawns/links children, notifies parent, and loops.
// local
// !caps: (!io !actors !e)
func supEntry[I any, R any](parent AlPid[SupNotice], strategy AlSym, childSpecs []ChildSpec[I, R], maxRestarts int64, maxSeconds int64) AlSym {
	trapExit(true)
	children := supSpawnAll(childSpecs, nil)
	send(
		parent,
		alCons(alSym("sup-ready"), alCons(self(), alCons(supChildSummary(children, nil), nil))),
	)
	return supLoop(parent, strategy, children, nil, maxRestarts, maxSeconds)
}

// Spawn the supervisor actor itself, which owns starting and restarting the given specs.
// local
// !caps: (!io !actors !e)
func supStart[I any, R any](parent AlPid[SupNotice], strategy AlSym, childSpecs []ChildSpec[I, R], maxRestarts int64, maxSeconds int64) AlPid[SupCtl] {
	return spawn(
		func() any {
			return supEntry(parent, strategy, childSpecs, maxRestarts, maxSeconds)
		},
		nil,
	)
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

// Validate the complete legacy child list in the caller, then start the supervisor on typed specs.
// local
// !caps: (!io !actors !dyn)
func supStartLegacy[E any](parent AlPid[SupNotice], strategy AlSym, childSpecs []E, maxRestarts int64, maxSeconds int64) AlPid[SupCtl] {
	supCheckChildSpecs(childSpecs)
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

