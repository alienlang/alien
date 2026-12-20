/* examples/alien_os/boot_stage1/stage1_kvm_vmm.c
 * Razor-thin C-ABI KVM ioctl/mmap/signal + libtpms NV callback shim for Stage 1 qualification.
 * CLI, ELF64, BootMedia/AOSC, TPM 2.0 wire codecs, K11 soak, and --bench live in stage1_kvm_vmm_*.aln.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/kvm.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>
#include <libtpms/tpm_error.h>
#include <libtpms/tpm_library.h>
#include <libtpms/tpm_memory.h>
#include <libtpms/tpm_types.h>

#define GUEST_RAM_SIZE (4ULL * 1024ULL * 1024ULL)
#define CRB_BASE       0xFED40000ULL
#define CRB_SIZE       0x1000ULL
#define CRB_CTRL_STS   0x44ULL
#define CRB_CTRL_START 0x4CULL
#define CRB_DATA_OFF   0x80ULL
#define CRB_DATA_LEN   3968ULL

static void wr_le32(uint8_t *p, uint32_t v) { memcpy(p, &v, 4); }
static uint32_t rd_le32(const uint8_t *p) { uint32_t v; memcpy(&v, p, 4); return v; }
static uint32_t rd_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}
static uint64_t mono_ns(void) {
    struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static volatile sig_atomic_t g_timed_out = 0;
static void on_sigalrm(int sig) { (void)sig; g_timed_out = 1; }

void s1_unsetenv_tpm_path(void) { unsetenv("TPM_PATH"); }
int s1_chdir(const char *dir) { if (chdir(dir) != 0) { perror("chdir"); return -1; } return 0; }
int s1_kvm_open(void) {
    int fd = open("/dev/kvm", O_RDWR | O_CLOEXEC);
    if (fd < 0) fprintf(stderr, "[SKIP] stage1_kvm_vmm: /dev/kvm unavailable (%s)\n", strerror(errno));
    return fd;
}
void s1_kvm_close(int fd) { if (fd >= 0) close(fd); }

static int g_nv_disk_mode = 0, g_nv_power_cut = 0, g_nv_cuts_triggered = 0;
static unsigned char *g_mem_perm = NULL;
static uint32_t g_mem_perm_len = 0;

static int nv_blob_path(char *dst, size_t cap, const char *name, int is_tmp) {
    if (!name || !name[0]) return -1;
    for (const char *p = name; *p; p++)
        if (*p == '/' || *p == '\\' || (*p == '.' && p[1] == '.')) return -1;
    int n = snprintf(dst, cap, is_tmp ? "soak_nv_%s.bin.tmp" : "soak_nv_%s.bin", name);
    return (n > 0 && (size_t)n < cap) ? 0 : -1;
}

static TPM_RESULT cb_nvram_init(void) { return TPM_SUCCESS; }

static TPM_RESULT cb_nvram_loaddata(unsigned char **data, uint32_t *length, uint32_t tpm_num, const char *name) {
    (void)tpm_num;
    if (!g_nv_disk_mode) {
        if (!name || strcmp(name, "permall") != 0 || !g_mem_perm || g_mem_perm_len == 0) return TPM_RETRY;
        unsigned char *cp = (unsigned char *)malloc(g_mem_perm_len);
        if (!cp) return TPM_FAIL;
        memcpy(cp, g_mem_perm, g_mem_perm_len); *data = cp; *length = g_mem_perm_len;
        return TPM_SUCCESS;
    }
    char path[160];
    if (nv_blob_path(path, sizeof(path), name, 0) != 0) return TPM_FAIL;
    FILE *f = fopen(path, "rb");
    if (!f) return (errno == ENOENT) ? TPM_RETRY : TPM_FAIL;
    long sz = (fseek(f, 0, SEEK_END) == 0) ? ftell(f) : -1;
    if (sz <= 0 || sz > 4 * 1024 * 1024 || fseek(f, 0, SEEK_SET) != 0) { fclose(f); return TPM_FAIL; }
    unsigned char *buf = (unsigned char *)malloc((size_t)sz);
    if (!buf || fread(buf, 1, (size_t)sz, f) != (size_t)sz) { free(buf); fclose(f); return TPM_FAIL; }
    fclose(f); *data = buf; *length = (uint32_t)sz;
    return TPM_SUCCESS;
}

static TPM_RESULT cb_nvram_storedata(const unsigned char *data, uint32_t length, uint32_t tpm_num, const char *name) {
    (void)tpm_num;
    if (!data || length == 0) return TPM_FAIL;
    if (!g_nv_disk_mode) {
        if (name && strcmp(name, "permall") == 0) {
            unsigned char *cp = (unsigned char *)malloc(length);
            if (!cp) return TPM_FAIL;
            memcpy(cp, data, length); free(g_mem_perm); g_mem_perm = cp; g_mem_perm_len = length;
        }
        return TPM_SUCCESS;
    }
    char path[160], tmp[160];
    if (nv_blob_path(path, sizeof(path), name, 0) != 0 || nv_blob_path(tmp, sizeof(tmp), name, 1) != 0) return TPM_FAIL;
    int fd = open(tmp, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (fd < 0) return TPM_FAIL;
    int cut = g_nv_power_cut, ok = 1;
    size_t target = cut ? ((length / 2u) ? (size_t)(length / 2u) : 1u) : (size_t)length, off = 0;
    while (off < target) {
        ssize_t w = write(fd, data + off, target - off);
        if (w <= 0) { if (w < 0 && errno == EINTR) continue; ok = 0; break; }
        off += (size_t)w;
    }
    if (cut) { if (ok && close(fd) == 0) g_nv_cuts_triggered++; return TPM_FAIL; }
    if (ok && fsync(fd) != 0) ok = 0;
    if (close(fd) != 0) ok = 0;
    if (!ok || rename(tmp, path) != 0) { unlink(tmp); return TPM_FAIL; }
    int dfd = open(".", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (dfd < 0) ok = 0; else { if (fsync(dfd) != 0) ok = 0; if (close(dfd) != 0) ok = 0; }
    return ok ? TPM_SUCCESS : TPM_FAIL;
}

static TPM_RESULT cb_nvram_deletename(uint32_t tpm_num, const char *name, TPM_BOOL mustExist) {
    (void)tpm_num;
    if (!g_nv_disk_mode) return TPM_SUCCESS;
    char path[160];
    if (nv_blob_path(path, sizeof(path), name, 0) != 0) return TPM_FAIL;
    return (unlink(path) == 0 || (!mustExist && errno == ENOENT)) ? TPM_SUCCESS : TPM_FAIL;
}

int s1_tpm_init(int disk_mode) {
    g_nv_disk_mode = disk_mode;
    if (!disk_mode) { free(g_mem_perm); g_mem_perm = NULL; g_mem_perm_len = 0; }
    struct libtpms_callbacks cbs = {
        .sizeOfStruct = (int)sizeof(cbs), .tpm_nvram_init = cb_nvram_init,
        .tpm_nvram_loaddata = cb_nvram_loaddata, .tpm_nvram_storedata = cb_nvram_storedata,
        .tpm_nvram_deletename = cb_nvram_deletename
    };
    if (TPMLIB_RegisterCallbacks(&cbs) != TPM_SUCCESS ||
        TPMLIB_ChooseTPMVersion(TPMLIB_TPM_VERSION_2) != TPM_SUCCESS) return -1;
    if (TPMLIB_MainInit() != TPM_SUCCESS) { TPMLIB_Terminate(); return -1; }
    return 0;
}
void s1_tpm_terminate(void) { TPMLIB_Terminate(); }
void s1_tpm_set_power_cut(int v) { if (v < 0) { g_nv_power_cut = 0; g_nv_cuts_triggered = 0; } else g_nv_power_cut = v; }
int s1_tpm_get_cuts(void) { return g_nv_cuts_triggered; }

int s1_tpm_process(const uint8_t *cmd, uint32_t clen, uint8_t *rsp_out, uint32_t rsp_cap) {
    if (!cmd || clen == 0 || !rsp_out || rsp_cap == 0) return -1;
    unsigned char *rsp = NULL; uint32_t rlen = 0, rbuf = 0;
    TPM_RESULT rc = TPMLIB_Process(&rsp, &rlen, &rbuf, (unsigned char *)cmd, clen);
    int ret = (rc == TPM_SUCCESS && rsp && rlen <= rsp_cap) ? (int)rlen : -1;
    if (ret >= 0) memcpy(rsp_out, rsp, rlen);
    TPM_Free(rsp);
    return ret;
}

typedef struct { int vm_fd; uint8_t *ram; } S1VmCtx;

void *s1_vm_alloc(int kvm_fd) {
    int vm_fd = ioctl(kvm_fd, KVM_CREATE_VM, 0);
    if (vm_fd < 0) return NULL;
    uint8_t *ram = mmap(NULL, GUEST_RAM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (ram == MAP_FAILED) { close(vm_fd); return NULL; }
    S1VmCtx *c = (S1VmCtx *)malloc(sizeof(*c));
    if (!c) { munmap(ram, GUEST_RAM_SIZE); close(vm_fd); return NULL; }
    c->vm_fd = vm_fd; c->ram = ram;
    return c;
}
uint8_t *s1_vm_ram(void *p) { S1VmCtx *c = (S1VmCtx *)p; return c ? c->ram : NULL; }
void s1_vm_free(void *p) {
    S1VmCtx *c = (S1VmCtx *)p;
    if (!c) return;
    if (c->ram) munmap(c->ram, GUEST_RAM_SIZE);
    if (c->vm_fd >= 0) close(c->vm_fd);
    free(c);
}

static int setup_long_mode(int vcpu_fd, uint8_t *ram, uint64_t entry) {
    enum { PML4 = 0x2000, PDPT = 0x3000, PD = 0x4000 };
    memset(ram + PML4, 0, 0x4000);
    ((uint64_t *)(ram + PML4))[0] = PDPT | 3ULL;
    ((uint64_t *)(ram + PDPT))[0] = PD | 3ULL;
    ((uint64_t *)(ram + PDPT))[3] = (PD + 0x1000ULL) | 3ULL;
    ((uint64_t *)(ram + PD))[0] = 0x000000ULL | 0x83ULL;
    ((uint64_t *)(ram + PD))[1] = 0x200000ULL | 0x83ULL;
    ((uint64_t *)(ram + PD + 0x1000))[502] = 0xFEC00000ULL | 0x9BULL;
    struct kvm_sregs sregs;
    if (ioctl(vcpu_fd, KVM_GET_SREGS, &sregs) < 0) return -1;
    sregs.cr3 = PML4; sregs.cr4 = (1ULL << 5);
    sregs.cr0 = (1ULL << 0) | (1ULL << 4) | (1ULL << 31);
    sregs.efer = (1ULL << 8) | (1ULL << 10);
    struct kvm_segment cs = {.limit = 0xFFFFFFFFu, .selector = 0x08, .type = 11, .present = 1, .s = 1, .l = 1, .g = 1};
    struct kvm_segment ds = {.limit = 0xFFFFFFFFu, .selector = 0x10, .type = 3, .present = 1, .s = 1, .g = 1};
    sregs.cs = cs; sregs.ds = ds; sregs.es = ds; sregs.fs = ds; sregs.gs = ds; sregs.ss = ds;
    struct kvm_regs regs = {.rip = entry, .rflags = 2ULL};
    return (ioctl(vcpu_fd, KVM_SET_SREGS, &sregs) < 0 || ioctl(vcpu_fd, KVM_SET_REGS, &regs) < 0) ? -1 : 0;
}

int s1_vm_run_and_free(void *p, int kvm_fd, uint64_t entry, uint8_t *serial_out, uint32_t serial_cap,
                       uint32_t *out_meta, double *out_us) {
    out_meta[0] = 0; out_meta[1] = 0; out_meta[2] = 0; *out_us = 0.0;
    S1VmCtx *ctx = (S1VmCtx *)p;
    if (!ctx) return -1;
    int vm_fd = ctx->vm_fd; uint8_t *ram = ctx->ram; free(ctx);
    struct kvm_userspace_memory_region reg = {.memory_size = GUEST_RAM_SIZE, .userspace_addr = (uint64_t)(uintptr_t)ram};
    if (ioctl(vm_fd, KVM_SET_USER_MEMORY_REGION, &reg) < 0) { munmap(ram, GUEST_RAM_SIZE); close(vm_fd); return -1; }
    int vcpu_fd = ioctl(vm_fd, KVM_CREATE_VCPU, 0);
    int run_sz = (vcpu_fd >= 0) ? ioctl(kvm_fd, KVM_GET_VCPU_MMAP_SIZE, 0) : -1;
    struct kvm_run *run = (run_sz > 0) ? mmap(NULL, (size_t)run_sz, PROT_READ | PROT_WRITE, MAP_SHARED, vcpu_fd, 0) : MAP_FAILED;
    if (vcpu_fd < 0 || run_sz <= 0 || run == MAP_FAILED || setup_long_mode(vcpu_fd, ram, entry) != 0) {
        if (run != MAP_FAILED && run_sz > 0) munmap(run, (size_t)run_sz);
        if (vcpu_fd >= 0) close(vcpu_fd);
        munmap(ram, GUEST_RAM_SIZE); close(vm_fd); return -1;
    }
    uint8_t crb[CRB_SIZE] = {0}; uint32_t ser_len = 0; uint64_t t0 = mono_ns();
    int halted = 0; g_timed_out = 0;
    struct sigaction sa = {.sa_handler = on_sigalrm}; sigaction(SIGALRM, &sa, NULL);
    struct itimerval itv = {{0, 100000}, {10, 0}}, ztv = {{0, 0}, {0, 0}}; setitimer(ITIMER_REAL, &itv, NULL);
    for (int iters = 0; iters < 200000; iters++) {
        if (g_timed_out || ioctl(vcpu_fd, KVM_RUN, 0) < 0) break;
        if (run->exit_reason == KVM_EXIT_HLT) { halted = 1; break; }
        if (run->exit_reason == KVM_EXIT_IO) {
            if (serial_out && run->io.direction == KVM_EXIT_IO_OUT && run->io.port == 0x3F8 &&
                run->io.size >= 1 && run->io.count >= 1) {
                uint64_t total = (uint64_t)run->io.size * (uint64_t)run->io.count;
                if (run->io.data_offset <= (uint64_t)run_sz && total <= (uint64_t)run_sz - run->io.data_offset) {
                    const uint8_t *sp = (const uint8_t *)run + run->io.data_offset;
                    for (uint32_t c = 0; c < run->io.count && ser_len < serial_cap; c++)
                        serial_out[ser_len++] = sp[(size_t)c * (size_t)run->io.size];
                }
            }
        } else if (run->exit_reason == KVM_EXIT_MMIO) {
            uint64_t addr = run->mmio.phys_addr; uint32_t len = run->mmio.len;
            if (len < 1 || len > sizeof(run->mmio.data) || addr < CRB_BASE || addr - CRB_BASE > CRB_SIZE - (uint64_t)len) break;
            uint64_t off = addr - CRB_BASE;
            if (run->mmio.is_write) {
                memcpy(crb + off, run->mmio.data, len);
                if (off == CRB_CTRL_START && len == 4 && rd_le32(crb + CRB_CTRL_START) == 1u) {
                    uint32_t clen = rd_be32(crb + CRB_DATA_OFF + 2);
                    unsigned char *rsp = NULL; uint32_t rlen = 0, rbuf = 0;
                    TPM_RESULT rc = (clen >= 10 && clen <= CRB_DATA_LEN)
                        ? TPMLIB_Process(&rsp, &rlen, &rbuf, crb + CRB_DATA_OFF, clen) : TPM_FAIL;
                    memset(crb + CRB_DATA_OFF, 0, CRB_DATA_LEN);
                    if (rc == TPM_SUCCESS && rsp && rlen >= 10 && rlen <= CRB_DATA_LEN && rd_be32(rsp + 2) == rlen) {
                        memcpy(crb + CRB_DATA_OFF, rsp, rlen); wr_le32(crb + CRB_CTRL_STS, 0u);
                    } else { wr_le32(crb + CRB_CTRL_STS, 1u); }
                    TPM_Free(rsp); wr_le32(crb + CRB_CTRL_START, 0u);
                }
            } else { memcpy(run->mmio.data, crb + off, len); }
        } else { break; }
    }
    setitimer(ITIMER_REAL, &ztv, NULL);
    *out_us = (double)(mono_ns() - t0) / 1000.0;
    int crb_zero = 1;
    for (size_t i = CRB_DATA_OFF; i < CRB_SIZE; i++) if (crb[i] != 0u) { crb_zero = 0; break; }
    out_meta[0] = (uint32_t)(halted && !g_timed_out); out_meta[1] = (uint32_t)crb_zero; out_meta[2] = ser_len;
    munmap(run, (size_t)run_sz); close(vcpu_fd); munmap(ram, GUEST_RAM_SIZE); close(vm_fd);
    return 0;
}
