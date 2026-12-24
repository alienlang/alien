/* Compile-only macro locks for the independent C twin. smp_guest_abi.aln exercises the
 * actual per-CPU, TSS and IDT writers; kernel.ld pins linked strides in both images. */
#include "smp_net.h"

_Static_assert(ST_LEN == 8192 && ST_ND == 16 && ST_DOM(1) == 256 && ST_CPU(0) == 4096 &&
                   ST_CPU(1) == 4352 && ST_STOP == 6144 && P_CUR == 0 && P_LAST == 8 &&
                   P_TICKS == 16 && P_SWITCH == 24 && P_IDLE == 32 && P_CR2 == 40 &&
                   MAX_CPUS == 4 && D_STATE == 0 && D_AFF == 4 && D_KIND == 12 && D_RUNS == 16 &&
                   D_PREEMPT == 24 && D_MIGR == 32 && D_CR3 == 40 && D_FVEC == 48 && D_FCPU == 52 &&
                   D_FCR2 == 56 && D_FRIP == 64 && D_FERR == 72 && D_CTX == 80 && CTX_BYTES == 176 &&
                   NET_PT == 256 && NET_CAPS == 512 && NET_OBJS == 768 && NET_LEN == 274432 &&
                   G_NET == 25165824 && G_DOM_POOL == 16777216 && G_PVH_END == 28672ull &&
                   G_LAPIC == 4276092928ull && H_BASE == 0 && H_STOP == 64 && H_MAC == 40 &&
                   H_IP == 48 && C_RX == 128 && C_TX == 136 && C_ARP == 144 && C_ECHO == 152 &&
                   C_HTTP == 160 && C_RPC == 168 && C_DETH == 176 && C_DCSUM == 184 &&
                   C_DCAP == 192 && C_DOTHER == 200 && C_TXFULL == 208 && C_KICK == 216 &&
                   C_NOKICK == 224 && C_DPORT == 232 && SVC_ECHO == 1 && SVC_HTTP == 2 &&
                   SVC_RPC == 3 && DS_FREE == 0 && DS_RUNNABLE == 1 && DS_FAULTED == 3 &&
                   G_AP_TRAMP == 0x8000ull && VEC_TIMER == 48 && VEC_SHOOT == 64 && VEC_KICK == 65 &&
                   VEC_SPURIOUS == 255 && G_SHUTDOWN_PORT == 0x604 && G_SHUTDOWN_NMI == 0x2002 &&
                   MB_SEQ == 0 && MB_VA == 8 && MB_APIC == 16 && MB_OTHERS == 24 && MBOX_LEN == 512,
               "smp_net.h constants must match the guest, twin and VMM leaves");
