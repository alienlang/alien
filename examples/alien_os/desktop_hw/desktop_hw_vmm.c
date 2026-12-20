/* examples/alien_os/desktop_hw/desktop_hw_vmm.c -- Razor-thin /dev/kvm ioctl/mmap/signal boundary
 * for desktop_hw_vmm_main.aln (CLI, ELF64, GPU/Input/Blk/FloorPort/vTPM MMIO & interactive FSM live in Pure Alien). */
#include "desktop_hw_vmm_internal.h"

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/kvm.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/time.h>
#include <unistd.h>

static void dhw_sigalrm_noop(int sig) { (void)sig; }

typedef struct {
    VmmOpts o;
    char *owned_strs[12];
    int kvm_fd, vm_fd, vcpu_fd, run_sz;
    struct kvm_run *run;
    uint8_t *ram;
    InteractiveState is;
    sigset_t alrm_set;
    int eintr_test_armed;
    uint64_t t0_ns;
    uint64_t deadline_ns;
    uint64_t mmio_addr;
    int mmio_is_write;
    uint32_t mmio_val;
} DhwVmmCtx;

_Static_assert(DHW_BOOTINFO_GPA == 0x8000u && DHW_BOOTINFO_MAGIC == 0x414F4857u &&
               sizeof(DhwBootInfo) == 24u && DHW_PML4_GPA == 0x10000u &&
               DHW_PDPT_GPA == 0x11000u && DHW_PD_GPA == 0x12000u,
               "DhwBootInfo and bootstrap page-table GPAs must match desktop_hw_vmm_cli.aln");

DhwVmmCtx *dhw_ctx_new(void) {
    (void)signal(SIGPIPE, SIG_IGN);
    DhwVmmCtx *ctx = (DhwVmmCtx *)calloc(1, sizeof *ctx);
    if (!ctx) return NULL;
    ctx->kvm_fd = ctx->vm_fd = ctx->vcpu_fd = -1;
    ctx->run = MAP_FAILED;
    ctx->ram = MAP_FAILED;
    ctx->o.kvm_dev = "/dev/kvm";
    ctx->o.timeout_sec = 15;
    ctx->o.ptr_auth = 1;
    return ctx;
}

int dhw_opts_set_str(DhwVmmCtx *ctx, int field, const char *s) {
    if (!ctx || !s || field < 0 || field >= 12) return -1;
    char *cp = strdup(s);
    if (!cp) return -1;
    free(ctx->owned_strs[field]);
    ctx->owned_strs[field] = cp;
    switch (field) {
    case 0:  ctx->o.kernel_path = cp; return 0;
    case 1:  ctx->o.kvm_dev = cp; return 0;
    case 9:  ctx->o.interactive_sock = cp; return 0;
    case 10: ctx->o.snap_dir = cp; return 0;
    case 11: ctx->o.input_script = cp; return 0;
    default: return -1;
    }
}

void dhw_opts_set_u32(DhwVmmCtx *ctx, int field, uint32_t v) {
    if (!ctx) return;
    switch (field) {
    case 5:  ctx->o.timeout_sec = (int)v; break;
    case 9:  ctx->o.ptr_auth = (int)v; break;
    case 10: ctx->o.test_eintr_before_entry = (int)v; break;
    default: break;
    }
}

int dhw_vmm_open_kvm(DhwVmmCtx *ctx) {
    ctx->kvm_fd = open(ctx->o.kvm_dev, O_RDWR | O_CLOEXEC);
    if (ctx->kvm_fd < 0) {
        fprintf(stderr, "desktop_hw_vmm: cannot open %s: %s\n", ctx->o.kvm_dev, strerror(errno));
        return EXIT_NO_KVM;
    }
    if (ioctl(ctx->kvm_fd, KVM_GET_API_VERSION, 0) != KVM_API_VERSION) return EXIT_NO_KVM;
    ctx->vm_fd = ioctl(ctx->kvm_fd, KVM_CREATE_VM, 0);
    if (ctx->vm_fd < 0 || ioctl(ctx->vm_fd, KVM_CREATE_IRQCHIP, 0) != 0) return 1;
    ctx->ram = (uint8_t *)mmap(NULL, DHW_RAM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    return (ctx->ram == MAP_FAILED) ? 1 : 0;
}

uint8_t *dhw_vmm_ram_ptr(DhwVmmCtx *ctx) { return ctx ? ctx->ram : NULL; }
InteractiveState *dhw_vmm_is_ptr(DhwVmmCtx *ctx) { return ctx ? &ctx->is : NULL; }
uint64_t dhw_vmm_t0_ns(const DhwVmmCtx *ctx) { return ctx ? ctx->t0_ns : 0ull; }
uint64_t dhw_mmio_addr(const DhwVmmCtx *ctx) { return ctx ? ctx->mmio_addr : 0ull; }
int dhw_mmio_is_write(const DhwVmmCtx *ctx) { return ctx ? ctx->mmio_is_write : 0; }
uint32_t dhw_mmio_val(const DhwVmmCtx *ctx) { return ctx ? ctx->mmio_val : 0u; }
void dhw_mmio_reply(DhwVmmCtx *ctx, uint32_t val) {
    if (ctx && ctx->run != MAP_FAILED) memcpy(ctx->run->mmio.data, &val, 4u);
}

static int setup_long_mode(int kvm_fd, int vcpu_fd, uint64_t entry_rip) {
    uint64_t cr4_hardening = 0ull;
    union {
        struct kvm_cpuid2 hdr;
        uint8_t raw[sizeof(struct kvm_cpuid2) + 256u * sizeof(struct kvm_cpuid_entry2)];
    } cpuid;
    memset(&cpuid, 0, sizeof cpuid);
    cpuid.hdr.nent = 256u;
    if (ioctl(kvm_fd, KVM_GET_SUPPORTED_CPUID, &cpuid.hdr) == 0) {
        if (ioctl(vcpu_fd, KVM_SET_CPUID2, &cpuid.hdr) != 0) return -1;
        uint32_t nent = (cpuid.hdr.nent < 256u) ? cpuid.hdr.nent : 256u;
        for (uint32_t i = 0; i < nent; ++i) {
            if (cpuid.hdr.entries[i].function == 7u && cpuid.hdr.entries[i].index == 0u) {
                if (cpuid.hdr.entries[i].ebx & (1u << 7))  cr4_hardening |= (1ull << 20);
                if (cpuid.hdr.entries[i].ebx & (1u << 20)) cr4_hardening |= (1ull << 21);
                if (cpuid.hdr.entries[i].ecx & (1u << 2))  cr4_hardening |= (1ull << 11);
            }
        }
    }
    struct kvm_sregs sregs;
    if (ioctl(vcpu_fd, KVM_GET_SREGS, &sregs) != 0) return -1;
    sregs.cr3 = DHW_PML4_GPA;
    sregs.cr4 = (1ull << 5) | cr4_hardening;
    sregs.cr0 = (1ull << 0) | (1ull << 1) | (1ull << 5) | (1ull << 31);
    sregs.efer = (1ull << 8) | (1ull << 10) | (1ull << 11);
    struct kvm_segment cs = {.limit = 0xFFFFFFFFu, .selector = 0x08, .type = 11, .present = 1, .s = 1, .l = 1, .g = 1};
    struct kvm_segment ds = {.limit = 0xFFFFFFFFu, .selector = 0x10, .type = 3, .present = 1, .db = 1, .s = 1, .g = 1};
    sregs.cs = cs; sregs.ds = ds; sregs.es = ds; sregs.fs = ds; sregs.gs = ds; sregs.ss = ds;
    if (ioctl(vcpu_fd, KVM_SET_SREGS, &sregs) != 0) return -1;
    struct kvm_regs regs;
    memset(&regs, 0, sizeof regs);
    regs.rip = entry_rip;
    regs.rsp = DHW_STACK_TOP_GPA;
    regs.rflags = 0x2ull;
    return ioctl(vcpu_fd, KVM_SET_REGS, &regs);
}

int dhw_vmm_start(DhwVmmCtx *ctx, uint64_t entry_rip) {
    VmmOpts *o = &ctx->o;
    struct kvm_userspace_memory_region mem = {
        .slot = 0, .flags = 0, .guest_phys_addr = 0,
        .memory_size = DHW_RAM_SIZE, .userspace_addr = (uint64_t)(uintptr_t)ctx->ram
    };
    if (ioctl(ctx->vm_fd, KVM_SET_USER_MEMORY_REGION, &mem) != 0 ||
        (ctx->vcpu_fd = ioctl(ctx->vm_fd, KVM_CREATE_VCPU, 0)) < 0 ||
        (ctx->run_sz = ioctl(ctx->kvm_fd, KVM_GET_VCPU_MMAP_SIZE, 0)) < (int)sizeof(struct kvm_run) ||
        (ctx->run = (struct kvm_run *)mmap(NULL, (size_t)ctx->run_sz, PROT_READ | PROT_WRITE, MAP_SHARED, ctx->vcpu_fd, 0)) == MAP_FAILED ||
        setup_long_mode(ctx->kvm_fd, ctx->vcpu_fd, entry_rip) != 0) return -1;

    if (sigemptyset(&ctx->alrm_set) != 0 || sigaddset(&ctx->alrm_set, SIGALRM) != 0) return -1;
    int is_interactive = (o->interactive_sock != NULL || o->input_script != NULL);
    if (is_interactive) {
        if (ioctl(ctx->kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_IMMEDIATE_EXIT) <= 0) {
            fprintf(stderr, "desktop_hw_vmm: KVM_CAP_IMMEDIATE_EXIT unsupported\n");
            return -1;
        }
        struct sigaction sa;
        memset(&sa, 0, sizeof sa);
        sa.sa_handler = dhw_sigalrm_noop;
        if (sigemptyset(&sa.sa_mask) != 0 || sigaction(SIGALRM, &sa, NULL) != 0 ||
            pthread_sigmask(SIG_BLOCK, &ctx->alrm_set, NULL) != 0) return -1;
        _Static_assert(offsetof(struct kvm_signal_mask, sigset) == sizeof(uint32_t),
                       "kvm_signal_mask.sigset must start at offset 4");
        uint8_t kmask_buf[sizeof(uint32_t) + 8u];
        memset(kmask_buf, 0, sizeof kmask_buf);
        uint32_t kmask_len = 8u;
        memcpy(kmask_buf, &kmask_len, sizeof kmask_len);
        sigset_t cur_mask;
        if (sigemptyset(&cur_mask) != 0 || pthread_sigmask(SIG_SETMASK, NULL, &cur_mask) != 0 ||
            sigdelset(&cur_mask, SIGALRM) != 0) return -1;
        memcpy(kmask_buf + offsetof(struct kvm_signal_mask, sigset), &cur_mask, 8u);
        if (ioctl(ctx->vcpu_fd, KVM_SET_SIGNAL_MASK, kmask_buf) != 0) {
            fprintf(stderr, "desktop_hw_vmm: KVM_SET_SIGNAL_MASK failed: %s\n", strerror(errno));
            return -1;
        }
    }
    if (interactive_init(&ctx->is, o) != 0) return -1;
    if (ctx->is.enabled) {
        struct itimerval it = {.it_interval = {0, 10000}, .it_value = {0, 10000}};
        if (setitimer(ITIMER_REAL, &it, NULL) != 0) return -1;
        ctx->eintr_test_armed = o->test_eintr_before_entry ? 1 : 0;
    }
    ctx->t0_ns = now_ns();
    ctx->deadline_ns = ctx->t0_ns + (uint64_t)o->timeout_sec * 1000000000ull;
    return 0;
}

int dhw_vmm_step(DhwVmmCtx *ctx) {
    if (ctx->is.enabled && ctx->eintr_test_armed) {
        ctx->eintr_test_armed = 0;
        (void)pthread_kill(pthread_self(), SIGALRM);
    }
    if (now_ns() > ctx->deadline_ns) {
        fprintf(stderr, "desktop_hw_vmm: guest timeout after %d s\n", ctx->o.timeout_sec);
        return -1;
    }
    int rrc = ioctl(ctx->vcpu_fd, KVM_RUN, 0);
    if (rrc != 0) {
        if (errno == EINTR) {
            if (ctx->is.enabled) {
                ++ctx->is.eintr_count;
                struct timespec zts = {0, 0};
                while (sigtimedwait(&ctx->alrm_set, NULL, &zts) > 0) {}
                ctx->run->immediate_exit = 0;
            }
            return 0;
        }
        fprintf(stderr, "desktop_hw_vmm: KVM_RUN failed: %s\n", strerror(errno));
        return -1;
    }
    struct kvm_run *run = ctx->run;
    if (run->exit_reason == KVM_EXIT_INTR) {
        if (ctx->is.enabled) {
            struct timespec zts = {0, 0};
            while (sigtimedwait(&ctx->alrm_set, NULL, &zts) > 0) {}
            run->immediate_exit = 0;
        }
        return 0;
    }
    if (run->exit_reason == KVM_EXIT_IO) {
        size_t io_bytes = (size_t)run->io.size * (size_t)run->io.count;
        if (run->io.data_offset >= (uint64_t)ctx->run_sz ||
            io_bytes > (size_t)ctx->run_sz - (size_t)run->io.data_offset) return -1;
        uint8_t *p = (uint8_t *)run + run->io.data_offset;
        if (run->io.direction == KVM_EXIT_IO_OUT && run->io.port == DHW_COM1_PORT && run->io.size == 1) {
            if (!ctx->is.enabled) {
                for (uint32_t i = 0; i < run->io.count; ++i) putchar((int)p[i]);
                fflush(stdout);
            }
        } else if (run->io.direction == KVM_EXIT_IO_OUT && run->io.port == DHW_SHUTDOWN_PORT &&
                   run->io.size == 2 && run->io.count >= 1u) {
            uint16_t v = 0; memcpy(&v, p, 2);
            if (v == DHW_SHUTDOWN_VAL) return 1;
        } else if (run->io.direction == KVM_EXIT_IO_IN) {
            memset(p, 0, io_bytes);
        }
        return 0;
    }
    if (run->exit_reason == KVM_EXIT_MMIO) {
        if (run->mmio.len != 4u) return -1;
        ctx->mmio_addr = (uint64_t)run->mmio.phys_addr;
        ctx->mmio_is_write = (int)run->mmio.is_write;
        uint32_t val = 0u;
        if (run->mmio.is_write) memcpy(&val, run->mmio.data, 4u);
        ctx->mmio_val = val;
        return 4;
    }
    fprintf(stderr, "desktop_hw_vmm: unexpected KVM exit_reason=%u\n", run->exit_reason);
    return -1;
}

int dhw_vmm_finish_and_free(DhwVmmCtx *ctx, int rc) {
    if (!ctx) return rc;
    if (ctx->is.enabled) {
        struct itimerval off_it;
        memset(&off_it, 0, sizeof off_it);
        (void)setitimer(ITIMER_REAL, &off_it, NULL);
        interactive_cleanup(&ctx->is);
    }
    if (ctx->run != MAP_FAILED && ctx->run_sz > 0) munmap(ctx->run, (size_t)ctx->run_sz);
    if (ctx->vcpu_fd >= 0) close(ctx->vcpu_fd);
    if (ctx->ram != MAP_FAILED) munmap(ctx->ram, DHW_RAM_SIZE);
    if (ctx->vm_fd >= 0) close(ctx->vm_fd);
    if (ctx->kvm_fd >= 0) close(ctx->kvm_fd);
    for (int i = 0; i < 12; ++i) free(ctx->owned_strs[i]);
    free(ctx);
    return rc;
}
