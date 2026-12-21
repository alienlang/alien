/* Minimal host-side Ethernet/ARP/IPv4/UDP frame builders retained for the standalone C leaf-regression
 * probe in tests/run_os_smp_net_test.aln (VMM wire client, leaf_bench, and leaf_security_test build
 * frames in Pure Alien via kvm_smp_net_frames.aln and leaf_security_abi.aln). */
#ifndef WIRE_FRAMES_H
#define WIRE_FRAMES_H

#include <stddef.h>
#include <stdint.h>
#include <string.h>

#include "smp_net.h"

static const uint8_t w_host_mac[6] = {HOST_MAC_BYTES}, w_guest_mac[6] = {GUEST_MAC_BYTES};
static const uint8_t w_host_ip[4] = {HOST_IP_BYTES}, w_guest_ip[4] = {GUEST_IP_BYTES};
static uint16_t w_ip_id __attribute__((unused));

enum { WF_BCAST = 32 };

static inline void w_be16(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v >> 8);
    p[1] = (uint8_t)v;
}
static inline uint32_t w_sum(const uint8_t *p, size_t n, uint32_t s) {
    for (size_t i = 0; i + 1 < n; i += 2) s += (uint32_t)(p[i] << 8 | p[i + 1]);
    if (n & 1) s += (uint32_t)p[n - 1] << 8;
    return s;
}
static inline uint16_t w_fold(uint32_t s) {
    while (s >> 16) s = (s & 0xffff) + (s >> 16);
    return (uint16_t)s;
}
static inline uint16_t w_udp_csum(const uint8_t *ip, const uint8_t *udp, size_t ulen) {
    uint32_t s = w_sum(ip + 12, 8, 0) + 17 + (uint32_t)ulen;
    uint16_t c = (uint16_t)~w_fold(w_sum(udp, ulen, s));
    return c ? c : 0xffff;
}

/* Builds a UDP/IPv4 frame from the host to the guest (WF_BCAST selects broadcast Ethernet destination). */
static inline size_t w_udp_frame(uint8_t *f, uint16_t sport, uint16_t dport, const void *pl, size_t n, int flags) {
    uint8_t *ip = f + 14, *udp = ip + 20;
    memcpy(f, (flags & WF_BCAST) ? (const uint8_t *)"\xff\xff\xff\xff\xff\xff" : w_guest_mac, 6);
    memcpy(f + 6, w_host_mac, 6);
    w_be16(f + 12, 0x0800);
    memset(ip, 0, 20);
    ip[0] = 0x45;
    w_be16(ip + 2, (uint16_t)(28 + n));
    w_be16(ip + 4, ++w_ip_id);
    w_be16(ip + 6, 0x4000);
    ip[8] = 64;
    ip[9] = 17;
    memcpy(ip + 12, w_host_ip, 4);
    memcpy(ip + 16, w_guest_ip, 4);
    w_be16(ip + 10, (uint16_t)~w_fold(w_sum(ip, 20, 0)));
    w_be16(udp, sport);
    w_be16(udp + 2, dport);
    w_be16(udp + 4, (uint16_t)(8 + n));
    w_be16(udp + 6, 0);
    if (n) memcpy(udp + 8, pl, n);
    w_be16(udp + 6, w_udp_csum(ip, udp, 8 + n));
    return 42 + n;
}
static inline size_t w_arp_frame(uint8_t *f, const uint8_t *target_ip) {
    memset(f, 0xff, 6);
    memcpy(f + 6, w_host_mac, 6);
    w_be16(f + 12, 0x0806);
    w_be16(f + 14, 1);
    w_be16(f + 16, 0x0800);
    f[18] = 6;
    f[19] = 4;
    w_be16(f + 20, 1);
    memcpy(f + 22, w_host_mac, 6);
    memcpy(f + 28, w_host_ip, 4);
    memset(f + 32, 0, 6);
    memcpy(f + 38, target_ip, 4);
    return 42;
}

#endif
