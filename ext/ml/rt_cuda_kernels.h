#ifndef ALIEN_ML_RT_CUDA_KERNELS_H
#define ALIEN_ML_RT_CUDA_KERNELS_H

#ifndef ALIEN_ML_HAVE_W8B_CUDA_CORE_LEAVES
#error "ext/ml/rt_cuda_kernels.h requires Wave 8B freestanding Alien-S leaves (-DALIEN_ML_HAVE_W8B_CUDA_CORE_LEAVES and rt_w8b_cuda_core_leaves_a.o)"
#endif

#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
#include <cpuid.h>
#endif
#if defined(__linux__)
#include <link.h>
#include <sys/auxv.h>
#endif
#if defined(__GLIBC__)
#include <gnu/libc-version.h>
#endif
#if defined(__x86_64__) && defined(__GLIBC__) && (__GLIBC__ > 2 || (__GLIBC__ == 2 && __GLIBC_MINOR__ >= 33))
#define RT_CUDA_HAVE_GLIBC_X86_PLATFORM 1
#include <sys/platform/x86.h>
#else
#define RT_CUDA_HAVE_GLIBC_X86_PLATFORM 0
#endif
#include <stddef.h>

/* Fixed objects cross the freestanding ABI as byte slices. Only mirror fields C accesses;
 * the hash lookup key and parser scratch are private to the leaves. */
#define CK_RO(x) (W8bR)&(x), (W8bI)sizeof(x)
#define CK_RW(x) (W8bW)&(x), (W8bI)sizeof(x)
#define CK_SLOT(p) (W8bR)(p), ((p) ? (W8bI)sizeof(*(p)) : 0)
#define CK_ADDR(p) ((int64_t)(uintptr_t)(p))
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "CUDA launch descriptors require little-endian scalar storage"
#endif

typedef struct {
    int64_t mode, scratch[5], inhibit_cache, has_mask, mask_bits, prepend_len, prepend_overflow;
    uint8_t tokens[80];
} CkCmdlineSt;
typedef struct { int64_t input[17], out_count, out_bump, out_free_top; } CkHtDesc;
typedef uint64_t CkHtLookup[84];
typedef struct { int64_t input[7], pa, scratch[7], out_n; } CkVecOpPlan;
_Static_assert(sizeof(CkVecOpPlan) == 128 && offsetof(CkVecOpPlan, pa) == 56 &&
               offsetof(CkVecOpPlan, out_n) == 120, "vector plan ABI");
typedef struct {
    int64_t input[22], err_code, err_i, err_j, supplied, gxy, total, work, use_pool, max_t;
} CkLaunchPlan;
typedef struct { int64_t kind, flags, slot_nbytes, slot_addr, slot_id_ptr; } CkLaunchArg;
typedef struct {
    int64_t fn, gx, gy, bx, by;
    void *params[12];
} CkDispatch;
typedef struct {
    int64_t mode, rank, in_off, out_off, src_numel, out_numel, in_ptr, out_ptr;
    int64_t iter_n, dense_cover, fast_path, gx, out_rank, inner, outer_rows;
    int64_t eff_in_off, eff_out_off, eff_n, err_code;
    int64_t dims[8], ist[8], ost[8];
    uint32_t d32[8], mult32[8], sh2_32[8];
} CkStridedPlan;

#define CK_O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(CkCmdlineSt) == 168 && CK_O(CkCmdlineSt, mode, 0) && CK_O(CkCmdlineSt, inhibit_cache, 48) &&
               CK_O(CkCmdlineSt, has_mask, 56) && CK_O(CkCmdlineSt, mask_bits, 64) &&
               CK_O(CkCmdlineSt, prepend_len, 72) && CK_O(CkCmdlineSt, prepend_overflow, 80), "command line ABI");
_Static_assert(sizeof(CkHtDesc) == 160 && CK_O(CkHtDesc, out_count, 136) && CK_O(CkHtDesc, out_bump, 144) &&
               CK_O(CkHtDesc, out_free_top, 152) && sizeof(CkHtLookup) == 672 && sizeof(RtAlias) == 8 &&
               RT_MAX_ALIASES == 32 && RT_POOL_MAX_THREADS == 16, "kernel index ABI");
_Static_assert(sizeof(CkDispatch) == 136 && CK_O(CkDispatch, fn, 0) && CK_O(CkDispatch, gx, 8) &&
               CK_O(CkDispatch, gy, 16) && CK_O(CkDispatch, bx, 24) && CK_O(CkDispatch, by, 32) &&
               CK_O(CkDispatch, params, 40), "builtin launch ABI");
_Static_assert(sizeof(CkLaunchPlan) == 248 &&
               CK_O(CkLaunchPlan, err_code, 176) && CK_O(CkLaunchPlan, err_i, 184) &&
               CK_O(CkLaunchPlan, err_j, 192) && CK_O(CkLaunchPlan, supplied, 200) && CK_O(CkLaunchPlan, gxy, 208) &&
               CK_O(CkLaunchPlan, total, 216) && CK_O(CkLaunchPlan, work, 224) && CK_O(CkLaunchPlan, use_pool, 232) &&
               CK_O(CkLaunchPlan, max_t, 240) && sizeof(CkLaunchArg) == 40 && CK_O(CkLaunchArg, kind, 0) &&
               CK_O(CkLaunchArg, flags, 8) && CK_O(CkLaunchArg, slot_nbytes, 16) &&
               CK_O(CkLaunchArg, slot_addr, 24) && CK_O(CkLaunchArg, slot_id_ptr, 32),
               "CkLaunchPlan/CkLaunchArg layout mismatch");
_Static_assert(sizeof(CkStridedPlan) == 440 && CK_O(CkStridedPlan, mode, 0) && CK_O(CkStridedPlan, rank, 8) &&
               CK_O(CkStridedPlan, in_off, 16) && CK_O(CkStridedPlan, out_off, 24) &&
               CK_O(CkStridedPlan, src_numel, 32) && CK_O(CkStridedPlan, out_numel, 40) &&
               CK_O(CkStridedPlan, in_ptr, 48) && CK_O(CkStridedPlan, out_ptr, 56) &&
               CK_O(CkStridedPlan, iter_n, 64) && CK_O(CkStridedPlan, dense_cover, 72) &&
               CK_O(CkStridedPlan, fast_path, 80) && CK_O(CkStridedPlan, gx, 88) &&
               CK_O(CkStridedPlan, out_rank, 96) && CK_O(CkStridedPlan, inner, 104) &&
               CK_O(CkStridedPlan, outer_rows, 112) && CK_O(CkStridedPlan, eff_in_off, 120) &&
               CK_O(CkStridedPlan, eff_out_off, 128) && CK_O(CkStridedPlan, eff_n, 136) &&
               CK_O(CkStridedPlan, err_code, 144) && CK_O(CkStridedPlan, dims, 152) &&
               CK_O(CkStridedPlan, ist, 216) && CK_O(CkStridedPlan, ost, 280) && CK_O(CkStridedPlan, d32, 344) &&
               CK_O(CkStridedPlan, mult32, 376) && CK_O(CkStridedPlan, sh2_32, 408),
               "CkStridedPlan layout mismatch");
_Static_assert(sizeof(CudaPoolEntry) == 24 &&
               CK_O(CudaPoolEntry, alloc_bytes, 0) && CK_O(CudaPoolEntry, dev_ptr, 8) &&
               CK_O(CudaPoolEntry, free_epoch, 16),
               "CudaPoolEntry layout mismatch");
#undef CK_O

typedef struct {
    int64_t flags, nbytes, addr, slot_ptr;
} W8bLaunchSlotSnap;

typedef enum {
    RT_CUDA_INIT_OK = 0,
    RT_CUDA_INIT_FAIL = -1,
    RT_CUDA_INIT_UNAVAILABLE = -2,
} RtCudaInitStatus;

#define RT_CU_POOL_MAX_MB (UINT64_C(1) << 24)
#define RT_CU_CARVEOUT_MIN_SMEM_BYTES 48640u
typedef struct {
    uint64_t pool_bytes, cap_bytes, entries, trims, trimmed_bytes, evictions, oom_flushes;
} RtCtxPoolStats;

/* ABI layout pins matching Wave 8B leaves in rt_w8b_cuda_core_leaves_a.aln. */
typedef const uint8_t *W8bR;
typedef uint8_t *W8bW;
typedef int64_t W8bI;
#define W8_O(T, f, o) (offsetof(T, f) == (o))
#define W8_K(f, o) (offsetof(RtKernel, f) == (o))
#define W8_C(f, o) (offsetof(CudaApi, f) == (o))
#define W8_CS(f, s) (sizeof(((CudaApi *)0)->f) == (s))
#define W8_PM(f, o) ((offsetof(RtState, f) - offsetof(RtState, cu_pool_len)) == (o))
#define W8_KM(f, o) ((offsetof(RtState, f) - offsetof(RtState, kernel_free_top)) == (o))
_Static_assert(RT_CU_CARVEOUT_MIN_SMEM_BYTES == 48640u, "RT_CU_CARVEOUT_MIN_SMEM_BYTES mismatch");
_Static_assert(RT_MAX_KERNELS == 4096 && RT_KERNEL_HASH_SIZE == 8192 && RT_KERNEL_HASH_MASK == 8191 &&
               RT_MAX_POOL == 20480 && RT_MAX_KERNEL_ARGS == 64 && RT_CU_POOL_MAX_MB == 16777216ULL && DT_F32 == 0 &&
               DT_F16 == 7 && DT_BF16 == 8 && RT_CUDA_INIT_OK == 0 && RT_CUDA_INIT_FAIL == -1 &&
               RT_CUDA_INIT_UNAVAILABLE == -2 && S_IFMT == 61440 && S_IFDIR == 16384 &&
               sizeof(CUmodule) == 8 && sizeof(CUevent) == 8 && sizeof(CUdeviceptr) == 8 && sizeof(CUstream) == 8 &&
               sizeof(((RtState *)0)->kernels) == 2260992 && sizeof(((RtState *)0)->kernel_free_stack) == 8192 &&
               sizeof(((RtState *)0)->kernel_ht) == 16384 && sizeof(((RtState *)0)->cu_pool) == 491520 &&
               W8_KM(kernel_free_top, 0) && W8_KM(kernel_bump, 4) && W8_KM(kernel_count, 8),
               "W8B kernels constants/kmeta mismatch");
#if defined(__linux__)
_Static_assert(sizeof(ElfW(Phdr)) == 56 && W8_O(ElfW(Phdr), p_type, 0) && W8_O(ElfW(Phdr), p_vaddr, 16) &&
               W8_O(ElfW(Phdr), p_memsz, 40) && sizeof(ElfW(Dyn)) == 16 && W8_O(ElfW(Dyn), d_tag, 0) &&
               W8_O(ElfW(Dyn), d_un.d_val, 8) && PT_LOAD == 1 && PT_DYNAMIC == 2 && DT_NULL == 0 &&
               DT_STRTAB == 5 && DT_STRSZ == 10 && DT_RPATH == 15 && DT_RUNPATH == 29,
               "W8B Elf64_Phdr/Elf64_Dyn layout mismatch");
#endif
_Static_assert(sizeof(RtCgAllocLog) == 32 && W8_O(RtCgAllocLog, ptrs, 0) && W8_O(RtCgAllocLog, bytes, 8) &&
               W8_O(RtCgAllocLog, n, 16) && W8_O(RtCgAllocLog, cap, 20) &&
               W8_O(RtCgAllocLog, active, 24) && W8_O(RtCgAllocLog, overflow, 25) && sizeof(AlienArg) == 32 &&
               W8_O(AlienArg, kind, 0) && W8_O(AlienArg, ptr, 8) && W8_O(AlienArg, len, 16) &&
               W8_O(AlienArg, val, 24) && sizeof(W8bLaunchSlotSnap) == 32 &&
               W8_O(W8bLaunchSlotSnap, flags, 0) && W8_O(W8bLaunchSlotSnap, nbytes, 8) &&
               W8_O(W8bLaunchSlotSnap, addr, 16) && W8_O(W8bLaunchSlotSnap, slot_ptr, 24) &&
               sizeof(RtCtxPoolStats) == 56 && W8_O(RtCtxPoolStats, pool_bytes, 0) &&
               W8_O(RtCtxPoolStats, cap_bytes, 8) && W8_O(RtCtxPoolStats, entries, 16) &&
               W8_O(RtCtxPoolStats, trims, 24) && W8_O(RtCtxPoolStats, trimmed_bytes, 32) &&
               W8_O(RtCtxPoolStats, evictions, 40) && W8_O(RtCtxPoolStats, oom_flushes, 48) &&
               W8_PM(cu_pool_len, 0) && W8_PM(cu_pool_bytes, 8) &&
               W8_PM(cu_pool_cap_bytes, 16) && W8_PM(cu_pool_trims, 24) && W8_PM(cu_pool_trimmed_bytes, 32) &&
               W8_PM(cu_pool_evictions, 40) && W8_PM(cu_pool_oom_flushes, 48) && W8_PM(cu_pool_cap_backoff, 56),
               "W8B kernels descriptor/pool-meta layout mismatch");
_Static_assert(sizeof(RtSlot) == 224 && W8_O(RtSlot, dtype, 20) && W8_O(RtSlot, numel, 24) &&
               W8_O(RtSlot, is_cuda, 48) && W8_O(RtSlot, is_mmap, 52) && W8_O(RtSlot, mmap_writable, 53) &&
               W8_O(RtSlot, is_readonly, 54) && W8_O(RtSlot, is_optim_state, 56) && W8_O(RtSlot, dev_ptr, 104),
               "W8B kernels RtSlot layout mismatch");
_Static_assert(sizeof(RtKernel) == 552 && W8_K(in_use, 0) && W8_K(id, 4) && W8_K(is_ptx, 8) && W8_K(name, 9) &&
               W8_K(code_sha, 137) && W8_K(bx, 204) && W8_K(by, 208) && W8_K(bz, 212) && W8_K(smem_bytes, 216) &&
               W8_K(naliases, 220) && W8_K(aliases, 224) && W8_K(dl_handle, 480) && W8_K(cpu_fn, 488) &&
               W8_K(cpu_grid_fn, 496) && W8_K(cu_mod, 504) && W8_K(cu_fn, 512) && W8_K(static_smem_bytes, 520) &&
               W8_K(static_smem_known, 524) && W8_K(configured_max_dyn_smem, 528) && W8_K(cpu_nargs, 536) &&
               W8_K(ptx_nparams, 540) && W8_K(ht_pos_plus1, 544),
               "W8B kernels RtKernel layout mismatch");
_Static_assert(sizeof(CudaApi) == 6344 && W8_C(ev_start, 424) && W8_C(ev_stop, 432) && W8_C(has_batch_events, 440) &&
               W8_C(aux_stream, 448) && W8_C(aux_ev_fork, 456) && W8_C(aux_ev_join, 464) && W8_C(aux_saved_stream, 472) &&
               W8_C(aux_forked, 480) && W8_C(cap_rejoin_ev, 520) && W8_C(half_mod, 568) && W8_C(vec_mod, 696) &&
               W8_C(recsys_mod, 816) && W8_C(plan_ops_mod, 1024) && W8_C(plan_recsys_mod, 1136) && W8_C(fp8_mod, 1144) &&
               W8_C(fn_fp8_qgemm, 1152) && W8_C(fn_fp8_lt_pack, 1160) && W8_CS(fn_fp8_lt_pack, 8) &&
               W8_C(fn_pr_topk, 1288) && W8_C(fn_pr_bcopy, 1296) && W8_C(bcopy_probe_state, 1304) &&
               W8_CS(bcopy_probe_state, 1) && W8_C(xform_mod, 1312) && W8_C(xform_hot_fn, 1520) &&
               W8_CS(xform_hot_fn, 72) && W8_C(hsoc_rms_mod, 1600) && W8_C(hsoc_rms_d8192, 1608) &&
               W8_C(hsoc_rms_gen, 1616) && W8_C(hsoc_rms_state, 1624) && W8_CS(hsoc_rms_state, 1) &&
               W8_C(xform_det_mod, 1696) && W8_C(xform_det_fn, 1704) && W8_CS(xform_det_fn, 8) &&
               W8_C(flash.mod, 1720) && W8_C(flash.bwd_v2_mod, 1728) &&
               W8_C(flash.bwd_v2_fn, 1944) && W8_CS(flash.bwd_v2_fn, 16) && W8_C(flash.det_mod, 1968) &&
               W8_C(flash.det_fn, 1976) && W8_CS(flash.det_fn, 72) && W8_C(splitk, 2056) && W8_CS(splitk, 200) &&
               W8_C(splitk.mod, 2056) && W8_C(splitk.gqa8_mod, 2064) && W8_C(splitk.scratch_O, 2208) &&
               W8_C(splitk.scratch_M, 2216) && W8_C(splitk.scratch_S, 2224) && W8_C(recsys_v2_mod, 2256) &&
               W8_C(optim_mod, 2472) && W8_C(quant_mod, 2520) && W8_C(w4t_mod, 2752) && W8_C(w4t_v2_mod, 2792) &&
               W8_C(dma_rmsnorm_mod, 2832) && W8_C(dma_rmsnorm_fn, 2840) && W8_C(dma_rmsnorm_failed, 2848) &&
               W8_CS(dma_rmsnorm_failed, 1) && W8_C(dist_bf16_cast_mod, 2856) && W8_C(dist_fn_f32_to_bf16, 2864) &&
               W8_C(dist_fn_bf16_to_f32, 2872) && W8_CS(dist_fn_bf16_to_f32, 8) && W8_C(q3_mod, 2984) &&
               W8_C(l3am_mod, 3136) && W8_C(l3am_tried, 3160) && W8_C(q3_wide_ok, 3161) && W8_CS(q3_wide_ok, 1) &&
               W8_C(q3_bf16_mod, 3168) && W8_C(awq_mod, 3208) && W8_C(awq_qw_buf, 3344) && W8_C(awq_qz_buf, 3352) &&
               W8_C(awq_sc_buf, 3360) && W8_C(awq_xperm_buf, 3368) && W8_C(awq_qw_alloc, 3376) &&
               W8_C(awq_qz_alloc, 3384) && W8_C(awq_sc_alloc, 3392) && W8_C(awq_xperm_alloc, 3400) &&
               W8_C(awq_pbuf, 3408) && W8_CS(awq_pbuf, 4) && W8_C(nvfp4_mod, 3416) && W8_C(nvfp4_aux_stream, 3936) &&
               W8_C(nvfp4_deq_done, 3944) && W8_CS(nvfp4_deq_done, 16) && W8_C(nvfp4_gemm_done, 3960) &&
               W8_CS(nvfp4_gemm_done, 16) && W8_C(nvfp4_main_ready, 3976) && W8_CS(nvfp4_main_ready, 16) &&
               W8_C(nvfp4_deq_rec, 3992) && W8_CS(nvfp4_deq_rec, 2) && W8_C(nvfp4_gemm_rec, 3994) &&
               W8_CS(nvfp4_gemm_rec, 2) && W8_C(grammar_mod, 4000) &&
               W8_C(ann_mod, 4040) && W8_C(vitf_mod, 4208) && W8_C(hstup_mod, 4472) && W8_C(dn_mod, 4736) &&
               W8_C(m2_mod, 5000) && W8_C(vlm_mod, 5136) && W8_C(vlm_flash_d80_mod, 5272) &&
               W8_C(vlm_flash_d80_fn, 5280) && W8_C(vlm_flash_d80_bm128_fn, 5288) &&
               W8_CS(vlm_flash_d80_bm128_fn, 8) && W8_C(c1d_mod, 5336),
               "W8B CudaApi layout mismatch");
#undef W8_O
#undef W8_K
#undef W8_C
#undef W8_CS
#undef W8_PM
#undef W8_KM

extern W8bI w8b_ck_cache_dir_plan(W8bR, W8bI, W8bW, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_hwcaps_bits(W8bR, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_path_ops(W8bI, W8bR, W8bI, W8bR, W8bI, W8bR, W8bI, W8bR, W8bI, W8bW, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_hwcaps_dir_step(W8bR, W8bI, W8bR, W8bI, W8bW, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_init_classify(W8bW, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_shutdown_extract(W8bW, W8bI, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_shutdown_kernels(W8bW, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_alloc_log_step(W8bW, W8bI, W8bW, W8bI, W8bW, W8bI, W8bI, W8bI);
extern W8bI w8b_ck_pool_take_hit(W8bW, W8bI, W8bW, W8bI, W8bI, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_pool_drain_commit(W8bW, W8bI, W8bW, W8bI, W8bW, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_pool_free_ctrl(W8bI, W8bW, W8bI, W8bW, W8bI, W8bI, W8bI, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_c11_key_hdr(W8bR, W8bI, W8bI, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_kcache_paths(W8bR, W8bI, W8bR, W8bI, W8bW, W8bI, W8bR, W8bI);
extern W8bI w8b_ck_ht_pack(W8bI, W8bW, W8bI, W8bR, W8bI, W8bR, W8bI, W8bR, W8bI, W8bR, W8bI);
extern W8bI w8b_ck_kload_validate_pick(W8bI, W8bR, W8bI, W8bR, W8bI, W8bR, W8bI, W8bR, W8bI);
extern W8bI w8b_ck_kslot_commit(W8bW, W8bI, W8bW, W8bI, W8bR, W8bI, W8bR, W8bI, W8bR, W8bI, W8bR, W8bI);
extern W8bI w8b_ck_kslot_free_cleanup(W8bW, W8bI, W8bW, W8bI, W8bW, W8bI, W8bW, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_launch_prep(W8bR, W8bI, W8bR, W8bI, W8bW, W8bI, W8bW, W8bI, W8bW, W8bI, W8bR, W8bI);
extern W8bI w8b_ck_grid3d_decode(W8bI, W8bI, W8bI, W8bW, W8bI);
extern W8bI w8b_ck_strided_vec_prep(W8bI, W8bR, W8bI, W8bR, W8bI, W8bR, W8bI, W8bW, W8bI, W8bR, W8bI);

static bool rt_setup_cache_dir(RtState *st, char *errbuf, size_t errsz) {
    char path[PATH_MAX];
    const char *xdg = getenv("XDG_CACHE_HOME");
    int64_t io[4] = {(int64_t)(uint64_t)getuid(), 0, 0, 0};
    int64_t kind = w8b_ck_cache_dir_plan((W8bR)(xdg ? xdg : ""), xdg ? (W8bI)strlen(xdg) : 0, CK_RW(path), CK_RW(io));
    if (kind == 1 && mkdir(xdg, 0700) != 0 && errno != EEXIST)
        return rt_op_errf(NULL, errbuf, errsz, NULL, "mkdir(%s) failed: %s", xdg, strerror(errno));
    if (kind <= 0) return rt_op_errf(NULL, errbuf, errsz, NULL, "cache dir path too long");
    if (mkdir(path, 0700) != 0 && errno != EEXIST)
        return rt_op_errf(NULL, errbuf, errsz, NULL, "mkdir(%.128s) failed: %.64s", path, strerror(errno));
    struct stat sb;
    if (lstat(path, &sb) != 0)
        return rt_op_errf(NULL, errbuf, errsz, NULL, "lstat(%.128s) failed: %.64s", path, strerror(errno));
    io[1] = (int64_t)((uint64_t)(uint32_t)sb.st_mode | ((uint64_t)(uint32_t)sb.st_uid << 32));
    io[2] = 1;
    if (w8b_ck_cache_dir_plan(NULL, 0, NULL, 0, CK_RW(io)) == 0)
        return rt_op_errf(NULL, errbuf, errsz, NULL, "unsafe cache dir %.128s (mode=%o uid=%lu)",
                          path, (unsigned)(sb.st_mode & 0777), (unsigned long)sb.st_uid);
    memcpy(st->cache_dir, path, (size_t)io[3] + 1);
    return true;
}

#if (defined(ALIEN_ML_HAVE_GENERATED_PTX) || defined(ALIEN_ML_RT_FFI_SELFTEST)) && !defined(ALIEN_ML_HAVE_W2D_LEAVES)
#error "rt_cuda_kernels.h requires -DALIEN_ML_HAVE_W2D_LEAVES and rt_cuda_kernels_leaves.o when built with generated PTX or FFI selftest"
#endif

#ifdef ALIEN_ML_HAVE_W2D_LEAVES
#ifndef ALIEN_ML_HAVE_C9E_LEAVES
#error "rt_cuda_kernels.h requires ALIEN_ML_HAVE_C9E_LEAVES"
#endif
extern W8bI c9e_reclaim(W8bI, W8bI, W8bI, W8bI, W8bI, W8bI);
extern W8bI c9e_stride_route(W8bI, W8bI, W8bI);
extern int64_t ck_as_align_alloc(int64_t nbytes);
extern W8bI ck_as_cc(W8bI, W8bI, W8bI);
extern W8bI ck_as_x86_key(W8bR, W8bI, W8bW, W8bI);
extern W8bI ck_as_cast_action(W8bI, W8bI);
extern W8bI ck_as_half_launch(W8bW, W8bI, W8bI, W8bW, W8bI);
extern W8bI ck_as_stride_launch(W8bW, W8bI, W8bI, W8bI, W8bI, W8bI, W8bW, W8bI);
extern W8bI ck_as_plan_vec_op(W8bW, W8bI, W8bR, W8bI);
extern W8bI ck_as_vec_launch(W8bW, W8bI, W8bI, W8bI, W8bW, W8bI);
extern W8bI ck_as_grid_1d(W8bI, W8bI, W8bI);
extern W8bI ck_as_dl_ref_step(W8bW, W8bI, W8bI, W8bI);
extern W8bI ck_as_parse_pool_mb(W8bR, W8bI, W8bW, W8bI);
extern W8bI ck_as_parse_smem_opt(W8bR, W8bI, W8bW, W8bI);
extern W8bI ck_as_c11_forbidden(W8bR, W8bI);
extern W8bI ck_as_sanitize_name(W8bR, W8bI, W8bW, W8bI);
extern W8bI ck_as_dlopen_is_absent(W8bR, W8bI);
extern W8bI ck_as_join_path(W8bR, W8bI, W8bR, W8bI, W8bW, W8bI);
extern W8bI ck_as_parse_glibc_legacy(W8bR, W8bI);
extern W8bI ck_as_hwcaps_cmdline_step(W8bR, W8bI, W8bW, W8bI, W8bW, W8bI);
extern W8bI ck_as_hwcaps_cmdline_finish(W8bW, W8bI, W8bW, W8bI);
extern W8bI ck_as_ld_cache_next(W8bR, W8bI, W8bI, W8bW, W8bI);
extern W8bI ck_as_dirname_copy(W8bR, W8bI, W8bW, W8bI);
extern W8bI ck_as_legacy_platform_x86(W8bI);
extern W8bI ck_as_ptx_entry_param_count(W8bR, W8bI, W8bR, W8bI);
extern W8bI ck_as_fnv1a_bytes(W8bI, W8bR, W8bI);
extern W8bI ck_as_kernel_id_hash(W8bR, W8bI);
extern W8bI ck_as_kernel_ht_find(W8bR, W8bI, W8bR, W8bI, W8bR, W8bI);
extern W8bI ck_as_kernel_ht_rehash(W8bW, W8bI, W8bW, W8bI, W8bR, W8bI);
extern W8bI ck_as_kernel_ht_insert(W8bW, W8bI, W8bW, W8bI, W8bR, W8bI);
extern W8bI ck_as_kernel_ht_remove(W8bW, W8bI, W8bW, W8bI, W8bR, W8bI);
extern W8bI ck_as_kernel_free_rebuild(W8bR, W8bI, W8bW, W8bI, W8bW, W8bI);
extern W8bI ck_as_validate_smem(W8bR, W8bI);
extern W8bI ck_as_launch_validate(W8bW, W8bI, W8bR, W8bI, W8bR, W8bI);
extern W8bI ck_as_cpu_pool_range(W8bI, W8bI, W8bI, W8bW, W8bI);
extern W8bI ck_as_plan_half_cast(W8bW, W8bI);
extern W8bI ck_as_plan_strided_copy(W8bW, W8bI);
extern W8bI ck_as_strided_dense_cover(W8bR, W8bI);
extern W8bI ck_as_pool_find_match(W8bR, W8bI, W8bI, W8bI);
extern W8bI ck_as_pool_prepare_trim(W8bW, W8bI, W8bI, W8bI, W8bI);

static uint64_t g_cu_dl_refs[64][2];

static void rt_cu_dl_ref_inc(void *h) {
    (void)ck_as_dl_ref_step(CK_RW(g_cu_dl_refs), (int64_t)(uintptr_t)h, 1);
}

static int rt_cu_dl_ref_dec(void *h) {
    return (int)ck_as_dl_ref_step(CK_RW(g_cu_dl_refs), (int64_t)(uintptr_t)h, 0);
}

static inline size_t rt_cuda_align_alloc(size_t nbytes) {
    return (size_t)ck_as_align_alloc((int64_t)nbytes);
}

static bool rt_cuda_load_sym(void *h, const char *name, void *dst,
                             char *errbuf, size_t errsz) {
    void *sym = dlsym(h, name);
    if (!sym) {
        if (errbuf && errsz > 0) {
            const char *detail = dlerror();
            snprintf(errbuf, errsz, "dlsym(%s) failed: %s", name, detail ? detail : "unknown");
        }
        return false;
    }
    memcpy(dst, &sym, sizeof(sym));
    return true;
}

static void rt_cuda_load_opt_sym(void *h, const char *name, void *dst) {
    void *sym = dlsym(h, name);
    if (sym) {
        memcpy(dst, &sym, sizeof(sym));
    }
}

static void rt_cuda_sanitize_name(char *dst, size_t dst_sz, const char *src) {
    if (!dst || dst_sz == 0) return;
    (void)ck_as_sanitize_name((const uint8_t *)(src ? src : ""), src ? (int64_t)strlen(src) : 0,
                              (uint8_t *)dst, (int64_t)dst_sz);
}

static bool rt_cuda_cast_ensure(RtState *st); /* rt_cuda_cast.h (CR9-W1) */

static void rt_cu_pool_cap_from_env(RtState *st); /* CR11-W5 */
static bool rt_cu_pool_join_hook(void *st); /* CR11-W5 */

/* True only when dlerror() matches an exact full-string absence diagnostic for libcuda.so.1 itself
 * (never malformed ELF, unresolved symbol, missing transitive DT_NEEDED such as libaudit_libcuda.so.1,
 * or permission error). */
static bool rt_cuda_dlopen_is_absent(const char *derr) {
    return derr && ck_as_dlopen_is_absent((const uint8_t *)derr, (int64_t)strlen(derr)) != 0;
}

/* Record loader evidence, including inaccessible paths and failed probes. */
static bool rt_ck_found(char *out, size_t cap, const char *path) {
    if (out && cap) snprintf(out, cap, "%s", path);
    return true;
}

static bool rt_cuda_probe_path(const char *path, char *found_path, size_t found_cap) {
    struct stat sb;
    return (lstat(path, &sb) == 0 || (errno != ENOENT && errno != ENOTDIR)) && rt_ck_found(found_path, found_cap, path);
}

static bool rt_cuda_join_path(char *out, size_t out_cap, const char *dir, size_t dir_len,
                              const char *rel) {
    return ck_as_join_path((const uint8_t *)(dir ? dir : ""), (int64_t)dir_len,
                           (const uint8_t *)rel, (int64_t)strlen(rel),
                           (uint8_t *)out, (int64_t)out_cap) > 0;
}

typedef struct {
    unsigned hw_mask;
    bool legacy_hwcaps;
    bool legacy_avx512_1;
    bool legacy_hwcap_x86_64;
    bool inhibit_cache;
    bool has_mask;
    unsigned mask_bits;
    const char *at_platform;
    char prepend_list[4096];
    size_t prepend_len;
    bool prepend_overflow;
} RtCudaHwcapsCtx;

_Static_assert(sizeof(RtCudaHwcapsCtx) == 4136 && offsetof(RtCudaHwcapsCtx, hw_mask) == 0 &&
               offsetof(RtCudaHwcapsCtx, legacy_hwcaps) == 4 && offsetof(RtCudaHwcapsCtx, legacy_avx512_1) == 5 &&
               offsetof(RtCudaHwcapsCtx, legacy_hwcap_x86_64) == 6 && offsetof(RtCudaHwcapsCtx, has_mask) == 8 &&
               offsetof(RtCudaHwcapsCtx, mask_bits) == 12 && offsetof(RtCudaHwcapsCtx, prepend_list) == 24 &&
               offsetof(RtCudaHwcapsCtx, prepend_len) == 4120,
               "W8B RtCudaHwcapsCtx layout mismatch");


static ssize_t rt_ck_read_eintr(int fd, void *buf, size_t cap) {
    ssize_t r;
    do r = read(fd, buf, cap); while (r < 0 && errno == EINTR);
    return r;
}

#if defined(__linux__)
static bool rt_cuda_parse_cmdline_hwcaps(RtCudaHwcapsCtx *ctx, char *err_path, size_t err_cap) {
    const char *path = "/proc/self/cmdline";
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    CkCmdlineSt pst = {.mode = 1}; /* skip argv[0] */
    uint8_t buf[4096];
    ssize_t r = -1;
    if (fd >= 0) {
        while ((r = rt_ck_read_eintr(fd, buf, sizeof(buf))) > 0)
            if (ck_as_hwcaps_cmdline_step(buf, r, CK_RW(pst), CK_RW(ctx->prepend_list))) break;
        close(fd);
    }
    if (r < 0) return !rt_ck_found(err_path, err_cap, path);
    if (!ck_as_hwcaps_cmdline_finish(CK_RW(pst), CK_RW(ctx->prepend_list)))
        return !rt_ck_found(err_path, err_cap, "<hwcaps-prepend-too-long>");
    ctx->inhibit_cache = pst.inhibit_cache != 0;
    ctx->has_mask = pst.has_mask != 0;
    ctx->mask_bits = (unsigned)pst.mask_bits;
    ctx->prepend_len = (size_t)pst.prepend_len;
    ctx->prepend_overflow = pst.prepend_overflow != 0;
    return true;
}
#endif

/* Computes active glibc-hwcaps bitmask, legacy subdirs, and ld.so cmdline options once per scan.
 * On glibc >= 2.33 x86-64, reads glibc's own post-tunables active CPU feature bitmap directly via
 * <sys/platform/x86.h> CPU_FEATURE_ACTIVE(...) so GLIBC_TUNABLES overrides (including duplicate
 * execve entries and post-startup setenv/unsetenv) match the dynamic loader identically. */
static bool rt_cuda_init_hwcaps_ctx(RtCudaHwcapsCtx *ctx, char *err_path, size_t err_cap) {
    memset(ctx, 0, sizeof(*ctx));
#if defined(__linux__)
    ctx->at_platform = (const char *)getauxval(AT_PLATFORM);
    /* AT_BASE is 0 iff the process was invoked explicitly through ld.so (not direct exec). */
    if (getauxval(AT_BASE) == 0 && !rt_cuda_parse_cmdline_hwcaps(ctx, err_path, err_cap)) return false;
#else
    (void)err_path;
    (void)err_cap;
#endif
#if defined(__GLIBC__)
    const char *ver = gnu_get_libc_version();
    ctx->legacy_hwcaps = !ver || ck_as_parse_glibc_legacy((W8bR)ver, (int64_t)strlen(ver));
#else
    ctx->legacy_hwcaps = true;
#endif
#if defined(__x86_64__)
    uint64_t hw_in[12] = {2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0};
#if defined(__GNUC__) || defined(__clang__)
    unsigned a0 = 0, b0 = 0, c0 = 0, d0 = 0;
    __get_cpuid(0, &a0, &b0, &c0, &d0);
    hw_in[1] = b0; hw_in[2] = d0; hw_in[3] = c0;
#endif
#if RT_CUDA_HAVE_GLIBC_X86_PLATFORM
    hw_in[0] = 0;
    uint64_t gb = 0;
    if (CPU_FEATURE_ACTIVE(CMOV) && CPU_FEATURE_ACTIVE(CX8) && CPU_FEATURE_ACTIVE(SSE2) &&
        CPU_FEATURE_ACTIVE(SSE3) && CPU_FEATURE_ACTIVE(SSSE3) && CPU_FEATURE_ACTIVE(SSE4_1) &&
        CPU_FEATURE_ACTIVE(SSE4_2) && CPU_FEATURE_ACTIVE(POPCNT) && CPU_FEATURE_ACTIVE(CMPXCHG16B) &&
        CPU_FEATURE_ACTIVE(LAHF64_SAHF64)) gb |= 1u;
    if (CPU_FEATURE_ACTIVE(AVX) && CPU_FEATURE_ACTIVE(AVX2) && CPU_FEATURE_ACTIVE(BMI1) &&
        CPU_FEATURE_ACTIVE(BMI2) && CPU_FEATURE_ACTIVE(F16C) && CPU_FEATURE_ACTIVE(FMA) &&
        CPU_FEATURE_ACTIVE(LZCNT) && CPU_FEATURE_ACTIVE(MOVBE) && CPU_FEATURE_ACTIVE(OSXSAVE)) gb |= 2u;
    if (CPU_FEATURE_ACTIVE(AVX512F) && CPU_FEATURE_ACTIVE(AVX512BW) && CPU_FEATURE_ACTIVE(AVX512CD) &&
        CPU_FEATURE_ACTIVE(AVX512DQ) && CPU_FEATURE_ACTIVE(AVX512VL)) gb |= 4u;
    /* CPU_FEATURE_ACTIVE(AVX512CD/ER/PF) already requires ZMM usability */
    if (CPU_FEATURE_ACTIVE(AVX512CD) && CPU_FEATURE_ACTIVE(AVX512ER) && CPU_FEATURE_ACTIVE(AVX512PF)) gb |= 8u;
    if (CPU_FEATURE_ACTIVE(AVX2) && CPU_FEATURE_ACTIVE(FMA) && CPU_FEATURE_ACTIVE(BMI1) &&
        CPU_FEATURE_ACTIVE(BMI2) && CPU_FEATURE_ACTIVE(LZCNT) && CPU_FEATURE_ACTIVE(MOVBE) &&
        CPU_FEATURE_ACTIVE(POPCNT)) gb |= 16u;
    if (CPU_FEATURE_ACTIVE(OSXSAVE)) gb |= 32u;
    hw_in[11] = gb;
#elif defined(__GNUC__) || defined(__clang__)
    hw_in[0] = 1;
    unsigned max_leaf = __get_cpuid_max(0, NULL), max_ext = __get_cpuid_max(0x80000000u, NULL);
    unsigned a1 = 0, b1 = 0, c1 = 0, d1 = 0, a7 = 0, b7 = 0, c7 = 0, d7 = 0, ax = 0, bx = 0, cx = 0, dx = 0;
    if (max_leaf >= 1) __get_cpuid(1, &a1, &b1, &c1, &d1);
    if (max_leaf >= 7) __get_cpuid_count(7, 0, &a7, &b7, &c7, &d7);
    if (max_ext >= 0x80000001u) __get_cpuid(0x80000001u, &ax, &bx, &cx, &dx);
    unsigned xlo = 0, xhi = 0;
    if ((c1 & (1u << 27)) != 0) {
        __asm__ volatile("xgetbv" : "=a"(xlo), "=d"(xhi) : "c"(0));
        (void)xhi;
    }
    hw_in[4] = c1; hw_in[5] = d1; hw_in[6] = b7; hw_in[7] = cx; hw_in[8] = xlo;
#endif
#if defined(__linux__)
    /* Use unmasked getauxval(AT_HWCAP) directly as a strictly fail-closed superset:
     * narrowing via getenv("LD_HWCAP_MASK") would fail open when GLIBC_TUNABLES=
     * glibc.cpu.hwcap_mask=... overrides LD_HWCAP_MASK at startup or after post-startup
     * setenv("LD_HWCAP_MASK", ...), whereas unmasked AT_HWCAP has zero false failures
     * on clean CPU-only hosts and never misses a loader-reachable legacy libcuda.so.1. */
    hw_in[9] = (uint64_t)getauxval(AT_HWCAP);
    hw_in[10] = 1;
#endif
    int64_t platform = ck_as_legacy_platform_x86(w8b_ck_hwcaps_bits(CK_RO(hw_in), CK_RW(*ctx)));
    if (platform == 1) ctx->at_platform = "xeon_phi";
    if (platform == 2) ctx->at_platform = "haswell";
#endif
    return true;
}

/* Probe intermediate directories only; dangling symlinks at the final component still count. */
static int rt_cuda_probe_dir_exists(const char *sub, char *found_path, size_t found_cap) {
    struct stat sb;
    if (!lstat(sub, &sb)) {
        if (!S_ISLNK(sb.st_mode)) return S_ISDIR(sb.st_mode) ? 1 : 0;
        if (!stat(sub, &sb)) return S_ISDIR(sb.st_mode) ? 1 : 0;
    }
    if (errno == ENOENT || errno == ENOTDIR) return 0;
    rt_ck_found(found_path, found_cap, sub);
    return -1;
}

/* The leaf walks base, prepend, glibc-hwcaps and the legacy subset tree. Report truncation
 * of explicit prepend entries as a loader fault, not a missing driver. */
static bool rt_cuda_check_dir_for_libcuda(const RtCudaHwcapsCtx *ctx,
                                          const char *dir, size_t dir_len,
                                          char *found_path, size_t found_cap) {
    const char *ap = ctx->at_platform ? ctx->at_platform : "";
    int64_t ap_len = (int64_t)strlen(ap);
    int64_t d_st[8] = {0, 0, 0, 0, 0,
#if defined(__x86_64__)
                       0,
#elif defined(__aarch64__)
                       1,
#else
                       2,
#endif
                       1, 0};
    char rel[4096], cand[4096];
    for (;;) {
        int64_t act = w8b_ck_hwcaps_dir_step(CK_RO(*ctx), (W8bR)ap, ap_len, CK_RW(d_st), CK_RW(rel));
        if (act == -2) return rt_ck_found(found_path, found_cap, "<hwcaps-prepend-too-long>");
        if (act <= 0) return false;
        bool joined = rt_cuda_join_path(cand, sizeof(cand), dir, dir_len, rel);
        if (act == 2) {
            d_st[6] = joined ? rt_cuda_probe_dir_exists(cand, found_path, found_cap) : 0;
            if (d_st[6] < 0) return true;
        } else if (act == 3 && !joined) return rt_ck_found(found_path, found_cap, "<hwcaps-prepend-path-too-long>");
        else if (joined && rt_cuda_probe_path(cand, found_path, found_cap)) return true;
    }
}

static bool rt_cuda_check_ld_so_cache(char *found_path, size_t found_cap) {
    const char *path = "/etc/ld.so.cache";
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return errno != ENOENT && errno != ENOTDIR && rt_ck_found(found_path, found_cap, path);
    struct stat sb;
    if (fstat(fd, &sb)) { close(fd); return rt_ck_found(found_path, found_cap, path); }
    if (!S_ISREG(sb.st_mode) || sb.st_size <= 0) { close(fd); return false; }
    size_t cap = (size_t)sb.st_size, used = 0;
    if (cap > (8u << 20)) cap = 8u << 20;
    char *buf = malloc(cap + 1);
    if (!buf) { close(fd); return rt_ck_found(found_path, found_cap, "<ld-so-cache-oom>"); }
    ssize_t r = 0;
    while (used < cap && (r = rt_ck_read_eintr(fd, buf + used, cap - used)) > 0) used += (size_t)r;
    close(fd);
    buf[used] = 0;
    bool hit = r < 0 && rt_ck_found(found_path, found_cap, "<ld-so-cache-read-error>");
    int64_t span[2] = {0};
    while (!hit && ck_as_ld_cache_next((W8bR)buf, (int64_t)used, span[1], CK_RW(span)))
        hit = rt_cuda_probe_path(buf + span[0], found_path, found_cap);
    free(buf);
    return hit;
}

static bool rt_cuda_nvidia_driver_present(char *out, size_t cap) {
    return rt_cuda_probe_path("/proc/driver/nvidia/version", out, cap) || rt_cuda_probe_path("/dev/nvidiactl", out, cap);
}

#if defined(__linux__) && defined(__GLIBC__) && (__GLIBC__ > 2 || (__GLIBC__ == 2 && __GLIBC_MINOR__ >= 4))
/* Ask only our own link map for glibc's startup search path. Avoid foreign DSO lifetimes
 * and destructor re-entry; a loader query failure must never be reported as absence. */
static bool rt_cuda_libcuda_exists_on_search_path(char *out, size_t cap) {
    Dl_info dli;
    void *map = NULL;
    if (!dladdr1((const void *)&rt_cuda_libcuda_exists_on_search_path, &dli, &map, RTLD_DL_LINKMAP) || !map)
        return rt_ck_found(out, cap, "<loader-linkmap-unavailable>");
    Dl_serinfo sz = {0};
    if (dlinfo(map, RTLD_DI_SERINFOSIZE, &sz) || sz.dls_size < sizeof(sz))
        return rt_ck_found(out, cap, "<loader-serinfosize-failed>");
    Dl_serinfo *si = calloc(1, sz.dls_size);
    if (!si) return rt_ck_found(out, cap, "<loader-serinfo-oom>");
    si->dls_size = sz.dls_size;
    si->dls_cnt = sz.dls_cnt;
    RtCudaHwcapsCtx ctx;
    bool hit = dlinfo(map, RTLD_DI_SERINFO, si) ? rt_ck_found(out, cap, "<loader-serinfo-failed>")
                                                : !rt_cuda_init_hwcaps_ctx(&ctx, out, cap);
    for (unsigned j = 0; !hit && j < si->dls_cnt; ++j) {
        const char *d = si->dls_serpath[j].dls_name;
        if (!d || !*d) continue;
        int64_t n = w8b_ck_path_ops(0, (W8bR)d, (int64_t)strlen(d), NULL, 0, NULL, 0, NULL, 0, NULL, 0, NULL, 0);
        hit = rt_cuda_check_dir_for_libcuda(&ctx, d, (size_t)n, out, cap);
    }
    free(si);
    return hit || (!ctx.inhibit_cache && rt_cuda_check_ld_so_cache(out, cap));
}
#else
static void rt_cuda_get_origin_dir(char *out, size_t out_cap) {
#if defined(__linux__)
    ssize_t n = readlink("/proc/self/exe", out, out_cap - 1);
    if (n > 0 && (size_t)n < out_cap) {
        out[n] = '\0';
        (void)ck_as_dirname_copy((const uint8_t *)out, (int64_t)n, (uint8_t *)out, (int64_t)out_cap);
        return;
    }
#endif
    snprintf(out, out_cap, ".");
}

static bool rt_cuda_check_ld_entry(const RtCudaHwcapsCtx *hwctx,
                                   const char *entry, size_t entry_len, const char *origin,
                                   char *found_path, size_t found_cap) {
    if (!memchr(entry, '$', entry_len))
        return rt_cuda_check_dir_for_libcuda(hwctx, entry, entry_len, found_path, found_cap);
#if defined(__aarch64__)
    static const char *const k_plat_vals[] = {"aarch64"};
#else
    static const char *const k_plat_vals[] = {"x86_64", "haswell"};
#endif
    static const char *const k_lib_vals[] = {"lib64", "lib", "lib/x86_64-linux-gnu", "lib/aarch64-linux-gnu"};
    char expanded[4096];
    for (size_t pi = 0; pi < sizeof(k_plat_vals) / sizeof(k_plat_vals[0]); ++pi) {
        for (size_t i = 0; i < sizeof(k_lib_vals) / sizeof(k_lib_vals[0]); ++i) {
            int64_t elen = w8b_ck_path_ops(1, (const uint8_t *)entry, (int64_t)entry_len,
                                           (const uint8_t *)origin, (int64_t)strlen(origin),
                                           (const uint8_t *)k_lib_vals[i], (int64_t)strlen(k_lib_vals[i]),
                                           (const uint8_t *)k_plat_vals[pi], (int64_t)strlen(k_plat_vals[pi]), CK_RW(expanded), NULL, 0);
            if (elen >= 0 && rt_cuda_check_dir_for_libcuda(hwctx, expanded, (size_t)elen, found_path, found_cap))
                return true;
        }
    }
    return false;
}

static bool rt_cuda_check_path_list(const RtCudaHwcapsCtx *hwctx,
                                    const char *plist, const char *origin,
                                    bool split_semicolon,
                                    char *found_path, size_t found_cap) {
    if (!plist || plist[0] == '\0') return false;
    int64_t plen = (int64_t)strlen(plist);
    int64_t pio[4] = {0, split_semicolon ? 1 : 0, 0, 0};
    while (w8b_ck_path_ops(3, (const uint8_t *)plist, plen, NULL, 0, NULL, 0, NULL, 0, NULL, 0, CK_RW(pio)) != 0)
        if (rt_cuda_check_ld_entry(hwctx, plist + pio[2], (size_t)pio[3], origin, found_path, found_cap)) return true;
    return false;
}

#if defined(__linux__)
typedef struct {
    bool is_main;
    char *name;
    char *rpath;
    char *runpath;
    uintptr_t load_addr;
} RtCudaPhdrEntry;

typedef struct {
    RtCudaPhdrEntry inline_entries[64];
    RtCudaPhdrEntry *entries;
    size_t count;
    size_t cap;
    bool oom;
} RtCudaPhdrCtx;

static void rt_cuda_dirname_copy(const char *path, char *out, size_t out_cap) {
    (void)ck_as_dirname_copy((const uint8_t *)(path ? path : ""), path ? (int64_t)strlen(path) : 0,
                             (uint8_t *)out, (int64_t)out_cap);
}

static bool rt_cuda_origin_from_proc_maps(uintptr_t addr, char *out, size_t out_cap) {
    FILE *fp = fopen("/proc/self/maps", "r");
    if (!fp) return false;
    char line[4608], path[4096];
    bool ok = false;
    int64_t mio[1] = {(int64_t)(uint64_t)addr};
    while (fgets(line, sizeof(line), fp) != NULL) {
        if (w8b_ck_path_ops(2, (const uint8_t *)line, (int64_t)strlen(line), NULL, 0, NULL, 0, NULL, 0, CK_RW(path), CK_RW(mio)) > 0) {
            rt_cuda_dirname_copy(path, out, out_cap);
            ok = true;
            break;
        }
    }
    fclose(fp);
    return ok;
}

static int rt_cuda_phdr_cb(struct dl_phdr_info *info, size_t size, void *data) {
    (void)size;
    RtCudaPhdrCtx *ctx = (RtCudaPhdrCtx *)data;
    if (!info || !ctx) return 1;
    if (!info->dlpi_phdr || info->dlpi_phnum == 0) return 0;
    bool is_main = (!info->dlpi_name || info->dlpi_name[0] == '\0');
    int64_t pio[4] = {(int64_t)(uint64_t)info->dlpi_addr, 0, 0, 0};
    /* Skip vDSO/gate pseudo-objects only when basename-only (no '/'). */
    if (!w8b_ck_path_ops(4, (W8bR)info->dlpi_phdr, (W8bI)((size_t)info->dlpi_phnum * sizeof(ElfW(Phdr))),
                         (W8bR)(is_main ? "" : info->dlpi_name), is_main ? 0 : (W8bI)strlen(info->dlpi_name),
                         NULL, 0, NULL, 0, NULL, 0, CK_RW(pio)))
        return 0;
    const ElfW(Dyn) *dyn = (const ElfW(Dyn) *)(uintptr_t)pio[1];
    uintptr_t load_addr = (uintptr_t)pio[2];
    bool has_load = pio[3] != 0;
    size_t ndyn = 0;
    while (ndyn < 4096u && dyn[ndyn].d_tag != DT_NULL) ++ndyn;
    size_t dyn_cnt = (ndyn < 4096u) ? (ndyn + 1u) : 4096u;
    int64_t dio[5] = {(int64_t)(uint64_t)info->dlpi_addr, 0, 0, 0, 0};
    if (!w8b_ck_path_ops(5, (W8bR)dyn, (W8bI)(dyn_cnt * sizeof(ElfW(Dyn))), NULL, 0, NULL, 0, NULL, 0,
                         NULL, 0, CK_RW(dio)))
        return 0;
    const char *strtab = (const char *)(uintptr_t)dio[1];
    const char *rpath = (dio[4] & 1) ? (strtab + (size_t)dio[2]) : NULL;
    const char *runpath = (dio[4] & 2) ? (strtab + (size_t)dio[3]) : NULL;

    if (ctx->count == ctx->cap) {
        if (ctx->cap >= (1u << 20)) { ctx->oom = true; return 1; }
        size_t bytes = ctx->cap * sizeof(RtCudaPhdrEntry);
        bool first = ctx->entries == ctx->inline_entries;
        RtCudaPhdrEntry *grown = realloc(first ? NULL : ctx->entries, bytes * 2);
        if (!grown) { ctx->oom = true; return 1; }
        if (first) memcpy(grown, ctx->inline_entries, bytes);
        ctx->entries = grown;
        ctx->cap *= 2;
    }
    /* Retain strings only, never live ELF pointers beyond dl_iterate_phdr. */
    RtCudaPhdrEntry *e = &ctx->entries[ctx->count++];
    *e = (RtCudaPhdrEntry){is_main, strdup(is_main ? "" : info->dlpi_name), rpath ? strdup(rpath) : NULL,
                          runpath ? strdup(runpath) : NULL, has_load ? load_addr : 0};
    ctx->oom = !e->name || (rpath && !e->rpath) || (runpath && !e->runpath);
    return ctx->oom;
}

static bool rt_cuda_check_elf_rpath_runpath(const RtCudaHwcapsCtx *hwctx,
                                            const char *exe_origin,
                                            char *found_path, size_t found_cap) {
    RtCudaPhdrCtx ctx = {.entries = ctx.inline_entries, .cap = 64};
    dl_iterate_phdr(rt_cuda_phdr_cb, &ctx);
    bool hit = ctx.oom && rt_ck_found(found_path, found_cap, "<loader-phdr-oom>");
    for (size_t i = 0; i < ctx.count; ++i) {
        RtCudaPhdrEntry *e = &ctx.entries[i];
        if (!hit) {
            char dir[4096];
            const char *origin = exe_origin;
            if (!e->is_main) {
                origin = dir;
                if (!e->load_addr || !rt_cuda_origin_from_proc_maps(e->load_addr, dir, sizeof(dir))) {
                    if (strchr(e->name, '/')) rt_cuda_dirname_copy(e->name, dir, sizeof(dir));
                    else origin = ".";
                }
            }
            hit = rt_cuda_check_path_list(hwctx, e->rpath, origin, false, found_path, found_cap) ||
                  rt_cuda_check_path_list(hwctx, e->runpath, origin, false, found_path, found_cap);
        }
        free(e->name); free(e->rpath); free(e->runpath);
    }
    if (ctx.entries != ctx.inline_entries) free(ctx.entries);
    return hit;
}
#endif

static bool rt_cuda_libcuda_exists_on_search_path(char *found_path, size_t found_cap) {
    RtCudaHwcapsCtx hwctx;
    if (!rt_cuda_init_hwcaps_ctx(&hwctx, found_path, found_cap)) return true;
    char origin[4096];
    rt_cuda_get_origin_dir(origin, sizeof(origin));
#if defined(__linux__)
    if (rt_cuda_check_elf_rpath_runpath(&hwctx, origin, found_path, found_cap)) return true;
#endif
    const char *ldp = getenv("LD_LIBRARY_PATH");
    if (rt_cuda_check_path_list(&hwctx, ldp, origin, true, found_path, found_cap)) return true;
    static const char *const k_sys_dirs[] = {
        "/lib64", "/usr/lib64", "/lib/x86_64-linux-gnu", "/usr/lib/x86_64-linux-gnu", "/lib", "/usr/lib",
        "/usr/local/cuda/lib64", "/usr/local/cuda/targets/x86_64-linux/lib", "/usr/local/nvidia/lib64",
    };
    for (size_t i = 0; i < sizeof(k_sys_dirs) / sizeof(k_sys_dirs[0]); ++i) {
        if (rt_cuda_check_dir_for_libcuda(&hwctx, k_sys_dirs[i], strlen(k_sys_dirs[i]), found_path, found_cap))
            return true;
    }
    return rt_cuda_check_ld_so_cache(found_path, found_cap);
}
#endif

static RtCudaInitStatus rt_cuda_init_abort(RtState *st, void *h, bool req, char *eb, size_t es, const char *fmt, int a) {
    if (h) dlclose(h);
    st->is_cuda = false;
    if (eb && es > 0 && fmt) snprintf(eb, es, fmt, a);
    return req ? RT_CUDA_INIT_FAIL : RT_CUDA_INIT_OK;
}

/* Required lookups stop on the first fault. PrimaryCtxRelease alone has a versioned fallback. */
static bool rt_ck_load_driver(void *h, CudaApi *cu, char *eb, size_t es) {
    typedef struct { const char *name; size_t offset; } Symbol;
#define CK_SYM(f) {#f, offsetof(CudaApi, f)}
    static const Symbol required[] = {
        CK_SYM(cuInit), CK_SYM(cuDeviceGet), CK_SYM(cuDevicePrimaryCtxRetain), CK_SYM(cuCtxSetCurrent),
        CK_SYM(cuMemAlloc_v2), CK_SYM(cuMemFree_v2), CK_SYM(cuMemcpyHtoD_v2), CK_SYM(cuMemcpyDtoH_v2),
        CK_SYM(cuMemsetD8Async), CK_SYM(cuMemsetD32Async), CK_SYM(cuModuleLoadDataEx),
        CK_SYM(cuModuleGetFunction), CK_SYM(cuModuleUnload), CK_SYM(cuLaunchKernel),
        CK_SYM(cuStreamCreate), CK_SYM(cuStreamSynchronize), CK_SYM(cuStreamDestroy_v2),
        CK_SYM(cuEventCreate), CK_SYM(cuEventRecord), CK_SYM(cuEventSynchronize),
        CK_SYM(cuEventDestroy_v2),
    }, optional[] = {
        CK_SYM(cuDeviceGetCount), CK_SYM(cuDeviceGetName), CK_SYM(cuDeviceGetAttribute),
        CK_SYM(cuFuncGetAttribute), CK_SYM(cuFuncSetAttribute), CK_SYM(cuEventElapsedTime),
        CK_SYM(cuMemsetD16Async), CK_SYM(cuMemsetD16_v2), CK_SYM(cuMemcpyDtoD_v2),
        CK_SYM(cuMemcpyHtoDAsync_v2), CK_SYM(cuMemcpyDtoHAsync_v2), CK_SYM(cuMemcpyDtoDAsync_v2),
        CK_SYM(cuStreamBeginCapture_v2), CK_SYM(cuStreamEndCapture), CK_SYM(cuStreamIsCapturing),
        CK_SYM(cuStreamGetCaptureInfo_v2), CK_SYM(cuGraphInstantiateWithFlags), CK_SYM(cuGraphLaunch),
        CK_SYM(cuGraphExecDestroy), CK_SYM(cuGraphDestroy), CK_SYM(cuThreadExchangeStreamCaptureMode),
        CK_SYM(cuMemGetInfo_v2), CK_SYM(cuStreamWaitEvent), CK_SYM(cuCtxGetCurrent),
    };
#undef CK_SYM
    for (size_t i = 0; i < sizeof(required) / sizeof(Symbol); ++i)
        if (!rt_cuda_load_sym(h, required[i].name, (uint8_t *)cu + required[i].offset, eb, es)) return false;
    rt_cuda_load_opt_sym(h, "cuDevicePrimaryCtxRelease_v2", &cu->cuDevicePrimaryCtxRelease);
    if (!cu->cuDevicePrimaryCtxRelease && !rt_cuda_load_sym(h, "cuDevicePrimaryCtxRelease", &cu->cuDevicePrimaryCtxRelease, eb, es))
        return false;
    for (size_t i = 0; i < sizeof(optional) / sizeof(Symbol); ++i)
        rt_cuda_load_opt_sym(h, optional[i].name, (uint8_t *)cu + optional[i].offset);
    return true;
}

/* Only confirmed absence or no devices is UNAVAILABLE. Loader, ordinal and driver faults fail closed. */
static RtCudaInitStatus rt_cuda_init_ex(RtState *st, bool require_cuda, int device_id,
                                        char *errbuf, size_t errsz) {
    rt_cu_pool_cap_from_env(st); /* CR11-W5 */
    st->cu_pool_join_fn = rt_cu_pool_join_hook;
    const char *allow_mock = getenv("ALIEN_ML_ALLOW_MOCK"), *mock_lib = getenv("ALIEN_ML_CUDA_LIB");
    int64_t iio[8] = {0, require_cuda ? 1 : 0, device_id,
                      (allow_mock && strcmp(allow_mock, "1") == 0) ? 1 : 0,
                      (mock_lib && mock_lib[0] != '\0') ? 1 : 0, 0, 0, 0};
    int64_t irc = w8b_ck_init_classify(CK_RW(iio), NULL, 0);
    if (irc <= 0) return rt_cuda_init_abort(st, NULL, require_cuda, errbuf, errsz, "invalid CUDA device_id: %d", device_id);
    bool is_mock = iio[7] != 0;
    const char *lib_path = is_mock ? mock_lib : "libcuda.so.1";
    if (is_mock) fprintf(stderr, "[alien-ml-rt] WARNING: loading test mock CUDA lib: %s\n", mock_lib);

    void *h = dlopen(lib_path, RTLD_NOW);
    if (!h) {
        /* Copy dlerror() immediately: subsequent dlopen(RTLD_NOLOAD)/dlinfo calls overwrite TLS dlerror(). */
        const char *raw_detail = dlerror();
        char detail[512], found[4096];
        snprintf(detail, sizeof(detail), "%s", raw_detail ? raw_detail : "unknown");
        st->is_cuda = false;
        bool abs_err = !is_mock && require_cuda && rt_cuda_dlopen_is_absent(detail);
        bool on_path = abs_err && rt_cuda_libcuda_exists_on_search_path(found, sizeof(found));
        bool drv_ok = abs_err && !on_path && rt_cuda_nvidia_driver_present(found, sizeof(found));
        iio[0] = 1;
        iio[3] = is_mock ? 1 : 0;
        iio[4] = abs_err ? 1 : 0;
        iio[5] = on_path ? 1 : 0;
        iio[6] = drv_ok ? 1 : 0;
        RtCudaInitStatus rc = (RtCudaInitStatus)w8b_ck_init_classify(CK_RW(iio), NULL, 0);
        if (require_cuda && errbuf && errsz > 0) {
            if (iio[7] == 1) snprintf(errbuf, errsz, "libcuda.so.1 exists or is unreadable at %.120s (%.80s)", found, detail);
            else if (iio[7] == 2) snprintf(errbuf, errsz, "NVIDIA driver present (%.100s) but libcuda.so.1 failed to load (%.80s)", found, detail);
            else snprintf(errbuf, errsz, "dlopen(%.64s) failed: %.160s", lib_path, detail);
        }
        return rc;
    }

    CudaApi cu = {.dl_handle = h, .is_mock = is_mock};
    if (!rt_ck_load_driver(h, &cu, errbuf, errsz)) return rt_cuda_init_abort(st, h, require_cuda, NULL, 0, NULL, 0);
    CUresult r = cu.cuInit(0);
    if (r != CUDA_SUCCESS) {
        /* Only CUDA_ERROR_NO_DEVICE (100) indicates host CUDA absence; stub (34) and
         * insufficient-driver (35) are driver installation faults and fail closed. */
        (void)rt_cuda_init_abort(st, h, require_cuda, errbuf, errsz, "cuInit failed: %d", (int)r);
        iio[0] = 2;
        iio[3] = (int64_t)r;
        return (RtCudaInitStatus)w8b_ck_init_classify(CK_RW(iio), NULL, 0);
    }

    int dev_count = 1;
    if (cu.cuDeviceGetCount) {
        r = cu.cuDeviceGetCount(&dev_count);
        iio[0] = 3;
        iio[3] = (int64_t)r;
        iio[4] = dev_count;
        int64_t drc = w8b_ck_init_classify(CK_RW(iio), NULL, 0);
        if (drc <= 0) {
            dlclose(h);
            st->is_cuda = false;
            if (errbuf && errsz > 0) {
                if (iio[7] == 1) snprintf(errbuf, errsz, "CUDA device_id %d out of range (device_count=%d)", device_id, dev_count);
                else snprintf(errbuf, errsz, "cuDeviceGetCount failed: r=%d count=%d", r, dev_count);
            }
            return (RtCudaInitStatus)drc;
        }
    }
    if ((r = cu.cuDeviceGet(&cu.dev, device_id)) != CUDA_SUCCESS) {
        dlclose(h);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuDeviceGet(%d) failed: %d", device_id, r);
        st->is_cuda = false;
        return require_cuda ? RT_CUDA_INIT_FAIL : RT_CUDA_INIT_OK;
    }

    char raw_name[128], sm_arch[16], queried[128] = {0};
    snprintf(raw_name, sizeof(raw_name), "cuda_device_%d", device_id);
    if (cu.cuDeviceGetName && cu.cuDeviceGetName(queried, (int)sizeof(queried) - 1, cu.dev) == CUDA_SUCCESS && queried[0])
        snprintf(raw_name, sizeof(raw_name), "%s", queried);

    int major = 0, minor = 0, sm_std = 0, sm_opt = 0;
#define CK_ATTR(v, a) (cu.cuDeviceGetAttribute && cu.cuDeviceGetAttribute(&(v), CU_DEVICE_ATTRIBUTE_##a, cu.dev) == CUDA_SUCCESS)
    bool cc_ok = CK_ATTR(major, COMPUTE_CAPABILITY_MAJOR) && CK_ATTR(minor, COMPUTE_CAPABILITY_MINOR);
    bool std_ok = CK_ATTR(sm_std, MAX_SHARED_MEMORY_PER_BLOCK);
    bool opt_ok = CK_ATTR(sm_opt, MAX_SHARED_MEMORY_PER_BLOCK_OPTIN);
#undef CK_ATTR
    int64_t caps[] = {4, require_cuda, device_id, ck_as_cc(cc_ok, major, minor), std_ok, sm_std, opt_ok, sm_opt};
    (void)w8b_ck_init_classify(CK_RW(caps), CK_RW(sm_arch));
    cu.max_smem_per_block = (int)caps[6];
    cu.max_smem_per_block_optin = (int)caps[7];

    if ((r = cu.cuDevicePrimaryCtxRetain(&cu.ctx, cu.dev)) != CUDA_SUCCESS)
        return rt_cuda_init_abort(st, h, require_cuda, errbuf, errsz, "cuDevicePrimaryCtxRetain failed: %d", (int)r);
    cu.caller_ctx_known = cu.cuCtxGetCurrent && cu.cuCtxGetCurrent(&cu.caller_ctx) == CUDA_SUCCESS;
    if (!cu.caller_ctx_known) cu.caller_ctx = NULL;
    if ((r = cu.cuCtxSetCurrent(cu.ctx)) != CUDA_SUCCESS) {
        cu.cuDevicePrimaryCtxRelease(cu.dev);
        return rt_cuda_init_abort(st, h, require_cuda, errbuf, errsz, "cuCtxSetCurrent failed: %d", (int)r);
    }
    /* Keep this a blocking stream: pageable HtoD uploads/fallback fills use
     * the legacy default stream, which orders with this stream in both directions. */
    if ((r = cu.cuStreamCreate(&cu.stream, 0)) != CUDA_SUCCESS) {
        (void)cu.cuCtxSetCurrent(cu.caller_ctx); /* this thread's own binding (NULL when unknown) */
        cu.cuDevicePrimaryCtxRelease(cu.dev);
        return rt_cuda_init_abort(st, h, require_cuda, errbuf, errsz, "cuStreamCreate failed: %d", (int)r);
    }
    /* Events are required symbols, but a timing pair is optional. */
    cu.has_batch_events = cu.cuEventCreate(&cu.ev_start, 0) == CUDA_SUCCESS && cu.cuEventCreate(&cu.ev_stop, 0) == CUDA_SUCCESS;
    if (!cu.has_batch_events) {
        if (cu.ev_start) cu.cuEventDestroy_v2(cu.ev_start);
        if (cu.ev_stop) cu.cuEventDestroy_v2(cu.ev_stop);
        cu.ev_start = cu.ev_stop = NULL;
    }
    cu.loaded = true;
    st->cu = cu;
    st->is_cuda = true;
    rt_cu_dl_ref_inc(st->cu.dl_handle);
    st->device_id = device_id;
    st->device_count = dev_count;
    rt_cuda_sanitize_name(st->device_name, sizeof(st->device_name), raw_name);
    snprintf(st->sm_arch, sizeof(st->sm_arch), "%s", sm_arch);
    (void)rt_cublas_init(st); /* Non-fatal: cuBLAS fast path is optional */
    /* CR9-W1: load the CAST kernels now; a CUDA Graph capture cannot load a module later. */
    (void)rt_cuda_cast_ensure(st);
    return RT_CUDA_INIT_OK;
}

/* Backwards-compatible boolean wrapper for in-process callers expecting true on success. */
static inline bool rt_cuda_init(RtState *st, bool require_cuda, int device_id,
                                char *errbuf, size_t errsz) {
    return rt_cuda_init_ex(st, require_cuda, device_id, errbuf, errsz) == RT_CUDA_INIT_OK;
}

static void rt_cuda_paged_attn_teardown(RtState *st); /* rt_cuda_paged_attn.h */
static void rt_cuda_colred_teardown(RtState *st); /* rt_cuda_colred.h (CR5-W1) */

static void rt_cgraph_shutdown_all(RtState *st); /* rt_cuda_graph.h */
static void rt_cgraph_shutdown_all_prepare(RtState *st); /* rt_cuda_graph.h */
static void rt_tbe_fast_unbind(const RtState *st); /* rt_cuda_tbe_fast.h */
static void rt_hstu_fast_unbind(const RtState *st); /* rt_cuda_hstu_fast.h (CR6-W2) */
static void rt_topk_fast_unbind(const RtState *st); /* rt_cuda_topk_fast.h (CR7-W2) */
static void rt_cuda_cast_unbind(RtState *st); /* rt_cuda_cast.h (CR9-W1) */

static void rt_nccl_p2p_on_cuda_dlclose(void *dl_handle); /* rt_nccl_p2p.h */
static void rt_cu_aux_force_join(RtState *st); /* rt_cuda_graph.h */
#if defined(__linux__)
/* CUDA 12/13 libcublasLt.so / libcublas.so register lazy C++/driver teardown hooks on first
 * matmul that run during cuDevicePrimaryCtxRelease() and exit(). Pin already-loaded physical
 * CUDA/cuBLAS DSOs with RTLD_NOLOAD | RTLD_NODELETE so dlclose() cannot unmap them before
 * those hooks execute (eliminating SIGSEGV 139 / compute-sanitizer exit errors in both daemon
 * and shared-library builds without preventing libalien_ml_rt.so itself from unloading). */
static void rt_pin_cuda_dso_nodelete(void *sym) {
    if (!sym) return;
    Dl_info dli;
    memset(&dli, 0, sizeof(dli));
    if (dladdr(sym, &dli) && dli.dli_fname && dli.dli_fname[0]) {
        void *h = dlopen(dli.dli_fname, RTLD_LAZY | RTLD_NOLOAD | RTLD_NODELETE);
        if (h) dlclose(h);
    }
}
static void rt_pin_cublas_libs_nodelete(const RtState *st) {
    if (!st || st->cu.is_mock) return;
    if (st->cublas.dl_handle && st->cublas.cublasDestroy_v2)
        rt_pin_cuda_dso_nodelete((void *)(uintptr_t)st->cublas.cublasDestroy_v2);
    if (st->cublaslt) {
        static const char *const k_lt[] = {
            "libcublasLt.so.13", "libcublasLt.so.12", "libcublasLt.so"
        };
        for (int i = 0; i < 3; ++i) {
            void *h = dlopen(k_lt[i], RTLD_LAZY | RTLD_NOLOAD | RTLD_NODELETE);
            if (h) { dlclose(h); break; }
        }
    }
    if (st->cu.dl_handle && st->cu.cuCtxSetCurrent && (st->cublaslt || st->cublas.dl_handle))
        rt_pin_cuda_dso_nodelete((void *)(uintptr_t)st->cu.cuCtxSetCurrent);
}
#else
static void rt_pin_cublas_libs_nodelete(const RtState *st) { (void)st; }
#endif

static void rt_kernel_ht_rehash(RtState *st);
static void rt_kernel_free_rebuild(RtState *st);

/* Shared capture-safety release gate: returns true iff obj may be destroyed immediately;
 * when capture exit is unconfirmed (is_capturing || capture_stuck), quarantines obj in the
 * process-lifetime deferred owner so teardown never synchronizes behind a stuck capture. */
static inline bool rt_cuda_can_destroy_now(const RtState *st, void *obj) {
    if (st && st->cu.loaded && !st->cu.is_capturing && !st->cu.capture_stuck) return true;
    if (st && (st->cu.is_capturing || st->cu.capture_stuck)) (void)rt_cublas_defer_stuck_handle(obj);
    return false;
}

/* Detach before dispatch; quarantine takes ownership if capture exit is unconfirmed. */
#define CK_RELEASE(name, type, callback) \
    static inline void name(RtState *st, type *p) { \
        if (!p || !*p) return; \
        type obj = *p; \
        *p = NULL; \
        if (rt_cuda_can_destroy_now(st, obj) && st->cu.callback) (void)st->cu.callback(obj); \
    }
CK_RELEASE(rt_cuda_unload_mod_safe, CUmodule, cuModuleUnload)
CK_RELEASE(rt_cuda_destroy_event_safe, CUevent, cuEventDestroy_v2)
CK_RELEASE(rt_cuda_destroy_stream_safe, CUstream, cuStreamDestroy_v2)
#undef CK_RELEASE

static void rt_ck_free_deferred_ws(RtState *st, bool dev_free_ok) {
    for (RtDeferredWsChunk *dch = st->cu.deferred_private_ws_head, *nx; dch; dch = nx) {
        nx = dch->next;
        if (dev_free_ok) for (int i = 0; i < dch->count; ++i) if (dch->ptrs[i]) (void)st->cu.cuMemFree_v2(dch->ptrs[i]);
        free(dch);
    }
    st->cu.deferred_private_ws_head = st->cu.deferred_private_ws_tail = NULL;
    free(st->cu.restore_quarantine_slot);
    st->cu.restore_quarantine_slot = NULL;
}

static size_t rt_cu_pool_drain(RtState *st, bool trim, int64_t count, bool release) {
    int64_t io[3] = {trim, count, 0}, n;
    CUdeviceptr chunk[256];
    while ((n = w8b_ck_pool_drain_commit((W8bW)st->cu_pool, sizeof(st->cu_pool), (W8bW)&st->cu_pool_len, 60,
                                        (W8bW)chunk, sizeof(chunk), (W8bW)io, sizeof(io))) > 0)
        if (release)
            for (int64_t i = 0; i < n; ++i) (void)st->cu.cuMemFree_v2(chunk[i]);
    return (size_t)io[2];
}

static void rt_cuda_sm90a_unbind(RtState *st) {
    if (st->cu.sm90a_wgmma && st->cu.sm90a_wgmma_free) st->cu.sm90a_wgmma_free(st, st->cu.sm90a_wgmma);
    st->cu.sm90a_wgmma = NULL;
    st->cu.sm90a_wgmma_free = NULL;
    st->cu.sm90a_tried = false;
}

static void rt_cuda_shutdown(RtState *st) {
    if (!st) return;
    if (!st->cu.loaded && !st->cu.dl_handle) return;

    if (st->cu.loaded) {
        rt_pin_cublas_libs_nodelete(st);
        rt_cgraph_shutdown_all_prepare(st);
        if (!st->cu.is_capturing && !st->cu.capture_stuck) {
            rt_cu_aux_force_join(st);
            if (!st->poisoned && st->cu.aux_stream && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(st->cu.aux_stream);
            if (!st->poisoned && st->cu.stream) (void)rt_cuda_sync(st);
        }
        /* 1. Destroy every CUDA Graph (and release its pinned/deferred blocks) BEFORE unloading
         *    any PTX module, cuBLAS/cuBLASLt state or side stream that its nodes reference. */
        rt_cgraph_shutdown_all(st);
        /* 2. Side streams (S11 streams_state): drain, restore the default stream. */
        rt_cuda_streams_shutdown(st);
        if (!st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.stream) (void)rt_cuda_sync(st);
        /* 3. Libraries: release engine cuBLASLt caches BEFORE tearing down cuBLAS/cuBLASLt. */
        if (st->cu.w8a8_teardown) st->cu.w8a8_teardown(st);
        if (st->cu.qm_teardown) st->cu.qm_teardown(st);
        if (st->cu.fp8_lt_teardown) st->cu.fp8_lt_teardown(st);
        if (st->fp4_lt_teardown) st->fp4_lt_teardown(st);
        if (st->flash_b128_teardown) st->flash_b128_teardown(st);
        rt_cublas_shutdown(st);
        rt_cublaslt_shutdown(st);
        /* 4. Built-in PTX modules and engine state. */
        rt_cuda_cast_unbind(st); /* CR9-W1 */
        rt_tbe_fast_unbind(st);  /* CR5-W3: drop the session's fast TBE functions before their module */
        rt_hstu_fast_unbind(st); /* CR6-W2: same for the fast HSTU functions */
        rt_topk_fast_unbind(st); /* CR7-W2: same for the fast 2-pass TOPK functions */
        rt_cuda_sm90a_unbind(st);
        if (st->cu.optim_ctx && st->cu.optim_ctx_free) st->cu.optim_ctx_free(st->cu.optim_ctx);
        st->cu.optim_ctx = NULL;
        bool cap_blk = st->cu.is_capturing || st->cu.capture_stuck;
        bool dev_free_ok = !cap_blk && st->cu.cuMemFree_v2 != NULL;
        if (!cap_blk && st->cu.nvfp4_aux_stream && st->cu.cuStreamSynchronize)
            (void)st->cu.cuStreamSynchronize(st->cu.nvfp4_aux_stream);
        /* Split-K GQA decode scratch, AWQ scratch, built-in PTX modules, and NVFP4 sync handles. */
        uint64_t ext[60] = {0};
        if (w8b_ck_shutdown_extract(CK_RW(st->cu), 0, CK_RW(ext)) > 0) {
            for (uint64_t i = 0; i < ext[56]; ++i) {
                CUdeviceptr dp = (CUdeviceptr)ext[i * 2];
                if (ext[i * 2 + 1] == 0) {
                    if (dev_free_ok) (void)st->cu.cuMemFree_v2(dp);
                } else if (dev_free_ok && !st->poisoned) {
                    (void)st->cu.cuMemFree_v2(dp);
                } else if (cap_blk) {
                    (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)dp);
                }
            }
            for (uint64_t i = 0; i < ext[57]; ++i) {
                CUmodule m = (CUmodule)(uintptr_t)ext[14 + i];
                rt_cuda_unload_mod_safe(st, &m);
            }
            for (uint64_t i = 0; i < ext[58]; ++i) {
                CUevent e = (CUevent)(uintptr_t)ext[49 + i];
                rt_cuda_destroy_event_safe(st, &e);
            }
            if (ext[55]) {
                CUstream s = (CUstream)(uintptr_t)ext[55];
                rt_cuda_destroy_stream_safe(st, &s);
            }
        }
        void (*const tds[])(void *) = {
            st->cu.flux_teardown, st->cu.vdit_teardown, st->cu.sparse24_teardown, st->cu.qs_teardown,
            st->cu.rq_teardown, st->cu.jagged_teardown, st->cu.pretrain_teardown, st->cu.dcn_prod_teardown,
            st->cu.interact_bmm_teardown, st->cu.rl_teardown
        };
        for (size_t ti = 0; ti < sizeof(tds) / sizeof(tds[0]); ++ti) if (tds[ti]) tds[ti](st);
        rt_cuda_colred_teardown(st); /* CR5-W1 */
        rt_cuda_paged_attn_teardown(st);
        if (st->cu.sampling_teardown) st->cu.sampling_teardown(st);
        int64_t nev = w8b_ck_shutdown_extract(CK_RW(st->cu), 1, CK_RW(ext));
        if (nev >= 0) {
            for (int64_t i = 0; i < nev; ++i) {
                CUevent e = (CUevent)(uintptr_t)ext[i];
                rt_cuda_destroy_event_safe(st, &e);
            }
            if (ext[5]) {
                CUstream as = (CUstream)(uintptr_t)ext[5];
                if (!st->poisoned && !cap_blk && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(as);
                rt_cuda_destroy_stream_safe(st, &as);
            }
        }
        CUmodule kmods[RT_MAX_KERNELS];
        int64_t nkm = w8b_ck_shutdown_kernels(CK_RW(st->kernels), CK_RW(kmods));
        for (int64_t i = 0; i < nkm; ++i) rt_cuda_unload_mod_safe(st, &kmods[i]);
        /* Rebuild kernel dedup hash table and O(1) free-ID stack to drop unloaded PTX entries cleanly (retaining any CPU entries). */
        rt_kernel_ht_rehash(st);
        rt_kernel_free_rebuild(st);
        if (!cap_blk) (void)rt_dlpack_pool_sync(st);
        rt_cuda_destroy_event_safe(st, &st->dlpack_pool_ev);
        st->dlpack_pool_ev_pending = false;
        dev_free_ok = !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuMemFree_v2 != NULL;
        rt_cu_pool_drain(st, false, 0, dev_free_ok);
        rt_ck_free_deferred_ws(st, dev_free_ok);
        rt_cuda_destroy_stream_safe(st, &st->cu.stream);
        if (st->cu.ctx) {
            (void)st->cu.cuCtxSetCurrent(NULL);
            st->cu.cuDevicePrimaryCtxRelease(st->cu.dev);
            st->cu.ctx = NULL;
        }
    } else {
        rt_cublas_shutdown(st);
        st->cu.hsoc_rms_mod = NULL;
        st->cu.hsoc_rms_d8192 = NULL;
        st->cu.hsoc_rms_gen = NULL;
        st->cu.hsoc_rms_state = 0;
        rt_cuda_sm90a_unbind(st);
        rt_ck_free_deferred_ws(st, false);
    }

    if (st->cu.dl_handle) {
        if (st->cu.is_capturing || st->cu.capture_stuck) {
            /* Keep the CUDA driver DSO mapped while an abandoned capture holds live driver objects. */
            (void)rt_cublas_defer_stuck_handle(st->cu.dl_handle);
        } else {
            if (rt_cu_dl_ref_dec(st->cu.dl_handle) == 0) rt_nccl_p2p_on_cuda_dlclose(st->cu.dl_handle);
            dlclose(st->cu.dl_handle);
        }
        st->cu.dl_handle = NULL;
    }
    st->cu.loaded = false;
    st->is_cuda = false;
}

/* CUDA Graph capture hooks for the device pool (defined in rt_cuda_graph.h). */
static bool rt_cgraph_reserve_owned(RtState *st);
static void rt_cgraph_note_alloc(RtState *st, CUdeviceptr p);
static bool rt_cgraph_park_free(RtState *st, CUdeviceptr p, size_t alloc_bytes);
static CUresult rt_cuda_mem_alloc_cap_safe(RtState *st, CUdeviceptr *p, size_t bytes);
static bool rt_streams_drain_all(RtState *st, bool teardown); /* rt_cuda_streams.h */
static void rt_streams_release_dev(RtState *st, CUdeviceptr p); /* rt_cuda_streams.h */
static bool rt_streams_wait_comm(RtState *st, bool teardown); /* rt_cuda_streams.h */
static bool rt_streams_sync_local(RtState *st); /* rt_cuda_streams.h */
static void rt_streams_free_parked(RtState *st); /* rt_cuda_streams.h */
static bool rt_streams_has_parked(const RtState *st); /* rt_cuda_streams.h */
static bool rt_plan_join_async_all(RtState *st); /* rt_plan.h (CR11-W5) */

/* CR11-W5: records a block handed out during a plan's own CUDA Graph capture (rt_cuda_cg_patch.h
 * proves single ownership from it). A failed growth marks the log incomplete: patching then
 * treats every captured output as shared and keeps it staged. */
static void rt_cg_alloc_log_note(RtState *st, CUdeviceptr p, size_t bytes) {
    RtCgAllocLog *lg = &st->cg_alloc_log;
    int64_t bl = lg->cap > 0 ? (int64_t)((size_t)lg->cap * sizeof(uint64_t)) : 0;
    int64_t ncap = w8b_ck_alloc_log_step(CK_RW(*lg),
                                         (uint8_t *)lg->ptrs, bl, (uint8_t *)lg->bytes, bl,
                                         (int64_t)(uint64_t)p, (int64_t)bytes);
    if (ncap <= 0) return;
    CUdeviceptr *np = (CUdeviceptr *)realloc(lg->ptrs, (size_t)ncap * sizeof(*np));
    if (np) lg->ptrs = np;
    size_t *nb = np ? (size_t *)realloc(lg->bytes, (size_t)ncap * sizeof(*nb)) : NULL;
    if (nb) lg->bytes = nb;
    if (!np || !nb) {
        lg->overflow = true;
        return;
    }
    lg->cap = (int)ncap;
    bl = (int64_t)((size_t)ncap * sizeof(uint64_t));
    (void)w8b_ck_alloc_log_step(CK_RW(*lg),
                                (uint8_t *)lg->ptrs, bl, (uint8_t *)lg->bytes, bl,
                                (int64_t)(uint64_t)p, (int64_t)bytes);
}

/* CR11-W5: opens (or with on == false closes and frees) the capture allocation log. */
static void rt_cg_alloc_log_set(RtState *st, bool on) {
    RtCgAllocLog *lg = &st->cg_alloc_log;
    free(lg->ptrs);
    free(lg->bytes);
    memset(lg, 0, sizeof(*lg));
    lg->active = on;
}

/* CR11-W5: proves no queued work can still touch an idle pooled block before it goes back to the
 * driver: joins every unjoined PLAN_RUN ASYNC / DLPack async replay on the stream it ran on, the comm
 * streams, the selected stream (possibly an adopted caller stream the stream table does not track)
 * and the session's known streams, and only then frees the parked pool-full blocks (as
 * rt_streams_drain_all, with the selected stream joined first). False when a join failed or timed out. */
static bool rt_cu_pool_join(RtState *st) {
    if (st->poisoned || !st->cu.cuStreamSynchronize || !rt_dlpack_pool_sync(st) ||
        !rt_plan_join_async_all(st)) {
        return false;
    }
    if (!rt_streams_wait_comm(st, false)) return false;
    if (st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS) {
        st->poisoned = true;
        return false;
    }
    if (st->cu.nvfp4_aux_stream) {
        if (st->cu.cuStreamSynchronize(st->cu.nvfp4_aux_stream) != CUDA_SUCCESS) {
            st->poisoned = true;
            return false;
        }
        st->cu.nvfp4_deq_rec[0] = false;
        st->cu.nvfp4_deq_rec[1] = false;
    }
    if (!rt_streams_sync_local(st)) return false;
    rt_streams_free_parked(st);
    return true;
}

/* rt_cu_pool_join behind the RtState hook rt_common.h's rt_cuda_retry_oom calls. */
static bool rt_cu_pool_join_hook(void *st) {
    return rt_cu_pool_join((RtState *)st);
}

static bool rt_cuda_alloc_dev(RtState *st, size_t nbytes, CUdeviceptr *out_ptr, size_t *out_alloc) {
    size_t alloc = rt_cuda_align_alloc(nbytes);
    if (!rt_cgraph_reserve_owned(st)) return false;
    if (!st->cu.is_capturing && st->dlpack_pool_ev_pending &&
        !(st->dlpack_eager_active && st->dlpack_eager_stream == st->cu.stream) &&
        !rt_dlpack_pool_wait_stream(st, st->cu.stream))
        return false;
    int64_t i = ck_as_pool_find_match(CK_RO(st->cu_pool), st->cu_pool_len, (W8bI)alloc);
    uint64_t hit[2];
    CUdeviceptr p = 0;
    if (i >= 0 && w8b_ck_pool_take_hit(CK_RW(st->cu_pool), (W8bW)&st->cu_pool_len, 60, i, (W8bI)alloc, CK_RW(hit))) {
        p = (CUdeviceptr)hit[0];
        st->last_alloc_free_epoch = hit[1];
        st->cuda_reuses++;
    } else {
        if (rt_cuda_mem_alloc_cap_safe(st, &p, alloc) != CUDA_SUCCESS) {
            /* Never drain in capture; join every stream and async replay before releasing idle blocks. */
            if ((!st->cu_pool_len && !rt_streams_has_parked(st)) || st->cu.is_capturing || !rt_cu_pool_join(st)) return false;
            rt_cu_pool_drain(st, false, 1, true);
            if (st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS) return false;
        }
        st->last_alloc_free_epoch = 0;
        st->cuda_allocs++;
    }
    rt_cgraph_note_alloc(st, p);
    rt_cg_alloc_log_note(st, p, alloc); /* CR11-W5 */
    *out_ptr = p;
    *out_alloc = alloc;
    return true;
}

/* CR11-W5: true while idle cu_pool blocks may be returned to the driver: never inside a capture
 * (pool blocks may back captured work), during PLAN_RUN's pre-capture warm-up reservation, or once
 * the session is poisoned (in-flight work may still touch them; the context release reclaims). */
static bool rt_cu_pool_reclaimable(const RtState *st) {
    return c9e_reclaim(st->is_cuda, st->cu.loaded, !!st->cu.cuMemFree_v2, st->cu.is_capturing,
                       st->poisoned, st->plan_pool_limit);
}

/* CR11-W5: frees idle cu_pool blocks, oldest free first, until at most target_bytes stay cached.
 * rt_cu_pool_join runs once first (a parked block may last have been used on any stream), so no
 * kernel can still read a freed block. Returns the bytes released; *ok (optional) is false when
 * the join failed (nothing was freed, the pool stays above target). */
static size_t rt_cu_pool_trim_bytes(RtState *st, size_t target_bytes, bool *ok) {
    if (ok) *ok = true;
    if (!rt_cu_pool_reclaimable(st) || st->cu_pool_bytes <= target_bytes || st->cu_pool_len == 0) return 0;
    if (!rt_cu_pool_join(st)) {
        if (ok) *ok = false;
        return 0;
    }
    int64_t evict = ck_as_pool_prepare_trim(CK_RW(st->cu_pool),
                                            (W8bI)st->cu_pool_len, (W8bI)st->cu_pool_bytes, (W8bI)target_bytes);
    return rt_cu_pool_drain(st, true, evict, true);
}

/* CR11-W5: brings idle cu_pool bytes back under the cap, with hysteresis (down to 3/4 of it) so a
 * steady stream of frees just above the cap does not drain the streams on every free. */
static void rt_cu_pool_enforce_cap(RtState *st) {
    uint64_t target = 0;
    if (w8b_ck_pool_free_ctrl(3, NULL, 0, (W8bW)&st->cu_pool_len, 60, 0, 0, 0, (W8bW)&target, 8) == 1) {
        bool ok = true;
        (void)rt_cu_pool_trim_bytes(st, (size_t)target, &ok);
        /* a busy comm stream: do not pay its bounded wait on every free */
        if (!ok) st->cu_pool_cap_backoff = 64;
    }
}

/* CR11-W5: strict decimal MiB count for ALIEN_ML_CU_POOL_MAX_MB / CU_POOL_CAP / CU_POOL_TRIM
 * (no sign, no suffix, at most RT_CU_POOL_MAX_MB). False on anything else. */
static bool rt_cu_pool_parse_mb(const char *s, uint64_t *out_mb) {
    return s && out_mb && ck_as_parse_pool_mb((W8bR)s, (W8bI)strlen(s), (W8bW)out_mb, 8) != 0;
}

/* CR11-W5 C API: sets the idle-pool cap in MiB (0 = unbounded) and trims down to it right away.
 * False when the trim's stream join failed (the cap is set, the pool may still exceed it). */
static bool rt_ctx_set_pool_cap_mb(RtState *st, uint64_t mb) {
    uint64_t target = 0;
    bool ok = true;
    if (w8b_ck_pool_free_ctrl(1, NULL, 0, (W8bW)&st->cu_pool_len, 60, (W8bI)mb, 0, 0, (W8bW)&target, 8) != 0)
        (void)rt_cu_pool_trim_bytes(st, (size_t)target, &ok);
    return ok;
}

/* CR11-W5 C API: frees idle pooled blocks until at most target_bytes stay cached; returns the bytes
 * freed, *ok false when the stream join failed. */
static size_t rt_ctx_trim_pool(RtState *st, size_t target_bytes, bool *ok) {
    st->cu_pool_cap_backoff = 0;
    return rt_cu_pool_trim_bytes(st, target_bytes, ok);
}

/* CR11-W5 C API: fills *out from the session's pool counters. */
static void rt_ctx_pool_stats(const RtState *st, RtCtxPoolStats *out) {
    (void)w8b_ck_pool_free_ctrl(2, CK_RW(*out), (W8bW)(uintptr_t)&st->cu_pool_len, 60, 0, 0, 0, NULL, 0);
}

/* CR11-W5: reads ALIEN_ML_CU_POOL_MAX_MB once per session (malformed values are ignored, unbounded). */
static void rt_cu_pool_cap_from_env(RtState *st) {
    const char *e = getenv("ALIEN_ML_CU_POOL_MAX_MB");
    uint64_t mb = 0;
    if (!e || !*e) return;
    if (!rt_cu_pool_parse_mb(e, &mb)) {
        fprintf(stderr, "[alien-ml-rt] ignoring malformed ALIEN_ML_CU_POOL_MAX_MB=%s\n", e);
        return;
    }
    st->cu_pool_cap_bytes = (size_t)(mb << 20);
}

static void rt_cuda_free_dev(RtState *st, CUdeviceptr ptr, size_t alloc_bytes) {
    if (ptr == 0 || !st || st->cu.capture_stuck) return;
    if (!st->cu.is_capturing && st->cu.nvfp4_aux_stream && (st->cu.nvfp4_deq_rec[0] || st->cu.nvfp4_deq_rec[1])) {
        if (st->cu.cuStreamSynchronize && st->cu.cuStreamSynchronize(st->cu.nvfp4_aux_stream) == CUDA_SUCCESS)
            st->cu.nvfp4_deq_rec[0] = st->cu.nvfp4_deq_rec[1] = false;
        else
            st->poisoned = true;
    }
    if (rt_cgraph_park_free(st, ptr, alloc_bytes)) return;
    /* CR11-W5: a block larger than the whole idle cap is never parked. It goes back to the driver only
     * once rt_cu_pool_join proved no async replay or adopted caller stream can still touch it; a failed
     * join frees nothing here and falls back to the regular pool-or-park path below. */
    uint64_t target = 0;
    int64_t op_pk = ((int64_t)(uint16_t)rt_cu_pool_limit(st) << 16) | (rt_cu_pool_reclaimable(st) ? 256 : 0);
    int64_t act = w8b_ck_pool_free_ctrl(op_pk, CK_RW(st->cu_pool), (W8bW)&st->cu_pool_len, 60,
                                        (W8bI)(uint64_t)ptr, (W8bI)alloc_bytes, (W8bI)st->comp_epoch, (W8bW)&target, 8);
    if (act == 1) {
        if (rt_cu_pool_join(st)) {
            (void)st->cu.cuMemFree_v2(ptr);
            st->cu_pool_evictions++;
            st->cu_pool_trimmed_bytes += alloc_bytes;
            return;
        }
        act = w8b_ck_pool_free_ctrl(op_pk & ~256LL, CK_RW(st->cu_pool), (W8bW)&st->cu_pool_len, 60,
                                    (W8bI)(uint64_t)ptr, (W8bI)alloc_bytes, (W8bI)st->comp_epoch, (W8bW)&target, 8);
    }
    if (act == 3) {
        bool ok = true;
        (void)rt_cu_pool_trim_bytes(st, (size_t)target, &ok);
        if (!ok) st->cu_pool_cap_backoff = 64;
    } else if (act == 4) {
        /* The block may still be in use on any stream, not only the selected one. */
        rt_streams_release_dev(st, ptr);
    }
}

#include "rt_cuda_colred.h" /* CR5-W1: block-tiled column reduction (needs the pool above). */

static int rt_ck_open_regular(const char *path, int flags) {
    int fd = open(path, flags | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK, 0600);
    struct stat sb;
    if (fd < 0 || (!fstat(fd, &sb) && S_ISREG(sb.st_mode))) return fd;
    close(fd);
    return -1;
}

static bool rt_sha256_file(const char *path, char out_hex[65]) {
    int fd = rt_ck_open_regular(path, O_RDONLY);
    if (fd < 0) return false;
    RtSha256 ctx;
    rt_sha256_init(&ctx);
    uint8_t buf[8192];
    ssize_t r;
    while ((r = rt_ck_read_eintr(fd, buf, sizeof(buf))) > 0) rt_sha256_update(&ctx, buf, (size_t)r);
    close(fd);
    if (r < 0) return false;
    rt_sha256_hex(&ctx, out_hex);
    return true;
}

static bool rt_verify_cached_so(const char *so_path, const char *sha_path) {
    int fd = rt_ck_open_regular(sha_path, O_RDONLY);
    if (fd < 0) return false;
    char expected[66], actual[65];
    size_t got = 0;
    ssize_t r = 0;
    while (got < 65 && (r = rt_ck_read_eintr(fd, expected + got, 65 - got)) > 0) got += (size_t)r;
    close(fd);
    return r >= 0 && got >= 64 && rt_sha256_file(so_path, actual) && memcmp(expected, actual, 64) == 0;
}

static int rt_ptx_entry_param_count(const char *ptx, const char *name) {
    if (!ptx || !name) return -1;
    return (int)ck_as_ptx_entry_param_count((const uint8_t *)ptx, (int64_t)strlen(ptx),
                                            (const uint8_t *)name, (int64_t)strlen(name));
}

/* Raw host ISA words that decide what `gcc -march=native` may emit for a C11 kernel. */
typedef struct {
    uint32_t words[32];
    int nwords;
} RtIsaFingerprint;

_Static_assert(sizeof(((RtIsaFingerprint *)0)->words) == 128 &&
               sizeof(((RtIsaFingerprint *)0)->words[0]) == 4,
               "RtIsaFingerprint words[32] ABI layout mismatch");

/* Snapshot only supported CPUID subleaves. Alien-S packs stable cache words, excluding APIC ID. */
static void rt_isa_fingerprint(RtIsaFingerprint *fp) {
    *fp = (RtIsaFingerprint){.nwords = 1};
#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
    uint32_t raw[35] = {0};
#define CK_CPU(i, leaf, sub) __cpuid_count(leaf, sub, raw[i], raw[i+1], raw[i+2], raw[i+3])
    if (__get_cpuid_max(0, NULL)) {
        CK_CPU(0, 0, 0);
        CK_CPU(4, 1, 0);
        if (raw[6] & (1u << 27)) __asm__ volatile("xgetbv" : "=a"(raw[33]), "=d"(raw[34]) : "c"(0u));
        if (raw[0] >= 7) CK_CPU(8, 7, 0);
        if (raw[8]) CK_CPU(12, 7, 1);
        if (raw[0] >= 13) CK_CPU(16, 13, 1);
        if (raw[0] >= 36) CK_CPU(20, 36, 0);
        raw[32] = __get_cpuid_max(0x80000000u, NULL);
        if (raw[32] >= 0x80000001u) CK_CPU(24, 0x80000001u, 0);
        if (raw[32] >= 0x80000008u) CK_CPU(28, 0x80000008u, 0);
    }
#undef CK_CPU
    fp->nwords = (int)ck_as_x86_key(CK_RO(raw), CK_RW(fp->words));
#elif defined(__aarch64__)
    fp->words[0] = 0xa64u;
#if defined(__linux__)
    uint64_t caps[] = {getauxval(AT_HWCAP), getauxval(AT_HWCAP2)};
    memcpy(fp->words + 1, caps, sizeof(caps));
    fp->nwords = 5;
#endif
#endif
}

/* Content-addressed C11 kernel cache key: sha256(compile-flag tag | host ISA words | prologue |
 * source). The tag records the -mfma choice, the ISA words keep -march=native objects
 * per-CPU-feature-set, and the shared prologue compiled ahead of every kernel is hashed too. */
static bool rt_c11_cache_key(const RtIsaFingerprint *fp, bool use_fma,
                             const uint8_t *code, size_t code_len, char out_hex[65]) {
    uint8_t hdr[256];
    int64_t hlen = w8b_ck_c11_key_hdr(CK_RO(fp->words),
                                      fp->nwords, use_fma ? 1 : 0, hdr, (int64_t)sizeof(hdr));
    if (hlen <= 0) return false;
    RtSha256 ctx;
    rt_sha256_init(&ctx);
    rt_sha256_update(&ctx, hdr, (size_t)hlen);
    rt_sha256_update(&ctx, ALIEN_KERNEL_PROLOGUE, sizeof(ALIEN_KERNEL_PROLOGUE) - 1);
    if (code_len > 0 && code) rt_sha256_update(&ctx, code, code_len);
    rt_sha256_hex(&ctx, out_hex);
    return true;
}

static bool rt_cuda_kernel_prepare_smem(RtState *st, RtKernel *k, uint32_t smem_bytes,
                                        char *errcode, char *errbuf, size_t errsz);

static inline uint64_t rt_fnv1a_bytes(uint64_t h, const void *data, size_t len) {
    return (uint64_t)ck_as_fnv1a_bytes((int64_t)h, (const uint8_t *)(data ? data : ""), (int64_t)len);
}

static inline CkHtDesc rt_ck_ht_desc(const RtState *st, int slot) {
    CkHtDesc d;
    int64_t io[2] = {slot, st ? st->kernel_ht_used : 0};
    (void)w8b_ck_ht_pack(0, CK_RW(d), NULL, 0, NULL, 0, NULL, 0, CK_RO(io));
    return d;
}

static inline bool rt_ck_ht_pack_lk(CkHtLookup *lk, const RtState *st, bool is_ptx, const char *name,
                                    uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
                                    int naliases, const RtAlias *aliases, const char code_sha[65], bool clamp) {
    int64_t io[9] = {0, st ? st->kernel_ht_used : 0, is_ptx ? 1 : 0, bx, by, bz, smem_bytes, naliases, clamp ? 1 : 0};
    return w8b_ck_ht_pack(1, CK_RW(*lk), (W8bR)(name ? name : ""), name ? (W8bI)strlen(name) : 0,
                          (W8bR)(code_sha ? code_sha : ""), code_sha ? 64 : 0,
                          (W8bR)aliases, (aliases && naliases > 0) ? (W8bI)((size_t)naliases * sizeof(RtAlias)) : 0, CK_RO(io)) != 0;
}

static void rt_kernel_ht_rehash(RtState *st) {
    CkHtDesc d = rt_ck_ht_desc(st, 0);
    st->kernel_ht_used = (int)ck_as_kernel_ht_rehash(
        CK_RW(st->kernel_ht), CK_RW(st->kernels), CK_RO(d));
}

static void rt_kernel_free_rebuild(RtState *st) {
    CkHtDesc d = rt_ck_ht_desc(st, 0);
    (void)ck_as_kernel_free_rebuild(
        CK_RO(st->kernels), CK_RW(st->kernel_free_stack), CK_RW(d));
    st->kernel_count = (int)d.out_count;
    st->kernel_bump = (int)d.out_bump;
    st->kernel_free_top = (int)d.out_free_top;
}

static inline uint64_t rt_kernel_identity_hash(bool is_ptx, const char *name,
                                               uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
                                               int naliases, const RtAlias *aliases, const char code_sha[65]) {
    CkHtLookup lk;
    (void)rt_ck_ht_pack_lk(&lk, NULL, is_ptx, name, bx, by, bz, smem_bytes, naliases, aliases, code_sha, true);
    return (uint64_t)ck_as_kernel_id_hash(CK_RO(lk));
}

static int rt_kernel_ht_find(RtState *st, uint64_t hash, bool is_ptx, const char *name,
                             uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
                             int naliases, const RtAlias *aliases, const char code_sha[65]) {
    (void)hash;
    CkHtLookup lk;
    if (!rt_ck_ht_pack_lk(&lk, st, is_ptx, name, bx, by, bz, smem_bytes, naliases, aliases, code_sha, false)) return 0;
    return (int)ck_as_kernel_ht_find(CK_RO(st->kernel_ht), CK_RO(st->kernels), CK_RO(lk));
}

static void rt_kernel_ht_insert(RtState *st, int slot) {
    CkHtDesc d = rt_ck_ht_desc(st, slot);
    st->kernel_ht_used = (int)ck_as_kernel_ht_insert(
        CK_RW(st->kernel_ht), CK_RW(st->kernels), CK_RO(d));
}

static void rt_kernel_ht_remove(RtState *st, int slot) {
    CkHtDesc d = rt_ck_ht_desc(st, slot);
    (void)ck_as_kernel_ht_remove(
        CK_RW(st->kernel_ht), CK_RW(st->kernels), CK_RO(d));
}

/* Frees one kernel slot in O(1), releasing its CUDA module or dlopen handle, tombstoning
 * its dedup entry, and pushing its slot ID onto the O(1) LIFO free-ID stack. */
static inline bool rt_kernel_free_slot(RtState *st, int slot) {
    if (!st || slot <= 0 || slot >= RT_MAX_KERNELS || !st->kernels[slot].in_use) return false;
    rt_kernel_ht_remove(st, slot);
    int64_t fio[6] = {0, slot, st->kernel_count, st->kernel_free_top, 0, 0};
    if (w8b_ck_kslot_free_cleanup(CK_RW(st->kernels), CK_RW(st->kernel_free_stack),
                                  NULL, 0, CK_RW(fio), NULL, 0) <= 0)
        return false;
    st->kernel_count = (int)fio[2];
    st->kernel_free_top = (int)fio[3];
    if (fio[4] && fio[5]) {
        CUmodule cm = (CUmodule)(uintptr_t)fio[5];
        rt_cuda_unload_mod_safe(st, &cm);
    } else if (!fio[4] && fio[5]) {
        dlclose((void *)(uintptr_t)fio[5]);
    }
    return true;
}

#define CK_ERR(c, ...) rt_op_errf(errcode, errbuf, errsz, (c), __VA_ARGS__)
#define CK_FAIL(c, ...) (rt_op_errf(errcode, errbuf, errsz, (c), __VA_ARGS__), -1)

static int64_t rt_ck_pick(RtState *st) {
    return w8b_ck_kload_validate_pick(1, NULL, 0, CK_RO(st->kernels), CK_RO(st->kernel_free_stack), (W8bR)&st->kernel_free_top, 12);
}

/* The caller holds the cache lock. Reserve the PID/sequence tuple with the exclusive
 * source file until publication or cleanup; never accept a stale compiler output. */
static const char *rt_ck_compile(RtState *st, const uint8_t *code, size_t code_len, bool use_fma,
                                 const char *final_so, const char *final_sha) {
    char tmp[3][PATH_MAX + 64], hex[65];
    int64_t io[] = {PATH_MAX + 64, 1, getpid(), ++st->next_kernel_id};
    if (!w8b_ck_kcache_paths((W8bR)st->cache_dir, (W8bI)strlen(st->cache_dir), NULL, 0, CK_RW(tmp), CK_RO(io)))
        return "temp cache path too long";
    char *tmp_c = tmp[0], *tmp_so = tmp[1], *tmp_sha = tmp[2];
    int flags = O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC;
    int fd = open(tmp_c, flags, 0600);
    if (fd < 0) return "write temp kernel C failed";
    bool wrote = rt_write_file_all(fd, ALIEN_KERNEL_PROLOGUE, sizeof(ALIEN_KERNEL_PROLOGUE) - 1) &&
                 (!code_len || rt_write_file_all(fd, code, code_len));
    close(fd);
    struct stat sb;
    if (!wrote || !lstat(tmp_so, &sb) || errno != ENOENT) {
        unlink(tmp_c);
        return wrote ? "temporary kernel output unavailable" : "write temp kernel C failed";
    }
    pid_t child = fork();
    if (child < 0) { unlink(tmp_c); return "fork failed"; }
    if (!child) {
        char *argv_cc[] = {
            "gcc", "-std=c11", "-O3", "-march=native",
#if defined(__x86_64__)
            "-mprefer-vector-width=512",
#endif
            "-ffp-contract=off", "-fno-fast-math", "-fno-math-errno", "-fno-trapping-math",
            "-fPIC", "-shared", "-Wall", "-Wextra", "-o", tmp_so, tmp_c, "-lm",
            use_fma ? "-mfma" : NULL, NULL
        };
        execvp("gcc", argv_cc);
        argv_cc[0] = "cc";
        execvp("cc", argv_cc);
        _exit(127);
    }
    int status = 0;
    pid_t waited = -1;
    do waited = waitpid(child, &status, 0); while (waited < 0 && errno == EINTR);
    /* SIG_IGN/SA_NOCLDWAIT hosts auto-reap. Still require a fresh object and successful dlopen. */
    bool reaped = waited < 0 && errno == ECHILD;
    const char *err = "C11 kernel compile failed";
    if (reaped || (waited == child && WIFEXITED(status) && !WEXITSTATUS(status))) {
        err = "sha256 of compiled .so failed";
        if (rt_sha256_file(tmp_so, hex)) {
            err = "failed to commit compiled kernel to cache";
            fd = open(tmp_sha, flags, 0600);
            if (fd >= 0) {
                wrote = rt_write_file_all(fd, hex, 64) && rt_write_file_all(fd, "\n", 1);
                close(fd);
                if (wrote && !rename(tmp_so, final_so)) {
                    tmp_so = NULL;
                    if (!rename(tmp_sha, final_sha)) err = NULL;
                }
                if (err) unlink(tmp_sha);
            }
        }
    }
    if (tmp_so) unlink(tmp_so);
    unlink(tmp_c);
    return err;
}

static int rt_ck_load_cpu(RtState *st, RtKernel *k, const uint8_t *code, size_t code_len,
                          char *errcode, char *errbuf, size_t errsz) {
    if (code_len > 0 && code && ck_as_c11_forbidden(code, (int64_t)code_len) != 0)
        return CK_FAIL("ERR_COMPILE", "forbidden token in C11 kernel source");
    /* FMA is only for explicit fma/fmaf calls. Never contract ordinary
     * multiply/add expressions. Keep the two ISA classes in separate cache entries,
     * and key every entry on the host ISA fingerprint (see rt_isa_fingerprint). */
    bool use_fma = false;
#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
    use_fma = __builtin_cpu_supports("avx") && __builtin_cpu_supports("fma");
#endif
    RtIsaFingerprint isa_fp;
    rt_isa_fingerprint(&isa_fp);
    char hex[65];
    if (!rt_c11_cache_key(&isa_fp, use_fma, code, code_len, hex)) {
        return CK_FAIL("ERR_COMPILE", "C11 kernel cache key header failed");
    }

    char cpaths[3][PATH_MAX];
    int64_t cp_io[4] = {(int64_t)PATH_MAX, 0, 0, 0};
    if (!w8b_ck_kcache_paths((const uint8_t *)st->cache_dir, (int64_t)strlen(st->cache_dir),
                             (const uint8_t *)hex, 64, CK_RW(cpaths), CK_RO(cp_io)))
        return CK_FAIL("ERR_COMPILE", "cache path too long");
    const char *final_so = cpaths[0], *final_sha = cpaths[1], *lock_path = cpaths[2];

    int lock_fd = rt_ck_open_regular(lock_path, O_CREAT | O_RDWR);
    int rc = -1;
    if (lock_fd >= 0) do rc = flock(lock_fd, LOCK_EX); while (rc < 0 && errno == EINTR);
    if (rc) {
        if (lock_fd >= 0) close(lock_fd);
        return CK_FAIL("ERR_COMPILE", "failed to lock kernel cache");
    }
    const char *err = rt_verify_cached_so(final_so, final_sha) ? NULL : rt_ck_compile(st, code, code_len, use_fma, final_so, final_sha);
    void *h = err ? NULL : dlopen(final_so, RTLD_NOW | RTLD_LOCAL);
    close(lock_fd);
    if (err) return CK_FAIL("ERR_COMPILE", "%s", err);
    if (!h) {
        const char *dlerr = dlerror();
        return CK_FAIL("ERR_COMPILE", "dlopen(%.110s) failed: %.110s", final_so, dlerr ? dlerr : "unknown");
    }
    void *fn = dlsym(h, "alien_kernel_block");
    if (!fn) {
        dlclose(h);
        return CK_FAIL("ERR_COMPILE", "dlsym(alien_kernel_block) failed");
    }
    memcpy(&k->cpu_fn, &fn, sizeof(fn));
    k->dl_handle = h;
    k->ptx_nparams = -1;
    int32_t n = -1;
    void *np = dlsym(h, "alien_kernel_nparams");
    if (np) memcpy(&n, np, sizeof(n));
    k->cpu_nargs = n >= 0 && n <= RT_MAX_KERNEL_ARGS ? n : -1;
    rt_cuda_load_opt_sym(h, "alien_kernel_grid", &k->cpu_grid_fn);
    return 0;
}

static int rt_kernel_load(RtState *st, bool is_ptx, const char *name,
                          uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
                          uint32_t dyn_smem_bytes,
                          int naliases, const RtAlias *aliases,
                          const uint8_t *code, size_t code_len,
                          char *errcode, char *errbuf, size_t errsz) {
    size_t nlen = name ? strlen(name) : 0u;
    if ((naliases > 0 && !aliases) || (code_len && !code) || code_len > INT64_MAX) {
        return CK_FAIL("ERR_INVALID", "invalid kernel_load args");
    }
    int64_t kio[7] = {is_ptx ? 1 : 0, bx, by, bz, naliases, dyn_smem_bytes, st->cu.is_capturing ? 1 : 0};
    int64_t vrc = w8b_ck_kload_validate_pick(0, (W8bR)(name ? name : ""), (W8bI)nlen, NULL, 0, NULL, 0, CK_RO(kio));
    if (vrc != 0)
        return CK_FAIL(vrc == -2 ? "ERR_UNSUPPORTED" : (vrc == -3 ? "ERR_CAPTURE" : "ERR_INVALID"),
                       vrc == -2 ? "DYN_SMEM opt-in requires a PTX kernel"
                                 : (vrc == -3 ? "cannot load PTX during capture" : "invalid kernel_load args"));

    RtSha256 code_ctx;
    rt_sha256_init(&code_ctx);
    if (code_len > 0 && code) rt_sha256_update(&code_ctx, code, code_len);
    char code_sha[65];
    rt_sha256_hex(&code_ctx, code_sha);

    /* O(1) amortized dedup lookup via per-session open-addressed hash table */
    int hit = rt_kernel_ht_find(st, 0ULL, is_ptx, name, bx, by, bz, smem_bytes, naliases, aliases, code_sha);
    if (hit > 0) {
        if (is_ptx && dyn_smem_bytes > 0u &&
            !rt_cuda_kernel_prepare_smem(st, &st->kernels[hit], dyn_smem_bytes, errcode, errbuf, errsz))
            return -1;
        return hit;
    }

    /* Pick without committing. Repair stale free metadata at most once. */
    int64_t pk = rt_ck_pick(st);
    if (pk == -2) {
        rt_kernel_free_rebuild(st);
        pk = rt_ck_pick(st);
    }
    if (pk <= 0) return CK_FAIL("ERR_LIMIT", "kernel table full");
    int slot = (int)(pk & 0xffff);
    bool from_stack = (pk >> 16) != 0;

    RtKernel *k = &st->kernels[slot];
    memset(k, 0, sizeof(*k));

    if (is_ptx) {
        if (!st->is_cuda || !st->cu.loaded) return CK_FAIL("ERR_NO_CUDA", "PTX kernel requires CUDA");
        char *ptx_cstr = (char *)malloc(code_len + 1);
        if (!ptx_cstr) return CK_FAIL("ERR_OOM", "OOM copying PTX");
        if (code_len > 0) memcpy(ptx_cstr, code, code_len);
        ptx_cstr[code_len] = '\0';
        int ptx_nparams = rt_ptx_entry_param_count(ptx_cstr, name);
        if (ptx_nparams < 0) {
            /* Fail closed: without a parameter count every launch would go unchecked
             * and cuLaunchKernel could read past the supplied argument array. */
            free(ptx_cstr);
            return CK_FAIL("ERR_COMPILE", "PTX has no parseable .entry %.128s parameter list", name);
        }
        CUmodule mod = NULL;
        CUresult r = st->cu.cuModuleLoadDataEx(&mod, ptx_cstr, 0, NULL, NULL);
        free(ptx_cstr);
        if (r != CUDA_SUCCESS) return CK_FAIL("ERR_COMPILE", "cuModuleLoadDataEx failed: %d", r);
        CUfunction fn = NULL;
        r = st->cu.cuModuleGetFunction(&fn, mod, name);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            return CK_FAIL("ERR_COMPILE", "cuModuleGetFunction(%s) failed: %d", name, r);
        }
        k->cu_mod = mod;
        k->cu_fn = fn;
        k->ptx_nparams = ptx_nparams;
        int st_smem = 0;
        bool st_ok = st->cu.cuFuncGetAttribute &&
                     st->cu.cuFuncGetAttribute(&st_smem, CU_FUNC_ATTRIBUTE_SHARED_SIZE_BYTES, fn) == CUDA_SUCCESS;
        int64_t sio[9] = {1, slot, st_ok ? 1 : 0, st_smem, 0, 0, 0, 0, 0};
        /* The 48,640 B static threshold requests 100% carveout to avoid a one-CTA/SM cap.
         * That hint is advisory; explicit dynamic opt-in must succeed before capture. */
        int64_t sm_rc = w8b_ck_kslot_commit(CK_RW(*k), NULL, 0, NULL, 0, NULL, 0, NULL, 0, CK_RO(sio));
        if (sm_rc == 1 && st->cu.cuFuncSetAttribute)
            (void)st->cu.cuFuncSetAttribute(fn, CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
        if (sm_rc < 0 || (dyn_smem_bytes && !rt_cuda_kernel_prepare_smem(st, k, dyn_smem_bytes, errcode, errbuf, errsz))) {
            st->cu.cuModuleUnload(mod);
            memset(k, 0, sizeof(*k));
            return sm_rc < 0 ? CK_FAIL("ERR_INTERNAL", "PTX kernel smem setup failed") : -1;
        }
        /* CR5-W1: only a byte-exact generated axis sum reroutes to the tiled kernel, which is
         * loaded now (never mid-capture). A user kernel sharing the name runs as loaded. */
        k->colred = rt_colred_kernel_tag(code, code_len, name, ptx_nparams, bx, by, bz, naliases);
        if (k->colred && !rt_cuda_ensure_colred_mod(st)) k->colred = RT_COLRED_NONE;
    } else if (rt_ck_load_cpu(st, k, code, code_len, errcode, errbuf, errsz) < 0) return -1;

    int64_t cio[9] = {0, slot, is_ptx ? 1 : 0, bx, by, bz, smem_bytes, naliases, from_stack ? 1 : 0};
    if (w8b_ck_kslot_commit(CK_RW(*k), (W8bW)&st->kernel_free_top, 12,
                            (W8bR)name, (W8bI)nlen, CK_RO(code_sha),
                            (W8bR)aliases, (aliases && naliases > 0) ? (W8bI)((size_t)naliases * sizeof(RtAlias)) : 0, CK_RO(cio)) <= 0) {
        if (is_ptx && k->cu_mod) {
            st->cu.cuModuleUnload(k->cu_mod);
        } else if (!is_ptx && k->dl_handle) {
            dlclose(k->dl_handle);
        }
        memset(k, 0, sizeof(*k));
        return CK_FAIL("ERR_INTERNAL", "kernel slot commit failed");
    }
    rt_kernel_ht_insert(st, slot);
    return slot;
}

typedef struct {
    AlienKernelFn fn;
    AlienKernelGridFn grid_fn;
    uint32_t gx, gy, gz;
    uint64_t gxy;
    uint64_t total;
    const AlienArg *args;
    int32_t nargs;
    _Atomic uint32_t *err_flag;
} RtCpuLaunchPoolCtx;

static inline void rt_cpu_run_grid_range(const RtCpuLaunchPoolCtx *c, uint64_t start, uint64_t end) {
    if (start >= end) return;
    if (c->gy == 1u && c->gz == 1u) {
        if (c->grid_fn) c->grid_fn((uint32_t)start, (uint32_t)end, c->gx, 1u, 1u, c->args, c->nargs, c->err_flag);
        else for (uint32_t bx_i = (uint32_t)start; bx_i < (uint32_t)end; ++bx_i)
            c->fn(bx_i, 0u, 0u, c->gx, 1u, 1u, c->args, c->nargs, c->err_flag);
        return;
    }
    uint32_t xyz[3] = {0, 0, 0};
    (void)w8b_ck_grid3d_decode((int64_t)start, (int64_t)c->gx, (int64_t)c->gxy, CK_RW(xyz));
    for (uint64_t idx = start; idx < end; ++idx) {
        c->fn(xyz[0], xyz[1], xyz[2], c->gx, c->gy, c->gz, c->args, c->nargs, c->err_flag);
        if (++xyz[0] == c->gx) {
            xyz[0] = 0u;
            if (++xyz[1] == c->gy) {
                xyz[1] = 0u;
                ++xyz[2];
            }
        }
    }
}

static void rt_cpu_launch_pool_task(void *ctx, int tid, int nthreads) {
    RtCpuLaunchPoolCtx *c = (RtCpuLaunchPoolCtx *)ctx;
    uint64_t rng[2] = {0, 0};
    (void)ck_as_cpu_pool_range((int64_t)c->total, (int64_t)tid, (int64_t)nthreads, (uint8_t *)rng, 16);
    rt_cpu_run_grid_range(c, rng[0], rng[1]);
}

/* Resolves handle-derived slot indices (0 = scalar or no slot) to slot pointers for
 * rt_kernel_launch; an out-of-range index maps to NULL, which the launch rejects. */
static void rt_kernel_slot_ptrs(RtState *st, int nargs, const int *slots, RtSlot **out) {
    for (int i = 0; i < nargs; ++i)
        out[i] = (slots[i] > 0 && slots[i] < RT_MAX_SLOTS) ? &st->slots[slots[i]] : NULL;
}

static inline bool rt_parse_smem_opt(const char *tok, uint32_t *out_smem) {
    if (!tok || !out_smem) return false;
    uint64_t v = 0;
    if (ck_as_parse_smem_opt((const uint8_t *)tok, (int64_t)strlen(tok), (uint8_t *)&v, 8) == 0) return false;
    *out_smem = (uint32_t)v;
    return true;
}

static bool rt_cuda_kernel_validate_smem(const RtState *st, const RtKernel *k, uint32_t smem_bytes,
                                         bool *out_needs_optin, char *errcode, char *errbuf, size_t errsz) {
    if (out_needs_optin) *out_needs_optin = false;
    int64_t req[] = {smem_bytes, k && k->is_ptx, st->is_cuda && st->cu.loaded, k && k->static_smem_known,
                     k ? k->static_smem_bytes : 0, st->cu.max_smem_per_block, st->cu.max_smem_per_block_optin,
                     k ? k->configured_max_dyn_smem : 0, !!st->cu.cuFuncSetAttribute, st->cu.is_capturing};
    int64_t rc = ck_as_validate_smem(CK_RO(req));
    if (rc >= 0) {
        if (out_needs_optin) *out_needs_optin = rc == 1;
        return true;
    }
    const char *ec = rc == -2 ? "ERR_NO_CUDA" : rc == -3 ? "ERR_CUDA" : rc == -4 ? "ERR_BAD_ARG"
                   : rc == -6 ? "ERR_CAPTURE" : "ERR_UNSUPPORTED";
    return CK_ERR(ec, "invalid dynamic smem=%u (rc=%lld)", smem_bytes, (long long)rc);
}

/* Validates dynamic shared memory against device opt-in limits and configures cuFuncSetAttribute
 * before CUDA Graph capture when total smem exceeds the 48 KiB default limit. */
static bool rt_cuda_kernel_prepare_smem(RtState *st, RtKernel *k, uint32_t smem_bytes,
                                        char *errcode, char *errbuf, size_t errsz) {
    bool needs_optin = false;
    if (!rt_cuda_kernel_validate_smem(st, k, smem_bytes, &needs_optin, errcode, errbuf, errsz)) {
        return false;
    }
    if (needs_optin) {
        CUresult r = st->cu.cuFuncSetAttribute(k->cu_fn, CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES,
                                               (int)smem_bytes);
        if (r != CUDA_SUCCESS) {
            return CK_ERR("ERR_UNSUPPORTED", "cuFuncSetAttribute(MAX_DYNAMIC_SHARED_SIZE_BYTES=%u) failed: %d",
                         smem_bytes, r);
        }
        (void)st->cu.cuFuncSetAttribute(k->cu_fn, CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
        k->configured_max_dyn_smem = smem_bytes;
    }
    return true;
}

static inline int64_t rt_ck_launch_prep_inline(RtState *st, const RtKernel *k,
                                               uint32_t gx, uint32_t gy, uint32_t gz,
                                               uint32_t bx, uint32_t by, uint32_t bz,
                                               uint32_t dyn_smem_bytes, bool checked, bool plan_launch,
                                               int nargs, const AlienArg *args, RtSlot *const *arg_slot_ptrs,
                                               CkLaunchPlan *lp, CkLaunchArg *largs) {
    int64_t larg_bytes = 0;
    if (args && nargs > 0) {
        larg_bytes = (int64_t)nargs * (int64_t)sizeof(CkLaunchArg);
        for (int i = 0; i < nargs; ++i) {
            const RtSlot *sp = arg_slot_ptrs ? arg_slot_ptrs[i] : NULL;
            int64_t fl = (sp && sp->in_use ? 1 : 0) | (sp && sp->is_cuda ? 2 : 0) |
                         (sp && rt_slot_is_readonly(sp) ? 4 : 0) | (sp ? 8 : 0);
            uint64_t addr = !sp ? 0u : (sp->is_cuda ? (uint64_t)sp->dev_ptr : (uint64_t)(uintptr_t)sp->host_ptr);
            largs[i] = (CkLaunchArg){args[i].kind, fl, sp ? (int64_t)sp->nbytes : 0,
                                     (int64_t)addr, (int64_t)(uintptr_t)sp};
        }
    }
    *lp = (CkLaunchPlan){.input = {1, k->is_ptx, st->is_cuda && st->cu.loaded, st->cu.is_capturing,
        checked, plan_launch, rt_pool_cpu_budget(&st->pool), k->bx, k->by, k->bz, gx, gy, gz, bx, by, bz,
        dyn_smem_bytes, nargs, k->cpu_nargs, k->ptx_nparams, k->naliases, !!arg_slot_ptrs}};
    return larg_bytes;
}

static inline int64_t rt_ck_ptx_pack_inline(int nargs, const AlienArg *args, RtSlot *const *arg_slot_ptrs,
                                            void **params, CUdeviceptr *dev_ptrs, int64_t *lens) {
    int64_t p_idx = 0;
    for (int i = 0; i < nargs; ++i) {
        if (args[i].kind == 1 || args[i].kind == 2) {
            const RtSlot *sp = arg_slot_ptrs ? arg_slot_ptrs[i] : NULL;
            dev_ptrs[i] = sp ? sp->dev_ptr : (CUdeviceptr)(uintptr_t)args[i].ptr;
            lens[i] = args[i].len;
            params[p_idx++] = &dev_ptrs[i];
            params[p_idx++] = &lens[i];
        } else {
            params[p_idx++] = (void *)&args[i].val;
        }
    }
    return p_idx;
}

RT_NOINLINE static int64_t rt_ck_ptx_pack_cold(int nargs, const AlienArg *args, RtSlot *const *arg_slot_ptrs,
                                               void **params, size_t params_sz,
                                               CUdeviceptr *dev_ptrs, size_t dev_ptrs_sz,
                                               int64_t *lens, size_t lens_sz) {
    W8bLaunchSlotSnap snaps[RT_MAX_KERNEL_ARGS];
    int n = args && nargs > 0 && nargs <= RT_MAX_KERNEL_ARGS ? nargs : 0;
    if (arg_slot_ptrs) for (int i = 0; i < n; ++i) {
        const RtSlot *sp = arg_slot_ptrs[i];
        snaps[i] = (W8bLaunchSlotSnap){sp ? 8 : 0, 0, sp ? (int64_t)sp->dev_ptr : 0, 0};
    }
    int64_t io[15] = {1, nargs, CK_ADDR(dev_ptrs), CK_ADDR(lens), args ? CK_ADDR(&args[0].val) : 0};
    return w8b_ck_launch_prep((W8bR)args, n * 32, (W8bR)snaps, arg_slot_ptrs ? n * 32 : 0,
                              (W8bW)params, (W8bI)params_sz, (W8bW)dev_ptrs, (W8bI)dev_ptrs_sz,
                              (W8bW)lens, (W8bI)lens_sz, CK_RO(io));
}

RT_NOINLINE static int64_t rt_ck_launch_prep_cold(RtState *st, bool kvalid, const RtKernel *k,
                                                  uint32_t gx, uint32_t gy, uint32_t gz,
                                                  uint32_t bx, uint32_t by, uint32_t bz,
                                                  uint32_t dyn_smem_bytes, bool checked, bool plan_launch,
                                                  int nargs, const AlienArg *args, RtSlot *const *arg_slot_ptrs,
                                                  CkLaunchPlan *lp, CkLaunchArg *largs) {
    W8bLaunchSlotSnap snaps[RT_MAX_KERNEL_ARGS];
    int n = args && nargs > 0 && nargs <= RT_MAX_KERNEL_ARGS ? nargs : 0;
    if (arg_slot_ptrs) for (int i = 0; i < n; ++i) {
        const RtSlot *sp = arg_slot_ptrs[i];
        snaps[i] = sp ? (W8bLaunchSlotSnap){8 | sp->in_use | (sp->is_cuda << 1) | (rt_slot_is_readonly(sp) << 2),
            (int64_t)sp->nbytes, sp->is_cuda ? (int64_t)sp->dev_ptr : CK_ADDR(sp->host_ptr), CK_ADDR(sp)} : (W8bLaunchSlotSnap){0};
    }
    int64_t io[] = {0, kvalid, st->is_cuda && st->cu.loaded, st->cu.is_capturing, checked, plan_launch,
                    rt_pool_cpu_budget(&st->pool), gx, gy, gz, bx, by, bz, nargs,
                    dyn_smem_bytes | ((int64_t)!!arg_slot_ptrs << 32)};
    return w8b_ck_launch_prep((W8bR)args, n * 32, (W8bR)snaps, arg_slot_ptrs ? n * 32 : 0,
                              (W8bW)(uintptr_t)k, k ? (W8bI)sizeof(*k) : 0, CK_RW(*lp),
                              (W8bW)largs, RT_MAX_KERNEL_ARGS * (W8bI)sizeof(*largs), CK_RO(io));
}

#if defined(__GNUC__) || defined(__clang__)
#define RT_CK_LIKELY(x) __builtin_expect(!!(x), 1)
#else
#define RT_CK_LIKELY(x) (x)
#endif

static bool rt_kernel_launch_ptx(RtState *st, RtKernel *k,
                                 uint32_t gx, uint32_t gy, uint32_t gz,
                                 uint32_t bx, uint32_t by, uint32_t bz,
                                 uint32_t dyn_smem_bytes, bool checked, bool sync_after,
                                 int nargs, const AlienArg *args, RtSlot *const *arg_slot_ptrs,
                                 uint32_t *out_err_flag, bool *submitted,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (dyn_smem_bytes > 0u && !rt_cuda_kernel_prepare_smem(st, k, dyn_smem_bytes, errcode, errbuf, errsz))
        return false;
    void *params[RT_MAX_KERNEL_ARGS * 2 + 1];
    CUdeviceptr dev_ptrs[RT_MAX_KERNEL_ARGS];
    int64_t lens[RT_MAX_KERNEL_ARGS];
    int64_t p_idx_i = RT_CK_LIKELY(nargs >= 0 && nargs <= RT_MAX_KERNEL_ARGS && (nargs == 0 || args != NULL))
                          ? rt_ck_ptx_pack_inline(nargs, args, arg_slot_ptrs, params, dev_ptrs, lens)
                          : rt_ck_ptx_pack_cold(nargs, args, arg_slot_ptrs, params, sizeof(params),
                                                dev_ptrs, sizeof(dev_ptrs), lens, sizeof(lens));
    if (p_idx_i < 0) return CK_ERR("ERR_INTERNAL", "PTX launch param pack failed");
    size_t p_idx = (size_t)p_idx_i;
    CUdeviceptr err_dev = 0;
    size_t err_alloc = 0;
    /* CR5-W1: a generated axis sum whose launch is proven equivalent runs block-tiled. */
    bool colred_ok = false;
    if (dyn_smem_bytes == 0u &&
        rt_colred_kernel_hook(st, k, gx, gy, gz, checked, sync_after, nargs, args, arg_slot_ptrs,
                              submitted, &colred_ok, errcode, errbuf, errsz))
        return colred_ok;
    if (checked) {
        if (!rt_cuda_alloc_dev(st, sizeof(uint32_t), &err_dev, &err_alloc) ||
            st->cu.cuMemsetD32Async(err_dev, 0, 1, st->cu.stream) != CUDA_SUCCESS) {
            if (err_dev) rt_cuda_free_dev(st, err_dev, err_alloc);
            return CK_ERR(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "failed to alloc/zero CUDA err_flag");
        }
        params[p_idx++] = &err_dev;
    }
    CUresult r = st->cu.cuLaunchKernel(k->cu_fn, gx, gy, gz, bx, by, bz, dyn_smem_bytes, st->cu.stream, params, NULL);
    if (r == CUDA_SUCCESS) {
        if (submitted) *submitted = true;
        st->cuda_launches++;
        if (checked || sync_after) r = rt_cuda_sync(st);
    }
    uint32_t err_val = 0;
    if (checked) {
        if (r == CUDA_SUCCESS) r = st->cu.cuMemcpyDtoH_v2(&err_val, err_dev, sizeof(uint32_t));
        rt_cuda_free_dev(st, err_dev, err_alloc);
    }
    if (r != CUDA_SUCCESS || st->poisoned)
        return CK_ERR(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "CUDA launch/sync failed: %d", r);
    if (out_err_flag) *out_err_flag = err_val;
    return true;
}

static bool rt_kernel_launch(RtState *st, int kid,
                             uint32_t gx, uint32_t gy, uint32_t gz,
                             uint32_t bx, uint32_t by, uint32_t bz,
                             uint32_t dyn_smem_bytes,
                             bool checked, bool sync_after, bool plan_launch, int nargs,
                             const AlienArg *args, RtSlot *const *arg_slot_ptrs,
                             uint32_t *out_err_flag, bool *submitted,
                             char *errcode, char *errbuf, size_t errsz) {
    if (out_err_flag) *out_err_flag = 0;
    if (submitted) *submitted = false;
    bool kvalid = (kid > 0 && kid < RT_MAX_KERNELS && st->kernels[kid].in_use);
    RtKernel *k = kvalid ? &st->kernels[kid] : NULL;
    CkLaunchArg largs[RT_MAX_KERNEL_ARGS];
    CkLaunchPlan lp;
    int64_t larg_bytes = 0;
    if (RT_CK_LIKELY(kvalid && nargs >= 0 && nargs <= RT_MAX_KERNEL_ARGS)) {
        larg_bytes = rt_ck_launch_prep_inline(st, k, gx, gy, gz, bx, by, bz, dyn_smem_bytes,
                                              checked, plan_launch, nargs, args, arg_slot_ptrs, &lp, largs);
    } else {
        larg_bytes = rt_ck_launch_prep_cold(st, kvalid, k, gx, gy, gz, bx, by, bz, dyn_smem_bytes,
                                            checked, plan_launch, nargs, args, arg_slot_ptrs, &lp, largs);
        if (larg_bytes < 0) {
            return CK_ERR("ERR_INTERNAL", "kernel launch prep failed");
        }
    }
    int64_t lrc = ck_as_launch_validate(CK_RW(lp), (const uint8_t *)largs, larg_bytes,
                                        k ? (const uint8_t *)k->aliases : (const uint8_t *)&lp,
                                        k ? (int64_t)sizeof(k->aliases) : 0);
    if (lrc != 0) {
        const char *ec = lrc <= 3 ? "ERR_INVALID" : lrc == 9 ? "ERR_ALIAS_VIOLATION"
                       : lrc == 10 ? "ERR_NO_CUDA" : lrc == 11 ? "ERR_CAPTURE"
                       : lrc == 12 ? "ERR_UNSUPPORTED" : "ERR_INVALID_ARG";
        return CK_ERR(ec, "kernel_launch validation failed (rc=%lld, i=%lld, j=%lld)",
                      (long long)lrc, (long long)lp.err_i, (long long)lp.err_j);
    }

    if (k->is_ptx) {
        return rt_kernel_launch_ptx(st, k, gx, gy, gz, bx, by, bz, dyn_smem_bytes, checked, sync_after,
                                    nargs, args, arg_slot_ptrs, out_err_flag, submitted, errcode, errbuf, errsz);
    }

    _Atomic uint32_t err_flag = 0;
    RtCpuLaunchPoolCtx lctx = {k->cpu_fn, k->cpu_grid_fn, gx, gy, gz, (uint64_t)lp.gxy, (uint64_t)lp.total,
                               args, (int32_t)nargs, &err_flag};
    if (lp.use_pool) rt_pool_run(&st->pool, (int)lp.max_t, rt_cpu_launch_pool_task, &lctx);
    else rt_cpu_run_grid_range(&lctx, 0, lctx.total);
    if (submitted) *submitted = true;
    if (out_err_flag) *out_err_flag = atomic_load(&err_flag);
    return true;
}

static void rt_kernels_cleanup(RtState *st) {
    uint64_t pairs[RT_MAX_KERNELS * 2];
    int64_t cio[6] = {1, 0, 0, st->kernel_ht_used, 0, 0};
    /* Zero live entries remaining: O(table_size) direct clear without any hash probing.
     * When PTX entries survive, keep O(1) tombstones via ht_pos_plus1 (0 hash probes) and defer
     * compaction until rt_kernel_ht_insert hits its load-factor threshold (avoids O(k^2) rehash on
     * same-bucket PTX collisions during CPU-only bulk cleanup). */
    int64_t nc = w8b_ck_kslot_free_cleanup(CK_RW(st->kernels),
                                           NULL, 0, CK_RW(st->kernel_ht), CK_RW(cio), CK_RW(pairs));
    for (int64_t i = 0; i < nc; ++i) {
        if (cio[2] != 0) rt_kernel_ht_remove(st, (int)pairs[i * 2]); /* strict O(1) via ht_pos_plus1 */
        dlclose((void *)(uintptr_t)pairs[i * 2 + 1]);
    }
    if (cio[1] != 0) {
        st->kernel_ht_used = (int)cio[3];
        rt_kernel_free_rebuild(st);
    }
}

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Half-Precision (bf16/f16) Vectorized 64-bit Cast & Copy
 * ------------------------------------------------------------------------- */

static inline unsigned int rt_cuda_grid_1d(uint64_t work_items, unsigned int bx) {
    return (unsigned int)ck_as_grid_1d((int64_t)work_items, (int64_t)bx, 0);
}

static inline unsigned int rt_cuda_grid_1d_capped(uint64_t work_items, unsigned int bx) {
    return (unsigned int)ck_as_grid_1d((int64_t)work_items, (int64_t)bx, 1);
}

/* The leaf's function IDs are indices in these binding tables, not offsets into CudaApi.
 * Use the same mapping at module load and at dispatch, including mock-populated handles. */
typedef struct { size_t offset; const char *name; } RtCuFnBind;
#define CK_BIND(f) {offsetof(CudaApi, fn_##f), "alien_" #f}
static const RtCuFnBind ck_half[] = {
    CK_BIND(f32_to_bf16), CK_BIND(bf16_to_f32), CK_BIND(f32_to_f16), CK_BIND(f16_to_f32),
    CK_BIND(f64_to_bf16), CK_BIND(bf16_to_f64), CK_BIND(f64_to_f16), CK_BIND(f16_to_f64),
    CK_BIND(bf16_to_f16), CK_BIND(f16_to_bf16), CK_BIND(copy_u16), CK_BIND(copy_strided_u16),
    CK_BIND(fill_rand_f32), CK_BIND(fill_rand_bf16), CK_BIND(fill_rand_u32)
};
static const RtCuFnBind ck_vec[] = {
    CK_BIND(vec_add_f32), CK_BIND(vec_sub_f32), CK_BIND(vec_mul_f32), CK_BIND(vec_div_f32),
    CK_BIND(vec_max_f32), CK_BIND(vec_bcast_f32), CK_BIND(vec_exp_f32), CK_BIND(vec_silu_f32),
    CK_BIND(vec_rsqrt_f32), CK_BIND(vec_tril_mask_f32), CK_BIND(vec_copy_row_strided_f32),
    CK_BIND(vec_copy_row_strided_u32_f32), CK_BIND(vec_reduce_row_f32), CK_BIND(vec_softmax_row_f32)
};
#undef CK_BIND

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_kernels_ptx.h"
#endif
static inline bool rt_ck_ensure(RtState *st, bool vec, char *errcode, char *errbuf, size_t errsz) {
    CUmodule *slot = vec ? &st->cu.vec_mod : &st->cu.half_mod;
    if (*slot) return true;
    if (!st->is_cuda || !st->cu.loaded) return CK_ERR("ERR_NO_CUDA", "CUDA not initialized");
    const char *tag = vec ? "vec_ops" : "half_ops";
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return CK_ERR("ERR_NO_CUDA", "%s: built without generated PTX overlay", tag);
#else
    const RtCuFnBind *bind = vec ? ck_vec : ck_half;
    size_t n = (vec ? sizeof(ck_vec) : sizeof(ck_half)) / sizeof(*bind);
    CUmodule mod = NULL;
    const char *ptx = vec ? RT_CUDA_VEC_PTX : RT_CUDA_HALF_PTX;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, ptx, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) return CK_ERR("ERR_CUDA", "cuModuleLoadDataEx(%s) failed: %d", tag, r);
    CUfunction functions[sizeof(ck_half) / sizeof(*bind)] = {0};
    _Static_assert(sizeof(ck_vec) <= sizeof(ck_half), "binding scratch");
    for (size_t i = 0; i < n; ++i) {
        if (st->cu.cuModuleGetFunction(&functions[i], mod, bind[i].name) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            return CK_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", tag);
        }
    }
    for (size_t i = 0; i < n; ++i) memcpy((uint8_t *)&st->cu + bind[i].offset, &functions[i], sizeof(CUfunction));
    *slot = mod;
    return true;
#endif
}

static bool rt_cuda_ensure_half_mod(RtState *st, char *ec, char *eb, size_t es) {
    return rt_ck_ensure(st, false, ec, eb, es);
}

static inline bool rt_ck_submit(RtState *st, const RtCuFnBind *bind, CkDispatch *d, const char *tag,
                         char *errcode, char *errbuf, size_t errsz) {
    if ((uint64_t)d->fn >= (bind == ck_vec ? sizeof(ck_vec) : sizeof(ck_half)) / sizeof(*bind))
        return CK_ERR("ERR_INTERNAL", "invalid CUDA binding");
    CUfunction fn;
    memcpy(&fn, (uint8_t *)&st->cu + bind[d->fn].offset, sizeof(fn));
    if (!fn) return CK_ERR("ERR_INVALID_ARG", "%s", bind == ck_half ? "unsupported CUDA half cast dtypes" : "missing CUDA function");
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned)d->gx, (unsigned)d->gy, 1, (unsigned)d->bx, (unsigned)d->by, 1,
                                       0, st->cu.stream, d->params, NULL);
    if (r != CUDA_SUCCESS) return CK_ERR("ERR_CUDA", "%s launch failed: %d", tag, r);
    ++st->cuda_launches;
    return true;
}

static bool rt_ck_oom(const RtState *st, char *ec) {
    if (ec) strcpy(ec, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
    return false;
}

/* Newly allocated results belong to the caller only on success. */
static bool rt_ck_finish(RtState *st, int slot, uint64_t *handle, bool ok) {
    if (!ok) { rt_free_slot_idx(st, slot); *handle = 0; }
    return ok;
}

#include "rt_cuda_cast.h" /* CR9-W1: bit-exact vectorized f32 / bf16 / f16 CAST kernels. */

static bool rt_cuda_half_legacy_launch(RtState *st, RtDtype sdt, RtDtype ddt, CUdeviceptr in_p, CUdeviceptr out_p,
                                       uint64_t n, char *errcode, char *errbuf, size_t errsz) {
    if (!st->cu.half_mod && !rt_cuda_ensure_half_mod(st, errcode, errbuf, errsz)) return false;
    int64_t hp[9] = {sdt, ddt, (int64_t)in_p, (int64_t)out_p, (int64_t)n};
    CkDispatch d;
    if (ck_as_half_launch(CK_RW(hp), CK_ADDR(hp), CK_RW(d)))
        return CK_ERR("ERR_INVALID_ARG", "unsupported CUDA half cast dtypes");
    return rt_ck_submit(st, ck_half, &d, "CUDA half cast", errcode, errbuf, errsz);
}

static bool rt_cuda_half_cast(RtState *st, RtDtype dst_dt, const RtSlot *src,
                              uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!src || !src->is_cuda) return CK_ERR("ERR_INVALID_ARG", "CUDA half cast requires CUDA slot");
    int64_t chk[9] = {src->dtype, dst_dt};
    if (ck_as_plan_half_cast(CK_RW(chk))) return CK_ERR("ERR_INVALID_ARG", "unsupported CUDA half cast dtypes");
    int slot = rt_alloc_slot(st, dst_dt, src->numel, out_h, errbuf, errsz);
    if (slot < 0) return rt_ck_oom(st, errcode);
    uint64_t n = (uint64_t)src->numel;
    CUdeviceptr in = src->dev_ptr, out = st->slots[slot].dev_ptr;
    int rc = rt_cuda_cast_launch(st, src->dtype, dst_dt, in, out, n, errcode, errbuf, errsz);
    int64_t action = ck_as_cast_action(rc, (int64_t)n);
    bool ok = !action || (action > 0 && rt_cuda_half_legacy_launch(st, src->dtype, dst_dt, in, out, n, errcode, errbuf, errsz));
    return rt_ck_finish(st, slot, out_h, ok);
}

static bool rt_strided_dense_cover(int rank, const int64_t *dims, const int64_t *ost,
                                   int64_t out_off, int64_t out_numel, int64_t iter_n) {
    CkStridedPlan sp;
    memset(&sp, 0, sizeof(sp));
    sp.rank = rank; sp.out_off = out_off; sp.out_numel = out_numel; sp.iter_n = iter_n;
    for (int d = 0; d < rank && d < 8; ++d) { sp.dims[d] = dims[d]; sp.ost[d] = ost[d]; }
    return ck_as_strided_dense_cover(CK_RO(sp)) != 0;
}

static bool rt_cuda_plan_strided_common(RtState *st, int mode, RtSlot *src, RtSlot *dst, int rank,
                                        int64_t in_off, const int64_t *shape, const int64_t *in_st,
                                        int64_t out_numel, int64_t out_off, const int64_t *out_st,
                                        CkStridedPlan *sp, char *errcode, char *errbuf, size_t errsz) {
    int64_t dims_buf[24];
    int dn = (rank > 0 && rank <= 8 && shape && in_st && out_st) ? rank : 0;
    for (int d = 0; d < dn; ++d) {
        dims_buf[d] = shape[d];
        dims_buf[dn + d] = in_st[d];
        dims_buf[2 * dn + d] = out_st[d];
    }
    int64_t sio[8] = {rank, in_off, out_off, out_numel, st->is_cuda ? 1 : 0, src ? 1 : 0, dst ? 1 : 0, 0};
    if (w8b_ck_strided_vec_prep(mode, (W8bR)src, src ? (W8bI)sizeof(*src) : 0, (W8bR)dst, dst ? (W8bI)sizeof(*dst) : 0,
                                (W8bR)dims_buf, (W8bI)((size_t)dn * 24u), CK_RW(*sp), CK_RO(sio)) != 0)
        return CK_ERR("ERR_INVALID_ARG", "bad CUDA strided copy slot/args (mode=%d)", mode);
    int64_t prc = ck_as_plan_strided_copy(CK_RW(*sp));
    if (prc != 0)
        return CK_ERR(prc >= (mode == 0 ? 4 : 5) ? "ERR_BOUNDS" : "ERR_INVALID_ARG",
                      "CUDA strided copy invalid/bounds (mode=%d, rc=%lld)", mode, (long long)prc);
    return true;
}

static bool rt_cuda_half_copy_strided(RtState *st, RtSlot *src, int rank, int64_t in_off,
                                      const int64_t *shape, const int64_t *in_st,
                                      int64_t out_numel, int64_t out_off, const int64_t *out_st,
                                      uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    CkStridedPlan sp;
    if (!rt_cuda_plan_strided_common(st, 0, src, NULL, rank, in_off, shape, in_st, out_numel, out_off, out_st, &sp, errcode, errbuf, errsz))
        return false;
    if (!rt_cuda_ensure_half_mod(st, errcode, errbuf, errsz)) return false;
    int out_slot = rt_alloc_slot(st, src->dtype, out_numel, out_h, errbuf, errsz);
    if (out_slot < 0) return rt_ck_oom(st, errcode);
    RtSlot *out = &st->slots[out_slot];
    if (out->nbytes && !sp.dense_cover) {
        CUresult r = st->cu.cuMemsetD8Async(out->dev_ptr, 0, out->nbytes, st->cu.stream);
        if (r != CUDA_SUCCESS) {
            rt_ck_finish(st, out_slot, out_h, false);
            return CK_ERR(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "zeroing copy_strided output failed: %d", r);
        }
    }
    if (!sp.iter_n) return true;
    CkDispatch d;
    bool ok = ck_as_stride_launch(CK_RW(sp), CK_ADDR(&sp), (int64_t)src->dev_ptr, (int64_t)out->dev_ptr, 0, CK_RW(d))
        ? CK_ERR("ERR_BOUNDS", "invalid half copy plan")
        : rt_ck_submit(st, ck_half, &d, "CUDA half copy_strided", errcode, errbuf, errsz);
    return rt_ck_finish(st, out_slot, out_h, ok);
}

static bool rt_cuda_vec_exec(RtState *st, int kind, const char *op, int32_t mode, int32_t swap,
                             int64_t rows, int64_t cols, RtSlot *a, RtSlot *b,
                             uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t fl = (st->is_cuda ? 1 : 0) | (a ? 2 : 0) | (b ? 4 : 0) | (op ? 8 : 0);
    int64_t vio[8] = {kind, mode, swap, rows, cols, fl, 0, 0};
    CkVecOpPlan vp;
    if (w8b_ck_strided_vec_prep(2, CK_SLOT(a), CK_SLOT(b), NULL, 0, CK_RW(vp), CK_RO(vio)) ||
        ck_as_plan_vec_op(CK_RW(vp), (W8bR)(op ? op : ""), op ? (int64_t)strnlen(op, 32) : 0))
        return CK_ERR("ERR_INVALID_ARG", "bad CUDA_VEC op/args (kind=%d)", kind);
    vp.pa = a ? (int64_t)a->dev_ptr : 0; /* W8B omits this address for row operations. */
    int64_t n = vp.out_n;
    if (!st->cu.vec_mod && !rt_ck_ensure(st, true, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_ck_oom(st, errcode);
    if (!n) return true;
    CkDispatch d;
    bool ok = ck_as_vec_launch(CK_RW(vp), CK_ADDR(&vp), (int64_t)st->slots[slot].dev_ptr, CK_RW(d))
        ? CK_ERR("ERR_BOUNDS", "invalid CUDA_VEC plan")
        : rt_ck_submit(st, ck_vec, &d, "CUDA_VEC", errcode, errbuf, errsz);
    return rt_ck_finish(st, slot, out_h, ok);
}

static bool rt_cuda_vec_bin(RtState *st, const char *op, RtSlot *a, RtSlot *b,
                            uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return rt_cuda_vec_exec(st, 0, op, 0, 0, 0, 0, a, b, out_h, errcode, errbuf, errsz);
}

static bool rt_cuda_vec_bcast(RtState *st, const char *op, int32_t mode, int32_t swap,
                              int64_t rows, int64_t cols, RtSlot *a, RtSlot *b,
                              uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return rt_cuda_vec_exec(st, 1, op, mode, swap, rows, cols, a, b, out_h, errcode, errbuf, errsz);
}

static bool rt_cuda_vec_unary(RtState *st, const char *op, RtSlot *in,
                              uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return rt_cuda_vec_exec(st, 2, op, 0, 0, 0, 0, in, NULL, out_h, errcode, errbuf, errsz);
}

static bool rt_cuda_vec_tril_mask(RtState *st, int64_t s,
                                  uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return rt_cuda_vec_exec(st, 3, NULL, 0, 0, s, 0, NULL, NULL, out_h, errcode, errbuf, errsz);
}

static bool rt_cuda_vec_copy_row_strided_into(RtState *st, RtSlot *src, RtSlot *dst,
                                              int rank, int64_t in_off,
                                              const int64_t *shape, const int64_t *in_st,
                                              int64_t out_off, const int64_t *out_st,
                                              char *errcode, char *errbuf, size_t errsz) {
    /* The planner bounds element offsets. Only D2D converts them to bytes. */
    CkStridedPlan sp;
    if (!rt_cuda_plan_strided_common(st, 1, src, dst, rank, in_off, shape, in_st, 0, out_off, out_st, &sp, errcode, errbuf, errsz))
        return false;
    int64_t route = c9e_stride_route(sp.iter_n, sp.fast_path, !!st->cu.cuMemcpyDtoDAsync_v2);
    if (!route) return true;
    CkDispatch d;
    int64_t rc = ck_as_stride_launch(CK_RW(sp), CK_ADDR(&sp), (int64_t)src->dev_ptr, (int64_t)dst->dev_ptr, route, CK_RW(d));
    if (rc < 0) return CK_ERR("ERR_BOUNDS", "CUDA_COPY_STRIDED_F32 invalid plan or byte overflow");
    if (rc == 1) {
        CUresult cr = st->cu.cuMemcpyDtoDAsync_v2((CUdeviceptr)sp.eff_out_off, (CUdeviceptr)sp.eff_in_off,
                                                  (size_t)sp.eff_n, st->cu.stream);
        return cr == CUDA_SUCCESS ? true : CK_ERR("ERR_CUDA", "CUDA_COPY_STRIDED_F32 D2D failed: %d", cr);
    }
    return rt_ck_ensure(st, true, errcode, errbuf, errsz) &&
           rt_ck_submit(st, ck_vec, &d, "CUDA_COPY_STRIDED_F32", errcode, errbuf, errsz);
}

static bool rt_cuda_vec_softmax_row(RtState *st, RtSlot *in, int64_t rows, int64_t cols,
                                    uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return rt_cuda_vec_exec(st, 4, NULL, 0, 0, rows, cols, in, NULL, out_h, errcode, errbuf, errsz);
}

static bool rt_cuda_vec_reduce_row(RtState *st, const char *op, RtSlot *in,
                                   int64_t rows, int64_t cols,
                                   uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return rt_cuda_vec_exec(st, 5, op, 0, 0, rows, cols, in, NULL, out_h, errcode, errbuf, errsz);
}

#undef CK_ERR
#undef CK_FAIL
#else /* Non-PTX CPU-only build: fail closed with ERR_NO_CUDA on all CUDA/kernel ops (zero helper stubs). */
static void rt_nccl_p2p_on_cuda_dlclose(void *dl_handle);
static bool rt_cgraph_reserve_owned(RtState *st);
static void rt_cgraph_note_alloc(RtState *st, CUdeviceptr p);
static bool rt_cgraph_park_free(RtState *st, CUdeviceptr p, size_t alloc_bytes);
static bool rt_streams_has_parked(const RtState *st);
static void rt_streams_release_dev(RtState *st, CUdeviceptr p);
static void rt_cuda_streams_shutdown(RtState *st);
static bool rt_plan_join_async_all(RtState *st);
static inline bool rt_ck_no_cuda(char *ec, char *eb, size_t es, const char *op) {
    if (ec) strcpy(ec, "ERR_NO_CUDA");
    if (eb && es > 0) snprintf(eb, es, "%s requires generated PTX and W2D leaves", op ? op : "CUDA");
    return false;
}
static inline size_t rt_cuda_align_alloc(size_t n) { (void)n; return 0; }
static inline unsigned int rt_cuda_grid_1d(uint64_t w, unsigned int b) { (void)w; (void)b; return 0; }
static inline unsigned int rt_cuda_grid_1d_capped(uint64_t w, unsigned int b) { (void)w; (void)b; return 0; }
static inline void rt_cuda_load_opt_sym(void *h, const char *n, void *d) { (void)h; (void)n; if (d) *(void **)d = NULL; }
static inline RtCudaInitStatus rt_cuda_init_ex(RtState *st, bool req, int dev, char *eb, size_t es) {
    (void)st; (void)req; (void)dev;
    if (eb && es > 0) snprintf(eb, es, "CUDA requires generated PTX and W2D leaves");
    return RT_CUDA_INIT_UNAVAILABLE;
}
static inline bool rt_cuda_init(RtState *st, bool req, int dev, char *eb, size_t es) {
    return rt_cuda_init_ex(st, req, dev, eb, es) == RT_CUDA_INIT_OK;
}
static inline void rt_cuda_unload_mod_safe(RtState *st, CUmodule *p) { (void)st; if (p) *p = NULL; }
static inline void rt_cuda_destroy_event_safe(RtState *st, CUevent *p) { (void)st; if (p) *p = NULL; }
static inline void rt_cuda_destroy_stream_safe(RtState *st, CUstream *p) { (void)st; if (p) *p = NULL; }
static inline void rt_cg_alloc_log_set(RtState *st, bool on) { (void)st; (void)on; }
static inline bool rt_cu_pool_join(RtState *st) { (void)st; return false; }
static inline bool rt_cuda_alloc_dev(RtState *st, size_t n, CUdeviceptr *p, size_t *a) {
    (void)st; (void)n; if (p) *p = 0; if (a) *a = 0; return false;
}
static inline void rt_cu_pool_enforce_cap(RtState *st) { (void)st; }
static inline bool rt_cu_pool_parse_mb(const char *s, uint64_t *o) { (void)s; (void)o; return false; }
static inline bool rt_ctx_set_pool_cap_mb(RtState *st, uint64_t mb) { (void)st; (void)mb; return false; }
static inline size_t rt_ctx_trim_pool(RtState *st, size_t tb, bool *ok) { (void)st; (void)tb; if (ok) *ok = true; return 0; }
static inline void rt_ctx_pool_stats(const RtState *st, RtCtxPoolStats *o) { (void)st; if (o) memset(o, 0, sizeof(*o)); }
static inline void rt_cu_pool_cap_from_env(RtState *st) { (void)st; }
static inline void rt_cuda_free_dev(RtState *st, CUdeviceptr p, size_t a) { (void)st; (void)p; (void)a; }
static inline bool rt_kernel_free_slot(RtState *st, int s) { (void)st; (void)s; return false; }
static inline int rt_kernel_load(RtState *st, bool ip, const char *n, uint32_t bx, uint32_t by, uint32_t bz,
                                 uint32_t sm, uint32_t dsm, int na, const RtAlias *al, const uint8_t *c, size_t cl,
                                 char *ec, char *eb, size_t es) {
    (void)st; (void)ip; (void)n; (void)bx; (void)by; (void)bz; (void)sm; (void)dsm; (void)na; (void)al; (void)c; (void)cl;
    rt_ck_no_cuda(ec, eb, es, "KERNEL_LOAD"); return -1;
}
static inline void rt_kernel_slot_ptrs(RtState *st, int n, const int *s, RtSlot **o) {
    (void)st; (void)s; for (int i = 0; i < n; ++i) o[i] = NULL;
}
static inline bool rt_parse_smem_opt(const char *t, uint32_t *o) { (void)t; (void)o; return false; }
static inline bool rt_cuda_kernel_validate_smem(const RtState *st, const RtKernel *k, uint32_t sm, bool *o,
                                                char *ec, char *eb, size_t es) {
    (void)st; (void)k; (void)sm; if (o) *o = false; return rt_ck_no_cuda(ec, eb, es, "SMEM");
}
static inline bool rt_cuda_kernel_prepare_smem(RtState *st, RtKernel *k, uint32_t sm, char *ec, char *eb, size_t es) {
    (void)st; (void)k; (void)sm; return rt_ck_no_cuda(ec, eb, es, "SMEM");
}
static inline bool rt_kernel_launch(RtState *st, int kid, uint32_t gx, uint32_t gy, uint32_t gz,
                                    uint32_t bx, uint32_t by, uint32_t bz, uint32_t dsm, bool ck, bool sa, bool pl,
                                    int na, const AlienArg *a, RtSlot *const *sp, uint32_t *ef, bool *sub,
                                    char *ec, char *eb, size_t es) {
    (void)st; (void)kid; (void)gx; (void)gy; (void)gz; (void)bx; (void)by; (void)bz; (void)dsm;
    (void)ck; (void)sa; (void)pl; (void)na; (void)a; (void)sp;
    if (ef) *ef = 0;
    if (sub) *sub = false;
    return rt_ck_no_cuda(ec, eb, es, "KERNEL_LAUNCH");
}
static inline void rt_kernels_cleanup(RtState *st) { (void)st; }
static inline bool rt_cuda_ensure_half_mod(RtState *st, char *ec, char *eb, size_t es) {
    (void)st; return rt_ck_no_cuda(ec, eb, es, "CUDA_HALF");
}
static inline bool rt_cuda_half_legacy_launch(RtState *st, RtDtype s, RtDtype d, CUdeviceptr ip, CUdeviceptr op,
                                              uint64_t n, char *ec, char *eb, size_t es) {
    (void)st; (void)s; (void)d; (void)ip; (void)op; (void)n; return rt_ck_no_cuda(ec, eb, es, "CUDA_HALF");
}
static inline bool rt_cuda_half_cast(RtState *st, RtDtype d, const RtSlot *s, uint64_t *o, char *ec, char *eb, size_t es) {
    (void)st; (void)d; (void)s; (void)o; return rt_ck_no_cuda(ec, eb, es, "CUDA_HALF_CAST");
}
static inline bool rt_strided_dense_cover(int r, const int64_t *d, const int64_t *os, int64_t oo, int64_t on, int64_t in) {
    (void)r; (void)d; (void)os; (void)oo; (void)on; (void)in; return false;
}
static inline bool rt_cuda_half_copy_strided(RtState *st, RtSlot *s, int r, int64_t io, const int64_t *sh,
                                             const int64_t *is, int64_t on, int64_t oo, const int64_t *os,
                                             uint64_t *oh, char *ec, char *eb, size_t es) {
    (void)st; (void)s; (void)r; (void)io; (void)sh; (void)is; (void)on; (void)oo; (void)os; (void)oh;
    return rt_ck_no_cuda(ec, eb, es, "CUDA_HALF_COPY_STRIDED");
}
static inline bool rt_cuda_vec_bin(RtState *st, const char *op, RtSlot *a, RtSlot *b, uint64_t *o, char *ec, char *eb, size_t es) {
    (void)st; (void)op; (void)a; (void)b; (void)o; return rt_ck_no_cuda(ec, eb, es, "CUDA_VEC_BIN");
}
static inline bool rt_cuda_vec_bcast(RtState *st, const char *op, int32_t m, int32_t sw, int64_t r, int64_t c,
                                     RtSlot *a, RtSlot *b, uint64_t *o, char *ec, char *eb, size_t es) {
    (void)st; (void)op; (void)m; (void)sw; (void)r; (void)c; (void)a; (void)b; (void)o;
    return rt_ck_no_cuda(ec, eb, es, "CUDA_VEC_BCAST");
}
static inline bool rt_cuda_vec_unary(RtState *st, const char *op, RtSlot *in, uint64_t *o, char *ec, char *eb, size_t es) {
    (void)st; (void)op; (void)in; (void)o; return rt_ck_no_cuda(ec, eb, es, "CUDA_VEC_UNARY");
}
static inline bool rt_cuda_vec_tril_mask(RtState *st, int64_t s, uint64_t *o, char *ec, char *eb, size_t es) {
    (void)st; (void)s; (void)o; return rt_ck_no_cuda(ec, eb, es, "CUDA_VEC_TRIL_MASK");
}
static inline bool rt_cuda_vec_copy_row_strided_into(RtState *st, RtSlot *s, RtSlot *d, int r, int64_t io,
                                                     const int64_t *sh, const int64_t *is, int64_t oo, const int64_t *os,
                                                     char *ec, char *eb, size_t es) {
    (void)st; (void)s; (void)d; (void)r; (void)io; (void)sh; (void)is; (void)oo; (void)os;
    return rt_ck_no_cuda(ec, eb, es, "CUDA_COPY_STRIDED_INTO");
}
static inline bool rt_cuda_vec_softmax_row(RtState *st, RtSlot *in, int64_t r, int64_t c, uint64_t *o, char *ec, char *eb, size_t es) {
    (void)st; (void)in; (void)r; (void)c; (void)o; return rt_ck_no_cuda(ec, eb, es, "CUDA_VEC_SOFTMAX_ROW");
}
static inline bool rt_cuda_vec_reduce_row(RtState *st, const char *op, RtSlot *in, int64_t r, int64_t c,
                                          uint64_t *o, char *ec, char *eb, size_t es) {
    (void)st; (void)op; (void)in; (void)r; (void)c; (void)o; return rt_ck_no_cuda(ec, eb, es, "CUDA_VEC_REDUCE_ROW");
}
#include "rt_cuda_colred.h"
#include "rt_cuda_cast.h"
static inline void rt_cuda_shutdown(RtState *st) {
    (void)rt_cublaslt_shutdown; (void)rt_nccl_p2p_on_cuda_dlclose; (void)rt_cuda_streams_shutdown;
    (void)rt_streams_has_parked; (void)rt_streams_release_dev; (void)rt_plan_join_async_all;
    (void)rt_cgraph_reserve_owned; (void)rt_cgraph_note_alloc; (void)rt_cgraph_park_free;
    (void)rt_cuda_cast_unbind; (void)rt_colred_kernel_hook; (void)rt_colred_kernel_tag; (void)rt_cuda_colred_teardown;
    (void)st;
}
#endif /* ALIEN_ML_HAVE_W2D_LEAVES */
#undef CK_ADDR
#undef CK_SLOT
#undef CK_RW
#undef CK_RO
#endif /* ALIEN_ML_RT_CUDA_KERNELS_H */
