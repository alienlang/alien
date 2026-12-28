/* AMPK native open host layer (Sections 4.4, 7.3, 7.4). ampk_open_s.als decides every step of a budget and open; this file runs
 * the OS calls, reader callbacks and runtime entry points it asks for, admits under the ledger lock and closes. Cold (-Os). */
#define _DEFAULT_SOURCE
#include "ampk_rt_internal.h"
#if !defined(__wasm__)
enum { RUN_BUDGET, RUN_READER, RUN_FD, RUN_PATH };
#if AMPK_HAS_HEADER(<pthread.h>) && AMPK_HAS_HEADER(<sys/mman.h>)
#include "ampk_meta_tail.h"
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
#if !defined(__has_feature)
#define __has_feature(x) 0
#endif
/* Records shared with ampk_open_s.als, then the operations its steps return. */
typedef struct {
    uint64_t pc, kind, bad, ios; int64_t fd; uint64_t fsize, at, ptr, len, got, err, stack, r0; int64_t stack_min;
    uint64_t model_size, pool_size, slab, slot, tier, backend, weights, metal, tried, reason, pos, end, plan, dst, sec, pad[3];
    uint8_t prefix[AMPK_PREFIX_BYTES]; ampk_prefix_info pi; ampk_layout lay; ampk_budget_info bi[2]; ampk_metal_qual_entry qe;
} open_run;
typedef struct { uint64_t pc; int64_t fd; uint64_t at, len, ok, out, name, cur, state[8]; char file[2][4096], text[2][4096], path[4096]; uint64_t scan[2]; } open_probe;
enum { OP_DONE, OP_OPEN, OP_STAT, OP_TIER, OP_SIZE, OP_READ, OP_PREFIX, OP_LAYOUT, OP_METAL_FIT, OP_ADMIT, OP_LEDGER, OP_MAP, OP_UNMAP, OP_META_TAIL,
       OP_SECTIONS, OP_POOL, OP_NO_METAL, OP_METAL };
#define P(T, f, o, s) (offsetof(T, f) == (o) && sizeof(((const T *)0)->f) == (s))
#define R(f, i) P(open_run, f, 8u * (i), 8u)
#define Q(f, i) P(open_probe, f, 8u * (i), 8u)
_Static_assert(sizeof(void *) == 8u && sizeof(ampk_open_opts) == 64u && P(ampk_open_opts, weights, 0u, 4u) && P(ampk_open_opts, threads, 8u, 4u) &&
    P(ampk_open_opts, backend, 12u, 4u) && P(ampk_open_opts, memory_ceiling, 16u, 8u) && P(ampk_open_opts, margin_bytes, 24u, 8u) &&
    P(ampk_open_opts, disable_avail_check, 32u, 4u) && P(ampk_open_opts, metal_profile_policy, 56u, 4u) && sizeof(ampk_budget_info) == 88u &&
    P(ampk_budget_info, total_bytes, 0u, 8u) && P(ampk_budget_info, owned_bytes, 8u, 8u) && P(ampk_budget_info, cgroup_bytes, 24u, 8u) &&
    P(ampk_budget_info, margin_bytes, 32u, 8u), "ampk_open_s and ampk_open_layout_s options and budget");
_Static_assert(R(pc, 0) && R(kind, 1) && R(bad, 2) && R(ios, 3) && R(fd, 4) && R(fsize, 5) && R(at, 6) && R(ptr, 7) && R(len, 8) && R(got, 9) && R(err, 10) &&
    R(stack, 11) && R(r0, 12) && R(stack_min, 13) && R(model_size, 14) && R(pool_size, 15) && R(slab, 16) && R(slot, 17) && R(tier, 18) && R(backend, 19) &&
    R(weights, 20) && R(metal, 21) && R(tried, 22) && R(reason, 23) && R(pos, 24) && R(end, 25) && R(plan, 26) && R(dst, 27) && R(sec, 28) &&
    P(open_run, prefix, 256u, 1152u) && P(open_run, pi, 1408u, 576u) && P(open_run, lay, 1984u, 296u) && P(open_run, bi, 2280u, 176u) &&
    offsetof(open_run, qe) == 2456u, "ampk_open_s run record");
_Static_assert(Q(pc, 0) && Q(fd, 1) && Q(at, 2) && Q(len, 3) && Q(ok, 4) && Q(out, 5) && Q(name, 6) && Q(cur, 7) && P(open_probe, state, 64u, 64u) &&
    P(open_probe, file, 128u, 8192u) && P(open_probe, text, 8320u, 8192u) && P(open_probe, path, 16512u, 4096u) && P(open_probe, scan, 20608u, 16u),
    "ampk_open_proc_s probe record");
_Static_assert(P(ampk_prefix_info, count, 8u, 4u) && P(ampk_prefix_info, sec, 16u, 512u) && P(ampk_prefix_info, idx[AMPK_SEC_WEIGHTS], 540u, 4u) &&
    P(ampk_prefix_info, meta, 568u, 8u) && sizeof(ampk_model) == 3792u && P(ampk_model, pi, 104u, 576u) && P(ampk_model, lay, 680u, 296u) &&
    P(ampk_model, meta_sec, 2112u, 8u) && P(ampk_model, r0_bounce, 2168u, 8u) && P(ampk_model, tier, 2400u, 8u) && P(ampk_model, pool, 2408u, 8u) &&
    P(ampk_model, metal_active, 3664u, 4u) && P(ampk_model, metal_stats, 3672u, 104u), "ampk_open_s prefix and model");
/* The layout leaf writes the whole layout and budget. The open leaf also reads and copies their fields. */
_Static_assert(P(ampk_open_opts, max_ctx, 4u, 4u) && P(ampk_open_opts, max_input, 40u, 4u) &&
    P(ampk_budget_info, measured_bytes, 16u, 8u) && P(ampk_budget_info, slab_bytes, 40u, 8u) &&
    P(ampk_budget_info, worker_stack_bytes, 48u, 8u) && P(ampk_budget_info, mapped_weights_bytes, 56u, 8u) &&
    P(ampk_budget_info, eff_ctx, 64u, 4u) && P(ampk_budget_info, eff_threads, 68u, 4u) &&
    P(ampk_budget_info, wasm_initial_extent, 72u, 8u) && P(ampk_budget_info, wasm_retained_bytes, 80u, 8u),
    "ampk_open_layout_s options and budget fields");
_Static_assert(P(ampk_layout, r0_off, 0u, 8u) && P(ampk_layout, r0_size, 8u, 8u) && P(ampk_layout, r0_gpu_off, 16u, 8u) &&
    P(ampk_layout, r1_off, 24u, 8u) && P(ampk_layout, r1_size, 32u, 8u) &&
    P(ampk_layout, r2_off, 40u, 8u) && P(ampk_layout, r2_size, 48u, 8u) &&
    P(ampk_layout, r3_off, 56u, 8u) && P(ampk_layout, r3_size, 64u, 8u) &&
    P(ampk_layout, r4_off, 72u, 8u) && P(ampk_layout, r4_size, 80u, 8u) &&
    P(ampk_layout, r5_off, 88u, 8u) && P(ampk_layout, r5_size, 96u, 8u) &&
    P(ampk_layout, slab_size, 104u, 8u) && P(ampk_layout, per_thread_scratch, 112u, 8u) &&
    P(ampk_layout, kv_row_bytes, 120u, 8u) && P(ampk_layout, kv_head_stride, 128u, 8u) &&
    P(ampk_layout, kv_side_stride, 136u, 8u) && P(ampk_layout, kv_layer_stride, 144u, 8u) &&
    P(ampk_layout, plan_work_off, 152u, 8u) && P(ampk_layout, plan_work_size, 160u, 8u) &&
    P(ampk_layout, rank_bmp_off, 168u, 8u) && P(ampk_layout, rank_bmp_size, 176u, 8u) &&
    P(ampk_layout, trie_off, 184u, 8u) && P(ampk_layout, trie_size, 192u, 8u) &&
    P(ampk_layout, vocab_idx_off, 200u, 8u) && P(ampk_layout, vocab_idx_size, 208u, 8u) &&
    P(ampk_layout, meta_off, 216u, 8u) && P(ampk_layout, tensors_off, 224u, 8u) &&
    P(ampk_layout, plan_off, 232u, 8u) && P(ampk_layout, memplan_off, 240u, 8u) && P(ampk_layout, tok_off, 248u, 8u) &&
    P(ampk_layout, wasm_ingress_off, 256u, 8u) && P(ampk_layout, wasm_ingress_size, 264u, 8u) &&
    P(ampk_layout, vis_ws_off, 272u, 8u) && P(ampk_layout, vis_ws_size, 280u, 8u) &&
    P(ampk_layout, eff_ctx, 288u, 4u) && P(ampk_layout, eff_threads, 292u, 4u), "ampk_open_layout_s layout fields");
_Static_assert(sizeof(ampk_section) == 32u && P(ampk_section, kind, 0u, 4u) &&
    P(ampk_section, offset, 8u, 8u) && P(ampk_section, size, 16u, 8u), "ampk_open_s section fields");
_Static_assert(P(ampk_model, eff_ctx, 8u, 4u) && P(ampk_model, eff_threads, 12u, 4u) &&
    P(ampk_model, weights_mode, 16u, 4u) && P(ampk_model, ledger_slot, 20u, 4u) &&
    P(ampk_model, slab_base, 32u, 8u) && P(ampk_model, slab_size, 40u, 8u) &&
    P(ampk_model, weights_base, 48u, 8u) && P(ampk_model, weights_size, 56u, 8u) &&
    P(ampk_model, weights_map_base, 64u, 8u) && P(ampk_model, weights_map_size, 72u, 8u) &&
    P(ampk_model, owned_bytes, 80u, 8u) && P(ampk_model, budget_b, 88u, 8u) && P(ampk_model, budget_b_cg, 96u, 8u) &&
    P(ampk_model, tensors_sec, 2120u, 8u) && P(ampk_model, plan_sec, 2128u, 8u) && P(ampk_model, memplan_sec, 2136u, 8u) &&
    P(ampk_model, r2_static, 2144u, 8u) && P(ampk_model, r3_kv, 2152u, 8u) && P(ampk_model, r4_scratch, 2160u, 8u) &&
    P(ampk_model, metal_obj_created, 3668u, 4u) && P(ampk_model, metal_stats.active, 3672u, 4u) &&
    P(ampk_model, metal_stats.profile, 3676u, 4u) && P(ampk_model, metal_stats.object_created, 3684u, 4u) &&
    P(ampk_model, metal_stats.residual_bytes, 3688u, 8u), "ampk_open_s model fields");
_Static_assert(AMPK_M_MODEL_KIND == 0u && AMPK_M_STATIC_REGION == 8u && AMPK_M_LAYERS == 36u &&
    AMPK_M_KV_HEADS == 56u && AMPK_M_HEAD_DIM == 60u && AMPK_M_T_MAX == 68u && AMPK_M_KV_FORMAT == 76u &&
    AMPK_M_MERGES == 164u && AMPK_M_SPECIAL_BYTES == 168u && offsetof(open_run, prefix) + AMPK_META_OFFSET == 896u,
    "ampk_open_s and ampk_open_layout_s META fields");
_Static_assert(sizeof(ampk_sampling) == 48u && P(ampk_sampling, temperature, 0u, 8u) && P(ampk_sampling, top_k, 8u, 4u) &&
    P(ampk_sampling, top_p, 16u, 8u) && P(ampk_sampling, min_p, 24u, 8u) &&
    P(ampk_sampling, repetition_penalty, 32u, 8u) && P(ampk_sampling, seed, 40u, 8u), "ampk_host_s sampling fields");
_Static_assert(AMPK_WEIGHTS_MAP == 1 && AMPK_BACKEND_CPU == 1 && AMPK_BACKEND_METAL_REQUIRED == 3 && AMPK_METAL_POLICY_STRICT_ONLY == 1 && AMPK_MTL_REJ_BUDGET == 7 &&
    AMPK_ERR_ARG == 1 && AMPK_ERR_FORMAT == 2 && AMPK_ERR_MEMORY == 3 && AMPK_ERR_UNSUPPORTED == 4 && AMPK_ERR_MAP == 7 && AMPK_SEC_TENSORS == 2u &&
    AMPK_SEC_PLAN == 4u && AMPK_SEC_MEMPLAN == 5u && AMPK_SEC_TOKENIZER == 6u && AMPK_M_MAX_THREADS == 172u && AMPK_META_OFFSET == 640u &&
    AMPK_META_PREFIX_BYTES == 512u && AMPK_PREFIX_BYTES == 1152u && AMPK_BOUNCE_BYTES == 65536u && AMPK_MIN_WORKER_STACK == 65536u &&
    AMPK_MARGIN_FLOOR == 33554432ull && AMPK_FILE_LIMIT == 1ull << 40 && OP_METAL == 17, "ampk_open_s constants");
#undef Q
#undef R
#undef P
AMPK_INTERNAL int64_t ampk_open_next(AMPK_RW, AMPK_RO, AMPK_RW, int64_t), ampk_open_probe(AMPK_RW, AMPK_RW, AMPK_RW, int64_t);
AMPK_INTERNAL int ampk_test_find_cgroup2_mount_fd(int fd, char *mnt_out, size_t mnt_cap, char *root_out, size_t root_cap) {
    if (fd < 0 || !mnt_out || !mnt_cap || !root_out || !root_cap) return 0;
    char rbuf[4096], line[4096]; uint32_t st[4] = {0u, 0u, 0u, 0u};
    int64_t mc = (int64_t)(mnt_cap > 65536u ? 65536u : mnt_cap), rc = (int64_t)(root_cap > 65536u ? 65536u : root_cap);
    for (;;) {
        ssize_t n = read(fd, rbuf, sizeof(rbuf)); if (n < 0) { if (errno == EINTR) continue; return 0; }
        st[0] = 0u;
        while (ampk_open_e6_scan_line(rbuf, (int64_t)n, line, (int64_t)sizeof(line), st, 16))
            if (ampk_open_parse_cg2_mount(line, (int64_t)st[3], mnt_out, mc, root_out, rc)) return 1;
        if (!n) return 0;
    }
}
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
void ampk_test_set_avail_hook(ampk_avail_hook_fn fn, void *ctx) { pthread_mutex_lock(&g_mu); g_hooks[0] = (struct hook){fn, ctx}; pthread_mutex_unlock(&g_mu); }
void ampk_test_set_cgroup_hook(ampk_avail_hook_fn fn, void *ctx) { pthread_mutex_lock(&g_mu); g_hooks[1] = (struct hook){fn, ctx}; pthread_mutex_unlock(&g_mu); }
void ampk_test_ledger_totals(uint64_t *b, uint64_t *cg) {
    pthread_mutex_lock(&g_mu); if (b) { *b = g_ledger[0]; } if (cg) { *cg = g_ledger[1]; } pthread_mutex_unlock(&g_mu); }
uint32_t ampk_test_model_stack_bytes(const ampk_model *m) { uint32_t pool = m ? ampk_pool_max_stack_used(m->pool) : 0u; return m && m->max_stack_used > pool ? m->max_stack_used : pool; }
static void ledger_set(uint32_t slot, uint64_t b, uint64_t cg) { /* resize a claimed slot; zero bytes free it */
    pthread_mutex_lock(&g_mu); ampk_open_ledger_set(g_ledger, sizeof(g_ledger), slot, (int64_t)b, (int64_t)cg, b != 0u); pthread_mutex_unlock(&g_mu); }
static void release(ampk_model *m) { /* the slot outlives the slab that holds the model */
    uint32_t slot = m->ledger_slot; ampk_metal_close(m); if (m->pool) ampk_pool_destroy(m->pool);
    if (m->weights_map_base) { munmap(m->weights_map_base, (size_t)m->weights_map_size); } munmap(m, (size_t)m->slab_size); ledger_set(slot, 0u, 0u); }
AMPK_NOINLINE int headroom(int cg, uint64_t *v) { /* host available memory or cgroup v2 headroom; the ledger lock is held */
    if (g_hooks[cg].fn) { int ok = 0; uint64_t x = g_hooks[cg].fn(g_hooks[cg].ctx, &ok); if (ok) *v = x; return ok; }
#if defined(__linux__)
    static const char names[5][24] = {"/proc/meminfo", "/proc/self/cgroup", "/proc/self/mountinfo", "/memory.max", "/memory.current"};
    open_probe p; int64_t r = 0; p.pc = (uint64_t)cg;
    for (;;) switch (ampk_open_probe(&p, offsetof(open_probe, text), p.text, sizeof(p.text), p.path, sizeof(p.path) + sizeof(p.scan), r)) {
        case 1: AMPK_MEMCPY(p.path + p.cur, names[p.name], sizeof(names[0])); r = p.fd = open(p.path, O_RDONLY | O_CLOEXEC); break;
        case 2: do r = read((int)p.fd, (char *)&p + p.at, p.len); while (r < 0 && errno == EINTR); break;
        case 3: r = close((int)p.fd); break;
        default: if (p.ok) *v = p.out; return (int)p.ok;
    }
#elif defined(__APPLE__)
    if (!cg && PHYSICAL_IOS) { *v = (uint64_t)os_proc_available_memory(); return 1; }
    vm_size_t page = 0; vm_statistics64_data_t st; mach_msg_type_number_t n = HOST_VM_INFO64_COUNT; host_page_size(mach_host_self(), &page);
    if (cg || host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&st, &n) != KERN_SUCCESS) return 0;
    *v = ((uint64_t)st.free_count + (uint64_t)st.inactive_count) * (uint64_t)page; return 1;
#endif
    return 0;
}
#else
static void release(ampk_model *m) { (void)m; }
#endif
AMPK_NOINLINE int run(uint64_t kind, const ampk_reader *r, int fd, const char *path, const ampk_open_opts *o, ampk_model **mp, ampk_budget_info *bi, ampk_err *e) {
#if defined(PHYSICAL_IOS)
    static const ampk_open_opts defaults; if (!o) o = &defaults;
    open_run s = {.kind = kind, .fd = -1, .dst = (uintptr_t)s.prefix, .ios = PHYSICAL_IOS, .model_size = sizeof(ampk_model),
                  .pool_size = ampk_pool_struct_bytes(2u), .stack_min = PTHREAD_STACK_MIN};
#if defined(__SANITIZE_ADDRESS__) || __has_feature(address_sanitizer)
    if (s.stack_min < 524288) s.stack_min = 524288;
#endif
    s.bad = (!mp && !bi) || (kind == RUN_PATH ? !path : kind == RUN_FD ? fd < 0 : !r || !r->size || (!r->read_at && !r->read_seq));
    for (int64_t rc = 0, checks;;) {
        ampk_model *m = (ampk_model *)(uintptr_t)s.slab; struct stat st; ampk_diag diag; const ampk_tier *tier; size_t got = 0u; int made = 0; uint32_t why = 0u; uint64_t room[2] = {0u, 0u};
        int64_t op = ampk_open_next(&s, sizeof(s), o, sizeof(*o), m, m ? (int64_t)s.lay.slab_size : 0, rc); void *p = (void *)(uintptr_t)s.ptr;
        switch (op) {
        case OP_OPEN: rc = s.fd = path ? open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK) : fcntl(fd, F_DUPFD_CLOEXEC, 0);
            if (path) { (void)fcntl((int)rc, F_SETFL, 0); } break; /* O_NONBLOCK only keeps a FIFO from blocking the open */
        case OP_STAT: rc = fstat((int)s.fd, &st) || !S_ISREG(st.st_mode) ? -1 : (int64_t)st.st_size; break;
        case OP_TIER: tier = o->force_tier ? ampk_find_tier(o->force_tier) : ampk_select_tier(ampk_cpu_detect());
            rc = tier && ampk_tier_supported(tier, ampk_cpu_detect()) ? (intptr_t)tier : 0; break;
        case OP_SIZE: rc = r->size(r->ctx, &s.fsize); break;
        case OP_READ: if (s.fd < 0) { rc = ampk_read_once(r, s.at, p, (size_t)s.len, &got); s.got = got; break; }
            do rc = pread((int)s.fd, p, (size_t)s.len, (off_t)s.at); while (rc < 0 && errno == EINTR); s.got = rc > 0 ? (uint64_t)rc : 0u; rc = rc < 0; break;
        case OP_PREFIX: rc = ampk_validate_prefix(s.prefix, s.fsize, 0, &s.pi, &diag); break;
        case OP_LAYOUT: rc = ampk_compute_layout(&s.pi, o, s.r0, s.stack, &s.lay, &s.bi[0], e); s.bi[1] = s.bi[0]; break;
        case OP_METAL_FIT: rc = ampk_metal_prefix_eligible(&s.pi, (uint32_t)s.weights, ampk_apple_is_ios_on_mac(), &s.bi[0], o, &s.qe, &s.bi[1], &why); s.reason = why; break;
        case OP_ADMIT: pthread_mutex_lock(&g_mu); checks = o->disable_avail_check ? 0 : !headroom(0, &room[0]) ? -1 : headroom(1, &room[1]) ? 3 : 1;
            do rc = ampk_open_admit(g_ledger, sizeof(g_ledger), &s.bi[s.metal], sizeof(s.bi[0]), o, sizeof(*o), (int64_t)room[0], (int64_t)room[1], checks);
            while (rc < 0 && s.metal && s.backend != AMPK_BACKEND_METAL_REQUIRED && !--s.metal); /* fall back to the CPU budget */
            pthread_mutex_unlock(&g_mu); break;
        case OP_LEDGER: ledger_set((uint32_t)s.slot, s.len, s.at); break;
        case OP_MAP: p = m ? mmap(NULL, (size_t)s.len, PROT_READ, MAP_PRIVATE, (int)s.fd, (off_t)s.at) /* WEIGHTS, or the slab */
                           : mmap(NULL, (size_t)s.len, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0); rc = p == MAP_FAILED ? 0 : (intptr_t)p; break;
        case OP_UNMAP: munmap(p, (size_t)s.len); break;
        case OP_META_TAIL: rc = ampk_validate_meta_tail(m->meta_sec + AMPK_META_PREFIX_BYTES, s.pos - AMPK_PREFIX_BYTES,
                                                        ampk_meta32(&m->pi, AMPK_M_VOCAB), ampk_meta32(&m->pi, AMPK_M_MODEL_KIND), e); break;
        case OP_SECTIONS: rc = ampk_validate_loaded_sections(m, m->slab_base + m->lay.r1_off, m->pi.sec[0].offset + m->pi.sec[0].size, e);
            if (!rc) { rc = ampk_init_roles(m, e); } /* Regions 2 to 4 are adjacent; touch them before the first step */
            if (!rc) { AMPK_MEMSET(m->r2_static, 0, (size_t)(m->lay.r4_off + m->lay.r4_size - m->lay.r2_off)); } break;
        case OP_POOL: m->par_run = ampk_pool_run; m->par_run_dyn = ampk_pool_run_dyn; m->record_sp = ampk_pool_record_sp;
            rc = ampk_pool_init(m->pool, m->eff_threads, (size_t)s.stack, (int)o->disable_thread_pinning, &m->max_stack_used); break;
        case OP_NO_METAL: ampk_metal_fill_stats(&m->metal_stats, 0u, (uint32_t)s.reason, 0u, 0u, &s.qe); break;
        case OP_METAL: rc = ampk_metal_init(m, &s.qe, &made, s.backend == AMPK_BACKEND_METAL_REQUIRED ? e : NULL); s.got = made != 0;
            if (!rc) { m->metal_exec_step = ampk_metal_exec_step; m->metal_sample_argmax = ampk_metal_sample_argmax; } break;
        default: if (s.fd >= 0) close((int)s.fd);
            if (!s.err) { if (mp) *mp = m; else *bi = s.bi[s.metal]; return AMPK_OK; }
            if (m) release(m);
            return s.err < 256u ? (int)s.err : ampk_set_listed_err(e, (int)(s.err & 255u), k_errors, (int64_t)(s.err >> 8) - 1);
        }
    }
#else
    int policy = o && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY; (void)kind; (void)r; (void)fd; (void)path; (void)mp; (void)bi;
    return ampk_set_err(e, policy ? AMPK_ERR_ARG : AMPK_ERR_UNSUPPORTED, policy ? "unknown metal_profile_policy" : "freestanding build");
#endif
}
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *bi, ampk_err *e) { return run(RUN_BUDGET, r, -1, NULL, o, NULL, bi, e); }
int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **m, ampk_err *e) { return run(RUN_READER, r, -1, NULL, o, m, NULL, e); }
int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **m, ampk_err *e) { return run(RUN_FD, NULL, fd, NULL, o, m, NULL, e); }
int ampk_open_path(const char *path, const ampk_open_opts *o, ampk_model **m, ampk_err *e) { return run(RUN_PATH, NULL, -1, path, o, m, NULL, e); }
int ampk_open_path_raw(const char *path, const ampk_open_opts *o, ampk_model **m, ampk_err *e) { return run(RUN_PATH, NULL, -1, path, o, m, NULL, e); }
void ampk_close(ampk_model *m) { if (m) release(m); }
#endif
