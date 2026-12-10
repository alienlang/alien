/* examples/alien_os/desktop_hw/desktop_hw_vmm.c -- Bare-metal 1280x800 /dev/kvm VMM (C11, zero external deps) */
#define _GNU_SOURCE
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <limits.h>
#include <linux/kvm.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include "desktop_hw_abi.h"

#define EXIT_NO_KVM 77
#define MAX_EVENTS 256
#define MAX_LOAD_SEGS 32

typedef struct {
    uint32_t type;
    uint32_t code;
    uint32_t val;
    uint32_t time_ms;
} InpEvent;

typedef struct {
    const char *kernel_path;
    const char *kvm_dev;
    const char *floor_file;
    const char *scanout_ppm;
    const char *lock_ppm;
    const char *unlock_ppm;
    uint32_t scenario;
    uint32_t quiet_ms;
    int timeout_sec;
    int require_floor;
    InpEvent events[MAX_EVENTS];
    int ev_count;
} VmmOpts;

typedef struct {
    uint64_t fb_gpa;
    uint32_t flushes;
    uint32_t last_tag;
    int have_scanout;
    int have_lock;
    int have_unlock;
    uint8_t *scanout_rgb;
    uint8_t *lock_rgb;
    uint8_t *unlock_rgb;
} GpuState;

typedef struct {
    uint32_t cur_wctr;
    uint32_t last_status;
    uint32_t lock_ack_gen;
    uint32_t rollback_cnt;
    const char *floor_path;
} KsState;

/* ---- CRC32C (Castagnoli, poly 0x82f63b78) matching Alien bytes-crc32c ---- */
static uint32_t crc32c_bytes(const uint8_t *buf, size_t len) {
    uint32_t crc = 0xFFFFFFFFu;
    for (size_t i = 0; i < len; ++i) {
        crc ^= (uint32_t)buf[i];
        for (int b = 0; b < 8; ++b) {
            crc = (crc & 1u) ? ((crc >> 1) ^ 0x82F63B78u) : (crc >> 1);
        }
    }
    return ~crc;
}

static uint32_t get_u32_le(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static void put_u32_le(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFu);
    p[1] = (uint8_t)((v >> 8) & 0xFFu);
    p[2] = (uint8_t)((v >> 16) & 0xFFu);
    p[3] = (uint8_t)((v >> 24) & 0xFFu);
}

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static int read_all_fd(int fd, uint8_t *buf, size_t n) {
    size_t got = 0;
    while (got < n) {
        ssize_t r = read(fd, buf + got, n - got);
        if (r < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        if (r == 0) return -1;
        got += (size_t)r;
    }
    return 0;
}

static int write_all_fd(int fd, const uint8_t *buf, size_t n) {
    size_t put = 0;
    while (put < n) {
        ssize_t w = write(fd, buf + put, n - put);
        if (w < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        put += (size_t)w;
    }
    return 0;
}

static int load_floor_file(const char *path, uint32_t *wctr_out) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return -1;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size != 12) {
        close(fd);
        return -1;
    }
    uint8_t buf[12];
    if (read_all_fd(fd, buf, 12) != 0) {
        close(fd);
        return -1;
    }
    close(fd);
    if (memcmp(buf, "AOSF", 4) != 0) return -1;
    if (crc32c_bytes(buf, 8) != get_u32_le(buf + 8)) return -1;
    *wctr_out = get_u32_le(buf + 4);
    return 0;
}

static int fsync_parent_dir(const char *path) {
    char dir[PATH_MAX];
    const char *slash = strrchr(path, '/');
    if (!slash) {
        dir[0] = '.';
        dir[1] = '\0';
    } else if (slash == path) {
        dir[0] = '/';
        dir[1] = '\0';
    } else {
        size_t dlen = (size_t)(slash - path);
        if (dlen >= sizeof dir) return -1;
        memcpy(dir, path, dlen);
        dir[dlen] = '\0';
    }
    int dfd = open(dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (dfd < 0) return -1;
    int frc = fsync(dfd);
    int crc = close(dfd);
    return (frc == 0 && crc == 0) ? 0 : -1;
}

static int save_floor_file(const char *path, uint32_t wctr) {
    static unsigned tmp_seq = 0;
    if (!path || !path[0]) return 0;
    uint8_t buf[12];
    memcpy(buf, "AOSF", 4);
    put_u32_le(buf + 4, wctr);
    put_u32_le(buf + 8, crc32c_bytes(buf, 8));

    char tmp[PATH_MAX];
    int n = snprintf(tmp, sizeof tmp, "%s.tmp.%ld.%u", path, (long)getpid(), tmp_seq++);
    if (n <= 0 || (size_t)n >= sizeof tmp) return -1;

    int fd = open(tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return -1;
    int wrc = write_all_fd(fd, buf, 12);
    int frc = (wrc == 0) ? fsync(fd) : -1;
    int crc = close(fd);
    if (wrc != 0 || frc != 0 || crc != 0) {
        (void)unlink(tmp);
        return -1;
    }
    if (rename(tmp, path) != 0) {
        (void)unlink(tmp);
        return -1;
    }
    return fsync_parent_dir(path);
}

static int write_ppm_p6(const char *path, const uint8_t *rgb) {
    char hdr[64];
    int hlen = snprintf(hdr, sizeof hdr, "P6\n%u %u\n255\n", DHW_SCREEN_W, DHW_SCREEN_H);
    if (hlen <= 0 || (size_t)hlen >= sizeof hdr) return -1;
    int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return -1;
    size_t pay = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
    int rc = write_all_fd(fd, (const uint8_t *)hdr, (size_t)hlen);
    if (rc == 0) rc = write_all_fd(fd, rgb, pay);
    close(fd);
    return rc;
}

static void capture_rgba_to_rgb(const uint8_t *rgba, uint8_t *rgb) {
    const size_t npix = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H;
    for (size_t i = 0; i < npix; ++i) {
        rgb[i * 3u] = rgba[i * 4u];
        rgb[i * 3u + 1u] = rgba[i * 4u + 1u];
        rgb[i * 3u + 2u] = rgba[i * 4u + 2u];
    }
}

static int load_elf64(const char *path, uint8_t *ram, uint64_t *entry_out) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) {
        fprintf(stderr, "desktop_hw_vmm: cannot open kernel %s: %s\n", path, strerror(errno));
        return -1;
    }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < (off_t)sizeof(Elf64_Ehdr) ||
        st.st_size > 8 * 1024 * 1024) {
        fprintf(stderr, "desktop_hw_vmm: invalid kernel file %s\n", path);
        close(fd);
        return -1;
    }
    size_t fsz = (size_t)st.st_size;
    uint8_t *img = (uint8_t *)malloc(fsz);
    if (!img) {
        close(fd);
        return -1;
    }
    if (read_all_fd(fd, img, fsz) != 0) {
        free(img);
        close(fd);
        return -1;
    }
    close(fd);

    Elf64_Ehdr eh;
    memcpy(&eh, img, sizeof eh);
    if (memcmp(eh.e_ident, ELFMAG, SELFMAG) != 0 || eh.e_ident[EI_CLASS] != ELFCLASS64 ||
        eh.e_ident[EI_DATA] != ELFDATA2LSB || eh.e_ident[EI_VERSION] != EV_CURRENT ||
        eh.e_version != EV_CURRENT || eh.e_machine != EM_X86_64 || eh.e_phnum == 0 ||
        eh.e_phentsize != sizeof(Elf64_Phdr)) {
        fprintf(stderr, "desktop_hw_vmm: unsupported ELF64 header\n");
        free(img);
        return -1;
    }
    if (eh.e_phoff > fsz || (uint64_t)eh.e_phnum * sizeof(Elf64_Phdr) > fsz - eh.e_phoff) {
        fprintf(stderr, "desktop_hw_vmm: program headers out of bounds\n");
        free(img);
        return -1;
    }
    uint64_t seg_lo[MAX_LOAD_SEGS];
    uint64_t seg_hi[MAX_LOAD_SEGS];
    int seg_cnt = 0;
    int entry_in_exec = 0;
    for (uint16_t i = 0; i < eh.e_phnum; ++i) {
        Elf64_Phdr ph;
        memcpy(&ph, img + eh.e_phoff + (size_t)i * sizeof ph, sizeof ph);
        if (ph.p_type != PT_LOAD || ph.p_memsz == 0) continue;
        if (seg_cnt >= MAX_LOAD_SEGS) {
            fprintf(stderr, "desktop_hw_vmm: too many PT_LOAD segments\n");
            free(img);
            return -1;
        }
        if (ph.p_filesz > ph.p_memsz || ph.p_offset > fsz || ph.p_filesz > fsz - ph.p_offset) {
            fprintf(stderr, "desktop_hw_vmm: corrupt PT_LOAD segment %u\n", (unsigned)i);
            free(img);
            return -1;
        }
        uint64_t gpa = ph.p_paddr ? ph.p_paddr : ph.p_vaddr;
        if (gpa < DHW_KERNEL_GPA || gpa >= DHW_KERNEL_MAX_GPA || ph.p_memsz > DHW_KERNEL_MAX_GPA - gpa) {
            fprintf(stderr, "desktop_hw_vmm: PT_LOAD outside kernel aperture gpa=0x%" PRIx64 "\n", gpa);
            free(img);
            return -1;
        }
        uint64_t end_gpa = gpa + ph.p_memsz;
        for (int j = 0; j < seg_cnt; ++j) {
            if (gpa < seg_hi[j] && end_gpa > seg_lo[j]) {
                fprintf(stderr, "desktop_hw_vmm: overlapping PT_LOAD segments\n");
                free(img);
                return -1;
            }
        }
        seg_lo[seg_cnt] = gpa;
        seg_hi[seg_cnt] = end_gpa;
        ++seg_cnt;
        if ((ph.p_flags & PF_X) != 0u && eh.e_entry >= gpa && eh.e_entry < end_gpa) {
            entry_in_exec = 1;
        }
        memset(ram + gpa, 0, ph.p_memsz);
        memcpy(ram + gpa, img + ph.p_offset, ph.p_filesz);
    }
    if (!entry_in_exec || eh.e_entry < DHW_KERNEL_GPA || eh.e_entry >= DHW_KERNEL_MAX_GPA) {
        fprintf(stderr, "desktop_hw_vmm: entry point outside loaded PF_X segment\n");
        free(img);
        return -1;
    }
    *entry_out = eh.e_entry;
    free(img);
    return 0;
}

static int setup_long_mode(int vcpu_fd, uint8_t *ram, uint64_t entry_rip) {
    /* Identity-map 32 MiB via 16 x 2 MiB huge pages: PML4 -> PDPT -> PD. */
    uint64_t *pml4 = (uint64_t *)(ram + DHW_PML4_GPA);
    uint64_t *pdpt = (uint64_t *)(ram + DHW_PDPT_GPA);
    uint64_t *pd = (uint64_t *)(ram + DHW_PD_GPA);
    memset(pml4, 0, 4096);
    memset(pdpt, 0, 4096);
    memset(pd, 0, 4096);
    pml4[0] = DHW_PDPT_GPA | 0x03ull; /* P | RW */
    pdpt[0] = DHW_PD_GPA | 0x03ull;   /* P | RW */
    for (uint64_t i = 0; i < 16ull; ++i) {
        pd[i] = (i << 21) | 0x83ull;  /* P | RW | PS (2 MiB) */
    }
    /* Map MMIO aperture 0xD0000000..0xD0200000 (2 MiB uncacheable page in PDPT[3], PD2). */
    uint64_t *pd_mmio = (uint64_t *)(ram + DHW_PD_GPA + 4096ull);
    memset(pd_mmio, 0, 4096);
    pdpt[3] = (DHW_PD_GPA + 4096ull) | 0x03ull;
    pd_mmio[(0xD0000000ull - 0xC0000000ull) >> 21] = 0xD0000000ull | 0x9Bull; /* P | RW | PWT | PCD | PS */

    struct kvm_sregs sregs;
    if (ioctl(vcpu_fd, KVM_GET_SREGS, &sregs) != 0) return -1;
    sregs.cr3 = DHW_PML4_GPA;
    sregs.cr4 = (1ull << 5); /* PAE */
    sregs.cr0 = (1ull << 0) | (1ull << 1) | (1ull << 5) | (1ull << 31); /* PE | MP | NE | PG */
    sregs.efer = (1ull << 8) | (1ull << 10); /* LME | LMA */

    struct kvm_segment cs = {
        .base = 0, .limit = 0xFFFFFFFFu, .selector = 0x08, .type = 11,
        .present = 1, .dpl = 0, .db = 0, .s = 1, .l = 1, .g = 1
    };
    struct kvm_segment ds = {
        .base = 0, .limit = 0xFFFFFFFFu, .selector = 0x10, .type = 3,
        .present = 1, .dpl = 0, .db = 1, .s = 1, .l = 0, .g = 1
    };
    sregs.cs = cs;
    sregs.ds = ds;
    sregs.es = ds;
    sregs.fs = ds;
    sregs.gs = ds;
    sregs.ss = ds;
    if (ioctl(vcpu_fd, KVM_SET_SREGS, &sregs) != 0) return -1;

    struct kvm_regs regs;
    memset(&regs, 0, sizeof regs);
    regs.rip = entry_rip;
    regs.rsp = DHW_STACK_TOP_GPA;
    regs.rflags = 0x2ull;
    if (ioctl(vcpu_fd, KVM_SET_REGS, &regs) != 0) return -1;
    return 0;
}

static int parse_u32(const char *s, uint32_t *out) {
    if (!s || s[0] < '0' || s[0] > '9') return -1;
    char *end = NULL;
    errno = 0;
    unsigned long v = strtoul(s, &end, 10);
    if (errno != 0 || !end || *end != '\0' || v > 0xFFFFFFFFul) return -1;
    *out = (uint32_t)v;
    return 0;
}

static int parse_u32_field(const char **pp, char sep, uint32_t *out) {
    const char *s = *pp;
    if (!s || s[0] < '0' || s[0] > '9') return -1;
    char *end = NULL;
    errno = 0;
    unsigned long v = strtoul(s, &end, 10);
    if (errno != 0 || !end || end == s || *end != sep || v > 0xFFFFFFFFul) return -1;
    *out = (uint32_t)v;
    *pp = (sep == '\0') ? end : (end + 1);
    return 0;
}

static int add_event(VmmOpts *o, uint32_t type, uint32_t code, uint32_t val, uint32_t time_ms) {
    if (o->ev_count >= MAX_EVENTS) return -1;
    if (o->ev_count > 0 && time_ms < o->events[o->ev_count - 1].time_ms) return -1;
    o->events[o->ev_count++] = (InpEvent){type, code, val, time_ms};
    return 0;
}

static int parse_input_event_arg(VmmOpts *o, const char *arg) {
    uint32_t t = 0, c = 0, v = 0, ms = 0;
    const char *p = arg;
    if (parse_u32_field(&p, ':', &t) != 0 ||
        parse_u32_field(&p, ':', &c) != 0 ||
        parse_u32_field(&p, ':', &v) != 0 ||
        parse_u32_field(&p, '\0', &ms) != 0) {
        return -1;
    }
    return add_event(o, t, c, v, ms);
}

static int parse_passphrase_arg(VmmOpts *o, const char *arg) {
    const char *sep = strrchr(arg, ':');
    if (!sep || sep == arg) return -1;
    uint32_t ms = 0;
    if (parse_u32(sep + 1, &ms) != 0 || ms > UINT32_MAX - 10u) return -1;
    for (const char *p = arg; p < sep; ++p) {
        if (add_event(o, DHW_EV_CHAR, (uint32_t)(unsigned char)(*p), 1u, ms) != 0) return -1;
    }
    return add_event(o, DHW_EV_KEY, DHW_KEY_ENTER, 1u, ms + 10u);
}

static int parse_args(int argc, char **argv, VmmOpts *o) {
    memset(o, 0, sizeof *o);
    o->kvm_dev = "/dev/kvm";
    o->scenario = DHW_SCEN_A;
    o->quiet_ms = 400u;
    o->timeout_sec = 15;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--kernel") == 0 && i + 1 < argc) {
            o->kernel_path = argv[++i];
        } else if (strcmp(argv[i], "--kvm-dev") == 0 && i + 1 < argc) {
            o->kvm_dev = argv[++i];
        } else if (strcmp(argv[i], "--floor-file") == 0 && i + 1 < argc) {
            o->floor_file = argv[++i];
        } else if (strcmp(argv[i], "--require-floor") == 0) {
            o->require_floor = 1;
        } else if (strcmp(argv[i], "--scanout-ppm") == 0 && i + 1 < argc) {
            o->scanout_ppm = argv[++i];
        } else if (strcmp(argv[i], "--lock-ppm") == 0 && i + 1 < argc) {
            o->lock_ppm = argv[++i];
        } else if (strcmp(argv[i], "--unlock-ppm") == 0 && i + 1 < argc) {
            o->unlock_ppm = argv[++i];
        } else if (strcmp(argv[i], "--scenario") == 0 && i + 1 < argc) {
            const char *sc = argv[++i];
            if (strcmp(sc, "a") == 0) o->scenario = DHW_SCEN_A;
            else if (strcmp(sc, "b") == 0) o->scenario = DHW_SCEN_B;
            else if (strcmp(sc, "c") == 0) o->scenario = DHW_SCEN_C;
            else if (strcmp(sc, "d") == 0) o->scenario = DHW_SCEN_D;
            else return -1;
        } else if (strcmp(argv[i], "--quiet-ms") == 0 && i + 1 < argc) {
            if (parse_u32(argv[++i], &o->quiet_ms) != 0) return -1;
        } else if (strcmp(argv[i], "--timeout") == 0 && i + 1 < argc) {
            uint32_t ts = 0;
            if (parse_u32(argv[++i], &ts) != 0 || ts == 0 || ts > 120) return -1;
            o->timeout_sec = (int)ts;
        } else if (strcmp(argv[i], "--input-event") == 0 && i + 1 < argc) {
            if (parse_input_event_arg(o, argv[++i]) != 0) return -1;
        } else if (strcmp(argv[i], "--passphrase-attempt") == 0 && i + 1 < argc) {
            if (parse_passphrase_arg(o, argv[++i]) != 0) return -1;
        } else {
            return -1;
        }
    }
    if (o->require_floor && !o->floor_file) return -1;
    return o->kernel_path ? 0 : -1;
}

static int handle_gpu_mmio(GpuState *gpu, uint8_t *ram, uint64_t off, int is_write,
                           uint32_t *val, uint64_t t0_ns, uint32_t *vmm_clock_ms) {
    if (is_write) {
        if (off == DHW_GPU_REG_FB_GPA) {
            uint64_t gpa = (uint64_t)(*val);
            if (gpa + DHW_FB_BYTES > DHW_RAM_SIZE) return -1;
            gpu->fb_gpa = gpa;
            return 0;
        }
        if (off == DHW_GPU_REG_FLUSH_TAG) {
            if (gpu->fb_gpa == 0 || gpu->fb_gpa + DHW_FB_BYTES > DHW_RAM_SIZE) return -1;
            capture_rgba_to_rgb(ram + gpu->fb_gpa, gpu->scanout_rgb);
            gpu->have_scanout = 1;
            gpu->last_tag = *val;
            ++gpu->flushes;
            if (*val == DHW_TAG_LOCKED_C && gpu->lock_rgb) {
                memcpy(gpu->lock_rgb, gpu->scanout_rgb, (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u);
                gpu->have_lock = 1;
            } else if (*val == DHW_TAG_UNLOCKED_D && gpu->unlock_rgb) {
                memcpy(gpu->unlock_rgb, gpu->scanout_rgb, (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u);
                gpu->have_unlock = 1;
            }
            return 0;
        }
        return -1;
    }
    switch (off) {
    case DHW_GPU_REG_MAGIC:       *val = DHW_VIRTIO_MAGIC; return 0;
    case DHW_GPU_REG_VERSION:     *val = 2u; return 0;
    case DHW_GPU_REG_DEVICE_ID:   *val = DHW_VIRTIO_DEV_GPU; return 0;
    case DHW_GPU_REG_SCREEN_W:    *val = DHW_SCREEN_W; return 0;
    case DHW_GPU_REG_SCREEN_H:    *val = DHW_SCREEN_H; return 0;
    case DHW_GPU_REG_FB_GPA:      *val = (uint32_t)gpu->fb_gpa; return 0;
    case DHW_GPU_REG_FLUSH_COUNT: *val = gpu->flushes; return 0;
    case DHW_GPU_REG_CLOCK_MS: {
        uint64_t elapsed = (now_ns() - t0_ns) / 1000000ull;
        uint32_t cur = (elapsed > UINT32_MAX) ? UINT32_MAX : (uint32_t)elapsed;
        if (cur > *vmm_clock_ms) *vmm_clock_ms = cur;
        *val = *vmm_clock_ms;
        return 0;
    }
    default:                      *val = 0u; return 0;
    }
}

static int handle_inp_mmio(const VmmOpts *o, int *ev_idx, uint64_t off, int is_write,
                           uint32_t *val, uint32_t *vmm_clock_ms) {
    if (is_write) {
        if (off == DHW_INP_REG_POP) {
            if (*ev_idx < o->ev_count) {
                if (o->events[*ev_idx].time_ms > *vmm_clock_ms) {
                    *vmm_clock_ms = o->events[*ev_idx].time_ms;
                }
                ++(*ev_idx);
            }
            return 0;
        }
        return -1;
    }
    int ready = (*ev_idx < o->ev_count);
    switch (off) {
    case DHW_INP_REG_MAGIC:      *val = DHW_VIRTIO_MAGIC; return 0;
    case DHW_INP_REG_VERSION:    *val = 2u; return 0;
    case DHW_INP_REG_DEVICE_ID:  *val = DHW_VIRTIO_DEV_INPUT; return 0;
    case DHW_INP_REG_STATUS:     *val = ready ? DHW_INP_ST_READY : DHW_INP_ST_EOF; return 0;
    case DHW_INP_REG_EV_TYPE:    *val = ready ? o->events[*ev_idx].type : 0u; return 0;
    case DHW_INP_REG_EV_CODE:    *val = ready ? o->events[*ev_idx].code : 0u; return 0;
    case DHW_INP_REG_EV_VAL:     *val = ready ? o->events[*ev_idx].val : 0u; return 0;
    case DHW_INP_REG_EV_TIME_MS: *val = ready ? o->events[*ev_idx].time_ms : 0u; return 0;
    default:                     *val = 0u; return 0;
    }
}

static int handle_ks_mmio(KsState *ks, uint64_t off, int is_write, uint32_t *val) {
    if (is_write) {
        if (off == DHW_KS_REG_SEAL_WCTR) {
            if (*val <= ks->cur_wctr) {
                ks->last_status = DHW_KS_ERR_ROLLBACK;
                ++ks->rollback_cnt;
                return 0;
            }
            if (save_floor_file(ks->floor_path, *val) != 0) return -1;
            ks->cur_wctr = *val;
            ks->last_status = DHW_KS_OK;
            return 0;
        }
        if (off == DHW_KS_REG_LOCK_ACK) {
            ks->lock_ack_gen = *val;
            return 0;
        }
        return -1;
    }
    switch (off) {
    case DHW_KS_REG_MAGIC:        *val = DHW_KS_MAGIC; return 0;
    case DHW_KS_REG_WCTR_CUR:     *val = ks->cur_wctr; return 0;
    case DHW_KS_REG_STATUS:       *val = ks->last_status; return 0;
    case DHW_KS_REG_LOCK_ACK:     *val = ks->lock_ack_gen; return 0;
    case DHW_KS_REG_ROLLBACK_CNT: *val = ks->rollback_cnt; return 0;
    default:                      *val = 0u; return 0;
    }
}

int main(int argc, char **argv) {
    VmmOpts o;
    if (parse_args(argc, argv, &o) != 0) {
        fprintf(stderr, "Usage: desktop_hw_vmm --kernel ELF [--scenario a|b|c|d] [--floor-file FILE] "
                        "[--scanout-ppm FILE] [--lock-ppm FILE] [--unlock-ppm FILE] "
                        "[--input-event T:C:V:MS] [--passphrase-attempt STR:MS] [--quiet-ms MS]\n");
        return 2;
    }

    int kvm_fd = open(o.kvm_dev, O_RDWR | O_CLOEXEC);
    if (kvm_fd < 0) {
        fprintf(stderr, "desktop_hw_vmm: cannot open %s: %s\n", o.kvm_dev, strerror(errno));
        return EXIT_NO_KVM;
    }
    if (ioctl(kvm_fd, KVM_GET_API_VERSION, 0) != KVM_API_VERSION) {
        fprintf(stderr, "desktop_hw_vmm: unsupported KVM API version\n");
        close(kvm_fd);
        return EXIT_NO_KVM;
    }

    int vm_fd = ioctl(kvm_fd, KVM_CREATE_VM, 0);
    if (vm_fd < 0) {
        fprintf(stderr, "desktop_hw_vmm: KVM_CREATE_VM failed: %s\n", strerror(errno));
        close(kvm_fd);
        return 1;
    }

    uint8_t *ram = (uint8_t *)mmap(NULL, DHW_RAM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (ram == MAP_FAILED) {
        close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    uint64_t entry_rip = 0;
    if (load_elf64(o.kernel_path, ram, &entry_rip) != 0) {
        munmap(ram, DHW_RAM_SIZE);
        close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    DhwBootInfo bi = {DHW_BOOTINFO_MAGIC, o.scenario, o.quiet_ms, 0u};
    memcpy(ram + DHW_BOOTINFO_GPA, &bi, sizeof bi);

    struct kvm_userspace_memory_region mem = {
        .slot = 0, .flags = 0, .guest_phys_addr = 0,
        .memory_size = DHW_RAM_SIZE, .userspace_addr = (uint64_t)(uintptr_t)ram
    };
    if (ioctl(vm_fd, KVM_SET_USER_MEMORY_REGION, &mem) != 0) {
        fprintf(stderr, "desktop_hw_vmm: KVM_SET_USER_MEMORY_REGION failed\n");
        munmap(ram, DHW_RAM_SIZE);
        close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    int vcpu_fd = ioctl(vm_fd, KVM_CREATE_VCPU, 0);
    int run_sz = ioctl(kvm_fd, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (vcpu_fd < 0 || run_sz < (int)sizeof(struct kvm_run)) {
        fprintf(stderr, "desktop_hw_vmm: KVM_CREATE_VCPU failed\n");
        if (vcpu_fd >= 0) close(vcpu_fd);
        munmap(ram, DHW_RAM_SIZE);
        close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    struct kvm_run *run = (struct kvm_run *)mmap(NULL, (size_t)run_sz, PROT_READ | PROT_WRITE, MAP_SHARED, vcpu_fd, 0);
    if (run == MAP_FAILED || setup_long_mode(vcpu_fd, ram, entry_rip) != 0) {
        fprintf(stderr, "desktop_hw_vmm: vCPU long-mode setup failed\n");
        if (run != MAP_FAILED) munmap(run, (size_t)run_sz);
        close(vcpu_fd);
        munmap(ram, DHW_RAM_SIZE);
        close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    size_t rgb_bytes = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
    GpuState gpu;
    memset(&gpu, 0, sizeof gpu);
    gpu.scanout_rgb = (uint8_t *)malloc(rgb_bytes);
    gpu.lock_rgb = o.lock_ppm ? (uint8_t *)malloc(rgb_bytes) : NULL;
    gpu.unlock_rgb = o.unlock_ppm ? (uint8_t *)malloc(rgb_bytes) : NULL;
    if (!gpu.scanout_rgb || (o.lock_ppm && !gpu.lock_rgb) || (o.unlock_ppm && !gpu.unlock_rgb)) {
        fprintf(stderr, "desktop_hw_vmm: out of memory allocating scanout buffers\n");
        free(gpu.scanout_rgb); free(gpu.lock_rgb); free(gpu.unlock_rgb);
        munmap(run, (size_t)run_sz); close(vcpu_fd); munmap(ram, DHW_RAM_SIZE); close(vm_fd); close(kvm_fd);
        return 1;
    }

    KsState ks;
    memset(&ks, 0, sizeof ks);
    ks.cur_wctr = 1u;
    ks.floor_path = o.floor_file;
    if (o.floor_file && load_floor_file(o.floor_file, &ks.cur_wctr) != 0) {
        /* Fail closed if --require-floor is set OR if an existing floor file is corrupt/invalid. */
        struct stat fst;
        if (o.require_floor || lstat(o.floor_file, &fst) == 0) {
            fprintf(stderr, "desktop_hw_vmm: missing, corrupt, or invalid floor file %s\n", o.floor_file);
            free(gpu.scanout_rgb); free(gpu.lock_rgb); free(gpu.unlock_rgb);
            munmap(run, (size_t)run_sz); close(vcpu_fd); munmap(ram, DHW_RAM_SIZE); close(vm_fd); close(kvm_fd);
            return 1;
        }
    }

    int ev_idx = 0;
    int rc = 0;
    int shutdown_ok = 0;
    uint32_t vmm_clock_ms = 0u;
    uint64_t t0_ns = now_ns();
    uint64_t deadline_ns = t0_ns + (uint64_t)o.timeout_sec * 1000000000ull;

    while (!shutdown_ok) {
        if (now_ns() > deadline_ns) {
            fprintf(stderr, "desktop_hw_vmm: guest timeout after %d s\n", o.timeout_sec);
            rc = 1;
            break;
        }
        if (ioctl(vcpu_fd, KVM_RUN, 0) != 0) {
            if (errno == EINTR) continue;
            fprintf(stderr, "desktop_hw_vmm: KVM_RUN failed: %s\n", strerror(errno));
            rc = 1;
            break;
        }
        if (run->exit_reason == KVM_EXIT_IO) {
            uint8_t *p = (uint8_t *)run + run->io.data_offset;
            if (run->io.direction == KVM_EXIT_IO_OUT && run->io.port == DHW_COM1_PORT && run->io.size == 1) {
                for (uint32_t i = 0; i < run->io.count; ++i) putchar((int)p[i]);
                fflush(stdout);
            } else if (run->io.direction == KVM_EXIT_IO_OUT && run->io.port == DHW_SHUTDOWN_PORT &&
                       run->io.size == 2) {
                uint16_t v = 0;
                memcpy(&v, p, 2);
                if (v == DHW_SHUTDOWN_VAL) shutdown_ok = 1;
            } else if (run->io.direction == KVM_EXIT_IO_IN) {
                size_t io_bytes = (size_t)run->io.size * (size_t)run->io.count;
                if (run->io.data_offset < (uint64_t)run_sz &&
                    io_bytes <= (size_t)run_sz - (size_t)run->io.data_offset) {
                    memset(p, 0, io_bytes);
                }
            }
        } else if (run->exit_reason == KVM_EXIT_MMIO) {
            if (run->mmio.len != 4u) {
                fprintf(stderr, "desktop_hw_vmm: unsupported MMIO width %u at 0x%" PRIx64 "\n",
                        run->mmio.len, (uint64_t)run->mmio.phys_addr);
                rc = 1;
                break;
            }
            uint64_t addr = (uint64_t)run->mmio.phys_addr;
            uint32_t val = 0;
            if (run->mmio.is_write) memcpy(&val, run->mmio.data, 4);
            int mrc = -1;
            if (addr >= DHW_GPU_MMIO_BASE && addr < DHW_GPU_MMIO_BASE + DHW_GPU_MMIO_SIZE) {
                mrc = handle_gpu_mmio(&gpu, ram, addr - DHW_GPU_MMIO_BASE, run->mmio.is_write,
                                      &val, t0_ns, &vmm_clock_ms);
            } else if (addr >= DHW_INP_MMIO_BASE && addr < DHW_INP_MMIO_BASE + DHW_INP_MMIO_SIZE) {
                mrc = handle_inp_mmio(&o, &ev_idx, addr - DHW_INP_MMIO_BASE, run->mmio.is_write,
                                      &val, &vmm_clock_ms);
            } else if (addr >= DHW_KS_MMIO_BASE && addr < DHW_KS_MMIO_BASE + DHW_KS_MMIO_SIZE) {
                mrc = handle_ks_mmio(&ks, addr - DHW_KS_MMIO_BASE, run->mmio.is_write, &val);
            }
            if (mrc != 0) {
                fprintf(stderr, "desktop_hw_vmm: MMIO fault addr=0x%" PRIx64 " write=%u\n", addr, run->mmio.is_write);
                rc = 1;
                break;
            }
            if (!run->mmio.is_write) memcpy(run->mmio.data, &val, 4);
        } else if (run->exit_reason == KVM_EXIT_HLT) {
            fprintf(stderr, "desktop_hw_vmm: unexpected KVM_EXIT_HLT (guest halted without 0x604 shutdown)\n");
            rc = 1;
            break;
        } else {
            fprintf(stderr, "desktop_hw_vmm: unexpected KVM exit_reason=%u\n", run->exit_reason);
            rc = 1;
            break;
        }
    }

    if (rc == 0 && o.scanout_ppm) {
        if (!gpu.have_scanout || write_ppm_p6(o.scanout_ppm, gpu.scanout_rgb) != 0) {
            fprintf(stderr, "desktop_hw_vmm: failed to write scanout PPM %s\n", o.scanout_ppm);
            rc = 1;
        }
    }
    if (rc == 0 && o.lock_ppm) {
        if (!gpu.have_lock || write_ppm_p6(o.lock_ppm, gpu.lock_rgb) != 0) {
            fprintf(stderr, "desktop_hw_vmm: failed to write lock PPM %s\n", o.lock_ppm);
            rc = 1;
        }
    }
    if (rc == 0 && o.unlock_ppm) {
        if (!gpu.have_unlock || write_ppm_p6(o.unlock_ppm, gpu.unlock_rgb) != 0) {
            fprintf(stderr, "desktop_hw_vmm: failed to write unlock PPM %s\n", o.unlock_ppm);
            rc = 1;
        }
    }

    free(gpu.scanout_rgb);
    free(gpu.lock_rgb);
    free(gpu.unlock_rgb);
    munmap(run, (size_t)run_sz);
    close(vcpu_fd);
    munmap(ram, DHW_RAM_SIZE);
    close(vm_fd);
    close(kvm_fd);
    return rc;
}
