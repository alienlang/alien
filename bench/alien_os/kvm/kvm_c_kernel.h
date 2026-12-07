/* Bare-metal C (-O3) twin of the Typed Alien-S Layer-0 leaves and syscall handlers in
 * kvm_os_kernels.aln. kvm_os_bench.c includes this file twice: CK_SUFFIX=inl lets gcc inline
 * the leaves freely, CK_SUFFIX=ipa keeps every leaf a real call (the same boundaries as
 * Alien-S call-leaf). Every bounds rule matches the Alien-S source; a violated checked store
 * traps with ud2, like the Alien-S rt_prim_oob trap. The code runs both on the host and in
 * Ring 0 of the KVM guest (at the same virtual address), so it must not call into libc. */
#define CK_CAT2(a, b) a##_##b
#define CK_CAT(a, b) CK_CAT2(a, b)
#define CK(name) CK_CAT(name, CK_SUFFIX)

static size_t CK(checked)(int64_t len, int64_t off, int64_t span) {
    if (off < 0 || len < span || off > len - span) __builtin_trap();
    return (size_t)off;
}

static uint64_t CK(get64)(const uint8_t *p, size_t off) {
    uint64_t v;
    __builtin_memcpy(&v, p + off, sizeof v);
    return v;
}

static uint32_t CK(get32)(const uint8_t *p, size_t off) {
    uint32_t v;
    __builtin_memcpy(&v, p + off, sizeof v);
    return v;
}

static uint16_t CK(get16)(const uint8_t *p, size_t off) {
    uint16_t v;
    __builtin_memcpy(&v, p + off, sizeof v);
    return v;
}

static void CK(put64)(uint8_t *p, size_t off, uint64_t v) { __builtin_memcpy(p + off, &v, sizeof v); }

static void CK(put32)(uint8_t *p, size_t off, uint64_t v) {
    if (v > UINT32_MAX) __builtin_trap();
    uint32_t narrow = (uint32_t)v;
    __builtin_memcpy(p + off, &narrow, sizeof narrow);
}

static void CK(put16)(uint8_t *p, size_t off, uint64_t v) {
    if (v > UINT16_MAX) __builtin_trap();
    uint16_t narrow = (uint16_t)v;
    __builtin_memcpy(p + off, &narrow, sizeof narrow);
}

/* GNU C on x86-64 uses an arithmetic shift for signed lengths, as in the Alien-S leaves. */
CK_LEAF int64_t CK(phys_alloc_frame)(uint8_t *bm, int64_t len) {
    int64_t words = len >> 3;
    for (int64_t i = 0; i < words; ++i) {
        size_t o = (size_t)i * 8;
        uint64_t w = CK(get64)(bm, o);
        if (w != UINT64_MAX) {
            unsigned bit = (unsigned)__builtin_ctzll(~w);
            CK(put64)(bm, o, w | (UINT64_C(1) << bit));
            return (int64_t)((uint64_t)i * 64 + bit);
        }
    }
    return -1;
}

/* A valid free is idempotent, including a second free of the same frame. */
CK_LEAF int64_t CK(phys_free_frame)(uint8_t *bm, int64_t len, int64_t frame) {
    if (frame < 0) return -1;
    int64_t word = frame >> 6;
    if (word >= (len >> 3)) return -1;
    size_t o = (size_t)word * 8;
    CK(put64)(bm, o, CK(get64)(bm, o) & ~(UINT64_C(1) << (frame & 63)));
    return 0;
}

CK_LEAF uint64_t CK(pte_encode)(uint64_t phys, uint64_t flags, uint64_t nx) {
    return (phys & KADDR_MASK) | (flags & 4095) | ((uint64_t)(nx != 0) << 63);
}

CK_LEAF uint64_t CK(pte_phys)(uint64_t pte) { return pte & KADDR_MASK; }

CK_LEAF int64_t CK(pte_check)(uint64_t pte, int64_t need_exec) {
    if ((pte & 3) != 3) return 0;
    if (need_exec != 0 && (int64_t)pte < 0) return 0;
    return 1;
}

CK_LEAF int64_t CK(obj_get_epoch)(const uint8_t *objs, int64_t len, int64_t id) {
    if (id < 0 || len < 16 || id >= (len >> 4)) return -1;
    int64_t off = id * 16;
    return (int64_t)CK(get64)(objs, CK(checked)(len, off, 8));
}

CK_LEAF int64_t CK(obj_init)(uint8_t *objs, int64_t len, int64_t id, uint64_t owner, uint64_t kind) {
    if (id < 0 || len < 16 || id >= (len >> 4)) return -1;
    size_t o = CK(checked)(len, id * 16, 16);
    int64_t old_ep = (int64_t)CK(get64)(objs, o);
    if (old_ep < 0 || old_ep == INT64_MAX) {
        CK(put64)(objs, o, UINT64_MAX);
        CK(put16)(objs, o + 14, 0);
        return -2;
    }
    CK(put64)(objs, o, (uint64_t)old_ep + 1);
    CK(put32)(objs, o + 8, owner);
    CK(put16)(objs, o + 12, kind);
    CK(put16)(objs, o + 14, 1);
    return 0;
}

CK_LEAF int64_t CK(obj_revoke_all)(uint8_t *objs, int64_t len, int64_t id) {
    if (id < 0 || len < 16 || id >= (len >> 4)) return -1;
    size_t o = CK(checked)(len, id * 16, 16);
    int64_t ep = (int64_t)CK(get64)(objs, o);
    if (ep <= 0 || ep == INT64_MAX) {
        CK(put64)(objs, o, UINT64_MAX);
        CK(put16)(objs, o + 14, 0);
        return -2;
    }
    CK(put64)(objs, o, (uint64_t)ep + 1);
    return ep + 1;
}

CK_LEAF int64_t CK(cap_mint)(uint8_t *caps, int64_t len, const uint8_t *objs, int64_t olen,
                             uint64_t both, uint64_t rights) {
    int64_t slot = (int64_t)(both & 0xffffffffu);
    int64_t obj = (int64_t)(both >> 32);
    if (slot >= (len >> 5)) return -1;
    size_t o = (size_t)slot * 32;
    int64_t ep = CK(obj_get_epoch)(objs, olen, obj);
    if (ep <= 0) return -1;
    CK(put64)(caps, o, (uint64_t)obj);
    CK(put64)(caps, o + 8, (uint64_t)ep);
    CK(put32)(caps, o + 16, rights);
    CK(put32)(caps, o + 20, 1);
    CK(put16)(caps, o + 24, 1);
    CK(put16)(caps, o + 26, 1);
    return 0;
}

CK_LEAF int64_t CK(cap_check)(const uint8_t *caps, int64_t len, const uint8_t *objs, int64_t olen,
                              int64_t slot, uint64_t req) {
    if (slot < 0 || len < 32 || slot >= (len >> 5)) return 0;
    int64_t off = slot * 32;
    size_t o = CK(checked)(len, off, 32);
    if (CK(get16)(caps, o + 26) == 0) return 0;
    int64_t epoch = (int64_t)CK(get64)(caps, o + 8);
    uint64_t rights = CK(get32)(caps, o + 16);
    int64_t checked = (rights & req) == req ? epoch : 0;
    if (checked <= 0) return 0;
    int64_t id = (int64_t)CK(get64)(caps, o);
    return checked == CK(obj_get_epoch)(objs, olen, id);
}

CK_LEAF int64_t CK(cap_revoke_slot)(uint8_t *caps, int64_t len, int64_t slot) {
    if (slot < 0 || len < 32 || slot >= (len >> 5)) return -1;
    int64_t off = slot * 32;
    size_t o = CK(checked)(len, off, 32);
    uint32_t se = CK(get32)(caps, o + 20);
    CK(put16)(caps, o + 26, 0);
    if (se < UINT32_MAX) CK(put32)(caps, o + 20, (uint64_t)se + 1);
    return 0;
}

CK_LEAF int64_t CK(ipc_ring_push)(uint8_t *ring, int64_t len, int64_t frame, uint64_t src,
                                  uint64_t dst, uint64_t bytes) {
    if (len < 16) return -1;
    uint32_t head = CK(get32)(ring, 0), tail = CK(get32)(ring, 4), mask = CK(get32)(ring, 8);
    uint64_t used = (uint32_t)(tail - head);
    if (used > (uint64_t)mask) return -2;
    int64_t off = 16 + (int64_t)(tail & mask) * 24;
    if (off > len - 24) return -3;
    size_t o = CK(checked)(len, off, 24);
    CK(put64)(ring, o, (uint64_t)frame);
    CK(put32)(ring, o + 8, src);
    CK(put32)(ring, o + 12, dst);
    CK(put32)(ring, o + 16, 0);
    CK(put32)(ring, o + 20, bytes);
    CK(put32)(ring, 4, (uint32_t)(tail + 1));
    return 0;
}

CK_LEAF int64_t CK(ipc_ring_pop)(uint8_t *ring, int64_t len) {
    if (len < 16) return -1;
    uint32_t head = CK(get32)(ring, 0), tail = CK(get32)(ring, 4), mask = CK(get32)(ring, 8);
    uint64_t used = (uint32_t)(tail - head);
    if (used == 0 || used > (uint64_t)mask + 1) return -1;
    int64_t off = 16 + (int64_t)(head & mask) * 24;
    if (off > len - 24) return -3;
    size_t o = CK(checked)(len, off, 24);
    int64_t frame = (int64_t)CK(get64)(ring, o);
    CK(put32)(ring, 0, (uint32_t)(head + 1));
    return frame;
}

/* Syscall handlers: uniform (a0, a1, slice1, slice2) ABI shared with the Alien-S handlers. */
KHANDLER int64_t CK(sys_null)(int64_t a0, int64_t a1, uint8_t *p1, int64_t l1, const uint8_t *p2,
                              int64_t l2) {
    (void)a0, (void)a1, (void)p1, (void)l1, (void)p2, (void)l2;
    return 0;
}

KHANDLER int64_t CK(sys_cap_check)(int64_t a0, int64_t a1, uint8_t *caps, int64_t l1,
                                   const uint8_t *objs, int64_t l2) {
    (void)a1;
    return CK(cap_check)(caps, l1, objs, l2, a0 & 7, 3);
}

KHANDLER int64_t CK(sys_frame_alloc)(int64_t a0, int64_t a1, uint8_t *bm, int64_t l1,
                                     const uint8_t *p2, int64_t l2) {
    (void)a0, (void)a1, (void)p2, (void)l2;
    return CK(phys_alloc_frame)(bm, l1);
}

KHANDLER int64_t CK(sys_frame_free)(int64_t a0, int64_t a1, uint8_t *bm, int64_t l1,
                                    const uint8_t *p2, int64_t l2) {
    (void)a1, (void)p2, (void)l2;
    return CK(phys_free_frame)(bm, l1, a0);
}

KHANDLER int64_t CK(sys_pte_map)(int64_t a0, int64_t a1, uint8_t *pt, int64_t l1,
                                 const uint8_t *p2, int64_t l2) {
    (void)p2, (void)l2;
    int64_t off = (a0 & 255) * 8, prev = (int64_t)(((uint64_t)a0 - 1) & 255) * 8; /* i64 wraps, as in Alien-S */
    uint64_t pte = CK(pte_encode)((uint64_t)a1 << 12, 3, (uint64_t)(a0 & 2));
    CK(put64)(pt, CK(checked)(l1, off, 8), pte);
    uint64_t walked = CK(get64)(pt, CK(checked)(l1, prev, 8));
    uint64_t phys = CK(pte_phys)(walked);
    return (int64_t)(phys >> 12) + CK(pte_check)(walked, a0 & 1);
}

KHANDLER int64_t CK(sys_ipc_send)(int64_t a0, int64_t a1, uint8_t *ring, int64_t l1,
                                  const uint8_t *p2, int64_t l2) {
    (void)a1, (void)p2, (void)l2;
    return CK(ipc_ring_push)(ring, l1, a0, 1, 2, 4096);
}

KHANDLER int64_t CK(sys_ipc_recv)(int64_t a0, int64_t a1, uint8_t *ring, int64_t l1,
                                  const uint8_t *p2, int64_t l2) {
    (void)a0, (void)a1, (void)p2, (void)l2;
    return CK(ipc_ring_pop)(ring, l1);
}

KHANDLER int64_t CK(sys_cap_mint)(int64_t a0, int64_t a1, uint8_t *caps, int64_t l1,
                                  const uint8_t *objs, int64_t l2) {
    (void)a1;
    uint64_t slot = (uint64_t)(a0 & 7);
    return CK(cap_mint)(caps, l1, objs, l2, (slot << 32) | slot, 39);
}

KHANDLER int64_t CK(sys_cap_revoke)(int64_t a0, int64_t a1, uint8_t *caps, int64_t l1,
                                    const uint8_t *p2, int64_t l2) {
    (void)a1, (void)p2, (void)l2;
    return CK(cap_revoke_slot)(caps, l1, a0 & 7);
}

static const khandler_fn CK(handlers)[KNOPS] = {
    CK(sys_null),     CK(sys_cap_check), CK(sys_frame_alloc), CK(sys_frame_free), CK(sys_pte_map),
    CK(sys_ipc_send), CK(sys_ipc_recv),  CK(sys_cap_mint),    CK(sys_cap_revoke),
};

#undef CK
#undef CK_CAT
#undef CK_CAT2
