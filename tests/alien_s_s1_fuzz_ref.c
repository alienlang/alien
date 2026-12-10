/* tests/alien_s_s1_fuzz_ref.c -- C reference oracle for the Typed Alien-S S1 differential fuzz.
 *
 * Mirrors tests/alien_s_s1_fuzz_test.aln leaf by leaf with the documented S1 semantics: 64-bit wrapping
 * arithmetic, shift counts masked modulo 64, clz/ctz of 0 = 64, checked slice accesses that trap (exit 99,
 * no output) when 0 <= i <= len - w fails or a sub-64-bit store value is out of range, and struct field
 * accesses that check base-off against offset + width. Struct offsets and sizes come from real C layouts
 * (natural alignment and __attribute__((packed))), so the differential also checks layout computation.
 * Built by tests/run_alien_s_s1_fuzz.aln with gcc -O2 and clang -fsanitize=address,undefined; it must stay
 * free of undefined behaviour (all wrapping arithmetic goes through uint64_t).
 */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define DATA_CAP 69632
#define OUT_CAP 393216
#define ARGV_CAP 256

typedef int64_t i64;
typedef uint64_t u64;

typedef struct {
  uint8_t *p;
  i64 len;
} slice;

static i64 add(i64 a, i64 b) { return (i64)((u64)a + (u64)b); }
static i64 sub(i64 a, i64 b) { return (i64)((u64)a - (u64)b); }
static i64 mul(i64 a, i64 b) { return (i64)((u64)a * (u64)b); }
static i64 neg(i64 a) { return (i64)(0 - (u64)a); }
static i64 shl(i64 a, i64 n) { return (i64)((u64)a << (n & 63)); }
static i64 shr(i64 a, i64 n) { return (i64)((u64)a >> (n & 63)); }
static i64 sar(i64 a, i64 n) {
  u64 k = (u64)n & 63;
  u64 x = (u64)a >> k;
  if (a < 0 && k != 0) x |= ~(~(u64)0 >> k);
  return (i64)x;
}
static i64 clz(i64 a) { return a == 0 ? 64 : __builtin_clzll((u64)a); }
static i64 ctz(i64 a) { return a == 0 ? 64 : __builtin_ctzll((u64)a); }
static i64 popcnt(i64 a) { return __builtin_popcountll((u64)a); }
static i64 bswap(i64 a) { return (i64)__builtin_bswap64((u64)a); }
static i64 umulh(i64 a, i64 b) { return (i64)(u64)(((unsigned __int128)(u64)a * (u64)b) >> 64); }
static i64 mulh(i64 a, i64 b) {
  __int128 p = (__int128)a * (__int128)b;
  unsigned __int128 up = (unsigned __int128)p;
  return (i64)(u64)(up >> 64);
}
static int ult(i64 a, i64 b) { return (u64)a < (u64)b; }

static void trap(void) { exit(99); }

/* Checked span-byte range test: span 1 uses 0 <= i < len, wider spans require len >= span and
 * i unsigned-<= len - span (no wraparound). */
static void chk(slice s, i64 i, i64 span) {
  if (span == 1) {
    if (i < 0 || i >= s.len) trap();
  } else if (s.len < span || (u64)i > (u64)(s.len - span)) {
    trap();
  }
}
static u64 rd(slice s, i64 i, int w) {
  u64 v = 0;
  memcpy(&v, s.p + i, (size_t)w);
  return v;
}
static void wr(slice s, i64 i, int w, u64 v) { memcpy(s.p + i, &v, (size_t)w); }
static i64 at(slice s, i64 i) { chk(s, i, 1); return s.p[i]; }
static i64 at_unchecked(slice s, i64 i) { return s.p[i]; }
static i64 ldw(slice s, i64 i, int w) { chk(s, i, w); return (i64)rd(s, i, w); }
static void stw(slice s, i64 i, int w, i64 v) {
  chk(s, i, w);
  if (w < 8 && (u64)v > ((u64)1 << (8 * w)) - 1) trap();
  wr(s, i, w, (u64)v);
}
static i64 fget(slice s, int off, int w, i64 base) {
  chk(s, base, off + w);
  return (i64)rd(s, base + off, w);
}
static void fput(slice s, int off, int w, i64 base, i64 v) {
  chk(s, base, off + w);
  if (w < 8 && (u64)v > ((u64)1 << (8 * w)) - 1) trap();
  wr(s, base + off, w, (u64)v);
}

static slice ARGV, DATA, OUT;

/* ---- common ---- */
static i64 prng_next(slice st) {
  i64 x = add(ldw(st, 248, 8), -7046029254386353131LL);
  stw(st, 248, 8, x);
  i64 z1 = mul(x ^ shr(x, 30), -4658895280553007687LL);
  i64 z2 = mul(z1 ^ shr(z1, 27), -7723592293110705685LL);
  return z2 ^ shr(z2, 31);
}
static i64 emit_hex(slice out, i64 pos, i64 v) {
  for (i64 i = 0; i < 16; i++) {
    i64 nib = shr(v, 60 - i * 4) & 15;
    i64 ch = nib < 10 ? nib + 48 : nib + 87;
    stw(out, add(pos, i), 1, ch);
  }
  stw(out, add(pos, 16), 1, 10);
  return add(pos, 17);
}
static i64 put_arg(slice argv, i64 k, i64 v, i64 sg) {
  stw(argv, mul(k, 8), 8, sg == 1 ? neg(v) : v);
  return add(k, 1);
}
static i64 s1_parse(slice in, slice argv, slice data) {
  i64 k = 0, v = 0, sg = 0, have = 0;
  for (i64 i = 0; i < in.len; i++) {
    i64 c = at(in, i);
    if (c >= 48 && c <= 57) {
      v = add(mul(v, 10), c - 48);
      have = 1;
    } else if (c == 45) {
      sg = 1;
    } else {
      if (have == 1) k = put_arg(argv, k, v, sg);
      v = 0;
      sg = 0;
      have = 0;
    }
  }
  if (have == 1) k = put_arg(argv, k, v, sg);
  i64 p = 0;
  for (i64 j = 0; j < data.len; j++) {
    stw(data, j, 1, 33 + p);
    p += 7;
    if (p >= 90) p -= 90;
  }
  return ldw(argv, 8, 8);
}
static i64 dump3(slice d, slice out, i64 pos, i64 base) {
  i64 p = pos;
  for (i64 q = 0; q < 3; q++) {
    i64 w = 0;
    for (i64 j = 0; j < 8; j++) w |= shl(at_unchecked(d, add(base, add(q * 8, j))), j * 8);
    p = emit_hex(out, p, w);
  }
  return p;
}

/* ---- ALU ---- */
static i64 edge_val(i64 i) {
  static const i64 t[16] = {0, 1, -1, INT64_MIN, INT64_MAX, 65535, 65536, 4294967295LL,
                            4294967296LL, 2147483647LL, 2147483648LL, 255, 256, -2, 63, 64};
  return (i >= 0 && i < 15) ? t[i] : 64;
}
static i64 gen_val(slice st) {
  i64 r = prng_next(st);
  i64 sel = r & 7;
  i64 k = shr(r, 3) & 63;
  i64 r2 = prng_next(st);
  if (sel == 0) return edge_val(shr(r, 9) & 15);
  if (sel == 1) return shl(1, k);
  if (sel == 2) return sub(shl(1, k), 1);
  if (sel == 3) return neg(shl(1, k));
  if (sel == 4) return r2 & sub(shl(1, k), 1);
  if (sel == 5) return add(shl(1, k), 1);
  return r2;
}
static i64 cmp_mask(i64 a, i64 b) {
  i64 m = 0;
  if (a == b) m |= 1;
  if (a != b) m |= 2;
  if (a < b) m |= 4;
  if (a <= b) m |= 8;
  if (a > b) m |= 16;
  if (a >= b) m |= 32;
  if ((u64)a < (u64)b) m |= 64;
  if ((u64)a <= (u64)b) m |= 128;
  if ((u64)a > (u64)b) m |= 256;
  if ((u64)a >= (u64)b) m |= 512;
  return m;
}
static i64 alu_one(slice out, i64 p, i64 a, i64 b) {
  i64 vals[23] = {a, b, clz(a), ctz(a), popcnt(a), bswap(a), neg(a), ~a, umulh(a, b), mulh(a, b),
                  add(a, b), sub(a, b), mul(a, b), shl(a, b), shr(a, b), sar(a, b), a & b, a | b, a ^ b,
                  cmp_mask(a, b), clz(a | 1) ^ shl(ctz(b | INT64_MIN), 8), add(umulh(a, a), mulh(b, b)),
                  sar(shl(a, 7), 7)};
  for (int i = 0; i < 23; i++) p = emit_hex(out, p, vals[i]);
  return p;
}
static i64 alu_fuzz(slice st, slice out) {
  i64 n = ldw(st, 24, 8), pos = 0;
  for (i64 i = 0; i < n; i++) {
    i64 a = gen_val(st);
    i64 b = gen_val(st);
    pos = alu_one(out, pos, a, b);
  }
  return pos;
}
static i64 alu_const(slice out) {
  i64 vals[27] = {clz(0), clz(1), clz(INT64_MIN), clz(-1), clz(4294967296LL), ctz(0), ctz(INT64_MIN),
                  popcnt(-1), popcnt(INT64_MIN), bswap(81985529216486895LL), bswap(-1), neg(INT64_MIN),
                  neg(0), ~INT64_MAX, umulh(-1, -1), mulh(-1, -1), mulh(INT64_MIN, INT64_MIN),
                  mulh(INT64_MIN, -1), umulh(INT64_MIN, 2), mulh(INT64_MAX, INT64_MAX), shl(1, 64),
                  shl(1, -1), shr(-1, 65), sar(INT64_MIN, 63), sub(INT64_MIN, 1), mul(INT64_MIN, -1),
                  add(INT64_MAX, 1)};
  i64 p = 0;
  for (int i = 0; i < 27; i++) p = emit_hex(out, p, vals[i]);
  return p;
}

/* ---- memory ---- */
static i64 op_width(i64 op) {
  static const i64 w[4] = {1, 2, 4, 8};
  return w[op & 3];
}
static i64 mem_op(slice d, i64 op, i64 off, i64 v) {
  if (op >= 0 && op <= 3) return ldw(d, off, (int)op_width(op));
  if (op >= 4 && op <= 7) {
    int w = (int)op_width(op);
    stw(d, off, w, v);
    return ldw(d, off, w);
  }
  return -1;
}
static i64 fnv(slice d) {
  i64 h = -3750763034362895579LL;
  for (i64 j = 0; j < d.len; j++) h = mul(h ^ at(d, j), 1099511628211LL);
  return h;
}
static i64 mem_fuzz(slice st, slice d, slice out) {
  i64 n = ldw(st, 24, 8), pos = 0;
  for (i64 i = 0; i < n; i++) {
    i64 r = prng_next(st);
    i64 op = r & 7;
    i64 w = op_width(op);
    i64 off = umulh(prng_next(st), add(sub(d.len, w), 1));
    i64 raw = prng_next(st);
    i64 v = w == 8 ? raw : (raw & sub(shl(1, w * 8), 1));
    i64 res = mem_op(d, op, off, v);
    pos = emit_hex(out, pos, shl(op, 56) | off);
    pos = emit_hex(out, pos, res);
  }
  return emit_hex(out, pos, fnv(d));
}
static i64 trap_probe(slice st, slice d, slice out) {
  i64 op = ldw(st, 16, 8), idx = ldw(st, 24, 8), val = ldw(st, 32, 8), base = ldw(st, 40, 8);
  i64 res = mem_op(d, op, idx, val);
  i64 pos = emit_hex(out, 0, res);
  return dump3(d, out, pos, base);
}

/* ---- structs ---- */
struct Mix { uint8_t a; uint16_t b; uint32_t c; uint64_t d; uint8_t e; int64_t f; uint16_t g; };
struct __attribute__((packed)) PMix { uint8_t a; uint16_t b; uint32_t c; uint64_t d; uint8_t e; int64_t f; uint16_t g; };
struct Tail { uint64_t x; uint8_t y; };
struct Odd { uint16_t p; uint8_t q; uint32_t r; uint8_t s; };
struct __attribute__((packed)) POdd { uint16_t p; uint8_t q; uint32_t r; uint8_t s; };
struct One { uint8_t z; };
struct BigN { uint8_t h; uint64_t f[8191]; };
struct __attribute__((packed)) BigP { uint64_t f[8192]; };

#define FLD(T, m) {(int)offsetof(struct T, m), (int)sizeof(((struct T *)0)->m)}
typedef struct { int off, w; } fld;
static const fld F_MIX[7] = {FLD(Mix, a), FLD(Mix, b), FLD(Mix, c), FLD(Mix, d), FLD(Mix, e), FLD(Mix, f), FLD(Mix, g)};
static const fld F_PMIX[7] = {FLD(PMix, a), FLD(PMix, b), FLD(PMix, c), FLD(PMix, d), FLD(PMix, e), FLD(PMix, f), FLD(PMix, g)};
static const fld F_TAIL[2] = {FLD(Tail, x), FLD(Tail, y)};
static const fld F_ODD[4] = {FLD(Odd, p), FLD(Odd, q), FLD(Odd, r), FLD(Odd, s)};
static const fld F_PODD[4] = {FLD(POdd, p), FLD(POdd, q), FLD(POdd, r), FLD(POdd, s)};
static const fld F_ONE[1] = {FLD(One, z)};
static const fld *const FIELDS[6] = {F_MIX, F_PMIX, F_TAIL, F_ODD, F_PODD, F_ONE};
static const i64 NFIELDS[6] = {7, 7, 2, 4, 4, 1};
static const i64 SIZES[6] = {sizeof(struct Mix), sizeof(struct PMix), sizeof(struct Tail),
                             sizeof(struct Odd), sizeof(struct POdd), sizeof(struct One)};

static int sf_valid(i64 sid, i64 fid) { return sid >= 0 && sid < 6 && fid >= 0 && fid < NFIELDS[sid]; }
static i64 sf_get(slice d, i64 sid, i64 fid, i64 base) {
  if (!sf_valid(sid, fid)) return -1;
  return fget(d, FIELDS[sid][fid].off, FIELDS[sid][fid].w, base);
}
static i64 sf_put(slice d, i64 sid, i64 fid, i64 base, i64 v) {
  if (!sf_valid(sid, fid)) return -1;
  fput(d, FIELDS[sid][fid].off, FIELDS[sid][fid].w, base, v);
  return 0;
}
static i64 sf_off(i64 sid, i64 fid) { return sf_valid(sid, fid) ? FIELDS[sid][fid].off : -1; }
static i64 sf_w(i64 sid, i64 fid) { return sf_valid(sid, fid) ? FIELDS[sid][fid].w : 1; }
static i64 sf_size(i64 sid) { return (sid >= 0 && sid < 6) ? SIZES[sid] : -1; }
static i64 sf_nf(i64 sid) { return (sid >= 0 && sid < 6) ? NFIELDS[sid] : 1; }

static i64 sf_meta(slice out, i64 pos) {
  i64 p = pos;
  for (i64 sid = 0; sid < 6; sid++) {
    p = emit_hex(out, p, sf_size(sid));
    for (i64 fid = 0; fid < sf_nf(sid); fid++) p = emit_hex(out, p, sf_off(sid, fid));
  }
  return p;
}
static i64 sf_round(slice st, slice d, slice out) {
  i64 pos = ldw(st, 200, 8);
  i64 sid = umulh(prng_next(st), 6);
  i64 sz = sf_size(sid);
  i64 base = umulh(prng_next(st), add(sub(d.len, sz), 1));
  i64 nf = sf_nf(sid);
  pos = emit_hex(out, pos, shl(sid, 56) | base);
  for (i64 fid = 0; fid < nf; fid++) {
    i64 w = sf_w(sid, fid);
    i64 raw = prng_next(st);
    i64 v = w == 8 ? raw : (raw & sub(shl(1, w * 8), 1));
    sf_put(d, sid, fid, base, v);
  }
  for (i64 fid = 0; fid < nf; fid++) pos = emit_hex(out, pos, sf_get(d, sid, fid, base));
  return pos;
}
static i64 struct_fuzz(slice st, slice d, slice out) {
  i64 n = ldw(st, 24, 8);
  stw(st, 200, 8, sf_meta(out, 0));
  for (i64 i = 0; i < n; i++) stw(st, 200, 8, sf_round(st, d, out));
  i64 h = fnv(d);
  return emit_hex(out, ldw(st, 200, 8), h);
}
static i64 struct_probe(slice st, slice d, slice out) {
  i64 sid = ldw(st, 16, 8), fid = ldw(st, 24, 8), base = ldw(st, 32, 8), v = ldw(st, 40, 8);
  i64 isput = ldw(st, 48, 8), db = ldw(st, 56, 8);
  i64 res = isput == 1 ? sf_put(d, sid, fid, base, v) : sf_get(d, sid, fid, base);
  i64 pos = emit_hex(out, 0, res);
  return dump3(d, out, pos, db);
}
static i64 big_probe(slice st, slice d, slice out) {
  i64 which = ldw(st, 16, 8), base = ldw(st, 24, 8), v = ldw(st, 32, 8), db = ldw(st, 40, 8);
  i64 pos = emit_hex(out, 0, add(shl((i64)sizeof(struct BigN), 20), (i64)sizeof(struct BigP)));
  int on = (int)offsetof(struct BigN, f[8190]), op = (int)offsetof(struct BigP, f[8191]);
  pos = emit_hex(out, pos, add(shl(on, 20), op));
  if (which == 0) {
    fput(d, on, 8, base, v);
    pos = emit_hex(out, pos, fget(d, (int)offsetof(struct BigN, h), 1, base));
    pos = emit_hex(out, pos, fget(d, on, 8, base));
  } else {
    fput(d, op, 8, base, v);
    pos = emit_hex(out, pos, fget(d, (int)offsetof(struct BigP, f[0]), 8, base));
    pos = emit_hex(out, pos, fget(d, op, 8, base));
  }
  return dump3(d, out, pos, db);
}

/* ---- bounds-check-elimination edge cases ---- */
static i64 bce0(slice s, i64 i0, i64 step) {
  i64 i = i0, acc = 0, k = 0;
  while (i >= 0 && i < s.len && k < 100000) { acc = add(mul(acc, 31), at(s, i)); i = add(i, step); k++; }
  return acc;
}
static i64 bce1(slice s, i64 i0, i64 step) {
  i64 i = i0, acc = 0, k = 0;
  while (i >= 0 && i < s.len && k < 100000) { i = add(i, step); acc = add(mul(acc, 31), at(s, i)); k++; }
  return acc;
}
static i64 bce2(slice s, i64 i0, i64 step) {
  (void)step;
  i64 i = i0, acc = 0, k = 0;
  while (i <= sub(s.len, 8) && k < 100000) { acc = mul(acc, 31) ^ ldw(s, i, 8); i = add(i, 3); k++; }
  return acc;
}
static i64 bce3(slice s, i64 i0, i64 step) {
  i64 i = i0, acc = 0, k = 0;
  while (ult(i, s.len) && k < 64) { acc = add(mul(acc, 31), at(s, i)); i = add(i, step); k++; }
  return acc;
}
static i64 bce4(slice s, i64 i0, i64 step) {
  (void)step;
  if (i0 >= 0 && add(i0, 4) < s.len) return at(s, add(i0, 4));
  return -1;
}
static i64 bce5(slice s, i64 i0, i64 step) {
  (void)step;
  if (i0 >= 0 && i0 < s.len && add(i0, INT64_MAX) < s.len) return at(s, add(i0, INT64_MAX));
  if (i0 >= 0 && i0 <= sub(s.len, 4)) return ldw(s, i0, 4);
  return -1;
}
static i64 bce6(slice s, i64 i0, i64 step) {
  i64 j = i0, acc = 0;
  if (j >= 0 && j < s.len) { acc = at(s, j); j = add(j, step); acc = add(mul(acc, 31), at(s, j)); }
  return acc;
}
static i64 bce7(slice s, i64 i0, i64 step) {
  i64 i = sub(s.len, i0), acc = 0, k = 0;
  while (i >= 0 && k < 100000) { acc = add(mul(acc, 31), at(s, i)); i = sub(i, step); k++; }
  return acc;
}
static i64 bce8(slice s, i64 i0, i64 step) {
  (void)step;
  i64 i = 0, acc = 0, k = 0;
  while (i < s.len && k < 1000) {
    for (i64 j = 0; j < 3; j++) { acc = add(mul(acc, 31), at(s, i)); i = add(i, i0); }
    k++;
  }
  return acc;
}
static i64 bce9(slice s, i64 i0, i64 step) {
  i64 a = i0, b = step, acc = 0;
  if (a >= 0 && a < s.len) {
    i64 na = b, nb = a;
    acc = at(s, nb);
    acc = add(mul(acc, 31), at(s, na));
  }
  return acc;
}
static i64 bce10(slice s, i64 i0, i64 step) {
  i64 i = i0, acc = 0;
  if (i >= 0 && i < s.len) {
    i64 ii = add(i, step);
    acc = at(s, ii);
    acc = add(mul(acc, 31), at(s, i));
  }
  return acc;
}
static i64 bce11(slice s, i64 i0, i64 step) {
  i64 i = i0;
  i64 j = (i >= 0 && i < s.len) ? i : step;
  return at(s, j);
}
static i64 bce12(slice s, i64 i0, i64 step) {
  if (!(i0 < 0 || i0 >= s.len)) {
    if (step < 0 || step < s.len) {
      i64 x = at(s, i0);
      return add(x, mul(256, at(s, step)));
    }
  }
  return -1;
}
static i64 bce13(slice s, i64 i0, i64 step) {
  i64 i = i0, acc = 0, k = 0;
  while (k < 100000) {
    if (i < 0 || i >= s.len) break;
    acc = add(mul(acc, 31), at(s, i));
    i = add(i, step);
    k++;
  }
  return add(acc, at(s, i));
}
static i64 bce14(slice s, i64 i0, i64 step) {
  i64 off = i0, acc = 0, k = 0;
  while (off >= 0 && off <= sub(s.len, (i64)sizeof(struct Mix)) && k < 100000) {
    i64 g = fget(s, F_MIX[6].off, F_MIX[6].w, off);
    i64 c = fget(s, F_MIX[2].off, F_MIX[2].w, off);
    acc = add(mul(acc, 31), add(g, c));
    off = add(off, step);
    k++;
  }
  return acc;
}
static i64 bce15(slice s, i64 i0, i64 step) {
  (void)step;
  i64 a = ldw(s, sub(s.len, 8), 8);
  return a ^ ldw(s, sub(s.len, i0), 2);
}
static i64 bce16(slice s, i64 i0, i64 step) {
  i64 i = i0, acc = 0, k = 0;
  while ((u64)add(i, 2) <= (u64)s.len && k < 100000) { acc = add(mul(acc, 31), ldw(s, i, 2)); i = add(i, step); k++; }
  return acc;
}
static i64 bce17(slice s, i64 i0, i64 step) {
  i64 i = 0, k = 0;
  while (i < s.len && k < 100000) { stw(s, i, 1, add(i, i0) & 255); i = add(i, step); k++; }
  stw(s, 0, 4, step);
  i64 lo = ldw(s, 0, 4);
  return add(lo, shl(at(s, sub(s.len, 1)), 32));
}
static i64 bce18(slice s, i64 i0, i64 step) {
  (void)step;
  i64 i = i0, acc = 0, k = 0;
  while (i < sub(s.len, 3) && k < 100000) { acc = mul(acc, 31) ^ ldw(s, i, 4); i = add(i, 4); k++; }
  return acc;
}
static i64 bce19(slice s, i64 i0, i64 step) {
  i64 i = i0, acc = 0;
  if (i >= 0 && i < sub(s.len, 7)) {
    acc = ldw(s, i, 8);
    i = add(i, 1);
    acc ^= ldw(s, i, 8);
    i = sub(s.len, step);
    acc ^= at(s, i);
  }
  return acc;
}
static i64 bce20(slice s, i64 i0, i64 step) {
  if (s.len < 8) return -1;
  i64 i = i0, acc = 0;
  acc = at(s, 3);
  acc = add(acc, at(s, i));
  acc = add(acc, at(s, sub(add(step, 0), 1)));
  return add(acc, ldw(s, i, 2));
}
static i64 bce21(slice s, i64 i0, i64 step) {
  (void)step;
  if (s.len < 8) return -1;
  i64 i = sub(s.len, 1);
  while (i > 0) {
    if (i == i0) break;
    i = sub(i, 1);
  }
  return at(s, add(i, 7));
}
static i64 bce22(slice s, i64 i0, i64 step) {
  if (s.len < 8) return -1;
  i64 i = i0, k = 0;
  while (s.len >= 0) {
    if (k >= step || k >= 64) break;
    k = add(k, 1);
  }
  return add(k, at(s, i));
}
typedef i64 (*bce_fn)(slice, i64, i64);
static const bce_fn BCE[23] = {bce0, bce1, bce2, bce3, bce4, bce5, bce6, bce7, bce8, bce9, bce10, bce11,
                               bce12, bce13, bce14, bce15, bce16, bce17, bce18, bce19, bce20, bce21, bce22};
static i64 bce_probe(slice st, slice d, slice out) {
  i64 k = ldw(st, 16, 8), i0 = ldw(st, 24, 8), step = ldw(st, 32, 8);
  i64 r = (k >= 0 && k < 23) ? BCE[k](d, i0, step) : -1;
  return emit_hex(out, 0, r);
}

/* ---- call-leaf ABI suite ---- */
static i64 cl0(void) { return 81985529216486895LL; }
static i64 cl1(i64 a) { return mul(a, 3) ^ 1; }
static i64 cl2(i64 a, i64 b) { return mul(a, 3) ^ mul(b, 5); }
static i64 cl3(i64 a, i64 b, i64 c) { return mul(mul(a, 3) ^ b, 5) ^ c; }
static i64 cl4(i64 a, i64 b, i64 c, i64 d) { return mul(cl3(a, b, c), 7) ^ shl(d, 1); }
static i64 cl5(i64 a, i64 b, i64 c, i64 d, i64 e) { return sub(mul(cl4(a, b, c, d), 11), e); }
static i64 cl6(i64 a, i64 b, i64 c, i64 d, i64 e, i64 f) { return mul(cl5(a, b, c, d, e), 13) ^ sar(f, 3); }
static i64 cls(slice s, i64 a, i64 b, i64 c, i64 d) {
  (void)d;
  i64 x = mul(add(s.len, at(s, 5)), a);
  i64 y = mul(b, ldw(s, 1, 2));
  return add(x, y ^ sub(c, ldw(s, 3, 4)));
}
static i64 cl3s(slice s, slice t2, slice u) {
  i64 x = ldw(s, 0, 8);
  return x ^ add(mul(ldw(t2, 8, 8), 3), u.len);
}
static i64 cl_mut(slice d, i64 v) {
  stw(d, 16, 8, v);
  stw(d, 24, 2, v & 65535);
  return ldw(d, 20, 4);
}
static i64 dag4(i64 a) { return mul(a, 7) ^ shr(a, 3); }
static i64 dag3(i64 a, i64 b) { return add(dag4(a), mul(3, dag4(b))); }
static i64 dag2(slice s, i64 a) { return dag3(a, s.len) ^ dag4(add(a, 1)); }
static i64 dag1(slice s, i64 a, i64 b) {
  i64 x = dag2(s, a);
  i64 y = mul(3, dag2(s, b));
  return add(x, add(y, dag3(a, b)));
}
static i64 heavy(i64 a, i64 b) {
  i64 m1 = mulh(a, b), m2 = umulh(a, b), s1 = shl(a, b), s2 = sar(b, a), s3 = shr(a, add(b, 1));
  i64 p = popcnt(a ^ b), z = clz(a), tz = ctz(b), w = bswap(add(a, b));
  return m1 ^ add(m2, s1 ^ add(s2, s3 ^ add(p, z ^ add(tz, w))));
}
static i64 pressure(i64 a, i64 b) {
  i64 p0 = add(a, 1), p1 = b ^ 3, p2 = mul(a, 5), p3 = sub(b, 7), p4 = shl(a, 3), p5 = shr(b, 5), p6 = sar(a, 7);
  i64 p7 = mulh(a, b), p8 = umulh(b, a), p9 = a & b, p10 = a | 255, p11 = popcnt(b), p12 = clz(a), p13 = ctz(b);
  i64 p14 = bswap(a), p15 = neg(b), p16 = ~a, p17 = mul(p0, p1), p18 = add(p2, p3), p19 = p4 ^ p5;
  i64 p20 = shl(p6, p11), p21 = shr(p7, p12), p22 = mul(p8, p13), p23 = add(p9, p14);
  i64 t = add(p22, p23);
  t = p21 ^ t; t = add(p20, t); t = p19 ^ t; t = add(p18, t); t = p17 ^ t; t = add(p16, t); t = p15 ^ t;
  t = add(p14, t); t = p13 ^ t; t = add(p12, t); t = p11 ^ t; t = add(p10, t); t = p9 ^ t; t = add(p8, t);
  t = p7 ^ t; t = add(p6, t); t = p5 ^ t; t = add(p4, t); t = p3 ^ t; t = add(p2, t); t = p1 ^ t;
  return add(p0, t);
}
static i64 clobber(slice out, i64 pos, i64 seed) {
  i64 v[14];
  v[0] = mul(seed, 3); v[1] = add(seed, 11); v[2] = seed ^ 85; v[3] = shl(seed, 5);
  v[4] = sar(seed, 2); v[5] = mulh(seed, v[1]); v[6] = umulh(seed, v[0]); v[7] = sub(v[2], v[3]);
  v[8] = ~v[4]; v[9] = neg(v[5]); v[10] = popcnt(v[6]); v[11] = clz(v[7]);
  v[12] = shr(v[8], v[1]); v[13] = shl(v[9], v[2]);
  i64 r = heavy(v[0], v[1]);
  i64 r2 = heavy(v[2], r);
  i64 r3 = pressure(v[3], r2);
  i64 lo = add(v[0], add(v[1], add(v[2], add(v[3], add(v[4], add(v[5], v[6]))))));
  i64 hi = add(v[7], add(v[8], add(v[9], add(v[10], add(v[11], add(v[12], add(v[13], add(r, add(r2, r3)))))))));
  i64 p = emit_hex(out, pos, lo ^ hi);
  for (int i = 0; i < 14; i++) p = emit_hex(out, p, v[i]);
  p = emit_hex(out, p, r);
  p = emit_hex(out, p, r2);
  return emit_hex(out, p, r3);
}
static i64 call_round(slice st, slice d, slice out) {
  i64 a = gen_val(st), b = gen_val(st), c = gen_val(st), e = gen_val(st), f = gen_val(st), g = gen_val(st);
  i64 p = ldw(st, 200, 8);
  p = emit_hex(out, p, cl0());
  p = emit_hex(out, p, cl1(a));
  p = emit_hex(out, p, cl2(a, b));
  p = emit_hex(out, p, cl3(a, b, c));
  p = emit_hex(out, p, cl4(a, b, c, e));
  p = emit_hex(out, p, cl5(a, b, c, e, f));
  p = emit_hex(out, p, cl6(a, b, c, e, f, g));
  p = emit_hex(out, p, cl6(g, f, e, c, b, a));
  p = emit_hex(out, p, cl6(cl1(a), b, cl2(c, e), cl0(), cl3(f, g, a), g));
  p = emit_hex(out, p, cls(d, a, b, c, e));
  p = emit_hex(out, p, cl3s(d, d, d));
  p = emit_hex(out, p, cl3s(st, d, out));
  i64 before = ldw(d, 16, 8);
  i64 mid = cl_mut(d, a);
  i64 after = ldw(d, 16, 8);
  p = emit_hex(out, p, before);
  p = emit_hex(out, p, mid);
  p = emit_hex(out, p, after);
  p = emit_hex(out, p, ldw(d, 20, 8));
  p = emit_hex(out, p, dag1(d, a, b));
  return clobber(out, p, c);
}
static i64 call_fuzz(slice st, slice d, slice out) {
  i64 n = ldw(st, 24, 8);
  stw(st, 200, 8, 0);
  for (i64 i = 0; i < n; i++) stw(st, 200, 8, call_round(st, d, out));
  return ldw(st, 200, 8);
}

/* ---- mode 10: literal offsets under a proven length (folded displacements) ---- */
static const int COFF[20][2] = {{1, 2}, {3, 4}, {7, 8}, {255, 8}, {256, 4}, {257, 2}, {4095, 1}, {4093, 2},
                                {4094, 8}, {8190, 2}, {8191, 2}, {16380, 4}, {16381, 4}, {32760, 8},
                                {32761, 8}, {32767, 1}, {65528, 8}, {65532, 4}, {65534, 2}, {65535, 1}};
static i64 const_off(slice d, slice out, i64 v) {
  if (d.len < 65536) return emit_hex(out, 0, -1);
  i64 p = 0, om = 1;
  for (int q = 0; q < 20; q++) {
    int off = COFF[q][0], w = COFF[q][1];
    om = mul(om, 3);
    i64 x = add(v, om);
    stw(d, off, w, w == 8 ? x : (i64)((u64)x & (((u64)1 << (8 * w)) - 1)));
  }
  fput(d, (int)offsetof(struct PMix, b), 2, 0, v & 65535);
  fput(d, (int)offsetof(struct PMix, c), 4, 0, v & 4294967295LL);
  fput(d, (int)offsetof(struct PMix, d), 8, 0, ~v);
  fput(d, (int)offsetof(struct BigP, f[4095]), 8, 0, add(v, 77));
  fput(d, (int)offsetof(struct BigN, f[8190]), 8, 0, sub(v, 1));
  fput(d, (int)offsetof(struct BigN, h), 1, 0, v & 255);
  for (int q = 0; q < 20; q++) p = emit_hex(out, p, ldw(d, COFF[q][0], COFF[q][1]));
  p = emit_hex(out, p, fget(d, (int)offsetof(struct PMix, b), 2, 0));
  p = emit_hex(out, p, fget(d, (int)offsetof(struct PMix, c), 4, 0));
  p = emit_hex(out, p, fget(d, (int)offsetof(struct PMix, d), 8, 0));
  p = emit_hex(out, p, fget(d, (int)offsetof(struct BigP, f[4095]), 8, 0));
  p = emit_hex(out, p, fget(d, (int)offsetof(struct BigN, f[8190]), 8, 0));
  p = emit_hex(out, p, fget(d, (int)offsetof(struct BigN, h), 1, 0));
  return p;
}
static i64 const_probe(slice st, slice d, slice out) { return const_off(d, out, ldw(st, 16, 8)); }

/* ---- mode 9: generated random programs (tests/run_alien_s_s1_fuzz.aln writes S1_RP_GEN) ---- */
#ifdef S1_RP_GEN
#include S1_RP_GEN
#else
static i64 rp_dispatch(slice st, slice d, slice out) {
  (void)st;
  (void)d;
  return emit_hex(out, 0, 0);
}
#endif

static i64 s1_main(slice argv, slice data, slice out) {
  i64 mode = ldw(argv, 0, 8);
  stw(argv, 248, 8, ldw(argv, 16, 8));
  switch (mode) {
  case 0: return alu_const(out);
  case 1: return alu_fuzz(argv, out);
  case 2: return mem_fuzz(argv, data, out);
  case 3: return trap_probe(argv, data, out);
  case 4: return struct_fuzz(argv, data, out);
  case 5: return struct_probe(argv, data, out);
  case 6: return big_probe(argv, data, out);
  case 7: return bce_probe(argv, data, out);
  case 8: return call_fuzz(argv, data, out);
  case 9: return rp_dispatch(argv, data, out);
  case 10: return const_probe(argv, data, out);
  default: return 0;
  }
}

int main(void) {
  static uint8_t in_buf[4096];
  uint8_t *argv_buf = calloc(1, ARGV_CAP);
  uint8_t *data_buf = calloc(1, DATA_CAP);
  uint8_t *out_buf = calloc(1, OUT_CAP);
  if (!argv_buf || !data_buf || !out_buf) return 98;
  ssize_t n = read(0, in_buf, sizeof in_buf);
  slice in = {in_buf, n < 0 ? 0 : (i64)n};
  ARGV = (slice){argv_buf, ARGV_CAP};
  DATA = (slice){data_buf, DATA_CAP};
  OUT = (slice){out_buf, OUT_CAP};
  i64 dlen = s1_parse(in, ARGV, DATA);
  if (dlen > DATA_CAP) return 97;
  i64 nout = s1_main(ARGV, (slice){data_buf, dlen}, OUT);
  if (nout < 0 || nout > OUT_CAP) return 96;
  if (nout > 0 && fwrite(out_buf, 1, (size_t)nout, stdout) != (size_t)nout) return 95;
  free(argv_buf);
  free(data_buf);
  free(out_buf);
  return 0;
}
