/* Standalone KVM warm-reset benchmark and zero-leak isolation witness for AlienOS x86-64.
 *
 * Reuses the AlienOS ELF64 kernel (`alienos-x64.elf`), the boot VMM's loader, CPU checkpoint,
 * VirtIO-MMIO and packed COM1 protocols, and the static Linux timing probe (`boot_probe`).
 *
 * Compares six isolation/launch arms on pinned CPUs (default 32,33; configurable via --cpus):
 *   1. Cold KVM VM boot (open /dev/kvm -> PVH 32-bit boot -> banner & first `ps`)
 *   2. Full-8MiB memset warm KVM reset (baseline wipe + ELF reload -> banner & first `ps`)
 *   3. Hybrid RW-copy + dirty-page PVH warm KVM reset (selective restore to PVH entry)
 *   4. Hybrid RW-copy + dirty-page pre-banner snapshot restore (live banner & `ps`)
 *   5. Hybrid RW-copy + dirty-page shell-ready snapshot restore (reset -> first `ps`)
 *   6. Linux baselines: posix_spawn, fork+exec, and unshare --user --mount --pid
 *
 * Isolation witness (verified across 37 rounds across all 3 hybrid modes, outside timed intervals):
 *   - Every witness round runs a dirty tenant workload (`spawn secret`, `send 0 0 SECRET_CANARY_LEAK_TEST`,
 *     `blk-write 0 leak`, `warm-dirty-probe`, plus a host RAM canary), asserts BEFORE restore that
 *     the secret, dirty RAM and host/guest canaries are present, performs the hybrid dirty-page restore,
 *     and asserts AFTER restore:
 *       1. Byte-for-byte `memcmp(ram, clean_snapshot, 8 MiB) == 0` and exact 8 MiB SHA-256 digest match.
 *       2. Zero occurrences of `SECRET_CANARY` anywhere in 8 MiB guest RAM.
 *       3. Exact restored vCPU state and non-TSC MSRs, with a bounded rewind of the moving TSC.
 *       4. Read-only `disk.img` SHA-256 and byte-for-byte contents unchanged after `blk-write 0 leak`.
 *       5. Clean post-restore live guest `ps active=0` and `mem used=0 free=8`.
 */
#define _GNU_SOURCE
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/kvm.h>
#include <poll.h>
#include <sched.h>
#include <signal.h>
#include <spawn.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include "boot_bench_protocol.h"
#include "kvm_boot_virtio.h"

#define GUEST_RAM_SIZE (UINT64_C(8) * UINT64_C(1024) * UINT64_C(1024))
#define GUEST_PAGE_SIZE UINT64_C(4096)
#define GUEST_NUM_PAGES (GUEST_RAM_SIZE / GUEST_PAGE_SIZE) /* 2048 pages */
#define DIRTY_BITMAP_WORDS (GUEST_NUM_PAGES / 64u)         /* 32 x u64 = 256 B */

#define PVH_START_MAGIC UINT32_C(0x336ec578)
#define PVH_INFO_ADDR UINT64_C(0x6000)
#define PVH_MEMMAP_ADDR UINT64_C(0x6040)
#define PVH_CMDLINE_ADDR UINT64_C(0x6080)
#define PVH_LOW_END UINT64_C(0x7000)
#define WARM_RAM_CANARY_ADDR (PVH_LOW_END - sizeof(uint64_t))
_Static_assert(PVH_CMDLINE_ADDR + sizeof(ALIENOS_KVM_BENCH_CMDLINE) <= WARM_RAM_CANARY_ADDR,
               "packed COM1 command line must not overlap the host canary");

#define COM1_BASE 0x3f8u
#define COM1_END 0x3ffu
#define ACPI_PORT 0x604u
#define ACPI_SHUTDOWN_VAL UINT16_C(0x2000)
#define EXIT_NO_KVM 77

#define BENCH_RUNS 31u
#define BENCH_WARMUP 1u
#define BENCH_READY_STR "ready\n"
#define BENCH_READY_LEN 6u

#define BANNER_STR "AlienOS x86-64 blk=ok\nos> "
#define BANNER_LEN 26u
#define PS_CMD_STR "ps\n"
#define PS_CMD_LEN 3u
#define PS_REPLY_STR "ps active=0\nos> "
#define PS_REPLY_LEN 16u
#define WITNESS_SPAWN_CMD "spawn secret\n"
#define WITNESS_SPAWN_REPLY "spawn slot=0 frame=0 name=secret\nos> "
#define WITNESS_SEND_CMD "send 0 0 SECRET_CANARY_LEAK_TEST\n"
#define WITNESS_SEND_REPLY "ipc 0 -> 0: SECRET_CANARY_LEAK_TEST\nos> "
#define WITNESS_WRITE_CMD "blk-write 0 leak\n"
#define WITNESS_WRITE_REPLY "error: block I/O failed\nos> "
#define WITNESS_DIRTY_CMD "warm-dirty-probe\n"
#define WITNESS_DIRTY_REPLY "warm-dirty-probe ok\nos> "
#define WITNESS_MEM_CMD "mem\n"
#define WITNESS_MEM_REPLY "mem used=0 free=8\nos> "
#define HALT_CMD_STR "halt\n"
#define HALT_CMD_LEN 5u
#define SECRET_NEEDLE "SECRET_CANARY"
#define SECRET_NEEDLE_LEN 13u

struct hvm_start_info {
    uint32_t magic, version, flags, nr_modules;
    uint64_t modlist_paddr, cmdline_paddr, rsdp_paddr, memmap_paddr;
    uint32_t memmap_entries, reserved;
};
struct hvm_memmap_table_entry {
    uint64_t addr, size;
    uint32_t type, reserved;
};

static uint64_t monotonic_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC_RAW, &ts) != 0) abort();
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

/* ---- Minimal self-contained FIPS 180-4 SHA-256 for RAM, vCPU, and disk witness ---- */
typedef struct {
    uint32_t h[8];
    uint64_t total_bits;
    uint8_t buf[64];
    size_t used;
} Sha256Ctx;

static uint32_t sha_rotr(uint32_t x, unsigned n) { return (x >> n) | (x << (32u - n)); }

static void sha256_block(Sha256Ctx *ctx, const uint8_t b[64]) {
    static const uint32_t k[64] = {
        0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
        0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
        0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
        0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
        0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
        0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
        0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
        0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u};
    uint32_t w[64];
    for (int i = 0; i < 16; ++i) {
        w[i] = ((uint32_t)b[i * 4] << 24) | ((uint32_t)b[i * 4 + 1] << 16) |
               ((uint32_t)b[i * 4 + 2] << 8) | (uint32_t)b[i * 4 + 3];
    }
    for (int i = 16; i < 64; ++i) {
        uint32_t s0 = sha_rotr(w[i - 15], 7) ^ sha_rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        uint32_t s1 = sha_rotr(w[i - 2], 17) ^ sha_rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    uint32_t a = ctx->h[0], bb = ctx->h[1], c = ctx->h[2], d = ctx->h[3];
    uint32_t e = ctx->h[4], f = ctx->h[5], g = ctx->h[6], h = ctx->h[7];
    for (int i = 0; i < 64; ++i) {
        uint32_t S1 = sha_rotr(e, 6) ^ sha_rotr(e, 11) ^ sha_rotr(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = h + S1 + ch + k[i] + w[i];
        uint32_t S0 = sha_rotr(a, 2) ^ sha_rotr(a, 13) ^ sha_rotr(a, 22);
        uint32_t maj = (a & bb) ^ (a & c) ^ (bb & c);
        uint32_t t2 = S0 + maj;
        h = g; g = f; f = e; e = d + t1;
        d = c; c = bb; bb = a; a = t1 + t2;
    }
    ctx->h[0] += a; ctx->h[1] += bb; ctx->h[2] += c; ctx->h[3] += d;
    ctx->h[4] += e; ctx->h[5] += f; ctx->h[6] += g; ctx->h[7] += h;
}

static void sha256_init(Sha256Ctx *ctx) {
    ctx->h[0] = 0x6a09e667u; ctx->h[1] = 0xbb67ae85u; ctx->h[2] = 0x3c6ef372u; ctx->h[3] = 0xa54ff53au;
    ctx->h[4] = 0x510e527fu; ctx->h[5] = 0x9b05688cu; ctx->h[6] = 0x1f83d9abu; ctx->h[7] = 0x5be0cd19u;
    ctx->total_bits = 0u;
    ctx->used = 0u;
}

static void sha256_update(Sha256Ctx *ctx, const void *ptr, size_t len) {
    const uint8_t *data = (const uint8_t *)ptr;
    ctx->total_bits += (uint64_t)len * 8u;
    size_t pos = 0u;
    if (ctx->used > 0u) {
        size_t need = 64u - ctx->used;
        size_t take = len < need ? len : need;
        memcpy(ctx->buf + ctx->used, data, take);
        ctx->used += take;
        pos += take;
        if (ctx->used == 64u) {
            sha256_block(ctx, ctx->buf);
            ctx->used = 0u;
        }
    }
    while (len - pos >= 64u) {
        sha256_block(ctx, data + pos);
        pos += 64u;
    }
    if (pos < len) {
        ctx->used = len - pos;
        memcpy(ctx->buf, data + pos, ctx->used);
    }
}

static void sha256_final(Sha256Ctx *ctx, uint8_t out[32]) {
    ctx->buf[ctx->used++] = 0x80u;
    if (ctx->used > 56u) {
        memset(ctx->buf + ctx->used, 0, 64u - ctx->used);
        sha256_block(ctx, ctx->buf);
        ctx->used = 0u;
    }
    memset(ctx->buf + ctx->used, 0, 56u - ctx->used);
    for (int i = 0; i < 8; ++i) ctx->buf[56 + i] = (uint8_t)(ctx->total_bits >> (56 - i * 8));
    sha256_block(ctx, ctx->buf);
    for (int i = 0; i < 8; ++i) {
        out[i * 4] = (uint8_t)(ctx->h[i] >> 24);
        out[i * 4 + 1] = (uint8_t)(ctx->h[i] >> 16);
        out[i * 4 + 2] = (uint8_t)(ctx->h[i] >> 8);
        out[i * 4 + 3] = (uint8_t)ctx->h[i];
    }
}

static void sha256_bytes(const uint8_t *data, size_t len, uint8_t out[32]) {
    Sha256Ctx ctx;
    sha256_init(&ctx);
    sha256_update(&ctx, data, len);
    sha256_final(&ctx, out);
}

static void sha256_hex(const uint8_t d[32], char hex[65]) {
    static const char hx[] = "0123456789abcdef";
    for (int i = 0; i < 32; ++i) {
        hex[i * 2] = hx[d[i] >> 4];
        hex[i * 2 + 1] = hx[d[i] & 0xf];
    }
    hex[64] = '\0';
}

#include "kvm_boot_elf.h"
#include "kvm_boot_policy.h"

/* ---- Read-only disk snapshot for post-round disk integrity verification ---- */
typedef struct {
    uint8_t *bytes;
    size_t len;
    dev_t dev;
    ino_t ino;
    uint8_t sha256[32];
    char sha256_hex[65];
} DiskClean;

static int disk_load_clean(const char *path, DiskClean *dc) {
    memset(dc, 0, sizeof *dc);
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return -1;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0) { close(fd); return -1; }
    dc->len = (size_t)st.st_size;
    dc->dev = st.st_dev;
    dc->ino = st.st_ino;
    dc->bytes = (uint8_t *)malloc(dc->len);
    if (!dc->bytes || pread_exact(fd, dc->bytes, dc->len, 0u) != 0) {
        free(dc->bytes); dc->bytes = NULL; close(fd); return -1;
    }
    close(fd);
    sha256_bytes(dc->bytes, dc->len, dc->sha256);
    sha256_hex(dc->sha256, dc->sha256_hex);
    return 0;
}

/* Compare the actual device's opened inode, not whatever the original path names now. */
static int disk_verify_unchanged(int fd, const DiskClean *dc, uint64_t *out_mismatches) {
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || (size_t)st.st_size != dc->len ||
        st.st_dev != dc->dev || st.st_ino != dc->ino) { *out_mismatches += 1u; return -1; }
    uint8_t *buf = (uint8_t *)malloc(dc->len);
    if (!buf || pread_exact(fd, buf, dc->len, 0u) != 0) {
        free(buf); *out_mismatches += 1u; return -1;
    }
    uint8_t dig[32];
    sha256_bytes(buf, dc->len, dig);
    uint64_t mm = 0u;
    if (memcmp(buf, dc->bytes, dc->len) != 0) {
        for (size_t i = 0; i < dc->len; ++i) if (buf[i] != dc->bytes[i]) ++mm;
    }
    free(buf);
    *out_mismatches += mm;
    return (mm == 0u && memcmp(dig, dc->sha256, 32u) == 0) ? 0 : -1;
}

/* ---- COM1 serial state machine for exact stage matching + snapshot capture ---- */
typedef enum {
    ST_BANNER = 0,
    ST_PS = 1,
    ST_MEM = 2,
    ST_SPAWN = 3,
    ST_SEND = 4,
    ST_WRITE = 5,
    ST_DIRTY = 6,
    ST_HALT = 7
} BenchStage;

static const struct {
    const char *name;
    const char *reply;
    size_t len;
} k_stages[] = {
    [ST_BANNER] = {"banner", BANNER_STR, BANNER_LEN},
    [ST_PS] = {"ps", PS_REPLY_STR, PS_REPLY_LEN},
    [ST_MEM] = {"mem", WITNESS_MEM_REPLY, sizeof WITNESS_MEM_REPLY - 1u},
    [ST_SPAWN] = {"spawn", WITNESS_SPAWN_REPLY, sizeof WITNESS_SPAWN_REPLY - 1u},
    [ST_SEND] = {"send", WITNESS_SEND_REPLY, sizeof WITNESS_SEND_REPLY - 1u},
    [ST_WRITE] = {"blk-write", WITNESS_WRITE_REPLY, sizeof WITNESS_WRITE_REPLY - 1u},
    [ST_DIRTY] = {"dirty guard pages", WITNESS_DIRTY_REPLY, sizeof WITNESS_DIRTY_REPLY - 1u},
};

typedef struct {
    uint8_t ier, fcr, lcr, mcr, scr, dll, dlm;
    uint8_t rx_buf[128];
    size_t rx_head, rx_tail;
    BenchStage stage;
    int packed_tx; /* Negotiated via PVH ALIENOS_KVM_BENCH_CMDLINE, matching kvm_boot. */
    int with_witness;
    int check_mem;
    int stop_at_ready;
    int ps_ok;
    int mem_ok;
    int witness_ran;
    char cap_buf[128];
    size_t cap_len;
    uint64_t t_banner;
    uint64_t t_ps;
    uint32_t io_exits_to_banner;
    uint32_t io_exits_to_ps;
    uint32_t total_io_exits;
    uint32_t mmio_exits;
    uint32_t idle_lsr_polls;
} Com1;

#define WARM_LSR_POLL_LIMIT 64u

static void com1_queue_rx(Com1 *u, const char *s, size_t n) {
    if (n > sizeof u->rx_buf) abort();
    u->rx_head = 0u;
    u->rx_tail = n;
    memcpy(u->rx_buf, s, n);
}

static void com1_init_stage(Com1 *u, BenchStage start_stage, int with_witness, int check_mem, int packed_tx) {
    memset(u, 0, sizeof *u);
    u->lcr = 0x03u;
    u->stage = start_stage;
    u->packed_tx = packed_tx;
    u->with_witness = with_witness;
    u->check_mem = check_mem;
    if (start_stage == ST_PS) {
        com1_queue_rx(u, PS_CMD_STR, PS_CMD_LEN);
    }
}

static int com1_advance(Com1 *u) {
    if (u->stage == ST_BANNER) {
        u->t_banner = monotonic_ns();
        u->io_exits_to_banner = u->total_io_exits;
        u->stage = ST_PS;
        com1_queue_rx(u, PS_CMD_STR, PS_CMD_LEN);
    } else if (u->stage == ST_PS) {
        u->t_ps = monotonic_ns();
        u->io_exits_to_ps = u->total_io_exits;
        u->ps_ok = 1;
        if (u->check_mem) {
            u->stage = ST_MEM;
            com1_queue_rx(u, WITNESS_MEM_CMD, sizeof WITNESS_MEM_CMD - 1u);
        } else if (u->with_witness) {
            u->stage = ST_SPAWN;
            com1_queue_rx(u, WITNESS_SPAWN_CMD, sizeof WITNESS_SPAWN_CMD - 1u);
        } else {
            u->stage = ST_HALT;
            com1_queue_rx(u, HALT_CMD_STR, HALT_CMD_LEN);
        }
    } else if (u->stage == ST_MEM) {
        u->mem_ok = 1;
        if (u->with_witness) {
            u->stage = ST_SPAWN;
            com1_queue_rx(u, WITNESS_SPAWN_CMD, sizeof WITNESS_SPAWN_CMD - 1u);
        } else {
            u->stage = ST_HALT;
            com1_queue_rx(u, HALT_CMD_STR, HALT_CMD_LEN);
        }
    } else if (u->stage == ST_SPAWN) {
        u->stage = ST_SEND;
        com1_queue_rx(u, WITNESS_SEND_CMD, sizeof WITNESS_SEND_CMD - 1u);
    } else if (u->stage == ST_SEND) {
        u->stage = ST_WRITE;
        com1_queue_rx(u, WITNESS_WRITE_CMD, sizeof WITNESS_WRITE_CMD - 1u);
    } else if (u->stage == ST_WRITE) {
        u->stage = ST_DIRTY;
        com1_queue_rx(u, WITNESS_DIRTY_CMD, sizeof WITNESS_DIRTY_CMD - 1u);
    } else if (u->stage == ST_DIRTY) {
        u->witness_ran = 1;
        u->stage = ST_HALT;
        com1_queue_rx(u, HALT_CMD_STR, HALT_CMD_LEN);
    }
    u->cap_len = 0u;
    u->cap_buf[0] = '\0';
    u->idle_lsr_polls = 0u;
    return 0;
}

static int com1_tx_byte(Com1 *u, uint8_t ch) {
    if (u->stage == ST_HALT) return 0;
    const char *want = k_stages[u->stage].reply;
    size_t wlen = k_stages[u->stage].len;
    if (u->cap_len + 1u < sizeof u->cap_buf) {
        u->cap_buf[u->cap_len] = (char)ch;
        u->cap_buf[u->cap_len + 1u] = '\0';
    }
    ++u->cap_len;
    if (u->cap_len > wlen || (char)ch != want[u->cap_len - 1u]) {
        fprintf(stderr, "warm_kvm_bench: stage %s mismatch at byte %zu: seen='%s'\n",
                k_stages[u->stage].name, u->cap_len - 1u, u->cap_buf);
        return -1;
    }
    if (u->cap_len == wlen) {
        if (u->stop_at_ready && u->stage == ST_BANNER) {
            u->t_banner = monotonic_ns();
            return 2; /* signal snapshot capture right after banner */
        }
        return com1_advance(u);
    }
    return 0;
}

static int com1_handle_io(Com1 *u, uint16_t port, uint8_t dir, uint8_t size, uint32_t count,
                          uint8_t *data) {
    uint16_t reg = (uint16_t)(port - COM1_BASE);
    int dlab = (u->lcr & 0x80u) != 0u;
    ++u->total_io_exits;

    if (dir == KVM_EXIT_IO_OUT) {
        u->idle_lsr_polls = 0u;
        if (reg == 0u && !dlab && (size == 1u || (u->packed_tx && (size == 2u || size == 4u)))) {
            size_t n = (size_t)count * size;
            for (size_t i = 0; i < n; ++i) {
                int r = com1_tx_byte(u, data[i]);
                if (r == 2 && i + 1u < n) {
                    fprintf(stderr, "warm_kvm_bench: banner checkpoint would discard packed UART bytes\n");
                    return -1;
                }
                if (r != 0) return r;
            }
            return 0;
        }
        for (uint32_t i = 0; i < count; ++i) {
            uint8_t val = data[i * (uint32_t)size];
            switch (reg) {
            case 0u:
                if (dlab) u->dll = val;
                else {
                    int r = com1_tx_byte(u, val);
                    if (r != 0) return r;
                }
                break;
            case 1u: if (dlab) u->dlm = val; else u->ier = val & 0x0fu; break;
            case 2u: u->fcr = val; break;
            case 3u: u->lcr = val; break;
            case 4u: u->mcr = val; break;
            case 7u: u->scr = val; break;
            default: break;
            }
        }
        return 0;
    }

    for (uint32_t i = 0; i < count; ++i) {
        uint8_t val = 0u;
        switch (reg) {
        case 0u:
            if (dlab) val = u->dll;
            else if (u->rx_head < u->rx_tail) val = u->rx_buf[u->rx_head++];
            break;
        case 1u: val = dlab ? u->dlm : u->ier; break;
        case 2u: val = (u->fcr & 1u) ? 0xc1u : 0x01u; break;
        case 3u: val = u->lcr; break;
        case 4u: val = u->mcr; break;
        case 5u:
            if (u->rx_head < u->rx_tail) {
                u->idle_lsr_polls = 0u;
                val = 0x61u;
            } else {
                val = 0x60u;
                if (++u->idle_lsr_polls >= WARM_LSR_POLL_LIMIT) {
                    fprintf(stderr, "warm_kvm_bench: guest stalled polling COM1 LSR in stage %d\n", (int)u->stage);
                    return -1;
                }
            }
            break;
        case 6u: val = 0xb0u; break;
        case 7u: val = u->scr; break;
        default: break;
        }
        memset(data + i * (uint32_t)size, 0, (size_t)size);
        data[i * (uint32_t)size] = val;
    }
    return 0;
}

#ifdef ALIENOS_TEST_WARM_FAULTS
/* A ready checkpoint can consume the whole OUT, but cannot stop mid-instruction. */
static int com1_checkpoint_boundary_test(void) {
    Com1 u;
    const size_t end = k_stages[ST_BANNER].len - 1u;
    uint8_t tail[] = {(uint8_t)k_stages[ST_BANNER].reply[end], (uint8_t)'x'};
    com1_init_stage(&u, ST_BANNER, 0, 0, 1);
    u.stop_at_ready = 1;
    u.cap_len = end;
    if (com1_handle_io(&u, COM1_BASE, KVM_EXIT_IO_OUT, 1u, 1u, tail) != 2) return 1;
    u.cap_len = end;
    if (com1_handle_io(&u, COM1_BASE, KVM_EXIT_IO_OUT, 2u, 1u, tail) != -1) return 1;
    /* Without negotiated packed_tx, 2- and 4-byte THR writes must be rejected by policy. */
    if (boot_io_allowed(COM1_BASE, KVM_EXIT_IO_OUT, 2u, 1u, 0, 0) ||
        boot_io_allowed(COM1_BASE, KVM_EXIT_IO_OUT, 4u, 1u, 0, 0)) return 1;
    return 0;
}
#endif

/* ---- KVM VM + Dynamic MSR Plan + vCPU Snapshot + Dirty-Page Engine ---- */
typedef struct {
    int kvm_fd;
    int vm_fd;
    int vcpu_fd;
    int disk_fd;
    int disk_readonly_verified;
    int pv_cpuid_masked;
    int packed_tx_negotiated;
    uint8_t *ram;
    struct kvm_run *run;
    size_t vcpu_mmap_size;
    uint64_t disk_size;
    int dirty_log_enabled;
    int hybrid_slots;
    uint64_t rw_start;
    uint64_t rw_end;
    int pending_io;
    uint64_t tsc_start_ns;
    struct kvm_sregs flat_sregs;
    VirtioBlk vblk;
    Com1 com1;
    uint64_t host_dirty[DIRTY_BITMAP_WORDS];
} KvmVm;

/* The standalone runner uses the same architectural replay without fault injection. */
typedef KvmVm Vm;
enum { FAULT_TSC, FAULT_DR0, FAULT_XSAVE };
static int warm_fault_is(int fault) { (void)fault; return 0; }
#include "kvm_boot_warm_cpu.h"

typedef struct {
    WarmCpu cpu;
    VirtioBlk vblk;
    uint8_t lcr, ier, fcr, mcr, scr, dll, dlm;
    int packed_tx;
    uint8_t *clean_ram;
    size_t clean_bytes;
    uint8_t clean_sha256[32];
    uint8_t clean_vcpu_sha256[32];
} VmSnapshot;

/* Rearm the host transcript without resetting any replayed guest UART registers. */
static void com1_resume_stage(Com1 *u, const VmSnapshot *s, BenchStage stage, int check_mem) {
    com1_init_stage(u, stage, 1, check_mem, s->packed_tx);
    u->lcr = s->lcr; u->ier = s->ier; u->fcr = s->fcr;
    u->mcr = s->mcr; u->scr = s->scr; u->dll = s->dll; u->dlm = s->dlm;
}

static void vm_mark_host_dirty(void *ctx, uint64_t gpa, size_t len) {
    KvmVm *vm = ctx;
    if (len == 0u || gpa >= GUEST_RAM_SIZE) return;
    uint64_t end = gpa + (len > GUEST_RAM_SIZE - gpa ? GUEST_RAM_SIZE - gpa : len);
    uint64_t p0 = gpa / GUEST_PAGE_SIZE;
    uint64_t p1 = (end - 1u) / GUEST_PAGE_SIZE;
    for (uint64_t p = p0; p <= p1; ++p) {
        if (vm->hybrid_slots && p * GUEST_PAGE_SIZE >= vm->rw_start && p * GUEST_PAGE_SIZE < vm->rw_end)
            continue; /* This interval is always restored wholesale. */
        vm->host_dirty[p >> 6] |= UINT64_C(1) << (p & 63u);
    }
}

static uint64_t pvh_write_start_info_vm(KvmVm *vm) {
    struct hvm_memmap_table_entry mm[2];
    memset(mm, 0, sizeof mm);
    mm[0].addr = 0u;
    mm[0].size = GUEST_RAM_SIZE;
    mm[0].type = 1u;
    mm[1].addr = UINT64_C(0xfeb00000);
    mm[1].size = UINT64_C(0x1000);
    mm[1].type = 2u;
    memcpy(vm->ram + PVH_MEMMAP_ADDR, mm, sizeof mm);

    struct hvm_start_info si;
    memset(&si, 0, sizeof si);
    si.magic = PVH_START_MAGIC;
    si.version = 1u;
    si.memmap_paddr = PVH_MEMMAP_ADDR;
    si.memmap_entries = 2u;
    si.cmdline_paddr = PVH_CMDLINE_ADDR;
    memcpy(vm->ram + PVH_INFO_ADDR, &si, sizeof si);
    memcpy(vm->ram + PVH_CMDLINE_ADDR, ALIENOS_KVM_BENCH_CMDLINE, sizeof ALIENOS_KVM_BENCH_CMDLINE);
    vm->packed_tx_negotiated = 1;
    vm->com1.packed_tx = 1;
    vm_mark_host_dirty(vm, PVH_INFO_ADDR, PVH_LOW_END - PVH_INFO_ADDR);
    return PVH_INFO_ADDR;
}

static void set_flat32_seg(struct kvm_segment *s, uint16_t sel, uint8_t type) {
    memset(s, 0, sizeof *s);
    s->limit = 0xffffffffu;
    s->selector = sel;
    s->type = type;
    s->present = 1u;
    s->db = 1u;
    s->s = 1u;
    s->g = 1u;
}

static int vm_setup_cpuid_and_pvh(KvmVm *vm, uint64_t entry, uint64_t start_info) {
#ifdef KVM_CAP_ENFORCE_PV_FEATURE_CPUID
    struct kvm_enable_cap cap = {.cap = KVM_CAP_ENFORCE_PV_FEATURE_CPUID, .args = {1u}};
    if (ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, cap.cap) <= 0 ||
        ioctl(vm->vcpu_fd, KVM_ENABLE_CAP, &cap) != 0) return -1;
#else
    errno = ENOTSUP;
    return -1;
#endif
    uint32_t nent = 256u;
    for (int a = 0; a < 4; ++a) {
        size_t sz = sizeof(struct kvm_cpuid2) + (size_t)nent * sizeof(struct kvm_cpuid_entry2);
        struct kvm_cpuid2 *cpuid = (struct kvm_cpuid2 *)calloc(1u, sz);
        if (!cpuid) return -1;
        cpuid->nent = nent;
        if (ioctl(vm->kvm_fd, KVM_GET_SUPPORTED_CPUID, cpuid) == 0) {
            /* Hide hypervisor CPUID leaves and let KVM enforce the disabled PV features. */
            uint32_t out = 0u;
            for (uint32_t i = 0; i < cpuid->nent; ++i) {
                struct kvm_cpuid_entry2 e = cpuid->entries[i];
                if (e.function >= 0x40000000u && e.function <= 0x4fffffffu) continue;
                if (e.function == 0x8000000au) continue; /* Nested SVM state is not checkpointed. */
                if (e.function == 0xau || e.function == 0x80000022u) e.eax = e.ebx = e.ecx = e.edx = 0u;
                if (e.function == 1u) e.ecx &= ~((UINT32_C(1) << 31) | (UINT32_C(1) << 5));
                if (e.function == 0x80000001u) e.ecx &= ~((UINT32_C(1) << 2) | (UINT32_C(1) << 23));
                cpuid->entries[out++] = e;
            }
            cpuid->nent = out;
            int rc = ioctl(vm->vcpu_fd, KVM_SET_CPUID2, cpuid);
            free(cpuid);
            if (rc != 0) return -1;
            vm->pv_cpuid_masked = 1;
            goto regs_init;
        }
        int err = errno;
        free(cpuid);
        if (err != E2BIG) return -1;
        nent *= 2u;
    }
    return -1;
regs_init:;
    struct kvm_sregs sr;
    if (ioctl(vm->vcpu_fd, KVM_GET_SREGS, &sr) != 0) return -1;
    set_flat32_seg(&sr.cs, 0x08u, 0x0bu);
    set_flat32_seg(&sr.ds, 0x10u, 0x03u);
    sr.es = sr.fs = sr.gs = sr.ss = sr.ds;
    memset(&sr.tr, 0, sizeof sr.tr);
    sr.tr.limit = 0x67u;
    sr.tr.type = 0x0bu;
    sr.tr.present = 1u;
    memset(&sr.ldt, 0, sizeof sr.ldt);
    sr.ldt.type = 0x02u;
    sr.ldt.unusable = 1u;
    sr.gdt.base = sr.gdt.limit = sr.idt.base = sr.idt.limit = 0u;
    sr.cr0 = 0x00000011u;
    sr.cr2 = sr.cr3 = sr.cr4 = sr.cr8 = sr.efer = 0u;
    memset(sr.interrupt_bitmap, 0, sizeof sr.interrupt_bitmap);
    if (ioctl(vm->vcpu_fd, KVM_SET_SREGS, &sr) != 0) return -1;
    vm->flat_sregs = sr;

    struct kvm_regs r;
    memset(&r, 0, sizeof r);
    r.rip = entry;
    r.rbx = start_info;
    r.rflags = 0x2u;
    return ioctl(vm->vcpu_fd, KVM_SET_REGS, &r) == 0 ? 0 : -1;
}

static void vm_destroy(KvmVm *vm) {
    if (vm->run && vm->run != MAP_FAILED) munmap(vm->run, vm->vcpu_mmap_size);
    if (vm->vcpu_fd >= 0) close(vm->vcpu_fd);
    if (vm->ram && vm->ram != MAP_FAILED) munmap(vm->ram, (size_t)GUEST_RAM_SIZE);
    if (vm->vm_fd >= 0) close(vm->vm_fd);
    if (vm->kvm_fd >= 0) close(vm->kvm_fd);
    if (vm->disk_fd >= 0) close(vm->disk_fd);
    memset(vm, 0, sizeof *vm);
    vm->kvm_fd = vm->vm_fd = vm->vcpu_fd = vm->disk_fd = -1;
}

/* mode: 0 = plain 1-slot, 1 = full-RAM KVM_MEM_LOG_DIRTY_PAGES, 2 = hybrid 3-slot (RW direct + dirty-log guards). */
static int vm_create(KvmVm *vm, const ElfImage *elf, const char *disk_path, int slot_mode) {
    memset(vm, 0, sizeof *vm);
    vm->kvm_fd = vm->vm_fd = vm->vcpu_fd = vm->disk_fd = -1;
    if (slot_mode == 2 && (elf->rw_segments != 1u || !boot_hybrid_span_valid(elf->rw_start, elf->rw_end))) {
        fprintf(stderr, "warm_kvm_bench: hybrid slot requires one interior page-aligned writable PT_LOAD\n");
        return 1;
    }
    vm->kvm_fd = open("/dev/kvm", O_RDWR | O_CLOEXEC);
    if (vm->kvm_fd < 0) {
        int err = errno;
        if (err == ENOENT || err == ENODEV || err == EACCES || err == EPERM) {
            fprintf(stderr, "[SKIP] warm_kvm_bench: /dev/kvm unavailable: %s\n", strerror(err));
            return EXIT_NO_KVM;
        }
        fprintf(stderr, "warm_kvm_bench: open /dev/kvm: %s\n", strerror(err));
        return 1;
    }
    if (ioctl(vm->kvm_fd, KVM_GET_API_VERSION, 0) != KVM_API_VERSION ||
        ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_IMMEDIATE_EXIT) <= 0) { vm_destroy(vm); return 1; }
    vm->vm_fd = ioctl(vm->kvm_fd, KVM_CREATE_VM, 0);
    if (vm->vm_fd < 0) { vm_destroy(vm); return 1; }
    if (ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_SET_TSS_ADDR) > 0) {
        if (ioctl(vm->vm_fd, KVM_SET_TSS_ADDR, 0xfffbd000UL) != 0) { vm_destroy(vm); return 1; }
    }
    vm->ram = (uint8_t *)mmap(NULL, (size_t)GUEST_RAM_SIZE, PROT_READ | PROT_WRITE,
                              MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (vm->ram == MAP_FAILED) { vm_destroy(vm); return 1; }
    if (madvise(vm->ram, (size_t)GUEST_RAM_SIZE, MADV_DONTFORK) != 0) { vm_destroy(vm); return 1; }

    vm->rw_start = elf->rw_start;
    vm->rw_end = elf->rw_end;
    if (slot_mode == 2) {
        struct kvm_userspace_memory_region r0 = {
            .slot = 0u, .flags = 0u,
            .guest_phys_addr = vm->rw_start, .memory_size = vm->rw_end - vm->rw_start,
            .userspace_addr = (uint64_t)(uintptr_t)(vm->ram + vm->rw_start)};
        struct kvm_userspace_memory_region r1 = {
            .slot = 1u, .flags = KVM_MEM_LOG_DIRTY_PAGES,
            .guest_phys_addr = 0u, .memory_size = vm->rw_start,
            .userspace_addr = (uint64_t)(uintptr_t)vm->ram};
        struct kvm_userspace_memory_region r2 = {
            .slot = 2u, .flags = KVM_MEM_LOG_DIRTY_PAGES,
            .guest_phys_addr = vm->rw_end, .memory_size = GUEST_RAM_SIZE - vm->rw_end,
            .userspace_addr = (uint64_t)(uintptr_t)(vm->ram + vm->rw_end)};
        if (ioctl(vm->vm_fd, KVM_SET_USER_MEMORY_REGION, &r0) != 0 ||
            ioctl(vm->vm_fd, KVM_SET_USER_MEMORY_REGION, &r1) != 0 ||
            ioctl(vm->vm_fd, KVM_SET_USER_MEMORY_REGION, &r2) != 0) {
            vm_destroy(vm);
            return 1;
        }
        vm->dirty_log_enabled = 1;
        vm->hybrid_slots = 1;
    } else {
        struct kvm_userspace_memory_region reg;
        memset(&reg, 0, sizeof reg);
        reg.slot = 0u;
        reg.flags = (slot_mode == 1) ? KVM_MEM_LOG_DIRTY_PAGES : 0u;
        reg.guest_phys_addr = 0u;
        reg.memory_size = GUEST_RAM_SIZE;
        reg.userspace_addr = (uint64_t)(uintptr_t)vm->ram;
        if (ioctl(vm->vm_fd, KVM_SET_USER_MEMORY_REGION, &reg) != 0) { vm_destroy(vm); return 1; }
        vm->dirty_log_enabled = (slot_mode == 1);
    }

    elf64_image_copy_to_ram(elf, vm->ram);
    uint64_t start_info = pvh_write_start_info_vm(vm);
    if (vblk_open_disk(disk_path, 1, &vm->disk_fd, &vm->disk_size) != 0) { vm_destroy(vm); return 1; }
    int dfl = fcntl(vm->disk_fd, F_GETFL);
    if (dfl < 0 || (dfl & O_ACCMODE) != O_RDONLY) { vm_destroy(vm); return 1; }
    vm->disk_readonly_verified = 1;
    vblk_init(&vm->vblk, vm->disk_fd, vm->disk_size, vm->ram, GUEST_RAM_SIZE, 1);
    if (vm->dirty_log_enabled) {
        vm->vblk.mark_host_dirty = vm_mark_host_dirty;
        vm->vblk.dirty_ctx = vm;
    }

    vm->vcpu_fd = ioctl(vm->vm_fd, KVM_CREATE_VCPU, 0);
    if (vm->vcpu_fd < 0) { vm_destroy(vm); return 1; }
    int msz = ioctl(vm->kvm_fd, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (msz < (int)sizeof(struct kvm_run)) { vm_destroy(vm); return 1; }
    vm->vcpu_mmap_size = (size_t)msz;
    vm->run = (struct kvm_run *)mmap(NULL, vm->vcpu_mmap_size, PROT_READ | PROT_WRITE, MAP_SHARED,
                                     vm->vcpu_fd, 0);
    if (vm->run == MAP_FAILED) { vm_destroy(vm); return 1; }
    if (vm_setup_cpuid_and_pvh(vm, elf->entry, start_info) != 0) { vm_destroy(vm); return 1; }
    return 0;
}

/* Discover the replay plan on a disposable vCPU, not the VM being checkpointed. */
static int msr_plan_discover(const ElfImage *elf, const char *disk_path, WarmMsrs *plan) {
    KvmVm probe;
    int rc = vm_create(&probe, elf, disk_path, 0);
    if (rc != 0) return rc;
    rc = warm_msr_discover(&probe, plan);
    vm_destroy(&probe);
    return rc == 0 ? 0 : 1;
}

static int vm_drain_pending_io(KvmVm *vm) {
    if (!vm->pending_io) return 0;
    vm->run->immediate_exit = 1;
    int rc = ioctl(vm->vcpu_fd, KVM_RUN, 0);
    int err = errno;
    vm->run->immediate_exit = 0;
    vm->run->request_interrupt_window = 0;
    if (rc < 0 && err == EINTR) {
        vm->pending_io = 0;
        return 0;
    }
    return -1;
}

static void snapshot_destroy(VmSnapshot *s) {
    free(s->cpu.xsave);
    if (s->clean_ram && s->clean_ram != MAP_FAILED) munmap(s->clean_ram, (size_t)GUEST_RAM_SIZE);
    memset(s, 0, sizeof *s);
}

static void snapshot_hash_vcpu(const VmSnapshot *s, uint8_t out[32]) {
    Sha256Ctx ctx;
    sha256_init(&ctx);
    sha256_update(&ctx, &s->cpu.regs, sizeof s->cpu.regs);
    sha256_update(&ctx, &s->cpu.sregs, sizeof s->cpu.sregs);
    sha256_update(&ctx, &s->cpu.events, sizeof s->cpu.events);
    sha256_update(&ctx, &s->cpu.debug, sizeof s->cpu.debug);
    sha256_update(&ctx, &s->cpu.xcrs, sizeof s->cpu.xcrs);
    sha256_update(&ctx, &s->cpu.mp, sizeof s->cpu.mp);
    if (s->cpu.xsave && s->cpu.xsave_size > 0u) sha256_update(&ctx, s->cpu.xsave, s->cpu.xsave_size);
    for (uint32_t i = 0; i < s->cpu.msrs.nmsrs; ++i) {
        sha256_update(&ctx, &s->cpu.msrs.entries[i].index, sizeof(uint32_t));
        sha256_update(&ctx, &s->cpu.msrs.entries[i].data, sizeof(uint64_t));
    }
    sha256_update(&ctx, &s->lcr, 1u);
    sha256_update(&ctx, &s->ier, 1u);
    sha256_update(&ctx, &s->fcr, 1u);
    sha256_update(&ctx, &s->mcr, 1u);
    sha256_update(&ctx, &s->scr, 1u);
    sha256_update(&ctx, &s->vblk.status, sizeof s->vblk.status);
    sha256_update(&ctx, &s->vblk.last_avail_idx, sizeof s->vblk.last_avail_idx);
    sha256_update(&ctx, &s->vblk.used_idx, sizeof s->vblk.used_idx);
    sha256_final(&ctx, out);
}

/* Capture full VM + vCPU snapshot. Strictly GET-ONLY on MSRs (zero KVM_SET_MSRS during capture). */
static int snapshot_capture(KvmVm *vm, const WarmMsrs *plan, int allow_tsc_direct, VmSnapshot *s) {
    memset(s, 0, sizeof *s);
    if (vm_drain_pending_io(vm) != 0 || warm_cpu_capture(vm, &s->cpu, plan, allow_tsc_direct) != 0) return -1;

    s->vblk = vm->vblk;
    s->lcr = vm->com1.lcr; s->ier = vm->com1.ier; s->fcr = vm->com1.fcr;
    s->mcr = vm->com1.mcr; s->scr = vm->com1.scr; s->dll = vm->com1.dll; s->dlm = vm->com1.dlm;
    s->packed_tx = vm->com1.packed_tx;

    s->clean_ram = (uint8_t *)mmap(NULL, (size_t)GUEST_RAM_SIZE, PROT_READ | PROT_WRITE,
                                   MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (s->clean_ram == MAP_FAILED) { s->clean_ram = NULL; return -1; }
    if (madvise(s->clean_ram, (size_t)GUEST_RAM_SIZE, MADV_DONTFORK) != 0) return -1;
    memcpy(s->clean_ram, vm->ram, (size_t)GUEST_RAM_SIZE);
    sha256_bytes(s->clean_ram, (size_t)GUEST_RAM_SIZE, s->clean_sha256);
    snapshot_hash_vcpu(s, s->clean_vcpu_sha256);
    if (mprotect(s->clean_ram, (size_t)GUEST_RAM_SIZE, PROT_READ) != 0) return -1;

    if (vm->dirty_log_enabled) {
        uint64_t bmap[DIRTY_BITMAP_WORDS] = {0};
        if (vm->hybrid_slots) {
            struct kvm_dirty_log d1 = {.slot = 1u, .dirty_bitmap = bmap};
            struct kvm_dirty_log d2 = {.slot = 2u, .dirty_bitmap = bmap};
            if (ioctl(vm->vm_fd, KVM_GET_DIRTY_LOG, &d1) != 0 ||
                ioctl(vm->vm_fd, KVM_GET_DIRTY_LOG, &d2) != 0) return -1;
        } else {
            struct kvm_dirty_log dlog = {.slot = 0u, .dirty_bitmap = bmap};
            if (ioctl(vm->vm_fd, KVM_GET_DIRTY_LOG, &dlog) != 0) return -1;
        }
    }
    memset(vm->host_dirty, 0, sizeof vm->host_dirty);
    s->clean_bytes = (size_t)GUEST_RAM_SIZE;
    return 0;
}

static int snapshot_restore_vcpu(KvmVm *vm, const VmSnapshot *s) {
    /* Invalidate cached guest translations (including all PCIDs) when replaying a paged checkpoint;
     * a flat32 PVH checkpoint already sets CR0.PG=0/CR4=0 in warm_cpu_restore. */
    if ((s->cpu.sregs.cr0 & (UINT64_C(1) << 31)) != 0u &&
        ioctl(vm->vcpu_fd, KVM_SET_SREGS, &vm->flat_sregs) != 0) return -1;
    if (warm_cpu_restore(vm, &s->cpu, &vm->tsc_start_ns) != 0) return -1;
    vm->vblk = s->vblk;
    vm->com1.lcr = s->lcr; vm->com1.ier = s->ier; vm->com1.fcr = s->fcr;
    vm->com1.mcr = s->mcr; vm->com1.scr = s->scr; vm->com1.dll = s->dll; vm->com1.dlm = s->dlm;
    vm->com1.packed_tx = s->packed_tx;
    vm->com1.idle_lsr_polls = 0u;
    return 0;
}

static uint32_t restore_bitmap_range(KvmVm *vm, const uint8_t *clean, uint64_t base_gpa,
                                     const uint64_t *bmap, size_t npages) {
    uint32_t n = 0u;
    size_t nwords = (npages + 63u) / 64u;
    for (size_t w = 0; w < nwords; ++w) {
        uint64_t bits = bmap[w];
        while (bits != 0u) {
            unsigned bit = (unsigned)__builtin_ctzll(bits);
            size_t pg = (w << 6) + bit;
            if (pg < npages) {
                size_t off = (size_t)base_gpa + pg * (size_t)GUEST_PAGE_SIZE;
                memcpy(vm->ram + off, clean + off, (size_t)GUEST_PAGE_SIZE);
                size_t gpa_page = off / GUEST_PAGE_SIZE;
                vm->host_dirty[gpa_page / 64u] &= ~(UINT64_C(1) << (gpa_page % 64u));
                ++n;
            }
            bits &= bits - 1u;
        }
    }
    return n;
}

static int snapshot_restore_dirty(KvmVm *vm, const VmSnapshot *s, uint32_t *out_dirty_pages) {
    if (!boot_snapshot_ram_valid(vm->ram, s->clean_ram, s->clean_bytes) || !warm_cpu_valid(&s->cpu) ||
        !vm->dirty_log_enabled || (vm->hybrid_slots && !boot_hybrid_span_valid(vm->rw_start, vm->rw_end))) {
        fprintf(stderr, "warm_kvm_bench: invalid dirty checkpoint\n");
        return -1;
    }
    if (vm_drain_pending_io(vm) != 0) return -1;
    uint32_t n_dirty = 0u;
    if (vm->hybrid_slots) {
        size_t low_pages = (size_t)(vm->rw_start / GUEST_PAGE_SIZE);
        size_t high_base = (size_t)(vm->rw_end / GUEST_PAGE_SIZE);
        size_t high_pages = (size_t)GUEST_NUM_PAGES - high_base;
        uint64_t b1[DIRTY_BITMAP_WORDS] = {0}, b2[DIRTY_BITMAP_WORDS] = {0};
        struct kvm_dirty_log d1 = {.slot = 1u, .dirty_bitmap = b1};
        struct kvm_dirty_log d2 = {.slot = 2u, .dirty_bitmap = b2};
        if (ioctl(vm->vm_fd, KVM_GET_DIRTY_LOG, &d1) != 0 ||
            ioctl(vm->vm_fd, KVM_GET_DIRTY_LOG, &d2) != 0) return -1;
        if (!boot_dirty_bitmap_valid(0u, low_pages, b1, DIRTY_BITMAP_WORDS) ||
            !boot_dirty_bitmap_valid(high_base, high_pages, b2, DIRTY_BITMAP_WORDS)) {
            fprintf(stderr, "warm_kvm_bench: invalid dirty bitmap\n");
            return -1;
        }
        size_t rw_len = (size_t)(vm->rw_end - vm->rw_start);
        memcpy(vm->ram + vm->rw_start, s->clean_ram + vm->rw_start, rw_len);
        n_dirty = (uint32_t)(rw_len / (size_t)GUEST_PAGE_SIZE);
        n_dirty += restore_bitmap_range(vm, s->clean_ram, 0u, b1, low_pages);
        n_dirty += restore_bitmap_range(vm, s->clean_ram, vm->rw_end, b2, high_pages);
        n_dirty += restore_bitmap_range(vm, s->clean_ram, 0u, vm->host_dirty, GUEST_NUM_PAGES);
        memset(vm->host_dirty, 0, sizeof vm->host_dirty);
    } else {
        uint64_t bmap[DIRTY_BITMAP_WORDS] = {0};
        struct kvm_dirty_log dlog = {.slot = 0u, .dirty_bitmap = bmap};
        if (ioctl(vm->vm_fd, KVM_GET_DIRTY_LOG, &dlog) != 0) return -1;
        for (size_t w = 0; w < DIRTY_BITMAP_WORDS; ++w) {
            bmap[w] |= vm->host_dirty[w];
            vm->host_dirty[w] = 0u;
        }
        n_dirty = restore_bitmap_range(vm, s->clean_ram, 0u, bmap, GUEST_NUM_PAGES);
    }
    if (out_dirty_pages) *out_dirty_pages = n_dirty;
    return snapshot_restore_vcpu(vm, s);
}

static int snapshot_restore_full_memset(KvmVm *vm, const ElfImage *elf, const VmSnapshot *s) {
    if (!boot_snapshot_ram_valid(vm->ram, s->clean_ram, s->clean_bytes) || !warm_cpu_valid(&s->cpu) ||
        vm_drain_pending_io(vm) != 0) return -1;
    memset(vm->ram, 0, (size_t)GUEST_RAM_SIZE);
    elf64_image_copy_to_ram(elf, vm->ram);
    if (!pvh_write_start_info_vm(vm)) return -1;
    return snapshot_restore_vcpu(vm, s);
}

static int vm_run_until(KvmVm *vm, int stop_before_banner) {
    for (;;) {
        int rc;
        do {
            rc = ioctl(vm->vcpu_fd, KVM_RUN, 0);
        } while (rc < 0 && errno == EINTR);
        if (rc < 0) return -1;
        vm->pending_io = vm->run->exit_reason == KVM_EXIT_IO || vm->run->exit_reason == KVM_EXIT_MMIO;

        switch (vm->run->exit_reason) {
        case KVM_EXIT_IO: {
            uint16_t port = vm->run->io.port;
            if (!boot_io_allowed(port, vm->run->io.direction, vm->run->io.size, vm->run->io.count,
                                 vm->com1.packed_tx, vm->com1.lcr & 0x80u) ||
                !boot_io_payload_valid(vm->run, vm->vcpu_mmap_size)) {
                fprintf(stderr, "warm_kvm_bench: unmodeled port I/O or invalid payload at %#x\n", (unsigned)port);
                return -1;
            }
            uint8_t *data = (uint8_t *)vm->run + vm->run->io.data_offset;
            if (port == ACPI_PORT) {
                if (vblk_rd16(data) == ACPI_SHUTDOWN_VAL && vm->com1.stage == ST_HALT) return 0;
                fprintf(stderr, "warm_kvm_bench: invalid ACPI shutdown or premature halt\n");
                return -1;
            } else {
                int r = com1_handle_io(&vm->com1, port, vm->run->io.direction,
                                       vm->run->io.size, vm->run->io.count, data);
                if (r < 0) return -1;
                if (r == 2) return 0;
                if (stop_before_banner && vm->com1.stage == ST_BANNER && !vm->com1.cap_len &&
                    port == COM1_BASE + 5u && vm->run->io.direction == KVM_EXIT_IO_IN &&
                    (vm->vblk.status & VBLK_STATUS_LIVE) == VBLK_STATUS_LIVE) {
                    return 0;
                }
            }
            break;
        }
        case KVM_EXIT_MMIO: {
            ++vm->com1.mmio_exits;
            uint64_t addr = vm->run->mmio.phys_addr;
            uint32_t len = vm->run->mmio.len;
            if (vm->run->mmio.is_write > 1u || len == 0u || len > 8u || addr < VBLK_MMIO_BASE ||
                addr >= VBLK_MMIO_BASE + VBLK_MMIO_SIZE ||
                len > VBLK_MMIO_BASE + VBLK_MMIO_SIZE - addr) return -1;
            if (vblk_window_access(&vm->vblk, addr - VBLK_MMIO_BASE, vm->run->mmio.is_write,
                                   vm->run->mmio.data, len) != 0) return -1;
            break;
        }
        default:
            fprintf(stderr, "warm_kvm_bench: unexpected KVM exit reason %u\n", vm->run->exit_reason);
            return -1;
        }
    }
}

/* ---- Real end-to-end witness verification (pre-restore dirty + post-restore RAM/vCPU/MSR/disk) ---- */
typedef struct {
    uint32_t sha_verified;
    uint32_t sha_total;
    uint32_t pre_restore_secret_seen;
    uint32_t pre_restore_ram_dirty_seen;
    uint32_t pre_restore_canary_seen;
    uint64_t byte_mismatches_total;
    uint64_t secret_canary_leaks;
    uint32_t vcpu_state_verified;
    uint64_t vcpu_state_mismatches;
    uint32_t disk_verified;
    uint64_t disk_mismatches;
    uint32_t guest_ps_mem_verified;
    uint32_t guest_ps_mem_failures;
} WitnessCounters;

static int verify_zero_leak_ram(const uint8_t *ram, const VmSnapshot *snap,
                                uint64_t *out_mismatches, uint64_t *out_leaks) {
    uint8_t digest[32];
    sha256_bytes(ram, (size_t)GUEST_RAM_SIZE, digest);
    int sha_ok = (memcmp(digest, snap->clean_sha256, 32u) == 0);
    uint64_t mm = 0u;
    if (memcmp(ram, snap->clean_ram, (size_t)GUEST_RAM_SIZE) != 0) {
        for (size_t i = 0; i < (size_t)GUEST_RAM_SIZE; ++i) {
            if (ram[i] != snap->clean_ram[i]) ++mm;
        }
    }
    uint64_t leaks = (memmem(ram, (size_t)GUEST_RAM_SIZE, SECRET_NEEDLE, SECRET_NEEDLE_LEN) != NULL) ? 1u : 0u;
    *out_mismatches += mm;
    *out_leaks += leaks;
    return (sha_ok && mm == 0u && leaks == 0u) ? 0 : -1;
}

/* Run one complete witness cycle:
 *   1. Verify departing tenant ACTUALLY dirtied RAM with SECRET_CANARY + host canary BEFORE restore.
 *   2. Perform hybrid dirty-page restore.
 *   3. Verify 8 MiB RAM SHA-256 + memcmp + 0 SECRET_CANARY + vCPU REGS/SREGS/MSRS + disk SHA-256.
 *   4. Run live post-restore guest `ps active=0` + `mem used=0 free=8` + next dirty tenant workload. */
static int run_witness_cycle(KvmVm *vm, const VmSnapshot *snap, BenchStage stage,
                             const DiskClean *dc, uint64_t canary_val, WitnessCounters *wc) {
    /* Step 1: Confirm dirty state existed BEFORE restore (prevents vacuously passing clean->clean!). */
    if (memmem(vm->ram, (size_t)GUEST_RAM_SIZE, SECRET_NEEDLE, SECRET_NEEDLE_LEN) != NULL) {
        ++wc->pre_restore_secret_seen;
    } else {
        fprintf(stderr, "warm_kvm_bench: witness FAIL: SECRET_CANARY absent before restore!\n");
        return -1;
    }
    if (memcmp(vm->ram, snap->clean_ram, (size_t)GUEST_RAM_SIZE) != 0) {
        ++wc->pre_restore_ram_dirty_seen;
    } else {
        fprintf(stderr, "warm_kvm_bench: witness FAIL: guest RAM identical to snapshot before restore!\n");
        return -1;
    }
    if (vblk_rd64(vm->ram + WARM_RAM_CANARY_ADDR) == canary_val &&
        vblk_rd64(vm->ram + WARM_GUEST_LOW_GPA) == WARM_GUEST_CANARY &&
        vblk_rd64(vm->ram + WARM_GUEST_HIGH_GPA) == ~WARM_GUEST_CANARY) {
        ++wc->pre_restore_canary_seen;
    } else {
        fprintf(stderr, "warm_kvm_bench: witness FAIL: host or guest guard-page canary absent before restore!\n");
        return -1;
    }

    /* Seed held-over extended state independently of the integer-only guest, off the timer. */
    if (vm_drain_pending_io(vm) != 0 || warm_cpu_dirty_witness(vm, &snap->cpu) != 0) return -1;

    /* Step 2: Restore RAM and the architectural vCPU state before running a new tenant. */
    uint32_t nd = 0u;
    if (snapshot_restore_dirty(vm, snap, &nd) != 0) return -1;

    /* Step 3: Verify CPU/TSC before the slower RAM and disk checks. */
    if (warm_cpu_verify(vm, &snap->cpu, vm->tsc_start_ns) != 0) {
        ++wc->vcpu_state_mismatches;
        fprintf(stderr, "warm_kvm_bench: witness FAIL: post-restore vCPU/MSR verification failed!\n");
        return -1;
    }
    ++wc->vcpu_state_verified;

    ++wc->sha_total;
    if (verify_zero_leak_ram(vm->ram, snap, &wc->byte_mismatches_total, &wc->secret_canary_leaks) != 0) {
        fprintf(stderr, "warm_kvm_bench: witness FAIL: post-restore 8 MiB RAM verification failed!\n");
        return -1;
    }
    ++wc->sha_verified;

    if (disk_verify_unchanged(vm->disk_fd, dc, &wc->disk_mismatches) != 0) {
        fprintf(stderr, "warm_kvm_bench: witness FAIL: disk image mutated!\n");
        return -1;
    }
    ++wc->disk_verified;

    /* Step 4: Execute post-restore live `ps` (`active=0`), `mem` (`used=0 free=8`), and dirty tenant workload. */
    com1_resume_stage(&vm->com1, snap, stage, 1);
    const Com1 *u = &vm->com1;
    if (u->lcr != snap->lcr || u->ier != snap->ier || u->fcr != snap->fcr ||
        u->mcr != snap->mcr || u->scr != snap->scr || u->dll != snap->dll || u->dlm != snap->dlm) {
        fprintf(stderr, "warm_kvm_bench: UART checkpoint changed while arming the next tenant\n");
        return -1;
    }
    if (vm_run_until(vm, 0) != 0) return -1;
    if (vm->com1.ps_ok && vm->com1.mem_ok && vm->com1.witness_ran) {
        ++wc->guest_ps_mem_verified;
    } else {
        ++wc->guest_ps_mem_failures;
        fprintf(stderr, "warm_kvm_bench: witness FAIL: guest ps/mem/dirty stages incomplete!\n");
        return -1;
    }
    return 0;
}

/* ---- Stats + Linux comparison baselines ---- */
typedef struct {
    int ok;
    char skip_reason[96];
    uint64_t samples[BENCH_RUNS];
    uint64_t min_ns, median_ns, p95_ns, p99_ns, max_ns;
    double mean_ns;
} BenchArm;

static int cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x > y) - (x < y);
}

static uint64_t nearest_rank(const uint64_t *sorted, size_t n, size_t pct) {
    size_t r = (pct * n + 99u) / 100u;
    if (r == 0) r = 1u;
    if (r > n) r = n;
    return sorted[r - 1u];
}

static void compute_stats(BenchArm *a) {
    uint64_t s[BENCH_RUNS];
    memcpy(s, a->samples, sizeof s);
    qsort(s, BENCH_RUNS, sizeof s[0], cmp_u64);
    double sum = 0.0;
    for (size_t i = 0; i < BENCH_RUNS; ++i) sum += (double)s[i];
    a->min_ns = s[0];
    a->median_ns = nearest_rank(s, BENCH_RUNS, 50u);
    a->p95_ns = nearest_rank(s, BENCH_RUNS, 95u);
    a->p99_ns = nearest_rank(s, BENCH_RUNS, 99u);
    a->max_ns = s[BENCH_RUNS - 1u];
    a->mean_ns = sum / (double)BENCH_RUNS;
}

static int read_ready(int fd, uint64_t *out_t1) {
    char buf[BENCH_READY_LEN];
    size_t got = 0;
    while (got < BENCH_READY_LEN) {
        ssize_t n = read(fd, buf + got, BENCH_READY_LEN - got);
        if (n < 0) { if (errno == EINTR) continue; return -1; }
        if (n == 0) return -1;
        got += (size_t)n;
    }
    *out_t1 = monotonic_ns();
    if (memcmp(buf, BENCH_READY_STR, BENCH_READY_LEN) != 0) return -1;
    struct pollfd pfd = {.fd = fd, .events = POLLIN | POLLHUP};
    int prc;
    do { prc = poll(&pfd, 1u, 5000); } while (prc < 0 && errno == EINTR);
    if (prc <= 0) return -1;
    char extra;
    ssize_t tail;
    do { tail = read(fd, &extra, 1u); } while (tail < 0 && errno == EINTR);
    return tail == 0 ? 0 : -1;
}

static int run_spawn_argv(const char *exec_path, char *const argv_child[], uint64_t *out_ns) {
    char *const envp_child[] = {NULL};
    uint64_t t0 = monotonic_ns();
    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return -1;
    posix_spawn_file_actions_t fa;
    if (posix_spawn_file_actions_init(&fa) != 0) { close(pfd[0]); close(pfd[1]); return -1; }
    int fa_err = 0;
    if (pfd[1] == STDOUT_FILENO) {
        if (fcntl(pfd[1], F_SETFD, 0) != 0) fa_err = 1;
    } else if (posix_spawn_file_actions_adddup2(&fa, pfd[1], STDOUT_FILENO) != 0) {
        fa_err = 1;
    }
    pid_t pid = -1;
    int sp = fa_err ? -1 : posix_spawn(&pid, exec_path, &fa, NULL, argv_child, envp_child);
    close(pfd[1]);
    if (sp != 0) { close(pfd[0]); posix_spawn_file_actions_destroy(&fa); return -1; }
    uint64_t t1 = 0;
    int rok = read_ready(pfd[0], &t1);
    close(pfd[0]);
    posix_spawn_file_actions_destroy(&fa);
    if (rok != 0) (void)kill(pid, SIGKILL);
    int st = 0;
    while (waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    if (rok != 0 || !WIFEXITED(st) || WEXITSTATUS(st) != 0) return -1;
    *out_ns = t1 - t0;
    return 0;
}

static int run_unshare_cli(const char *baseline, uint64_t *out_ns) {
    static const char *const cands[] = {"/usr/bin/unshare", "/bin/unshare", "/usr/local/bin/unshare"};
    const char *u = NULL;
    for (size_t i = 0; i < 3u; ++i) if (access(cands[i], X_OK) == 0) { u = cands[i]; break; }
    if (!u) return 1;
    char *const argv_c[] = {(char *)(uintptr_t)u, (char *)"--user", (char *)"--map-root-user",
                            (char *)"--mount", (char *)"--pid", (char *)"--fork",
                            (char *)(uintptr_t)baseline, NULL};
    return run_spawn_argv(u, argv_c, out_ns) == 0 ? 0 : 1;
}

static int run_fork_exec(const char *baseline, uint64_t *out_ns) {
    char *const argv_c[] = {(char *)(uintptr_t)baseline, NULL};
    char *const envp_c[] = {NULL};
    uint64_t t0 = monotonic_ns();
    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return -1;
    pid_t pid = fork();
    if (pid < 0) { close(pfd[0]); close(pfd[1]); return -1; }
    if (pid == 0) {
        if (pfd[1] == STDOUT_FILENO) {
            if (fcntl(STDOUT_FILENO, F_SETFD, 0) != 0) _exit(126);
        } else {
            if (dup2(pfd[1], STDOUT_FILENO) < 0) _exit(126);
            close(pfd[1]);
        }
        if (pfd[0] != STDOUT_FILENO) close(pfd[0]);
        execve(baseline, argv_c, envp_c);
        _exit(127);
    }
    close(pfd[1]);
    uint64_t t1 = 0;
    int rok = read_ready(pfd[0], &t1);
    close(pfd[0]);
    if (rok != 0) (void)kill(pid, SIGKILL);
    int st = 0;
    while (waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    if (rok != 0 || !WIFEXITED(st) || WEXITSTATUS(st) != 0) return -1;
    *out_ns = t1 - t0;
    return 0;
}

static void write_arm_json(FILE *f, const char *name, const char *scope, const BenchArm *a, int comma) {
    fprintf(f, "    \"%s\": {\n      \"timing_scope\": \"%s\",\n", name, scope);
    if (!a->ok) {
        fprintf(f, "      \"status\": \"skipped\",\n      \"skip_reason\": \"%s\"\n    }%s\n",
                a->skip_reason, comma ? "," : "");
        return;
    }
    fprintf(f, "      \"status\": \"ok\",\n      \"runs\": %u,\n"
               "      \"min_ns\": %" PRIu64 ",\n      \"median_ns\": %" PRIu64 ",\n"
               "      \"p95_ns\": %" PRIu64 ",\n      \"p99_ns\": %" PRIu64 ",\n"
               "      \"max_ns\": %" PRIu64 ",\n      \"mean_ns\": %.1f,\n      \"samples_ns\": [",
            BENCH_RUNS, a->min_ns, a->median_ns, a->p95_ns, a->p99_ns, a->max_ns, a->mean_ns);
    for (size_t i = 0; i < BENCH_RUNS; ++i) fprintf(f, "%s%" PRIu64, i ? ", " : "", a->samples[i]);
    fprintf(f, "]\n    }%s\n", comma ? "," : "");
}

/* CPU_SET may only receive canonical non-negative decimal indices representable in cpu_set_t. */
static const char *parse_cpu(const char *p, int *cpu) {
    unsigned value = 0u;
    if (*p < '0' || *p > '9') return NULL;
    if (*p == '0' && p[1] >= '0' && p[1] <= '9') return NULL;
    do {
        unsigned digit = (unsigned)(*p++ - '0');
        if (value > ((unsigned)CPU_SETSIZE - 1u - digit) / 10u) return NULL;
        value = value * 10u + digit;
    } while (*p >= '0' && *p <= '9');
    *cpu = (int)value;
    return p;
}

static int parse_cpu_pair(const char *p, int *a, int *b) {
    const char *sep = parse_cpu(p, a);
    if (!sep || *sep != ',') return 0;
    const char *end = parse_cpu(sep + 1, b);
    return end && *end == '\0' && *a != *b;
}

static int pin_cpus(int cpu_a, int cpu_b, int out_cpus[2], int *fallback) {
    cpu_set_t cur;
    CPU_ZERO(&cur);
    if (sched_getaffinity(0, sizeof cur, &cur) != 0) return -1;
    *fallback = !CPU_ISSET(cpu_a, &cur) || !CPU_ISSET(cpu_b, &cur);
    if (!*fallback) {
        out_cpus[0] = cpu_a;
        out_cpus[1] = cpu_b;
    } else {
        out_cpus[0] = out_cpus[1] = -1;
        for (int c = 0, n = 0; c < CPU_SETSIZE && n < 2; ++c) {
            if (CPU_ISSET(c, &cur)) out_cpus[n++] = c;
        }
        if (out_cpus[1] < 0) return -1;
    }
    cpu_set_t want;
    CPU_ZERO(&want);
    CPU_SET(out_cpus[0], &want);
    CPU_SET(out_cpus[1], &want);
    return sched_setaffinity(0, sizeof want, &want);
}

static void read_public_kernel_version(char out[64]) {
    struct utsname uts;
    memset(&uts, 0, sizeof uts);
    if (uname(&uts) != 0) { snprintf(out, 64u, "Linux"); return; }
    char rel[40];
    size_t i = 0u;
    while (i + 1u < sizeof rel && uts.release[i] != '\0' &&
           ((uts.release[i] >= '0' && uts.release[i] <= '9') || uts.release[i] == '.')) {
        rel[i] = uts.release[i];
        ++i;
    }
    rel[i] = '\0';
    /* Bounded precisions (63 and 23 + 1 + 39 bytes) fit out[64], so GCC's -Werror=format-truncation (on under
     * -Wall, which the boot test's -Werror build of this file enables) never rejects it. */
    if (i == 0u) snprintf(out, 64u, "%.63s", uts.sysname);
    else snprintf(out, 64u, "%.23s %.39s", uts.sysname, rel);
}

static void read_cpu_info(char model_out[128], int *nested_virt_out) {
    snprintf(model_out, 128u, "unknown");
    *nested_virt_out = 0;
    FILE *fp = fopen("/proc/cpuinfo", "r");
    if (!fp) return;
    char line[2048];
    int got_model = 0, got_flags = 0;
    while (fgets(line, (int)sizeof line, fp) != NULL && (!got_model || !got_flags)) {
        if (!got_model && strncmp(line, "model name", 10u) == 0) {
            char *colon = strchr(line, ':');
            if (colon) {
                ++colon;
                while (*colon == ' ' || *colon == '\t') ++colon;
                size_t n = strlen(colon);
                while (n > 0u && (colon[n - 1u] == '\n' || colon[n - 1u] == '\r' || colon[n - 1u] == ' ')) --n;
                if (n >= 128u) n = 127u;
                memcpy(model_out, colon, n);
                model_out[n] = '\0';
                got_model = 1;
            }
        } else if (!got_flags && strncmp(line, "flags", 5u) == 0) {
            if (strstr(line, " hypervisor") != NULL) *nested_virt_out = 1;
            got_flags = 1;
        }
    }
    fclose(fp);
}

/* Detect an input alias by inode as well as by spelling, including symlinks and hard links. */
static int report_aliases_input(const char *report, const char *input) {
    if (strcmp(report, input) == 0) return 1;
    struct stat a, b;
    return stat(report, &a) == 0 && stat(input, &b) == 0 && a.st_dev == b.st_dev && a.st_ino == b.st_ino;
}

/* Publish only a complete report and never truncate or replace an input inode on the way. */
static int finish_report(FILE *f, const char *tmp, const char *path,
                         const char *disk_path, const char *kernel_path, const char *baseline_path) {
    int good = !ferror(f);
    if (fclose(f) != 0) good = 0;
    if (good && !report_aliases_input(path, disk_path) &&
        !report_aliases_input(path, kernel_path) &&
        !report_aliases_input(path, baseline_path) &&
        rename(tmp, path) == 0) return 0;
    unlink(tmp);
    return -1;
}

static void warm_usage(const char *prog) {
    fprintf(stderr, "usage: %s --kernel ELF --disk FILE --baseline PROBE --json OUT [--cpus A,B]\n", prog);
}

int main(int argc, char **argv) {
#ifdef ALIENOS_TEST_WARM_FAULTS
    if (argc == 2 && strcmp(argv[1], "--test-com1-checkpoint") == 0)
        return com1_checkpoint_boundary_test();
#endif
    const char *kernel_path = NULL, *disk_path = NULL, *baseline_path = NULL, *json_path = NULL;
    int cpu_a = 32, cpu_b = 33, cpus_seen = 0;
    for (int i = 1; i < argc; ++i) {
        const char *arg = argv[i];
        if (i + 1 >= argc || !boot_path_arg_valid(argv[i + 1])) {
            warm_usage(argv[0]);
            return 2;
        }
        const char *value = argv[++i];
        if (strcmp(arg, "--kernel") == 0 && !kernel_path) kernel_path = value;
        else if (strcmp(arg, "--disk") == 0 && !disk_path) disk_path = value;
        else if (strcmp(arg, "--baseline") == 0 && !baseline_path) baseline_path = value;
        else if (strcmp(arg, "--json") == 0 && !json_path) json_path = value;
        else if (strcmp(arg, "--cpus") == 0 && !cpus_seen && parse_cpu_pair(value, &cpu_a, &cpu_b))
            cpus_seen = 1;
        else {
            warm_usage(argv[0]);
            return 2;
        }
    }
    if (!kernel_path || !disk_path || !baseline_path || !json_path) {
        warm_usage(argv[0]);
        return 2;
    }
    if (report_aliases_input(json_path, disk_path) || report_aliases_input(json_path, kernel_path) ||
        report_aliases_input(json_path, baseline_path)) {
        fprintf(stderr, "warm_kvm_bench: report path aliases a benchmark input\n");
        return 1;
    }

    ElfImage elf = {0};
    if (elf64_load_image(kernel_path, GUEST_RAM_SIZE, &elf) != 0) {
        fprintf(stderr, "warm_kvm_bench: failed to load ELF '%s'\n", kernel_path);
        return 1;
    }
    if (elf.rw_segments != 1u || !boot_hybrid_span_valid(elf.rw_start, elf.rw_end)) {
        fprintf(stderr, "warm_kvm_bench: hybrid reset requires one interior writable PT_LOAD\n");
        elf64_image_destroy(&elf);
        return 1;
    }
    int chosen_cpus[2] = {-1, -1}, fallback = 0;
    if (pin_cpus(cpu_a, cpu_b, chosen_cpus, &fallback) != 0) {
        fprintf(stderr, "[SKIP] warm_kvm_bench: failed to pin 2 CPUs\n");
        elf64_image_destroy(&elf);
        return EXIT_NO_KVM;
    }
    DiskClean dc;
    if (disk_load_clean(disk_path, &dc) != 0) {
        fprintf(stderr, "warm_kvm_bench: failed to load disk '%s'\n", disk_path);
        elf64_image_destroy(&elf);
        return 1;
    }
    WarmMsrs msr_plan;
    int mrc = msr_plan_discover(&elf, disk_path, &msr_plan);
    if (mrc != 0) {
        free(dc.bytes);
        elf64_image_destroy(&elf);
        return mrc;
    }

    BenchArm cold_ban = {0}, cold_ps = {0};
    BenchArm full_ban = {0}, full_ps = {0};
    BenchArm dpvh_ban = {0}, dpvh_ps = {0};
    BenchArm dpre_ban = {0}, dpre_ps = {0};
    BenchArm drdy_rst = {0}, drdy_ps = {0};
    BenchArm l_spawn = {0}, l_fork = {0}, l_unshare = {0};

    WitnessCounters wc;
    memset(&wc, 0, sizeof wc);

    uint64_t dirty_pvh_sum = 0, dirty_pre_sum = 0, dirty_rdy_sum = 0;
    uint32_t dirty_pvh_max = 0, dirty_pre_max = 0, dirty_rdy_max = 0;
    uint32_t exits_pre_ban = 0, exits_pre_ps = 0, exits_rdy_ps = 0;
    int pv_cpuid_masked_all = 1, disk_ro_all = 1;
    char sha_pvh_hex[65] = "", sha_pre_hex[65] = "", sha_rdy_hex[65] = "";
    char vcpu_pvh_hex[65] = "", vcpu_pre_hex[65] = "", vcpu_rdy_hex[65] = "";

    /* 1. Cold KVM boot (31 rounds + 1 warmup) */
    cold_ban.ok = cold_ps.ok = 1;
    for (size_t r = 0; r < BENCH_WARMUP + BENCH_RUNS; ++r) {
        KvmVm vm;
        uint64_t t0 = monotonic_ns();
        int crc = vm_create(&vm, &elf, disk_path, 0);
        if (crc != 0) { free(dc.bytes); elf64_image_destroy(&elf); return crc; }
        pv_cpuid_masked_all &= vm.pv_cpuid_masked;
        disk_ro_all &= vm.disk_readonly_verified;
        com1_init_stage(&vm.com1, ST_BANNER, 0, 0, vm.packed_tx_negotiated);
        if (vm_run_until(&vm, 0) != 0) { vm_destroy(&vm); free(dc.bytes); elf64_image_destroy(&elf); return 1; }
        if (r >= BENCH_WARMUP) {
            cold_ban.samples[r - BENCH_WARMUP] = vm.com1.t_banner - t0;
            cold_ps.samples[r - BENCH_WARMUP] = vm.com1.t_ps - t0;
        }
        vm_destroy(&vm);
    }

    /* 2. Full-8MiB memset warm PVH reset (baseline) */
    {
        KvmVm vm;
        VmSnapshot snap;
        int crc = vm_create(&vm, &elf, disk_path, 0);
        if (crc != 0) return crc;
        if (snapshot_capture(&vm, &msr_plan, !fallback, &snap) != 0) return 1;
        full_ban.ok = full_ps.ok = 1;
        for (size_t r = 0; r < BENCH_WARMUP + BENCH_RUNS; ++r) {
            uint64_t t0 = monotonic_ns();
            if (snapshot_restore_full_memset(&vm, &elf, &snap) != 0) return 1;
            com1_resume_stage(&vm.com1, &snap, ST_BANNER, 0);
            if (vm_run_until(&vm, 0) != 0) return 1;
            if (r >= BENCH_WARMUP) {
                full_ban.samples[r - BENCH_WARMUP] = vm.com1.t_banner - t0;
                full_ps.samples[r - BENCH_WARMUP] = vm.com1.t_ps - t0;
            }
            vblk_wr64(vm.ram + WARM_RAM_CANARY_ADDR, UINT64_C(0xfedcba9876543210));
            vm_mark_host_dirty(&vm, WARM_RAM_CANARY_ADDR, sizeof(uint64_t));
        }
        snapshot_destroy(&snap);
        vm_destroy(&vm);
    }

    /* 3. Hybrid RW-segment full copy + KVM_MEM_LOG_DIRTY_PAGES PVH reset */
    {
        KvmVm vm;
        VmSnapshot snap;
        int crc = vm_create(&vm, &elf, disk_path, 2);
        if (crc != 0) return crc;
        if (snapshot_capture(&vm, &msr_plan, !fallback, &snap) != 0) return 1;
        pv_cpuid_masked_all &= vm.pv_cpuid_masked;
        disk_ro_all &= vm.disk_readonly_verified;
        sha256_hex(snap.clean_sha256, sha_pvh_hex);
        sha256_hex(snap.clean_vcpu_sha256, vcpu_pvh_hex);
        dpvh_ban.ok = dpvh_ps.ok = 1;
        uint64_t last_canary = 0u;
        for (size_t r = 0; r < BENCH_WARMUP + BENCH_RUNS; ++r) {
            uint32_t nd = 0u;
            uint64_t t0 = monotonic_ns();
            if (snapshot_restore_dirty(&vm, &snap, &nd) != 0) return 1;
            com1_resume_stage(&vm.com1, &snap, ST_BANNER, 1);
            if (vm_run_until(&vm, 0) != 0) return 1;
            if (r >= BENCH_WARMUP) {
                dpvh_ban.samples[r - BENCH_WARMUP] = vm.com1.t_banner - t0;
                dpvh_ps.samples[r - BENCH_WARMUP] = vm.com1.t_ps - t0;
                dirty_pvh_sum += nd;
                if (nd > dirty_pvh_max) dirty_pvh_max = nd;
            }
            last_canary = UINT64_C(0xdeadbeefcafebabe) ^ (uint64_t)r;
            vblk_wr64(vm.ram + WARM_RAM_CANARY_ADDR, last_canary);
            vm_mark_host_dirty(&vm, WARM_RAM_CANARY_ADDR, sizeof(uint64_t));
        }
        if (run_witness_cycle(&vm, &snap, ST_BANNER, &dc, last_canary, &wc) != 0) return 1;
        snapshot_destroy(&snap);
        vm_destroy(&vm);
    }

    /* 4. Hybrid RW-segment full copy + KVM_MEM_LOG_DIRTY_PAGES Pre-Banner Snapshot Restore */
    {
        KvmVm vm;
        VmSnapshot snap;
        int crc = vm_create(&vm, &elf, disk_path, 2);
        if (crc != 0) return crc;
        pv_cpuid_masked_all &= vm.pv_cpuid_masked;
        disk_ro_all &= vm.disk_readonly_verified;
        com1_init_stage(&vm.com1, ST_BANNER, 0, 0, vm.packed_tx_negotiated);
        if (vm_run_until(&vm, 1) != 0 || snapshot_capture(&vm, &msr_plan, !fallback, &snap) != 0) return 1;
        sha256_hex(snap.clean_sha256, sha_pre_hex);
        sha256_hex(snap.clean_vcpu_sha256, vcpu_pre_hex);
        dpre_ban.ok = dpre_ps.ok = 1;
        uint64_t last_canary = 0u;
        for (size_t r = 0; r < BENCH_WARMUP + BENCH_RUNS; ++r) {
            uint32_t nd = 0u;
            uint64_t t0 = monotonic_ns();
            if (snapshot_restore_dirty(&vm, &snap, &nd) != 0) return 1;
            com1_resume_stage(&vm.com1, &snap, ST_BANNER, 1);
            if (vm_run_until(&vm, 0) != 0) return 1;
            if (r >= BENCH_WARMUP) {
                dpre_ban.samples[r - BENCH_WARMUP] = vm.com1.t_banner - t0;
                dpre_ps.samples[r - BENCH_WARMUP] = vm.com1.t_ps - t0;
                dirty_pre_sum += nd;
                if (nd > dirty_pre_max) dirty_pre_max = nd;
                exits_pre_ban = vm.com1.io_exits_to_banner;
                exits_pre_ps = vm.com1.io_exits_to_ps;
            }
            last_canary = UINT64_C(0x1122334455667788) ^ (uint64_t)r;
            vblk_wr64(vm.ram + WARM_RAM_CANARY_ADDR, last_canary);
            vm_mark_host_dirty(&vm, WARM_RAM_CANARY_ADDR, sizeof(uint64_t));
        }
        for (size_t v = 0; v < 5u; ++v) {
            if (run_witness_cycle(&vm, &snap, ST_BANNER, &dc, last_canary, &wc) != 0) return 1;
            last_canary = UINT64_C(0x9988776655443322) ^ (uint64_t)v;
            vblk_wr64(vm.ram + WARM_RAM_CANARY_ADDR, last_canary);
            vm_mark_host_dirty(&vm, WARM_RAM_CANARY_ADDR, sizeof(uint64_t));
        }
        snapshot_destroy(&snap);
        vm_destroy(&vm);
    }

    /* 5. Hybrid RW-segment full copy + KVM_MEM_LOG_DIRTY_PAGES Shell-Ready Snapshot Restore */
    {
        KvmVm vm;
        VmSnapshot snap;
        int crc = vm_create(&vm, &elf, disk_path, 2);
        if (crc != 0) return crc;
        pv_cpuid_masked_all &= vm.pv_cpuid_masked;
        disk_ro_all &= vm.disk_readonly_verified;
        com1_init_stage(&vm.com1, ST_BANNER, 0, 0, vm.packed_tx_negotiated);
        vm.com1.stop_at_ready = 1;
        if (vm_run_until(&vm, 0) != 0 || snapshot_capture(&vm, &msr_plan, !fallback, &snap) != 0) return 1;
        sha256_hex(snap.clean_sha256, sha_rdy_hex);
        sha256_hex(snap.clean_vcpu_sha256, vcpu_rdy_hex);
        drdy_rst.ok = drdy_ps.ok = 1;
        uint64_t last_canary = 0u;
        for (size_t r = 0; r < BENCH_WARMUP + BENCH_RUNS; ++r) {
            uint32_t nd = 0u;
            uint64_t t0 = monotonic_ns();
            if (snapshot_restore_dirty(&vm, &snap, &nd) != 0) return 1;
            uint64_t t_restored = monotonic_ns();
            com1_resume_stage(&vm.com1, &snap, ST_PS, 1);
            if (vm_run_until(&vm, 0) != 0) return 1;
            if (r >= BENCH_WARMUP) {
                drdy_rst.samples[r - BENCH_WARMUP] = t_restored - t0;
                drdy_ps.samples[r - BENCH_WARMUP] = vm.com1.t_ps - t0;
                dirty_rdy_sum += nd;
                if (nd > dirty_rdy_max) dirty_rdy_max = nd;
                exits_rdy_ps = vm.com1.io_exits_to_ps;
            }
            last_canary = UINT64_C(0xaa55aa55aa55aa55) ^ (uint64_t)r;
            vblk_wr64(vm.ram + WARM_RAM_CANARY_ADDR, last_canary);
            vm_mark_host_dirty(&vm, WARM_RAM_CANARY_ADDR, sizeof(uint64_t));
        }
        for (size_t v = 0; v < BENCH_RUNS; ++v) {
            if (run_witness_cycle(&vm, &snap, ST_PS, &dc, last_canary, &wc) != 0) return 1;
            last_canary = UINT64_C(0x55aa55aa55aa55aa) ^ (uint64_t)v;
            vblk_wr64(vm.ram + WARM_RAM_CANARY_ADDR, last_canary);
            vm_mark_host_dirty(&vm, WARM_RAM_CANARY_ADDR, sizeof(uint64_t));
        }
        snapshot_destroy(&snap);
        vm_destroy(&vm);
    }

    /* 6. Linux comparison baselines on the exact same pinned CPUs */
    l_spawn.ok = l_fork.ok = l_unshare.ok = 1;
    char *const spawn_argv[] = {(char *)(uintptr_t)baseline_path, NULL};
    for (size_t r = 0; r < BENCH_WARMUP + BENCH_RUNS; ++r) {
        uint64_t ns = 0;
        if (run_spawn_argv(baseline_path, spawn_argv, &ns) != 0) return 1;
        if (r >= BENCH_WARMUP) l_spawn.samples[r - BENCH_WARMUP] = ns;
        if (run_fork_exec(baseline_path, &ns) != 0) return 1;
        if (r >= BENCH_WARMUP) l_fork.samples[r - BENCH_WARMUP] = ns;
        if (l_unshare.ok) {
            int urc = run_unshare_cli(baseline_path, &ns);
            if (urc != 0) {
                if (r == 0) { l_unshare.ok = 0; snprintf(l_unshare.skip_reason, sizeof l_unshare.skip_reason, "unshare unavailable"); }
                else return 1;
            } else if (r >= BENCH_WARMUP) {
                l_unshare.samples[r - BENCH_WARMUP] = ns;
            }
        }
    }

    compute_stats(&cold_ban); compute_stats(&cold_ps);
    compute_stats(&full_ban); compute_stats(&full_ps);
    compute_stats(&dpvh_ban); compute_stats(&dpvh_ps);
    compute_stats(&dpre_ban); compute_stats(&dpre_ps);
    compute_stats(&drdy_rst); compute_stats(&drdy_ps);
    compute_stats(&l_spawn); compute_stats(&l_fork);
    if (l_unshare.ok) compute_stats(&l_unshare);

    char kernel_ver[64], cpu_model[128];
    int nested_virt = 0;
    read_public_kernel_version(kernel_ver);
    read_cpu_info(cpu_model, &nested_virt);
    for (char *p = kernel_ver; *p; ++p) {
        if (*p == '"' || *p == '\\' || (unsigned char)*p < 0x20u) *p = '_';
    }
    for (char *p = cpu_model; *p; ++p) {
        if (*p == '"' || *p == '\\' || (unsigned char)*p < 0x20u) *p = '_';
    }

    if (elf.rw_segments != 1u || elf.rw_end <= elf.rw_start || elf.rw_end > GUEST_RAM_SIZE) {
        fprintf(stderr, "warm_kvm_bench: invalid ELF RW bounds [%" PRIu64 ", %" PRIu64 ")\n",
                elf.rw_start, elf.rw_end);
        free(dc.bytes);
        elf64_image_destroy(&elf);
        return 1;
    }
    uint64_t hot_rw_bytes = elf.rw_end - elf.rw_start;
    uint64_t guard_bytes = GUEST_RAM_SIZE - hot_rw_bytes;
    double guard_mib = (double)guard_bytes / (1024.0 * 1024.0);
    int guest_clean = (wc.guest_ps_mem_verified == wc.sha_total &&
                       wc.guest_ps_mem_verified > 0u && wc.guest_ps_mem_failures == 0u);
    int vcpu_snaps_distinct = (strcmp(vcpu_pre_hex, vcpu_rdy_hex) != 0);
    int witness_all_ok = (wc.sha_total > 0u &&
                          wc.sha_verified == wc.sha_total &&
                          wc.vcpu_state_verified == wc.sha_total &&
                          wc.disk_verified == wc.sha_total &&
                          wc.pre_restore_secret_seen == wc.sha_total &&
                          wc.pre_restore_ram_dirty_seen == wc.sha_total &&
                          wc.pre_restore_canary_seen == wc.sha_total &&
                          wc.byte_mismatches_total == 0u &&
                          wc.vcpu_state_mismatches == 0u &&
                          wc.disk_mismatches == 0u &&
                          wc.secret_canary_leaks == 0u &&
                          msr_plan.nmsrs >= WARM_REQUIRED_MSRS &&
                          guest_clean && pv_cpuid_masked_all && disk_ro_all &&
                          vcpu_snaps_distinct);

    if (!witness_all_ok) {
        fprintf(stderr, "warm_kvm_bench: FAIL: one or more isolation witness invariants did not hold\n");
        return 1;
    }
    char *tmp_path = NULL;
    if (asprintf(&tmp_path, "%s.tmp.XXXXXX", json_path) < 0) return 1;
    int fd = mkostemp(tmp_path, O_CLOEXEC);
    FILE *f = fd >= 0 ? fdopen(fd, "w") : NULL;
    if (!f) {
        perror("warm_kvm_bench: open temporary report");
        if (fd >= 0) { close(fd); unlink(tmp_path); }
        free(tmp_path);
        return 1;
    }
    fprintf(f,
            "{\n"
            "  \"schema\": \"alien-os-warm-kvm-bench/2\",\n"
            "  \"runs\": %u,\n"
            "  \"warmup\": %u,\n"
            "  \"percentile_method\": \"nearest-rank\",\n"
            "  \"units\": \"ns\",\n"
            "  \"clock\": \"CLOCK_MONOTONIC_RAW\",\n"
            "  \"meta\": {\n"
            "    \"kernel\": \"%s\",\n"
            "    \"cpu_model\": \"%s\",\n"
            "    \"nested_virtualization\": %s,\n"
            "    \"pinned_requested_cpus\": %s,\n"
            "    \"cpu_set\": [%d, %d],\n"
            "    \"cpu_set_fallback\": %s,\n"
            "    \"irqchip\": \"none (no KVM_CREATE_IRQCHIP; no in-kernel LAPIC/PIT)\",\n"
            "    \"guest_ram_bytes\": %" PRIu64 ",\n"
            "    \"guest_pages_total\": %" PRIu64 ",\n"
            "    \"serial_transport\": \"pvh-packed-com1\",\n"
            "    \"elf_rw_start\": %" PRIu64 ",\n"
            "    \"elf_rw_end\": %" PRIu64 ",\n"
            "    \"elf_rw_bytes\": %" PRIu64 ",\n"
            "    \"dirty_logged_guard_bytes\": %" PRIu64 ",\n"
            "    \"dirty_pages_pvh_mean\": %.1f,\n"
            "    \"dirty_pages_pvh_max\": %u,\n"
            "    \"dirty_pages_pre_banner_mean\": %.1f,\n"
            "    \"dirty_pages_pre_banner_max\": %u,\n"
            "    \"dirty_pages_ready_mean\": %.1f,\n"
            "    \"dirty_pages_ready_max\": %u,\n"
            "    \"io_exits_pre_banner_to_banner\": %u,\n"
            "    \"io_exits_pre_banner_to_ps\": %u,\n"
            "    \"io_exits_ready_to_ps\": %u\n"
            "  },\n"
            "  \"isolation_witness\": {\n"
            "    \"workload\": \"spawn secret + send 0 0 SECRET_CANARY_LEAK_TEST + blk-write 0 leak + guest guard-page writes + host canary\",\n"
            "    \"restore_mode\": \"hybrid 3-slot: full copy of ELF RW segment (%" PRIu64 " B) + KVM_MEM_LOG_DIRTY_PAGES selective restore on remaining %" PRIu64 " B (%.2f MiB) + host DMA/canary bitmap\",\n"
            "    \"vcpu_restore\": \"full (sregs, regs, vcpu_events, debugregs, xsave, xcrs, mp_state, TSC offset, %u msrs via KVM_GET_MSR_INDEX_LIST, virtio, com1; no irqchip)\",\n"
            "    \"pv_cpuid_masked\": %s,\n"
            "    \"msrs_restored_count\": %u,\n"
            "    \"msrs_required_count\": %u,\n"
            "    \"pvh_snapshot_sha256\": \"%s\",\n"
            "    \"pre_banner_snapshot_sha256\": \"%s\",\n"
            "    \"ready_snapshot_sha256\": \"%s\",\n"
            "    \"pvh_vcpu_sha256\": \"%s\",\n"
            "    \"pre_banner_vcpu_sha256\": \"%s\",\n"
            "    \"ready_vcpu_sha256\": \"%s\",\n"
            "    \"pre_banner_vs_ready_vcpu_distinct\": %s,\n"
            "    \"snapshot_note\": \"banner emission is register/COM1-I/O driven so pre_banner and ready differ in vCPU state (RIP/regs) while 8 MiB RAM may remain identical\",\n"
            "    \"disk_sha256\": \"%s\",\n"
            "    \"disk_readonly\": %s,\n"
            "    \"disk_verified_rounds\": %u,\n"
            "    \"disk_mismatches_total\": %" PRIu64 ",\n"
            "    \"pre_restore_secret_seen\": %u,\n"
            "    \"pre_restore_ram_dirty_seen\": %u,\n"
            "    \"pre_restore_canary_seen\": %u,\n"
            "    \"sha256_verified_rounds\": %u,\n"
            "    \"sha256_total_rounds\": %u,\n"
            "    \"byte_mismatches_total\": %" PRIu64 ",\n"
            "    \"secret_canary_leaks\": %" PRIu64 ",\n"
            "    \"vcpu_state_verified_rounds\": %u,\n"
            "    \"vcpu_state_mismatches_total\": %" PRIu64 ",\n"
            "    \"guest_ps_and_mem_verified_rounds\": %u,\n"
            "    \"guest_ps_and_mem_clean\": %s\n"
            "  },\n"
            "  \"results\": {\n",
            BENCH_RUNS, BENCH_WARMUP, kernel_ver, cpu_model,
            nested_virt ? "true" : "false", !fallback ? "true" : "false",
            chosen_cpus[0], chosen_cpus[1], fallback ? "true" : "false",
            GUEST_RAM_SIZE, GUEST_NUM_PAGES, elf.rw_start, elf.rw_end, hot_rw_bytes, guard_bytes,
            (double)dirty_pvh_sum / (double)BENCH_RUNS, dirty_pvh_max,
            (double)dirty_pre_sum / (double)BENCH_RUNS, dirty_pre_max,
            (double)dirty_rdy_sum / (double)BENCH_RUNS, dirty_rdy_max,
            exits_pre_ban, exits_pre_ps, exits_rdy_ps,
            hot_rw_bytes, guard_bytes, guard_mib,
            msr_plan.nmsrs,
            pv_cpuid_masked_all ? "true" : "false",
            msr_plan.nmsrs, WARM_REQUIRED_MSRS,
            sha_pvh_hex, sha_pre_hex, sha_rdy_hex,
            vcpu_pvh_hex, vcpu_pre_hex, vcpu_rdy_hex,
            vcpu_snaps_distinct ? "true" : "false",
            dc.sha256_hex, disk_ro_all ? "true" : "false",
            wc.disk_verified, wc.disk_mismatches,
            wc.pre_restore_secret_seen, wc.pre_restore_ram_dirty_seen, wc.pre_restore_canary_seen,
            wc.sha_verified, wc.sha_total, wc.byte_mismatches_total, wc.secret_canary_leaks,
            wc.vcpu_state_verified, wc.vcpu_state_mismatches,
            wc.guest_ps_mem_verified, guest_clean ? "true" : "false");
    write_arm_json(f, "cold_kvm_banner", "host-open-to-banner", &cold_ban, 1);
    write_arm_json(f, "cold_kvm_ps", "host-open-to-ps", &cold_ps, 1);
    write_arm_json(f, "warm_full_memset_pvh_banner", "full-8MiB-memset-to-banner", &full_ban, 1);
    write_arm_json(f, "warm_full_memset_pvh_ps", "full-8MiB-memset-to-ps", &full_ps, 1);
    write_arm_json(f, "warm_dirty_pvh_banner", "hybrid-rw-plus-dirty-pvh-to-banner", &dpvh_ban, 1);
    write_arm_json(f, "warm_dirty_pvh_ps", "hybrid-rw-plus-dirty-pvh-to-ps", &dpvh_ps, 1);
    write_arm_json(f, "warm_dirty_pre_banner_banner", "hybrid-rw-plus-dirty-snapshot-to-banner", &dpre_ban, 1);
    write_arm_json(f, "warm_dirty_pre_banner_ps", "hybrid-rw-plus-dirty-snapshot-to-ps", &dpre_ps, 1);
    write_arm_json(f, "warm_dirty_ready_reset", "hybrid-rw-plus-dirty-snapshot-to-ready", &drdy_rst, 1);
    write_arm_json(f, "warm_dirty_ready_ps", "hybrid-rw-plus-dirty-snapshot-ready-to-ps", &drdy_ps, 1);
    write_arm_json(f, "linux_posix_spawn", "spawn-to-ready", &l_spawn, 1);
    write_arm_json(f, "linux_fork_exec", "fork-to-ready", &l_fork, 1);
    write_arm_json(f, "linux_unshare_user_mnt_pid", "unshare-launch-to-ready", &l_unshare, 0);
    fprintf(f, "  }\n}\n");
    int report_rc = finish_report(f, tmp_path, json_path, disk_path, kernel_path, baseline_path);
    free(tmp_path);
    if (report_rc != 0) {
        fprintf(stderr, "warm_kvm_bench: cannot publish benchmark report\n");
        return 1;
    }

    printf("AlienOS Warm KVM Reset Benchmark (%u runs, CPUs %d,%d%s, %u MSRs, %s):\n",
           (unsigned)BENCH_RUNS, chosen_cpus[0], chosen_cpus[1],
           fallback ? " fallback" : " pinned", msr_plan.nmsrs,
           pv_cpuid_masked_all ? "PV-CPUID masked" : "PV-CPUID UNMASKED");
    printf("  cold_kvm_banner              median=%7.1f us  p95=%7.1f us\n", cold_ban.median_ns / 1e3, cold_ban.p95_ns / 1e3);
    printf("  cold_kvm_ps                  median=%7.1f us  p95=%7.1f us\n", cold_ps.median_ns / 1e3, cold_ps.p95_ns / 1e3);
    printf("  warm_full_memset_pvh_banner  median=%7.1f us  p95=%7.1f us\n", full_ban.median_ns / 1e3, full_ban.p95_ns / 1e3);
    printf("  warm_full_memset_pvh_ps      median=%7.1f us  p95=%7.1f us\n", full_ps.median_ns / 1e3, full_ps.p95_ns / 1e3);
    printf("  warm_dirty_pvh_banner        median=%7.1f us  p95=%7.1f us  (restored=%.1f/2048 pgs)\n",
           dpvh_ban.median_ns / 1e3, dpvh_ban.p95_ns / 1e3, (double)dirty_pvh_sum / (double)BENCH_RUNS);
    printf("  warm_dirty_pvh_ps            median=%7.1f us  p95=%7.1f us\n", dpvh_ps.median_ns / 1e3, dpvh_ps.p95_ns / 1e3);
    printf("  warm_dirty_pre_banner_banner median=%7.1f us  p95=%7.1f us  (restored=%.1f/2048 pgs, io=%u)\n",
           dpre_ban.median_ns / 1e3, dpre_ban.p95_ns / 1e3, (double)dirty_pre_sum / (double)BENCH_RUNS, exits_pre_ban);
    printf("  warm_dirty_pre_banner_ps     median=%7.1f us  p95=%7.1f us  (io=%u)\n",
           dpre_ps.median_ns / 1e3, dpre_ps.p95_ns / 1e3, exits_pre_ps);
    printf("  warm_dirty_ready_reset       median=%7.1f us  p95=%7.1f us  (restored=%.1f/2048 pgs)\n",
           drdy_rst.median_ns / 1e3, drdy_rst.p95_ns / 1e3, (double)dirty_rdy_sum / (double)BENCH_RUNS);
    printf("  warm_dirty_ready_ps          median=%7.1f us  p95=%7.1f us  (io=%u)\n",
           drdy_ps.median_ns / 1e3, drdy_ps.p95_ns / 1e3, exits_rdy_ps);
    printf("  linux_posix_spawn            median=%7.1f us  p95=%7.1f us\n", l_spawn.median_ns / 1e3, l_spawn.p95_ns / 1e3);
    printf("  linux_fork_exec              median=%7.1f us  p95=%7.1f us\n", l_fork.median_ns / 1e3, l_fork.p95_ns / 1e3);
    if (l_unshare.ok) {
        printf("  linux_unshare_user_mnt_pid   median=%7.1f us  p95=%7.1f us\n", l_unshare.median_ns / 1e3, l_unshare.p95_ns / 1e3);
    }
    printf("  ISOLATION WITNESS: %u/%u RAM SHA-256 + %u/%u vCPU/MSR + %u/%u disk SHA-256 + %u/%u/%u pre-dirty verified (mismatches=%" PRIu64 ", leaks=%" PRIu64 ")\n",
           wc.sha_verified, wc.sha_total, wc.vcpu_state_verified, wc.sha_total,
           wc.disk_verified, wc.sha_total, wc.pre_restore_secret_seen,
           wc.pre_restore_ram_dirty_seen, wc.pre_restore_canary_seen,
           wc.byte_mismatches_total + wc.vcpu_state_mismatches + wc.disk_mismatches, wc.secret_canary_leaks);
    free(dc.bytes);
    elf64_image_destroy(&elf);
    return 0;
}
