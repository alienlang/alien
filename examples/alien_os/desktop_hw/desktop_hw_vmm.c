/* examples/alien_os/desktop_hw/desktop_hw_vmm.c -- Bare-metal 1280x800 /dev/kvm VMM entry, ELF loader & KVM loop */
#include "desktop_hw_vmm_internal.h"

#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <limits.h>
#include <linux/kvm.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <unistd.h>

static void dhw_sigalrm_noop(int sig) {
    (void)sig;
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
    if (!img) { close(fd); return -1; }
    if (read_all_fd(fd, img, fsz) != 0) { free(img); close(fd); return -1; }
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
    uint64_t seg_lo[MAX_LOAD_SEGS], seg_hi[MAX_LOAD_SEGS];
    int seg_cnt = 0, entry_in_exec = 0;
    for (uint16_t i = 0; i < eh.e_phnum; ++i) {
        Elf64_Phdr ph;
        memcpy(&ph, img + eh.e_phoff + (size_t)i * sizeof ph, sizeof ph);
        if (ph.p_type != PT_LOAD || ph.p_memsz == 0) continue;
        if (seg_cnt >= MAX_LOAD_SEGS) { free(img); return -1; }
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
            if (gpa < seg_hi[j] && end_gpa > seg_lo[j]) { free(img); return -1; }
        }
        seg_lo[seg_cnt] = gpa;
        seg_hi[seg_cnt] = end_gpa;
        ++seg_cnt;
        if ((ph.p_flags & PF_X) != 0u && eh.e_entry >= gpa && eh.e_entry < end_gpa) entry_in_exec = 1;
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
    memset(pml4, 0, 4096);
    memset(pdpt, 0, 4096);
    memset(pd, 0, 4096);
    pml4[0] = DHW_PDPT_GPA | 0x03ull;
    pdpt[0] = DHW_PD_GPA | 0x03ull;
    for (uint64_t i = 0; i < 16ull; ++i) pd[i] = (i << 21) | 0x83ull;

    uint64_t *pd_mmio = (uint64_t *)(ram + DHW_PD_GPA + 4096ull);
    memset(pd_mmio, 0, 4096);
    pdpt[3] = (DHW_PD_GPA + 4096ull) | 0x03ull;
    pd_mmio[(0xD0000000ull - 0xC0000000ull) >> 21] = 0xD0000000ull | 0x9Bull;
    pd_mmio[(0xFEC00000ull - 0xC0000000ull) >> 21] = 0xFEC00000ull | 0x9Bull;

    struct kvm_sregs sregs;
    if (ioctl(vcpu_fd, KVM_GET_SREGS, &sregs) != 0) return -1;
    sregs.cr3 = DHW_PML4_GPA;
    sregs.cr4 = (1ull << 5) | cr4_hardening;
    sregs.cr0 = (1ull << 0) | (1ull << 1) | (1ull << 5) | (1ull << 31);
    sregs.efer = (1ull << 8) | (1ull << 10) | (1ull << 11);

    struct kvm_segment cs = {
        .base = 0, .limit = 0xFFFFFFFFu, .selector = 0x08, .type = 11,
        .present = 1, .dpl = 0, .db = 0, .s = 1, .l = 1, .g = 1
    };
    struct kvm_segment ds = {
        .base = 0, .limit = 0xFFFFFFFFu, .selector = 0x10, .type = 3,
        .present = 1, .dpl = 0, .db = 1, .s = 1, .l = 0, .g = 1
    };
    sregs.cs = cs; sregs.ds = ds; sregs.es = ds; sregs.fs = ds; sregs.gs = ds; sregs.ss = ds;
    if (ioctl(vcpu_fd, KVM_SET_SREGS, &sregs) != 0) return -1;

    struct kvm_regs regs;
    memset(&regs, 0, sizeof regs);
    regs.rip = entry_rip;
    regs.rsp = DHW_STACK_TOP_GPA;
    regs.rflags = 0x2ull;
    return ioctl(vcpu_fd, KVM_SET_REGS, &regs);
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

static int parse_i32_field(const char **pp, char sep, int32_t *out) {
    const char *s = *pp;
    if (!s || (!(s[0] >= '0' && s[0] <= '9') && s[0] != '-')) return -1;
    char *end = NULL;
    errno = 0;
    long v = strtol(s, &end, 10);
    if (errno != 0 || !end || end == s || *end != sep || v < INT32_MIN || v > INT32_MAX) return -1;
    *out = (int32_t)v;
    *pp = (sep == '\0') ? end : (end + 1);
    return 0;
}

static int add_event(VmmOpts *o, uint32_t type, uint32_t code, uint32_t val, uint32_t time_ms) {
    if (o->ev_count >= MAX_EVENTS) return -1;
    if (o->ev_count > 0 && time_ms < o->events[o->ev_count - 1].time_ms) return -1;
    o->events[o->ev_count++] = (InpEvent){type, code, val, time_ms, 0u, 0u};
    return 0;
}

static int parse_input_event_arg(VmmOpts *o, const char *arg) {
    uint32_t t = 0, c = 0, v = 0, ms = 0;
    const char *p = arg;
    if (parse_u32_field(&p, ':', &t) != 0 || parse_u32_field(&p, ':', &c) != 0 ||
        parse_u32_field(&p, ':', &v) != 0 || parse_u32_field(&p, '\0', &ms) != 0) return -1;
    return add_event(o, t, c, v, ms);
}

static int parse_ptr_move_arg(VmmOpts *o, const char *arg) {
    int32_t x = 0, y = 0;
    uint32_t ms = 0;
    const char *p = arg;
    if (parse_i32_field(&p, ':', &x) != 0 || parse_i32_field(&p, ':', &y) != 0 ||
        parse_u32_field(&p, '\0', &ms) != 0) return -1;
    return add_event(o, DHW_INP_PTR_MOVE, (uint32_t)x, (uint32_t)y, ms);
}

static int parse_ptr_btn_arg(VmmOpts *o, const char *arg) {
    uint32_t btn = 0, down = 0, auth = 0, ms = 0;
    const char *p = arg;
    if (parse_u32_field(&p, ':', &btn) != 0 || parse_u32_field(&p, ':', &down) != 0 ||
        parse_u32_field(&p, ':', &auth) != 0 || parse_u32_field(&p, '\0', &ms) != 0) return -1;
    if (btn > 255u || down > 1u || auth > 1u) return -1;
    return add_event(o, DHW_INP_PTR_BTN, btn | (auth ? DHW_PTR_AUTH_BIT : 0u), down, ms);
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
    o->ptr_auth = 1;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--kernel") == 0 && i + 1 < argc) o->kernel_path = argv[++i];
        else if (strcmp(argv[i], "--kvm-dev") == 0 && i + 1 < argc) o->kvm_dev = argv[++i];
        else if (strcmp(argv[i], "--floor-file") == 0 && i + 1 < argc) o->floor_file = argv[++i];
        else if (strcmp(argv[i], "--require-floor") == 0) o->require_floor = 1;
        else if (strcmp(argv[i], "--tpm-nv") == 0 && i + 1 < argc) o->tpm_nv_file = argv[++i];
        else if (strcmp(argv[i], "--tpm-anchor") == 0 && i + 1 < argc) o->tpm_anchor_file = argv[++i];
        else if (strcmp(argv[i], "--require-tpm-nv") == 0) o->require_tpm_nv = 1;
        else if (strcmp(argv[i], "--tpm-nv-init") == 0) o->tpm_nv_init = 1;
        else if (strcmp(argv[i], "--blk-image") == 0 && i + 1 < argc) o->blk_image_file = argv[++i];
        else if (strcmp(argv[i], "--interactive-sock") == 0 && i + 1 < argc) o->interactive_sock = argv[++i];
        else if (strcmp(argv[i], "--snap-dir") == 0 && i + 1 < argc) o->snap_dir = argv[++i];
        else if (strcmp(argv[i], "--input-script") == 0 && i + 1 < argc) o->input_script = argv[++i];
        else if (strcmp(argv[i], "--spin-on-sak") == 0) o->interactive_flags |= DHW_IFLAG_SPIN_ON_SAK;
        else if (strcmp(argv[i], "--test-eintr-before-entry") == 0) o->test_eintr_before_entry = 1;
        else if (strcmp(argv[i], "--ptr-auth") == 0 && i + 1 < argc) {
            uint32_t pa = 0;
            if (parse_u32(argv[++i], &pa) != 0 || pa > 1u) return -1;
            o->ptr_auth = (int)pa;
        } else if (strcmp(argv[i], "--blk-op") == 0 && i + 1 < argc) {
            const char *op = argv[++i];
            if (strcmp(op, "write") == 0) o->blk_op = DHW_BLK_OP_WRITE;
            else if (strcmp(op, "verify") == 0) o->blk_op = DHW_BLK_OP_VERIFY;
            else if (strcmp(op, "rollback-bump") == 0) o->blk_op = DHW_BLK_OP_ROLLBACK_BUMP;
            else return -1;
        } else if (strcmp(argv[i], "--sealed-wctr") == 0 && i + 1 < argc) {
            if (parse_u32(argv[++i], &o->sealed_wctr) != 0) return -1;
        } else if ((strcmp(argv[i], "--scanout-ppm") == 0 || strcmp(argv[i], "--scanout-out") == 0) && i + 1 < argc) {
            o->scanout_ppm = argv[++i];
        } else if (strcmp(argv[i], "--lock-ppm") == 0 && i + 1 < argc) o->lock_ppm = argv[++i];
        else if (strcmp(argv[i], "--unlock-ppm") == 0 && i + 1 < argc) o->unlock_ppm = argv[++i];
        else if (strcmp(argv[i], "--scenario") == 0 && i + 1 < argc) {
            const char *sc = argv[++i];
            if (strcmp(sc, "a") == 0) o->scenario = DHW_SCEN_A;
            else if (strcmp(sc, "b") == 0) o->scenario = DHW_SCEN_B;
            else if (strcmp(sc, "c") == 0) o->scenario = DHW_SCEN_C;
            else if (strcmp(sc, "d") == 0) o->scenario = DHW_SCEN_D;
            else if (strcmp(sc, "e") == 0) o->scenario = DHW_SCEN_E;
            else if (strcmp(sc, "f") == 0) o->scenario = DHW_SCEN_F;
            else if (strcmp(sc, "g") == 0) o->scenario = DHW_SCEN_G;
            else if (strcmp(sc, "h") == 0) o->scenario = DHW_SCEN_H;
            else if (strcmp(sc, "i") == 0) o->scenario = DHW_SCEN_I;
            else return -1;
        } else if (strcmp(argv[i], "--quiet-ms") == 0 && i + 1 < argc) {
            if (parse_u32(argv[++i], &o->quiet_ms) != 0) return -1;
        } else if (strcmp(argv[i], "--timeout") == 0 && i + 1 < argc) {
            uint32_t ts = 0;
            if (parse_u32(argv[++i], &ts) != 0 || ts == 0 || ts > 120) return -1;
            o->timeout_sec = (int)ts;
        } else if (strcmp(argv[i], "--input-event") == 0 && i + 1 < argc) {
            if (parse_input_event_arg(o, argv[++i]) != 0) return -1;
        } else if (strcmp(argv[i], "--ptr-move") == 0 && i + 1 < argc) {
            if (parse_ptr_move_arg(o, argv[++i]) != 0) return -1;
        } else if (strcmp(argv[i], "--ptr-btn") == 0 && i + 1 < argc) {
            if (parse_ptr_btn_arg(o, argv[++i]) != 0) return -1;
        } else if (strcmp(argv[i], "--passphrase-attempt") == 0 && i + 1 < argc) {
            if (parse_passphrase_arg(o, argv[++i]) != 0) return -1;
        } else return -1;
    }
    if (o->require_floor && !o->floor_file) return -1;
    if (o->require_tpm_nv && !o->tpm_nv_file) return -1;
    if (o->tpm_nv_init && !o->tpm_nv_file) return -1;
    if (o->tpm_anchor_file && !o->tpm_nv_file) return -1;
    return o->kernel_path ? 0 : -1;
}

static int init_tpm_state(const VmmOpts *o, TpmCrbState *tpm) {
    memset(tpm, 0, sizeof *tpm);
    tpm->nv_path = o->tpm_nv_file;
    tpm->anchor_path = o->tpm_anchor_file;
    tpm->tpm_idle = 1u;
    init_empty_tpm_nv(&tpm->nv);
    if (o->tpm_nv_file && load_tpm_nv_file(o->tpm_nv_file, &tpm->nv) != 0) {
        struct stat tst;
        if (lstat(o->tpm_nv_file, &tst) == 0) {
            fprintf(stderr, "desktop_hw_vmm: TPM_NV_CORRUPT: %s\n", o->tpm_nv_file);
            return -1;
        }
        if (o->require_tpm_nv && !o->tpm_nv_init) {
            fprintf(stderr, "desktop_hw_vmm: TPM_NV_MISSING: %s (pass --tpm-nv-init to initialize)\n", o->tpm_nv_file);
            return -1;
        }
    }
    if (o->tpm_anchor_file) {
        struct stat ast;
        if (lstat(o->tpm_anchor_file, &ast) == 0) {
            TpmAnchorImage anc;
            if (load_tpm_anchor_file(o->tpm_anchor_file, &anc) != 0) {
                fprintf(stderr, "desktop_hw_vmm: TPM_ANCHOR_CORRUPT: %s\n", o->tpm_anchor_file);
                return -1;
            }
            uint64_t cur_wctr = tpm_nv_get_wctr(&tpm->nv);
            uint8_t cur_digest[32];
            uint32_t cur_dw = (uint32_t)tpm_nv_get_digest(&tpm->nv, cur_digest);
            if (tpm->nv.nv_gen < anc.anchor_nv_gen || cur_wctr < anc.anchor_wctr ||
                (anc.digest_written != 0u &&
                 (cur_dw == 0u || (tpm->nv.nv_gen == anc.anchor_nv_gen &&
                                   memcmp(cur_digest, anc.anchor_digest, 32u) != 0)))) {
                fprintf(stderr,
                        "desktop_hw_vmm: TPM_NV_REPLAY: nv_gen=%" PRIu64 " anchor_nv_gen=%" PRIu64
                        " wctr=%" PRIu64 " anchor_wctr=%" PRIu64 "\n",
                        tpm->nv.nv_gen, anc.anchor_nv_gen, cur_wctr, anc.anchor_wctr);
                return -1;
            }
        } else if (o->require_tpm_nv && !o->tpm_nv_init) {
            fprintf(stderr, "desktop_hw_vmm: TPM_ANCHOR_MISSING: %s (pass --tpm-nv-init to initialize)\n",
                    o->tpm_anchor_file);
            return -1;
        }
    }
    return 0;
}

int main(int argc, char **argv) {
    (void)signal(SIGPIPE, SIG_IGN);
    VmmOpts o;
    if (parse_args(argc, argv, &o) != 0) {
        fprintf(stderr, "Usage: desktop_hw_vmm --kernel ELF [--scenario a|b|c|d|e|f|g|h] "
                        "[--blk-image FILE] [--blk-op write|verify|rollback-bump] [--floor-file FILE] "
                        "[--tpm-nv FILE] [--tpm-anchor FILE] [--require-tpm-nv] [--tpm-nv-init] "
                        "[--sealed-wctr N] [--scanout-ppm|--scanout-out FILE] [--lock-ppm FILE] "
                        "[--unlock-ppm FILE] [--input-event T:C:V:MS] [--ptr-move X:Y:MS] "
                        "[--ptr-btn B:D:A:MS] [--passphrase-attempt STR:MS] [--quiet-ms MS]\n");
        return 2;
    }

    int kvm_fd = open(o.kvm_dev, O_RDWR | O_CLOEXEC);
    if (kvm_fd < 0) { fprintf(stderr, "desktop_hw_vmm: cannot open %s: %s\n", o.kvm_dev, strerror(errno)); return EXIT_NO_KVM; }
    if (ioctl(kvm_fd, KVM_GET_API_VERSION, 0) != KVM_API_VERSION) { close(kvm_fd); return EXIT_NO_KVM; }

    int vm_fd = ioctl(kvm_fd, KVM_CREATE_VM, 0);
    if (vm_fd < 0 || ioctl(vm_fd, KVM_CREATE_IRQCHIP, 0) != 0) {
        if (vm_fd >= 0) close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    uint8_t *ram = (uint8_t *)mmap(NULL, DHW_RAM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    uint64_t entry_rip = 0;
    if (ram == MAP_FAILED || load_elf64(o.kernel_path, ram, &entry_rip) != 0) {
        if (ram != MAP_FAILED) munmap(ram, DHW_RAM_SIZE);
        close(vm_fd); close(kvm_fd);
        return 1;
    }

    DhwBootInfo bi = {DHW_BOOTINFO_MAGIC, o.scenario, o.quiet_ms, o.sealed_wctr, o.blk_op, o.interactive_flags};
    memcpy(ram + DHW_BOOTINFO_GPA, &bi, sizeof bi);

    struct kvm_userspace_memory_region mem = {
        .slot = 0, .flags = 0, .guest_phys_addr = 0,
        .memory_size = DHW_RAM_SIZE, .userspace_addr = (uint64_t)(uintptr_t)ram
    };
    int vcpu_fd = -1, run_sz = 0;
    struct kvm_run *run = MAP_FAILED;
    if (ioctl(vm_fd, KVM_SET_USER_MEMORY_REGION, &mem) != 0 ||
        (vcpu_fd = ioctl(vm_fd, KVM_CREATE_VCPU, 0)) < 0 ||
        (run_sz = ioctl(kvm_fd, KVM_GET_VCPU_MMAP_SIZE, 0)) < (int)sizeof(struct kvm_run) ||
        (run = (struct kvm_run *)mmap(NULL, (size_t)run_sz, PROT_READ | PROT_WRITE, MAP_SHARED, vcpu_fd, 0)) == MAP_FAILED ||
        setup_long_mode(kvm_fd, vcpu_fd, ram, entry_rip) != 0) {
        if (run != MAP_FAILED) munmap(run, (size_t)run_sz);
        if (vcpu_fd >= 0) close(vcpu_fd);
        munmap(ram, DHW_RAM_SIZE); close(vm_fd); close(kvm_fd);
        return 1;
    }

    size_t rgb_bytes = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
    GpuState gpu;
    memset(&gpu, 0, sizeof gpu);
    gpu.flush_sak_gen = 0xFFFFFFFFu;
    gpu.lock_gen = 0xFFFFFFFFu;
    gpu.scanout_rgb = (uint8_t *)malloc(rgb_bytes);
    gpu.lock_rgb = o.lock_ppm ? (uint8_t *)malloc(rgb_bytes) : NULL;
    gpu.unlock_rgb = o.unlock_ppm ? (uint8_t *)malloc(rgb_bytes) : NULL;

    KsState ks;
    memset(&ks, 0, sizeof ks);
    ks.cur_wctr = 1u;
    ks.floor_path = o.floor_file;

    TpmCrbState tpm;
    BlkState blk;
    memset(&blk, 0, sizeof blk);
    blk.dirfd = -1;

    InteractiveState is;
    memset(&is, 0, sizeof is);
    int is_interactive = (o.interactive_sock != NULL || o.input_script != NULL);
    sigset_t alrm_set;
    int init_err = (!gpu.scanout_rgb || (o.lock_ppm && !gpu.lock_rgb) || (o.unlock_ppm && !gpu.unlock_rgb));
    if (!init_err && (sigemptyset(&alrm_set) != 0 || sigaddset(&alrm_set, SIGALRM) != 0)) {
        init_err = 1;
    }
    if (!init_err && is_interactive) {
        if (ioctl(kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_IMMEDIATE_EXIT) <= 0) {
            fprintf(stderr, "desktop_hw_vmm: KVM_CAP_IMMEDIATE_EXIT unsupported\n");
            init_err = 1;
        } else {
            struct sigaction sa;
            memset(&sa, 0, sizeof sa);
            sa.sa_handler = dhw_sigalrm_noop;
            if (sigemptyset(&sa.sa_mask) != 0 ||
                sigaction(SIGALRM, &sa, NULL) != 0 ||
                pthread_sigmask(SIG_BLOCK, &alrm_set, NULL) != 0) {
                init_err = 1;
            } else {
                _Static_assert(offsetof(struct kvm_signal_mask, sigset) == sizeof(uint32_t),
                               "kvm_signal_mask.sigset must start at offset 4");
                uint8_t kmask_buf[sizeof(uint32_t) + 8u];
                memset(kmask_buf, 0, sizeof kmask_buf);
                uint32_t kmask_len = 8u; /* Linux x86-64 sigset size = 8 bytes */
                memcpy(kmask_buf, &kmask_len, sizeof kmask_len);
                sigset_t cur_mask;
                if (sigemptyset(&cur_mask) != 0 ||
                    pthread_sigmask(SIG_SETMASK, NULL, &cur_mask) != 0 ||
                    sigdelset(&cur_mask, SIGALRM) != 0) {
                    init_err = 1;
                } else {
                    memcpy(kmask_buf + offsetof(struct kvm_signal_mask, sigset), &cur_mask, 8u);
                    if (ioctl(vcpu_fd, KVM_SET_SIGNAL_MASK, kmask_buf) != 0) {
                        fprintf(stderr, "desktop_hw_vmm: KVM_SET_SIGNAL_MASK failed: %s\n", strerror(errno));
                        init_err = 1;
                    }
                }
            }
        }
        gpu.quiet_stdout = 1;
    }
    if (!init_err && o.floor_file && load_floor_file(o.floor_file, &ks.cur_wctr) != 0) {
        struct stat fst;
        if (o.require_floor || lstat(o.floor_file, &fst) == 0) {
            fprintf(stderr, "desktop_hw_vmm: missing, corrupt, or invalid floor file %s\n", o.floor_file);
            init_err = 1;
        }
    }
    if (!init_err && init_tpm_state(&o, &tpm) != 0) init_err = 1;
    if (!init_err && blk_init(&blk, o.blk_image_file) != 0) init_err = 1;
    if (!init_err && interactive_init(&is, &o) != 0) init_err = 1;

    if (!init_err && is.enabled) {
        struct itimerval it;
        memset(&it, 0, sizeof it);
        it.it_interval.tv_sec = 0;
        it.it_interval.tv_usec = 10000; /* 10 ms tick */
        it.it_value.tv_sec = 0;
        it.it_value.tv_usec = 10000;
        if (setitimer(ITIMER_REAL, &it, NULL) != 0) init_err = 1;
    }

    int rc = init_err ? 1 : 0;
    int ev_idx = 0, shutdown_ok = 0;
    int eintr_test_armed = (is.enabled && o.test_eintr_before_entry) ? 1 : 0;
    uint32_t vmm_clock_ms = 0u;
    uint64_t t0_ns = now_ns();
    uint64_t deadline_ns = t0_ns + (uint64_t)o.timeout_sec * 1000000000ull;

    while (rc == 0 && !shutdown_ok) {
        if (is.enabled) {
            interactive_poll(&is, &gpu);
            if (interactive_check_watchdog(&is) != 0) { rc = 1; break; }
            if (is.quit_requested) { shutdown_ok = 1; break; }
            if (eintr_test_armed) {
                eintr_test_armed = 0;
                (void)pthread_kill(pthread_self(), SIGALRM);
            }
        }
        if (now_ns() > deadline_ns) { fprintf(stderr, "desktop_hw_vmm: guest timeout after %d s\n", o.timeout_sec); rc = 1; break; }
        int rrc = ioctl(vcpu_fd, KVM_RUN, 0);
        if (rrc != 0) {
            if (errno == EINTR) {
                if (is.enabled) {
                    ++is.eintr_count;
                    struct timespec zts = {0, 0};
                    while (sigtimedwait(&alrm_set, NULL, &zts) > 0) {}
                    run->immediate_exit = 0;
                }
                continue;
            }
            fprintf(stderr, "desktop_hw_vmm: KVM_RUN failed: %s\n", strerror(errno));
            rc = 1; break;
        }
        if (run->exit_reason == KVM_EXIT_INTR) {
            if (is.enabled) {
                struct timespec zts = {0, 0};
                while (sigtimedwait(&alrm_set, NULL, &zts) > 0) {}
                run->immediate_exit = 0;
            }
            continue;
        } else if (run->exit_reason == KVM_EXIT_IO) {
            size_t io_bytes = (size_t)run->io.size * (size_t)run->io.count;
            if (run->io.data_offset >= (uint64_t)run_sz ||
                io_bytes > (size_t)run_sz - (size_t)run->io.data_offset) {
                rc = 1; break;
            }
            uint8_t *p = (uint8_t *)run + run->io.data_offset;
            if (run->io.direction == KVM_EXIT_IO_OUT && run->io.port == DHW_COM1_PORT && run->io.size == 1) {
                if (!is.enabled) {
                    for (uint32_t i = 0; i < run->io.count; ++i) putchar((int)p[i]);
                    fflush(stdout);
                }
            } else if (run->io.direction == KVM_EXIT_IO_OUT && run->io.port == DHW_SHUTDOWN_PORT &&
                       run->io.size == 2 && run->io.count >= 1u) {
                uint16_t v = 0; memcpy(&v, p, 2);
                if (v == DHW_SHUTDOWN_VAL) shutdown_ok = 1;
            } else if (run->io.direction == KVM_EXIT_IO_IN) {
                memset(p, 0, io_bytes);
            }
        } else if (run->exit_reason == KVM_EXIT_MMIO) {
            if (run->mmio.len != 4u) { rc = 1; break; }
            uint64_t addr = (uint64_t)run->mmio.phys_addr;
            uint32_t val = 0;
            if (run->mmio.is_write) memcpy(&val, run->mmio.data, 4);
            int mrc = -1;
            if (addr >= DHW_GPU_MMIO_BASE && addr < DHW_GPU_MMIO_BASE + DHW_GPU_MMIO_SIZE)
                mrc = handle_gpu_mmio(&gpu, &is, ram, addr - DHW_GPU_MMIO_BASE, run->mmio.is_write, &val, &vmm_clock_ms, t0_ns);
            else if (addr >= DHW_INP_MMIO_BASE && addr < DHW_INP_MMIO_BASE + DHW_INP_MMIO_SIZE)
                mrc = handle_inp_mmio(&o, &is, &ev_idx, addr - DHW_INP_MMIO_BASE, run->mmio.is_write, &val, &vmm_clock_ms);
            else if (addr >= DHW_KS_MMIO_BASE && addr < DHW_KS_MMIO_BASE + DHW_KS_MMIO_SIZE)
                mrc = handle_ks_mmio(&ks, addr - DHW_KS_MMIO_BASE, run->mmio.is_write, &val);
            else if (addr >= DHW_BLK_MMIO_BASE && addr < DHW_BLK_MMIO_BASE + DHW_BLK_MMIO_SIZE)
                mrc = handle_blk_mmio(&blk, ram, addr - DHW_BLK_MMIO_BASE, run->mmio.is_write, &val);
            else if (addr >= DHW_TPM_CRB_BASE && addr < DHW_TPM_CRB_BASE + DHW_TPM_CRB_SIZE)
                mrc = handle_tpm_crb_mmio(&tpm, addr - DHW_TPM_CRB_BASE, run->mmio.is_write, &val);
            if (mrc != 0) {
                if (!is.watchdog_tripped) {
                    fprintf(stderr, "desktop_hw_vmm: MMIO fault addr=0x%" PRIx64 " write=%u\n", addr, run->mmio.is_write);
                }
                rc = 1; break;
            }
            if (!run->mmio.is_write) memcpy(run->mmio.data, &val, 4);
        } else {
            fprintf(stderr, "desktop_hw_vmm: unexpected KVM exit_reason=%u\n", run->exit_reason);
            rc = 1; break;
        }
    }

    if (is.enabled) {
        struct itimerval off_it;
        memset(&off_it, 0, sizeof off_it);
        (void)setitimer(ITIMER_REAL, &off_it, NULL);
        interactive_cleanup(&is);
    }

    if (rc == 0 && o.scanout_ppm && (!gpu.have_scanout || write_ppm_p6(o.scanout_ppm, gpu.scanout_rgb) != 0)) rc = 1;
    if (rc == 0 && o.lock_ppm && (!gpu.have_lock || write_ppm_p6(o.lock_ppm, gpu.lock_rgb) != 0)) rc = 1;
    if (rc == 0 && o.unlock_ppm && (!gpu.have_unlock || write_ppm_p6(o.unlock_ppm, gpu.unlock_rgb) != 0)) rc = 1;

    blk_cleanup(&blk);
    free(gpu.scanout_rgb); free(gpu.lock_rgb); free(gpu.unlock_rgb);
    munmap(run, (size_t)run_sz); close(vcpu_fd); munmap(ram, DHW_RAM_SIZE); close(vm_fd); close(kvm_fd);
    return rc;
}
