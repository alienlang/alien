/* Native x86-64 7-round rotated shootout harness: Alien (--lib --freestanding -O2) vs Clang -O3 vs Rust no_std -O3.
 * Links precompiled object files with -fno-lto so all three languages cross identical extern "C" boundaries.
 * Emits a JSON object of exact medians and CVs to stdout; exits non-zero on any parity mismatch.
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <time.h>

int dsp_alien_lib_init(void), il_alien_lib_init(void), crc_alien_lib_init(void), pw_alien_lib_init(void);
int64_t dsp_ring_fold(int64_t, int64_t);
int64_t interlock_step(int64_t, int64_t);
int64_t frame_pack_hdr(int64_t, int64_t, int64_t);
int64_t frame_verify_hdr(int64_t);
int64_t power_duty_limit(int64_t, int64_t);
int64_t power_budget_admit(int64_t, int64_t, int64_t);

int64_t c_dsp_ring_fold(int64_t, int64_t);
int64_t c_interlock_step(int64_t, int64_t);
int64_t c_frame_pack_hdr(int64_t, int64_t, int64_t);
int64_t c_frame_verify_hdr(int64_t);
int64_t c_power_duty_limit(int64_t, int64_t);
int64_t c_power_budget_admit(int64_t, int64_t, int64_t);

int64_t rs_dsp_ring_fold(int64_t, int64_t);
int64_t rs_interlock_step(int64_t, int64_t);
int64_t rs_frame_pack_hdr(int64_t, int64_t, int64_t);
int64_t rs_frame_verify_hdr(int64_t);
int64_t rs_power_duty_limit(int64_t, int64_t);
int64_t rs_power_budget_admit(int64_t, int64_t, int64_t);

enum { ROUNDS = 7 };

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec * 1000.0 + ts.tv_nsec * 1e-6;
}

static void stats(const double raw[ROUNDS], double *med_out, double *cv_out) {
  double a[ROUNDS];
  double sum = 0.0;
  for (int i = 0; i < ROUNDS; ++i) { a[i] = raw[i]; sum += a[i]; }
  for (int i = 0; i < ROUNDS; ++i)
    for (int j = i + 1; j < ROUNDS; ++j)
      if (a[j] < a[i]) { double t = a[i]; a[i] = a[j]; a[j] = t; }
  double mean = sum / ROUNDS;
  double var = 0.0;
  for (int i = 0; i < ROUNDS; ++i) { double d = raw[i] - mean; var += d * d; }
  *med_out = a[ROUNDS / 2];
  *cv_out = (mean > 0.0) ? (sqrt(var / ROUNDS) / mean) : 0.0;
}

static int64_t run_dsp_a(void) { int64_t s = 1; for (int i = 0; i < 2000; ++i) s = dsp_ring_fold(s, 50000); return s; }
static int64_t run_dsp_c(void) { int64_t s = 1; for (int i = 0; i < 2000; ++i) s = c_dsp_ring_fold(s, 50000); return s; }
static int64_t run_dsp_r(void) { int64_t s = 1; for (int i = 0; i < 2000; ++i) s = rs_dsp_ring_fold(s, 50000); return s; }

static int64_t run_il_a(void) { int64_t st = 0, a = 0; for (int i = 0; i < 20000000; ++i) { st = interlock_step(st, i & 7); a += st; } return a; }
static int64_t run_il_c(void) { int64_t st = 0, a = 0; for (int i = 0; i < 20000000; ++i) { st = c_interlock_step(st, i & 7); a += st; } return a; }
static int64_t run_il_r(void) { int64_t st = 0, a = 0; for (int i = 0; i < 20000000; ++i) { st = rs_interlock_step(st, i & 7); a += st; } return a; }

static int64_t run_crc_a(void) { int64_t a = 0; for (int i = 0; i < 4000000; ++i) { int64_t h = frame_pack_hdr(i & 7, i & 255, (i * 3) & 255); a += frame_verify_hdr(h); } return a; }
static int64_t run_crc_c(void) { int64_t a = 0; for (int i = 0; i < 4000000; ++i) { int64_t h = c_frame_pack_hdr(i & 7, i & 255, (i * 3) & 255); a += c_frame_verify_hdr(h); } return a; }
static int64_t run_crc_r(void) { int64_t a = 0; for (int i = 0; i < 4000000; ++i) { int64_t h = rs_frame_pack_hdr(i & 7, i & 255, (i * 3) & 255); a += rs_frame_verify_hdr(h); } return a; }

static int64_t run_pw_a(void) { int64_t a = 0; for (int i = 0; i < 10000000; ++i) { int64_t l = power_duty_limit(40 + (i & 63), 100 + (i & 2047)); a += power_budget_admit(i & 511, l, 1000); } return a; }
static int64_t run_pw_c(void) { int64_t a = 0; for (int i = 0; i < 10000000; ++i) { int64_t l = c_power_duty_limit(40 + (i & 63), 100 + (i & 2047)); a += c_power_budget_admit(i & 511, l, 1000); } return a; }
static int64_t run_pw_r(void) { int64_t a = 0; for (int i = 0; i < 10000000; ++i) { int64_t l = rs_power_duty_limit(40 + (i & 63), 100 + (i & 2047)); a += rs_power_budget_admit(i & 511, l, 1000); } return a; }

static int bench_one(const char *name, const char *ops, int64_t (*fa)(void), int64_t (*fc)(void), int64_t (*fr)(void), int comma) {
  double ta[ROUNDS], tc[ROUNDS], tr[ROUNDS];
  int64_t ra = fa(), rc = fc(), rr = fr();
  if (ra != rc || ra != rr) {
    fprintf(stderr, "PARITY MISMATCH %s: alien=%lld clang=%lld rust=%lld\n", name, (long long)ra, (long long)rc, (long long)rr);
    return 1;
  }
  for (int r = 0; r < ROUNDS; ++r) {
    int ord = r % 3;
    double t0, t1;
    if (ord == 0) {
      t0 = now_ms(); ra = fa(); t1 = now_ms(); ta[r] = t1 - t0;
      t0 = now_ms(); rc = fc(); t1 = now_ms(); tc[r] = t1 - t0;
      t0 = now_ms(); rr = fr(); t1 = now_ms(); tr[r] = t1 - t0;
    } else if (ord == 1) {
      t0 = now_ms(); rc = fc(); t1 = now_ms(); tc[r] = t1 - t0;
      t0 = now_ms(); rr = fr(); t1 = now_ms(); tr[r] = t1 - t0;
      t0 = now_ms(); ra = fa(); t1 = now_ms(); ta[r] = t1 - t0;
    } else {
      t0 = now_ms(); rr = fr(); t1 = now_ms(); tr[r] = t1 - t0;
      t0 = now_ms(); ra = fa(); t1 = now_ms(); ta[r] = t1 - t0;
      t0 = now_ms(); rc = fc(); t1 = now_ms(); tc[r] = t1 - t0;
    }
    if (ra != rc || ra != rr) return 1;
  }
  double ma, cva, mc, cvc, mr, cvr;
  stats(ta, &ma, &cva);
  stats(tc, &mc, &cvc);
  stats(tr, &mr, &cvr);
  printf("    {\"id\":\"%s\",\"ops\":\"%s\",\"checksum\":%lld,"
         "\"alien_ms\":%.3f,\"clang_ms\":%.3f,\"rust_ms\":%.3f,"
         "\"alien_cv\":%.4f,\"clang_cv\":%.4f,\"rust_cv\":%.4f,"
         "\"vs_clang\":%.3f,\"vs_rust\":%.3f}%s\n",
         name, ops, (long long)ra, ma, mc, mr, cva, cvc, cvr, mc / ma, mr / ma, comma ? "," : "");
  return 0;
}

int main(void) {
  if (dsp_alien_lib_init() || il_alien_lib_init() || crc_alien_lib_init() || pw_alien_lib_init()) {
    fprintf(stderr, "freestanding init failed\n");
    return 2;
  }
  printf("[\n");
  if (bench_one("dsp_ring_fold", "2000 x 50k ring fold", run_dsp_a, run_dsp_c, run_dsp_r, 1)) return 1;
  if (bench_one("interlock_step", "20M FSM transitions", run_il_a, run_il_c, run_il_r, 1)) return 1;
  if (bench_one("crc8_pack_verify", "4M pack+verify pairs", run_crc_a, run_crc_c, run_crc_r, 1)) return 1;
  if (bench_one("power_duty_admit", "10M duty+admit pairs", run_pw_a, run_pw_c, run_pw_r, 0)) return 1;
  printf("]\n");
  return 0;
}
