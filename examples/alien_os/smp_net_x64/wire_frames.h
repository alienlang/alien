/* C twin parity probe only. Link the verified frame leaves directly and pass
 * the actual array extent, including the small misalignment fixture. */
#ifndef WIRE_FRAMES_H
#define WIRE_FRAMES_H
#include <stdint.h>
#include "smp_net.h"

extern int64_t wf_udp_frame_s(uint8_t *, int64_t, const void *, int64_t, int64_t, int64_t);
extern int64_t wf_arp_frame_s(uint8_t *, int64_t, const void *, int64_t);
static const uint8_t w_guest_ip[4] = {GUEST_IP_BYTES};
static uint16_t w_ip_id;
enum { WF_BCAST = 32 };
/* Require an actual byte array, not an already-decayed pointer. */
#define WF_CAP(f) _Generic(&(f), uint8_t (*)[sizeof(f)]: sizeof(f))
#define w_udp_frame(f, sport, dport, pl, n, flags)                                                 \
  wf_udp_frame_s((f), WF_CAP(f), (pl), (n), ((int64_t)(sport) << 16) | (dport),                    \
                 ((int64_t)(++w_ip_id) << 32) | (uint32_t)(flags))
#define w_arp_frame(f, ip) wf_arp_frame_s((f), WF_CAP(f), (ip), 4)
#endif
