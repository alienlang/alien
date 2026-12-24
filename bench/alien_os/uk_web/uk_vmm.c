/* bench/alien_os/uk_web/uk_vmm.c -- C boundary of the AlienOS KVM VMM; all logic is Typed Alien-S (uk_vmm_main.aln).
 * Only what Typed Alien-S cannot express yet is here: passing a function address to pthread_create and sigaction,
 * making a slice from a mapped address, taking the address of a static buffer, and CPUID on a hosted target. */
#include <cpuid.h>
#include <pthread.h>
#include <signal.h>
#include "uk_vmm_leaves.h"

/* Syscall scratch arenas and the step table: order and sizes are part of the uk_vmm_main.aln contract. */
static struct { _Alignas(64) uint8_t a[454656], b[450560], c[16384], d[4096]; } io;
static __typeof__(vmm_x_enter) *const steps[] = {
    0, vmm_x_enter, vmm_x_exit, vmm_x_boot, vmm_x_spawn, vmm_x_memory, vmm_x_meet, vmm_x_ready, vmm_x_kick,
    vmm_x_finish, vmm_x_vcreate, vmm_x_vsetup, vmm_x_vrun, vmm_x_vhost, vmm_x_tap_open, vmm_x_tap_finish,
    vmm_x_image_open, vmm_x_image_load, vmm_x_image_whole, vmm_x_vwait, vmm_x_prepare};

#define BUF(x) x, (int64_t)sizeof(x)
#define WIN(id, w) (uint8_t *)(uintptr_t)vmm_x_win(id, w), vmm_x_win(id, (w) + 1)

static void on_signal(int sig) { (void)vmm_x_signal(sig, WIN(0, 2)); }

static void *role(void *arg) {
  int64_t id = (intptr_t)arg, next = 1, r = 0;
  while (next != 0) {
    int64_t q = steps[next](BUF(io.a), BUF(io.b), BUF(io.c), BUF(io.d), (int64_t)(uintptr_t)&io, WIN(id, 0), WIN(id, 2),
                            id, r);
    next = q < 0 ? 2 : q & 255;
    if (q < 0) {
      r = q;
    } else if (q >> 8 == 1) {
      unsigned a, b, c, d, ecx1 = 0, edx7 = 0;
      __get_cpuid(1u, &a, &b, &ecx1, &d);
      __get_cpuid(0x80000007u, &a, &b, &c, &edx7);
      r = (int64_t)((uint64_t)ecx1 << 32 | edx7);
    } else if (q >> 8 == 2) {
      struct sigaction sa = {.sa_handler = on_signal};
      r = sigaction(SIGINT, &sa, NULL) | sigaction(SIGTERM, &sa, NULL) | sigaction(SIGUSR1, &sa, NULL);
    } else if (q >> 8 >= 3) {
      pthread_t th;
      r = pthread_create(&th, NULL, role, (void *)(intptr_t)((q >> 8) - 3));
    }
  }
  return NULL;
}

int main(void) { return role((void *)(intptr_t)18) != NULL; }
