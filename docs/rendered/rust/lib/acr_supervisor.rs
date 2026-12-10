// [Alien pure view (rust) | 40 fns, 1 structs | 27 effectful]
// effects: spawn=2
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_supervisor {
    // export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts, acr-child-spec, start-supervisor-typed, start-supervisor-typed-opts, childspec, suppid, supnotice, supctl, supstrategy

    /// Closed set of restart strategies; sup-check-strategy narrows a caller's sym into it, so the
    /// supervisor loop dispatches with an exhaustive case and an unknown strategy never reaches it.
    pub type SupStrategy = Symbol /* 'one-for-one | 'one-for-all | 'rest-for-one */;

    /// Validated restart budget: max-restarts in the intensity window is never negative.
    pub type SupRestarts = i64 /* refine n: (>= n 0) */;

    /// Validated intensity window length in seconds (or nanoseconds once scaled): always at least 1.
    pub type SupWindow = i64 /* refine n: (>= n 1) */;

    /// Supervised child handle: the supervisor itself only ever sends the 'start gate symbol to a child
    /// (links, monitors, and exit signals carry no mailbox message), so children are (pid sym) handles.
    pub type SupPid = Pid<Symbol>;

    /// Child id as carried in specs, notices, and summaries: the symbol of the documented
    /// (list id fn args) child-spec convention (ids of other types still flow through the gradual lookup).
    pub type ChildId = Symbol;

    /// Statically typed supervised child: an id plus the nullary entry thunk the supervisor starts and
    /// restarts. The !e parameter publishes that thunk's capabilities, so starting it needs no dynamic call.
    pub struct ChildSpec<I, R> {
        pub id: I,
        pub start: Box<dyn Fn() -> R>,
    }

    pub fn make_childspec<I, R>(id: I, start: Box<dyn Fn() -> R>) -> ChildSpec<I, R> {
        ChildSpec { id, start }
    }

    /// Running supervised child record carrying live pid, child id, and the spec that (re)starts it.
    pub type ChildEntry<I, R> = (SupPid, ChildId, ChildSpec<I, R>);

    /// Child summary pair (list id pid) sent in sup-ready, children, and children-restarted notices.
    pub type ChildSummaryItem = (ChildId, Vec<SupPid>);

    /// Split result around a crashed child: #(reversed-prefix-entries crashed-entry suffix-entries).
    pub type ChildSplit<I, R> = (Vec<ChildEntry<I, R>>, ChildEntry<I, R>, Vec<ChildEntry<I, R>>);

    /// Parent notice protocol: the (list tag ...) notices a supervisor sends to the actor that started it
    /// (sup-ready, children, child-done, child-restarted, children-restarted, sup-max-restarts, sup-stopped),
    /// whose elements are tags and ids, pids, restart counts, and child summaries.
    pub type SupNotice = Vec<AlienVal<(Symbol, i64, SupPid, Vec<ChildSummaryItem>)>>;

    /// Supervisor control protocol: bare 'stop or list-shaped requests ((list 'stop reply-to),
    /// (list 'which-children reply-to)) carrying a (pid SupNotice) reply handle.
    pub type SupCtl = AlienVal<(Symbol, Vec<AlienVal<(Symbol, Pid<SupNotice>)>>)>;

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
        if al_truthy(&(flag)) {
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

    /// Establish a bidirectional supervision link between the current actor and target pid p,
    /// whose message protocol m stays opaque to the link.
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

    /// Send a supervision exit signal with reason to target pid p (an exit signal is not a mailbox
    /// message, so p's own protocol m is unconstrained).
    // !caps: !actors
    pub fn exit_actor<M, A>(p: Pid<M>, reason: A) -> bool {
        __acr_rt_exit_signal(p, reason)
    }

    /// Gate the child until its link is installed, even if its body exits immediately.
    /// The spec's !e instantiation keeps the entry call statically checked instead of dynamic.
    // local
    // !caps: (!actors !e)
    fn sup_spawn_child<I, R>(spec: ChildSpec<I, R>) -> SupPid {
        let p = spawn(
            (|| {
                recv();
                childspec_start(spec)()
            }),
            None
        );
        link(p);
        send(p, sym("start"));
        p
    }

    /// Check that apply can consume the argument list before starting any actors.
    // local
    fn sup_proper_list_p<A>(xs0: A) -> bool {
        let xs = (if (0 == 1) { sym("xs") } else { xs0 });
        if xs.is_none() {
            true
        } else if pairp(xs) {
            sup_proper_list_p(tail(xs))
        } else {
            None
        }
    }

    /// Return t iff child id cid already appears in seen (by structural equality).
    // local
    fn sup_id_mem_p<A>(cid: A, seen: Vec<A>) -> bool {
        if seen.is_none() {
            None
        } else if (cid == head(seen)) {
            true
        } else {
            sup_id_mem_p(cid, tail(seen))
        }
    }

    /// Validate every legacy child spec synchronously before spawning: proper spec list, exact
    /// (list id fn args) shape, callable fn, proper args list, and unique child ids across the supervisor.
    // local
    fn sup_validate_specs<E>(specs: Vec<E>, seen: Vec<E>) -> bool {
        if specs.is_none() {
            true
        } else if (!pairp(specs)) {
            panic!("{}", "supervisor: child-specs must be a proper list");
        } else {
            let sp0 = head(specs);
            let sp = (if (0 == 1) { sym("spec") } else { sp0 });
            if (!(pairp(sp) && pairp(tail(sp)) && pairp(tail(tail(sp))) && tail(tail(tail(sp))).is_none())) {
                panic!("{}", "supervisor: child spec must be (list id fn args)");
            } else if (!(al_truthy(&(functionp(nth(1, sp)))))) {
                panic!("{}", concat("supervisor: child fn must be callable for id: ", (nth(0, sp)).to_string()));
            } else if (!(al_truthy(&(sup_proper_list_p(nth(2, sp)))))) {
                panic!("{}", concat("supervisor: child args must be a proper list for id: ", (nth(0, sp)).to_string()));
            } else if al_truthy(&(sup_id_mem_p(nth(0, sp), seen))) {
                panic!("{}", concat("supervisor: duplicate child id: ", (nth(0, sp)).to_string()));
            } else {
                sup_validate_specs(tail(specs), cons(nth(0, sp), seen))
            }
        }
    }

    /// Reject duplicate child ids among typed child specs (by structural equality) before spawning anything.
    // local
    // !caps: !e
    fn sup_check_typed_ids<I, R>(specs: Vec<ChildSpec<I, R>>, seen: Vec<I>) -> bool {
        if specs.is_none() {
            true
        } else if al_truthy(&(sup_id_mem_p(childspec_id(head(specs)), seen))) {
            panic!("{}", concat("supervisor: duplicate child id: ", childspec_id(head(specs)).to_string()));
        } else {
            sup_check_typed_ids(tail(specs), cons(childspec_id(head(specs)), seen))
        }
    }

    /// Validate restart-intensity bounds: max-restarts >= 0 and max-seconds >= 1.
    // local
    fn sup_check_intensity(max_restarts: i64, max_seconds: i64) -> bool {
        if (max_restarts < 0) {
            panic!("{}", concat("supervisor: max-restarts must be >= 0, got: ", max_restarts.to_string()));
        } else if (max_seconds < 1) {
            panic!("{}", concat("supervisor: max-seconds must be >= 1, got: ", max_seconds.to_string()));
        } else {
            true
        }
    }

    /// Spawn and link every validated child spec, preserving declaration order.
    // local
    // !caps: (!actors !e)
    fn sup_spawn_all<I, R>(specs: Vec<ChildSpec<I, R>>, acc: Vec<ChildEntry<I, R>>) -> Vec<ChildEntry<I, R>> {
        if specs.is_none() {
            reverse(acc)
        } else {
            let sp = head(specs);
            let cpid = sup_spawn_child(sp);
            sup_spawn_all(tail(specs), cons(vec![cpid, nth(0, vec![childspec_id(sp), sym("id")]), sp], acc))
        }
    }

    /// Respawn and link every child from existing ChildEntry tuples, preserving spec order.
    // local
    // !caps: (!actors !e)
    fn sup_respawn_all<I, R>(entries: Vec<ChildEntry<I, R>>, acc: Vec<ChildEntry<I, R>>) -> Vec<ChildEntry<I, R>> {
        if entries.is_none() {
            reverse(acc)
        } else {
            let ent = head(entries);
            let sp = al_at(ent, 2);
            let cpid = sup_spawn_child(sp);
            sup_respawn_all(tail(entries), cons(vec![cpid, al_at(ent, 1), sp], acc))
        }
    }

    /// Collect (list id pid) pairs for all currently supervised children.
    // local
    // !caps: !e
    fn sup_child_summary<I, R>(children: Vec<ChildEntry<I, R>>, acc: Vec<ChildSummaryItem>) -> Vec<ChildSummaryItem> {
        if children.is_none() {
            reverse(acc)
        } else {
            let ent = head(children);
            sup_child_summary(tail(children), cons(cons(al_at(ent, 1), cons(al_at(ent, 0), None)), acc))
        }
    }

    /// Reverse child entry list xs onto acc without allocating an intermediate reversed list.
    // local
    // !caps: !e
    fn sup_rev_append<I, R>(xs: Vec<ChildEntry<I, R>>, acc: Vec<ChildEntry<I, R>>) -> Vec<ChildEntry<I, R>> {
        if xs.is_none() {
            acc
        } else {
            sup_rev_append(tail(xs), cons(head(xs), acc))
        }
    }

    /// Block until a 'down notice arrives for cpid, re-sending untrappable 'kill every 250ms,
    /// then drain any stale (exit cpid _) signal already queued in the supervisor mailbox.
    // local
    // !caps: !actors
    fn sup_await_down(cpid: SupPid) -> bool {
        let done = {
            let __xar_msg = recv_timeout(250); // recv-match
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
        if al_truthy(&(done)) {
            {
                let __xar_msg = recv_timeout(0); // recv-match
                match __xar_msg {
                    None => {
                        None;
                    }
                    Some(__xar_m) => {
                        if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                            (|p| (p == cpid))(head(tail(__xar_m)))) {
                            let p = head(tail(__xar_m));
                            true;
                        }
                    }
                }
            }
            true
        } else {
            exit_actor(cpid, sym("kill"));
            sup_await_down(cpid)
        }
    }

    /// Terminate children sequentially in list order (callers pass reversed spec order): monitor, unlink,
    /// send untrappable 'kill, and await 'down for each child before stopping the next, so old children are
    /// dead before replacements spawn or stop confirmation is sent.
    // local
    // !caps: !actors
    fn sup_kill_all<I, R>(children: Vec<ChildEntry<I, R>>) -> bool {
        if children.is_none() {
            true
        } else {
            let cpid = al_at(head(children), 0);
            monitor(cpid);
            unlink(cpid);
            exit_actor(cpid, sym("kill"));
            sup_await_down(cpid);
            sup_kill_all(tail(children))
        }
    }

    /// Split children around target-pid into #(prefix-rev entry suffix) in a single pass, or nil if absent.
    // local
    // !caps: !e
    fn sup_split_at<I, R>(children: Vec<ChildEntry<I, R>>, target_pid: SupPid, prefix_rev: Vec<ChildEntry<I, R>>) -> Option<ChildSplit<I, R>> {
        if children.is_none() {
            None
        } else if (al_at(head(children), 0) == target_pid) {
            vec![prefix_rev, head(children), tail(children)]
        } else {
            sup_split_at(tail(children), target_pid, cons(head(children), prefix_rev))
        }
    }

    /// Prune newest-first restart timestamps strictly older than window-ns relative to now,
    /// using overflow-proof age comparison (now - t0 <= window-ns) and stopping at the first expired entry.
    // local
    fn sup_prune_ts(ts_list: Vec<i64>, now: i64, window_ns: i64, acc: Vec<i64>) -> Vec<i64> {
        if ts_list.is_none() {
            reverse(acc)
        } else {
            let t0 = head(ts_list);
            if (al_wrap((now - t0)) <= window_ns) {
                sup_prune_ts(tail(ts_list), now, window_ns, cons(t0, acc))
            } else {
                reverse(acc)
            }
        }
    }

    /// Narrow a caller-supplied strategy symbol into SupStrategy, aborting on unsupported strategy names.
    // local
    fn sup_check_strategy(strategy: Symbol) -> SupStrategy {
        let __xar_case_k = strategy;
        if __xar_case_k == sym("one-for-one") {
            sym("one-for-one")
        } else if __xar_case_k == sym("one-for-all") {
            sym("one-for-all")
        } else if __xar_case_k == sym("rest-for-one") {
            sym("rest-for-one")
        } else {
            panic!("{}", concat("supervisor: unsupported strategy: ", strategy.to_string()));
        }
    }

    /// Build a typed parent notice as cons cells, preserving the wire order without a runtime builder.
    // macro
    pub fn sup_send_notice(parent: Val, tag: Val, fields: Val) -> Val {
        let cells = (|loop_, xs, acc| {
            if xs.is_none() {
                acc
            } else {
                loop_(loop_, tail(xs), vec![sym("cons"), head(xs), acc])
            }
        });
        vec![sym("send"), parent, vec![sym("cons"), tag, cells(cells, reverse(fields), None)]]
    }

    /// one-for-one: respawn only the crashed entry in place and report child-restarted to the parent.
    // local
    // !caps: (!actors !e)
    fn sup_restart_one<I, R>(parent: Pid<SupNotice>, entry: ChildEntry<I, R>, prefix_rev: Vec<ChildEntry<I, R>>, suffix: Vec<ChildEntry<I, R>>, recent_count: i64) -> Vec<ChildEntry<I, R>> {
        let spec = al_at(entry, 2);
        let new_pid = sup_spawn_child(spec);
        let next_children = sup_rev_append(prefix_rev, cons(vec![new_pid, al_at(entry, 1), spec], suffix));
        sup_send_notice(parent, sym("child-restarted"), al_at(entry, 1), al_at(entry, 0), new_pid, recent_count);
        next_children
    }

    /// one-for-all: kill every surviving sibling (newest first), respawn all children in spec order,
    /// and report children-restarted with the fresh child summary.
    // local
    // !caps: (!actors !e)
    fn sup_restart_all<I, R>(parent: Pid<SupNotice>, children: Vec<ChildEntry<I, R>>, entry: ChildEntry<I, R>, prefix_rev: Vec<ChildEntry<I, R>>, suffix: Vec<ChildEntry<I, R>>, recent_count: i64) -> Vec<ChildEntry<I, R>> {
        sup_kill_all(sup_rev_append(suffix, prefix_rev));
        let next_children = sup_respawn_all(children, None);
        sup_send_notice(parent, sym("children-restarted"), sym("one-for-all"), al_at(entry, 1), al_at(entry, 0), sup_child_summary(next_children, None), recent_count);
        next_children
    }

    /// rest-for-one: kill the siblings started after the crashed child (newest first), respawn the crashed
    /// child and those siblings in spec order, and report children-restarted with the fresh child summary.
    // local
    // !caps: (!actors !e)
    fn sup_restart_rest<I, R>(parent: Pid<SupNotice>, entry: ChildEntry<I, R>, prefix_rev: Vec<ChildEntry<I, R>>, suffix: Vec<ChildEntry<I, R>>, recent_count: i64) -> Vec<ChildEntry<I, R>> {
        sup_kill_all(reverse(suffix));
        let next_children = sup_rev_append(prefix_rev, sup_respawn_all(cons(entry, suffix), None));
        sup_send_notice(parent, sym("children-restarted"), sym("rest-for-one"), al_at(entry, 1), al_at(entry, 0), sup_child_summary(next_children, None), recent_count);
        next_children
    }

    /// Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
    /// Parent notices are consed so every element checks against the typed SupNotice handle protocol.
    // local
    // !caps: (!io !actors !e)
    fn sup_loop<I, R>(parent: Pid<SupNotice>, strategy: SupStrategy, children: Vec<ChildEntry<I, R>>, restart_ts: Vec<i64>, max_restarts: SupRestarts, window_ns: SupWindow) -> Symbol {
        let msg = recv();
        if al_eq(msg, sym("stop")) {
            sup_kill_all(reverse(children));
            sup_send_notice(parent, sym("sup-stopped"), self_());
            sym("stopped")
        } else if (!pairp(msg)) {
            sup_loop(parent, strategy, children, restart_ts, max_restarts, window_ns)
        } else {
            let tag = head(msg);
            let rest1 = tail(msg);
            if (al_eq(tag, sym("exit")) && pairp(rest1) && pairp(tail(rest1))) {
                let dead_pid = head(rest1);
                let reason = head(tail(rest1));
                if (!al_truthy(&(pidp(dead_pid)))) {
                    sup_loop(parent, strategy, children, restart_ts, max_restarts, window_ns)
                } else if (dead_pid == parent) {
                    sup_kill_all(reverse(children));
                    if al_eq(reason, sym("normal")) {
                        sym("parent-exit")
                    } else {
                        panic!("{}", concat("supervisor: parent exited: ", reason.to_string()));
                    }
                } else {
                    let sp = sup_split_at(children, dead_pid, None);
                    if sp.is_none() {
                        sup_loop(parent, strategy, children, restart_ts, max_restarts, window_ns)
                    } else {
                        let prefix_rev = al_at(sp, 0);
                        let entry = al_at(sp, 1);
                        let suffix = al_at(sp, 2);
                        let child_pid = al_at(entry, 0);
                        let cid = al_at(entry, 1);
                        if al_eq(reason, sym("normal")) {
                            sup_send_notice(parent, sym("child-done"), cid, child_pid);
                            sup_loop(parent, strategy, sup_rev_append(prefix_rev, suffix), restart_ts, max_restarts, window_ns)
                        } else {
                            let now = sys_time_ns();
                            let recent = cons(now, sup_prune_ts(restart_ts, now, window_ns, None));
                            let recent_count = recent.len();
                            if (recent_count > max_restarts) {
                                sup_kill_all(sup_rev_append(suffix, prefix_rev));
                                sup_send_notice(parent, sym("sup-max-restarts"), cid, child_pid, al_wrap((recent_count - 1)));
                                sym("max-restarts")
                            } else {
                                sup_loop(parent, strategy, {
                                    let __xar_case_k = strategy;
                                    if __xar_case_k == sym("one-for-one") {
                                        sup_restart_one(parent, entry, prefix_rev, suffix, recent_count)
                                    } else if __xar_case_k == sym("one-for-all") {
                                        sup_restart_all(parent, children, entry, prefix_rev, suffix, recent_count)
                                    } else if __xar_case_k == sym("rest-for-one") {
                                        sup_restart_rest(parent, entry, prefix_rev, suffix, recent_count)
                                    } else {
                                        unreachable!("non-exhaustive case")
                                    }
                                }, recent, max_restarts, window_ns)
                            }
                        }
                    }
                }
            } else if (al_eq(tag, sym("which-children")) && pairp(rest1)) {
                {
                    let reply_to = head(rest1);
                    if al_truthy(&(pidp(reply_to))) {
                        send(reply_to, vec![sym("children"), sup_child_summary(children, None)]);
                    }
                }
                sup_loop(parent, strategy, children, restart_ts, max_restarts, window_ns)
            } else if (al_eq(tag, sym("stop")) && pairp(rest1)) {
                sup_kill_all(reverse(children));
                {
                    let reply_to = head(rest1);
                    if al_truthy(&(pidp(reply_to))) {
                        send(reply_to, vec![sym("sup-stopped"), self_()]);
                    } else {
                        sup_send_notice(parent, sym("sup-stopped"), self_());
                    }
                }
                sym("stopped")
            } else {
                sup_loop(parent, strategy, children, restart_ts, max_restarts, window_ns)
            }
        }
    }

    /// Supervisor actor entry: enables trap-exit, precomputes the clamped restart window, spawns/links
    /// children, notifies parent, and loops.
    // local
    // !caps: (!io !actors !e)
    fn sup_entry<I, R>(parent: Pid<SupNotice>, strategy: SupStrategy, child_specs: Vec<ChildSpec<I, R>>, max_restarts: SupRestarts, max_seconds: SupWindow) -> Symbol {
        trap_exit(true);
        let win_sec = (if (max_seconds < 1) { 1 } else { (if (max_seconds > 1000000000) { 1000000000 } else { max_seconds }) });
        let window_ns = al_wrap((win_sec * 1000000000));
        let children = sup_spawn_all(child_specs, None);
        sup_send_notice(parent, sym("sup-ready"), self_(), sup_child_summary(children, None));
        sup_loop(parent, strategy, children, None, max_restarts, window_ns)
    }

    /// Spawn the supervisor actor itself, which owns starting and restarting the given specs.
    // local
    // !caps: (!io !actors !e)
    fn sup_start<I, R>(parent: Pid<SupNotice>, strategy: SupStrategy, child_specs: Vec<ChildSpec<I, R>>, max_restarts: SupRestarts, max_seconds: SupWindow) -> Pid<SupCtl> {
        spawn(
            (|| {
                sup_entry(parent, strategy, child_specs, max_restarts, max_seconds)
            }),
            None
        )
    }

    /// Verify that a dynamically supplied typed child spec is a ChildSpec built by acr-child-spec.
    /// make-ChildSpec is module-private and acr-child-spec guards its start thunk as a function.
    // local
    fn sup_typed_spec_p<A>(spec0: A) -> bool {
        let spec = (if (0 == 1) { sym("spec") } else { spec0 });
        childspec_p(spec)
    }

    /// Walk a typed child-spec list dynamically so malformed elements or dotted tails fail synchronously.
    // local
    fn sup_check_typed_specs_loop<A>(specs0: A) -> bool {
        let specs = (if (0 == 1) { sym("specs") } else { specs0 });
        if specs.is_none() {
            true
        } else if (!pairp(specs)) {
            panic!("{}", "supervisor: typed child specs must be a proper list");
        } else if al_truthy(&(sup_typed_spec_p(head(specs)))) {
            sup_check_typed_specs_loop(tail(specs))
        } else {
            panic!("{}", "supervisor: typed child spec must be a ChildSpec created by acr-child-spec");
        }
    }

    /// Reject a malformed typed child-spec list in the caller before spawning the supervisor or children.
    // local
    // !caps: !e
    fn sup_check_typed_specs<I, R>(specs: Vec<ChildSpec<I, R>>) -> bool {
        sup_check_typed_specs_loop(specs)
    }

    /// Build a typed child spec for start-supervisor-typed from an id and a nullary entry thunk.
    /// Taking !e here is what stops a pure caller from smuggling in an effectful child.
    // !caps: !e
    pub fn acr_child_spec<I, R>(id: I, start: impl Fn() -> R) -> ChildSpec<I, R> {
        make_childspec(id, start)
    }

    /// Start a supervisor over typed child specs with an explicit sliding intensity window
    /// (max-restarts in max-seconds). Every child start is checked through !e, so nothing here is dynamic.
    // !caps: (!io !actors !e)
    pub fn start_supervisor_typed_opts<I, R>(strategy: Symbol, child_specs: Vec<ChildSpec<I, R>>, max_restarts: i64, max_seconds: i64) -> Pid<SupCtl> {
        sup_check_intensity(max_restarts, max_seconds);
        sup_check_typed_specs(child_specs);
        sup_check_typed_ids(child_specs, None);
        sup_start(self_(), sup_check_strategy(strategy), child_specs, max_restarts, max_seconds)
    }

    /// Start a supervisor over typed child specs with the default 60-second restart-intensity window.
    // !caps: (!io !actors !e)
    pub fn start_supervisor_typed<I, R>(strategy: Symbol, child_specs: Vec<ChildSpec<I, R>>, max_restarts: i64) -> Pid<SupCtl> {
        start_supervisor_typed_opts(strategy, child_specs, max_restarts, 60)
    }

    /// Child spec built from a legacy untyped (list id fn args) entry: its callable publishes no effects,
    /// so only this adapter is instantiated at !dyn and pays for dynamic application.
    pub type LegacySpec<I, R> = ChildSpec<I, R>;

    /// Convert one validated legacy child spec into a ChildSpec whose thunk applies fn to args.
    // local
    // !caps: !dyn
    fn legacy_child_spec<E, I, R>(spec0: E) -> LegacySpec<I, R> {
        let spec = nth(0, vec![spec0, sym("spec")]);
        let cfn = nth(1, spec);
        let cargs = nth(2, spec);
        make_childspec(
            nth(0, spec),
            (|| {
                apply(cfn, cargs)
            })
        )
    }

    /// Convert a validated legacy child-spec list into typed specs, preserving declaration order.
    // local
    // !caps: !dyn
    fn legacy_child_specs<E, I, R>(specs: Vec<E>, acc: Vec<LegacySpec<I, R>>) -> Vec<LegacySpec<I, R>> {
        if specs.is_none() {
            reverse(acc)
        } else {
            legacy_child_specs(tail(specs), cons(legacy_child_spec(head(specs)), acc))
        }
    }

    /// Validate restart limits and the complete legacy child list in the caller, then start the supervisor on
    /// typed specs.
    // local
    // !caps: (!io !actors !dyn)
    fn sup_start_legacy<E>(parent: Pid<SupNotice>, strategy: SupStrategy, child_specs: Vec<E>, max_restarts: i64, max_seconds: i64) -> Pid<SupCtl> {
        sup_check_intensity(max_restarts, max_seconds);
        sup_validate_specs(child_specs, None);
        sup_start(parent, strategy, legacy_child_specs(child_specs, None), max_restarts, max_seconds)
    }

    /// Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
    /// child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
    // !caps: (!io !actors !dyn)
    pub fn start_supervisor_opts<E>(strategy: Symbol, child_specs: Vec<E>, max_restarts: i64, max_seconds: i64) -> Pid<SupCtl> {
        sup_start_legacy(self_(), sup_check_strategy(strategy), child_specs, max_restarts, max_seconds)
    }

    /// Start a supervisor actor with a default 60-second sliding restart-intensity window.
    /// Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
    // !caps: (!io !actors !dyn)
    pub fn start_supervisor<S, E>(strategy_or_parent: S, child_specs: Vec<E>, max_restarts: i64) -> Pid<SupCtl> {
        if al_truthy(&(pidp(strategy_or_parent))) {
            let parent = nth(0, vec![strategy_or_parent, sym("pid")]);
            sup_start_legacy(parent, sym("one-for-one"), child_specs, max_restarts, 60)
        } else if symbolp(strategy_or_parent) {
            sup_start_legacy(self_(), sup_check_strategy(string_to_symbol(strategy_or_parent.to_string())), child_specs, max_restarts, 60)
        } else {
            panic!("{}", concat("supervisor: expected strategy symbol or parent pid, got: ", strategy_or_parent.to_string()));
        }
    }

}

