/* examples/alien_os/boot_stage1/stage1_kvm_vmm.c
 * Minimal x86-64 /dev/kvm VMM + live TCG libtpms TPM 2.0 CRB MMIO (0xFED40000) runner for Stage 1 qualification.
 *
 * Exits 77 with [SKIP] if /dev/kvm is unavailable on the host.
 * Supports:
 *   --guest <elf_or_raw>  : guest ELF64 binary (loads PT_LOAD segments at their p_paddr)
 *   --state-dir <dir>     : isolated directory for libtpms NVChip persistence
 *   --tamper-mirror-a     : corrupt Mirror A CRC32C (tests Mirror B failover via compiled Alien s1_aosc_select)
 *   --tamper-both-mirrors : corrupt BOTH AOSC mirrors (tests fail-closed RECOVERY)
 *   --tamper-rollback     : set rel_svn < floor (tests compiled Alien Root 3 s1_ba_release_admit denial)
 *   --tamper-handoff      : corrupt BootHandoff magic (tests SPINE-9 k s1_handoff_b13_check fail-closed)
 *   --bench <N>           : execute N fresh /dev/kvm + libtpms boots and emit JSON latency & memory metrics
 */
#define _GNU_SOURCE
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/kvm.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>

#include <libtpms/tpm_error.h>
#include <libtpms/tpm_library.h>
#include <libtpms/tpm_memory.h>
#include <libtpms/tpm_types.h>

#define GUEST_RAM_SIZE (4ULL * 1024ULL * 1024ULL) /* 4 MiB identity-mapped RAM */
#define PML4_ADDR      0x002000ULL
#define PDPT_ADDR      0x003000ULL
#define PD_ADDR        0x004000ULL
#define MEDIA_ADDR     0x200000ULL

#define CRB_BASE       0xFED40000ULL
#define CRB_SIZE       0x1000ULL
#define CRB_CTRL_STS   0x44ULL
#define CRB_CTRL_START 0x4CULL
#define CRB_DATA_OFF   0x80ULL
#define CRB_DATA_LEN   3968ULL

static uint32_t crc32c_sw(const uint8_t *buf, size_t len) {
    uint32_t crc = 0xFFFFFFFFu;
    for (size_t i = 0; i < len; i++) {
        crc ^= buf[i];
        for (int k = 0; k < 8; k++) crc = (crc & 1u) ? ((crc >> 1) ^ 0x82F63B78u) : (crc >> 1);
    }
    return crc ^ 0xFFFFFFFFu;
}
static void wr_le16(uint8_t *p, uint16_t v) { p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); }
static void wr_le32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); p[2] = (uint8_t)(v >> 16); p[3] = (uint8_t)(v >> 24);
}
static void wr_le64(uint8_t *p, uint64_t v) {
    wr_le32(p, (uint32_t)v); wr_le32(p + 4, (uint32_t)(v >> 32));
}
static uint32_t rd_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}

/* Populate a valid 128-byte AOSC record (matching lib/os_boot_codec.aln & lib/os_boot_ctl.aln byte-for-byte) */
static void build_aosc(uint8_t out[128], uint64_t bcb_seq, uint64_t boot_seq, uint8_t active) {
    memset(out, 0, 128);
    wr_le32(out + 0, 0x43534F41u); /* "AOSC" */
    wr_le16(out + 4, 1u);          /* ver = 1 */
    wr_le16(out + 6, 0u);          /* flags = 0 */
    wr_le64(out + 8, bcb_seq);
    wr_le64(out + 16, boot_seq);
    out[24] = active;
    out[25] = 2u; out[26] = 1u;    /* Slot A: GOOD, tries=1 */
    out[27] = 2u; out[28] = 1u;    /* Slot B: GOOD, tries=1 */
    for (int i = 0; i < 32; i++) {
        out[32 + i] = (uint8_t)(0xA0u + i); /* Slot A rel_cid */
        out[64 + i] = (uint8_t)(0xB0u + i); /* Slot B rel_cid */
    }
    wr_le32(out + 96,  3u);        /* Slot A svn = 3 */
    wr_le32(out + 100, 4u);        /* Slot B svn = 4 */
    wr_le64(out + 104, 10u);       /* Slot A seq = 10 */
    wr_le64(out + 112, 11u);       /* Slot B seq = 11 */
    wr_le32(out + 124, crc32c_sw(out, 124));
}

static int tpm_startup_clear(void) {
    unsigned char cmd[12] = {0x80, 0x01, 0x00, 0x00, 0x00, 0x0C, 0x00, 0x00, 0x01, 0x44, 0x00, 0x00};
    unsigned char *rsp = NULL;
    uint32_t rlen = 0, rbuf = 0;
    TPM_RESULT rc = TPMLIB_Process(&rsp, &rlen, &rbuf, cmd, sizeof(cmd));
    int ok = (rc == TPM_SUCCESS && rsp && rlen >= 10 && rd_be32(rsp + 6) == 0u);
    TPM_Free(rsp);
    return ok ? 0 : -1;
}

static int load_guest_elf(const char *path, uint8_t *ram, uint64_t *out_entry) {
    FILE *f = fopen(path, "rb");
    if (!f) return -1;
    Elf64_Ehdr eh;
    if (fread(&eh, 1, sizeof(eh), f) != sizeof(eh) || memcmp(eh.e_ident, ELFMAG, SELFMAG) != 0) {
        fclose(f);
        return -2;
    }
    *out_entry = eh.e_entry;
    for (uint16_t i = 0; i < eh.e_phnum; i++) {
        Elf64_Phdr ph;
        if (fseek(f, (long)(eh.e_phoff + (uint64_t)i * eh.e_phentsize), SEEK_SET) != 0 ||
            fread(&ph, 1, sizeof(ph), f) != sizeof(ph)) {
            fclose(f);
            return -3;
        }
        if (ph.p_type != PT_LOAD || ph.p_memsz == 0) continue;
        if (ph.p_paddr + ph.p_memsz > GUEST_RAM_SIZE) { fclose(f); return -4; }
        memset(ram + ph.p_paddr, 0, ph.p_memsz);
        if (ph.p_filesz > 0) {
            if (fseek(f, (long)ph.p_offset, SEEK_SET) != 0 ||
                fread(ram + ph.p_paddr, 1, ph.p_filesz, f) != ph.p_filesz) {
                fclose(f);
                return -5;
            }
        }
    }
    fclose(f);
    return 0;
}

static void setup_long_mode(int vcpu_fd, uint8_t *ram, uint64_t entry) {
    /* Identity-map first 4 MiB via two 2 MiB pages (0x000000..0x3FFFFF) + CRB MMIO (0xFED40000 -> 2 MiB page at 0xFEC00000) */
    uint64_t *pml4 = (uint64_t *)(ram + PML4_ADDR);
    uint64_t *pdpt = (uint64_t *)(ram + PDPT_ADDR);
    uint64_t *pd0  = (uint64_t *)(ram + PD_ADDR);
    uint64_t *pd3  = (uint64_t *)(ram + PD_ADDR + 0x1000ULL);
    memset(pml4, 0, 4096); memset(pdpt, 0, 4096); memset(pd0, 0, 4096); memset(pd3, 0, 4096);
    pml4[0] = PDPT_ADDR | 3ULL;
    pdpt[0] = PD_ADDR | 3ULL;              /* 0..1 GiB */
    pdpt[3] = (PD_ADDR + 0x1000ULL) | 3ULL;/* 3..4 GiB (covers 0xFED40000!) */
    pd0[0] = 0x000000ULL | 0x83ULL;        /* 0..2 MiB */
    pd0[1] = 0x200000ULL | 0x83ULL;        /* 2..4 MiB */
    /* 0xFED40000 is inside 3..4 GiB at PD index (0xFED40000 - 0xC0000000) / 2 MiB = 0x1F6 = 502 */
    pd3[502] = 0xFEC00000ULL | 0x9BULL;    /* Present | RW | PS | PWT | PCD (uncacheable MMIO) */

    struct kvm_sregs sregs;
    ioctl(vcpu_fd, KVM_GET_SREGS, &sregs);
    sregs.cr3 = PML4_ADDR;
    sregs.cr4 = (1ULL << 5); /* PAE */
    sregs.cr0 = (1ULL << 0) | (1ULL << 4) | (1ULL << 31); /* PE | ET | PG */
    sregs.efer = (1ULL << 8) | (1ULL << 10); /* LME | LMA */

    struct kvm_segment cs = {0};
    cs.base = 0; cs.limit = 0xFFFFFFFFu; cs.selector = 0x08; cs.type = 11; cs.present = 1; cs.s = 1; cs.l = 1; cs.g = 1;
    struct kvm_segment ds = {0};
    ds.base = 0; ds.limit = 0xFFFFFFFFu; ds.selector = 0x10; ds.type = 3; ds.present = 1; ds.s = 1; ds.g = 1;
    sregs.cs = cs; sregs.ds = ds; sregs.es = ds; sregs.fs = ds; sregs.gs = ds; sregs.ss = ds;
    ioctl(vcpu_fd, KVM_SET_SREGS, &sregs);

    struct kvm_regs regs;
    memset(&regs, 0, sizeof(regs));
    regs.rip = entry;
    regs.rflags = 2ULL;
    ioctl(vcpu_fd, KVM_SET_REGS, &regs);
}

static uint64_t mono_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

typedef struct {
    int      ok;
    double   boot_us;
    uint64_t peak_mem;
    int      crb_zero_verified;
    char     serial[512];
} RunRes;

static RunRes run_once(int kvm_fd, const char *guest_path, int tamper_ma, int tamper_both,
                       int tamper_rb, int tamper_ho) {
    RunRes out;
    memset(&out, 0, sizeof(out));

    /* Fresh TCG libtpms TPM 2.0 instance for every boot */
    if (TPMLIB_ChooseTPMVersion(TPMLIB_TPM_VERSION_2) != TPM_SUCCESS ||
        TPMLIB_MainInit() != TPM_SUCCESS || tpm_startup_clear() != 0) {
        return out;
    }

    int vm_fd = ioctl(kvm_fd, KVM_CREATE_VM, 0);
    if (vm_fd < 0) { TPMLIB_Terminate(); return out; }

    uint8_t *ram = mmap(NULL, GUEST_RAM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (ram == MAP_FAILED) { close(vm_fd); TPMLIB_Terminate(); return out; }

    uint64_t entry = 0;
    if (load_guest_elf(guest_path, ram, &entry) != 0) {
        munmap(ram, GUEST_RAM_SIZE); close(vm_fd); TPMLIB_Terminate();
        return out;
    }

    /* Populate BootMedia at 0x200000 */
    uint8_t *bm = ram + MEDIA_ADDR;
    memset(bm, 0, 512);
    build_aosc(bm + 0,   7u, 12u, 1u); /* Mirror A: seq=7, active=Slot B (1) */
    build_aosc(bm + 128, 6u, 11u, 1u); /* Mirror B: seq=6, active=Slot B (1) */
    if (tamper_ma || tamper_both) bm[10] ^= 0xFFu;       /* corrupt Mirror A */
    if (tamper_both)              bm[128 + 10] ^= 0xFFu; /* corrupt Mirror B */

    /* 18 packed i64 args for s1_ba_release_admit (Root 3) at offset 256 */
    int64_t admit[18] = {
        2, 2, 0, 0, 0,         /* n_valid=2, thr=2, rotating=0, n_cur=0, thr_cur=0 */
        2, 2, 1, 1,            /* rel_kind=2, want_kind=2, rel_epoch=1, eff_epoch=1 */
        tamper_rb ? 2 : 4, 3, 100, /* rel_svn (2<3 if tamper_rb else 4>=3), floor=3, max_svn=100 */
        7, 7, 2, 2, 1, 1       /* rel_class=dev_class=7, tier=2, min_s1=1 <= s1_ver=1 */
    };
    for (int i = 0; i < 18; i++) wr_le64(bm + 256 + i * 8, (uint64_t)admit[i]);
    wr_le64(bm + 400, 12ULL);                  /* boot_count */
    wr_le32(bm + 408, 1u);                     /* mode = VENDOR */
    wr_le32(bm + 412, 0u);                     /* force_recovery = 0 */
    wr_le32(bm + 416, tamper_ho ? 1u : 0u);    /* tamper_handoff */

    struct kvm_userspace_memory_region reg = {
        .slot = 0, .flags = 0, .guest_phys_addr = 0, .memory_size = GUEST_RAM_SIZE,
        .userspace_addr = (uint64_t)(uintptr_t)ram
    };
    if (ioctl(vm_fd, KVM_SET_USER_MEMORY_REGION, &reg) < 0) {
        munmap(ram, GUEST_RAM_SIZE); close(vm_fd); TPMLIB_Terminate();
        return out;
    }

    int vcpu_fd = ioctl(vm_fd, KVM_CREATE_VCPU, 0);
    int run_sz = ioctl(kvm_fd, KVM_GET_VCPU_MMAP_SIZE, 0);
    struct kvm_run *run = mmap(NULL, (size_t)run_sz, PROT_READ | PROT_WRITE, MAP_SHARED, vcpu_fd, 0);
    setup_long_mode(vcpu_fd, ram, entry);

    uint8_t crb_mmio[CRB_SIZE];
    memset(crb_mmio, 0, sizeof(crb_mmio));
    size_t ser_len = 0;
    uint64_t t0 = mono_ns();
    int halted = 0;

    for (int iters = 0; iters < 200000; iters++) {
        if (ioctl(vcpu_fd, KVM_RUN, 0) < 0) break;
        if (run->exit_reason == KVM_EXIT_HLT) { halted = 1; break; }
        if (run->exit_reason == KVM_EXIT_IO) {
            if (run->io.direction == KVM_EXIT_IO_OUT && run->io.port == 0x3F8 && ser_len + 1 < sizeof(out.serial)) {
                uint8_t *p = (uint8_t *)run + run->io.data_offset;
                out.serial[ser_len++] = (char)p[0];
                out.serial[ser_len] = '\0';
            }
        } else if (run->exit_reason == KVM_EXIT_MMIO) {
            uint64_t addr = run->mmio.phys_addr;
            uint32_t len = run->mmio.len;
            if (addr >= CRB_BASE && addr + len <= CRB_BASE + CRB_SIZE) {
                uint64_t off = addr - CRB_BASE;
                if (run->mmio.is_write) {
                    memcpy(crb_mmio + off, run->mmio.data, len);
                    if (off == CRB_CTRL_START && len == 4 && crb_mmio[CRB_CTRL_START] == 1u) {
                        uint32_t clen = rd_be32(crb_mmio + CRB_DATA_OFF + 2);
                        unsigned char *rsp = NULL;
                        uint32_t rlen = 0, rbuf = 0;
                        TPM_RESULT rc = (clen >= 10 && clen <= CRB_DATA_LEN)
                            ? TPMLIB_Process(&rsp, &rlen, &rbuf, crb_mmio + CRB_DATA_OFF, clen)
                            : TPM_FAIL;
                        if (rc == TPM_SUCCESS && rsp && rlen <= CRB_DATA_LEN) {
                            memcpy(crb_mmio + CRB_DATA_OFF, rsp, rlen);
                            wr_le32(crb_mmio + CRB_CTRL_STS, 0u);
                        } else {
                            wr_le32(crb_mmio + CRB_CTRL_STS, 1u);
                        }
                        TPM_Free(rsp);
                        wr_le32(crb_mmio + CRB_CTRL_START, 0u);
                    }
                } else {
                    memcpy(run->mmio.data, crb_mmio + off, len);
                }
            }
        } else {
            break;
        }
    }
    uint64_t t1 = mono_ns();
    out.boot_us = (double)(t1 - t0) / 1000.0;
    out.ok = halted;

    /* VMM-side independent audit of SPINE-9 (n): verify CRB data buffer was zeroed! */
    int crb_all_zero = 1;
    for (size_t i = CRB_DATA_OFF; i < CRB_SIZE; i++) {
        if (crb_mmio[i] != 0u) { crb_all_zero = 0; break; }
    }
    out.crb_zero_verified = crb_all_zero;
    const char *pm = strstr(out.serial, "peak_mem=");
    if (pm) out.peak_mem = strtoull(pm + 9, NULL, 10);

    munmap(run, (size_t)run_sz);
    close(vcpu_fd);
    munmap(ram, GUEST_RAM_SIZE);
    close(vm_fd);
    TPMLIB_Terminate();
    return out;
}

static int cmp_dbl(const void *a, const void *b) {
    double da = *(const double *)a, db = *(const double *)b;
    return (da < db) ? -1 : (da > db) ? 1 : 0;
}

int main(int argc, char **argv) {
    const char *guest_path = NULL;
    const char *state_dir = NULL;
    int tamper_ma = 0, tamper_both = 0, tamper_rb = 0, tamper_ho = 0, bench_n = 0;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--guest") == 0 && i + 1 < argc) guest_path = argv[++i];
        else if (strcmp(argv[i], "--state-dir") == 0 && i + 1 < argc) state_dir = argv[++i];
        else if (strcmp(argv[i], "--tamper-mirror-a") == 0) tamper_ma = 1;
        else if (strcmp(argv[i], "--tamper-both-mirrors") == 0) tamper_both = 1;
        else if (strcmp(argv[i], "--tamper-rollback") == 0) tamper_rb = 1;
        else if (strcmp(argv[i], "--tamper-handoff") == 0) tamper_ho = 1;
        else if (strcmp(argv[i], "--bench") == 0 && i + 1 < argc) bench_n = atoi(argv[++i]);
        else { fprintf(stderr, "unknown arg: %s\n", argv[i]); return 2; }
    }
    if (!guest_path) { fprintf(stderr, "missing --guest <elf>\n"); return 2; }
    if (state_dir && chdir(state_dir) != 0) { perror("chdir"); return 1; }

    int kvm_fd = open("/dev/kvm", O_RDWR | O_CLOEXEC);
    if (kvm_fd < 0) {
        fprintf(stderr, "[SKIP] stage1_kvm_vmm: /dev/kvm unavailable (%s)\n", strerror(errno));
        return 77;
    }

    if (bench_n > 0) {
        if (bench_n > 200) bench_n = 200;
        double samples[200];
        uint64_t peak_mem = 0;
        int all_ok = 1;
        /* 2 warmups */
        for (int w = 0; w < 2; w++) (void)run_once(kvm_fd, guest_path, 0, 0, 0, 0);
        for (int i = 0; i < bench_n; i++) {
            RunRes r = run_once(kvm_fd, guest_path, 0, 0, 0, 0);
            if (!r.ok || !strstr(r.serial, "status=OK") || !r.crb_zero_verified) all_ok = 0;
            samples[i] = r.boot_us;
            if (r.peak_mem > peak_mem) peak_mem = r.peak_mem;
        }
        qsort(samples, (size_t)bench_n, sizeof(double), cmp_dbl);
        double p50 = samples[bench_n / 2];
        double p95 = samples[(bench_n * 95) / 100];
        double mn  = samples[0];
        printf("{\"ok\":%s,\"runs\":%d,\"p50_us\":%.2f,\"p95_us\":%.2f,\"min_us\":%.2f,\"peak_working_mem_bytes\":%llu,\"budget_bytes\":458752}\n",
               all_ok ? "true" : "false", bench_n, p50, p95, mn, (unsigned long long)peak_mem);
        close(kvm_fd);
        return all_ok ? 0 : 1;
    }

    RunRes r = run_once(kvm_fd, guest_path, tamper_ma, tamper_both, tamper_rb, tamper_ho);
    close(kvm_fd);
    printf("%s", r.serial);
    if (r.serial[0] && r.serial[strlen(r.serial) - 1] != '\n') printf("\n");
    printf("VMM_AUDIT halted=%d crb_zero=%d boot_us=%.2f peak_mem=%llu\n",
           r.ok, r.crb_zero_verified, r.boot_us, (unsigned long long)r.peak_mem);
    return r.ok ? 0 : 1;
}
