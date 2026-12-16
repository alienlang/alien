// [Alien pure view (go) | 51 fns, 0 structs | 0 effectful]
package acr_ets_wheel

// Alien semantics helpers used below
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alVecRef(v any, i int64) any { return alAt(v, i) }

// module acr_ets_wheel

// export: wheel-new, wheel-cur, wheel-live, wheel-ret0, wheel-ret1, wheel-exp-cnt, wheel-exp-head, wheel-can-alloc-p, wheel-node-exp, wheel-node-ht, wheel-set-ht, wheel-schedule, wheel-cancel, wheel-advance, wheel-pop-expired

// Arena header offset: current monotonic tick cursor.
// local
func wOffCur() int64 {
	return 0
}

// Arena header offset: active scheduled TTL node count.
// local
func wOffLive() int64 {
	return 1
}

// Arena header offset: allocated node pool capacity.
// local
func wOffPcap() int64 {
	return 2
}

// Arena header offset: bump high-water mark of pool nodes.
// local
func wOffPlen() int64 {
	return 3
}

// Arena header offset: freelist head node id (-1 if empty).
// local
func wOffFree() int64 {
	return 4
}

// Arena header offset: Level 0 occupancy bitmap (Levels 0..4 occupy 5..9).
// local
func wOffBm0() int64 {
	return 5
}

// Arena header offset: scratch return slot 0.
// local
func wOffRet0() int64 {
	return 10
}

// Arena header offset: scratch return slot 1.
// local
func wOffRet1() int64 {
	return 11
}

// Arena header offset: head of pending expired node list (-1 if empty).
// local
func wOffExpHead() int64 {
	return 12
}

// Arena header offset: count of nodes waiting on the expired list.
// local
func wOffExpCnt() int64 {
	return 13
}

// Arena offset: start of the 161 bucket head pointers (5*32 + 1 overflow).
// local
func wOffBuckets() int64 {
	return 16
}

// Arena offset: start of the 4-word-per-node pool.
// local
func wOffPool() int64 {
	return 177
}

// Bucket index for overflow entries (>= 2^25 ticks ahead).
// local
func wBktOvf() int64 {
	return 160
}

// Sentinel bucket id marking a node queued on the expired list.
// local
func wBktExp() int64 {
	return 254
}

// Sentinel bucket id marking a detached or free node.
// local
func wBktNone() int64 {
	return 255
}

// Hard maximum pool node count per wheel (177 + 4*4194304 <= 33554432).
// local
func wMaxPcap() int64 {
	return 4194304
}

// Round n up to a power of two in [16, w-max-pcap].
// local
func nextPow2(n int64, p int64) int64 {
	if ((p >= n) || (p >= wMaxPcap())) {
		return p
	} else if (n >= wMaxPcap()) {
		return wMaxPcap()
	} else {
		return alWrap(alShl(1, alWrap((64 - i64Clz(alWrap((n - 1)))))))
	}
}

// Initialize all 161 bucket heads to -1 (empty).
// local
// !unique: w: !i64-vec, -> !i64-vec
func initBuckets(w []int64, i int64) []int64 {
	if (i >= 161) {
		return w
	} else {
		return initBuckets(i64VecSet(w, alWrap((wOffBuckets() + i)), -1), alWrap((i + 1)))
	}
}

// Create a fresh timing wheel at start-tick with initial pool capacity init-cap.
// !unique: -> !i64-vec
func wheelNew(startTick int64, initCap int64) []int64 {
	pcap := nextPow2(func() any { if (initCap < 16) { return 16 }; return initCap }(), 16)
	var w0 []int64 = i64VecMake(alWrap((wOffPool() + alWrap(alShl(pcap, 2)))), 0) // !unique
	var w1 []int64 = i64VecSet(i64VecSet(i64VecSet(w0, wOffCur(), startTick), wOffPcap(), pcap), wOffFree(), -1) // !unique
	var w2 []int64 = i64VecSet(w1, wOffExpHead(), -1) // !unique
	return initBuckets(w2, 0)
}

// Return the wheel's current tick cursor.
// &borrow: w: &i64-vec
func wheelCur(w []int64) int64 {
	return alVecRef(w, wOffCur())
}

// Return the count of active scheduled TTL nodes.
// &borrow: w: &i64-vec
func wheelLive(w []int64) int64 {
	return alVecRef(w, wOffLive())
}

// Read scratch return slot 0 (allocated node id or popped ht-slot).
// &borrow: w: &i64-vec
func wheelRet0(w []int64) int64 {
	return alVecRef(w, wOffRet0())
}

// Read scratch return slot 1 (popped node id or metadata).
// &borrow: w: &i64-vec
func wheelRet1(w []int64) int64 {
	return alVecRef(w, wOffRet1())
}

// Return the number of due nodes waiting on the expired list.
// &borrow: w: &i64-vec
func wheelExpCnt(w []int64) int64 {
	return alVecRef(w, wOffExpCnt())
}

// Return the head node id of the pending expired list (-1 if empty).
// &borrow: w: &i64-vec
func wheelExpHead(w []int64) int64 {
	return alVecRef(w, wOffExpHead())
}

// True iff allocating one new wheel node will succeed without hitting the 4,194,304-node cap.
// &borrow: w: &i64-vec
func wheelCanAllocP(w []int64) bool {
	return ((alVecRef(w, wOffFree()) >= 0) ||
		(alVecRef(w, wOffPlen()) < alVecRef(w, wOffPcap())) ||
		(alVecRef(w, wOffPcap()) < wMaxPcap()))
}

// Base word index of node nid inside the wheel arena.
// local
func nodeBase(nid int64) int64 {
	return alWrap((wOffPool() + alWrap(alShl(nid, 2))))
}

// Pack bucket id (0..255) and hash-table slot (-2..2^28) into one positive fixnum.
// local
func packMeta(bkt int64, ht int64) int64 {
	return (alWrap(alShl((bkt & 255), 32)) | (alWrap((ht + 4)) & 4294967295))
}

// Extract bucket id from packed node metadata.
// local
func metaBkt(m int64) int64 {
	return (alShr(m, 32) & 255)
}

// Extract hash-table slot from packed node metadata.
// local
func metaHt(m int64) int64 {
	return alWrap(((m & 4294967295) - 4))
}

// True iff nid is an allocated node index in [0, plen).
// local
// &borrow: w: &i64-vec
func validNidP(w []int64, nid int64) bool {
	return ((nid >= 0) && (nid < alVecRef(w, wOffPlen())))
}

// Return the exact expiration tick stored for node nid, or 0 when nid is out of bounds or unallocated.
// &borrow: w: &i64-vec
func wheelNodeExp(w []int64, nid int64) int64 {
	if alTruthy(validNidP(w, nid)) {
		return alVecRef(w, nodeBase(nid))
	} else {
		return 0
	}
}

// Return the hash-table slot back-pointer stored for node nid, or -1 when nid is out of bounds or unallocated.
// &borrow: w: &i64-vec
func wheelNodeHt(w []int64, nid int64) int64 {
	if alTruthy(validNidP(w, nid)) {
		return metaHt(alVecRef(w, alWrap((nodeBase(nid) + 3))))
	} else {
		return -1
	}
}

// Update only the hash-table slot back-pointer of node nid after a shift or rehash.
// !unique: w: !i64-vec, -> !i64-vec
func wheelSetHt(w []int64, nid int64, newHt int64) []int64 {
	if (!(alTruthy(validNidP(w, nid)))) {
		return w
	} else {
		off := alWrap((nodeBase(nid) + 3))
		bkt := metaBkt(alVecRef(w, off))
		return i64VecSet(w, off, packMeta(bkt, newHt))
	}
}

// Compute target bucket index (0..160) for exp across the 5 wheel levels + overflow (handles exp <= cur & 61-bit delta overflow).
// local
func bucketFor(cur int64, exp int64) int64 {
	if (exp <= cur) {
		return (alWrap((cur + 1)) & 31)
	} else if ((cur < 0) && (exp > alWrap((1152921504606846975 + cur)))) {
		return wBktOvf()
	} else {
		d := alWrap((exp - cur))
		if (d < 32) {
			return (exp & 31)
		} else if (d < 1024) {
			return alWrap((32 + (alShr(exp, 5) & 31)))
		} else if (d < 32768) {
			return alWrap((64 + (alShr(exp, 10) & 31)))
		} else if (d < 1048576) {
			return alWrap((96 + (alShr(exp, 15) & 31)))
		} else if (d < 33554432) {
			return alWrap((128 + (alShr(exp, 20) & 31)))
		} else {
			return wBktOvf()
		}
	}
}

// Copy n words from src into dst in place.
// local
// !unique: dst: !i64-vec, -> !i64-vec
// &borrow: src: &i64-vec
func copyWords(src []int64, dst []int64, i int64, n int64) []int64 {
	if (i >= n) {
		return dst
	} else {
		return copyWords(src, i64VecSet(dst, i, alVecRef(src, i)), alWrap((i + 1)), n)
	}
}

// Double the timing-wheel node pool capacity while preserving all live bucket links and indices.
// local
// !unique: w: !i64-vec, -> !i64-vec
func wheelGrow(w []int64) []int64 {
	pcap := alVecRef(w, wOffPcap())
	if (pcap >= wMaxPcap()) {
		panic("acr_ets_wheel: pool capacity exceeded")
	} else {
		ncap := alWrap(alShl(pcap, 1))
		oldWords := alWrap((wOffPool() + alWrap(alShl(pcap, 2))))
		var nw []int64 = copyWords(w, i64VecMake(alWrap((wOffPool() + alWrap(alShl(ncap, 2)))), 0), 0, oldWords) // !unique
		return i64VecSet(nw, wOffPcap(), ncap)
	}
}

// Link node nid at the head of bucket bkt and mark its level occupancy bitmap bit.
// local
// !unique: w: !i64-vec, -> !i64-vec
func wheelLink(w []int64, nid int64, bkt int64, ht int64, exp int64) []int64 {
	bOff := alWrap((wOffBuckets() + bkt))
	oldHead := alVecRef(w, bOff)
	nb := nodeBase(nid)
	var w1 []int64 = i64VecSet(
		i64VecSet(i64VecSet(i64VecSet(w, nb, exp), alWrap((nb + 1)), -1), alWrap((nb + 2)), oldHead),
		alWrap((nb + 3)),
		packMeta(bkt, ht),
	) // !unique
	var w2 []int64 = func() any { if (oldHead >= 0) { return i64VecSet(w1, alWrap((nodeBase(oldHead) + 1)), nid) }; return w1 }() // !unique
	var w3 []int64 = i64VecSet(w2, bOff, nid) // !unique
	if ((bkt < wBktOvf()) && (oldHead < 0)) {
		bmOff := alWrap((wOffBm0() + alShr(bkt, 5)))
		bit := alWrap(alShl(1, (bkt & 31)))
		oldBm := alVecRef(w3, bmOff)
		return i64VecSet(w3, bmOff, (oldBm | bit))
	} else {
		return w3
	}
}

// Unlink node nid from its current bucket in O(1), clearing the bitmap bit if the bucket empties.
// local
// !unique: w: !i64-vec, -> !i64-vec
func wheelUnlink(w []int64, nid int64) []int64 {
	nb := nodeBase(nid)
	meta := alVecRef(w, alWrap((nb + 3)))
	bkt := metaBkt(meta)
	if (bkt >= 161) {
		return w
	} else {
		prev := alVecRef(w, alWrap((nb + 1)))
		nxt := alVecRef(w, alWrap((nb + 2)))
		var w1 []int64 = func() any {
			if (prev >= 0) {
				return i64VecSet(w, alWrap((nodeBase(prev) + 2)), nxt)
			} else {
				bOff := alWrap((wOffBuckets() + bkt))
				var wa []int64 = i64VecSet(w, bOff, nxt) // !unique
				if ((nxt < 0) && (bkt < wBktOvf())) {
					bmOff := alWrap((wOffBm0() + alShr(bkt, 5)))
					bit := alWrap(alShl(1, (bkt & 31)))
					oldBm := alVecRef(wa, bmOff)
					return i64VecSet(wa, bmOff, (oldBm & (4294967295 ^ bit)))
				} else {
					return wa
				}
			}
		}() // !unique
		var w2 []int64 = func() any { if (nxt >= 0) { return i64VecSet(w1, alWrap((nodeBase(nxt) + 1)), prev) }; return w1 }() // !unique
		return i64VecSet(w2, alWrap((nb + 3)), packMeta(wBktNone(), metaHt(meta)))
	}
}

// Allocate a node id from the freelist or pool bump pointer, storing the id in W-RET0.
// local
// !unique: w: !i64-vec, -> !i64-vec
func wheelAllocNode(w []int64) []int64 {
	fh := alVecRef(w, wOffFree())
	if (fh >= 0) {
		nf := alVecRef(w, alWrap((nodeBase(fh) + 2)))
		return i64VecSet(i64VecSet(w, wOffFree(), nf), wOffRet0(), fh)
	} else {
		plen := alVecRef(w, wOffPlen())
		pcap := alVecRef(w, wOffPcap())
		var w1 []int64 = func() any { if (plen >= pcap) { return wheelGrow(w) }; return w }() // !unique
		return i64VecSet(i64VecSet(w1, wOffPlen(), alWrap((plen + 1))), wOffRet0(), plen)
	}
}

// Push detached node nid onto the freelist.
// local
// !unique: w: !i64-vec, -> !i64-vec
func wheelFreeNode(w []int64, nid int64) []int64 {
	fh := alVecRef(w, wOffFree())
	nb := nodeBase(nid)
	return i64VecSet(
		i64VecSet(i64VecSet(w, alWrap((nb + 2)), fh), alWrap((nb + 3)), packMeta(wBktNone(), -1)),
		wOffFree(),
		nid,
	)
}

// Unlink a pending expired node nid from the doubly-linked W-EXP-HEAD list in O(1).
// local
// !unique: w: !i64-vec, -> !i64-vec
func wheelUnlinkExp(w []int64, nid int64) []int64 {
	nb := nodeBase(nid)
	prev := alVecRef(w, alWrap((nb + 1)))
	nxt := alVecRef(w, alWrap((nb + 2)))
	meta := alVecRef(w, alWrap((nb + 3)))
	ec := alVecRef(w, wOffExpCnt())
	var w1 []int64 = func() any { if (prev >= 0) { return i64VecSet(w, alWrap((nodeBase(prev) + 2)), nxt) }; return i64VecSet(w, wOffExpHead(), nxt) }() // !unique
	var w2 []int64 = func() any { if (nxt >= 0) { return i64VecSet(w1, alWrap((nodeBase(nxt) + 1)), prev) }; return w1 }() // !unique
	return i64VecSet(
		i64VecSet(w2, wOffExpCnt(), func() any { if (ec > 0) { return alWrap((ec - 1)) }; return 0 }()),
		alWrap((nb + 3)),
		packMeta(wBktNone(), metaHt(meta)),
	)
}

// Schedule or refresh a TTL for ht-slot; returns new/reused nid in wheel-ret0.
// !unique: w: !i64-vec, -> !i64-vec
func wheelSchedule(w []int64, oldNid int64, ht int64, exp int64) []int64 {
	cur := alVecRef(w, wOffCur())
	bkt := bucketFor(cur, exp)
	obkt := func() any { if alTruthy(validNidP(w, oldNid)) { return metaBkt(alVecRef(w, alWrap((nodeBase(oldNid) + 3)))) }; return wBktNone() }()
	if (obkt < 161) {
		var w1 []int64 = wheelUnlink(w, oldNid) // !unique
		var w2 []int64 = wheelLink(w1, oldNid, bkt, ht, exp) // !unique
		return i64VecSet(w2, wOffRet0(), oldNid)
	} else if (obkt == wBktExp()) {
		var w1 []int64 = wheelUnlinkExp(w, oldNid) // !unique
		var w2 []int64 = wheelLink(w1, oldNid, bkt, ht, exp) // !unique
		live := alVecRef(w2, wOffLive())
		return i64VecSet(i64VecSet(w2, wOffLive(), alWrap((live + 1))), wOffRet0(), oldNid)
	} else {
		var w1 []int64 = wheelAllocNode(w) // !unique
		nid := alVecRef(w1, wOffRet0())
		var w2 []int64 = wheelLink(w1, nid, bkt, ht, exp) // !unique
		live := alVecRef(w2, wOffLive())
		return i64VecSet(i64VecSet(w2, wOffLive(), alWrap((live + 1))), wOffRet0(), nid)
	}
}

// Cancel an active or pending-expired TTL node in O(1) and return it to the freelist (idempotent on free/unallocated nodes).
// !unique: w: !i64-vec, -> !i64-vec
func wheelCancel(w []int64, nid int64) []int64 {
	if (!(alTruthy(validNidP(w, nid)))) {
		return w
	} else {
		bkt := metaBkt(alVecRef(w, alWrap((nodeBase(nid) + 3))))
		if (bkt == wBktNone()) {
			return w
		} else if (bkt == wBktExp()) {
			return wheelFreeNode(wheelUnlinkExp(w, nid), nid)
		} else {
			var w1 []int64 = wheelUnlink(w, nid) // !unique
			var w2 []int64 = wheelFreeNode(w1, nid) // !unique
			live := alVecRef(w2, wOffLive())
			return i64VecSet(
				w2,
				wOffLive(),
				func() any { if (live > 0) { return alWrap((live - 1)) }; return 0 }(),
			)
		}
	}
}

// Build a 32-bit cyclic inclusive mask over buckets [lo..hi] modulo 32.
// local
func rangeMask32(lo int64, hi int64) int64 {
	if (lo <= hi) {
		return alWrap(alShl(alWrap((alWrap(alShl(1, alWrap((alWrap((hi - lo)) + 1)))) - 1)), lo))
	} else {
		hiMask := alWrap(alShl(alWrap((alWrap(alShl(1, alWrap((32 - lo)))) - 1)), lo))
		loMask := alWrap((alWrap(alShl(1, alWrap((hi + 1)))) - 1))
		return (hiMask | loMask)
	}
}

// Walk a detached bucket chain: queue exp <= now nodes on doubly-linked W-EXP-HEAD and re-insert survivors at now.
// local
// !unique: w: !i64-vec, -> !i64-vec
func drainChain(w []int64, nid int64, now int64) []int64 {
	if (nid < 0) {
		return w
	} else {
		nb := nodeBase(nid)
		exp := alVecRef(w, nb)
		nxt := alVecRef(w, alWrap((nb + 2)))
		ht := metaHt(alVecRef(w, alWrap((nb + 3))))
		if (exp <= now) {
			eh := alVecRef(w, wOffExpHead())
			ec := alVecRef(w, wOffExpCnt())
			live := alVecRef(w, wOffLive())
			var w1 []int64 = i64VecSet(
				i64VecSet(i64VecSet(w, alWrap((nb + 1)), -1), alWrap((nb + 2)), eh),
				alWrap((nb + 3)),
				packMeta(wBktExp(), ht),
			) // !unique
			var w1b []int64 = func() any { if (eh >= 0) { return i64VecSet(w1, alWrap((nodeBase(eh) + 1)), nid) }; return w1 }() // !unique
			var w2 []int64 = i64VecSet(
				i64VecSet(i64VecSet(w1b, wOffExpHead(), nid), wOffExpCnt(), alWrap((ec + 1))),
				wOffLive(),
				func() any { if (live > 0) { return alWrap((live - 1)) }; return 0 }(),
			) // !unique
			return drainChain(w2, nxt, now)
		} else {
			bkt := bucketFor(now, exp)
			var w1 []int64 = wheelLink(w, nid, bkt, ht, exp) // !unique
			return drainChain(w1, nxt, now)
		}
	}
}

// Drain all non-empty buckets indicated by bitmask todo within wheel level lvl.
// local
// !unique: w: !i64-vec, -> !i64-vec
func sweepMask(w []int64, lvl int64, todo int64, now int64) []int64 {
	if (todo == 0) {
		return w
	} else {
		bitIdx := i64Ctz(todo)
		bkt := alWrap((alWrap(alShl(lvl, 5)) + bitIdx))
		bOff := alWrap((wOffBuckets() + bkt))
		head := alVecRef(w, bOff)
		bmOff := alWrap((wOffBm0() + lvl))
		bm := (alVecRef(w, bmOff) & (4294967295 ^ alWrap(alShl(1, bitIdx))))
		var w1 []int64 = i64VecSet(i64VecSet(w, bOff, -1), bmOff, bm) // !unique
		var w2 []int64 = drainChain(w1, head, now) // !unique
		return sweepMask(w2, lvl, (todo & alWrap((todo - 1))), now)
	}
}

// Sweep one wheel level (0..4) across all slots crossed when advancing from cur to now.
// local
// !unique: w: !i64-vec, -> !i64-vec
func sweepLevel(w []int64, lvl int64, cur int64, now int64) []int64 {
	shift := alWrap((lvl * 5))
	cLo := alShr(cur, shift)
	cHi := alShr(now, shift)
	if (cHi <= cLo) {
		return w
	} else {
		bm := alVecRef(w, alWrap((wOffBm0() + lvl)))
		if (bm == 0) {
			return w
		} else {
			ovf := ((cLo < 0) && (cHi > alWrap((1152921504606846975 + cLo))))
			todo := func() any { if (alTruthy(ovf) || (alWrap((cHi - cLo)) >= 32)) { return bm }; return (bm & rangeMask32((alWrap((cLo + 1)) & 31), (cHi & 31))) }()
			return sweepMask(w, lvl, todo, now)
		}
	}
}

// Sweep the overflow bucket whenever now crosses a 2^25-tick boundary beyond cur.
// local
// !unique: w: !i64-vec, -> !i64-vec
func sweepOverflow(w []int64, cur int64, now int64) []int64 {
	if (alShr(now, 25) <= alShr(cur, 25)) {
		return w
	} else {
		bOff := alWrap((wOffBuckets() + wBktOvf()))
		head := alVecRef(w, bOff)
		if (head < 0) {
			return w
		} else {
			return drainChain(i64VecSet(w, bOff, -1), head, now)
		}
	}
}

// Advance the timing wheel to now, queuing all due entries onto W-EXP-HEAD in O(1) idle / O(K) due.
// !unique: w: !i64-vec, -> !i64-vec
func wheelAdvance(w []int64, now int64) []int64 {
	cur := alVecRef(w, wOffCur())
	if (now <= cur) {
		return w
	} else if (alVecRef(w, wOffLive()) == 0) {
		return i64VecSet(w, wOffCur(), now)
	} else {
		var w0 []int64 = sweepLevel(w, 0, cur, now) // !unique
		var w1 []int64 = sweepLevel(w0, 1, cur, now) // !unique
		var w2 []int64 = sweepLevel(w1, 2, cur, now) // !unique
		var w3 []int64 = sweepLevel(w2, 3, cur, now) // !unique
		var w4 []int64 = sweepLevel(w3, 4, cur, now) // !unique
		var w5 []int64 = sweepOverflow(w4, cur, now) // !unique
		return i64VecSet(w5, wOffCur(), now)
	}
}

// Pop one expired node from W-EXP-HEAD, free it, and return (ht-slot in ret0, nid in ret1; -1 when empty).
// !unique: w: !i64-vec, -> !i64-vec
func wheelPopExpired(w []int64) []int64 {
	eh := alVecRef(w, wOffExpHead())
	if (eh < 0) {
		return i64VecSet(i64VecSet(w, wOffRet0(), -1), wOffRet1(), -1)
	} else {
		nb := nodeBase(eh)
		nxt := alVecRef(w, alWrap((nb + 2)))
		ht := metaHt(alVecRef(w, alWrap((nb + 3))))
		ec := alVecRef(w, wOffExpCnt())
		var w0 []int64 = func() any { if (nxt >= 0) { return i64VecSet(w, alWrap((nodeBase(nxt) + 1)), -1) }; return w }() // !unique
		var w1 []int64 = i64VecSet(
			i64VecSet(w0, wOffExpHead(), nxt),
			wOffExpCnt(),
			func() any { if (ec > 0) { return alWrap((ec - 1)) }; return 0 }(),
		) // !unique
		var w2 []int64 = wheelFreeNode(w1, eh) // !unique
		return i64VecSet(i64VecSet(w2, wOffRet0(), ht), wOffRet1(), eh)
	}
}

