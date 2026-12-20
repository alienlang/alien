/* AlienOS unified x86-64 kernel: internal interfaces between the platform core (kernel.c), domains and
 * syscalls (kdomain.c), devices and IRQs (kdev.c), the shell tests (kshell.c) and the Alien-S leaves. */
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
extern i64 pte_encode(i64 phys, i64 flags, i64 nx);
extern i64 phys_alloc_frame(void *bm, i64 bn);
extern i64 phys_free_frame(void *bm, i64 bn, i64 fid);
extern i64 obj_get_epoch(const void *objs, i64 on, i64 id);
extern i64 obj_init(void *objs, i64 on, i64 id, i64 owner, i64 kind);
extern i64 obj_revoke_all(void *objs, i64 on, i64 id);
extern i64 cap_mint(void *caps, i64 cn, const void *objs, i64 on, i64 slot_obj, i64 rights);
extern i64 cap_check(const void *caps, i64 cn, const void *objs, i64 on, i64 slot, i64 req);
extern i64 cap_derive(void *caps, i64 cn, const void *objs, i64 on, i64 slots, i64 mask);
extern i64 cap_revoke_slot(void *caps, i64 cn, i64 slot);
extern i64 cap_grant(void *caps, i64 cn, const void *objs, i64 on, i64 route, i64 mask);
extern i64 ipc_ring_push(void *ring, i64 rn, i64 msg, i64 src, i64 dst, i64 blen);
extern i64 ipc_take(void *ring, i64 rn, void *out, i64 outn);
extern i64 sched_tick(void *st, i64 sn, void *f, i64 fn, i64 cpu);
extern i64 sched_fault(void *st, i64 sn, void *f, i64 fn, i64 cpu, i64 vec);
extern i64 sched_wake(void *st, i64 sn, i64 d);
extern i64 sched_set(void *st, i64 sn, i64 d, i64 state);
extern i64 lapic_eoi(void *l, i64 ln);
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
extern i64 elf_phdr_check(const void *img, i64 n, i64 i);
extern i64 vq_reset(void *q, i64 qn);
extern i64 vq_desc(void *q, i64 qn, i64 i, i64 addr, i64 ln, i64 fnx);
extern i64 vq_publish(void *q, i64 qn, i64 head);
extern i64 vq_take(void *q, i64 qn);
extern i64 vdev_reset(void *mmio, i64 mn);
extern i64 vdev_init(void *mmio, i64 mn, i64 dev, i64 qpa, i64 nq);
extern i64 vdev_isr(void *mmio, i64 mn);
extern i64 vdev_notify(void *mmio, i64 mn, i64 q);
extern i64 blk_submit(void *q, i64 qn, i64 qpa, i64 sector, i64 data_op, i64 n);
extern i64 blk_done(void *q, i64 qn);
extern i64 net_post(void *q, i64 qn, i64 addr, i64 len, i64 rx);
extern i64 net_done(void *q, i64 qn);
extern i64 vgpu_submit_cmd(void *q, i64 qn, i64 cmd_pa, i64 cmd_len, i64 resp_pa, i64 resp_len);
extern i64 vgpu_poll_resp(void *q, i64 qn);
extern i64 vgpu_rect_safe(i64 xy, i64 wh, i64 lim);
extern i64 vinp_post_event(void *q, i64 qn, i64 evt_pa);
extern i64 vinp_poll_event(void *q, i64 qn);
extern i64 cap32_mint(void *tbl, i64 tn, const void *objs, i64 on, i64 slot_oid, i64 rights_flags);
extern i64 cap32_check_consume(void *tbl, i64 tn, const void *objs, i64 on, i64 handle, i64 req);
extern i64 cap32_revoke_slot(void *tbl, i64 tn, i64 slot);
extern i64 ioapic_route(void *io, i64 ion, i64 pin, i64 lo, i64 dest);
extern i64 ioapic_mask(void *io, i64 ion, i64 pin, i64 masked);

/* ---- Capstone Typed Alien-S leaves (capstone_leaves.aln) ---- */
extern i64 cap_sha256(const void *msg, i64 mlen, void *out, i64 out_len, void *scratch, i64 scratch_len);
extern i64 cap_crc32c(const void *buf, i64 buf_len, i64 blen);
extern i64 cap_ed25519_verify(const void *pksig, i64 pksig_len, const void *msg, i64 mlen, void *scratch, i64 scratch_len);
extern i64 cap_aosc_valid(const void *buf, i64 buf_len);
extern i64 cap_aosc_check(const void *buf, i64 buf_len);
extern i64 cap_aosslot1_frame_check(const void *hdr, i64 hdr_len, i64 slot_cap);
extern i64 cap_aosb1_leaf(const void *chunk, i64 clen, void *out, i64 out_len, void *scratch, i64 scratch_len);
extern i64 cap_aosb1_node(const void *children, i64 clen, void *out, i64 out_len, void *scratch, i64 scratch_len);
extern i64 cap_ba_release_admit(const void *args, i64 args_len);
extern i64 cap_egress_allowed(const void *args, i64 args_len);
extern i64 cap_ui_commit_allowed(const void *args, i64 args_len);
extern i64 cap_ui_consent_admit(const void *args, i64 args_len);
extern i64 cap_ui_activation_ok(const void *args, i64 args_len);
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
extern i64 capstone_export_admit(void *tbl, i64 tbl_len, const void *objs, i64 objs_len, const void *args, i64 args_len);

/* ---- Privileged D4a x86-64 ISA leaves (kernel_emit.aln xa-uk-isa-src) ---- */
extern i64 uk_in8(i64 port);
extern i64 uk_out8(i64 port, i64 val);
extern i64 uk_out16(i64 port, i64 val);
extern i64 uk_rdtsc(void);
extern i64 uk_rdmsr(i64 msr);
extern i64 uk_wrmsr(i64 msr, i64 val);

#define LAPIC ((void *)(uintptr_t)G_LAPIC)
#define LAPIC_LEN 4096
#define PG 4096ull
#define NX_BIT (1ull << 63)
#define OBJS_LEN 1024       /* 64 x 16-byte ObjEntry */
#define CAPS_DOM 1024       /* 32 x 32-byte CapSlot per domain */
#define OBJ_DOM(d) (16 + (d))
#define IPC_RING_LEN 208    /* 16-byte header + 8 x 24-byte descriptors */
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

/* GS_BASE points here: gs:0 self, gs:8 CPU index, gs:16 SYSCALL stack top, gs:24 user RSP scratch. */
struct percpu {
    struct percpu *self;
    u64 cpu, kstack, uscratch;
    u64 apic, cr3;
    volatile u64 online, timer_on, stopped, gs_ok, prot_ok, seen_cmd, prot_gen, cr3_gen;
    volatile u64 cr0, cr4, efer, xcr0, lstar, star, fmask;
    u64 tick_cycles, ticks, shoot_ipis, faults, kicks, syscalls, sysret_fast, sysret_slow, dirty_faults;
} __attribute__((aligned(64)));

enum dom_end { END_NONE, END_EXIT, END_FAULT, END_KILLED, END_GUARD };
struct dom {
    u64 pml4, pdpt, pd, pt, cr3, entry, arg[3];
    int used, parent, end, exit_code, irq_wait, ipc_wait, moved;
    u32 cpu_mask, loaded_cpu_mask, move_slots, move_pending, caps_granted;
    u64 fvec, ferr, fcr2, frip, pages;
    u8 ring[IPC_RING_LEN];
    /* Capstone certified-mode metadata (untouched in legacy !capstone_mode). */
    u32 dom_id, role_kind, untrusted, ipc_closed, ipc_in_flight, ring_reserved, svc_ready, quarantined;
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
extern u64 tsc_khz, lapic_khz, ncpu, boot_tsc, xsave_mode, xcr0_val, pcid_on, cr4_prot_bits, capstone_mode;
extern u64 g_max_vcpu_tsc_skew_us;
extern u64 g_max_vcpu_tsc_rtt_us;
extern i64 g_ap_tsc_offset_cyc[MAX_CPUS];
extern u64 kernel_pml4[512], kernel_pdpt[512];
void *memset(void *dst, int byte, size_t len);
void *memcpy(void *dst, const void *src, size_t len);
void spin_lock(volatile u32 *l);
void spin_unlock(volatile u32 *l);
u64 spin_lock_irqsave(volatile u32 *l);
void spin_unlock_irqrestore(volatile u32 *l, u64 rf);
u64 rdtsc(void);
void check_entry_flags(void);
u64 umip_cpuid_bit(void);
unsigned cpu_id(void);
void invlpg(u64 va);
u64 g64(const u8 *p, u64 off);
u32 g32(const u8 *p, u64 off);
void p64(u8 *p, u64 off, u64 v);
void p32(u8 *p, u64 off, u32 v);
void uart_write(const char *s, size_t n);
void print(const char *s);
void num(u64 v);
void snum(i64 v);
void hex(u64 v);
void kv(const char *k, u64 v);
_Noreturn void panic(const char *why);
void delay_us(u64 us);
void fpu_switch(i64 prev, i64 next);
void fpu_scrub(unsigned d);
void resched_locked(u64 *f, unsigned c);
void st_reset(void);
int run_domains(u64 ms, u64 quantum_us, u64 *elapsed_us);
void fault_resched_locked(u64 *f, unsigned c, u64 vec);
int stop_if_idle_now(unsigned c);
int uart_readline(char *line, size_t cap);
_Noreturn void poweroff(int failure);
void kick_cpu(unsigned c);
void sched_start_aps(u32 mask, u64 count);
int sched_stop_aps(u32 mask);
u64 clock_ns(void);
int sysret_ok(const u64 *f);
void stage1_par_run(void (*fn)(unsigned cpu, void *ctx), void *ctx);
void cmd_smp(void);
void cmd_prot(void);

/* ---- kdomain.c ---- */
extern struct dom doms[ST_ND];
extern u8 objs[OBJS_LEN];
extern u8 caps_all[ST_ND * CAPS_DOM];
extern volatile u32 frame_lock;
extern u8 frame_owner[G_POOL_FRAMES];
extern u8 dma_owner[G_DMA_USER_FRAMES];
void dom_boot(void);
i64 dom_spawn(const u8 *img, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3], int peer);
i64 stage_spawn(u64 sector, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3], int peer);
void dom_reap_all(void);
void dom_ctx_reset(unsigned d);
void dom_report(unsigned d);
u64 *dom_user_word(unsigned d, u64 va);
u8 *dom_pt(unsigned d);
void domain_fault(u64 *f, u64 vec);
int syscall_dispatch(u64 *f);
int dom_map_shared(unsigned d, u64 phys);
void dom_irq_wake(int owner, unsigned which);
u64 frame_alloc(u8 owner);
u64 frame_alloc_raw(u8 owner);
void frame_free(u64 pa);
void frame_free_locked(u64 pa);
u64 dma_alloc(unsigned d);
void dma_free(u64 pa);
void dma_free_locked(u64 pa);
int dom_as_create(unsigned d);
i64 dom_map_fresh(unsigned d, u64 va, i64 flags);
i64 dom_elf_plan(const u8 *img, u64 n, u64 *nload);
i64 dom_elf_map(unsigned d, const u8 *img, u64 n);
int dom_copy_from_user(unsigned d, void *dst, u64 va, u64 len);
int dom_copy_to_user(unsigned d, u64 va, const void *src, u64 len);
extern const u8 img_bench[], img_bench_end[];

/* ---- kdev.c ---- */
extern volatile u64 irq_count[4], irq_spurious;
void dev_boot(void);
void dev_irq(unsigned which);
int dev_blk_ok(void);
int dev_net_ok(void);
int dev_gpu_ok(void);
int dev_inp_ok(void);
void cmd_gpuinput(void);
i64 blk_kernel_read(u64 sector, u64 bytes);
i64 blk_kernel_read_timeout(u64 sector, u64 bytes, u64 timeout_ms);
i64 blk_kernel_rw4k_timeout(u64 sector, u8 *buf4k, int is_write, u64 timeout_ms);
i64 dev_io(unsigned d, u64 obj, u64 op, u64 arg, u64 phys);
i64 irq_register(unsigned which, unsigned d);
i64 irq_ack(unsigned which, unsigned d);
i64 irq_take(unsigned which, unsigned d);
void dev_release(unsigned d);
void cmd_irqs(void);
i64 capstone_blk_reset_sync(u64 timeout_ms);
i64 capstone_blk_init(u64 caller_dom_gen);
i64 capstone_blk_io(unsigned d, u64 caller_dom_gen, u64 op, u64 sector, u64 phys, u64 rtok);
int capstone_blk_idle_locked(u64 drv_gen);
i64 capstone_afs_dev_submit_locked(u64 drv_gen, u64 bop, u64 sector, u64 rtok, u64 *out_tok, u64 *out_resv,
                                   int *out_resv_lost);
void capstone_afs_resv_authority_lost_framelocked(void);
void capstone_afs_dev_complete_locked(u64 tok, u64 resv_id, u64 bop, u64 drv_gen, int ok, int reached_dev);
i64 capstone_blk_irq_gate(unsigned which, unsigned d, u64 caller_dom_gen, int is_ack);
i64 capstone_net_irq_gate(unsigned d, u64 caller_dom_gen, int is_ack);
void capstone_net_clear_owner(unsigned d);
void capstone_net_mask_pin(int masked);
i64 capstone_net_reset_sync(u64 timeout_ms);
int capstone_net_reinit_queues(void);
void capstone_blk_close_locked(u64 dying_dom_gen);
void capstone_blk_quarantine_latch_locked(void);
int capstone_dma_quarantined(void);
int capstone_blk_saw_needs_reset(void);
int capstone_blk_saw_cfg_irq(void);
void capstone_blk_clear_owner(unsigned d);
int capstone_gpu_boot_init(void);
void capstone_inp_boot_init(void);
i64 capstone_gpu_commit_user(unsigned d, u32 band, u32 rx, u32 ry, u32 rw, u32 rh, u64 buf_va, u64 timeout_ms);
i64 capstone_gpu_emergency_takeover(u64 timeout_ms);
int capstone_display_quarantined(void);
int capstone_inp_try_pop(void *out32);
int capstone_inp_arm_wait(unsigned d, void *out32, u64 *srf_out);
void capstone_inp_clear_waiter(unsigned d);
#ifdef CAPSTONE_W1_TESTS
void capstone_inp_test_inject_overflow(void);
#endif

/* ---- kcapstone.c ---- */
_Noreturn void capstone_boot_stage1(void);
void capstone_timer_tick(void);
void capstone_cut1_fault(u64 *f, unsigned c, u64 vec);
int capstone_syscall_dispatch(unsigned d, unsigned c, u64 *f);
int capstone_reaper_step(void);
void capstone_inp_wake_slot(unsigned slot);

/* ---- knetbroker.c ---- */
void netbroker_boot_init(void);
int netbroker_step(void);
void netbroker_timer_tick(u64 now_ns);
void netbroker_on_irq(void);
int netbroker_nic_is_live_locked(u64 caller_dom_gen);
void netbroker_nic_set_owner_locked(u64 new_dom_gen);
void netbroker_nic_close_locked(u64 dying_dom_gen);
void netbroker_nic_cut2_post(unsigned slot, u64 dying_dom_gen, int quiesced);
void netbroker_handle_send_from_user(unsigned d, u64 *f, u64 cap, u64 msg, u64 va);
void netbroker_handle_reply_from_files(unsigned d, u64 *f, u64 msg, u64 va, u64 rtok, int t_idx);
i64 netbroker_sys_net_idx(unsigned d, u64 caller_dom_gen, u64 op, u64 arg);

/* ---- Freestanding Typed Alien-S Kernel Core leaves (capstone_kcore_leaves.aln + capstone_kcore2_leaves.aln) ---- */
extern i64 kcore_leaf_gpu_build_cmd(u8 *cmd, i64 clen, i64 op, i64 a0, i64 a1, i64 a2);
extern i64 kcore_leaf_gpu_paint(u8 *fb, i64 flen, u8 *ovl, i64 olen, i64 mode);
extern i64 kcore_leaf_elf_plan_check(const u8 *img, i64 ilen, i64 ph, u8 *used, i64 ulen);
extern i64 kcore_leaf_inp_ring_op(u8 *ring, i64 rlen, u8 *meta, i64 mlen, u8 *ev, i64 elen);
extern i64 kcore_leaf_check_kmaps_pt(const u8 *kpt, i64 klen, const u8 *bounds, i64 blen);
extern i64 kcore_leaf_check_kmaps_pd(const u8 *kpd, i64 pdlen, const u8 *kmmio, i64 mlen, const u8 *meta, i64 tlen);
extern i64 kcore_leaf_sysret_ok(const u8 *frame, i64 flen);
extern i64 kcore_leaf_sysret_selftest(u8 *frame, i64 flen);
extern i64 kcore_leaf_gdt_fill(u8 *g, i64 glen, i64 tss_base, i64 tss_lim);
extern i64 kcore_leaf_ctx_reset(u8 *ctx, i64 clen, const u8 *meta, i64 mlen);
extern i64 kcore_leaf_blk_prep_flush(u8 *q, i64 qlen, i64 dma_base);
extern i64 kcore_leaf_shell_parse_line(const u8 *line, i64 llen, u8 *args, i64 alen);
extern i64 kcore_leaf_shoot_check(const u8 *st, i64 slen, const u8 *info, i64 ilen, i64 nprobe);
extern i64 kcore_leaf_idt_fill(u8 *idt, i64 ilen, const u8 *addrs, i64 alen);
extern i64 kcore_leaf_tss_fill(u8 *tss, i64 tlen, i64 rsp0, i64 ist_base, i64 ist_stride);
extern i64 kcore_leaf_fill_kmaps(u8 *kpt, i64 klen, u8 *kpd, i64 pdlen, const u8 *meta, i64 mlen);
extern i64 kcore_leaf_cpuid_prot_bits(i64 r1_ecx, i64 r7_ebx, i64 r7_ecx, i64 r81_edx, i64 has7);
extern i64 kcore_leaf_ist_ok(const u8 *idt, i64 ilen, const u8 *tss, i64 tlen, i64 ist_base, i64 ncpu);
extern i64 kcore_leaf_kern_util(u8 *buf, i64 blen, i64 op, i64 arg);
extern i64 kcore_leaf_fmt_kv(u8 *out, i64 olen, const u8 *k, i64 klen, i64 val);
extern i64 kcore_leaf_tsc_probe_step(u8 *st_buf, i64 slen, i64 before, i64 after, i64 ap_tsc, i64 round);
extern i64 kcore_leaf_pool_op(u8 *meta, i64 mlen, u8 *owners, i64 olen, i64 op, i64 arg);
extern i64 kcore_leaf_mem_check(i64 nr, i64 va, i64 n, i64 move_pending);
extern i64 kcore_leaf_pt_detach_pool(const u8 *pt, i64 plen, u8 *owners, i64 olen, u8 *out, i64 outlen);
extern i64 kcore_leaf_owner_detach_batch(u8 *owners, i64 olen, u8 *out, i64 outlen, i64 base_pa, i64 wn);
extern i64 kcore_leaf_capstone_blk_init(u8 *mmio, i64 mlen, u8 *q, i64 qlen, i64 qpa);
extern i64 kcore_leaf_gpu_seq_cmd(u8 *cmd, i64 clen, i64 seq, i64 idx);
extern i64 kcore_leaf_net_io_check(i64 up, i64 op, i64 ln, i64 rx_busy, i64 tx_busy, i64 dp1);
extern i64 kcore_leaf_dev_irq_classify(i64 which, i64 isr, i64 st_reg, i64 capm, i64 blk_busy, i64 owner);
extern i64 kcore_leaf_upt_range_ok(const u8 *pt, i64 plen, i64 va, i64 ln, i64 need_w);
extern i64 kcore_leaf_dom_publish_st(u8 *st, i64 slen, i64 d, i64 aff_state, i64 cr3);
extern i64 kcore_leaf_ipc_send_plan(const u8 *ring, i64 rlen, i64 va, i64 move_slots, i64 t_d);
extern i64 kcore_leaf_fpu_detect(i64 r1_ecx, i64 r1_edx, i64 rd_eax, u8 *out, i64 olen);
extern i64 kcore_leaf_parse_boot(const u8 *si, i64 silen, const u8 *cmd, i64 clen, u8 *out, i64 olen);
extern i64 kcore_leaf_shoot_cpu_mask(const u8 *st, i64 slen, i64 ncpu, i64 nprobe);
extern i64 kcore_leaf_sys_check(i64 kind, i64 a, i64 b, i64 c, i64 d);
extern i64 kcore_leaf_as_wire_pt(u8 *pml4, i64 l0, u8 *pdpt, i64 l1, u8 *pd, i64 l2);
extern i64 kcore_leaf_dom_caps_plan(u8 *out, i64 olen, i64 d, i64 parent, i64 capmask, i64 peer);
extern i64 kcore_leaf_uart_char(u8 *line, i64 cap, i64 n, i64 ch);
extern i64 kcore_leaf_dom_table_op(u8 *doms, i64 dlen, const u8 *st, i64 slen, i64 op, i64 arg);
extern i64 kcore_leaf_wait_stopped_cpu(const u8 *pc, i64 plen, const u8 *p, i64 palen);
extern i64 kcore_leaf_shell_check_args(i64 cmd, const u8 *a, i64 alen);
extern i64 kcore_leaf_elf_seg_info(const u8 *img, i64 ilen, i64 i, u8 *out, i64 olen);
extern i64 kcore_leaf_move_transfer(u8 *doms, i64 dlen, u8 *owners, i64 olen, i64 dt, i64 kpa);
extern i64 kcore_leaf_cap_op_plan(const u8 *caps, i64 clen, i64 oid, i64 nr, i64 a_b, i64 mask);
extern i64 kc2_fmt_val(u8 *out, i64 olen, i64 val, i64 kind);
extern i64 kc2_fmt_cpu_row(const u8 *st, i64 slen, const u8 *pc, i64 plen, u8 *out, i64 olen);
extern i64 kc2_fmt_sched(const u8 *st, i64 slen, const u8 *cnts, i64 clen, u8 *out, i64 olen);
extern i64 kc2_fmt_shoot(u8 *full, i64 flen, u8 *ipi, i64 ilen, u8 *out, i64 olen);
extern i64 kc2_fmt_witness(const u8 *st, i64 slen, const u8 *meta, i64 mlen, u8 *out, i64 olen);
extern i64 kc2_fmt_spawn(const u8 *doms, i64 dlen, i64 d, u8 *out, i64 olen);
extern i64 kc2_fmt_dom_report(const u8 *doms, i64 dlen, const u8 *st, i64 slen, u8 *out, i64 olen);
extern i64 kc2_fmt_kern_msg(const u8 *pc, i64 plen, const u8 *meta, i64 mlen, u8 *out, i64 olen);
extern i64 kc2_fmt_prot(const u8 *pc, i64 plen, const u8 *meta, i64 mlen, u8 *out, i64 olen);
extern i64 kc2_fmt_gpuinput(const u8 *v, i64 vlen, const u8 *evt, i64 elen, u8 *out, i64 olen);
extern i64 kc2_record_cpu_prot(u8 *pc, i64 plen, i64 c, const u8 *regs, i64 rlen);
extern i64 kc2_shoot_verify_final(const u8 *st, i64 slen, const u8 *pc, i64 plen, i64 ncpu, i64 nprobe);
extern i64 kc2_mem_unmap_walk(u8 *pt, i64 plen, u8 *owners, i64 olen, u8 *out, i64 outlen);
extern i64 kc2_dom_legacy_recv(u8 *doms, i64 dlen, u8 *f, i64 flen, const u8 *out, i64 olen);
extern i64 kc2_dom_spawn_finish(u8 *doms, i64 dlen, u8 *st, i64 slen, const u8 *args, i64 alen);
extern i64 kc2_kdev_state_op(u8 *ks, i64 klen, i64 op, i64 a0, i64 a1, i64 a2);
extern i64 kc2_kdev_blk_io_check(const u8 *ks, i64 klen, i64 d_op, i64 caller_gen, i64 sector);
extern i64 kc2_gpuinput_cap32_plan(u8 *out, i64 olen);
extern i64 kc2_inp_inject_ovf(u8 *ring, i64 rlen, u8 *meta, i64 mlen, i64 t_us);
extern i64 kc2_kdev_irq_op(u8 *lines, i64 llen, i64 op_w, i64 a0, i64 a1);
extern i64 kc2_kern_trap_timer(u8 *st, i64 slen, u8 *pc, i64 plen, u8 *meta, i64 mlen);
extern i64 kc2_dom_misc_op(u8 *doms, i64 dlen, u8 *st, i64 slen, i64 op_d, i64 a01);
extern i64 kc2_elf_page_copy(const u8 *img, i64 ilen, u8 *dst, i64 dlen, const u8 *seg, i64 slen);
extern i64 kc2_shell_shoot_arm(u8 *doms, i64 dlen, u8 *st, i64 slen, i64 d, i64 hw);
extern i64 kc2_dom_copy_step(const u8 *pt, i64 plen, u8 *out, i64 olen);
extern i64 kc2_dom_fault_record(u8 *doms, i64 dlen, const u8 *pt, i64 plen, const u8 *meta, i64 mlen);
extern i64 kc2_fmt_shell_msg(u8 *out, i64 olen, i64 mid);
extern i64 kc2_kdev_gpu_commit_prep(u8 *out, i64 olen);

/* ---- kshell.c ---- */
_Noreturn void shell_loop(void);
#endif
