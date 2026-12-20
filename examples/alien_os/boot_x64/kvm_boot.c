/* Minimal /dev/kvm VMM for booting an AlienOS x86-64 ELF64 kernel.
 *
 * Single compilation unit with private host headers for VirtIO and benchmarks.
 * Intended for trusted guests only.
 *
 * Machine model:
 *   - 8 MiB guest physical RAM at [0x0, 0x800000)
 *   - Xen PVH boot ABI: entry at the ELF's XEN_ELFNOTE_PHYS32_ENTRY in flat
 *     32-bit protected mode (paging disabled; guest builds its own GDT, page
 *     tables, long mode, and TSS) with EBX = hvm_start_info (version 1, magic
 *     0x336ec578) at 0x6000 and its E820-style memory map at 0x6040
 *   - Polled 16550A COM1 UART at I/O ports 0x3f8..0x3ff (supports count > 1
 *     such as rep outsb)
 *   - ACPI PM1a shutdown via outw 0x2000 to I/O port 0x604
 *   - Modern VirtIO-MMIO v2 block device in 512-byte slot 0 of 0xfeb00000 (VERSION_1
 *     only, split queue 0 max size 8, 512/4096-byte IN/OUT with strict DMA & LBA
 *     checks, auto-creating 1 MiB disk if empty, fdatasync on writes). The other
 *     slots of the 4 KiB aperture are empty windows or a non-block decoy, and every
 *     write to them, or to the device before its ID registers are read, is fatal.
 *
 * CLI:
 *   kvm_boot --kernel ELF --disk FILE
 *            [--script FILE |
 *             --bench-boot --baseline PATH --json PATH |
 *             {--bench|--bench-warm} [--baseline PATH] --json PATH |
 *             --bench-user --json PATH (under taskset -c 12-15, disk read-only)]
 *            [--blk-slot N] [--blk-legacy-used] [--blk-stall] [--no-start-info]
 *            [--nosmap] [--noumip] [--timeout SEC] [--kvm-dev PATH]
 *   Exit 2 with Usage: on any malformed, repeated or conflicting option. Exit 77
 *   when opening the KVM device (default /dev/kvm) fails with ENOENT, ENODEV,
 *   EACCES or EPERM, when it is not a KVM device (ENOTTY/EINVAL from
 *   KVM_GET_API_VERSION), or when a benchmark's CPU affinity requirement is not
 *   met. The kernel ELF, script and disk are opened (O_NONBLOCK, regular files
 *   only) and validated before the KVM device, so a rejected input exits 1, never
 *   77. Other API and ioctl failures exit 1. The quirk options are interactive or
 *   script-only: move the block device to slot N, omit the status byte from
 *   used.len, never complete requests (and require a guest reset before shutdown),
 *   enter with EBX=0, or mask CPUID.7.0 SMAP / UMIP from the vCPU (live checks of
 *   the guest's own CPUID gate). --timeout bounds a --script run (default 120 s):
 *   a guest that has not shut down by then is stopped and the VMM exits 1.
 */
#define _GNU_SOURCE
#include "boot_bench_protocol.h"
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
#include <termios.h>
#include <time.h>
#include <unistd.h>

#include "kvm_boot_virtio.h"

#define GUEST_RAM_SIZE (UINT64_C(8) * UINT64_C(1024) * UINT64_C(1024)) /* 8 MiB */
#define GUEST_PAGE_SIZE UINT64_C(4096)
#define GUEST_PAGES (GUEST_RAM_SIZE / GUEST_PAGE_SIZE)
#define DIRTY_WORDS (GUEST_PAGES / 64u)
#define COM1_BASE 0x3f8u
#define COM1_END 0x3ffu
#define ACPI_PORT 0x604u
#define ACPI_SHUTDOWN_VAL UINT16_C(0x2000)
#define EXIT_NO_KVM 77

#define BOOT_BANNER_STR "AlienOS x86-64 blk=ok\nos> "
#define BOOT_BANNER_LEN 26u
#define BOOT_PS_CMD_STR "ps\n"
#define BOOT_PS_CMD_LEN 3u
#define BOOT_PS_REPLY_STR "ps active=0\nos> "
#define BOOT_PS_REPLY_LEN 16u
#define BOOT_HALT_CMD_STR "halt\n"
#define BOOT_HALT_CMD_LEN 5u

#define EOF_LSR_POLL_LIMIT 64u
#define IDLE_LSR_POLL_BEFORE_SLEEP 4u

#define PVH_START_MAGIC UINT32_C(0x336ec578)
#define PVH_INFO_ADDR UINT64_C(0x6000)
/* One guest page holds the PVH tables and command line, with a single first-touch fault. */
#define PVH_MEMMAP_ADDR UINT64_C(0x6040)
#define PVH_CMDLINE_ADDR UINT64_C(0x6080)
#define PVH_LOW_END UINT64_C(0x7000) /* [0x6000, 0x7000) must stay clear of PT_LOAD. */

/* Xen PVH boot ABI, version 1 (xen/include/public/arch-x86/hvm/start_info.h). */
struct hvm_start_info {
    uint32_t magic, version, flags, nr_modules;
    uint64_t modlist_paddr, cmdline_paddr, rsdp_paddr, memmap_paddr;
    uint32_t memmap_entries, reserved;
};
struct hvm_memmap_table_entry {
    uint64_t addr, size;
    uint32_t type, reserved;
};
_Static_assert(sizeof(struct hvm_start_info) == 56, "PVH start_info v1 layout");
_Static_assert(sizeof(struct hvm_memmap_table_entry) == 24, "PVH memmap entry layout");
_Static_assert(PVH_INFO_ADDR + sizeof(struct hvm_start_info) <= PVH_MEMMAP_ADDR &&
                   PVH_MEMMAP_ADDR + 2u * sizeof(struct hvm_memmap_table_entry) <= PVH_CMDLINE_ADDR &&
                   PVH_CMDLINE_ADDR + sizeof(ALIENOS_KVM_BENCH_CMDLINE) <= PVH_LOW_END - sizeof(uint64_t),
               "PVH boot data fits before the warm reset canary");

/* Test-only deviations from the default device model and boot ABI. */
typedef struct {
    unsigned blk_slot;
    int legacy_used_len;
    int blk_stall;
    int no_start_info;
    int mask_smap; /* clear CPUID.(EAX=7,ECX=0):EBX.SMAP[20] in the vCPU CPUID */
    int mask_umip; /* clear CPUID.(EAX=7,ECX=0):ECX.UMIP[2] in the vCPU CPUID */
} VmQuirks;

#define SCRIPT_TIMEOUT_DEFAULT 120
#define SCRIPT_TIMEOUT_MAX 3600

static volatile sig_atomic_t g_stop_signal = 0;
static const char *g_kvm_dev = "/dev/kvm"; /* --kvm-dev: lets tests prove validation precedes KVM */
/* kvm_run of the live vCPU (single-threaded VMM). A stop signal (the --script SIGALRM watchdog, or SIGINT/SIGTERM
 * interactively) that lands after vm_run_until's g_stop_signal check but before the KVM_RUN syscall is consumed by
 * this handler first, so KVM_RUN would otherwise enter the guest with no signal pending and a guest that never
 * exits again (the watchdog's spinning fixture) would run unbounded. immediate_exit makes that KVM_RUN return
 * EINTR at once, as kvm_smp_net's vm_finish does for its vCPUs. */
static struct kvm_run *g_stop_run = NULL;

static void on_stop_signal(int sig) {
    g_stop_signal = sig;
    struct kvm_run *run = __atomic_load_n(&g_stop_run, __ATOMIC_ACQUIRE);
    if (run != NULL) __atomic_store_n(&run->immediate_exit, 1, __ATOMIC_RELEASE);
}

static uint64_t monotonic_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC_RAW, &ts) != 0) abort();
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

static int write_all_fd(int fd, const uint8_t *buf, size_t len) {
    size_t done = 0;
    while (done < len) {
        ssize_t n = write(fd, buf + done, len - done);
        if (n < 0) {
            if (errno == EINTR && g_stop_signal == 0) continue;
            return -1;
        }
        if (n == 0) return -1;
        done += (size_t)n;
    }
    return 0;
}

#include "kvm_boot_elf.h"
#include "kvm_boot_policy.h"

/* Publishes hvm_start_info v1 and a RAM plus virtio-MMIO memory map for the PVH entry. */
static uint64_t pvh_write_start_info(uint8_t *ram, uint64_t ram_size, const char *cmdline) {
    struct hvm_memmap_table_entry map[2];
    memset(map, 0, sizeof map);
    map[0].addr = 0u;
    map[0].size = ram_size;
    map[0].type = 1u; /* E820 RAM */
    map[1].addr = VBLK_MMIO_BASE;
    map[1].size = VBLK_MMIO_SIZE;
    map[1].type = 2u; /* E820 reserved */
    struct hvm_start_info si;
    memset(&si, 0, sizeof si);
    si.magic = PVH_START_MAGIC;
    si.version = 1u;
    si.memmap_paddr = PVH_MEMMAP_ADDR;
    si.memmap_entries = 2u;
    if (cmdline) {
        si.cmdline_paddr = PVH_CMDLINE_ADDR;
        memcpy(ram + si.cmdline_paddr, cmdline, strlen(cmdline) + 1u);
    }
    memcpy(ram + PVH_MEMMAP_ADDR, map, sizeof map);
    memcpy(ram + PVH_INFO_ADDR, &si, sizeof si);
    return PVH_INFO_ADDR;
}

/* ---- Polled 16550A COM1 UART (0x3f8..0x3ff) ---- */
typedef enum {
    COM1_MODE_INTERACTIVE = 0,
    COM1_MODE_SCRIPT = 1,
    COM1_MODE_BENCH = 2
} Com1Mode;

typedef enum {
    BENCH_STAGE_BANNER = 0,
    BENCH_STAGE_PS,
    BENCH_STAGE_HALT
} BenchStage;

static const struct {
    const char *name;
    const char *reply;
    size_t len;
} bench_replies[] = {
    [BENCH_STAGE_BANNER] = {"banner", BOOT_BANNER_STR, BOOT_BANNER_LEN},
    [BENCH_STAGE_PS] = {"ps", BOOT_PS_REPLY_STR, BOOT_PS_REPLY_LEN},
    [BENCH_STAGE_HALT] = {"halt", NULL, 0u},
};

/* Optional per-VM serial plan, starting with a banner and terminated by a
 * command-less, empty shutdown step that rejects further output. */
typedef struct {
    const char *name;
    const char *cmd;
    const char *reply;
    size_t reply_len;
    uint64_t *sample_ns; /* NULL for untimed exchanges. */
} BenchExchange;

typedef enum {
    COM1_RES_OK = 0,
    COM1_RES_EOF_BEFORE_HALT = 1,
    COM1_RES_BENCH_MISMATCH = 2,
    COM1_RES_IO_ERR = 3,
    COM1_RES_SIGNAL = 4
} Com1Result;

typedef struct {
    Com1Mode mode;
    uint8_t dll;
    uint8_t dlm;
    uint8_t ier;
    uint8_t fcr;
    uint8_t lcr;
    uint8_t mcr;
    uint8_t scr;

    /* RX stream for script / interactive / bench. */
    const uint8_t *script_buf;
    size_t script_len;
    size_t script_pos;

    uint8_t rx_buf[4096];
    size_t rx_head;
    size_t rx_tail;
    int rx_eof;

    uint32_t eof_lsr_polls;
    uint32_t idle_lsr_polls;

    int packed_tx; /* Opt-in PVH packed COM1, not a hardware UART mode. */
    /* Warm rounds attach their own command plan after the timing markers. */
    int hold_after_ps;
    BenchStage bench_stage;
    const BenchExchange *bench_exchange;
    uint64_t t_exchange;
    char cap_buf[256];
    size_t cap_len;
    uint64_t t_banner;
    uint64_t t_ps;
    char bench_err[256];
} Com1;

static void com1_init(Com1 *u, Com1Mode mode, const uint8_t *script_buf, size_t script_len) {
    memset(u, 0, sizeof *u);
    u->mode = mode;
    u->script_buf = script_buf;
    u->script_len = script_len;
    if (mode == COM1_MODE_SCRIPT && script_len == 0) u->rx_eof = 1;
}

static int com1_queue_rx(Com1 *u, const char *s, size_t n) {
    if (u->rx_head == u->rx_tail) {
        u->rx_head = 0;
        u->rx_tail = 0;
    } else if (u->rx_head > 0 && sizeof(u->rx_buf) - u->rx_tail < n) {
        size_t avail = u->rx_tail - u->rx_head;
        memmove(u->rx_buf, u->rx_buf + u->rx_head, avail);
        u->rx_head = 0;
        u->rx_tail = avail;
    }
    if (n > sizeof(u->rx_buf) - u->rx_tail) return -1;
    memcpy(u->rx_buf + u->rx_tail, s, n);
    u->rx_tail += n;
    return 0;
}

static size_t com1_rx_avail(const Com1 *u) {
    if (u->mode == COM1_MODE_SCRIPT) return u->script_len - u->script_pos;
    return u->rx_tail - u->rx_head;
}

static int com1_pop_rx(Com1 *u, uint8_t *out) {
    if (u->mode == COM1_MODE_SCRIPT) {
        if (u->script_pos >= u->script_len) return 0;
        *out = u->script_buf[u->script_pos++];
        if (u->script_pos >= u->script_len) u->rx_eof = 1;
        return 1;
    }
    if (u->rx_head >= u->rx_tail) return 0;
    *out = u->rx_buf[u->rx_head++];
    if (u->rx_head == u->rx_tail) {
        u->rx_head = 0;
        u->rx_tail = 0;
        if (u->mode == COM1_MODE_BENCH && u->bench_stage == BENCH_STAGE_HALT) u->rx_eof = 1;
    }
    return 1;
}

static Com1Result com1_poll_stdin(Com1 *u, int timeout_ms) {
    if (u->mode != COM1_MODE_INTERACTIVE || u->rx_eof || com1_rx_avail(u) > 0) return COM1_RES_OK;

    struct pollfd pfd;
    pfd.fd = STDIN_FILENO;
    pfd.events = POLLIN;
    pfd.revents = 0;

    int rc;
    do {
        if (g_stop_signal != 0) return COM1_RES_SIGNAL;
        rc = poll(&pfd, 1u, timeout_ms);
    } while (rc < 0 && errno == EINTR);
    if (g_stop_signal != 0) return COM1_RES_SIGNAL;
    if (rc < 0) return COM1_RES_IO_ERR;
    if (rc == 0) return COM1_RES_OK;

    if ((pfd.revents & (POLLIN | POLLHUP)) != 0) {
        if (u->rx_head == u->rx_tail) {
            u->rx_head = 0;
            u->rx_tail = 0;
        }
        size_t space = sizeof(u->rx_buf) - u->rx_tail;
        if (space == 0) return COM1_RES_OK;
        ssize_t n;
        do {
            if (g_stop_signal != 0) return COM1_RES_SIGNAL;
            n = read(STDIN_FILENO, u->rx_buf + u->rx_tail, space);
        } while (n < 0 && errno == EINTR);
        if (n > 0) {
            u->rx_tail += (size_t)n;
            u->idle_lsr_polls = 0;
            u->eof_lsr_polls = 0;
        } else if (n == 0) {
            u->rx_eof = 1;
        } else if (errno != EAGAIN && errno != EWOULDBLOCK) {
            return COM1_RES_IO_ERR;
        }
    } else if ((pfd.revents & (POLLERR | POLLNVAL)) != 0) {
        u->rx_eof = 1;
    }
    return COM1_RES_OK;
}

/* Timestamp the two measurement markers before sending any follow-up command. */
static Com1Result com1_bench_advance(Com1 *u) {
    const char *cmd = BOOT_HALT_CMD_STR;
    size_t len = BOOT_HALT_CMD_LEN;
    BenchStage next = BENCH_STAGE_HALT;
    if (u->bench_stage == BENCH_STAGE_BANNER) {
        u->t_banner = monotonic_ns();
        next = BENCH_STAGE_PS;
        cmd = BOOT_PS_CMD_STR;
        len = BOOT_PS_CMD_LEN;
    } else if (u->bench_stage == BENCH_STAGE_PS) {
        u->t_ps = monotonic_ns();
        if (u->hold_after_ps) len = 0;
    }
    u->bench_stage = next;
    u->cap_len = 0;
    u->cap_buf[0] = '\0';
    u->idle_lsr_polls = 0;
    u->eof_lsr_polls = 0;
    return len == 0 || com1_queue_rx(u, cmd, len) == 0 ? COM1_RES_OK : COM1_RES_IO_ERR;
}

/* Record the completed reply before moving to the next command's timing window. */
static Com1Result com1_bench_exchange_advance(Com1 *u) {
    const BenchExchange *done = u->bench_exchange;
    if (done->sample_ns != NULL) {
        uint64_t end = monotonic_ns();
        if (end <= u->t_exchange) {
            snprintf(u->bench_err, sizeof u->bench_err, "invalid %s timestamps", done->name);
            return COM1_RES_BENCH_MISMATCH;
        }
        *done->sample_ns = end - u->t_exchange;
    }
    if (com1_rx_avail(u) != 0) {
        snprintf(u->bench_err, sizeof u->bench_err, "%s reply before consuming its command", done->name);
        return COM1_RES_BENCH_MISMATCH;
    }

    const BenchExchange *next = ++u->bench_exchange;
    u->cap_len = 0;
    u->cap_buf[0] = '\0';
    u->idle_lsr_polls = 0;
    u->eof_lsr_polls = 0;
    if (next->cmd == NULL) {
        u->bench_stage = BENCH_STAGE_HALT;
        u->rx_eof = 1;
        return COM1_RES_OK;
    }
    size_t len = strlen(next->cmd);
    if (next->sample_ns != NULL) u->t_exchange = monotonic_ns();
    return com1_queue_rx(u, next->cmd, len) == 0 ? COM1_RES_OK : COM1_RES_IO_ERR;
}

static Com1Result com1_bench_tx_byte(Com1 *u, uint8_t ch) {
    BenchStage stage = u->bench_stage;
    const BenchExchange *exchange = u->bench_exchange;
    if (exchange == NULL && stage == BENCH_STAGE_HALT && !u->hold_after_ps) return COM1_RES_OK;

    const char *want = exchange != NULL ? exchange->reply : bench_replies[stage].reply;
    size_t want_len = exchange != NULL ? exchange->reply_len : bench_replies[stage].len;
    if (u->cap_len < sizeof(u->cap_buf) - 1u) {
        u->cap_buf[u->cap_len] = (char)ch;
        u->cap_buf[u->cap_len + 1u] = '\0';
    }
    ++u->cap_len;

    if (u->cap_len > want_len || (char)ch != want[u->cap_len - 1u]) {
        snprintf(u->bench_err, sizeof u->bench_err,
                 "unexpected %s output at byte %zu (got %#04x, want %#04x, seen='%.*s')",
                 exchange != NULL ? exchange->name : bench_replies[stage].name,
                 u->cap_len - 1u, (unsigned)ch,
                 u->cap_len <= want_len ? (unsigned)(unsigned char)want[u->cap_len - 1u] : 0u,
                 (int)(u->cap_len < 64u ? u->cap_len : 64u), u->cap_buf);
        return COM1_RES_BENCH_MISMATCH;
    }
    if (u->cap_len != want_len) return COM1_RES_OK;
    return exchange != NULL ? com1_bench_exchange_advance(u) : com1_bench_advance(u);
}

static Com1Result com1_handle_io(Com1 *u, uint16_t port, uint8_t direction, uint8_t size,
                                 uint32_t count, uint8_t *data) {
    uint16_t reg = (uint16_t)(port - COM1_BASE);
    int dlab = (u->lcr & 0x80u) != 0u;

    if (direction == KVM_EXIT_IO_OUT) {
        u->eof_lsr_polls = 0;
        u->idle_lsr_polls = 0;
        if (reg == 0u && !dlab && (size == 1u || (u->packed_tx && (size == 2u || size == 4u)))) {
            size_t n = (size_t)count * size;
            if (u->mode == COM1_MODE_BENCH) {
                for (size_t i = 0; i < n; ++i) {
                    BenchStage prev_stage = u->bench_stage;
                    const BenchExchange *prev_ex = u->bench_exchange;
                    Com1Result r = com1_bench_tx_byte(u, data[i]);
                    if (r != COM1_RES_OK) return r;
                    if ((u->bench_stage != prev_stage || u->bench_exchange != prev_ex) && i + 1u < n) {
                        snprintf(u->bench_err, sizeof u->bench_err,
                                 "packed COM1 write crossed stage boundary with %zu trailing byte(s)",
                                 n - i - 1u);
                        return COM1_RES_BENCH_MISMATCH;
                    }
                }
                return COM1_RES_OK;
            }
            if (write_all_fd(STDOUT_FILENO, data, n) != 0) return COM1_RES_IO_ERR;
            return COM1_RES_OK;
        }
        for (uint32_t i = 0; i < count; ++i) {
            uint8_t val = data[i * (uint32_t)size];
            switch (reg) {
            case 0u:
                if (dlab) u->dll = val;
                else if (u->mode == COM1_MODE_BENCH) {
                    Com1Result r = com1_bench_tx_byte(u, val);
                    if (r != COM1_RES_OK) return r;
                } else if (write_all_fd(STDOUT_FILENO, &val, 1u) != 0) {
                    return COM1_RES_IO_ERR;
                }
                break;
            case 1u:
                if (dlab) u->dlm = val;
                else u->ier = val & 0x0fu;
                break;
            case 2u:
                u->fcr = val;
                /* Do not flush pending host script/interactive stream on guest FIFO reset. */
                break;
            case 3u: u->lcr = val; break;
            case 4u: u->mcr = val; break;
            case 7u: u->scr = val; break;
            default: break;
            }
        }
        return COM1_RES_OK;
    }

    /* KVM_EXIT_IO_IN */
    for (uint32_t i = 0; i < count; ++i) {
        uint8_t val = 0u;
        switch (reg) {
        case 0u:
            u->idle_lsr_polls = 0;
            if (dlab) {
                val = u->dll;
            } else {
                if (com1_rx_avail(u) == 0 && u->mode == COM1_MODE_INTERACTIVE) {
                    Com1Result pr = com1_poll_stdin(u, 0);
                    if (pr != COM1_RES_OK) return pr;
                }
                if (com1_pop_rx(u, &val)) {
                    u->eof_lsr_polls = 0;
                } else if (u->rx_eof) {
                    return COM1_RES_EOF_BEFORE_HALT;
                }
            }
            break;
        case 1u: val = dlab ? u->dlm : u->ier; break;
        case 2u: val = (u->fcr & 1u) ? 0xc1u : 0x01u; break;
        case 3u: val = u->lcr; break;
        case 4u: val = u->mcr; break;
        case 5u: {
            if (com1_rx_avail(u) == 0 && u->mode == COM1_MODE_INTERACTIVE && !u->rx_eof) {
                int timeout = (u->idle_lsr_polls >= IDLE_LSR_POLL_BEFORE_SLEEP) ? 50 : 0;
                Com1Result pr = com1_poll_stdin(u, timeout);
                if (pr != COM1_RES_OK) return pr;
            }
            if (com1_rx_avail(u) > 0) {
                u->idle_lsr_polls = 0;
                u->eof_lsr_polls = 0;
                val = 0x61u; /* TEMT | THRE | DR */
            } else {
                val = 0x60u; /* TEMT | THRE */
                ++u->idle_lsr_polls;
                if (u->rx_eof) {
                    ++u->eof_lsr_polls;
                    if (u->eof_lsr_polls >= EOF_LSR_POLL_LIMIT) return COM1_RES_EOF_BEFORE_HALT;
                } else if (u->mode == COM1_MODE_BENCH && u->idle_lsr_polls >= EOF_LSR_POLL_LIMIT) {
                    snprintf(u->bench_err, sizeof u->bench_err,
                             "guest stalled polling RX during %s stage (seen='%.*s')",
                             u->bench_exchange != NULL ? u->bench_exchange->name :
                                 bench_replies[u->bench_stage].name,
                             (int)(u->cap_len < 64u ? u->cap_len : 64u), u->cap_buf);
                    return COM1_RES_BENCH_MISMATCH;
                }
            }
            break;
        }
        case 6u: val = 0xb0u; break;
        case 7u: val = u->scr; break;
        default: val = 0u; break;
        }
        memset(data + i * (uint32_t)size, 0, (size_t)size);
        data[i * (uint32_t)size] = val;
    }
    return COM1_RES_OK;
}

/* ---- KVM VM lifecycle ---- */
typedef struct {
    int kvm_fd;
    int vm_fd;
    int vcpu_fd;
    int disk_fd;
    uint8_t *ram;
    struct kvm_run *run;
    size_t vcpu_mmap_size;
    uint64_t disk_size;
    uint64_t rw_start, rw_end; /* Nonzero for the hybrid three-slot VM. */
    uint64_t host_dirty[DIRTY_WORDS];
    int pending_io;
    VirtioBlk vblk;
    Com1 com1;
} Vm;

/* Called at host write sites, including writes made while the vCPU is stopped. */
static void vm_mark_host_dirty(void *ctx, uint64_t addr, size_t len) {
    Vm *vm = ctx;
    if (!vm->rw_end || !vblk_ram_range_ok(GUEST_RAM_SIZE, addr, len)) return;
    size_t first = (size_t)(addr / GUEST_PAGE_SIZE);
    size_t last = (size_t)((addr + len - 1u) / GUEST_PAGE_SIZE);
    for (size_t p = first; p <= last; ++p)
        vm->host_dirty[p / 64u] |= UINT64_C(1) << (p % 64u);
}

static uint64_t vm_write_start_info(Vm *vm, const char *cmdline) {
    vm_mark_host_dirty(vm, PVH_INFO_ADDR, (size_t)(PVH_LOW_END - PVH_INFO_ADDR));
    return pvh_write_start_info(vm->ram, GUEST_RAM_SIZE, cmdline);
}

/* Only a missing, denied or non-KVM device is a skip; any later API or ioctl failure is a real error. */
static int kvm_err_is_unavailable(int err) {
    return err == ENOENT || err == ENODEV || err == EACCES || err == EPERM ||
           err == EISDIR || err == ENXIO || err == ENOTDIR;
}

/* Opens the KVM device, returning the fd, or -EXIT_NO_KVM / -1 after printing the diagnostic. */
static int kvm_open_checked(void) {
    int fd = open(g_kvm_dev, O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    if (fd < 0) {
        int err = errno;
        if (kvm_err_is_unavailable(err)) {
            fprintf(stderr, "[SKIP] kvm_boot: %s unavailable: %s\n", g_kvm_dev, strerror(err));
            return -EXIT_NO_KVM;
        }
        fprintf(stderr, "kvm_boot: open %s: %s\n", g_kvm_dev, strerror(err));
        return -1;
    }
    struct stat kst;
    if (fstat(fd, &kst) != 0 || !S_ISCHR(kst.st_mode)) {
        fprintf(stderr, "[SKIP] kvm_boot: %s is not a character device\n", g_kvm_dev);
        close(fd);
        return -EXIT_NO_KVM;
    }
    int api = ioctl(fd, KVM_GET_API_VERSION, 0);
    if (api != 12) {
        int err = errno;
        close(fd);
        if (api < 0 && (err == ENOTTY || err == EINVAL)) {
            fprintf(stderr, "[SKIP] kvm_boot: %s is not a KVM device: %s\n", g_kvm_dev, strerror(err));
            return -EXIT_NO_KVM;
        }
        if (api < 0) fprintf(stderr, "kvm_boot: KVM_GET_API_VERSION: %s\n", strerror(err));
        else fprintf(stderr, "kvm_boot: unsupported KVM API version %d (need 12)\n", api);
        return -1;
    }
    return fd;
}

static void vm_set_signal_mask(int vcpu_fd) {
    sigset_t kicks, cur;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    if (sigprocmask(SIG_SETMASK, NULL, &cur) != 0) {
        fprintf(stderr, "kvm_boot: sigprocmask query: %s\n", strerror(errno));
        exit(1);
    }
    sigdelset(&cur, SIGUSR1);
    _Static_assert(sizeof(sigset_t) >= 8, "sigset_t >= 8 bytes");
    union {
        struct kvm_signal_mask sm;
        uint8_t raw[sizeof(struct kvm_signal_mask) + 8];
    } smbuf;
    memset(&smbuf, 0, sizeof smbuf);
    smbuf.sm.len = 8;
    memcpy(smbuf.sm.sigset, &cur, 8);
    if (ioctl(vcpu_fd, KVM_SET_SIGNAL_MASK, &smbuf.sm) != 0) {
        fprintf(stderr, "kvm_boot: KVM_SET_SIGNAL_MASK failed (%s); falling back to SIG_UNBLOCK\n",
                strerror(errno));
        if (sigprocmask(SIG_UNBLOCK, &kicks, NULL) != 0) {
            fprintf(stderr, "kvm_boot: sigprocmask SIG_UNBLOCK: %s\n", strerror(errno));
            exit(1);
        }
    }
}

static void vm_destroy(Vm *vm) {
    sigset_t stop_set, prev_set;
    sigemptyset(&stop_set);
    sigaddset(&stop_set, SIGALRM);
    sigaddset(&stop_set, SIGINT);
    sigaddset(&stop_set, SIGTERM);
    sigaddset(&stop_set, SIGUSR1);
    int blocked = 0;
    if (__atomic_load_n(&g_stop_run, __ATOMIC_ACQUIRE) == vm->run) {
        alarm(0);
        if (sigprocmask(SIG_BLOCK, &stop_set, &prev_set) == 0) blocked = 1;
        __atomic_store_n(&g_stop_run, NULL, __ATOMIC_RELEASE); /* before munmap: stop handler cannot run or touch it */
    }
    if (vm->run != NULL && vm->run != MAP_FAILED) munmap(vm->run, vm->vcpu_mmap_size);
    if (blocked) (void)sigprocmask(SIG_SETMASK, &prev_set, NULL);
    if (vm->vcpu_fd >= 0) close(vm->vcpu_fd);
    if (vm->ram != NULL && vm->ram != MAP_FAILED) munmap(vm->ram, (size_t)GUEST_RAM_SIZE);
    if (vm->vm_fd >= 0) close(vm->vm_fd);
    if (vm->kvm_fd >= 0) close(vm->kvm_fd);
    if (vm->disk_fd >= 0) close(vm->disk_fd);
    vm->kvm_fd = vm->vm_fd = vm->vcpu_fd = vm->disk_fd = -1;
    vm->ram = NULL;
    vm->run = NULL;
}

static int vm_set_cpuid(int kvm_fd, int vcpu_fd, int warm, const VmQuirks *quirks) {
    uint32_t nent = 256u;
    for (int attempt = 0; attempt < 4; ++attempt) {
        size_t sz = sizeof(struct kvm_cpuid2) + (size_t)nent * sizeof(struct kvm_cpuid_entry2);
        struct kvm_cpuid2 *cpuid = (struct kvm_cpuid2 *)calloc(1u, sz);
        if (cpuid == NULL) return -1;
        cpuid->nent = nent;
        if (ioctl(kvm_fd, KVM_GET_SUPPORTED_CPUID, cpuid) == 0) {
            if (warm) {
                uint32_t keep = 0u;
                for (uint32_t i = 0; i < cpuid->nent; ++i) {
                    struct kvm_cpuid_entry2 e = cpuid->entries[i];
                    if (e.function >= 0x40000000u && e.function <= 0x4fffffffu) continue;
                    if (e.function == 0x8000000au) continue; /* Nested SVM capabilities. */
                    if (e.function == 0xau || e.function == 0x80000022u) e.eax = e.ebx = e.ecx = e.edx = 0u; /* Mask Intel/AMD PerfMonV2 PMU leaves. */
                    if (e.function == 1u) e.ecx &= ~((UINT32_C(1) << 31) | (UINT32_C(1) << 5));
                    if (e.function == 0x80000001u) e.ecx &= ~((UINT32_C(1) << 2) | (UINT32_C(1) << 23)); /* SVM + PerfCtrExtCore. */
                    cpuid->entries[keep++] = e;
                }
                cpuid->nent = keep;
            }
            for (uint32_t i = 0; i < cpuid->nent; ++i) {
                struct kvm_cpuid_entry2 *e = &cpuid->entries[i];
                if (e->function != 7u || e->index != 0u) continue;
                if (quirks->mask_smap) e->ebx &= ~(UINT32_C(1) << 20);
                if (quirks->mask_umip) e->ecx &= ~(UINT32_C(1) << 2);
            }
            int rc = ioctl(vcpu_fd, KVM_SET_CPUID2, cpuid);
            free(cpuid);
            return rc == 0 ? 0 : -1;
        }
        int err = errno;
        free(cpuid);
        if (err != E2BIG) return -1;
        nent *= 2u;
    }
    return -1;
}

static void set_flat32_seg(struct kvm_segment *s, uint16_t sel, uint8_t type) {
    memset(s, 0, sizeof *s);
    s->base = 0u;
    s->limit = 0xffffffffu;
    s->selector = sel;
    s->type = type;
    s->present = 1u;
    s->dpl = 0u;
    s->db = 1u;
    s->s = 1u;
    s->l = 0u;
    s->g = 1u;
    s->avl = 0u;
    s->unusable = 0u;
}

static void vm_fill_flat32_sregs(struct kvm_sregs *sr) {
    set_flat32_seg(&sr->cs, 0x08u, 0x0bu); /* 32-bit flat execute/read code */
    set_flat32_seg(&sr->ds, 0x10u, 0x03u); /* 32-bit flat read/write data */
    sr->es = sr->fs = sr->gs = sr->ss = sr->ds;

    memset(&sr->tr, 0, sizeof sr->tr);
    sr->tr.base = 0u;
    sr->tr.limit = 0x67u;
    sr->tr.selector = 0u;
    sr->tr.type = 0x0bu; /* 32-bit busy TSS */
    sr->tr.present = 1u;

    memset(&sr->ldt, 0, sizeof sr->ldt);
    sr->ldt.type = 0x02u;
    sr->ldt.unusable = 1u;

    sr->gdt.base = 0u;
    sr->gdt.limit = 0u;
    sr->idt.base = 0u;
    sr->idt.limit = 0u;

    sr->cr0 = 0x00000011u; /* PE (ET is read-as-one); all other writable bits clear */
    sr->cr2 = 0u;
    sr->cr3 = 0u;
    sr->cr4 = 0u;
    sr->cr8 = 0u;
    sr->efer = 0u;
    memset(sr->interrupt_bitmap, 0, sizeof sr->interrupt_bitmap);
}

/* PVH entry state: flat 32-bit CS/DS/ES/SS, 32-bit TSS with limit 0x67, CR0=PE, CR4=0, EBX=start_info. */
static int vm_init_cpu_flat32(int vcpu_fd, uint64_t entry, uint64_t start_info) {
    struct kvm_sregs sr;
    if (ioctl(vcpu_fd, KVM_GET_SREGS, &sr) != 0) {
        fprintf(stderr, "kvm_boot: KVM_GET_SREGS: %s\n", strerror(errno));
        return -1;
    }
    vm_fill_flat32_sregs(&sr);

    if (ioctl(vcpu_fd, KVM_SET_SREGS, &sr) != 0) {
        fprintf(stderr, "kvm_boot: KVM_SET_SREGS: %s\n", strerror(errno));
        return -1;
    }

    struct kvm_regs regs;
    memset(&regs, 0, sizeof regs);
    regs.rip = entry;
    regs.rbx = start_info;
    regs.rflags = 0x2u;
    if (ioctl(vcpu_fd, KVM_SET_REGS, &regs) != 0) {
        fprintf(stderr, "kvm_boot: KVM_SET_REGS: %s\n", strerror(errno));
        return -1;
    }
    return 0;
}

static int vm_register_slot(Vm *vm, unsigned slot, unsigned flags, uint64_t start, uint64_t end) {
    struct kvm_userspace_memory_region region = {
        .slot = slot, .flags = flags, .guest_phys_addr = start,
        .memory_size = end - start, .userspace_addr = (uint64_t)(uintptr_t)(vm->ram + start),
    };
    if (ioctl(vm->vm_fd, KVM_SET_USER_MEMORY_REGION, &region) == 0) return 0;
    fprintf(stderr, "kvm_boot: register RAM slot %u: %s\n", slot, strerror(errno));
    return -1;
}

static int vm_register_ram(Vm *vm, const ElfImage *image, int hybrid) {
    if (!hybrid) return vm_register_slot(vm, 0u, 0u, 0u, GUEST_RAM_SIZE);
    vm->rw_start = image->rw_start;
    vm->rw_end = image->rw_end;
    if (vm_register_slot(vm, 0u, 0u, vm->rw_start, vm->rw_end) != 0 ||
        vm_register_slot(vm, 1u, KVM_MEM_LOG_DIRTY_PAGES, 0u, vm->rw_start) != 0 ||
        vm_register_slot(vm, 2u, KVM_MEM_LOG_DIRTY_PAGES, vm->rw_end, GUEST_RAM_SIZE) != 0)
        return -1;
    for (size_t i = 0; i < image->nsegs; ++i)
        vm_mark_host_dirty(vm, image->segs[i].addr, (size_t)image->segs[i].filesz);
    return 0;
}

static int vm_create_validated(Vm *vm, const ElfImage *image, const char *disk_path, Com1Mode mode,
                               const uint8_t *script_buf, size_t script_len, const VmQuirks *quirks,
                               int warm, int read_only, int hybrid, int packed_tx) {
    memset(vm, 0, sizeof *vm);
    vm->kvm_fd = vm->vm_fd = vm->vcpu_fd = vm->disk_fd = -1;

    /* Open and check the disk before the KVM device, so a bad disk path exits 1 even without KVM. */
    if (vblk_open_disk(disk_path, read_only, &vm->disk_fd, &vm->disk_size) != 0) {
        vm_destroy(vm);
        return 1;
    }
    vm->kvm_fd = kvm_open_checked();
    if (vm->kvm_fd < 0) {
        int rc = vm->kvm_fd == -EXIT_NO_KVM ? EXIT_NO_KVM : 1;
        vm->kvm_fd = -1;
        vm_destroy(vm);
        return rc;
    }

    vm->vm_fd = ioctl(vm->kvm_fd, KVM_CREATE_VM, 0);
    if (vm->vm_fd < 0) {
        fprintf(stderr, "kvm_boot: KVM_CREATE_VM: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }

    /* Single polling vCPU with COM1 and virtio in userspace. No KVM_CREATE_IRQCHIP,
     * in-kernel LAPIC, or KVM_CREATE_PIT2; there is no such state to replay. */
    /* Set 3-page Intel VMX real-mode TSS window well clear of 8 MiB RAM and 0xfeb00000 MMIO. */
    if (ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_SET_TSS_ADDR) > 0) {
        if (ioctl(vm->vm_fd, KVM_SET_TSS_ADDR, 0xfffbd000UL) != 0) {
            fprintf(stderr, "kvm_boot: KVM_SET_TSS_ADDR: %s\n", strerror(errno));
            vm_destroy(vm);
            return 1;
        }
    }

    vm->ram = (uint8_t *)mmap(NULL, (size_t)GUEST_RAM_SIZE, PROT_READ | PROT_WRITE,
                              MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (vm->ram == MAP_FAILED) {
        fprintf(stderr, "kvm_boot: mmap 8 MiB guest RAM: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }

    /* Linux readiness probes share no guest data. With interleaved fork/clone,
     * inheriting warm RAM would write-protect it for COW and invalidate KVM mappings. */
    if (warm && madvise(vm->ram, (size_t)GUEST_RAM_SIZE, MADV_DONTFORK) != 0) {
        fprintf(stderr, "kvm_boot: MADV_DONTFORK guest RAM: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }

    elf64_image_copy_to_ram(image, vm->ram);
    if (vm_register_ram(vm, image, hybrid) != 0) {
        vm_destroy(vm);
        return 1;
    }
    const char *cmdline = packed_tx ? ALIENOS_KVM_BENCH_CMDLINE :
        ((mode == COM1_MODE_BENCH || quirks->blk_stall) ? ALIENFS_DEFER_CMDLINE : NULL);
    uint64_t start_info = quirks->no_start_info ? 0u : vm_write_start_info(vm, cmdline);
    vblk_init(&vm->vblk, vm->disk_fd, vm->disk_size, vm->ram, GUEST_RAM_SIZE, read_only);
    vm->vblk.slot = quirks->blk_slot;
    vm->vblk.legacy_used_len = quirks->legacy_used_len;
    vm->vblk.stall = quirks->blk_stall;
    if (hybrid) {
        vm->vblk.mark_host_dirty = vm_mark_host_dirty;
        vm->vblk.dirty_ctx = vm;
    }
    com1_init(&vm->com1, mode, script_buf, script_len);
    vm->com1.packed_tx = packed_tx;

    vm->vcpu_fd = ioctl(vm->vm_fd, KVM_CREATE_VCPU, 0);
    if (vm->vcpu_fd < 0) {
        fprintf(stderr, "kvm_boot: KVM_CREATE_VCPU: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }
    int msz = ioctl(vm->kvm_fd, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (msz < (int)sizeof(struct kvm_run)) {
        fprintf(stderr, "kvm_boot: invalid KVM_GET_VCPU_MMAP_SIZE: %d\n", msz);
        vm_destroy(vm);
        return 1;
    }
    vm->vcpu_mmap_size = (size_t)msz;
    vm->run = (struct kvm_run *)mmap(NULL, vm->vcpu_mmap_size, PROT_READ | PROT_WRITE, MAP_SHARED,
                                     vm->vcpu_fd, 0);
    if (vm->run == MAP_FAILED) {
        fprintf(stderr, "kvm_boot: mmap kvm_run: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }
    __atomic_store_n(&g_stop_run, vm->run, __ATOMIC_RELEASE);
    vm_set_signal_mask(vm->vcpu_fd);

    if (warm) {
#ifdef KVM_CAP_ENFORCE_PV_FEATURE_CPUID
        struct kvm_enable_cap cap = {.cap = KVM_CAP_ENFORCE_PV_FEATURE_CPUID, .args = {1u}};
        if (ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, cap.cap) <= 0 ||
            ioctl(vm->vcpu_fd, KVM_ENABLE_CAP, &cap) != 0)
#endif
        {
            fprintf(stderr, "kvm_boot: KVM must enforce the warm PV CPUID mask\n");
            vm_destroy(vm);
            return 1;
        }
    }
    if (vm_set_cpuid(vm->kvm_fd, vm->vcpu_fd, warm, quirks) != 0) {
        fprintf(stderr, "kvm_boot: KVM_SET_CPUID2: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }
    if (vm_init_cpu_flat32(vm->vcpu_fd, image->entry, start_info) != 0) {
        vm_destroy(vm);
        return 1;
    }
    return 0;
}

/* Stage once per VM creation, before opening KVM. Keep ownership only for warm reloads. */
static int vm_create_mode(Vm *vm, const char *kernel_path, const char *disk_path, Com1Mode mode,
                          const uint8_t *script_buf, size_t script_len, const VmQuirks *quirks,
                          ElfImage *reload, int read_only, int hybrid, int packed_tx) {
    ElfImage local = {0};
    ElfImage *image = reload ? reload : &local;
    if (elf64_load_image(kernel_path, GUEST_RAM_SIZE, image) != 0) return 1;
    if (hybrid && (image->rw_segments != 1u || !boot_hybrid_span_valid(image->rw_start, image->rw_end))) {
        fprintf(stderr, "kvm_boot: hybrid reset requires one interior ELF writable PT_LOAD\n");
        elf64_image_destroy(image);
        return 1;
    }
    int rc = vm_create_validated(vm, image, disk_path, mode, script_buf, script_len, quirks,
                                 reload != NULL, read_only, hybrid, packed_tx);
    if (!reload || rc != 0) elf64_image_destroy(image);
    return rc;
}

static int vm_create(Vm *vm, const char *kernel_path, const char *disk_path, Com1Mode mode,
                     const uint8_t *script_buf, size_t script_len, const VmQuirks *quirks,
                     ElfImage *reload, int read_only) {
    return vm_create_mode(vm, kernel_path, disk_path, mode, script_buf, script_len, quirks,
                          reload, read_only, 0, 0);
}

static void vm_dump_state(const Vm *vm, const char *reason) {
    struct kvm_regs r;
    struct kvm_sregs sr;
    memset(&r, 0, sizeof r);
    memset(&sr, 0, sizeof sr);
    (void)ioctl(vm->vcpu_fd, KVM_GET_REGS, &r);
    (void)ioctl(vm->vcpu_fd, KVM_GET_SREGS, &sr);
    fprintf(stderr,
            "kvm_boot: %s (rip=%#" PRIx64 " rsp=%#" PRIx64 " rax=%#" PRIx64 " cr0=%#" PRIx64
            " cr2=%#" PRIx64 " cr3=%#" PRIx64 " efer=%#" PRIx64 ")\n",
            reason, (uint64_t)r.rip, (uint64_t)r.rsp, (uint64_t)r.rax, (uint64_t)sr.cr0,
            (uint64_t)sr.cr2, (uint64_t)sr.cr3, (uint64_t)sr.efer);
}

typedef enum { VM_STOP_HALT, VM_STOP_PRE_BANNER, VM_STOP_BANNER, VM_STOP_PS, VM_STOP_EXCHANGE } VmStop;

static int vm_run_until(Vm *vm, VmStop stop) {
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    for (;;) {
        if (g_stop_signal != 0) return 128 + (int)g_stop_signal;
        int rc;
        do {
            if (g_stop_signal != 0) return 128 + (int)g_stop_signal;
            rc = ioctl(vm->vcpu_fd, KVM_RUN, 0);
            if (rc < 0 && errno == EINTR) {
                if (g_stop_signal != 0) return 128 + (int)g_stop_signal;
                struct timespec zero = {0, 0};
                int sig = sigtimedwait(&kicks, NULL, &zero);
                if (sig > 0) {
                    g_stop_signal = sig;
                    __atomic_store_n(&vm->run->immediate_exit, 1, __ATOMIC_RELEASE);
                    return 128 + (int)g_stop_signal;
                }
            }
        } while (rc < 0 && errno == EINTR);
        if (rc < 0) {
            fprintf(stderr, "kvm_boot: KVM_RUN: %s\n", strerror(errno));
            return 1;
        }

        vm->pending_io = vm->run->exit_reason == KVM_EXIT_IO || vm->run->exit_reason == KVM_EXIT_MMIO;
        switch (vm->run->exit_reason) {
        case KVM_EXIT_IO: {
            uint16_t port = vm->run->io.port;
            if (!boot_io_allowed(port, vm->run->io.direction, vm->run->io.size, vm->run->io.count,
                                 vm->com1.packed_tx, vm->com1.lcr & 0x80u)) {
                fprintf(stderr, "kvm_boot: unmodeled port I/O %#x (dir=%u size=%u count=%u)\n",
                        (unsigned)port, vm->run->io.direction, vm->run->io.size, vm->run->io.count);
                return 1;
            }
            if (!boot_io_payload_valid(vm->run, vm->vcpu_mmap_size)) {
                fprintf(stderr, "kvm_boot: KVM_EXIT_IO data out of kvm_run bounds\n");
                return 1;
            }
            uint8_t *data = (uint8_t *)vm->run + vm->run->io.data_offset;
            if (port == ACPI_PORT) {
                if (vblk_rd16(data) != ACPI_SHUTDOWN_VAL) {
                    fprintf(stderr, "kvm_boot: invalid ACPI shutdown word\n");
                    return 1;
                }
                if (stop != VM_STOP_HALT ||
                    (vm->com1.mode == COM1_MODE_BENCH && vm->com1.bench_stage != BENCH_STAGE_HALT)) {
                    fprintf(stderr, "kvm_boot: guest halted before completing bench stage %d\n",
                            (int)vm->com1.bench_stage);
                    return 1;
                }
                if (vm->vblk.stall_pending) {
                    fprintf(stderr, "kvm_boot: guest shut down without resetting a stalled request\n");
                    return 1;
                }
                if (vm->vblk.stall)
                    fprintf(stderr, "kvm_boot: blk-stall: %u stalled request(s) reset by the guest\n",
                            vm->vblk.stall_resets);
                return 0;
            } else {
                Com1Result cr = com1_handle_io(&vm->com1, port, vm->run->io.direction,
                                               vm->run->io.size, vm->run->io.count, data);
                if (cr == COM1_RES_EOF_BEFORE_HALT) {
                    fprintf(stderr, "kvm_boot: EOF on input before guest halt\n");
                    return 1;
                }
                if (cr == COM1_RES_BENCH_MISMATCH) {
                    fprintf(stderr, "kvm_boot: bench mismatch: %s\n", vm->com1.bench_err);
                    return 1;
                }
                if (cr == COM1_RES_SIGNAL) return 128 + (int)g_stop_signal;
                if (cr != COM1_RES_OK) {
                    fprintf(stderr, "kvm_boot: COM1 host I/O error\n");
                    return 1;
                }
                /* Pause at the first transmit-ready poll after block setup, before any banner bytes. */
                if ((stop == VM_STOP_PRE_BANNER && !vm->com1.t_banner && !vm->com1.cap_len &&
                     vm->com1.bench_stage == BENCH_STAGE_BANNER &&
                     port == COM1_BASE + 5u && vm->run->io.direction == KVM_EXIT_IO_IN &&
                     (vm->vblk.status & VBLK_STATUS_LIVE) == VBLK_STATUS_LIVE) ||
                    (stop == VM_STOP_BANNER && vm->com1.t_banner) ||
                    (stop == VM_STOP_PS && vm->com1.t_ps) ||
                    (stop == VM_STOP_EXCHANGE && vm->com1.bench_exchange &&
                     vm->com1.bench_exchange->cmd == NULL)) return 0;
            }
            break;
        }

        case KVM_EXIT_MMIO: {
            vm->com1.eof_lsr_polls = 0;
            vm->com1.idle_lsr_polls = 0;
            uint64_t addr = vm->run->mmio.phys_addr;
            uint32_t len = vm->run->mmio.len;
            if (vm->run->mmio.is_write > 1u || len == 0u || len > 8u || addr < VBLK_MMIO_BASE ||
                addr >= VBLK_MMIO_BASE + VBLK_MMIO_SIZE ||
                (uint64_t)len > (VBLK_MMIO_BASE + VBLK_MMIO_SIZE) - addr) {
                fprintf(stderr, "kvm_boot: unmapped MMIO %s at %#" PRIx64 " len=%u\n",
                        vm->run->mmio.is_write ? "write" : "read", addr, len);
                vm_dump_state(vm, "unmapped MMIO");
                return 1;
            }
            int mrc = vblk_window_access(&vm->vblk, addr - VBLK_MMIO_BASE, vm->run->mmio.is_write,
                                         vm->run->mmio.data, len);
            if (mrc != 0) {
                uint64_t off = addr - VBLK_MMIO_BASE;
                fprintf(stderr, "kvm_boot: invalid virtio-mmio %s at offset %#" PRIx64 " len=%u\n",
                        vm->run->mmio.is_write ? "write" : "read", off, len);
                vm_dump_state(vm, "invalid virtio-mmio access");
                return 1;
            }
            break;
        }

        case KVM_EXIT_HLT:
            vm_dump_state(vm, "unexpected guest HLT without ACPI 0x604 shutdown");
            return 1;

        case KVM_EXIT_SHUTDOWN:
            vm_dump_state(vm, "guest triple-fault / shutdown");
            return 1;

        case KVM_EXIT_INTERNAL_ERROR:
            fprintf(stderr, "kvm_boot: KVM internal error suberror=%u\n",
                    vm->run->internal.suberror);
            vm_dump_state(vm, "KVM internal error");
            return 1;

        default:
            fprintf(stderr, "kvm_boot: unhandled KVM exit reason %u\n", vm->run->exit_reason);
            vm_dump_state(vm, "unhandled exit");
            return 1;
        }
    }
}

static int vm_run_loop(Vm *vm) { return vm_run_until(vm, VM_STOP_HALT); }

/* Only the separately built regression VMM accepts fault-injection flags. */
typedef enum { FAULT_NONE, FAULT_SLOT1, FAULT_SLOT2, FAULT_HOST, FAULT_DR0, FAULT_TSC, FAULT_XSAVE } WarmFault;
#ifdef ALIENOS_TEST_WARM_FAULTS
static WarmFault warm_fault;
static int warm_fault_is(WarmFault want) { return warm_fault == want; }
#else
static int warm_fault_is(WarmFault want) { (void)want; return 0; }
#endif

#include "kvm_boot_warm.h"

/* Boots one completely fresh VM from before open("/dev/kvm") through exact banner and ps reply.
 * Halt and VM teardown run outside the timed interval. */
static int vm_boot_bench_one(const char *kernel_path, const char *disk_path, int read_only,
                             uint64_t *out_banner_ns, uint64_t *out_ps_ns,
                             uint64_t *out_ps_delta_ns, uint64_t *out_disk_bytes) {
    static const VmQuirks none;
    Vm vm;
    uint64_t t0 = monotonic_ns();
    int rc = vm_create_mode(&vm, kernel_path, disk_path, COM1_MODE_BENCH, NULL, 0u, &none, NULL, read_only, 0, 1);
    if (rc != 0) return rc;
    rc = vm_run_loop(&vm);
    if (rc == 0) {
        if (vm.com1.t_banner < t0 || vm.com1.t_ps < vm.com1.t_banner) {
            fprintf(stderr, "kvm_boot: invalid bench timestamps\n");
            rc = 1;
        } else {
            *out_banner_ns = vm.com1.t_banner - t0;
            *out_ps_ns = vm.com1.t_ps - t0;
            *out_ps_delta_ns = vm.com1.t_ps - vm.com1.t_banner;
            *out_disk_bytes = vm.disk_size;
        }
    }
    vm_destroy(&vm);
    return rc;
}

/* ---- Razor-thin C-ABI boundary shims called from Pure-Alien kvm_boot_{main,bench}.aln ---- */
#define BENCH_RUNS 31u
#define BENCH_WARMUP 1u
#define BENCH_CPU_A 12
#define BENCH_CPU_B 13
#define BENCH_READY_STR "ready\n"
#define BENCH_READY_LEN 6u
#define USER_BENCH_ARMS 2u
#define HOST_USER_BENCH_EXCHANGES (3u + USER_BENCH_ARMS * (BENCH_WARMUP + BENCH_RUNS))
#define HOST_USER_BENCH_CPUS 4u
#define USER_BENCH_SYS_REPLY "elf-bench-sys ok\nos> "
#define USER_BENCH_MOVE_REPLY "elf-bench-move ok\nos> "
#define USER_BENCH_HALT_REPLY "halt\n"

static char *g_kvm_dev_owned = NULL;
static WarmVm g_warm_pool[WARM_NMODES];

int kb_init_signals(void) {
    struct sigaction sa_usr;
    memset(&sa_usr, 0, sizeof sa_usr);
    sa_usr.sa_handler = on_stop_signal;
    if (sigaction(SIGUSR1, &sa_usr, NULL) != 0) {
        fprintf(stderr, "kvm_boot: sigaction SIGUSR1: %s\n", strerror(errno));
        return -1;
    }
    sigset_t usr_mask;
    sigemptyset(&usr_mask);
    sigaddset(&usr_mask, SIGUSR1);
    if (sigprocmask(SIG_BLOCK, &usr_mask, NULL) != 0) {
        fprintf(stderr, "kvm_boot: sigprocmask SIGUSR1: %s\n", strerror(errno));
        return -1;
    }
    return 0;
}

int kb_test_warm_faults_enabled(void) {
#ifdef ALIENOS_TEST_WARM_FAULTS
    return 1;
#else
    return 0;
#endif
}

void kb_set_kvm_dev(const char *path) {
    char *dup = strdup(path);
    if (!dup) {
        fprintf(stderr, "kvm_boot: out of memory\n");
        exit(1);
    }
    free(g_kvm_dev_owned);
    g_kvm_dev_owned = dup;
    g_kvm_dev = g_kvm_dev_owned;
}

uint64_t kb_guest_ram_size(void) { return GUEST_RAM_SIZE; }

void kb_set_warm_fault(int fault_id) {
#ifdef ALIENOS_TEST_WARM_FAULTS
    warm_fault = (WarmFault)fault_id;
#else
    (void)fault_id;
#endif
}

int kb_same_inode(const char *a, const char *b) {
    struct stat sa, sb;
    return strcmp(a, b) == 0 ||
           (stat(a, &sa) == 0 && stat(b, &sb) == 0 && sa.st_dev == sb.st_dev && sa.st_ino == sb.st_ino);
}

int kb_is_exec_reg_file(const char *path) {
    struct stat st;
    return stat(path, &st) == 0 && S_ISREG(st.st_mode) && access(path, X_OK) == 0;
}

const char *kb_find_unshare_bin(void) {
    static const char *const cands[] = {"/usr/bin/unshare", "/bin/unshare", "/usr/local/bin/unshare"};
    for (size_t i = 0; i < sizeof cands / sizeof cands[0]; ++i)
        if (access(cands[i], X_OK) == 0) return cands[i];
    return NULL;
}

int kb_bench_pin_cpus(int *out_cpus, int *out_fb, char *err_buf, uint64_t err_sz) {
    if (err_sz > 0) err_buf[0] = '\0';
    cpu_set_t cur, want;
    CPU_ZERO(&cur);
    if (sched_getaffinity(0, sizeof cur, &cur) != 0) {
        snprintf(err_buf, (size_t)err_sz, "sched_getaffinity failed");
        return -1;
    }
    int fb = !CPU_ISSET(BENCH_CPU_A, &cur) || !CPU_ISSET(BENCH_CPU_B, &cur);
    out_cpus[0] = out_cpus[1] = -1;
    if (!fb) {
        out_cpus[0] = BENCH_CPU_A;
        out_cpus[1] = BENCH_CPU_B;
    } else {
        for (int c = 0, n = 0; c < CPU_SETSIZE && n < 2; ++c)
            if (CPU_ISSET(c, &cur)) out_cpus[n++] = c;
        if (out_cpus[1] < 0) {
            snprintf(err_buf, (size_t)err_sz, "fewer than 2 CPUs in the allowed affinity mask");
            return -1;
        }
    }
    *out_fb = fb;
    CPU_ZERO(&want);
    CPU_SET(out_cpus[0], &want);
    CPU_SET(out_cpus[1], &want);
    if (sched_setaffinity(0, sizeof want, &want) != 0) {
        snprintf(err_buf, (size_t)err_sz, "sched_setaffinity(%d,%d) denied", out_cpus[0], out_cpus[1]);
        return -1;
    }
    return 0;
}

int kb_user_bench_pin_cpus(int allow_fb, int *out_cpus, int *out_used_fb) {
    cpu_set_t avail, req;
    CPU_ZERO(&avail);
    CPU_ZERO(&req);
    *out_used_fb = 0;
    if (sched_getaffinity(0, sizeof avail, &avail) != 0) {
        fprintf(stderr, "[SKIP] bench-user: sched_getaffinity: %s\n", strerror(errno));
        return EXIT_NO_KVM;
    }
    int all_pref = 1;
    for (size_t i = 0; i < HOST_USER_BENCH_CPUS; ++i) {
        out_cpus[i] = (int)i + 12;
        CPU_SET(out_cpus[i], &req);
        all_pref &= !!CPU_ISSET(out_cpus[i], &avail);
    }
    if (CPU_EQUAL(&avail, &req)) return 0;
    if (!allow_fb) {
        fputs("[SKIP] bench-user: exact inherited CPU affinity 12-15 required; use taskset -c 12-15\n", stderr);
        return EXIT_NO_KVM;
    }
    if (!all_pref) {
        CPU_ZERO(&req);
        size_t n = 0;
        for (int c = 0; c < CPU_SETSIZE && n < HOST_USER_BENCH_CPUS; ++c) {
            if (!CPU_ISSET(c, &avail)) continue;
            out_cpus[n++] = c;
            CPU_SET(c, &req);
        }
        if (n != HOST_USER_BENCH_CPUS) {
            fputs("[SKIP] bench-user-fallback: fewer than four allowed CPUs\n", stderr);
            return EXIT_NO_KVM;
        }
        *out_used_fb = 1;
    }
    if (sched_setaffinity(0, sizeof req, &req) != 0 ||
        sched_getaffinity(0, sizeof avail, &avail) != 0 || !CPU_EQUAL(&avail, &req)) {
        fputs("[SKIP] bench-user-fallback: could not pin the selected CPU set\n", stderr);
        return EXIT_NO_KVM;
    }
    return 0;
}

static int bench_write_proc(const char *path, const char *buf, size_t len, int allow_enoent) {
    if (len == 0u) return errno = EINVAL, -1;
    int fd = open(path, O_WRONLY | O_CLOEXEC);
    if (fd < 0) return (allow_enoent && errno == ENOENT) ? 0 : -1;
    ssize_t n;
    do { n = write(fd, buf, len); } while (n < 0 && errno == EINTR);
    int saved = errno;
    close(fd);
    errno = saved;
    return n == (ssize_t)len ? 0 : -1;
}

static int bench_read_ready(int fd, uint64_t *out_t1) {
    char buf[BENCH_READY_LEN];
    size_t got = 0;
    while (got < BENCH_READY_LEN) {
        ssize_t n = read(fd, buf + got, BENCH_READY_LEN - got);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return -1;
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

static int bench_wait_pid(pid_t pid, int *out_st) {
    pid_t w;
    do { w = waitpid(pid, out_st, 0); } while (w < 0 && errno == EINTR);
    return w == pid ? 0 : -1;
}

static int bench_spawn_argv(const char *exe, char *const argv[], uint64_t *out_ns, int *out_code) {
    char *const envp[] = {NULL};
    *out_code = -1;
    uint64_t t0 = monotonic_ns();
    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return -1;
    posix_spawn_file_actions_t fa;
    if (posix_spawn_file_actions_init(&fa) != 0) { close(pfd[0]); close(pfd[1]); return -1; }
    int fa_err = pfd[1] == STDOUT_FILENO ? (fcntl(pfd[1], F_SETFD, 0) != 0)
                                         : (posix_spawn_file_actions_adddup2(&fa, pfd[1], STDOUT_FILENO) != 0);
    pid_t pid = -1;
    int sp = fa_err ? -1 : posix_spawn(&pid, exe, &fa, NULL, argv, envp);
    close(pfd[1]);
    if (sp != 0) { close(pfd[0]); posix_spawn_file_actions_destroy(&fa); return -1; }
    uint64_t t1 = 0;
    int rok = bench_read_ready(pfd[0], &t1);
    close(pfd[0]);
    posix_spawn_file_actions_destroy(&fa);
    if (rok != 0) (void)kill(pid, SIGKILL);
    int st = 0;
    if (bench_wait_pid(pid, &st) != 0) return -1;
    if (WIFEXITED(st)) *out_code = WEXITSTATUS(st);
    if (rok != 0 || *out_code != 0) return -1;
    *out_ns = t1 - t0;
    return 0;
}

int kb_bench_cold_one(const char *kern, const char *disk, int ro, uint64_t *out4) {
    return vm_boot_bench_one(kern, disk, ro, &out4[0], &out4[1], &out4[2], &out4[3]);
}

int kb_bench_spawn(const char *base, uint64_t *out_ns) {
    char *const argv[] = {(char *)(uintptr_t)base, NULL};
    int code = -1;
    return bench_spawn_argv(base, argv, out_ns, &code);
}

int kb_bench_unshare(const char *unshare_bin, const char *base, uint64_t *out_ns) {
    char *const argv[] = {(char *)(uintptr_t)unshare_bin, "--user", "--map-root-user",
                          "--mount", "--pid", "--fork", (char *)(uintptr_t)base, NULL};
    int code = -1;
    if (bench_spawn_argv(unshare_bin, argv, out_ns, &code) == 0) return 0;
    return code == 1 ? 1 : -1;
}

int kb_bench_fork(const char *base, uint64_t *out_ns) {
    char *const argv[] = {(char *)(uintptr_t)base, NULL}, *const envp[] = {NULL};
    uint64_t t0 = monotonic_ns();
    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return -1;
    pid_t pid = fork();
    if (pid < 0) { close(pfd[0]); close(pfd[1]); return -1; }
    if (pid == 0) {
        if ((pfd[1] == STDOUT_FILENO ? fcntl(STDOUT_FILENO, F_SETFD, 0) : dup2(pfd[1], STDOUT_FILENO)) < 0) _exit(126);
        execve(base, argv, envp);
        _exit(127);
    }
    close(pfd[1]);
    uint64_t t1 = 0;
    int rok = bench_read_ready(pfd[0], &t1);
    close(pfd[0]);
    if (rok != 0) (void)kill(pid, SIGKILL);
    int st = 0;
    if (bench_wait_pid(pid, &st) != 0 || rok != 0 || !WIFEXITED(st) || WEXITSTATUS(st) != 0) return -1;
    *out_ns = t1 - t0;
    return 0;
}

int kb_bench_clone_ns(const char *base, uint64_t *out_ns) {
    char umap[64], gmap[64];
    int un = snprintf(umap, sizeof umap, "0 %u 1\n", (unsigned)geteuid());
    int gn = snprintf(gmap, sizeof gmap, "0 %u 1\n", (unsigned)getegid());
    size_t ulen = (un > 0 && (size_t)un < sizeof umap) ? (size_t)un : 0u;
    size_t glen = (gn > 0 && (size_t)gn < sizeof gmap) ? (size_t)gn : 0u;
    char *const argv[] = {(char *)(uintptr_t)base, NULL}, *const envp[] = {NULL};
    unsigned long flags = (unsigned long)(CLONE_NEWUSER | CLONE_NEWNS | CLONE_NEWPID | SIGCHLD);
    uint64_t t0 = monotonic_ns();
    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return -1;
    long raw = syscall(SYS_clone, flags, (void *)0, (void *)0, (void *)0, 0UL);
    if (raw < 0) {
        int e = errno;
        close(pfd[0]); close(pfd[1]);
        return (e == EPERM || e == EACCES || e == EINVAL || e == ENOSYS || e == EUSERS) ? 1 : -1;
    }
    if (raw == 0) {
        if (bench_write_proc("/proc/self/setgroups", "deny", 4u, 1) != 0 ||
            bench_write_proc("/proc/self/uid_map", umap, ulen, 0) != 0 ||
            bench_write_proc("/proc/self/gid_map", gmap, glen, 0) != 0) _exit(125);
        if ((pfd[1] == STDOUT_FILENO ? fcntl(STDOUT_FILENO, F_SETFD, 0) : dup2(pfd[1], STDOUT_FILENO)) < 0) _exit(126);
        execve(base, argv, envp);
        _exit(127);
    }
    close(pfd[1]);
    uint64_t t1 = 0;
    int rok = bench_read_ready(pfd[0], &t1);
    close(pfd[0]);
    if (rok != 0) (void)kill((pid_t)raw, SIGKILL);
    int st = 0;
    if (bench_wait_pid((pid_t)raw, &st) != 0) return -1;
    if (WIFEXITED(st) && WEXITSTATUS(st) == 125) return 1;
    if (rok != 0 || !WIFEXITED(st) || WEXITSTATUS(st) != 0) return -1;
    *out_ns = t1 - t0;
    return 0;
}

int kb_warm_init_all(const char *kern, const char *disk, int allow_tsc_direct, uint64_t *out_meta) {
    static const VmQuirks none;
    Vm probe;
    ElfImage elf = {0};
    WarmMsrs plan;
    int rc = vm_create(&probe, kern, disk, COM1_MODE_BENCH, NULL, 0u, &none, &elf, 1);
    if (rc == 0) {
        rc = warm_msr_discover(&probe, &plan) == 0 ? 0 : 1;
        vm_destroy(&probe);
    }
    elf64_image_destroy(&elf);
    if (rc != 0) return rc;
    for (int i = 0; i < WARM_NMODES; ++i) {
        rc = vm_warm_init(&g_warm_pool[i], kern, disk, (WarmMode)i, &plan, allow_tsc_direct);
        if (rc != 0) {
            while (i > 0) vm_warm_destroy(&g_warm_pool[--i]);
            return rc;
        }
    }
    for (int i = 0; i < WARM_NMODES; ++i) {
        WarmSample ignored;
        if (vm_warm_round(&g_warm_pool[i], &ignored) != 0) {
            fprintf(stderr, "kvm_boot: warmup failed at checkpoint %d\n", i);
            for (int k = 0; k < WARM_NMODES; ++k) vm_warm_destroy(&g_warm_pool[k]);
            return 1;
        }
    }
    out_meta[0] = g_warm_pool[WARM_PVH].vm.disk_size;
    out_meta[1] = plan.nmsrs;
    return 0;
}

int kb_warm_round(int idx, uint64_t *out3) {
    WarmSample s;
    if (idx < 0 || idx >= WARM_NMODES || vm_warm_round(&g_warm_pool[idx], &s) != 0) return -1;
    out3[0] = s.banner_ns;
    out3[1] = s.ps_ns;
    out3[2] = s.reset_ns;
    return 0;
}

void kb_warm_finish_all(uint64_t *out2) {
    uint64_t rounds = 0, pages = 0;
    for (int i = 0; i < WARM_NMODES; ++i) {
        rounds += g_warm_pool[i].verified_rounds;
        if (g_warm_pool[i].restored_pages_max > pages) pages = g_warm_pool[i].restored_pages_max;
        vm_warm_destroy(&g_warm_pool[i]);
    }
    out2[0] = rounds;
    out2[1] = pages;
}

int kb_user_bench_run(const char *kern, const char *disk, uint64_t *sys_out, uint64_t *mov_out, uint64_t *dsk_out) {
    static const BenchExchange work[USER_BENCH_ARMS] = {
        {"elf-bench-sys", "elf-bench-sys\n", USER_BENCH_SYS_REPLY, sizeof USER_BENCH_SYS_REPLY - 1u, NULL},
        {"elf-bench-move", "elf-bench-move\n", USER_BENCH_MOVE_REPLY, sizeof USER_BENCH_MOVE_REPLY - 1u, NULL},
    };
    BenchExchange steps[HOST_USER_BENCH_EXCHANGES];
    size_t n = 0;
    steps[n++] = (BenchExchange){"banner", NULL, BOOT_BANNER_STR, BOOT_BANNER_LEN, NULL};
    for (size_t w = 0; w < BENCH_WARMUP; ++w)
        for (size_t a = 0; a < USER_BENCH_ARMS; ++a) steps[n++] = work[a];
    for (size_t r = 0; r < BENCH_RUNS; ++r) {
        for (size_t j = 0; j < USER_BENCH_ARMS; ++j) {
            size_t arm = (r + j) % USER_BENCH_ARMS;
            steps[n] = work[arm];
            steps[n++].sample_ns = arm == 0 ? &sys_out[r] : &mov_out[r];
        }
    }
    steps[n++] = (BenchExchange){"halt", BOOT_HALT_CMD_STR, USER_BENCH_HALT_REPLY, sizeof USER_BENCH_HALT_REPLY - 1u, NULL};
    steps[n] = (BenchExchange){"shutdown", NULL, "", 0u, NULL};
    static const VmQuirks none;
    Vm vm;
    int rc = vm_create(&vm, kern, disk, COM1_MODE_BENCH, NULL, 0u, &none, NULL, 1);
    if (rc != 0) return rc;
    vm.com1.bench_exchange = steps;
    rc = vm_run_loop(&vm);
    *dsk_out = vm.disk_size;
    vm_destroy(&vm);
    return rc;
}

int kb_atomic_write_file(const char *path, const char *data, uint64_t dlen, const char *g1, const char *g2) {
    size_t plen = strlen(path);
    char *tmp = (char *)malloc(plen + sizeof ".tmp.XXXXXX");
    if (!tmp) return -1;
    snprintf(tmp, plen + sizeof ".tmp.XXXXXX", "%s.tmp.XXXXXX", path);
    int fd = mkostemp(tmp, O_CLOEXEC), rc = -1;
    if (fd < 0) {
        fprintf(stderr, "kvm_boot: open temp json output '%s': %s\n", tmp, strerror(errno));
    } else {
        int werr = write_all_fd(fd, (const uint8_t *)data, (size_t)dlen);
        if (close(fd) != 0 || werr != 0) {
            fprintf(stderr, "kvm_boot: write json output '%s' failed\n", path);
        } else if ((g1 && g1[0] && kb_same_inode(g1, path)) || (g2 && g2[0] && kb_same_inode(g2, path))) {
            fprintf(stderr, "kvm_boot: benchmark input and JSON destination must be distinct\n");
        } else {
            rc = rename(tmp, path);
            if (rc != 0) fprintf(stderr, "kvm_boot: rename json output '%s': %s\n", path, strerror(errno));
        }
        if (rc != 0) (void)unlink(tmp);
    }
    free(tmp);
    return rc;
}

/* ---- Script file loader, watchdog & guest execution ---- */
static int read_entire_file(const char *path, uint8_t **out_buf, size_t *out_len) {
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) {
        fprintf(stderr, "kvm_boot: open script '%s': %s\n", path, strerror(errno));
        return -1;
    }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0) {
        fprintf(stderr, "kvm_boot: invalid script file '%s' (not a regular file)\n", path);
        close(fd);
        return -1;
    }
    size_t sz = (size_t)st.st_size;
    if (sz > 16u * 1024u * 1024u) {
        fprintf(stderr, "kvm_boot: script file '%s' exceeds 16 MiB limit\n", path);
        close(fd);
        return -1;
    }
    uint8_t *buf = sz > 0u ? (uint8_t *)malloc(sz) : NULL;
    if (sz > 0u && !buf) { close(fd); return -1; }
    if (sz > 0u && pread_exact(fd, buf, sz, 0u) != 0) {
        fprintf(stderr, "kvm_boot: failed to read script '%s'\n", path);
        free(buf); close(fd);
        return -1;
    }
    close(fd);
    *out_buf = buf;
    *out_len = sz;
    return 0;
}

static int arm_script_watchdog(unsigned seconds) {
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_handler = on_stop_signal;
    if (sigaction(SIGALRM, &sa, NULL) != 0) return -1;
    sigset_t alrm_mask;
    sigemptyset(&alrm_mask);
    sigaddset(&alrm_mask, SIGALRM);
    if (sigprocmask(SIG_UNBLOCK, &alrm_mask, NULL) != 0) return -1;
    alarm(seconds);
    return 0;
}

int kb_run_guest(const char *kernel_path, const char *disk_path, const char *script_path, int has_script,
                 int blk_slot, int legacy_used, int blk_stall, int no_start_info,
                 int mask_smap, int mask_umip, int timeout_sec) {
    VmQuirks quirks = {(unsigned)blk_slot, legacy_used, blk_stall, no_start_info, mask_smap, mask_umip};
    uint8_t *script_buf = NULL;
    size_t script_len = 0;
    Com1Mode mode = COM1_MODE_INTERACTIVE;
    long script_timeout = timeout_sec;
    if (has_script) {
        if (read_entire_file(script_path, &script_buf, &script_len) != 0) return 1;
        mode = COM1_MODE_SCRIPT;
        if (script_timeout < 0) script_timeout = SCRIPT_TIMEOUT_DEFAULT;
        if (arm_script_watchdog((unsigned)script_timeout) != 0) {
            fprintf(stderr, "kvm_boot: cannot arm the script watchdog: %s\n", strerror(errno));
            free(script_buf);
            return 1;
        }
    }
    int tty_saved = 0;
    struct termios orig_tio;
    if (mode == COM1_MODE_INTERACTIVE && isatty(STDIN_FILENO)) {
        if (tcgetattr(STDIN_FILENO, &orig_tio) == 0) {
            struct termios raw = orig_tio;
            raw.c_lflag &= ~(tcflag_t)(ICANON | ECHO);
            raw.c_cc[VMIN] = 1;
            raw.c_cc[VTIME] = 0;
            if (tcsetattr(STDIN_FILENO, TCSANOW, &raw) == 0) tty_saved = 1;
        }
        struct sigaction sa;
        memset(&sa, 0, sizeof sa);
        sa.sa_handler = on_stop_signal;
        if (sigaction(SIGINT, &sa, NULL) != 0 || sigaction(SIGTERM, &sa, NULL) != 0) {
            fprintf(stderr, "kvm_boot: sigaction SIGINT/SIGTERM: %s\n", strerror(errno));
            if (tty_saved) (void)tcsetattr(STDIN_FILENO, TCSANOW, &orig_tio);
            free(script_buf);
            return 1;
        }
    }
    Vm vm;
    int rc = vm_create(&vm, kernel_path, disk_path, mode, script_buf, script_len, &quirks, NULL, 0);
    if (rc == 0) {
        rc = vm_run_loop(&vm);
        vm_destroy(&vm);
    }
    if (mode == COM1_MODE_SCRIPT) alarm(0);
    if (g_stop_signal == SIGALRM && rc != 0) {
        fprintf(stderr, "kvm_boot: watchdog: guest did not shut down within %ld s\n", script_timeout);
        rc = 1;
    }
    if (tty_saved) (void)tcsetattr(STDIN_FILENO, TCSANOW, &orig_tio);
    free(script_buf);
    return rc;
}
