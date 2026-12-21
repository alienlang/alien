/* examples/alien_os/boot_stage1/stage1_kvm_vmm.c
 * Razor-thin non-variadic ioctl/open/SIGALRM + libtpms entry shim with compile-time ABI locks.
 * CLI, ELF64, BootMedia/AOSC, KVM VM/vCPU/MMIO/IO loop, libtpms NV callbacks, TPM 2.0 wire codecs,
 * K11 soak, and --bench live in Pure Alien (stage1_kvm_vmm_{cli,elf,tpm,main}.aln).
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/kvm.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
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

_Static_assert(
    KVM_CREATE_VM == 44545ul && KVM_GET_VCPU_MMAP_SIZE == 44548ul && KVM_CREATE_VCPU == 44609ul &&
    KVM_SET_USER_MEMORY_REGION == 1075883590ul && KVM_RUN == 44672ul &&
    KVM_SET_REGS == 1083223682ul && KVM_GET_SREGS == 2167975555ul && KVM_SET_SREGS == 1094233732ul &&
    KVM_EXIT_IO == 2 && KVM_EXIT_HLT == 5 && KVM_EXIT_MMIO == 6 && KVM_EXIT_IO_OUT == 1 &&
    sizeof(struct kvm_userspace_memory_region) == 32u &&
    sizeof(struct kvm_segment) == 24u && sizeof(struct kvm_sregs) == 312u &&
    offsetof(struct kvm_sregs, cs) == 0u && offsetof(struct kvm_sregs, ds) == 24u &&
    offsetof(struct kvm_sregs, ss) == 120u && offsetof(struct kvm_sregs, cr0) == 224u &&
    offsetof(struct kvm_sregs, cr3) == 240u && offsetof(struct kvm_sregs, cr4) == 248u &&
    offsetof(struct kvm_sregs, efer) == 264u && sizeof(struct kvm_regs) == 144u &&
    offsetof(struct kvm_regs, rip) == 128u && offsetof(struct kvm_regs, rflags) == 136u &&
    offsetof(struct kvm_run, exit_reason) == 8u && offsetof(struct kvm_run, io.direction) == 32u &&
    offsetof(struct kvm_run, io.size) == 33u && offsetof(struct kvm_run, io.port) == 34u &&
    offsetof(struct kvm_run, io.count) == 36u && offsetof(struct kvm_run, io.data_offset) == 40u &&
    offsetof(struct kvm_run, mmio.phys_addr) == 32u && offsetof(struct kvm_run, mmio.data) == 40u &&
    offsetof(struct kvm_run, mmio.len) == 48u && offsetof(struct kvm_run, mmio.is_write) == 52u &&
    sizeof(struct itimerval) == 32u && ITIMER_REAL == 0 && CLOCK_MONOTONIC == 1 &&
    sizeof(struct timespec) == 16u && (PROT_READ | PROT_WRITE) == 3 &&
    (MAP_PRIVATE | MAP_ANONYMOUS) == 34 && MAP_SHARED == 1 &&
    (O_RDWR | O_CLOEXEC) == 524290 && (O_RDONLY | O_CLOEXEC) == 524288 &&
    (O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC) == 524865 &&
    (O_RDONLY | O_DIRECTORY | O_CLOEXEC) == 589824 && SEEK_SET == 0 && SEEK_END == 2 &&
    ENOENT == 2 && EINTR == 4 && sizeof(TPM_BOOL) == 1u && sizeof(TPM_RESULT) == 4u &&
    TPM_SUCCESS == 0u && TPM_FAIL == 9u && TPM_RETRY == 2048u,
    "Linux KVM UAPI, POSIX, and libtpms ABI constants must match stage1_kvm_vmm_{main,tpm}.aln");

extern uint32_t s1_aln_nvram_load(unsigned char **data, uint32_t *length, uint32_t tpm_num, const char *name);
extern uint32_t s1_aln_nvram_store(const unsigned char *data, uint32_t length, uint32_t tpm_num, const char *name);
extern uint32_t s1_aln_nvram_delete(uint32_t tpm_num, const char *name, uint32_t must_exist);

static uint64_t g_nv_state[5];
static volatile sig_atomic_t g_timed_out = 0;

static void on_sigalrm(int sig) { (void)sig; g_timed_out = 1; }

uint64_t *s1_nv_state(void) { return g_nv_state; }
int s1_ioctl_u64(int fd, uint64_t req, uint64_t arg) { return ioctl(fd, (unsigned long)req, arg); }
int s1_open_nv(const char *path, int flags, uint32_t mode) { return open(path, flags, (mode_t)mode); }
int s1_timed_out(void) { return (int)g_timed_out; }

void s1_install_sigalrm(void) {
    g_timed_out = 0;
    struct sigaction sa = {.sa_handler = on_sigalrm};
    sigaction(SIGALRM, &sa, NULL);
}

static TPM_RESULT cb_nvram_init(void) { return TPM_SUCCESS; }
static TPM_RESULT cb_nvram_deletename(uint32_t n, const char *name, TPM_BOOL must_exist) {
    return (TPM_RESULT)s1_aln_nvram_delete(n, name, (uint32_t)must_exist);
}

int s1_tpm_init(void) {
    struct libtpms_callbacks cbs = {
        .sizeOfStruct = (int)sizeof(cbs), .tpm_nvram_init = cb_nvram_init,
        .tpm_nvram_loaddata = s1_aln_nvram_load, .tpm_nvram_storedata = s1_aln_nvram_store,
        .tpm_nvram_deletename = cb_nvram_deletename
    };
    if (TPMLIB_RegisterCallbacks(&cbs) != TPM_SUCCESS ||
        TPMLIB_ChooseTPMVersion(TPMLIB_TPM_VERSION_2) != TPM_SUCCESS) return -1;
    if (TPMLIB_MainInit() != TPM_SUCCESS) { TPMLIB_Terminate(); return -1; }
    return 0;
}

void s1_tpm_terminate(void) { TPMLIB_Terminate(); }

int s1_tpm_process(const uint8_t *cmd, uint32_t clen, uint8_t *rsp_out, uint32_t rsp_cap) {
    if (!cmd || clen == 0 || !rsp_out || rsp_cap == 0) return -1;
    unsigned char *rsp = NULL; uint32_t rlen = 0, rbuf = 0;
    TPM_RESULT rc = TPMLIB_Process(&rsp, &rlen, &rbuf, (unsigned char *)cmd, clen);
    int ret = (rc == TPM_SUCCESS && rsp && rlen <= rsp_cap) ? (int)rlen : -1;
    if (ret >= 0) memcpy(rsp_out, rsp, rlen);
    TPM_Free(rsp);
    return ret;
}
