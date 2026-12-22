/* tests/multi_target/fixtures/leaf_cabi/w4b_w64_cb.c
 * Minimal Win64 ms_abi callback, %r15 witness asm, and 8-thread concurrent ms_abi stress & assertions
 * for host_w4b_win64_emu.aln (re-entrant Win64 callbacks, %r15 checks, and abort-safe pthread barrier stress).
 * Links with win64_msabi_bridge.c + host_w4b_win64_emu.o (all COFF loading & main driver live in Pure .aln). */
#define _GNU_SOURCE
#include <pthread.h>
#include <stdint.h>
#include <string.h>

#define MS __attribute__((ms_abi, force_align_arg_pointer))

extern uint32_t w64_get_last_err(void);
extern void w64_set_last_err(uint32_t e);
extern int64_t w64_get_tls_calls(void);
extern void w64_register_extra(const char *name, void *fn);

static MS int (*fn_lib_detach)(void);
static MS const char *(*fn_last_error)(void);
static MS int64_t (*fn_leaf_read)(void *), (*fn_slow_leaf_read)(void *);
static MS int64_t (*fn_leaf_write)(void *, int64_t), (*fn_nonleaf_alloc)(int64_t), (*fn_trap_err)(int64_t);
static MS int64_t (*fn_probe_entry)(int64_t), (*fn_nest_cleanup)(int64_t), (*fn_inner_cstr)(const char *);
static MS uint64_t (*fn_leaf_mix)(uint64_t, uint64_t);
static int64_t *p_tc_count;
static uint64_t *p_tc_key;
static MS int64_t (*g_cb_ok)(int64_t), (*g_cb_trap)(int64_t);
static unsigned char g_buf[16] = { 73, 19, 27, 41 };
static volatile int g_probe_fail, g_probe_calls, g_concurrent_phase;

volatile int64_t g_w64_slow_witness_calls, g_w64_slow_witness_bad, g_w64_slow_witness_last_sb;
volatile uintptr_t g_w64_xfn1_target;
extern void w4b_w64_slow_witness_stub(void);

__asm__(
  ".text\n.globl w4b_w64_slow_witness_stub\nw4b_w64_slow_witness_stub:\n"
  " pushfq\n pushq %rax\n movq 320(%r15), %rax\n movq %rax, g_w64_slow_witness_last_sb(%rip)\n"
  " lock incq g_w64_slow_witness_calls(%rip)\n cmpq $3, %rax\n je 1f\n"
  " lock incq g_w64_slow_witness_bad(%rip)\n1:\n popq %rax\n popfq\n jmp *g_w64_xfn1_target(%rip)\n"
);

static char *cur_tc(void) { return (char *)pthread_getspecific((pthread_key_t)(*p_tc_key)); }
uint64_t w4b_w64_cur_tc(void) { return (uint64_t)(uintptr_t)cur_tc(); }
uint64_t w4b_w64_witness_addr(void) { return (uint64_t)(uintptr_t)w4b_w64_slow_witness_stub; }
int32_t w4b_w64_cbs_ready(void) { return (g_cb_ok != NULL && g_cb_trap != NULL) ? 1 : 0; }
int64_t w4b_w64_stat(int32_t which) {
  if (which == 0) return g_probe_fail;
  if (which == 1) return g_probe_calls;
  if (which == 2) return __atomic_load_n(&g_w64_slow_witness_bad, __ATOMIC_SEQ_CST);
  return __atomic_load_n(&g_w64_slow_witness_calls, __ATOMIC_SEQ_CST);
}

static MS int64_t cb_reg_cb(MS int64_t (*ok)(int64_t), MS int64_t (*bad)(int64_t)) {
  g_cb_ok = ok; g_cb_trap = bad; return 1;
}
static MS int64_t cb_probe_sb(int64_t tag) {
  char *tc = cur_tc(); __atomic_add_fetch(&g_probe_calls, 1, __ATOMIC_SEQ_CST);
  if (!tc) { g_probe_fail = 1; return -1; }
  int64_t sb = *(volatile int64_t *)(tc + 320);
  if (sb != 3) { g_probe_fail = 2; return -2; }
  if (*(volatile int64_t *)(tc + 70040) < 1) { g_probe_fail = 3; return -3; }
  return tag + sb;
}
static MS int64_t cb_actor_cb(int64_t id) { (void)id; return -30; }
static MS int64_t cb_nest_cb(const char *s, int64_t mode) {
  char *tc = cur_tc();
  if (!tc || !s) return -10;
  if (strcmp(s, "outer-live-cleanup-buf") != 0 && strcmp(s, "outer-try-cleanup-buf") != 0) return -11;
  int64_t saved_head = *(volatile int64_t *)(tc + 70064);
  if (saved_head == 0) return -12;
  int64_t orig_sb = *(volatile int64_t *)(tc + 320);
  *(volatile int64_t *)(tc + 320) = mode;
  w64_set_last_err(4242u);
  int64_t pr = fn_probe_entry(40);
  if (w64_get_last_err() != 4242u) return -22;
  if (pr != 44 || *(volatile int64_t *)(tc + 320) != mode) return -13;
  int64_t w0 = __atomic_load_n(&g_w64_slow_witness_calls, __ATOMIC_SEQ_CST);
  int64_t lf = fn_leaf_read(g_buf);
  int64_t w1 = __atomic_load_n(&g_w64_slow_witness_calls, __ATOMIC_SEQ_CST);
  int64_t sl = fn_slow_leaf_read(g_buf);
  int64_t w2 = __atomic_load_n(&g_w64_slow_witness_calls, __ATOMIC_SEQ_CST);
  if (lf != 73 || sl != 73) return -14;
  if (!__atomic_load_n(&g_concurrent_phase, __ATOMIC_ACQUIRE) ? (w1 != w0 || w2 != w0 + 1) : (w2 <= w1)) return -28;
  if (__atomic_load_n(&g_w64_slow_witness_bad, __ATOMIC_SEQ_CST) != 0) return -25;
  if (*(volatile int64_t *)(tc + 320) != mode) return -26;
  if (w64_get_last_err() != 4242u) return -27;
  if (fn_inner_cstr("nested-inner") != 12) return -15;
  if (*(volatile int64_t *)(tc + 70064) != saved_head) return -16;
  if (fn_trap_err(1) != -99 || fn_last_error() == NULL) return -17;
  if (*(volatile int64_t *)(tc + 320) != mode || *(volatile int64_t *)(tc + 70064) != saved_head) return -18;
  if (g_cb_ok && g_cb_ok(5) != 105) return -19;
  if (fn_last_error() != NULL) return -20;
  if (g_cb_trap && (g_cb_trap(1) != 0 || fn_last_error() == NULL)) return -23;
  if (g_cb_ok && (g_cb_ok(6) != 106 || fn_last_error() != NULL)) return -24;
  if (strcmp(s, "outer-live-cleanup-buf") != 0 && strcmp(s, "outer-try-cleanup-buf") != 0) return -21;
  *(volatile int64_t *)(tc + 320) = orig_sb;
  return (int64_t)strlen(s);
}

void w4b_w64_register_cbs(void) {
  w64_register_extra("w4b_actor_cb", (void *)cb_actor_cb);
  w64_register_extra("w4b_nest_cb", (void *)cb_nest_cb);
  w64_register_extra("w4b_probe_sb", (void *)cb_probe_sb);
  w64_register_extra("w4b_reg_cb", (void *)cb_reg_cb);
}

void w4b_w64_bind(uint64_t detach, uint64_t lasterr, uint64_t lrd, uint64_t slrd, uint64_t lwr, uint64_t nla,
                  uint64_t trap, uint64_t probe, uint64_t nest, uint64_t icstr, uint64_t lmix,
                  uint64_t xfn1, uint64_t tcc, uint64_t tck) {
  fn_lib_detach = (MS int (*)(void))(uintptr_t)detach;
  fn_last_error = (MS const char *(*)(void))(uintptr_t)lasterr;
  fn_leaf_read = (MS int64_t (*)(void *))(uintptr_t)lrd;
  fn_slow_leaf_read = (MS int64_t (*)(void *))(uintptr_t)slrd;
  fn_leaf_write = (MS int64_t (*)(void *, int64_t))(uintptr_t)lwr;
  fn_nonleaf_alloc = (MS int64_t (*)(int64_t))(uintptr_t)nla;
  fn_trap_err = (MS int64_t (*)(int64_t))(uintptr_t)trap;
  fn_probe_entry = (MS int64_t (*)(int64_t))(uintptr_t)probe;
  fn_nest_cleanup = (MS int64_t (*)(int64_t))(uintptr_t)nest;
  fn_inner_cstr = (MS int64_t (*)(const char *))(uintptr_t)icstr;
  fn_leaf_mix = (MS uint64_t (*)(uint64_t, uint64_t))(uintptr_t)lmix;
  g_w64_xfn1_target = (uintptr_t)xfn1;
  p_tc_count = (int64_t *)(uintptr_t)tcc;
  p_tc_key = (uint64_t *)(uintptr_t)tck;
}

static void *cf_unattached_w64(void *p) {
  int *err = (int *)p;
  int64_t c0 = __atomic_load_n(p_tc_count, __ATOMIC_SEQ_CST), tg0 = w64_get_tls_calls();
  int64_t w0 = __atomic_load_n(&g_w64_slow_witness_calls, __ATOMIC_SEQ_CST);
  if (cur_tc() != NULL) { *err = 1; return NULL; }
  w64_set_last_err(0xABCDEF01u);
  int64_t rf = fn_leaf_read(g_buf);
  if (rf != 73 || __atomic_load_n(p_tc_count, __ATOMIC_SEQ_CST) != c0 || w64_get_tls_calls() != tg0 ||
      cur_tc() != NULL || __atomic_load_n(&g_w64_slow_witness_calls, __ATOMIC_SEQ_CST) != w0 ||
      w64_get_last_err() != 0xABCDEF01u) { *err = 2; return NULL; }
  int64_t rs = fn_slow_leaf_read(g_buf);
  char *tc = cur_tc();
  if (rs != rf || !tc || *(volatile int64_t *)(tc + 320) != 3) { *err = 3; return NULL; }
  if (w64_get_last_err() != 0xABCDEF01u) { *err = 6; return NULL; }
  if (__atomic_load_n(&g_w64_slow_witness_calls, __ATOMIC_SEQ_CST) != w0 + 1 ||
      __atomic_load_n(&g_w64_slow_witness_last_sb, __ATOMIC_SEQ_CST) != 3 ||
      __atomic_load_n(&g_w64_slow_witness_bad, __ATOMIC_SEQ_CST) != 0) { *err = 7; return NULL; }
  if (fn_probe_entry(10) != 14) { *err = 4; return NULL; }
  if (fn_lib_detach() != 0) { *err = 5; return NULL; }
  *err = 0; return NULL;
}

int32_t w4b_w64_run_cf(void) {
  int err = -1; pthread_t th;
  if (pthread_create(&th, NULL, cf_unattached_w64, &err) != 0) return -1;
  if (pthread_join(th, NULL) != 0) return -2;
  return err;
}

struct abort_bar {
  pthread_mutex_t mu;
  pthread_cond_t cv;
  int arrived;
  int target;
  int aborted;
};

static void abort_bar_abort(struct abort_bar *b) {
  pthread_mutex_lock(&b->mu);
  b->aborted = 1;
  pthread_cond_broadcast(&b->cv);
  pthread_mutex_unlock(&b->mu);
}

static int abort_bar_wait(struct abort_bar *b) {
  pthread_mutex_lock(&b->mu);
  b->arrived++;
  if (b->arrived >= b->target || b->aborted) pthread_cond_broadcast(&b->cv);
  while (b->arrived < b->target && !b->aborted) pthread_cond_wait(&b->cv, &b->mu);
  int ab = b->aborted;
  pthread_mutex_unlock(&b->mu);
  return ab ? -1 : 0;
}

struct w_arg { int tid; struct abort_bar *bar; int err; };
static void *worker_fail(struct w_arg *a, int code) {
  a->err = code;
  abort_bar_abort(a->bar);
  return NULL;
}

static void *worker_w64(void *p) {
  struct w_arg *a = (struct w_arg *)p; int32_t out = 0;
  for (int i = 0; i < 300; i++) {
    uint64_t u = (uint64_t)(a->tid * 1000 + i) | (1ULL << 62);
    uint64_t exp = (((u + 9ULL) << 13) | ((u + 9ULL) >> 51)) * 11400714819323198485ULL;
    uint32_t tag = (uint32_t)(0x10000u + a->tid * 1000 + i);
    w64_set_last_err(tag);
    if (fn_leaf_mix(u, 9ULL) != exp) return worker_fail(a, 10);
    if (fn_nonleaf_alloc(i) != 2) return worker_fail(a, 13);
    if (w64_get_last_err() != tag) return worker_fail(a, 30);
    if (fn_leaf_read(g_buf) != 73) return worker_fail(a, 11);
    if (fn_leaf_write(&out, a->tid * 100 + i) != 1 || out != a->tid * 100 + i) return worker_fail(a, 12);
    if ((i & 7) == 0) {
      if (fn_leaf_write(NULL, 1) != -5 || fn_last_error() == NULL) return worker_fail(a, 14);
      if (fn_leaf_write(&out, 7) != 1 || fn_last_error() != NULL) return worker_fail(a, 15);
    }
    if ((i & 15) == 1 && fn_nest_cleanup((i & 16) ? 1 : 3) != 23) return worker_fail(a, 16);
    char *tc = cur_tc();
    if (!tc || *(volatile int64_t *)(tc + 70040) != 0 || *(volatile int64_t *)(tc + 208) != 0 ||
        *(volatile int64_t *)(tc + 70064) != 0) return worker_fail(a, 31);
  }
  if ((a->tid & 1) == 0 && (fn_trap_err(1) != -99 || fn_last_error() == NULL)) return worker_fail(a, 17);
  if (abort_bar_wait(a->bar) != 0) { fn_lib_detach(); a->err = -2; return NULL; }
  if ((a->tid & 1) == 0) {
    if (fn_last_error() == NULL || fn_nonleaf_alloc(1) != 2 || fn_last_error() != NULL) { a->err = 18; return NULL; }
  } else {
    if (fn_last_error() != NULL || fn_nonleaf_alloc(2) != 2 || fn_last_error() != NULL) { a->err = 20; return NULL; }
  }
  if (fn_lib_detach() != 0) { a->err = 22; return NULL; }
  a->err = 0; return NULL;
}

int32_t w4b_w64_run_mt(void) {
  __atomic_store_n(&g_concurrent_phase, 1, __ATOMIC_RELEASE);
  pthread_t th[8]; struct w_arg args[8];
  struct abort_bar bar = { PTHREAD_MUTEX_INITIALIZER, PTHREAD_COND_INITIALIZER, 0, 8, 0 };
  int started = 0;
  for (int i = 0; i < 8; i++) {
    args[i].tid = i; args[i].bar = &bar; args[i].err = -1;
    if (pthread_create(&th[i], NULL, worker_w64, &args[i]) != 0) {
      abort_bar_abort(&bar);
      break;
    }
    started++;
  }
  int rc = (started != 8) ? -2 : 0;
  for (int i = 0; i < started; i++) {
    if (pthread_join(th[i], NULL) != 0 || args[i].err != 0) {
      if (rc == 0) rc = args[i].err ? args[i].err : -3;
    }
  }
  pthread_cond_destroy(&bar.cv);
  pthread_mutex_destroy(&bar.mu);
  return rc;
}
