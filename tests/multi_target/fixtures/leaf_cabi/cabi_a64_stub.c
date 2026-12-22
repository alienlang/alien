/* tests/multi_target/fixtures/leaf_cabi/cabi_a64_stub.c
 * Shared minimal freestanding Linux AArch64 _start + pthread/TLS-counter stub for Pure-Alien leaf_cabi hosts. */
typedef unsigned long u64;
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
