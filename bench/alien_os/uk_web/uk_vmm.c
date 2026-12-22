/* bench/alien_os/uk_web/uk_vmm.c -- Thin /dev/kvm + vhost-net VMM for AlienOS web unikernels.
 *
 * Host boundary shim only: pure VMM logic (CLI parsers, CPUID/SIMD masks, virtqueue/feature checks,
 * VirtIO-MMIO register state machine, flat & ELF64 W^X page tables, bounded pre-copy ELF64 validation,
 * PAL_META writer, eBPF steering programs, and rtnetlink response parsing) lives in freestanding
 * Typed Alien-S (uk_vmm_leaves.aln, verified --strict-unpriv --target x86-64-none).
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
enum { MAX_CPUS = 8, BP_STATS = 256, BP_NSTATS = 32, BP_STATS2 = 1408, BP_NSTATS2 = 8, BP_TBOOT = 1344, EV_PORT = 0xea, DBG_PORT = 0xe9, EV_READY = 1 };
static const uint64_t PT_GPA = 0x1000ULL, PAL_META_GPA = 0x10000ULL, STACK_TOP_FLAT = 0x90000ULL, STACK_SZ_FLAT = 0x10000ULL;
static const uint64_t STACK_BASE_ELF = 0x200000ULL, STACK_STRIDE_ELF = 1ULL << 18, CODE_GPA_FLAT = 0x100000ULL, CODE_MAX_FLAT = 0x100000ULL;
static const uint64_t ELF_MAX_BYTES = 6ULL * 1024 * 1024, ELF_TEXT_BASE = 0x400000ULL, SHARED_GPA_FLAT = 0x200000ULL, SHARED_GPA_ELF = 0xA00000ULL;
static const uint64_t SHARED_LEN = 0x200000ULL, Q_GPA_FLAT = 0x400000ULL, Q_GPA_ELF = 0xC00000ULL, Q_LEN = 0x800000ULL;
static const uint64_t HEAP_SHARD_SZ = 0x4000000ULL, MMIO_GPA = 0xd0000000ULL, MMIO_STRIDE = 0x1000ULL;
static const uint64_t F_CSUM = 1ULL << 0, F_GUEST_CSUM = 1ULL << 1, F_MAC = 1ULL << 5, F_HOST_TSO4 = 1ULL << 11, F_VERSION_1 = 1ULL << 32;
#ifndef ALTIFNAMSIZ
#define ALTIFNAMSIZ 128
#endif

/* Typed Alien-S leaves linked from uk_vmm_leaves.o (prototypes generated via --emit-header). */
#include "uk_vmm_leaves.h"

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
               IFLA_ALT_IFNAME == 53 && IFF_UP == 1, "Linux UAPI ABI must match uk_vmm_leaves.aln");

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
  int64_t mono_mid_ns;
  double ready_us, created_us;
};

static struct {
  int kvm, vm, ncpu, nqueues, mode, port, busyloop_us, mac_last, calibrate, idle_ms;
  int offload, spin_us, steer_rr, app_mode, simd_mode, prefault, is_elf, have_entry;
  int pin[MAX_CPUS], npin, vpin[MAX_CPUS], nvpin;
  int dev_lo[MAX_CPUS], dev_hi[MAX_CPUS], dev_owner[MAX_CPUS];
  int tap_off, devices_live, tap_ifidx, rtnl_sock, claim_fd, can_prefault;
  int has_rdrand, has_rdseed, has_inv_tsc;
  char tap_canon[IFNAMSIZ];
  atomic_int link_held, stop;
  atomic_uint rtnl_seq;
  pthread_mutex_t tap_lock, rtnl_lock;
  pthread_barrier_t bar_loaded, bar_pf, bar_setup, bar_run;
  uint32_t ip_le;
  uint8_t *mem, *kbuf, elf_perms[3072], elf_meta[640];
  uint64_t mem_size, q_gpa, shared_gpa, entry_off, code_len, kbuf_len;
  uint64_t elf_entry, elf_pal_ctx_gpa, elf_fatal_ret, elf_nload, want_xcr0, prefault_req, prefault_done;
  long run_size;
  const char *kernel, *tap;
  struct kvm_cpuid2 *cpuid_base;
  size_t cpuid_bytes;
  struct vdev dev[MAX_CPUS];
  struct vcpu cpu[MAX_CPUS];
  struct timespec t0;
  double t_kvm_us, prefault_us, t_vhost_us[MAX_CPUS];
} g;

static atomic_int dying;

__attribute__((noreturn)) static void exit_once(int code) {
  if (atomic_exchange(&dying, 1))
    for (;;) pause();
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

static long parse_num(const char *s, long lo, long hi) {
  int64_t v = s ? vmm_parse_num((const uint8_t *)s, (int64_t)strlen(s), lo, hi) : -1;
  if (v < 0) usage();
  return (long)v;
}

static int parse_pins(const char *s, int *out) {
  uint32_t tmp[MAX_CPUS];
  int64_t n = s ? vmm_parse_pins((const uint8_t *)s, (int64_t)strlen(s), CPU_SETSIZE - 1, (uint8_t *)tmp, sizeof(tmp)) : -1;
  if (n <= 0) usage();
  for (int i = 0; i < (int)n; i++) out[i] = (int)tmp[i];
  return (int)n;
}

static void parse_args(int argc, char **argv) {
  g.mode = -1;
  g.port = 80;
  g.offload = g.steer_rr = g.prefault = 1;
  g.simd_mode = 2; /* max */
  g.tap_off = g.rtnl_sock = g.claim_fd = -1;
  pthread_mutex_init(&g.tap_lock, NULL);
  pthread_mutex_init(&g.rtnl_lock, NULL);
  for (int i = 1; i < argc; i += 2) {
    const char *k = argv[i], *v = i + 1 < argc ? argv[i + 1] : NULL;
    if (!v) usage();
    if (!strcmp(k, "--kernel") && !g.kernel) g.kernel = v;
    else if (!strcmp(k, "--entry-off") && !g.have_entry) { g.entry_off = (uint64_t)parse_num(v, 0, CODE_MAX_FLAT - 1); g.have_entry = 1; }
    else if (!strcmp(k, "--cpus") && !g.ncpu) g.ncpu = (int)parse_num(v, 1, MAX_CPUS);
    else if (!strcmp(k, "--queues") && !g.nqueues) g.nqueues = (int)parse_num(v, 1, MAX_CPUS);
    else if (!strcmp(k, "--tap") && !g.tap) { if (!*v || strlen(v) >= ALTIFNAMSIZ) usage(); g.tap = v; }
    else if (!strcmp(k, "--ip") && !g.ip_le) { int64_t ip = vmm_parse_ip((const uint8_t *)v, (int64_t)strlen(v)); if (ip <= 0) usage(); g.ip_le = (uint32_t)ip; }
    else if (!strcmp(k, "--mode") && g.mode < 0) { if (!strcmp(v, "poll")) g.mode = 0; else if (!strcmp(v, "halt")) g.mode = 1; else usage(); }
    else if (!strcmp(k, "--port")) g.port = (int)parse_num(v, 1, 65535);
    else if (!strcmp(k, "--busyloop-us")) g.busyloop_us = (int)parse_num(v, 0, 1000000);
    else if (!strcmp(k, "--pin") && !g.npin) g.npin = parse_pins(v, g.pin);
    else if (!strcmp(k, "--vhost-pin") && !g.nvpin) g.nvpin = parse_pins(v, g.vpin);
    else if (!strcmp(k, "--calibrate")) g.calibrate = (int)parse_num(v, 0, 1);
    else if (!strcmp(k, "--idle-ms")) g.idle_ms = (int)parse_num(v, 1000, 3600000);
    else if (!strcmp(k, "--mac-last")) g.mac_last = (int)parse_num(v, 0, 255);
    else if (!strcmp(k, "--offload")) g.offload = (int)parse_num(v, 0, 1);
    else if (!strcmp(k, "--spin-us")) g.spin_us = (int)parse_num(v, 0, 1000);
    else if (!strcmp(k, "--steer")) { if (!strcmp(v, "rr")) g.steer_rr = 1; else if (!strcmp(v, "hash")) g.steer_rr = 0; else usage(); }
    else if (!strcmp(k, "--app-mode")) { if (!strcmp(v, "http")) g.app_mode = 0; else if (!strcmp(v, "kv")) g.app_mode = 1; else usage(); }
    else if (!strcmp(k, "--simd")) { if (!strcmp(v, "sse2")) g.simd_mode = 0; else if (!strcmp(v, "avx2")) g.simd_mode = 1; else if (!strcmp(v, "max")) g.simd_mode = 2; else usage(); }
    else if (!strcmp(k, "--prefault")) g.prefault = (int)parse_num(v, 0, 1);
    else usage();
  }
  if (!g.kernel || !g.ncpu || !g.tap || !g.ip_le || g.mode < 0) usage();
  if (!g.nqueues) g.nqueues = g.ncpu;
  if (g.nqueues < g.ncpu || g.nqueues > MAX_CPUS) usage();
  if ((g.npin && g.npin != g.ncpu) || (g.nvpin && g.nvpin != g.nqueues)) usage();
  uint32_t part[3 * MAX_CPUS] = {0};
  if (vmm_partition_devs(g.ncpu, g.nqueues, (uint8_t *)part, sizeof(part)) != 0) usage();
  for (int i = 0; i < g.ncpu; i++) { g.dev_lo[i] = (int)part[i]; g.dev_hi[i] = (int)part[8 + i]; }
  for (int i = 0; i < g.nqueues; i++) g.dev_owner[i] = (int)part[16 + i];
}

/* Bounded pre-copy kernel read + validation (auto-detects ELF64 via \x7fELF magic). */
static void load_and_validate_kernel(void) {
  int fd = open(g.kernel, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
  if (fd < 0) die("open kernel");
  struct stat st;
  if (fstat(fd, &st) || !S_ISREG(st.st_mode) || st.st_size <= 0 || (uint64_t)st.st_size > ELF_MAX_BYTES)
    fail("kernel must be a regular file of 1..6291456 bytes");
  size_t sz = (size_t)st.st_size, off = 0;
  g.kbuf = malloc(sz);
  if (!g.kbuf) fail("oom");
  while (off < sz) {
    ssize_t n = read(fd, g.kbuf + off, sz - off);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) die("read kernel");
    off += (size_t)n;
  }
  uint8_t extra = 0;
  ssize_t tail;
  do { tail = read(fd, &extra, 1); } while (tail < 0 && errno == EINTR);
  close(fd);
  if (tail != 0) fail("kernel file grew concurrently during read");
  g.kbuf_len = (uint64_t)sz;
  g.is_elf = (sz >= 4 && memcmp(g.kbuf, "\x7f" "ELF", 4) == 0);
  if (g.is_elf) {
    int64_t rc = vmm_validate_elf64(g.kbuf, (int64_t)sz, g.elf_perms, sizeof(g.elf_perms), g.elf_meta, sizeof(g.elf_meta));
    if (rc != 0) { fprintf(stderr, "uk_vmm: malformed ELF64 kernel (code %lld)\n", (long long)rc); exit_once(1); }
    const uint64_t *m = (const uint64_t *)g.elf_meta;
    g.elf_entry = m[0];
    g.elf_pal_ctx_gpa = m[1];
    g.elf_fatal_ret = m[2];
    g.elf_nload = m[3];
    g.code_len = m[4];
    g.q_gpa = Q_GPA_ELF;
    g.shared_gpa = SHARED_GPA_ELF;
    g.mem_size = (g.q_gpa + (uint64_t)g.nqueues * Q_LEN + (uint64_t)g.ncpu * HEAP_SHARD_SZ + 0x1fffffULL) & ~0x1fffffULL;
  } else {
    if (!g.have_entry || sz > CODE_MAX_FLAT || g.entry_off >= sz) fail("flat kernel requires valid --entry-off and <= 1 MiB");
    g.code_len = (uint64_t)sz;
    g.q_gpa = Q_GPA_FLAT;
    g.shared_gpa = SHARED_GPA_FLAT;
    g.mem_size = (g.q_gpa + (uint64_t)g.nqueues * Q_LEN + 0x1fffffULL) & ~0x1fffffULL;
  }
}

static void stage_kernel_and_pt(void) {
  if (g.is_elf) {
    const uint64_t *m = (const uint64_t *)g.elf_meta;
    for (uint64_t i = 0; i < g.elf_nload; i++)
      if (m[8 + i * 4 + 2] > 0) memcpy(g.mem + m[8 + i * 4 + 1], g.kbuf + m[8 + i * 4], (size_t)m[8 + i * 4 + 2]);
    if (vmm_build_pt_elf(g.mem + PT_GPA, 0xA000, g.elf_perms, sizeof(g.elf_perms), (int64_t)g.mem_size) != 0)
      fail("ELF64 W^X page-table build/self-verify failed");
  } else {
    memcpy(g.mem + CODE_GPA_FLAT, g.kbuf, (size_t)g.kbuf_len);
    uint64_t code_end = (CODE_GPA_FLAT + g.code_len + 0xfffULL) & ~0xfffULL;
    if (vmm_build_pt_flat(g.mem + PT_GPA, 0x5000, (int64_t)g.mem_size, (int64_t)code_end) != 0)
      fail("flat page-table build failed");
  }
  free(g.kbuf);
  g.kbuf = NULL;
}

static void init_cpuid_template(void) {
  struct kvm_cpuid2 *c = NULL;
  size_t bytes = 0;
  for (unsigned n = 128; n <= 4096; n *= 2) {
    bytes = sizeof(*c) + (size_t)n * sizeof(struct kvm_cpuid_entry2);
    c = calloc(1, bytes);
    if (!c) fail("oom");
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
  g.has_rdrand = (int)((res >> 16) & 1);
  g.has_rdseed = (int)((res >> 17) & 1);
  g.has_inv_tsc = (int)((res >> 18) & 1);
  vmm_cpuid_strip((uint8_t *)c->entries, eb, c->nent, (int64_t)g.want_xcr0);
  g.cpuid_base = c;
  g.cpuid_bytes = bytes;
}

static void set_seg(struct kvm_segment *s, uint16_t sel, uint8_t type, int code) {
  memset(s, 0, sizeof(*s));
  s->limit = 0xffffffff;
  s->selector = sel;
  s->type = type;
  s->present = s->s = s->g = 1;
  s->l = code ? 1 : 0;
  s->db = code ? 0 : 1;
}

static void setup_vcpu_sregs_and_simd(struct vcpu *v) {
  if (ioctl(v->fd, KVM_SET_CPUID2, g.cpuid_base) < 0) die("KVM_SET_CPUID2");
  struct kvm_sregs sr;
  if (ioctl(v->fd, KVM_GET_SREGS, &sr) < 0) die("KVM_GET_SREGS");
  set_seg(&sr.cs, 0x8, 11, 1);
  set_seg(&sr.ds, 0x10, 3, 0);
  sr.es = sr.fs = sr.gs = sr.ss = sr.ds;
  sr.gdt.base = sr.idt.base = 0;
  sr.gdt.limit = sr.idt.limit = 0;
  sr.cr3 = PT_GPA;
  sr.cr0 = (1u << 0) | (1u << 1) | (1u << 4) | (1u << 5) | (1u << 16) | (1u << 31);
  uint64_t cr4_base = (1ULL << 5) | (1ULL << 9) | (1ULL << 10);
  sr.cr4 = cr4_base | (g.want_xcr0 >= 0x3ULL ? (1ULL << 18) : 0ULL);
  sr.efer = (1u << 8) | (1u << 10) | (1u << 11);
  if (ioctl(v->fd, KVM_SET_SREGS, &sr) < 0) die("KVM_SET_SREGS");
  if (g.want_xcr0 >= 0x3ULL) {
    struct kvm_xcrs xcrs = {.nr_xcrs = 1, .xcrs = {{.xcr = 0, .value = g.want_xcr0}}}, rb;
    memset(&rb, 0, sizeof(rb));
    if (ioctl(v->fd, KVM_SET_XCRS, &xcrs) != 0 || ioctl(v->fd, KVM_GET_XCRS, &rb) != 0 ||
        rb.nr_xcrs < 1 || rb.xcrs[0].xcr != 0 || rb.xcrs[0].value != g.want_xcr0) {
      struct kvm_cpuid2 *fb = malloc(g.cpuid_bytes);
      if (!fb) fail("oom");
      memcpy(fb, g.cpuid_base, g.cpuid_bytes);
      int64_t eb = (int64_t)fb->nent * (int64_t)sizeof(struct kvm_cpuid_entry2);
      vmm_cpuid_strip((uint8_t *)fb->entries, eb, fb->nent, 0);
      if (ioctl(v->fd, KVM_SET_CPUID2, fb) < 0) die("KVM_SET_CPUID2 fallback");
      free(fb);
      sr.cr4 = cr4_base;
      if (ioctl(v->fd, KVM_SET_SREGS, &sr) < 0) die("KVM_SET_SREGS fallback");
    }
  }
  struct kvm_fpu fpu;
  memset(&fpu, 0, sizeof(fpu));
  fpu.fcw = 0x037f;
  fpu.mxcsr = 0x1f80;
  if (ioctl(v->fd, KVM_SET_FPU, &fpu) < 0) die("KVM_SET_FPU");
}

static void setup_vcpu_regs(struct vcpu *v) {
  int lo = g.dev_lo[v->idx], kv = g.dev_hi[v->idx] - lo;
  struct kvm_regs r;
  memset(&r, 0, sizeof(r));
  r.rflags = 2;
  if (g.is_elf) {
    uint64_t slice_top = STACK_BASE_ELF + (uint64_t)(v->idx + 1) * STACK_STRIDE_ELF;
    *(uint64_t *)(g.mem + slice_top - 8) = g.elf_fatal_ret;
    r.rip = g.elf_entry;
    r.rsp = slice_top - 8;
  } else {
    r.rip = CODE_GPA_FLAT + g.entry_off;
    r.rsp = STACK_TOP_FLAT - (uint64_t)v->idx * STACK_SZ_FLAT - 8;
  }
  r.rdi = g.q_gpa + (uint64_t)lo * Q_LEN;
  r.rsi = (uint64_t)kv * Q_LEN;
  r.rdx = g.shared_gpa;
  r.rcx = SHARED_LEN;
  r.r8 = MMIO_GPA + (uint64_t)lo * MMIO_STRIDE;
  r.r9 = (uint64_t)kv * MMIO_STRIDE;
  if (ioctl(v->fd, KVM_SET_REGS, &r) < 0) die("KVM_SET_REGS");
}

static void fill_random(void *buf, size_t n) {
  size_t off = 0;
  while (off < n) {
    ssize_t r = getrandom((uint8_t *)buf + off, n - off, 0);
    if (r < 0 && errno == EINTR) continue;
    if (r <= 0) die("getrandom");
    off += (size_t)r;
  }
}

static void write_boot_params(int k, int tsc_khz) {
  int v = g.dev_owner[k], kv = g.dev_hi[v] - g.dev_lo[v];
  uint64_t seed = 0, qgpa = g.q_gpa + (uint64_t)k * Q_LEN;
  fill_random(&seed, sizeof(seed));
  uint64_t cfg[14] = {(uint64_t)v, (uint64_t)g.mode, (uint64_t)tsc_khz, g.ip_le, seed, qgpa, (uint64_t)g.ncpu,
                      (uint64_t)g.port, (uint64_t)g.calibrate, (uint64_t)g.idle_ms, (uint64_t)g.app_mode, (uint64_t)kv,
                      (uint64_t)g.nqueues, g.mode == 1 ? (uint64_t)g.spin_us * (uint64_t)tsc_khz / 1000 : 0};
  if (vmm_write_boot_params(g.mem + qgpa, Q_LEN, (const uint8_t *)cfg, sizeof(cfg)) != 0) fail("vmm_write_boot_params");
}

static void sample_vcpu_tsc(struct vcpu *v) {
  struct { struct kvm_msrs hdr; struct kvm_msr_entry e; } msr;
  int got_mono = 0, got_wall = 0;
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
      if (r1 >= r0 && r1 - r0 < 200000) { v->wall_boot_ns = (uint64_t)(r0 + (r1 - r0) / 2); got_wall = 1; break; }
      if (tries >= 3) break;
    }
  }
  if (!got_mono) fail("TSC monotonic bracket exceeded 200 us");
  if (v->idx == 0 && !got_wall) v->wall_boot_ns = 0;
}

static int stage_pal_meta_seeds(const uint64_t *cfg, size_t cfg_sz) {
  uint8_t seeds[256];
  fill_random(seeds, sizeof(seeds));
  int64_t rc = vmm_fill_pal_meta(g.mem + PAL_META_GPA, 0x10000, (const uint8_t *)cfg, (int64_t)cfg_sz, seeds, sizeof(seeds));
  explicit_bzero(seeds, sizeof(seeds));
  return rc == 0 ? 0 : -1;
}

static void finalize_elf_pal_meta(void) {
  unsigned a = 0, b = 0, c = 0, d = 0, hv = 0, host_inv = 0;
  if (__get_cpuid(1u, &a, &b, &c, &d)) hv = (c >> 31) & 1u;
  if (__get_cpuid(0x80000007u, &a, &b, &c, &d)) host_inv = (d >> 8) & 1u;
  if (ioctl(g.kvm, KVM_CHECK_EXTENSION, KVM_CAP_GET_TSC_KHZ) <= 0) fail("KVM lacks KVM_CAP_GET_TSC_KHZ");
  /* Bare metal requires CPUID(0x80000007).EDX bit 8 (INVTSC); nested KVM (HV=1) relies on KVM_GET_TSC_KHZ > 0. */
  if (!g.has_inv_tsc && !host_inv && !hv) fail("host CPU lacks invariant TSC (CPUID 0x80000007.EDX bit 8)");
  int khz0 = g.cpu[0].tsc_khz;
  int64_t off0 = (int64_t)g.cpu[0].tsc_sample - (int64_t)(((__int128)g.cpu[0].mono_mid_ns * khz0) / 1000000);
  int64_t max_skew = (int64_t)khz0 / 10;
  for (int v = 1; v < g.ncpu; v++) {
    if (g.cpu[v].tsc_khz != khz0) fail("KVM_GET_TSC_KHZ mismatch across vCPUs");
    int64_t offv = (int64_t)g.cpu[v].tsc_sample - (int64_t)(((__int128)g.cpu[v].mono_mid_ns * khz0) / 1000000);
    if (llabs(offv - off0) >= max_skew) fail("cross-vCPU TSC skew >= 100 us");
  }
  uint64_t cfg[7] = {(uint64_t)g.ncpu, (uint64_t)khz0, (1000000ULL << 20) / (uint64_t)khz0, g.cpu[0].tsc_sample,
                     g.cpu[0].wall_boot_ns, Q_GPA_ELF + (uint64_t)g.nqueues * Q_LEN,
                     (g.has_rdrand ? 1ULL : 0ULL) | (g.has_rdseed ? 2ULL : 0ULL)};
  if (stage_pal_meta_seeds(cfg, sizeof(cfg)) != 0) fail("vmm_fill_pal_meta failed");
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

static int rtnl_transact(const uint8_t *req, size_t rlen, uint32_t seq, int is_link, struct rtnl_link_info *out, int trylock) {
  if (g.rtnl_sock < 0) return -EBADF;
  if (trylock ? (pthread_mutex_trylock(&g.rtnl_lock) != 0) : (pthread_mutex_lock(&g.rtnl_lock) != 0)) return -EBUSY;
  static uint8_t buf[16384];
  int ret = -EIO;
  int64_t deadline = clk_ns(CLOCK_MONOTONIC) + 2000000000LL;
  for (;;) {
    ssize_t s = send(g.rtnl_sock, req, rlen, MSG_DONTWAIT);
    if (s == (ssize_t)rlen) break;
    if (s >= 0 || (errno != EINTR && errno != EAGAIN && errno != EWOULDBLOCK)) { ret = s < 0 ? -errno : -EIO; goto out; }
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
    if (rc == 0 || rc != -ENODEV) return rc;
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
  memcpy(g.tap_canon, li.canon, IFNAMSIZ);
  g.claim_fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
  if (g.claim_fd < 0) die("socket (TAP claim)");
  struct sockaddr_un a;
  memset(&a, 0, sizeof(a));
  a.sun_family = AF_UNIX;
  int n = snprintf(a.sun_path + 1, sizeof(a.sun_path) - 1, "uk_vmm.if%d", g.tap_ifidx);
  if (n < 0 || (size_t)n >= sizeof(a.sun_path) - 1) fail("TAP claim name too long");
  if (bind(g.claim_fd, (struct sockaddr *)&a, (socklen_t)(offsetof(struct sockaddr_un, sun_path) + 1 + (size_t)n)) < 0) {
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
    struct ifreq ifr, got;
    memset(&ifr, 0, sizeof(ifr));
    ifr.ifr_flags = IFF_TAP | IFF_NO_PI | IFF_VNET_HDR | IFF_MULTI_QUEUE;
    memcpy(ifr.ifr_name, g.tap_canon, IFNAMSIZ);
    ifr.ifr_name[IFNAMSIZ - 1] = '\0';
    if (ioctl(fd, TUNSETIFF, &ifr) < 0) { close(fd); close_partial_taps(k); die("TUNSETIFF"); }
    memset(&got, 0, sizeof(got));
    if (ioctl(fd, TUNGETIFF, &got) < 0) { close(fd); close_partial_taps(k); die("TUNGETIFF"); }
    got.ifr_name[IFNAMSIZ - 1] = '\0';
    struct rtnl_link_info chk;
    if (rtnl_getlink_once(0, got.ifr_name, 0, &chk) != 0 || (int)chk.ifidx != g.tap_ifidx) {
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
  if (g.nqueues > 1) {
    if (atexit(restore_link)) { close_partial_taps(g.nqueues); fail("atexit"); }
    if (li.flags & IFF_UP) { atomic_store(&g.link_held, 1); tap_link(0); }
    for (int k = 0; k < g.nqueues; k++) drain_queue(g.dev[k].tap);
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

/* ---- Prefault (zero-preserving host touch + checked KVM_PRE_FAULT_MEMORY retry loop) ---- */
static void prefault_range(int vcpu_fd, uint64_t gpa, uint64_t size) {
  if (!size) return;
  if ((gpa & 4095) || (size & 4095) || gpa > g.mem_size || size > g.mem_size - gpa) fail("invalid prefault range");
  int backed = 0;
#ifdef MADV_POPULATE_WRITE
  int rc;
  do { rc = madvise(g.mem + gpa, size, MADV_POPULATE_WRITE); } while (rc < 0 && errno == EINTR);
  if (rc == 0) backed = 1;
#endif
  if (!backed)
    for (uint64_t off = 0; off < size; off += 4096)
      __atomic_fetch_or((uint8_t *)g.mem + gpa + off, 0, __ATOMIC_RELAXED);
  g.prefault_req += size;
#if defined(KVM_CAP_PRE_FAULT_MEMORY) && defined(KVM_PRE_FAULT_MEMORY)
  if (!g.can_prefault) return;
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
    if (r == 0) {
      if (adv == 0 || ++steps > max_steps) fail("KVM_PRE_FAULT_MEMORY: invalid progress");
      g.prefault_done += adv;
      consec = 0;
      continue;
    }
    if (err == ENOSYS || err == EOPNOTSUPP) { g.can_prefault = 0; return; }
    if (err == EINTR || err == EAGAIN) {
      if (adv > 0) { g.prefault_done += adv; consec = 0; if (++steps > max_steps) return; }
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
  if (ioctl(ext_fd, KVM_CHECK_EXTENSION, KVM_CAP_PRE_FAULT_MEMORY) > 0) g.can_prefault = 1;
#endif
  uint64_t cfg[6] = {(uint64_t)g.is_elf, (uint64_t)g.ncpu, (uint64_t)g.nqueues, g.q_gpa, g.code_len, g.elf_nload};
  uint64_t ranges[128];
  int64_t nr = vmm_build_prefault_list(g.elf_meta, sizeof(g.elf_meta), (const uint8_t *)cfg, sizeof(cfg),
                                       (uint8_t *)ranges, sizeof(ranges));
  for (int64_t i = 0; i < nr; i++) prefault_range(vcpu_fd, ranges[i * 2], ranges[i * 2 + 1]);
  double dt = now_us() - t0;
  g.prefault_us = dt > 0.0 ? dt : 0.0;
}

/* ---- VirtIO-MMIO v2 & vhost-net ---- */
static uint64_t dev_features(void) {
  return F_VERSION_1 | F_MAC | (g.offload ? (F_CSUM | F_GUEST_CSUM | F_HOST_TSO4) : 0);
}

static void vhost_prepare(int k) {
  struct vdev *d = &g.dev[k];
  uint64_t want = F_VERSION_1, f = 0;
  d->vhost = open("/dev/vhost-net", O_RDWR | O_CLOEXEC);
  if (d->vhost < 0) die("open /dev/vhost-net");
  cpu_set_t orig;
  if (g.nvpin) {
    int err = pthread_getaffinity_np(pthread_self(), sizeof(orig), &orig);
    if (err) { errno = err; die("pthread_getaffinity_np vhost"); }
    cpu_set_t cs;
    CPU_ZERO(&cs);
    CPU_SET(g.vpin[k], &cs);
    err = pthread_setaffinity_np(pthread_self(), sizeof(cs), &cs);
    if (err) { errno = err; die("pthread_setaffinity_np vhost"); }
  }
  if (ioctl(d->vhost, VHOST_SET_OWNER) < 0) die("VHOST_SET_OWNER");
  if (g.nvpin) {
    int err = pthread_setaffinity_np(pthread_self(), sizeof(orig), &orig);
    if (err) { errno = err; die("pthread_setaffinity_np restore"); }
  }
  if (ioctl(d->vhost, VHOST_GET_FEATURES, &f) < 0) die("VHOST_GET_FEATURES");
  if (!(f & want)) fail("vhost-net lacks VIRTIO_F_VERSION_1");
  if (ioctl(d->vhost, VHOST_SET_FEATURES, &want) < 0) die("VHOST_SET_FEATURES");
  struct vhost_memory *m = calloc(1, sizeof(*m) + sizeof(struct vhost_memory_region));
  if (!m) fail("oom");
  m->nregions = 1;
  m->regions[0].guest_phys_addr = g.q_gpa + (uint64_t)k * Q_LEN;
  m->regions[0].memory_size = Q_LEN;
  m->regions[0].userspace_addr = (uint64_t)(uintptr_t)(g.mem + g.q_gpa + (uint64_t)k * Q_LEN);
  if (ioctl(d->vhost, VHOST_SET_MEM_TABLE, m) < 0) die("VHOST_SET_MEM_TABLE");
  free(m);
  if (k == 0) {
    if (g.nqueues > 1) set_steering(d->tap);
    else { int none = -1; if (ioctl(d->tap, TUNSETSTEERINGEBPF, &none) < 0) die("TUNSETSTEERINGEBPF detach"); }
  }
  for (unsigned i = 0; i < 2; i++) {
    d->kick[i] = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    d->call[i] = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    if (d->kick[i] < 0 || d->call[i] < 0) die("eventfd");
    struct kvm_ioeventfd io = {.datamatch = i, .addr = MMIO_GPA + (uint64_t)k * MMIO_STRIDE + 0x50, .len = 4,
                               .fd = d->kick[i], .flags = KVM_IOEVENTFD_FLAG_DATAMATCH};
    if (ioctl(g.vm, KVM_IOEVENTFD, &io) < 0) die("KVM_IOEVENTFD");
    struct vhost_vring_file kick = {i, d->kick[i]}, call = {i, d->call[i]};
    if (ioctl(d->vhost, VHOST_SET_VRING_KICK, &kick) < 0) die("VHOST_SET_VRING_KICK");
    if (ioctl(d->vhost, VHOST_SET_VRING_CALL, &call) < 0) die("VHOST_SET_VRING_CALL");
    if (g.busyloop_us) {
      struct vhost_vring_state bl = {i, (unsigned)g.busyloop_us};
      if (ioctl(d->vhost, VHOST_SET_VRING_BUSYLOOP_TIMEOUT, &bl) < 0) die("VHOST_SET_VRING_BUSYLOOP_TIMEOUT");
    }
  }
  if (g.calibrate) {
    int cal = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    struct kvm_ioeventfd io = {.datamatch = 127, .addr = MMIO_GPA + (uint64_t)k * MMIO_STRIDE + 0x50, .len = 4,
                               .fd = cal, .flags = KVM_IOEVENTFD_FLAG_DATAMATCH};
    if (cal < 0 || ioctl(g.vm, KVM_IOEVENTFD, &io) < 0) die("KVM_IOEVENTFD calibration");
    close(cal);
  }
}

static void *prepare_main(void *arg) { vhost_prepare((int)(intptr_t)arg); return NULL; }

static int vhost_start(int k) {
  struct vdev *d = &g.dev[k];
  int64_t lo = (int64_t)(g.q_gpa + (uint64_t)k * Q_LEN), hi = lo + (int64_t)Q_LEN;
  if (!vmm_vq_valid((const uint8_t *)&d->r.q[0], sizeof(struct vq), lo, hi) ||
      !vmm_vq_valid((const uint8_t *)&d->r.q[1], sizeof(struct vq), lo, hi) ||
      !vmm_vqs_disjoint((const uint8_t *)&d->r.q[0], sizeof(struct vq), (const uint8_t *)&d->r.q[1], sizeof(struct vq)) ||
      !d->r.q[0].ready || !d->r.q[1].ready)
    return -1;
  if (!vmm_features_ok((int64_t)d->r.gfeat, (int64_t)dev_features()) || !(d->r.status & 8)) return -1;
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
  if (++g.devices_live == g.nqueues) { tap_link(1); atomic_store(&g.link_held, 0); }
  pthread_mutex_unlock(&g.tap_lock);
  return 0;
}

static void handle_mmio(struct vcpu *v) {
  struct kvm_run *r = v->run;
  uint64_t a = r->mmio.phys_addr;
  if (a < MMIO_GPA || a >= MMIO_GPA + (uint64_t)g.nqueues * MMIO_STRIDE || r->mmio.len != 4 || (a & 3)) {
    fprintf(stderr, "uk_vmm: vcpu %d: bad MMIO gpa=0x%llx len=%u\n", v->idx, (unsigned long long)a, r->mmio.len);
    exit_once(1);
  }
  int k = (int)((a - MMIO_GPA) / MMIO_STRIDE);
  uint64_t off = (a - MMIO_GPA) % MMIO_STRIDE;
  if (k < g.dev_lo[v->idx] || k >= g.dev_hi[v->idx]) {
    fprintf(stderr, "uk_vmm: vcpu %d: access to unowned device %d\n", v->idx, k);
    exit_once(1);
  }
  struct vdev *d = &g.dev[k];
  pthread_mutex_lock(&d->lock);
  if (r->mmio.is_write) {
    uint32_t val;
    memcpy(&val, r->mmio.data, 4);
    int64_t act = vmm_mmio_write((uint8_t *)&d->r, sizeof(d->r), (int64_t)off, (int64_t)val, (int64_t)dev_features());
    if (act < 0) fail("guest reset a live device (unsupported)");
    if (act == 1) {
      if (vhost_start(k) < 0) d->r.status |= 0x40;
      else d->r.status |= 4;
    }
  } else {
    uint32_t val = (uint32_t)vmm_mmio_read((const uint8_t *)&d->r, sizeof(d->r), (int64_t)off, (int64_t)dev_features(), g.mac_last);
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
      const uint64_t *ts = (const uint64_t *)(g.mem + g.q_gpa + (uint64_t)k0 * Q_LEN + BP_TBOOT);
      uint64_t t0 = ts[0], t1 = ts[1], t2 = ts[2], t3 = ts[3];
      int ok = t0 != 0 && t0 <= t1 && t1 <= t2 && t2 <= t3;
      double khz = (double)v->tsc_khz, vhost_us = 0.0;
      for (int k = k0; k < g.dev_hi[v->idx]; k++)
        if (g.t_vhost_us[k] > vhost_us) vhost_us = g.t_vhost_us[k];
      printf("UK_READY vcpu=%d boot_us=%.1f kvm_vm_us=%.1f vcpu_created_us=%.1f vhost_ready_us=%.1f "
             "guest_kv_us=%.1f guest_vnet_us=%.1f guest_net_us=%.1f prefault_req=%llu prefault_done=%llu "
             "prefault_us=%.1f\n",
             v->idx, v->ready_us, g.t_kvm_us, v->created_us, vhost_us,
             ok ? (double)(t1 - t0) * 1e3 / khz : -1.0, ok ? (double)(t2 - t1) * 1e3 / khz : -1.0,
             ok ? (double)(t3 - t2) * 1e3 / khz : -1.0, (unsigned long long)g.prefault_req,
             (unsigned long long)g.prefault_done, g.prefault_us);
      fflush(stdout);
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
            (unsigned long long)r.rip, (unsigned long long)r.rsp, (unsigned long long)r.rax,
            (unsigned long long)(r.rip - (g.is_elf ? ELF_TEXT_BASE : CODE_GPA_FLAT)));
  else
    fprintf(stderr, "uk_vmm: vcpu %d: %s\n", v->idx, why);
  exit_once(4);
}

static void halt_wait(struct vcpu *v) {
  struct pollfd p[2 * MAX_CPUS];
  int nfds = 0;
  for (int k = g.dev_lo[v->idx]; k < g.dev_hi[v->idx]; k++) {
    struct vdev *d = &g.dev[k];
    if (__atomic_load_n(&d->r.configured, __ATOMIC_ACQUIRE)) {
      p[nfds++] = (struct pollfd){d->call[0], POLLIN, 0};
      p[nfds++] = (struct pollfd){d->call[1], POLLIN, 0};
    }
  }
  if (nfds == 0) return;
  if (poll(p, (nfds_t)nfds, 2) > 0) {
    uint64_t x;
    for (int i = 0; i < nfds; i++)
      if (p[i].revents & POLLIN) (void)!read(p[i].fd, &x, sizeof(x));
    v->wakes++;
  }
}

static void on_sigusr1(int s) { (void)s; }

static void *vcpu_main(void *arg) {
  struct vcpu *v = arg;
  if (g.npin) {
    cpu_set_t cs;
    CPU_ZERO(&cs);
    CPU_SET(g.pin[v->idx], &cs);
    if (pthread_setaffinity_np(pthread_self(), sizeof(cs), &cs)) fail("pthread_setaffinity_np");
  }
  v->fd = ioctl(g.vm, KVM_CREATE_VCPU, v->idx);
  if (v->fd < 0) die("KVM_CREATE_VCPU");
  v->run = mmap(NULL, (size_t)g.run_size, PROT_READ | PROT_WRITE, MAP_SHARED, v->fd, 0);
  if (v->run == MAP_FAILED) die("mmap kvm_run");
  setup_vcpu_sregs_and_simd(v);
  int khz = ioctl(v->fd, KVM_GET_TSC_KHZ, 0);
  if (khz <= 0) die("KVM_GET_TSC_KHZ");
  v->tsc_khz = khz;
  v->created_us = now_us();
  pthread_barrier_wait(&g.bar_loaded);
  setup_vcpu_regs(v);
  for (int k = g.dev_lo[v->idx]; k < g.dev_hi[v->idx]; k++) write_boot_params(k, khz);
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
  static const char *names[BP_NSTATS] = {
    "rx", "tx", "arp", "http", "conn_open", "conn_close", "rst_tx", "rst_rx",
    "drop_csum", "drop_ip", "drop_tcp", "drop_eth", "http_bad", "retx", "halts", "kicks",
    "tx_full", "cyc_busy", "polls", "dup_ack", "ooo", "http_404", "conn_full", "kick_skip",
    "cyc_http", "cyc_total", "batches", "drop_arp", "rx_bytes", "tx_bytes", "fin_rx", "timer_scans",
  };
  static const char *names2[BP_NSTATS2] = {
    "tso_segs", "tx_csum_off", "rx_csum_off", "gso_drop", "spin_hit", "spin_miss", "big_full", "tso_bytes",
  };
  for (int k = 0; k < g.nqueues; k++) {
    int vi = g.dev_owner[k], first = (k == g.dev_lo[vi]);
    uint64_t *st = (uint64_t *)(g.mem + g.q_gpa + (uint64_t)k * Q_LEN + BP_STATS);
    uint64_t *st2 = (uint64_t *)(g.mem + g.q_gpa + (uint64_t)k * Q_LEN + BP_STATS2);
    struct vcpu *v = &g.cpu[vi];
    printf("UK_STATS vcpu=%d dev=%d exits_mmio=%llu exits_hlt=%llu exits_io=%llu exits_other=%llu wakes=%llu",
           vi, k, (unsigned long long)(first ? v->exits_mmio : 0),
           (unsigned long long)(first ? v->exits_hlt : 0), (unsigned long long)(first ? v->exits_io : 0),
           (unsigned long long)(first ? v->exits_other : 0), (unsigned long long)(first ? v->wakes : 0));
    for (int i = 0; i < BP_NSTATS; i++) printf(" %s=%llu", names[i], (unsigned long long)st[i]);
    for (int i = 0; i < BP_NSTATS2; i++) printf(" %s=%llu", names2[i], (unsigned long long)st2[i]);
    putchar('\n');
  }
  for (int vi = 0; vi < g.ncpu && g.calibrate; vi++) {
    uint64_t *bp = (uint64_t *)(g.mem + g.q_gpa + (uint64_t)g.dev_lo[vi] * Q_LEN);
    printf("UK_CAL vcpu=%d kexit_cyc=%llu uexit_cyc=%llu tsc_khz=%llu\n", vi,
           (unsigned long long)bp[72], (unsigned long long)bp[73], (unsigned long long)bp[3]);
  }
  printf("UK_MEM guest_ram_kib=%llu guest_resident_kib=%llu vmm_hwm_kib=%ld anon_huge_kib=%ld code_bytes=%llu\n",
         (unsigned long long)(g.mem_size / 1024), (unsigned long long)resident_kib(),
         proc_kib("/proc/self/status", "VmHWM:"), proc_kib("/proc/self/smaps_rollup", "AnonHugePages:"),
         (unsigned long long)g.code_len);
  for (int vi = 0; vi < g.ncpu && g.is_elf; vi++) {
    const uint64_t *sm = (const uint64_t *)(g.mem + PAL_META_GPA + 4096 + (uint64_t)vi * 64);
    const uint64_t *cm = (const uint64_t *)(g.mem + PAL_META_GPA + 6144 + (uint64_t)vi * 32);
    printf("UK_HEAP vcpu=%d hwm_kib=%llu live_kib=%llu max_kib=%llu mmaps=%llu munmaps=%llu zeroed_kib=%llu"
           " cred_peak=%llu cred_final=%llu cred_waits=%llu tx_wraps=%llu\n",
           vi, (unsigned long long)(sm[1] * 4), (unsigned long long)(sm[2] * 4), (unsigned long long)(sm[7] * 4),
           (unsigned long long)sm[4], (unsigned long long)sm[5], (unsigned long long)(sm[6] * 4),
           (unsigned long long)cm[0], (unsigned long long)cm[1], (unsigned long long)cm[2], (unsigned long long)cm[3]);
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
  struct sigaction sa;
  memset(&sa, 0, sizeof(sa));
  sa.sa_handler = on_sigusr1;
  sigaction(SIGUSR1, &sa, NULL);

  uint8_t *raw = mmap(NULL, g.mem_size + 0x200000, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
  if (raw == MAP_FAILED) die("mmap guest RAM");
  g.mem = (uint8_t *)(((uintptr_t)raw + 0x1fffff) & ~(uintptr_t)0x1fffff);
  madvise(g.mem, g.mem_size, MADV_NOHUGEPAGE);
  (void)prctl(PR_SET_THP_DISABLE, 0, 0, 0, 0);
  if (!g.is_elf) (void)madvise(g.mem + SHARED_GPA_FLAT, 0x200000, MADV_HUGEPAGE);

  g.kvm = open("/dev/kvm", O_RDWR | O_CLOEXEC);
  if (g.kvm < 0) { perror("uk_vmm: open /dev/kvm"); return 77; }
  if (ioctl(g.kvm, KVM_GET_API_VERSION, 0) != KVM_API_VERSION) fail("KVM API version mismatch");
  g.vm = ioctl(g.kvm, KVM_CREATE_VM, 0);
  if (g.vm < 0) die("KVM_CREATE_VM");
  struct kvm_userspace_memory_region mr = {.slot = 0, .guest_phys_addr = 0, .memory_size = g.mem_size,
                                           .userspace_addr = (uint64_t)(uintptr_t)g.mem};
  if (ioctl(g.vm, KVM_SET_USER_MEMORY_REGION, &mr) < 0) die("KVM_SET_USER_MEMORY_REGION");
  g.t_kvm_us = now_us();
  g.run_size = ioctl(g.kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
  if (g.run_size <= 0) die("KVM_GET_VCPU_MMAP_SIZE");
  init_cpuid_template();
  for (int k = 0; k < g.nqueues; k++) g.dev[k].vhost = g.dev[k].tap = -1;
  pthread_barrier_init(&g.bar_loaded, NULL, (unsigned)g.ncpu + 1);
  pthread_barrier_init(&g.bar_pf, NULL, (unsigned)g.ncpu);
  pthread_barrier_init(&g.bar_setup, NULL, (unsigned)g.ncpu + 1);
  pthread_barrier_init(&g.bar_run, NULL, (unsigned)g.ncpu + 1);
  for (int v = 0; v < g.ncpu; v++) {
    g.cpu[v].idx = v;
    if (pthread_create(&g.cpu[v].th, NULL, vcpu_main, &g.cpu[v])) fail("pthread_create vcpu");
  }
  stage_kernel_and_pt();
  pthread_barrier_wait(&g.bar_loaded);
  setup_tap_queues();
  for (int k = 0; k < g.nqueues; k++) {
    pthread_mutex_init(&g.dev[k].lock, NULL);
    if (pthread_create(&g.dev[k].prep, NULL, prepare_main, (void *)(intptr_t)k)) fail("pthread_create prepare");
  }
  pthread_barrier_wait(&g.bar_setup);
  if (g.is_elf) finalize_elf_pal_meta();
  pthread_barrier_wait(&g.bar_run);

  sigset_t wait;
  sigemptyset(&wait);
  sigaddset(&wait, SIGTERM);
  sigaddset(&wait, SIGINT);
  int sig = 0;
  sigwait(&wait, &sig);
  atomic_store(&g.stop, 1);
  for (int v = 0; v < g.ncpu; v++) { g.cpu[v].run->immediate_exit = 1; pthread_kill(g.cpu[v].th, SIGUSR1); }
  for (int v = 0; v < g.ncpu; v++) pthread_join(g.cpu[v].th, NULL);
  pthread_mutex_lock(&g.tap_lock);
  for (int k = 0; k < g.nqueues; k++)
    if (!g.dev[k].prepared) { pthread_join(g.dev[k].prep, NULL); g.dev[k].prepared = 1; }
  pthread_mutex_unlock(&g.tap_lock);
  print_stats();
  for (int k = 0; k < g.nqueues; k++) {
    struct vdev *d = &g.dev[k];
    if (d->vhost >= 0 && d->r.configured)
      for (unsigned i = 0; i < 2; i++) { struct vhost_vring_file be = {i, -1}; (void)ioctl(d->vhost, VHOST_NET_SET_BACKEND, &be); }
    if (d->vhost >= 0) close(d->vhost);
    if (d->tap >= 0) close(d->tap);
  }
  return 0;
}
