/* Freestanding syscall/leaf-call bridge (<50 LOC) for tests/crypto/fixtures/chacha_leaf_probe.aln. */
typedef unsigned long u64; typedef unsigned int u32; typedef unsigned char u8;
extern long probe_step(u8 *ws, long wslen, const u8 *elf, u8 *code, const u8 *a1, const u8 *a2);
#if defined(__x86_64__)
static long sys6(long n, long a, long b, long c, long d, long e, long f) {
  long r; register long r10 __asm__("r10") = d, r8 __asm__("r8") = e, r9 __asm__("r9") = f;
  __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b), "d"(c), "r"(r10), "r"(r8), "r"(r9) : "rcx", "r11", "memory");
  return r;
}
static u64 call_leaf(u64 fn, u64 *ctx) { return ((u64 (*)(u64 *))fn)(ctx); }
static void cpu_info(u64 *w) {
  u32 a, b, c, d, r7b, xlo = 0, xhi = 0;
  __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(1u), "c"(0u));
  __asm__ volatile("cpuid" : "=a"(a), "=b"(r7b), "=c"(b), "=d"(d) : "a"(7u), "c"(0u));
  if (c & (1u << 27)) __asm__ volatile("xgetbv" : "=a"(xlo), "=d"(xhi) : "c"(0u));
  w[1] = c; w[2] = r7b; w[3] = xlo; (void)xhi;
}
__asm__(".globl _start\n_start:\n\tmov %rsp, %rdi\n\tand $-16, %rsp\n\tcall cmain\n\thlt\n");
#elif defined(__aarch64__)
static long sys6(long n, long a, long b, long c, long d, long e, long f) {
  register long x8 __asm__("x8") = n, x0 __asm__("x0") = a, x1 __asm__("x1") = b, x2 __asm__("x2") = c,
                x3 __asm__("x3") = d, x4 __asm__("x4") = e, x5 __asm__("x5") = f;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5) : "memory");
  return x0;
}
static u64 call_leaf(u64 fn, u64 *ctx) {
  static u64 tcblk[64]; register u64 x0 __asm__("x0") = (u64)ctx, x9 __asm__("x9") = fn, x10 __asm__("x10") = (u64)tcblk;
  __asm__ volatile("stp x28, x30, [sp, #-16]!\n\tmov x28, x10\n\tblr x9\n\tldp x28, x30, [sp], #16" : "+r"(x0), "+r"(x9), "+r"(x10) :
                   : "x1","x2","x3","x4","x5","x6","x7","x8","x11","x12","x13","x14","x15","x16","x17","v0","v1","v2","v3",
                     "v4","v5","v6","v7","v16","v17","v18","v19","v20","v21","v22","v23","v24","v25","v26","v27","v28","v29","v30","v31","memory","cc");
  return x0;
}
static void cpu_info(u64 *w) { w[4] = 1; }
__asm__(".globl _start\n_start:\n\tmov x0, sp\n\tbl cmain\n\tbrk #0\n");
#else
#error "x86-64 or AArch64 only"
#endif
__attribute__((used)) static void cmain(long *sp) {
  static u64 ws[16384]; u8 *code = 0; const u8 *elf = 0;
  const u8 *a1 = sp[0] >= 2 ? (const u8 *)sp[2] : 0, *a2 = sp[0] >= 3 ? (const u8 *)sp[3] : 0;
  ws[0] = (u64)ws; cpu_info(ws);
  for (;;) {
    long op = probe_step((u8 *)ws, (long)sizeof ws, elf, code, a1, a2);
    if (op == 1) {
      long r = sys6((long)ws[2], (long)ws[3], (long)ws[4], (long)ws[5], (long)ws[6], (long)ws[7], (long)ws[8]);
      ws[1] = (u64)r; if (!(r < 0 && r > -4096) && ws[9]) { if (ws[9] == 1) elf = (const u8 *)r; else code = (u8 *)r; }
    } else if (op == 2) ws[1] = call_leaf(ws[2], (u64 *)ws[3]); else return;
  }
}
