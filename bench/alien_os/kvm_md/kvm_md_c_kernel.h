/* Bare-metal C (-O3) twin of the Typed Alien-S multi-domain kernel in kvm_md_kernels.aln.
 * Same algorithms, same bounds rules (a violated checked access traps with ud2, like the Alien-S
 * rt_prim_oob trap), same MMIO widths and fences. gcc inlines the leaves freely, which makes this the
 * seL4-style C fastpath baseline. Runs in Ring 0 of the guest (and directly on the host for the
 * single-address-space arms), so it must not call into libc. Like a production kernel it is compiled
 * for general-purpose registers only (the guest runs with CR0.TS set, so no SIMD state exists to leak
 * between domains). */
#ifndef KVM_MD_C_KERNEL_H
#define KVM_MD_C_KERNEL_H
#include <stddef.h>
#include <stdint.h>

#if defined(__has_attribute)
#if __has_attribute(no_stack_protector)
#define CK_NOSSP __attribute__((no_stack_protector))
#endif
#endif
#ifndef CK_NOSSP
#define CK_NOSSP
#endif
#define CK_LEAF static inline __attribute__((always_inline)) CK_NOSSP
#define CK_HANDLER static __attribute__((used, noinline)) CK_NOSSP

/* Virtio queue memory layout (offsets in the vq slice) shared with the VMM device model. */
#define VQ_DESC 0
#define VQ_AVAIL 128
#define VQ_USED 256
#define VQ_AI 512
#define VQ_PA 520
#define VQ_HDR 1024
#define VQ_STATUS 1040
#define VQ_WBUF 4096
#define VQ_RBUF 4608
#define POOL_BASE UINT64_C(0x2000000)
#define DEMAND_LO INT64_C(0x40100000)
#define DEMAND_HI INT64_C(0x40140000)
#define UPTE_FLAGS 0x267

CK_LEAF size_t ck(int64_t len, int64_t off, int64_t w) {
    if (off < 0 || len < w || off > len - w) __builtin_trap();
    return (size_t)off;
}
CK_LEAF uint64_t ld64(const uint8_t *p, int64_t len, int64_t off) {
    uint64_t v;
    __builtin_memcpy(&v, p + ck(len, off, 8), 8);
    return v;
}
CK_LEAF uint32_t ld32(const uint8_t *p, int64_t len, int64_t off) {
    uint32_t v;
    __builtin_memcpy(&v, p + ck(len, off, 4), 4);
    return v;
}
CK_LEAF uint16_t ld16(const uint8_t *p, int64_t len, int64_t off) {
    uint16_t v;
    __builtin_memcpy(&v, p + ck(len, off, 2), 2);
    return v;
}
CK_LEAF uint8_t ld8(const uint8_t *p, int64_t len, int64_t off) { return p[ck(len, off, 1)]; }
CK_LEAF void st64(uint8_t *p, int64_t len, int64_t off, uint64_t v) { __builtin_memcpy(p + ck(len, off, 8), &v, 8); }
CK_LEAF void st32(uint8_t *p, int64_t len, int64_t off, uint64_t v) {
    size_t o = ck(len, off, 4);
    if (v > UINT32_MAX) __builtin_trap();
    uint32_t n = (uint32_t)v;
    __builtin_memcpy(p + o, &n, 4);
}
CK_LEAF void st16(uint8_t *p, int64_t len, int64_t off, uint64_t v) {
    size_t o = ck(len, off, 2);
    if (v > UINT16_MAX) __builtin_trap();
    uint16_t n = (uint16_t)v;
    __builtin_memcpy(p + o, &n, 2);
}
CK_LEAF void st8(uint8_t *p, int64_t len, int64_t off, uint64_t v) {
    size_t o = ck(len, off, 1);
    if (v > 255) __builtin_trap();
    p[o] = (uint8_t)v;
}
/* Checked MMIO (S2): natural alignment of base+offset, bounds, one exact-width volatile access. */
CK_LEAF size_t ckio(const uint8_t *p, int64_t len, int64_t off, int64_t w) {
    size_t o = ck(len, off, w);
    if (((uintptr_t)p + o) & (uintptr_t)(w - 1)) __builtin_trap();
    return o;
}
CK_LEAF uint64_t io_ld32(const uint8_t *p, int64_t len, int64_t off) {
    return *(const volatile uint32_t *)(p + ckio(p, len, off, 4));
}
CK_LEAF uint64_t io_ld64(const uint8_t *p, int64_t len, int64_t off) {
    return *(const volatile uint64_t *)(p + ckio(p, len, off, 8));
}
CK_LEAF void io_st32(uint8_t *p, int64_t len, int64_t off, uint64_t v) {
    size_t o = ckio(p, len, off, 4);
    if (v > UINT32_MAX) __builtin_trap();
    *(volatile uint32_t *)(p + o) = (uint32_t)v;
}
CK_LEAF void io_st64(uint8_t *p, int64_t len, int64_t off, uint64_t v) {
    *(volatile uint64_t *)(p + ckio(p, len, off, 8)) = v;
}
#define FENCE_ACQ() __asm__ volatile("lfence" ::: "memory")
#define FENCE_REL() __asm__ volatile("sfence" ::: "memory")
#define FENCE_SEQ() __asm__ volatile("mfence" ::: "memory")

/* ---- S1 Layer-0 leaves (tests/alien_s_os_selftest.aln) ---- */
CK_LEAF int64_t c_phys_alloc_frame(uint8_t *bm, int64_t len) {
    for (int64_t off = 0; off >= 0 && off <= len - 8; off += 8) {
        uint64_t w = ld64(bm, len, off);
        if (w != UINT64_MAX) {
            unsigned bit = (unsigned)__builtin_ctzll(~w);
            st64(bm, len, off, w | (UINT64_C(1) << bit));
            return off * 8 + bit;
        }
    }
    return -1;
}

CK_LEAF int64_t c_phys_free_frame(uint8_t *bm, int64_t len, int64_t fid) {
    if (fid < 0) return -1;
    int64_t off = (fid >> 6) * 8;
    if (len < 8 || off > len - 8) return -1;
    st64(bm, len, off, ld64(bm, len, off) & ~(UINT64_C(1) << (fid & 63)));
    return 0;
}

CK_LEAF uint64_t c_pte_encode(uint64_t phys, uint64_t flags, uint64_t nx) {
    return (phys & UINT64_C(4503599627366400)) | (flags & 4095) | ((uint64_t)(nx != 0) << 63);
}

CK_LEAF uint64_t c_pte_phys(uint64_t pte) { return pte & UINT64_C(4503599627366400); }

CK_LEAF int64_t c_ipc_ring_push(uint8_t *ring, int64_t len, int64_t fid, uint64_t src, uint64_t dst,
                                uint64_t blen) {
    if (len < 16) return -1;
    int64_t head = ld32(ring, len, 0), tail = ld32(ring, len, 4), mask = ld32(ring, len, 8);
    if (tail - head >= mask + 1) return -2;
    int64_t off = 16 + (tail & mask) * 24;
    if (len < 24 || off > len - 24) return -3;
    st64(ring, len, off, (uint64_t)fid);
    st32(ring, len, off + 8, src);
    st32(ring, len, off + 12, dst);
    st32(ring, len, off + 16, 0);
    st32(ring, len, off + 20, blen);
    st32(ring, len, 4, (uint64_t)tail + 1);
    return 0;
}

CK_LEAF int64_t c_ipc_ring_pop(uint8_t *ring, int64_t len) {
    if (len < 16) return -1;
    int64_t head = ld32(ring, len, 0), tail = ld32(ring, len, 4), mask = ld32(ring, len, 8);
    if (head == tail) return -1;
    int64_t off = 16 + (head & mask) * 24;
    if (len < 24 || off > len - 24) return -3;
    int64_t fid = (int64_t)ld64(ring, len, off);
    st32(ring, len, 0, (uint64_t)head + 1);
    return fid;
}

/* ---- Cross-address-space IPC ---- */
CK_HANDLER int64_t c_sys_ep_send(int64_t msg, int64_t slot, const uint8_t *caps, int64_t lc, uint8_t *ep,
                                 int64_t le) {
    if (slot < 0 || slot > 7) return -1;
    int64_t off = slot * 32;
    if (lc < 32 || off > lc - 32) return -1;
    if (ld16(caps, lc, off + 26) == 0) return -2;
    if ((ld32(caps, lc, off + 16) & 1) == 0) return -3;
    if (ld64(caps, lc, off) != ld32(ep, le, 216) || ld64(caps, lc, off + 8) != ld64(ep, le, 208)) return -4;
    return c_ipc_ring_push(ep, le, msg, (uint64_t)slot, ld32(ep, le, 220), 8);
}

CK_HANDLER int64_t c_sys_ep_recv(int64_t a0, int64_t a1, uint8_t *ep, int64_t le, const uint8_t *p2, int64_t l2) {
    (void)a0, (void)a1, (void)p2, (void)l2;
    return c_ipc_ring_pop(ep, le);
}

/* ---- Memory management ---- */
CK_HANDLER int64_t c_pf_demand(int64_t cr2, int64_t ev, uint8_t *bm, int64_t lb, uint8_t *pt, int64_t lp) {
    if (lp < 4096) return -6;
    if (((uint64_t)ev >> 32) != 14) return -1;
    if ((ev & 5) != 4) return -2;
    if (cr2 < DEMAND_LO || cr2 >= DEMAND_HI) return -3;
    int64_t off = (int64_t)(((uint64_t)cr2 >> 9) & 4088);
    if (ld64(pt, lp, off) & 1) return -4;
    int64_t f = c_phys_alloc_frame(bm, lb);
    if (f < 0) return -5;
    uint64_t pa = POOL_BASE + ((uint64_t)f << 12);
    st64(pt, lp, off, c_pte_encode(pa, UPTE_FLAGS, 1));
    return (int64_t)pa;
}

CK_HANDLER int64_t c_sys_unmap(int64_t va, int64_t a1, uint8_t *bm, int64_t lb, uint8_t *pt, int64_t lp) {
    (void)a1;
    if (lp < 4096) return -6;
    if (va < DEMAND_LO || va >= DEMAND_HI) return -1;
    int64_t off = (int64_t)(((uint64_t)va >> 9) & 4088);
    uint64_t pte = ld64(pt, lp, off);
    if ((pte & 513) != 513) return -2;
    st64(pt, lp, off, 0);
    return c_phys_free_frame(bm, lb, (int64_t)((c_pte_phys(pte) - POOL_BASE) >> 12));
}

CK_HANDLER int64_t c_dom_respawn(uint8_t *caps, int64_t lc, uint8_t *bm, int64_t lb, uint8_t *dom, int64_t ld) {
    if (lc < 256 || ld < 4168) return -4;
    for (int64_t off = 0; off <= 224; off += 32) { /* cap_revoke_slot on slots 0..7 */
        uint64_t se = ld32(caps, lc, off + 20);
        st16(caps, lc, off + 26, 0);
        if (se < UINT32_MAX) st32(caps, lc, off + 20, se + 1);
    }
    for (int64_t i = 0; i < 512; i += 8) {
        uint64_t pte = ld64(dom, ld, i);
        if (pte == 0) continue;
        if ((pte & 513) == 513 &&
            c_phys_free_frame(bm, lb, (int64_t)((c_pte_phys(pte) - POOL_BASE) >> 12)) < 0)
            return -2;
        st64(dom, ld, i, 0);
    }
    st64(dom, ld, 0, ld64(dom, ld, 4104));
    st64(dom, ld, 8, ld64(dom, ld, 4112));
    int64_t fs = c_phys_alloc_frame(bm, lb), fd = c_phys_alloc_frame(bm, lb), fx = c_phys_alloc_frame(bm, lb);
    if (fs < 0 || fd < 0 || fx < 0) return -3;
    uint64_t ps = POOL_BASE + ((uint64_t)fs << 12), pd = POOL_BASE + ((uint64_t)fd << 12),
             px = POOL_BASE + ((uint64_t)fx << 12);
    st64(dom, ld, 128, c_pte_encode(ps, UPTE_FLAGS, 1));
    st64(dom, ld, 256, c_pte_encode(pd, UPTE_FLAGS, 1));
    st64(dom, ld, 384, c_pte_encode(px, UPTE_FLAGS, 1));
    st64(dom, ld, 4144, ps);
    st64(dom, ld, 4152, pd);
    st64(dom, ld, 4160, px);
    st64(caps, lc, 0, ld64(dom, ld, 4120));
    st64(caps, lc, 8, ld64(dom, ld, 4128));
    st32(caps, lc, 16, ld64(dom, ld, 4136));
    st16(caps, lc, 24, 1);
    st16(caps, lc, 26, 1);
    uint64_t g = ld64(dom, ld, 4096) + 1;
    st64(dom, ld, 4096, g);
    return (int64_t)g;
}

/* ---- Virtio-mmio block driver ---- */
CK_LEAF int64_t c_blk_req(uint8_t *mmio, int64_t lm, uint8_t *vq, int64_t lv, int64_t pk) {
    uint64_t pa = ld64(vq, lv, VQ_PA);
    int64_t ai = ld32(vq, lv, VQ_AI), wr = pk & 1, boff = wr ? VQ_WBUF : VQ_RBUF;
    st32(vq, lv, VQ_HDR, (uint64_t)wr);
    st32(vq, lv, VQ_HDR + 4, 0);
    st64(vq, lv, VQ_HDR + 8, (uint64_t)pk >> 2);
    st64(vq, lv, 0, pa + VQ_HDR);
    st32(vq, lv, 8, 16);
    st16(vq, lv, 12, 1);
    st16(vq, lv, 14, 1);
    st64(vq, lv, 16, pa + (uint64_t)boff);
    st32(vq, lv, 24, 512);
    st16(vq, lv, 28, wr ? 1 : 3);
    st16(vq, lv, 30, 2);
    st64(vq, lv, 32, pa + VQ_STATUS);
    st32(vq, lv, 40, 1);
    st16(vq, lv, 44, 2);
    st16(vq, lv, 46, 0);
    st8(vq, lv, VQ_STATUS, 255);
    st16(vq, lv, VQ_AVAIL + 4 + (ai & 7) * 2, 0);
    FENCE_REL();
    int64_t ni = (ai + 1) & 65535;
    st16(vq, lv, VQ_AVAIL + 2, (uint64_t)ni);
    st32(vq, lv, VQ_AI, (uint64_t)ni);
    FENCE_SEQ();
    io_st32(mmio, lm, 80, 0);
    if (pk & 2) {
        uint64_t st = io_ld32(mmio, lm, 96);
        FENCE_ACQ();
        if ((st & 1) == 0) return -10;
        io_st32(mmio, lm, 100, st);
    }
    FENCE_ACQ();
    if ((int64_t)(io_ld32(vq, lv, VQ_USED) >> 16) != ni) return -11;
    int64_t eo = VQ_USED + 4 + (ai & 7) * 8;
    if (ld32(vq, lv, eo) != 0) return -12;
    if (ld8(vq, lv, VQ_STATUS) != 0) return -13;
    return ld32(vq, lv, eo + 4);
}

CK_HANDLER int64_t c_sys_blk(int64_t i, int64_t mode, uint8_t *mmio, int64_t lm, uint8_t *vq, int64_t lv) {
    int64_t sec = i & 63, isr = mode & 1, base = (sec << 2) + (isr << 1);
    st64(vq, lv, VQ_WBUF, (uint64_t)i * UINT64_C(0x9E3779B97F4A7C15));
    if (c_blk_req(mmio, lm, vq, lv, base + 1) != 1) return -20;
    if (c_blk_req(mmio, lm, vq, lv, base) != 513) return -21;
    return (int64_t)ld64(vq, lv, VQ_RBUF);
}

CK_HANDLER int64_t c_sys_blk_init(int64_t a0, int64_t a1, uint8_t *mmio, int64_t lm, uint8_t *vq, int64_t lv) {
    (void)a0, (void)a1;
    uint64_t magic = io_ld32(mmio, lm, 0), ver = io_ld32(mmio, lm, 4), dev = io_ld32(mmio, lm, 8);
    FENCE_ACQ();
    if (magic != 1953655158 || ver != 2 || dev != 2) return -1;
    io_st32(mmio, lm, 112, 0);
    FENCE_SEQ();
    io_st32(mmio, lm, 112, 3);
    io_st32(mmio, lm, 20, 1);
    FENCE_SEQ();
    if ((io_ld32(mmio, lm, 16) & 1) == 0) return -2;
    io_st32(mmio, lm, 36, 1);
    io_st32(mmio, lm, 32, 1);
    io_st32(mmio, lm, 36, 0);
    io_st32(mmio, lm, 32, 0);
    io_st32(mmio, lm, 112, 11);
    FENCE_SEQ();
    if ((io_ld32(mmio, lm, 112) & 8) == 0) return -3;
    io_st32(mmio, lm, 48, 0);
    FENCE_SEQ();
    if (io_ld32(mmio, lm, 52) < 8) return -4;
    io_st32(mmio, lm, 56, 8);
    uint64_t pa = ld64(vq, lv, VQ_PA);
    io_st32(mmio, lm, 128, pa & 0xffffffff);
    io_st32(mmio, lm, 132, pa >> 32);
    io_st32(mmio, lm, 144, (pa + 128) & 0xffffffff);
    io_st32(mmio, lm, 148, (pa + 128) >> 32);
    io_st32(mmio, lm, 160, (pa + 256) & 0xffffffff);
    io_st32(mmio, lm, 164, (pa + 256) >> 32);
    st32(vq, lv, VQ_AI, 0);
    st16(vq, lv, VQ_AVAIL + 2, 0);
    FENCE_SEQ();
    io_st32(mmio, lm, 68, 1);
    io_st32(mmio, lm, 112, 15);
    FENCE_SEQ();
    return (int64_t)dev;
}

/* ---- SMP: TLB shootdown and cross-core IPC over the xAPIC ---- */
CK_HANDLER int64_t c_sys_tlb_shootdown(uint8_t *pte, int64_t lp, uint8_t *mbox, int64_t lb, uint8_t *lapic,
                                       int64_t ll) {
    uint64_t seq = ld64(mbox, lb, 0) + 1;
    uint64_t nw = (seq & 1) ? ld64(mbox, lb, 16) : ld64(mbox, lb, 8);
    st64(pte, lp, 0, nw);
    io_st64(mbox, lb, 0, seq);
    FENCE_SEQ();
    io_st32(lapic, ll, 768, ld64(mbox, lb, 32));
    int64_t k = 0, lim = (int64_t)ld64(mbox, lb, 24);
    while (io_ld64(mbox, lb, 64) != seq && k < lim) ++k;
    FENCE_ACQ();
    if (k >= lim) return -1;
    return (int64_t)io_ld64(mbox, lb, 72);
}

CK_HANDLER int64_t c_ipi_tlb_ack(const uint8_t *target, int64_t lt, uint8_t *mbox, int64_t lb, uint8_t *lapic,
                                 int64_t ll) {
    uint64_t v = ld64(target, lt, 0), seq = io_ld64(mbox, lb, 0);
    st64(mbox, lb, 72, v);
    FENCE_REL();
    io_st64(mbox, lb, 64, seq);
    io_st32(lapic, ll, 176, 0);
    return 0;
}

CK_LEAF int64_t c_chan_push(uint8_t *ch, int64_t lc, int64_t base, int64_t msg) {
    if (base < 0 || base > 512 || lc < 1024) return -1;
    int64_t tail = (int64_t)ld64(ch, lc, base + 320), seen = (int64_t)ld64(ch, lc, base + 328);
    if ((int64_t)((uint64_t)tail - (uint64_t)seen) >= 8) { /* wrapping difference, as in Alien-S */
        seen = (int64_t)io_ld64(ch, lc, base + 256);
        st64(ch, lc, base + 328, (uint64_t)seen);
        if ((int64_t)((uint64_t)tail - (uint64_t)seen) >= 8) return -2;
    }
    int64_t off = base + ((tail & 7) << 4);
    st64(ch, lc, off, (uint64_t)msg);
    FENCE_REL();
    io_st64(ch, lc, off + 8, (uint64_t)tail + 1);
    st64(ch, lc, base + 320, (uint64_t)tail + 1);
    return 0;
}

CK_LEAF int64_t c_chan_pop(uint8_t *ch, int64_t lc, int64_t base) {
    if (base < 0 || base > 512 || lc < 1024) return -2;
    int64_t head = (int64_t)ld64(ch, lc, base + 256), off = base + ((head & 7) << 4);
    if (io_ld64(ch, lc, off + 8) != (uint64_t)head + 1) return -1;
    FENCE_ACQ();
    int64_t m = (int64_t)ld64(ch, lc, off);
    FENCE_REL();
    io_st64(ch, lc, base + 256, (uint64_t)head + 1);
    return m;
}

CK_HANDLER int64_t c_sys_smp_call(int64_t msg, int64_t mode, uint8_t *ch, int64_t lc, uint8_t *lapic, int64_t ll) {
    if (c_chan_push(ch, lc, 0, msg) < 0) return -1;
    if (mode == 0) {
        FENCE_SEQ();
        io_st32(lapic, ll, 768, 16449);
    }
    for (int64_t k = 0; k < 100000000; ++k) {
        int64_t r = c_chan_pop(ch, lc, 512);
        if (r >= 0) return r;
    }
    return -2;
}

CK_HANDLER int64_t c_ipi_smp_serve(int64_t a0, int64_t a1, uint8_t *ch, int64_t lc, uint8_t *lapic, int64_t ll) {
    (void)a0, (void)a1;
    int64_t n = 0;
    for (int64_t m = c_chan_pop(ch, lc, 0); m >= 0; m = c_chan_pop(ch, lc, 0)) {
        if (c_chan_push(ch, lc, 512, (int64_t)((uint64_t)m * 3 + 1)) < 0) return -1;
        ++n;
    }
    io_st32(lapic, ll, 176, 0);
    return n;
}

CK_HANDLER int64_t c_smp_poll_serve(int64_t a0, int64_t a1, uint8_t *ch, int64_t lc, const uint8_t *quit,
                                    int64_t lq) {
    (void)a0, (void)a1;
    while (io_ld64(quit, lq, 0) == 0) {
        int64_t m = c_chan_pop(ch, lc, 0);
        if (m >= 0) {
            if (c_chan_push(ch, lc, 512, (int64_t)((uint64_t)m * 3 + 1)) < 0) return -2;
            return m;
        }
    }
    return -1;
}
#endif
