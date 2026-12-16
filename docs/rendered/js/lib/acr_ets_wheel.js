// [Alien pure view (js) | 51 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_ets_wheel

// export: wheel-new, wheel-cur, wheel-live, wheel-ret0, wheel-ret1, wheel-exp-cnt, wheel-exp-head, wheel-can-alloc-p, wheel-node-exp, wheel-node-ht, wheel-set-ht, wheel-schedule, wheel-cancel, wheel-advance, wheel-pop-expired

/** Arena header offset: current monotonic tick cursor. */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffCur() {
  return 0n;
}

/** Arena header offset: active scheduled TTL node count. */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffLive() {
  return 1n;
}

/** Arena header offset: allocated node pool capacity. */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffPcap() {
  return 2n;
}

/** Arena header offset: bump high-water mark of pool nodes. */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffPlen() {
  return 3n;
}

/** Arena header offset: freelist head node id (-1 if empty). */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffFree() {
  return 4n;
}

/** Arena header offset: Level 0 occupancy bitmap (Levels 0..4 occupy 5..9). */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffBm0() {
  return 5n;
}

/** Arena header offset: scratch return slot 0. */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffRet0() {
  return 10n;
}

/** Arena header offset: scratch return slot 1. */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffRet1() {
  return 11n;
}

/** Arena header offset: head of pending expired node list (-1 if empty). */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffExpHead() {
  return 12n;
}

/** Arena header offset: count of nodes waiting on the expired list. */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffExpCnt() {
  return 13n;
}

/** Arena offset: start of the 161 bucket head pointers (5*32 + 1 overflow). */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffBuckets() {
  return 16n;
}

/** Arena offset: start of the 4-word-per-node pool. */
// local
/** @returns {bigint} */
function acr_ets_wheel__wOffPool() {
  return 177n;
}

/** Bucket index for overflow entries (>= 2^25 ticks ahead). */
// local
/** @returns {bigint} */
function acr_ets_wheel__wBktOvf() {
  return 160n;
}

/** Sentinel bucket id marking a node queued on the expired list. */
// local
/** @returns {bigint} */
function acr_ets_wheel__wBktExp() {
  return 254n;
}

/** Sentinel bucket id marking a detached or free node. */
// local
/** @returns {bigint} */
function acr_ets_wheel__wBktNone() {
  return 255n;
}

/** Hard maximum pool node count per wheel (177 + 4*4194304 <= 33554432). */
// local
/** @returns {bigint} */
function acr_ets_wheel__wMaxPcap() {
  return 4194304n;
}

/** Round n up to a power of two in [16, w-max-pcap]. */
// local
/** @param {bigint} n @param {bigint} p @returns {bigint} */
function acr_ets_wheel__nextPow2(n, p) {
  if (((p >= n) || (p >= acr_ets_wheel__wMaxPcap()))) {
    return p;
  } else if ((n >= acr_ets_wheel__wMaxPcap())) {
    return acr_ets_wheel__wMaxPcap();
  } else {
    return al_wrap((1n << (al_wrap((64n - i64Clz(al_wrap((n - 1n))))) & 63n)));
  }
}

/** Initialize all 161 bucket heads to -1 (empty). */
// local
/** @param {bigint[]} w @param {bigint} i @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__initBuckets(w, i) {
  if ((i >= 161n)) {
    return w;
  } else {
    return acr_ets_wheel__initBuckets(i64VecSet(w, al_wrap((acr_ets_wheel__wOffBuckets() + i)), -1n), al_wrap((i + 1n)));
  }
}

/** Create a fresh timing wheel at start-tick with initial pool capacity init-cap. */
/** @param {bigint} startTick @param {bigint} initCap @unique -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelNew(startTick, initCap) {
  const pcap = acr_ets_wheel__nextPow2(((initCap < 16n) ? 16n : initCap), 16n);
  const w0 = new Array(al_idx(al_wrap((acr_ets_wheel__wOffPool() + al_wrap((pcap << 2n)))))).fill(0n); // !unique
  const w1 = i64VecSet(
    i64VecSet(i64VecSet(w0, acr_ets_wheel__wOffCur(), startTick), acr_ets_wheel__wOffPcap(), pcap),
    acr_ets_wheel__wOffFree(),
    -1n
  ); // !unique
  const w2 = i64VecSet(w1, acr_ets_wheel__wOffExpHead(), -1n); // !unique
  return acr_ets_wheel__initBuckets(w2, 0n);
}

/** Return the wheel's current tick cursor. */
/** @param {bigint[]} w @returns {bigint} */
function acr_ets_wheel__wheelCur(w) {
  return al_vec_ref(w, acr_ets_wheel__wOffCur());
}

/** Return the count of active scheduled TTL nodes. */
/** @param {bigint[]} w @returns {bigint} */
function acr_ets_wheel__wheelLive(w) {
  return al_vec_ref(w, acr_ets_wheel__wOffLive());
}

/** Read scratch return slot 0 (allocated node id or popped ht-slot). */
/** @param {bigint[]} w @returns {bigint} */
function acr_ets_wheel__wheelRet0(w) {
  return al_vec_ref(w, acr_ets_wheel__wOffRet0());
}

/** Read scratch return slot 1 (popped node id or metadata). */
/** @param {bigint[]} w @returns {bigint} */
function acr_ets_wheel__wheelRet1(w) {
  return al_vec_ref(w, acr_ets_wheel__wOffRet1());
}

/** Return the number of due nodes waiting on the expired list. */
/** @param {bigint[]} w @returns {bigint} */
function acr_ets_wheel__wheelExpCnt(w) {
  return al_vec_ref(w, acr_ets_wheel__wOffExpCnt());
}

/** Return the head node id of the pending expired list (-1 if empty). */
/** @param {bigint[]} w @returns {bigint} */
function acr_ets_wheel__wheelExpHead(w) {
  return al_vec_ref(w, acr_ets_wheel__wOffExpHead());
}

/** True iff allocating one new wheel node will succeed without hitting the 4,194,304-node cap. */
/** @param {bigint[]} w @returns {boolean} */
function acr_ets_wheel__wheelCanAllocP(w) {
  return (
    al_bool((al_vec_ref(w, acr_ets_wheel__wOffFree()) >= 0n)) ||
    (
      al_bool((al_vec_ref(w, acr_ets_wheel__wOffPlen()) < al_vec_ref(w, acr_ets_wheel__wOffPcap()))) ||
      al_bool((al_vec_ref(w, acr_ets_wheel__wOffPcap()) < acr_ets_wheel__wMaxPcap()))
    )
  );
}

/** Base word index of node nid inside the wheel arena. */
// local
/** @param {bigint} nid @returns {bigint} */
function acr_ets_wheel__nodeBase(nid) {
  return al_wrap((acr_ets_wheel__wOffPool() + al_wrap((nid << 2n))));
}

/** Pack bucket id (0..255) and hash-table slot (-2..2^28) into one positive fixnum. */
// local
/** @param {bigint} bkt @param {bigint} ht @returns {bigint} */
function acr_ets_wheel__packMeta(bkt, ht) {
  return (al_wrap(((bkt & 255n) << 32n)) | (al_wrap((ht + 4n)) & 4294967295n));
}

/** Extract bucket id from packed node metadata. */
// local
/** @param {bigint} m @returns {bigint} */
function acr_ets_wheel__metaBkt(m) {
  return ((m >> 32n) & 255n);
}

/** Extract hash-table slot from packed node metadata. */
// local
/** @param {bigint} m @returns {bigint} */
function acr_ets_wheel__metaHt(m) {
  return al_wrap(((m & 4294967295n) - 4n));
}

/** True iff nid is an allocated node index in [0, plen). */
// local
/** @param {bigint[]} w @param {bigint} nid @returns {boolean} */
function acr_ets_wheel__validNidP(w, nid) {
  return (al_bool((nid >= 0n)) && al_bool((nid < al_vec_ref(w, acr_ets_wheel__wOffPlen()))));
}

/** Return the exact expiration tick stored for node nid, or 0 when nid is out of bounds or unallocated. */
/** @param {bigint[]} w @param {bigint} nid @returns {bigint} */
function acr_ets_wheel__wheelNodeExp(w, nid) {
  if (al_truthy(acr_ets_wheel__validNidP(w, nid))) {
    return al_vec_ref(w, acr_ets_wheel__nodeBase(nid));
  } else {
    return 0n;
  }
}

/** Return the hash-table slot back-pointer stored for node nid, or -1 when nid is out of bounds or unallocated. */
/** @param {bigint[]} w @param {bigint} nid @returns {bigint} */
function acr_ets_wheel__wheelNodeHt(w, nid) {
  if (al_truthy(acr_ets_wheel__validNidP(w, nid))) {
    return acr_ets_wheel__metaHt(al_vec_ref(w, al_wrap((acr_ets_wheel__nodeBase(nid) + 3n))));
  } else {
    return -1n;
  }
}

/** Update only the hash-table slot back-pointer of node nid after a shift or rehash. */
/** @param {bigint[]} w @param {bigint} nid @param {bigint} newHt @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelSetHt(w, nid, newHt) {
  if ((!(al_truthy(acr_ets_wheel__validNidP(w, nid))))) {
    return w;
  } else {
    const off = al_wrap((acr_ets_wheel__nodeBase(nid) + 3n));
    const bkt = acr_ets_wheel__metaBkt(al_vec_ref(w, off));
    return i64VecSet(w, off, acr_ets_wheel__packMeta(bkt, newHt));
  }
}

/** Compute target bucket index (0..160) for exp across the 5 wheel levels + overflow (handles exp <= cur & 61-bit delta overflow). */
// local
/** @param {bigint} cur @param {bigint} exp @returns {bigint} */
function acr_ets_wheel__bucketFor(cur, exp) {
  if ((exp <= cur)) {
    return (al_wrap((cur + 1n)) & 31n);
  } else if (((cur < 0n) && (exp > al_wrap((1152921504606846975n + cur))))) {
    return acr_ets_wheel__wBktOvf();
  } else {
    const d = al_wrap((exp - cur));
    if ((d < 32n)) {
      return (exp & 31n);
    } else if ((d < 1024n)) {
      return al_wrap((32n + ((exp >> 5n) & 31n)));
    } else if ((d < 32768n)) {
      return al_wrap((64n + ((exp >> 10n) & 31n)));
    } else if ((d < 1048576n)) {
      return al_wrap((96n + ((exp >> 15n) & 31n)));
    } else if ((d < 33554432n)) {
      return al_wrap((128n + ((exp >> 20n) & 31n)));
    } else {
      return acr_ets_wheel__wBktOvf();
    }
  }
}

/** Copy n words from src into dst in place. */
// local
/** @param {bigint[]} src @param {bigint[]} dst @param {bigint} i @param {bigint} n @unique dst: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__copyWords(src, dst, i, n) {
  if ((i >= n)) {
    return dst;
  } else {
    return acr_ets_wheel__copyWords(src, i64VecSet(dst, i, al_vec_ref(src, i)), al_wrap((i + 1n)), n);
  }
}

/** Double the timing-wheel node pool capacity while preserving all live bucket links and indices. */
// local
/** @param {bigint[]} w @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelGrow(w) {
  const pcap = al_vec_ref(w, acr_ets_wheel__wOffPcap());
  if ((pcap >= acr_ets_wheel__wMaxPcap())) {
    throw new Error("acr_ets_wheel: pool capacity exceeded");
  } else {
    const ncap = al_wrap((pcap << 1n));
    const oldWords = al_wrap((acr_ets_wheel__wOffPool() + al_wrap((pcap << 2n))));
    const nw = acr_ets_wheel__copyWords(w, new Array(al_idx(al_wrap((acr_ets_wheel__wOffPool() + al_wrap((ncap << 2n)))))).fill(0n), 0n, oldWords); // !unique
    return i64VecSet(nw, acr_ets_wheel__wOffPcap(), ncap);
  }
}

/** Link node nid at the head of bucket bkt and mark its level occupancy bitmap bit. */
// local
/** @param {bigint[]} w @param {bigint} nid @param {bigint} bkt @param {bigint} ht @param {bigint} exp @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelLink(w, nid, bkt, ht, exp) {
  const bOff = al_wrap((acr_ets_wheel__wOffBuckets() + bkt));
  const oldHead = al_vec_ref(w, bOff);
  const nb = acr_ets_wheel__nodeBase(nid);
  const w1 = i64VecSet(
    i64VecSet(i64VecSet(i64VecSet(w, nb, exp), al_wrap((nb + 1n)), -1n), al_wrap((nb + 2n)), oldHead),
    al_wrap((nb + 3n)),
    acr_ets_wheel__packMeta(bkt, ht)
  ); // !unique
  const w2 = ((oldHead >= 0n) ? i64VecSet(w1, al_wrap((acr_ets_wheel__nodeBase(oldHead) + 1n)), nid) : w1); // !unique
  const w3 = i64VecSet(w2, bOff, nid); // !unique
  if (((bkt < acr_ets_wheel__wBktOvf()) && (oldHead < 0n))) {
    const bmOff = al_wrap((acr_ets_wheel__wOffBm0() + (bkt >> 5n)));
    const bit = al_wrap((1n << ((bkt & 31n) & 63n)));
    const oldBm = al_vec_ref(w3, bmOff);
    return i64VecSet(w3, bmOff, (oldBm | bit));
  } else {
    return w3;
  }
}

/** Unlink node nid from its current bucket in O(1), clearing the bitmap bit if the bucket empties. */
// local
/** @param {bigint[]} w @param {bigint} nid @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelUnlink(w, nid) {
  const nb = acr_ets_wheel__nodeBase(nid);
  const meta = al_vec_ref(w, al_wrap((nb + 3n)));
  const bkt = acr_ets_wheel__metaBkt(meta);
  if ((bkt >= 161n)) {
    return w;
  } else {
    const prev = al_vec_ref(w, al_wrap((nb + 1n)));
    const nxt = al_vec_ref(w, al_wrap((nb + 2n)));
    const w1 = (
      (prev >= 0n)
        ? i64VecSet(w, al_wrap((acr_ets_wheel__nodeBase(prev) + 2n)), nxt)
        : (() => {
          const bOff = al_wrap((acr_ets_wheel__wOffBuckets() + bkt));
          const wa = i64VecSet(w, bOff, nxt); // !unique
          if (((nxt < 0n) && (bkt < acr_ets_wheel__wBktOvf()))) {
            const bmOff = al_wrap((acr_ets_wheel__wOffBm0() + (bkt >> 5n)));
            const bit = al_wrap((1n << ((bkt & 31n) & 63n)));
            const oldBm = al_vec_ref(wa, bmOff);
            return i64VecSet(wa, bmOff, (oldBm & (4294967295n ^ bit)));
          } else {
            return wa;
          }
        })()
    ); // !unique
    const w2 = ((nxt >= 0n) ? i64VecSet(w1, al_wrap((acr_ets_wheel__nodeBase(nxt) + 1n)), prev) : w1); // !unique
    return i64VecSet(
      w2,
      al_wrap((nb + 3n)),
      acr_ets_wheel__packMeta(acr_ets_wheel__wBktNone(), acr_ets_wheel__metaHt(meta))
    );
  }
}

/** Allocate a node id from the freelist or pool bump pointer, storing the id in W-RET0. */
// local
/** @param {bigint[]} w @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelAllocNode(w) {
  const fh = al_vec_ref(w, acr_ets_wheel__wOffFree());
  if ((fh >= 0n)) {
    const nf = al_vec_ref(w, al_wrap((acr_ets_wheel__nodeBase(fh) + 2n)));
    return i64VecSet(i64VecSet(w, acr_ets_wheel__wOffFree(), nf), acr_ets_wheel__wOffRet0(), fh);
  } else {
    const plen = al_vec_ref(w, acr_ets_wheel__wOffPlen());
    const pcap = al_vec_ref(w, acr_ets_wheel__wOffPcap());
    const w1 = ((plen >= pcap) ? acr_ets_wheel__wheelGrow(w) : w); // !unique
    return i64VecSet(
      i64VecSet(w1, acr_ets_wheel__wOffPlen(), al_wrap((plen + 1n))),
      acr_ets_wheel__wOffRet0(),
      plen
    );
  }
}

/** Push detached node nid onto the freelist. */
// local
/** @param {bigint[]} w @param {bigint} nid @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelFreeNode(w, nid) {
  const fh = al_vec_ref(w, acr_ets_wheel__wOffFree());
  const nb = acr_ets_wheel__nodeBase(nid);
  return i64VecSet(
    i64VecSet(
      i64VecSet(w, al_wrap((nb + 2n)), fh),
      al_wrap((nb + 3n)),
      acr_ets_wheel__packMeta(acr_ets_wheel__wBktNone(), -1n)
    ),
    acr_ets_wheel__wOffFree(),
    nid
  );
}

/** Unlink a pending expired node nid from the doubly-linked W-EXP-HEAD list in O(1). */
// local
/** @param {bigint[]} w @param {bigint} nid @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelUnlinkExp(w, nid) {
  const nb = acr_ets_wheel__nodeBase(nid);
  const prev = al_vec_ref(w, al_wrap((nb + 1n)));
  const nxt = al_vec_ref(w, al_wrap((nb + 2n)));
  const meta = al_vec_ref(w, al_wrap((nb + 3n)));
  const ec = al_vec_ref(w, acr_ets_wheel__wOffExpCnt());
  const w1 = (
    (prev >= 0n)
      ? i64VecSet(w, al_wrap((acr_ets_wheel__nodeBase(prev) + 2n)), nxt)
      : i64VecSet(w, acr_ets_wheel__wOffExpHead(), nxt)
  ); // !unique
  const w2 = ((nxt >= 0n) ? i64VecSet(w1, al_wrap((acr_ets_wheel__nodeBase(nxt) + 1n)), prev) : w1); // !unique
  return i64VecSet(
    i64VecSet(w2, acr_ets_wheel__wOffExpCnt(), ((ec > 0n) ? al_wrap((ec - 1n)) : 0n)),
    al_wrap((nb + 3n)),
    acr_ets_wheel__packMeta(acr_ets_wheel__wBktNone(), acr_ets_wheel__metaHt(meta))
  );
}

/** Schedule or refresh a TTL for ht-slot; returns new/reused nid in wheel-ret0. */
/** @param {bigint[]} w @param {bigint} oldNid @param {bigint} ht @param {bigint} exp @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelSchedule(w, oldNid, ht, exp) {
  const cur = al_vec_ref(w, acr_ets_wheel__wOffCur());
  const bkt = acr_ets_wheel__bucketFor(cur, exp);
  const obkt = (
    al_truthy(acr_ets_wheel__validNidP(w, oldNid))
      ? acr_ets_wheel__metaBkt(al_vec_ref(w, al_wrap((acr_ets_wheel__nodeBase(oldNid) + 3n))))
      : acr_ets_wheel__wBktNone()
  );
  if ((obkt < 161n)) {
    const w1 = acr_ets_wheel__wheelUnlink(w, oldNid); // !unique
    const w2 = acr_ets_wheel__wheelLink(w1, oldNid, bkt, ht, exp); // !unique
    return i64VecSet(w2, acr_ets_wheel__wOffRet0(), oldNid);
  } else if ((obkt === acr_ets_wheel__wBktExp())) {
    const w1 = acr_ets_wheel__wheelUnlinkExp(w, oldNid); // !unique
    const w2 = acr_ets_wheel__wheelLink(w1, oldNid, bkt, ht, exp); // !unique
    const live = al_vec_ref(w2, acr_ets_wheel__wOffLive());
    return i64VecSet(
      i64VecSet(w2, acr_ets_wheel__wOffLive(), al_wrap((live + 1n))),
      acr_ets_wheel__wOffRet0(),
      oldNid
    );
  } else {
    const w1 = acr_ets_wheel__wheelAllocNode(w); // !unique
    const nid = al_vec_ref(w1, acr_ets_wheel__wOffRet0());
    const w2 = acr_ets_wheel__wheelLink(w1, nid, bkt, ht, exp); // !unique
    const live = al_vec_ref(w2, acr_ets_wheel__wOffLive());
    return i64VecSet(
      i64VecSet(w2, acr_ets_wheel__wOffLive(), al_wrap((live + 1n))),
      acr_ets_wheel__wOffRet0(),
      nid
    );
  }
}

/** Cancel an active or pending-expired TTL node in O(1) and return it to the freelist (idempotent on free/unallocated nodes). */
/** @param {bigint[]} w @param {bigint} nid @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelCancel(w, nid) {
  if ((!(al_truthy(acr_ets_wheel__validNidP(w, nid))))) {
    return w;
  } else {
    const bkt = acr_ets_wheel__metaBkt(al_vec_ref(w, al_wrap((acr_ets_wheel__nodeBase(nid) + 3n))));
    if ((bkt === acr_ets_wheel__wBktNone())) {
      return w;
    } else if ((bkt === acr_ets_wheel__wBktExp())) {
      return acr_ets_wheel__wheelFreeNode(acr_ets_wheel__wheelUnlinkExp(w, nid), nid);
    } else {
      const w1 = acr_ets_wheel__wheelUnlink(w, nid); // !unique
      const w2 = acr_ets_wheel__wheelFreeNode(w1, nid); // !unique
      const live = al_vec_ref(w2, acr_ets_wheel__wOffLive());
      return i64VecSet(w2, acr_ets_wheel__wOffLive(), ((live > 0n) ? al_wrap((live - 1n)) : 0n));
    }
  }
}

/** Build a 32-bit cyclic inclusive mask over buckets [lo..hi] modulo 32. */
// local
/** @param {bigint} lo @param {bigint} hi @returns {bigint} */
function acr_ets_wheel__rangeMask32(lo, hi) {
  if ((lo <= hi)) {
    return al_wrap((al_wrap((al_wrap((1n << (al_wrap((al_wrap((hi - lo)) + 1n)) & 63n))) - 1n)) << (lo & 63n)));
  } else {
    const hiMask = al_wrap((al_wrap((al_wrap((1n << (al_wrap((32n - lo)) & 63n))) - 1n)) << (lo & 63n)));
    const loMask = al_wrap((al_wrap((1n << (al_wrap((hi + 1n)) & 63n))) - 1n));
    return (hiMask | loMask);
  }
}

/** Walk a detached bucket chain: queue exp <= now nodes on doubly-linked W-EXP-HEAD and re-insert survivors at now. */
// local
/** @param {bigint[]} w @param {bigint} nid @param {bigint} now @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__drainChain(w, nid, now) {
  if ((nid < 0n)) {
    return w;
  } else {
    const nb = acr_ets_wheel__nodeBase(nid);
    const exp = al_vec_ref(w, nb);
    const nxt = al_vec_ref(w, al_wrap((nb + 2n)));
    const ht = acr_ets_wheel__metaHt(al_vec_ref(w, al_wrap((nb + 3n))));
    if ((exp <= now)) {
      const eh = al_vec_ref(w, acr_ets_wheel__wOffExpHead());
      const ec = al_vec_ref(w, acr_ets_wheel__wOffExpCnt());
      const live = al_vec_ref(w, acr_ets_wheel__wOffLive());
      const w1 = i64VecSet(
        i64VecSet(i64VecSet(w, al_wrap((nb + 1n)), -1n), al_wrap((nb + 2n)), eh),
        al_wrap((nb + 3n)),
        acr_ets_wheel__packMeta(acr_ets_wheel__wBktExp(), ht)
      ); // !unique
      const w1b = ((eh >= 0n) ? i64VecSet(w1, al_wrap((acr_ets_wheel__nodeBase(eh) + 1n)), nid) : w1); // !unique
      const w2 = i64VecSet(
        i64VecSet(
          i64VecSet(w1b, acr_ets_wheel__wOffExpHead(), nid),
          acr_ets_wheel__wOffExpCnt(),
          al_wrap((ec + 1n))
        ),
        acr_ets_wheel__wOffLive(),
        ((live > 0n) ? al_wrap((live - 1n)) : 0n)
      ); // !unique
      return acr_ets_wheel__drainChain(w2, nxt, now);
    } else {
      const bkt = acr_ets_wheel__bucketFor(now, exp);
      const w1 = acr_ets_wheel__wheelLink(w, nid, bkt, ht, exp); // !unique
      return acr_ets_wheel__drainChain(w1, nxt, now);
    }
  }
}

/** Drain all non-empty buckets indicated by bitmask todo within wheel level lvl. */
// local
/** @param {bigint[]} w @param {bigint} lvl @param {bigint} todo @param {bigint} now @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__sweepMask(w, lvl, todo, now) {
  if ((todo === 0n)) {
    return w;
  } else {
    const bitIdx = i64Ctz(todo);
    const bkt = al_wrap((al_wrap((lvl << 5n)) + bitIdx));
    const bOff = al_wrap((acr_ets_wheel__wOffBuckets() + bkt));
    const head_2 = al_vec_ref(w, bOff);
    const bmOff = al_wrap((acr_ets_wheel__wOffBm0() + lvl));
    const bm = (al_vec_ref(w, bmOff) & (4294967295n ^ al_wrap((1n << (bitIdx & 63n)))));
    const w1 = i64VecSet(i64VecSet(w, bOff, -1n), bmOff, bm); // !unique
    const w2 = acr_ets_wheel__drainChain(w1, head_2, now); // !unique
    return acr_ets_wheel__sweepMask(w2, lvl, (todo & al_wrap((todo - 1n))), now);
  }
}

/** Sweep one wheel level (0..4) across all slots crossed when advancing from cur to now. */
// local
/** @param {bigint[]} w @param {bigint} lvl @param {bigint} cur @param {bigint} now @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__sweepLevel(w, lvl, cur, now) {
  const shift = al_wrap((lvl * 5n));
  const cLo = (cur >> (shift & 63n));
  const cHi = (now >> (shift & 63n));
  if ((cHi <= cLo)) {
    return w;
  } else {
    const bm = al_vec_ref(w, al_wrap((acr_ets_wheel__wOffBm0() + lvl)));
    if ((bm === 0n)) {
      return w;
    } else {
      const ovf = (al_bool((cLo < 0n)) && al_bool((cHi > al_wrap((1152921504606846975n + cLo)))));
      const todo = (
        (al_truthy(ovf) || (al_wrap((cHi - cLo)) >= 32n))
          ? bm
          : (bm & acr_ets_wheel__rangeMask32((al_wrap((cLo + 1n)) & 31n), (cHi & 31n)))
      );
      return acr_ets_wheel__sweepMask(w, lvl, todo, now);
    }
  }
}

/** Sweep the overflow bucket whenever now crosses a 2^25-tick boundary beyond cur. */
// local
/** @param {bigint[]} w @param {bigint} cur @param {bigint} now @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__sweepOverflow(w, cur, now) {
  if (((now >> 25n) <= (cur >> 25n))) {
    return w;
  } else {
    const bOff = al_wrap((acr_ets_wheel__wOffBuckets() + acr_ets_wheel__wBktOvf()));
    const head_2 = al_vec_ref(w, bOff);
    if ((head_2 < 0n)) {
      return w;
    } else {
      return acr_ets_wheel__drainChain(i64VecSet(w, bOff, -1n), head_2, now);
    }
  }
}

/** Advance the timing wheel to now, queuing all due entries onto W-EXP-HEAD in O(1) idle / O(K) due. */
/** @param {bigint[]} w @param {bigint} now @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelAdvance(w, now) {
  const cur = al_vec_ref(w, acr_ets_wheel__wOffCur());
  if ((now <= cur)) {
    return w;
  } else if ((al_vec_ref(w, acr_ets_wheel__wOffLive()) === 0n)) {
    return i64VecSet(w, acr_ets_wheel__wOffCur(), now);
  } else {
    const w0 = acr_ets_wheel__sweepLevel(w, 0n, cur, now); // !unique
    const w1 = acr_ets_wheel__sweepLevel(w0, 1n, cur, now); // !unique
    const w2 = acr_ets_wheel__sweepLevel(w1, 2n, cur, now); // !unique
    const w3 = acr_ets_wheel__sweepLevel(w2, 3n, cur, now); // !unique
    const w4 = acr_ets_wheel__sweepLevel(w3, 4n, cur, now); // !unique
    const w5 = acr_ets_wheel__sweepOverflow(w4, cur, now); // !unique
    return i64VecSet(w5, acr_ets_wheel__wOffCur(), now);
  }
}

/** Pop one expired node from W-EXP-HEAD, free it, and return (ht-slot in ret0, nid in ret1; -1 when empty). */
/** @param {bigint[]} w @unique w: !i64-vec, -> !i64-vec @returns {bigint[]} */
function acr_ets_wheel__wheelPopExpired(w) {
  const eh = al_vec_ref(w, acr_ets_wheel__wOffExpHead());
  if ((eh < 0n)) {
    return i64VecSet(i64VecSet(w, acr_ets_wheel__wOffRet0(), -1n), acr_ets_wheel__wOffRet1(), -1n);
  } else {
    const nb = acr_ets_wheel__nodeBase(eh);
    const nxt = al_vec_ref(w, al_wrap((nb + 2n)));
    const ht = acr_ets_wheel__metaHt(al_vec_ref(w, al_wrap((nb + 3n))));
    const ec = al_vec_ref(w, acr_ets_wheel__wOffExpCnt());
    const w0 = ((nxt >= 0n) ? i64VecSet(w, al_wrap((acr_ets_wheel__nodeBase(nxt) + 1n)), -1n) : w); // !unique
    const w1 = i64VecSet(
      i64VecSet(w0, acr_ets_wheel__wOffExpHead(), nxt),
      acr_ets_wheel__wOffExpCnt(),
      ((ec > 0n) ? al_wrap((ec - 1n)) : 0n)
    ); // !unique
    const w2 = acr_ets_wheel__wheelFreeNode(w1, eh); // !unique
    return i64VecSet(i64VecSet(w2, acr_ets_wheel__wOffRet0(), ht), acr_ets_wheel__wOffRet1(), eh);
  }
}

