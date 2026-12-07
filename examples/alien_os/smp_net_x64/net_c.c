/* Bare-metal C (-O3) twin of the Typed Alien-S leaves in net_emit.aln. Same exported names, layouts,
 * checks and results; every slice access is checked like the Alien-S expander does, and a failed check
 * traps with ud2. The guest kernel links either this object or the emitted Alien-S blob. Cursor, counter
 * and sequence arithmetic is unsigned, so it wraps modulo 2^64 exactly like Alien-S i64 arithmetic instead
 * of being signed-overflow undefined behavior that -O3 may assume away. The S1 capability leaves mirror the
 * hardened tests/alien_s_os_selftest.aln leaves (and bench/alien_os/kvm/kvm_c_kernel.h): retired objects never
 * resurrect, epochs saturate to -1 instead of wrapping, and non-positive epochs never carry authority. */
#include <stddef.h>
#include <stdint.h>

#include "smp_net.h"

typedef uint8_t u8;
typedef int64_t i64;
typedef uint64_t u64;

#define CHECK(c)                                   \
    do {                                           \
        if (__builtin_expect(!(c), 0)) __builtin_trap(); \
    } while (0)
#define IN(n, i, w) ((n) >= (w) && (i) >= 0 && (i) <= (n) - (w))

const char smp_leaves_name[] = "c";

static inline u64 ld64(const u8 *p, i64 n, i64 i) {
    CHECK(IN(n, i, 8));
    u64 v;
    __builtin_memcpy(&v, p + i, 8);
    return v;
}
static inline u64 ld32(const u8 *p, i64 n, i64 i) {
    CHECK(IN(n, i, 4));
    uint32_t v;
    __builtin_memcpy(&v, p + i, 4);
    return v;
}
static inline u64 ld16(const u8 *p, i64 n, i64 i) {
    CHECK(IN(n, i, 2));
    uint16_t v;
    __builtin_memcpy(&v, p + i, 2);
    return v;
}
static inline u64 ld8(const u8 *p, i64 n, i64 i) {
    CHECK(IN(n, i, 1));
    return p[i];
}
static inline void st64(u8 *p, i64 n, i64 i, u64 v) {
    CHECK(IN(n, i, 8));
    __builtin_memcpy(p + i, &v, 8);
}
static inline void st32(u8 *p, i64 n, i64 i, u64 v) {
    CHECK(IN(n, i, 4) && v <= 0xffffffffu);
    uint32_t w = (uint32_t)v;
    __builtin_memcpy(p + i, &w, 4);
}
static inline void st16(u8 *p, i64 n, i64 i, u64 v) {
    CHECK(IN(n, i, 2) && v <= 0xffffu);
    uint16_t w = (uint16_t)v;
    __builtin_memcpy(p + i, &w, 2);
}
static inline void st8(u8 *p, i64 n, i64 i, u64 v) {
    CHECK(IN(n, i, 1) && v <= 0xffu);
    p[i] = (u8)v;
}
static inline u64 mld32(const u8 *p, i64 n, i64 i) {
    CHECK(((uintptr_t)p & 3) == 0 && (i & 3) == 0 && IN(n, i, 4));
    return *(const volatile uint32_t *)(p + i);
}
static inline u64 mld64(const u8 *p, i64 n, i64 i) {
    CHECK(((uintptr_t)p & 7) == 0 && (i & 7) == 0 && IN(n, i, 8));
    return *(const volatile uint64_t *)(p + i);
}
static inline void mst32(u8 *p, i64 n, i64 i, u64 v) {
    CHECK(((uintptr_t)p & 3) == 0 && (i & 3) == 0 && IN(n, i, 4) && v <= 0xffffffffu);
    *(volatile uint32_t *)(p + i) = (uint32_t)v;
}
static inline void mst64(u8 *p, i64 n, i64 i, u64 v) {
    CHECK(((uintptr_t)p & 7) == 0 && (i & 7) == 0 && IN(n, i, 8));
    *(volatile uint64_t *)(p + i) = v;
}
static inline void fence_acq(void) { __asm__ volatile("lfence" ::: "memory"); }
static inline void fence_rel(void) { __asm__ volatile("sfence" ::: "memory"); }
static inline void fence_rw(void) { __asm__ volatile("mfence" ::: "memory"); }
static inline u64 bs16(u64 v) { return (v >> 8) | ((v << 8) & 0xff00); }
static inline u64 ldbe16(const u8 *p, i64 n, i64 i) { return (ld8(p, n, i) << 8) | ld8(p, n, i + 1); }
#define CNT(p, n, off) st64(p, n, off, ld64(p, n, off) + 1)
/* [x, x+n) lies inside the NET_LEN region (net_emit.aln win!); every per-frame leaf first requires nl >= NET_LEN. */
#define WIN(x, n) CHECK((x) >= 0 && (x) <= NET_LEN - (n))
#define NETLEN_OK() CHECK(nl >= NET_LEN)
#define NET u8 *net, i64 nl

/* ---- S1 capability leaves (tests/alien_s_os_selftest.aln) ---- */
i64 pte_encode(i64 phys, i64 flags, i64 nx) {
    return (i64)(((u64)phys & 0xffffffffff000ull) | ((u64)flags & 4095) | (nx ? 1ull << 63 : 0));
}
/* ObjectTable[id] epoch, or -1 for an id outside the whole 16-byte entries (checked before scaling). */
static i64 obj_get_epoch(const u8 *objs, i64 on, i64 id) {
    if (id < 0 || id >= (on >> 4)) return -1;
    return (i64)ld64(objs, on, id * 16);
}
/* Monotonic (re)initialization: a zeroed entry starts at epoch 1 and a live one advances to epoch + 1,
 * invalidating every earlier capability. A retired (< 0) or saturated (INT64_MAX) entry is never resurrected:
 * it is pinned to epoch -1 with state 0 and the call returns -2. */
i64 obj_init(u8 *objs, i64 on, i64 id, i64 owner, i64 kind) {
    if (id < 0 || id >= (on >> 4)) return -1;
    i64 off = id * 16, old = (i64)ld64(objs, on, off);
    if (old < 0 || old == INT64_MAX) {
        st64(objs, on, off, (u64)-1);
        st16(objs, on, off + 14, 0);
        return -2;
    }
    st64(objs, on, off, (u64)old + 1);
    st32(objs, on, off + 8, (u64)owner);
    st16(objs, on, off + 12, (u64)kind);
    st16(objs, on, off + 14, 1);
    return 0;
}
/* O(1) revoke-all: bumps a positive epoch below INT64_MAX and returns it; an uninitialized (0), retired (< 0)
 * or saturated (INT64_MAX) entry retires permanently to epoch -1 with state 0 (-2) instead of wrapping. */
i64 obj_revoke_all(u8 *objs, i64 on, i64 id) {
    if (id < 0 || id >= (on >> 4)) return -1;
    i64 off = id * 16, ep = (i64)ld64(objs, on, off);
    if (ep <= 0 || ep == INT64_MAX) {
        st64(objs, on, off, (u64)-1);
        st16(objs, on, off + 14, 0);
        return -2;
    }
    st64(objs, on, off, (u64)ep + 1);
    return ep + 1;
}
/* `slot_obj` packs the slot in its low 32 bits and the object id in its high 32 bits. The masked slot is
 * checked against the whole 32-byte entries before it is scaled; only a positive authoritative epoch mints. */
i64 cap_mint(u8 *caps, i64 cn, const u8 *objs, i64 on, i64 slot_obj, i64 rights) {
    i64 slot = slot_obj & 0xffffffff, oid = (i64)((u64)slot_obj >> 32);
    if (slot >= (cn >> 5)) return -1;
    i64 off = slot * 32, ep = obj_get_epoch(objs, on, oid);
    if (ep <= 0) return -1;
    st64(caps, cn, off, (u64)oid);
    st64(caps, cn, off + 8, (u64)ep);
    st32(caps, cn, off + 16, (u64)rights);
    st32(caps, cn, off + 20, 1);
    st16(caps, cn, off + 24, 1);
    st16(caps, cn, off + 26, 1);
    return 0;
}
/* A live slot authorizes `req` only with every required right and a positive epoch equal to the object's
 * authoritative one; both rejections happen before the lookup, so a forged -1, 0 or negative epoch can never
 * match obj_get_epoch's -1 sentinel, an uninitialized object or a retired one. */
i64 cap_check(const u8 *caps, i64 cn, const u8 *objs, i64 on, i64 slot, i64 req) {
    if (slot < 0 || slot >= (cn >> 5)) return 0;
    i64 off = slot * 32;
    if (ld16(caps, cn, off + 26) == 0) return 0;
    i64 cep = (i64)ld64(caps, cn, off + 8);
    if (cep <= 0 || (ld32(caps, cn, off + 16) & (u64)req) != (u64)req) return 0;
    return cep == obj_get_epoch(objs, on, (i64)ld64(caps, cn, off)) ? 1 : 0;
}
i64 cap_revoke_slot(u8 *caps, i64 cn, i64 slot) {
    if (slot < 0 || slot >= (cn >> 5)) return -1;
    i64 off = slot * 32;
    u64 se = ld32(caps, cn, off + 20);
    st16(caps, cn, off + 26, 0);
    if (se < 0xffffffffu) st32(caps, cn, off + 20, se + 1);
    return 0;
}

/* ---- virtio-mmio bring-up ---- */
i64 vnet_reset(u8 *m, i64 mn) {
    mst32(m, mn, VM_STATUS, 0);
    fence_rw();
    for (i64 tries = 100000; tries > 0; --tries)
        if (mld32(m, mn, VM_STATUS) == 0) return 0;
    return -1;
}
static i64 vnet_addr(u8 *m, i64 mn, i64 off, i64 addr) {
    mst32(m, mn, off, (u64)addr & 0xffffffffu);
    mst32(m, mn, off + 4, (u64)addr >> 32);
    return 0;
}
static i64 vnet_queue(u8 *m, i64 mn, i64 q, i64 base, i64 ring) {
    mst32(m, mn, VM_QUEUE_SEL, (u64)q);
    fence_rw();
    if (mld32(m, mn, VM_QUEUE_NUM_MAX) < NET_Q || mld32(m, mn, VM_QUEUE_READY) != 0) return -1;
    mst32(m, mn, VM_QUEUE_NUM, NET_Q);
    u64 ra = (u64)base + (u64)ring;
    i64 a = vnet_addr(m, mn, VM_QUEUE_DESC, (i64)ra);
    i64 b = vnet_addr(m, mn, VM_QUEUE_DRIVER, (i64)(ra + 1024));
    i64 c = vnet_addr(m, mn, VM_QUEUE_DEVICE, (i64)(ra + 2048));
    fence_rw();
    mst32(m, mn, VM_QUEUE_READY, (u64)(1 + a + b + c));
    return mld32(m, mn, VM_QUEUE_READY) == 1 ? 0 : -1;
}
static i64 vnet_mac(const u8 *m, i64 mn, NET) {
    if (nl < NET_LEN) return -1;
    for (i64 tries = 16; tries > 0; --tries) {
        u64 g0 = mld32(m, mn, VM_CONFIG_GEN), lo = mld32(m, mn, VM_CONFIG);
        u64 hi = mld32(m, mn, VM_CONFIG + 4), g1 = mld32(m, mn, VM_CONFIG_GEN);
        fence_acq();
        if (g0 == g1) {
            st32(net, nl, H_MAC, lo);
            st16(net, nl, H_MAC + 4, hi & 0xffff);
            return 0;
        }
    }
    return -1;
}
static i64 vnet_rings(NET) {
    if (nl < NET_LEN) return -1;
    u64 base = ld64(net, nl, H_BASE);
    for (i64 i = 0; i < NET_Q; ++i) {
        i64 rd = NET_RXD + i * 16, td = NET_TXD + i * 16;
        st64(net, nl, rd, base + NET_RXB + ((u64)i << 11));
        st32(net, nl, rd + 8, NET_BUF);
        st16(net, nl, rd + 12, 2);
        st16(net, nl, rd + 14, 0);
        st64(net, nl, td, base + NET_TXB + ((u64)i << 11));
        st32(net, nl, td + 8, 0);
        st16(net, nl, td + 12, 0);
        st16(net, nl, td + 14, 0);
        st16(net, nl, NET_RXA + 4 + i * 2, (u64)i);
    }
    st64(net, nl, H_RXLAST, 0);
    st64(net, nl, H_RXAV, NET_Q);
    st64(net, nl, H_TXAV, 0);
    st32(net, nl, NET_RXU, 0);
    st32(net, nl, NET_TXU, 0);
    fence_rel();
    mst32(net, nl, NET_TXA, 1);
    mst32(net, nl, NET_RXA, 1 | (NET_Q << 16));
    return 0;
}
i64 vnet_init(u8 *m, i64 mn, NET) {
    if (mn < 512 || nl < NET_LEN) return -1;
    u64 magic = mld32(m, mn, VM_MAGIC), ver = mld32(m, mn, VM_VERSION), dev = mld32(m, mn, VM_DEVICE_ID);
    fence_acq();
    if (magic != 0x74726976 || ver != 2 || dev != 1) return -2;
    if (vnet_reset(m, mn) != 0) return -3;
    mst32(m, mn, VM_STATUS, 1);
    mst32(m, mn, VM_STATUS, 3);
    mst32(m, mn, VM_DEV_FEAT_SEL, 0);
    fence_rw();
    u64 f0 = mld32(m, mn, VM_DEV_FEAT);
    mst32(m, mn, VM_DEV_FEAT_SEL, 1);
    fence_rw();
    u64 f1 = mld32(m, mn, VM_DEV_FEAT);
    if ((f0 & 32) == 0 || (f1 & 9) != 9) return -4;
    mst32(m, mn, VM_DRV_FEAT_SEL, 0);
    mst32(m, mn, VM_DRV_FEAT, 32);
    mst32(m, mn, VM_DRV_FEAT_SEL, 1);
    mst32(m, mn, VM_DRV_FEAT, 9);
    mst32(m, mn, VM_STATUS, 11);
    fence_rw();
    if ((mld32(m, mn, VM_STATUS) & 8) == 0) return -5;
    i64 base = (i64)ld64(net, nl, H_BASE);
    if (base <= 0 || (base & 4095) != 0) return -6;
    if (vnet_rings(net, nl) != 0) return -7;
    if (vnet_queue(m, mn, 0, base, NET_RXD) != 0) return -8;
    if (vnet_queue(m, mn, 1, base, NET_TXD) != 0) return -9;
    if (vnet_mac(m, mn, net, nl) != 0) return -10;
    mst32(m, mn, VM_STATUS, 15);
    fence_rw();
    return mld32(m, mn, VM_STATUS) == 15 ? 0 : -11;
}

/* ---- Checksums, copies, ARP ---- */
i64 csum_add(const u8 *net, i64 nl, i64 off, i64 n, i64 acc) {
    NETLEN_OK();
    CHECK(off >= 0 && off <= NET_LEN && n >= 0 && n <= 4096 && off + n <= NET_LEN);
    i64 i = off, end = off + n;
    u64 s = (u64)acc;
    while (i + 16 <= end) {
        u64 w0 = ld64(net, nl, i), w1 = ld64(net, nl, i + 8);
        s += (w0 & 0xffffffffu) + (w0 >> 32) + (w1 & 0xffffffffu) + (w1 >> 32);
        i += 16;
    }
    if (i + 8 <= end) {
        u64 w = ld64(net, nl, i);
        s += (w & 0xffffffffu) + (w >> 32);
        i += 8;
    }
    if (i + 4 <= end) {
        s += ld32(net, nl, i);
        i += 4;
    }
    if (i + 2 <= end) {
        s += ld16(net, nl, i);
        i += 2;
    }
    if (i < end) s += ld8(net, nl, i);
    return (i64)s;
}
i64 csum_fold(i64 s) {
    u64 x = ((u64)s & 0xffffffffu) + ((u64)s >> 32);
    x = (x & 0xffff) + (x >> 16);
    x = (x & 0xffff) + (x >> 16);
    x = (x & 0xffff) + (x >> 16);
    return (i64)x;
}
static i64 copy_bytes(NET, i64 dst, i64 src, i64 n) {
    NETLEN_OK();
    CHECK(n >= 0 && n <= 4096 && dst >= 0 && dst <= NET_LEN && src >= 0 && src <= NET_LEN && dst + n <= NET_LEN &&
          src + n <= NET_LEN);
    i64 i = 0;
    for (; i + 8 <= n; i += 8) st64(net, nl, dst + i, ld64(net, nl, src + i));
    for (; i < n; ++i) st8(net, nl, dst + i, ld8(net, nl, src + i));
    return n;
}
static i64 arp_reply(NET, i64 rb, i64 n, i64 tb) {
    WIN(rb, 42);
    WIN(tb, 42);
    NETLEN_OK();
    if (n < 42 || ld32(net, nl, rb + 14) != 0x00080100u || ld32(net, nl, rb + 18) != 0x01000406u ||
        ld32(net, nl, rb + 38) != ld32(net, nl, H_IP)) {
        CNT(net, nl, C_DOTHER);
        return 0;
    }
    st32(net, nl, tb, ld32(net, nl, rb + 22));
    st16(net, nl, tb + 4, ld16(net, nl, rb + 26));
    st32(net, nl, tb + 6, ld32(net, nl, H_MAC));
    st16(net, nl, tb + 10, ld16(net, nl, H_MAC + 4));
    st16(net, nl, tb + 12, 0x0608);
    st32(net, nl, tb + 14, 0x00080100u);
    st32(net, nl, tb + 18, 0x02000406u);
    st32(net, nl, tb + 22, ld32(net, nl, H_MAC));
    st16(net, nl, tb + 26, ld16(net, nl, H_MAC + 4));
    st32(net, nl, tb + 28, ld32(net, nl, H_IP));
    st32(net, nl, tb + 32, ld32(net, nl, rb + 22));
    st16(net, nl, tb + 36, ld16(net, nl, rb + 26));
    st32(net, nl, tb + 38, ld32(net, nl, rb + 28));
    CNT(net, nl, C_ARP);
    return 42;
}

/* ---- IPv4/UDP, port capabilities, reply headers ---- */
static i64 port_find(const u8 *net, i64 nl, i64 port) {
    NETLEN_OK();
    for (i64 pe = NET_PT; pe < NET_PT + 64; pe += 16)
        if ((i64)ld16(net, nl, pe) == port && ld32(net, nl, pe + 4) != 0) return pe;
    return -1;
}
static i64 svc_cap_ok(const u8 *net, i64 nl, i64 slot, i64 rights) {
    NETLEN_OK();
    if ((u64)slot > 7) return 0;
    i64 off = NET_CAPS + slot * 32;
    if (ld16(net, nl, off + 26) == 0) return 0;
    u64 oid = ld64(net, nl, off);
    if (oid > 7) return 0;
    i64 oo = NET_OBJS + (i64)oid * 16;
    if (ld16(net, nl, oo + 14) == 0) return 0;
    if (ld64(net, nl, off + 8) != ld64(net, nl, oo)) return 0;
    if ((ld32(net, nl, off + 16) & (u64)rights) != (u64)rights) return 0;
    return 1;
}
static i64 udp_build(NET, i64 rb, i64 u, i64 tb, i64 rl, u64 our_ip, u64 peer_ip) {
    WIN(rb, 30);
    WIN(u, 4);
    WIN(tb, 42);
    NETLEN_OK();
    i64 ip = tb + 14, ou = tb + 34, ulen = rl + 8, tot = rl + 28;
    u64 id = (ld64(net, nl, H_IPID) + 1) & 0xffff;
    u64 ulen_be = bs16((u64)ulen), tot_be = bs16((u64)tot), id_be = bs16(id);
    u64 up_src = ld16(net, nl, u + 2), up_dst = ld16(net, nl, u);
    u64 ip_pair = our_ip + peer_ip;
    st64(net, nl, H_IPID, id);
    st32(net, nl, tb, ld32(net, nl, rb + 6));
    st16(net, nl, tb + 4, ld16(net, nl, rb + 10));
    st32(net, nl, tb + 6, ld32(net, nl, H_MAC));
    st16(net, nl, tb + 10, ld16(net, nl, H_MAC + 4));
    st16(net, nl, tb + 12, 0x0008);
    st16(net, nl, ip, 0x0045);
    st16(net, nl, ip + 2, tot_be);
    st16(net, nl, ip + 4, id_be);
    st16(net, nl, ip + 6, 0x0040);
    st16(net, nl, ip + 8, 0x1140);
    st16(net, nl, ip + 10, (u64)csum_fold((i64)(4549u + tot_be + id_be + ip_pair)) ^ 0xffff);
    st32(net, nl, ip + 12, our_ip);
    st32(net, nl, ip + 16, peer_ip);
    st16(net, nl, ou, up_src);
    st16(net, nl, ou + 2, up_dst);
    st16(net, nl, ou + 4, ulen_be);
    i64 uhdr = (i64)(0x1100u + (ulen_be << 1) + ip_pair + up_src + up_dst);
    u64 c = (u64)csum_fold(csum_add(net, nl, tb + 42, rl, uhdr)) ^ 0xffff;
    st16(net, nl, ou + 6, c == 0 ? 0xffff : c);
    return tot + 14;
}

/* ---- Services ---- */
static i64 put_dec(NET, i64 off, i64 v) {
    NETLEN_OK();
    WIN(off, 8);
    i64 n = v < 10 ? 1 : v < 100 ? 2 : v < 1000 ? 3 : v < 10000 ? 4 : 5;
    u64 x = (u64)v;
    for (i64 i = off + n; i > off;) {
        --i;
        u64 q = x / 10;
        st8(net, nl, i, 48 + (x - q * 10));
        x = q;
    }
    return n;
}
static const char http_bad_s[] = "HTTP/1.0 400 Bad Request\r\nContent-Length: 0\r\n\r\n";
static const char http_ok_s[] = "HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: ";
static void put_str(NET, i64 off, const char *s, i64 n) {
    for (i64 i = 0; i < n; ++i) st8(net, nl, off + i, (u8)s[i]);
}
static i64 http_bad(NET, i64 out) {
    NETLEN_OK();
    WIN(out, 64);
    put_str(net, nl, out, http_bad_s, sizeof http_bad_s - 1);
    return sizeof http_bad_s - 1;
}
static i64 http_reply(NET, i64 p, i64 pl, i64 out) {
    NETLEN_OK();
    WIN(p, 8);
    WIN(out, 64);
    CHECK(pl >= 0 && pl <= 4096 && p + pl <= NET_LEN);
    i64 end = p + pl;
    if (pl < 14 || ld32(net, nl, p) != 0x20544547u || ld8(net, nl, p + 4) != '/') return http_bad(net, nl, out);
    i64 e = p + 4;
    while (e < end && ld8(net, nl, e) != ' ' && ld8(net, nl, e) != '\r' && ld8(net, nl, e) != '\n') ++e;
    i64 plen = e - (p + 4);
    if (plen > 1024 || e + 11 > end || ld64(net, nl, e) != 0x2e312f5054544820ull) return http_bad(net, nl, out);
    u64 minor = ld8(net, nl, e + 8);
    if ((minor != '0' && minor != '1') || ld16(net, nl, e + 9) != 0x0a0du) return http_bad(net, nl, out);
    put_str(net, nl, out, http_ok_s, sizeof http_ok_s - 1);
    i64 h = out + (i64)sizeof http_ok_s - 1;
    i64 d = h + put_dec(net, nl, h, plen + 1);
    st32(net, nl, d, 0x0a0d0a0du);
    i64 b = d + 4;
    if (copy_bytes(net, nl, b, p + 4, plen) != plen) return -1;
    st8(net, nl, b + plen, 10);
    return (b - out) + plen + 1;
}
static i64 fnv64(const u8 *net, i64 nl, i64 off, i64 n) {
    NETLEN_OK();
    CHECK(off >= 0 && off <= NET_LEN && n >= 0 && n <= 4096 && off + n <= NET_LEN);
    u64 h = 0xcbf29ce484222325ull;
    for (i64 i = off; i < off + n; ++i) h = (h ^ ld8(net, nl, i)) * 1099511628211ull;
    return (i64)h;
}
static i64 rpc_reply(NET, i64 p, i64 pl, i64 out) {
    WIN(p, 28);
    WIN(out, 28);
    NETLEN_OK();
    if (pl < 28 || ld32(net, nl, p) != 0x43505241u) return -1;
    u64 op = ldbe16(net, nl, p + 4);
    u64 a = __builtin_bswap64(ld64(net, nl, p + 12)), b = __builtin_bswap64(ld64(net, nl, p + 20));
    u64 st = 0, r = 0;
    i64 extra = 0;
    if (op == 1) r = a + b;
    else if (op == 2) r = (u64)fnv64(net, nl, p + 28, pl - 28);
    else if (op == 3) r = ld64(net, nl, C_RX);
    else if (op == 4) extra = copy_bytes(net, nl, out + 28, p + 28, pl - 28);
    else if (op == RPC_STOP) st64(net, nl, H_STOP, 1);
    else st = 1;
    st32(net, nl, out, ld32(net, nl, p));
    st16(net, nl, out + 4, bs16(op | 32768));
    st16(net, nl, out + 6, bs16(st));
    st32(net, nl, out + 8, ld32(net, nl, p + 8));
    st64(net, nl, out + 12, __builtin_bswap64(r));
    st64(net, nl, out + 20, 0);
    return 28 + extra;
}
static i64 svc_run(NET, i64 kind, i64 p, i64 pl, i64 out) {
    NETLEN_OK();
    if (kind == SVC_ECHO) {
        CNT(net, nl, C_ECHO);
        return copy_bytes(net, nl, out, p, pl);
    }
    if (kind == SVC_HTTP) {
        CNT(net, nl, C_HTTP);
        return http_reply(net, nl, p, pl, out);
    }
    if (kind == SVC_RPC) {
        CNT(net, nl, C_RPC);
        return rpc_reply(net, nl, p, pl, out);
    }
    return -1;
}

/* ---- Receive path ---- */
static i64 udp_rx(NET, i64 rb, i64 ihl, i64 tot, i64 tb) {
    WIN(rb, 34);
    WIN(tb, 42);
    NETLEN_OK();
    i64 ip = rb + 14, u = ip + ihl;
    WIN(u, 8);
    i64 ulen = (i64)ldbe16(net, nl, u + 4);
    u64 peer_ip = ld32(net, nl, ip + 12), our_ip = ld32(net, nl, H_IP);
    if (ulen < 8 || ulen > tot - ihl) {
        CNT(net, nl, C_DOTHER);
        return 0;
    }
    if (ld16(net, nl, u + 6) != 0) {
        i64 s1 = csum_add(net, nl, u, ulen, (i64)(0x1100u + bs16((u64)ulen) + our_ip + peer_ip));
        if (csum_fold(s1) != 0xffff) {
            CNT(net, nl, C_DCSUM);
            return 0;
        }
    }
    i64 pe = port_find(net, nl, (i64)ldbe16(net, nl, u + 2));
    if (pe < 0) {
        CNT(net, nl, C_DPORT);
        return 0;
    }
    if (svc_cap_ok(net, nl, (i64)ld16(net, nl, pe + 2), 1) == 0) {
        CNT(net, nl, C_DCAP);
        return 0;
    }
    i64 rl = svc_run(net, nl, (i64)ld32(net, nl, pe + 4), u + 8, ulen - 8, tb + 42);
    if (rl < 0 || rl > 1472) {
        CNT(net, nl, C_DOTHER);
        return 0;
    }
    st64(net, nl, pe + 8, ld64(net, nl, pe + 8) + 1);
    return udp_build(net, nl, rb, u, tb, rl, our_ip, peer_ip);
}
static i64 ip_rx(NET, i64 rb, i64 n, i64 tb) {
    NETLEN_OK();
    WIN(rb, 34);
    WIN(tb, 42);
    i64 ip = rb + 14;
    u64 vihl = ld8(net, nl, ip);
    i64 ihl = (i64)((vihl & 15) << 2), tot = (i64)ldbe16(net, nl, ip + 2);
    if (n < 42 || (vihl >> 4) != 4 || ihl < 20 || tot < ihl + 8 || tot + 14 > n) {
        CNT(net, nl, C_DOTHER);
        return 0;
    }
    /* DF is the only flag allowed; the reserved bit, MF and nonzero fragment offsets are rejected. */
    if ((ldbe16(net, nl, ip + 6) & 0xbfffu) != 0 || ld32(net, nl, ip + 16) != ld32(net, nl, H_IP)) {
        CNT(net, nl, C_DOTHER);
        return 0;
    }
    i64 isum;
    if (ihl == 20) {
        u64 w0 = ld64(net, nl, ip), w1 = ld64(net, nl, ip + 8);
        isum = (i64)((w0 & 0xffffffffu) + (w0 >> 32) + (w1 & 0xffffffffu) + (w1 >> 32) + ld32(net, nl, ip + 16));
    } else {
        isum = csum_add(net, nl, ip, ihl, 0);
    }
    if (csum_fold(isum) != 0xffff) {
        CNT(net, nl, C_DCSUM);
        return 0;
    }
    if (ld8(net, nl, ip + 9) != 17) {
        CNT(net, nl, C_DOTHER);
        return 0;
    }
    return udp_rx(net, nl, rb, ihl, tot, tb);
}
static i64 net_frame(NET, i64 rb, i64 n, i64 tb) {
    NETLEN_OK();
    WIN(rb, 42);
    WIN(tb, 42);
    CNT(net, nl, C_RX);
    if (n < 14 || n > NET_FRAME_MAX) {
        CNT(net, nl, C_DETH);
        return 0;
    }
    u64 d0 = ld32(net, nl, rb), d1 = ld16(net, nl, rb + 4);
    int bc = d0 == 0xffffffffu && d1 == 0xffff;
    u64 et = ld16(net, nl, rb + 12);
    if (!bc && (d0 != ld32(net, nl, H_MAC) || d1 != ld16(net, nl, H_MAC + 4))) {
        CNT(net, nl, C_DETH);
        return 0;
    }
    if (et == 0x0608) return arp_reply(net, nl, rb, n, tb);
    if (et == 0x0008 && !bc) return ip_rx(net, nl, rb, n, tb);
    CNT(net, nl, C_DOTHER);
    return 0;
}

/* ---- Split rings ---- */
static i64 net_kick(u8 *m, i64 mn, const u8 *net, i64 nl, i64 q, i64 used) {
    if ((mld32(net, nl, used) & 1) != 0) return 0;
    mst32(m, mn, VM_QUEUE_NOTIFY, (u64)q);
    return 1;
}
static i64 net_one(NET, i64 id, i64 ln, u64 txav) {
    NETLEN_OK();
    CHECK((u64)id < NET_Q);
    i64 slot = (i64)(txav & (NET_Q - 1)), tb = NET_TXB + (slot << 11);
    i64 rl = net_frame(net, nl, NET_RXB + (id << 11) + 12, ln - 12, tb + 12);
    /* Like the Alien-S net_poll, only a reply of 1..NET_FRAME_MAX bytes is queued. */
    if (rl <= 0 || rl > NET_FRAME_MAX) return 0;
    st64(net, nl, tb, 0);
    st32(net, nl, tb + 8, 0);
    st32(net, nl, NET_TXD + (slot << 4) + 8, (u64)(rl + 12));
    st16(net, nl, NET_TXA + 4 + (slot << 1), (u64)slot);
    CNT(net, nl, C_TX);
    return 1;
}
i64 net_poll(u8 *m, i64 mn, NET, i64 budget) {
    NETLEN_OK();
    if (budget <= 0) return 0;
    u64 last = ld64(net, nl, H_RXLAST);
    i64 n = (i64)(((mld32(net, nl, NET_RXU) >> 16) - last) & 0xffff);
    if (n == 0) return 0;
    u64 tused = mld32(net, nl, NET_TXU) >> 16;
    fence_acq();
    if (n > NET_Q) return -2;
    if (n > budget) n = budget;
    i64 sent = 0;
    u64 rxav = ld64(net, nl, H_RXAV), txav = ld64(net, nl, H_TXAV);
    for (i64 k = 0; k < n; ++k) {
        i64 e = NET_RXU + 4 + (i64)(((last + (u64)k) & (NET_Q - 1)) << 3);
        u64 id = ld32(net, nl, e), ln = ld32(net, nl, e + 4);
        if (id >= NET_Q || ln < 12 || ln > NET_RX_MAX) return -3;
        if (((txav - tused) & 0xffff) >= NET_Q) {
            tused = mld32(net, nl, NET_TXU) >> 16;
            fence_acq();
        }
        if (((txav - tused) & 0xffff) >= NET_Q) {
            CNT(net, nl, C_TXFULL);
        } else {
            i64 q = net_one(net, nl, (i64)id, (i64)ln, txav);
            if (q < 0) return q;
            txav += (u64)q;
            sent += q;
        }
        st16(net, nl, NET_RXA + 4 + (i64)((rxav & (NET_Q - 1)) << 1), id);
        ++rxav;
    }
    st64(net, nl, H_RXLAST, (last + (u64)n) & 0xffff);
    st64(net, nl, H_RXAV, rxav);
    st64(net, nl, H_TXAV, txav);
    fence_rel();
    mst32(net, nl, NET_RXA, 1 | ((rxav & 0xffff) << 16));
    if (sent > 0) mst32(net, nl, NET_TXA, 1 | ((txav & 0xffff) << 16));
    fence_rw();
    if (sent > 0) {
        if (net_kick(m, mn, net, nl, 1, NET_TXU) == 1) CNT(net, nl, C_KICK);
        else CNT(net, nl, C_NOKICK);
    }
    if (net_kick(m, mn, net, nl, 0, NET_RXU) == 1) CNT(net, nl, C_KICK);
    return n;
}

/* ---- Scheduler core ---- */
static i64 ctx_save(u8 *st, i64 sn, const u8 *f, i64 fn, i64 off) {
    if (sn < ST_LEN || fn < CTX_BYTES || off < 0 || off > ST_LEN - CTX_BYTES) return -1;
    for (i64 i = 0; i < CTX_BYTES; i += 8) st64(st, sn, off + i, ld64(f, fn, i));
    return 0;
}
static i64 ctx_load(const u8 *st, i64 sn, u8 *f, i64 fn, i64 off) {
    if (sn < ST_LEN || fn < CTX_BYTES || off < 0 || off > ST_LEN - CTX_BYTES) return -1;
    for (i64 i = 0; i < CTX_BYTES; i += 8) st64(f, fn, i, ld64(st, sn, off + i));
    return 0;
}
static i64 sched_pick(const u8 *st, i64 sn, i64 cpu) {
    if (sn < ST_LEN || (u64)cpu > 3) return -1;
    i64 pc = ST_CPU(cpu);
    u64 last = ld64(st, sn, pc + P_LAST);
    for (u64 k = 1; k <= ST_ND; ++k) {
        i64 d = (i64)(((last + k) & (ST_ND - 1)) << 8);
        if (ld32(st, sn, d) == DS_RUNNABLE && (ld32(st, sn, d + D_AFF) & (1ull << cpu)) != 0)
            return (i64)((last + k) & (ST_ND - 1));
    }
    return -1;
}
static i64 sched_enter(u8 *st, i64 sn, u8 *f, i64 fn, i64 cpu, i64 prev) {
    if (sn < ST_LEN || (u64)cpu > 3) return -2;
    i64 pc = ST_CPU(cpu);
    i64 next = ld64(st, sn, ST_STOP) == 0 ? sched_pick(st, sn, cpu) : -1;
    if (next < 0) {
        st64(st, sn, pc + P_CUR, (u64)-1);
        if (prev >= 0) CNT(st, sn, pc + P_SWITCH);
        return ctx_load(st, sn, f, fn, pc + P_CTX) == 0 ? -1 : -2;
    }
    i64 d = next << 8;
    st32(st, sn, d, DS_RUNNING);
    if (next != prev) {
        CNT(st, sn, pc + P_SWITCH);
        if (prev >= 0) CNT(st, sn, ((prev & (ST_ND - 1)) << 8) + D_PREEMPT);
        /* Signed, like the Alien-S (> runs 0): a run count with bit 63 set is not a prior run. */
        if ((i64)ld64(st, sn, d + D_RUNS) > 0 && (i64)ld32(st, sn, d + D_CPU) != cpu) CNT(st, sn, d + D_MIGR);
        CNT(st, sn, d + D_RUNS);
    }
    st32(st, sn, d + D_CPU, (u64)cpu);
    st64(st, sn, pc + P_CUR, (u64)next);
    st64(st, sn, pc + P_LAST, (u64)next);
    return ctx_load(st, sn, f, fn, d + D_CTX) == 0 ? next : -2;
}
i64 sched_tick(u8 *st, i64 sn, u8 *f, i64 fn, i64 cpu) {
    if (sn < ST_LEN || (u64)cpu > 3) return -2;
    i64 pc = ST_CPU(cpu), cur = (i64)ld64(st, sn, pc + P_CUR);
    CNT(st, sn, pc + P_TICKS);
    if (cur >= 0) {
        i64 d = (cur & (ST_ND - 1)) << 8;
        if (ctx_save(st, sn, f, fn, d + D_CTX) != 0) return -2;
        if (ld32(st, sn, d) == DS_RUNNING) st32(st, sn, d, DS_RUNNABLE);
    } else {
        if (ctx_save(st, sn, f, fn, pc + P_CTX) != 0) return -2;
        CNT(st, sn, pc + P_IDLE);
    }
    return sched_enter(st, sn, f, fn, cpu, cur);
}
i64 sched_fault(u8 *st, i64 sn, u8 *f, i64 fn, i64 cpu, i64 vec) {
    if (sn < ST_LEN || (u64)cpu > 3 || fn < CTX_BYTES) return -2;
    i64 pc = ST_CPU(cpu), cur = (i64)ld64(st, sn, pc + P_CUR);
    if (cur < 0) return -3;
    i64 d = (cur & (ST_ND - 1)) << 8;
    st32(st, sn, d + D_FVEC, (u64)vec & 255);
    st32(st, sn, d + D_FCPU, (u64)cpu);
    st64(st, sn, d + D_FCR2, ld64(st, sn, pc + P_CR2));
    st64(st, sn, d + D_FRIP, ld64(f, fn, 136));
    st64(st, sn, d + D_FERR, ld64(f, fn, 128));
    fence_rel();
    st32(st, sn, d, DS_FAULTED);
    return sched_enter(st, sn, f, fn, cpu, -1);
}

/* ---- xAPIC and TLB shootdown ---- */
i64 lapic_eoi(u8 *l, i64 ln) {
    mst32(l, ln, 0xb0, 0);
    return 0;
}
i64 lapic_timer(u8 *l, i64 ln, i64 lvt, i64 count) {
    mst32(l, ln, 0x3e0, 11);
    mst32(l, ln, 0x320, (u64)lvt);
    mst32(l, ln, 0x380, (u64)count);
    return 0;
}
i64 ipi_send(u8 *l, i64 ln, i64 apic, i64 icr) {
    for (i64 k = 0; (mld32(l, ln, 0x300) & 4096) != 0;)
        if (++k > 10000000) return -1;
    mst32(l, ln, 0x310, ((u64)apic & 255) << 24);
    mst32(l, ln, 0x300, (u64)icr & 0xffffffffu);
    return 0;
}
i64 tlb_unmap(u8 *pt, i64 pn, i64 va) {
    if (pn < 4096) return -1;
    i64 off = (((u64)va >> 12) & 511) << 3;
    if ((ld64(pt, pn, off) & 1) == 0) return -1;
    st64(pt, pn, off, 0);
    return 0;
}
i64 tlb_map(u8 *pt, i64 pn, i64 va, i64 pte) {
    if (pn < 4096) return -1;
    i64 off = (((u64)va >> 12) & 511) << 3;
    if (ld64(pt, pn, off) != 0) return -1;
    st64(pt, pn, off, (u64)pte);
    return 0;
}
i64 tlb_shoot(u8 *mb, i64 mn, u8 *l, i64 ln, i64 mask, i64 va) {
    if (mn < MBOX_LEN) return -1;
    u64 seq = ld64(mb, mn, MB_SEQ) + 1;
    st64(mb, mn, MB_VA, (u64)va);
    fence_rel();
    mst64(mb, mn, MB_SEQ, seq);
    fence_rw();
    if ((u64)mask == ld64(mb, mn, MB_OTHERS) && ((u64)mask & ((u64)mask - 1)) != 0)
        return ipi_send(l, ln, 0, 0x4040 | 0xc0000) != 0 ? -2 : (i64)seq;
    for (i64 c = 0; c < 4; ++c)
        if ((mask & (1ll << c)) != 0 && ipi_send(l, ln, (i64)ld8(mb, mn, MB_APIC + c), 0x4040) != 0) return -2;
    return (i64)seq;
}
i64 tlb_wait(const u8 *mb, i64 mn, i64 mask, i64 seq, i64 limit) {
    if (mn < MBOX_LEN) return -1;
    i64 k = 0;
    for (i64 c = 0; c < 4; ++c)
        if ((mask & (1ll << c)) != 0)
            while ((i64)mld64(mb, mn, MB_ACK(c)) != seq)
                if (++k >= limit) return -1;
    fence_acq();
    return k;
}
i64 tlb_ack(u8 *mb, i64 mn, u8 *l, i64 ln, i64 cpu, i64 seq) {
    if (mn < MBOX_LEN || (u64)cpu > 3) return -1;
    fence_rw();
    mst64(mb, mn, MB_ACK(cpu), (u64)seq);
    mst32(l, ln, 0xb0, 0);
    return seq;
}
