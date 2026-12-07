/* Negative security parity probe for the SMP + VirtIO-Net guest leaves: the Typed Alien-S blob (smp-net-leaves.elf,
 * mapped executable and called through its wrapper offsets) and the hardened C -O3 twin (net_c.o) run the same
 * hostile inputs. Each group must return the expected values in both implementations and leave byte-identical
 * tables, rings and registers; every out-of-range slice, misaligned MMIO base or out-of-range narrow store must
 * trap (ud2, SIGILL) in both. Groups: S1 object epochs (no resurrection, saturation to -1 instead of INT64_MAX
 * wraparound), S1 capabilities (forged -1/0/negative epochs, missing rights, slot bounds before scaling), PTE
 * encoding, short and negative net and trap-frame slices, corrupted virtio used rings and 64-bit cursors, the
 * scheduler and the TLB shootdown mailbox, then a seeded differential fuzz of the capability leaves and of
 * mutated Ethernet/ARP/IPv4/UDP/HTTP/RPC frames.
 * Usage: leaf_security_test LEAVES_ELF LEAVES_S [FUZZ_ITERS]
 * Output: "SEC <group> ok" per group and "LEAF-SECURITY PASS checks=N traps=N fuzz=N"; failures go to stderr. */
#define _GNU_SOURCE
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

#include "smp_net.h"
#include "wire_frames.h"

typedef int64_t i64;
typedef uint64_t u64;
typedef uint8_t u8;

/* Every exported leaf the probe drives, with its flattened (pointer, length) slice ABI. */
#define LEAVES(X)                                                  \
    X(pte_encode, (i64, i64, i64))                                 \
    X(obj_init, (void *, i64, i64, i64, i64))                      \
    X(obj_revoke_all, (void *, i64, i64))                          \
    X(cap_mint, (void *, i64, const void *, i64, i64, i64))        \
    X(cap_check, (const void *, i64, const void *, i64, i64, i64)) \
    X(cap_revoke_slot, (void *, i64, i64))                         \
    X(net_poll, (void *, i64, void *, i64, i64))                   \
    X(csum_add, (const void *, i64, i64, i64, i64))                \
    X(csum_fold, (i64))                                            \
    X(vnet_init, (void *, i64, void *, i64))                       \
    X(vnet_reset, (void *, i64))                                   \
    X(sched_tick, (void *, i64, void *, i64, i64))                 \
    X(sched_fault, (void *, i64, void *, i64, i64, i64))           \
    X(lapic_eoi, (void *, i64))                                    \
    X(lapic_timer, (void *, i64, i64, i64))                        \
    X(ipi_send, (void *, i64, i64, i64))                           \
    X(tlb_map, (void *, i64, i64, i64))                            \
    X(tlb_unmap, (void *, i64, i64))                               \
    X(tlb_shoot, (void *, i64, void *, i64, i64, i64))             \
    X(tlb_wait, (const void *, i64, i64, i64, i64))                \
    X(tlb_ack, (void *, i64, void *, i64, i64, i64))
#define DECL(n, a) extern i64 n a;
LEAVES(DECL)
typedef struct {
    const char *name;
    const u8 *lo, *hi; /* the implementation's code, where its bounds traps (ud2) must be */
#define FIELD(n, a) i64(*n) a;
    LEAVES(FIELD)
} Impl;
extern char __executable_start[], etext[];

/* All memory one implementation may touch; the two copies must stay byte-identical after every group. */
typedef struct {
    u8 *net, *mmio, *lapic, *mbox, *st, *pt;
    u8 objs[128], caps[256], frame[CTX_BYTES];
    u64 trace[512];
    int nt;
} Bufs;

static int g_fail, g_checks, g_traps;
static const char *g_group = "start";

static void fail(const Impl *im, int line, const char *what) {
    fprintf(stderr, "LEAF-SECURITY FAIL: group=%s impl=%s line=%d: %s\n", g_group, im->name, line, what);
    ++g_fail;
}
#define EXPECT(c)                         \
    do {                                  \
        ++g_checks;                       \
        if (!(c)) fail(im, __LINE__, #c); \
    } while (0)
/* Records every leaf result so the two implementations' result sequences are compared as well. */
static i64 rec(Bufs *b, i64 v) {
    if (b->nt < 512) b->trace[b->nt++] = (u64)v;
    return v;
}
#define R(e) rec(b, (e))

static void *xalloc(size_t align, size_t n) {
    void *p = aligned_alloc(align, n);
    if (!p) {
        fprintf(stderr, "LEAF-SECURITY FAIL: out of memory\n");
        exit(1);
    }
    memset(p, 0, n);
    return p;
}
static void bufs_init(Bufs *b) {
    memset(b, 0, sizeof *b);
    b->net = xalloc(4096, NET_LEN + 4096); /* slack for the misaligned-base trap case */
    b->mmio = xalloc(4096, 4096);
    b->lapic = xalloc(4096, 4096);
    b->mbox = xalloc(4096, 4096);
    b->st = xalloc(4096, ST_LEN);
    b->pt = xalloc(4096, 4096);
}
static void bufs_free(Bufs *b) { free(b->net), free(b->mmio), free(b->lapic), free(b->mbox), free(b->st), free(b->pt); }
/* First differing region of the two implementations' memory, or NULL. */
static const char *bufs_diff(const Bufs *a, const Bufs *c) {
    if (memcmp(a->net, c->net, NET_LEN)) return "net region";
    if (memcmp(a->mmio, c->mmio, 4096)) return "virtio-mmio registers";
    if (memcmp(a->lapic, c->lapic, 4096)) return "LAPIC registers";
    if (memcmp(a->mbox, c->mbox, 4096)) return "shootdown mailbox";
    if (memcmp(a->st, c->st, ST_LEN)) return "scheduler table";
    if (memcmp(a->pt, c->pt, 4096)) return "page table";
    if (memcmp(a->objs, c->objs, sizeof a->objs)) return "ObjectTable";
    if (memcmp(a->caps, c->caps, sizeof a->caps)) return "CapSlot table";
    if (memcmp(a->frame, c->frame, sizeof a->frame)) return "trap frame";
    if (a->nt != c->nt || memcmp(a->trace, c->trace, sizeof a->trace)) return "leaf results";
    return NULL;
}

static void p64(u8 *m, u64 o, u64 v) { memcpy(m + o, &v, 8); }
static void p32(u8 *m, u64 o, uint32_t v) { memcpy(m + o, &v, 4); }
static void p16(u8 *m, u64 o, uint16_t v) { memcpy(m + o, &v, 2); }
static u64 g64(const u8 *m, u64 o) {
    u64 v;
    memcpy(&v, m + o, 8);
    return v;
}
static u64 g32(const u8 *m, u64 o) {
    uint32_t v;
    memcpy(&v, m + o, 4);
    return v;
}
static u64 g16(const u8 *m, u64 o) {
    uint16_t v;
    memcpy(&v, m + o, 2);
    return v;
}
#define EP(b, id) ((i64)g64((b)->objs, (u64)(id) * 16))
#define STATE(b, id) g16((b)->objs, (u64)(id) * 16 + 14)

/* ---- S1 object epochs ---- */
static void grp_objects(const Impl *im, Bufs *b) {
    EXPECT(R(im->obj_init(b->objs, 128, 0, 10, 2)) == 0 && EP(b, 0) == 1 && STATE(b, 0) == 1);
    EXPECT(g32(b->objs, 8) == 10 && g16(b->objs, 12) == 2);
    EXPECT(R(im->obj_init(b->objs, 128, 0, 11, 2)) == 0 && EP(b, 0) == 2); /* advances, never back to 1 */
    /* A retired object never resurrects through obj_init or obj_revoke_all. */
    p64(b->objs, 16, (u64)-1);
    EXPECT(R(im->obj_init(b->objs, 128, 1, 99, 1)) == -2 && EP(b, 1) == -1 && STATE(b, 1) == 0);
    EXPECT(g32(b->objs, 24) == 0 && R(im->obj_revoke_all(b->objs, 128, 1)) == -2 && EP(b, 1) == -1);
    EXPECT(R(im->obj_init(b->objs, 128, 1, 99, 1)) == -2 && EP(b, 1) == -1);
    /* Any negative epoch (INT64_MIN, -5) with a live state is pinned to -1 and state 0. */
    p64(b->objs, 32, (u64)INT64_MIN), p16(b->objs, 46, 1);
    EXPECT(R(im->obj_init(b->objs, 128, 2, 7, 1)) == -2 && EP(b, 2) == -1 && STATE(b, 2) == 0);
    p64(b->objs, 48, (u64)-5), p16(b->objs, 62, 1);
    EXPECT(R(im->obj_revoke_all(b->objs, 128, 3)) == -2 && EP(b, 3) == -1 && STATE(b, 3) == 0);
    /* INT64_MAX saturates to the retired -1 instead of wrapping to INT64_MIN, through both leaves. */
    p64(b->objs, 64, (u64)INT64_MAX), p16(b->objs, 78, 1);
    EXPECT(R(im->obj_init(b->objs, 128, 4, 7, 1)) == -2 && EP(b, 4) == -1 && STATE(b, 4) == 0);
    p64(b->objs, 80, (u64)INT64_MAX), p16(b->objs, 94, 1);
    EXPECT(R(im->obj_revoke_all(b->objs, 128, 5)) == -2 && EP(b, 5) == -1 && STATE(b, 5) == 0);
    p64(b->objs, 96, (u64)INT64_MAX - 1), p16(b->objs, 110, 1);
    EXPECT(R(im->obj_revoke_all(b->objs, 128, 6)) == INT64_MAX && EP(b, 6) == INT64_MAX && STATE(b, 6) == 1);
    EXPECT(R(im->obj_revoke_all(b->objs, 128, 6)) == -2 && EP(b, 6) == -1 && STATE(b, 6) == 0);
    /* revoke-all of an uninitialized (epoch 0) entry retires it rather than minting epoch 1. */
    EXPECT(R(im->obj_revoke_all(b->objs, 128, 7)) == -2 && EP(b, 7) == -1);
    EXPECT(R(im->obj_init(b->objs, 128, 7, 1, 1)) == -2 && EP(b, 7) == -1);
    /* Out-of-range ids and short or negative tables are rejected before any scaled access. */
    u8 snap[128];
    memcpy(snap, b->objs, 128);
    static const i64 bad_id[] = {8, -1, INT64_MIN, INT64_MAX, (i64)1 << 59, (i64)1 << 60, (i64)1 << 61};
    for (size_t k = 0; k < sizeof bad_id / sizeof bad_id[0]; ++k) {
        EXPECT(R(im->obj_init(b->objs, 128, bad_id[k], 1, 1)) == -1);
        EXPECT(R(im->obj_revoke_all(b->objs, 128, bad_id[k])) == -1);
    }
    static const i64 bad_len[] = {15, 0, -1, -16, INT64_MIN};
    for (size_t k = 0; k < sizeof bad_len / sizeof bad_len[0]; ++k) {
        EXPECT(R(im->obj_init(b->objs, bad_len[k], 0, 1, 1)) == -1);
        EXPECT(R(im->obj_revoke_all(b->objs, bad_len[k], 0)) == -1);
    }
    EXPECT(memcmp(snap, b->objs, 128) == 0);
}

/* ---- S1 capabilities ---- */
static void forge(Bufs *b, int slot, u64 oid, i64 ep, uint32_t rights, uint16_t flags) {
    u8 *s = b->caps + slot * 32;
    p64(s, 0, oid), p64(s, 8, (u64)ep), p32(s, 16, rights), p32(s, 20, 1), p16(s, 24, 1), p16(s, 26, flags);
}
static void grp_caps(const Impl *im, Bufs *b) {
    EXPECT(R(im->obj_init(b->objs, 128, 0, 1, 2)) == 0);
    EXPECT(R(im->cap_mint(b->caps, 256, b->objs, 128, 0, 3)) == 0 && g64(b->caps, 8) == 1);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 0, 3)) == 1);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 0, 0)) == 1);
    /* Missing rights, including required bits above the 32-bit rights field. */
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 0, 4)) == 0);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 0, ((i64)1 << 32) | 1)) == 0);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 0, -1)) == 0);
    /* No minting against an uninitialized (0), retired (-1) or out-of-range object; the slot stays clean. */
    u8 zero[32] = {0};
    EXPECT(R(im->cap_mint(b->caps, 256, b->objs, 128, 1 | ((i64)1 << 32), 3)) == -1);
    p64(b->objs, 32, (u64)-1);
    EXPECT(R(im->cap_mint(b->caps, 256, b->objs, 128, 1 | ((i64)2 << 32), 3)) == -1);
    EXPECT(R(im->cap_mint(b->caps, 256, b->objs, 128, 1 | ((i64)8 << 32), 3)) == -1);
    EXPECT(R(im->cap_mint(b->caps, 256, b->objs, 128, 1 | (i64)0xffffffff00000000ull, 3)) == -1);
    EXPECT(memcmp(b->caps + 32, zero, 32) == 0);
    /* Slots outside the whole 32-byte entries are rejected before scaling, even for a live object. */
    static const i64 bad_slot[] = {8, 0xffffffff, 0x80000000};
    for (size_t k = 0; k < sizeof bad_slot / sizeof bad_slot[0]; ++k)
        EXPECT(R(im->cap_mint(b->caps, 256, b->objs, 128, bad_slot[k], 3)) == -1);
    static const i64 bad_cn[] = {31, 0, -1, -32, INT64_MIN};
    for (size_t k = 0; k < sizeof bad_cn / sizeof bad_cn[0]; ++k) {
        EXPECT(R(im->cap_mint(b->caps, bad_cn[k], b->objs, 128, 0, 3)) == -1);
        EXPECT(R(im->cap_check(b->caps, bad_cn[k], b->objs, 128, 0, 1)) == 0);
        EXPECT(R(im->cap_revoke_slot(b->caps, bad_cn[k], 0)) == -1);
    }
    /* Forged slots: epoch -1 with an out-of-range object (obj_get_epoch's -1 sentinel), epoch 0 against an
     * uninitialized object, INT64_MIN and -5 against objects forced to the same value, and a dead slot. */
    forge(b, 2, 999, -1, 0xffffffffu, 1);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 2, 1)) == 0);
    forge(b, 3, 3, 0, 0xffffffffu, 1);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 3, 1)) == 0);
    p64(b->objs, 64, (u64)INT64_MIN), p16(b->objs, 78, 1);
    forge(b, 4, 4, INT64_MIN, 0xffffffffu, 1);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 4, 1)) == 0);
    p64(b->objs, 80, (u64)-5), p16(b->objs, 94, 1);
    forge(b, 5, 5, -5, 0xffffffffu, 1);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 5, 1)) == 0);
    forge(b, 6, 0, 1, 0xffffffffu, 0);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 6, 1)) == 0);
    /* Re-init and revoke-all invalidate every earlier capability; a fresh mint restores exactly one. */
    EXPECT(R(im->obj_init(b->objs, 128, 0, 1, 2)) == 0 && R(im->cap_check(b->caps, 256, b->objs, 128, 0, 1)) == 0);
    EXPECT(R(im->cap_mint(b->caps, 256, b->objs, 128, 0, 1)) == 0);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 0, 1)) == 1);
    EXPECT(R(im->obj_revoke_all(b->objs, 128, 0)) == 3 && R(im->cap_check(b->caps, 256, b->objs, 128, 0, 1)) == 0);
    /* Slot indices that would wrap to entry 0 when scaled by 32, and negative slots. */
    EXPECT(R(im->cap_mint(b->caps, 256, b->objs, 128, 7, 1)) == 0);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 7, 1)) == 1);
    static const i64 wrap_slot[] = {-1, 8, (i64)1 << 59, (i64)1 << 58 | 7, INT64_MIN, INT64_MAX};
    for (size_t k = 0; k < sizeof wrap_slot / sizeof wrap_slot[0]; ++k) {
        EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, wrap_slot[k], 1)) == 0);
        EXPECT(R(im->cap_revoke_slot(b->caps, 256, wrap_slot[k])) == -1);
    }
    /* Per-slot revoke clears the live flag and bumps the slot epoch, saturating at 0xffffffff. */
    EXPECT(R(im->cap_revoke_slot(b->caps, 256, 7)) == 0 && g16(b->caps, 7 * 32 + 26) == 0 &&
           g32(b->caps, 7 * 32 + 20) == 2);
    EXPECT(R(im->cap_check(b->caps, 256, b->objs, 128, 7, 1)) == 0);
    p32(b->caps, 6 * 32 + 20, 0xffffffffu);
    EXPECT(R(im->cap_revoke_slot(b->caps, 256, 6)) == 0 && g32(b->caps, 6 * 32 + 20) == 0xffffffffu);
}

/* ---- PTE encoding (52-bit frame address, low 12 flag bits and NX only) and checksum folding ---- */
static u64 fold_ref(u64 s) {
    u64 x = (s & 0xffffffffu) + (s >> 32);
    for (int k = 0; k < 3; ++k) x = (x & 0xffff) + (x >> 16);
    return x;
}
static void grp_pte(const Impl *im, Bufs *b) {
    static const u64 sums[] = {
        0, 1, 0xffff, 0x10000, 0xffffffffu, 0x1ffffffffull, ~0ull, 1ull << 63, 0x8000ffff7fff0001ull};
    for (size_t k = 0; k < sizeof sums / sizeof sums[0]; ++k)
        EXPECT((u64)R(im->csum_fold((i64)sums[k])) == fold_ref(sums[k]));
    static const i64 v[][3] = {{-1, -1, 0},        {-1, 4095, 1},          {(i64)1 << 52 | 0x5000, 7, 5},
                               {INT64_MIN, 0, -1}, {0x1234567, 0x1007, 0}, {0, 0, INT64_MIN}};
    for (size_t k = 0; k < sizeof v / sizeof v[0]; ++k) {
        u64 want = ((u64)v[k][0] & 0xffffffffff000ull) | ((u64)v[k][1] & 4095) | (v[k][2] ? 1ull << 63 : 0);
        EXPECT((u64)R(im->pte_encode(v[k][0], v[k][1], v[k][2])) == want);
    }
}

/* ---- Net region: the driver state after vnet_init, three services and their capabilities ---- */
/* The descriptor tables hold the guest-physical G_NET base (net_poll never reads them), so both regions match. */
static void net_setup(const Impl *im, Bufs *b) {
    static const u8 ip[4] = {GUEST_IP_BYTES}, mac[6] = {GUEST_MAC_BYTES};
    static const uint16_t pts[3] = {7, 80, 9000};
    u8 *n = b->net;
    memset(n, 0, NET_LEN);
    memset(b->mmio, 0, 4096);
    u64 base = G_NET;
    p64(n, H_BASE, base);
    memcpy(n + H_IP, ip, 4), memcpy(n + H_MAC, mac, 6);
    for (int i = 0; i < NET_Q; ++i) {
        p64(n, NET_RXD + 16 * i, base + NET_RXB + (u64)i * NET_BUF), p32(n, NET_RXD + 16 * i + 8, NET_BUF);
        p16(n, NET_RXD + 16 * i + 12, 2), p64(n, NET_TXD + 16 * i, base + NET_TXB + (u64)i * NET_BUF);
        p16(n, NET_RXA + 4 + 2 * i, (uint16_t)i);
    }
    p64(n, H_RXAV, NET_Q), p32(n, NET_RXA, 1 | (NET_Q << 16)), p32(n, NET_TXA, 1);
    p16(n, NET_RXU, 1), p16(n, NET_TXU, 1);
    for (int i = 0; i < 3; ++i) {
        p16(n, NET_PT + 16 * i, pts[i]), p16(n, NET_PT + 16 * i + 2, (uint16_t)i), p32(n, NET_PT + 16 * i + 4, i + 1);
        if (im->obj_init(n + NET_OBJS, 128, i, i + 1, 3) ||
            im->cap_mint(n + NET_CAPS, 256, n + NET_OBJS, 128, i | ((i64)i << 32), 3))
            fail(im, __LINE__, "service capability setup");
    }
}
/* Places one received frame in RX buffer `id` and publishes it at used-ring position `pos` with length `len`. */
static void put_used(u8 *n, u64 pos, uint32_t id, const u8 *f, size_t fl, uint32_t len) {
    if (id < NET_Q) {
        u8 *buf = n + NET_RXB + (u64)id * NET_BUF;
        memset(buf, 0, VIRTIO_NET_HDR_SIZE);
        buf[10] = 1;
        memcpy(buf + VIRTIO_NET_HDR_SIZE, f, fl);
    }
    p32(n, NET_RXU + 4 + 8 * (pos & (NET_Q - 1)), id), p32(n, NET_RXU + 8 + 8 * (pos & (NET_Q - 1)), len);
}
static u8 g_echo[128];
static size_t g_echo_len;

/* ---- Short and negative slice lengths that return (the trapping ones run in grp_traps) ---- */
static void grp_slices(const Impl *im, Bufs *b) {
    net_setup(im, b);
    u8 *snap = xalloc(4096, NET_LEN);
    memcpy(snap, b->net, NET_LEN);
    static const i64 bad_mmio[] = {511, 0, -1, INT64_MIN}, bad_net[] = {NET_LEN - 1, 0, -1, INT64_MIN};
    for (int k = 0; k < 4; ++k) {
        EXPECT(R(im->vnet_init(b->mmio, bad_mmio[k], b->net, NET_LEN)) == -1);
        EXPECT(R(im->vnet_init(b->mmio, 512, b->net, bad_net[k])) == -1);
    }
    /* A device without the virtio magic is refused before any register or ring write. */
    EXPECT(R(im->vnet_init(b->mmio, 512, b->net, NET_LEN)) == -2);
    EXPECT(memcmp(snap, b->net, NET_LEN) == 0);
    free(snap);
    /* Scheduler table and trap frame: short and negative lengths fail closed. */
    static const i64 bad_fn[] = {CTX_BYTES - 1, 0, -1, -CTX_BYTES, INT64_MIN};
    for (int c = 0; c < 4; ++c) p64(b->st, ST_CPU(c) + P_CUR, (u64)-1), p64(b->st, ST_CPU(c) + P_LAST, (u64)-1);
    p32(b->st, ST_DOM(3) + D_STATE, DS_RUNNING), p64(b->st, ST_CPU(0) + P_CUR, 3);
    for (size_t k = 0; k < sizeof bad_fn / sizeof bad_fn[0]; ++k) {
        EXPECT(R(im->sched_tick(b->st, ST_LEN, b->frame, bad_fn[k], 0)) == -2);
        EXPECT(R(im->sched_fault(b->st, ST_LEN, b->frame, bad_fn[k], 0, 14)) == -2);
    }
    EXPECT(g64(b->st, ST_CPU(0) + P_TICKS) == 5 && g32(b->st, ST_DOM(3) + D_STATE) == DS_RUNNING);
    static const i64 bad_sn[] = {ST_LEN - 1, 0, -1, INT64_MIN}, bad_cpu[] = {4, -1, INT64_MIN, INT64_MAX};
    for (int k = 0; k < 4; ++k) {
        EXPECT(R(im->sched_tick(b->st, bad_sn[k], b->frame, CTX_BYTES, 0)) == -2);
        EXPECT(R(im->sched_tick(b->st, ST_LEN, b->frame, CTX_BYTES, bad_cpu[k])) == -2);
        EXPECT(R(im->sched_fault(b->st, bad_sn[k], b->frame, CTX_BYTES, 0, 14)) == -2);
        EXPECT(R(im->sched_fault(b->st, ST_LEN, b->frame, CTX_BYTES, bad_cpu[k], 14)) == -2);
    }
    EXPECT(g64(b->st, ST_CPU(0) + P_TICKS) == 5);
    /* Mailbox and page-table slices below their fixed sizes. */
    for (int k = 0; k < 4; ++k) {
        i64 mn = k == 0 ? MBOX_LEN - 1 : bad_net[k], pn = k == 0 ? 4095 : bad_net[k];
        EXPECT(R(im->tlb_shoot(b->mbox, mn, b->lapic, 4096, 2, 0x1000)) == -1);
        EXPECT(R(im->tlb_wait(b->mbox, mn, 2, 1, 10)) == -1);
        EXPECT(R(im->tlb_ack(b->mbox, mn, b->lapic, 4096, 1, 1)) == -1);
        EXPECT(R(im->tlb_map(b->pt, pn, 0x1000, 0x2003)) == -1 && R(im->tlb_unmap(b->pt, pn, 0x1000)) == -1);
    }
}

/* ---- Corrupted virtio used rings and 64-bit driver cursors ---- */
static void grp_rings(const Impl *im, Bufs *b) {
    net_setup(im, b);
    u8 *snap = xalloc(4096, NET_LEN), *n = b->net;
    /* A used index more than one ring ahead is refused before any write. */
    put_used(n, 0, 0, g_echo, g_echo_len, (uint32_t)(12 + g_echo_len));
    p16(n, NET_RXU + 2, NET_Q + 1);
    memcpy(snap, n, NET_LEN);
    EXPECT(R(im->net_poll(b->mmio, 512, n, NET_LEN, 32)) == -2 && memcmp(snap, n, NET_LEN) == 0);
    /* Bad used elements after one good frame: id outside the ring, length below the header or above NET_RX_MAX. */
    static const uint32_t bad_id[] = {NET_Q, 0xffffffffu, 0, 0, 0},
                          bad_ln[] = {60, 60, 11, NET_RX_MAX + 1, 0xffffffffu};
    for (int k = 0; k < 5; ++k) {
        net_setup(im, b);
        put_used(n, 0, 0, g_echo, g_echo_len, (uint32_t)(12 + g_echo_len));
        put_used(n, 1, bad_id[k], g_echo, g_echo_len, bad_ln[k]);
        p16(n, NET_RXU + 2, 2);
        EXPECT(R(im->net_poll(b->mmio, 512, n, NET_LEN, 32)) == -3 && g64(n, H_RXLAST) == 0 && g64(n, H_TXAV) == 0);
        EXPECT(g64(n, C_ECHO) == 1);
    }
    /* 16-bit used-index wraparound: positions 0xfffe, 0xffff and 0x10000 deliver three frames. */
    net_setup(im, b);
    p64(n, H_RXLAST, 0xfffe), p64(n, H_RXAV, 0x1003e), p64(n, H_TXAV, 0xfffe), p16(n, NET_TXU + 2, 0xfffe);
    for (u64 k = 0; k < 3; ++k) put_used(n, 0xfffe + k, (uint32_t)k, g_echo, g_echo_len, (uint32_t)(12 + g_echo_len));
    p16(n, NET_RXU + 2, 1);
    EXPECT(R(im->net_poll(b->mmio, 512, n, NET_LEN, 32)) == 3 && g64(n, H_RXLAST) == 1 && g64(n, C_TX) == 3);
    EXPECT(g64(n, H_TXAV) == 0x10001 && g64(n, H_RXAV) == 0x10041 && g16(n, NET_TXA + 2) == 1);
    /* Corrupted 64-bit cursors at INT64_MAX wrap modulo 2^64 like Alien-S i64 arithmetic. */
    net_setup(im, b);
    p64(n, H_RXLAST, (u64)INT64_MAX), p64(n, H_RXAV, (u64)INT64_MAX), p64(n, H_TXAV, (u64)INT64_MAX);
    p16(n, NET_TXU + 2, 0xffff);
    put_used(n, 63, 5, g_echo, g_echo_len, (uint32_t)(12 + g_echo_len));
    put_used(n, 0, 6, g_echo, g_echo_len, (uint32_t)(12 + g_echo_len));
    p16(n, NET_RXU + 2, 1);
    EXPECT(R(im->net_poll(b->mmio, 512, n, NET_LEN, 32)) == 2 && g64(n, H_RXLAST) == 1 && g64(n, C_TX) == 2);
    EXPECT(g64(n, H_TXAV) == (u64)INT64_MIN + 1 && g64(n, H_RXAV) == (u64)INT64_MIN + 1);
    /* A full TX ring (64 in flight) drops every frame as TXFULL but still reposts its RX buffer. */
    net_setup(im, b);
    p64(n, H_TXAV, NET_Q);
    for (u64 k = 0; k < 4; ++k) put_used(n, k, (uint32_t)k, g_echo, g_echo_len, (uint32_t)(12 + g_echo_len));
    p16(n, NET_RXU + 2, 4);
    EXPECT(R(im->net_poll(b->mmio, 512, n, NET_LEN, 32)) == 4 && g64(n, C_TXFULL) == 4 && g64(n, C_TX) == 0);
    EXPECT(g64(n, H_RXAV) == NET_Q + 4 && g64(n, H_TXAV) == NET_Q);
    /* Doorbells: with notification suppression off, a reply rings QueueNotify for TX (1) then RX (0). */
    static const uint16_t tx_flags[2] = {0, 1};
    for (int k = 0; k < 2; ++k) {
        net_setup(im, b);
        p16(n, NET_RXU, 0), p16(n, NET_TXU, tx_flags[k]);
        put_used(n, 0, 0, g_echo, g_echo_len, (uint32_t)(12 + g_echo_len));
        p16(n, NET_RXU + 2, 1);
        EXPECT(R(im->net_poll(b->mmio, 512, n, NET_LEN, 32)) == 1 && g32(b->mmio, VM_QUEUE_NOTIFY) == 0);
        EXPECT(g64(n, C_KICK) == (u64)(2 - k) && g64(n, C_NOKICK) == (u64)k);
    }
    free(snap);
}

/* ---- Device bring-up over plain memory: every identity, feature and base check, then queue 0 ---- */
static void mmio_dev(u8 *m, uint32_t magic, uint32_t ver, uint32_t dev, uint32_t feat) {
    memset(m, 0, 4096);
    p32(m, VM_MAGIC, magic), p32(m, VM_VERSION, ver), p32(m, VM_DEVICE_ID, dev), p32(m, VM_DEV_FEAT, feat);
    p32(m, VM_QUEUE_NUM_MAX, 256);
}
static void grp_vnet(const Impl *im, Bufs *b) {
    static const struct {
        uint32_t magic, ver, dev, feat;
        u64 base;
        i64 want;
    } c[] = {
        {0x74726976, 1, 1, 41, G_NET, -2},
        {0x74726975, 2, 1, 41, G_NET, -2},
        {0x74726976, 2, 2, 41, G_NET, -2},
        {0x74726976, 2, 1, 32, G_NET, -4},
        {0x74726976, 2, 1, 9, G_NET, -4},
        {0x74726976, 2, 1, 41, 0, -6},
        {0x74726976, 2, 1, 41, G_NET + 8, -6},
        {0x74726976, 2, 1, 41, (u64)INT64_MIN, -6},
        /* Plain memory reads QueueReady back as 1 when queue 1 is selected, so a full bring-up stops at -9;
         * the second case places the rings just below INT64_MAX so every queue address wraps modulo 2^64. */
        {0x74726976, 2, 1, 41, G_NET, -9},
        {0x74726976, 2, 1, 41, 0x7ffffffffffff000ull, -9},
    };
    for (size_t k = 0; k < sizeof c / sizeof c[0]; ++k) {
        net_setup(im, b);
        mmio_dev(b->mmio, c[k].magic, c[k].ver, c[k].dev, c[k].feat);
        p64(b->net, H_BASE, c[k].base);
        EXPECT(R(im->vnet_init(b->mmio, 512, b->net, NET_LEN)) == c[k].want);
        if (c[k].want == -9)
            EXPECT(g32(b->mmio, VM_QUEUE_DESC) == (uint32_t)(c[k].base + NET_RXD) && g32(b->mmio, VM_STATUS) == 11);
    }
}

/* ---- Scheduler cursors and counters ---- */
static void sched_setup(Bufs *b) {
    memset(b->st, 0, ST_LEN);
    for (int k = 0; k < CTX_BYTES; ++k) b->frame[k] = (u8)(k * 7 + 3);
    for (int c = 0; c < MAX_CPUS; ++c) p64(b->st, ST_CPU(c) + P_CUR, (u64)-1), p64(b->st, ST_CPU(c) + P_LAST, (u64)-1);
    for (int d = 0; d < 7; ++d) p32(b->st, ST_DOM(d) + D_STATE, DS_RUNNABLE), p32(b->st, ST_DOM(d) + D_AFF, 15);
}
static void grp_sched(const Impl *im, Bufs *b) {
    /* A corrupted round-robin cursor at INT64_MAX wraps to domain 0. */
    sched_setup(b);
    p64(b->st, ST_CPU(0) + P_LAST, (u64)INT64_MAX);
    EXPECT(R(im->sched_tick(b->st, ST_LEN, b->frame, CTX_BYTES, 0)) == 0 && g64(b->st, ST_CPU(0) + P_CUR) == 0);
    /* A run counter with bit 63 set is not a prior run (signed compare), so no migration is counted. */
    sched_setup(b);
    p64(b->st, ST_DOM(0) + D_RUNS, 1ull << 63), p32(b->st, ST_DOM(0) + D_CPU, 2);
    EXPECT(R(im->sched_tick(b->st, ST_LEN, b->frame, CTX_BYTES, 0)) == 0 && g64(b->st, ST_DOM(0) + D_MIGR) == 0);
    p64(b->st, ST_DOM(1) + D_RUNS, 1), p32(b->st, ST_DOM(1) + D_CPU, 2);
    EXPECT(R(im->sched_tick(b->st, ST_LEN, b->frame, CTX_BYTES, 0)) == 1 && g64(b->st, ST_DOM(1) + D_MIGR) == 1);
    /* Any negative current domain takes the idle path; a fault with no current domain is refused. */
    sched_setup(b);
    p64(b->st, ST_CPU(1) + P_CUR, (u64)INT64_MIN);
    EXPECT(R(im->sched_tick(b->st, ST_LEN, b->frame, CTX_BYTES, 1)) == 0 && g64(b->st, ST_CPU(1) + P_IDLE) == 1);
    EXPECT(R(im->sched_fault(b->st, ST_LEN, b->frame, CTX_BYTES, 2, 14)) == -3);
    /* A fault records only the low vector byte and retires the domain; a stop request idles every CPU. */
    EXPECT(R(im->sched_fault(b->st, ST_LEN, b->frame, CTX_BYTES, 1, 0x10e)) == 1);
    EXPECT(g32(b->st, ST_DOM(0) + D_STATE) == DS_FAULTED && g32(b->st, ST_DOM(0) + D_FVEC) == 14);
    p64(b->st, ST_STOP, 1);
    EXPECT(R(im->sched_tick(b->st, ST_LEN, b->frame, CTX_BYTES, 1)) == -1 && (i64)g64(b->st, ST_CPU(1) + P_CUR) == -1);
}

/* ---- TLB shootdown mailbox and page-table slots ---- */
static void grp_tlb(const Impl *im, Bufs *b) {
    EXPECT(R(im->tlb_map(b->pt, 4096, 0x5000, 0x9003)) == 0 && R(im->tlb_map(b->pt, 4096, 0x5000, 0x9003)) == -1);
    EXPECT(R(im->tlb_unmap(b->pt, 4096, (i64)0xfff0000000005000ull)) == 0 &&
           R(im->tlb_unmap(b->pt, 4096, 0x5000)) == -1);
    /* A sequence counter at UINT64_MAX wraps to 0; INT64_MIN masks never take the shorthand or touch an APIC id. */
    p64(b->mbox, MB_SEQ, ~0ull), p64(b->mbox, MB_OTHERS, (u64)INT64_MIN);
    EXPECT(R(im->tlb_shoot(b->mbox, MBOX_LEN, b->lapic, 4096, INT64_MIN, 0x7000)) == 0 && g32(b->lapic, 0x300) == 0);
    p64(b->mbox, MB_OTHERS, 0xe);
    for (int c = 0; c < 4; ++c) b->mbox[MB_APIC + c] = (u8)c;
    EXPECT(R(im->tlb_shoot(b->mbox, MBOX_LEN, b->lapic, 4096, 0xe, 0x8000)) == 1 && g32(b->lapic, 0x300) == 0xc4040);
    EXPECT(R(im->tlb_shoot(b->mbox, MBOX_LEN, b->lapic, 4096, 4, 0x9000)) == 2 && g32(b->lapic, 0x310) == 2u << 24);
    /* Waits are bounded by the poll limit (zero and negative limits fail after one poll). */
    EXPECT(R(im->tlb_wait(b->mbox, MBOX_LEN, 4, 2, 0)) == -1 && R(im->tlb_wait(b->mbox, MBOX_LEN, 4, 2, -5)) == -1);
    EXPECT(R(im->tlb_ack(b->mbox, MBOX_LEN, b->lapic, 4096, 2, 2)) == 2 &&
           R(im->tlb_wait(b->mbox, MBOX_LEN, 4, 2, 10)) == 0);
    EXPECT(R(im->tlb_ack(b->mbox, MBOX_LEN, b->lapic, 4096, 4, 2)) == -1 &&
           R(im->tlb_ack(b->mbox, MBOX_LEN, b->lapic, 4096, -1, 2)) == -1);
    /* A stuck ICR delivery-status bit times out instead of spinning forever. */
    p32(b->lapic, 0x300, 4096);
    EXPECT(R(im->ipi_send(b->lapic, 4096, 1, 0x4040)) == -1);
}

/* ---- Inputs that must trap (ud2) in both implementations, each run in a child process ---- */
static const u8 *g_trap_lo, *g_trap_hi;
/* Exit 42 only for a ud2 inside the implementation under test; any other SIGILL source exits 43. */
static void on_ill(int sig, siginfo_t *si, void *uc) {
    (void)sig, (void)uc;
    const u8 *pc = (const u8 *)si->si_addr;
    _exit(pc >= g_trap_lo && pc + 2 <= g_trap_hi && pc[0] == 0x0f && pc[1] == 0x0b ? 42 : 43);
}
#define NTRAPS 22
static void trap_case(const Impl *im, Bufs *b, int k) {
    u8 *n = b->net;
    switch (k) {
    case 0: im->net_poll(b->mmio, 512, n, NET_LEN - 1, 32); break;
    case 1: im->net_poll(b->mmio, 512, n, -1, 32); break;
    case 2: im->net_poll(b->mmio, 512, n, INT64_MIN, 0); break;    /* the length check precedes budget <= 0 */
    case 3: im->net_poll(b->mmio, 512, n + 1, NET_LEN, 32); break; /* misaligned ring MMIO */
    case 4: im->csum_add(n, NET_LEN, NET_LEN - 4, 8, 0); break;
    case 5: im->csum_add(n, NET_LEN, -2, 2, 0); break;
    case 6: im->csum_add(n, NET_LEN, 0, -1, 0); break;
    case 7: im->csum_add(n, NET_LEN, 0, 4097, 0); break;
    case 8: im->csum_add(n, NET_LEN - 1, 0, 2, 0); break;
    case 9: im->csum_add(n, NET_LEN, INT64_MAX - 1, 4, 0); break;
    case 10: im->vnet_reset(b->mmio, 0x70); break;
    case 11: im->vnet_reset(b->mmio + 2, 512); break;
    case 12: im->lapic_eoi(b->lapic, 0xb0); break;
    case 13: im->lapic_timer(b->lapic, 4096, (i64)1 << 32, 1); break;
    case 14: im->lapic_timer(b->lapic, 4096, 0x30, -1); break;
    case 15: im->ipi_send(b->lapic + 1, 4096, 0, 0x4040); break;
    case 16: im->obj_init(b->objs, 128, 0, (i64)1 << 32, 1); break;
    case 17: im->obj_init(b->objs, 128, 0, 1, 65536); break;
    case 18: im->obj_init(b->objs, 128, 0, 1, 1), im->cap_mint(b->caps, 256, b->objs, 128, 0, (i64)1 << 32); break;
    case 19: im->tlb_shoot(b->mbox + 4, MBOX_LEN, b->lapic, 4096, 1, 0); break;
    case 20: im->tlb_wait(b->mbox + 4, MBOX_LEN, 1, 1, 10); break;
    case 21: im->tlb_ack(b->mbox, MBOX_LEN, b->lapic + 2, 4096, 0, 1); break;
    }
}
static void grp_traps(const Impl *im, Bufs *b) {
    net_setup(im, b);
    put_used(b->net, 0, 0, g_echo, g_echo_len, (uint32_t)(12 + g_echo_len));
    p16(b->net, NET_RXU + 2, 1);
    fflush(NULL);
    for (int k = 0; k < NTRAPS; ++k) {
        pid_t pid = fork();
        if (pid == 0) {
            /* No core dump if the handler is bypassed (a piped core handler can take most of a second). */
            prctl(PR_SET_DUMPABLE, 0, 0, 0, 0);
            struct sigaction sa;
            memset(&sa, 0, sizeof sa);
            sa.sa_sigaction = on_ill, sa.sa_flags = SA_SIGINFO;
            sigaction(SIGILL, &sa, NULL);
            g_trap_lo = im->lo, g_trap_hi = im->hi;
            alarm(10);
            trap_case(im, b, k);
            _exit(0);
        }
        int st = 0;
        ++g_checks, ++g_traps;
        if (pid < 0 || waitpid(pid, &st, 0) != pid || !WIFEXITED(st) || WEXITSTATUS(st) != 42) {
            char m[112];
            snprintf(m, sizeof m, "trap case %d did not stop at a ud2 in its own code (status 0x%x)", k, st);
            fail(im, __LINE__, m);
        }
    }
}

/* ---- Seeded differential fuzz ---- */
static u64 g_rng;
static u64 rnd(void) {
    g_rng ^= g_rng << 13, g_rng ^= g_rng >> 7, g_rng ^= g_rng << 17;
    return g_rng;
}
static i64 pick_i64(void) {
    static const i64 hot[] = {
        0, 1, 2,          -1,           -2,           INT64_MAX,   INT64_MAX - 1, INT64_MIN, INT64_MIN + 1,
        7, 8, 0xffffffff, (i64)1 << 32, (i64)1 << 59, (i64)1 << 60};
    return (rnd() & 1) ? hot[rnd() % (sizeof hot / sizeof hot[0])] : (i64)(rnd() % 12) - 2;
}
typedef struct {
    u64 r;
    i64 a, c;
    int kind;
} CapOp;
/* One random capability operation or raw table corruption; returns the leaf result (0 for corruption). */
static i64 cap_op(const Impl *im, Bufs *b, const CapOp *o) {
    u64 r = o->r;
    switch (o->kind) {
    case 0: return im->obj_init(b->objs, 128, o->a, (i64)(r >> 32 & 0xffffffff), (i64)(r >> 16 & 0xffff));
    case 1: return im->obj_revoke_all(b->objs, 128, o->a);
    case 2:
        return im->cap_mint(b->caps, 256, b->objs, 128, (o->a & 0xffffffff) | (i64)((u64)o->c << 32),
                            (i64)(r >> 32 & 0xffffffff));
    case 3: return im->cap_check(b->caps, 256, b->objs, 128, o->a, (i64)(r >> 40 & 0x3f));
    case 4: return im->cap_revoke_slot(b->caps, 256, o->a);
    case 5: p64(b->objs, (r >> 8) % 8 * 16, (u64)o->a); return 0;
    default: p64(b->caps, (r >> 8) % 8 * 32 + ((r >> 12) & 1) * 8, (u64)o->a); return 0;
    }
}
/* Granted authority needs a live slot whose positive epoch equals its object's, and no init or revoke-all may
 * move a retired (negative) epoch anywhere but -1. */
static void cap_invariants(const Impl *im, const Bufs *b, const u8 *before, const CapOp *o, i64 res) {
    if (o->kind == 3 && res == 1) {
        if (o->a < 0 || o->a >= 8) {
            fail(im, __LINE__, "cap_check granted an out-of-range slot");
        } else {
            const u8 *s = b->caps + o->a * 32;
            u64 oid = g64(s, 0);
            i64 cep = (i64)g64(s, 8);
            if (cep <= 0 || oid >= 8 || EP(b, oid) != cep || g16(s, 26) == 0)
                fail(im, __LINE__, "cap_check granted without a live positive matching epoch");
        }
    }
    for (int k = 0; k < 8 && o->kind <= 1; ++k) {
        i64 was = (i64)g64(before, k * 16), now = EP(b, k);
        if (was < 0 && now != -1 && now != was) fail(im, __LINE__, "a retired object epoch was revived");
    }
}
static void fuzz_caps(const Impl *im[2], Bufs bb[2], int iters) {
    for (int i = 0; i < iters; ++i) {
        CapOp o;
        o.r = rnd(), o.kind = (int)(o.r % 7), o.a = pick_i64(), o.c = pick_i64();
        i64 res[2];
        for (int w = 0; w < 2; ++w) {
            u8 before[128];
            memcpy(before, bb[w].objs, 128);
            res[w] = cap_op(im[w], &bb[w], &o);
            cap_invariants(im[w], &bb[w], before, &o, res[w]);
        }
        ++g_checks;
        if (res[0] != res[1] || memcmp(bb[0].objs, bb[1].objs, 128) || memcmp(bb[0].caps, bb[1].caps, 256)) {
            fprintf(stderr, "LEAF-SECURITY FAIL: capability fuzz diverged at op %d (kind %d): aos=%lld c=%lld\n", i,
                    o.kind, (long long)res[0], (long long)res[1]);
            ++g_fail;
            return;
        }
    }
}
/* Mutated ARP, UDP echo, HTTP and RPC requests, optionally with checksums repaired after the mutation. */
static size_t make_frame(u8 *f) {
    u8 pl[256], rpc[96];
    size_t n = rnd() % 200;
    for (size_t k = 0; k < n; ++k) pl[k] = (u8)rnd();
    size_t len;
    switch (rnd() % 6) {
    case 0: len = w_arp_frame(f, (rnd() & 3) ? w_guest_ip : w_host_ip); break;
    case 1: len = w_udp_frame(f, 40000, 7, pl, n, (int)(rnd() & 0xff) & (int)(rnd() & 0xff)); break;
    case 2: {
        static const char *req[] = {"GET /a HTTP/1.0\r\n", "GET /abc HTTP/1.1\r\n\r\n", "GET / HTTP/1.0\r\n",
                                    "POST /x HTTP/1.0\r\n"};
        const char *q = req[rnd() % 4];
        len = w_udp_frame(f, 40000, 80, q, strlen(q), 0);
        break;
    }
    case 3: {
        static const uint16_t ops[8] = {0, 1, 2, 3, 4, 5, RPC_STOP - 1, RPC_STOP};
        size_t rn = w_rpc(rpc, ops[rnd() % 8], (uint32_t)rnd(), rnd(), rnd(), pl, n % 64);
        len = w_udp_frame(f, 40000, 9000, rpc, rn, 0);
        break;
    }
    case 4: len = w_udp_frame(f, 40000, (uint16_t)(rnd() % 3 ? 7 : rnd()), pl, n, WF_IP_OPT); break;
    default: len = w_udp_frame(f, 40000, 9000, pl, n, 0); break;
    }
    int muts = (int)(rnd() % 4);
    for (int k = 0; k < muts; ++k) f[rnd() % (len + 8)] ^= (u8)(1u << (rnd() % 8));
    if (rnd() % 4 == 0) len = (size_t)((i64)len + (i64)(rnd() % 17) - 8);
    if (len > NET_FRAME_MAX + 4 || (i64)len < 0) len = rnd() % 64;
    if (muts && (rnd() & 1) && len >= 34 && f[12] == 8 && f[13] == 0) {
        size_t ihl = (size_t)(f[14] & 15) * 4;
        if (ihl >= 20 && 14 + ihl <= len) {
            f[24] = f[25] = 0;
            w_be16(f + 24, (uint16_t)~w_fold(w_sum(f + 14, ihl, 0)));
            size_t ul = w_rd16(f + 14 + ihl + 4);
            if (14 + ihl + 8 <= len && ul >= 8 && 14 + ihl + ul <= len) {
                f[14 + ihl + 6] = f[14 + ihl + 7] = 0;
                w_be16(f + 14 + ihl + 6, w_udp_csum(f + 14, f + 14 + ihl, ul));
            }
        }
    }
    return len;
}
/* Starts every cursor just below the 16-bit wrap, then feeds identical mutated frames (one or a batch per poll)
 * to both implementations and requires identical results, net regions and registers after every poll. */
static void fuzz_frames(const Impl *im[2], Bufs bb[2], int iters) {
    u8 f[NET_FRAME_MAX + 64];
    uint16_t used = 0xff00, tx_seen = 0xff00;
    for (int w = 0; w < 2; ++w) {
        u8 *n = bb[w].net;
        p64(n, H_RXLAST, used), p64(n, H_RXAV, used + NET_Q), p64(n, H_TXAV, used);
        p16(n, NET_TXU + 2, used), p16(n, NET_TXA + 2, used), p16(n, NET_RXA + 2, (uint16_t)(used + NET_Q));
    }
    for (int i = 0; i < iters; ++i) {
        memset(f, 0, sizeof f);
        int batch = (rnd() % 8 == 0) ? 1 + (int)(rnd() % 8) : 1;
        u64 caprng = rnd();
        for (int w = 0; w < 2; ++w) {
            /* Occasionally revoke, re-grant or forge a service capability through the implementation's own leaves. */
            u8 *n = bb[w].net;
            int svc = (int)((caprng >> 8) % 3), sel = (int)(caprng % 64);
            if (sel == 1) im[w]->obj_revoke_all(n + NET_OBJS, 128, svc);
            if (sel == 2) p64(n, NET_CAPS + svc * 32 + 8, (u64)-1);
            if (sel == 3) im[w]->obj_init(n + NET_OBJS, 128, svc, svc + 1, 3);
            if (sel == 4) p16(n, NET_CAPS + svc * 32 + 26, 0);
            if (sel >= 56) im[w]->cap_mint(n + NET_CAPS, 256, n + NET_OBJS, 128, (i64)((u64)svc | (u64)svc << 32), 3);
        }
        u64 frng = rnd();
        uint16_t u0 = used;
        for (int k = 0; k < batch; ++k) {
            g_rng = (frng + (u64)k * 0x9e3779b97f4a7c15ull) | 1;
            size_t len = make_frame(f);
            uint32_t ln = (uint32_t)(VIRTIO_NET_HDR_SIZE + len);
            if (rnd() % 64 == 0) ln = (uint32_t)rnd();
            if (ln > NET_RX_MAX || ln < VIRTIO_NET_HDR_SIZE)
                ln = (uint32_t)(VIRTIO_NET_HDR_SIZE + (len % NET_FRAME_MAX));
            for (int w = 0; w < 2; ++w) put_used(bb[w].net, (uint16_t)(u0 + k), (uint16_t)(u0 + k) % NET_Q, f, len, ln);
        }
        used = (uint16_t)(u0 + batch);
        g_rng = (frng ^ 0x5bd1e995u) | 1;
        i64 r[2];
        uint16_t rx_flags = (uint16_t)(frng >> 60 & 1), tx_flags = (uint16_t)(frng >> 61 & 1);
        for (int w = 0; w < 2; ++w) {
            p16(bb[w].net, NET_RXU, rx_flags), p16(bb[w].net, NET_TXU, tx_flags);
            p16(bb[w].net, NET_RXU + 2, used);
            r[w] = im[w]->net_poll(bb[w].mmio, 512, bb[w].net, NET_LEN, 32);
            /* The simulated device completes every queued reply in order. */
            uint16_t avail = (uint16_t)g16(bb[w].net, NET_TXA + 2), seen = tx_seen;
            for (; seen != avail; ++seen)
                p32(bb[w].net, NET_TXU + 4 + 8u * (seen % NET_Q),
                    (uint32_t)g16(bb[w].net, NET_TXA + 4 + 2u * (seen % NET_Q)));
            p16(bb[w].net, NET_TXU + 2, seen);
            if (w) tx_seen = seen;
        }
        ++g_checks;
        if (r[0] != r[1] || r[0] != batch || memcmp(bb[0].net, bb[1].net, NET_LEN) ||
            memcmp(bb[0].mmio, bb[1].mmio, 4096)) {
            fprintf(stderr, "LEAF-SECURITY FAIL: frame fuzz diverged at iteration %d: aos=%lld c=%lld batch=%d\n", i,
                    (long long)r[0], (long long)r[1], batch);
            ++g_fail;
            return;
        }
    }
}

/* ---- Loading the Alien-S blob ---- */
static char *slurp(const char *path, size_t *n) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    *n = (size_t)ftell(f);
    fseek(f, 0, SEEK_SET);
    char *b = calloc(1, *n + 1);
    if (!b || fread(b, 1, *n, f) != *n) return fclose(f), free(b), NULL;
    fclose(f);
    return b;
}
static void *aos_sym(const u8 *code, const char *wrap, const char *name) {
    char pat[96];
    snprintf(pat, sizeof pat, ".set %s, smp_net_leaves+", name);
    const char *p = strstr(wrap, pat);
    if (!p) {
        fprintf(stderr, "LEAF-SECURITY FAIL: %s missing from the wrapper\n", name);
        exit(1);
    }
    return (void *)(code + strtoull(p + strlen(pat), NULL, 10));
}
static int load_aos(Impl *im, const char *elf, const char *wrap_path) {
    size_t wn;
    char *wrap = slurp(wrap_path, &wn);
    const char *inc = wrap ? strstr(wrap, ".incbin \"") : NULL, *comma = inc ? strstr(inc, "\",") : NULL;
    if (!comma) return -1;
    unsigned long off = strtoul(comma + 2, NULL, 10);
    int fd = open(elf, O_RDONLY | O_CLOEXEC);
    struct stat st;
    if (fd < 0 || fstat(fd, &st) || (unsigned long)st.st_size <= off) return -1;
    u8 *m = mmap(NULL, (size_t)st.st_size, PROT_READ | PROT_EXEC, MAP_PRIVATE, fd, 0);
    close(fd);
    if (m == MAP_FAILED) return -1;
    im->name = "aos", im->lo = m + off, im->hi = m + (size_t)st.st_size;
#define SYM(n, a) im->n = (i64(*) a)aos_sym(m + off, wrap, #n);
    LEAVES(SYM)
    free(wrap);
    return 0;
}

typedef void (*group_fn)(const Impl *, Bufs *);
/* Runs one group on fresh memory for each implementation and requires byte-identical results. */
static void run_group(const char *name, group_fn g, const Impl *im[2]) {
    int f0 = g_fail;
    g_group = name;
    Bufs bb[2];
    for (int w = 0; w < 2; ++w) bufs_init(&bb[w]), g(im[w], &bb[w]);
    const char *d = bufs_diff(&bb[0], &bb[1]);
    ++g_checks;
    if (d) fprintf(stderr, "LEAF-SECURITY FAIL: group=%s: Alien-S and C differ in the %s\n", name, d), ++g_fail;
    for (int w = 0; w < 2; ++w) bufs_free(&bb[w]);
    if (g_fail == f0) printf("SEC %s ok\n", name);
}

int main(int argc, char **argv) {
    if (argc != 3 && argc != 4) {
        fprintf(stderr, "usage: leaf_security_test LEAVES_ELF LEAVES_S [FUZZ_ITERS]\n");
        return 2;
    }
    int iters = argc == 4 ? atoi(argv[3]) : 50000;
    Impl aos, c = {"c", (const u8 *)__executable_start, (const u8 *)etext,
#define CFN(n, a) n,
                   LEAVES(CFN)};
    if (load_aos(&aos, argv[1], argv[2]) != 0) {
        fprintf(stderr, "LEAF-SECURITY FAIL: cannot map the Alien-S leaves\n");
        return 1;
    }
    const Impl *im[2] = {&aos, &c};
    g_echo_len = w_udp_frame(g_echo, 40000, 7, "hello", 5, 0);
    run_group("s1-object-epochs", grp_objects, im);
    run_group("s1-capabilities", grp_caps, im);
    run_group("pte-encode-csum-fold", grp_pte, im);
    run_group("short-negative-slices", grp_slices, im);
    run_group("corrupted-virtio-rings", grp_rings, im);
    run_group("vnet-bringup", grp_vnet, im);
    run_group("scheduler-cursors", grp_sched, im);
    run_group("tlb-shootdown", grp_tlb, im);
    run_group("trap-parity", grp_traps, im);
    Bufs bb[2];
    g_group = "fuzz";
    for (int w = 0; w < 2; ++w) bufs_init(&bb[w]);
    g_rng = 0x2545f4914f6cdd1dull;
    fuzz_caps(im, bb, iters * 4);
    for (int w = 0; w < 2; ++w) net_setup(im[w], &bb[w]);
    fuzz_frames(im, bb, iters);
    for (int w = 0; w < 2; ++w) bufs_free(&bb[w]);
    if (g_fail) {
        fprintf(stderr, "LEAF-SECURITY FAIL: %d of %d checks failed\n", g_fail, g_checks);
        return 1;
    }
    printf("SEC fuzz ok\nLEAF-SECURITY PASS checks=%d traps=%d fuzz=%d\n", g_checks, g_traps, iters * 5);
    return 0;
}
