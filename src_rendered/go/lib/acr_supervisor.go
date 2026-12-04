// [Alien pure view (go) | 23 fns, 0 structs | 15 effectful]
// effects: spawn=3
package acr_supervisor

// Alien semantics helpers used below
type AlSym string

type AlPid any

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
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alApply(fn any, args any) any { _ = args; return fn }

// module acr_supervisor

// export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: (!actors)
func __acr_rt_link(p AlPid) any {
	_s := self()
	return alEq(p, _s)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p).
// local
// !caps: (!actors)
func __acr_rt_unlink(p AlPid) any {
	_s := self()
	return alEq(p, _s)
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag).
// local
// !caps: (!actors)
func __acr_rt_trap_exit(flag any) any {
	_s := self()
	if alTruthy(flag) {
		return true
	} else {
		return nil
	}
}

// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason).
// local
// !caps: (!actors)
func __acr_rt_exit_signal(p AlPid, reason any) any {
	_s := self()
	if alEq(p, _s) {
		return (!(reason == nil))
	} else {
		return true
	}
}

// Establish a bidirectional supervision link between the current actor and target pid p.
// !caps: (!actors)
func link(p AlPid) any {
	return __acr_rt_link(p)
}

// Remove a bidirectional supervision link between the current actor and target pid p.
// !caps: (!actors)
func unlink(p AlPid) any {
	return __acr_rt_unlink(p)
}

// Enable or disable exit trapping on the current actor, returning the previous boolean state.
// !caps: (!actors)
func trapExit(flag any) any {
	return __acr_rt_trap_exit(flag)
}

// Send an supervision exit signal with reason to target pid p.
// !caps: (!actors)
func exitActor(p AlPid, reason any) any {
	return __acr_rt_exit_signal(p, reason)
}

// Gate the child until its link is installed, even if its body exits immediately.
// local
// !caps: (!actors !dyn)
func supSpawnChild(fn any, args any) AlPid {
	p := spawn(
		func() any {
			recv()
			return alApply(fn, args)
		},
		nil,
	)
	link(p)
	send(p, alSym("start"))
	return p
}

// Spawn and link every child spec (list id fn args), returning list of (list pid id fn args).
// local
// !caps: (!actors !dyn)
func supSpawnAll(specs any, acc any) any {
	if (specs == nil) {
		return reverse(acc)
	} else {
		sp := alHead(specs)
		cid := nth(0, sp)
		cfn := nth(1, sp)
		cargs := nth(2, sp)
		cpid := supSpawnChild(cfn, cargs)
		return supSpawnAll(alTail(specs), alCons([]any{cpid, cid, cfn, cargs}, acc))
	}
}

// Collect (list id pid) pairs for all currently supervised children.
// local
func supChildSummary(children any, acc any) any {
	if (children == nil) {
		return reverse(acc)
	} else {
		e := alHead(children)
		return supChildSummary(alTail(children), alCons([]any{nth(1, e), nth(0, e)}, acc))
	}
}

// Look up a child entry (list pid id fn args) by pid, or return nil.
// local
func supFindChild(children any, targetPid any) any {
	if (children == nil) {
		return nil
	} else if alEqual(nth(0, alHead(children)), targetPid) {
		return alHead(children)
	} else {
		return supFindChild(alTail(children), targetPid)
	}
}

// Remove the child entry matching dead-pid from children.
// local
func supRemoveChild(children any, deadPid any, acc any) any {
	if (children == nil) {
		return reverse(acc)
	} else {
		e := alHead(children)
		if alEqual(nth(0, e), deadPid) {
			return supRemoveChild(alTail(children), deadPid, acc)
		} else {
			return supRemoveChild(alTail(children), deadPid, alCons(e, acc))
		}
	}
}

// Replace the pid of the child entry matching dead-pid with new-pid.
// local
func supReplaceChild(children any, deadPid any, newPid any, acc any) any {
	if (children == nil) {
		return reverse(acc)
	} else {
		e := alHead(children)
		if alEqual(nth(0, e), deadPid) {
			return supReplaceChild(
				alTail(children),
				deadPid,
				newPid,
				alCons([]any{newPid, nth(1, e), nth(2, e), nth(3, e)}, acc),
			)
		} else {
			return supReplaceChild(alTail(children), deadPid, newPid, alCons(e, acc))
		}
	}
}

// Unlink and forcefully terminate all remaining supervised children.
// local
// !caps: (!actors)
func supKillAll(children any) any {
	if (children == nil) {
		return true
	} else {
		cpid := nth(0, alHead(children))
		unlink(cpid)
		exitActor(cpid, alSym("kill"))
		return supKillAll(alTail(children))
	}
}

// Convert a list of running child entries (list pid id fn args) back into child specs (list id fn args).
// local
func supEntriesToSpecs(children any, acc any) any {
	if (children == nil) {
		return reverse(acc)
	} else {
		e := alHead(children)
		return supEntriesToSpecs(alTail(children), alCons([]any{nth(1, e), nth(2, e), nth(3, e)}, acc))
	}
}

// Split children around target-pid into (list prefix entry suffix) preserving spec order, or nil if absent.
// local
func supSplitAt(children any, targetPid any, prefixRev any) any {
	if (children == nil) {
		return nil
	} else if alEqual(nth(0, alHead(children)), targetPid) {
		return []any{reverse(prefixRev), alHead(children), alTail(children)}
	} else {
		return supSplitAt(alTail(children), targetPid, alCons(alHead(children), prefixRev))
	}
}

// Prune restart timestamps strictly older than cutoff (now - window_ns).
// local
func supPruneTs(tsList any, cutoff any, acc any) any {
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
func supCheckStrategy(strategy any) any {
	if (alEq(strategy, alSym("one-for-one")) ||
		alEq(strategy, alSym("one-for-all")) ||
		alEq(strategy, alSym("rest-for-one"))) {
		return strategy
	} else {
		panic(alCat("supervisor: unsupported strategy: ", alStr(strategy)))
	}
}

// Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
// local
// !caps: (!io !actors !dyn)
func supLoop(parent AlPid, strategy any, children any, restartTs any, maxRestarts int64, maxSeconds int64) any {
	msg := recv()
	if alEq(msg, alSym("stop")) {
		supKillAll(reverse(children))
		send(parent, []any{alSym("sup-stopped"), self()})
		return alSym("stopped")
	} else if (pairp(msg) && alEq(alHead(msg), alSym("which-children")) && pairp(alTail(msg))) {
		send(nth(1, msg), []any{alSym("children"), supChildSummary(children, nil)})
		return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds)
	} else if (pairp(msg) &&
		alEq(alHead(msg), alSym("exit")) &&
		pairp(alTail(msg)) &&
		pairp(alTail(alTail(msg)))) {
		deadPid := nth(1, msg)
		reason := nth(2, msg)
		entry := supFindChild(children, deadPid)
		if (entry == nil) {
			return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds)
		} else if alEq(reason, alSym("normal")) {
			send(parent, []any{alSym("child-done"), nth(1, entry), deadPid})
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
			cid := nth(1, entry)
			if (recentCount > maxRestarts) {
				supKillAll(reverse(supRemoveChild(children, deadPid, nil)))
				send(parent, []any{alSym("sup-max-restarts"), cid, deadPid, alWrap((recentCount - 1))})
				return alSym("max-restarts")
			} else if alEq(strategy, alSym("one-for-all")) {
				others := supRemoveChild(children, deadPid, nil)
				_kill := supKillAll(reverse(others))
				allSpecs := supEntriesToSpecs(children, nil)
				nextChildren := supSpawnAll(allSpecs, nil)
				send(
					parent,
					[]any{
						alSym("children-restarted"),
						strategy,
						cid,
						deadPid,
						supChildSummary(nextChildren, nil),
						recentCount,
					},
				)
				return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds)
			} else if alEq(strategy, alSym("rest-for-one")) {
				sp := supSplitAt(children, deadPid, nil)
				prefix := nth(0, sp)
				crashed := nth(1, sp)
				suffix := nth(2, sp)
				_kill := supKillAll(reverse(suffix))
				restSpecs := supEntriesToSpecs(alCons(crashed, suffix), nil)
				restarted := supSpawnAll(restSpecs, nil)
				nextChildren := append(prefix, restarted)
				send(
					parent,
					[]any{
						alSym("children-restarted"),
						strategy,
						cid,
						deadPid,
						supChildSummary(nextChildren, nil),
						recentCount,
					},
				)
				return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds)
			} else {
				cfn := nth(2, entry)
				cargs := nth(3, entry)
				newPid := supSpawnChild(cfn, cargs)
				nextChildren := supReplaceChild(children, deadPid, newPid, nil)
				send(parent, []any{alSym("child-restarted"), cid, deadPid, newPid, recentCount})
				return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds)
			}
		}
	} else {
		return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds)
	}
}

// Supervisor actor entry: enables trap-exit, spawns/links children, notifies parent, and loops.
// local
// !caps: (!io !actors !dyn)
func supEntry(parent AlPid, strategy any, childSpecs any, maxRestarts int64, maxSeconds int64) any {
	trapExit(true)
	children := supSpawnAll(childSpecs, nil)
	send(parent, []any{alSym("sup-ready"), self(), supChildSummary(children, nil)})
	return supLoop(parent, strategy, children, nil, maxRestarts, maxSeconds)
}

// Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
// child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
// !caps: (!io !actors !dyn)
func startSupervisorOpts(strategy any, childSpecs any, maxRestarts int64, maxSeconds int64) any {
	strat := supCheckStrategy(strategy)
	parent := self()
	return spawn(
		func() any {
			return supEntry(parent, strat, childSpecs, maxRestarts, maxSeconds)
		},
		nil,
	)
}

// Start a supervisor actor with a default 60-second sliding restart-intensity window.
// Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
// !caps: (!io !actors !dyn)
func startSupervisor(strategyOrParent any, childSpecs any, maxRestarts int64) any {
	if alTruthy(pidp(strategyOrParent)) {
		return spawn(
			func() any {
				return supEntry(strategyOrParent, alSym("one-for-one"), childSpecs, maxRestarts, 60)
			},
			nil,
		)
	} else {
		return startSupervisorOpts(strategyOrParent, childSpecs, maxRestarts, 60)
	}
}

