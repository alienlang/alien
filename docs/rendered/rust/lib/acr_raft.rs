// [Alien pure view (rust) | 115 fns, 14 structs | 56 effectful]
// effects: spawn=3
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_raft {
    // export: raftcommand, raftlogentry, raftnodestate, raftcluster, raftrole, make-raftlogentry, make-raftnodestate, raftlogentry-term, raftlogentry-index, raftlogentry-cmd, raftnodestate-id, raftnodestate-term, raftnodestate-role, raftnodestate-voted-for, raftnodestate-log, raftnodestate-last-index, raftnodestate-last-term, raftnodestate-commit-index, raftnodestate-last-applied, raftnodestate-snapshot-index, raftnodestate-snapshot-term, raftnodestate-snapshot-kv, raftnodestate-kv, raftnodestate-next-index, raftnodestate-match-index, raftnodestate-alive, raft-role-of, raft-majority, raft-log-up-to-date, raft-term-at, raft-log-length, raft-log-entries, raft-make-node, raft-request-vote, raft-handle-vote-reply, raft-become-leader, raft-client-append, raft-append-entries, raft-handle-append-reply, raft-advance-commit, raft-install-snapshot, raft-handle-snapshot-reply, raft-compact-log, raft-apply-committed, raft-read-ready, raft-cluster-start, raft-kv-put, raft-kv-get, raft-kv-del, raft-kv-cas, raft-kv-put-on, raft-kv-get-on, raft-kv-del-on, raft-kv-cas-on, raft-partition, raft-heal, raft-kill-node, raft-restart-node, raft-set-chaos, raft-chaos-stats, raft-leader, raft-await-leader, raft-node-state, raft-snapshot, raft-cluster-stop

    /// Raft server role (section 5.1); a closed union so role dispatch is exhaustive and typo-proof.
    pub type RaftRole = Symbol /* 'follower | 'candidate | 'leader */;

    /// Fixed-shape command tuple storing tag, key, expected/current value, and replacement value.
    pub type RaftCommand = (Symbol, String, String, String);

    /// A Raft log record carrying its originating term, absolute index, and state-machine command.
    pub struct RaftLogEntry {
        pub term: i64,
        pub index: i64,
        pub cmd: RaftCommand,
    }

    pub fn make_raftlogentry(term: i64, index: i64, cmd: RaftCommand) -> RaftLogEntry {
        RaftLogEntry { term, index, cmd }
    }

    /// Complete persistent and volatile state for one Raft replica. The log is an absolute-index
    /// map holding entries in (snapshot-index, last-index], with the tail term cached for O(1) access.
    pub struct RaftNodeState {
        pub id: i64,
        pub term: i64,
        pub role: RaftRole,
        pub voted_for: Option<i64>,
        pub log: HashMap<i64, RaftLogEntry>,
        pub last_index: i64,
        pub last_term: i64,
        pub commit_index: i64,
        pub last_applied: i64,
        pub snapshot_index: i64,
        pub snapshot_term: i64,
        pub snapshot_kv: HashMap<String, String>,
        pub kv: HashMap<String, String>,
        pub next_index: HashMap<i64, i64>,
        pub match_index: HashMap<i64, i64>,
        pub alive: bool,
    }

    pub fn make_raftnodestate(id: i64, term: i64, role: RaftRole, voted_for: Option<i64>, log: HashMap<i64, RaftLogEntry>, last_index: i64, last_term: i64, commit_index: i64, last_applied: i64, snapshot_index: i64, snapshot_term: i64, snapshot_kv: HashMap<String, String>, kv: HashMap<String, String>, next_index: HashMap<i64, i64>, match_index: HashMap<i64, i64>, alive: bool) -> RaftNodeState {
        RaftNodeState { id, term, role, voted_for, log, last_index, last_term, commit_index, last_applied, snapshot_index, snapshot_term, snapshot_kv, kv, next_index, match_index, alive }
    }

    /// Typed result payload returned to a client for one correlated request reference.
    #[derive(Debug, Clone, PartialEq)]
    pub enum RaftResult {
        ResBool(bool),
        ResVal(Option<String>),
        ResNotLeader(i64),
        ResLeader(i64),
        ResState(Option<RaftNodeState>),
        ResStats(i64, i64, i64, i64),
    }

    /// Reply messages delivered to client actors; every RaftReply carries its request reference.
    #[derive(Debug, Clone, PartialEq)]
    pub enum RaftReplyMsg {
        RaftRefReply(i64),
        RaftReply(i64, RaftResult),
    }

    /// Raft peer-to-peer RPCs and replies; rounds let a leader confirm ReadIndex heartbeat quorums.
    #[derive(Debug, Clone, PartialEq)]
    pub enum RaftRpc {
        RpcVoteReq(i64, i64, i64),
        RpcVoteResp(i64, bool),
        RpcAppendReq(i64, i64, i64, Vec<RaftLogEntry>, i64, i64),
        RpcAppendResp(i64, bool, i64, i64),
        RpcSnapReq(i64, i64, i64, HashMap<String, String>, i64),
        RpcSnapResp(i64, bool, i64, i64),
    }

    /// Client commands accepted by a leader replica.
    #[derive(Debug, Clone, PartialEq)]
    pub enum RaftClientReq {
        ClientWrite(RaftCommand),
        ClientRead(String),
    }

    /// Messages accepted by each autonomous replica actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum RaftNodeMsg {
        NodeRpc(i64, RaftRpc),
        NodeClient(Pid<RaftReplyMsg>, i64, RaftClientReq),
        NodeInspect(Pid<RaftReplyMsg>, i64),
        NodeCompact(Pid<RaftReplyMsg>, i64),
        NodeTick,
        NodeCrash,
        NodeRestart,
        NodeStop,
    }

    /// Messages accepted by a replica's private heartbeat ticker actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum RaftTickMsg {
        TickStop,
    }

    /// Messages accepted by the transport router (peer RPC forwarding, discovery, and test controls).
    #[derive(Debug, Clone, PartialEq)]
    pub enum RaftRouterMsg {
        RouterAttach(HashMap<i64, Pid<RaftNodeMsg>>),
        RouterRpc(i64, i64, RaftRpc),
        RouterRole(i64, i64, RaftRole),
        RouterNewRef(Pid<RaftReplyMsg>),
        RouterClient(Pid<RaftReplyMsg>, i64, i64, RaftClientReq),
        RouterInspect(Pid<RaftReplyMsg>, i64, i64),
        RouterLeader(Pid<RaftReplyMsg>, i64),
        RouterPartition(Pid<RaftReplyMsg>, i64, Vec<i64>, Vec<i64>),
        RouterHeal(Pid<RaftReplyMsg>, i64),
        RouterAlive(Pid<RaftReplyMsg>, i64, i64, bool),
        RouterSnapshot(Pid<RaftReplyMsg>, i64),
        RouterChaos(Pid<RaftReplyMsg>, i64, i64, i64, i64),
        RouterStats(Pid<RaftReplyMsg>, i64),
        RouterStop(Pid<RaftReplyMsg>, i64),
    }

    /// Opaque handle to a running Raft transport router and its replica actors.
    pub struct RaftCluster {
        pub size: i64,
        pub router: Pid<RaftRouterMsg>,
    }

    pub fn make_raftcluster(size: i64, router: Pid<RaftRouterMsg>) -> RaftCluster {
        RaftCluster { size, router }
    }

    /// A leader-side client write waiting for its log index to commit in the recorded term.
    pub struct RaftPendWrite {
        pub term: i64,
        pub reply_to: Pid<RaftReplyMsg>,
        pub ref_: i64,
    }

    pub fn make_raftpendwrite(term: i64, reply_to: Pid<RaftReplyMsg>, ref_: i64) -> RaftPendWrite {
        RaftPendWrite { term, reply_to, ref_ }
    }

    /// A leader-side ReadIndex read waiting for a heartbeat quorum acknowledging round or later.
    pub struct RaftPendRead {
        pub round: i64,
        pub reply_to: Pid<RaftReplyMsg>,
        pub ref_: i64,
        pub key: String,
    }

    pub fn make_raftpendread(round: i64, reply_to: Pid<RaftReplyMsg>, ref_: i64, key: String) -> RaftPendRead {
        RaftPendRead { round, reply_to, ref_, key }
    }

    /// Actor-private runtime of one replica: Raft state plus votes, rounds, and pending client calls.
    pub struct RaftNodeRt {
        pub st: RaftNodeState,
        pub n: i64,
        pub router: Pid<RaftRouterMsg>,
        pub votes: HashMap<i64, bool>,
        pub leader_hint: i64,
        pub round: i64,
        pub acked: HashMap<i64, i64>,
        pub pend_w: HashMap<i64, RaftPendWrite>,
        pub pend_r: Vec<RaftPendRead>,
        pub down: bool,
        pub idle: i64,
        pub ticker: Option<Pid<RaftTickMsg>>,
    }

    pub fn make_raftnodert(st: RaftNodeState, n: i64, router: Pid<RaftRouterMsg>, votes: HashMap<i64, bool>, leader_hint: i64, round: i64, acked: HashMap<i64, i64>, pend_w: HashMap<i64, RaftPendWrite>, pend_r: Vec<RaftPendRead>, down: bool, idle: i64, ticker: Option<Pid<RaftTickMsg>>) -> RaftNodeRt {
        RaftNodeRt { st, n, router, votes, leader_hint, round, acked, pend_w, pend_r, down, idle, ticker }
    }

    /// Transport router state: replica pids, partition labels, liveness, discovery table, cached leader, and chaos.
    pub struct RaftRouterSt {
        pub n: i64,
        pub nodes: HashMap<i64, Pid<RaftNodeMsg>>,
        pub groups: HashMap<i64, i64>,
        pub alive: HashMap<i64, bool>,
        pub terms: HashMap<i64, i64>,
        pub roles: HashMap<i64, RaftRole>,
        pub cached_leader: i64,
        pub next_ref: i64,
        pub drop_every: i64,
        pub dup_every: i64,
        pub reorder_every: i64,
        pub counter: i64,
        pub held_from: i64,
        pub held_to: i64,
        pub held: Option<RaftRpc>,
        pub stat_fwd: i64,
        pub stat_drop: i64,
        pub stat_dup: i64,
        pub stat_reord: i64,
    }

    pub fn make_raftrouterst(n: i64, nodes: HashMap<i64, Pid<RaftNodeMsg>>, groups: HashMap<i64, i64>, alive: HashMap<i64, bool>, terms: HashMap<i64, i64>, roles: HashMap<i64, RaftRole>, cached_leader: i64, next_ref: i64, drop_every: i64, dup_every: i64, reorder_every: i64, counter: i64, held_from: i64, held_to: i64, held: Option<RaftRpc>, stat_fwd: i64, stat_drop: i64, stat_dup: i64, stat_reord: i64) -> RaftRouterSt {
        RaftRouterSt { n, nodes, groups, alive, terms, roles, cached_leader, next_ref, drop_every, dup_every, reorder_every, counter, held_from, held_to, held, stat_fwd, stat_drop, stat_dup, stat_reord }
    }

    /// Thread a struct through a sequence of (setter-fn value) updates in left-to-right order.
    // macro
    pub fn set_st(st: Val, updates: Val) -> Val {
        let go = (|self_, acc, us| {
            if us.is_none() {
                acc
            } else {
                self_(self_, vec![head(head(us)), acc, head(tail(head(us)))], tail(us))
            }
        });
        go(go, st, updates)
    }

    /// Emit a correlated router control RPC allocating ref via new-ref and awaiting reply up to 2000 ms.
    // macro
    pub fn rcall(cluster: Val, msg_ctor: Val, args: Val) -> Val {
        vec![
            sym("let"),
            vec![vec![sym("__ref"), vec![sym("new-ref"), cluster]]],
            vec![
                sym("router-call"),
                cluster,
                sym("__ref"),
                cons(msg_ctor, cons(vec![sym("self")], cons(sym("__ref"), args))),
                2000
            ]
        ]
    }

    /// Emit a correlated router RPC and extract one RaftResult variant, returning default on nil or mismatch.
    // macro
    pub fn rcall_as(cluster: Val, msg_ctor: Val, args: Val, default: Val, pat: Val, expr: Val) -> Val {
        vec![
            sym("let"),
            vec![vec![sym("__res"), cons(sym("rcall"), cons(cluster, cons(msg_ctor, args)))]],
            vec![
                sym("if"),
                vec![sym("null"), sym("__res")],
                default,
                vec![sym("match"), sym("__res"), vec![pat, expr], vec![sym("_"), default]]
            ]
        ]
    }

    /// Logical clock period in milliseconds: one heartbeat per tick on leaders.
    // local
    fn tick_ms() -> i64 {
        25
    }

    /// Maximum number of entries shipped in one AppendEntries RPC.
    // local
    fn max_batch() -> i64 {
        128
    }

    /// Applied entries retained past the snapshot before automatic compaction triggers.
    // local
    fn compact_threshold() -> i64 {
        256
    }

    /// Staggered election timeout in ticks without leader contact (6..6+2(n-1)), varying per term
    /// so replicas rarely split votes.
    // local
    fn election_ticks(st: RaftNodeState, n: i64) -> i64 {
        let slots = (if (n > 0) { n } else { 1 });
        al_wrap((6 + al_wrap((2 * al_mod(al_wrap((raftnodestate_id(st) + al_wrap((3 * raftnodestate_term(st))))), slots)))))
    }

    /// Return true when votes form a strict majority of total replicas.
    pub fn raft_majority(votes: i64, total: i64) -> bool {
        ((total > 0) && (al_wrap((votes * 2)) > total))
    }

    /// Compare candidate and voter log tails using Raft's term-first ordering.
    pub fn raft_log_up_to_date(candidate_term: i64, candidate_index: i64, voter_term: i64, voter_index: i64) -> bool {
        (
            (candidate_term > voter_term) ||
            ((candidate_term == voter_term) && (candidate_index >= voter_index))
        )
    }

    /// Return the term at an absolute index honoring the snapshot boundary, or -1 when absent.
    pub fn raft_term_at(st: RaftNodeState, index: i64) -> i64 {
        let snap = raftnodestate_snapshot_index(st);
        if (index < snap) {
            -1
        } else if (index == snap) {
            raftnodestate_snapshot_term(st)
        } else if (index > raftnodestate_last_index(st)) {
            -1
        } else if (index == raftnodestate_last_index(st)) {
            raftnodestate_last_term(st)
        } else {
            let m = raftnodestate_log(st);
            if m.contains_key(index) {
                raftlogentry_term(m.get(index))
            } else {
                -1
            }
        }
    }

    /// Count entries retained after the snapshot boundary.
    pub fn raft_log_length(st: RaftNodeState) -> i64 {
        al_wrap((raftnodestate_last_index(st) - raftnodestate_snapshot_index(st)))
    }

    /// Collect retained entries with indices in [from, to] into a chronological list.
    // local
    fn log_range(m: HashMap<i64, RaftLogEntry>, from: i64, to: i64, acc: Vec<RaftLogEntry>) -> Vec<RaftLogEntry> {
        if (to < from) {
            acc
        } else {
            log_range(m, from, al_wrap((to - 1)), (if m.contains_key(to) { cons(m.get(to), acc) } else { acc }))
        }
    }

    /// Return every retained entry of a replica as a chronological list (tests and inspection).
    pub fn raft_log_entries(st: RaftNodeState) -> Vec<RaftLogEntry> {
        log_range(raftnodestate_log(st), al_wrap((raftnodestate_snapshot_index(st) + 1)), raftnodestate_last_index(st), None)
    }

    /// Copy retained entries in [from, to] into a fresh indexed map (faster than dropping a large prefix).
    // local
    fn log_copy_range(src: HashMap<i64, RaftLogEntry>, from: i64, to: i64, acc: HashMap<i64, RaftLogEntry>) -> HashMap<i64, RaftLogEntry> {
        if (from > to) {
            acc
        } else {
            log_copy_range(src, al_wrap((from + 1)), to, (if src.contains_key(from) { map_put(acc, from, src.get(from)) } else { acc }))
        }
    }

    /// Remove every entry with index in [from, to] from the indexed log.
    // local
    fn log_drop_range(m: HashMap<i64, RaftLogEntry>, from: i64, to: i64) -> HashMap<i64, RaftLogEntry> {
        if (from > to) {
            m
        } else {
            log_drop_range((if m.contains_key(from) { map_del(m, from) } else { m }), al_wrap((from + 1)), to)
        }
    }

    /// Append one entry at last-index + 1 in O(log n), updating the cached tail index and term.
    // local
    fn st_append(st: RaftNodeState, e: RaftLogEntry) -> RaftNodeState {
        set_st(st, raftnodestate_with_log(map_put(raftnodestate_log(st), raftlogentry_index(e), e)), raftnodestate_with_last_index(raftlogentry_index(e)), raftnodestate_with_last_term(raftlogentry_term(e)))
    }

    /// Drop every entry after keep-index (conflict truncation), recomputing the cached tail.
    // local
    fn st_truncate_after(st: RaftNodeState, keep_index: i64) -> RaftNodeState {
        let keep_term = raft_term_at(st, keep_index);
        set_st(st, raftnodestate_with_log(log_drop_range(raftnodestate_log(st), al_wrap((keep_index + 1)), raftnodestate_last_index(st))), raftnodestate_with_last_index(keep_index), raftnodestate_with_last_term(keep_term))
    }

    /// Insert chronological entries into an indexed log map.
    // local
    fn log_index_list(entries: Vec<RaftLogEntry>, acc: HashMap<i64, RaftLogEntry>) -> HashMap<i64, RaftLogEntry> {
        if entries.is_none() {
            acc
        } else {
            log_index_list(tail(entries), map_put(acc, raftlogentry_index(head(entries)), head(entries)))
        }
    }

    /// Return the last entry of a chronological list, or nil when empty.
    // local
    fn list_last_entry(entries: Vec<RaftLogEntry>) -> Option<RaftLogEntry> {
        if entries.is_none() {
            None
        } else if tail(entries).is_none() {
            head(entries)
        } else {
            list_last_entry(tail(entries))
        }
    }

    /// Narrow a caller-supplied role symbol into RaftRole (e.g. before make-raftnodestate), aborting on an
    /// unknown role.
    pub fn raft_role_of(role: Symbol) -> RaftRole {
        let __xar_case_k = role;
        if __xar_case_k == sym("follower") {
            sym("follower")
        } else if __xar_case_k == sym("candidate") {
            sym("candidate")
        } else if __xar_case_k == sym("leader") {
            sym("leader")
        } else {
            panic!("{}", concat("raft: unknown role: ", role.to_string()));
        }
    }

    /// Build a replica from a chronological entry list (unit tests); kv is rebuilt by applying commits.
    /// role stays a plain sym for existing callers and is narrowed (unknown roles abort) here.
    pub fn raft_make_node(id: i64, term: i64, role0: Symbol, voted_for: Option<i64>, entries: Vec<RaftLogEntry>, commit_index: i64, snap_idx: i64, snap_term: i64) -> RaftNodeState {
        let role = raft_role_of(role0);
        let last = list_last_entry(entries);
        let last_index = (if last.is_none() { snap_idx } else { raftlogentry_index(last) });
        let last_term = (if last.is_none() { snap_term } else { raftlogentry_term(last) });
        make_raftnodestate(
            id,
            term,
            role,
            voted_for,
            log_index_list(entries, Map::new()),
            last_index,
            last_term,
            commit_index,
            snap_idx,
            snap_idx,
            snap_term,
            Map::new(),
            Map::new(),
            Map::new(),
            Map::new(),
            true
        )
    }

    /// Update term, step down to follower, and clear voted-for when rpc-term exceeds current term.
    // local
    fn step_down_if_higher(st: RaftNodeState, rpc_term: i64) -> RaftNodeState {
        if (rpc_term > raftnodestate_term(st)) {
            set_st(st, raftnodestate_with_term(rpc_term), raftnodestate_with_role(sym("follower")), raftnodestate_with_voted_for(None))
        } else {
            st
        }
    }

    /// Transition a replica to follower in its current term without clearing voted-for.
    // local
    fn become_follower(st: RaftNodeState) -> RaftNodeState {
        if al_eq(raftnodestate_role(st), sym("follower")) {
            st
        } else {
            raftnodestate_with_role(st, sym("follower"))
        }
    }

    /// Apply one replicated key/value command atomically, returning updated map and CAS status.
    // local
    fn apply_command_res(kv: HashMap<String, String>, cmd: RaftCommand) -> (HashMap<String, String>, bool) {
        let tag = al_at(cmd, 0);
        let key = al_at(cmd, 1);
        if al_eq(tag, sym("put")) {
            cons(map_put(kv, key, al_at(cmd, 2)), true)
        } else if al_eq(tag, sym("del")) {
            cons((if kv.contains_key(key) { map_del(kv, key) } else { kv }), true)
        } else if al_eq(tag, sym("cas")) {
            if (kv.contains_key(key) && (kv.get(key) == al_at(cmd, 2))) {
                cons(map_put(kv, key, al_at(cmd, 3)), true)
            } else {
                cons(kv, None)
            }
        } else {
            cons(kv, true)
        }
    }

    /// Apply entries in (last-applied, commit-index] one at a time, collecting (index . result) pairs.
    // local
    fn apply_collect(st: RaftNodeState, results: Vec<(i64, bool)>) -> (RaftNodeState, Vec<(i64, bool)>) {
        let idx = al_wrap((raftnodestate_last_applied(st) + 1));
        let m = raftnodestate_log(st);
        if ((idx > raftnodestate_commit_index(st)) || (!m.contains_key(idx))) {
            cons(st, results)
        } else {
            let res = apply_command_res(raftnodestate_kv(st), raftlogentry_cmd(m.get(idx)));
            apply_collect(raftnodestate_with_last_applied(raftnodestate_with_kv(st, head(res)), idx), cons(cons(idx, tail(res)), results))
        }
    }

    /// Advance last-applied up to commit-index, applying newly committed entries to kv.
    pub fn raft_apply_committed(st: RaftNodeState) -> RaftNodeState {
        head(apply_collect(st, None))
    }

    /// Evaluate RequestVote without effects, enforcing term, single-vote, and log freshness rules.
    pub fn raft_request_vote(st: RaftNodeState, candidate: i64, term: i64, last_term: i64, last_index: i64) -> (RaftNodeState, bool) {
        if (term < raftnodestate_term(st)) {
            cons(st, None)
        } else {
            let st1 = step_down_if_higher(st, term);
            let vf = raftnodestate_voted_for(st1);
            let vote_ok = (vf.is_none() || (vf == candidate));
            let log_ok = raft_log_up_to_date(last_term, last_index, raftnodestate_last_term(st1), raftnodestate_last_index(st1));
            let grant = (if al_truthy(&(vote_ok)) { log_ok } else { None });
            if al_truthy(&(grant)) {
                let voted = raftnodestate_with_voted_for(st1, candidate);
                cons((if (candidate == raftnodestate_id(st1)) { voted } else { become_follower(voted) }), true)
            } else {
                cons(st1, None)
            }
        }
    }

    /// Process RequestVoteReply: step down on higher term, else report whether the vote counts now.
    pub fn raft_handle_vote_reply(st: RaftNodeState, reply_term: i64, granted: bool) -> (RaftNodeState, bool) {
        if (reply_term > raftnodestate_term(st)) {
            cons(step_down_if_higher(st, reply_term), None)
        } else {
            cons(
                st,
                if al_truthy(&(granted)) {
                    (al_eq(raftnodestate_role(st), sym("candidate")) && (reply_term == raftnodestate_term(st)))
                } else {
                    None
                }
            )
        }
    }

    /// Initialize leader next-index and match-index maps for all peers.
    // local
    fn init_leader_maps(id: i64, n: i64, next_val: i64, ni: HashMap<i64, i64>, mi: HashMap<i64, i64>) -> (HashMap<i64, i64>, HashMap<i64, i64>) {
        if (id >= n) {
            cons(ni, mi)
        } else {
            init_leader_maps(al_wrap((id + 1)), n, next_val, map_put(ni, id, next_val), map_put(mi, id, 0))
        }
    }

    /// Append a client command at last-index + 1 in the leader's current term (O(log n)).
    pub fn raft_client_append(st: RaftNodeState, cmd: RaftCommand) -> RaftNodeState {
        let idx = al_wrap((raftnodestate_last_index(st) + 1));
        let id = raftnodestate_id(st);
        let st1 = st_append(st, make_raftlogentry(raftnodestate_term(st), idx, cmd));
        raftnodestate_with_match_index(
            raftnodestate_with_next_index(st1, map_put(raftnodestate_next_index(st1), id, al_wrap((idx + 1)))),
            map_put(raftnodestate_match_index(st1), id, idx)
        )
    }

    /// Promote a candidate: reset peer progress and append the current-term no-op entry so the
    /// new leader commits an entry of its own term (Raft section 8; required by ReadIndex).
    pub fn raft_become_leader(st: RaftNodeState, n: i64) -> RaftNodeState {
        let maps = init_leader_maps(0, n, al_wrap((raftnodestate_last_index(st) + 1)), Map::new(), Map::new());
        let st1 = raftnodestate_with_match_index(
            raftnodestate_with_next_index(raftnodestate_with_role(st, sym("leader")), head(maps)),
            tail(maps)
        );
        raft_client_append(st1, vec![sym("noop"), "", "", ""])
    }

    /// Single-pass contiguity check + conflict-only merge + entry count; returns (cons merged last-new)
    /// or nil if entries are non-contiguous, open a gap, or conflict with a committed/snapshot index.
    // local
    fn merge_contiguous(st: RaftNodeState, entries: Vec<RaftLogEntry>, expected_index: i64) -> Option<(RaftNodeState, i64)> {
        if entries.is_none() {
            cons(st, al_wrap((expected_index - 1)))
        } else {
            let e = head(entries);
            let i = raftlogentry_index(e);
            if (!(i == expected_index)) {
                None
            } else {
                let snap = raftnodestate_snapshot_index(st);
                let last = raftnodestate_last_index(st);
                let next_exp = al_wrap((expected_index + 1));
                if (i < snap) {
                    merge_contiguous(st, tail(entries), next_exp)
                } else if (i == snap) {
                    if (raftlogentry_term(e) == raftnodestate_snapshot_term(st)) {
                        merge_contiguous(st, tail(entries), next_exp)
                    } else {
                        None
                    }
                } else if (i > al_wrap((last + 1))) {
                    None
                } else if (i == al_wrap((last + 1))) {
                    merge_contiguous(st_append(st, e), tail(entries), next_exp)
                } else if (raft_term_at(st, i) == raftlogentry_term(e)) {
                    merge_contiguous(st, tail(entries), next_exp)
                } else if (i <= raftnodestate_commit_index(st)) {
                    None
                } else {
                    merge_contiguous(st_append(st_truncate_after(st, al_wrap((i - 1))), e), tail(entries), next_exp)
                }
            }
        }
    }

    /// Evaluate AppendEntries: term monotonicity, prev-index/prev-term match, conflict-only
    /// truncation, and a monotonic commit-index bounded by the last new entry, then apply.
    pub fn raft_append_entries(st: RaftNodeState, term: i64, prev_index: i64, prev_term: i64, entries: Vec<RaftLogEntry>, leader_commit: i64) -> (RaftNodeState, bool) {
        if (term < raftnodestate_term(st)) {
            cons(st, None)
        } else {
            let st1 = become_follower(step_down_if_higher(st, term));
            if (prev_index < 0) {
                cons(st1, None)
            } else if ((prev_index >= raftnodestate_snapshot_index(st1)) &&
                (!(raft_term_at(st1, prev_index) == prev_term))) {
                cons(st1, None)
            } else if entries.is_none() {
                let old_commit = raftnodestate_commit_index(st1);
                let cand = (if (leader_commit < prev_index) { leader_commit } else { prev_index });
                let new_commit = (if (cand > old_commit) { cand } else { old_commit });
                if (new_commit > old_commit) {
                    cons(raft_apply_committed(raftnodestate_with_commit_index(st1, new_commit)), true)
                } else {
                    cons(
                        (if (old_commit > raftnodestate_last_applied(st1)) { raft_apply_committed(st1) } else { st1 }),
                        true
                    )
                }
            } else {
                let res = merge_contiguous(st1, entries, al_wrap((prev_index + 1)));
                if res.is_none() {
                    cons(st1, None)
                } else {
                    let merged = head(res);
                    let last_new = tail(res);
                    let old_commit = raftnodestate_commit_index(merged);
                    let cand = (if (leader_commit < last_new) { leader_commit } else { last_new });
                    let new_commit = (if (cand > old_commit) { cand } else { old_commit });
                    let st2 = if (new_commit > old_commit) {
                        raftnodestate_with_commit_index(merged, new_commit)
                    } else {
                        merged
                    };
                    cons(
                        (if (new_commit > raftnodestate_last_applied(st2)) { raft_apply_committed(st2) } else { st2 }),
                        true
                    )
                }
            }
        }
    }

    /// Count replicas in [0, n) whose match-index is at least idx (the leader counts its tail).
    // local
    fn count_replicated(id: i64, n: i64, idx: i64, leader_id: i64, leader_last: i64, match_map: HashMap<i64, i64>, acc: i64) -> i64 {
        if (id >= n) {
            acc
        } else {
            let mi = (if (id == leader_id) { leader_last } else { al_map_get_or(match_map, id, 0) });
            count_replicated(al_wrap((id + 1)), n, idx, leader_id, leader_last, match_map, (if (mi >= idx) { al_wrap((acc + 1)) } else { acc }))
        }
    }

    /// Scan current-term entries downward from start-idx for the highest majority-replicated index
    /// (Figure 8); entries from older terms are never committed by counting replicas.
    // local
    fn find_figure8_commit(st: RaftNodeState, n: i64, cur_term: i64, cur_commit: i64, idx: i64) -> i64 {
        if (idx <= cur_commit) {
            cur_commit
        } else if (!(raft_term_at(st, idx) == cur_term)) {
            cur_commit
        } else if al_truthy(&(raft_majority(count_replicated(0, n, idx, raftnodestate_id(st), raftnodestate_last_index(st), raftnodestate_match_index(st), 0), n))) {
            idx
        } else {
            find_figure8_commit(st, n, cur_term, cur_commit, al_wrap((idx - 1)))
        }
    }

    /// Raise a leader's commit-index under Figure 8 scanning downward from start-idx.
    // local
    fn advance_commit_from(st: RaftNodeState, n: i64, start_idx: i64) -> RaftNodeState {
        let cur_commit = raftnodestate_commit_index(st);
        if ((!(al_eq(raftnodestate_role(st), sym("leader")))) || (start_idx <= cur_commit)) {
            st
        } else {
            let best = find_figure8_commit(st, n, raftnodestate_term(st), cur_commit, start_idx);
            if (best > cur_commit) {
                raftnodestate_with_commit_index(st, best)
            } else {
                st
            }
        }
    }

    /// Raise a leader's commit-index under the Figure 8 rule without applying entries.
    // local
    fn advance_commit_index(st: RaftNodeState, n: i64) -> RaftNodeState {
        advance_commit_from(st, n, raftnodestate_last_index(st))
    }

    /// Advance leader commit-index strictly under Raft's Figure 8 rule and apply committed entries.
    pub fn raft_advance_commit(st: RaftNodeState, n: i64) -> RaftNodeState {
        raft_apply_committed(advance_commit_index(st, n))
    }

    /// AppendEntriesReply core: step down on higher term, raise match-index monotonically, back off
    /// next-index on rejection (match-idx then carries the follower's last-index hint), commit.
    // local
    fn append_reply_core(st: RaftNodeState, peer: i64, reply_term: i64, success: bool, match_idx: i64, n: i64) -> RaftNodeState {
        if (reply_term > raftnodestate_term(st)) {
            step_down_if_higher(st, reply_term)
        } else if ((!(al_eq(raftnodestate_role(st), sym("leader")))) || (reply_term < raftnodestate_term(st))) {
            st
        } else if al_truthy(&(success)) {
            let old_match = al_map_get_or(raftnodestate_match_index(st), peer, 0);
            let new_match = (if (match_idx > old_match) { match_idx } else { old_match });
            let capped = if (new_match > raftnodestate_last_index(st)) {
                raftnodestate_last_index(st)
            } else {
                new_match
            };
            let st1 = raftnodestate_with_match_index(
                raftnodestate_with_next_index(
                    st,
                    map_put(raftnodestate_next_index(st), peer, al_wrap((capped + 1)))
                ),
                map_put(raftnodestate_match_index(st), peer, capped)
            );
            if ((capped > old_match) && (capped > raftnodestate_commit_index(st1))) {
                advance_commit_from(st1, n, capped)
            } else {
                st1
            }
        } else {
            let old_next = al_map_get_or(raftnodestate_next_index(st), peer, al_wrap((raftnodestate_last_index(st) + 1)));
            let floor = al_wrap((al_map_get_or(raftnodestate_match_index(st), peer, 0) + 1));
            let hinted = al_wrap((match_idx + 1));
            let dec = (if (hinted < al_wrap((old_next - 1))) { hinted } else { al_wrap((old_next - 1)) });
            let next = (if (dec > floor) { dec } else { floor });
            raftnodestate_with_next_index(
                st,
                map_put(raftnodestate_next_index(st), peer, (if (next > 1) { next } else { 1 }))
            )
        }
    }

    /// Handle AppendEntriesReply on a leader and apply any newly committed entries.
    pub fn raft_handle_append_reply(st: RaftNodeState, peer: i64, reply_term: i64, success: bool, match_idx: i64, cluster_size: i64) -> RaftNodeState {
        raft_apply_committed(append_reply_core(st, peer, reply_term, success, match_idx, cluster_size))
    }

    /// Evaluate InstallSnapshot: enforce term monotonicity and bounds, ignore stale snapshots, and
    /// retain the log suffix only when the snapshot's last entry matches the local log.
    pub fn raft_install_snapshot(st: RaftNodeState, term: i64, last_included_index: i64, last_included_term: i64, snap_kv: HashMap<String, String>) -> (RaftNodeState, bool) {
        if ((term < raftnodestate_term(st)) || (last_included_index <= 0) || (last_included_term < 0)) {
            cons(st, None)
        } else {
            let st1 = become_follower(step_down_if_higher(st, term));
            if ((last_included_index <= raftnodestate_commit_index(st1)) ||
                (last_included_index <= raftnodestate_snapshot_index(st1))) {
                cons(st1, true)
            } else {
                let same_entry = (raft_term_at(st1, last_included_index) == last_included_term);
                let new_log = if al_truthy(&(same_entry)) {
                    if (last_included_index == raftnodestate_last_index(st1)) {
                        Map::new()
                    } else {
                        log_drop_range(raftnodestate_log(st1), al_wrap((raftnodestate_snapshot_index(st1) + 1)), last_included_index)
                    }
                } else {
                    Map::new()
                };
                let last_index = (if al_truthy(&(same_entry)) { raftnodestate_last_index(st1) } else { last_included_index });
                let last_term = (if al_truthy(&(same_entry)) { raftnodestate_last_term(st1) } else { last_included_term });
                cons(
                    make_raftnodestate(
                        raftnodestate_id(st1),
                        raftnodestate_term(st1),
                        sym("follower"),
                        raftnodestate_voted_for(st1),
                        new_log,
                        last_index,
                        last_term,
                        last_included_index,
                        last_included_index,
                        last_included_index,
                        last_included_term,
                        snap_kv,
                        snap_kv,
                        raftnodestate_next_index(st1),
                        raftnodestate_match_index(st1),
                        raftnodestate_alive(st1)
                    ),
                    true
                )
            }
        }
    }

    /// InstallSnapshotReply core: step down on higher term; only a successful install advances
    /// the peer's match-index and next-index.
    // local
    fn snapshot_reply_core(st: RaftNodeState, peer: i64, reply_term: i64, success: bool, snap_index: i64, n: i64) -> RaftNodeState {
        if (reply_term > raftnodestate_term(st)) {
            step_down_if_higher(st, reply_term)
        } else if ((!(al_eq(raftnodestate_role(st), sym("leader")))) ||
            (reply_term < raftnodestate_term(st)) ||
            (!al_truthy(&(success)))) {
            st
        } else {
            let old_match = al_map_get_or(raftnodestate_match_index(st), peer, 0);
            let last_idx = raftnodestate_last_index(st);
            let raw_match = (if (snap_index > old_match) { snap_index } else { old_match });
            let capped = (if (raw_match < last_idx) { raw_match } else { last_idx });
            let st1 = raftnodestate_with_match_index(
                raftnodestate_with_next_index(
                    st,
                    map_put(raftnodestate_next_index(st), peer, al_wrap((capped + 1)))
                ),
                map_put(raftnodestate_match_index(st), peer, capped)
            );
            if ((capped > old_match) && (capped > raftnodestate_commit_index(st1))) {
                advance_commit_from(st1, n, capped)
            } else {
                st1
            }
        }
    }

    /// Handle InstallSnapshotReply on a leader, ignoring failed installs, and apply commits.
    pub fn raft_handle_snapshot_reply(st: RaftNodeState, peer: i64, reply_term: i64, success: bool, snap_index: i64, cluster_size: i64) -> RaftNodeState {
        raft_apply_committed(snapshot_reply_core(st, peer, reply_term, success, snap_index, cluster_size))
    }

    /// Compact applied entries up to last-applied into a snapshot, preserving the unapplied suffix.
    /// O(1) when all retained entries are compacted, or O(min(prefix, suffix)) otherwise.
    pub fn raft_compact_log(st: RaftNodeState) -> RaftNodeState {
        let st1 = if (raftnodestate_commit_index(st) > raftnodestate_last_applied(st)) {
            raft_apply_committed(st)
        } else {
            st
        };
        let idx = raftnodestate_last_applied(st1);
        let snap = raftnodestate_snapshot_index(st1);
        let tm = raft_term_at(st1, idx);
        if ((idx <= snap) || (tm < 0)) {
            st1
        } else {
            let last = raftnodestate_last_index(st1);
            let new_log = (if (idx == last) { Map::new() } else { (if (al_wrap((last - idx)) < al_wrap((idx - snap))) { log_copy_range(raftnodestate_log(st1), al_wrap((idx + 1)), last, Map::new()) } else { log_drop_range(raftnodestate_log(st1), al_wrap((snap + 1)), idx) }) });
            raftnodestate_with_snapshot_kv(
                raftnodestate_with_snapshot_term(
                    raftnodestate_with_snapshot_index(raftnodestate_with_log(st1, new_log), idx),
                    tm
                ),
                raftnodestate_kv(st1)
            )
        }
    }

    /// ReadIndex gate (Raft section 6.4): a leader may serve reads only after committing an entry
    /// from its current term, so its commit-index covers every previously committed write.
    pub fn raft_read_ready(st: RaftNodeState) -> bool {
        (
            al_eq(raftnodestate_role(st), sym("leader")) &&
            (raft_term_at(st, raftnodestate_commit_index(st)) == raftnodestate_term(st))
        )
    }

    /// Build the initial follower state for one replica.
    // local
    fn initial_state(id: i64) -> RaftNodeState {
        make_raftnodestate(
            id,
            0,
            sym("follower"),
            None,
            Map::new(),
            0,
            0,
            0,
            0,
            0,
            0,
            Map::new(),
            Map::new(),
            Map::new(),
            Map::new(),
            true
        )
    }

    /// Send one peer RPC through the transport router.
    // local
    // !caps: !actors
    fn rt_send(rt: RaftNodeRt, to: i64, rpc: RaftRpc) -> bool {
        send(
            raftnodert_router(rt),
            acr_raft::RaftRouterMsg::RouterRpc(raftnodestate_id(raftnodert_st(rt)), to, rpc)
        );
        true
    }

    /// Build the AppendEntries (or InstallSnapshot when behind the snapshot) a leader owes a peer.
    // local
    fn replicate_rpc(st: RaftNodeState, peer: i64, round: i64) -> RaftRpc {
        let last = raftnodestate_last_index(st);
        let raw_ni = al_map_get_or(raftnodestate_next_index(st), peer, al_wrap((last + 1)));
        let ni = (if (raw_ni > al_wrap((last + 1))) { al_wrap((last + 1)) } else { raw_ni });
        let snap = raftnodestate_snapshot_index(st);
        if (ni <= snap) {
            acr_raft::RaftRpc::RpcSnapReq(
                raftnodestate_term(st),
                snap,
                raftnodestate_snapshot_term(st),
                raftnodestate_snapshot_kv(st),
                round
            )
        } else {
            let prev = al_wrap((ni - 1));
            let cap = al_wrap((prev + max_batch()));
            let hi = (if (cap < last) { cap } else { last });
            acr_raft::RaftRpc::RpcAppendReq(
                raftnodestate_term(st),
                prev,
                raft_term_at(st, prev),
                log_range(raftnodestate_log(st), ni, hi, None),
                raftnodestate_commit_index(st),
                round
            )
        }
    }

    /// Send every peer the replication RPC it is owed, sharing a prebuilt RPC for peers at fast-ni.
    // local
    // !caps: !actors
    fn broadcast_append_fast(rt: RaftNodeRt, peer: i64, fast_ni: i64, fast_rpc: Option<RaftRpc>) -> bool {
        let st = raftnodert_st(rt);
        if (peer >= raftnodert_n(rt)) {
            true
        } else if (peer == raftnodestate_id(st)) {
            broadcast_append_fast(rt, al_wrap((peer + 1)), fast_ni, fast_rpc)
        } else {
            let last = raftnodestate_last_index(st);
            let raw_ni = al_map_get_or(raftnodestate_next_index(st), peer, al_wrap((last + 1)));
            let ni = (if (raw_ni > al_wrap((last + 1))) { al_wrap((last + 1)) } else { raw_ni });
            let rpc = if ((!fast_rpc.is_none()) && (ni == fast_ni)) {
                fast_rpc
            } else {
                replicate_rpc(st, peer, raftnodert_round(rt))
            };
            rt_send(rt, peer, rpc);
            broadcast_append_fast(rt, al_wrap((peer + 1)), fast_ni, fast_rpc)
        }
    }

    /// Send every peer the replication RPC it is owed in the current round, prebuilding the common
    /// caught-up RPC once (heartbeat or single new entry) to avoid per-peer log-range allocations.
    // local
    // !caps: !actors
    fn broadcast_append(rt: RaftNodeRt, peer: i64) -> bool {
        let st = raftnodert_st(rt);
        let last = raftnodestate_last_index(st);
        let snap = raftnodestate_snapshot_index(st);
        let round = raftnodert_round(rt);
        let fast_ni = (if (last > snap) { last } else { al_wrap((last + 1)) });
        let fast_rpc = if (last > snap) {
            {
                let prev = al_wrap((last - 1));
                acr_raft::RaftRpc::RpcAppendReq(
                    raftnodestate_term(st),
                    prev,
                    raft_term_at(st, prev),
                    {
                        let m = raftnodestate_log(st);
                        if m.contains_key(last) {
                            vec![m.get(last)]
                        } else {
                            None
                        }
                    },
                    raftnodestate_commit_index(st),
                    round
                )
            }
        } else {
            acr_raft::RaftRpc::RpcAppendReq(
                raftnodestate_term(st),
                last,
                raftnodestate_last_term(st),
                None,
                raftnodestate_commit_index(st),
                round
            )
        };
        broadcast_append_fast(rt, peer, fast_ni, fast_rpc)
    }

    /// Send RequestVote for the candidate's current term to every peer.
    // local
    // !caps: !actors
    fn broadcast_vote(rt: RaftNodeRt, peer: i64) -> bool {
        let st = raftnodert_st(rt);
        if (peer >= raftnodert_n(rt)) {
            true
        } else if (peer == raftnodestate_id(st)) {
            broadcast_vote(rt, al_wrap((peer + 1)))
        } else {
            rt_send(rt, peer, acr_raft::RaftRpc::RpcVoteReq(
                raftnodestate_term(st),
                raftnodestate_last_index(st),
                raftnodestate_last_term(st)
            ));
            broadcast_vote(rt, al_wrap((peer + 1)))
        }
    }

    /// Start a new heartbeat/replication round (used by ticks and ReadIndex confirmation).
    // local
    // !caps: !actors
    fn leader_round(rt: RaftNodeRt) -> RaftNodeRt {
        let rt1 = raftnodert_with_round(rt, al_wrap((raftnodert_round(rt) + 1)));
        broadcast_append(rt1, 0);
        rt1
    }

    /// Become leader once a strict majority granted votes: append the no-op and replicate it.
    // local
    // !caps: !actors
    fn maybe_win(rt: RaftNodeRt) -> RaftNodeRt {
        let st = raftnodert_st(rt);
        let n = raftnodert_n(rt);
        if (al_eq(raftnodestate_role(st), sym("candidate")) &&
            al_truthy(&(raft_majority(raftnodert_votes(rt).len(), n)))) {
            let rt1 = raftnodert_with_acked(
                raftnodert_with_leader_hint(raftnodert_with_st(rt, raft_become_leader(st, n)), raftnodestate_id(st)),
                Map::new()
            );
            leader_round(rt1)
        } else {
            rt
        }
    }

    /// Election timeout: increment term, vote for self, and request votes from every peer.
    // local
    // !caps: !actors
    fn start_election(rt: RaftNodeRt) -> RaftNodeRt {
        let st = raftnodert_st(rt);
        let id = raftnodestate_id(st);
        let st1 = raftnodestate_with_voted_for(
            raftnodestate_with_role(
                raftnodestate_with_term(st, al_wrap((raftnodestate_term(st) + 1))),
                sym("candidate")
            ),
            id
        );
        let rt1 = raftnodert_with_leader_hint(
            raftnodert_with_votes(raftnodert_with_st(rt, st1), map_put(Map::new(), id, true)),
            -1
        );
        broadcast_vote(rt1, 0);
        maybe_win(rt1)
    }

    /// Record that a peer acknowledged leadership for a heartbeat round in the current term.
    // local
    fn note_ack(rt: RaftNodeRt, peer: i64, round: i64) -> RaftNodeRt {
        let old = al_map_get_or(raftnodert_acked(rt), peer, 0);
        if (round > old) {
            raftnodert_with_acked(rt, map_put(raftnodert_acked(rt), peer, round))
        } else {
            rt
        }
    }

    /// Handle one peer RPC or reply asynchronously, replying through the router where required.
    // local
    // !caps: !actors
    fn node_handle_rpc(rt: RaftNodeRt, from: i64, rpc: RaftRpc) -> RaftNodeRt {
        let st = raftnodert_st(rt);
        let cur = raftnodestate_term(st);
        let n = raftnodert_n(rt);
        match rpc {
            acr_raft::RaftRpc::RpcVoteReq(term, last_index, last_term) => {
                let r = raft_request_vote(st, from, term, last_term, last_index);
                rt_send(rt, from, acr_raft::RaftRpc::RpcVoteResp(raftnodestate_term(head(r)), tail(r)));
                let rt1 = raftnodert_with_st(rt, head(r));
                if al_truthy(&(tail(r))) {
                    raftnodert_with_idle(rt1, 0)
                } else {
                    rt1
                }
            }
            acr_raft::RaftRpc::RpcVoteResp(term, granted) => {
                let r = raft_handle_vote_reply(st, term, granted);
                let rt1 = raftnodert_with_st(rt, head(r));
                if al_truthy(&(tail(r))) {
                    maybe_win(raftnodert_with_votes(rt1, map_put(raftnodert_votes(rt1), from, true)))
                } else {
                    rt1
                }
            }
            acr_raft::RaftRpc::RpcAppendReq(term, prev_index, prev_term, entries, leader_commit, round) => {
                let r = raft_append_entries(st, term, prev_index, prev_term, entries, leader_commit);
                let st1 = head(r);
                let ok = tail(r);
                let match_idx = if al_truthy(&(ok)) {
                    al_wrap((prev_index + entries.len()))
                } else {
                    raftnodestate_last_index(st1)
                };
                let rt1 = raftnodert_with_st(rt, st1);
                rt_send(rt, from, acr_raft::RaftRpc::RpcAppendResp(raftnodestate_term(st1), ok, match_idx, round));
                if (term >= cur) {
                    raftnodert_with_idle(raftnodert_with_leader_hint(rt1, from), 0)
                } else {
                    rt1
                }
            }
            acr_raft::RaftRpc::RpcAppendResp(term, success, match_idx, round) => {
                let st1 = append_reply_core(st, from, term, success, match_idx, n);
                let rt1 = raftnodert_with_st(rt, st1);
                let current = ((term == cur) && al_eq(raftnodestate_role(st1), sym("leader")));
                if (!al_truthy(&(current))) {
                    rt1
                } else {
                    let rt2 = note_ack(rt1, from, round);
                    if ((!al_truthy(&(success))) ||
                        (al_map_get_or(raftnodestate_match_index(st1), from, 0) < raftnodestate_last_index(st1))) {
                        rt_send(rt2, from, replicate_rpc(st1, from, raftnodert_round(rt2)));
                    } else {
                        true;
                    }
                    rt2
                }
            }
            acr_raft::RaftRpc::RpcSnapReq(term, last_index, last_term, kv, round) => {
                let r = raft_install_snapshot(st, term, last_index, last_term, kv);
                let st1 = head(r);
                let rt1 = raftnodert_with_st(rt, st1);
                rt_send(rt, from, acr_raft::RaftRpc::RpcSnapResp(raftnodestate_term(st1), tail(r), last_index, round));
                if (term >= cur) {
                    raftnodert_with_idle(raftnodert_with_leader_hint(rt1, from), 0)
                } else {
                    rt1
                }
            }
            acr_raft::RaftRpc::RpcSnapResp(term, success, last_index, round) => {
                let st1 = snapshot_reply_core(st, from, term, success, last_index, n);
                let rt1 = raftnodert_with_st(rt, st1);
                let current = ((term == cur) && al_eq(raftnodestate_role(st1), sym("leader")));
                if (!al_truthy(&(current))) {
                    rt1
                } else {
                    let rt2 = note_ack(rt1, from, round);
                    if (al_map_get_or(raftnodestate_match_index(st1), from, 0) < raftnodestate_last_index(st1)) {
                        rt_send(rt2, from, replicate_rpc(st1, from, raftnodert_round(rt2)));
                    } else {
                        true;
                    }
                    rt2
                }
            }
        }
    }

    /// Accept a client write or ReadIndex read on the leader, or redirect with the leader hint.
    // local
    // !caps: !actors
    fn node_handle_client(rt: RaftNodeRt, reply_to: Pid<RaftReplyMsg>, ref_: i64, req: RaftClientReq) -> RaftNodeRt {
        let st = raftnodert_st(rt);
        if (!(al_eq(raftnodestate_role(st), sym("leader")))) {
            send(
                reply_to,
                acr_raft::RaftReplyMsg::RaftReply(
                    ref_,
                    acr_raft::RaftResult::ResNotLeader(raftnodert_leader_hint(rt))
                )
            );
            rt
        } else {
            match req {
                acr_raft::RaftClientReq::ClientWrite(cmd) => {
                    let st1 = raft_client_append(st, cmd);
                    let idx = raftnodestate_last_index(st1);
                    let pw = make_raftpendwrite(raftnodestate_term(st1), reply_to, ref_);
                    let rt1 = raftnodert_with_pend_w(raftnodert_with_st(rt, st1), map_put(raftnodert_pend_w(rt), idx, pw));
                    broadcast_append(rt1, 0);
                    rt1
                }
                acr_raft::RaftClientReq::ClientRead(key) => {
                    let round = al_wrap((raftnodert_round(rt) + 1));
                    let pr = make_raftpendread(round, reply_to, ref_, key);
                    leader_round(raftnodert_with_pend_r(rt, cons(pr, raftnodert_pend_r(rt))))
                }
            }
        }
    }

    /// Reply to pending writes whose indices were just applied, confirming only entries whose
    /// committed term matches the term in which the client's command was appended.
    // local
    // !caps: !actors
    fn answer_writes(rt: RaftNodeRt, results: Vec<(i64, bool)>) -> RaftNodeRt {
        if results.is_none() {
            rt
        } else {
            let idx = head(head(results));
            let ok = tail(head(results));
            let pend = raftnodert_pend_w(rt);
            if (!pend.contains_key(idx)) {
                answer_writes(rt, tail(results))
            } else {
                let pw = pend.get(idx);
                send(
                    raftpendwrite_reply_to(pw),
                    acr_raft::RaftReplyMsg::RaftReply(
                        raftpendwrite_ref(pw),
                        acr_raft::RaftResult::ResBool(
                            if al_truthy(&(ok)) {
                                (raft_term_at(raftnodert_st(rt), idx) == raftpendwrite_term(pw))
                            } else {
                                None
                            }
                        )
                    )
                );
                answer_writes(raftnodert_with_pend_w(rt, map_del(pend, idx)), tail(results))
            }
        }
    }

    /// Report every pending write in keys as not acknowledged (leadership lost or replica crashed).
    // local
    // !caps: !actors
    fn fail_writes(keys: Vec<i64>, pend: HashMap<i64, RaftPendWrite>) -> bool {
        if keys.is_none() {
            true
        } else {
            let pw = pend.get(head(keys));
            send(
                raftpendwrite_reply_to(pw),
                acr_raft::RaftReplyMsg::RaftReply(raftpendwrite_ref(pw), acr_raft::RaftResult::ResBool(None))
            );
            fail_writes(tail(keys), pend)
        }
    }

    /// Report every pending read as unavailable after leadership loss.
    // local
    // !caps: !actors
    fn fail_reads(reads: Vec<RaftPendRead>) -> bool {
        if reads.is_none() {
            true
        } else {
            let pr = head(reads);
            send(
                raftpendread_reply_to(pr),
                acr_raft::RaftReplyMsg::RaftReply(raftpendread_ref(pr), acr_raft::RaftResult::ResVal(None))
            );
            fail_reads(tail(reads))
        }
    }

    /// Count replicas (self included) that acknowledged a heartbeat round at least round.
    // local
    fn count_acked(id: i64, n: i64, self_id: i64, acked: HashMap<i64, i64>, round: i64, acc: i64) -> i64 {
        if (id >= n) {
            acc
        } else {
            count_acked(al_wrap((id + 1)), n, self_id, acked, round, if ((id == self_id) || (al_map_get_or(acked, id, 0) >= round)) {
                al_wrap((acc + 1))
            } else {
                acc
            })
        }
    }

    /// Serve every pending read whose heartbeat round reached a quorum once the ReadIndex gate holds.
    // local
    // !caps: !actors
    fn answer_reads(rt: RaftNodeRt, reads: Vec<RaftPendRead>, keep: Vec<RaftPendRead>) -> RaftNodeRt {
        if reads.is_none() {
            raftnodert_with_pend_r(rt, keep)
        } else {
            let pr = head(reads);
            let st = raftnodert_st(rt);
            let ready = if al_truthy(&(raft_read_ready(st))) {
                raft_majority(count_acked(0, raftnodert_n(rt), raftnodestate_id(st), raftnodert_acked(rt), raftpendread_round(pr), 0), raftnodert_n(rt))
            } else {
                None
            };
            if al_truthy(&(ready)) {
                let kv = raftnodestate_kv(st);
                let key = raftpendread_key(pr);
                send(
                    raftpendread_reply_to(pr),
                    acr_raft::RaftReplyMsg::RaftReply(
                        raftpendread_ref(pr),
                        acr_raft::RaftResult::ResVal((if kv.contains_key(key) { kv.get(key) } else { None }))
                    )
                );
                answer_reads(rt, tail(reads), keep)
            } else {
                answer_reads(rt, tail(reads), cons(pr, keep))
            }
        }
    }

    /// Announce a term or role change to the router's discovery table.
    // local
    // !caps: !actors
    fn announce(rt: RaftNodeRt) -> bool {
        let st = raftnodert_st(rt);
        send(
            raftnodert_router(rt),
            acr_raft::RaftRouterMsg::RouterRole(
                raftnodestate_id(st),
                raftnodestate_term(st),
                raftnodestate_role(st)
            )
        );
        true
    }

    /// After each event: commit (for 1-node clusters), apply newly committed entries, answer or fail
    /// pending client calls, auto-compact, and announce term/role changes.
    // local
    // !caps: !actors
    fn node_progress(old: RaftNodeState, rt: RaftNodeRt) -> RaftNodeRt {
        let st0 = raftnodert_st(rt);
        let st = (if (raftnodert_n(rt) == 1) { advance_commit_index(st0, 1) } else { st0 });
        let rt1 = (if (raftnodestate_commit_index(st) > raftnodestate_last_applied(st)) { {
            let ap = apply_collect(st, None);
            answer_writes(raftnodert_with_st(rt, head(ap)), tail(ap))
        } } else { (if al_eq(st, st0) { rt } else { raftnodert_with_st(rt, st) }) });
        let leader = al_eq(raftnodestate_role(raftnodert_st(rt1)), sym("leader"));
        let rt2 = (if al_truthy(&(leader)) { if raftnodert_pend_r(rt1).is_none() {
            rt1
        } else {
            answer_reads(rt1, raftnodert_pend_r(rt1), None)
        } } else { (if ((raftnodert_pend_w(rt1).len() == 0) && raftnodert_pend_r(rt1).is_none()) { rt1 } else { {
            fail_writes(map_keys(raftnodert_pend_w(rt1)), raftnodert_pend_w(rt1));
            fail_reads(raftnodert_pend_r(rt1));
            raftnodert_with_pend_r(raftnodert_with_pend_w(rt1, Map::new()), None)
        } }) });
        let st2 = raftnodert_st(rt2);
        let rt3 = if (al_wrap((raftnodestate_last_applied(st2) - raftnodestate_snapshot_index(st2))) >= compact_threshold()) {
            raftnodert_with_st(rt2, raft_compact_log(st2))
        } else {
            rt2
        };
        if ((!(raftnodestate_term(old) == raftnodestate_term(st2))) ||
            (!(al_eq(raftnodestate_role(old), raftnodestate_role(st2))))) {
            announce(rt3);
        } else {
            true;
        }
        rt3
    }

    /// Crash: drop volatile leader/candidate state and pending calls while keeping persistent state.
    // local
    // !caps: !actors
    fn node_crash(rt: RaftNodeRt) -> RaftNodeRt {
        let st = raftnodert_st(rt);
        let st1 = raftnodestate_with_alive(raftnodestate_with_role(st, sym("follower")), None);
        let rt1 = raftnodert_with_down(
            raftnodert_with_pend_r(
                raftnodert_with_pend_w(raftnodert_with_votes(raftnodert_with_st(rt, st1), Map::new()), Map::new()),
                None
            ),
            true
        );
        announce(rt1);
        rt1
    }

    /// Restart: recover term, vote, log and snapshot; rebuild kv from the snapshot and relearn commits.
    // local
    // !caps: !actors
    fn node_restart(rt: RaftNodeRt) -> RaftNodeRt {
        let st = raftnodert_st(rt);
        let snap = raftnodestate_snapshot_index(st);
        let st1 = make_raftnodestate(
            raftnodestate_id(st),
            raftnodestate_term(st),
            sym("follower"),
            raftnodestate_voted_for(st),
            raftnodestate_log(st),
            raftnodestate_last_index(st),
            raftnodestate_last_term(st),
            snap,
            snap,
            snap,
            raftnodestate_snapshot_term(st),
            raftnodestate_snapshot_kv(st),
            raftnodestate_snapshot_kv(st),
            Map::new(),
            Map::new(),
            true
        );
        let rt1 = raftnodert_with_idle(
            raftnodert_with_leader_hint(
                raftnodert_with_acked(raftnodert_with_down(raftnodert_with_st(rt, st1), None), Map::new()),
                -1
            ),
            0
        );
        announce(rt1);
        rt1
    }

    /// Logical clock tick: leaders heartbeat; followers and candidates count ticks without leader
    /// contact and start an election once the staggered timeout elapses.
    // local
    // !caps: !actors
    fn node_tick(rt: RaftNodeRt) -> RaftNodeRt {
        let st = raftnodert_st(rt);
        let idle = al_wrap((raftnodert_idle(rt) + 1));
        let __xar_case_k = raftnodestate_role(st);
        if __xar_case_k == sym("leader") {
            leader_round(rt)
        } else if __xar_case_k == sym("follower") || __xar_case_k == sym("candidate") {
            if (idle >= election_ticks(st, raftnodert_n(rt))) {
                start_election(raftnodert_with_idle(rt, 0))
            } else {
                raftnodert_with_idle(rt, idle)
            }
        } else {
            unreachable!("non-exhaustive case")
        }
    }

    /// Stop the private ticker actor, if one was started.
    // local
    // !caps: !actors
    fn stop_ticker(rt: RaftNodeRt) -> Symbol {
        let tk = raftnodert_ticker(rt);
        if tk.is_none() {
            sym("stopped")
        } else {
            send(tk, acr_raft::RaftTickMsg::TickStop);
            sym("stopped")
        }
    }

    /// Private ticker actor: sends one NodeTick per period until told to stop.
    // local
    // !caps: !actors
    fn tick_loop(node: Pid<RaftNodeMsg>) -> Symbol {
        let __xar_msg = recv_timeout(tick_ms()); // recv-match
        match __xar_msg {
            None => {
                send(node, acr_raft::RaftNodeMsg::NodeTick);
                tick_loop(node)
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_raft::RaftTickMsg::TickStop => {
                        sym("stopped")
                    }
                }
            }
        }
    }

    /// Crashed replica loop: no timers; drops RPCs and client calls until restarted or stopped.
    // local
    // !caps: !actors
    fn node_down_loop(rt: RaftNodeRt) -> Symbol {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_raft::RaftNodeMsg::NodeRestart => {
                node_loop(node_restart(rt))
            }
            acr_raft::RaftNodeMsg::NodeInspect(reply_to, ref_) => {
                send(
                    reply_to,
                    acr_raft::RaftReplyMsg::RaftReply(ref_, acr_raft::RaftResult::ResState(raftnodert_st(rt)))
                );
                node_down_loop(rt)
            }
            acr_raft::RaftNodeMsg::NodeCompact(reply_to, ref_) => {
                send(reply_to, acr_raft::RaftReplyMsg::RaftReply(ref_, acr_raft::RaftResult::ResBool(None)));
                node_down_loop(rt)
            }
            acr_raft::RaftNodeMsg::NodeRpc(_, _) => {
                node_down_loop(rt)
            }
            acr_raft::RaftNodeMsg::NodeClient(_, _, _) => {
                node_down_loop(rt)
            }
            acr_raft::RaftNodeMsg::NodeTick => {
                node_down_loop(rt)
            }
            acr_raft::RaftNodeMsg::NodeCrash => {
                node_down_loop(rt)
            }
            acr_raft::RaftNodeMsg::NodeStop => {
                stop_ticker(rt)
            }
        }
    }

    /// Autonomous replica actor loop handling RPCs, client calls, timers, and fault injection.
    // local
    // !caps: !actors
    fn node_loop(rt: RaftNodeRt) -> Symbol {
        let old = raftnodert_st(rt);
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_raft::RaftNodeMsg::NodeRpc(from, rpc) => {
                node_loop(node_progress(old, node_handle_rpc(rt, from, rpc)))
            }
            acr_raft::RaftNodeMsg::NodeClient(reply_to, ref_, req) => {
                node_loop(node_progress(old, node_handle_client(rt, reply_to, ref_, req)))
            }
            acr_raft::RaftNodeMsg::NodeInspect(reply_to, ref_) => {
                send(
                    reply_to,
                    acr_raft::RaftReplyMsg::RaftReply(ref_, acr_raft::RaftResult::ResState(raftnodert_st(rt)))
                );
                node_loop(rt)
            }
            acr_raft::RaftNodeMsg::NodeCompact(reply_to, ref_) => {
                let st1 = raft_compact_log(raftnodert_st(rt));
                send(
                    reply_to,
                    acr_raft::RaftReplyMsg::RaftReply(
                        ref_,
                        acr_raft::RaftResult::ResBool((raftnodestate_snapshot_index(st1) > 0))
                    )
                );
                node_loop(raftnodert_with_st(rt, st1))
            }
            acr_raft::RaftNodeMsg::NodeCrash => {
                node_down_loop(node_crash(rt))
            }
            acr_raft::RaftNodeMsg::NodeRestart => {
                node_loop(rt)
            }
            acr_raft::RaftNodeMsg::NodeTick => {
                node_loop(node_progress(old, node_tick(rt)))
            }
            acr_raft::RaftNodeMsg::NodeStop => {
                stop_ticker(rt)
            }
        }
    }

    /// Replica actor entry: start the private ticker, then run the event loop (no idle :after timers).
    // local
    // !caps: !actors
    fn node_start(rt: RaftNodeRt) -> Symbol {
        node_loop(raftnodert_with_ticker(rt, spawn(tick_loop, vec![self_()])))
    }

    /// Spawn every replica actor bound to the router and return the id -> pid map.
    // local
    // !caps: !actors
    fn spawn_nodes(id: i64, n: i64, router: Pid<RaftRouterMsg>, nodes: HashMap<i64, Pid<RaftNodeMsg>>) -> HashMap<i64, Pid<RaftNodeMsg>> {
        if (id >= n) {
            nodes
        } else {
            let rt = make_raftnodert(
                initial_state(id),
                n,
                router,
                Map::new(),
                -1,
                0,
                Map::new(),
                Map::new(),
                None,
                None,
                0,
                None
            );
            let p = spawn(node_start, vec![rt]);
            spawn_nodes(al_wrap((id + 1)), n, router, map_put(nodes, id, p))
        }
    }

    /// Return the partition label of one node id (default 0).
    // local
    fn node_group(groups: HashMap<i64, i64>, id: i64) -> i64 {
        al_map_get_or(groups, id, 0)
    }

    /// Return true when a node id is in range and currently alive.
    // local
    fn router_alive_p(rs: RaftRouterSt, id: i64) -> bool {
        if (id >= 0) {
            (if (id < raftrouterst_n(rs)) { al_map_get_or(raftrouterst_alive(rs), id, None) } else { None })
        } else {
            None
        }
    }

    /// Return true when two live nodes share a partition component.
    // local
    fn router_link_p(rs: RaftRouterSt, a: i64, b: i64) -> bool {
        if al_truthy(&(router_alive_p(rs, a))) {
            if al_truthy(&(router_alive_p(rs, b))) {
                (node_group(raftrouterst_groups(rs), a) == node_group(raftrouterst_groups(rs), b))
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Count live nodes carrying one partition label.
    // local
    fn live_in_group(rs: RaftRouterSt, id: i64, group: i64, acc: i64) -> i64 {
        if (id >= raftrouterst_n(rs)) {
            acc
        } else {
            live_in_group(rs, al_wrap((id + 1)), group, if (al_truthy(&(router_alive_p(rs, id))) && (node_group(raftrouterst_groups(rs), id) == group)) {
                al_wrap((acc + 1))
            } else {
                acc
            })
        }
    }

    /// Discovery: the highest-term live self-announced leader whose component holds a majority.
    // local
    fn router_best_leader(rs: RaftRouterSt, id: i64, best: i64, best_term: i64) -> i64 {
        if (id >= raftrouterst_n(rs)) {
            best
        } else {
            let term = al_map_get_or(raftrouterst_terms(rs), id, 0);
            if (al_truthy(&(router_alive_p(rs, id))) &&
                al_eq(al_map_get_or(raftrouterst_roles(rs), id, sym("follower")), sym("leader")) &&
                al_truthy(&(raft_majority(live_in_group(rs, 0, node_group(raftrouterst_groups(rs), id), 0), raftrouterst_n(rs)))) &&
                (term > best_term)) {
                router_best_leader(rs, al_wrap((id + 1)), id, term)
            } else {
                router_best_leader(rs, al_wrap((id + 1)), best, best_term)
            }
        }
    }

    /// Recompute and cache the discovered majority-backed leader id after topology/role changes.
    // local
    fn router_refresh_leader(rs: RaftRouterSt) -> RaftRouterSt {
        raftrouterst_with_cached_leader(rs, router_best_leader(rs, 0, -1, -1))
    }

    /// Deliver one RPC to a node when the link is currently up.
    // local
    // !caps: !actors
    fn router_deliver(rs: RaftRouterSt, from: i64, to: i64, rpc: RaftRpc) -> bool {
        if al_truthy(&(router_link_p(rs, from, to))) {
            send(raftrouterst_nodes(rs).get(to), acr_raft::RaftNodeMsg::NodeRpc(from, rpc));
            true
        } else {
            None
        }
    }

    /// Return true when a chaos period is enabled and divides the message counter.
    // local
    fn chaos_hit(every: i64, counter: i64) -> bool {
        ((every > 0) && (al_mod(counter, every) == 0))
    }

    /// Release a message held back for reordering (it is now delivered after a later message).
    // local
    // !caps: !actors
    fn release_held(rs: RaftRouterSt) -> RaftRouterSt {
        let held = raftrouterst_held(rs);
        if held.is_none() {
            rs
        } else {
            router_deliver(rs, raftrouterst_held_from(rs), raftrouterst_held_to(rs), held);
            raftrouterst_with_held(rs, None)
        }
    }

    /// Forward one peer RPC, applying partitions, liveness, and deterministic drop/dup/reorder chaos.
    /// Fast-paths the common zero-chaos case without modulo arithmetic or HAMT stat updates.
    // local
    // !caps: !actors
    fn router_forward(rs: RaftRouterSt, from: i64, to: i64, rpc: RaftRpc) -> RaftRouterSt {
        if (!(al_truthy(&(router_link_p(rs, from, to))))) {
            raftrouterst_with_stat_drop(rs, al_wrap((raftrouterst_stat_drop(rs) + 1)))
        } else if ((raftrouterst_drop_every(rs) == 0) &&
            (raftrouterst_dup_every(rs) == 0) &&
            (raftrouterst_reorder_every(rs) == 0) &&
            raftrouterst_held(rs).is_none()) {
            send(raftrouterst_nodes(rs).get(to), acr_raft::RaftNodeMsg::NodeRpc(from, rpc));
            raftrouterst_with_stat_fwd(
                raftrouterst_with_counter(rs, al_wrap((raftrouterst_counter(rs) + 1))),
                al_wrap((raftrouterst_stat_fwd(rs) + 1))
            )
        } else {
            let c = al_wrap((raftrouterst_counter(rs) + 1));
            let rs1 = raftrouterst_with_counter(rs, c);
            if al_truthy(&(chaos_hit(raftrouterst_drop_every(rs1), c))) {
                raftrouterst_with_stat_drop(rs1, al_wrap((raftrouterst_stat_drop(rs1) + 1)))
            } else if al_truthy(&(chaos_hit(raftrouterst_dup_every(rs1), c))) {
                router_deliver(rs1, from, to, rpc);
                router_deliver(rs1, from, to, rpc);
                release_held(raftrouterst_with_stat_dup(
                    raftrouterst_with_stat_fwd(rs1, al_wrap((raftrouterst_stat_fwd(rs1) + 1))),
                    al_wrap((raftrouterst_stat_dup(rs1) + 1))
                ))
            } else if (al_truthy(&(chaos_hit(raftrouterst_reorder_every(rs1), c))) &&
                raftrouterst_held(rs1).is_none()) {
                set_st(rs1, raftrouterst_with_stat_reord(al_wrap((raftrouterst_stat_reord(rs1) + 1))), raftrouterst_with_held_from(from), raftrouterst_with_held_to(to), raftrouterst_with_held(rpc))
            } else {
                router_deliver(rs1, from, to, rpc);
                release_held(raftrouterst_with_stat_fwd(rs1, al_wrap((raftrouterst_stat_fwd(rs1) + 1))))
            }
        }
    }

    /// Replace each listed in-range node's partition label.
    // local
    fn label_group(ids: Vec<i64>, label: i64, groups: HashMap<i64, i64>, n: i64) -> HashMap<i64, i64> {
        if ids.is_none() {
            groups
        } else {
            let id = head(ids);
            label_group(tail(ids), label, (if ((id >= 0) && (id < n)) { map_put(groups, id, label) } else { groups }), n)
        }
    }

    /// Set every node's partition label to one value.
    // local
    fn fill_groups(id: i64, n: i64, label: i64, groups: HashMap<i64, i64>) -> HashMap<i64, i64> {
        if (id >= n) {
            groups
        } else {
            fill_groups(al_wrap((id + 1)), n, label, map_put(groups, id, label))
        }
    }

    /// Stop every replica actor in an id list.
    // local
    // !caps: !actors
    fn stop_nodes(ids: Vec<i64>, nodes: HashMap<i64, Pid<RaftNodeMsg>>) -> bool {
        if ids.is_none() {
            true
        } else {
            send(nodes.get(head(ids)), acr_raft::RaftNodeMsg::NodeStop);
            stop_nodes(tail(ids), nodes)
        }
    }

    /// Forward a request to a node actor, or reply with the fallback result when it is absent.
    // local
    // !caps: !actors
    fn router_to_node(rs: RaftRouterSt, id: i64, msg: RaftNodeMsg, reply_to: Pid<RaftReplyMsg>, ref_: i64, fallback: RaftResult) -> bool {
        if ((id >= 0) && (id < raftrouterst_n(rs)) && raftrouterst_nodes(rs).contains_key(id)) {
            send(raftrouterst_nodes(rs).get(id), msg);
        } else {
            send(reply_to, acr_raft::RaftReplyMsg::RaftReply(ref_, fallback));
        }
        true
    }

    /// Transport router loop: blocks without timers, forwarding peer RPCs and serving controls.
    // local
    // !caps: !actors
    fn router_loop(rs: RaftRouterSt) -> Symbol {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_raft::RaftRouterMsg::RouterRpc(from, to, rpc) => {
                router_loop(router_forward(rs, from, to, rpc))
            }
            acr_raft::RaftRouterMsg::RouterRole(id, term, role) => {
                router_loop(router_refresh_leader(raftrouterst_with_roles(
                    raftrouterst_with_terms(rs, map_put(raftrouterst_terms(rs), id, term)),
                    map_put(raftrouterst_roles(rs), id, role)
                )))
            }
            acr_raft::RaftRouterMsg::RouterAttach(nodes) => {
                router_loop(raftrouterst_with_nodes(rs, nodes))
            }
            acr_raft::RaftRouterMsg::RouterNewRef(reply_to) => {
                send(reply_to, acr_raft::RaftReplyMsg::RaftRefReply(raftrouterst_next_ref(rs)));
                router_loop(raftrouterst_with_next_ref(rs, al_wrap((raftrouterst_next_ref(rs) + 1))))
            }
            acr_raft::RaftRouterMsg::RouterClient(reply_to, ref_, target, req) => {
                let tgt = (if (target >= 0) { target } else { raftrouterst_cached_leader(rs) });
                if al_truthy(&(router_alive_p(rs, tgt))) {
                    router_to_node(rs, tgt, acr_raft::RaftNodeMsg::NodeClient(reply_to, ref_, req), reply_to, ref_, acr_raft::RaftResult::ResNotLeader(-1));
                } else {
                    send(reply_to, acr_raft::RaftReplyMsg::RaftReply(ref_, acr_raft::RaftResult::ResNotLeader(-1)));
                    true;
                }
                router_loop(rs)
            }
            acr_raft::RaftRouterMsg::RouterInspect(reply_to, ref_, id) => {
                router_to_node(rs, id, acr_raft::RaftNodeMsg::NodeInspect(reply_to, ref_), reply_to, ref_, acr_raft::RaftResult::ResState(None));
                router_loop(rs)
            }
            acr_raft::RaftRouterMsg::RouterLeader(reply_to, ref_) => {
                send(
                    reply_to,
                    acr_raft::RaftReplyMsg::RaftReply(
                        ref_,
                        acr_raft::RaftResult::ResLeader(raftrouterst_cached_leader(rs))
                    )
                );
                router_loop(rs)
            }
            acr_raft::RaftRouterMsg::RouterPartition(reply_to, ref_, a, b) => {
                let n = raftrouterst_n(rs);
                let g = label_group(b, 1, label_group(a, 0, fill_groups(0, n, 2, Map::new()), n), n);
                send(reply_to, acr_raft::RaftReplyMsg::RaftReply(ref_, acr_raft::RaftResult::ResBool(true)));
                router_loop(router_refresh_leader(raftrouterst_with_groups(rs, g)))
            }
            acr_raft::RaftRouterMsg::RouterHeal(reply_to, ref_) => {
                send(reply_to, acr_raft::RaftReplyMsg::RaftReply(ref_, acr_raft::RaftResult::ResBool(true)));
                router_loop(router_refresh_leader(raftrouterst_with_groups(rs, fill_groups(0, raftrouterst_n(rs), 0, Map::new()))))
            }
            acr_raft::RaftRouterMsg::RouterAlive(reply_to, ref_, id, alive) => {
                if ((id >= 0) && (id < raftrouterst_n(rs)) && raftrouterst_nodes(rs).contains_key(id)) {
                    send(
                        raftrouterst_nodes(rs).get(id),
                        if al_truthy(&(alive)) {
                            acr_raft::RaftNodeMsg::NodeRestart
                        } else {
                            acr_raft::RaftNodeMsg::NodeCrash
                        }
                    );
                    send(reply_to, acr_raft::RaftReplyMsg::RaftReply(ref_, acr_raft::RaftResult::ResBool(true)));
                    router_loop(router_refresh_leader(raftrouterst_with_alive(rs, map_put(raftrouterst_alive(rs), id, alive))))
                } else {
                    send(reply_to, acr_raft::RaftReplyMsg::RaftReply(ref_, acr_raft::RaftResult::ResBool(None)));
                    router_loop(rs)
                }
            }
            acr_raft::RaftRouterMsg::RouterSnapshot(reply_to, ref_) => {
                let lid = raftrouterst_cached_leader(rs);
                router_to_node(rs, lid, acr_raft::RaftNodeMsg::NodeCompact(reply_to, ref_), reply_to, ref_, acr_raft::RaftResult::ResBool(None));
                router_loop(rs)
            }
            acr_raft::RaftRouterMsg::RouterChaos(reply_to, ref_, drop_every, dup_every, reorder_every) => {
                let rs1 = set_st(rs, raftrouterst_with_drop_every(drop_every), raftrouterst_with_dup_every(dup_every), raftrouterst_with_reorder_every(reorder_every));
                let rs2 = (if (reorder_every > 0) { rs1 } else { release_held(rs1) });
                send(reply_to, acr_raft::RaftReplyMsg::RaftReply(ref_, acr_raft::RaftResult::ResBool(true)));
                router_loop(rs2)
            }
            acr_raft::RaftRouterMsg::RouterStats(reply_to, ref_) => {
                send(
                    reply_to,
                    acr_raft::RaftReplyMsg::RaftReply(
                        ref_,
                        acr_raft::RaftResult::ResStats(
                            raftrouterst_stat_fwd(rs),
                            raftrouterst_stat_drop(rs),
                            raftrouterst_stat_dup(rs),
                            raftrouterst_stat_reord(rs)
                        )
                    )
                );
                router_loop(rs)
            }
            acr_raft::RaftRouterMsg::RouterStop(reply_to, ref_) => {
                stop_nodes(map_keys(raftrouterst_nodes(rs)), raftrouterst_nodes(rs));
                send(reply_to, acr_raft::RaftReplyMsg::RaftReply(ref_, acr_raft::RaftResult::ResBool(true)));
                sym("stopped")
            }
        }
    }

    /// Build the initial router state with every node alive in one component.
    // local
    fn initial_router_st(n: i64) -> RaftRouterSt {
        make_raftrouterst(
            n,
            Map::new(),
            fill_groups(0, n, 0, Map::new()),
            alive_all(0, n, Map::new()),
            Map::new(),
            Map::new(),
            -1,
            1,
            0,
            0,
            0,
            0,
            -1,
            -1,
            None,
            0,
            0,
            0,
            0
        )
    }

    /// Mark node ids [id, n) alive.
    // local
    fn alive_all(id: i64, n: i64, acc: HashMap<i64, bool>) -> HashMap<i64, bool> {
        if (id >= n) {
            acc
        } else {
            alive_all(al_wrap((id + 1)), n, map_put(acc, id, true))
        }
    }

    /// Allocate a fresh cluster-unique request reference (-1 when the router is unreachable).
    /// A late RaftRefReply from an earlier timed-out allocation is still unique, so it is safe to use.
    // local
    // !caps: !actors
    fn new_ref(cluster: RaftCluster) -> i64 {
        send(raftcluster_router(cluster), acr_raft::RaftRouterMsg::RouterNewRef(self_()));
        let __xar_msg = recv_timeout(2000); // recv-match
        match __xar_msg {
            None => {
                -1
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_raft::RaftReplyMsg::RaftRefReply(r) => {
                        r
                    }
                }
            }
        }
    }

    /// Discard queued replies to older (timed-out) requests so they never answer a later call.
    // local
    // !caps: !actors
    fn drain_stale(ref_: i64) -> bool {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                true
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_raft::RaftReplyMsg::RaftReply(r, _) if (r < ref_) => {
                        drain_stale(ref_)
                    }
                    _ => None
                }
            }
        }
    }

    /// Wait at most timeout-ms for the reply carrying exactly ref; nil on timeout.
    // local
    // !caps: !actors
    fn await_reply(ref_: i64, timeout_ms: i64) -> Option<RaftResult> {
        let ms = (if (timeout_ms > 0) { timeout_ms } else { 0 });
        let __xar_msg = recv_timeout(ms); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_raft::RaftReplyMsg::RaftReply(r, res) if (r == ref_) => {
                        res
                    }
                    _ => None
                }
            }
        }
    }

    /// Send one correlated control request to the router and await its typed result.
    // local
    // !caps: !actors
    fn router_call(cluster: RaftCluster, ref_: i64, msg: RaftRouterMsg, timeout_ms: i64) -> Option<RaftResult> {
        if (ref_ < 0) {
            None
        } else {
            drain_stale(ref_);
            send(raftcluster_router(cluster), msg);
            await_reply(ref_, timeout_ms)
        }
    }

    /// Sleep for ms milliseconds without consuming any mailbox message.
    // local
    // !caps: !actors
    fn sleep_ms(ms: i64) -> bool {
        let __xar_msg = recv_timeout(ms); // recv-match
        match __xar_msg {
            None => {
                true
            }
            Some(__xar_m) => {
                            None
            }
        }
    }

    /// Route one client request (target -1 = discovered leader) with a strict per-attempt deadline;
    /// untargeted calls retry redirects while budget remains.
    // local
    // !caps: !actors
    fn client_call(cluster: RaftCluster, target: i64, req: RaftClientReq, budget: i64) -> Option<RaftResult> {
        let ref_ = new_ref(cluster);
        if (ref_ < 0) {
            None
        } else {
            drain_stale(ref_);
            send(raftcluster_router(cluster), acr_raft::RaftRouterMsg::RouterClient(self_(), ref_, target, req));
            let res = await_reply(ref_, budget);
            if res.is_none() {
                None
            } else if ((target < 0) &&
                (budget > 20) &&
                al_truthy(&({
                    match res {
                        acr_raft::RaftResult::ResNotLeader(_) => {
                            true
                        }
                        _ => {
                            None
                        }
                    }
                }))) {
                sleep_ms(15);
                client_call(cluster, target, req, al_wrap((budget - 20)))
            } else {
                res
            }
        }
    }

    /// Extract a boolean outcome; any other result or a timeout is nil (not acknowledged).
    // local
    fn result_bool(res: Option<RaftResult>) -> bool {
        if res.is_none() {
            None
        } else {
            match res {
                acr_raft::RaftResult::ResBool(ok) => {
                    ok
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Extract a read value; redirects, timeouts and other results are nil.
    // local
    fn result_val(res: Option<RaftResult>) -> Option<String> {
        if res.is_none() {
            None
        } else {
            match res {
                acr_raft::RaftResult::ResVal(v) => {
                    v
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Start n autonomous replicas plus the router and wait (up to 3 s) for an elected leader.
    // !caps: !actors
    pub fn raft_cluster_start(n: i64) -> RaftCluster {
        if (n <= 0) {
            panic!("{}", "raft-cluster-start: n must be positive");
        } else {
            let router = spawn(router_loop, vec![initial_router_st(n)]);
            let nodes = spawn_nodes(0, n, router, Map::new());
            let cluster = make_raftcluster(n, router);
            send(router, acr_raft::RaftRouterMsg::RouterAttach(nodes));
            raft_await_leader(cluster, 3000);
            cluster
        }
    }

    /// Linearizable put via the discovered leader; nil means not acknowledged within timeout-ms.
    // !caps: !actors
    pub fn raft_kv_put(cluster: RaftCluster, key: String, val: String, timeout_ms: i64) -> bool {
        result_bool(client_call(cluster, -1, acr_raft::RaftClientReq::ClientWrite(vec![sym("put"), key, val, ""]), timeout_ms))
    }

    /// Put submitted directly to one replica (fails on followers, stale or minority leaders).
    // !caps: !actors
    pub fn raft_kv_put_on(cluster: RaftCluster, node_id: i64, key: String, val: String, timeout_ms: i64) -> bool {
        result_bool(client_call(cluster, node_id, acr_raft::RaftClientReq::ClientWrite(vec![sym("put"), key, val, ""]), timeout_ms))
    }

    /// Linearizable ReadIndex get via the discovered leader (nil when absent or unavailable).
    // !caps: !actors
    pub fn raft_kv_get(cluster: RaftCluster, key: String, timeout_ms: i64) -> Option<String> {
        result_val(client_call(cluster, -1, acr_raft::RaftClientReq::ClientRead(key), timeout_ms))
    }

    /// ReadIndex get on one replica (nil on followers, partitioned or not-yet-ready leaders).
    // !caps: !actors
    pub fn raft_kv_get_on(cluster: RaftCluster, node_id: i64, key: String, timeout_ms: i64) -> Option<String> {
        result_val(client_call(cluster, node_id, acr_raft::RaftClientReq::ClientRead(key), timeout_ms))
    }

    /// Replicated delete via the discovered leader.
    // !caps: !actors
    pub fn raft_kv_del(cluster: RaftCluster, key: String, timeout_ms: i64) -> bool {
        result_bool(client_call(cluster, -1, acr_raft::RaftClientReq::ClientWrite(vec![sym("del"), key, "", ""]), timeout_ms))
    }

    /// Replicated delete submitted directly to one replica.
    // !caps: !actors
    pub fn raft_kv_del_on(cluster: RaftCluster, node_id: i64, key: String, timeout_ms: i64) -> bool {
        result_bool(client_call(cluster, node_id, acr_raft::RaftClientReq::ClientWrite(vec![sym("del"), key, "", ""]), timeout_ms))
    }

    /// Atomic compare-and-set through the replicated log (t only when committed and matched).
    // !caps: !actors
    pub fn raft_kv_cas(cluster: RaftCluster, key: String, expected: String, new_val: String, timeout_ms: i64) -> bool {
        result_bool(client_call(cluster, -1, acr_raft::RaftClientReq::ClientWrite(vec![sym("cas"), key, expected, new_val]), timeout_ms))
    }

    /// Atomic compare-and-set submitted directly to one replica.
    // !caps: !actors
    pub fn raft_kv_cas_on(cluster: RaftCluster, node_id: i64, key: String, expected: String, new_val: String, timeout_ms: i64) -> bool {
        result_bool(client_call(cluster, node_id, acr_raft::RaftClientReq::ClientWrite(vec![sym("cas"), key, expected, new_val]), timeout_ms))
    }

    /// Split the transport into group-a, group-b, and a third group of all unlisted nodes.
    // !caps: !actors
    pub fn raft_partition(cluster: RaftCluster, group_a: Vec<i64>, group_b: Vec<i64>) -> bool {
        result_bool(rcall(cluster, routerpartition, group_a, group_b))
    }

    /// Restore full transport connectivity.
    // !caps: !actors
    pub fn raft_heal(cluster: RaftCluster) -> bool {
        result_bool(rcall(cluster, routerheal))
    }

    /// Crash one replica: it stops participating but keeps persistent state for restart.
    // !caps: !actors
    pub fn raft_kill_node(cluster: RaftCluster, id: i64) -> bool {
        result_bool(rcall(cluster, routeralive, id, None))
    }

    /// Restart one replica; it catches up from AppendEntries or an InstallSnapshot.
    // !caps: !actors
    pub fn raft_restart_node(cluster: RaftCluster, id: i64) -> bool {
        result_bool(rcall(cluster, routeralive, id, true))
    }

    /// Enable deterministic transport chaos: drop, duplicate, or reorder every k-th peer RPC (0 = off).
    // !caps: !actors
    pub fn raft_set_chaos(cluster: RaftCluster, drop_every: i64, dup_every: i64, reorder_every: i64) -> bool {
        result_bool(rcall(cluster, routerchaos, drop_every, dup_every, reorder_every))
    }

    /// Return #(forwarded dropped duplicated reordered) peer RPC counters, or nil on timeout.
    // !caps: !actors
    pub fn raft_chaos_stats(cluster: RaftCluster) -> Option<(i64, i64, i64, i64)> {
        rcall_as(cluster, routerstats, None, None, acr_raft::RaftResult::ResStats(f, d, u, r), vec![f, d, u, r])
    }

    /// Return the discovered majority-backed leader id, or -1 while none is known.
    // !caps: !actors
    pub fn raft_leader(cluster: RaftCluster) -> i64 {
        rcall_as(cluster, routerleader, None, -1, acr_raft::RaftResult::ResLeader(id), id)
    }

    /// Poll for a majority-backed leader for up to timeout-ms, returning its id or -1.
    // !caps: !actors
    pub fn raft_await_leader(cluster: RaftCluster, timeout_ms: i64) -> i64 {
        let lid = raft_leader(cluster);
        if ((lid >= 0) || (timeout_ms <= 0)) {
            lid
        } else {
            sleep_ms(10);
            raft_await_leader(cluster, al_wrap((timeout_ms - 10)))
        }
    }

    /// Return a snapshot of one replica's Raft state (alive is nil while crashed), or nil.
    // !caps: !actors
    pub fn raft_node_state(cluster: RaftCluster, id: i64) -> Option<RaftNodeState> {
        rcall_as(cluster, routerinspect, id(), None, acr_raft::RaftResult::ResState(st), st)
    }

    /// Compact the discovered leader at lastApplied; lagging peers then receive InstallSnapshot.
    // !caps: !actors
    pub fn raft_snapshot(cluster: RaftCluster) -> bool {
        result_bool(rcall(cluster, routersnapshot))
    }

    /// Stop the router and every replica actor.
    // !caps: !actors
    pub fn raft_cluster_stop(cluster: RaftCluster) -> bool {
        result_bool(rcall(cluster, routerstop))
    }

}

