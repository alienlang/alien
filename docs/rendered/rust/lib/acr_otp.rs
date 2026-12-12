// [Alien pure view (rust) | 66 fns, 14 structs | 53 effectful]
// effects: spawn=8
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_otp {
    // export: genmsg, genreply, gen-start, gen-call, gen-cast, gen-stop, dynsupcmd, dynsupreply, dyn-sup-start, dyn-sup-start-child, dyn-sup-terminate-child, dyn-sup-which-children, dyn-sup-stop, taskpoolcmd, taskpoolreply, tpworkercmd, tpdone, task-pool-start, task-pool-start-opts, task-pool-submit, task-pool-stop, pubsubcmd, pubsubreply, pubsubsubmsg, psevent, psctrl, pubsub-start, pubsub-subscribe, pubsub-unsubscribe, pubsub-publish, pubsub-stop, acr-otp-self-check

    use acr_supervisor as sup;

    use acr_ref as ref_;

    /// Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_demonitor) ref).
    // local
    // !caps: !actors
    fn __acr_rt_demonitor(ref_: i64) -> bool {
        let _s = self_();
        if al_truthy(&(pidp(_s))) {
            (ref_ >= 0)
        } else {
            None
        }
    }

    /// Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p).
    // local
    // !caps: !actors
    fn __acr_rt_pid_alive<M>(p: Pid<M>) -> bool {
        let _s = self_();
        if al_eq(p, _s) {
            true
        } else {
            pidp(p)
        }
    }

    /// Cancel an active remote monitor by reference to avoid stale down messages.
    // local
    // !caps: !actors
    fn otp_demonitor(ref_: i64) -> bool {
        __acr_rt_demonitor(ref_)
    }

    /// Allocate a process-wide unique correlation reference (falling back to clock only on stock runtime).
    // local
    // !caps: (!io !actors)
    fn otp_fresh_ref() -> i64 {
        let r = ref_::acr_make_ref();
        if r.is_none() {
            sys_time_ns()
        } else {
            r
        }
    }

    /// Clamp a non-negative millisecond duration to 1_000_000_000 ms so ns scaling and grace additions never wrap i64.
    // local
    fn otp_clamp_ms(ms: i64) -> i64 {
        if (ms <= 0) {
            0
        } else if (ms > 1000000000) {
            1000000000
        } else {
            ms
        }
    }

    /// Emit a recv-match blocking forever when neg-expr < 0 or timing out after after-expr with default-expr.
    // macro
    pub fn recv_match_opt(neg_expr: Val, after_expr: Val, default_expr: Val, clauses: Val) -> Val {
        vec![
            sym("if"),
            vec![sym("fx<"), neg_expr, 0],
            cons(sym("recv-match"), clauses),
            cons(sym("recv-match"), append(clauses, vec![vec![vec![sym(":after"), after_expr], default_expr]]))
        ]
    }

    /// Reply messages sent by a gen-server (or a call proxy) back to a synchronous caller.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GenReply<R> {
        GenCallReply(i64, R),
        GenCallFailed(i64),
        GenStopped(i64),
    }

    /// Command messages accepted by a gen-server actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum GenMsg<Q, R, K> {
        GenCall(i64, Pid<GenReply<R>>, Q),
        GenCast(K),
        GenStop(i64, Pid<GenReply<R>>),
    }

    /// Main gen-server recv-match TCO loop dispatching calls, casts, and stop requests.
    // local
    // !caps: (!actors !ec !ek)
    fn gen_srv_loop<S, Q, R, K>(state: S, handle_call: impl Fn(S, Q) -> (S, R), handle_cast: impl Fn(S, K) -> S) -> Symbol {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_otp::GenMsg::GenCall(ref__2, from, req) => {
                let result = handle_call(state, req);
                let new_state = head(result);
                let reply = tail(result);
                send(from, acr_otp::GenReply::GenCallReply(ref__2, reply));
                gen_srv_loop(new_state, handle_call, handle_cast)
            }
            acr_otp::GenMsg::GenCast(msg) => {
                let new_state = handle_cast(state, msg);
                gen_srv_loop(new_state, handle_call, handle_cast)
            }
            acr_otp::GenMsg::GenStop(ref__2, from) => {
                send(from, acr_otp::GenReply::GenStopped(ref__2));
                sym("stopped")
            }
            _ => {
                gen_srv_loop(state, handle_call, handle_cast)
            }
        }
    }

    /// Spawn a typed gen-server actor with initial state and synchronous call / async cast handlers.
    // !caps: (!actors !ec !ek)
    pub fn gen_start<S, Q, R, K>(init_state: S, handle_call: impl Fn(S, Q) -> (S, R), handle_cast: impl Fn(S, K) -> S) -> Pid<GenMsg<Q, R, K>> {
        spawn(
            (|| {
                gen_srv_loop(init_state, handle_call, handle_cast)
            }),
            None
        )
    }

    /// Discard gen-server replies left over from earlier timed-out calls (calls are synchronous).
    // local
    // !caps: !actors
    fn gen_flush_stale<R>() -> bool {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                true
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_otp::GenReply::GenCallReply(_, _) => {
                        gen_flush_stale()
                    }
                    acr_otp::GenReply::GenCallFailed(_) => {
                        gen_flush_stale()
                    }
                    acr_otp::GenReply::GenStopped(_) => {
                        gen_flush_stale()
                    }
                }
            }
        }
    }

    /// Consume a one-shot proxy's terminal DOWN so completed calls leave zero stale mail.
    // local
    // !caps: !actors
    fn otp_await_down<M>(p: Pid<M>) -> bool {
        let __xar_msg = recv_timeout(1000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|from| (from == p))(head(tail(__xar_m)))) {
                    let from = head(tail(__xar_m));
                    true
                } else {
                    None
                }
            }
        }
    }

    /// Wait in a call proxy for the reply, the server's exit (link or remote monitor), or the timeout.
    // local
    // !caps: (!io !actors)
    fn gen_proxy_wait<Q, R, K>(srv: Pid<GenMsg<Q, R, K>>, ref_: i64, mref: i64, timeout_ms: i64) -> Option<(bool, R)> {
        recv_match_opt(timeout_ms, timeout_ms, None, (acr_otp::GenReply::GenCallReply(r2, reply))(_when, (r2 == ref_), cons(true, reply)), (vec![sym("exit"), p, _wild])(_when, (p == srv), None), (vec![sym(":down"), mr, _wild, _wild])(_when, ((mref > 0) && (mr == mref)), None))
    }

    /// One-shot call proxy: sends the request before linking srv (so a send failure such as full
    /// mailbox or unserializable payload can never propagate an abnormal exit signal into srv),
    /// then watches srv through a removable link (or cancellable remote monitor) and forwards one outcome.
    // local
    // !caps: (!io !actors)
    fn gen_call_proxy<Q, R, K>(srv: Pid<GenMsg<Q, R, K>>, req: Q, ref_: i64, caller: Pid<GenReply<R>>, timeout_ms: i64) -> Symbol {
        sup::trap_exit(true);
        let me: Pid<GenReply<R>> = self_();
        if (!al_truthy(&(__acr_rt_pid_alive(srv)))) {
            send(caller, acr_otp::GenReply::GenCallFailed(ref_));
            sym("noproc")
        } else {
            send(srv, acr_otp::GenMsg::GenCall(ref_, me, req));
            sup::link(srv);
            let early = {
                let __xar_msg = recv_timeout(0); // recv-match
                match __xar_msg {
                    None => {
                        None
                    }
                    Some(__xar_m) => {
                        match __xar_m {
                            acr_otp::GenReply::GenCallReply(r2, reply) if (r2 == ref_) => {
                                cons(true, reply)
                            }
                            _ => None
                        }
                    }
                }
            };
            if (!early.is_none()) {
                sup::unlink(srv);
                send(caller, acr_otp::GenReply::GenCallReply(ref_, tail(early)));
                sym("done")
            } else {
                let mref = {
                    let __xar_msg = recv_timeout(0); // recv-match
                    match __xar_msg {
                        None => {
                            0
                        }
                        Some(__xar_m) => {
                            if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                                (|p, why| ((p == srv) && al_eq(why, sym("noproc"))))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
                                let p = head(tail(__xar_m));
                                let why = head(tail(tail(__xar_m)));
                                let m = monitor(srv);
                                if numberp(m) {
                                    al_wrap((m + 0))
                                } else {
                                    -1
                                }
                            } else {
                                None
                            }
                        }
                    }
                };
                if (mref < 0) {
                    let late = {
                        let __xar_msg = recv_timeout(0); // recv-match
                        match __xar_msg {
                            None => {
                                None
                            }
                            Some(__xar_m) => {
                                match __xar_m {
                                    acr_otp::GenReply::GenCallReply(r2, reply) if (r2 == ref_) => {
                                        cons(true, reply)
                                    }
                                    _ => None
                                }
                            }
                        }
                    };
                    if late.is_none() {
                        send(caller, acr_otp::GenReply::GenCallFailed(ref_));
                    } else {
                        send(caller, acr_otp::GenReply::GenCallReply(ref_, tail(late)));
                    }
                    sym("noproc")
                } else {
                    let got = gen_proxy_wait(srv, ref_, mref, timeout_ms);
                    if (mref > 0) {
                        otp_demonitor(mref);
                    } else {
                        sup::unlink(srv);
                    }
                    if got.is_none() {
                        send(caller, acr_otp::GenReply::GenCallFailed(ref_));
                    } else {
                        send(caller, acr_otp::GenReply::GenCallReply(ref_, tail(got)));
                    }
                    sym("done")
                }
            }
        }
    }

    /// Synchronous call with crash fast-fail and timeout; a monitored one-shot proxy keeps the server's
    /// monitor list bounded, absorbs late replies, and fast-fails if sending the request fails.
    // !caps: (!io !actors)
    pub fn gen_call<Q, R, K>(srv: Pid<GenMsg<Q, R, K>>, req: Q, timeout_ms: i64) -> Option<R> {
        if (!al_truthy(&(__acr_rt_pid_alive(srv)))) {
            None
        } else {
            gen_flush_stale();
            let me: Pid<GenReply<R>> = self_();
            let ref__2 = otp_fresh_ref();
            let tms = (if (timeout_ms < 0) { -1 } else { otp_clamp_ms(timeout_ms) });
            let proxy = spawn(
                (|| {
                    gen_call_proxy(srv, req, ref__2, me, tms)
                }),
                None
            );
            monitor(proxy);
            recv_match_opt(tms, al_wrap((tms + 2000)), None, (acr_otp::GenReply::GenCallReply(r2, reply))(_when, (r2 == ref__2), otp_await_down(proxy), reply), acr_otp::GenReply::GenCallFailed(r2)(_when, (r2 == ref__2), otp_await_down(proxy), None), (vec![sym("down"), p, _wild])(_when, (p == proxy), None))
        }
    }

    /// Asynchronous fire-and-forget cast to a gen-server.
    // !caps: !actors
    pub fn gen_cast<Q, R, K>(srv: Pid<GenMsg<Q, R, K>>, msg: K) -> bool {
        send(srv, acr_otp::GenMsg::GenCast(msg))
    }

    /// Cleanly stop a gen-server, returning t on stop or already-down and nil on timeout.
    /// The single monitor it installs is released when the server exits.
    // !caps: (!io !actors)
    pub fn gen_stop<Q, R, K>(srv: Pid<GenMsg<Q, R, K>>, timeout_ms: i64) -> bool {
        gen_flush_stale();
        let me: Pid<GenReply<R>> = self_();
        let ref__2 = otp_fresh_ref();
        let tms = otp_clamp_ms(timeout_ms);
        let mref = monitor(srv);
        send(srv, acr_otp::GenMsg::GenStop(ref__2, me));
        let how = {
            let __xar_msg = recv_timeout(tms); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    if (matches!(__xar_m, acr_otp::GenReply::GenStopped(..)) && (|r2| (r2 == ref__2))(__xar_m.ref_)) {
                        let r2 = __xar_m.ref_;
                        sym("stopped")
                    } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (al_truthy(&(pidp(p))) && (p == srv)))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        sym("down")
                    } else if ((is_pair(__xar_m) && (head(__xar_m) == sym(":down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && (is_pair(tail(tail(tail(__xar_m)))) && tail(tail(tail(tail(__xar_m)))).is_none())))) &&
                        (|mr| (numberp(mref) && (mr == mref)))(head(tail(__xar_m)))) {
                        let mr = head(tail(__xar_m));
                        sym("down")
                    } else {
                        None
                    }
                }
            }
        };
        if numberp(mref) {
            otp_demonitor(al_wrap((mref + 0)));
        }
        if how.is_none() {
            None
        } else if (al_eq(how, sym("stopped")) && (!numberp(mref))) {
            let __xar_msg = recv_timeout(1000); // recv-match
            match __xar_msg {
                None => {
                    true
                }
                Some(__xar_m) => {
                    if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (al_truthy(&(pidp(p))) && (p == srv)))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        true
                    } else {
                        None
                    }
                }
            }
        } else {
            true
        }
    }

    /// Reply messages sent by a dynamic supervisor back to callers.
    #[derive(Debug, Clone, PartialEq)]
    pub enum DynSupReply<M> {
        DynSupStarted(i64, Option<Pid<M>>),
        DynSupTermed(i64, bool),
        DynSupChildren(i64, Vec<(Symbol, Pid<M>)>),
        DynSupStopped(i64),
    }

    /// Command messages accepted by a dynamic supervisor actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum DynSupCmd<M> {
        DynSupStartChild(i64, Pid<DynSupReply<M>>, Symbol),
        DynSupTermChild(i64, Pid<DynSupReply<M>>, Symbol),
        DynSupWhichChildren(i64, Pid<DynSupReply<M>>),
        DynSupStop(i64, Pid<DynSupReply<M>>),
        DynSupChildLinked(Pid<M>),
    }

    /// Supervisor bookkeeping: live children by id, children whose kill was not yet confirmed, and
    /// the restart timestamps inside the sliding intensity window.
    pub struct DsupState<M> {
        pub children: HashMap<Symbol, Pid<M>>,
        pub zombies: HashMap<Symbol, Pid<M>>,
        pub restart_ts: Vec<i64>,
        pub max_restarts: i64,
        pub max_seconds: i64,
    }

    pub fn make_dsupstate<M>(children: HashMap<Symbol, Pid<M>>, zombies: HashMap<Symbol, Pid<M>>, restart_ts: Vec<i64>, max_restarts: i64, max_seconds: i64) -> DsupState<M> {
        DsupState { children, zombies, restart_ts, max_restarts, max_seconds }
    }

    /// Prune restart timestamps strictly older than window-ns relative to now (overflow-proof age check).
    // local
    fn dsup_prune_ts(ts: Vec<i64>, now: i64, window_ns: i64, acc: Vec<i64>) -> Vec<i64> {
        if ts.is_none() {
            reverse(acc)
        } else if (al_wrap((now - head(ts))) <= window_ns) {
            dsup_prune_ts(tail(ts), now, window_ns, cons(head(ts), acc))
        } else {
            dsup_prune_ts(tail(ts), now, window_ns, acc)
        }
    }

    /// Spawn a child that links itself to the supervisor and confirms the link before running its body,
    /// preventing both spurious noproc reports on fast normal exit and unlinked ghost children if killed
    /// immediately after dyn-sup-start-child returns.
    // local
    // !caps: (!actors !ef)
    fn dsup_spawn_child<M, R>(sup_self: Pid<DynSupCmd<M>>, body: impl Fn(Symbol) -> R, cid: Symbol) -> Pid<M> {
        let c: Pid<M> = spawn(
            (|| {
                sup::link(sup_self);
                {
                    let me: Pid<M> = self_();
                    send(sup_self, acr_otp::DynSupCmd::DynSupChildLinked(me));
                }
                body(cid)
            }),
            None
        );
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                c
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_otp::DynSupCmd::DynSupChildLinked(p) if (p == c) => {
                        c
                    }
                    _ => None
                }
            }
        }
    }

    /// Await 'down for every pid in the map until the shared deadline; returns the pids still alive.
    // local
    // !caps: (!io !actors)
    fn dsup_await_downs<M>(waiting: HashMap<Pid<M>, bool>, deadline_ns: i64) -> HashMap<Pid<M>, bool> {
        if (waiting.len() == 0) {
            waiting
        } else {
            let rem = al_wrap((deadline_ns - sys_time_ns()));
            if (rem <= 0) {
                waiting
            } else {
                let rem_ms = al_wrap((1 + al_wrap(al_div(al_wrap((rem - 1)), 1000000))));
                let __xar_msg = recv_timeout(rem_ms); // recv-match
                match __xar_msg {
                    None => {
                        waiting
                    }
                    Some(__xar_m) => {
                        if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                            (|p| (al_truthy(&(pidp(p))) && waiting.contains_key(p)))(head(tail(__xar_m)))) {
                            let p = head(tail(__xar_m));
                            dsup_await_downs(map_del(waiting, p), deadline_ns)
                        } else {
                            None
                        }
                    }
                }
            }
        }
    }

    /// Monitor and kill every child pid without waiting, collecting the pids that owe a 'down.
    // local
    // !caps: !actors
    fn dsup_kill_pids<M>(pids: Vec<Pid<M>>, acc: HashMap<Pid<M>, bool>) -> HashMap<Pid<M>, bool> {
        if pids.is_none() {
            acc
        } else {
            let p = head(pids);
            monitor(p);
            sup::exit_actor(p, sym("kill"));
            dsup_kill_pids(tail(pids), map_put(acc, p, true))
        }
    }

    /// Collect the pid values of a children map.
    // local
    fn dsup_pids_of<M>(ks: Vec<Symbol>, ch: HashMap<Symbol, Pid<M>>, acc: Vec<Pid<M>>) -> Vec<Pid<M>> {
        if ks.is_none() {
            acc
        } else {
            dsup_pids_of(tail(ks), ch, cons(ch.get(head(ks)), acc))
        }
    }

    /// Kill all children concurrently and wait for them under one shared deadline; t when all died.
    // local
    // !caps: (!io !actors)
    fn dsup_kill_all<M>(ch: HashMap<Symbol, Pid<M>>, timeout_ms: i64) -> bool {
        let tms = otp_clamp_ms(timeout_ms);
        let waiting = dsup_kill_pids(dsup_pids_of(map_keys(ch), ch, None), HashMap::new());
        let left = dsup_await_downs(waiting, al_wrap((sys_time_ns() + al_wrap((tms * 1000000)))));
        (left.len() == 0)
    }

    /// Kill both live children and unreaped zombies concurrently under one shared deadline.
    // local
    // !caps: (!io !actors)
    fn dsup_kill_both<M>(ch: HashMap<Symbol, Pid<M>>, zs: HashMap<Symbol, Pid<M>>, timeout_ms: i64) -> bool {
        let tms = otp_clamp_ms(timeout_ms);
        let all_pids = dsup_pids_of(map_keys(zs), zs, dsup_pids_of(map_keys(ch), ch, None));
        let waiting = dsup_kill_pids(all_pids, HashMap::new());
        let left = dsup_await_downs(waiting, al_wrap((sys_time_ns() + al_wrap((tms * 1000000)))));
        (left.len() == 0)
    }

    /// Collect (pair id pid) entries from the children map tail-recursively.
    // local
    fn dsup_children_list<M>(ks: Vec<Symbol>, ch: HashMap<Symbol, Pid<M>>, acc: Vec<(Symbol, Pid<M>)>) -> Vec<(Symbol, Pid<M>)> {
        if ks.is_none() {
            reverse(acc)
        } else {
            let k = head(ks);
            dsup_children_list(tail(ks), ch, cons(cons(k, ch.get(k)), acc))
        }
    }

    /// Find the child id whose pid matches dead-pid, or nil.
    // local
    fn dsup_find_id_by_pid<M>(ks: Vec<Symbol>, ch: HashMap<Symbol, Pid<M>>, dead_pid: Pid<M>) -> Option<Symbol> {
        if ks.is_none() {
            None
        } else if (ch.get(head(ks)) == dead_pid) {
            head(ks)
        } else {
            dsup_find_id_by_pid(tail(ks), ch, dead_pid)
        }
    }

    /// Copy a supervisor state with new children and zombie maps.
    // local
    fn dsup_with<M>(st: DsupState<M>, ch: HashMap<Symbol, Pid<M>>, zs: HashMap<Symbol, Pid<M>>) -> DsupState<M> {
        make_dsupstate(
            ch,
            zs,
            dsupstate_restart_ts(st),
            dsupstate_max_restarts(st),
            dsupstate_max_seconds(st)
        )
    }

    /// Forget a zombie child once its exit or down notice proves it is gone.
    // local
    fn dsup_reap_zombie<M>(st: DsupState<M>, dead: Pid<M>) -> DsupState<M> {
        let zs = dsupstate_zombies(st);
        let zid = dsup_find_id_by_pid(map_keys(zs), zs, dead);
        if zid.is_none() {
            st
        } else {
            dsup_with(st, dsupstate_children(st), map_del(zs, zid))
        }
    }

    /// Dynamic supervisor loop with captured child body closure for child (re)spawning.
    // local
    // !caps: (!io !actors !ef)
    fn dsup_loop<M, R>(body: impl Fn(Symbol) -> R, st: DsupState<M>) -> Symbol {
        let me: Pid<DynSupCmd<M>> = self_();
        let children = dsupstate_children(st);
        let zombies = dsupstate_zombies(st);
        let __xar_msg = recv(); // recv-match
        if matches!(__xar_msg, acr_otp::DynSupCmd::DynSupStartChild(..)) {
            let ref__2 = __xar_msg.ref_;
            let from = __xar_msg.reply_to;
            let cid = __xar_msg.id;
            if (children.contains_key(cid) || zombies.contains_key(cid)) {
                send(from, acr_otp::DynSupReply::DynSupStarted(ref__2, None));
                dsup_loop(body, st)
            } else {
                let cpid = dsup_spawn_child(me, body, cid);
                send(from, acr_otp::DynSupReply::DynSupStarted(ref__2, cpid));
                dsup_loop(body, dsup_with(st, map_put(children, cid, cpid), zombies))
            }
        } else if matches!(__xar_msg, acr_otp::DynSupCmd::DynSupTermChild(..)) {
            let ref__2 = __xar_msg.ref_;
            let from = __xar_msg.reply_to;
            let cid = __xar_msg.id;
            if (!children.contains_key(cid)) {
                send(from, acr_otp::DynSupReply::DynSupTermed(ref__2, None));
                dsup_loop(body, st)
            } else {
                let cpid = children.get(cid);
                let dead = dsup_kill_all(map_put(HashMap::new(), cid, cpid), 5000);
                send(from, acr_otp::DynSupReply::DynSupTermed(ref__2, dead));
                dsup_loop(body, dsup_with(st, map_del(children, cid), (if al_truthy(&(dead)) { zombies } else { map_put(zombies, cid, cpid) })))
            }
        } else if matches!(__xar_msg, acr_otp::DynSupCmd::DynSupWhichChildren(..)) {
            let ref__2 = __xar_msg.ref_;
            let from = __xar_msg.reply_to;
            send(
                from,
                acr_otp::DynSupReply::DynSupChildren(ref__2, dsup_children_list(map_keys(children), children, None))
            );
            dsup_loop(body, st)
        } else if matches!(__xar_msg, acr_otp::DynSupCmd::DynSupStop(..)) {
            let ref__2 = __xar_msg.ref_;
            let from = __xar_msg.reply_to;
            dsup_kill_both(children, zombies, 5000);
            send(from, acr_otp::DynSupReply::DynSupStopped(ref__2));
            sym("stopped")
        } else if (is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) {
            let dead_pid = head(tail(__xar_msg));
            dsup_loop(body, (if al_truthy(&(pidp(dead_pid))) { dsup_reap_zombie(st, dead_pid) } else { st }))
        } else if (is_pair(__xar_msg) && (head(__xar_msg) == sym("exit")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) {
            let dead_pid = head(tail(__xar_msg));
            let reason = head(tail(tail(__xar_msg)));
            let cid = if al_truthy(&(pidp(dead_pid))) {
                dsup_find_id_by_pid(map_keys(children), children, dead_pid)
            } else {
                None
            };
            if cid.is_none() {
                dsup_loop(body, (if al_truthy(&(pidp(dead_pid))) { dsup_reap_zombie(st, dead_pid) } else { st }))
            } else if al_eq(reason, sym("normal")) {
                dsup_loop(body, dsup_with(st, map_del(children, cid), zombies))
            } else {
                let now = sys_time_ns();
                let win_sec = {
                    let s0 = dsupstate_max_seconds(st);
                    if (s0 < 1) {
                        1
                    } else if (s0 > 1000000000) {
                        1000000000
                    } else {
                        s0
                    }
                };
                let window_ns = al_wrap((win_sec * 1000000000));
                let recent = cons(now, dsup_prune_ts(dsupstate_restart_ts(st), now, window_ns, None));
                if (recent.len() > dsupstate_max_restarts(st)) {
                    dsup_kill_both(map_del(children, cid), zombies, 5000);
                    sym("max-restarts")
                } else {
                    let new_pid = dsup_spawn_child(me, body, cid);
                    dsup_loop(body, make_dsupstate(
                        map_put(children, cid, new_pid),
                        zombies,
                        recent,
                        dsupstate_max_restarts(st),
                        dsupstate_max_seconds(st)
                    ))
                }
            }
        } else {
            dsup_loop(body, st)
        }
    }

    /// Spawn a dynamic supervisor whose children run child-body (given the child id) under a sliding
    /// restart-intensity window; each child is linked to the supervisor before its body starts.
    // !caps: (!io !actors !ef)
    pub fn dyn_sup_start<M, R>(max_restarts: i64, max_seconds: i64, child_body: impl Fn(Symbol) -> R) -> Pid<DynSupCmd<M>> {
        if (max_restarts < 0) {
            panic!("{}", concat("dyn-sup: max-restarts must be >= 0, got: ", max_restarts.to_string()));
        } else if (max_seconds < 1) {
            panic!("{}", concat("dyn-sup: max-seconds must be >= 1, got: ", max_seconds.to_string()));
        } else {
            let wsec = (if (max_seconds > 1000000000) { 1000000000 } else { max_seconds });
            spawn(
                (|| {
                    sup::trap_exit(true);
                    dsup_loop(child_body, make_dsupstate(HashMap::new(), HashMap::new(), None, max_restarts, wsec))
                }),
                None
            )
        }
    }

    /// Discard dynamic-supervisor replies left over from earlier timed-out calls.
    // local
    // !caps: !actors
    fn dsup_flush_stale<M>() -> bool {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                true
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_otp::DynSupReply::DynSupStarted(_, _) => {
                        dsup_flush_stale()
                    }
                    acr_otp::DynSupReply::DynSupTermed(_, _) => {
                        dsup_flush_stale()
                    }
                    acr_otp::DynSupReply::DynSupChildren(_, _) => {
                        dsup_flush_stale()
                    }
                    acr_otp::DynSupReply::DynSupStopped(_) => {
                        dsup_flush_stale()
                    }
                }
            }
        }
    }

    /// Emit a synchronous dynamic-supervisor RPC: fast-fail if dead, flush stale replies, match on fresh ref.
    // macro
    pub fn dsup_rpc(sup_pid: Val, msg_ctor: Val, msg_args: Val, reply_ctor: Val, has_val: Val) -> Val {
        let reply_pat = if al_truthy(&(has_val)) {
            vec![reply_ctor, sym("r2"), sym("val")]
        } else {
            vec![reply_ctor, sym("r2")]
        };
        let reply_res = (if al_truthy(&(has_val)) { sym("val") } else { true });
        vec![
            sym("if"),
            vec![sym("not"), vec![sym("__acr_rt_pid_alive"), sup_pid]],
            None,
            vec![
                sym("progn"),
                vec![sym("dsup-flush-stale")],
                vec![
                    sym("let*"),
                    vec![
                        vec![vec![sym("me"), vec![sym("pid"), vec![sym("dynsupreply"), sym("m")]]], vec![sym("self")]],
                        vec![sym("ref"), vec![sym("otp-fresh-ref")]]
                    ],
                    vec![sym("send"), sup_pid, cons(msg_ctor, cons(sym("ref"), cons(sym("me"), msg_args)))],
                    vec![
                        sym("recv-match"),
                        vec![reply_pat, sym(":when"), vec![sym("fx="), sym("r2"), sym("ref")], reply_res],
                        vec![vec![sym(":after"), 10000], None]
                    ]
                ]
            ]
        ]
    }

    /// Request the dynamic supervisor to start a new child by id; nil if the id is taken or still dying.
    // !caps: (!io !actors)
    pub fn dyn_sup_start_child<M>(sup_pid: Pid<DynSupCmd<M>>, id: Symbol) -> Option<Pid<M>> {
        dsup_rpc(sup_pid, dynsupstartchild, id(), dynsupstarted, true)
    }

    /// Terminate a child by id; t only when its death was confirmed, nil if unknown or not yet dead.
    // !caps: (!io !actors)
    pub fn dyn_sup_terminate_child<M>(sup_pid: Pid<DynSupCmd<M>>, id: Symbol) -> bool {
        dsup_rpc(sup_pid, dynsuptermchild, id(), dynsuptermed, true)
    }

    /// Query the dynamic supervisor for the current list of children as (list (pair sym pid)).
    // !caps: (!io !actors)
    pub fn dyn_sup_which_children<M>(sup_pid: Pid<DynSupCmd<M>>) -> Vec<(Symbol, Pid<M>)> {
        dsup_rpc(sup_pid, dynsupwhichchildren, None, dynsupchildren, true)
    }

    /// Cleanly stop the dynamic supervisor, killing all children concurrently (5 s shared deadline).
    // !caps: (!io !actors)
    pub fn dyn_sup_stop<M>(sup_pid: Pid<DynSupCmd<M>>) -> bool {
        dsup_rpc(sup_pid, dynsupstop, None, dynsupstopped, None)
    }

    /// Reply messages sent from a task pool back to a submitter (TpFull: queue at max-pending).
    #[derive(Debug, Clone, PartialEq)]
    pub enum TaskPoolReply<R> {
        TpResult(i64, R),
        TpError(i64),
        TpFull(i64),
    }

    /// Pending task entry waiting in the pool queue; deadline is absolute sys-time-ns (0 = none).
    pub struct TpPending<A, R> {
        pub ref_: i64,
        pub caller: Pid<TaskPoolReply<R>>,
        pub arg: A,
        pub deadline: i64,
    }

    pub fn make_tppending<A, R>(ref_: i64, caller: Pid<TaskPoolReply<R>>, arg: A, deadline: i64) -> TpPending<A, R> {
        TpPending { ref_, caller, arg, deadline }
    }

    /// In-flight task metadata tracked per busy worker for crash fast-fail and completion checks.
    pub struct TpInFlight<R> {
        pub ref_: i64,
        pub caller: Pid<TaskPoolReply<R>>,
    }

    pub fn make_tpinflight<R>(ref_: i64, caller: Pid<TaskPoolReply<R>>) -> TpInFlight<R> {
        TpInFlight { ref_, caller }
    }

    /// Command messages accepted by a task-pool worker actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum TpWorkerCmd<A, R> {
        TpRunTask(i64, Pid<TaskPoolReply<R>>, A),
        TpWorkerStop,
    }

    /// Command messages accepted by a task-pool dispatcher actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum TaskPoolCmd<A, R> {
        TpSubmit(i64, Pid<TaskPoolReply<R>>, A, i64),
        TpDone(i64, Pid<TaskPoolReply<R>>, R, Pid<TpWorkerCmd<A, R>>),
        TpPoolStop,
    }

    /// Dispatcher state: idle and all workers, busy assignments, and a bounded two-list FIFO queue.
    pub struct TpState<A, R> {
        pub idle: Vec<Pid<TpWorkerCmd<A, R>>>,
        pub all: Vec<Pid<TpWorkerCmd<A, R>>>,
        pub busy: HashMap<Pid<TpWorkerCmd<A, R>>, TpInFlight<R>>,
        pub front: Vec<TpPending<A, R>>,
        pub back: Vec<TpPending<A, R>>,
        pub npend: i64,
        pub max_pend: i64,
    }

    pub fn make_tpstate<A, R>(idle: Vec<Pid<TpWorkerCmd<A, R>>>, all: Vec<Pid<TpWorkerCmd<A, R>>>, busy: HashMap<Pid<TpWorkerCmd<A, R>>, TpInFlight<R>>, front: Vec<TpPending<A, R>>, back: Vec<TpPending<A, R>>, npend: i64, max_pend: i64) -> TpState<A, R> {
        TpState { idle, all, busy, front, back, npend, max_pend }
    }

    /// Emit a make-tpstate expression replacing only the specified (:field expr) pairs on st.
    // macro
    pub fn upd_tpstate(st: Val, updates: Val) -> Val {
        let sv = (if symbolp(st) { st } else { sym("__tp_st") });
        let fields = vec![
            cons(sym(":idle"), sym("tpstate-idle")),
            cons(sym(":all"), sym("tpstate-all")),
            cons(sym(":busy"), sym("tpstate-busy")),
            cons(sym(":front"), sym("tpstate-front")),
            cons(sym(":back"), sym("tpstate-back")),
            cons(sym(":npend"), sym("tpstate-npend")),
            cons(sym(":max-pend"), sym("tpstate-max-pend"))
        ];
        let find_upd = (|self_, f, acc_fn, us| {
            if us.is_none() {
                vec![acc_fn, sv]
            } else if al_eq(head(head(us)), f) {
                head(tail(head(us)))
            } else {
                self_(self_, f, acc_fn, tail(us))
            }
        });
        let args = (|self_, fs, acc| {
            if fs.is_none() {
                reverse(acc)
            } else {
                self_(self_, tail(fs), cons(find_upd(find_upd, head(head(fs)), tail(head(fs)), updates), acc))
            }
        });
        let form = cons(sym("make-tpstate"), args(args, fields, None));
        if symbolp(st) {
            form
        } else {
            vec![sym("let"), vec![vec![sv, st]], form]
        }
    }

    /// Worker actor loop: executes captured worker-fn on submitted args and reports results to the pool.
    // local
    // !caps: (!actors !e)
    fn tp_worker_loop<A, R>(pool: Pid<TaskPoolCmd<A, R>>, worker_fn: impl Fn(A) -> R) -> Symbol {
        let me: Pid<TpWorkerCmd<A, R>> = self_();
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_otp::TpWorkerCmd::TpRunTask(ref__2, caller, arg) => {
                {
                    let result = worker_fn(arg);
                    send(pool, acr_otp::TaskPoolCmd::TpDone(ref__2, caller, result, me));
                }
                tp_worker_loop(pool, worker_fn)
            }
            acr_otp::TpWorkerCmd::TpWorkerStop => {
                sym("stopped")
            }
            _ => {
                tp_worker_loop(pool, worker_fn)
            }
        }
    }

    /// Send stop signal to all workers.
    // local
    // !caps: !actors
    fn tp_stop_workers<A, R>(ws: Vec<Pid<TpWorkerCmd<A, R>>>) -> bool {
        if ws.is_none() {
            true
        } else {
            send(head(ws), acr_otp::TpWorkerCmd::TpWorkerStop);
            tp_stop_workers(tail(ws))
        }
    }

    /// Remove a specific worker pid from a worker list.
    // local
    fn tp_remove_worker<A, R>(ws: Vec<Pid<TpWorkerCmd<A, R>>>, target: Pid<TpWorkerCmd<A, R>>, acc: Vec<Pid<TpWorkerCmd<A, R>>>) -> Vec<Pid<TpWorkerCmd<A, R>>> {
        if ws.is_none() {
            reverse(acc)
        } else if (head(ws) == target) {
            tp_remove_worker(tail(ws), target, acc)
        } else {
            tp_remove_worker(tail(ws), target, cons(head(ws), acc))
        }
    }

    /// True when pid is a member of the worker list.
    // local
    fn tp_member<A, R>(ws: Vec<Pid<TpWorkerCmd<A, R>>>, target: Pid<TpWorkerCmd<A, R>>) -> bool {
        if ws.is_none() {
            None
        } else if (head(ws) == target) {
            true
        } else {
            tp_member(tail(ws), target)
        }
    }

    /// Spawn one worker linked to the (exit-trapping) pool, so worker death reaches the pool as an
    /// exit message and pool death takes its workers down; links leave no residue on the pool.
    // local
    // !caps: (!actors !e)
    fn tp_spawn_worker<A, R>(pool: Pid<TaskPoolCmd<A, R>>, worker_fn: impl Fn(A) -> R) -> Pid<TpWorkerCmd<A, R>> {
        let w: Pid<TpWorkerCmd<A, R>> = spawn(
            (|| {
                tp_worker_loop(pool, worker_fn)
            }),
            None
        );
        sup::link(w);
        w
    }

    /// Spawn n linked worker actors, collecting their typed pids.
    // local
    // !caps: (!actors !e)
    fn tp_spawn_workers<A, R>(pool: Pid<TaskPoolCmd<A, R>>, worker_fn: impl Fn(A) -> R, n: i64, acc: Vec<Pid<TpWorkerCmd<A, R>>>) -> Vec<Pid<TpWorkerCmd<A, R>>> {
        if (n <= 0) {
            acc
        } else {
            tp_spawn_workers(pool, worker_fn, al_wrap((n - 1)), cons(tp_spawn_worker(pool, worker_fn), acc))
        }
    }

    /// Keep only non-expired pending tasks in FIFO order, counting how many survive.
    // local
    fn tp_filter_live<A, R>(xs: Vec<TpPending<A, R>>, now: i64, acc: Vec<TpPending<A, R>>, n: i64) -> (Vec<TpPending<A, R>>, i64) {
        if xs.is_none() {
            cons(reverse(acc), n)
        } else {
            let task = head(xs);
            let dl = tppending_deadline(task);
            if ((dl > 0) && (now > dl)) {
                tp_filter_live(tail(xs), now, acc, n)
            } else {
                tp_filter_live(tail(xs), now, cons(task, acc), al_wrap((n + 1)))
            }
        }
    }

    /// Purge expired entries from both pending lists before enforcing max-pend so dead tasks cannot cause TpFull.
    // local
    fn tp_purge_expired<A, R>(st: TpState<A, R>, now: i64) -> TpState<A, R> {
        let all = append(tpstate_front(st), reverse(tpstate_back(st)));
        let kept = tp_filter_live(all, now, None, 0);
        upd_tpstate(st, _front(head(kept)), _back(None), _npend(tail(kept)))
    }

    /// Pop the next pending task whose caller has not given up, dropping expired ones; returns
    /// (pair task-or-nil state).
    // local
    // !caps: !io
    fn tp_pop_live<A, R>(st: TpState<A, R>) -> (Option<TpPending<A, R>>, TpState<A, R>) {
        let front = tpstate_front(st);
        let back = tpstate_back(st);
        if (front.is_none() && back.is_none()) {
            cons(None, st)
        } else if front.is_none() {
            tp_pop_live(upd_tpstate(st, _front(reverse(back)), _back(None)))
        } else {
            let task = head(front);
            let dl = tppending_deadline(task);
            let st1 = upd_tpstate(st, _front(tail(front)), _npend(al_wrap((tpstate_npend(st) - 1))));
            if ((dl > 0) && (sys_time_ns() > dl)) {
                tp_pop_live(st1)
            } else {
                cons(task, st1)
            }
        }
    }

    /// Give worker w the next live pending task, or return it to the idle list when the queue is empty.
    // local
    // !caps: (!io !actors)
    fn tp_assign<A, R>(st: TpState<A, R>, w: Pid<TpWorkerCmd<A, R>>) -> TpState<A, R> {
        let popped = tp_pop_live(st);
        let task = head(popped);
        let st1 = tail(popped);
        if task.is_none() {
            upd_tpstate(st1, _idle(cons(w, tpstate_idle(st1))))
        } else {
            send(
                w,
                acr_otp::TpWorkerCmd::TpRunTask(tppending_ref(task), tppending_caller(task), tppending_arg(task))
            );
            upd_tpstate(st1, _busy(map_put(tpstate_busy(st1), w, make_tpinflight(tppending_ref(task), tppending_caller(task)))))
        }
    }

    /// Reply TpError to every queued caller.
    // local
    // !caps: !actors
    fn tp_fail_pending<A, R>(ps: Vec<TpPending<A, R>>) -> bool {
        if ps.is_none() {
            true
        } else {
            send(tppending_caller(head(ps)), acr_otp::TaskPoolReply::TpError(tppending_ref(head(ps))));
            tp_fail_pending(tail(ps))
        }
    }

    /// Reply TpError to every caller with a task in flight.
    // local
    // !caps: !actors
    fn tp_fail_busy<A, R>(ks: Vec<Pid<TpWorkerCmd<A, R>>>, busy: HashMap<Pid<TpWorkerCmd<A, R>>, TpInFlight<R>>) -> bool {
        if ks.is_none() {
            true
        } else {
            let inf = busy.get(head(ks));
            send(tpinflight_caller(inf), acr_otp::TaskPoolReply::TpError(tpinflight_ref(inf)));
            tp_fail_busy(tail(ks), busy)
        }
    }

    /// Pool dispatcher recv-match TCO loop: bounded admission, validated completions, and replacement
    /// of any dead worker (busy or idle) so capacity is never lost.
    // local
    // !caps: (!io !actors !e)
    fn tp_pool_loop<A, R>(pool_self: Pid<TaskPoolCmd<A, R>>, worker_fn: impl Fn(A) -> R, st: TpState<A, R>) -> Symbol {
        let idle = tpstate_idle(st);
        let busy = tpstate_busy(st);
        let __xar_msg = recv(); // recv-match
        if matches!(__xar_msg, acr_otp::TaskPoolCmd::TpSubmit(..)) {
            let ref__2 = __xar_msg.ref_;
            let caller = __xar_msg.caller;
            let arg = __xar_msg.arg;
            let dl = __xar_msg.deadline;
            let now = sys_time_ns();
            if ((dl > 0) && (now > dl)) {
                tp_pool_loop(pool_self, worker_fn, st)
            } else if (!idle.is_none()) {
                let w = head(idle);
                send(w, acr_otp::TpWorkerCmd::TpRunTask(ref__2, caller, arg));
                tp_pool_loop(pool_self, worker_fn, upd_tpstate(st, _idle(tail(idle)), _busy(map_put(busy, w, make_tpinflight(ref__2, caller)))))
            } else {
                let st1 = (if (tpstate_npend(st) >= tpstate_max_pend(st)) { tp_purge_expired(st, now) } else { st });
                if (tpstate_npend(st1) >= tpstate_max_pend(st1)) {
                    send(caller, acr_otp::TaskPoolReply::TpFull(ref__2));
                    tp_pool_loop(pool_self, worker_fn, st1)
                } else {
                    tp_pool_loop(pool_self, worker_fn, upd_tpstate(st1, _back(cons(make_tppending(ref__2, caller, arg, dl), tpstate_back(st1))), _npend(al_wrap((tpstate_npend(st1) + 1)))))
                }
            }
        } else if matches!(__xar_msg, acr_otp::TaskPoolCmd::TpDone(..)) {
            let ref__2 = __xar_msg.ref_;
            let caller = __xar_msg.caller;
            let result = __xar_msg.val;
            let worker_pid = __xar_msg.worker;
            if (busy.contains_key(worker_pid) &&
                (tpinflight_ref(busy.get(worker_pid)) == ref__2) &&
                (tpinflight_caller(busy.get(worker_pid)) == caller)) {
                send(caller, acr_otp::TaskPoolReply::TpResult(ref__2, result));
                tp_pool_loop(pool_self, worker_fn, tp_assign(upd_tpstate(st, _busy(map_del(busy, worker_pid))), worker_pid))
            } else {
                tp_pool_loop(pool_self, worker_fn, st)
            }
        } else if (is_pair(__xar_msg) && (head(__xar_msg) == sym("exit")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) {
            let dead_w = head(tail(__xar_msg));
            if (al_truthy(&(pidp(dead_w))) && al_truthy(&(tp_member(tpstate_all(st), dead_w)))) {
                let busy1 = if busy.contains_key(dead_w) {
                    {
                        let inf = busy.get(dead_w);
                        send(tpinflight_caller(inf), acr_otp::TaskPoolReply::TpError(tpinflight_ref(inf)));
                        map_del(busy, dead_w)
                    }
                } else {
                    busy
                };
                let idle1 = tp_remove_worker(idle, dead_w, None);
                let all1 = tp_remove_worker(tpstate_all(st), dead_w, None);
                let new_w = tp_spawn_worker(pool_self, worker_fn);
                tp_pool_loop(pool_self, worker_fn, tp_assign(upd_tpstate(st, _idle(idle1), _all(cons(new_w, all1)), _busy(busy1)), new_w))
            } else {
                tp_pool_loop(pool_self, worker_fn, st)
            }
        } else if matches!(__xar_msg, acr_otp::TaskPoolCmd::TpPoolStop) {
            tp_fail_busy(map_keys(busy), busy);
            tp_fail_pending(tpstate_front(st));
            tp_fail_pending(reverse(tpstate_back(st)));
            tp_stop_workers(tpstate_all(st));
            sym("stopped")
        } else {
            tp_pool_loop(pool_self, worker_fn, st)
        }
    }

    /// Start a task pool with at least 1 worker and at most max-pending queued tasks (>= 1);
    /// submissions beyond the bound are rejected immediately instead of growing the queue.
    // !caps: (!io !actors !e)
    pub fn task_pool_start_opts<A, R>(workers: i64, max_pending: i64, worker_fn: impl Fn(A) -> R) -> Pid<TaskPoolCmd<A, R>> {
        let n = (if (workers < 1) { 1 } else { workers });
        let cap = (if (max_pending < 1) { 1 } else { max_pending });
        spawn(
            (|| {
                sup::trap_exit(true);
                let me: Pid<TaskPoolCmd<A, R>> = self_();
                let ws = tp_spawn_workers(me, worker_fn, n, None);
                tp_pool_loop(me, worker_fn, make_tpstate(ws, ws, HashMap::new(), None, None, 0, cap))
            }),
            None
        )
    }

    /// Start a task pool with at least 1 worker green actor and the default 1024-task queue bound.
    // !caps: (!io !actors !e)
    pub fn task_pool_start<A, R>(workers: i64, worker_fn: impl Fn(A) -> R) -> Pid<TaskPoolCmd<A, R>> {
        task_pool_start_opts(workers, 1024, worker_fn)
    }

    /// Discard task-pool replies left over from earlier timed-out submissions (submits are synchronous).
    // local
    // !caps: !actors
    fn tp_flush_stale<R>() -> bool {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                true
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_otp::TaskPoolReply::TpResult(_, _) => {
                        tp_flush_stale()
                    }
                    acr_otp::TaskPoolReply::TpError(_) => {
                        tp_flush_stale()
                    }
                    acr_otp::TaskPoolReply::TpFull(_) => {
                        tp_flush_stale()
                    }
                }
            }
        }
    }

    /// Wait in a task-pool submit proxy for the pool reply, pool exit (link/monitor), or timeout.
    // local
    // !caps: (!io !actors)
    fn tp_proxy_wait<A, R>(pool: Pid<TaskPoolCmd<A, R>>, ref_: i64, mref: i64, timeout_ms: i64) -> TaskPoolReply<R> {
        recv_match_opt(timeout_ms, timeout_ms, acr_otp::TaskPoolReply::TpError(ref_), (acr_otp::TaskPoolReply::TpResult(r2, result))(
            _when,
            (r2 == ref_),
            acr_otp::TaskPoolReply::TpResult(ref_, result)
        ), acr_otp::TaskPoolReply::TpError(r2)(_when, (r2 == ref_), acr_otp::TaskPoolReply::TpError(ref_)), acr_otp::TaskPoolReply::TpFull(r2)(_when, (r2 == ref_), acr_otp::TaskPoolReply::TpFull(ref_)), (vec![sym("exit"), p, _wild])(_when, (p == pool), acr_otp::TaskPoolReply::TpError(ref_)), (vec![sym(":down"), mr, _wild, _wild])(
            _when,
            ((mref > 0) && (mr == mref)),
            acr_otp::TaskPoolReply::TpError(ref_)
        ))
    }

    /// One-shot submit proxy: sends TpSubmit before linking pool (so a send failure cannot propagate an
    /// abnormal exit into pool), then watches pool via a removable link or remote monitor.
    // local
    // !caps: (!io !actors)
    fn tp_submit_proxy<A, R>(pool: Pid<TaskPoolCmd<A, R>>, arg: A, ref_: i64, dl: i64, caller: Pid<TaskPoolReply<R>>, timeout_ms: i64) -> Symbol {
        sup::trap_exit(true);
        let me: Pid<TaskPoolReply<R>> = self_();
        if (!al_truthy(&(__acr_rt_pid_alive(pool)))) {
            send(caller, acr_otp::TaskPoolReply::TpError(ref_));
            sym("noproc")
        } else {
            send(pool, acr_otp::TaskPoolCmd::TpSubmit(ref_, me, arg, dl));
            sup::link(pool);
            let early = {
                let __xar_msg = recv_timeout(0); // recv-match
                match __xar_msg {
                    None => {
                        None
                    }
                    Some(__xar_m) => {
                        match __xar_m {
                            acr_otp::TaskPoolReply::TpResult(r2, result) if (r2 == ref_) => {
                                acr_otp::TaskPoolReply::TpResult(ref_, result)
                            }
                            acr_otp::TaskPoolReply::TpError(r2) if (r2 == ref_) => {
                                acr_otp::TaskPoolReply::TpError(ref_)
                            }
                            acr_otp::TaskPoolReply::TpFull(r2) if (r2 == ref_) => {
                                acr_otp::TaskPoolReply::TpFull(ref_)
                            }
                            _ => None
                        }
                    }
                }
            };
            if (!early.is_none()) {
                sup::unlink(pool);
                send(caller, early);
                sym("done")
            } else {
                let mref = {
                    let __xar_msg = recv_timeout(0); // recv-match
                    match __xar_msg {
                        None => {
                            0
                        }
                        Some(__xar_m) => {
                            if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                                (|p, why| ((p == pool) && al_eq(why, sym("noproc"))))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
                                let p = head(tail(__xar_m));
                                let why = head(tail(tail(__xar_m)));
                                let m = monitor(pool);
                                if numberp(m) {
                                    al_wrap((m + 0))
                                } else {
                                    -1
                                }
                            } else {
                                None
                            }
                        }
                    }
                };
                if (mref < 0) {
                    let late = {
                        let __xar_msg = recv_timeout(0); // recv-match
                        match __xar_msg {
                            None => {
                                acr_otp::TaskPoolReply::TpError(ref_)
                            }
                            Some(__xar_m) => {
                                match __xar_m {
                                    acr_otp::TaskPoolReply::TpResult(r2, result) if (r2 == ref_) => {
                                        acr_otp::TaskPoolReply::TpResult(ref_, result)
                                    }
                                    acr_otp::TaskPoolReply::TpError(r2) if (r2 == ref_) => {
                                        acr_otp::TaskPoolReply::TpError(ref_)
                                    }
                                    acr_otp::TaskPoolReply::TpFull(r2) if (r2 == ref_) => {
                                        acr_otp::TaskPoolReply::TpFull(ref_)
                                    }
                                    _ => None
                                }
                            }
                        }
                    };
                    send(caller, late);
                    sym("noproc")
                } else {
                    let rep = tp_proxy_wait(pool, ref_, mref, timeout_ms);
                    if (mref > 0) {
                        otp_demonitor(mref);
                    } else {
                        sup::unlink(pool);
                    }
                    send(caller, rep);
                    sym("done")
                }
            }
        }
    }

    /// Submit a serializable argument and block until result, worker/pool crash, full queue, or timeout
    /// (nil for all failures); a task still queued at its deadline is dropped unexecuted.
    // !caps: (!io !actors)
    pub fn task_pool_submit<A, R>(pool: Pid<TaskPoolCmd<A, R>>, arg: A, timeout_ms: i64) -> Option<R> {
        if (!al_truthy(&(__acr_rt_pid_alive(pool)))) {
            None
        } else {
            tp_flush_stale();
            let me: Pid<TaskPoolReply<R>> = self_();
            let ref__2 = otp_fresh_ref();
            let tms = (if (timeout_ms < 0) { -1 } else { otp_clamp_ms(timeout_ms) });
            let dl = (if (tms < 0) { 0 } else { al_wrap((sys_time_ns() + al_wrap((tms * 1000000)))) });
            let proxy = spawn(
                (|| {
                    tp_submit_proxy(pool, arg, ref__2, dl, me, tms)
                }),
                None
            );
            monitor(proxy);
            recv_match_opt(tms, al_wrap((tms + 2000)), None, (acr_otp::TaskPoolReply::TpResult(r2, result))(_when, (r2 == ref__2), otp_await_down(proxy), result), acr_otp::TaskPoolReply::TpError(r2)(_when, (r2 == ref__2), otp_await_down(proxy), None), acr_otp::TaskPoolReply::TpFull(r2)(_when, (r2 == ref__2), otp_await_down(proxy), None), (vec![sym("down"), p, _wild])(_when, (p == proxy), None))
        }
    }

    /// Stop the task pool: queued and in-flight callers get TpError, then all workers stop.
    // !caps: !actors
    pub fn task_pool_stop<A, R>(pool: Pid<TaskPoolCmd<A, R>>) -> bool {
        send(pool, acr_otp::TaskPoolCmd::TpPoolStop)
    }

    /// Message protocol accepted by pub-sub subscribers: published events or control tags.
    #[derive(Debug, Clone, PartialEq)]
    pub enum PubSubSubMsg<Q> {
        PsEvent(Symbol, Q),
        PsCtrl(Symbol),
    }

    /// Reply messages sent by a pub-sub actor back to callers.
    #[derive(Debug, Clone, PartialEq)]
    pub enum PubSubReply {
        PubSubStopped(i64),
    }

    /// Command messages accepted by a pub-sub actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum PubSubCmd<Q> {
        PsSubscribe(Symbol, Pid<PubSubSubMsg<Q>>),
        PsUnsubscribe(Symbol, Pid<PubSubSubMsg<Q>>),
        PsPublish(Symbol, Q),
        PsStop(i64, Pid<PubSubReply>),
    }

    /// Remove a subscriber pid from all topics in the topic map.
    // local
    fn ps_evict_from_all<P>(topics: HashMap<Symbol, HashMap<P, bool>>, ks: Vec<Symbol>, dead: P) -> HashMap<Symbol, HashMap<P, bool>> {
        if ks.is_none() {
            topics
        } else {
            let k = head(ks);
            let subs = topics.get(k);
            let subs1 = (if subs.contains_key(dead) { map_del(subs, dead) } else { subs });
            let topics1 = (if (subs1.len() == 0) { map_del(topics, k) } else { map_put(topics, k, subs1) });
            ps_evict_from_all(topics1, tail(ks), dead)
        }
    }

    /// True when pid is still subscribed to any topic.
    // local
    fn ps_subscribed_p<P>(topics: HashMap<Symbol, HashMap<P, bool>>, ks: Vec<Symbol>, who: P) -> bool {
        if ks.is_none() {
            None
        } else if topics.get(head(ks)).contains_key(who) {
            true
        } else {
            ps_subscribed_p(topics, tail(ks), who)
        }
    }

    /// Deliver one event, dropping it for a subscriber whose mailbox is full: a send that raises
    /// (ALIEN_ACR_MAX_MBOX back-pressure) must never crash the broker shared by every subscriber.
    // local
    // !caps: (!actors !try)
    fn ps_try_send<Q>(sub: Pid<PubSubSubMsg<Q>>, msg: PubSubSubMsg<Q>) -> bool {
        let r = xa_try(
            (|| -> bool {
                send(sub, msg);
                true
            })
        );
        (vecp(r) && al_eq(al_at(r, 0), sym("ok")))
    }

    /// Send a message to each subscriber pid for a topic (lossy only for overloaded subscribers).
    // local
    // !caps: (!actors !try)
    fn ps_fanout<Q>(ks: Vec<Pid<PubSubSubMsg<Q>>>, topic: Symbol, payload: Q) -> bool {
        if ks.is_none() {
            true
        } else {
            ps_try_send(head(ks), acr_otp::PubSubSubMsg::PsEvent(topic, payload));
            ps_fanout(tail(ks), topic, payload)
        }
    }

    /// Cancel and forget the remote monitor of a subscriber that left its last topic. A local monitor (ref 0)
    /// cannot be cancelled, so its entry stays until the subscriber's 'down and a re-subscribe reuses it
    /// instead of stacking one more uncancellable monitor per subscribe/unsubscribe cycle.
    // local
    // !caps: !actors
    fn ps_prune<Q>(topics: HashMap<Symbol, HashMap<Pid<PubSubSubMsg<Q>>, bool>>, monitored: HashMap<Pid<PubSubSubMsg<Q>>, i64>, who: Pid<PubSubSubMsg<Q>>) -> HashMap<Pid<PubSubSubMsg<Q>>, i64> {
        if (monitored.contains_key(who) &&
            (monitored.get(who) > 0) &&
            (!(al_truthy(&(ps_subscribed_p(topics, map_keys(topics), who)))))) {
            otp_demonitor(monitored.get(who));
            map_del(monitored, who)
        } else {
            monitored
        }
    }

    /// Give a stopping caller time to drain its mailbox before dropping an undeliverable acknowledgment.
    // local
    // !caps: (!actors !try)
    fn ps_ack_stop(to: Pid<PubSubReply>, reply: PubSubReply, retries: i64) -> bool {
        let r = xa_try(
            (|| {
                send(to, reply)
            })
        );
        if al_eq(al_at(r, 0), sym("ok")) {
            true
        } else if (retries <= 0) {
            None
        } else {
            let __xar_msg = recv_timeout(10); // recv-match
            match __xar_msg {
                None => {
                    ps_ack_stop(to, reply, al_wrap((retries - 1)))
                }
                Some(__xar_m) => {
                                    None
                }
            }
        }
    }

    /// Pub-sub monitor bookkeeping without spawning an actor: a local subscriber (monitor ref 0) stays in the
    /// monitored set after leaving its last topic, since its runtime monitor cannot be cancelled and a new one
    /// per re-subscribe would leak, and a subscriber still in another topic keeps its local or remote entry.
    // !caps: !actors
    pub fn acr_otp_self_check() -> bool {
        let who: Pid<PubSubSubMsg<String>> = self_();
        let topics = map_put(HashMap::new(), sym("other"), map_put(HashMap::new(), who, true));
        let local = map_put(HashMap::new(), who, 0);
        let remote = map_put(HashMap::new(), who, 7);
        (
            (ps_prune(HashMap::new(), local, who)).contains_key(who) &&
            (
                (ps_prune(topics, local, who)).contains_key(who) &&
                (ps_prune(topics, remote, who)).contains_key(who)
            )
        )
    }

    /// Pub-sub actor main recv-match TCO loop managing topics, subscribers, and monitors; monitored maps each
    /// watched subscriber to its remote monitor ref (pruned on its last unsubscribe) or 0 for a local monitor
    /// (kept until its 'down, since the runtime cannot cancel it).
    ///   Runtime monitor delivery is best effort when the broker mailbox fills;
    ///   an explicit unsubscribe does not depend on a monitor notice.
    // local
    // !caps: (!actors !try)
    fn ps_loop<Q>(topics: HashMap<Symbol, HashMap<Pid<PubSubSubMsg<Q>>, bool>>, monitored: HashMap<Pid<PubSubSubMsg<Q>>, i64>) -> Symbol {
        let __xar_msg = recv(); // recv-match
        if matches!(__xar_msg, acr_otp::PubSubCmd::PsSubscribe(..)) {
            let topic = __xar_msg.topic;
            let subscriber = __xar_msg.sub;
            let subs = (if topics.contains_key(topic) { topics.get(topic) } else { HashMap::new() });
            let subs1 = map_put(subs, subscriber, true);
            let topics1 = map_put(topics, topic, subs1);
            let monitored1 = if monitored.contains_key(subscriber) {
                monitored
            } else {
                {
                    let mr = monitor(subscriber);
                    map_put(monitored, subscriber, (if numberp(mr) { al_wrap((mr + 0)) } else { 0 }))
                }
            };
            ps_loop(topics1, monitored1)
        } else if matches!(__xar_msg, acr_otp::PubSubCmd::PsUnsubscribe(..)) {
            let topic = __xar_msg.topic;
            let subscriber = __xar_msg.sub;
            if topics.contains_key(topic) {
                let subs = topics.get(topic);
                let subs1 = (if subs.contains_key(subscriber) { map_del(subs, subscriber) } else { subs });
                let topics1 = (if (subs1.len() == 0) { map_del(topics, topic) } else { map_put(topics, topic, subs1) });
                ps_loop(topics1, ps_prune(topics1, monitored, subscriber))
            } else {
                ps_loop(topics, monitored)
            }
        } else if matches!(__xar_msg, acr_otp::PubSubCmd::PsPublish(..)) {
            let topic = __xar_msg.topic;
            let payload = __xar_msg.payload;
            if topics.contains_key(topic) {
                let subs = topics.get(topic);
                ps_fanout(map_keys(subs), topic, payload);
                ps_loop(topics, monitored)
            } else {
                ps_loop(topics, monitored)
            }
        } else if (is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) {
            let dead_pid = head(tail(__xar_msg));
            if (al_truthy(&(pidp(dead_pid))) && monitored.contains_key(dead_pid)) {
                ps_loop(ps_evict_from_all(topics, map_keys(topics), dead_pid), map_del(monitored, dead_pid))
            } else {
                ps_loop(topics, monitored)
            }
        } else if (is_pair(__xar_msg) && (head(__xar_msg) == sym(":down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && (is_pair(tail(tail(tail(__xar_msg)))) && tail(tail(tail(tail(__xar_msg)))).is_none())))) {
            let mr = head(tail(__xar_msg));
            let dead_pid = head(tail(tail(__xar_msg)));
            if (al_truthy(&(pidp(dead_pid))) &&
                monitored.contains_key(dead_pid) &&
                (monitored.get(dead_pid) == mr)) {
                ps_loop(ps_evict_from_all(topics, map_keys(topics), dead_pid), map_del(monitored, dead_pid))
            } else {
                ps_loop(topics, monitored)
            }
        } else if matches!(__xar_msg, acr_otp::PubSubCmd::PsStop(..)) {
            let ref__2 = __xar_msg.ref_;
            let from = __xar_msg.reply_to;
            ps_ack_stop(from, acr_otp::PubSubReply::PubSubStopped(ref__2), 50);
            sym("stopped")
        } else {
            ps_loop(topics, monitored)
        }
    }

    /// Start a pub-sub actor managing topic subscriptions with automatic dead-subscriber eviction; it needs
    /// !try because fanout drops (rather than crashes on) events for subscribers whose mailbox is full.
    // !caps: (!actors !try)
    pub fn pubsub_start<Q>() -> Pid<PubSubCmd<Q>> {
        spawn(
            (|| {
                ps_loop(HashMap::new(), HashMap::new())
            }),
            None
        )
    }

    /// Subscribe a pid to a topic on the pub-sub actor.
    // !caps: !actors
    pub fn pubsub_subscribe<Q>(ps: Pid<PubSubCmd<Q>>, topic: Symbol, subscriber: Pid<PubSubSubMsg<Q>>) -> bool {
        send(ps, acr_otp::PubSubCmd::PsSubscribe(topic, subscriber))
    }

    /// Unsubscribe a pid from a topic on the pub-sub actor.
    // !caps: !actors
    pub fn pubsub_unsubscribe<Q>(ps: Pid<PubSubCmd<Q>>, topic: Symbol, subscriber: Pid<PubSubSubMsg<Q>>) -> bool {
        send(ps, acr_otp::PubSubCmd::PsUnsubscribe(topic, subscriber))
    }

    /// Publish a message to all subscribers of a topic.
    // !caps: !actors
    pub fn pubsub_publish<Q>(ps: Pid<PubSubCmd<Q>>, topic: Symbol, msg: Q) -> bool {
        send(ps, acr_otp::PubSubCmd::PsPublish(topic, msg))
    }

    /// Discard pub-sub stop replies left over from earlier timed-out calls.
    // local
    // !caps: !actors
    fn ps_flush_stale() -> bool {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                true
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_otp::PubSubReply::PubSubStopped(_) => {
                        ps_flush_stale()
                    }
                }
            }
        }
    }

    /// Request broker shutdown and wait for its acknowledgment, preserving unrelated caller messages.
    // !caps: (!io !actors)
    pub fn pubsub_stop<Q>(ps: Pid<PubSubCmd<Q>>) -> bool {
        if (!al_truthy(&(__acr_rt_pid_alive(ps)))) {
            None
        } else {
            ps_flush_stale();
            let me: Pid<PubSubReply> = self_();
            let ref__2 = otp_fresh_ref();
            send(ps, acr_otp::PubSubCmd::PsStop(ref__2, me));
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_otp::PubSubReply::PubSubStopped(r2) if (r2 == ref__2) => {
                            true
                        }
                        _ => None
                    }
                }
            }
        }
    }

}

