// [Alien pure view (rust) | 51 fns, 0 structs | 0 effectful]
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
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_ets_wheel {
    // export: wheel-new, wheel-cur, wheel-live, wheel-ret0, wheel-ret1, wheel-exp-cnt, wheel-exp-head, wheel-can-alloc-p, wheel-node-exp, wheel-node-ht, wheel-set-ht, wheel-schedule, wheel-cancel, wheel-advance, wheel-pop-expired

    /// Arena header offset: current monotonic tick cursor.
    // local
    fn w_off_cur() -> i64 {
        0
    }

    /// Arena header offset: active scheduled TTL node count.
    // local
    fn w_off_live() -> i64 {
        1
    }

    /// Arena header offset: allocated node pool capacity.
    // local
    fn w_off_pcap() -> i64 {
        2
    }

    /// Arena header offset: bump high-water mark of pool nodes.
    // local
    fn w_off_plen() -> i64 {
        3
    }

    /// Arena header offset: freelist head node id (-1 if empty).
    // local
    fn w_off_free() -> i64 {
        4
    }

    /// Arena header offset: Level 0 occupancy bitmap (Levels 0..4 occupy 5..9).
    // local
    fn w_off_bm0() -> i64 {
        5
    }

    /// Arena header offset: scratch return slot 0.
    // local
    fn w_off_ret0() -> i64 {
        10
    }

    /// Arena header offset: scratch return slot 1.
    // local
    fn w_off_ret1() -> i64 {
        11
    }

    /// Arena header offset: head of pending expired node list (-1 if empty).
    // local
    fn w_off_exp_head() -> i64 {
        12
    }

    /// Arena header offset: count of nodes waiting on the expired list.
    // local
    fn w_off_exp_cnt() -> i64 {
        13
    }

    /// Arena offset: start of the 161 bucket head pointers (5*32 + 1 overflow).
    // local
    fn w_off_buckets() -> i64 {
        16
    }

    /// Arena offset: start of the 4-word-per-node pool.
    // local
    fn w_off_pool() -> i64 {
        177
    }

    /// Bucket index for overflow entries (>= 2^25 ticks ahead).
    // local
    fn w_bkt_ovf() -> i64 {
        160
    }

    /// Sentinel bucket id marking a node queued on the expired list.
    // local
    fn w_bkt_exp() -> i64 {
        254
    }

    /// Sentinel bucket id marking a detached or free node.
    // local
    fn w_bkt_none() -> i64 {
        255
    }

    /// Hard maximum pool node count per wheel (177 + 4*4194304 <= 33554432).
    // local
    fn w_max_pcap() -> i64 {
        4194304
    }

    /// Round n up to a power of two in [16, w-max-pcap].
    // local
    fn next_pow2(n: i64, p: i64) -> i64 {
        if ((p >= n) || (p >= w_max_pcap())) {
            p
        } else if (n >= w_max_pcap()) {
            w_max_pcap()
        } else {
            al_wrap((1 << (al_wrap((64 - i64_clz(al_wrap((n - 1))))) & 63)))
        }
    }

    /// Initialize all 161 bucket heads to -1 (empty).
    // local
    // !unique: w: !i64-vec, -> !i64-vec
    fn init_buckets(w: Vec<i64>, i: i64) -> Vec<i64> {
        if (i >= 161) {
            w
        } else {
            init_buckets(i64_vec_set(w, al_wrap((w_off_buckets() + i)), -1), al_wrap((i + 1)))
        }
    }

    /// Create a fresh timing wheel at start-tick with initial pool capacity init-cap.
    // !unique: -> !i64-vec
    pub fn wheel_new(start_tick: i64, init_cap: i64) -> Vec<i64> {
        let pcap = next_pow2((if (init_cap < 16) { 16 } else { init_cap }), 16);
        let w0: Vec<i64> = vec![0; (al_wrap((w_off_pool() + al_wrap((pcap << 2))))) as usize]; // !unique
        let w1: Vec<i64> = i64_vec_set(
            i64_vec_set(i64_vec_set(w0, w_off_cur(), start_tick), w_off_pcap(), pcap),
            w_off_free(),
            -1
        ); // !unique
        let w2: Vec<i64> = i64_vec_set(w1, w_off_exp_head(), -1); // !unique
        init_buckets(w2, 0)
    }

    /// Return the wheel's current tick cursor.
    pub fn wheel_cur(w: &[i64]) -> i64 {
        al_vec_ref(w, w_off_cur())
    }

    /// Return the count of active scheduled TTL nodes.
    pub fn wheel_live(w: &[i64]) -> i64 {
        al_vec_ref(w, w_off_live())
    }

    /// Read scratch return slot 0 (allocated node id or popped ht-slot).
    pub fn wheel_ret0(w: &[i64]) -> i64 {
        al_vec_ref(w, w_off_ret0())
    }

    /// Read scratch return slot 1 (popped node id or metadata).
    pub fn wheel_ret1(w: &[i64]) -> i64 {
        al_vec_ref(w, w_off_ret1())
    }

    /// Return the number of due nodes waiting on the expired list.
    pub fn wheel_exp_cnt(w: &[i64]) -> i64 {
        al_vec_ref(w, w_off_exp_cnt())
    }

    /// Return the head node id of the pending expired list (-1 if empty).
    pub fn wheel_exp_head(w: &[i64]) -> i64 {
        al_vec_ref(w, w_off_exp_head())
    }

    /// True iff allocating one new wheel node will succeed without hitting the 4,194,304-node cap.
    pub fn wheel_can_alloc_p(w: &[i64]) -> bool {
        (
            (al_vec_ref(w, w_off_free()) >= 0) ||
            (
                (al_vec_ref(w, w_off_plen()) < al_vec_ref(w, w_off_pcap())) ||
                (al_vec_ref(w, w_off_pcap()) < w_max_pcap())
            )
        )
    }

    /// Base word index of node nid inside the wheel arena.
    // local
    fn node_base(nid: i64) -> i64 {
        al_wrap((w_off_pool() + al_wrap((nid << 2))))
    }

    /// Pack bucket id (0..255) and hash-table slot (-2..2^28) into one positive fixnum.
    // local
    fn pack_meta(bkt: i64, ht: i64) -> i64 {
        (al_wrap(((bkt & 255) << 32)) | (al_wrap((ht + 4)) & 4294967295))
    }

    /// Extract bucket id from packed node metadata.
    // local
    fn meta_bkt(m: i64) -> i64 {
        ((m >> 32) & 255)
    }

    /// Extract hash-table slot from packed node metadata.
    // local
    fn meta_ht(m: i64) -> i64 {
        al_wrap(((m & 4294967295) - 4))
    }

    /// True iff nid is an allocated node index in [0, plen).
    // local
    fn valid_nid_p(w: &[i64], nid: i64) -> bool {
        ((nid >= 0) && (nid < al_vec_ref(w, w_off_plen())))
    }

    /// Return the exact expiration tick stored for node nid, or 0 when nid is out of bounds or unallocated.
    pub fn wheel_node_exp(w: &[i64], nid: i64) -> i64 {
        if al_truthy(&(valid_nid_p(w, nid))) {
            al_vec_ref(w, node_base(nid))
        } else {
            0
        }
    }

    /// Return the hash-table slot back-pointer stored for node nid, or -1 when nid is out of bounds or unallocated.
    pub fn wheel_node_ht(w: &[i64], nid: i64) -> i64 {
        if al_truthy(&(valid_nid_p(w, nid))) {
            meta_ht(al_vec_ref(w, al_wrap((node_base(nid) + 3))))
        } else {
            -1
        }
    }

    /// Update only the hash-table slot back-pointer of node nid after a shift or rehash.
    // !unique: w: !i64-vec, -> !i64-vec
    pub fn wheel_set_ht(w: Vec<i64>, nid: i64, new_ht: i64) -> Vec<i64> {
        if (!(al_truthy(&(valid_nid_p(&w, nid))))) {
            w
        } else {
            let off = al_wrap((node_base(nid) + 3));
            let bkt = meta_bkt(al_vec_ref(w, off));
            i64_vec_set(w, off, pack_meta(bkt, new_ht))
        }
    }

    /// Compute target bucket index (0..160) for exp across the 5 wheel levels + overflow (handles exp <= cur & 61-bit delta overflow).
    // local
    fn bucket_for(cur: i64, exp: i64) -> i64 {
        if (exp <= cur) {
            (al_wrap((cur + 1)) & 31)
        } else if ((cur < 0) && (exp > al_wrap((1152921504606846975 + cur)))) {
            w_bkt_ovf()
        } else {
            let d = al_wrap((exp - cur));
            if (d < 32) {
                (exp & 31)
            } else if (d < 1024) {
                al_wrap((32 + ((exp >> 5) & 31)))
            } else if (d < 32768) {
                al_wrap((64 + ((exp >> 10) & 31)))
            } else if (d < 1048576) {
                al_wrap((96 + ((exp >> 15) & 31)))
            } else if (d < 33554432) {
                al_wrap((128 + ((exp >> 20) & 31)))
            } else {
                w_bkt_ovf()
            }
        }
    }

    /// Copy n words from src into dst in place.
    // local
    // !unique: dst: !i64-vec, -> !i64-vec
    fn copy_words(src: &[i64], dst: Vec<i64>, i: i64, n: i64) -> Vec<i64> {
        if (i >= n) {
            dst
        } else {
            copy_words(src, i64_vec_set(dst, i, al_vec_ref(src, i)), al_wrap((i + 1)), n)
        }
    }

    /// Double the timing-wheel node pool capacity while preserving all live bucket links and indices.
    // local
    // !unique: w: !i64-vec, -> !i64-vec
    fn wheel_grow(w: Vec<i64>) -> Vec<i64> {
        let pcap = al_vec_ref(w, w_off_pcap());
        if (pcap >= w_max_pcap()) {
            panic!("{}", "acr_ets_wheel: pool capacity exceeded");
        } else {
            let ncap = al_wrap((pcap << 1));
            let old_words = al_wrap((w_off_pool() + al_wrap((pcap << 2))));
            let nw: Vec<i64> = copy_words(&w, vec![0; (al_wrap((w_off_pool() + al_wrap((ncap << 2))))) as usize], 0, old_words); // !unique
            i64_vec_set(nw, w_off_pcap(), ncap)
        }
    }

    /// Link node nid at the head of bucket bkt and mark its level occupancy bitmap bit.
    // local
    // !unique: w: !i64-vec, -> !i64-vec
    fn wheel_link(w: Vec<i64>, nid: i64, bkt: i64, ht: i64, exp: i64) -> Vec<i64> {
        let b_off = al_wrap((w_off_buckets() + bkt));
        let old_head = al_vec_ref(w, b_off);
        let nb = node_base(nid);
        let w1: Vec<i64> = i64_vec_set(
            i64_vec_set(
                i64_vec_set(i64_vec_set(w, nb, exp), al_wrap((nb + 1)), -1),
                al_wrap((nb + 2)),
                old_head
            ),
            al_wrap((nb + 3)),
            pack_meta(bkt, ht)
        ); // !unique
        let w2: Vec<i64> = (if (old_head >= 0) { i64_vec_set(w1, al_wrap((node_base(old_head) + 1)), nid) } else { w1 }); // !unique
        let w3: Vec<i64> = i64_vec_set(w2, b_off, nid); // !unique
        if ((bkt < w_bkt_ovf()) && (old_head < 0)) {
            let bm_off = al_wrap((w_off_bm0() + (bkt >> 5)));
            let bit = al_wrap((1 << ((bkt & 31) & 63)));
            let old_bm = al_vec_ref(w3, bm_off);
            i64_vec_set(w3, bm_off, (old_bm | bit))
        } else {
            w3
        }
    }

    /// Unlink node nid from its current bucket in O(1), clearing the bitmap bit if the bucket empties.
    // local
    // !unique: w: !i64-vec, -> !i64-vec
    fn wheel_unlink(w: Vec<i64>, nid: i64) -> Vec<i64> {
        let nb = node_base(nid);
        let meta = al_vec_ref(w, al_wrap((nb + 3)));
        let bkt = meta_bkt(meta);
        if (bkt >= 161) {
            w
        } else {
            let prev = al_vec_ref(w, al_wrap((nb + 1)));
            let nxt = al_vec_ref(w, al_wrap((nb + 2)));
            let w1: Vec<i64> = if (prev >= 0) {
                i64_vec_set(w, al_wrap((node_base(prev) + 2)), nxt)
            } else {
                {
                    let b_off = al_wrap((w_off_buckets() + bkt));
                    let wa: Vec<i64> = i64_vec_set(w, b_off, nxt); // !unique
                    if ((nxt < 0) && (bkt < w_bkt_ovf())) {
                        let bm_off = al_wrap((w_off_bm0() + (bkt >> 5)));
                        let bit = al_wrap((1 << ((bkt & 31) & 63)));
                        let old_bm = al_vec_ref(wa, bm_off);
                        i64_vec_set(wa, bm_off, (old_bm & (4294967295 ^ bit)))
                    } else {
                        wa
                    }
                }
            }; // !unique
            let w2: Vec<i64> = (if (nxt >= 0) { i64_vec_set(w1, al_wrap((node_base(nxt) + 1)), prev) } else { w1 }); // !unique
            i64_vec_set(w2, al_wrap((nb + 3)), pack_meta(w_bkt_none(), meta_ht(meta)))
        }
    }

    /// Allocate a node id from the freelist or pool bump pointer, storing the id in W-RET0.
    // local
    // !unique: w: !i64-vec, -> !i64-vec
    fn wheel_alloc_node(w: Vec<i64>) -> Vec<i64> {
        let fh = al_vec_ref(w, w_off_free());
        if (fh >= 0) {
            let nf = al_vec_ref(w, al_wrap((node_base(fh) + 2)));
            i64_vec_set(i64_vec_set(w, w_off_free(), nf), w_off_ret0(), fh)
        } else {
            let plen = al_vec_ref(w, w_off_plen());
            let pcap = al_vec_ref(w, w_off_pcap());
            let w1: Vec<i64> = (if (plen >= pcap) { wheel_grow(w) } else { w }); // !unique
            i64_vec_set(i64_vec_set(w1, w_off_plen(), al_wrap((plen + 1))), w_off_ret0(), plen)
        }
    }

    /// Push detached node nid onto the freelist.
    // local
    // !unique: w: !i64-vec, -> !i64-vec
    fn wheel_free_node(w: Vec<i64>, nid: i64) -> Vec<i64> {
        let fh = al_vec_ref(w, w_off_free());
        let nb = node_base(nid);
        i64_vec_set(
            i64_vec_set(i64_vec_set(w, al_wrap((nb + 2)), fh), al_wrap((nb + 3)), pack_meta(w_bkt_none(), -1)),
            w_off_free(),
            nid
        )
    }

    /// Unlink a pending expired node nid from the doubly-linked W-EXP-HEAD list in O(1).
    // local
    // !unique: w: !i64-vec, -> !i64-vec
    fn wheel_unlink_exp(w: Vec<i64>, nid: i64) -> Vec<i64> {
        let nb = node_base(nid);
        let prev = al_vec_ref(w, al_wrap((nb + 1)));
        let nxt = al_vec_ref(w, al_wrap((nb + 2)));
        let meta = al_vec_ref(w, al_wrap((nb + 3)));
        let ec = al_vec_ref(w, w_off_exp_cnt());
        let w1: Vec<i64> = if (prev >= 0) {
            i64_vec_set(w, al_wrap((node_base(prev) + 2)), nxt)
        } else {
            i64_vec_set(w, w_off_exp_head(), nxt)
        }; // !unique
        let w2: Vec<i64> = (if (nxt >= 0) { i64_vec_set(w1, al_wrap((node_base(nxt) + 1)), prev) } else { w1 }); // !unique
        i64_vec_set(
            i64_vec_set(w2, w_off_exp_cnt(), (if (ec > 0) { al_wrap((ec - 1)) } else { 0 })),
            al_wrap((nb + 3)),
            pack_meta(w_bkt_none(), meta_ht(meta))
        )
    }

    /// Schedule or refresh a TTL for ht-slot; returns new/reused nid in wheel-ret0.
    // !unique: w: !i64-vec, -> !i64-vec
    pub fn wheel_schedule(w: Vec<i64>, old_nid: i64, ht: i64, exp: i64) -> Vec<i64> {
        let cur = al_vec_ref(w, w_off_cur());
        let bkt = bucket_for(cur, exp);
        let obkt = if al_truthy(&(valid_nid_p(&w, old_nid))) {
            meta_bkt(al_vec_ref(w, al_wrap((node_base(old_nid) + 3))))
        } else {
            w_bkt_none()
        };
        if (obkt < 161) {
            let w1: Vec<i64> = wheel_unlink(w, old_nid); // !unique
            let w2: Vec<i64> = wheel_link(w1, old_nid, bkt, ht, exp); // !unique
            i64_vec_set(w2, w_off_ret0(), old_nid)
        } else if (obkt == w_bkt_exp()) {
            let w1: Vec<i64> = wheel_unlink_exp(w, old_nid); // !unique
            let w2: Vec<i64> = wheel_link(w1, old_nid, bkt, ht, exp); // !unique
            let live = al_vec_ref(w2, w_off_live());
            i64_vec_set(i64_vec_set(w2, w_off_live(), al_wrap((live + 1))), w_off_ret0(), old_nid)
        } else {
            let w1: Vec<i64> = wheel_alloc_node(w); // !unique
            let nid = al_vec_ref(w1, w_off_ret0());
            let w2: Vec<i64> = wheel_link(w1, nid, bkt, ht, exp); // !unique
            let live = al_vec_ref(w2, w_off_live());
            i64_vec_set(i64_vec_set(w2, w_off_live(), al_wrap((live + 1))), w_off_ret0(), nid)
        }
    }

    /// Cancel an active or pending-expired TTL node in O(1) and return it to the freelist (idempotent on free/unallocated nodes).
    // !unique: w: !i64-vec, -> !i64-vec
    pub fn wheel_cancel(w: Vec<i64>, nid: i64) -> Vec<i64> {
        if (!(al_truthy(&(valid_nid_p(&w, nid))))) {
            w
        } else {
            let bkt = meta_bkt(al_vec_ref(w, al_wrap((node_base(nid) + 3))));
            if (bkt == w_bkt_none()) {
                w
            } else if (bkt == w_bkt_exp()) {
                wheel_free_node(wheel_unlink_exp(w, nid), nid)
            } else {
                let w1: Vec<i64> = wheel_unlink(w, nid); // !unique
                let w2: Vec<i64> = wheel_free_node(w1, nid); // !unique
                let live = al_vec_ref(w2, w_off_live());
                i64_vec_set(w2, w_off_live(), (if (live > 0) { al_wrap((live - 1)) } else { 0 }))
            }
        }
    }

    /// Build a 32-bit cyclic inclusive mask over buckets [lo..hi] modulo 32.
    // local
    fn range_mask32(lo: i64, hi: i64) -> i64 {
        if (lo <= hi) {
            al_wrap((al_wrap((al_wrap((1 << (al_wrap((al_wrap((hi - lo)) + 1)) & 63))) - 1)) << (lo & 63)))
        } else {
            let hi_mask = al_wrap((al_wrap((al_wrap((1 << (al_wrap((32 - lo)) & 63))) - 1)) << (lo & 63)));
            let lo_mask = al_wrap((al_wrap((1 << (al_wrap((hi + 1)) & 63))) - 1));
            (hi_mask | lo_mask)
        }
    }

    /// Walk a detached bucket chain: queue exp <= now nodes on doubly-linked W-EXP-HEAD and re-insert survivors at now.
    // local
    // !unique: w: !i64-vec, -> !i64-vec
    fn drain_chain(w: Vec<i64>, nid: i64, now: i64) -> Vec<i64> {
        if (nid < 0) {
            w
        } else {
            let nb = node_base(nid);
            let exp = al_vec_ref(w, nb);
            let nxt = al_vec_ref(w, al_wrap((nb + 2)));
            let ht = meta_ht(al_vec_ref(w, al_wrap((nb + 3))));
            if (exp <= now) {
                let eh = al_vec_ref(w, w_off_exp_head());
                let ec = al_vec_ref(w, w_off_exp_cnt());
                let live = al_vec_ref(w, w_off_live());
                let w1: Vec<i64> = i64_vec_set(
                    i64_vec_set(i64_vec_set(w, al_wrap((nb + 1)), -1), al_wrap((nb + 2)), eh),
                    al_wrap((nb + 3)),
                    pack_meta(w_bkt_exp(), ht)
                ); // !unique
                let w1b: Vec<i64> = (if (eh >= 0) { i64_vec_set(w1, al_wrap((node_base(eh) + 1)), nid) } else { w1 }); // !unique
                let w2: Vec<i64> = i64_vec_set(
                    i64_vec_set(i64_vec_set(w1b, w_off_exp_head(), nid), w_off_exp_cnt(), al_wrap((ec + 1))),
                    w_off_live(),
                    (if (live > 0) { al_wrap((live - 1)) } else { 0 })
                ); // !unique
                drain_chain(w2, nxt, now)
            } else {
                let bkt = bucket_for(now, exp);
                let w1: Vec<i64> = wheel_link(w, nid, bkt, ht, exp); // !unique
                drain_chain(w1, nxt, now)
            }
        }
    }

    /// Drain all non-empty buckets indicated by bitmask todo within wheel level lvl.
    // local
    // !unique: w: !i64-vec, -> !i64-vec
    fn sweep_mask(w: Vec<i64>, lvl: i64, todo: i64, now: i64) -> Vec<i64> {
        if (todo == 0) {
            w
        } else {
            let bit_idx = i64_ctz(todo);
            let bkt = al_wrap((al_wrap((lvl << 5)) + bit_idx));
            let b_off = al_wrap((w_off_buckets() + bkt));
            let head_2 = al_vec_ref(w, b_off);
            let bm_off = al_wrap((w_off_bm0() + lvl));
            let bm = (al_vec_ref(w, bm_off) & (4294967295 ^ al_wrap((1 << (bit_idx & 63)))));
            let w1: Vec<i64> = i64_vec_set(i64_vec_set(w, b_off, -1), bm_off, bm); // !unique
            let w2: Vec<i64> = drain_chain(w1, head_2, now); // !unique
            sweep_mask(w2, lvl, (todo & al_wrap((todo - 1))), now)
        }
    }

    /// Sweep one wheel level (0..4) across all slots crossed when advancing from cur to now.
    // local
    // !unique: w: !i64-vec, -> !i64-vec
    fn sweep_level(w: Vec<i64>, lvl: i64, cur: i64, now: i64) -> Vec<i64> {
        let shift = al_wrap((lvl * 5));
        let c_lo = (cur >> (shift & 63));
        let c_hi = (now >> (shift & 63));
        if (c_hi <= c_lo) {
            w
        } else {
            let bm = al_vec_ref(w, al_wrap((w_off_bm0() + lvl)));
            if (bm == 0) {
                w
            } else {
                let ovf = ((c_lo < 0) && (c_hi > al_wrap((1152921504606846975 + c_lo))));
                let todo = if (al_truthy(&(ovf)) || (al_wrap((c_hi - c_lo)) >= 32)) {
                    bm
                } else {
                    (bm & range_mask32((al_wrap((c_lo + 1)) & 31), (c_hi & 31)))
                };
                sweep_mask(w, lvl, todo, now)
            }
        }
    }

    /// Sweep the overflow bucket whenever now crosses a 2^25-tick boundary beyond cur.
    // local
    // !unique: w: !i64-vec, -> !i64-vec
    fn sweep_overflow(w: Vec<i64>, cur: i64, now: i64) -> Vec<i64> {
        if ((now >> 25) <= (cur >> 25)) {
            w
        } else {
            let b_off = al_wrap((w_off_buckets() + w_bkt_ovf()));
            let head_2 = al_vec_ref(w, b_off);
            if (head_2 < 0) {
                w
            } else {
                drain_chain(i64_vec_set(w, b_off, -1), head_2, now)
            }
        }
    }

    /// Advance the timing wheel to now, queuing all due entries onto W-EXP-HEAD in O(1) idle / O(K) due.
    // !unique: w: !i64-vec, -> !i64-vec
    pub fn wheel_advance(w: Vec<i64>, now: i64) -> Vec<i64> {
        let cur = al_vec_ref(w, w_off_cur());
        if (now <= cur) {
            w
        } else if (al_vec_ref(w, w_off_live()) == 0) {
            i64_vec_set(w, w_off_cur(), now)
        } else {
            let w0: Vec<i64> = sweep_level(w, 0, cur, now); // !unique
            let w1: Vec<i64> = sweep_level(w0, 1, cur, now); // !unique
            let w2: Vec<i64> = sweep_level(w1, 2, cur, now); // !unique
            let w3: Vec<i64> = sweep_level(w2, 3, cur, now); // !unique
            let w4: Vec<i64> = sweep_level(w3, 4, cur, now); // !unique
            let w5: Vec<i64> = sweep_overflow(w4, cur, now); // !unique
            i64_vec_set(w5, w_off_cur(), now)
        }
    }

    /// Pop one expired node from W-EXP-HEAD, free it, and return (ht-slot in ret0, nid in ret1; -1 when empty).
    // !unique: w: !i64-vec, -> !i64-vec
    pub fn wheel_pop_expired(w: Vec<i64>) -> Vec<i64> {
        let eh = al_vec_ref(w, w_off_exp_head());
        if (eh < 0) {
            i64_vec_set(i64_vec_set(w, w_off_ret0(), -1), w_off_ret1(), -1)
        } else {
            let nb = node_base(eh);
            let nxt = al_vec_ref(w, al_wrap((nb + 2)));
            let ht = meta_ht(al_vec_ref(w, al_wrap((nb + 3))));
            let ec = al_vec_ref(w, w_off_exp_cnt());
            let w0: Vec<i64> = (if (nxt >= 0) { i64_vec_set(w, al_wrap((node_base(nxt) + 1)), -1) } else { w }); // !unique
            let w1: Vec<i64> = i64_vec_set(
                i64_vec_set(w0, w_off_exp_head(), nxt),
                w_off_exp_cnt(),
                (if (ec > 0) { al_wrap((ec - 1)) } else { 0 })
            ); // !unique
            let w2: Vec<i64> = wheel_free_node(w1, eh); // !unique
            i64_vec_set(i64_vec_set(w2, w_off_ret0(), ht), w_off_ret1(), eh)
        }
    }

}

