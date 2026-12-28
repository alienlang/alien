/* AMPK native open host layer (Sections 4.4, 7.3, 7.4). ampk_open_s.als decides every step of a budget, open and close, and
 * ampk_open_proc_s.als those of a headroom probe. This file makes the calls they ask for. Cold (-Os). */
#define _DEFAULT_SOURCE
#include "ampk_rt_internal.h"
#if !defined(__wasm__)
#if AMPK_HAS_HEADER(<pthread.h>) && AMPK_HAS_HEADER(<sys/mman.h>)
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <pthread.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
#if defined(__APPLE__)
#include <TargetConditionals.h>
#include <mach/mach.h>
#endif
#if defined(__APPLE__) && TARGET_OS_IPHONE && !TARGET_OS_SIMULATOR
#include <os/proc.h>
extern int ampk_apple_is_ios_on_mac(void); /* strong ref so ld64 extracts ampk_apple.m (Section 7.3) */
#define PHYSICAL_IOS (!ampk_apple_is_ios_on_mac())
#else
#define ampk_apple_is_ios_on_mac() 0
#define os_proc_available_memory() 0
#define PHYSICAL_IOS 0
#endif
#define PTR(v) ((void *)(uintptr_t)(v))
#if !defined(__has_feature)
#define __has_feature(x) 0
#endif
static const char k_errors[] = "invalid arguments to ampk_budget\0invalid arguments to ampk_open\0invalid fd or output pointer\0invalid path or output pointer\0"
    "unknown backend option\0unknown metal_profile_policy\0available-memory check cannot be disabled on physical iOS\0"
    "disable_avail_check requires a non-zero memory_ceiling\0AMPK_WEIGHTS_MAP requires a file path or descriptor\0failed to duplicate fd\0unable to open package path\0"
    "descriptor is not a regular file\0path is not a regular file\0requested CPU tier not supported on this CPU\0invalid package size\0invalid package file size\0"
    "short prefix read\0prefix validation failed\0invalid host stack or region sizing\0Metal backend not eligible for this model or device\0insufficient memory\0"
    "model budget exceeds host memory ceiling\0insufficient host available memory\0insufficient cgroup memory headroom\0admission ledger full\0"
    "unable to query host available memory\0failed to map static slab\0missing WEIGHTS section\0short read of META tail\0non-zero structural gap\0"
    "non-zero gap before WEIGHTS\0non-zero trailing gap\0non-zero end gap\0short optional section read\0short trailing optional section\0short TENSORS read\0"
    "short WEIGHTS read\0short PLAN read\0short MEMPLAN read\0short TOKENIZER read\0file size changed before WEIGHTS mmap\0mmap of WEIGHTS failed\0"
    "trailing bytes past file size\0file size changed during open\0worker pool init failed";
static pthread_mutex_t g_mu = PTHREAD_MUTEX_INITIALIZER;
static uint64_t g_ledger[2 + 3 * 64]; /* reserved, reserved_cg, then the slots of ampk_open_layout_s.als */
static struct hook { ampk_avail_hook_fn fn; void *ctx; } g_hooks[2]; /* host available memory, cgroup v2 headroom */
typedef int64_t step_fn(AMPK_RW, AMPK_RW, AMPK_RW, int64_t);
AMPK_INTERNAL step_fn ampk_open_next, ampk_open_probe;
AMPK_NOINLINE int headroom(uint64_t cg, uint64_t *v);
_Static_assert(sizeof(ampk_model) == 3792u && sizeof(ampk_prefix_info) == 576u && sizeof(ampk_layout) == 296u && sizeof(ampk_budget_info) == 88u &&
    sizeof(ampk_metal_qual_entry) == 120u && sizeof(ampk_open_opts) == 64u && sizeof(g_ledger) == 1552u, "ampk_open_s record; mlm_abi_pins.aln has the fields");
/* Make the calls that step asks for, which ampk_open_s.als lists. The record s holds pc, the words a to d, a second result and the
 * slice that step wants back. aux is the options, or the text buffers of a probe. */
static uint64_t drive(step_fn *step, uint64_t *s, size_t bytes, const void *aux, size_t aux_bytes, ampk_err *e) {
    for (int64_t rc = 0;;) {
        int64_t op = step(s, (int64_t)bytes, PTR(aux), (int64_t)aux_bytes, PTR(s[6]), (int64_t)s[7], rc); uint64_t a = s[1], b = s[2], c = s[3], d = s[4];
        ampk_model *m = PTR(s[6]); const ampk_open_opts *o = aux; const ampk_reader *r = PTR(a); const ampk_tier *t; struct stat st; ampk_diag diag; size_t got = 0u; int fd, made = 0; uint32_t why = 0u;
        switch (op) {
        case 0: return a;
        case 1: rc = fd = a ? open(PTR(a), O_RDONLY | O_CLOEXEC | O_NONBLOCK) : fcntl((int)b, F_DUPFD_CLOEXEC, 0);
            if (a) { (void)fcntl(fd, F_SETFL, 0); } break; /* O_NONBLOCK only keeps a FIFO from blocking the open */
        case 2: rc = close((int)a); break;
        case 3: rc = fstat((int)a, &st) || !S_ISREG(st.st_mode) ? -1 : (int64_t)st.st_size; break;
        case 4: do rc = (int64_t)d < 0 ? read((int)c, PTR(a), (size_t)b) : pread((int)c, PTR(a), (size_t)b, (off_t)d); while (rc < 0 && errno == EINTR); break;
        case 5: rc = ampk_read_once(PTR(c), d, PTR(a), (size_t)b, &got); s[5] = got; break;
        case 6: rc = r->size(r->ctx, PTR(b)); break;
        case 7: fd = (int)b; void *p = mmap(NULL, (size_t)a, fd < 0 ? PROT_READ | PROT_WRITE : PROT_READ, fd < 0 ? MAP_PRIVATE | MAP_ANON : MAP_PRIVATE, fd, (off_t)c);
            rc = p == MAP_FAILED ? 0 : (intptr_t)p; break;
        case 8: munmap(PTR(a), (size_t)b); break;
        case 9: t = o->force_tier ? ampk_find_tier(o->force_tier) : ampk_select_tier(ampk_cpu_detect());
            rc = t && ampk_tier_supported(t, ampk_cpu_detect()) ? (intptr_t)t : 0; break;
        case 10: rc = ampk_validate_prefix(PTR(a), b, 0, PTR(c), &diag); break;
        case 11: rc = ampk_compute_layout(PTR(a), o, b, c, PTR(d), PTR(d + sizeof(ampk_layout)), e); break;
        case 12: rc = ampk_metal_prefix_eligible(PTR(a), (uint32_t)b, ampk_apple_is_ios_on_mac(), PTR(c), o, PTR(c + 2u * sizeof(ampk_budget_info)),
                                                 PTR(c + sizeof(ampk_budget_info)), &why); s[5] = why; break;
        case 13: rc = ampk_validate_meta_tail(m->meta_sec + AMPK_META_PREFIX_BYTES, a, ampk_meta32(&m->pi, AMPK_M_VOCAB), ampk_meta32(&m->pi, AMPK_M_MODEL_KIND), e); break;
        case 14: rc = ampk_validate_loaded_sections(m, PTR(a), b, e); if (!rc) { rc = ampk_init_roles(m, e); } if (!rc) { AMPK_MEMSET(PTR(c), 0, (size_t)d); } break;
        case 15: m->par_run = ampk_pool_run; m->par_run_dyn = ampk_pool_run_dyn; m->record_sp = ampk_pool_record_sp;
            rc = ampk_pool_init(PTR(a), m->eff_threads, (size_t)b, (int)o->disable_thread_pinning, &m->max_stack_used); break;
        case 16: rc = a ? pthread_mutex_lock(&g_mu) : pthread_mutex_unlock(&g_mu); break;
        case 17: rc = headroom(a, PTR(b)); break;
        case 18: rc = ampk_open_admit(g_ledger, sizeof(g_ledger), PTR(a), sizeof(ampk_budget_info), o, sizeof(*o), (int64_t)b, (int64_t)c, (int64_t)d); break;
        case 19: pthread_mutex_lock(&g_mu); ampk_open_ledger_set(g_ledger, sizeof(g_ledger), (int64_t)a, (int64_t)b, (int64_t)c, b != 0u); pthread_mutex_unlock(&g_mu); break;
        case 20: ampk_metal_fill_stats(&m->metal_stats, 0u, (uint32_t)b, 0u, 0u, PTR(a)); break;
        case 21: rc = ampk_metal_init(m, PTR(a), &made, b ? e : NULL); s[5] = made != 0;
            if (!rc) { m->metal_exec_step = ampk_metal_exec_step; m->metal_sample_argmax = ampk_metal_sample_argmax; } break;
        default: ampk_metal_close(m); if (m->pool) ampk_pool_destroy(m->pool);
        }
    }
}
AMPK_NOINLINE int headroom(uint64_t cg, uint64_t *v) { /* host available memory or cgroup v2 headroom; the ledger lock is held */
    if (g_hooks[cg].fn) { int ok = 0; uint64_t x = g_hooks[cg].fn(g_hooks[cg].ctx, &ok); if (ok) *v = x; return ok; }
#if defined(__linux__)
    uint64_t s[2586] = {cg, [6] = (uintptr_t)(s + 2072), 4112}; int ok = (int)drive(ampk_open_probe, s, sizeof(s), s + 1048, 8192u, NULL);
    if (ok) { *v = s[2]; } return ok;
#elif defined(__APPLE__)
    if (!cg && PHYSICAL_IOS) { *v = (uint64_t)os_proc_available_memory(); return 1; }
    vm_size_t page = 0; vm_statistics64_data_t st; mach_msg_type_number_t n = HOST_VM_INFO64_COUNT; host_page_size(mach_host_self(), &page);
    if (cg || host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&st, &n) != KERN_SUCCESS) return 0;
    *v = ((uint64_t)st.free_count + (uint64_t)st.inactive_count) * (uint64_t)page; return 1;
#endif
    return 0;
}
static int run(uint64_t kind, uint64_t src, const ampk_open_opts *o, void *out, ampk_err *e) {
    static const ampk_open_opts defaults; int64_t stack = PTHREAD_STACK_MIN;
#if defined(__SANITIZE_ADDRESS__) || __has_feature(address_sanitizer)
    if (stack < 524288) stack = 524288;
#endif
    uint64_t s[322] = {[8] = kind, src, (uintptr_t)out, PHYSICAL_IOS, (uint64_t)stack, sizeof(ampk_model), ampk_pool_struct_bytes(2u)};
    uint64_t err = drive(ampk_open_next, s, sizeof(s), o ? o : &defaults, sizeof(*o), e);
    return err < 256u ? (int)err : ampk_set_listed_err(e, (int)(err & 255u), k_errors, (int64_t)(err >> 8) - 1);
}
void ampk_close(ampk_model *m) { uint64_t s[32] = {42, [6] = (uintptr_t)m, sizeof(*m)}; if (m) drive(ampk_open_next, s, sizeof(s), NULL, 0u, NULL); }
void ampk_test_set_avail_hook(ampk_avail_hook_fn fn, void *ctx) { pthread_mutex_lock(&g_mu); g_hooks[0] = (struct hook){fn, ctx}; pthread_mutex_unlock(&g_mu); }
void ampk_test_set_cgroup_hook(ampk_avail_hook_fn fn, void *ctx) { pthread_mutex_lock(&g_mu); g_hooks[1] = (struct hook){fn, ctx}; pthread_mutex_unlock(&g_mu); }
void ampk_test_ledger_totals(uint64_t *b, uint64_t *cg) {
    pthread_mutex_lock(&g_mu); if (b) { *b = g_ledger[0]; } if (cg) { *cg = g_ledger[1]; } pthread_mutex_unlock(&g_mu); }
uint32_t ampk_test_model_stack_bytes(const ampk_model *m) { uint32_t pool = m ? ampk_pool_max_stack_used(m->pool) : 0u; return m && m->max_stack_used > pool ? m->max_stack_used : pool; }
#else
static int run(uint64_t kind, uint64_t src, const ampk_open_opts *o, void *out, ampk_err *e) {
    int policy = o && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY; (void)kind; (void)src; (void)out;
    return ampk_set_err(e, policy ? AMPK_ERR_ARG : AMPK_ERR_UNSUPPORTED, policy ? "unknown metal_profile_policy" : "freestanding build");
}
void ampk_close(ampk_model *m) { (void)m; }
#endif
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *bi, ampk_err *e) { return run(0u, (uintptr_t)r, o, bi, e); }
int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **m, ampk_err *e) { return run(1u, (uintptr_t)r, o, m, e); }
int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **m, ampk_err *e) { return run(2u, (uint64_t)fd, o, m, e); }
int ampk_open_path(const char *path, const ampk_open_opts *o, ampk_model **m, ampk_err *e) { return run(3u, (uintptr_t)path, o, m, e); }
int ampk_open_path_raw(const char *path, const ampk_open_opts *o, ampk_model **m, ampk_err *e) { return run(3u, (uintptr_t)path, o, m, e); }
#endif
