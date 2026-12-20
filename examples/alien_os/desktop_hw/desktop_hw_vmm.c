/* examples/alien_os/desktop_hw/desktop_hw_vmm.c -- Razor-thin /dev/kvm ioctl/mmap/signal boundary
 * for desktop_hw_vmm_main.aln (CLI, ELF64, vTPM 2.0/NV/floor & interactive FSM live in Pure Alien). */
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
    GpuState gpu;
    KsState ks;
    TpmCrbState tpm;
    BlkState blk;
    InteractiveState is;
    sigset_t alrm_set;
    int ev_idx;
    int eintr_test_armed;
    int started;
    uint32_t vmm_clock_ms;
    uint64_t t0_ns;
    uint64_t deadline_ns;
} DhwVmmCtx;

DhwVmmCtx *dhw_ctx_new(void) {
    (void)signal(SIGPIPE, SIG_IGN);
    DhwVmmCtx *ctx = (DhwVmmCtx *)calloc(1, sizeof *ctx);
    if (!ctx) return NULL;
    ctx->kvm_fd = ctx->vm_fd = ctx->vcpu_fd = -1;
    ctx->run = MAP_FAILED;
    ctx->ram = MAP_FAILED;
    ctx->blk.dirfd = -1;
    ctx->ks.cur_wctr = 1u;
    ctx->tpm.tpm_idle = 1u;
    ctx->o.kvm_dev = "/dev/kvm";
    ctx->o.scenario = DHW_SCEN_A;
    ctx->o.quiet_ms = 400u;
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
    case 5:  ctx->o.blk_image_file = cp; return 0;
    case 6:  ctx->o.scanout_ppm = cp; return 0;
    case 7:  ctx->o.lock_ppm = cp; return 0;
    case 8:  ctx->o.unlock_ppm = cp; return 0;
    case 9:  ctx->o.interactive_sock = cp; return 0;
    case 10: ctx->o.snap_dir = cp; return 0;
    case 11: ctx->o.input_script = cp; return 0;
    default: return -1;
    }
}

void dhw_opts_set_u32(DhwVmmCtx *ctx, int field, uint32_t v) {
    if (!ctx) return;
    switch (field) {
    case 0:  ctx->o.scenario = v; break;
    case 1:  ctx->o.quiet_ms = v; break;
    case 2:  ctx->o.sealed_wctr = v; break;
    case 3:  ctx->o.blk_op = v; break;
    case 4:  ctx->o.interactive_flags |= v; break;
    case 5:  ctx->o.timeout_sec = (int)v; break;
    case 9:  ctx->o.ptr_auth = (int)v; break;
    case 10: ctx->o.test_eintr_before_entry = (int)v; break;
    default: break;
    }
}

int dhw_opts_add_event(DhwVmmCtx *ctx, uint32_t type, uint32_t code, uint32_t val, uint32_t time_ms) {
    if (!ctx || ctx->o.ev_count >= MAX_EVENTS) return -1;
    if (ctx->o.ev_count > 0 && time_ms < ctx->o.events[ctx->o.ev_count - 1].time_ms) return -1;
    ctx->o.events[ctx->o.ev_count++] = (InpEvent){type, code, val, time_ms, 0u, 0u};
    return 0;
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
GpuState *dhw_vmm_gpu_ptr(DhwVmmCtx *ctx) { return ctx ? &ctx->gpu : NULL; }
uint8_t *dhw_tpm_data_buf(DhwVmmCtx *ctx) { return ctx ? ctx->tpm.data_buf : NULL; }
uint32_t dhw_tpm_get_flags(const DhwVmmCtx *ctx) {
    return ctx ? ((ctx->tpm.loc_assigned ? 1u : 0u) | (ctx->tpm.cmd_ready ? 2u : 0u)) : 0u;
}
void dhw_tpm_complete_cmd(DhwVmmCtx *ctx, uint32_t tpm_sts) {
    if (!ctx) return;
    ctx->tpm.ctrl_start = 0u;
    ctx->tpm.cmd_pending = 0u;
    ctx->tpm.tpm_sts = tpm_sts ? 1u : 0u;
}
uint32_t dhw_ks_take_pending_wctr(DhwVmmCtx *ctx) {
    if (!ctx) return 0u;
    ctx->ks.floor_save_pending = 0u;
    return ctx->ks.pending_wctr;
}
void dhw_ks_set_wctr(DhwVmmCtx *ctx, uint32_t w) {
    if (ctx) ctx->ks.cur_wctr = w;
}
void dhw_ks_commit_wctr(DhwVmmCtx *ctx, uint32_t w) {
    if (!ctx) return;
    ctx->ks.cur_wctr = w;
    ctx->ks.last_status = DHW_KS_OK;
}

static int setup_long_mode(int kvm_fd, int vcpu_fd, uint8_t *ram, uint64_t entry_rip) {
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
    uint64_t *pml4 = (uint64_t *)(ram + DHW_PML4_GPA);
    uint64_t *pdpt = (uint64_t *)(ram + DHW_PDPT_GPA);
    uint64_t *pd = (uint64_t *)(ram + DHW_PD_GPA);
    uint64_t *pd_mmio = (uint64_t *)(ram + DHW_PD_GPA + 4096ull);
    memset(pml4, 0, 4096); memset(pdpt, 0, 4096); memset(pd, 0, 4096); memset(pd_mmio, 0, 4096);
    pml4[0] = DHW_PDPT_GPA | 0x03ull;
    pdpt[0] = DHW_PD_GPA | 0x03ull;
    pdpt[3] = (DHW_PD_GPA + 4096ull) | 0x03ull;
    for (uint64_t i = 0; i < 16ull; ++i) pd[i] = (i << 21) | 0x83ull;
    pd_mmio[(0xD0000000ull - 0xC0000000ull) >> 21] = 0xD0000000ull | 0x9Bull;
    pd_mmio[(0xFEC00000ull - 0xC0000000ull) >> 21] = 0xFEC00000ull | 0x9Bull;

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
    DhwBootInfo bi = {DHW_BOOTINFO_MAGIC, o->scenario, o->quiet_ms, o->sealed_wctr, o->blk_op, o->interactive_flags};
    memcpy(ctx->ram + DHW_BOOTINFO_GPA, &bi, sizeof bi);
    struct kvm_userspace_memory_region mem = {
        .slot = 0, .flags = 0, .guest_phys_addr = 0,
        .memory_size = DHW_RAM_SIZE, .userspace_addr = (uint64_t)(uintptr_t)ctx->ram
    };
    if (ioctl(ctx->vm_fd, KVM_SET_USER_MEMORY_REGION, &mem) != 0 ||
        (ctx->vcpu_fd = ioctl(ctx->vm_fd, KVM_CREATE_VCPU, 0)) < 0 ||
        (ctx->run_sz = ioctl(ctx->kvm_fd, KVM_GET_VCPU_MMAP_SIZE, 0)) < (int)sizeof(struct kvm_run) ||
        (ctx->run = (struct kvm_run *)mmap(NULL, (size_t)ctx->run_sz, PROT_READ | PROT_WRITE, MAP_SHARED, ctx->vcpu_fd, 0)) == MAP_FAILED ||
        setup_long_mode(ctx->kvm_fd, ctx->vcpu_fd, ctx->ram, entry_rip) != 0) return -1;

    size_t rgb_bytes = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
    ctx->gpu.flush_sak_gen = 0xFFFFFFFFu;
    ctx->gpu.lock_gen = 0xFFFFFFFFu;
    ctx->gpu.scanout_rgb = (uint8_t *)malloc(rgb_bytes);
    ctx->gpu.lock_rgb = o->lock_ppm ? (uint8_t *)malloc(rgb_bytes) : NULL;
    ctx->gpu.unlock_rgb = o->unlock_ppm ? (uint8_t *)malloc(rgb_bytes) : NULL;
    if (!ctx->gpu.scanout_rgb || (o->lock_ppm && !ctx->gpu.lock_rgb) || (o->unlock_ppm && !ctx->gpu.unlock_rgb)) return -1;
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
        ctx->gpu.quiet_stdout = 1;
    }
    if (blk_init(&ctx->blk, o->blk_image_file) != 0 || interactive_init(&ctx->is, o) != 0) return -1;
    if (ctx->is.enabled) {
        struct itimerval it = {.it_interval = {0, 10000}, .it_value = {0, 10000}};
        if (setitimer(ITIMER_REAL, &it, NULL) != 0) return -1;
        ctx->eintr_test_armed = o->test_eintr_before_entry ? 1 : 0;
    }
    ctx->t0_ns = now_ns();
    ctx->deadline_ns = ctx->t0_ns + (uint64_t)o->timeout_sec * 1000000000ull;
    ctx->started = 1;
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
        uint64_t addr = (uint64_t)run->mmio.phys_addr;
        uint32_t val = 0;
        if (run->mmio.is_write) memcpy(&val, run->mmio.data, 4);
        int mrc = -1;
        if (addr >= DHW_GPU_MMIO_BASE && addr < DHW_GPU_MMIO_BASE + DHW_GPU_MMIO_SIZE)
            mrc = handle_gpu_mmio(&ctx->gpu, &ctx->is, ctx->ram, addr - DHW_GPU_MMIO_BASE, run->mmio.is_write, &val, &ctx->vmm_clock_ms, ctx->t0_ns);
        else if (addr >= DHW_INP_MMIO_BASE && addr < DHW_INP_MMIO_BASE + DHW_INP_MMIO_SIZE)
            mrc = handle_inp_mmio(&ctx->o, &ctx->is, &ctx->ev_idx, addr - DHW_INP_MMIO_BASE, run->mmio.is_write, &val, &ctx->vmm_clock_ms);
        else if (addr >= DHW_KS_MMIO_BASE && addr < DHW_KS_MMIO_BASE + DHW_KS_MMIO_SIZE)
            mrc = handle_ks_mmio(&ctx->ks, addr - DHW_KS_MMIO_BASE, run->mmio.is_write, &val);
        else if (addr >= DHW_BLK_MMIO_BASE && addr < DHW_BLK_MMIO_BASE + DHW_BLK_MMIO_SIZE)
            mrc = handle_blk_mmio(&ctx->blk, ctx->ram, addr - DHW_BLK_MMIO_BASE, run->mmio.is_write, &val);
        else if (addr >= DHW_TPM_CRB_BASE && addr < DHW_TPM_CRB_BASE + DHW_TPM_CRB_SIZE)
            mrc = handle_tpm_crb_mmio(&ctx->tpm, addr - DHW_TPM_CRB_BASE, run->mmio.is_write, &val);
        if (mrc != 0) {
            if (!ctx->is.watchdog_tripped) {
                fprintf(stderr, "desktop_hw_vmm: MMIO fault addr=0x%" PRIx64 " write=%u\n", addr, run->mmio.is_write);
            }
            return -1;
        }
        if (!run->mmio.is_write) memcpy(run->mmio.data, &val, 4);
        if (ctx->tpm.cmd_pending) return 2;
        if (ctx->ks.floor_save_pending) return 3;
        return 0;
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
    if (ctx->started && rc == 0) {
        if (ctx->o.scanout_ppm && (!ctx->gpu.have_scanout || write_ppm_p6(ctx->o.scanout_ppm, ctx->gpu.scanout_rgb) != 0)) rc = 1;
        if (ctx->o.lock_ppm && (!ctx->gpu.have_lock || write_ppm_p6(ctx->o.lock_ppm, ctx->gpu.lock_rgb) != 0)) rc = 1;
        if (ctx->o.unlock_ppm && (!ctx->gpu.have_unlock || write_ppm_p6(ctx->o.unlock_ppm, ctx->gpu.unlock_rgb) != 0)) rc = 1;
    }
    blk_cleanup(&ctx->blk);
    free(ctx->gpu.scanout_rgb);
    free(ctx->gpu.lock_rgb);
    free(ctx->gpu.unlock_rgb);
    if (ctx->run != MAP_FAILED && ctx->run_sz > 0) munmap(ctx->run, (size_t)ctx->run_sz);
    if (ctx->vcpu_fd >= 0) close(ctx->vcpu_fd);
    if (ctx->ram != MAP_FAILED) munmap(ctx->ram, DHW_RAM_SIZE);
    if (ctx->vm_fd >= 0) close(ctx->vm_fd);
    if (ctx->kvm_fd >= 0) close(ctx->kvm_fd);
    for (int i = 0; i < 12; ++i) free(ctx->owned_strs[i]);
    free(ctx);
    return rc;
}
