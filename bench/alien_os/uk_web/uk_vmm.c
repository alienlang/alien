/* bench/alien_os/uk_web/uk_vmm.c -- Thin pthread/signal/libc boundary for AlienOS KVM + vhost-net VMM.
 * Pure logic (uk_vmm_leaves.aln) and raw Linux syscalls (uk_vmm_sys.aln) live in freestanding Typed Alien-S
 * (--alien-s --allow-syscall, zero libc, zero GC, verified --strict-unpriv).
 * Retains only pthread_*, sigaction/sigwait, atexit, malloc, __get_cpuid, and fprintf/strerror (pending S3-1/S3-2). */
#define _GNU_SOURCE
#include <cpuid.h>
#include <errno.h>
#include <linux/bpf.h>
#include <linux/if.h>
#include <linux/if_tun.h>
#include <linux/kvm.h>
#include <linux/netlink.h>
#include <linux/rtnetlink.h>
#include <linux/sockios.h>
#include <linux/vhost.h>
#include <poll.h>
#include <pthread.h>
#include <signal.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/un.h>
#include <time.h>
#include "uk_vmm_leaves.h"

enum { MAX_CPUS = 8, CLI_BYTES = 608, FD_VHOST = 1, FD_TAP = 2, FD_N = 8, C_NUM = 7 };
struct vdev_regs { uint32_t status, dfsel, gfsel, qsel, configured, pad; uint64_t gfeat, q[8]; };
struct rtnl_link_info {
  uint32_t ifidx, flags, is_tun, have_numq, numq, have_disq, disq; char canon[IFNAMSIZ]; uint32_t pad;
};
struct vdev { struct vdev_regs r; int prepared; pthread_t prep; pthread_mutex_t lock; };
struct vcpu {
  int fd, idx; struct kvm_run *run; pthread_t th;
  uint64_t vstate[12]; /* ctr[0..7), lazy[7..10), run_addr@10, scr_addr@11 */
  int64_t created_ns, create_ns, run_tsc;
};
_Static_assert(sizeof(struct vdev_regs) == 96 && offsetof(struct vdev_regs, q) == 32 &&
               sizeof(struct rtnl_link_info) == 48 && offsetof(struct rtnl_link_info, canon) == 28 &&
               sizeof(struct kvm_userspace_memory_region) == 32 && offsetof(struct kvm_cpuid2, entries) == 8 &&
               sizeof(struct kvm_cpuid_entry2) == 40 && sizeof(struct kvm_sregs) == 312 &&
               sizeof(struct kvm_regs) == 144 && sizeof(struct kvm_xcrs) == 392 && sizeof(struct kvm_fpu) == 416 &&
               offsetof(struct kvm_fpu, fcw) == 128 && offsetof(struct kvm_fpu, mxcsr) == 408 &&
               offsetof(struct kvm_run, exit_reason) == 8 && offsetof(struct kvm_run, mmio.phys_addr) == 32 &&
               offsetof(struct kvm_run, mmio.data) == 40 && offsetof(struct kvm_run, mmio.len) == 48 &&
               offsetof(struct kvm_run, mmio.is_write) == 52 && offsetof(struct kvm_run, io.direction) == 32 &&
               offsetof(struct kvm_run, io.size) == 33 && offsetof(struct kvm_run, io.port) == 34 &&
               offsetof(struct kvm_run, io.count) == 36 && offsetof(struct kvm_run, io.data_offset) == 40 &&
               sizeof(struct stat) == 144 && offsetof(struct stat, st_mode) == 24 &&
               offsetof(struct stat, st_size) == 48 && sizeof(struct msghdr) == 56 &&
               offsetof(struct msghdr, msg_iov) == 16 && offsetof(struct msghdr, msg_flags) == 48 &&
               sizeof(struct pollfd) == 8 && sizeof(struct ifreq) == 40 && offsetof(struct ifreq, ifr_flags) == 16 &&
               sizeof(union bpf_attr) >= 40 && sizeof(struct sockaddr_un) == 110 && sizeof(struct sockaddr_nl) == 12 &&
               sizeof(cpu_set_t) == 128 && sizeof(sigset_t) == 128,
               "Linux UAPI struct layouts must match uk_vmm_leaves.aln / uk_vmm_sys.aln");
_Static_assert(SYS_read == 0 && SYS_write == 1 && SYS_close == 3 && SYS_fstat == 5 && SYS_poll == 7 &&
               SYS_mmap == 9 && SYS_munmap == 11 && SYS_ioctl == 16 && SYS_pread64 == 17 && SYS_sched_yield == 24 &&
               SYS_mincore == 27 && SYS_madvise == 28 && __NR_pause == 34 && SYS_socket == 41 && SYS_sendto == 44 &&
               SYS_recvmsg == 47 && SYS_bind == 49 && SYS_fcntl == 72 && SYS_getppid == 110 && SYS_prctl == 157 &&
               SYS_sched_setaffinity == 203 && SYS_sched_getaffinity == 204 && SYS_clock_gettime == 228 &&
               SYS_openat == 257 && SYS_eventfd2 == 290 && SYS_getrandom == 318 && SYS_bpf == 321 &&
               KVM_API_VERSION == 12 && KVM_GET_API_VERSION == 0xae00 && KVM_CREATE_VM == 0xae01 &&
               KVM_CHECK_EXTENSION == 0xae03 && KVM_GET_VCPU_MMAP_SIZE == 0xae04 && KVM_CREATE_VCPU == 0xae41 &&
               KVM_RUN == 0xae80 && KVM_SET_USER_MEMORY_REGION == 0x4020ae46 && KVM_GET_SUPPORTED_CPUID == 0xc008ae05 &&
               KVM_GET_SREGS == 0x8138ae83 && KVM_SET_SREGS == 0x4138ae84 && KVM_GET_REGS == 0x8090ae81 &&
               KVM_SET_REGS == 0x4090ae82 && KVM_SET_CPUID2 == 0x4008ae90 && KVM_GET_XCRS == 0x8188aea6 &&
               KVM_SET_XCRS == 0x4188aea7 && KVM_SET_FPU == 0x41a0ae8d && KVM_GET_MSRS == 0xc008ae88 &&
               KVM_GET_TSC_KHZ == 0xaea3 && KVM_IOEVENTFD == 0x4040ae79 && KVM_CAP_XCRS == 56 &&
               KVM_CAP_GET_TSC_KHZ == 61 && KVM_CAP_CHECK_EXTENSION_VM == 105 &&
               VHOST_GET_FEATURES == 0x8008af00 && VHOST_SET_FEATURES == 0x4008af00 && VHOST_SET_OWNER == 0xaf01 &&
               VHOST_SET_MEM_TABLE == 0x4008af03 && VHOST_SET_VRING_NUM == 0x4008af10 &&
               VHOST_SET_VRING_ADDR == 0x4028af11 && VHOST_SET_VRING_BASE == 0x4008af12 &&
               VHOST_SET_VRING_KICK == 0x4008af20 && VHOST_SET_VRING_CALL == 0x4008af21 &&
               VHOST_SET_VRING_BUSYLOOP_TIMEOUT == 0x4008af23 && VHOST_NET_SET_BACKEND == 0x4008af30 &&
               TUNSETIFF == 0x400454ca && TUNGETIFF == 0x800454d2 && TUNSETVNETHDRSZ == 0x400454d8 &&
               TUNSETOFFLOAD == 0x400454d0 && TUNSETSTEERINGEBPF == 0x800454e0 && TUN_F_CSUM == 1 &&
               SIOCGIFINDEX == 0x8933 && RTM_NEWLINK == 16 && RTM_GETLINK == 18 && IFLA_ALT_IFNAME == 53 &&
               MSG_TRUNC == 0x20 && PR_SET_THP_DISABLE == 41 && BPF_MAP_CREATE == 0 && BPF_PROG_LOAD == 5 &&
               KVM_EXIT_IO == 2 && KVM_EXIT_HLT == 5 && KVM_EXIT_MMIO == 6 && KVM_EXIT_SHUTDOWN == 8 &&
               KVM_EXIT_FAIL_ENTRY == 9 && KVM_EXIT_INTR == 10 && KVM_EXIT_INTERNAL_ERROR == 17 &&
               EINTR == 4 && EIO == 5 && E2BIG == 7 && EBADF == 9 && EAGAIN == 11 && ENODEV == 19 && EINVAL == 22 &&
               EMSGSIZE == 90 && EADDRINUSE == 98 && ETIMEDOUT == 110,
               "Linux syscall/ioctl/errno constants must match uk_vmm_leaves.aln / uk_vmm_sys.aln");
#ifdef MADV_POPULATE_WRITE
_Static_assert(MADV_POPULATE_WRITE == 23, "MADV_POPULATE_WRITE must match uk_vmm_sys.aln");
#endif
#ifdef KVM_PRE_FAULT_MEMORY
_Static_assert(KVM_PRE_FAULT_MEMORY == 0xc040aed5 && KVM_CAP_PRE_FAULT_MEMORY == 236,
               "KVM_PRE_FAULT_MEMORY must match uk_vmm_sys.aln");
#endif

static struct {
  int64_t seen, entry_off, have_entry, ncpu, nqueues, ip_le, mode, port, busyloop_us, calibrate, idle_ms, mac_last;
  int64_t offload, spin_us, steer_rr, app_mode, simd_mode, prefault, npin, nvpin, pin[MAX_CPUS], vpin[MAX_CPUS];
  int64_t dev_lo[MAX_CPUS], dev_hi[MAX_CPUS], dev_owner[MAX_CPUS], kick[MAX_CPUS], busyloop[MAX_CPUS];
  int kvm, vm, is_elf, link_held, need_up, devices_live, tap_ifidx, rtnl_sock, claim_fd;
  int64_t tap_off;
  struct { uint32_t stop, can_prefault; uint64_t q_gpa, mem_addr; } fl;
  uint32_t rtnl_seq, dev_meta[MAX_CPUS * FD_N + MAX_CPUS];
  struct kvm_userspace_memory_region region;
  atomic_int mem_ready;
  pthread_mutex_t tap_lock, rtnl_lock, link_lock, mem_lock;
  pthread_cond_t mem_cv;
  pthread_t tap_th, elf_th;
  pthread_barrier_t bar_mem, bar_pf, bar_setup, bar_run;
  uint8_t *mem, elf_perms[3072];
  uint64_t elf_meta[80], mem_size, cpu_plan, wall_boot_ns, pf_boot[2], lay[7];
  int64_t tsc[MAX_CPUS][4], t0_ns, t_kvm_ns, elf_load_ns, kvm_vm_ns, prefault_ns;
  int64_t t_vhost_ns[MAX_CPUS], t_vhost_join_ns[MAX_CPUS];
  long run_size;
  const char *kernel, *tap;
  struct vdev dev[MAX_CPUS];
  struct vcpu cpu[MAX_CPUS];
} g = {.tap_off = -1, .rtnl_sock = -1, .claim_fd = -1, .tap_lock = PTHREAD_MUTEX_INITIALIZER,
       .rtnl_lock = PTHREAD_MUTEX_INITIALIZER, .link_lock = PTHREAD_MUTEX_INITIALIZER,
       .mem_lock = PTHREAD_MUTEX_INITIALIZER, .mem_cv = PTHREAD_COND_INITIALIZER,
       .dev = {[0 ... MAX_CPUS - 1] = {.lock = PTHREAD_MUTEX_INITIALIZER}}};
static uint64_t cpuid_base[1 + 4096 * 5], cpuid_fb[1 + 4096 * 5];
_Static_assert(offsetof(__typeof__(g), busyloop) + sizeof(g.busyloop) == CLI_BYTES &&
               sizeof(g.fl) == 24 && sizeof(g.dev_meta) == 288, "g layout must match uk_vmm_sys.aln");
#define CLI ((const uint8_t *)&g), CLI_BYTES
#define ADDR(p) ((int64_t)(uintptr_t)(p))
#define IN(o) (const uint8_t *)&(o), (int64_t)sizeof(o)
#define OUT(o) (uint8_t *)&(o), (int64_t)sizeof(o)
#define BUF(o) (uint8_t *)&(o), (int64_t)sizeof(o), ADDR(&(o))
#define DFDS(k) (uint8_t *)&g.dev_meta[(k) * FD_N], 32

static atomic_int dying;
__attribute__((noreturn)) static void exit_once(int c) {
  if (atomic_exchange(&dying, 1)) for (;;) (void)vmm_sys_pause();
  exit(c);
}
__attribute__((noreturn)) static void die_e(const char *w, int e) {
  fprintf(stderr, "uk_vmm: %s: %s\n", w, strerror(e)); exit_once(1);
}
__attribute__((noreturn)) static void fail(const char *m) { fprintf(stderr, "uk_vmm: %s\n", m); exit_once(1); }
static int64_t chk(int64_t r) {
  if (r >= 0) return r;
  if (r == -2) exit_once(1);
  uint64_t c = (uint64_t)-r; int e = (int)(c & 4095); char m[96];
  int64_t n = vmm_sys_err_msg((int64_t)(c >> 12), (uint8_t *)m, (int64_t)sizeof(m) - 1);
  m[n > 0 ? n : 0] = '\0';
  if (e) die_e(m, e); else fail(m);
}
static int64_t clk_ns(int clk) {
  uint64_t ts[2]; int64_t r = vmm_sys_clk_ns(clk, ts); if (r < 0) die_e("clock_gettime", (int)-r); return r;
}
static int64_t now_ns(void) { return clk_ns(CLOCK_MONOTONIC) - g.t0_ns; }
__attribute__((noreturn)) static void usage(void) {
  uint8_t t[1024]; int64_t n = vmm_cli_usage(OUT(t)); if (n > 0) (void)vmm_sys_write_all(2, BUF(t), n); exit(2);
}

static void *elf_load_main(void *arg) {
  int64_t t0 = now_ns(); uint8_t hdr[4096], st[144], tbuf[16384]; uint64_t out[4];
  chk(vmm_sys_open_mmap_kernel(ADDR(g.kernel), CLI, OUT(g.lay), BUF(hdr), BUF(st), OUT(out)));
  size_t sz = (size_t)out[1]; g.is_elf = (int)g.lay[0]; g.fl.q_gpa = g.lay[3]; g.fl.mem_addr = out[2];
  g.mem = (uint8_t *)(uintptr_t)out[2]; g.mem_size = out[3];
  uint64_t info[4] = {out[0], sz, out[2], (uint64_t)ADDR(tbuf)};
  if (chk(vmm_sys_load_image_body(IN(info), g.mem, (int64_t)g.mem_size, IN(hdr), OUT(g.lay),
                                  OUT(g.elf_perms), OUT(g.elf_meta), OUT(g.region), OUT(tbuf))) > 0) {
    size_t ksz = sz < 96 ? 96 : sz; uint8_t *kb = malloc(ksz); if (!kb) fail("oom");
    info[3] = (uint64_t)ADDR(kb);
    chk(vmm_sys_load_elf_fallback(IN(info), g.mem, (int64_t)g.mem_size, IN(hdr), kb, (int64_t)ksz,
                                  OUT(g.lay), OUT(g.elf_perms), OUT(g.elf_meta), OUT(g.region)));
    free(kb);
  }
  g.elf_load_ns = now_ns() - t0; return arg;
}
static void finalize_elf_pal_meta(void) {
  unsigned a, b, c, d, leaf1 = 0, power = 0; uint8_t seeds[256];
  __get_cpuid(1u, &a, &b, &leaf1, &d); __get_cpuid(0x80000007u, &a, &b, &c, &power);
  uint64_t cfg[6] = {g.elf_meta[1], g.wall_boot_ns, (uint64_t)g.nqueues, g.cpu_plan >> 16, leaf1, power};
  chk(vmm_sys_finalize_pal(g.kvm, g.mem, (int64_t)g.mem_size, ADDR(g.mem), (int64_t)g.fl.q_gpa,
                           (const uint8_t *)g.tsc, 32 * g.ncpu, IN(cfg), BUF(seeds)));
}
static int tap_link_try(int up) {
  if (g.rtnl_sock < 0 || g.tap_ifidx <= 0 || pthread_mutex_lock(&g.rtnl_lock) != 0) return -1;
  static uint8_t rscr[16544];
  int rc = (int)vmm_sys_tap_link(g.rtnl_sock, OUT(g.rtnl_seq), g.tap_ifidx, up, BUF(rscr));
  pthread_mutex_unlock(&g.rtnl_lock); return rc;
}
static void restore_link(void) { if (!pthread_mutex_lock(&g.link_lock) && g.link_held) (void)tap_link_try(1); }

static void *setup_tap_queues(void *arg) {
  static uint8_t rscr[16800], dbuf[65536 + 64]; uint8_t attr[152], prog[568];
  struct rtnl_link_info li; int32_t tfds[MAX_CPUS] = {-1, -1, -1, -1, -1, -1, -1, -1};
  uint64_t out[4] = {0, 0, 0, (uint64_t)ADDR("/dev/net/tun")};
  int64_t link = chk(vmm_sys_tap_open_and_attach((const uint8_t *)g.tap, (int64_t)strlen(g.tap), g.nqueues,
                                                 OUT(g.rtnl_seq), OUT(tfds), OUT(li), BUF(rscr), OUT(out)));
  g.rtnl_sock = (int)out[0]; g.tap_ifidx = (int)out[1]; g.claim_fd = (int)out[2];
  int bad = 0; pthread_mutex_lock(&g.link_lock);
  if (link == 2 && !(bad = atexit(restore_link))) { g.link_held = 1; bad = tap_link_try(0); }
  g.need_up = link != 0; pthread_mutex_unlock(&g.link_lock);
  if (bad) { vmm_sys_close_fds(OUT(tfds), g.nqueues); fail("atexit / RTM_NEWLINK (TAP link down)"); }
  for (int k = 0; k < g.nqueues; k++) g.dev_meta[k * FD_N + FD_TAP] = (uint32_t)tfds[k];
  chk(vmm_sys_tap_finish(IN(tfds), g.nqueues, g.steer_rr, ADDR(dbuf), sizeof(dbuf), BUF(attr), BUF(prog)));
  return arg;
}

static void plan_ok(const uint64_t *plan, int64_t rc, int64_t op) {
  if (rc >= 0) return;
  if (op < 0) fail("vmm_plan failed");
  die_e((const char *)(plan + op * 8 + 3), (int)-rc);
}
static void *vhost_prepare(void *queue) {
  int k = (int)(intptr_t)queue; uint64_t arg[40], plan[8 * 11], err_op = 0; uint8_t orig[128], scr[136];
  chk(vmm_sys_vhost_open_prep(ADDR("/dev/vhost-net"), g.nvpin ? g.vpin[k] : -1, g.calibrate,
                              DFDS(k), BUF(orig), BUF(scr)));
  if (!atomic_load_explicit(&g.mem_ready, memory_order_acquire)) {
    pthread_mutex_lock(&g.mem_lock);
    while (!atomic_load_explicit(&g.mem_ready, memory_order_relaxed)) pthread_cond_wait(&g.mem_cv, &g.mem_lock);
    pthread_mutex_unlock(&g.mem_lock);
  }
  int64_t pr = vmm_sys_vhost_apply_prepare(g.vm, CLI, DFDS(k), k, (int64_t)g.fl.q_gpa, ADDR(g.mem),
                                           OUT(plan), BUF(arg), OUT(err_op));
  plan_ok(plan, pr, (int64_t)err_op);
  if (k == 0 && pthread_join(g.tap_th, NULL)) fail("pthread_join TAP");
  return NULL;
}
static void join_prepared(void) {
  for (int k = 0; k < g.nqueues; k++)
    if (!g.dev[k].prepared) { if (pthread_join(g.dev[k].prep, NULL)) fail("join prepare"); g.dev[k].prepared = 1; }
}
static int vhost_start(int k) {
  struct vdev *d = &g.dev[k]; uint64_t arg[16], plan[8 * 8], err_op = 0; int64_t tj0 = now_ns();
  pthread_mutex_lock(&g.tap_lock); join_prepared(); g.t_vhost_join_ns[k] = now_ns() - tj0;
  int64_t n = vmm_sys_vhost_start_plan(OUT(plan), BUF(arg), CLI, IN(d->r), DFDS(k),
                                       k, (int64_t)g.fl.q_gpa, ADDR(g.mem), OUT(g.tap_off));
  pthread_mutex_unlock(&g.tap_lock);
  if (n == -2) return -1;
  chk(n);
  int64_t rr = vmm_sys_run_plan(g.vm, DFDS(k), IN(plan), n, OUT(err_op));
  plan_ok(plan, rr, (int64_t)err_op);
  __atomic_store_n(&d->r.configured, 1, __ATOMIC_RELEASE);
  __atomic_store_n(&g.dev_meta[MAX_CPUS * FD_N + k], 1, __ATOMIC_RELEASE);
  g.t_vhost_ns[k] = now_ns();
  pthread_mutex_lock(&g.tap_lock);
  if (++g.devices_live == g.nqueues) {
    pthread_mutex_lock(&g.link_lock);
    int bad = g.need_up && tap_link_try(1); if (!bad) g.link_held = g.need_up = 0;
    pthread_mutex_unlock(&g.link_lock);
    if (bad) fail("RTM_NEWLINK (TAP link up)");
  }
  pthread_mutex_unlock(&g.tap_lock); return 0;
}
static void vcpu_create_early(struct vcpu *v) {
  int64_t t0 = now_ns(); uint8_t orig[128], scr[1120]; uint64_t out[3];
  chk(vmm_sys_vcpu_create_early(g.vm, v->idx, g.run_size, g.npin ? g.pin[v->idx] : -1, (int64_t)g.cpu_plan,
                                ADDR(cpuid_base), ADDR(cpuid_fb), BUF(orig), BUF(scr), OUT(out)));
  v->fd = (int)out[0]; v->run = (struct kvm_run *)(uintptr_t)out[1];
  g.tsc[v->idx][0] = (int64_t)out[2]; v->create_ns = now_ns() - t0;
}
static void vcpu_boot_regs(struct vcpu *v) {
  int64_t t0 = now_ns(); uint64_t reg[18], seed[MAX_CPUS]; reg[0] = (uint64_t)ADDR(reg); reg[1] = (uint64_t)ADDR(seed);
  chk(vmm_sys_vcpu_boot_regs(v->fd, v->idx | (g.tsc[v->idx][0] << 8), g.mem, (int64_t)g.mem_size, CLI,
                             IN(g.lay), IN(g.elf_meta), (uint8_t *)&v->vstate[7], 24, OUT(reg), OUT(seed)));
  v->create_ns += now_ns() - t0; v->created_ns = now_ns();
}
static void vcpu_prefault_boot(struct vcpu *v) {
  if (!g.prefault) return;
  uint8_t pscr[2176];
  chk(vmm_sys_prefault_boot(v->fd, v->idx, g.mem, (int64_t)g.mem_size, ADDR(g.mem), IN(g.elf_meta),
                            IN(g.lay), OUT(g.pf_boot), OUT(g.fl.can_prefault), BUF(pscr)));
}

static void vcpu_run_loop(struct vcpu *v) {
  uint64_t msr[3]; uint8_t scr[384], line[1024], vals[88];
  int64_t tr = vmm_sys_vcpu_tsc(v->fd, BUF(msr));
  if (tr < 0) die_e("KVM_GET_MSRS(IA32_TSC)", (int)-tr);
  v->run_tsc = (int64_t)msr[2]; v->vstate[10] = (uint64_t)ADDR(v->run); v->vstate[11] = (uint64_t)ADDR(scr);
  int64_t vinfo = (int64_t)(uint32_t)v->fd | ((int64_t)v->idx << 32) | ((int64_t)g.is_elf << 40);
  for (;;) {
    int64_t rc = chk(vmm_sys_vcpu_run_until(vinfo, (uint8_t *)v->run, g.run_size, g.mem, (int64_t)g.mem_size, CLI,
                                            IN(g.dev_meta), OUT(v->vstate), OUT(g.fl), OUT(scr)));
    if (rc == 0) return;
    if (rc >= 100 && rc < 108) {
      int k = (int)(rc - 100); struct vdev *d = &g.dev[k]; struct kvm_run *r = v->run;
      uint8_t *bp = g.mem + g.fl.q_gpa + ((uint64_t)k << 23);
      pthread_mutex_lock(&d->lock);
      int64_t act = vmm_mmio_exit(OUT(d->r), bp, 4096, OUT(r->mmio.data), (int64_t)r->mmio.phys_addr,
                                  r->mmio.is_write, CLI, -1);
      if (act < 0) fail("guest reset a live device (unsupported)");
      if (act == 1) vmm_mmio_exit(OUT(d->r), bp, 4096, OUT(r->mmio.data), (int64_t)r->mmio.phys_addr,
                                  1, CLI, vhost_start(k) == 0);
      pthread_mutex_unlock(&d->lock);
    } else if (rc == 2 || rc == 3) {
      int64_t s[] = {v->idx, now_ns(), g.t_kvm_ns, v->created_ns, g.elf_load_ns, g.kvm_vm_ns, v->create_ns,
                     v->run_tsc, (int64_t)g.pf_boot[0], (int64_t)g.pf_boot[1], g.prefault_ns, g.tsc[v->idx][0]};
      chk(vmm_sys_emit_boot_report(BUF(line), CLI, g.mem, (int64_t)g.mem_size, (int64_t)g.fl.q_gpa | (rc == 3),
                                   IN(s), IN(g.t_vhost_ns), IN(g.t_vhost_join_ns), OUT(vals)));
    } else if (rc >= 200) exit_once((int)(rc - 200));
  }
}

static void *vcpu_main(void *arg) {
  struct vcpu *v = arg; uint8_t scr[88]; vcpu_create_early(v);
  pthread_barrier_wait(&g.bar_mem); vcpu_boot_regs(v); pthread_barrier_wait(&g.bar_pf);
  int64_t pf_t0 = !v->idx ? now_ns() : 0; vcpu_prefault_boot(v); pthread_barrier_wait(&g.bar_pf);
  if (!v->idx && g.prefault) g.prefault_ns = now_ns() - pf_t0;
  if (g.is_elf)
    chk(vmm_sys_sample_vcpu_tsc(v->fd, v->idx, (uint8_t *)g.tsc[v->idx], 32, OUT(g.wall_boot_ns), BUF(scr)));
  pthread_barrier_wait(&g.bar_setup); pthread_barrier_wait(&g.bar_run);
  sigset_t un; vmm_sigset(OUT(un), 1LL << (SIGUSR1 - 1)); pthread_sigmask(SIG_UNBLOCK, &un, NULL);
  vcpu_run_loop(v); return NULL;
}

static void on_sigusr1(int s) { (void)s; }
static void on_stop_sig(int s) {
  (void)s; __atomic_store_n(&g.fl.stop, 1, __ATOMIC_RELEASE); if (g.cpu[0].run) g.cpu[0].run->immediate_exit = 1;
}

int main(int argc, char **argv) {
  for (int k = 0; k < MAX_CPUS; k++) g.dev_meta[k * FD_N + FD_VHOST] = g.dev_meta[k * FD_N + FD_TAP] = (uint32_t)-1;
  g.t0_ns = clk_ns(CLOCK_MONOTONIC);
  for (int i = 1; i < argc; i += 2) {
    const char *k = argv[i], *v = argv[i + 1];
    int64_t r = v ? vmm_cli_opt((const uint8_t *)k, (int64_t)strlen(k), (const uint8_t *)v, (int64_t)strlen(v),
                                (uint8_t *)&g, CLI_BYTES) : -1;
    if (r < 0) usage();
    if (r == 1) g.kernel = v; else if (r == 2) g.tap = v;
  }
  if (vmm_cli_finish((uint8_t *)&g, CLI_BYTES) != 0) usage();
  if (g.calibrate) {
    uint64_t ts[2]; int64_t el = vmm_sys_cal_getppid(ts, 200000);
    if (el < 0) die_e("clock_gettime", (int)-el);
    printf("UK_HOST syscall_ns=%.1f\n", (double)el / 200000.0); fflush(stdout);
  }
  sigset_t block; vmm_sigset(OUT(block), 1LL << (SIGTERM - 1) | 1LL << (SIGINT - 1) | 1LL << (SIGUSR1 - 1));
  if (pthread_sigmask(SIG_BLOCK, &block, NULL)) fail("pthread_sigmask");
  uint64_t ko[4]; int64_t vm_t0 = now_ns(), kr = vmm_sys_kvm_open_vm(ADDR("/dev/kvm"), g.prefault, OUT(ko));
  if (kr == -77) { fprintf(stderr, "uk_vmm: open /dev/kvm: %s\n", strerror((int)ko[3])); return 77; }
  chk(kr); g.kvm = (int)ko[0]; g.vm = (int)ko[1]; g.run_size = (long)ko[2];
  __atomic_store_n(&g.fl.can_prefault, (uint32_t)ko[3], __ATOMIC_RELAXED);
  if (pthread_create(&g.tap_th, NULL, setup_tap_queues, NULL)) fail("pthread_create TAP");
  if (pthread_create(&g.elf_th, NULL, elf_load_main, NULL)) fail("pthread_create ELF");
  for (int k = 0; k < g.nqueues; k++)
    if (pthread_create(&g.dev[k].prep, NULL, vhost_prepare, (void *)(intptr_t)k)) fail("pthread_create prepare");
  g.cpu_plan = (uint64_t)chk(vmm_sys_init_cpuid(g.kvm, BUF(cpuid_base), OUT(cpuid_fb), g.simd_mode));
  g.kvm_vm_ns = now_ns() - vm_t0;
  struct sigaction sa = {0}; int single = (g.ncpu == 1 && g.nqueues == 1);
  if (single) {
    sa.sa_handler = on_stop_sig; sigaction(SIGTERM, &sa, NULL); sigaction(SIGINT, &sa, NULL);
    g.cpu[0].idx = 0; vcpu_create_early(&g.cpu[0]);
  } else {
    sa.sa_handler = on_sigusr1; sigaction(SIGUSR1, &sa, NULL);
    pthread_barrier_init(&g.bar_mem, NULL, (unsigned)g.ncpu + 1);
    pthread_barrier_init(&g.bar_pf, NULL, (unsigned)g.ncpu);
    pthread_barrier_init(&g.bar_setup, NULL, (unsigned)g.ncpu + 1);
    pthread_barrier_init(&g.bar_run, NULL, (unsigned)g.ncpu + 1);
    for (int v = 0; v < g.ncpu; v++) {
      g.cpu[v].idx = v;
      if (pthread_create(&g.cpu[v].th, NULL, vcpu_main, &g.cpu[v])) fail("pthread_create vcpu");
    }
  }
  if (pthread_join(g.elf_th, NULL)) fail("pthread_join ELF");
  int64_t ms_t0 = now_ns(), mr = vmm_sys_ioctl(g.vm, KVM_SET_USER_MEMORY_REGION, ADDR(&g.region));
  if (mr < 0) die_e("KVM_SET_USER_MEMORY_REGION", (int)-mr);
  g.t_kvm_ns = now_ns(); g.kvm_vm_ns += g.t_kvm_ns - ms_t0;
  pthread_mutex_lock(&g.mem_lock); atomic_store_explicit(&g.mem_ready, 1, memory_order_release);
  pthread_cond_broadcast(&g.mem_cv); pthread_mutex_unlock(&g.mem_lock);
  if (single) {
    vcpu_boot_regs(&g.cpu[0]);
    int64_t pf_t0 = now_ns(); vcpu_prefault_boot(&g.cpu[0]); if (g.prefault) g.prefault_ns = now_ns() - pf_t0;
    uint8_t scr[88];
    if (g.is_elf) {
      chk(vmm_sys_sample_vcpu_tsc(g.cpu[0].fd, 0, (uint8_t *)g.tsc[0], 32, OUT(g.wall_boot_ns), BUF(scr)));
      finalize_elf_pal_meta();
    }
    pthread_sigmask(SIG_UNBLOCK, &block, NULL); vcpu_run_loop(&g.cpu[0]);
  } else {
    pthread_barrier_wait(&g.bar_mem); pthread_barrier_wait(&g.bar_setup);
    if (g.is_elf) finalize_elf_pal_meta();
    pthread_barrier_wait(&g.bar_run);
    int sig = 0; sigdelset(&block, SIGUSR1); sigwait(&block, &sig);
    __atomic_store_n(&g.fl.stop, 1, __ATOMIC_RELEASE);
    for (int v = 0; v < g.ncpu; v++) { g.cpu[v].run->immediate_exit = 1; pthread_kill(g.cpu[v].th, SIGUSR1); }
    for (int v = 0; v < g.ncpu; v++) pthread_join(g.cpu[v].th, NULL);
  }
  pthread_mutex_lock(&g.tap_lock); join_prepared(); pthread_mutex_unlock(&g.tap_lock);
  static uint8_t out[32768], pbuf[16384]; size_t pages = g.mem_size / 4096; uint8_t *res = malloc(pages);
  uint64_t sc[49] = {(uint64_t)ADDR(out), (uint64_t)ADDR(pbuf), (uint64_t)ADDR("/proc/self/status"),
                     (uint64_t)ADDR("/proc/self/smaps_rollup"), (uint64_t)ADDR(g.mem), (uint64_t)ADDR(res)};
  uint64_t counters[MAX_CPUS][C_NUM] = {0}; uint32_t td[2];
  for (int i = 0; i < g.ncpu; i++) memcpy(counters[i], g.cpu[i].vstate, sizeof(counters[i]));
  chk(vmm_sys_print_stats(OUT(out), OUT(pbuf), OUT(sc), CLI, g.mem, (int64_t)g.mem_size,
                          res, res ? (int64_t)pages : 0, IN(g.lay), IN(counters)));
  free(res);
  (void)vmm_sys_vhost_teardown_all(OUT(g.dev_meta), g.nqueues, BUF(td));
  return 0;
}
