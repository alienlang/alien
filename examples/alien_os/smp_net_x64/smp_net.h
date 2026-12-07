/* Shared layout of the AlienOS SMP + VirtIO-Net guest: guest-physical map, net region, scheduler table,
 * shootdown mailbox and trap frame. Mirrors the K- constants of net_emit.aln; included by the guest
 * kernel, the C -O3 twin of the leaves and the kvm_smp_net VMM. */
#ifndef SMP_NET_H
#define SMP_NET_H

/* ---- Guest physical map (identity-mapped by the guest) ---- */
#define G_RAM_SIZE 0x4000000ull     /* 64 MiB */
#define G_AP_TRAMP 0x8000ull        /* SIPI vector 0x08 */
#define G_DOM_POOL 0x1000000ull     /* domain page tables and frames */
#define G_DOM_POOL_END 0x1800000ull
#define G_NET 0x1800000ull          /* virtio-net rings and buffers (NET_LEN bytes) */
#define G_VNET_MMIO 0xd0000000ull   /* virtio-mmio v2 window, 512 bytes */
#define G_VNET_MMIO_SIZE 0x200ull
#define G_LAPIC 0xfee00000ull
#define G_PVH_INFO 0x6000ull
#define G_PVH_MEMMAP 0x6040ull
#define G_PVH_CMDLINE 0x6100ull
#define G_PVH_END 0x7000ull
#define G_SHUTDOWN_PORT 0x604
#define G_SHUTDOWN_NMI 0x2002      /* Distinguishes the fatal NMI path from ordinary guest failure. */

#define MAX_CPUS 4
#define VEC_TIMER 0x30
#define VEC_SHOOT 0x40
#define VEC_KICK 0x41
#define VEC_SPURIOUS 0xff

/* ---- Net region (net_emit.aln K- constants) ---- */
#define NET_Q 64
#define NET_BUF 2048
#define NET_FRAME_MAX 1514
#define NET_RX_MAX (VIRTIO_NET_HDR_SIZE + NET_FRAME_MAX)
#define NET_LEN 0x43000
#define NET_DMA_OFF 0x1000 /* device DMA starts at the first ring; the control page below it stays guest-private */
#define NET_RXD 0x1000
#define NET_RXA 0x1400
#define NET_RXU 0x1800
#define NET_TXD 0x2000
#define NET_TXA 0x2400
#define NET_TXU 0x2800
#define NET_RXB 0x3000
#define NET_TXB 0x23000
#define H_BASE 0
#define H_RXLAST 8
#define H_RXAV 16
#define H_TXAV 24
#define H_MAC 40
#define H_IP 48
#define H_IPID 56
#define H_STOP 64
#define C_RX 128
#define C_TX 136
#define C_ARP 144
#define C_ECHO 152
#define C_HTTP 160
#define C_RPC 168
#define C_DETH 176
#define C_DCSUM 184
#define C_DCAP 192
#define C_DOTHER 200
#define C_TXFULL 208
#define C_KICK 216
#define C_NOKICK 224
#define C_DPORT 232
#define NET_PT 256   /* 4 x {port u16, slot u16, kind u32, reqs u64} */
#define NET_CAPS 512 /* 8 x 32-byte S1 CapSlot */
#define NET_OBJS 768 /* 8 x 16-byte S1 ObjEntry */
#define SVC_ECHO 1
#define SVC_HTTP 2
#define SVC_RPC 3
#define RPC_MAGIC 0x41525043u /* "ARPC" */
#define RPC_STOP 32767

/* ---- virtio-mmio v2 registers ---- */
#define VM_MAGIC 0x000
#define VM_VERSION 0x004
#define VM_DEVICE_ID 0x008
#define VM_VENDOR_ID 0x00c
#define VM_DEV_FEAT 0x010
#define VM_DEV_FEAT_SEL 0x014
#define VM_DRV_FEAT 0x020
#define VM_DRV_FEAT_SEL 0x024
#define VM_QUEUE_SEL 0x030
#define VM_QUEUE_NUM_MAX 0x034
#define VM_QUEUE_NUM 0x038
#define VM_QUEUE_READY 0x044
#define VM_QUEUE_NOTIFY 0x050
#define VM_INT_STATUS 0x060
#define VM_INT_ACK 0x064
#define VM_STATUS 0x070
#define VM_QUEUE_DESC 0x080
#define VM_QUEUE_DRIVER 0x090
#define VM_QUEUE_DEVICE 0x0a0
#define VM_CONFIG_GEN 0x0fc
#define VM_CONFIG 0x100
#define VIRTIO_NET_HDR_SIZE 12

/* ---- Scheduler table (sched_* leaves) ---- */
#define ST_LEN 8192
#define ST_ND 16
#define ST_DOM(d) ((d) * 256)
#define ST_CPU(c) (4096 + (c) * 256)
#define ST_STOP 6144
#define D_STATE 0
#define D_AFF 4
#define D_CPU 8
#define D_KIND 12
#define D_RUNS 16
#define D_PREEMPT 24
#define D_MIGR 32
#define D_CR3 40
#define D_FVEC 48
#define D_FCPU 52
#define D_FCR2 56
#define D_FRIP 64
#define D_FERR 72
#define D_CTX 80
#define P_CUR 0
#define P_LAST 8
#define P_TICKS 16
#define P_SWITCH 24
#define P_IDLE 32
#define P_CR2 40
#define P_CTX 80
#define DS_FREE 0
#define DS_RUNNABLE 1
#define DS_RUNNING 2
#define DS_FAULTED 3

/* ---- Trap frame: 22 quadwords pushed by the entry stubs ---- */
#define CTX_BYTES 176
#define F_R15 0
#define F_RAX 14
#define F_VEC 15
#define F_ERR 16
#define F_RIP 17
#define F_CS 18
#define F_RFLAGS 19
#define F_RSP 20
#define F_SS 21

/* ---- Shootdown mailbox ---- */
#define MBOX_LEN 512
#define MB_SEQ 0
#define MB_VA 8
#define MB_APIC 16
#define MB_OTHERS 24 /* the sender's all-other-CPUs mask (shorthand IPI) */
#define MB_ACK(c) (64 + (c) * 64)

/* ---- Domain address spaces (user window at 1 GiB) ---- */
#define U_CODE 0x40000000ull
#define U_DATA 0x40002000ull
#define U_SHARED 0x40003000ull
#define KSEL_CODE 0x18
#define KSEL_DATA 0x10
#define USEL_DATA 0x23
#define USEL_CODE 0x2b

/* ---- Network identities of the test wire ---- */
#define GUEST_IP_BYTES 10, 0, 2, 15
#define HOST_IP_BYTES 10, 0, 2, 2
#define GUEST_MAC_BYTES 0x52, 0x54, 0x00, 0x12, 0x34, 0x56
#define HOST_MAC_BYTES 0x02, 0x00, 0x00, 0x00, 0x00, 0x02

#endif
