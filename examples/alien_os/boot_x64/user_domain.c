/* Single-vCPU Ring-0 formal-anchored boundary and ABI locks for user domains.
 * User init, arch probe, scheduler loop (ud_run), page release, syscall action dispatch,
 * user fault, KV service, and shell commands run in Pure Alien (boot_ud_emit.aln -> ud-core.o)
 * and dual-arch --strict-unpriv Typed Alien-S leaves (boot_extra_leaves*.aln). */
#include "user_domain.h"
#include "alienfs.h"

#define PAGE 4096u
#define RAM_PAGES 2048u
#define NPROC 4u
#define NFRAME 64u
#define NCAP 8u
#define ELF_END USER_MOVE
#define WRITE UINT64_C(2)
#define NX (UINT64_C(1) << 63)
#define USER_FLAGS UINT64_C(0x8d5) /* Arithmetic flags only; no IOPL, TF, DF, AC or IF. */

_Static_assert(USER_KEY_BYTES == ALIENFS_KEY_MAX && USER_VALUE_BYTES == ALIENFS_VALUE_MAX &&
                   sizeof(struct kv_request) <= PAGE,
               "kernel and service agree on filesystem limits");
_Static_assert(USER_BASE < ELF_END && ELF_END <= USER_STACK && USER_STACK < USER_TOP &&
                   ((USER_BASE | ELF_END | USER_STACK | USER_TOP) & (PAGE - 1)) == 0 &&
                   ELF_END - USER_BASE <= 32u * PAGE && USER_TOP - USER_BASE <= 512u * PAGE,
               "ELF page mask and user page table cover their entire address windows");
_Static_assert(DEMO_SEND < 256 && DEMO_SEND_WRITE < 256 && DEMO_RECV < 256 && BENCH_SYS < 256 &&
                   BENCH_SEND < 256 && BENCH_RECV < 256 && ROGUE_UMIP < 256 && KV_TEST_BUDGET < 256,
               "user role enum values must fit in 8-bit ud_aln_proc_op metadata");
_Static_assert(ROGUE_KERNEL == 6 && ROGUE_SIBLING == 7 && ROGUE_RX_WRITE == 8 && ROGUE_NX == 9 &&
                   DEMO_SEND_WRITE == 10 && ROGUE_DIVIDE == 11 && SEGMENT_SET == 12 &&
                   SEGMENT_CHECK == 13 && KV_TEST_BUDGET == 14 && ROGUE_POINTERS == 15 &&
                   ROGUE_FLAGS == 16 && ROGUE_UMIP == 17 &&
                   USER_TOKEN == UINT64_C(0x2ca5815ece9b3147),
               "user_role enum values and USER_TOKEN must match boot_el0_emit.aln");

extern int64_t boot_wrmsr(int64_t, int64_t);
extern int64_t ud5_buf_op(uint8_t *, uint64_t, uint8_t *, uint64_t, uint8_t *, uint64_t);
extern void ud_init_phase1(void), ud_init_phase2(void);

struct user_regs {
  uint64_t rax, rbx, rdx, rsi, rdi, rbp, r8, r9, r10, r12, r13, r14, r15, rip, flags, rsp;
};
_Static_assert(sizeof(struct user_regs) == 128 && offsetof(struct user_regs, rax) == 0 &&
                   offsetof(struct user_regs, rdx) == 16 && offsetof(struct user_regs, rsi) == 24 &&
                   offsetof(struct user_regs, rdi) == 32 &&
                   offsetof(struct user_regs, rip) == 104 &&
                   offsetof(struct user_regs, flags) == 112 &&
                   offsetof(struct user_regs, rsp) == 120,
               "assembly syscall/spill layout");

struct entry_data {
  uintptr_t kernel_sp, user_sp;
};
_Static_assert(offsetof(struct entry_data, user_sp) == 8, "SWAPGS entry layout");
struct cap {
  uint64_t handle, parent, generation;
  unsigned rights, target;
};
struct process {
  struct entry_data entry;
  struct user_regs regs;
  struct cap caps[NCAP];
  uint64_t generation, next_handle, message, y, moves;
  int64_t state, status, full, quiet_fault;
  const char *name;
};
struct ud_ctx {
  uint8_t out[160];
  uint64_t act[8], args[36];
  struct kv_request req, rep;
  uint64_t phase, op, v[6];
  uint64_t pcid, cr4_prot, dirty_traps, dirty_flag_bits, flag_leaks, umip_vec, pages_va, ret_mode;
};
extern int ud_syscall_tail(struct process *, struct user_regs *, uint64_t, int64_t, int64_t);

/* Physical addresses are identity aliases reachable only from supervisor mode. */
_Alignas(PAGE) uint64_t ud_kernel_pt[RAM_PAGES / 512][512];
_Alignas(PAGE) uint64_t ud_table[NPROC][4][512] __attribute__((section(".bss.cold")));
_Alignas(PAGE) uint8_t ud_pages[NFRAME][PAGE] __attribute__((section(".bss.cold")));
_Alignas(PAGE) uint8_t ud_stacks[NPROC][2 * PAGE] __attribute__((section(".bss.cold")));
uint8_t ud_elf_test_copy[16384] __attribute__((section(".bss.cold")));
uint8_t ud_owners[NFRAME], ud_pbuf[2048] __attribute__((section(".bss.cold")));
struct process ud_proc[NPROC], *ud_running;
struct ud_ctx ud_uctx __attribute__((section(".bss.cold")));

_Static_assert(
    sizeof(struct process) == 480 && sizeof(ud_proc) == 1920 &&
        offsetof(struct process, regs) == 16 && offsetof(struct process, caps) == 144 &&
        offsetof(struct process, generation) == 400 &&
        offsetof(struct process, next_handle) == 408 && offsetof(struct process, message) == 416 &&
        offsetof(struct process, y) == 424 && offsetof(struct process, moves) == 432 &&
        offsetof(struct process, state) == 440 && offsetof(struct process, status) == 448 &&
        offsetof(struct process, full) == 456 && offsetof(struct process, quiet_fault) == 464 &&
        offsetof(struct process, name) == 472 && sizeof(ud_pages) == 262144 &&
        sizeof(ud_table) == 65536 && sizeof(struct cap) == 32 &&
        offsetof(struct cap, handle) == 0 && offsetof(struct cap, parent) == 8 &&
        offsetof(struct cap, generation) == 16 && offsetof(struct cap, rights) == 24 &&
        offsetof(struct cap, target) == 28 && sizeof(struct kv_request) == 320 &&
        offsetof(struct kv_request, key_len) == 0 && offsetof(struct kv_request, value_len) == 8 &&
        offsetof(struct kv_request, cursor) == 16 && offsetof(struct kv_request, result) == 24 &&
        SYS_FS_PUT == 7 && SYS_FS_GET == 8 && SYS_FS_LIST == 9 && SYS_FS_DEL == 12 &&
        USER_KEY_BYTES == 32 && USER_VALUE_BYTES == 256 && ALIENFS_RECORDS == 127 &&
        ROGUE_KERNEL == 6 && ROGUE_UMIP == 17 && USER_BENCH_STEPS == 256u &&
        USER_SCHED_ROUNDS == 264u && USER_BASE == 0x40000000u && USER_MOVE == 0x40010000u &&
        USER_STACK == 0x4001f000u && USER_TOP == 0x40020000u && NFRAME == 64u && RAM_PAGES == 2048u,
    "struct process, cap, kv_request, and VM ABI must match ud_aln_* leaves");
_Static_assert(sizeof(struct ud_ctx) == 1280 && offsetof(struct ud_ctx, out) == 0 &&
                   offsetof(struct ud_ctx, act) == 160 && offsetof(struct ud_ctx, args) == 224 &&
                   offsetof(struct ud_ctx, req) == 512 && offsetof(struct ud_ctx, rep) == 832 &&
                   offsetof(struct ud_ctx, phase) == 1152 && offsetof(struct ud_ctx, op) == 1160 &&
                   offsetof(struct ud_ctx, v) == 1168 && offsetof(struct ud_ctx, pcid) == 1216 &&
                   offsetof(struct ud_ctx, cr4_prot) == 1224 &&
                   offsetof(struct ud_ctx, dirty_traps) == 1232 &&
                   offsetof(struct ud_ctx, dirty_flag_bits) == 1240 &&
                   offsetof(struct ud_ctx, flag_leaks) == 1248 &&
                   offsetof(struct ud_ctx, umip_vec) == 1256 &&
                   offsetof(struct ud_ctx, pages_va) == 1264 &&
                   offsetof(struct ud_ctx, ret_mode) == 1272,
               "struct ud_ctx ABI layout must match ud5_* leaves and boot_ud_emit.aln");

static void wrmsr(uint32_t n, uint64_t value) { (void)boot_wrmsr((int64_t)n, (int64_t)value); }
static unsigned id(const struct process *p) { return (unsigned)(p - ud_proc); }
static uint64_t *pte(const struct process *p, uint64_t va) {
  return &ud_table[id(p)][3][(va - USER_BASE) / PAGE];
}

void os_user_init(void) {
  ud_init_phase1();
  wrmsr(0xc0000084, UINT64_C(0x3f7fd5)); /* IA32_FMASK: clear architectural user flags. */
  ud_init_phase2();
}

/* Check a complete one-page user span before doing any I/O, then use its supervisor alias. */
static void *user_span(const struct process *p, uint64_t va, size_t n, uint64_t required) {
  if (va < USER_BASE || va >= USER_TOP || n > PAGE - (va & (PAGE - 1)))
    return NULL;
  uint64_t args[7] = {va, n, required, (uintptr_t)ud_pages, id(p) + 1u, 0, 10};
  int64_t pa = ud5_buf_op((uint8_t *)ud_table[id(p)][3], sizeof(ud_table[0][3]), ud_owners,
                          sizeof ud_owners, (uint8_t *)args, sizeof args);
  return pa ? (void *)(uintptr_t)pa : NULL;
}
void *ud_user_span(const struct process *p, uint64_t va, size_t n, uint64_t req) {
  return user_span(p, va, n, req);
}

/* SYSRET faults in Ring 0 on some CPUs if RCX is noncanonical; check canonical windows & PTEs. */
static int valid_return(const struct process *p, uint64_t rip, uint64_t rsp) {
  return user_span(p, rip, 1, 0) && !(*pte(p, rip) & (NX | WRITE)) && rsp > USER_STACK &&
         rsp <= USER_TOP && user_span(p, rsp - 1, 1, WRITE);
}
int ud_valid_return(const struct process *p, uint64_t rip, uint64_t rsp) {
  return valid_return(p, rip, rsp);
}

int os_user_syscall(struct user_regs *r) {
  if (!os_supervisor_flags_ok()) {
    os_note_entry_flag_leak();
    os_panic("syscall entry flags");
  }
  struct process *p = ud_running;
  if (!p)
    os_panic("syscall outside user dispatch");
  os_note_dirty_trap(r->flags);
  uint64_t op = r->rax;
  int64_t smeta = (int64_t)id(p) | ((int64_t)op << 8);
  int64_t bad = valid_return(p, r->rip, r->rsp) ? 0 : (1 << 24);
  r->flags = (r->flags & USER_FLAGS) | 2;
  return ud_syscall_tail(p, r, op, smeta, bad);
}
