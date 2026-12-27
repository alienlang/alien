/* C access to the daemon's statics and private structs for m12_bh6_cuda_flash_xform_driver.aln, which holds
 * every case, input, verdict, nearly every mock callback and the dispatcher tokenization. Including alien_ml_rt.c is the
 * only way to reach those statics, and that is all that keeps this file in C; the one callback left here
 * fills an array of the private RtLtHeuristic. */
#define main bh6_daemon_main
#include "alien_ml_rt.c"
#undef main

_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_I64 == 4 && DT_BF16 == 8 && DT_U8 == 9, "dtype codes");
_Static_assert(RT_FLASH_Q == 0 && RT_FLASH_K == 1 && RT_FLASH_V == 2 && RT_FLASH_O == 3 && RT_FLASH_DO == 4 && RT_FLASH_LSE == 5 &&
               RT_FLASH_DELTA == 6 && RT_FLASH_DQ == 7 && RT_FLASH_DK == 8 && RT_FLASH_DV == 9 && RT_FLASH_NORM == 10 &&
               RT_FLASH_NSLOTS == 11, "flash roles");
_Static_assert(sizeof(CUdeviceptr) == 8 && sizeof(size_t) == 8 && sizeof(float) == 4, "widths");
typedef CUresult (*LaunchFn)(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, CUstream, void **, void **);
typedef int (*PayFn)(RtState *, const char *, char **, int, char *, size_t, char *, char *, size_t);
static char code[64], message[256], pay[128];
static int64_t g[35]; /* 0 launches, 1 fail_on, 2..7 grid min/max, 22 bad block, 23..27 tmap encodes, rest telemetry,
                       * and 32..34 the real launch, the tensor-map table and one tensor map's size */
/* The constants the Alien callbacks pass, and the widths and signs ml_abi_check.aln maps the callback types
 * by when it compares the prototypes below with the driver's export-c signatures. The enums get a width only:
 * their values are small and non-negative, so gcc and clang make them unsigned while the driver takes i32. */
_Static_assert(CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR == 75 && CUBLAS_DEFAULT_MATH == 0 && sizeof(size_t) == 8 &&
                   (size_t)-1 > 0 && (CUdeviceptr)-1 > 0 && sizeof(void *) == 8 && sizeof(CUfunction) == 8 &&
                   sizeof(CUstream) == 8 && sizeof(cublasHandle_t) == 8 && sizeof(RtLtOp) == 8 &&
                   sizeof(CUmodule) == 8 && sizeof(CUresult) == 4 && (CUresult)-1 < 0 &&
                   sizeof(cublasStatus_t) == 4 && (cublasStatus_t)-1 < 0 && sizeof(CUdevice) == 4 &&
                   (CUdevice)-1 < 0 && sizeof(cublasMath_t) == 4 && sizeof(cublasOperation_t) == 4 &&
                   sizeof(RtLtOpAttr) == 4 && sizeof(int) == 4 && sizeof(unsigned) == 4,
               "callback constants, widths and signs");
static RtFlxState fx; static struct RtCublasLt lt, dl; static RtLtEntry ent; static RtFlashFa4State fs;
static RtFlashB128State bs; static RtAnnIndex ix; static RtAnnList lst; static RtFa4TensorMap tm[5];

static float fb(int64_t bits) { uint32_t u = (uint32_t)bits; float f; memcpy(&f, &u, 4); return f; }
void *bh6_words(void) { g[33] = (int64_t)(uintptr_t)tm; g[34] = (int64_t)sizeof(tm[0]); return g; }

/* The Alien callbacks, declared with the runtime's own types so that installing one fails to compile when a
 * function-pointer field changes shape. ml_abi_check.aln reads the marked block and matches every prototype
 * against the driver's export-c signature, which is the other half of that check.
 * alien-callbacks begin */
CUresult bh6a_launch_probe(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, CUstream, void **, void **);
CUresult bh6a_launch_count(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, CUstream, void **, void **);
CUresult bh6a_fail_memset(CUdeviceptr, unsigned, size_t, CUstream);
CUresult bh6a_attr_sm80(int *, int, CUdevice);
cublasStatus_t bh6a_math_fail(cublasHandle_t, cublasMath_t);
cublasStatus_t bh6a_gemm_ok(cublasHandle_t, cublasOperation_t, cublasOperation_t, int, int, int, const float *,
                            const float *, int, const float *, int, const float *, float *, int);
CUresult bh6a_tmap(void *, int, uint32_t, void *, const uint64_t *, const uint64_t *, const uint32_t *,
                   const uint32_t *, int, int, int, int);
CUresult bh6a_launch_ex(const RtFa4Cg2LaunchConfig *, CUfunction, void **, void **);
cublasStatus_t bh6a_op_set(RtLtOp, RtLtOpAttr, const void *, size_t);
CUresult bh6a_unload(CUmodule);
/* alien-callbacks end */

/* The attribute callback's store through the engine's output pointer. It is the one Alien callback write to
 * engine memory, and it stays here because only C carries ASan instrumentation for a too-small slot. */
void bh6_store_i32(int *p, int32_t v) { *p = (int)v; }

/* cuBLASLt's heuristic answer: an array of the private RtLtHeuristic, so this one stays in C. */
static cublasStatus_t heur_stub(RtLtHandle h, RtLtOp op, RtLtLayout a, RtLtLayout b, RtLtLayout c, RtLtLayout d,
                                RtLtPreference pref, int req, RtLtHeuristic *out, int *cnt) {
    (void)h; (void)op; (void)a; (void)b; (void)c; (void)d; bool p16 = pref == (RtLtPreference)(uintptr_t)0x16; g[p16 ? 13 : 14] = req;
    for (int i = 0; i < req; ++i) { memset(&out[i], 0, sizeof(out[i])); out[i].algo.data[0] = (uint64_t)((p16 ? 100 : 200) + i);
        out[i].state = CUBLAS_STATUS_SUCCESS; out[i].workspace_size = i == 0 ? 4096u : 0u; }
    *cnt = g[15] ? req + 100 : req; return CUBLAS_STATUS_SUCCESS;
}
const char *bh6_str(int32_t k) { return k == 0 ? code : k == 1 ? message : pay; }
void bh6_fini(RtState *st) { rt_cuda_shutdown(st); free(st); }
void bh6_arch(RtState *st, const char *s) { snprintf(st->sm_arch, sizeof(st->sm_arch), "%s", s); }
void bh6_free(RtState *st, uint64_t h) { rt_free_slot_idx(st, rt_handle_slot(h)); }
int32_t bh6_sync(RtState *st) { return st->cu.cuStreamSynchronize(st->cu.stream); }
/* Copies n bytes host -> slot h (dir != 0) or back through the loaded driver. */
int32_t bh6_copy(RtState *st, uint64_t h, void *p, int64_t n, int32_t dir) {
    CUdeviceptr d = rt_lookup_handle(st, h)->dev_ptr;
    return dir ? st->cu.cuMemcpyHtoD_v2(d, p, (size_t)n) : st->cu.cuMemcpyDtoH_v2(p, d, (size_t)n);
}
uint64_t bh6_alloc(RtState *st, int32_t dt, int64_t n) { uint64_t h = 0; return rt_alloc_slot(st, (RtDtype)dt, n, &h, message, 256) < 0 ? 0 : h; }
RtState *bh6_init(void) {
    RtState *st = calloc(1, sizeof(*st)); if (!st || !rt_cuda_init(st, true, 0, message, sizeof(message))) { free(st); return NULL; }
    g[32] = (int64_t)(uintptr_t)st->cu.cuLaunchKernel; return st;
}
/* One static dispatcher, given the verb and tokens the Alien side prepared: 0 flash, 1 cuBLASLt FP4, 2 quant,
 * then 3..12 the payload families below. Tokenization and the family chains are in the driver. */
int32_t bh6_disp_one(RtState *st, int32_t which, char *verb, char **t, int32_t n, int64_t psz) {
    static const PayFn P[] = {rt_cuda_xform_try_dispatch, rt_cuda_mxfp4_try_dispatch, rt_cuda_nvfp4_try_dispatch,
                              rt_cuda_8gpu_scale_try_dispatch, rt_cuda_vlm_try_dispatch, rt_cuda_flux_try_dispatch,
                              rt_cuda_sampling_try_dispatch, rt_cuda_paged_attn_try_dispatch, rt_cuda_pretrain_try_dispatch,
                              rt_cuda_optim_try_dispatch};
    if (which == 0) return rt_cuda_flash_try_dispatch(st, verb, t, n, code, message, sizeof(message));
    if (which == 1) return rt_fp4_lt_try_dispatch(st, verb, t, n, code, message, sizeof(message));
    if (which == 2) return rt_cuda_quant_try_dispatch(st, verb, t, n, code, message, sizeof(message));
    if (which < 3 || which > 12) return -2;
    return P[which - 3](st, verb, t, n, psz ? pay : NULL, (size_t)psz, code, message, sizeof(message));
}
/* Installs (m != 0) or restores one mock hook; launch modes 1 probe, 2 count, else real mock. */
void bh6_hook(RtState *st, int32_t w, int32_t m) {
    static CUresult (*attr0)(int *, int, CUdevice), (*mset0)(CUdeviceptr, unsigned, size_t, CUstream), (*unl0)(CUmodule);
    static CublasApi cb0;
    if (w == 0) st->cu.cuLaunchKernel = m == 1 ? bh6a_launch_probe : m == 2 ? bh6a_launch_count : (LaunchFn)(uintptr_t)g[32];
    if (w == 1) { if (m) attr0 = st->cu.cuDeviceGetAttribute; st->cu.cuDeviceGetAttribute = m ? bh6a_attr_sm80 : attr0; }
    if (w == 2) { if (m) mset0 = st->cu.cuMemsetD32Async; st->cu.cuMemsetD32Async = m ? bh6a_fail_memset : mset0; }
    if (w == 3 && m) { cb0 = st->cublas; st->cublas.loaded = true; st->cublas.cublasSetMathMode = bh6a_math_fail; }
    if (w == 3) { if (m) st->cublas.cublasSgemm_v2 = bh6a_gemm_ok; else st->cublas = cb0; }
    if (w == 4) { if (m) unl0 = st->cu.cuModuleUnload; st->cu.cuModuleUnload = m ? bh6a_unload : unl0; }
}
#define P_(x) return (int64_t)(uintptr_t)(x)
int64_t bh6_get(RtState *st, int32_t k) { if (k >= 0 && k < 32) return g[k]; switch (k) {
    case 32: return st->poisoned; case 33: return st->cu.is_mock; case 34: return st->cu.is_capturing;
    case 35: return st->cu.capturing_gid; case 36: return st->cgraphs[1].failed_capture; case 37: return st->deterministic;
    case 38: return st->active_handles; case 39: return st->active_bytes;
    case 40: return st->lt_tune_scratch_allocs; case 41: return st->cgraphs[st->cu.capturing_gid].n_flash_handles;
    case 42: P_(st->cu.xform_mod); case 43: P_(st->cu.xform_det_mod); case 44: P_(st->cu.xform_det_fn);
    case 45: P_(((RtFp4LtState *)st->fp4_lt_state)->fn_res_rmsnorm_quant_nvfp4); case 46: P_(RT_TRAIN_OPT_MODULE);
    case 47: P_(RT_CUDA_OPTIM_PTX); case 48: P_(st->sm_arch); case 49: P_(st->cublaslt); case 50: P_(&lt);
    case 51: return RT_DIST_Q_BF16; case 52: return RT_LT_NONE; case 53: return RT_LT_PLAIN_CANDIDATES;
    case 54: return RT_ANN_HNSW; case 55: return RT_ANN_IVF_FLAT; case 56: return RT_ANN_MAX_NTOTAL;
    case 57: return ent.has_det_algo; case 58: return ent.det_algo.data[0]; case 59: return ent.det_workspace_size;
    case 60: return ix.hnsw.cap; case 61: P_(ix.hnsw.vec); case 62: return lst.cap; case 63: P_(lst.vec);
    case 64: P_(ix.visited[0]); case 65: return ix.visited_cap[0]; case 66: P_(g_kvx.mod);
    case 67: P_(st->cu.vlm_flash_d80_fn); case 68: P_(st->cu.flux);
    case 69: return st->cgraphs[st->cu.capturing_gid].flash_sorted_n;
    default: return INT64_MIN; }
}
void bh6_set(RtState *st, int32_t k, int64_t v) { if (k >= 0 && k < 32) g[k] = v; switch (k) {
    case 32: st->poisoned = v != 0; break; case 33: st->cu.is_mock = v != 0; break; case 34: st->cu.is_capturing = v != 0; break;
    case 35: st->cu.capturing_gid = (int)v; break; case 36: st->cgraphs[1].failed_capture = v != 0; break;
    case 37: st->deterministic = v != 0; break; case 42: st->cu.xform_mod = (CUmodule)(uintptr_t)v; break;
    case 43: st->cu.xform_det_mod = (CUmodule)(uintptr_t)v; break; case 44: st->cu.xform_det_fn = (CUfunction)(uintptr_t)v; break;
    default: break; }
}
#define SF(i, f, T) case i: if (set) s->f = (T)v; return (int64_t)s->f;
/* Reads (set == 0) or writes an RtSlot field; k | 16 uses rt_lookup_handle_peek. */
int64_t bh6_slot(RtState *st, uint64_t h, int32_t k, int32_t set, int64_t v) {
    RtSlot *s = (k & 16) ? rt_lookup_handle_peek(st, h) : rt_lookup_handle(st, h); if (!s) return INT64_MIN;
    switch (k & 15) {
    SF(0, dev_ptr, CUdeviceptr) SF(1, alloc_bytes, size_t) SF(2, numel, int64_t) SF(3, nbytes, size_t)
    SF(4, flash_delta_sq, int) SF(5, flash_delta_ready, uint8_t) SF(6, flash_delta_dtype, RtDtype) SF(7, dtype, RtDtype)
    default: return INT64_MIN; }
}
/* Trampolines into static runtime functions; args are a host int64 array (f32 as IEEE bits). */
int64_t bh6_call(RtState *st, int32_t op, const int64_t *a) {
    size_t M = sizeof(message); switch (op) {
    case 1: return rt_cgraph_begin(st, code, message, M); case 2: return rt_cgraph_end(st, code, message, M);
    case 3: return rt_cgraph_abort_capture(st); case 4: return rt_cgraph_discard(st, rt_cgraph_lookup_slot(st, (int)a[0]));
    case 5: { uint64_t oh = 0, wb = 0; code[0] = message[0] = '\0';
        bool r = rt_dist_all_to_all_v_quant(st, (int)a[0], a[1], (uint64_t)a[2], (int)a[3], a[4], (int)a[5], &a[6], &a[7],
                                            &oh, &wb, code, message, M);
        g[17] = (int64_t)oh; g[18] = (int64_t)wb; return r; }
    case 6: { float r[6]; for (int i = 0; i < 6; ++i) r[i] = fb(a[i]); return rt_l3t_spec_record_ok(r, (int)a[6], (int)a[7], (int)a[8]); }
    case 7: { RtSlot z; memset(&z, 0, sizeof(z)); z.dtype = (RtDtype)a[0]; z.numel = a[1]; z.dev_ptr = (CUdeviceptr)a[2];
        return rt_nvfp4_overlap(&z, &z); }
    case 8: { RtPaBuf pb = {0}; if (rt_pa_gen_decode_mma_ptx(&pb, (int)a[0], a[1] != 0)) P_(pb.p); free(pb.p); return 0; }
    case 9: { RtSlot x = {0}, y = {0}; x.dev_ptr = (CUdeviceptr)a[0]; x.nbytes = (size_t)a[1]; y.dev_ptr = (CUdeviceptr)a[2];
        y.nbytes = (size_t)a[3]; return rt_st_slots_overlap(&x, a[4] ? &x : &y); }
    case 10: { int64_t nw = -1; bool r = rt_fa4_checked_nwork((int)a[0], (int)a[1], (int)a[2], (int)a[3], &nw); g[19] = nw; return r; }
    case 11: return rt_fa4_cg2_encode_half_tmap(bh6a_tmap, a[0] ? tm : NULL, (CUdeviceptr)a[1], (int)a[2], (int)a[3], (int)a[4],
                                                (int)a[5], (uint32_t)a[6], (int)a[7]);
    case 12: memset(&fs, 0, sizeof(fs)); fs.tried = fs.ready = fs.bwd_ready = fs.cg2_ready = true; fs.num_sms = (int)a[0];
        fs.fn_tmap_encode = bh6a_tmap; fs.fn_launch_ex = bh6a_launch_ex; return 0;
    case 13: { uint64_t q = a[2]; int h = a[4], s = a[5];
        W10Fa4TryIn in = {a[0], {q, q, q, q, q, q, q, q, q}, a[3], h, h, s, s, 128, 0, a[6], 0, 0, 0, 0};
        return rt_fa4_encode_tmaps(&fs, &in, a[1], 2u, tm); }
    case 14: { W4dFa4TmapReq r = {2, a[0], a[1], a[2], a[3], a[4], 32, 128, 3, 0}; W4dFa4TmapPlan p;
        return w4d_fa4_plan_tmap((const uint8_t *)&r, sizeof(r), (uint8_t *)&p, sizeof(p)); }
    case 16: return rt_fa4_cg2_enabled((int)a[0], a[1]); case 26: return rt_scale8_ensure_mod(st, code, message, M);
    case 17: { static void *b0; if (!a[0]) { st->flash_b128_state = b0; return 0; }
        memset(&bs, 0, sizeof(bs)); bs.fa4_state = &fs; b0 = st->flash_b128_state; st->flash_b128_state = &bs; return 0; }
    case 18: return rt_fa4_sm100_try_bf16_fwd(st, (CUdeviceptr)a[0], (CUdeviceptr)a[1], (CUdeviceptr)a[2], (CUdeviceptr)a[3],
        (CUdeviceptr)a[4], (CUdeviceptr)a[5], (int)a[6], (int)a[7], (int)a[8], (int)a[9], (int)a[10], (int)a[11], fb(a[12]),
        (int)a[13], (int)a[14], code, message, M);
    case 19: return rt_fa4_sm100_try_fp8_fwd(st, a[0], a[1], a[2], a[3], a[4], (int)a[5], (int)a[6], (int)a[7], (int)a[8],
        (int)a[9], (int)a[10], fb(a[11]), fb(a[12]), (int)a[13], code, message, M);
    case 20: return rt_fa4_sm100_try_bf16_bwd(st, a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], (int)a[9], (int)a[10],
        (int)a[11], (int)a[12], (int)a[13], (int)a[14], fb(a[15]), (int)a[16], (int)a[17], code, message, M);
    case 21: memset(&lt, 0, sizeof(lt)); memset(&ent, 0, sizeof(ent)); lt.handle = (RtLtHandle)(uintptr_t)0x1;
        lt.pref = (RtLtPreference)(uintptr_t)0x32; lt.pref16 = (RtLtPreference)(uintptr_t)0x16; lt.heuristic = heur_stub;
        lt.op_set = bh6a_op_set; ent.key.m = ent.key.n = ent.key.k = (int)a[0]; ent.key.dtype = (RtDtype)a[1];
        ent.key.ep = (int)a[2]; return 0;
    case 22: { static RtLtHeuristic c[RT_LT_PLAIN_CANDIDATES]; int n = 0;
        cublasStatus_t r = rt_lt_heuristics(&lt, &ent, c, (int)a[0], &n); g[20] = n; return r; }
    case 23: { RtLtStreamBufs b; memset(&b, 0, sizeof(b)); ent.op = (RtLtOp)(uintptr_t)0x2; ent.used = 1; lt.clock = 1;
        ent.tune_done = ent.has_det_algo = false;
        return rt_lt_maybe_tune_hot(st, &b, &ent, true, NULL, NULL, NULL, NULL, NULL, code, message, M); }
    case 24: lt.entries[0] = ent; lt.entries[0].key.m = lt.entries[0].key.n = lt.entries[0].key.k = (int)a[0];
        lt.entries[0].key.lda = lt.entries[0].key.ldb = lt.entries[0].key.ldc = (int)a[0]; lt.entries[0].tune_done = false;
        lt.entries[0].det_workspace_size = lt.entries[0].workspace_size = 0; return rt_cublaslt_tune_pending_for_cgraph(st);
    case 25: { RtState *s = calloc(1, sizeof(*s)); if (!s) return -1; s->is_cuda = s->cu.loaded = true; s->cu.is_mock = false;
        code[0] = message[0] = '\0'; bool r = rt_cuda_flash_prepare(s, code, message, M); free(s); return r; }
    case 27: return rt_cuda_flash_capture_slots(st, (const uint64_t *)(uintptr_t)a[0], (int)a[1], code, message, M);
    case 28: memset(&ix, 0, sizeof(ix)); memset(&lst, 0, sizeof(lst)); ix.d = (int)a[0]; ix.type = (int)a[1];
        ix.hnsw.M0 = (int)a[2]; return 0;
    case 29: return rt_ann_hnsw_reserve(&ix, a[0]); case 30: ix.type = (int)a[1]; return rt_ann_list_reserve(&ix, &lst, a[0]);
    case 31: { RtAnnMinQ q; memset(&q, 0, sizeof(q)); q.n = q.cap = a[0]; return rt_ann_minq_push(&q, fb(a[1]), (int32_t)a[2]); }
    case 32: return rt_ann_visited_prepare(&ix, (int)a[0], a[1]); case 33: return (int64_t)rt_jag_align((size_t)a[0]);
    case 34: { RtJagState j; memset(&j, 0, sizeof(j)); CUdeviceptr ws = 0; code[0] = '\0';
        bool r = rt_jag_ws(st, &j, (size_t)a[0], &ws, code, message, M); g[21] = (int64_t)ws; return r; }
    case 35: memset(&g_kvx, 0, sizeof(g_kvx)); g_kvx.mod = (CUmodule)(void *)&g_kvx; rt_kvx_cleanup(st); return 0;
    case 36: { RtStFile sf; memset(&sf, 0, sizeof(sf)); int iw = 0, iz = 0, isc = 0, igi = 0; uint64_t on = 0, ok = 0;
        code[0] = message[0] = '\0';
        return rt_awq_symgptq_lookup(&sf, (const char *)(uintptr_t)a[0], 0, 0, &iw, &iz, &isc, &igi, &on, &ok, code, message, M); }
    case 37: rt_cuda_mxfp4_shutdown(st); return 0; case 38: rt_scale8_shutdown(st); return 0;
    case 39: memset(&fx, 0, sizeof(fx)); memset(&dl, 0, sizeof(dl)); fx.mod = (CUmodule)(uintptr_t)0x1;
        fx.attn_fn_bm128 = (CUfunction)(uintptr_t)0x5678; fx.attn_fn_bm64 = (CUfunction)(uintptr_t)0x5679;
        fx.fn[RT_FLX_SOFTMAX] = (CUfunction)(uintptr_t)0x9abc; a = (const int64_t[3]){a[0], (int64_t)(uintptr_t)&fx, (int64_t)(uintptr_t)&dl};
        /* fall through */
    case 40: st->cu.vlm_flash_d80_fn = (CUfunction)(uintptr_t)a[0]; st->cu.flux = (void *)(uintptr_t)a[1];
        st->cublaslt = (struct RtCublasLt *)(uintptr_t)a[2]; return 0;
    default: return INT64_MIN;
    }
}
