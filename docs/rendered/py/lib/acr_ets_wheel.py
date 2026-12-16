# [Alien pure view (python) | 51 fns, 0 structs | 0 effectful]
from __future__ import annotations
from collections.abc import Sequence
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_ets_wheel

# export: wheel-new, wheel-cur, wheel-live, wheel-ret0, wheel-ret1, wheel-exp-cnt, wheel-exp-head, wheel-can-alloc-p, wheel-node-exp, wheel-node-ht, wheel-set-ht, wheel-schedule, wheel-cancel, wheel-advance, wheel-pop-expired

# Arena header offset: current monotonic tick cursor.
# local
def acr_ets_wheel__w_off_cur() -> int:
    return 0

# Arena header offset: active scheduled TTL node count.
# local
def acr_ets_wheel__w_off_live() -> int:
    return 1

# Arena header offset: allocated node pool capacity.
# local
def acr_ets_wheel__w_off_pcap() -> int:
    return 2

# Arena header offset: bump high-water mark of pool nodes.
# local
def acr_ets_wheel__w_off_plen() -> int:
    return 3

# Arena header offset: freelist head node id (-1 if empty).
# local
def acr_ets_wheel__w_off_free() -> int:
    return 4

# Arena header offset: Level 0 occupancy bitmap (Levels 0..4 occupy 5..9).
# local
def acr_ets_wheel__w_off_bm0() -> int:
    return 5

# Arena header offset: scratch return slot 0.
# local
def acr_ets_wheel__w_off_ret0() -> int:
    return 10

# Arena header offset: scratch return slot 1.
# local
def acr_ets_wheel__w_off_ret1() -> int:
    return 11

# Arena header offset: head of pending expired node list (-1 if empty).
# local
def acr_ets_wheel__w_off_exp_head() -> int:
    return 12

# Arena header offset: count of nodes waiting on the expired list.
# local
def acr_ets_wheel__w_off_exp_cnt() -> int:
    return 13

# Arena offset: start of the 161 bucket head pointers (5*32 + 1 overflow).
# local
def acr_ets_wheel__w_off_buckets() -> int:
    return 16

# Arena offset: start of the 4-word-per-node pool.
# local
def acr_ets_wheel__w_off_pool() -> int:
    return 177

# Bucket index for overflow entries (>= 2^25 ticks ahead).
# local
def acr_ets_wheel__w_bkt_ovf() -> int:
    return 160

# Sentinel bucket id marking a node queued on the expired list.
# local
def acr_ets_wheel__w_bkt_exp() -> int:
    return 254

# Sentinel bucket id marking a detached or free node.
# local
def acr_ets_wheel__w_bkt_none() -> int:
    return 255

# Hard maximum pool node count per wheel (177 + 4*4194304 <= 33554432).
# local
def acr_ets_wheel__w_max_pcap() -> int:
    return 4194304

# Round n up to a power of two in [16, w-max-pcap].
# local
def acr_ets_wheel__next_pow2(n: int, p: int) -> int:
    if ((p >= n) or (p >= acr_ets_wheel__w_max_pcap())):
        return p
    elif (n >= acr_ets_wheel__w_max_pcap()):
        return acr_ets_wheel__w_max_pcap()
    else:
        return al_wrap((1 << (al_wrap((64 - i64_clz(al_wrap((n - 1))))) & 63)))

# Initialize all 161 bucket heads to -1 (empty).
# local
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__init_buckets(w: list[int], i: int) -> list[int]:
    if (i >= 161):
        return w
    else:
        return acr_ets_wheel__init_buckets(i64_vec_set(w, al_wrap((acr_ets_wheel__w_off_buckets() + i)), -1), al_wrap((i + 1)))

# Create a fresh timing wheel at start-tick with initial pool capacity init-cap.
# !unique: -> !i64-vec
def acr_ets_wheel__wheel_new(start_tick: int, init_cap: int) -> list[int]:
    pcap = acr_ets_wheel__next_pow2((16 if (init_cap < 16) else init_cap), 16)
    w0: list[int] = ([0] * (al_wrap((acr_ets_wheel__w_off_pool() + al_wrap((pcap << 2))))))  # !unique
    w1: list[int] = i64_vec_set(
        i64_vec_set(
            i64_vec_set(w0, acr_ets_wheel__w_off_cur(), start_tick),
            acr_ets_wheel__w_off_pcap(),
            pcap
        ),
        acr_ets_wheel__w_off_free(),
        -1
    )  # !unique
    w2: list[int] = i64_vec_set(w1, acr_ets_wheel__w_off_exp_head(), -1)  # !unique
    return acr_ets_wheel__init_buckets(w2, 0)

# Return the wheel's current tick cursor.
def acr_ets_wheel__wheel_cur(w: Sequence[int]) -> int:
    return al_vec_ref(w, acr_ets_wheel__w_off_cur())

# Return the count of active scheduled TTL nodes.
def acr_ets_wheel__wheel_live(w: Sequence[int]) -> int:
    return al_vec_ref(w, acr_ets_wheel__w_off_live())

# Read scratch return slot 0 (allocated node id or popped ht-slot).
def acr_ets_wheel__wheel_ret0(w: Sequence[int]) -> int:
    return al_vec_ref(w, acr_ets_wheel__w_off_ret0())

# Read scratch return slot 1 (popped node id or metadata).
def acr_ets_wheel__wheel_ret1(w: Sequence[int]) -> int:
    return al_vec_ref(w, acr_ets_wheel__w_off_ret1())

# Return the number of due nodes waiting on the expired list.
def acr_ets_wheel__wheel_exp_cnt(w: Sequence[int]) -> int:
    return al_vec_ref(w, acr_ets_wheel__w_off_exp_cnt())

# Return the head node id of the pending expired list (-1 if empty).
def acr_ets_wheel__wheel_exp_head(w: Sequence[int]) -> int:
    return al_vec_ref(w, acr_ets_wheel__w_off_exp_head())

# True iff allocating one new wheel node will succeed without hitting the 4,194,304-node cap.
def acr_ets_wheel__wheel_can_alloc_p(w: Sequence[int]) -> bool:
    return (
        al_bool((al_vec_ref(w, acr_ets_wheel__w_off_free()) >= 0)) or
        (
            al_bool((al_vec_ref(w, acr_ets_wheel__w_off_plen()) < al_vec_ref(w, acr_ets_wheel__w_off_pcap()))) or
            al_bool((al_vec_ref(w, acr_ets_wheel__w_off_pcap()) < acr_ets_wheel__w_max_pcap()))
        )
    )

# Base word index of node nid inside the wheel arena.
# local
def acr_ets_wheel__node_base(nid: int) -> int:
    return al_wrap((acr_ets_wheel__w_off_pool() + al_wrap((nid << 2))))

# Pack bucket id (0..255) and hash-table slot (-2..2^28) into one positive fixnum.
# local
def acr_ets_wheel__pack_meta(bkt: int, ht: int) -> int:
    return (al_wrap(((bkt & 255) << 32)) | (al_wrap((ht + 4)) & 4294967295))

# Extract bucket id from packed node metadata.
# local
def acr_ets_wheel__meta_bkt(m: int) -> int:
    return ((m >> 32) & 255)

# Extract hash-table slot from packed node metadata.
# local
def acr_ets_wheel__meta_ht(m: int) -> int:
    return al_wrap(((m & 4294967295) - 4))

# True iff nid is an allocated node index in [0, plen).
# local
def acr_ets_wheel__valid_nid_p(w: Sequence[int], nid: int) -> bool:
    return (al_bool((nid >= 0)) and al_bool((nid < al_vec_ref(w, acr_ets_wheel__w_off_plen()))))

# Return the exact expiration tick stored for node nid, or 0 when nid is out of bounds or unallocated.
def acr_ets_wheel__wheel_node_exp(w: Sequence[int], nid: int) -> int:
    if al_truthy(acr_ets_wheel__valid_nid_p(w, nid)):
        return al_vec_ref(w, acr_ets_wheel__node_base(nid))
    else:
        return 0

# Return the hash-table slot back-pointer stored for node nid, or -1 when nid is out of bounds or unallocated.
def acr_ets_wheel__wheel_node_ht(w: Sequence[int], nid: int) -> int:
    if al_truthy(acr_ets_wheel__valid_nid_p(w, nid)):
        return acr_ets_wheel__meta_ht(al_vec_ref(w, al_wrap((acr_ets_wheel__node_base(nid) + 3))))
    else:
        return -1

# Update only the hash-table slot back-pointer of node nid after a shift or rehash.
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__wheel_set_ht(w: list[int], nid: int, new_ht: int) -> list[int]:
    if (not al_truthy(acr_ets_wheel__valid_nid_p(w, nid))):
        return w
    else:
        off = al_wrap((acr_ets_wheel__node_base(nid) + 3))
        bkt = acr_ets_wheel__meta_bkt(al_vec_ref(w, off))
        return i64_vec_set(w, off, acr_ets_wheel__pack_meta(bkt, new_ht))

# Compute target bucket index (0..160) for exp across the 5 wheel levels + overflow (handles exp <= cur & 61-bit delta overflow).
# local
def acr_ets_wheel__bucket_for(cur: int, exp: int) -> int:
    if (exp <= cur):
        return (al_wrap((cur + 1)) & 31)
    elif ((cur < 0) and (exp > al_wrap((1152921504606846975 + cur)))):
        return acr_ets_wheel__w_bkt_ovf()
    else:
        d = al_wrap((exp - cur))
        if (d < 32):
            return (exp & 31)
        elif (d < 1024):
            return al_wrap((32 + ((exp >> 5) & 31)))
        elif (d < 32768):
            return al_wrap((64 + ((exp >> 10) & 31)))
        elif (d < 1048576):
            return al_wrap((96 + ((exp >> 15) & 31)))
        elif (d < 33554432):
            return al_wrap((128 + ((exp >> 20) & 31)))
        else:
            return acr_ets_wheel__w_bkt_ovf()

# Copy n words from src into dst in place.
# local
# !unique: dst: !i64-vec, -> !i64-vec
def acr_ets_wheel__copy_words(src: Sequence[int], dst: list[int], i: int, n: int) -> list[int]:
    if (i >= n):
        return dst
    else:
        return acr_ets_wheel__copy_words(src, i64_vec_set(dst, i, al_vec_ref(src, i)), al_wrap((i + 1)), n)

# Double the timing-wheel node pool capacity while preserving all live bucket links and indices.
# local
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__wheel_grow(w: list[int]) -> list[int]:
    pcap = al_vec_ref(w, acr_ets_wheel__w_off_pcap())
    if (pcap >= acr_ets_wheel__w_max_pcap()):
        raise RuntimeError("acr_ets_wheel: pool capacity exceeded")
    else:
        ncap = al_wrap((pcap << 1))
        old_words = al_wrap((acr_ets_wheel__w_off_pool() + al_wrap((pcap << 2))))
        nw: list[int] = acr_ets_wheel__copy_words(w, ([0] * (al_wrap((acr_ets_wheel__w_off_pool() + al_wrap((ncap << 2)))))), 0, old_words)  # !unique
        return i64_vec_set(nw, acr_ets_wheel__w_off_pcap(), ncap)

# Link node nid at the head of bucket bkt and mark its level occupancy bitmap bit.
# local
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__wheel_link(w: list[int], nid: int, bkt: int, ht: int, exp: int) -> list[int]:
    b_off = al_wrap((acr_ets_wheel__w_off_buckets() + bkt))
    old_head = al_vec_ref(w, b_off)
    nb = acr_ets_wheel__node_base(nid)
    w1: list[int] = i64_vec_set(
        i64_vec_set(
            i64_vec_set(i64_vec_set(w, nb, exp), al_wrap((nb + 1)), -1),
            al_wrap((nb + 2)),
            old_head
        ),
        al_wrap((nb + 3)),
        acr_ets_wheel__pack_meta(bkt, ht)
    )  # !unique
    w2: list[int] = (
        i64_vec_set(w1, al_wrap((acr_ets_wheel__node_base(old_head) + 1)), nid)
        if (old_head >= 0)
        else w1
    )  # !unique
    w3: list[int] = i64_vec_set(w2, b_off, nid)  # !unique
    if ((bkt < acr_ets_wheel__w_bkt_ovf()) and (old_head < 0)):
        bm_off = al_wrap((acr_ets_wheel__w_off_bm0() + (bkt >> 5)))
        bit = al_wrap((1 << ((bkt & 31) & 63)))
        old_bm = al_vec_ref(w3, bm_off)
        return i64_vec_set(w3, bm_off, (old_bm | bit))
    else:
        return w3

# Unlink node nid from its current bucket in O(1), clearing the bitmap bit if the bucket empties.
# local
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__wheel_unlink(w: list[int], nid: int) -> list[int]:
    nb = acr_ets_wheel__node_base(nid)
    meta = al_vec_ref(w, al_wrap((nb + 3)))
    bkt = acr_ets_wheel__meta_bkt(meta)
    if (bkt >= 161):
        return w
    else:
        prev = al_vec_ref(w, al_wrap((nb + 1)))
        nxt = al_vec_ref(w, al_wrap((nb + 2)))
        w1: list[int] = (
            i64_vec_set(w, al_wrap((acr_ets_wheel__node_base(prev) + 2)), nxt)
            if (prev >= 0)
            else (
                lambda b_off:
                    (
                        lambda wa:
                            (
                                (
                                    lambda bm_off:
                                        (
                                            lambda bit:
                                                (lambda old_bm: i64_vec_set(wa, bm_off, (old_bm & (4294967295 ^ bit))))(al_vec_ref(wa, bm_off))
                                        )(al_wrap((1 << ((bkt & 31) & 63))))
                                )(al_wrap((acr_ets_wheel__w_off_bm0() + (bkt >> 5))))
                                if ((nxt < 0) and (bkt < acr_ets_wheel__w_bkt_ovf()))
                                else wa
                            )
                    )(i64_vec_set(w, b_off, nxt))
            )(al_wrap((acr_ets_wheel__w_off_buckets() + bkt)))
        )  # !unique
        w2: list[int] = (i64_vec_set(w1, al_wrap((acr_ets_wheel__node_base(nxt) + 1)), prev) if (nxt >= 0) else w1)  # !unique
        return i64_vec_set(
            w2,
            al_wrap((nb + 3)),
            acr_ets_wheel__pack_meta(acr_ets_wheel__w_bkt_none(), acr_ets_wheel__meta_ht(meta))
        )

# Allocate a node id from the freelist or pool bump pointer, storing the id in W-RET0.
# local
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__wheel_alloc_node(w: list[int]) -> list[int]:
    fh = al_vec_ref(w, acr_ets_wheel__w_off_free())
    if (fh >= 0):
        nf = al_vec_ref(w, al_wrap((acr_ets_wheel__node_base(fh) + 2)))
        return i64_vec_set(i64_vec_set(w, acr_ets_wheel__w_off_free(), nf), acr_ets_wheel__w_off_ret0(), fh)
    else:
        plen = al_vec_ref(w, acr_ets_wheel__w_off_plen())
        pcap = al_vec_ref(w, acr_ets_wheel__w_off_pcap())
        w1: list[int] = (acr_ets_wheel__wheel_grow(w) if (plen >= pcap) else w)  # !unique
        return i64_vec_set(
            i64_vec_set(w1, acr_ets_wheel__w_off_plen(), al_wrap((plen + 1))),
            acr_ets_wheel__w_off_ret0(),
            plen
        )

# Push detached node nid onto the freelist.
# local
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__wheel_free_node(w: list[int], nid: int) -> list[int]:
    fh = al_vec_ref(w, acr_ets_wheel__w_off_free())
    nb = acr_ets_wheel__node_base(nid)
    return i64_vec_set(
        i64_vec_set(
            i64_vec_set(w, al_wrap((nb + 2)), fh),
            al_wrap((nb + 3)),
            acr_ets_wheel__pack_meta(acr_ets_wheel__w_bkt_none(), -1)
        ),
        acr_ets_wheel__w_off_free(),
        nid
    )

# Unlink a pending expired node nid from the doubly-linked W-EXP-HEAD list in O(1).
# local
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__wheel_unlink_exp(w: list[int], nid: int) -> list[int]:
    nb = acr_ets_wheel__node_base(nid)
    prev = al_vec_ref(w, al_wrap((nb + 1)))
    nxt = al_vec_ref(w, al_wrap((nb + 2)))
    meta = al_vec_ref(w, al_wrap((nb + 3)))
    ec = al_vec_ref(w, acr_ets_wheel__w_off_exp_cnt())
    w1: list[int] = (
        i64_vec_set(w, al_wrap((acr_ets_wheel__node_base(prev) + 2)), nxt)
        if (prev >= 0)
        else i64_vec_set(w, acr_ets_wheel__w_off_exp_head(), nxt)
    )  # !unique
    w2: list[int] = (i64_vec_set(w1, al_wrap((acr_ets_wheel__node_base(nxt) + 1)), prev) if (nxt >= 0) else w1)  # !unique
    return i64_vec_set(
        i64_vec_set(w2, acr_ets_wheel__w_off_exp_cnt(), (al_wrap((ec - 1)) if (ec > 0) else 0)),
        al_wrap((nb + 3)),
        acr_ets_wheel__pack_meta(acr_ets_wheel__w_bkt_none(), acr_ets_wheel__meta_ht(meta))
    )

# Schedule or refresh a TTL for ht-slot; returns new/reused nid in wheel-ret0.
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__wheel_schedule(w: list[int], old_nid: int, ht: int, exp: int) -> list[int]:
    cur = al_vec_ref(w, acr_ets_wheel__w_off_cur())
    bkt = acr_ets_wheel__bucket_for(cur, exp)
    obkt = (
        acr_ets_wheel__meta_bkt(al_vec_ref(w, al_wrap((acr_ets_wheel__node_base(old_nid) + 3))))
        if al_truthy(acr_ets_wheel__valid_nid_p(w, old_nid))
        else acr_ets_wheel__w_bkt_none()
    )
    if (obkt < 161):
        w1: list[int] = acr_ets_wheel__wheel_unlink(w, old_nid)  # !unique
        w2: list[int] = acr_ets_wheel__wheel_link(w1, old_nid, bkt, ht, exp)  # !unique
        return i64_vec_set(w2, acr_ets_wheel__w_off_ret0(), old_nid)
    elif al_num_eq(obkt, acr_ets_wheel__w_bkt_exp()):
        w1: list[int] = acr_ets_wheel__wheel_unlink_exp(w, old_nid)  # !unique
        w2: list[int] = acr_ets_wheel__wheel_link(w1, old_nid, bkt, ht, exp)  # !unique
        live = al_vec_ref(w2, acr_ets_wheel__w_off_live())
        return i64_vec_set(
            i64_vec_set(w2, acr_ets_wheel__w_off_live(), al_wrap((live + 1))),
            acr_ets_wheel__w_off_ret0(),
            old_nid
        )
    else:
        w1: list[int] = acr_ets_wheel__wheel_alloc_node(w)  # !unique
        nid = al_vec_ref(w1, acr_ets_wheel__w_off_ret0())
        w2: list[int] = acr_ets_wheel__wheel_link(w1, nid, bkt, ht, exp)  # !unique
        live = al_vec_ref(w2, acr_ets_wheel__w_off_live())
        return i64_vec_set(
            i64_vec_set(w2, acr_ets_wheel__w_off_live(), al_wrap((live + 1))),
            acr_ets_wheel__w_off_ret0(),
            nid
        )

# Cancel an active or pending-expired TTL node in O(1) and return it to the freelist (idempotent on free/unallocated nodes).
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__wheel_cancel(w: list[int], nid: int) -> list[int]:
    if (not al_truthy(acr_ets_wheel__valid_nid_p(w, nid))):
        return w
    else:
        bkt = acr_ets_wheel__meta_bkt(al_vec_ref(w, al_wrap((acr_ets_wheel__node_base(nid) + 3))))
        if al_num_eq(bkt, acr_ets_wheel__w_bkt_none()):
            return w
        elif al_num_eq(bkt, acr_ets_wheel__w_bkt_exp()):
            return acr_ets_wheel__wheel_free_node(acr_ets_wheel__wheel_unlink_exp(w, nid), nid)
        else:
            w1: list[int] = acr_ets_wheel__wheel_unlink(w, nid)  # !unique
            w2: list[int] = acr_ets_wheel__wheel_free_node(w1, nid)  # !unique
            live = al_vec_ref(w2, acr_ets_wheel__w_off_live())
            return i64_vec_set(w2, acr_ets_wheel__w_off_live(), (al_wrap((live - 1)) if (live > 0) else 0))

# Build a 32-bit cyclic inclusive mask over buckets [lo..hi] modulo 32.
# local
def acr_ets_wheel__range_mask32(lo: int, hi: int) -> int:
    if (lo <= hi):
        return al_wrap((al_wrap((al_wrap((1 << (al_wrap((al_wrap((hi - lo)) + 1)) & 63))) - 1)) << (lo & 63)))
    else:
        hi_mask = al_wrap((al_wrap((al_wrap((1 << (al_wrap((32 - lo)) & 63))) - 1)) << (lo & 63)))
        lo_mask = al_wrap((al_wrap((1 << (al_wrap((hi + 1)) & 63))) - 1))
        return (hi_mask | lo_mask)

# Walk a detached bucket chain: queue exp <= now nodes on doubly-linked W-EXP-HEAD and re-insert survivors at now.
# local
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__drain_chain(w: list[int], nid: int, now: int) -> list[int]:
    if (nid < 0):
        return w
    else:
        nb = acr_ets_wheel__node_base(nid)
        exp = al_vec_ref(w, nb)
        nxt = al_vec_ref(w, al_wrap((nb + 2)))
        ht = acr_ets_wheel__meta_ht(al_vec_ref(w, al_wrap((nb + 3))))
        if (exp <= now):
            eh = al_vec_ref(w, acr_ets_wheel__w_off_exp_head())
            ec = al_vec_ref(w, acr_ets_wheel__w_off_exp_cnt())
            live = al_vec_ref(w, acr_ets_wheel__w_off_live())
            w1: list[int] = i64_vec_set(
                i64_vec_set(i64_vec_set(w, al_wrap((nb + 1)), -1), al_wrap((nb + 2)), eh),
                al_wrap((nb + 3)),
                acr_ets_wheel__pack_meta(acr_ets_wheel__w_bkt_exp(), ht)
            )  # !unique
            w1b: list[int] = (i64_vec_set(w1, al_wrap((acr_ets_wheel__node_base(eh) + 1)), nid) if (eh >= 0) else w1)  # !unique
            w2: list[int] = i64_vec_set(
                i64_vec_set(
                    i64_vec_set(w1b, acr_ets_wheel__w_off_exp_head(), nid),
                    acr_ets_wheel__w_off_exp_cnt(),
                    al_wrap((ec + 1))
                ),
                acr_ets_wheel__w_off_live(),
                (al_wrap((live - 1)) if (live > 0) else 0)
            )  # !unique
            return acr_ets_wheel__drain_chain(w2, nxt, now)
        else:
            bkt = acr_ets_wheel__bucket_for(now, exp)
            w1: list[int] = acr_ets_wheel__wheel_link(w, nid, bkt, ht, exp)  # !unique
            return acr_ets_wheel__drain_chain(w1, nxt, now)

# Drain all non-empty buckets indicated by bitmask todo within wheel level lvl.
# local
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__sweep_mask(w: list[int], lvl: int, todo: int, now: int) -> list[int]:
    if al_num_eq(todo, 0):
        return w
    else:
        bit_idx = i64_ctz(todo)
        bkt = al_wrap((al_wrap((lvl << 5)) + bit_idx))
        b_off = al_wrap((acr_ets_wheel__w_off_buckets() + bkt))
        head_2 = al_vec_ref(w, b_off)
        bm_off = al_wrap((acr_ets_wheel__w_off_bm0() + lvl))
        bm = (al_vec_ref(w, bm_off) & (4294967295 ^ al_wrap((1 << (bit_idx & 63)))))
        w1: list[int] = i64_vec_set(i64_vec_set(w, b_off, -1), bm_off, bm)  # !unique
        w2: list[int] = acr_ets_wheel__drain_chain(w1, head_2, now)  # !unique
        return acr_ets_wheel__sweep_mask(w2, lvl, (todo & al_wrap((todo - 1))), now)

# Sweep one wheel level (0..4) across all slots crossed when advancing from cur to now.
# local
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__sweep_level(w: list[int], lvl: int, cur: int, now: int) -> list[int]:
    shift = al_wrap((lvl * 5))
    c_lo = (cur >> (shift & 63))
    c_hi = (now >> (shift & 63))
    if (c_hi <= c_lo):
        return w
    else:
        bm = al_vec_ref(w, al_wrap((acr_ets_wheel__w_off_bm0() + lvl)))
        if al_num_eq(bm, 0):
            return w
        else:
            ovf = (al_bool((c_lo < 0)) and al_bool((c_hi > al_wrap((1152921504606846975 + c_lo)))))
            todo = (
                bm
                if (al_truthy(ovf) or (al_wrap((c_hi - c_lo)) >= 32))
                else (bm & acr_ets_wheel__range_mask32((al_wrap((c_lo + 1)) & 31), (c_hi & 31)))
            )
            return acr_ets_wheel__sweep_mask(w, lvl, todo, now)

# Sweep the overflow bucket whenever now crosses a 2^25-tick boundary beyond cur.
# local
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__sweep_overflow(w: list[int], cur: int, now: int) -> list[int]:
    if ((now >> 25) <= (cur >> 25)):
        return w
    else:
        b_off = al_wrap((acr_ets_wheel__w_off_buckets() + acr_ets_wheel__w_bkt_ovf()))
        head_2 = al_vec_ref(w, b_off)
        if (head_2 < 0):
            return w
        else:
            return acr_ets_wheel__drain_chain(i64_vec_set(w, b_off, -1), head_2, now)

# Advance the timing wheel to now, queuing all due entries onto W-EXP-HEAD in O(1) idle / O(K) due.
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__wheel_advance(w: list[int], now: int) -> list[int]:
    cur = al_vec_ref(w, acr_ets_wheel__w_off_cur())
    if (now <= cur):
        return w
    elif al_num_eq(al_vec_ref(w, acr_ets_wheel__w_off_live()), 0):
        return i64_vec_set(w, acr_ets_wheel__w_off_cur(), now)
    else:
        w0: list[int] = acr_ets_wheel__sweep_level(w, 0, cur, now)  # !unique
        w1: list[int] = acr_ets_wheel__sweep_level(w0, 1, cur, now)  # !unique
        w2: list[int] = acr_ets_wheel__sweep_level(w1, 2, cur, now)  # !unique
        w3: list[int] = acr_ets_wheel__sweep_level(w2, 3, cur, now)  # !unique
        w4: list[int] = acr_ets_wheel__sweep_level(w3, 4, cur, now)  # !unique
        w5: list[int] = acr_ets_wheel__sweep_overflow(w4, cur, now)  # !unique
        return i64_vec_set(w5, acr_ets_wheel__w_off_cur(), now)

# Pop one expired node from W-EXP-HEAD, free it, and return (ht-slot in ret0, nid in ret1; -1 when empty).
# !unique: w: !i64-vec, -> !i64-vec
def acr_ets_wheel__wheel_pop_expired(w: list[int]) -> list[int]:
    eh = al_vec_ref(w, acr_ets_wheel__w_off_exp_head())
    if (eh < 0):
        return i64_vec_set(i64_vec_set(w, acr_ets_wheel__w_off_ret0(), -1), acr_ets_wheel__w_off_ret1(), -1)
    else:
        nb = acr_ets_wheel__node_base(eh)
        nxt = al_vec_ref(w, al_wrap((nb + 2)))
        ht = acr_ets_wheel__meta_ht(al_vec_ref(w, al_wrap((nb + 3))))
        ec = al_vec_ref(w, acr_ets_wheel__w_off_exp_cnt())
        w0: list[int] = (i64_vec_set(w, al_wrap((acr_ets_wheel__node_base(nxt) + 1)), -1) if (nxt >= 0) else w)  # !unique
        w1: list[int] = i64_vec_set(
            i64_vec_set(w0, acr_ets_wheel__w_off_exp_head(), nxt),
            acr_ets_wheel__w_off_exp_cnt(),
            (al_wrap((ec - 1)) if (ec > 0) else 0)
        )  # !unique
        w2: list[int] = acr_ets_wheel__wheel_free_node(w1, eh)  # !unique
        return i64_vec_set(i64_vec_set(w2, acr_ets_wheel__w_off_ret0(), ht), acr_ets_wheel__w_off_ret1(), eh)

