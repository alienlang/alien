// [Alien pure view (rust) | 38 fns, 3 structs | 24 effectful]
// effects: spawn=1
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_ets {
    // export: etstable, etsshardcmd, etsshardreply, ets-new, ets-put, ets-get, ets-has, ets-del, ets-get-many, ets-put-many, ets-update-counter, ets-size, ets-keys, ets-delete-table

    /// Reply messages sent from a shard actor back to the calling actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum EtsShardReply {
        EtsReplyOk(i64),
        EtsReplyVal(i64, Option<String>),
        EtsReplyBool(i64, bool),
        EtsReplyInt(i64, i64),
        EtsReplyKeys(i64, Vec<String>),
        EtsReplyMany(i64, Vec<(String, String)>),
        EtsReplyErr(i64, Symbol),
    }

    /// Command messages accepted by each ETS shard actor; deadline is an absolute sys-time-ns (0 = none).
    #[derive(Debug, Clone, PartialEq)]
    pub enum EtsShardCmd {
        EtsCmdPut(String, String, Pid<EtsShardReply>, i64, i64),
        EtsCmdGet(String, Pid<EtsShardReply>, i64, i64),
        EtsCmdHas(String, Pid<EtsShardReply>, i64, i64),
        EtsCmdDel(String, Pid<EtsShardReply>, i64, i64),
        EtsCmdUpdateCounter(String, i64, Pid<EtsShardReply>, i64, i64),
        EtsCmdSize(Pid<EtsShardReply>, i64, i64),
        EtsCmdKeys(Pid<EtsShardReply>, i64, i64),
        EtsCmdGetMany(Vec<String>, Pid<EtsShardReply>, i64, i64),
        EtsCmdPutMany(Vec<(String, String)>, Pid<EtsShardReply>, i64, i64),
        EtsCmdStop,
    }

    /// Sharded ETS table handle holding the list of typed shard actor pids.
    pub struct EtsTable {
        pub shards: Vec<Pid<EtsShardCmd>>,
        pub n_shards: i64,
    }

    pub fn make_etstable(shards: Vec<Pid<EtsShardCmd>>, n_shards: i64) -> EtsTable {
        EtsTable { shards, n_shards }
    }

    /// Accumulate a DJB2-style hash one byte at a time for string keys.
    // local
    fn hash_bytes_loop(s: String, i: i64, n: i64, h: i64) -> i64 {
        if (i >= n) {
            h
        } else {
            hash_bytes_loop(s, al_wrap((i + 1)), n, (al_wrap((al_wrap((al_wrap((h << 5)) + h)) + al_at(s, i))) & 2147483647))
        }
    }

    /// Deterministic non-negative shard index for a string key.
    // local
    fn ets_hash_key(key: String, n_shards: i64) -> i64 {
        al_mod(hash_bytes_loop(key, 0, key.len(), 5381), n_shards)
    }

    /// Largest 61-bit fixnum; counters never leave the fixnum range so shard arithmetic cannot trap.
    // local
    fn ets_fx_max() -> i64 {
        1152921504606846975
    }

    /// Smallest 61-bit fixnum.
    // local
    fn ets_fx_min() -> i64 {
        -1152921504606846976
    }

    /// Accumulate a decimal magnitude with fixnum-only arithmetic, checking acc*10+d <= max before each step;
    /// nil on a non-digit byte or when the magnitude would exceed the largest fixnum.
    // local
    fn ets_parse_digits(s: String, i: i64, n: i64, acc: i64) -> Option<i64> {
        if (i >= n) {
            acc
        } else {
            let b = al_at(s, i);
            if ((b < 48) || (b > 57)) {
                None
            } else {
                let d = al_wrap((b - 48));
                if (acc > al_wrap(al_div(al_wrap((ets_fx_max() - d)), 10))) {
                    None
                } else {
                    ets_parse_digits(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + d)))
                }
            }
        }
    }

    /// Parse an optionally negative decimal string into a fixnum; nil when malformed or out of fixnum range.
    /// The one magnitude above the largest fixnum, the smallest fixnum itself, is matched exactly.
    // local
    fn ets_parse_fixnum(s: String) -> Option<i64> {
        let n = s.len();
        let neg = ((n > 0) && (al_at(s, 0) == 45));
        let start = (if al_truthy(neg) { 1 } else { 0 });
        if (start >= n) {
            None
        } else if (s == "-1152921504606846976") {
            ets_fx_min()
        } else {
            let mag = ets_parse_digits(s, start, n, 0);
            if mag.is_none() {
                None
            } else if al_truthy(neg) {
                al_wrap((0 - mag))
            } else {
                mag
            }
        }
    }

    /// Add delta to the counter text, returning the new fixnum or a failure symbol ('badarg / 'overflow);
    /// the range check runs before the addition so fixnum arithmetic never wraps.
    // local
    fn ets_counter_add(cur_text: Option<String>, delta: i64) -> AlienVal<(i64, Symbol)> {
        let cur = (if cur_text.is_none() { 0 } else { ets_parse_fixnum(cur_text) });
        if cur.is_none() {
            sym("badarg")
        } else if ((delta > 0) && (cur > al_wrap((ets_fx_max() - delta)))) {
            sym("overflow")
        } else if ((delta < 0) && (cur < al_wrap((ets_fx_min() - delta)))) {
            sym("overflow")
        } else {
            al_wrap((cur + delta))
        }
    }

    /// True when a request deadline has passed, so the shard drops it without applying it.
    // local
    // !caps: !io
    fn ets_expired_p(deadline: i64) -> bool {
        ((deadline > 0) && (sys_time_ns() > deadline))
    }

    /// Collect only present keys without a separate membership probe.
    // local
    fn ets_read_entries(data: HashMap<String, String>, keys: Vec<String>, acc: Vec<(String, String)>) -> Vec<(String, String)> {
        if keys.is_none() {
            acc
        } else {
            let key = head(keys);
            let value = al_map_get_or(data, key, None);
            ets_read_entries(data, tail(keys), (if value.is_none() { acc } else { cons(cons(key, value), acc) }))
        }
    }

    /// Apply writes in list order so later duplicate keys win.
    // local
    fn ets_write_entries(data: HashMap<String, String>, entries: Vec<(String, String)>) -> HashMap<String, String> {
        if entries.is_none() {
            data
        } else {
            let entry = head(entries);
            ets_write_entries(map_put(data, head(entry), tail(entry)), tail(entries))
        }
    }

    /// Shard actor recv-match TCO loop managing one partition of the key-value table.
    // local
    // !caps: (!io !actors)
    fn ets_shard_loop(data: HashMap<String, String>) -> Symbol {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_ets::EtsShardCmd::EtsCmdPut(key, val, from, ref_, dl) => {
                if al_truthy(ets_expired_p(dl)) {
                    ets_shard_loop(data)
                } else {
                    send(from, acr_ets::EtsShardReply::EtsReplyOk(ref_));
                    ets_shard_loop(map_put(data, key, val))
                }
            }
            acr_ets::EtsShardCmd::EtsCmdGet(key, from, ref_, dl) => {
                if al_truthy(ets_expired_p(dl)) {
                    None;
                } else {
                    send(from, acr_ets::EtsShardReply::EtsReplyVal(ref_, al_map_get_or(data, key, None)));
                }
                ets_shard_loop(data)
            }
            acr_ets::EtsShardCmd::EtsCmdHas(key, from, ref_, dl) => {
                if al_truthy(ets_expired_p(dl)) {
                    None;
                } else {
                    send(from, acr_ets::EtsShardReply::EtsReplyBool(ref_, data.contains_key(key)));
                }
                ets_shard_loop(data)
            }
            acr_ets::EtsShardCmd::EtsCmdDel(key, from, ref_, dl) => {
                if al_truthy(ets_expired_p(dl)) {
                    ets_shard_loop(data)
                } else {
                    let data1 = (if data.contains_key(key) { map_del(data, key) } else { data });
                    send(from, acr_ets::EtsShardReply::EtsReplyOk(ref_));
                    ets_shard_loop(data1)
                }
            }
            acr_ets::EtsShardCmd::EtsCmdUpdateCounter(key, delta, from, ref_, dl) => {
                if al_truthy(ets_expired_p(dl)) {
                    ets_shard_loop(data)
                } else {
                    let res = ets_counter_add(al_map_get_or(data, key, None), delta);
                    if symbolp(res) {
                        send(from, acr_ets::EtsShardReply::EtsReplyErr(ref_, res));
                        ets_shard_loop(data)
                    } else {
                        let new_val: i64 = res;
                        send(from, acr_ets::EtsShardReply::EtsReplyInt(ref_, new_val));
                        ets_shard_loop(map_put(data, key, new_val.to_string()))
                    }
                }
            }
            acr_ets::EtsShardCmd::EtsCmdSize(from, ref_, dl) => {
                if al_truthy(ets_expired_p(dl)) {
                    None;
                } else {
                    send(from, acr_ets::EtsShardReply::EtsReplyInt(ref_, data.len()));
                }
                ets_shard_loop(data)
            }
            acr_ets::EtsShardCmd::EtsCmdKeys(from, ref_, dl) => {
                if al_truthy(ets_expired_p(dl)) {
                    None;
                } else {
                    send(from, acr_ets::EtsShardReply::EtsReplyKeys(ref_, map_keys(data)));
                }
                ets_shard_loop(data)
            }
            acr_ets::EtsShardCmd::EtsCmdGetMany(keys, from, ref_, dl) => {
                if al_truthy(ets_expired_p(dl)) {
                    None;
                } else {
                    send(from, acr_ets::EtsShardReply::EtsReplyMany(ref_, ets_read_entries(data, keys, None)));
                }
                ets_shard_loop(data)
            }
            acr_ets::EtsShardCmd::EtsCmdPutMany(entries, from, ref_, dl) => {
                if al_truthy(ets_expired_p(dl)) {
                    ets_shard_loop(data)
                } else {
                    let data1 = ets_write_entries(data, entries);
                    send(from, acr_ets::EtsShardReply::EtsReplyOk(ref_));
                    ets_shard_loop(data1)
                }
            }
            acr_ets::EtsShardCmd::EtsCmdStop => {
                sym("stopped")
            }
            _ => {
                ets_shard_loop(data)
            }
        }
    }

    /// Spawn n shard actors and collect their typed pids.
    // local
    // !caps: (!io !actors)
    fn ets_spawn_shards(n: i64, acc: Vec<Pid<EtsShardCmd>>) -> Vec<Pid<EtsShardCmd>> {
        if (n <= 0) {
            acc
        } else {
            let p: Pid<EtsShardCmd> = spawn(
                (|| {
                    ets_shard_loop(HashMap::new())
                }),
                None
            );
            ets_spawn_shards(al_wrap((n - 1)), cons(p, acc))
        }
    }

    /// Create a new sharded ETS table with at least 1 actor shard.
    // !caps: (!io !actors)
    pub fn ets_new(n_shards: i64) -> EtsTable {
        let n = (if (n_shards < 1) { 1 } else { n_shards });
        let pids = ets_spawn_shards(n, None);
        make_etstable(pids, n)
    }

    /// Route a key to its shard actor pid.
    // local
    fn ets_shard_for(tbl: EtsTable, key: String) -> Pid<EtsShardCmd> {
        nth(ets_hash_key(key, etstable_n_shards(tbl)), etstable_shards(tbl))
    }

    /// Milliseconds a request may wait in a shard queue before it is dropped unapplied.
    // local
    fn ets_timeout_ms() -> i64 {
        10000
    }

    /// Absolute deadline for a new request.
    // local
    // !caps: !io
    fn ets_deadline() -> i64 {
        al_wrap((sys_time_ns() + al_wrap((ets_timeout_ms() * 1000000))))
    }

    /// Caller wait: the request deadline plus a grace period for a reply sent just before it.
    // local
    fn ets_wait_ms() -> i64 {
        al_wrap((ets_timeout_ms() + 2000))
    }

    /// Discard replies left over from earlier timed-out calls; calls are synchronous, so none are current.
    // local
    // !caps: !actors
    fn ets_flush_stale() -> bool {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                true
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_ets::EtsShardReply::EtsReplyOk(_) => {
                        ets_flush_stale()
                    }
                    acr_ets::EtsShardReply::EtsReplyVal(_, _) => {
                        ets_flush_stale()
                    }
                    acr_ets::EtsShardReply::EtsReplyBool(_, _) => {
                        ets_flush_stale()
                    }
                    acr_ets::EtsShardReply::EtsReplyInt(_, _) => {
                        ets_flush_stale()
                    }
                    acr_ets::EtsShardReply::EtsReplyKeys(_, _) => {
                        ets_flush_stale()
                    }
                    acr_ets::EtsShardReply::EtsReplyMany(_, _) => {
                        ets_flush_stale()
                    }
                    acr_ets::EtsShardReply::EtsReplyErr(_, _) => {
                        ets_flush_stale()
                    }
                }
            }
        }
    }

    /// Insert or update a key-value pair in the sharded ETS table.
    // !caps: (!io !actors)
    pub fn ets_put(tbl: EtsTable, key: String, val: String) -> bool {
        ets_flush_stale();
        let me: Pid<EtsShardReply> = self_();
        let ref_ = sys_time_ns();
        send(ets_shard_for(tbl, key), acr_ets::EtsShardCmd::EtsCmdPut(key, val, me, ref_, ets_deadline()));
        let __xar_msg = recv_timeout(ets_wait_ms()); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_ets::EtsShardReply::EtsReplyOk(r2) if (r2 == ref_) => {
                        true
                    }
                    _ => None
                }
            }
        }
    }

    /// Retrieve the value for a key, or nil if absent.
    // !caps: (!io !actors)
    pub fn ets_get(tbl: EtsTable, key: String) -> Option<String> {
        ets_flush_stale();
        let me: Pid<EtsShardReply> = self_();
        let ref_ = sys_time_ns();
        send(ets_shard_for(tbl, key), acr_ets::EtsShardCmd::EtsCmdGet(key, me, ref_, ets_deadline()));
        let __xar_msg = recv_timeout(ets_wait_ms()); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_ets::EtsShardReply::EtsReplyVal(r2, val) if (r2 == ref_) => {
                        val
                    }
                    _ => None
                }
            }
        }
    }

    /// Check whether a key exists in the sharded ETS table.
    // !caps: (!io !actors)
    pub fn ets_has(tbl: EtsTable, key: String) -> bool {
        ets_flush_stale();
        let me: Pid<EtsShardReply> = self_();
        let ref_ = sys_time_ns();
        send(ets_shard_for(tbl, key), acr_ets::EtsShardCmd::EtsCmdHas(key, me, ref_, ets_deadline()));
        let __xar_msg = recv_timeout(ets_wait_ms()); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_ets::EtsShardReply::EtsReplyBool(r2, flag) if (r2 == ref_) => {
                        flag
                    }
                    _ => None
                }
            }
        }
    }

    /// Delete a key from the sharded ETS table.
    // !caps: (!io !actors)
    pub fn ets_del(tbl: EtsTable, key: String) -> bool {
        ets_flush_stale();
        let me: Pid<EtsShardReply> = self_();
        let ref_ = sys_time_ns();
        send(ets_shard_for(tbl, key), acr_ets::EtsShardCmd::EtsCmdDel(key, me, ref_, ets_deadline()));
        let __xar_msg = recv_timeout(ets_wait_ms()); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_ets::EtsShardReply::EtsReplyOk(r2) if (r2 == ref_) => {
                        true
                    }
                    _ => None
                }
            }
        }
    }

    /// Atomically add delta to a decimal counter key, returning the new value, or nil when the stored
    /// value is not a decimal fixnum, the result would leave the fixnum range, or the call timed out.
    // !caps: (!io !actors)
    pub fn ets_update_counter(tbl: EtsTable, key: String, delta: i64) -> Option<i64> {
        ets_flush_stale();
        let me: Pid<EtsShardReply> = self_();
        let ref_ = sys_time_ns();
        send(
            ets_shard_for(tbl, key),
            acr_ets::EtsShardCmd::EtsCmdUpdateCounter(key, delta, me, ref_, ets_deadline())
        );
        let __xar_msg = recv_timeout(ets_wait_ms()); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_ets::EtsShardReply::EtsReplyInt(r2, val) if (r2 == ref_) => {
                        val
                    }
                    acr_ets::EtsShardReply::EtsReplyErr(r2, _) if (r2 == ref_) => {
                        None
                    }
                    _ => None
                }
            }
        }
    }

    /// Group keys by shard; a read does not need to preserve input order.
    // local
    fn ets_group_keys(keys: Vec<String>, n: i64, groups: HashMap<i64, Vec<String>>) -> HashMap<i64, Vec<String>> {
        if keys.is_none() {
            groups
        } else {
            let key = head(keys);
            let idx = ets_hash_key(key, n);
            ets_group_keys(tail(keys), n, map_put(groups, idx, cons(key, al_map_get_or(groups, idx, None))))
        }
    }

    /// Accumulate writes in reverse input order. Reverse each group before sending.
    // local
    fn ets_group_entries(entries: Vec<(String, String)>, n: i64, groups: HashMap<i64, Vec<(String, String)>>) -> HashMap<i64, Vec<(String, String)>> {
        if entries.is_none() {
            groups
        } else {
            let entry = head(entries);
            let idx = ets_hash_key(head(entry), n);
            ets_group_entries(tail(entries), n, map_put(groups, idx, cons(entry, al_map_get_or(groups, idx, None))))
        }
    }

    /// Bound each wait against the same batch deadline with the scalar reply grace period.
    // local
    // !caps: !io
    fn ets_batch_wait(deadline: i64) -> i64 {
        let left = al_wrap((al_wrap((deadline + 2000000000)) - sys_time_ns()));
        if (left <= 0) {
            0
        } else {
            al_wrap((al_wrap(al_div(left, 1000000)) + 1))
        }
    }

    /// Send one read batch per populated shard before awaiting any responses.
    // local
    // !caps: !actors
    fn ets_send_reads(shards: Vec<Pid<EtsShardCmd>>, idx: i64, groups: HashMap<i64, Vec<String>>, me: Pid<EtsShardReply>, ref_: i64, deadline: i64) -> bool {
        if shards.is_none() {
            true
        } else {
            let keys = al_map_get_or(groups, idx, None);
            if keys.is_none() {
                None;
            } else {
                send(head(shards), acr_ets::EtsShardCmd::EtsCmdGetMany(keys, me, ref_, deadline));
            }
            ets_send_reads(tail(shards), al_wrap((idx + 1)), groups, me, ref_, deadline)
        }
    }

    /// Send each populated shard one ordered write batch.
    // local
    // !caps: !actors
    fn ets_send_writes(shards: Vec<Pid<EtsShardCmd>>, idx: i64, groups: HashMap<i64, Vec<(String, String)>>, me: Pid<EtsShardReply>, ref_: i64, deadline: i64) -> bool {
        if shards.is_none() {
            true
        } else {
            let entries = al_map_get_or(groups, idx, None);
            if entries.is_none() {
                None;
            } else {
                send(head(shards), acr_ets::EtsShardCmd::EtsCmdPutMany(reverse(entries), me, ref_, deadline));
            }
            ets_send_writes(tail(shards), al_wrap((idx + 1)), groups, me, ref_, deadline)
        }
    }

    /// Merge shard replies as they arrive, discarding partial read results on timeout.
    // local
    // !caps: (!io !actors)
    fn ets_await_reads(n: i64, ref_: i64, deadline: i64, acc: HashMap<String, String>) -> Option<HashMap<String, String>> {
        if (n == 0) {
            acc
        } else {
            let __xar_msg = recv_timeout(ets_batch_wait(deadline)); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_ets::EtsShardReply::EtsReplyMany(r2, entries) if (r2 == ref_) => {
                            ets_await_reads(al_wrap((n - 1)), ref_, deadline, ets_write_entries(acc, entries))
                        }
                        _ => None
                    }
                }
            }
        }
    }

    /// Acknowledge success only after every destination shard completes its batch.
    // local
    // !caps: (!io !actors)
    fn ets_await_writes(n: i64, ref_: i64, deadline: i64) -> bool {
        if (n == 0) {
            true
        } else {
            let __xar_msg = recv_timeout(ets_batch_wait(deadline)); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_ets::EtsShardReply::EtsReplyOk(r2) if (r2 == ref_) => {
                            ets_await_writes(al_wrap((n - 1)), ref_, deadline)
                        }
                        _ => None
                    }
                }
            }
        }
    }

    /// Read one snapshot per occupied shard, omitting missing keys. Return nil on reply timeout.
    // !caps: (!io !actors)
    pub fn ets_get_many(tbl: EtsTable, keys: Vec<String>) -> Option<HashMap<String, String>> {
        if keys.is_none() {
            HashMap::new()
        } else {
            let groups = ets_group_keys(keys, etstable_n_shards(tbl), HashMap::new());
            let _flushed = ets_flush_stale();
            let ref_ = sys_time_ns();
            let deadline = al_wrap((ref_ + al_wrap((ets_timeout_ms() * 1000000))));
            ets_send_reads(etstable_shards(tbl), 0, groups, self_(), ref_, deadline);
            ets_await_reads(groups.len(), ref_, deadline, HashMap::new())
        }
    }

    /// Write independently across shards; last duplicate wins. Failure may leave partial writes.
    // !caps: (!io !actors)
    pub fn ets_put_many(tbl: EtsTable, entries: Vec<(String, String)>) -> bool {
        if entries.is_none() {
            true
        } else {
            let groups = ets_group_entries(entries, etstable_n_shards(tbl), HashMap::new());
            let _flushed = ets_flush_stale();
            let ref_ = sys_time_ns();
            let deadline = al_wrap((ref_ + al_wrap((ets_timeout_ms() * 1000000))));
            ets_send_writes(etstable_shards(tbl), 0, groups, self_(), ref_, deadline);
            ets_await_writes(groups.len(), ref_, deadline)
        }
    }

    /// Accumulate shard sizes by querying each shard sequentially.
    // local
    // !caps: (!io !actors)
    fn ets_size_loop(tbl: EtsTable, i: i64, n: i64, acc: i64) -> i64 {
        if (i >= n) {
            acc
        } else {
            let shard = nth(i, etstable_shards(tbl));
            let me: Pid<EtsShardReply> = self_();
            let ref_ = sys_time_ns();
            let _s = send(shard, acr_ets::EtsShardCmd::EtsCmdSize(me, ref_, ets_deadline()));
            let sz = {
                let __xar_msg = recv_timeout(ets_wait_ms()); // recv-match
                match __xar_msg {
                    None => {
                        0
                    }
                    Some(__xar_m) => {
                        match __xar_m {
                            acr_ets::EtsShardReply::EtsReplyInt(r2, val) if (r2 == ref_) => {
                                val
                            }
                            _ => None
                        }
                    }
                }
            };
            ets_size_loop(tbl, al_wrap((i + 1)), n, al_wrap((acc + sz)))
        }
    }

    /// Return the total number of entries across all shards (not an atomic cross-shard snapshot).
    // !caps: (!io !actors)
    pub fn ets_size(tbl: EtsTable) -> i64 {
        ets_flush_stale();
        ets_size_loop(tbl, 0, etstable_n_shards(tbl), 0)
    }

    /// Accumulate keys from each shard sequentially.
    // local
    // !caps: (!io !actors)
    fn ets_keys_loop(tbl: EtsTable, i: i64, n: i64, acc: Vec<String>) -> Vec<String> {
        if (i >= n) {
            acc
        } else {
            let shard = nth(i, etstable_shards(tbl));
            let me: Pid<EtsShardReply> = self_();
            let ref_ = sys_time_ns();
            let _s = send(shard, acr_ets::EtsShardCmd::EtsCmdKeys(me, ref_, ets_deadline()));
            let ks = {
                let __xar_msg = recv_timeout(ets_wait_ms()); // recv-match
                match __xar_msg {
                    None => {
                        None
                    }
                    Some(__xar_m) => {
                        match __xar_m {
                            acr_ets::EtsShardReply::EtsReplyKeys(r2, val) if (r2 == ref_) => {
                                val
                            }
                            _ => None
                        }
                    }
                }
            };
            ets_keys_loop(tbl, al_wrap((i + 1)), n, append(acc, ks))
        }
    }

    /// Return all keys across all shards as a single flat list (not an atomic cross-shard snapshot).
    // !caps: (!io !actors)
    pub fn ets_keys(tbl: EtsTable) -> Vec<String> {
        ets_flush_stale();
        ets_keys_loop(tbl, 0, etstable_n_shards(tbl), None)
    }

    /// Send stop signal to each shard actor in the list.
    // local
    // !caps: !actors
    fn ets_delete_shards(shards: Vec<Pid<EtsShardCmd>>) -> bool {
        if shards.is_none() {
            true
        } else {
            send(head(shards), acr_ets::EtsShardCmd::EtsCmdStop);
            ets_delete_shards(tail(shards))
        }
    }

    /// Delete the entire ETS table by asking every shard actor to stop (asynchronous; no exit barrier).
    // !caps: !actors
    pub fn ets_delete_table(tbl: EtsTable) -> bool {
        ets_delete_shards(etstable_shards(tbl))
    }

}

