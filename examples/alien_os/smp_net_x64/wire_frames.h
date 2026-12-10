/* Host-side frame builders shared by the kvm_smp_net wire client and the direct-call leaf benchmark:
 * Ethernet/ARP/IPv4/UDP frames toward the guest with an independent big-endian RFC 1071 checksum, plus the
 * framed RPC request encoder. Fault flags inject the malformed cases the guest must drop. */
#ifndef WIRE_FRAMES_H
#define WIRE_FRAMES_H

#include <stddef.h>
#include <stdint.h>
#include <string.h>

#include "smp_net.h"

static const uint8_t w_host_mac[6] = {HOST_MAC_BYTES}, w_guest_mac[6] = {GUEST_MAC_BYTES};
static const uint8_t w_host_ip[4] = {HOST_IP_BYTES}, w_guest_ip[4] = {GUEST_IP_BYTES};
static uint16_t w_ip_id __attribute__((unused));

enum { WF_BAD_IP = 1, WF_BAD_UDP = 2, WF_NO_UDP_CSUM = 4, WF_IP_OPT = 8, WF_FRAG = 16, WF_BCAST = 32,
       WF_BAD_MAC = 64, WF_LONG_TOT = 128 };

static inline void w_be16(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v >> 8);
    p[1] = (uint8_t)v;
}
static inline uint16_t w_rd16(const uint8_t *p) { return (uint16_t)(p[0] << 8 | p[1]); }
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

/* Builds a UDP/IPv4 frame from the host to the guest; `flags` injects the faults under test. */
static inline size_t w_udp_frame(uint8_t *f, uint16_t sport, uint16_t dport, const void *pl, size_t n, int flags) {
    size_t ihl = (flags & WF_IP_OPT) ? 24 : 20;
    uint8_t *ip = f + 14, *udp = ip + ihl;
    memcpy(f, (flags & WF_BCAST) ? (const uint8_t *)"\xff\xff\xff\xff\xff\xff" : w_guest_mac, 6);
    if (flags & WF_BAD_MAC) f[5] ^= 1;
    memcpy(f + 6, w_host_mac, 6);
    w_be16(f + 12, 0x0800);
    memset(ip, 0, ihl);
    ip[0] = (uint8_t)(0x40 | ihl / 4);
    w_be16(ip + 2, (uint16_t)(ihl + 8 + n + ((flags & WF_LONG_TOT) ? 64 : 0)));
    w_be16(ip + 4, ++w_ip_id);
    w_be16(ip + 6, (flags & WF_FRAG) ? 0x2000 : 0x4000);
    ip[8] = 64;
    ip[9] = 17;
    memcpy(ip + 12, w_host_ip, 4);
    memcpy(ip + 16, w_guest_ip, 4);
    if (flags & WF_IP_OPT) memset(ip + 20, 1, 4); /* four NOP options */
    w_be16(ip + 10, (uint16_t)~w_fold(w_sum(ip, ihl, 0)));
    if (flags & WF_BAD_IP) ip[10] ^= 0x40;
    w_be16(udp, sport);
    w_be16(udp + 2, dport);
    w_be16(udp + 4, (uint16_t)(8 + n));
    w_be16(udp + 6, 0);
    if (n) memcpy(udp + 8, pl, n);
    if (!(flags & WF_NO_UDP_CSUM)) w_be16(udp + 6, w_udp_csum(ip, udp, 8 + n));
    if (flags & WF_BAD_UDP) udp[6] ^= 0x10;
    return 14 + ihl + 8 + n;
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

static inline size_t w_rpc(uint8_t *b, uint16_t op, uint32_t id, uint64_t a, uint64_t bb, const void *extra, size_t en) {
    memcpy(b, "ARPC", 4);
    w_be16(b + 4, op);
    w_be16(b + 6, 0);
    for (int i = 0; i < 4; ++i) b[8 + i] = (uint8_t)(id >> (24 - 8 * i));
    for (int i = 0; i < 8; ++i) b[12 + i] = (uint8_t)(a >> (56 - 8 * i)), b[20 + i] = (uint8_t)(bb >> (56 - 8 * i));
    if (en) memcpy(b + 28, extra, en);
    return 28 + en;
}

#endif
