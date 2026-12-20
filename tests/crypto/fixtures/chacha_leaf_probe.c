/* Direct probe of the fused ChaCha20-Poly1305 machine-code leaves of a compiled Alien binary, run by
 * tests/crypto/chacha_otk_paths_test.aln. Freestanding (no libc) so one source builds for x86-64 and, with
 * clang --target=aarch64-linux-gnu, for AArch64 under qemu-aarch64.
 *
 * Usage: chacha_leaf_probe <alien binary with a symbol table>
 * The leaf code segment is copied into an anonymous executable mapping and every leaf the host supports is called on
 * the 88-byte ctx {key, nonce, aad, aad_len, in, in_len, out, tag, is_decrypt, 0, flags}. Each case checks seal against
 * an RFC 8439 reference, seal and open in place (in == out), a disjoint open, and that a tampered tag, ciphertext or
 * AAD returns 0 with every output byte still 0xA5 (disjoint) or the ciphertext unchanged (in place): open must never
 * write unauthenticated plaintext. Prints one RUN or SKIP line per leaf and level, then PROBE_OK <cases>. */

typedef unsigned long u64;
typedef unsigned int u32;
typedef unsigned char u8;

#if defined(__x86_64__)
#define SYS_READ 0
#define SYS_WRITE 1
#define SYS_OPENAT 257
#define SYS_LSEEK 8
#define SYS_MMAP 9
#define SYS_MPROTECT 10
#define SYS_EXIT 231
static long sys6(long n, long a, long b, long c, long d, long e, long f) {
  long r;
  register long r10 __asm__("r10") = d;
  register long r8 __asm__("r8") = e;
  register long r9 __asm__("r9") = f;
  __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b), "d"(c), "r"(r10), "r"(r8), "r"(r9)
                   : "rcx", "r11", "memory");
  return r;
}
#elif defined(__aarch64__)
#define SYS_READ 63
#define SYS_WRITE 64
#define SYS_OPENAT 56
#define SYS_LSEEK 62
#define SYS_MMAP 222
#define SYS_MPROTECT 226
#define SYS_EXIT 94
static long sys6(long n, long a, long b, long c, long d, long e, long f) {
  register long x8 __asm__("x8") = n;
  register long x0 __asm__("x0") = a;
  register long x1 __asm__("x1") = b;
  register long x2 __asm__("x2") = c;
  register long x3 __asm__("x3") = d;
  register long x4 __asm__("x4") = e;
  register long x5 __asm__("x5") = f;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5) : "memory");
  return x0;
}
#else
#error "x86-64 or AArch64 only"
#endif

void *memset(void *d, int c, unsigned long n) {
  volatile u8 *p = (volatile u8 *)d;
  for (unsigned long i = 0; i < n; i++) p[i] = (u8)c;
  return d;
}
void *memcpy(void *d, const void *s, unsigned long n) {
  volatile u8 *p = (volatile u8 *)d;
  const u8 *q = (const u8 *)s;
  for (unsigned long i = 0; i < n; i++) p[i] = q[i];
  return d;
}
static int same(const u8 *a, const u8 *b, unsigned long n) {
  for (unsigned long i = 0; i < n; i++)
    if (a[i] != b[i]) return 0;
  return 1;
}
static int all(const u8 *a, u8 v, unsigned long n) {
  for (unsigned long i = 0; i < n; i++)
    if (a[i] != v) return 0;
  return 1;
}
static unsigned long slen(const char *s) {
  unsigned long n = 0;
  while (s[n]) n++;
  return n;
}
static void out(const char *s) { sys6(SYS_WRITE, 1, (long)s, (long)slen(s), 0, 0, 0); }
static void outn(u64 v) {
  char b[24];
  int i = 23;
  b[i] = 0;
  do { b[--i] = (char)('0' + v % 10); v /= 10; } while (v);
  out(b + i);
}
static void die(const char *what, const char *leaf, u64 flags, u64 n, u64 alen) {
  out("PROBE_FAIL ");
  out(what);
  out(" leaf=");
  out(leaf);
  out(" flags=");
  outn(flags);
  out(" n=");
  outn(n);
  out(" aad=");
  outn(alen);
  out("\n");
  sys6(SYS_EXIT, 1, 0, 0, 0, 0, 0);
}
static u8 *map(u64 n, int prot) {
  long p = sys6(SYS_MMAP, 0, (long)n, prot, 0x22 /* MAP_PRIVATE | MAP_ANONYMOUS */, -1, 0);
  if (p < 0 && p > -4096) die("mmap", "-", 0, n, 0);
  return (u8 *)p;
}

/* ---- RFC 8439 reference: ChaCha20 block and 26-bit-limb Poly1305 ---- */
static u32 le32(const u8 *p) { return (u32)p[0] | (u32)p[1] << 8 | (u32)p[2] << 16 | (u32)p[3] << 24; }
static void st32(u8 *p, u32 v) { p[0] = (u8)v; p[1] = (u8)(v >> 8); p[2] = (u8)(v >> 16); p[3] = (u8)(v >> 24); }
static u32 rotl(u32 x, int n) { return x << n | x >> (32 - n); }
#define QR(a, b, c, d) \
  x[a] += x[b]; x[d] = rotl(x[d] ^ x[a], 16); x[c] += x[d]; x[b] = rotl(x[b] ^ x[c], 12); \
  x[a] += x[b]; x[d] = rotl(x[d] ^ x[a], 8); x[c] += x[d]; x[b] = rotl(x[b] ^ x[c], 7);
static void cc_block(const u8 *key, const u8 *nonce, u32 ctr, u8 *o) {
  u32 s[16], x[16];
  s[0] = 0x61707865; s[1] = 0x3320646e; s[2] = 0x79622d32; s[3] = 0x6b206574;
  for (int i = 0; i < 8; i++) s[4 + i] = le32(key + 4 * i);
  s[12] = ctr; s[13] = le32(nonce); s[14] = le32(nonce + 4); s[15] = le32(nonce + 8);
  for (int i = 0; i < 16; i++) x[i] = s[i];
  for (int r = 0; r < 10; r++) {
    QR(0, 4, 8, 12) QR(1, 5, 9, 13) QR(2, 6, 10, 14) QR(3, 7, 11, 15)
    QR(0, 5, 10, 15) QR(1, 6, 11, 12) QR(2, 7, 8, 13) QR(3, 4, 9, 14)
  }
  for (int i = 0; i < 16; i++) st32(o + 4 * i, x[i] + s[i]);
}
typedef struct { u32 r[5], h[5], pad[4]; } poly;
static void p_init(poly *p, const u8 *k) {
  u32 t0 = le32(k), t1 = le32(k + 4), t2 = le32(k + 8), t3 = le32(k + 12);
  p->r[0] = t0 & 0x3ffffff; p->r[1] = (t0 >> 26 | t1 << 6) & 0x3ffff03; p->r[2] = (t1 >> 20 | t2 << 12) & 0x3ffc0ff;
  p->r[3] = (t2 >> 14 | t3 << 18) & 0x3f03fff; p->r[4] = (t3 >> 8) & 0x00fffff;
  for (int i = 0; i < 5; i++) p->h[i] = 0;
  for (int i = 0; i < 4; i++) p->pad[i] = le32(k + 16 + 4 * i);
}
static void p_blk(poly *p, const u8 *m) {
  u32 *h = p->h, *r = p->r, M = 0x3ffffff;
  u32 s1 = r[1] * 5, s2 = r[2] * 5, s3 = r[3] * 5, s4 = r[4] * 5;
  h[0] += le32(m) & M; h[1] += (le32(m + 3) >> 2) & M; h[2] += (le32(m + 6) >> 4) & M;
  h[3] += (le32(m + 9) >> 6) & M; h[4] += (le32(m + 12) >> 8) | (1u << 24);
  u64 d0 = (u64)h[0] * r[0] + (u64)h[1] * s4 + (u64)h[2] * s3 + (u64)h[3] * s2 + (u64)h[4] * s1;
  u64 d1 = (u64)h[0] * r[1] + (u64)h[1] * r[0] + (u64)h[2] * s4 + (u64)h[3] * s3 + (u64)h[4] * s2;
  u64 d2 = (u64)h[0] * r[2] + (u64)h[1] * r[1] + (u64)h[2] * r[0] + (u64)h[3] * s4 + (u64)h[4] * s3;
  u64 d3 = (u64)h[0] * r[3] + (u64)h[1] * r[2] + (u64)h[2] * r[1] + (u64)h[3] * r[0] + (u64)h[4] * s4;
  u64 d4 = (u64)h[0] * r[4] + (u64)h[1] * r[3] + (u64)h[2] * r[2] + (u64)h[3] * r[1] + (u64)h[4] * r[0];
  d1 += d0 >> 26; h[0] = (u32)d0 & M; d2 += d1 >> 26; h[1] = (u32)d1 & M; d3 += d2 >> 26; h[2] = (u32)d2 & M;
  d4 += d3 >> 26; h[3] = (u32)d3 & M; h[4] = (u32)d4 & M; h[0] += (u32)(d4 >> 26) * 5;
  h[1] += h[0] >> 26; h[0] &= M;
}
static void p_pad(poly *p, const u8 *m, u64 n) {
  u8 b[16];
  for (; n >= 16; n -= 16, m += 16) p_blk(p, m);
  if (n) {
    for (int i = 0; i < 16; i++) b[i] = i < (int)n ? m[i] : 0;
    p_blk(p, b);
  }
}
static void p_fin(poly *p, u8 *tag) {
  u32 *h = p->h, M = 0x3ffffff, g[5], c;
  c = h[1] >> 26; h[1] &= M; h[2] += c; c = h[2] >> 26; h[2] &= M; h[3] += c; c = h[3] >> 26; h[3] &= M;
  h[4] += c; c = h[4] >> 26; h[4] &= M; h[0] += c * 5; c = h[0] >> 26; h[0] &= M; h[1] += c;
  g[0] = h[0] + 5; c = g[0] >> 26; g[0] &= M; g[1] = h[1] + c; c = g[1] >> 26; g[1] &= M;
  g[2] = h[2] + c; c = g[2] >> 26; g[2] &= M; g[3] = h[3] + c; c = g[3] >> 26; g[3] &= M;
  g[4] = h[4] + c - (1u << 26);
  u32 keep = (g[4] >> 31) - 1; /* all ones when h >= 2^130 - 5 */
  for (int i = 0; i < 5; i++) h[i] = (h[i] & ~keep) | (g[i] & keep);
  u32 w0 = h[0] | h[1] << 26, w1 = h[1] >> 6 | h[2] << 20, w2 = h[2] >> 12 | h[3] << 14, w3 = h[3] >> 18 | h[4] << 8;
  u64 f = (u64)w0 + p->pad[0]; st32(tag, (u32)f);
  f = (u64)w1 + p->pad[1] + (f >> 32); st32(tag + 4, (u32)f);
  f = (u64)w2 + p->pad[2] + (f >> 32); st32(tag + 8, (u32)f);
  f = (u64)w3 + p->pad[3] + (f >> 32); st32(tag + 12, (u32)f);
}
static void ref_seal(const u8 *key, const u8 *nonce, const u8 *aad, u64 alen, const u8 *pt, u64 n, u8 *ct, u8 *tag) {
  u8 ks[64], lens[16];
  poly p;
  cc_block(key, nonce, 0, ks);
  p_init(&p, ks);
  for (u64 i = 0; i < n; i += 64) {
    cc_block(key, nonce, (u32)(1 + i / 64), ks);
    for (u64 j = 0; j < 64 && i + j < n; j++) ct[i + j] = pt[i + j] ^ ks[j];
  }
  p_pad(&p, aad, alen);
  p_pad(&p, ct, n);
  for (int i = 0; i < 8; i++) { lens[i] = (u8)(alen >> (8 * i)); lens[8 + i] = (u8)(n >> (8 * i)); }
  p_blk(&p, lens);
  p_fin(&p, tag);
}

/* ---- ELF symbol lookup and leaf mapping ---- */
typedef struct { u8 *img; u64 vaddr, size; u8 *code; } image;
static u64 rd(const u8 *p, int w) {
  u64 v = 0;
  for (int i = w - 1; i >= 0; i--) v = v << 8 | p[i];
  return v;
}
static u64 sym(const u8 *elf, const char *name) {
  u64 shoff = rd(elf + 40, 8), shent = rd(elf + 58, 2), shnum = rd(elf + 60, 2);
  for (u64 i = 0; i < shnum; i++) {
    const u8 *sh = elf + shoff + i * shent;
    if (rd(sh + 4, 4) != 2) continue; /* SHT_SYMTAB */
    const u8 *str = elf + rd(elf + shoff + rd(sh + 40, 4) * shent + 24, 8);
    u64 off = rd(sh + 24, 8), size = rd(sh + 32, 8), ent = rd(sh + 56, 8);
    for (u64 s = 0; s < size; s += ent) {
      const char *nm = (const char *)str + rd(elf + off + s, 4);
      unsigned long k = 0;
      while (nm[k] && nm[k] == name[k]) k++;
      if (!nm[k] && !name[k] && rd(elf + off + s + 8, 8)) return rd(elf + off + s + 8, 8);
    }
  }
  return 0;
}
static void load(const char *path, image *im) {
  long fd = sys6(SYS_OPENAT, -100, (long)path, 0, 0, 0, 0);
  if (fd < 0) die("open", path, 0, 0, 0);
  long fsz = sys6(SYS_LSEEK, fd, 0, 2, 0, 0, 0);
  sys6(SYS_LSEEK, fd, 0, 0, 0, 0, 0);
  u8 *elf = map((u64)fsz, 3);
  for (long got = 0; got < fsz;) {
    long r = sys6(SYS_READ, fd, (long)(elf + got), fsz - got, 0, 0, 0);
    if (r <= 0) die("read", path, 0, 0, 0);
    got += r;
  }
  if (rd(elf, 4) != 0x464c457f || elf[4] != 2) die("not an ELF64 file", path, 0, 0, 0);
  im->img = elf;
  im->code = 0;
  u64 a = sym(elf, "rt_aead_chacha20_avx2");
  if (!a) die("no rt_aead_chacha20_avx2 symbol (build with -g)", path, 0, 0, 0);
  u64 phoff = rd(elf + 32, 8), phent = rd(elf + 54, 2), phnum = rd(elf + 56, 2);
  for (u64 i = 0; i < phnum; i++) {
    const u8 *ph = elf + phoff + i * phent;
    u64 va = rd(ph + 16, 8), msz = rd(ph + 40, 8);
    if (rd(ph, 4) == 1 && (rd(ph + 4, 4) & 1) && va <= a && a < va + msz) {
      u64 fo = rd(ph + 8, 8), fsz2 = rd(ph + 32, 8), len = (msz + 0xfff) & ~0xfffUL;
      u8 *code = map(len, 3);
      memcpy(code, elf + fo, fsz2);
      if (sys6(SYS_MPROTECT, (long)code, (long)len, 5, 0, 0, 0)) die("mprotect", path, 0, 0, 0);
      im->vaddr = va;
      im->size = msz;
      im->code = code;
    }
  }
  if (!im->code) die("leaf outside an executable LOAD segment", path, 0, 0, 0);
}

/* Call a leaf. AArch64 leaves clear one word of the Alien thread context at [x28 + 224] before returning, so x28
 * points at a private scratch block for the call; d8..d15 are restored by the leaf. */
static u64 call(u64 fn, u64 *ctx) {
#if defined(__aarch64__)
  static u64 tcblk[64];
  register u64 x0 __asm__("x0") = (u64)ctx;
  register u64 x9 __asm__("x9") = fn;
  register u64 x10 __asm__("x10") = (u64)tcblk;
  __asm__ volatile("stp x28, x30, [sp, #-16]!\n\tmov x28, x10\n\tblr x9\n\tldp x28, x30, [sp], #16"
                   : "+r"(x0), "+r"(x9), "+r"(x10)
                   :
                   : "x1", "x2", "x3", "x4", "x5", "x6", "x7", "x8", "x11", "x12", "x13", "x14", "x15", "x16", "x17",
                     "v0", "v1", "v2", "v3", "v4", "v5", "v6", "v7", "v16", "v17", "v18", "v19", "v20", "v21", "v22",
                     "v23", "v24", "v25", "v26", "v27", "v28", "v29", "v30", "v31", "memory", "cc");
  return x0;
#else
  return ((u64(*)(u64 *))fn)(ctx);
#endif
}

#define CAP (16384 + 64)
static u8 *key, *nonce, *aad, *pt, *ct, *rtag, *buf, *tag, *tag2;
static u64 rng = 0x9e3779b97f4a7c15UL;
static u8 rnd(void) { rng ^= rng << 13; rng ^= rng >> 7; rng ^= rng << 17; return (u8)(rng >> 24); }

static u64 run(u64 fn, u64 in, u64 n, u64 o, u64 tg, u64 dec, u64 alen, u64 flags) {
  u64 ctx[11] = {(u64)key, (u64)nonce, (u64)aad, alen, in, n, o, tg, dec, 0, flags};
  return call(fn, ctx);
}

static int dump_tags = 0;

static int streq(const char *a, const char *b) {
  while (*a && *a == *b) { a++; b++; }
  return *a == 0 && *b == 0;
}

static void outhex(const u8 *p, u64 n) {
  static const char hx[] = "0123456789abcdef";
  char b[64];
  u64 j = 0;
  for (u64 i = 0; i < n; i++) {
    b[j++] = hx[p[i] >> 4];
    b[j++] = hx[p[i] & 15];
    if (j == sizeof b) { sys6(SYS_WRITE, 1, (long)b, (long)j, 0, 0, 0); j = 0; }
  }
  if (j) sys6(SYS_WRITE, 1, (long)b, (long)j, 0, 0, 0);
}

/* All checks for one (leaf, flags, n, alen). Returns the number of leaf calls. */
static u64 one(u64 fn, const char *leaf, u64 flags, u64 n, u64 alen) {
  for (u64 i = 0; i < 32; i++) key[i] = rnd();
  for (u64 i = 0; i < 12; i++) nonce[i] = rnd();
  for (u64 i = 0; i < alen; i++) aad[i] = rnd();
  for (u64 i = 0; i < n; i++) pt[i] = rnd();
  ref_seal(key, nonce, aad, alen, pt, n, ct, rtag);
  /* Seal, disjoint and in place. */
  memset(buf, 0xA5, CAP); memset(tag, 0, 16);
  if (run(fn, (u64)pt, n, (u64)buf, (u64)tag, 0, alen, flags) != 1 || !same(buf, ct, n) || !same(tag, rtag, 16) ||
      !all(buf + n, 0xA5, 64)) die("seal", leaf, flags, n, alen);
  if (dump_tags) {
    out("OSSL_CHK "); out(leaf); out(" "); outn(flags); out(" "); outn(n); out(" "); outn(alen); out(" ");
    if (n) outhex(buf, n); else out("-");
    out(" "); outhex(tag, 16); out("\n");
  }
  memset(buf, 0xA5, CAP); memcpy(buf, pt, n); memset(tag, 0, 16);
  if (run(fn, (u64)buf, n, (u64)buf, (u64)tag, 0, alen, flags) != 1 || !same(buf, ct, n) || !same(tag, rtag, 16) ||
      !all(buf + n, 0xA5, 64)) die("seal in place", leaf, flags, n, alen);
  /* Open, disjoint and in place. */
  memcpy(tag, rtag, 16);
  memset(buf, 0xA5, CAP);
  if (run(fn, (u64)ct, n, (u64)buf, (u64)tag, 1, alen, flags) != 1 || !same(buf, pt, n) || !all(buf + n, 0xA5, 64))
    die("open", leaf, flags, n, alen);
  memset(buf, 0xA5, CAP); memcpy(buf, ct, n);
  if (run(fn, (u64)buf, n, (u64)buf, (u64)tag, 1, alen, flags) != 1 || !same(buf, pt, n) || !all(buf + n, 0xA5, 64))
    die("open in place", leaf, flags, n, alen);
  u64 calls = 4;
  /* Tampered tag (bit 0 and bit 127), ciphertext and AAD: 0, output untouched, input unchanged. */
  for (int t = 0; t < 4; t++) {
    memcpy(tag2, rtag, 16);
    u64 pos = n / 2, ap = alen / 2;
    if (t == 0) tag2[0] ^= 1;
    if (t == 1) tag2[15] ^= 0x80;
    if (t == 2) { if (!n) continue; ct[pos] ^= 4; }
    if (t == 3) { if (!alen) continue; aad[ap] ^= 1; }
    memset(buf, 0xA5, CAP);
    if (run(fn, (u64)ct, n, (u64)buf, (u64)tag2, 1, alen, flags) != 0)
      die("tampered open accepted", leaf, flags, n, alen);
    if (!all(buf, 0xA5, n + 64)) die("tampered open wrote the output", leaf, flags, n, alen);
    memset(buf, 0xA5, CAP); memcpy(buf, ct, n);
    if (run(fn, (u64)buf, n, (u64)buf, (u64)tag2, 1, alen, flags) != 0)
      die("tampered in-place open accepted", leaf, flags, n, alen);
    if (!same(buf, ct, n) || !all(buf + n, 0xA5, 64)) die("tampered in-place open wrote", leaf, flags, n, alen);
    if (!same(tag2 + 1, rtag + 1, 14)) die("tag buffer written", leaf, flags, n, alen);
    if (t == 2) ct[pos] ^= 4;
    if (t == 3) aad[ap] ^= 1;
    calls += 2;
  }
  return calls;
}

static const u64 lens[] = {0, 1, 15, 16, 63, 64, 65, 191, 192, 193, 255, 256, 447, 448, 449, 511, 512, 513, 959, 960,
                           961, 1023, 1024, 1025, 1536, 2047, 2048, 2049, 4095, 4096, 4097, 4113, 8191, 16383, 16384};

static u64 level(u64 fn, const char *leaf, u64 flags, const char *what) {
  u64 calls = 0;
  for (u64 i = 0; i < sizeof lens / sizeof lens[0]; i++) {
    calls += one(fn, leaf, flags, lens[i], (i % 3) * 13);
  }
  out("RUN ");
  out(leaf);
  out(" flags=");
  outn(flags);
  out(" (");
  out(what);
  out("): ");
  outn(calls);
  out(" calls, seal/open/in-place/tamper PASS\n");
  return calls;
}
__attribute__((unused)) static void skip(const char *leaf, u64 flags, const char *why) {
  out("[SKIP] chacha_leaf_probe ");
  out(leaf);
  out(" flags=");
  outn(flags);
  out(": ");
  out(why);
  out("\n");
}

#if defined(__x86_64__)
static void cpuid(u32 leaf, u32 sub, u32 *r) {
  __asm__ volatile("cpuid" : "=a"(r[0]), "=b"(r[1]), "=c"(r[2]), "=d"(r[3]) : "a"(leaf), "c"(sub));
}
#endif

static int probe_main(const char *path) {
  image im;
  load(path, &im);
  key = map(4096, 3); nonce = key + 64; aad = key + 128; rtag = key + 512; tag = key + 576; tag2 = key + 640;
  pt = map(CAP, 3); ct = map(CAP, 3); buf = map(CAP, 3);
  u64 a2 = sym(im.img, "rt_aead_chacha20_avx2"), total = 0;
  if (!a2) die("missing required leaf symbol", "rt_aead_chacha20_avx2", 0, 0, 0);
  if (a2 < im.vaddr || a2 >= im.vaddr + im.size)
    die("leaf outside mapped segment", "rt_aead_chacha20_avx2", 0, 0, 0);
  u64 f2 = (u64)im.code + a2 - im.vaddr;
#if defined(__x86_64__)
  u64 a5 = sym(im.img, "rt_aead_chacha20_avx512");
  if (!a5) die("missing required leaf symbol", "rt_aead_chacha20_avx512", 0, 0, 0);
  if (a5 < im.vaddr || a5 >= im.vaddr + im.size)
    die("leaf outside mapped segment", "rt_aead_chacha20_avx512", 0, 0, 0);
  u64 f5 = (u64)im.code + a5 - im.vaddr;
  u32 r1[4], r7[4], xlo = 0, xhi = 0;
  cpuid(1, 0, r1);
  cpuid(7, 0, r7);
  if (r1[2] & (1u << 27)) __asm__ volatile("xgetbv" : "=a"(xlo), "=d"(xhi) : "c"(0));
  int avx2 = (r1[2] >> 28 & 1) && (r7[1] >> 5 & 1) && (xlo & 6) == 6;
  int wide = avx2 && (r7[1] >> 16 & 1) && (r7[1] >> 31 & 1) && (r7[1] >> 8 & 1) && (xlo & 0xe0) == 0xe0;
  int ifma = wide && (r7[1] >> 21 & 1);
  if (avx2) total += level(f2, "rt_aead_chacha20_avx2", 5, "AVX2"); else skip("rt_aead_chacha20_avx2", 5, "no AVX2");
  if (wide) total += level(f2, "rt_aead_chacha20_avx2", 21, "AVX-512VL rotates + BMI2");
  else skip("rt_aead_chacha20_avx2", 21, "no AVX-512F/VL + BMI2");
  if (wide) total += level(f5, "rt_aead_chacha20_avx512", 21, "AVX-512 vpmuludq Poly1305");
  else skip("rt_aead_chacha20_avx512", 21, "no AVX-512F/VL + BMI2");
  if (ifma) total += level(f5, "rt_aead_chacha20_avx512", 149, "AVX-512 IFMA Poly1305");
  else skip("rt_aead_chacha20_avx512", 149, "no AVX-512IFMA");
#else
  total += level(f2, "rt_aead_chacha20_avx2", 64, "AArch64 NEON");
#endif
  out("PROBE_OK ");
  outn(total);
  out("\n");
  return 0;
}

__attribute__((used)) static void cmain(long *sp) {
  long argc = sp[0];
  char **argv = (char **)(sp + 1);
  if (argc < 2) {
    out("usage: chacha_leaf_probe <alien binary> [--dump-tags]\n");
    sys6(SYS_EXIT, 2, 0, 0, 0, 0, 0);
  }
  if (argc >= 3 && streq(argv[2], "--dump-tags")) dump_tags = 1;
  sys6(SYS_EXIT, probe_main(argv[1]), 0, 0, 0, 0, 0);
}

#if defined(__x86_64__)
__asm__(".globl _start\n_start:\n\tmov %rsp, %rdi\n\tand $-16, %rsp\n\tcall cmain\n\thlt\n");
#else
__asm__(".globl _start\n_start:\n\tmov x0, sp\n\tbl cmain\n\tbrk #0\n");
#endif
