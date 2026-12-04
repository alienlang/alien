// [Alien pure view (rust) | 26 fns, 0 structs | 19 effectful]
// effects: spawn=3
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_supervisor {
    // export: supcmd, supreply, link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts

    /// Control command reply protocol sent by a supervisor to its parent or reply-to actor.
    pub type SupReply = (Symbol, Vec<AlienVal<(Symbol, Pid<Symbol>, Vec<(Symbol, Vec<Pid<Symbol>>)>)>>);

    /// Control command protocol accepted by a supervisor actor: 'stop, (list 'stop reply-to),
    /// or (list 'which-children reply-to).
    pub type SupCmd = AlienVal<(Symbol, (Symbol, Vec<Pid<SupReply>>))>;

    /// Running supervised child record carrying live pid, child id, entry function, and argument list.
    pub type ChildEntry<E> = (Pid<Symbol>, E, E, E);

    /// Child summary pair (list id pid) sent in sup-ready, children, and children-restarted notices.
    pub type ChildSummaryItem<E> = (E, Vec<Pid<Symbol>>);

    /// Split result around a crashed child: #(prefix-entries crashed-entry suffix-entries).
    pub type ChildSplit<E> = (Vec<ChildEntry<E>>, ChildEntry<E>, Vec<ChildEntry<E>>);

    /// Lifecycle notification protocol sent by a supervisor to its parent actor.
    pub type SupEvent<E> = (Symbol, Vec<AlienVal<(Symbol, i64, E, Pid<Symbol>, Vec<ChildSummaryItem<E>>)>>);

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
    /// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !actors
    fn __acr_rt_link<M>(p: Pid<M>) -> bool {
        let _s = self_();
        al_eq(p, _s)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p).
    // local
    // !caps: !actors
    fn __acr_rt_unlink<M>(p: Pid<M>) -> bool {
        let _s = self_();
        al_eq(p, _s)
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag).
    // local
    // !caps: !actors
    fn __acr_rt_trap_exit(flag: bool) -> bool {
        let _s = self_();
        if al_truthy(flag) {
            true
        } else {
            None
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason).
    // local
    // !caps: !actors
    fn __acr_rt_exit_signal<M, A>(p: Pid<M>, reason: A) -> bool {
        let _s = self_();
        if al_eq(p, _s) {
            (!reason.is_none())
        } else {
            true
        }
    }

    /// Establish a bidirectional supervision link between the current actor and target pid p.
    // !caps: !actors
    pub fn link<M>(p: Pid<M>) -> bool {
        __acr_rt_link(p)
    }

    /// Remove a bidirectional supervision link between the current actor and target pid p.
    // !caps: !actors
    pub fn unlink<M>(p: Pid<M>) -> bool {
        __acr_rt_unlink(p)
    }

    /// Enable or disable exit trapping on the current actor, returning the previous boolean state.
    // !caps: !actors
    pub fn trap_exit(flag: bool) -> bool {
        __acr_rt_trap_exit(flag)
    }

    /// Send an supervision exit signal with reason to target pid p.
    // !caps: !actors
    pub fn exit_actor<M, A>(p: Pid<M>, reason: A) -> bool {
        __acr_rt_exit_signal(p, reason)
    }

    /// Gate the child until its link is installed, even if its body exits immediately.
    // local
    // !caps: (!actors !dyn)
    fn sup_spawn_child<F, A>(fn_: F, args: A) -> Pid<Symbol> {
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

    /// Spawn and link every child spec (list id fn args), returning list of ChildEntry tuples.
    // local
    // !caps: (!actors !dyn)
    fn sup_spawn_all<E>(specs: Vec<E>, acc: Vec<ChildEntry<E>>) -> Vec<ChildEntry<E>> {
        if specs.is_none() {
            reverse(acc)
        } else {
            let sp0 = head(specs);
            if (!pairp(sp0)) {
                panic!("{}", "supervisor: child spec must be (list id fn args)");
            } else {
                let sp = nth(0, vec![sp0, sym("spec")]);
                let cid = nth(0, sp);
                let cfn = nth(1, sp);
                let cargs = nth(2, sp);
                let cpid = sup_spawn_child(cfn, cargs);
                sup_spawn_all(tail(specs), cons(vec![cpid, cid, cfn, cargs], acc))
            }
        }
    }

    /// Respawn and link every child from existing ChildEntry tuples, preserving spec order.
    // local
    // !caps: (!actors !dyn)
    fn sup_respawn_all<E>(entries: Vec<ChildEntry<E>>, acc: Vec<ChildEntry<E>>) -> Vec<ChildEntry<E>> {
        if entries.is_none() {
            reverse(acc)
        } else {
            let ent = head(entries);
            let cid = al_at(ent, 1);
            let cfn = al_at(ent, 2);
            let cargs = al_at(ent, 3);
            let cpid = sup_spawn_child(cfn, cargs);
            sup_respawn_all(tail(entries), cons(vec![cpid, cid, cfn, cargs], acc))
        }
    }

    /// Collect (list id pid) pairs for all currently supervised children.
    // local
    fn sup_child_summary<E>(children: Vec<ChildEntry<E>>, acc: Vec<ChildSummaryItem<E>>) -> Vec<ChildSummaryItem<E>> {
        if children.is_none() {
            reverse(acc)
        } else {
            let ent = head(children);
            sup_child_summary(tail(children), cons(cons(al_at(ent, 1), cons(al_at(ent, 0), None)), acc))
        }
    }

    /// Look up a child entry by pid, or return nil.
    // local
    fn sup_find_child<E, M>(children: Vec<ChildEntry<E>>, target_pid: Pid<M>) -> Option<ChildEntry<E>> {
        if children.is_none() {
            None
        } else if (al_at(head(children), 0) == target_pid) {
            head(children)
        } else {
            sup_find_child(tail(children), target_pid)
        }
    }

    /// Remove the child entry matching dead-pid from children.
    // local
    fn sup_remove_child<E, M>(children: Vec<ChildEntry<E>>, dead_pid: Pid<M>, acc: Vec<ChildEntry<E>>) -> Vec<ChildEntry<E>> {
        if children.is_none() {
            reverse(acc)
        } else {
            let ent = head(children);
            if (al_at(ent, 0) == dead_pid) {
                sup_remove_child(tail(children), dead_pid, acc)
            } else {
                sup_remove_child(tail(children), dead_pid, cons(ent, acc))
            }
        }
    }

    /// Replace the pid of the child entry matching dead-pid with new-pid.
    // local
    fn sup_replace_child<E, M>(children: Vec<ChildEntry<E>>, dead_pid: Pid<M>, new_pid: Pid<Symbol>, acc: Vec<ChildEntry<E>>) -> Vec<ChildEntry<E>> {
        if children.is_none() {
            reverse(acc)
        } else {
            let ent = head(children);
            if (al_at(ent, 0) == dead_pid) {
                sup_replace_child(tail(children), dead_pid, new_pid, cons(vec![new_pid, al_at(ent, 1), al_at(ent, 2), al_at(ent, 3)], acc))
            } else {
                sup_replace_child(tail(children), dead_pid, new_pid, cons(ent, acc))
            }
        }
    }

    /// Monitor, unlink, and send untrappable 'kill to every child in children order before awaiting exits.
    // local
    // !caps: !actors
    fn sup_send_kills<E>(children: Vec<ChildEntry<E>>) -> bool {
        if children.is_none() {
            true
        } else {
            let cpid = al_at(head(children), 0);
            monitor(cpid);
            unlink(cpid);
            exit_actor(cpid, sym("kill"));
            sup_send_kills(tail(children))
        }
    }

    /// Block until a 'down notice arrives for cpid, re-sending 'kill every 5s until it terminates.
    // local
    // !caps: !actors
    fn sup_await_down<M>(cpid: Pid<M>) -> bool {
        let done = {
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (p == cpid))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        true
                    } else {
                        None
                    }
                }
            }
        };
        if al_truthy(done) {
            true
        } else {
            exit_actor(cpid, sym("kill"));
            sup_await_down(cpid)
        }
    }

    /// Wait for every child in children to deliver its 'down notice.
    // local
    // !caps: !actors
    fn sup_await_all<E>(children: Vec<ChildEntry<E>>) -> bool {
        if children.is_none() {
            true
        } else {
            sup_await_down(al_at(head(children), 0));
            sup_await_all(tail(children))
        }
    }

    /// Monitor, unlink, and send untrappable 'kill to all children first, then await every 'down
    /// notice so old children are dead before replacements spawn or stop confirmation is sent.
    // local
    // !caps: !actors
    fn sup_kill_all<E>(children: Vec<ChildEntry<E>>) -> bool {
        sup_send_kills(children);
        sup_await_all(children)
    }

    /// Split children around target-pid into #(prefix entry suffix) preserving spec order, or nil if absent.
    // local
    fn sup_split_at<E, M>(children: Vec<ChildEntry<E>>, target_pid: Pid<M>, prefix_rev: Vec<ChildEntry<E>>) -> Option<ChildSplit<E>> {
        if children.is_none() {
            None
        } else if (al_at(head(children), 0) == target_pid) {
            vec![reverse(prefix_rev), head(children), tail(children)]
        } else {
            sup_split_at(tail(children), target_pid, cons(head(children), prefix_rev))
        }
    }

    /// Prune restart timestamps strictly older than cutoff (now - window_ns).
    // local
    fn sup_prune_ts(ts_list: Vec<i64>, cutoff: i64, acc: Vec<i64>) -> Vec<i64> {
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
    fn sup_check_strategy(strategy: Symbol) -> Symbol {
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
    fn sup_loop<E>(parent: Pid<SupEvent<E>>, strategy: Symbol, children: Vec<ChildEntry<E>>, restart_ts: Vec<i64>, max_restarts: i64, max_seconds: i64) -> Symbol {
        let msg = recv();
        if al_eq(msg, sym("stop")) {
            sup_kill_all(reverse(children));
            send(parent, vec![sym("sup-stopped"), self_()]);
            sym("stopped")
        } else if (pairp(msg) && al_eq(head(msg), sym("stop")) && pairp(tail(msg))) {
            sup_kill_all(reverse(children));
            {
                let reply_to = nth(1, msg);
                if al_truthy(pidp(reply_to)) {
                    send(reply_to, vec![sym("sup-stopped"), self_()]);
                } else {
                    send(parent, vec![sym("sup-stopped"), self_()]);
                }
            }
            sym("stopped")
        } else if (pairp(msg) && al_eq(head(msg), sym("which-children")) && pairp(tail(msg))) {
            {
                let reply_to = nth(1, msg);
                if al_truthy(pidp(reply_to)) {
                    send(reply_to, vec![sym("children"), sup_child_summary(children, None)]);
                }
            }
            sup_loop(parent, strategy, children, restart_ts, max_restarts, max_seconds)
        } else if (pairp(msg) && al_eq(head(msg), sym("exit")) && pairp(tail(msg)) && pairp(tail(tail(msg)))) {
            let dead_pid = nth(1, msg);
            let reason = nth(2, msg);
            let entry = (if al_truthy(pidp(dead_pid)) { sup_find_child(children, dead_pid) } else { None });
            if (al_truthy(pidp(dead_pid)) && (dead_pid == parent)) {
                sup_kill_all(reverse(children));
                if al_eq(reason, sym("normal")) {
                    sym("parent-exit")
                } else {
                    panic!("{}", concat("supervisor: parent exited: ", reason.to_string()));
                }
            } else if (entry.is_none() || (!al_truthy(pidp(dead_pid)))) {
                sup_loop(parent, strategy, children, restart_ts, max_restarts, max_seconds)
            } else if al_eq(reason, sym("normal")) {
                send(parent, vec![sym("child-done"), al_at(entry, 1), dead_pid]);
                sup_loop(parent, strategy, sup_remove_child(children, dead_pid, None), restart_ts, max_restarts, max_seconds)
            } else {
                let now = sys_time_ns();
                let win_sec = (if (max_seconds < 1) { 1 } else { (if (max_seconds > 1000000000) { 1000000000 } else { max_seconds }) });
                let window_ns = (win_sec * 1000000000);
                let cutoff = (now - window_ns);
                let recent = cons(now, sup_prune_ts(restart_ts, cutoff, None));
                let recent_count = recent.len();
                let cid = al_at(entry, 1);
                if (recent_count > max_restarts) {
                    sup_kill_all(reverse(sup_remove_child(children, dead_pid, None)));
                    send(parent, vec![sym("sup-max-restarts"), cid, dead_pid, al_wrap((recent_count - 1))]);
                    sym("max-restarts")
                } else if al_eq(strategy, sym("one-for-all")) {
                    let others = sup_remove_child(children, dead_pid, None);
                    let _kill = sup_kill_all(reverse(others));
                    let next_children = sup_respawn_all(children, None);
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
                    if sp.is_none() {
                        sup_loop(parent, strategy, children, recent, max_restarts, max_seconds)
                    } else {
                        let prefix = al_at(sp, 0);
                        let crashed = al_at(sp, 1);
                        let suffix = al_at(sp, 2);
                        let _kill = sup_kill_all(reverse(suffix));
                        let restarted = sup_respawn_all(cons(crashed, suffix), None);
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
                    }
                } else {
                    let cfn = al_at(entry, 2);
                    let cargs = al_at(entry, 3);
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
    fn sup_entry<E>(parent: Pid<SupEvent<E>>, strategy: Symbol, child_specs: Vec<E>, max_restarts: i64, max_seconds: i64) -> Symbol {
        trap_exit(true);
        let children = sup_spawn_all(child_specs, None);
        send(parent, vec![sym("sup-ready"), self_(), sup_child_summary(children, None)]);
        sup_loop(parent, strategy, children, None, max_restarts, max_seconds)
    }

    /// Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
    /// child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
    // !caps: (!io !actors !dyn)
    pub fn start_supervisor_opts<E>(strategy: Symbol, child_specs: Vec<E>, max_restarts: i64, max_seconds: i64) -> Pid<SupCmd> {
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
    pub fn start_supervisor<S, E>(strategy_or_parent: S, child_specs: Vec<E>, max_restarts: i64) -> Pid<SupCmd> {
        if al_truthy(pidp(strategy_or_parent)) {
            let parent: Pid<SupEvent<E>> = nth(0, vec![strategy_or_parent, sym("pid")]);
            spawn(
                (|| {
                    sup_entry(parent, sym("one-for-one"), child_specs, max_restarts, 60)
                }),
                None
            )
        } else if symbolp(strategy_or_parent) {
            start_supervisor_opts(string_to_symbol(strategy_or_parent.to_string()), child_specs, max_restarts, 60)
        } else {
            panic!("{}", concat("supervisor: expected strategy symbol or parent pid, got: ", strategy_or_parent.to_string()));
        }
    }

}

