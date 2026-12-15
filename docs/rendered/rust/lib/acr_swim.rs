// [Alien pure view (rust) | 91 fns, 8 structs | 32 effectful]
// effects: spawn=1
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
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_swim {
    // export: swimconfig, swimmember, swimrumor, swimmsg, swimreply, swimpid, swimstate, swimstatus, swimphase, swimping, swimack, swimpingreq, swimindirectping, swimindirectack, swimgossip, swimjoinhello, make-swimconfig, make-swimrumor, swimmember-id, swimmember-node-pid, swimmember-status, swimmember-incarnation, swimmember-since-ns, swim-default-config, swim-start, swim-start-opts, swim-join, swim-members, swim-alive-members, swim-gossip-state, swim-get-state, swim-inject-suspect, swim-crash-node, swim-stop, swim-incarnation-max, swim-dead-cap, swim-relay-cap, swim-dead-retention-ns, swim-state-new, swim-state-handle, swim-state-tick, swim-state-members, swim-state-member, swim-state-incarnation, swim-state-probe-phase, swim-state-probe-target, swim-state-probe-seq, swim-state-relay-count, swim-state-next-tick-ns

    use acr_crdt as crdt;

    /// Membership state of one node; a closed union so member dispatch is exhaustive and typo-proof.
    pub type SwimStatus = Symbol /* 'alive | 'suspect | 'dead */;

    /// Failure-detector probe phase: no probe in flight, awaiting a direct ACK, or awaiting an indirect ACK.
    pub type SwimPhase = Symbol /* 'idle | 'direct | 'indirect */;

    /// Positive protocol timing in milliseconds (a zero period or timeout would spin the detector).
    pub type SwimMs = i64 /* refine ms: (> ms 0) */;

    /// Non-negative peer count for indirect-probe helpers and gossip fanout.
    pub type SwimFanout = i64 /* refine k: (>= k 0) */;

    /// Admissible incarnation number in [0, 2^60 - 1] (see swim-incarnation-max).
    pub type SwimInc = i64 /* refine n: (and (>= n 0) (<= n 1152921504606846975)) */;

    /// Tunable SWIM failure-detector and gossip protocol timings (milliseconds and fanout counts).
    pub struct SwimConfig {
        pub period_ms: SwimMs,
        pub ack_timeout_ms: SwimMs,
        pub indirect_timeout_ms: SwimMs,
        pub suspect_timeout_ms: SwimMs,
        pub indirect_k: SwimFanout,
        pub gossip_fanout: SwimFanout,
    }

    pub fn make_swimconfig(period_ms: SwimMs, ack_timeout_ms: SwimMs, indirect_timeout_ms: SwimMs, suspect_timeout_ms: SwimMs, indirect_k: SwimFanout, gossip_fanout: SwimFanout) -> SwimConfig {
        SwimConfig { period_ms, ack_timeout_ms, indirect_timeout_ms, suspect_timeout_ms, indirect_k, gossip_fanout }
    }

    /// Membership table record; since-ns is when it entered SUSPECT or DEAD (0 while ALIVE).
    pub struct SwimMember {
        pub id: String,
        pub node_pid: Pid<SwimMsg>,
        pub status: SwimStatus,
        pub incarnation: SwimInc,
        pub since_ns: i64,
    }

    pub fn make_swimmember(id: String, node_pid: Pid<SwimMsg>, status: SwimStatus, incarnation: SwimInc, since_ns: i64) -> SwimMember {
        SwimMember { id, node_pid, status, incarnation, since_ns }
    }

    /// Compact membership rumor piggybacked on SWIM protocol messages.
    pub struct SwimRumor {
        pub id: String,
        pub node_pid: Pid<SwimMsg>,
        pub status: Symbol,
        pub incarnation: i64,
    }

    pub fn make_swimrumor(id: String, node_pid: Pid<SwimMsg>, status: Symbol, incarnation: i64) -> SwimRumor {
        SwimRumor { id, node_pid, status, incarnation }
    }

    /// Active failure-detector probe tracking for the current probe phase.
    pub struct SwimProbe {
        pub phase: SwimPhase,
        pub seq: i64,
        pub target_id: String,
        pub target_pid: Option<Pid<SwimMsg>>,
        pub deadline_ns: i64,
    }

    pub fn make_swimprobe(phase: SwimPhase, seq: i64, target_id: String, target_pid: Option<Pid<SwimMsg>>, deadline_ns: i64) -> SwimProbe {
        SwimProbe { phase, seq, target_id, target_pid, deadline_ns }
    }

    /// Outstanding ping-req relay accepted by this node as an indirect-probe helper.
    pub struct SwimRelay {
        pub seq: i64,
        pub target_id: String,
        pub target_pid: Pid<SwimMsg>,
        pub requester: Pid<SwimMsg>,
        pub deadline_ns: i64,
    }

    pub fn make_swimrelay(seq: i64, target_id: String, target_pid: Pid<SwimMsg>, requester: Pid<SwimMsg>, deadline_ns: i64) -> SwimRelay {
        SwimRelay { seq, target_id, target_pid, requester, deadline_ns }
    }

    /// Synchronous replies sent by a SWIM node actor back to API callers.
    #[derive(Debug, Clone, PartialEq)]
    pub enum SwimReply {
        SwimOk(Pid<SwimMsg>),
        SwimRejected(Pid<SwimMsg>, String),
        SwimMembersAns(Pid<SwimMsg>, Vec<SwimMember>),
        SwimAliveAns(Pid<SwimMsg>, Vec<String>),
        SwimStateAns(Pid<SwimMsg>, Option<crdt::Crdtval>),
        SwimStopped(Pid<SwimMsg>),
    }

    /// Typed protocol and control messages handled by a SWIM node actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum SwimMsg {
        SwimPing(i64, String, Pid<SwimMsg>, Vec<SwimRumor>, HashMap<String, String>),
        SwimAck(i64, String, Pid<SwimMsg>, Vec<SwimRumor>, HashMap<String, String>),
        SwimPingReq(i64, String, Pid<SwimMsg>, Pid<SwimMsg>, Vec<SwimRumor>),
        SwimIndirectPing(i64, Pid<SwimMsg>, Pid<SwimMsg>),
        SwimIndirectAck(i64, String, Pid<SwimMsg>, Pid<SwimMsg>),
        SwimGossip(Vec<SwimRumor>, HashMap<String, String>),
        SwimJoinReq(Pid<SwimMsg>, Pid<SwimReply>),
        SwimJoinHello(String, Pid<SwimMsg>, i64, Vec<SwimRumor>, HashMap<String, String>),
        SwimMembersReq(Pid<SwimReply>),
        SwimAliveReq(Pid<SwimReply>),
        SwimUpdateCrdt(String, crdt::Crdtval, Pid<SwimReply>),
        SwimGetCrdt(String, Pid<SwimReply>),
        SwimInjectSuspect(String, i64, Pid<SwimReply>),
        SwimCrash(Pid<SwimReply>),
        SwimStop(Pid<SwimReply>),
    }

    /// Typed handle to a running SWIM node actor.
    pub type SwimPid = Pid<SwimMsg>;

    /// Full immutable state threaded through the tail-recursive SWIM actor loop.
    pub struct SwimState {
        pub id: String,
        pub me: SwimPid,
        pub cfg: SwimConfig,
        pub incarnation: i64,
        pub members: HashMap<String, SwimMember>,
        pub crdts: HashMap<String, crdt::Crdtval>,
        pub probe: SwimProbe,
        pub next_seq: i64,
        pub next_probe_ns: i64,
        pub rng: i64,
        pub relays: Vec<SwimRelay>,
        pub next_tick_ns: i64,
        pub probe_cursor: String,
    }

    pub fn make_swimstate(id: String, me: SwimPid, cfg: SwimConfig, incarnation: i64, members: HashMap<String, SwimMember>, crdts: HashMap<String, crdt::Crdtval>, probe: SwimProbe, next_seq: i64, next_probe_ns: i64, rng: i64, relays: Vec<SwimRelay>, next_tick_ns: i64, probe_cursor: String) -> SwimState {
        SwimState { id, me, cfg, incarnation, members, crdts, probe, next_seq, next_probe_ns, rng, relays, next_tick_ns, probe_cursor }
    }

    /// Largest admissible incarnation (2^60 - 1); rumors outside [0, max] are ignored, never wrapped.
    pub fn swim_incarnation_max() -> i64 {
        1152921504606846975
    }

    /// Maximum DEAD tombstones retained in the membership table (oldest retired first).
    pub fn swim_dead_cap() -> i64 {
        256
    }

    /// Maximum outstanding ping-req relays a helper tracks; further requests are dropped.
    pub fn swim_relay_cap() -> i64 {
        64
    }

    /// DEAD records are retired once dead for 20x the configured suspicion timeout, clamped against 61-bit overflow.
    pub fn swim_dead_retention_ns(cfg: SwimConfig) -> i64 {
        let ms0 = swimconfig_suspect_timeout_ms(cfg);
        let ms = (if (ms0 <= 0) { 0 } else { (if (ms0 > 2882303761) { 2882303761 } else { ms0 }) });
        al_wrap((al_wrap((20 * ms)) * 1000000))
    }

    /// Return default SWIM protocol timings suitable for local and emulated clusters.
    pub fn swim_default_config() -> SwimConfig {
        make_swimconfig(40, 60, 80, 300, 3, 3)
    }

    /// Construct an idle SwimProbe sentinel.
    // local
    fn idle_probe() -> SwimProbe {
        make_swimprobe(sym("idle"), 0, "", None, 0)
    }

    /// Emit one SwimState construction, copying all fields not explicitly replaced by an update.
    // macro
    pub fn swim_copy_state(st: Val, updates: Val) -> Val {
        let field_value = (|self_, field, xs| {
            if xs.is_none() {
                tail(field)
            } else if al_eq(head(field), head(head(xs))) {
                head(tail(head(xs)))
            } else {
                self_(self_, field, tail(xs))
            }
        });
        let fields = (|self_, xs, acc| {
            if xs.is_none() {
                reverse(acc)
            } else {
                self_(self_, tail(xs), cons(field_value(field_value, head(xs), updates), acc))
            }
        });
        vec![sym("make-swimstate"), unquote_splicing(fields(fields, vec![vec![sym("id"), sym("swimstate-id"), st], vec![sym("me"), sym("swimstate-me"), st], vec![sym("cfg"), sym("swimstate-cfg"), st], vec![sym("incarnation"), sym("swimstate-incarnation"), st], vec![sym("members"), sym("swimstate-members"), st], vec![sym("crdts"), sym("swimstate-crdts"), st], vec![sym("probe"), sym("swimstate-probe"), st], vec![sym("next-seq"), sym("swimstate-next-seq"), st], vec![sym("next-probe-ns"), sym("swimstate-next-probe-ns"), st], vec![sym("rng"), sym("swimstate-rng"), st], vec![sym("relays"), sym("swimstate-relays"), st], vec![sym("next-tick-ns"), sym("swimstate-next-tick-ns"), st], vec![sym("probe-cursor"), sym("swimstate-probe-cursor"), st]], None))]
    }

    /// Replace the membership map without changing other state.
    // local
    fn with_members(st: SwimState, m: HashMap<String, SwimMember>) -> SwimState {
        swim_copy_state(st, members(m))
    }

    /// Commit the new incarnation and membership map together during self-refutation.
    // local
    fn with_inc_members(st: SwimState, inc: i64, m: HashMap<String, SwimMember>) -> SwimState {
        swim_copy_state(st, incarnation(inc), members(m))
    }

    /// Replace the local CRDT map after a gossip merge or update.
    // local
    fn with_crdts(st: SwimState, cm: HashMap<String, crdt::Crdtval>) -> SwimState {
        swim_copy_state(st, crdts(cm))
    }

    /// Replace the outstanding probe record.
    // local
    fn with_probe(st: SwimState, pr: SwimProbe) -> SwimState {
        swim_copy_state(st, probe(pr))
    }

    /// Advance the stored PRNG state.
    // local
    fn with_rng(st: SwimState, rng: i64) -> SwimState {
        swim_copy_state(st, rng(rng))
    }

    /// Replace the outstanding ping-req relays.
    // local
    fn with_relays(st: SwimState, rs: Vec<SwimRelay>) -> SwimState {
        swim_copy_state(st, relays(rs))
    }

    /// Record the probe, next sequence and deadline, and PRNG state for a new round.
    // local
    fn with_probe_round(st: SwimState, pr: SwimProbe, seq: i64, next_p: i64, rng: i64) -> SwimState {
        swim_copy_state(st, probe(pr), next_seq(seq), next_probe_ns(next_p), rng(rng))
    }

    /// Advance the round-robin probe cursor to the last probed member.
    // local
    fn with_cursor(st: SwimState, c: String) -> SwimState {
        swim_copy_state(st, probe_cursor(c))
    }

    /// Set the monotonic deadline for the next tick.
    // local
    fn with_next_tick(st: SwimState, t_ns: i64) -> SwimState {
        swim_copy_state(st, next_tick_ns(t_ns))
    }

    /// Advance a deterministic 31-bit linear congruential PRNG state (callers use only its high bits,
    /// since the low bits of a power-of-two LCG have tiny periods).
    // local
    fn next_rng(seed: i64) -> i64 {
        (al_wrap((al_wrap((seed * 1103515245)) + 12345)) & 2147483647)
    }

    /// Compute an initial non-zero PRNG seed from node id bytes.
    // local
    fn hash_str_loop(s: String, i: i64, n: i64, acc: i64) -> i64 {
        if (i >= n) {
            if (acc == 0) {
                1
            } else {
                acc
            }
        } else {
            hash_str_loop(s, al_wrap((i + 1)), n, (al_wrap((al_wrap((acc * 33)) + al_at(s, i))) & 2147483647))
        }
    }

    /// Narrow a wire rumor status into SwimStatus, or nil for an unknown status (such rumors are ignored).
    // local
    fn rumor_status(st: Symbol) -> Option<SwimStatus> {
        let __xar_case_k = st;
        if __xar_case_k == sym("alive") {
            sym("alive")
        } else if __xar_case_k == sym("suspect") {
            sym("suspect")
        } else if __xar_case_k == sym("dead") {
            sym("dead")
        } else {
            None
        }
    }

    /// Precedence rank of a member status (alive < suspect < dead) for equal-incarnation merges.
    // local
    fn status_rank(st: SwimStatus) -> i64 {
        let __xar_case_k = st;
        if __xar_case_k == sym("alive") {
            0
        } else if __xar_case_k == sym("suspect") {
            1
        } else if __xar_case_k == sym("dead") {
            2
        } else {
            unreachable!("non-exhaustive case")
        }
    }

    /// Convert non-negative milliseconds to nanoseconds, clamped against 61-bit fixnum overflow.
    // local
    fn ms_to_ns(ms: i64) -> i64 {
        if (ms <= 0) {
            0
        } else if (ms > 57646075230) {
            57646075230000000
        } else {
            al_wrap((ms * 1000000))
        }
    }

    /// Return the minimum of two fixnums.
    // local
    fn fx_min(a: i64, b: i64) -> i64 {
        if (a < b) {
            a
        } else {
            b
        }
    }

    /// Collect all SwimMember records from map m over keys ks.
    // local
    fn collect_members_loop(ks: Vec<String>, m: HashMap<String, SwimMember>, acc: Vec<SwimMember>) -> Vec<SwimMember> {
        if ks.is_none() {
            acc
        } else {
            collect_members_loop(tail(ks), m, cons(m.get(head(ks)), acc))
        }
    }

    /// Collect ids of all members currently in 'alive status.
    // local
    fn collect_alive_ids_loop(ks: Vec<String>, m: HashMap<String, SwimMember>, acc: Vec<String>) -> Vec<String> {
        if ks.is_none() {
            acc
        } else {
            let mb = m.get(head(ks));
            collect_alive_ids_loop(tail(ks), m, (if al_eq(swimmember_status(mb), sym("alive")) { cons(swimmember_id(mb), acc) } else { acc }))
        }
    }

    /// Build a rumor list snapshot from the current membership map.
    // local
    fn build_rumors_loop(ks: Vec<String>, m: HashMap<String, SwimMember>, acc: Vec<SwimRumor>) -> Vec<SwimRumor> {
        if ks.is_none() {
            acc
        } else {
            let mb = m.get(head(ks));
            build_rumors_loop(tail(ks), m, cons(
                make_swimrumor(
                    swimmember_id(mb),
                    swimmember_node_pid(mb),
                    swimmember_status(mb),
                    swimmember_incarnation(mb)
                ),
                acc
            ))
        }
    }

    /// Build full membership rumor snapshot for piggybacking.
    // local
    fn state_rumors(st: SwimState) -> Vec<SwimRumor> {
        let m = swimstate_members(st);
        build_rumors_loop(map_keys(m), m, None)
    }

    /// Encode all local CRDT states into a wire map (key -> encoded string).
    // local
    fn encode_crdts_loop(ks: Vec<String>, cm: HashMap<String, crdt::Crdtval>, acc: HashMap<String, String>) -> HashMap<String, String> {
        if ks.is_none() {
            acc
        } else {
            let k = head(ks);
            encode_crdts_loop(tail(ks), cm, map_put(acc, k, crdt::crdt_encode(cm.get(k))))
        }
    }

    /// Produce wire-encoded snapshot of all CRDT keys on this node.
    // local
    fn state_crdt_wire(st: SwimState) -> HashMap<String, String> {
        let cm = swimstate_crdts(st);
        encode_crdts_loop(map_keys(cm), cm, HashMap::new())
    }

    /// Merge incoming wire-encoded CRDT map into local CRDT map over keys ks (malformed values are dropped).
    // local
    fn merge_crdt_wire_loop(ks: Vec<String>, wire: HashMap<String, String>, cm: HashMap<String, crdt::Crdtval>) -> HashMap<String, crdt::Crdtval> {
        if ks.is_none() {
            cm
        } else {
            let k = head(ks);
            let dec = crdt::crdt_decode(wire.get(k));
            if dec.is_none() {
                merge_crdt_wire_loop(tail(ks), wire, cm)
            } else {
                let nv = (if cm.contains_key(k) { crdt::crdt_merge(cm.get(k), dec) } else { dec });
                merge_crdt_wire_loop(tail(ks), wire, map_put(cm, k, nv))
            }
        }
    }

    /// Merge an incoming CRDT wire map into SwimState.
    // local
    fn merge_crdt_wire(st: SwimState, wire: HashMap<String, String>) -> SwimState {
        let ks = map_keys(wire);
        if ks.is_none() {
            st
        } else {
            with_crdts(st, merge_crdt_wire_loop(ks, wire, swimstate_crdts(st)))
        }
    }

    /// Collect peer SwimMembers matching non-dead (or only alive) status, excluding skip1 and skip2.
    // local
    fn collect_peers_loop(ks: Vec<String>, m: HashMap<String, SwimMember>, skip1: String, skip2: String, only_alive: bool, acc: Vec<SwimMember>) -> Vec<SwimMember> {
        if ks.is_none() {
            acc
        } else {
            let k = head(ks);
            let mb = m.get(k);
            let st = swimmember_status(mb);
            let ok = if (!(k == skip1)) {
                if (!(k == skip2)) {
                    (if al_truthy(&(only_alive)) { al_eq(st, sym("alive")) } else { (!(al_eq(st, sym("dead")))) })
                } else {
                    None
                }
            } else {
                None
            };
            collect_peers_loop(tail(ks), m, skip1, skip2, only_alive, (if al_truthy(&(ok)) { cons(mb, acc) } else { acc }))
        }
    }

    /// Return the nth element of a non-empty SwimMember list (0-indexed).
    // local
    fn nth_member(xs: Vec<SwimMember>, idx: i64) -> SwimMember {
        if ((idx <= 0) || tail(xs).is_none()) {
            head(xs)
        } else {
            nth_member(tail(xs), al_wrap((idx - 1)))
        }
    }

    /// Remove the element at idx from a SwimMember list.
    // local
    fn remove_nth_member(xs: Vec<SwimMember>, idx: i64, acc: Vec<SwimMember>) -> Vec<SwimMember> {
        if xs.is_none() {
            acc
        } else if (idx == 0) {
            if acc.is_none() {
                tail(xs)
            } else {
                remove_nth_member(tail(xs), -1, acc)
            }
        } else {
            remove_nth_member(tail(xs), al_wrap((idx - 1)), cons(head(xs), acc))
        }
    }

    /// Select up to k pseudo-random distinct members from pool, returning (cons picked next-rng).
    // local
    fn pick_k_members(pool: Vec<SwimMember>, k: i64, rng: i64, acc: Vec<SwimMember>) -> (Vec<SwimMember>, i64) {
        let plen = pool.len();
        if ((k <= 0) || (plen == 0)) {
            cons(acc, rng)
        } else {
            let r1 = next_rng(rng);
            let idx = al_mod(al_wrap(al_div(r1, 65536)), plen);
            let chosen = nth_member(pool, idx);
            let rest = remove_nth_member(pool, idx, None);
            pick_k_members(rest, al_wrap((k - 1)), r1, cons(chosen, acc))
        }
    }

    /// Send a SwimMsg to each member in xs.
    // local
    // !caps: !actors
    fn send_to_members(xs: Vec<SwimMember>, msg: SwimMsg) -> bool {
        if xs.is_none() {
            true
        } else {
            send(swimmember_node_pid(head(xs)), msg);
            send_to_members(tail(xs), msg)
        }
    }

    /// Gossip rumors and CRDT wire map to up to fanout random non-dead peers, returning updated rng.
    // local
    // !caps: !actors
    fn gossip_to_peers(st: SwimState, rumors: Vec<SwimRumor>, wire: HashMap<String, String>, fanout: i64) -> i64 {
        let peers = collect_peers_loop(map_keys(swimstate_members(st)), swimstate_members(st), swimstate_id(st), "", None, None);
        let picked = pick_k_members(peers, fanout, swimstate_rng(st), None);
        send_to_members(head(picked), acr_swim::SwimMsg::SwimGossip(rumors, wire));
        tail(picked)
    }

    /// Refute a non-alive rumor about this node by bumping incarnation to rinc + 1 and gossiping ALIVE.
    // local
    // !caps: !actors
    fn refute_self(st: SwimState, rinc: i64) -> SwimState {
        let my_id = swimstate_id(st);
        let new_inc = al_wrap((rinc + 1));
        let self_mb = make_swimmember(my_id, swimstate_me(st), sym("alive"), new_inc, 0);
        let m2 = map_put(swimstate_members(st), my_id, self_mb);
        let st2 = with_inc_members(st, new_inc, m2);
        let refute_rumor = make_swimrumor(my_id, swimstate_me(st), sym("alive"), new_inc);
        let rng2 = gossip_to_peers(st2, vec![refute_rumor], state_crdt_wire(st2), al_wrap((1 + map_keys(m2).len())));
        with_rng(st2, rng2)
    }

    /// Merge one incoming SwimRumor into SwimState. Out-of-range incarnations and unknown statuses are
    /// ignored, DEAD rumors about unknown members are not resurrected, and every winning SUSPECT or DEAD
    /// record starts a fresh since-ns timer.
    // local
    // !caps: !actors
    fn apply_rumor(st: SwimState, r: SwimRumor, now: i64) -> SwimState {
        let rst = rumor_status(swimrumor_status(r));
        let rinc = swimrumor_incarnation(r);
        if (rst.is_none() || (rinc < 0) || (rinc > swim_incarnation_max())) {
            st
        } else {
            apply_known_rumor(st, r, rst, rinc, now)
        }
    }

    /// Merge a rumor whose status and incarnation were already validated by apply-rumor.
    // local
    // !caps: !actors
    fn apply_known_rumor(st: SwimState, r: SwimRumor, rst: SwimStatus, rinc: SwimInc, now: i64) -> SwimState {
        let my_id = swimstate_id(st);
        let rid = swimrumor_id(r);
        let rpid = swimrumor_node_pid(r);
        if (rid == my_id) {
            if ((!(al_eq(rst, sym("alive")))) &&
                (rinc >= swimstate_incarnation(st)) &&
                (rinc < swim_incarnation_max())) {
                refute_self(st, rinc)
            } else {
                st
            }
        } else {
            let members = swimstate_members(st);
            let since = (if al_eq(rst, sym("alive")) { 0 } else { now });
            if (!members.contains_key(rid)) {
                if al_eq(rst, sym("dead")) {
                    st
                } else {
                    with_members(st, map_put(members, rid, make_swimmember(rid, rpid, rst, rinc, since)))
                }
            } else {
                let cur = members.get(rid);
                let cur_inc = swimmember_incarnation(cur);
                let wins = (
                    (rinc > cur_inc) ||
                    ((rinc == cur_inc) && (status_rank(rst) > status_rank(swimmember_status(cur))))
                );
                if al_truthy(&(wins)) {
                    with_members(st, map_put(members, rid, make_swimmember(rid, rpid, rst, rinc, since)))
                } else {
                    st
                }
            }
        }
    }

    /// Apply a list of SwimRumors sequentially into SwimState.
    // local
    // !caps: !actors
    fn apply_rumors(st: SwimState, rs: Vec<SwimRumor>, now: i64) -> SwimState {
        if rs.is_none() {
            st
        } else {
            apply_rumors(apply_rumor(st, head(rs), now), tail(rs), now)
        }
    }

    /// Mark target-id as 'suspect (if currently 'alive) and gossip the suspicion; other states are unchanged.
    // local
    // !caps: !actors
    fn mark_suspect(st: SwimState, target_id: String, now: i64) -> SwimState {
        let members = swimstate_members(st);
        if (!members.contains_key(target_id)) {
            st
        } else {
            let cur = members.get(target_id);
            if (!(al_eq(swimmember_status(cur), sym("alive")))) {
                st
            } else {
                let inc = swimmember_incarnation(cur);
                let tpid = swimmember_node_pid(cur);
                let st2 = with_members(st, map_put(members, target_id, make_swimmember(target_id, tpid, sym("suspect"), inc, now)));
                let rumor = make_swimrumor(target_id, tpid, sym("suspect"), inc);
                let rng2 = gossip_to_peers(st2, vec![rumor], state_crdt_wire(st2), swimconfig_gossip_fanout(swimstate_cfg(st2)));
                with_rng(st2, rng2)
            }
        }
    }

    /// Promote any 'suspect members past suspect-timeout-ns to 'dead, collecting dead rumors.
    // local
    fn promote_suspects_loop(ks: Vec<String>, m: HashMap<String, SwimMember>, my_id: String, now: i64, sus_tmo_ns: i64, promoted: Vec<SwimRumor>) -> (HashMap<String, SwimMember>, Vec<SwimRumor>) {
        if ks.is_none() {
            cons(m, promoted)
        } else {
            let k = head(ks);
            let mb = m.get(k);
            if ((!(k == my_id)) &&
                al_eq(swimmember_status(mb), sym("suspect")) &&
                (al_wrap((now - swimmember_since_ns(mb))) >= sus_tmo_ns)) {
                let mb2 = make_swimmember(k, swimmember_node_pid(mb), sym("dead"), swimmember_incarnation(mb), now);
                let r = make_swimrumor(k, swimmember_node_pid(mb), sym("dead"), swimmember_incarnation(mb));
                promote_suspects_loop(tail(ks), map_put(m, k, mb2), my_id, now, sus_tmo_ns, cons(r, promoted))
            } else {
                promote_suspects_loop(tail(ks), m, my_id, now, sus_tmo_ns, promoted)
            }
        }
    }

    /// Run suspicion-timeout promotion and disseminate any newly promoted DEAD rumors.
    // local
    // !caps: !actors
    fn check_suspect_timeouts(st: SwimState, now: i64) -> SwimState {
        let sus_ns = ms_to_ns(swimconfig_suspect_timeout_ms(swimstate_cfg(st)));
        let m = swimstate_members(st);
        let res = promote_suspects_loop(map_keys(m), m, swimstate_id(st), now, sus_ns, None);
        let dead_rs = tail(res);
        if dead_rs.is_none() {
            st
        } else {
            let st2 = with_members(st, head(res));
            let rng2 = gossip_to_peers(st2, dead_rs, state_crdt_wire(st2), swimconfig_gossip_fanout(swimstate_cfg(st2)));
            with_rng(st2, rng2)
        }
    }

    /// Remove DEAD records (other than self) that have been dead for at least retention-ns.
    // local
    fn drop_expired_dead(ks: Vec<String>, m: HashMap<String, SwimMember>, my_id: String, now: i64, retention_ns: i64) -> HashMap<String, SwimMember> {
        if ks.is_none() {
            m
        } else {
            let k = head(ks);
            let mb = m.get(k);
            drop_expired_dead(tail(ks), if ((!(k == my_id)) &&
                    al_eq(swimmember_status(mb), sym("dead")) &&
                    (al_wrap((now - swimmember_since_ns(mb))) >= retention_ns)) {
                map_del(m, k)
            } else {
                m
            }, my_id, now, retention_ns)
        }
    }

    /// Find the DEAD record with the oldest since-ns over ks, returning (count . oldest-id).
    // local
    fn oldest_dead_loop(ks: Vec<String>, m: HashMap<String, SwimMember>, cnt: i64, best_id: String, best_ns: i64) -> (i64, String) {
        if ks.is_none() {
            cons(cnt, best_id)
        } else {
            let mb = m.get(head(ks));
            if al_eq(swimmember_status(mb), sym("dead")) {
                if ((cnt == 0) || (swimmember_since_ns(mb) < best_ns)) {
                    oldest_dead_loop(tail(ks), m, al_wrap((cnt + 1)), head(ks), swimmember_since_ns(mb))
                } else {
                    oldest_dead_loop(tail(ks), m, al_wrap((cnt + 1)), best_id, best_ns)
                }
            } else {
                oldest_dead_loop(tail(ks), m, cnt, best_id, best_ns)
            }
        }
    }

    /// Retire the oldest DEAD records until at most swim-dead-cap tombstones remain.
    // local
    fn cap_dead(m: HashMap<String, SwimMember>) -> HashMap<String, SwimMember> {
        let r = oldest_dead_loop(map_keys(m), m, 0, "", 0);
        if (head(r) <= swim_dead_cap()) {
            m
        } else {
            cap_dead(map_del(m, tail(r)))
        }
    }

    /// Retire expired DEAD records and enforce the tombstone cap so gossip snapshots stay bounded.
    // local
    fn retire_dead(st: SwimState, now: i64) -> SwimState {
        let m = swimstate_members(st);
        let m2 = cap_dead(drop_expired_dead(map_keys(m), m, swimstate_id(st), now, swim_dead_retention_ns(swimstate_cfg(st))));
        if (map_keys(m2).len() == map_keys(m).len()) {
            st
        } else {
            with_members(st, m2)
        }
    }

    /// Keep only relays whose deadline has not passed.
    // local
    fn live_relays(rs: Vec<SwimRelay>, now: i64, acc: Vec<SwimRelay>) -> Vec<SwimRelay> {
        if rs.is_none() {
            acc
        } else if (now < swimrelay_deadline_ns(head(rs))) {
            live_relays(tail(rs), now, cons(head(rs), acc))
        } else {
            live_relays(tail(rs), now, acc)
        }
    }

    /// Drop expired ping-req relays.
    // local
    fn expire_relays(st: SwimState, now: i64) -> SwimState {
        if swimstate_relays(st).is_none() {
            st
        } else {
            with_relays(st, live_relays(swimstate_relays(st), now, None))
        }
    }

    /// Saturating addition of a non-negative nanosecond delta onto monotonic timestamp a (clamped at 2^60 - 1).
    // local
    fn ns_add(a: i64, b: i64) -> i64 {
        let mx = swim_incarnation_max();
        if (b <= 0) {
            a
        } else if (a >= al_wrap((mx - b))) {
            mx
        } else {
            al_wrap((a + b))
        }
    }

    /// Overflow-safe non-negative nanosecond difference deadline - now saturated at 2^60 - 1 (0 when deadline <= now).
    // local
    fn ns_rem(deadline: i64, now: i64) -> i64 {
        if (deadline <= now) {
            0
        } else if ((deadline >= 0) && (now < 0)) {
            let mx = swim_incarnation_max();
            let neg_now = (if (now == -1152921504606846976) { swim_incarnation_max() } else { al_wrap((0 - now)) });
            if (deadline >= al_wrap((mx - neg_now))) {
                mx
            } else {
                al_wrap((deadline + neg_now))
            }
        } else {
            al_wrap((deadline - now))
        }
    }

    /// Escalate an expired direct probe to ping-req via up to indirect-k alive helpers, or suspect the
    /// target at once when no helper (or no target pid) is available.
    // local
    // !caps: !actors
    fn escalate_direct_probe(st: SwimState, pr: SwimProbe, now: i64) -> SwimState {
        let tid = swimprobe_target_id(pr);
        let tpid = swimprobe_target_pid(pr);
        let cfg = swimstate_cfg(st);
        let helpers = collect_peers_loop(map_keys(swimstate_members(st)), swimstate_members(st), swimstate_id(st), tid, true, None);
        let picked = pick_k_members(helpers, swimconfig_indirect_k(cfg), swimstate_rng(st), None);
        let chosen = head(picked);
        if (chosen.is_none() || tpid.is_none()) {
            with_probe(mark_suspect(st, tid, now), idle_probe())
        } else {
            send_to_members(chosen, acr_swim::SwimMsg::SwimPingReq(swimprobe_seq(pr), tid, tpid, swimstate_me(st), state_rumors(st)));
            with_rng(with_probe(st, make_swimprobe(
                sym("indirect"),
                swimprobe_seq(pr),
                tid,
                tpid,
                ns_add(now, ms_to_ns(swimconfig_indirect_timeout_ms(cfg)))
            )), tail(picked))
        }
    }

    /// Handle expired direct or indirect probe timers; an expired probe is always cleared, even when the
    /// target is already SUSPECT, DEAD, or retired, so failure detection can never stall.
    // local
    // !caps: !actors
    fn check_probe_timeout(st: SwimState, now: i64) -> SwimState {
        let pr = swimstate_probe(st);
        let pending = (now < swimprobe_deadline_ns(pr));
        let __xar_case_k = swimprobe_phase(pr);
        if __xar_case_k == sym("idle") {
            st
        } else if __xar_case_k == sym("direct") {
            if al_truthy(&(pending)) {
                st
            } else {
                escalate_direct_probe(st, pr, now)
            }
        } else if __xar_case_k == sym("indirect") {
            if al_truthy(&(pending)) {
                st
            } else {
                with_probe(mark_suspect(st, swimprobe_target_id(pr), now), idle_probe())
            }
        } else {
            unreachable!("non-exhaustive case")
        }
    }

    /// Compare two strings bytewise starting at index i; returns t iff a < b.
    // local
    fn str_lt_at(a: String, b: String, i: i64, la: i64, lb: i64) -> bool {
        if ((i == la) && (i == lb)) {
            None
        } else if (i == la) {
            true
        } else if (i == lb) {
            None
        } else if (al_at(a, i) < al_at(b, i)) {
            true
        } else if (al_at(a, i) > al_at(b, i)) {
            None
        } else {
            str_lt_at(a, b, al_wrap((i + 1)), la, lb)
        }
    }

    /// Strict lexicographic bytewise less-than on strings.
    // local
    fn str_lt(a: String, b: String) -> bool {
        str_lt_at(a, b, 0, a.len(), b.len())
    }

    /// Round-robin probe order: the smallest peer id strictly after cursor, wrapping to the smallest id,
    /// so every non-dead peer is probed within one full rotation (no PRNG can starve a member).
    // local
    fn rr_pick(ms: Vec<SwimMember>, cursor: String, succ: String, has_succ: bool, least: String) -> String {
        if ms.is_none() {
            if al_truthy(&(has_succ)) {
                succ
            } else {
                least
            }
        } else {
            let id = swimmember_id(head(ms));
            if (al_truthy(&(str_lt(cursor, id))) &&
                ((!al_truthy(&(has_succ))) || al_truthy(&(str_lt(id, succ))))) {
                rr_pick(tail(ms), cursor, id, true, (if al_truthy(&(str_lt(id, least))) { id } else { least }))
            } else {
                rr_pick(tail(ms), cursor, succ, has_succ, (if al_truthy(&(str_lt(id, least))) { id } else { least }))
            }
        }
    }

    /// Initiate a new periodic direct ping (round-robin over non-dead peers) and anti-entropy gossip round when due.
    // local
    // !caps: !actors
    fn maybe_start_probe(st: SwimState, now: i64) -> SwimState {
        let pr = swimstate_probe(st);
        let cfg = swimstate_cfg(st);
        if ((!(al_eq(swimprobe_phase(pr), sym("idle")))) || (now < swimstate_next_probe_ns(st))) {
            st
        } else {
            let next_p = ns_add(now, ms_to_ns(swimconfig_period_ms(cfg)));
            let members = swimstate_members(st);
            let peers = collect_peers_loop(map_keys(members), members, swimstate_id(st), "", None, None);
            if peers.is_none() {
                with_probe_round(st, pr, swimstate_next_seq(st), next_p, swimstate_rng(st))
            } else {
                let tid = rr_pick(peers, swimstate_probe_cursor(st), "", None, swimmember_id(head(peers)));
                let tpid = swimmember_node_pid(members.get(tid));
                let seq = swimstate_next_seq(st);
                let rumors = state_rumors(st);
                let wire = state_crdt_wire(st);
                let _ = send(tpid, acr_swim::SwimMsg::SwimPing(seq, swimstate_id(st), swimstate_me(st), rumors, wire));
                let st1 = with_probe_round(with_cursor(st, tid), make_swimprobe(sym("direct"), seq, tid, tpid, ns_add(now, ms_to_ns(swimconfig_ack_timeout_ms(cfg)))), (if (seq >= swim_incarnation_max()) { 1 } else { al_wrap((seq + 1)) }), next_p, swimstate_rng(st));
                let rng2 = gossip_to_peers(st1, rumors, wire, swimconfig_gossip_fanout(cfg));
                with_rng(st1, rng2)
            }
        }
    }

    /// Compute the delay in ms until the next SWIM timer event, clamped to [5, period-ms].
    // local
    fn next_wait_ms(st: SwimState, now: i64) -> i64 {
        let cfg = swimstate_cfg(st);
        let cap = swimconfig_period_ms(cfg);
        let d_probe = ns_rem(swimstate_next_probe_ns(st), now);
        let pr = swimstate_probe(st);
        let d_ns = if al_eq(swimprobe_phase(pr), sym("idle")) {
            d_probe
        } else {
            fx_min(d_probe, ns_rem(swimprobe_deadline_ns(pr), now))
        };
        let ms = al_wrap(al_div(d_ns, 1000000));
        if (ms <= 5) {
            5
        } else if (ms > cap) {
            cap
        } else {
            ms
        }
    }

    /// Run one protocol tick at monotonic time now: promote suspects, retire DEAD records, expire relays,
    /// check probe deadlines, start the next probe, and schedule the next tick deadline.
    // !caps: !actors
    pub fn swim_state_tick(st: SwimState, now: i64) -> SwimState {
        let st1 = check_suspect_timeouts(st, now);
        let st2 = retire_dead(st1, now);
        let st3 = expire_relays(st2, now);
        let st4 = check_probe_timeout(st3, now);
        let st5 = maybe_start_probe(st4, now);
        with_next_tick(st5, ns_add(now, ms_to_ns(next_wait_ms(st5, now))))
    }

    /// Remaining wait in whole ms (rounded up, never negative) until monotonic deadline-ns.
    // local
    fn wait_until_ms(deadline_ns: i64, now: i64) -> i64 {
        let d = ns_rem(deadline_ns, now);
        if (d <= 0) {
            0
        } else {
            let q = al_wrap(al_div(d, 1000000));
            if (al_mod(d, 1000000) == 0) {
                q
            } else {
                al_wrap((q + 1))
            }
        }
    }

    /// Handle a direct SwimPing: merge piggybacked state and reply with an ACK carrying our snapshot.
    // local
    // !caps: !actors
    fn on_ping(st: SwimState, seq: i64, from_id: String, from_pid: SwimPid, rumors: Vec<SwimRumor>, wire: HashMap<String, String>, now: i64) -> SwimState {
        let st1 = apply_rumors(st, rumors, now);
        let st2 = apply_rumor(st1, make_swimrumor(from_id, from_pid, sym("alive"), 0), now);
        let st3 = merge_crdt_wire(st2, wire);
        send(
            from_pid,
            acr_swim::SwimMsg::SwimAck(
                seq,
                swimstate_id(st3),
                swimstate_me(st3),
                state_rumors(st3),
                state_crdt_wire(st3)
            )
        );
        st3
    }

    /// Handle a SwimAck: the active probe is cleared only when seq, from-id and from-pid all match its target.
    // local
    // !caps: !actors
    fn on_ack(st: SwimState, seq: i64, from_id: String, from_pid: SwimPid, rumors: Vec<SwimRumor>, wire: HashMap<String, String>, now: i64) -> SwimState {
        let st1 = apply_rumors(st, rumors, now);
        let st2 = apply_rumor(st1, make_swimrumor(from_id, from_pid, sym("alive"), 0), now);
        let st3 = merge_crdt_wire(st2, wire);
        let pr = swimstate_probe(st3);
        if ((!(al_eq(swimprobe_phase(pr), sym("idle")))) &&
            (swimprobe_seq(pr) == seq) &&
            (swimprobe_target_id(pr) == from_id) &&
            (swimprobe_target_pid(pr) == from_pid)) {
            with_probe(st3, idle_probe())
        } else {
            st3
        }
    }

    /// Handle a SwimPingReq as a helper: record a bounded relay entry and ping the target on the requester's behalf.
    // local
    // !caps: !actors
    fn on_ping_req(st: SwimState, seq: i64, target_id: String, target_pid: SwimPid, requester: SwimPid, rumors: Vec<SwimRumor>, now: i64) -> SwimState {
        let st1 = apply_rumors(st, rumors, now);
        if (swimstate_relays(st1).len() >= swim_relay_cap()) {
            st1
        } else {
            let dl = ns_add(now, ms_to_ns(swimconfig_indirect_timeout_ms(swimstate_cfg(st1))));
            send(target_pid, acr_swim::SwimMsg::SwimIndirectPing(seq, swimstate_me(st1), requester));
            with_relays(st1, cons(make_swimrelay(seq, target_id, target_pid, requester, dl), swimstate_relays(st1)))
        }
    }

    /// Return t iff relay r matches an indirect ACK for (seq, target-id, target-pid, requester).
    // local
    fn relay_matches(r: SwimRelay, seq: i64, target_id: String, target_pid: SwimPid, requester: SwimPid) -> bool {
        (
            (swimrelay_seq(r) == seq) &&
            (
                (swimrelay_target_id(r) == target_id) &&
                ((swimrelay_target_pid(r) == target_pid) && (swimrelay_requester(r) == requester))
            )
        )
    }

    /// Reverse-append a relay list onto tail.
    // local
    fn rev_append_relays(xs: Vec<SwimRelay>, tail_2: Vec<SwimRelay>) -> Vec<SwimRelay> {
        if xs.is_none() {
            tail_2
        } else {
            rev_append_relays(tail(xs), cons(head(xs), tail_2))
        }
    }

    /// Remove the first relay matching an indirect ACK, returning (found . remaining-relays).
    // local
    fn take_relay(rs: Vec<SwimRelay>, seq: i64, target_id: String, target_pid: SwimPid, requester: SwimPid, acc: Vec<SwimRelay>) -> (bool, Vec<SwimRelay>) {
        if rs.is_none() {
            cons(None, acc)
        } else if al_truthy(&(relay_matches(head(rs), seq, target_id, target_pid, requester))) {
            cons(true, rev_append_relays(acc, tail(rs)))
        } else {
            take_relay(tail(rs), seq, target_id, target_pid, requester, cons(head(rs), acc))
        }
    }

    /// Handle a SwimIndirectAck: forward an ACK to the requester only for an outstanding accepted relay.
    // local
    // !caps: !actors
    fn on_indirect_ack(st: SwimState, seq: i64, target_id: String, target_pid: SwimPid, requester: SwimPid) -> SwimState {
        let r = take_relay(swimstate_relays(st), seq, target_id, target_pid, requester, None);
        if (!al_truthy(&(head(r)))) {
            st
        } else {
            let st1 = with_relays(st, tail(r));
            send(
                requester,
                acr_swim::SwimMsg::SwimAck(seq, target_id, target_pid, state_rumors(st1), state_crdt_wire(st1))
            );
            st1
        }
    }

    /// Handle a SwimJoinHello: admit the joiner, merge its state, and reply/gossip the full snapshot.
    // local
    // !caps: !actors
    fn on_join_hello(st: SwimState, from_id: String, from_pid: SwimPid, inc: i64, rumors: Vec<SwimRumor>, wire: HashMap<String, String>, now: i64) -> SwimState {
        let st1 = apply_rumors(st, rumors, now);
        let st2 = apply_rumor(st1, make_swimrumor(from_id, from_pid, sym("alive"), inc), now);
        let st3 = merge_crdt_wire(st2, wire);
        let all_rumors = state_rumors(st3);
        let all_wire = state_crdt_wire(st3);
        send(from_pid, acr_swim::SwimMsg::SwimGossip(all_rumors, all_wire));
        with_rng(st3, gossip_to_peers(st3, all_rumors, all_wire, swimconfig_gossip_fanout(swimstate_cfg(st3))))
    }

    /// Apply one peer protocol message to st at monotonic time now (control messages are ignored).
    // !caps: !actors
    pub fn swim_state_handle(st: SwimState, msg: SwimMsg, now: i64) -> SwimState {
        match msg {
            acr_swim::SwimMsg::SwimPing(seq, from_id, from_pid, rumors, wire) => {
                on_ping(st, seq, from_id, from_pid, rumors, wire, now)
            }
            acr_swim::SwimMsg::SwimAck(seq, from_id, from_pid, rumors, wire) => {
                on_ack(st, seq, from_id, from_pid, rumors, wire, now)
            }
            acr_swim::SwimMsg::SwimPingReq(seq, target_id, target_pid, requester, rumors) => {
                on_ping_req(st, seq, target_id, target_pid, requester, rumors, now)
            }
            acr_swim::SwimMsg::SwimIndirectPing(seq, from_pid, requester) => {
                send(
                    from_pid,
                    acr_swim::SwimMsg::SwimIndirectAck(seq, swimstate_id(st), swimstate_me(st), requester)
                );
                st
            }
            acr_swim::SwimMsg::SwimIndirectAck(seq, target_id, target_pid, requester) => {
                on_indirect_ack(st, seq, target_id, target_pid, requester)
            }
            acr_swim::SwimMsg::SwimGossip(rumors, wire) => {
                merge_crdt_wire(apply_rumors(st, rumors, now), wire)
            }
            acr_swim::SwimMsg::SwimJoinHello(from_id, from_pid, inc, rumors, wire) => {
                on_join_hello(st, from_id, from_pid, inc, rumors, wire, now)
            }
            _ => {
                st
            }
        }
    }

    /// Create a fresh single-member SwimState for node id with handle me at monotonic time now.
    pub fn swim_state_new(id: String, me: SwimPid, cfg: SwimConfig, now: i64) -> SwimState {
        let p = ns_add(now, ms_to_ns(swimconfig_period_ms(cfg)));
        make_swimstate(
            id,
            me,
            cfg,
            0,
            map_put(HashMap::new(), id, make_swimmember(id, me, sym("alive"), 0, 0)),
            HashMap::new(),
            idle_probe(),
            1,
            p,
            hash_str_loop(id, 0, id.len(), 5381),
            None,
            p,
            ""
        )
    }

    /// Snapshot of every membership record (ALIVE, SUSPECT, DEAD) held in st.
    pub fn swim_state_members(st: SwimState) -> Vec<SwimMember> {
        let m = swimstate_members(st);
        collect_members_loop(map_keys(m), m, None)
    }

    /// Membership record for id in st, or nil when unknown or retired.
    pub fn swim_state_member(st: SwimState, id: String) -> Option<SwimMember> {
        let m = swimstate_members(st);
        if m.contains_key(id) {
            m.get(id)
        } else {
            None
        }
    }

    /// Current self incarnation of st.
    pub fn swim_state_incarnation(st: SwimState) -> i64 {
        swimstate_incarnation(st)
    }

    /// Phase of the active probe in st ('idle, 'direct, or 'indirect).
    pub fn swim_state_probe_phase(st: SwimState) -> SwimPhase {
        swimprobe_phase(swimstate_probe(st))
    }

    /// Target id of the active probe in st ("" when idle).
    pub fn swim_state_probe_target(st: SwimState) -> String {
        swimprobe_target_id(swimstate_probe(st))
    }

    /// Sequence number of the active probe in st (0 when idle).
    pub fn swim_state_probe_seq(st: SwimState) -> i64 {
        swimprobe_seq(swimstate_probe(st))
    }

    /// Number of outstanding ping-req relays tracked by st.
    pub fn swim_state_relay_count(st: SwimState) -> i64 {
        swimstate_relays(st).len()
    }

    /// Monotonic deadline (ns) at which st's next protocol tick is due.
    pub fn swim_state_next_tick_ns(st: SwimState) -> i64 {
        swimstate_next_tick_ns(st)
    }

    /// Main SWIM actor event loop: overdue timers run before every receive (so traffic cannot starve them),
    /// the receive waits only until the next tick deadline, and every branch tail-calls swim-loop.
    // local
    // !caps: (!io !actors)
    fn swim_loop(st: SwimState) -> Symbol {
        let now = sys_time_ns();
        let st0 = (if (now >= swimstate_next_tick_ns(st)) { swim_state_tick(st, now) } else { st });
        let wait_ms = wait_until_ms(swimstate_next_tick_ns(st0), now);
        let __xar_msg = recv_timeout(wait_ms); // recv-match
        match __xar_msg {
            None => {
                swim_loop(st0)
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_swim::SwimMsg::SwimPing(seq, from_id, from_pid, rumors, wire) => {
                        swim_loop(on_ping(st0, seq, from_id, from_pid, rumors, wire, sys_time_ns()))
                    }
                    acr_swim::SwimMsg::SwimAck(seq, from_id, from_pid, rumors, wire) => {
                        swim_loop(on_ack(st0, seq, from_id, from_pid, rumors, wire, sys_time_ns()))
                    }
                    acr_swim::SwimMsg::SwimPingReq(seq, target_id, target_pid, requester, rumors) => {
                        swim_loop(on_ping_req(st0, seq, target_id, target_pid, requester, rumors, sys_time_ns()))
                    }
                    acr_swim::SwimMsg::SwimIndirectPing(seq, from_pid, requester) => {
                        send(
                            from_pid,
                            acr_swim::SwimMsg::SwimIndirectAck(seq, swimstate_id(st0), swimstate_me(st0), requester)
                        );
                        swim_loop(st0)
                    }
                    acr_swim::SwimMsg::SwimIndirectAck(seq, target_id, target_pid, requester) => {
                        swim_loop(on_indirect_ack(st0, seq, target_id, target_pid, requester))
                    }
                    acr_swim::SwimMsg::SwimGossip(rumors, wire) => {
                        swim_loop(merge_crdt_wire(apply_rumors(st0, rumors, sys_time_ns()), wire))
                    }
                    acr_swim::SwimMsg::SwimJoinReq(seed, reply_to) => {
                        send(
                            seed,
                            acr_swim::SwimMsg::SwimJoinHello(
                                swimstate_id(st0),
                                swimstate_me(st0),
                                swimstate_incarnation(st0),
                                state_rumors(st0),
                                state_crdt_wire(st0)
                            )
                        );
                        send(reply_to, acr_swim::SwimReply::SwimOk(swimstate_me(st0)));
                        swim_loop(st0)
                    }
                    acr_swim::SwimMsg::SwimJoinHello(from_id, from_pid, inc, rumors, wire) => {
                        swim_loop(on_join_hello(st0, from_id, from_pid, inc, rumors, wire, sys_time_ns()))
                    }
                    acr_swim::SwimMsg::SwimMembersReq(reply_to) => {
                        send(reply_to, acr_swim::SwimReply::SwimMembersAns(swimstate_me(st0), swim_state_members(st0)));
                        swim_loop(st0)
                    }
                    acr_swim::SwimMsg::SwimAliveReq(reply_to) => {
                        let m = swimstate_members(st0);
                        send(
                            reply_to,
                            acr_swim::SwimReply::SwimAliveAns(swimstate_me(st0), collect_alive_ids_loop(map_keys(m), m, None))
                        );
                        swim_loop(st0)
                    }
                    acr_swim::SwimMsg::SwimUpdateCrdt(key, val, reply_to) => {
                        let cm = swimstate_crdts(st0);
                        if (cm.contains_key(key) && (!(al_truthy(&(crdt::crdt_same_variant(cm.get(key), val)))))) {
                            send(
                                reply_to,
                                acr_swim::SwimReply::SwimRejected(swimstate_me(st0), "incompatible CRDT variant for key")
                            );
                            swim_loop(st0)
                        } else {
                            let nv = (if cm.contains_key(key) { crdt::crdt_merge(cm.get(key), val) } else { val });
                            let st1 = with_crdts(st0, map_put(cm, key, nv));
                            let rng2 = gossip_to_peers(st1, state_rumors(st1), state_crdt_wire(st1), swimconfig_gossip_fanout(swimstate_cfg(st1)));
                            send(reply_to, acr_swim::SwimReply::SwimOk(swimstate_me(st1)));
                            swim_loop(with_rng(st1, rng2))
                        }
                    }
                    acr_swim::SwimMsg::SwimGetCrdt(key, reply_to) => {
                        let cm = swimstate_crdts(st0);
                        let v = (if cm.contains_key(key) { cm.get(key) } else { None });
                        send(reply_to, acr_swim::SwimReply::SwimStateAns(swimstate_me(st0), v));
                        swim_loop(st0)
                    }
                    acr_swim::SwimMsg::SwimInjectSuspect(target_id, inc, reply_to) => {
                        let m = swimstate_members(st0);
                        if m.contains_key(target_id) {
                            let tpid = swimmember_node_pid(m.get(target_id));
                            let rumor = make_swimrumor(target_id, tpid, sym("suspect"), inc);
                            let st1 = apply_rumor(st0, rumor, sys_time_ns());
                            let all_peers = collect_peers_loop(map_keys(swimstate_members(st1)), swimstate_members(st1), swimstate_id(st1), "", None, None);
                            send_to_members(all_peers, acr_swim::SwimMsg::SwimGossip(vec![rumor], HashMap::new()));
                            send(reply_to, acr_swim::SwimReply::SwimOk(swimstate_me(st1)));
                            swim_loop(st1)
                        } else {
                            send(reply_to, acr_swim::SwimReply::SwimOk(swimstate_me(st0)));
                            swim_loop(st0)
                        }
                    }
                    acr_swim::SwimMsg::SwimCrash(reply_to) => {
                        send(reply_to, acr_swim::SwimReply::SwimOk(swimstate_me(st0)));
                        sym("crashed")
                    }
                    acr_swim::SwimMsg::SwimStop(reply_to) => {
                        send(reply_to, acr_swim::SwimReply::SwimStopped(swimstate_me(st0)));
                        sym("stopped")
                    }
                }
            }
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

    /// Wait up to rem-ms for any SwimReply from node, probing node liveness on short slices (zero leaked monitors).
    // local
    // !caps: !actors
    fn swim_await_reply(node: SwimPid, slice: i64, rem: i64) -> Option<SwimReply> {
        let w = (if (rem < slice) { rem } else { slice });
        let got = {
            let __xar_msg = recv_timeout(w); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_swim::SwimReply::SwimOk(from) if (from == node) => {
                            acr_swim::SwimReply::SwimOk(from)
                        }
                        acr_swim::SwimReply::SwimRejected(from, why) if (from == node) => {
                            acr_swim::SwimReply::SwimRejected(from, why)
                        }
                        acr_swim::SwimReply::SwimMembersAns(from, ms) if (from == node) => {
                            acr_swim::SwimReply::SwimMembersAns(from, ms)
                        }
                        acr_swim::SwimReply::SwimAliveAns(from, ids) if (from == node) => {
                            acr_swim::SwimReply::SwimAliveAns(from, ids)
                        }
                        acr_swim::SwimReply::SwimStateAns(from, v) if (from == node) => {
                            acr_swim::SwimReply::SwimStateAns(from, v)
                        }
                        acr_swim::SwimReply::SwimStopped(from) if (from == node) => {
                            acr_swim::SwimReply::SwimStopped(from)
                        }
                        _ => None
                    }
                }
            }
        };
        if (!got.is_none()) {
            got
        } else if (al_wrap((rem - w)) <= 0) {
            None
        } else if al_truthy(&(__acr_rt_pid_alive(node))) {
            swim_await_reply(node, (if (slice < 250) { al_wrap((slice * 2)) } else { 500 }), al_wrap((rem - w)))
        } else {
            let __xar_msg = recv_timeout(0); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_swim::SwimReply::SwimOk(from) if (from == node) => {
                            acr_swim::SwimReply::SwimOk(from)
                        }
                        acr_swim::SwimReply::SwimRejected(from, why) if (from == node) => {
                            acr_swim::SwimReply::SwimRejected(from, why)
                        }
                        acr_swim::SwimReply::SwimMembersAns(from, ms) if (from == node) => {
                            acr_swim::SwimReply::SwimMembersAns(from, ms)
                        }
                        acr_swim::SwimReply::SwimAliveAns(from, ids) if (from == node) => {
                            acr_swim::SwimReply::SwimAliveAns(from, ids)
                        }
                        acr_swim::SwimReply::SwimStateAns(from, v) if (from == node) => {
                            acr_swim::SwimReply::SwimStateAns(from, v)
                        }
                        acr_swim::SwimReply::SwimStopped(from) if (from == node) => {
                            acr_swim::SwimReply::SwimStopped(from)
                        }
                        _ => None
                    }
                }
            }
        }
    }

    /// Send one RPC to node if alive and await its SwimReply (fast-failing immediately on a dead node).
    // local
    // !caps: !actors
    fn swim_rpc(node: SwimPid, msg: SwimMsg) -> Option<SwimReply> {
        if (!al_truthy(&(__acr_rt_pid_alive(node)))) {
            None
        } else {
            send(node, msg);
            swim_await_reply(node, 25, 5000)
        }
    }

    /// Start a new SWIM node actor with custom SwimConfig timings.
    // !caps: (!io !actors)
    pub fn swim_start_opts(id: String, cfg: SwimConfig) -> SwimPid {
        spawn(
            (|| {
                swim_loop(swim_state_new(id, self_(), cfg, sys_time_ns()))
            }),
            None
        )
    }

    /// Start a new SWIM node actor using default protocol timings.
    // !caps: (!io !actors)
    pub fn swim_start(id: String) -> SwimPid {
        swim_start_opts(id, swim_default_config())
    }

    /// Ask node to send its hello to seed, returning t once node has sent it (not a seed acknowledgement).
    // !caps: !actors
    pub fn swim_join(node: SwimPid, seed: SwimPid) -> bool {
        let rep = swim_rpc(node, acr_swim::SwimMsg::SwimJoinReq(seed, self_()));
        if rep.is_none() {
            None
        } else {
            match rep {
                acr_swim::SwimReply::SwimOk(_) => {
                    true
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Query all known membership records (ALIVE, SUSPECT, DEAD) on node.
    // !caps: !actors
    pub fn swim_members(node: SwimPid) -> Vec<SwimMember> {
        let rep = swim_rpc(node, acr_swim::SwimMsg::SwimMembersReq(self_()));
        if rep.is_none() {
            None
        } else {
            match rep {
                acr_swim::SwimReply::SwimMembersAns(_, ms) => {
                    ms
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Query the ids of all members currently considered ALIVE by node.
    // !caps: !actors
    pub fn swim_alive_members(node: SwimPid) -> Vec<String> {
        let rep = swim_rpc(node, acr_swim::SwimMsg::SwimAliveReq(self_()));
        if rep.is_none() {
            None
        } else {
            match rep {
                acr_swim::SwimReply::SwimAliveAns(_, ids) => {
                    ids
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Merge a local CRDT update under key on node and disseminate it; nil when the key already holds a
    /// different CRDT variant (the update is rejected) or the node does not answer.
    // !caps: !actors
    pub fn swim_gossip_state(node: SwimPid, key: String, val: crdt::Crdtval) -> bool {
        let rep = swim_rpc(node, acr_swim::SwimMsg::SwimUpdateCrdt(key, val, self_()));
        if rep.is_none() {
            None
        } else {
            match rep {
                acr_swim::SwimReply::SwimOk(_) => {
                    true
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Retrieve the current merged CRDT value for key on node, or nil if absent.
    // !caps: !actors
    pub fn swim_get_state(node: SwimPid, key: String) -> Option<crdt::Crdtval> {
        let rep = swim_rpc(node, acr_swim::SwimMsg::SwimGetCrdt(key, self_()));
        if rep.is_none() {
            None
        } else {
            match rep {
                acr_swim::SwimReply::SwimStateAns(_, v) => {
                    v
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Inject a false SUSPECT rumor for target-id at incarnation via observer node to test refutation.
    // !caps: !actors
    pub fn swim_inject_suspect(node: SwimPid, target_id: String, incarnation: i64) -> bool {
        let rep = swim_rpc(node, acr_swim::SwimMsg::SwimInjectSuspect(target_id, incarnation, self_()));
        if rep.is_none() {
            None
        } else {
            match rep {
                acr_swim::SwimReply::SwimOk(_) => {
                    true
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Simulate an abrupt crash of node (exits immediately without leave notice) and await its DOWN notice.
    // !caps: !actors
    pub fn swim_crash_node(node: SwimPid) -> bool {
        if (!al_truthy(&(__acr_rt_pid_alive(node)))) {
            None
        } else {
            let me = self_();
            monitor(node);
            send(node, acr_swim::SwimMsg::SwimCrash(me));
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    if (matches!(__xar_m, acr_swim::SwimReply::SwimOk(..)) && (|from| (from == node))(__xar_m.from)) {
                        let from = __xar_m.from;
                        {
                            let __xar_msg_2 = recv_timeout(2000); // recv-match
                            match __xar_msg_2 {
                                None => {
                                    None;
                                }
                                Some(__xar_m_2) => {
                                    if ((is_pair(__xar_m_2) && (head(__xar_m_2) == sym("down")) && (is_pair(tail(__xar_m_2)) && (is_pair(tail(tail(__xar_m_2))) && tail(tail(tail(__xar_m_2))).is_none()))) &&
                                        (|p| (p == node))(head(tail(__xar_m_2)))) {
                                        let p = head(tail(__xar_m_2));
                                        true;
                                    }
                                }
                            }
                        }
                        true
                    } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (p == node))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        None
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Gracefully shut down a SWIM node actor, waiting for confirmation and its DOWN notice (zero stale mail).
    // !caps: !actors
    pub fn swim_stop(node: SwimPid) -> bool {
        if (!al_truthy(&(__acr_rt_pid_alive(node)))) {
            None
        } else {
            let me = self_();
            monitor(node);
            send(node, acr_swim::SwimMsg::SwimStop(me));
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    if (matches!(__xar_m, acr_swim::SwimReply::SwimStopped(..)) &&
                        (|from| (from == node))(__xar_m.from)) {
                        let from = __xar_m.from;
                        {
                            let __xar_msg_2 = recv_timeout(2000); // recv-match
                            match __xar_msg_2 {
                                None => {
                                    None;
                                }
                                Some(__xar_m_2) => {
                                    if ((is_pair(__xar_m_2) && (head(__xar_m_2) == sym("down")) && (is_pair(tail(__xar_m_2)) && (is_pair(tail(tail(__xar_m_2))) && tail(tail(tail(__xar_m_2))).is_none()))) &&
                                        (|p| (p == node))(head(tail(__xar_m_2)))) {
                                        let p = head(tail(__xar_m_2));
                                        true;
                                    }
                                }
                            }
                        }
                        true
                    } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (p == node))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        None
                    } else {
                        None
                    }
                }
            }
        }
    }

}

