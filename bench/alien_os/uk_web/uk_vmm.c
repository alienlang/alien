/* bench/alien_os/uk_web/uk_vmm.c -- Irreducible pthread/sigaction/cpuid/strerror harness for AlienOS KVM VMM.
 * Pure logic (uk_vmm_leaves.aln) and Linux syscalls, futex locks/barriers, signal mask/wait, and module-level state
 * (uk_vmm_sys.aln) live in freestanding Typed Alien-S (--alien-s --allow-syscall --allow-static-mut --verify-ir).
 * Linux UAPI struct/syscall/ioctl/futex _Static_assert pins are enforced by tests/os/run_os_uk_web_test.aln. */
#define _GNU_SOURCE
#include <cpuid.h>
#include <linux/kvm.h>
#include <pthread.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "uk_vmm_leaves.h"

enum { MAX_CPUS = 8, IO0_BYTES = 454656, IO1_BYTES = 450560, IO2_BYTES = 16384 };
enum { LOCK_TAP = 1, BAR_MEM = 0, BAR_SETUP = 2, BAR_RUN = 3 };

_Alignas(64) static uint8_t io0[IO0_BYTES];
static uint8_t io1[IO1_BYTES], io2[IO2_BYTES];
static uint8_t *g_mem;
static int64_t g_mem_sz, g_run_sz;
static struct kvm_run *g_run[MAX_CPUS];
static int g_prep_done[MAX_CPUS];
static pthread_t g_tap_th, g_elf_th, g_prep_th[MAX_CPUS], g_vcpu_th[MAX_CPUS];

#define IO0 io0, (int64_t)sizeof(io0), (int64_t)(uintptr_t)io0
#define IO1 io1, (int64_t)sizeof(io1), (int64_t)(uintptr_t)io1
#define IO2 io2, (int64_t)sizeof(io2), (int64_t)(uintptr_t)io2

__attribute__((noreturn)) static void exit_once(int c) {
  (void)vmm_g_claim_exit();
  exit(c);
}

__attribute__((noreturn)) static void fail(const char *m) {
  fprintf(stderr, "uk_vmm: %s\n", m);
  exit_once(1);
}

static int64_t chkp(int64_t r, int k) {
  if (r >= 0) return r;
  char m[96];
  int64_t e = vmm_g_err_decode(r, k, (uint8_t *)m, (int64_t)sizeof(m));
  if (e > 0) fprintf(stderr, "uk_vmm: %s: %s\n", m, strerror((int)e));
  else if (e == 0) fprintf(stderr, "uk_vmm: %s\n", m);
  exit_once(1);
}

static int64_t chk(int64_t r) { return chkp(r, -1); }
static void restore_link(void) { (void)vmm_g_restore_link(IO0); }
static void on_sigusr1(int s) { (void)s; }

static void on_stop_sig(int s) {
  (void)s;
  (void)vmm_g_request_stop();
  if (g_run[0]) g_run[0]->immediate_exit = 1;
}

static void *elf_load_main(void *arg) {
  uint8_t hdr[4096], perms[3072], meta[640];
  chk(vmm_g_elf_open(IO0, IO1, hdr, 4096, (int64_t)(uintptr_t)hdr));
  g_mem = (uint8_t *)(uintptr_t)vmm_g_info(3);
  g_mem_sz = vmm_g_info(4);
  int64_t ksz = chk(vmm_g_elf_body(IO0, io1, (int64_t)sizeof(io1), hdr, 4096, perms, 3072, meta, 640, g_mem, g_mem_sz));
  if (ksz > 0) {
    int64_t ka = vmm_g_mmap_anon(ksz);
    if ((uint64_t)ka >= (uint64_t)-4095ULL) fail("oom");
    chk(vmm_g_elf_fallback(IO0, hdr, 4096, perms, 3072, meta, 640, g_mem, g_mem_sz,
                           (uint8_t *)(uintptr_t)ka, ksz, ka));
    (void)vmm_g_munmap(ka, ksz);
  }
  return arg;
}

static void finalize_pal(void) {
  unsigned a = 0, b = 0, c = 0, d = 0, leaf1 = 0, power = 0;
  __get_cpuid(1u, &a, &b, &leaf1, &d);
  __get_cpuid(0x80000007u, &a, &b, &c, &power);
  chk(vmm_g_finalize_pal(IO0, io1, (int64_t)sizeof(io1), g_mem, g_mem_sz, (int64_t)leaf1, (int64_t)power));
}

static void *setup_tap_queues(void *arg) {
  uint8_t seq[4], tfds[32], li[48], out[32];
  int64_t link = chk(vmm_g_tap_open(IO0, io1, (int64_t)sizeof(io1), seq, 4, tfds, 32, li, 48, out, 32));
  chk(vmm_g_tap_finish(IO0, IO1, tfds, 32, link, (link == 2) ? atexit(restore_link) : 0));
  return arg;
}

static void *vhost_prepare(void *queue) {
  int k = (int)(intptr_t)queue;
  chkp(vmm_g_vhost_prepare(IO0, IO1, k), k);
  if (k == 0 && pthread_join(g_tap_th, NULL)) fail("pthread_join TAP");
  return NULL;
}

static void join_prepared(void) {
  int64_t nq = vmm_g_info(1);
  for (int k = 0; k < nq; k++) {
    if (!g_prep_done[k]) {
      if (pthread_join(g_prep_th[k], NULL)) fail("join prepare");
      g_prep_done[k] = 1;
    }
  }
}

static int vhost_start(int k) {
  chk(vmm_g_vhost_start_plan(IO0, k, 0));
  (void)vmm_g_lock(IO0, LOCK_TAP);
  join_prepared();
  int64_t n = vmm_g_vhost_start_plan(IO0, k, 1);
  (void)vmm_g_unlock(IO0, LOCK_TAP);
  if (n == -2) return -1;
  chk(n);
  chkp(vmm_g_vhost_start_run(IO0, k), k);
  return 0;
}

static void vcpu_run_loop(int idx) {
  chk(vmm_g_vcpu_enter(IO0, idx));
  uint8_t *run = (uint8_t *)g_run[idx], sb[224], vals[88];
  for (;;) {
    int64_t rc = chk(vmm_g_vcpu_step(IO0, idx, g_mem, g_mem_sz, run, g_run_sz, sb, 224, vals, 88));
    if (rc == 0) return;
    if (rc >= 100 && rc < 108) {
      int k = (int)(rc - 100);
      chk(vmm_g_mmio_done(IO0, k, g_mem, g_mem_sz, run, g_run_sz, vhost_start(k) == 0));
    } else if (rc >= 200) {
      exit_once((int)(rc - 200));
    }
  }
}

static void *vcpu_main(void *arg) {
  int idx = (int)(intptr_t)arg;
  chk(vmm_g_vcpu_create(IO0, IO1, idx));
  g_run[idx] = (struct kvm_run *)(uintptr_t)vmm_g_info(10 + idx);
  (void)vmm_g_barrier(IO0, BAR_MEM, vmm_g_info(0) + 1);
  chk(vmm_g_vcpu_setup(IO0, IO1, idx, g_mem, g_mem_sz, 1));
  chk(vmm_g_sigctl(IO0, 10 + idx));
  vcpu_run_loop(idx);
  return NULL;
}

int main(int argc, char **argv) {
  chk(vmm_g_init(IO0));
  for (int i = 1; i < argc; i += 2) {
    const char *k = argv[i], *v = argv[i + 1];
    if (!v || vmm_g_cli_opt((const uint8_t *)k, (int64_t)strlen(k), (const uint8_t *)v,
                            (int64_t)strlen(v), (int64_t)(uintptr_t)v) < 0) {
      (void)vmm_g_usage(IO0);
      return 2;
    }
  }
  int64_t cr = vmm_g_cli_finish(IO0);
  if (cr == -1) return 2;
  chk(cr);
  chk(vmm_g_sigctl(IO0, 0));
  int64_t kr = vmm_g_kvm_open(IO0);
  if (kr == -77) {
    fprintf(stderr, "uk_vmm: open /dev/kvm: %s\n", strerror((int)vmm_g_info(6)));
    return 77;
  }
  chk(kr);
  g_run_sz = vmm_g_info(5);
  int64_t ncpu = vmm_g_info(0), nq = vmm_g_info(1);
  if (pthread_create(&g_tap_th, NULL, setup_tap_queues, NULL)) fail("pthread_create TAP");
  if (pthread_create(&g_elf_th, NULL, elf_load_main, NULL)) fail("pthread_create ELF");
  for (int k = 0; k < nq; k++)
    if (pthread_create(&g_prep_th[k], NULL, vhost_prepare, (void *)(intptr_t)k)) fail("pthread_create prepare");
  chk(vmm_g_init_cpuid(IO0, io1, (int64_t)sizeof(io1)));
  struct sigaction sa = {0};
  int single = (ncpu == 1 && nq == 1);
  if (single) {
    sa.sa_handler = on_stop_sig;
    sigaction(SIGTERM, &sa, NULL);
    sigaction(SIGINT, &sa, NULL);
    chk(vmm_g_vcpu_create(IO0, IO1, 0));
    g_run[0] = (struct kvm_run *)(uintptr_t)vmm_g_info(10);
  } else {
    sa.sa_handler = on_sigusr1;
    sigaction(SIGUSR1, &sa, NULL);
    for (int v = 0; v < ncpu; v++)
      if (pthread_create(&g_vcpu_th[v], NULL, vcpu_main, (void *)(intptr_t)v)) fail("pthread_create vcpu");
  }
  if (pthread_join(g_elf_th, NULL)) fail("pthread_join ELF");
  chk(vmm_g_set_mem_region(IO0));
  if (single) {
    chk(vmm_g_vcpu_setup(IO0, IO1, 0, g_mem, g_mem_sz, 0));
    if (vmm_g_info(2)) finalize_pal();
    chk(vmm_g_sigctl(IO0, 1));
    vcpu_run_loop(0);
  } else {
    (void)vmm_g_barrier(IO0, BAR_MEM, ncpu + 1);
    (void)vmm_g_barrier(IO0, BAR_SETUP, ncpu + 1);
    if (vmm_g_info(2)) finalize_pal();
    (void)vmm_g_barrier(IO0, BAR_RUN, ncpu + 1);
    chk(vmm_g_sigctl(IO0, 2));
    (void)vmm_g_request_stop();
    for (int v = 0; v < ncpu; v++) {
      g_run[v]->immediate_exit = 1;
      pthread_kill(g_vcpu_th[v], SIGUSR1);
    }
    for (int v = 0; v < ncpu; v++) pthread_join(g_vcpu_th[v], NULL);
  }
  (void)vmm_g_lock(IO0, LOCK_TAP);
  join_prepared();
  (void)vmm_g_unlock(IO0, LOCK_TAP);
  uint8_t sc[392], fb[1152];
  chk(vmm_g_finish(IO0, IO1, IO2, sc, (int64_t)sizeof(sc), fb, (int64_t)sizeof(fb), g_mem, g_mem_sz));
  return 0;
}
