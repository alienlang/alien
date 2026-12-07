// [Alien pure view (rust) | 16 fns, 0 structs | 0 effectful]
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
    // export: packedappend, pack-append, packed-from, packed-to, packed-term, packed-ok, packed-match, packed-round, tick-ms, max-batch, compact-threshold, min-election-ticks, min-election-ticks-for, election-stagger-for, node-group, chaos-hit, fill-groups-ids

    /// Two immediate fixnums use ACR's inline pair transport without a wire encode or decode.
    pub type PackedAppend = (i64, i64);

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

}

