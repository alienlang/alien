/* bench/alien_os/uk_web/uk_vmm.c -- Thin /dev/kvm + vhost-net VMM for AlienOS web unikernels.
 *
 * Host boundary shim only: pure VMM logic (CLI parser, vhost kick planner, CPUID/SIMD masks, sregs, virtqueue and
 * feature checks, VirtIO-MMIO state machine with BCFG, page tables, ELF64 validation, boot-block and PAL_META writers,
 * prefault planners, TSC check, eBPF steering, rtnetlink) lives in freestanding Typed Alien-S (uk_vmm_leaves.aln,
 * verified --strict-unpriv --target x86-64-none).
 */
#define _GNU_SOURCE
#include <cpuid.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/bpf.h>
#include <linux/if.h>
#include <linux/if_link.h>
#include <linux/if_tun.h>
#include <linux/kvm.h>
#include <linux/rtnetlink.h>
#include <linux/vhost.h>
#include <poll.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/eventfd.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/random.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

/* Guest physical layouts (Wave 2 flat + Wave 3 ELF64 W^X). */
enum { MAX_CPUS = 8, CLI_BYTES = 608, EV_PORT = 0xea, DBG_PORT = 0xe9, EV_READY = 1 };
/* Byte offsets in a queue's K-QLEN region (uk_guest_layout.aln K-*): boot block words, statistics, used rings. */
enum {
  BP_TSCKHZ = 24, BP_STATS = 256, BP_NSTATS = 32, BP_TXBLK = 560, BP_CAL_K = 576, BP_CAL_U = 584, BP_KICKMODE = 712,
  BP_TXDEFER = 720, BP_RXDEFER = 728, BP_TBOOT = 1344, BP_STATS2 = 1408, BP_NSTATS2 = 8, BP_ZCWAIT = 1544,
  BP_BC_STATUS = 3608, Q_RXU = 12288, Q_TXU = 24576, PM_SHARD_META = 4096, PM_CRED_META = 6144
};
static const uint64_t PT_GPA = 0x1000ULL, PAL_META_GPA = 0x10000ULL, STACK_TOP_FLAT = 0x90000ULL;
static const uint64_t STACK_SZ_FLAT = 0x10000ULL, STACK_BASE_ELF = 0x200000ULL, STACK_STRIDE_ELF = 1ULL << 18;
static const uint64_t CODE_GPA_FLAT = 0x100000ULL, CODE_MAX_FLAT = 0x100000ULL, ELF_MAX_BYTES = 6ULL << 20;
static const uint64_t ELF_TEXT_BASE = 0x400000ULL, SHARED_GPA_FLAT = 0x200000ULL, SHARED_GPA_ELF = 0xA00000ULL;
static const uint64_t SHARED_LEN = 0x200000ULL, Q_GPA_FLAT = 0x400000ULL, Q_GPA_ELF = 0xC00000ULL, Q_LEN = 0x800000ULL;
static const uint64_t HEAP_SHARD_SZ = 0x4000000ULL, MMIO_GPA = 0xd0000000ULL, MMIO_STRIDE = 0x1000ULL;
static const uint64_t F_CSUM = 1, F_GUEST_CSUM = 2, F_MAC = 32, F_HOST_TSO4 = 2048, F_VERSION_1 = 1ULL << 32;

/* Typed Alien-S leaves linked from uk_vmm_leaves.o (prototypes generated via --emit-header). */
#include "uk_vmm_leaves.h"

typedef unsigned long long ull; /* printf %llu */

struct vq {
  uint32_t num, ready;
  uint64_t desc, drv, dev;
};

struct vdev_regs {
  uint32_t status, dfsel, gfsel, qsel, configured, pad;
  uint64_t gfeat;
  struct vq q[2];
};

struct rtnl_link_info {
  uint32_t ifidx, flags, is_tun, have_numq, numq, have_disq, disq;
  char canon[IFNAMSIZ];
  uint32_t pad;
};

_Static_assert(sizeof(struct vq) == 32 && sizeof(struct vdev_regs) == 96 && offsetof(struct vdev_regs, q) == 32,
               "vdev_regs ABI must match uk_vmm_leaves.aln");
_Static_assert(sizeof(struct rtnl_link_info) == 48 && offsetof(struct rtnl_link_info, canon) == 28,
               "rtnl_link_info ABI must match uk_vmm_leaves.aln");
_Static_assert(sizeof(struct kvm_cpuid_entry2) == 40 && offsetof(struct kvm_cpuid_entry2, eax) == 12 &&
               offsetof(struct kvm_cpuid_entry2, edx) == 24 && RTM_GETLINK == 18 && RTM_NEWLINK == 16 &&
               IFLA_ALT_IFNAME == 53 && IFF_UP == 1 && sizeof(struct kvm_sregs) == 312 &&
               sizeof(struct kvm_segment) == 24 && offsetof(struct kvm_sregs, efer) == 264,
               "Linux UAPI ABI must match uk_vmm_leaves.aln");

struct vdev {
  struct vdev_regs r;
  int vhost, tap, kick[2], call[2], prepared;
  pthread_t prep;
  pthread_mutex_t lock;
};

struct vcpu {
  int fd, idx, tsc_khz;
  struct kvm_run *run;
  pthread_t th;
  uint64_t exits_mmio, exits_hlt, exits_io, exits_other, wakes, tsc_sample, wall_boot_ns;
  uint64_t lazy[3], pf_lazy[2]; /* idle backfill [cur, end) + chunk (vmm_lazy_bounds); this vCPU's req/done bytes */
  int64_t mono_mid_ns;
  double ready_us, created_us;
};

static struct {
  /* CLI configuration block (CLI_BYTES, i64 slots in this order): written only by vmm_cli_opt / vmm_cli_finish. */
  int64_t seen, entry_off, have_entry, ncpu, nqueues, ip_le, mode, port, busyloop_us, calibrate, idle_ms, mac_last;
  int64_t offload, spin_us, steer_rr, app_mode, simd_mode, prefault, npin, nvpin, pin[MAX_CPUS], vpin[MAX_CPUS];
  int64_t dev_lo[MAX_CPUS], dev_hi[MAX_CPUS], dev_owner[MAX_CPUS], kick[MAX_CPUS], busyloop[MAX_CPUS];
  int kvm, vm, is_elf;
  int tap_off, devices_live, tap_ifidx, rtnl_sock, claim_fd, can_prefault; /* can_prefault: __atomic_* only */
  char tap_canon[IFNAMSIZ];
  atomic_int link_held, stop;
  atomic_uint rtnl_seq;
  pthread_mutex_t tap_lock, rtnl_lock;
  pthread_barrier_t bar_pf, bar_setup, bar_run;
  uint8_t *mem, elf_perms[3072], elf_meta[640];
  uint64_t mem_size, q_gpa, shared_gpa, code_len;
  uint64_t elf_entry, elf_pal_ctx_gpa, elf_fatal_ret, elf_nload, want_xcr0, cpu_feat;
  uint64_t pf_boot[2], pf_cfg[7]; /* boot prefault req/done bytes (fixed before vCPUs run); prefault planner cfg */
  long run_size;
  const char *kernel, *tap;
  struct kvm_cpuid2 *cpuid_base;
  size_t cpuid_bytes;
  struct vdev dev[MAX_CPUS];
  struct vcpu cpu[MAX_CPUS];
  struct timespec t0;
  double t_kvm_us, prefault_us, t_vhost_us[MAX_CPUS];
} g;
_Static_assert(offsetof(__typeof__(g), busyloop) + sizeof(g.busyloop) == CLI_BYTES, "CLI block: see uk_vmm_leaves.aln");

static atomic_int dying;

__attribute__((noreturn)) static void exit_once(int code) {
  if (atomic_exchange(&dying, 1)) for (;;) pause();
  exit(code);
}

__attribute__((noreturn)) static void die(const char *what) {
  fprintf(stderr, "uk_vmm: %s: %s\n", what, strerror(errno));
  exit_once(1);
}

__attribute__((noreturn)) static void fail(const char *msg) {
  fprintf(stderr, "uk_vmm: %s\n", msg);
  exit_once(1);
}

static int64_t clk_ns(clockid_t clk) {
  struct timespec t;
  if (clock_gettime(clk, &t) < 0) die("clock_gettime");
  return (int64_t)t.tv_sec * 1000000000LL + (int64_t)t.tv_nsec;
}

static double now_us(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)(t.tv_sec - g.t0.tv_sec) * 1e6 + (double)(t.tv_nsec - g.t0.tv_nsec) / 1e3;
}

__attribute__((noreturn)) static void usage(void) {
  fprintf(stderr,
          "Usage: uk_vmm --kernel BIN|ELF [--entry-off N] --cpus V [--queues M] --tap NAME --ip A.B.C.D "
          "--mode poll|halt [--port N] [--busyloop-us N] [--pin C0,...] [--vhost-pin C0,...] [--mac-last N] "
          "[--calibrate 0|1] [--idle-ms N] [--offload 0|1] [--spin-us N] [--steer rr|hash] "
          "[--app-mode http|kv] [--simd sse2|avx2|max] [--prefault 0|1]\n");
  exit(2);
}

/* vmm_cli_opt applies each `--key value` pair; vmm_cli_finish validates, partitions and plans. */
static void parse_args(int argc, char **argv) {
  g.tap_off = g.rtnl_sock = g.claim_fd = -1;
  pthread_mutex_init(&g.tap_lock, NULL);
  pthread_mutex_init(&g.rtnl_lock, NULL);
  for (int i = 1; i < argc; i += 2) {
    const char *k = argv[i], *v = argv[i + 1];
    int64_t r = v ? vmm_cli_opt((const uint8_t *)k, (int64_t)strlen(k), (const uint8_t *)v, (int64_t)strlen(v),
                                (uint8_t *)&g, CLI_BYTES) : -1;
    if (r < 0) usage();
    if (r == 1) g.kernel = v;
    if (r == 2) g.tap = v;
  }
  if (vmm_cli_finish((uint8_t *)&g, CLI_BYTES) != 0) usage();
}

static void pread_exact(int fd, uint8_t *dst, size_t len, off_t off) {
  for (size_t done = 0; done < len;) {
    ssize_t n = pread(fd, dst + done, len - done, off + (off_t)done);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) die("read kernel");
    done += (size_t)n;
  }
}

static void load_and_validate_kernel(void) {
  int fd = open(g.kernel, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
  if (fd < 0) die("open kernel");
  struct stat st;
  if (fstat(fd, &st) || !S_ISREG(st.st_mode) || st.st_size <= 0 || (uint64_t)st.st_size > ELF_MAX_BYTES)
    fail("kernel must be a regular file of 1..6291456 bytes");
  size_t sz = (size_t)st.st_size, hlen = sz < 4096 ? sz : 4096;
  uint8_t hdr[4096], extra = 0;
  pread_exact(fd, hdr, hlen, 0);
  g.is_elf = (hlen >= 4 && memcmp(hdr, "\x7f" "ELF", 4) == 0);
  g.q_gpa = g.is_elf ? Q_GPA_ELF : Q_GPA_FLAT;
  g.shared_gpa = g.is_elf ? SHARED_GPA_ELF : SHARED_GPA_FLAT;
  g.mem_size = g.q_gpa + (uint64_t)g.nqueues * Q_LEN + (g.is_elf ? (uint64_t)g.ncpu * HEAP_SHARD_SZ : 0);
  g.mem_size = (g.mem_size + 0x1fffffULL) & ~0x1fffffULL;
  if (!g.is_elf && (!g.have_entry || sz > CODE_MAX_FLAT || (uint64_t)g.entry_off >= sz))
    fail("flat kernel requires valid --entry-off and <= 1 MiB");
  (void)prctl(PR_SET_THP_DISABLE, 0, 0, 0, 0);
  int mflags = MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE;
  uint8_t *raw = mmap(NULL, g.mem_size + 0x200000, PROT_READ | PROT_WRITE, mflags, -1, 0);
  if (raw == MAP_FAILED) die("mmap guest RAM");
  g.mem = (uint8_t *)(((uintptr_t)raw + 0x1fffff) & ~(uintptr_t)0x1fffff);
  madvise(g.mem, g.mem_size, MADV_NOHUGEPAGE);
  if (!g.is_elf) (void)madvise(g.mem + SHARED_GPA_FLAT, 0x200000, MADV_HUGEPAGE);
  if (g.is_elf) {
    int64_t rc = vmm_validate_elf64_hdr(hdr, (int64_t)hlen, (int64_t)sz, g.elf_perms, sizeof(g.elf_perms),
                                        g.elf_meta, sizeof(g.elf_meta));
    const uint64_t *m = (const uint64_t *)g.elf_meta, *ph = m + 8; /* PT_LOAD i: offset, gpa, filesz at ph[4 * i] */
    if (rc == 0 && m[6] >= m[5] && m[5] <= sz) {
      for (uint64_t i = 0; i < m[3]; i++)
        if (ph[i * 4 + 2] > 0) pread_exact(fd, g.mem + ph[i * 4 + 1], (size_t)ph[i * 4 + 2], (off_t)ph[i * 4]);
      size_t tlen = sz - (size_t)m[5];
      uint8_t tstack[16384], *tbuf = tlen <= sizeof(tstack) ? tstack : malloc(tlen ? tlen : 1);
      if (!tbuf) fail("oom");
      if (tlen > 0) pread_exact(fd, tbuf, tlen, (off_t)m[5]);
      rc = vmm_validate_elf64_tail(tbuf, (int64_t)tlen, (int64_t)m[5], (int64_t)sz, g.elf_meta, sizeof(g.elf_meta));
      if (tbuf != tstack) free(tbuf);
    } else if (rc == 0) rc = 1;
    if (rc == 1) {
      uint8_t *kbuf = malloc(sz);
      if (!kbuf) fail("oom");
      memcpy(kbuf, hdr, hlen);
      if (sz > hlen) pread_exact(fd, kbuf + hlen, sz - hlen, (off_t)hlen);
      rc = vmm_validate_elf64(kbuf, (int64_t)sz, g.elf_perms, sizeof(g.elf_perms), g.elf_meta, sizeof(g.elf_meta));
      if (rc == 0)
        for (uint64_t i = 0; i < m[3]; i++)
          if (ph[i * 4 + 2] > 0) memcpy(g.mem + ph[i * 4 + 1], kbuf + ph[i * 4], (size_t)ph[i * 4 + 2]);
      free(kbuf);
    }
    if (rc != 0) {
      close(fd);
      fprintf(stderr, "uk_vmm: malformed ELF64 kernel (code %lld)\n", (long long)rc);
      exit_once(1);
    }
    g.elf_entry = m[0];
    g.elf_pal_ctx_gpa = m[1];
    g.elf_fatal_ret = m[2];
    g.elf_nload = m[3];
    g.code_len = m[4];
  } else {
    g.code_len = (uint64_t)sz;
    memcpy(g.mem + CODE_GPA_FLAT, hdr, hlen);
    if (sz > hlen) pread_exact(fd, g.mem + CODE_GPA_FLAT + hlen, sz - hlen, (off_t)hlen);
  }
  ssize_t tail;
  do { tail = pread(fd, &extra, 1, (off_t)sz); } while (tail < 0 && errno == EINTR);
  close(fd);
  if (tail != 0) fail("kernel file grew concurrently during read");
  uint64_t pf[7] = {g.is_elf, g.ncpu, g.nqueues, g.q_gpa, g.code_len, g.elf_nload, g.app_mode | (g.mode == 1) << 8};
  memcpy(g.pf_cfg, pf, sizeof(pf));
}

static void build_guest_pt(void) {
  int64_t code_end = (int64_t)((CODE_GPA_FLAT + g.code_len + 0xfffULL) & ~0xfffULL);
  if (g.is_elf) {
    if (vmm_build_pt_elf(g.mem + PT_GPA, 0xA000, g.elf_perms, sizeof(g.elf_perms), (int64_t)g.mem_size) != 0)
      fail("ELF64 W^X page-table build/self-verify failed");
  } else if (vmm_build_pt_flat(g.mem + PT_GPA, 0x5000, (int64_t)g.mem_size, code_end) != 0)
    fail("flat page-table build failed");
}

static void init_cpuid_template(void) {
  struct kvm_cpuid2 *c = NULL;
  size_t bytes = 0;
  for (unsigned n = 128; n <= 4096; n *= 2) {
    bytes = sizeof(*c) + (size_t)n * sizeof(struct kvm_cpuid_entry2);
    if (!(c = calloc(1, bytes))) fail("oom");
    c->nent = n;
    if (ioctl(g.kvm, KVM_GET_SUPPORTED_CPUID, c) == 0) break;
    int err = errno;
    free(c);
    c = NULL;
    if (err != E2BIG) { errno = err; die("KVM_GET_SUPPORTED_CPUID"); }
  }
  if (!c) fail("KVM_GET_SUPPORTED_CPUID exceeded 4096 entries");
  int cap_xcrs = ioctl(g.kvm, KVM_CHECK_EXTENSION, KVM_CAP_XCRS) > 0 ? 1 : 0;
  int64_t eb = (int64_t)c->nent * (int64_t)sizeof(struct kvm_cpuid_entry2);
  int64_t res = vmm_cpuid_scan((const uint8_t *)c->entries, eb, c->nent, (g.simd_mode & 3) | (cap_xcrs << 2));
  if (res < 0) fail("KVM guest CPUID lacks required FXSR/SSE/SSE2");
  g.want_xcr0 = (uint64_t)(res & 0xffff);
  g.cpu_feat = (uint64_t)res >> 16; /* bit 0 RDRAND, 1 RDSEED, 2 invariant TSC */
  vmm_cpuid_strip((uint8_t *)c->entries, eb, c->nent, (int64_t)g.want_xcr0);
  g.cpuid_base = c;
  g.cpuid_bytes = bytes;
}

static void setup_vcpu_sregs_and_simd(struct vcpu *v) {
  if (ioctl(v->fd, KVM_SET_CPUID2, g.cpuid_base) < 0) die("KVM_SET_CPUID2");
  struct kvm_sregs sr;
  if (ioctl(v->fd, KVM_GET_SREGS, &sr) < 0) die("KVM_GET_SREGS");
  vmm_fill_sregs((uint8_t *)&sr, sizeof(sr), (int64_t)PT_GPA, g.want_xcr0 >= 3);
  if (ioctl(v->fd, KVM_SET_SREGS, &sr) < 0) die("KVM_SET_SREGS");
  if (g.want_xcr0 >= 0x3ULL) {
    struct kvm_xcrs xcrs = {.nr_xcrs = 1, .xcrs = {{.xcr = 0, .value = g.want_xcr0}}}, rb = {0};
    if (ioctl(v->fd, KVM_SET_XCRS, &xcrs) != 0 || ioctl(v->fd, KVM_GET_XCRS, &rb) != 0 ||
        rb.nr_xcrs < 1 || rb.xcrs[0].xcr != 0 || rb.xcrs[0].value != g.want_xcr0) {
      struct kvm_cpuid2 *fb = malloc(g.cpuid_bytes);
      if (!fb) fail("oom");
      memcpy(fb, g.cpuid_base, g.cpuid_bytes);
      vmm_cpuid_strip((uint8_t *)fb->entries, (int64_t)(fb->nent * sizeof(struct kvm_cpuid_entry2)), fb->nent, 0);
      if (ioctl(v->fd, KVM_SET_CPUID2, fb) < 0) die("KVM_SET_CPUID2 fallback");
      free(fb);
      vmm_fill_sregs((uint8_t *)&sr, sizeof(sr), (int64_t)PT_GPA, 0);
      if (ioctl(v->fd, KVM_SET_SREGS, &sr) < 0) die("KVM_SET_SREGS fallback");
    }
  }
  struct kvm_fpu fpu = {.fcw = 0x037f, .mxcsr = 0x1f80};
  if (ioctl(v->fd, KVM_SET_FPU, &fpu) < 0) die("KVM_SET_FPU");
}

static void setup_vcpu_regs(struct vcpu *v) {
  int lo = g.dev_lo[v->idx], kv = g.dev_hi[v->idx] - lo;
  struct kvm_regs r = {.rflags = 2, .rdi = g.q_gpa + (uint64_t)lo * Q_LEN, .rsi = (uint64_t)kv * Q_LEN,
                       .rdx = g.shared_gpa, .rcx = SHARED_LEN,
                       .r8 = MMIO_GPA + (uint64_t)lo * MMIO_STRIDE, .r9 = (uint64_t)kv * MMIO_STRIDE};
  uint64_t top = STACK_BASE_ELF + (uint64_t)(v->idx + 1) * STACK_STRIDE_ELF; /* ELF: fatal-return slot below */
  r.rip = g.is_elf ? g.elf_entry : CODE_GPA_FLAT + g.entry_off;
  r.rsp = g.is_elf ? top - 8 : STACK_TOP_FLAT - (uint64_t)v->idx * STACK_SZ_FLAT - 8;
  if (g.is_elf) *(uint64_t *)(g.mem + top - 8) = g.elf_fatal_ret;
  if (ioctl(v->fd, KVM_SET_REGS, &r) < 0) die("KVM_SET_REGS");
}

static void fill_random(void *buf, size_t n) {
  for (size_t off = 0; off < n;) {
    ssize_t r = getrandom((uint8_t *)buf + off, n - off, 0);
    if (r < 0 && errno == EINTR) continue;
    if (r <= 0) die("getrandom");
    off += (size_t)r;
  }
}

static uint64_t dev_features(void) {
  return F_VERSION_1 | F_MAC | (g.offload ? (F_CSUM | F_GUEST_CSUM | F_HOST_TSO4) : 0);
}

/* Host address of byte `off` in queue k's region (uk_guest_layout.aln offsets, see the BP_* / Q_* enum). */
static uint64_t *qw(int64_t k, int off) { return (uint64_t *)(g.mem + g.q_gpa + (uint64_t)k * Q_LEN + (uint64_t)off); }

static void write_boot_params(int k, int tsc_khz) {
  int64_t v = g.dev_owner[k];
  uint64_t seed = 0, qgpa = g.q_gpa + (uint64_t)k * Q_LEN, spin = (uint64_t)g.spin_us * (uint64_t)tsc_khz / 1000;
  fill_random(&seed, sizeof(seed));
  uint64_t cfg[15] = {v, g.mode, tsc_khz, g.ip_le, seed, qgpa, g.ncpu, g.port, g.calibrate, g.idle_ms, g.app_mode,
                      g.dev_hi[v] - g.dev_lo[v], g.nqueues, g.mode == 1 ? spin : 0, dev_features()};
  if (vmm_write_boot_params(g.mem + qgpa, Q_LEN, (const uint8_t *)cfg, sizeof(cfg)) != 0) fail("vmm_write_boot_params");
  *qw(k, BP_KICKMODE) = (uint64_t)g.kick[k]; /* vmm_plan_vhost; no kick deferred yet */
  *qw(k, BP_TXDEFER) = *qw(k, BP_RXDEFER) = 0;
}

static void sample_vcpu_tsc(struct vcpu *v) {
  struct { struct kvm_msrs hdr; struct kvm_msr_entry e; } msr;
  int got_mono = 0;
  for (int tries = 0; tries < 8; tries++) {
    int64_t r0 = v->idx == 0 ? clk_ns(CLOCK_REALTIME) : 0, m0 = clk_ns(CLOCK_MONOTONIC);
    memset(&msr, 0, sizeof(msr));
    msr.hdr.nmsrs = 1;
    msr.e.index = 0x10;
    if (ioctl(v->fd, KVM_GET_MSRS, &msr.hdr) != 1) die("KVM_GET_MSRS(IA32_TSC)");
    int64_t m1 = clk_ns(CLOCK_MONOTONIC), r1 = v->idx == 0 ? clk_ns(CLOCK_REALTIME) : 0;
    if (m1 >= m0 && m1 - m0 < 200000) {
      v->tsc_sample = msr.e.data;
      v->mono_mid_ns = m0 + (m1 - m0) / 2;
      got_mono = 1;
      if (v->idx != 0) break;
      if (r1 >= r0 && r1 - r0 < 200000) { v->wall_boot_ns = (uint64_t)(r0 + (r1 - r0) / 2); break; }
      if (tries >= 3) break;
    }
  }
  if (!got_mono) fail("TSC monotonic bracket exceeded 200 us");
}

static void finalize_elf_pal_meta(void) {
  unsigned a = 0, b = 0, c = 0, d = 0, hv = 0, host_inv = 0;
  if (__get_cpuid(1u, &a, &b, &c, &d)) hv = (c >> 31) & 1u;
  if (__get_cpuid(0x80000007u, &a, &b, &c, &d)) host_inv = (d >> 8) & 1u;
  if (ioctl(g.kvm, KVM_CHECK_EXTENSION, KVM_CAP_GET_TSC_KHZ) <= 0) fail("KVM lacks KVM_CAP_GET_TSC_KHZ");
  /* Bare metal requires CPUID(0x80000007).EDX bit 8 (INVTSC); nested KVM (HV=1) relies on KVM_GET_TSC_KHZ > 0. */
  if (!(g.cpu_feat & 4) && !host_inv && !hv) fail("host CPU lacks invariant TSC (CPUID 0x80000007.EDX bit 8)");
  int64_t ts[3 * MAX_CPUS], khz0 = g.cpu[0].tsc_khz;
  for (int v = 0; v < g.ncpu; v++) {
    ts[3 * v] = g.cpu[v].tsc_khz;
    ts[3 * v + 1] = (int64_t)g.cpu[v].tsc_sample;
    ts[3 * v + 2] = g.cpu[v].mono_mid_ns;
  }
  int64_t sk = vmm_tsc_check((const uint8_t *)ts, 24 * g.ncpu);
  if (sk != 0) fail(sk == -1 ? "KVM_GET_TSC_KHZ mismatch across vCPUs" : "cross-vCPU TSC skew >= 100 us");
  uint64_t cfg[7] = {(uint64_t)g.ncpu, (uint64_t)khz0, (1000000ULL << 20) / (uint64_t)khz0, g.cpu[0].tsc_sample,
                     g.cpu[0].wall_boot_ns, Q_GPA_ELF + (uint64_t)g.nqueues * Q_LEN, g.cpu_feat & 3};
  uint8_t seeds[256];
  fill_random(seeds, sizeof(seeds));
  int64_t rc = vmm_fill_pal_meta(g.mem + PAL_META_GPA, 0x10000, (const uint8_t *)cfg, sizeof(cfg), seeds, 256);
  explicit_bzero(seeds, sizeof(seeds));
  if (rc != 0) fail("vmm_fill_pal_meta failed");
  *(uint64_t *)(g.mem + g.elf_pal_ctx_gpa) = PAL_META_GPA;
}

/* Index-addressed rtnetlink TAP resolution, queue precondition & link control.
 * Once rtnl_lock is acquired, nonblocking send and poll/recvmsg retries share one CLOCK_MONOTONIC deadline (2000 ms).
 * Exit-time link restoration uses trylock and is intentionally best-effort. */
static int rtnl_poll_until(int fd, short ev, int64_t deadline) {
  for (;;) {
    int64_t rem = deadline - clk_ns(CLOCK_MONOTONIC);
    if (rem <= 0) return -ETIMEDOUT;
    struct pollfd pfd = {.fd = fd, .events = ev};
    int pr = poll(&pfd, 1, (int)((rem + 999999LL) / 1000000LL));
    if (pr != -1 || errno != EINTR) return pr > 0 ? 0 : (pr == 0 ? -ETIMEDOUT : -errno);
  }
}

static int rtnl_transact(const uint8_t *req, size_t rlen, uint32_t seq, int is_link, struct rtnl_link_info *out,
                         int trylock) {
  if (g.rtnl_sock < 0) return -EBADF;
  if (trylock ? (pthread_mutex_trylock(&g.rtnl_lock) != 0) : (pthread_mutex_lock(&g.rtnl_lock) != 0)) return -EBUSY;
  static uint8_t buf[16384];
  int ret = -EIO;
  int64_t deadline = clk_ns(CLOCK_MONOTONIC) + 2000000000LL;
  for (;;) {
    ssize_t s = send(g.rtnl_sock, req, rlen, MSG_DONTWAIT);
    if (s == (ssize_t)rlen) break;
    if (s >= 0 || (errno != EINTR && errno != EAGAIN && errno != EWOULDBLOCK)) {
      ret = s < 0 ? -errno : -EIO;
      goto out;
    }
    if ((ret = rtnl_poll_until(g.rtnl_sock, POLLOUT, deadline)) < 0) goto out;
  }
  while ((ret = rtnl_poll_until(g.rtnl_sock, POLLIN, deadline)) == 0) {
    struct sockaddr_nl sa;
    struct iovec iov = {.iov_base = buf, .iov_len = sizeof(buf)};
    struct msghdr msg = {.msg_name = &sa, .msg_namelen = sizeof(sa), .msg_iov = &iov, .msg_iovlen = 1};
    ssize_t r = recvmsg(g.rtnl_sock, &msg, MSG_DONTWAIT);
    if (r < 0 && (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK)) continue;
    if (r < 0) { ret = -errno; break; }
    if (msg.msg_namelen < sizeof(sa) || sa.nl_family != AF_NETLINK || sa.nl_pid != 0) continue;
    if (msg.msg_flags & MSG_TRUNC) { ret = -EMSGSIZE; break; }
    int64_t rr = is_link ? vmm_rtnl_parse_link(buf, (int64_t)r, seq, (uint8_t *)out, sizeof(*out))
                         : vmm_rtnl_parse_ack(buf, (int64_t)r, seq);
    if (rr != 0) { ret = rr == 1 ? 0 : (int)rr; break; }
  }
out:
  pthread_mutex_unlock(&g.rtnl_lock);
  return ret;
}

static int rtnl_getlink_once(int by_idx, const char *name, int use_alt, struct rtnl_link_info *out) {
  uint8_t req[288];
  uint32_t seq = atomic_fetch_add(&g.rtnl_seq, 1) + 1;
  int64_t rlen = vmm_build_rtnl_getlink(req, sizeof(req), seq, by_idx > 0 ? by_idx : (use_alt ? -1 : 0),
                                        (const uint8_t *)(name ? name : ""), name ? (int64_t)strlen(name) : 0);
  return rlen < 0 ? -EINVAL : rtnl_transact(req, (size_t)rlen, seq, 1, out, 0);
}

static int rtnl_resolve_tap(const char *name, struct rtnl_link_info *out) {
  if (strlen(name) < IFNAMSIZ) {
    int rc = rtnl_getlink_once(0, name, 0, out);
    if (rc != -ENODEV) return rc;
  }
  return rtnl_getlink_once(0, name, 1, out);
}

static int tap_link_try(int up, int trylock) {
  if (g.tap_ifidx <= 0) return -1;
  uint8_t req[32];
  uint32_t seq = atomic_fetch_add(&g.rtnl_seq, 1) + 1;
  if (vmm_build_rtnl_setlink(req, sizeof(req), seq, g.tap_ifidx, up) != 32) return -1;
  return rtnl_transact(req, sizeof(req), seq, 0, NULL, trylock) == 0 ? 0 : -1;
}

static void tap_link(int up) { if (tap_link_try(up, 0) < 0) fail("RTM_NEWLINK (TAP link)"); }
/* atexit: brings the TAP up if the last queue's bring-up (vhost_start) did not complete. */
static void restore_link(void) { if (atomic_load(&g.link_held)) (void)tap_link_try(1, 1); }

static void drain_queue(int fd) {
  int fl = fcntl(fd, F_GETFL);
  if (fl < 0 || fcntl(fd, F_SETFL, fl | O_NONBLOCK) < 0) die("fcntl (TAP queue)");
  static char buf[65536 + 64];
  while (read(fd, buf, sizeof(buf)) >= 0) {}
  if (errno != EAGAIN && errno != EWOULDBLOCK) die("read (draining TAP queue)");
  if (fcntl(fd, F_SETFL, fl) < 0) die("fcntl (TAP queue)");
}

static void close_partial_taps(int upto) {
  for (int i = 0; i < upto; i++)
    if (g.dev[i].tap >= 0) { close(g.dev[i].tap); g.dev[i].tap = -1; }
}

static void setup_tap_queues(void) {
  g.rtnl_sock = socket(AF_NETLINK, SOCK_RAW | SOCK_CLOEXEC, NETLINK_ROUTE);
  if (g.rtnl_sock < 0) die("socket NETLINK_ROUTE");
  struct rtnl_link_info li;
  int rc = rtnl_resolve_tap(g.tap, &li);
  if (rc < 0) { errno = -rc; die("RTM_GETLINK (--tap)"); }
  if (!li.is_tun) fail("--tap is not a tun/tap interface");
  g.tap_ifidx = (int)li.ifidx;
  g.claim_fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
  if (g.claim_fd < 0) die("socket (TAP claim)");
  struct sockaddr_un a;
  memset(&a, 0, sizeof(a));
  a.sun_family = AF_UNIX;
  int n = snprintf(a.sun_path + 1, sizeof(a.sun_path) - 1, "uk_vmm.if%d", g.tap_ifidx);
  if (n < 0 || (size_t)n >= sizeof(a.sun_path) - 1) fail("TAP claim name too long");
  socklen_t alen = (socklen_t)(offsetof(struct sockaddr_un, sun_path) + 1 + (size_t)n);
  if (bind(g.claim_fd, (struct sockaddr *)&a, alen) < 0) {
    if (errno == EADDRINUSE) fail("another uk_vmm is using this TAP");
    die("bind (TAP claim)");
  }
  if (rtnl_getlink_once(g.tap_ifidx, NULL, 0, &li) != 0 || !li.is_tun) fail("TAP disappeared after claim");
  if (!li.have_numq || !li.have_disq) fail("TAP lacks multi_queue queue-count attributes");
  if (li.numq != 0 || li.disq != 0) {
    fprintf(stderr, "uk_vmm: TAP already has attached queues (active=%u disabled=%u)\n", li.numq, li.disq);
    exit_once(1);
  }
  memcpy(g.tap_canon, li.canon, IFNAMSIZ);
  for (int k = 0; k < g.nqueues; k++) {
    int fd = open("/dev/net/tun", O_RDWR | O_CLOEXEC);
    if (fd < 0) { close_partial_taps(k); die("open /dev/net/tun"); }
    struct ifreq ifr = {.ifr_flags = IFF_TAP | IFF_NO_PI | IFF_VNET_HDR | IFF_MULTI_QUEUE};
    memcpy(ifr.ifr_name, g.tap_canon, IFNAMSIZ - 1);
    if (ioctl(fd, TUNSETIFF, &ifr) < 0) { close(fd); close_partial_taps(k); die("TUNSETIFF"); }
    /* Each queue must sit on the claimed ifindex (a delete-and-recreate under the same name gets a new one). */
    memset(&ifr, 0, sizeof(ifr));
    if (ioctl(fd, TUNGETIFF, &ifr) || ioctl(g.rtnl_sock, SIOCGIFINDEX, &ifr) || ifr.ifr_ifindex != g.tap_ifidx) {
      close(fd);
      close_partial_taps(k);
      fail("TAP ifindex changed during queue attach");
    }
    g.dev[k].tap = fd;
  }
  if (rtnl_getlink_once(g.tap_ifidx, NULL, 0, &li) != 0 || !li.is_tun || !li.have_numq || !li.have_disq ||
      li.numq != (uint32_t)g.nqueues || li.disq != 0) {
    close_partial_taps(g.nqueues);
    fail("TAP queue count mismatch after attach");
  }
  /* Link held down during multi-queue attach, or found down: the last vhost_start brings it up (see restore_link). */
  if (g.nqueues > 1 || !(li.flags & IFF_UP)) {
    if (atexit(restore_link)) { close_partial_taps(g.nqueues); fail("atexit"); }
    atomic_store(&g.link_held, 1);
    if (g.nqueues > 1 && (li.flags & IFF_UP)) tap_link(0);
    for (int k = 0; k < g.nqueues && g.nqueues > 1; k++) drain_queue(g.dev[k].tap);
  }
  for (int k = 0; k < g.nqueues; k++) {
    int hdr = 12;
    if (ioctl(g.dev[k].tap, TUNSETVNETHDRSZ, &hdr) < 0) die("TUNSETVNETHDRSZ");
    if (ioctl(g.dev[k].tap, TUNSETOFFLOAD, 0) < 0) die("TUNSETOFFLOAD");
  }
}

/* ---- eBPF TAP steering ---- */
static int bpf_map(uint32_t type, uint32_t key, uint32_t val, uint32_t max) {
  union bpf_attr a;
  memset(&a, 0, sizeof(a));
  a.map_type = type;
  a.key_size = key;
  a.value_size = val;
  a.max_entries = max;
  int fd = (int)syscall(SYS_bpf, BPF_MAP_CREATE, &a, sizeof(a));
  if (fd < 0) die("BPF_MAP_CREATE");
  return fd;
}

static void set_steering(int tapfd) {
  int slots = -1, ctr = -1;
  uint8_t prog[544];
  int64_t cnt;
  if (g.steer_rr) {
    slots = bpf_map(BPF_MAP_TYPE_ARRAY, 4, 8, 65536);
    ctr = bpf_map(BPF_MAP_TYPE_ARRAY, 4, 8, 1);
    cnt = vmm_build_bpf_rr(prog, sizeof(prog), g.nqueues, slots, ctr);
  } else {
    cnt = vmm_build_bpf_hash(prog, sizeof(prog), g.nqueues);
  }
  if (cnt <= 0) fail("vmm_build_bpf failed");
  union bpf_attr a;
  memset(&a, 0, sizeof(a));
  a.prog_type = BPF_PROG_TYPE_SOCKET_FILTER;
  a.insns = (uint64_t)(uintptr_t)prog;
  a.insn_cnt = (uint32_t)cnt;
  a.license = (uint64_t)(uintptr_t)"GPL";
  static char log[16384];
  a.log_buf = (uint64_t)(uintptr_t)log;
  a.log_size = sizeof(log);
  a.log_level = 1;
  int fd = (int)syscall(SYS_bpf, BPF_PROG_LOAD, &a, sizeof(a));
  if (fd < 0) { fprintf(stderr, "uk_vmm: BPF verifier log:\n%s\n", log); die("BPF_PROG_LOAD"); }
  if (ioctl(tapfd, TUNSETSTEERINGEBPF, &fd) < 0) die("TUNSETSTEERINGEBPF");
  close(fd);
  if (slots >= 0) close(slots);
  if (ctr >= 0) close(ctr);
}

/* ---- Prefault (zero-preserving host touch + checked KVM_PRE_FAULT_MEMORY retry loop) ----
 * ctr = requested / prefaulted bytes, bumped atomically: g.pf_boot (boot set, immutable once vCPUs run) or a
 * vCPU's lazy idle-backfill pf_lazy (read by print_stats); can_prefault is shared too (__atomic_* only). */
static void prefault_range(int vcpu_fd, uint64_t gpa_flags, uint64_t size, uint64_t *ctr) {
  if (!size) return;
  int skip_madv = (int)(gpa_flags & 1ULL);
  uint64_t gpa = gpa_flags & ~1ULL;
  if ((gpa & 4095) || (size & 4095) || gpa > g.mem_size || size > g.mem_size - gpa) fail("invalid prefault range");
  if (!skip_madv) {
    int backed = 0;
#ifdef MADV_POPULATE_WRITE
    int rc;
    do { rc = madvise(g.mem + gpa, size, MADV_POPULATE_WRITE); } while (rc < 0 && errno == EINTR);
    if (rc == 0) backed = 1;
#endif
    if (!backed)
      for (uint64_t off = 0; off < size; off += 4096)
        __atomic_fetch_or((uint8_t *)g.mem + gpa + off, 0, __ATOMIC_RELAXED);
  }
  __atomic_fetch_add(&ctr[0], size, __ATOMIC_RELAXED);
#if defined(KVM_CAP_PRE_FAULT_MEMORY) && defined(KVM_PRE_FAULT_MEMORY)
  if (!__atomic_load_n(&g.can_prefault, __ATOMIC_RELAXED)) return;
  struct kvm_pre_fault_memory pf = {.gpa = gpa, .size = size, .flags = 0};
  uint64_t max_steps = size / 4096, steps = 0;
  unsigned consec = 0, total = 0;
  while (pf.size > 0) {
    uint64_t bsz = pf.size, bgpa = pf.gpa;
    errno = 0;
    int r = ioctl(vcpu_fd, KVM_PRE_FAULT_MEMORY, &pf), err = errno;
    if (pf.flags != 0 || pf.size > bsz || pf.gpa < bgpa || pf.gpa - bgpa != bsz - pf.size ||
        (pf.gpa & 4095) || (pf.size & 4095))
      fail("KVM_PRE_FAULT_MEMORY: malformed progress");
    uint64_t adv = bsz - pf.size;
    __atomic_fetch_add(&ctr[1], adv, __ATOMIC_RELAXED);
    if (r == 0) {
      if (adv == 0 || ++steps > max_steps) fail("KVM_PRE_FAULT_MEMORY: invalid progress");
      consec = 0;
      continue;
    }
    if (err == ENOSYS || err == EOPNOTSUPP) {
      __atomic_store_n(&g.can_prefault, 0, __ATOMIC_RELAXED);
      return;
    }
    if (err == EINTR || err == EAGAIN) {
      if (adv > 0 && ++steps > max_steps) return;
      if (adv > 0) consec = 0;
      else if (++consec >= 64 || ++total >= 256) return;
      continue;
    }
    errno = err;
    die("KVM_PRE_FAULT_MEMORY");
  }
#else
  (void)vcpu_fd;
#endif
}

static void prefault_boot_working_set(int vcpu_fd) {
  if (!g.prefault) return;
  double t0 = now_us();
#if defined(KVM_CAP_PRE_FAULT_MEMORY) && defined(KVM_PRE_FAULT_MEMORY)
  int ext_fd = g.kvm;
#ifdef KVM_CAP_CHECK_EXTENSION_VM
  if (ioctl(g.kvm, KVM_CHECK_EXTENSION, KVM_CAP_CHECK_EXTENSION_VM) > 0) ext_fd = g.vm;
#endif
  if (ioctl(ext_fd, KVM_CHECK_EXTENSION, KVM_CAP_PRE_FAULT_MEMORY) > 0)
    __atomic_store_n(&g.can_prefault, 1, __ATOMIC_RELAXED);
#endif
  uint64_t ranges[256];
  int64_t nr = vmm_build_prefault_list(g.elf_meta, sizeof(g.elf_meta), (const uint8_t *)g.pf_cfg, sizeof(g.pf_cfg),
                                       (uint8_t *)ranges, sizeof(ranges));
  for (int64_t i = 0; i < nr; i++) prefault_range(vcpu_fd, ranges[i * 2], ranges[i * 2 + 1], g.pf_boot);
  double dt = now_us() - t0;
  g.prefault_us = dt > 0.0 ? dt : 0.0;
}

/* ---- VirtIO-MMIO v2 & vhost-net ---- */

static void vhost_prepare(int k) {
  struct vdev *d = &g.dev[k];
  uint64_t want = F_VERSION_1, f = 0, notify = MMIO_GPA + (uint64_t)k * MMIO_STRIDE + 0x50; /* QueueNotify */
  if ((d->vhost = open("/dev/vhost-net", O_RDWR | O_CLOEXEC)) < 0) die("open /dev/vhost-net");
  cpu_set_t orig, cs;
  int repin = 0;
  if (g.nvpin) {
    if ((errno = pthread_getaffinity_np(pthread_self(), sizeof(orig), &orig))) die("pthread_getaffinity_np vhost");
    if (CPU_COUNT(&orig) != 1 || !CPU_ISSET(g.vpin[k], &orig)) {
      CPU_ZERO(&cs);
      CPU_SET(g.vpin[k], &cs);
      if ((errno = pthread_setaffinity_np(pthread_self(), sizeof(cs), &cs))) die("pthread_setaffinity_np vhost");
      repin = 1;
    }
  }
  if (ioctl(d->vhost, VHOST_SET_OWNER) < 0) die("VHOST_SET_OWNER");
  if (repin && (errno = pthread_setaffinity_np(pthread_self(), sizeof(orig), &orig))) die("pthread_setaffinity_np");
  if (ioctl(d->vhost, VHOST_GET_FEATURES, &f) < 0) die("VHOST_GET_FEATURES");
  if (!(f & want)) fail("vhost-net lacks VIRTIO_F_VERSION_1");
  if (ioctl(d->vhost, VHOST_SET_FEATURES, &want) < 0) die("VHOST_SET_FEATURES");
  struct { struct vhost_memory h; struct vhost_memory_region r; } m = {
    .h = {.nregions = 1},
    .r = {g.q_gpa + (uint64_t)k * Q_LEN, Q_LEN, (uint64_t)(uintptr_t)(g.mem + g.q_gpa + (uint64_t)k * Q_LEN), 0},
  };
  if (ioctl(d->vhost, VHOST_SET_MEM_TABLE, &m.h) < 0) die("VHOST_SET_MEM_TABLE");
  if (k == 0) {
    if (g.nqueues > 1) set_steering(d->tap);
    else { int none = -1; if (ioctl(d->tap, TUNSETSTEERINGEBPF, &none) < 0) die("TUNSETSTEERINGEBPF detach"); }
  }
  for (unsigned i = 0; i < 2; i++) {
    d->kick[i] = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    d->call[i] = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    if (d->kick[i] < 0 || d->call[i] < 0) die("eventfd");
    struct kvm_ioeventfd io = {i, notify, 4, d->kick[i], KVM_IOEVENTFD_FLAG_DATAMATCH, {0}};
    if (ioctl(g.vm, KVM_IOEVENTFD, &io) < 0) die("KVM_IOEVENTFD");
    struct vhost_vring_file kick = {i, d->kick[i]}, call = {i, d->call[i]};
    if (ioctl(d->vhost, VHOST_SET_VRING_KICK, &kick) < 0) die("VHOST_SET_VRING_KICK");
    if (ioctl(d->vhost, VHOST_SET_VRING_CALL, &call) < 0) die("VHOST_SET_VRING_CALL");
    struct vhost_vring_state bl = {i, (unsigned)g.busyloop[k]}; /* vmm_plan_vhost: same plan as K-H-KICKMODE */
    if (bl.num && ioctl(d->vhost, VHOST_SET_VRING_BUSYLOOP_TIMEOUT, &bl) < 0) die("VHOST_SET_VRING_BUSYLOOP_TIMEOUT");
  }
  if (g.calibrate) {
    int cal = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    struct kvm_ioeventfd io = {127, notify, 4, cal, KVM_IOEVENTFD_FLAG_DATAMATCH, {0}};
    if (cal < 0 || ioctl(g.vm, KVM_IOEVENTFD, &io) < 0) die("KVM_IOEVENTFD calibration");
    close(cal);
  }
}

static void *prepare_main(void *arg) { vhost_prepare((int)(intptr_t)arg); return NULL; }
static void *tap_and_prepare0(void *arg) {
  setup_tap_queues();
  vhost_prepare(0);
  return arg;
}

static int vhost_start(int k) {
  struct vdev *d = &g.dev[k];
  int64_t lo = (int64_t)(g.q_gpa + (uint64_t)k * Q_LEN);
  if (!vmm_dev_ready((const uint8_t *)&d->r, sizeof(d->r), lo, lo + (int64_t)Q_LEN, (int64_t)dev_features())) return -1;
  unsigned off = (d->r.gfeat & F_GUEST_CSUM) ? TUN_F_CSUM : 0;
  pthread_mutex_lock(&g.tap_lock);
  for (int j = 0; j < g.nqueues; j++)
    if (!g.dev[j].prepared) {
      if (pthread_join(g.dev[j].prep, NULL)) fail("pthread_join prepare");
      g.dev[j].prepared = 1;
    }
  int agree = g.tap_off < 0 || g.tap_off == (int)off;
  if (agree && g.tap_off < 0) {
    if (ioctl(d->tap, TUNSETOFFLOAD, off) < 0) die("TUNSETOFFLOAD");
    g.tap_off = (int)off;
  }
  pthread_mutex_unlock(&g.tap_lock);
  if (!agree) return -1;
  for (unsigned i = 0; i < 2; i++) {
    struct vq *q = &d->r.q[i];
    struct vhost_vring_state num = {i, q->num}, base = {i, 0};
    struct vhost_vring_addr a = {.index = i,
                                 .desc_user_addr = (uint64_t)(uintptr_t)(g.mem + q->desc),
                                 .used_user_addr = (uint64_t)(uintptr_t)(g.mem + q->dev),
                                 .avail_user_addr = (uint64_t)(uintptr_t)(g.mem + q->drv)};
    struct vhost_vring_file be = {i, d->tap};
    if (ioctl(d->vhost, VHOST_SET_VRING_NUM, &num) < 0) die("VHOST_SET_VRING_NUM");
    if (ioctl(d->vhost, VHOST_SET_VRING_BASE, &base) < 0) die("VHOST_SET_VRING_BASE");
    if (ioctl(d->vhost, VHOST_SET_VRING_ADDR, &a) < 0) die("VHOST_SET_VRING_ADDR");
    if (ioctl(d->vhost, VHOST_NET_SET_BACKEND, &be) < 0) die("VHOST_NET_SET_BACKEND");
  }
  __atomic_store_n(&d->r.configured, 1, __ATOMIC_RELEASE);
  g.t_vhost_us[k] = now_us();
  pthread_mutex_lock(&g.tap_lock);
  if (++g.devices_live == g.nqueues && atomic_load(&g.link_held)) {
    tap_link(1); /* fails closed; restore_link retries at exit while link_held is still set */
    atomic_store(&g.link_held, 0);
  }
  pthread_mutex_unlock(&g.tap_lock);
  return 0;
}

static void handle_mmio(struct vcpu *v) {
  struct kvm_run *r = v->run;
  uint64_t a = r->mmio.phys_addr, off = (a - MMIO_GPA) % MMIO_STRIDE;
  int k = (int)((a - MMIO_GPA) / MMIO_STRIDE); /* only used once the range check below passed */
  if (a < MMIO_GPA || a >= MMIO_GPA + (uint64_t)g.nqueues * MMIO_STRIDE || r->mmio.len != 4 || (a & 3) ||
      k < g.dev_lo[v->idx] || k >= g.dev_hi[v->idx]) {
    fprintf(stderr, "uk_vmm: vcpu %d: bad or unowned MMIO gpa=0x%llx len=%u\n", v->idx, (ull)a, r->mmio.len);
    exit_once(1);
  }
  struct vdev *d = &g.dev[k];
  uint8_t *vr = (uint8_t *)&d->r;
  int64_t df = (int64_t)dev_features();
  pthread_mutex_lock(&d->lock);
  if (r->mmio.is_write) {
    uint32_t val;
    memcpy(&val, r->mmio.data, 4);
    int64_t act = off == 0xf0 ? vmm_mmio_batch(vr, sizeof(d->r), (uint8_t *)qw(k, 0), 4096, val, df, g.mac_last)
                              : vmm_mmio_write(vr, sizeof(d->r), (int64_t)off, (int64_t)val, df);
    if (act < 0) fail("guest reset a live device (unsupported)");
    if (act == 1) d->r.status |= vhost_start(k) < 0 ? 0x40 : 4;
    if (off == 0xf0) *qw(k, BP_BC_STATUS) = d->r.status; /* BCFG v1 status mirror (see vmm_mmio_batch) */
  } else {
    uint32_t val = (uint32_t)vmm_mmio_read(vr, sizeof(d->r), (int64_t)off, df, g.mac_last);
    memcpy(r->mmio.data, &val, 4);
  }
  pthread_mutex_unlock(&d->lock);
}

static void handle_io(struct vcpu *v) {
  struct kvm_run *r = v->run;
  uint8_t *p = (uint8_t *)r + r->io.data_offset;
  if (r->io.direction == KVM_EXIT_IO_OUT && r->io.port == DBG_PORT && r->io.size == 1 && r->io.count == 1) {
    fputc(p[0], stderr);
    return;
  }
  if (r->io.direction == KVM_EXIT_IO_OUT && r->io.port == EV_PORT && r->io.size == 4 && r->io.count == 1) {
    uint32_t ev;
    memcpy(&ev, p, 4);
    if ((ev >> 8) == EV_READY) {
      v->ready_us = now_us();
      int k0 = g.dev_lo[v->idx];
      const uint64_t *ts = qw(k0, BP_TBOOT);
      int ok = ts[0] != 0 && ts[0] <= ts[1] && ts[1] <= ts[2] && ts[2] <= ts[3];
      double ph[3], vhost_us = 0.0;
      for (int i = 0; i < 3; i++) ph[i] = ok ? (double)(ts[i + 1] - ts[i]) * 1e3 / v->tsc_khz : -1.0;
      for (int k = k0; k < g.dev_hi[v->idx]; k++)
        if (g.t_vhost_us[k] > vhost_us) vhost_us = g.t_vhost_us[k];
      printf("UK_READY vcpu=%d boot_us=%.1f kvm_vm_us=%.1f vcpu_created_us=%.1f vhost_ready_us=%.1f "
             "guest_kv_us=%.1f guest_vnet_us=%.1f guest_net_us=%.1f prefault_req=%llu prefault_done=%llu "
             "prefault_us=%.1f\n",
             v->idx, v->ready_us, g.t_kvm_us, v->created_us, vhost_us, ph[0], ph[1], ph[2], (ull)g.pf_boot[0],
             (ull)g.pf_boot[1], g.prefault_us);
      fflush(stdout);
      if (g.ncpu == 1 && g.nqueues == 1) sched_yield();
      return;
    }
    fprintf(stderr, "uk_vmm: vcpu %d: guest fatal event 0x%x\n", v->idx, ev);
    exit_once(3);
  }
  fprintf(stderr, "uk_vmm: vcpu %d: disallowed port I/O port=0x%x dir=%u size=%u\n", v->idx, r->io.port,
          r->io.direction, r->io.size);
  exit_once(1);
}

__attribute__((noreturn)) static void dump_and_die(struct vcpu *v, const char *why) {
  struct kvm_regs r;
  if (ioctl(v->fd, KVM_GET_REGS, &r) == 0)
    fprintf(stderr, "uk_vmm: vcpu %d: %s rip=0x%llx rsp=0x%llx rax=0x%llx (rip-0x%llx)\n", v->idx, why,
            (ull)r.rip, (ull)r.rsp, (ull)r.rax, (ull)(r.rip - (g.is_elf ? ELF_TEXT_BASE : CODE_GPA_FLAT)));
  else
    fprintf(stderr, "uk_vmm: vcpu %d: %s\n", v->idx, why);
  exit_once(4);
}

/* Sends a kick the guest deferred to this HLT exit (K-H-KICKMODE 1) unless the device muted notifications. */
static void kick_deferred(int fd, uint64_t *flag, const uint64_t *used) {
  uint64_t one = 1;
  if (!*flag) return;
  *flag = 0;
  if (!(*(const volatile uint16_t *)used & 1)) (void)!write(fd, &one, 8);
}

static void halt_wait(struct vcpu *v) {
  struct pollfd p[2 * MAX_CPUS];
  int nfds = 0;
  for (int64_t k = g.dev_lo[v->idx]; k < g.dev_hi[v->idx]; k++) {
    struct vdev *d = &g.dev[k];
    if (!__atomic_load_n(&d->r.configured, __ATOMIC_ACQUIRE)) continue;
    kick_deferred(d->kick[1], qw(k, BP_TXDEFER), qw(k, Q_TXU));
    kick_deferred(d->kick[0], qw(k, BP_RXDEFER), qw(k, Q_RXU));
    p[nfds++] = (struct pollfd){d->call[0], POLLIN, 0};
    /* TX completions matter only while the guest waits for TX descriptors or zero-copy frames. */
    if (*qw(k, BP_TXBLK) | *qw(k, BP_ZCWAIT)) p[nfds++] = (struct pollfd){d->call[1], POLLIN, 0};
  }
  if (nfds == 0) return;
  if (v->lazy[0] < v->lazy[1] && v->wakes >= 3 && poll(p, (nfds_t)nfds, 0) == 0) {
    uint64_t step = v->lazy[1] - v->lazy[0] < v->lazy[2] ? v->lazy[1] - v->lazy[0] : v->lazy[2];
    prefault_range(v->fd, v->lazy[0], step, v->pf_lazy);
    v->lazy[0] += step;
  }
  if (poll(p, (nfds_t)nfds, 2) > 0) {
    uint64_t x;
    for (int i = 0; i < nfds; i++)
      if (p[i].revents & POLLIN) (void)!read(p[i].fd, &x, sizeof(x));
    v->wakes++;
  }
}

static void on_sigusr1(int s) { (void)s; }
static void on_stop_sig(int s) {
  (void)s;
  atomic_store(&g.stop, 1);
  if (g.cpu[0].run) g.cpu[0].run->immediate_exit = 1;
}

static void pin_self_cpu(int cpu) {
  cpu_set_t cur, cs;
  if (!pthread_getaffinity_np(pthread_self(), sizeof(cur), &cur) && CPU_COUNT(&cur) == 1 && CPU_ISSET(cpu, &cur))
    return;
  CPU_ZERO(&cs);
  CPU_SET(cpu, &cs);
  if (pthread_setaffinity_np(pthread_self(), sizeof(cs), &cs)) fail("pthread_setaffinity_np");
}

static void vcpu_init(struct vcpu *v) {
  if (g.npin) pin_self_cpu(g.pin[v->idx]);
  v->fd = ioctl(g.vm, KVM_CREATE_VCPU, v->idx);
  if (v->fd < 0) die("KVM_CREATE_VCPU");
  v->run = mmap(NULL, (size_t)g.run_size, PROT_READ | PROT_WRITE, MAP_SHARED, v->fd, 0);
  if (v->run == MAP_FAILED) die("mmap kvm_run");
  setup_vcpu_sregs_and_simd(v);
  int khz = ioctl(v->fd, KVM_GET_TSC_KHZ, 0);
  if (khz <= 0) die("KVM_GET_TSC_KHZ");
  v->tsc_khz = khz;
  v->created_us = now_us();
  setup_vcpu_regs(v);
  for (int k = g.dev_lo[v->idx]; k < g.dev_hi[v->idx]; k++) write_boot_params(k, khz);
  if (g.prefault) vmm_lazy_bounds((const uint8_t *)g.pf_cfg, sizeof(g.pf_cfg), v->idx, (uint8_t *)v->lazy, 24);
}

static void vcpu_run_loop(struct vcpu *v) {
  while (!atomic_load(&g.stop)) {
    if (ioctl(v->fd, KVM_RUN, 0) < 0) {
      if (errno == EINTR) continue;
      die("KVM_RUN");
    }
    switch (v->run->exit_reason) {
    case KVM_EXIT_MMIO: v->exits_mmio++; handle_mmio(v); break;
    case KVM_EXIT_HLT: v->exits_hlt++; halt_wait(v); break;
    case KVM_EXIT_IO: v->exits_io++; handle_io(v); break;
    case KVM_EXIT_INTR: v->exits_other++; break;
    case KVM_EXIT_SHUTDOWN: dump_and_die(v, "triple fault (guest trap or bounds check)");
    case KVM_EXIT_FAIL_ENTRY: dump_and_die(v, "entry failure");
    case KVM_EXIT_INTERNAL_ERROR: dump_and_die(v, "KVM internal error");
    default: v->exits_other++; dump_and_die(v, "unexpected exit");
    }
  }
}

static void *vcpu_main(void *arg) {
  struct vcpu *v = arg;
  vcpu_init(v);
  pthread_barrier_wait(&g.bar_pf);
  if (v->idx == 0) prefault_boot_working_set(v->fd);
  pthread_barrier_wait(&g.bar_pf);
  if (g.is_elf) sample_vcpu_tsc(v);
  pthread_barrier_wait(&g.bar_setup);
  pthread_barrier_wait(&g.bar_run);
  sigset_t un;
  sigemptyset(&un);
  sigaddset(&un, SIGUSR1);
  pthread_sigmask(SIG_UNBLOCK, &un, NULL);
  vcpu_run_loop(v);
  return NULL;
}

static uint64_t resident_kib(void) {
  size_t pages = g.mem_size / 4096;
  unsigned char *vec = malloc(pages);
  if (!vec) return 0;
  if (mincore(g.mem, g.mem_size, vec)) { free(vec); return 0; }
  uint64_t n = 0;
  for (size_t i = 0; i < pages; i++) n += vec[i] & 1;
  free(vec);
  return n * 4;
}

static long proc_kib(const char *path, const char *key) {
  FILE *f = fopen(path, "r");
  char line[256];
  long kb = 0;
  size_t n = strlen(key);
  while (f && fgets(line, sizeof(line), f))
    if (!strncmp(line, key, n)) { kb = strtol(line + n, NULL, 10); break; }
  if (f) fclose(f);
  return kb;
}

static void print_stats(void) {
  static const char *names[BP_NSTATS + BP_NSTATS2] = {
    "rx", "tx", "arp", "http", "conn_open", "conn_close", "rst_tx", "rst_rx",
    "drop_csum", "drop_ip", "drop_tcp", "drop_eth", "http_bad", "retx", "halts", "kicks",
    "tx_full", "cyc_busy", "polls", "dup_ack", "ooo", "http_404", "conn_full", "kick_skip",
    "cyc_http", "cyc_total", "batches", "drop_arp", "rx_bytes", "tx_bytes", "fin_rx", "timer_scans",
    "tso_segs", "tx_csum_off", "rx_csum_off", "gso_drop", "spin_hit", "spin_miss", "big_full", "tso_bytes",
  };
  for (int k = 0; k < g.nqueues; k++) {
    int vi = (int)g.dev_owner[k], first = (k == g.dev_lo[vi]);
    const uint64_t *st = qw(k, BP_STATS), *st2 = qw(k, BP_STATS2) - BP_NSTATS;
    struct vcpu *v = &g.cpu[vi];
    printf("UK_STATS vcpu=%d dev=%d kick_mode=%lld busyloop_us=%lld exits_mmio=%llu exits_hlt=%llu exits_io=%llu"
           " exits_other=%llu wakes=%llu", vi, k, (long long)g.kick[k], (long long)g.busyloop[k],
           (ull)(first ? v->exits_mmio : 0), (ull)(first ? v->exits_hlt : 0), (ull)(first ? v->exits_io : 0),
           (ull)(first ? v->exits_other : 0), (ull)(first ? v->wakes : 0));
    for (int i = 0; i < BP_NSTATS + BP_NSTATS2; i++) printf(" %s=%llu", names[i], (ull)(i < BP_NSTATS ? st : st2)[i]);
    putchar('\n');
  }
  for (int vi = 0; vi < g.ncpu && g.calibrate; vi++)
    printf("UK_CAL vcpu=%d kexit_cyc=%llu uexit_cyc=%llu tsc_khz=%llu\n", vi, (ull)*qw(g.dev_lo[vi], BP_CAL_K),
           (ull)*qw(g.dev_lo[vi], BP_CAL_U), (ull)*qw(g.dev_lo[vi], BP_TSCKHZ));
  printf("UK_MEM guest_ram_kib=%llu guest_resident_kib=%llu vmm_hwm_kib=%ld anon_huge_kib=%ld code_bytes=%llu\n",
         (ull)(g.mem_size / 1024), (ull)resident_kib(), proc_kib("/proc/self/status", "VmHWM:"),
         proc_kib("/proc/self/smaps_rollup", "AnonHugePages:"), (ull)g.code_len);
  for (int vi = 0; vi < g.ncpu && g.is_elf; vi++) {
    const uint64_t *sm = (const uint64_t *)(g.mem + PAL_META_GPA + PM_SHARD_META + (uint64_t)vi * 64);
    const uint64_t *cm = (const uint64_t *)(g.mem + PAL_META_GPA + PM_CRED_META + (uint64_t)vi * 32);
    printf("UK_HEAP vcpu=%d hwm_kib=%llu live_kib=%llu max_kib=%llu mmaps=%llu munmaps=%llu zeroed_kib=%llu"
           " cred_peak=%llu cred_final=%llu cred_waits=%llu tx_wraps=%llu lazy_pf_kib=%llu\n",
           vi, (ull)(sm[1] * 4), (ull)(sm[2] * 4), (ull)(sm[7] * 4), (ull)sm[4], (ull)sm[5], (ull)(sm[6] * 4),
           (ull)cm[0], (ull)cm[1], (ull)cm[2], (ull)cm[3],
           (ull)(__atomic_load_n(&g.cpu[vi].pf_lazy[1], __ATOMIC_RELAXED) / 1024));
  }
  fflush(stdout);
}

static void host_syscall_ns(void) {
  int64_t a = clk_ns(CLOCK_MONOTONIC);
  for (int i = 0; i < 200000; i++) (void)syscall(SYS_getppid);
  printf("UK_HOST syscall_ns=%.1f\n", (double)(clk_ns(CLOCK_MONOTONIC) - a) / 200000.0);
}

int main(int argc, char **argv) {
  clock_gettime(CLOCK_MONOTONIC, &g.t0);
  parse_args(argc, argv);
  if (g.calibrate) host_syscall_ns();
  load_and_validate_kernel();
  sigset_t block;
  sigemptyset(&block);
  sigaddset(&block, SIGTERM);
  sigaddset(&block, SIGINT);
  sigaddset(&block, SIGUSR1);
  pthread_sigmask(SIG_BLOCK, &block, NULL);

  g.kvm = open("/dev/kvm", O_RDWR | O_CLOEXEC);
  if (g.kvm < 0) { perror("uk_vmm: open /dev/kvm"); return 77; }
  if (ioctl(g.kvm, KVM_GET_API_VERSION, 0) != KVM_API_VERSION) fail("KVM API version mismatch");
  g.vm = ioctl(g.kvm, KVM_CREATE_VM, 0);
  if (g.vm < 0) die("KVM_CREATE_VM");
  struct kvm_userspace_memory_region mr = {0, 0, 0, g.mem_size, (uint64_t)(uintptr_t)g.mem};
  if (ioctl(g.vm, KVM_SET_USER_MEMORY_REGION, &mr) < 0) die("KVM_SET_USER_MEMORY_REGION");
  g.t_kvm_us = now_us();
  g.run_size = ioctl(g.kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
  if (g.run_size <= 0) die("KVM_GET_VCPU_MMAP_SIZE");
  for (int k = 0; k < g.nqueues; k++) {
    g.dev[k].vhost = g.dev[k].tap = -1;
    pthread_mutex_init(&g.dev[k].lock, NULL);
  }
  struct sigaction sa = {0};
  if (g.ncpu == 1 && g.nqueues == 1) {
    if (pthread_create(&g.dev[0].prep, NULL, tap_and_prepare0, NULL)) fail("pthread_create prepare");
    init_cpuid_template();
    build_guest_pt();
    sa.sa_handler = on_stop_sig;
    sigaction(SIGTERM, &sa, NULL);
    sigaction(SIGINT, &sa, NULL);
    g.cpu[0].idx = 0;
    vcpu_init(&g.cpu[0]);
    prefault_boot_working_set(g.cpu[0].fd);
    if (g.is_elf) { sample_vcpu_tsc(&g.cpu[0]); finalize_elf_pal_meta(); }
    pthread_sigmask(SIG_UNBLOCK, &block, NULL);
    vcpu_run_loop(&g.cpu[0]);
  } else {
    init_cpuid_template();
    build_guest_pt();
    sa.sa_handler = on_sigusr1;
    sigaction(SIGUSR1, &sa, NULL);
    pthread_barrier_init(&g.bar_pf, NULL, (unsigned)g.ncpu);
    pthread_barrier_init(&g.bar_setup, NULL, (unsigned)g.ncpu + 1);
    pthread_barrier_init(&g.bar_run, NULL, (unsigned)g.ncpu + 1);
    for (int v = 0; v < g.ncpu; v++) {
      g.cpu[v].idx = v;
      if (pthread_create(&g.cpu[v].th, NULL, vcpu_main, &g.cpu[v])) fail("pthread_create vcpu");
    }
    setup_tap_queues();
    for (int k = 0; k < g.nqueues; k++)
      if (pthread_create(&g.dev[k].prep, NULL, prepare_main, (void *)(intptr_t)k)) fail("pthread_create prepare");
    pthread_barrier_wait(&g.bar_setup);
    if (g.is_elf) finalize_elf_pal_meta();
    pthread_barrier_wait(&g.bar_run);
    int sig = 0;
    sigdelset(&block, SIGUSR1); /* SIGTERM / SIGINT */
    sigwait(&block, &sig);
    atomic_store(&g.stop, 1);
    for (int v = 0; v < g.ncpu; v++) { g.cpu[v].run->immediate_exit = 1; pthread_kill(g.cpu[v].th, SIGUSR1); }
    for (int v = 0; v < g.ncpu; v++) pthread_join(g.cpu[v].th, NULL);
  }
  pthread_mutex_lock(&g.tap_lock);
  for (int k = 0; k < g.nqueues; k++)
    if (!g.dev[k].prepared) { pthread_join(g.dev[k].prep, NULL); g.dev[k].prepared = 1; }
  pthread_mutex_unlock(&g.tap_lock);
  print_stats();
  for (int k = 0; k < g.nqueues; k++) {
    struct vdev *d = &g.dev[k];
    if (d->vhost >= 0 && d->r.configured)
      for (unsigned i = 0; i < 2; i++) (void)ioctl(d->vhost, VHOST_NET_SET_BACKEND, &(struct vhost_vring_file){i, -1});
    if (d->vhost >= 0) close(d->vhost);
    if (d->tap >= 0) close(d->tap);
  }
  return 0;
}
