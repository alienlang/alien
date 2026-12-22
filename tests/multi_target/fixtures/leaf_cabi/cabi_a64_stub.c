/* tests/multi_target/fixtures/leaf_cabi/cabi_a64_stub.c
 * Shared minimal freestanding Linux AArch64 _start + pthread/TLS-counter stub for Pure-Alien leaf_cabi hosts, plus the
 * Test #11 per-PC SIGALRM probe (qemu-aarch64 -one-insn-per-tb delivers a pending signal at any instruction boundary).
 * Only async-signal-context code lives here (handler, AArch64 store decoder, raw rt_sigaction / setitimer); driving
 * loops, references, and verdicts live in host_pc_a64.aln and host_w4a3_a64.aln. */
typedef unsigned long u64;
typedef long i64;
typedef unsigned u32;
typedef unsigned char u8;
u64 entry_sp;
static void *g_tls[16];
static unsigned g_next_key = 1;
static unsigned g_tls_reads;

__asm__(
  ".text\n.global _start\n_start:\n"
  " mov x0, sp\n adrp x1, entry_sp\n str x0, [x1, :lo12:entry_sp]\n"
  " ldr x0, [sp]\n add x1, sp, #8\n add x2, x1, x0, lsl #3\n add x2, x2, #8\n"
  " bl main\n mov x8, #94\n svc #0\n"
);

u64 pthread_self(void) { return 1; }
int pthread_getattr_np(u64 t, void *a) { (void)t; (void)a; return 0; }
int pthread_attr_getstack(void *a, void **b, u64 *n) { (void)a; *n = 4ul << 20; *b = (void *)((entry_sp & ~4095ul) - *n); return 0; }
int pthread_attr_destroy(void *a) { (void)a; return 0; }
int pthread_key_create(unsigned *k, void (*d)(void *)) { (void)d; *k = g_next_key++; return 0; }
int pthread_key_delete(unsigned k) { if (k < 16) g_tls[k] = 0; return 0; }
void *pthread_getspecific(unsigned k) { g_tls_reads++; return (k < 16) ? g_tls[k] : 0; }
int pthread_setspecific(unsigned k, const void *p) { if (k < 16) g_tls[k] = (void *)p; return 0; }
int pthread_join(u64 t, void **r) { (void)t; if (r) *r = 0; return 0; }
char *getenv(const char *k) { (void)k; return 0; }
u64 getauxval(u64 t) { (void)t; return 0; }
unsigned cabi_tls_reads(void) { return g_tls_reads; }
int cabi_is_fs(void) { return 1; }
long cabi_mt_tick(void) { return 0; }
int cabi_run_mt_wk(int n, long exp_ticks) { (void)n; (void)exp_ticks; return 0; }

#define NSF 4
#define NWORDS 256
static u64 sf_lo[NSF], sf_hi[NSF], sf_sp0_addr, sf_stk_lo, sf_stk_hi;
static int sf_nr, sf_decode;
static volatile u8 sf_hit[NSF][NWORDS];
static volatile u64 sf_n, sf_depth[NSF], sf_below_hits, sf_below_pc;

void cabi_sig_restorer(void);
__asm__(".text\n.global cabi_sig_restorer\ncabi_sig_restorer:\n mov x8,#139\n svc #0\n");

static long sys4(long n, long a, long b, long c, long d) {
  register long x8 __asm__("x8") = n, x0 __asm__("x0") = a, x1 __asm__("x1") = b, x2 __asm__("x2") = c, x3 __asm__("x3") = d;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x3), "r"(x8) : "memory");
  return x0;
}

/* Defined sign extension of the low `bits` bits of v (two's complement, unsigned arithmetic only). */
static u64 sext(u64 v, unsigned bits) {
  u64 m = 1ul << (bits - 1u);
  return ((v & ((m << 1) - 1u)) ^ m) - m;
}

/* 1 when the AArch64 instruction at pc stores to [lo, hi) strictly below the effective (post-writeback) sp, or
 * misaligns sp on a pre-decrement sp push: STP/STNP, STR/STUR (imm12, simm9 pre/post/unscaled, reg-offset), every
 * LSE atomic (incl. the acquire / release ldadda / ldaddl / ldaddal forms, excluding the LDAPR load), and the
 * store-exclusive / store-release / CAS (incl. casa) family. All address arithmetic is unsigned 64-bit. */
int cabi_sig_store_below_sp(u64 pc, const u64 *regs, u64 sp, u64 lo, u64 hi) {
  u32 w = *(const u32 *)pc, rn = (w >> 5) & 31u;
  u64 base = (rn == 31u) ? sp : regs[rn], ea = base, nsp = sp;
  if ((w & 0x3a000000u) == 0x28000000u && ((w >> 22) & 1u) == 0u) {
    u32 opc = (w >> 30) & 3u, v = (w >> 26) & 1u, mode = (w >> 23) & 3u;
    u64 off = sext((w >> 15) & 0x7fu, 7u) << (v ? (2u + opc) : (2u + (opc >> 1)));
    ea = (mode == 1u) ? base : base + off;
    if (rn == 31u && (mode == 1u || mode == 3u)) nsp = sp + off;
    if (rn == 31u && mode == 3u && ((w >> 21) & 1u) && (nsp & 15u) != 0) return 1;
  } else if ((w & 0x3a000000u) == 0x38000000u) {
    u32 sz = (w >> 30) & 3u, v = (w >> 26) & 1u, opc = (w >> 22) & 3u, sc = (v && opc == 2u) ? 4u : sz;
    int atomic = !v && !((w >> 24) & 1u) && ((w >> 21) & 1u) && (w & 0x00000c00u) == 0u;
    if (atomic && (w & 0x0000f000u) == 0x0000c000u) return 0; /* LDAPR: o3 = 1, opc = 100 is a load */
    if (!atomic && !((!v && opc == 0u) || (v && (opc == 0u || (opc == 2u && sz == 0u))))) return 0;
    if ((w >> 24) & 1u) {
      ea = base + (((u64)((w >> 10) & 0xfffu)) << sc);
    } else if (!((w >> 21) & 1u)) {
      u32 m = (w >> 10) & 3u;
      u64 imm9 = sext((w >> 12) & 0x1ffu, 9u);
      ea = (m == 1u) ? base : base + imm9;
      if (rn == 31u && (m == 1u || m == 3u)) nsp = sp + imm9;
      if (rn == 31u && m == 3u && ((w >> 20) & 1u) && (nsp & 15u) != 0) return 1;
    } else if ((w & 0x00000c00u) == 0x00000800u) {
      u32 rm = (w >> 16) & 31u, opt = (w >> 13) & 7u;
      u64 idx = (rm == 31u) ? 0u : regs[rm];
      if (opt == 2u) idx = (u64)(u32)idx; else if (opt == 6u) idx = sext(idx, 32u);
      ea = base + (idx << (((w >> 12) & 1u) ? sc : 0u));
    }
  } else if ((w & 0x3f000000u) == 0x08000000u) {
    /* L = 0: STXR / STLXR / STLR / STXP / STLXP. L = 1 stores only for the CAS forms (L = acquire): bit 21 with
     * bit 23 (CAS / CASA / CASAL, any size) or with bit 31 clear (pair CASP / CASPA / CASPAL); LDXR / LDAXR / LDAR and
     * the bit-31 LDXP / LDAXP pairs stay loads. */
    if (((w >> 22) & 1u) && !(((w >> 21) & 1u) && (((w >> 23) & 1u) || !((w >> 31) & 1u)))) return 0;
  } else {
    return 0;
  }
  return ea >= lo && ea < hi && ea < nsp;
}

static void sf_handler(int s, void *si, void *uc) {
  const u64 *regs = (const u64 *)((const char *)uc + 184);
  u64 sp = *(const u64 *)((const char *)uc + 432), pc = *(const u64 *)((const char *)uc + 440);
  (void)s; (void)si;
  sf_n++;
  for (int k = 0; k < sf_nr; k++) {
    if (pc < sf_lo[k] || pc >= sf_hi[k]) continue;
    sf_hit[k][(pc - sf_lo[k]) >> 2] = 1;
    if (sf_sp0_addr) {
      u64 sp0 = *(volatile u64 *)sf_sp0_addr;
      if (sp0 >= sp && sp0 - sp > sf_depth[k]) sf_depth[k] = sp0 - sp;
    }
    if (sf_decode && cabi_sig_store_below_sp(pc, regs, sp, sf_stk_lo, sf_stk_hi)) {
      sf_below_hits++;
      if (!sf_below_pc) sf_below_pc = pc;
    }
  }
}

/* Register fast range [lo, hi) (at most NWORDS instructions): its index, or -1. */
int cabi_sig_add(u64 lo, u64 hi) {
  if (sf_nr >= NSF || hi <= lo || hi - lo > 4u * NWORDS) return -1;
  sf_lo[sf_nr] = lo;
  sf_hi[sf_nr] = hi;
  return sf_nr++;
}

/* Install the handler and a 20 us ITIMER_REAL; sp0_addr (0 = none) names the probe's saved entry sp for depth
 * tracking and decode enables the below-sp store decoder. 0 on success. */
int cabi_sig_start(u64 sp0_addr, int decode) {
  struct { void *h; u64 flags; void *restorer; u64 mask; } act = { (void *)sf_handler, 0x14000004ul, (void *)cabi_sig_restorer, 0 };
  long itv[4] = { 0, 20, 0, 20 };
  sf_sp0_addr = sp0_addr;
  sf_decode = decode;
  sf_stk_lo = (entry_sp & ~4095ul) - (4ul << 20);
  sf_stk_hi = entry_sp + 4096u;
  if (sys4(134, 14, (long)&act, 0, 8) != 0) return -1;
  return (int)sys4(103, 0, (long)itv, 0, 0);
}

/* Disarm the timer. */
void cabi_sig_stop(void) {
  long z[4] = { 0, 0, 0, 0 };
  (void)sys4(103, 0, (long)z, 0, 0);
}

/* 1 when instruction word i of range k is a non-NOP, non-zero word never interrupted (2 when it was hit, 0 skip). */
int cabi_sig_word(int k, u64 i) {
  if (k < 0 || k >= sf_nr || i >= (sf_hi[k] - sf_lo[k]) / 4u) return 0;
  u32 w = ((const u32 *)sf_lo[k])[i];
  if (w == 0xd503201fu || w == 0) return 0;
  return sf_hit[k][i] ? 2 : 1;
}

u64 cabi_sig_count(void) { return sf_n; }
u64 cabi_sig_below_hits(void) { return sf_below_hits; }
u64 cabi_sig_below_pc(void) { return sf_below_pc; }
u64 cabi_sig_depth(int k) { return (k >= 0 && k < sf_nr) ? sf_depth[k] : ~0ul; }
u64 cabi_sig_stk_lo(void) { return sf_stk_lo; }
u64 cabi_sig_stk_hi(void) { return sf_stk_hi; }
