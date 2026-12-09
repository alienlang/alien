/* Linux/x86-64 host for the AlienOS K4 density, RPC and fault-storm benchmark. */
#define _GNU_SOURCE
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/kvm.h>
#include <pthread.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include "kvm_abi.h"
#include "kvm_policy.h"

extern const unsigned char k4_guest_elf_start[], k4_guest_elf_end[];
extern const struct k4_guest_layout k4_guest_layout;
extern const unsigned char k4_guest_layout_end[];

#define EXIT_NO_KVM   77
#define K4_ELF_MAX_PHDRS 64u
#define K4_ELF_MAX_BYTES ((uint64_t)K4_RAM + UINT64_C(0x100000))

#define PT_PRESENT    (UINT64_C(1) << 0)
#define PT_WRITE      (UINT64_C(1) << 1)
#define PT_USER       (UINT64_C(1) << 2)
#define PT_ACCESSED   (UINT64_C(1) << 5)
#define PT_DIRTY      (UINT64_C(1) << 6)
#define PT_LARGE      (UINT64_C(1) << 7)
#define PT_NX         (UINT64_C(1) << 63)
#define PT_ADDRESS    UINT64_C(0x000ffffffffff000)
#define PT_LARGE_SIZE (UINT64_C(1) << 21)
#define CR0_PAGING    (UINT64_C(1) << 31)
#define CR0_WP        (UINT64_C(1) << 16)
#define CR4_PAE       (UINT64_C(1) << 5)
#define CR4_LA57      (UINT64_C(1) << 12)
#define CR4_PCIDE     (UINT64_C(1) << 17)
#define EFER_SCE      (UINT64_C(1) << 0)
#define EFER_LME      (UINT64_C(1) << 8)
#define EFER_LMA      (UINT64_C(1) << 10)
#define EFER_NXE      (UINT64_C(1) << 11)

enum {
    PT_ENTRIES = 512,
    USER_PML4_SLOT = K4_USER_BASE >> 39,
    READY_BOOT = K4_NDOMAIN,
    PREFAULT_MAX_CONSECUTIVE_STALLS = 64,
    PREFAULT_MAX_TOTAL_STALLS = 256,
};
enum prefault_state {
    PREFAULT_UNSUPPORTED = 0,
    PREFAULT_ON = 1,
    PREFAULT_PARTIAL = 2,
};
_Static_assert(K4_PAGE == PT_ENTRIES * sizeof(uint64_t), "x86-64 table size");
_Static_assert(K4_USER_BASE == (UINT64_C(1) << 39), "K4 user table indices");
_Static_assert(K4_RAM % PT_LARGE_SIZE == 0 && K4_RAM / PT_LARGE_SIZE <= PT_ENTRIES,
               "boot identity map fits one page directory");
_Static_assert(K4_DOMAIN_ROOTS + K4_DOMAIN_ROOTS_BYTES <= K4_ENTRY &&
               K4_ENTRY < K4_USER_CODE_PAGE &&
               K4_USER_CODE_PAGE + K4_PAGE <= K4_SAMPLES &&
               K4_SAMPLES + K4_RPC_BUF_BYTES <= K4_RESPONSES &&
               K4_RESPONSES + K4_RPC_BUF_BYTES <= K4_IRQ_TOP - K4_PAGE &&
               K4_IRQ_TOP < K4_STACK_TOP - K4_PAGE &&
               K4_STACK_TOP <= K4_FIRST_FREE,
               "host static region order must stay strictly ascending");
_Static_assert(K4_RAM == 33554432, "K4_RAM must match k4_write_pte physical RAM bound");

struct k4_elf_span {
    uint64_t lo, hi, file_hi, pg_lo, pg_hi, off;
    uint32_t flags;
};

struct k4_elf_image {
    uint8_t *owned_buf;       /* non-NULL when loaded from an external --kernel file */
    const uint8_t *buf;       /* validated ELF64 bytes (embedded or owned_buf) */
    size_t buf_size;
    uint8_t *rx_pages;        /* zero-padded staged RX bytes for READY integrity memcmp */
    size_t rx_pages_size;
    size_t nspans;
    struct k4_elf_span spans[K4_ELF_MAX_PHDRS];
    struct k4_guest_layout layout;
};

struct k4_opts {
    const char *kernel_path;
    const char *kvm_dev;
    uint64_t mode;
    uint64_t io_case;
    uint64_t timeout_sec;
    bool custom_kvm_dev;
    bool has_io_case;
};

struct guest {
    int kvm, vm, vcpu;
    unsigned char *ram;
    struct kvm_run *run;
    size_t run_size;
    volatile struct k4_shared *shared;
    struct k4_elf_image img;
    uint64_t launch_start_ns;
    uint64_t text_end;
    uint64_t syscall_entry;
    uint64_t bss_start;
    uint64_t bss_size;
    uint64_t heap_mapped_end;
    uint64_t image_pages_end;
    uint64_t prefault_requested_bytes;
    uint64_t prefault_bytes;
    unsigned int tsc_khz;
    enum prefault_state prefault_state;
    bool ram_allocated;
    bool can_prefault;
    bool static_mapped;
    bool heap_mapped;
    bool has_smep;
    bool has_smap;
    bool has_umip;
};

static void k4_elf_image_destroy(struct k4_elf_image *img) {
    if (!img)
        return;
    free(img->rx_pages);
    free(img->owned_buf);
    memset(img, 0, sizeof(*img));
}

static void guest_init(struct guest *g) {
    memset(g, 0, sizeof(*g));
    g->kvm = -1;
    g->vm = -1;
    g->vcpu = -1;
}

struct k4_watchdog {
    pthread_mutex_t mu;
    pthread_cond_t cv;
    pthread_t thread;
    pthread_t main_thread;
    struct kvm_run *run;
    uint64_t timeout_sec;
    bool started;
    bool stop;
    atomic_int timed_out;
};

static struct k4_watchdog g_wd = {
    .mu = PTHREAD_MUTEX_INITIALIZER,
    .run = NULL,
    .timeout_sec = 0u,
    .started = false,
    .stop = false,
    .timed_out = 0,
};

static void k4_on_kick(int sig) { (void)sig; }

static void *k4_watchdog_main(void *arg) {
    (void)arg;
    struct timespec dl;
    clock_gettime(CLOCK_MONOTONIC, &dl);
    dl.tv_sec += (time_t)g_wd.timeout_sec;
    pthread_mutex_lock(&g_wd.mu);
    while (!g_wd.stop) {
        int rc = pthread_cond_timedwait(&g_wd.cv, &g_wd.mu, &dl);
        if (rc == ETIMEDOUT) {
            atomic_store_explicit(&g_wd.timed_out, 1, memory_order_release);
            if (g_wd.run)
                __atomic_store_n(&g_wd.run->immediate_exit, 1, __ATOMIC_RELEASE);
            pthread_kill(g_wd.main_thread, SIGUSR1);
            struct timespec grace;
            clock_gettime(CLOCK_MONOTONIC, &grace);
            grace.tv_sec += 1;
            while (!g_wd.stop) {
                if (pthread_cond_timedwait(&g_wd.cv, &g_wd.mu, &grace) == ETIMEDOUT) {
                    static const char msg[] = "kvm_host: guest run timed out\n";
                    ssize_t ignored = write(STDERR_FILENO, msg, sizeof(msg) - 1u);
                    (void)ignored;
                    _exit(124);
                }
            }
            break;
        }
    }
    pthread_mutex_unlock(&g_wd.mu);
    return NULL;
}

static void k4_watchdog_start(uint64_t secs) {
    if (secs == 0u)
        return;
    pthread_condattr_t attr;
    if (pthread_condattr_init(&attr) != 0 ||
        pthread_condattr_setclock(&attr, CLOCK_MONOTONIC) != 0 ||
        pthread_cond_init(&g_wd.cv, &attr) != 0) {
        fprintf(stderr, "kvm_host: cannot initialize watchdog condvar\n");
        exit(EXIT_FAILURE);
    }
    pthread_condattr_destroy(&attr);
    g_wd.main_thread = pthread_self();
    g_wd.timeout_sec = secs;
    g_wd.stop = false;
    atomic_store(&g_wd.timed_out, 0);
    if (pthread_create(&g_wd.thread, NULL, k4_watchdog_main, NULL) != 0) {
        fprintf(stderr, "kvm_host: cannot start watchdog thread\n");
        exit(EXIT_FAILURE);
    }
    g_wd.started = true;
}

static void k4_watchdog_stop(void) {
    if (!g_wd.started || pthread_equal(pthread_self(), g_wd.thread))
        return;
    pthread_mutex_lock(&g_wd.mu);
    g_wd.stop = true;
    g_wd.run = NULL;
    pthread_cond_broadcast(&g_wd.cv);
    pthread_mutex_unlock(&g_wd.mu);
    pthread_join(g_wd.thread, NULL);
    pthread_cond_destroy(&g_wd.cv);
    g_wd.started = false;
}

static void k4_set_vcpu_sigmask(int vcpu_fd) {
    sigset_t kicks, cur;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    int mask_err = pthread_sigmask(SIG_SETMASK, NULL, &cur);
    if (mask_err != 0) {
        fprintf(stderr, "kvm_host: pthread_sigmask query: %s\n", strerror(mask_err));
        exit(EXIT_FAILURE);
    }
    sigdelset(&cur, SIGUSR1);
    _Static_assert(sizeof(sigset_t) >= 8, "sigset_t >= 8 bytes");
    union {
        struct kvm_signal_mask sm;
        uint8_t raw[sizeof(struct kvm_signal_mask) + 8];
    } smbuf;
    memset(&smbuf, 0, sizeof(smbuf));
    smbuf.sm.len = 8;
    memcpy(smbuf.sm.sigset, &cur, 8);
    if (ioctl(vcpu_fd, KVM_SET_SIGNAL_MASK, &smbuf.sm) != 0) {
        fprintf(stderr, "kvm_host: KVM_SET_SIGNAL_MASK failed (%s); falling back to SIG_UNBLOCK\n",
                strerror(errno));
        mask_err = pthread_sigmask(SIG_UNBLOCK, &kicks, NULL);
        if (mask_err != 0) {
            fprintf(stderr, "kvm_host: pthread_sigmask SIG_UNBLOCK: %s\n", strerror(mask_err));
            exit(EXIT_FAILURE);
        }
    }
}

static void guest_close(struct guest *g) {
    if (!g)
        return;
    pthread_mutex_lock(&g_wd.mu);
    if (g_wd.run == g->run)
        g_wd.run = NULL;
    pthread_mutex_unlock(&g_wd.mu);
    if (g->run != NULL && g->run != MAP_FAILED && g->run_size > 0) {
        munmap(g->run, g->run_size);
        g->run = NULL;
    }
    if (g->vcpu >= 0) {
        close(g->vcpu);
        g->vcpu = -1;
    }
    if (g->vm >= 0) {
        close(g->vm);
        g->vm = -1;
    }
    if (g->ram != NULL && g->ram != MAP_FAILED) {
        munmap(g->ram, K4_RAM);
        g->ram = NULL;
    }
    if (g->kvm >= 0) {
        close(g->kvm);
        g->kvm = -1;
    }
    k4_elf_image_destroy(&g->img);
}

static _Noreturn void guest_fatal(struct guest *g, const char *what);

static _Noreturn void fatal(struct guest *g, const char *what) {
    fprintf(stderr, "kvm_host: %s\n", what);
    guest_close(g);
    exit(EXIT_FAILURE);
}

static _Noreturn void sys_fatal(struct guest *g, const char *what) {
    const int err = errno;
    fprintf(stderr, "kvm_host: %s: %s\n", what, strerror(err));
    guest_close(g);
    exit(EXIT_FAILURE);
}

static _Noreturn void no_kvm_exit(struct guest *g, const char *what, int err) {
    if (err != 0)
        fprintf(stderr, "kvm_host: %s: %s\n", what, strerror(err));
    else
        fprintf(stderr, "kvm_host: %s\n", what);
    guest_close(g);
    exit(EXIT_NO_KVM);
}

static _Noreturn void probe_skip(struct guest *g, const char *what) {
    printf("skip: %s\n", what);
    const int rc = fflush(stdout);
    guest_close(g);
    if (rc == EOF)
        exit(EXIT_FAILURE);
    exit(EXIT_SUCCESS);
}

static uint64_t now_ns(struct guest *g) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC_RAW, &ts) == -1)
        sys_fatal(g, "CLOCK_MONOTONIC_RAW");
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

static uint64_t align_up_page(uint64_t value) {
    return (value + K4_PAGE - 1) & ~(uint64_t)(K4_PAGE - 1);
}

/* ---- Pre-/dev/kvm ELF64 validate-then-copy loader ---- */
static bool k4_elf_extract_layout(const uint8_t *buf, size_t size, const Elf64_Ehdr *eh,
                                  struct k4_guest_layout *out, const char **err) {
    if (eh->e_shnum == 0 || eh->e_shentsize != sizeof(Elf64_Shdr) ||
        eh->e_shstrndx >= eh->e_shnum) {
        *err = "missing or invalid ELF64 section headers for .k4_layout";
        return false;
    }
    const uint64_t sh_bytes = (uint64_t)eh->e_shnum * (uint64_t)sizeof(Elf64_Shdr);
    if (eh->e_shoff < sizeof(*eh) || eh->e_shoff > size || sh_bytes > size - eh->e_shoff) {
        *err = "ELF64 section header table out of bounds";
        return false;
    }
    Elf64_Shdr shstr;
    memcpy(&shstr, buf + eh->e_shoff + (uint64_t)eh->e_shstrndx * sizeof(Elf64_Shdr), sizeof(shstr));
    if (shstr.sh_type != SHT_STRTAB || shstr.sh_offset > size ||
        shstr.sh_size == 0 || shstr.sh_size > size - shstr.sh_offset) {
        *err = "invalid ELF64 .shstrtab section";
        return false;
    }
    const uint8_t *strtab = buf + shstr.sh_offset;
    bool found = false;
    for (uint16_t i = 0; i < eh->e_shnum; ++i) {
        Elf64_Shdr sh;
        memcpy(&sh, buf + eh->e_shoff + (uint64_t)i * sizeof(Elf64_Shdr), sizeof(sh));
        if (sh.sh_name >= shstr.sh_size)
            continue;
        const size_t max_len = (size_t)(shstr.sh_size - sh.sh_name);
        if (strnlen((const char *)(strtab + sh.sh_name), max_len) == max_len) {
            *err = "unterminated ELF64 section name in .shstrtab";
            return false;
        }
        if (strcmp((const char *)(strtab + sh.sh_name), ".k4_layout") != 0)
            continue;
        if (found) {
            *err = "duplicate .k4_layout metadata section";
            return false;
        }
        if (sh.sh_type != SHT_PROGBITS || sh.sh_size != sizeof(*out) ||
            sh.sh_offset > size || sh.sh_size > size - sh.sh_offset) {
            *err = "invalid .k4_layout metadata section bounds or size";
            return false;
        }
        memcpy(out, buf + sh.sh_offset, sizeof(*out));
        found = true;
    }
    if (found)
        return true;
    *err = "missing .k4_layout metadata section";
    return false;
}

static bool k4_validate_layout_struct(const struct k4_guest_layout *l,
                                      const struct k4_elf_span *rx,
                                      const struct k4_elf_span *rw,
                                      const char **err) {
    const uint64_t image_pages_end = align_up_page(rw->file_hi);
    if (l->magic != K4_LAYOUT_MAGIC || l->version != K4_LAYOUT_VERSION) {
        *err = "invalid guest layout metadata header";
        return false;
    }
    if (l->entry != K4_ENTRY || l->user_page != K4_USER_CODE_PAGE) {
        *err = "guest entry or user page mismatch";
        return false;
    }
    if (l->user_end <= l->user_page || l->user_end - l->user_page > K4_PAGE ||
        l->user_page < rx->lo || l->user_end > rx->file_hi) {
        *err = "guest user code page outside file-backed RX segment";
        return false;
    }
    if ((l->text_end % K4_PAGE) != 0 || l->text_end != rx->pg_hi ||
        l->text_end < l->user_page + K4_PAGE || l->text_end >= l->image_end) {
        *err = "guest W^X text boundary does not match RX segment";
        return false;
    }
    if (rw->lo != l->text_end || l->image_end != rw->file_hi || l->image_end <= rw->lo) {
        *err = "guest RW segment does not match linker image end";
        return false;
    }
    if ((l->bss_start % K4_PAGE) != 0 || l->bss_start != image_pages_end ||
        l->bss_end <= l->bss_start || l->bss_end > K4_SAMPLES ||
        (l->bss_page_end % K4_PAGE) != 0 ||
        l->bss_page_end != align_up_page(l->bss_end) || l->bss_page_end != rw->pg_hi) {
        *err = "guest BSS metadata invalid or misaligned with RW segment";
        return false;
    }

    /* Host-side assertion for strict ascending static region order:
     * domains -> pt0 -> entry -> user -> text_end -> bss -> samples -> responses -> irq -> stack -> heap. */
    if (!(K4_GDT + K4_PAGE <= K4_DOMAIN_ROOTS &&
          K4_DOMAIN_ROOTS + K4_DOMAIN_ROOTS_BYTES <= K4_PT0 &&
          K4_PT0 + K4_PAGE <= l->entry &&
          l->entry < l->user_page &&
          l->user_page + K4_PAGE <= l->text_end &&
          l->text_end < l->bss_start &&
          l->bss_start < l->bss_page_end &&
          l->bss_page_end <= K4_SAMPLES &&
          K4_SAMPLES + K4_RPC_BUF_BYTES <= K4_RESPONSES &&
          K4_RESPONSES + K4_RPC_BUF_BYTES <= K4_IRQ_TOP - K4_PAGE &&
          K4_IRQ_TOP <= K4_STACK_TOP - K4_STACK_BYTES &&
          K4_STACK_TOP <= K4_FIRST_FREE &&
          K4_FIRST_FREE + K4_HEAP_MAX_DENSITY_BYTES <= K4_RAM)) {
        *err = "guest layout violates ascending region order";
        return false;
    }

    if (l->syscall_entry < l->user_page + K4_PAGE || l->syscall_entry >= rx->file_hi) {
        *err = "guest SYSCALL entry outside verified supervisor text";
        return false;
    }
    return true;
}

static bool k4_elf_validate_buf(const uint8_t *buf, size_t size,
                                const struct k4_guest_layout *embedded_layout,
                                struct k4_elf_image *out, const char **err) {
    if (!buf || size < sizeof(Elf64_Ehdr) || size > K4_ELF_MAX_BYTES) {
        *err = "kernel image is empty or outside plausible ELF64 size";
        return false;
    }
    Elf64_Ehdr eh;
    memcpy(&eh, buf, sizeof(eh));
    if (memcmp(eh.e_ident, ELFMAG, SELFMAG) != 0 || eh.e_ident[EI_CLASS] != ELFCLASS64 ||
        eh.e_ident[EI_DATA] != ELFDATA2LSB || eh.e_ident[EI_VERSION] != EV_CURRENT ||
        eh.e_version != EV_CURRENT || eh.e_type != ET_EXEC || eh.e_machine != EM_X86_64 ||
        eh.e_ehsize != sizeof(Elf64_Ehdr) || eh.e_phentsize != sizeof(Elf64_Phdr)) {
        *err = "invalid ELF64 header (expected ELF64 LSB x86-64 ET_EXEC)";
        return false;
    }
    if (eh.e_phnum == 0 || eh.e_phnum > K4_ELF_MAX_PHDRS) {
        *err = "bad ELF64 program header count";
        return false;
    }
    const uint64_t ph_bytes = (uint64_t)eh.e_phnum * (uint64_t)sizeof(Elf64_Phdr);
    if (eh.e_phoff < sizeof(eh) || eh.e_phoff > size || ph_bytes > size - eh.e_phoff) {
        *err = "ELF64 program header table out of bounds";
        return false;
    }

    size_t nspans = 0;
    unsigned rx_count = 0, rw_count = 0;
    size_t rx_idx = 0, rw_idx = 0;
    bool entry_covered = false;

    for (uint16_t i = 0; i < eh.e_phnum; ++i) {
        Elf64_Phdr ph;
        memcpy(&ph, buf + eh.e_phoff + (uint64_t)i * sizeof(Elf64_Phdr), sizeof(ph));
        if (ph.p_offset > size || ph.p_filesz > size - ph.p_offset) {
            *err = "ELF64 phdr file span out of bounds";
            return false;
        }
        if (ph.p_type == PT_INTERP || ph.p_type == PT_DYNAMIC ||
            ph.p_type == PT_TLS || ph.p_type == PT_SHLIB) {
            *err = "unexpected PT_INTERP/PT_DYNAMIC/PT_TLS segment";
            return false;
        }
        if (ph.p_type != PT_LOAD)
            continue;
        if (ph.p_filesz > ph.p_memsz) {
            *err = "PT_LOAD filesz > memsz";
            return false;
        }
        if ((ph.p_flags & ~(uint32_t)(PF_R | PF_W | PF_X)) != 0u) {
            *err = "PT_LOAD has unsupported p_flags bits";
            return false;
        }
        if ((ph.p_flags & (PF_W | PF_X)) == (PF_W | PF_X)) {
            *err = "W+X PT_LOAD segment";
            return false;
        }
        if ((ph.p_flags & PF_R) == 0u) {
            *err = "PT_LOAD without PF_R";
            return false;
        }
        if (ph.p_memsz == 0u) {
            *err = "empty PT_LOAD segment";
            return false;
        }
        if (ph.p_align < K4_PAGE || (ph.p_align & (ph.p_align - 1u)) != 0u) {
            *err = "PT_LOAD p_align is not a power of two >= 4096";
            return false;
        }
        if (((ph.p_offset ^ ph.p_vaddr) & (ph.p_align - 1u)) != 0u) {
            *err = "PT_LOAD p_offset not congruent to p_vaddr modulo p_align";
            return false;
        }
        const uint64_t addr = ph.p_paddr;
        if (ph.p_vaddr != addr) {
            *err = "PT_LOAD not identity-linked (p_vaddr != p_paddr)";
            return false;
        }
        if (addr < K4_PAGE) {
            *err = "PT_LOAD below page 0x1000";
            return false;
        }
        if (addr >= K4_RAM || ph.p_memsz > K4_RAM - addr) {
            *err = "PT_LOAD out of guest RAM";
            return false;
        }
        if (addr < K4_ENTRY) {
            *err = "PT_LOAD overlaps reserved low control pages";
            return false;
        }
        const uint64_t end = addr + ph.p_memsz;
        if (end > K4_SAMPLES) {
            *err = "PT_LOAD overlaps reserved sample/stack/heap region";
            return false;
        }
        const uint64_t pg_lo = addr & ~(uint64_t)(K4_PAGE - 1u);
        const uint64_t pg_hi = align_up_page(end);
        for (size_t j = 0; j < nspans; ++j) {
            const struct k4_elf_span *prev = &out->spans[j];
            if (addr < prev->hi && prev->lo < end) {
                *err = "overlapping PT_LOAD segments";
                return false;
            }
            if (pg_lo < prev->pg_hi && prev->pg_lo < pg_hi &&
                ((ph.p_flags ^ prev->flags) & (PF_W | PF_X)) != 0u) {
                *err = "PT_LOAD segments with conflicting W/X share a 4 KiB page";
                return false;
            }
        }
        out->spans[nspans] = (struct k4_elf_span){
            .lo = addr,
            .hi = end,
            .file_hi = addr + ph.p_filesz,
            .pg_lo = pg_lo,
            .pg_hi = pg_hi,
            .off = ph.p_offset,
            .flags = ph.p_flags,
        };
        if (ph.p_flags == (PF_R | PF_X)) {
            rx_idx = nspans;
            ++rx_count;
            if (eh.e_entry >= addr && eh.e_entry < addr + ph.p_filesz)
                entry_covered = true;
        } else if (ph.p_flags == (PF_R | PF_W)) {
            rw_idx = nspans;
            ++rw_count;
        } else {
            *err = "PT_LOAD has unexpected permission combination (expected RX or RW)";
            return false;
        }
        ++nspans;
    }

    if (!entry_covered) {
        *err = "entry point not covered by file-backed executable PT_LOAD";
        return false;
    }
    if (eh.e_entry != K4_ENTRY) {
        *err = "ELF64 e_entry mismatch (expected 0x10000)";
        return false;
    }
    if (rx_count != 1u || rw_count != 1u || nspans != 2u ||
        out->spans[rx_idx].lo != K4_ENTRY ||
        out->spans[rx_idx].pg_hi > out->spans[rw_idx].pg_lo) {
        *err = "invalid K4 RX/RW PT_LOAD segment layout";
        return false;
    }

    struct k4_guest_layout parsed_layout;
    if (!k4_elf_extract_layout(buf, size, &eh, &parsed_layout, err))
        return false;
    if (embedded_layout != NULL &&
        memcmp(&parsed_layout, embedded_layout, sizeof(parsed_layout)) != 0) {
        *err = "embedded .k4_layout disagrees with host .rodata layout metadata";
        return false;
    }
    if (!k4_validate_layout_struct(&parsed_layout, &out->spans[rx_idx],
                                   &out->spans[rw_idx], err))
        return false;

    const size_t rx_pages_size = (size_t)(out->spans[rx_idx].pg_hi - K4_ENTRY);
    uint8_t *rx_pages = calloc(1, rx_pages_size);
    if (!rx_pages) {
        *err = "cannot allocate staged RX verification buffer";
        return false;
    }
    const size_t rx_filesz = (size_t)(out->spans[rx_idx].file_hi - out->spans[rx_idx].lo);
    memcpy(rx_pages, buf + out->spans[rx_idx].off, rx_filesz);

    out->buf = buf;
    out->buf_size = size;
    out->rx_pages = rx_pages;
    out->rx_pages_size = rx_pages_size;
    out->nspans = nspans;
    out->layout = parsed_layout;
    return true;
}

/* Read an external --kernel ELF64 image completely before validating or opening /dev/kvm.
 * O_NONBLOCK ensures a FIFO fails the regular-file check instead of blocking open(). */
static bool k4_elf_load_file(const char *path, struct k4_elf_image *out, const char **err) {
    k4_elf_image_destroy(out);
    const int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) {
        *err = "cannot open kernel ELF image";
        return false;
    }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) ||
        st.st_size < (off_t)sizeof(Elf64_Ehdr) || (uint64_t)st.st_size > K4_ELF_MAX_BYTES) {
        close(fd);
        *err = "kernel image is not a regular file of a plausible size";
        return false;
    }
    const size_t size = (size_t)st.st_size;
    uint8_t *buf = malloc(size);
    if (!buf) {
        close(fd);
        *err = "cannot allocate host buffer for kernel ELF image";
        return false;
    }
    size_t done = 0;
    while (done < size) {
        const ssize_t n = read(fd, buf + done, size - done);
        if (n < 0) {
            if (errno == EINTR)
                continue;
            free(buf);
            close(fd);
            *err = "read error on kernel ELF image";
            return false;
        }
        if (n == 0)
            break;
        done += (size_t)n;
    }
    unsigned char extra = 0;
    ssize_t tail;
    do {
        tail = read(fd, &extra, 1);
    } while (tail < 0 && errno == EINTR);
    close(fd);
    if (done != size || tail != 0) {
        free(buf);
        *err = "short or concurrent-growth read on kernel ELF image";
        return false;
    }
    out->owned_buf = buf;
    if (!k4_elf_validate_buf(buf, size, NULL, out, err)) {
        k4_elf_image_destroy(out);
        return false;
    }
    return true;
}

static bool k4_elf_load_embedded(struct k4_elf_image *out, const char **err) {
    k4_elf_image_destroy(out);
    const uintptr_t elf_start = (uintptr_t)k4_guest_elf_start;
    const uintptr_t elf_end = (uintptr_t)k4_guest_elf_end;
    const uintptr_t layout_start = (uintptr_t)&k4_guest_layout;
    const uintptr_t layout_end = (uintptr_t)k4_guest_layout_end;
    if (elf_end <= elf_start) {
        *err = "embedded guest ELF image is empty";
        return false;
    }
    if (layout_end <= layout_start ||
        layout_end - layout_start != sizeof(struct k4_guest_layout)) {
        *err = "embedded guest layout metadata size mismatch";
        return false;
    }
    if (!k4_elf_validate_buf(k4_guest_elf_start, (size_t)(elf_end - elf_start),
                             &k4_guest_layout, out, err)) {
        k4_elf_image_destroy(out);
        return false;
    }
    return true;
}

static void k4_elf_copy_to_ram(const struct k4_elf_image *img, unsigned char *ram) {
    for (size_t i = 0; i < img->nspans; ++i) {
        const struct k4_elf_span *s = &img->spans[i];
        const size_t filesz = (size_t)(s->file_hi - s->lo);
        if (filesz > 0)
            memcpy(ram + s->lo, img->buf + s->off, filesz);
    }
}

static void guest_cpuid(struct guest *g, const struct k4_opts *opts) {
    /* Grow only on E2BIG; inspect leaf 7 for SMEP, SMAP, and UMIP before configuring CR4. */
    for (unsigned int n = 128; n <= 4096; n *= 2) {
        struct kvm_cpuid2 *cpuid = calloc(1, sizeof(*cpuid) + n * sizeof(cpuid->entries[0]));
        if (!cpuid)
            sys_fatal(g, "allocating CPUID table");
        cpuid->nent = n;
        if (ioctl(g->kvm, KVM_GET_SUPPORTED_CPUID, cpuid) == 0) {
            for (uint32_t i = 0; i < cpuid->nent; ++i) {
                const struct kvm_cpuid_entry2 *e = &cpuid->entries[i];
                if (e->function == 7u && e->index == 0u) {
                    g->has_smep = (e->ebx & (1u << 7)) != 0u;
                    g->has_smap = (e->ebx & (1u << 20)) != 0u;
                    g->has_umip = (e->ecx & (1u << 2)) != 0u;
                    break;
                }
            }
            if (ioctl(g->vcpu, KVM_SET_CPUID2, cpuid) == -1) {
                free(cpuid);
                sys_fatal(g, "KVM_SET_CPUID2");
            }
            free(cpuid);
            if (!g->has_smep || !g->has_smap) {
                if (opts->mode == K4_PROBE && !opts->custom_kvm_dev)
                    probe_skip(g, "KVM guest CPUID lacks required SMEP/SMAP");
                no_kvm_exit(g, "KVM guest CPUID lacks required SMEP/SMAP", 0);
            }
            return;
        }
        if (errno != E2BIG) {
            free(cpuid);
            sys_fatal(g, "KVM_GET_SUPPORTED_CPUID");
        }
        free(cpuid);
    }
    fatal(g, "KVM_GET_SUPPORTED_CPUID: more than 4096 entries");
}

static const char *prefault_state_name(struct guest *g, enum prefault_state state) {
    switch (state) {
    case PREFAULT_ON: return "on";
    case PREFAULT_UNSUPPORTED: return "unsupported";
    case PREFAULT_PARTIAL: return "partial";
    }
    fatal(g, "invalid prefault state");
}

/* Verify that a freshly backed host range is completely zeroed. Called only on
 * already-populated ranges so it never faults extra pages or alters residency. */
static void host_verify_zero_range(struct guest *g, uint64_t gpa, uint64_t size) {
    if (!size || (gpa % K4_PAGE) || (size % K4_PAGE) || gpa > K4_RAM || size > K4_RAM - gpa)
        fatal(g, "invalid range for host zero validation");
    const uint64_t *p = (const void *)(g->ram + gpa);
    __asm__ volatile("" : "+r"(p) :: "memory");
    const size_t nwords = (size_t)(size / sizeof(*p));
    uint64_t acc = 0;
    for (size_t i = 0; i < nwords; i += 4)
        acc |= p[i] | p[i + 1] | p[i + 2] | p[i + 3];
    if (acc != 0)
        fatal(g, "fresh anonymous guest memory failed zero invariant");
}

/* Centralize the single-use MAP_PRIVATE|MAP_ANONYMOUS guest RAM allocation.
 * Linux guarantees fresh private anonymous pages start zeroed on first backing;
 * single-use enforcement ensures guest RAM is never shared or reused across VMs. */
static void guest_alloc_fresh_ram(struct guest *g) {
    if (g->ram != NULL || g->ram_allocated)
        fatal(g, "guest RAM allocation violates single-use invariant");

    /* Do not pre-fault this mapping: density measures the working set at READY. */
    void *mem = mmap(NULL, K4_RAM, PROT_READ | PROT_WRITE,
                     MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (mem == MAP_FAILED)
        sys_fatal(g, "mmap guest RAM");
    if (madvise(mem, K4_RAM, MADV_NOHUGEPAGE) == -1 && errno != EINVAL) {
        munmap(mem, K4_RAM);
        sys_fatal(g, "MADV_NOHUGEPAGE for guest RAM");
    }

    g->ram = mem;
    g->ram_allocated = true;
}

static void guest_apply_validated_layout(struct guest *g) {
    const struct k4_guest_layout *l = &g->img.layout;
    g->text_end = l->text_end;
    g->syscall_entry = l->syscall_entry;
    g->image_pages_end = align_up_page(l->image_end);
    g->bss_start = l->bss_start;
    g->bss_size = l->bss_page_end - l->bss_start;
}

static void guest_probe_prefault(struct guest *g) {
    g->can_prefault = false;
    g->prefault_state = PREFAULT_UNSUPPORTED;
#if defined(KVM_CAP_PRE_FAULT_MEMORY) && defined(KVM_PRE_FAULT_MEMORY)
    int ext_fd = g->kvm;
#ifdef KVM_CAP_CHECK_EXTENSION_VM
    int vm_ext = ioctl(g->kvm, KVM_CHECK_EXTENSION, KVM_CAP_CHECK_EXTENSION_VM);
    if (vm_ext == -1)
        sys_fatal(g, "KVM_CHECK_EXTENSION(KVM_CAP_CHECK_EXTENSION_VM)");
    if (vm_ext < 0)
        fatal(g, "KVM_CHECK_EXTENSION(KVM_CAP_CHECK_EXTENSION_VM): negative return");
    if (vm_ext > 0)
        ext_fd = g->vm;
#endif
    int cap = ioctl(ext_fd, KVM_CHECK_EXTENSION, KVM_CAP_PRE_FAULT_MEMORY);
    if (cap == -1) {
        if (errno == ENOSYS || errno == EOPNOTSUPP)
            return;
        sys_fatal(g, "KVM_CHECK_EXTENSION(KVM_CAP_PRE_FAULT_MEMORY)");
    }
    if (cap < 0)
        fatal(g, "KVM_CHECK_EXTENSION(KVM_CAP_PRE_FAULT_MEMORY): negative return");
    if (cap > 0) {
        g->can_prefault = true;
        g->prefault_state = PREFAULT_ON;
    }
#endif
}

static void guest_verify_prefault_accounting(struct guest *g) {
    if (g->prefault_state == PREFAULT_ON) {
        if (g->prefault_requested_bytes == 0 ||
            g->prefault_bytes != g->prefault_requested_bytes)
            fatal(g, "prefault state on does not match prefaulted byte count");
    } else if (g->prefault_state == PREFAULT_UNSUPPORTED) {
        if (g->prefault_bytes != 0)
            fatal(g, "prefault state unsupported recorded prefaulted bytes");
    } else if (g->prefault_state == PREFAULT_PARTIAL) {
        if (g->prefault_bytes >= g->prefault_requested_bytes)
            fatal(g, "prefault state partial recorded complete prefault coverage");
    } else {
        fatal(g, "invalid prefault provenance state");
    }
}

static void guest_prefault_npt(struct guest *g, uint64_t gpa, uint64_t size) {
    if (!size)
        return;
    if ((gpa % K4_PAGE) || (size % K4_PAGE) || gpa > K4_RAM || size > K4_RAM - gpa)
        fatal(g, "KVM_PRE_FAULT_MEMORY: invalid guest range");
    g->prefault_requested_bytes += size;
#if defined(KVM_CAP_PRE_FAULT_MEMORY) && defined(KVM_PRE_FAULT_MEMORY)
    if (!g->can_prefault)
        return;

    struct kvm_pre_fault_memory pf = { .gpa = gpa, .size = size, .flags = 0 };
    const uint64_t max_progress_steps = size / K4_PAGE;
    uint64_t progress_steps = 0;
    unsigned consecutive_stalls = 0;
    unsigned total_stalls = 0;

    while (pf.size > 0) {
        const uint64_t before_size = pf.size;
        const uint64_t before_gpa = pf.gpa;
        errno = 0;
        const int rc = ioctl(g->vcpu, KVM_PRE_FAULT_MEMORY, &pf);
        const int err = errno;

        if (rc != 0 && rc != -1)
            fatal(g, "KVM_PRE_FAULT_MEMORY: unexpected ioctl return value");
        if (pf.flags != 0 ||
            (pf.padding[0] | pf.padding[1] | pf.padding[2] | pf.padding[3] | pf.padding[4]) != 0)
            fatal(g, "KVM_PRE_FAULT_MEMORY: malformed flags or padding update");
        if (pf.size > before_size || pf.gpa < before_gpa ||
            pf.gpa - before_gpa != before_size - pf.size ||
            (pf.gpa % K4_PAGE) != 0 || (pf.size % K4_PAGE) != 0)
            fatal(g, "KVM_PRE_FAULT_MEMORY: malformed progress update");

        const uint64_t advanced = before_size - pf.size;
        if (rc == 0) {
            if (advanced == 0)
                fatal(g, "KVM_PRE_FAULT_MEMORY: zero progress on success");
            g->prefault_bytes += advanced;
            consecutive_stalls = 0;
            if (++progress_steps > max_progress_steps)
                fatal(g, "KVM_PRE_FAULT_MEMORY: progress step bound exceeded");
            continue;
        }

        if (err == ENOSYS || err == EOPNOTSUPP) {
            if (advanced != 0)
                fatal(g, "KVM_PRE_FAULT_MEMORY: progress reported with unsupported error");
            g->can_prefault = false;
            g->prefault_state =
                (g->prefault_bytes > 0 || g->prefault_state == PREFAULT_PARTIAL)
                    ? PREFAULT_PARTIAL
                    : PREFAULT_UNSUPPORTED;
            return;
        }
        if (err == EINTR || err == EAGAIN) {
            if (advanced > 0) {
                g->prefault_bytes += advanced;
                consecutive_stalls = 0;
                if (++progress_steps > max_progress_steps)
                    fatal(g, "KVM_PRE_FAULT_MEMORY: progress step bound exceeded");
            } else if (++consecutive_stalls >= PREFAULT_MAX_CONSECUTIVE_STALLS ||
                       ++total_stalls >= PREFAULT_MAX_TOTAL_STALLS) {
                g->prefault_state = PREFAULT_PARTIAL;
                return;
            }
            continue;
        }

        if (err == 0)
            fatal(g, "KVM_PRE_FAULT_MEMORY: ioctl failed with errno=0");
        errno = err;
        sys_fatal(g, "KVM_PRE_FAULT_MEMORY");
    }
#endif
}

static void guest_populate_range(struct guest *g, uint64_t gpa, uint64_t size) {
    if (!size || (gpa % K4_PAGE) || (size % K4_PAGE) || gpa > K4_RAM || size > K4_RAM - gpa)
        fatal(g, "invalid guest populate range");
    bool backed = false;
#ifdef MADV_POPULATE_WRITE
    int rc;
    do {
        rc = madvise(g->ram + gpa, size, MADV_POPULATE_WRITE);
    } while (rc == -1 && errno == EINTR);
    if (rc == 0)
        backed = true;
    else if (errno != EINVAL && errno != ENOSYS)
        sys_fatal(g, "MADV_POPULATE_WRITE");
#endif
    if (!backed) {
        for (uint64_t off = 0; off < size; off += K4_PAGE)
            ((volatile unsigned char *)g->ram)[gpa + off] |= 0;
    }
    guest_prefault_npt(g, gpa, size);
}

static void guest_validate_map_ranges(struct guest *g, uint64_t mode,
                                      const struct k4_map_range *ranges, uint64_t count,
                                      bool *out_is_heap, uint64_t *out_expected_heap) {
    if (mode != K4_DENSITY && mode != K4_RPC && mode != K4_STORM)
        guest_fatal(g, "mode must not request range mapping");
    if (!count || count > K4_MAX_MAP_RANGES)
        guest_fatal(g, "invalid guest range mapping count");

    const bool is_heap = ranges[0].gpa >= K4_FIRST_FREE;
    if (!is_heap && g->static_mapped)
        guest_fatal(g, "repeated static guest mapping request");
    if (is_heap && g->heap_mapped)
        guest_fatal(g, "repeated heap guest mapping request");

    const uint64_t max_heap_end = K4_FIRST_FREE +
        (mode == K4_RPC ? K4_HEAP_MAX_RPC_BYTES : K4_HEAP_MAX_DENSITY_BYTES);
    uint64_t prev_end = 0;
    uint64_t expected_heap = g->heap_mapped_end;
    for (uint64_t i = 0; i < count; ++i) {
        const uint64_t gpa = ranges[i].gpa;
        const uint64_t size = ranges[i].size;
        if (!size || (gpa % K4_PAGE) || (size % K4_PAGE) || gpa > K4_RAM ||
            size > K4_RAM - gpa || (i > 0 && gpa < prev_end))
            guest_fatal(g, "invalid or overlapping guest mapping range");
        if ((gpa >= K4_FIRST_FREE) != is_heap)
            guest_fatal(g, "mixed static and heap guest mapping request");

        const uint64_t end = gpa + size;
        if (is_heap) {
            if (gpa != expected_heap || end > max_heap_end)
                guest_fatal(g, "invalid or out-of-bounds guest heap mapping request");
            expected_heap = end;
        } else {
            const bool ok =
                (gpa == g->bss_start && size == g->bss_size) ||
                (gpa == K4_IRQ_TOP - K4_PAGE && size == K4_PAGE) ||
                (mode == K4_DENSITY && gpa == K4_DOMAIN_ROOTS && size == K4_DOMAIN_ROOTS_BYTES) ||
                (mode == K4_RPC &&
                 ((gpa == K4_SAMPLES && size == K4_RPC_BUF_BYTES) ||
                  (gpa == K4_RESPONSES && size == K4_RPC_BUF_BYTES)));
            if (!ok)
                guest_fatal(g, "disallowed static guest mapping range");
        }
        prev_end = end;
    }

    *out_is_heap = is_heap;
    *out_expected_heap = expected_heap;
}

static void guest_map_ranges(struct guest *g, uint64_t mode) {
    const uint64_t count = g->shared->map_count;
    if (!count || count > K4_MAX_MAP_RANGES)
        guest_fatal(g, "invalid guest range mapping count");

    struct k4_map_range ranges[K4_MAX_MAP_RANGES];
    for (uint64_t i = 0; i < count; ++i) {
        ranges[i].gpa = g->shared->map_ranges[i].gpa;
        ranges[i].size = g->shared->map_ranges[i].size;
    }

    bool is_heap = false;
    uint64_t expected_heap = g->heap_mapped_end;
    guest_validate_map_ranges(g, mode, ranges, count, &is_heap, &expected_heap);

    for (uint64_t i = 0; i < count; ++i)
        guest_populate_range(g, ranges[i].gpa, ranges[i].size);

    if (is_heap) {
        g->heap_mapped_end = expected_heap;
        g->heap_mapped = true;
    } else {
        g->static_mapped = true;
    }
    g->shared->map_count = 0;
}

static void guest_memory(struct guest *g, const struct k4_opts *opts) {
    guest_apply_validated_layout(g);
    guest_alloc_fresh_ram(g);

    const uint64_t boot_len = K4_GDT + K4_PAGE - K4_SHARED;
    host_verify_zero_range(g, K4_SHARED, boot_len);
    host_verify_zero_range(g, K4_PT0, K4_PAGE);

    g->shared = (void *)(g->ram + K4_SHARED);
    g->shared->mode = opts->mode;
    g->shared->io_case = opts->io_case;
    k4_elf_copy_to_ram(&g->img, g->ram);

    *(uint64_t *)(g->ram + K4_PML4) = K4_PDPT | PT_PRESENT | PT_WRITE;
    *(uint64_t *)(g->ram + K4_PDPT) = K4_PD | PT_PRESENT | PT_WRITE;
    uint64_t *pt0 = (void *)(g->ram + K4_PT0);
    /* PDE 0 (0x000000..0x1fffff): unmap NULL page 0, map code/rodata R+X, and data/tables/bss R+W+NX. */
    pt0[0] = 0;
    for (size_t slot = 1; slot < PT_ENTRIES; ++slot) {
        const uint64_t addr = (uint64_t)slot * K4_PAGE;
        const bool is_code = (addr >= K4_ENTRY && addr < g->text_end);
        pt0[slot] = addr | PT_PRESENT | (is_code ? 0 : (PT_WRITE | PT_NX));
    }
    uint64_t *pd = (void *)(g->ram + K4_PD);
    pd[0] = K4_PT0 | PT_PRESENT | PT_WRITE;
    /* PDE 1..15 (0x200000..K4_RAM): RPC buffers, stacks, and 24 MiB domain heap are strictly NX. */
    for (uint64_t addr = PT_LARGE_SIZE; addr < K4_RAM; addr += PT_LARGE_SIZE)
        pd[addr / PT_LARGE_SIZE] = addr | PT_PRESENT | PT_WRITE | PT_LARGE | PT_NX;

    const uint64_t gdt[] = {
        0, UINT64_C(0x00af9b000000ffff), UINT64_C(0x00cf93000000ffff),
        UINT64_C(0x00cff3000000ffff), UINT64_C(0x00affb000000ffff), 0, 0,
    };
    memcpy(g->ram + K4_GDT, gdt, sizeof(gdt));

    struct kvm_userspace_memory_region region = {
        .slot = 0, .guest_phys_addr = 0, .memory_size = K4_RAM,
        .userspace_addr = (uintptr_t)g->ram,
    };
    if (ioctl(g->vm, KVM_SET_USER_MEMORY_REGION, &region) == -1)
        sys_fatal(g, "KVM_SET_USER_MEMORY_REGION");
}

static void guest_long_mode(struct guest *g) {
    struct kvm_sregs s;
    if (ioctl(g->vcpu, KVM_GET_SREGS, &s) == -1)
        sys_fatal(g, "KVM_GET_SREGS");

    s.cs = (struct kvm_segment){
        .limit = UINT32_MAX, .selector = 0x08, .type = 11,
        .present = 1, .s = 1, .l = 1, .g = 1,
    };
    s.ds = (struct kvm_segment){
        .limit = UINT32_MAX, .selector = 0x10, .type = 3,
        .present = 1, .db = 1, .s = 1, .g = 1,
    };
    s.es = s.fs = s.gs = s.ss = s.ds;
    s.gdt.base = K4_GDT;
    s.gdt.limit = 7 * sizeof(uint64_t) - 1; /* The guest fills TSS slots 5 and 6. */
    s.idt.base = 0;
    s.idt.limit = 0;
    s.cr0 = 0x80010033u; /* PG | WP | NE | ET | MP | PE */
    s.cr3 = K4_PML4;
    s.cr4 = CR4_PAE | (UINT64_C(1) << 9) | (UINT64_C(1) << 10) | K4_CR4_SMEP | K4_CR4_SMAP |
            (g->has_umip ? K4_CR4_UMIP : 0u);
    s.efer = EFER_SCE | EFER_LME | EFER_LMA | EFER_NXE;
    if (ioctl(g->vcpu, KVM_SET_SREGS, &s) == -1)
        sys_fatal(g, "KVM_SET_SREGS");

    struct kvm_regs regs = { .rip = K4_ENTRY, .rsp = K4_STACK_TOP, .rflags = 2 };
    if (ioctl(g->vcpu, KVM_SET_REGS, &regs) == -1)
        sys_fatal(g, "KVM_SET_REGS");
}

static bool is_no_kvm_open_errno(int err) {
    return err == ENOENT || err == ENODEV || err == ENXIO ||
           err == EACCES || err == EPERM || err == EISDIR || err == ENOTDIR;
}

static bool is_no_kvm_vm_errno(int err) {
    return err == ENODEV || err == ENXIO || err == EOPNOTSUPP ||
           err == EBUSY || err == EACCES || err == EPERM || err == ENOTTY;
}

static void guest_open(struct guest *g, const struct k4_opts *opts) {
    if (opts->mode == K4_DENSITY)
        g->launch_start_ns = now_ns(g);

    const char *elf_err = NULL;
    const bool elf_ok = opts->kernel_path
        ? k4_elf_load_file(opts->kernel_path, &g->img, &elf_err)
        : k4_elf_load_embedded(&g->img, &elf_err);
    if (!elf_ok) {
        fprintf(stderr, "kvm_host: cannot load ELF64 guest kernel: %s\n",
                elf_err ? elf_err : "invalid ELF64 image");
        guest_close(g);
        exit(EXIT_FAILURE);
    }

    g->kvm = open(opts->kvm_dev, O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    if (g->kvm == -1) {
        const int err = errno;
        if (is_no_kvm_open_errno(err)) {
            if (opts->mode == K4_PROBE && !opts->custom_kvm_dev)
                probe_skip(g, "/dev/kvm unavailable");
            no_kvm_exit(g, "open /dev/kvm unavailable", err);
        }
        errno = err;
        sys_fatal(g, "open /dev/kvm");
    }
    struct stat kst;
    if (fstat(g->kvm, &kst) != 0 || !S_ISCHR(kst.st_mode)) {
        if (opts->mode == K4_PROBE && !opts->custom_kvm_dev)
            probe_skip(g, "KVM device is not a character device");
        no_kvm_exit(g, "KVM device is not a character device", 0);
    }
    int api = ioctl(g->kvm, KVM_GET_API_VERSION, 0);
    if (api == -1) {
        const int err = errno;
        if (err == ENOTTY || err == EINVAL)
            no_kvm_exit(g, "KVM_GET_API_VERSION unavailable", err);
        errno = err;
        sys_fatal(g, "KVM_GET_API_VERSION");
    }
    if (api != KVM_API_VERSION)
        fatal(g, "KVM API version mismatch");

    g->vm = ioctl(g->kvm, KVM_CREATE_VM, 0);
    if (g->vm == -1) {
        const int err = errno;
        if (is_no_kvm_vm_errno(err)) {
            if (opts->mode == K4_PROBE && !opts->custom_kvm_dev)
                probe_skip(g, "KVM_CREATE_VM unavailable");
            no_kvm_exit(g, "KVM_CREATE_VM unavailable", err);
        }
        errno = err;
        sys_fatal(g, "KVM_CREATE_VM");
    }
    int tss_cap = ioctl(g->kvm, KVM_CHECK_EXTENSION, KVM_CAP_SET_TSS_ADDR);
    if (tss_cap == -1)
        sys_fatal(g, "KVM_CHECK_EXTENSION(KVM_CAP_SET_TSS_ADDR)");
    /* VMX reserves three pages outside the guest RAM, after its default identity-map page. */
    if (tss_cap && ioctl(g->vm, KVM_SET_TSS_ADDR, 0xfffbd000UL) == -1)
        sys_fatal(g, "KVM_SET_TSS_ADDR");

    guest_memory(g, opts);
    g->vcpu = ioctl(g->vm, KVM_CREATE_VCPU, 0);
    if (g->vcpu == -1)
        sys_fatal(g, "KVM_CREATE_VCPU");
    int run_size = ioctl(g->kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (run_size == -1)
        sys_fatal(g, "KVM_GET_VCPU_MMAP_SIZE");
    if (run_size < 0 || (size_t)run_size < sizeof(*g->run))
        fatal(g, "KVM_GET_VCPU_MMAP_SIZE: kvm_run mapping too small");
    g->run_size = (size_t)run_size;
    g->run = mmap(NULL, g->run_size, PROT_READ | PROT_WRITE, MAP_SHARED, g->vcpu, 0);
    if (g->run == MAP_FAILED) {
        g->run = NULL;
        sys_fatal(g, "mmap kvm_run");
    }
    k4_set_vcpu_sigmask(g->vcpu);
    pthread_mutex_lock(&g_wd.mu);
    g_wd.run = g->run;
    if (atomic_load_explicit(&g_wd.timed_out, memory_order_acquire))
        __atomic_store_n(&g->run->immediate_exit, 1, __ATOMIC_RELEASE);
    pthread_mutex_unlock(&g_wd.mu);

    guest_cpuid(g, opts);
    guest_long_mode(g);
    g->heap_mapped_end = K4_FIRST_FREE;
    guest_probe_prefault(g);
    /* Populate NPT only for pages guest_memory already wrote plus the initial stack page. */
    guest_prefault_npt(g, K4_SHARED, K4_GDT + K4_PAGE - K4_SHARED);
    guest_prefault_npt(g, K4_PT0, K4_PAGE);
    guest_prefault_npt(g, K4_ENTRY, g->image_pages_end - K4_ENTRY);
    guest_populate_range(g, K4_STACK_TOP - K4_PAGE, K4_PAGE);
    host_verify_zero_range(g, K4_STACK_TOP - K4_PAGE, K4_PAGE);
}

static unsigned int guest_tsc_khz(struct guest *g, const struct k4_opts *opts) {
    int cap = ioctl(g->kvm, KVM_CHECK_EXTENSION, KVM_CAP_GET_TSC_KHZ);
    if (cap == -1)
        sys_fatal(g, "KVM_CHECK_EXTENSION(KVM_CAP_GET_TSC_KHZ)");
    if (!cap) {
        if (opts->mode == K4_PROBE && !opts->custom_kvm_dev)
            probe_skip(g, "KVM guest TSC frequency query unavailable");
        fatal(g, "KVM guest TSC frequency query unavailable");
    }
    int khz = ioctl(g->vcpu, KVM_GET_TSC_KHZ, 0);
    if (khz == -1) {
        /* Documented by KVM_GET_TSC_KHZ: the host TSC is unstable. */
        if (errno == EIO && opts->mode == K4_PROBE && !opts->custom_kvm_dev)
            probe_skip(g, "KVM host TSC is unstable");
        sys_fatal(g, "KVM_GET_TSC_KHZ");
    }
    if (khz <= 0)
        fatal(g, "KVM_GET_TSC_KHZ: nonpositive guest frequency");
    return (unsigned int)khz;
}

static _Noreturn void guest_fatal(struct guest *g, const char *what) {
    const struct kvm_run *r = g->run;
    fprintf(stderr, "kvm_host: %s (KVM exit=%" PRIu32 ", guest error=%" PRIu64
                    ", detail=%#" PRIx64,
            what, r ? r->exit_reason : 0u,
            g->shared ? g->shared->error : 0u,
            g->shared ? g->shared->detail : 0u);
    struct kvm_regs regs;
    if (g->vcpu >= 0 && ioctl(g->vcpu, KVM_GET_REGS, &regs) == 0)
        fprintf(stderr, ", rip=%#" PRIx64, (uint64_t)regs.rip);
    if (r) {
        if (r->exit_reason == KVM_EXIT_FAIL_ENTRY)
            fprintf(stderr, ", hardware_reason=%#" PRIx64,
                    (uint64_t)r->fail_entry.hardware_entry_failure_reason);
        else if (r->exit_reason == KVM_EXIT_INTERNAL_ERROR)
            fprintf(stderr, ", suberror=%" PRIu32, r->internal.suberror);
        else if (r->exit_reason == KVM_EXIT_MMIO)
            fprintf(stderr, ", mmio_addr=%#" PRIx64, (uint64_t)r->mmio.phys_addr);
        else if (r->exit_reason == KVM_EXIT_IO)
            fprintf(stderr, ", port=%#x, direction=%u, size=%u, count=%" PRIu32,
                    (unsigned)r->io.port, (unsigned)r->io.direction,
                    (unsigned)r->io.size, r->io.count);
    }
    fputs(")\n", stderr);
    guest_close(g);
    exit(EXIT_FAILURE);
}

static void guest_run(struct guest *g, uint64_t mode, unsigned char expected,
                      uint64_t *stop_ns) {
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    for (;;) {
        if (atomic_load_explicit(&g_wd.timed_out, memory_order_acquire)) {
            fprintf(stderr, "kvm_host: guest run timed out\n");
            guest_close(g);
            exit(124);
        }
        int rc;
        do {
            rc = ioctl(g->vcpu, KVM_RUN, 0);
            if (rc == -1 && errno == EINTR) {
                struct timespec zero = {0, 0};
                (void)sigtimedwait(&kicks, NULL, &zero);
                if (atomic_load_explicit(&g_wd.timed_out, memory_order_acquire)) {
                    fprintf(stderr, "kvm_host: guest run timed out\n");
                    guest_close(g);
                    exit(124);
                }
            }
        } while (rc == -1 && errno == EINTR);
        if (rc == -1)
            sys_fatal(g, "KVM_RUN");
        if (stop_ns)
            *stop_ns = now_ns(g);

        const struct kvm_run *r = g->run;
        if (r->exit_reason != KVM_EXIT_IO)
            guest_fatal(g, "expected guest status I/O");
        if (!k4_io_allowed(r->io.port, r->io.direction, r->io.size, r->io.count)) {
            if (r->io.port != (uint16_t)K4_PORT)
                guest_fatal(g, "access to an unmodeled I/O port");
            if (r->io.direction != KVM_EXIT_IO_OUT)
                guest_fatal(g, "disallowed I/O port direction");
            guest_fatal(g, "disallowed I/O access width or count");
        }
        if (!k4_io_payload_valid(r, g->run_size))
            guest_fatal(g, "kvm_run I/O payload out of bounds");
        const unsigned char status = ((const unsigned char *)r)[r->io.data_offset];
        if (status == K4_FAIL || g->shared->error)
            guest_fatal(g, "guest reported failure");
        if (g->shared->mode != mode)
            guest_fatal(g, "guest changed benchmark mode");
        if (status == K4_MAP_RANGES &&
            (mode == K4_DENSITY || mode == K4_RPC || mode == K4_STORM) &&
            (mode != K4_DENSITY || expected == K4_READY)) {
            guest_map_ranges(g, mode);
            continue;
        }
        if (status != expected) {
            char message[96];
            snprintf(message, sizeof(message), "unexpected guest status %u (expected %u)",
                     (unsigned)status, (unsigned)expected);
            guest_fatal(g, message);
        }
        break;
    }
}

struct memory_rollup { uint64_t pss_kib, rss_kib; };

static struct memory_rollup memory_rollup(struct guest *g) {
    FILE *file = fopen("/proc/self/smaps_rollup", "re");
    if (!file)
        sys_fatal(g, "open /proc/self/smaps_rollup");
    struct memory_rollup result = {0};
    bool have_pss = false, have_rss = false;
    char line[256], unit[4];
    while (fgets(line, sizeof(line), file)) {
        if (sscanf(line, "Pss: %" SCNu64 " %3s", &result.pss_kib, unit) == 2)
            have_pss = strcmp(unit, "kB") == 0;
        else if (sscanf(line, "Rss: %" SCNu64 " %3s", &result.rss_kib, unit) == 2)
            have_rss = strcmp(unit, "kB") == 0;
    }
    if (ferror(file)) {
        fclose(file);
        sys_fatal(g, "read /proc/self/smaps_rollup");
    }
    if (fclose(file) == EOF)
        sys_fatal(g, "close /proc/self/smaps_rollup");
    if (!have_pss || !have_rss || !result.pss_kib || result.pss_kib > result.rss_kib)
        fatal(g, "/proc/self/smaps_rollup: invalid PSS/RSS");
    return result;
}

static uint64_t guest_resident_kib(struct guest *g) {
    unsigned char resident[K4_RAM / K4_PAGE];
    if (mincore(g->ram, K4_RAM, resident) == -1)
        sys_fatal(g, "mincore guest memory at READY");
    uint64_t pages = 0;
    for (size_t i = 0; i < sizeof(resident); ++i)
        pages += resident[i] & 1u;
    return pages * (K4_PAGE / 1024);
}

static uint64_t cycles_to_ns(struct guest *g, uint64_t cycles) {
    /* Use the guest TSC frequency, not the host's nominal CPU frequency. */
    const __uint128_t ns = (__uint128_t)cycles * 1000000u / g->tsc_khz;
    if (ns > UINT64_MAX)
        guest_fatal(g, "guest time overflows nanosecond output");
    return (uint64_t)ns;
}

_Static_assert(K4_DOMAIN_ROOTS % sizeof(uint64_t) == 0 &&
               K4_DOMAIN_ROOTS + K4_NDOMAIN * sizeof(uint64_t) <= K4_ENTRY &&
               K4_ENTRY < K4_RAM, "root manifest fits before the guest image");
_Static_assert(K4_DOMAIN_PAGES == 6, "four page tables and two private leaves per domain");

struct ready_walk {
    struct guest *g;
    unsigned domain;
    bool seen[K4_RAM / K4_PAGE];
};

static _Noreturn void ready_mapping_error(const struct ready_walk *walk, const char *table,
                                          size_t slot, uint64_t value, const char *reason) {
    char message[160];
    if (walk->domain == READY_BOOT)
        snprintf(message, sizeof(message), "READY boot %s[%zu]=%#" PRIx64 ": %s",
                 table, slot, value, reason);
    else
        snprintf(message, sizeof(message), "READY domain %u %s[%zu]=%#" PRIx64 ": %s",
                 walk->domain, table, slot, value, reason);
    guest_fatal(walk->g, message);
}

static void ready_expect_entry(const struct ready_walk *walk, const char *table,
                               size_t slot, uint64_t entry, uint64_t expected, uint64_t hw) {
    /* Match every other bit too: no software, cache, global, PAT or reserved bits. */
    if ((entry & ~hw) != expected)
        ready_mapping_error(walk, table, slot, entry, "unexpected mapping or flags");
}

static void ready_empty_tail(const struct ready_walk *walk, const char *name,
                             const uint64_t *table, size_t first_unused) {
    for (size_t slot = first_unused; slot < PT_ENTRIES; ++slot)
        ready_expect_entry(walk, name, slot, table[slot], 0, 0);
}

static const uint64_t *ready_table(struct guest *g, uint64_t addr) {
    if (addr % K4_PAGE || addr > K4_RAM - K4_PAGE)
        guest_fatal(g, "READY page table outside aligned guest RAM");
    return (const void *)(g->ram + addr);
}

static uint64_t ready_claim_frame(struct ready_walk *walk, const char *table,
                                  size_t slot, uint64_t addr) {
    if (addr % K4_PAGE || addr < K4_FIRST_FREE || addr > K4_RAM - K4_PAGE)
        ready_mapping_error(walk, table, slot, addr, "private frame outside aligned guest heap");
    const size_t page = addr / K4_PAGE;
    if (walk->seen[page])
        ready_mapping_error(walk, table, slot, addr, "aliased private frame");
    walk->seen[page] = true;
    return addr;
}

static uint64_t ready_private_entry(struct ready_walk *walk, const char *table,
                                    size_t slot, uint64_t entry, uint64_t flags, uint64_t hw) {
    const uint64_t addr = entry & PT_ADDRESS;
    ready_expect_entry(walk, table, slot, entry, addr | flags, hw);
    return ready_claim_frame(walk, table, slot, addr);
}

static void ready_supervisor_map(const struct ready_walk *walk) {
    const uint64_t supervisor = PT_PRESENT | PT_WRITE;
    const uint64_t *pml4 = ready_table(walk->g, K4_PML4);
    const uint64_t *pdpt = ready_table(walk->g, K4_PDPT);
    const uint64_t *pd = ready_table(walk->g, K4_PD);
    const uint64_t *pt0 = ready_table(walk->g, K4_PT0);
    ready_expect_entry(walk, "PML4", 0, pml4[0], K4_PDPT | supervisor, PT_ACCESSED);
    ready_empty_tail(walk, "PML4", pml4, 1);
    ready_expect_entry(walk, "PDPT", 0, pdpt[0], K4_PD | supervisor, PT_ACCESSED);
    ready_empty_tail(walk, "PDPT", pdpt, 1);
    ready_expect_entry(walk, "PD", 0, pd[0], K4_PT0 | supervisor, PT_ACCESSED);
    ready_expect_entry(walk, "PT0", 0, pt0[0], 0, 0); /* NULL page must stay unmapped */
    for (size_t slot = 1; slot < PT_ENTRIES; ++slot) {
        const uint64_t addr = (uint64_t)slot * K4_PAGE;
        const bool is_code = (addr >= K4_ENTRY && addr < walk->g->text_end);
        const uint64_t want = addr | PT_PRESENT | (is_code ? 0 : (PT_WRITE | PT_NX));
        const uint64_t hw = is_code ? PT_ACCESSED : (PT_ACCESSED | PT_DIRTY);
        ready_expect_entry(walk, "PT0", slot, pt0[slot], want, hw);
    }
    for (size_t slot = 1; slot < K4_RAM / PT_LARGE_SIZE; ++slot)
        ready_expect_entry(walk, "PD", slot, pd[slot],
                           slot * PT_LARGE_SIZE | supervisor | PT_LARGE | PT_NX, PT_ACCESSED | PT_DIRTY);
    ready_empty_tail(walk, "PD", pd, K4_RAM / PT_LARGE_SIZE);
    if (walk->g->img.rx_pages_size != (size_t)(walk->g->text_end - K4_ENTRY) ||
        memcmp(walk->g->ram + K4_ENTRY, walk->g->img.rx_pages, walk->g->img.rx_pages_size) != 0)
        guest_fatal(walk->g, "READY guest code/rodata modified in guest RAM");
}

static void ready_domain_map(struct ready_walk *walk, uint64_t root, uint64_t code_page) {
    const uint64_t supervisor = PT_PRESENT | PT_WRITE;
    const uint64_t user = PT_PRESENT | PT_USER;
    const uint64_t branch = user | PT_WRITE;
    const uint64_t data = branch | PT_NX, data_hw = PT_ACCESSED | PT_DIRTY;

    const uint64_t *pml4 = ready_table(walk->g, ready_claim_frame(walk, "roots", walk->domain, root));
    ready_expect_entry(walk, "PML4", 0, pml4[0], K4_PDPT | supervisor, PT_ACCESSED);
    const uint64_t pdpt_addr = ready_private_entry(walk, "PML4", USER_PML4_SLOT,
                                                   pml4[USER_PML4_SLOT], branch, PT_ACCESSED);
    ready_empty_tail(walk, "PML4", pml4, USER_PML4_SLOT + 1);

    const uint64_t *pdpt = ready_table(walk->g, pdpt_addr);
    const uint64_t pd_addr = ready_private_entry(walk, "PDPT", 0, pdpt[0], branch, PT_ACCESSED);
    ready_empty_tail(walk, "PDPT", pdpt, 1);

    const uint64_t *pd = ready_table(walk->g, pd_addr);
    const uint64_t pt_addr = ready_private_entry(walk, "PD", 0, pd[0], branch, PT_ACCESSED);
    ready_empty_tail(walk, "PD", pd, 1);

    const uint64_t *pt = ready_table(walk->g, pt_addr);
    ready_expect_entry(walk, "PT", 0, pt[0], code_page | user, PT_ACCESSED);
    ready_private_entry(walk, "PT", 1, pt[1], data, data_hw);
    ready_private_entry(walk, "PT", 2, pt[2], data, data_hw);
    ready_empty_tail(walk, "PT", pt, 3);
}

static void ready_verify_syscall_msrs(struct guest *g) {
    static const uint32_t indices[7] = {
        K4_MSR_STAR, K4_MSR_LSTAR, K4_MSR_CSTAR, K4_MSR_FMASK,
        K4_MSR_SYSENTER_CS, K4_MSR_SYSENTER_ESP, K4_MSR_SYSENTER_EIP,
    };
    struct {
        struct kvm_msrs hdr;
        struct kvm_msr_entry entries[7];
    } req;
    memset(&req, 0, sizeof(req));
    req.hdr.nmsrs = 7;
    for (unsigned i = 0; i < 7; ++i) {
        req.entries[i].index = indices[i];
        req.entries[i].data = ~UINT64_C(0); /* poison before readback */
    }
    int n = ioctl(g->vcpu, KVM_GET_MSRS, &req.hdr);
    if (n == -1)
        sys_fatal(g, "KVM_GET_MSRS for SYSCALL/SYSENTER attestation");
    if (n != 7)
        guest_fatal(g, "KVM_GET_MSRS returned incomplete SYSCALL/SYSENTER MSR set");
    if (req.entries[0].data != K4_STAR_VALUE)
        guest_fatal(g, "IA32_STAR mismatch at READY/PROBE");
    if (req.entries[1].data != g->syscall_entry)
        guest_fatal(g, "IA32_LSTAR mismatch at READY/PROBE");
    if (req.entries[2].data != 0)
        guest_fatal(g, "IA32_CSTAR must remain zero");
    if (req.entries[3].data != K4_FMASK_VALUE)
        guest_fatal(g, "IA32_FMASK mismatch at READY/PROBE");
    if (req.entries[4].data != 0 || req.entries[5].data != 0 || req.entries[6].data != 0)
        guest_fatal(g, "IA32_SYSENTER MSRs must remain zero");
}

static void ready_verify_sregs_and_msrs(struct guest *g) {
    const uint64_t cr0_required = CR0_PAGING | CR0_WP;
    const uint64_t cr4_required = CR4_PAE | K4_CR4_SMEP | K4_CR4_SMAP |
                                  (g->has_umip ? K4_CR4_UMIP : 0u);
    const uint64_t efer_required = EFER_SCE | EFER_LME | EFER_LMA | EFER_NXE;
    struct kvm_sregs s;
    if (ioctl(g->vcpu, KVM_GET_SREGS, &s) == -1)
        sys_fatal(g, "KVM_GET_SREGS");
    if ((s.cr0 & cr0_required) != cr0_required ||
        (s.cr4 & cr4_required) != cr4_required ||
        (s.cr4 & (CR4_LA57 | CR4_PCIDE)) ||
        (s.efer & efer_required) != efer_required ||
        s.cr3 != K4_PML4 || s.cs.selector != 0x08 || s.ss.selector != 0x10)
        guest_fatal(g, "unexpected vCPU paging or CR4 protection state");
    ready_verify_syscall_msrs(g);
}

static void ready_verify_paging(struct guest *g) {
    /* The single vCPU is stopped at READY; SREGS and tables are one snapshot. */
    ready_verify_sregs_and_msrs(g);

    const uint64_t code = K4_USER_CODE_PAGE;
    if (code < K4_ENTRY || code + K4_PAGE > g->text_end)
        guest_fatal(g, "linked user code frame is outside verified supervisor RX text");

    struct ready_walk walk = { .g = g, .domain = READY_BOOT };
    ready_supervisor_map(&walk);
    const uint64_t *roots = (const void *)(g->ram + K4_DOMAIN_ROOTS);
    for (unsigned i = 0; i < K4_NDOMAIN; ++i) {
        walk.domain = i;
        ready_domain_map(&walk, roots[i], code);
    }
}

static uint64_t check_domain_loads(struct guest *g, unsigned sweeps, const char *phase) {
    const uint64_t loads = g->shared->cr3_domain_loads;
    /* Aggregate check: one protection probe plus one load per domain per sweep. */
    const uint64_t expected = 1 + (uint64_t)K4_NDOMAIN * sweeps;
    if (loads != expected) {
        char message[128];
        snprintf(message, sizeof(message), "%s CR3 domain loads: got %" PRIu64 ", expected %" PRIu64,
                 phase, loads, expected);
        guest_fatal(g, message);
    }
    return loads;
}

static void verify_witness_report(struct guest *g) {
    if (g->static_mapped || g->heap_mapped || g->heap_mapped_end != K4_FIRST_FREE)
        guest_fatal(g, "probe/witness mode must not map guest ranges");
    guest_verify_prefault_accounting(g);
    ready_verify_sregs_and_msrs(g);
    if (g->shared->idt_vectors != 32u)
        guest_fatal(g, "guest IDT did not attest all 32 architectural exception vectors");
    if (g->shared->dirty_traps != 3u || g->shared->flag_leaks != 0u)
        guest_fatal(g, "Ring-3 AC/DF flag-leak witness failed");
    const uint64_t want_feats = K4_FEAT_SMEP | K4_FEAT_SMAP | (g->has_umip ? K4_FEAT_UMIP : 0u);
    if ((g->shared->cr4_features & want_feats) != want_feats)
        guest_fatal(g, "guest CR4 feature attestation mismatch");
    if (g->has_umip) {
        if (g->shared->umip_gp != 1u || g->shared->umip_vec != 13u)
            guest_fatal(g, "Ring-3 UMIP witness did not observe sgdt -> #GP (vector=13)");
    } else if (g->shared->umip_gp != 0u || g->shared->umip_vec != 0u) {
        guest_fatal(g, "unexpected UMIP witness state when host CPU lacks UMIP");
    }
}

static void density(struct guest *g) {
    uint64_t ready_ns, done_ns;
    guest_run(g, K4_DENSITY, K4_READY, &ready_ns);
    /* Measure first so the verification walk cannot fault in guest pages
       or add to the measured READY working set. */
    const struct memory_rollup mem = memory_rollup(g);
    const uint64_t resident = guest_resident_kib(g);
    const uint64_t allocated = g->shared->allocated_kib;
    const uint64_t expected_kib = K4_NDOMAIN * K4_DOMAIN_PAGES * (K4_PAGE / 1024);
    if (allocated != expected_kib || allocated > resident)
        guest_fatal(g, "invalid guest allocation count at READY");
    if (!g->static_mapped || !g->heap_mapped ||
        g->heap_mapped_end != K4_FIRST_FREE + expected_kib * 1024)
        guest_fatal(g, "guest heap mapping mismatch at READY");
    guest_verify_prefault_accounting(g);
    check_domain_loads(g, 1, "READY");
    ready_verify_paging(g);

    /* Run a full untimed warmup at the same live population. */
    guest_run(g, K4_DENSITY, K4_WARM_DONE, NULL);
    check_domain_loads(g, 2, "WARM");
    const uint64_t ping_start_ns = now_ns(g);
    guest_run(g, K4_DENSITY, K4_DONE, &done_ns);
    const uint64_t loads = check_domain_loads(g, 3, "DONE");
    printf("%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
           " %" PRIu64 " %" PRIu64 " %s\n", ready_ns - g->launch_start_ns, done_ns - ping_start_ns,
           mem.pss_kib, mem.rss_kib, mem.pss_kib, mem.rss_kib, resident, loads,
           prefault_state_name(g, g->prefault_state));
}

static int compare_cycles(const void *a, const void *b) {
    const uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x > y) - (x < y);
}

static void rpc(struct guest *g) {
    guest_run(g, K4_RPC, K4_DONE, NULL);
    if (!g->static_mapped || !g->heap_mapped ||
        g->heap_mapped_end != K4_FIRST_FREE + K4_HEAP_MAX_RPC_BYTES)
        guest_fatal(g, "guest range mapping mismatch in rpc_pipeline");
    guest_verify_prefault_accounting(g);
    const uint64_t checksum = g->shared->checksum;
    const uint64_t elapsed_cycles = g->shared->elapsed_cycles;
    const uint64_t expected_loads = 1 + K4_RPC_DOMAINS + 3 + (uint64_t)K4_NRPC * 5;
    if (g->shared->cr3_domain_loads != expected_loads)
        guest_fatal(g, "unexpected CR3 domain load count in rpc_pipeline");
    if (checksum != UINT64_C(27347974960210088))
        guest_fatal(g, "unexpected 50,000-request RPC checksum");

    /* Sort after the VM exits, so percentile calculation cannot perturb the guest. */
    uint64_t *samples = (void *)(g->ram + K4_SAMPLES);
    __uint128_t total = 0;
    for (size_t i = 0; i < K4_NRPC; ++i) {
        if (!samples[i])
            guest_fatal(g, "zero or missing RPC latency sample");
        total += samples[i];
    }
    if (total > elapsed_cycles)
        guest_fatal(g, "sum of RPC latencies exceeds the enclosing elapsed time");
    qsort(samples, K4_NRPC, sizeof(*samples), compare_cycles);
    const uint64_t p50 = samples[(50 * K4_NRPC + 99) / 100 - 1];
    const uint64_t p99 = samples[(99 * K4_NRPC + 99) / 100 - 1];
    printf("%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 "\n",
           cycles_to_ns(g, elapsed_cycles), cycles_to_ns(g, p50), cycles_to_ns(g, p99), checksum);
}

static void storm(struct guest *g) {
    guest_run(g, K4_STORM, K4_DONE, NULL);
    if (!g->static_mapped || !g->heap_mapped ||
        g->heap_mapped_end != K4_FIRST_FREE + K4_HEAP_MAX_DENSITY_BYTES)
        guest_fatal(g, "guest range mapping mismatch in fault_storm_100");
    guest_verify_prefault_accounting(g);
    const uint64_t recovered = g->shared->recovered, healthy = g->shared->healthy;
    const uint64_t cycles = g->shared->elapsed_cycles;
    const uint64_t expected_loads = 1 + (uint64_t)K4_NDOMAIN * 2 + (uint64_t)K4_NFAULT +
        (K4_NDOMAIN - K4_NFAULT) + (uint64_t)K4_NFAULT * 2;
    if (g->shared->cr3_domain_loads != expected_loads)
        guest_fatal(g, "unexpected CR3 domain load count in fault_storm_100");
    if (recovered != K4_NFAULT || healthy != K4_NDOMAIN - K4_NFAULT || !cycles)
        guest_fatal(g, "invalid fault-storm result");
    printf("%" PRIu64 " %" PRIu64 " %" PRIu64 "\n", cycles_to_ns(g, cycles), recovered, healthy);
}

static _Noreturn void usage(const char *prog) {
    fprintf(stderr,
            "Usage: %s [--kernel ELF] [--kvm-dev PATH] [--timeout 1..3600] [--io-case 0..3]\n"
            "          probe|witness|density_1000|rpc_pipeline|fault_storm_100|io_test\n",
            prog);
    exit(2);
}

static void parse_args(int argc, char **argv, struct k4_opts *opts) {
    static const char *const names[] = {
        [K4_PROBE] = "probe",
        [K4_DENSITY] = "density_1000",
        [K4_RPC] = "rpc_pipeline",
        [K4_STORM] = "fault_storm_100",
        [K4_WITNESS] = "witness",
        [K4_IO_TEST] = "io_test",
    };
    const char *prog = (argc > 0 && argv[0]) ? argv[0] : "kvm-density";
    memset(opts, 0, sizeof(*opts));
    opts->kvm_dev = "/dev/kvm";
    bool have_mode = false;
    bool have_timeout = false;

    for (int i = 1; i < argc; ++i) {
        const char *a = argv[i];
        if (strcmp(a, "--kernel") == 0) {
            if (opts->kernel_path != NULL || i + 1 >= argc || !k4_path_arg_valid(argv[i + 1]))
                usage(prog);
            opts->kernel_path = argv[++i];
        } else if (strcmp(a, "--kvm-dev") == 0) {
            if (opts->custom_kvm_dev || i + 1 >= argc || !k4_path_arg_valid(argv[i + 1]))
                usage(prog);
            opts->kvm_dev = argv[++i];
            opts->custom_kvm_dev = true;
        } else if (strcmp(a, "--io-case") == 0) {
            if (opts->has_io_case || i + 1 >= argc ||
                !k4_parse_u64_range(argv[i + 1], 0u, 3u, &opts->io_case))
                usage(prog);
            opts->has_io_case = true;
            ++i;
        } else if (strcmp(a, "--timeout") == 0) {
            if (have_timeout || i + 1 >= argc ||
                !k4_parse_u64_range(argv[i + 1], 1u, 3600u, &opts->timeout_sec))
                usage(prog);
            have_timeout = true;
            ++i;
        } else if (a[0] == '-') {
            usage(prog);
        } else {
            if (have_mode)
                usage(prog);
            unsigned m = 0;
            while (m < sizeof(names) / sizeof(names[0]) && strcmp(a, names[m]) != 0)
                ++m;
            if (m == sizeof(names) / sizeof(names[0]))
                usage(prog);
            opts->mode = m;
            have_mode = true;
        }
    }
    if (!have_mode)
        usage(prog);
    if ((opts->mode == K4_IO_TEST) != opts->has_io_case)
        usage(prog);
}

int main(int argc, char **argv) {
    struct k4_opts opts;
    parse_args(argc, argv, &opts);
    struct sigaction sa_kick;
    memset(&sa_kick, 0, sizeof(sa_kick));
    sa_kick.sa_handler = k4_on_kick;
    if (sigaction(SIGUSR1, &sa_kick, NULL) != 0) {
        fprintf(stderr, "kvm_host: sigaction SIGUSR1: %s\n", strerror(errno));
        return EXIT_FAILURE;
    }
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    if (pthread_sigmask(SIG_BLOCK, &kicks, NULL) != 0) {
        fprintf(stderr, "kvm_host: pthread_sigmask SIGUSR1 failed\n");
        return EXIT_FAILURE;
    }
    if (atexit(k4_watchdog_stop) != 0) {
        fprintf(stderr, "kvm_host: atexit failed\n");
        return EXIT_FAILURE;
    }
    k4_watchdog_start(opts.timeout_sec);

    struct guest g;
    guest_init(&g);
    guest_open(&g, &opts);

    switch (opts.mode) {
    case K4_PROBE:
        guest_run(&g, K4_PROBE, K4_DONE, NULL);
        verify_witness_report(&g);
        (void)guest_tsc_khz(&g, &opts);
        puts("ok");
        break;
    case K4_WITNESS:
        guest_run(&g, K4_WITNESS, K4_DONE, NULL);
        verify_witness_report(&g);
        printf("witness ok idt_vectors=%" PRIu64 " dirty_traps=%" PRIu64 " flag_leaks=%" PRIu64
               " umip=%u umip_gp=%" PRIu64 " umip_vec=%" PRIu64 " smep=%u smap=%u\n",
               g.shared->idt_vectors, g.shared->dirty_traps, g.shared->flag_leaks,
               g.has_umip ? 1u : 0u, g.shared->umip_gp, g.shared->umip_vec,
               g.has_smep ? 1u : 0u, g.has_smap ? 1u : 0u);
        break;
    case K4_DENSITY:
        density(&g);
        break;
    case K4_RPC:
        g.tsc_khz = guest_tsc_khz(&g, &opts);
        rpc(&g);
        break;
    case K4_STORM:
        g.tsc_khz = guest_tsc_khz(&g, &opts);
        storm(&g);
        break;
    case K4_IO_TEST:
        guest_run(&g, K4_IO_TEST, K4_DONE, NULL);
        guest_fatal(&g, "io_test guest unexpectedly completed without policy abort");
    }

    guest_close(&g);
    if (fflush(stdout) == EOF) {
        fprintf(stderr, "kvm_host: write benchmark result: %s\n", strerror(errno));
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}
