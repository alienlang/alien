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
 *   Exit 77 when opening /dev/kvm fails with ENOENT, ENODEV, EACCES or EPERM,
 *   or when a benchmark's CPU affinity requirement is not met. API and ioctl
 *   failures exit 1. The last four options are interactive or script-only quirks:
 *   move the block device to slot N, omit the status byte from used.len, never
 *   complete requests (and require a guest reset before shutdown), or enter
 *   with EBX=0.
 */
#define _GNU_SOURCE
#include "boot_bench_protocol.h"
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/kvm.h>
#include <poll.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

#include "kvm_boot_virtio.h"

#define GUEST_RAM_SIZE (UINT64_C(8) * UINT64_C(1024) * UINT64_C(1024)) /* 8 MiB */
#define GUEST_PAGE_SIZE UINT64_C(4096)
#define GUEST_PAGES (GUEST_RAM_SIZE / GUEST_PAGE_SIZE)
#define DIRTY_WORDS (GUEST_PAGES / 64u)
#define MAX_ELF_PHDRS 64u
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

#define XEN_ELFNOTE_PHYS32_ENTRY 18u
#define PVH_START_MAGIC UINT32_C(0x336ec578)
#define PVH_INFO_ADDR UINT64_C(0x6000)
/* One guest page holds the PVH tables and command line, with a single first-touch fault. */
#define PVH_MEMMAP_ADDR UINT64_C(0x6040)
#define PVH_CMDLINE_ADDR UINT64_C(0x6080)
#define PVH_LOW_END UINT64_C(0x7000) /* [0x6000, 0x7000) must stay clear of PT_LOAD. */
#define MAX_NOTE_BYTES 4096u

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
                   PVH_CMDLINE_ADDR + sizeof(ALIENFS_DEFER_CMDLINE) <= PVH_LOW_END - sizeof(uint64_t),
               "PVH boot data fits before the warm reset canary");

/* Test-only deviations from the default device model and boot ABI. */
typedef struct {
    unsigned blk_slot;
    int legacy_used_len;
    int blk_stall;
    int no_start_info;
} VmQuirks;

static volatile sig_atomic_t g_stop_signal = 0;

static void on_stop_signal(int sig) { g_stop_signal = sig; }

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
            if (errno == EINTR) continue;
            return -1;
        }
        if (n == 0) return -1;
        done += (size_t)n;
    }
    return 0;
}

static int pread_exact(int fd, void *buf, size_t len, uint64_t off) {
    uint8_t *dst = (uint8_t *)buf;
    size_t done = 0;
    while (done < len) {
        ssize_t n = pread(fd, dst + done, len - done, (off_t)(off + done));
        if (n < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        if (n == 0) return -1;
        done += (size_t)n;
    }
    return 0;
}

/* ---- Validated ELF64 PT_LOAD loader ---- */
typedef struct {
    uint64_t start;
    uint64_t end;
} MemSpan;

static uint64_t align_up_u64(uint64_t n, uint64_t al) { return (n + al - 1u) & ~(al - 1u); }

/* Scans one PT_NOTE segment for "Xen" XEN_ELFNOTE_PHYS32_ENTRY notes; conflicting notes fail. */
static int elf64_scan_pvh_note(const uint8_t *buf, uint64_t size, uint64_t al, uint64_t *entry,
                               int *found) {
    uint64_t pos = 0;
    while (pos < size) {
        if (size - pos < 12u) return -1;
        uint32_t namesz, descsz, type;
        memcpy(&namesz, buf + pos, 4);
        memcpy(&descsz, buf + pos + 4, 4);
        memcpy(&type, buf + pos + 8, 4);
        uint64_t name_off = pos + 12u;
        uint64_t name_span = align_up_u64(namesz, al);
        if (name_span > size - name_off) return -1;
        uint64_t desc_off = name_off + name_span;
        if (descsz > size - desc_off) return -1;
        if (namesz == 4u && memcmp(buf + name_off, "Xen", 4) == 0 && type == XEN_ELFNOTE_PHYS32_ENTRY) {
            uint64_t v = 0;
            if (descsz == 4u) v = vblk_rd32(buf + desc_off);
            else if (descsz == 8u) v = vblk_rd64(buf + desc_off);
            else return -1;
            if (*found && v != *entry) return -1;
            *entry = v;
            *found = 1;
        }
        pos = desc_off + align_up_u64(descsz, al);
    }
    return 0;
}

/* Resolves the PVH 32-bit entry point, which this VMM uses instead of e_entry. */
static int elf64_find_pvh_entry(int fd, uint64_t file_size, const Elf64_Phdr *phdrs, uint16_t n,
                                uint64_t *out_entry) {
    int found = 0;
    for (uint16_t i = 0; i < n; ++i) {
        const Elf64_Phdr *ph = &phdrs[i];
        if (ph->p_type != PT_NOTE) continue;
        uint8_t buf[MAX_NOTE_BYTES];
        if (ph->p_offset > file_size || ph->p_filesz > file_size - ph->p_offset ||
            ph->p_filesz > sizeof buf || pread_exact(fd, buf, (size_t)ph->p_filesz, ph->p_offset) != 0 ||
            elf64_scan_pvh_note(buf, ph->p_filesz, ph->p_align == 8u ? 8u : 4u, out_entry, &found) != 0)
            return -1;
    }
    return found ? 0 : -1;
}

typedef struct {
    uint64_t addr;
    uint64_t filesz;
    uint8_t *data;
} ElfSeg;

typedef struct {
    uint64_t entry;
    ElfSeg segs[MAX_ELF_PHDRS];
    size_t nsegs, rw_segments;
    uint64_t rw_start, rw_end;
} ElfImage;

static void elf64_image_destroy(ElfImage *img) {
    for (size_t i = 0; i < img->nsegs; ++i) free(img->segs[i].data);
    memset(img, 0, sizeof *img);
}

static void elf64_image_copy_to_ram(const ElfImage *img, uint8_t *ram) {
    for (size_t i = 0; i < img->nsegs; ++i) {
        if (img->segs[i].filesz > 0u) {
            memcpy(ram + img->segs[i].addr, img->segs[i].data, (size_t)img->segs[i].filesz);
        }
    }
}

/* Validates ELF64 headers, PVH note, and PT_LOAD bounds/non-overlap; optionally copies segments
 * directly into ram or into an in-memory ElfImage for warm-VM reloads. */
static int elf64_load_impl(const char *path, uint8_t *ram, ElfImage *img, uint64_t ram_size,
                           uint64_t *out_entry) {
    if (img != NULL) memset(img, 0, sizeof *img);
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
        fprintf(stderr, "kvm_boot: open kernel '%s': %s\n", path, strerror(errno));
        return -1;
    }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < (off_t)sizeof(Elf64_Ehdr)) {
        fprintf(stderr, "kvm_boot: invalid kernel file '%s'\n", path);
        close(fd);
        return -1;
    }
    uint64_t file_size = (uint64_t)st.st_size;

    Elf64_Ehdr eh;
    if (pread_exact(fd, &eh, sizeof eh, 0u) != 0) {
        fprintf(stderr, "kvm_boot: failed to read ELF64 header '%s'\n", path);
        close(fd);
        return -1;
    }
    if (memcmp(eh.e_ident, ELFMAG, SELFMAG) != 0 || eh.e_ident[EI_CLASS] != ELFCLASS64 ||
        eh.e_ident[EI_DATA] != ELFDATA2LSB || eh.e_ident[EI_VERSION] != EV_CURRENT ||
        eh.e_version != EV_CURRENT || eh.e_type != ET_EXEC || eh.e_machine != EM_X86_64 ||
        eh.e_ehsize != sizeof(Elf64_Ehdr) || eh.e_phentsize != sizeof(Elf64_Phdr) ||
        eh.e_phnum == 0 || eh.e_phnum > MAX_ELF_PHDRS) {
        fprintf(stderr, "kvm_boot: unsupported or invalid ELF64 header in '%s'\n", path);
        close(fd);
        return -1;
    }
    uint64_t ph_bytes = (uint64_t)eh.e_phnum * (uint64_t)sizeof(Elf64_Phdr);
    if (eh.e_phoff > file_size || ph_bytes > file_size - eh.e_phoff) {
        fprintf(stderr, "kvm_boot: ELF64 program headers out of bounds in '%s'\n", path);
        close(fd);
        return -1;
    }
    Elf64_Phdr phdrs[MAX_ELF_PHDRS];
    if (pread_exact(fd, phdrs, (size_t)ph_bytes, eh.e_phoff) != 0) {
        fprintf(stderr, "kvm_boot: failed to read ELF64 program headers '%s'\n", path);
        close(fd);
        return -1;
    }
    uint64_t entry = 0;
    if (elf64_find_pvh_entry(fd, file_size, phdrs, eh.e_phnum, &entry) != 0) {
        fprintf(stderr, "kvm_boot: '%s' has no valid Xen PVH XEN_ELFNOTE_PHYS32_ENTRY note\n", path);
        close(fd);
        return -1;
    }
    if (entry >= ram_size) {
        fprintf(stderr, "kvm_boot: PVH entry %#" PRIx64 " outside 8 MiB guest RAM\n", entry);
        close(fd);
        return -1;
    }

    MemSpan spans[MAX_ELF_PHDRS];
    size_t nspans = 0;
    int entry_covered = 0;

    for (uint16_t i = 0; i < eh.e_phnum; ++i) {
        const Elf64_Phdr *ph = &phdrs[i];
        if (ph->p_type == PT_INTERP || ph->p_type == PT_DYNAMIC) {
            fprintf(stderr, "kvm_boot: dynamic ELF64 kernel not supported ('%s')\n", path);
            goto fail;
        }
        if (ph->p_type != PT_LOAD) continue;
        if (ph->p_filesz > ph->p_memsz) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD filesz > memsz in '%s'\n", path);
            goto fail;
        }
        if (ph->p_offset > file_size || ph->p_filesz > file_size - ph->p_offset) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD file range out of bounds in '%s'\n", path);
            goto fail;
        }
        if ((ph->p_flags & (PF_W | PF_X)) == (PF_W | PF_X)) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD is both writable and executable in '%s'\n", path);
            goto fail;
        }
        if (ph->p_memsz == 0) continue;

        uint64_t addr = (ph->p_paddr != 0u) ? ph->p_paddr : ph->p_vaddr;
        if (addr < GUEST_PAGE_SIZE || addr >= ram_size || ph->p_memsz > ram_size - addr) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD [%#" PRIx64 ", +%#" PRIx64 ") outside usable 8 MiB RAM\n",
                    addr, (uint64_t)ph->p_memsz);
            goto fail;
        }
        uint64_t end = addr + ph->p_memsz;
        if (img && (vblk_ranges_overlap(addr, ph->p_memsz, WARM_GUEST_LOW_GPA, GUEST_PAGE_SIZE) ||
                    vblk_ranges_overlap(addr, ph->p_memsz, WARM_GUEST_HIGH_GPA, 2u * GUEST_PAGE_SIZE))) {
            fprintf(stderr, "kvm_boot: warm ELF PT_LOAD overlaps a benchmark witness page\n");
            goto fail;
        }
        if (addr < PVH_LOW_END && PVH_INFO_ADDR < end) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD overlaps the PVH start_info area in '%s'\n", path);
            goto fail;
        }
        for (size_t j = 0; j < nspans; ++j) {
            if (addr < spans[j].end && spans[j].start < end) {
                fprintf(stderr, "kvm_boot: overlapping ELF64 PT_LOAD segments in '%s'\n", path);
                goto fail;
            }
        }
        spans[nspans].start = addr;
        spans[nspans].end = end;
        ++nspans;

        if (ram != NULL) {
            if (ph->p_filesz > 0u && pread_exact(fd, ram + addr, (size_t)ph->p_filesz, ph->p_offset) != 0) {
                fprintf(stderr, "kvm_boot: failed to read ELF64 PT_LOAD data '%s'\n", path);
                goto fail;
            }
        } else if (img != NULL) {
            if ((ph->p_flags & PF_W) != 0u) {
                if ((ph->p_flags & (PF_R | PF_X)) != PF_R) {
                    fprintf(stderr, "kvm_boot: warm ELF needs non-executable read/write data\n");
                    goto fail;
                }
                ++img->rw_segments;
                img->rw_start = addr & ~(GUEST_PAGE_SIZE - 1u);
                img->rw_end = align_up_u64(end, GUEST_PAGE_SIZE);
            }
            ElfSeg *seg = &img->segs[img->nsegs];
            seg->addr = addr;
            seg->filesz = ph->p_filesz;
            seg->data = NULL;
            if (ph->p_filesz > 0u) {
                seg->data = (uint8_t *)malloc((size_t)ph->p_filesz);
                if (seg->data == NULL) {
                    fprintf(stderr, "kvm_boot: out of memory loading ELF64 segment '%s'\n", path);
                    goto fail;
                }
                if (pread_exact(fd, seg->data, (size_t)ph->p_filesz, ph->p_offset) != 0) {
                    fprintf(stderr, "kvm_boot: failed to read ELF64 PT_LOAD data '%s'\n", path);
                    free(seg->data);
                    seg->data = NULL;
                    goto fail;
                }
            }
            ++img->nsegs;
        }
        /* Intentionally require e_entry inside file-backed executable bytes (reject BSS-only entry). */
        if ((ph->p_flags & PF_X) != 0u && entry >= addr && entry < addr + ph->p_filesz) {
            entry_covered = 1;
        }
    }

    close(fd);
    if (nspans == 0 || !entry_covered) {
        fprintf(stderr, "kvm_boot: ELF64 '%s' missing executable PT_LOAD covering PVH entry %#" PRIx64 "\n",
                path, entry);
        if (img != NULL) elf64_image_destroy(img);
        return -1;
    }
    if (img != NULL) img->entry = entry;
    if (out_entry != NULL) *out_entry = entry;
    return 0;

fail:
    close(fd);
    if (img != NULL) elf64_image_destroy(img);
    return -1;
}

static int elf64_load_into_ram(const char *path, uint8_t *ram, uint64_t ram_size, uint64_t *out_entry) {
    return elf64_load_impl(path, ram, NULL, ram_size, out_entry);
}

static int elf64_load_image(const char *path, uint64_t ram_size, ElfImage *img) {
    return elf64_load_impl(path, NULL, img, ram_size, NULL);
}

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
                    Com1Result r = com1_bench_tx_byte(u, data[i]);
                    if (r != COM1_RES_OK) return r;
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

/* Only a missing or denied /dev/kvm is a skip; any later API or ioctl failure is a real error. */
static int kvm_err_is_unavailable(int err) {
    return err == ENOENT || err == ENODEV || err == EACCES || err == EPERM;
}

/* Opens /dev/kvm, returning the fd, or -EXIT_NO_KVM / -1 after printing the diagnostic. */
static int kvm_open_checked(void) {
    int fd = open("/dev/kvm", O_RDWR | O_CLOEXEC);
    if (fd < 0) {
        int err = errno;
        if (kvm_err_is_unavailable(err)) {
            fprintf(stderr, "[SKIP] kvm_boot: /dev/kvm unavailable: %s\n", strerror(err));
            return -EXIT_NO_KVM;
        }
        fprintf(stderr, "kvm_boot: open /dev/kvm: %s\n", strerror(err));
        return -1;
    }
    int api = ioctl(fd, KVM_GET_API_VERSION, 0);
    if (api != 12) {
        if (api < 0) fprintf(stderr, "kvm_boot: KVM_GET_API_VERSION: %s\n", strerror(errno));
        else fprintf(stderr, "kvm_boot: unsupported KVM API version %d (need 12)\n", api);
        close(fd);
        return -1;
    }
    return fd;
}

static int kvm_probe_available(void) {
    int fd = kvm_open_checked();
    if (fd < 0) return fd == -EXIT_NO_KVM ? EXIT_NO_KVM : 1;
    close(fd);
    return 0;
}

static void vm_destroy(Vm *vm) {
    if (vm->run != NULL && vm->run != MAP_FAILED) munmap(vm->run, vm->vcpu_mmap_size);
    if (vm->vcpu_fd >= 0) close(vm->vcpu_fd);
    if (vm->ram != NULL && vm->ram != MAP_FAILED) munmap(vm->ram, (size_t)GUEST_RAM_SIZE);
    if (vm->vm_fd >= 0) close(vm->vm_fd);
    if (vm->kvm_fd >= 0) close(vm->kvm_fd);
    if (vm->disk_fd >= 0) close(vm->disk_fd);
    vm->kvm_fd = vm->vm_fd = vm->vcpu_fd = vm->disk_fd = -1;
    vm->ram = NULL;
    vm->run = NULL;
}

static int vm_set_cpuid(int kvm_fd, int vcpu_fd, int warm) {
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
                    if (e.function >= 0x40000000u && e.function <= 0x4000ffffu) continue;
                    if (e.function == 0x8000000au) continue; /* Nested SVM capabilities. */
                    if (e.function == 0xau || e.function == 0x80000022u) e.eax = e.ebx = e.ecx = e.edx = 0u; /* Mask Intel/AMD PerfMonV2 PMU leaves. */
                    if (e.function == 1u) e.ecx &= ~((UINT32_C(1) << 31) | (UINT32_C(1) << 5));
                    if (e.function == 0x80000001u) e.ecx &= ~((UINT32_C(1) << 2) | (UINT32_C(1) << 23)); /* SVM + PerfCtrExtCore. */
                    cpuid->entries[keep++] = e;
                }
                cpuid->nent = keep;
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
    if (image->rw_segments != 1u || image->rw_start <= WARM_GUEST_LOW_GPA ||
        image->rw_end > WARM_GUEST_HIGH_GPA) {
        fprintf(stderr, "kvm_boot: hybrid reset requires one interior ELF writable PT_LOAD\n");
        return -1;
    }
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

static int vm_create_mode(Vm *vm, const char *kernel_path, const char *disk_path, Com1Mode mode,
                          const uint8_t *script_buf, size_t script_len, const VmQuirks *quirks,
                          ElfImage *reload, int read_only, int hybrid, int packed_tx) {
    memset(vm, 0, sizeof *vm);
    vm->kvm_fd = vm->vm_fd = vm->vcpu_fd = vm->disk_fd = -1;

    vm->kvm_fd = kvm_open_checked();
    if (vm->kvm_fd < 0) {
        int rc = vm->kvm_fd == -EXIT_NO_KVM ? EXIT_NO_KVM : 1;
        vm->kvm_fd = -1;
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
    if (reload != NULL && madvise(vm->ram, (size_t)GUEST_RAM_SIZE, MADV_DONTFORK) != 0) {
        fprintf(stderr, "kvm_boot: MADV_DONTFORK guest RAM: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }

    uint64_t entry = 0;
    if (reload != NULL) {
        if (elf64_load_image(kernel_path, GUEST_RAM_SIZE, reload) != 0) {
            vm_destroy(vm);
            return 1;
        }
        entry = reload->entry;
        elf64_image_copy_to_ram(reload, vm->ram);
    } else if (elf64_load_into_ram(kernel_path, vm->ram, GUEST_RAM_SIZE, &entry) != 0) {
        vm_destroy(vm);
        return 1;
    }

    if (vm_register_ram(vm, reload, hybrid) != 0 ||
        vblk_open_disk(disk_path, read_only, &vm->disk_fd, &vm->disk_size) != 0) {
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
    if (msz <= 0) {
        fprintf(stderr, "kvm_boot: KVM_GET_VCPU_MMAP_SIZE: %s\n", strerror(errno));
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

    if (reload) {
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
    if (vm_set_cpuid(vm->kvm_fd, vm->vcpu_fd, reload != NULL) != 0) {
        fprintf(stderr, "kvm_boot: KVM_SET_CPUID2: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }
    if (vm_init_cpu_flat32(vm->vcpu_fd, entry, start_info) != 0) {
        vm_destroy(vm);
        return 1;
    }
    return 0;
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
    for (;;) {
        if (g_stop_signal != 0) return 128 + (int)g_stop_signal;
        int rc;
        do {
            if (g_stop_signal != 0) return 128 + (int)g_stop_signal;
            rc = ioctl(vm->vcpu_fd, KVM_RUN, 0);
        } while (rc < 0 && errno == EINTR);
        if (rc < 0) {
            fprintf(stderr, "kvm_boot: KVM_RUN: %s\n", strerror(errno));
            return 1;
        }

        vm->pending_io = vm->run->exit_reason == KVM_EXIT_IO || vm->run->exit_reason == KVM_EXIT_MMIO;
        switch (vm->run->exit_reason) {
        case KVM_EXIT_IO: {
            uint64_t total_bytes = (uint64_t)vm->run->io.count * (uint64_t)vm->run->io.size;
            if (vm->run->io.data_offset > vm->vcpu_mmap_size ||
                total_bytes > vm->vcpu_mmap_size - vm->run->io.data_offset) {
                fprintf(stderr, "kvm_boot: KVM_EXIT_IO data out of kvm_run bounds\n");
                return 1;
            }
            uint8_t *data = (uint8_t *)vm->run + vm->run->io.data_offset;
            uint16_t port = vm->run->io.port;

            if (port == ACPI_PORT && vm->run->io.direction == KVM_EXIT_IO_OUT &&
                vm->run->io.size == 2u && vm->run->io.count >= 1u) {
                uint16_t val = vblk_rd16(data);
                if (val == ACPI_SHUTDOWN_VAL) {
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
                }
            } else if (port >= COM1_BASE && port <= COM1_END) {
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
            } else if (vm->run->io.direction == KVM_EXIT_IO_IN) {
                memset(data, 0xff, (size_t)total_bytes);
            }
            break;
        }

        case KVM_EXIT_MMIO: {
            vm->com1.eof_lsr_polls = 0;
            vm->com1.idle_lsr_polls = 0;
            uint64_t addr = vm->run->mmio.phys_addr;
            uint32_t len = vm->run->mmio.len;
            if (len == 0u || len > 8u || addr < VBLK_MMIO_BASE ||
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
typedef enum { FAULT_NONE, FAULT_SLOT1, FAULT_SLOT2, FAULT_HOST, FAULT_DR0, FAULT_TSC } WarmFault;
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

#include "kvm_boot_bench.h"
#include "kvm_boot_user_bench.h"

/* ---- Script file loader & interactive TTY guard ---- */
static int read_entire_file(const char *path, uint8_t **out_buf, size_t *out_len) {
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
        fprintf(stderr, "kvm_boot: open script '%s': %s\n", path, strerror(errno));
        return -1;
    }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0) {
        fprintf(stderr, "kvm_boot: invalid script file '%s'\n", path);
        close(fd);
        return -1;
    }
    size_t sz = (size_t)st.st_size;
    if (sz > 16u * 1024u * 1024u) {
        fprintf(stderr, "kvm_boot: script file '%s' exceeds 16 MiB limit\n", path);
        close(fd);
        return -1;
    }
    uint8_t *buf = (sz > 0u) ? (uint8_t *)malloc(sz) : NULL;
    if (sz > 0u && buf == NULL) {
        close(fd);
        return -1;
    }
    if (sz > 0u && pread_exact(fd, buf, sz, 0u) != 0) {
        fprintf(stderr, "kvm_boot: failed to read script '%s'\n", path);
        free(buf);
        close(fd);
        return -1;
    }
    close(fd);
    *out_buf = buf;
    *out_len = sz;
    return 0;
}

static void usage(const char *prog) {
    fprintf(stderr,
            "Usage:\n"
            "  %s --kernel ELF --disk FILE\n"
            "  %s --kernel ELF --disk FILE --script FILE\n"
            "  %s --kernel ELF --disk FILE --bench-boot [--bench-warm] --baseline PATH --json PATH\n"
            "  %s --kernel ELF --disk ALIENFS_IMG {--bench|--bench-warm} [--baseline PATH] --json PATH\n"
            "  taskset -c 12-15 %s --kernel ELF --disk EXISTING_FILE --bench-user --json PATH\n"
            "  %s --kernel ELF --disk EXISTING_FILE --bench-user-fallback --json PATH\n"
            "Test-only quirks (interactive or --script only):\n"
            "  --blk-slot N       place the block device in 512-byte slot N (0..7) at 0xfeb00000\n"
            "  --blk-legacy-used  omit the status byte from used.len\n"
            "  --blk-stall        never complete requests; require a guest reset before shutdown\n"
            "  --no-start-info    enter the PVH entry point with EBX=0\n",
            prog, prog, prog, prog, prog, prog);
}

int main(int argc, char **argv) {
    const char *kernel_path = NULL;
    const char *disk_path = NULL;
    const char *script_path = NULL;
    const char *baseline_path = NULL;
    const char *json_path = NULL;
    int bench_boot = 0;
    int bench_warm = 0;
    int bench_user = 0;
    int quirky = 0;
    VmQuirks quirks;
    memset(&quirks, 0, sizeof quirks);

    for (int i = 1; i < argc; ++i) {
        const char *arg = argv[i];
        if (strcmp(arg, "--kernel") == 0) {
            if (kernel_path != NULL || i + 1 >= argc) {
                usage(argv[0]);
                return 2;
            }
            kernel_path = argv[++i];
        } else if (strcmp(arg, "--disk") == 0) {
            if (disk_path != NULL || i + 1 >= argc) {
                usage(argv[0]);
                return 2;
            }
            disk_path = argv[++i];
        } else if (strcmp(arg, "--script") == 0) {
            if (script_path != NULL || i + 1 >= argc) {
                usage(argv[0]);
                return 2;
            }
            script_path = argv[++i];
        } else if (strcmp(arg, "--bench") == 0) {
            if (bench_boot || bench_warm) {
                usage(argv[0]);
                return 2;
            }
            bench_boot = bench_warm = 1;
        } else if (strcmp(arg, "--bench-boot") == 0) {
            if (bench_boot) {
                usage(argv[0]);
                return 2;
            }
            bench_boot = 1;
        } else if (strcmp(arg, "--bench-warm") == 0) {
            if (bench_warm) {
                usage(argv[0]);
                return 2;
            }
            bench_warm = 1;
#ifdef ALIENOS_TEST_WARM_FAULTS
        } else if (strncmp(arg, "--warm-inject-fault=", sizeof "--warm-inject-fault=" - 1u) == 0) {
            const char *kind = arg + sizeof "--warm-inject-fault=" - 1u;
            static const char *const names[] = {NULL, "slot1", "slot2", "host-bitmap", "dr0", "tsc"};
            WarmFault selected = FAULT_NONE;
            for (size_t j = 1; j < sizeof names / sizeof names[0]; ++j)
                if (strcmp(kind, names[j]) == 0) selected = (WarmFault)j;
            if (warm_fault != FAULT_NONE || selected == FAULT_NONE) {
                fprintf(stderr, "kvm_boot: unknown or repeated warm test fault\n");
                return 2;
            }
            warm_fault = selected;
#endif
        } else if (strcmp(arg, "--bench-user") == 0 || strcmp(arg, "--bench-user-fallback") == 0) {
            if (bench_user) {
                usage(argv[0]);
                return 2;
            }
            bench_user = strcmp(arg, "--bench-user-fallback") == 0 ? 2 : 1;
        } else if (strcmp(arg, "--baseline") == 0) {
            if (baseline_path != NULL || i + 1 >= argc) {
                usage(argv[0]);
                return 2;
            }
            baseline_path = argv[++i];
        } else if (strcmp(arg, "--json") == 0) {
            if (json_path != NULL || i + 1 >= argc) {
                usage(argv[0]);
                return 2;
            }
            json_path = argv[++i];
        } else if (strcmp(arg, "--blk-slot") == 0) {
            if (i + 1 >= argc || argv[i + 1][0] < '0' || argv[i + 1][0] > '7' || argv[i + 1][1] != '\0') {
                usage(argv[0]);
                return 2;
            }
            quirks.blk_slot = (unsigned)(argv[++i][0] - '0');
            quirky = 1;
        } else if (strcmp(arg, "--blk-legacy-used") == 0) {
            quirks.legacy_used_len = quirky = 1;
        } else if (strcmp(arg, "--blk-stall") == 0) {
            quirks.blk_stall = quirky = 1;
        } else if (strcmp(arg, "--no-start-info") == 0) {
            quirks.no_start_info = quirky = 1;
        } else {
            usage(argv[0]);
            return 2;
        }
    }

    int any_bench = bench_boot || bench_warm || bench_user;
    if (kernel_path == NULL || disk_path == NULL ||
#ifdef ALIENOS_TEST_WARM_FAULTS
        (warm_fault != FAULT_NONE && !bench_warm) ||
#endif
        (any_bench && (json_path == NULL || script_path != NULL || quirky)) ||
        (!any_bench && (baseline_path != NULL || json_path != NULL)) ||
        (bench_boot && !bench_warm && baseline_path == NULL) ||
        (bench_user && (bench_boot || bench_warm || baseline_path != NULL))) {
        usage(argv[0]);
        return 2;
    }
    if (bench_user) return run_user_bench(kernel_path, disk_path, json_path, bench_user == 2);

    int probe = kvm_probe_available();
    if (probe != 0) return probe;

    if (any_bench) {
        return run_bench_suite(kernel_path, disk_path, baseline_path, json_path, bench_boot, bench_warm);
    }

    uint8_t *script_buf = NULL;
    size_t script_len = 0;
    Com1Mode mode = COM1_MODE_INTERACTIVE;
    if (script_path != NULL) {
        if (read_entire_file(script_path, &script_buf, &script_len) != 0) return 1;
        mode = COM1_MODE_SCRIPT;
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
        sigaction(SIGINT, &sa, NULL);
        sigaction(SIGTERM, &sa, NULL);
    }

    Vm vm;
    int rc = vm_create(&vm, kernel_path, disk_path, mode, script_buf, script_len, &quirks, NULL, 0);
    if (rc == 0) {
        rc = vm_run_loop(&vm);
        vm_destroy(&vm);
    }

    if (tty_saved) (void)tcsetattr(STDIN_FILENO, TCSANOW, &orig_tio);
    free(script_buf);
    return rc;
}
