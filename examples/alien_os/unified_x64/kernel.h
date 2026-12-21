/* AlienOS unified x86-64 kernel: internal interfaces between the platform core (kernel.c), domains
 * and syscalls (kdomain.c), devices and IRQs (kdev.c), the shell tests (kshell.c) and the Alien-S
 * leaves. */
#ifndef ALIENOS_UNIFIED_KERNEL_H
#define ALIENOS_UNIFIED_KERNEL_H
#include <stddef.h>
#include <stdint.h>

#include "unified.h"
#include "unified_abi.h"

typedef int64_t i64;
typedef uint64_t u64;
typedef uint32_t u32;
typedef uint16_t u16;
typedef uint8_t u8;

/* ---- Typed Alien-S leaves (kernel_emit.aln): slices are (pointer, byte length) pairs ---- */
extern i64 obj_get_epoch(const void *objs, i64 on, i64 id);
extern i64 obj_revoke_all(void *objs, i64 on, i64 id);
extern i64 cap_mint(void *caps, i64 cn, const void *objs, i64 on, i64 slot_obj, i64 rights);
extern i64 cap_check(const void *caps, i64 cn, const void *objs, i64 on, i64 slot, i64 req);
extern i64 cap_grant(void *caps, i64 cn, const void *objs, i64 on, i64 route, i64 mask);
extern i64 sched_tick(void *st, i64 sn, void *f, i64 fn, i64 cpu);
extern i64 sched_fault(void *st, i64 sn, void *f, i64 fn, i64 cpu, i64 vec);
extern i64 sched_wake(void *st, i64 sn, i64 d);
extern i64 sched_set(void *st, i64 sn, i64 d, i64 state);
extern i64 lapic_timer(void *l, i64 ln, i64 lvt, i64 count);
extern i64 ipi_send(void *l, i64 ln, i64 apic, i64 icr);
extern i64 tlb_unmap(void *pt, i64 pn, i64 va);
extern i64 tlb_shoot(void *mb, i64 mn, void *l, i64 ln, i64 mask, i64 va);
extern i64 tlb_wait(const void *mb, i64 mn, i64 mask, i64 seq, i64 limit);
extern i64 tlb_ack(void *mb, i64 mn, void *l, i64 ln, i64 cpu, i64 seq);
extern i64 upt_map(void *pt, i64 pn, i64 va, i64 phys, i64 flags);
extern i64 upt_lookup(const void *pt, i64 pn, i64 va, i64 need_w);
extern i64 upt_tomb(void *pt, i64 pn, i64 va);
extern i64 elf_hdr_check(const void *img, i64 n);
extern i64 vdev_reset(void *mmio, i64 mn);
extern i64 blk_done(void *q, i64 qn);
extern i64 cap32_mint(void *tbl, i64 tn, const void *objs, i64 on, i64 slot_oid, i64 rights_flags);
extern i64 cap32_check_consume(void *tbl, i64 tn, const void *objs, i64 on, i64 handle, i64 req);
extern i64 cap32_revoke_slot(void *tbl, i64 tn, i64 slot);

/* ---- Capstone Typed Alien-S leaves (capstone_leaves.aln) ---- */
extern i64 cap_sha256(const void *msg, i64 mlen, void *out, i64 out_len, void *scratch,
                      i64 scratch_len);
extern i64 cap_ed25519_verify(const void *pksig, i64 pksig_len, const void *msg, i64 mlen,
                              void *scratch, i64 scratch_len);
extern i64 cap_aosc_valid(const void *buf, i64 buf_len);
extern i64 cap_aosc_check(const void *buf, i64 buf_len);
extern i64 cap_aosslot1_frame_check(const void *hdr, i64 hdr_len, i64 slot_cap);
extern i64 cap_aosb1_leaf(const void *chunk, i64 clen, void *out, i64 out_len, void *scratch,
                          i64 scratch_len);
extern i64 cap_aosb1_node(const void *children, i64 clen, void *out, i64 out_len, void *scratch,
                          i64 scratch_len);
extern i64 cap_ba_release_admit(const void *args, i64 args_len);
extern i64 cap_egress_allowed(const void *args, i64 args_len);
extern i64 capstone_consent_mint_admit(const void *args, i64 args_len);
extern i64 ipc_ring_push32(void *ring, i64 ring_len, const void *desc_in, i64 desc_len);
extern i64 ipc_take32(void *ring, i64 ring_len, void *out, i64 out_len);
extern i64 ipc_retire32(void *ring, i64 ring_len, i64 src_dom_id, i64 src_dom_gen);
extern i64 os_net_zone_v4(i64 a, i64 b, i64 c, i64 d);
extern i64 os_net_zone_ok(i64 zone, i64 cap_zones, i64 untrusted, i64 lo_dev);
extern i64 os_net_prov_ok(i64 dom_hwm, i64 dom_fhwm, i64 dom_sinks, i64 req_sink);
extern i64 os_net_dial_allowed_core(const void *args, i64 args_len);
extern i64 os_net_tx_chunk_ok(const void *args, i64 args_len);
extern i64 os_net_rx_chunk_ok(const void *args, i64 args_len);
extern i64 capstone_export_admit(void *tbl, i64 tbl_len, const void *objs, i64 objs_len,
                                 const void *args, i64 args_len);

/* ---- Privileged D4a x86-64 ISA leaves (kernel_emit.aln xa-uk-isa-src) ---- */
extern i64 uk_in8(i64 port);
extern i64 uk_out8(i64 port, i64 val);
extern i64 uk_rdtsc(void);
extern i64 uk_rdmsr(i64 msr);
extern i64 uk_wrmsr(i64 msr, i64 val);

#define LAPIC ((void *)(uintptr_t)G_LAPIC)
#define LAPIC_LEN 4096
#define PG 4096ull
#define NX_BIT (1ull << 63)
#define OBJS_LEN 1024 /* 64 x 16-byte ObjEntry */
#define CAPS_DOM 1024 /* 32 x 32-byte CapSlot per domain */
#define OBJ_DOM(d) (16 + (d))
#define IPC_RING_LEN 208 /* 16-byte header + 8 x 24-byte descriptors */
#define OBJ_CONSOLE 0
#define OBJ_SPAWN 1
#define OBJ_BLK 2
#define OBJ_NET 3
#define OBJ_IRQ_BLK 4
#define OBJ_IRQ_NET 5
#define OBJ_DMA 6
#define OBJ_SHARED 7
#define OBJ_NETBROKER 8
#define OBJ_KIND_NETBROKER 9

/* GS_BASE points here: gs:0 self, gs:8 CPU index, gs:16 SYSCALL stack top, gs:24 user RSP scratch.
 */
struct percpu {
  struct percpu *self;
  u64 cpu, kstack, uscratch;
  u64 apic, cr3;
  volatile u64 online, timer_on, stopped, gs_ok, prot_ok, seen_cmd, prot_gen, cr3_gen;
  volatile u64 cr0, cr4, efer, xcr0, lstar, star, fmask;
  u64 tick_cycles, ticks, shoot_ipis, faults, kicks, syscalls, sysret_fast, sysret_slow,
      dirty_faults;
} __attribute__((aligned(64)));

enum dom_end { END_NONE, END_EXIT, END_FAULT, END_KILLED, END_GUARD };
struct dom {
  u64 pml4, pdpt, pd, pt, cr3, entry, arg[3];
  int used, parent, end, exit_code, irq_wait, ipc_wait, moved;
  u32 cpu_mask, loaded_cpu_mask, move_slots, move_pending, caps_granted;
  u64 fvec, ferr, fcr2, frip, pages;
  u8 ring[IPC_RING_LEN];
  /* Capstone certified-mode metadata (untouched in legacy !capstone_mode). */
  u32 dom_id, role_kind, untrusted, ipc_closed, ipc_in_flight, ring_reserved, svc_ready,
      quarantined;
  u64 dom_gen, ready_ver, active_syscalls;
  u32 dom_hwm, dom_fhwm, dom_sinks_ceil;
  int inp_wait;
  u8 inp_restarted;
  u64 inp_deadline_ns;
  u8 ring32[528];
  u64 move_pa[16];
  u8 move_slot_state[16];
  u64 move_slot_owner_gen[16];
};

/* ---- kernel.c ---- */
extern struct percpu percpu[MAX_CPUS];
extern u8 st[ST_LEN];
extern u8 mbox[MBOX_LEN];
extern volatile u32 sched_lock, print_lock;
extern volatile u64 flag_leaks;
extern u64 kglob[16];
#define tsc_khz (kglob[0])
#define lapic_khz (kglob[1])
#define ncpu (kglob[2])
#define xsave_mode (kglob[3])
#define xcr0_val (kglob[4])
#define pcid_on (kglob[5])
#define g_max_vcpu_tsc_skew_us (kglob[11])
#define g_max_vcpu_tsc_rtt_us (kglob[12])
#define boot_tsc (kglob[10])
extern i64 g_ap_tsc_offset_cyc[MAX_CPUS];
extern u64 kernel_pml4[512], kernel_pdpt[512];
void *memset(void *dst, int byte, size_t len);
void *memcpy(void *dst, const void *src, size_t len);
void spin_lock(volatile u32 *l);
static inline void spin_unlock(volatile u32 *l) { __atomic_store_n(l, 0, __ATOMIC_RELEASE); }
u64 spin_lock_irqsave(volatile u32 *l);
void spin_unlock_irqrestore(volatile u32 *l, u64 rf);
static inline u64 rdtsc(void) { return (u64)uk_rdtsc(); }
void check_entry_flags(void);
unsigned cpu_id(void);
static inline void invlpg(u64 va) { __asm__ volatile("invlpg (%0)" : : "r"(va) : "memory"); }
static inline u64 g64(const u8 *p, u64 o) {
  u64 v;
  memcpy(&v, p + o, 8);
  return v;
}
static inline u32 g32(const u8 *p, u64 o) {
  u32 v;
  memcpy(&v, p + o, 4);
  return v;
}
static inline void p64(u8 *p, u64 o, u64 v) { memcpy(p + o, &v, 8); }
static inline void p32(u8 *p, u64 o, u32 v) { memcpy(p + o, &v, 4); }
void uart_write(const char *s, size_t n);
void print(const char *s);
void emit_fmt(i64 kind, const void *a, i64 alen, const void *b, i64 blen, const void *hdr,
              size_t hlen);
void num(u64 v);
void kv(const char *k, u64 v);
_Noreturn void panic(const char *why);
void fpu_scrub(unsigned d);
_Noreturn void poweroff(int failure);
u64 clock_ns(void);
void stage1_par_run(void (*fn)(unsigned cpu, void *ctx), void *ctx);
i64 kern_exec(u64 mode, u64 a0, u64 a1, u64 *f, char *line, size_t cap, u64 *out_extra);
#define kick_cpu(c) ((void)kern_exec(12, (c), cpu_id(), 0, 0, 0, 0))
#define sched_start_aps(m, n) ((void)kern_exec(13, (m), (n), 0, 0, 0, 0))
#define resched_locked(f, c) ((void)kern_exec(4, (c), 0, (f), 0, 0, 0))
#define fault_resched_locked(f, c, v) ((void)kern_exec(5, (c), (v), (f), 0, 0, 0))
#define stop_if_idle_now(c) kern_exec(6, (c), 0, 0, 0, 0, 0)
#define sched_stop_aps(m) kern_exec(8, (m), 0, 0, 0, 0, 0)

/* ---- kdomain.c ---- */
extern struct dom doms[ST_ND];
extern u8 objs[OBJS_LEN];
extern u8 caps_all[ST_ND * CAPS_DOM];
extern volatile u32 frame_lock;
extern u8 frame_owner[G_POOL_FRAMES];
extern u8 dma_owner[G_DMA_USER_FRAMES];
i64 dom_spawn(const u8 *img, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3], int peer);
i64 stage_spawn(u64 sector, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3], int peer);
i64 kdom_dir(u64 dm, u64 d, u64 p0, u64 p1, u64 p2, u64 p3);
u64 *dom_user_word(unsigned d, u64 va);
u8 *dom_pt(unsigned d);
void domain_fault(u64 *f, u64 vec);
int syscall_dispatch(u64 *f);
u64 kpool_op(int is_dma, int is_free, u8 own, u64 pa, int fl);
i64 dom_elf_plan(const u8 *img, u64 n, u64 *nload);
#define frame_alloc(own) kpool_op(0, 0, (own), 0, 2)
#define frame_free_locked(pa) ((void)kpool_op(0, 1, 0, (pa), 0))
#define frame_free(pa) ((void)kpool_op(0, 1, 0, (pa), 1))
#define dom_map_fresh(d, va, fl) kdom_dir(2, (d), (va), (u64)(fl), 0, 0)
#define dom_copy_from_user(d, dst, va, ln) kdom_dir(4, (d), (va), (ln), 0, (u64)(uintptr_t)(dst))
#define dom_copy_to_user(d, va, src, ln) kdom_dir(4, (d), (va), (ln), 1, (u64)(uintptr_t)(src))
extern const u8 img_bench[], img_bench_end[];

/* ---- kdev.c ---- */
i64 kdev_dir(u64 mode, u64 a0, u64 a1, u64 x0, u64 x1, u8 *buf, u64 *srf);
i64 kdev_exec(u64 mode, u64 ctx[64], u8 *buf4k, unsigned d, u64 buf_va, u64 ms, u64 *srf_out);
i64 blk_xfer(u64 s, u64 b, u8 *buf, int wr, int ai, u64 ms, int cap);
i64 capstone_blk_io(unsigned d, u64 caller_dom_gen, u64 op, u64 sector, u64 phys, u64 rtok);
i64 capstone_afs_dev_submit_locked(u64 drv_gen, u64 bop, u64 sector, u64 rtok, u64 *out_tok,
                                   u64 *out_resv, int *out_resv_lost);
void capstone_afs_resv_authority_lost_framelocked(void);
void capstone_afs_dev_complete_locked(u64 tok, u64 resv_id, u64 bop, u64 drv_gen, int ok,
                                      int reached_dev);
i64 capstone_gpu_commit_user(unsigned d, u32 band, u32 rx, u32 ry, u32 rw, u32 rh, u64 buf_va,
                             u64 timeout_ms);
#define capstone_dma_quarantined() kdev_dir(12, 1, 0, 0, 0, 0, 0)
#define capstone_blk_saw_needs_reset() kdev_dir(12, 2, 0, 0, 0, 0, 0)
#define capstone_blk_saw_cfg_irq() kdev_dir(12, 3, 0, 0, 0, 0, 0)
#define blk_kernel_read(s, b) blk_xfer((s), (b), 0, 0, 0, 0, 0)
#define blk_kernel_read_timeout(s, b, ms) blk_xfer((s), (b), 0, 0, 0, (ms), 1)
#define blk_kernel_rw4k_timeout(s, buf, wr, ms) blk_xfer((s), 4096, (buf), (wr), 1, (ms), 1)
#define capstone_gpu_emergency_takeover(ms) kdev_dir(17, 3, 0, (ms), (ms), 0, 0)
#define capstone_display_quarantined() kdev_dir(12, 0, 0, 0, 0, 0, 0)
#define capstone_blk_reset_sync(ms) kdev_dir(16, 1, 0, (ms), 0, 0, 0)
#define capstone_net_reset_sync(ms) kdev_dir(16, 1, 1, (ms), 0, 0, 0)
#define capstone_blk_init(g) kdev_dir(3, (g), 0, 0, 0, 0, 0)
#define capstone_blk_irq_gate(w, d, g, a) kdev_dir(4, (w) ? 2u : 0u, (d), (g), (u64)(a), 0, 0)
#define capstone_net_irq_gate(d, g, a) kdev_dir(4, 1, (d), (g), (u64)(a), 0, 0)
#define capstone_blk_idle_locked(g) kdev_dir(13, (g), 0, 0, 0, 0, 0)
#define capstone_inp_arm_wait(d, o, srf) kdev_dir(6, (d), 0, 0, 0, (u8 *)(o), (srf))
#ifdef CAPSTONE_W1_TESTS
#define capstone_inp_test_inject_overflow() ((void)kdev_dir(10, 5u, 1, 0, 0, 0, 0))
#endif

/* ---- kcapstone.c ---- */
_Noreturn void capstone_boot_stage1(void);
void capstone_timer_tick(void);
void capstone_cut1_fault(u64 *f, unsigned c, u64 vec);
int capstone_syscall_dispatch(unsigned d, unsigned c, u64 *f);
int capstone_reaper_step(void);
void capstone_inp_wake_slot(unsigned slot);

/* ---- knetbroker.c ---- */
i64 netbroker_ctl(int op, u64 a0, u64 a1, u64 a2);
void netbroker_ipc_in(int isf, unsigned d, u64 *f, u64 cap, u64 msg, u64 va, u64 rtok, int ti);
#define netbroker_step() ((int)netbroker_ctl(6, 0, 0, 0))
#define netbroker_sys_net_idx(d, g, op, a) netbroker_ctl(9, (g), (op), (a))
#define netbroker_dom_tx_active_locked(d, g) ((int)netbroker_ctl(5, (d), (g), 0))

/* ---- Shared Freestanding Typed Alien-S Kernel Core leaves
 * (capstone_kcore{,2,3,4,5,6,7}_leaves.aln) ---- */
extern i64 kcore_leaf_dom_table_op(u8 *doms, i64 dlen, const u8 *st, i64 slen, i64 op, i64 arg);
extern i64 kc3_kern_lapic_op(u8 *lapic, i64 llen, u8 *pc, i64 plen, i64 op_c, i64 arg);
extern i64 kc4_core_op(u8 *a, i64 alen, u8 *b, i64 blen, u8 *c, i64 clen);
extern i64 kc6_leaf_call(u8 *a, i64 alen, u8 *b, i64 blen, u8 *c, i64 clen);
extern i64 kc6_tri_call(u8 *a, i64 alen, u8 *b, i64 blen, u8 *c, i64 clen);
extern i64 kc7_kdev_step(u8 *kd, i64 klen, u8 *ctx, i64 clen, u8 *aux, i64 alen);
extern i64 kc7_dom_step(u8 *doms, i64 dlen, u8 *st, i64 slen, u8 *vm, i64 vlen);
extern i64 kc7_kern_step(u8 *pc, i64 plen, u8 *ctx, i64 clen, u8 *aux, i64 alen);
extern i64 kc7_shell_kern(u8 *doms, i64 dlen, u8 *st, i64 slen, u8 *ctx, i64 clen);

/* ---- Batch 1 --lib --freestanding -Os C-ABI helpers (capstone_fs_cabi.aln) ---- */
extern i64 fs_copy_ptrs15_32(void *dst, const void *p0, const void *p1, const void *p2,
                             const void *p3, const void *p4, const void *p5, const void *p6,
                             const void *p7, const void *p8, const void *p9, const void *p10,
                             const void *p11, const void *p12, const void *p13, const void *p14);
extern i64 fs_snap_copy_frames(void *dst, const void *frames, i64 nframes, i64 total);
extern i64 fs_kern_init_ctx(void *ctx, u64 mode, u64 a0, u64 a1, i64 sh, i64 f_pres, u64 cap,
                            u64 p_pml4, u64 p_sys, u64 pt0, u64 p_pt0, u64 p_pdmmio, u64 pml4_0,
                            u64 pdpt_3, u64 p_tss, u64 p_pc);
extern i64 fs_kern_init_kpa(void *ctx, const void *kglob, u64 p0, u64 p1, u64 p2, u64 p3, u64 p4,
                            u64 p5, u64 p6, u64 p7);
extern i64 fs_copy_2page(void *kb, void *p0, i64 off0, i64 n0, void *p1, i64 n1, i64 to_u);
extern i64 fs_cstr_len(const void *s, i64 mx);

/* ---- kshell.c ---- */
_Noreturn void shell_loop(void);
#endif
