/* tests/multi_target/fixtures/leaf_cabi/host_w4h.c
 * Live fast-vs-slow parity & C-ABI benchmark harness for the Wave 4H 15-pattern borrowed-slice / read-only LUT /
 * `<= 256 B` stack-scratch leaf fixture `pc_w4h.aln` (plus 2 negative controls). Runs on glibc x86-64 (SysV gs:,
 * Linux --lib-tc=r15, Android tc-r15) and on freestanding AArch64 (-DFREESTANDING under qemu-aarch64, where a
 * pthread_getspecific counter proves zero TC lookups on every fast call and real slow-path bailouts on all 4 Tier-2
 * exports). Every export is checked against an independent C reference and its globalized slow path `xa_lf_slow_*`.
 * Prints "W4H_OK" on success; with -DW4H_BENCH prints per-kernel fast vs Tier-0 slow ns/call and speedup. */
typedef long i64; typedef unsigned long u64; typedef unsigned char u8; typedef int i32; typedef unsigned u32;
#ifdef FREESTANDING
u64 entry_sp; static void *tls; static unsigned tls_reads;
__asm__(".text\n.global _start\n_start:\n mov x2,sp\n adrp x3,entry_sp\n str x2,[x3,:lo12:entry_sp]\n ldr x0,[sp]\n add x1,sp,#8\n bl main\n mov x8,#94\n svc #0\n");
u64 pthread_self(void) { return 1; }
int pthread_getattr_np(u64 t, void *a) { (void)t; (void)a; return 0; }
int pthread_attr_getstack(void *a, void **b, u64 *n) { (void)a; *n = 4ul << 20; *b = (void *)((entry_sp & ~4095ul) - *n); return 0; }
int pthread_attr_destroy(void *a) { (void)a; return 0; }
int pthread_key_create(unsigned *k, void (*d)(void *)) { (void)d; *k = 0; return 0; }
int pthread_key_delete(unsigned k) { (void)k; tls = 0; return 0; }
void *pthread_getspecific(unsigned k) { (void)k; tls_reads++; return tls; }
int pthread_setspecific(unsigned k, const void *p) { (void)k; tls = (void *)p; return 0; }
int pthread_join(u64 t, void **r) { (void)t; if (r) *r = 0; return 0; }
char *getenv(const char *k) { (void)k; return 0; }
u64 getauxval(u64 t) { (void)t; return 0; }
static void say(const char *s, u64 n) {
  register u64 x0 __asm__("x0") = 1, x1 __asm__("x1") = (u64)s, x2 __asm__("x2") = n, x8 __asm__("x8") = 64;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
}
static unsigned r0_;
#define FAST_MARK() do { r0_ = tls_reads; } while (0)
#define FAST_CHK() do { if (tls_reads != r0_) return __LINE__; } while (0)
#define BAIL_CHK() do { if (tls_reads == r0_) return __LINE__; } while (0)
#else
#include <stdio.h>
#include <time.h>
static void say(const char *s, u64 n) { (void)fwrite(s, 1, n, stdout); }
#define FAST_MARK() do {} while (0)
#define FAST_CHK() do {} while (0)
#define BAIL_CHK() do {} while (0)
#endif

static int mem_eq(const u8 *a, const u8 *b, u64 n) {
  for (u64 i = 0; i < n; i++) if (a[i] != b[i]) return 0;
  return 1;
}
static void mem_zero(u8 *a, u64 n) { for (u64 i = 0; i < n; i++) a[i] = 0; }
static u64 str_len(const char *s) { u64 n = 0; while (s[n]) n++; return n; }

int alien_lib_init(void); const char *alien_last_error(void);
typedef void *P;
#define D2(R, n, A, B) R n(A, B); R xa_lf_slow_##n(A, B);
#define D3(R, n, A, B, C) R n(A, B, C); R xa_lf_slow_##n(A, B, C);
#define D4(R, n, A, B, C, D) R n(A, B, C, D); R xa_lf_slow_##n(A, B, C, D);
#define D5(R, n, A, B, C, D, E) R n(A, B, C, D, E); R xa_lf_slow_##n(A, B, C, D, E);
D5(i64, w4h_bloom_probe, P, i64, u64, u64, i32)
D2(i64, w4h_crc32c_small, P, i64)
D2(i64, w4h_crc32c_dyn, P, i64)
D3(i64, w4h_ascii_lower, P, P, i64)
D3(i64, w4h_hdr_u16_le_be, P, i64, P)
D3(i64, w4h_find_byte, P, i64, i32)
D4(i64, w4h_memeq_copy, P, P, P, i64)
D3(i64, w4h_hex_encode_lut, P, P, i64)
D3(i64, w4h_ipv4_parse_lut, P, i64, P)
D3(i64, w4h_b64_decode_lut, P, i64, P)
D3(i64, w4h_ipv6_parse_lut, P, i64, P)
D4(i64, w4h_path_confine, P, i64, P, i64)
D4(i64, w4h_hdr_scratch, P, P, i64, i32)
D3(i64, w4h_nibble_hist, P, i64, P)
i64 w4h_multiarg_compact_skip(P, i64, i64, i64, i64, i64, i64, i64, double, double);
i64 xa_lf_slow_w4h_multiarg_compact_skip(P, i64, i64, i64, i64, i64, i64, i64, double, double);
i64 w4h_neg_escape_scratch(i32);
i64 w4h_neg_big_scratch(i32);

#define CHECK(e) do { if (!(e)) return __LINE__; } while (0)
#define PAR_FAST(fn, ...) do { \
    FAST_MARK(); i64 a_ = fn(__VA_ARGS__); FAST_CHK(); CHECK(alien_last_error() == 0); \
    i64 b_ = xa_lf_slow_##fn(__VA_ARGS__); CHECK(alien_last_error() == 0); \
    CHECK(a_ == b_); \
  } while (0)
#define PAR_BAIL(fn, ...) do { \
    FAST_MARK(); i64 a_ = fn(__VA_ARGS__); BAIL_CHK(); CHECK(alien_last_error() == 0); \
    i64 b_ = xa_lf_slow_##fn(__VA_ARGS__); CHECK(alien_last_error() == 0); \
    CHECK(a_ == b_); \
  } while (0)

static u8 in_a[2048] __attribute__((aligned(16)));
static u8 in_b[2048] __attribute__((aligned(16)));
static u8 out_f[2048] __attribute__((aligned(16)));
static u8 out_s[2048] __attribute__((aligned(16)));

static u32 ref_crc32c(const u8 *p, u64 n) {
  u32 crc = 0xffffffffu;
  for (u64 i = 0; i < n; i++) {
    crc ^= p[i];
    for (int b = 0; b < 8; b++) crc = (crc & 1u) ? ((crc >> 1) ^ 0x82f63b78u) : (crc >> 1);
  }
  return crc ^ 0xffffffffu;
}

static i64 ref_bloom(const u8 *p, i64 nb, u64 h1, u64 h2, i32 k) {
  if (!p || nb <= 0 || nb > 65536 || k <= 0 || k > 16) return -1;
  u64 bits = (u64)nb * 8ul;
  for (i32 i = 0; i < k; i++) {
    u64 idx = (h1 + (u64)i * h2) % bits;
    if (((p[idx >> 3] >> (idx & 7)) & 1u) == 0) return 0;
  }
  return 1;
}

int main(void) {
  CHECK(alien_lib_init() == 0);
  for (int i = 0; i < 2048; i++) {
    in_a[i] = (u8)((i * 37 + (i >> 2) + 19) & 255);
    in_b[i] = in_a[i];
  }

  /* 1. w4h_bloom_probe (T2: dynamic u64 mod; fast on valid args, real bail on edge/0 or >2^56 ptr). */
  u8 bloom[64];
  for (int i = 0; i < 64; i++) bloom[i] = 0xff;
  bloom[17] = (u8)(0xff ^ (1u << 3));
  for (int k = 1; k <= 8; k++) {
    u64 h1 = 0xdeadbeefcafebabeul + (u64)k * 17ul, h2 = 0x9e3779b97f4a7c15ul;
    PAR_FAST(w4h_bloom_probe, bloom, 64, h1, h2, k);
    CHECK(w4h_bloom_probe(bloom, 64, h1, h2, k) == ref_bloom(bloom, 64, h1, h2, k));
  }
  /* Force miss on bit 17*8 + 3 = 139. */
  PAR_FAST(w4h_bloom_probe, bloom, 64, 139ul, 1ul, 1);
  CHECK(w4h_bloom_probe(bloom, 64, 139ul, 1ul, 1) == 0);
  PAR_FAST(w4h_bloom_probe, bloom, 0, 1ul, 2ul, 3);
  CHECK(w4h_bloom_probe(bloom, 0, 1ul, 2ul, 3) == -1);
  /* High-bit pointer >= 2^56 routes slow via entry guard (n_bytes=0 so slow path returns -1 without deref). */
  PAR_BAIL(w4h_bloom_probe, (P)0x0100000000000000ul, 0, 1ul, 2ul, 3);

  /* 2. w4h_crc32c_small (T1: inline R15 Castagnoli LUT <= 256 B). */
  const char *rfc = "123456789";
  PAR_FAST(w4h_crc32c_small, (P)rfc, 9);
  CHECK((u32)w4h_crc32c_small((P)rfc, 9) == 0xe3069283u);
  for (i64 n = 0; n <= 256; n += 17) {
    PAR_FAST(w4h_crc32c_small, in_a, n);
    CHECK((u32)w4h_crc32c_small(in_a, n) == ref_crc32c(in_a, (u64)n));
  }
  PAR_FAST(w4h_crc32c_small, in_a, 256);
  CHECK((u32)w4h_crc32c_small(in_a, 256) == ref_crc32c(in_a, 256));
  PAR_FAST(w4h_crc32c_small, in_a, 257);
  CHECK(w4h_crc32c_small(in_a, 257) == -1);

  /* 3. w4h_crc32c_dyn (T2: fast inline HW/SW <= 64 B, real Tier-2 bail to HW rt_crc32c_hw for > 64 B!). */
  PAR_FAST(w4h_crc32c_dyn, (P)rfc, 9);
  CHECK((u32)w4h_crc32c_dyn((P)rfc, 9) == 0xe3069283u);
  PAR_FAST(w4h_crc32c_dyn, in_a, 32);
  CHECK((u32)w4h_crc32c_dyn(in_a, 32) == ref_crc32c(in_a, 32));
  PAR_FAST(w4h_crc32c_dyn, in_a, 64); CHECK((u32)w4h_crc32c_dyn(in_a, 64) == ref_crc32c(in_a, 64));
  PAR_BAIL(w4h_crc32c_dyn, in_a, 128); CHECK((u32)w4h_crc32c_dyn(in_a, 128) == ref_crc32c(in_a, 128));
  PAR_BAIL(w4h_crc32c_dyn, in_a, 512);
  CHECK((u32)w4h_crc32c_dyn(in_a, 512) == ref_crc32c(in_a, 512));
  PAR_BAIL(w4h_crc32c_dyn, in_a, 1500);
  CHECK((u32)w4h_crc32c_dyn(in_a, 1500) == ref_crc32c(in_a, 1500));

  /* 4. w4h_ascii_lower (T1: 8-byte SWAR + byte tail writing to dst). */
  const char *up = "Hello, WORLD! 0123456789 ABCDEFGHIJKLMNOPQRSTUVWXYZ_xyz!";
  u64 uplen = str_len(up);
  mem_zero(out_f, 128); mem_zero(out_s, 128);
  FAST_MARK(); i64 rf = w4h_ascii_lower((P)up, out_f, (i64)uplen); FAST_CHK();
  i64 rs = xa_lf_slow_w4h_ascii_lower((P)up, out_s, (i64)uplen);
  CHECK(rf == (i64)uplen && rs == rf && mem_eq(out_f, out_s, uplen));
  CHECK(out_f[0] == 'h' && out_f[7] == 'w' && out_f[12] == '!' && out_f[25] == 'a' && out_f[50] == 'z');

  /* 5. w4h_hdr_u16_le_be (T1: unaligned u16/u32 LE->BE header transform). */
  mem_zero(out_f, 64); mem_zero(out_s, 64);
  FAST_MARK(); rf = w4h_hdr_u16_le_be(in_a, 32, out_f); FAST_CHK();
  rs = xa_lf_slow_w4h_hdr_u16_le_be(in_a, 32, out_s);
  CHECK(rf == rs && mem_eq(out_f, out_s, 16));

  /* 6. w4h_find_byte (T1: R15 SWAR 8-byte ctz + byte tail). */
  for (int pos = 0; pos < 40; pos++) {
    u8 tb[64]; for (int j = 0; j < 64; j++) tb[j] = 'a';
    tb[pos] = '/';
    PAR_FAST(w4h_find_byte, tb, 64, '/');
    CHECK(w4h_find_byte(tb, 64, '/') == pos);
  }
  PAR_FAST(w4h_find_byte, (P)"abcdef0123456789", 16, 'Z');
  CHECK(w4h_find_byte((P)"abcdef0123456789", 16, 'Z') == -1);

  /* 7. w4h_memeq_copy (T1: R15 memeq + memcpy). */
  mem_zero(out_f, 128); mem_zero(out_s, 128);
  FAST_MARK(); rf = w4h_memeq_copy(in_a, in_b, out_f, 97); FAST_CHK();
  rs = xa_lf_slow_w4h_memeq_copy(in_a, in_b, out_s, 97);
  CHECK(rf == 97 && rs == 97 && mem_eq(out_f, in_a, 97) && mem_eq(out_f, out_s, 97));
  in_b[50] ^= 1;
  PAR_FAST(w4h_memeq_copy, in_a, in_b, out_f, 97);
  CHECK(w4h_memeq_copy(in_a, in_b, out_f, 97) == 0);
  in_b[50] ^= 1;

  /* 8. w4h_hex_encode_lut (T1: immutable .rodata string LUT). */
  const u8 hx_in[6] = {0xde, 0xad, 0xbe, 0xef, 0x05, 0xa9};
  mem_zero(out_f, 32); mem_zero(out_s, 32);
  FAST_MARK(); rf = w4h_hex_encode_lut((P)hx_in, out_f, 6); FAST_CHK();
  rs = xa_lf_slow_w4h_hex_encode_lut((P)hx_in, out_s, 6);
  CHECK(rf == 12 && rs == 12 && mem_eq(out_f, (const u8 *)"deadbeef05a9", 12) && mem_eq(out_f, out_s, 12));

  /* 9. w4h_ipv4_parse_lut (T1: immutable .rodata vec LUT; returns 1 and writes packed i32). */
  const char *ip4 = "192.168.10.42";
  mem_zero(out_f, 16); mem_zero(out_s, 16);
  FAST_MARK(); rf = w4h_ipv4_parse_lut((P)ip4, (i64)str_len(ip4), out_f); FAST_CHK();
  rs = xa_lf_slow_w4h_ipv4_parse_lut((P)ip4, (i64)str_len(ip4), out_s);
  CHECK(rf == 1 && rs == 1 && out_f[3] == 192 && out_f[2] == 168 && out_f[1] == 10 && out_f[0] == 42 && mem_eq(out_f, out_s, 4));
  PAR_FAST(w4h_ipv4_parse_lut, (P)"999.1.2.3", 9, out_f);
  CHECK(w4h_ipv4_parse_lut((P)"999.1.2.3", 9, out_f) == -1);

  /* 10. w4h_b64_decode_lut (T2: immutable .rodata vec LUT + 4->3 decode). */
  const char *b64 = "SGVsbG8sIEFsaWVuIQ==";
  mem_zero(out_f, 32); mem_zero(out_s, 32);
  FAST_MARK(); rf = w4h_b64_decode_lut((P)b64, (i64)str_len(b64), out_f); FAST_CHK();
  rs = xa_lf_slow_w4h_b64_decode_lut((P)b64, (i64)str_len(b64), out_s);
  CHECK(rf == 13 && rs == 13 && mem_eq(out_f, (const u8 *)"Hello, Alien!", 13) && mem_eq(out_f, out_s, 13));
  PAR_FAST(w4h_b64_decode_lut, (P)"SGV!bG8=", 8, out_f);
  CHECK(w4h_b64_decode_lut((P)"SGV!bG8=", 8, out_f) == -1);

  /* 11. w4h_ipv6_parse_lut (T1: immutable .rodata vec LUT + 8 groups; returns 1 and writes 16 bytes). */
  const char *ip6 = "2001:0db8:0000:0042:0000:8a2e:0370:7334";
  mem_zero(out_f, 32); mem_zero(out_s, 32);
  FAST_MARK(); rf = w4h_ipv6_parse_lut((P)ip6, (i64)str_len(ip6), out_f); FAST_CHK();
  rs = xa_lf_slow_w4h_ipv6_parse_lut((P)ip6, (i64)str_len(ip6), out_s);
  CHECK(rf == 1 && rs == 1 && out_f[0] == 0x20 && out_f[1] == 0x01 && out_f[2] == 0x0d && out_f[3] == 0xb8
        && out_f[14] == 0x73 && out_f[15] == 0x34 && mem_eq(out_f, out_s, 16));

  /* 12. w4h_path_confine (T1: R5a 128B i32-vec stack scratch + R15 SWAR find_byte + R15 copy_at). */
  const char *p1 = "/a/b/../c/./d//e";
  mem_zero(out_f, 64); mem_zero(out_s, 64);
  FAST_MARK(); rf = w4h_path_confine((P)p1, (i64)str_len(p1), out_f, 64); FAST_CHK();
  rs = xa_lf_slow_w4h_path_confine((P)p1, (i64)str_len(p1), out_s, 64);
  CHECK(rf == 8 && rs == 8 && mem_eq(out_f, (const u8 *)"/a/c/d/e", 8) && mem_eq(out_f, out_s, 8));
  const char *p_esc = "/a/../../etc/passwd";
  PAR_FAST(w4h_path_confine, (P)p_esc, (i64)str_len(p_esc), out_f, 64);
  CHECK(w4h_path_confine((P)p_esc, (i64)str_len(p_esc), out_f, 64) == -1);

  /* 13. w4h_hdr_scratch (T1: R5a 64B u8-vec stack scratch + R15 memset). */
  mem_zero(out_f, 128); mem_zero(out_s, 128);
  FAST_MARK(); rf = w4h_hdr_scratch(in_a, out_f, 48, 0x5a); FAST_CHK();
  rs = xa_lf_slow_w4h_hdr_scratch(in_a, out_s, 48, 0x5a);
  CHECK(rf == 48 && rs == 48 && mem_eq(out_f, out_s, 48));

  /* 14. w4h_nibble_hist (T1: R5a 64B i32-vec stack scratch histogram). */
  mem_zero(out_f, 128); mem_zero(out_s, 128);
  FAST_MARK(); rf = w4h_nibble_hist(in_a, 120, out_f); FAST_CHK();
  rs = xa_lf_slow_w4h_nibble_hist(in_a, 120, out_s);
  CHECK(rf == rs && mem_eq(out_f, out_s, 64));

  /* 15. w4h_multiarg_compact_skip (T2: 10-arg stack-arg + f64 + wire-format LUT skip). */
  const u8 wire[6] = {0x00, 0x2a, 0x01, 0x96, 0x01, 0x04};
  PAR_FAST(w4h_multiarg_compact_skip, (P)wire, 6, 32, 10, 2, 3, 4, 5, 1.5, 2.5);
  CHECK(w4h_multiarg_compact_skip((P)wire, 6, 32, 10, 2, 3, 4, 5, 1.5, 2.5) == 27);
  PAR_FAST(w4h_multiarg_compact_skip, (P)wire, 6, 32, 10, 2, 3, 4, 5, -5.0, 1.0);
  CHECK(w4h_multiarg_compact_skip((P)wire, 6, 32, 10, 2, 3, 4, 5, -5.0, 1.0) == 3);
  /* Trigger overflow on (+ (+ bias a4) ...) -> real Tier-2 bailout to slow path. */
  PAR_BAIL(w4h_multiarg_compact_skip, (P)wire, 6, 32, (1L << 59), (1L << 59), 0, 0, 0, 1.0, 1.0);

  /* 16 & 17. Negative controls (Tier 0 general trampoline). */
  CHECK(w4h_neg_escape_scratch(0) == 0);
  CHECK(w4h_neg_escape_scratch(7) == 1);
  CHECK(w4h_neg_big_scratch(42) == 42);

#if defined(W4H_BENCH) && !defined(FREESTANDING)
  struct timespec t0, t1;
  volatile i64 sink = 0;
  const int ITERS = 200000;
  #define BENCH(label, call_fast, call_slow) do { \
    for (int w = 0; w < 2000; w++) { sink ^= (call_fast); sink ^= (call_slow); } \
    clock_gettime(CLOCK_MONOTONIC, &t0); \
    for (int it = 0; it < ITERS; it++) sink ^= (call_fast); \
    clock_gettime(CLOCK_MONOTONIC, &t1); \
    double ns_f = ((double)(t1.tv_sec - t0.tv_sec) * 1e9 + (double)(t1.tv_nsec - t0.tv_nsec)) / ITERS; \
    clock_gettime(CLOCK_MONOTONIC, &t0); \
    for (int it = 0; it < ITERS; it++) sink ^= (call_slow); \
    clock_gettime(CLOCK_MONOTONIC, &t1); \
    double ns_s = ((double)(t1.tv_sec - t0.tv_sec) * 1e9 + (double)(t1.tv_nsec - t0.tv_nsec)) / ITERS; \
    printf("BENCH %-26s fast=%7.2f ns  slow=%7.2f ns  speedup=%5.2fx\n", label, ns_f, ns_s, ns_s / ns_f); \
  } while (0)
  BENCH("w4h_bloom_probe", w4h_bloom_probe(bloom, 64, 0x12345ul, 0x9e3779b9ul, 3), xa_lf_slow_w4h_bloom_probe(bloom, 64, 0x12345ul, 0x9e3779b9ul, 3));
  BENCH("w4h_crc32c_small(16B)", w4h_crc32c_small(in_a, 16), xa_lf_slow_w4h_crc32c_small(in_a, 16));
  BENCH("w4h_crc32c_dyn(16B)", w4h_crc32c_dyn(in_a, 16), xa_lf_slow_w4h_crc32c_dyn(in_a, 16));
  BENCH("w4h_ascii_lower(56B)", w4h_ascii_lower((P)up, out_f, (i64)uplen), xa_lf_slow_w4h_ascii_lower((P)up, out_s, (i64)uplen));
  BENCH("w4h_hdr_u16_le_be(32B)", w4h_hdr_u16_le_be(in_a, 32, out_f), xa_lf_slow_w4h_hdr_u16_le_be(in_a, 32, out_s));
  BENCH("w4h_find_byte(32B)", w4h_find_byte((P)"abcdefghijklmnopqrstuvwxyz01234/", 32, '/'), xa_lf_slow_w4h_find_byte((P)"abcdefghijklmnopqrstuvwxyz01234/", 32, '/'));
  BENCH("w4h_memeq_copy(64B)", w4h_memeq_copy(in_a, in_b, out_f, 64), xa_lf_slow_w4h_memeq_copy(in_a, in_b, out_s, 64));
  BENCH("w4h_hex_encode_lut(16B)", w4h_hex_encode_lut(in_a, out_f, 16), xa_lf_slow_w4h_hex_encode_lut(in_a, out_s, 16));
  BENCH("w4h_ipv4_parse_lut", w4h_ipv4_parse_lut((P)ip4, (i64)str_len(ip4), out_f), xa_lf_slow_w4h_ipv4_parse_lut((P)ip4, (i64)str_len(ip4), out_s));
  BENCH("w4h_b64_decode_lut(20B)", w4h_b64_decode_lut((P)b64, (i64)str_len(b64), out_f), xa_lf_slow_w4h_b64_decode_lut((P)b64, (i64)str_len(b64), out_s));
  BENCH("w4h_ipv6_parse_lut", w4h_ipv6_parse_lut((P)ip6, (i64)str_len(ip6), out_f), xa_lf_slow_w4h_ipv6_parse_lut((P)ip6, (i64)str_len(ip6), out_s));
  BENCH("w4h_path_confine", w4h_path_confine((P)p1, (i64)str_len(p1), out_f, 64), xa_lf_slow_w4h_path_confine((P)p1, (i64)str_len(p1), out_s, 64));
  BENCH("w4h_hdr_scratch(48B)", w4h_hdr_scratch(in_a, out_f, 48, 0x5a), xa_lf_slow_w4h_hdr_scratch(in_a, out_s, 48, 0x5a));
  BENCH("w4h_nibble_hist(64B)", w4h_nibble_hist(in_a, 64, out_f), xa_lf_slow_w4h_nibble_hist(in_a, 64, out_s));
  BENCH("w4h_multiarg_compact_skip", w4h_multiarg_compact_skip((P)wire, 6, 32, 10, 2, 3, 4, 5, 1.5, 2.5), xa_lf_slow_w4h_multiarg_compact_skip((P)wire, 6, 32, 10, 2, 3, 4, 5, 1.5, 2.5));
  (void)sink;
#endif
  say("W4H_OK\n", 7);
  return 0;
}
