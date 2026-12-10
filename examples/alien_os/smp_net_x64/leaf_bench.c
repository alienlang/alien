/* Direct-call cost of the guest's hot leaves, without VM exits or host wakeups: the Typed Alien-S blob
 * (smp-net-leaves.elf, mapped executable on the host and called through its symbol offsets) against the
 * C -O3 twin (the same net_c.o the guest links). net_poll runs over a host-memory net region whose split
 * rings a simulated in-order device drives (frame in, used index, reply out); sched_tick runs over a
 * scheduler table with seven runnable domains. Both implementations must produce byte-identical replies.
 *
 * Usage: leaf_bench LEAVES_ELF LEAVES_S ITERS CPU [ROUND]
 * Passing a zero-based round rotates workload order and alternates the measured implementation order.
 * Output: LEAF impl=aos|c name=... cyc_med=... cyc_min=... cyc_tmean_x100=... lines, then LEAF-CHECK replies=identical
 * (every reply frame, the final net header and counters, and the scheduler results and state agree). */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <sched.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#include "smp_net.h"
#include "wire_frames.h"

typedef int64_t i64;
typedef i64 (*poll_fn)(void *, i64, void *, i64, i64);
typedef i64 (*tick_fn)(void *, i64, void *, i64, i64);
typedef i64 (*objinit_fn)(void *, i64, i64, i64, i64);
typedef i64 (*mint_fn)(void *, i64, const void *, i64, i64, i64);

extern i64 net_poll(void *, i64, void *, i64, i64);
extern i64 sched_tick(void *, i64, void *, i64, i64);
extern i64 obj_init(void *, i64, i64, i64, i64);
extern i64 cap_mint(void *, i64, const void *, i64, i64, i64);

typedef struct {
    const char *name;
    poll_fn poll;
    tick_fn tick;
    objinit_fn oinit;
    mint_fn mint;
} Impl;

static uint64_t rdtsc(void) {
    uint32_t lo, hi;
    __asm__ volatile("lfence; rdtsc; lfence" : "=a"(lo), "=d"(hi) : : "memory");
    return (uint64_t)hi << 32 | lo;
}
static void die(const char *m) {
    fprintf(stderr, "leaf_bench: %s\n", m);
    exit(1);
}

/* Maps the Alien-S blob and resolves exported leaves from the ".set NAME, smp_net_leaves+OFF" wrapper lines. */
static void *aos_sym(const uint8_t *code, const char *wrapper, const char *name) {
    char pat[96];
    snprintf(pat, sizeof pat, ".set %s, smp_net_leaves+", name);
    const char *p = strstr(wrapper, pat);
    if (!p) die("leaf missing from the wrapper");
    return (void *)(code + strtoull(p + strlen(pat), NULL, 10));
}
static char *slurp(const char *path, size_t *n) {
    FILE *f = fopen(path, "rb");
    if (!f) die("cannot open input");
    fseek(f, 0, SEEK_END);
    *n = (size_t)ftell(f);
    fseek(f, 0, SEEK_SET);
    char *b = calloc(1, *n + 1);
    if (!b || fread(b, 1, *n, f) != *n) die("cannot read input");
    fclose(f);
    return b;
}
static void load_aos(Impl *im, const char *elf, const char *wrap_path) {
    size_t wn;
    char *wrap = slurp(wrap_path, &wn);
    const char *inc = strstr(wrap, ".incbin \"");
    const char *comma = inc ? strstr(inc, "\",") : NULL;
    if (!comma) die("wrapper lacks the .incbin line");
    unsigned long off = strtoul(comma + 2, NULL, 10);
    int fd = open(elf, O_RDONLY | O_CLOEXEC);
    struct stat st;
    if (fd < 0 || fstat(fd, &st) || (unsigned long)st.st_size <= off) die("bad leaves ELF");
    uint8_t *m = mmap(NULL, (size_t)st.st_size, PROT_READ | PROT_EXEC, MAP_PRIVATE, fd, 0);
    close(fd);
    if (m == MAP_FAILED) die("mmap leaves");
    const uint8_t *code = m + off;
    im->name = "aos";
    im->poll = (poll_fn)aos_sym(code, wrap, "net_poll");
    im->tick = (tick_fn)aos_sym(code, wrap, "sched_tick");
    im->oinit = (objinit_fn)aos_sym(code, wrap, "obj_init");
    im->mint = (mint_fn)aos_sym(code, wrap, "cap_mint");
}

/* ---- Simulated in-order virtio-net device over a host-memory net region ---- */
typedef struct {
    uint8_t *net, *mmio;
    uint16_t rx_used, tx_seen;
} Dev;

static void p64(uint8_t *m, uint64_t o, uint64_t v) { memcpy(m + o, &v, 8); }
static void p32(uint8_t *m, uint64_t o, uint32_t v) { memcpy(m + o, &v, 4); }
static void p16(uint8_t *m, uint64_t o, uint16_t v) { memcpy(m + o, &v, 2); }
static uint16_t g16(const uint8_t *m, uint64_t o) {
    uint16_t v;
    memcpy(&v, m + o, 2);
    return v;
}
static uint32_t g32(const uint8_t *m, uint64_t o) {
    uint32_t v;
    memcpy(&v, m + o, 4);
    return v;
}

/* The driver state vnet_init leaves behind (vnet_rings), the three service ports and their capabilities. */
static void dev_init(Dev *d, const Impl *im) {
    static const uint8_t ip[4] = {GUEST_IP_BYTES}, mac[6] = {GUEST_MAC_BYTES};
    static const uint16_t ports[3] = {7, 80, 9000};
    d->net = aligned_alloc(4096, NET_LEN);
    d->mmio = aligned_alloc(4096, 4096);
    if (!d->net || !d->mmio) die("alloc");
    memset(d->net, 0, NET_LEN);
    memset(d->mmio, 0, 4096);
    uint64_t base = (uint64_t)(uintptr_t)d->net;
    p64(d->net, H_BASE, base);
    memcpy(d->net + H_IP, ip, 4);
    memcpy(d->net + H_MAC, mac, 6);
    for (int i = 0; i < NET_Q; ++i) {
        p64(d->net, NET_RXD + 16 * i, base + NET_RXB + (uint64_t)i * NET_BUF);
        p32(d->net, NET_RXD + 16 * i + 8, NET_BUF);
        p16(d->net, NET_RXD + 16 * i + 12, 2);
        p64(d->net, NET_TXD + 16 * i, base + NET_TXB + (uint64_t)i * NET_BUF);
        p16(d->net, NET_RXA + 4 + 2 * i, (uint16_t)i);
    }
    p64(d->net, H_RXAV, NET_Q);
    p32(d->net, NET_RXA, 1 | (NET_Q << 16));
    p32(d->net, NET_TXA, 1);
    p16(d->net, NET_RXU, 1); /* VIRTQ_USED_F_NO_NOTIFY on both used rings: no doorbell writes */
    p16(d->net, NET_TXU, 1);
    for (int i = 0; i < 3; ++i) {
        p16(d->net, NET_PT + 16 * i, ports[i]);
        p16(d->net, NET_PT + 16 * i + 2, (uint16_t)i);
        p32(d->net, NET_PT + 16 * i + 4, (uint32_t)(i + 1));
        if (im->oinit(d->net + NET_OBJS, 128, i, i + 1, 3) || im->mint(d->net + NET_CAPS, 256, d->net + NET_OBJS, 128, i | ((i64)i << 32), 3))
            die("service capability");
    }
    d->rx_used = d->tx_seen = 0;
}
/* Posts one frame into the next RX buffer (the driver reposts buffers in order). */
static void dev_rx(Dev *d, const uint8_t *f, size_t n) {
    uint16_t id = d->rx_used % NET_Q;
    uint8_t *b = d->net + NET_RXB + (uint64_t)id * NET_BUF;
    memset(b, 0, VIRTIO_NET_HDR_SIZE);
    b[10] = 1;
    memcpy(b + VIRTIO_NET_HDR_SIZE, f, n);
    p32(d->net, NET_RXU + 4 + 8u * (d->rx_used % NET_Q), id);
    p32(d->net, NET_RXU + 8 + 8u * (d->rx_used % NET_Q), (uint32_t)(VIRTIO_NET_HDR_SIZE + n));
    ++d->rx_used;
    __atomic_store_n((uint16_t *)(d->net + NET_RXU + 2), d->rx_used, __ATOMIC_RELEASE);
}
/* Completes every queued reply, folding each reply frame into the FNV-1a hash `*h`; returns the reply count.
 * A slot or descriptor length outside the ring layout is a leaf bug and stops the benchmark. */
static int dev_tx(Dev *d, uint64_t *h) {
    uint16_t avail = g16(d->net, NET_TXA + 2);
    int n = 0;
    while (d->tx_seen != avail) {
        uint16_t slot = g16(d->net, NET_TXA + 4 + 2u * (d->tx_seen % NET_Q));
        if (slot >= NET_Q) die("reply slot outside the ring");
        uint32_t dlen = g32(d->net, NET_TXD + 16u * slot + 8);
        if (dlen < VIRTIO_NET_HDR_SIZE || dlen > NET_BUF) die("reply descriptor length outside its buffer");
        const uint8_t *rep = d->net + NET_TXB + (uint64_t)slot * NET_BUF;
        for (uint32_t k = 0; k < dlen; ++k) *h = (*h ^ rep[k]) * 1099511628211ull;
        p32(d->net, NET_TXU + 4 + 8u * (d->tx_seen % NET_Q), slot);
        ++d->tx_seen;
        ++n;
        __atomic_store_n((uint16_t *)(d->net + NET_TXU + 2), d->tx_seen, __ATOMIC_RELEASE);
    }
    return n;
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return x < y ? -1 : x > y;
}
/* Mean of the sorted samples between the 10th and 90th percentiles, in hundredths of a cycle: the guest TSC
 * advances in coarse steps, so the trimmed mean resolves differences the median cannot. */
static uint64_t trimmed_mean_x100(const uint64_t *s, int n) {
    uint64_t sum = 0;
    int lo = n / 10, hi = n - n / 10;
    for (int i = lo; i < hi; ++i) sum += s[i];
    return sum * 100 / (uint64_t)(hi - lo);
}
static uint64_t g_reply_hash[2][8], g_tick_hash[2];
static int g_quiet;

/* Times `iters` frames one at a time (one net_poll per frame) and records the hash of the replies. */
static void bench_frames(const Impl *im, int which, int slot, const char *name, const uint8_t *f, size_t n, int iters,
                         int batch) {
    Dev d;
    dev_init(&d, im);
    uint64_t *s = calloc((size_t)iters, sizeof *s), h = 0xcbf29ce484222325ull;
    if (!s) die("alloc");
    for (int i = 0; i < iters; ++i) {
        for (int b = 0; b < batch; ++b) dev_rx(&d, f, n);
        uint64_t t0 = rdtsc();
        i64 r = im->poll(d.mmio, 512, d.net, NET_LEN, 32);
        s[i] = rdtsc() - t0;
        if (r != batch || dev_tx(&d, &h) != batch) die("net_poll did not answer every frame");
    }
    uint64_t base;
    memcpy(&base, d.net + H_BASE, sizeof base);
    if (base != (uintptr_t)d.net) die("net_poll changed the buffer base");
    /* Hash the header and counters, normalizing the independently allocated buffer addresses. */
    p64(d.net, H_BASE, 0);
    for (uint64_t k = 0; k < 256; ++k) h = (h ^ d.net[k]) * 1099511628211ull;
    qsort(s, (size_t)iters, sizeof *s, cmp_u64);
    if (!g_quiet)
        printf("LEAF impl=%s name=%s frames=%d cyc_med=%llu cyc_min=%llu cyc_tmean_x100=%llu\n", im->name, name, batch,
               (unsigned long long)(s[iters / 2] / (uint64_t)batch), (unsigned long long)(s[0] / (uint64_t)batch),
               (unsigned long long)(trimmed_mean_x100(s, iters) / (uint64_t)batch));
    g_reply_hash[which][slot] = h;
    free(s);
    free(d.net);
    free(d.mmio);
}
/* sched_tick over seven runnable domains on CPU 0 (round robin, context save and load each call); the return
 * values, the final frame and the final table are hashed so both implementations must agree. */
static void bench_tick(const Impl *im, int which, int iters) {
    uint8_t *st = aligned_alloc(64, ST_LEN), frame[CTX_BYTES];
    uint64_t *s = calloc((size_t)iters, sizeof *s);
    if (!st || !s) die("alloc");
    memset(st, 0, ST_LEN);
    memset(frame, 0x5a, sizeof frame);
    for (int c = 0; c < MAX_CPUS; ++c) p64(st, ST_CPU(c) + P_CUR, (uint64_t)-1), p64(st, ST_CPU(c) + P_LAST, (uint64_t)-1);
    for (int dd = 0; dd < 7; ++dd) p32(st, ST_DOM(dd) + D_STATE, DS_RUNNABLE), p32(st, ST_DOM(dd) + D_AFF, 1);
    uint64_t h = 0xcbf29ce484222325ull;
    for (int i = 0; i < iters; ++i) {
        frame[0] = (uint8_t)i; /* the interrupted context differs every tick */
        uint64_t t0 = rdtsc();
        i64 r = im->tick(st, ST_LEN, frame, CTX_BYTES, 0);
        s[i] = rdtsc() - t0;
        if (r < 0) die("sched_tick");
        h = (h ^ (uint64_t)r) * 1099511628211ull;
    }
    for (int k = 0; k < CTX_BYTES; ++k) h = (h ^ frame[k]) * 1099511628211ull;
    for (int k = 0; k < ST_LEN; ++k) h = (h ^ st[k]) * 1099511628211ull;
    g_tick_hash[which] = h;
    qsort(s, (size_t)iters, sizeof *s, cmp_u64);
    if (!g_quiet)
        printf("LEAF impl=%s name=sched_tick frames=1 cyc_med=%llu cyc_min=%llu cyc_tmean_x100=%llu\n", im->name,
               (unsigned long long)s[iters / 2], (unsigned long long)s[0], (unsigned long long)trimmed_mean_x100(s, iters));
    free(st);
    free(s);
}

/* Reject invalid ranges before converting to int or indexing the CPU mask. */
static int parse_arg(const char *s, int min, int max) {
    char *end;
    errno = 0;
    long v = strtol(s, &end, 10);
    if (end == s || *end || errno || v < min || v > max) die("invalid ITERS, CPU or ROUND");
    return (int)v;
}

int main(int argc, char **argv) {
    if (argc != 5 && argc != 6) {
        fprintf(stderr, "usage: leaf_bench LEAVES_ELF LEAVES_S ITERS CPU [ROUND]\n");
        return 2;
    }
    int iters = parse_arg(argv[3], 100, INT32_MAX);
    int cpu = parse_arg(argv[4], 0, CPU_SETSIZE - 1);
    int round = argc == 6 ? parse_arg(argv[5], 0, INT32_MAX) : 0;
    cpu_set_t cs;
    CPU_ZERO(&cs);
    CPU_SET(cpu, &cs);
    if (sched_setaffinity(0, sizeof cs, &cs)) die("cannot pin CPU");
    Impl impl[2] = {{0}, {"c", net_poll, sched_tick, obj_init, cap_mint}};
    load_aos(&impl[0], argv[1], argv[2]);
    uint8_t pl[1472], rpc[64];
    for (size_t i = 0; i < sizeof pl; ++i) pl[i] = (uint8_t)(i * 13 + 1);
    static const char get[] = "GET /bench HTTP/1.0\r\n\r\n";
    size_t rn = w_rpc(rpc, 1, 7, 40, 2, NULL, 0);
    struct { const char *name; uint8_t frame[1600]; size_t len; int batch; } work[] = {
        {.name = "udp_echo_64", .batch = 1}, {.name = "rpc_add", .batch = 1},
        {.name = "http_get", .batch = 1}, {.name = "udp_echo_1472", .batch = 1},
        {.name = "arp", .batch = 1}, {.name = "udp_echo_64_x32", .batch = 32}, {.name = "sched_tick"},
    };
    work[0].len = w_udp_frame(work[0].frame, 40000, 7, pl, 64, 0);
    work[1].len = w_udp_frame(work[1].frame, 40000, 9000, rpc, rn, 0);
    work[2].len = w_udp_frame(work[2].frame, 40000, 80, get, sizeof get - 1, 0);
    work[3].len = w_udp_frame(work[3].frame, 40000, 7, pl, 1472, 0);
    work[4].len = w_arp_frame(work[4].frame, w_guest_ip);
    work[5].len = w_udp_frame(work[5].frame, 40000, 7, pl, 64, 0);
    const int count = sizeof work / sizeof work[0];
    for (int warm = 1; warm >= 0; --warm)
        for (int k = 0; k < 2; ++k) {
            g_quiet = warm;
            int w = k ^ warm ^ (round & 1);
            for (int j = 0; j < count; ++j) {
                int b = (round % count + j) % count;
                if (!work[b].batch) bench_tick(&impl[w], w, iters);
                else bench_frames(&impl[w], w, b, work[b].name, work[b].frame, work[b].len,
                                  work[b].batch == 1 ? iters : iters / 4, work[b].batch);
            }
        }
    int same = !memcmp(g_reply_hash[0], g_reply_hash[1], sizeof g_reply_hash[0]) && g_tick_hash[0] == g_tick_hash[1];
    printf("LEAF-CHECK replies=%s\n", same ? "identical" : "DIFFERENT");
    return same ? 0 : 1;
}
