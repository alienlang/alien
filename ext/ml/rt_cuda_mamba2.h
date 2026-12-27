#ifndef ALIEN_ML_RT_CUDA_MAMBA2_H
#define ALIEN_ML_RT_CUDA_MAMBA2_H

/* -------------------------------------------------------------------------
 * Native Mamba-2 Structured State Space (SSD) & Hybrid Serving Kernels:
 * thin C11 CUDA driver wrappers. The verb table, validation, shape/overflow/aliasing/
 * alignment checks, split/grid planning and the parameters of every launch live in
 * ext/ml/kernels/rt_w4c_omni_mamba2_leaves.aln (w4c_m2_verb, w4c_m2_run).
 * Pure-Alien PTX overlay (rt_cuda_mamba2_ptx.h) is emitted at build time from
 * ext/ml/kernels/emit_mamba2.aln (13 entries, 0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_mamba2.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_omni_mamba2_leaves.o on PTX builds"
#endif
#include "rt_cuda_mamba2_ptx.h"
#endif

/* Contract of one verb, packed in the word that a *_verb leaf returns. opt is the mask of the tensors that may be 0. */
typedef struct { uint8_t op, ns, ni, kind; uint16_t opt; uint8_t nargs, extra; } RtCuVerb;
_Static_assert(sizeof(RtCuVerb) == 8 && offsetof(RtCuVerb, opt) == 4 && offsetof(RtCuVerb, nargs) == 6, "RtCuVerb must match the *_verb leaves");

/* One launch that a *_run leaf queued. par[0] is the number of kernel parameters, and the bytes after it index the words
 * that hold them: the tensors and integers of the verb in their order, then words that each family adds. */
typedef struct { int32_t fn; uint32_t gx, gy, gz, bx, pad; uint8_t par[24]; } RtCuStep;
_Static_assert(sizeof(RtCuStep) == 48 && offsetof(RtCuStep, bx) == 16 && offsetof(RtCuStep, par) == 24, "RtCuStep must match the *_run leaves");

/* An *_exec function parses the arguments of a verb and plans them, with the request and the tensor descriptors on its stack.
 * Descriptors, and in the families with small verbs also the request, are arrays of run-time size in a block, so that they
 * are gone before the driver runs. What stays are words that hold the kernel parameters: the tensors, the integers, then
 * words that the family adds.
 * A dispatcher sees the verbs of all families. Where a *_request function holds its body, the dispatcher only compares the
 * prefix and calls it with its own arguments, so that a verb of another family needs no stack. */

/* Returns 1 in a way that the compiler cannot fold, so that an array of this size leaves the stack with its block. */
static inline int rt_cu_verb_one(RtCuVerb v) { return 1 + (v.extra >> 7); }

/* Requirements on a tensor that rt_cu_verb_slot looks up. */
enum { RT_CU_ON_DEV = 1, RT_CU_HAS_PTR = 2, RT_CU_HAS_NUMEL = 4 };

/* Unpacks the word of a *_verb leaf. Functions that are not inlined take the word: compilers pass the parts of a struct one
 * by one, on the stack. */
static inline RtCuVerb rt_cu_verb(int64_t word) {
    RtCuVerb v;
    memcpy(&v, &word, sizeof(v));
    return v;
}

/* Looks up tensor i of a verb and stores its handle in h. A 0 handle gives NULL where opt, the mask of the optional ones,
 * allows it. */
static inline bool rt_cu_verb_slot(RtState *st, const char *tok, uint32_t opt, int i, unsigned need, const RtSlot **out, uint64_t *h) {
    if (!rt_parse_u64(tok, h)) return false;
    *out = NULL;
    if (*h == 0) return ((opt >> i) & 1u) != 0;
    const RtSlot *s = rt_lookup_handle(st, *h);
    *out = s;
    return s && (!(need & RT_CU_ON_DEV) || s->is_cuda) && (!(need & RT_CU_HAS_PTR) || s->dev_ptr) && (!(need & RT_CU_HAS_NUMEL) || s->numel >= 0);
}

/* Looks up all tensors of a verb, in order, and stores the slots as words for rt_cu_verb_at. */
static inline bool rt_cu_verb_slots(RtState *st, char **a, RtCuVerb v, unsigned need, uint64_t *w) {
    for (int i = 0, n = v.ns; i < n; ++i) {
        const RtSlot *s;
        uint64_t h;
        if (!rt_cu_verb_slot(st, a[i], v.opt, i, need, &s, &h)) return false;
        w[i] = (uint64_t)(uintptr_t)s;
    }
    return true;
}

/* The slot that rt_cu_verb_slots stored. */
static inline const RtSlot *rt_cu_verb_at(const uint64_t *w) { return (const RtSlot *)(uintptr_t)*w; }

/* Parses n integers that fit in 32 bits. */
static inline bool rt_cu_verb_ints(char **a, int n, uint64_t *w) {
    for (int i = 0; i < n; ++i) {
        int64_t k;
        if (!rt_parse_i64(a[i], &k) || k != (int32_t)k) return false;
        w[i] = (uint64_t)k;
    }
    return true;
}

/* The same, and copies them to the request of the planner. */
static inline bool rt_cu_verb_req_ints(char **a, int n, int64_t *req, uint64_t *w) {
    for (int i = 0; i < n; ++i) {
        int64_t k;
        if (!rt_parse_i64(a[i], &k) || k != (int32_t)k) return false;
        req[i] = k; w[i] = (uint64_t)k;
    }
    return true;
}

/* Copies n parsed integers, mostly two or three, into a request. volatile keeps the loop from becoming a call or vector code. */
static inline void rt_cu_verb_copy(int64_t *dst, const uint64_t *w, int n) {
    for (int i = 0; i < n; ++i) *(volatile int64_t *)&dst[i] = (int64_t)w[i];
}

/* Turns a parameter word that holds the bits of a double into a float. */
static inline void rt_cu_verb_narrow(uint64_t *w) {
    double d;
    memcpy(&d, w, sizeof(d));
    const float v = (float)d;
    memcpy(w, &v, sizeof(v));
}

/* Error text "<verb><tail>", without run-time formatting in the usual buffer. */
static inline void rt_cu_verb_text(char *errbuf, size_t errsz, const char *verb, const char *tail) {
    const size_t n = strlen(verb), m = strlen(tail) + 1;
    if (errsz < n + m) { snprintf(errbuf, errsz, "%s%s", verb, tail); return; }
    memcpy(errbuf, verb, n);
    memcpy(errbuf + n, tail, m);
}

/* Keeps tensors alive with the CUDA Graph under capture, if any. */
static bool rt_cuda_flash_capture_slots(RtState *st, const uint64_t *handles, int count, char *errcode, char *errbuf, size_t errsz);

/* Submits a queued launch with the parameter words w. The array of pointers to them has room for cap, a multiple of 4. */
static inline __attribute__((always_inline)) CUresult rt_cu_verb_submit(RtState *st, const CUfunction *fns, uint64_t *w, const RtCuStep *q, int cap) {
    void *params[cap];
    const uint8_t *p = q->par + 1;
    int i = 0;
    do { /* Every kernel has parameters. The bytes after the last one are 0. volatile prevents a vector form for long lists. */
        params[i] = &w[p[i]]; params[i + 1] = &w[p[i + 1]]; params[i + 2] = &w[p[i + 2]]; *(void *volatile *)&params[i + 3] = &w[p[i + 3]];
        i += 4;
    } while (i < q->par[0]);
    CUresult r = st->cu.cuLaunchKernel(fns[q->fn], q->gx, q->gy, q->gz, q->bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r == CUDA_SUCCESS) st->cuda_launches++;
    return r;
}

/* The same out of line, with no more stack than the kernel needs. */
static RT_NOINLINE CUresult rt_cu_verb_launch(RtState *st, const CUfunction *fns, uint64_t *w, const RtCuStep *q) {
    return rt_cu_verb_submit(st, fns, w, q, (q->par[0] + 3) & ~3);
}

#define RT_M2_ERR(code, ...) do { \
        if (errcode) snprintf(errcode, 64, "%s", code); \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__); \
    } while (0)

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_m2_verb(const uint8_t *verb, int64_t verb_len);
extern int64_t w4c_m2_run(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len, uint8_t *plan, int64_t plan_len,
                          uint8_t *q, int64_t q_len);

enum { RT_M2_NFN = 13 };

static bool rt_m2_supported(const RtState *st) {
    int arch = 0;
    return st->is_cuda && st->cu.loaded && !st->cu.is_mock &&
           strncmp(st->sm_arch, "sm_", 3) == 0 && rt_parse_int(st->sm_arch + 3, &arch) && arch >= 80;
}

static bool rt_m2_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.m2_mod) return true;
    if (st->cu.is_capturing) { RT_M2_ERR("ERR_CAPTURE", "run M2_PREPARE before CUDA Graph capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_M2_ERR("ERR_NO_CUDA", "Mamba-2 built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_M2_NFN] = {
        "m2_conv1d_silu_prefill_z0", "m2_conv1d_silu_prefill_init", "m2_conv1d_silu_step",
        "m2_ssd_scan_prefill", "m2_group_rmsnorm_gated", "m2_ssd_step_direct", "m2_ssd_step_split",
        "m2_relu2_bf16", "m2_nope_kv_write_bf16", "m2_nope_prefill_qkv_bf16",
        "m2_bhsd_to_bsd_bf16", "m2_step_prep", "m2_bf16_gemv_m1"
    };
    CUmodule mod = NULL;
    const CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_M2_PTX, 0, NULL, NULL);
    if (!rt_cu_module_fns(st, r, &mod, names, RT_M2_NFN, st->cu.m2_fn, "cuModuleLoadDataEx(mamba2) failed: %d",
                          "cuModuleGetFunction(%s) failed", errcode, errbuf, errsz)) return false;
    st->cu.m2_mod = mod;
    return true;
#endif
}

static bool rt_m2_parse_f64(const char *s, double *out) {
    if (!s || !s[0]) return false;
    errno = 0;
    char *end = NULL;
    double v = strtod(s, &end);
    if (errno != 0 || end == s || *end != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

/* Parses the arguments of a verb in their order: tensors, integers, then an epsilon, a u64 count or one more tensor. */
static RT_NOINLINE bool rt_m2_args(RtState *st, int64_t word, char **a, uint64_t *w) {
    const RtCuVerb v = rt_cu_verb(word);
    const int x = v.ns + v.ni;
    double eps;
    if (!rt_cu_verb_slots(st, a, v, RT_CU_ON_DEV | RT_CU_HAS_PTR, w) || !rt_cu_verb_ints(a + v.ns, v.ni, w + v.ns)) return false;
    if (v.kind == 2) return rt_parse_u64(a[x], &w[x]);
    if (v.kind == 3) {
        const RtSlot *s;
        uint64_t h;
        if (!rt_cu_verb_slot(st, a[x], 0u, 0, RT_CU_ON_DEV | RT_CU_HAS_PTR, &s, &h)) return false;
        w[x] = (uint64_t)(uintptr_t)s;
    }
    if (v.kind == 1) {
        if (!rt_m2_parse_f64(a[x], &eps) || !(eps >= 0.0)) return false;
        memcpy(&w[x], &eps, sizeof(eps));
    }
    return true;
}

/* Reports a request with bad arguments, or one that the planner refused. */
static int rt_m2_refuse(int op, bool parsed, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    static const char *const k_args[11] = {
        ": bad handles or integers", ": bad handles or integers", ": bad handles or integers", ": bad args", ": bad args",
        " expects x out numel>=1", ": bad args", ": bad args", ": bad args", ": bad args", ": bad args"
    };
    static const char *const k_plan[11] = {
        ": invalid dims/shape/alignment/aliasing", ": invalid dims/shape/alignment/aliasing", ": invalid dims/shape/alignment/aliasing",
        ": invalid dims/shape/aliasing", ": invalid dims/shape/alignment/aliasing", ": invalid numel/shape/alignment/aliasing",
        ": invalid dims/shape/aliasing", ": invalid dims/shape/aliasing", ": invalid dims or distinct bf16 slots",
        ": invalid dims/i32 slots/aliasing", ": invalid dims/slots/alignment/aliasing"
    };
    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
    if (errbuf && errsz > 0) rt_cu_verb_text(errbuf, errsz, verb, parsed ? k_plan[op] : k_args[op]);
    return -1;
}

/* Plans and submits one kernel verb. */
static RT_NOINLINE int rt_m2_exec(RtState *st, int64_t word, char **toks, char *errcode, char *errbuf, size_t errsz) {
    const RtCuVerb v = rt_cu_verb(word);
    const int ns = v.ns, ni = v.ni, x = ns + ni;
    RtCuStep q;
    uint64_t w[x + 1]; /* w[x]: epsilon, count, extra tensor or the value of w4c_m2_run. */
    int64_t aux;
    if (!rt_m2_args(st, word, toks + 3, w)) return rt_m2_refuse(v.op, false, toks[2], errcode, errbuf, errsz);
    {
        const int n = ns + (v.kind == 3);
        const uint64_t first = w[0];
        struct { W4cReq req; W4cPlan plan; } r[rt_cu_verb_one(v)];
        W4cSlot slots[n];
        /* The planner allows an output to be exactly the first tensor in the verbs that work in place. */
        for (int i = 0; i < ns; ++i) {
            slots[i] = w4c_pack_slot(rt_cu_verb_at(&w[i]), i > 0 && w[i] == first);
            w[i] = slots[i].dev_ptr;
        }
        if (n > ns) {
            slots[ns] = w4c_pack_slot(rt_cu_verb_at(&w[x]), false);
            w[x] = slots[ns].dev_ptr;
        }
        r->req.op = v.op;
        rt_cu_verb_copy(r->req.p, w + ns, ni);
        if (ni == 0) r->req.p[0] = (int64_t)w[x]; /* the u64 count */
        memset(&r->plan, 0, sizeof(r->plan));
        aux = w4c_m2_run((const uint8_t *)&r->req, (int64_t)sizeof(r->req), (const uint8_t *)slots, (int64_t)sizeof(slots),
                         (uint8_t *)&r->plan, (int64_t)sizeof(r->plan), (uint8_t *)&q, (int64_t)sizeof(q));
    }
    if (aux < 0) return rt_m2_refuse(v.op, true, toks[2], errcode, errbuf, errsz);
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;
    if (v.op == 0 && aux && st->cu.cuMemsetD8Async((CUdeviceptr)w[3], 0, (size_t)aux, st->cu.stream) != CUDA_SUCCESS) {
        RT_M2_ERR("ERR_CUDA", "M2_CONV1D_SILU_PREFILL: memset conv_state failed"); return -1;
    }
    if (v.kind == 0) w[x] = (uint64_t)aux;
    if (v.kind == 1) rt_cu_verb_narrow(&w[x]);
    CUresult r = rt_cu_verb_launch(st, st->cu.m2_fn, w, &q);
    if (r != CUDA_SUCCESS) { RT_M2_ERR("ERR_CUDA", "cuLaunchKernel(mamba2 fn %d) failed: %d", (int)q.fn, r); return -1; }
    return 1;
}
#endif /* ALIEN_ML_HAVE_W4C_LEAVES */

static int rt_cuda_mamba2_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "M2_", 3) != 0) return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
    (void)st; (void)toks; (void)ntoks;
    RT_M2_ERR("ERR_NO_CUDA", "mamba2 requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_omni_mamba2_leaves.o");
    return -1;
#else
    const int64_t word = w4c_m2_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    const RtCuVerb v = rt_cu_verb(word);
    if (word < 0) { RT_M2_ERR("ERR_PARSE", "unknown M2 verb"); return -1; }
    if (ntoks != 3 + v.nargs) { RT_M2_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)v.nargs); return -1; }
    if (!rt_m2_supported(st)) { RT_M2_ERR("ERR_UNSUPPORTED", "M2 kernels require a real NVIDIA CUDA device with sm_80 or newer"); return -1; }
    if (v.nargs == 0) return rt_m2_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    return rt_m2_exec(st, word, toks, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_MAMBA2_H */
