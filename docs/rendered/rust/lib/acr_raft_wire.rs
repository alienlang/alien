// [Alien pure view (rust) | 36 fns, 1 structs | 0 effectful]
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
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_raft_wire {
    // export: packedappend, pack-append, packed-from, packed-to, packed-term, packed-ok, packed-match, packed-round, fastputappend, make-fastputappend, fastputappend-a, fastputappend-b, fastputappend-c, fastputappend-key, fastputappend-val, pack-put-append, fpa-from, fpa-to, fpa-term, fpa-prev, fpa-round, fpa-commit, fpa-prev-term, alive-bit-p, alive-mask-all, alive-mask-set, alive-all, apply-command-res, config-cmd-p, apply-cfg-cmd, count-replicated-voters, init-leader-maps-voters, count-votes-voters, count-acked-voters, tick-ms, max-batch, compact-threshold, min-election-ticks, min-election-ticks-for, election-stagger-for, election-ticks-calc, node-group, chaos-hit, fill-groups-ids

    use acr_raft_store as rs;

    /// Two immediate fixnums use ACR's inline pair transport without a wire encode or decode.
    pub type PackedAppend = (i64, i64);

    /// Flat single-entry 'put AppendEntries message shared unchanged across leader -> router -> follower hops.
    pub struct FastPutAppend {
        pub a: i64,
        pub b: i64,
        pub c: i64,
        pub key: String,
        pub val: String,
    }

    pub fn make_fastputappend(a: i64, b: i64, c: i64, key: String, val: String) -> FastPutAppend {
        FastPutAppend { a, b, c, key, val }
    }

    /// Encode [term:39 | destination:10 | source:10 | ok:1] and [match:29 | round:29].
    /// A field outside its unsigned range selects the regular, full-width RPC instead.
    pub fn pack_append(from: i64, to: i64, term: i64, ok: bool, idx: i64, round: i64) -> Option<PackedAppend> {
        if ((from >= 0) &&
            (from < 1024) &&
            (to >= 0) &&
            (to < 1024) &&
            (term >= 0) &&
            (term < 549755813888) &&
            (idx >= 0) &&
            (idx < 536870912) &&
            (round >= 0) &&
            (round < 536870912)) {
            cons(
                (al_wrap((term << 21)) | (al_wrap((to << 11)) | (al_wrap((from << 1)) | (if al_truthy(&(ok)) { 1 } else { 0 })))),
                (al_wrap((idx << 29)) | round)
            )
        } else {
            None
        }
    }

    /// Pack a single-entry current-term 'put AppendEntries (entry index = prev + 1, entry term = term), or nil if out of range.
    pub fn pack_put_append(from: i64, to: i64, term: i64, prev: i64, prev_term: i64, leader_commit: i64, round: i64, key: String, val: String) -> Option<FastPutAppend> {
        if ((from >= 0) &&
            (from < 1024) &&
            (to >= 0) &&
            (to < 1024) &&
            (term >= 0) &&
            (term < 549755813888) &&
            (prev >= 0) &&
            (prev < 536870912) &&
            (round >= 0) &&
            (round < 536870912) &&
            (leader_commit >= 0) &&
            (leader_commit < 536870912) &&
            (prev_term >= 0) &&
            (prev_term < 536870912)) {
            make_fastputappend(
                (al_wrap((term << 20)) | (al_wrap((to << 10)) | from)),
                (al_wrap((prev << 29)) | round),
                (al_wrap((leader_commit << 29)) | prev_term),
                key,
                val
            )
        } else {
            None
        }
    }

    /// Recover source replica id from FastPutAppend word a.
    pub fn fpa_from(a: i64) -> i64 {
        (a & 1023)
    }

    /// Recover destination replica id from FastPutAppend word a.
    pub fn fpa_to(a: i64) -> i64 {
        ((a >> 10) & 1023)
    }

    /// Recover leader term (also the single entry's term) from FastPutAppend word a.
    pub fn fpa_term(a: i64) -> i64 {
        (a >> 20)
    }

    /// Recover prev-index (the single entry's index is prev + 1) from FastPutAppend word b.
    pub fn fpa_prev(b: i64) -> i64 {
        (b >> 29)
    }

    /// Recover leader heartbeat round from FastPutAppend word b.
    pub fn fpa_round(b: i64) -> i64 {
        (b & 536870911)
    }

    /// Recover leader commit-index from FastPutAppend word c.
    pub fn fpa_commit(c: i64) -> i64 {
        (c >> 29)
    }

    /// Recover prev-term from FastPutAppend word c.
    pub fn fpa_prev_term(c: i64) -> i64 {
        (c & 536870911)
    }

    /// True when node id is in [0, 59] and its bit is set in alive-mask.
    pub fn alive_bit_p(mask: i64, id: i64) -> bool {
        ((id >= 0) && ((id < 59) && (!((mask & al_wrap((1 << (id & 63)))) == 0))))
    }

    /// Build a bitmask with bits [0, min(n, 59)) set for initial live dense node ids.
    pub fn alive_mask_all(n: i64) -> i64 {
        let k = (if (n > 59) { 59 } else { (if (n < 0) { 0 } else { n }) });
        al_wrap((al_wrap((1 << (k & 63))) - 1))
    }

    /// Update bit id in alive-mask when id is in [0, 59].
    pub fn alive_mask_set(mask: i64, id: i64, alive: bool) -> i64 {
        if ((id < 0) || (id >= 59)) {
            mask
        } else {
            let bit = al_wrap((1 << (id & 63)));
            if al_truthy(&(alive)) {
                (mask | bit)
            } else {
                (mask & (bit ^ -1))
            }
        }
    }

    /// Recover the original follower id for the leader's per-peer progress table.
    pub fn packed_from(word: i64) -> i64 {
        ((word >> 1) & 1023)
    }

    /// Recover the destination id so the router can enforce topology and chaos.
    pub fn packed_to(word: i64) -> i64 {
        ((word >> 11) & 1023)
    }

    /// Recover the full packed term so stale replies cannot advance commit.
    pub fn packed_term(word: i64) -> i64 {
        (word >> 21)
    }

    /// Recover the acceptance flag; failed replies drive replication backoff.
    pub fn packed_ok(word: i64) -> bool {
        ((word & 1) == 1)
    }

    /// Recover the follower's acknowledged or hinted index.
    pub fn packed_match(word: i64) -> i64 {
        (word >> 29)
    }

    /// Recover the round for quorum-confirmed leader contact and ReadIndex.
    pub fn packed_round(word: i64) -> i64 {
        (word & 536870911)
    }

    /// Logical clock period in milliseconds: one heartbeat per tick on leaders.
    pub fn tick_ms() -> i64 {
        25
    }

    /// Maximum number of entries shipped in one AppendEntries RPC.
    pub fn max_batch() -> i64 {
        128
    }

    /// Applied entries retained past the snapshot before automatic compaction triggers.
    pub fn compact_threshold() -> i64 {
        256
    }

    /// Minimum election timeout in ticks (Ongaro §4.2.3 leader-lease guard against disrupted/removed servers).
    pub fn min_election_ticks() -> i64 {
        6
    }

    /// Disk-backed persistent replicas need wider election timeouts (250 ms) and stagger (100 ms) so
    /// multi-fsync meta/WAL writes do not trigger spurious step-downs or even-quorum split-vote livelocks.
    pub fn min_election_ticks_for(has_store: bool) -> i64 {
        if al_truthy(&(has_store)) {
            10
        } else {
            6
        }
    }

    /// Per-slot election stagger in ticks (100 ms persistent so meta fsync beats the next voter, 50 ms in-memory).
    pub fn election_stagger_for(has_store: bool) -> i64 {
        if al_truthy(&(has_store)) {
            4
        } else {
            2
        }
    }

    /// Return the partition label of one node id (default 0).
    pub fn node_group(groups: HashMap<i64, i64>, id: i64) -> i64 {
        al_map_get_or(groups, id, 0)
    }

    /// Return true when a chaos period is enabled and divides the message counter.
    pub fn chaos_hit(every: i64, counter: i64) -> bool {
        ((every > 0) && (al_mod(counter, every) == 0))
    }

    /// Set every node in ids to one partition label.
    pub fn fill_groups_ids(ids: Vec<i64>, label: i64, groups: HashMap<i64, i64>) -> HashMap<i64, i64> {
        if ids.is_none() {
            groups
        } else {
            fill_groups_ids(tail(ids), label, map_put(groups, head(ids), label))
        }
    }

    /// Mark node ids [id, n) alive in a liveness map.
    pub fn alive_all(id: i64, n: i64, acc: HashMap<i64, bool>) -> HashMap<i64, bool> {
        if (id >= n) {
            acc
        } else {
            alive_all(al_wrap((id + 1)), n, map_put(acc, id, true))
        }
    }

    /// Deterministic, staggered election timeout in ticks that shifts order across terms (wrap-safe).
    pub fn election_ticks_calc(id: i64, term: i64, n: i64, has_store: bool) -> i64 {
        let slots = (if (n > 0) { n } else { 1 });
        let r0 = al_mod((id & 1152921504606846975), slots);
        let r1 = al_mod((term & 1152921504606846975), slots);
        al_wrap((min_election_ticks_for(has_store) + al_wrap((election_stagger_for(has_store) * al_mod(al_wrap((r0 + al_wrap((3 * r1)))), slots)))))
    }

    /// Apply one replicated key/value command atomically, returning updated map and CAS status.
    pub fn apply_command_res(kv: HashMap<String, String>, cmd: (Symbol, String, String, String)) -> (HashMap<String, String>, bool) {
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

    /// True when command cmd is a Raft §6 membership configuration entry.
    pub fn config_cmd_p(cmd: (Symbol, String, String, String)) -> bool {
        let tag = al_at(cmd, 0);
        (al_eq(tag, sym("cfg-add")) || al_eq(tag, sym("cfg-rem")))
    }

    /// Apply one config entry to voter list vs.
    pub fn apply_cfg_cmd(vs: Vec<i64>, cmd: (Symbol, String, String, String)) -> Vec<i64> {
        let tag = al_at(cmd, 0);
        let nid = rs::parse_node_id(al_at(cmd, 1));
        if (nid < 0) {
            vs
        } else if al_eq(tag, sym("cfg-add")) {
            rs::voters_add(vs, nid)
        } else if al_eq(tag, sym("cfg-rem")) {
            rs::voters_rem(vs, nid)
        } else {
            vs
        }
    }

    /// Count voters in vs whose match-index is at least idx (leader counts itself only if in vs).
    pub fn count_replicated_voters(vs: Vec<i64>, idx: i64, leader_id: i64, leader_last: i64, match_map: HashMap<i64, i64>, acc: i64) -> i64 {
        if vs.is_none() {
            acc
        } else {
            let id = head(vs);
            let mi = (if (id == leader_id) { leader_last } else { al_map_get_or(match_map, id, 0) });
            count_replicated_voters(tail(vs), idx, leader_id, leader_last, match_map, (if (mi >= idx) { al_wrap((acc + 1)) } else { acc }))
        }
    }

    /// Initialize leader next-index and match-index maps for every voter in vs.
    pub fn init_leader_maps_voters(vs: Vec<i64>, next_val: i64, ni: HashMap<i64, i64>, mi: HashMap<i64, i64>) -> (HashMap<i64, i64>, HashMap<i64, i64>) {
        if vs.is_none() {
            cons(ni, mi)
        } else {
            init_leader_maps_voters(tail(vs), next_val, map_put(ni, head(vs), next_val), map_put(mi, head(vs), 0))
        }
    }

    /// Count votes granted by members of vs.
    pub fn count_votes_voters(vs: Vec<i64>, votes: HashMap<i64, bool>, acc: i64) -> i64 {
        if vs.is_none() {
            acc
        } else {
            count_votes_voters(tail(vs), votes, (if al_truthy(&(al_map_get_or(votes, head(vs), None))) { al_wrap((acc + 1)) } else { acc }))
        }
    }

    /// Count voters in vs (self included if in vs) that acknowledged a heartbeat round >= round.
    pub fn count_acked_voters(vs: Vec<i64>, self_id: i64, acked: HashMap<i64, i64>, round: i64, acc: i64) -> i64 {
        if vs.is_none() {
            acc
        } else {
            let id = head(vs);
            count_acked_voters(tail(vs), self_id, acked, round, if ((id == self_id) || (al_map_get_or(acked, id, 0) >= round)) {
                al_wrap((acc + 1))
            } else {
                acc
            })
        }
    }

}

