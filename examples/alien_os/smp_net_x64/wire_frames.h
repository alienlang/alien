/* Thin host-side Ethernet/ARP/IPv4/UDP frame builder header for the standalone C leaf-regression
 * probe in tests/run_os_smp_net_test.aln. Frame construction and checksums run in dual-arch
 * --strict-unpriv Typed Alien-S (vmm_vnet_leaves.aln -> smp-host-vmm.bin). */
#ifndef WIRE_FRAMES_H
#define WIRE_FRAMES_H

#include <fcntl.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#include "smp_net.h"

static const uint8_t w_guest_ip[4] = {GUEST_IP_BYTES};
static uint16_t w_ip_id __attribute__((unused));
enum { WF_BCAST = 32 };
extern ssize_t readlink(const char *, char *, size_t);

/* Map sibling <work>/smp-host-vmm.bin once (fail-closed) and return jump-table slot idx. */
static inline uintptr_t wf_vmm_fn(unsigned idx) {
  static const uint8_t *base;
  if (!base) {
    char p[4096], *sl = NULL;
    ssize_t n = readlink("/proc/self/exe", p, sizeof p - 24u);
    if (n > 0 && (size_t)n < sizeof p - 24u) {
      p[n] = '\0';
      sl = strrchr(p, '/');
    }
    int fd = -1;
    if (sl) {
      memcpy(sl + 1, "smp-host-vmm.bin", 17u);
      fd = open(p, O_RDONLY);
    }
    struct stat st;
    void *m = (fd >= 0 && fstat(fd, &st) == 0 && st.st_size >= 72)
                  ? mmap(NULL, (size_t)st.st_size, PROT_READ | PROT_EXEC, MAP_PRIVATE, fd, 0)
                  : MAP_FAILED;
    if (fd >= 0)
      close(fd);
    uint64_t magic = 0;
    if (m != MAP_FAILED)
      memcpy(&magic, m, 8);
    if (m == MAP_FAILED || magic != UINT64_C(0x000000014d4d5653))
      _exit(127);
    base = (const uint8_t *)m;
  }
  return (uintptr_t)(base + 8u + (size_t)idx * 8u);
}

static inline size_t w_udp_frame(uint8_t *f, uint16_t sport, uint16_t dport, const void *pl,
                                 size_t n, int flags) {
  return (size_t)((int64_t (*)(uint8_t *, uint64_t, const void *, size_t, uint64_t))wf_vmm_fn(0u))(
      f, ((uint64_t)sport << 16) | dport, pl, n, ((uint64_t)(++w_ip_id) << 32) | (uint32_t)flags);
}

static inline size_t w_arp_frame(uint8_t *f, const uint8_t *target_ip) {
  return (size_t)((int64_t (*)(uint8_t *, const uint8_t *))wf_vmm_fn(1u))(f, target_ip);
}

#endif
