// [Alien pure view (rust) | 23 fns, 0 structs | 15 effectful]
// effects: spawn=3
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_supervisor {
    // export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
    /// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: (!actors)
    fn __acr_rt_link(p: Pid) -> Val {
        let _s = self_();
        al_eq(p, _s)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p).
    // local
    // !caps: (!actors)
    fn __acr_rt_unlink(p: Pid) -> Val {
        let _s = self_();
        al_eq(p, _s)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag).
    // local
    // !caps: (!actors)
    fn __acr_rt_trap_exit(flag: Val) -> Val {
        let _s = self_();
        if al_truthy(flag) {
            true
        } else {
            None
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason).
    // local
    // !caps: (!actors)
    fn __acr_rt_exit_signal(p: Pid, reason: Val) -> Val {
        let _s = self_();
        if al_eq(p, _s) {
            (!reason.is_none())
        } else {
            true
        }
    }

    /// Establish a bidirectional supervision link between the current actor and target pid p.
    // !caps: (!actors)
    pub fn link(p: Pid) -> Val {
        __acr_rt_link(p)
    }

    /// Remove a bidirectional supervision link between the current actor and target pid p.
    // !caps: (!actors)
    pub fn unlink(p: Pid) -> Val {
        __acr_rt_unlink(p)
    }

    /// Enable or disable exit trapping on the current actor, returning the previous boolean state.
    // !caps: (!actors)
    pub fn trap_exit(flag: Val) -> Val {
        __acr_rt_trap_exit(flag)
    }

    /// Send an supervision exit signal with reason to target pid p.
    // !caps: (!actors)
    pub fn exit_actor(p: Pid, reason: Val) -> Val {
        __acr_rt_exit_signal(p, reason)
    }

    /// Gate the child until its link is installed, even if its body exits immediately.
    // local
    // !caps: (!actors !dyn)
    fn sup_spawn_child(fn_: Val, args: Val) -> Pid {
        let p = spawn(
            (|| {
                recv();
                apply(fn_, args)
            }),
            None
        );
        link(p);
        send(p, sym("start"));
        p
    }

    /// Spawn and link every child spec (list id fn args), returning list of (list pid id fn args).
    // local
    // !caps: (!actors !dyn)
    fn sup_spawn_all(specs: Val, acc: Val) -> Val {
        if specs.is_none() {
            reverse(acc)
        } else {
            let sp = head(specs);
            let cid = nth(0, sp);
            let cfn = nth(1, sp);
            let cargs = nth(2, sp);
            let cpid = sup_spawn_child(cfn, cargs);
            sup_spawn_all(tail(specs), cons(vec![cpid, cid, cfn, cargs], acc))
        }
    }

    /// Collect (list id pid) pairs for all currently supervised children.
    // local
    fn sup_child_summary(children: Val, acc: Val) -> Val {
        if children.is_none() {
            reverse(acc)
        } else {
            let e = head(children);
            sup_child_summary(tail(children), cons(vec![nth(1, e), nth(0, e)], acc))
        }
    }

    /// Look up a child entry (list pid id fn args) by pid, or return nil.
    // local
    fn sup_find_child(children: Val, target_pid: Val) -> Val {
        if children.is_none() {
            None
        } else if (nth(0, head(children)) == target_pid) {
            head(children)
        } else {
            sup_find_child(tail(children), target_pid)
        }
    }

    /// Remove the child entry matching dead-pid from children.
    // local
    fn sup_remove_child(children: Val, dead_pid: Val, acc: Val) -> Val {
        if children.is_none() {
            reverse(acc)
        } else {
            let e = head(children);
            if (nth(0, e) == dead_pid) {
                sup_remove_child(tail(children), dead_pid, acc)
            } else {
                sup_remove_child(tail(children), dead_pid, cons(e, acc))
            }
        }
    }

    /// Replace the pid of the child entry matching dead-pid with new-pid.
    // local
    fn sup_replace_child(children: Val, dead_pid: Val, new_pid: Val, acc: Val) -> Val {
        if children.is_none() {
            reverse(acc)
        } else {
            let e = head(children);
            if (nth(0, e) == dead_pid) {
                sup_replace_child(tail(children), dead_pid, new_pid, cons(vec![new_pid, nth(1, e), nth(2, e), nth(3, e)], acc))
            } else {
                sup_replace_child(tail(children), dead_pid, new_pid, cons(e, acc))
            }
        }
    }

    /// Unlink and forcefully terminate all remaining supervised children.
    // local
    // !caps: (!actors)
    fn sup_kill_all(children: Val) -> Val {
        if children.is_none() {
            true
        } else {
            let cpid = nth(0, head(children));
            unlink(cpid);
            exit_actor(cpid, sym("kill"));
            sup_kill_all(tail(children))
        }
    }

    /// Convert a list of running child entries (list pid id fn args) back into child specs (list id fn args).
    // local
    fn sup_entries_to_specs(children: Val, acc: Val) -> Val {
        if children.is_none() {
            reverse(acc)
        } else {
            let e = head(children);
            sup_entries_to_specs(tail(children), cons(vec![nth(1, e), nth(2, e), nth(3, e)], acc))
        }
    }

    /// Split children around target-pid into (list prefix entry suffix) preserving spec order, or nil if absent.
    // local
    fn sup_split_at(children: Val, target_pid: Val, prefix_rev: Val) -> Val {
        if children.is_none() {
            None
        } else if (nth(0, head(children)) == target_pid) {
            vec![reverse(prefix_rev), head(children), tail(children)]
        } else {
            sup_split_at(tail(children), target_pid, cons(head(children), prefix_rev))
        }
    }

    /// Prune restart timestamps strictly older than cutoff (now - window_ns).
    // local
    fn sup_prune_ts(ts_list: Val, cutoff: Val, acc: Val) -> Val {
        if ts_list.is_none() {
            reverse(acc)
        } else {
            let t0 = head(ts_list);
            if (t0 >= cutoff) {
                sup_prune_ts(tail(ts_list), cutoff, cons(t0, acc))
            } else {
                sup_prune_ts(tail(ts_list), cutoff, acc)
            }
        }
    }

    /// Validate supervision restart strategy symbol, aborting on unsupported strategy names.
    // local
    fn sup_check_strategy(strategy: Val) -> Val {
        if (al_eq(strategy, sym("one-for-one")) ||
            al_eq(strategy, sym("one-for-all")) ||
            al_eq(strategy, sym("rest-for-one"))) {
            strategy
        } else {
            panic!("{}", concat("supervisor: unsupported strategy: ", strategy.to_string()));
        }
    }

    /// Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
    // local
    // !caps: (!io !actors !dyn)
    fn sup_loop(parent: Pid, strategy: Val, children: Val, restart_ts: Val, max_restarts: i64, max_seconds: i64) -> Val {
        let msg = recv();
        if al_eq(msg, sym("stop")) {
            sup_kill_all(reverse(children));
            send(parent, vec![sym("sup-stopped"), self_()]);
            sym("stopped")
        } else if (pairp(msg) && al_eq(head(msg), sym("which-children")) && pairp(tail(msg))) {
            send(nth(1, msg), vec![sym("children"), sup_child_summary(children, None)]);
            sup_loop(parent, strategy, children, restart_ts, max_restarts, max_seconds)
        } else if (pairp(msg) && al_eq(head(msg), sym("exit")) && pairp(tail(msg)) && pairp(tail(tail(msg)))) {
            let dead_pid = nth(1, msg);
            let reason = nth(2, msg);
            let entry = sup_find_child(children, dead_pid);
            if entry.is_none() {
                sup_loop(parent, strategy, children, restart_ts, max_restarts, max_seconds)
            } else if al_eq(reason, sym("normal")) {
                send(parent, vec![sym("child-done"), nth(1, entry), dead_pid]);
                sup_loop(parent, strategy, sup_remove_child(children, dead_pid, None), restart_ts, max_restarts, max_seconds)
            } else {
                let now = sys_time_ns();
                let win_sec = (if (max_seconds < 1) { 1 } else { (if (max_seconds > 1000000000) { 1000000000 } else { max_seconds }) });
                let window_ns = (win_sec * 1000000000);
                let cutoff = (now - window_ns);
                let recent = cons(now, sup_prune_ts(restart_ts, cutoff, None));
                let recent_count = recent.len();
                let cid = nth(1, entry);
                if (recent_count > max_restarts) {
                    sup_kill_all(reverse(sup_remove_child(children, dead_pid, None)));
                    send(parent, vec![sym("sup-max-restarts"), cid, dead_pid, al_wrap((recent_count - 1))]);
                    sym("max-restarts")
                } else if al_eq(strategy, sym("one-for-all")) {
                    let others = sup_remove_child(children, dead_pid, None);
                    let _kill = sup_kill_all(reverse(others));
                    let all_specs = sup_entries_to_specs(children, None);
                    let next_children = sup_spawn_all(all_specs, None);
                    send(
                        parent,
                        vec![
                            sym("children-restarted"),
                            strategy,
                            cid,
                            dead_pid,
                            sup_child_summary(next_children, None),
                            recent_count
                        ]
                    );
                    sup_loop(parent, strategy, next_children, recent, max_restarts, max_seconds)
                } else if al_eq(strategy, sym("rest-for-one")) {
                    let sp = sup_split_at(children, dead_pid, None);
                    let prefix = nth(0, sp);
                    let crashed = nth(1, sp);
                    let suffix = nth(2, sp);
                    let _kill = sup_kill_all(reverse(suffix));
                    let rest_specs = sup_entries_to_specs(cons(crashed, suffix), None);
                    let restarted = sup_spawn_all(rest_specs, None);
                    let next_children = append(prefix, restarted);
                    send(
                        parent,
                        vec![
                            sym("children-restarted"),
                            strategy,
                            cid,
                            dead_pid,
                            sup_child_summary(next_children, None),
                            recent_count
                        ]
                    );
                    sup_loop(parent, strategy, next_children, recent, max_restarts, max_seconds)
                } else {
                    let cfn = nth(2, entry);
                    let cargs = nth(3, entry);
                    let new_pid = sup_spawn_child(cfn, cargs);
                    let next_children = sup_replace_child(children, dead_pid, new_pid, None);
                    send(parent, vec![sym("child-restarted"), cid, dead_pid, new_pid, recent_count]);
                    sup_loop(parent, strategy, next_children, recent, max_restarts, max_seconds)
                }
            }
        } else {
            sup_loop(parent, strategy, children, restart_ts, max_restarts, max_seconds)
        }
    }

    /// Supervisor actor entry: enables trap-exit, spawns/links children, notifies parent, and loops.
    // local
    // !caps: (!io !actors !dyn)
    fn sup_entry(parent: Pid, strategy: Val, child_specs: Val, max_restarts: i64, max_seconds: i64) -> Val {
        trap_exit(true);
        let children = sup_spawn_all(child_specs, None);
        send(parent, vec![sym("sup-ready"), self_(), sup_child_summary(children, None)]);
        sup_loop(parent, strategy, children, None, max_restarts, max_seconds)
    }

    /// Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
    /// child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
    // !caps: (!io !actors !dyn)
    pub fn start_supervisor_opts(strategy: Val, child_specs: Val, max_restarts: i64, max_seconds: i64) -> Val {
        let strat = sup_check_strategy(strategy);
        let parent = self_();
        spawn(
            (|| {
                sup_entry(parent, strat, child_specs, max_restarts, max_seconds)
            }),
            None
        )
    }

    /// Start a supervisor actor with a default 60-second sliding restart-intensity window.
    /// Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
    // !caps: (!io !actors !dyn)
    pub fn start_supervisor(strategy_or_parent: Val, child_specs: Val, max_restarts: i64) -> Val {
        if al_truthy(pidp(strategy_or_parent)) {
            spawn(
                (|| {
                    sup_entry(strategy_or_parent, sym("one-for-one"), child_specs, max_restarts, 60)
                }),
                None
            )
        } else {
            start_supervisor_opts(strategy_or_parent, child_specs, max_restarts, 60)
        }
    }

}

